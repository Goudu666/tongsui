"""梳头：在头皮上种根、顺着梳理的方向一步步长出来，再铺成发片（hair cards）。换一个头不用重做，
只要给头的网格、头心和头半径。发丝贴图见 strands.py，着色见 client/shaders/3d/hair_card.gdshader。

坐标：头心是原点，+Z 朝前、+Y 朝上、+X 是他的左手边，单位是头半径（头骨半宽那么大）。
az 0 是正前、正数往左手边；el 90 是头顶。
分层（从里到外）：cap 贴头皮的底和发际线、full 实的铺大形、mid 分绺、thin 打散、fly 飞丝、baby 发际线的碎发。
"""
import os

import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import gaussian_filter, median_filter
from scipy.spatial import cKDTree

import strands


_SHELF = {}


def _shelf():
    if not _SHELF:
        z = np.load(os.path.join(os.path.dirname(os.path.abspath(__file__)), "src/vroid_hair.npz"))
        _SHELF.update(v=z["v"] / 9e4, n=z["n"] / 127.0, uv=z["uv"].astype(float), t=z["t"].astype(int), strand=z["strand"].astype(int))
    return _SHELF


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
        s.bvh = bvh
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

    def skin(s, az, el, off=0.0):
        """正好在皮上（不抹平）。贴着皮的绒毛用这个，不然脖子和鬓角那里会埋进去；耳朵照旧让开。"""
        d = ball(np.asarray(az, float), np.asarray(el, float))
        soft = s.rad(d)
        r = soft.copy()
        for i in np.ndindex(soft.shape):
            hit = s.bvh.ray_cast(tuple(d[i] * 4), tuple(-d[i]))
            if hit[0] is not None:
                r[i] = min(4 - hit[3], soft[i] + .05)
        return d * (np.maximum(r, soft - .05) + off)[..., None]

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
                lift = np.clip(off[m] - h, 0, .30) * (dist < .32)
                p[m] = p[m] + n * lift[:, None]
        return p


class Groom:
    def __init__(s, scalp, line, seed=1):
        s.sc, s.line = scalp, line
        s.r = np.random.default_rng(seed)
        s.parts = []
        s.crowd = 26.0  # 旁边挤着多少个点算全盖住（画 AO 用），借来的发束点密，要放宽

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
    def cards(s, P, width, kind, roll=.2, arch=.16, cols=None, v=(0.0, 1.0), taper=.35, layer=.5, ao=1.0, body=None, out=None, hug=1.0, fat=None, melt=1.0):
        """一根一片。melt 小于 1 根化开得慢；width 半宽；roll 顺着发丝拧多少（弧度，打乱）；arch 中间拱起来多少；v 取贴图的哪一段。"""
        N, S = P.shape[:2]
        cols = cols or (3 if kind == "full" else 2)
        width = np.broadcast_to(np.asarray(width, float), (N,))
        P = P.copy()
        for k in range(1, S) if hug else ():  # 收绺以后可能又钻回皮底下，铺之前最后推一次
            P[:, k] = s.sc.push(P[:, k], (.042 if layer > .1 else .018) + width * .10)
        t = np.linspace(0, 1, S)
        tg = unit(np.gradient(P, axis=1))
        nr = s.sc.normal(P.reshape(-1, 3)).reshape(P.shape) if out is None else out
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
        prof = np.broadcast_to(prof, (N, S)) if fat is None else np.minimum(prof, fat)
        x = np.linspace(-1, 1, cols)
        V = P[:, :, None] + sd[:, :, None] * (x[None, None, :, None] * width[:, None, None, None] * prof[:, :, None, None])
        V = V + up[:, :, None] * ((1 - x ** 2)[None, None, :, None] * arch * width[:, None, None, None] * prof[:, :, None, None])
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
        long = np.broadcast_to(np.cumsum(np.concatenate([np.zeros((N, 1)), np.linalg.norm(np.diff(P, axis=1), axis=-1)], 1), 1)[:, :, None], (N, S, cols)) * melt
        tt = np.broadcast_to(t[None, :, None], (N, S, cols))
        T = np.broadcast_to(tg[:, :, None], V.shape)
        s.parts.append(dict(v=V.reshape(-1, 3), n=nn.reshape(-1, 3), t=f, tan=T.reshape(-1, 3), uv=np.stack([U, W], -1).reshape(-1, 2),
                            uv2=np.stack([rnd, long], -1).reshape(-1, 2), tt=tt.reshape(-1), layer=np.full(V[..., 0].size, layer), ao=np.full(V[..., 0].size, ao)))

    # —— 贴头皮的底：上头是实的，到发际线换成绒毛
    def cap(s, off=.026, band=9.0, around=22):
        """上头借实发片的丝从发旋往四面铺，发际线那一圈换绒毛那条贴图，越往下越稀。band(az) 是这一圈有几度宽：
        额头窄，鬓角和后颈宽，推子推过的那种一点点淡进皮肤里（fade）。"""
        C = 73
        az = np.linspace(-180, 180, C)
        lo = s.line(az)
        band = np.broadcast_to(band(az) if callable(band) else band, (C,))
        l0, l1 = strands.of("full")[0]
        rows, uv = [], []
        for u in np.linspace(0, 1, 9):
            rows.append(s.sc.skin(az, 89.5 + (lo + band * .55 - 89.5) * u, off * (1 - .35 * u) + .008))
            uv.append(np.stack([np.where(np.arange(C) % 2, l0, l1), np.full(C, .06 + .40 * u)], 1))
        s._grid(rows, uv, .90, .45)
        # 实底：到了发际线那一圈慢慢变透，uv2.y 写成负的就是透了几成
        rows, uv, thin = [], [], []
        for u in np.linspace(0, 1, 12):
            rows.append(s.sc.skin(az, 89.5 + (lo + band * .60 - 89.5) * u, off * (1 - .35 * u)))
            thin.append(np.zeros(C))
        for u in np.linspace(0, 1, 7)[1:]:
            rows.append(s.sc.skin(az, lo + band * .60 - band * 1.10 * u, off * .65 * (1 - u) + .006))
            thin.append(np.full(C, -(u ** .65)))
        uv = [np.stack([(az + 180) / 360 * 4, np.full(C, strands.LOW + .010)], 1) for _ in rows]
        s._grid(rows, uv, .70, np.concatenate(thin))
        for k, lift in ((0, .007), (1, .013)):  # 绒毛铺两层，错开，也跟着越往下越透
            rows, uv, thin = [], [], []
            for u in np.linspace(0, 1, 6):
                rows.append(s.sc.skin(az, lo + band * .55 - band * u * (1 - .15 * k) + (1.2 if u == 0 else 0), off * .55 * (1 - u) + lift))
                uv.append(np.stack([(az + 180) / 360 * around * (1 + .3 * k) + .37 * k, np.full(C, strands.LOW + .010 + (.985 - strands.LOW - .010) * u)], 1))
                thin.append(-np.clip(.15 + .30 * k + u * .75, 0, 1) * ss(6, 16, band))
            s._grid(rows, uv, .85, np.concatenate(thin))

    def seam(s, pts, width=.030, off=.036):
        """头缝：分开的地方露一线头皮。pts 是缝经过的 (az, el)，中间那一列的顶点色 a 是 0，着色器在那里换成头皮的颜色，往两边化进发根。"""
        P = s.sc.on(*np.array(pts, float).T, off)
        u = np.linspace(0, 1, 15)
        P = np.stack([np.interp(u, np.linspace(0, 1, len(P)), P[:, c]) for c in range(3)], 1)
        a, e = azel(P)
        P = s.sc.on(a, e, off)
        n = s.sc.normal(P)
        sd = unit(np.cross(unit(np.gradient(P, axis=0)), n))
        w = width * np.sin(np.clip(.12 + u * .95, 0, 1) * np.pi) ** .5
        rows = [P + sd * (w * k)[:, None] - n * abs(k) * .012 for k in (-1, -.4, .4, 1)]
        uv = [np.stack([u * 3 + k, np.full(15, strands.LOW + .010)], 1) for k in range(4)]
        s._grid(rows, uv, .8)
        m = np.zeros((4, 15))
        m[1:3] = np.sin(np.clip(u * 1.02, 0, 1) * np.pi)[None] ** .4
        s.parts[-1]["skin"] = m.reshape(-1)

    # —— 顺着领路的发丝织：整头的大形先定死，所有的发片都长在同一张顺滑的面上
    def loom(s, guides, sd=1):
        """guides：从前往后一排领路的发丝（guide hair），每根是一串点：(az, el, off) 是头上的方位和离头皮多高，
        (x, y, z, 1) 是直接给位置（垂到下巴以下就用这个）。相邻两根之间顺滑地过渡，返回一个能取任意一根的函数。
        sd=-1 照镜子。"""
        K = []
        for g in guides:
            # 分缝边上垫高的那点收一收：两边拱得太高，正面看头顶会裂成两瓣
            g = [p if len(p) == 4 else (p[0], p[1], max(p[2] * (1 - .34 * float(ss(38, 56, p[1]))), .045 if j == 0 else 0)) for j, p in enumerate(g)]
            q = np.array([p[:3] if len(p) == 4 else s.sc.on(*[np.array([x], float) for x in p])[0] for p in g], float)
            d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))])
            K.append(PchipInterpolator(d / d[-1], q, axis=0)(np.linspace(0, 1, 49)))
        K = np.array(K) * np.array([sd, 1, 1])
        for _ in range(10):
            K[:, 1:-1] = K[:, 1:-1] * .5 + (K[:, :-2] + K[:, 2:]) * .25
        S = PchipInterpolator(np.linspace(0, 1, len(K)), K, axis=0)(np.linspace(0, 1, 97))
        T = PchipInterpolator(np.linspace(0, 1, 49), S, axis=1)

        def at(u, t):
            """u (N,)：前后哪一根；t (N, S)：走到几成。"""
            i = np.clip(u, 0, 1) * 96
            i0 = np.minimum(i.astype(int), 95)
            f = (i - i0)[:, None, None]
            k = np.clip(t, 0, 1) * 48
            k0 = np.minimum(k.astype(int), 47)
            g = (k - k0)[..., None]
            n = i0[:, None]
            a = S[n, k0] * (1 - g) + S[n, k0 + 1] * g
            b = S[n + 1, k0] * (1 - g) + S[n + 1, k0 + 1] * g
            return a * (1 - f) + b * f

        def face(u, t):
            """这张面在这里朝哪儿。"""
            h = .02
            a = at(np.clip(u + h, 0, 1), t) - at(np.clip(u - h, 0, 1), t)
            b = at(u, np.clip(t + h, 0, 1)) - at(u, np.clip(t - h, 0, 1))
            n = unit(np.cross(a, b))
            o = at(u, t) * np.array([1, .35, 1])
            return n * np.where((n * o).sum(-1, keepdims=True) < 0, -1, 1)
        return at, face

    def weave(s, field, locks, n, kind, w, up=.0, layer=.5, gather=.6, cut=(.92, 1.0), roll=.12, wave=0.0, curl=0.0, steps=12, span=(0, 1), start=0.0, taper=.3, loose=.0, round_=.55, gap=.04, v=(0.0, 1.0)):
        """在 loom 的面上铺一层发片。locks 是一绺一绺的（见 bundle）：同一绺的片往一处收、一样长、一起弯。
        up 垫高多少；gather 收得多紧；cut 走到几成长（短的在外头就是层次）；curl 发梢往里扣；loose 不听话的程度。"""
        at, face = field
        r = s.r
        u = span[0] + (span[1] - span[0]) * (np.arange(n) + r.uniform(.1, .9, n)) / n
        c = locks["at"]
        k = np.abs(u[:, None] - c[None]).argmin(1)
        wide = locks["wide"][k]
        # 头顶弯得急，段密一点；中间直的省着用；发梢要打弯，再密一点
        x = np.linspace(0, 1, 101)
        q = np.cumsum(1.7 - 1.1 * ss(.25, .50, x) + .7 * ss(.68, .85, x))
        q = np.interp(np.linspace(0, 1, steps), (q - q[0]) / (q[-1] - q[0]), x)[None]
        end = locks["end"][k] * r.uniform(*cut, n)
        t = start + (end[:, None] - start) * q
        g = gather * ss(.12, .95, t)
        uu = u[:, None] + (c[k] - u)[:, None] * g
        P = np.stack([at(uu[:, j], t[:, j:j + 1])[:, 0] for j in range(steps)], 1)
        O = np.stack([face(uu[:, j], t[:, j:j + 1])[:, 0] for j in range(steps)], 1)
        side = unit(np.cross(unit(np.gradient(P, axis=1)), O))
        ph = locks["phase"][k][:, None]
        lift = up + locks["up"][k][:, None] * ss(.10, .55, t)
        free = ss(.55, 1.1, -P[..., 1])  # 垂到下巴以下才有地方往里扣
        d = lift * ss(0, .14, t) + wave * np.sin(t * 9.5 + ph) * ss(.35, .7, t) - curl * ss(.66, 1.0, q) ** 1.6 * locks["curl"][k][:, None] * free
        z = wave * .8 * np.cos(t * 9.5 + ph) * ss(.35, .7, t) + r.normal(0, 1, (n, 1)) * loose * ss(.3, 1, t)
        P = P + O * d[..., None] + side * z[..., None]
        for j in range(1, steps):
            P[:, j] = s.sc.push(P[:, j], np.full(n, gap) + up * .8)
        P[:, 2:-1] = P[:, 2:-1] * .5 + (P[:, 1:-2] + P[:, 3:]) * .25
        for j in range(3, steps):  # 顺过以后脸颊那里又会陷进去一点，再让开
            P[:, j] = s.sc.push(P[:, j], np.full(n, gap) + up * .8)
        # 一绺是圆的：靠边的片朝两边歪，光才分得出一绺一绺
        lean = np.clip((u - c[k]) / wide, -1, 1)[:, None] * ss(.05, .4, t)
        O = unit(O + side * (lean * round_ * locks["turn"])[..., None])
        # 领路的发丝挤在一处的地方（分缝、发旋），片也跟着窄，不然一堆宽片叉在一起
        h = .5 / n * (span[1] - span[0])
        room = np.stack([np.linalg.norm(at(np.clip(u + h, 0, 1), t[:, j:j + 1])[:, 0] - at(np.clip(u - h, 0, 1), t[:, j:j + 1])[:, 0], axis=-1) for j in range(steps)], 1)
        fat = np.clip(.16 + 1.5 * room / w, .16, 1) * (.45 + .55 * ss(0, .14, u))[:, None]  # 最靠脸的那几片窄一点，宽片是平的，会切进脸颊
        s.cards(P, w * r.uniform(.85, 1.15, n), kind, roll, arch=.12, layer=layer, taper=taper, out=O, hug=0, fat=fat, v=v)

    def bundle(s, at, end=1.0, up=.02, jit=.05, turn=1):
        """分绺：at 每一绺的中线在前后哪儿（0 到 1），end 每一绺多长，up 高低错开多少。"""
        at = np.sort(np.asarray(at, float))
        n = len(at)
        gap = np.gradient(at) if n > 1 else np.ones(1)
        return dict(at=at, wide=np.maximum(gap * .5, 1e-3), end=np.clip(np.broadcast_to(end, (n,)) * (1 + s.r.uniform(-jit, jit, n)), .2, 1.0), up=s.r.uniform(-up, up, n),
                    phase=s.r.uniform(0, 1.6, n) + at * 5, curl=s.r.uniform(.6, 1.2, n), turn=turn)

    # —— 成束的头发（hair clump）：先有大束的剪影，再在束上劈小束，最后才撒单根的
    def path(s, pts, steps=15, clear=.05):
        """一束头发的中线。pts 是 (az, el, off) 或者直接给位置的 (x, y, z, 1)，中间走顺滑的曲线。"""
        K = np.array([p[:3] if len(p) == 4 else s.sc.on(*[np.array([x], float) for x in p])[0] for p in pts], float)
        d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(K, axis=0), axis=1))])
        P = PchipInterpolator(d / d[-1], K, axis=0)(np.linspace(0, 1, 61))
        for _ in range(26):
            P[1:-1] = P[1:-1] * .5 + (P[:-2] + P[2:]) * .25
        P[4:] = s.sc.push(P[4:], np.full(57, clear))
        for _ in range(8):
            P[1:-1] = P[1:-1] * .5 + (P[:-2] + P[2:]) * .25
        return P[np.round(np.linspace(0, 60, steps)).astype(int)]

    def lock(s, P, w, thick=.42, root=.45, belly=.42, tip=.80, flick=0.0, lift=0.0, twist=0.0, layer=.5, split=2, spread=.55, stray=2, ao=1.0, cols=5, fine=1.0, face=None, reach=.62):
        """一束：横截面是拱起来的，中间宽、两头收，梢头收成一个尖。w 半宽；thick 拱多高；belly 最宽的地方在几成；tip 小于 1 收得晚、尖得利落。
        flick 梢头往旁边甩多少（正数往左手边），lift 往外翘多少，twist 顺着走拧多少（弧度）。split 上头再劈几条小束（错开长短、梢头岔开），stray 跟着跑出来几根单丝。
        reach 贴图用到几成：贴图后半截的丝是岔开的，用到 .4 梢头还是实的，只照网格收成一个干净的尖。"""
        r = s.r
        S = len(P)
        t = np.linspace(0, 1, S)
        P = P.copy()
        tg = unit(np.gradient(P, axis=0))
        nr = s.sc.normal(P)
        k = ss(.75, 1.35, -P[:, 1])[:, None]
        nr = unit(nr * (1 - k) + unit(P * np.array([1, 0, 1]) + np.array([0, 0, .12])) * k)
        if face is not None:  # 扎起来的那一把、盘的髻：朝外不看头，看它自己的轴
            nr = face
        side = unit(np.cross(tg, nr))
        out = unit(np.cross(side, tg))
        c = (np.clip((t - .45) / .55, 0, 1) ** 2)[:, None]
        P = P + (out * lift - side * flick) * c
        tg = unit(np.gradient(P, axis=0))
        side = unit(np.cross(tg, out))
        out = unit(np.cross(side, tg))
        a = (twist * t)[:, None]
        side, out = side * np.cos(a) + out * np.sin(a), out * np.cos(a) - side * np.sin(a)
        prof = np.where(t < belly, root + (1 - root) * ss(0, belly, t), np.clip((1 - t) / (1 - belly), 0, 1) ** tip)
        prof = np.maximum(prof, .015) * w
        x = np.linspace(-1, 1, cols)
        bow = np.sqrt(1 - .92 * x ** 2)
        V = P[:, None] + side[:, None] * (x[None, :, None] * prof[:, None, None]) + out[:, None] * ((bow[None] - .55) * thick * prof[:, None])[..., None]
        n = unit(out[:, None] * np.sqrt(1 - .72 * x ** 2)[None, :, None] + side[:, None] * (x * .85)[None, :, None])
        lanes = strands.of("full")
        u0, u1 = lanes[r.integers(0, len(lanes))]
        if r.random() < .5:
            u0, u1 = u1, u0
        # 宽的束多取一点贴图，窄的少取，丝的粗细才一样
        m, h = (u0 + u1) / 2, (u1 - u0) / 2 * np.clip(w / .17, .35, 1)
        m += (r.random() - .5) * 2 * (abs(u1 - u0) / 2 - abs(h))
        U = np.broadcast_to(m + h * x[None], (S, cols))
        W = np.broadcast_to((.04 + reach * t[:, None]) * (strands.LOW - .012), (S, cols))
        i = np.arange(S - 1)[:, None] * cols + np.arange(cols - 1)[None]
        q = np.stack([i, i + 1, i + cols + 1, i + cols], -1).reshape(-1, 4)
        long = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=-1))])
        full = lambda y: np.broadcast_to(y, (S, cols)).reshape(-1)
        s.parts.append(dict(v=V.reshape(-1, 3), n=n.reshape(-1, 3), t=np.vstack([q[:, [0, 1, 2]], q[:, [0, 2, 3]]]), tan=np.broadcast_to(tg[:, None], V.shape).reshape(-1, 3),
                            uv=np.stack([U, W], -1).reshape(-1, 2), uv2=np.stack([full(r.random()), full(long[:, None])], -1), tt=full(t[:, None]), layer=full(layer),
                            ao=full(ao * (1 - .55 * np.abs(x[None]) ** 3) * (.72 + .28 * ss(0, .3, t))[:, None])))
        # 劈开的小束：骑在大束的棱上，梢头往两边岔
        for j in range(split):
            o = (j + .5) / split * 2 - 1 + r.uniform(-.2, .2)
            e = r.uniform(.80, 1.04)
            y = np.clip(np.linspace(r.uniform(.04, .16), e, S), 0, 1)
            Q = np.stack([np.interp(y, t, P[:, d]) for d in range(3)], 1)
            sd = np.stack([np.interp(y, t, side[:, d]) for d in range(3)], 1)
            ot = np.stack([np.interp(y, t, out[:, d]) for d in range(3)], 1)
            pr = np.interp(y, t, prof)
            Q = Q + sd * (o * (.45 * pr + spread * w * .8 * np.linspace(0, 1, S) ** 2.2))[:, None] + ot * (thick * (.42 + .10 * (1 - o * o)) * pr + .010)[:, None]
            s.lock(Q, w * r.uniform(.36, .52), thick * .9, .35, .45, tip, 0, 0, twist * .3, min(1.0, layer + .25), 0, 0, 0, 1.0, 3, face=ot if face is not None else None, reach=reach)
        for j in range(stray):  # 碎发贴着自己那一束走，飘远了又淡又细，看着像落在头上的灰
            y = np.clip(np.linspace(r.uniform(.1, .4), r.uniform(.8, 1.0), 9), 0, 1)
            Q = np.stack([np.interp(y, t, P[:, d]) for d in range(3)], 1)
            sd = np.stack([np.interp(y, t, side[:, d]) for d in range(3)], 1)
            ot = np.stack([np.interp(y, t, out[:, d]) for d in range(3)], 1)
            z = np.linspace(0, 1, 9)
            Q = Q + (sd * np.clip(r.uniform(-.7, .7) * w + r.normal(0, .8) * w * z ** 2, -.55 * w * (1 - .5 * z), .55 * w * (1 - .5 * z))[:, None]) + ot * (thick * w * .7 + .018 * fine * z * r.random())[:, None]
            s.cards(Q[None], np.array([.040]), "fly" if r.random() < .4 else "thin", .3, layer=1.0, hug=0, out=ot[None], taper=.6)

    def strokes(s, field, n, w, up=.0, layer=.5, span=(.03, .97), end=(1.0, 1.0), wave=.0, S=14, **kw):
        """照 loom 那张面一束一束铺过去：梳上去的、分到两边的头发都用它。n 几束，up 垫高多少，end 走到几成。同一张面铺两三层，错开半束。"""
        at, face = field
        r = s.r
        for i in range(n):
            u = span[0] + (span[1] - span[0]) * (i + .5 + r.uniform(-.18, .18)) / n
            t = np.linspace(0, r.uniform(*end), S)[None]
            q = np.array([u])
            P, O = at(q, t)[0], face(q, t)[0]
            h = .5 / n * (span[1] - span[0])
            room = np.linalg.norm(at(np.array([min(u + h, 1)]), t)[0] - at(np.array([max(u - h, 0)]), t)[0], axis=-1)
            z = np.linspace(0, 1, S)
            P = P + O * (up * ss(0, .12, z) * (1 + r.uniform(-.25, .25)))[:, None] + unit(np.cross(np.gradient(P, axis=0), O)) * (wave * np.sin(z * 6 + r.uniform(0, 6)) * ss(.1, .5, z))[:, None]
            s.lock(P, float(np.clip(room.max() * w, .05, .34)), face=O, layer=layer, **kw)

    # —— 借来的发束：VRoid 样例头（CC0，见 src/README.md）的一束束网格，拿来改长短、改弯、再劈细
    def borrow(s, ids, bend=None, split=1, stray=1, layer=.5, ao=1.0, thick=.5, cut=None, wide=1.0, spread=.5, blunt=0.0):
        """ids 是 src/vroid_hair.npz 里的第几束。cut(束的序号) 走到原来的几成就收尖；bend(P, t, 序号) 给中线添一段位移。
        大束用原来的网格，骑在上头的小束和跑出来的单丝是照它的中线另长的。"""
        z = _shelf()
        for k in ids:
            m = z["strand"] == k
            v = z["v"][m] * s.sc.fit + s.sc.joint
            n, uv = z["n"][m], z["uv"][m]
            lo = np.searchsorted(z["strand"], k)
            f = z["t"][z["strand"][z["t"][:, 0]] == k] - lo
            rows, r = np.unique(uv[:, 1].round(3), return_inverse=True)
            if len(rows) > 24:  # 太密的并一并，中线才顺
                r = (r * 24 // len(rows))
                rows = np.arange(24) / 23
            K = len(rows)
            cnt = np.bincount(r, minlength=K)[:, None]
            P = np.stack([np.bincount(r, v[:, c], K) for c in range(3)], 1) / cnt
            for _ in range(2):
                P[1:-1] = P[1:-1] * .5 + (P[:-2] + P[2:]) * .25
            t = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(P, axis=0), axis=1))])
            t /= t[-1]
            tg = unit(np.gradient(P, axis=0))
            # 朝外的方向：离头心远的那一面
            o = unit(P * np.array([1, .6, 1]) + np.array([0, 0, .05]))
            out = unit(o - tg * (o * tg).sum(-1, keepdims=True))
            d = v - P[r]
            C = np.stack([np.stack([np.bincount(r, d[:, a] * d[:, b], K) for a in range(3)], 1) for b in range(3)], 1) / cnt[..., None]
            side = np.linalg.eigh(C + 1e-9 * np.eye(3))[1][:, :, 2]  # 截面最宽的方向
            for i in range(1, K):
                if side[i] @ side[i - 1] < 0:
                    side[i] *= -1
            side = unit(side - tg * (side * tg).sum(-1, keepdims=True))
            if (np.cross(tg, out) * side).sum() < 0:
                side = -side
            alt = unit(np.cross(side, tg))
            out = np.where((alt * out).sum(-1, keepdims=True) < 0, -alt, alt)
            x = (d * side[r]).sum(1)
            half = np.maximum(np.array([np.abs(x[r == i]).max() for i in range(K)]), 1e-4)
            end = 1.0 if cut is None else cut(k)
            # 收短：每个点沿着中线往回挪，宽窄还照原来的，梢头还是尖的。按每个点自己走到几成算，不按圈，不然一节一节的
            tv = np.interp(uv[:, 1], np.bincount(r, uv[:, 1], K) / cnt[:, 0], t)
            on = lambda y, A: np.stack([np.interp(y, t, A[:, c]) for c in range(3)], 1)
            base = on(tv, P)
            d = v - base
            sv, ov = unit(on(tv, side)), unit(on(tv, out))
            x = (d * sv).sum(1)
            hv = np.interp(tv, t, half)
            fat = lambda y: wide * (1 + blunt * ss(.45, .85, y))  # 梢头收得晚一点，束和束才搭得住
            Q, V = on(t * end, P), on(tv * end, P)
            if bend is not None:
                Q, V = Q + bend(Q, t, k), V + bend(V, tv, k)
            w = half * fat(t)
            v = V + d + sv * (x * (fat(tv) - 1))[:, None]
            tg2 = unit(np.gradient(Q, axis=0))
            e = np.clip(np.abs(x) / hv, 0, 1)
            lanes = strands.of("full")
            u0, u1 = lanes[s.r.integers(0, len(lanes))]
            room = np.clip(half.max() / .17, .35, 1)
            # 横着在第几条丝上：同一竖列取一个数。按每个点自己的宽窄算，到梢头会抖成一道道锯齿
            _, lane = np.unique(uv[:, 0].round(2), return_inverse=True)
            mid = (tv > .15) & (tv < .7)
            across = np.bincount(lane[mid], (x / hv)[mid], lane.max() + 1) / np.maximum(np.bincount(lane[mid], minlength=lane.max() + 1), 1)
            U = (u0 + u1) / 2 + across[lane].clip(-1, 1) * (u1 - u0) / 2 * room
            long = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(Q, axis=0), axis=-1))])
            face = (n * ov).sum(1)
            s.parts.append(dict(v=v, n=unit(n + sv * (x / hv * .25)[:, None]), t=f, tan=unit(on(tv, tg2)), uv=np.stack([U, (.04 + .62 * tv) * (strands.LOW - .012)], 1),
                                uv2=np.stack([np.full(len(v), s.r.random()), np.interp(tv, t, long)], 1), tt=tv, layer=np.full(len(v), .04),
                                ao=ao * (1 - .40 * e ** 3) * np.where(face < -.2, .6, 1) * (.75 + .25 * ss(0, .3, tv))))
            tt = np.linspace(0, 1, 15)
            q = lambda A: np.stack([np.interp(tt, t, A[:, c]) for c in range(3)], 1)
            pr = np.interp(tt, t, w)
            L = q(Q), unit(q(side)), unit(q(out))
            top = np.interp(tt, t, np.array([np.maximum((d[r == i] * ov[r == i]).sum(1).max(), 0) for i in range(K)]))
            s.ride(L, pr, top, split, stray, layer, thick, spread, ao)

    def ride(s, L, pr, top, split, stray, layer, thick, spread, ao=1.0):
        """骑在一束上的小束（梢头往两边岔）和几根单丝。L 是中线、横向、朝外，pr 半宽，top 中间鼓多高。"""
        P, side, out = L
        r = s.r
        S = len(P)
        t = np.linspace(0, 1, S)
        w = pr.max()
        for j in range(split):
            o = (j + .5) / split * 2 - 1 + r.uniform(-.25, .25)
            y = np.clip(np.linspace(r.uniform(.10, .30), r.uniform(.84, 1.03), S), 0, 1)
            f = lambda A: np.stack([np.interp(y, t, A[:, c]) for c in range(3)], 1)
            p = np.interp(y, t, pr)
            Q = f(P) + f(side) * (o * (.45 * p + spread * w * .6 * t ** 2.2))[:, None] + f(out) * (np.interp(y, t, top) * (1 - .45 * o * o) + .012)[:, None]
            s.lock(Q, w * r.uniform(.22, .36), thick, .30, .45, .8, 0, 0, 0, min(1.0, layer + .25), 0, 0, 0, ao, 3)
        for j in range(stray):
            y = np.clip(np.linspace(r.uniform(.1, .45), r.uniform(.85, 1.0), 9), 0, 1)
            z = np.linspace(0, 1, 9)
            f = lambda A: np.stack([np.interp(y, t, A[:, c]) for c in range(3)], 1)
            Q = f(P) + f(side) * np.clip(r.uniform(-.7, .7) * np.interp(y, t, pr) + r.normal(0, .6) * w * z ** 2, -np.interp(y, t, pr) - .02, np.interp(y, t, pr) + .02)[:, None] + f(out) * (np.interp(y, t, top) + .012 + .018 * z * r.random())[:, None]
            s.cards(Q[None], np.array([.034]), "fly" if r.random() < .4 else "thin", .3, layer=1.0, hug=0, out=f(out)[None], taper=.6)

    def _grid(s, rows, uv, ao, long=0.0):
        p = np.array(rows)
        R, C = p.shape[:2]
        i = np.arange(R - 1)[:, None] * C + np.arange(C - 1)[None]
        q = np.stack([i, i + C, i + C + 1, i + 1], -1).reshape(-1, 4)
        f = np.vstack([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
        pv = p.reshape(-1, 3)
        s.parts.append(dict(v=pv, n=s.sc.normal(pv), t=f, tan=unit(np.gradient(p, axis=0)).reshape(-1, 3), uv=np.vstack(uv), uv2=np.stack([np.full(len(pv), .5), np.broadcast_to(long, (len(pv),))], 1),
                            tt=np.full(len(pv), .25), layer=np.zeros(len(pv)), ao=np.full(len(pv), ao)))

    def done(s):
        """合起来，顺手算每个点被外头的头发盖住多少（画进顶点色，当 AO）。"""
        m = {}
        base = 0
        T = []
        for p in s.parts:
            T.append(p["t"] + base)
            base += len(p["v"])
        skin = np.concatenate([p.get("skin", np.zeros(len(p["v"]))) for p in s.parts])
        for k in ("v", "n", "tan", "uv", "uv2", "tt", "layer", "ao"):
            m[k] = np.concatenate([p[k] for p in s.parts]).astype(np.float32)
        m["t"] = np.vstack(T)
        tree = cKDTree(m["v"])
        near = tree.query_ball_point(m["v"], .16, workers=-1)
        dome = unit(m["n"])
        occ = np.zeros(len(near))
        for i, q in enumerate(near):
            h = (m["v"][q] - m["v"][i]) @ dome[i]
            occ[i] = np.clip((h - .012) / .05, 0, 1).sum() / s.crowd
        occ *= np.concatenate([np.full(len(p["v"]), 1.0 - p.get("free", 0)) for p in s.parts])   # free：单独一撮的（胡子），不算被别的头发压着
        ao = m["ao"] * (1 - .68 * np.clip(occ, 0, 1))
        m["col"] = np.stack([ao, m["tt"], m["layer"], 1 - skin], 1).astype(np.float32)
        return m


# —————————————————————————— 发型

def hairline(front=52, temple=34, burn=-8, ear=6, nape=-34):
    """发际线的高度（度）。额头、太阳穴、鬓角、耳朵上头、后颈。"""
    def f(az):
        y = 0
        for d in (-7, -3.5, 0, 3.5, 7):  # 真人的发际线没有折角
            a = np.abs((np.asarray(az, float) + d + 180) % 360 - 180)
            y = y + np.interp(a, [0, 22, 42, 54, 61, 65, 74, 79, 99, 105, 116, 138, 180], [front, front + 1, front - 4, temple, temple * .45, burn, burn, ear, ear, ear - 18, nape * .72, nape, nape]) / 5
        return y
    return f


def away(p, w):
    """从发旋 w 往外的方向。"""
    return unit(p - w)


def fuzz(g, n, comb, lo=.12, hi=.30, band=6, side=88):
    """发际线上的碎发和胎毛（baby hair）：细、短、贴着皮，疏密不齐，头发才像从肉里长出来的。"""
    az, el = g.roots(n, lambda a, e: (e < g.line(a) + band) & (np.abs(a) < side), low=-3)
    P = g.grow(az, el, comb(az, el) + g.r.normal(0, .30, (len(az), 3)), g.r.uniform(lo, hi, len(az)), .010, .02, .30, .5, steps=5)
    g.cards(P, .040, "thin", .5, layer=.6, v=(.45, 1.0))


def crop(g):
    """短发的两侧和后脑：长短错开的几层，越往下越贴，不留檐。"""
    r = g.r
    back = [(176, 74, .03), (180, 62, .14), (180, 46, .115), (180, 29, .07), (180, 13, .035), (180, -2, .02)]
    for sd in (-1, 1):
        q = lambda *k: [(a * sd, e, o) for a, e, o in k]
        f = g.loom([
            q((175, 79, .03), (74, 74, .19), (62, 58, .23), (63, 42, .16), (67, 27, .08), (71, 13, .04)),
            q((176, 79, .03), (88, 70, .19), (78, 55, .20), (79, 40, .12), (84, 28, .055), (87, 18, .03)),
            q((176, 78, .03), (106, 68, .18), (99, 53, .165), (102, 38, .09), (105, 27, .05), (107, 18, .03)),
            q((176, 77, .03), (134, 66, .17), (126, 51, .14), (128, 35, .08), (130, 20, .04), (132, 8, .02)),
            q((176, 75, .03), (158, 63, .15), (153, 48, .12), (153, 31, .07), (154, 14, .035), (155, 0, .02)),
            back])
        n = 8
        lk = g.bundle(np.linspace(.05, .96, n), end=r.uniform(.86, 1.0, n), up=.022, jit=.05, turn=sd)
        g.weave(f, lk, 26, "full", .130, 0, .2, gather=.20, cut=(.84, .96), steps=11, taper=.4)
        g.weave(f, lk, 32, "full", .095, .018, .5, gather=.62, cut=(.82, 1.0), wave=.02, steps=12, taper=.7, loose=.015)
        lk2 = g.bundle(np.linspace(.02, .98, 9), end=r.uniform(.56, .86, 9), up=.035, jit=.07, turn=-sd)
        g.weave(f, lk2, 34, "mid", .080, .035, .75, gather=.70, cut=(.80, 1.04), roll=.25, wave=.045, steps=11, taper=.75, loose=.03)
        g.weave(f, lk, 20, "thin", .062, .040, 1.0, gather=.45, cut=(.70, 1.06), roll=.4, wave=.05, steps=10, loose=.045)
        for up, n in ((.060, 3),):
            g.weave(f, lk2, n, "fly", .070, up, 1.0, gather=.3, cut=(.5, .95), roll=.7, wave=.08, steps=9, loose=.07, span=(.05, .95))


def fade(g):
    """两鬓、后颈：压在头顶那层底下的短发，一根根顺着往下，停在推子推过的那圈边上。"""
    r = g.r
    for n, kind, w, stop in ((90, "full", .075, 9), (90, "mid", .060, 3), (70, "thin", .050, -2)):
        az, el = g.roots(n, lambda a, e: (np.abs(a) > 58) & (e < np.where(np.abs(a) > 118, 24, 44)) & (e > g.line(a) + 10), low=0)
        L = np.clip((el - g.line(az) - stop) * .021, .12, .85) * r.uniform(.8, 1.1, n)
        d = np.stack([np.zeros(n), np.full(n, -1.0), -.35 * (np.abs(az) < 122)], 1) + r.normal(0, .06, (n, 3))
        P = g.grow(az, el, d, L, .014, .012, .03, .5, steps=7, cling=.6)
        g.cards(P, w, kind, .10, layer=.6, v=(.1, 1.0), taper=.5, melt=.42)


def boy_parted(sc, seed=3, front=51, temple=36, thin=1.0):
    """三七分：三七分，刘海从分缝拱起来，分几大束斜着扫过额头，梢在眉尾往里勾（逗号刘海）；
    头顶顺、不炸；两边和后颈推短，淡进皮肤里（two-block + taper fade）。"""
    g = Groom(sc, hairline(front=front, temple=temple, burn=-16, ear=6, nape=-38), seed)
    r = g.r
    g.cap(band=lambda az: np.interp(np.abs(az), [0, 40, 58, 68, 76, 100, 108, 122, 140, 180], [11, 13, 16, 20, 9, 9, 16, 26, 30, 30]))
    g.seam([(22, 54), (25, 64), (30, 72), (50, 79)], .015)
    crop(g)
    right = [
        [(20, 53, .02), (16, 56, .14), (13, 47, .27), (7, 30, .25), (-2, 14, .18), (-12, 4, .12), (-17, -1, .10)],
        [(21, 59, .02), (11, 66, .21), (-3, 56, .31), (-18, 37, .26), (-31, 19, .18), (-40, 6, .11), (-42, -2, .08)],
        [(22, 64, .02), (-4, 74, .24), (-34, 62, .28), (-52, 42, .21), (-61, 25, .13), (-64, 10, .06)],
        [(23, 67, .02), (-14, 77, .26), (-54, 62, .24), (-70, 44, .16), (-78, 30, .07), (-80, 20, .035)],
        [(34, 76, .02), (-72, 78, .21), (-90, 60, .20), (-97, 45, .13), (-101, 34, .06), (-103, 26, .035)]]
    left = [
        [(25, 55, .02), (29, 57, .10), (35, 47, .16), (42, 32, .15), (49, 18, .10), (52, 7, .05)],
        [(27, 60, .02), (38, 63, .18), (54, 54, .19), (66, 40, .13), (72, 28, .07), (74, 18, .035)],
        [(30, 67, .02), (52, 70, .20), (72, 57, .19), (83, 44, .12), (88, 33, .06), (90, 25, .035)],
        [(46, 76, .02), (82, 72, .20), (96, 58, .18), (103, 44, .11), (107, 33, .055), (109, 25, .035)]]
    for sd, guides, front in ((-1, right, (.05, .19, .36, .55)), (1, left, (.09, .32, .56))):
        f = g.loom(guides)
        rest = np.linspace(front[-1] + .16, .97, 3)
        lk = g.bundle(np.concatenate([front, rest]), up=.028, jit=.06, turn=1)
        g.weave(f, lk, 30, "full", .150, 0, .2, gather=.30, cut=(.86, .92), steps=11, taper=.35)
        g.weave(f, lk, 44, "full", .110, .025, .5, gather=.80, cut=(.93, 1.0), steps=12, taper=.45, loose=.010)
        g.weave(f, lk, 44, "mid", .085, .045, .75, gather=.84, cut=(.88, 1.03), roll=.22, steps=10, taper=.5, loose=.018)
        g.weave(f, lk, 22, "thin", .070, .060, 1.0, gather=.55, cut=(.80, 1.05), roll=.4, steps=9, loose=.035)
        g.weave(f, lk, 7, "fly", .080, .075, 1.0, gather=.2, cut=(.8, 1.1), roll=.6, steps=9, loose=.06)
        for up, k in ((.055, 4), (.095, 2)):  # 头顶翘起来的几缕，破一破轮廓
            g.weave(f, lk, k, "fly", .070, up, 1.0, gather=.1, cut=(.6, 1.0), roll=.7, wave=.06, steps=9, loose=.08, span=(.1, .95))
        g.weave(f, lk, 7, "thin", .060, .085, 1.0, gather=.7, cut=(.7, .95), roll=.4, steps=9, loose=.05, span=(.1, .9))
    # 分缝另一头的额角：几绺斜下来的碎发盖一盖，不然那边光秃秃一块
    f = g.loom([[(26, 62, .02), (21, 61, .13), (21, 49, .20), (25, 35, .19), (29, 23, .15), (32, 15, .11)],
                [(29, 67, .02), (32, 64, .16), (37, 51, .20), (41, 36, .17), (44, 22, .13), (45, 12, .09)]])
    lk = g.bundle(np.array([.10, .38, .66, .92]), up=.022, jit=.08, turn=1)
    g.weave(f, lk, 26, "full", .085, .010, .5, gather=.80, cut=(.78, 1.0), steps=11, taper=.5, loose=.015)
    g.weave(f, lk, 26, "mid", .065, .026, .8, gather=.75, cut=(.70, 1.05), roll=.25, steps=10, taper=.5, loose=.03)
    g.weave(f, lk, 10, "thin", .050, .036, 1.0, gather=.5, cut=(.7, 1.05), roll=.4, steps=9, loose=.05)
    # 额头、额角的绒发：细、短、软，发际线才不是一条硬边
    fuzz(g, 150, lambda az, el: np.stack([np.sign(az - 20) * .9, np.full(len(az), .25), np.full(len(az), .1)], 1), lo=.10, hi=.26, band=7, side=50)
    fade(g)
    return g.done()


def boy_young(sc, seed=3, front=45, short=1.0):
    """小满二十来岁：侧分碎盖（side-swept textured fringe）。头发从发旋往前铺，刘海整片朝他右边斜着走，
    四五大束互相搭着，梢头软、往里弯，额头只从缝里透一点；头顶有纹理，两边和后颈推短，淡进皮肤里。"""
    g = Groom(sc, hairline(front=front, temple=33, burn=-16, ear=6, nape=-38), seed)
    r = g.r
    g.cap(band=lambda az: np.interp(np.abs(az), [0, 40, 58, 68, 76, 100, 108, 122, 140, 180], [11, 13, 16, 20, 9, 9, 16, 26, 30, 30]))
    crop(g)
    # 刘海：从他左边太阳穴到右边太阳穴，一整片朝一个方向
    f = g.loom([
        [(174, 80, .03), (64, 75, .18), (56, 60, .25), (52, 43, .25), (48, 26, .18), (43, 8, .12), (38, -7, .10)],
        [(174, 80, .03), (38, 80, .18), (33, 64, .28), (27, 46, .30), (20, 29, .24), (11, 9, .15), (3, -8, .13)],
        [(176, 81, .03), (8, 83, .17), (9, 66, .29), (2, 47, .32), (-7, 30, .26), (-17, 10, .16), (-27, -9, .13)],
        [(-176, 80, .03), (-26, 80, .18), (-17, 65, .28), (-23, 47, .30), (-32, 30, .24), (-43, 10, .14), (-52, -9, .11)],
        [(-175, 80, .03), (-52, 76, .19), (-41, 60, .27), (-46, 43, .25), (-54, 26, .17), (-62, 9, .10), (-67, -4, .07)],
        [(-175, 79, .03), (-76, 72, .18), (-64, 56, .22), (-68, 40, .15), (-74, 25, .08), (-78, 12, .04)]])
    lk = g.bundle([.07, .27, .47, .68, .90], end=short * np.array([.93, .97, 1.0, .96, 1.0]), up=.045, jit=.03, turn=1)
    g.weave(f, lk, 40, "full", .125, 0, .25, gather=.25, cut=(.80, .93), curl=.10, steps=14, taper=.5, loose=.01)
    g.weave(f, lk, 60, "full", .095, .022, .5, gather=.60, cut=(.84, 1.0), wave=.02, curl=.12, steps=15, taper=.7, loose=.012)
    g.weave(f, lk, 66, "mid", .080, .042, .75, gather=.66, cut=(.76, 1.04), roll=.2, wave=.035, curl=.14, steps=14, taper=.75, loose=.018)
    lk2 = g.bundle([.17, .37, .58, .79], end=short * np.array([.80, .88, .84, .86]), up=.05, jit=.04, turn=1)  # 压在上头的一层，搭住束和束之间的缝
    g.weave(f, lk2, 60, "mid", .085, .062, .9, gather=.60, cut=(.80, 1.05), roll=.25, wave=.04, curl=.10, steps=13, taper=.75, loose=.02)
    g.weave(f, lk, 34, "thin", .060, .062, 1.0, gather=.42, cut=(.72, 1.08), roll=.35, wave=.04, curl=.12, steps=13, loose=.035)
    for up, n in ((.075, 3),):
        g.weave(f, lk2, n, "fly", .070, up, 1.0, gather=.3, cut=(.5, .95), roll=.7, wave=.08, steps=9, loose=.07, span=(.05, .95))
    fade(g)
    return g.done()


def girl_young(sc, seed=5, long=1.0):
    """阿蘅二十来岁：过锁骨的层次长发，偏一点的分缝；八字刘海成束，从额头中间弯出去，贴着颧骨收住脸；
    外层短、里层长，走一道缓的弯，发梢往里扣。"""
    g = Groom(sc, hairline(front=47, temple=35, burn=-4, ear=4, nape=-36), seed)
    r = g.r
    # air：两侧蓬开多少。从太阳穴往下一路放宽，正面是个 A 字，和别人的圆顶分得开
    g.cap(band=lambda az: np.interp(np.abs(az), [0, 40, 62, 93, 120, 180], [6, 7, 11, 12, 10, 10]))
    g.seam([(6, 50), (6, 62), (7, 72), (12, 82)], .028)
    # 每根领路的发丝：贴着头下来，过了耳朵往外鼓一点，到锁骨往里收成一个弯（C 字内扣）
    rear = [(178, 78, .02), (180, 62, .13), (180, 40, .15), (180, 14, .15), (0, -.42, -1.20, 1), (0, -.94, -1.13, 1), (0, -1.50, -1.28, 1), (0, -1.94, -1.48, 1), (0, -2.29, -1.46, 1), (0, -2.53, -1.18, 1), (0, -2.50, -.90, 1)]
    for sd in (1, -1):
        a0 = 6 * sd  # 照镜子以前的分缝
        if sd > 0:   # 这边别到耳后：露着耳朵，头发从耳朵后头绕出来，再搭到前面
            fore = [
                [(a0, 50, .02), (a0 + 14, 56, .08), (44, 48, .12), (74, 27, .10), (102, 14, .10), (112, -4, .16), (.90, -.60, -.26, 1), (1.00, -1.12, .10, 1), (.92, -1.62, .44, 1), (.84, -1.98, .74, 1), (.58, -2.20, .84, 1), (.34, -2.20, .84, 1)],
                [(a0, 60, .02), (a0 + 20, 65, .11), (62, 52, .15), (88, 32, .13), (109, 17, .13), (117, -3, .20), (.98, -.64, -.38, 1), (1.08, -1.18, -.04, 1), (1.08, -1.70, .28, 1), (1.00, -2.08, .54, 1), (.72, -2.32, .64, 1), (.46, -2.32, .64, 1)],
                [(a0, 69, .02), (a0 + 36, 73, .12), (84, 56, .17), (104, 36, .15), (114, 19, .16), (120, -2, .22), (.99, -.66, -.52, 1), (1.12, -1.22, -.26, 1), (1.14, -1.76, .02, 1), (1.06, -2.14, .26, 1), (.78, -2.40, .36, 1), (.50, -2.40, .38, 1)]]
        else:
            fore = [
                [(a0, 50, .02), (a0 + 12, 57, .09), (38, 48, .14), (60, 26, .12), (.90, -.14, .62, 1), (.90, -.66, .54, 1), (.94, -1.20, .56, 1), (1.03, -1.62, .68, 1), (.96, -1.98, .84, 1), (.68, -2.22, .90, 1), (.42, -2.20, .88, 1)],
                [(a0, 60, .02), (a0 + 18, 66, .11), (56, 51, .16), (76, 25, .14), (1.02, -.20, .30, 1), (1.00, -.72, .24, 1), (1.05, -1.28, .30, 1), (1.15, -1.74, .44, 1), (1.07, -2.10, .62, 1), (.78, -2.35, .70, 1), (.50, -2.34, .68, 1)],
                [(a0, 69, .02), (a0 + 34, 74, .12), (82, 54, .17), (94, 26, .15), (1.06, -.25, -.08, 1), (1.04, -.78, -.12, 1), (1.09, -1.34, -.04, 1), (1.19, -1.80, .10, 1), (1.10, -2.17, .30, 1), (.80, -2.42, .38, 1), (.52, -2.42, .38, 1)]]
        f = g.loom(fore + [
            [(a0 * 2, 80, .02), (88, 76, .14), (108, 54, .17), (116, 26, .16), (1.00, -.32, -.52, 1), (.97, -.85, -.56, 1), (1.02, -1.40, -.60, 1), (1.12, -1.86, -.62, 1), (1.02, -2.22, -.50, 1), (.74, -2.47, -.38, 1), (.48, -2.46, -.28, 1)],
            [(150, 83, .02), (128, 69, .14), (130, 48, .16), (135, 22, .16), (.79, -.35, -.86, 1), (.76, -.90, -.86, 1), (.81, -1.46, -1.02, 1), (.88, -1.92, -1.18, 1), (.81, -2.27, -1.10, 1), (.60, -2.51, -.84, 1), (.40, -2.48, -.62, 1)],
            [(172, 80, .02), (156, 65, .13), (156, 43, .15), (157, 17, .15), (.43, -.40, -1.10, 1), (.41, -.92, -1.05, 1), (.44, -1.48, -1.22, 1), (.48, -1.94, -1.42, 1), (.44, -2.29, -1.38, 1), (.33, -2.53, -1.10, 1), (.22, -2.50, -.84, 1)],
            rear], sd)
        # 层次剪（long layers）：最里层最长，外头一层比一层短，每层的梢都往里弯；每束长短错开，底边是碎的，不是一刀
        m = np.linspace(.03, .97, 13)
        lk = g.bundle(m, end=long * r.uniform(.93, 1.0, 13), up=.032, jit=.05, turn=sd)
        g.weave(f, lk, 26, "full", .180, 0, .2, gather=.45, cut=(.86, .98), wave=.040, curl=.10, steps=20, taper=.35, v=(0, .92))
        g.weave(f, lk, 36, "full", .125, .025, .5, gather=.76, cut=(.86, 1.0), wave=.085, curl=.14, steps=22, taper=.60, loose=.015)
        front = np.interp(m, [.03, .14, .32], [.72, .84, 1.0])
        for end, up, k, kind, w in ((.86, .050, 34, "mid", .105), (.74, .072, 28, "mid", .100), (.60, .090, 20, "mid", .095)):
            lk2 = g.bundle(np.clip(m + r.uniform(-.03, .03, 13), .03, .97), end=(1 - (1 - end) * long) * long * front * r.uniform(.92, 1.06, 13), up=up * .7, jit=.09, turn=sd)
            g.weave(f, lk2, k, kind, w, up, .75, gather=.80, cut=(.84, 1.05), roll=.2, wave=.115, curl=.19, steps=20, taper=.70, loose=.025)
        g.weave(f, lk, 28, "thin", .085, .080, 1.0, gather=.55, cut=(.60, 1.03), roll=.35, wave=.12, curl=.2, steps=17, taper=.6, loose=.045)
        g.weave(f, lk, 12, "fly", .100, .100, 1.0, gather=.15, cut=(.55, 1.0), roll=.6, wave=.14, curl=.1, steps=14, loose=.08)
        # 头顶翘起来的几缕，把光滑的轮廓破一破
        for up, k, seedy in ((.050, 5, .05), (.085, 4, .09)):
            g.weave(f, lk, k, "fly", .085, up, 1.0, gather=.1, cut=(.35, .60), roll=.7, wave=.10, steps=11, loose=seedy, span=(.15, .95))
        # 八字刘海：从分缝两边拱起来，几束贴着眉骨外侧往下，到颧骨往外撇，和两侧的长发之间透出一条脸
        b = g.loom([
            [(a0, 49, .02), (a0 + 1, 52, .11), (a0 + 3, 43, .19), (11, 31, .20), (17, 18, .17), (26, 5, .13), (37, -6, .12), (47, -12, .17)],
            [(a0, 54, .02), (a0 + 3, 57, .12), (a0 + 7, 47, .20), (19, 33, .20), (30, 17, .17), (41, 1, .13), (52, -13, .12), (61, -21, .18)],
            [(a0, 58, .02), (a0 + 7, 62, .12), (20, 52, .19), (34, 35, .18), (46, 16, .15), (56, -4, .12), (65, -23, .13), (71, -35, .20)],
            [(a0, 61, .02), (a0 + 11, 65, .12), (29, 54, .17), (47, 37, .15), (59, 16, .12), (67, -6, .10), (73, -26, .11), (77, -38, .17)]], sd)  # 最后一根压到两侧长发底下，中间不漏一条皮肤
        lb = g.bundle([.06, .28, .52, .75, .95], end=[.93, 1.0, .96, 1.0, .97], up=.012, jit=.03, turn=sd)
        g.weave(b, lb, 20, "full", .100, 0, .3, gather=.25, cut=(.90, .97), steps=13, taper=.4, loose=.004, span=(.35, 1))
        g.weave(b, lb, 15, "full", .085, .012, .5, gather=.70, cut=(.90, .98), steps=13, taper=.6, loose=.006)
        g.weave(b, lb, 25, "mid", .066, .030, .8, gather=.82, cut=(.92, 1.0), roll=.2, steps=13, taper=.6, loose=.010)
        g.weave(b, lb, 12, "thin", .050, .042, 1.0, gather=.55, cut=(.80, 1.0), roll=.3, steps=12, loose=.025)
        # 耳朵前头垂下来的一缕（龙须），把脸收住
        b = g.loom([
            [(a0, 58, .02), (a0 + 8, 62, .12), (26, 52, .18), (44, 34, .17), (58, 13, .14), (68, -8, .12), (.80, -.50, .52, 1), (.78, -.88, .58, 1), (.68, -1.14, .68, 1)],
            [(a0, 60, .02), (a0 + 9, 64, .12), (30, 54, .18), (50, 36, .17), (65, 14, .14), (75, -8, .12), (.88, -.52, .38, 1), (.88, -.92, .44, 1), (.80, -1.22, .56, 1)]], sd)
        lb = g.bundle([.25, .8], end=[.86, 1.0], up=.02, jit=.02, turn=sd)
        g.weave(b, lb, 10, "mid", .070, .015, .8, gather=.75, cut=(.88, 1.0), roll=.2, curl=.12, steps=15, taper=.65, loose=.012)
        g.weave(b, lb, 7, "thin", .050, .03, 1.0, gather=.6, cut=(.8, 1.0), roll=.3, curl=.15, steps=14, loose=.03)
    return g.done()


# src/vroid_hair.npz 里的束：小满的碎短发、阿蘅的刘海和鬓角、发际线、身后长的外层和里层、别头发的卡子
BOY, FRINGE, EDGE, BACK, INNER, PINS = range(0, 114), range(114, 130), range(130, 172), range(172, 183), range(183, 196), (199, 200)


def boy_tousled(sc, seed=3, cut=None, bend=None, front=44, temple=32, nape=1.0, rise=None, tuft_=.64, crest=0.0, wolf=0.0, spike=0.0, rim=0.0):
    """小满：成束的碎短发。几个岁数都是这一头，cut(束的序号) 剪到几成，bend 把刘海往哪边拨，front、temple 发际线多高，nape 后颈那排留多长。
    tuft_ 头顶那撮压不下去的呆毛翘多高（头半径的几成）：涂黑了、离远了，一眼也认得出是他；越小越翘，长大慢慢服帖了。
    crest 头顶一圈短的往外支棱多少（十来岁，刚睡醒）；wolf 耳后和后颈留长、往外撇多少（二十来岁，狼尾）：几个岁数涂黑了要分得开。
    spike 头顶的短发往上立多高（十五六岁，两边剪短了，头顶压不住）；rim 齐耳一圈往外鼓多少（五六岁，锅盖头长长了）。
    rise 偏分的那条线（度）：沿着发际线起几束，先往上立一下再往两边倒，盖住露出来的发根。"""
    g = Groom(sc, hairline(front=front, temple=temple, burn=-6, ear=14, nape=-38), seed)
    g.crowd = 90.0
    r = g.r
    # 底：贴头皮的一层，后脑和耳朵上头的发束之间不露头皮
    g.cap(band=lambda az: np.interp(np.abs(az), [0, 40, 62, 76, 100, 122, 180], [9, 10, 13, 9, 9, 13, 14]))
    # 后颈、后脑垫两排短的，借来的那一层底下就是实的
    for top, end, off, w, lift, row in ((6, 6 - 52 * nape, .10, .19, .10, np.arange(126, 236, 13)), (34, -20, .15, .24, .09, np.arange(98, 264, 17))):
        for a in row:
            j = r.uniform(-4, 4, 5)
            g.lock(g.path([(a, top, .02), (a + j[0], top - (top - end) * .22, off * .8), (a + j[1], (top + end) / 2, off), (a + j[2], end + (top - end) * .2 + j[3], off * .8), (a + j[2] * 1.5, end + j[3], off * .6)]), w, lift=lift, flick=r.uniform(-.12, .12), layer=.3, split=1, stray=1, ao=.85)
    g.borrow([k for k in BOY if k < 67 and k != 23], bend, split=2, stray=2, cut=cut)
    g.borrow([k for k in BOY if k >= 67], bend, split=0, stray=0, ao=.8, cut=cut)
    # 头顶正中原来是个凹口，两边鼓成两个包；几束短的横过去盖上，顺便支出一点，剪影不圆
    crown(g, ((150, .20), (180, .24), (212, .20), (118, .17), (242, .17)), (.17, .20, .26, .35, .36, .32))
    gap = (-13, 0, 11, 22, 33) if front > 45 else ()  # 上了岁数发际线高，分缝露得宽，多垫一排
    for a in (-34, -20, -7, 6, 17, 27, 40) + gap if rise is not None else ():
        q = 1 if a > rise else -1
        f, z = front - (1 if a in gap else 3) - .12 * abs(a - rise), abs(a - rise)
        g.lock(g.path([(a, f, .02), (a + 5 * q, f + 9, .10), (a + 20 * q, f + 9, .19), (a + 37 * q, f - 4, .20), (a + 48 * q, f - 21 - .25 * z, .16), (a + 52 * q, f - 33 - .3 * z, .13)], clear=.05), .13, thick=.36, root=.40, belly=.42, tip=.70, layer=.75, split=2, stray=1, spread=.4)
    if crest:
        for e0, e1, off, row in ((70, 34, .0, np.arange(50, 320, 30)), (52, 12, -.02, np.arange(66, 300, 26))):
            for i, a in enumerate(row):
                k, q = crest * r.uniform(.8, 1.15), (1 if i % 2 else -1) * 6
                g.lock(g.path([(a, e0, .12), (a + q * .3, e0 * .7 + e1 * .3, .25 + off), (a + q, e0 * .4 + e1 * .6, .29 + off + .08 * k), (a + q * 1.7, e0 * .15 + e1 * .85, .29 + off + .26 * k), (a + q * 2.4, e1 + 1, .28 + off + .50 * k)], 13, clear=.06), .19, thick=.42, root=.5, belly=.42, tip=.75, layer=.7, split=2, stray=0, spread=.35)
                g.parts[-1]["uv2"][:, 1] *= .6
    if spike:                                         # 先垫厚，整个头顶高出去一截、上宽下窄，再让梢头从厚的那层里支出来一小截；根根朝天的话涂黑了像犄角、像王冠
        for e0, e1, h, row in ((38, 66, .40, np.arange(-180, 180, 24)), (52, 84, .50, np.arange(-168, 180, 40))):
            for a in row:
                a, k = a + r.uniform(-4, 4), spike * h * r.uniform(.88, 1.12)
                g.lock(g.path([(a, e0 - 12, .05), (a, e0, .10 + .45 * k), (a + 5, e0 * .55 + e1 * .45, .12 + .92 * k), (a + 12, e1, .12 + 1.05 * k), (a + 24, min(e1 + 8, 88), .10 + .95 * k)], 13, clear=.05), .27, thick=.40, root=.5, belly=.5, tip=.55, layer=.55, split=1, stray=0, spread=.25)
                g.parts[-1]["uv2"][:, 1] *= .3
        for i, (e0, n, h, out) in enumerate(((40, 13, .46, .50), (58, 10, .62, .42), (76, 5, .66, .22))):
            for a in np.arange(n) * 360 / n + i * 11 + r.uniform(-7, 7, n):
                k = spike * r.uniform(.72, 1.18)
                P0 = sc.on(np.array([a]), np.array([float(e0)]), np.array([.10 + .34 * spike]))[0]
                o = np.array([np.sin(np.radians(a)), 0, np.cos(np.radians(a))])
                d = unit(o * out + np.array([.16, .80, .10]))
                q = o * .30 + np.array([.16, -.16, .06])
                R0 = sc.on(np.array([a - 6]), np.array([e0 - 14.0]), np.array([.12]))[0]
                g.lock(g.path([(*R0, 1), (*(R0 * .45 + P0 * .55 + o * .05), 1), (*P0, 1), (*(P0 + d * h * .42 * k), 1), (*(P0 + d * h * .74 * k + q * .16 * k), 1), (*(P0 + d * h * .90 * k + q * .52 * k), 1)], 14, clear=.05), .20, thick=.46, root=.55, belly=.42, tip=.92, layer=.75, split=1, stray=0, spread=.22)
                g.parts[-1]["uv2"][:, 1] *= .4
    if rim:                                           # 齐耳一圈：根在头顶下头，往下走越走越离开头皮，到耳朵尖那儿最宽，再往里扣
        for e0, e1, off, row in ((56, -3, .24, np.r_[np.arange(44, 180, 16), np.arange(-172, -40, 16)]), (44, -13, .19, np.r_[np.arange(52, 180, 16), np.arange(-164, -50, 16)])):
            for a in row:
                j, k = r.uniform(-3, 3, 3), rim * r.uniform(.9, 1.1) * float(np.interp(abs(a), [44, 75, 110], [.35, .8, 1]))   # 靠脸的那几束贴着，不然像垂着两只耳朵
                g.lock(g.path([(a, e0, .08), (a + j[0], e0 * .7 + e1 * .3, .16 + off * k * .6), (a + j[1], e0 * .4 + e1 * .6, .16 + off * k * 1.5), (a + j[2], e0 * .15 + e1 * .85, .15 + off * k * 1.8), (a + j[2], e1, .10 + off * k * 1.1)], 14, clear=.05), .25, thick=.36, root=.45, belly=.62, tip=.50, layer=.6, split=2, stray=1, spread=.25)
    if wolf:
        for sd in (1, -1):
            for a, e0, e1, w, k in ((88, 28, -6, .17, .34), (106, 26, -20, .21, .40), (128, 14, -32, .24, .46), (150, 6, -34, .24, .62), (171, 6, -30, .25, .72)):   # 两边贴着，越往后越翘：从正面看脖子两边是空的，跟披肩发才分得开
                sag = 12 * max(0, 1 - 1.3 * k)      # 贴着的那几束梢头往下走，不勾回来，不然耳朵边上挂着两排小钩子
                k *= wolf * r.uniform(.9, 1.1)
                g.lock(g.path([(a * sd, e0, .12), (a * sd, e0 * .5 + e1 * .5 + 4, .21), (a * sd, e0 * .2 + e1 * .8, .24 + .12 * k), ((a - 3) * sd, e1 - 1 - sag * .5, .26 + .36 * k), ((a - 7) * sd, e1 + 1 - sag, .28 + .66 * k)], 15, clear=.05), w, thick=.40, root=.45, belly=.55, tip=.86, layer=.65, split=1, stray=0, spread=.20)
    if tuft_:                                         # 从发旋起，先直着立起来，先往他左边倒，梢头再拐到前头（拐一下，哪个角度看都不是一根棍），梢头又往上挑一点；旁边陪一小撮短的
        k = tuft_
        for a, h, w, x in ((0, 1.0, .105, 1.0), (14, .58, .075, -.7)):
            g.lock(g.path([(a, 80, .10), (.02 * x, 1.20 + .50 * k * h, -.12, 1), (.08 * x, 1.24 + .95 * k * h, 0, 1), (.40 * k * x + .08 * x, 1.26 + 1.14 * k * h, .02 + .04 * k, 1), (.74 * k * x + .10 * x, 1.24 + .96 * k * h, .08 + .36 * k, 1), (.80 * k * x + .10 * x, 1.24 + .84 * k * h, .14 + .82 * k, 1)], 17, clear=.02), w, thick=.32, root=.45, belly=.40, tip=.9, layer=.9, split=1, stray=0, spread=.2)
            g.parts[-1]["uv2"][:, 1] *= .5            # 翘着的，不往下垂
    return g.done()


def _tips():
    """借来的每一束，梢头朝哪边（度）、多高（头半径）。剪短的时候前头、两边、后头分开剪。"""
    z = _shelf()
    out = {}
    for k in BOY:
        m = z["strand"] == k
        e = z["v"][m][z["uv"][m][:, 1] > .9].mean(0) - [0, .075, .012]
        out[k] = float(azel(e[None] * [1, 1, 1])[0][0]), float(e[1] / .093)
    return out


def trim(front, side, back):
    """剪到几成：前头、两边、后头。"""
    q = _tips()
    return lambda k: float(np.interp(abs((q[k][0] + 180) % 360 - 180), [25, 60, 95, 140], [front, side, side, back]))


def parted(at, turn, up=0.0, start=.15):
    """偏分：头发从 at 那条线往两边拨，turn 拨开多少度，up 前头的根往上撑多高。额头露出来一块，梢头还是一束束尖的往下垂。"""
    def f(P, t, k):
        a, _ = azel(P)
        d = (a - at + 180) % 360 - 180
        w = np.radians(turn) * np.sign(d[-1] if len(d) else 1) * np.clip((t - start) / (1 - start), 0, 1) ** .9 * (1 - ss(45, 95, np.abs(a)))
        x = P[:, 0] * np.cos(w) + P[:, 2] * np.sin(w)
        z = P[:, 2] * np.cos(w) - P[:, 0] * np.sin(w)
        q = np.stack([x - P[:, 0], 0 * x, z - P[:, 2]], 1)
        lift = up * np.sin(np.pi * np.clip(t * 1.15, 0, 1)) * (1 - ss(40, 85, np.abs(a)))
        return q + unit(P * [1, .6, 1]) * lift[:, None]
    return f


def sweep(turn):
    """刘海：越往梢越往她右边（-X）带。"""
    def f(P, t, k):
        a, _ = azel(P)
        w = np.radians(turn) * np.clip(t - .35, 0, 1) ** 1.4 * (1 - ss(30, 75, np.abs(a)))
        x = P[:, 0] * np.cos(w) - P[:, 2] * np.sin(w)
        z = P[:, 0] * np.sin(w) + P[:, 2] * np.cos(w)
        return np.stack([x - P[:, 0], 0 * x, z - P[:, 2]], 1)
    return f


def crown(g, fan, high):
    """发旋：借来的刘海和后脑两大片在头顶碰不上，低头就看见一道缝。从缝前头起几束往后、往两边盖过去，梢头压平，和后脑那片接上。"""
    for a, w in fan:
        el = zip(((a + 180) % 360, (a + 180) % 360, a, a, a, a), (72, 86, 80, 62, 42, 28), high)  # high：一路上各高出头皮多少，比底下那片刚好高一点，不能悬空
        g.lock(g.path(list(el), clear=.08), w, thick=.30, root=.35, belly=.45, tip=.70, layer=.6, split=0, stray=0)
        g.parts[-1]["uv2"][:, 1] *= .1  # 贴着头的，不跟着甩


def ridge(g, fan, low):
    """往后梳的那几款：刘海是架在头顶上的一片，后缘比梳上去的头发高一截，从背后看像扣着个帽檐。从它上头起几束，顺着往后梳到扎头发的地方，把这一级盖平。low 梳到多高。"""
    for a, w in fan:
        b = 180 - (180 - a) * .55 if low > 30 else a
        g.lock(g.path([((a + 180) % 360, 70, .19), ((a + 180) % 360, 84, .25), (a, 80, .25), (a, 66, .215), ((a + b) / 2, 54 if low > 30 else 46, .185), (b, low, .15)], clear=.08), w, thick=.22, root=.45, belly=.45, tip=.60, layer=.65, split=2, stray=1, spread=.25)
        g.parts[-1]["uv2"][:, 1] *= .1


def girl_lob(sc, seed=5, air=.7):
    """阿蘅二十来岁：两千年前后时兴的外翘中长发（flipped-out lob）。刘海成束往她右边斜，两鬓各一束长的收着脸；
    身后顺着后脑下来，到脖子收进去，齐肩的地方一束束往外翘；她左边别到耳后，两根红发卡交叉别着。"""
    g = Groom(sc, hairline(front=46, temple=36, burn=2, ear=8, nape=-34), seed)
    g.crowd = 90.0
    r = g.r
    g.cap(band=lambda az: np.interp(np.abs(az), [0, 40, 62, 93, 120, 180], [6, 7, 11, 12, 10, 10]))

    def bell(waist, flip, low, start=.70):
        """钟形：耳朵以下往脖子收，梢头翘出去。waist 收到离轴心多远，flip 翘多少。"""
        def f(P, t, k):
            q = (P - np.array([0, 0, -.12])) * np.array([1, 0, 1])
            d = np.maximum(np.linalg.norm(q, axis=1), 1e-6)
            y = -P[:, 1]
            want = 1.12 + (waist - 1.12) * ss(.1, low, y) + flip * np.clip((t - start) / (1 - start), 0, 1) ** 1.7
            return q / d[:, None] * ((want - d) * ss(-.1, .5, y))[:, None]
        return f
    g.borrow(EDGE, split=0, stray=0, ao=.7)
    g.borrow(INNER, bell(.84, .34, 1.3, .74), split=1, stray=1, ao=.72, wide=1.3, blunt=.9, cut=lambda k: .60 + r.uniform(-.03, .03))
    g.borrow(BACK, bell(1.0 + .20 * air, .46 + .08 * air, 1.25, .60), split=3, stray=2, wide=1.2, blunt=.8, cut=lambda k: .585 + r.uniform(-.035, .035))
    # 两侧：接住刘海和身后那片中间的缝。右边盖着耳朵，左边绕到耳后
    for a, y, k, fl, w in ((-80, -1.62, 1.02, .34, .24), (-97, -1.78, 1.02, .38, .27), (96, -1.70, 1.05, .38, .25), (108, -1.80, 1.02, .38, .26)):
        g.lock(g.path([(a * .2, 86, .05), (a * .75, 72, .15), (a, 50, .17), (a, 24, .15), round_(a, -.30, 1.10), round_(a, -.80, 1.06 + .24 * air), round_(a, -1.25, k * .97 + .22 * air), round_(a, (y - 1.25) / 2 - .05, k + fl * .35 + .22 * air), round_(a, y, k + fl * 1.3 + .30 * air)], 20), w, thick=.35, root=.5, belly=.6, layer=.5, split=3, stray=3)
    crown(g, ((104, .24), (128, .24), (256, .24), (232, .24)), (.15, .13, .15, .155, .11, .10))
    crown(g, ((148, .20), (180, .26), (212, .20)), (.17, .15, .165, .17, .115, .10))
    g.borrow(FRINGE, sweep(20), split=2, stray=2, wide=1.05)
    return g.done()


COMB_UP = [
    [(1, 60, .02), (14, 74, .12), (100, 85, .15), (172, 62, .15), (178, 43, .14)],
    [(34, 52, .02), (58, 60, .12), (110, 64, .15), (156, 53, .15), (177, 41, .14)],
    [(58, 34, .02), (82, 42, .11), (120, 48, .14), (158, 45, .14), (176, 39, .14)],
    [(76, 12, .02), (100, 22, .10), (132, 33, .12), (162, 37, .13), (176, 37, .14)],
    [(112, 2, .02), (130, 12, .09), (150, 23, .11), (168, 31, .12), (177, 35, .14)],
    [(150, -26, .02), (156, -8, .08), (164, 9, .10), (173, 24, .12), (179, 34, .14)],
    [(179, -33, .02), (179, -14, .08), (179, 5, .10), (179, 22, .12), (180, 33, .14)]]


COMB_SIDE = [
    [(28, 50, .02), (46, 50, .10), (72, 42, .12), (94, 32, .13), (108, 26, .14)],
    [(2, 66, .02), (30, 68, .10), (72, 58, .13), (98, 40, .14), (110, 28, .14)],
    [(4, 84, .02), (70, 80, .11), (104, 60, .13), (112, 42, .14), (113, 29, .14)],
    [(178, 70, .02), (155, 64, .11), (134, 50, .13), (120, 37, .14), (115, 27, .14)],
    [(179, 40, .02), (162, 40, .10), (142, 36, .12), (126, 30, .13), (116, 25, .14)],
    [(179, 8, .02), (162, 14, .08), (143, 18, .11), (127, 21, .13), (116, 22, .14)],
    [(178, -30, .02), (160, -14, .07), (142, 0, .09), (126, 12, .12), (115, 20, .14)],
    [(120, -8, .02), (120, 0, .06), (118, 8, .09), (115, 14, .12), (113, 19, .14)],
    [(76, 10, .02), (86, 12, .06), (96, 15, .09), (105, 18, .12), (110, 21, .14)]]


def comb_locks(g, guides, sd, n=11):
    """梳紧的那一片，成束的：底下一层宽的不露头皮，上头一层窄的分出一绺绺，束和束之间留着沟。"""
    f = g.loom(guides, sd)
    g.strokes(f, n, .80, 0, .3, thick=.22, root=.75, belly=.35, tip=.30, split=0, stray=0, ao=.85)
    g.strokes(f, n + 3, .62, .030, .6, thick=.30, root=.55, belly=.45, tip=.45, split=1, stray=1, spread=.2)


def tuft(g, axis, fat, n=9, wave=.05, flip=.0, tip=.75, neat=False):
    """扎起来的一把，成束的：中间一圈粗的，外头一圈细的错开长短，梢头收尖、往外撇一点。neat 不撒碎丝、少劈小束，梢头是一把整的尖。axis 中间那根线，fat 每一点多粗。"""
    A, w = np.array(axis, float), np.array(fat, float)
    d = unit(np.gradient(A, axis=0))
    x = np.repeat(unit(np.cross(d[:1], [.05, .1, 1.0])), len(A), 0)
    for i in range(1, len(A)):  # 顺着弯一路推过去。每一点各算各的，弯过九十度就翻个面，辫子在那儿拧成一节一节
        x[i] = unit(x[i - 1] - d[i] * (x[i - 1] @ d[i]))
    y = np.cross(d, x)
    ring = lambda k: g.loom([[(*(A[i] + (x[i] * np.cos(t) + y[i] * np.sin(t)) * w[i] * k), 1) for i in range(len(A))] for t in np.linspace(0, 2 * np.pi, 13)])
    c = PchipInterpolator(np.linspace(0, 1, len(A)), A, axis=0)
    at, face = ring(1.0)

    def out(u, t):  # 朝外：离中间那根线远的那一面
        P = at(u, t)
        return unit(P - c(t))
    for k, up, m, end, la in ((.62, 0, n - 3, (.82, .94), .3), (1.0, 0, n, (.93, 1.0) if neat else (.88, 1.0), .5), (1.0, .035, n - 2, (.86, .98) if neat else (.72, .98), .8)):
        f = ring(k)
        at = f[0]
        g.strokes((f[0], out), m, .74 if k == 1.0 else .9, up, la, (0, 1), end, wave, 17, thick=.42, root=.35, belly=.45, tip=tip, split=1 if neat else 2, stray=0 if neat else 2, spread=.10 if neat else .45, lift=flip, reach=.16 if neat else .62)


def round_(az, y, k=1.0, back=0.0):
    """垂下来的头发在头外头绕一圈的哪个位置：az 朝哪边，y 多高，k 离轴心多远。"""
    a = np.radians(az)
    return (1.03 * k * float(np.sin(a)), y, -.12 + 1.09 * k * float(np.cos(a)) + back, 1)


def girl_bun(sc, seed=5, low=-.24, size=.46, part=9, brow=0):
    """盘发（chignon）：偏分，两边松松地盖过耳朵上沿往后收，在后颈上头盘成一个髻，鬓边、后颈落几根碎的。low 髻的高低，size 多大，brow 发际线往下压几度。"""
    g = Groom(sc, hairline(front=49 - brow, temple=36 - brow * .7, burn=-2, ear=5, nape=-34), seed)
    r = g.r
    g.cap(band=lambda az: np.interp(np.abs(az), [0, 40, 62, 93, 120, 180], [6, 7, 9, 9, 8, 8]))
    g.seam([(part, 52 - brow), (part, 62), (part + 1, 72), (part + 6, 82)], .024)
    B = np.array([0, low, -.99 - .25 * low])
    knot = lambda x, y: (float(B[0] + x * size), float(B[1] + y * size), float(B[2] + .02), 1)
    for sd in (1, -1):
        a0 = part
        f = g.loom([
            [(a0, 51 - brow, .02), (a0 + 14 * sd, 54 - brow, .12), (42 * sd, 42 - brow * .9, .17), (70 * sd, 22 - brow * .5, .14), (98 * sd, 6, .15), (128 * sd, -8, .13), (156 * sd, -17, .12), knot(.30 * sd, .10)],
            [(a0, 60, .02), (a0 + 20 * sd, 63, .11), (56 * sd, 52, .15), (84 * sd, 33, .14), (110 * sd, 14, .14), (138 * sd, -2, .12), (160 * sd, -12, .12), knot(.26 * sd, .30)],
            [(a0, 70, .02), (a0 + 34 * sd, 72, .12), (82 * sd, 60, .15), (108 * sd, 41, .14), (130 * sd, 20, .13), (150 * sd, 3, .12), (166 * sd, -8, .12), knot(.18 * sd, .50)],
            [(a0 * 2, 80, .02), (84 * sd, 79, .13), (128 * sd, 64, .15), (144 * sd, 42, .14), (156 * sd, 20, .13), (166 * sd, 4, .12), knot(.10 * sd, .62)],
            [(170 * sd, 83, .03), (176 * sd, 68, .13), (177 * sd, 46, .14), (178 * sd, 24, .13), (179 * sd, 6, .12), knot(.0, .66)]])
        lk = g.bundle(np.linspace(.04, .97, 9), up=.022, jit=.04, turn=sd)
        g.weave(f, lk, 26, "full", .165, 0, .2, gather=.10, cut=(.97, 1.0), steps=15, taper=.1, v=(0, .85))
        g.weave(f, lk, 36, "full", .110, .020, .5, gather=.35, cut=(.95, 1.0), wave=.022, steps=15, taper=.2, v=(0, .9), loose=.008)
        g.weave(f, lk, 26, "mid", .085, .036, .8, gather=.40, cut=(.92, 1.0), roll=.2, wave=.03, steps=14, taper=.3, v=(0, .9), loose=.018)
        g.weave(f, lk, 12, "thin", .060, .048, 1.0, gather=.3, cut=(.6, 1.0), roll=.3, wave=.04, steps=12, loose=.035)
        # 额角往两边斜下来的碎刘海，把额头收窄，梢头搭到耳朵前头
        b = g.loom([[(a0, 53 - brow, .03), (a0 + 9 * sd, 54 - brow, .15), (29 * sd, 36 - brow, .20), (47 * sd, 15 - brow * .6, .16), (62 * sd, 2, .12), (72 * sd, -10, .12)],
                    [(a0, 57 - brow, .03), (a0 + 14 * sd, 58 - brow, .15), (40 * sd, 43 - brow, .18), (59 * sd, 22 - brow * .6, .15), (72 * sd, 3, .12), (80 * sd, -8, .12)]])
        lb = g.bundle([.2, .75], end=[.90, 1.0], up=.012, jit=.03, turn=sd)
        g.weave(b, lb, 12, "mid", .070, .015, .7, gather=.65, cut=(.86, 1.0), roll=.2, steps=13, taper=.6, loose=.012)
        g.weave(b, lb, 9, "thin", .050, .028, 1.0, gather=.5, cut=(.70, 1.0), roll=.3, curl=.08, steps=12, taper=.6, loose=.03)
        # 鬓角垂下来的一缕
        b = g.loom([[(a0 + 6 * sd, 52, .02), (30 * sd, 46, .12), (52 * sd, 28, .13), (66 * sd, 6, .10), (72 * sd, -14, .10), (74 * sd, -30, .14)], [(a0 + 8 * sd, 55, .02), (34 * sd, 49, .12), (58 * sd, 30, .13), (72 * sd, 7, .10), (78 * sd, -12, .10), (80 * sd, -26, .14)]])
        g.weave(b, g.bundle([.5], up=.01, jit=.02, turn=sd), 8, "thin", .050, .02, 1.0, gather=.6, cut=(.75, 1.0), roll=.3, curl=.10, steps=12, taper=.6, loose=.02)
    # 髻：一股一股绕着后头那根轴盘，外圈低、里圈高，盘成个扁圆
    for rho, n, w, kind, up in ((.94, 16, .150, "full", 0), (.72, 14, .150, "full", .02), (.46, 12, .140, "full", .03), (.86, 14, .100, "mid", .035), (.58, 12, .100, "mid", .05), (.30, 8, .110, "mid", .05), (.80, 8, .070, "thin", .06)):
        t0 = np.arange(n) / n * 2 * np.pi + r.uniform(0, .3, n)
        t = t0[:, None] + np.linspace(0, 1.9, 12)[None]
        q = rho * (1 - .16 * np.linspace(0, 1, 12))[None] + .03 * np.sin(t * 3 + rho * 9)
        O = np.stack([np.cos(t) * q, np.sin(t) * q, -np.sqrt(np.clip(1.08 - q ** 2, .02, 1)) * .80], -1)
        P = B + O * size * (1 + up)
        g.cards(P, np.full(n, w * size / .36), kind, .1, layer=.6, taper=.25, out=unit(O * [1, 1, 1.5]), hug=0, v=(.1, .9))
    fuzz(g, 150, lambda az, el: np.stack([np.sign(az - part) * .9, np.full(len(az), .5), np.full(len(az), -.6)], 1), lo=.10, hi=.22, band=6, side=60)
    return g.done()


def bangs(g, half=38, low=-6, thin=1.0):
    """齐刘海往两边散一点：从头顶前头铺下来，搭到眉毛上，梢头往里扣，不是一刀切。thin 小于 1 是透着额头的薄刘海。"""
    f = g.loom([[(a * .30, 72, .03), (a * .55, 63, .15), (a * .85, 46, .21), (a, 27, .19), (a * 1.06, 9, .13), (a * 1.08, low - abs(a) * .10, .10)] for a in np.linspace(-half, half, 7)])
    lk = g.bundle([.06, .24, .41, .58, .75, .93], end=[1.0, .95, .98, .93, .97, 1.0], up=.03, jit=.03)
    g.weave(f, lk, int(26 * thin), "full", .115, 0, .3, gather=.30, cut=(.84, .94), curl=.10, steps=12, taper=.5, loose=.01)
    g.weave(f, lk, int(40 * thin), "mid", .085, .022, .6, gather=.60, cut=(.86, 1.0), roll=.15, curl=.12, steps=13, taper=.7, loose=.014)
    g.weave(f, lk, 26, "thin", .060, .040, 1.0, gather=.40, cut=(.78, 1.05), roll=.3, wave=.03, curl=.12, steps=12, loose=.03)


def tail(g, axis, fat, n=1.0, wave=.06):
    """一把扎起来的头发：axis 是中间那根线走过的点（头半径为 1），fat 每一点多粗。"""
    A, w = np.array(axis, float), np.array(fat, float)
    d = unit(np.gradient(A, axis=0))
    x = unit(np.cross(d, [.05, .1, 1.0]))
    x = np.where((x @ x[0])[:, None] < 0, -x, x)
    y = np.cross(d, x)
    f = g.loom([[(*(A[i] + (x[i] * np.cos(t) + y[i] * np.sin(t)) * w[i]), 1) for i in range(len(A))] for t in np.linspace(0, 2 * np.pi, 13)])
    lk = g.bundle(np.linspace(.04, .96, 9), end=g.r.uniform(.90, 1.0, 9), up=.03, jit=.05)
    g.weave(f, lk, int(26 * n), "full", .150, -.05, .2, gather=.20, cut=(.86, .97), wave=wave * .5, steps=15, taper=.4)
    g.weave(f, lk, int(34 * n), "full", .110, .0, .5, gather=.55, cut=(.84, 1.0), wave=wave, steps=15, taper=.6, loose=.015)
    g.weave(f, lk, int(30 * n), "mid", .085, .03, .8, gather=.65, cut=(.74, 1.03), roll=.2, wave=wave * 1.3, steps=15, taper=.7, loose=.03)
    g.weave(f, lk, int(14 * n), "thin", .060, .05, 1.0, gather=.4, cut=(.60, 1.05), roll=.4, wave=wave * 1.5, steps=13, loose=.06)


def comb(g, guides, sd):
    """从发际线往扎头发的地方梳紧的那一片。"""
    f = g.loom(guides, sd)
    lk = g.bundle(np.linspace(.04, .97, 9), up=.018, jit=.03, turn=sd)
    g.weave(f, lk, 28, "full", .165, 0, .2, gather=.10, cut=(.98, 1.0), steps=13, taper=.1, v=(0, .85))
    g.weave(f, lk, 36, "full", .110, .016, .5, gather=.35, cut=(.97, 1.0), wave=.018, steps=13, taper=.2, v=(0, .9), loose=.006)
    g.weave(f, lk, 26, "mid", .080, .030, .8, gather=.40, cut=(.94, 1.0), roll=.2, wave=.025, steps=12, taper=.3, v=(0, .9), loose=.014)
    g.weave(f, lk, 8, "thin", .055, .040, 1.0, gather=.3, cut=(.5, 1.0), roll=.3, wave=.04, steps=11, loose=.03)


def whisker(g, sd):
    """耳朵前头落下来的一缕。"""
    b = g.loom([[(20, 56, .03), (44, 44, .15), (60, 24, .14), (68, 2, .11), (72, -18, .11), (73, -34, .16)], [(24, 58, .03), (50, 47, .15), (66, 26, .14), (74, 3, .11), (78, -16, .11), (79, -30, .16)]], sd)
    g.weave(b, g.bundle([.5], up=.01, jit=.02, turn=sd), 12, "mid", .055, .01, .9, gather=.6, cut=(.80, 1.0), roll=.25, curl=.12, steps=12, taper=.65, loose=.018)


def girl_ponytail(sc, seed=11):
    """高马尾（high ponytail）：四周往后上方梳到一处扎起来，薄刘海，耳前各落一缕。"""
    g = Groom(sc, hairline(front=48, temple=35, burn=-2, ear=5, nape=-34), seed)
    g.cap(band=lambda az: np.interp(np.abs(az), [0, 40, 62, 93, 120, 180], [6, 7, 9, 9, 8, 8]))
    for sd in (1, -1):
        comb(g, [
            [(1, 60, .02), (14, 74, .10), (100, 85, .12), (172, 62, .12), (178, 43, .13)],
            [(34, 52, .02), (58, 60, .10), (110, 64, .12), (156, 53, .12), (177, 41, .13)],
            [(58, 34, .02), (82, 42, .09), (120, 48, .11), (158, 45, .12), (176, 39, .13)],
            [(76, 12, .02), (100, 22, .08), (132, 33, .10), (162, 37, .11), (176, 37, .13)],
            [(112, 2, .02), (130, 12, .07), (150, 23, .09), (168, 31, .11), (177, 35, .13)],
            [(150, -26, .02), (156, -8, .06), (164, 9, .08), (173, 24, .10), (179, 34, .13)],
            [(179, -33, .02), (179, -14, .06), (179, 5, .08), (179, 22, .10), (180, 33, .13)]], sd)
        whisker(g, sd)
    tail(g, [(0, .66, -.86), (0, .74, -1.12), (0, .62, -1.42), (0, .22, -1.62), (0, -.32, -1.64), (0, -.86, -1.54), (0, -1.32, -1.44), (0, -1.62, -1.34)], [.10, .20, .33, .41, .42, .37, .26, .08])
    bangs(g, thin=.75)
    fuzz(g, 70, lambda az, el: np.stack([np.sign(az) * .5, np.full(len(az), .3), np.full(len(az), -.6)], 1), lo=.10, hi=.22, band=6, side=75)
    return g.done()


def girl_high(sc, seed=11):
    """阿蘅十五六岁：高马尾。前头还是她那排往右斜的刘海，两鬓各落一束长的，别的梳到脑后高高扎一把，发梢往外翘。"""
    g = Groom(sc, hairline(front=46, temple=36, burn=2, ear=8, nape=-34), seed)
    g.crowd = 90.0
    g.cap(band=lambda az: np.interp(np.abs(az), [0, 40, 62, 93, 120, 180], [6, 7, 9, 10, 8, 8]))
    for sd in (1, -1):
        comb_locks(g, COMB_UP, sd)
        temple_lock(g, sd)
    # 马尾甩到她左边肩膀外头：正面看也露着，涂黑了和别的岁数分得开
    # 先往上翘过头顶再落下来：头的轮廓一边高一边低，不是个圆顶
    tuft(g, [(0, .82, -.80), (.14, 1.26, -1.04), (.52, 1.62, -1.20), (1.04, 1.52, -1.26), (1.46, .96, -1.22), (1.66, .20, -1.14), (1.70, -.50, -1.06), (1.92, -1.02, -1.02)], [.12, .22, .33, .40, .41, .35, .26, .14], n=8, flip=.10, tip=.58, neat=True)
    ridge(g, ((180, .24), (152, .24), (208, .24), (124, .22), (236, .22), (100, .18), (260, .18)), 46)
    g.borrow(FRINGE, sweep(20), split=2, stray=2, wide=1.05)
    return g.done()


COMB_LOW = [  # 从偏分的那条线松松地盖过耳朵上沿，往后收到后颈上头
    [(10, 52, .02), (26, 54, .13), (50, 42, .18), (76, 20, .16), (102, 4, .16), (132, -8, .14), (160, -15, .13), (178, -17, .14)],
    [(10, 62, .02), (34, 63, .13), (66, 50, .17), (92, 30, .16), (118, 12, .15), (144, -3, .13), (165, -10, .13), (179, -11, .14)],
    [(10, 74, .02), (54, 73, .14), (94, 58, .17), (120, 38, .16), (140, 17, .15), (158, 1, .14), (171, -5, .13), (179, -6, .14)],
    [(20, 84, .02), (110, 78, .15), (142, 58, .17), (158, 36, .16), (168, 16, .15), (175, 4, .14), (178, -1, .14), (179, -2, .15)],
    [(172, 84, .03), (178, 68, .16), (179, 48, .16), (179, 30, .16), (179, 14, .15), (179, 6, .15), (179, 3, .15), (179, 1, .15)]]


COMB_NAPE = [  # 耳朵后头、后颈那一窄条另外往上拢；和上头那片连成一张面，会从额角甩过来
    [(100, -2, .02), (112, -12, .08), (124, -19, .10), (136, -24, .11), (148, -27, .11), (159, -26, .12), (170, -22, .13), (178, -18, .14)],
    [(94, 9, .02), (110, 3, .10), (124, -4, .12), (138, -10, .12), (150, -14, .12), (161, -15, .13), (171, -14, .13), (178, -12, .14)]]


def coil(g, B, size, turns=1.35, n=3, flat=.62, ax=(0, -.25, -1.0)):
    """髻：几股粗的绕着一根轴盘，一圈压一圈，中间收进去。B 是髻心，size 多大，ax 髻朝哪边鼓。"""
    B = np.array(B, float)
    ax = unit(np.array(ax, float))
    x = unit(np.cross([0, 1.0, 0], ax)) if abs(ax[1]) < .9 else np.array([1.0, 0, 0])
    y = np.cross(ax, x)
    for k, (rho, fat, high) in enumerate(((.88, .40, .10), (.86, .34, .34), (.52, .38, .62), (.24, .30, .74))):
        for i in range(n if k < 3 else 2):
            z = np.linspace(0, 1, 20)
            t = 2 * np.pi * (i / n + turns * z / n * 1.6) + k * .7
            q = rho * (1 - .20 * z)
            O = np.cos(t)[:, None] * x + np.sin(t)[:, None] * y
            P = B + (O * (q * size)[:, None] + ax * (size * flat * high * (1 + .06 * np.sin(z * 3)))[:, None])
            face = unit(O * (.35 + .75 * q)[:, None] + ax * (1.05 - .55 * q)[:, None])
            g.lock(P, fat * size, thick=.75, root=.55, belly=.5, tip=.55, layer=.4 + .12 * k, split=3, spread=.30, stray=2, face=face)


def girl_knot(sc, seed=5, low=-.30, size=.44, turn=26, short=1.0, front=46, wisps=1):
    """阿蘅四十往后：偏分松松地拢到后颈上头盘一个髻。前头还是她那排往右斜的刘海，长了，拨开露一点额头；两鬓各落一束，后颈几根碎的。"""
    g = Groom(sc, hairline(front=front, temple=36, burn=2, ear=8, nape=-34), seed)
    g.crowd = 90.0
    r = g.r
    g.cap(band=lambda az: np.interp(np.abs(az), [0, 40, 62, 93, 120, 180], [6, 7, 9, 10, 8, 8]))
    for sd in (1, -1):
        comb_locks(g, COMB_NAPE, sd, 3)
        comb_locks(g, COMB_LOW, sd, 9)
        temple_lock(g, sd, -1.10 * short, .13)
        for i in range(wisps):  # 后颈没拢住的
            a = sd * r.uniform(135, 168)
            g.lock(g.path([(a, -14, .02), (a, -24, .07), round_(a, -.72, .62), round_(a + 6 * sd, -.98 - .2 * r.random(), .62)], 12), .055, thick=.4, root=.6, belly=.4, layer=.6, split=1, stray=1, lift=.08)
    coil(g, (0, low, -1.12), size)
    ridge(g, ((180, .24), (152, .24), (208, .24), (124, .22), (236, .22), (100, .18), (260, .18)), 20)
    g.borrow(FRINGE, sweep(turn), split=2, stray=2, wide=1.05, cut=lambda k: short)
    return g.done()


def temple_lock(g, sd, y=-1.25, w=.15):
    """鬓角一束长的，收着脸，盖住刘海和梳上去那片中间的缝。"""
    g.lock(g.path([(34 * sd, 66, .06), (50 * sd, 54, .15), (62 * sd, 34, .15), (70 * sd, 10, .12), round_(72 * sd, -.42, .98), round_(70 * sd, -.85, .96), round_(66 * sd, y, 1.0)], 18), w, thick=.40, root=.5, belly=.5, layer=.7, split=1, stray=0, lift=.06, spread=.16, reach=.18)
    g.lock(g.path([(48 * sd, 60, .06), (66 * sd, 46, .13), (78 * sd, 24, .13), (82 * sd, 4, .11), round_(82 * sd, -.35, 1.0), round_(80 * sd, y * .72, 1.02)], 16), w * .8, thick=.40, root=.5, belly=.5, layer=.6, split=1, stray=0, lift=.05, spread=.16, reach=.18)


PIG = [(.72, .84, -.34), (.90, 1.10, -.42), (1.12, 1.25, -.58), (1.34, 1.18, -.80), (1.48, .92, -.98), (1.56, .58, -1.08), (1.66, .30, -1.10)]  # 冲天的小辫：先往上，再往外、往后落；只往外的话侧面被头挡住，跟没扎一样


def girl_pigtails(sc, seed=21, high=1.0):
    """阿蘅五六岁：头顶两边各一只翘翘的小辫（high 扎多高，0 是齐眼睛两侧，1 在头顶两边，冲天），前头是短一截的斜刘海，长大以后还是这一排。"""
    g = Groom(sc, hairline(front=46, temple=36, burn=2, ear=8, nape=-34), seed)
    g.crowd = 90.0
    g.cap(band=lambda az: np.interp(np.abs(az), [0, 40, 62, 93, 120, 180], [6, 7, 9, 10, 8, 8]))
    for sd in (1, -1):
        comb_locks(g, [[(a, e + 24 * high * (j / 4) ** 1.2, o) for j, (a, e, o) in enumerate(q)] for q in COMB_SIDE], sd, 12)
        temple_lock(g, sd, -.72, .13)
        x = lambda a, b, c: (a * sd, b, c)
        low, top = [(.90, .42, -.38), (1.10, .47, -.44), (1.30, .38, -.48), (1.44, .12, -.48), (1.50, -.20, -.44), (1.52, -.50, -.38), (1.60, -.76, -.32)], PIG
        tuft(g, [x(*(np.array(a) * (1 - high) + np.array(b) * high)) for a, b in zip(low, top)], [.13, .21, .29, .33, .30, .23, .14], n=7, flip=.08, tip=.62, neat=True)
    for sd in (1, -1):
        for a, top in ((16, 0), (40, 0), (66, 0)):
            b = 180 - a
            g.lock(g.path([(a * .3 * sd, 78, .19), (90 * sd * (1 if a > 30 else 1.6), 84, .22), ((b * .72 + 30) * sd, 66, .20), (118 * sd, 46, .17), (112 * sd, 30, .15)], clear=.08), .19, thick=.22, root=.45, belly=.45, tip=.6, layer=.65, split=2, stray=1, spread=.25)
    g.borrow(FRINGE, sweep(16), split=2, stray=1, wide=1.12, cut=lambda k: .90)
    return g.done()


def girl_twin(sc, seed=21):
    """羊角辫：中分到后脑，两边各扎一把，辫梢往外翘再垂下来，齐刘海。"""
    g = Groom(sc, hairline(front=47, temple=34, burn=-2, ear=5, nape=-34), seed)
    g.cap(band=lambda az: np.interp(np.abs(az), [0, 40, 62, 93, 120, 180], [6, 7, 9, 9, 8, 8]))
    for sd in (1, -1):
        comb(g, COMB_SIDE, sd)
        x = lambda a, b, c: (a * sd, b, c)
        tail(g, [x(.92, .44, -.38), x(1.10, .52, -.45), x(1.34, .46, -.50), x(1.50, .16, -.50), x(1.54, -.24, -.44), x(1.48, -.60, -.36), x(1.40, -.84, -.30)], [.09, .15, .23, .27, .24, .16, .05], n=.7)
    g.seam([(180, 82), (180, 60), (180, 35), (180, 10), (180, -14)], .022)
    bangs(g, half=42, low=-4)
    fuzz(g, 70, lambda az, el: np.stack([np.sign(az) * .5, np.full(len(az), .3), np.full(len(az), -.4)], 1), lo=.10, hi=.22, band=6, side=75)
    return g.done()


# —————————————————————————— 街坊的头：先定剪影，全涂黑了也认得出是谁

def row(g, az, top, end, off, w, lift=.0, flick=.10, out=.0, **kw):
    """一圈往下顺的短束：az 一串方位，从 top 度走到 end 度，离头皮 off。"""
    r, split = g.r, kw.pop("split", 1)
    for a in az:
        j = r.uniform(-3, 3, 4)
        e = end(a) if callable(end) else end
        t = top(a) if callable(top) else top
        g.lock(g.path([(a, t, .02), (a + j[0], t - (t - e) * .25, off * .9), (a + j[1], (t + e) / 2, off), (a + j[2], e + (t - e) * .18, off * .9 + out * .5), (a + j[3], e + j[0], off * .7 + out)]), w, lift=lift, flick=r.uniform(-flick, flick), split=split, stray=0, **kw)


def buzz(sc, seed=3, front=54, sides=.05, top=.11, capped=False):
    """推子推过的短发：两边贴着皮，头顶一层立着的短茬，前额一排齐齐的，额角方。capped 是戴着帽子的：头顶那层不长，只留帽檐底下露出来的。"""
    g = Groom(sc, hairline(front=front, temple=front - 12, burn=-4, ear=12, nape=-30), seed)
    g.crowd = 60.0
    r = g.r
    g.cap(off=.030, band=lambda az: np.interp(np.abs(az), [0, 40, 62, 76, 100, 122, 180], [6, 7, 10, 12, 12, 16, 18]))
    side = lambda a: np.interp(abs((a + 180) % 360 - 180), [60, 80, 105, 130, 180], [6, 14, 14, -8, -26])
    row(g, np.arange(64, 300, 15), 46, side, sides, .17, layer=.3, split=0, thick=.25)
    if not capped:
        row(g, np.arange(56, 308, 15), 64, lambda a: side(a) + 24, sides + .02, .18, layer=.4, split=0, thick=.25)
    if capped:
        return g.done()
    # 头顶：从前往后一排排立着的短束，梢头朝上朝前，剪出来是平的
    for el, n, h in ((front + 3, 9, top * 1.25), (front + 15, 9, top * 1.15), (front + 26, 7, top)):
        for a in np.linspace(-62, 62, n) + r.uniform(-3, 3, n):
            g.lock(g.path([(a, el + 8, .02), (a * .97, el + 5, h * .75), (a * .95, el - 1, h * 1.2), (a * .93, el - 7, h * .95)], 9, clear=.03), .15, thick=.45, root=.7, belly=.45, tip=.6, layer=.7, split=2, stray=0, spread=.35)
    for a in np.linspace(80, 280, 9):
        g.lock(g.path([(a * .3, 88, .04), (a, 80, top), (a, 66, top * .9), (a, 50, sides + .03)], 9, clear=.03), .24, thick=.30, root=.6, belly=.5, tip=.6, layer=.5, split=1, stray=0)
    return g.done()


def bald(sc, seed=5, over=3, beard=0.0, thick_=.10):
    """谢了顶的：头顶光着，只剩两边和后脑一圈，几缕从一边梳过来盖着（地方支援中央）。beard 下巴上一撮胡子多长。"""
    g = Groom(sc, hairline(front=88, temple=46, burn=-10, ear=12, nape=-34), seed)
    g.crowd = 60.0
    r = g.r
    side = lambda a: np.interp(abs((a + 180) % 360 - 180), [60, 72, 80, 105, 130, 180], [-6, 0, 15, 14, -14, -34])
    crownline = lambda a: np.interp(abs((a + 180) % 360 - 180), [60, 75, 100, 140, 180], [30, 40, 46, 44, 40])
    for k, (off, w) in enumerate(((thick_ * .5, .20), (thick_, .17), (thick_ * 1.35, .13))):
        az = np.arange(62 + 5 * k, 299, 13)
        row(g, az, lambda a: crownline(a) - 5 * k + r.uniform(-7, 7), lambda a: side(a) + 5 * k * (k > 1), off, w, layer=.3 + .2 * k, flick=.16, split=1 if k else 0, thick=.40, root=.12, belly=.5, tip=.75)
    for i in range(over):
        e = 62 + i * 9
        g.lock(g.path([(88, 40 + i * 3, .02), (72, e, .022), (30, e + 9 + i * 2, .024), (-30, e + 9 + i * 2, .024), (-66, e + 1, .022), (-86, 46 + i * 3, .02)], 17, clear=.020), .055, thick=.22, root=.6, belly=.4, tip=.8, layer=.8, split=1, stray=0, spread=.3)
        g.parts[-1]["uv2"][:, 1] *= .1
    if beard:
        goatee(g, beard)
    return g.done()


def goatee(g, long, wide=.17):
    """下巴上一撮山羊胡，上唇两撇。跟着头走。"""
    r = g.r
    chin = -52
    for x in np.linspace(-1, 1, 5):
        first = len(g.parts)
        a = x * 13
        P = g.sc.on(np.array([a]), np.array([chin + 3 * abs(x)]), np.array([.0]))[0]
        q = lambda dx, dy, dz: (P[0] + dx, P[1] + dy, P[2] + dz, 1)
        g.lock(g.path([q(0, .05, -.02), q(.01 * x, -.03, .05), q(-.03 * x, -long * .5, .06), q(-.10 * x, -long * (1 - .25 * abs(x)), .02)], 11, clear=.0), .085, thick=.6, root=.55, belly=.35, tip=.9, layer=.7, split=1, stray=0, face=np.tile([0, .1, 1.0], (11, 1)))
        for p in g.parts[first:]:
            p["n"] = np.tile(unit(np.array([.25 * x, .75, .65])), (len(p["n"]), 1))   # 朝上朝前：不落进下巴的影子里
            p["free"] = 1.0


def perm(sc, seed=7, big=.27, front=47):
    """大姨的烫头：一头小卷，蓬起来一圈，剪影是一朵云。每个卷是一束拧回来的短钩子。"""
    g = Groom(sc, hairline(front=front, temple=36, burn=0, ear=6, nape=-34), seed)
    g.crowd = 120.0
    r = g.r
    g.cap(off=.06, band=lambda az: np.interp(np.abs(az), [0, 40, 62, 93, 120, 180], [6, 7, 9, 9, 8, 8]))
    az, el = g.roots(92, low=-1)
    for lay, (hi, w) in enumerate(((big * .55, .22), (big, .20))):
        for a, e in zip(az, el):
            if lay == 0 and r.random() < .35:
                continue
            n = ball(a, e)
            low = np.clip((e + 30) / 90, 0, 1)
            h = hi * (.72 + .45 * low) * r.uniform(.88, 1.12)
            P0 = g.sc.on(np.array([a]), np.array([e]), np.array([.02]))[0]
            down = unit(np.array([0, -1.0, 0]) + n * .15 - n * (n @ np.array([0, -1.0, 0])))
            sd = unit(np.cross(n, down)) * (1 if r.random() < .5 else -1)
            dr = unit(down * r.uniform(.6, 1) + sd * r.uniform(.25, .9))
            R = .135 * r.uniform(.85, 1.2)
            t = np.linspace(-.3, 2 * np.pi * .80, 13)
            C = P0 + n * (h - R)
            P = C + n * (np.cos(t) * R)[:, None] + dr * (np.sin(t) * R * 1.15)[:, None] + np.cross(n, dr) * (.05 * t / 5)[:, None]
            P = np.vstack([P0 + n * .0, P0 + n * (h - R) * .7 - dr * R * .7, P])
            F = unit(np.vstack([n, n, P[2:] - C]) + 1e-6)
            g.lock(P, w * r.uniform(.8, 1.1), thick=.55, root=.5, belly=.45, tip=.45, layer=.35 + .4 * lay, split=1, stray=0, spread=.2, face=F, ao=.8 + .2 * lay)
            g.parts[-1]["uv2"][:, 1] *= .25
    return g.done()


COMB_BACK = [  # 大背头：从额头整个往后梳，收到后颈上头
    [(3, 45, .02), (6, 60, .15), (150, 86, .20), (176, 58, .18), (179, 24, .16), (180, -4, .15)],
    [(30, 43, .02), (46, 57, .15), (112, 66, .19), (154, 45, .17), (172, 16, .15), (179, -6, .15)],
    [(52, 30, .02), (74, 43, .14), (118, 43, .16), (150, 26, .15), (170, 4, .14), (178, -8, .15)],
    [(68, 9, .02), (94, 20, .12), (126, 17, .13), (152, 5, .13), (170, -6, .14), (178, -11, .15)],
    [(106, -3, .02), (126, -4, .10), (146, -7, .12), (164, -12, .13), (174, -14, .14), (178, -15, .15)],
    [(138, -28, .02), (150, -26, .08), (164, -23, .11), (173, -20, .13), (177, -19, .14), (179, -18, .14)]]


COMB_TOP = [  # 从额头、两鬓、后颈往上拢，收到头顶后头
    [(3, 45, .02), (6, 60, .15), (20, 80, .19), (176, 70, .18), (179, 56, .16)],
    [(30, 43, .02), (44, 58, .14), (90, 72, .18), (160, 64, .17), (178, 55, .15)],
    [(52, 30, .02), (72, 44, .13), (112, 56, .16), (154, 57, .16), (176, 53, .15)],
    [(68, 9, .02), (92, 24, .11), (126, 40, .14), (160, 49, .15), (176, 51, .15)],
    [(106, -3, .02), (124, 10, .09), (146, 28, .12), (166, 42, .14), (177, 49, .15)],
    [(138, -28, .02), (150, -10, .08), (162, 12, .11), (172, 32, .13), (178, 47, .15)],
    [(179, -33, .02), (179, -14, .08), (179, 7, .10), (179, 27, .12), (180, 45, .14)]]


def top_bun(sc, seed=8, size=.62, front=44, at=66.0):
    """阿蘅老了：头发全往上拢，头顶后头盘一个圆髻，正面看也冒出来，涂黑了一眼认得。鬓角松松落一绺，额前垂一小缕。"""
    g = Groom(sc, hairline(front=front, temple=36, burn=2, ear=8, nape=-34), seed)
    g.crowd = 90.0
    g.cap(band=lambda az: np.interp(np.abs(az), [0, 40, 62, 93, 120, 180], [4, 5, 8, 10, 8, 8]))
    for sd in (1, -1):
        comb_locks(g, COMB_TOP, sd, 10)
        g.lock(g.path([(20 * sd, 62, .05), (38 * sd, 54, .19), (54 * sd, 34, .20), (64 * sd, 10, .15), round_(68 * sd, -.40, 1.00), round_(66 * sd, -.78, 1.00)], 17, clear=.05), .12, thick=.4, root=.5, belly=.5, layer=.7, split=2, stray=0, lift=.05)
    g.lock(g.path([(0, front, .02), (0, front + 15, .17), (0, 80, .21), (180, 76, .20), (180, 62, .16)], 15, clear=.08), .24, thick=.3, root=.5, belly=.4, tip=.55, layer=.6, split=1, stray=0, spread=.25)
    g.lock(g.path([(-8, 56, .04), (-6, 58, .16), (4, 46, .20), (24, 32, .18), (44, 14, .15), (56, -4, .14)], 15, clear=.05), .11, thick=.42, root=.4, belly=.5, layer=.8, split=2, stray=0, lift=.05)
    B = np.asarray(sc.skin(np.array([180.0]), np.array([at]), .30)).reshape(-1, 3)[0]   # 髻心：从头皮往外量，后脑勺不是圆的
    coil(g, B, size, flat=.80, ax=(0, .80, -.60))
    return g.done()


def swept_bun(sc, seed=9, low=-.22, size=.46, front=45, soft=False):
    """老太太的发髻：额头全露出来，头发梳得光光的往后，后颈上头盘一个髻，鬓边漏下来两根。"""
    g = Groom(sc, hairline(front=front, temple=36, burn=2, ear=8, nape=-34), seed)
    g.crowd = 90.0
    g.cap(band=lambda az: np.interp(np.abs(az), [0, 40, 62, 93, 120, 180], [7, 8, 10, 10, 8, 8]))
    for sd in (1, -1):
        comb_locks(g, COMB_BACK, sd, 12)
        g.lock(g.path([(50 * sd, 40, .04), (64 * sd, 26, .11), (72 * sd, 6, .10), (76 * sd, -12, .10), (75 * sd, -26, .12)], 13), .05, thick=.4, root=.5, belly=.4, layer=.8, split=1, stray=0, lift=.05)
    g.lock(g.path([(0, front, .02), (0, front + 15, .17), (0, 80, .22), (180, 74, .22), (180, 48, .19), (180, 20, .16)], 17, clear=.08), .24, thick=.3, root=.5, belly=.4, tip=.55, layer=.6, split=1, stray=0, spread=.25)   # 正中一绺压住中缝
    if soft:                                          # 阿蘅老了：鬓角松松落一绺，额前垂一小缕
        for sd in (1, -1):
            g.lock(g.path([(20 * sd, 62, .05), (38 * sd, 54, .19), (54 * sd, 34, .20), (64 * sd, 10, .15), round_(68 * sd, -.40, 1.00), round_(66 * sd, -.78, 1.00)], 17, clear=.05), .12, thick=.4, root=.5, belly=.5, layer=.7, split=2, stray=0, lift=.05)
        g.lock(g.path([(-8, 56, .04), (-6, 58, .16), (4, 46, .20), (24, 32, .18), (44, 14, .15), (56, -4, .14)], 15, clear=.05), .11, thick=.42, root=.4, belly=.5, layer=.8, split=2, stray=0, lift=.05)
    coil(g, (0, low, -1.14), size)
    return g.done()


def shore(g, part, reach=(-34, 18), n=17):
    """分缝底下露着额头的那一截发际线：一小束一小束从发际线长出来，往后、往分缝两边倒，盖住贴头皮的底。
    不盖的话那儿是一条深色的平带子，像箍了个发箍。发际线本身长短错开，不许齐。"""
    r = g.r
    for i, a in enumerate(np.linspace(*[part + x for x in reach], n)):
        a = a + r.uniform(-1.2, 1.2)
        sd = 1 if a > part else -1
        e = float(g.line(np.array([a]))[0]) - r.uniform(5.0, 8.5)
        g.lock(g.path([(a, e, .012), (a + 2 * sd, e + 9, .075), (a + 7 * sd, e + 19, .125), (a + 15 * sd, e + 29, .14)], 10, clear=.03), .085 * r.uniform(.8, 1.25), thick=.26, root=.62, belly=.45, tip=.6, layer=.5, split=0, stray=1, spread=.2)


COMB_TWIST = [  # 全部往上拢到后脑勺高处，在那儿拧一卷；后颈整个露出来
    [(10, 52, .02), (26, 55, .13), (50, 50, .18), (78, 42, .17), (106, 38, .16), (134, 38, .16), (160, 40, .16), (176, 42, .17)],
    [(10, 62, .02), (34, 63, .13), (64, 56, .17), (92, 48, .16), (118, 44, .15), (144, 43, .15), (165, 44, .15), (177, 45, .16)],
    [(76, 12, .02), (88, 22, .10), (104, 30, .13), (122, 34, .14), (142, 36, .15), (160, 37, .15), (172, 38, .15), (178, 39, .16)],
    [(98, 4, .02), (110, 12, .08), (124, 20, .11), (140, 26, .13), (155, 30, .14), (167, 33, .15), (175, 35, .15), (179, 36, .16)],
    [(124, -14, .02), (134, -4, .08), (145, 7, .11), (156, 17, .13), (166, 24, .15), (173, 29, .16), (177, 32, .16), (179, 34, .17)],
    [(150, -28, .02), (156, -16, .08), (163, -3, .12), (169, 9, .15), (174, 19, .17), (177, 26, .18), (179, 31, .18), (179, 34, .18)],
    [(178, -33, .02), (178, -20, .10), (178, -6, .15), (178, 7, .18), (179, 18, .20), (179, 26, .20), (179, 31, .20), (179, 34, .19)]]


def low_chignon(sc, seed=5, front=45, tail=False, twist=False):
    """中年阿蘅：偏分，长刘海斜斜扫过额头收到颧骨，后头松松绾一个大髻，露在脖子外头，侧面一眼看得见。
    tail 改成一把搭在肩上；twist 改成拧上去、拿簪子别住（French twist）：后颈露着，梢头从上头散开。"""
    g = Groom(sc, hairline(front=front, temple=34, burn=2, ear=8, nape=-34), seed)
    g.crowd = 90.0
    g.cap(band=lambda az: np.interp(np.abs(az), [0, 40, 62, 93, 120, 180], [6, 7, 9, 10, 8, 8]))
    part = -16                                        # 从她右边分
    for sd in (1, -1):
        if twist:
            comb_locks(g, COMB_TWIST, sd, 11)
        else:
            comb_locks(g, COMB_NAPE, sd, 3)
            comb_locks(g, [[(a if i else 2, e, o) for i, (a, e, o) in enumerate(q)] for q in COMB_LOW], sd, 9)
        for a0, e1, w in ((4, 40, .24), (12, 36, .24), (22, 30, .22)):
            g.lock(g.path([(a0 * sd, 66, .04), ((a0 + 14) * sd, 62, .18), ((a0 + 34) * sd, e1 + 10, .21), ((a0 + 58) * sd, e1 - 6, .18), ((a0 + 84) * sd, e1 - 18, .15)], 15, clear=.05), w, thick=.32, root=.45, belly=.5, tip=.5, layer=.55, split=1, stray=0, lift=.02, spread=.25)
        temple_lock(g, sd, -1.02, .13)
    # 长的那边：从分缝拱起来，扫过额头，在颧骨边上往外一翘；短的那边两束
    for a0, w, k in ((0, .24, 1.0), (4, .23, .84), (9, .22, .66), (1, .15, .46)):
        g.lock(g.path([(part + a0, 62 + a0, .04), (part + a0 + 8, 58, .22), (part + a0 + 26, 43, .28), (part + a0 + 48, 24, .24), (part + a0 + 66, 2 + 14 * (1 - k), .18), (part + a0 + 80, -24 * k, .23)], 17, clear=.06), w, thick=.42, root=.4, belly=.45, tip=.8, layer=.75, split=2, stray=0, lift=.08, spread=.35)
    for a0, w, k in ((0, .20, 1.0), (4, .18, .72)):
        g.lock(g.path([(part - a0, 62 + a0, .04), (part - a0 - 6, 56, .19), (part - a0 - 20, 40, .23), (part - a0 - 34, 20, .19), (part - a0 - 46, -2 + 14 * (1 - k), .16), (part - a0 - 54, -24 * k, .20)], 17, clear=.06), w, thick=.42, root=.4, belly=.45, tip=.8, layer=.72, split=2, stray=0, lift=.07, spread=.35)
    crown(g, ((150, .19), (180, .22), (210, .19), (120, .17), (240, .17)), (.14, .16, .17, .17, .17, .15))
    shore(g, part)
    if twist:
        r = g.r
        for a, e, w, x in ((3, 26, .17, 12), (-7, 18, .19, -9), (14, 32, .15, 16), (-18, 28, .15, -12)):   # 分缝前头垂几绺短的，挡住发际线那道齐边
            g.lock(g.path([(part + a * .4, 66, .06), (part + a * .7, 59, .22), (part + a + x * .3, 50, .25), (part + a + x * .7, (e + 50) / 2, .21), (part + a + x * 1.3, e, .15)], 13, clear=.05), w, thick=.40, root=.5, belly=.45, tip=.85, layer=.8, split=1, stray=1, spread=.3)
        for a, w in ((-9, .22), (9, .22), (0, .25)):  # 从后颈拧上来的那一卷，竖着鼓出来
            g.lock(g.path([(180 + a * 1.6, -22, .06), (180 + a, -6, .24), (180 + a * .7, 10, .40), (180 + a * .5, 26, .47), (180 + a * .4, 40, .42), (180 + a * .4, 52, .28)], 15), w, thick=.62, root=.45, belly=.55, tip=.5, layer=.6, split=2, stray=1, spread=.2)
        B = np.array([0, .74, -.98])
        for i, (x, y, z, w) in enumerate(((-.98, .62, .10, .19), (-.66, .92, .04, .21), (-.26, 1.02, .10, .22), (.16, 1.10, -.02, .22), (.56, .86, .08, .20), (.92, .58, .02, .18), (-.40, .86, -.42, .16), (.34, .90, -.46, .16), (0, .70, -.70, .16))):
            k = r.uniform(.92, 1.06)                  # 梢头：先跟着那一卷往上，再散开、往下弯
            e = B + np.array([x, y, z]) * k * 1.34
            g.lock(g.path([(*(B + [x * .06, -.10, -.02]), 1), (*(B + [x * .16, .16, -.06]), 1), (*(B + np.array([x * .50, y * .62, z * .5 - .02]) * k), 1), (*(B + np.array([x * .88, y * .98, z * .8]) * k), 1), (*(e + [x * .20, -.02, 0]), 1), (*(e + [x * .34, -.20, z * .1]), 1)], 14, clear=.04), w, thick=.42, root=.55, belly=.40, tip=.78, layer=.8, split=2, stray=1, spread=.35)
            g.parts[-1]["uv2"][:, 1] *= .4
        for sd in (1, -1):                            # 后颈漏下来的碎发
            g.lock(g.path([(158 * sd, -26, .02), (156 * sd, -32, .07), round_(154 * sd, -.80, .60), round_(150 * sd, -1.02, .64)], 11), .05, thick=.4, root=.6, belly=.4, layer=.6, split=1, stray=1, lift=.06)
        return g.done()
    if tail:                                          # 松松一把搭在她右边肩膀上，和左边那片长刘海一高一低
        tuft(g, [(0, -.26, -1.02), (-.34, -.56, -1.24), (-.82, -.84, -1.12), (-1.18, -1.18, -.76), (-1.32, -1.62, -.36), (-1.32, -2.06, -.04), (-1.42, -2.42, .10)], [.16, .32, .43, .46, .42, .30, .14], n=10, flip=.08)
        return g.done()
    coil(g, (0, -.16, -1.20), .60)
    for i in range(3):                                # 髻里支出来的几根梢
        a = (-1, 0, 1)[i]
        g.lock(g.path([(180 + 8 * a, -8, .10), (180 + 14 * a, -6, .36), (180 + 24 * a, 4 + 6 * abs(a), .55), (180 + 34 * a, 12, .66)], 11), .06, thick=.4, root=.6, belly=.4, tip=.9, layer=.85, split=1, stray=0)
    return g.done()


def swept_side(sc, seed=7, front=41, long=1.25, loose=.45, part=24, peak=0.0, puff=0.0):
    """中年往后的小满：三七分往后拢，额头亮出来，前头拱起一道，梢头还是他那几束不服帖的尖；两边顺着梳到耳后，鬓角利落。
    束要大、要少、都朝一个方向走：窄的多了，亮块碎成一格一格，像贴了一头瓦。"""
    g = Groom(sc, hairline(front=front, temple=front - 12, burn=-8, ear=12, nape=-34), seed)
    g.crowd = 90.0
    r = g.r
    g.cap(band=lambda az: np.interp(np.abs(az), [0, 40, 62, 76, 100, 122, 180], [4, 5, 9, 10, 10, 13, 14]))
    # 后脑：从发旋往下铺两层
    for up, n, e in ((.0, 9, -20), (.05, 7, -4)):
        for a in np.linspace(112, 248, n) + r.uniform(-3, 3, n):
            g.lock(g.path([(180, 84, .10), (a, 70, .17 + up), (a, 46, .20 + up), (a + r.uniform(-3, 3), 20, .18 + up), (a + r.uniform(-6, 6), e, .11 + up)], 15, clear=.05), .26, thick=.34, root=.4, belly=.6, tip=.55, layer=.45 + up * 3, split=1, stray=0, spread=.3)

    # 从发际线往后梳：一条一条绕着头走，前头鼓起一道再慢慢落到后脑，到了两边就是贴着耳朵上头往后收，侧面看是一条不断的弧
    def spot(x, th):
        x, th = np.radians(x), np.radians(th)
        return np.degrees(np.arctan2(np.sin(x), np.cos(x) * np.cos(th))), np.degrees(np.arcsin(np.clip(np.cos(x) * np.sin(th), -1, 1)))

    def lane(x, th, off):
        return (*spot(x, th), off)

    def edge(x):                                      # 这一条从哪儿出头发
        th = np.arange(5, 120.0)
        az, el = spot(x, th)
        k = np.where(el > g.line(az) - 1)[0]
        return th[k[0]] if len(k) else 90.0
    for k, (n, w, off, wide) in enumerate(((13, .30, .0, 76), (8, .25, .055, 60))):
        for x in np.linspace(-wide, wide, n) + r.uniform(-1.5, 1.5, n):
            z = min(abs(x - part * .4) / 74, 1)             # 越往两边越矮、越贴
            h = .06 + (.24 * (1 - z ** 1.5) + .03) * long + off
            u = peak * np.exp(-((x - part * .3) / 42) ** 2)     # 前头那道多拱起来多少，过了头顶就收
            d = 9 * (1 if x < part else -.7) * (1 - z)
            f0 = edge(x) + 5 * k
            t = lambda q: f0 + (160 - f0) * q
            g.lock(g.path([lane(x, f0, .02 + off * .5), lane(x - d * .2, t(.09), h * .66 + u * .75), lane(x - d * .6, t(.22), h + u), lane(x - d, t(.42), h * .92 + u * .55), lane(x - d * .8, t(.64), h * .72 + .02), lane(x - d * .4, t(.84), h * .45 + .05), lane(x * .96, 162, .10 + off)], 19, clear=.05),
                   w * (1 + .8 * u), thick=.34, root=.62, belly=.36, tip=.50, layer=.55 + .2 * k, split=1 if k else 0, stray=0, lift=.02, spread=.25)
    if puff:                                          # 两鬓蓬松：从太阳穴横着往后拢，盖住耳朵尖，在耳朵上头鼓出去，梢头收到后脑
        for sd in (1, -1):
            for e0, e1, h, w in ((46, 26, .26, .30), (34, 12, .36, .32), (22, -2, .40, .30), (12, -16, .34, .26)):
                g.lock(g.path([(58 * sd, e0 + 4, .06), (72 * sd, e0 + 2, .10 + .62 * h * puff), (92 * sd, e0 * .7 + e1 * .3, .10 + h * puff), (114 * sd, e0 * .4 + e1 * .6, .10 + .80 * h * puff), (136 * sd, e1, .16), (152 * sd, e1 - 4, .11)], 17, clear=.05), w, thick=.40, root=.40, belly=.60, tip=.55, layer=.68, split=1, stray=0, spread=.14)
    # 不服帖的几绺：分缝那儿起，拱起来再搭到额头上，长的一束停在眉梢
    for a0, dn, w, x in ((-4, 1.0, .19, 1.0), (-11, .60, .16, 1.25)):
        g.lock(g.path([(part + a0, front + 8, .04), (part + a0 - 6 * x, front + 15, .26 * long), (part + a0 - 20 * x, front + 4, .32 * long), (part + a0 - 34 * x, front - 14 * dn, .26), (part + a0 - 44 * x, front - 14 - 34 * loose * dn, .18)], 15, clear=.06), w, thick=.42, root=.4, belly=.5, tip=.85, layer=.85, split=2, stray=0, lift=.07)
    return g.done()


def curtain_tail(sc, seed=15, low=True, beard=0.0):
    """小媳妇：中分八字刘海往两边弯，后头低低地扎一把长马尾，垂到肩胛骨。"""
    g = Groom(sc, hairline(front=42, temple=32, burn=2, ear=8, nape=-34), seed)
    g.crowd = 90.0
    g.cap(band=lambda az: np.interp(np.abs(az), [0, 40, 62, 93, 120, 180], [6, 7, 9, 10, 8, 8]))
    for sd in (1, -1):
        comb_locks(g, COMB_NAPE, sd, 3)
        comb_locks(g, [[(a if i else 2, e, o) for i, (a, e, o) in enumerate(q)] for q in COMB_LOW], sd, 9)
        # 八字刘海：从中缝拱起来，扫过眉梢，在颧骨边上往外翘
        for a0, w, k in ((2, .22, 1.0), (5, .21, .80), (9, .20, .62), (3, .15, .40)):
            g.lock(g.path([(a0 * sd, 62 + a0, .04), ((a0 + 3) * sd, 56, .20), ((a0 + 11) * sd, 40, .25), ((a0 + 25) * sd, 22, .21), ((a0 + 41) * sd, 2 + 12 * (1 - k), .16), ((a0 + 54) * sd, -22 * k, .20)], 17, clear=.06), w, thick=.42, root=.4, belly=.45, tip=.8, layer=.75, split=2, stray=0, lift=.07, spread=.35)
        # 刘海和往后梳的那一片之间：从分缝斜着搭过去盖住额角，不然侧面露一道白头皮
        for a0, e1, w in ((4, 40, .24), (12, 36, .24), (22, 30, .22)):
            g.lock(g.path([(a0 * sd, 66, .04), ((a0 + 14) * sd, 62, .17), ((a0 + 34) * sd, e1 + 10, .19), ((a0 + 58) * sd, e1 - 6, .16), ((a0 + 84) * sd, e1 - 18, .14)], 15, clear=.05), w, thick=.32, root=.45, belly=.5, tip=.5, layer=.55, split=1, stray=0, lift=.02, spread=.25)
        temple_lock(g, sd, -1.05, .12)
    crown(g, ((150, .22), (180, .26), (210, .22), (120, .20), (240, .20)), (.17, .20, .22, .21, .19, .17))
    tuft(g, [(0, -.16, -1.02), (0, -.24, -1.24), (0, -.52, -1.40), (0, -.98, -1.42), (.02, -1.46, -1.34), (.04, -1.92, -1.28), (.05, -2.30, -1.34)], [.14, .24, .33, .37, .34, .25, .13], n=9, flip=.08)
    if beard:
        goatee(g, beard)
    return g.done()


def bowl(sc, seed=31, cut=2, tuft_=True):
    """锅盖头：从发旋一圈圈铺下来，齐着耳朵上沿剪一刀，刘海盖到眉毛上头，底下推得短短的。"""
    g = Groom(sc, hairline(front=48, temple=36, burn=-2, ear=10, nape=-34), seed)
    g.crowd = 90.0
    r = g.r
    g.cap(band=lambda az: np.interp(np.abs(az), [0, 40, 62, 76, 100, 122, 180], [8, 9, 12, 12, 12, 15, 16]))
    row(g, np.arange(100, 266, 16), 18, lambda a: np.interp(abs((a + 180) % 360 - 180), [95, 120, 180], [6, -16, -28]), .05, .18, layer=.2, split=0, thick=.25)
    end = lambda a: np.interp(abs((a + 180) % 360 - 180), [0, 40, 70, 100, 180], [15, 12, 6, 6, 4])
    for k, (n, w, up) in enumerate(((19, .25, 0), (17, .20, .035), (11, .13, .06))):
        for a in np.arange(n) / n * 360 - 180 + 9 * k + r.uniform(-3, 3, n):
            e = end(a) + r.uniform(-1, 4) + 5 * k * (k == 2)
            b = a * .55 + 180 * .45 * np.sign(a) if abs(a) > 1 else a
            g.lock(g.path([(b, 84, .05 + up), (a * .9 + b * .1, 72, .17 + up), (a, 52, .24 + up), (a, 32, .25 + up), (a + r.uniform(-2, 2), e, .19 + up * .6)], 15, clear=.06), w, thick=.38, root=.35, belly=.68, tip=.42, layer=.35 + .25 * k, split=2 if k else 0, stray=0, spread=.30, lift=-.03)
    # 头顶一根不听话的
    for a, h in ((-20, .34), (14, .26)) if tuft_ else ():
        g.lock(g.path([(160, 80, .10), (a, 86, .26), (a, 80, .26 + h * .7), (a * 1.5, 70, .24 + h)], 11, clear=.08), .07, thick=.4, root=.6, belly=.35, layer=.9, split=0, stray=0)
    return g.done()


def two_buns(sc, seed=33):
    """哪吒头：头顶两边各盘一个小髻，齐刘海，鬓边两绺。"""
    g = Groom(sc, hairline(front=46, temple=36, burn=2, ear=8, nape=-34), seed)
    g.crowd = 90.0
    g.cap(band=lambda az: np.interp(np.abs(az), [0, 40, 62, 93, 120, 180], [6, 7, 9, 10, 8, 8]))
    up = lambda q: [(a, e + (46 - e) * f, o) for (a, e, o), f in zip(q, np.linspace(0, 1, len(q)))]
    G = [up([(a + (78 - a) * f, e, o) for (a, e, o), f in zip(q, np.linspace(0, 1, len(q)))]) for q in COMB_SIDE]
    for sd in (1, -1):
        comb_locks(g, G, sd, 12)
        temple_lock(g, sd, -.80, .12)
        n = ball(78 * sd, 47)
        coil(g, g.sc.on(np.array([78.0 * sd]), np.array([47.0]), np.array([.10]))[0], .40, ax=n, flat=.80)
        for i in range(2):  # 髻上支出来的碎梢
            q = n * 1.35 + g.r.normal(0, .10, 3)
            g.lock(np.linspace(0, 1, 9)[:, None] * (n * .30 + np.array([.10 * sd, .16 - .3 * i, 0])) + q, .05, thick=.4, layer=.9, split=0, stray=0, face=np.tile(unit(np.array([0, .3, 1.0])), (9, 1)))
    ridge(g, ((180, .24), (150, .24), (210, .24)), 46)
    g.borrow(FRINGE, sweep(6), split=2, stray=0, wide=1.15, cut=lambda k: .92)
    return g.done()
