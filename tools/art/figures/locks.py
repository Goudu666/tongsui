"""主角的头发：一绺一绺用三次贝塞尔曲线勾。单位是头半径。

做法是「大形、中束、碎发」三层：先几片宽的定外轮廓和分缝（宽 0.3 上下），再压中等的发束分出前后（0.15 上下），
最后几绺细的打破边缘（0.03 上下）。每绺从发根到发梢先放后收，收得尖，梢头带一点扭。
tone 越小越靠里、越暗，越大越靠外、越亮；影子只有一块，层次靠 tone 分。
曲线沿用旧发型（hairdressing.gd）调好的那一套，搬到这里直接烘进模型。"""
import numpy as np

from head import at, ring_to
from sdf import V, unit

R = V(.905, 1.03, .985)
DROP = V(0, 0, -.03)


def bez(a, b, c, d, t):
    t = np.asarray(t)[:, None]
    return a * (1 - t) ** 3 + b * 3 * t * (1 - t) ** 2 + c * 3 * t * t * (1 - t) + d * t ** 3


def ss(a, b, x):
    t = np.clip((np.asarray(x, float) - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def sph(th, phi):
    """th 从头顶往下多少弧度，phi 从正前往两边转多少弧度。"""
    return V(np.sin(th) * np.sin(phi), np.cos(th), np.sin(th) * np.cos(phi))


def taper(t):
    return (.42 + .58 * ss(0, .34, t)) * np.maximum(0, 1 - t ** 2.6) ** 1.2


SLIM = ([1, .22, -1, -.16], [0, .32, 0, -.18])
WIDE = ([1, .68, .14, -.53, -1, -.56, .45], [0, .16, .23, .18, 0, -.13, -.10])


def roll(v, ax, a):
    return v * np.cos(a) + np.cross(ax, v) * np.sin(a) + ax * np.dot(ax, v) * (1 - np.cos(a))


def tangents(p):
    return unit(np.vstack([p[1:2] - p[:1], p[2:] - p[:-2], p[-1:] - p[-2:-1]]))


class Cut:
    """往一份 Hair 里加发束。grown：中老年的短发；crop：往上收多少；lod 小于 1 给街坊用：碎发不要，节数减半。"""

    def __init__(s, hair, grown=False, crop=0.0, r=None, lod=1.0):
        s.hair, s.grown, s.crop, s.lod = hair, grown, crop, lod
        s.laid = 0
        s.r = R if r is None else r

    def tube(s, pts, side, out, w, th, tone, sec, center):
        """沿 pts 放样。sec 是截面 (横, 厚) 两列；center 是算法线用的「大体积」方向。"""
        us, vs = sec
        n, M = len(pts), len(us)
        w, th = np.broadcast_to(w, n), np.broadcast_to(th, n)
        v = np.stack([pts + side * (u * w)[:, None] + out * (q * th)[:, None] for u, q in zip(us, vs)], 1)
        i = np.arange(n - 1)[:, None] * M + np.arange(M)[None]
        j = np.arange(n - 1)[:, None] * M + (np.arange(M)[None] + 1) % M
        q = np.stack([i, j, j + M, i + M], -1).reshape(-1, 4)
        f = np.vstack([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
        own = np.stack([side * u * .8 + out * (q * 4 + (.25 if q >= 0 else -.25)) for u, q in zip(us, vs)], 1)
        vv, own = v.reshape(-1, 3), unit(own.reshape(-1, 3))
        fn = np.cross(vv[f[:, 1]] - vv[f[:, 0]], vv[f[:, 2]] - vv[f[:, 0]])
        if np.sum(fn * own[f[:, 0]]) < 0:
            f = f[:, ::-1]
        dome = unit(np.repeat(center, M, 0))
        nn = unit(own * .42 + dome * .58)
        t = np.linspace(0, 1, n)
        s.hair._push(vv.astype(np.float32), nn.astype(np.float32), f, np.stack([np.tile(us, n), np.repeat(t, M)], 1).astype(np.float32),
                     np.stack([np.full(len(vv), min(max(tone, 0), .99)), np.zeros(len(vv))], 1).astype(np.float32))

    def brush(s, a, b, c, d, width, tone, cast=False, twist=0.0):
        """一绺：a 发根，d 发梢，b c 控制弧度。贴头皮的地方自动让开头骨。"""
        if s.lod < 1 and width < .10:
            return
        n = int((18 if width >= .085 else 13) * s.lod)
        t = np.linspace(0, 1, n + 1)
        p = bez(a, b, c, d, t)
        crop = s.crop if s.grown and d[2] > .55 and d[1] > -.03 else 0.0
        if crop > 0:
            p[:, 1] += crop * (ss(.12, 1, t) - t ** 3)
            p[:, 2] -= crop * t * (.11 + .36 * np.maximum(p[:, 1], 0))
        L = np.linalg.norm(p, axis=1)
        clear = .94 + (.127 + tone * .057) * ss(0, .24, t)
        clear *= 1 - ss(.38, .82, -p[:, 1]) * .48
        p = np.where((L < clear)[:, None], p / L[:, None] * clear[:, None], p)
        # 颅顶有个限高，几束的弧度冲得再高也收回来，头顶才是一个整块，不鼓包
        L = np.linalg.norm(p, axis=1)
        top = 1.155 + tone * .05 + .5 * (1 - ss(.35, .75, p[:, 1] / np.maximum(L, 1e-6)))
        p = p * np.where(L > top, (top + (L - top) * .18) / L, 1)[:, None]
        # 一束压着一束：每束差一丁点高低，叠在一起才不会互相闪
        s.laid += 1
        p = p * (1 + .0042 * (s.laid % 6) * ss(.05, .3, t))[:, None]
        dome = unit(p * V(1, .86, 1))
        q = p * s.r + DROP
        tg = tangents(q)
        side = np.zeros_like(q)
        prev = None
        for i in range(n + 1):
            k = unit(np.cross(tg[i], dome[i]))
            if prev is not None:
                kept = unit(prev - tg[i] * np.dot(tg[i], prev))
                if np.dot(k, kept) < 0:
                    k = -k
                k = unit(kept * .73 + k * .27)
            prev = k
            side[i] = roll(k, tg[i], twist * t[i] ** 2)
        out = unit(np.cross(side, tg))
        w = width * s.r[0] * taper(t)
        s.tube(q, side, out, w, w, tone, SLIM if width < .08 or s.lod < 1 else WIDE, dome)

    def lock(s, pts, outs, w0, t0, tone, wide=.3, seg=8, root=.72):
        """给定中心线和朝外方向的一束（长发、辫子）。wide：最宽的地方在几成。"""
        pts, outs = np.asarray(pts, np.float32), np.asarray(outs, np.float32)
        if s.lod < 1:
            k = np.unique(np.linspace(0, len(pts) - 1, max(6, int(len(pts) * s.lod))).astype(int))
            pts, outs, seg = pts[k], outs[k], 5
        t = np.linspace(0, 1, len(pts))
        tg = tangents(pts)
        o = unit(outs - tg * np.sum(outs * tg, 1)[:, None])
        side = unit(np.cross(tg, o))
        f = np.where(t < wide, root + (1 - root) * np.sqrt(t / wide), np.maximum(0, 1 - (t - wide) / (1 - wide)) ** .85)
        a = np.arange(seg) / seg * 2 * np.pi
        sa = np.sin(a)
        s.tube(pts, side, o, w0 * f, t0 * f, tone, (np.cos(a), np.where(sa > 0, sa, sa * .45)), outs)

    def comb(s, root, bow, end, length, width, loft, start=.09, lift=0.0, tone=None):
        t = np.linspace(0, 1, 18 if width > .15 else 13)
        phi = (root * (1 - t) + bow * t) * (1 - t) + (bow * (1 - t) + end * t) * t
        k = 1.02 + .044 * t + loft * np.sin(np.pi * t) + lift * t ** 3 - .045 * (1 - ss(0, .16, t))
        u = np.array([sph(start + (length - start) * q, f) for q, f in zip(t, phi)])
        s.lock(u * s.r * k[:, None] + DROP, u, width * s.r[0], width * s.r[0] * .23, tone if tone is not None else .35 + .3 * s.hair.r.random(), .54, 6 if width < .1 else 8)


def boy(h, kind="boy"):
    """小满：左偏分。前额里层压低，两束从眉心往右扫，额角和鬓边留出三处不等宽的小缺口。"""
    teen = kind == "boy_long"
    lift = h.crop - (0.046 if teen else 0.0)
    root = V(-0.30 if not teen else -0.12, 0.78, 0.36)
    temple = V(-0.51, 0.65, 0.32)
    top = V(-0.15, 0.91, 0.08)
    k = 0.34 if h.grown else 1.0
    up = V(0.0, lift, 0.0)
    offset = V(-0.09, 0.03, 0.025) if teen else V(0, 0, 0)
    # 冠顶留出一绺斜横的主发，收梢在太阳穴。靠近耳朵的一侧较短。
    h.brush(top, V(-0.21, 1.24, 0.64), V(-0.68, 0.70, 1.05), V(-0.34, 0.29, 1.04) + up, 0.31, 0.37, True)
    h.brush(top, V(-0.73, 1.35, 0.39), V(-1.04, 0.57, 0.66), V(-1.03, -0.21, 0.50) + up, 0.39, 0.48, True)
    h.brush(top, V(-0.56, 1.46, 0.40), V(-1.09, 0.54, 0.73), V(-1.26, 0.36, 0.34) + up * 0.45, 0.19, 0.77, True, 0.35)
    h.brush(top, V(-0.36, 1.50, 0.53), V(-1.02, 0.71, 0.70), V(-1.22, 0.41, 0.57) + up * 0.45, 0.041, 0.83, False, 0.41)
    h.brush(top, V(0.52, 1.42, 0.74), V(0.01, 0.62, 1.12), V(0.59, 0.22, 0.90) + up, 0.38, 0.46, True)
    # 内层贴着额头，两侧往眼角外落。
    h.brush(temple, V(-0.77, 0.67, 0.76), V(-0.75, 0.28, 0.86), V(-0.67, -0.13, 0.87) + up, 0.25, 0.14, True)
    h.brush(root, V(-0.35, 0.84, 0.77), V(-0.21, 0.35, 1.08), V(-0.24, 0.16, 1.03) + up, 0.20, 0.22, True)
    h.brush(root, V(0.12, 1.11, 0.67), V(0.35, 0.50, 1.03), V(0.60, 0.10, 0.92) + up, 0.31, 0.17, True)
    h.brush(top, V(0.72, 1.02, 0.58), V(0.83, 0.37, 0.72), V(0.68, -0.14, 0.84) + up, 0.32, 0.25, True)
    # 偏分的短侧从眉梢挑开。
    h.brush(root, V(-0.59, 1.06, 0.92), V(-0.69, 0.34, 1.07), V(-0.82, -0.26, 0.81) + up * 0.8, 0.29, 0.70, True, -0.44)
    h.brush(root, V(-0.41, 1.04, 0.94), V(-0.44, 0.48, 1.20), V(-0.86, 0.035, 0.88) + up, 0.125, 0.80, True, -0.28)
    h.brush(root, V(-0.33, 0.97, 1.03), V(-0.47, 0.19, 1.18), V(-0.63, -0.11, 0.96) + up, 0.033, 0.84, True)
    # 一道有厚度的弯钩，发尾下方再分出两笔。
    h.brush(root, V(-0.44, 0.87, 1.08), V(-0.31, 0.10, 1.24), V(0.12, -0.11, 1.07) + up, 0.16, 0.52, True, 0.42)
    h.brush(root, V(-0.22, 1.03, 1.26), V(-0.34, 0.21, 1.41), V(-0.085, -0.115, 1.125) + up, 0.034, 0.62, True)
    h.brush(root, V(0.05, 1.13, 1.07), V(-0.19, 0.18, 1.27), V(0.22, -0.185, 1.03) + up + offset, 0.21, 0.58, True, -0.34)
    h.brush(root, V(-0.03, 1.09, 1.24), V(-0.07, 0.09, 1.31), V(0.15, -0.265, 1.10) + up + offset, 0.042, 0.69, True)
    h.brush(root, V(0.15, 1.38, 0.99), V(-0.05, 0.25, 1.35), V(0.80, 0.044, 0.88) + up, 0.27, 0.79, True, -0.23)
    h.brush(root, V(0.27, 1.28, 1.12), V(0.04, 0.28, 1.36), V(0.57, -0.061, 1.03) + up, 0.032, 0.85, True)
    h.brush(top, V(0.58, 1.39, 0.71), V(0.45, 0.23, 1.21), V(0.93, -0.23, 0.74) + up * 0.7, 0.33, 0.71, True, 0.31)
    h.brush(top, V(0.58, 1.67, 0.71), V(0.65, 0.25, 1.18), V(1.27, 0.25, 0.61) + up * 0.7, 0.21, 0.83, True, 0.55)
    h.brush(top, V(0.59, 1.52, 0.84), V(0.57, 0.19, 1.14), V(1.21, 0.15, 0.69) + up, 0.055, 0.88, True)
    for sg in [-1.0, 1.0]:
        _short(h, sg, k, teen)
        _tuck(h, sg, 0.029)
    # 发旋处揭开一角，侧面有空气感。
    if not h.grown:
        h.brush(top, V(0.41, 1.46, -0.32), V(0.61, 0.92, -0.43), V(0.94, 0.98, -0.21), 0.126, 0.74, False, 0.24)
        h.brush(top, V(0.33, 1.56, -0.23), V(0.67, 0.94, -0.33), V(0.88, 1.06, -0.16), 0.034, 0.85)
        h.brush(top, V(-0.48, 1.36, 0.01), V(-0.69, 1.22, 0.13), V(-1.08, 0.72, 0.21), 0.053, 0.64)


def _short(h, sg, k, teen):
    """短发从额角、耳后往外翻，再往后颈收。两边轮廓高低不齐。"""
    scale = V(sg, 1.0, 1.0)
    long = (0.09 if teen else 0.0) - (h.crop * 0.4)
    top = V(-0.14, 0.92, 0.03)
    temple = V(0.52, 0.57, 0.45) * scale
    side = V(0.71, 0.46, -0.12) * scale
    a = sg * 0.055
    h.brush(temple, V(1.08, 0.54, 0.55) * scale, V(0.96, -0.28, 0.64) * scale, V(0.76, -0.48 - long, 0.58) * scale, 0.19, 0.16, True)
    h.brush(temple, V(1.17, 0.73, 0.57) * scale, V(0.81, -0.15, 0.59) * scale, V(1.16, -0.30 - long, 0.38) * scale, 0.125, 0.46, True)
    h.brush(temple, V(1.00, 0.73, 0.77) * scale, V(1.01, -0.38, 0.52) * scale, V(0.78, -0.53 - long, 0.55) * scale, 0.042, 0.49)
    # 顶发从前向后翻出高低不同的发梢。
    for i in range(5):
        phi = 0.14 + 0.35 * i
        f = V(sg * np.cos(phi), 0, -np.sin(phi))
        off = V(sg * np.sin(phi), 0, np.cos(phi))
        y = 0.42 + a + 0.16 * np.sin(2.82 * i + sg)
        end = f * (1.06 + 0.19 * k + 0.11 * np.sin(2.27 * i + sg)) + V(0, 1, 0) * y - off * 0.16
        b = f * 0.60 + V(0, 1, 0) * (1.33 + 0.15 * k) + off * 0.28
        c = f * 1.02 + V(0, 1, 0) * (y - 0.04) + off * 0.22
        h.brush(top, b, c, end, 0.37, 0.59 + 0.12 * np.sin(i * 4.67), False, 0.41 * sg)
        if not h.grown and i % 2 == 1:
            h.brush(top, b + V(0, 1, 0) * 0.052, c + off * 0.07, end + off * 0.09 + V(0, 1, 0) * 0.11, 0.047, 0.78)
    # 侧面一绺横扫到耳后，耳边留一撮反卷的短发。
    h.brush(top, V(1.04, 1.31, 0.39) * scale, V(1.17, 0.24, 0.45) * scale, V(1.15, -0.12 + a, 0.012) * scale, 0.35, 0.45)
    h.brush(top, V(1.07, 1.26 + a, 0.28) * scale, V(0.98, 0.22 + a, 0.54) * scale, V(1.15 + 0.21 * k, 0.04 + a, 0.12) * scale, 0.204, 0.72, False, 0.51)
    if not h.grown:
        h.brush(temple, V(1.19, 0.56, 0.62) * scale, V(1.09, -0.06, 0.28) * scale, V(1.26, -0.16 + a, 0.14) * scale, 0.058, 0.59)
        h.brush(temple, V(1.16, 0.58, 0.71) * scale, V(1.04, 0.02, 0.27) * scale, V(1.26, -0.08 + a, 0.32) * scale, 0.026, 0.56)
    h.brush(side, V(1.43, 0.10, -0.49) * scale, V(0.91, -0.34, -0.49) * scale, V(1.04, -0.50, -0.50) * scale, 0.23, 0.41)
    h.brush(side, V(1.21, 0.28, -0.20) * scale, V(1.08, -0.20, -0.39) * scale, V(1.11 + 0.17 * k, -0.23 + a, -0.54) * scale, 0.14, 0.44)
    h.brush(side, V(1.21, 0.28, -0.18) * scale, V(1.09, -0.20, -0.36) * scale, V(1.11 + 0.13 * k, -0.39, -0.46) * scale, 0.043, 0.62)
    for i in range(5):
        phi = 0.37 + 0.29 * i
        f = V(sg * np.cos(phi), 0, -np.sin(phi))
        off = V(sg * np.sin(phi), 0, np.cos(phi))
        # 后脑勾勒出错层的短尾，前两层朝耳后翻。
        b = f * 1.41 + V(0, 1, 0) * 0.74
        cusp = f * (1.10 + 0.12 * k) - off * 0.32 - V(0, 1, 0) * (0.06 + 0.17 * np.sin(i * 2.23 + sg))
        h.brush(top, f * 0.99 + V(0, 1, 0) * 1.36 + off * 0.17, f * 1.12 + V(0, 1, 0) * 0.16 + off * 0.1, cusp, 0.34, 0.52 + 0.12 * np.sin(1.6 * i + sg), False, -0.38 * sg)
        end = f * (0.87 + 0.11 * k) - off * 0.21 + V(0, -1, 0) * (0.55 + long + 0.056 * i + 0.07 * np.sin(i * 2.81))
        h.brush(top, b, f * 0.98 + V(0, -1, 0) * 0.39, end, 0.25, 0.24 + 0.14 * np.sin(3.8 * i))
        if i > 0:
            neck = f * 0.71 + V(0, -1, 0) * (0.72 + 0.052 * i + long)
            h.brush(f * 0.73, b - V(0, 1, 0) * 0.68, f * 0.63 + V(0, -1, 0) * 0.68, neck + off * 0.08, 0.154, 0.15)


def girl(h, kind="long"):
    """阿蘅：右分，刘海在眼尾上方拐弯。一绺从中间掠过，其余往两边打开。"""
    teen = kind == "ponytail"
    up = V(0, 1, 0) * (h.crop - (0.037 if teen else 0.0))
    root = V(0.28 if not teen else 0.10, 0.80, 0.37)
    top = V(0.24, 0.89, -0.07)
    # 根部从头顶向发卡铺开，外面的亮发分成一长一短两层。
    h.brush(top, V(-0.51, 1.19, 0.54), V(-0.18, 0.55, 1.12), V(-0.62, 0.14, 0.90) + up, 0.40, 0.43, True)
    h.brush(top, V(-0.49, 1.44, 0.46), V(-0.71, 0.56, 0.82), V(-0.88, -0.21, 0.65) + up, 0.375, 0.47, True)
    h.brush(top, V(0.72, 1.17, 0.53), V(0.84, 0.33, 0.76), V(0.73, -0.16, 0.81) + up, 0.38, 0.46, True)
    h.brush(top, V(0.22, 1.09, 0.71), V(0.53, 0.48, 1.05), V(0.26, 0.18, 1.08) + up, 0.13, 0.31, True)
    h.brush(top, V(0.82, 1.29, 0.41), V(1.04, 0.37, 0.79), V(1.19, 0.18, 0.42) + up * 0.6, 0.163, 0.73, True, 0.37)
    h.brush(top, V(0.88, 1.22, 0.45), V(1.01, 0.29, 0.78), V(1.18, 0.04, 0.52) + up * 0.6, 0.033, 0.81)
    h.brush(root, V(0.03, 1.02, 0.64), V(-0.21, 0.39, 1.02), V(-0.16, 0.20, 1.03) + up, 0.26, 0.24, True)
    h.brush(top, V(-0.68, 1.07, 0.56), V(-0.78, 0.26, 0.81), V(-0.67, -0.025, 0.85) + up, 0.34, 0.22, True)
    h.brush(root, V(0.66, 0.84, 0.73), V(0.54, 0.31, 1.00), V(0.75, 0.02, 0.80) + up, 0.30, 0.21, True)
    h.brush(root, V(0.42, 0.92, 1.01), V(0.35, 0.20, 1.22), V(-0.13, -0.182, 1.068) + up, 0.134, 0.77, True, 0.39)
    h.brush(root, V(0.47, 0.87, 1.08), V(0.43, 0.26, 1.25), V(0.01, -0.143, 1.081) + up, 0.026, 0.84, True)
    h.brush(root, V(0.10, 0.95, 1.09), V(0.08, 0.21, 1.21), V(-0.54, 0.103, 0.98) + up, 0.165, 0.56, True)
    h.brush(root, V(0.03, 1.04, 1.13), V(0.10, 0.34, 1.26), V(-0.43, 0.031, 1.08) + up, 0.030, 0.61, True)
    h.brush(root, V(-0.10, 1.06, 1.16), V(-0.41, 0.37, 1.23), V(-0.95, -0.017, 0.77) + up, 0.245, 0.83, True, -0.13)
    h.brush(root, V(-0.18, 1.16, 1.12), V(-0.42, 0.34, 1.21), V(-0.74, -0.19, 0.84) + up, 0.056, 0.72, True)
    h.brush(top, V(-0.66, 1.19, 0.63), V(-0.83, 0.47, 0.96), V(-0.93, 0.015, 0.63) + up, 0.25, 0.62, True)
    h.brush(root, V(0.72, 1.11, 0.88), V(0.64, 0.17, 0.96), V(0.98, -0.024, 0.61) + up, 0.26, 0.76, True)
    h.brush(root, V(0.69, 1.13, 1.01), V(0.45, 0.32, 1.15), V(0.67, -0.145, 0.92) + up, 0.092, 0.84, True)
    h.brush(top, V(0.97, 1.16, 0.16), V(1.12, 0.36, 0.42), V(1.0, -0.40, 0.44) + up, 0.285, 0.59, True)
    h.brush(top, V(-0.79, 1.40, 0.42), V(-1.13, 0.42, 0.43), V(-0.94, -0.32, 0.48) + up, 0.27, 0.59, True)
    if not h.grown:
        h.brush(top, V(-0.69, 1.44, 0.25), V(-0.88, 0.92, 0.71), V(-1.04, 0.17, 0.65), 0.160, 0.84)
        h.brush(top, V(-0.60, 1.57, 0.25), V(-0.96, 0.88, 0.66), V(-1.14, 0.38, 0.49), 0.023, 0.84)
    for sg in [-1.0, 1.0]:
        _tuck(h, sg, 0.032 if sg > 0.0 else 0.077)
        if kind in ["long", "ponytail"]:
            scale = V(sg, 1.0, 1.0)
            h.brush(top, V(1.21, 1.43, 0.25) * scale, V(0.99, 0.18, 0.39) * scale, V(1.05, -0.30, 0.43) * scale, 0.22, 0.57)
            h.brush(top, V(1.10, 1.22, 0.56) * scale, V(1.0, 0.07, 0.78) * scale, V(0.91, -0.43, 0.65) * scale, 0.088, 0.74)
            if kind == "long":
                h.brush(top, V(1.19, 1.27, 0.27) * scale, V(1.35, 0.12, 0.17) * scale, V(1.02, -0.12, -0.41) * scale, 0.202, 0.53)
                h.brush(top, V(1.14, 1.37, 0.34) * scale, V(1.24, 0.06, -0.06) * scale, V(1.14, -0.10, -0.39) * scale, 0.032, 0.61)
                h.brush(top, V(1.35, 1.35, -0.21) * scale, V(1.16, 0.10, -0.33) * scale, V(1.17, -0.85, -0.59) * scale, 0.20, 0.54)
                h.brush(top, V(1.27, 1.34, -0.36) * scale, V(1.28, 0.10, -0.21) * scale, V(1.28, -1.49, -1.16) * scale, 0.046, 0.66)
            _curl(h, sg, kind == "long")
        else:
            h.comb(0.47 * sg, 0.84 * sg, 0.99 * sg, 1.99 - h.crop * 0.4, 0.16, 0.12)
            h.comb(0.39 * sg, 0.93 * sg, 0.90 * sg, 2.08 - h.crop * 0.3, 0.032, 0.14)


def _tuck(h, sg, height):
    """贴耳的一束暗发，从颞角斜着拢到耳后。"""
    direction = V(sg, 1.0, 1.0)
    start = V(0.66, 0.34, 0.25) * direction
    b = V(1.19, 0.15, 0.36) * direction
    c = V(1.23, -height, -0.14) * direction
    end = V(0.95, -height * 1.4, -0.48) * direction
    h.brush(start, b, c, end, 0.16, 0.26)
    h.brush(start, b, c + V(0, -1, 0) * 0.071, end + V(0.09 * sg, 0.02, 0.11), 0.029, 0.36)


def _relax(p, o, lo, hi):
    """接缝处按中心线松弛四遍，消掉从头皮到自然下垂的折角。"""
    for _ in range(4):
        for j in range(lo, hi):
            p[j] = (p[j - 1] + 2 * p[j] + p[j + 1]) * .25
            o[j] = unit(o[j - 1] + 2 * o[j] + o[j + 1])


def _curl(h, sg, long):
    """鬓发从耳前贴过颧骨垂下来，末端一里一外。"""
    for k in range(4):
        off = [0, -.074, .14, .22][k]
        phi = .89 + off
        p, o = [], []
        for i in range(13):
            t = i / 12
            a = .27 + (phi - .27) * t + .21 * np.sin(np.pi * t)
            u = sph(.12 + 1.49 * t, sg * a)
            p.append(u * (1.015 + (.16 + .043 * np.sin(k * 4.0)) * np.sin(np.pi * t * .71)))
            o.append(u)
        ln = (1.72 + .16 * sg if long else .87) * (1 + .14 * np.sin(k * 3.9))
        p0 = p[-1]
        x = .80 if long else 1.0
        c1 = V(sg * (.78 + off), -ln * .34, .74 - off)
        c2 = V(sg * (1.30 * x + off), -ln * .73, .92 if long else .52)
        c3 = V(sg * (.80 + off + .16 * np.sin(k * 3.81)), -ln, .78 if long else .55)
        t = np.arange(1, 18) / 17
        p += list(bez(p0, c1, c2, c3, t))
        o += [V(sg * (.58 + .33 * np.cos(1.6 * np.pi * q)), 0, .76) for q in t]
        _relax(p, o, 9, 17)
        w = [.13, .016, .07, .018][k]
        h.lock(np.array(p) * h.r + DROP, o, h.r[0] * w, h.r[0] * w * .25, .49 + .054 * k, .52)


def mantle(h, length=1.0):
    """披发：里层一条连着的大色面垫底，外层宽窄相间的发束，梢头分成几簇，簇和簇之间留出缝，最后飘出几根。"""
    def fall(phi, sg, k, ln, push, w, tone, wide=.62, flat=.27):
        p, o = [], []
        for i in range(12):
            t = i / 11
            u = sph(.11 + 1.48 * t, phi - sg * .24 * (1 - t))
            p.append(u * (1.018 + push + (.13 + .04 * np.cos(k * 2.0)) * np.sin(np.pi * t * .66)))
            o.append(u)
        p0 = p[-1]
        z = min(p0[2], -.80)
        # 每三束往同一处收：梢头成簇
        g = sg * (1.45 + .62 * np.floor((abs(phi) - 1.30) / .62)) + sg * .2
        cx = np.sin(g) * 1.02
        c1 = V(p0[0], -1.3 * length, p0[2] - .17)
        c2 = V(p0[0] * (1.45 + .16 * np.sin(3.64 * k)), -ln * .72, z * (1.42 + .16 * np.cos(2.9 * k)))
        c3 = V(p0[0] * .45 + cx * .75 + .10 * np.sin(k * 5.1), -ln, z * (1.20 + .20 * np.sin(k * 3.47)))
        for q in np.arange(1, 18) / 17:
            b = bez(p0, c1, c2, c3, [q])[0]
            b[0] += .13 * np.sin(q * 2 * np.pi) * np.sin(phi * 3.2)
            p.append(b)
            o.append(V(np.sin(phi), 0, np.cos(phi) - .38 * q))
        _relax(p, o, 9, 15)
        i = np.unique(np.round(np.linspace(0, len(p) - 1, 20)).astype(int))      # 二十节、六边就够圆了：披发有五十多束，手机上省一半面
        h.lock(np.array(p)[i] * h.r + DROP, np.array(o)[i], h.r[0] * w, h.r[0] * w * flat, tone, wide, 6)
    for sg in (-1, 1):
        for k in range(6):
            fall(sg * (1.45 + .30 * k), sg, k, (2.45 + .35 * k / 5) * length, -.045, .20 if k == 0 else .30, .12)
        for k in range(14):
            phi = sg * (1.30 + .137 * k + (.22 if sg < 0 else 0) * (1 - k / 13))
            fall(phi, sg, k, (2.62 + .55 * k / 13 + .42 * np.sin(k * 3.93 + sg)) * length, .016 * (k % 2) + .006 * (k % 3), (.115, .075, .125, .085, .16, .10)[k % 6], .52 + .26 * np.cos(k * 2.3 + sg), flat=.36)
        # 耳后正对着人的那一片最显眼，再拆三束长短不一的压在上头
        for k, (phi, w, ln, tone) in enumerate(((1.36, .075, 2.10, .74), (1.55, .060, 2.75, .34), (1.74, .085, 2.35, .80))):
            fall(sg * phi, sg, k + 7, ln * length, .040 + .008 * k, w, tone, wide=.5, flat=.40)
        for k in range(4):
            fall(sg * (1.40 + .46 * k), sg, k + 20, (2.9 + .5 * np.sin(k * 2.1)) * length, .045, .030, .72)


def tied(h, to):
    """从鬓角和耳后斜着往扎头处拢。to：扎的地方从头顶往下多少弧度（1.57 是后脑正中）。"""
    keep = h.hair.ring
    h.hair.ring = ring_to(at(180, 90 - np.degrees(to), 1.08), .66)
    for sg in (-1, 1):
        for k in range(9):
            phi, th = .42 + .098 * k + .11 * max(0, k - 5), .22 + .18 * k      # 靠下的几束从耳朵上头起，别扎到脸上
            p, o = [], []
            for t in np.linspace(0, 1, 20):
                lat = th + (to - th) * ss(.12, 1.05, t) - np.sin(np.pi * t) * .02
                u = sph(lat, (phi + (3.09 - phi) * t) * sg)
                p.append(u * (1.07 + .025 * np.sin(3.0 * k) * np.sin(np.pi * t) - .09 * (1 - ss(0, .22, t))))
                o.append(u)
            h.lock(np.array(p) * h.r + DROP, o, h.r[0] * .165, h.r[0] * .042, .40 + .22 * np.sin(k * 2.7), .55, root=.12)
        # 头顶后面那一片，一直盖到扎头的地方，不露底
        for k in range(6):
            phi = 1.36 + .30 * k
            p, o = [], []
            for t in np.linspace(0, 1, 16):
                u = sph(.16 + (to - .16) * t, (phi + (3.09 - phi) * ss(.1, 1, t)) * sg)
                p.append(u * (1.085 + .02 * np.sin(np.pi * t) + .006 * (k % 2)))
                o.append(u)
            h.lock(np.array(p) * h.r + DROP, o, h.r[0] * .17, h.r[0] * .04, .42 + .2 * np.sin(k * 2.1 + sg), .45, root=.35)
        # 后颈：发根压平了贴着头皮往上走，发际线是一条弯的 W，不是一排朝下的尖
        for i in range(7):
            az = 92 + 14.2 * i
            lo = np.interp(az, [92, 112, 135, 158, 180], [-16, -27, -34, -36, -31]) + 1.5 * np.sin(i * 2.6)
            p, o = [], []
            for t in np.linspace(0, 1, 14):
                q = at(sg * (az + (178 - az) * ss(0, 1, t) * .96), lo + (90 - np.degrees(to) - lo) * t, 1.0 + .075 * ss(0, .45, t))
                p.append(q)
                o.append(unit(q * V(1, .5, 1)))
            h.lock(np.array(p), o, h.r[0] * .155, h.r[0] * .036, .34 + .2 * np.sin(i * 1.9), .35, root=.80)
        # 两根没拢进去的碎发
        for i in range(2):
            a = sg * (150 + 14 * i)
            h.lock(np.array([at(a, -30, 1.02), at(a - sg * 2, -38, 1.06), at(a - sg * 5, -46, 1.10), at(a - sg * 9, -53, 1.13)]), [unit(at(a, -30) * V(1, 0, 1))] * 4, h.r[0] * .022, h.r[0] * .010, .5, .3, 5)
    h.hair.ring = keep


def ponytail(h, o, length=1.0, swing=1.0):
    """马尾：发根沿一圈排开，十束并成一把，三缕松开。o 是扎的那点（头半径，已含后移）。"""
    r = V(.905, 1.03, .985)
    o = np.asarray(o, float)
    h.hair.ring = .38           # 亮带在发束的几成处
    for k in range(10):
        a = 2 * np.pi * k / 10
        ln = (2.32 + .33 * np.sin(4.82 * k)) * length
        kink = V(.06, -.10, -.78 * swing)
        t1, t2 = np.arange(13) / 12, np.arange(1, 17) / 16
        ax = list(bez(V(0, 0, 0), V(0, .39, -.44), kink + V(0, .50, .02), kink, t1))
        end = V(.22 * np.sin(a * 4), -ln, -1.02 * swing + .28 * np.sin(a))
        ax += list(bez(kink, kink - V(0, .74, .03), end + V(.09, .49, .60), end, t2))
        ax = np.array(ax)
        t = np.linspace(0, 1, len(ax))
        tg = tangents(ax)
        sd = unit(np.cross(np.tile(V(1, 0, 0), (len(ax), 1)), tg))
        d = V(1, 0, 0) * np.cos(a + t * .54)[:, None] + sd * np.sin(a + t * .54)[:, None]
        p = (ax + d * (.085 + .17 * np.sin(np.pi * t) + .041 * np.cos(a * 4))[:, None]) * r
        h.lock(p + o, d, r[0] * .188, r[0] * .082, .54 + .16 * np.cos(2 * a), .55)
        if k in (1, 4, 7):
            q = p + d * r * (.17 * np.sin(.92 * np.pi * t))[:, None]
            q[:, 2] -= .23 * t * t
            q[:, 1] += .16 * t * t
            h.lock(q + o, d, r[0] * .043, r[0] * .014, .72, .37, 6)
