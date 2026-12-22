"""日漫脸的画：脸上的颜色、明暗的偏置、虹膜。都按顶点的三维位置画，换了脸型跟着走。

<名字>_skin   脸的颜色
<名字>_mask   R 明暗偏置（光从人的左手来时，0.5 是不偏，小了容易进影子）  G 恒暗（1 敞着，0 总在影里）  B 高光
<名字>_iris   一只虹膜，A 是哪儿自己亮
"""
import os
import sys

import numpy as np
from PIL import Image
from scipy import ndimage

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "../human"))
from paint import raster  # noqa: E402


def rgb(h):
    return np.array([int(h[i:i + 2], 16) for i in (1, 3, 5)]) / 255


def soft(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def seg(x, y, a, b):
    """点到线段的距离、走到几成。"""
    d = np.array(b) - np.array(a)
    t = np.clip(((x - a[0]) * d[0] + (y - a[1]) * d[1]) / (d @ d), 0, 1)
    return np.hypot(x - a[0] - d[0] * t, y - a[1] - d[1] * t), t


def save(a, path):
    Image.fromarray((np.clip(a, 0, 1) * 255 + .5).astype(np.uint8)).save(path)


def paint(name, c, parts, g, out, size):
    f = parts["face"]
    mm = g["s"] * 1e-3                                # 底模里的一毫米
    own = f.tag <= 1
    t = f.t[own[f.t].all(1)]
    at, hit = raster(f.uv, t, np.concatenate([f.v, f.n, f.tag[:, None]], 1).astype(np.float32), size)
    P, ear = at[..., :3], at[..., 6] > .5
    x, y, z = P[..., 0], P[..., 1], P[..., 2]
    ax = np.abs(x)
    skin, deep, lip = rgb(c["skin"]), rgb(c["shade"]), rgb(c["lip"])
    col = np.ones((size, size, 3)) * skin
    lay = lambda col, k, w: col + (np.asarray(k) - col) * np.asarray(w)[..., None]
    wh = parts["white"].v
    L = wh[wh[:, 0] > 0]
    ec = np.array([(L[:, 0].min() + L[:, 0].max()) / 2, (L[:, 1].min() + L[:, 1].max()) / 2])
    ew, eh = np.ptp(L[:, 0]) / 2, np.ptp(L[:, 1]) / 2
    fr = soft(ec[1] * 0 + f.v[f.tag == 0][:, 2].max() - 75 * mm, f.v[f.tag == 0][:, 2].max() - 50 * mm, z)
    # 眼周：上睑到外眦一片暖影，眼尾最深；下睑淡淡一抹
    ex, ey = (ax - ec[0]) / ew, (y - ec[1]) / eh
    r = np.hypot(ex / 1.32, ey / 1.55)
    warm = np.exp(-np.maximum(r - .70, 0) ** 2 / .06) * (.30 + .45 * soft(-.2, 1.2, ex)) * (.55 + .45 * soft(-.6, .5, ey))
    col = lay(col, skin * .45 + rgb("#E08A7C") * .55, warm * .75 * (1 if c["base"] == "girl" else .7) * fr)
    # 颊：两团
    b = np.exp(-(((ax - ec[0] - 4 * mm) / (17 * mm)) ** 2 + ((y - ec[1] + 25 * mm) / (10 * mm)) ** 2))
    col = lay(col, rgb("#F2A296"), b * .55 * c["blush"] * fr)
    # 鼻：尖上一点血色，鼻底一笔，鼻梁一道亮
    v0 = f.v[(f.tag == 0) & (np.abs(f.v[:, 0]) < 1.5 * mm)]
    tip = v0[np.argmax(v0[:, 2])]
    n = np.exp(-((x / (9 * mm)) ** 2 + ((y - tip[1]) / (9 * mm)) ** 2)) * fr
    col = lay(col, rgb("#EFA294"), n * .28)
    # 嘴：口裂在脸的那圈边上
    ed = np.sort(np.concatenate([t[:, [0, 1]], t[:, [1, 2]], t[:, [2, 0]]]), 1)
    ed, cnt = np.unique(ed, axis=0, return_counts=True)
    rim = np.unique(ed[cnt == 1])
    m = f.v[rim]
    m = m[(np.abs(m[:, 0]) < 35 * mm) & (m[:, 1] < tip[1] - 8 * mm) & (m[:, 1] > g["chin"] + 12 * mm) & (m[:, 2] > tip[2] - 40 * mm)]
    my, mw = m[:, 1].mean(), np.abs(m[:, 0]).max()
    u = np.clip(ax / mw, 0, 1.3)
    low = np.exp(-(((y - my + 4.2 * mm) / (3.6 * mm)) ** 2)) * soft(1.0, .45, u)
    up = np.exp(-(((y - my - 1.8 * mm) / (1.9 * mm)) ** 2)) * soft(1.05, .5, u)
    k = 1 if c["base"] == "girl" else .45
    col = lay(col, lip, (low * .55 + up * .50) * k * fr)
    ln = np.exp(-((y - my) / ((.55 + .35 * soft(.75, 1.0, u)) * mm)) ** 2) * (u < 1.08)
    col = lay(col, deep * .42, ln * .85 * fr)
    col = lay(col, deep, np.exp(-(((x / (7 * mm)) ** 2) + ((y - my + 9.5 * mm) / (1.6 * mm)) ** 2)) * .32 * fr)     # 下唇底下一小道
    # 耳朵里
    if ear.any():
        e0 = f.v[f.tag == 1]
        cy, cz = np.median(e0[:, 1]), np.median(e0[:, 2])
        w = np.exp(-(((y - cy) / (14 * mm)) ** 2 + ((z - cz) / (9 * mm)) ** 2)) * ear
        col = lay(col, deep, w * .45)
    save(col, os.path.join(out, name + "_skin.png"))
    # ---- 明暗 ----
    bias = np.zeros((size, size))
    # 光从人的左手（+x）来：鼻子右边落一小块三角影，左边是亮的
    s, h = -x / mm, (y - tip[1]) / mm
    tri = soft(0, 1.2, s) * soft(9.5 - .42 * np.maximum(h + 3, 0), 7.5 - .42 * np.maximum(h + 3, 0), s) * soft(-6.5, -4.5, h) * soft(20, 10, h)
    bias -= tri * .55 * fr
    # 远眼底下那块三角亮（伦勃朗光）
    bias += np.exp(-(((-x - ec[0] + 3 * mm) / (13 * mm)) ** 2 + ((y - ec[1] + 24 * mm) / (11 * mm)) ** 2)) * .20 * fr
    bias -= np.exp(-(((-x - ec[0]) / (24 * mm)) ** 2 + ((y - ec[1] - 6 * mm) / (11 * mm)) ** 2)) * .10 * fr
    fixed = np.ones((size, size))
    fixed -= .8 * np.exp(-(((x / (4.6 * mm)) ** 2) + ((y - tip[1] + 5.4 * mm) / (1.5 * mm)) ** 2) ** 2) * fr         # 鼻底
    if ear.any():
        fixed -= w * .75
    shine = np.exp(-(((x - .6 * mm) / (1.5 * mm)) ** 2 + ((y - tip[1] - 1.6 * mm) / (2.0 * mm)) ** 2)) * fr
    shine += .55 * np.exp(-((x - .5 * mm) / (1.1 * mm)) ** 2) * soft(8 * mm, 14 * mm, y - tip[1]) * soft(32 * mm, 20 * mm, y - tip[1]) * fr
    shine += .9 * np.exp(-(((x / (4.0 * mm)) ** 2) + ((y - my + 3.6 * mm) / (1.0 * mm)) ** 2)) * k * fr
    save(np.stack([bias * .5 + .5, fixed, shine], -1), os.path.join(out, name + "_mask.png"))
    # ---- 眼 ----
    iris(c).save(os.path.join(out, name + "_iris.png"))
    i = parts["iris"]
    uv2 = np.zeros((len(i.v), 2))
    for sg in 1, -1:
        q = i.v[:, 0] * sg > 0
        a = i.v[q]
        lo, hi = a.min(0), a.max(0)
        uv2[q] = np.stack([(a[:, 0] - (lo[0] + hi[0]) / 2) / (hi[0] - lo[0]) * 2, (a[:, 1] - (lo[1] + hi[1]) / 2) / (hi[1] - lo[1]) * 2], 1)
    r = {"iris_uv2": uv2, "head_uv2": np.stack([np.where(own, 1.0, 0.0), (f.tag == 1) * 1.0], 1)}
    for n in "white", "line", "lash", "brow":
        v = parts[n].v
        r[n + "_uv2"] = np.stack([(np.abs(v[:, 0]) - ec[0]) / ew, (v[:, 1] - ec[1]) / eh], 1)
    r["look"] = dict(base=c["base"], skin=c["skin"], hair=c["hair"], lip=c["lip"])
    return r


def iris(c, n=768):
    """虹膜：外圈一道深环，上半压暗，底下一弯反光（焦散），放射的细丝，竖长的瞳孔。"""
    a, b, d = [rgb(q) for q in c["iris"]]
    y, x = np.mgrid[1:-1:n * 1j, -1:1:n * 1j]
    r, th = np.hypot(x, y), np.arctan2(y, x)
    rng = np.random.default_rng(5)
    f1, f2 = rng.uniform(-1, 1, 90), rng.uniform(-1, 1, 220)
    wave = lambda f, th: np.interp((th / (2 * np.pi)) % 1 * len(f), np.arange(len(f) + 1), np.r_[f, f[0]])
    fib = wave(f1, th + .15 * r) * .6 + wave(f2, th) * .4
    k = soft(.55, -.75, y + .12 * fib)                 # 0 上 → 1 下
    col = a[None, None] * (1 - k[..., None]) + b * k[..., None]
    # 焦散：下半一弯最亮
    bow = np.exp(-((r - .66) / .17) ** 2) * soft(-.05, -.62, y + .25 * np.abs(x))
    col = col + (d - col) * np.clip(bow * (.92 + .35 * fib), 0, 1)[..., None]
    col *= (1 + .30 * fib * soft(.25, .5, r) * soft(.95, .8, r))[..., None]
    # 中圈一道亮边，外圈深环
    col += (b * .5) * (np.exp(-((r - .50) / .035) ** 2) * soft(.3, -.4, y))[..., None]
    ring = soft(.80, .93, r + .015 * fib)
    col = col * (1 - ring[..., None]) + a * .35 * ring[..., None]
    p = np.hypot(x / .30, (y - .02) / .40)
    pu = soft(1.12, .92, p)
    col = col * (1 - pu[..., None]) + a * .16 * pu[..., None]
    halo = np.exp(-((p - 1.22) / .16) ** 2) * soft(.5, -.5, y)
    col += b * .45 * halo[..., None]
    # 上半压一层睫毛影
    col *= (1 - .52 * soft(.05, .62, y + .10 * x * x))[..., None]
    al = soft(1.0, .965, r)
    return Image.fromarray((np.clip(np.dstack([col, al]), 0, 1) * 255 + .5).astype(np.uint8))
