#!/usr/bin/env python3
"""天上的云：一张横着接得上的贴图，三排。写 client/art3d/sky/clouds.png。
  python3 tools/art/build_clouds.py [--out=…]

为什么先画好：从前云是在着色器里一个点一个点拿圆拼的，一个点要算两百多回，手机上又费又只拼得出棉花团。
画好了摆一张贴图，一个点只查三四回，云也能一朵一朵捏。

三排（宽 2048、高 768，左右接得上，排和排之间留空，缩小了不串）：
  0   .. 384  近处的大积云：一团团往上鼓，底是平的
  384 .. 576  天边的一溜小云
  576 .. 768  高处的：鱼鳞云和几丝卷云
四个通道：R、G 是鼓起来的朝向（往右、往上，0.5 是平的），太阳走到哪儿着色器就从哪儿照；
  B 是沉不沉（1 敞亮，0 是窝里、底下）；A 是有没有云。
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image

W, H = 2048, 768
SS = 2                      # 先画大一倍再缩，边才不毛
ROWS = {"near": (0, 384), "far": (384, 576), "high": (576, 768)}   # 和 clouds.gdshaderinc 里的三排一样


def blur(a: np.ndarray, r: float) -> np.ndarray:
    """高斯，横着接得上、竖着不接"""
    fx = np.fft.rfftfreq(a.shape[1])
    a = np.fft.irfft(np.fft.rfft(a, axis=1) * np.exp(-2 * (np.pi * fx * r) ** 2), a.shape[1], axis=1)
    pad = int(r * 3) + 1
    b = np.pad(a, ((pad, pad), (0, 0)), mode="edge")
    fy = np.fft.fftfreq(b.shape[0])[:, None]
    b = np.fft.ifft(np.fft.fft(b, axis=0) * np.exp(-2 * (np.pi * fy * r) ** 2), axis=0).real
    return b[pad:-pad]


def fbm(h: int, w: int, cell: float, rng, octaves=5, squash=1.0) -> np.ndarray:
    """横着接得上的噪声，0..1。squash 大于 1 就是横着拉长"""
    out = np.zeros((h, w))
    amp, total = 1.0, 0.0
    for _ in range(octaves):
        nx = max(2, round(w / (cell * squash)))
        ny = max(2, int(np.ceil(h / cell)) + 2)
        g = rng.random((ny, nx))
        x = np.arange(w) * nx / w
        y = np.arange(h) / cell
        xi, yi = x.astype(int), y.astype(int)
        xf, yf = x - xi, (y - yi)[:, None]
        xf, yf = xf * xf * (3 - 2 * xf), yf * yf * (3 - 2 * yf)
        a, b = g[yi][:, xi % nx], g[yi][:, (xi + 1) % nx]
        c, d = g[(yi + 1) % ny][:, xi % nx], g[(yi + 1) % ny][:, (xi + 1) % nx]
        out += amp * ((a + (b - a) * xf) * (1 - yf) + (c + (d - c) * xf) * yf)
        total += amp
        amp *= 0.5
        cell = max(cell / 2, 2)
    return out / total


def smooth(a, b, x):
    t = np.clip((x - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)


def heap(rng, cx, base, w, h) -> list:
    """一朵积云是一堆圆球：大的定身量，往上一层层冒小的。越往顶上越鼓，底下是平的。返回 [x, y, z, r]"""
    balls = []
    towers = [(rng.uniform(-0.30, 0.30), 1.0)] + [(rng.uniform(-0.8, 0.8), rng.uniform(0.35, 0.75)) for _ in range(rng.integers(2, 5))]
    top = lambda u: max(t * np.exp(-((u - c) / (0.20 + 0.16 * t)) ** 2) for c, t in towers)
    n = int(10 + w / h * 5)
    for i in range(n):
        u = -1 + 2 * (i + rng.uniform(0.2, 0.8)) / n
        tall = h * max(0.16 * (1 - u * u), top(u) * (1 - abs(u) ** 3))
        r = np.clip(tall * rng.uniform(0.34, 0.50), h * 0.07, h * 0.30)
        y = r * 0.3
        while y < tall - r * 0.6:
            balls.append((cx + u * w / 2 + rng.normal(0, r * 0.35), base - y, rng.normal(0, r * 0.5), r * rng.uniform(0.85, 1.15)))
            y += r * 0.75
        balls.append((cx + u * w / 2, base - max(tall - r, r * 0.3), 0.0, r))
    out = list(balls)
    level = balls
    for k, (many, small) in enumerate([(9, 0.50), (7, 0.46), (4, 0.45)]):
        nxt = []
        for x, y, z, r in level:
            for _ in range(many):
                a = rng.uniform(-0.15, np.pi + 0.15)         # 只往上半边冒
                e = rng.uniform(0.0, 1.0)                    # 朝着看的人
                q = np.sqrt(max(0.0, 1 - e * e))
                rr = r * small * rng.uniform(0.6, 1.2)
                if rr < 2.2:
                    continue
                nxt.append((x + np.cos(a) * q * r * 0.86, y - np.sin(a) * q * r * 0.86, z + e * r * 0.86, rr))
        out += nxt
        level = nxt
    return out


def cast(balls, h, w) -> tuple:
    """从前头看过去，每个点上最靠前的是哪个球：深浅、朝向、有没有。横着绕回来"""
    z = np.full((h, w), -1e9)
    nx = np.zeros((h, w))
    ny = np.zeros((h, w))
    for x, y, zz, r in balls:
        y0, y1 = max(0, int(y - r)), min(h, int(y + r) + 2)
        if y1 <= y0:
            continue
        xs = np.arange(int(np.floor(x - r)), int(x + r) + 2)
        ys = np.arange(y0, y1)
        dx = (xs - x)[None, :] / r
        dy = (ys - y)[:, None] / r
        d2 = dx * dx + dy * dy
        inside = d2 < 1
        top = np.where(inside, zz + r * np.sqrt(np.maximum(0, 1 - d2)), -1e9)
        idx = np.ix_(ys, xs % w)
        win = top > z[idx]
        z[idx] = np.where(win, top, z[idx])
        nx[idx] = np.where(win, np.broadcast_to(dx, d2.shape), nx[idx])
        ny[idx] = np.where(win, np.broadcast_to(-dy, d2.shape), ny[idx])
    return z, nx, ny, (z > -1e8).astype(float)


def warp(a, dx, dy):
    """照一张小小的偏移图挪一挪：球的圆边就毛了"""
    h, w = a.shape
    yy, xx = np.mgrid[0:h, 0:w]
    x = xx + dx
    y = np.clip(yy + dy, 0, h - 1.001)
    x0, y0 = np.floor(x).astype(int), y.astype(int)
    fx, fy = x - x0, y - y0
    y1 = np.minimum(y0 + 1, h - 1)
    return (a[y0, x0 % w] * (1 - fx) + a[y0, (x0 + 1) % w] * fx) * (1 - fy) + (a[y1, x0 % w] * (1 - fx) + a[y1, (x0 + 1) % w] * fx) * fy


def finish(balls, bases, h, w, rng, big) -> np.ndarray:
    """球 → 四个通道。big 是一朵大概多大（像素），细节的粗细照它"""
    z, nx, ny, a = cast(balls, h, w)
    # 朝向：小球的鼓包一半、整团的鼓包一半。全用小球的，亮面碎成一地珠子
    flat = np.where(a > 0, z, np.nan)
    lo = np.nanpercentile(flat, 2)
    body = blur(np.where(a > 0, z - lo, 0.0), big * 0.045)
    mass = blur(a, big * 0.045) + 1e-3
    body = body / mass * smooth(0.0, 0.6, mass)
    gy, gx = np.gradient(blur(body + a * big * 0.12, big * 0.03))
    k = 1.0 / np.sqrt(1 + (gx * 2.2) ** 2 + (gy * 2.2) ** 2)
    mx, my = -gx * 2.2 * k, gy * 2.2 * k
    ox, oy = nx * 0.42 + mx * 0.78, ny * 0.42 + my * 0.78
    ox, oy = blur(ox * a, big * 0.009), blur(oy * a, big * 0.009)
    # 窝里、底下：比四周凹的地方沉；越靠底越沉
    near = blur(np.where(a > 0, z - lo, 0.0), big * 0.02) / (blur(a, big * 0.02) + 1e-3)
    sunk = np.where(a > 0, near - (z - lo), 0.0) / big
    open_ = 1 - np.clip(blur(sunk, big * 0.004) * 9.0, 0, 0.5)
    yy = np.arange(h)[:, None]
    rise = np.zeros((h, w))
    alpha = a.copy()
    xx = np.arange(w)
    soft = fbm(h, w, big * 0.05, rng)
    for cx, base, cw, ch in bases:
        dx = (xx - cx + w / 2) % w - w / 2
        mine = np.abs(dx) < cw * 0.56
        up = (base - yy) / ch
        rise[:, mine] = np.maximum(rise[:, mine], np.broadcast_to(up, (h, w))[:, mine])
        # 底是平的，可是洇开：往下一点点淡掉
        fade = smooth(-0.10, 0.05, (up + (soft - 0.5) * 0.16))
        alpha[:, mine] *= fade[:, mine]
    open_ *= 0.30 + 0.70 * smooth(0.0, 0.46, rise)
    # 边毛一点：大的推一推，小的再推一推
    d1 = fbm(h, w, big * 0.045, rng, 4) - 0.5
    d2 = fbm(h, w, big * 0.045, rng, 4) - 0.5
    amp = big * 0.05
    chans = [warp(c, d1 * amp, d2 * amp) for c in (ox, oy, open_ * a, alpha)]
    al = blur(chans[3], 0.8)
    al = smooth(0.18, 0.75, al + (fbm(h, w, big * 0.018, rng, 3) - 0.5) * 0.5 * (1 - np.abs(2 * blur(chans[3], big * 0.006) - 1)))
    den = np.maximum(blur(chans[3], 1.2), 0.15)
    return np.stack([chans[0] / den, chans[1] / den, np.clip(chans[2] / den, 0, 1), al], -1)


def shrink(img: np.ndarray) -> np.ndarray:
    """缩一半，颜色按有没有云加权"""
    h, w = img.shape[0] // SS, img.shape[1] // SS
    a = img[..., 3:4]
    s = lambda x: x.reshape(h, SS, w, SS, -1).mean((1, 3))
    al = s(a)
    return np.concatenate([s(img[..., :3] * a) / np.maximum(al, 1e-3), al], -1)


def near_row(rng) -> np.ndarray:
    h, w = 384 * SS, W * SS
    base = h * 0.93
    balls, bases = [], []
    for u, cw, ch, up in [(0.14, 0.40, 0.66, 0.0), (0.425, 0.17, 0.30, 0.12), (0.68, 0.30, 0.48, 0.02), (0.90, 0.12, 0.20, 0.20)]:
        b = base - up * h
        balls += heap(rng, u * w, b, cw * w, ch * h)
        bases.append((u * w, b, cw * w, ch * h))
    return shrink(finish(balls, bases, h, w, rng, h * 0.6))


def far_row(rng) -> np.ndarray:
    h, w = 192 * SS, W * SS
    balls, bases = [], []
    x = 0.0
    while x < w * 0.97:
        cw = rng.uniform(0.06, 0.18) * w
        ch = rng.uniform(0.22, 0.62) * h * min(1.0, cw / w / 0.09)
        b = h * (0.90 - rng.uniform(0.0, 0.06))
        balls += heap(rng, x + cw / 2, b, cw, ch)
        bases.append((x + cw / 2, b, cw, ch))
        x += cw * rng.uniform(0.62, 1.10) + rng.choice([0.0, 0.0, 0.03]) * w
    return shrink(finish(balls, bases, h, w, rng, h * 0.42))


def high_row(rng) -> np.ndarray:
    h, w = 192, W
    # 鱼鳞云：一片片小鳞，近处大、远处小（往下越扁越密）。先在平地上撒，再照透视压过去
    yy, xx = np.mgrid[0:h, 0:w]
    v = 1.0 - yy / h                                   # 0 底 1 顶
    depth = 1.0 / (0.22 + 0.78 * v)                    # 越往下越远
    cells = 56
    gx = xx / w * cells
    gy = depth * 6.0
    n1 = fbm(h, w, 90, rng, 4, 2.6)
    n2 = fbm(h, w, 40, rng, 4, 2.0)
    wobx, woby = (n1 - 0.5) * 2.2, (n2 - 0.5) * 1.8
    px, py = gx + wobx + gy * 0.9, gy * 2.1 + woby
    ix, iy = np.floor(px).astype(int), np.floor(py).astype(int)
    best = np.full((h, w), 9.0)
    ddx = np.zeros((h, w))
    ddy = np.zeros((h, w))
    jx, jy, jr = rng.random((64, cells)), rng.random((64, cells)), rng.random((64, cells))
    for oy in (-1, 0, 1):
        for ox in (-1, 0, 1):
            cx, cy = ix + ox, iy + oy
            a, b = cy % 64, cx % cells
            dx = px - (cx + 0.5 + (jx[a, b] - 0.5) * 0.7)
            dy = py - (cy + 0.5 + (jy[a, b] - 0.5) * 0.7)
            d = np.hypot(dx, dy) / (0.55 + 0.45 * jr[a, b])
            win = d < best
            best = np.where(win, d, best)
            ddx, ddy = np.where(win, dx, ddx), np.where(win, dy, ddy)
    patch = smooth(0.46, 0.64, fbm(h, w, 150, rng, 4, 2.4))
    fish = 1 - smooth(0.40, 0.95, best + (fbm(h, w, 9, rng, 3) - 0.5) * 0.55)
    fish *= patch * smooth(0.02, 0.25, v) * (1 - smooth(0.82, 1.0, v))
    # 卷云：几丝，斜着拉长、一头勾起来
    q = fbm(h, w, 16, rng, 5, 9.0)
    sh = np.stack([np.roll(q[i], int((h - i) * 1.6)) for i in range(h)])
    wisp = smooth(0.46, 0.74, sh) * smooth(0.36, 0.58, fbm(h, w, 120, rng, 3, 2.0)) * smooth(0.05, 0.3, v) * (1 - smooth(0.80, 1.0, v)) * (1 - patch)
    a = np.clip(np.maximum(fish * 0.9, wisp * 0.75), 0, 1)
    nx = np.clip(ddx * 1.1, -1, 1) * fish
    ny = np.clip(ddy * 0.9, -1, 1) * fish
    return np.stack([nx, ny, 0.78 + 0.22 * fish, a], -1)


def main() -> None:
    out = Path(__file__).resolve().parents[2] / "client/art3d/sky/clouds.png"
    for a in sys.argv[1:]:
        if a.startswith("--out="):
            out = Path(a[6:])
    img = np.zeros((H, W, 4))
    img[..., :2] = 0.0
    img[..., 2] = 1.0
    for k, (name, make, seed) in enumerate([("near", near_row, 11), ("far", far_row, 5), ("high", high_row, 3)]):
        y0, y1 = ROWS[name]
        img[y0:y1] = make(np.random.default_rng(seed))
        # 上下各留 8 行空的，缩小了不串排
        edge = np.minimum(np.arange(y1 - y0), np.arange(y1 - y0)[::-1])[:, None]
        img[y0:y1, :, 3] *= smooth(6, 14, edge)
    img[..., :2] = img[..., :2] * 0.5 + 0.5
    out.parent.mkdir(parents=True, exist_ok=True)
    Image.fromarray((np.clip(img, 0, 1) * 255 + 0.5).astype(np.uint8), "RGBA").save(out)
    print(out, out.stat().st_size // 1024, "KB")


if __name__ == "__main__":
    main()
