"""梳头：在头皮上种根、顺着梳理的方向一步步长出来，再铺成发片（hair cards）。换一个头不用重做，
只要给头的网格、头心和头半径。发丝贴图见 strands.py，着色见 client/shaders/3d/hair_card.gdshader。

坐标：头心是原点，+Z 朝前、+Y 朝上、+X 是他的左手边，单位是头半径（头骨半宽那么大）。
az 0 是正前、正数往左手边；el 90 是头顶。
分层（从里到外）：cap 贴头皮的底和发际线、full 实的铺大形、mid 分绺、thin 打散、fly 飞丝、baby 发际线的碎发。
"""
import numpy as np
from scipy.ndimage import gaussian_filter, median_filter
from scipy.spatial import cKDTree

import strands


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


def ss(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def ball(az, el):
    a, e = np.radians(az), np.radians(el)
    return np.stack([np.sin(a) * np.cos(e), np.sin(e), np.cos(a) * np.cos(e)], -1)


def azel(p):
    d = unit(p)
    return np.degrees(np.arctan2(d[..., 0], d[..., 2])), np.degrees(np.arcsin(np.clip(d[..., 1], -1, 1)))


class Scalp:
    """头和身子的碰撞体。头是一张「往各个方向走多远碰到皮」的图，耳朵用中值滤掉；肩背用最近点。"""

    def __init__(s, v, t, body=None):
        from mathutils.bvhtree import BVHTree
        bvh = BVHTree.FromPolygons([tuple(x) for x in v.tolist()], [tuple(x) for x in t.tolist()])
        s.az, s.el = np.arange(-180, 180, 3.0), np.arange(-90, 91, 3.0)
        A, E = np.meshgrid(s.az, s.el, indexing="ij")
        D = ball(A, E)
        r = np.full(A.shape, np.nan)
        for i in np.ndindex(A.shape):
            d = D[i]
            hit = bvh.ray_cast(tuple(d * 4), tuple(-d))
            if hit[0] is not None and hit[3] < 4:
                r[i] = 4 - hit[3]
        for k in range(r.shape[1]):  # 脖子底下打不到的，用同一圈的平均补
            row = r[:, k]
            row[np.isnan(row)] = np.nanmean(row) if np.isfinite(row).any() else .6
        ear = median_filter(np.concatenate([r[-6:], r, r[:6]]), (11, 11), mode="nearest")[6:-6]
        side = (np.abs(np.abs(A) - 95) < 32) & (np.abs(E + 6) < 34)
        r = np.where(side, np.minimum(r, ear + .01), r)
        s.r = gaussian_filter(r, (1.0, 1.0), mode=("wrap", "nearest"))
        s.body = None
        if body is not None:
            s.body = (cKDTree(body[0]), np.asarray(body[0]), np.asarray(body[1]))

    def rad(s, p):
        a, e = azel(p)
        i, k = ((a + 180) / 3) % len(s.az), np.clip((e + 90) / 3, 0, len(s.el) - 1.001)
        i0, k0 = np.floor(i).astype(int), np.floor(k).astype(int)
        f, g = i - i0, k - k0
        i1 = (i0 + 1) % len(s.az)
        i0 %= len(s.az)
        return (s.r[i0, k0] * (1 - f) + s.r[i1, k0] * f) * (1 - g) + (s.r[i0, k0 + 1] * (1 - f) + s.r[i1, k0 + 1] * f) * g

    def on(s, az, el, off=0.0):
        d = ball(np.asarray(az, float), np.asarray(el, float))
        return d * (s.rad(d) + off)[..., None]

    def normal(s, p):
        """头皮朝外的方向。"""
        a, e = azel(p)
        e = np.clip(e, -86, 86)
        h = 3.0
        u = s.on(a + h, e) - s.on(a - h, e)
        w = s.on(a, e + h) - s.on(a, e - h)
        n = unit(np.cross(w, u))
        n *= np.sign((n * unit(p)).sum(-1, keepdims=True))
        return unit(n + unit(p) * .35)

    def push(s, p, off):
        """钻进头皮、肩膀的推出来。off 是要离开多远。"""
        d = np.linalg.norm(p, axis=-1)
        need = s.rad(p) + off
        head = p[..., 1] > -1.05  # 下巴以下交给身子
        p = np.where(((d < need) & head)[..., None], unit(p) * need[..., None], p)
        if s.body is not None:
            m = p[..., 1] < -.55
            if m.any():
                dist, i = s.body[0].query(p[m], workers=-1)
                n = s.body[2][i]
                h = ((p[m] - s.body[1][i]) * n).sum(-1)
                lift = np.clip(off[m] - h, 0, .6) * (dist < .8)
                p[m] = p[m] + n * lift[:, None]
        return p


class Groom:
    def __init__(s, scalp, line, seed=1):
        s.sc, s.line = scalp, line
        s.r = np.random.default_rng(seed)
        s.parts = []

    # —— 种根
    def roots(s, n, keep=None, tries=14, low=0.0):
        """头皮上匀着撒 n 个根（最远点取样，不扎堆）。keep(az, el) 圈范围；low 比发际线再往上让几度。"""
        q = s.r.normal(size=(n * tries, 3))
        a, e = azel(q)
        ok = e > s.line(a) + low
        if keep is not None:
            ok &= keep(a, e)
        a, e = a[ok], e[ok]
        p = s.sc.on(a, e)
        if len(p) <= n:
            return a, e
        got = [0]
        d = np.linalg.norm(p - p[0], axis=1)
        for _ in range(n - 1):
            i = int(d.argmax())
            got.append(i)
            d = np.minimum(d, np.linalg.norm(p - p[i], axis=1))
        return a[got], e[got]

    # —— 长出来
    def grow(s, az, el, dirs, length, off, rise, lift=.25, stiff=.6, steps=16, down=None, bend=None, sag=1.0, cling=0.0, frame=0.0):
        """一步步长。dirs 是出根的方向（会压到贴着头皮）；off 离头皮最少多远，rise 走得越远垫得越高（底下压着别的头发）；
        lift 根部立起来多少；stiff 越大越晚往下掉；bend(t, p, d) 给每一步再添一点方向；
        cling 贴着头皮走（翘出去的往回收几成）；frame 不许落在脸上：离正脸这么多度以内的往两边让。"""
        N = len(az)
        length, off, rise = [np.broadcast_to(np.asarray(x, float), (N,)).copy() for x in (length, off, rise)]
        lift = np.broadcast_to(np.asarray(lift, float), (N,))
        stiff = np.broadcast_to(np.asarray(stiff, float), (N,))
        cling = np.broadcast_to(np.asarray(cling, float), (N,))
        p = s.sc.on(az, el, -.015)
        n = s.sc.normal(p)
        d = unit(dirs - n * (dirs * n).sum(-1, keepdims=True))
        d = unit(d + n * lift[:, None])
        G = unit(np.broadcast_to(np.array([0, -1.0, 0]) if down is None else np.asarray(down, float), (N, 3)))
        P = [p]
        h = length / (steps - 1)
        gone = np.zeros(N)
        for k in range(1, steps):
            t = k / (steps - 1)
            gone += h
            pull = 1 - np.exp(-h * sag * (.35 + gone * 1.6) / np.maximum(stiff, .05))
            d = unit(d * (1 - pull)[:, None] + G * pull[:, None])
            if bend is not None:
                d = unit(d + bend(t, p, d) * h[:, None])
            q = p + d * h[:, None]
            need = off + rise * (1 - np.exp(-gone * 1.8))
            over = np.linalg.norm(q, axis=-1) - s.sc.rad(q) - need
            q = q - unit(q) * (np.clip(over, 0, .5) * cling * ss(.1, .5, np.full(N, t)) * (q[:, 1] > -.9))[:, None]
            if frame:
                a, e = azel(q)
                k = np.clip(frame - np.abs(a), 0, 40) * (e < s.line(a) - 4) * (q[:, 1] > -1.5)
                turn = np.radians(np.where(a >= 0, 1, -1) * np.minimum(k, np.degrees(h) * .8))
                q = np.stack([q[:, 0] * np.cos(turn) + q[:, 2] * np.sin(turn), q[:, 1], q[:, 2] * np.cos(turn) - q[:, 0] * np.sin(turn)], -1)
            q = s.sc.push(q, np.maximum(need, .042) * ss(0, .16, gone))
            d = unit(q - p)
            p = q
            P.append(p)
        P = np.stack(P, 1)
        # 顺一遍，推出来的硬拐变圆
        for _ in range(2):
            P[:, 1:-1] = P[:, 1:-1] * .5 + (P[:, :-2] + P[:, 2:]) * .25
        # 顺过以后弯的地方会往里缩，钻到皮底下去，再推出来一次（多让一点，片和片之间是直的）
        for k in range(2, steps):
            P[:, k] = s.sc.push(P[:, k], np.maximum(off, .020) + .012)
        return P

    def along(s, pts, steps=11, mess=.0):
        """照着领路的几个点梳（guide hair）：pts 是 [(az, el, off), ...]，每一项都可以是 N 个数；中间走顺滑的曲线。"""
        from scipy.interpolate import PchipInterpolator
        N = max(np.size(x) for q in pts for x in q)
        K = np.stack([s.sc.on(np.broadcast_to(np.asarray(a, float), (N,)), np.broadcast_to(np.asarray(e, float), (N,)), np.broadcast_to(np.asarray(o, float), (N,))) for a, e, o in pts], 1)
        if mess:
            K[:, 1:] += s.r.normal(0, mess, K[:, 1:].shape) * np.linspace(.4, 1, len(pts) - 1)[None, :, None]
        seg = np.linalg.norm(np.diff(K, axis=1), axis=-1).mean(0)
        u = np.concatenate([[0], np.cumsum(seg)]) / seg.sum()
        P = PchipInterpolator(u, K, axis=1)(np.linspace(0, 1, 33))
        for _ in range(6):
            P[:, 1:-1] = P[:, 1:-1] * .5 + (P[:, :-2] + P[:, 2:]) * .25
        P = P[:, np.round(np.linspace(0, 32, steps)).astype(int)]
        q = P[:, 1:].reshape(-1, 3)
        P[:, 1:] = s.sc.push(q, np.full(len(q), .045)).reshape(N, steps - 1, 3)
        return P

    def clump(s, P, lead, amount=.5, start=.25):
        """往领头的那几根收：发梢自然成一绺一绺的。"""
        L = P[lead]
        _, i = cKDTree(L[:, 0]).query(P[:, 0])
        t = np.linspace(0, 1, P.shape[1])
        k = (np.clip((t - start) / (1 - start), 0, 1) ** 1.3)[None, :, None] * np.broadcast_to(np.asarray(amount, float), (len(P),))[:, None, None]
        return P * (1 - k) + L[i] * k

    # —— 铺成片
    def cards(s, P, width, kind, roll=.2, arch=.16, cols=None, v=(0.0, 1.0), taper=.35, layer=.5, ao=1.0, body=None):
        """一根一片。width 半宽；roll 顺着发丝拧多少（弧度，打乱）；arch 中间拱起来多少；v 取贴图的哪一段。"""
        N, S = P.shape[:2]
        cols = cols or (3 if kind == "full" else 2)
        width = np.broadcast_to(np.asarray(width, float), (N,))
        P = P.copy()
        for k in range(1, S):  # 收绺以后可能又钻回皮底下，铺之前最后推一次
            P[:, k] = s.sc.push(P[:, k], (.042 if layer > .1 else .018) + width * .10)
        t = np.linspace(0, 1, S)
        tg = unit(np.gradient(P, axis=1))
        nr = s.sc.normal(P.reshape(-1, 3)).reshape(P.shape)
        if body is not None:  # 垂到肩膀以下就不听头皮的了：片朝外
            k = ss(.7, 1.3, -P[..., 1])[..., None]
            flat = unit(P * np.array([1, 0, 1]) + np.array([0, 0, .15]))
            nr = unit(nr * (1 - k) + flat * k)
        side = unit(np.cross(tg, nr))
        out = unit(np.cross(side, tg))
        a = s.r.normal(0, roll, (N, 1, 1)) * (0.4 + .6 * t[None, :, None])
        sd = side * np.cos(a) + out * np.sin(a)
        up = out * np.cos(a) - side * np.sin(a)
        prof = np.clip(.62 + .38 * ss(0, .22, t), 0, 1) * (1 - taper * ss(.45, 1, t))
        x = np.linspace(-1, 1, cols)
        V = P[:, :, None] + sd[:, :, None] * (x[None, None, :, None] * width[:, None, None, None] * prof[None, :, None, None])
        V = V + up[:, :, None] * ((1 - x ** 2)[None, None, :, None] * arch * width[:, None, None, None] * prof[None, :, None, None])
        nn = unit(nr[:, :, None] * .62 + up[:, :, None] * .38 + sd[:, :, None] * (x * .30)[None, None, :, None])
        lanes = np.array(strands.of(kind))
        pick = lanes[s.r.integers(0, len(lanes), N)]
        flip = s.r.random(N) < .5
        u0, u1 = np.where(flip, pick[:, 1], pick[:, 0]), np.where(flip, pick[:, 0], pick[:, 1])
        U = u0[:, None, None] + (u1 - u0)[:, None, None] * ((x + 1) / 2)[None, None]
        U = np.broadcast_to(U, (N, S, cols))
        v0, v1 = np.broadcast_to(v[0], (N,)), np.broadcast_to(v[1], (N,))
        W = (v0[:, None] + (v1 - v0)[:, None] * t[None]) * (strands.LOW - .012) + .004
        W = np.broadcast_to(W[:, :, None], (N, S, cols))
        i = np.arange(S - 1)[:, None] * cols + np.arange(cols - 1)[None]
        q = np.stack([i, i + 1, i + cols + 1, i + cols], -1).reshape(-1, 4)
        f = np.vstack([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
        f = (f[None] + (np.arange(N) * S * cols)[:, None, None]).reshape(-1, 3)
        rnd = np.broadcast_to(s.r.random(N)[:, None, None], (N, S, cols))
        long = np.broadcast_to(np.cumsum(np.concatenate([np.zeros((N, 1)), np.linalg.norm(np.diff(P, axis=1), axis=-1)], 1), 1)[:, :, None], (N, S, cols))
        tt = np.broadcast_to(t[None, :, None], (N, S, cols))
        T = np.broadcast_to(tg[:, :, None], V.shape)
        s.parts.append(dict(v=V.reshape(-1, 3), n=nn.reshape(-1, 3), t=f, tan=T.reshape(-1, 3), uv=np.stack([U, W], -1).reshape(-1, 2),
                            uv2=np.stack([rnd, long], -1).reshape(-1, 2), tt=tt.reshape(-1), layer=np.full(V[..., 0].size, layer), ao=np.full(V[..., 0].size, ao)))

    # —— 贴头皮的底：上头是实的，到发际线换成绒毛
    def cap(s, off=.026, band=9.0, around=22, seam=None):
        """上头借实发片的丝从发旋往四面铺，发际线那一圈换绒毛那条贴图，越往下越稀。seam(az) 可以给分缝留一道浅的头皮。"""
        C = 49
        az = np.linspace(-180, 180, C)
        lo = s.line(az)
        l0, l1 = strands.of("full")[0]
        for up, solid in ((0, True), (.008, False)):
            rows, uv = [], []
            for u in np.linspace(0, 1, 7):
                rows.append(s.sc.on(az, 89.5 + (lo + band * .45 - 89.5) * u, off * (1 - .35 * u) + up))
                uv.append(np.stack([(az + 180) / 360 * around, np.full(C, strands.LOW + .010)], 1) if solid else np.stack([np.where(np.arange(C) % 2, l0, l1), np.full(C, .06 + .40 * u)], 1))
            s._grid(rows, uv, .60 if solid else .90, .0 if solid else .45)
        rows, uv = [], []
        for u in (0, .35, .7, 1.0):
            rows.append(s.sc.on(az, lo + band * .45 - band * u + (1.0 if u == 0 else 0), off * .65 * (1 - u) + .005))
            uv.append(np.stack([(az + 180) / 360 * around, np.full(C, strands.LOW + .010 + (.985 - strands.LOW - .010) * u)], 1))
        s._grid(rows, uv, .85)

    def _grid(s, rows, uv, ao, long=0.0):
        p = np.array(rows)
        R, C = p.shape[:2]
        i = np.arange(R - 1)[:, None] * C + np.arange(C - 1)[None]
        q = np.stack([i, i + C, i + C + 1, i + 1], -1).reshape(-1, 4)
        f = np.vstack([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
        pv = p.reshape(-1, 3)
        s.parts.append(dict(v=pv, n=s.sc.normal(pv), t=f, tan=unit(np.gradient(p, axis=0)).reshape(-1, 3), uv=np.vstack(uv), uv2=np.stack([np.full(len(pv), .5), np.full(len(pv), long)], 1),
                            tt=np.full(len(pv), .25), layer=np.zeros(len(pv)), ao=np.full(len(pv), ao)))

    def done(s):
        """合起来，顺手算每个点被外头的头发盖住多少（画进顶点色，当 AO）。"""
        m = {}
        base = 0
        T = []
        for p in s.parts:
            T.append(p["t"] + base)
            base += len(p["v"])
        for k in ("v", "n", "tan", "uv", "uv2", "tt", "layer", "ao"):
            m[k] = np.concatenate([p[k] for p in s.parts]).astype(np.float32)
        m["t"] = np.vstack(T)
        tree = cKDTree(m["v"])
        near = tree.query_ball_point(m["v"], .16, workers=-1)
        dome = unit(m["n"])
        occ = np.zeros(len(near))
        for i, q in enumerate(near):
            h = (m["v"][q] - m["v"][i]) @ dome[i]
            occ[i] = np.clip((h - .012) / .05, 0, 1).sum() / 26.0
        ao = m["ao"] * (1 - .68 * np.clip(occ, 0, 1))
        m["col"] = np.stack([ao, m["tt"], m["layer"], np.ones(len(ao))], 1).astype(np.float32)
        return m


# —————————————————————————— 发型

def hairline(front=52, temple=34, burn=-8, ear=6, nape=-34):
    """发际线的高度（度）。额头、太阳穴、鬓角、耳朵上头、后颈。"""
    def f(az):
        a = np.abs((np.asarray(az, float) + 180) % 360 - 180)
        return np.interp(a, [0, 22, 42, 54, 63, 74, 93, 103, 119, 130, 146, 180], [front, front + 1, front - 4, temple, temple * .45, burn, burn, ear, ear - 6, nape * .6, nape, nape])
    return f


def away(p, w):
    """从发旋 w 往外的方向。"""
    return unit(p - w)


def fuzz(g, n, comb, lo=.12, hi=.30, band=6, side=88):
    """发际线上的碎发和胎毛（baby hair）：细、短、贴着皮，疏密不齐，头发才像从肉里长出来的。"""
    az, el = g.roots(n, lambda a, e: (e < g.line(a) + band) & (np.abs(a) < side), low=-3)
    P = g.grow(az, el, comb(az, el) + g.r.normal(0, .30, (len(az), 3)), g.r.uniform(lo, hi, len(az)), .010, .02, .30, .5, steps=5)
    g.cards(P, .040, "thin", .5, layer=.6, v=(.45, 1.0))


def boy_young(sc, seed=3):
    """小满二十来岁：偏分的中短发，头顶蓬、两边收，刘海从分缝斜着落到眉毛上头，鬓角到耳朵中间，后颈推短。"""
    g = Groom(sc, hairline(front=50, temple=33, burn=-12, ear=8, nape=-36), seed)
    r = g.r
    g.cap()
    whorl = sc.on(170., 66.)
    part = 26.0  # 分缝在他左边，度

    def comb(az, el):
        p = sc.on(az, el)
        d = away(p, whorl)
        top = ss(18, 48, el) * (1 - ss(60, 118, np.abs(az)))
        sd = np.where(az > part, 1.0, -1.0)
        f = np.stack([sd * .75, np.full(len(p), .10), np.full(len(p), .70)], 1)
        d = d * (1 - top)[:, None] + f * top[:, None]
        k = ss(50, 80, np.abs(az)) * (1 - ss(150, 178, np.abs(az)))
        d = d + np.stack([np.zeros(len(p)), -.55 * k, -.35 * k * (el < 40)], 1)
        return unit(d + r.normal(0, .09, d.shape))

    def length(az, el):
        a = np.abs(az)
        front = np.interp(el, [20, 50, 75, 90], [.70, 1.10, 1.35, 1.35])
        side = np.interp(el, [-12, 5, 25, 45, 75], [.15, .22, .38, .72, 1.25])
        back = np.interp(el, [-36, -20, 0, 25, 50, 75], [.13, .22, .42, .70, .98, 1.25])
        k1, k2 = ss(42, 66, a), ss(95, 130, a)
        return (front * (1 - k1) + side * k1) * (1 - k2) + back * k2

    def layer(n, kind, w, off, rise, lift, roll, k=1.0, keep=None, am=.45, lay=.5, stiff=.62, jit=.12, low=0.0):
        az, el = g.roots(n, keep, low=low)
        L = length(az, el) * k * r.uniform(1 - jit, 1 + jit, len(az))
        top = ss(25, 60, el) * (1 - ss(80, 150, np.abs(az)) * .5)
        P = g.grow(az, el, comb(az, el), L, off * (.35 + .65 * ss(-20, 40, el)), rise * (.08 + .92 * ss(5, 60, el)), lift * (.08 + 1.1 * top), stiff * (.7 + .5 * top), steps=10 if kind != "full" else 9, cling=.75 * (1 - top) + .10,
                   bend=lambda t, p, d: r.normal(0, .30, p.shape))
        P = g.clump(P, r.choice(len(P), max(3, len(P) // 6), False), am)
        g.cards(P, w * (.42 + .58 * ss(.15, .75, L)) * r.uniform(.8, 1.2, len(az)), kind, roll, layer=lay)

    def under(a, e):  # 刘海另外梳，这里让开
        return ~((np.abs(a) < 44) & (e < 66))
    layer(170, "full", .115, .020, .090, .35, .12, lay=.2, k=1.0, am=.30, keep=under)
    layer(130, "full", .095, .040, .150, .65, .25, lay=.5, am=.50, low=6, keep=under)
    layer(150, "mid", .080, .050, .180, .80, .40, lay=.75, am=.60, k=1.04, low=4, keep=under)
    layer(90, "thin", .070, .060, .200, .90, .55, lay=1.0, am=.35, k=1.05, keep=under)
    layer(26, "fly", .065, .060, .200, .80, .7, lay=1.0, am=.0, k=.95, jit=.3, keep=lambda a, e: (e < 66) & under(a, e))
    # 两鬓、后颈：短、贴、往下，一根根压着，推子推过似的
    for n, kind, w in ((90, "mid", .050), (90, "thin", .045)):
        az, el = g.roots(n, lambda a, e: (np.abs(a) > 60) & (e < 14) & (np.abs(np.abs(a) - 106) > 22), low=-2)
        P = g.grow(az, el, comb(az, el) * np.array([.4, 1, 1]) + np.array([0, -.8, -.25]), r.uniform(.16, .30, len(az)), .014, .014, .05, .4, steps=5, cling=.6)
        g.cards(P, w, kind, .25, layer=.6, v=(.25, 1.0))
    # 刘海：从分缝起，先往上拱，再斜着落下来
    for n, kind, w, off, roll, lay in ((60, "full", .095, .0, .15, .5), (56, "mid", .078, .03, .35, .8), (36, "thin", .070, .05, .5, 1.0)):
        big = r.random(n) < .66
        x = np.where(big, r.uniform(-46, part + 4, n), r.uniform(part - 4, 48, n))
        e0 = np.where(np.abs(x) > 34, r.uniform(48, 66, n), r.uniform(51, 74, n))
        go = np.where(big, -1.0, 1.0)
        reach = 5 + np.where(big, 25, 14) * ss(0, 26, np.abs(x - part))
        tip = np.where(big, 15 + 5 * ss(-10, 26, x) - 6 * ss(-20, -46, -np.abs(x)), 12) + r.normal(-2, 5.0, n)
        tip = np.where(np.abs(x + go * reach) > 48, tip - 10, tip)
        o = off + r.uniform(0, .03, n)
        P = g.along([(x, e0, -.01), (x + go * reach * .22, e0 + 3, .11 + o), (x + go * reach * .58, (e0 + tip) / 2 + 9, .145 + o), (x + go * reach * .88, tip + 13, .10 + o * .8), (x + go * reach, tip, .055 + o * .5)], steps=9, mess=.022)
        P = g.clump(P, r.choice(n, max(4, n // 5), False), .55, .35)
        g.cards(P, w * r.uniform(.8, 1.2, n), kind, roll, layer=lay)
    fuzz(g, 80, comb)
    return g.done()


def girl_young(sc, seed=5):
    """阿蘅二十来岁：长到胸口的头发，偏一点的分缝，八字刘海从额头两边弯到颧骨，发梢往里带一个弯。"""
    part = 7.0
    g = Groom(sc, hairline(front=49, temple=37, burn=-4, ear=4, nape=-36), seed)
    r = g.r
    g.cap()
    crown = sc.on(178., 84.)

    def comb(az, el):
        p = sc.on(az, el)
        sd = np.where((az > part) | (p[:, 0] > .12), 1.0, -1.0)
        side = ss(.15, .8, np.abs(p[:, 0]))
        f = np.stack([sd, .10 - 1.3 * side, -.25 - .45 * ss(.1, .7, p[:, 2])], 1)
        b = away(p, crown) + np.array([0, -.4, -.1])
        k = ss(105, 150, np.abs(az))[:, None]
        return unit(f * (1 - k) + b * k + r.normal(0, .05, p.shape))

    def hang(az, amp):
        """往下垂的那一路：带一点弯；到肩膀上，靠前的往胸前走，靠后的往背后走，不在肩头上支棱。"""
        ph = r.uniform(0, 1.2, len(az)) + np.sign(az) * .8
        ahead = np.abs(az) < 74 + r.normal(0, 8, len(az))

        def bend(t, p, d):
            o = unit(p * np.array([1, 0, 1]))
            s1 = np.sin(t * 9 + ph)[:, None]
            k = ss(.25, .6, np.full(len(p), t))[:, None]
            tail = ss(.70, .95, np.full(len(p), t))[:, None]
            a = np.degrees(np.arctan2(p[:, 0], p[:, 2]))
            want = np.where(ahead, 50, 146) * np.sign(np.where(a == 0, 1, a))
            low = ss(-.05, .8, -p[:, 1]) * np.clip((want - a) / 25, -1, 1) * (np.abs(a) > 48) * (np.abs(a) < 146)
            turn = np.stack([p[:, 2], np.zeros(len(p)), -p[:, 0]], 1)
            return o * (s1 * amp * k) - o * tail * .45 + unit(turn) * (low * 1.9)[:, None]
        return bend

    def fall(az, el, d, kind, w, off, rise, lift, roll, end, am, lay, jit=.10, steps=13, amp=.35, taper=.25):
        p = sc.on(az, el)
        L = (p[:, 1] - end) * 1.04 + .55 * ss(20, 80, el) * (1 - np.abs(p[:, 0])).clip(0, 1)
        L *= r.uniform(1 - jit, 1 + jit * .4, len(az))
        P = g.grow(az, el, d, L, off, rise, lift, .42, steps=steps, frame=64, bend=hang(az, amp))
        P = g.clump(P, r.choice(len(P), max(4, len(P) // 7), False), am, .35)
        g.cards(P, w * r.uniform(.8, 1.2, len(az)), kind, roll, layer=lay, body=True, taper=taper)

    def layer(n, kind, w, off, rise, lift, roll, end, keep=None, am=.4, lay=.5, low=0.0, **kw):
        """end：发梢落到多低（头半径，负的）。"""
        az, el = g.roots(n, lambda a, e: ~((np.abs(a) < 32) & (e < 60)) & (True if keep is None else keep(a, e)), low=low)
        fall(az, el, comb(az, el), kind, w, off, rise, lift, roll, end, am, lay, **kw)

    layer(120, "full", .150, .020, .060, .10, .10, -2.85, lay=.2, am=.25)
    layer(90, "full", .130, .035, .095, .28, .18, -3.0, lay=.5, am=.45, low=6)
    layer(100, "mid", .110, .050, .120, .36, .30, -3.05, lay=.75, am=.55, low=6)
    layer(70, "thin", .085, .060, .140, .42, .45, -3.0, lay=1.0, am=.3, low=4, jit=.2)
    layer(24, "fly", .080, .060, .150, .5, .6, -2.6, lay=1.0, am=0, jit=.45, amp=.6, keep=lambda a, e: e < 58)
    # 头顶后头补密，盖住旋心
    for n, kind, w, off, lift, lay in ((26, "full", .125, .030, .30, .5), (30, "mid", .105, .045, .45, .8)):
        layer(n, kind, w, off, .10, lift, .15, -3.0, lambda a, e: (e > 58) & (np.abs(a) > 70), am=.4, lay=lay)
    # 分缝：两边各一排，根挨着根，从前发际线一直到头顶后头
    for sd in (1, -1):
        for n, kind, w, off, lift, lay in ((30, "full", .120, .030, .30, .5), (24, "mid", .100, .050, .45, .8)):
            t = (np.arange(n) + r.uniform(.2, .8, n)) / n
            z = np.cos(t * 1.75 + .90)          # 从额头翻过头顶
            y = np.sin(t * 1.75 + .90)
            q = np.stack([np.full(n, .10 + .012 * sd) * (1 - .7 * t), y, z], 1)
            az, el = azel(q)
            d = np.stack([np.full(n, float(sd)), np.full(n, .15), -.10 - .55 * t], 1)
            fall(np.where(np.abs(az) < 1, sd, az), el, d, kind, w, off, .10, lift, .15, -2.95, .4, lay, steps=14)
    # 八字刘海：根在额头正上头，先往前拱，擦着眉梢往外弯，到颧骨边上往外翘一点
    for sd in (1, -1):
        for n, kind, w, off, roll, lay in ((20, "full", .100, .0, .12, .55), (24, "mid", .080, .02, .3, .8), (18, "thin", .065, .035, .45, 1.0)):
            u = r.random(n)
            a0 = part + sd * (2 + 26 * u)
            e0 = r.uniform(50, 62, n)
            end = r.uniform(-24, -6, n) + 10 * (1 - u)
            o = off + r.uniform(0, .025, n)
            P = g.along([(a0, e0, -.01), (a0 + sd * 4, e0 - 1, .085 + o), (a0 + sd * (12 - 3 * u), 34, .085 + o), (sd * (36 + 12 * u), 14, .055 + o), (sd * (55 + 7 * u), end * .5, .040 + o), (sd * (64 + 7 * u), end - 10, .080 + o)], steps=10, mess=.012)
            P = g.clump(P, r.choice(n, 4, False), .45, .4)
            g.cards(P, w * r.uniform(.8, 1.2, n), kind, roll, layer=lay)
    # 额头中间几缕透的
    n = 9
    a0 = part + r.uniform(-16, 14, n)
    sd = np.sign(a0 - part + .01)
    P = g.along([(a0, r.uniform(50, 55, n), -.01), (a0 + sd * 2, 46, .08), (a0 + sd * 7, 28, .075), (a0 + sd * 13, r.uniform(9, 16, n), .045)], steps=7, mess=.015)
    g.cards(P, .055, "thin", .4, layer=.9)
    fuzz(g, 90, comb)
    return g.done()
