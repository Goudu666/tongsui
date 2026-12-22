"""衣褶、裁片线、明线、贴身的领子。

两档明暗里，几毫米的起伏过不了明暗线，捏进形状里等于没有。所以褶子按画的办法做：一片片贴在布面上的影子形状，
颜色就是这块布的暗面（顶点的窝写 PAINT_DARK，figure.gdshader 直接按没照到光算），和真影子能连成一片。
每一片都从受力点（腋下、肘窝、裆、膝、腰）长出来，一边硬、一边鼓，两头收尖。

坐标：在一根轴外头绕着量，(绕到哪边（度）, 沿轴多远)。身子的轴朝上，0 度是正前、90 度是他的左边；
胳膊、腿的轴朝手脚，0 度是正前、90 度是外侧、-90 度是里侧（贴身那边），刻度 1 是肘和膝、2 是腕和踝。
"""
import numpy as np

import sdf
from sdf import V, smin, unit

PAINT_DARK, PAINT_LIGHT, PAINT_LINE = 2.0, 3.0, 1.0


class Wrap:
    """绕着一根轴的坐标。far：从多远往里打（贴身那边别打到身子上）。"""

    def __init__(s, o, a, out, scale=None, far=0.30):
        s.o, s.a = np.asarray(o, np.float32), unit(a)
        s.x = unit(np.asarray(out, np.float32) - s.a * np.dot(out, s.a))
        s.z = V(0, 0, 1) - s.a * s.a[2]
        s.z = unit(s.z)
        s.scale, s.far = scale or (lambda v: v), far

    def ray(s, q):
        q = np.asarray(q, np.float32)
        th = np.radians(q[:, 0])[:, None]
        d = s.z * np.cos(th) + s.x * np.sin(th)
        return s.o + s.a * np.array([s.scale(v) for v in q[:, 1]], np.float32)[:, None] + d * s.far, -d


def around(b):
    return Wrap(V(0, 0, -0.01), V(0, 1, 0), V(1, 0, 0), b.y, 0.40)


def limb(b, n, which="arm"):
    sg = 1 if n == "l" else -1
    if which == "arm":
        o, a = b.arm_axis(n)
        return Wrap(o, a, V(sg, 0.7, 0), lambda u: u * b.upper if u < 1 else b.upper + (u - 1) * b.fore, 0.085)
    o, a = b.leg_axis(n)
    return Wrap(o, a, V(sg, 0, 0), lambda u: u * b.thigh if u < 1 else b.thigh + (u - 1) * b.shin, 0.13)


def march(surf, p, d, n=48, reach=0.45):
    t = np.zeros(len(p), np.float32)
    for _ in range(n):
        q = surf(p + d * t[:, None])
        t += np.clip(q, -0.02, 0.05) * 0.85
        if np.abs(q).max() < 5e-4:
            break
    q = p + d * t[:, None]
    return q.astype(np.float32), (np.abs(surf(q)) < 0.004) & (t < reach)


def snap(surf, p, n=2):
    for _ in range(n):
        m, d = sdf.grad(surf, p, 0.004)
        p = p - m * np.clip(d, -0.012, 0.012)[:, None]
    return p.astype(np.float32)


def curve(q, n):
    """过这几个点的顺滑曲线。"""
    q = np.array(q, float)
    q[:, 0] = np.degrees(np.unwrap(np.radians(q[:, 0])))      # 从 170 度到 -170 度走近路，别绕一大圈
    if len(q) == 2:
        return q[0] + (q[1] - q[0]) * np.linspace(0, 1, n)[:, None]
    from scipy.interpolate import CubicSpline
    L = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0) * [0.0022, 0.3], axis=1) + 1e-6)])
    return CubicSpline(L / L[-1], q, bc_type="natural")(np.linspace(0, 1, n))


def width(shape, t):
    if shape == "root":      # 受力点那头是个深口袋，往外拉成尖
        return np.clip(t / 0.16, 0, 1) ** 0.8 * (1 - t) ** 1.05
    if shape == "pipe":      # 从上头一个点往下越来越宽，直接到布边
        return t ** 0.8
    if shape == "even":
        return np.clip(np.minimum(t, 1 - t) / 0.06, 0, 1) ** 0.5
    return np.sin(np.pi * np.clip(t, 0, 1)) ** 0.85


def stroke(g, surf, wrap, pts, w, slot, kind, shape="leaf", paint=PAINT_DARK, flip=False, off=0.0030, keep=None, hard=0.12, step=0.009, base=None):
    """布面上的一片影子。pts 是中间那条脊；w 最宽多少米；flip 换一边鼓。keep(P) 小于 0 的地方不画（门襟敞开的口子）。
    base：先打到这个面上再挪到 surf（身子两边有胳膊挡着，直接打会打到胳膊）。"""
    aim = base or surf
    rough, ok = march(aim, *wrap.ray(curve(pts, 9)))
    L = float(np.sum(np.linalg.norm(np.diff(rough, axis=0), axis=1)))
    n = int(np.clip(L / step, 5, 40))
    c, hit = march(aim, *wrap.ray(curve(pts, n)))
    if base is not None:
        c = snap(surf, c, 5)
    nr, _ = sdf.grad(surf, c, 0.006)
    tg = unit(np.gradient(c, axis=0))
    side = unit(np.cross(nr, tg)) * (-1 if flip else 1)
    prof = width(shape, np.linspace(0, 1, n)) * w
    cols = [-hard, 0.30, 0.68, 1 - hard] if w > 0.005 else [-0.5, 0.5]
    rows = []
    for k in cols:
        p = c + side * (prof * k)[:, None]
        p = snap(surf, p)
        m, _ = sdf.grad(surf, p, 0.004)
        rows.append(p + m * off)
    M = len(cols)
    v = np.stack(rows, 1).reshape(-1, 3)
    m, _ = sdf.grad(surf, v, 0.010)
    i = (np.arange(n - 1)[:, None] * M + np.arange(M - 1)[None]).reshape(-1)
    f = np.vstack([np.stack([i, i + 1, i + M + 1], 1), np.stack([i, i + M + 1, i + M], 1)])
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    fl = np.sum(fn * m[f[:, 0]], 1) < 0
    f[fl] = f[fl][:, ::-1]
    good = np.repeat(hit, M)
    if keep is not None:
        good &= keep(v) > 0
    f = f[good[f].all(1)]
    far = np.max([np.linalg.norm(v[f[:, i]] - v[f[:, (i + 1) % 3]], axis=1) for i in range(3)], 0)
    f = f[far < step * 3.2]                      # 跨过两件东西中间的，不要
    # 断成几截的只留最长的一截；剩不到四成就整笔不画，布面上不留碎屑
    has = np.zeros(n + 1, bool)
    has[np.unique(f.min(1) // M)] = True
    has[n] = False
    runs, s0 = [], None
    for i_, h in enumerate(has):
        if h and s0 is None:
            s0 = i_
        elif not h and s0 is not None:
            runs.append((i_ - s0, s0))
            s0 = None
    if not runs or max(runs)[0] < 0.4 * (n - 1):
        return
    ln, s0 = max(runs)
    row = f.min(1) // M
    f = f[(row >= s0) & (row < s0 + ln)]
    if len(f):
        g.raw(v, f, m, slot, kind, 0.0, cav=np.full(len(v), paint, np.float32))


def both(g, surf, wrap, rows, slot, kind, k=1.0, keep=None, sides=(1, -1), base=None):
    """rows：[(点, 宽（毫米）, 形状, 翻不翻)]，左右各来一遍，两边错开一点，别一模一样。"""
    for sg in sides:
        for i, (pts, w, shape, flip) in enumerate(rows):
            j = 0.012 * np.sin(i * 2.3 + sg * 1.7)
            q = [(sg * a * (1 + j), v + j) for a, v in pts]
            stroke(g, surf, wrap, q, w * 0.001 * k * (1 + 6 * j), slot, kind, shape, flip=flip if sg > 0 else not flip, keep=keep, base=base)


# ---------------------------------------------------------------- 一套套现成的褶
def sleeve(g, surf, slot="top", kind="top", k=1.0, long=True, keep=None):
    """腋下拉出来的、肘窝的半锁褶、小臂的 Z 字褶。宽窄差得开：肘窝一个大口袋，别的都是陪衬。"""
    b = g.b
    for n, sg in (("l", 1), ("r", -1)):
        w = limb(b, n)
        rows = [([(-6, .24), (16, .43), (38, .70)], 20, "root", False),
                ([(-162, .20), (172, .42), (146, .72)], 22, "root", True),
                ([(6, .15), (32, .23), (60, .38)], 13, "root", True)]
        if long:
            rows += [([(-66, .97), (-14, .95), (38, .80)], 32, "root", True),
                     ([(-62, 1.03), (-6, 1.09), (46, 1.27)], 30, "root", False),
                     ([(-30, .99), (14, 1.0), (50, .97)], 12, "root", False),
                     ([(168, .84), (140, .98), (124, 1.12)], 15, "leaf", False),
                     ([(-60, 1.46), (-14, 1.58), (26, 1.72)], 17, "root", False),
                     ([(74, 1.62), (34, 1.72), (-2, 1.80)], 18, "root", True)]
        for i, (pts, wd, shape, flip) in enumerate(rows):
            j = 0.02 * np.sin(i * 1.9 + sg)
            q = [(a, v + j) for a, v in pts]
            stroke(g, surf, w, q, wd * 0.001 * k * b.H / 1.7, slot, kind, shape, flip=flip if sg > 0 else not flip, keep=keep)


def jacket(g, surf, slot="top", hem=0.0, kind="top", k=1.0, keep=None, waist=1.0):
    """上衣：腋下往胸口、往腰拉的褶，腰上挤出来的褶，盖过胯的下摆挂下来的管状褶，后背两道。"""
    k = k * g.b.H / 1.7
    w = around(g.b)
    rows = [([(62, .70), (48, .64), (34, .645)], 22, "root", False),
            ([(78, .60), (68, .47), (54, .38)], 20, "root", True),
            ([(112, .74), (132, .655), (150, .645)], 26, "root", True),
            ([(104, .58), (118, .46), (136, .40)], 22, "root", False)]
    if waist:
        rows += [([(84, .33), (64, .285), (46, .31)], 17 * waist, "root", False),
                 ([(98, .27), (124, .235), (146, .275)], 19 * waist, "root", True)]
    if hem < -0.6:
        rows += [([(30, .02), (31, hem * .5), (33, hem + .01)], 24, "pipe", False), ([(82, .0), (84, hem * .5), (88, hem + .01)], 30, "pipe", True)]
    if hem < -0.12:
        rows += [([(56, .04), (59, hem * .5), (62, hem + .01)], 26, "pipe", False),
                 ([(126, .08), (130, hem * .5), (134, hem + .01)], 28, "pipe", True),
                 ([(154, -.04), (157, hem * .6), (159, hem + .01)], 15, "pipe", False)]
    both(g, surf, w, rows, slot, kind, k, keep, base=getattr(g.b, "coat", None))


def pullover(g, surf, slot, k=1.0, low=0.10, kind="torso"):
    """外套里头露出来的那一条毛衣、T 恤：几道横的浅褶，越往腰越挤。"""
    w = around(g.b)
    k = k * g.b.H / 1.7
    for pts, wd, shape, flip in [([(-36, .70), (-16, .645), (2, .64)], 13, "root", False), ([(34, .43), (14, .375), (-8, .385)], 14, "root", True),
                                 ([(-30, low + .13), (-8, low + .085), (12, low + .10)], 13, "root", False)]:
        stroke(g, surf, w, pts, wd * 0.001 * k, slot, kind, shape, flip=flip)


def trousers(g, surf, slot="bottom", k=1.0, wide=False, short=False, kind="bottom", hem=None):
    """裆上往外的拉扯褶、膝盖的 Z 字褶、裤脚堆在鞋面上的褶。"""
    b = g.b
    k = k * b.H / 1.7
    w = around(b)
    both(g, surf, w, [([(6, -.13), (26, -.05), (46, .03)], 26, "root", False), ([(9, -.20), (30, -.17), (54, -.18)], 20, "root", False),
                      ([(176, -.16), (156, -.17), (132, -.10)], 22, "root", True)], slot, kind, k)
    for n in "lr":      # 裤脚一道明线
        u = hem or (0.70 if short else 2.0 if wide else 1.95)
        stroke(g, surf, limb(b, n, "leg"), [(a, u) for a in np.linspace(-176, 176, 13)], 0.0022 * k, slot, kind, "even", keep=lambda P, sg=1 if n == "l" else -1: P[:, 0] * sg - 0.002)
    if short:
        return
    for n, sg in (("l", 1), ("r", -1)):
        q = limb(b, n, "leg")
        if wide:
            rows = [([(26, .10), (24, .7), (20, 2.06)], 40, "pipe", False), ([(-20, .52), (-24, 1.0), (-28, 2.06)], 22, "pipe", True),
                    ([(76, .30), (78, 1.0), (82, 2.06)], 30, "pipe", True), ([(150, .16), (150, 1.0), (152, 2.06)], 36, "pipe", False),
                    ([(-150, .5), (-152, 1.2), (-156, 2.06)], 22, "pipe", True)]
        else:
            rows = [([(-84, .97), (-40, .92), (-4, .80)], 30, "root", True), ([(-84, 1.0), (-44, 1.06), (-10, 1.18)], 27, "root", False),
                    ([(84, 1.0), (50, 1.07), (24, 1.20)], 22, "root", True), ([(80, .93), (52, .87), (34, .76)], 17, "root", False),
                    ([(-130, .97), (-168, .93), (160, .84)], 24, "root", False), ([(130, 1.0), (164, 1.06), (-170, 1.17)], 24, "root", True),
                    ([(-78, 1.70), (-34, 1.80), (6, 1.85)], 22, "root", False), ([(80, 1.78), (36, 1.87), (-4, 1.915)], 24, "root", True),
                    ([(-70, 1.88), (-36, 1.935), (-4, 1.95)], 13, "root", False), ([(130, 1.74), (170, 1.84), (-150, 1.88)], 22, "root", False)]
        keep = lambda P, sg=sg: P[:, 0] * sg - 0.004
        for i, (pts, wd, shape, flip) in enumerate(rows):
            j = 0.018 * np.sin(i * 2.1 + sg * 1.3)
            stroke(g, surf, q, [(a, v + (j if shape != "pipe" else 0)) for a, v in pts], wd * 0.001 * k, slot, kind, shape, flip=flip if sg > 0 else not flip, keep=keep)


def drape(g, surf, slot, top, low, angles, w=14, kind="skirt", k=1.0):
    """从腰上挂下来的管状褶（裙子、长大衣）。top、low 是躯干刻度。"""
    r = around(g.b)
    for i, a in enumerate(angles):
        t = top - 0.10 * (i % 3)
        stroke(g, surf, r, [(a, t), (a * 1.02, (t + low) / 2), (a * 1.05, low)], w * 0.001 * k * (0.7 + 0.5 * ((i * 7) % 5) / 4), slot, kind, "pipe", flip=i % 2 == 0)


def pleats(g, surf, slot, n, top, low, w=11, kind="skirt", k=1.0):
    """百褶裙：每一道褶的背光面，从腰上一个点往下越来越宽。"""
    r = around(g.b)
    for i in range(n):
        a = (i + .5) * 360 / n
        stroke(g, surf, r, [(a, top), (a, (top + low) / 2), (a, low)], w * 0.001 * k * g.b.H / 1.7, slot, kind, "pipe", flip=True, hard=0.0, base=None)


# ---------------------------------------------------------------- 裁片线、明线
def line(g, surf, wrap, pts, slot="ink", kind="top", w=0.0024, paint=PAINT_LINE, keep=None, shape="even", off=0.0026):
    stroke(g, surf, wrap, pts, w * g.b.H / 1.7, slot, kind, shape, paint, keep=keep, off=off)


def armscye(g, surf, slot="top", kind="top", at=-0.13, keep=None):
    """袖窿：袖子接在身子上的那圈缝，前后都到腋下为止。"""
    for n in "lr":
        line(g, surf, limb(g.b, n), [(-14, at + .17), (10, at + .09), (50, at), (100, at - .04), (145, at + .02), (180, at + .15)], slot, kind, 0.0030, keep=keep, shape="leaf")


def hem_stitch(g, surf, v, slot="top", kind="top", keep=None, a0=-178, a1=178):
    """下摆往上一指宽的一道明线。"""
    a = np.linspace(a0, a1, 13)
    line(g, surf, around(g.b), [(q, v) for q in a], slot, kind, 0.0020, PAINT_DARK, keep=keep)


# ---------------------------------------------------------------- 领子
def _radial(b, th, tilt=0.0):
    return np.stack([np.sin(th), np.full_like(th, tilt), np.cos(th)], 1).astype(np.float32)


def neck_ring(b, th, y, gap, under=None):
    """脖子外头 gap 米的一圈点。y 是离领窝（neck_p）多高，可以每个角度不一样。"""
    nk = b.neck()
    if under is not None:
        nk = lambda P, k=nk: np.minimum(k(P), np.maximum(under(P), k(P) - 0.020))      # 最多比脖子宽两厘米，别顺着肩膀摊开
    d = _radial(b, th)
    o = b.neck_p + V(0, 1, 0) * np.broadcast_to(y, th.shape)[:, None].astype(np.float32)
    # 轴跟着脖子往前倾
    ax = unit(b.head_p - b.neck_p)
    o = o + np.outer(np.broadcast_to(y, th.shape), V(ax[0] / ax[1], 0, ax[2] / ax[1])).astype(np.float32)
    p, _ = march(nk, o + d * 0.20, -d)
    return p + d * np.broadcast_to(gap, th.shape)[:, None].astype(np.float32)


def collar(g, solid, slot, stand=0.026, fall=0.046, gap=0.008, open_=0.9, front=0.35, tip=0.16, point=0.72, base=-0.012, kind="spine_neck", thick=0.0045, edge=None, line_=0.9, n=33, spread=0.0, ribs=0, sag=0.28):
    """翻领：领座贴着脖子立起来，翻折线往外一折，领面顺着衣服面躺下去。

    stand 后颈领座多高，front 前头剩几成；fall 领面多宽；gap 离脖子多远（里头穿了几层）；open_ 前头敞多少弧度；
    tip 领尖往前伸多少弧度；point 领尖那儿的领面是后颈的几成（衬衫的尖领大于 1）；edge 给颜色格就压一道边线，给 shade 就压一道本色的暗线（白衬衫的领子全靠它看出边）。"""
    b = g.b
    s = b.H / 1.7
    stand, fall, gap = stand * s, fall * s, gap * s
    th = np.linspace(open_, 2 * np.pi - open_, n)
    back = 0.5 - 0.5 * np.cos((th - open_) / (np.pi - open_) * np.pi)      # 前头 0，后颈 1
    up = stand * (front + (1 - front) * back)
    lo = neck_ring(b, th, base * s - sag * b.hr * (1 - back), gap + 0.004 + spread * (1 - back))
    hi = neck_ring(b, th, base * s + up - sag * b.hr * (1 - back), gap + spread * (1 - back))
    nk = b.neck()
    U = lambda P: smin(solid(P), nk(P) - gap - 0.003, 0.012)
    rows = [lo, (lo + hi) / 2, hi]
    # 翻折线：往外鼓一下，不是一刀
    d = _radial(b, th)
    roll = hi + d * 0.005 + V(0, 0.0035, 0)
    p = roll.astype(np.float32)
    rows.append(p)
    steps = 7
    # 领面越往外沿，前端越往领尖伸
    for k in range(steps):
        m, _ = sdf.grad(U, p, 0.008)
        rad = unit(p * V(1, 0, 1) - (b.neck_p * V(1, 0, 1)))
        t = V(0, -1, 0) - m * (-m[:, 1:2])
        t = unit(t + rad * 0.15)
        near = np.clip(1 - np.minimum(th - open_, 2 * np.pi - open_ - th) / 0.75, 0, 1)[:, None]
        ds = fall / steps * (0.72 + 0.28 * back + (point - 0.72) * near[:, 0] ** 1.3)
        fwd = np.where(th < np.pi, -1, 1)[:, None] * np.stack([np.cos(th), 0 * th, -np.sin(th)], 1) * near * tip * 0.06 * s / steps
        p = p + t * ds[:, None] + fwd
        dd = U(p)
        m, _ = sdf.grad(U, p, 0.008)
        lift = 0.0050 + 0.0016 * (1 - (k + 1) / steps)
        p = (p + m * (lift - dd)[:, None]).astype(np.float32)
        rows.append(p)
    pts = np.array(rows, np.float32)
    g.sheet(pts, slot, kind, thick * s, line_, pat=np.tile(100 + th / (2 * np.pi) * ribs, (len(rows), 1)) if ribs else None)
    if edge:
        rim = np.vstack([pts[4:, 0], pts[-1, 1:-1], pts[4:, -1][::-1]])
        ribbon(g, rim, U, (0.0030 if edge == "shade" else 0.0024) * s, slot if edge == "shade" else edge, kind, 0.0108, PAINT_DARK if edge == "shade" else 0.0)
    return U


def ribbon(g, pts, surf, w, slot, kind, off, paint=0.0):
    """沿一串空间里的点压一条细边。"""
    pts = np.asarray(pts, np.float32)
    n, _ = sdf.grad(surf, pts, 0.006)
    t = unit(np.gradient(pts, axis=0))
    side = unit(np.cross(n, t))
    dd = surf(pts)
    base = pts + n * (off - dd)[:, None]
    v = np.vstack([base + side * w / 2, base - side * w / 2])
    m = len(pts)
    i = np.arange(m - 1)
    f = np.vstack([np.stack([i, i + 1, i + m], 1), np.stack([i + 1, i + m + 1, i + m], 1)])
    nn = np.vstack([n, n])
    fn = np.cross(v[f[:, 1]] - v[f[:, 0]], v[f[:, 2]] - v[f[:, 0]])
    fl = np.sum(fn * nn[f[:, 0]], 1) < 0
    f[fl] = f[fl][:, ::-1]
    g.raw(v, f, nn, slot, kind, 0.0, cav=np.full(len(v), paint, np.float32))


def crew(g, solid, scoop, slot, w=0.013, ribs=40, thick=0.0045, n=41, kind="spine_neck", nape=0.16):
    """圆领 T 恤的罗纹边：找出衣服被 wear.neckline 剪开的那一圈，罗纹就沿着这圈边缝上去，往脖子上收。"""
    from wear import neck_edge
    b = g.b
    k = b.H / 1.7
    under = nape < 0         # 穿在外套里头：后半圈反正看不见，不做，省得从外套后领里顶出来
    th = np.linspace(-1.9, 1.9, n) if under else np.linspace(0, 2 * np.pi, n)
    sn, cs = np.sin(th), np.cos(th)
    d = _radial(b, th)
    rs = np.linspace(0.34, 0.98, 60) * b.hr
    P = np.stack([b.neck_p + d * r + V(0, 1, 0) * (neck_edge(b, scoop, sn, cs, r, nape) - b.neck_p[1])[:, None] for r in rs]).astype(np.float32)
    v = solid(P.reshape(-1, 3)).reshape(len(rs), n)
    inside = v < 0
    last = np.where(inside.any(0), len(rs) - 1 - np.argmax(inside[::-1], 0), 0)      # 最外头那次穿出衣服的地方
    r = rs[last]
    if under:
        pad = np.pad(r, 3, mode="edge")
    else:
        r[-1] = r[0]
        pad = np.concatenate([r[-4:-1], r, r[1:4]])
    r = np.convolve(pad, np.array([1, 2, 3, 4, 3, 2, 1]) / 16, "valid")
    e = b.neck_p + d * r[:, None] + V(0, 1, 0) * (neck_edge(b, scoop, sn, cs, r, nape) - b.neck_p[1])[:, None]
    m = unit(-d * 0.75 + V(0, 0.66, 0) + V(0, 0, 0.0))
    rows = [e - m * 0.004 * k + V(0, 0.0015, 0), e + V(0, 0.004 * k, 0), e + m * w * 0.6 * k + V(0, 0.0035 * k, 0), e + m * w * k]
    g.sheet(np.array(rows, np.float32), slot, kind, thick * k, 0.8, pat=np.tile(100 + th / (2 * np.pi) * ribs, (len(rows), 1)))


def band(g, slot, high=0.018, gap=0.006, base=-0.014, drop=0.35, flare=0.010, ribs=0, thick=0.006, kind="spine_neck", rows=4, line_=0.8, roll=0.0, lean=0.0, n=33, under=None, edge=None):
    """贴着脖子一圈的领口：圆领、高领、立领。high 从领窝起多高；drop 前头比后头低多少（头半径）；flare 底下往外撇多少；
    roll 大于 0：翻下来一层（高领毛衣），是翻下来那层多宽。"""
    b = g.b
    s = b.H / 1.7
    th = np.linspace(0, 2 * np.pi, n)
    fr = 0.5 + 0.5 * np.cos(th)
    out = []
    for u in np.linspace(0, 1, rows):
        y = (base + (high - base) * u) * s - drop * b.hr * fr * (1 - 0.55 * u if high > 0.03 else 1)
        out.append(neck_ring(b, th, y, gap * s + flare * s * (1 - u) ** 2 + lean * s * u, under))
    if roll:
        d = _radial(b, th)
        top = out[-1]
        out.append(top + d * 0.004 * s + V(0, 0.003 * s, 0))
        for u in (0.0, 0.5, 1.0):
            y = high * s - roll * s * u - drop * b.hr * fr * 0.45 - 0.001
            out.append(neck_ring(b, th, y, (gap + 0.0085 + 0.0015 * np.sin(u * np.pi)) * s))
    g.sheet(np.array(out, np.float32), slot, kind, thick * s, line_, pat=np.tile(100 + th / (2 * np.pi) * ribs, (len(out), 1)) if ribs else None)
    if edge:
        ribbon(g, out[-1], lambda P: b.neck()(P) - gap * s, 0.007 * s, edge, kind, thick * s * .5 + 0.0012)
