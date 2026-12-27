"""真人的嗓子唱我们的谱子：同一个女声在同一支话筒前录的「啊」「呜」「啦」和一个男声的「喽」（freesound，maurolupo，CC0），
用 WORLD 声码器拆成音高、口型、气声三样，口型和气声照录音走，音高换成谱子上的，再合回去。

比共振峰滤波器像人：口型每一毫秒都在动，气声是真的。只唱元音，不唱字。要 pip install pyworld；没装就退回 engine.vox_line 的老办法。
"""
from __future__ import annotations

from functools import lru_cache

import numpy as np

from tongsui_audio import field

from .engine import SR, db, n_of, resample_poly, rng, uniform_filter1d

try:
    import pyworld as pw
except ImportError:
    pw = None

HOP = .005
RATE = 48000 // 2                                                      # 一半的采样率拆，够到 12 kHz，快一倍
CLIP = {"a": "voice_a", "u": "voice_u", "la": "voice_la", "lo": "voice_lo"}


def ready():
    import os
    return pw is not None and os.environ.get("TONGSUI_FIELD") != "0"


@lru_cache(maxsize=8)
def _take(v):
    """一条录音 → 每 5 毫秒一格的口型（对数）和气声，响度抹平。"""
    x = resample_poly(field.clip(CLIP[v]), RATE, SR).astype(np.float64).copy(order="C")
    f, t = pw.harvest(x, RATE, f0_floor=90, f0_ceil=700, frame_period=HOP * 1000)
    sp = np.log(pw.cheaptrick(x, f, t, RATE) + 1e-16)
    ap = pw.d4c(x, f, t, RATE)
    ok = f > 0
    sp, ap = sp[ok], ap[ok]
    k = slice(2, int(4000 / (RATE / 2) * sp.shape[1]))
    sp = sp - uniform_filter1d(sp[:, k].mean(1), 21)[:, None]
    return sp.astype(np.float32), ap.astype(np.float32)


def _shape(v, i, man):
    """第 i 格的口型和气声。「哦」是「啊」和「呜」当中，别的元音就近。"""
    def at(name):
        sp, ap = _take(name)
        m = len(sp)
        j = i % (2 * m - 2)                                            # 来回走，不跳
        j = np.where(j < m, j, 2 * m - 2 - j)
        return sp[j], ap[j]
    if man:
        return at("lo")
    if v in ("u", "i"):
        return at("u")
    if v == "o":
        (a, b), (c, d) = at("a"), at("u")
        return .45 * a + .55 * c, .45 * b + .55 * d
    return at("la" if v == "l" else "a")


def sing(notes, n, vowels=("a",), seed=0, man=False, scoop=1.0, vib=(5.5, 26, .32), breath=1.0, dip=7.0, glide=.055):
    """notes: (秒, 秒, midi, 力度[, 从差几个半音滑进来])，一个音一个元音轮着唱。返回单声道。"""
    N = sorted(notes)
    g = rng("voice", seed)
    K = int(n / SR / HOP) + 2
    T = np.arange(K) * HOP
    f = np.zeros(K)
    amp = np.zeros(K)
    which = np.zeros(K, int)
    prev = None
    for i, x in enumerate(N):
        t0, d, m, v = x[:4]
        nxt = N[i + 1][0] if i + 1 < len(N) else 1e9
        tied = prev is not None and t0 - (prev[0] + prev[1]) < .06
        a, b = int(t0 / HOP), min(K, int(min(nxt, t0 + d + .25) / HOP))
        if b - a < 2:
            continue
        t = T[a:b] - T[a]
        frm = prev[2] - m if tied else -(x[4] if len(x) > 4 and x[4] > 0 else scoop) * (.6 + .5 * g.random())
        p = m + np.clip(frm, -9, 9) * np.exp(-(t / (glide * (1.0 if tied else 1.4))) ** 1.5)
        p += vib[1] / 100 * np.clip((t - vib[2]) / .35, 0, 1) * np.sin(TAU * vib[0] * (1 + .04 * g.normal()) * t + g.random())
        f[a:b] = p
        e = np.minimum(1, t / (.03 if tied else .07)) ** .7 * (1 - .22 * np.clip(t / max(d, .3), 0, 1))
        if tied:                                                       # 换字：舌头碰一下，轻下去再起来
            e = np.maximum(e, 0) * 1.0 - (1 - db(-dip)) * np.exp(-((t - .02) / .022) ** 2)
        rel = np.clip((t - d) / .16, 0, 1)
        e = e * np.cos(rel * np.pi / 2) ** 1.5
        amp[a:b] = np.clip(e, 0, 1) * v ** .8
        which[a:b] = i
        if nxt < t0 + d + .06 and i + 1 < len(N):
            pass
        prev = x
    on = f > 0
    if not on.any():
        return np.zeros(n)
    f = np.interp(np.arange(K), np.flatnonzero(on), f[on])
    drift = np.interp(T, np.arange(0, T[-1] + 1, .25), g.standard_normal(int(T[-1] / .25) + 6)[:len(np.arange(0, T[-1] + 1, .25))])
    f = 440 * 2 ** ((f + .06 * uniform_filter1d(drift, 41) + .012 * g.standard_normal(K) - 69) / 12)
    # 口型：一个音一个元音，交界处化开 50 毫秒
    walk = np.arange(K) + int(g.integers(0, 400))
    names = [vowels[i % len(vowels)] for i in range(len(N))]
    F = _take("a")[0].shape[1]
    sp, ap = np.zeros((K, F), np.float32), np.zeros((K, F), np.float32)
    for v in {c for nm in names for c in nm}:
        w = np.zeros(K)
        for i, nm in enumerate(names):                                 # 「ua」从呜滑到啊
            at = np.flatnonzero(which == i)
            if len(at):
                u = np.clip((at - at[0]) / 16, 0, 1) if len(nm) > 1 else np.ones(len(at))
                w[at] = (u if nm[-1] == v else 0) + ((1 - u) if len(nm) > 1 and nm[0] == v else 0)
        w = uniform_filter1d(w, 11)
        k = np.flatnonzero(w > 1e-3)
        if len(k):
            a, b = _shape(v, walk[k], man)
            sp[k] += a * w[k, None]
            ap[k] += b * w[k, None]
    ap = np.clip(ap * breath, 1e-3, .999)
    sp = sp + 2 * np.log(np.maximum(uniform_filter1d(amp, 3), 1e-4))[:, None]
    y = pw.synthesize(f.copy(order="C"), np.exp(sp.astype(np.float64)).copy(order="C"), ap.astype(np.float64).copy(order="C"), RATE, HOP * 1000)
    y = resample_poly(y, SR, RATE)
    y = np.pad(y, (0, max(0, n - len(y))))[:n]
    return y / (np.abs(y).max() + 1e-9)


TAU = 2 * np.pi


def line(notes, vowels, n, glide, vib, breath, seed, layers):
    """顶替 engine.vox_line：同样的参数，layers 几层就是几遍，左右错开。"""
    k = 1 if layers <= 1 else 2 if layers <= 3 else 3
    out = np.zeros((n, 2))
    g = rng("vl", seed)
    for i in range(k):
        N = [(max(0, a + (g.normal() * .008 if i else 0)), d, m, v, *r) for a, d, m, v, *r in notes]
        y = sing(N, n, tuple(vowels), (seed, i), vib=vib if vib[1] else (5.5, 0, 1), breath=1 + breath, glide=max(.03, glide))
        p = 0 if k == 1 else (-.55, .55, 0)[i]
        out += y[:, None] * np.array([1 - max(0, p), 1 + min(0, p)]) * (1 if i != 2 else .8)
    return out
