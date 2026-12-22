"""头、耳朵、头发、帽子、眼镜。单位都是头半径，原点在头心；这几块不蒙皮，整个挂在头这一节上。"""
import numpy as np

import sdf
from sdf import Loft, V, blob, cone, smax, smin, step, unit

# 每行：高, 半宽, 前, 后
FACE = {
    "man": [(-1.0, .10, .60, .30), (-.95, .22, .76, .16), (-.86, .35, .83, .02), (-.72, .50, .835, -.18), (-.56, .635, .83, -.36), (-.38, .735, .825, -.55), (-.18, .795, .815, -.74), (.05, .83, .83, -.88), (.28, .845, .86, -.95), (.50, .755, .80, -.87), (.70, .62, .655, -.73), (.87, .42, .41, -.50), (.96, .20, .17, -.26), (.985, .06, .03, -.12)],
    "girl": [(-.97, .08, .60, .34), (-.92, .18, .74, .22), (-.83, .31, .80, .06), (-.70, .47, .815, -.16), (-.55, .62, .815, -.36), (-.38, .735, .82, -.55), (-.18, .80, .815, -.74), (.05, .84, .835, -.88), (.28, .85, .86, -.95), (.50, .755, .80, -.87), (.70, .62, .655, -.73), (.87, .42, .41, -.50), (.96, .20, .17, -.26), (.985, .06, .03, -.12)],
    "kid": [(-.90, .10, .60, .30), (-.85, .24, .73, .14), (-.76, .42, .79, -.04), (-.62, .62, .815, -.26), (-.45, .775, .825, -.46), (-.25, .86, .83, -.66), (-.02, .885, .84, -.84), (.22, .885, .86, -.95), (.45, .79, .82, -.90), (.68, .645, .67, -.745), (.86, .44, .43, -.52), (.96, .20, .17, -.26), (.985, .06, .03, -.12)],
    "old": [(-1.0, .12, .62, .30), (-.95, .25, .79, .16), (-.86, .40, .85, .02), (-.72, .56, .835, -.18), (-.56, .655, .815, -.36), (-.38, .725, .815, -.55), (-.18, .80, .81, -.74), (.05, .83, .83, -.88), (.28, .845, .86, -.95), (.50, .755, .80, -.87), (.70, .62, .655, -.73), (.87, .42, .41, -.50), (.96, .20, .17, -.26), (.985, .06, .03, -.12)],
}


def face(kind, girl, jaw=1.0):
    """kind 是哪一档头型，jaw 小于 1 下半张脸收窄。"""
    rows = []
    for y, w, f, b in FACE[kind]:
        k = 1 + (jaw - 1) * step(-0.2, -0.75, y) if jaw != 1 else 1
        rows.append([y, w * k, (f - b) / 2, (f - b) / 2, 0, (f + b) / 2, 2.15 if -.5 < y < .25 else 2.0])
    skull = Loft(rows, rnd=0.05)
    old = kind == "old"
    if kind == "kid":
        nose = cone(V(0, -.24, .80), V(0, -.42, .885), .03, .045)
    elif girl:
        nose = cone(V(0, -.10, .775), V(0, -.415, .925), .03, .042)
    else:
        nose = cone(V(0, -.04, .79), V(0, -.42, .955), .035, .055 if not old else .07)
    brow = [blob(V(s * .30, .06, .70), V(.30, .10, .16)) for s in (1, -1)] if not girl and kind != "kid" else []
    sock = [blob(V(s * .37, -.15, .98), V(.26, .15, .18)) for s in (1, -1)]
    lip = blob(V(0, -.655, .755), V(.17, .075, .09))
    chin = blob(V(0, -.88, .74), V(.16, .10, .10))
    ears = [_ear(s) for s in (1, -1)]
    dip = [blob(V(s * .56, -.52, .70), V(.18, .22, .16)) for s in (1, -1)] if old else []

    def f(P):
        d = skull(P)
        for q in brow:
            d = smin(d, q(P), .10)
        for q in sock:
            d = smax(d, -q(P), .10)
        for q in dip:
            d = smax(d, -q(P), .16)
        d = smin(d, nose(P), .13)
        d = smin(d, lip(P), .08)
        if kind != "kid":
            d = smin(d, chin(P), .09)
        for q in ears:
            d = smin(d, q(P), .03)
        return d

    def soft(P):
        d = skull(P)
        for q in ears:
            d = smin(d, q(P), .03)
        return d
    v, t, n = sdf.mesh(f, V(-1.1, -1.1, -1.1), V(1.1, 1.1, 1.12), 0.032, 2600)
    # 明暗用圆润的头骨法线，鼻子和眼窝只留三成：脸上只要大块的影，不要碎影
    ns, _ = sdf.grad(soft, v, 0.03)
    n = unit(ns * 0.72 + n * 0.28)
    ear = np.minimum(ears[0](v), ears[1](v)) < 0.05
    return v, t, n, ear.astype(np.float32)


def _ear(s):
    a = blob(V(s * .85, -.14, -.10), V(.085, .235, .15))
    b = blob(V(s * .93, -.12, -.02), V(.06, .13, .075))
    return lambda P: smax(a(P), -b(P), .03)


# ---------------------------------------------------------------- 头发
RX, RY, RZ = .885, 1.03, .985


def at(az, el, k=1.0):
    """头皮上的一点：az 0 是正前、正数往他的左边（+X）；el 90 是头顶、0 是头心那一圈。k 是离头皮多远。"""
    a, e = np.radians(az), np.radians(el)
    return V(np.sin(a) * np.cos(e) * RX, np.sin(e) * RY, np.cos(a) * np.cos(e) * RZ - .04) * k


class Hair:
    def __init__(s, seed=1):
        s.r = np.random.default_rng(seed)
        s.v, s.n, s.t, s.uv, s.uv2 = [], [], [], [], []
        s.base = 0

    def lock(s, path, w, th=None, tone=None, root=0.55, belly=0.38, rings=11, up=None, sharp=1.0, free=False):
        """一束头发。path：[(az, el, k), ...] 或者 [V, ...]，三四个点。w 半宽，th 厚。"""
        P = np.array([at(*p) if not isinstance(p, np.ndarray) else p for p in path], np.float32)
        th = th if th is not None else w * .42
        u = np.linspace(0, 1, len(P))
        from scipy.interpolate import CubicSpline
        t = np.linspace(0, 1, rings) ** 0.92
        c = CubicSpline(u, P, bc_type="natural")(t).astype(np.float32)
        tg = unit(np.gradient(c, axis=0))
        out = unit(c - V(0, -.12, -.06)) if up is None else np.tile(unit(up), (rings, 1))
        side = unit(np.cross(tg, out))
        out = unit(np.cross(side, tg))
        prof = np.where(t < belly, root + (1 - root) * np.sin(t / belly * np.pi / 2), np.cos((t - belly) / (1 - belly) * np.pi / 2) ** (0.85 * sharp))
        prof[-1] = 0.0
        sec = [(-1, 0), (-.55, .85), (0, 1.15), (.55, .85), (1, 0), (0, -.45)]
        M = len(sec)
        v = np.stack([c + side * (a * w * prof)[:, None] + out * (b * th * prof ** 0.8)[:, None] for a, b in sec], 1)
        nn = np.stack([unit(side * a * 0.9 + out * (0.55 + b * 0.6) if b >= 0 else -out) for a, b in sec], 1)
        dome = unit(v / V(RX, RY, RZ) ** 2)
        k = 0.62 if not free else 0.30
        nn = unit(nn * (1 - k) + dome * k)
        nn[:, 5] = -out
        i = np.arange((rings - 1))[:, None] * M + np.arange(M)[None]
        j = np.arange((rings - 1))[:, None] * M + (np.arange(M)[None] + 1) % M
        q = np.stack([i, j, j + M, i + M], -1).reshape(-1, 4)
        f = np.vstack([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
        vv, nv = v.reshape(-1, 3), nn.reshape(-1, 3)
        fn = np.cross(vv[f[:, 1]] - vv[f[:, 0]], vv[f[:, 2]] - vv[f[:, 0]])
        if np.sum(fn * nv[f[:, 0]]) < 0:
            f = f[:, ::-1]
        tone = s.r.random() if tone is None else tone
        s._push(vv, nv, f, np.stack([np.tile([a for a, _ in sec], rings), np.repeat(t, M)], 1), np.stack([np.full(len(vv), tone), np.zeros(len(vv))], 1))

    def over(s, a, b, w, k=(1.05, 1.11, 1.11, 1.05), **kw):
        """贴着头皮从 a 梳到 b 的一束（az, el）。中间走最近的路，不会鼓包。"""
        A, B, R = at(*a) + V(0, 0, .04), at(*b) + V(0, 0, .04), V(RX, RY, RZ)
        pts = []
        for t, q in zip(np.linspace(0, 1, len(k)), k):
            p = unit((A * (1 - t) + B * t) / R) * R
            pts.append((p * q - V(0, 0, .04)).astype(np.float32))
        kw.setdefault("root", .85)
        kw.setdefault("belly", .55)
        s.lock(pts, w, th=w * .34, **kw)

    def _push(s, v, n, f, uv, uv2):
        s.v.append(v)
        s.n.append(n)
        s.t.append(f + s.base)
        s.uv.append(uv)
        s.uv2.append(uv2)
        s.base += len(v)

    def cap(s, line, k=1.065, tone=0.1):
        """贴着头皮的一层底。line(az) 给发际线的高度。"""
        az = np.linspace(0, 360, 41)
        rows = []
        for u in np.linspace(0, 1, 11):
            rows.append([at(a, 90 + (line(((a + 180) % 360) - 180) - 90) * u, k - .03 * max(0, u - .85) / .15) for a in az])
        p = np.array(rows, np.float32)
        n = unit(p / V(RX, RY, RZ) ** 2)
        R, C = p.shape[:2]
        idx = np.arange(R * C).reshape(R, C)
        q = np.stack([idx[:-1, :-1], idx[:-1, 1:], idx[1:, 1:], idx[1:, :-1]], -1).reshape(-1, 4)
        f = np.vstack([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
        v, nn = p.reshape(-1, 3), n.reshape(-1, 3)
        fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
        fl = np.sum(fn * nn[f[:, 0]], 1) < 0
        f[fl] = f[fl][:, ::-1]
        s._push(v, nn, f, np.stack([np.zeros(len(v)), np.repeat(np.linspace(0, .5, R), C)], 1), np.stack([np.full(len(v), tone), np.zeros(len(v))], 1))

    def tufts(s, rows, w=.20, flare=1.14, whorl=(180, 78), jitter=8, tone=None, droop=0.0, curl=0):
        """从发旋往外一圈圈铺。rows：[(起始高度, 长（度）, [az 列表], 宽倍数), ...]"""
        for el, ln, azs, k in rows:
            for a in azs:
                a = a + s.r.uniform(-jitter, jitter)
                e = el + s.r.uniform(-4, 4)
                l2 = ln * s.r.uniform(.9, 1.15)
                sw = curl + s.r.uniform(-10, 10)
                s.lock([(a, min(e + 12, 86), 1.02), (a + sw * .2, e - l2 * .32, 1.10), (a + sw * .6, e - l2 * .72, 1.10 + (flare - 1.1) * .5), (a + sw, e - l2, flare - droop)],
                       w * k * s.r.uniform(.9, 1.12), tone=tone)

    def done(s):
        return dict(v=np.vstack(s.v), n=np.vstack(s.n), t=np.vstack(s.t), uv=np.vstack(s.uv), uv2=np.vstack(s.uv2))


def hairline(front=44, temple=30, side=-12, nape=-40):
    def f(az):
        a = abs(az)
        return float(np.interp(a, [0, 38, 58, 72, 84, 104, 122, 180], [front, front - 4, temple, temple * .4, side, side, nape + 6, nape]))
    return f


def boy_messy(h, long=1.0, spike=1.0, part=22):
    """小满：分在左边，刘海往右斜切下来，一绺挡在两眼中间；后脑蓬、发梢往外翘，脖子后面收紧。"""
    h.cap(hairline(nape=-34))
    r = range
    # 后颈：贴着往里收
    h.tufts([(-6, 26 * long, list(r(116, 250, 20)), .85)], w=.16, flare=1.06, jitter=5)
    # 后脑两层：发梢翘出去，长短错开
    h.tufts([(20, 34, list(r(104, 262, 25)), 1.0)], w=.17, flare=1.24 * spike, curl=8)
    h.tufts([(44, 40, list(r(92, 276, 28)), 1.1)], w=.18, flare=1.30 * spike, curl=-10)
    h.tufts([(66, 40, list(r(80, 290, 38)), 1.2)], w=.19, flare=1.30 * spike, curl=12)
    # 鬓角：一长一短，贴着脸
    for s in (1, -1):
        h.lock([(s * 70, 38, 1.04), (s * 77, 14, 1.09), (s * 79, -8, 1.06), (s * 74, -30 * long, 1.02)], .13)
        h.lock([(s * 88, 34, 1.04), (s * 94, 10, 1.12), (s * 99, -8, 1.13), (s * 108, -22 * long, 1.17 * spike)], .15)
        h.lock([(s * 58, 48, 1.05), (s * 66, 26, 1.13), (s * 71, 4, 1.11), (s * 66, -16 * long, 1.05)], .14)
    # 刘海：从分缝往右甩
    p = part
    h.lock([(p, 76, 1.04), (p - 26, 60, 1.20), (p - 60, 36, 1.21), (p - 88, 8, 1.19)], .22)
    h.lock([(p, 74, 1.04), (p - 16, 56, 1.21), (p - 44, 28, 1.20), (p - 60, -6, 1.13)], .20)
    h.lock([(p + 1, 73, 1.05), (p - 8, 54, 1.22), (p - 27, 26, 1.19), (p - 34, -13, 1.12)], .18)
    h.lock([(p + 2, 72, 1.05), (p - 1, 52, 1.21), (p - 12, 26, 1.18), (p - 15, -2, 1.13)], .13)
    h.lock([(p + 4, 73, 1.04), (p + 14, 55, 1.19), (p + 22, 32, 1.17), (p + 14, 8, 1.12)], .16)
    h.lock([(p + 6, 74, 1.04), (p + 26, 56, 1.18), (p + 41, 32, 1.17), (p + 40, 0, 1.12)], .18)
    # 头顶翘起来的几绺
    h.lock([(170, 82, 1.02), (150, 78, 1.17), (128, 64, 1.30), (118, 48, 1.42 * spike)], .15)
    h.lock([(205, 80, 1.02), (222, 74, 1.17), (238, 60, 1.29), (246, 44, 1.38 * spike)], .15)
    h.lock([(20, 84, 1.03), (-40, 80, 1.17), (-70, 66, 1.26), (-84, 50, 1.33 * spike)], .13)


def boy_short(h, grey=False):
    """中年：往后梳成一个背头，鬓角推短，额前落一绺。"""
    h.cap(hairline(47, 34, -8, -34))
    h.tufts([(-2, 22, list(range(108, 262, 17)), .85)], w=.16, flare=1.05)
    # 顶上那一片：从发际往后梳，根上立起来
    for a, el, up in ((-58, 40, 1.12), (-42, 45, 1.17), (-25, 47, 1.21), (-8, 48, 1.24), (10, 48, 1.24), (27, 46, 1.21), (43, 44, 1.17), (59, 40, 1.12)):
        h.over((a, el), (180 - a * .75, 30), .19, (1.04, up, up - .01, 1.13, 1.07), rings=13)
    for a in (-34, -16, 1, 18, 35):
        h.over((a * 1.1, 58), (180 - a * .9, 8), .19, (1.10, 1.20, 1.18, 1.14, 1.05), rings=13)
    for s in (1, -1):
        h.over((s * 66, 36), (s * 150, 14), .18, (1.04, 1.12, 1.13, 1.06))
        h.over((s * 74, 22), (s * 142, -2), .17, (1.04, 1.09, 1.11, 1.05))
        h.over((s * 82, 8), (s * 138, -16), .15, (1.03, 1.07, 1.09, 1.04))
        h.lock([(s * 80, 12, 1.04), (s * 84, -2, 1.07), (s * 84, -14, 1.06), (s * 80, -24, 1.03)], .11)
    h.lock([(16, 54, 1.16), (4, 46, 1.27), (-12, 30, 1.20), (-22, 8, 1.10)], .085)
    h.lock([(20, 54, 1.16), (12, 46, 1.25), (0, 34, 1.20), (-6, 18, 1.12)], .07)


def boy_kid(h):
    """童年：西瓜头剪坏了一点，头顶一根翘毛。"""
    h.cap(hairline(40, 26, -14, -34))
    r = range
    h.tufts([(0, 28, list(r(112, 256, 20)), 1.05), (24, 40, list(r(92, 272, 24)), 1.15), (50, 44, list(r(80, 290, 30)), 1.2)], w=.20, flare=1.15)
    for a, e in ((-66, -10), (-47, 4), (-29, -2), (-11, 8), (6, 0), (23, 7), (41, -1), (60, 3), (74, -14)):
        h.lock([(a * .35, 78, 1.04), (a * .7, 58, 1.17), (a * .95, 32, 1.16), (a * 1.02 - 5, e, 1.11)], .165)
    for s in (1, -1):
        h.lock([(s * 84, 30, 1.04), (s * 88, 8, 1.12), (s * 90, -10, 1.11), (s * 84, -26, 1.07)], .16)
    h.lock([(180, 84, 1.0), (160, 86, 1.18), (60, 84, 1.38), (30, 70, 1.52)], .075, belly=.3)


def girl_front(h, side_len=-52, sweep=1.0, kid=False):
    """阿蘅的前头：中间偏右分开，两边各一大片，耳前两绺长的。"""
    p = -14
    lift = 1.19
    lo = 6 if kid else 0
    h.lock([(p, 77, 1.04), (p + 24, 60, lift), (p + 52, 34, 1.18), (p + 74, 0 + lo, 1.11)], .22)
    h.lock([(p, 76, 1.04), (p + 16, 58, lift), (p + 38, 30, 1.18), (p + 52, -4 + lo, 1.11)], .20)
    h.lock([(p, 74, 1.04), (p + 8, 56, 1.20), (p + 23, 28, 1.17), (p + 30, 2 + lo, 1.12)], .17)
    h.lock([(p, 74, 1.05), (p + 2, 54, 1.20), (p + 9, 28, 1.17), (p + 8, 6 + lo, 1.12)], .13)
    h.lock([(p - 2, 75, 1.04), (p - 14, 57, 1.19), (p - 28, 30, 1.17), (p - 32, 2 + lo, 1.12)], .18)
    h.lock([(p - 3, 76, 1.04), (p - 24, 58, 1.18), (p - 46, 30, 1.17), (p - 54, -4 + lo, 1.11)], .19)
    for s in (1, -1):
        h.lock([(s * 58, 50, 1.05), (s * 70, 22, 1.16), (s * 72, -14, 1.12), (s * 64, side_len, 1.10)], .15)
        h.lock([(s * 72, 44, 1.05), (s * 84, 16, 1.15), (s * 86, -16, 1.12), (s * 80, side_len * .72, 1.08)], .15)


def pulled(h, to, w=.20, front=False):
    """往后脑一点收拢的底发（扎起来的头发）。to 是扎的位置 (az, el)。front：额前也梳上去，没有刘海。"""
    h.cap(hairline(44, 32, -6, -34))
    az0, el0 = to
    for a in range(92, 274, 13):
        d = abs(a - 180)
        lo = np.interp(d, [0, 50, 66, 90], [-34, -30, -14, -2])
        h.over((a, lo), to, w * .72, (1.02, 1.08, 1.11, 1.10))
    for a, el in ((70, 26), (62, 44), (80, 10), (44, 60)):
        for s in (1, -1):
            h.over((s * a, el), to, w * .85, (1.05, 1.11, 1.12, 1.10))
    for a in (-34, -17, 0, 17, 34):
        h.over((a, 74 if not front else 44 - abs(a) * .1), to, w * .85, (1.06, 1.14 if front else 1.11, 1.13, 1.12, 1.10), rings=13)
    if front:
        for a in (-56, 56):
            h.over((a, 38), to, w * .85, (1.04, 1.13, 1.13, 1.10))


def twin(h, sd=118, el=24):
    """中间一道分缝，两边各收到一个羊角辫。"""
    h.cap(hairline(40, 28, -12, -36), k=1.085)
    for s in (1, -1):
        to = (s * sd, el)
        for a, e in ((177, -34), (172, -14), (176, 6), (177, 24), (177, 42), (176, 60), (176, 78), (20, 84), (16, 70), (30, 60)):
            h.over((s * a, e), to, .16, (1.06, 1.13, 1.15, 1.12))
        for a, e in ((150, -36), (128, -26), (108, -16), (94, -6), (80, 10), (66, 30), (56, 46)):
            h.over((s * a, e), to, .16, (1.05, 1.12, 1.14, 1.12))


def tail(h, o, pts, w, n=7, spread=.16):
    """一把马尾。o 是扎的那点，pts 是主干（相对 o）。"""
    o = np.asarray(o, np.float32)
    P = np.array(pts, np.float32)
    for i in range(n):
        a = i / n * 2 * np.pi
        off = V(np.cos(a), 0, np.sin(a)) * spread
        k = np.linspace(0, 1, len(P))[:, None]
        q = o + P + off * np.sin(k * np.pi * .75) + V(h.r.uniform(-.06, .06), h.r.uniform(-.18, .10), h.r.uniform(-.06, .06)) * k
        out = unit(V(np.cos(a), .1, np.sin(a)))
        h.lock([p.astype(np.float32) for p in q], w * h.r.uniform(.8, 1.15), th=w * .5, root=.35, belly=.45, up=out, free=True, rings=12)


def long_hair(h, length=1.9, wave=.10, w=.24):
    """披着的长发：后面一大片到肩胛，带弯。"""
    h.cap(hairline(44, 30, -10, -44))
    h.tufts([(52, 40, list(range(76, 290, 28)), 1.2)], w=.21, flare=1.12)
    for ring, k0 in ((0, 1.0), (1, 1.12)):
        for a in range(92 + ring * 11, 270, 22):
            s0 = at(a, 40, 1.05)
            s1 = at(a, 4, 1.13 * k0)
            d = unit(V(s1[0], 0, s1[2]))
            ln = length * h.r.uniform(.86, 1.08) * (1 - .10 * abs(np.cos(np.radians(a - 90))))
            b1 = s1 + V(0, -ln * .40, 0) + d * (.02 + wave * .6)
            b2 = s1 + V(0, -ln * .74, 0) + d * (-.04 - wave * .3) * 1.0
            b3 = s1 + V(h.r.uniform(-.08, .08), -ln, 0) + d * (.06 + wave)
            h.lock([s0, s1, b1, b2, b3], w * h.r.uniform(.9, 1.1), th=.075, rings=15, root=.7, belly=.45)


def bun(h, o, r):
    """盘起来的髻：几股绕成一团。"""
    o = np.asarray(o, np.float32)
    for i in range(7):
        a = i / 7 * 2 * np.pi
        pts = []
        for u in np.linspace(0, 1, 5):
            b = a + u * 2.6
            pts.append(o + V(np.cos(b) * r, np.sin(b) * r * .92, -r * .55 * np.sin(u * np.pi) + r * .15))
        h.lock(pts, r * .46, th=r * .42, root=.5, belly=.5, up=V(0, 0, -1), free=True)
    n0 = blob_mesh(o, V(r * .85, r * .8, r * .6))
    h._push(*n0)


def blob_mesh(o, r):
    a = np.linspace(0, 2 * np.pi, 13)[:-1]
    e = np.linspace(-np.pi / 2, np.pi / 2, 7)
    d = np.array([[np.cos(y) * np.cos(x), np.sin(y), np.cos(y) * np.sin(x)] for y in e for x in a], np.float32)
    f = []
    for i in range(6):
        for j in range(12):
            p, q = i * 12 + j, i * 12 + (j + 1) % 12
            f += [[p, q + 12, q], [p, p + 12, q + 12]]
    return o + d * r, d, np.array(f), np.stack([np.zeros(len(d)), np.full(len(d), .4)], 1), np.stack([np.full(len(d), .3), np.zeros(len(d))], 1)


def bob(h, low=-34, puff=1.0):
    """齐耳短发：两边往里扣。"""
    h.cap(hairline(44, 32, -10, -38))
    h.tufts([(50, 44, list(range(78, 290, 26)), 1.2)], w=.21, flare=1.13)
    for a in range(78, 290, 17):
        s = 1 if a < 180 else -1
        h.lock([(a, 42, 1.05), (a, 14, 1.17 * puff), (a - s * 2, -14, 1.17 * puff), (a - s * 8, low + h.r.uniform(-5, 5), 1.05)], .19, root=.7, belly=.6)


def perm(h, grey=True):
    """烫过的卷：一团一团的小鼓包。"""
    h.cap(hairline(46, 34, -4, -30))
    n = 0
    for el, k in ((78, 5), (54, 10), (30, 13), (6, 11), (-16, 8)):
        for i in range(k):
            a = i / k * 360 + n * 17 % 40
            q = ((a + 180) % 360) - 180
            if el < 40 and abs(q) < (52 if el > 10 else 78):
                continue
            if el < 0 and abs(q) < 98:
                continue
            o = at(a, el, 1.08)
            r = .19 * h.r.uniform(.9, 1.15)
            v, nn, f, uv, uv2 = blob_mesh(o, V(r, r, r))
            uv[:, 0] = np.repeat(np.linspace(-1, 1, 7), 12) * .9
            uv2[:, 0] = h.r.random()
            h._push(v, nn, f, uv, uv2)
        n += 1
    for a in (-40, -18, 4, 26, 46):
        o = at(a, 50 - abs(a) * .1, 1.10)
        r = .17
        v, nn, f, uv, uv2 = blob_mesh(o, V(r, r, r))
        uv[:, 0] = np.repeat(np.linspace(-1, 1, 7), 12) * .9
        h._push(v, nn, f, uv, uv2)


def bald_sides(h):
    """头顶秃了，两边一圈。"""
    for a in range(78, 290, 15):
        h.lock([(a, 24, 1.03), (a, 10, 1.09), (a, -6, 1.09), (a, -26, 1.04)], .15, root=.7)
    for s in (1, -1):
        h.lock([(s * 72, 20, 1.03), (s * 76, 6, 1.07), (s * 78, -8, 1.06), (s * 76, -20, 1.02)], .11)
