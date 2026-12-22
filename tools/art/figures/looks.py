"""谁梳什么头、穿什么、什么颜色（半写实那一版）。发型在 groom.py，裁剪在 wardrobe.py。

shade 是头发着色器的五个颜色；pal 是衣服每一格的颜色；weave 是每一格的料子（figure3d.gd 的 WEAVES 里的名字）。
"""
from functools import partial

import groom as G
import wardrobe as W

INK = dict(base="#262329", root="#131118", tip="#37333A", glow="#4A4450", shine="#8C919E")      # 小满：黑里透一点青
BROWN = dict(base="#3A2220", root="#1C1013", tip="#5C3429", glow="#80452F", shine="#A09590")    # 阿蘅：深栗

LOOKS = {
    "mei_young": dict(hair=G.girl_young, wear=W.girl_young, shade=BROWN,
                      pal=dict(top="#A8324A", trim="#96283F", inner="#EFE8DA", accent="#A8324A", bottom="#4A444E", shoes="#2A2226", sole="#1C1719"),
                      weave=dict(top="wool", trim="wool", inner="knit", shoes="leather")),
    "qing_young": dict(hair=G.boy_young, wear=W.boy_young, shade=INK,
                       pal=dict(top="#2B3047", trim="#333955", accent="#6F8A7C", inner="#EDE6D8", bottom="#5E7391", shoes="#DDD8CC", sole="#EFEBE2"),
                       weave=dict(top="wool", trim="wool", accent="knit", bottom="denim")),
    "mei_middle": dict(hair=G.girl_bun, wear=W.girl_middle, shade=dict(base="#352120", root="#1A1013", tip="#4C2E28", glow="#6A3E30", shine="#A09590"),
                       pal=dict(top="#B89468", trim="#A8845A", accent="#A8324A", bottom="#35313C", shoes="#3A2226", sole="#1C1719"),
                       weave=dict(accent="knit", shoes="leather")),
    "qing_middle": dict(hair=partial(G.boy_parted, front=53, temple=39), wear=W.boy_middle, shade=dict(base="#2A272C", root="#151319", tip="#3E3A41", glow="#544E58", shine="#A2A6B0"),
                        pal=dict(top="#5C4030", trim="#543A2C", accent="#5E7C70", inner="#E6E0D2", bottom="#494650", metal="#A89C86", shoes="#2E2220", sole="#191415"),
                        weave=dict(top="leather", trim="leather", accent="knit", shoes="leather")),
    "mei_old": dict(hair=partial(G.girl_bun, low=-.12, size=.32), wear=W.girl_old, shade=dict(base="#A9A5A6", root="#716C70", tip="#C6C2C1", glow="#D6D0CC", shine="#F2F0EE"),
                    pal=dict(top="#9A3145", trim="#2E2730", inner="#EFE8DA", bottom="#38353F", shoes="#232026", sole="#E4DDCE"), weave=dict(shoes="wool")),
    "qing_old": dict(hair=partial(G.boy_parted, front=58, temple=45), wear=W.boy_old, shade=dict(base="#8E8B8E", root="#5A565C", tip="#B4B0B0", glow="#C4BFBC", shine="#ECEAE8"),
                     pal=dict(top="#46506A", trim="#434C65", accent="#4E8A7E", inner="#E9E2D2", bottom="#3B3A42", shoes="#232026", sole="#E4DDCE"),
                     weave=dict(top="wool", trim="wool", accent="knit", bottom="wool", shoes="wool")),
}

MEN = {"folk_man", "folk_worker", "folk_uncle", "folk_grandpa", "folk_boy"}
