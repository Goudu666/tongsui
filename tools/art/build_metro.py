#!/usr/bin/env python3
"""地铁站的画片总图：灯箱海报、车里的长条海报、售货机和冰柜的脸、马赛克腰线、地上的镶边和圆花、座椅布、周边图、提示牌。

  python3 tools/art/build_metro.py [--out client/art3d/metro/print.png] [--peek /tmp/print.png]

笔法和花饰总图（build_trim.py）一样，都是这里一笔一笔算出来的。哪一格在哪，和 client/scripts/metro3d/metro_print.gd 的 CUT 对着改。
"""
import argparse
import math
import random

from build_trim import GOLD, INK, ROOT, Pen, bloom, leaf, mix, render, spiral

W = H = 2048
CUT = {
    "poster": (0, 0, 2046, 768),          # 三列两行
    "mosaic": (0, 768, 2048, 96),         # 左右能接
    "inlay": (0, 864, 2048, 64),          # 左右能接
    "fabric": (0, 928, 2048, 96),         # 左右能接
    "tall": (0, 1024, 1200, 360),         # 六张
    "vend": (1200, 1024, 400, 360),       # 两样
    "fridge": (1600, 1024, 200, 360),
    "screen": (1800, 1024, 248, 200),
    "xray": (1800, 1224, 248, 160),
    "strip": (0, 1384, 2046, 100),        # 六张
    "area": (0, 1484, 564, 420),
    "compass": (564, 1484, 564, 564),
    "signs": (1128, 1484, 896, 112),      # 八个
    "goods": (0, 1904, 564, 144),
    "notice": (1128, 1596, 300, 420),
    "tram": (1428, 1596, 620, 452),
}

PALE = "#f8f1df"
RED, GRN, NAVY, PLUM, YEL, CREAM = "#d9485f", "#2E8B7A", "#2a4a63", "#4A3546", "#f2c84e", "#efd9a8"


def sub(p, x, y, w, h):
    c = p.c
    c.save(); c.rectangle(x, y, w, h); c.clip(); c.translate(x, y)
    return Pen(c, w, h)


def rays(p, x, y, col, a, n=24, r=900):
    for k in range(n):
        t = k * math.tau / n
        p.poly([(x, y), (x + math.cos(t) * r, y + math.sin(t) * r), (x + math.cos(t + math.pi / n) * r, y + math.sin(t + math.pi / n) * r)])
        p.fill(col, a)


def cloud(p, x, y, k, col, a=1.0):
    for dx, dy, r in ((-1.5, 0.15, 0.7), (-0.6, -0.25, 1.0), (0.5, -0.1, 0.85), (1.4, 0.2, 0.6)):
        p.disc(x + dx * k, y + dy * k, r * k, col, a)
    p.box(x - 2.1 * k, y + 0.1 * k, 4.1 * k, 0.75 * k, col, a)


def rope(p, x, y, l, t, ang):
    """一根麻花：三股拧着，亮边、芝麻"""
    c = p.c
    c.save(); c.translate(x, y); c.rotate(ang)
    n = 9
    for k in range(n + 1):
        u = -l / 2 + k * l / n
        fat = t * (1.0 - 0.55 * abs(2 * k / n - 1) ** 3)
        leaf(p, u - fat * 0.75, fat * 0.42, fat * 1.9, fat * 0.50, -0.62, "#8c4a1c")
        leaf(p, u - fat * 0.72, fat * 0.38, fat * 1.8, fat * 0.43, -0.62, "#d98a30")
        leaf(p, u - fat * 0.50, fat * 0.20, fat * 1.2, fat * 0.15, -0.62, "#f8cf80")
    rng = random.Random(int(x + y))
    for _ in range(26):
        leaf(p, rng.uniform(-l / 2, l / 2), rng.uniform(-t * 0.5, t * 0.5), 6, 1.8, rng.uniform(0, 3), "#fff3cf")
    c.restore()


def wheel(p, x, y, r, col, n=14):
    """桥上的摩天轮"""
    for k in range(n):
        a = k * math.tau / n
        p.poly([(x, y), (x + math.cos(a) * r, y + math.sin(a) * r)], False); p.line(col, 1.6, 0.8)
    for q, t in ((1.0, 4.5), (0.86, 1.6)):
        p.c.new_path(); p.c.arc(x, y, r * q, 0, math.tau); p.line(col, t)
    for k in range(n):
        a = k * math.tau / n
        p.disc(x + math.cos(a) * r, y + math.sin(a) * r + 4, 6.5, [RED, YEL, "#7fd0c0"][k % 3])
    p.disc(x, y, 8, RED)


def kite(p, x, y, k, ang, a, b):
    """沙燕"""
    c = p.c
    c.save(); c.translate(x, y); c.rotate(ang); c.scale(k, k)
    wing = [(-72, -30), (-40, -36), (0, -28), (40, -36), (72, -30), (66, 0), (40, 6), (14, 10), (-14, 10), (-40, 6), (-66, 0)]
    p.poly(wing); p.fill(a, keep=True); p.line(mix(a, INK, 0.5), 2.5)
    for s in (-1, 1):
        p.poly([(s * 3, 18), (s * 12, 20), (s * 36, 66), (s * 24, 60), (s * 14, 54)]); p.fill(b)
        p.disc(s * 42, -15, 11, PALE); p.disc(s * 42, -15, 6.5, b); p.disc(s * 42, -15, 2.6, YEL)
        for j in range(3):
            p.poly([(s * (22 + j * 15), -4), (s * (30 + j * 15), -7), (s * (28 + j * 15), 2)]); p.fill(PALE, 0.9)
    p.poly([(-13, -42), (13, -42), (10, 26), (-10, 26)]); p.fill(b)
    for s in (-1, 1):
        p.disc(s * 6, -34, 4, PALE); p.disc(s * 6, -34, 1.9, INK)
    bloom(p, 0, -6, 9, "peony")
    c.restore()


def books(p, x, y, w, n, seed, tall=70):
    rng = random.Random(seed)
    X = x
    while X < x + w - 8:
        t = rng.uniform(11, 21); h = rng.uniform(0.66, 1.0) * tall
        col = rng.choice([RED, GRN, NAVY, "#a8443c", "#c98a3a", PLUM, "#e9dcc0", "#5f8fa8"])
        p.box(X, y - h, t, h, col); p.box(X, y - h, 2.4, h, mix(col, "#ffffff", 0.35)); p.box(X + t - 2.4, y - h, 2.4, h, mix(col, INK, 0.35))
        g = GOLD if col != "#e9dcc0" else "#a8443c"
        p.box(X + 3, y - h * 0.86, t - 6, 2.4, g); p.box(X + 3, y - h * 0.24, t - 6, 2.4, g); p.box(X + t * 0.34, y - h * 0.70, t * 0.32, h * 0.30, g, 0.85)
        X += t + 1


def frame(p, col, t=7):
    p.c.rectangle(t * 1.6, t * 1.6, p.w - t * 3.2, p.h - t * 3.2); p.line(col, 2.2, 0.75)
    for x in (t * 1.6, p.w - t * 1.6):
        for y in (t * 1.6, p.h - t * 1.6):
            p.disc(x, y, 5, col)


def poster(p):
    w, h = p.w / 3, p.h / 2
    for i, fn in enumerate((_twist, _boat, _bookfair, _library, _talk, _kites)):
        q = sub(p, (i % 3) * w, (i // 3) * h, w, h)
        fn(q)
        q.grad(0, 0, 0, h, [(0, (1, 1, 1, 0.16)), (0.5, (1, 1, 1, 0)), (1, (0.1, 0.05, 0.15, 0.16))]); q.c.paint()      # 灯箱上亮下暗
        p.c.restore()


def _twist(p):
    w, h = p.w, p.h
    p.box(0, 0, w, h, RED); rays(p, w * 0.30, h * 0.56, "#e86a72", 0.55)
    p.disc(w * 0.30, h * 0.56, h * 0.36, "#f6dfb0"); p.disc(w * 0.30, h * 0.56, h * 0.325, "#fdf3da")
    p.c.new_path(); p.c.arc(w * 0.30, h * 0.56, h * 0.30, 0, math.tau); p.line(RED, 3)
    rope(p, w * 0.30, h * 0.42, h * 0.60, h * 0.15, -0.16); rope(p, w * 0.31, h * 0.56, h * 0.66, h * 0.16, 0.10); rope(p, w * 0.29, h * 0.71, h * 0.58, h * 0.15, -0.06)
    p.text("河沿麻花", w * 0.745, h * 0.41, h * 0.172, PALE)
    p.box(w * 0.56, h * 0.545, w * 0.35, 3, YEL)
    p.text("刚出锅  掰开是酥的", w * 0.745, h * 0.66, h * 0.078, "#fbe7a4")
    frame(p, "#fbe7a4")


def _boat(p):
    w, h = p.w, p.h
    p.grad(0, 0, 0, h * 0.66, [(0, "#1d2f52"), (0.55, "#3f5f8c"), (1, "#c98a86")]); p.c.rectangle(0, 0, w, h); p.c.fill()
    p.disc(w * 0.60, h * 0.22, h * 0.085, "#fbeec4"); p.disc(w * 0.585, h * 0.205, h * 0.07, "#fffbe8")
    rng = random.Random(4)
    for _ in range(40):
        p.disc(rng.uniform(0, w), rng.uniform(0, h * 0.35), rng.uniform(0.8, 1.8), "#fdf6dc", 0.8)
    X = 0
    while X < w:
        t = rng.uniform(18, 46); k = rng.uniform(0.10, 0.28) * h
        p.box(X, h * 0.60 - k, t, k, "#2b3c60")
        for a in range(int(t / 9)):
            for b in range(int(k / 11)):
                if rng.random() < 0.5:
                    p.box(X + 4 + a * 9, h * 0.60 - k + 5 + b * 11, 4, 5.5, "#f6cf7a")
        X += t + rng.uniform(0, 6)
    wheel(p, w * 0.24, h * 0.36, h * 0.25, "#f6e7c4")
    for s in (-1, 1):
        p.poly([(w * 0.24, h * 0.36), (w * 0.24 + s * h * 0.15, h * 0.62)], False); p.line("#f6e7c4", 5)
    p.box(0, h * 0.59, w, h * 0.022, "#f6e7c4"); p.box(0, h * 0.612, w, h * 0.012, RED)
    p.grad(0, h * 0.62, 0, h, [(0, "#8c7f9c"), (0.3, "#35587a"), (1, "#16304c")]); p.c.rectangle(0, h * 0.624, w, h); p.c.fill()
    for _ in range(70):
        y = rng.uniform(h * 0.64, h * 0.98); x = rng.uniform(0, w)
        p.box(x, y, rng.uniform(14, 60), 2.2, "#f6cf8c" if rng.random() < 0.5 else "#8fb4cc", 0.55)
    x, y, k = w * 0.33, h * 0.80, h * 0.0034        # 船
    p.poly([(x - 92 * k, y), (x + 104 * k, y - 4 * k), (x + 80 * k, y + 24 * k), (x - 74 * k, y + 24 * k)]); p.fill(PALE)
    p.poly([(x - 84 * k, y + 15 * k), (x + 88 * k, y + 15 * k), (x + 80 * k, y + 24 * k), (x - 74 * k, y + 24 * k)]); p.fill(RED)
    p.box(x - 66 * k, y - 26 * k, 128 * k, 26 * k, "#5a3b32")
    for j in range(8):
        p.box(x + (-60 + j * 15.4) * k, y - 21 * k, 11 * k, 15 * k, "#ffdc8c")
    p.box(x - 72 * k, y - 32 * k, 142 * k, 7 * k, "#c8473f"); p.box(x - 40 * k, y - 52 * k, 74 * k, 20 * k, "#7a4a3c"); p.box(x - 46 * k, y - 58 * k, 86 * k, 7 * k, "#c8473f")
    for j in range(5):
        p.disc(x + (-62 + j * 31) * k, y - 22 * k + 2, 4.4 * k, "#e8442f")
    p.text("海河夜游", w * 0.75, h * 0.42, h * 0.172, "#fff6df"); p.text("每晚七点半开船", w * 0.755, h * 0.77, h * 0.086, "#fbe0a0")
    frame(p, "#f3dc9a")


def _bookfair(p):
    w, h = p.w, p.h
    p.box(0, 0, w, h, CREAM)
    for k in range(14):
        p.box(k * w / 14, 0, w / 28, h, "#f5e4bd")
    p.poly([(0, h * 0.0), (w * 0.52, 0), (w * 0.52, h * 0.16), (0, h * 0.16)]); p.fill("#c8503f")      # 棚子
    for k in range(8):
        x = k * w * 0.065
        p.box(x, 0, w * 0.0325, h * 0.16, PALE)
        for j, col in ((0, PALE), (1, "#c8503f")):
            p.disc(x + w * (0.01625 + 0.0325 * j), h * 0.16, w * 0.01625, col)
    p.box(w * 0.03, h * 0.86, w * 0.47, h * 0.05, "#7a4a2c"); p.box(w * 0.03, h * 0.86, w * 0.47, h * 0.012, "#b57a44")
    books(p, w * 0.04, h * 0.86, w * 0.30, 0, 3, h * 0.40)
    for j, (t, col) in enumerate(((0.20, GRN), (0.17, RED), (0.185, NAVY), (0.14, "#c98a3a"))):
        p.box(w * (0.42 - t / 2), h * (0.81 - j * 0.052), w * t, h * 0.05, col); p.box(w * (0.42 - t / 2), h * (0.81 - j * 0.052), w * t, 3, mix(col, "#ffffff", 0.4)); p.box(w * (0.42 - t / 2) + w * 0.012, h * (0.822 - j * 0.052), w * t - w * 0.012, h * 0.026, "#f6efdc")
    c = p.c      # 趴在书上的猫
    c.save(); c.translate(w * 0.42, h * 0.605)
    c.scale(1.0, 0.62); p.disc(0, 0, 44, "#e08a3c"); c.scale(1.0, 1 / 0.62)
    p.disc(34, -12, 21, "#e9973f")
    for s in (-1, 1):
        p.poly([(34 + s * 18, -18), (34 + s * 15, -42), (34 + s * 3, -30)]); p.fill("#e08a3c")
        p.poly([(34 + s * 11, -14), (34 + s * 5, -11), (34 + s * 9, -10)]); p.fill(INK)
    p.disc(34, -6, 2.4, "#b2483c")
    for k in range(4):
        p.poly([(-30 + k * 14, -25), (-25 + k * 14, -25), (-29 + k * 14, -4)]); p.fill("#b8622a")
    c.new_path(); c.move_to(-40, 8); c.curve_to(-72, 10, -74, -20, -56, -22); c.set_line_cap(1); p.line("#e08a3c", 11)
    c.restore()
    p.text("旧书市集", w * 0.75, h * 0.41, h * 0.172, "#a8342c"); p.box(w * 0.58, h * 0.55, w * 0.35, 3, "#a8342c"); p.text("礼拜天  老城厢", w * 0.755, h * 0.67, h * 0.092, "#5a3a2c")
    frame(p, "#a8342c")


def _library(p):
    w, h = p.w, p.h
    p.box(0, 0, w, h, "#1f6e62"); p.box(0, h * 0.84, w, h, "#16524a")
    for j in range(3):      # 一面书墙
        y = h * (0.30 + j * 0.27)
        books(p, w * 0.03, y, w * 0.50, 0, 20 + j, h * 0.20)
        p.box(w * 0.02, y, w * 0.52, h * 0.022, "#8a5a34"); p.box(w * 0.02, y, w * 0.52, 3, "#c98f58")
    p.c.save()
    g = [(w * 0.30, h * 0.34), (w * 0.47, h * 0.86), (w * 0.10, h * 0.86)]
    p.poly(g); p.fill("#fdeeb0", 0.34); p.c.restore()
    p.poly([(w * 0.245, h * 0.34), (w * 0.355, h * 0.34), (w * 0.325, h * 0.17), (w * 0.275, h * 0.17)]); p.fill(YEL); p.poly([(w * 0.245, h * 0.34), (w * 0.27, h * 0.34), (w * 0.285, h * 0.17), (w * 0.275, h * 0.17)]); p.fill("#fbe39a")
    p.box(w * 0.297, 0, 4, h * 0.17, INK); p.disc(w * 0.30, h * 0.35, 9, "#fffbe4")
    p.box(w * 0.08, h * 0.86, w * 0.42, h * 0.035, "#b57a44"); p.box(w * 0.08, h * 0.895, w * 0.42, h * 0.02, "#6d4428")
    for s in (-1, 1):      # 桌上一本摊开的书、一杯茶
        p.poly([(w * 0.29, h * 0.85), (w * 0.29 + s * w * 0.075, h * 0.825), (w * 0.29 + s * w * 0.075, h * 0.785), (w * 0.29, h * 0.815)]); p.fill(PALE if s > 0 else "#e6dcc2")
        for k in range(3):
            p.poly([(w * 0.29 + s * w * 0.012, h * (0.825 + k * 0.007 - 0.004)), (w * 0.29 + s * w * 0.066, h * (0.805 + k * 0.007 - 0.004))], False); p.line("#9a8f80", 1.4)
    p.box(w * 0.42, h * 0.80, w * 0.032, h * 0.06, PALE); p.box(w * 0.42, h * 0.825, w * 0.032, h * 0.012, RED)
    p.text("来图书馆坐坐", w * 0.765, h * 0.40, h * 0.118, PALE); p.box(w * 0.60, h * 0.52, w * 0.33, 3, YEL); p.text("还书口二十四小时开着", w * 0.765, h * 0.64, h * 0.064, "#fbe7a4")
    frame(p, "#fbe7a4")


def _talk(p):
    w, h = p.w, p.h
    p.box(0, 0, w, h, YEL); rays(p, w * 0.29, h * 0.88, "#f8dc84", 0.9, 20)
    x, y, r = w * 0.29, h * 0.84, h * 0.58
    n = 15
    for k in range(n):      # 折扇
        a = math.pi + 0.30 + (math.pi - 0.60) * k / n
        e = math.pi + 0.30 + (math.pi - 0.60) * (k + 1) / n
        p.poly([(x + math.cos(a) * r * 0.36, y + math.sin(a) * r * 0.36), (x + math.cos(a) * r, y + math.sin(a) * r), (x + math.cos(e) * r, y + math.sin(e) * r), (x + math.cos(e) * r * 0.36, y + math.sin(e) * r * 0.36)])
        p.fill("#fffaf0" if k % 2 else "#ece0c6")
        p.poly([(x, y), (x + math.cos(a) * r * 0.37, y + math.sin(a) * r * 0.37)], False); p.line("#7a4428", 5)
    p.c.new_path(); p.c.arc(x, y, r, math.pi + 0.30, math.tau - 0.30); p.line(RED, 7)
    p.c.new_path(); p.c.arc(x, y, r * 0.36, math.pi + 0.30, math.tau - 0.30); p.line(RED, 4)
    p.c.new_path(); p.c.move_to(x - r * 0.66, y - r * 0.44); p.c.curve_to(x - r * 0.3, y - r * 0.52, x, y - r * 0.9, x + r * 0.5, y - r * 0.66); p.line("#4a3428", 6)
    for q in ((-0.52, -0.56), (-0.20, -0.66), (0.10, -0.82), (0.36, -0.66), (0.58, -0.56), (-0.02, -0.56), (0.24, -0.52)):
        bloom(p, x + q[0] * r, y + q[1] * r, h * 0.062, "plum")
    p.disc(x, y, 12, "#7a4428"); p.disc(x - 2, y - 2, 5, GOLD)
    p.box(x + w * 0.09, h * 0.84, w * 0.11, h * 0.07, "#6b2f22"); p.box(x + w * 0.09, h * 0.84, w * 0.11, 5, "#a8563c")      # 醒木
    p.text("听一段去", w * 0.765, h * 0.34, h * 0.165, "#a8242c"); p.box(w * 0.63, h * 0.47, w * 0.29, 3, "#a8242c"); p.text("相声大会  茶水另算", w * 0.775, h * 0.58, h * 0.070, "#5a2c1e")
    frame(p, "#a8242c")


def _kites(p):
    w, h = p.w, p.h
    p.grad(0, 0, 0, h, [(0, "#5fa9c8"), (0.6, "#bfe0e0"), (1, "#f4e6c0")]); p.c.rectangle(0, 0, w, h); p.c.fill()
    for q in ((0.12, 0.62, 20), (0.47, 0.20, 17), (0.90, 0.16, 20), (0.70, 0.80, 24)):
        cloud(p, w * q[0], h * q[1], q[2], "#ffffff", 0.9)
    for k, col in ((0.86, "#8fc19a"), (0.92, "#5f9f78")):
        p.c.new_path(); p.c.move_to(0, h)
        for i in range(41):
            p.c.line_to(w * i / 40, h * (k + 0.03 * math.sin(i * 0.5 + k * 30)))
        p.c.line_to(w, h); p.fill(col)
    for x, t in ((0.07, 1.0), (0.13, 0.7), (0.52, 0.8)):
        for dx, dy in ((-10, 0), (10, 2), (0, -14)):
            p.disc(w * x + dx * t, h * 0.84 + dy * t, 15 * t, "#3f8573" if dy >= 0 else "#62a884")
    for q in ((0.27, 0.40, 1.35, -0.16, RED, PLUM), (0.11, 0.24, 0.62, 0.25, GRN, INK), (0.45, 0.56, 0.60, 0.12, "#e9a63c", "#8c2f24")):
        p.c.new_path(); p.c.move_to(w * q[0], h * q[1]); p.c.curve_to(w * (q[0] + 0.02), h * 0.7, w * (q[0] - 0.04), h * 0.8, w * 0.30, h * 0.97); p.line("#fdf8ea", 1.8, 0.9)
        kite(p, w * q[0], h * q[1], q[2], q[3], q[4], q[5])
    p.text("放风筝喽", w * 0.76, h * 0.44, h * 0.172, "#4A3546"); p.text("三月  河边见", w * 0.76, h * 0.64, h * 0.085, "#a8342c")
    frame(p, "#4A3546")


def tall(p):
    """车门两边竖着的小画"""
    w = p.w / 6
    h = p.h
    for i, (bg, fg, t) in enumerate((("#c93f54", "#fdeec4", "河沿麻花"), ("#24405e", "#fbe7b0", "海河夜游"), ("#efd9a8", "#a8342c", "旧书市集"), ("#237565", "#fbeec0", "图书馆"), ("#f2c84e", "#a8242c", "听一段去"), ("#8cc6d6", "#4A3546", "放风筝喽"))):
        q = sub(p, i * w, 0, w, h)
        q.box(0, 0, w, h, bg); rays(q, w * 0.5, h * 0.76, mix(bg, "#ffffff", 0.16), 0.8, 16, 400)
        x, y = w * 0.5, h * 0.76
        if i == 0:
            q.disc(x, y, 62, "#fdf3da"); rope(q, x, y - 20, 112, 27, -0.15); rope(q, x, y + 16, 116, 28, 0.12)
        elif i == 1:
            wheel(q, x, y - 8, 58, "#f6e7c4", 12); q.box(0, y + 62, w, 6, PALE); q.box(0, y + 68, w, 40, "#1b3350")
            for k in range(9):
                q.box(10 + k * 21, y + 74 + (k * 7) % 12, 16, 2, "#f6cf8c", 0.8)
        elif i == 2:
            books(q, 18, h * 0.93, w - 36, 0, 9, 104); q.box(12, h * 0.93, w - 24, 8, "#7a4a2c")
        elif i == 3:
            q.poly([(x - 20, y - 52), (x + 20, y - 52), (x + 44, y), (x - 44, y)]); q.fill(YEL); q.box(x - 3, y, 6, 50, PALE); q.box(x - 30, y + 48, 60, 8, PALE); q.poly([(x - 44, y), (x + 44, y), (x + 74, y + 48), (x - 74, y + 48)]); q.fill("#fff3b8", 0.25)
        elif i == 4:
            for k in range(11):
                a = math.pi + 0.3 + (math.pi - 0.6) * k / 11; e = a + (math.pi - 0.6) / 11
                q.poly([(x + math.cos(a) * 30, y + 50 + math.sin(a) * 30), (x + math.cos(a) * 92, y + 50 + math.sin(a) * 92), (x + math.cos(e) * 92, y + 50 + math.sin(e) * 92), (x + math.cos(e) * 30, y + 50 + math.sin(e) * 30)]); q.fill("#fffaf0" if k % 2 else "#e6d8ba")
            for s in (-1, 0, 1):
                bloom(q, x + s * 42, y - 8 - (18 if s == 0 else 0), 16, "plum")
            q.disc(x, y + 50, 8, "#7a4428")
        else:
            cloud(q, w * 0.3, h * 0.92, 15, "#ffffff"); cloud(q, w * 0.8, h * 0.60, 12, "#ffffff"); kite(q, x, y - 4, 1.05, -0.15, RED, PLUM)
        n = len(t)
        q.text(t, x, h * 0.13, 46 if n < 4 else 41, fg, True, True)
        q.c.rectangle(7, 7, w - 14, h - 14); q.line(fg, 2, 0.7)
        p.c.restore()


def strip(p):
    """车窗上头的长条"""
    w, h = p.w / 6, p.h
    for i, (bg, fg, a, b) in enumerate(((RED, PALE, "河沿麻花", "刚出锅"), ("#24405e", "#fbe7b0", "海河夜游", "七点半开船"), (CREAM, "#a8342c", "旧书市集", "礼拜天老城厢"), (GRN, PALE, "来图书馆坐坐", "借书不要钱"), (YEL, "#a8242c", "听一段去", "相声大会"), (PLUM, "#f6c6ce", "放风筝喽", "三月河边见"))):
        q = sub(p, i * w, 0, w, h)
        q.box(0, 0, w, h, bg)
        for k in range(5):
            q.disc(w * 0.13, h * 0.95, h * (0.95 - k * 0.17), mix(bg, fg, 0.10 + k * 0.09))
        x, y = w * 0.145, h * 0.52
        if i == 0:
            rope(q, x, y, 76, 21, -0.2)
        elif i == 1:
            wheel(q, x, y, 34, "#f6e7c4", 10)
        elif i == 2:
            books(q, 14, h * 0.9, 74, 0, 5, 66)
        elif i == 3:
            q.poly([(x - 12, 18), (x + 12, 18), (x + 28, 54), (x - 28, 54)]); q.fill(YEL); q.box(x - 2, 54, 4, 26, PALE); q.box(x - 18, 78, 36, 5, PALE)
        elif i == 4:
            bloom(q, x, y, 34, "peony")
        else:
            kite(q, x, y, 0.55, -0.15, RED, INK)
        q.text(a, w * 0.60, h * 0.37, h * (0.37 if len(a) < 6 else 0.30), fg); q.text(b, w * 0.60, h * 0.76, h * 0.20, fg, False)
        q.box(0, 0, w, 4, fg, 0.7); q.box(0, h - 4, w, 4, fg, 0.7)
        p.c.restore()


def mosaic(p):
    """柱子、墙腰上的一道碎瓷：浪和四瓣花，一格 128"""
    w, h = p.w, p.h
    p.box(0, 0, w, h, "#d9d0bd")
    s = 8
    rng = random.Random(2)
    for i in range(int(w / s)):
        for j in range(int(h / s)):
            u = (i % 16 - 7.5) / 8; v = (j - 5.5) / 6
            x = i * s / w * math.tau
            r = math.hypot(u * 8, v * 6)
            odd = (i // 16) % 2
            col = "#f1e9d6"
            if j in (0, 11):
                col = "#2f6f78"
            elif j in (1, 10):
                col = "#e6b74c" if i % 2 else "#d99a34"
            elif odd:
                a = math.atan2(v * 6, u * 8)
                if r < 1.3:
                    col = "#f0c04a"
                elif r < 3.1 + 1.0 * math.cos(4 * a):
                    col = "#d9485f" if r < 2.9 else "#ea8a8c"
                elif abs(abs(u * 8) + abs(v * 6) - 6.6) < 0.75:
                    col = "#2E8B7A"
            else:
                q = math.sin(x * 16 + 0.0) * 1.4
                d = (j - 5.5) - math.sin((i % 16) / 16 * math.tau * 2) * 1.5
                if d > 2.4:
                    col = "#24566e"
                elif d > 1.0:
                    col = "#3f86a0"
                elif d > -0.2:
                    col = "#8fc8cc"
                elif d > -1.2:
                    col = "#fbf6e8"
            k = rng.uniform(-0.10, 0.10)
            col = mix(col, "#ffffff" if k > 0 else INK, abs(k))
            p.box(i * s + 0.8, j * s + 0.8, s - 1.6, s - 1.6, col)
            p.box(i * s + 0.8, j * s + 0.8, s - 1.6, 1.2, "#ffffff", 0.35)


def inlay(p):
    """地上的镶边：深浅石头拼的绳纹，两道铜条"""
    w, h = p.w, p.h
    p.box(0, 0, w, h, "#b9ab97")
    p.box(0, 0, w, 10, "#6a5f5c"); p.box(0, h - 10, w, 10, "#6a5f5c")
    p.box(0, 10, w, 3, GOLD); p.box(0, h - 13, w, 3, GOLD)
    n = 32
    d = w / n
    for i in range(n):
        x = i * d
        p.poly([(x, h / 2), (x + d / 2, 15), (x + d, h / 2), (x + d / 2, h - 15)]); p.fill("#8f3f3a" if i % 2 else "#2f6f68")
        p.poly([(x + d * 0.22, h / 2), (x + d / 2, 15 + 8), (x + d * 0.78, h / 2), (x + d / 2, h - 23)]); p.fill("#e9dcc4")
        p.disc(x + d / 2, h / 2, 4, GOLD)
        p.disc(x, h / 2, 3.4, "#4a4044")


def fabric(p):
    """座椅布：浅底上一道道小浪，乘线路色用"""
    w, h = p.w, p.h
    p.box(0, 0, w, h, "#d8d6d2")
    n = 64
    for j in range(7):
        for i in range(-1, n + 1):
            x = i * w / n + (w / n / 2 if j % 2 else 0); y = j * h / 6
            for k, col in ((0.92, "#a9a7a6"), (0.66, "#f4f2ee"), (0.40, "#bdbbb8"), (0.18, "#ffffff")):
                p.c.new_path(); p.c.arc(x, y + 6, w / n * 0.5 * k, math.pi, math.tau); p.fill(col)
    for k in range(17):      # 一个座一个座的缝
        p.box(k * w / 16 - 2, 0, 4, h, "#6a686c"); p.box(k * w / 16 + 2, 0, 3, h, "#ffffff", 0.6)
    p.box(0, 0, w, 7, "#ffffff", 0.75); p.box(0, h - 8, w, 8, "#6a686c", 0.8)


def bottle(p, x, y, t, h, col, kind):
    lid = ["#f2efe4", "#d9485f", "#2f4f86", "#e6b23a"][kind % 4]
    if kind % 3 == 0:      # 听
        p.box(x - t * 0.42, y - h * 0.74, t * 0.84, h * 0.74, col); p.box(x - t * 0.36, y - h * 0.80, t * 0.72, h * 0.07, "#cfd4d6")
    else:
        p.c.new_path(); p.c.move_to(x - t * 0.40, y); p.c.line_to(x - t * 0.40, y - h * 0.58); p.c.curve_to(x - t * 0.40, y - h * 0.74, x - t * 0.16, y - h * 0.74, x - t * 0.16, y - h * 0.90); p.c.line_to(x + t * 0.16, y - h * 0.90)
        p.c.curve_to(x + t * 0.16, y - h * 0.74, x + t * 0.40, y - h * 0.74, x + t * 0.40, y - h * 0.58); p.c.line_to(x + t * 0.40, y); p.c.close_path(); p.fill(col)
        p.box(x - t * 0.20, y - h, t * 0.40, h * 0.12, lid)
    p.box(x - t * 0.40, y - h * 0.50, t * 0.80, h * 0.28, "#fbf6e8"); p.disc(x, y - h * 0.36, t * 0.17, mix(col, INK, 0.15))
    p.box(x - t * 0.30, y - h * 0.68, t * 0.10, h * 0.62, "#ffffff", 0.45); p.box(x + t * 0.28, y - h * 0.60, t * 0.12, h * 0.60, INK, 0.18)


DRINK = ["#d9485f", "#2E8B7A", "#e8943a", "#3f78b0", "#8b5a3c", "#c9d65a", "#e6c04a", "#a04a78"]


def shelves(p, rows, cols, seed, tag=True, back=("#fff7e2", "#f2dcae")):
    w, h = p.w, p.h
    p.grad(0, 0, 0, h, [(0, back[0]), (1, back[1])]); p.c.rectangle(0, 0, w, h); p.c.fill()
    rng = random.Random(seed)
    for j in range(rows):
        y = h * (j + 1) / rows - h / rows * 0.17
        i = 0
        while i < cols:
            kind = rng.randrange(8); col = DRINK[rng.randrange(8)]
            for _ in range(rng.choice((1, 2))):
                if i < cols:
                    bottle(p, w * (i + 0.5) / cols, y, w / cols * 0.92, h / rows * 0.74, col, kind); i += 1
        p.box(0, y, w, h / rows * 0.17, "#dfe3e2"); p.box(0, y, w, 2, "#ffffff"); p.box(0, y + h / rows * 0.14, w, h / rows * 0.03, "#8f979c")
        if tag:
            for i in range(cols):
                x = w * (i + 0.5) / cols
                p.box(x - 11, y + 4, 15, h / rows * 0.075, "#fbf6e8"); p.disc(x + 10, y + 4 + h / rows * 0.037, 3.4, "#e2533f")


def vend(p):
    for i in range(2):
        q = sub(p, i * p.w / 2, 0, p.w / 2, p.h)
        shelves(q, 4, 6, 31 + i * 5)
        q.poly([(0, q.h * 0.55), (q.w * 0.42, 0), (q.w * 0.62, 0), (0, q.h * 0.82)]); q.fill("#ffffff", 0.16)
        p.c.restore()


def goods(p):
    """便利店货架的一层：盒子、罐子、袋子，底下一条价签"""
    w, h = p.w, p.h
    p.grad(0, 0, 0, h, [(0, "#6d5646"), (0.25, "#a98a6c"), (1, "#c9ab88")]); p.c.rectangle(0, 0, w, h); p.c.fill()
    rng = random.Random(8)
    y = h * 0.84
    x = 4
    while x < w - 10:
        col = rng.choice(DRINK + ["#f0e2c0", "#c8503f"]); ink = "#fbf6e8" if col != "#f0e2c0" else "#a8342c"
        t = rng.uniform(30, 52); k = rng.uniform(0.50, 0.76) * h; kind = rng.randrange(3)
        for _ in range(rng.choice((1, 2, 2))):
            if x + t > w - 3:
                break
            if kind == 0:      # 盒
                p.box(x, y - k, t, k, col); p.box(x, y - k, t, 4, mix(col, "#ffffff", 0.5)); p.box(x + t - 5, y - k, 5, k, mix(col, INK, 0.3))
                p.box(x + t * 0.14, y - k * 0.78, t * 0.66, k * 0.26, ink); p.box(x + t * 0.22, y - k * 0.68, t * 0.50, 4, col); bloom(p, x + t * 0.46, y - k * 0.26, t * 0.22, rng.choice(("daisy", "plum", "marigold")))
            elif kind == 1:    # 听
                p.box(x + 1, y - k * 0.8, t - 3, k * 0.8, col); p.box(x + 3, y - k * 0.86, t - 7, k * 0.08, "#d9dcdc"); p.box(x + 1, y - k * 0.62, t - 3, k * 0.36, ink); p.disc(x + t / 2, y - k * 0.44, t * 0.17, col); p.box(x + 5, y - k * 0.8, 4, k * 0.8, "#ffffff", 0.45); p.box(x + t - 9, y - k * 0.8, 6, k * 0.8, INK, 0.2)
            else:              # 袋
                p.poly([(x + 3, y), (x, y - k * 0.5), (x + 3, y - k), (x + t - 4, y - k), (x + t - 1, y - k * 0.5), (x + t - 4, y)]); p.fill(col)
                p.box(x + 3, y - k, t - 7, 6, mix(col, "#ffffff", 0.45)); p.box(x + 3, y - 6, t - 7, 6, mix(col, INK, 0.25)); p.disc(x + t / 2, y - k * 0.42, t * 0.30, ink); p.disc(x + t / 2, y - k * 0.42, t * 0.19, mix(col, INK, 0.15)); p.box(x + t * 0.18, y - k * 0.82, t * 0.6, 7, ink)
            x += t + 2
        x += 3
    p.box(0, y, w, h - y, "#eef0ec"); p.box(0, y, w, 2.5, "#ffffff"); p.box(0, h - 4, w, 4, "#8f979c")
    for k in range(14):
        p.box(12 + k * 40, y + 5, 24, h * 0.085, YEL if k % 4 == 1 else "#ffffff"); p.box(16 + k * 40, y + 10, 12, 3, INK)


def fridge(p):
    shelves(p, 5, 6, 77, False, ("#f2fbfc", "#bfdfe4"))
    p.poly([(0, p.h * 0.5), (p.w * 0.6, 0), (p.w * 0.85, 0), (0, p.h * 0.72)]); p.fill("#ffffff", 0.20)
    p.c.rectangle(3, 3, p.w - 6, p.h - 6); p.line("#4b5560", 6)


def screen(p):
    """售票机的屏"""
    w, h = p.w, p.h
    p.box(0, 0, w, h, "#eef4ee"); p.box(0, 0, w, 30, "#24405e"); p.text("请点您要去的站", w * 0.40, 15, 17, "#ffffff"); p.text("2元起", w * 0.88, 15, 15, YEL)
    for j, (col, n, off) in enumerate(((RED, 5, 22), ("#2f6fb0", 5, 22), (GRN, 4, 40))):
        y = 56 + j * 30
        p.box(off, y - 3, w - off * 2, 6, col)
        for k in range(n):
            x = off + (w - off * 2) * k / (n - 1)
            p.disc(x, y, 7, "#ffffff"); p.c.new_path(); p.c.arc(x, y, 7, 0, math.tau); p.line(col, 3)
    p.box(w * 0.5 - 3, 56, 6, 60, "#8f979c"); p.disc(w * 0.5, 56, 10, YEL); p.disc(w * 0.5, 56, 5, RED)
    for k, t in enumerate(("单程", "往返", "充值", "查询")):
        x = 12 + k * 57
        p.box(x, 144, 52, 40, [RED, "#e8943a", GRN, "#3f78b0"][k]); p.box(x, 144, 52, 4, "#ffffff", 0.4); p.box(x, 181, 52, 3, INK, 0.3); p.text(t, x + 26, 164, 18, "#ffffff")


def xray(p):
    """安检屏：包里的伞、杯子、书、钥匙"""
    w, h = p.w, p.h
    p.box(0, 0, w, h, "#dfeff0")
    p.c.new_path(); p.c.arc(70, 60, 20, math.pi, math.tau); p.c.line_to(120, 60); p.line("#5f9fc8", 5)
    p.box(26, 50, 104, 84, "#f3a95a", 0.55); p.c.rectangle(26, 50, 104, 84); p.line("#d97a2a", 4, 0.8)
    p.box(38, 66, 36, 54, "#4f9a5c", 0.65); p.box(44, 72, 36, 54, "#5fae6c", 0.6)
    p.box(92, 62, 22, 62, "#3f78b0", 0.75); p.box(96, 54, 14, 9, "#2a4a7c")
    p.c.new_path(); p.c.move_to(150, 128); p.c.line_to(222, 46); p.line("#3f78b0", 11, 0.7); p.c.new_path(); p.c.arc(144, 124, 11, 0, math.pi * 1.2); p.line("#2a4a7c", 5)
    p.disc(186, 118, 11, "#2a4a7c", 0.8); p.disc(186, 118, 5, "#dfeff0"); p.box(196, 115, 34, 6, "#2a4a7c", 0.8); p.box(216, 120, 5, 8, "#2a4a7c")
    p.box(0, 0, w, 20, INK); p.disc(12, 10, 4, "#5fe0b0"); p.text("正常", 40, 10, 12, "#5fe0b0")


def area(p):
    """站外头的图：河湾、两条大街、一片片房子，几样认得出的东西"""
    w, h = p.w, p.h
    p.box(0, 0, w, h, "#ece3cc")
    rng = random.Random(12)
    for i in range(15):
        for j in range(11):
            x, y = 12 + i * 37, 12 + j * 37
            col = rng.choice(["#ddcdb0", "#d9b8a4", "#cfd3b4", "#dccab6", "#d3c3cc"])
            a, b = rng.uniform(20, 32), rng.uniform(20, 32)
            p.box(x, y, a, b, col); p.box(x, y, a, 2.5, "#ffffff", 0.5); p.box(x, y + b - 2.5, a, 2.5, INK, 0.16)
            if rng.random() < 0.12:
                p.disc(x + a / 2, y + b / 2, 9, "#8fb98a"); p.disc(x + a / 2 - 2, y + b / 2 - 2, 5, "#aed0a0")
    c = p.c
    for t, col in ((78, "#f6efdc"), (66, "#7fb9c8"), (40, "#9accd4"), (10, "#c4e4e4")):
        c.new_path(); c.move_to(-20, h * 0.70); c.curve_to(w * 0.28, h * 0.42, w * 0.44, h * 1.02, w * 0.72, h * 0.74); c.curve_to(w * 0.86, h * 0.60, w * 0.92, h * 0.66, w + 20, h * 0.52); p.line(col, t)
    for q in ((0, h * 0.30, w, h * 0.24), (w * 0.34, 0, w * 0.40, h), (w * 0.72, 0, w * 0.66, h)):
        for t, col in ((20, "#cdb994"), (15, "#fdf8ea")):
            c.new_path(); c.move_to(q[0], q[1]); c.line_to(q[2], q[3]); p.line(col, t)
    c.new_path(); c.move_to(0, h * 0.30); c.line_to(w, h * 0.24); c.set_dash([12, 8]); p.line(RED, 5); c.set_dash([])
    p.disc(w * 0.17, h * 0.15, 26, "#9cc79a"); p.disc(w * 0.17, h * 0.15, 17, "#b7d8ae"); p.text("公园", w * 0.17, h * 0.15, 17, "#2f5f4a")
    for x, y, t, col in ((0.53, 0.13, "百货大楼", "#a8342c"), (0.86, 0.40, "学校", "#2f4f86"), (0.50, 0.44, "早市", "#a8342c"), (0.15, 0.47, "戏台", PLUM), (0.84, 0.10, "影院", "#2f4f86"), (0.50, 0.92, "小洋楼", "#5a3a2c")):
        x *= w; y *= h
        m = len(t) * 9 + 8
        p.box(x - m, y - 13, m * 2, 26, "#fdf8ea"); p.c.rectangle(x - m, y - 13, m * 2, 26); p.line(col, 2); p.text(t, x, y, 17, col)
    for x, t in ((0.06, 0.296), (0.37, 0.275), (0.70, 0.26), (0.95, 0.243)):      # 地铁站
        p.disc(x * w, t * h, 11, "#ffffff"); p.disc(x * w, t * h, 8, RED); p.disc(x * w, t * h, 3.4, "#ffffff")
    p.box(18, h - 62, 128, 40, INK); p.text("河口市区图", 82, h - 42, 21, "#ffffff")
    p.poly([(w - 36, 52), (w - 24, 52), (w - 30, 22)]); p.fill(INK); p.text("北", w - 30, 62, 15, INK)
    c.rectangle(4, 4, w - 8, h - 8); p.line(INK, 5)


def compass(p):
    """站厅当中地上的圆花：八角星、一圈浪、一圈铜"""
    x = y = p.w / 2
    R = p.w * 0.49
    for r, col in ((1.0, "#6a5a58"), (0.975, GOLD), (0.955, "#e6d9c0"), (0.80, GOLD), (0.785, "#8a3f3c"), (0.72, "#eadcc2")):
        p.disc(x, y, R * r, col)
    for k in range(32):      # 浪
        a = k * math.tau / 32
        for s, col in ((1.0, "#2f6f78"), (0.68, "#8fc0c0"), (0.36, "#f4ecd8")):
            p.disc(x + math.cos(a) * R * 0.875, y + math.sin(a) * R * 0.875, R * 0.066 * s, col)
    for ring, l, wd, c0, c1 in ((1, 0.60, 0.17, "#3f7f78", "#235852"), (0, 0.74, 0.19, "#c8503f", "#8c2f2b")):
        for k in range(4):
            a = k * math.pi / 2 + (math.pi / 4 if ring else 0) - math.pi / 2
            t = (x + math.cos(a) * R * l, y + math.sin(a) * R * l)
            for s, col in ((-1, c0), (1, c1)):
                e = a + s * math.pi / 4
                p.poly([(x, y), t, (x + math.cos(e) * R * wd, y + math.sin(e) * R * wd)]); p.fill(col, keep=True); p.line(GOLD, 1.6)
    p.disc(x, y, R * 0.155, GOLD); p.disc(x, y, R * 0.14, "#f4ecd8")
    bloom(p, x, y, R * 0.125, "peony")


def signs(p):
    """提示牌，八个，112 见方：别抽烟、别靠门、小心脚下、爱心座、直梯、厕所、问事处、急停"""
    s = p.w / 8
    for i in range(8):
        q = sub(p, i * s, 0, s, s)
        col = ["#ffffff", "#f2c84e", "#f2c84e", "#d9485f", "#24405e", "#24405e", "#2E8B7A", "#c8322c"][i]
        q.c.new_path(); q.c.arc(18, 18, 14, math.pi, 1.5 * math.pi); q.c.arc(s - 18, 18, 14, -math.pi / 2, 0); q.c.arc(s - 18, s - 18, 14, 0, math.pi / 2); q.c.arc(18, s - 18, 14, math.pi / 2, math.pi); q.c.close_path(); q.fill(col, keep=True); q.line(INK if i < 3 else "#ffffff", 3)
        fg = INK if i < 3 else "#ffffff"
        x = y = s / 2
        man = lambda X, Y, k, c_: (q.disc(X, Y - 27 * k, 8 * k, c_), q.box(X - 9 * k, Y - 17 * k, 18 * k, 24 * k, c_), q.box(X - 8 * k, Y + 5 * k, 6.5 * k, 24 * k, c_), q.box(X + 1.5 * k, Y + 5 * k, 6.5 * k, 24 * k, c_))
        if i == 0:
            q.box(x - 26, y - 4, 42, 9, INK); q.box(x + 18, y - 4, 7, 9, "#d9633f"); q.c.new_path(); q.c.arc(x, y, 36, 0, math.tau); q.line("#d02f2f", 8); q.poly([(x - 25, y - 25), (x + 25, y + 25)], False); q.line("#d02f2f", 8)
        elif i == 1:
            q.box(x + 16, 18, 8, s - 36, INK); man(x - 8, y + 2, 1.05, INK); q.poly([(x - 2, y - 12), (x + 16, y - 2)], False); q.line(INK, 7)
        elif i == 2:
            q.poly([(x, 16), (s - 14, s - 22), (14, s - 22)]); q.fill(INK); q.poly([(x, 30), (s - 26, s - 29), (26, s - 29)]); q.fill("#f2c84e"); q.box(x - 4, 44, 8, 24, INK); q.disc(x, 77, 4.5, INK)
        elif i == 3:
            for k in (-1, 1):
                q.disc(x + k * 14, y - 8, 17, "#ffffff")
            q.poly([(x - 30, y - 1), (x + 30, y - 1), (x, y + 33)]); q.fill("#ffffff")
        elif i == 4:
            q.c.rectangle(20, 30, s - 40, s - 50); q.line("#ffffff", 5); man(x - 15, y + 12, 0.72, fg); man(x + 15, y + 12, 0.72, fg); q.poly([(x - 20, 24), (x - 4, 24), (x - 12, 12)]); q.fill(fg); q.poly([(x + 20, 13), (x + 4, 13), (x + 12, 25)]); q.fill(fg)
        elif i == 5:
            man(x - 22, y + 2, 1.0, fg); q.box(x - 2, 18, 4, s - 36, fg); q.disc(x + 22, y - 25, 8, fg); q.poly([(x + 22, y - 18), (x + 38, y + 14), (x + 6, y + 14)]); q.fill(fg); q.box(x + 15, y + 12, 5.5, 19, fg); q.box(x + 24, y + 12, 5.5, 19, fg)
        elif i == 6:
            q.text("问", x, y, 66, fg)
        else:
            q.disc(x, y, 34, "#ffffff"); q.disc(x, y, 27, "#c8322c"); q.text("停", x, y, 36, "#ffffff")
        p.c.restore()


def notice(p):
    w, h = p.w, p.h
    p.box(0, 0, w, h, PALE); p.box(0, 0, w, 62, GRN); p.text("坐车须知", w / 2, 31, 34, "#ffffff")
    for k, t in enumerate(("先下后上，不挤不抢", "黄线外头候车", "看着点孩子和包", "给老人让个座", "车上不吃热的", "末班车十一点")):
        y = 96 + k * 46
        p.disc(28, y, 13, RED); p.text(str(k + 1), 28, y, 17, "#ffffff"); p.text(t, 50 + len(t) * 11.6, y, 22, INK, False)
        p.box(20, y + 22, w - 40, 1.6, "#cdbf9c")
    p.box(0, h - 44, w, 44, "#e9dcc0"); p.text("河口地铁", w / 2, h - 22, 20, "#8a6a4a"); p.c.rectangle(3, 3, w - 6, h - 6); p.line(INK, 4)


def tram(p):
    """墙上的老画：有轨电车开过洋楼跟前"""
    w, h = p.w, p.h
    p.grad(0, 0, 0, h, [(0, "#f0cf96"), (0.7, "#f8e7c2"), (1, "#e9cfa0")]); p.c.rectangle(0, 0, w, h); p.c.fill()
    p.disc(w * 0.76, h * 0.25, 46, "#e2694c"); p.disc(w * 0.76, h * 0.25, 38, "#ea8660")
    for q in ((0.16, 0.16, 15), (0.52, 0.11, 12), (0.93, 0.17, 12)):
        cloud(p, w * q[0], h * q[1], q[2], "#fdf3dc")
    for i, (x, t, k, col, roof) in enumerate(((0.0, 0.17, 0.44, "#c98a6a", "#7a4a42"), (0.16, 0.20, 0.56, "#d9b48a", "#5f6f6a"), (0.35, 0.13, 0.40, "#b8705c", "#5a4046"), (0.47, 0.22, 0.50, "#cfa078", "#7a4a42"), (0.68, 0.16, 0.38, "#a86a5a", "#4f5f60"), (0.83, 0.18, 0.54, "#d6b890", "#7a4a42"))):
        X, T, Y = x * w, t * w, h * (0.80 - k)
        p.box(X, Y, T, h * k, col); p.box(X, Y, 4, h * k, mix(col, "#ffffff", 0.35)); p.box(X + T - 8, Y, 8, h * k, mix(col, INK, 0.28))
        if i % 2:
            p.poly([(X - 6, Y), (X + T + 6, Y), (X + T * 0.5, Y - 46)]); p.fill(roof); p.poly([(X - 6, Y), (X + T * 0.5, Y), (X + T * 0.5, Y - 46)]); p.fill(mix(roof, "#ffffff", 0.18))
        else:
            p.box(X - 5, Y - 10, T + 10, 12, PALE); p.box(X + T * 0.34, Y - 44, T * 0.32, 36, mix(col, INK, 0.12)); p.disc(X + T * 0.5, Y - 44, T * 0.17, roof)
        n = max(2, int(T / 30))
        for a in range(n):
            for b in range(int(h * k / 52)):
                wx, wy = X + (a + 0.5) * T / n, Y + 20 + b * 50
                p.box(wx - 9, wy, 18, 30, PALE); p.box(wx - 6.5, wy + 3, 13, 25, "#4f6f78" if (a + b + i) % 3 else "#f6cf7a"); p.box(wx - 1, wy + 3, 2, 25, PALE); p.disc(wx, wy + 1, 9, PALE) if i in (1, 3) else None
    p.box(0, h * 0.78, w, h * 0.04, "#b99a78"); p.box(0, h * 0.82, w, h * 0.18, "#8f7f78")
    for y in (0.90, 0.95):
        p.box(0, h * y, w, 4, "#e6dccc"); p.box(0, h * y + 4, w, 2, "#5a4c4c")
    for k in range(26):
        p.box(k * 26, h * 0.915, 14, 5, "#6d5c5a")
    X, Y, T, K = w * 0.24, h * 0.55, w * 0.46, h * 0.33      # 车
    p.box(X, Y + K * 0.42, T, K * 0.45, "#2f6f5f"); p.box(X, Y + K * 0.42, T, 5, GOLD); p.box(X, Y + K * 0.80, T, 4, GOLD); p.box(X, Y + K * 0.10, T, K * 0.34, "#f0e0b8")
    p.c.new_path(); p.c.move_to(X - 12, Y + K * 0.10); p.c.curve_to(X + 10, Y - K * 0.10, X + T - 10, Y - K * 0.10, X + T + 12, Y + K * 0.10); p.c.close_path(); p.fill("#8c3a34")
    for k in range(8):
        x = X + 10 + k * (T - 20) / 8
        p.box(x, Y + K * 0.13, (T - 20) / 8 - 6, K * 0.27, "#5a3a30"); p.box(x + 2, Y + K * 0.15, (T - 20) / 8 - 10, K * 0.23, "#f8d98c" if k % 3 else "#7fa0a4")
        if k % 3:
            p.disc(x + 13, Y + K * 0.33, 6, "#4a3436"); p.box(x + 5, Y + K * 0.36, 16, K * 0.05, ["#a8443c", "#3f5f7a"][k % 2])
    p.text("6", X + T * 0.5, Y + K * 0.62, 30, GOLD); p.disc(X + T - 8, Y + K * 0.60, 10, "#fff3c0"); p.disc(X + T - 8, Y + K * 0.60, 6, "#ffffff")
    for k in (0.2, 0.32, 0.68, 0.80):
        p.disc(X + T * k, Y + K * 0.95, 15, INK); p.disc(X + T * k, Y + K * 0.95, 8, "#8f8a88"); p.disc(X + T * k, Y + K * 0.95, 3, INK)
    p.poly([(X + T * 0.5, Y - K * 0.02), (X + T * 0.34, h * 0.30)], False); p.line(INK, 4); p.poly([(0, h * 0.285), (w, h * 0.315)], False); p.line(INK, 2.4)
    for x, t, col in ((0.10, 1.0, "#5a3a4a"), (0.155, 0.92, "#3f5f5a"), (0.80, 1.0, "#3f4f6a"), (0.90, 0.95, "#8c3f3a")):      # 走道的人
        x *= w; y = h * 0.90
        p.disc(x, y - 66 * t, 8 * t, "#3a2c30"); p.disc(x, y - 63 * t, 6.5 * t, "#e9bd98"); p.poly([(x - 9 * t, y - 56 * t), (x + 9 * t, y - 56 * t), (x + 14 * t, y - 14 * t), (x - 14 * t, y - 14 * t)]); p.fill(col); p.box(x - 7 * t, y - 14 * t, 5 * t, 14 * t, "#3a2c30"); p.box(x + 2 * t, y - 14 * t, 5 * t, 14 * t, "#3a2c30")
    for q, t in ((5, "#6b3f2c"), (11, GOLD)):
        p.c.rectangle(q, q, w - q * 2, h - q * 2); p.line(t, 10 if q == 5 else 3)


DRAW = {k: globals()[k] for k in CUT}


if __name__ == "__main__":
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=str(ROOT / "client/art3d/metro/print.png"))
    ap.add_argument("--peek")
    a = ap.parse_args()
    render(CUT, DRAW, W, H, a.out, a.peek)
