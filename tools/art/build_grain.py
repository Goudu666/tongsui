#!/usr/bin/env python3
"""场景的细纹：砖、抹灰、石料、柏油、木纹、漆面、脏、帆布，八层一张，四边都接得上。

    python3 tools/art/build_grain.py            # 写 client/art3d/grain/grain.png（4×2 格，每格 512）
    python3 tools/art/build_grain.py /tmp/看     # 另外把每层放大存一份，给人看

每层四个通道（surface.gdshader、indoor.gdshader 取）：
    R G  高低起伏折成的法线（0.5 是平的）
    B    深浅（0.5 是原色，往上亮、往下暗）
    A    高低，或者这一层自己的遮罩：砖 1 缝 0；漆面磕掉的地方 1；脏那层是往下淌的水印
脏那层（6）没有法线，四个通道是四种大小的噪声，着色器拿来代替现算的 noise。
只用 numpy。种子写死，重跑一遍逐字节相同。
"""
import os
import struct
import sys
import zlib

import numpy as np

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


def brick():
    # 横 8 块、竖 16 皮：一块 64×32 像素（0.24×0.065 米）
    warp_x = cloud(5) * 1.0 + cloud(1.6) * 0.5
    warp_y = cloud(5) * 1.0 + cloud(1.6) * 0.5
    y = (YY + warp_y) % N
    row = np.floor(y / 32).astype(int) % 16
    x = (XX + warp_x + (row % 2) * 32) % N
    col = np.floor(x / 64).astype(int) % 8
    shift = rng.uniform(-1.4, 1.4, (16, 8))
    ex = np.minimum(x % 64, 64 - x % 64) * 1.875   # 换算成同样的毫米数
    ey = np.minimum(y % 32, 32 - y % 32) + shift[row, col]
    edge = np.minimum(ex, ey)
    body = step(2.2, 4.6, edge)
    crown = step(2.0, 9.0, edge)
    each = rng.standard_normal((16, 8))[row, col]
    tilt_x = rng.uniform(-1, 1, (16, 8))[row, col] * ((x % 64) / 64 - 0.5)
    tilt_y = rng.uniform(-1, 1, (16, 8))[row, col] * ((y % 32) / 32 - 0.5)
    pits = step(1.7, 2.5, cloud(1.3)) * body
    grit = cloud(0.7)
    h = body * 3.0 + crown * 1.1 + (tilt_x + tilt_y) * 1.3 * body - pits * 1.5 + grit * 0.10 + cloud(4) * 0.18
    tone = 0.5 + body * (each * 0.052 + cloud(9) * 0.022 + grit * 0.020 - pits * 0.16) + (1 - body) * (grit * 0.05)
    # 砖面上一道道拉坯的浅痕、几块泛白的碱
    tone += body * 0.018 * cloud(14, 0.8)
    salt = step(0.9, 2.2, fract_cloud(26)) * step(0.2, 1.0, cloud(1.2))
    tone += salt * 0.10
    return pack(h, tone, body, 0.55)


def plaster():
    trowel = cloud(26, 5) * 0.8 + cloud(9, 2.2) * 0.45
    sand = cloud(0.75)
    d1, d2, _ = cells(26)
    line = d2 - d1 + cloud(3) * 2.4 + cloud(1.2) * 0.9
    crack = (1 - step(0.4, 1.7, np.abs(line))) * step(0.35, 1.1, fract_cloud(46))
    pits = step(2.2, 2.9, cloud(1.0))
    h = trowel * 0.9 + sand * 0.22 - crack * 2.2 - pits * 1.2
    tone = 0.5 + trowel * 0.018 + sand * 0.016 - crack * 0.24 - pits * 0.10 + fract_cloud(40) * 0.020
    return pack(h, tone, norm(trowel + sand * 0.3), 0.50)


def stone():
    # 水泥、方砖：石子、气孔、磨过的面
    d1, d2, who = cells(900)
    size = rng.random(900)[who]
    chip = step(0.0, 2.5, (2.0 + size * 5.0) - d1)
    shade = rng.standard_normal(900)[who]
    pits = step(1.9, 2.6, cloud(1.1))
    sand = cloud(0.7)
    h = chip * 0.35 + sand * 0.28 - pits * 1.6 + cloud(18) * 1.0
    tone = 0.5 + chip * shade * 0.040 + sand * 0.026 - pits * 0.13 + fract_cloud(60) * 0.026
    return pack(h, tone, norm(cloud(3) + sand * 0.4), 0.50)


def asphalt():
    d1, d2, who = cells(2600)
    shade = rng.standard_normal(2600)[who]
    dome = np.clip(1 - d1 / 6.0, 0, 1)
    sand = cloud(0.7)
    h = dome * 2.0 + sand * 0.25
    tone = 0.5 + (dome - 0.45) * 0.17 + shade * 0.050 + sand * 0.02 + fract_cloud(60) * 0.02
    tone += (shade > 1.6) * step(0.4, 0.7, dome) * 0.18
    return pack(h, tone, dome, 0.60)


def wood():
    # 木纹顺着 v 走。横 512 = 0.5 米，竖 512 = 2 米
    bend = blur(rng.standard_normal((N, N)), 40, 90)
    bend = bend / bend.std() * 9.0
    x = XX + bend
    knots = np.zeros((N, N))
    for _ in range(5):
        kx, ky, r = rng.random() * N, rng.random() * N, rng.uniform(7, 13)
        dx = (XX - kx + N / 2) % N - N / 2
        dy = ((YY - ky + N / 2) % N - N / 2) * 1.7
        d = np.hypot(dx, dy)
        x += np.sign(dx) * 26 * np.exp(-d / (r * 2.2))
        knots = np.maximum(knots, np.exp(-(d / r) ** 2))
    # 年轮的疏密：一圈一圈，频率取整才接得上边
    ring = np.zeros((N, N))
    for f, k in ((9, 0.6), (17, 0.8), (31, 0.6), (53, 0.4)):
        ring += k * np.sin(2 * np.pi * (f * x / N + rng.random()) + cloud(60, 160) * 0.8)
    ring /= ring.std()
    fibre = cloud(0.7, 26)
    pore = step(1.5, 2.4, cloud(0.8, 9))
    dark = step(0.55, 1.7, ring)
    h = -dark * 0.9 - pore * 1.2 + fibre * 0.30 - knots * 1.5
    tone = 0.5 + ring * -0.034 + fibre * 0.026 - pore * 0.10 - knots * 0.20 + fract_cloud(70) * 0.02
    return pack(h, tone, np.clip(dark * 0.7 + knots, 0, 1), 0.42)


def enamel():
    # 漆面、搪瓷、铁皮：橘皮纹、细划痕、磕掉的几点
    peel = cloud(5) * 0.6 + cloud(2.2) * 0.35
    scratch = np.zeros((N, N))
    for _ in range(70):
        x0, y0 = rng.random(2) * N
        ang = rng.normal(0.5, 0.7)
        ln = rng.uniform(20, 130)
        k = rng.uniform(0.25, 1.0)
        n = int(ln * 2)
        t = np.linspace(0, ln, n)
        px = x0 + np.cos(ang) * t + np.sin(t / ln * 3) * 3
        py = y0 + np.sin(ang) * t
        w = k * np.sin(np.linspace(0, np.pi, n))
        ix, iy = np.floor(px).astype(int), np.floor(py).astype(int)
        fx, fy = px - ix, py - iy
        for ox, oy, a in ((0, 0, (1 - fx) * (1 - fy)), (1, 0, fx * (1 - fy)), (0, 1, (1 - fx) * fy), (1, 1, fx * fy)):
            np.maximum.at(scratch, ((iy + oy) % N, (ix + ox) % N), w * a)
    chip_field = cloud(3.2) + cloud(1.3) * 0.45
    chip = step(2.75, 3.05, chip_field)
    ring = step(2.45, 2.75, chip_field) - chip
    dust = cloud(0.8)
    h = peel * 0.45 - scratch * 0.9 - chip * 2.2 + dust * 0.05
    tone = 0.5 + peel * 0.010 + scratch * 0.13 + ring * 0.08 - chip * 0.05 + dust * 0.012 + fract_cloud(70) * 0.024
    return pack(h, tone, chip, 0.42)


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
    # 帆布、油毡、瓦：经纬线，粗布的疙瘩。64 根一格
    u = np.sin(2 * np.pi * 64 * XX / N)
    v = np.sin(2 * np.pi * 64 * YY / N)
    over = np.sign(np.sin(2 * np.pi * 32 * XX / N) * np.sin(2 * np.pi * 32 * YY / N))
    weave = np.where(over > 0, np.abs(u), np.abs(v))
    slub = cloud(12, 1.0) * 0.5 + cloud(1.0, 12) * 0.5
    fold = cloud(60, 22)
    h = weave * 0.8 + slub * 0.35 + fold * 2.2
    tone = 0.5 + (weave - 0.6) * 0.07 + slub * 0.030 + fold * 0.020
    return pack(h, tone, norm(slub), 0.45)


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
