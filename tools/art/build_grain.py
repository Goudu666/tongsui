#!/usr/bin/env python3
"""场景的细纹：砖、抹灰、石料、柏油、木纹、漆面、脏、帆布，八层一张，四边都接得上。
除了「脏」，每层都取自真东西的扫描（Poly Haven，CC0，名单在 SCANS），只留深浅和起伏，颜色还归各场景自己定。

    python3 tools/art/build_grain.py            # 写 client/art3d/grain/grain.png（4×2 格，每格 512）。头一回会下 40 MB 扫描图，存在 ~/.cache/tongsui-scans
    python3 tools/art/build_grain.py /tmp/看     # 另外把每层放大存一份，给人看

每层四个通道（surface.gdshader、indoor.gdshader 取）：
    R G  高低起伏折成的法线（0.5 是平的）
    B    深浅（0.5 是原色，往上亮、往下暗）
    A    高低，或者这一层自己的遮罩：砖 1 缝 0；漆面磕掉的地方 1；脏那层是往下淌的水印
脏那层（6）没有法线，四个通道是四种大小的噪声，着色器拿来代替现算的 noise。
用 numpy 和 PIL。种子写死，重跑一遍一样。
"""
import json
import os
import struct
import subprocess
import sys
import zlib

import numpy as np
from PIL import Image, ImageFilter

N = 512
ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
rng = np.random.default_rng(1222)
YY, XX = np.mgrid[0:N, 0:N].astype(np.float64)
FY = np.fft.fftfreq(N)[:, None]
FX = np.fft.fftfreq(N)[None, :]


def norm(a):
    return (a - a.min()) / (a.max() - a.min() + 1e-9)


def blur(a, sx, sy=None):
    """高斯糊，四边绕回来接上"""
    sy = sx if sy is None else sy
    k = np.exp(-2.0 * np.pi ** 2 * ((FX * sx) ** 2 + (FY * sy) ** 2))
    return np.real(np.fft.ifft2(np.fft.fft2(a) * k))


def cloud(sx, sy=None):
    """一团团的噪声，均值 0、标准差 1"""
    a = blur(rng.standard_normal((N, N)), sx, sy)
    return (a - a.mean()) / a.std()


def fract_cloud(s, octaves=4, gain=0.55, stretch=1.0):
    a = np.zeros((N, N))
    k = 1.0
    for _ in range(octaves):
        a += k * cloud(s * stretch, s)
        s *= 0.5
        k *= gain
    return (a - a.mean()) / a.std()


def step(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def cells(n, squash=1.0):
    """散点的格子：最近、第二近的距离（像素）和最近那点的编号"""
    p = rng.random((n, 2)) * N
    d1 = np.full((N, N), 1e9)
    d2 = np.full((N, N), 1e9)
    who = np.zeros((N, N), int)
    for i, (px, py) in enumerate(p):
        dx = np.abs(XX - px)
        dy = np.abs(YY - py) * squash
        dx = np.minimum(dx, N - dx)
        dy = np.minimum(dy, N * squash - dy)
        d = np.hypot(dx, dy)
        near = d < d1
        d2 = np.where(near, d1, np.minimum(d2, d))
        who = np.where(near, i, who)
        d1 = np.where(near, d, d1)
    return d1, d2, who


def pack(height, tone, mask, bump):
    """height 折成法线。图的 y 往下，世界的 v 往上，所以 G 不用反"""
    gx = (np.roll(height, -1, 1) - np.roll(height, 1, 1)) * 0.5 * bump
    gy = (np.roll(height, -1, 0) - np.roll(height, 1, 0)) * 0.5 * bump
    n = np.stack([-gx, gy], -1)
    n /= np.sqrt(1.0 + (n ** 2).sum(-1, keepdims=True))
    return np.concatenate([n * 0.5 + 0.5, np.clip(tone, 0, 1)[..., None], np.clip(mask, 0, 1)[..., None]], -1)


# 层 → 扫描图。https://polyhaven.com/a/<名字>，许可 CC0 1.0（docs/ASSETS.md 有出处）
SCANS = {"brick": "red_brick_03", "plaster": "painted_plaster_wall", "stone": "concrete_floor_worn_001", "asphalt": "asphalt_04",
         "wood": "wood_table_worn", "enamel": "green_metal_rust", "canvas": "rough_linen"}
CACHE = os.path.expanduser("~/.cache/tongsui-scans")


def scan(name, kind):
    """一张扫描图，0..1。kind：Diffuse 颜色、nor_gl 法线、Displacement 高低"""
    path = os.path.join(CACHE, "%s_%s.jpg" % (name, kind))
    if not os.path.exists(path):
        os.makedirs(CACHE, exist_ok=True)
        ask = ["curl", "-sSf", "-m", "120", "-A", "asset-fetch/1.0"]
        files = json.loads(subprocess.check_output(ask + ["https://api.polyhaven.com/files/" + name]))
        subprocess.check_call(ask + [files[kind]["1k"]["jpg"]["url"], "-o", path])
    return Image.open(path)


def blur_free(a, r):
    """随便多大的图都能糊一下（blur 只认 N×N）"""
    im = Image.fromarray(np.uint8(np.clip(a, 0, 1) * 255)).filter(ImageFilter.GaussianBlur(r))
    return np.asarray(im, float) / 255


def shrink(im, turn=False):
    im = im.convert("RGB").resize((N, N), Image.LANCZOS)
    return np.asarray(im.transpose(Image.ROTATE_90) if turn else im, float) / 255


def from_scan(name, tone_std, bump_std, mask, turn=False, flat=60.0, fine=0.7):
    """一层：B 是去掉大片色差的深浅，RG 是扫描的法线，力气都调到定好的大小。
    flat：比这还宽的明暗摊平（不然一格一格重复看得出来）；fine：最细的那点颗粒留几成，留满了远看就是一片麻"""
    rgb = shrink(scan(name, "Diffuse"), turn)
    lum = rgb @ np.array([0.30, 0.56, 0.14])
    t = lum - blur(lum, flat)
    soft = blur(t, 1.2)
    t = soft + (t - soft) * fine
    t = np.clip(t / t.std(), -3.2, 3.2)
    n = shrink(scan(name, "nor_gl"), turn)[..., :2] * 2 - 1
    if turn:                       # 图逆着转了九十度，法线也得跟着转
        n = np.stack([-n[..., 1], n[..., 0]], -1)
    n = n - n.mean((0, 1))
    n = np.clip(n / n.std() * bump_std, -0.6, 0.6)
    return np.concatenate([n * 0.5 + 0.5, (0.5 + t * tone_std)[..., None], np.clip(mask(t, rgb), 0, 1)[..., None]], -1)


def brick():
    """横 8 块、竖 16 皮：一块 64×32 像素（0.24×0.065 米），排法要和 surface.gdshader 对得上，所以砖缝自己排，
    每一块的面从扫描的砖墙上剪：找得到整块不带缝的地方就剪一块，缝里填扫描的灰"""
    name = SCANS["brick"]
    src = np.asarray(scan(name, "Diffuse").convert("RGB").resize((768, 768), Image.LANCZOS), float) / 255
    high = np.asarray(scan(name, "Displacement").convert("L").resize((768, 768), Image.LANCZOS), float) / 255
    nor = np.asarray(scan(name, "nor_gl").convert("RGB").resize((768, 768), Image.LANCZOS), float)[..., :2] / 255 * 2 - 1
    lum = src @ np.array([0.30, 0.56, 0.14])
    face = high > np.percentile(high, 38)
    w, h = 70, 38
    acc = np.pad(np.cumsum(np.cumsum(face, 0), 1), ((1, 0), (1, 0)))
    full = (acc[h:, w:] - acc[:-h, w:] - acc[h:, :-w] + acc[:-h, :-w]) / (w * h)
    # 剪的那一块里不能带着缝：缝比砖浅，最亮的那点和中间色差得越少越好
    glare = np.lib.stride_tricks.sliding_window_view(blur_free(lum, 2), (h, w))[::4, ::4]
    glare = np.percentile(glare.reshape(*glare.shape[:2], -1), 97, axis=2) - np.median(glare.reshape(*glare.shape[:2], -1), axis=2)
    cost = glare + (1 - full[::4, ::4]) * 0.5
    spots = np.argwhere(cost < np.percentile(cost, 4)) * 4
    warp_x = cloud(5) * 1.0 + cloud(1.6) * 0.5
    warp_y = cloud(5) * 1.0 + cloud(1.6) * 0.5
    y = (YY + warp_y) % N
    row = np.floor(y / 32).astype(int) % 16
    x = (XX + warp_x + (row % 2) * 32) % N
    col = np.floor(x / 64).astype(int) % 8
    pick = spots[rng.integers(0, len(spots), (16, 8))]
    sy = (pick[row, col, 0] + 3 + y % 32).astype(int)
    sx = (pick[row, col, 1] + 3 + x % 64).astype(int)
    skin = lum[sy, sx]
    each = np.array([[lum[p[0]:p[0] + h, p[1]:p[1] + w].mean() for p in r] for r in pick])
    each = (each - each.mean()) / (each.std() + 1e-6)
    fine = skin - blur(skin, 14)
    shift = rng.uniform(-1.4, 1.4, (16, 8))
    ex = np.minimum(x % 64, 64 - x % 64) * 1.875   # 换算成同样的毫米数
    ey = np.minimum(y % 32, 32 - y % 32) + shift[row, col]
    edge = np.minimum(ex, ey) + (blur(fine, 1.0) / fine.std()) * 0.9   # 边不是尺子画的
    body = step(2.2, 4.6, edge)
    crown = step(2.0, 9.0, edge)
    out = pack(body * 3.0 + crown * 1.1 + cloud(0.8) * 0.1, np.full((N, N), 0.5), body, 0.55)
    dent = nor[sy, sx] - nor.mean((0, 1))
    out[..., :2] = np.clip(out[..., :2] + dent / nor.std() * 0.030 * body[..., None], 0, 1)
    out[..., 2] = np.clip(0.5 + body * (each[row, col] * 0.045 + np.clip(fine / fine.std(), -3, 3) * 0.022) + (1 - body) * cloud(1.0) * 0.03, 0, 1)
    return out


def plaster():
    """A 是掉皮的先后：取自一面掉了灰、露出红砖的实墙（damaged_plaster），越早掉的越大，摊匀在 0..1。
    着色器里门槛写几，就露出几成，边是真墙上那种豁口（surface_body.gdshaderinc 的抹灰墙）"""
    def peel(t, c):
        rgb = shrink(scan("damaged_plaster", "Diffuse"))
        red = rgb[..., 0] - rgb[..., 2]
        red = (red - red.mean()) / red.std()
        f = blur(red, 2.0) * 0.55 + blur(red, 7.0) * 1.0 + blur(red, 26.0) * 1.6
        r = np.empty(N * N)
        r[np.argsort(f, axis=None, kind="stable")] = np.linspace(0, 1, N * N)
        return r.reshape(N, N)
    return from_scan(SCANS["plaster"], 0.030, 0.100, peel)


def stone():
    return from_scan(SCANS["stone"], 0.034, 0.100, lambda t, c: 0.5 + blur(t, 2.0) * 0.2)


def asphalt():
    return from_scan(SCANS["asphalt"], 0.060, 0.130, lambda t, c: 0.3 + t * 0.12)


def wood():
    # 木纹顺着 v 走（扫描是横的，转过来）。遮罩是深色的年轮
    return from_scan(SCANS["wood"], 0.050, 0.070, lambda t, c: step(0.5, 2.2, -blur(t, 0.8)), turn=True, flat=80.0)


def enamel():
    # 漆面、搪瓷、铁皮：磕掉漆、露出锈的地方当遮罩
    def rust(t, c):
        warm = c[..., 0] - c[..., 1]
        return step(0.02, 0.10, warm - np.median(warm))
    return from_scan(SCANS["enamel"], 0.024, 0.045, rust, fine=0.6)


def dirt():
    # 四种噪声：R 大团、G 中团、B 细点、A 往下淌的水印。都摊匀到 0..1（按排名），着色器里门槛写几就占几成
    def even(a):
        r = np.empty(N * N)
        r[np.argsort(a, axis=None, kind="stable")] = np.linspace(0, 1, N * N)
        return r.reshape(N, N)
    big = even(fract_cloud(52, 5, 0.5))
    mid = even(fract_cloud(17, 5, 0.6))
    fine = even(fract_cloud(5, 3, 0.7))
    drip = even(cloud(2.4, 90) + cloud(5, 60) * 0.7 + cloud(24, 40) * 0.9)
    return np.stack([big, mid, fine, drip], -1)


def canvas():
    return from_scan(SCANS["canvas"], 0.036, 0.100, lambda t, c: 0.5 + blur(t, 3.0) * 0.3)


def save(path, a):
    """自己写 PNG：不依赖 PIL，压出来的字节也稳"""
    a = np.round(np.clip(a, 0, 1) * 255).astype(np.uint8)
    h, w, _ = a.shape
    raw = b"".join(b"\0" + a[y].tobytes() for y in range(h))

    def chunk(t, d):
        return struct.pack(">I", len(d)) + t + d + struct.pack(">I", zlib.crc32(t + d))
    with open(path, "wb") as f:
        f.write(b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0))
                + chunk(b"IDAT", zlib.compress(raw, 9)) + chunk(b"IEND", b""))


LAYERS = [brick, plaster, stone, asphalt, wood, enamel, dirt, canvas]

if __name__ == "__main__":
    out = [f() for f in LAYERS]
    sheet = np.concatenate([np.concatenate(out[0:4], 1), np.concatenate(out[4:8], 1)], 0)
    path = os.path.join(ROOT, "client/art3d/grain/grain.png")
    os.makedirs(os.path.dirname(path), exist_ok=True)
    save(path, sheet)
    print(path, os.path.getsize(path) // 1024, "KB")
    if len(sys.argv) > 1:
        os.makedirs(sys.argv[1], exist_ok=True)
        for f, a in zip(LAYERS, out):
            n = np.dstack([a[..., 0] * 2 - 1, a[..., 1] * 2 - 1])
            lit = 0.75 + (n[..., 0] * -0.5 + n[..., 1] * 0.7) * 0.8 if f is not dirt else 1.0
            show = np.repeat((a[..., 2] * lit)[..., None], 3, -1)
            save(os.path.join(sys.argv[1], f.__name__ + ".png"), np.dstack([show, np.ones((N, N))]))
