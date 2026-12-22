"""裁衣服：照身子裁出大一圈的布管子，让布自己落一遍，褶是真落出来的；再把细的那层烘到粗的这层上。

每件衣服都是一张张横平竖直的格子（u 绕一圈，v 从上到下），经纬就是布的 grain line，所以贴图坐标现成，
细网格和粗网格是同一张格子隔几格取一个点，烘法线不用打光线，直接换到粗面的切线坐标里。
名词：ease 松量、drape 垂坠、grain line 布纹方向、stack 裤脚堆的褶、cavity map 凹槽图、trim sheet 边料图。见 docs/CHARACTERS_HAIR_CLOTH.md。
"""
import bpy  # noqa: F401  mathutils 要它先进来
import numpy as np
from mathutils.bvhtree import BVHTree
from scipy.interpolate import PchipInterpolator, RegularGridInterpolator
from scipy.ndimage import distance_transform_edt, gaussian_filter, maximum_filter
from scipy.spatial import cKDTree


THREAD = []  # 画缝线的时候顺手记下线在哪儿（0~1），烘图时写进凹凸那一格的最亮一档，着色器认出来换成线的颜色


def unit(v):
    return v / np.maximum(np.linalg.norm(v, axis=-1, keepdims=True), 1e-9)


# 料子：质量、抗拉、抗剪、抗弯、阻尼。抗弯大，褶就少而大（呢子）；小，就碎而多（棉布）
STUFF = {
    "wool": dict(mass=.45, tension=28, shear=16, bend=5.0),
    "denim": dict(mass=.42, tension=40, shear=24, bend=2.6),
    "cotton": dict(mass=.18, tension=22, shear=9, bend=.45),
    "knit": dict(mass=.32, tension=12, shear=6, bend=1.2),
    "crepe": dict(mass=.26, tension=18, shear=7, bend=.35),
}


class Dummy:
    """衣架子：身子的网格，布撞它。"""

    def __init__(s, v, t):
        s.v, s.t = np.asarray(v, float), np.asarray(t)
        s.bvh = BVHTree.FromPolygons([tuple(x) for x in s.v.tolist()], [tuple(x) for x in s.t.tolist()])

    def out(s, o, d, far=.4):
        """从里往外打到皮有多远。打不到给 nan。"""
        r = np.full(len(o), np.nan)
        for i, (a, b) in enumerate(zip(o.tolist(), d.tolist())):
            h = s.bvh.ray_cast(a, b, far)
            if h[0] is not None:
                r[i] = h[3]
        return r


def tube(dummy, rows, front, nu, nv, ease, a0=-180.0, a1=180.0, clip=None, far=.4, smooth=2.0, hold=None, convex=False, outer=False):
    """裁一根管子。rows：[(比例, 圈心, 抬头几度), ...]，抬头是射线往上翘多少（一个数，或者绕一圈各给各的），肩膀那段靠它从胸口往领口收。
    ease(v) 离皮多远（米）；a0、a1 从哪个角开到哪个角（0 是正前，正数往他的左手边）；clip(o, d) 给每条射线最远走多少；
    hold：这个比例以下照抄这一圈的粗细（裤脚底下是鞋，不照脚裁）；convex：外套绷在外头，凹的地方跨过去。返回 (nv, nu, 3)。"""
    k = np.array([a[0] for a in rows], float)
    t = np.linspace(k[0], k[-1], nv)
    C = PchipInterpolator(k, np.array([a[1] for a in rows], float))(t)
    up = np.radians(np.stack([np.interp(t, k, [np.broadcast_to(a[2] if len(a) > 2 else 0.0, (nu,))[j] for a in rows]) for j in range(nu)], 1))
    Y = unit(np.gradient(PchipInterpolator(k, np.array([a[1] for a in rows], float))(np.linspace(k[0], k[-1], nv)), axis=0)) if np.ptp(C, axis=0).max() > 1e-6 else np.tile([0, 1.0, 0], (nv, 1))
    still = np.linalg.norm(np.gradient(C, axis=0), axis=1) < 1e-5
    if still.any() and not still.all():  # 圈心停住、只抬头的那几圈，接着用上一圈的朝向
        i = distance_transform_edt(still, return_distances=False, return_indices=True)[0]
        Y = Y[i]
    Z = np.asarray(front, float)
    Z = unit(Z - Y * (Y @ Z)[:, None])
    X = np.cross(Y, Z)
    X = X * np.where(X[:, :1] < 0, -1, 1)
    th = np.radians(np.linspace(a0, a1, nu))
    D = X[:, None] * np.sin(th)[None, :, None] + Z[:, None] * np.cos(th)[None, :, None]
    D = D * np.cos(up)[..., None] + np.array([0, 1.0, 0]) * np.sin(up)[..., None]
    O = np.repeat(C[:, None], nu, 1)
    r = dummy.out(O.reshape(-1, 3), D.reshape(-1, 3), far).reshape(nv, nu)
    lim = clip(O, D) if clip is not None else np.full(r.shape, far)
    r = np.fmin(r, lim)
    if outer:  # 平着打的那几圈从外头往里打：裆底下、腿缝里头不算，只认最外头那层皮
        for i in np.nonzero(np.abs(up).max(1) < .02)[0]:
            a = np.minimum(lim[i], far)
            back = dummy.out(O[i] + D[i] * a[:, None], -D[i], far)
            r[i] = np.where(np.isnan(back), np.nan, a - back)
    bad = ~(r < far * .98)
    if hold is not None:
        bad[t > hold] = True
    if bad.any():  # 打空的地方借最近一个打着的
        i = distance_transform_edt(bad, return_distances=False, return_indices=True)
        r = r[i[0], i[1]]
    if convex:
        r = np.array([_taut(x, th) for x in r])
    wrap = a1 - a0 > 359
    m = ("nearest", "wrap" if wrap else "nearest")
    skin, r = r, gaussian_filter(r, (smooth * nv / 160, smooth * nu / 100), mode=m)
    for _ in range(3):  # 抹平会把高的地方削掉，肩头、胸口就从布里顶出来了：削掉多少补回来
        d = np.clip(skin - r, 0, .03)
        r = r + gaussian_filter(maximum_filter(d, 7, mode=m), (3, 3), mode=m)
    e = np.array([ease(x) for x in t])
    P = O + D * (r + e[:, None])[..., None]
    return P[:, :-1] if wrap else P  # 首尾同一列，留一列


def _taut(r, th):
    """一圈半径换成凸包的半径：布从高处跨到高处。"""
    from scipy.spatial import ConvexHull
    p = np.stack([np.sin(th), np.cos(th)], 1) * r[:, None]
    q = p[ConvexHull(p).vertices]
    a = np.arctan2(q[:, 0], q[:, 1])
    q = q[np.argsort(a)]
    e = np.roll(q, -1, 0) - q
    d = np.stack([np.sin(th), np.cos(th)], 1)
    den = d[:, None, 0] * e[None, :, 1] - d[:, None, 1] * e[None, :, 0]
    den = np.where(np.abs(den) < 1e-9, 1e-9, den)
    t = (q[None, :, 0] * e[None, :, 1] - q[None, :, 1] * e[None, :, 0]) / den
    k = (q[None, :, 0] * d[:, None, 1] - q[None, :, 1] * d[:, None, 0]) / den
    ok = (t > 0) & (k > -1e-6) & (k < 1 + 1e-6)
    return np.where(ok.any(1), np.where(ok, t, 0).max(1), r)


def quads(nv, nu, close):
    i = np.arange(nv - 1)[:, None] * nu + np.arange(nu if close else nu - 1)[None]
    j = np.arange(nv - 1)[:, None] * nu + ((np.arange(nu if close else nu - 1) + 1) % nu)[None]
    return np.stack([i, j, j + nu, i + nu], -1).reshape(-1, 4)


class Hull:
    """布撞的东西：身子，加上里头已经落好的那几件。用最近点加法线当一块块小平面，一次算一批。"""

    def __init__(s, layers):
        P, N = [], []
        for v, n in layers:
            P.append(np.asarray(v, float))
            N.append(np.asarray(n, float))
        s.p, s.n = np.vstack(P), np.vstack(N)
        s.tree = cKDTree(s.p)

    def near(s, x):
        _, i = s.tree.query(x, k=3, workers=-1)
        return s.p[i].mean(1), unit(s.n[i].mean(1))


def _pull(x, w, i, j, rest, k, only=0):
    """一批互不相干的边，拉回原长。only=1 只管拉长，-1 只管压短（布不怕压，怕拉）。"""
    d = x[j] - x[i]
    n = np.sqrt((d * d).sum(-1)) + 1e-9
    c = n - rest
    if only > 0:
        c = np.maximum(c, 0)
    elif only < 0:
        c = np.minimum(c, 0)
    wi, wj = w[i], w[j]
    q = (k * c / (n * (wi + wj + 1e-9)))[..., None] * d
    x[i] += q * wi[..., None]
    x[j] -= q * wj[..., None]


def _links(P, close, slack, wide):
    """把格子上的边分成一批批互不相干的：经、纬、斜、隔一点的（抗弯），每条边带上布的原长。
    原长 = 身子上这一段 × 多裁几成：竖着乘 slack，横着乘 wide（都是一圈一个数）。多出来的料子没处去，就是褶。"""
    nv, nu = P.shape[:2]
    idx = np.arange(nv * nu).reshape(nv, nu)
    X = P.reshape(-1, 3)
    out = []

    def put(a, b, kind, dv, du):
        d = np.linalg.norm(X[a] - X[b], axis=-1)
        if dv and du:
            c = idx[(a // nu + (b // nu > a // nu) - (b // nu < a // nu)), a % nu]
            up = np.linalg.norm(X[a] - X[c], axis=-1) * slack[a // nu]
            d = np.sqrt(up ** 2 + (np.linalg.norm(X[c] - X[b], axis=-1) * wide[a // nu]) ** 2)
        else:
            d = d * (slack if dv else wide)[a // nu]
        out.append((a.reshape(-1), b.reshape(-1), d.reshape(-1), kind))

    def across(step, kind):
        cols = np.arange(nu if close else nu - step)
        for part in range(2 * step):
            c = cols[cols % (2 * step) == part]
            if len(c):
                put(idx[:, c], idx[:, (c + step) % nu], kind, 0, step)

    def along(step, kind):
        for part in range(2 * step):
            r = np.arange(nv - step)
            r = r[r % (2 * step) == part]
            if len(r):
                put(idx[r], idx[r + step], kind, step, 0)
    across(1, "warp")
    along(1, "warp")
    cols = np.arange(nu if close else nu - 1)
    for part in range(4):
        c, r = cols[cols % 2 == part % 2], np.arange(part // 2, nv - 1, 2)
        if len(c) and len(r):
            put(idx[np.ix_(r, c)], idx[np.ix_(r + 1, (c + 1) % nu)], "shear", 1, 1)
            put(idx[np.ix_(r + 1, c)], idx[np.ix_(r, (c + 1) % nu)], "shear", 1, 1)
    across(2, "bend")
    along(2, "bend")
    return out


def settle(P, stuff, hull, pins, slack=1.0, wide=1.0, close=True, gap=.003, steps=(160, 110, 60), sweeps=4, gravity=1.0, seed=1, floor=None):
    """让布自己落稳（position based dynamics）：先粗后细三遍，大褶先成形，小褶再长出来。
    P 起手的样子 (nv, nu, 3)；slack、wide 是竖着、横着多裁几成（一个数，或者 v 的函数）；
    pins 是 (nv, nu) 的 0~1，钉住几成；floor 多低就托住了（鞋面），多出来的裤脚堆在上头。返回最细那层。"""
    q = STUFF[stuff]
    r = np.random.default_rng(seed)
    L = len(steps)
    X = None
    for lv in range(L):
        k = 2 ** (L - 1 - lv)
        nv, nu = [(n - 1) // k + 1 if not (close and a) else n // k for a, n in enumerate(P.shape[:2])]
        p0, w0 = P[::k, ::k][:nv, :nu], pins[::k, ::k][:nv, :nu]
        tall, broad = [np.array([f(v) if callable(f) else f for v in np.linspace(0, 1, nv)], float) for f in (slack, wide)]
        x = p0.copy() if X is None else _finer(X, nv, nu, close)
        x = x.reshape(-1, 3)
        home = p0.reshape(-1, 3)
        x += r.normal(0, .0012 * k / 2, x.shape)
        pin = w0.reshape(-1)
        w = 1.0 - pin
        links = _links(p0, close, tall, broad)
        old = x.copy()
        g = np.array([0, -9.81, 0]) * gravity * (1 / 60.) ** 2 * .18
        # 拴绳（long range attachments）：离钉住的那一圈再远，也不能超过这一条布的长度，不然一层层拉不回来，布越挂越长
        top = int(np.argmax(w0.mean(1) > .5))
        run = np.cumsum(np.vstack([np.zeros((1, nu)), np.linalg.norm(np.diff(p0, axis=0), axis=-1) * tall[:-1, None]]), 0)
        reach = np.abs(run - run[top])
        rope = np.tile(np.arange(nu) + top * nu, nv)
        reach = reach.reshape(-1) * 1.002
        stiff = {"warp": 1.0, "shear": min(1.0, q["shear"] / 30), "bend": min(.95, q["bend"] / 5 / (1 + .9 * lv))}
        for it in range(steps[lv]):
            v = (x - old) * .86
            old = x.copy()
            x = x + (v + g) * w[:, None]
            if it % 4 == 0:
                hp, hn = hull.near(x)
            for _ in range(sweeps):
                for i, j, ln, kind in links:
                    _pull(x, w, i, j, ln, stiff[kind], 0 if kind == "warp" else (-1 if kind == "bend" else 0))
                x += (home - x) * (pin * .5)[:, None]
                d = x - x[rope]
                ln = np.sqrt((d * d).sum(-1)) + 1e-9
                x -= d * (np.maximum(ln - reach, 0) / ln * w)[:, None]
                h = ((x - hp) * hn).sum(-1)
                hit = h < gap
                x[hit] += hn[hit] * np.minimum(gap - h[hit], .02)[:, None]
                if floor is not None:
                    x[:, 1] = np.maximum(x[:, 1], floor)
            # 贴着的地方有摩擦，不往下出溜
            old[hit] = old[hit] * .35 + x[hit] * .65
        X = x.reshape(nv, nu, 3)
    return X


def _finer(X, nv, nu, close):
    a, b = X.shape[:2]
    if close:
        X = np.concatenate([X, X[:, :1]], 1)
        u = np.arange(nu) / nu * b
    else:
        u = np.linspace(0, b - 1, nu)
    f = RegularGridInterpolator((np.arange(a), np.arange(X.shape[1])), X, bounds_error=False, fill_value=None)
    A, B = np.meshgrid(np.linspace(0, a - 1, nv), u, indexing="ij")
    return f(np.stack([A, B], -1).reshape(-1, 2)).reshape(nv, nu, 3)


def even(X, close, amount=1.0, wide=9.0):
    """下摆修齐：落完以后边上一高一低、支出小尖，顺着布往上匀掉。"""
    nv = X.shape[0]
    m = "wrap" if close else "nearest"
    low = X[-1]
    want = np.stack([gaussian_filter(low[:, 0], 2.0, mode=m), gaussian_filter(low[:, 1], wide, mode=m), gaussian_filter(low[:, 2], 2.0, mode=m)], 1)
    k = np.clip((np.linspace(0, 1, nv) - .80) / .20, 0, 1) ** 2
    return X + (want - low)[None] * (k * amount)[:, None, None]


def clear(X, close, hull, gap, soft=5.0):
    """套在外头的，挨着里头那件太近的地方，顺着自己的朝向往外让。边上的布跟着一起让，不顶出小坑。"""
    m = ("nearest", "wrap" if close else "nearest")
    for _ in range(5):
        N = normals(X, close)
        if ((X - X.mean(1, keepdims=True)) * N).sum() < 0:
            N = -N
        N = unit(gaussian_filter(N, (soft, soft, 0), mode=m + ("nearest",)))
        p, n = hull.near(X.reshape(-1, 3))
        h = ((X.reshape(-1, 3) - p) * n).sum(-1)
        far = np.linalg.norm(X.reshape(-1, 3) - p, axis=-1)
        need = np.where((h < gap) & (far < .05), np.clip(gap - h, 0, .03), 0).reshape(X.shape[:2])
        if need.max() < 5e-4:
            break
        X = X + N * np.maximum(need, 1.4 * gaussian_filter(need, soft, mode=m))[..., None]
    return X


def tuck(X, close, hull, gap, soft=4.0):
    """穿在里头的，往里收，别从外头那件里顶出来。外头那件盖住的地方才管。"""
    m = ("nearest", "wrap" if close else "nearest")
    for _ in range(4):
        x = X.reshape(-1, 3)
        p, n = hull.near(x)
        h = ((x - p) * n).sum(-1)
        d = np.linalg.norm(x - p, axis=-1)
        under = (d < .04) & ((np.abs(h) > d * .7) | (d < .004))  # 正对着才算盖住；敞开的前襟里露出来的那条不动
        over = np.where((h > -gap) & under, np.clip(h + gap, 0, .03), 0).reshape(X.shape[:2])
        if over.max() < 5e-4:
            break
        X = X - gaussian_filter(n.reshape(X.shape), (soft, soft, 0), mode=m + ("nearest",)) * np.maximum(over, 1.3 * gaussian_filter(over, soft, mode=m))[..., None]
    return X


def normals(X, close=True):
    if close:
        du = np.roll(X, -1, 1) - np.roll(X, 1, 1)
    else:
        du = np.gradient(X, axis=1)
    return unit(np.cross(np.gradient(X, axis=0), du))
