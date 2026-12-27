"""发丝贴图：一张 1024 的图，发片（hair cards）都从这上头取。跑一次写出 client/art3d/figures/hair_cards.png。

四个通道各管一件事（着色器见 client/shaders/3d/hair_card.gdshader）：
  R  这根发丝的号（ID map）：一根一个深浅，近看才分得出丝
  G  发丝往旁边歪多少（flow map）：0.5 是正正往下，高光顺着它走
  B  露在外头几成（depth / cavity）：压在底下的丝暗
  A  有没有头发（alpha）
竖着是从根（上）到梢（下）。上面九成是十来条发片，按密度分四档；最底下一条横着铺，是发际线用的碎短发。
"""
import os
import sys

import numpy as np
from PIL import Image

N = 1024
SS = 2  # 先画大一倍再缩，发丝边上才干净
LOW = 0.875  # 这条线以下是发际线
# 名字、左、右、几根丝、梢上收多少、丝多粗、乱不乱。密度从实到稀：铺底、中层、碎层、飞丝
STRIPS = [
    ("full", 0.000, 0.140, 9, .62, 0, 0), ("full", 0.140, 0.280, 8, .66, 0, 0), ("full", 0.280, 0.400, 7, .58, 0, 0),
    ("mid", 0.400, 0.510, 6, .34, 0, 0), ("mid", 0.510, 0.620, 5, .28, 0, 0), ("mid", 0.620, 0.720, 5, .22, 0, 0),
    ("thin", 0.720, 0.800, 22, .55, 2.0, 1.6), ("thin", 0.800, 0.880, 17, .45, 2.0, 2.0),
    ("fly", 0.880, 0.940, 5, .30, 1.7, 2.6), ("fly", 0.940, 1.000, 4, .20, 1.7, 3.2),
]


def of(kind):
    """这一档有哪几条：[(左, 右), ...]，左右各让出一点，免得缩小以后串到隔壁。"""
    return [(a + .004, b - .004) for k, a, b, *_ in STRIPS if k == kind]


def paint(im, x, w, y0, id_, dep, x0, x1, over=True):
    """画一根。x、w 是每一行的中心和半宽（像素）。后画的盖在先画的上头。"""
    n = len(x)
    pad = int(np.ceil(w.max())) + 2
    cols = np.arange(-pad, pad + 1)
    c = np.floor(x).astype(int)[:, None] + cols[None]
    d = (c + .5 - x[:, None])
    a = np.clip(w[:, None] + .5 - np.abs(d), 0, 1) * (w[:, None] > .12)
    ok = (c >= x0) & (c < x1)
    r = np.repeat(np.arange(y0, y0 + n)[:, None], len(cols), 1)[ok]
    c, a, d = c[ok], a[ok], (d / np.maximum(w[:, None], .5))[ok]
    slope = np.repeat(np.gradient(x)[:, None], len(cols), 1)[ok]
    old = im[r, c]
    new = np.stack([np.full(len(a), id_), .5 + np.clip(slope * 1.6, -.5, .5), dep * (1 - .30 * np.clip(np.abs(d), 0, 1) ** 2), np.ones(len(a))], 1)
    m = a[:, None]
    # 颜色按盖住的份数混；底下是空的就直接写，不混进黑
    im[r, c, :3] = np.where(old[:, 3:] < .02, new[:, :3], old[:, :3] * (1 - m) + new[:, :3] * m)
    if over:                                          # over=False 只在已经有头发的地方上色，不添新的边
        im[r, c, 3] = np.maximum(old[:, 3], old[:, 3] * (1 - a) + a)


def lock(im, r, x0, x1, tufts, open_at):
    """实的那一档：画成一整束，不是一堆丝。日漫的头发先看束、再看束里几道沟，丝只在沟边上和梢头露几根。
    以前这一档是一百多根丝挨着画，丝和丝的缝漏底，凑近了梢头全是锯齿；高光照着每根丝错位，碎成一片划痕。
    tufts 是分几小绺（宽窄差得开：两三道宽的带几道窄的），open_at 是走到几成绺和绺之间才岔开。"""
    S = N * SS
    H = int(S * LOW) - 8
    a, b = x0 * S + 2, x1 * S - 2
    t = np.linspace(0, 1, H)[:, None]
    u = ((np.arange(int(a), int(b)) + .5 - a) / (b - a))[None]
    wide = r.uniform(.35, 1, tufts) ** 2 + .12
    cut = np.r_[0, np.cumsum(wide) / wide.sum()]
    # 沟不是直的：顺着往下慢慢摆，越到梢越往束中间收
    sway = [r.uniform(0, 6.28, 2) for _ in cut]
    line = [c + (0 if k in (0, tufts) else 1) * .10 * wide.min() * (np.sin(t * 3.1 + sway[k][0]) + .5 * np.sin(t * 7.3 + sway[k][1])) for k, c in enumerate(cut)]
    rgb, al = np.zeros((H, u.shape[1], 3), np.float32), np.zeros((H, u.shape[1]), np.float32)
    px = 1 / (b - a)
    tone = .5 + .26 * np.linspace(-1, 1, tufts)[r.permutation(tufts)]
    for k in range(tufts):
        l, h = line[k], line[k + 1]
        x = (u - l) / np.maximum(h - l, 1e-3) * 2 - 1                         # 这一绺里横着走到哪，-1..1
        end = r.uniform(.90, 1.0)
        half = 1 - np.clip((t - open_at) / (end - open_at), 0, 1) ** 1.5       # 岔开以后各收各的尖
        m = np.clip((half - np.abs(x)) * (h - l) / 2 / px + .5, 0, 1) * (t < end)
        if open_at > 0:
            m = np.where(t < open_at, 1.0, m)
        # 绺里头：几道细丝，深浅只差一点；沟边上暗，中间鼓着的亮
        f = r.uniform(-1, 1, 9)
        fine = np.interp(x + .10 * np.sin(t * 4 + k), np.linspace(-1.1, 1.1, 9), f)
        inn = (l <= u) & (u < h)
        rgb[inn] = np.stack(np.broadcast_arrays(tone[k] + .10 * fine, .5 + (np.gradient((l + h)[:, 0] / 2) * (b - a) * 1.6)[:, None] + 0 * x, 1 - .50 * np.clip(np.abs(x), 0, 1) ** 2.6 * np.clip(t * 5, .4, 1) + 0 * x), -1)[inn]
        al[inn] = np.broadcast_to(m, al.shape)[inn]
    i0 = int(a)
    im[4:4 + H, i0:i0 + u.shape[1], :3], im[4:4 + H, i0:i0 + u.shape[1], 3] = rgb, al
    # 压在上头的几根丝：从半截长出来、收成尖，一根深、一根浅。这是「画头发」最后勾的那几笔
    for _ in range(int(tufts * 2.2)):
        n0, n1 = sorted(r.uniform(.02, .92, 2))
        if n1 - n0 < .22:
            continue
        q = np.linspace(0, 1, int((n1 - n0) * H))
        c = r.uniform(.06, .94)
        x = a + (b - a) * (c + .02 * np.sin(q * 4 + r.uniform(0, 6)))
        w = r.uniform(1.0, 2.2) * SS * np.sin(np.pi * np.clip(q, .02, .98)) ** .8 / 2
        dark = r.random() < .6
        paint(im, x, w, 4 + int(n0 * H), .30 if dark else .92, .42 if dark else 1.0, i0, i0 + u.shape[1], over=False)


def strip(im, r, x0, x1, count, pinch, thick, mess):
    S = N * SS
    H = int(S * LOW) - 8
    a, b = x0 * S + 10, x1 * S - 10
    t = np.linspace(0, 1, H)
    mid = (a + b) / 2
    # 先分小绺再分丝（clumping）：一绺里的丝往同一处收
    K = max(2, int(count / 9))
    kx = np.sort(r.uniform(-1, 1, K))
    kl = r.uniform(.80, 1.0, K)
    ph, am = r.uniform(0, 6.28, (K, 2)), r.uniform(.3, 1, K)
    for i in range(count):
        dep = (i + .5) / count
        u = r.uniform(-1, 1)
        k = int(np.argmin(np.abs(kx - u) + r.uniform(0, .10, K)))
        join = np.clip((t - .10) / .90, 0, 1) ** 1.2
        x = u + (kx[k] - u) * join * r.uniform(.55, .92)
        x = x * (1 - pinch * t ** 1.7)
        wave = .055 * mess * am[k] * np.sin(t * 5.2 + ph[k, 0]) + .030 * mess * r.uniform(.2, 1) * np.sin(t * r.uniform(7, 13) + r.uniform(0, 6.28))
        stray = (r.random() < .10 * mess) * r.uniform(-.5, .5) * np.clip((t - .35) / .65, 0, 1) ** 2
        x = np.clip(x + (wave + stray) * np.clip(t * 3, 0, 1), -1, 1)
        end = min(1.0, kl[k] * r.uniform(.86, 1.06))
        w = thick * r.uniform(.65, 1.25) * np.clip((end - t) / .30, 0, 1) ** .6 * SS / 2
        n = int(end * H)
        if n > 8:
            paint(im, (mid + x * (b - a) / 2)[:n], w[:n], 4, .5 + .5 * (r.random() - .5) * 1.8, .35 + .65 * dep ** .8, int(a) - 6, int(b) + 6)


def edge(im, r):
    """发际线：上头密、下头稀的短绒毛（baby hair），左右接得上。"""
    S = N * SS
    top, H = int(S * LOW) + 6, int(S * (1 - LOW)) - 12
    im[top - 4:top + int(H * .16)] = [.45, .5, .45, 1]
    for i in range(3300):
        q = i / 3300
        y = int(r.random() ** 1.7 * H * .62)
        ln = int(r.uniform(.22, .42) * H * (1.1 - .3 * y / H))
        ln = min(ln, H - y)
        t = np.linspace(0, 1, ln)
        x = r.uniform(0, S) + r.normal(0, 14) * t + r.normal(0, 16) * t ** 2
        w = np.clip(1 - t, 0, 1) ** .7 * r.uniform(.7, 1.15) * SS / 2 * 1.5
        for o in (-S, 0, S):
            if (x + o).max() > 0 and (x + o).min() < S:
                paint(im, x + o, w, top + y, r.uniform(.2, .8), .4 + .6 * q, 0, S)


def bleed(rgb, a):
    """空的地方填上最近的发丝颜色，缩小以后边上不发黑。"""
    from scipy.ndimage import distance_transform_edt
    i = distance_transform_edt(a < .05, return_distances=False, return_indices=True)
    return rgb[i[0], i[1]]


def make(path):
    r = np.random.default_rng(1222)
    S = N * SS
    im = np.zeros((S, S, 4), np.float32)
    for kind, a, b, count, pinch, thick, mess in STRIPS:
        if kind == "full":
            lock(im, r, a, b, count, pinch)
        elif kind == "mid":
            lock(im, r, a, b, count, pinch)
        else:
            strip(im, r, a, b, count, pinch, thick, mess)
    edge(im, r)
    im[..., :3] = bleed(im[..., :3], im[..., 3])
    q = im.reshape(N, SS, N, SS, 4)
    a = q[..., 3:]
    rgb = (q[..., :3] * (a + 1e-3)).sum((1, 3)) / (a + 1e-3).sum((1, 3))
    out = np.concatenate([rgb, a.mean((1, 3))], -1)
    Image.fromarray((np.clip(out, 0, 1) * 255 + .5).astype(np.uint8), "RGBA").save(path)


if __name__ == "__main__":
    here = os.path.dirname(os.path.abspath(__file__))
    make(sys.argv[1] if len(sys.argv) > 1 else os.path.join(here, "../../../client/art3d/figures/hair_cards.png"))
