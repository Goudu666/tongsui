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
from scipy.spatial import cKDTree

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, os.path.join(HERE, "../human"))
sys.path.insert(0, HERE)
from paint import raster  # noqa: E402
import ink  # noqa: E402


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


def ear_z(f):
    """耳朵中间在前后哪儿：再往后就只剩头发和后颈了。"""
    return np.median(f.v[f.tag == 1][:, 2])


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
    # 起伏：正对着看的脸也不是一张平纸。侧过去的皮肤往珊瑚色里沉（光在皮底下多走了一段），额头靠发际、眼窝里角、
    # 鼻翼两边各沉一点，颧骨上头、下巴尖提亮。都铺得散，边收在明暗那一刀里，远看是圆的，近看不脏
    nz = at[..., 5] / np.maximum(np.linalg.norm(at[..., 3:6], axis=-1), 1e-6)
    low_ = f.v[f.tag == 0][:, 1].min()
    warmer = skin * .40 + rgb("#DA7F6A") * .60
    v1 = f.v[(f.tag == 0) & (np.abs(f.v[:, 0]) < 1.5 * mm)]
    tip_ = v1[np.argmax(v1[:, 2])][1]
    turn = soft(.88, .30, nz) * .60
    brow_ = soft(ec[1] + 26 * mm, ec[1] + 62 * mm, y) * .46
    socket = np.exp(-(((ax / mm - 12) / 7) ** 2 + ((y - ec[1] - 6 * mm) / (11 * mm)) ** 2)) * .27
    side_ = np.exp(-(((ax / mm - 7.5) / 3.0) ** 2 + ((y - tip_ - 1 * mm) / (6 * mm)) ** 2)) * .44
    # 颧骨底下斜着收进去一道，往嘴角方向走，越往下越淡：脸颊和腮分得开，不是一整个球
    yy_ = (y - ec[1]) / (ec[1] - low_)
    cheek_ = np.exp(-(((ax / mm - 34 - 20 * (yy_ + .60)) / 10) ** 2 + ((yy_ + .62) / .17) ** 2)) * (.34 if c["base"] == "girl" else .42) * (.45 if "childhood" in name else 1)
    under = np.exp(-((x / (15 * mm)) ** 2 + ((y - low_ - 1 * mm) / (5 * mm)) ** 2)) * .45
    col = lay(col, warmer, np.clip(1 - (1 - turn) * (1 - brow_) * (1 - socket) * (1 - side_) * (1 - cheek_) * (1 - under), 0, .84) * np.maximum(fr, .6 * ear) * (.8 if c["base"] == "girl" else 1))
    lift = np.exp(-(((ax - ec[0] - 7 * mm) / (13 * mm)) ** 2 + ((y - ec[1] + 15 * mm) / (4.5 * mm)) ** 2)) * .8 + .7 * np.exp(-((x / (8 * mm)) ** 2 + ((y - low_ - 12 * mm) / (5 * mm)) ** 2))
    col = lay(col, skin * .35 + .65 * np.array([1.0, .965, .925]), np.clip(lift, 0, 1) * .85 * fr)
    # 三段颜色：额头偏黄、当中（眼到鼻子）偏红、嘴往下偏冷。画肖像的老办法，中间那段血管最密。只动色相，不动明暗
    zone = lambda a, b, k: soft(a - .14, a + .14, yy_) * soft(b + .14, b - .14, yy_) * k
    tint = 1 + zone(.32, 9, 1)[..., None] * [.000, .012, -.045] + zone(-.62, .32, 1)[..., None] * [.012, -.012, -.010] + zone(-9, -.62, 1)[..., None] * [-.012, .003, .010]
    col = np.clip(col * (1 + (tint - 1) * (fr * (0 + ~ear))[..., None]), 0, 1)
    # 大人的脸有骨头：太阳穴、颧骨底下、鼻梁两侧各沉一层，颧骨和眉弓上提一层亮。浅浅的，远看是脸有起伏，近看不脏
    if c.get("form"):
        q = c["form"]
        nose = f.v[f.tag == 0][:, 1].min()            # 下巴尖
        yy = (y - ec[1]) / (ec[1] - nose)             # 0 眼、-1 下巴尖
        hollow = np.exp(-(((ax / mm - 47 - 16 * (yy + .55)) / 9) ** 2 + ((yy + .56) / .20) ** 2))
        side = soft(48, 64, ax / mm) * soft(-.05, .25, yy) * .8
        ridge = np.exp(-(((ax / mm - 9.0) / 3.4) ** 2 + ((yy + .02) / .16) ** 2)) * .75
        col = lay(col, skin * .52 + deep * .48, np.clip(hollow + side + ridge, 0, 1) * .42 * q * fr)
        bone = np.exp(-(((ax / mm - 40 - 10 * (yy + .3)) / 11) ** 2 + ((yy + .31) / .075) ** 2)) + .6 * np.exp(-((ax / mm / 15) ** 2 + ((yy - .42) / .16) ** 2))
        col = lay(col, skin * .45 + .55 * np.array([1.0, .93, .86]), np.clip(bone, 0, 1) * .34 * q * fr)
    # 鼻：尖上一点血色，鼻底一笔，鼻梁一道亮
    v0 = f.v[(f.tag == 0) & (np.abs(f.v[:, 0]) < 1.5 * mm)]
    tip = v0[np.argmax(v0[:, 2])]
    n = np.exp(-((x / (9 * mm)) ** 2 + ((y - tip[1]) / (9 * mm)) ** 2)) * fr
    col = lay(col, rgb("#EFA294"), n * .28)
    if c["face"].get("nose_w", 1) > 1.1:              # 蒜头鼻：两边鼻翼各勾一笔，鼻头圆圆一团血色，正面才看得出鼻子大
        w = c["face"]["nose_w"]
        a = np.hypot((ax - 7.2 * w * mm) / (4.2 * mm), (y - tip[1] + 1.0 * mm) / (5.0 * mm))
        wing = soft(.34, .10, np.abs(a - 1)) * soft(-.1, .5, (ax - 7.2 * w * mm) / (4.2 * mm)) * soft(1.1, .6, (y - tip[1] + 1.0 * mm) / (5.0 * mm))
        col = lay(col, deep, wing * .62 * np.clip((w - 1.0) * 2.4, 0, 1) * fr)
        ball = np.exp(-(((x / (9.0 * w * mm)) ** 2 + ((y - tip[1] - .5 * mm) / (8.0 * mm)) ** 2) ** 2))
        col = lay(col, rgb("#E58A78"), ball * (.16 + .5 * c.get("nose_red", 0)) * fr)
    # 嘴
    m = f.v[g["lips"]]
    m = m[np.argsort(m[:, 0])]
    mw = np.abs(m[:, 0]).max()
    my = np.interp(x, m[:, 0], m[:, 1])               # 口裂这条线在每个 x 上多高（带着平常那点笑）
    u = np.clip(ax / mw, 0, 1.3)
    dy = (y - my) / mm
    girl = c["base"] == "girl"
    k = c.get("lip_k", 1) if girl else c.get("lips", .52)
    # 上唇一线深、下唇一团亮：上唇薄、有丘比特弓，下唇厚，往两头收没
    peak = 2.5 - .8 * np.exp(-(u / .16) ** 2) - 1.9 * u ** 1.6
    up = soft(peak + .7, peak - .5, dy) * soft(-.3, .2, dy) * soft(1.0, .82, u)
    belly = 4.6 * np.sqrt(np.clip(1 - (u / .84) ** 2, 0, 1))
    low = soft(-belly - .9, -belly + 1.0, dy) * soft(.2, -.4, dy) * soft(.90, .60, u)
    inner = soft(-3.4, -.2, dy) * low                 # 下唇靠口缝的里圈深，往外化开（咬唇），中间鼓起来一粒亮
    col = lay(col, lip * .88, up * .95 * k * fr)
    col = lay(col, lip * .66 + skin * .34, low * .92 * k * fr)
    col = lay(col, lip * np.array([.93, .74, .74]), inner * .62 * k * fr)
    col = lay(col, lip * .25 + np.array([.75, .71, .70]), np.exp(-(((ax / mm - 1.2) / (.30 * mw / mm)) ** 2 + ((dy + .56 * 4.6) / .85) ** 2)) * low * .62 * k * fr)
    # 胡茬：上唇、下巴、腮边一层青灰，嘴唇上没有；边是散的
    if c.get("stubble"):
        chin_ = f.v[f.tag == 0][:, 1].min()
        yy = (y - my) / (my - chin_)
        moust = np.exp(-(((ax / mm) / 21) ** 4)) * soft(2.6, 4.2, dy) * soft(tip[1] / mm - my / mm - 3.5, tip[1] / mm - my / mm - 7.0, dy)
        jaw = soft(-.10 + .50 * soft(16, 46, ax / mm), -.75 + .60 * soft(16, 46, ax / mm), yy) * soft(70, 50, ax / mm) * soft(1.0, .1, yy)
        rng = np.random.default_rng(5)
        grit = ndimage.gaussian_filter(rng.random((size, size)), size / 2048)
        grit = np.clip((grit - .5) * 5 + 1, .55, 1.45)
        w = np.clip(np.maximum(moust * .9, jaw) * (1 - np.clip(up + low, 0, 1)) * grit, 0, 1)
        col = lay(col, skin * .58 + rgb(c.get("beard", "#3E3A42")) * .42, w * c["stubble"] * fr)
    # 口裂：中间细、快到嘴角重一点、出头收尖；男的断一口气
    w = np.interp(u, [0, .12, .45, .82, .96, 1.0], [.62, .50, .42, .72, .50, .0] if girl else [.62, .55, .60, .85, .60, .0])
    ln = soft(w + .28, w - .12, np.abs(dy)) * (u < 1.0)
    col = lay(col, deep * np.array([.40, .26, .28]), ln * fr)
    col = lay(col, deep, np.exp(-((ax - mw - .8 * mm) / (1.5 * mm)) ** 2 - (dy / 1.5) ** 2) * .38 * fr)          # 嘴角窝
    col = lay(col, deep, np.exp(-(((x / ((6.5 if girl else 8) * mm)) ** 2) + ((dy + (8.2 if girl else 8.8)) / 1.4) ** 2)) * .42 * fr)
    if c.get("plaster"):                              # 创可贴：斜着一条，中间一块纱布
        px, py, turn = c["plaster"]
        t_ = np.radians(turn)
        u_, v_ = x / mm - px, (y - ec[1]) / mm - py
        u_, v_ = u_ * np.cos(t_) + v_ * np.sin(t_), v_ * np.cos(t_) - u_ * np.sin(t_)
        box = lambda a, b, r: np.hypot(np.maximum(np.abs(u_) - a + r, 0), np.maximum(np.abs(v_) - b + r, 0)) - r
        col = lay(col, deep, soft(.9, .0, box(10.5, 4.0, 3.4)) * .55 * fr)
        col = lay(col, rgb("#E9B88C"), soft(.2, -.2, box(10, 3.6, 3.2)) * fr)
        col = lay(col, rgb("#F6DDBE"), soft(.2, -.2, box(3.6, 3.0, .6)) * fr)
        dots = np.hypot((np.abs(u_) - 5.2) % 2.2 - 1.1, (v_ + 10) % 2.2 - 1.1)
        col = lay(col, rgb("#B97E58"), soft(.45, .25, dots) * (np.abs(u_) > 4.6) * soft(.0, -.8, box(9, 3.0, 2.6)) * fr)
    if c.get("tache"):                                # 上唇两撇：人中断开，往两边走、梢头往下带。(多长, 多厚, 往下带多少, 颜色)
        long_, fat, drop_, hue = c["tache"]
        t_ = np.clip((ax / mm - 1.0) / (long_ - 1.0), 0, 1)
        mid = (tip[1] / mm - np.interp(0, m[:, 0], m[:, 1]) / mm) * .40 - drop_ * t_ ** 2.0
        d_ = np.abs(y / mm - np.interp(0, m[:, 0], m[:, 1]) / mm - mid) - fat * .5 * np.sin(np.pi * np.clip(.16 + .80 * t_, 0, 1)) ** .7
        comb_ = .5 + .5 * np.sin(ax / mm * 5.2 + (y / mm) * 2.2)                       # 一根根往外顺的毛
        on_ = soft(.55, -.25, d_ + .5 * comb_ * t_) * soft(.6, 1.4, ax / mm) * soft(long_ + .4, long_ - .4, ax / mm)
        col = lay(col, rgb(hue), on_ * .94 * fr)
        col = lay(col, rgb(hue) * .5 + .5, on_ * soft(.75, 1.0, comb_) * .22 * fr)
    if c.get("freckles"):                             # 雀斑：鼻梁两边散着几粒，两边不对称
        rng = np.random.default_rng(11)
        for i in range(15):
            sx_, u_ = (1 if i % 2 else -1), rng.random(4)
            px_, py_ = sx_ * (9 + 24 * u_[0]), -17 - 11 * u_[1]
            col = lay(col, rgb("#B06A48"), soft(.95, .35, np.hypot(x / mm - px_, (y - ec[1]) / mm - py_) / (.75 + .5 * u_[2])) * c["freckles"] * fr)
    if c.get("mole"):
        d = np.hypot(x - c["mole"][0] * mm, y - ec[1] - c["mole"][1] * mm) / mm
        col = lay(col, rgb("#5A2E2C"), soft(1.35, .85, d) * fr)
    old = np.zeros((size, size))
    for q, wid, a in creases(dict(c.get("lines", {}), nose=c["face"].get("nose_w", 1)), ec / mm, ew / mm, eh / mm, tip / mm, mw / mm, np.interp(mw, m[:, 0], m[:, 1]) / mm):
        dist, l_ = polyline(ax / mm, y / mm, q)
        old = np.maximum(old, soft(.5, -.2, dist - wid * np.sin(np.pi * np.clip(l_, .02, .98)) ** .7) * a)
    col = lay(col, deep * np.array([.80, .66, .66]), old * fr)
    # 耳朵里
    if ear.any():
        e0 = f.v[f.tag == 1]
        (y0, y1), (z0, z1) = [np.percentile(e0[:, i], [2, 98]) for i in (1, 2)]
        p_, q_ = (z - (z0 + z1) / 2) / (z1 - z0) * 2, (y - (y0 + y1) / 2) / (y1 - y0) * 2   # 耳朵里的位置：p 往前，q 往上，都是 -1..1
        th = np.arctan2(q_ - .12, p_ - .05)
        ring = np.hypot((p_ - .05) / .60, (q_ - .12) / .62)
        back_ = np.where(th < 0, th + 2 * np.pi, th)     # 从前上角绕过顶、绕过后头，一直到耳垂上头：一笔耳轮的里沿，中间重两头轻
        arc = np.clip((back_ - .9) / (4.5 - .9), 0, 1)
        helix = soft(.13, .05, np.abs(ring - 1) - .05 * np.sin(np.pi * arc)) * np.sin(np.pi * np.clip(arc, 0, 1)) ** .5
        bowl = soft(1.12, .88, np.hypot((p_ - .22 - .10 * q_) / .30, (q_ + .10) / .42))       # 耳甲腔：一块利落的影，靠前
        face_ = ear * soft(.05, .35, np.abs(at[..., 3]) / np.maximum(np.linalg.norm(at[..., 3:6], axis=-1), 1e-6))
        w = np.maximum(bowl, helix * .8) * face_
        col = lay(col, deep, bowl * face_ * .40)
        col = lay(col, deep * np.array([.62, .46, .46]), helix * face_ * .62)
        col = lay(col, rgb("#EFA08E"), soft(.5, 1.25, ring) * face_ * .30)                       # 耳廓薄，透着血色
    # 头皮：头发贴着的地方涂成发根的颜色，发束之间开了缝，露出来的也是一片深的，不是一块块肉色
    if g.get("hair"):
        near = cKDTree(g["hair"][0]).query(np.where(hit[..., None], P, 1e3)[4::8, 4::8].reshape(-1, 3))[0].reshape(size // 8, size // 8)
        # 正对着人的那片额头要再往上一厘米才许涂：刘海分开的缝里露的是额头，涂上就是一块脏
        # 往里收六毫米：发际线外头一点不碰，不然额头上描出一道黑边
        p8 = P[4::8, 4::8]
        step = np.median(np.linalg.norm(np.diff(p8, axis=1), axis=-1)[hit[4::8, 4::8][:, 1:] & hit[4::8, 4::8][:, :-1]])
        near = ndimage.grey_dilation(np.minimum(near, .05), size=2 * int(np.ceil(6 * mm / step)) + 1)
        near = ndimage.zoom(ndimage.gaussian_filter(near, .8), 8, order=1)
        back = np.maximum(soft(ec[1] + 44 * mm, ec[1] + 54 * mm, y) * np.maximum(soft(ec[1] + 54 * mm, ec[1] + 62 * mm, y), soft(.80, .60, nz)), (1 - soft(ear_z(f) + 2 * mm, ear_z(f) + 10 * mm, z)) * soft(ec[1] - 30 * mm, ec[1] - 20 * mm, y)) * ~ear
        col = lay(col, rgb(c["hair"]) * .62, soft(11 * mm, 7 * mm, near) * back * .94)
    save(col, os.path.join(out, name + "_skin.png"))
    # ---- 明暗 ----
    bias = np.zeros((size, size))
    # 光从人的左手（+x）来：鼻子右边落一小块三角影，左边是亮的
    s, h = -x / mm, (y - tip[1]) / mm
    tall, wide = (9, 6.2) if girl else (15, 7.0)
    edge = wide * np.clip(1 - np.clip((h + 3.0) / tall, 0, 1) ** 1.25, 0, 1)
    tri = soft(-.4, .8, s) * soft(edge + .7, edge - .7, s) * soft(-6.0, -4.2, h) * (h < tall - 3)
    bias -= tri * .5 * fr
    # 远眼底下那块三角亮（伦勃朗光）
    bias += np.exp(-(((-x - ec[0] + 3 * mm) / (13 * mm)) ** 2 + ((y - ec[1] + 24 * mm) / (11 * mm)) ** 2)) * .20 * fr
    bias -= np.exp(-(((-x - ec[0]) / (24 * mm)) ** 2 + ((y - ec[1] - 6 * mm) / (11 * mm)) ** 2)) * .10 * fr
    fixed = np.ones((size, size))
    fixed -= .8 * np.exp(-(((x / (4.6 * mm)) ** 2) + ((y - tip[1] + 5.4 * mm) / (1.5 * mm)) ** 2) ** 2) * fr         # 鼻底
    if ear.any():
        fixed -= w * .55
    if g.get("hair"):
        fixed *= 1 - fringe(P, at[..., 3:6], hit, g["hair"], mm) * soft(tip[1] - 4 * mm, tip[1] + 8 * mm, y)   # 鬓角的发梢在腮上投的碎影不要
    shine = np.exp(-(((x - .6 * mm) / (1.5 * mm)) ** 2 + ((y - tip[1] - 1.6 * mm) / (2.0 * mm)) ** 2)) * fr
    shine += .55 * np.exp(-((x - .5 * mm) / (1.1 * mm)) ** 2) * soft(8 * mm, 14 * mm, y - tip[1]) * soft(32 * mm, 20 * mm, y - tip[1]) * fr
    shine += .8 * np.exp(-((((x + 1.0 * mm) / (3.2 * mm)) ** 2) + ((dy + 2.7) / .75) ** 2) ** 1.5) * k * fr
    # 脸红：两颊到鼻梁横着一条，上头几道斜短线（A：0 到半是底，半往上是线）
    band = np.exp(-(((ax - ec[0] - 2 * mm) / (20 * mm)) ** 2 + ((y - ec[1] + 23 * mm) / (8.5 * mm)) ** 2)) + .55 * np.exp(-((x / (24 * mm)) ** 2 + ((y - ec[1] + 20 * mm) / (5 * mm)) ** 2))
    hatch = np.zeros_like(x)
    for q in range(5):
        cx = ec[0] + (q - 2) * 5.0 * mm
        t_, l_ = seg(ax / mm, y / mm, ((cx - 1.6 * mm) / mm, (ec[1] - 27.5 * mm) / mm), ((cx + 1.6 * mm) / mm, (ec[1] - 20 * mm + abs(q - 2) * -.8 * mm) / mm))[::1]
        hatch = np.maximum(hatch, soft(.55, .25, t_ - .35 * np.sin(np.pi * l_)))
    red = np.where(hatch > .02, .5 + .5 * hatch, np.clip(band, 0, 1) * .49) * fr
    save(np.stack([bias * .5 + .5, fixed, shine, red], -1), os.path.join(out, name + "_mask.png"))
    # ---- 眼 ----
    iris(c).save(os.path.join(out, name + "_iris.png"))
    ink.draw(c["ink"], os.path.join(out, name + "_ink.png"))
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
    r["look"] = dict(brow=c["brow"], skin=c["skin"], hair=c["hair"], lip=c["lip"])
    return r


def polyline(x, y, q):
    """点到一条折线的距离、走到几成。"""
    q = np.array(q, float)
    s = np.concatenate([[0], np.cumsum(np.hypot(*np.diff(q, axis=0).T))])
    best, at = np.full(x.shape, 1e9), np.zeros(x.shape)
    for i in range(len(q) - 1):
        d, t = seg(x, y, q[i], q[i + 1])
        k = d < best
        best, at = np.where(k, d, best), np.where(k, (s[i] + t * (s[i + 1] - s[i])) / s[-1], at)
    return best, at


def creases(c, ec, ew, eh, tip, mw, my):
    """岁数画在哪几条线上（毫米，只算一边）：法令、眼袋、鱼尾、抬头纹、腮边。动画里的大人就靠这几笔，不铺皱纹。返回 [折线, 半宽, 多重]。"""
    out = []
    if c.get("laugh"):
        a, b = np.array([10.5 + 9 * max(c.get("nose", 1) - 1, 0), tip[1] - 1.5]), np.array([mw + 7.5, my - 1.5])   # 鼻子宽的，法令让开鼻翼
        n = c.get("laugh_long", 1)
        out.append(([a + (b - a) * t * n + [2.2 * np.sin(np.pi * t), 0] for t in np.linspace(.05, 1, 9)], .42, c["laugh"]))
    if c.get("bag"):
        out.append(([(ec[0] + ew * t, ec[1] - eh - 5.2 - 2.0 * np.sqrt(max(0, 1 - (t * 1.25 + .3) ** 2))) for t in np.linspace(-.92, .42, 9)], .34, c["bag"]))
    for i in range(3):
        if c.get("crow"):
            t = np.radians([20, 2, -18][i])
            p = np.array([ec[0] + ew + 4.5, ec[1] + [4, .5, -3][i]])
            out.append(([p, p + np.array([np.cos(t), np.sin(t)]) * [6.0, 7.5, 6.0][i]], .32, c["crow"]))
    for i in range(2):
        if c.get("fore"):
            out.append(([(t, ec[1] + 40 + i * 8 + 1.6 * np.cos(t / 7)) for t in np.linspace(-1, 19 - i * 3, 9)], .32, c["fore"]))
    if c.get("jowl"):
        out.append(([(mw + 5 + 2 * t, my - 9 - 9 * t) for t in np.linspace(0, 1, 5)], .36, c["jowl"]))
    if c.get("frown"):
        out.append(([(4.2, ec[1] + 15), (3.6, ec[1] + 22)], .34, c["frown"]))
    return out


def fringe(P, N, hit, hair, mm, n=512):
    """刘海落在脸上的影：从每个点朝前上方打几根射线，碰上头发就在影里。先在小图上算，放大再把边收利落。"""
    import bpy  # noqa: F401
    from mathutils import Vector
    from mathutils.bvhtree import BVHTree
    v, t = hair
    tree = BVHTree.FromPolygons(v.tolist(), t.tolist())
    k = P.shape[0] // n
    p, nn, h = P[k // 2::k, k // 2::k], N[k // 2::k, k // 2::k], hit[k // 2::k, k // 2::k]
    out = np.zeros((n, n), np.float32)
    rays = [Vector(d).normalized() for d in ((0, .62, .78), (.05, .57, .80), (-.05, .57, .80), (0, .52, .84))]
    top = P[hit][:, 2].max()
    for i, j in zip(*np.where(h & (p[..., 2] > top - 95 * mm))):
        o = Vector(p[i, j] + nn[i, j] * .0012)
        out[i, j] = sum(tree.ray_cast(o, r, .06)[0] is not None for r in rays) / len(rays)
    big = ndimage.zoom(ndimage.gaussian_filter(out, 1.1), k, order=1)
    return soft(.38, .62, big)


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
    # 上半映着一弯天光，下半几道放射的碎亮
    sky = np.exp(-((r - .70) / .10) ** 2) * soft(.10, .55, y) * soft(1.0, .3, np.abs(x + .1) / .75)
    col += (np.array([.30, .34, .46]) * sky[..., None]) * .55
    ray = np.clip(wave(f1[::2], th) * 1.6 - .35, 0, 1) * soft(.42, .60, r) * soft(.92, .78, r) * soft(-.05, -.45, y)
    col += (d - col) * (ray * .75)[..., None]
    al = soft(1.0, .965, r)
    return Image.fromarray((np.clip(np.dstack([col, al]), 0, 1) * 255 + .5).astype(np.uint8))
