"""产房那三张底图加光：窗户里斜下来的月光、走廊漏进来的一点黄、四边压暗。
python3 tools/art/ward.py <raw 目录> <出图目录>      raw_*.jpg 由 tools/art/ward.gd 拍
"""
import sys
from pathlib import Path

import numpy as np
from PIL import Image, ImageDraw, ImageFilter

src, out = Path(sys.argv[1]), Path(sys.argv[2])
W, H = 1920, 1080
S = 4  # 光都在四分之一大小上糊，再放大


def beam(points, blur, strength):
    m = Image.new("L", (W // S, H // S), 0)
    ImageDraw.Draw(m).polygon([(x / S, y / S) for x, y in points], fill=255)
    return np.asarray(m.filter(ImageFilter.GaussianBlur(blur)).resize((W, H), Image.BILINEAR), np.float32)[..., None] / 255 * strength


def spot(cx, cy, rx, ry, strength):
    y, x = np.mgrid[0:H // S, 0:W // S].astype(np.float32) * S
    d = np.sqrt(((x - cx) / rx) ** 2 + ((y - cy) / ry) ** 2)
    m = Image.fromarray((np.clip(1 - d, 0, 1) ** 1.6 * 255).astype(np.uint8))
    return np.asarray(m.resize((W, H), Image.BILINEAR), np.float32)[..., None] / 255 * strength


moon = beam([(650, 40), (950, 40), (1010, 1080), (330, 1080)], 9, .50) + beam([(985, 40), (1270, 40), (1650, 1080), (1075, 1080)], 9, .46)
moon += spot(1085, 90, 420, 330, .55)
warm = spot(-60, 980, 760, 620, .42)
edge = 1 - .62 * np.clip(((np.mgrid[0:H, 0:W][1] / W - .5) * 2) ** 2 * .75 + ((np.mgrid[0:H, 0:W][0] / H - .56) * 1.7) ** 2 * .45, 0, 1)[..., None]
for f in ["rest", "qing", "mei"]:
    a = np.asarray(Image.open(src / f"raw_{f}.jpg").convert("RGB"), np.float32) / 255
    a = a * edge * np.array([.80, .86, 1.0], np.float32)
    a = 1 - (1 - a) * (1 - moon * np.array([.52, .66, .95], np.float32) * (.25 + a))   # 照在东西上才亮，空的地方只是一层薄雾
    a = 1 - (1 - a) * (1 - warm * np.array([1, .66, .3], np.float32) * (.15 + a))
    Image.fromarray((np.clip(a, 0, 1) * 255).astype(np.uint8)).save(out / f"ward_{f}.jpg", quality=88)
    print("✓", out / f"ward_{f}.jpg")
