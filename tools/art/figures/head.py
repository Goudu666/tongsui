"""孩子和部分街坊的头发：发束、短发、辫子、髻、烫发。主角的头发在 locks.py，脸在 face.py。单位是头半径。"""
import numpy as np

from sdf import V, blob, step, unit

RX, RY, RZ = .885, 1.03, .985


def at(az, el, k=1.0):
    """头皮上的一点：az 0 是正前、正数往他的左边（+X）；el 90 是头顶、0 是头心那一圈。k 是离头皮多远。"""
    a, e = np.radians(az), np.radians(el)
    q = V(np.sin(a) * np.cos(e) * RX, np.sin(e) * RY, np.cos(a) * np.cos(e) * RZ - .04) * k
    # 后颈往里收：耳朵以下头骨是往脖子缩的，头发贴着走，不然后脑像扣了个锅
    q[2] *= 1 - .34 * step(4, -40, el) * step(95, 150, abs((az + 180) % 360 - 180))
    return q


def ring(v):
    """离天使环多远（头半径，正的在环上头）。环绕头一圈：正前低，两侧高，后脑略低。"""
    return v[:, 1] - (.60 - .11 * np.maximum(v[:, 2], 0) - .05 * np.maximum(-v[:, 2], 0))


def ring_to(o, at_=.62):
    """梳到一处扎起来的头发：环是绕着头绳的一圈，离头绳 at_ 远。"""
    o = np.asarray(o, np.float32)
    return lambda v: np.linalg.norm(v - o, axis=1) - at_


class Hair:
    def __init__(s, seed=1):
        s.r = np.random.default_rng(seed)
        s.v, s.n, s.t, s.uv, s.uv2 = [], [], [], [], []
        s.base = 0
        s.ring = ring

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
        prof = np.where(t < belly, root + (1 - root) * np.sin(t / belly * np.pi / 2), np.maximum(np.cos((t - belly) / (1 - belly) * np.pi / 2), 0) ** (0.85 * sharp))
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
        uv2 = np.array(uv2, np.float32)
        uv2[:, 1] = s.ring(np.asarray(v, np.float32)) if callable(s.ring) else (s.ring - np.asarray(uv)[:, 1]) * 1.6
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


def boy_kid(h, crop=False):
    """童年：西瓜头剪坏了一点，刘海大小不齐往一边歪，发旋上翘着两撮。crop：街坊的孩子，推得更短，前头支棱着。"""
    h.cap(hairline(44 if crop else 40, 30 if crop else 26, -8, -30), k=1.05)
    r = range
    if crop:
        h.tufts([(-4, 20, list(r(104, 262, 17)), .8), (16, 26, list(r(84, 280, 19)), .9)], w=.17, flare=1.045, jitter=4)
        h.tufts([(40, 28, list(r(70, 296, 24)), 1.0), (62, 30, list(r(60, 310, 34)), 1.0)], w=.19, flare=1.11, jitter=6)
        for a, e, w in ((-60, 12, .15), (-42, 19, .17), (-22, 14, .20), (0, 21, .18), (20, 15, .20), (42, 20, .16), (60, 12, .15)):
            h.lock([(a * .5, 76, 1.05), (a * .8, 62, 1.15), (a + 3, 38, 1.18), (a + 8, e, 1.14)], w)
        for s in (1, -1):
            h.lock([(s * 72, 36, 1.04), (s * 78, 18, 1.08), (s * 80, 2, 1.06), (s * 78, -8, 1.02)], .13)
        for a in (95, 130, 165, 200, 235, 268):
            h.lock([(a, 86, 1.05), (a, 68, 1.14), (a + 3, 48, 1.14), (a + 6, 28, 1.10)], .20)
        h.lock([(170, 74, 1.10), (150, 74, 1.17), (118, 60, 1.21)], .13)
        return
    # 后头三层：越往下越贴，梢头参差，不是扣着的碗
    h.tufts([(-10, 20, list(r(108, 256, 18)), .85)], w=.18, flare=1.03, jitter=4)
    h.tufts([(12, 32, list(r(96, 268, 21)), 1.0)], w=.19, flare=1.085, jitter=5, curl=6)
    h.tufts([(40, 40, list(r(84, 284, 26)), 1.1)], w=.20, flare=1.13, jitter=6, curl=-7)
    # 刘海：两大一小一组，往他右边歪；眉毛上头豁开一处
    for a, e, w in ((-70, -8, .16), (-50, 6, .20), (-34, 1, .12), (-16, 9, .21), (-1, 4, .11), (15, 13, .19), (33, 3, .20), (47, 9, .12), (62, -2, .19), (76, -14, .15)):
        h.lock([(a * .35 + 6, 78, 1.04), (a * .7 + 5, 58, 1.16), (a * .95 + 3, 32, 1.165), (a * 1.02 - 6, e, 1.11)], w)
    for s in (1, -1):
        h.lock([(s * 80, 32, 1.04), (s * 86, 10, 1.11), (s * 88, -8, 1.09), (s * 82, -24, 1.04)], .16)
        h.lock([(s * 86, 40, 1.05), (s * 98, 18, 1.12), (s * 106, 2, 1.11), (s * 114, -12, 1.12)], .15)
    # 头顶往后披的几大绺，把前头和后脑接成一个圆
    for a, w in ((92, .22), (122, .23), (152, .23), (182, .24), (212, .23), (242, .23), (270, .22)):
        h.lock([(a, 86, 1.06), (a, 68, 1.165), (a + 3, 46, 1.165), (a + 6, 22, 1.12)], w)
    h.lock([(176, 72, 1.09), (168, 78, 1.20), (120, 74, 1.30)], .115, belly=.35)
    h.lock([(190, 70, 1.09), (205, 72, 1.18), (232, 62, 1.25)], .085, belly=.35)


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
    if kid:
        # 孩子的刘海厚一点，底下再垫一层
        for a, e, w in ((-44, 3, .17), (-24, 9, .19), (-6, 5, .15), (12, 10, .19), (31, 4, .18), (50, 6, .15)):
            h.lock([(a * .4 + p * .5, 76, 1.03), (a * .75, 56, 1.12), (a, 30, 1.13), (a, e, 1.08)], w, tone=.45)
    for s in (1, -1):
        h.lock([(s * 58, 50, 1.05), (s * 70, 22, 1.16), (s * 72, -14, 1.12), (s * 64, side_len, 1.10)], .15)
        h.lock([(s * 72, 44, 1.05), (s * 84, 16, 1.15), (s * 86, -16, 1.12), (s * 80, side_len * .72, 1.08)], .15)


def pulled(h, to, w=.13, front=False):
    """往后脑一点收拢的底发（扎起来的头发）。to 是扎的位置 (az, el)。front：额前也梳上去，没有刘海。"""
    line = hairline(37, 27, -6, -34)
    h.cap(line, k=1.0)
    keep, h.ring = h.ring, ring_to(at(*to, 1.08), .70)
    # 从发际线一圈往扎头的地方梳：前头的从额头上起，靠下的从后颈起，一束挨一束，长短错开
    for i, a in enumerate(np.arange(4, 180, 9.5)):
        for s in (1, -1):
            e = line(a) - 1
            up = 1.12 + .02 * np.sin(i * 2.3 + s) if a < 70 else 1.09
            h.over((s * a, e), to, w * (1.05 if a < 70 else .95), (1.015, up - .02, up, 1.11, 1.09), rings=13, tone=.22 + .7 * ((i * 5 + (s > 0) * 3) % 9) / 9, root=.30, belly=.42)
    # 上头再压几束宽的，把缝盖住
    for a in (-48, -25, 0, 25, 48, 80, -80, 112, -112):
        h.over((a, line(a) + 16), to, w * 1.35, (1.07, 1.125, 1.13, 1.12, 1.09), rings=13, tone=.5 + .1 * np.sin(a))
    h.ring = keep


def twin(h, sd=118, el=24):
    """中间一道分缝，两边各收到一个羊角辫。发丝从分缝平着拢过去，不打旋；亮带跟着绕头绳。"""
    h.cap(hairline(40, 28, -12, -36), k=1.075)
    keep = h.ring
    for s in (1, -1):
        to = (s * sd, el)
        h.ring = ring_to(at(*to, 1.08), .50)
        # 后脑：从中缝一层挨一层往斜上方拢
        for i, e in enumerate((-30, -16, -2, 13, 28, 43, 58, 72)):
            h.over((s * 178, e), to, .15, (1.075, 1.115 + .012 * (i % 2), 1.13, 1.12), root=.7)
        # 头顶和两鬓
        for a, e in ((60, 84), (28, 74), (40, 60), (52, 46), (66, 30), (80, 12), (94, -4), (110, -18), (130, -30)):
            h.over((s * a, e), to, .15, (1.06, 1.12, 1.14, 1.12), root=.7)
    h.ring = keep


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
    n0 = blob_mesh(o + V(0, 0, r * .30), V(r * .80, r * .76, r * .42))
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
    return o + d * r, d, np.array(f), np.stack([np.zeros(len(d)), np.full(len(d), .4)], 1), np.stack([np.full(len(d), .45), np.zeros(len(d))], 1)


def bob(h, low=-34, puff=1.0):
    """齐耳短发：两边往里扣。"""
    h.cap(hairline(44, 32, -10, -38))
    h.tufts([(50, 44, list(range(78, 290, 26)), 1.2)], w=.21, flare=1.13)
    for a in range(78, 290, 17):
        s = 1 if a < 180 else -1
        h.lock([(a, 42, 1.05), (a, 14, 1.17 * puff), (a - s * 2, -14, 1.17 * puff), (a - s * 8, low + h.r.uniform(-5, 5), 1.05)], .19, root=.7, belly=.6)


def perm(h):
    """烫过的卷：一个个小圈，圈口朝外，越靠下越松。"""
    h.cap(hairline(42, 32, -4, -30), k=1.03)
    n = 0
    for el, k, r in ((80, 5, .15), (60, 10, .16), (42, 13, .165), (22, 14, .17), (2, 13, .175), (-16, 9, .165)):
        for i in range(k):
            a = i / k * 360 + (n * 47) % 31
            q = ((a + 180) % 360) - 180
            if (el < 40 and abs(q) < (58 if el > 10 else 80)) or (el < 0 and abs(q) < 98):
                continue
            o = at(a, el + h.r.uniform(-4, 4), 1.10)
            out = unit(o)
            e1 = unit(np.cross(out, V(0, 1, .2)))
            e2 = np.cross(out, e1)
            s0, turn = h.r.uniform(0, 6.28), (1 if i % 2 else -1)
            rr = r * h.r.uniform(.85, 1.15)
            pts = [o + (e1 * np.cos(s0 + turn * b) + e2 * np.sin(s0 + turn * b)) * rr * (1 - .10 * b / 5) + out * .07 * np.sin(b * .6) for b in np.linspace(0, 5.4, 7)]
            h.lock([p.astype(np.float32) for p in pts], rr * .62, th=rr * .55, root=.55, belly=.45, up=out, free=True, rings=12, tone=h.r.uniform(.32, .95))
        n += 1


def bald_sides(h):
    """头顶秃了，两边一圈：短，从鬓角往后梳，一层压一层。"""
    h.cap(lambda az: float(np.interp(abs(az), [0, 78, 84, 180], [60, 60, -6, -30])), k=1.02)
    for s in (1, -1):
        for e, ln, k, w, st in ((30, 34, 1.085, .105, 13), (10, 30, 1.075, .10, 12), (-8, 28, 1.06, .095, 12)):
            for a in range(84, 182, st):
                a = a + h.r.uniform(-3, 3)
                l2 = ln * h.r.uniform(.85, 1.15)
                h.lock([(s * a, e + 6, 1.03), (s * (a + 4), e - l2 * .3, k), (s * (a + 9), e - l2 * .7, k - .01), (s * (a + 13), e - l2, k - .045)], w, th=w * .28, tone=h.r.uniform(.25, .75), root=.8, belly=.5, rings=8)
        h.lock([(s * 76, 22, 1.03), (s * 78, 6, 1.06), (s * 79, -8, 1.05), (s * 77, -20, 1.01)], .085)
