"""两个人二十来岁那身衣服，照身子裁、落、缝到一起。裁和落的手艺在 drape.py，烘图在 bake.py。

身子给的是：v 顶点、t 三角、n 法线、J 关节（名字和 body.py 的 44 节一样）。单位米，脚底是原点，脸朝 +Z。
每一件（piece）是一张格子：X (nv, nu, 3)、close 绕没绕一圈、slot 用哪种料子哪个颜色、every 粗网格隔几格取一个点。
"""
import os
from concurrent.futures import ProcessPoolExecutor

import numpy as np
from scipy.ndimage import gaussian_filter1d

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
        s.d = D.Dummy(body["v"], body["t"])
        s.skin = (np.asarray(body["v"], float), np.asarray(body["n"], float))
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
    def torso(s, hem, ease, nu=192, nv=221, open_=None, neck=.0, arm=.012, convex=False):
        """hem、neck 相对胯、颈根的高度（米）；open_：前襟敞开几度（一边）；convex：外套，凹处跨过去。"""
        J = s.J
        sh, nk, hp = J["sh_l"], J["neck"], J["hips"]
        arm_y = sh[1] - .085 * s.H / 1.7
        z = nk[2] * .6
        rows = [(0, [0, hp[1] + hem, 0.0], 0), (.30, [0, hp[1] + hem + (arm_y - hp[1] - hem) * .45, 0.0], 0), (.62, [0, arm_y, z], 0)]
        top = np.array([0, arm_y, z])
        rim = np.degrees(np.arctan2(nk[1] + neck - arm_y, .062 * s.H / 1.7 * (.9 if s.girl else 1.05)))
        for k, a in zip(np.linspace(.62, 1.0, 9)[1:], np.linspace(0, rim, 9)[1:]):
            rows.append((k, top, a))
        wide = abs(sh[0]) + arm

        def clip(o, d):
            return np.where(np.abs(d[..., 0]) > 1e-3, wide / np.maximum(np.abs(d[..., 0]), 1e-3), 9.0)
        a0, a1 = (-180.0, 180.0) if open_ is None else (open_, 360.0 - open_)
        # 从下往上裁的，翻过来：第一圈是领口，钉领口
        P = D.tube(s.d, rows, (0, 0, 1), nu + 1 if open_ is None else nu, nv, lambda v: ease(1 - v), a0, a1, clip=clip, far=.45, convex=convex, smooth=3.0 if convex else 2.0)[::-1]
        t = np.linspace(0, 1, nv)[:, None]
        hole = np.abs(P[..., 0]) > wide - .003 + 0 * t
        pin = np.maximum((t < .03) * 1.0, np.clip(1 - t / .16, 0, 1) * .25)
        pin = np.maximum(pin, (hole & (t < .5)) * .9)
        return P, pin

    # —— 袖子
    def sleeve(s, n, ease, nu=112, nv=193, long=1.0, into=.030):
        J, sg = s.J, 1 if n == "l" else -1
        sh, el, wr = J["sh_" + n], J["el_" + n], J["hand_" + n]
        a = unit(el - sh)
        w = el + (wr - el) * (1.0 + .06 * long)
        cap = np.linalg.norm(el - sh) * .26

        def clip(o, d):
            return np.full(o.shape[:2], cap * 1.0)
        P = D.tube(s.d, [(0, sh - a * into), (.12, sh + a * .03), (.52, el), (1.0, w)], (0, 0, 1), nu + 1, nv, ease, clip=clip, far=.3, hold=.95)
        t = np.linspace(0, 1, nv)[:, None]
        # 袖山往里收圆，缝进袖窿
        C = P.mean(1, keepdims=True)
        P = C + (P - C) * (.62 + .38 * np.sin(np.clip(t / .13, 0, 1) * np.pi / 2))[..., None]
        pin = np.maximum(np.clip(1 - (t - .02) / .10, 0, 1), np.clip((t - .955) / .045, 0, 1) * .55) * np.ones((1, P.shape[1]))
        return P, pin


def _go(job):
    P, kw = job
    return D.settle(P, **kw)


def sew(jobs):
    """几件互不相干的一起落，一件一个进程。"""
    with ProcessPoolExecutor(min(4, os.cpu_count() or 1)) as ex:
        return list(ex.map(_go, jobs))


def shell(X, close):
    return X.reshape(-1, 3), D.normals(X, close).reshape(-1, 3)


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

def _suit(body, girl, pants, knit, coat, lap, coll, slots):
    """两身的裁法一样，尺寸不同：裤子和袖子先落，毛衣套在裤子外头，大衣套在最外头。"""
    s = Tailor(body, girl)
    skin = D.Hull([s.skin])
    jobs = []
    for n in "lr":
        P, pin = s.leg(n, pants["ease"], rise=pants["rise"], hem=pants["hem"])
        jobs.append((P, dict(stuff=pants["stuff"], hull=skin, pins=pin, slack=pants["slack"], wide=pants["wide"], gravity=pants.get("gravity", 1.0), floor=pants["floor"])))
    for n in "lr":
        P, pin = s.sleeve(n, coat["sleeve"])
        jobs.append((P, dict(stuff=coat["stuff"], hull=skin, pins=pin, gap=.005, slack=lerp([0, .15, .42, .56, .75, 1], [1, 1.02, 1.09, 1.07, 1.05, 1.10]), wide=1.01, seed=3)))
    P, pin = s.torso(knit["hem"], knit["ease"], neck=knit["neck"])
    jobs.append((P, dict(stuff="knit", hull=skin, pins=pin, gap=.004, slack=lerp([0, .4, .8, 1], [1, 1.02, 1.07, 1.05]), wide=lerp([0, .5, .9, 1], [1, 1.01, 1.02, .98]))))
    L, R, SL, SR, K = sew(jobs)
    form, _ = s.torso(coat["hem"], lerp([0, 1], [.004, .012]), open_=2.0, arm=coat["arm"], convex=True)
    P, pin = s.torso(coat["hem"], coat["ease"], open_=coat["open"], arm=coat["arm"], convex=True)
    hull = D.Hull([shell(form, False), shell(K, True)])
    C = D.settle(P, coat["stuff"], hull, pin, close=False, gap=.005, slack=lerp([0, .3, .7, 1], [1, 1.0, 1.03, 1.02]), wide=lerp([0, .3, 1], [1, 1.0, 1.02]), seed=5)
    out = [piece("leg_l", L, True, "bottom"), piece("leg_r", R, True, "bottom"), piece("knit", K, True, slots[0], (7, 8)), piece("coat", C, False, "top"),
           piece("sleeve_l", SL, True, "top"), piece("sleeve_r", SR, True, "top")]
    for i, side in enumerate((0, -1)):
        out.append(piece("lapel_%d" % i, lapel(C, side, .02, lap["low"], lap["width"]), False, "trim", (3, 2), flip=bool(side)))
    ring = C[4]
    o = unit((ring - s.J["neck"]) * np.array([1, 0, 1]))
    out.append(piece("collar", collar(ring[4:-4], np.array([0, 1.0, 0]), o[4:-4], **coll), False, "trim", (2, 5)))
    for nme, X in (("l", SL), ("r", SR)):
        out.append(piece("cuff_" + nme, cuff(X, .91, 1.0), True, "trim", (4, 6)))
    return out


def _peak(base, wide, notch=.16):
    """驳头宽窄：扣子那头收成一点，往上越来越宽，到串口（gorge）缺一块。"""
    def w(q):
        return .010 + wide * np.sin(min(1.0, (1 - q) * 1.25) * np.pi / 2) if q > notch else base + (wide - base) * .6 * q / notch
    return w


def boy_young(body):
    """小满：藏青呢子短大衣敞着，灰绿圆领毛衣，水洗牛仔裤。"""
    return _suit(body, False,
                 dict(stuff="denim", rise=.10, hem=-.03, floor=.062, wide=1.03, ease=lerp([0, .15, .3, .55, .8, 1], [.004, .009, .014, .021, .023, .024]),
                      slack=lerp([0, .1, .2, .45, .55, .65, .85, 1], [1, 1.01, 1.03, 1.05, 1.11, 1.06, 1.07, 1.16])),
                 dict(hem=-.045, neck=.012, ease=lerp([0, .3, .6, .95, 1], [.007, .010, .014, .020, .017])),
                 dict(stuff="wool", hem=-.235, open=17.0, arm=.020, ease=lerp([0, .25, .6, 1], [.014, .020, .030, .050]), sleeve=lerp([0, .15, .5, .9, 1], [.013, .013, .014, .014, .016])),
                 dict(low=.52, width=_peak(.036, .058)), dict(stand=.026, fall=.046, point=.012), ("accent",))


def girl_young(body):
    """阿蘅：梅红短外套，米白高领，高腰阔腿裤。"""
    return _suit(body, True,
                 dict(stuff="crepe", rise=.155, hem=-.045, floor=.02, wide=lerp([0, .1, .3, 1], [1, 1.04, 1.10, 1.14]), gravity=2.2, ease=lerp([0, .15, .3, .55, .8, 1], [.004, .010, .028, .050, .070, .085]),
                      slack=lerp([0, .15, 1], [1, 1.0, 1.01])),
                 dict(hem=.09, neck=.02, ease=lerp([0, .3, .6, .95, 1], [.006, .007, .009, .013, .010])),
                 dict(stuff="wool", hem=.055, open=18.0, arm=.016, ease=lerp([0, .25, .6, 1], [.012, .016, .024, .038]), sleeve=lerp([0, .15, .5, .9, 1], [.011, .011, .012, .012, .014])),
                 dict(low=.60, width=_peak(.032, .052)), dict(stand=.022, fall=.040, point=.010), ("inner",))
