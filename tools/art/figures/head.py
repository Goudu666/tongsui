"""头、耳朵、头发、帽子、眼镜。单位都是头半径，原点在头心；这几块不蒙皮，整个挂在头这一节上。"""
import numpy as np

import sdf
from sdf import Loft, V, blob, cone, smax, smin, step, unit

# 每行：高, 半宽, 前, 后
FACE = {
    # 正面轮廓：颧骨最宽，颧骨到嘴角一段收得快，下颌角在嘴的高度，再收到一个小下巴。
    "man": [(-1.01, .085, .70, .44), (-.965, .165, .785, .30), (-.88, .295, .825, .10), (-.75, .455, .825, -.12), (-.60, .600, .815, -.32), (-.43, .710, .805, -.52), (-.24, .785, .81, -.70), (.0, .825, .83, -.86), (.25, .845, .865, -.95), (.50, .755, .80, -.87), (.70, .62, .655, -.73), (.87, .42, .41, -.50), (.96, .20, .17, -.26), (.985, .06, .03, -.12)],
    "girl": [(-.965, .065, .70, .46), (-.925, .14, .775, .34), (-.85, .275, .81, .14), (-.72, .465, .81, -.10), (-.57, .630, .80, -.32), (-.42, .745, .80, -.52), (-.24, .812, .805, -.70), (.0, .835, .83, -.86), (.25, .85, .865, -.95), (.50, .755, .80, -.87), (.70, .62, .655, -.73), (.87, .42, .41, -.50), (.96, .20, .17, -.26), (.985, .06, .03, -.12)],
    "kid": [(-.88, .085, .68, .40), (-.84, .20, .755, .24), (-.76, .37, .80, .02), (-.63, .585, .81, -.22), (-.47, .755, .815, -.44), (-.27, .86, .82, -.66), (-.02, .885, .84, -.84), (.22, .885, .87, -.95), (.45, .79, .82, -.90), (.68, .645, .67, -.745), (.86, .44, .43, -.52), (.96, .20, .17, -.26), (.985, .06, .03, -.12)],
    "old": [(-.965, .13, .70, .40), (-.925, .245, .80, .26), (-.85, .395, .835, .08), (-.73, .540, .825, -.12), (-.59, .655, .80, -.32), (-.43, .725, .795, -.52), (-.24, .775, .81, -.70), (.0, .825, .83, -.86), (.25, .845, .865, -.95), (.50, .755, .80, -.87), (.70, .62, .655, -.73), (.87, .42, .41, -.50), (.96, .20, .17, -.26), (.985, .06, .03, -.12)],
}


def face(kind, girl, jaw=1.0):
    """kind 是哪一档头型，jaw 小于 1 下半张脸收窄。"""
    rows = []
    for y, w, f, b in FACE[kind]:
        k = 1 + (jaw - 1) * step(-0.2, -0.75, y) if jaw != 1 else 1
        rows.append([y, w * k, (f - b) / 2, (f - b) / 2, 0, (f + b) / 2, 2.15 if -.5 < y < .25 else 2.0])
    skull = Loft(rows, rnd=0.05)
    old, kid = kind == "old", kind == "kid"
    # 鼻子：鼻梁从两眼中间起，鼻尖往上翘；侧面看额头、鼻根、鼻尖、人中、嘴唇、下巴是一条有起伏的线
    if kid:
        nose = cone(V(0, -.26, .80), V(0, -.405, .895), .03, .042)
    elif girl:
        nose = cone(V(0, -.12, .80), V(0, -.395, .955), .028, .036)
    else:
        nose = cone(V(0, -.05, .815), V(0, -.40, .985), .034, .045 if not old else .062)
    base = blob(V(0, -.435, .845), V(.085, .035, .075))
    adds = [(nose, .11), (base, .07)]
    # 眉弓、颧骨往外，眼窝往里：四分之三侧面那条远边的轮廓全靠这几处
    for s in (1, -1):
        if not kid:
            adds.append((blob(V(s * .35, .09, .66), V(.30, .09, .15)), .14))
        adds.append((blob(V(s * .43, -.37, .53), V(.20, .16, .19)) if not old else blob(V(s * .47, -.31, .53), V(.19, .11, .20)), .20))
    sock = [blob(V(s * .45, -.15, .96), V(.30, .155, .20)) for s in (1, -1)]
    lip = blob(V(0, -.635, .765), V(.17, .055, .085))
    low = blob(V(0, -.70, .755), V(.13, .045, .08))
    dent = blob(V(0, -.775, .90), V(.22, .05, .085))
    chin = blob(V(0, -.90 if not kid else -.80, .735), V(.13, .095, .115))
    ears = [_ear(s) for s in (1, -1)]
    dip = [blob(V(s * .55, -.60, .66), V(.16, .18, .15)) for s in (1, -1)] if old else []

    def f(P):
        d = skull(P)
        for q, k in adds:
            d = smin(d, q(P), k)
        for q in sock:
            d = smax(d, -q(P), .11)
        for q in dip:
            d = smax(d, -q(P), .16)
        d = smin(d, lip(P), .07)
        d = smin(d, low(P), .07)
        d = smin(d, chin(P), .10)
        d = smax(d, -dent(P), .10)
        for q in ears:
            d = smin(d, q(P), .03)
        return d

    def soft(P):
        d = skull(P)
        for q in ears:
            d = smin(d, q(P), .03)
        return d
    v, t, n = sdf.mesh(f, V(-1.1, -1.1, -1.1), V(1.1, 1.1, 1.12), 0.028, 3400)
    # 明暗用圆润的头骨法线（法线传递），五官只留两成：脸上只要大块的影，不要碎影
    ns, _ = sdf.grad(soft, v, 0.05)
    n = unit(ns * 0.80 + n * 0.20)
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
    q = V(np.sin(a) * np.cos(e) * RX, np.sin(e) * RY, np.cos(a) * np.cos(e) * RZ - .04) * k
    # 后颈往里收：耳朵以下头骨是往脖子缩的，头发贴着走，不然后脑像扣了个锅
    q[2] *= 1 - .34 * step(4, -40, el) * step(95, 150, abs((az + 180) % 360 - 180))
    return q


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
    """小满：先定大形（头顶蓬、两鬓和后颈收紧），再分中束，最后几绺小的打破边缘。
    分在左边，刘海往右斜切下来，一绺挡在两眼中间；耳朵露出来一半。"""
    h.cap(hairline(nape=-32))
    # 大形：后脑三层，越往上越蓬，越往下越贴
    h.tufts([(-6, 24 * long, list(range(112, 252, 23)), .95)], w=.18, flare=1.035, jitter=4)
    h.tufts([(17, 32, list(range(100, 262, 27)), 1.05)], w=.20, flare=1.10 * spike, curl=8)
    h.tufts([(42, 36, list(range(92, 272, 30)), 1.15)], w=.21, flare=1.18 * spike, curl=-9)
    # 两鬓：贴着脸往下，耳朵前一绺尖的，耳朵上头往后带
    for s in (1, -1):
        h.lock([(s * 66, 42, 1.05), (s * 74, 20, 1.10), (s * 77, 0, 1.06), (s * 73, -24 * long, 1.01)], .13)
        h.lock([(s * 74, 44, 1.05), (s * 88, 24, 1.12), (s * 100, 8, 1.09), (s * 112, -6 * long, 1.06)], .19)
        h.lock([(s * 58, 52, 1.05), (s * 72, 36, 1.15), (s * 86, 20, 1.13), (s * 100, 4 * long, 1.12 * spike)], .20)
    # 刘海：从分缝往右甩，大小相间
    p = part
    h.lock([(p, 78, 1.04), (p - 26, 62, 1.21), (p - 58, 38, 1.20), (p - 82, 12, 1.14)], .25)
    h.lock([(p, 76, 1.04), (p - 16, 57, 1.22), (p - 42, 28, 1.20), (p - 56, -8, 1.12)], .20)
    h.lock([(p + 1, 74, 1.05), (p - 8, 55, 1.22), (p - 26, 26, 1.19), (p - 33, -14, 1.12)], .17)
    h.lock([(p + 2, 72, 1.05), (p - 1, 52, 1.21), (p - 12, 26, 1.18), (p - 14, 2, 1.13)], .11)
    h.lock([(p + 4, 75, 1.04), (p + 14, 56, 1.19), (p + 23, 32, 1.17), (p + 16, 10, 1.12)], .15)
    h.lock([(p + 6, 77, 1.04), (p + 26, 58, 1.19), (p + 42, 32, 1.17), (p + 42, -2, 1.10)], .20)
    # 头顶：几大绺从发旋往后、往右翻，叠出高度
    for a0, a1, e1, k1, w in ((30, 98, 52, 1.19, .25), (0, 140, 52, 1.21, .27), (-40, 185, 50, 1.22, .28), (-70, 232, 50, 1.21, .27), (-60, -88, 48, 1.18, .25)):
        h.lock([(a0, 82, 1.06), ((a0 + a1) / 2 if abs(a1 - a0) < 120 else a1, 84, 1.17), (a1, 68, 1.21), (a1, e1 - 18, k1 * (.98 + .02 * spike))], w, belly=.45)
    # 小的：发旋那儿翘起来两绺，短、宽、收尖
    h.lock([(170, 74, 1.12), (135, 66, 1.23), (112, 46, 1.27 * spike)], .17)
    h.lock([(200, 74, 1.12), (228, 62, 1.23), (244, 42, 1.27 * spike)], .18)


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
        h.over((s * 66, 36), (s * 150, 14), .18, (1.04, 1.08, 1.09, 1.05))
        h.over((s * 74, 22), (s * 142, -2), .17, (1.03, 1.05, 1.07, 1.04))
        h.over((s * 82, 8), (s * 138, -16), .15, (1.02, 1.04, 1.05, 1.02))
        h.lock([(s * 78, 12, 1.03), (s * 80, 0, 1.04), (s * 80, -10, 1.03), (s * 78, -18, 1.01)], .09)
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
    """头顶秃了，两边一圈：短，往后梳，一层压一层。"""
    h.cap(lambda az: float(np.interp(abs(az), [0, 78, 84, 180], [60, 60, -6, -30])), k=1.03)
    for a in range(80, 182, 14):
        for s in (1, -1):
            for e, l in ((26, 0), (8, 8), (-8, 14)):
                if a > 175 and s < 0:
                    continue
                h.over((s * a, e), (s * min(a + 34, 182), e - 20 + l * .3), .17, (1.05, 1.10, 1.10, 1.03), belly=.4)
    for s in (1, -1):
        h.lock([(s * 74, 20, 1.03), (s * 78, 6, 1.07), (s * 80, -6, 1.06), (s * 80, -16, 1.02)], .10)
