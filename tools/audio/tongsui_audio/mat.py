"""材料和零件：木头、铁、瓷、玻璃、纸、布、水、轮子、人声。拟音（foley.py）和各处的声景（places.py）都从这里拿。

原来的敲击声一样东西只有三五个泛音，听起来像乐器（听音模型听门、听锤子都答「音乐」）。
真东西敲一下有几十个不成比例的共振，越高的衰得越快，衰得多快由材料定：木头快，瓷器中等，铁慢。
struck() 照这个做；会滚的、会流的、会滋啦的，各有自己的一件。
"""
from __future__ import annotations

import numpy as np

from .dsp import (SR, TAU, Mix, bp, colored, fade, lfo_noise, lp, peak, reson, sec, softclip, swell, times,
                  white)

# 材料：(共振个数, 频率撑开的指数, 低处能响多少秒, 高频损耗, 每个共振的亮度衰减, 起音噪声多少, 起音噪声高切)
MATERIAL = {
    "wood": (30, 1.05, 0.020, 2.2e-3, 0.55, 0.9, 4500), "plank": (40, 0.95, 0.034, 1.6e-3, 0.7, 0.9, 3000),
    "metal": (48, 0.92, 0.38, 1.4e-4, 0.12, 0.5, 11000), "pan": (60, 0.85, 0.15, 2.4e-4, 0.10, 0.7, 9000),
    "tin": (56, 0.85, 0.05, 3.0e-4, 0.05, 0.9, 10000), "china": (22, 1.2, 0.17, 2.6e-4, 0.45, 0.25, 9000),
    "glass": (18, 1.25, 0.24, 1.6e-4, 0.45, 0.2, 11000), "plastic": (30, 0.95, 0.007, 1.5e-3, 0.3, 1.0, 7000),
    "stone": (34, 0.95, 0.009, 9e-4, 0.25, 1.2, 8000), "card": (20, 1.0, 0.010, 3e-3, 0.7, 1.2, 3500),
}


def struck(kind: str, f0: float, rng, vel: float = 0.8, dur: float | None = None) -> np.ndarray:
    """敲一下。f0 是最低的那个共振（东西越大越低）；vel 越重越亮。"""
    n_m, spread, t60, loss, tilt, nz, ncut = MATERIAL[kind]
    ks = np.arange(1, n_m + 1)
    fr = f0 * ks ** spread * rng.uniform(0.86, 1.16, n_m)
    fr[0] = f0
    fr = fr[fr < 16000]
    ks = ks[:len(fr)]
    tau = 1.0 / (1.0 / t60 + loss * fr ** 1.35 / 10.0)
    am = rng.uniform(0.25, 1.0, len(fr)) * ks ** (-tilt - (1.0 - vel) * 0.8)
    n = sec(dur if dur else min(2.5, max(0.06, float(tau.max()) * 6)))
    tt = times(n)
    y = np.zeros(n)
    for f, a, d in zip(fr, am, tau):
        k = min(n, sec(d * 7) + 1)
        y[:k] += a * np.exp(-tt[:k] / d) * np.sin(TAU * f * tt[:k] + rng.uniform(0, TAU))
    y /= np.abs(y).max() + 1e-9
    k = min(n, sec(0.006))
    y[:k] += lp(white(k, rng), ncut) * np.exp(-np.arange(k) / (SR * 0.0012)) * nz
    return fade(y * vel, 0.0003, 0.008)


def clatter(kind: str, f_lo: float, f_hi: float, rng, count: int, dur: float, fall: float = 0.0, vel=(0.3, 1.0)) -> np.ndarray:
    """一堆东西碰在一起：碗碟、硬币、钥匙、一筐瓶子。fall>0 是越来越密越来越轻（掉在地上弹）。"""
    mx = Mix(dur + 0.6)
    ts = np.sort(rng.uniform(0, dur, count))
    for i, t in enumerate(ts):
        v = rng.uniform(*vel) * ((1.0 - fall) + fall * np.exp(-3.0 * t / dur))
        mx.add(struck(kind, float(np.exp(rng.uniform(np.log(f_lo), np.log(f_hi)))), rng, 0.8), float(t), v, pan=float(rng.uniform(-0.3, 0.3)))
    return mx.buf


def bounce(kind: str, f0: float, rng, gap: float = 0.16, times_: int = 6, k: float = 0.68) -> np.ndarray:
    """掉下来弹几下。"""
    mx, t, g = Mix(1.2), 0.0, 1.0
    for _ in range(times_):
        mx.add(struck(kind, f0 * rng.uniform(0.97, 1.03), rng, 0.5 + 0.4 * g), t, g)
        t += gap
        gap *= k
        g *= 0.7
    return mx.buf


def ball(rng, f0: float = 95.0, hard: float = 0.6, floor: float = 1.0) -> np.ndarray:
    """皮球：砸在地上「嘭」，球皮里那口气再「嗡」一下。"""
    n = sec(0.32)
    tt = times(n)
    body = np.sin(TAU * np.cumsum(f0 * (1 + 0.55 * np.exp(-tt / 0.012))) / SR) * np.exp(-tt / 0.045)
    ring = sum(np.sin(TAU * f0 * r * tt + rng.uniform(0, TAU)) * np.exp(-tt / d) * a
               for r, d, a in ((5.1, 0.05, 0.16), (7.9, 0.035, 0.1), (11.7, 0.02, 0.07)))
    slap = bp(white(n, rng), 300, 4200) * np.exp(-tt / 0.006) * hard
    grit = bp(white(n, rng), 1200, 7000) * np.exp(-tt / 0.02) * 0.07 * floor
    return fade(body + ring + slap + grit, 0.0005, 0.03)


# ------------------------------------------------------------ 水 ----

def bubble(rng, f0: float, d: float = 0.03, rise: float = 0.6) -> np.ndarray:
    """一个气泡：Minnaert 共振，往上翘。"""
    n = sec(d * 5)
    tt = times(n)
    y = np.sin(TAU * np.cumsum(f0 * (1 + rise * tt / d * 0.35)) / SR) * np.exp(-tt / d)
    return fade(y, 0.0008, 0.004)


def water(dur: float, rng, rate: float, lo: float, hi: float, size=(0.004, 0.03), wrap: bool = False) -> np.ndarray:
    """水声就是成堆的气泡：每秒 rate 个，大的低、小的高，大小按幂律撒（小的多）。立体声。"""
    n = sec(dur)
    out = np.zeros((n + sec(0.3), 2))
    for _ in range(int(rng.poisson(rate * dur))):
        u = rng.uniform() ** 0.7
        f = hi * (lo / hi) ** (1 - u)
        d = np.clip(size[0] + (size[1] - size[0]) * (lo / f) ** 0.8 * rng.uniform(0.6, 1.4), 0.002, 0.08)
        b = bubble(rng, f, d, rng.uniform(0.1, 1.2)) * (lo / f) ** 0.35 * rng.uniform(0.15, 1.0) ** 2
        i = int(rng.integers(0, n))
        a = rng.uniform(0.15, 0.85) * np.pi / 2
        j = min(len(out), i + len(b))
        out[i:j, 0] += b[:j - i] * np.cos(a)
        out[i:j, 1] += b[:j - i] * np.sin(a)
    if wrap:
        out[:sec(0.3)] += out[n:]
        out = out[:n]
    out /= np.abs(out).max() + 1e-9
    # 上头那层细碎的水花：成千上万个小得听不出音高的泡，合起来是一片会抖的噪声
    m = len(out)
    fizz = np.stack([bp(white(m, rng), 1.6 * lo, 9000) * (0.35 + 0.65 * np.abs(lfo_noise(m, 26, rng))) for _ in (0, 1)], 1)
    if wrap:
        k = sec(0.2)
        r = np.linspace(0, 1, k)[:, None]
        fizz[:k] = fizz[:k] * r + np.roll(fizz, k, 0)[:k] * (1 - r)
    return out * 0.8 + fizz * 0.09


def splash(rng, dur: float = 0.8, big: float = 0.5) -> np.ndarray:
    """哗：先一片白，再落回去一串泡。"""
    n = sec(dur)
    tt = times(n)
    spray = bp(white(n, rng), 500 - 250 * big, 8500) * (1 - np.exp(-tt / 0.012)) * np.exp(-tt / (0.10 + 0.16 * big))
    spray *= 0.65 + 0.35 * np.abs(lfo_noise(n, 45, rng))
    out = np.stack([spray, spray], 1) * 0.55
    w = water(dur, rng, 70 + 160 * big, 260, 2600)[:n]
    out[:len(w)] += w * (np.exp(-tt / (dur * 0.35)) * np.minimum(1, tt / 0.03))[:len(w), None] * 0.9
    return fade(out, 0.002, 0.08)


def pour(rng, dur: float, up: float = 1.6) -> np.ndarray:
    """往盆里、壶里倒水：水越满，咕噜的调门越高。"""
    n = sec(dur)
    x = np.linspace(0, 1, n)
    src = bp(white(n, rng), 300, 7000)
    lo, hi = reson(src, 520, 5, 1.0), reson(src, 520 * up, 5, 1.0)
    y = (lo * (1 - x) + hi * x) * 0.8 + src * 0.18
    y *= 0.6 + 0.4 * np.abs(lfo_noise(n, 22, rng))
    out = np.stack([y, y], 1) * swell(n, 0.2, 0.4)[:, None] * 0.6
    out += water(dur, rng, 130, 380, 1900)[:n] * swell(n, 0.3, 0.4)[:, None] * 0.7
    return fade(out, 0.02, 0.1)


# ------------------------------------------------------------ 油、纸、布、土 ----

def frying(n: int, rng, hot: float = 1.0) -> np.ndarray:
    """油锅：几千个细小的爆裂叠在一起，不是一片白噪声；上头偶尔崩一个大的。"""
    imp = np.zeros(n)
    k = rng.poisson(5200 * hot * n / SR)
    imp[rng.integers(0, n, k)] = rng.exponential(1.0, k) ** 1.6 * rng.choice([-1, 1], k)
    fine = bp(imp, 2600, 13000) + 0.35 * bp(imp, 900, 2600)
    fine *= 0.7 + 0.3 * lfo_noise(n, 5, rng)
    big = np.zeros(n)
    kb = rng.poisson(26 * hot * n / SR)
    big[rng.integers(0, n, kb)] = rng.exponential(1.0, kb) * rng.choice([-1, 1], kb)
    big = reson(big, 2300, 2.2, 1.0) * 6 + bp(big, 1500, 9000) * 8
    body = bp(white(n, rng), 1500, 10000) * 0.05
    return fine / (fine.std() + 1e-9) * 0.7 + big / (np.abs(big).max() + 1e-9) * 2.2 + body


def crackle(n: int, rng, rate: float, band=(1200, 9000), power: float = 1.8) -> np.ndarray:
    """纸团、枯叶、竹叶、碎石：一个个干脆的小裂声，时密时疏。"""
    env = np.clip(0.55 + 0.6 * lfo_noise(n, 9, rng), 0, None) ** 1.5
    imp = np.zeros(n)
    k = rng.poisson(rate * n / SR)
    at = rng.integers(0, n, k)
    imp[at] = rng.uniform(0.1, 1.0, k) ** power * rng.choice([-1, 1], k) * env[at]
    y = bp(imp, *band) + 0.5 * reson(imp, band[0] * 1.8, 1.6, 1.0)
    return y / (np.abs(y).max() + 1e-9)


def paper(rng, dur: float = 0.4, stiff: float = 0.5) -> np.ndarray:
    """翻一张纸：唰地一下带着脆响。"""
    n = sec(dur)
    x = np.linspace(0, 1, n)
    env = np.sin(np.pi * x ** 0.55) ** 1.4
    sw = bp(white(n, rng), 900 + 900 * stiff, 9500) * env * 0.35
    return fade(sw + crackle(n, rng, 420, (1500, 10000), 2.2) * env * (0.5 + stiff), 0.004, 0.03)


def cloth(rng, dur: float = 0.4, heavy: float = 0.4) -> np.ndarray:
    n = sec(dur)
    x = np.linspace(0, 1, n)
    y = bp(colored(n, rng, -3), 250, 5200 - 2600 * heavy) * np.sin(np.pi * x ** 0.7) ** 1.6
    return fade(y * (0.65 + 0.35 * np.abs(lfo_noise(n, 30, rng))), 0.01, 0.04) * 0.6


def scrub(rng, dur: float, lo: float, hi: float, rough: float = 90.0) -> np.ndarray:
    """蹭：铅笔、粉笔、扫帚、砂纸。rough 是颗粒有多密。"""
    n = sec(dur)
    g = np.abs(lfo_noise(n, rough, rng)) ** 0.8
    x = np.linspace(0, 1, n)
    return fade(bp(white(n, rng), lo, hi) * g * np.sin(np.pi * x) ** 0.5, 0.004, 0.02) * 0.7


def whoosh(rng, dur: float, lo: float, hi: float, at: float = 0.5) -> np.ndarray:
    n = sec(dur)
    x = np.linspace(0, 1, n)
    f = np.exp(-((x - at) / 0.22) ** 2)
    a, b = bp(white(n, rng), lo * 0.6, lo * 1.8), bp(white(n, rng), hi * 0.5, hi * 1.5)
    return fade((a * (1 - f) + b * f) * swell(n, at, 1.4), 0.01, 0.04)


# ------------------------------------------------------------ 机器 ----

def motor(n: int, rng, f0, harm: int = 14, tilt: float = 1.0, rough: float = 0.3) -> np.ndarray:
    """马达、发动机：一串谐波，每一转有一点不匀。f0 可以是数，也可以是一条曲线（赫兹）。"""
    f = np.broadcast_to(np.asarray(f0, dtype=float), (n,)) * (1 + 0.012 * lfo_noise(n, 3, rng))
    ph = TAU * np.cumsum(f) / SR
    y = np.zeros(n)
    for k in range(1, harm + 1):
        y += np.sin(k * ph + rng.uniform(0, TAU)) / k ** tilt * (1 + rough * lfo_noise(n, 7 + k, rng))
    return softclip(y / harm ** 0.4, 1.2)


def engine(n: int, rng, rpm) -> np.ndarray:
    """柴油机：气缸一下一下地炸，进排气的喘，机器盖子跟着抖。rpm 可以是曲线。"""
    f = np.broadcast_to(np.asarray(rpm, dtype=float), (n,)) / 60.0 * 3.0  # 六缸四冲程：一转三下
    ph = np.cumsum(f * (1 + 0.02 * lfo_noise(n, 5, rng))) / SR
    fire = (1 - (ph % 1.0)) ** 7
    cyl = 0.75 + 0.5 * rng.uniform(0, 1, int(ph[-1]) + 2)[ph.astype(int)] + 0.15 * np.sin(TAU * ph / 6 + 1)  # 每一下炸得都不一样
    puff = fire * cyl
    low = lp(puff - puff.mean(), 220) * 2.4
    knock = bp(white(n, rng), 600, 4200) * fire ** 2 * cyl * 0.75
    body = bp(colored(n, rng, -3), 100, 1600) * 0.3
    return low + knock + body + reson(puff - puff.mean(), 95, 4, 0.8)


def car_pass(rng, dur: float = 4.2, speed: float = 1.0, wet: bool = False, stereo_dir: int = 1) -> np.ndarray:
    """一辆车从左开到右：胎噪为主，近的那一下最亮，发动机带多普勒。立体声。"""
    n = sec(dur)
    tt = times(n)
    x = (tt - dur * 0.5) * 13.5 * speed           # 离正前方多少米
    dist = np.sqrt(x ** 2 + 5.0 ** 2)
    g = 5.0 / dist
    near = np.clip(g, 0, 1)
    tire = peak(bp(colored(n, rng, -2.2), 300, 1500), 900, 1.2, 5) * 0.8 + bp(white(n, rng), 1500, 7000 if wet else 4500) * (0.9 if wet else 0.22) * near
    dop = 1.0 / (1.0 + (x / dist) * 11.0 * speed / 343.0)
    mot = bp(motor(n, rng, 62 * speed * dop, 22, 0.45), 90, 1500) * 0.55 + lp(colored(n, rng, -5), 160) * 0.12
    y = (tire + mot) * g ** 1.25
    air = lp(y, 1400)
    y = air * (1 - near ** 0.7) + y * near ** 0.7   # 远的时候高频先没了
    a = (np.clip(x / 26.0, -1, 1) * stereo_dir + 1) * np.pi / 4
    return fade(np.stack([y * np.cos(a), y * np.sin(a)], 1), 0.5, 0.6)


def rolling(n: int, rng, speed: float = 1.0, hard: float = 0.6) -> np.ndarray:
    """小轮子在硬地上滚：旱冰鞋、行李车、手推车。"""
    r = bp(colored(n, rng, -2.5), 180, 2600) * (0.8 + 0.2 * lfo_noise(n, 9, rng))
    seams = crackle(n, rng, 60 * speed, (220, 3400), 1.2) * hard
    whirr = reson(white(n, rng), 1150 * speed, 5, 0.6) * 0.35
    return r * 0.32 + seams * 1.6 + whirr


# ------------------------------------------------------------ 人 ----

VOWEL = {"a": (760, 1240, 2650, 3500), "o": (500, 880, 2550, 3300), "e": (480, 1650, 2550, 3500), "i": (300, 2250, 3000, 3700),
         "u": (340, 720, 2400, 3300), "ai": (640, 1650, 2550, 3500), "ou": (430, 1000, 2400, 3300)}


def voice(notes, rng, size: float = 1.0, breath: float = 0.05, effort: float = 0.5) -> np.ndarray:
    """一口人声：脉冲串（声带）过四个共鸣峰（口腔）。notes 是 [(秒, 时值, 赫兹起, 赫兹止, 元音, 力度)]，两个音之间口型会滑过去。
    size：嗓子有多大，小孩 1.25，女声 1.12，男声 1。effort 越大越像喊。"""
    end = max(t + d for t, d, *_ in notes) + 0.12
    n = sec(end)
    f = np.zeros(n)
    amp = np.zeros(n)
    form = np.zeros((4, n))
    cons = np.zeros(n)
    for t, d, f0, f1, v, g in notes:
        a, b = sec(t), min(n, sec(t + d))
        x = np.linspace(0, 1, b - a)
        f[a:b] = f0 * (f1 / f0) ** x
        amp[a:b] = np.minimum(1, np.minimum(x * d / 0.035, (1 - x) * d / 0.06)) * g * (0.8 + 0.2 * np.sin(np.pi * x))
        for i in range(4):
            form[i, a:b] = VOWEL[v][i] * size * rng.uniform(0.96, 1.04)
        if rng.uniform() < 0.6:
            c = min(b - a, sec(rng.uniform(0.02, 0.06)))
            cons[max(0, a - c // 2):max(0, a - c // 2) + c] += np.hanning(c)[: len(cons[max(0, a - c // 2):max(0, a - c // 2) + c])] * g
    on = np.where(f > 0, np.arange(n), 0)
    np.maximum.accumulate(on, out=on)
    f = f[on]
    f[f == 0] = notes[0][2]
    ks = np.hanning(sec(0.045) | 1)
    ks /= ks.sum()
    sm = lambda z: np.convolve(np.pad(z, len(ks) // 2, mode="edge"), ks, mode="valid")
    f = sm(f) * (1 + 0.006 * lfo_noise(n, 5.5, rng) + 0.004 * lfo_noise(n, 40, rng))
    amp = sm(amp)
    ph = TAU * np.cumsum(f) / SR
    out = np.zeros(n)
    fs = [sm(np.where(form[i, on] > 0, form[i, on], VOWEL[notes[0][4]][i] * size)) for i in range(4)]
    gain, bw = (1.0, 0.75, 0.38, 0.22), (80, 110, 160, 230)
    for k in range(1, 48):
        fk = f * k
        if fk.min() > 6500:
            break
        ak = sum(g / (1 + ((fk - fo) / (w * (1.2 - 0.3 * effort))) ** 2) for g, fo, w in zip(gain, fs, bw))
        out += (ak + 0.02) / k ** (1.05 - 0.75 * effort) * np.sin(k * ph)
    out *= amp
    air = white(n, rng)
    out += (reson(air, 1500 * size, 1.5, 0.6) + bp(air, 1800, 6000) * 0.5) * amp * breath * (0.6 + 0.4 * np.sin(ph))
    out += bp(white(n, rng), 2600, 8500) * cons * 0.10
    return fade(out / (np.abs(out).max() + 1e-9), 0.003, 0.03)


TONES = ((0.0, 0.0), (-4.0, 2.0), (-5.0, -6.0), (3.0, -6.0), (-2.0, -3.0))  # 平、升、降升（多半只降）、去、轻，单位半音


def talk(rng, f0: float, syll: int, rate: float = 5.2, size: float = 1.0, lively: float = 1.0, effort: float = 0.35) -> np.ndarray:
    """说几个字：有声调、有口型、句尾往下掉，听不出是什么字。"""
    t, notes, ks = 0.02, [], list(VOWEL)
    for j in range(syll):
        d = rng.uniform(0.75, 1.3) / rate * (1.35 if j == syll - 1 else 1.0)
        a, b = TONES[int(rng.integers(0, 5))]
        base = f0 * 2 ** (-2.2 * j / max(1, syll) / 12)
        notes.append((t, d * 0.92, base * 2 ** (a * lively / 12), base * 2 ** (b * lively / 12), ks[int(rng.integers(len(ks)))], rng.uniform(0.6, 1.0)))
        t += d
    return voice(notes, rng, size, 0.07, effort)


def crowd(dur: float, rng, people: int, loud: float = 0.4, kids: float = 0.0, busy: float = 0.6) -> np.ndarray:
    """一屋子、一条街的人在说话：真有这么多张嘴，各说各的，听不清哪一句。首尾接得上。立体声，长 dur。"""
    n = sec(dur)
    out = np.zeros((n, 2))
    for i in range(people):
        kid = rng.uniform() < kids
        woman = rng.uniform() < 0.5
        f0 = rng.uniform(260, 370) if kid else rng.uniform(180, 245) if woman else rng.uniform(98, 150)
        size = 1.25 if kid else 1.13 if woman else 1.0
        a = rng.uniform(0.06, 0.94) * np.pi / 2
        far_ = rng.uniform(0.15, 1.0)
        t = rng.uniform(0, 3.0)
        while t < dur:
            y = talk(rng, f0, int(rng.integers(2, 12)), rng.uniform(4.4, 6.4), size, 1.0 + kid * 0.4, loud) * far_ ** 1.4
            y = lp(y, 1300 + 4200 * far_)
            at = (sec(t) + np.arange(len(y))) % n
            out[at, 0] += y * np.cos(a)
            out[at, 1] += y * np.sin(a)
            t += len(y) / SR + rng.exponential(1.6 * (1.4 - busy)) + 0.15
    return out / (np.abs(out).max() + 1e-9)


def laugh(rng, f0: float, size: float = 1.0, count: int = 6) -> np.ndarray:
    notes, t = [], 0.02
    for i in range(count):
        d = rng.uniform(0.085, 0.12)
        f = f0 * (1.35 - 0.07 * i) * rng.uniform(0.95, 1.05)
        notes.append((t, d, f * 1.06, f * 0.9, "a", 1.0 - 0.11 * i))
        t += d + rng.uniform(0.05, 0.08)
    return voice(notes, rng, size, 0.35, 0.45)
