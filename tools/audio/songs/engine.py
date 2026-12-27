"""新配乐的小录音棚：合成器、采样、鼓、效果、混音。全是数字算出来的，同一份代码两次出来逐字节一样。

一首歌（Song）里有很多轨（立体声 numpy，和整首一样长），轨归到分轨（drums / base / qing / mei / he / night），
每条轨先按响度摆到位（Song.put 的 lu），再进各自的混响、回声。没有耳朵，所以推子全是响度数字，不是「听着差不多」。
"""
from __future__ import annotations

import ctypes
import os
import sys
import zlib
from functools import lru_cache
from pathlib import Path

import numba as nb
import numpy as np
import soundfile as sf
from scipy.ndimage import minimum_filter1d, uniform_filter1d
from scipy.signal import fftconvolve, resample_poly, sosfilt

sys.path.insert(0, str(Path(__file__).resolve().parents[1]))
from tongsui_audio import sampler  # noqa: E402
from tongsui_audio.dsp import _k_weight, hp, lp, peak, shelf  # noqa: E402,F401

SR = 44100
TAU = 2 * np.pi
SHOTS = Path(os.environ.get("TONGSUI_SHOTS", "/usr/share/sonic-pi/samples"))   # CC0，apt 包 sonic-pi-samples


def db(x):
    return 10.0 ** (x / 20.0)


def hz(m):
    return 440.0 * 2.0 ** ((np.asarray(m, dtype=np.float64) - 69) / 12.0)


def rng(*key):
    return np.random.default_rng(zlib.crc32(repr(key).encode()))


def n_of(sec):
    return max(1, int(round(sec * SR)))


def st(x):
    return x if x.ndim == 2 else np.stack([x, x], 1)


def pan(x, p):
    """等功率声像。p −1（左）~ 1（右）。"""
    x = st(x)
    a = (p + 1) * np.pi / 4
    return x * np.array([np.cos(a), np.sin(a)]) * 1.4142


# ------------------------------------------------------------ 振荡器、滤波 ----

@nb.njit(cache=True, fastmath=True)
def _saws(f, ratio, phase, gl, gr, shape):
    """一叠去混叠（polyBLEP）的锯齿 / 方波。f 逐采样频率；ratio 各声部的失谐倍数。shape 0 锯齿，1 方波。"""
    n = len(f)
    out = np.zeros((n, 2))
    for v in range(len(ratio)):
        p = phase[v]
        for i in range(n):
            dt = f[i] * ratio[v] / SR
            p += dt
            if p >= 1.0:
                p -= 1.0
            y = 2.0 * p - 1.0
            if p < dt:
                t = p / dt
                y -= t + t - t * t - 1.0
            elif p > 1.0 - dt:
                t = (p - 1.0) / dt
                y -= t * t + t + t + 1.0
            if shape == 1:
                q = p + 0.5
                if q >= 1.0:
                    q -= 1.0
                z = 2.0 * q - 1.0
                if q < dt:
                    t = q / dt
                    z -= t + t - t * t - 1.0
                elif q > 1.0 - dt:
                    t = (q - 1.0) / dt
                    z -= t * t + t + t + 1.0
                y = (y - z) * 0.6
            out[i, 0] += y * gl[v]
            out[i, 1] += y * gr[v]
    return out


@nb.njit(cache=True, fastmath=True)
def _svf(x, cut, q, mode):
    """零延迟状态变量滤波器，截止频率逐采样走。mode 0 低通 1 带通 2 高通。"""
    n, c = x.shape
    out = np.zeros_like(x)
    k = 1.0 / q
    for ch in range(c):
        s1 = 0.0
        s2 = 0.0
        g = a1 = a2 = a3 = 0.0
        for i in range(n):
            if i % 8 == 0:
                fc = min(max(cut[i], 20.0), SR * 0.45)
                g = np.tan(np.pi * fc / SR)
                a1 = 1.0 / (1.0 + g * (g + k))
                a2 = g * a1
                a3 = g * a2
            v3 = x[i, ch] - s2
            v1 = a1 * s1 + a2 * v3
            v2 = s2 + a2 * s1 + a3 * v3
            s1 = 2.0 * v1 - s1
            s2 = 2.0 * v2 - s2
            if mode == 0:
                out[i, ch] = v2
            elif mode == 1:
                out[i, ch] = v1 * k
            else:
                out[i, ch] = x[i, ch] - k * v1 - v2
    return out


def svf(x, cut, q=0.75, mode=0, poles=2):
    x2 = x if x.ndim == 2 else x[:, None]
    cut = np.broadcast_to(np.asarray(cut, dtype=np.float64), (len(x2),)).copy()
    for _ in range(poles // 2):
        x2 = _svf(np.ascontiguousarray(x2, dtype=np.float64), cut, q, mode)
    return x2 if x.ndim == 2 else x2[:, 0]


def adsr(n_on, a, d, s, r):
    """按住 n_on 个采样再松手。指数形状。"""
    na, nr = n_of(a), n_of(r)
    t = np.arange(n_on)
    env = np.where(t < na, (t / na) ** 0.7, s + (1 - s) * np.exp(-(t - na) / (d * SR / 2.5 + 1)))
    rel = np.exp(-np.arange(nr) / (nr / 5.5)) * np.linspace(1, 0, nr) ** 0.3
    return np.concatenate([env, env[-1] * rel])


def unison(f, voices, det, width, key):
    r = rng("uni", key, voices)
    if voices == 1:
        return np.ones(1), r.random(1), np.array([0.7]), np.array([0.7])
    d = np.linspace(-1, 1, voices)
    d = np.sign(d) * np.abs(d) ** 1.4
    p = np.tile([-1, 1], voices)[:voices] * np.abs(d) * width
    g = (0.55 + 0.45 * (1 - np.abs(d))) / np.sqrt(voices)
    a = (p + 1) * np.pi / 4
    return 2 ** (d * det / 1200), r.random(voices), g * np.cos(a), g * np.sin(a)


@lru_cache(maxsize=2048)
def synth(m, dur, vel=0.8, voices=7, det=16, width=0.9, shape=0, cut=2500, env=3000, envd=0.25, q=0.8, a=0.004, d=0.3,
          s=0.7, r=0.15, poles=2, sub=0.0, rise=0.0, noise=0.0, track=0.4):
    """减法合成的一个音。cut / env 滤波截止和包络量（Hz），rise 滤波慢慢开（秒），track 键盘跟随。"""
    amp = adsr(n_of(dur), a, d, s, r)
    n = len(amp)
    t = np.arange(n) / SR
    f = np.full(n, float(hz(m)))
    y = _saws(f, *unison(f, voices, det, width, (m, shape)), shape)
    if sub:
        y += sub * np.sin(TAU * hz(m - 12) * t)[:, None]
    if noise:
        y += noise * rng("nz", m, dur).standard_normal((n, 2))
    k = 2 ** ((m - 60) / 12 * track)
    e = np.exp(-t / envd * 2.2)
    if rise:
        e = np.minimum(1, t / rise) * np.exp(-np.maximum(0, t - rise) / envd)
    y = svf(y, cut * k + env * (0.35 + 0.65 * vel) * e, q, 0, poles)
    return (y * amp[:, None] * vel).astype(np.float32)


def mono_line(notes, n, glide=0.05, voices=3, det=9, width=0.5, shape=0, cut=1800, env=2500, envd=0.2, q=0.9, a=0.006, r=0.1,
              vib=(5.4, 12, 0.25), sub=0.0, poles=2, s=0.8, seed=0):
    """单音旋律线：音和音挨着就滑过去，长音晚一点开始揉。notes: (秒, 秒, midi, 力度[, 滑多久])。"""
    f, amp, e = _contour(notes, n, glide, a, r, vib, envd, s)
    y = _saws(f, *unison(f, voices, det, width, ("line", seed)), shape)
    if sub:
        y += sub * np.sin(TAU * np.cumsum(f / 2) / SR)[:, None]
    y = svf(y, cut * (f / 440.0) ** 0.4 + env * e, q, 0, poles)
    return y * amp[:, None]


def _contour(notes, n, glide, a, r, vib, envd, s=0.8):
    notes = sorted(notes)
    p = np.full(n, float(notes[0][2]))
    amp = np.zeros(n)
    e = np.zeros(n)
    for i, x in enumerate(notes):
        t0, du, m, v = x[:4]
        g = x[4] if len(x) > 4 else glide
        i0 = min(n - 1, n_of(t0)) if t0 > 0 else 0
        nxt = notes[i + 1] if i + 1 < len(notes) else None
        prev = notes[i - 1] if i else None
        i1 = min(n, n_of(nxt[0])) if nxt else n
        tied = prev is not None and t0 - (prev[0] + prev[1]) < 0.02
        ln = i1 - i0
        if ln <= 0:
            continue
        t = np.arange(ln) / SR
        frm = p[i0 - 1] if i0 else m
        p[i0:i1] = m + (np.clip(frm - m, -12, 12) * np.exp(-t / max(g * 0.4, 1e-4)) if (tied or len(x) > 4) else 0)
        if vib[1]:
            w = np.clip((t - vib[2]) / 0.3, 0, 1) * (t < du + 0.05)
            p[i0:i1] += vib[1] / 100 * w * np.sin(TAU * vib[0] * t)
        env = adsr(n_of(du), 0.012 if tied else a, 0.35, s, r)[:ln] * v
        env = np.pad(env, (0, ln - len(env)))
        if i0 and tied:
            k = min(ln, n_of(0.012))
            env[:k] = np.maximum(env[:k], amp[i0 - 1] * np.linspace(1, 0, k) ** 0.5)
        amp[i0:i1] = env
        e[i0:i1] = np.exp(-t / envd * 2.2) * v
    k = n_of(0.002)
    return hz(p), uniform_filter1d(amp, k), uniform_filter1d(e, k)


VOWEL = {  # 女声的五个共振峰（Hz, dB, 带宽）
    "a": ((850, 0, 90), (1220, -4, 110), (2810, -16, 150), (3850, -22, 180), (4950, -34, 220)),
    "e": ((500, 0, 80), (2050, -10, 120), (2750, -13, 150), (3750, -20, 180), (4950, -34, 220)),
    "i": ((330, 0, 70), (2550, -14, 120), (3100, -14, 160), (3900, -20, 190), (4950, -34, 220)),
    "o": ((460, 0, 80), (830, -7, 100), (2830, -24, 150), (3800, -28, 180), (4950, -40, 220)),
    "u": ((360, 0, 70), (720, -14, 90), (2700, -28, 150), (3800, -32, 180), (4950, -44, 220)),
}


def vox_line(notes, vowels, n, glide=0.06, vib=(5.6, 22, 0.28), breath=0.05, a=0.02, r=0.09, seed=0, layers=2, det=7):
    """人声：有录音就让真人的嗓子唱（voice.py）；没有，才用声带脉冲过五个共振峰。元音一个音一个音地换，不唱字。"""
    from . import voice
    if voice.ready() and notes:
        return voice.line(sorted(notes), vowels, n, glide, vib, breath, seed, layers)
    f, amp, e = _contour(notes, n, glide, a, r, vib, 0.15, 0.9)
    g = rng("vox", seed)
    kn = np.arange(0, n + 2205, 2205)
    drift = np.interp(np.arange(n), kn, g.standard_normal(len(kn)))
    f = f * 2 ** (drift * 5 / 1200)
    src = _saws(f, *unison(f, layers, det, 0.5, ("vx", seed)), 0)
    src = lp(src, 2600, 1) + breath * g.standard_normal((n, 2)) * 0.5
    ord_ = sorted(notes)
    out = np.zeros((n, 2))
    vs = [vowels[i % len(vowels)] for i in range(len(ord_))]
    knots_t, knots_v = [], []
    for (x, v) in zip(ord_, vs):   # 一个音里可以是两个元音：「ua」就是从 u 滑到 a
        knots_t += [x[0], x[0] + min(0.09, x[1] * 0.4)]
        knots_v += [v[0], v[-1]]
    tt = np.arange(n) / SR
    for k in range(5):
        fc = np.interp(tt, knots_t, [VOWEL[v][k][0] for v in knots_v])
        gd = np.interp(tt, knots_t, [VOWEL[v][k][1] for v in knots_v])
        bw = VOWEL["a"][k][2]
        fc = np.maximum(fc, f * 1.02) if k == 0 else fc   # 高音时第一共振峰跟着基频走，歌手也是这么唱的
        out += _svf(src, fc, float(np.mean(fc) / bw) * 0.55, 1) * db(gd)[:, None]
    return out * amp[:, None]


@lru_cache(maxsize=1024)
def fm(m, dur, vel=0.8, ratio=1.0, idx=1.6, idec=0.6, dec=2.2, r=0.25, tine=0.12, tr=14.0, a=0.002, spread=2.0):
    """两组 FM：身子（1:1）加一声「叮」（14:1）。电钢、钟、拨弦都从这儿来。"""
    env = adsr(n_of(dur), a, dec, 0.0, r)
    n = len(env)
    t = np.arange(n) / SR
    out = np.zeros((n, 2))
    for ch, c in enumerate((-spread, spread)):
        w = TAU * hz(m + c / 100) * t
        out[:, ch] = np.sin(w + idx * vel ** 1.5 * np.exp(-t / idec) * np.sin(w * ratio)) + \
            tine * vel * np.exp(-t / 0.09) * np.sin(w * 1.0 + 0.8 * np.sin(w * tr))
    return (out * env[:, None] * vel).astype(np.float32)


# ------------------------------------------------------------ 音色库 ----

def font(notes, n, bank, prog, ch_n=8, slide_t=0.05, vib=None, gain=1.0, sustain=None):
    """弹一整轨，留着立体声。notes: (秒, 秒, midi, 力度0~1[, 从差几个半音滑进来])。
    有真录音的乐器用 live.py 里的采样库弹，响度对齐到 MuseScore_General（MIT）那一版；没有的就用后者。"""
    from . import live
    y = live.play(notes, n, bank, prog, slide_t, vib) if sustain is None else None
    if y is not None:
        like = loud(_gm(notes, n, bank, prog, ch_n, slide_t, vib))
        return y * db(like - loud(y)) * gain
    return _gm(notes, n, bank, prog, ch_n, slide_t, vib) * gain


def _gm(notes, n, bank, prog, ch_n=8, slide_t=0.05, vib=None):
    import fluidsynth as fsmod
    s = _font()
    fs = s.fs
    off = {m: _tune(bank, prog, m) for m in {int(x[2]) for x in notes}} if (bank, prog) in DETUNED else {}
    fs.system_reset()
    for _ in range(40):                       # 上一轨的余音放干净，别漏进这一轨的开头
        if np.abs(s.frames(4096)).max() < 1e-6:
            break
    drum = bank == 128
    for c in range(16):
        if drum and c != 9 or not drum and c == 9:
            continue
        fs.program_select(c, s.sf, bank, prog)
        fs.cc(c, 7, 110), fs.cc(c, 11, 127)
        fs.cc(c, 101, 0), fs.cc(c, 100, 0), fs.cc(c, 6, 12), fs.cc(c, 38, 0)
        fs.pitch_bend(c, 0)
    chans = [9] if drum else [c for c in range(16) if c != 9][:ch_n]
    ev = []
    for i, x in enumerate(sorted(notes)):
        t0, du, m, v = x[:4]
        c = chans[i % len(chans)]
        sl = x[4] if len(x) > 4 else 0.0
        base = off.get(int(m), 0.0)
        ev.append((n_of(max(t0, 0)) if t0 > 0 else 0, 1, c, int(m), int(np.clip(v * 127, 1, 127)), sl + base))
        ev.append((n_of(max(t0, 0) + du), 0, c, int(m), 0, 0.0))
        if sl or vib:
            for k in range(1, int((du if vib else slide_t * 3) / 0.006)):
                tt = k * 0.006
                b = base + sl * np.exp(-tt / (slide_t * 0.45))
                if vib and tt > vib[2]:
                    b += vib[1] / 100 * min(1, (tt - vib[2]) / 0.3) * np.sin(TAU * vib[0] * (tt - vib[2]))
                ev.append((n_of(t0 + tt), 2, c, 0, 0, b))
    ev.sort(key=lambda e: (e[0], e[1]))
    out = np.zeros((n + 128, 2), np.float32)
    at = 0

    def run(to):
        nonlocal at
        k = (min(to, n) - at) // 64 * 64
        if k > 0:
            l, r = np.zeros(k, "<f4"), np.zeros(k, "<f4")
            s.write(fs.synth, k, l.ctypes.data, 0, 1, r.ctypes.data, 0, 1)
            out[at:at + k, 0], out[at:at + k, 1] = l, r
            at += k
    for t0, kind, c, m, v, b in ev:
        if t0 >= n:
            break
        run(t0)
        if kind == 1:
            fs.pitch_bend(c, int(b / 12 * 8191))
            fs.noteon(c, m, v)
        elif kind == 0:
            fs.noteoff(c, m)
        else:
            fs.pitch_bend(c, int(b / 12 * 8191))
    run(n)
    return out[:n].astype(np.float64)


DETUNED = {(0, 52), (0, 53), (0, 65), (0, 48), (20, 48), (0, 60)}   # 录得偏的几件，先量一下再弹


@lru_cache(maxsize=512)
def _tune(bank, prog, m):
    s = _font()
    s.program(0, bank, prog)
    s.fs.noteon(0, m, 95)
    y = s.frames(n_of(1.2))[n_of(.25):]
    s.fs.noteoff(0, m)
    N = 1 << 19
    mag = np.abs(np.fft.rfft(y * np.hanning(len(y)), N))
    cs = np.arange(-45, 46)
    f = hz(m + cs / 100)
    c = int(cs[np.argmax(sum(mag[np.round(f * k * N / SR).astype(int)] / k ** 0.3 for k in range(1, 5) if hz(m) * k < 9000))])
    return -c / 100 if 5 < abs(c) < 40 else 0.0


_fontsynth = None


def _font():
    global _fontsynth
    if _fontsynth is None:
        _fontsynth = sampler._Synth()
    return _fontsynth


# ------------------------------------------------------------ 鼓 ----

@lru_cache(maxsize=256)
def shot(name, semis=0.0, cutoff=0.0):
    """CC0 单发（sonic-pi-samples）。去掉开头的空白，峰值归一。"""
    x, sr = sf.read(SHOTS / (name + ".flac"), always_2d=True)
    x = st(x[:, 0]) if x.shape[1] == 1 else x
    m = np.abs(x).max(1)
    x = x[max(0, int(np.argmax(m > m.max() * 0.03)) - 20):]
    if semis:
        k = 2 ** (semis / 12)
        t = np.arange(0, len(x) - 1, k)
        x = np.stack([np.interp(t, np.arange(len(x)), x[:, c]) for c in (0, 1)], 1)
    if cutoff:
        x = lp(x, cutoff)
    x = x * np.minimum(1, np.arange(len(x))[::-1] / 200)[:, None]
    return x / np.abs(x).max()


@lru_cache(maxsize=64)
def kick(f0=48.0, f1=190.0, drop=0.035, dec=0.28, click=0.25, drive=1.6):
    n = n_of(dec * 2.2)
    t = np.arange(n) / SR
    f = f0 + (f1 - f0) * np.exp(-t / drop) + 900 * np.exp(-t / 0.0025)
    y = np.sin(TAU * np.cumsum(f) / SR) * np.exp(-(t / dec) ** 1.3 * 2.2)
    c = hp(rng("click").standard_normal(n), 2500) * np.exp(-t / 0.0025) * click
    y = np.tanh((y + c) * drive) / np.tanh(drive)
    return st(y * np.minimum(1, np.arange(n) / 20) * np.linspace(1, 0, n) ** 0.2)


@lru_cache(maxsize=64)
def clap(dec=0.16, tone=1500, seed=0):
    n = n_of(0.5)
    t = np.arange(n) / SR
    g = rng("clap", seed)
    x = g.standard_normal((n, 2))
    x = svf(x, np.full(n, tone), 1.1, 1) + 0.35 * hp(x, 4000)
    env = np.zeros(n)
    for k, o in enumerate((0.0, 0.011, 0.021)):
        env += (t >= o) * np.exp(-(t - o) / 0.0045)
    env += (t >= 0.030) * np.exp(-(t - 0.030) / dec * 2.5) * 0.8
    y = np.tanh(x * env[:, None] * 0.8)
    return y / np.abs(y).max()


@lru_cache(maxsize=64)
def hat(dec=0.035, bright=8500, seed=0):
    """六个方波环调成的金属声加噪声：808/909 踩镲的老办法。"""
    n = n_of(min(0.8, dec * 7))
    t = np.arange(n) / SR
    g = rng("hat", seed)
    y = sum(np.sign(np.sin(TAU * f * 1.9 * t + g.random() * 6)) for f in (205.3, 304.4, 369.6, 522.7, 540.0, 800.0)) / 6
    x = np.stack([y * 0.7 + g.standard_normal(n) * 0.6 for _ in (0, 1)], 1)
    x = hp(hp(x, bright, 2), bright * 0.8, 2) * (np.exp(-t / dec) * np.minimum(1, t / 0.0006))[:, None]
    return x / np.abs(x).max()


@lru_cache(maxsize=16)
def shaker(dec=0.05, seed=0):
    n = n_of(0.16)
    t = np.arange(n) / SR
    x = hp(lp(rng("shk", seed).standard_normal((n, 2)), 11000), 5200) * (np.minimum(1, t / 0.018) ** 1.5 * np.exp(-np.maximum(0, t - 0.018) / dec))[:, None]
    return x / np.abs(x).max()


@lru_cache(maxsize=16)
def snare(tone=196, dec=0.13, seed=0):
    """叠的军鼓：鼓身两个分音 + 噪声 + CC0 军鼓的起音。"""
    n = n_of(0.45)
    t = np.arange(n) / SR
    body = (np.sin(TAU * np.cumsum(tone * (1 + 0.5 * np.exp(-t / 0.012))) / SR) + 0.5 * np.sin(TAU * tone * 1.62 * t)) * np.exp(-t / 0.055)
    nz = hp(rng("sn", seed).standard_normal((n, 2)), 1800) * np.exp(-t / dec)[:, None] * 0.55
    y = np.tanh((st(body) * 0.9 + nz) * 1.4)
    s = shot("sn_dolf")
    k = min(n, len(s))
    y[:k] += s[:k] * 0.8
    return y / np.abs(y).max()


def riser(sec, f0=400, f1=9000, seed=0, tone=None):
    n = n_of(sec)
    u = np.arange(n) / n
    x = svf(rng("rise", seed).standard_normal((n, 2)), f0 * (f1 / f0) ** u, 2.2, 1) * (u ** 2.2)[:, None]
    if tone:
        f = hz(tone + 12 * u ** 1.5)
        x += _saws(f, *unison(f, 5, 25, 1, "rz"), 0) * 0.25 * (u ** 2.0)[:, None]
    k = n_of(0.01)
    x[-k:] *= np.linspace(1, 0, k)[:, None]
    return x / np.abs(x).max()


def rev(x, sec):
    """倒放：先混响拖长，再翻过来，吸着一口气进下一拍。"""
    x = np.pad(st(x), ((0, n_of(sec)), (0, 0)))[:n_of(sec)]
    y = (x + verb(x, 1.8, 1.0, only=True)[:len(x)] * 2.0)[::-1].copy()
    y *= (np.linspace(0, 1, len(y)) ** 1.5)[:, None]
    y[-300:] *= np.linspace(1, 0, 300)[:, None]
    return y / np.abs(y).max()


# ------------------------------------------------------------ 效果 ----

@lru_cache(maxsize=16)
def _ir(rt, bright, pre, lowcut, seed):
    """板式混响的脉冲响应：密的噪声，高频先没，左右不相关，前 60 毫秒渐渐密起来。"""
    n = n_of(rt * 1.15)
    t = np.arange(n) / SR
    g = rng("ir", seed)
    out = np.zeros((n, 2))
    edges = [lowcut, 400, 1200, 3000, 6000, 12000]
    rts = [0.8, 1.0, 1.0, 0.8, 0.55]
    for lo, hi, k in zip(edges[:-1], edges[1:], rts):
        x = hp(lp(g.standard_normal((n, 2)), min(hi, bright * 1.3)), lo)
        out += x * np.exp(-6.9 * t / (rt * k))[:, None] * (0.55 if hi > bright else 1.0)
    out *= (1 - 0.75 * np.exp(-t / 0.012))[:, None]
    out = np.pad(out, ((n_of(pre), 0), (0, 0)))
    return out / np.sqrt((out ** 2).sum() / 2)


def verb(x, rt=1.6, wet=0.2, bright=7000, pre=0.02, lowcut=250, seed=3, only=False):
    x = st(x)
    ir = _ir(rt, bright, pre, lowcut, seed)
    w = np.stack([fftconvolve(x[:, c] * 0.8 + x[:, 1 - c] * 0.2, ir[:, c])[:len(x)] for c in (0, 1)], 1)
    return w if only else x + w * wet


def pingpong(x, sec, fb=0.4, wet=0.25, bright=4500, low=350, n=6):
    x = st(x)
    d = n_of(sec)
    out = np.zeros_like(x)
    src = hp(lp(x.mean(1), bright), low)
    for k in range(1, n + 1):
        if d * k >= len(x):
            break
        side = (k + 1) % 2
        out[d * k:, side] += src[:len(x) - d * k] * fb ** (k - 1)
        out[d * k:, 1 - side] += src[:len(x) - d * k] * fb ** (k - 1) * 0.25
        src = lp(src, bright)
    return x + out * wet


def chorus(x, depth=0.0022, rate=0.7, mix=0.5, base=0.011):
    x = st(x)
    n = len(x)
    t = np.arange(n)
    out = np.empty_like(x)
    for c in (0, 1):
        dl = (base + depth * np.sin(TAU * rate * t / SR + c * np.pi / 2)) * SR
        out[:, c] = np.interp(t - dl, t, x[:, c], left=0)
    return x * (1 - mix * 0.5) + out * mix


def sat(x, drive=1.0, bias=0.0):
    """过载，先升到四倍采样率再压，不出混叠。"""
    n = len(x)
    y = resample_poly(x, 4, 1, axis=0)
    y = np.tanh(y * drive + bias) - np.tanh(bias)
    return resample_poly(y, 1, 4, axis=0)[:n] / np.tanh(drive) * min(1.0, drive) ** 0


def width(x, k):
    m, s = x.mean(1, keepdims=True), (x[:, :1] - x[:, 1:]) / 2
    return np.concatenate([m + s * k, m - s * k], 1)


def mono_low(x, fc=140):
    m, s = x.mean(1), (x[:, 0] - x[:, 1]) / 2
    s = hp(s, fc)
    return np.stack([m + s, m - s], 1)


@nb.njit(cache=True, fastmath=True)
def _comp(det, thr, ratio, at, rl, knee):
    g = np.empty(len(det))
    e = 0.0
    for i in range(len(det)):
        d = 20 * np.log10(det[i] + 1e-9) - thr
        if d <= -knee / 2:
            t = 0.0
        elif d < knee / 2:
            t = (1 / ratio - 1) * (d + knee / 2) ** 2 / (2 * knee)
        else:
            t = (1 / ratio - 1) * d
        k = at if t < e else rl
        e = t + (e - t) * k
        g[i] = 10 ** (e / 20)
    return g


def phone(b, under=16.0):
    """手机喇叭放不出两三百赫兹以下，低音整条没了。拿贝斯自己压平、偏着削一刀，生出几百赫兹的泛音并在底下：
    喇叭小的时候耳朵照着泛音把低音补出来，喇叭大的时候几乎听不出多了东西（docs/AUDIO_STUDY.md 第十轮）。"""
    b = st(b)
    m = b.mean(1)
    if np.abs(m).max() < 1e-6:
        return b
    m = m / np.sqrt((m ** 2).mean())
    m = comp(st(m * .1), -24, 4, .005, .08).mean(1)
    g = np.tanh(1.6 * m / np.sqrt((m ** 2).mean()) + .6)
    g = st(lp(hp(g - g.mean(), 280), 1100))
    return b + g * db(loud(b) - under - loud(g))


def comp(x, thr=-18, ratio=3, attack=0.01, release=0.12, knee=6, makeup=0.0):
    """左右一起压的压缩器。"""
    x = st(x)
    det = np.sqrt(np.maximum(0, uniform_filter1d((x ** 2).max(1), 64)))
    g = _comp(det, thr, ratio, np.exp(-1 / (attack * SR)), np.exp(-1 / (release * SR)), knee)
    return x * g[:, None] * db(makeup)


def limit(x, ceil=-1.0, look=0.004, rel=0.09):
    """前视限幅，按四倍过采样的真峰值。"""
    up = np.abs(resample_poly(x, 4, 1, axis=0)).max(1)
    pk = up[:len(up) // 4 * 4].reshape(-1, 4).max(1)[:len(x)]
    pk = np.pad(pk, (0, len(x) - len(pk)))
    need = np.minimum(1.0, db(ceil) / np.maximum(pk, 1e-9))
    k = n_of(look)
    g = minimum_filter1d(need, 2 * k + 1)
    g = _rel(g, np.exp(-1 / (rel * SR)))
    g = uniform_filter1d(g, k)
    return x * g[:, None]


@nb.njit(cache=True)
def _rel(g, c):
    out = np.empty_like(g)
    e = 1.0
    for i in range(len(g)):
        e = g[i] if g[i] < e else g[i] + (e - g[i]) * c
        out[i] = e
    return out


def loud(x):
    """综合响度（LUFS，BS.1770 带门限）。"""
    k = _k_weight(st(x))
    w, h = n_of(0.4), n_of(0.1)
    c = np.cumsum(np.pad((k ** 2).sum(1), (1, 0)))
    if len(c) <= w:
        return -0.691 + 10 * np.log10(c[-1] / len(x) + 1e-12)
    p = (c[w::h] - c[:-w:h][:len(c[w::h])]) / w
    p = p[p > 10 ** ((-70 + 0.691) / 10)]
    if not len(p):
        return -120.0
    p = p[p > p.mean() * 0.1]
    return -0.691 + 10 * np.log10(p.mean())


# ------------------------------------------------------------ 一首歌 ----

class Song:
    STEMS = ("drums", "base", "qing", "mei", "he", "night")

    def __init__(self, bpm, bars, swing=0.0, tail=0.0, human=0.004, name="", beats=4):
        self.bpm, self.bars, self.swing, self.human, self.name, self.beats = bpm, bars, swing, human, name, beats
        self.n = n_of(bars * beats * 60 / bpm + tail)
        self.stems = {k: np.zeros((self.n, 2)) for k in self.STEMS}
        self.tracks = {}
        self.parts = {}                                      # 一件一件的，听音模型「抽掉谁更好」用
        self.kicks = []

    def t(self, beat):
        """拍 → 秒。swing 把十六分的后半个往后推（0 平，0.33 三连音）。"""
        b16 = beat * 4
        i = np.floor(b16 + 1e-6)
        fr = b16 - i
        if int(i) % 2 == 1:
            b16 = i + fr * (1 - self.swing) + self.swing
        else:
            b16 = i + fr * (1 + self.swing)
        return b16 / 4 * 60 / self.bpm

    def notes(self, seq, key="", oct=0, leg=1.0, vel=1.0, human=None, late=0.0):
        """(拍, 拍数, midi, 力度, …) → (秒, 秒, …)，加一点点人手的不齐。"""
        h = self.human if human is None else human
        g = rng(self.name, key)
        out = []
        for x in seq:
            t0 = self.t(x[0]) + g.normal() * h + late
            t1 = self.t(x[0] + x[1] * leg)
            v = x[3] if len(x) > 3 else 0.8
            out.append((max(0.0, t0), max(0.03, t1 - self.t(x[0])), x[2] + 12 * oct, float(np.clip(v * vel * (1 + g.normal() * h * 12), 0.05, 1)), *x[4:]))
        return out

    def buf(self):
        return np.zeros((self.n, 2))

    def add(self, buf, sec, x, g=1.0, p=None):
        i = int(round(sec * SR))
        x = st(x) if p is None else pan(x, p)
        if i < 0:
            x, i = x[-i:], 0
        k = min(len(x), self.n - i)
        if k > 0:
            buf[i:i + k] += x[:k] * g

    def hits(self, seq, make, key="", human=None, p=None, late=0.0):
        """(拍, 力度) 打一轨鼓。make 可以是一个声音，也可以是（力度, 第几下）→ 声音。"""
        h = self.human * 0.5 if human is None else human
        g = rng(self.name, "hit", key)
        b = self.buf()
        for i, (bt, v) in enumerate(seq):
            x = make(v, i) if callable(make) else make
            self.add(b, max(0, self.t(bt) + g.normal() * h + late), x, v * (1 + g.normal() * 0.05), p)
        return b

    def play(self, seq, make, key="", **kw):
        """一轨用函数弹的乐器：make(midi, 秒, 力度) → 声音。"""
        b = self.buf()
        for x in self.notes(seq, key, **kw):
            self.add(b, x[0], make(x[2], round(x[1], 3), round(x[3], 2)))
        return b

    def duck(self, x, depth=0.6, rel=0.22, beats=None, hold=0.02):
        """跟着底鼓往下让：底鼓一响压到 1-depth，按曲线松开。"""
        e = np.ones(self.n)
        for bt in (self.kicks if beats is None else beats):
            i = int(self.t(bt) * SR)
            k = min(self.n - i, n_of(rel * 2.2))
            if k <= 0:
                continue
            t = np.arange(k) / SR
            u = np.clip((t - hold) / rel, 0, 1)
            e[i:i + k] = np.minimum(e[i:i + k], 1 - depth * (1 - u ** 1.6 * (2.6 - 1.6 * u)))
        e = uniform_filter1d(e, n_of(0.003))
        return x * e[:, None]

    def put(self, stem, name, x, lu, sect=None):
        """放进分轨，响着的时候是 lu LUFS。"""
        x = np.nan_to_num(st(x)[:self.n])
        l = loud(x)
        g = db(lu - l) if l > -100 else 0.0
        y = x * g
        self.stems[stem] += y
        self.tracks[name] = (stem, lu, float(np.abs(y).max()))
        self.parts[name] = y.astype(np.float32)
        return y

    def auto(self, x, pts):
        """音量自动化：[(拍, dB), …] 直线连。"""
        t = [self.t(b) * SR for b, _ in pts]
        return x * db(np.interp(np.arange(self.n), t, [d for _, d in pts]))[:, None]

    def arc(self, pts, stems=("drums", "base", "he"), lead=0.4):
        """整首的起伏：[(小节, dB), …] 台阶式，主旋律只跟着动一部分。"""
        e = np.zeros(self.n)
        for b, d in pts:
            e[int(self.t(b * self.beats) * SR):] = d
        e = uniform_filter1d(e, n_of(0.02))
        for k in self.STEMS:
            if k in stems:
                self.stems[k] *= db(e)[:, None]
            elif k in ("qing", "mei"):
                self.stems[k] *= db(e * lead)[:, None]

    def warm(self, low=2.5, mid=-3.0, body=1.0, air=0.0):
        """整首往下沉一点：弦、拨片、镲都挤在两三千赫兹，不收这一刀就吵；两百赫兹上下垫厚，听着才像在一间屋子里。
        每条分轨同样处理，加起来还是那首歌。dB：low 150 Hz 以下，body 320，mid 2600，air 7500 以上。"""
        for k, x in self.stems.items():
            x = peak(peak(shelf(x, 150, low, high=False), 2600, .55, mid), 320, .8, body)
            self.stems[k] = shelf(x, 7500, air) if air else x

    def bloom(self, spans, side=4.5, air=3.5, dair=3.5):
        """副歌掀开：伴奏和「合」的两边（250 Hz 以上）推开，伴奏和鼓的高频各亮一档。spans: [(起小节, 止小节), …]"""
        e = np.zeros(self.n)
        for a, b in spans:
            e[int(self.t(a * self.beats) * SR):int(self.t(b * self.beats) * SR)] = 1
        e = uniform_filter1d(e, n_of(0.015))[:, None]
        for k in ("base", "he", "drums"):
            x = self.stems[k]
            y = shelf(x, 6500, air if k != "drums" else dair)
            if k != "drums":
                sd = hp((y[:, 0] - y[:, 1]) / 2, 250) * (db(side) - 1)
                y = y + np.stack([sd, -sd], 1)
            self.stems[k] = x + (y - x) * e

    def sweep(self, x, pts, q=0.8, mode=0):
        """滤波自动化：[(拍, Hz), …] 按音高连。"""
        t = [self.t(b) * SR for b, _ in pts]
        return svf(x, np.exp(np.interp(np.arange(self.n), t, [np.log(f) for _, f in pts])), q, mode)


def master(x, target=-12.0, tilt=0.0, glue=True, ceil=-1.0):
    """整首过一遍：切掉次声、低频归中、胶水压缩、轻轻过载、限幅到位。"""
    x = hp(x, 26)
    x = mono_low(x, 130)
    x = shelf(x, 11500, -4.5)                      # 最上头收一点：一放几个小时，别扎
    if tilt:
        x = shelf(shelf(x, 200, -tilt / 2, high=False), 3500, tilt / 2)
    x = x * db(-16 - loud(x))
    if glue:
        x = comp(x, thr=-17, ratio=1.8, attack=0.03, release=0.18, knee=8)
    x = sat(x * 1.0, 1.15)
    for _ in range(4):
        y = limit(x, ceil)
        d = target - loud(y)
        if abs(d) < 0.15:
            break
        x = x * db(d)
    return limit(x, ceil)


SIDE_BANDS = (200, 1000, 4000)
FOLD = 1.3                                         # 手机两个喇叭挨得近，左右各半在空气里加起来。参考曲折成单声道以后一般只轻 0.5 dB，九成在 2 dB 以内


def fold_loss(x):
    """左右合成一路，200~1k、1k~4k、4k 以上各轻几 dB。"""
    m, d = x.mean(1), (x[:, 0] - x[:, 1]) / 2
    F = np.fft.rfftfreq(len(m), 1 / SR)
    M, S = np.abs(np.fft.rfft(m)) ** 2, np.abs(np.fft.rfft(d)) ** 2
    e = SIDE_BANDS + (12000,)
    return [10 * np.log10(1 + S[(F >= a) & (F < b)].sum() / max(M[(F >= a) & (F < b)].sum(), 1e-12)) for a, b in zip(e, e[1:])]


def fold(stems, want=FOLD):
    """推得太宽的那几段收回来，折成单声道最多轻 want dB。照整首合起来算，每条分轨同样处理，加起来还是那首歌。"""
    core = sum(v for k, v in stems.items() if k != "night")
    top = 10 ** (want / 10) - 1
    g = [min(1.0, np.sqrt(top / max(10 ** (q / 10) - 1, 1e-9))) for q in fold_loss(core)]
    if min(g) > .97:
        return stems
    out = {}
    for k, x in stems.items():
        d = (x[:, 0] - x[:, 1]) / 2
        D = np.fft.rfft(d)
        F = np.maximum(np.fft.rfftfreq(len(d), 1 / SR), 1)
        mid = [np.log(np.sqrt(a * b)) for a, b in zip(SIDE_BANDS, SIDE_BANDS[1:] + (12000,))]
        d2 = np.fft.irfft(D * np.interp(np.log(F), mid, g), len(d))          # 三段之间按频率平着过渡，不留台阶，也不挪相位
        m = x.mean(1)
        out[k] = np.stack([m + d2, m - d2], 1)
    return out


def fit(x, like):
    """截或补到和 like 一样长（叠鼓用）。"""
    y = np.zeros_like(like)
    k = min(len(x), len(like))
    y[:k] = x[:k]
    return y


def deliver(s, stems, target=-18.0, ceil=-2.2):
    """交货：每条分轨走同一条增益曲线，加起来还是那首歌。响度到位，超线的尖峰一起让一下。"""
    out = {k: mono_low(shelf(hp(v, 26), 11500, -4.5), 130) for k, v in stems.items()}
    core = sum(v for k, v in out.items() if k != "night")
    g = db(target - loud(core))
    out = {k: v * g for k, v in out.items()}
    for _ in range(3):
        core = sum(v for k, v in out.items() if k != "night")
        y = limit(np.pad(core, ((0, 0), (0, 0))), ceil)
        with np.errstate(divide="ignore", invalid="ignore"):
            c = np.where(np.abs(core).max(1) > 1e-6, np.abs(y).max(1) / np.maximum(np.abs(core).max(1), 1e-9), 1.0)
        out = {k: v * np.minimum(c, 1.0)[:, None] for k, v in out.items()}
        d = db(target - loud(sum(v for k, v in out.items() if k != "night")))
        if abs(d - 1) < .01:
            break
        out = {k: v * d for k, v in out.items()}
    return out
