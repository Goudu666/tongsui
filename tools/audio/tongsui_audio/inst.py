"""《同岁》的乐器。

先是合成的那一套，文件最后（「真乐器」）把其中大半换成录下来的（sampler.py，MIT 许可的音色库）。
合成的那套留着：有几件没有录音可换（青年的电子铃、响指、泛音垫），其余的拿来定音量，
也能用 TONGSUI_SYNTH=1 整套退回去对比。

两个家族，对应两位玩家：
  拨（青）：八音盒 → 木吉他 → 电吉他 → 钢琴 → 颤音琴      一下一下的，有头没尾
  吟（梅）：竖笛   → 口琴   → 合成主音 → 大提琴 → 单簧管    连着的，有气息
（11-12 起老年不再用三弦、二胡：用户不要水墨 / 国风的意境。sanxian 和 erhu 留着，二胡只在街上的环境音里。）

拨的乐器按「每个泛音各自衰减」做加法合成；吟的乐器先画一条连续的音高曲线
（带滑音和揉弦），再让每个泛音穿过共鸣峰，所以揉弦时音色会跟着动。
"""
from __future__ import annotations

import os
from functools import lru_cache

import numpy as np
from scipy import signal

from .dsp import (SR, TAU, adsr, bp, cents, colored, fade, hp, lfo_noise, lp, midi, modal, peak, reson, rng_for,
                  sec, shelf, softclip, times, white)


# ============================================================ 拨：加法 ====

def _partials(freq: float, n: int, amps, taus, inharm: float = 0.0, detune: float = 0.0, seed: int = 0):
    tt = times(n)
    out = np.zeros(n)
    rng = np.random.default_rng(seed)
    for k, (a, tau) in enumerate(zip(amps, taus), start=1):
        fk = freq * k * np.sqrt(1.0 + inharm * k * k) * (1.0 + detune * rng.uniform(-1, 1))
        if fk > SR * 0.45 or a == 0:
            continue
        out += a * np.exp(-tt / tau) * np.sin(TAU * fk * tt + rng.uniform(0, TAU) * (k > 1))
    return out


def _string(freq, dur, vel, *, pluck_pos, tau0, tau_slope, n_harm, bright, inharm, release, seed, damp=0.06):
    """拨弦：泛音初始幅度由拨弦位置决定，越高的泛音掉得越快；松手后整体快速收掉。"""
    n = sec(dur + release)
    k = np.arange(1, n_harm + 1)
    amps = np.abs(np.sin(k * np.pi * pluck_pos)) / k ** (1.0 + (1.0 - bright) * 0.9 + (1 - vel) * 0.5)
    taus = tau0 / (1.0 + (k * freq / tau_slope) ** 1.15)
    y = _partials(freq, n, amps, taus, inharm, 0.0004, seed)
    hold = sec(dur)
    if hold < n:
        y[hold:] *= np.exp(-np.arange(n - hold) / (SR * damp))
    return y


@lru_cache(maxsize=4096)
def music_box(m: float, dur: float, vel: float = 0.8) -> np.ndarray:
    """八音盒：玻璃般清透的梳齿泛音，带极轻的微拍颤与温润木盒共鸣。"""
    f = midi(m)
    n = sec(max(dur, 0.2) + 1.8)
    tau = 1.65 * (523.0 / f) ** 0.45
    y = modal(n, [f, 1.0008 * f, 2.0 * f, 3.005 * f, 4.01 * f, 6.27 * f, 9.1 * f],
              [tau, tau * 1.08, tau * 0.48, tau * 0.26, tau * 0.14, 0.055, 0.028],
              [0.92, 0.12, 0.17, 0.055, 0.022 * vel, 0.11 * vel, 0.045 * vel])
    rng = np.random.default_rng(int(round(m * 100)))
    k = sec(0.004)
    y[:k] += bp(white(k, rng), 2400, 6800) * np.linspace(1, 0, k) ** 1.4 * 0.10 * vel
    y = y + reson(y, 380, 2.2, 0.24) + reson(y, 820, 3.0, 0.11)  # 木盒子温润共鸣
    return fade(lp(y, 7200) * vel, 0.0006, 0.06)


def music_box_hit(m: float, vel: float = 0.6) -> np.ndarray:
    """早上那一层用的八音盒（老年）：童年的那只，隔了几十年又响了。"""
    return music_box(m, 0.6, vel) * 0.8


@lru_cache(maxsize=4096)
def kalimba(m: float, dur: float, vel: float = 0.8) -> np.ndarray:
    """拇指琴 / 木琴一类的软木头音，童年的伴奏。"""
    f = midi(m)
    n = sec(max(dur, 0.15) + 0.9)
    tau = 0.55 * (330.0 / f) ** 0.4
    y = modal(n, [f, 3.92 * f, 9.2 * f, 2.0 * f], [tau, 0.07, 0.025, tau * 0.5], [1.0, 0.22 * vel, 0.08 * vel, 0.08])
    rng = np.random.default_rng(int(m * 100) + 1)
    k = sec(0.012)
    y[:k] += lp(white(k, rng), 900) * np.linspace(1, 0, k) ** 2 * 0.5 * vel
    return fade(y * vel, 0.001, 0.04)


@lru_cache(maxsize=4096)
def guitar(m: float, dur: float, vel: float = 0.8, nylon: bool = False) -> np.ndarray:
    """木吉他。nylon=True 更闷更圆，用来做分解和弦的伴奏。增强琴箱共鸣与柔滑拨弦起音。"""
    f = midi(m)
    y = _string(f, dur, vel, pluck_pos=0.23 if nylon else 0.16, tau0=2.9 if nylon else 3.5,
                tau_slope=1650 if nylon else 2350, n_harm=20 if nylon else 28, bright=0.38 if nylon else 0.58,
                inharm=0.00007, release=0.42, seed=int(round(m * 10)), damp=0.075)
    rng = np.random.default_rng(int(round(m * 100)) + 2)
    k = sec(0.011)
    env_p = np.linspace(1, 0, k) ** 1.6
    # 指腹的暖木拨触 + 轻柔指甲光泽，避免刺耳起音
    y[:k] += bp(white(k, rng), 480, 2600) * env_p * 0.12 * vel
    if not nylon:
        k2 = sec(0.006)
        y[:k2] += bp(white(k2, rng), 1800, 3600) * np.linspace(1, 0, k2) * 0.07 * vel
    # 云杉面板与音孔的木质箱体共鸣
    body = reson(y, 98, 5.5, 0.45) + reson(y, 205, 4.8, 0.32) + reson(y, 415, 3.8, 0.18)
    if m >= 52:
        body = body + reson(y, max(80.0, f * 0.5), 8.0, 0.08)
    y = y + body
    # 极短的箱内空气早反射，增加木质空间厚度（保持单声道契约，便于外层声像定位）
    d_air = sec(0.0022)
    if len(y) > d_air:
        air = np.zeros_like(y)
        air[d_air:] = lp(y[:-d_air], 2200) * 0.11
        y = y + air
    if nylon:
        y = shelf(y, 3400, -1.5, high=True)
    return fade(lp(y, 5600 if not nylon else 4200) * vel * 0.56, 0.0014, 0.06)


@lru_cache(maxsize=4096)
def egtr(m: float, dur: float, vel: float = 0.8) -> np.ndarray:
    """清音电吉他：三路微失谐合唱与颈拾音器温润圆音，带淡淡电子管光泽与黄昏空气感。"""
    f = midi(m)
    a = _string(f, dur, vel, pluck_pos=0.22, tau0=4.8, tau_slope=3000, n_harm=22, bright=0.52, inharm=0.000045,
                release=0.58, seed=int(round(m * 10)) + 5, damp=0.14)
    b = _string(f * cents(4.5), dur, vel, pluck_pos=0.22, tau0=4.8, tau_slope=3000, n_harm=22, bright=0.52,
                inharm=0.000045, release=0.58, seed=int(round(m * 10)) + 6, damp=0.14)
    c = _string(f * cents(-3.8), dur, vel, pluck_pos=0.22, tau0=4.8, tau_slope=3000, n_harm=22, bright=0.52,
                inharm=0.000045, release=0.58, seed=int(round(m * 10)) + 7, damp=0.14)
    y = np.array(a, dtype=np.float64, copy=True)
    d1, d2 = sec(0.0018), sec(0.0031)
    if len(y) > d1:
        y[d1:] += 0.38 * b[:-d1]
    if len(y) > d2:
        y[d2:] += 0.30 * c[:-d2]
    y = peak(y, 1800, 1.0, 2.5)
    y = peak(y, 380, 1.1, 1.5)
    y = softclip(y * 1.15, 1.05) / 1.15
    return fade(lp(y, 4800) * vel * 0.48, 0.0022, 0.075)


@lru_cache(maxsize=4096)
def piano(m: float, dur: float, vel: float = 0.7) -> np.ndarray:
    """电影感毛毡三角钢琴：温暖木质击弦、细腻泛音列、双段耦合衰减与音板琴弦共鸣。"""
    f = midi(m)
    n_h = 30 if m < 58 else (22 if m < 72 else 16)
    k = np.arange(1, n_h + 1)
    # 毛毡琴槌位置（约 1/7.8）+ 高次泛音指数柔化衰减
    hammer = np.abs(np.sin(k * np.pi / 7.8)) + 0.06
    felt_roll = np.exp(-((k * f / (2600.0 + 3600.0 * vel)) ** 1.4))
    amps = hammer * felt_roll / k ** (1.08 + (1.0 - vel) * 0.72)
    tau0 = 4.9 * (261.0 / f) ** 0.52
    taus = tau0 / k ** 0.80
    n = sec(dur + 0.85)
    b_inh = 0.00022 * (f / 261.0) ** 1.15
    y = np.zeros(n, dtype=np.float64)
    for i, det in enumerate((-0.95, 0.0, 1.15)):
        y += _partials(f * cents(det), n, amps, taus, b_inh, 0.0, int(round(m * 10)) + i)
    # 耦合琴弦双段衰减：前段饱满歌唱，后段悠长余韵
    tt = times(n)
    y *= 0.58 + 0.42 * np.exp(-tt / 0.42)
    hold = sec(dur)
    if hold < n:
        y[hold:] *= np.exp(-np.arange(n - hold) / (SR * 0.18))
    # 极柔和的毛毡槌击木质闷响 + 轻微琴键毛呢摩擦
    rng = np.random.default_rng(int(round(m * 100)) + 3)
    kn = min(n, sec(0.032))
    if kn > 0:
        y[:kn] += lp(white(kn, rng), 420) * np.linspace(1, 0, kn) ** 2.2 * 0.28 * vel
    kn2 = min(n, sec(0.018))
    if kn2 > 0:
        y[:kn2] += bp(white(kn2, rng), 600, 1400) * np.linspace(1, 0, kn2) ** 1.8 * 0.08 * vel
    # 云杉音板木质共鸣 + 轻微纯八度/十二度琴弦共鸣泛光（不引入异音）
    board = reson(y, 130, 3.2, 0.16) + reson(y, 290, 2.8, 0.14) + reson(y, 640, 2.4, 0.09)
    symp = np.zeros(n, dtype=np.float64)
    if f * 2.0 < SR * 0.40:
        symp += reson(y, f * 2.0, 18.0, 0.08)
    if f * 3.0 < SR * 0.40:
        symp += reson(y, f * 3.0, 22.0, 0.04)
    symp_env = 1.0 - np.exp(-tt / 0.09)
    y = y + board + symp * symp_env
    y = lp(y, 1650 + 3400 * vel, 2)  # 毛毡温润，高音不暗闷也不刺耳
    return fade(y * vel * 0.25, 0.0022, 0.10)


@lru_cache(maxsize=4096)
def epiano(m: float, dur: float, vel: float = 0.7) -> np.ndarray:
    """电钢琴（音叉式）：双路微失谐 FM 调频，击键微亮后化作温暖天鹅绒般的声场余韵。"""
    f = midi(m)
    n = sec(dur + 0.85)
    tt = times(n)
    idx = (1.55 * vel + 0.24) * np.exp(-tt / 0.30) + 0.22
    body1 = np.sin(TAU * f * tt + idx * np.sin(TAU * f * tt))
    f2 = f * cents(1.8)
    body2 = np.sin(TAU * f2 * tt + (idx * 0.85) * np.sin(TAU * f2 * tt))
    tine = 0.075 * vel * np.exp(-tt / 0.042) * np.sin(TAU * f * 14.0 * tt + 0.55 * np.sin(TAU * f * tt))
    glow = 0.09 * np.exp(-tt / 0.9) * np.sin(TAU * f * 2.0 * tt)
    y = (body1 + 0.22 * body2 + tine + glow) * np.exp(-tt / (3.0 * (261.0 / f) ** 0.38))
    hold = sec(dur)
    if hold < n:
        y[hold:] *= np.exp(-np.arange(n - hold) / (SR * 0.18))
    y = peak(y, 320, 0.9, 1.5)
    y = softclip(y * 1.12, 1.05) / 1.12
    return fade(lp(y, 3800) * vel * 0.36, 0.003, 0.10)


@lru_cache(maxsize=4096)
def sanxian(m: float, dur: float, vel: float = 0.8, slide: float = 0.0) -> np.ndarray:
    """三弦：蟒皮蒙的鼓面，头子硬、收得快、带鼻音；slide 是起音时从下面滑上来的半音数。"""
    f = midi(m)
    n = sec(dur + 0.4)
    tt = times(n)
    k = np.arange(1, 25)
    amps = np.abs(np.sin(k * np.pi * 0.09)) / k ** 0.85
    taus = (1.25 * (196.0 / f) ** 0.3) / (1.0 + (k * f / 1700.0) ** 1.3)
    if slide != 0.0:
        bend = cents(-100.0 * slide * np.exp(-tt / 0.07))
    else:
        bend = cents(18.0 * np.exp(-tt / 0.02))  # 弦刚拨开时音高略高
    ph = TAU * np.cumsum(f * bend) / SR
    y = np.zeros(n)
    rng = np.random.default_rng(int(m * 10) + 9)
    for kk, a, tau in zip(k, amps, taus):
        if f * kk > SR * 0.45:
            break
        y += a * np.exp(-tt / tau) * np.sin(kk * ph + rng.uniform(0, TAU))
    kn = sec(0.006)
    y[:kn] += bp(white(kn, rng), 1000, 4500) * np.linspace(1, 0, kn) * 0.4 * vel  # 指甲
    y = y + reson(y, 760, 3.5, 0.9) + reson(y, 1850, 4.0, 0.4) + reson(y, 290, 5.0, 0.4)  # 皮面
    y = shelf(y, 2800, -4.0)  # 2~6 kHz 那一截太冲，按下去一点
    hold = sec(dur)
    if hold < n:
        y[hold:] *= np.exp(-np.arange(n - hold) / (SR * 0.05))
    return fade(y * vel * 0.33, 0.0008, 0.05)


@lru_cache(maxsize=4096)
def vibes(m: float, dur: float, vel: float = 0.7) -> np.ndarray:
    """颤音琴（老年）：软槌敲铝条，余音悠长澄澈，共鸣管电机柔和呼吸。"""
    f = midi(m)
    n = sec(dur + 1.45)
    tt = times(n)
    tau = 3.2 * (440.0 / f) ** 0.35
    y = modal(n, [f, 4.0 * f, 10.0 * f], [tau, tau * 0.19, 0.055], [1.0, 0.10 * vel, 0.022 * vel])
    y = y + reson(y, max(120.0, f), 5.0, 0.14)
    trem = 1.0 - 0.24 * (0.5 + 0.5 * np.sin(TAU * 4.4 * tt + m))  # 电机柔和呼吸
    y = y * (0.56 + 0.44 * trem)
    rng = np.random.default_rng(int(round(m * 100)) + 15)
    k = sec(0.011)
    y[:k] += lp(white(k, rng), 1150) * np.linspace(1, 0, k) ** 2 * 0.10 * vel  # 软毛线槌
    hold = sec(dur)
    if hold < n:
        y[hold:] *= np.exp(-np.arange(n - hold) / (SR * 0.28))
    return fade(lp(y, 5800) * vel * 0.40, 0.0012, 0.09)


@lru_cache(maxsize=4096)
def bass(m: float, dur: float, vel: float = 0.7, soft: bool = True) -> np.ndarray:
    f = midi(m)
    y = _string(f, dur, vel, pluck_pos=0.3, tau0=2.2, tau_slope=500 if soft else 900, n_harm=10, bright=0.2,
                inharm=0.0, release=0.2, seed=int(m * 10) + 4)
    return fade(lp(y, 700 if soft else 1400) * vel * 0.8, 0.004, 0.05)


# ============================================================ 吟：连音 ====

def _spectral_env(formants, tilt_db_oct: float, cutoff: float):
    """共鸣峰曲线：返回一个函数 gain(freq)，用对数频率网格查表。"""
    grid = np.geomspace(40.0, SR / 2, 512)
    g = np.zeros_like(grid)
    for fc, width_oct, gdb in formants:
        g += gdb * np.exp(-0.5 * (np.log2(grid / fc) / width_oct) ** 2)
    g += tilt_db_oct * np.log2(grid / 200.0)
    g -= 24.0 * np.clip(np.log2(grid / cutoff), 0, None)
    lin = 10 ** (g / 20.0)
    lg = np.log(grid)
    return lambda fr: np.interp(np.log(np.maximum(fr, 40.0)), lg, lin)


MODELS = {
    # name: 共鸣峰 (Hz, 宽度/倍频程, dB)，频谱倾斜，高切，泛音数，奇偶比，气息噪声，起音，收音，揉弦(Hz, 音分, 延迟)，滑音秒
    # 可选：air 气声的频带（默认 1200~7000），chiff 吐音那一下气声多冒多少（默认 0，不冒）
    "recorder": dict(formants=[(880, 1.25, 3.2)], tilt=-13.2, cutoff=4800, harm=8, even=0.35, breath=0.024,
                     air=(850, 4400), chiff=1.35, attack=0.042, release=0.085, vib=(4.7, 5.5, 0.32), glide=0.014,
                     drift=4.5),
    "harmonica": dict(formants=[(1350, 0.72, 6.2), (2550, 0.55, 2.0), (580, 0.85, 4.5)], tilt=-6.8, cutoff=4800, harm=24,
                      even=0.9, breath=0.011, air=(850, 4200), chiff=0.72, attack=0.055, release=0.11,
                      vib=(5.1, 6.8, 0.28), glide=0.022, drift=2.8),
    "lead": dict(formants=[(1060, 1.05, 4.2)], tilt=-10.8, cutoff=3600, harm=10, even=0.28, breath=0.006,
                 attack=0.04, release=0.15, vib=(5.3, 14.5, 0.25), glide=0.055, drift=1.5),
    "cello": dict(formants=[(235, 0.55, 4.8), (460, 0.5, 4.2), (1420, 0.58, 5.0), (2450, 0.55, 2.0)], tilt=-7.6, cutoff=4300,
                  harm=30, even=0.95, breath=0.011, air=(650, 3400), chiff=0.6, attack=0.135, release=0.22,
                  vib=(5.1, 17.5, 0.26), glide=0.065, drift=1.8),
    "erhu": dict(formants=[(520, 0.5, 4), (1150, 0.45, 10), (2100, 0.4, 4), (3100, 0.45, 3.0)], tilt=-7.5,
                 cutoff=6000, harm=32, even=0.9, breath=0.016, air=(800, 4500), attack=0.07, release=0.12,
                 vib=(5.8, 26.0, 0.22), glide=0.085, drift=3.0),
    "pad": dict(formants=[(460, 1.25, 3.4), (1150, 0.9, 1.5)], tilt=-11.8, cutoff=2800, harm=14, even=0.72, breath=0.0,
                attack=0.58, release=1.15, vib=(4.4, 5.5, 0.55), glide=0.04, drift=3.8),
    "organ": dict(formants=[(700, 1.0, 4), (1800, 0.8, 2)], tilt=-8.0, cutoff=3200, harm=14, even=0.5, breath=0.01,
                  attack=0.3, release=0.6, vib=(0.0, 0.0, 1.0), glide=0.01, drift=6.0),
    # ---- 傍晚那一层（eve）用的：暖、低、长 ----
    "ocarina": dict(formants=[(700, 1.0, 2)], tilt=-20.0, cutoff=3000, harm=5, even=0.15, breath=0.008,
                    air=(600, 3000), chiff=0.8, attack=0.07, release=0.18, vib=(4.8, 7.0, 0.4), glide=0.03, drift=3.0),
    "xiao": dict(formants=[(800, 0.9, 3), (1600, 0.7, 1)], tilt=-15.0, cutoff=3500, harm=8, even=0.3, breath=0.022,
                 air=(500, 3200), chiff=0.6, attack=0.13, release=0.28, vib=(4.5, 10.0, 0.45), glide=0.08, drift=4.0),
    "xun": dict(formants=[(450, 0.8, 3)], tilt=-17.0, cutoff=2400, harm=7, even=0.12, breath=0.022,
                air=(400, 2500), chiff=0.5, attack=0.16, release=0.32, vib=(4.0, 8.0, 0.5), glide=0.06, drift=5.0),
    "viola": dict(formants=[(360, 0.58, 5.2), (760, 0.52, 3.2), (1620, 0.6, 2.2)], tilt=-9.0, cutoff=3650, harm=24,
                  even=0.95, breath=0.007, air=(700, 3600), chiff=0.5, attack=0.22, release=0.38,
                  vib=(5.0, 13.5, 0.30), glide=0.075, drift=2.0),
    "strings": dict(formants=[(280, 0.75, 3.6), (650, 0.7, 2.2), (1200, 0.8, 1.8)], tilt=-10.8, cutoff=2600, harm=22,
                    even=0.92, breath=0.0, attack=0.72, release=1.45, vib=(5.1, 8.5, 0.50), glide=0.11, drift=2.8),
    "warm": dict(formants=[(400, 1.0, 2.5)], tilt=-10.2, cutoff=1850, harm=18, even=0.82, breath=0.0,
                 attack=0.95, release=1.6, vib=(4.0, 3.0, 0.7), glide=0.06, drift=4.5),
    "glass": dict(formants=[(1500, 1.5, 0)], tilt=-24.0, cutoff=4000, harm=3, even=0.4, breath=0.0,
                  attack=1.2, release=1.6, vib=(0.0, 0.0, 1.0), glide=0.05, drift=2.0),
    # ---- 11-12 换掉国风之后加的 ----
    # 单簧管（老年的梅）：闭管，奇次泛音为主，低音区又暗又圆；长音轻轻起揉
    "clarinet": dict(formants=[(360, 0.72, 3.6), (1420, 0.62, 3.5), (2700, 0.55, 1.2)], tilt=-9.8, cutoff=4000, harm=22,
                     even=0.18, breath=0.011, air=(650, 3900), chiff=0.48, attack=0.072, release=0.15,
                     vib=(4.6, 4.5, 0.42), glide=0.032, drift=2.0),
    # 柔音号（老年傍晚）：铜管里最软的，像远处有人在阳台上吹
    "flugel": dict(formants=[(540, 0.82, 4.2), (1120, 0.7, 3.0), (2200, 0.6, 0.5)], tilt=-12.6, cutoff=2900, harm=16,
                   even=0.9, breath=0.009, air=(600, 3000), chiff=0.38, attack=0.085, release=0.24,
                   vib=(4.9, 9.5, 0.38), glide=0.038, drift=2.4),
    # 人声和声「呜——」（R&B 的伴唱，用在「合」那一层）：o / u 之间的元音，气声多一点
    "vox": dict(formants=[(330, 0.35, 9), (800, 0.4, 6), (2400, 0.5, 1.5)], tilt=-11.0, cutoff=3200, harm=26,
                even=0.9, breath=0.02, air=(600, 3800), attack=0.22, release=0.42, vib=(5.1, 12.5, 0.42), glide=0.065,
                drift=3.8),
    # 口风琴（少年傍晚）：音乐课上那种，簧片的鼻音，不揉音
    "melodica": dict(formants=[(1250, 0.8, 4), (500, 0.9, 2)], tilt=-10.5, cutoff=3600, harm=20,
                     even=0.75, breath=0.01, air=(900, 4000), chiff=0.6, attack=0.035, release=0.08,
                     vib=(0.0, 0.0, 1.0), glide=0.015, drift=3.0),
}


def sustained_line(notes, total: float, model: str, seed: int = 1, level: float = 0.5, glide_scale: float = 1.0):
    """把一串音（start_sec, dur_sec, midi, vel）渲染成一条连着的旋律线。

    相邻两个音之间如果没有空隙，音高曲线会滑过去（二胡的滑音、口琴的连吹），
    每个音各有一个小的音量包络，所以换音时听得出「换弓」；长音延迟余弦渐入自然揉弦。
    """
    p = MODELS[model]
    n = sec(total)
    rng = np.random.default_rng(seed)
    logf = np.zeros(n)
    amp = np.zeros(n)
    vib_depth = np.zeros(n)
    filled = np.zeros(n, dtype=bool)
    notes = sorted(notes)
    for i, (st, du, m, vel) in enumerate(notes):
        a, b = sec(st), min(n, sec(st + du + p["release"]))
        if a >= n:
            continue
        hold = min(n, sec(st + du)) - a
        env = adsr(hold, p["attack"] * (1.3 - 0.5 * vel), 0.25, 0.82, p["release"])[: b - a]
        b = a + len(env)
        # 每个音里一点气息 / 弓压的起伏
        env = env * (1.0 + 0.07 * lfo_noise(len(env), 3.0, rng))
        amp[a:b] = np.maximum(amp[a:b], env * vel)
        end = min(n, sec(st + du) + sec(0.02))
        logf[a:end] = np.log(midi(m))
        filled[a:end] = True
        rate, depth, delay = p["vib"]
        d_off = sec(delay)
        if depth > 0 and hold > d_off + sec(0.06):
            end_vib = min(n, a + hold)
            k_eff = end_vib - (a + d_off)
            if k_eff > 0:
                ramp_n = max(1, sec(0.32))
                u = np.minimum(1.0, np.arange(k_eff) / ramp_n)
                vib_depth[a + d_off:end_vib] = depth * (0.5 - 0.5 * np.cos(np.pi * u))
    if not filled.any():
        return np.zeros(n)
    # 没有音的地方沿用最近的音高，避免滑音从 0 滑上来
    idx = np.where(filled, np.arange(n), 0)
    np.maximum.accumulate(idx, out=idx)
    first = np.argmax(filled)
    logf = logf[idx]
    logf[:first] = logf[first]
    g = max(8, sec(p["glide"] * glide_scale))
    kernel = np.hanning(g * 2 + 1)
    kernel /= kernel.sum()
    logf = signal.fftconvolve(np.pad(logf, g, mode="edge"), kernel, mode="valid")
    p_vib = np.pad(vib_depth, 600, mode="edge")
    cs = np.concatenate(([0.0], np.cumsum(p_vib)))
    vib_depth = (cs[1201:] - cs[:-1201]) / 1201.0
    tt = times(n)
    rate = p["vib"][0] * (1.0 + 0.06 * lfo_noise(n, 0.7, rng))
    vib = np.sin(TAU * np.cumsum(rate) / SR) * vib_depth
    drift = p["drift"] * lfo_noise(n, 1.5, rng)
    freq = np.exp(logf) * cents(vib + drift)
    phase = TAU * np.cumsum(freq) / SR
    gain = _spectral_env(p["formants"], p["tilt"], p["cutoff"])
    out = np.zeros(n)
    bright = 0.6 + 0.4 * np.clip(amp, 0, 1)  # 用力时亮一点
    for k in range(1, p["harm"] + 1):
        fk = freq * k
        a_k = gain(fk) * (1.0 if k % 2 == 1 else p["even"]) * np.where(fk < SR * 0.45, 1.0, 0.0)
        if k > 3:
            a_k = a_k * bright ** (k / 6.0)
        out += a_k * np.sin(k * phase + rng.uniform(0, TAU))
    out /= max(1e-9, np.sqrt(np.mean(out[amp > 0.05] ** 2)) if (amp > 0.05).any() else 1.0)
    if p["breath"] > 0:
        lo, hi = p.get("air", (1200, 7000))
        air = bp(white(n, rng), lo, hi) * p["breath"] * 1.6
        air *= 0.6 + 0.4 * np.abs(lfo_noise(n, 9.0, rng))
        if p.get("chiff", 0) > 0:  # 气声主要在吐音那一下，拉长了就淡下去（真吹的时候也是这样）
            on = np.zeros(n)
            for st, du, m, vel in notes:
                a = sec(st)
                if 0 <= a < n:
                    k = min(n - a, sec(0.18))
                    on[a:a + k] = np.maximum(on[a:a + k], np.exp(-np.arange(k) / (SR * 0.045)))
            air *= 0.55 + p["chiff"] * on
        out += air
    return out * amp * level * 0.25


def harmonica_line(notes, total: float, seed: int = 1, level: float = 0.5):
    """复音口琴：两排簧片差几个音分，自己就会颤。"""
    a = sustained_line(notes, total, "harmonica", seed, level)
    shifted = [(st, du, m + 0.11, vel) for st, du, m, vel in notes]
    b = sustained_line(shifted, total, "harmonica", seed + 1, level)
    return 0.6 * a + 0.5 * b


def ensemble_line(notes, total: float, model: str, seed: int = 1, level: float = 0.5, voices: int = 3, spread: float = 9.0):
    out = np.zeros(sec(total))
    mid_v = (voices - 1) / 2.0
    for v in range(voices):
        det = (v - mid_v) * spread / 100.0
        gs = 1.0 + 0.08 * (v - mid_v)
        out += sustained_line([(st, du, m + det, vel) for st, du, m, vel in notes], total, model, seed + v * 13,
                              level, glide_scale=gs)
    return out / np.sqrt(voices)


# ============================================================ 打击 ====

def kick(vel: float = 0.8) -> np.ndarray:
    n = sec(0.28)
    tt = times(n)
    f = 46 + 70 * np.exp(-tt / 0.035)
    y = np.sin(TAU * np.cumsum(f) / SR) * np.exp(-tt / 0.11)
    return fade(lp(y, 900) * vel, 0.001, 0.03)


def rim(vel: float = 0.6, seed: int = 0) -> np.ndarray:
    rng = np.random.default_rng(seed)
    y = modal(sec(0.09), [1720, 2480, 760], [0.018, 0.012, 0.03], [1.0, 0.5, 0.4], rng, 0.0015)
    return y * vel * 0.5


def hat(vel: float = 0.4, seed: int = 0, open_: bool = False) -> np.ndarray:
    rng = np.random.default_rng(100 + seed)
    n = sec(0.22 if open_ else 0.06)
    y = hp(white(n, rng), 7000, 3) * np.exp(-times(n) / (0.07 if open_ else 0.014))
    return fade(y * vel * 0.25, 0.0005, 0.005)


def shaker(vel: float = 0.4, seed: int = 0) -> np.ndarray:
    rng = np.random.default_rng(200 + seed)
    n = sec(0.09)
    env = np.sin(np.pi * np.arange(n) / n) ** 2 * np.exp(-times(n) / 0.04)
    return bp(white(n, rng), 3500, 9000) * env * vel * 0.3


def woodblock(vel: float = 0.6, pitch: float = 1.0, seed: int = 0) -> np.ndarray:
    rng = np.random.default_rng(300 + seed)
    return modal(sec(0.12), [880 * pitch, 1420 * pitch, 2650 * pitch], [0.03, 0.02, 0.008], [1.0, 0.55, 0.25], rng, 0.001) * vel * 0.5


def triangle(vel: float = 0.4) -> np.ndarray:
    return modal(sec(1.6), [4180, 5630, 7910, 10240], [0.7, 0.5, 0.35, 0.2], [1.0, 0.7, 0.5, 0.3]) * vel * 0.12


# ============================================================ 早上那一层（morn）：亮、稀、高 ====
# 都是一下一下的高音点。2~6 kHz 是耳朵最敏感的地方，所以高的泛音都压得很低，亮靠基音的音区，不靠刺。

@lru_cache(maxsize=1024)
def glock(m: float, vel: float = 0.6) -> np.ndarray:
    """玩具钟琴：软槌敲小钢条。钢条的泛音是 2.76、5.4 倍，不和谐，所以压得很轻。"""
    f = midi(m)
    n = sec(2.0)
    tau = 1.1 * (1000.0 / f) ** 0.3
    y = modal(n, [f, 2.76 * f, 5.40 * f], [tau, 0.22, 0.06], [1.0, 0.08 * vel, 0.02 * vel])
    rng = np.random.default_rng(int(m * 100) + 11)
    k = sec(0.006)
    y[:k] += lp(white(k, rng), 2500) * np.linspace(1, 0, k) * 0.1 * vel  # 槌头是软的
    return fade(lp(y, 6000) * vel * 0.5, 0.0008, 0.06)


@lru_cache(maxsize=1024)
def harmonic(m: float, vel: float = 0.6) -> np.ndarray:
    """吉他的泛音：手指轻点十二品，几乎是一个纯音，挂得很久。"""
    f = midi(m)
    n = sec(3.0)
    y = modal(n, [f, 2.0 * f, 3.0 * f], [1.7 * (660.0 / f) ** 0.3, 0.5, 0.15], [1.0, 0.07, 0.015])
    rng = np.random.default_rng(int(m * 100) + 12)
    k = sec(0.01)
    y[:k] += lp(white(k, rng), 1800) * np.linspace(1, 0, k) ** 2 * 0.06 * vel
    return fade(y * vel * 0.5, 0.004, 0.08)


@lru_cache(maxsize=1024)
def fm_bell(m: float, vel: float = 0.6) -> np.ndarray:
    """电子铃（青年）：两算子调频，调制比 3.5 有一点钟的味道，亮的那一下很快收掉。"""
    f = midi(m)
    n = sec(2.4)
    tt = times(n)
    idx = (0.9 * vel + 0.1) * np.exp(-tt / 0.18) + 0.08
    y = np.sin(TAU * f * tt + idx * np.sin(TAU * 3.5 * f * tt)) * np.exp(-tt / (1.3 * (880.0 / f) ** 0.3))
    return fade(lp(y, 2800, 4) * vel * 0.32, 0.002, 0.08)


@lru_cache(maxsize=1024)
def celesta(m: float, vel: float = 0.6) -> np.ndarray:
    """钢片琴（中年）：毛毡槌敲钢片，底下有木头共鸣箱，比钟琴圆。"""
    f = midi(m)
    n = sec(2.2)
    tau = 1.0 * (700.0 / f) ** 0.4
    y = modal(n, [f, 2.0 * f, 4.1 * f], [tau, tau * 0.3, 0.06], [1.0, 0.07, 0.025 * vel])
    rng = np.random.default_rng(int(m * 100) + 13)
    k = sec(0.012)
    y[:k] += lp(white(k, rng), 900) * np.linspace(1, 0, k) ** 2 * 0.25 * vel  # 毡槌和琴键的那一下闷响
    y = y + reson(y, 600, 2.5, 0.2)
    return fade(lp(y, 5000) * vel * 0.45, 0.001, 0.06)


@lru_cache(maxsize=1024)
def bowl(m: float, vel: float = 0.5) -> np.ndarray:
    """小铜碗（老年）：轻轻碰一下。每个泛音是一对差一点的频率，余音里有慢慢的「嗡——嗡——」。"""
    f = midi(m)
    n = sec(4.0)
    pairs = [(1.0, 1.0, 2.6), (2.71, 0.06, 1.0), (5.15, 0.012, 0.35)]
    fr, de, am = [], [], []
    for ratio, a, tau in pairs:
        for d in (-1, 1):
            fr.append(f * ratio * (1 + d * 0.0012 * ratio))
            de.append(tau)
            am.append(a * 0.5)
    y = modal(n, fr, de, am)
    rng = np.random.default_rng(int(m * 100) + 14)
    k = sec(0.008)
    y[:k] += lp(white(k, rng), 1500) * np.linspace(1, 0, k) * 0.05 * vel
    return fade(lp(y, 5000) * vel * 0.5, 0.002, 0.2)


@lru_cache(maxsize=1024)
def windchime(m: float, dur: float = 1.6, vel: float = 0.6) -> np.ndarray:
    """夏夜玻璃风铃：清透五声泛音与双微失谐拍颤，带微风拂过般的轻柔晃动。"""
    f = midi(m)
    n = sec(max(dur, 0.35) + 1.4)
    tt = times(n)
    tau = max(0.35, float(dur)) * 0.85 * (1200.0 / f) ** 0.25
    y = modal(n, [f * 0.9991, f * 1.0009, 2.002 * f, 2.76 * f, 4.07 * f],
              [tau, tau * 1.06, tau * 0.42, tau * 0.22, tau * 0.10],
              [0.52, 0.52, 0.18, 0.07 * vel, 0.035 * vel])
    sway = 1.0 - 0.12 * (0.5 + 0.5 * np.sin(TAU * 3.1 * tt + m))
    y = y * sway
    rng = np.random.default_rng(int(round(m * 100)) + 29)
    k = min(n, sec(0.004))
    if k > 0:
        y[:k] += bp(white(k, rng), 2800, 6800) * np.linspace(1, 0, k) ** 2 * 0.08 * vel
    y = hp(y, 300.0, 1)
    return fade(lp(y, 9200.0, 2) * vel * 0.36, 0.0008, 0.12)


def clapper(big: bool, vel: float = 0.8, seed: int = 0) -> np.ndarray:
    """快板。big=大板（两片厚竹，「呱」），否则是节子（五片小竹，「嘀」，有一点散）。"""
    rng = np.random.default_rng(400 + seed)
    if big:
        y = modal(sec(0.12), [1120, 1710, 2580, 3900, 520], [0.022, 0.016, 0.011, 0.007, 0.03],
                  [1.0, 0.8, 0.5, 0.3, 0.3], rng, 0.0015)
        return y * vel * 0.7
    y = np.zeros(sec(0.1))
    for j in range(3):  # 几片小板先后碰上
        at = sec(rng.uniform(0, 0.007) * j)
        p = modal(sec(0.06), [2350 * rng.uniform(0.95, 1.05), 3480, 5150], [0.012, 0.009, 0.006], [1.0, 0.6, 0.35], rng, 0.001)
        y[at:at + len(p)] += p[: len(y) - at] * (0.9 ** j)
    return y * vel * 0.38


# ============================================================ R&B / 现代流行（11-12 用户要的） ====
# 圆的底鼓、拍手叠军鼓、摇摆的踩镲、响指、会滑音的暖贝斯、「呜——」的人声和声。
# 都往暖和软的方向做：底鼓只要圆不要「哒」，军鼓 5 kHz 以上切掉，踩镲压得很低。

def rnb_kick(vel: float = 0.8, long: bool = False) -> np.ndarray:
    """圆的底鼓：起音从 110 Hz 往下滑到 48 Hz，一点点饱和让小喇叭也听得见；long 是 808 式的长尾巴。"""
    n = sec(0.75 if long else 0.38)
    tt = times(n)
    f = 48 + 62 * np.exp(-tt / 0.03)
    body = np.sin(TAU * np.cumsum(f) / SR) * np.exp(-tt / (0.32 if long else 0.13))
    y = softclip(body * 1.6, 1.4) * 0.8
    rng = np.random.default_rng(810)
    k = sec(0.006)
    y[:k] += lp(white(k, rng), 1800) * np.linspace(1, 0, k) * 0.25  # 很轻的「嗒」
    return fade(lp(y, 2200) * vel, 0.0008, 0.04)


def rnb_snare(vel: float = 0.7, seed: int = 0) -> np.ndarray:
    """拍手叠一层软军鼓：三下拍手前后差几毫秒，底下一个 200 Hz 的鼓皮和一小段沙沙的响弦。"""
    rng = np.random.default_rng(820 + seed)
    n = sec(0.32)
    tt = times(n)
    y = np.zeros(n)
    for j, at in enumerate((0.0, 0.009, 0.017)):  # 拍手的几下
        a = sec(at)
        m = n - a
        y[a:] += bp(white(m, rng), 900, 3200) * np.exp(-times(m) / (0.008 if j < 2 else 0.05)) * (0.6 + 0.2 * j)
    y += np.sin(TAU * 196 * tt) * np.exp(-tt / 0.045) * 0.55
    y += bp(white(n, rng), 1500, 5000) * np.exp(-tt / 0.09) * 0.22
    return fade(lp(y, 5200, 4) * vel * 0.42, 0.0005, 0.03)


def rnb_hat(vel: float = 0.4, seed: int = 0) -> np.ndarray:
    """很轻的闭镲：短，往下压在 9 kHz 附近，不扎。"""
    rng = np.random.default_rng(830 + seed)
    n = sec(0.05)
    y = bp(white(n, rng), 6500, 11000) * np.exp(-times(n) / 0.011)
    return fade(y * vel * 0.16, 0.0004, 0.004)


def snap(vel: float = 0.6, seed: int = 0) -> np.ndarray:
    """响指（中年）：一下很短的中高频「啪」，带一点皮肤的闷。"""
    rng = np.random.default_rng(840 + seed)
    n = sec(0.09)
    tt = times(n)
    y = bp(white(n, rng), 1800, 4200) * np.exp(-tt / 0.012) + np.sin(TAU * 1250 * tt) * np.exp(-tt / 0.01) * 0.3
    return fade(lp(y, 5000) * vel * 0.45, 0.0003, 0.01)


@lru_cache(maxsize=4096)
def rbass(m: float, dur: float, vel: float = 0.7, slide_from: float = 0.0) -> np.ndarray:
    """R&B 的暖贝斯：基音为主带两三个泛音，一点点饱和；slide_from 不为 0 时从那个音滑进来（半音数，负的是从下面）。"""
    f = midi(m)
    n = sec(dur + 0.1)
    tt = times(n)
    bend = cents(100.0 * slide_from * np.exp(-tt / 0.06)) if slide_from else np.ones(n)
    ph = TAU * np.cumsum(f * bend) / SR
    y = np.sin(ph) + 0.28 * np.sin(2 * ph) + 0.1 * np.sin(3 * ph)
    env = np.exp(-tt / 1.6)
    k = sec(0.012)
    env[:k] *= np.linspace(0, 1, k)
    hold = sec(dur)
    if hold < n:
        env[hold:] *= np.exp(-np.arange(n - hold) / (SR * 0.03))
    y = softclip(y * env * 1.2, 1.2)
    return fade(lp(y, 900) * vel * 0.55, 0.002, 0.02)


def rhodes_trem(y: np.ndarray, rate: float, depth: float = 0.35) -> np.ndarray:
    """电钢琴的左右颤：单声道进，立体声出。"""
    tt = times(len(y))
    l = 1.0 - depth * (0.5 + 0.5 * np.sin(TAU * rate * tt))
    r = 1.0 - depth * (0.5 - 0.5 * np.sin(TAU * rate * tt))
    return np.stack([y * l, y * r], axis=1)


# ============================================================ 真乐器（12-23） ====
# 上面合成的钢琴、吉他、大提琴，拿听音模型（ear.py）一听，认成了铜管、汽笛、特雷门琴。
# 这里把同名的函数换成录下来的那件：参数、返回值不变，音量在参考音上和合成的对齐，谱子和混音表都不用动。

def _use_real() -> None:
    from . import sampler as sp
    g = globals()
    syn = {k: g[k] for k in ("music_box", "kalimba", "guitar", "egtr", "piano", "epiano", "vibes", "bass", "rbass", "glock",
                             "harmonic", "celesta", "sustained_line", "kick", "rim", "hat", "shaker", "triangle",
                             "rnb_kick", "rnb_snare", "rnb_hat")}

    def pluck(name, m, dur, vel, old, **kw):
        ref = sp.PLUCK[name][4]
        return sp._pluck(name, m, dur, vel, lambda: old(ref), **kw)

    def one(name, dur=1.0):
        old = syn[name]
        def play(m, d=dur, vel=0.7, *_a):
            return pluck(name, m, d, vel, lambda r: old(r, dur, 0.7))
        return play

    for name in ("music_box", "kalimba", "egtr", "epiano", "vibes", "piano", "bass"):
        g[name] = one(name)

    def guitar(m, dur, vel=0.8, nylon=False):
        return pluck("nylon" if nylon else "guitar", m, dur, vel, lambda r: syn["guitar"](r, 1.0, 0.7, nylon))

    def rbass(m, dur, vel=0.7, slide_from=0.0):
        return pluck("rbass", m, dur, vel, lambda r: syn["rbass"](r, 1.0, 0.7), slide=float(slide_from))
    g["guitar"], g["rbass"] = guitar, rbass

    def bell(name, dur):  # 早上那层的几件：参数是 (音高, 力度)，让它自己响完
        return lambda m, vel=0.6: pluck(name, m, dur, vel, lambda r: syn[name](r, 0.7))
    g["glock"], g["harmonic"], g["celesta"] = bell("glock", 0.4), bell("harmonic", 1.2), bell("celesta", 0.5)

    def sustained_line(notes, total, model, seed=1, level=0.5, glide_scale=1.0):
        if model not in sp.LINE:
            return syn["sustained_line"](notes, total, model, seed, level, glide_scale)
        ref = sp.ref_line(model)
        k = sp._match("line_" + model, lambda: sp.line(ref, 2.0, model, 0.5),
                      lambda: syn["sustained_line"](ref, 2.0, model, 1, 0.5))
        return sp.line(notes, total, model, level) * k

    def harmonica_line(notes, total, seed=1, level=0.5):
        return sustained_line(notes, total, "harmonica", seed, level)  # 录的就是复音的，不用再叠一把

    def ensemble_line(notes, total, model, seed=1, level=0.5, voices=3, spread=9.0):
        if model not in sp.LINE:
            return syn_ensemble(notes, total, model, seed, level, voices, spread)
        k = max(1.0, np.sqrt(voices) * 0.9)  # 原来几把叠起来有多响
        if model == "vox":  # 伴唱：两个人，差一丝丝
            return (sustained_line([(a, d, m - 0.05, v) for a, d, m, v in notes], total, model, seed, level)
                    + sustained_line([(a + 0.012, d, m + 0.05, v) for a, d, m, v in notes], total, model, seed, level)) * 0.6 * k
        return sustained_line(notes, total, model, seed, level) * k  # 弦乐本来就是一组人拉的
    syn_ensemble = g["ensemble_line"]
    g.update(sustained_line=sustained_line, harmonica_line=harmonica_line, ensemble_line=ensemble_line)

    # 鼓：刷子鼓组的底鼓和军鼓，军鼓上叠一下真的拍手；镲用爵士鼓组的，收得短
    def rnb_kick(vel=0.8, long=False):
        if long:
            return sp.hit("kick808", vel, lambda: syn["rnb_kick"](0.7, True))
        return sp.hit("kick", vel, lambda: syn["rnb_kick"](0.7))

    def rnb_snare(vel=0.7, seed=0):
        a = sp.hit("snare", vel, lambda: syn["rnb_snare"](0.7, 0)) * 0.6
        b = sp.hit("clap", vel, lambda: syn["rnb_snare"](0.7, 0)) * 0.55
        out = np.zeros(max(len(a), len(b)))
        out[:len(a)] += a
        out[:len(b)] += b
        return out
    g.update(rnb_kick=rnb_kick, rnb_snare=rnb_snare,
             rnb_hat=lambda vel=0.4, seed=0: sp.hit("hat", vel, lambda: syn["rnb_hat"](0.7, 0)),
             kick=lambda vel=0.8: sp.hit("kick", vel, lambda: syn["kick"](0.7)),
             rim=lambda vel=0.6, seed=0: sp.hit("rim", vel, lambda: syn["rim"](0.7, 0)),
             hat=lambda vel=0.4, seed=0, open_=False: sp.hit("hat", vel, lambda: syn["hat"](0.7, 0)),
             shaker=lambda vel=0.4, seed=0: sp.hit("shaker", vel, lambda: syn["shaker"](0.7, 0)),
             triangle=lambda vel=0.4: sp.hit("triangle", vel, lambda: syn["triangle"](0.7)))


if os.environ.get("TONGSUI_SYNTH") != "1":
    _use_real()
