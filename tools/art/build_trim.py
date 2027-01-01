#!/usr/bin/env python3
"""花饰总图（行话 trim sheet）：彩画、窗棂、石膏花、铁艺、彩色玻璃、货架上的包装画在一张图里，街上贴一条就有细节，不加面。

  python3 tools/art/build_trim.py [--out client/art3d/trim/trim.png] [--peek /tmp/trim.png]

全是这里一笔一笔算出来的，没用别人的图。哪一格在哪，和 client/scripts/town3d/town_trim.gd 的 CUT 对着改（脚本会把表打印出来）。
画法：颜色里就带着明暗（光从左上来），远了只剩干净的几大块。彩画照清代官式旋子彩画的格局：箍头、藻头（一整两破）、枋心，青绿相间，退晕，金线。
"""
import argparse
import math
import random
from pathlib import Path

import cairo
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parents[2]
N = 2048          # 宽
NH = 4096         # 高
SS = 2

INK = "#2b2733"
GOLD = "#e7b949"
GOLD_D = "#a8742a"
GOLD_L = "#fbe7a4"
BLUE = ("#1d3f7c", "#3a6cb0", "#93bfe0")
GREEN = ("#14614f", "#2f9277", "#9fd8bb")
RED = ("#8f2224", "#c43a34", "#eb8a74")

# 名字: (x, y, 宽, 高)。整行的能左右接着铺
CUT = {
    "beam": (0, 0, 2048, 192),
    "beam_b": (0, 192, 2048, 128),
    "cloudband": (0, 320, 2048, 48),
    "rafter": (0, 368, 2048, 56),
    "hang": (0, 424, 2048, 136),
    "cornice": (0, 560, 2048, 128),
    "garland": (0, 688, 2048, 128),
    "iron": (0, 816, 2048, 192),
    "label": (0, 1008, 2048, 160),
    "spine": (0, 1168, 2048, 160),
    "seat": (0, 1328, 2048, 128),
    "queti": (0, 1456, 256, 160),
    "capital": (256, 1456, 256, 160),
    "keystone": (512, 1456, 128, 160),
    "rosette": (640, 1456, 128, 160),
    "lattice_a": (768, 1456, 256, 384),
    "lattice_b": (1024, 1456, 256, 384),
    "lattice_c": (1280, 1456, 256, 384),
    "glass": (1536, 1456, 256, 384),
    "picture": (1792, 1456, 256, 384),
    "cartouche": (0, 1616, 384, 288),
    "fan": (384, 1616, 384, 192),
    "pediment": (384, 1808, 384, 96),
    "map": (768, 1840, 1280, 104),
    "tile": (768, 1944, 104, 104),
    "crest": (0, 1904, 768, 144),
    "ads": (872, 1944, 1176, 104),
    # 下头一千行是铺街那条线点的：老窗的铁花格、水泥花砖、门板、百叶、橱窗、楼面、井盖、瓦当、墙上贴的
    "grille_a": (0, 2048, 256, 256), "grille_b": (256, 2048, 256, 256), "grille_c": (512, 2048, 256, 256), "grille_d": (768, 2048, 256, 256),
    "floor_a": (1024, 2048, 256, 256), "floor_b": (1280, 2048, 256, 256), "floor_c": (1536, 2048, 256, 256), "fu": (1792, 2048, 256, 256),
    "door_a": (0, 2304, 256, 512), "door_b": (256, 2304, 256, 512), "louver": (512, 2304, 256, 512),
    "window_a": (768, 2304, 512, 256), "window_b": (768, 2560, 512, 256), "facade": (1280, 2304, 512, 512),
    "hatch_a": (1792, 2304, 256, 256), "hatch_b": (1792, 2560, 256, 256), "hatch_c": (0, 2816, 256, 256),
    "tile_end_a": (256, 2816, 128, 128), "tile_end_b": (384, 2816, 128, 128), "tile_end_c": (512, 2816, 128, 128), "drip": (640, 2816, 128, 128),
    "plates": (256, 2944, 512, 128), "flyers": (768, 2816, 1280, 256),
    # 花草：荷叶、荷花、花坛、紫藤、树皮，还有戏台的后幕
    "lotus_leaf": (0, 3072, 512, 512), "lotus_flower": (512, 3072, 256, 256), "petal": (768, 3072, 128, 256), "sepal": (896, 3072, 128, 256),
    "wisteria": (1024, 3072, 192, 512), "bark": (1216, 3072, 320, 512), "bloom_rose": (512, 3328, 128, 128), "bloom_daisy": (640, 3328, 128, 128), "bloom_mum": (768, 3328, 128, 128),
    "bloom_peony": (896, 3328, 128, 128), "bloom_poppy": (512, 3456, 128, 128), "bloom_plum": (640, 3456, 128, 128), "bloom_hydrangea": (768, 3456, 128, 128), "bloom_marigold": (896, 3456, 128, 128),
    "bed_mix": (0, 3584, 512, 256), "bed_tulip": (512, 3584, 512, 256), "bed_lavender": (0, 3840, 512, 256), "bed_rose": (512, 3840, 512, 256),
    "backdrop": (1024, 3584, 1024, 512), "sun_flower": (1536, 3072, 256, 512), "reed": (1792, 3072, 256, 512),
}


def rgb(h, a=1.0):
    h = h.lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4)) + (a,)


def mix(a, b, t):
    p, q = rgb(a), rgb(b)
    return "#%02x%02x%02x" % tuple(round((p[i] * (1 - t) + q[i] * t) * 255) for i in range(3))


class Pen:
    def __init__(self, c, w, h):
        self.c, self.w, self.h = c, w, h

    def fill(self, col, a=1.0, keep=False):
        self.c.set_source_rgba(*rgb(col, a))
        (self.c.fill_preserve if keep else self.c.fill)()

    def line(self, col, w, a=1.0, keep=False):
        self.c.set_source_rgba(*rgb(col, a))
        self.c.set_line_width(w)
        (self.c.stroke_preserve if keep else self.c.stroke)()

    def box(self, x, y, w, h, col, a=1.0):
        self.c.rectangle(x, y, w, h)
        self.fill(col, a)

    def disc(self, x, y, r, col, a=1.0):
        self.c.new_path()
        self.c.arc(x, y, r, 0, math.tau)
        self.fill(col, a)

    def poly(self, pts, close=True):
        self.c.new_path()
        for p in pts:
            self.c.line_to(*p)
        if close:
            self.c.close_path()

    def grad(self, x0, y0, x1, y1, stops):
        g = cairo.LinearGradient(x0, y0, x1, y1)
        for t, col in stops:
            g.add_color_stop_rgba(t, *(rgb(col) if isinstance(col, str) else col))
        self.c.set_source(g)

    def text(self, s, x, y, size, col, bold=True, vertical=False):
        self.c.select_font_face("WenQuanYi Zen Hei", cairo.FONT_SLANT_NORMAL, cairo.FONT_WEIGHT_BOLD if bold else cairo.FONT_WEIGHT_NORMAL)
        self.c.set_font_size(size)
        for i, ch in enumerate(s if vertical else [s]):
            e = self.c.text_extents(ch)
            self.c.move_to(x - e.width / 2 - e.x_bearing, y + (i * size * 1.12 if vertical else 0) - e.height / 2 - e.y_bearing)
            self.c.set_source_rgba(*rgb(col))
            self.c.show_text(ch)


def spiral(p, x, y, r, turns, start, col, w, flip=1, end=0.12):
    """卷草的一卷：从外往里收"""
    p.c.new_path()
    n = int(28 * turns)
    for i in range(n + 1):
        t = i / n
        a = start + flip * turns * math.tau * t
        k = r * (1 - (1 - end) * t)
        p.c.line_to(x + math.cos(a) * k, y + math.sin(a) * k)
    p.c.set_line_cap(cairo.LINE_CAP_ROUND)
    p.line(col, w)


def leaf(p, x, y, l, w, ang, col, vein=None, lit=None):
    c = p.c
    c.save()
    c.translate(x, y)
    c.rotate(ang)
    c.new_path()
    c.move_to(0, 0)
    c.curve_to(l * 0.25, -w, l * 0.7, -w * 0.9, l, 0)
    c.curve_to(l * 0.7, w * 0.9, l * 0.25, w, 0, 0)
    p.fill(col)
    if lit:
        c.move_to(0, 0)
        c.curve_to(l * 0.25, -w, l * 0.7, -w * 0.9, l, 0)
        c.curve_to(l * 0.7, -w * 0.2, l * 0.3, -w * 0.25, 0, 0)
        p.fill(lit)
    if vein:
        c.move_to(0, 0)
        c.line_to(l * 0.9, 0)
        p.line(vein, max(1.0, w * 0.14))
    c.restore()


# ------------------------------------------------------------- 中式彩画

def whirl(p, x, y, r, ring, seed, half=0):
    """旋花：外圈一瓣瓣的涡，里头一圈花瓣，金花心。half 1 只要上半、-1 只要下半"""
    c = p.c
    c.save()
    if half:
        c.rectangle(x - r * 1.1, y - r * 1.1 if half > 0 else y, r * 2.2, r * 1.1)
        c.clip()
    p.disc(x, y, r, "#f4f0e2")
    for lay, (k, n, pal) in enumerate([(1.0, 12, ring), (0.66, 9, seed)]):
        R = r * k
        p.disc(x, y, R * 0.97, pal[0])
        for i in range(n):
            a = math.tau * (i + 0.5 * lay) / n
            px, py = x + math.cos(a) * R * 0.76, y + math.sin(a) * R * 0.76
            q = R * 0.235 * (12 / n) ** 0.9
            p.disc(px, py, q * 1.05, "#f4f0e2")
            p.disc(px, py, q * 0.86, pal[2])
            p.disc(px + math.cos(a + 1.2) * q * 0.12, py + math.sin(a + 1.2) * q * 0.12, q * 0.60, pal[1])
            p.disc(px + math.cos(a + 1.2) * q * 0.2, py + math.sin(a + 1.2) * q * 0.2, q * 0.30, pal[0])
        c.new_path(); c.arc(x, y, R * 0.97, 0, math.tau)
        p.line(GOLD, r * 0.035)
    for i in range(6):
        a = math.tau * i / 6
        leaf(p, x, y, r * 0.34, r * 0.10, a, GOLD, None, GOLD_L)
    p.disc(x, y, r * 0.11, RED[1])
    c.new_path(); c.arc(x, y, r * 0.11, 0, math.tau)
    p.line(GOLD_D, r * 0.03)
    c.restore()


def fade(p, pts_of, pal, steps=(0, 0.07, 0.15)):
    """退晕：外头一圈白粉线，往里浅、中、深。pts_of(往里收几成) 给一圈点"""
    for k, col in zip(steps, ("#f4f0e2", pal[2], pal[1])):
        p.poly(pts_of(k)); p.fill(col)


def scroll_gold(p, x, y, w, h):
    """枋心里的金线：当中一颗火珠，两头一根藤走到底，一弯一卷"""
    step = h * 0.62
    n = max(2, int((w * 0.5 - h * 0.30) / step))
    for s in (-1, 1):
        for off, col, k in ((h * 0.016, GOLD_D, 1.25), (0, GOLD, 1.0)):
            p.c.new_path()
            for i in range(n * 16 + 1):
                t = i / 16
                p.c.line_to(x + s * (h * 0.30 + t * step), y + off + math.sin(t * math.pi) * h * 0.19)
            p.line(col, h * 0.045 * k)
        for i in range(n):
            up = 1 if i % 2 == 0 else -1
            cx, cy, r = x + s * (h * 0.30 + (i + 0.56) * step), y - up * h * 0.08, h * 0.185
            st = math.pi / 2 * up
            spiral(p, cx, cy + h * 0.012, r, 1.35, st, GOLD_D, h * 0.06, -s * up)
            spiral(p, cx, cy, r, 1.35, st, GOLD, h * 0.045, -s * up)
            for k in (-0.6, 0.0, 0.6):
                leaf(p, x + s * (h * 0.30 + (i + 1) * step), y, h * 0.19, h * 0.045, (0 if s > 0 else math.pi) + k - 0.9 * up * s, GOLD, None, GOLD_L)
            p.disc(cx, cy, h * 0.045, RED[1]); p.disc(cx - h * 0.01, cy - h * 0.012, h * 0.02, RED[2])
    for i in range(7):
        a = -math.pi / 2 + (i - 3) * 0.42
        leaf(p, x, y, h * 0.40, h * 0.06, a, RED[1], None, RED[2])
    p.disc(x, y, h * 0.17, GOLD_D); p.disc(x, y, h * 0.15, GOLD); p.disc(x - h * 0.04, y - h * 0.045, h * 0.07, GOLD_L)


def beam(p, one, two):
    """一根枋子：箍头 盒子 箍头 藻头 枋心 藻头 箍头 盒子 箍头。one 箍头和枋心的颜色，two 藻头的底"""
    w, h = p.w, p.h
    c = p.c
    p.box(0, 0, w, h, two[0])
    m = h * 0.07
    for s in (0, 1):
        c.save()
        if s:
            c.translate(w, 0); c.scale(-1, 1)
        # 藻头的底，斜着两层退晕
        x0, x1 = h * 1.88, h * 3.95
        p.box(x0, 0, x1 - x0, h, two[1])
        r = h * 0.475
        cx = x0 + r * 1.02
        whirl(p, cx, h / 2, r, one, two)
        whirl(p, cx + r * 1.92, 0, r * 0.94, one, two, -1)
        whirl(p, cx + r * 1.92, h, r * 0.94, one, two, 1)
        # 栀花：一整两破空出来的三角里
        for y in (h * 0.10, h * 0.90):
            p.disc(x0 + h * 0.07, y, h * 0.07, GOLD)
            p.disc(x0 + h * 0.07, y, h * 0.035, RED[1])
        # 盒子
        bx0, bx1 = h * 0.50, h * 1.50
        p.box(bx0, 0, bx1 - bx0, h, two[0])
        for k, col in ((0.07, "#f4f0e2"), (0.10, two[2]), (0.15, two[1])):
            n = 8
            p.poly([(bx0 + (bx1 - bx0) * (0.5 + (0.5 - k) * (abs(math.cos(a)) ** 0.5) * math.copysign(1, math.cos(a))),
                     h * (0.5 + (0.5 - k) * (abs(math.sin(a)) ** 0.5) * math.copysign(1, math.sin(a)))) for a in [math.tau * i / 64 for i in range(64)]])
            p.fill(col)
        bx = (bx0 + bx1) / 2
        for i in range(8):      # 西番莲
            a = math.tau * i / 8
            leaf(p, bx, h / 2, h * 0.34, h * 0.085, a, RED[1] if i % 2 == 0 else GOLD, None, RED[2] if i % 2 == 0 else GOLD_L)
        p.disc(bx, h / 2, h * 0.09, GOLD); p.disc(bx, h / 2, h * 0.05, one[0])
        # 两道箍头
        for a, b in ((0.0, 0.50), (1.50, 1.88)):
            X, W = a * h, (b - a) * h
            p.box(X, 0, W, h, one[0])
            p.box(X + W * 0.10, 0, W * 0.80, h, "#f4f0e2")
            p.box(X + W * 0.15, 0, W * 0.70, h, one[2])
            p.box(X + W * 0.25, 0, W * 0.50, h, one[1])
            p.box(X + W * 0.38, 0, W * 0.24, h, one[0])
            for e in (0.0, 1.0):
                p.box(X + e * W - h * 0.014, 0, h * 0.028, h, GOLD)
        c.restore()
    # 枋心：两头宝剑头
    a, b = h * 3.72, w - h * 3.72
    def heart(k):
        t = h * k
        return [(a + t * 1.5, h / 2), (a + h * 0.16 + t, h * 0.22 + t * 0.35), (a + h * 0.42 + t, t), (b - h * 0.42 - t, t), (b - h * 0.16 - t, h * 0.22 + t * 0.35),
                (b - t * 1.5, h / 2), (b - h * 0.16 - t, h * 0.78 - t * 0.35), (b - h * 0.42 - t, h - t), (a + h * 0.42 + t, h - t), (a + h * 0.16 + t, h * 0.78 - t * 0.35)]
    p.poly(heart(-0.03)); p.fill(GOLD)
    fade(p, heart, two, (0.0, 0.035, 0.07))
    p.poly(heart(0.12)); p.fill(GOLD)
    p.poly(heart(0.135)); p.fill(one[0])
    scroll_gold(p, w / 2, h / 2, w - h * 8.4, h * 0.72)
    # 上下两条大边
    for y in (0, h - m):
        p.box(0, y, w, m, one[0])
        p.box(0, y + (m * 0.72 if y == 0 else 0), w, m * 0.28, GOLD)
    p.grad(0, 0, 0, h, [(0, (0, 0, 0, 0.30)), (0.16, (0, 0, 0, 0.0)), (0.5, (1, 1, 1, 0.07)), (1, (0.1, 0.05, 0.2, 0.16))])
    c.rectangle(0, 0, w, h); c.fill()


def cloudband(p):
    """平板枋上的降魔云：一正一反，青绿对扣"""
    w, h = p.w, p.h
    p.box(0, 0, w, h, GREEN[0])
    n = 32
    s = w / n
    for i in range(n + 1):
        for up in (0, 1):
            x = (i + 0.5 * up) * s
            pal = BLUE if up else GREEN
            y = h if up else 0
            k = -1 if up else 1
            for r, col in ((0.98, "#f4f0e2"), (0.86, pal[2]), (0.66, pal[1]), (0.42, pal[0])):
                p.c.new_path()
                p.c.save(); p.c.translate(x, y); p.c.scale(s * 0.27, h * 0.92 * k); p.c.arc(0, 0, r, 0, math.pi); p.c.restore()
                p.fill(col)
            p.disc(x, y + k * h * 0.22, h * 0.07, GOLD)
    p.box(0, 0, w, h * 0.07, GOLD); p.box(0, h * 0.93, w, h * 0.07, GOLD)


def rafter(p):
    """一排椽子头：圆的画寿字、方的画万字，两头之间是黑的"""
    w, h = p.w, p.h
    p.box(0, 0, w, h, "#3a2530")
    n = 32
    s = w / n
    for i in range(n):
        x = (i + 0.5) * s
        r = h * 0.44
        if i % 2 == 0:
            p.disc(x, h / 2, r, "#f4f0e2"); p.disc(x, h / 2, r * 0.9, BLUE[2]); p.disc(x, h / 2, r * 0.74, BLUE[0])
            p.disc(x, h / 2, r * 0.42, GOLD); p.disc(x, h / 2, r * 0.22, RED[1]); p.disc(x - r * 0.2, h / 2 - r * 0.25, r * 0.12, "#ffffff", 0.7)
        else:
            p.box(x - r * 0.92, h / 2 - r * 0.92, r * 1.84, r * 1.84, "#f4f0e2")
            p.box(x - r * 0.84, h / 2 - r * 0.84, r * 1.68, r * 1.68, GREEN[1])
            p.box(x - r * 0.70, h / 2 - r * 0.70, r * 1.40, r * 1.40, GREEN[0])
            for a in range(4):
                leaf(p, x, h / 2, r * 0.66, r * 0.20, a * math.pi / 2 + math.pi / 4, GOLD, None, GOLD_L)
            p.disc(x, h / 2, r * 0.17, RED[1])


def bars(p, lines, t, col, lit, dark):
    """一根根的棂条：下沿一道暗，上沿一道亮"""
    for off, c_, k in ((t * 0.30, dark, 1.0), (0, col, 1.0), (-t * 0.22, lit, 0.34)):
        for x0, y0, x1, y1 in lines:
            p.c.new_path(); p.c.move_to(x0, y0 + off); p.c.line_to(x1, y1 + off)
            p.c.set_line_cap(cairo.LINE_CAP_SQUARE)
            p.line(c_, t * k)


def hang(p, n=8, seat=False):
    """倒挂楣子、坐凳楣子：步步锦的透空棂条。上下两道大边"""
    w, h = p.w, p.h
    s = w / n
    t = h * (0.062 if not seat else 0.066)
    lines = []
    for i in range(n + 1):
        x = i * s
        m = x + s / 2
        lines += [(x, 0, x, h)]
        if not seat:
            lines += [(x, h * 0.34, x + s * 0.24, h * 0.34), (x + s * 0.76, h * 0.34, x + s, h * 0.34), (x + s * 0.24, 0, x + s * 0.24, h * 0.66), (x + s * 0.76, 0, x + s * 0.76, h * 0.66),
                      (x + s * 0.24, h * 0.66, x + s * 0.76, h * 0.66), (m, h * 0.66, m, h), (x + s * 0.36, h * 0.30, x + s * 0.64, h * 0.30), (x + s * 0.36, 0, x + s * 0.36, h * 0.30), (x + s * 0.64, 0, x + s * 0.64, h * 0.30)]
        else:
            lines += [(x + s * 0.18, h * 0.24, x + s * 0.82, h * 0.24), (x + s * 0.18, h * 0.76, x + s * 0.82, h * 0.76), (x + s * 0.18, h * 0.24, x + s * 0.18, h * 0.76), (x + s * 0.82, h * 0.24, x + s * 0.82, h * 0.76),
                      (x, h * 0.5, x + s * 0.18, h * 0.5), (x + s * 0.82, h * 0.5, x + s, h * 0.5), (m, 0, m, h * 0.24), (m, h * 0.76, m, h), (x + s * 0.34, h * 0.5, x + s * 0.66, h * 0.5), (m, h * 0.36, m, h * 0.64)]
    bars(p, lines, t, GREEN[0], GREEN[1], "#0c3a33")
    bars(p, [(0, t * 0.7, w, t * 0.7), (0, h - t * 0.8, w, h - t * 0.8)], t * 1.3, RED[0], RED[1], "#5a1418")
    if not seat:
        for i in range(n):      # 棂条当中别着的小团花
            x = (i + 0.5) * s
            p.disc(x, h * 0.48, h * 0.085, GOLD_D); p.disc(x, h * 0.475, h * 0.075, GOLD)
            for k in range(6):
                a = k * math.tau / 6
                p.disc(x + math.cos(a) * h * 0.045, h * 0.475 + math.sin(a) * h * 0.045, h * 0.02, GOLD_L)
            p.disc(x, h * 0.475, h * 0.02, RED[1])


def queti(p):
    """雀替：左边靠柱子，往右收。镂空的卷草，青绿红金"""
    w, h = p.w, p.h
    c = p.c
    c.new_path()
    c.move_to(0, 0); c.line_to(w, 0); c.line_to(w, h * 0.16)
    c.curve_to(w * 0.94, h * 0.34, w * 0.84, h * 0.22, w * 0.76, h * 0.40)
    c.curve_to(w * 0.68, h * 0.56, w * 0.56, h * 0.44, w * 0.48, h * 0.62)
    c.curve_to(w * 0.40, h * 0.78, w * 0.28, h * 0.66, w * 0.20, h * 0.86)
    c.curve_to(w * 0.14, h * 0.99, w * 0.06, h, 0, h)
    c.close_path()
    c.save(); c.clip_preserve(); p.fill(GREEN[0], keep=True); c.new_path()
    for x, y, r, pal, f in ((0.20, 0.34, 0.22, RED, 1), (0.50, 0.28, 0.19, BLUE, -1), (0.76, 0.17, 0.13, RED, 1), (0.14, 0.72, 0.14, BLUE, -1)):
        X, Y, R = x * w, y * h, r * h * 1.25
        for i in range(5):
            leaf(p, X, Y, R * 1.35, R * 0.34, -0.4 + i * 1.25, GREEN[1], GREEN[0], GREEN[2])
        spiral(p, X, Y, R, 1.3, math.pi, INK, R * 0.40, f)
        spiral(p, X, Y, R, 1.3, math.pi, pal[1], R * 0.28, f)
        spiral(p, X - 1, Y - 2, R, 1.3, math.pi, pal[2], R * 0.10, f)
        p.disc(X, Y, R * 0.20, GOLD)
    p.box(0, 0, w, h * 0.07, GOLD)
    c.restore()
    c.new_path()
    c.move_to(w, h * 0.16)
    c.curve_to(w * 0.94, h * 0.34, w * 0.84, h * 0.22, w * 0.76, h * 0.40)
    c.curve_to(w * 0.68, h * 0.56, w * 0.56, h * 0.44, w * 0.48, h * 0.62)
    c.curve_to(w * 0.40, h * 0.78, w * 0.28, h * 0.66, w * 0.20, h * 0.86)
    c.curve_to(w * 0.14, h * 0.99, w * 0.06, h, 0, h * 0.985)
    p.line(GOLD_D, h * 0.07, keep=True); p.line(GOLD, h * 0.045)


def lattice(p, kind):
    """隔扇的窗心，后头糊着纸：a 步步锦 b 龟背锦 c 冰裂纹"""
    w, h = p.w, p.h
    p.grad(0, 0, w * 0.5, h, [(0, "#fbf3dc"), (1, "#e6cfa2")])
    p.c.rectangle(0, 0, w, h); p.c.fill()
    t = w * 0.032
    L = []
    if kind == "a":
        for k in (0.13, 0.27, 0.41):
            x, y = w * k, h * k * 0.9
            L += [(x, y, w - x, y), (x, h - y, w - x, h - y), (x, y, x, h - y), (w - x, y, w - x, h - y)]
            for f in (0.3, 0.7):
                L += [(x - w * 0.14, y + (h - 2 * y) * f, x, y + (h - 2 * y) * f), (w - x, y + (h - 2 * y) * f, w - x + w * 0.14, y + (h - 2 * y) * f),
                      (x + (w - 2 * x) * f, y - h * 0.126, x + (w - 2 * x) * f, y), (x + (w - 2 * x) * f, h - y, x + (w - 2 * x) * f, h - y + h * 0.126)]
    elif kind == "b":
        r = w / 6
        for i in range(-1, 9):
            for j in range(-1, 14):
                x, y = i * r * 1.5, j * r * 0.866 * 2 + (r * 0.866 if i % 2 else 0)
                q = [(x + r * math.cos(a * math.pi / 3), y + r * math.sin(a * math.pi / 3)) for a in range(7)]
                L += [(*q[a], *q[a + 1]) for a in range(3)]
    else:
        rnd = random.Random(11)
        cells = [[(0, 0), (w, 0), (w, h), (0, h)]]
        def area(q): return abs(sum(q[i][0] * q[(i + 1) % len(q)][1] - q[(i + 1) % len(q)][0] * q[i][1] for i in range(len(q)))) / 2
        while max(map(area, cells)) > w * h / 26:
            cells.sort(key=area)
            q = cells.pop()
            n = len(q)
            ls = sorted(range(n), key=lambda i: -math.dist(q[i], q[(i + 1) % n]))
            i, j = sorted(ls[:2])
            a, b = rnd.uniform(0.36, 0.64), rnd.uniform(0.36, 0.64)
            A = tuple(q[i][k] * (1 - a) + q[(i + 1) % n][k] * a for k in (0, 1))
            B = tuple(q[j][k] * (1 - b) + q[(j + 1) % n][k] * b for k in (0, 1))
            L.append((*A, *B))
            cells += [q[:i + 1] + [A, B] + q[j + 1:], [A] + q[i + 1:j + 1] + [B]]
    for x0, y0, x1, y1 in L:      # 落在纸上的影
        p.c.new_path(); p.c.move_to(x0 + t * 0.7, y0 + t * 0.9); p.c.line_to(x1 + t * 0.7, y1 + t * 0.9)
        p.line("#c49a68", t)
    bars(p, L, t, RED[0], RED[1], "#5a1418")
    b = w * 0.05
    for q in ((0, 0, w, b), (0, h - b, w, b), (0, 0, b, h), (w - b, 0, b, h)):
        p.box(*q, RED[0])
    for q in ((b * 0.7, b * 0.7, w - b * 1.4, h - b * 1.4),):
        p.c.rectangle(*q); p.line(GOLD, b * 0.16)


def picture(p):
    """年画：胖娃娃抱鲤鱼"""
    w, h = p.w, p.h
    p.box(0, 0, w, h, "#f3dfb4")
    p.box(w * 0.05, h * 0.035, w * 0.9, h * 0.93, RED[1])
    p.box(w * 0.075, h * 0.05, w * 0.85, h * 0.90, "#f6d489")
    for i in range(6):      # 云
        x, y = w * (0.16 + 0.136 * i), h * (0.115 + 0.02 * (i % 2))
        for k, r in ((-1, 0.045), (0, 0.06), (1, 0.045)):
            p.disc(x + k * w * 0.045, y, w * r, BLUE[2])
    for i in range(3):      # 荷叶荷花
        leaf(p, w * (0.2 + i * 0.3), h * 0.90, w * 0.24, w * 0.09, -math.pi / 2 + (i - 1) * 0.5, GREEN[1], GREEN[0], GREEN[2])
    for s in (-1, 1):
        x, y = w * (0.5 + s * 0.31), h * 0.70
        for k in range(5):
            leaf(p, x, y, w * 0.14, w * 0.045, -math.pi / 2 + (k - 2) * 0.5, "#e86f86", None, "#f9c3c6")
    skin, blush = "#fbdcc0", "#f3a08c"
    p.disc(w * 0.5, h * 0.62, w * 0.235, skin)                 # 身子
    p.poly([(w * 0.33, h * 0.52), (w * 0.67, h * 0.52), (w * 0.61, h * 0.72), (w * 0.5, h * 0.76), (w * 0.39, h * 0.72)]); p.fill(RED[1], keep=True); p.line(GOLD, w * 0.014)
    for s in (-1, 1):
        p.disc(w * (0.5 + s * 0.17), h * 0.80, w * 0.085, skin)
        p.disc(w * (0.5 + s * 0.21), h * 0.83, w * 0.06, skin)
    p.disc(w * 0.5, h * 0.36, w * 0.19, skin)
    for s in (-1, 1):
        p.disc(w * (0.5 + s * 0.15), h * 0.26, w * 0.062, INK)
        p.box(w * (0.5 + s * 0.15) - w * 0.045, h * 0.277, w * 0.09, h * 0.014, RED[1])
        p.disc(w * (0.5 + s * 0.105), h * 0.395, w * 0.035, blush, 0.8)
        p.disc(w * (0.5 + s * 0.072), h * 0.355, w * 0.019, INK)
        p.disc(w * (0.5 + s * 0.072) - w * 0.005, h * 0.351, w * 0.006, "#ffffff")
    p.disc(w * 0.5, h * 0.235, w * 0.05, INK)
    p.c.new_path(); p.c.arc(w * 0.5, h * 0.395, w * 0.04, 0.3, math.pi - 0.3); p.line(RED[0], w * 0.012)
    c = p.c                                                    # 鲤鱼
    c.save(); c.translate(w * 0.5, h * 0.60); c.rotate(-0.28)
    for s in (-1, 1):
        leaf(p, w * 0.28, 0, w * 0.17, w * 0.06, s * 0.55, RED[1], GOLD, RED[2])
    c.new_path(); c.move_to(-w * 0.34, 0); c.curve_to(-w * 0.2, -h * 0.10, w * 0.14, -h * 0.085, w * 0.30, 0); c.curve_to(w * 0.14, h * 0.07, -w * 0.2, h * 0.08, -w * 0.34, 0)
    p.fill(RED[1], keep=True); p.line(INK, w * 0.010)
    for i in range(6):
        for j in range(3):
            c.new_path(); c.arc(-w * 0.12 + i * w * 0.062, (j - 1) * h * 0.030, w * 0.032, -1.3, 1.3); p.line(GOLD, w * 0.010)
    p.disc(-w * 0.25, -h * 0.012, w * 0.024, "#ffffff"); p.disc(-w * 0.25, -h * 0.012, w * 0.013, INK)
    c.restore()
    for s in (-1, 1):
        p.disc(w * (0.5 + s * 0.20), h * 0.565, w * 0.062, skin)
    p.text("年年有余", w * 0.5, h * 0.925, w * 0.085, RED[0])


# ------------------------------------------------------------- 西式石膏花。一律浅的，用的时候乘墙的颜色

P0, P1, P2, P3 = "#fffaf0", "#ece2d2", "#b9aaa6", "#7d7083"


def plaster(p, x, y, r, turns=1.25, start=0.0, flip=1, w=0.34):
    spiral(p, x + r * 0.05, y + r * 0.08, r, turns, start, P3, r * w * 1.25, flip)
    spiral(p, x, y, r, turns, start, P1, r * w, flip)
    spiral(p, x - r * 0.045, y - r * 0.06, r, turns, start, P0, r * w * 0.42, flip)
    p.disc(x + r * 0.02, y + r * 0.03, r * 0.20, P3); p.disc(x, y, r * 0.17, P0)


def acanthus(p, x, y, l, w, ang, n=5):
    """茛苕叶：一片大叶，边上一瓣一瓣翻着"""
    c = p.c
    c.save(); c.translate(x, y); c.rotate(ang)
    for off, col in ((l * 0.03, P3), (0, P1)):
        for i in range(n):
            t = (i + 0.4) / n
            for s in (-1, 1):
                leaf(p, l * t * 0.82, off, w * (1.15 - 0.55 * t), w * 0.24, s * (1.05 - 0.45 * t), col, None, P0 if col == P1 else None)
        leaf(p, 0, off, l, w * 0.30, 0, col, P2 if col == P1 else None, P0 if col == P1 else None)
    c.restore()


def cornice(p):
    """檐口线脚，从上往下：挑出的平檐、卵箭饰、一排齿、底下一道圆线"""
    w, h = p.w, p.h
    for a, b, c0, c1 in ((0, 0.16, P0, P1), (0.16, 0.24, P2, P3), (0.24, 0.52, P1, P2), (0.52, 0.58, P0, P2), (0.58, 0.86, P3, P2), (0.86, 1.0, P0, P2)):
        p.grad(0, a * h, 0, b * h, [(0, c0), (1, c1)]); p.c.rectangle(0, a * h, w, (b - a) * h + 1); p.c.fill()
    n = 32
    s = w / n
    for i in range(n + 1):      # 卵和箭
        x = (i + 0.5) * s
        for k, col in ((1.0, P3), (0.86, P2), (0.68, P1), (0.44, P0)):
            p.c.new_path(); p.c.save(); p.c.translate(x - (1 - k) * s * 0.06, h * (0.265 + 0.0)); p.c.scale(s * 0.36 * k, h * 0.235 * k); p.c.arc(0, 0.06, 1, 0, math.pi); p.c.restore(); p.fill(col)
        p.poly([(x + s * 0.5 - s * 0.05, h * 0.25), (x + s * 0.5 + s * 0.05, h * 0.25), (x + s * 0.5, h * 0.50)]); p.fill(P0)
    m = n * 2
    s = w / m
    for i in range(m):          # 齿
        x = i * s
        p.box(x + s * 0.18, h * 0.58, s * 0.62, h * 0.24, P1)
        p.box(x + s * 0.18, h * 0.58, s * 0.14, h * 0.24, P0)
        p.box(x + s * 0.18, h * 0.795, s * 0.62, h * 0.025, P3)


def garland(p):
    """一溜花环：果子和叶子编的带子，两头打着蝴蝶结"""
    w, h = p.w, p.h
    p.grad(0, 0, 0, h, [(0, P2), (0.12, P1), (1, "#dccfc4")]); p.c.rectangle(0, 0, w, h); p.c.fill()
    n = 8
    s = w / n
    rnd = random.Random(5)
    for i in range(-1, n + 1):
        x0 = i * s
        for off, dark in ((h * 0.035, True), (0, False)):
            rnd.seed(i % n)
            for k in range(23):
                t = k / 22
                x = x0 + s * t
                y = h * (0.24 + 0.50 * math.sin(math.pi * t)) + off
                r = h * (0.050 + 0.055 * math.sin(math.pi * t))
                sl = math.atan2(0.5 * h * math.pi * math.cos(math.pi * t), s)
                for q in (-1, 1):
                    leaf(p, x, y, r * 2.3, r * 0.62, sl + q * 1.0 + (0 if t < 0.5 else math.pi - q * 2.0 + q * 2.0), P3 if dark else P1, None, None if dark else P0)
                if k % 2 == 0:
                    a = rnd.uniform(-0.3, 0.3)
                    p.disc(x, y + a * r, r * 0.85, P3 if dark else P2)
                    if not dark:
                        p.disc(x - r * 0.12, y + a * r - r * 0.14, r * 0.70, P1); p.disc(x - r * 0.28, y + a * r - r * 0.32, r * 0.30, P0)
        for s2 in (-1, 1):      # 结
            leaf(p, x0, h * 0.22, h * 0.24, h * 0.085, -0.45 if s2 > 0 else math.pi + 0.45, P3); leaf(p, x0, h * 0.20, h * 0.24, h * 0.08, -0.45 if s2 > 0 else math.pi + 0.45, P1, P2, P0)
            leaf(p, x0, h * 0.24, h * 0.55, h * 0.045, math.pi / 2 - s2 * 0.16, P1, None, P0)
        p.disc(x0, h * 0.215, h * 0.07, P3); p.disc(x0, h * 0.20, h * 0.062, P0)
    for a, b in ((0, 0.05), (0.95, 1.0)):
        p.box(0, a * h, w, (b - a) * h, P0)
    p.box(0, 0.05 * h, w, 0.025 * h, P3)


def capital(p):
    """科林斯式柱头摊平的一面"""
    w, h = p.w, p.h
    p.c.new_path(); p.c.move_to(w * 0.02, 0); p.c.line_to(w * 0.98, 0); p.c.line_to(w * 0.94, h * 0.16); p.c.curve_to(w * 0.80, h * 0.5, w * 0.78, h * 0.8, w * 0.78, h); p.c.line_to(w * 0.22, h); p.c.curve_to(w * 0.22, h * 0.8, w * 0.20, h * 0.5, w * 0.06, h * 0.16); p.c.close_path(); p.fill(P2)
    for i, x in enumerate((0.30, 0.50, 0.70)):
        acanthus(p, x * w, h * 0.66, h * 0.44, h * 0.15, -math.pi / 2 + (x - 0.5) * 0.9, 4)
    for x in (0.24, 0.415, 0.585, 0.76):
        acanthus(p, x * w, h * 0.97, h * 0.44, h * 0.15, -math.pi / 2 + (x - 0.5) * 0.25, 4)
    for s in (-1, 1):
        plaster(p, w * (0.5 + s * 0.36), h * 0.28, h * 0.14, 1.3, 0 if s < 0 else math.pi, s)
    p.grad(0, 0, 0, h * 0.14, [(0, P0), (1, P1)]); p.c.rectangle(0, 0, w, h * 0.12); p.c.fill(); p.box(0, h * 0.12, w, h * 0.03, P3)
    plaster(p, w * 0.5, h * 0.12, h * 0.07, 1.0)
    p.box(w * 0.20, h * 0.95, w * 0.60, h * 0.05, P0)


def keystone(p):
    w, h = p.w, p.h
    p.poly([(w * 0.06, 0), (w * 0.94, 0), (w * 0.76, h), (w * 0.24, h)]); p.fill(P2)
    p.poly([(w * 0.10, h * 0.02), (w * 0.90, h * 0.02), (w * 0.72, h * 0.95), (w * 0.28, h * 0.95)]); p.fill(P1)
    acanthus(p, w * 0.5, h * 0.20, h * 0.70, w * 0.26, math.pi / 2, 5)
    for s in (-1, 1):
        plaster(p, w * (0.5 + s * 0.20), h * 0.16, w * 0.15, 1.2, math.pi / 2, s)
    p.box(w * 0.06, 0, w * 0.88, h * 0.05, P0)


def rosette(p):
    w, h = p.w, p.h
    x, y, r = w / 2, h / 2, w * 0.47
    p.disc(x + 1, y + 3, r, P3); p.disc(x, y, r * 0.97, P1); p.disc(x, y, r * 0.84, P2)
    for lay, (n, k) in enumerate(((10, 0.82), (6, 0.52))):
        for i in range(n):
            a = math.tau * (i + lay * 0.5) / n
            leaf(p, x + 1, y + 2, r * k, r * 0.20, a, P3); leaf(p, x, y, r * k, r * 0.19, a, P1, P2, P0)
    p.disc(x, y, r * 0.17, P3); p.disc(x - 1, y - 1, r * 0.14, P0)


def cartouche(p):
    """门头上的盾形花饰：当中空着能写字，两边卷草，底下垂花"""
    w, h = p.w, p.h
    for s in (-1, 1):
        acanthus(p, w * (0.5 + s * 0.16), h * 0.62, w * 0.34, h * 0.13, 0.35 if s > 0 else math.pi - 0.35, 6)
        acanthus(p, w * (0.5 + s * 0.16), h * 0.36, w * 0.26, h * 0.11, -0.45 if s > 0 else math.pi + 0.45, 5)
        plaster(p, w * (0.5 + s * 0.27), h * 0.50, h * 0.15, 1.35, math.pi if s > 0 else 0, s)
        plaster(p, w * (0.5 + s * 0.40), h * 0.74, h * 0.085, 1.2, math.pi if s > 0 else 0, -s)
        plaster(p, w * (0.5 + s * 0.13), h * 0.13, h * 0.095, 1.2, math.pi / 2, s)
    for i in range(5):
        acanthus(p, w * 0.5, h * 0.80, h * 0.22, h * 0.07, math.pi / 2 + (i - 2) * 0.42, 3)
    for off, k, col in ((h * 0.02, 1.04, P3), (0, 1.0, P0), (0, 0.90, P2), (h * 0.006, 0.84, "#f3ead9")):
        c = p.c
        c.new_path(); c.save(); c.translate(w * 0.5, h * 0.47 + off); c.scale(h * 0.27 * k, h * 0.35 * k); c.arc(0, 0, 1, 0, math.tau); c.restore(); p.fill(col)
    acanthus(p, w * 0.5, h * 0.20, h * 0.20, h * 0.10, -math.pi / 2, 4)


def pediment(p):
    """窗楣上的弧形花：当中一朵贝壳，两边叶子"""
    w, h = p.w, p.h
    for s in (-1, 1):
        acanthus(p, w * (0.5 + s * 0.10), h * 0.72, w * 0.36, h * 0.24, 0.10 if s > 0 else math.pi - 0.10, 7)
        plaster(p, w * (0.5 + s * 0.20), h * 0.56, h * 0.22, 1.3, math.pi if s > 0 else 0, s)
    for off, a0, b0 in ((h * 0.03, P3, None), (0, P1, P0)):
        for i in range(9):
            leaf(p, w * 0.5, h * 0.92 + off, h * 0.82, h * 0.085, -math.pi / 2 + (i - 4) * 0.27, a0, P2 if b0 else None, b0)
    p.disc(w * 0.5, h * 0.90, h * 0.10, P0)


def iron(p):
    """阳台的铁花：一格一个心形卷草，中间一朵花。透空的"""
    w, h = p.w, p.h
    n = 8
    s = w / n
    t = h * 0.040
    col, lit = "#26343a", "#5f7a80"
    for i in range(n + 1):
        x = i * s
        m = x + s / 2
        for px, ww in ((x, 1.5), (x + s * 0.06, 0.7), (x + s * 0.94, 0.7)):
            p.box(px - t * ww / 2, h * 0.03, t * ww, h * 0.94, col); p.box(px - t * ww / 2, h * 0.03, t * ww * 0.3, h * 0.94, lit)
        for f in (-1, 1):
            for g in (-1, 1):
                X, Y, R = m + f * s * 0.21, h * (0.5 + g * 0.21), h * 0.17
                st = math.pi / 2 * (-g)
                spiral(p, X, Y, R, 1.45, math.pi if f > 0 else 0, col, t * 0.95, f * g)
                spiral(p, X - 1, Y - 1, R, 1.45, math.pi if f > 0 else 0, lit, t * 0.28, f * g)
                leaf(p, X + f * R * 0.3, Y + g * R * 0.95, h * 0.13, h * 0.035, 0.3 * g if f > 0 else math.pi - 0.3 * g, col, None, lit)
        p.c.new_path(); p.c.save(); p.c.translate(m, h / 2); p.c.scale(h * 0.10, h * 0.36); p.c.arc(0, 0, 1, 0, math.tau); p.c.restore(); p.line(col, t * 0.8)
        for k in range(8):
            leaf(p, m, h / 2, h * 0.115, h * 0.030, k * math.tau / 8, GOLD_D, None, GOLD)
        p.disc(m, h / 2, h * 0.030, GOLD_L)
    for y, ww in ((0.03, 1.7), (0.13, 0.8), (0.87, 0.8), (0.97, 1.7)):
        p.box(0, y * h - t * ww / 2, w, t * ww, col); p.box(0, y * h - t * ww / 2, w, t * ww * 0.3, lit)


def glass(p, fan=False):
    """彩色玻璃：铅条分格，花和藤"""
    w, h = p.w, p.h
    c = p.c
    c.save()
    if fan:
        c.new_path(); c.move_to(0, h); c.arc(w / 2, h, w / 2, math.pi, math.tau); c.close_path(); c.clip()
    p.grad(0, 0, w, h, [(0, "#cfe9e2"), (0.5, "#9ecfd0"), (1, "#f0e3b0")]); c.rectangle(0, 0, w, h); c.fill()
    pals = ["#e35f6c", "#f2b84b", "#3f9c84", "#4f8fc0", "#f0946a", "#8f6fb0"]
    lead = "#2d333c"
    if fan:
        for r0, r1, n in ((0.98, 0.72, 9), (0.72, 0.42, 7), (0.42, 0.0, 5)):
            for i in range(n):
                a0, a1 = math.pi * (1 + i / n), math.pi * (1 + (i + 1) / n)
                c.new_path(); c.arc(w / 2, h, w / 2 * r0, a0, a1); c.arc_negative(w / 2, h, max(w / 2 * r1, 0.1), a1, a0); c.close_path()
                p.fill(pals[(i + n) % 6] if (i + n) % 2 else "#dff0e4", 0.92, keep=True); p.line(lead, w * 0.013)
        for i in range(7):
            leaf(p, w / 2, h, w * 0.19, w * 0.035, math.pi + math.pi * (i + 0.5) / 7, "#e35f6c", lead, "#f6a5a0")
        p.disc(w / 2, h, w * 0.055, GOLD)
    else:
        for i in range(4):
            for j in range(6):
                p.c.rectangle(i * w / 4, j * h / 6, w / 4, h / 6); p.fill(["#d9efe6", "#bfe0dc", "#eef0cf", "#cfe4ee"][(i * 3 + j * 5) % 4], 0.9, keep=True); p.line(lead, w * 0.012)
        c.new_path(); c.move_to(w * 0.5, h); c.curve_to(w * 0.30, h * 0.75, w * 0.74, h * 0.55, w * 0.5, h * 0.24); p.line(lead, w * 0.050, keep=True); p.line("#3f9c84", w * 0.028)
        for i, (x, y, a) in enumerate(((0.43, 0.82, 2.6), (0.55, 0.70, -0.2), (0.60, 0.56, 3.0), (0.57, 0.44, 0.2), (0.53, 0.33, 3.4))):
            leaf(p, x * w, y * h, w * 0.30, w * 0.085, a, lead); leaf(p, x * w, y * h, w * 0.27, w * 0.066, a, "#3f9c84", lead, "#8fd0ab")
        for x, y, r, col in ((0.5, 0.22, 0.20, "#e35f6c"), (0.25, 0.52, 0.12, "#f2b84b"), (0.78, 0.72, 0.13, "#f0946a")):
            for i in range(7):
                a = math.tau * i / 7
                p.disc(x * w + math.cos(a) * r * w * 0.55, y * h + math.sin(a) * r * w * 0.55, r * w * 0.40, lead); p.disc(x * w + math.cos(a) * r * w * 0.55, y * h + math.sin(a) * r * w * 0.55, r * w * 0.34, mix(col, "#ffffff", 0.22 * (i % 2)))
            p.disc(x * w, y * h, r * w * 0.30, lead); p.disc(x * w, y * h, r * w * 0.24, GOLD_L)
        for q in ((0, 0, w, w * 0.04), (0, h - w * 0.04, w, w * 0.04), (0, 0, w * 0.04, h), (w * 0.96, 0, w * 0.04, h)):
            p.box(*q, lead)
    c.save(); c.new_path(); c.move_to(w * 0.05, h * 0.62); c.line_to(w * 0.40, h * 0.02); c.line_to(w * 0.56, h * 0.02); c.line_to(w * 0.16, h * 0.72); c.close_path(); p.fill("#ffffff", 0.16); c.restore()
    c.restore()


def crest(p):
    """铁门、花架顶上的一道铁花：当中高两头低"""
    w, h = p.w, p.h
    col, lit = "#26343a", "#5f7a80"
    t = h * 0.045
    for s in (-1, 1):
        for i, (x, r) in enumerate(((0.10, 0.30), (0.215, 0.245), (0.315, 0.20), (0.40, 0.155), (0.468, 0.11))):
            X, R = w * (0.5 + s * x), h * r
            Y = h * 0.93 - R
            a = math.pi / 2
            spiral(p, X, Y, R, 1.5, a, col, t * 1.05, -s if i % 2 == 0 else s); spiral(p, X - 1, Y - 1, R, 1.5, a, lit, t * 0.3, -s if i % 2 == 0 else s)
            leaf(p, X, Y - R, R * 0.9, R * 0.22, -math.pi / 2 + s * 0.7, GOLD_D, None, GOLD)
    for i in range(5):
        leaf(p, w / 2, h * 0.90, h * (0.84 - abs(i - 2) * 0.12), h * 0.075, -math.pi / 2 + (i - 2) * 0.30, GOLD_D, None, GOLD)
    p.box(0, h * 0.92, w, h * 0.07, col); p.box(0, h * 0.92, w, h * 0.02, lit)


# ------------------------------------------------------------- 货架、书架、地铁

def label(p):
    """十六样包装的脸：每样 128 × 160"""
    W, h = 128, p.h
    goods = [("酱油", "#8c2f24", "#f4e3b8", "jar"), ("香醋", "#2f5c50", "#f6eccc", "jar"), ("茶叶", "#2e7d5b", "#f2d98a", "leaf"), ("饼干", "#e7a93c", "#8c2f24", "round"),
             ("麻花", "#c43a34", "#fbe7a4", "twist"), ("香皂", "#f1b6bd", "#b23a5c", "flower"), ("洋火", "#f0c84a", "#a5262a", "sun"), ("白糖", "#dcebf0", "#2f6ea8", "round"),
             ("辣酱", "#a5262a", "#f0c84a", "leaf"), ("奶粉", "#4f8fc0", "#fffaf0", "flower"), ("挂面", "#f6ecd2", "#c43a34", "stripe"), ("罐头", "#3f9c84", "#f6d489", "fruit"),
             ("桂花糕", "#f2d06a", "#8c4a1e", "flower"), ("电池", "#2b3f6c", "#f2b84b", "stripe"), ("蜡烛", "#c43a34", "#fbe7a4", "sun"), ("汽水", "#f0843c", "#fffaf0", "fruit")]
    for i, (name, a, b, kind) in enumerate(goods):
        c = p.c
        c.save(); c.translate(i * W, 0)
        q = Pen(c, W, h)
        q.box(0, 0, W, h, a)
        q.box(0, 0, W, h * 0.05, mix(a, "#ffffff", 0.45)); q.box(0, h * 0.95, W, h * 0.05, mix(a, INK, 0.45))
        c.rectangle(W * 0.07, h * 0.08, W * 0.86, h * 0.84); q.line(b, 2.2)
        x, y = W / 2, h * 0.63
        dk = mix(a, INK, 0.25)
        q.disc(x, y, W * 0.30, mix(b, "#ffffff", 0.15)); q.disc(x, y, W * 0.265, mix(b, a, 0.14))
        if kind in ("flower", "fruit"):
            for k in range(6):
                t = k * math.tau / 6
                if kind == "flower":
                    leaf(q, x, y, W * 0.22, W * 0.07, t, a if a != b else dk, None, mix(a, "#ffffff", 0.4))
                elif k < 3:
                    q.disc(x + (k - 1) * W * 0.11, y + (W * 0.05 if k != 1 else -W * 0.04), W * 0.085, ["#e35f6c", "#f2a13c", "#d9485f"][k])
            leaf(q, x, y - W * 0.08, W * 0.15, W * 0.04, -0.7, "#2e7d5b"); q.disc(x, y, W * 0.045, GOLD)
        elif kind == "leaf":
            for k in (-0.7, 0, 0.7):
                leaf(q, x, y + W * 0.16, W * 0.33, W * 0.07, -math.pi / 2 + k, a, b, mix(a, "#ffffff", 0.3))
        elif kind == "sun":
            for k in range(12):
                leaf(q, x, y, W * 0.24, W * 0.03, k * math.tau / 12, a if kind == "sun" else b)
            q.disc(x, y, W * 0.11, a)
        elif kind == "twist":
            for k in range(7):
                leaf(q, x - W * 0.20 + k * W * 0.066, y + W * 0.05, W * 0.14, W * 0.035, -0.8, "#c9802c", None, "#f2b65a")
        elif kind == "stripe":
            for k in range(5):
                q.box(x - W * 0.18 + k * W * 0.08, y - W * 0.16, W * 0.04, W * 0.32, a if name == "电池" else b)
        elif kind == "jar":
            c.new_path(); c.arc(x, y + W * 0.03, W * 0.15, 0, math.tau); q.fill(a); q.box(x - W * 0.07, y - W * 0.19, W * 0.14, W * 0.09, a); q.box(x - W * 0.09, y - W * 0.20, W * 0.18, W * 0.03, dk)
        else:
            q.disc(x, y, W * 0.17, mix(a, "#ffffff", 0.15)); q.disc(x, y, W * 0.10, a)
        q.text(name, W / 2, h * 0.245, W * (0.30 if len(name) == 2 else 0.235), b)
        q.box(W * 0.20, h * 0.385, W * 0.60, 2, b)
        c.restore()


def spine(p):
    """一排书脊，能左右接"""
    w, h = p.w, p.h
    rnd = random.Random(3)
    p.box(0, 0, w, h, "#2c2026")
    cols = ["#8c2f24", "#2e6b5b", "#2f4f86", "#d9a441", "#c9c0a8", "#6f4f70", "#b3563a", "#3f5f5a", "#e6dcc4", "#9c2f46", "#54718a", "#4a3a34"]
    x = 0.0
    while x < w - 6:
        t = min(rnd.choice([18, 22, 26, 30, 36, 44]), w - x)
        H = h * rnd.uniform(0.72, 0.97)
        col = rnd.choice(cols)
        y = h - H
        p.grad(x, 0, x + t, 0, [(0, mix(col, "#ffffff", 0.18)), (0.3, col), (1, mix(col, INK, 0.42))]); p.c.rectangle(x, y, t, H); p.c.fill()
        ink = "#f2dfa6" if sum(rgb(col)[:3]) < 1.7 else "#6a3a2c"
        k = rnd.random()
        if k < 0.55:
            p.box(x + 2, y + H * 0.10, t - 4, 2.4, ink); p.box(x + 2, y + H * 0.13, t - 4, 1.2, ink); p.box(x + 2, y + H * 0.86, t - 4, 2.4, ink)
        if t >= 22:
            title = rnd.choice(["聊斋", "红楼", "水浒", "三国", "西游", "辞源", "诗选", "史记", "算术", "地理", "菜谱", "画谱", "棋谱", "词典", "小说", "津门"])
            p.text(title, x + t / 2, y + H * 0.33, min(t * 0.66, 20), ink, vertical=True)
            if k > 0.5:
                p.disc(x + t / 2, y + H * 0.73, t * 0.18, ink)
        p.box(x + t - 1.4, y, 1.4, H, INK)
        x += t


def metro_map(p):
    """线路图：一号线、二号线，八个站"""
    w, h = p.w, p.h
    p.box(0, 0, w, h, "#f6f1e4"); p.box(0, 0, w, h * 0.10, "#2E8B7A"); p.box(0, h * 0.94, w, h * 0.06, "#2E8B7A")
    for y, col, names, tag in ((0.42, "#D9485F", ["火车站", "东大街", "百货大楼", "公园"], "1"), (0.76, "#2f6ea8", ["新小区", "戏台", "百货大楼", "医院", "大学"], "2")):
        x0, x1 = w * 0.15, w * 0.93
        p.box(x0, y * h - 4, x1 - x0, 8, col)
        p.disc(w * 0.07, y * h, h * 0.13, col); p.text(tag, w * 0.07, y * h, h * 0.18, "#ffffff")
        for i, nm in enumerate(names):
            x = x0 + (x1 - x0) * i / (len(names) - 1)
            p.disc(x, y * h, 8.5, INK); p.disc(x, y * h, 6, "#ffffff")
            p.text(nm, x, y * h - h * 0.15, h * 0.145, INK)


def tile(p):
    """花地砖：四块拼一朵"""
    w, h = p.w, p.h
    p.box(0, 0, w, h, "#e9dfc6")
    for x, y in ((0, 0), (w, 0), (0, h), (w, h)):
        p.disc(x, y, w * 0.42, "#2E8B7A"); p.disc(x, y, w * 0.34, "#e9dfc6"); p.disc(x, y, w * 0.24, "#c9503f")
    for i in range(8):
        leaf(p, w / 2, h / 2, w * 0.40, w * 0.085, i * math.tau / 8, "#c9503f" if i % 2 else "#2f4f86", None, None)
    p.disc(w / 2, h / 2, w * 0.10, "#e7b949")
    p.c.rectangle(0, 0, w, h); p.line("#b7a888", 2.5)


def ads(p):
    """地铁里的小广告牌，五张"""
    h = p.h
    W = p.w / 5
    for i, (a, b, t1, t2) in enumerate((("#D9485F", "#f6f1e4", "桂发祥的麻花", "掰开是酥的"), ("#2E8B7A", "#fbe7a4", "公园荷花开了", "六月到八月"), ("#2f4f86", "#f2b84b", "晚场电影", "散场有末班车"), ("#e7a93c", "#5a2c1e", "旧书市集", "礼拜天 书店门口"), ("#4A3546", "#f3b6c2", "戏台今晚有戏", "七点开锣"))):
        c = p.c
        c.save(); c.translate(i * W, 0)
        q = Pen(c, W, h)
        q.box(0, 0, W, h, a)
        for k in range(5):
            q.disc(W * 0.86, h * 0.9, h * (0.9 - k * 0.17), mix(a, b, 0.12 + k * 0.10))
        q.text(t1 if t1 != "桂发祥的麻花" else "刚出锅的麻花", W * 0.40, h * 0.36, h * 0.245, b); q.text(t2, W * 0.34, h * 0.70, h * 0.15, b, False)
        c.restore()


# ------------------------------------------------------------- 铺街那条线点的

def grille(p, kind):
    """老楼窗外的铁花格：一根根扁铁弯出来的。浅灰，用的时候乘漆的颜色（墨绿、天蓝、白）"""
    w, h = p.w, p.h
    t = w * 0.030
    L, R = [], []
    e = t * 0.9
    L += [(e, e, w - e, e), (e, h - e, w - e, h - e), (e, e, e, h - e), (w - e, e, w - e, h - e)]
    if kind == "a":        # 井字加圆
        for k in (0.25, 0.5, 0.75):
            L.append((w * k, e, w * k, h - e))
        L += [(e, h * 0.27, w - e, h * 0.27), (e, h * 0.73, w - e, h * 0.73)]
        R += [(w * x, h * 0.5, w * 0.115) for x in (0.125, 0.375, 0.625, 0.875)]
    elif kind == "b":      # 菱形套菱形
        for k in (0.5, 0.28):
            L += [(w * (0.5 - k), h / 2, w / 2, h * (0.5 - k)), (w / 2, h * (0.5 - k), w * (0.5 + k), h / 2), (w * (0.5 + k), h / 2, w / 2, h * (0.5 + k)), (w / 2, h * (0.5 + k), w * (0.5 - k), h / 2)]
        L += [(0, h / 2, w * 0.22, h / 2), (w * 0.78, h / 2, w, h / 2), (w / 2, 0, w / 2, h * 0.22), (w / 2, h * 0.78, w / 2, h)]
        R.append((w / 2, h / 2, w * 0.10))
    elif kind == "c":      # 太阳和海浪
        for i in range(7):
            a = math.pi * (1 + (i + 0.5) / 7)
            L.append((w / 2 + math.cos(a) * w * 0.17, h * 0.62 + math.sin(a) * w * 0.17, w / 2 + math.cos(a) * w * 0.62, h * 0.62 + math.sin(a) * w * 0.62))
        L.append((e, h * 0.62, w - e, h * 0.62))
        R += [(w / 2, h * 0.62, w * 0.17), (w * 0.2, h * 0.80, w * 0.10), (w * 0.4, h * 0.80, w * 0.10), (w * 0.6, h * 0.80, w * 0.10), (w * 0.8, h * 0.80, w * 0.10)]
    else:                  # 竖条，当中一道如意
        for i in range(1, 8):
            L.append((w * i / 8, e, w * i / 8, h * 0.34)); L.append((w * i / 8, h * 0.66, w * i / 8, h - e))
        L += [(e, h * 0.34, w - e, h * 0.34), (e, h * 0.66, w - e, h * 0.66)]
        R += [(w * (0.125 + 0.25 * i), h * 0.5, w * 0.10) for i in range(4)]
    for off, col, k in ((t * 0.34, "#5c666c", 1.0), (0, "#c9d2d0", 1.0), (-t * 0.24, "#ffffff", 0.34)):
        c = p.c
        c.save()
        c.rectangle(0, 0, w, h); c.clip()
        for x0, y0, x1, y1 in L:
            c.new_path(); c.move_to(x0, y0 + off); c.line_to(x1, y1 + off); p.line(col, t * k)
        for x, y, r in R:
            c.new_path(); c.arc(x, y + off, r, 0, math.tau); p.line(col, t * k)
        c.restore()


def floor(p, kind):
    """水泥花砖，四边接得上"""
    w, h = p.w, p.h
    if kind == "a":        # 二乘二，四片叶子攒一朵
        p.box(0, 0, w, h, "#e6dcc5")
        for i in range(2):
            for j in range(2):
                x, y = (i + 0.5) * w / 2, (j + 0.5) * h / 2
                for k in range(4):
                    leaf(p, x, y, w * 0.33, w * 0.075, k * math.pi / 2 + math.pi / 4, "#2f7f70", None, "#4f9f8c")
                    leaf(p, x, y, w * 0.20, w * 0.05, k * math.pi / 2, "#b9503f")
                p.disc(x, y, w * 0.035, "#e6c069")
        for x in (0, w / 2, w):
            for y in (0, h / 2, h):
                p.disc(x, y, w * 0.07, "#4a3f52"); p.disc(x, y, w * 0.042, "#e6dcc5")
    elif kind == "b":      # 立体方块
        s = w / 4
        q = s * 0.5
        p.box(0, 0, w, h, "#d9cfb8")
        for j in range(-1, 6):
            for i in range(-1, 5):
                x, y = i * s + (q if j % 2 else 0), j * h / 4
                H = h / 4
                p.poly([(x, y), (x + q, y + H / 3), (x + q, y + H), (x, y + H * 2 / 3)]); p.fill("#8d6a62")
                p.poly([(x + s, y), (x + q, y + H / 3), (x + q, y + H), (x + s, y + H * 2 / 3)]); p.fill("#c39a7a")
    else:                  # 一圈圈的花，深底
        p.box(0, 0, w, h, "#7f3f3a")
        for x, y in ((w / 2, h / 2), (0, 0), (w, 0), (0, h), (w, h)):
            p.disc(x, y, w * 0.34, "#e6dcc5"); p.disc(x, y, w * 0.30, "#3c5f74"); p.disc(x, y, w * 0.22, "#e6dcc5")
            for k in range(8):
                leaf(p, x, y, w * 0.20, w * 0.045, k * math.tau / 8, "#b9503f" if k % 2 else "#3c5f74")
            p.disc(x, y, w * 0.045, "#e6c069")
    n = 2
    for i in range(n + 1):
        p.box(i * w / n - 1, 0, 2, h, "#8f8474", 0.8); p.box(0, i * h / n - 1, w, 2, "#8f8474", 0.8)


def panel(p, x, y, w, h, col, t=6, sunk=True):
    """一块镶板：凹进去的上左暗、下右亮，再凸一块"""
    lo, hi = mix(col, INK, 0.5), mix(col, "#ffffff", 0.42)
    a, b = (lo, hi) if sunk else (hi, lo)
    p.box(x, y, w, h, col)
    p.poly([(x, y), (x + w, y), (x + w - t, y + t), (x + t, y + t), (x + t, y + h - t), (x, y + h)]); p.fill(a)
    p.poly([(x + w, y + h), (x, y + h), (x + t, y + h - t), (x + w - t, y + h - t), (x + w - t, y + t), (x + w, y)]); p.fill(b)
    p.box(x + t, y + t, w - 2 * t, h - 2 * t, mix(col, INK, 0.10) if sunk else mix(col, "#ffffff", 0.08))


def door(p, kind):
    """老式木门一扇。浅木色，用的时候乘漆的颜色"""
    w, h = p.w, p.h
    base = "#d8cdb9"
    panel(p, 0, 0, w, h, base, 7, False)
    if kind == "a":        # 西式：上头两条竖玻璃，下头两块凸板
        for x in (0.13, 0.54):
            panel(p, w * x, h * 0.07, w * 0.33, h * 0.40, base, 7)
            p.grad(0, h * 0.09, w * 0.4, h * 0.45, [(0, "#a9c9cf"), (0.5, "#6f95a3"), (1, "#8fb3ba")]); p.c.rectangle(w * x + 11, h * 0.07 + 11, w * 0.33 - 22, h * 0.40 - 22); p.c.fill()
            p.poly([(w * x + 14, h * 0.30), (w * (x + 0.20), h * 0.10), (w * (x + 0.27), h * 0.10), (w * x + 14, h * 0.37)]); p.fill("#ffffff", 0.30)
            p.box(w * x + 8, h * 0.265, w * 0.33 - 16, 6, base)
            panel(p, w * x, h * 0.62, w * 0.33, h * 0.31, base, 7)
            panel(p, w * x + 17, h * 0.62 + 17, w * 0.33 - 34, h * 0.31 - 34, base, 8, False)
        panel(p, w * 0.13, h * 0.51, w * 0.74, h * 0.07, base, 5)
        p.disc(w * 0.91, h * 0.545, w * 0.040, GOLD_D); p.disc(w * 0.905, h * 0.541, w * 0.030, GOLD); p.disc(w * 0.898, h * 0.538, w * 0.012, GOLD_L)
    else:                  # 中式：绦环板、如意裙板
        for y, H in ((0.05, 0.10), (0.18, 0.37), (0.58, 0.08), (0.69, 0.26)):
            panel(p, w * 0.11, h * y, w * 0.78, h * H, base, 7)
        for i in range(1, 6):      # 上头竖棂
            x = w * (0.11 + 0.13 * i)
            p.box(x - 5, h * 0.20, 10, h * 0.33, base); p.box(x - 5, h * 0.20, 3, h * 0.33, "#ffffff", 0.5); p.box(x + 3, h * 0.20, 3, h * 0.33, INK, 0.4)
        for y in (0.28, 0.45):
            p.box(w * 0.13, h * y, w * 0.74, 9, base); p.box(w * 0.13, h * y + 7, w * 0.74, 3, INK, 0.4)
        x, y, r = w / 2, h * 0.82, w * 0.20
        for off, col in ((3, mix(base, INK, 0.45)), (0, mix(base, "#ffffff", 0.35))):
            for s in (-1, 1):
                spiral(p, x + s * r * 0.62, y + off, r * 0.55, 1.4, math.pi if s > 0 else 0, col, 7, s)
            for k in range(5):
                leaf(p, x, y + r * 0.5 + off, r * 1.25, r * 0.16, -math.pi / 2 + (k - 2) * 0.5, col)
        for y in (0.10, 0.62):
            for s in (-1, 1):
                leaf(p, w / 2, h * y, w * 0.30, h * 0.022, 0 if s > 0 else math.pi, mix(base, "#ffffff", 0.35), mix(base, INK, 0.4))
            p.disc(w / 2, h * y, h * 0.018, GOLD)
        p.disc(w * 0.055, h * 0.55, w * 0.032, GOLD_D); p.c.new_path(); p.c.arc(w * 0.055, h * 0.575, w * 0.035, 0, math.tau); p.line(GOLD, 4)


def louver(p):
    """一扇百叶窗，浅色，乘漆的颜色"""
    w, h = p.w, p.h
    base = "#dcd5c6"
    panel(p, 0, 0, w, h, base, 6, False)
    for y0, y1 in ((0.045, 0.475), (0.525, 0.955)):
        x, W = w * 0.13, w * 0.74
        p.box(x - 5, h * y0 - 5, W + 10, h * (y1 - y0) + 10, mix(base, INK, 0.55))
        n = 11
        H = h * (y1 - y0) / n
        for i in range(n):
            y = h * y0 + i * H
            p.grad(0, y, 0, y + H, [(0, mix(base, INK, 0.55)), (0.22, mix(base, INK, 0.30)), (0.6, base), (0.84, "#ffffff"), (1, mix(base, INK, 0.35))]); p.c.rectangle(x, y, W, H); p.c.fill()
    p.box(w * 0.90, h * 0.47, w * 0.035, h * 0.06, "#6f6a70"); p.box(w * 0.90, h * 0.47, w * 0.014, h * 0.06, "#b9b4b4")


def shopwin(p, kind):
    """橱窗里头：a 一层层货架，b 衣裳模特和帽子"""
    w, h = p.w, p.h
    p.grad(0, 0, 0, h, [(0, "#f4cf8c"), (0.45, "#c98f5f"), (1, "#7a4b4a")]); p.c.rectangle(0, 0, w, h); p.c.fill()
    rnd = random.Random(8 if kind == "a" else 9)
    cols = ["#c43a34", "#2E8B7A", "#e7b949", "#f6ecd2", "#3a6cb0", "#D9485F", "#8c5a3a", "#9fd8bb", "#f0946a"]
    if kind == "a":
        for r in range(4):
            y = h * (0.245 + r * 0.245)
            p.box(0, y - h * 0.225, w, h * 0.03, INK, 0.20)
            x = 10
            while x < w - 26:
                W, H = rnd.uniform(18, 36), h * rnd.uniform(0.10, 0.185)
                col = rnd.choice(cols)
                k = rnd.randrange(4)
                n = rnd.randint(2, 4)
                for _ in range(n):
                    if x + W > w - 8:
                        break
                    p.box(x + 3, y - H + 3, W, H, INK, 0.28)
                    if k == 0:       # 盒
                        p.box(x, y - H, W, H, col); p.box(x, y - H, W, 3, "#ffffff", 0.45); p.box(x + W * 0.16, y - H * 0.66, W * 0.68, H * 0.34, mix(col, "#fffaf0", 0.75)); p.box(x + W * 0.28, y - H * 0.54, W * 0.44, 2.5, mix(col, INK, 0.3))
                    elif k == 1:     # 瓶
                        p.box(x + W * 0.10, y - H * 0.70, W * 0.80, H * 0.70, col); p.disc(x + W / 2, y - H * 0.70, W * 0.40, col); p.box(x + W * 0.34, y - H, W * 0.32, H * 0.3, mix(col, INK, 0.25))
                        p.box(x + W * 0.10, y - H * 0.50, W * 0.80, H * 0.28, "#fbf3dc"); p.box(x + W * 0.18, y - H * 0.72, W * 0.10, H * 0.66, "#ffffff", 0.45)
                    elif k == 2:     # 罐
                        p.box(x, y - H * 0.8, W, H * 0.8, mix(col, "#ffffff", 0.1)); p.box(x - 1, y - H * 0.86, W + 2, H * 0.14, mix(col, INK, 0.4)); p.disc(x + W / 2, y - H * 0.38, W * 0.26, "#fbf3dc"); p.disc(x + W / 2, y - H * 0.38, W * 0.15, mix(col, INK, 0.15))
                    else:            # 一摞
                        for q in range(4):
                            p.box(x + (q % 2) * 2, y - H * 0.24 * (q + 1), W, H * 0.22, cols[(q + int(x)) % 9]); p.box(x + (q % 2) * 2, y - H * 0.24 * (q + 1), W, 2, "#ffffff", 0.5)
                    x += W + 3
                x += rnd.uniform(4, 14)
            p.box(0, y, w, h * 0.030, "#e9dcc0"); p.box(0, y + h * 0.022, w, h * 0.014, "#6b4540")
    else:
        for i, (x, col) in enumerate(((0.16, "#D9485F"), (0.39, "#2E8B7A"), (0.62, "#e7b949"), (0.85, "#3a6cb0"))):
            X, y = w * x, h * 0.96
            p.box(X - 2.5, h * 0.66, 5, h * 0.28, "#3a3038"); p.disc(X, y, 20, "#3a3038", 0.9)
            dk, lt = mix(col, INK, 0.3), mix(col, "#ffffff", 0.35)
            p.box(X - 6, h * 0.13, 12, h * 0.08, "#ecd9b8")
            p.poly([(X - 14, h * 0.20), (X + 14, h * 0.20), (X + 34, h * 0.25), (X + 30, h * 0.44), (X + 20, h * 0.42), (X + 18, h * 0.50), (X + (46 if i % 2 == 0 else 24), h * 0.84), (X - (46 if i % 2 == 0 else 24), h * 0.84), (X - 18, h * 0.50), (X - 20, h * 0.42), (X - 30, h * 0.44), (X - 34, h * 0.25)]); p.fill(col)
            p.poly([(X + 4, h * 0.20), (X + 14, h * 0.20), (X + 34, h * 0.25), (X + 30, h * 0.44), (X + 20, h * 0.42), (X + 18, h * 0.50), (X + (46 if i % 2 == 0 else 24), h * 0.84), (X + 8, h * 0.84)]); p.fill(dk, 0.55)
            p.box(X - 18, h * 0.475, 36, 7, lt)
            p.poly([(X - 9, h * 0.20), (X, h * 0.28), (X + 9, h * 0.20)]); p.fill("#fbf3dc")
            p.disc(X, h * 0.11, 15, "#ecd9b8")
            leaf(p, X - 27, h * 0.085, 54, 9, 0, dk); p.disc(X, h * 0.07, 14, col)
        p.box(0, h * 0.96, w, h * 0.04, "#e9dcc0")
    p.grad(0, 0, 0, h, [(0, (1, 0.95, 0.75, 0.35)), (0.35, (1, 1, 1, 0.0)), (1, (0.2, 0.1, 0.2, 0.25))]); p.c.rectangle(0, 0, w, h); p.c.fill()
    for x, k in ((0.12, 0.10), (0.27, 0.035), (0.70, 0.07)):
        p.poly([(w * x, h), (w * (x + 0.22), 0), (w * (x + 0.22 + k), 0), (w * (x + k), h)]); p.fill("#ffffff", 0.13)


def facade(p):
    """百货大楼的楼面：两根竖线条夹一条窗，窗下的石膏花。左右、上下都接得上，浅色乘墙的颜色"""
    w, h = p.w, p.h
    p.box(0, 0, w, h, P1)
    for i in range(2):
        x = i * w / 2
        for a, b, col in ((0.00, 0.015, P3), (0.015, 0.05, P0), (0.05, 0.075, P2), (0.075, 0.115, P0), (0.115, 0.14, P2), (0.14, 0.175, P0), (0.175, 0.20, P3)):
            p.box(x + a * w, 0, (b - a) * w + 1, h, col)
        wx, ww = x + 0.225 * w, 0.25 * w
        panel(p, wx, 0, ww, h * 0.60, "#cfc3b6", 9)
        p.grad(0, 0, ww, h * 0.6, [(0, "#3f5a68"), (0.5, "#6f95a3"), (1, "#2f4452")]); p.c.rectangle(wx + 13, 13, ww - 26, h * 0.60 - 26); p.c.fill()
        for k in (0.33, 0.67):
            p.box(wx + ww * k - 3, 13, 6, h * 0.60 - 26, "#e9e2d2")
        p.box(wx + 13, h * 0.20, ww - 26, 6, "#e9e2d2")
        p.poly([(wx + 16, h * 0.42), (wx + ww * 0.75, 16), (wx + ww * 0.90, 16), (wx + 16, h * 0.52)]); p.fill("#ffffff", 0.14)
        panel(p, wx, h * 0.64, ww, h * 0.33, P1, 8, False)
        c = p.c
        c.save(); c.translate(wx, h * 0.64)
        q = Pen(c, ww, h * 0.33)
        for s in (-1, 1):
            acanthus(q, ww / 2 + s * 20, q.h * 0.52, ww * 0.30, q.h * 0.15, 0.25 if s > 0 else math.pi - 0.25, 4)
            plaster(q, ww / 2 + s * ww * 0.24, q.h * 0.34, q.h * 0.12, 1.2, math.pi if s > 0 else 0, s)
        for k in range(8):
            leaf(q, ww / 2, q.h * 0.5 + 2, q.h * 0.30, q.h * 0.07, k * math.tau / 8, P3); leaf(q, ww / 2, q.h * 0.5, q.h * 0.30, q.h * 0.065, k * math.tau / 8, P1, P2, P0)
        q.disc(ww / 2, q.h * 0.5, q.h * 0.07, P0)
        c.restore()


def hatch(p, kind):
    """井盖。浅灰铁色"""
    w = p.w
    x = y = w / 2
    r = w * 0.48
    c = p.c
    p.disc(x, y, r, "#3f3c42"); p.disc(x, y, r * 0.95, "#8d8a8a"); p.disc(x, y, r * 0.88, "#3f3c42"); p.disc(x, y, r * 0.855, "#77757a")
    c.save(); c.new_path(); c.arc(x, y, r * 0.84, 0, math.tau); c.clip()
    if kind == "a":        # 一格格的防滑块
        s = r * 0.20
        for i in range(-5, 6):
            for j in range(-5, 6):
                X, Y = x + i * s, y + j * s
                p.box(X - s * 0.34 + 2, Y - s * 0.34 + 2, s * 0.68, s * 0.68, "#3f3c42"); p.box(X - s * 0.34, Y - s * 0.34, s * 0.68, s * 0.68, "#a09c9a"); p.box(X - s * 0.34, Y - s * 0.34, s * 0.68, 2, "#d5d0ca")
        p.disc(x, y, r * 0.30, "#3f3c42"); p.disc(x, y, r * 0.27, "#8d8a8a"); p.text("雨", x, y, r * 0.34, "#3f3c42")
    elif kind == "b":      # 放射条和一圈圆点
        for k in range(24):
            a = k * math.tau / 24
            c.save(); c.translate(x, y); c.rotate(a); p.box(r * 0.36, -r * 0.030 + 2, r * 0.30, r * 0.06, "#3f3c42"); p.box(r * 0.36, -r * 0.030, r * 0.30, r * 0.06, "#b0aba6"); c.restore()
            p.disc(x + math.cos(a) * r * 0.75 + 1.5, y + math.sin(a) * r * 0.75 + 1.5, r * 0.045, "#3f3c42"); p.disc(x + math.cos(a) * r * 0.75, y + math.sin(a) * r * 0.75, r * 0.045, "#b0aba6")
        p.disc(x, y, r * 0.31, "#3f3c42"); p.disc(x, y, r * 0.28, "#8d8a8a"); p.text("污", x, y, r * 0.34, "#3f3c42")
    else:                  # 海河：桥和浪
        for j in range(5):
            for i in range(-6, 7):
                X, Y = x + (i + 0.5 * (j % 2)) * r * 0.26, y + r * (0.18 + j * 0.16)
                for q, col in ((0.14, "#3f3c42"), (0.115, "#a8a4a0"), (0.07, "#5b585e")):
                    p.disc(X, Y + r * 0.05, r * q, col)
        for off, col in ((3, "#3f3c42"), (0, "#c2bdb6")):
            c.new_path(); c.arc(x, y + r * 0.42 + off, r * 0.74, math.pi * 1.15, math.pi * 1.85); p.line(col, r * 0.06)
            p.box(x - r * 0.84, y - r * 0.02 + off, r * 1.68, r * 0.06, col)
            for k in range(-4, 5):
                X = x + k * r * 0.15
                top = y + r * 0.42 - math.sqrt(max(0, (r * 0.74) ** 2 - (X - x) ** 2))
                p.box(X - 2, top + off, 4, max(0, y - top), col)
    c.restore()
    for s in (-1, 1):
        p.box(x + s * r * 0.60 - r * 0.07, y - r * 0.035, r * 0.14, r * 0.07, "#2f2c33")


def tile_end(p, kind):
    """瓦当：a 兽面 b 莲花 c 寿字。灰瓦色"""
    w = p.w
    x = y = w / 2
    r = w * 0.47
    dk, md, lt = "#4c4f58", "#8a8f96", "#c6cacb"
    p.disc(x, y, r, dk); p.disc(x - 1, y - 1, r * 0.95, lt); p.disc(x, y, r * 0.84, dk); p.disc(x + 1, y + 1, r * 0.80, md)
    if kind == "a":
        for s in (-1, 1):
            for k in range(3):
                leaf(p, x + s * r * 0.15, y - r * 0.30, r * (0.52 - k * 0.07), r * 0.10, -math.pi / 2 + s * (0.5 + k * 0.45), lt, None, "#e2e4e2")
            p.disc(x + s * r * 0.28, y - r * 0.08, r * 0.17, dk); p.disc(x + s * r * 0.28, y - r * 0.09, r * 0.13, lt); p.disc(x + s * r * 0.26, y - r * 0.08, r * 0.055, dk)
            spiral(p, x + s * r * 0.50, y + r * 0.26, r * 0.17, 1.2, 0, dk, r * 0.09, s); spiral(p, x + s * r * 0.50, y + r * 0.25, r * 0.17, 1.2, 0, lt, r * 0.05, s)
        p.disc(x, y + r * 0.13, r * 0.14, dk); p.disc(x, y + r * 0.11, r * 0.11, lt)
        p.c.new_path(); p.c.arc(x, y + r * 0.26, r * 0.36, 0.1, math.pi - 0.1); p.c.close_path(); p.fill(dk)
        for k in range(5):
            p.box(x - r * 0.26 + k * r * 0.115, y + r * 0.30, r * 0.07, r * 0.10, "#eceae2")
    elif kind == "b":
        for k in range(8):
            a = k * math.tau / 8
            leaf(p, x + 1, y + 2, r * 0.74, r * 0.20, a, dk); leaf(p, x, y, r * 0.72, r * 0.18, a, lt, md, "#e2e4e2")
        p.disc(x, y, r * 0.20, dk); p.disc(x, y, r * 0.16, lt)
    else:
        p.text("寿", x + 1.5, y + 2, r * 1.1, dk); p.text("寿", x, y, r * 1.1, "#e2e4e2")


def drip(p):
    """滴水：如意形的瓦头，底下一个尖"""
    w, h = p.w, p.h
    for k, col in ((1.0, "#4c4f58"), (0.90, "#c6cacb"), (0.78, "#6a6e76")):
        c = p.c
        c.save(); c.translate(w / 2, h * 0.06); c.scale(k, k)
        c.new_path(); c.move_to(-w * 0.49, 0); c.line_to(w * 0.49, 0); c.curve_to(w * 0.49, h * 0.42, w * 0.26, h * 0.42, w * 0.22, h * 0.56); c.curve_to(w * 0.18, h * 0.74, w * 0.06, h * 0.78, 0, h * 0.90)
        c.curve_to(-w * 0.06, h * 0.78, -w * 0.18, h * 0.74, -w * 0.22, h * 0.56); c.curve_to(-w * 0.26, h * 0.42, -w * 0.49, h * 0.42, -w * 0.49, 0); p.fill(col)
        c.restore()
    for k in range(5):
        leaf(p, w / 2, h * 0.52, h * 0.36, h * 0.075, -math.pi / 2 + (k - 2) * 0.62, "#c6cacb", None, "#e2e4e2")


def fu(p):
    """斗方福字，菱形"""
    w = p.w
    p.poly([(w / 2, w * 0.02), (w * 0.98, w / 2), (w / 2, w * 0.98), (w * 0.02, w / 2)]); p.fill(RED[0])
    p.poly([(w / 2, w * 0.03), (w * 0.965, w / 2 - 2), (w / 2, w * 0.96), (w * 0.03, w / 2 - 2)]); p.fill(RED[1])
    p.poly([(w / 2, w * 0.085), (w * 0.915, w / 2), (w / 2, w * 0.915), (w * 0.085, w / 2)]); p.line(GOLD, 4)
    for a in range(4):
        p.c.save(); p.c.translate(w / 2, w / 2); p.c.rotate(a * math.pi / 2); leaf(p, 0, -w * 0.36, w * 0.10, w * 0.025, 0.7, GOLD); leaf(p, 0, -w * 0.36, w * 0.10, w * 0.025, math.pi - 0.7, GOLD); p.c.restore()
    p.text("福", w / 2 + 2, w / 2 + 3, w * 0.42, RED[0]); p.text("福", w / 2, w / 2, w * 0.42, GOLD_L)


def plates(p):
    """门牌四块"""
    h = p.h
    W = p.w / 4
    for i, (bg, fg, a, b) in enumerate((("#2f4f86", "#fffaf0", "河畔里", "7号"), ("#8f2224", "#fbe7a4", "光荣", "之家"), ("#2E8B7A", "#fffaf0", "东大街", "36号"), ("#f4eee1", "#2b2a33", "三单元", "201"))):
        c = p.c
        c.save(); c.translate(i * W, 0)
        q = Pen(c, W, h)
        panel(q, 5, h * 0.16, W - 10, h * 0.68, bg, 4, False)
        c.rectangle(13, h * 0.16 + 8, W - 26, h * 0.68 - 16); q.line(fg, 2)
        q.text(a, W / 2, h * 0.37, W * 0.20, fg); q.text(b, W / 2, h * 0.62, W * 0.25, fg)
        for x in (11, W - 11):
            q.disc(x, h * 0.5, 2.6, "#cfc6b4")
        c.restore()


def flyers(p):
    """墙上贴的十张：各 128 宽，纸边翘、有折痕"""
    h = p.h
    W = p.w / 10
    its = [("修锁", "#f6ecd2", "#c43a34", 0), ("招租", "#f6d489", "#2b2a33", 1), ("寻猫", "#fffaf0", "#2b2a33", 2), ("家教", "#cfe4ee", "#2f4f86", 1), ("搬家", "#f1b6bd", "#8f2224", 0),
           ("晚会", "#c43a34", "#fbe7a4", 3), ("通知", "#eef0cf", "#2b2a33", 1), ("电影", "#2f4f86", "#f2b84b", 3), ("磨刀", "#fffaf0", "#14614f", 0), ("旧书", "#e6cfa2", "#5a2c1e", 1)]
    rnd = random.Random(6)
    for i, (t, bg, fg, kind) in enumerate(its):
        c = p.c
        c.save(); c.translate((i + 0.5) * W, h / 2); c.rotate(rnd.uniform(-0.05, 0.05)); c.translate(-W / 2, -h / 2)
        q = Pen(c, W, h)
        H = h * rnd.uniform(0.60, 0.84)
        y = (h - H) / 2
        q.poly([(12, y + 5), (W - 6, y + 7), (W - 5, y + H + 4), (13, y + H + 6)]); q.fill(INK, 0.35)
        q.poly([(8, y), (W - 9, y + 2), (W - 8, y + H - 12), (W - 20, y + H), (9, y + H)]); q.fill(bg)
        q.poly([(W - 8, y + H - 12), (W - 20, y + H), (W - 22, y + H - 14)]); q.fill(mix(bg, INK, 0.25))
        q.box(9, y + H * 0.48, W - 18, 2, mix(bg, INK, 0.14))
        q.text(t, W / 2, y + H * 0.22, W * 0.33, fg)
        if kind == 2:
            q.disc(W / 2, y + H * 0.60, W * 0.20, "#e7a93c")
            for s in (-1, 1):
                q.poly([(W / 2 + s * 24, y + H * 0.50), (W / 2 + s * 22, y + H * 0.60 - 34), (W / 2 + s * 6, y + H * 0.60 - 22)]); q.fill("#e7a93c"); q.disc(W / 2 + s * 9, y + H * 0.59, 3.5, INK)
            q.disc(W / 2, y + H * 0.64, 3, "#D9485F")
        elif kind == 3:
            for k in range(10):
                leaf(q, W / 2, y + H * 0.62, W * 0.34, W * 0.05, k * math.tau / 10, fg)
            q.disc(W / 2, y + H * 0.62, W * 0.13, bg)
        else:
            for k in range(5):
                q.box(20, y + H * (0.42 + 0.085 * k), (W - 40) * (1.0 if k % 3 else 0.72), 4, mix(fg, bg, 0.35))
            if kind == 0:
                q.box(20, y + H * 0.86, W - 40, 8, fg)
        for x in (W * 0.3, W * 0.72):
            q.box(x - 9, y - 4, 18, 9, "#fffaf0", 0.55)
        c.restore()


# ------------------------------------------------------------- 花草

def petal_path(c, l, w, tip=0.0):
    """一片花瓣，从 (0,0) 往 +x 长；tip > 0 尖，< 0 凹进去"""
    c.new_path(); c.move_to(0, 0)
    if tip > 0.3:
        c.curve_to(l * 0.25, -w * 1.15, l * 0.62, -w * 1.25, l, 0); c.curve_to(l * 0.62, w * 1.25, l * 0.25, w * 1.15, 0, 0); c.close_path()
        return
    c.curve_to(l * 0.22, -w * 0.85, l * 0.70, -w * 1.15, l * (0.97 - abs(tip) * 0.1), -w * 0.28 * (1 - max(tip, 0)))
    c.curve_to(l * (1.0 + tip * 0.10), -w * 0.10, l * (1.0 + tip * 0.10), w * 0.10, l * (0.97 - abs(tip) * 0.1), w * 0.28 * (1 - max(tip, 0)))
    c.curve_to(l * 0.70, w * 1.15, l * 0.22, w * 0.85, 0, 0); c.close_path()


def petal_at(p, x, y, l, w, a, inner, outer, tip=0.0, edge=None, vein=True):
    c = p.c
    c.save(); c.translate(x, y); c.rotate(a)
    petal_path(c, l, w, tip)
    p.grad(0, 0, l, 0, [(0, inner), (0.55, mix(inner, outer, 0.7)), (1, outer)]); c.fill_preserve()
    c.save(); c.clip()
    c.new_path(); c.move_to(0, 0); c.curve_to(l * 0.3, w * 0.1, l * 0.7, w * 0.25, l, w * 0.1); c.line_to(l, w * 1.4); c.line_to(0, w * 1.4); c.close_path(); p.fill(INK, 0.10)
    if vein:
        for k in (-0.4, 0.0, 0.4):
            c.new_path(); c.move_to(l * 0.1, 0); c.curve_to(l * 0.4, k * w, l * 0.7, k * w * 1.2, l * 0.9, k * w * 0.8); p.line(inner, max(l * 0.014, 0.8), 0.55)
    c.restore()
    petal_path(c, l, w, tip); p.line(edge or mix(inner, INK, 0.22), max(l * 0.022, 0.9), 0.75)
    c.restore()


def bloom(p, x, y, r, kind, turn=0.0):
    """一朵花，正面朝着看的人"""
    rings = {
        "rose": [(6, 1.0, 0.50, "#b32648", "#e7647c", 0.0), (5, 0.76, 0.44, "#a51f42", "#ef7c8f", 0.0), (5, 0.52, 0.36, "#981a3c", "#f2909e", 0.0), (3, 0.30, 0.24, "#8a1636", "#e7647c", 0.0)],
        "daisy": [(14, 1.0, 0.16, "#f0e6c8", "#fffdf5", 0.1)],
        "mum": [(18, 1.0, 0.13, "#d98a1e", "#f9cf58", 0.3), (15, 0.78, 0.12, "#cf7c18", "#fbd972", 0.3), (11, 0.54, 0.11, "#c46d12", "#fde08a", 0.3), (7, 0.30, 0.09, "#b85f10", "#f9cf58", 0.3)],
        "peony": [(7, 1.0, 0.48, "#d65a86", "#f9c6d3", -0.4), (7, 0.78, 0.42, "#cf4f7e", "#fbd3dc", -0.4), (6, 0.55, 0.34, "#c44474", "#f8bccb", -0.3), (5, 0.34, 0.24, "#b93a6a", "#f4a9bd", 0.0)],
        "poppy": [(4, 1.0, 0.70, "#8c1f22", "#ee5a3c", -0.3)],
        "plum": [(5, 1.0, 0.46, "#e07f9a", "#fbd9e0", -0.5)],
        "marigold": [(12, 1.0, 0.24, "#c9571a", "#f6953a", -0.5), (10, 0.74, 0.22, "#bd4d16", "#f9a748", -0.5), (7, 0.46, 0.19, "#ad4212", "#f6953a", -0.4)],
    }[kind]
    p.disc(x, y + r * 0.05, r * 0.72, mix(rings[0][3], INK, 0.35))
    for lay, (n, k, w, a, b, tip) in enumerate(rings):
        for i in range(n):
            petal_at(p, x, y, r * k * (0.97 + 0.03 * math.sin(i * 2.4)), r * k * w, turn + lay * 0.37 + i * math.tau / n, a, b, tip, None, r > 30)
    if kind == "daisy":
        p.disc(x, y, r * 0.27, "#b9791c"); p.disc(x, y - r * 0.02, r * 0.24, "#f2b93a"); p.disc(x - r * 0.06, y - r * 0.08, r * 0.10, "#fbdc7a")
    elif kind == "poppy":
        p.disc(x, y, r * 0.24, "#3a1f2a"); p.disc(x, y, r * 0.13, "#a9b95a")
        for i in range(12):
            a = i * math.tau / 12; p.disc(x + math.cos(a) * r * 0.30, y + math.sin(a) * r * 0.30, r * 0.035, "#2a1520")
    elif kind == "plum":
        for i in range(10):
            a = i * math.tau / 10; p.c.new_path(); p.c.move_to(x, y); p.c.line_to(x + math.cos(a) * r * 0.36, y + math.sin(a) * r * 0.36); p.line("#c04a6a", r * 0.03); p.disc(x + math.cos(a) * r * 0.38, y + math.sin(a) * r * 0.38, r * 0.05, "#f2c84e")


def hydrangea(p):
    w = p.w
    rnd = random.Random(2)
    p.disc(w / 2, w / 2, w * 0.40, "#54689c")
    spots = []
    for _ in range(900):
        x, y = rnd.uniform(0.08, 0.92), rnd.uniform(0.08, 0.92)
        if math.hypot(x - 0.5, y - 0.5) < 0.40 and all(math.hypot(x - a, y - b) > 0.115 for a, b in spots):
            spots.append((x, y))
    for x, y in spots:
        up = 1 - (x * 0.35 + y * 0.9)
        a = mix("#6a7fc0", "#a9c3ec", max(0, min(1, up + 0.55)))
        for i in range(4):
            petal_at(p, x * w, y * w, w * 0.085, w * 0.042, rnd.uniform(0, 0.4) + i * math.pi / 2 + x * 9, mix(a, "#54689c", 0.35), mix(a, "#ffffff", 0.35), -0.2, None, False)
        p.disc(x * w, y * w, w * 0.012, "#f7f2d0")


def lotus_leaf(p):
    """荷叶，从上往下看：二十一道筋，边上起伏"""
    w = p.w
    x = y = w / 2
    c = p.c
    def rim(k):
        return [(x + math.cos(a) * w * 0.49 * k * (1 + 0.022 * math.sin(a * 9 + 1) + 0.018 * math.sin(a * 5)), y + math.sin(a) * w * 0.49 * k * (1 + 0.022 * math.sin(a * 9 + 1) + 0.018 * math.sin(a * 5))) for a in [math.tau * i / 180 for i in range(180)]]
    p.poly(rim(0.985)); p.fill("#cfe08c")
    p.poly(rim(0.965)); g = cairo.RadialGradient(x, y, 0, x, y, w * 0.48)
    for t, col in ((0, "#a8cf7c"), (0.16, "#6fb06c"), (0.55, "#3f8f63"), (0.86, "#3a8660"), (1, "#5fa66a")):
        g.add_color_stop_rgba(t, *rgb(col))
    c.set_source(g); c.fill_preserve(); c.save(); c.clip()
    n = 21
    for i in range(n):
        a = math.tau * i / n
        b = a + math.tau / n
        c.new_path(); c.move_to(x, y); c.line_to(x + math.cos(a) * w * 0.5, y + math.sin(a) * w * 0.5); c.line_to(x + math.cos((a + b) / 2) * w * 0.52, y + math.sin((a + b) / 2) * w * 0.52); c.close_path(); p.fill("#1f6a52", 0.22)
    for i in range(n):
        a = math.tau * i / n
        ex, ey = math.cos(a), math.sin(a)
        c.new_path(); c.move_to(x, y); c.line_to(x + ex * w * 0.33, y + ey * w * 0.33); p.line("#d3e6a0", 3.0, 0.9)
        for s in (-1, 1):
            e = a + s * 0.10
            c.new_path(); c.move_to(x + ex * w * 0.32, y + ey * w * 0.32); c.line_to(x + math.cos(e) * w * 0.485, y + math.sin(e) * w * 0.485); p.line("#c3dc92", 2.0, 0.85)
    c.restore()
    p.disc(x, y, w * 0.035, "#dcedae"); p.disc(x, y, w * 0.016, "#8fb35a")
    rnd = random.Random(4)
    for _ in range(9):       # 露珠
        a, r = rnd.uniform(0, math.tau), rnd.uniform(0.08, 0.40) * w
        q = rnd.uniform(3, 8)
        X, Y = x + math.cos(a) * r, y + math.sin(a) * r
        p.disc(X + 1, Y + 2, q, "#1f5a4a", 0.45); p.disc(X, Y, q * 0.92, "#bfe6d6", 0.85); p.disc(X - q * 0.3, Y - q * 0.3, q * 0.34, "#ffffff")


def lotus_flower(p):
    """一朵开着的荷花，侧面"""
    w = p.w
    x, y = w * 0.5, w * 0.84
    a0, b0 = "#fbe9ea", "#e8688a"
    for n, l, ww, sp in ((9, 0.55, 0.115, 1.42), (8, 0.62, 0.115, 1.06), (6, 0.66, 0.120, 0.66)):
        if sp < 1.0:
            p.disc(x, y - w * 0.30, w * 0.10, "#e9b93c"); p.c.save(); p.c.translate(x, y - w * 0.32); p.c.scale(1, 0.6); p.disc(0, 0, w * 0.085, "#9ab85a"); p.c.restore()
        for i in sorted(range(n), key=lambda i: -abs(i - (n - 1) / 2)):
            t = (i / (n - 1) - 0.5) * 2
            petal_at(p, x + t * w * 0.05, y, w * l * (1 - 0.22 * abs(t) * sp / 1.4), w * ww, -math.pi / 2 + t * sp, a0, b0, 0.9, "#c9496c")
    for i in (-1, 0, 1):
        petal_at(p, x + i * w * 0.10, y + w * 0.02, w * 0.44, w * 0.125, -math.pi / 2 + i * 0.62, "#fdf3ee", "#ef86a0", 0.9, "#c9496c")


def one_petal(p, a, b, tip, edge):
    petal_at(p, p.w / 2, p.h * 0.985, p.h * 0.93, p.w * 0.40, -math.pi / 2, a, b, tip, edge)


def wisteria(p):
    """一串紫藤：上头开足了，往下越来越小越紧"""
    w, h = p.w, p.h
    rnd = random.Random(12)
    p.c.new_path(); p.c.move_to(w / 2, 0); p.c.line_to(w / 2, h * 0.95); p.line("#7f9a5a", 4)
    items = []
    for i in range(128):
        t = (i / 127) ** 0.92
        half = w * 0.40 * (1 - t) ** 0.62 * min(1, 0.45 + t * 5)
        u = rnd.uniform(-1, 1)
        items.append((t, u * half, abs(u), rnd.random()))
    for t, dx, u, k in sorted(items, key=lambda q: (-q[2] , q[0])):
        x, y = w / 2 + dx, h * (0.05 + 0.90 * t)
        r = w * (0.115 - 0.062 * t)
        col = mix(mix("#b9a2e0", "#7f5fb8", t), "#ffffff", 0.25 * k)
        d = mix(col, "#4a3578", 0.45)
        p.disc(x, y + r * 0.25, r * 0.95, d)
        for s in (-1, 1):
            petal_at(p, x, y + r * 0.2, r * 1.15, r * 0.52, -math.pi / 2 + s * 0.62, mix(col, "#ffffff", 0.35), col, -0.3, d, False)
        petal_at(p, x, y, r * 0.95, r * 0.34, math.pi / 2, "#f3e7a8" if t < 0.6 else col, mix(col, "#5a3f92", 0.4), 0.2, d, False)


def bark(p):
    """法桐的皮：一块块剥落，米白、灰绿、褐，左右接得上"""
    w, h = int(p.w), int(p.h)
    rnd = random.Random(7)
    p.box(0, 0, w, h, "#cfc7a6")
    for lay, (n, cols, r0) in enumerate(((34, ("#b7b28f", "#c2bb98"), 0.17), (30, ("#93977a", "#a39f7e"), 0.12), (20, ("#7b6f58", "#8a7c62"), 0.085), (16, ("#e6e0c6", "#f0ead2"), 0.07))):
        for _ in range(n):
            x, y, r = rnd.uniform(0, w), rnd.uniform(0, h), w * r0 * rnd.uniform(0.6, 1.25)
            col = rnd.choice(cols)
            pts = [(math.cos(a) * r * rnd.uniform(0.72, 1.1) * 0.78, math.sin(a) * r * rnd.uniform(0.8, 1.2) * 1.35) for a in [math.tau * i / 9 for i in range(9)]]
            for ox in (-w, 0, w):
                for oy in (-h, 0, h):
                    for off, cc, al in ((2.2, "#5d5444", 0.55), (0, col, 1.0)):
                        c = p.c
                        q = [(x + ox + a + off, y + oy + b + off) for a, b in pts]
                        c.new_path()
                        m = [((q[i][0] + q[i - 1][0]) / 2, (q[i][1] + q[i - 1][1]) / 2) for i in range(9)]
                        c.move_to(*m[0])
                        for i in range(9):
                            a, b = q[i], m[(i + 1) % 9]
                            c.curve_to(a[0], a[1], a[0], a[1], b[0], b[1])
                        c.close_path(); p.fill(cc, al)
    for _ in range(40):
        x, y = rnd.uniform(0, w), rnd.uniform(0, h)
        p.box(x, y, rnd.uniform(6, 20), 1.6, "#6a604c", 0.45)


def grass(p, x, y, l, a, col):
    c = p.c
    c.save(); c.translate(x, y); c.rotate(a)
    c.new_path(); c.move_to(0, -l * 0.035); c.curve_to(l * 0.4, -l * 0.05, l * 0.8, -l * 0.02, l, l * 0.05); c.curve_to(l * 0.75, l * 0.05, l * 0.4, l * 0.05, 0, l * 0.035); c.close_path(); p.fill(col)
    c.restore()


def bed(p, kind):
    """花坛里的一丛，左右接得上；上头透空。立着插两三排就是满满一坛"""
    w, h = p.w, p.h
    rnd = random.Random({"mix": 21, "tulip": 22, "lavender": 23, "rose": 24}[kind])
    G = ["#2f6f4f", "#3f8a5c", "#58a368", "#7dbb6e"]
    def wrap(x, r, f):
        for o in (-w, 0, w):
            if x + o > -r and x + o < w + r:
                f(x + o)
    for k in range(4):
        for i in range(46):
            x, l = rnd.uniform(0, w), h * rnd.uniform(0.34, 0.60) * (1.12 - 0.12 * k)
            a = -math.pi / 2 + rnd.uniform(-0.55, 0.55)
            wrap(x, l, lambda X: (grass if i % 2 or kind in ("tulip", "lavender") else lambda P, x_, y_, l_, a_, c_: leaf(P, x_, y_, l_ * 0.9, l_ * 0.16, a_, c_, mix(c_, "#1f4a3a", 0.5), mix(c_, "#ffffff", 0.18)))(p, X, h * 1.0, l, a, G[k]))
    p.box(0, h * 0.86, w, h * 0.14, "#2a5f47")
    n = {"mix": 30, "tulip": 21, "lavender": 46, "rose": 24}[kind]
    its = sorted([(h * (rnd.uniform(0.16, 0.62)), (i + rnd.uniform(0.1, 0.9)) / n * w if kind != "mix" else rnd.uniform(0, w), i) for i in range(n)], key=lambda q: q[0])
    for y, x, i in its:
        r = h * rnd.uniform(0.072, 0.105)
        if kind == "mix":
            k = ["peony", "daisy", "poppy", "mum", "plum", "marigold"][i % 6]
            wrap(x, r, lambda X: (p.box(X - 1.5, y, 3, h - y, G[1]), bloom(p, X, y, r, k, i)))
        elif kind == "rose":
            wrap(x, r, lambda X: bloom(p, X, y, r * 1.15, "rose" if i % 3 else "peony", i))
        elif kind == "tulip":
            a, b = [("#c22f44", "#f27a72"), ("#e0961e", "#fbd766"), ("#d8588a", "#fbc3d2"), ("#efe6d6", "#ffffff")][i % 4]
            def tul(X, y=y * 0.8):
                p.box(X - 2, y, 4, h - y, "#58a368")
                for s in (-1, 1):
                    petal_at(p, X + s * r * 0.35, y + r * 1.0, r * 2.1, r * 0.62, -math.pi / 2 + s * 0.20, a, b, 0.8, mix(a, INK, 0.3))
                petal_at(p, X, y + r * 1.05, r * 2.05, r * 0.66, -math.pi / 2, a, mix(b, "#ffffff", 0.15), 0.6, mix(a, INK, 0.3))
            wrap(x, r, tul)
        else:
            def lav(X, y=y * 0.75):
                L = h * 0.34
                p.box(X - 1.2, y, 2.4, h - y, "#6a9a68")
                for q in range(9):
                    for s in (-1, 1):
                        leaf(p, X, y + q * L / 9 + 4, h * 0.052, h * 0.020, -math.pi / 2 + s * 0.95, ["#7a62b4", "#9a84cf", "#b9a6e2"][(q + i) % 3], None, "#d5c8f0")
                p.disc(X, y, h * 0.014, "#b9a6e2")
            wrap(x, r, lav)


def sun_flower(p):
    """一棵向日葵"""
    w, h = p.w, p.h
    c = p.c
    c.new_path(); c.move_to(w * 0.5, h); c.curve_to(w * 0.44, h * 0.75, w * 0.56, h * 0.5, w * 0.5, h * 0.24); p.line("#3f7a4a", 11, keep=True); p.line("#6aa85a", 5)
    for y, s in ((0.80, 1), (0.68, -1), (0.55, 1), (0.47, -1)):
        leaf(p, w * 0.5, h * y, w * 0.44, w * 0.15, -0.25 if s > 0 else math.pi + 0.25, "#3f8a55", "#245a40", "#6fb566")
    x, y, r = w * 0.5, h * 0.22, w * 0.43
    for lay, k in ((0, 1.0), (1, 0.86)):
        for i in range(17):
            petal_at(p, x, y, r * k, r * 0.15, (i + lay * 0.5) * math.tau / 17, "#e0861a", "#fbd24a" if lay else "#f4b830", 0.8)
    p.disc(x, y, r * 0.47, "#4a2c20"); p.disc(x, y, r * 0.43, "#7a4a28")
    for i in range(130):
        a, q = i * 2.39996, r * 0.41 * math.sqrt(i / 130)
        p.disc(x + math.cos(a) * q, y + math.sin(a) * q, r * 0.020, "#c98a3e" if i > 60 else "#3a2018")


def reed(p):
    """芦苇，一丛"""
    w, h = p.w, p.h
    rnd = random.Random(31)
    for i in range(26):
        x = w * rnd.uniform(0.25, 0.75)
        grass(p, x, h, h * rnd.uniform(0.5, 0.92), -math.pi / 2 + (x / w - 0.5) * 0.9 + rnd.uniform(-0.1, 0.1), ["#5f8f56", "#7fa862", "#a3bd70", "#47784e"][i % 4])
    for i in range(7):
        x0, x1 = w * (0.38 + 0.04 * i), w * (0.10 + 0.135 * i)
        y1 = h * (0.12 + 0.05 * abs(i - 3))
        p.c.new_path(); p.c.move_to(x0, h); p.c.curve_to(x0, h * 0.6, (x0 + x1) / 2, h * 0.4, x1, y1); p.line("#9aa564", 3)
        s = 1 if i > 3 else -1
        for k in range(16):
            t = k / 15
            for q in (-1, 1):
                leaf(p, x1 + s * t * w * 0.05 - s * w * 0.03, y1 + t * h * 0.16 - h * 0.05, h * 0.052, h * 0.008, math.pi / 2 + q * 0.5 + s * 0.3, ["#c9a878", "#e3cda0", "#b08c60"][k % 3])


def backdrop(p):
    """戏台后幕：海水江崖、红日、仙鹤、祥云，边上一圈缠枝"""
    w, h = p.w, p.h
    c = p.c
    p.grad(0, 0, 0, h, [(0, "#8fc6c0"), (0.5, "#d8e3c2"), (1, "#f2d9a0")]); c.rectangle(0, 0, w, h); c.fill()
    x, y, r = w * 0.63, h * 0.36, h * 0.19
    for k in range(40):
        leaf(p, x, y, r * 1.75, r * 0.05, k * math.tau / 40, "#f4c56a")
    p.disc(x, y, r * 1.06, GOLD); p.disc(x, y, r, "#d9402f"); p.disc(x - r * 0.15, y - r * 0.18, r * 0.76, "#e8604a")
    def cloud(X, Y, s, col):
        for dx, dy, q in ((-1.5, 0.15, 0.55), (-0.75, -0.1, 0.8), (0, -0.25, 1.0), (0.85, -0.05, 0.75), (1.55, 0.18, 0.5)):
            for k, cc in ((1.0, "#3f6f8f"), (0.90, "#fdf6e4"), (0.62, col), (0.36, "#fdf6e4"), (0.16, col)):
                p.disc(X + dx * s, Y + dy * s, q * s * k, cc)
        for dx in (-1, 1):
            leaf(p, X + dx * s * 1.4, Y + s * 0.42, s * 1.6, s * 0.16, 0 if dx > 0 else math.pi, "#fdf6e4", col)
    for q in ((0.16, 0.22, 24, "#7fb3c8"), (0.40, 0.14, 17, "#8fc0a8"), (0.87, 0.20, 22, "#e0a08a"), (0.30, 0.46, 18, "#e0a08a"), (0.84, 0.52, 17, "#7fb3c8")):
        cloud(w * q[0], h * q[1], q[2], q[3])
    for X, Y, s, f in ((0.30, 0.30, 1.0, 1), (0.47, 0.47, 0.72, 1), (0.79, 0.34, 0.6, -1)):      # 鹤
        c.save(); c.translate(w * X, h * Y); c.scale(s * f, s)
        for a, l in ((-0.55, 78), (-0.35, 74), (-0.15, 66), (-2.45, 78), (-2.65, 74), (-2.85, 66)):
            leaf(p, 0, 0, l, 9, a, "#fffdf6", "#b9c3c4"); leaf(p, math.cos(a) * l * 0.68, math.sin(a) * l * 0.68, l * 0.36, 6, a, INK)
        c.new_path(); c.move_to(-30, 10); c.curve_to(-10, -6, 14, -6, 24, 2); c.curve_to(10, 16, -14, 16, -30, 10); p.fill("#fffdf6")
        c.new_path(); c.move_to(20, 2); c.curve_to(36, 2, 34, -16, 50, -14); p.line("#2b2a33", 5); p.disc(51, -14, 5, "#fffdf6"); p.disc(51, -18, 3.4, RED[1]); leaf(p, 54, -14, 15, 2, 0.05, "#c9a24a")
        for k in (-1, 1):
            c.new_path(); c.move_to(-26, 10); c.line_to(-62, 16 + k * 3); p.line("#2b2a33", 2.2)
        c.restore()
    for X, H, W in ((0.5, 0.52, 0.155), (0.20, 0.36, 0.12), (0.80, 0.38, 0.12)):      # 江崖：三座山
        for k, col in enumerate(("#1f3f5f", "#2f6f8f", "#4fa08f", "#c9dfa8", "#f2c95a")):
            t = 1 - k * 0.17
            c.new_path(); c.move_to(w * X - w * W * t, h); c.curve_to(w * X - w * W * t * 0.75, h * (1 - H * t * 0.55), w * X - w * W * t * 0.30, h * (1 - H * t * 0.62), w * X, h * (1 - H * t))
            c.curve_to(w * X + w * W * t * 0.30, h * (1 - H * t * 0.62), w * X + w * W * t * 0.75, h * (1 - H * t * 0.55), w * X + w * W * t, h); c.close_path(); p.fill(col, keep=True); p.line("#fdf6e4", 2.4)
    for j in range(5):       # 一层层的浪
        y = h * (0.74 + j * 0.062)
        n = 17
        for i in range(-1, n + 1):
            X = (i + 0.5 * (j % 2)) * w / (n - 1)
            for k, col in ((1.0, "#1f3f5f"), (0.90, "#fdf6e4"), (0.76, "#2f6f8f"), (0.58, "#fdf6e4"), (0.47, "#4fa08f"), (0.28, "#fdf6e4"), (0.18, "#2f6f8f")):
                p.disc(X, y + h * 0.05, w * 0.038 * k, col)
    for i in range(9):       # 浪尖翻起的花
        X = (i + 0.5) * w / 9
        for s in (-1, 1):
            spiral(p, X + s * 13, h * 0.745, 11, 1.3, math.pi / 2, "#1f3f5f", 7, s); spiral(p, X + s * 13, h * 0.745, 11, 1.3, math.pi / 2, "#fdf6e4", 4, s)
    b = h * 0.055           # 边
    for q in ((0, 0, w, b), (0, h - b, w, b), (0, 0, b, h), (w - b, 0, b, h)):
        p.box(*q, RED[0])
    c.rectangle(b, b, w - 2 * b, h - 2 * b); p.line(GOLD, 5); c.rectangle(4, 4, w - 8, h - 8); p.line(GOLD, 4)
    for i in range(34):
        X = (i + 0.5) * w / 34
        for Y in (b / 2, h - b / 2):
            leaf(p, X - 9, Y, 18, 5, 0, GOLD, None, GOLD_L); p.disc(X, Y, 3.4, RED[1])
    for i in range(15):
        for X in (b / 2, w - b / 2):
            leaf(p, X, b + (i + 0.5) * (h - 2 * b) / 15 - 9, 18, 5, math.pi / 2, GOLD, None, GOLD_L)


DRAW = {
    "lotus_leaf": lotus_leaf, "lotus_flower": lotus_flower, "petal": lambda p: one_petal(p, "#fdeeea", "#ea6f8e", 0.9, "#c9496c"), "sepal": lambda p: one_petal(p, "#f6f0d0", "#a9c878", 0.9, "#5f8f56"),
    "wisteria": wisteria, "bark": bark, "bloom_hydrangea": hydrangea, "bed_mix": lambda p: bed(p, "mix"), "bed_tulip": lambda p: bed(p, "tulip"), "bed_lavender": lambda p: bed(p, "lavender"),
    "bed_rose": lambda p: bed(p, "rose"), "backdrop": backdrop, "sun_flower": sun_flower, "reed": reed,
    **{"bloom_" + k: (lambda p, k=k: bloom(p, p.w / 2, p.w / 2, p.w * 0.475, k)) for k in ("rose", "daisy", "mum", "peony", "poppy", "plum", "marigold")},
    "grille_a": lambda p: grille(p, "a"), "grille_b": lambda p: grille(p, "b"), "grille_c": lambda p: grille(p, "c"), "grille_d": lambda p: grille(p, "d"),
    "floor_a": lambda p: floor(p, "a"), "floor_b": lambda p: floor(p, "b"), "floor_c": lambda p: floor(p, "c"), "fu": fu, "door_a": lambda p: door(p, "a"), "door_b": lambda p: door(p, "b"),
    "louver": louver, "window_a": lambda p: shopwin(p, "a"), "window_b": lambda p: shopwin(p, "b"), "facade": facade, "hatch_a": lambda p: hatch(p, "a"), "hatch_b": lambda p: hatch(p, "b"),
    "hatch_c": lambda p: hatch(p, "c"), "tile_end_a": lambda p: tile_end(p, "a"), "tile_end_b": lambda p: tile_end(p, "b"), "tile_end_c": lambda p: tile_end(p, "c"), "drip": drip, "plates": plates, "flyers": flyers,
    "beam": lambda p: beam(p, BLUE, GREEN), "beam_b": lambda p: beam(p, GREEN, BLUE), "cloudband": cloudband, "rafter": rafter, "hang": hang,
    "cornice": cornice, "garland": garland, "iron": iron, "label": label, "spine": spine, "seat": lambda p: hang(p, 10, True), "queti": queti, "capital": capital,
    "keystone": keystone, "rosette": rosette, "lattice_a": lambda p: lattice(p, "a"), "lattice_b": lambda p: lattice(p, "b"), "lattice_c": lambda p: lattice(p, "c"),
    "glass": glass, "picture": picture, "cartouche": cartouche, "fan": lambda p: glass(p, True), "pediment": pediment, "map": metro_map, "tile": tile, "crest": crest, "ads": ads,
}


def render(cut, draw, w, h, out, peek=None):
    """把 cut 里的每一格用 draw 画出来，存成一张带透明的图"""
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, w * SS, h * SS)
    c = cairo.Context(s)
    c.scale(SS, SS)
    for name, (x, y, cw, ch) in cut.items():
        c.save()
        c.rectangle(x, y, cw, ch); c.clip()
        c.translate(x, y)
        draw[name](Pen(c, cw, ch))
        c.restore()
    px = np.ndarray((h * SS, w * SS, 4), np.uint8, s.get_data()).astype(np.float32)
    al = px[..., 3:] / 255.0
    col = np.where(al > 0.004, px[..., 2::-1] / np.maximum(al, 0.004), 0.0)
    # 透空的地方颜色往外糊开：不然缩小以后花边镶一圈黑
    im = np.concatenate([col, al * 255.0], axis=2)
    im = im.reshape(h, SS, w, SS, 4)
    wt = im[..., 3:] / 255.0
    rgb_ = (im[..., :3] * wt).sum((1, 3)) / np.maximum(wt.sum((1, 3)), 1e-4)
    alpha = im[..., 3].mean((1, 3))
    known = (alpha > 8)[..., None].astype(np.float32)
    fill = rgb_ * known
    for _ in range(24):
        k2, f2 = known.copy(), fill.copy()
        for dy, dx in ((0, 1), (1, 0), (0, -1), (-1, 0)):
            k2 += np.roll(known, (dy, dx), (0, 1)); f2 += np.roll(fill, (dy, dx), (0, 1))
        new = np.where(known > 0, fill, f2 / np.maximum(k2, 1e-4))
        known, fill = np.where((known > 0) | (k2 > 0), 1.0, 0.0), new
    flat = np.concatenate([np.clip(fill, 0, 255), alpha[..., None]], axis=2).round().astype(np.uint8)
    img = Image.fromarray(flat, "RGBA")
    Path(out).parent.mkdir(parents=True, exist_ok=True)
    img.save(out, optimize=True)
    if peek:
        bg = Image.new("RGBA", img.size, "#8fa6b0"); bg.alpha_composite(img); bg.convert("RGB").save(peek)
    print(out, Path(out).stat().st_size // 1024, "KB")
    print("const CUT := {" + ", ".join('"%s": Rect2(%d, %d, %d, %d)' % (k, *v) for k, v in cut.items()) + "}")


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--out", default=str(ROOT / "client/art3d/trim/trim.png"))
    ap.add_argument("--peek")
    a = ap.parse_args()
    render(CUT, DRAW, N, NH, a.out, a.peek)


if __name__ == "__main__":
    main()
