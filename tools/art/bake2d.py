#!/usr/bin/env python3
"""把实时 3D 的图烘成 2D 底图：3D 跑不动的手机退回 2D 时看的就是这几张。

    python3 tools/art/bake2d.py yard villa        # 只烘这几张
    python3 tools/art/bake2d.py --keep yard       # 不重渲染，拿 /tmp/tongsui_bake 里现成的再减一遍色

渲染在 tools/shots/bake2d.gd（要 godot 和 xvfb-run），这里切片、减色、写天空遮罩和灯的位置：
  client/art/scenes/<图>_<k>.png   1024 世界像素一片，贴图 1.25 倍（1280x1500），256 色
  client/art/scenes/<图>_mask.png  一格 4 世界像素，白 = 有东西，黑 = 天（夜版靠它知道哪儿是天）
  client/art/scenes/anchors.json   这张图的灯（只动自己这一条）
老的十四张图走 tools/art/diorama，不归这里。改了 client/scripts/world3d/<图>3d.gd 的样子以后要重跑。
"""
import json
import os
import subprocess
import sys

from PIL import Image

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
SCENES = os.path.join(ROOT, "client", "art", "scenes")
TMP = "/tmp/tongsui_bake"
SCALE = 1.25
SLICE, TOP, BOTTOM = 1024, -200, 1000
MASK_STEP = 4
COLORS = 255  # 留一格给透明


def render(ids):
    subprocess.run(["xvfb-run", "-a", "godot", "--path", os.path.join(ROOT, "client"), "--rendering-driver", "opengl3",
                    "--resolution", "1280x720", "-s", "../tools/shots/bake2d.gd", "--",
                    "--scenes=" + ",".join(ids), "--out=" + TMP], check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)


def paletted(im):
    """256 色、一格透明、不抖动：画风本来就是平涂，抖了反而大一倍还脏"""
    alpha = im.getchannel("A").point(lambda v: 255 if v >= 128 else 0)
    q = im.convert("RGB").quantize(COLORS, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    q.putpalette((q.getpalette() + [0] * 768)[:COLORS * 3] + [0, 0, 0])  # 补满 256 格：存的时候调色板不会重排，透明那一格不跑
    q.paste(COLORS, mask=alpha.point(lambda v: 255 - v))
    return q, alpha


def ground(im):
    """3D 的地基只砌到镜头看得见的地方；2D 镜头拉得开，底下空的一截照着上头的砖翻下来补满"""
    box = im.getchannel("A").getbbox()
    end = box[3] - 4 if box else im.height  # 末几行是半透明的边，盖掉
    top = int((760 + 70 - TOP) * SCALE)
    while end < im.height:
        band = im.crop((0, max(top, end - (im.height - end)), im.width, end)).transpose(Image.Transpose.FLIP_TOP_BOTTOM)
        im.paste(band, (0, end))
        end += band.height


def bake(sid):
    meta = json.load(open(os.path.join(TMP, sid + ".json"), encoding="utf-8"))
    width = int(meta["width"])
    n = -(-width // SLICE)
    h = int((BOTTOM - TOP) * SCALE)
    mask = Image.new("L", (-(-width // MASK_STEP), (BOTTOM - TOP) // MASK_STEP), 0)
    total = 0
    for i in range(n):
        im = Image.open(os.path.join(TMP, f"{sid}_{i}.png")).convert("RGBA").resize((int(SLICE * SCALE), h), Image.Resampling.LANCZOS)
        im = im.crop((0, 0, int(min(SLICE, width - i * SLICE) * SCALE), h))
        ground(im)
        q, alpha = paletted(im)
        path = os.path.join(SCENES, f"{sid}_{i}.png")
        q.save(path, transparency=COLORS)
        total += os.path.getsize(path)
        small = alpha.resize((round(im.width / SCALE / MASK_STEP), mask.height), Image.Resampling.BOX)
        mask.paste(small, (i * SLICE // MASK_STEP, 0))
    mask.save(os.path.join(SCENES, sid + "_mask.png"), optimize=True)
    print(f"{sid}: {n} 片 {total // 1024} KB")
    lights = {}
    for x, y, rng, day in meta["lamps"]:
        kind = "hall_lamp" if day > 0 else ("street_lamp" if rng >= 4.5 else "stall_light")
        if 0 <= x <= width:
            lights.setdefault(kind, []).append([x, y])
    return {"layer": {"horizon": 480, "far_base": 480, "far_color": "qing"}, **lights}


def main():
    args = sys.argv[1:]
    ids = [a for a in args if not a.startswith("--")]
    if not ids:
        sys.exit(__doc__)
    if "--keep" not in args:
        render(ids)
    path = os.path.join(SCENES, "anchors.json")
    anchors = json.load(open(path, encoding="utf-8"))
    for sid in ids:
        anchors["scenes"][sid] = bake(sid)
    with open(path, "w", encoding="utf-8") as f:
        json.dump(anchors, f, ensure_ascii=False, separators=(",", ":"))


if __name__ == "__main__":
    main()
