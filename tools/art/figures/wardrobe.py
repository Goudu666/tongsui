"""两个人二十来岁那身衣服，照身子裁、落、缝到一起。裁和落的手艺在 drape.py，烘图在 bake.py。

身子给的是：v 顶点、t 三角、n 法线、J 关节（名字和 body.py 的 44 节一样）。单位米，脚底是原点，脸朝 +Z。
每一件（piece）是一张格子：X (nv, nu, 3)、close 绕没绕一圈、slot 用哪种料子哪个颜色、every 粗网格隔几格取一个点。
"""
import os
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from scipy.ndimage import gaussian_filter, gaussian_filter1d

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
    def torso(s, hem, ease, nu=192, nv=221, open_=None, neck=.0, dip=.055, arm=.014, convex=False, smooth=3.5):
        """hem、neck 相对胯、颈根的高度（米）；open_：前襟敞开几度（一边）；dip：前头比后颈低多少；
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
            return np.where(np.abs(d[..., 0]) > 1e-3, wide / np.maximum(np.abs(d[..., 0]), 1e-3), 9.0)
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

def lapel(X, side, v0, v1, width, notch=.72, puff=.007, n=40, m=12):
    """驳头：沿前襟把里子翻到外头来。side 0 是格子的头一列那边，-1 是最后一列；v0 领口、v1 扣子那头；width(s) 翻出去多宽（米）。"""
    nv, nu = X.shape[:2]
    N = D.normals(X, False)
    rows = np.linspace(v0, v1, n) * (nv - 1)
    out = np.zeros((n, m, 3))
    for i, r in enumerate(rows):
        a = int(r)
        f = r - a
        line = X[a] * (1 - f) + X[min(a + 1, nv - 1)] * f
        nn = unit(N[a] * (1 - f) + N[min(a + 1, nv - 1)] * f)
        if side:
            line, nn = line[::-1], nn[::-1]
        run = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
        w = width(i / (n - 1))
        q = np.linspace(0, w, m)
        p = np.stack([np.interp(q, run, line[:, c]) for c in range(3)], 1)
        nr = unit(np.stack([np.interp(q, run, gaussian_filter1d(nn[:, c], 4)) for c in range(3)], 1))
        t = np.linspace(0, 1, m)
        lift = .0025 + puff * np.sin(np.clip(t, 0, 1) * np.pi * .62 + .35) * min(1, w / .03)
        out[i] = p + nr * lift[:, None]
    for c in range(3):
        out[..., c] = gaussian_filter1d(out[..., c], 1.2, axis=0)
    return out


def collar(ring, up, out, stand=.030, fall=.048, gap=.006, point=0.0, m=14, lean=.35):
    """翻领：领口一圈点 ring，先竖起来一截（stand），再翻下来盖住（fall）。point 前头两个尖往下伸多少。"""
    n = len(ring)
    s = np.abs(np.linspace(-1, 1, n))
    top = ring + up * stand - out * stand * lean * .35
    rows = []
    for k in np.linspace(0, 1, m):
        if k < .42:
            rows.append(ring + (top - ring) * k / .42)
            continue
        q = (k - .42) / .58
        turn = np.sin(min(q * 3.2, 1) * np.pi / 2)  # 翻下来的那个弯
        drop = (fall + point * np.clip((s - .55) / .45, 0, 1)) * q
        rows.append(top + out * (gap * 1.6 * turn + fall * .42 * q) + up * (.004 * np.sin(min(q * 3.2, 1) * np.pi) - drop)[:, None])
    return np.array(rows)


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


def stitch(d, along, pitch=.0042):
    """明线：压出一条浅沟，线一针一针浮在上头。"""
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


def roll(s, knit, height=.055, off=.006):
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
    low = T[4] + N[4] * (off + .008) - ax * .012
    rows = [low, T[6] + N[6] * (off + .006)]
    rows += [T[i] + N[i] * (off + .003 * (23 - i) / 14) for i in range(8, 24, 2)]
    top = T[-1]
    rows += [top + N[-1] * off * .55 + ax * .0035, top - N[-1] * .001 + ax * .002, top - N[-1] * .003 - ax * .012]
    X = gaussian_filter1d(np.array(rows), .8, axis=0)
    return gaussian_filter1d(X, 4, axis=1, mode="wrap")


def shoe(s, n, up=.052, grow=.006, nu=72, nv=64):
    """鞋：顺着脚从后跟到鞋头裁一根管子，底踩平，鞋头收圆。裤脚盖住鞋口。"""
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
        x = np.sign(sx) * np.abs(sx) ** .72 * hw[i] * end[i]
        h = tp[i] * (.35 + .65 * end[i])
        y = np.where(cy > 0, .018 + (h - .018) * np.abs(cy) ** .85, .018 - .018 * np.minimum(1, np.abs(cy) * 2.4))
        X[i] = np.stack([cx[i] + x, y, np.full(nu, z0 + (z1 - z0) * t)], 1)
    return X


def calm(X, side):
    """裤腿里侧的碎褶揉平一些，外侧和裤脚那几道大褶留着。side：这条腿在身子哪边。"""
    m = ("nearest", "wrap", "nearest")
    soft = gaussian_filter(X, (9, 4, 0), mode=m)
    c = X.mean(1, keepdims=True)
    inner = np.clip(-(X - c)[..., 0] * side / .06, 0, 1)
    low = np.clip((np.linspace(0, 1, X.shape[0]) - .82) / .12, 0, 1)[:, None]
    k = gaussian_filter(.30 + .62 * inner, 3, mode=m[:2]) * (1 - .7 * low)
    return X + (soft - X) * k[..., None]


def _suit(body, girl, pants, knit, coat, lap, coll, slots):
    """两身的裁法一样，尺寸不同：裤子和袖子先落，毛衣套在裤子外头，大衣套在最外头。"""
    s = Tailor(body, girl)
    skin, arms = D.Hull([s.trunk]), D.Hull([s.arms])
    jobs = []
    for n in "lr":
        P, pin = s.leg(n, pants["ease"], rise=pants["rise"], hem=pants["hem"])
        jobs.append((P, dict(stuff=pants["stuff"], hull=skin, pins=pin, slack=pants["slack"], wide=pants["wide"], gravity=pants.get("gravity", 1.0), floor=pants["floor"])))
    for n in "lr":
        P, pin = s.sleeve(n, coat["sleeve"])
        jobs.append((P, dict(stuff=coat["stuff"], hull=arms, pins=pin, gap=.005, slack=lerp([0, .15, .42, .56, .75, 1], [1, 1.02, 1.09, 1.07, 1.05, 1.10]), wide=1.01, seed=3)))
    form, _ = s.torso(knit["hem"], lerp([0, 1], [.002, .003]), neck=.004, dip=knit["dip"], smooth=8)  # 毛衣绷在一个抹平了的身子上，不照皮肤的小起伏
    P, pin = s.torso(knit["hem"], knit["ease"], neck=.008, dip=knit["dip"], smooth=8)
    jobs.append((P, dict(stuff="knit", hull=D.Hull([shell(form, True)]), pins=pin, gap=.004, slack=lerp([0, .4, .8, 1], [1, 1.02, 1.07, 1.05]), wide=lerp([0, .5, .9, 1], [1, 1.01, 1.02, .98]))))
    form, _ = s.torso(coat["hem"], lerp([0, 1], [.006, .012]), open_=2.0, convex=True, smooth=8)
    P, pin = s.torso(coat["hem"], coat["ease"], open_=coat["open"], neck=.006, convex=True, smooth=8)
    jobs.append((P, dict(stuff=coat["stuff"], hull=D.Hull([shell(form, False)]), pins=pin, close=False, gap=.009, slack=lerp([0, .3, .7, 1], [1, 1.0, 1.03, 1.02]), wide=lerp([0, .3, 1], [1, 1.0, 1.02]), seed=5)))
    L, R, SL, SR, K, C = sew(jobs)
    cut = int(L.shape[0] * pants["cut"])  # 裤脚最底下那一圈托在鞋面上，卷成一团，裁掉
    L, R = D.even(L[:cut], True), D.even(R[:cut], True)
    if pants["stuff"] == "denim":  # 牛仔布硬，大腿里侧不会皱成一串小人字
        L, R = calm(L, 1), calm(R, -1)
    n = int(SL.shape[0] * .935)
    SL, SR = D.even(SL[:n], True, wide=30), D.even(SR[:n], True, wide=30)
    C = D.even(C, False, wide=45)
    # 毛衣盖在裤腰外头，大衣盖在毛衣外头：盖住的往里收
    K = D.even(K, True)
    over = D.Hull([shell(C, False)])
    K = D.tuck(K, True, over, .006)
    L, R = [D.tuck(D.tuck(q, True, D.Hull([shell(K, True)]), .010), True, over, .012) for q in (L, R)]
    kn, waist = s.J["kn_l"][1], s.J["hips"][1] + .04
    leg = dict(relief=leg_relief(pants["stuff"]), hang=lambda x: kn - x[:, 1])
    out = [piece("leg_l", L, True, "bottom", **leg), piece("leg_r", R, True, "bottom", **leg),
           piece("knit", K, True, slots[0], (7, 8), relief=knit_relief(.055)),
           piece("coat", C, False, "top", relief=coat_relief(coat["pocket"], coat["buttons"]), hang=lambda x: waist - x[:, 1]),
           piece("sleeve_l", SL, True, "top", relief=sleeve_relief), piece("sleeve_r", SR, True, "top", relief=sleeve_relief)]
    if knit.get("roll"):
        out.append(piece("roll", roll(s, K, knit["roll"]), True, slots[0], (2, 8)))
    else:
        out.append(piece("neckband", gaussian_filter1d(cuff(K, 0, .055, .0028), 1.0, axis=0), True, slots[0], (3, 8), relief=lambda s, r, W, H: .0010 * bump((s / .0050) % 1 - .5, .5) + .0015 * bump(H - r, .004)))
    for i, side in enumerate((0, -1)):
        out.append(piece("lapel_%d" % i, lapel(C, side, .02, lap["low"], lap["width"]), False, "trim", (3, 2), flip=bool(side), relief=edge_relief))
    ring = C[4]
    o = unit((ring - s.J["neck"]) * np.array([1, 0, 1]))
    out.append(piece("collar", collar(ring[4:-4], np.array([0, 1.0, 0]), o[4:-4], **coll), False, "trim", (2, 5), relief=edge_relief))
    for n in "lr":
        out.append(piece("shoe_" + n, shoe(s, n), True, "shoes", (4, 5)))
    return out


def _peak(base, wide, notch=.16):
    """驳头宽窄：扣子那头收成一点，往上越来越宽，到串口（gorge）缺一块。"""
    def w(q):
        return .010 + wide * np.sin(min(1.0, (1 - q) * 1.25) * np.pi / 2) if q > notch else base + (wide - base) * .6 * q / notch
    return w


def boy_young(body):
    """小满：藏青呢子短大衣敞着，灰绿圆领毛衣，水洗牛仔裤。"""
    return _suit(body, False,
                 dict(stuff="denim", rise=.10, hem=-.035, floor=.050, cut=.945, wide=1.005, ease=lerp([0, .15, .3, .55, .8, 1], [.004, .009, .014, .021, .023, .024]),
                      slack=lerp([0, .1, .2, .45, .55, .65, .85, 1], [1, 1.005, 1.01, 1.015, 1.045, 1.02, 1.035, 1.10])),
                 dict(hem=-.045, dip=.050, ease=lerp([0, .3, .6, .95, 1], [.007, .010, .014, .020, .017])),
                 dict(stuff="wool", hem=-.215, open=9.0, pocket=(.125, .50), buttons=(.30, .41, .52), ease=lerp([0, .12, .3, .6, 1], [.008, .008, .018, .030, .050]), sleeve=lerp([0, .09, .18, .5, .9, 1], [.001, .003, .009, .012, .012, .014])),
                 dict(low=.52, width=_peak(.036, .058)), dict(stand=.022, fall=.056, point=.014), ("accent",))


def girl_young(body):
    """阿蘅：梅红短外套，米白高领，高腰阔腿裤。"""
    return _suit(body, True,
                 dict(stuff="crepe", rise=.118, hem=-.045, floor=.02, cut=.965, wide=lerp([0, .1, .3, 1], [1, 1.01, 1.03, 1.08]), gravity=2.2, ease=lerp([0, .15, .3, .55, .8, 1], [.004, .010, .028, .050, .070, .085]),
                      slack=lerp([0, .15, 1], [1, 1.0, 1.01])),
                 dict(hem=.09, dip=.014, roll=.058, ease=lerp([0, .3, .6, .95, 1], [.006, .007, .009, .013, .010])),
                 dict(stuff="wool", hem=.055, open=11.0, pocket=(.115, .335), buttons=(.235, .315, .395), ease=lerp([0, .12, .3, .6, 1], [.006, .006, .014, .024, .038]), sleeve=lerp([0, .09, .18, .5, .9, 1], [.001, .002, .007, .010, .010, .012])),
                 dict(low=.60, width=_peak(.032, .052)), dict(stand=.018, fall=.048, point=.012), ("inner",))
