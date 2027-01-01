"""两个人二十来岁那身衣服，照身子裁、落、缝到一起。裁和落的手艺在 drape.py，烘图在 bake.py。

身子给的是：v 顶点、t 三角、n 法线、J 关节（名字和 body.py 的 44 节一样）。单位米，脚底是原点，脸朝 +Z。
每一件（piece）是一张格子：X (nv, nu, 3)、close 绕没绕一圈、slot 用哪种料子哪个颜色、every 粗网格隔几格取一个点。
"""
import os
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from scipy.ndimage import map_coordinates, gaussian_filter, gaussian_filter1d, maximum_filter1d
from scipy.interpolate import PchipInterpolator, RegularGridInterpolator
from scipy.spatial import cKDTree

import drape as D
from drape import unit


class lerp:
    """折线。写成类是为了能送到别的进程里。"""

    def __init__(s, xs, ys):
        s.xs, s.ys = xs, ys

    def __call__(s, v):
        return float(np.interp(v, s.xs, s.ys))


def piece(name, X, close, slot, every=(6, 6), **kw):
    return dict(name=name, X=X, close=close, slot=slot, every=every, **kw)


class Tailor:
    def __init__(s, body, girl=False):
        s.b, s.girl = body, girl
        s.J = {k: np.asarray(v, float) for k, v in body["J"].items()}
        v, n, t = np.asarray(body["v"], float), np.asarray(body["n"], float), np.asarray(body["t"])
        s.skin = (v, n)
        # 胳膊垂着，贴着胯：裁身子、裤子的时候当它不在，裁袖子的时候只要它
        arm = np.asarray(body["arm"], bool)
        s.d = D.Dummy(v, t[~arm[t].any(1)])
        s.limb = D.Dummy(v, t)
        near = arm | (np.abs(v[:, 0]) > abs(s.J["sh_l"][0]) - .03)
        s.trunk, s.arms = (v[~arm], n[~arm]), (v[near], n[near])
        s.H = float(np.asarray(body["v"])[:, 1].max())

    # —— 裤腿：两条，在中缝碰头
    def leg(s, n, ease, nu=144, nv=241, rise=.10, hem=-.03, hold=.95):
        J, sg = s.J, 1 if n == "l" else -1
        th, kn, an = J["th_" + n], J["kn_" + n], J["an_" + n]
        top = np.array([th[0] * .95, J["hips"][1] + rise, th[2] * .5])
        cut = np.zeros((nv, nu + 1))

        def clip(o, d):
            dx = d[..., 0] * sg
            r = np.full(dx.shape, 9.0)
            m = dx < -1e-3
            r[m] = (np.abs(o[..., 0][m]) - .0015) / -dx[m]
            cut[...] = r
            return r
        P = D.tube(s.d, [(0, top), (.12, th), (.55, kn), (1.0, an + np.array([0, hem, 0]))], (0, 0, 1), nu + 1, nv, ease, clip=clip, far=.25, hold=hold)
        t = np.linspace(0, 1, nv)[:, None]
        mid = (np.abs(P[..., 0]) < .012) & (t < .22)
        pin = np.maximum(mid * .95, (t < .022) * 1.0)
        P[..., 0] = np.where(t < .22, np.maximum(P[..., 0] * sg, .0008) * sg, P[..., 0])
        return P, pin

    # —— 上身：从下摆到领口。胸口以上圈心停住，射线抬头往领口收
    def torso(s, hem, ease, nu=192, nv=221, open_=None, neck=.0, dip=.055, arm=.014, convex=False, smooth=3.5, cap=False):
        """cap：领口高的时候封个顶，射线从脖子边上漏过去会打到下巴。hem、neck 相对胯、颈根的高度（米）；open_：前襟敞开几度（一边）；dip：前头比后颈低多少；
        arm：袖窿比肩关节往外多少；convex：外套，凹处跨过去。"""
        J = s.J
        sh, nk, hp = J["sh_l"], J["neck"], J["hips"]
        arm_y = sh[1] - .085 * s.H / 1.7
        z = nk[2] * .6
        rows = [(0, [0, hp[1] + hem, 0.0], 0), (.30, [0, hp[1] + hem + (arm_y - hp[1] - hem) * .45, 0.0], 0), (.62, [0, arm_y, z], 0)]
        top = np.array([0, arm_y, z])
        a0, a1 = (-180.0, 180.0) if open_ is None else (open_, 360.0 - open_)
        cols = nu + 1 if open_ is None else nu
        c = np.cos(np.radians(np.linspace(a0, a1, cols)))
        # 领口绕脖子一圈：后颈高、锁骨窝低。每个方向各算该抬头几度，正好打在那个高度上
        front = np.clip(c, 0, 1)
        y = nk[1] + neck + .004 - dip * front
        out = .056 * s.H / 1.7 * (.92 if s.girl else 1.08) + (nk[2] + .012 - z) * c
        rim = np.degrees(np.arctan2(y - arm_y, np.maximum(out, .02)))
        for k, q in zip(np.linspace(.62, 1.0, 9)[1:], np.linspace(0, 1, 9)[1:]):
            rows.append((k, top, rim * q ** 1.35))
        wide = abs(sh[0]) + arm

        def clip(o, d):
            r = np.where(np.abs(d[..., 0]) > 1e-3, wide / np.maximum(np.abs(d[..., 0]), 1e-3), 9.0)
            if cap:
                r = np.where(d[..., 1] > .05, np.minimum(r, (y + .003 - o[..., 1]) / np.maximum(d[..., 1], .05)), r)
            return r
        # 从下往上裁的，翻过来：第一圈是领口，钉领口
        P = D.tube(s.d, rows, (0, 0, 1), cols, nv, lambda v: ease(1 - v), a0, a1, clip=clip, far=.45, convex=convex, outer=True, smooth=smooth)[::-1]
        t = np.linspace(0, 1, nv)[:, None]
        hole = np.abs(P[..., 0]) > wide - .003 + 0 * t
        pin = np.maximum((t < .03) * 1.0, np.clip(1 - t / .16, 0, 1) * .25)
        pin = np.maximum(pin, (hole & (t < .5)) * .9)
        return P, pin

    # —— 袖子
    def sleeve(s, n, ease, nu=112, nv=193, long=1.0):
        J, sg = s.J, 1 if n == "l" else -1
        sh, el, wr = J["sh_" + n], J["el_" + n], J["hand_" + n]
        a = unit(el - sh)
        w = el + (wr - el) * (1.0 + .06 * long)
        cap = np.linalg.norm(el - sh) * .26

        def clip(o, d):
            return np.full(o.shape[:2], cap * 1.0)
        # 袖山：圈心停在肩关节，射线从朝上慢慢放平，罩住整个肩头，再顺着胳膊往下
        P = D.tube(s.limb, [(0, sh, 62), (.05, sh, 42), (.10, sh, 18), (.14, sh, 0), (.18, sh + a * .03, 0), (.52, el, 0), (1.0, w, 0)], (0, 0, 1), nu + 1, nv, ease, clip=clip, far=.3, hold=.95)
        t = np.linspace(0, 1, nv)[:, None]
        pin = np.maximum(np.clip(1 - (t - .08) / .10, 0, 1), np.clip((t - .955) / .045, 0, 1) * .55) * np.ones((1, P.shape[1]))
        return P, pin


def _go(job):
    P, kw = job
    return D.settle(P, **kw)


def sew(jobs):
    """几件互不相干的一起落，一件一个进程。"""
    with ProcessPoolExecutor(min(4, os.cpu_count() or 1)) as ex:
        return list(ex.map(_go, jobs))


def shell(X, close):
    """落好的一件当碰撞体：法线一律朝外。"""
    N = D.normals(X, close)
    if ((X - X.mean(1, keepdims=True)) * N).sum() < 0:
        N = -N
    return X.reshape(-1, 3), N.reshape(-1, 3)


# —————— 缝上去的小件

def front(C, neck, low):
    """外套的前襟照翻折线（roll line）裁开：从扣子那头一条直线斜上去，到脖子侧面。外头那块不要，翻出去的另做。
    neck 脖子那头开到几度，low 第几行（0~1）是驳口（break point）。"""
    nv, nu = C.shape[:2]
    X, k = C.copy(), int(low * (nv - 1))
    c = C[0].mean(0)
    for flip in (False, True):
        Q = C[:, ::-1] if flip else C
        a = np.abs(np.degrees(np.arctan2(Q[0, :, 0] - c[0], Q[0, :, 2] - c[2])))
        i = int(np.argmax(a[:nu // 2] > neck))
        p, q = Q[0, i], Q[k, 0]
        at = np.zeros(nv)
        for r in range(k):
            line = np.abs(np.interp(Q[r, :nu // 2, 1], [q[1], p[1]], [q[0], p[0]]))
            d = np.abs(Q[r, :nu // 2, 0]) - line
            j = int(np.argmax(d > 0))
            at[r] = 0 if j == 0 else j - d[j] / (d[j] - d[j - 1])
        at[0] = i
        at[:k + 1] = np.maximum(gaussian_filter1d(at[:k + 1], 3, mode="nearest"), 0)
        at[k:] = 0
        half = nu // 2
        Y = np.zeros((nv, half + 1, 3))
        for r in range(nv):
            u = np.linspace(at[r], half, half + 1)
            Y[r] = np.stack([np.interp(u, np.arange(nu), Q[r, :, m]) for m in range(3)], 1)
        if flip:
            X[:, nu - half - 1:] = Y[:, ::-1]
        else:
            X[:, :half + 1] = Y
    return X


def turn(C, over, low, wide, stand=.028, fall=.044, gorge=.80, notch=.020, tip=.056, soft=False, m=12, n=150):
    """领子和驳头是一条翻折线翻出来的：从左襟的驳口上去，绕过后颈，到右襟的驳口。
    后颈先立起来一截领座（stand）再翻下来盖住（fall）；到串口（gorge）断开一个缺口，往下是驳头，越往驳口越窄。
    over 是外套外面那层的碰撞体；gorge：从驳口往上走到第几成是串口；返回 [领子, 左驳头, 右驳头]。
    soft：没有驳头的翻领，从领尖起就慢慢转向，不然中间会拧出一道折。"""
    k = int(low * (C.shape[0] - 1))
    L, B, R = C[:k + 1, 0][::-1], C[0], C[:k + 1, -1]
    E = np.vstack([L, B[1:-1], R])
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(E, axis=0), axis=1))])
    a, b = run[k], run[-1] - run[k]
    up = np.array([0, 1.0, 0])
    mid = B.mean(0)

    def at(x):
        p = np.stack([np.interp(x, run, gaussian_filter1d(E[:, c], 2.0, mode="nearest")) for c in range(3)], 1)
        return p

    def lay(x, width, lean, points=None):
        """x：沿翻折线的位置；width：翻出去多宽；lean：往外翻的方向抬头几成。"""
        p = at(x)
        q = np.clip(np.where(x < a, x / a, np.where(x > b, (run[-1] - x) / (run[-1] - b), 1.0)), 0, 1)     # 0 驳口，1 脖子侧面
        o = unit((p - mid) * [1, 0, 1])
        rear = np.clip((q - gorge) / (1 - gorge), 0, 1) ** .8 if soft else np.clip((q - .62) / .38, 0, 1) ** 1.5
        rear = np.where((x > a) & (x < b), 1.0, rear)
        h = stand * gaussian_filter1d(np.where((x >= a) & (x <= b), 1.0, np.clip((q - .55) / .45, 0, 1) ** 1.6), 4, mode="nearest")
        side = np.where(np.arange(len(x)) < len(x) / 2, 1.0, -1.0) if points is None else np.full(len(x), points)
        flat = np.stack([side, lean * np.ones(len(x)), np.full(len(x), -.25)], 1)
        d = unit(flat * (1 - rear[:, None]) + (o - up * .75) * rear[:, None])
        rows, s, W = [], p.copy(), width
        n0 = None
        for i, t in enumerate(np.linspace(0, 1, m)):
            if i:
                s = s + d * (W * np.sqrt(np.clip(1 - (h / np.maximum(W, .02)) ** 2, .15, 1)) / (m - 1))[:, None]
            f, nn = over.near(s)
            s = s - nn * ((s - f) * nn).sum(1)[:, None] * (1.0 if i else 0.0)
            if n0 is None:
                n0 = nn
            d = unit(d - nn * (d * nn).sum(1)[:, None] * .8)
            puff = .0035 + .0050 * np.sin(np.pi * min(1, t * 1.15 + .12)) * np.clip(W / .05, 0, 1) - .0030 * max(0, 1 - t * 5)
            rows.append(s + nn * puff[:, None] + (up * .94 - o * .22) * (h * (1 - t) ** .9)[:, None])
        G = np.array(rows)
        for c in range(3):
            G[..., c] = gaussian_filter(G[..., c], (.6, 5.0 if soft else 2.0), mode="nearest")
        # 领座：从领口的缝往上到翻折线，贴着脖子
        if points is None:
            seat = np.array([p + (G[0] - p) * t for t in (0, .5)])
            G = np.vstack([seat, G])
        return G
    g = a * gorge
    # 领子：两头各在串口断开，头上带一个尖
    x = np.linspace(g + notch * .55, run[-1] - g - notch * .55, n)
    e = np.minimum(x - x[0], x[-1] - x)
    w = fall + stand * .75 + (tip - fall - stand * .75) * np.clip(1 - e / .085, 0, 1) ** 1.4
    out = [lay(x, w, -.10)]
    for sg in (1, -1):
        x = np.linspace(.002, g - notch * .30, 56)
        q = x / g
        w = .004 + (wide - .004) * np.sin(np.clip(q * 1.02, 0, 1) * np.pi / 2) ** .92
        G = lay(x if sg > 0 else run[-1] - x, w, .16 + .30 * q ** 3, sg)
        out.append(G if sg > 0 else G[:, ::-1])
    return out


def cuff(X, a, b, off=.0025, turns=1.0):
    """袖口、裤脚翻上来的一道边：照着原来那一段往外让一点。"""
    nv = X.shape[0]
    N = D.normals(X, True)
    r = slice(int(a * (nv - 1)), int(b * (nv - 1)) + 1)
    q = X[r] + N[r] * off
    q[0] = X[r][0] + N[r][0] * .0003
    return q


# —————— 两身衣服

def bump(d, wide):
    """一道圆棱：离中线 d 米，半宽 wide。"""
    return np.clip(1 - (d / wide) ** 2, 0, 1)


def step(d, soft=.0008):
    """一层布叠在另一层上的那个台阶。d 大于 0 是上头。"""
    return np.clip(d / soft * .5 + .5, 0, 1)


def stitch(d, along, pitch=.0042, on=1.0):
    """明线：压出一条浅沟，线一针一针浮在上头。on 哪儿有（0~1）。"""
    if np.ndim(on):
        D.THREAD.append(bump(d, .0013) * np.clip(np.sin(along / pitch * 2 * np.pi) * 2 + .9, 0, 1) * on)
        return stitch(d, along, pitch) * on
    return -.0005 * bump(d, .0022) + .0007 * bump(d, .0009) * np.clip(np.sin(along / pitch * 2 * np.pi) * 2 + .6, 0, 1)


def seam(d):
    """缝：两片布对上的地方陷下去一道，两边微微鼓。"""
    return -.0012 * bump(d, .0016) + .0005 * (bump(d - .005, .004) + bump(d + .005, .004))


def button(s, r, x, y, size=.0105):
    q = np.hypot(s - x, r - y)
    eye = sum(bump(np.hypot(s - x - a, r - y - b), .0014) for a in (-.0024, .0024) for b in (-.0024, .0024))
    return .0030 * step(size - q, .0016) - .0012 * step(size * .66 - q, .0012) - .0012 * eye - .0010 * bump(q - size - .002, .0022)


def coat_relief(pocket, buttons, flap=(.15, .055), chest=None):
    """大衣的缝：后中缝、两道侧缝、前襟和下摆的明线、斜一点的口袋盖、扣子。"""
    def f(s, r, W, H):
        z = seam(s - W * .5) + seam(s - W * .27) + seam(s - W * .73)
        z = z + stitch(np.minimum(s, W - s) - .008, r) + stitch(H - r - .022, s) + .0012 * step(np.minimum(s, W - s) - .0, .003)
        for c, sg in ((pocket[0], 1), (W - pocket[0], -1)):
            a, b = (s - c) * sg, r - pocket[1] + (s - c) * sg * -.10
            inside = np.minimum(np.minimum(flap[0] / 2 - np.abs(a), b), flap[1] - b)
            z = z + .0030 * step(inside, .0016) + stitch(inside - .006, s + r) * (inside > 0) - .0014 * bump(b, .0022) * (np.abs(a) < flap[0] / 2)
        for y in buttons:
            z = z + button(s, r, .024, y)
            z = z - .0012 * bump(r - y, .0014) * (np.abs(W - s - .024) < .011) + .0006 * bump(r - y, .0034) * (np.abs(W - s - .024) < .013)
        return z
    return f


def sleeve_relief(s, r, W, H):
    z = seam(s - W * .02) + stitch(H - r - .030, s)
    for i in range(3):
        z = z + button(s, r, W * .10, H - .020 - .019 * i, .0072)
    return z


def edge_relief(s, r, W, H):
    return stitch(np.minimum(np.minimum(s, W - s), H - r) - .006, s + r)


def leg_relief(kind):
    def f(s, r, W, H):
        side = np.minimum(np.abs(s - W * .25), np.abs(s - W * .75))
        z = seam(side)
        if kind == "denim":
            z = z + stitch(side - .006, r) + stitch(side - .012, r) + stitch(H - r - .014, s) + .0010 * step(.016 - (H - r))
        else:  # 西裤的挺缝：前后各一道烫出来的棱
            z = z + .0022 * bump(s - W * .5, .006) + .0022 * bump(np.minimum(s, W - s), .006) + seam(H - r - .030) * .5
        return z
    return f


def knit_relief(band):
    def f(s, r, W, H):
        q = H - r
        return .0016 * step(q - band, .004) - .0012 * bump(q - band, .003) + .0010 * bump((s / .0060) % 1 - .5, .5) * (q < band)
    return f


def roll(s, knit, height=.055, off=.0115):
    """高领：照脖子裁一圈，往上立起来，再自己翻下来一半。"""
    J = s.J
    nu = knit.shape[1]
    a, b = J["neck"] + np.array([0, -.005, .012]), J["neck"] * .35 + J["head"] * .65 + np.array([0, 0, .004])
    ax = unit(b - a)
    T = D.tube(s.limb, [(0, a), (1, a + ax * height)], (0, 0, 1), nu + 1, 24, lambda v: .005, far=.12, smooth=6,
               clip=lambda o, d: np.full(o.shape[:2], .058 * s.H / 1.66))  # 上头几圈会打到下巴，封个顶
    N = D.normals(T, True)
    N = N * np.sign(((T - T.mean(1, keepdims=True)) * N).sum())
    # 从外头那层的底边起，往上到顶，翻过去往里收一点。里头那层看不见，不做
    low = T[3] + N[3] * (off + .010) - ax * (.017 + .012 * np.clip(N[3][:, 2:], 0, 1))  # 前头多垂一点，盖住毛衣领口
    rows = [low - N[3] * .018 - ax * .004, low, T[6] + N[6] * (off + .009)]
    rows += [T[i] + N[i] * (off + .003 * (23 - i) / 14) for i in range(8, 24, 2)]
    top = T[-1]
    rows += [top + N[-1] * off * .55 + ax * .0035, top - N[-1] * .001 + ax * .002, top - N[-1] * .003 - ax * .012]
    X = gaussian_filter1d(np.array(rows), .8, axis=0)
    X[4:] = gaussian_filter1d(X[4:], 9, axis=1, mode="wrap")  # 上沿要是一条顺的弧，不能有尖
    return gaussian_filter1d(X, 4, axis=1, mode="wrap")


def sneaker_relief(s, r, W, H):
    """帆布鞋：鞋头一块包头、鞋舌两边的眼扣条、六道鞋带、后跟一条。r 从后跟走到鞋头，s 绕脚一圈，正中是脚背。"""
    m, t = np.abs(s - W * .5), r / H
    z = .0016 * step(t - .80 - 1.6 * (m / W) ** 2, .010) - .0012 * bump((t - .80 - 1.6 * (m / W) ** 2) * H, .0022)
    on = np.clip((t - .40) / .02, 0, 1) * np.clip((.735 - t) / .02, 0, 1)
    z = z + on * (.0016 * step(m - .013, .002) * step(.030 - m, .002) + stitch(m - .029, r))
    k = (t - .43) / .052
    lace = bump(((k % 1) - .5) * .052 * H, .0036) * (k > 0) * (k < 6) * np.clip((.024 - m) / .003, 0, 1)
    z = z + .0030 * lace * (.8 + .2 * np.sin(s / .0012))
    return z + .0010 * step(.07 - t, .01) + stitch((t - .10) * H, s)


def pump_relief(s, r, W, H):
    """皮鞋：鞋口一道边，脚趾弯折的地方两道浅褶。"""
    m, t = np.abs(s - W * .5), r / H
    return stitch((t - .30) * H + m * .2, s) - .0010 * bump((t - .66) * H + m * .12, .004) - .0008 * bump((t - .70) * H + m * .16, .004)


def sole(X, tall=.020, out=.0055):
    """鞋底：照鞋的外轮廓围一圈墙。"""
    i, k = np.arange(X.shape[0]), slice(2, -1)
    lo, hi = X[i, X[..., 0].argmin(1)], X[i, X[..., 0].argmax(1)]
    ring = np.vstack([hi[k], X[-1:, 0], lo[k][::-1], X[:1, 0]])
    p = ring[:, [0, 2]]
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(np.vstack([p, p[:1]]), axis=0), axis=1))])
    q = np.linspace(0, run[-1], 160, endpoint=False)
    p = np.stack([gaussian_filter1d(np.interp(q, run, np.append(p[:, c], p[0, c])), 3, mode="wrap") for c in (0, 1)], 1)
    d = np.roll(p, -1, 0) - np.roll(p, 1, 0)
    o = unit(np.stack([d[:, 1], -d[:, 0]], 1))
    if ((p - p.mean(0)) * o).sum() < 0:
        o = -o
    rows = [(0, -.002), (.001, out * .8), (tall * .45, out), (tall * .9, out), (tall, out * .5), (tall + .001, -.004)]
    Y = np.array([np.stack([p[:, 0] + o[:, 0] * w, np.full(len(p), h), p[:, 1] + o[:, 1] * w], 1) for h, w in rows])
    return np.repeat(Y, 2, axis=0) + np.tile([0, .0002], len(rows))[:, None, None] * [0, 1, 0]


def shoe(s, n, up=.052, grow=.006, nu=72, nv=64, peak=0.0):
    """鞋：顺着脚从后跟到鞋头裁一根管子，底踩平，鞋头收圆。裤脚盖住鞋口。peak 脚背有多尖（0 是方的，1 是真脚背那样两边斜下去）。"""
    J, sg = s.J, 1 if n == "l" else -1
    v = s.skin[0]
    an = J["an_" + n]
    f = v[(v[:, 1] < an[1] + .01) & (v[:, 0] * sg > 0)]
    z0, z1 = f[:, 2].min() - .008, f[:, 2].max() + .012
    rows = []
    for t in np.linspace(0, 1, 24):
        z = z0 + (z1 - z0) * t
        m = f[np.abs(f[:, 2] - np.clip(z, z0 + .02, z1 - .03)) < .012]
        lo, hi, top = m[:, 0].min(), m[:, 0].max(), min(m[:, 1].max(), up)
        rows.append([(lo + hi) / 2, (hi - lo) / 2 + grow, top + grow])
    rows = np.array(rows)
    for c in range(3):
        rows[:, c] = gaussian_filter1d(rows[:, c], 1.2)
    T = np.linspace(0, 1, nv)
    cx, hw, tp = [np.interp(T, np.linspace(0, 1, 24), rows[:, c]) for c in range(3)]
    end = np.clip(np.sin(np.clip(T / .10, 0, 1) * np.pi / 2), .02, 1) * np.clip(np.sqrt(np.clip(1 - ((T - .84) / .16).clip(0, 1) ** 2, 0, 1)), .02, 1)
    a = np.linspace(-np.pi, np.pi, nu, endpoint=False)
    X = np.zeros((nv, nu, 3))
    for i, t in enumerate(T):
        sx, cy = np.sin(a), np.cos(a)
        e = np.clip((tp[i] - .045) / .035, 0, 1) * peak
        x = np.sign(sx) * np.abs(sx) ** (.72 + .23 * e) * hw[i] * end[i]
        h = tp[i] * (.35 + .65 * end[i])
        y = np.where(cy > 0, .018 + (h - .018) * np.abs(cy) ** (.85 + .35 * e), .018 - .018 * np.minimum(1, np.abs(cy) * 2.4))
        X[i] = np.stack([cx[i] + x, y, np.full(nu, z0 + (z1 - z0) * t)], 1)
    return X


# —————————————————————————— 低帮鞋：鞋口真的开着，里头看得见袜子；鞋带、搭扣、横带都是做出来的
LOW = dict(  # up 脚背多高，cut 鞋口从第几成开到第几成、开多宽（度），sole 底多厚，heel 后跟多高
    mary=dict(up=.052, cut=(.085, .66, 44), sole=.012, heel=.008),
    loafer=dict(up=.060, cut=(.085, .47, 40), sole=.012, heel=.012),
    derby=dict(up=.072, cut=(.085, .34, 36), sole=.013, heel=.012, laces=(.37, .57, 4, "ink")),
    pump=dict(up=.056, cut=(.085, .60, 44), sole=.011, heel=.016),
    sneaker=dict(up=.072, cut=(.085, .35, 38), sole=.022, laces=(.38, .69, 6, "paper")),
    cloth=dict(up=.056, cut=(.085, .55, 42), sole=.015),
)


def low_cut(X, a, b, wide):
    """把鞋面开个口：格子线顺着口沿走，边上没有锯齿。返回 (鞋, 去掉哪些点, 口沿那一圈线)。"""
    nv, nu = X.shape[:2]
    j = np.arange(nu) - nu // 2
    j0 = 2 * int(round(wide / 360 * nu / 2))
    i0, i1 = [2 * int(round(q * (nv - 1) / 2)) for q in (a, b)]
    q = np.clip((np.arange(nv) - i0) / (i1 - i0), 0, 1)
    w = np.clip(1 - np.abs(np.clip(q / .22, 0, 1) - 1) ** 2, 0, 1) ** .5 * np.clip(1 - np.clip((q - .55) / .45, 0, 1) ** 2.6, 0, 1) ** .5  # 后头圆，前头更尖一点
    w = np.maximum(w, .12)
    back = np.clip(np.maximum(i0 - np.arange(nv), np.arange(nv) - i1) / 7, 0, 1)
    w = w + (1 - w) * back
    m = np.abs(j)[None]
    g = np.where(m <= j0, m * w[:, None], j0 * w[:, None] + (m - j0) / (nu // 2 - j0) * (nu // 2 - j0 * w[:, None])) * np.sign(j)[None] + nu // 2
    A = np.concatenate([X, X[:, :1]], 1)
    Y = np.stack([map_coordinates(A[..., c], [np.broadcast_to(np.arange(nv)[:, None], g.shape), g], order=1, mode="nearest") for c in range(3)], -1)
    row = np.arange(nv)[:, None]
    drop = (m <= j0) & (row >= i0) & (row <= i1)
    l, r = nu // 2 - j0, nu // 2 + j0
    ring = np.vstack([Y[i0:i1 + 1, r], Y[i1, l:r][::-1], Y[i0:i1, l][::-1], Y[i0, l:r]])
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(ring, axis=0), axis=1))])
    t = np.linspace(0, run[-1], 120, endpoint=False)
    ring = gaussian_filter1d(np.stack([np.interp(t, run, ring[:, c]) for c in range(3)], 1), 1.2, axis=0, mode="wrap")
    return Y, drop, ring


def _low_shoes(s, kind, k):
    """低帮鞋一双：鞋身、鞋口滚边、鞋底、后跟、里头穿袜子的脚，再加各自的鞋带、横带。k 是身量。"""
    q, out = LOW[kind], []
    up = q["up"] * (.35 + .65 * k)
    for n in "lr":
        sg = 1 if n == "l" else -1
        X, drop, ring = low_cut(shoe(s, n, up=up, nv=97, peak=1.0), *q["cut"])
        foot = shoe(s, n, up=.092 * (.2 + .8 * k), grow=.0026, peak=1.0)
        T = np.linspace(0, 1, len(foot))[:, None]
        cap = X[..., 1].max(1)[np.round(T[:, 0] * (len(X) - 1)).astype(int)][:, None] - .003
        cap = cap + np.clip((T - .12) / .12, 0, 1) * .10  # 后跟那一段矮下去，不从鞋后帮里顶出来
        foot[..., 1] *= np.minimum(1, cap / foot[..., 1].max(1, keepdims=True))
        out.append(piece("shoesock_" + n, foot, True, "socks", (4, 4), drop=foot[..., 1] < .026 * k, relief=lambda s_, r_, W_, H_: .0005 * bump((s_ / .0040) % 1 - .5, .5)))

        def rel(s_, r_, W_, H_):
            m, t = np.abs(s_ - W_ * .5), r_ / H_
            on = np.ones_like(s_ * r_)
            if kind in ("derby", "pump", "loafer", "mary"):  # 皮子：脚趾弯折的地方两道浅褶，后帮一道缝
                z = -.0009 * bump((t - .665) * H_ + m * .12, .004) - .0007 * bump((t - .705) * H_ + m * .16, .004) + stitch((t - .13) * H_ - .02 * (m / W_), s_, on=on)
            else:
                z = 0 * on
            if kind == "derby":  # 包头、鞋眼片
                z = z + .0014 * step(t - .79 - 1.1 * (m / W_) ** 2, .006) + stitch((t - .81 - 1.1 * (m / W_) ** 2) * H_, s_, on=on)
                z = z + (.0014 * step(m - .009, .0015) * step(.034 - m, .0015) + stitch(m - .031, r_, on=on)) * (t < .60)
            if kind == "loafer":  # 鞋头一圈缩褶
                e = np.hypot(m / .030, np.clip(t - .62, 0, 1) / .27) - 1
                z = z + (.0022 * bump(e, .10) * (.75 + .25 * np.sin(np.arctan2(t - .62, m * 8 + 1e-4) * 60)) - .0010 * bump(e + .16, .06)) * (t > .50)
            if kind == "sneaker":
                z = z + .0018 * step(t - .81 - 1.5 * (m / W_) ** 2, .006) + (.0014 * step(m - .012, .0015) * step(.032 - m, .0015) + stitch(m - .029, r_, on=on)) * (t < .74) + stitch((t - .74) * H_ - m * .5, s_, on=on * (m > .03)) + .0012 * step(.09 - t, .006)
            if kind == "cloth":  # 千层底布鞋：鞋帮正中一道缝，两边一块松紧
                z = z + .0010 * bump(m, .0016) * (t > .5) + .0010 * bump((r_ / .003) % 1 - .5, .5) * (np.abs(t - .40) < .06) * (m > .02 * k) * (m < .055 * k)
            return z
        zone = [("sole", .83, 1, 0, 1)] if kind == "sneaker" else []
        out.append(piece("shoe_" + n, X, True, "shoes", (2, 2), relief=rel, drop=drop, tint=zone))
        out.append(piece("shoerim_" + n, piping(np.vstack([ring, ring[:3]]), .0021 * (.4 + .6 * k)), True, "stripe" if kind == "cloth" and s.girl else "shoes", (1, 1), flat=True))
        flat, tall = shoe(s, n), q["sole"] * (.4 + .6 * k)
        out.append(piece("shoesole_" + n, sole(flat, tall, .0058), True, "sole", (1, 4), relief=lambda s_, r_, W_, H_: stitch(r_ / H_ * .02 - .004, s_) + (.0007 * bump((r_ / .0028) % 1 - .5, .4) if kind == "cloth" else 0)))
        if q.get("heel"):  # 后跟：比底宽一丝，前头齐齐切断
            out.append(piece("shoeheel_" + n, sole(flat[:int(.30 * len(flat))], tall * .92, .0070), True, "sole", (1, 5)))
        if kind == "sneaker":
            out.append(piece("shoeline_" + n, sole(flat, tall, .0072)[6:8] + np.array([[[0, -.0080 * k, 0]], [[0, -.0035 * k, 0]]]), True, "stripe", (1, 4), flat=True))
        if q.get("laces"):
            a, b, c, slot = q["laces"]
            rows = lace_rows(X, a, b, c)
            for i, w in enumerate(laces(X, rows, .0125 * k, .0044 * k, tail=kind == "sneaker")):
                out.append(piece("shoelace%d_%s" % (i, n), w, False, slot, (1, 1), flat=True, flip="keep"))
            for i, w in enumerate(eyelets(X, rows, .0140 * k, .0030 * k)):
                out.append(piece("shoelace_eye%d_%s" % (i, n), w, True, "metal", (1, 1), flat=True))
        if kind == "mary":  # 横过脚背的一根带子，外侧一粒扣
            out.append(piece("shoestrap_" + n, ribbon(foot, True, [(.5 - .27, .395), (.5, .43), (.5 + .27, .395)], .011 * (.3 + .7 * k), .0052, n=26, m=5, soft=1.5), False, "shoes", (1, 1), flat=True, flip="keep"))
            c = Cloth(ribbon(foot, True, [(.5 - .27, .395), (.5, .43), (.5 + .27, .395)], .011 * k, .0060, n=26, m=5, soft=1.5), False)
            u = .80 if sg > 0 else .20
            p_, n_ = c.at(np.array(2.0), np.array(u * 25))
            n_ = n_ * np.sign(n_[1])
            t_ = unit(np.cross(n_, [0, 0, 1.0])); b_ = np.cross(n_, t_)
            a_ = np.linspace(-np.pi, np.pi, 14, endpoint=False)[:, None]
            out.append(piece("shoebtn_" + n, np.stack([p_ + (t_ * np.cos(a_) + b_ * np.sin(a_)) * .0052 * r + n_ * h for r, h in ((.02, .0042), (.55, .0038), (.9, .0022), (1.0, -.001))]), True, "metal", (1, 1), flat=True))
        if kind == "loafer":  # 横带：正中开一道小口
            out.append(piece("shoestrap_" + n, ribbon(X, True, [(.5 - .24, .545), (.5, .575), (.5 + .24, .545)], .021 * k, .0024, n=30, m=7), False, "shoes", (1, 1), flat=True, flip="keep",
                             relief=lambda s_, r_, W_, H_: stitch(np.minimum(s_, W_ - s_) - .003, r_, on=np.ones_like(s_ * r_)) - .0016 * step(.0035 - np.abs(s_ - W_ * .5), .001) * step(.011 - np.abs(r_ - H_ * .5), .001)))
    for p in out:
        if p.get("tint"):
            p["zones"] = p["tint"]
    return out


def hem_on(X, foot, low, start=.80):
    """长裤的裤脚：从小腿往下是一根干净的直筒，后头垂到鞋跟，前头搭在鞋面上，压出一道浅浅的弯。
    布料模拟在脚面上堆出来的那一坨，往四边支棱成小钩子，不要了。"""
    nv, nu = X.shape[:2]
    i0 = int(start * nv)
    c0, c1 = X[i0].mean(0), X[int((start - .14) * nv)].mean(0)
    R = gaussian_filter1d(X[i0 - 2:i0 + 3].mean(0) - c0, 5, axis=0, mode="wrap") * [1, 0, 1]
    d = (c0 - c1) / (c1[1] - c0[1])
    f = foot.reshape(-1, 3)
    c_end = c0 + d * (c0[1] - low)
    c_end[2] += np.clip(f[:, 2].min() - .008 - (c_end[2] + R[:, 2].min()), -.03, .01)  # 整个裤脚往后坐，后跟罩在里头，不靠撑大
    a, r = np.arctan2(R[:, 0], R[:, 2]), np.hypot(R[:, 0], R[:, 2])
    o = np.argsort(a)
    h = f[f[:, 2] < c_end[2]]
    e = h[:, [0, 2]] - c_end[[0, 2]]
    big = np.clip(np.percentile((np.hypot(*e.T) + .006) / np.interp(np.arctan2(e[:, 0], e[:, 1]), a[o], r[o], period=2 * np.pi), 95), .96, 1.12)
    d = (c_end - c0) / (c0[1] - low)
    end = c_end + R * big
    top = np.array([np.max(f[np.hypot(f[:, 0] - p[0], f[:, 2] - p[2]) < .016][:, 1], initial=low - .01) for p in end])
    y = np.maximum(low + .010 * np.clip(R[:, 2] / np.abs(R[:, 2]).max(), 0, 1), top + .004)
    y = np.maximum(gaussian_filter1d(y, 16, mode="wrap") + .002, gaussian_filter1d(y, 5, mode="wrap") - .004)  # 前后高低慢慢过渡，两边不许掉下去两个尖
    t = np.linspace(0, 1, nv - i0)[:, None]
    H = X[i0, :, 1][None] * (1 - t) + y[None] * t
    C = c0 + d * (c0[1] - H)[..., None]
    front = np.clip(R[:, 2] / np.abs(R[:, 2]).max(), 0, 1) ** 2
    press = 1 + (big - 1) * t ** 1.5 - .045 * front[None] * np.exp(-((t - .62) / .16) ** 2)  # 搭在脚面上，往里折一下
    Y = np.stack([C[..., 0], H, C[..., 2]], -1) + R[None] * press[..., None]
    k = np.clip((np.arange(nv) - i0 + 6) / 12, 0, 1)[:, None, None]
    k = k * k * (3 - 2 * k)
    pad = np.concatenate([X[:i0], Y], 0)
    return gaussian_filter1d(X * (1 - k) + pad * k, 1.0, axis=0, mode="nearest")


def ribbon(X, close, path, width, off=.0028, n=80, m=5, soft=0):
    """贴在布面上的一条边：滚边、裤缝条、拉链、背带。path 是 [(横着几成, 竖着几成), ...]，折角自己抹圆。soft 整条抹顺多少格：背带、书包带是自己绷直的，不跟着布的小坑走。返回 (n, m, 3)。"""
    N = D.normals(X, close)
    if ((X - X.mean(1, keepdims=True)) * N).sum() < 0:
        N = -N
    nv, nu = X.shape[:2]
    p = np.array(path, float)
    seg = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(p * [1, .8], axis=0), axis=1))])
    q = np.linspace(0, seg[-1], n)
    u, v = [gaussian_filter1d(np.interp(q, seg, p[:, c]), 1.2, mode="nearest") for c in (0, 1)]

    def at(A, u, v):
        a, b = np.clip(v, 0, 1) * (nv - 1), (u % 1) * nu if close else np.clip(u, 0, 1) * (nu - 1)
        i, j = np.minimum(a.astype(int), nv - 2), b.astype(int)
        f, g = (a - i)[:, None], (b - j)[:, None]
        k = (j + 1) % nu if close else np.minimum(j + 1, nu - 1)
        j = j % nu
        return (A[i, j] * (1 - g) + A[i, k] * g) * (1 - f) + (A[i + 1, j] * (1 - g) + A[i + 1, k] * g) * f
    c, nn = at(X, u, v), unit(at(N, u, v))
    if soft:
        c, nn = gaussian_filter1d(c, soft, axis=0, mode="nearest"), unit(gaussian_filter1d(nn, soft * 1.5, axis=0, mode="nearest"))
        hull = D.Hull([shell(X, close)])
        for _ in range(3):  # 抹顺了会切进肩头，顶出来再抹
            f, fn = hull.near(c)
            c = c + nn * np.maximum(.0015 - ((c - f) * fn).sum(1), 0)[:, None]
            c = gaussian_filter1d(c, 1.5, axis=0, mode="nearest")
    side = unit(np.cross(nn, np.gradient(c, axis=0)))
    w = np.linspace(-.5, .5, m)
    lift = off * np.array([-.3] + [1.0] * (m - 2) + [-.3])
    return np.stack([c + side * width * a + nn * b for a, b in zip(w, lift)], 1)


def girdle(C, a, b, off=.006, gap=9):
    """腰带：照外套腰上那一圈往外让一点，前头敞着的口接上。a、b 是从第几成到第几成。"""
    nv, nu = C.shape[:2]
    r = np.linspace(a, b, 8) * (nv - 1)
    N = D.normals(C, False)
    if ((C - C.mean(1, keepdims=True)) * N).sum() < 0:
        N = -N
    rows = []
    for k, q in enumerate(r):
        x = C[int(q)] + N[int(q)] * (off if 0 < k < 7 else .001)
        t = np.linspace(0, 1, gap + 2)[1:-1, None]
        y = np.vstack([x, x[-1] * (1 - t) + x[0] * t + np.array([0, 0, .004]) * np.sin(t * np.pi)])
        rows.append(np.stack([gaussian_filter1d(y[:, c], 5, mode="wrap") for c in range(3)], 1))
    return np.array(rows)


def upright(C, tall=.042, lean=.10):
    """立领：领口一圈直直立起来，往脖子收一点，前头两个角抹圆。"""
    ring = C[2]
    o = unit((ring - ring.mean(0)) * [1, 0, 1])
    e = np.clip(np.minimum(np.linspace(0, 1, len(ring)), np.linspace(1, 0, len(ring))) / .06, 0, 1)
    h = tall * np.sqrt(1 - (1 - e) ** 2 * .75)
    out = [ring + o * .004 + np.array([0, 1.0, 0]) * (h * t)[:, None] - o * (tall * lean * t) for t in np.linspace(0, 1, 9)]
    return np.array(out + [out[-1] - o * .003, out[-1] - o * .004 - np.array([0, .010, 0])])


def tunic_relief(s, r, W, H):
    """中山装：门襟一道缝、五粒扣，上下四个贴袋带盖。"""
    m = np.minimum(s, W - s)
    z = seam(s - W * .5) + stitch(H - r - .022, s) + .0016 * step(s - .0, .002) * step(.020 - s, .002)
    for i in range(5):
        z = z + button(s, r, .010, .055 + .098 * i, .0095)
    for c, top, w, h in ((.085, .135, .092, .105), (.100, .365, .128, .150)):
        a, b = m - c, r - top
        box = np.minimum(np.minimum(w / 2 - np.abs(a), b), h - b)
        flap = np.minimum(np.minimum(w / 2 + .003 - np.abs(a), b + .004), h * .36 - b - .012 * np.abs(a) / w)
        z = z + .0020 * step(box, .0014) + stitch(box - .005, s + r) * (box > 0) + .0022 * step(flap, .0014) + button(m, r, c, top + h * .25, .0075)
    return z


def quilt_relief(s, r, W, H):
    """棉袄：一道道横着绗的线，中间鼓起来。"""
    k = (r / .062) % 1
    return .0042 * np.sin(np.pi * k) ** .7 - .0022 * bump((np.minimum(k, 1 - k)) * .062, .0030) + stitch(H - r - .016, s)


def puffed(X, close, pitch, tall, sleeve=0):
    """羽绒服的一格格（baffle）：两道绗线之间鼓起来，线上勒紧，线附近横着挤出细褶。pitch 一格多高，tall 鼓多少（米）。
    领口、下摆、袖口那一圈慢慢收住。"""
    N = D.normals(X, close)
    if ((X - X.mean(1, keepdims=True)) * N).sum() < 0:
        N = -N
    N = gaussian_filter(N, (3, 3, 0), mode=("nearest", "wrap" if close else "nearest", "nearest"))
    r = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(X, axis=0), axis=-1).mean(1))])
    n = max(2, round(r[-1] / pitch))
    t = r / r[-1] * n
    k = np.abs(np.sin(np.pi * t))[:, None]
    u = np.arange(X.shape[1])[None] / X.shape[1]
    rng = np.random.default_rng(3 + sleeve)
    w = sum(np.sin(2 * np.pi * (f * u + a)) * h for f, a, h in zip((23, 31, 41), rng.random(3), (.5, .4, .3)))  # 线两边挤出来的小褶，每一格错开
    w = w * np.cos(np.pi * np.floor(t))[:, None]
    e = np.clip(np.minimum(r, r[-1] - r) / .02, 0, 1)[:, None]
    if not close:  # 门襟两边是压平的，拉链才是一条直线
        e = e * np.clip(np.minimum(np.arange(X.shape[1]), np.arange(X.shape[1])[::-1]) / 12, 0, 1)[None]
    return X + N * (e * (tall * k ** .55 + .0016 * w * (1 - k) * np.minimum(1, k * 5)))[..., None]


def jacket_relief(s, r, W, H):
    """夹克：前襟拉链边、两只斜插袋、肩上的过肩、下摆一圈松紧。"""
    m = np.minimum(s, W - s)
    z = seam(s - W * .27) + seam(s - W * .73) + seam((r - .150) + .02 * np.cos(s / W * 2 * np.pi)) + stitch(m - .022, r)
    q = (m - .115) * .94 + (r - .37) * .34
    slot = np.abs(-(m - .115) * .34 + (r - .37) * .94) < .070
    z = z + slot * (.0024 * bump(q, .010) - .0018 * bump(q - .002, .0022))
    low = H - r
    return z + .0022 * step(.052 - low, .003) + .0014 * (low < .050) * bump((s / .0085) % 1 - .5, .5)


def seamless(X, close, at=.38, wide=.05):
    """裁的时候胸口那一圈射线从平着打换成往上打，布上留了一道横棱：就那几行，顺着竖向揉开。"""
    t = np.linspace(0, 1, X.shape[0])
    k = np.exp(-((t - at) / wide) ** 2)[:, None, None]
    return X + (gaussian_filter1d(X, .032 * X.shape[0], axis=0, mode="nearest") - X) * k


def long_folds(X, side, amount=.80):
    """垂坠的裤子：碎褶抹掉，只留从胯到裤脚那几道受力的长褶。"""
    m = ("nearest", "wrap", "nearest")
    broad = gaussian_filter(X, (16, 7, 0), mode=m)
    fine = X - broad
    t = np.linspace(0, 1, X.shape[0])
    k = amount * np.clip(1 - (t - .90) / .10, .35, 1)[:, None, None]
    # 长褶：竖着平均过以后还在的那部分起伏，留一半
    keep = gaussian_filter1d(fine, 34, axis=0, mode="nearest")
    return X - fine * k + gaussian_filter1d(keep, 2, axis=1, mode="wrap") * .7 * k


def crease(X, folds):
    """一道一道摆上去的受力褶。folds：[(绕一圈的位置 0~1, 高低 0~1, 半长米, 半宽米, 鼓多高米, 斜几度, 弯多少)]，0 圈位在背后，.5 正前。
    一面陡一面缓，两头收尖，挨着的那边陷下去一点，和真布叠起来一样。"""
    N = D.normals(X, True)
    if ((X - X.mean(1, keepdims=True)) * N).sum() < 0:
        N = -N
    nv, nu = X.shape[:2]
    girth = np.linalg.norm(np.diff(X, axis=1, append=X[:, :1]), axis=-1).sum(1)
    long = np.linalg.norm(np.diff(X.mean(1), axis=0), axis=-1).sum()
    u, v = np.arange(nu) / nu, np.linspace(0, 1, nv)
    h = np.zeros((nv, nu))
    for a, b, half, wide, tall, tilt, bow in folds:
        s = ((u[None] - a + .5) % 1 - .5) * girth[:, None]
        r = (v[:, None] - b) * long
        t = np.radians(tilt)
        x, y = s * np.cos(t) + r * np.sin(t), -s * np.sin(t) + r * np.cos(t)
        y = y - bow * (x / half) ** 2 * half
        w = wide * (1 + .5 * x / half * np.sign(tilt or 1))
        q = y / np.maximum(w, wide * .4)
        q = np.where(q > 0, q * 1.7, q)  # 底下那面陡
        body = np.exp(-q ** 2) - .45 * np.exp(-((q - 2.1) / 1.1) ** 2)
        h += tall * body * np.clip(1 - (x / half) ** 2, 0, 1) ** 1.3
    return X + N * h[..., None]


def denim(X, side, seed):
    """牛仔裤：模拟出来的一串小人字抹掉，换成人站久了压出来的那几处——胯根斜拉、膝盖后头横着叠、膝盖前头一两道斜的、裤脚堆。"""
    m = ("nearest", "wrap", "nearest")
    base = gaussian_filter(X, (13, 7, 0), mode=m)
    X = base + (X - base) * .12
    r = np.random.default_rng(seed)
    n = lambda c, w: c + r.normal(0, w)
    f = []
    # 褶要少、要大：一处两三道长的，不能是一片碎的，碎了像揉皱的纸
    for i in range(2):                                     # 胯根往外斜
        f.append((n(.5 + .07 * side, .02), .155 + .05 * i, n(.090, .01), .011, n(.0030, .0005), n(24, 5) * side, .1))
    for i, b in enumerate((.485, .535, .59)):              # 膝窝
        f.append((n(.0, .04), n(b, .006), n(.095, .012), n(.0145, .0015), n(.0054, .0006), n(0, 9), n(.12, .1)))
    for a, b, t in ((.62, .50, 28), (.40, .575, -24)):     # 膝盖前头和外侧拉出来的
        f.append((n(a, .03), n(b, .01), n(.105, .01), .015, n(.0040, .0005), n(t, 5) * side, -.10))
    for i, b in enumerate((.77, .85, .915)):               # 裤脚堆：左右错着来
        f.append((n((.36, .72, .20)[i], .04), n(b, .006), n(.125, .012), n(.0155, .001), n(.0062, .0006), n((10, -13, 8)[i], 4) * side, n(.10, .08)))
    f.append((n(.92, .04), n(.885, .006), n(.090, .012), .013, .0046, n(-10, 4) * side, .08))
    f.append((.80, .70, .16, .010, .0030, 76 * side, .05))  # 外侧一道长的顺下去
    return gaussian_filter(crease(X, f), (1.6, 1.4, 0), mode=m)


def smooth_wool(X, close, amount=.5):
    """呢子厚，折不出碎褶：小的抹掉一半，大的留着。"""
    m = ("nearest", "wrap" if close else "nearest", "nearest")
    return X + (gaussian_filter(X, (5, 4, 0), mode=m) - X) * amount


def calm(X, low, high, hull, gap=.002):
    """衬衫是绷在胸口上的，不贴着每一处起伏走：low 到 high 这段高度里抹平。
    抹完会陷进身子的地方，拿很宽的一片往外让，不顶出尖。"""
    m = ("nearest", "wrap")
    y = X[..., 1]
    w = np.clip((y - low) / .05, 0, 1) * np.clip((high - y) / .05, 0, 1)
    S = gaussian_filter(X, (9, 9, 0), mode=m + ("nearest",))
    N = D.normals(S, True)
    if ((S - S.mean(1, keepdims=True)) * N).sum() < 0:
        N = -N
    w = w * np.clip((gaussian_filter(N[..., 2], 4, mode=m) - .15) / .45, 0, 1)  # 只管前胸，腋下和后背不动，不然会鼓进袖子里
    w = (w * w * (3 - 2 * w))[..., None]
    X = X + (S - X) * w
    for _ in range(12):
        p, n = hull.near(X.reshape(-1, 3))
        need = np.clip(gap - ((X.reshape(-1, 3) - p) * n).sum(-1), 0, .02).reshape(X.shape[:2]) * w[..., 0]
        if need.max() < 5e-4:
            break
        X = X + N * (2.5 * gaussian_filter(need, 9, mode=m) * np.sqrt(w[..., 0]))[..., None]
    return X


def part_legs(X, side, crotch, gap=.011):
    """裆往下两条裤腿各走各的：靠中间那一面往回让，走起路来不会黏成一片。"""
    k = np.clip((crotch - X[..., 1]) / .09, 0, 1)
    k = k * k * (3 - 2 * k)
    d = X[..., 0] * side
    want = gap + np.log1p(np.exp(np.clip((d - gap) * 160, -40, 40))) / 160
    want = np.where(d - gap > .2, d, want)
    Y = X.copy()
    Y[..., 0] = side * (d + (want - d) * k)
    return Y


def ease_in(X, Y, hem):
    """往里收的那一截和没收的地方慢慢接上，外套下摆（高度 hem）底下不留一道台阶。"""
    m = ("nearest", "wrap", "nearest")
    d = (Y - X) * np.clip((X[..., 1:2] - hem + .012) / .035, 0, 1)
    return X + np.where(np.abs(d) > 1e-4, .35 * d, 0) + .65 * gaussian_filter(d, (4, 3, 0), mode=m) + .25 * gaussian_filter(d, (14, 5, 0), mode=m)


def socket(S, C, close, cap=.34):
    """袖子每一竖条从第几行起钻出衣身。之前那段藏在衣身里头，抬手会翻出来，不要；从这里起像缝在衣身上。
    cap：最多到第几成，腋下再往下是袖子挨着腰，不是缝在上头（短袖整条短，几成就要大）。"""
    f, n = D.Hull([shell(C, close)]).near(S.reshape(-1, 3))
    deep = ((S.reshape(-1, 3) - f) * n).sum(1).reshape(S.shape[:2])
    out = deep > .001
    first = np.where(out.any(0), out.argmax(0), 0)
    return gaussian_filter1d(np.minimum(first, int(cap * len(S))).astype(float), 3, mode="wrap")


def inside(S, C, close, cap=.34):
    return np.arange(len(S))[:, None] < socket(S, C, close, cap)[None] - 5


def buried(X, over, edge, hem, keep=.035):
    """里头那件被外套盖严了的地方。over 外套的格子；edge 前襟两条边、hem 下摆附近留一圈，走动的时候露出来不能是空的。扣严了的外套下摆不用留，坐下来反倒露一道白边。"""
    x = X.reshape(-1, 3)
    d, i = cKDTree(over.reshape(-1, 3)).query(x)
    nv, nu = over.shape[:2]
    r, c = np.unravel_index(i, (nv, nu))
    far = np.minimum(cKDTree(edge).query(x)[0], cKDTree(hem).query(x)[0]) > keep
    return ((d < .045) & far & (r > .05 * nv) & (r < .97 * nv) & (c > 3) & (c < nu - 4)).reshape(X.shape[:2])


def _pants(s, L, R, pants, skin):
    """两条裤腿落完以后：裁裤脚、理褶子、中缝对齐、裆往下分开走。"""
    cut = int(L.shape[0] * pants["cut"])  # 裤脚最底下那一圈托在鞋面上，卷成一团，裁掉
    L, R = D.even(L[:cut], True), D.even(R[:cut], True)
    v = s.trunk[0]
    crotch = v[(np.abs(v[:, 0]) < .008) & (v[:, 1] < s.J["hips"][1])][:, 1].min() - .012
    cut = [q.copy() for q in (L, R)]
    for q in (L, R):  # 裤脚压到鞋面上
        q[..., 1] -= pants.get("sink", 0) * np.clip((np.linspace(0, 1, len(q)) - .70) / .30, 0, 1)[:, None] ** 1.5
    if pants["stuff"] == "denim":  # 牛仔布硬，大腿里侧不会皱成一串小人字
        L, R = denim(L, 1, 4), denim(R, -1, 9)
    else:
        L, R = long_folds(L, 1), long_folds(R, -1)
        low = np.clip((np.linspace(0, 1, len(L)) - .84) / .10, 0, 1)[:, None, None]  # 裤脚堆在鞋面上皱成的一圈花边抹平
        L, R = [q + (gaussian_filter(q, (3, 9, 0), mode=("nearest", "wrap", "nearest")) - q) * low for q in (L, R)]
    # 抹平以后小腿、胯骨可能顶出来，往外让一点；中缝那面墙在身子里头，不许动。脚脖子以下是鞋的事
    L, R = [q + (D.clear(q, True, skin, .008) - q) * np.clip((np.abs(q[..., :1]) - .02) / .03, 0, 1) * (q[..., 1:2] < s.J["th_l"][1]) * np.clip((q[..., 1:2] / s.J["kn_l"][1] - .30) / .35, 0, 1) for q in (L, R)]
    # 裆往上，中缝两边要对得上：抹圆了的那个角还原
    L, R = [q + (o - q) * np.clip((.040 - np.abs(o[..., :1])) / .025, 0, 1) * np.clip((o[..., 1:2] - crotch) / .03, 0, 1) for q, o in zip((L, R), cut)]
    L, R = part_legs(L, 1, crotch), part_legs(R, -1, crotch)
    for q, sg in ((L, 1), (R, -1)):  # 两片在中缝叠上一点，不透光
        k = np.clip((q[..., 1] - crotch + .01) / .02, 0, 1) * np.clip((.012 - q[..., 0] * sg) / .010, 0, 1)
        q[..., 0] -= sg * k * np.maximum(q[..., 0] * sg + .002, 0)
    return L, R, crotch


def _tucked(s, K, C, L, R, pants, over):
    """裤子掖进毛衣和外套底下，裤脚罩住鞋。"""
    under = D.Hull([shell(K, True)])
    gap = .030 if C[..., 1].min() < s.J["th_l"][1] - .02 * s.H else .012  # 大衣过了胯的，裤腿往后迈的时候要有地方，不然从后摆里戳出来
    L, R = [ease_in(q, D.tuck(D.tuck(q, True, under, .010), True, over, gap), C[-1, :, 1].mean()) for q in (L, R)]
    # 裤脚罩在鞋外头，后跟不从布里顶出来
    foot = [boot(s, n, .125 * s.H / 1.76) if pants.get("shoes") == "hitop" else shoe(s, n, up=LOW.get(pants.get("shoes"), {}).get("up", .052), peak=1.0 if pants.get("shoes") in LOW else 0.0) for n in "lr"]
    if pants.get("rib"):  # 裤脚有松紧的，平平地箍在鞋口上头，不往鞋面上搭
        body = D.Hull([s.trunk])  # 外套敞得开，胯两边看得见：往里掖过头的裤腰推回身子外头
        low = K[-1, :, 1].mean() + .012  # 只管里衣下摆往下露出来的那一截，往上还掖着
        L, R = [q + (D.clear(q, True, body, .002) - q) * np.clip((low - q[..., 1:2]) / .015, 0, 1) for q in (L, R)]
        return *[gathered(D.even(q, True, .8), s.J["an_" + n], *pants["rib"]) for q, n in ((L, "l"), (R, "r"))], foot
    if pants.get("shoes") in LOW:
        L, R = [hem_on(D.even(q, True, .8), f, pants.get("fall", .030)) for q, f in zip((L, R), foot)]
        return L, R, foot
    low = np.clip((np.linspace(0, 1, L.shape[0]) - .86) / .08, 0, 1)[:, None, None]
    L, R = [q + (D.clear(q, True, D.Hull([shell(f, True)]), .004) - q) * low for q, f in zip((L, R), foot)]
    if pants["stuff"] != "denim":
        L, R = [q + (gaussian_filter1d(q, 6, axis=1, mode="wrap") - q) * low for q in (L, R)]
    L, R = D.even(L, True, .8), D.even(R, True, .8)
    if pants.get("cuffed"):
        L, R = [worn(narrow(q, f), sg, 5 + sg) for q, f, sg in zip((L, R), foot, (1, -1))]
        body, k = D.Hull([s.trunk]), np.clip((np.linspace(0, 1, len(L)) - .45) / .08, 0, 1)[:, None, None]
        L, R = [q + (D.clear(q, True, body, .008) - q) * k for q in (L, R)]  # 小腿肚比裤脚粗，收窄了会顶出来
    return L, R, foot


def worn(X, side, seed):
    """直筒裤穿出来的受力褶：胯根往外斜拉两道，膝盖前头一道浅的、膝窝叠两三道，翻边上头堆两道。"""
    r = np.random.default_rng(seed)
    n = lambda c, w: c + r.normal(0, w)
    f = [(n(.5 + .06 * side, .02), .150 + .055 * i, .085, .011, .0042 - .0008 * i, n(26, 4) * side, .10) for i in range(3)]
    f += [(n(.02, .03), n(b, .006), .080, .012, h, n(t, 5) * side, .14) for b, h, t in ((.47, .0044, 8), (.52, .0060, -4), (.57, .0046, -12))]
    f += [(n(.60, .02), .50, .080, .012, .0036, 30 * side, -.10), (n(.38, .02), .57, .075, .011, .0030, -26 * side, -.10)]
    f += [(n(a, .03), n(b, .006), .085, .012, h, n(t, 3) * side, .12) for a, b, h, t in ((.34, .775, .0040, 12), (.70, .83, .0052, -12), (.42, .885, .0050, 9), (.02, .86, .0042, -8))]
    f = [(a, b, h, w, tall * 1.5, t, c) for a, b, h, w, tall, t, c in f]
    return gaussian_filter(crease(X, f), (1.6, 1.4, 0), mode=("nearest", "wrap", "nearest"))


def fly(L, R, top, low, half=.021):
    """裤子前门襟：盖在正中那条接缝上的一长条，两边接上去的褶子都压在底下。"""
    P = np.vstack([L.reshape(-1, 3), R.reshape(-1, 3)])
    P = P[(np.abs(P[:, 0]) < half + .02) & (P[:, 1] < top + .02) & (P[:, 1] > low - .02)]
    P = P[P[:, 2] > np.median(P[:, 2])]
    x, y = np.meshgrid(np.linspace(-half * .55, half, 9), np.linspace(top, low, 40))
    t = np.linspace(0, 1, 40)[:, None]
    x = x * (1 - .55 * np.clip((t - .72) / .28, 0, 1) ** 2)  # 底下收成一个弯，明线跟着拐
    d = ((x[..., None] - P[:, 0]) / .007) ** 2 + ((y[..., None] - P[:, 1]) / .010) ** 2
    w = np.exp(-d + d.min(-1, keepdims=True))
    z = gaussian_filter((w * P[:, 2]).sum(-1) / w.sum(-1), (2, 1), mode="nearest")
    e = np.minimum(np.linspace(0, 1, 9), np.linspace(1, 0, 9)) * 8
    return np.stack([x, y, z + .0036 * np.clip(e, .1, 1)], -1)


def narrow(X, foot, start=.58, room=.012):
    """卷边的裤脚：小腿往下收成一个干净的椭圆，罩住鞋帮，不照布料模拟堆在鞋面上的那一坨。"""
    nv, nu = X.shape[:2]
    top = foot[: len(foot) // 6].reshape(-1, 3)
    lo, hi = top.min(0), top.max(0)
    a = np.unwrap(np.arctan2(*(X[int(start * nv)] - X[int(start * nv)].mean(0))[:, [0, 2]].T))
    ring = np.stack([np.sin(a) * ((hi - lo)[0] / 2 + room), 0 * a, np.cos(a) * ((hi - lo)[2] / 2 + room)], 1) + (lo + hi) / 2 * [1, 0, 1]
    t = np.linspace(0, 1, nv)
    y = np.interp(t, [start, 1], [X[int(start * nv), :, 1].mean(), X[-1, :, 1].mean()])
    k = np.clip((t - start) / (.93 - start), 0, 1)
    k = (k * k * (3 - 2 * k))[:, None, None]
    base = np.where((t > start)[:, None, None], X[int(start * nv)][None] * .5 + X * .5, X)
    want = ring[None] + np.stack([0 * y, y, 0 * y], 1)[:, None]
    return base * (1 - k) + want * k


def seated(S, C, close, cap, up=.0028):
    """袖子缝在衣身上：每一竖条从它钻出衣身的地方重新排起，头一圈正好压在袖窿那条线上，边是顺的；
    接着往外鼓一点再慢慢落回去，肩头有一道清楚的接缝，不是两块布糊在一起。"""
    nv, nu = S.shape[:2]
    st = np.maximum(socket(S, C, close, cap) - 2.0, 0)
    v = st[None] + (nv - 1 - st[None]) * np.linspace(0, 1, nv)[:, None]
    u = np.broadcast_to(np.arange(nu), v.shape)
    S = np.stack([map_coordinates(S[..., c], [v, u], order=1, mode="nearest") for c in range(3)], -1)
    d = np.arange(nv)[:, None]
    return S + Cloth(S, True).N * (up * np.clip((d - 1) / 3, 0, 1) * np.exp(-d / (.10 * nv)))[..., None]


def _rim(C):
    """大衣下摆绕一圈，每个方向有多高。"""
    a = np.arctan2(C[-1, :, 0], C[-1, :, 2])
    o = np.argsort(a)
    return a[o], gaussian_filter1d(C[-1, o, 1], 4, mode="wrap")


def _skirted(s, K, C, pants, over):
    """裙子、连裤袜：裙子不落布，褶是一道道压出来的；毛衣掖进裙腰，裙腰藏在大衣底下。
    pants["keep"] 大衣盖住的裙子留多高：长大衣坐下会往两边滑，留少了就露出大腿。"""
    k = s.H / 1.66
    S = skirt(s, pants["rise"] * k, s.J["kn_l"][1] * pants["hem"], pants["flare"], pants["pleats"], pants["deep"] * k, nu=pants["pleats"] * 12, nv=72, start=C[-1, :, 1].mean() + .03)
    hem = C[-1, :, 1].mean()
    w = np.clip((S[..., 1:2] - hem + .030) / .022, 0, 1)  # 比大衣下摆再低一截就开始往里收，不然一个个褶尖从下摆戳出来，咬成花边
    S = S + w * (D.tuck(S, True, over, .020) - S)
    w = np.clip((S[0, :, 1].min() + .004 - K[..., 1:2]) / .012, 0, 1)
    s.knit = K + w * (D.tuck(K, True, D.Hull([shell(S, True)]), .006) - K)
    waist = s.J["hips"][1] + .04
    out = [piece("skirt", S, True, "bottom", (6, 2), drop=S[..., 1] > np.interp(np.arctan2(S[..., 0], S[..., 2]), *_rim(C)) + pants.get("keep", .035), relief=lambda s_, r_, W_, H_: stitch(H_ - r_ - .014, s_), hang=lambda x: waist - x[:, 1])]
    for n in "lr":
        P, _ = s.leg(n, lambda v: .0018, rise=.02, hem=-.02, hold=.97)
        if "keep" in pants:  # 大腿面上那截往里收：坐下时裙子就搭在腿面上，不收就顶穿了
            t = np.clip((P[..., 1:2] - S[-1, :, 1].mean() - .03 * k) / (.05 * k), 0, 1)
            P = P + (P.mean(1, keepdims=True) - P) * t * [.38, 0, .38]
        if s.H < 1.35:  # 孩子的小腿粗，靴口那截裤袜收一收，不然从靴帮里鼓出来
            t = np.clip((.285 * k - P[..., 1:2]) / (.045 * k), 0, 1)
            P = P + (P.mean(1, keepdims=True) - P) * t * [.26, 0, .26]
        y = P[:, :-1 if P.shape[1] % 2 else None, 1]
        out.append(piece("leg_" + n, P[:, :-1] if P.shape[1] % 2 else P, True, "socks", (6, 6), drop=(y > S[-1, :, 1].mean() + .16 * k) | (y < (.222 if s.H < 1.35 else .130) * k), relief=lambda s_, r_, W_, H_: .0004 * bump((s_ / .0036) % 1 - .5, .5)))
    return out, [boot(s, n, (.235 if s.H < 1.35 else .190) * k, snug=.001) for n in "lr"]


def _high_shoes(s, kind, foot):
    """短靴和高帮帆布鞋：鞋身、包头、鞋底、鞋带。"""
    k, out = s.H / 1.7, []
    for n, X in zip("lr", foot):
        flat = shoe(s, n)
        # 皮子、帆布走出来的折：脚腕前头叠两三道，两边各一道，脚趾弯的地方两道浅的
        sg, big = (1 if n == "l" else -1), 1.0 if kind == "boot" else .7
        X = crease(X, [(.5 + a, b, h, w, t * big, d, .12) for a, b, h, w, t, d in ((.16, .33, .034, .0065, .0030, 14), (-.16, .345, .034, .0065, .0028, -12), (.17, .40, .038, .0070, .0034, 4), (-.17, .41, .038, .0070, .0034, -4), (.04 * sg, .315, .030, .006, .0018, 0), (.13, .73, .026, .0045, .0016, -10), (-.13, .735, .026, .0045, .0016, 10), (.22, .24, .040, .009, .0022, 26), (-.23, .22, .040, .009, .0022, -24))])
        if kind == "boot":
            rel = lambda s_, r_, W_, H_: stitch(r_ - .006, s_, on=np.ones_like(s_ * r_)) + .0016 * step(r_ / H_ - .70 - 1.2 * (np.abs(s_ - W_ * .5) / W_) ** 2, .006) + stitch((r_ / H_ - .72 - 1.2 * (np.abs(s_ - W_ * .5) / W_) ** 2) * H_, s_, on=np.ones_like(s_ * r_)) + (.0016 * step(np.abs(s_ - W_ * .5) - .013, .0015) + stitch(np.abs(s_ - W_ * .5) - .018, r_, on=(r_ < .60 * H_) * np.ones_like(s_ * r_))) * (r_ < .60 * H_)
            zone, bar, lace = [], .024, "ink"
        else:
            rel = lambda s_, r_, W_, H_: stitch(r_ - .005, s_, on=np.ones_like(s_ * r_)) + (.0014 * step(np.abs(s_ - W_ * .5) - .014, .0015) + stitch(np.abs(s_ - W_ * .5) - .032, r_, on=(r_ < .66 * H_) * np.ones_like(s_ * r_))) * (r_ < .66 * H_) + .0020 * step(r_ / H_ - .80, .006)
            zone, bar, lace = [("sole", .82, 1, 0, 1)], .024, "paper"
        out.append(piece("shoe_" + n, X, True, "shoes", (3, 4), relief=rel, zones=zone))
        rows = lace_rows(X, .05, .61, 9) if kind == "boot" else lace_rows(X, .04, .72, 7)
        for i, q in enumerate(laces(X, rows, .0135 * k, .0050 * k)):
            out.append(piece("shoelace%d_%s" % (i, n), q, False, lace, (1, 1), flat=True, flip="keep"))
        for i, q in enumerate(eyelets(X, rows, .0150 * k)):
            out.append(piece("shoelace_eye%d_%s" % (i, n), q, True, "metal", (1, 1), flat=True))
        out.append(piece("shoesole_" + n, sole(flat, bar, .0065), True, "sole", (1, 5), relief=lambda s_, r_, W_, H_: .0010 * bump(r_ / H_ - .55, .05)))
        if kind == "boot":  # 后跟：一块矮的方跟
            i = int(.30 * len(flat))
            heel = sole(flat[:i], .012, .0075)
            out.append(piece("shoeheel_" + n, heel, True, "sole", (1, 6)))
        else:  # 鞋底上头一道红边
            out.append(piece("shoeline_" + n, sole(flat, .024, .0078)[6:8] * [1, 1, 1] + np.array([[[0, -.0085, 0]], [[0, -.0035, 0]]]), True, "stripe", (1, 5), flat=True))
    return out


def flung(C, chest, hem, top=.12):
    """敞着的外套，两襟往两边甩开：绕着身子把前头那半圈往后推，越到下摆开得越大（度，正中算起一边多少）。后背不动。"""
    v, n = np.linspace(0, 1, len(C)), C.shape[1]
    want = np.radians(np.interp(v, [0, top, .45, 1], [0, chest * .5, chest, hem]))[:, None]
    mid = np.stack([np.zeros(len(C)), (C[..., 2].min(1) + C[..., 2].max(1)) / 2], 1)[:, None]
    d = C[..., [0, 2]] - mid
    sd = np.where(np.arange(n) < n / 2, 1, -1) * np.sign(C[:, n // 4, 0].mean())  # 哪一襟：照裁片认，垂下来搭过正中的也推回自己那边
    a, r = np.arctan2(d[..., 0] * sd, d[..., 1]), np.linalg.norm(d, axis=-1)  # 0 是正前，往自己那边是正
    a = np.where(a < -np.pi / 2, a + 2 * np.pi, a)
    for h in (slice(0, n // 2), slice(n - n // 2, n)):
        e = a[:, h][:, :1] if h.start == 0 else a[:, h][:, -1:]
        w = np.maximum(want, e)
        q = np.clip((a[:, h] - e) / (np.pi - e), 0, 1)
        a[:, h] = np.where(a[:, h] > np.pi, a[:, h], w + (np.pi - w) * (q + (1 - q) ** 2 * q * (w - e) / np.pi * -.8))
    f = np.clip(1 - np.abs(a) / np.pi, 0, 1) ** 1.6
    r = r * (1 + .10 * f * (want / np.radians(max(hem, 1))) * np.clip((v - .4) / .6, 0, 1)[:, None])  # 甩开的那片离身子远一点
    out = C.copy()
    out[..., 0], out[..., 2] = mid[..., 0] + r * np.sin(a) * sd, mid[..., 1] + r * np.cos(a)
    return out


def gathered(L, at, start, size):
    """裤脚有松紧：从 start 往下收到贴着脚脖子（at 是脚踝的骨头，size 半径），收口上头那一截鼓出来堆着。"""
    v = np.linspace(0, 1, len(L))
    t = (np.clip((v - start) / (.95 - start), 0, 1) ** 2.4)[:, None, None]
    c = L.mean(1, keepdims=True) * (1 - t) + np.array([at[0], 0, at[2] - .004]) * t
    d = (L - c) * [1, 0, 1]
    r = np.linalg.norm(d, axis=-1, keepdims=True)
    a = np.arange(L.shape[1]) / L.shape[1] * 2 * np.pi
    pile = (np.exp(-((v - .885) / .035) ** 2)[:, None] * (.004 + .0030 * np.sin(7 * a + 1.3)))[..., None]  # 堆出来的几道褶
    want = r * (1 - t) + np.minimum(r, size) * t + pile
    return L + d / np.maximum(r, 1e-6) * (want - r)


def _suit(body, girl, pants, knit, coat, lap, coll, slots, extra=None, paint=None):
    """外套加里衣加长裤，大人都是这一套裁法，尺寸不同：裤子和袖子先落，毛衣套在裤子外头，外套套在最外头。
    extra(s, C, K, SL, SR) 再往上缝别的小件；paint 哪一件的哪几块染别的颜色：(颜色格, 竖着从几成, 到几成, 横着从几成, 到几成)。"""
    s = Tailor(body, girl)
    skin, arms = D.Hull([s.trunk]), D.Hull([s.arms])
    jobs, dress = [], pants.get("kind") == "skirt"
    for n in "" if dress else "lr":
        P, pin = s.leg(n, pants["ease"], rise=pants["rise"], hem=pants["hem"])
        jobs.append((P, dict(stuff=pants["stuff"], hull=skin, pins=pin, slack=pants["slack"], wide=pants["wide"], gravity=pants.get("gravity", 1.0), floor=pants["floor"])))
    for n in "lr":
        P, pin = s.sleeve(n, coat["sleeve"])
        if coat.get("short"):  # 短袖：到上臂几成就剪断，袖口散着
            m = int(coat["short"] * len(P))
            P, pin = P[:m], pin[:m]
        jobs.append((P, dict(stuff=coat["stuff"], hull=arms, pins=pin, gap=.005, slack=coat.get("limp") or lerp([0, .15, .42, .56, .75, 1], [1, 1.02, 1.09, 1.07, 1.05, 1.10]), wide=1.01, seed=3)))
    form, _ = s.torso(knit["hem"], lerp([0, 1], [.002, .003]), neck=.004, dip=knit["dip"], smooth=8)  # 毛衣绷在一个抹平了的身子上，不照皮肤的小起伏
    P, pin = s.torso(knit["hem"], knit["ease"], neck=-.014 if knit.get("roll") else .008, dip=knit["dip"], smooth=8, cap=knit["dip"] == NECK)
    jobs.append((P, dict(stuff="knit", hull=D.Hull([shell(form, True)]), pins=pin, gap=.004, slack=lerp([0, .4, .8, 1], [1, 1.02, 1.07, 1.05]), wide=lerp([0, .5, .9, 1], [1, 1.01, 1.02, .98]))))
    form, _ = s.torso(coat["hem"], lerp([0, 1], [.006, .012]), open_=min(2.0, coat["open"]), convex=True, smooth=8)
    P, pin = s.torso(coat["hem"], coat["ease"], open_=coat["open"], neck=.006, convex=True, smooth=8)
    if coat.get("tie"):  # 腰带勒着的那一圈不动
        pin = np.maximum(pin, .9 * np.exp(-((np.linspace(0, 1, P.shape[0]) - coat["tie"]) / .018) ** 2)[:, None])
    if coat.get("nip"):  # 收腰的那一圈绷住
        pin = np.maximum(pin, .85 * np.exp(-((np.linspace(0, 1, P.shape[0]) - coat["nip"]) / .030) ** 2)[:, None])
    if coat.get("hold"):  # 有里子有衬的硬大衣，腰以上不往下坠：不然布堆在收腰那一圈上头，胸背横着一道棱
        pin = np.maximum(pin, coat["hold"] * np.clip((coat["nip"] - np.linspace(0, 1, P.shape[0])) / .06 + 1, 0, 1)[:, None])
    if coat["open"] < 1:  # 扣着的门襟两边不许散开
        pin[:, :3] = pin[:, -3:] = np.maximum(pin[:, :3], .9 if coat.get("shut", 1) == 1 else 0)
    jobs.append((P, dict(stuff=coat["stuff"], hull=D.Hull([shell(form, False)]), pins=pin, close=False, gap=.009, slack=coat.get("slack", lerp([0, .3, .7, 1], [1, 1.0, 1.03, 1.02])), wide=coat.get("broad", lerp([0, .3, 1], [1, 1.0, 1.02])), gravity=coat.get("gravity", 1.0), seed=5)))
    r = sew(jobs)
    SL, SR, K, C = r[-4:]
    if not dress:
        L, R, crotch = _pants(s, r[0], r[1], pants, skin)
    C, K = seamless(C, False), seamless(K, True)
    n = int(SL.shape[0] * .935)
    SL, SR = D.even(SL[:n], True, wide=30), D.even(SR[:n], True, wide=30)
    C, SL, SR = smooth_wool(C, False, .6), smooth_wool(SL, True), smooth_wool(SR, True)
    if coat.get("lip"):
        if not coat.get("short"):
            SL, SR = arm_folds(SL, 11), arm_folds(SR, 12)
        k = np.clip((np.linspace(0, 1, len(C)) - .60) / .30, 0, 1)[:, None]  # 下摆放平：布搭在屁股上，身后会垂成一个弧
        print("下摆高低差 %.3f 米" % np.ptp(C[-1, :, 1]))
        C[..., 1] += (C[..., 1].mean(1, keepdims=True) - C[..., 1]) * k * k * (3 - 2 * k)
    if coat.get("fling"):
        C = flung(C, *coat["fling"])
    C = D.even(C, False, wide=45)
    if coat.get("puff"):  # 绗了线的羽绒、棉花：一格一格真鼓出来，剪影上看得见，不只画在法线上
        # vest：坎肩，袖子是里头那件的，不鼓
        C, SL, SR = [q if up and coat.get("vest") else puffed(q, cl, *coat["puff"], up) for q, cl, up in ((C, False, 0), (SL, True, 1), (SR, True, 1))]
    if coat["open"] < 1:  # 扣着的：两边门襟拉到正中，左边那片压住右边一点
        k = np.clip(1 - np.arange(C.shape[1]) / 14, 0, 1)[None, :, None] ** 1.5
        a, b = C[:, :1].copy(), C[:, -1:].copy()
        mid = (a + b) / 2 * [0, 1, 1]
        d = 0 if coat.get("meet") else 1  # meet：双排扣，门襟边在旁边，正中这条接缝要对平
        C = C + (mid + [-.004 * d, 0, .0025 * d] - a) * k + (mid + [.004 * d, 0, -.001 * d] - b) * k[:, ::-1]
    if coat.get("tie"):  # 束腰的：腰上下抹顺，布从腰带底下鼓出来一点，不是一层架子；腰带往下两襟搭上，下摆留一点口
        v = np.linspace(0, 1, len(C))
        w = np.exp(-((v - coat["tie"] + .01) / .10) ** 4)[:, None, None]
        C = C + (gaussian_filter1d(C, .040 * len(C), axis=0, mode="nearest") - C) * w
        k = np.clip(1 - np.arange(C.shape[1]) / 22, 0, 1)[None, :, None] ** 1.3 * (np.clip((v - coat["tie"] + .10) / .09, 0, 1) * (1 - .35 * np.clip((v - .75) / .25, 0, 1)))[:, None, None]
        a, b = C[:, :1].copy(), C[:, -1:].copy()
        mid = (a + b) / 2 * [0, 1, 1]
        C = C + (mid + [-.022, 0, .006] - a) * k + (mid + [.022, 0, -.002] - b) * k[:, ::-1]
    if lap:
        C = front(C, lap["neck"], lap["low"])
    if coat.get("lip"):
        SL, SR = [seated(q, C, False, coat.get("cap", .34)) for q in (SL, SR)]
    # 毛衣盖在裤腰外头，大衣盖在毛衣外头：盖住的往里收
    K = D.even(K, True)
    over = D.Hull([shell(C, False)])
    K = D.tuck(K, True, over, .006)
    waist = s.J["hips"][1] + .04
    if dress:
        out, foot = _skirted(s, K, C, pants, over)
        K = s.knit
    else:
        L, R, foot = _tucked(s, K, C, L, R, pants, over)
        kn = s.J["kn_l"][1]
        leg = dict(relief=pants.get("relief") or leg_relief(pants["stuff"]), hang=lambda x: kn - x[:, 1])
        out = [piece("leg_l", L, True, "bottom", **leg), piece("leg_r", R, True, "bottom", **leg)]
        s.legs = (L, R)
        if pants.get("cuffed"):  # 翻边盖住的那一截不要，不然裤腿从翻边里头顶出来
            for p in out:
                p["every"] = (5, 5)
                p["drop"] = np.broadcast_to((np.arange(len(p["X"])) > pants["cuffed"] * len(p["X"]))[:, None], p["X"].shape[:2])
            out.append(piece("placket_fly", fly(L, R, K[-1, :, 1].mean() + .03, crotch + .022), False, "bottom", (3, 2), flip="keep",
                             relief=lambda s_, r_, W_, H_: stitch(W_ - s_ - .004, r_, on=np.ones_like(s_ * r_)) + stitch(W_ - s_ - .009, r_, on=np.ones_like(s_ * r_)) + seam(s_ - W_ * .36)))
    hid = buried(K, C, np.vstack([C[:, 0], C[:, -1]]), C[-1] if coat["open"] > 1 else C[:1, :1].reshape(-1, 3) + 9)
    if knit.get("show"):  # 外头扣严了的，里衣只留领口往下这几成：抬胳膊时腋下不会从袖窿里挤出一块白的，也省面
        hid |= np.arange(len(K))[:, None] > knit["show"] * len(K)
    out += [piece("knit", K, True, slots[0], (7, 8), relief=knit.get("relief") or knit_relief(.055), drop=hid),
           piece("coat", C, False, "top", (5, 4) if coat.get("lip") else (6, 6), true=coat.get("lip"), relief=coat.get("relief") or coat_relief(coat["pocket"], coat["buttons"]), hang=lambda x: waist - x[:, 1]),
           *[piece("sleeve_" + n, S, True, "top", relief=coat.get("arm", sleeve_relief), cap=coat.get("cap", .34), **({} if coat.get("lip") else dict(drop=inside(S, C, False, coat.get("cap", .34)))), every=(5, 5) if coat.get("lip") else (6, 6)) for n, S in (("l", SL), ("r", SR))]]
    if knit.get("roll"):
        out.append(piece("roll", roll(s, K, knit["roll"]), True, slots[0], (2, 8)))
    else:
        out.append(piece("neckband", gaussian_filter1d(cuff(K, 0, .055, .0028), 1.0, axis=0), True, slots[0], (3, 8), relief=lambda s, r, W, H: .0010 * bump((s / .0050) % 1 - .5, .5) + .0015 * bump(H - r, .004)))
    if extra:
        out += extra(s, C, K, SL, SR)
    for p in out:
        p["zones"] = (paint or {}).get(p["name"], [])
    if pants.get("shoes") in ("boot", "hitop"):
        out += _high_shoes(s, pants["shoes"], foot)
        foot = []
    elif pants.get("shoes") in LOW:
        out += _low_shoes(s, pants["shoes"], 1.0)
        foot = []
    kind = pants.get("shoes") or (sneaker_relief if pants["stuff"] == "denim" else pump_relief)
    for n in "lr" if foot else "":
        out.append(piece("shoe_" + n, foot["lr".index(n)], True, "shoes", (4, 5), relief=kind))
        out.append(piece("shoesole_" + n, sole(foot["lr".index(n)], .021 if kind is sneaker_relief else .016), True, "sole", (1, 6)))
    if not coll:
        return out
    c, l, r = turn(C, D.Hull([shell(C, False), shell(SL, True), shell(SR, True)]), lap["low"], **coll)
    out.append(piece("collar", c, False, "trim", (2, 4), relief=edge_relief))
    if lap.get("lapel", True):
        out.append(piece("lapel_0", l, False, "trim", (2, 3), relief=edge_relief))
        out.append(piece("lapel_1", r, False, "trim", (2, 3), relief=edge_relief))
    return out


def boy_young(body):
    """小满：藏青呢子短大衣敞着，灰绿圆领毛衣，水洗牛仔裤。"""
    return _suit(body, False,
                 dict(stuff="denim", rise=.10, hem=-.035, floor=.050, cut=.985, sink=.022, wide=1.005, ease=lerp([0, .15, .3, .55, .8, 1], [.004, .009, .014, .021, .023, .024]),
                      slack=lerp([0, .1, .2, .45, .55, .65, .85, 1], [1, 1.005, 1.01, 1.015, 1.045, 1.02, 1.035, 1.10])),
                 dict(hem=-.045, dip=.050, ease=lerp([0, .3, .6, .95, 1], [.007, .010, .014, .020, .017])),
                 dict(stuff="wool", hem=-.190, open=8.0, pocket=(.125, .50), buttons=(.30, .41, .52), ease=lerp([0, .12, .3, .48, .7, 1], [.006, .006, .018, .020, .036, .062]), sleeve=lerp([0, .09, .18, .5, .9, 1], [.001, .003, .009, .012, .012, .014])),
                 dict(low=.50, neck=62), dict(wide=.078, stand=.026, fall=.042), ("accent",))


def girl_young(body):
    """阿蘅：梅红短外套，米白高领，高腰阔腿裤。"""
    return _suit(body, True,
                 dict(stuff="crepe", rise=.118, hem=-.045, floor=.02, cut=.965, wide=lerp([0, .1, .3, 1], [1, 1.01, 1.03, 1.08]), gravity=2.2, ease=lerp([0, .15, .3, .55, .8, 1], [.004, .010, .028, .050, .070, .085]),
                      slack=lerp([0, .15, 1], [1, 1.0, 1.01])),
                 dict(hem=.09, dip=.020, roll=.058, ease=lerp([0, .3, .6, .95, 1], [.006, .007, .009, .013, .010])),
                 dict(stuff="wool", hem=.030, open=9.0, pocket=(.115, .375), buttons=(.300, .385, .470), ease=lerp([0, .12, .3, .45, .7, 1], [.006, .006, .016, .028, .040, .046]), sleeve=lerp([0, .09, .18, .5, .9, 1], [.001, .002, .007, .010, .010, .012])),
                 dict(low=.56, neck=62), dict(wide=.066, stand=.024, fall=.036, tip=.048), ("inner",))


# —————————————————————————— 12-22 夜：两位青年的新行头。收肩收腰，扣子、袋盖、鞋带都是真做出来的，不只画在法线上

class Cloth:
    """在落好的一件布上量尺寸：横着从哪条边走几米、竖着从领口走几米，那一点在哪儿、朝哪儿。"""

    def __init__(s, X, close):
        s.X, s.close = X, close
        N = D.normals(X, close)
        s.N = -N if ((X - X.mean(1, keepdims=True)) * N).sum() < 0 else N
        s.down = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(X, axis=0), axis=-1).mean(1))])

    def uv(s, side, down):
        """side 从 u=0 那条边横着走几米（负数从 u=1 那头往回量），down 从上往下几米（负数从下摆往上量）。"""
        side, down = np.broadcast_arrays(np.asarray(side, float), np.asarray(down, float))
        down = np.where(down < 0, s.down[-1] + down, down)
        v = np.interp(down, s.down, np.arange(len(s.down)))
        seg = np.linalg.norm(np.diff(s.X, axis=1, append=s.X[:, :1] if s.close else None), axis=-1) if s.close else np.linalg.norm(np.diff(s.X, axis=1), axis=-1)
        run = np.concatenate([np.zeros((len(s.X), 1)), np.cumsum(seg, 1)], 1)
        u = np.zeros(side.shape)
        for i in np.ndindex(side.shape):
            r = run[int(round(v[i]))]
            u[i] = np.interp(side[i] % r[-1], r, np.arange(len(r)))
        return u, v

    def at(s, u, v):
        A = np.concatenate([s.X, s.N], -1)
        if s.close:
            A = np.concatenate([A, A[:, :1]], 1)
        u, v = np.asarray(u, float), np.asarray(v, float)
        q = np.stack([map_coordinates(A[..., c], [v.reshape(-1), u.reshape(-1)], order=1, mode="nearest") for c in range(6)], -1).reshape(*u.shape, 6)
        return q[..., :3], unit(q[..., 3:])


def stud(cloth, side, down, r=.011, h=.005, kind="button", lift=0.0):
    """一粒立体的扣子。button 是带边圈、四个眼的大衣扣，rivet 是牛仔上的工字铜扣。"""
    u, v = cloth.uv(side, down)
    p, n = cloth.at(u, v)
    t = unit(np.cross(n, [0, 1.0, 0]))
    b = np.cross(n, t)
    prof = [(.02, .62), (.50, .62), (.60, 1.0), (.84, 1.0), (.98, .70), (1.0, .30), (.90, -.2)] if kind == "button" else [(.02, .85), (.34, 1.0), (.42, .72), (.70, .74), (.86, .95), (1.0, .45), (.95, -.2)]
    a = np.linspace(-np.pi, np.pi, 20, endpoint=False)
    return np.stack([p + (t * np.cos(a)[:, None] + b * np.sin(a)[:, None]) * r * q + n * (h * z + .0008 + lift) for q, z in prof])


def patch(cloth, side, down, w, h, off=.0032, point=0.0, tilt=0.0, round_=.10, n=15, m=17):
    """贴在布面上的一块：袋盖、贴袋、背后的半腰带。正中上沿在 (side, down)，宽 w、高 h（米）；point 下沿中间往下尖多少，tilt 斜多少（米每米）。"""
    x, y = np.meshgrid(np.linspace(-1, 1, m), np.linspace(0, 1, n))
    low = 1 + point / h * (1 - np.abs(x)) - round_ * np.abs(x) ** 8
    s, d = side + x * w / 2, down + y * low * h + x * w / 2 * tilt
    u, v = cloth.uv(s, d)
    p, nn = cloth.at(u, v)
    nn = unit(gaussian_filter(nn, (2, 2, 0), mode="nearest"))
    e = np.minimum(np.minimum(1 - np.abs(x), y) * w / 2, (1 - y) * h)
    lift_ = off * np.clip(e / .003, 0, 1) ** .5 + .0004
    return p + nn * lift_[..., None]


def shield(cloth, side, down, w, h, off, m=48):
    """别在胸前的盾形小徽：中间铺平，不跟着毛衣的坑走，边上往布里收。上边平、两边直、底下收成一个尖。"""
    u, v = cloth.uv(side, down)
    p, n = cloth.at(u, v)
    t = unit(np.cross([0, 1.0, 0], n))
    b = np.cross(n, t)
    a = np.linspace(-np.pi, np.pi, m, endpoint=False)
    c, q = np.cos(a), np.sin(a)
    R = 1 / np.maximum(np.abs(c) ** 5 + np.abs(q) ** 5, 1e-9) ** .2  # 圆角方
    x, y = R * c, R * q
    x = x * np.where(y < 0, np.sqrt(np.clip(1 - .92 * np.abs(y) ** 2.4, 0, 1)), 1)  # 底下收尖
    prof = [(.02, 1.0), (.40, 1.0), (.80, 1.0), (.92, .92), (1.0, .55), (1.0, -.6)]
    return np.stack([p + (t * x[:, None] * w / 2 + b * y[:, None] * h / 2) * e + n * (off * z - .0012 * (e * x[:, None]) ** 2) for e, z in prof])


def school_badge(cloth, side, down, k):
    """左胸的校徽：白边、梅红底，当中两个套着的白圈（同岁）。"""
    out = [piece("zip_badge%d" % i, shield(cloth, side, down, w * k, h * k, z * k), True, slot, (1, 1), flat=True)
           for i, (slot, w, h, z) in enumerate((("inner", .031, .036, .0028), ("accent", .0250, .0300, .0036)))]
    p, n = cloth.at(*cloth.uv(side, down))
    t = unit(np.cross([0, 1.0, 0], n))
    b = np.cross(n, t)
    a, c = np.linspace(0, 2 * np.pi, 25), np.linspace(-np.pi, np.pi, 6, endpoint=False)[None, :, None]
    for i, sg in enumerate((1, -1)):
        d = t * np.cos(a)[:, None] + b * np.sin(a)[:, None]
        o = p + t * sg * .0030 * k + b * .0014 * k + n * .0038 * k + d * .0052 * k
        out.append(piece("zip_ring%d" % i, o[:, None] + (d[:, None] * np.cos(c) + n * np.sin(c)) * .00085 * k, True, "inner", (1, 1), flat=True))
    return out


def flap_relief(s, r, W, H):
    e = np.minimum(np.minimum(s, W - s), np.minimum(r, H - r))
    return stitch(e - .005, s + r, on=np.ones_like(s * r))


def boot(s, n, top, toe=.0, snug=0.0, nu=72, nv=110):
    """高帮鞋、短靴：从鞋口往下绕过脚腕，再往前到鞋头，一张格子。前头那条边是鞋口、脚背、鞋面，后头那条是后帮、后跟、鞋底。
    top 鞋帮多高（米），toe 鞋头往前多出来多少。u=.5 是正前。"""
    if s.H < 1.60:  # 孩子、少年的脚：下面的数都是照大人的脚写的，先放大了做，做好再缩回去
        from types import SimpleNamespace
        g = 1.62 / s.H
        return boot(SimpleNamespace(H=s.H * g, J={a: b * g for a, b in s.J.items()}, skin=(s.skin[0] * g,)), n, top * g, toe, snug, nu, nv) / g
    J, sg = s.J, 1 if n == "l" else -1
    v = s.skin[0]
    an = J["an_" + n]
    f = v[(v[:, 1] < an[1] + .01) & (v[:, 0] * sg > 0)]
    z0, z1 = f[:, 2].min() - .004, f[:, 2].max() + .007 + toe
    leg = next(q for q in (v[(np.abs(v[:, 1] - top) < d) & (v[:, 0] * sg > 0)] for d in (.025, .04, .06, .12)) if len(q) > 7)  # 腿上那一圈的点疏，够八个才量得准
    c0 = (leg.min(0) + leg.max(0)) / 2
    dz, dx = np.ptp(leg[:, 2]) / 2 + .007 - snug, np.ptp(leg[:, 0]) / 2 + .007 - snug
    az = f[np.abs(f[:, 1] - .085) < .012]
    fz, bz = az[:, 2].max() + .006, az[:, 2].min() - .011
    k = [0, .14, .28, .38, .46, .56, .70, .84, .93, .98, 1.0]
    A = np.array([(c0[2] + dz, top), (c0[2] + dz * .97, top * .72 + .024), (fz - .004, .098), (fz + .008, .084), (fz + .026, .074), (fz + .048, .064), (z1 - .072, .055), (z1 - .036, .047), (z1 - .014, .036), (z1 - .003, .026), (z1, .020)])
    B = np.array([(c0[2] - dz, top), (c0[2] - dz, top * .72 + .024), (bz - .001, .090), (z0 + .001, .055), (z0, .030), (z0 + .008, .012), (z0 + (z1 - z0) * .36, .010), (z0 + (z1 - z0) * .66, .010), (z1 - .030, .011), (z1 - .008, .014), (z1, .018)])
    t = np.linspace(0, 1, nv)
    from scipy.interpolate import PchipInterpolator
    A, B = PchipInterpolator(k, A)(t), PchipInterpolator(k, B)(t)

    def wide(z, y0, y1):
        m = f[(np.abs(f[:, 2] - z) < .012) & (f[:, 1] > y0) & (f[:, 1] < y1)]
        return ((m[:, 0].min() + m[:, 0].max()) / 2, np.ptp(m[:, 0]) / 2) if len(m) > 2 else (an[0], .03)
    L = z1 - z0 - toe
    ball, mid_, heel = [wide(z0 + L * q, 0, .06) for q in (.70, .48, .16)]
    ank = (az[:, 0].min() + az[:, 0].max()) / 2, np.ptp(az[:, 0]) / 2
    cx = PchipInterpolator(k, [c0[0], c0[0] * .6 + ank[0] * .4, ank[0], ank[0], heel[0] * .5 + ank[0] * .5, mid_[0], ball[0] * .5 + mid_[0] * .5, ball[0], ball[0] + .002 * -sg, ball[0] - .003 * sg, ball[0] - .003 * sg])(t)
    hw = PchipInterpolator(k, [dx, dx * .55 + ank[1] * .45 + .004, ank[1] + .006, ank[1] + .006, heel[1] + .008, mid_[1] + .006, ball[1] * .6 + mid_[1] * .4 + .006, ball[1] + .004, ball[1] * .80, ball[1] * .45, .004])(t)
    a = np.linspace(-np.pi, np.pi, nu, endpoint=False)
    X = np.zeros((nv, nu, 3))
    foot = np.clip((t - .34) / .16, 0, 1)
    for i in range(nv):
        sx, cy = np.sin(a), np.cos(a)
        e = 1 - .28 * foot[i]
        x = np.sign(sx) * np.abs(sx) ** e * hw[i]
        q = np.sign(cy) * np.abs(cy) ** np.where(cy < 0, 1 - .45 * foot[i], 1.0 + .05 * foot[i])
        w = (q + 1) / 2
        p = B[i] * (1 - w)[:, None] + A[i] * w[:, None]
        X[i] = np.stack([cx[i] + x, p[:, 1], p[:, 0]], 1)
    return X


def lace_rows(X, a, b, n):
    """鞋带一道道在第几成：照脚背上走的路程排匀，不照格子（格子在脚腕那儿挤）。返回 n+1 排鞋眼。"""
    line = X[:, X.shape[1] // 2]
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    t = np.linspace(0, 1, len(X))
    return np.interp(np.linspace(*np.interp([a, b], t, run), n + 1), run, t)


def laces(X, rows, half=.014, width=.0065, tail=True):
    """鞋带：从一排鞋眼斜着穿到下一排的对面，交叉着压在鞋舌上。rows 是每一排鞋眼在第几成，half 离正中多远（米）。"""
    out = []
    girth = np.linalg.norm(np.diff(X, axis=1, append=X[:, :1]), axis=-1).sum(1)
    wide = lambda v: half / np.interp(v, np.linspace(0, 1, len(X)), girth)
    for a, b in zip(rows[:-1], rows[1:]):
        for q in (1, -1):
            out.append(ribbon(X, True, [(.5 - wide(a) * q, a), (.5, (a + b) / 2), (.5 + wide(b) * q, b)], width, .0034 + .0016 * (q > 0), n=12, m=4))
    if tail:
        c = Cloth(X, True)
        p, n = c.at(np.array(.5 * X.shape[1]), np.array(rows[0] * (len(X) - 1)))
        side = np.array([1.0, 0, 0])
        for q in (1, -1):  # 两只耳朵
            t = np.linspace(0, 1, 16)[:, None]
            w = np.linspace(-.5, .5, 4)[None]
            loop = p + n * .006 + side * q * (.030 * np.sin(t * np.pi) ** .8 * (.4 + t * .6)) + np.array([0, -1.0, 0]) * (.028 * t * t) + n * (.008 * np.sin(t * np.pi))
            up = unit(np.cross(n, np.gradient(loop, axis=0)))
            out.append(loop[:, None] + up[:, None] * (w[..., None] * width))
    return out


def eyelets(X, rows, half=.014, r=.0036):
    """鞋眼：每排左右各一个压上去的小金属圈。"""
    c, out = Cloth(X, True), []
    girth = np.linalg.norm(np.diff(X, axis=1, append=X[:, :1]), axis=-1).sum(1)
    a = np.linspace(-np.pi, np.pi, 12, endpoint=False)[:, None]
    for v in rows:
        g = np.interp(v, np.linspace(0, 1, len(X)), girth)
        for q in (1, -1):
            p, n = c.at(np.array((.5 + half / g * q) * X.shape[1]), np.array(v * (len(X) - 1)))
            t = unit(np.cross(n, [0, .6, .8]))
            b = np.cross(n, t)
            out.append(np.stack([p + (t * np.cos(a) + b * np.sin(a)) * r * w + n * h for w, h in ((.40, .0012), (.62, .0026), (.86, .0024), (1.05, .0002))]))
    return out


def arm_folds(X, seed):
    """袖子上的受力褶：胳膊肘里侧叠着几道，上臂从腋下斜着拉出来两道，小臂袖口上头堆两道。大而少，碎了像揉皱的纸。"""
    r = np.random.default_rng(seed)
    n = lambda c, w: c + r.normal(0, w)
    mid = X[len(X) // 2]
    face = lambda d: float(np.argmax((mid - mid.mean(0)) @ np.array(d, float))) / X.shape[1]  # 朝哪个方向的那一竖条
    sg = np.sign(mid[:, 0].mean())
    fore, back, inner = face([-.35 * sg, 0, 1]), face([.4 * sg, 0, -1]), face([-1 * sg, 0, .2])
    f = [(n(fore, .02), n(b, .006), n(h, .004), n(.0090, .001), n(tall, .0003), n(t, 5) * sg, n(.14, .05)) for b, h, tall, t in ((.445, .040, .0030, 16), (.495, .046, .0042, -6), (.545, .042, .0036, -20))]
    f += [(n(back, .02), n(.50, .01), .040, .011, .0024, n(12, 5) * sg, -.15)]
    f += [(n(inner, .03), .20, .062, .010, .0032, n(38, 4) * sg, .10), (n(inner + .06 * sg, .03), .29, .055, .009, .0026, n(44, 4) * sg, .10)]
    f += [(n(fore, .06), n(.80, .01), .042, .009, .0030, n(-14, 4) * sg, .12), (n(back, .05), n(.87, .01), .044, .009, .0032, n(10, 4) * sg, .12)]
    f = [(a, b, h, w, tall * 1.6, t, c) for a, b, h, w, tall, t, c in f]
    return gaussian_filter(crease(X, f), (1.4, 1.2, 0), mode=("nearest", "wrap", "nearest"))


def peacoat_relief(line, back):
    """双排扣短大衣：前后公主线（princess seam）从袖窿顺到下摆，后中缝，搭过来的那条门襟边，下摆和门襟两趟明线。"""
    def f(s, r, W, H):
        one = np.ones_like(s * r)
        m = np.minimum(s, W - s)
        t = r / H
        pr = .118 - .030 * np.exp(-((t - .62) / .22) ** 2) + .030 * np.clip((t - .62) / .38, 0, 1)
        z = seam(m - pr) + seam(s - W * .5) + seam(np.abs(s - W * .5) - (.100 - .030 * np.exp(-((t - .62) / .22) ** 2) + .025 * np.clip((t - .62) / .38, 0, 1)))
        far = line * np.clip((t - back) / .085, 0, 1) ** .7  # 门襟边从驳头尖上斜着接下来，不是一道横台阶
        z = z + .0030 * step(far - s, .0014) * (t > back) - .0010 * bump(s - far - .002, .0025) * (t > back)
        z = z + stitch(s - far + .007, r, on=(t > back) * one) + stitch(H - r - .012, s, on=one) + stitch(H - r - .018, s, on=one)
        return z
    return f


HAIR_OUT = (np.arange(0, 45, 5), np.arange(40, 95, 5), np.array([
    [1.179, 1.188, 1.146, 1.14, 1.152, 1.171, 1.143, 1.182, 1.191, 1.273, 1.257], [1.178, 1.192, 1.153, 1.172, 1.157, 1.182, 1.161, 1.188, 1.198, 1.249, 1.237],
    [1.186, 1.201, 1.168, 1.184, 1.168, 1.199, 1.183, 1.2, 1.215, 1.235, 1.248], [1.197, 1.22, 1.185, 1.201, 1.186, 1.215, 1.205, 1.223, 1.239, 1.231, 1.304],
    [1.245, 1.241, 1.212, 1.224, 1.212, 1.241, 1.235, 1.254, 1.276, 1.235, 1.313], [1.289, 1.259, 1.244, 1.253, 1.249, 1.276, 1.273, 1.298, 1.323, 1.252, 1.326],
    [1.339, 1.249, 1.285, 1.294, 1.305, 1.329, 1.327, 1.351, 1.364, 1.285, 1.353], [1.375, 1.323, 1.331, 1.343, 1.382, 1.387, 1.393, 1.419, 1.427, 1.326, 1.39],
    [1.417, 1.364, 1.389, 1.4, 1.446, 1.45, 1.466, 1.464, 1.477, 1.377, 1.419]]))


def hairpins(s, bars, width=.0062, thick=.0026):
    """一字发卡：贴着头发外皮（HAIR_OUT 是阿蘅这顶头发每个方向有多厚，量出来的）的几根小扁条，两头圆。bars 是 [(起点方位, 高低, 终点方位, 高低), ...]。"""
    f = RegularGridInterpolator(HAIR_OUT[:2], gaussian_filter(HAIR_OUT[2], .8), bounds_error=False, fill_value=None)
    c, out = s.b["skull"][0], []
    for i, (a0, e0, a1, e1) in enumerate(bars):
        t = np.linspace(0, 1, 16)
        p = np.array([head_at(s, a, e, float(f((e, a))) - 1 + .055 + .022 * (i == 1)) for a, e in zip(a0 + (a1 - a0) * t, e0 + (e1 - e0) * t)])
        p = gaussian_filter1d(p, 2, axis=0, mode="nearest")
        n = unit(p - c)
        g = unit(np.gradient(p, axis=0))
        w = np.cross(g, n)
        r = np.sqrt(np.clip(1 - np.clip(np.abs(t - .5) * 2 - .90, 0, 1) ** 2 / .01, .04, 1))[:, None]
        a = np.linspace(0, 2 * np.pi, 10, endpoint=False)
        out.append(p[:, None] + w[:, None] * (np.sign(np.cos(a)) * np.abs(np.cos(a)) ** .5)[None, :, None] * r[:, None] * width / 2 + n[:, None] * np.sin(a)[None, :, None] * r[:, None] * thick / 2)
    return out


WAIST = .60


def girl_new(body):
    """阿蘅二十来岁（新）：梅红双排扣短大衣，收肩收腰，下摆散开；米白高领，格子百褶裙，黑连裤袜，系带短靴。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.66
        c = Cloth(C, False)
        H = c.down[-1]
        out = []
        for i, y in enumerate((.335, .455, .79)):
            for j, sd in enumerate((.046, -.046)):
                out.append(piece("zip_btn%d%d" % (i, j), stud(c, sd * (1 + .12 * (i == 0) + .10 * (i == 2)) * k, y * H, .0112 * k, .0058), True, "metal", (1, 1), flat=True))
        for j, sd in enumerate((.150, -.150)):
            q = patch(c, sd * k, .790 * H, .108 * k, .040 * k, .0048, tilt=.10 * (1 if sd > 0 else -1), round_=.12)
            out.append(piece("placket_flap%d" % j, q, False, "trim", (1, 1), relief=flap_relief, flip=False))
        g = girdle(C, WAIST - .036, WAIST + .036, .0055)  # 同料的腰带，勒在最细的地方，正前一只方扣，带尾从扣里穿出来往下搭
        out.append(piece("belt", g, True, "trim", (1, 3), relief=lambda s_, r_, W_, H_: stitch(np.minimum(r_, H_ - r_) - .005, s_, on=np.ones_like(s_ * r_)) + .0012 * bump(np.minimum(r_, H_ - r_) - .009, .0015)))
        gc = Cloth(g, True)
        Wb = np.linalg.norm(np.diff(g[4], axis=0), axis=-1).sum()
        mid = np.linalg.norm(np.diff(g[4], axis=0), axis=-1)[: C.shape[1] - 1].sum() + .5 * (Wb - np.linalg.norm(np.diff(g[4], axis=0), axis=-1)[: C.shape[1] - 1].sum())
        hb = gc.down[-1]
        a = np.linspace(-np.pi, np.pi, 44, endpoint=False)
        sq = lambda q: np.sign(q) * np.abs(q) ** .35
        p, n0 = gc.at(*gc.uv(mid % Wb, hb / 2))  # 方扣是硬的平片，不跟着腰带弯
        e1 = unit(np.cross([0, 1.0, 0], n0))
        e2 = np.cross(n0, e1)
        o = e1 * sq(np.sin(a))[:, None] * .020 * k + e2 * sq(np.cos(a))[:, None] * (.5 * hb + .003)
        b = np.linspace(-np.pi, np.pi, 8, endpoint=False)[:, None, None]
        frame = lambda o, r: p + n0 * .0065 + o + unit(o) * np.cos(b) * r + n0 * np.sin(b) * r
        out.append(piece("belt_buckle", frame(o, .0026), True, "metal", (1, 1), flat=True))
        t = np.linspace(-1, 1, 12)[:, None]
        c_ = np.linspace(-np.pi, np.pi, 8, endpoint=False)[None, :, None]
        out.append(piece("belt_tongue", (p + n0 * .0085 + e1 * t * .019 * k)[:, None] + (e2 * np.cos(c_) + n0 * np.sin(c_)) * .0016, True, "metal", (1, 1), flat=True))
        out.append(piece("belt_tail", patch(gc, (mid - .055 * k) % Wb, .10 * hb, .070 * k, .80 * hb, .0040, round_=.25, m=15), False, "trim", (1, 1), relief=flap_relief, flip=False))
        for i in range(3):
            out.append(piece("belt_eye%d" % i, stud(gc, (mid - (.036 + .016 * i) * k) % Wb, hb / 2, .0026, .0060, "rivet"), True, "metal", (1, 1), flat=True))
        for n, S in (("l", SL), ("r", SR)):
            q = Cloth(S, True)
            out.append(piece("sleevecuff_" + n, gaussian_filter1d(cuff(S, .885, 1.0, .0045), .8, axis=0), True, "trim", (3, 6), relief=lambda s_, r_, W_, H_: stitch(r_ - .006, s_, on=np.ones_like(s_ * r_)) + stitch(H_ - r_ - .006, s_, on=np.ones_like(s_ * r_))))
            for i in range(2):
                out.append(piece("sleevebtn%d_%s" % (i, n), stud(q, (.70 if n == "l" else .30) * np.linalg.norm(np.diff(S[-8], axis=0), axis=-1).sum(), -(.016 + .020 * i) * k, .0078 * k, .0095), True, "metal", (1, 1), flat=True))
        return out + [piece("hairpin_%d" % i, q, True, "stripe", (1, 1), flat=True) for i, q in enumerate(hairpins(s, [(47, 30, 72, 14), (50, 13, 69, 31)]))]
    out = _suit(body, True,
                 dict(kind="skirt", stuff="crepe", rise=.105, hem=1.25, flare=.25, pleats=22, deep=.023, shoes="boot"),
                 dict(hem=.06, dip=.020, roll=.050, ease=lerp([0, .3, .6, .95, 1], [.005, .006, .007, .010, .008])),
                 dict(stuff="wool", hem=.000, open=.3, shut=1, meet=True, nip=WAIST, hold=.55, slack=1.0, gravity=.6, cap=.18, lip=True, broad=lerp([0, .62, 1], [1, 1.0, 1.05]), relief=peacoat_relief(.072, .34), limp=lerp([0, .15, .42, .56, .75, 1], [1, 1.0, 1.03, 1.03, 1.01, 1.0]), arm=lambda s, r, W, H: seam(s - W * .02) + seam(s - W * .30),
                      ease=lerp([0, .10, .25, .42, .53, .60, .68, .85, 1], [.004, .005, .008, .009, .004, .001, .014, .044, .070]), sleeve=lerp([0, .09, .18, .5, .9, 1], [.0005, .001, .0045, .0075, .0085, .010])),
                 dict(low=.33, neck=60), dict(wide=.088, stand=.026, fall=.042, tip=.060), ("inner",), more)
    lap = next(p for p in out if p["name"] == "lapel_0")["X"]  # 驳头上别一枚小圆章
    q = Cloth(lap, False)
    out.append(piece("zip_pin", stud(q, .5 * np.linalg.norm(np.diff(lap[len(lap) // 3], axis=0), axis=-1).sum(), .33 * q.down[-1], .0072, .0035, "rivet"), True, "metal", (1, 1), flat=True))
    return out


def trucker_relief(s, r, W, H):
    """牛仔夹克（trucker jacket）：肩上一道过肩，胸前两道往下摆收的 V 形缝，后片两道，门襟、下摆一圈边，全压双明线。"""
    one = np.ones_like(s * r)
    m = np.minimum(s, W - s)
    t = r / H
    yoke = r - (.150 + .012 * np.cos(m / W * 4 * np.pi))
    two = lambda d, a, on: seam(d) * on + stitch(d - .004, a, on=on) + stitch(d - .010, a, on=on)
    z = two(yoke, s, one)
    low = H - r
    body = (yoke > 0) * (low > .042)
    for a, b in ((.052, .040), (.138, .092)):
        z = z + two(m - (a + (b - a) * np.clip(yoke / (H - .19), 0, 1)), r, body * one)
    bk = np.abs(s - W * .5)
    z = z + two(bk - (.110 - .050 * np.clip(yoke / (H - .19), 0, 1)), r, body * one)
    z = z + two(np.abs(s - W * .29), r, body * one) * (m > 0)
    z = z + .0014 * step(.030 - m, .001) + stitch(m - .027, r, on=one) + stitch(m - .005, r, on=one)
    z = z + .0024 * step(.040 - low, .0012) + stitch(low - .036, s, on=one) + stitch(low - .005, s, on=one)
    return z


def jean_relief(s, r, W, H):
    """直筒裤：外侧缝、内侧缝双明线，裤脚一趟。"""
    one = np.ones_like(s * r)
    side = np.minimum(np.abs(s - W * .25), np.abs(s - W * .75))
    return seam(side) + stitch(side - .004, r, on=one)


def shirt_collar(K, k, fall=.030, tip=.064):
    """毛衣里翻出来的衬衫领：领子、领尖中间那截门襟、第一粒扣子。"""
    out = []
    c = Cloth(K, True)
    N, nu = 81, K.shape[1]
    a = np.linspace(.016, .984, N)  # 从左领尖绕过后脖子到右领尖，正中留一道缝
    f = np.abs(a - .5) * 2  # 后头 0，领尖 1
    near = np.clip((f - .62) / .36, 0, 1)
    high = (.026 - .010 * near ** 1.5) * k  # 领座后头高、前头低
    long = fall * k + (tip - fall) * k * near ** 2.2  # 翻下来多长，到领尖拉长
    away = np.sign(a - .5) * near ** 2 * .030  # 领尖往两边撇
    u = (a + .5) % 1 * nu
    e, _ = c.at(u, np.full(N, 1.0))
    out_ = unit((e - e.mean(0)) * [1, 0, 1])
    up = np.array([0, 1.0, 0]) - out_ * .22  # 领座贴着脖子往里收一点
    rows = [e - out_ * .004 + up * (high * t)[:, None] for t in np.linspace(-.25, 1, 6)]
    rows += [e + out_ * w + up * (high * t + .0022)[:, None] for w, t in ((-.0015, 1.02), (.0022, 1.0))]
    rows += [e + out_ * (.0050 + .0022 * (1 - t)) + up * (high * t)[:, None] for t in (.8, .55, .3)]
    for t in np.linspace(.06, 1, 11):  # 过了毛衣领口，贴着毛衣面往下铺
        d = np.maximum(long - high, .004) * t
        _, v = c.uv(np.zeros(N), d)
        q, n = c.at((u - away * t * nu) % nu, np.maximum(v, 1.0))
        rows.append(q + n * (.0072 - .0022 * t))
    q = np.array(rows)
    q = gaussian_filter1d(q, .8, axis=0, mode="nearest")
    q[:, 6:-6] = gaussian_filter1d(q, 2.0, axis=1, mode="nearest")[:, 6:-6]
    out.append(piece("shirtcollar", q, False, "inner", (1, 2), relief=lambda s_, r_, W_, H_: stitch(np.minimum(np.minimum(s_, W_ - s_), H_ - r_) - .0045, s_ + r_) * (r_ > .45 * H_)))
    kc = Cloth(K, True)  # 衬衫领底下的门襟和第一粒扣子，两片领尖中间不是空的
    uu = np.linspace(-1, 1, 9)
    top, tn = kc.at(.5 * K.shape[1] + uu * 5.0, np.full(9, 1.0))
    low, ln = kc.at(.5 * K.shape[1] + uu * 5.0, np.full(9, .046 * len(K)))
    t = np.linspace(0, 1, 13)[:, None, None]
    q = (top + [0, .017 * k, -.004 * k])[None] * (1 - t) + low[None] * t + ln[None] * .0035
    out.append(piece("vee_stand", q, False, "inner", (2, 2), flip=False, relief=lambda s_, r_, W_, H_: stitch(np.minimum(s_, W_ - s_) - .003, r_)))
    out.append(piece("zip_collar", stud(Cloth(q, False), .5 * np.linalg.norm(np.diff(q[6], axis=0), axis=-1).sum(), .024 * k, .0050 * k, .0028), True, "paper", (1, 1), flat=True))
    return out


def boy_new(body):
    """小满二十来岁（新）：水洗牛仔夹克敞着，短、收腰；青毛衣里翻出白衬衫领，灯芯绒直筒裤卷一道边，回力高帮鞋，脖子上挂着耳机。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.76
        c = Cloth(C, False)
        H = c.down[-1]
        out = []
        out += shirt_collar(K, k)
        for i, y in enumerate((.20, .36, .52, .68, .84, .965)):  # 门襟：左边一排工字扣
            out.append(piece("zip_btn%d" % i, stud(c, -.016 * k, y * H, .0085 * k, .0045, "rivet"), True, "metal", (1, 1), flat=True))
        for j, sd in enumerate((.095, -.095)):
            out.append(piece("placket_pocket%d" % j, patch(c, sd * k, .172 * k, .102 * k, .112 * k, .0042, tilt=.05 * np.sign(sd), point=.012 * k, round_=.02), False, "top", (1, 1), relief=flap_relief, flip=False))
            out.append(piece("placket_flap%d" % j, patch(c, sd * k, .166 * k, .110 * k, .040 * k, .0085, tilt=.05 * np.sign(sd), point=.014 * k, round_=.05), False, "trim", (1, 1), relief=flap_relief, flip=False))
            out.append(piece("zip_flap%d" % j, stud(c, sd * k, .205 * k, .0075 * k, .0125, "rivet"), True, "metal", (1, 1), flat=True))
        out.append(piece("placket_tab", patch(c, .046 * k, .205 * k, .008 * k, .015 * k, .0075, round_=0), False, "stripe", (3, 4), flip=False))  # 袋边一枚红布标
        for n, S in (("l", SL), ("r", SR)):
            q = Cloth(S, True)
            out.append(piece("sleevecuff_" + n, gaussian_filter1d(cuff(S, .90, 1.0, .0035), .8, axis=0), True, "trim", (3, 6), relief=lambda s_, r_, W_, H_: stitch(r_ - .005, s_, on=np.ones_like(s_ * r_)) + stitch(H_ - r_ - .005, s_, on=np.ones_like(s_ * r_))))
            out.append(piece("sleevebtn_" + n, stud(q, (.68 if n == "l" else .32) * np.linalg.norm(np.diff(S[-8], axis=0), axis=-1).sum(), -.022 * k, .0080 * k, .0080, "rivet"), True, "metal", (1, 1), flat=True))
        for n, L in zip("lr", s.legs):  # 裤脚翻上来一道，里子浅
            q = gaussian_filter1d(cuff(gaussian_filter(L, (3, 6, 0), mode=("nearest", "wrap", "nearest")), .910, 1.0, .0055), 1.0, axis=0)
            out.append(piece("legcuff_" + n, q, True, "extra", (3, 5), hang=lambda x: s.J["kn_l"][1] - x[:, 1], relief=lambda s_, r_, W_, H_: stitch(H_ - r_ - .006, s_, on=np.ones_like(s_ * r_))))
        return out + phones(s, C, K)
    return _suit(body, False,
                 dict(stuff="wool", rise=.10, hem=-.010, floor=.050, cut=.93, sink=.0, wide=1.0, relief=jean_relief, cuffed=.935, shoes="hitop", gravity=1.5, ease=lerp([0, .15, .3, .55, .8, 1], [.002, .004, .005, .007, .007, .007]),
                      slack=lerp([0, .15, .5, .6, 1], [1, 1.0, 1.02, 1.01, 1.02])),
                 dict(hem=.092, dip=.050, ease=lerp([0, .3, .6, .95, 1], [.006, .008, .010, .014, .011])),
                 dict(stuff="wool", hem=.030, open=9.0, cap=.24, lip=True, relief=trucker_relief, limp=lerp([0, .15, .42, .56, .75, 1], [1, 1.01, 1.06, 1.05, 1.03, 1.02]), arm=lambda s, r, W, H: seam(s - W * .02) + stitch(s - W * .02 - .004, r, on=np.ones_like(s * r)) + seam(s - W * .45) + stitch(s - W * .45 - .004, r, on=np.ones_like(s * r)),
                      ease=lerp([0, .12, .3, .5, .75, .92, 1], [.005, .006, .014, .018, .018, .012, .008]), sleeve=lerp([0, .09, .18, .5, .9, 1], [.0005, .002, .0065, .0095, .0095, .007])),
                 dict(low=.14, neck=50, lapel=False), dict(wide=.03, stand=.026, fall=.044, tip=.070, gorge=.97, notch=.004, soft=True), ("accent",), more,
                 dict(knit=[("inner", 0, .030, .472, .528)], neckband=[("inner", 0, 1, .472, .528)]))


def phones(s, C, K):
    """挂在脖子上的耳机：后颈一道头带，两边两只耳罩垂在锁骨前头，底下拖一根线进怀里。"""
    J, k = s.J, s.H / 1.76
    c = J["neck"] * .80 + J["head"] * .20
    hull = D.Hull([shell(C, False)])
    a = np.radians(np.linspace(-128, 128, 46))
    ring = c + np.stack([np.sin(a) * .088 * k, .016 * k - .052 * k * (1 - np.cos(a)) / 1.6, -np.cos(a) * .088 * k + .012 * k], 1)

    def clear_(p, gap):
        q, n = hull.near(p)
        h = ((p - q) * n).sum(1)
        return p + n * np.clip(gap - h, 0, .05)[:, None]
    ring = clear_(ring, .010)
    for d in range(3):
        ring[:, d] = gaussian_filter1d(ring[:, d], 2.0, mode="nearest")
    t = unit(np.gradient(ring, axis=0))
    o = unit((ring - c) * [1, .2, 1])
    b = unit(np.cross(t, o))
    q = np.linspace(-np.pi, np.pi, 10, endpoint=False)[:, None, None]
    band = ring + o * (np.cos(q) * .0032 * k) + b * (np.sin(q) * .0095 * k)
    out = [piece("belt_band", np.transpose(band, (1, 0, 2)), True, "ink", (1, 1), flat=True)]
    soft = ring[8:-8] - o[8:-8] * .0040 * k  # 头带里侧一条软垫
    out.append(piece("belt_soft", np.transpose(soft + o[8:-8] * (np.cos(q) * .0042 * k) + b[8:-8] * (np.sin(q) * .0082 * k), (1, 0, 2)), True, "leather", (1, 1), flat=True, relief=lambda s_, r_, W_, H_: .0009 * bump((r_ / .011) % 1 - .5, .5)))
    for i, e in enumerate((0, -1)):
        p = ring[e]
        n = unit(o[e] * [1, .3, .6] + np.array([0, .1, .5]))
        x = unit(np.cross(n, [0, 1.0, 0]))
        y = np.cross(n, x)
        ang = np.linspace(-np.pi, np.pi, 40, endpoint=False)
        turned = lambda pr: np.stack([p + (x * np.cos(ang)[:, None] + y * np.sin(ang)[:, None] * 1.12) * .032 * k * r + n * z * k for r, z in pr])
        # 外壳是磨砂的硬壳，沿边一道缝；贴耳朵那面是一圈皮垫子，带车线和碎褶；中间一圈红、一块拉丝的圆片
        out.append(piece("belt_cup%d" % i, turned(((.10, .0165), (.48, .0165), (.64, .0158), (.80, .0140), (.90, .0110), (.955, .0078), (.965, .0066), (.945, .0062), (.965, .0056), (.985, .0040), (.98, .0006), (.90, -.0010))), True, "ink", (1, 1), flat=True, relief=lambda s_, r_, W_, H_: 0 * s_ * r_))
        out.append(piece("belt_pad%d" % i, turned([(.86 + .20 * np.sin(t) ** .7, -.0002 - .0190 * (1 - np.cos(t)) / 2) for t in np.linspace(.02, np.pi - .02, 11)] + [(.60, -.0170)]), True, "leather", (1, 1), flat=True,
                         relief=lambda s_, r_, W_, H_: stitch(r_ - .16 * H_, s_, on=np.ones_like(s_ * r_)) + .0007 * np.sin(s_ / .0052 * 2 * np.pi + 2 * np.sin(s_ / .017)) * bump(r_ / H_ - .55, .35)))
        out.append(piece("belt_disc%d" % i, turned([(.004 + .47 * v, .0165 + .0045 * np.sqrt(1 - v ** 4)) for v in np.linspace(0, 1, 9)]), True, "paper", (1, 1), flat=True, relief=lambda s_, r_, W_, H_: .0010 * bump((r_ / .0030) % 1 - .5, .32) * (r_ > .003)))
        out.append(piece("belt_ring%d" % i, turned(((.50, .0150), (.51, .0176), (.55, .0184), (.60, .0176), (.62, .0140))), True, "stripe", (1, 1), flat=True))
        if i == 0:  # 一根线从左边耳罩底下拖出来，贴着毛衣钻进夹克里
            knit, coat = D.Hull([shell(K, True)]), D.Hull([shell(C, False)])
            a0, sg = p - np.array([0, .034 * k, 0]) + n * .004, np.sign(p[0])
            w = np.array([a0, a0 + [-.022 * sg, -.030 * k, .012], [.022 * sg, a0[1] - .11 * k, a0[2]], [.022 * sg, a0[1] - .20 * k, a0[2]], [.060 * sg, a0[1] - .27 * k, a0[2] - .01]])
            w = PchipInterpolator([0, .15, .45, .75, 1], w)(np.linspace(0, 1, 60))
            q_, m_ = knit.near(w)
            h = ((w - q_) * m_).sum(1)
            w = w + m_ * ((.0045 - h) * np.clip(np.linspace(-.2, 3, 60), 0, 1))[:, None]
            q_, m_ = coat.near(w)  # 耳罩底下那一截搭在夹克外头，过了门襟才进怀里
            w = w + m_ * (np.clip(.0040 - ((w - q_) * m_).sum(1), 0, .02) * np.clip((.34 - np.linspace(0, 1, 60)) / .08, 0, 1))[:, None]
            w = gaussian_filter1d(w, 2, axis=0, mode="nearest")
            g = unit(np.gradient(w, axis=0))
            e1 = unit(np.cross(g, [0, 0, 1.0])); e2 = np.cross(g, e1)
            r = np.linspace(-np.pi, np.pi, 6, endpoint=False)[None, :, None]
            out.append(piece("belt_wire", w[:, None] + (e1[:, None] * np.cos(r) + e2[:, None] * np.sin(r)) * .0017, True, "ink", (2, 1), flat=True))
    return out


def glasses(b, slot="ink", wide=.0265, tall=.0195, square=3.2, wire=.0013, drop=.0035):
    """一副眼镜：两只圆角方框、一道鼻梁、两条腿架到耳朵上。b["eye"] 是左眼眼白的（中心、半宽半高），量的是脸本身，框离脸留一条缝。"""
    c, v = np.array(b["eye"], float), np.asarray(b["head"], float)
    k = b["eye_w"] / .021
    out = []

    def tube(name, path, r, closed):
        t = unit(np.gradient(path, axis=0) if not closed else np.roll(path, -1, 0) - np.roll(path, 1, 0))
        u = unit(np.cross(t, [0.02, 1, .03])) if abs(t[:, 1]).max() < .8 else unit(np.cross(t, [0, .05, 1.0]))
        w = np.cross(t, u)
        a = np.linspace(-np.pi, np.pi, 8, endpoint=False)[:, None, None]
        X = path + (u * np.cos(a) + w * np.sin(a)) * r
        out.append(piece("hairpin_" + name, np.transpose(X, (1, 0, 2)) if not closed else np.transpose(np.concatenate([X, X[:, :1]], 1), (1, 0, 2)), True, slot, (2, 1), flat=True))

    def face_z(x, y):
        near = v[(np.hypot(v[:, 0] - x, v[:, 1] - y) < .006) & (v[:, 2] > c[2] - .05)]
        return near[:, 2].max() if len(near) else c[2]
    a = np.linspace(0, 2 * np.pi, 48, endpoint=False)
    co, si = np.cos(a), np.sin(a)
    rx, ry = wide * k, tall * k
    x = c[0] + .001 + rx * np.sign(co) * np.abs(co) ** (2 / square)
    y = c[1] - drop * k + ry * np.sign(si) * np.abs(si) ** (2 / square) * np.where(si > 0, .92, 1.0)
    fz = np.array([face_z(p, q) for p, q in zip(x, y)])
    lean = np.polyfit(x, fz, 1)                       # 镜片顺着脸往两边退一点
    z = lean[0] * .75 * (x - c[0])
    z += (fz - z).max() + .0035
    rim = np.stack([x, y, z], 1)
    for sg, n in ((1, "l"), (-1, "r")):
        tube("rim_" + n, (rim if sg > 0 else rim[::-1]) * [sg, 1, 1], wire * k, True)
    i = np.argmin(rim[:, 0] + np.abs(rim[:, 1] - c[1] - .001) * 2)
    p = rim[i]
    t = np.linspace(-1, 1, 13)
    tube("bridge", np.stack([p[0] * t, p[1] + .0035 * k * (1 - t ** 2), np.maximum(p[2] + .004 * k * (1 - t ** 2), face_z(0, p[1]) * (np.abs(t) < .5) + .002)], 1), wire * .95 * k, False)
    o = rim[np.argmax(rim[:, 0] + (rim[:, 1] - c[1]) * .4)]
    ear = np.array([0, c[1] + .002, b["J"]["head"][2] - .004])
    u = np.linspace(0, 1, 16)
    zz = o[2] + (ear[2] - o[2]) * u
    side = np.array([max([0] + list(v[(np.abs(v[:, 2] - q) < .006) & (np.abs(v[:, 1] - o[1]) < .006)][:, 0])) for q in zz])
    xx = np.maximum.accumulate(np.maximum(side + .0022, o[0]))
    path = np.stack([gaussian_filter1d(xx, 1.0, mode="nearest"), o[1] + (ear[1] - o[1]) * u, zz], 1)
    for sg, n in ((1, "l"), (-1, "r")):
        tube("leg_" + n, path * [sg, 1, 1], wire * .95 * k, False)
    return out


def flat_cap(b, slot="trim", rise=1.0, big=1.0):
    """前进帽：扁扁的帽身前头压着一块短檐，八片布在顶上收到一颗扣子。照头的大小裁；头发蓬的人给 big，不然鬓角从帽身里钻出来。"""
    v, eye = np.asarray(b["head"], float), np.asarray(b["eye"], float)
    q = v[v[:, 1] > eye[1] + .012]                    # 眉毛往上的那半个脑袋：多宽、多深、多高，帽子照着它裁
    half, deep = np.abs(q[:, 0]).max(), np.ptp(q[:, 2]) / 2
    c = np.array([0, eye[1] + .012, (q[:, 2].max() + q[:, 2].min()) / 2])
    R = np.array([half, (v[:, 1].max() - c[1]), deep]) * 1.03 * big
    n, m = 72, 17
    az = np.linspace(-np.pi, np.pi, n + 1)
    co, si = np.cos(az), np.sin(az)                   # 0 朝前
    tilt = lambda x, z: .16 * z - .02                 # 前低后高的反过来：帽口前头高、后头压到后脑
    X = []
    prof = PchipInterpolator([0, .10, .30, .55, .80, 1], np.stack([[1.02, 1.06, 1.20, 1.10, .66, .0], [.36, .46, .72, .98, 1.12, 1.16]], 1))   # 顺滑的：折线连出来帽身上有一道硬棱
    for i, u in enumerate(np.linspace(0, 1, m)):      # 0 帽口 → 1 顶心
        # 帽身先往外鼓出去，再扁扁地收到顶；前头被檐压住，往前拱
        k, y = prof(u)
        y = y * rise
        lobes = 1 + .012 * np.cos(az * 8) * np.sin(np.pi * u)
        x, z = si * k * lobes, co * k * lobes
        z = z + .06 * np.sin(np.pi * min(u * 1.6, 1)) * np.maximum(co, 0)
        y = y + tilt(x, z) * (1 - u) + (-.16 * np.maximum(-co, 0) ** 1.5 * (1 - u)) - .10 * np.maximum(co, 0) ** 2 * np.sin(np.pi * u) ** 1.0
        X.append(np.stack([x, y, z], 1))
    X = np.array(X)
    out = [piece("hairpin_cap", c + X[::-1] * R, True, slot, (1, 2), relief=cap_relief)]
    # 檐：贴着额头的一弯，往前往下探
    a = np.linspace(-1.02, 1.02, 41)
    rim = np.stack([np.interp(a, az, X[1][:, d]) for d in range(3)], 1)
    V = []
    for t in np.linspace(0, 1, 9):
        w = np.sqrt(np.maximum(1 - (a / 1.02) ** 2, 0)) ** .8
        V.append(rim * [1, 1, 1] + np.stack([.03 * a * t, -.115 * t ** 1.4 * w, .50 * t * w], 1) + [0, -.02, .0])
    V = np.array(V)
    low = V - [0, .028, 0]
    edge = np.concatenate([V, low[::-1]])             # 上下两面连着，厚一点
    out.append(piece("hairpin_peak", c + edge * R, False, slot, (2, 1), relief=edge_relief))
    t = np.linspace(-np.pi, np.pi, 13)
    top = X[-1].mean(0)
    B = np.array([top + np.stack([np.sin(t) * r, 0 * t + h, np.cos(t) * r], 1) for r, h in ((.0, .035), (.05, .030), (.065, .008), (.06, -.02))])
    out.append(piece("hairpin_knob", c + B * R, True, slot, (1, 1), flat=True))
    return out


def cap_relief(s, r, W, H):
    """帽片的接缝和帽口一圈的走线。"""
    d = np.abs(((s / W * 8 + .5) % 1) - .5) * W / 8
    return seam(d) * .8 + stitch(np.abs(H - r - .012), s) * .5


def cloth_shoe(s, r, W, H):
    """布鞋：鞋口一圈滚边，两边一块松紧。"""
    m, t = np.abs(s - W * .5), r / H
    return .0014 * step(t - .50 + m / W * .5, .01) + .0010 * bump((s / .003) % 1 - .5, .5) * (np.abs(t - .40) < .05) * (m > .02) * (m < .05)


TROUSERS = dict(stuff="wool", rise=.10, hem=-.040, floor=.045, cut=.985, sink=.018, wide=1.01, gravity=1.6, ease=lerp([0, .15, .3, .55, .8, 1], [.005, .012, .020, .032, .036, .038]), slack=lerp([0, .15, 1], [1, 1.0, 1.015]))


def boy_middle(body):
    """中年小满：旧皮夹克敞着，青毛衣里翻出衬衫领，直筒裤，皮鞋。"""
    def more(s, C, K, SL, SR):
        out = shirt_collar(K, s.H / 1.74, .034, .070)
        for i, u in enumerate((0, 1)):  # 拉链
            out.append(piece("zip_%d" % i, ribbon(C, False, [(.004 if u == 0 else .996, .10), (.004 if u == 0 else .996, .99)], .010, .002), False, "metal", (4, 2), flip=False, relief=lambda s, r, W, H: .0014 * bump((r / .0042) % 1 - .5, .4)))
        return out
    return _suit(body, False, dict(TROUSERS, shoes="derby", relief=jean_relief, ease=lerp([0, .15, .3, .55, .8, 1], [.004, .009, .013, .019, .022, .023])), dict(hem=.072, dip=.046, ease=lerp([0, .3, .6, .95, 1], [.007, .010, .016, .024, .018])),
                 dict(stuff="wool", hem=.012, open=10.0, lip=True, cap=.24, relief=jacket_relief, arm=lambda s, r, W, H: seam(s - W * .02) + .0020 * step(.045 - (H - r), .003) + .0012 * (H - r < .043) * bump((s / .0085) % 1 - .5, .5),
                      ease=lerp([0, .12, .3, .5, .85, 1], [.006, .008, .024, .036, .040, .020]), sleeve=lerp([0, .09, .18, .5, .85, 1], [.002, .004, .012, .017, .017, .008])),
                 dict(low=.12, neck=46, lapel=False), dict(wide=.03, stand=.026, fall=.044, tip=.066, gorge=.97, notch=.004, soft=True), ("accent",), more,
                 dict(knit=[("inner", 0, .030, .472, .528)], neckband=[("inner", 0, 1, .472, .528)]))  # 领子中间露出来的是衬衫，不是毛衣


def boy_old(body, wrap=True, also=None, paint=None):
    """老年小满：四个兜的中山装扣得整齐，青围巾，深裤，布鞋。wrap=False 不围围巾，就是一身工装。"""
    def more(s, C, K, SL, SR):
        return (scarf(s, C) if wrap else []) + (also(s, C, K, SL, SR) if also else [])
    return _suit(body, False, dict(TROUSERS, shoes="cloth", ease=lerp([0, .15, .3, .55, .8, 1], [.006, .016, .030, .048, .054, .056])), dict(hem=-.020, dip=.045, ease=lerp([0, 1], [.004, .008])),
                 dict(stuff="wool", hem=-.115, open=.3, lip=True, cap=.24, relief=tunic_relief, ease=lerp([0, .12, .3, .5, .75, 1], [.006, .009, .026, .040, .052, .068]), sleeve=lerp([0, .09, .18, .5, .9, 1], [.002, .004, .012, .016, .017, .019])),
                 dict(low=.03, neck=9, lapel=False), dict(wide=.02, stand=.026, fall=.040, tip=.052, gorge=.97, notch=.003, soft=True), ("inner",), more, paint)


def scarf(s, C, up=0.0):
    """围巾：绕脖子一圈半，前头搭下来一截。up 离衣服再高多少：深色大衣从浅围巾里冒出来一个点都看得见。"""
    J, k = s.J, s.H / 1.7
    nk = J["neck"] * .72 + J["head"] * .28 + np.array([0, -.012, .006])
    n, m = 150, 26
    a = np.linspace(0, 2 * np.pi, n, endpoint=False)
    r = np.stack([np.sin(a) * .078 * k, -.030 * np.cos(a) * k, np.cos(a) * .088 * k + .004], 1)  # 前头低后头高
    out = unit(r * [1, 0, 1])
    b = np.linspace(0, 2 * np.pi, m, endpoint=False)
    w = (.021 * k + up * .4) * (1 + .16 * np.sin(a * 3 + .6) + .10 * np.sin(a * 7))
    X = np.zeros((m, n, 3))
    for i, t in enumerate(b):
        fold = 1 + .20 * np.sin(3 * t + a * 1.5) + .10 * np.sin(5 * t - a * 2)
        X[i] = nk + r + out * (np.cos(t) * w * .95 * fold)[:, None] + np.array([0, 1.0, 0]) * (np.sin(t) * w * 1.75 * fold)[:, None]
    X = np.concatenate([X, X[:1]])
    # 搭下来那截：从左前绕出来，顺着胸口垂下去
    c = nk + np.array([.034 * k, -.034 * k, .098 * k])
    hull = D.Hull([shell(C, False)])
    N, M = 70, 22
    Y = np.zeros((N, M, 3))
    for i, t in enumerate(np.linspace(0, 1, N)):
        u = np.linspace(-.5, .5, M)
        half = .078 * k * (.55 + .45 * min(1, t * 4))
        y = np.stack([c[0] + .012 * t * k + u * half, np.full(M, c[1] - .30 * k * t), np.full(M, c[2] + .02)], 1)
        p, nn = hull.near(y)
        y = y - nn * (((y - p) * nn).sum(1) - .012 - up - .007 * np.sin(u * 13 + 1.1) * (1 - .3 * t) - .012 * max(0, 1 - t * 6))[:, None]
        Y[i] = y
    for q in range(3):
        Y[..., q] = gaussian_filter(Y[..., q], (2.5, 1.0), mode="nearest")
    fringe = lambda s, r, W, H: -.0025 * bump((s / .0075) % 1 - .5, .32) * step(.030 - (H - r), .002) + .0010 * bump((s / .0060) % 1 - .5, .5)
    return [piece("scarf", X, True, "accent", (2, 5), relief=lambda s, r, W, H: .0010 * bump((s / .0060) % 1 - .5, .5)), piece("scarftail", Y, False, "accent", (4, 2), flip=False, relief=fringe)]


def girl_middle(body):
    """中年阿蘅：驼色收腰大衣到大腿，深棕皮腰带，梅红高领，深色窄腿长裤，皮鞋。
    大衣是 A 字的：腰里勒紧，下摆张开，涂黑了和别人直上直下的外套分得开；下摆有富余，迈步时裤腿也不会戳出来。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.64
        B = girdle(C, .503, .545, .0055)
        out = [piece("belt", B, True, "leather", (1, 4), relief=lambda s, r, W, H: stitch(np.minimum(r, H - r) - .004, s))]
        c = Cloth(B, True)
        m = B.shape[1] - 5
        p, n = B[4, m], unit(c.N[4, m])
        x = unit(np.cross([0, 1.0, 0], n))
        y = np.cross(n, x)
        a = np.linspace(-np.pi, np.pi, 41)[:-1]
        q = lambda w, h: np.sign(np.cos(a))[:, None] * (np.abs(np.cos(a)) ** .35)[:, None] * x * w + np.sign(np.sin(a))[:, None] * (np.abs(np.sin(a)) ** .35)[:, None] * y * h
        line = p + n * .0065 + q(.021 * k, .023 * k)
        out.append(piece("belt_buckle_a", piping(np.vstack([line, line[:2]]), .0030 * k), True, "metal", (1, 2)))  # 方扣
        out.append(piece("belt_tongue_a", piping(p + n * .0095 + x * np.linspace(-.020, .021, 12)[:, None] * k, .0020 * k), True, "metal", (1, 2)))
        # 腰带头从扣里穿过去，搭在她左边
        t = np.linspace(0, 1, 30)
        u = m + 3 + t * .115 * k / np.linalg.norm(np.diff(B[4], axis=0), axis=-1).mean()
        tail = np.stack([c.at(u % B.shape[1], np.full(30, v))[0] + c.at(u % B.shape[1], np.full(30, v))[1] * (.0035 + .003 * np.sin(np.pi * t))[:, None] for v in np.linspace(1.2, 5.8, 7)], 1)
        out.append(piece("belttail", tail, False, "leather", (2, 1), flip=False, relief=edge_relief))
        for n_, S in (("l", SL), ("r", SR)):  # 袖口一道襻
            out.append(piece("sleevecuff_" + n_, gaussian_filter1d(cuff(S, .84, .90, .0045), .8, axis=0), True, "trim", (2, 5), relief=lambda s_, r_, W_, H_: stitch(np.minimum(r_, H_ - r_) - .004, s_)))
        return out + hairstick(s, "side")
    return _suit(body, True, dict(TROUSERS, shoes="pump", stuff="crepe", rise=.115, gravity=2.0, ease=lerp([0, .15, .3, .55, .8, 1], [.003, .006, .010, .013, .015, .016])),
                 dict(hem=.09, dip=.020, roll=.076, ease=lerp([0, .3, .6, .95, 1], [.006, .007, .009, .013, .010])),
                 dict(stuff="crepe", hem=-.262, open=6.0, lip=True, cap=.24, tie=.525, pocket=(.125, .70), buttons=(.28, .39), ease=lerp([0, .11, .24, .38, .48, .55, .65, .82, 1], [.006, .008, .015, .017, .011, .004, .040, .082, .118]), sleeve=lerp([0, .09, .18, .5, .9, 1], [.001, .003, .009, .012, .012, .014])),
                 dict(low=.45, neck=60), dict(wide=.082, stand=.026, fall=.044, tip=.060), ("accent",), more)


def girl_old(body, arms="top", stick=True, thin=False, also=None, paint=None):
    """老年阿蘅：梅红斜襟棉袄，墨边盘扣，深裤，布鞋。右衽：大襟盖到她右手边，从领口斜到腋下，再顺着侧缝下去。
    thin：夏天穿的单布衫，短袖，不絮棉花。"""
    def more(s, C, K, SL, SR):
        k = 26  # 大襟是整片盖过去的，正中没有开口：两边抹成一片，绗的线才接得上
        q = np.concatenate([C[:, -k:], C[:, :k]], 1)
        soft = gaussian_filter1d(q, 6.0, axis=1, mode="nearest")
        w = np.clip(1 - np.abs(np.arange(2 * k) - k + .5) / (k - 2), 0, 1)[None, :, None]
        q = q + (soft - q) * np.minimum(1, w * 1.8)
        q[:, k - 1] = q[:, k] = (q[:, k - 1] + q[:, k]) / 2
        C[:, -k:], C[:, :k] = q[:, :k], q[:, k:]
        c = Cloth(C, False)
        seg = lambda v: float(np.linalg.norm(np.diff(C[int(v * (len(C) - 1))], axis=0), axis=-1).sum())
        out = [piece("collar", upright(C, .046, .34), False, "trim", (2, 4), relief=edge_relief)]
        way = [(.998, .015), (.955, .10), (.86, .22), (.775, .33), (.755, .40), (.752, .985)]
        out.append(piece("placket", ribbon(C, False, way, .017, .004, n=140), False, "trim", (3, 1), flip=False, relief=lambda s, r, W, H: stitch(np.minimum(s, W - s) - .003, r)))
        out.append(piece("hemband", ribbon(C, False, [(0, .984), (1, .984)], .024, .0075, n=160), False, "trim", (4, 1), flip=False))
        out.append(piece("hemband_mid", ribbon(np.concatenate([C[:, -40:-1], C[:, 1:40]], 1), False, [(0, .984), (1, .984)], .0255, .0080, n=40), False, "trim", (2, 1), flip=False))  # 正中接头盖住
        for i, q in enumerate(((.950, .108), (.842, .238), (.753, .43), (.752, .60), (.752, .77))):  # 盘扣：两道盘出来的襻，中间一粒结
            run = seg(q[1])
            t = np.linspace(0, 1, 40)
            for j, d in enumerate((-1, 1)):  # 一根细绳先直着出去，再绕回来盘成一个长圆的圈
                x, y = d * (.004 + .040 * np.sin(np.pi * t) ** .8), .0085 * np.sin(2 * np.pi * t) * np.sin(np.pi * t) ** .5
                w, n = c.at((q[0] + x / run) * (C.shape[1] - 1), q[1] * (len(C) - 1) + y / c.down[-1] * (len(C) - 1))
                out.append(piece("frog_%d_%d" % (i, j), piping(w + n * .0085, .0026), True, "trim", (2, 1)))
            w, n = c.at(np.array([q[0] * (C.shape[1] - 1)]), np.array([q[1] * (len(C) - 1.0)]))
            a, b = np.linspace(-np.pi, np.pi, 14, endpoint=False), np.linspace(.05, np.pi - .05, 8)[:, None]
            e = np.stack([np.sin(b) * np.cos(a), np.sin(b) * np.sin(a), np.cos(b) + 0 * a], -1)
            out.append(piece("frog_%d_k" % i, w[0] + n[0] * .010 + e * .0062, True, "trim", (1, 1)))  # 中间的疙瘩
        for n, S in (("l", SL), ("r", SR)):
            out.append(piece("sleevecuff_" + n, gaussian_filter1d(cuff(S, .90 if thin else .93, 1.0, .004), .8, axis=0), True, "trim", (3, 8)))
        return out + (hairstick(s, "top") if stick else []) + (also(s, C, K, SL, SR) if also else [])
    puff = dict(stuff="wool", hem=-.045, open=.3, lip=True, cap=.26 if arms == "top" else .12, relief=quilt_relief, arm=quilt_relief, ease=lerp([0, .12, .3, .5, .75, 1], [.007, .012, .028, .038, .046, .058]), sleeve=lerp([0, .09, .18, .5, .9, 1], [.003, .006, .016, .022, .024, .028]))
    if thin:
        puff.update(stuff="crepe", hem=-.030, short=.45, cap=.62, relief=lambda s, r, W, H: seam(s - W * .27) + seam(s - W * .73), arm=lambda s, r, W, H: seam(s - W * .02),
                    ease=lerp([0, .12, .3, .5, .75, 1], [.006, .009, .020, .026, .034, .044]), sleeve=lerp([0, .09, .18, .30, .45, 1], [.001, .003, .012, .022, .030, .030]))
    return _suit(body, True, dict(TROUSERS, shoes="cloth"), dict(hem=.05, dip=.040, ease=lerp([0, 1], [.004, .008]), **(dict(show=.20) if thin else {})), puff, None, None, ("inner",), more, dict(paint or {}, **({} if arms == "top" else dict(sleeve_l=[(arms, 0, 1, 0, 1)], sleeve_r=[(arms, 0, 1, 0, 1)]))))


NECK = .004  # 底模的皮肤到颈根就没了，领口前头不能开低

# —————— 少年、童年：底模只有脖子、小臂、小腿和手，袖子要盖过胳膊肘，裤子、裙子要盖过膝盖

def stripe(X, close, u, width, a=.03, b=.97, **kw):
    """顺着袖子、裤腿外侧的一道条。"""
    return ribbon(X, close, [(u, a), (u, b)], width, n=70, m=3, **kw)


def skirt(s, rise, hem, flare, pleats=0, deep=.012, nu=216, nv=64, start=9.0):
    """裙子：腰上贴着，过了胯按 flare 往外张；pleats 道顺风褶（knife pleats），越往下越深，每道压着下一道。start 到这个高度以下才开始张。"""
    J, v = s.J, s.trunk[0]
    y0, a = J["hips"][1] + rise, np.linspace(-np.pi, np.pi, nu, endpoint=False)
    d = np.stack([np.sin(a), 0 * a, np.cos(a)], 1)
    c = np.array([0, 0, J["hips"][2] * .5])
    X, r = np.zeros((nv, nu, 3)), None
    for i, y in enumerate(np.linspace(y0, hem, nv)):
        m = v[np.abs(v[:, 1] - y) < .012]
        want = gaussian_filter1d(((m - c) @ d.T).max(0), 5, mode="wrap") + .006 + .010 * min(1, i / nv * 4)
        r = want if r is None else np.maximum(want if y > J["th_l"][1] else r, r + flare * (y0 - hem) / nv * min(1, i / nv * 3) * np.clip((start - y) / .05, 0, 1))
        t = i / (nv - 1)
        q = 0
        if pleats:
            p = (a / (2 * np.pi) * pleats) % 1
            q = deep * (.12 + .88 * t) * (np.where(p < .82, p / .82, (1 - p) / .18) - .5)
        X[i] = c * [1, 0, 1] + d * (r + q)[:, None] + np.array([0, y, 0])
    return X


def hoop(S):
    """裙腰外头绷着的一圈：从褶尖跨到褶尖，腰带压在褶子上头，不跟着一道道进去。"""
    c = S.mean(1, keepdims=True)
    d = (S - c) * [1, 0, 1]
    r = np.linalg.norm(d, axis=-1)
    q = gaussian_filter1d(maximum_filter1d(r, 25, axis=1, mode="wrap"), 5, axis=1, mode="wrap")
    return S + unit(d) * np.maximum(q - r, 0)[..., None]


def sock(s, n, top):
    """袜子：照小腿裁，top 是袜口在膝盖的几成高。"""
    J = s.J
    kn, an = J["kn_" + n], J["an_" + n]
    a = kn + (an - kn) * (1 - top) * kn[1] / (kn[1] - an[1])
    X = D.tube(s.d, [(0, a), (1, an + np.array([0, -.012, 0]))], (0, 0, 1), 73, 60, lambda v: .0042, far=.12, smooth=2, hold=.93)
    k = np.exp(-np.arange(60) / 1.2)[:, None, None]  # 袜口勒着腿，不敞着
    return X + (X.mean(1, keepdims=True) - X) * k * .10


def bow(at, x, up, size, n=26, m=28, tails=0.0):
    """蝴蝶结、领结：两个鼓起来的耳朵，靠近结的地方收出几道褶，外头那边圆；中间一粒裹着的结。
    x 往哪边张开，up 哪边是上，tails 底下两根飘带多长（几个 size，0 是没有）。返回几块布。"""
    x, up = unit(np.asarray(x, float)), np.asarray(up, float)
    up = unit(up - x * (up @ x))
    z = np.cross(x, up)
    z = z * np.sign(z @ np.array([at[0] * 3, 0, 1.0]) or 1) if abs(at[0]) > .03 else z * np.sign(z[2] or 1)
    out, a = [], np.linspace(-np.pi, np.pi, m, endpoint=False)
    for sg in (1, -1):
        t = (1 - np.cos(np.linspace(0, np.pi, n))[:, None]) / 2  # 两头密，外头那条边才圆
        end = np.clip(1 - np.clip((t - .72) / .28, 0, 1) ** 2.6, 0, 1) ** .5
        h = (.11 + .33 * np.sin(np.clip(t * 1.1, 0, 1) * np.pi / 2) ** 1.1) * np.maximum(end, .02)
        d = (.06 + .15 * np.sin(np.clip(t, 0, 1) * np.pi) ** .8) * np.maximum(end, .02)
        c = np.cos(a)
        fold = .030 * np.cos(c * np.pi * 2.5) * np.exp(-(t / .42) ** 2) * np.sqrt(np.clip(t * 8, 0, 1))  # 褶从结底下散出来，到外头就平了
        out.append(at + (x * sg * (t[..., None] * .95) + up * (h * c)[..., None] + up * .08 * (t ** 1.5)[..., None] + z * ((d + fold) * np.sin(a))[..., None]) * size)
    t = np.linspace(0, np.pi, 11)[:, None]
    out.append(at + (x * (np.cos(t) * .13 + 0 * a)[..., None] + up * (np.sin(t) ** .6 * np.cos(a) * .17)[..., None] + z * (np.sin(t) ** .6 * np.sin(a) * .17 + .03)[..., None]) * size)
    for sg in (1, -1) if tails else ():
        t = np.linspace(0, 1, 16)[:, None]
        w = .07 + .10 * t
        c, q = np.cos(a), np.sin(a)
        drop = tails * t * (1 + .16 * c * sg * np.clip((t - .8) / .2, 0, 1))  # 飘带头斜着剪
        out.append(at + (x * (sg * (.05 + .30 * t ** 1.2) + w * c)[..., None] - up * drop[..., None] + z * (.05 * np.sin(t * 4) - .04 + .016 * q)[..., None]) * size)
    return out


def vest(s, K, hem, S, wide, k):
    """套头背心：照衬衫往外让一层，下摆盖住裙腰。前头正中剪开（好裁 V 领，底下再合上），两边挖出袖窿。
    袖窿的两条边各占一列格子，边才是一条顺的弧。返回 (布, 挖掉的那块)。"""
    J = s.J
    X = smooth_wool(K, True, .7)
    N = shell(X, True)[1].reshape(X.shape)
    X = X + gaussian_filter(N, (3, 3, 0), mode=("nearest", "wrap", "nearest")) * .0075
    y = np.linspace(0, 1, len(X))
    cut = J["hips"][1] + hem
    n = int(np.argmin(np.abs(X[..., 1].mean(1) - cut)))
    X = np.concatenate([X[:n + 1], X[n:n + 1]])
    X = D.even(X, True, wide=60)
    c = S[..., :].mean(1)
    a = np.arctan2(X[..., 0], X[..., 2] - c[0, 2])
    R = np.linalg.norm(S[..., [0, 2]] - np.array([0, c[0, 2]]), axis=-1)
    R = gaussian_filter1d(np.maximum.reduce([np.roll(R, i, 1) for i in range(-5, 6)]), 4, axis=1, mode="wrap")
    v = np.interp(-X[..., 1], -S[:, 0, 1], np.arange(len(S)))
    r0 = map_coordinates(R, [v, (a + np.pi) / (2 * np.pi) * R.shape[1]], order=1, mode="grid-wrap") + .007
    r = np.hypot(X[..., 0], X[..., 2] - c[0, 2])
    on = np.clip((S[0, 0, 1] + .030 - X[..., 1]) / .035, 0, 1)
    g = 1 + (np.maximum(r0 / r, 1) - 1) * on * on * (3 - 2 * on)
    X = np.stack([X[..., 0] * g, X[..., 1], (X[..., 2] - c[0, 2]) * g + c[0, 2]], -1)
    X = gaussian_filter(X, (2.5, 2.5, 0), mode=("nearest", "wrap", "nearest"))
    nu = X.shape[1]
    X = np.concatenate([X[:, nu // 2:], X[:, :nu // 2 + 1]], 1)  # 从正前剪开
    nv, nu = X.shape[:2]
    pit = J["sh_l"][1] - .098 * k
    hole = np.zeros((nv, nu), bool)
    for sg in (1, -1):
        Q = X if sg > 0 else X[:, ::-1]
        half, u = nu // 2, np.arange(nu)
        out = np.abs(Q[:, :half, 0]) > wide
        up = (Q[:, :half, 1].mean(1) > pit) & out.any(1)
        rows = np.nonzero(up)[0]
        top, end = rows[0], rows[-1]
        mid = half // 2
        j1 = np.array([np.argmax(out[i]) if out[i].any() else mid for i in range(nv)], float)
        j2 = np.array([half - 1 - np.argmax(out[i][::-1]) if out[i].any() else mid for i in range(nv)], float)
        t = np.clip((np.arange(nv) - top) / max(end - top, 1), 0, 1)
        close = np.where(t < 1, np.sqrt(np.clip(1 - np.clip((t - .45) / .55, 0, 1) ** 2, 0, 1)), 0)  # 腋下收圆
        lead = np.clip(np.arange(nv) / max(top, 1), 0, 1)
        j1[:top], j2[:top] = mid, mid
        c1, c2 = (j1[top:end].mean() + mid) / 2, (j2[top:end].mean() + mid) / 2
        m = (j1 + j2) / 2
        e1, e2 = m - (m - j1) * close, m + (j2 - m) * close
        A1, A2 = int(c1), int(c2)
        back = np.clip((np.arange(nv) - end) / 40, 0, 1)
        e1 = np.where(np.arange(nv) > end, mid + (A1 - mid) * back, e1)
        e2 = np.where(np.arange(nv) > end, mid + (A2 - mid) * back, e2)
        e1[top:end + 40], e2[top:end + 40] = [gaussian_filter1d(q[top:end + 40], 2.0, mode="nearest") for q in (e1, e2)]
        e1[:top], e2[:top] = e1[top] + (A1 - e1[top]) * (1 - lead[:top]), e2[top] + (A2 - e2[top]) * (1 - lead[:top])
        Y = Q.copy()
        for i in range(nv):
            q = np.interp(u, [0, A1, A2, half, nu - 1], [0, e1[i], max(e2[i], e1[i] + .02), half, nu - 1])
            Y[i] = np.stack([np.interp(q, u, Q[i, :, z]) for z in range(3)], 1)
        h = np.zeros((nv, nu), bool)
        h[top:end + 1, A1:A2 + 1] = True
        X, hole = (Y, hole | h) if sg > 0 else (Y[:, ::-1], hole | h[:, ::-1])
    return X, hole


def afloat(line, hull, gap):
    """一条线浮到布面上头 gap 那么高，不然滚边一段露一段埋。"""
    p = gaussian_filter1d(np.asarray(line, float), 2.0, axis=0, mode="nearest")
    for _ in range(4):
        f, n = hull.near(p)
        p = p + n * np.maximum(gap - ((p - f) * n).sum(1), 0)[:, None]
        p = gaussian_filter1d(p, 1.2, axis=0, mode="nearest")
    return p


def piping(line, r, n=8):
    """沿着一条线滚的细圆边（嵌条）。"""
    p = gaussian_filter1d(np.asarray(line, float), 1.5, axis=0, mode="nearest")
    t = unit(np.gradient(p, axis=0))
    x = unit(np.cross(t, [0, .3, 1.0]))
    y = np.cross(t, x)
    a = np.linspace(-np.pi, np.pi, n, endpoint=False)[None, :, None]
    p = p + y * np.sign((y * unit(p - p.mean(0))).sum()) * r * .3
    return p[:, None] + (x[:, None] * np.cos(a) + y[:, None] * np.sin(a)) * r


STICK = dict(low=((-.60, .22, -1.20), (.62, .00, -1.22)),       # 横穿后颈上头的髻
             top=((-.92, 1.92, -.72), (1.00, 1.66, -.80)),        # 横穿头顶的髻，正面看两头都露着
             side=((-.74, 1.10, -1.42), (.66, .36, -1.72)))       # 斜穿后脑勺拧上去的那一卷


def hairstick(s, where="low"):
    """髻上横着插的一根红簪子，一头一粒珠。小时候的红头绳、二十来岁的红发卡，到老都在头上留一点红。发型换了，簪子跟着换地方。"""
    c, R = s.b["skull"]
    a, b = np.array(STICK[where])
    t = np.linspace(0, 1, 14)[:, None]
    u, v = np.linspace(-np.pi, np.pi, 14, endpoint=False), np.linspace(.05, np.pi - .05, 8)[:, None]
    e = np.stack([np.sin(v) * np.cos(u), np.sin(v) * np.sin(u), np.cos(v) + 0 * u], -1)
    return [piece("hairpin_0", piping(c + R * (a + (b - a) * t), .0026), True, "stripe", (1, 1), flat=True), piece("hairpin_1", c + R * b + e * .0068, True, "stripe", (1, 1), flat=True)]


def armhole(C, hole, side, width):
    """沿着袖窿那一圈做一条圆滚边。"""
    nu = hole.shape[1]
    h = hole.copy()
    h[:, nu // 2:] &= bool(side)
    h[:, :nu // 2] &= not side
    r, c = np.nonzero(h)
    a, b, l, m = r.min(), r.max(), c.min(), c.max()
    p = np.concatenate([C[a:b, l], C[b, l:m], C[a + 1:b + 1, m][::-1], C[a, l + 1:m + 1][::-1]])
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(np.vstack([p, p[:1]]), axis=0), axis=1))])
    t = np.linspace(0, d[-1], 97)[:-1]
    p = np.stack([gaussian_filter1d(np.interp(t, d, np.append(p[:, q], p[0, q])), 3.0, mode="wrap") for q in range(3)], 1)
    x = unit(np.roll(p, -1, 0) - np.roll(p, 1, 0))
    o = unit(np.cross(x, np.array([1.0, 0, 0])))
    z = np.cross(x, o)
    q = np.linspace(-np.pi, np.pi, 12, endpoint=False)[:, None, None]
    return p + (o * np.cos(q) + z * np.sin(q)) * width * .5


def tucked(X, hull, gap=.0025, near=.018):
    """领子底下的边：离领子近的那几格往里让，别的不动。"""
    f, n = hull.near(X.reshape(-1, 3))
    q = X.reshape(-1, 3)
    d = ((q - f) * n).sum(1)
    w = np.linalg.norm(q - f, axis=1) < near
    return (q - n * (np.maximum(d + gap, 0) * w)[:, None]).reshape(X.shape)


def _young(body, girl, top, sleeve, bottom, over=None, extra=None, paint=None):
    """小孩和学生：一件短袖，下头短裤或者裙子，外头可以再套一件背心。尺寸都按一米七的人写，自己缩。"""
    s = Tailor(body, girl)
    k = s.H / 1.70
    skin, arms = D.Hull([s.trunk]), D.Hull([s.arms])
    jobs = []
    for n in "lr":
        P, pin = s.sleeve(n, lambda v: sleeve["ease"](v) * k)
        m = int(sleeve.get("short", .555) * len(P))  # 小孩的要盖过胳膊肘
        jobs.append((P[:m], dict(stuff="crepe", hull=arms, pins=pin[:m], gap=.004, slack=lerp([0, .5, 1], [1, 1.02, 1.03]), wide=1.01, seed=3)))
    P, pin = s.torso(top["hem"] * k, lambda v: top["ease"](v) * k, neck=top["neck"] * k, dip=top["dip"] * k, smooth=8, cap=True)
    if bottom["kind"] == "skirt":
        pin[-5:] = np.maximum(pin[-5:], .3)  # 下摆拽住一点，不然两边顺着胯往下出溜
    jobs.append((P, dict(stuff="crepe", hull=skin, pins=pin, gap=.004, slack=lerp([0, .4, .8, 1], [1, 1.01, 1.03, 1.03]), wide=lerp([0, .5, 1], [1, 1.01, 1.02]))))
    if bottom["kind"] == "shorts":
        for n in "lr":
            P, pin = s.leg(n, lambda v: bottom["ease"](v) * k, rise=bottom["rise"] * k)
            m = int(.60 * len(P))  # 盖过膝盖
            jobs.append((P[:m], dict(stuff="crepe", hull=skin, pins=pin[:m], slack=lerp([0, .2, 1], [1, 1.0, 1.03]), wide=1.01, gravity=1.4)))
    r = sew(jobs)
    SL, SR, K = r[:3]
    K = D.even(smooth_wool(seamless(K, True), True, .4), True, wide=60)
    c, n = s.J["chest"][1], s.J["neck"][1]
    K = calm(K, s.J["hips"][1] - .02 * k if s.b.get("child") else c - .05 * k, c + .58 * (n - c), skin)
    SL, SR = [smooth_wool(D.even(q, True, wide=30), True, .6) for q in (SL, SR)]
    if sleeve.get("loose"):  # 大人穿的肥袖子，褶子会里外叠穿，抹开再从胳膊上让出来
        f = np.clip(np.linspace(-.36, .64, len(SL)) / .16, 0, 1)[:, None, None]
        SL, SR = [q + f * (D.clear(gaussian_filter(q, (7, 7, 0), mode=("nearest", "wrap", "nearest")), True, arms, .005) - q) for q in (SL, SR)]
    out, waist = [], s.J["hips"][1] + .04 * k
    if bottom["kind"] == "shorts":
        L, R = r[-2:]
        v = s.trunk[0]
        crotch = v[(np.abs(v[:, 0]) < .008) & (v[:, 1] < s.J["hips"][1])][:, 1].min() - .010
        L, R = part_legs(D.even(L, True), 1, crotch), part_legs(D.even(R, True), -1, crotch)
        for q, sg in ((L, 1), (R, -1)):
            w = np.clip((q[..., 1] - crotch + .01) / .02, 0, 1) * np.clip((.012 - q[..., 0] * sg) / .010, 0, 1)
            q[..., 0] -= sg * w * np.maximum(q[..., 0] * sg + .002, 0)
        L, R = [D.tuck(q, True, D.Hull([shell(K, True)]), .006) for q in (L, R)]
        s.legs = (L, R)
        rel = lambda s_, r_, W_, H_: seam(s_ - W_ * .75) + seam(s_ - W_ * .25) + stitch(H_ - r_ - .018, s_)
        out += [piece("leg_l", L, True, "bottom", relief=rel), piece("leg_r", R, True, "bottom", relief=rel)]
    else:
        S = skirt(s, bottom["rise"] * k, s.J["kn_l"][1] * bottom.get("long", .90), bottom["flare"], bottom["pleats"], bottom.get("deep", .012) * k)
        if bottom.get("snug"):  # 收腰的裙子：腰头再往里勒一点，往下慢慢放开，不然腰上箍着一道圈
            d = (S - S.mean(1, keepdims=True)) * [1, 0, 1]
            S = S - unit(d) * bottom["snug"] * k * np.clip(1 - np.linspace(0, 1, len(S)) / .16, 0, 1)[:, None, None] ** 1.5
        if bottom.get("taper"):  # 旗袍那种往下收的：过了胯一点一点往里收
            mid = S.mean(1, keepdims=True)
            t = (np.clip(np.linspace(-.35, 1, len(S)), 0, 1) ** 1.2)[:, None, None]
            S = S - (S - mid) * [1, 0, .7] * bottom["taper"] * t - np.array([0, 0, .105 * k]) * t  # 站着时胯往前送，下摆整个往后让，不然小腿从后头顶出来
        w = np.clip((S[0, :, 1].min() + .004 - K[..., 1:2]) / .012, 0, 1)  # 只掖裙腰底下那截；裙腰上头也压，肚子会顶出来，烘成一块黑
        K = K + w * (D.tuck(K, True, D.Hull([shell(S, True)]), .006) - K)
        s.skirt = S
        out.append(piece("skirt", S, True, bottom["slot"], (6, 3), true=bottom.get("true"), relief=lambda s_, r_, W_, H_: stitch(H_ - r_ - .016, s_), hang=lambda x: waist - x[:, 1]))
        for n in "lr":  # 裙子里头一条打底短裤，盖到膝盖上沿：底模大腿那截本来就没有皮，裙摆一掀不能是空的
            P, _ = s.leg(n, lambda v: .0022, rise=.02, hem=-.02, hold=.97)
            P = P[:, :-1] if P.shape[1] % 2 else P
            y = np.broadcast_to(P[..., 1].mean(1, keepdims=True), P.shape[:2])  # 按整圈去掉，边是齐的
            high = bottom["sock"] > .8  # 过膝袜接到裙子里头，是一条连裤袜；短袜的是短裤
            low = s.J["kn_l"][1] * (bottom["sock"] - .10 if high else bottom.get("under", .955))
            kn, top_ = s.J["kn_l"][1], .085 * k  # 只到大腿中间，越往上越往里收：蹲下、跪下时裙子就搭在大腿面上，里头这层再长就顶穿了
            t = np.clip((P[..., 1:2] - kn + .015 * k) / (top_ * .6), 0, 1)
            P = P + (P.mean(1, keepdims=True) - P) * t * [.32, 0, .32]
            top_ = max(top_, low - kn + .09 * k)
            out.append(piece("legunder_" + n, P, True, "socks" if high else bottom["slot"], (4, 6), drop=(y > kn + top_) | (y < low)))
        if not over:  # 背心盖着的不做腰头，做了会从背心后腰顶出来
            out.append(piece("waistband", cuff(hoop(S) if bottom.get("even") else S, 0, .07, bottom.get("band_off", .0065)), True, bottom.get("band", bottom["slot"]), (2, 3)))
    C = None
    if over:
        C, hole = vest(s, K, over["hem"] * k, s.skirt, abs(s.J["sh_l"][0]) - .016 * k, k)
        f = np.clip((np.linspace(0, 1, len(C)) - .55) / .35, 0, 1)[:, None]  # 下摆放平，边上那两道才不会垂到胯两边去
        C[..., 1] += (C[..., 1].mean(1, keepdims=True) - C[..., 1]) * f * f * (3 - 2 * f)
        C = front(C, over["neck"], over["low"])
        for p in out:
            if p["name"] == "skirt":  # 背心盖着的裙腰往里收一公分二，不然从后腰的条纹里顶出来
                X = p["X"]
                d = (X - X.mean(1, keepdims=True)) * [1, 0, 1]
                p["X"] = X - unit(d) * .012 * k * np.clip((X[..., 1:2] - C[-1, :, 1].mean() + .004) / .012, 0, 1)
        K = D.tuck(K, True, D.Hull([shell(C, False)]), .005)
        d = (K - K.mean(1, keepdims=True)) * [1, 0, 1]
        K = K - unit(d) * .032 * k * np.clip((C[-1, :, 1].mean() + .045 * k - K[..., 1:2]) / (.030 * k), 0, 1)  # 衬衫下摆掖在裙腰里头，跟着往里收
        out.append(piece("coat", C, False, "top", (4, 5), relief=knit_relief(.050 * k), drop=hole))
        for n, u in (("a", 0), ("b", 1)):  # 袖窿一圈滚边
            out.append(piece("armhole_" + n, armhole(C, hole, u, .012 * k), True, "accent" if over.get("trim") else "top", (2, 2)))
        for i, u in enumerate((0, 1)):  # V 领口的罗纹边
            out.append(piece("vee_%d" % i, ribbon(C, False, [(abs(u - .006), .006), (abs(u - .006), over["low"] + .01)], .014 * k, .003, n=50, m=5), False, "accent", (3, 1), flip=False))
    out.append(piece("shirt", K, True, top["slot"], (5, 4), true=True, relief=lambda s_, r_, W_, H_: stitch(H_ - r_ - .014, s_)))
    deep = sleeve.get("cap", .38 if over else .30)  # 套着背心的，袖子只缝到袖窿那么深；小孩的长袖要自己写浅些
    for n, q in (("l", seated(SL, K, True, deep)), ("r", seated(SR, K, True, deep))):
        out.append(piece("sleeve_" + n, q, True, top["slot"], (4, 5), cap=deep, relief=lambda s_, r_, W_, H_: stitch(H_ - r_ - .014, s_)))
    for n in "lr":
        q = sock(s, n, bottom["sock"])[:, :-1]
        f = shoe(s, n, up=.052 * k + .004)
        if not bottom.get("shoes"):
            kind = pump_relief if bottom["kind"] == "skirt" else sneaker_relief
            out.append(piece("shoe_" + n, f, True, "shoes", (4, 5), relief=kind))
            out.append(piece("shoesole_" + n, sole(f, .014 if kind is pump_relief else .018), True, "sole", (1, 6)))
        else:
            q = D.tuck(q, True, D.Hull([shell(f, True)]), .003)
        out.append(piece("legsock_" + n, q, True, "socks", (4, 3), relief=lambda s_, r_, W_, H_: .0008 * bump((s_ / .0050) % 1 - .5, .5) + .0012 * step(.018 - r_, .001)))
    if bottom.get("shoes"):
        out += _low_shoes(s, bottom["shoes"], k)
    if extra:
        out += extra(s, K, C, SL, SR)
    by = {p["name"]: p for p in out}
    if over and "shirtcollar" in by:  # V 领的边往上走到领子底下，压不住就从领子上戳出来
        h = D.Hull([shell(by["shirtcollar"]["X"], False)])
        for n in ("vee_0", "vee_1"):
            if n in by:
                by[n]["X"] = tucked(by[n]["X"], h)
    for p in out:
        p["zones"] = (paint or {}).get(p["name"], p.get("tint", []))
    return out


def head_at(s, az, el, off):
    """头上的一点：方位、高低、离头皮几成（和 groom 里一个算法的球面近似）。"""
    c, R = s.b["skull"]
    a, e = np.radians(az), np.radians(el)
    return c + R * (1 + off) * np.array([np.sin(a) * np.cos(e), np.sin(e), np.cos(a) * np.cos(e)])


def boy_teen(body):
    """少年小满：藏青运动服校服，拉链敞着，下摆往两边甩开，胸口、袖子、裤腿外侧一道白一道青，里头白短袖，裤脚松紧收在脚脖子上头，球鞋。
    敞着、往外甩、裤腿鼓裤脚紧：二十来岁那身短而贴，涂黑了两个人分得开。"""
    def more(s, C, K, SL, SR):
        out = []
        for i, u in enumerate((.004, .996)):
            out.append(piece("zip_%d" % i, ribbon(C, False, [(u, .035), (u, .985)], .008, .002), False, "metal", (4, 2), flip=False, relief=lambda s, r, W, H: .0014 * bump((r / .0042) % 1 - .5, .4)))
        c = Cloth(C, False)
        W_, H = float(np.linalg.norm(np.diff(C[len(C) // 3], axis=0), axis=-1).sum()), c.down[-1]
        out += school_badge(c, .098 * k, .190 * k, k)
        for j, sd in enumerate((.105, -.105)):  # 斜插兜，兜口一道拉链
            out.append(piece("placket_pocket%d" % j, patch(c, sd * k, .455 * k, .013 * k, .125 * k, .0034, tilt=.42 * np.sign(sd), round_=.06), False, "trim", (1, 1), flip=False, relief=lambda s_, r_, W_, H_: .0016 * bump(s_ - W_ * .5, .0022) + .0009 * bump((r_ / .0040) % 1 - .5, .4) * bump(s_ - W_ * .5, .0030)))
        out.append(piece("zip_pull", patch(c, .004 * k, .95 * H, .007 * k, .024 * k, .0075, round_=.3), False, "metal", (1, 1), flip=False))
        ones = lambda a, b: np.ones_like(a * b)
        for n, L in zip("lr", s.legs):  # 裤脚提上来了，露一截白袜子；袜口塞在裤脚里头
            out.append(piece("legsock_" + n, D.tuck(sock(s, n, .27)[:, :-1], True, D.Hull([shell(L, True)]), .003), True, "socks", (4, 4), relief=lambda s_, r_, W_, H_: .0010 * bump((s_ / .0055) % 1 - .5, .5) * ones(s_, r_)))
        for n, L in zip("lr", s.legs):  # 裤脚一圈松紧
            q = gaussian_filter1d(cuff(gaussian_filter(L, (3, 5, 0), mode=("nearest", "wrap", "nearest")), .945, 1.0, .0030), 1.0, axis=0)
            out.append(piece("legcuff_" + n, q, True, "trim", (3, 5), hang=lambda x: s.J["kn_l"][1] - x[:, 1], relief=lambda s_, r_, W_, H_: .0010 * bump((s_ / .0065) % 1 - .5, .5) * ones(s_, r_)))
        return out
    k = float(np.asarray(body["v"])[:, 1].max()) / 1.70
    q = lambda f: (lambda v: f(v) * k)
    side = lambda u, a, b: [("paper", a, b, u - .035, u + .035), ("accent", a, b, u + .050, u + .072)]
    track = lambda s, r, W, H: seam(s - W * .02) + .0016 * step(.030 - (H - r), .002)
    return _suit(body, False, dict(TROUSERS, rise=.10 * k, hem=.022, floor=.084, cut=.97, sink=.0, rib=(.70, .046), shoes="sneaker", relief=track, ease=q(lerp([0, .15, .3, .55, .78, .92, 1], [.006, .016, .028, .040, .044, .030, .010]))), dict(hem=.004, dip=NECK, relief=lambda s, r, W, H: stitch(H - r - .014, s, on=np.ones_like(s * r)), ease=q(lerp([0, 1], [.006, .012]))),
                 dict(stuff="wool", hem=-.045 * k, open=9.0, lip=True, fling=(15, 27), relief=lambda s, r, W, H: seam(s - W * .27) + seam(s - W * .73) + .0016 * step(.034 - (H - r), .002) + .0008 * (H - r < .034) * bump((s / .0065) % 1 - .5, .5), arm=lambda s, r, W, H: seam(s - W * .02) + .0016 * step(.034 - (H - r), .002) + .0010 * (H - r < .032) * bump((s / .0065) % 1 - .5, .5),
                      ease=q(lerp([0, .12, .3, .5, .85, 1], [.006, .010, .026, .046, .074, .082])), sleeve=q(lerp([0, .09, .18, .5, .85, 1], [.002, .005, .015, .022, .024, .020]))),
                 dict(low=.16, neck=50, lapel=False), dict(wide=.03, stand=.024, fall=.040, tip=.052, gorge=.45, notch=.004, soft=True), ("inner",), more,
                 dict(coat=[(c, a, b, u, v) for c, a, b in (("paper", .315, .425), ("accent", .435, .455)) for u, v in ((0, .172), (.318, .682), (.828, 1))],  # 腋下那面墙上不画
                      sleeve_l=side(.75, .10, .93), sleeve_r=side(.25, .10, .93), leg_l=side(.75, .0, 1), leg_r=side(.25, .0, 1), legsock_l=[("accent", .56, .66, 0, 1)], legsock_r=[("accent", .56, .66, 0, 1)]))


def girl_teen(body):
    """少年阿蘅：白短袖衬衫，藏青毛背心，梅红领结，百褶裙，长袜，黑皮鞋。"""
    def more(s, K, C, SL, SR):
        X = np.roll(K, K.shape[1] // 2, axis=1)
        k, v = shell(K, True), shell(C, False)  # 领子翻在背心外头：压着背心的地方按背心算，露着的地方按衬衫算
        bare = cKDTree(v[0]).query(k[0])[0] > .020
        c, _, _ = turn(X, D.Hull([(k[0][bare], k[1][bare]), v]), .055, wide=.02, stand=.016, fall=.030, tip=.050, gorge=.97, notch=.004, soft=True)
        out = [piece("shirtcollar", c, False, "inner", (2, 4), relief=edge_relief)]
        p = K[int(.055 * len(K)), K.shape[1] // 2]
        p = np.array([0, p[1] - .010, p[2] + .014])
        out += [piece("tie_%d" % i, q, True, "accent", (1, 1)) for i, q in enumerate(bow(p, (1, 0, 0), (0, 1, .15), .050))]
        k = s.H / 1.70
        out += school_badge(Cloth(C, False), .074 * k, .192 * k, k)
        at = head_at(s, 180, 45, .58)
        return out + [piece("hairbow_%d" % i, q, True, "accent", (1, 1)) for i, q in enumerate(bow(at + np.array([0, .012, -.012]), (1, 0, 0), (0, .9, -.5), .070))]
    return _young(body, True, dict(slot="inner", hem=.01, neck=.010, dip=NECK, ease=lerp([0, .3, 1], [.005, .009, .010])), dict(ease=lerp([0, .09, .18, .4, .50, .55, 1], [.002, .003, .009, .014, .012, .007, .006])),
                  dict(kind="skirt", rise=.105, flare=.27, pleats=22, deep=.017, long=1.05, slot="bottom", sock=.86, shoes="loafer"),
                  dict(hem=.045, neck=34, low=.36), more,
                  dict(coat=[("inner", .872, .884, 0, 1), ("accent", .894, .902, 0, 1)]))


def satchel(o, k):
    """军绿书包：一个圆角的扁帆布口袋，大盖子从后头翻过来盖住多半截，盖上一颗红五星，两条带子穿铜扣。o 是口袋正中，朝 -x 那面是外头。"""
    W, H, D_ = .098 * k, .098 * k, .027 * k  # 半宽、半高、半厚
    a = np.linspace(-np.pi, np.pi, 72, endpoint=False)
    sq = lambda c, p: np.sign(c) * np.abs(c) ** p

    def ring(inset, y, wide=1.0):
        return np.stack([sq(np.cos(a), .55) * max(D_ - inset, .0005), np.full(len(a), y), sq(np.sin(a), .36) * max(W * wide - inset, .0005)], -1)
    belly = lambda y: .985 + .035 * np.clip((H - y) / (2 * H), 0, 1)  # 装了书，底下略鼓
    rows = [ring(D_ - .001, H), ring(.012 * k, H), ring(.004 * k, H - .001 * k), ring(0, H - .006 * k)]
    rows += [ring(0, y, belly(y)) for y in np.linspace(H - .016 * k, -H + .018 * k, 16)]
    rows += [ring(D_ * (1 - np.cos(t)) * .75, -H + .018 * k * (1 - np.sin(t)), belly(-H)) for t in np.linspace(.3, np.pi / 2, 5)] + [ring(D_ - .001, -H)]
    body = o + np.array(rows)
    edge = lambda s_, r_, W_, H_: stitch(H_ - r_ - .034, s_)
    out = [piece("bag", body, True, "extra", (2, 2), relief=edge)]

    # 盖子：从背面上沿起，翻过顶，搭在外头
    t = np.linspace(0, 1, 34)
    f = .0032 * k
    path = np.array([[D_ + f, H - .022 * k], [D_ + f, H - .006 * k], [D_ - .004 * k, H + f], [0, H + f * 1.5], [-D_ + .004 * k, H + f], [-D_ - f, H - .007 * k], [-D_ - f * 1.2, H * .4], [-D_ - f * 1.4, -H * .02], [-D_ - f * 1.2, -H * .36]])
    run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(path, axis=0), axis=1))]) / 1
    line = np.stack([gaussian_filter1d(np.interp(t * run[-1], run, path[:, c]), .8, mode="nearest") for c in (0, 1)], 1)

    def on(z, v, up=0.0):
        """盖面上的一点：z 横着（-1..1），v 顺着盖子走了几成。"""
        z, v = np.broadcast_arrays(np.asarray(z, float), np.asarray(v, float))
        x, y = np.interp(v, t, line[:, 0]), np.interp(v, t, line[:, 1])
        g = np.stack([np.interp(v, t, np.gradient(line[:, c])) for c in (0, 1)], -1)
        n = unit(np.stack([-g[..., 1], g[..., 0]], -1)) * -1
        n = np.where((n[..., :1] * x[..., None] + n[..., 1:] * y[..., None]) < 0, -n, n)
        return o + np.stack([x + n[..., 0] * up, y + n[..., 1] * up, z * (W * 1.02 + f)], -1)
    z, v = np.meshgrid(np.linspace(-1, 1, 25), t)
    v = v * (1 - .055 * np.clip((np.abs(z) - .72) / .28, 0, 1) ** 2.2)  # 下头两个角圆
    e = np.minimum((1 - np.abs(z)) * W, (1 - t[:, None]) * run[-1])
    flap = on(z, v, -.0022 * k * (1 - np.clip(e / (.004 * k), 0, 1)) + .0006)
    out.append(piece("placket_bagflap", flap, False, "extra", (1, 1), relief=lambda s_, r_, W_, H_: stitch(np.minimum(np.minimum(s_, W_ - s_), H_ - r_) - .006, s_ + r_)))
    for i, sg in enumerate((-1, 1)):  # 两条扣带
        z, v = np.meshgrid(sg * .56 + np.linspace(-.075, .075, 7), np.linspace(.60, 1.0, 16))
        q = on(z, v, .0026 * k)
        q[..., 0] += .0024 * k * np.array([1, 0, 0, 0, 0, 0, 1.0])
        tail = q[-1:] + np.array([0, -1.0, 0]) * np.linspace(.1, 1, 5)[:, None, None] * .024 * k + np.array([1.0, 0, 0]) * np.linspace(.1, 1, 5)[:, None, None] * .0020 * k
        out.append(piece("placket_bagstrap%d" % i, np.vstack([q, tail]), False, "extra2", (1, 1), relief=edge_relief))
        c = on(np.array(sg * .56), np.array(.90), .0058 * k)
        b = np.linspace(-np.pi, np.pi, 24, endpoint=False)
        m = np.linspace(-np.pi, np.pi, 6, endpoint=False)
        d = np.stack([0 * b, sq(np.sin(b), .4) * .0088, sq(np.cos(b), .4) * .0115], -1) * k
        g = np.concatenate([d, d[:1]])
        out.append(piece("zip_buckle%d" % i, c + g[:, None] + (unit(g)[:, None] * np.cos(m)[None, :, None] + np.array([1.0, 0, 0]) * np.sin(m)[None, :, None]) * .0016 * k, True, "metal", (1, 1), flat=True))
    c = on(np.array(0.0), np.array(.74), .0010 * k)
    b = np.linspace(0, 2 * np.pi, 40, endpoint=False) + np.pi / 2
    h = np.abs(((b - np.pi / 2) / (2 * np.pi) * 5 + .5) % 1 - .5) * 2  # 0 在角尖，1 在凹处
    r = 1 / ((1 - h) * 1.0 + h * 2.62)
    d = np.stack([0 * b, np.sin(b) * r, np.cos(b) * r], -1) * .0195 * k
    out.append(piece("zip_star", np.stack([c + d * s_ + np.array([-1.0, 0, 0]) * u * k for s_, u in ((.02, .0034), (.5, .0028), (.94, .0022), (1.0, .0014), (1.0, -.001))]), True, "inner", (1, 1), flat=True))
    return out


def boy_childhood(body, bag=True, stripes=True, sock_=.60, neck_=NECK, arm_=1.0):
    """童年小满：横条短袖，藏青短裤，斜挎一只军绿书包，白袜子，球鞋。"""
    def more(s, K, C, SL, SR):
        k, out = s.H / 1.70, [piece("neckband", gaussian_filter(cuff(K, 0, .055, .0052), (1.0, 6.0, 0), mode=("nearest", "wrap", "nearest")), True, "accent", (3, 4))]
        if not bag:
            return out
        # 书包带从左肩斜到右胯，前后各一道，书包贴在右胯外头
        out.append(piece("strap", ribbon(K, True, [(.30, .93), (.36, .72), (.47, .44), (.60, .17), (.72, .075), (.84, .14), (1.00, .40), (1.14, .70), (1.22, .93)], .030 * k, .0085, n=170, m=7, soft=5), False, "extra", (2, 2), flip=False, relief=edge_relief))
        side = K[int(.93 * len(K)), int(.25 * K.shape[1])]
        return out + satchel(side + np.array([-.030 * k, -.050 * k, 0]), k)
    return _young(body, False, dict(slot="top", hem=-.075, neck=.010, dip=neck_, ease=lerp([0, .3, .6, 1], [.005, .012, .020, .026])), dict(ease=lerp([0, .09, .18, .4, .55, 1], [.002, .005, .016 * arm_, .026 * arm_, .032 * arm_, .032 * arm_]), loose=arm_ > 1),
                  dict(kind="shorts", rise=.115, sock=sock_, shoes="sneaker", ease=lerp([0, .15, .3, .6, 1], [.006, .016, .030, .044, .044])), None, more,
                  dict(shirt=[("stripe", v, v + .034, a, b) for v in np.linspace(.40, .89, 6) for a, b in (((0, .17), (.33, .67), (.83, 1)) if v < .43 else ((0, 1),))],  # 袖窿那面墙上不画，抬手会拉成一大片
                       sleeve_l=[("stripe", v, v + .055, 0, 1) for v in (.42, .62, .82)], sleeve_r=[("stripe", v, v + .055, 0, 1) for v in (.42, .62, .82)]) if stripes else None)


def girl_childhood(body, straps=True, bows=True, skirt_="bottom", neck_=NECK):
    """童年阿蘅：白衬衫，梅红背带裙，羊角辫上两个蝴蝶结，白袜子，红皮鞋。"""
    def more(s, K, C, SL, SR):
        k = s.H / 1.70
        X = np.roll(K, K.shape[1] // 2, axis=1)
        c, _, _ = turn(X, D.Hull([shell(K, True)]), .055, wide=.02, stand=.006 * k, fall=.088 * k, tip=.094 * k, gorge=.97, notch=.004, soft=True)
        out = [piece("shirtcollar", c, False, "inner", (2, 3), relief=edge_relief), piece("vee_pipe", piping(afloat(c[-1], D.Hull([shell(K, True)]), .0036 * k), .0042 * k), True, "accent", (2, 2))]  # 娃娃领，沿边滚一道红
        for i, sg in enumerate((1, -1) if straps else ()):  # 背带：前胸上去，翻过肩，后背下来
            u = lambda x: .5 + (x - .5) * sg
            out.append(piece("strap_%d" % i, ribbon(K, True, [(u(.590), .89), (u(.596), .60), (u(.603), .42), (u(.616), .29), (u(.648), .16), (u(.755), .075), (u(.87), .15), (u(.91), .30), (u(.92), .60), (u(.925), .89)], .034 * k, .0080, n=160, m=7, soft=6), False, "top", (2, 2), flip=False, relief=edge_relief))
        if straps:
            bib = [ribbon(K, True, [(.405, v), (.595, v)], .012, .0052, n=40, m=3, soft=2) for v in np.linspace(.40, .885, 26)]
            out.append(piece("bib", (g := np.array([b[:, 1] for b in bib])), False, "top", (3, 4), relief=edge_relief))  # 护胸：前头一整片，带子扣在两个角上
            q = Cloth(g, False)
            for i, sd in enumerate((-1, 1)):
                out.append(piece("zip_btn%d" % i, stud(q, sd * .016 * k, .016 * k, .0125 * k, .0036, lift=.0062), True, "inner", (1, 1), flat=True))
            out.append(piece("placket_pocket", patch(q, .5 * np.linalg.norm(np.diff(g[6], axis=0), axis=-1).sum(), .045 * k, .078 * k, .062 * k, .0036, round_=.12), False, "top", (1, 1), relief=flap_relief, flip=False))
        for sg in (1, -1) if bows else ():
            at = head_at(s, 112 * sg, 27, .36)
            o = unit((at - s.b["skull"][0]) * [1, .3, 1])
            x = unit(np.cross([0, 1.0, 0], o))
            out += [piece("hairbow%d_%d" % (sg, i), q, True, "accent", (1, 1)) for i, q in enumerate(bow(at + o * .006 + np.array([0, .014, 0]), x + np.array([0, .25, 0]), (0, 1, 0), .058))]
        return out
    return _young(body, True, dict(slot="inner", hem=.02, neck=.010, dip=neck_, ease=lerp([0, .3, 1], [.005, .012, .014])), dict(ease=lerp([0, .09, .18, .4, .50, .56, 1], [.002, .006, .024, .032, .022, .009, .008])),
                  dict(kind="skirt", rise=.10, flare=.20, pleats=16, deep=.016, slot=skirt_, band="accent" if skirt_ == "top" else skirt_, sock=.50 if straps else .30, shoes="mary"), None, more)


def childish(b):
    """小孩的上身是个直筒：不收腰，前胸平，肚子微微鼓。底模是大人缩小的，裁衣服以前先把衣架捏直。
    胯到胸口这一段，每个高度上改成一个圆角的方圈，上下两头慢慢接回原来的样子。皮肤反正盖在衣服里，不动。"""
    v, n, J, arm = np.array(b["v"], float), np.array(b["n"], float), b["J"], np.asarray(b["arm"], bool)
    hip, chest, neck = J["hips"][1], J["chest"][1], J["neck"][1]
    ss = lambda lo, hi, x: (lambda t: t * t * (3 - 2 * t))(np.clip((x - lo) / (hi - lo), 0, 1))
    size = lambda y: (lambda q: (np.abs(q[:, 0]).max(), q[np.abs(q[:, 0]) < .03, 2].max(), q[:, 2].min()))(v[~arm & (np.abs(v[:, 1] - y) < .014)])
    low, high = np.array(size(hip + .01)), np.array(size(chest))
    t = np.clip((v[:, 1] - hip) / (chest - hip), 0, 1.3)[:, None]
    want = low * (1 - t) + np.minimum(high, low * 1.04) * t
    want[:, 1] += .006 * np.sin(np.pi * np.clip(t[:, 0] * .9, 0, 1))
    c = (want[:, 1] + want[:, 2]) / 2
    d = np.stack([v[:, 0] / want[:, 0], (v[:, 2] - c) / (want[:, 1] - c)], 1)
    r = (np.abs(d) ** 2.5).sum(1) ** (1 / 2.5)
    k = ss(hip - .03, hip + .05, v[:, 1]) * (1 - ss(chest + .25 * (neck - chest), chest + .60 * (neck - chest), v[:, 1])) * ~arm
    to = np.stack([v[:, 0] / r, v[:, 1], c + (v[:, 2] - c) / r], 1)
    v = v + (to - v) * k[:, None]
    f, m = b["t"], np.zeros_like(n)
    q = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    for i in range(3):
        np.add.at(m, f[:, i], q)
    return dict(b, v=v, n=unit(m), child=True)


# —————— 街坊：裁法沿用上头几套，换料子、颜色和几处细节

def cardigan(body):
    """遛弯的老头：对襟毛衣扣着，V 领里翻出衬衫领，深裤，布鞋。"""
    def more(s, C, K, SL, SR):
        x = K.reshape(-1, 3)  # 领子铺在开衫外头：里衣被开衫盖住的地方先抬到开衫面上，再照着抹平的这一层翻
        f, n = D.Hull([shell(C, False)]).near(x)
        d = f - x
        up = (d * n).sum(1)
        flat = np.linalg.norm(d - n * up[:, None], axis=1)
        X = K + gaussian_filter((np.clip(up + .002, 0, .05) * (flat < .006)).reshape(K.shape[:2]), 3.0, mode=("nearest", "wrap"))[..., None] * Cloth(K, True).N
        out = shirt_collar(X, s.H / 1.74, .032, .056)
        for i, u in enumerate((.006, .994)):
            out.append(piece("placket_%d" % i, ribbon(C, False, [(u, .004), (u, .985)], .026, .0034, n=140), False, "trim", (3, 1), flip=False, relief=lambda s, r, W, H: .0010 * bump((s / .0050) % 1 - .5, .5)))
        return out
    knit = knit_relief(.055)
    return _suit(body, False, dict(TROUSERS, shoes="cloth"), dict(hem=.05, dip=.030, ease=lerp([0, 1], [.004, .008])),
                 dict(stuff="knit", hem=-.050, open=.3, lip=True, cap=.14, relief=knit, arm=knit, ease=lerp([0, .12, .3, .5, .75, 1], [.006, .009, .022, .032, .038, .026]), sleeve=lerp([0, .09, .18, .5, .9, 1], [.002, .004, .012, .017, .018, .012])),
                 dict(low=.42, neck=30, lapel=False), None, ("inner",), more)


def aunt(body):
    """摆摊的大姨：碎花罩衫扣着，小翻领，胳膊上一副套袖，深裤，布鞋。"""
    cover = [("extra", .60, .985, 0, 1)]
    rel = lambda s, r, W, H: stitch(np.minimum(s, W - s) - .010, r) + stitch(H - r - .020, s) + sum(button(s, r, .010, y, .0075) for y in (.10, .20, .30, .40, .50))
    return _suit(body, True, dict(TROUSERS, shoes="cloth"), dict(hem=.05, dip=.035, ease=lerp([0, 1], [.004, .008])),
                 dict(stuff="crepe", hem=-.030, open=.3, lip=True, cap=.12, relief=rel, ease=lerp([0, .12, .3, .5, .75, 1], [.006, .010, .022, .026, .022, .020]), sleeve=lerp([0, .09, .18, .5, .9, 1], [.002, .004, .013, .020, .022, .018])),
                 dict(low=.05, neck=12, lapel=False), dict(wide=.02, stand=.018, fall=.036, tip=.048, gorge=.97, notch=.003, soft=True), ("inner",), None, dict(sleeve_l=cover, sleeve_r=cover))


def granny(body):
    """老太太：绗棉的坎肩套在碎花罩衫外头。"""
    return girl_old(body, arms="inner")
