"""衣服、鞋。每个函数往 Fig 上加几块，尺寸都从 Body 推，换个人自己合身。

衣褶不在这里捏：两档明暗看不出几毫米的起伏，褶子是 folds.py 贴上去的影子片。"""
import numpy as np

from sdf import Loft, V, blob, cone, smax, smin, step, unit


def box(b, x, y0, y1, z=0.30):
    return V(-x, y0, -z), V(x, y1, z)


# ---------------------------------------------------------------- 皮肤
def clean(v):
    """皮肤上不要窝影，只留一整块明暗。"""
    return np.zeros(len(v), np.float32)


def neck_shade(b):
    """下巴落在脖子上的影：一整块，下沿是往前坠的弧。存成斜坡，着色器在 0.45 上切一刀。"""
    y0 = b.head_p[1] - b.hr * 0.42

    def f(v):
        line = y0 - 0.40 * b.hr * np.clip((v[:, 2] - b.neck_p[2]) / (b.hr * 0.4), -1, 1) * 0.6
        return np.clip(0.45 + (v[:, 1] - line) / (b.hr * 0.5), 0, 1).astype(np.float32)
    return f


def skin(g, arms=False, legs=False, chest=False, start=0.34):
    b = g.b
    nk = b.neck()
    f = nk
    if chest:
        tor = b.torso(lambda v: -0.001)
        f = lambda P: smin(nk(P), tor(P), 0.03)
    base = b.y(0.55) if chest else b.neck_p[1] - 0.05 * b.H
    lim = lambda P: np.maximum(f(P), base - P[:, 1])
    w = b.sh_x + 0.02 if chest else b.hr
    g.add(lim, V(-w, base - 0.01, -0.2), V(w, b.head_p[1] + b.hr * 0.45, 0.24), "skin", "neck" if not chest else "torso", 900 if chest else 420, 0.005, line=0.6, cav=neck_shade(b))
    for n in "lr":
        sg = 1 if n == "l" else -1
        h = b.hand_sdf(n)
        o, m = b.J["hand_" + n], b.J["fm_" + n]
        lo, hi = np.minimum(o, m) - b.hand * 0.95, np.maximum(o, m) + b.hand * 0.95
        g.add(h, lo, hi, "skin", "hand_" + n, 1000, b.hand * 0.030, line=0.62, soft=0.004, cav=clean)
        if arms:
            a = b.bare_arm(n, start)
            p, q = b.J["sh_" + n], b.J["hand_" + n]
            g.add(a, np.minimum(p, q) - 0.06, np.maximum(p, q) + 0.06, "skin", "arm_" + n, 420, 0.005, line=0.75, cav=clean)
        if legs:
            a = b.bare_leg(n)
            p, q = b.J["th_" + n], b.J["an_" + n]
            g.add(a, np.minimum(p, q) - 0.10, np.maximum(p, q) + 0.10, "skin", "leg_" + n, 560, 0.006, line=0.85, cav=clean)


# ---------------------------------------------------------------- 上身
def inner(g, slot="inner", ease=0.007, top=1.0, bottom=0.14, pat=None, high=False):
    """外套里头那件。胸口顺着锁骨接到脖子上，不留一道平台；high 是高领（一直包上脖子，外头再套 band），不然按圆领剪开。"""
    b = g.b
    t = b.torso(lambda v: ease)
    nk = b.neck()
    body = lambda P: smin(t(P), nk(P) - 0.0045, 0.028)
    if high:
        shut = lambda P: P[:, 1] - b.neck_p[1] - 0.012 * b.H
    else:
        hole = neckline(b, 0.20, -0.30)
        shut = lambda P: -hole(P)
    f = lambda P: np.maximum(np.maximum(body(P), shut(P)), b.y(bottom) - P[:, 1])
    g.add(f, *box(b, b.sh_x + 0.06, b.y(bottom) - 0.02, b.y(top) + 0.10), slot, "torso", 1100, 0.006, line=0.7, pat=pat)
    b.under = body
    return t


def knit(pitch=0.0125):
    """毛衣的竖罗纹：按绕身子一圈的弧长数道数，着色器在格子边上画细线。"""
    return lambda v: 100 + np.arctan2(v[:, 0], v[:, 2] + 0.06) * 0.13 / pitch


def jacket_solid(b, ease, hem, sleeve, keys=None, shoulder=0.0, k=0.030, shut=False):
    """一件外套的实心体：身子 + 两只袖子。hem 是下摆在躯干上的高度（0 是胯）。
    shut：扣着穿的衬衫、套头衫，布一直接到脖子根，领子才贴得住（孩子的脖子根靠后，一律接上）。"""
    if keys is None and hem < 0.0:
        # 下摆盖过胯：躯干自己在裆那儿收窄，衣服不收
        p = b.hips
        keys = [[b.y(hem - 0.08), p * 1.03, p * 0.82, p * 0.94, 0, -0.004, 2.3], [b.y(0.02), p * 1.02, p * 0.74 + b.belly * 0.4, p * 0.88, 0, -0.004, 2.3]] + b.torso_keys()[3:]
    tor = b.torso(ease, keys)
    b.coat = tor
    arms = [b.arm(n, sleeve) for n in "lr"]
    nk = b.neck()
    # 从颈根斜到肩头的一条：肩线是一道直斜坡，不是两个球
    pads = [cone(V(sg * b.hr * 0.30, b.sh_y + (0.009 if shut and b.girl else 0.020) * b.H, b.sh_z * 1.2), V(sg * b.sh_x * (1.02 + 0.10 * shoulder), b.sh_y - (0.017 - 0.008 * shoulder) * b.H, b.sh_z), 0.022 * b.H, (0.017 + 0.006 * shoulder) * b.H) for sg in (1, -1)]

    def f(P):
        d = np.maximum(tor(P), b.y(hem) - P[:, 1])      # 只裁身子，短外套的袖子还是长的
        arm = np.minimum(arms[0](P), arms[1](P))
        d = smin(d, arm, k)
        for q in pads:
            d = smin(d, q(P), 0.035)
        # 脖子根往后靠，布要把它包住，不然后领底下露一条肉。敞着穿的只包后半圈
        root = np.maximum(nk(P) - 0.007, P[:, 1] - b.neck_p[1] - 0.05 * b.H)
        if not (b.kid or shut):
            root = np.maximum(root, P[:, 2] - b.neck_p[2] + 0.01)
        d = smin(d, root, 0.018)
        return d
    return f


def opening(b, rows, inside=None):
    """前襟敞开的那条口子。rows：[躯干高度, 左边沿 x, 右边沿 x]（米，x 朝 +X）。返回 d < 0 是要割掉的地方。"""
    r = np.array(rows, float)
    r = r[np.argsort(r[:, 0])]

    def f(P):
        v = (P[:, 1] - b.hip_y) / b.T
        a, c = np.interp(v, r[:, 0], r[:, 1]), np.interp(v, r[:, 0], r[:, 2])
        d = np.maximum(a - P[:, 0], P[:, 0] - c)
        return np.maximum(np.maximum(d, -P[:, 2] + 0.0), b.y(r[0, 0]) - P[:, 1])
    return f


def cut(solid, hole, k=0.004):
    return lambda P: smax(solid(P), -hole(P), k)


SLIM = [[-0.06, 1.0], [0.10, 1.50, 1.12], [0.5, 1.38, 1.10], [0.95, 1.22, 1.05], [1.2, 1.22], [1.6, 1.08], [1.93, 0.96]]
LOOSE = [[-0.06, 1.1], [0.10, 1.72, 1.12], [0.5, 1.72, 1.12], [0.95, 1.58, 1.10], [1.3, 1.60, 1.08], [1.7, 1.52], [1.86, 1.42], [1.93, 1.10]]
SHORT = [[-0.06, 1.05], [0.10, 1.66, 1.12], [0.45, 1.80, 1.12], [0.62, 1.86, 1.14]]


def neck_edge(b, scoop, sn, cs, r, nape=0.16):
    """领窝那只漏斗的高度。sn cs 是绕脖子的方向（cs 1 是正前），r 离脖子轴多远，nape 后颈抬多高（穿在里头的压低，别从外套领子里顶出来）。"""
    front, back = np.clip(cs, 0, 1), np.clip(-cs, 0, 1)
    return b.neck_p[1] + b.hr * (-scoop * front - 0.05 * np.abs(sn) + nape * back) + 1.05 * np.maximum(r - b.hr * 0.46, 0)


def neckline(b, scoop, nape=0.16):
    """领窝：绕着脖子斜着削掉一圈（漏斗形），前头比后头多削一点。领线因此是弯的，也不会在肩头留下两个尖。"""
    c = b.neck_p

    def f(P):
        d = P[:, [0, 2]] - c[[0, 2]]
        r = np.maximum(np.linalg.norm(d, axis=1), 1e-4)
        return np.maximum(neck_edge(b, scoop, d[:, 0] / r, d[:, 1] / r, r, nape) - P[:, 1], r - b.hr)
    return f


def top(g, solid, hole=None, hem=-0.2, slot="top", kind="top", tris=3600, res=0.0052, pat=None, line=1.0, scoop=None):
    """scoop：领窝前头比后颈低多少（头半径）。给了就把脖子根那块布剪掉，露出脖子，领子另外接。"""
    b = g.b
    f = cut(solid, hole) if hole else solid
    if scoop is not None:
        neck = neckline(b, scoop)
        f = cut(f, neck)
    x = b.J["hand_l"][0] + 0.06
    return g.add(f, V(-x, min(b.y(hem), b.J['hand_l'][1] - 0.02) - 0.02, -0.26), V(x, b.y(1.12), 0.30), slot, kind, tris, res, pat=pat, line=line)


def cuffs(g, slot, at=1.90, r=1.12, long=0.10, kind="fore_"):
    b = g.b
    for n in "lr":
        o, a = b.arm_axis(n)
        c = b.arm(n, [[at - long, r * 0.98], [at - long * 0.9, r * 1.04], [at + long * 0.1, r * 1.04], [at + long * 0.2, r * 0.96]])
        p = o + a * (b.upper + b.fore * (at - 1))
        g.add(c, p - 0.06, p + 0.06, slot, kind + n, 150, 0.004, line=0.8)


def ring_collar(g, slot, rows, kind="neck", open_=0.0, thick=0.006, n=28, tilt=0.12, tip=0.0, cx=0.0, line=0.9, fade=0.0, ribs=0):
    """绕脖子一圈的领子。rows：[高（米，从领窝起）, 半径倍数（脖子）, 往前挪]；open_ 前面敞开多少弧度；tip 前头两角往下拉多长。"""
    b = g.b
    c = b.neck_p + V(0, 0.004 * b.H, 0.004)
    r0 = b.hr * 0.42
    th = np.linspace(open_, 2 * np.pi - open_, n) if open_ > 0 else np.linspace(0, 2 * np.pi, n)
    pts = []
    back = 0.5 - 0.5 * np.cos(th)
    for j, row in enumerate(rows):
        y, k = row[0], row[1]
        dz = row[2] if len(row) > 2 else 0.0
        front = 0.5 + 0.5 * np.cos(th)
        near = np.clip(1 - np.minimum(th - open_, 2 * np.pi - open_ - th) / 0.55, 0, 1) ** 1.5 if open_ > 0 else 0
        y = y * (1 - fade * near) + (rows[0][0] * fade * near)     # 领子到前头收低，和翻领接上
        k = k + (rows[0][1] - k) * fade * near * 0.6
        if open_ > 0.5 and j >= 2:
            # 翻领的外沿在后颈往下贴着背，不往外支
            k = k * (1 - 0.20 * back)
            y = y - (0.004 if j == 2 else 0.016) * back
        drop = -tilt * r0 * front * 1.6 - tip * near * (row[3] if len(row) > 3 else 0)
        pts.append(np.stack([np.sin(th) * r0 * k + cx, np.zeros_like(th) + y + drop, np.cos(th) * r0 * k * 0.94 + dz], 1) + c)
    # ribs：罗纹领，竖着多少道
    g.sheet(np.array(pts), slot, kind, thick, line, pat=np.tile(100 + th / (2 * np.pi) * ribs, (len(rows), 1)) if ribs else None)


def lapel(g, solid, pts, slot, both=True, off=0.004, thick=0.005, edge=None, kind="top"):
    """翻领：左襟一片（x > 0），默认照着翻一片到右边。"""
    p = np.asarray(pts, np.float32)
    g.panel(solid, p, slot, kind, off, thick, edge=edge, step=0.012)
    if both:
        g.panel(solid, p * V(-1, 1), slot, kind, off, thick, edge=edge, step=0.012)


def buttons(g, solid, pts, r=0.006, slot="metal", kind="top"):
    a = np.linspace(0, 2 * np.pi, 9)[:-1]
    for x, y in pts:
        g.panel(solid, np.stack([x + np.cos(a) * r, y + np.sin(a) * r], 1), slot, kind, 0.001, 0.003, step=0.02, line=0.35)


# ---------------------------------------------------------------- 下身
def trousers(g, prof, slot="bottom", top_=0.30, tris=2600, ease=0.011, cuff=None, res=0.0055):
    b = g.b
    pel = b.torso(lambda v: ease)
    legs = {n: b.leg(n, prof) for n in "lr"}

    def f(P):
        a, c = legs["l"](P), legs["r"](P)
        d = smin(a, c, 0.012)
        p = np.maximum(pel(P), P[:, 1] - b.y(top_))
        d = smin(d, np.maximum(p, b.y(-0.24) - P[:, 1]), 0.028)
        return np.maximum(d, P[:, 1] - b.y(top_))
    x = b.J["an_l"][0] + b.leg_r * 2.6
    g.add(f, V(-max(x, b.hips + 0.05), b.ankle * 0.3, -0.24), V(max(x, b.hips + 0.05), b.y(top_) + 0.02, 0.26), slot, "bottom", tris, res)
    return f


# 裤腿：每行 [沿腿的比例（1 是膝、2 是踝）, 半宽倍数, 前深, 后深, 往前挪]。大腿根的外沿不能比胯宽
TAPER = [[-0.05, 1.10, 1.3, 1.4], [0.12, 1.26, 1.32, 1.50], [0.5, 1.26, 1.18, 1.18], [0.95, 1.10, 1.10, 1.04], [1.3, 1.02, 0.98, 1.18], [1.7, 0.88, 1.02, 1.12], [1.98, 0.82, 1.18, 1.12], [2.06, 0.80, 1.40, 1.10]]
STRAIGHT = [[-0.05, 1.10, 1.3, 1.4], [0.12, 1.30, 1.30, 1.48], [0.5, 1.36, 1.14, 1.16], [0.95, 1.26, 1.08, 1.04], [1.4, 1.24, 1.02, 1.12], [1.8, 1.22, 1.08, 1.10], [2.08, 1.20, 1.36, 1.06]]
WIDE = [[-0.05, 1.10, 1.3, 1.4], [0.12, 1.34, 1.32, 1.48], [0.5, 1.48, 1.18, 1.18], [1.0, 1.62, 1.12, 1.10], [1.5, 1.86, 1.08, 1.10], [2.10, 2.16, 1.14, 1.06]]
BAGGY = [[-0.05, 1.12, 1.35, 1.45], [0.12, 1.36, 1.34, 1.50], [0.5, 1.50, 1.18, 1.18], [0.95, 1.44, 1.12, 1.06], [1.4, 1.42, 1.06, 1.16], [1.80, 1.40, 1.12, 1.12], [1.93, 1.24, 1.16, 1.12], [2.02, 0.90, 1.2, 1.1]]
SHORTS = [[-0.05, 1.12, 1.35, 1.45], [0.12, 1.36, 1.34, 1.48], [0.5, 1.56, 1.18, 1.16], [0.76, 1.66, 1.14, 1.12]]


def skirt(g, length, flare, slot="bottom", pleats=0, depth=0.0, waist=0.34, tris=2400, front=1.0, res=0.006, ease=0.012, kind="skirt"):
    """裙子：腰到 length（米，从胯往下）。pleats 几道褶，depth 褶多深。"""
    b = g.b
    p, w, d = b.hips, b.waist, b.depth
    keys = [[b.y(waist), w + ease, w * 0.80 * d / 0.66 + ease, w * 0.80 * d / 0.66 + ease, 0, 0, 2.2],
            [b.y(0.05), p * 1.04 + ease, p * 0.80 + ease, p * 0.92 + ease, 0, 0, 2.2]]
    for u in (0.35, 0.7, 1.0):
        k = 1 + (flare - 1) * u ** 0.9
        keys.append([b.hip_y - length * u, (p * 1.06 + ease) * k, (p * 0.90 + ease) * k * front, (p * 1.0 + ease) * k, 0, 0, 2.05])
    lf = Loft(keys, rnd=0.003)

    def f(P):
        dd = lf(P)
        if pleats:
            th = np.arctan2(P[:, 0], P[:, 2])
            s = (th * pleats / (2 * np.pi)) % 1.0
            saw = np.where(s < 0.82, s / 0.82, (1 - s) / 0.18)
            amt = step(b.y(waist - 0.06), b.y(0.0), P[:, 1]) * -1 + 1
            dd = dd + depth * (1 - saw) * (0.25 + 0.75 * amt) * (P[:, 1] < b.y(waist - 0.03))
        return dd
    x = keys[-1][1] + 0.03
    g.add(f, V(-x, b.hip_y - length - 0.02, -x), V(x, b.y(waist) + 0.02, x), slot, kind, tris, res)
    return f


def belt(g, slot="leather", at=0.29, ease=0.013, wide=0.028, buckle="metal"):
    b = g.b
    t = b.torso(lambda v: ease)
    f = lambda P: np.maximum(np.maximum(t(P), P[:, 1] - b.y(at) - wide / 2), b.y(at) - wide / 2 - P[:, 1])
    g.add(f, *box(b, b.hips + 0.04, b.y(at) - wide, b.y(at) + wide), slot, "torso", 420, 0.005, line=0.6)
    if buckle:
        h = wide * 0.62
        y = b.y(at)
        g.panel(t, [[-h * 1.1, y - h], [h * 1.1, y - h], [h * 1.1, y + h], [-h * 1.1, y + h]], buckle, "torso", 0.001, 0.004, line=0.5)
        g.panel(t, [[-h * 0.6, y - h * 0.5], [h * 0.6, y - h * 0.5], [h * 0.6, y + h * 0.5], [-h * 0.6, y + h * 0.5]], "ink", "torso", 0.005, 0.0015, line=0.0)


# ---------------------------------------------------------------- 鞋
def shoes(g, style="sneaker", slot="shoes", sole="sole", lace="paper", stripe="accent"):
    b = g.b
    F, H = b.foot, b.H
    heel = {"heel": 0.032, "boot": 0.022, "leather": 0.014, "cloth": 0.007}.get(style, 0.014) * H / 1.7
    thick = {"sneaker": 0.024, "cloth": 0.009, "leather": 0.010, "boot": 0.014, "heel": 0.007, "mary": 0.010}[style] * H / 1.7
    slim = {"sneaker": 1.10, "cloth": 0.96, "leather": 0.96, "boot": 1.02, "heel": 0.86, "mary": 0.98}[style] * (0.94 if b.girl else 1.0) * (1.12 if b.kid else 1.0)
    toe = {"sneaker": 1.0, "leather": 1.05, "heel": 1.05}.get(style, 1.0)
    for n in "lr":
        a = b.J["an_" + n]
        sg = 1 if n == "l" else -1
        o = V(a[0], 0, 0)
        top = b.ankle * (1.18 if style in ("sneaker", "boot") else 0.80 if style in ("heel", "mary", "cloth") else 0.98)
        z0, z1 = -0.27 * F, 0.73 * F * toe
        L = z1 - z0

        def lift(z):
            u = np.clip((z - z0) / L, 0, 1)
            return heel * (1 - step(0.28, 0.62, u))

        blunt = {"heel": 0.112, "leather": 0.125}.get(style, 0.142)

        def plan(e):
            return [[z0, 0.05 * F, 0.05 * F], [z0 + 0.05 * L, 0.115 * F, 0.115 * F], [z0 + 0.20 * L, 0.138 * F, 0.138 * F], [z0 + 0.45 * L, 0.140 * F, 0.140 * F],
                    [z0 + 0.70 * L, 0.178 * F, 0.178 * F], [z0 + 0.86 * L, 0.168 * F, 0.168 * F], [z0 + 0.94 * L, blunt * F, 0], [z0 + 0.98 * L, blunt * 0.72 * F, 0], [z1, blunt * 0.36 * F, 0]]      # 鞋头是圆的，不收成尖
        base = np.array(plan(0))
        wz = np.array(base[:, 0])
        ww = base[:, 1] * slim
        hump = {"sneaker": [0.60, 1.0, 1.0, 0.86, 0.50, 0.46, 0.42, 0.36, 0.24], "leather": [0.7, 1.0, 1.0, 0.80, 0.44, 0.38, 0.34, 0.28, 0.18]}.get(style, [0.7, 1.0, 1.0, 0.80, 0.44, 0.40, 0.36, 0.30, 0.20])

        def upper(P, zz=wz, w_=ww, hh=np.array(hump) * top, o=o, sg=sg):
            q = P - o
            z = q[:, 2]
            w = np.interp(z, zz, w_)
            h = np.interp(z, zz, hh)
            bend = sg * 0.012 * F * np.sin(np.clip((z - z0) / L, 0, 1) * 3.0)
            y = q[:, 1] - lift(z)
            k = ((np.abs(q[:, 0] - bend) / np.maximum(w, 1e-4)) ** 2.3 + (np.maximum(y, 0) / np.maximum(h, 1e-4)) ** 2.3) ** (1 / 2.3)
            r = np.sqrt((q[:, 0] - bend) ** 2 + np.maximum(y, 0) ** 2)
            d = r * (1 - 1 / np.maximum(k, 1e-3))
            d = np.where(k < 1e-3, -w, d)
            return np.maximum(np.maximum(d, -y), np.maximum(z0 - z, z - z1))

        def slab(P, zz=wz, w_=ww * 1.05, o=o, sg=sg):
            q = P - o
            z = q[:, 2]
            w = np.interp(z, zz, w_)
            bend = sg * 0.012 * F * np.sin(np.clip((z - z0) / L, 0, 1) * 3.0)
            y = q[:, 1]
            up = lift(z) + thick
            lo = lift(z) if style == "heel" else 0 * z
            if style == "heel":
                lo = np.where(z < z0 + 0.20 * L, 0, lo)
            return np.maximum(np.maximum(np.abs(q[:, 0] - bend) - w, np.maximum(y - up, lo - y)), np.maximum(z0 - z, z - z1))
        up2 = lambda P: smax(upper(P), -slab(P) - 0.002, 0.004) if style != "x" else upper(P)
        lo, hi = V(o[0] - 0.09, -0.01, z0 - 0.02), V(o[0] + 0.09, top + heel + 0.02, z1 + 0.02)
        g.add(upper, lo, hi, slot, "foot_" + n, 700, 0.0042, line=0.9)
        g.add(slab, lo, V(hi[0], heel + thick + 0.015, hi[2]), sole, "foot_" + n, 520, 0.0042, line=0.9)
        down = (V(o[0], 0, 0), V(1, 0, 0), V(0, 0, 1), V(0, -1, 0))
        k = H / 1.7
        if style == "sneaker":
            # 胶边上一道色、鞋头的胶盖、鞋舌两边的襟、鞋带
            for out in (1, -1):
                side = (V(o[0], 0, 0), V(0, 0, 1), V(0, 1, 0), V(-out, 0, 0))
                g.seam(slab, [[z0 + L * 0.10, thick * 0.62], [z0 + L * 0.88, thick * 0.62]], 0.0045 * k, stripe, "foot_" + n, 0.0012, side)
                g.seam(upper, [[out * 0.026 * k, z0 + L * 0.34], [out * 0.024 * k, z0 + L * 0.66], [out * 0.012 * k, z0 + L * 0.735]], 0.0026 * k, "ink", "foot_" + n, 0.0016, down, step=0.008)
            a = np.linspace(-1, 1, 9)
            g.seam(upper, np.stack([a * 0.048 * k, z0 + L * (0.82 - 0.050 * a ** 2)], 1), 0.0028 * k, "ink", "foot_" + n, 0.0016, down, step=0.008)
            if lace:
                for i in range(4):
                    z = z0 + L * (0.40 + 0.080 * i)
                    g.seam(upper, [[-0.021 * k, z - 0.003], [0.021 * k, z + 0.004]], 0.0062 * k, lace, "foot_" + n, 0.0030, down, step=0.008)
        if style == "leather":
            # 横包头一道，鞋带三道
            a = np.linspace(-1, 1, 9)
            g.seam(upper, np.stack([a * 0.044 * k, z0 + L * (0.80 - 0.035 * a ** 2)], 1), 0.0026 * k, "ink", "foot_" + n, 0.0016, down, step=0.008)
            for i in range(3):
                z = z0 + L * (0.44 + 0.065 * i)
                g.seam(upper, [[-0.016 * k, z], [0.016 * k, z]], 0.0036 * k, "ink", "foot_" + n, 0.0022, down, step=0.008)
        if style == "cloth":
            # 布鞋的松紧口
            for out in (1, -1):
                g.seam(upper, [[out * 0.030 * k, z0 + L * 0.40], [out * 0.010 * k, z0 + L * 0.56]], 0.0030 * k, "paper", "foot_" + n, 0.0016, down, step=0.008)
        if style == "mary":
            fr = (V(o[0], 0, 0), V(1, 0, 0), V(0, 0, 1), V(0, -1, 0))
            z = z0 + L * 0.46
            g.seam(upper, [[-0.03, z], [0.03, z]], 0.012 * H / 1.7, slot, "foot_" + n, 0.004, fr, step=0.008)
        if style in ("boot",):
            ax0, ax = b.leg_axis(n)
            sh = b.leg(n, [[1.62, 0.98, 1.05, 1.05], [1.64, 1.03, 1.05, 1.05], [1.85, 0.96, 1.08, 1.05], [2.06, 0.95, 1.2, 1.1]])
            p = b.J["an_" + n]
            g.add(sh, p - V(0.09, 0.03, 0.09), p + V(0.09, b.shin * 0.42, 0.09), slot, "leg_" + n, 300, 0.005, line=0.9)


def socks(g, high=1.25, slot="socks", fat=1.06):
    b = g.b
    for n in "lr":
        prof = [[y, r * fat, *rest] for y, r, *rest in [[high, 0.84, 0.82, 1.20], [1.28 if high < 1.28 else high + 0.02, 0.85, 0.80, 1.20], [1.6, 0.67, 0.86, 1.05], [1.9, 0.46, 0.95, 1.05], [2.05, 0.46, 1.0, 1.05]]
                if y >= high]
        lf = b.leg(n, prof)
        p, q = b.J["an_" + n], b.J["kn_" + n]
        g.add(lf, np.minimum(p, q) - 0.07, np.maximum(p, q) + 0.07, slot, "leg_" + n, 420, 0.005, line=0.85)
        # 袜口一圈，比袜筒厚，盖住和腿相接的边
        r = float(np.interp(high, [q[0] for q in prof], [q[1] for q in prof])) + (0.13 if high < 1.3 else 0.05)
        d = np.interp(high, [q[0] for q in prof], [q[2] for q in prof]), np.interp(high, [q[0] for q in prof], [q[3] for q in prof])
        cuff = b.leg(n, [[high - 0.05, r * 0.98, *d], [high - 0.04, r + 0.03, *d], [high + 0.05, r + 0.03, *d], [high + 0.06, r * 0.98, *d]])
        o, a = b.leg_axis(n)
        c = o + a * (b.thigh + (high - 1) * b.shin)
        g.add(cuff, c - 0.075, c + 0.075, slot, "leg_" + n, 260, 0.004, line=0.8)


# ---------------------------------------------------------------- 零碎
def tube(g, pts, r, slot, kind, sides=6, line=0.5, closed=False):
    """一根弯管：眼镜框、提手。"""
    p = np.asarray(pts, np.float32)
    if closed:
        tg = np.roll(p, -1, 0) - np.roll(p, 1, 0)
    else:
        tg = np.gradient(p, axis=0)
    tg = unit(tg)
    ref = V(0.13, 0.31, 0.94)
    a = unit(np.cross(tg, ref))
    b = np.cross(tg, a)
    th = np.linspace(0, 2 * np.pi, sides, endpoint=False)
    n = np.stack([a * np.cos(q) + b * np.sin(q) for q in th], 1)
    v = p[:, None] + n * r
    N = len(p)
    i = np.arange(N if closed else N - 1)[:, None] * sides + np.arange(sides)[None]
    i2 = ((np.arange(N if closed else N - 1) + 1) % N)[:, None] * sides + np.arange(sides)[None]
    j = np.roll(i, -1, 1)
    j2 = np.roll(i2, -1, 1)
    q = np.stack([i, j, j2, i2], -1).reshape(-1, 4)
    f = np.vstack([q[:, [0, 1, 2]], q[:, [0, 2, 3]]])
    vv, nn = v.reshape(-1, 3), n.reshape(-1, 3)
    fn = np.cross(vv[f[:, 1]] - vv[f[:, 0]], vv[f[:, 2]] - vv[f[:, 0]])
    if np.sum(fn * nn[f[:, 0]]) < 0:
        f = f[:, ::-1]
    g.raw(vv, f, nn, slot, kind, line)


def on_head(g, f, lo, hi, slot, tris=500, res=0.03, line=0.9):
    """头上的东西（帽子、发卡、蝴蝶结），f 用头的单位。"""
    c, r = g.b.head_c, g.b.hr
    g.add(lambda P: f((P - c) / r) * r, c + V(*lo) * r, c + V(*hi) * r, slot, "head", tris, res * r, line=line, solid=False)


def glasses(g, slot="ink", w=.255, h=.19, y=-.14, gap=.37, z=.99, round_=2.6):
    c, r = g.b.head_c, g.b.hr
    th = np.linspace(0, 2 * np.pi, 21)[:-1]
    for s in (1, -1):
        x = s * gap + np.sign(np.cos(th)) * np.abs(np.cos(th)) ** (2 / round_) * w
        yy = y + np.sign(np.sin(th)) * np.abs(np.sin(th)) ** (2 / round_) * h
        zz = z - np.abs(x) ** 2 * .38
        tube(g, c + np.stack([x, yy, zz], 1) * r, .021 * r, slot, "head", closed=True, line=0.3)
        tube(g, c + np.array([[s * (gap + w), y + .05, z - (gap + w) ** 2 * .38], [s * .80, y + .06, .45], [s * .885, y + .04, .0]]) * r, .018 * r, slot, "head", line=0.3)
    tube(g, c + np.array([[-(gap - w), y + .03, z - .01], [0, y + .06, z + .01], [gap - w, y + .03, z - .01]]) * r, .02 * r, slot, "head", line=0.3)


def flat_cap(g, slot="trim"):
    """前进帽：扁的，前头压低，一条短帽檐。"""
    crown = blob(V(0, .70, .05), V(1.06, .42, 1.14))
    band = Loft([(.30, .93, .98, 1.02), (.62, .95, 1.0, 1.04)], rnd=.02)
    brim = blob(V(0, .40, .98), V(.60, .055, .34))

    def f(P):
        q = P.copy()
        q[:, 1] = P[:, 1] + .20 * step(-.2, 1.1, P[:, 2]) - .10 * step(.2, 1.2, -P[:, 2])
        d = smin(crown(q), np.maximum(band(q), .30 - q[:, 1]), .10)
        return smin(d, brim(q), .05)
    on_head(g, f, (-1.2, -.1, -1.3), (1.2, 1.2, 1.6), slot, 900, .036)


def clip(g, az=62, el=30, slot="accent"):
    """阿蘅从小戴到老的那枚梅红发卡：两道斜杠。"""
    from head import at
    c, r = g.b.head_c, g.b.hr
    for k in (0, 1):
        a, b = at(az - 9 + k * 8, el + 12, 1.21), at(az + 5 + k * 8, el - 8, 1.215)
        tube(g, c + np.array([a, (a + b) / 2 * 1.03, b]) * r, .040 * r, slot, "head", 6, line=0.5)


def bow(g, o, size, slot="accent", tilt=0.0):
    """头绳上的蝴蝶结。o 用头的单位。"""
    o = V(*o)
    c, s = np.cos(tilt), np.sin(tilt)
    ux, uy = V(c, s, 0), V(-s, c, 0)
    w = [cone(o + ux * .02 * k, o + ux * size * k + uy * size * .25, .03, size * .42) for k in (1, -1)]
    knot = blob(o + V(0, 0, .02), V(.07, .07, .07))
    f = lambda P: np.minimum(smax(np.minimum(w[0](P), w[1](P)), np.abs((P - o) @ V(0, 0, 1)) - .055, .03), knot(P))
    m = size * 1.7
    on_head(g, f, tuple(o - m), tuple(o + m), slot, 260, .03, line=0.7)


def scarf(g, slot="accent", fat=1.0, ends=True, solid=None):
    """围脖子一圈，前头垂一截。"""
    b = g.b
    c = b.neck_p + V(0, 0.012 * b.H, 0.006 * b.H)
    R = b.hr * 0.62
    r = b.hr * 0.24 * fat

    def ring(P):
        q = P - c
        q = q - V(0, 1, 0) * (-(q[:, 2:3]) * 0.20)
        k = np.sqrt((q[:, 0] / 1.06) ** 2 + q[:, 2] ** 2)
        wob = 0.10 * r * np.sin(np.arctan2(q[:, 0], q[:, 2]) * 5)
        return np.sqrt((k - R) ** 2 + (q[:, 1] * 0.72) ** 2) - r - wob
    g.add(ring, c - b.hr * 1.15, c + b.hr * 1.15, slot, "spine_neck", 700, 0.0058)
    if ends and solid:
        x = 0.030 * b.H
        w = 0.020 * b.H
        g.panel(solid, [[x - w, b.y(1.02)], [x + w * .8, b.y(1.02)], [x + w * 1.4, b.y(0.42)], [x - w * .8, b.y(0.40)]], slot, "torso", 0.006, 0.008)
        for i in range(4):
            q = x - w * .6 + i * w * .62
            g.seam(solid, [[q, b.y(0.41)], [q + .002, b.y(0.36)]], 0.004, slot, "torso", 0.010)


def side_frame(b, n, limb="arm"):
    """往胳膊、腿的外侧面投：平面坐标是 (前后, 沿肢体往下)。"""
    sg = 1 if n == "l" else -1
    if limb == "arm":
        o, a = b.arm_axis(n)
        out = V(np.cos(0.62) * sg, np.sin(0.62), 0)
    else:
        o, a = b.leg_axis(n)
        out = V(sg, 0, 0)
    return (o, V(0, 0, 1), a, -out)
