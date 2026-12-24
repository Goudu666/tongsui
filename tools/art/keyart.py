"""主视觉：标题页底图、七章章首横条、长卷首尾的小画、商店宣传图。

底片是游戏里真的实时 3D 画面（tools/shots/keyart3d.gd 拍：标题就是标题页活 3D 的那个镜头停在起点；
章首、商店图是游戏里那张图的 3D，换一台低一点、近一点的透视镜头对着两个人），这里只做裁切和排字，不另画。
排字照孔版的规矩：只用纸、墨、青、梅，大字青梅两块版各错一点位，像套印。

    xvfb-run -a godot --path client --rendering-driver opengl3 --resolution 2400x1080 \\
          -s res://../tools/shots/keyart3d.gd -- --out=/tmp/keyart3d
    python3 tools/art/keyart.py /tmp/keyart3d [--store OUT_DIR]

安装包里的（client/art/keyart/）：title.jpg（2400×1080）、ch1~ch7.jpg（1200×360 横条）。
商店宣传图（--store，1920×1080 五张）不进安装包。
"""
from __future__ import annotations

import argparse
import json
import os
import sys

import numpy as np
from PIL import Image, ImageDraw, ImageFilter, ImageFont

sys.path.insert(0, os.path.dirname(__file__))
from riso import COLORS, PAPER, ROOT, font_path  # noqa: E402

OUT = os.path.join(ROOT, "client", "art", "keyart")
INK, QING, MEI = COLORS["ink"], COLORS["qing"], COLORS["mei"]
PURPLE = tuple(int(a * b / 255) for a, b in zip(QING, MEI))
# 章首横条：从 2400×1080 底片里裁一条 10:3（keyart3d.gd 的 meta.json 记着两个人脚底、头顶在哪），再缩成 CH_SIZE。
# CH_ZOOM 裁多宽（1 = 整幅宽；大一点就裁窄一点、人显得大）；脚放在横条从上往下 CH_FOOT 的地方
CH_ZOOM = {"ch1": 1.0, "ch2": 1.0, "ch3": 1.0, "ch4": 1.0, "ch5": 1.0, "ch6": 1.0, "ch7": 1.0}
CH_FOOT = 0.86
CH_SIZE = (1200, 360)


def font(size):
    return ImageFont.truetype(font_path(), size)


def paper(w, h, seed=3):
    """米白纸：一点颗粒、一点纤维。"""
    rng = np.random.default_rng(seed)
    base = np.ones((h, w, 3), np.float32) * np.array(PAPER, np.float32)
    n = rng.normal(0, 3.2, (h, w, 1)).astype(np.float32)
    ys = np.arange(h, dtype=np.float32)[:, None, None]
    fiber = np.sin(ys * 0.35 + np.sin(np.arange(w, dtype=np.float32)[None, :, None] * 0.02) * 6.0) * 1.2
    return Image.fromarray(np.clip(base + n - fiber, 0, 255).astype(np.uint8), "RGB")


def multiply(dst: Image.Image, layer: Image.Image, color, at=(0, 0)):
    """把一张灰度版（白 = 有墨）按某色正片叠底印到 dst 上。"""
    ink = Image.new("RGB", layer.size, color)
    white = Image.new("RGB", layer.size, (255, 255, 255))
    plate = Image.composite(ink, white, layer)
    region = dst.crop((at[0], at[1], at[0] + layer.size[0], at[1] + layer.size[1]))
    from PIL import ImageChops
    dst.paste(ImageChops.multiply(region, plate), at)


def riso_text(img, text, xy, size, color=INK, anchor="la", misreg=(0, 0), second=None, alpha=255):
    """印一行字。second：再用另一块版错开 misreg 叠印一次（青 + 梅 = 深紫的边）。"""
    f = font(size)
    l, t, r, b = f.getbbox(text, anchor=anchor)
    pad = 8
    w, h = r - l + pad * 2, b - t + pad * 2
    mask = Image.new("L", (w, h), 0)
    ImageDraw.Draw(mask).text((pad - l, pad - t), text, font=f, fill=alpha, anchor=anchor)
    x, y = int(xy[0] + l - pad), int(xy[1] + t - pad)
    multiply(img, mask, color, (x, y))
    if second is not None:
        multiply(img, mask, second, (x + misreg[0], y + misreg[1]))
    return (r - l, b - t)


def logo(img, cx, cy, r):
    """两个圆：青在左、梅在右，叠住的地方是深紫，「同」「岁」反白在圆里。"""
    s = 4
    W = int(r * 4.4)
    H = int(r * 2.4)
    big = (W * s, H * s)
    ox, oy = cx - W // 2, cy - H // 2
    lc, rc = (W // 2 - r * 0.62, H // 2), (W // 2 + r * 0.62, H // 2)
    for c, color, mis in ((lc, QING, (0, 0)), (rc, MEI, (3, 2))):
        m = Image.new("L", big, 0)
        d = ImageDraw.Draw(m)
        d.ellipse([(c[0] - r) * s, (c[1] - r) * s, (c[0] + r) * s, (c[1] + r) * s], fill=255)
        m = m.resize((W, H), Image.LANCZOS)
        multiply(img, m, color, (ox + mis[0], oy + mis[1]))
    # 墨线圈：手画的，略错开
    m = Image.new("L", big, 0)
    d = ImageDraw.Draw(m)
    for c, dx in ((lc, -4), (rc, 5)):
        d.ellipse([(c[0] - r + dx * 0.3) * s, (c[1] - r - 2) * s, (c[0] + r + dx * 0.3) * s, (c[1] + r - 2) * s], outline=255, width=3 * s)
    multiply(img, m.resize((W, H), Image.LANCZOS), INK, (ox, oy))
    f = font(int(r * 1.0))
    d2 = ImageDraw.Draw(img)
    for c, ch in ((lc, "同"), (rc, "岁")):
        d2.text((ox + c[0] - r * 0.12 * (1 if ch == "同" else -1), oy + c[1]), ch, font=f, fill=(250, 246, 236), anchor="mm")


def crop_marks(img, box, color=INK, L=26, gap=10, w=2):
    d = ImageDraw.Draw(img)
    x0, y0, x1, y1 = box
    for (x, y, sx, sy) in ((x0, y0, -1, -1), (x1, y0, 1, -1), (x0, y1, -1, 1), (x1, y1, 1, 1)):
        d.line([(x + sx * gap, y), (x + sx * (gap + L), y)], fill=color, width=w)
        d.line([(x, y + sy * gap), (x, y + sy * (gap + L))], fill=color, width=w)


def color_bar(img, x, y, sz=26):
    d = ImageDraw.Draw(img)
    for i, c in enumerate((INK, QING, MEI, PURPLE)):
        d.rectangle([x + i * (sz + 8), y, x + i * (sz + 8) + sz, y + sz], fill=c)


def inset(img, shot: Image.Image, box, shadow=True):
    """把一张画面贴到纸上：底下一道错开的青色块（和界面的 riso_box 一样），四角裁切线。"""
    x0, y0, x1, y1 = box
    if shadow:
        d = ImageDraw.Draw(img)
        d.rectangle([x0 + 10, y0 + 10, x1 + 10, y1 + 10], fill=QING)
    img.paste(shot.resize((x1 - x0, y1 - y0), Image.LANCZOS), (x0, y0))
    d = ImageDraw.Draw(img)
    d.rectangle([x0, y0, x1, y1], outline=INK, width=3)
    crop_marks(img, (x0, y0, x1, y1))


def fade_left(img: Image.Image, upto: float, color=PAPER, strength=0.94):
    """左边渐渐铺上纸色：标志和字放在纸上，画从右边透出来。"""
    w, h = img.size
    xs = np.linspace(0, 1, w, dtype=np.float32)
    a = np.clip((upto - xs) / (upto * 0.55), 0, 1) ** 1.4 * strength
    a = np.repeat(a[None, :], h, 0)
    base = np.asarray(img, np.float32)
    pc = np.asarray(paper(w, h), np.float32)
    out = base * (1 - a[..., None]) + pc * a[..., None]
    return Image.fromarray(out.astype(np.uint8), "RGB")


# ----------------------------------------------------------------------
# 安装包里的
# ----------------------------------------------------------------------

def load_meta(src):
    p = os.path.join(src, "meta.json")
    return json.load(open(p)) if os.path.exists(p) else {}


def band(im: Image.Image, m: dict, aspect: float, zoom=1.0, foot=CH_FOOT, cx=None):
    """以两个人为准裁一条 aspect（宽/高）的横条：脚在 foot 高处，头顶不出框，左右以两个人中间为中心。"""
    w = min(im.width, int(im.width / zoom))
    h = int(w / aspect)
    fx, fy = (m.get("feet") or [im.width // 2, int(im.height * 0.8)])[:2]
    if cx is not None:
        fx = cx
    head = m.get("head", fy - h * 0.6)
    top = int(fy - h * foot)
    top = min(top, int(head - h * 0.08))  # 头顶上留一点
    top = max(0, min(im.height - h, top))
    x0 = max(0, min(im.width - w, int(fx - w / 2)))
    return im.crop((x0, top, x0 + w, top + h))


def build_game(src):
    os.makedirs(OUT, exist_ok=True)
    meta = load_meta(src)
    # 只拍了几张（keyart3d.gd --only=…）就只换那几张，没拍的留着原来的
    have = [n for n in ["title"] + [f"ch{k}" for k in range(1, 8)] if os.path.exists(os.path.join(src, n + ".png"))]
    for n in have:
        im = Image.open(os.path.join(src, n + ".png")).convert("RGB")
        if n == "title":
            im.save(os.path.join(OUT, "title.jpg"), quality=88, optimize=True)
            continue
        strip = band(im, meta.get(n, {}), CH_SIZE[0] / CH_SIZE[1], CH_ZOOM.get(n, 1.0))
        strip.resize(CH_SIZE, Image.LANCZOS).save(os.path.join(OUT, n + ".jpg"), quality=88, optimize=True)
    print("✓", OUT)


# ----------------------------------------------------------------------
# 商店宣传图：1920×1080 五张
# ----------------------------------------------------------------------
TAG = "同一栋楼，同一年出生，同一生。"


def center_crop(im: Image.Image, W, H, cx=None):
    """按高度缩到 H，横向以 cx（底片像素）为中心裁 W 宽。"""
    k = H / im.height
    im = im.resize((round(im.width * k), H), Image.LANCZOS)
    cx = im.width / 2 if cx is None else cx * k
    x0 = max(0, min(im.width - W, int(cx - W / 2)))
    return im.crop((x0, 0, x0 + W, H))


def shade(img: Image.Image, h, color=(24, 26, 44), strength=0.78, bottom=False):
    """顶上（bottom=True 底下）压一层渐变的暗色，越往里越淡，白字放在上面看得清。"""
    W, H = img.size
    ys = np.linspace(0, 1, h, dtype=np.float32)
    a = strength * (1 - ys) ** 1.6
    if bottom:
        a = a[::-1]
    y0 = H - h if bottom else 0
    band = np.asarray(img.crop((0, y0, W, y0 + h)), np.float32)
    out = band * (1 - a[:, None, None]) + np.array(color, np.float32) * a[:, None, None]
    img.paste(Image.fromarray(out.astype(np.uint8), "RGB"), (0, y0))


def store(src, out):
    os.makedirs(out, exist_ok=True)
    meta = load_meta(src)
    W, H = 1920, 1080

    # 1 主视觉：楼顶的天亮 + 标志（人在画面右边，左边铺纸放标志）
    t = Image.open(os.path.join(src, "title_up.png")).convert("RGB")
    t = center_crop(t, W, H, cx=t.width - W / 2)
    img = fade_left(t, 0.5)
    logo(img, 330, 300, 150)
    # 字压在鸽子和他的手上面一截（画里墙头在 650 上下）
    riso_text(img, TAG, (120, 520), 42, INK)
    riso_text(img, "两个人的人生模拟 · 联机 / 单机", (120, 590), 30, (90, 88, 98))
    color_bar(img, 120, 960)
    img.save(os.path.join(out, "store_1_keyart.jpg"), quality=90)

    # 2 一辈子：四个年纪四张章首
    img = paper(W, H, 5)
    riso_text(img, "从三岁到七十岁", (120, 90), 76, QING, misreg=(4, 3), second=MEI)
    riso_text(img, "七章，一章一幕。楼下那条街跟着你们一起老。", (124, 206), 34, INK)
    cards = [("ch1", "4 岁", "对门"), ("ch3", "15 岁", "过桥"), ("ch5", "36 岁", "安家"), ("ch7", "70 岁", "河边")]
    cw, gap = 810, 60
    chh = int(cw * 0.3)
    for i, (n, age, title) in enumerate(cards):
        x = 120 + (i % 2) * (cw + gap)
        y = 300 + (i // 2) * (chh + 118)
        im = Image.open(os.path.join(src, n + ".png")).convert("RGB")
        strip = band(im, meta.get(n, {}), 10 / 3, CH_ZOOM.get(n, 1.0))
        inset(img, strip, (x, y, x + cw, y + chh), shadow=i % 2 == 0)
        riso_text(img, age, (x, y + chh + 30), 40, INK)
        riso_text(img, title, (x + 150, y + chh + 38), 30, (110, 108, 118))
    img.save(os.path.join(out, "store_2_lifetime.jpg"), quality=90)

    # 3 下雨的晚上
    r = Image.open(os.path.join(src, "store_rain.png")).convert("RGB")
    fx = (meta.get("store_rain", {}).get("feet") or [None])[0]
    img = center_crop(r, W, H, None if fx is None else fx - 300)  # 两个人往右让一点，左下放字
    shade(img, 460, bottom=True, strength=0.85)
    d = ImageDraw.Draw(img)
    d.text((120, 744), "下雨的晚上，", font=font(64), fill=(244, 238, 225))
    d.text((120, 826), "对门的灯还亮着", font=font(64), fill=(244, 238, 225))
    d.text((124, 930), "一天五段，按一下做一回；", font=font(32), fill=(220, 214, 200))
    d.text((124, 976), "天会黑，季节会换，灯一盏盏亮起来。", font=font(32), fill=(220, 214, 200))
    img.save(os.path.join(out, "store_3_night.jpg"), quality=90)

    # 4 游戏里的样子（侧视、界面都在）贴在纸上
    img = paper(W, H, 7)
    riso_text(img, "就在楼下这条街", (120, 90), 72, QING, misreg=(4, 3), second=MEI)
    riso_text(img, "下棋、早点铺、自行车铺、茶社……两个人一天天一起过，一起长大、变老。", (124, 200), 34, INK)
    sp = os.path.join(src, "store_play.png")
    if os.path.exists(sp):
        s = Image.open(sp).convert("RGB")
        s = s.resize((1920, round(1920 * s.height / s.width)), Image.LANCZOS)
        bw = 1380
        inset(img, s, (270, 290, 270 + bw, 290 + round(bw * s.height / s.width)))
    img.save(os.path.join(out, "store_4_play.jpg"), quality=90)

    # 5 老了，还是对门
    p = Image.open(os.path.join(src, "store_old.png")).convert("RGB")
    fx = (meta.get("store_old", {}).get("feet") or [None])[0]
    img = center_crop(p, W, H, None if fx is None else fx - 400)
    img = fade_left(img, 0.42, strength=0.9)
    riso_text(img, "老了，", (120, 300), 92, INK)
    riso_text(img, "还是对门。", (120, 420), 92, QING, misreg=(4, 3), second=MEI)
    riso_text(img, "一辈子的远近，都记在两个人身上。", (124, 580), 34, INK)
    logo(img, 1760, 120, 54)
    img.save(os.path.join(out, "store_5_old.jpg"), quality=90)
    print("✓", out)


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("src", help="keyart3d.gd 拍的底片目录（有 meta.json）")
    ap.add_argument("--store", help="商店宣传图输出目录（不给就不出）")
    ap.add_argument("--no-game", action="store_true", help="只出商店图，不动安装包里的")
    a = ap.parse_args()
    if not a.no_game:
        build_game(a.src)
    if a.store:
        store(a.src, a.store)


if __name__ == "__main__":
    main()
