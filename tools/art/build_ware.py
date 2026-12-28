"""手边的家什：做饭、养花要用的东西里，形状讲究的那几样拿 Poly Haven 的 CC0 模型减面来，其余在 ware3d.gd 里搭。

    pip install trimesh fast-simplification scipy pillow
    python3 tools/art/build_ware.py            # 灶台、花架子那批
    python3 tools/art/build_ware.py trade      # 干活的那批（play 是消遣的那批）
    godot --headless --path client -s ../tools/art/pack_ware.gd [-- trade | play]

减面、收颜色用的是 build_scans.py 那一套；单独装一份 ware.res，和场景那份 scans.res 各做各的，二进制文件不撞。
来源、许可一件一件记在 docs/ASSETS.md。
"""
import json
import os
import sys

import numpy as np

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import build_scans as scans  # noqa: E402

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "out")

# 写法和 build_scans.SCANS 一样：编号, 留多少面, 几种颜色, 绕竖轴转几度, 放大几倍, 只要哪些零件, 染成什么颜色
WARE = {
    "can": ("watering_can_metal_01", 300, 1, 0, 1.0, [], "#4f9a86"),
    "trowel": ("trowel_01", 340, 1, 0, 1.0, [], "#8b929c"),
    "board": ("wooden_cutting_board", 180, 1, 0, 1.0, [], "#c8955c"),
    "spoon": ("wooden_spoon", 240, 1, 0, 1.0, [], "#b98450"),
    "pot": ("pot_enamel_01", 520, 1, 0, 1.0, ["_base"], "#d9485f"),
    "lid": ("pot_enamel_01", 260, 1, 0, 1.0, ["_lid"], "#d9485f"),
    "onion": ("yellow_onion", 220, 2, 0, 1.0, [], ""),
    "clay": ("planter_pot_clay", 260, 1, 0, 1.0, [], "#b8623f"),
    "leafy": ("calathea_orbifolia_01", 480, 1, 0, 1.0, ["_01_b"], "#3f8a55"),
    "strap": ("anthurium_botany_01", 520, 1, 0, 1.0, ["_05_e"], "#2f7d4f"),
}
# 干活的家什（works3d.gd）：台虎钳、锤子、病历夹、水桶、机油壶
TRADE = {
    "vice": ("bench_vice_01", 760, 1, 0, 1.0, [], "#5f7d8a"),
    "hammer": ("cross_pein_hammer", 300, 2, 0, 1.0, [], ""),
    "clip": ("clipboard", 260, 3, 0, 1.0, [], ""),
    "bucket": ("wooden_bucket_01", 420, 2, 0, 1.0, [], ""),
    "oil": ("small_oil_can_01", 360, 1, 0, 1.0, [], "#4f9a86"),
}
# 消遣的家什（toys3d.gd）：暖壶、暗房的灯泡、药水瓶
PLAY = {
    "thermos": ("plastic_thermos", 420, 1, 0, 1.0, [], "#d9485f"),
    "bulb": ("lightbulb_01", 260, 1, 0, 1.0, [], "#e8453a"),
    "jug": ("bleach_bottle", 300, 1, 0, 1.0, [], "#8a5a3a"),
}
BATCH = {"ware": WARE, "trade": TRADE, "play": PLAY}

ROUND = ["can", "pot", "lid", "onion", "bucket", "oil", "thermos", "bulb", "jug"]      # 圆乎乎的：减完面棱多，法线揉圆些，不然一道一道黑


def main():
    name = next((n for n in sys.argv[1:] if n in BATCH), "ware")
    batch = BATCH[name]
    scans.SCANS.update(batch)
    out = {}
    for n in batch:
        scans.CREASE = np.cos(np.radians(78 if n in ROUND else 42))
        out[n] = scans.build(n)
    os.makedirs(OUT, exist_ok=True)
    json.dump(out, open(os.path.join(OUT, name + ".json"), "w"))


if __name__ == "__main__":
    main()
