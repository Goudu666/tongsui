"""给做好的衣服再加一遍细活：褶、叠层的影子、收边、把贴图撑满。只动贴图和贴图坐标，网格一个点不多。

python3 tools/art/figures/detail.py 名字... [--out 目录] [--side 边长] [--src 旧文件目录]
  名字照 client/art3d/humans/<名字>_wear.glb 写。不给 --out 就写回原处。一身只能做一遍（褶会叠成两层）：
  做完的贴图在 detail.json 里记着指纹，认出来就不做。要重做，先拿没做过的那份，用 --src 指过去。衣服重新烘过，指纹对不上，照常做。

为什么不在 bake.py 里做：那边要完整的底模和布料模拟，这边拿进了游戏的文件就能改，九十身衣服一起补。

贴图里一件衣服是一个方框（bake.py 的 pack），行往下、列绕一圈，所以布面上每个像素在身上哪儿、离边多远都算得出来。
褶照受力点长（腋下、腰、肘窝、裆、膝窝、脚面），一边硬一边软，两头收尖，左右不一样；每处挑一道重的，别的让着它。
"""
import argparse
import json
import os
import struct
import sys
import zlib

import numpy as np
from PIL import Image
from scipy.ndimage import distance_transform_edt, gaussian_filter, map_coordinates, maximum_filter1d
from scipy.sparse import coo_matrix
from scipy.sparse.csgraph import connected_components
from scipy.spatial import cKDTree

HERE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..", "..", "client", "art3d", "humans")
DONE = os.path.join(os.path.dirname(os.path.abspath(__file__)), "detail.json")
SLOTS = ["skin", "top", "inner", "bottom", "shoes", "sole", "accent", "ink", "paper", "metal", "trim", "leather", "stripe", "socks", "extra", "extra2"]
PAD = 5


class Glb:
    """只改已有的数组，不增不减：直接在字节里改。"""
    KIND = {5126: np.float32, 5123: np.uint16, 5125: np.uint32, 5121: np.uint8}
    WIDE = {"SCALAR": 1, "VEC2": 2, "VEC3": 3, "VEC4": 4, "MAT4": 16}

    def __init__(s, path):
        with open(path, "rb") as f:
            s.raw = bytearray(f.read())
        size = struct.unpack_from("<I", s.raw, 12)[0]
        s.doc, s.base = json.loads(bytes(s.raw[20:20 + size])), 28 + size

    def get(s, i):
        a = s.doc["accessors"][i]
        v = s.doc["bufferViews"][a["bufferView"]]
        n = s.WIDE[a["type"]]
        return np.frombuffer(s.raw, s.KIND[a["componentType"]], a["count"] * n, s.base + v.get("byteOffset", 0) + a.get("byteOffset", 0)).reshape(-1, n)

    def mesh(s, name):
        p = next(m for m in s.doc["meshes"] if m["name"] == name)["primitives"][0]
        return dict({k: s.get(i) for k, i in p["attributes"].items()}, t=s.get(p["indices"]).reshape(-1, 3))

    def bones(s):
        skin = s.doc["skins"][0]
        names = [s.doc["nodes"][n]["name"] for n in skin["joints"]]
        inv = s.get(skin["inverseBindMatrices"]).reshape(-1, 4, 4).transpose(0, 2, 1)
        return names, {n: np.linalg.inv(m)[:3, 3] for n, m in zip(names, inv)}


def unit(v):
    return v / (np.linalg.norm(v, axis=-1, keepdims=True) + 1e-12)


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


# ---------- 拆成一件件

def charts(m, names, J, side):
    uv, t, P = m["TEXCOORD_0"], m["t"], m["POSITION"]
    key = np.unique((uv * 65536).round().astype(np.int64), axis=0, return_inverse=True)[1].ravel()
    e = np.concatenate([t[:, [0, 1]], t[:, [1, 2]]])
    k = key.max() + 1
    lab = connected_components(coo_matrix((np.ones(len(e)), (key[e[:, 0]], key[e[:, 1]])), (k, k)), False)[1][key]
    tall = J["head"][1] + .12 * J["head"][1]
    arm = np.array([n[:2] in ("sh", "sb", "el", "eb", "tw", "ha") for n in names])
    leg = np.array([n[:2] in ("th", "hb", "kn", "kb", "an", "ft") and not n.startswith("thumb") for n in names])
    left = np.array([n.endswith("_l") for n in names])
    out = []
    for c in range(lab.max() + 1):
        i = np.flatnonzero(lab == c)
        u, p = uv[i] * side, P[i]
        w = np.zeros(len(names))
        np.add.at(w, m["JOINTS_0"][i].ravel().astype(int), m["WEIGHTS_0"][i].ravel())
        w /= w.sum()
        q = dict(i=i, t=t[lab[t[:, 0]] == c], lo=u.min(0) - .5, hi=u.max(0) + .5, slot=SLOTS[int(np.median(m["COLOR_0"][i, 0]) * 16)], sg=1 if w[left].sum() > .5 else -1)
        high, wide = np.ptp(p[:, 1]) / tall, np.ptp(p[:, 0]) / tall
        tube = high > .09 and min(np.ptp(u, axis=0)) > 25
        q["kind"] = "bit"
        if q["slot"] in ("shoes", "sole", "ink", "metal", "paper", "leather"):
            pass
        elif w[arm].sum() > .5 and tube:
            q["kind"] = "arm"
        elif p[:, 1].max() < J["spine"][1] + .08 * tall and p[:, 1].min() < J["hips"][1] - .09 * tall and wide > .17 and high > .10 and p[:, 0].min() < 0 < p[:, 0].max():
            q["kind"] = "skirt"
        elif max(w[leg & left].sum(), w[leg & ~left].sum()) > .45 and high > .18 and abs(p[:, 0].mean()) > .012 * tall:
            q["kind"] = "leg"
        elif high > .20 and wide > .11 and p[:, 0].min() < 0 < p[:, 0].max():
            q["kind"] = "body"
        elif high < .10 and abs(p[:, 1].mean() - J["neck"][1]) < .06 * tall and wide > .08:
            q["kind"] = "collar"
        out.append(q)
    return out


def raster(q, side, w, h, m):
    """这一件的位置、法线铺成一张 h × w 的图。盖住没留面的地方拿最近的补。"""
    uv = (m["TEXCOORD_0"] * side - q["lo"]) / (q["hi"] - q["lo"]) * [w, h] - .5
    img = np.zeros((h, w, 6), np.float32)
    hit = np.zeros((h, w), bool)
    val = np.concatenate([m["POSITION"], m["NORMAL"]], 1)
    for tri in q["t"]:
        a = uv[tri]
        x0, y0 = np.maximum(np.floor(a.min(0)).astype(int), 0)
        x1, y1 = np.ceil(a.max(0)).astype(int) + 1
        x1, y1 = min(x1, w), min(y1, h)
        if x1 <= x0 or y1 <= y0:
            continue
        d = (a[1, 0] - a[0, 0]) * (a[2, 1] - a[0, 1]) - (a[2, 0] - a[0, 0]) * (a[1, 1] - a[0, 1])
        if abs(d) < 1e-9:
            continue
        y, x = np.mgrid[y0:y1, x0:x1]
        b = ((x - a[0, 0]) * (a[2, 1] - a[0, 1]) - (a[2, 0] - a[0, 0]) * (y - a[0, 1])) / d
        c = ((a[1, 0] - a[0, 0]) * (y - a[0, 1]) - (x - a[0, 0]) * (a[1, 1] - a[0, 1])) / d
        on = (b > -.02) & (c > -.02) & (b + c < 1.02)
        v = val[tri]
        img[y0:y1, x0:x1][on] = (v[0] + b[..., None] * (v[1] - v[0]) + c[..., None] * (v[2] - v[0]))[on]
        hit[y0:y1, x0:x1] |= on
    if not hit.all():
        near = distance_transform_edt(~hit, return_distances=False, return_indices=True)
        img = img[near[0], near[1]]
    return img[..., :3], unit(img[..., 3:]), hit


# ---------- 褶

class Cloth:
    """布面上的坐标：绕着量了多少度（0 正前，90 他的左边），竖着在多高；一度合多少米也带着。"""

    def __init__(s, q, P, N, J, rng):
        s.q, s.P, s.N, s.J, s.rng = q, P, N, J, rng
        h, w = P.shape[:2]
        step = np.linalg.norm(np.diff(P, axis=1), axis=-1)
        arc = np.concatenate([np.zeros((h, 1)), np.cumsum(step, 1)], 1)
        s.round = gaussian_filter(arc[:, -1], 3)[:, None]
        C = P.mean(1, keepdims=True)
        d = P - C
        ang = np.degrees(np.arctan2(d[..., 0], d[..., 2]))
        mid = P[h // 4:h * 3 // 4]
        front = np.argmin(np.abs(ang[h // 4:h * 3 // 4]), axis=1) if len(mid) else np.zeros(1, int)
        z = int(np.median(front))
        way = 1 if np.median(np.sin(np.radians(ang[h // 4:h * 3 // 4, (z + w // 4) % w]))) > 0 else -1
        s.th = way * (arc - arc[:, z:z + 1]) / s.round * 360
        s.th = (s.th + 180) % 360 - 180
        s.y = P[..., 1]
        s.z = np.zeros((h, w), np.float32)
        s.dark = np.zeros((h, w), np.float32)
        s.size = float(J["head"][1] / 1.55)      # 大人是 1

    def along(s, a, b, c=None):
        """胳膊、腿：高度换成沿着骨头量，肘（膝）是 1，腕（踝）是 2。"""
        u = ((s.P - a) @ (b - a)) / ((b - a) @ (b - a))
        if c is not None:
            v = ((s.P - b) @ (c - b)) / ((c - b) @ (c - b))
            u = np.where(u > 1, 1 + np.maximum(v, 0), u)
        s.u, s.a, s.b, s.c = u, a, b, c

    def stroke(s, pts, w, deep, limb=False, shape="leaf"):
        """pts：[(度, 高)...]，w 宽（米），deep 鼓多高（米）。影子落在走向的右手边；硬边在中线上。"""
        pts = np.array(pts, float)
        pts[:, 0] = np.unwrap(pts[:, 0], period=360)      # 从 178 度到 -148 度是绕过后头的一小段，不是绕一整圈
        k = np.linspace(0, len(pts) - 1, 26)
        i = np.minimum(k.astype(int), len(pts) - 2)
        f = (k - i)[:, None]
        g = lambda j: pts[np.clip(j, 0, len(pts) - 1)]
        q = .5 * (2 * g(i) + (g(i + 1) - g(i - 1)) * f + (2 * g(i - 1) - 5 * g(i) + 4 * g(i + 1) - g(i + 2)) * f ** 2 + (3 * g(i) - g(i - 1) - 3 * g(i + 1) + g(i + 2)) * f ** 3)
        w = w * s.size
        deep = deep * s.size
        deg = s.round / 360
        long = np.linalg.norm(s.b - s.a) if limb else 1.0
        Y = s.u if limb else s.y
        best = np.full(Y.shape, 1e9)
        side, at = np.zeros(Y.shape), np.zeros(Y.shape)
        box = (Y > q[:, 1].min() - 3 * w / long) & (Y < q[:, 1].max() + 3 * w / long)
        r = np.flatnonzero(box.any(1))
        if len(r) == 0:
            return
        r = slice(r[0], r[-1] + 1)
        m = float(np.median(deg[r]))
        kx, ky = m, long * (-1 if limb else 1)
        for n in range(len(q) - 1):      # 离每一小段多远：只量到点上，影子会断成一串珠子
            dx = ((s.th[r] - q[n, 0] + 180) % 360 - 180) * deg[r]
            dy = (Y[r] - q[n, 1]) * ky
            tx, ty = (q[n + 1, 0] - q[n, 0]) * kx, (q[n + 1, 1] - q[n, 1]) * ky
            l2 = tx * tx + ty * ty + 1e-12
            f = np.clip((dx * tx + dy * ty) / l2, 0, 1)
            d = (dx - f * tx) ** 2 + (dy - f * ty) ** 2
            on = d < best[r]
            best[r] = np.where(on, d, best[r])
            side[r] = np.where(on, dx * ty - dy * tx, side[r])
            at[r] = np.where(on, (n + f) / (len(q) - 1), at[r])
        rim = np.sqrt(best)
        body = {"leaf": np.sin(np.pi * np.clip(at, 0, 1)) ** .75, "drop": (1 - at) ** .7 * smooth(0, .10, at), "hang": at ** .5 * (1 - smooth(.86, 1, at)) + .02}[shape]
        w *= 1.7
        ww = np.maximum(w * (.12 + .88 * body), 1e-4)
        x = np.sign(side) * rim / ww
        gone = body * (rim < 3.2 * ww)
        s.z += gone * deep * (.9 * np.exp(-((x + .55) / .55) ** 2) - .75 * np.exp(-((x - .28) / .34) ** 2))
        hard = .11
        p = smooth(-hard, hard, x) * (1 - smooth(.20, 1.15, x)) * smooth(0, .25, body)
        s.dark = np.maximum(s.dark, p * min(1.0, deep / (.0030 * s.size)) * (rim < 2 * ww))


def body_folds(c, k, waist):
    """上身：腋下往胸口、往后背斜着扯的，腰上堆出来的，后背肩胛往下垂的。"""
    J, g = c.J, c.rng
    pit = J["sh_l"][1] - .055 * c.size
    low = max(waist, float(c.y.min()) + .01)
    H = pit - low
    j = lambda a: float(g.normal(0, a))
    for sg in (1, -1):
        hero = g.integers(0, 2)
        for n, (a, b, d, l, w) in enumerate(((66, 30, .07, .8, .013), (74, 40, .17, 1, .016), (82, 58, .30, .8, .012))):      # 前面：从腋下扇着往胸口、往腰里走
            big = 1.25 if n == hero else .72
            y0 = pit - .012 * n + j(.006)
            c.stroke([(sg * (a + j(3)), y0), (sg * ((a + b) / 2 + 3 + j(3)), y0 - d * H * .6), (sg * (b + j(5)), y0 - d * H - .02 * l)][::-1 if sg > 0 else 1], w * big, .0034 * k * big)
        hero = g.integers(0, 2)
        for n, (a, b, d, w) in enumerate(((112, 138, .14, .014), (106, 142, .34, .016), (98, 122, .52, .012))):      # 后面：长一点，直着往腰里去
            big = 1.3 if n == hero else .75
            y0 = pit + .010 - .016 * n + j(.006)
            c.stroke([(sg * (a + j(3)), y0), (sg * ((a + b) / 2 + j(4)), y0 - d * H * .5), (sg * (b + j(5)), y0 - d * H - .03)][::1 if sg > 0 else -1], w * big, .0036 * k * big)
        for n in range(3):      # 腰侧：挤出来的短褶，之字一样一道朝前一道朝后
            y0 = low + H * (.16 + .13 * n) + j(.008)
            s2 = 1 if n % 2 else -1
            a = 92 + 8 * s2 + j(4)
            pts = [(sg * (a - 30 - j(5)), y0 + .016 * s2), (sg * a, y0 - .006), (sg * (a + 30 + j(5)), y0 + .012 * -s2)]
            c.stroke(pts if sg < 0 else pts[::-1], .011 + .003 * (n == 1), .0026 * k)
    for a, d, w in ((152, .60, .013), (-163, .44, .011), (14, .30, .010), (-22, .38, .011)):      # 竖着垂的：长、浅
        y1 = low + H * .10 + j(.01)
        c.stroke([(a + j(4), y1 + d * H), (a + j(3) + 2, y1 + d * H * .5), (a + j(4), y1)], w, .0022 * k, shape="hang")
    if low > float(c.y.min()) + .03:      # 扎在腰里：腰带上头一圈长短不齐的小抽褶
        th = -180.0
        while th < 180:
            l = .030 + .045 * g.random()
            c.stroke([(th + j(3), low + l), (th, low - .004)], .006 + .004 * g.random(), .0022 * k, shape="hang")
            th += 17 + 20 * g.random()


def arm_folds(c, k, long):
    """袖子：肩头往腋下斜着绕的，肘窝里挤的，袖口堆的。90 度是外侧。"""
    J, g, sg = c.J, c.rng, c.q["sg"]
    n = "_l" if sg > 0 else "_r"
    c.along(J["sh" + n], J["el" + n], J["hand" + n])
    j = lambda a: float(g.normal(0, a))
    end = float(np.quantile(c.u, .98))
    top = [((-70, .30), (10, .24), (70, .10), .012), ((-80, .46), (0, .44), (75, .30), .014), ((-100, .34), (-160, .30), (130, .16), .012), ((-95, .52), (-165, .52), (125, .40), .013)]
    for i, (a, b, d, w) in enumerate(top):
        if a[1] > end - .03:
            continue
        pts = [(sg * (p[0] + j(5)), p[1] + j(.02)) for p in (a, b, d)]
        c.stroke(pts if (sg > 0) == (i < 2) else pts[::-1], w * (1.2 if i == 1 else .85), .0032 * k * (1.2 if i == 1 else .8), limb=True)
    if not long:
        return
    for i, (u, a, l, w) in enumerate(((.84, 0, 64, .010), (.97, 6, 80, .013), (1.10, -4, 66, .011), (1.24, 10, 50, .010))):      # 肘窝在前头
        if u < end - .08:
            dip = .05 if i < 2 else -.05
            pts = [(sg * (a - l + j(6)), u + dip), (sg * a, u + j(.01)), (sg * (a + l + j(6)), u + dip)]
            c.stroke(pts if sg > 0 else pts[::-1], w, .0032 * k * (1.2 if i == 1 else .85), limb=True)
    for i in range(3):      # 袖口上头堆两三道
        u = end - .13 - .10 * i + j(.015)
        a = (80, -120, 10)[i] + j(20)
        if u > 1.25:
            pts = [(a - 62, u + .03), (a, u - .012), (a + 55, u + .02)]
            c.stroke(pts, .010, .0026 * k, limb=True)


def leg_folds(c, k, long):
    """裤子：裆里放射的，屁股底下兜的，膝窝挤的，裤脚堆的。90 度外侧，-90 里侧。"""
    J, g, sg = c.J, c.rng, c.q["sg"]
    n = "_l" if sg > 0 else "_r"
    c.along(J["th" + n], J["kn" + n], J["an" + n])
    j = lambda a: float(g.normal(0, a))
    end = float(np.quantile(c.u, .98))
    rows = [((-62, .05), (-20, .00), (35, -.07), .012, 1.0), ((-66, .13), (-26, .11), (22, .05), .014, 1.25), ((-70, .22), (-40, .25), (-10, .25), .011, .7),
            ((-118, .10), (-160, .14), (130, .08), .015, 1.15), ((-112, .22), (-150, .27), (160, .25), .012, .7)]
    if long:      # 膝盖只在后头挤、从里侧往外扯一道斜的：绕一整圈会像戴了护膝
        rows += [((142, .93), (178, .97), (-148, .94), .011, .75), ((138, 1.02), (-178, 1.06), (-140, 1.03), .012, .9),
                 ((-96, .84), (-58, .93), (-14, .98), .011, .6), ((-88, 1.16), (-44, 1.10), (2, 1.09), .010, .5)]
        rows += [((-34, 1.22), (-14, 1.44), (-2, 1.68), .012, .5), ((150, 1.22), (168, 1.45), (-170, 1.68), .013, .65)]
        if end > 1.75:
            rows += [((-70, end - .05), (-22, end - .10), (22, end - .09), .012, .9), ((112, end - .07), (165, end - .13), (-146, end - .11), .012, .8), ((12, end - .17), (48, end - .20), (86, end - .15), .010, .6)]
    for i, (a, b, d, w, big) in enumerate(rows):
        if a[1] > end - .02:
            continue
        pts = [(sg * (p[0] + j(5)), p[1] + j(.008)) for p in (a, b, d)]
        c.stroke(pts if sg > 0 else pts[::-1], w * (.6 + .5 * big), .0034 * k * big, limb=True)


def skirt_folds(c, k):
    """裙子：腰里出来的长短褶，越往下越宽；本来打了褶裥的只轻轻加几道。"""
    g = c.rng
    top, low = float(np.quantile(c.y, .985)), float(np.quantile(c.y, .01))
    th = -180 + 20 * g.random()
    while th < 176:
        l = (.35 + .55 * g.random()) * (top - low)
        lean = g.normal(0, 4)
        c.stroke([(th, top - .01), (th + lean, top - l * .5), (th + lean * 1.6, top - l)], .012 + .009 * g.random(), .0032 * k * (.7 + .6 * g.random()), shape="leaf")
        th += 20 + 22 * g.random()


SOFT = {"plain": 1.0, "pin": 1.0, "print": 1.0, "twill": 1.0, "denim": .95, "satin": 1.1, "brocade": .8, "wool": .8, "tweed": .6, "check": .7, "knit": .62, "cord": .8, "leather": .7, "peony": .6, "floral": .8, "pieced": .9}


def busy(px):
    """本来就有多少起伏：打了褶裥、絮了棉花、绗过缝的，再画褶就乱了。"""
    return float(np.hypot(px[..., 0] - .5, px[..., 1] - .5).mean())


# ---------- 影子和边

def borders(q, m, P, N, hit):
    """这一件真正敞着的边（接成一圈的缝不算）：点、法线。"""
    out = []
    h, w = hit.shape
    shut = np.linalg.norm(P[:, 0] - P[:, -1], axis=1).mean() < .004
    flat = np.linalg.norm(P[0] - P[0].mean(0), axis=1).max() > .002
    flat2 = np.linalg.norm(P[-1] - P[-1].mean(0), axis=1).max() > .002
    for on, pp, nn, hh in ((flat, P[0], N[0], hit[min(1, h - 1)]), (flat2, P[-1], N[-1], hit[max(h - 2, 0)]), (not shut, P[:, 0], N[:, 0], hit[:, min(1, w - 1)]), (not shut, P[:, -1], N[:, -1], hit[:, max(w - 2, 0)])):
        if on and hh.any():
            pp, nn = pp[hh], nn[hh]
            d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(pp, axis=0), axis=1))])
            s = np.linspace(0, d[-1], max(2, int(d[-1] / .0012)))
            out.append((np.stack([np.interp(s, d, pp[:, k]) for k in range(3)], 1), unit(np.stack([np.interp(s, d, nn[:, k]) for k in range(3)], 1))))
    return out


def cast(c, tree, En, size, cover):
    """叠在上头的那一层投下来的影子：边底下一道细的深线，再往外化开。影子往下落，边底下的比边上头的重。"""
    P, N = c["P"].reshape(-1, 3), c["N"].reshape(-1, 3)
    far = .030 * size
    _, i = tree.query(P, k=6, distance_upper_bound=far)
    dark = np.zeros(len(P), np.float32)
    line = np.zeros(len(P), np.float32)
    for k in range(i.shape[1]):
        ok = i[:, k] < len(En)
        j = i[ok, k]
        v = cover[j] - P[ok]
        up = (v * N[ok]).sum(1)
        flat = np.linalg.norm(v - up[:, None] * N[ok], axis=1)
        same = (En[j] * N[ok]).sum(1) > .2
        good = same & (up > .0002) & (up < .020 * size)
        under = smooth(-.3, .5, (v[:, 1] - up * N[ok][:, 1]) / (flat + 1e-5))      # 边在这一点的上头
        reach = (.0045 + .9 * up) * (.45 + .75 * under) * size ** .5
        a = np.where(good, np.exp(-(flat / np.maximum(reach, 1e-4)) ** 1.5), 0)
        b = np.where(good, 1 - smooth(.0009, .0022, flat), 0)
        dark[ok] = np.maximum(dark[ok], a * (.45 + .55 * under))
        line[ok] = np.maximum(line[ok], b)
    return dark.reshape(c["P"].shape[:2]), line.reshape(c["P"].shape[:2])


# ---------- 一身

def layout(parts, side, collar=1.25):
    """重新排：按真实大小分像素，把空着的地方用上。小件不缩。返回每件的 (x, y, w, h)。"""
    lo, hi = 200.0, 2600.0
    best = None
    for _ in range(18):
        D = (lo + hi) / 2
        box = []
        for q in parts:
            w0, h0 = [int(round(v)) for v in q["hi"] - q["lo"]]
            if q["kind"] in ("bit", "collar") or q["dim"]:
                f = 1.0 if q["kind"] == "bit" or q["dim"] else collar
                box.append((int(w0 * f), int(h0 * f)))
            else:
                box.append((int(np.clip(q["wide"] * D * .82, w0, side - 2 * PAD - 2)), int(np.clip(q["long"] * D, h0, side - 2 * PAD - 2))))
        # 天际线排法：高的先放，每件放到底下空得最浅的地方
        sky, at, ok = np.zeros(side, int), [None] * len(box), True
        for i in sorted(range(len(box)), key=lambda i: (-box[i][1], -box[i][0])):
            w, h = box[i][0] + 2 * PAD, box[i][1] + 2 * PAD
            top = maximum_filter1d(sky, w, origin=-(w // 2))[:side - w + 1]
            x = int(np.argmin(top))
            if top[x] + h > side:
                ok = False
                break
            at[i] = (x + PAD, int(top[x]) + PAD, *box[i])
            sky[x:x + w] = top[x] + h
        if ok:
            best, lo = (D, at), D
        else:
            hi = D
    return best


def dress(name, out, side, src, look, strong, twins=()):
    shared = look.get("cloth", name)
    if shared != name or name.endswith("_swim"):      # 泳衣是绷着的，没有褶
        return None
    g = Glb(os.path.join(src, name + "_wear.glb"))
    m = g.mesh("cloth")
    names, J = g.bones()
    im = np.asarray(Image.open(os.path.join(src, name + "_cloth.webp")).convert("RGBA")).astype(np.float32) / 255
    old = im.shape[0]
    sides = [side] if side else ([old * 3 // 4] if old == 2048 else []) + [old * 7 // 8, old]      # 原来空着四成多，码紧了小一号就放得下，每件还不比原来糊
    rng = np.random.default_rng(zlib.crc32(name.encode()))
    parts = charts(m, names, J, old)
    weave = look.get("weave", {})
    for q in parts:
        x0, y0 = np.maximum(np.round(q["lo"]).astype(int), 0)
        x1, y1 = np.round(q["hi"]).astype(int)
        q["px"] = im[y0:y1, x0:x1]
        q["dim"] = float(np.median(q["px"][..., 2])) < .30
        P = m["POSITION"][q["i"]]
        a, b, hit = raster(q, old, max(8, (x1 - x0) // 4), max(8, (y1 - y0) // 4), m)
        q["wide"] = float(np.linalg.norm(np.diff(a, axis=1), axis=-1).sum(1).mean())
        q["long"] = float(np.linalg.norm(np.diff(a, axis=0), axis=-1).sum(0).mean())
    for side in sides:
        found = layout(parts, side)
        if found:
            break
    if found is None:
        side = old
        found = layout(parts, side, 1.0) or (0, [(int(round(q["lo"][0])), int(round(q["lo"][1])), q["px"].shape[1], q["px"].shape[0]) for q in parts])      # 实在码不下就原地不动
    D, at = found
    for q, (x, y, w, h) in zip(parts, at):
        q["at"] = (x, y, w, h)
        q["P"], q["N"], q["hit"] = raster(q, old, w, h, m)
        sy, sx = np.meshgrid((np.arange(h) + .5) / h * q["px"].shape[0] - .5, (np.arange(w) + .5) / w * q["px"].shape[1] - .5, indexing="ij")
        q["new"] = np.stack([map_coordinates(q["px"][..., k], [sy, sx], order=1 if h <= q["px"].shape[0] else 3, mode="nearest") for k in range(4)], -1).clip(0, 1)
    size = float(J["head"][1] / 1.55)
    edges = [[b for b in borders(q, m, q["P"], q["N"], q["hit"])] if q["hit"].any() else [] for q in parts]
    belt = [float(q["P"][..., 1].mean()) for q in parts if (q["slot"] in ("leather", "accent", "stripe", "bottom") and q["kind"] == "bit" and np.ptp(q["P"][..., 0]) > .18 * size and abs(q["P"][..., 1].mean() - J["spine"][1]) < .12 * size)]
    tops = [float(q["P"][..., 1].max()) for q in parts if q["kind"] == "skirt"]
    canvas = np.zeros((side, side, 4), np.float32)
    canvas[...] = [.5, .5, 1, .5]
    for n, q in enumerate(parts):
        new, P, N = q["new"], q["P"], q["N"]
        k = SOFT.get(weave.get(q["slot"], "plain"), 0.0) * strong      # 毛皮、补丁不画褶
        rough = busy(new)
        k *= 1 - .8 * float(smooth(.05, .11, rough))
        z = None
        if q["kind"] in ("body", "arm", "leg", "skirt") and not q["dim"] and k > .05:
            c = Cloth(q, P, N, J, rng)
            if q["kind"] == "body":
                body_folds(c, k, max([b for b in belt + tops if b < J["chest"][1]] or [-1]))
            elif q["kind"] == "arm":
                arm_folds(c, k, np.ptp(P[..., 1]) > .33 * size)
            elif q["kind"] == "leg":
                leg_folds(c, k, np.ptp(P[..., 1]) > .55 * size)
            else:
                skirt_folds(c, k)
            z, dark = gaussian_filter(c.z, .8), gaussian_filter(c.dark, .6)
        if z is not None:
            edge = np.ones(z.shape)
            r = max(3, int(.012 * size / q["long"] * z.shape[0]))
            edge[-r:] = np.linspace(1, 0, r)[:, None]
            z, dark = z * edge, dark * edge
            pu, pv = np.gradient(gaussian_filter(P, (1, 1, 0)), axis=1), np.gradient(gaussian_filter(P, (1, 1, 0)), axis=0)
            det = (np.cross(pu, pv) * N).sum(-1)
            det = np.where(np.abs(det) < 1e-12, 1e-12, det)
            slope = (np.gradient(z, axis=1)[..., None] * np.cross(pv, N) + np.gradient(z, axis=0)[..., None] * np.cross(N, pu)) / det[..., None]
            T = unit(pu - N * (pu * N).sum(-1, keepdims=True))
            B = np.cross(N, T)
            t = new[..., :2] * 2 - 1
            nz = np.sqrt(np.clip(1 - (t ** 2).sum(-1, keepdims=True), .05, 1))
            t = t / nz - np.clip(np.stack([(slope * T).sum(-1), (slope * B).sum(-1)], -1), -.8, .8)
            t = t / np.sqrt(1 + (t ** 2).sum(-1, keepdims=True))
            new[..., :2] = t * .5 + .5
            new[..., 2] *= 1 - .72 * np.clip(dark, 0, 1)
            sewn = new[..., 3] > .90
            new[..., 3] = np.where(sewn, new[..., 3], np.clip(new[..., 3] + z / (.0060 * size) - .25 * dark, .05, .88))
        rest = [b for i, e in enumerate(edges) if i != n for b in e]
        if rest and not q["dim"]:
            E, En = np.concatenate([b[0] for b in rest]), np.concatenate([b[1] for b in rest])
            lo, hi = P.reshape(-1, 3).min(0) - .03, P.reshape(-1, 3).max(0) + .03
            on = ((E > lo) & (E < hi)).all(1)
            if on.any():
                E, En = E[on], En[on]
                shade, line = cast(q, cKDTree(E), En, size, E)
                new[..., 2] *= (1 - .62 * shade) * (1 - .55 * line)
        q["new"] = new
        x, y, w, h = q["at"]
        canvas[y - PAD:y + h + PAD, x - PAD:x + w + PAD] = np.pad(new, ((PAD, PAD), (PAD, PAD), (0, 0)), mode="edge")
    uv = m["TEXCOORD_0"]
    fresh = uv.copy()
    for q in parts:
        x, y, w, h = q["at"]
        fresh[q["i"]] = ((uv[q["i"]] * old - q["lo"]) / (q["hi"] - q["lo"]) * [w, h] + [x, y]) / side
    uv[:] = fresh
    if weave.get("trim", weave.get("top")) == "pin" or weave.get("top") == "pin":      # 细条布的领子横着裁：条子顺着领子走，和衣身分得开
        for q in parts:
            if q["kind"] == "collar" and weave.get(q["slot"]) == "pin":
                m["TEXCOORD_1"][q["i"]] = m["TEXCOORD_1"][q["i"]][:, ::-1].copy()
    Image.fromarray((canvas.clip(0, 1) * 255 + .5).astype(np.uint8), "RGBA").save(os.path.join(out, name + "_cloth.webp"), lossless=False, quality=90, method=6, exact=True, alpha_quality=92)
    with open(os.path.join(out, name + "_wear.glb"), "wb") as f:
        f.write(g.raw)
    for twin in twins:      # 两个人合用一张布的图（wear.json 的 cloth）：贴图坐标跟着一起挪
        g2 = Glb(os.path.join(src, twin + "_wear.glb"))
        m2 = g2.mesh("cloth")
        uv2, moved = m2["TEXCOORD_0"], m2["TEXCOORD_0"].copy()
        seen = np.zeros(len(uv2), bool)
        for q in parts:
            p = uv2 * old
            on = ((p > q["lo"] - .6) & (p < q["hi"] + .6)).all(1)
            x, y, w, h = q["at"]
            moved[on] = ((p[on] - q["lo"]) / (q["hi"] - q["lo"]) * [w, h] + [x, y]) / side
            seen |= on
        assert seen.all(), "%s 有 %d 个点不在 %s 的图上" % (twin, (~seen).sum(), name)
        uv2[:] = moved
        with open(os.path.join(out, twin + "_wear.glb"), "wb") as f:
            f.write(g2.raw)
    return D, old, side, [q["kind"] for q in parts if q["kind"] != "bit"]


def mark(path):
    """贴图的指纹；没有自己贴图的（和别人合用一张）是空的"""
    if not os.path.exists(path):
        return ""
    with open(path, "rb") as f:
        return "%08x" % zlib.crc32(f.read())


def main():
    a = argparse.ArgumentParser()
    a.add_argument("names", nargs="+")
    a.add_argument("--out")
    a.add_argument("--src", default=HERE)
    a.add_argument("--side", type=int, default=0)
    a.add_argument("--strong", type=float, default=1.0)
    a = a.parse_args()
    with open(os.path.join(HERE, "wear.json")) as f:
        looks = json.load(f)
    if a.out:
        os.makedirs(a.out, exist_ok=True)
    done = {}
    if os.path.exists(DONE):
        with open(DONE) as f:
            done = json.load(f)
    for n in a.names:
        if mark(os.path.join(a.src, n + "_cloth.webp")) == done.get(n):
            print(n, "做过了，跳过")
            continue
        print(n, dress(n, a.out or HERE, a.side, a.src, looks.get(n, {}), a.strong, [k for k, v in looks.items() if v.get("cloth") == n]), flush=True)
        if not a.out:
            done[n] = mark(os.path.join(HERE, n + "_cloth.webp"))
            with open(DONE, "w") as f:
                json.dump(done, f, indent=0, sort_keys=True)
                f.write("\n")


if __name__ == "__main__":
    main()
