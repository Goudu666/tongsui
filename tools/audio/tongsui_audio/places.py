"""各处的声音：29 张图里的人、车、机器、牲口，和从喇叭里、戏台上、窗户里飘出来的音乐。

两条规矩：
  - 靠在一个地方的声音（油锅、马达、喇叭）是单声道，左右和远近由游戏里的声景来摆（soundscape.gd）；
    到处都是的（雨、人声、海）才是立体声。
  - 现场的音乐弹的都是主题（music.py 的 Q_FULL / M_FULL）：转马上的风琴、街机里的滴滴嘟嘟、戏台上的唢呐，
    都是那句「小皮球，架脚踢」换了身衣裳。走遍一座城，听见的是同一支歌。
"""
from __future__ import annotations

import numpy as np

from . import inst, mat, tape
from .dsp import (SR, TAU, Mix, bp, colored, fade, far, hp, lfo_noise, loop_wrap, loop_xfade, lp, midi, moving_band, peak,
                  reson, reverb, rng_for, sec, shelf, softclip, swell, times, to_stereo, white)
from .sampler import _note as note


def norm(x: np.ndarray, to: float = 1.0) -> np.ndarray:
    return x * (to / (np.abs(x).max() + 1e-9))


def mono(x: np.ndarray) -> np.ndarray:
    return x.mean(axis=1) if x.ndim == 2 else x


def scatter(n: int, rng, rate: float, make, gain=(0.2, 1.0), power: float = 1.5, pan: float = 0.9) -> np.ndarray:
    """往一段循环里撒点：每秒 rate 个，尾巴绕回开头。make(rng) 给一个单声道的小声音。"""
    out = np.zeros((n, 2))
    for _ in range(max(1, int(rng.poisson(rate * n / SR)))):
        y = make(rng)
        g = gain[0] + (gain[1] - gain[0]) * rng.uniform() ** power
        a = (rng.uniform(-pan, pan) + 1) * np.pi / 4
        at = (int(rng.integers(0, n)) + np.arange(len(y))) % n
        np.add.at(out, (at, 0), y * g * np.cos(a))
        np.add.at(out, (at, 1), y * g * np.sin(a))
    return out


def wide(make, *names) -> np.ndarray:
    """左右各来一份不一样的，就有宽度。"""
    return np.stack([make(rng_for(n)) for n in names], axis=1)


# ============================================================ 天和水 ====

def _drops(n: int, rng, rate: float, lo: float, hi: float, power: float) -> np.ndarray:
    """雨点：每一滴是一声很短的「嗒」，大小差得很远；密到数不清就成了雨。"""
    imp = np.zeros(n)
    k = rng.poisson(rate * n / SR)
    imp[rng.integers(0, n, k)] = rng.uniform(0, 1, k) ** power * rng.choice([-1.0, 1.0], k)
    return bp(imp, lo, hi)


def rain(heavy: bool = False) -> np.ndarray:
    """雨打在地上、树上、棚子上。大雨多一层哗哗的底和水花。"""
    d = 20
    n = sec(d + 3)

    def side(rng):
        fine = _drops(n, rng, 6000 if heavy else 2400, 1200, 9500, 3.0)
        mid = _drops(n, rng, 420 if heavy else 190, 600, 5500, 2.2)
        big = _drops(n, rng, 40 if heavy else 16, 300, 3200, 1.2)
        body = bp(colored(n, rng, -3.5), 350, 8000)
        g = 1 + 0.12 * lfo_noise(n, 0.35, rng)
        s = lambda x: x / x.std()
        return (s(fine) * 0.45 + s(mid) * 0.42 + s(big) * 0.2 + s(body) * (0.55 if heavy else 0.28)) * g

    y = wide(side, "rain_l%d" % heavy, "rain_r%d" % heavy)
    rng = rng_for("rain_drip%d" % heavy)
    out = loop_xfade(y / y.std() * 0.1, 3.0)
    drip = scatter(len(out), rng, 5 if heavy else 2.2, lambda r: mat.bubble(r, r.uniform(700, 2200), 0.012, 0.8), (0.03, 0.22))
    return out + drip


def rain_in() -> np.ndarray:
    """屋里听外头的雨：墙把高的挡掉，窗玻璃上还是一颗一颗的，窗台铁皮上滴答。"""
    rng = rng_for("rain_in2")
    out = mono(rain(True))
    n = len(out)
    far_ = np.stack([lp(out, 900), np.roll(lp(out, 900), sec(0.7))], 1)
    pane = scatter(n, rng, 26, lambda r: mat.struck("glass", r.uniform(1500, 3200), r, 0.4, 0.05), (0.05, 0.5), 3.0) * 0.10
    sill = scatter(n, rng, 2.6, lambda r: mat.struck("tin", r.uniform(420, 700), r, 0.5, 0.12), (0.2, 1.0), 1.5, 0.4) * 0.10
    hiss = np.stack([bp(out, 1500, 6000), np.roll(bp(out, 1500, 6000), sec(1.1))], 1) * 0.16
    return far_ + pane + sill + hiss


def waves(kind: str) -> np.ndarray:
    """拍岸的水。river 海河：石头岸上小浪一下一下舔；lake 湖：更轻更慢；sea 海：一道浪卷上来、碎开、退下去嘶嘶响。"""
    d, every, big = {"river": (24, 3.0, 0.35), "lake": (24, 4.0, 0.2), "sea": (36, 9.0, 1.0)}[kind]
    rng = rng_for("waves_" + kind)
    n = sec(d)
    out = np.zeros((n, 2))
    m = sec(every * (1.35 if kind == "sea" else 1.3))
    for i in range(int(d / every)):
        x = np.linspace(0, 1, m)
        up = np.where(x < 0.32, (x / 0.32) ** 2.2, np.exp(-(x - 0.32) / (0.16 if kind == "sea" else 0.13)))
        back = np.clip((x - 0.35) / 0.2, 0, 1) * np.exp(-np.clip(x - 0.5, 0, 1) / 0.2)
        g = rng.uniform(0.55, 1.0)
        at = (sec((i + rng.uniform(-0.22, 0.22)) * every) + np.arange(m)) % n
        for c in (0, 1):
            crash = colored(m, rng, -3) * up
            crash = bp(crash, 90 if big > 0.5 else 260, 3200 if big > 0.5 else 5000) + (0.12 if big > 0.5 else 0.4) * bp(white(m, rng), 1500, 9000) * up ** 1.6
            fizz = _drops(m, rng, 5200, 2500, 13000, 3.0)
            crash = crash / (crash.std() + 1e-9) * 0.25 + fizz / fizz.std() * back * (0.10 + 0.08 * big)
            np.add.at(out, (at, c), crash * g)
    lapping = mat.water(d, rng, 90 if kind == "river" else 60 if kind == "lake" else 30, 260, 1900, wrap=True)
    flow = wide(lambda r: bp(colored(n + sec(2), r, -3), 180, 3200), "wv_l" + kind, "wv_r" + kind)
    flow = loop_xfade(flow, 2.0)
    flow = np.pad(flow, ((0, n - len(flow)), (0, 0)), mode="wrap") if len(flow) < n else flow[:n]
    mixw = {"river": (0.7, 0.55, 0.10), "lake": (0.55, 0.5, 0.05), "sea": (1.0, 0.05, 0.022)}[kind]
    return out / out.std() * 0.1 * mixw[0] + lapping / lapping.std() * 0.1 * mixw[1] + flow / flow.std() * mixw[2]


def creek() -> np.ndarray:
    """浅溪：真流水打底，石头缝里大大小小的泡，咕噜咕噜一直不停。"""
    rng = rng_for("creek2")
    n = sec(13)
    a = np.stack([tape.loop("tap", 0.5, 13, rng, 0.05), np.roll(tape.loop("tap", 1.0, 13, rng, 0.05), sec(5.3))], 1)[:n]
    a = shelf(shelf(a, 2500, -11), 500, 5, False)
    a *= (1 + 0.35 * lfo_noise(n, 2.5, rng) * np.sin(np.pi * np.arange(n) / n) ** 0.3)[:, None]
    b = mat.water(13, rng, 240, 300, 1500, (0.004, 0.016), True)
    return a / a.std() * 0.1 + b / b.std() * 0.055


def wind_field() -> np.ndarray:
    """玉米地：风过去，叶子一片片刮着叶子。"""
    d = 22
    n = sec(d + 3)
    r0 = rng_for("field_gust")
    g = np.clip(0.45 + 0.55 * lfo_noise(n, 0.22, r0), 0.05, None) ** 1.6

    def side(rng):
        leaf = mat.crackle(n, rng, 1500, (1800, 9000), 2.4)
        air = moving_band(n, rng, 300, 1100, 0.2)
        return leaf / leaf.std() * 0.1 * g + air / air.std() * 0.05 * (0.4 + 0.6 * g) + bp(white(n, rng), 2500, 9000) * 0.03 * g

    return loop_xfade(wide(side, "field_l", "field_r"), 3.0)


def traffic() -> np.ndarray:
    """街上的车：一辆辆真开过去，远的是一片，近的有轮子声。"""
    rng = rng_for("traffic2")
    d = 28
    n = sec(d)
    out = np.zeros((n, 2))
    for i in range(9):
        y = mat.car_pass(rng, rng.uniform(4.5, 7.5), rng.uniform(0.6, 1.05), False, 1 if i % 2 else -1)
        near = rng.uniform(0.25, 1.0)
        y = y * near if near > 0.6 else lp(y, 1500) * near
        at = (sec((i + rng.uniform(-0.3, 0.3)) * d / 9) + np.arange(len(y))) % n
        out[at] += y
    bed = loop_xfade(wide(lambda r: bp(colored(sec(d + 3), r, -3), 180, 1400), "tr_l", "tr_r"), 3.0)[:n]
    return hp(out / out.std() * 0.1 + bed / bed.std() * 0.03, 110)


# ============================================================ 人 ====

def crowd(kind: str) -> np.ndarray:
    """一群人。street 街市（近、杂、有喊的）；hall 大厅（远、有回声）；hush 压着嗓子；kids 一操场孩子。"""
    d, people, loud, kids, busy = {"street": (22, 26, 0.5, 0.15, 0.75), "hall": (22, 22, 0.35, 0.1, 0.7),
                                   "hush": (22, 5, 0.12, 0.2, 0.25), "kids": (20, 24, 0.8, 1.0, 0.75)}[kind]
    rng = rng_for("crowd_" + kind)
    y = mat.crowd(d, rng, people, loud, kids, busy)
    n = len(y)
    if kind == "street":  # 走路蹭地、放东西
        y = y + scatter(n, rng, 5, lambda r: mat.scrub(r, r.uniform(0.08, 0.16), 500, 4500), (0.02, 0.12)) \
            + scatter(n, rng, 0.8, lambda r: mat.struck("plank", r.uniform(160, 420), r, 0.5), (0.02, 0.10))
    if kind == "kids":
        y = y + scatter(n, rng, 0.9, lambda r: mat.laugh(r, r.uniform(330, 430), 1.25, int(r.integers(3, 7))), (0.1, 0.5)) \
            + scatter(n, rng, 0.7, lambda r: mat.talk(r, r.uniform(380, 480), int(r.integers(1, 3)), 3.2, 1.25, 1.4, 0.95), (0.15, 0.6)) \
            + scatter(n, rng, 7, lambda r: mat.scrub(r, r.uniform(0.05, 0.10), 300, 4000), (0.02, 0.14))
    wet, rt = {"street": (0.12, 0.5), "hall": (0.55, 2.2), "hush": (0.4, 1.4), "kids": (0.18, 0.7)}[kind]
    y = loop_wrap(np.stack([reverb(y[:, c], rt, wet, 3600, 40 + c).mean(1) for c in (0, 1)], 1), n)
    return y


def hawker(i: int) -> np.ndarray:
    """吆喝：头一个字起得高，最后一个字拖长了往下甩。不是真的词。"""
    rng = rng_for("hawk%d" % i)
    f0, size = [(196, 1.0), (262, 1.13), (174, 0.98), (238, 1.12)][i]
    line = [
        [(0.0, 0.26, 1.0, 1.12, "a", 0.8), (0.28, 0.22, 1.12, 1.12, "i", 0.7), (0.54, 0.30, 1.33, 1.33, "o", 0.9), (0.88, 1.25, 1.33, 0.84, "e", 1.0)],
        [(0.0, 0.2, 1.33, 1.33, "ai", 0.9), (0.22, 0.9, 1.5, 1.0, "a", 1.0), (1.3, 0.18, 1.0, 1.12, "u", 0.7), (1.5, 0.95, 1.33, 0.89, "ou", 0.95)],
        [(0.0, 0.16, 1.0, 1.0, "o", 0.8), (0.18, 0.16, 1.0, 1.0, "o", 0.8), (0.42, 0.16, 1.18, 1.18, "i", 0.8), (0.6, 0.16, 1.18, 1.0, "a", 0.8), (0.8, 1.3, 1.5, 0.75, "ai", 1.0)],
        [(0.0, 0.7, 0.89, 1.33, "a", 0.9), (0.75, 0.2, 1.33, 1.33, "i", 0.8), (0.98, 1.1, 1.5, 1.0, "a", 1.0)],
    ][i]
    y = mat.voice([(t + 0.02, d, f0 * a, f0 * b, v, g) for t, d, a, b, v, g in line], rng, size, 0.05, 0.85)
    return far(y, 0.22, 0.7, 60 + i)


def kid_call(i: int) -> np.ndarray:
    rng = rng_for("kid%d" % i)
    if i == 2:
        a = mat.laugh(rng, 390, 1.25, 7)
        mx = Mix(2.0)
        mx.add(a, 0.0, 0.8, -0.2), mx.add(mat.laugh(rng, 340, 1.22, 5), 0.35, 0.6, 0.3)
        return far(mx.mono(), 0.2, 0.6, 66)
    y = mat.voice([(0.02, 0.16, 420, 470, "ai", 0.8), (0.24, 0.62, 520, 400, "a" if i else "ou", 1.0)], rng, 1.25, 0.06, 0.95)
    return far(y, 0.28, 0.7, 64 + i)


def announce(kind: str) -> np.ndarray:
    """喇叭里的通知：先「叮咚」，再说几句听不清的。车站的大厅回声重，车上的就在头顶。"""
    rng = rng_for("announce_" + kind)
    big = kind == "station"
    mx = Mix(9)
    for i, m in enumerate((78, 81, 74) if big else (76, 71)):
        mx.add(note(0, 11, m, 88, 0.5, 1.6), 0.05 + i * 0.42, 0.9)
    t = 1.9 if big else 1.1
    for k in (9, 7) if big else (7,):
        y = mat.talk(rng, 225, k, 4.6, 1.14, 0.8, 0.45)
        mx.add(y, t, 0.8)
        t += len(y) / SR + 0.35
    y = softclip(bp(mx.mono(), 380, 3600, 3) * 2.0, 1.3)
    y = y[: sec(t + 0.4)]
    return reverb(y, 2.6, 0.5, 2600, 71) if big else reverb(y, 0.3, 0.12, 4000, 72)


# ============================================================ 机器和屋子 ====

def fryer() -> np.ndarray:
    """鏊子、油锅：一片细密的滋啦，上头噼啪崩两下。"""
    rng = rng_for("fryer")
    y = mat.frying(sec(14), rng)
    return loop_xfade(shelf(y, 6000, -4) * (0.85 + 0.15 * lfo_noise(sec(14), 0.6, rng)), 2.0)


def kitchen() -> np.ndarray:
    """饭店后厨：猛火灶呼呼地烧，抽油烟机嗡着，锅里爆着，远处有人刷碗。"""
    rng = rng_for("kitchen")
    n = sec(20)
    fire = bp(colored(n, rng, -3), 120, 1600) * (0.8 + 0.2 * lfo_noise(n, 11, rng)) * (0.8 + 0.2 * lfo_noise(n, 0.4, rng))
    fan = mat.motor(n, rng, 49, 18, 0.9, 0.12) * 0.25
    wok = mat.frying(n, rng, 0.7)
    wok *= np.clip(0.45 + 0.8 * lfo_noise(n, 0.35, rng), 0.05, 1.2)
    y = loop_xfade(to_stereo(fire / fire.std() * 0.05 + fan * 0.05, 0.2) + to_stereo(wok / wok.std() * 0.028, -0.35), 2.0)
    d = reverb(tape.loop("dishes", 1.0, 16.5, rng, 0.03), 0.7, 0.35, 4000, 81)
    d = loop_wrap(d, len(y)) if len(d) > len(y) else np.pad(d, ((0, len(y) - len(d)), (0, 0)))
    return y + d / d.std() * 0.055


def bathhouse() -> np.ndarray:
    """澡堂：大池子的水、淋浴哗哗地冲，瓷砖把什么都拖得老长，屋顶上往下滴。"""
    rng = rng_for("bathhouse")
    n = sec(13.4)
    shower = tape.loop("tap", 1.0, 13.4, rng, 0.12)
    pool = mono(mat.water(14, rng, 40, 240, 900, wrap=True))[:n]
    drip = mono(scatter(n, rng, 1.1, lambda r: mat.bubble(r, r.uniform(600, 1500), 0.03, 0.9), (0.3, 1.0)))
    y = shower / shower.std() * 0.05 + pool / pool.std() * 0.05 + drip * 0.35
    return loop_wrap(reverb(y, 3.0, 0.7, 3400, 82, dry=0.55), n)


def bus_run() -> np.ndarray:
    """公交车里：发动机就在盖子底下，窗玻璃和扶手一路哆嗦。车一直开着。"""
    rng = rng_for("bus_run")
    n = sec(22)
    rpm = 900 + 260 * lfo_noise(n, 0.10, rng)
    e = mat.engine(n, rng, rpm)
    e = hp(e, 85)
    shake = np.clip(0.4 + 0.6 * lfo_noise(n, 0.8, rng), 0, None)
    rattle = mat.crackle(n, rng, 90, (1800, 7000), 1.6) * shake
    road = bp(colored(n, rng, -3), 150, 1800)
    y = e / e.std() * 0.06 + road / road.std() * 0.05 + rattle * 0.16
    return loop_xfade(np.stack([y, lp(y, 3500) + mat.crackle(n, rng, 60, (1500, 6000), 1.6) * shake * 0.08], 1), 2.5)


def bus_idle() -> np.ndarray:
    """街上停着的公交车，突突突。"""
    rng = rng_for("bus_idle")
    return loop_xfade(hp(mat.engine(sec(12), rng, 640), 90), 2.0)


def rink_roll() -> np.ndarray:
    """旱冰场：一圈圈轮子从左到右，水磨石地上咕隆咕隆，偶尔一个急停。"""
    rng = rng_for("rink_roll")
    n = sec(20)
    out = np.zeros((n, 2))
    for i in range(9):
        m = sec(rng.uniform(2.5, 5.0))
        y = mat.rolling(m, rng, rng.uniform(0.8, 1.3), 0.7) * swell(m, 0.5, 0.8)
        a = np.linspace(-1, 1, m) * (1 if i % 2 else -1) * 0.8
        s = np.stack([y * np.cos((a + 1) * np.pi / 4), y * np.sin((a + 1) * np.pi / 4)], 1)
        np.add.at(out, (int(rng.integers(0, n)) + np.arange(m)) % n, s * rng.uniform(0.4, 1.0))
    out += scatter(n, rng, 0.35, lambda r: mat.scrub(r, r.uniform(0.2, 0.4), 700, 5000, 220), (0.3, 0.7))
    return loop_wrap(reverb(mono(out), 1.6, 0.35, 3800, 83), n) * 0.6 + out * 0.6


def wheel_turn() -> np.ndarray:
    """摩天轮：一台老电机，铁架子转到老地方就吱扭一声。"""
    rng = rng_for("wheel_turn")
    n = sec(18)
    y = mat.motor(n, rng, 37, 26, 0.8, 0.2) * 0.35 + bp(colored(n, rng, -3), 200, 1500) * 0.03
    y = loop_xfade(y, 2.0)
    for t in (2.1, 7.4, 12.7):
        m = sec(0.9)
        f = 640 * (1 + 0.16 * np.sin(np.linspace(0, np.pi, m))) * (1 + 0.02 * lfo_noise(m, 30, rng))
        saw = 2 * ((np.cumsum(f) / SR) % 1) - 1
        c = (reson(saw, 1300, 5) + 0.6 * reson(saw, 2600, 6)) * swell(m, 0.4, 1.2) * (0.6 + 0.4 * np.abs(lfo_noise(m, 40, rng)))
        y[sec(t): sec(t) + m] += c * 0.16
    return y


def home_air() -> np.ndarray:
    """家里没人说话的时候：墙外头的街，隔壁的电视和说话声只剩个嗡嗡的底，水管里偶尔走一趟水。"""
    rng = rng_for("home_air")
    d = 34.0
    n = sec(d)
    mx = Mix(d)
    for p in (-0.5, 0.5):
        y = hp(bp(colored(n, rng, -2.5), 110, 420), 110)
        mx.add(y / y.std() * 0.05 * (0.75 + 0.25 * lfo_noise(n, 0.25, rng)), 0.0, 1.0, p)
        y = bp(white(n, rng), 300, 3000)  # 屋里空气
        mx.add(y / y.std() * 0.0035, 0.0, 1.0, p)
    for t, f, k, p in ((1.0, 120, 11, -0.6), (5.2, 205, 9, -0.6), (12.5, 135, 14, -0.6), (19.0, 118, 7, 0.5), (24.0, 210, 12, 0.5)):
        mx.add(lp(mat.talk(rng, f, k, 4.6, 1.05, 1.1), 480), t, 0.17, p)
    y = lp(mono(mat.water(3.0, rng, 60, 260, 900))[: sec(3.0)], 900) * swell(sec(3.0), 0.3, 0.6)
    mx.add(norm(y), 15.5, 0.05, 0.7)
    return loop_xfade(mx.buf[:n], 2.0)


def upstairs(k: int) -> np.ndarray:
    """楼上的动静，隔着一层楼板：0 弹珠落地，一串越跳越密；1 拖了一下椅子；2 谁放下个重东西。"""
    rng = rng_for("upstairs%d" % k)
    mx = Mix(2.6)
    if k == 0:
        t, gap = 0.02, 0.34
        while gap > 0.018 and t < 2.0:
            mx.add(mat.struck("stone", 1150, rng, 0.8, 0.05), t, 0.4 + gap), mx.add(mat.struck("plank", 180, rng, 0.7, 0.1), t, 0.5 * (0.3 + gap))
            t += gap
            gap *= 0.76
        cut = 1900
    elif k == 1:
        n = sec(0.75)
        r = 95 * (1 + 0.35 * lfo_noise(n, 7, rng))
        p = np.diff(np.floor(np.cumsum(r) / SR), prepend=0.0) * rng.uniform(0.5, 1.0, n)
        mx.add(norm(reson(p, 240, 4) + 0.6 * reson(p, 610, 5)) * swell(n, 0.4), 0.02, 0.8)
        mx.add(mat.struck("plank", 120, rng, 0.8, 0.2), 0.85, 0.6)
        cut = 800
    else:
        mx.add(mat.struck("plank", 72, rng, 1.0, 0.3), 0.02, 1.0), mx.add(mat.struck("plank", 95, rng, 0.8, 0.2), 0.42, 0.5)
        cut = 420
    return reverb(lp(mx.mono(), cut), 0.5, 0.2, 1500, 211)


def pipe() -> np.ndarray:
    """楼上用了水，管子里哗啦啦下来一趟，末了咕噜一声。"""
    rng = rng_for("pipe")
    n = sec(3.4)
    y = mono(mat.water(3.4, rng, 220, 420, 1500))[:n]
    y = norm(reson(y, 330, 2.0) + 0.7 * reson(y, 820, 2.5) + 0.3 * y) * swell(n, 0.18, 0.5)
    mx = Mix(4.0)
    mx.add(lp(y, 1700), 0.02, 0.7)
    for i in range(4):
        mx.add(mat.bubble(rng, 210 + 40 * i, 0.05, 0.8), 2.9 + i * 0.12, 0.35)
    return fade(mx.mono(), 0.05, 0.2)


def hum(kind: str) -> np.ndarray:
    """通了电的东西。freezer 冰柜；office 写字楼的空调和灯管；net 网吧一屋子风扇和键盘；ward 病房；fan 摇头电扇。"""
    rng = rng_for("hum_" + kind)
    n = sec(16)
    if kind == "freezer":
        y = mat.motor(n, rng, 50, 10, 1.1, 0.08) * 0.5 + bp(colored(n, rng, -3), 200, 1800) * 0.05
        y += mono(scatter(n, rng, 0.5, lambda r: mat.struck("tin", r.uniform(300, 600), r, 0.4, 0.1), (0.02, 0.06)))
    elif kind == "fan":  # 摇头：转过来近、转过去远，叶片切风
        s = 0.5 + 0.5 * np.sin(TAU * np.arange(n) / sec(7))
        blade = 1 + 0.35 * np.sin(TAU * 58 * times(n))
        y = bp(colored(n, rng, -3), 180, 3000) * blade * (0.35 + 0.65 * s) * 0.12 + mat.motor(n, rng, 58, 6, 1.2, 0.05) * 0.1
        return loop_xfade(y, 2.0)  # 剩 14 秒，正好摇两个来回
    else:
        air = bp(colored(n, rng, -3), 160, {"office": 2200, "net": 2800, "ward": 1500}[kind])
        y = air / air.std() * {"office": 0.03, "net": 0.022, "ward": 0.05}[kind] + mat.motor(n, rng, 100, 5, 1.2, 0.05) * {"office": 0.03, "net": 0.035, "ward": 0.012}[kind]
        if kind in ("office", "net"):
            keys = mono(scatter(n, rng, 13 if kind == "net" else 4, key_click, (0.15, 1.0)))
            y += far_mono(keys, 0.35) * (0.22 if kind == "net" else 0.12)
    return loop_xfade(y, 2.0)


def far_mono(x: np.ndarray, amount: float) -> np.ndarray:
    return mono(far(x, amount, 0.6, 85))[: len(x)]


def key_click(rng) -> np.ndarray:
    """键盘上按一下：塑料帽落底，再弹回来。"""
    a = mat.struck("plastic", rng.uniform(420, 900), rng, 0.8, 0.05)
    b = mat.struck("plastic", rng.uniform(900, 1500), rng, 0.6, 0.03) * 0.35
    out = np.zeros(sec(0.14))
    out[: len(a)] += a
    at = sec(rng.uniform(0.05, 0.08))
    out[at: at + len(b)] += b
    return out


def stove() -> np.ndarray:
    """冬天屋里的煤炉子：呼呼的，煤块偶尔裂一下，炉子上的壶轻轻响。"""
    rng = rng_for("stove")
    n = sec(16)
    y = bp(colored(n, rng, -4), 90, 700) * (0.8 + 0.2 * lfo_noise(n, 6, rng)) * 0.05
    y += mat.crackle(n, rng, 7, (900, 6000), 1.6) * 0.22 + bp(white(n, rng), 3500, 8000) * 0.004 * (1 + 0.4 * lfo_noise(n, 1, rng))
    return loop_xfade(y, 2.0)


def factory() -> np.ndarray:
    """厂房墙外：冲床一下一下，皮带转着。"""
    rng = rng_for("factory")
    beat = 1.6
    n = sec(beat * 8)
    y = mat.motor(n, rng, 24, 30, 0.9, 0.2) * 0.12 + bp(colored(n, rng, -3), 120, 1500) * 0.03
    k = sec(0.4)
    y[:k] = y[:k] * np.linspace(0, 1, k) + y[-k:] * np.linspace(1, 0, k)
    mx = Mix(beat * 8)
    mx.add(y, 0)
    for i in range(8):
        mx.add(mat.struck("plank", 62, rng, 0.9, 0.4), i * beat + 0.3, 0.7)
        mx.add(mat.struck("pan", 240 * rng.uniform(0.98, 1.02), rng, 0.8, 0.6), i * beat + 0.31, 0.35)
        mx.add(mat.scrub(rng, 0.35, 1800, 7000), i * beat + 0.75, 0.10)
    return loop_wrap(mono(far(mx.mono(), 0.45, 1.6, 86)), n)


def frogs() -> np.ndarray:
    """夏夜的蛙：一只起头，一塘跟着。"""
    rng = rng_for("frogs")
    n = sec(20)

    def croak(r):
        f, k, gap = r.uniform(650, 1050), int(r.integers(2, 5)), r.uniform(0.17, 0.24)
        out = np.zeros(sec(k * gap + 0.2))
        for i in range(k):
            m = sec(0.12)
            tt = times(m)
            p = (0.5 + 0.5 * np.sin(TAU * r.uniform(68, 78) * tt)) ** 3
            b = (np.sin(TAU * f * (1 + 0.12 * tt / 0.12) * tt) + 0.5 * np.sin(TAU * f * 2.1 * tt)) * p * np.sin(np.pi * tt / 0.12) ** 0.7
            out[sec(i * gap): sec(i * gap) + m] += b
        return out

    dens = scatter(n, rng, 2.6, croak, (0.05, 1.0), 2.0)
    return loop_wrap(np.stack([mono(far(dens[:, c], 0.3, 0.8, 87 + c)) for c in (0, 1)], 1), n)


def pages() -> np.ndarray:
    """阅览室：翻书、铅笔、挪一下椅子，和一屋子人不说话的那种静。"""
    rng = rng_for("pages")
    n = sec(24)
    air = loop_xfade(wide(lambda r: bp(colored(sec(26), r, -4), 90, 900), "pg_l", "pg_r"), 2.0)[:n]
    y = scatter(n, rng, 0.45, lambda r: mat.paper(r, r.uniform(0.3, 0.6), r.uniform(0.2, 0.6)), (0.2, 1.0)) * 0.6
    y += scatter(n, rng, 0.25, lambda r: pencil(r, int(r.integers(4, 12))), (0.1, 0.5))
    y += scatter(n, rng, 0.08, lambda r: mat.scrub(r, r.uniform(0.2, 0.5), 250, 2200, 60), (0.3, 0.7))
    return air / air.std() * 0.004 + loop_wrap(np.stack([mono(reverb(y[:, c], 1.5, 0.4, 3500, 88 + c)) for c in (0, 1)], 1), n)


def pencil(rng, strokes: int) -> np.ndarray:
    """写字：一笔一笔，长长短短，写几个字停一停。"""
    out = []
    for _ in range(strokes):
        d = rng.uniform(0.05, 0.16)
        out.append(mat.scrub(rng, d, 1300, rng.uniform(4500, 7500), 160) * rng.uniform(0.5, 1.0))
        out.append(np.zeros(sec(rng.uniform(0.02, 0.06) + (0.12 if rng.uniform() < 0.2 else 0))))
    return np.concatenate(out)


# ============================================================ 现场的音乐：全是主题 ====

def _theme(bars: tuple[int, int], shift: int = 0, triple: bool = False):
    """主题从第几小节到第几小节，两条旋律合成一条：[(拍, 时值, midi, 是不是青)]，拍从 0 起。
    triple：四拍改三拍（转马的华尔兹）：每小节头两拍的地方占两拍，后两拍挤进一拍。"""
    from .music import M_FULL, P, Q_FULL
    out = []
    for who, line in ((True, Q_FULL), (False, M_FULL)):
        for b, d, deg, o in line:
            if not bars[0] * 4 <= b < bars[1] * 4:
                continue
            b -= bars[0] * 4
            if triple:
                f = lambda x: (x // 4) * 3 + (min(x % 4, 2.0) + max(0.0, x % 4 - 2.0) * 0.5)
                b, d = f(b), max(0.4, f(b + d) - f(b) if (b + d) % 4 else (b // 4 + 1) * 3 - f(b))
            out.append((b, d, P(deg, o) + shift, who))
    if bars[1] == 16:  # 最后那个合音两边一样，留一个
        last = max(b for b, *_ in out)
        out = [x for x in out if x[0] < last or x[3]]
    return sorted(out)


CHORDS = {  # 每小节的低音和三个和弦音
    "D": (38, (62, 66, 69)), "Bm": (35, (62, 66, 71)), "G": (43, (62, 67, 71)), "F#m": (42, (61, 66, 69)),
    "A": (45, (61, 64, 69)), "Em": (40, (64, 67, 71)),
}
PROG16 = ["D", "Bm", "G", "A", "D", "Bm", "G", "A", "G", "D", "Em", "A", "D", "Bm", "G", "D"]


def _play(mx: Mix, spb: float, notes, bank: int, prog: int, vel: int, gain: float, tail: float = 0.3, legato: float = 0.95, shift: int = 0):
    for b, d, m, *_ in notes:
        mx.add(note(bank, prog, int(m) + shift, vel, round(d * spb * legato, 3), tail), b * spb, gain)


def _speaker(y: np.ndarray, lo: float, hi: float, drive: float) -> np.ndarray:
    """从喇叭里出来：两头削掉，中间鼓一点，推得有点破。"""
    y = bp(norm(mono(y)), lo, hi, 3)
    return softclip(peak(y, 1600, 1.0, 4) * drive, 1.2)


def mus_carousel() -> np.ndarray:
    """转马：手摇风琴的华尔兹，嘣—嚓嚓。"""
    spb = 60 / 168
    n = sec(16 * 3 * spb)
    mx = Mix(16 * 3 * spb + 1)
    _play(mx, spb, _theme((0, 16), 12, True), 0, 20, 92, 0.5, 0.12)
    _play(mx, spb, _theme((0, 16), 24, True), 0, 78, 70, 0.16, 0.12)
    _play(mx, spb, _theme((0, 16), 12, True), 0, 9, 74, 0.22, 1.0)
    for i, c in enumerate(PROG16):
        lo, ch = CHORDS[c]
        _play(mx, spb, [(i * 3, 0.8, lo + 12)], 0, 20, 80, 0.45, 0.1)
        for k in (1, 2):
            _play(mx, spb, [(i * 3 + k, 0.35, m) for m in ch], 0, 20, 64, 0.2, 0.08)
        mx.add(note(128, 0, 35, 70, 0.1, 0.4), i * 3 * spb, 0.35)
        for k in (1, 2):
            mx.add(note(128, 0, 42, 60, 0.05, 0.15), (i * 3 + k) * spb, 0.2)
    y = loop_wrap(mx.mono(), n)
    wob = 1 + 0.10 * np.sin(TAU * np.arange(n) / n * round(n / SR * 0.35))  # 台子转着，声音近一下远一下
    return _speaker(y * wob, 160, 7500, 1.0)


def _chip(m: float, d: float, duty: float = 0.5, vib: float = 0.0) -> np.ndarray:
    n = sec(d)
    f = midi(m) * (1 + vib * np.sin(TAU * 6 * times(n)))
    ph = (np.cumsum(f) / SR) % 1.0
    y = np.where(ph < duty, 1.0, -1.0) - (2 * duty - 1)
    return fade(lp(y, 9000) * np.exp(-times(n) / (d * 1.2)), 0.001, 0.006)


def mus_chip() -> np.ndarray:
    """街机厅：一台机子放着主题的方波版，旁边几台各打各的，嘀嘀嘟嘟。"""
    rng = rng_for("mus_chip")
    spb = 60 / 150
    n = sec(16 * 4 * spb)
    mx = Mix(16 * 4 * spb + 1)
    for b, d, m, q in _theme((0, 16), 12):
        mx.add(_chip(m, d * spb * 0.9, 0.25 if q else 0.5, 0.004), b * spb, 0.20)
    for i, c in enumerate(PROG16):
        lo, ch = CHORDS[c]
        for k in range(8):
            mx.add(_chip(lo + (12 if k % 2 else 0), spb * 0.4), (i * 4 + k * 0.5) * spb, 0.16)
            mx.add(_chip(ch[k % 3] + 12, spb * 0.2, 0.125), (i * 4 + k * 0.5) * spb, 0.07)
    y = mx.mono()
    out = np.zeros(len(y))
    for _ in range(26):  # 别的机子：吃金币、打中、死了
        kind = int(rng.integers(0, 4))
        b = Mix(0.1)
        base = rng.uniform(60, 84)
        if kind == 0:
            b.add(_chip(83, 0.07, 0.5), 0), b.add(_chip(88, 0.32, 0.5), 0.07)
        elif kind == 1:
            for j in range(6):
                b.add(_chip(base + j * 3, 0.05, 0.25), j * 0.045)
        elif kind == 2:
            m = sec(0.35)
            b.add(np.sign(np.sin(TAU * np.cumsum(900 * np.exp(-times(m) / 0.12) + 60) / SR)) * np.exp(-times(m) / 0.15) * 0.8, 0)
        else:
            m = sec(0.4)
            hold = np.repeat(white(m // 24 + 1, rng), 24)[:m]
            b.add(np.sign(hold) * np.exp(-times(m) / 0.12) * 0.7, 0)
        z = b.mono() * rng.uniform(0.05, 0.16)
        at = int(rng.integers(0, len(out) - len(z)))
        out[at: at + len(z)] += z
    y = _speaker(y, 260, 6500, 0.9) * 0.5 + bp(out, 300, 7000)
    clicks = mono(scatter(n, rng, 9, key_click, (0.1, 1.0)))
    y = loop_wrap(mono(reverb(y, 0.7, 0.3, 4500, 91)), n)
    return y + clicks * 0.12


def mus_store() -> np.ndarray:
    """百货大楼：顶棚喇叭里的轻音乐，电钢琴和颤音琴，软软的波萨。"""
    spb = 60 / 112
    n = sec(16 * 4 * spb)
    mx = Mix(16 * 4 * spb + 1)
    th = _theme((0, 16))
    _play(mx, spb, [x for x in th if x[3]], 0, 11, 78, 0.5, 1.0, 1.0, 12)
    _play(mx, spb, [x for x in th if not x[3]], 0, 73, 74, 0.4, 0.2)
    for i, c in enumerate(PROG16):
        lo, ch = CHORDS[c]
        for b, m, d in ((0, lo, 1.4), (1.5, lo + 7, 0.5), (2, lo + 7, 1.4), (3.5, lo, 0.5)):
            mx.add(inst.bass(m, d * spb, 0.5), (i * 4 + b) * spb, 0.5)
        for b in (0, 1.5, 3) if i % 2 == 0 else (1, 2.5):
            _play(mx, spb, [(i * 4 + b, 0.4, m) for m in ch], 0, 4, 62, 0.24, 0.3)
        for k in range(8):
            mx.add(note(128, 40, 42, 40 if k % 2 else 52, 0.05, 0.12), (i * 4 + k * 0.5) * spb, 0.18)
        for b in (0, 1.5, 3) if i % 2 == 0 else (1, 2):
            mx.add(note(128, 8, 37, 50, 0.05, 0.2), (i * 4 + b) * spb, 0.2)
    y = _speaker(loop_wrap(mx.mono(), n), 220, 6500, 0.7)
    return loop_wrap(mono(reverb(y, 1.8, 0.4, 3200, 92, dry=0.8)), n)


def mus_hotel() -> np.ndarray:
    """饭店办喜事：请来的小乐队，小号领着，手风琴、架子鼓，热热闹闹的进行曲味儿。"""
    spb = 60 / 126
    n = sec(16 * 4 * spb)
    mx = Mix(16 * 4 * spb + 1)
    th = _theme((0, 16))
    _play(mx, spb, th, 0, 56, 96, 0.42, 0.12, 0.85)
    _play(mx, spb, [(b, d, m) for b, d, m, q in th if not q], 0, 21, 80, 0.3, 0.1, 0.9, 12)
    for i, c in enumerate(PROG16):
        lo, ch = CHORDS[c]
        for k in range(4):
            if k % 2 == 0:
                mx.add(inst.bass(lo + (7 if k else 0), spb * 0.7, 0.7), (i * 4 + k) * spb, 0.6)
                mx.add(note(128, 0, 36, 96, 0.05, 0.4), (i * 4 + k) * spb, 0.5)
            else:
                mx.add(note(128, 0, 38, 84, 0.05, 0.3), (i * 4 + k) * spb, 0.3)
            _play(mx, spb, [(i * 4 + k + 0.5, 0.3, m) for m in ch], 0, 21, 76, 0.18, 0.06)
            for h in (0, 0.5):
                mx.add(note(128, 0, 42, 66, 0.05, 0.12), (i * 4 + k + h) * spb, 0.2)
        if i % 8 == 0:
            mx.add(note(128, 0, 49, 90, 0.1, 1.5), i * 4 * spb, 0.3)
    y = _speaker(loop_wrap(mx.mono(), n), 130, 8000, 0.7)
    return loop_wrap(mono(reverb(y, 1.5, 0.35, 3800, 93, dry=0.85)), n)


def mus_opera() -> np.ndarray:
    """庙会的戏台：锣鼓点先起，胡琴拉主题，唢呐接下一句。"""
    rng = rng_for("mus_opera")
    spb = 60 / 132
    bars = 18
    n = sec(bars * 4 * spb)
    mx = Mix(bars * 4 * spb + 2)

    def gong(big: bool, v: float):
        f = 210 if big else 520
        m = sec(1.6 if big else 0.7)
        tt = times(m)
        bend = 1 - 0.10 * np.exp(-tt / 0.10) if big else 1 + 0.07 * (1 - np.exp(-tt / 0.08))  # 大锣往上收，小锣往上翘
        ph = TAU * np.cumsum(f * bend) / SR
        y = sum(a * np.sin(r * ph + rng.uniform(0, TAU)) * np.exp(-tt / d) for r, a, d in
                ((1, 1, 0.5), (1.52, 0.7, 0.4), (2.03, 0.6, 0.3), (2.71, 0.5, 0.25), (3.4, 0.4, 0.2), (4.9, 0.3, 0.12), (6.3, 0.2, 0.09)))
        y += hp(white(m, rng), 3000) * np.exp(-tt / 0.05) * 0.4
        return y * v * (0.5 if big else 0.42)

    def cym(v):
        return note(128, 40, 52, int(60 + 50 * v), 0.05, 0.5)[: sec(0.42)] * v

    def drum(v, hi=True):
        return mat.struck("plank", 330 if hi else 180, rng, v, 0.12) * 0.5 * v

    pat = [(0, "G"), (0.5, "d"), (1, "x"), (1.5, "d"), (2, "x"), (2.5, "d"), (2.75, "d"), (3, "x"), (3.5, "x")]
    for bar in range(bars):
        head = bar in (0, 1, 9, 10)  # 开场两小节锣鼓，中间再垫两小节
        for b, k in pat if head else [(0, "x"), (1, "d"), (2, "d"), (2.5, "d"), (3, "d")]:
            t = (bar * 4 + b) * spb
            if k == "G":
                mx.add(gong(True, 1.0), t, 0.7), mx.add(cym(0.9), t, 0.5)
            elif k == "x":
                mx.add(cym(0.8 if head else 0.3), t, 0.45), mx.add(gong(False, 0.8 if head else 0.25), t, 0.5)
            mx.add(drum(0.9 if head else 0.5, bar % 2 == 0), t, 0.55)
        if head:
            mx.add(gong(True, 0.7), (bar * 4 + 3.5) * spb, 0.5)
    from .sampler import line as sung
    first = [(b, d, m + 12, q) for b, d, m, q in _theme((0, 7))]
    last = [(b, d, m + 12, q) for b, d, m, q in _theme((9, 16))]
    y1 = sung([(b * spb, d * spb * 0.97, m, 0.8) for b, d, m, _ in first], 7 * 4 * spb + 0.6, "erhu")
    mx.add(norm(y1), 2 * 4 * spb, 0.42)
    for b, d, m, _ in last:  # 唢呐：长音上揉，音头从下面带上来
        mx.add(note(0, 111, m, 100, round(d * spb * 0.92, 3), 0.1, 0.0, -1.2), (11 * 4 + b) * spb, 0.36)
    y = loop_wrap(mx.mono(), n)
    return loop_wrap(mono(far(y, 0.12, 0.8, 94)), n)


def mus_disco() -> np.ndarray:
    """旱冰场的大喇叭：四下一踩的底鼓，八度贝斯，弦乐唱主题。"""
    spb = 60 / 120
    n = sec(16 * 4 * spb)
    mx = Mix(16 * 4 * spb + 1)
    th = _theme((0, 16))
    _play(mx, spb, th, 0, 50, 84, 0.34, 0.25, 0.9, 12)
    _play(mx, spb, [x for x in th if x[3]], 0, 81, 76, 0.13, 0.15, 0.8, 12)
    for i, c in enumerate(PROG16):
        lo, ch = CHORDS[c]
        for k in range(4):
            mx.add(note(128, 25, 36, 110, 0.05, 0.4), (i * 4 + k) * spb, 0.7)
            mx.add(note(128, 25, 46, 78, 0.12, 0.12), (i * 4 + k + 0.5) * spb, 0.28)
            if k % 2:
                mx.add(note(128, 25, 39, 96, 0.05, 0.3), (i * 4 + k) * spb, 0.5)
            for h in (0, 0.5):
                mx.add(note(0, 38, lo - (0 if h else 12) + 12, 92, round(spb * 0.36, 3), 0.05), (i * 4 + k + h) * spb, 0.42)
        for b in (0.5, 1.5, 2.75, 3.5):
            _play(mx, spb, [(i * 4 + b, 0.18, m + 12) for m in ch], 0, 28, 80, 0.13, 0.06)
    y = _speaker(loop_wrap(mx.mono(), n), 90, 6000, 1.0)
    return loop_wrap(mono(reverb(y, 1.4, 0.4, 3600, 95, dry=0.8)), n)


def mus_square() -> np.ndarray:
    """空地上跳舞：拉杆音箱里的广场舞，动次打次，电子琴唱主题。"""
    spb = 60 / 128
    n = sec(16 * 4 * spb)
    mx = Mix(16 * 4 * spb + 1)
    th = _theme((0, 16))
    _play(mx, spb, [x for x in th if x[3]], 0, 80, 84, 0.2, 0.1, 0.85, 12)
    _play(mx, spb, [x for x in th if not x[3]], 0, 73, 90, 0.4, 0.15, 0.9, 12)
    for i, c in enumerate(PROG16):
        lo, ch = CHORDS[c]
        for k in range(4):
            mx.add(note(128, 25, 36, 112, 0.05, 0.3), (i * 4 + k) * spb, 0.75)
            if k % 2:
                mx.add(note(128, 25, 40, 96, 0.05, 0.3), (i * 4 + k) * spb, 0.5)
            mx.add(note(0, 39, lo + 12, 96, round(spb * 0.3, 3), 0.05), (i * 4 + k + 0.5) * spb, 0.5)
            for h in range(4):
                mx.add(note(128, 25, 42, 80 if h == 2 else 50, 0.04, 0.08), (i * 4 + k + h * 0.25) * spb, 0.2)
        _play(mx, spb, [(i * 4 + b, 0.3, m) for b in (0, 1.5, 2.5) for m in ch], 0, 62, 76, 0.12, 0.06)
    y = _speaker(loop_wrap(mx.mono(), n), 140, 5200, 1.5)
    return loop_wrap(mono(far(y, 0.10, 0.6, 96)), n)


def mus_choir() -> np.ndarray:
    """亭子里的合唱队：手风琴起个头，一帮人「啊」着唱主题，慢，齐，有点跑。"""
    rng = rng_for("mus_choir")
    spb = 60 / 84
    n = sec(8 * 4 * spb)
    mx = Mix(8 * 4 * spb + 2)
    th = _theme((8, 16))
    for v in range(3):
        for b, d, m, q in th:
            y = note(0, 52, m + (0 if v < 2 else -12), 84, round(d * spb * 0.96, 3), 0.35, float(np.round(rng.normal(0, 0.09), 2)))
            mx.add(y, max(0.0, b * spb + rng.uniform(0, 0.05)), 0.34)
    for i, c in enumerate(PROG16[8:]):
        lo, ch = CHORDS[c]
        _play(mx, spb, [(i * 4, 3.9, m) for m in (lo + 12,) + ch], 0, 21, 66, 0.12, 0.15)
        _play(mx, spb, [(i * 4 + k, 0.4, m) for k in (1, 3) for m in ch], 0, 21, 70, 0.08, 0.08)
    return loop_wrap(mono(far(loop_wrap(mx.mono(), n), 0.2, 0.9, 97)), n)


def mus_practice() -> np.ndarray:
    """谁家孩子在练琴：主题的头四小节，一个音一个音找，弹错了，停一停，从头再来。"""
    rng = rng_for("mus_practice")
    mx = Mix(26)
    th = _theme((0, 4), 12)
    t, spb = 0.4, 60 / 76
    for take in range(2):
        upto = 8 if take == 0 else len(th)
        last = 0.0
        for i, (b, d, m, _) in enumerate(th[:upto]):
            last = t + b * spb * (1 + 0.05 * take) + rng.uniform(-0.05, 0.09)
            wrong = take == 0 and i == upto - 1
            mx.add(note(8, 0, m + (1 if wrong else 0), int(rng.integers(58, 80)), round(d * spb * 0.9, 3), 0.5), last, 0.6)
            if b % 4 == 0:
                mx.add(note(8, 0, CHORDS[PROG16[int(b // 4)]][0] + 12, 56, round(1.8 * spb, 3), 0.5), last + rng.uniform(0, 0.05), 0.5)
        t = last + 1.9
    y = mx.mono()[: sec(26)]
    return loop_wrap(mono(far(y, 0.6, 0.9, 98)), sec(26))


def mus_drill() -> np.ndarray:
    """课间操：操场大喇叭里的进行曲，和喊拍子的人。"""
    rng = rng_for("mus_drill")
    spb = 60 / 116
    n = sec(8 * 4 * spb)
    mx = Mix(8 * 4 * spb + 1)
    th = _theme((8, 16))
    _play(mx, spb, th, 0, 56, 88, 0.4, 0.1, 0.8)
    _play(mx, spb, th, 0, 61, 80, 0.25, 0.1, 0.8, -12)
    for i, c in enumerate(PROG16[8:]):
        lo, ch = CHORDS[c]
        for k in range(4):
            mx.add(note(0, 58, lo + (7 if k == 2 else 0), 90, round(spb * 0.5, 3), 0.08), (i * 4 + k) * spb, 0.4 if k % 2 == 0 else 0)
            if k % 2:
                _play(mx, spb, [(i * 4 + k, 0.4, m) for m in ch], 0, 61, 72, 0.13, 0.06)
            mx.add(note(128, 48, 38, 80, 0.05, 0.25), (i * 4 + k) * spb, 0.3 if k % 2 else 0.12)
            if k % 2 == 0:
                mx.add(note(128, 48, 36, 90, 0.05, 0.5), (i * 4 + k) * spb, 0.5)
            v = mat.voice([(0.01, spb * 0.55, 205, 180, ("i", "e", "a", "i")[k], 1.0)], rng, 1.02, 0.05, 0.75)
            mx.add(v, (i * 4 + k) * spb, 0.42)
    y = _speaker(loop_wrap(mx.mono(), n), 320, 3800, 1.8)
    from .dsp import echo
    return loop_wrap(mono(echo(far(y, 0.2, 0.9, 99), 0.21, 0.4, 0.3)), n)


# ============================================================ 一下一下的 ====

def dish(at: float, dur: float, amount: float = 0.3, rt: float = 0.8) -> np.ndarray:
    """真录音里的碗碟、勺子磕碰（tape 的 dishes）。"""
    return reverb(tape.cut("dishes", at, dur, 250), rt, amount, 4500, 101)


def wok_toss(i: int) -> np.ndarray:
    """颠勺：铁勺敲锅沿两下，菜下锅「刺啦」一声。"""
    rng = rng_for("wok%d" % i)
    mx = Mix(1.8)
    for t, g in ((0.02, 0.8), (0.16, 1.0), (0.62, 0.5)):
        mx.add(mat.struck("pan", rng.uniform(330, 430), rng, g, 0.5), t, g * 0.8)
        mx.add(mat.scrub(rng, 0.14, 900, 6000, 120), t + 0.05, 0.3)
    m = sec(1.3)
    burst = mat.frying(m, rng, 1.4)
    mx.add(burst / np.abs(burst).max() * np.exp(-times(m) / 0.45) * np.minimum(1, times(m) / 0.03), 0.3, 0.9)
    return reverb(mx.mono(), 0.5, 0.2, 4500, 102)


def chop(i: int) -> np.ndarray:
    """案板上切菜，笃笃笃笃。"""
    rng = rng_for("chop%d" % i)
    mx, t = Mix(2.0), 0.02
    for k in range(9 if i == 0 else 6):
        mx.add(mat.struck("wood", rng.uniform(175, 200), rng, 0.8, 0.09), t, rng.uniform(0.7, 1.0))
        mx.add(mat.scrub(rng, 0.03, 2000, 8000, 300), t, 0.4)
        t += rng.uniform(0.13, 0.155) if i == 0 else rng.uniform(0.2, 0.3)
    return reverb(mx.mono(), 0.4, 0.18, 4500, 103)


def bus_door() -> np.ndarray:
    """车门：放气「嗤——」，门扇哐当折起来。"""
    rng = rng_for("bus_door")
    mx = Mix(2.0)
    m = sec(0.8)
    tt = times(m)
    mx.add(bp(white(m, rng), 1200, 11000) * np.minimum(1, tt / 0.01) * np.exp(-tt / 0.22), 0.02, 0.5)
    for t, g in ((0.55, 0.7), (0.72, 1.0), (0.84, 0.4)):
        mx.add(mat.struck("tin", rng.uniform(95, 140), rng, g, 0.4), t, g)
        mx.add(mat.struck("glass", rng.uniform(700, 1100), rng, 0.3, 0.12), t + 0.01, 0.12)
    m = sec(0.35)
    mx.add(bp(white(m, rng), 1500, 9000) * np.exp(-times(m) / 0.08), 1.05, 0.35)
    return reverb(mx.mono(), 0.3, 0.12, 5000, 104)


def horn_car() -> np.ndarray:
    """远处谁按了一下喇叭，两声。"""
    mx = Mix(1.4)
    for t, d in ((0.02, 0.14), (0.26, 0.42)):
        m = sec(d)
        tt = times(m)
        y = sum(np.sign(np.sin(TAU * f * tt)) * 0.4 + np.sin(TAU * f * 2 * tt) for f in (415, 523))
        mx.add(fade(bp(y, 350, 4200), 0.008, 0.03), t, 0.5)
    return far(mx.mono(), 0.5, 1.4, 105)


def monkey(i: int) -> np.ndarray:
    """猴子：吱吱喳喳抢东西。"""
    rng = rng_for("monkey%d" % i)
    mx, t = Mix(2.2), 0.02
    for k in range(7 if i == 0 else 4):
        d = rng.uniform(0.07, 0.13) if i == 0 else rng.uniform(0.16, 0.3)
        m = sec(d)
        x = np.linspace(0, 1, m)
        f = rng.uniform(900, 1300) * (1 + (0.5 if i == 0 else 0.35) * np.sin(np.pi * x)) * (1 + 0.05 * lfo_noise(m, 70, rng))
        ph = TAU * np.cumsum(f) / SR
        y = (np.sin(ph) + 0.7 * np.sin(2 * ph) + 0.5 * np.sin(3 * ph) + 0.3 * np.sin(4 * ph)) * (0.7 + 0.5 * lfo_noise(m, 180, rng))
        y += bp(white(m, rng), 1500, 6000) * 0.25
        mx.add(fade(y * np.sin(np.pi * x) ** 0.6, 0.004, 0.015), t, rng.uniform(0.5, 1.0))
        t += d + rng.uniform(0.02, 0.09)
    return far(mx.mono(), 0.25, 0.9, 106)


def elephant() -> np.ndarray:
    """大象扬鼻子：先鼓一口气，再「呜——」地尖上去，尾巴破开。"""
    rng = rng_for("elephant")
    m = sec(1.5)
    x = np.linspace(0, 1, m)
    f = np.interp(x, [0, 0.12, 0.35, 0.7, 1.0], [260, 430, 560, 520, 330]) * (1 + 0.03 * lfo_noise(m, 28, rng))
    ph = TAU * np.cumsum(f) / SR
    y = sum(np.sin(k * ph + 0.6 * np.sin(ph * 0.5)) / k ** 0.35 for k in range(1, 14))
    y = softclip(y * (0.6 + 0.6 * np.abs(lfo_noise(m, 55, rng))), 1.6) + bp(white(m, rng), 900, 6000) * 0.35
    y = peak(peak(y, 1150, 1.6, 9), 2600, 2, 6) * np.interp(x, [0, 0.08, 0.6, 1], [0, 1, 0.9, 0])
    return far(fade(y, 0.01, 0.1), 0.3, 1.4, 107)


def shutter() -> np.ndarray:
    """照相馆：师傅捏一下皮球，快门「咔——嚓」，灯「噗」。"""
    rng = rng_for("shutter")
    mx = Mix(1.4)
    mx.add(mat.struck("plastic", 900, rng, 0.9, 0.05), 0.03, 0.8), mx.add(mat.struck("tin", 1400, rng, 0.6, 0.06), 0.035, 0.5)
    mx.add(mat.struck("plastic", 700, rng, 0.9, 0.05), 0.15, 0.7), mx.add(mat.struck("tin", 1100, rng, 0.6, 0.08), 0.155, 0.6)
    m = sec(0.5)
    mx.add(lp(white(m, rng), 2500) * np.exp(-times(m) / 0.05), 0.09, 0.35)
    return reverb(mx.mono(), 0.4, 0.18, 5000, 108)


def scissors(i: int = 0) -> np.ndarray:
    """剪子：咔嚓、咔嚓，头发茬子掉下来。"""
    rng = rng_for("scissors%d" % i)
    mx, t = Mix(1.8), 0.03
    for k in range(5):
        mx.add(mat.scrub(rng, 0.07, 2600, 10000, 400), t, 0.7)
        mx.add(mat.struck("glass", rng.uniform(2700, 3300), rng, 0.5, 0.05), t + 0.065, 0.28)
        t += rng.uniform(0.2, 0.3)
    return reverb(mx.mono(), 0.4, 0.15, 6000, 109)


def clipper() -> np.ndarray:
    """电推子：嗡——贴上头皮声音闷一下。"""
    rng = rng_for("clipper")
    n = sec(2.6)
    x = np.linspace(0, 1, n)
    y = mat.motor(n, rng, 100, 40, 0.35, 0.15)
    load = np.interp(x, [0, 0.25, 0.32, 0.7, 0.76, 1], [0, 0, 1, 1, 0, 0])
    y = y * (1 - 0.35 * load) + lp(y, 900) * load * 0.6 + bp(white(n, rng), 3000, 9000) * (0.05 + 0.12 * load)
    return reverb(fade(y, 0.05, 0.12), 0.4, 0.15, 5000, 110)


def balloon() -> np.ndarray:
    """打气球：气枪「啪」，气球「嘭」。"""
    rng = rng_for("balloon")
    mx = Mix(1.4)
    m = sec(0.08)
    mx.add(bp(white(m, rng), 900, 9000) * np.exp(-times(m) / 0.006), 0.02, 0.6)
    m = sec(0.3)
    tt = times(m)
    mx.add(bp(white(m, rng), 160, 6500) * np.exp(-tt / 0.02) + np.sin(TAU * 130 * tt) * np.exp(-tt / 0.03), 0.13, 1.0)
    return far(mx.mono(), 0.15, 0.7, 111)


def coins(i: int = 0) -> np.ndarray:
    """币进了投币口，在里头磕磕碰碰掉到底。"""
    rng = rng_for("coins%d" % i)
    mx, t = Mix(1.2), 0.02
    for k in range(5):
        mx.add(mat.struck("glass", rng.uniform(2300, 3800), rng, 0.6, 0.35), t, 0.8 * 0.85 ** k)
        mx.add(mat.struck("tin", rng.uniform(300, 500), rng, 0.6, 0.1), t, 0.35)
        t += rng.uniform(0.05, 0.13)
    return reverb(mx.mono(), 0.4, 0.15, 6000, 112)


def broom() -> np.ndarray:
    """扫院子：大竹扫帚，唰——唰——。"""
    rng = rng_for("broom")
    mx = Mix(3.4)
    for i in range(4):
        d = rng.uniform(0.42, 0.55)
        m = sec(d)
        y = mat.crackle(m, rng, 5200, (1500, 8000), 3.0) * 0.35 + mat.scrub(rng, d, 900, 6500, 130)[:m] * 0.9
        mx.add(y * swell(m, 0.35, 0.8), 0.05 + i * 0.8, rng.uniform(0.7, 1.0))
    return far(mx.mono(), 0.2, 0.6, 113)


def firecracker() -> np.ndarray:
    """一挂鞭，隔着两条街。"""
    rng = rng_for("firecracker")
    mx, t = Mix(3.6), 0.05
    while t < 2.6:
        m = sec(0.12)
        tt = times(m)
        mx.add(bp(white(m, rng), 300, 8000) * np.exp(-tt / 0.007) + np.sin(TAU * 170 * tt) * np.exp(-tt / 0.012) * 0.5,
               t, rng.uniform(0.35, 1.0), float(rng.uniform(-0.5, 0.5)))
        t += rng.exponential(0.045) + 0.012
    return far(mx.buf, 0.5, 1.8, 114)


def bamboo_block() -> np.ndarray:
    """卖冰棍的：木块拍箱子，嗒嗒、嗒。"""
    rng = rng_for("bamboo_block")
    mx = Mix(1.8)
    for t, g in ((0.02, 0.9), (0.22, 0.8), (0.55, 1.0), (1.05, 0.8), (1.25, 0.9)):
        mx.add(note(128, 0, 76, int(80 * g + 20), 0.05, 0.3), t, g), mx.add(mat.struck("plank", 240, rng, 0.8, 0.12), t, 0.5 * g)
    return far(mx.mono(), 0.3, 0.8, 115)


def pingpong() -> np.ndarray:
    """水泥台子上打乒乓球，乒、乓、乒、乓，掉了。"""
    rng = rng_for("pingpong")
    mx, t = Mix(3.8), 0.02
    for i in range(8):
        mx.add(mat.struck("card", 1250 if i % 2 else 1050, rng, 1.0, 0.05), t, 0.9, 0.3 if i % 2 else -0.3)
        mx.add(mat.struck("wood", 520, rng, 0.7, 0.05), t, 0.5)
        mx.add(mat.struck("stone", 1500, rng, 0.8, 0.04), t + 0.16, 0.7)
        t += rng.uniform(0.34, 0.42)
    gap = 0.2
    for k in range(7):
        mx.add(mat.struck("stone", 1450, rng, 0.7, 0.04), t, 0.6 * 0.82 ** k)
        t += gap
        gap *= 0.78
    return far(mx.mono(), 0.25, 0.7, 116)


def tractor() -> np.ndarray:
    """远处的手扶拖拉机，突突突过去。"""
    rng = rng_for("tractor")
    n = sec(6)
    f = 11.0
    ph = np.cumsum(np.full(n, f) * (1 + 0.03 * lfo_noise(n, 3, rng))) / SR
    fire = (1 - (ph % 1)) ** 9
    y = bp(white(n, rng), 120, 2600) * fire + reson(fire - fire.mean(), 130, 3) * 0.6
    return far(y * swell(n, 0.5, 1.2), 0.65, 1.2, 117)


def boat_putt() -> np.ndarray:
    """挂机船：水面上突突地过去，声音贴着水。"""
    rng = rng_for("boat_putt")
    n = sec(6)
    ph = np.cumsum(np.full(n, 15.0) * (1 + 0.02 * lfo_noise(n, 2, rng))) / SR
    fire = (1 - (ph % 1)) ** 6
    y = bp(white(n, rng), 90, 1300) * fire + bp(white(n, rng), 500, 4000) * 0.08
    return far(y * swell(n, 0.45, 1.2), 0.6, 1.6, 118)


def hens() -> np.ndarray:
    """院里的鸡：咕、咕咕、咕哒。"""
    rng = rng_for("hens")
    mx, t = Mix(3.0), 0.02
    for k in range(7):
        last = k == 6
        d = 0.34 if last else rng.uniform(0.07, 0.13)
        f = 620 if last else rng.uniform(380, 470)
        y = mat.voice([(0.01, d, f * 0.95, f * (1.5 if last else 1.08), "a" if last else "ou", 1.0)], rng, 1.6, 0.25, 0.8)
        mx.add(y, t, 1.0 if last else 0.6)
        t += d + rng.uniform(0.12, 0.38)
    return far(mx.mono(), 0.25, 0.5, 119)


def cat() -> np.ndarray:
    """窗台上的猫：喵——。"""
    rng = rng_for("cat")
    y = mat.voice([(0.02, 0.14, 520, 700, "i", 0.7), (0.15, 0.34, 700, 760, "a", 1.0), (0.48, 0.24, 760, 480, "ou", 0.7)], rng, 1.55, 0.04, 0.75)
    return far(y, 0.2, 0.5, 120)


def phone() -> np.ndarray:
    """老电话，响两声有人接。"""
    y = note(0, 124, 60, 90, 3.0, 0.4)
    n = len(y)
    g = np.zeros(n)
    for a, b in ((0.0, 1.0), (1.9, 2.9)):
        g[sec(a): sec(b)] = 1
    g = np.convolve(g, np.hanning(sec(0.08)) / np.hanning(sec(0.08)).sum(), mode="same")
    return far(y * g, 0.35, 0.7, 121)


def ding(kind: str) -> np.ndarray:
    """电梯到了「叮」；后厨窗口的出菜铃；柜台上的小铃。"""
    mx = Mix(1.8)
    if kind == "lift":
        mx.add(note(0, 11, 88, 84, 0.4, 1.4), 0.02, 1.0), mx.add(note(0, 11, 84, 80, 0.4, 1.4), 0.42, 0.9)
    else:
        for t in (0.02, 0.17):
            mx.add(mat.struck("glass", 2080, rng_for("ding"), 0.7, 1.2), t, 0.8)
            mx.add(note(0, 14, 96, 70, 0.1, 1.2), t, 0.5)
    return reverb(mx.mono(), 0.9, 0.25, 5000, 122)


def monitor() -> np.ndarray:
    """病房里的监护仪，轻轻地嘀、嘀、嘀。"""
    mx = Mix(4.0)
    for i in range(4):
        m = sec(0.09)
        mx.add(fade(np.sin(TAU * 880 * times(m)) + 0.2 * np.sin(TAU * 1760 * times(m)), 0.006, 0.02), 0.05 + i * 0.86, 0.5)
    return far(mx.mono(), 0.4, 0.8, 123)


def printer() -> np.ndarray:
    """针式打印机：滋——嘎，滋——嘎，走纸。"""
    rng = rng_for("printer")
    mx, t = Mix(3.2), 0.02
    for i in range(5):
        d = rng.uniform(0.28, 0.46)
        m = sec(d)
        tt = times(m)
        y = bp(np.sign(np.sin(TAU * 620 * tt)) * (0.5 + 0.5 * (lfo_noise(m, 90, rng) > 0)), 500, 7000) + bp(white(m, rng), 2500, 8000) * 0.3
        mx.add(fade(y, 0.004, 0.01), t, 0.6)
        t += d
        mx.add(mat.struck("plastic", 320, rng, 0.8, 0.08), t, 0.8)
        t += 0.09
    return far(mx.mono(), 0.3, 0.5, 124)


def slippers() -> np.ndarray:
    """拖鞋啪嗒啪嗒走过湿地砖。"""
    rng = rng_for("slippers")
    mx = Mix(3.2)
    for i in range(6):
        t = 0.03 + i * 0.44 + rng.uniform(-0.02, 0.02)
        m = sec(0.12)
        tt = times(m)
        mx.add(bp(white(m, rng), 500, 5000) * np.exp(-tt / 0.012) + bp(white(m, rng), 200, 1200) * np.exp(-tt / 0.025), t, 0.8)
        mx.add(mat.splash(rng, 0.2, 0.05).mean(1), t + 0.02, 0.3)
        mx.add(mat.struck("card", 420, rng, 0.8, 0.06), t + 0.13, 0.35)
    return reverb(mx.mono(), 2.2, 0.45, 3200, 125, dry=0.7)


def bath_splash() -> np.ndarray:
    """大池子里有人撩水、坐下去。"""
    rng = rng_for("bath_splash")
    mx = Mix(2.4)
    mx.add(mat.splash(rng, 0.9, 0.5), 0.02, 0.9), mx.add(mat.splash(rng, 0.7, 0.25), 0.75, 0.6)
    return reverb(mx.mono(), 2.6, 0.55, 3200, 126, dry=0.6)


def skate_fall() -> np.ndarray:
    """有人在旱冰场上坐了个屁股蹲，轮子还在空转。"""
    rng = rng_for("skate_fall")
    mx = Mix(2.6)
    mx.add(mat.scrub(rng, 0.25, 600, 5000, 200), 0.02, 0.6), mx.add(mat.struck("plank", 85, rng, 1.0, 0.2), 0.28, 1.0)
    mx.add(mat.struck("plastic", 260, rng, 0.9), 0.31, 0.7)
    m = sec(1.3)
    tt = times(m)
    mx.add(mat.crackle(m, rng, 80, (900, 6000), 1.2) * np.exp(-tt / 0.5), 0.45, 0.4)
    return reverb(mx.mono(), 1.6, 0.3, 4000, 127)


def balls(i: int) -> np.ndarray:
    """操场上拍球。"""
    rng = rng_for("balls%d" % i)
    mx, t = Mix(4), 0.02
    for k in range(6 if i == 0 else 4):
        mx.add(mat.ball(rng, 92, 0.8), t, rng.uniform(0.7, 1.0))
        t += rng.uniform(0.42, 0.52) if i == 0 else 0.62 * 0.8 ** k
    if i == 0:  # 投了，砸在筐上
        mx.add(mat.struck("tin", 150, rng, 0.9, 0.5), t + 0.5, 0.6)
        mx.add(mat.ball(rng, 92, 0.6), t + 1.0, 0.6)
    return far(mx.mono(), 0.3, 0.8, 128)


def weld() -> np.ndarray:
    """工地上的电焊，滋啦滋啦。"""
    rng = rng_for("weld")
    n = sec(2.2)
    g = (lfo_noise(n, 5, rng) > -0.3).astype(float)
    g = np.convolve(g, np.hanning(600) / 300, mode="same")
    y = (bp(white(n, rng), 1200, 10000) * (0.5 + 0.5 * np.sign(np.sin(TAU * 100 * times(n)))) + mat.crackle(n, rng, 500, (2000, 9000), 1.5)) * g
    return far(fade(y, 0.02, 0.1), 0.45, 1.0, 129)


def steel_drop() -> np.ndarray:
    """工地上扔下一根钢管，当啷啷啷。"""
    rng = rng_for("steel_drop")
    return far(mono(mat.bounce("metal", 310, rng, 0.24, 8, 0.72)), 0.45, 1.6, 130)


def tannoy() -> np.ndarray:
    """早市上的电喇叭，一句话来回喊。"""
    rng = rng_for("tannoy")
    y = mat.talk(rng, 170, 6, 4.8, 1.0, 1.2, 0.8)
    y = np.concatenate([y, np.zeros(sec(0.25)), y, np.zeros(sec(0.25)), y])
    return far(softclip(bp(norm(y), 500, 3200, 3) * 3, 1.5), 0.25, 0.7, 131)


def scale_tick() -> np.ndarray:
    """过秤：秤砣磕一下，塑料袋哗啦。"""
    rng = rng_for("scale_tick")
    mx = Mix(1.4)
    mx.add(mat.struck("metal", 900, rng, 0.5, 0.3), 0.02, 0.5), mx.add(mat.struck("pan", 380, rng, 0.6, 0.3), 0.1, 0.5)
    mx.add(mat.crackle(sec(0.7), rng, 900, (2200, 11000), 2.0) * swell(sec(0.7), 0.4), 0.35, 0.8)
    return reverb(mx.mono(), 0.3, 0.12, 5000, 132)


def bottles() -> np.ndarray:
    """收废品：一麻袋瓶子倒出来。"""
    rng = rng_for("bottles")
    mx = Mix(1.8)
    mx.add(mat.clatter("glass", 900, 3200, rng, 26, 1.1, 0.3), 0), mx.add(mat.clatter("tin", 300, 900, rng, 9, 1.0, 0.3), 0, 0.6)
    return reverb(mx.mono(), 0.5, 0.15, 5000, 133)


def cloth_rip() -> np.ndarray:
    """布料柜台：量一尺，「刺啦」撕开。"""
    rng = rng_for("cloth_rip")
    m = sec(0.7)
    x = np.linspace(0, 1, m)
    y = mat.crackle(m, rng, 3200, (900, 9000), 1.4) * (0.4 + 0.6 * x) + bp(white(m, rng), 1500, 7000) * 0.2 * x
    return reverb(fade(y, 0.01, 0.02), 1.2, 0.3, 4000, 134)


def train_horn() -> np.ndarray:
    """火车进站前拉的那一声。"""
    rng = rng_for("train_horn")
    m = sec(2.4)
    tt = times(m)
    y = sum(sum(np.sin(TAU * f * k * tt * (1 + 0.0006 * k) + rng.uniform(0, TAU)) / k ** 0.8 for k in range(1, 9)) for f in (311, 370, 466))
    y = softclip(y * 0.4, 1.2) * np.interp(tt, [0, 0.12, 1.9, 2.4], [0, 1, 0.95, 0])
    return far(y, 0.6, 3.0, 135)


def train_in() -> np.ndarray:
    """绿皮车进站：轮子一对一对压过轨缝，越来越慢，最后一声长长的闸。"""
    rng = rng_for("train_in")
    d = 8.5
    n = sec(d)
    mx = Mix(d + 1)
    t, v = 0.2, 0.34
    while t < 6.6:
        for k, g in ((0, 1.0), (0.095 * v / 0.34, 0.85)):
            mx.add(mat.struck("plank", 88, rng, 1.0, 0.25), t + k, g * 0.9)
            mx.add(mat.struck("metal", 520, rng, 0.5, 0.35), t + k, g * 0.22)
        t += v * 2.2
        v *= 1.075
    x = times(n)
    roar = bp(colored(n, rng, -3), 90, 2200) * np.interp(x, [0, 1.5, 6.5, d], [0.3, 1, 0.25, 0]) * 0.30
    f = 2350 * (1 + 0.012 * lfo_noise(n, 12, rng)) * np.interp(x, [0, 4.0, 7.2, d], [1, 1, 0.94, 0.86])
    ph = TAU * np.cumsum(f) / SR
    brake = (np.sin(ph) + 0.5 * np.sin(1.52 * ph) + 0.35 * np.sin(2.31 * ph)) * np.interp(x, [0, 4.0, 5.2, 7.2, 7.5], [0, 0, 1, 0.8, 0]) * 0.10
    mx.add(roar + brake * (0.7 + 0.3 * lfo_noise(n, 20, rng)), 0)
    m = sec(0.9)
    mx.add(bp(white(m, rng), 1500, 9000) * np.exp(-times(m) / 0.3), 7.5, 0.25)
    return far(mx.mono(), 0.18, 1.6, 136)


def clap_real(d: float) -> np.ndarray:
    """台下鼓掌（真录音）。"""
    y = note(0, 126, 60, 100, d, 0.8)
    return far(y * np.interp(times(len(y)), [0, 0.25, d * 0.6, d + 0.7], [0, 1, 0.9, 0]), 0.2, 0.9, 137)


def bicycle_bell(i: int) -> np.ndarray:
    """车铃：拇指一拨，两个小锤在铃盖里转，叮铃铃——。"""
    rng = rng_for("bicycle_bell%d" % i)
    f = (2120, 2380, 1890)[i]
    mx = Mix(1.6)
    for burst, t0 in enumerate((0.02, 0.34) if i != 1 else (0.02,)):
        t, gap = t0, 0.030
        for k in range(9):
            m = sec(0.6)
            tt = times(m)
            y = sum(a * np.sin(TAU * f * r * tt + rng.uniform(0, TAU)) * np.exp(-tt / dd) for r, a, dd in
                    ((1, 1, 0.22), (1.004, 0.8, 0.2), (2.41, 0.45, 0.10), (3.93, 0.3, 0.05), (5.6, 0.2, 0.03)))
            y[: sec(0.002)] += white(sec(0.002), rng) * 0.6
            mx.add(y, t, 0.35 * 0.92 ** k * rng.uniform(0.7, 1.0))
            t += gap
            gap *= 1.04
    return far(mx.mono(), 0.3, 0.8, 138 + i)



def typing() -> np.ndarray:
    """网吧里有人噼里啪啦打字。"""
    rng = rng_for("typing")
    mx, t = Mix(3.0), 0.02
    while t < 2.5:
        mx.add(key_click(rng), t, rng.uniform(0.4, 1.0), float(rng.uniform(-0.1, 0.1)))
        t += rng.uniform(0.06, 0.16) + (0.3 if rng.uniform() < 0.08 else 0)
    return far(mx.mono(), 0.2, 0.5, 141)


def popcorn() -> np.ndarray:
    """爆米花的老头喊一声，「嘭」，气一放，人往后躲。"""
    rng = rng_for("popcorn2")
    mx = Mix(3.2)
    m = sec(0.9)
    tt = times(m)
    boom = lp(white(m, rng), 900) * np.exp(-tt / 0.09) * 2 + bp(white(m, rng), 500, 7000) * np.exp(-tt / 0.03) \
        + np.sin(TAU * np.cumsum(95 * np.exp(-tt / 0.25) + 38) / SR) * np.exp(-tt / 0.14) * 2
    mx.add(boom, 0.05, 1.0)
    m = sec(1.2)
    mx.add(bp(white(m, rng), 1500, 9000) * np.exp(-times(m) / 0.28), 0.12, 0.3)
    mx.add(mat.crackle(m, rng, 160, (1500, 8000), 1.6) * np.exp(-times(m) / 0.4), 0.25, 0.3)
    return far(mx.mono(), 0.3, 1.3, 142)


# 循环：单声道的靠在一个地方（声景表里写 from），立体声的到处都是
LOOPS = {
    "rain_light": rain, "rain_heavy": lambda: rain(True), "rain_in": rain_in,
    "river": lambda: waves("river"), "lake_lap": lambda: waves("lake"), "sea_surf": lambda: waves("sea"),
    "creek_babble": creek, "field_breeze": wind_field, "traffic": traffic,
    "crowd_street": lambda: crowd("street"), "crowd_hall": lambda: crowd("hall"), "crowd_hush": lambda: crowd("hush"),
    "school_din": lambda: crowd("kids"),
    "sizzle": fryer, "kitchen": kitchen, "bathhouse": bathhouse, "bus_run": bus_run, "bus_idle": bus_idle,
    "rink_roll": rink_roll, "wheel_turn": wheel_turn, "freezer": lambda: hum("freezer"), "fan": lambda: hum("fan"),
    "office_air": lambda: hum("office"), "net_air": lambda: hum("net"), "ward_hush": lambda: hum("ward"),
    "home_air": home_air, "stove": stove, "factory": factory, "frogs": frogs, "pages": pages,
    "mus_carousel": mus_carousel, "mus_chip": mus_chip, "mus_store": mus_store, "mus_hotel": mus_hotel, "mus_opera": mus_opera,
    "mus_disco": mus_disco, "mus_square": mus_square, "mus_choir": mus_choir, "mus_practice": mus_practice, "mus_drill": mus_drill,
}
SHOTS = {
    "marble": lambda: upstairs(0), "chair_up": lambda: upstairs(1), "thump_up": lambda: upstairs(2), "pipe": pipe,
    "bell_a": lambda: bicycle_bell(0), "bell_b": lambda: bicycle_bell(1), "bell_c": lambda: bicycle_bell(2),
    "keyboard": typing, "popcorn": popcorn,
    "bball_bounce": lambda: balls(0), "bball_drop": lambda: balls(1), "pingpong": pingpong,
    "hawk_a": lambda: hawker(0), "hawk_b": lambda: hawker(1), "hawk_c": lambda: hawker(2), "hawk_d": lambda: hawker(3),
    "kid_a": lambda: kid_call(0), "kid_b": lambda: kid_call(1), "kid_c": lambda: kid_call(2),
    "pa_station": lambda: announce("station"), "pa_bus": lambda: announce("bus"), "tannoy": tannoy,
    "dish_a": lambda: dish(2.0, 1.2), "dish_b": lambda: dish(7.0, 1.4), "dish_c": lambda: dish(6.0, 1.0),
    "wok_a": lambda: wok_toss(0), "wok_b": lambda: wok_toss(1), "chop_a": lambda: chop(0), "chop_b": lambda: chop(1),
    "bus_door": bus_door, "horn_car": horn_car, "monkey_a": lambda: monkey(0), "monkey_b": lambda: monkey(1), "elephant": elephant,
    "shutter": shutter, "scissors_a": lambda: scissors(0), "scissors_b": lambda: scissors(1), "clipper": clipper,
    "balloon": balloon, "coins_a": lambda: coins(0), "coins_b": lambda: coins(1), "broom": broom, "firecracker": firecracker,
    "ice_block": bamboo_block, "tractor": tractor, "boat_putt": boat_putt, "hens": hens, "cat": cat, "phone": phone,
    "lift_ding": lambda: ding("lift"), "counter_ding": lambda: ding("counter"), "monitor": monitor, "printer": printer,
    "slippers": slippers, "bath_splash": bath_splash, "skate_fall": skate_fall, "weld": weld, "steel_drop": steel_drop,
    "scale_tick": scale_tick, "bottles": bottles, "cloth_rip": cloth_rip, "train_horn": train_horn, "train_in": train_in,
    "applause": lambda: clap_real(2.5),
}
