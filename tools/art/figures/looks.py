"""谁梳什么头、穿什么、什么颜色（半写实那一版）。发型在 groom.py，裁剪在 wardrobe.py。

shade 是头发着色器的五个颜色；pal 是衣服每一格的颜色；weave 是每一格的料子（figure3d.gd 的 WEAVES 里的名字）。
"""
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
}

MEN = {"folk_man", "folk_worker", "folk_uncle", "folk_grandpa", "folk_boy"}
