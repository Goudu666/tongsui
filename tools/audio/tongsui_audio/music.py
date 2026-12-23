"""《同岁》的配乐：一个主题，五个人生阶段，八条分轨。

主题只有 16 小节，D 宫五声。节奏的骨头取自楼下跳皮筋的口诀「小皮球，架脚踢，
马兰开花二十一」：三下一停，三下一停，四个快的接三个慢的。

两位玩家各有一条旋律线，写成相声里的一逗一捧：
  第 1~4 小节   青抛两小节，梅接两小节
  第 5~8 小节   同上，换一种说法
  第 9~12 小节  反过来，梅抛，青接
  第 13~16 小节 一人一小节 → 一人半小节（青往上走，梅往下走）→ 落在同一个音上
一个人听，只有半边话；两个人走近了，话才不掉在地上。

分轨（同一阶段的八个文件采样数完全相同，引擎里同步播放，各自调音量）：
  bed     伴奏，一直在
  qing    青的旋律（拨的乐器）              ← A 曲
  mei     梅的旋律（吟的乐器）
  qing_b  青的 B 曲：同一套和弦、同一长度，主题的变奏  ← B 曲，和 A 轮换着放
  mei_b   梅的 B 曲
  he      「合」：五声旋律里没有的那两个音（4 和 7）藏在这条和声里，
          只有两人同框而且默契够了才听得见
  morn    早上 / 下雪：亮、稀、高音点
  eve     傍晚 / 晚上 / 下雨：暖、低、长音，一条柔的副旋律，晚上拿它当摇篮曲的底
"""
from __future__ import annotations

import numpy as np

from . import inst
from .dsp import (SR, Mix, colored, db, echo, fade, hall_reverb, hp, humanize, level, loop_wrap, lp, lufs, peak,
                  peak_db, reverb, sec, to_stereo, trim, warmth, warp)

KEY = 62  # D4
_DEG = {1: 0, 2: 2, 3: 4, 4: 5, 5: 7, 6: 9, 7: 11}
BARS = 16
BEATS = BARS * 4


def P(deg: int, octave: int = 0) -> int:
    return KEY + _DEG[deg] + 12 * octave


# ------------------------------------------------------------ 主题 ----
# (拍, 时值, 级, 八度)。一小节 4 拍。

Q_FULL = [
    (0, 1, 3, 0), (1, 1, 5, 0), (2, 1.5, 6, 0),                                  # 小皮球
    (4, 1, 5, 0), (5, 1, 3, 0), (6, 1.5, 2, 0),                                  # 架脚踢
    (16, 1, 5, 0), (17, 1, 6, 0), (18, 1.5, 1, 1),
    (20, 1, 6, 0), (21, 1, 5, 0), (22, 1.5, 3, 0),
    (40, 2, 6, 0), (42, 1, 5, 0), (43, 1, 3, 0),                                 # 接梅的话
    (44, 3, 5, 0),
    (48, 1, 3, 0), (49, 1, 5, 0), (50, 1.5, 6, 0),
    (56, .5, 3, 0), (56.5, .5, 5, 0), (57, .5, 6, 0), (57.5, .5, 1, 1),          # 往上
    (60, 3.5, 1, 0),                                                             # 合
]
M_FULL = [
    (8, .5, 3, 0), (8.5, .5, 5, 0), (9, .5, 6, 0), (9.5, .5, 1, 1), (10, 1, 6, 0), (11, 1, 5, 0),  # 马兰开花二十一
    (12, 2.5, 3, 0),
    (24, .5, 5, 0), (24.5, .5, 6, 0), (25, .5, 5, 0), (25.5, .5, 3, 0), (26, 1, 2, 0), (27, 1, 3, 0),
    (28, 1, 1, 0), (29, 1, 6, -1), (30, 2, 5, -1),
    (32, 2, 1, 1), (34, 1, 6, 0), (35, 1, 1, 1),                                 # 梅先开口
    (36, 3, 2, 1),
    (52, 1, 5, 0), (53, 1, 3, 0), (54, 1.5, 2, 0),
    (58, .5, 6, 0), (58.5, .5, 5, 0), (59, .5, 3, 0), (59.5, .5, 2, 0),          # 往下
    (60, 3.5, 1, 0),                                                             # 合
]
# 老年：只剩骨头。童年的声音密，老年的声音稀。
Q_SPARSE = [
    (0, 2, 3, 0), (2, 2, 6, 0),
    (4, 2, 5, 0), (6, 2, 2, 0),
    (16, 2, 5, 0), (18, 2, 1, 1),
    (20, 2, 6, 0), (22, 2, 3, 0),
    (40, 2, 6, 0), (42, 2, 3, 0),
    (44, 3.5, 5, 0),
    (48, 2, 3, 0), (50, 2, 6, 0),
    (56, 1, 3, 0), (57, 1, 6, 0),
    (60, 4, 1, 0),
]
M_SPARSE = [
    (8, 1, 3, 0), (9, 1.5, 6, 0), (11, 1, 5, 0),
    (12, 2.5, 3, 0),
    (24, 1, 5, 0), (25, 1, 3, 0), (26, 2, 2, 0),
    (28, 1, 1, 0), (29, 1, 6, -1), (30, 2, 5, -1),
    (32, 3, 1, 1), (35, 1, 6, 0),
    (36, 3.5, 2, 1),
    (52, 2, 5, 0), (54, 2, 2, 0),
    (58, 1, 5, 0), (59, 1, 2, 0),
    (60, 4, 1, 0),
]

# ------------------------------------------------------------ B 曲 ----
# 第二支曲子：同一套和弦，同一长度，谁先说谁后说也不变（青抛梅接，第 9 小节起梅抛青接，最后落在同一个音上），
# 说法换了。五个阶段各有性格：
#   童年  俏    附点、蹦跳，「小皮球」倒过来唱（6 5 3），一句一个小拐弯
#   少年  抒情  主题放慢一倍（扩充），长音多，一口气连着说
#   青年  切分  抢半拍进来、拖到下一小节，最后两个人一起抢在第四拍后半落下
#   中年  宽    音少、跨度大、每句落在长音上
#   老年  稀    只剩骨头，一小节一两个音（QB_SPARSE / MB_SPARSE）

QB_CHILD = [
    (0, .75, 6, 0), (.75, .25, 5, 0), (1, 1, 3, 0), (2.5, .5, 5, 0), (3, .5, 6, 0),   # 球皮小——倒过来
    (4, .75, 1, 1), (4.75, .25, 6, 0), (5, 1, 5, 0), (6, 1.5, 3, 0),
    (16, .5, 5, 0), (16.5, .5, 6, 0), (17, .5, 1, 1), (17.5, .5, 2, 1), (18, 1.5, 1, 1),
    (20, .75, 6, 0), (20.75, .25, 1, 1), (21, 1, 6, 0), (22, 1.5, 5, 0),
    (40, .5, 6, 0), (40.5, .5, 1, 1), (41, 1, 2, 1), (42, .5, 1, 1), (42.5, .5, 6, 0), (43, 1, 5, 0),
    (44, .75, 6, 0), (44.75, .25, 1, 1), (45, 2.5, 5, 0),
    (48, .5, 3, 0), (48.5, .5, 5, 0), (49, .5, 6, 0), (49.5, .5, 5, 0), (50, 1.5, 3, 0),
    (56, .5, 2, 0), (56.5, .5, 3, 0), (57, .5, 5, 0), (57.5, .5, 6, 0),
    (60, 3, 1, 0),
]
MB_CHILD = [
    (8, .5, 6, 0), (8.5, .5, 5, 0), (9, .5, 3, 0), (9.5, .5, 2, 0), (10, 1, 3, 0), (11, 1, 5, 0),
    (12, .75, 6, 0), (12.75, .25, 5, 0), (13, 1, 3, 0), (14, 2, 5, 0),
    (24, .5, 3, 0), (24.5, .5, 2, 0), (25, .5, 3, 0), (25.5, .5, 5, 0), (26, 1, 6, 0), (27, 1, 5, 0),
    (28, .5, 5, 0), (28.5, .5, 6, 0), (29, .5, 1, 1), (29.5, .5, 6, 0), (30, 2, 5, 0),
    (32, .75, 1, 1), (32.75, .25, 2, 1), (33, 1, 1, 1), (34, .5, 6, 0), (34.5, .5, 5, 0), (35, 1, 6, 0),
    (36, .5, 1, 1), (36.5, .5, 6, 0), (37, 2.5, 5, 0),
    (52, .5, 6, 0), (52.5, .5, 5, 0), (53, 1, 3, 0), (54, 1.5, 5, 0),
    (58, .5, 5, 0), (58.5, .5, 3, 0), (59, .5, 2, 0), (59.5, .5, 3, 0),
    (60, 3, 1, 0),
]
QB_TEEN = [
    (0, 1.5, 3, 0), (1.5, .5, 5, 0), (2, 2, 6, 0),
    (4, 1.5, 5, 0), (5.5, .5, 3, 0), (6, 2, 2, 0),
    (16, 1.5, 5, 0), (17.5, .5, 6, 0), (18, 2, 1, 1),
    (20, 1.5, 2, 1), (21.5, .5, 1, 1), (22, 2, 6, 0),
    (40, 2, 1, 1), (42, 1, 6, 0), (43, 1, 5, 0),
    (44, 2, 6, 0), (46, 2, 5, 0),
    (48, 1.5, 3, 0), (49.5, .5, 5, 0), (50, 2, 6, 0),
    (56, 1, 3, 0), (57, 1, 5, 0),
    (60, 4, 1, 0),
]
MB_TEEN = [
    (8, 2, 6, 0), (10, 1, 5, 0), (11, 1, 3, 0),
    (12, 2, 3, 0), (14, 2, 2, 0),
    (24, 1.5, 5, 0), (25.5, .5, 6, 0), (26, 2, 1, 1),
    (28, 1, 6, 0), (29, 1, 5, 0), (30, 2, 2, 0),
    (32, 3, 6, 0), (35, 1, 1, 1),
    (36, 1.5, 2, 1), (37.5, .5, 1, 1), (38, 2, 6, 0),
    (52, 1.5, 5, 0), (53.5, .5, 3, 0), (54, 2, 2, 0),
    (58, 1, 5, 0), (59, 1, 2, 0),
    (60, 4, 1, 0),
]
QB_YOUNG = [
    (0, .5, 3, 0), (.5, .5, 5, 0), (1.5, 1.5, 6, 0), (3.5, 1, 5, 0),            # 抢半拍
    (4.5, .5, 3, 0), (5.5, 2, 2, 0),
    (16, .5, 5, 0), (16.5, .5, 6, 0), (17.5, 1.5, 1, 1), (19.5, 1, 6, 0),
    (20.5, .5, 5, 0), (21.5, 2, 3, 0),
    (40, .5, 2, 1), (40.5, 1, 1, 1), (41.5, 1.5, 6, 0), (43.5, 3, 5, 0),
    (48, .5, 3, 0), (48.5, .5, 5, 0), (49.5, 1.5, 6, 0),
    (56.5, .5, 3, 0), (57, .5, 5, 0), (57.5, .5, 6, 0),
    (59.5, 4, 1, 0),                                                             # 两个人一起抢着落下
]
MB_YOUNG = [
    (8, .5, 6, 0), (8.5, .5, 5, 0), (9, .5, 6, 0), (9.5, 1, 1, 1), (10.5, 1, 6, 0), (11.5, 1.5, 5, 0),
    (13, .5, 3, 0), (13.5, 2.5, 2, 0),
    (24, .5, 5, 0), (24.5, .5, 3, 0), (25, .5, 5, 0), (25.5, 1, 6, 0), (26.5, 1, 5, 0), (27.5, 1.5, 2, 0),
    (29, .5, 1, 0), (29.5, 2.5, 6, -1),
    (32, .5, 1, 1), (32.5, 1, 6, 0), (33.5, 1, 1, 1), (34.5, 1.5, 2, 1),
    (36.5, .5, 1, 1), (37, .5, 6, 0), (37.5, 2.5, 5, 0),
    (52.5, .5, 5, 0), (53, .5, 3, 0), (53.5, 2, 2, 0),
    (58, .5, 5, 0), (58.5, .5, 3, 0), (59, .5, 2, 0),
    (59.5, 4, 1, 0),
]
QB_MIDDLE = [
    (0, 1, 3, 0), (1, 3, 6, 0),
    (4, 1, 5, 0), (5, 3, 2, 0),
    (16, 1, 5, 0), (17, 3, 2, 1),
    (20, 1, 1, 1), (21, 3, 6, 0),
    (40, 2, 6, 0), (42, 2, 3, 0),
    (44, 4, 5, 0),
    (48, 1, 3, 0), (49, 3, 6, 0),
    (56, 1, 5, 0), (57, 1, 6, 0),
    (60, 4, 1, 0),
]
MB_MIDDLE = [
    (8, 1, 6, 0), (9, 3, 1, 1),
    (12, 2, 6, 0), (14, 2, 5, 0),
    (24, 1, 5, 0), (25, 3, 3, 0),
    (28, 2, 2, 0), (30, 2, 5, -1),
    (32, 1, 6, 0), (33, 3, 1, 1),
    (36, 2, 3, 1), (38, 2, 2, 1),
    (52, 1, 5, 0), (53, 3, 2, 0),
    (58, 2, 5, 0),
    (60, 4, 1, 0),
]
QB_SPARSE = [
    (0, 2, 6, 0), (2, 2, 5, 0),
    (4, 4, 3, 0),
    (16, 2, 6, 0), (18, 2, 1, 1),
    (20, 4, 5, 0),
    (40, 2, 1, 1), (42, 2, 6, 0),
    (44, 4, 5, 0),
    (48, 2, 6, 0), (50, 2, 5, 0),
    (56, 2, 3, 0),
    (60, 4, 1, 0),
]
MB_SPARSE = [
    (8, 2, 5, 0), (10, 2, 6, 0),
    (12, 2, 3, 0), (14, 2, 2, 0),
    (24, 2, 3, 0), (26, 2, 5, 0),
    (28, 4, 6, -1),
    (32, 3, 2, 1), (35, 1, 1, 1),
    (36, 4, 6, 0),
    (52, 2, 3, 0), (54, 2, 2, 0),
    (58, 2, 2, 0),
    (60, 4, 1, 0),
]
B_LINES = {
    "child": (QB_CHILD, MB_CHILD),
    "teen": (QB_TEEN, MB_TEEN),
    "young": (QB_YOUNG, MB_YOUNG),
    "middle": (QB_MIDDLE, MB_MIDDLE),
    "old": (QB_SPARSE, MB_SPARSE),
}

# 傍晚那一层的副旋律：一个和弦一两个音，只走和弦里的五声音，像哄孩子睡觉时哼的。老年会再拆稀。
EVE_LINE = [
    (0, 3, 3, 0), (3, 1, 5, 0),
    (4, 3.5, 3, 0),
    (8, 2, 1, 0), (10, 2, 6, -1),
    (12, 2, 2, 0), (14, 1.5, 1, 0),
    (16, 3, 5, -1), (19, 1, 3, 0),
    (20, 3.5, 5, 0),
    (24, 2, 3, 0), (26, 2, 1, 0),
    (28, 3.5, 2, 0),
    (32, 4, 6, -1),
    (36, 2, 5, -1), (38, 1.5, 3, 0),
    (40, 4, 2, 0),
    (44, 2, 1, 0), (46, 1.5, 2, 0),
    (48, 4, 3, 0),
    (52, 2, 1, 0), (54, 2, 6, -1),
    (56, 2, 6, -1), (58, 2, 5, -1),
    (60, 3.5, 5, -1),
]

# 和弦：低音，三个内声部（低→高），「合」的两个音
CHORD = {
    "D": (38, [57, 62, 66], [62, 66]),
    "Bm7": (47, [57, 62, 66], [62, 69]),
    "Gmaj7": (43, [59, 62, 66], [59, 66]),
    "F#m7": (42, [57, 61, 64], [61, 64]),
    "A7sus4": (45, [55, 62, 64], [62, 67]),
    "G": (43, [55, 59, 62], [59, 67]),
    "D/F#": (42, [57, 62, 66], [57, 66]),
    "Em7": (40, [55, 59, 62], [62, 67]),
    "Dadd9": (38, [57, 64, 66], [64, 69]),
}
PROG = [
    [("D", 4)], [("Bm7", 4)], [("Gmaj7", 4)], [("F#m7", 2), ("A7sus4", 2)],
    [("D", 4)], [("Bm7", 4)], [("Gmaj7", 4)], [("A7sus4", 4)],
    [("G", 4)], [("D/F#", 4)], [("Em7", 4)], [("A7sus4", 4)],
    [("D", 4)], [("Bm7", 4)], [("Gmaj7", 2), ("A7sus4", 2)], [("Dadd9", 4)],
]


def chords():
    """展开成 (起拍, 拍数, 名字)。"""
    out = []
    for bar, row in enumerate(PROG):
        b = bar * 4.0
        for name, beats in row:
            out.append((b, float(beats), name))
            b += beats
    return out


def chord_at(beat: float) -> str:
    for b, beats, name in chords():
        if b <= beat % BEATS < b + beats:
            return name
    return "D"


def chord_span(beat: float):
    """这一拍所在的和弦：(起拍, 拍数, 名字)。"""
    for b, beats, name in chords():
        if b <= beat % BEATS < b + beats:
            return b, beats, name
    return 0.0, 4.0, "D"


# ---- 和弦色彩（11-18 加的：R&B / neo-soul 的七、九、十一、十三） ----
# 伴奏乐器（电钢、吉他、拇指琴、弦垫）手上按的排法，不带根音：根音交给贝斯，手上只按三音、七音、九音这些有颜色的音。
# 和「合」那一层的两个音逐个对过，没有挨着半音的（比如 A7sus4 不按 F#，因为「合」里有 G）。
# 元组 (想要的, 备胎)：不在五声里的色彩音（只有 C#）。这个和弦里两条旋律（A、B 曲）和傍晚的副旋律
# 只要有一个音跟它差半音（旋律唱 D），就换成备胎。penta=True（童年）一律用备胎。
COLOR = {
    "D": [54, 57, 64, (73, 71)],    # Dmaj9：F# A E C#，开放排法（C# 在「合」的 D4 上面一个大七度）；旋律在 D 上就是 D6/9
    "Bm7": [62, 66, 69, (73, 71)],  # Bm9：D F# A C#
    "Gmaj7": [59, 62, 66, 69],      # Gmaj9：B D F# A（全在五声里）
    "F#m7": [57, 61, 64, 71],       # F#m11：A C# E B
    "A7sus4": [55, 59, 62, 64],     # A9sus4：G B D E（Gmaj7/A 那个 F# 会和「合」的 G 磨，不按）
    "G": [59, 62, 64, 69],          # G6/9：B D E A
    "D/F#": [57, 62, 64, 66],       # Dadd9/F#：A D E F#
    "Em7": [55, 59, 62, 69],        # Em11：G B D A
    "Dadd9": [54, 59, 64, 69],      # D6/9 的四度排法：F# B E A，R&B 收尾的那个和弦
}
# 「合」在人声那几个阶段多一个声部：九音、十一音、六音，两个人合上了，后面的和声就更厚
HE_COLOR = {"D": 76, "Bm7": (73, 71), "Gmaj7": 69, "F#m7": 71, "A7sus4": 71, "G": 69, "D/F#": 64, "Em7": 69,
            "Dadd9": 71}


BED_PENTA = {"child", "old"}  # 这两个阶段的伴奏只用五声里的色彩音


def _lines_for(stage: str | None, eve_line: bool = True):
    """会跟伴奏同时响的旋律：这个阶段的 A 曲、B 曲两对，再加傍晚的副旋律。stage=None 时只看 A 曲。"""
    if stage is None:
        return [Q_FULL, M_FULL]
    sparse = STAGES[stage]["sparse"]
    a = [Q_SPARSE, M_SPARSE] if sparse else [Q_FULL, M_FULL]
    return a + list(B_LINES[stage]) + ([EVE_LINE] if eve_line else [])


def _sounding(lines, b0: float, b1: float) -> set:
    """b0~b1 拍之间旋律里响着的音（相对 D 的半音数）。b0 是负的就从上一遍的末尾接着算（循环）。"""
    pcs = set()
    if b0 < 0:
        pcs |= _sounding(lines, b0 + BEATS, BEATS)
        b0 = 0.0
    for line in lines:
        for beat, dur, deg, o in line:
            if min(beat + dur, b1) - max(beat, b0) > 0.05:
                pcs.add(_DEG[deg] % 12)
    return pcs


def _rubs(m: int, pcs) -> bool:
    pc = (m - KEY) % 12
    return any((pc - p) % 12 in (1, 11) for p in pcs)


def _pick(v, pcs, penta: bool):
    if not isinstance(v, tuple):
        return v
    want, alt = v
    return alt if penta or _rubs(want, pcs) else want


# 旋律谱面上的时值比真响的短：拨的乐器会拖 1.25~1.6 倍，青年还带回声，八音盒更长。往前多看一拍，前一小节拖过来的 D 也算
LOOKBACK = 1.0


def voicing(name: str, b0: float, b1: float, stage: str | None = None, penta: bool = False) -> list:
    """b0~b1 拍这个和弦手上按哪几个音（低→高）。"""
    pcs = _sounding(_lines_for(stage), b0 - LOOKBACK, b1)
    return [m for m in (_pick(v, pcs, penta) for v in COLOR[name]) if m is not None]


def he_color(name: str, b0: float, b1: float, stage: str | None = None):
    return _pick(HE_COLOR[name], _sounding(_lines_for(stage), b0 - LOOKBACK, b1), False)


def bed_rubs(stage: str, beat: float) -> set:
    """这一拍伴奏按着的不在五声里的音会跟哪些音磨（相对 D 的半音数）。早上那层点高音时躲开它们。"""
    b, beats, name = chord_span(beat)
    spans = [(b, beats, name)]
    if stage not in BED_PENTA and beat - b < 1.5:  # 吉他、电钢换和弦以后还拖着上一个和弦的音
        spans.append(chord_span((b - 0.01) % BEATS))
    out = set()
    for k, (sb, sn, nm) in enumerate(spans):
        for m in voicing(nm, sb, sb + sn, stage, penta=stage in BED_PENTA):
            pc = (m - KEY) % 12
            if k and m in CHORD[nm][1]:  # 上一个和弦里原来就有的音（A7sus4 的 G 之类）早就躲过了，只看新加的 C#
                continue
            if pc not in PENTA:
                out |= {(pc + 1) % 12, (pc - 1) % 12}
    return out


# ---- 哪些音不打架 ----
PENTA = {0, 2, 4, 7, 9}  # D 宫五声，相对 D 的半音数


def safe_pcs(name: str) -> set:
    """和弦里本来就有的五声音（相对 D 的半音数）。早上、傍晚那两层只用这些：垫着、挂着也不会磨。"""
    root, tones, he = CHORD[name]
    return {(m - KEY) % 12 for m in [root] + tones + he} & PENTA


# 旋律可以用全部五声音，只躲两处：F#m7 上的 D（小六度，磨），A7sus4 上长时间的 F#（和 sus 的 G 只差半音）
_AVOID = {"F#m7": {0}, "A7sus4": {4}}


def clashes(line, strict: bool = False):
    """查一条谱子：不在五声里的音，或者在和弦上挂了超过半拍的「磨」音。strict=True 时只许 safe_pcs。
    返回 [(拍, 级, 和弦), ...]，空表就是干净的。"""
    bad = []
    for beat, dur, deg, o in line:
        pc = (P(deg, o) - KEY) % 12
        if pc not in PENTA:
            bad.append((beat, deg, "非五声"))
            continue
        for b, beats, name in chords():
            ov = min(beat + dur, b + beats) - max(beat, b)
            if ov <= 0:
                continue
            if strict and pc not in safe_pcs(name):
                bad.append((beat, deg, name))
            elif not strict and ov > 0.5 and pc in _AVOID.get(name, ()):
                bad.append((beat, deg, name))
    return bad


# ------------------------------------------------------------ 阶段 ----

STAGES = {
    "child": dict(bpm=96, q=("music_box", 1), m=("recorder", 1), rt=1.3, wet=0.24, sparse=False),
    "teen": dict(bpm=84, q=("guitar", 0), m=("harmonica", 0), rt=1.5, wet=0.2, sparse=False),
    "young": dict(bpm=100, q=("egtr", 0), m=("lead", 0), rt=1.8, wet=0.2, sparse=False),
    "middle": dict(bpm=72, q=("piano", 0), m=("cello", -1), rt=2.4, wet=0.28, sparse=False),
    # 老年 11-12 换掉了三弦、二胡、D-A 空五度长音（太像水墨）：颤音琴 + 单簧管，伴奏是暖垫和尼龙吉他，混响也短一点
    "old": dict(bpm=63, q=("vibes", 0), m=("clarinet", 0), rt=2.1, wet=0.25, sparse=True),
}
# 早上那一层：乐器、音区（MIDI 上下限）、每小节在第几拍点一下（按小节轮着用）、「泛音」长音垫多少
MORN = {
    "child": dict(inst="glock", lo=81, hi=93, pat=[[0, 1.5, 3], [.5, 2], [0, 2, 2.5], [1, 3]], glass=0.10),
    "teen": dict(inst="harmonic", lo=74, hi=83, pat=[[0, 2.5], [1.5], [0, 3], [2]], glass=0.12),
    "young": dict(inst="fm_bell", lo=79, hi=91, pat=[[.5, 2.5], [1.5, 3.5], [0, 1.5], [2.5]], glass=0.10),
    "middle": dict(inst="celesta", lo=74, hi=88, pat=[[0, 1, 2], [3], [.5, 2], []], glass=0.12),
    "old": dict(inst="music_box_hit", lo=81, hi=91, pat=[[0], [], [2], []], glass=0.08),  # 童年的八音盒回来了
}
# 傍晚那一层：副旋律的乐器和八度、底下的长音垫、远近（0 贴着，越大越远）
EVE = {
    "child": dict(lead="ocarina", oct=0, pad="strings", far=0.0),
    "teen": dict(lead="melodica", oct=0, pad="strings", far=0.25),
    "young": dict(lead="harmonica", oct=0, pad="warm", far=0.6),
    "middle": dict(lead="viola", oct=0, pad="strings", far=0.0),
    "old": dict(lead="flugel", oct=0, pad="warm", far=0.2, sparse=True),
}
PAN_Q, PAN_M = -0.28, 0.28
# 「合」那一层用什么唱：少年、青年、中年换成 R&B 那种「呜——」的伴唱（两个人合上了，就有人在后面和），其余是弦垫
HE_MODEL = {"teen": "vox", "young": "vox", "middle": "vox"}
TARGET_LUFS = -20.0  # 四条原分轨（bed qing mei he）全开时的响度
# 各轨相对伴奏的响度（dB），按各轨自己出声的部分量。B 曲和 A 曲一样响；morn 浮在上面但比伴奏轻；
# eve 和伴奏差不多（傍晚伴奏退、它进，晚上伴奏撤了靠它托着两条旋律）。
BALANCE = {"bed": 0.0, "qing": 3.0, "mei": 2.0, "he": -8.0, "qing_b": 3.0, "mei_b": 2.0, "morn": -6.0, "eve": -1.5}
STAGE_BALANCE = {"old": {"bed": -3.0, "he": -11.0, "morn": -9.0, "eve": -4.0}, "middle": {"bed": -1.5, "eve": -2.5}}
STEM_KEYS = ("bed", "qing", "mei", "he", "qing_b", "mei_b", "morn", "eve")
# 伴奏在 250 Hz 附近挖一点（dB）：那一段几件乐器的基音和混响都挤在一起，是「浑」的来源
BED_DIP = {"child": -2.5, "teen": -4.5, "young": -2.0, "middle": -3.5, "old": -2.5}
# 旋律里低的那件（中年大提琴、青年合成主音）在 200 Hz 附近也让一点，不跟伴奏挤
MEL_DIP = {"young": -2.0, "middle": -2.0}
# 一遍主题里的大起伏（每小节 dB）：前两句慢慢起来，第 9~12 小节换梅先说的时候收一点，最后一句最满再落下。
# 首尾接得上，循环点不跳。
ARC_DB = [-1.0, -0.5, 0.0, -0.5, 0.0, 0.5, 1.0, 0.0, -1.5, -1.0, -0.5, -1.0, 0.0, 1.0, 1.5, 0.5]


class Clock:
    def __init__(self, bpm: float, bars=(0, BARS)):
        self.spb = 60.0 / bpm
        self.lo, self.hi = bars[0] * 4.0, bars[1] * 4.0

    def has(self, beat: float) -> bool:
        return self.lo <= beat < self.hi

    def t(self, beat: float) -> float:
        return (beat - self.lo) * self.spb

    @property
    def length(self) -> float:
        return (self.hi - self.lo) * self.spb


def _jit(rng, amount=0.006):
    return float(rng.uniform(-amount, amount))


BED_ARC = 1.4  # 伴奏跟着大起伏走得最多（原来一整遍几乎一样响，短时响度只差 1~2 dB）


def _arc(beat: float, amount: float = BED_ARC) -> float:
    """这一拍所在小节的大起伏，换成倍数。"""
    return db(ARC_DB[int(beat // 4) % BARS] * amount)


def _reunion_swell(beat: float) -> float:
    """第 13~16 小节青梅合汇处柔和推进与收束，首尾严格回到 1.0 不断缝。"""
    b = float(beat) % BEATS
    if b < 48.0:
        return 1.0
    x = (b - 48.0) / 16.0
    return 1.0 + 0.14 * float(np.sin(np.pi * (x ** 0.85)))


# 各阶段电影厅堂参数（predelay 秒, 高频阻尼 Hz, 立体声宽度）与微暖染色驱动
HALL_CFG = {
    "child": (0.015, 5200.0, 0.95),
    "teen": (0.018, 4900.0, 1.00),
    "young": (0.020, 4600.0, 1.05),
    "middle": (0.024, 4300.0, 1.10),
    "old": (0.022, 4000.0, 0.95),
}
WARM_DRIVE = {"child": 0.10, "teen": 0.18, "young": 0.16, "middle": 0.20, "old": 0.22}


def _hall_pad(x: np.ndarray, decay: float, predelay: float, damp: float, wet: float, width: float = 1.0,
              low_cut: float = 160.0) -> np.ndarray:
    """带尾音补零的电影厅堂混响（供 loop_wrap 完整折回余音），且仅对湿声做低切。"""
    s = to_stereo(np.asarray(x, dtype=np.float64))
    pad_n = sec(max(1.6, float(decay) * 1.25))
    padded = np.concatenate([s, np.zeros((pad_n, 2), dtype=np.float64)], axis=0)
    wet_mix = hall_reverb(padded, decay=decay, predelay=predelay, damp=damp, wet=wet, width=width)
    if low_cut > 0.0:
        tail = hp(wet_mix - padded, low_cut, 2)
        return padded + tail
    return wet_mix


def _warm_loop(x: np.ndarray, drive: float) -> np.ndarray:
    """循环无缝的微暖母带染色：前置 80 ms 环绕预热，避免架式滤波在循环点起跳。"""
    n = len(x)
    pad = min(n, sec(0.08))
    if pad <= 0:
        return warmth(x, drive=drive)
    return warmth(np.concatenate([x[-pad:], x], axis=0), drive=drive)[pad:]


def _feel(notes, rng):
    """像人那样说一句话：往一句里最高的那个音使点劲，句尾轻一点，强拍稍重；
    一句的第一个音晚一丁点（换气），其余的前后差几毫秒。全用固定种子，所以每次生成一样。
    返回 [(音, 力度增减, 时间增减秒), ...]。"""
    out, cur, prev_end = [], [], -99.0
    phrases = []
    for n in notes:
        if cur and n[0] - prev_end > 0.6:
            phrases.append(cur)
            cur = []
        cur.append(n)
        prev_end = n[0] + n[1]
    if cur:
        phrases.append(cur)
    for ph in phrases:
        k = len(ph)
        pk = max(range(k), key=lambda i: (P(ph[i][2], ph[i][3]), -i))
        for i, n in enumerate(ph):
            shape = 1.0 - abs(i - pk) / max(1, k - 1) if k > 1 else 0.5
            dv = 0.06 * shape + 0.025 * (n[0] % 4 == 0) + float(rng.uniform(-0.035, 0.035))
            if i == k - 1 and k > 2 and n[1] < 2:
                dv -= 0.035
            dt = float(rng.uniform(0.002, 0.009)) if i == 0 else float(rng.uniform(-0.004, 0.004))
            out.append((n, dv, dt))
    return out


# ---- 青：拨 ----

def voice_q(stage: str, ck: Clock, line=None, seed: int = 11) -> Mix:
    cfg = STAGES[stage]
    name, octv = cfg["q"]
    notes = line if line is not None else (Q_SPARSE if cfg["sparse"] else Q_FULL)
    rng = np.random.default_rng(seed)
    bpm = 60.0 / ck.spb
    h_notes = humanize(notes, seed=seed + 100, timing_ms=9.0 if stage != "old" else 12.0,
                       vel_var=0.055, beats=BEATS, bpm=bpm)
    feels = _feel(notes, rng)
    mx = Mix(ck.length + 1.0)
    prev_end = -99.0
    for (hb, dur, deg, o, h_vel), ((orig_b, _, _, _), dv, dt) in zip(h_notes, feels):
        if not ck.has(orig_b):
            continue
        m = P(deg, o + octv)
        # 首拍锁死在 0，其余融入 4 小节呼吸弧线与微时差
        t = 0.0 if (ck.lo == 0.0 and orig_b <= 1e-6) else max(0.0, ck.t(hb) + dt * 0.4)
        d = dur * ck.spb
        swell_k = _reunion_swell(orig_b)
        vel = round(float(np.clip((0.7 + 0.1 * (deg in (6, 1)) + 0.65 * dv) * h_vel * swell_k * _arc(orig_b, 0.6),
                                0.35, 1.0)), 2)
        first_of_phrase = orig_b - prev_end > 0.6
        prev_end = orig_b + dur
        if name == "music_box":
            mx.add(inst.music_box(m, d, vel), t, 0.5)
            if dur >= 1.5:  # 长音上面再点一个高八度，像梳齿多拨了一下
                mx.add(inst.music_box(m + 12, d * 0.5, 0.4), t + 0.5 * ck.spb, 0.3)
        elif name == "guitar":
            mx.add(inst.guitar(m, d * 1.15, vel), t, 0.95)
        elif name == "egtr":
            mx.add(inst.egtr(m, d * 1.25, vel), t, 0.9)
        elif name == "piano":
            mx.add(inst.piano(m, d * 1.5, round(vel * 0.9, 2)), t, 1.25)
            if dur >= 2:
                mx.add(inst.piano(m - 12, d * 1.5, 0.45), t + 0.012, 0.8)
            if orig_b >= 60.0:  # 合汇落音的高八度轻盈泛光
                mx.add(inst.piano(m + 12, d * 1.35, 0.36), t + 0.018, 0.45)
        elif name == "vibes":
            mx.add(inst.vibes(m, d * 1.6, round(vel * 0.9, 2)), t, 1.0)
            if dur >= 2:  # 长音下面轻轻带一个低八度，像左手顺手按了一下
                mx.add(inst.vibes(m - 12, d * 1.2, 0.4), t + 0.02, 0.45)
    return mx


# ---- 梅：吟 ----

def voice_m(stage: str, ck: Clock, line=None, seed: int = 0) -> np.ndarray:
    cfg = STAGES[stage]
    name, octv = cfg["m"]
    notes = line if line is not None else (M_SPARSE if cfg["sparse"] else M_FULL)
    rng = np.random.default_rng(31 + seed)
    bpm = 60.0 / ck.spb
    h_notes = humanize(notes, seed=310 + seed, timing_ms=10.5 if stage != "old" else 13.0,
                       vel_var=0.055, beats=BEATS, bpm=bpm)
    feels = _feel(notes, rng)
    seq = []
    prev_end = -99.0
    for (hb, dur, deg, o, h_vel), ((orig_b, _, _, _), dv, dt) in zip(h_notes, feels):
        if not ck.has(orig_b):
            continue
        m = P(deg, o + octv)
        t = 0.0 if (ck.lo == 0.0 and orig_b <= 1e-6) else max(0.0, ck.t(hb) + dt * 0.6)
        d = dur * ck.spb
        swell_k = _reunion_swell(orig_b)
        vel = 0.72 + 0.1 * (dur >= 2) + 0.06 * (deg in (1, 2) and o == 1) + 0.55 * dv
        vel = float(np.clip(vel * h_vel * swell_k * _arc(orig_b, 0.5), 0.4, 1.0))
        first = orig_b - prev_end > 0.6
        prev_end = orig_b + dur
        if name == "recorder":
            seq.append((t, d * float(rng.uniform(0.84, 0.92)), m, vel))  # 吐音，音和音之间断开，断多少每次不一样
        elif name == "erhu":
            if first and d > 0.5:  # 从下面滑上去
                seq.append((t, 0.07, m - 2, vel * 0.8))
                seq.append((t + 0.07, d - 0.07, m, vel))
            else:
                seq.append((t, d, m, vel))
        else:
            seq.append((t, d, m, vel))
    total = ck.length + 1.2
    if name == "harmonica":
        return inst.harmonica_line(seq, total, seed=21 + seed, level=0.62)
    if name == "erhu":
        return inst.sustained_line(seq, total, "erhu", seed=22 + seed, level=0.6, glide_scale=1.25)
    if name == "clarinet":
        return inst.sustained_line(seq, total, "clarinet", seed=26 + seed, level=0.62)
    if name == "cello":
        return inst.sustained_line(seq, total, "cello", seed=23 + seed, level=0.7)
    if name == "lead":
        return inst.sustained_line(seq, total, "lead", seed=24 + seed, level=0.5)
    return inst.sustained_line(seq, total, "recorder", seed=25 + seed, level=0.55)


# ---- 合 ----

def voice_he(ck: Clock, model: str = "pad", stage: str | None = None) -> np.ndarray:
    """「合」：五声旋律里没有的 4 和 7。人声那几个阶段（model == "vox"）再多一个九音 / 十一音的声部，轻一点。"""
    total = ck.length + 2.0
    third = model == "vox"
    lines = [[], [], []] if third else [[], []]
    for b, beats, name in chords():
        if not ck.has(b):
            continue
        for i, m in enumerate(CHORD[name][2]):
            lines[i].append((ck.t(b), beats * ck.spb, m, 0.7))
        if third:
            lines[2].append((ck.t(b), beats * ck.spb, he_color(name, b, b + beats, stage), 0.55))
    out = np.zeros(sec(total))
    for i, ln in enumerate(lines):
        out += inst.ensemble_line(ln, total, model, seed=40 + i, level=0.5, voices=3, spread=8.0) * (0.8 if i == 2 else 1.0)
    return out


# ---- 律动（11-12 加的 R&B / 现代流行那一层，放在伴奏里） ----
# 十六分音符带一点摇摆（后半拍晚一点），军鼓往后靠（laid back），鬼音很轻。每四小节最后一小节换个花样。
SWING = {"child": 0.0, "teen": 0.05, "young": 0.045, "middle": 0.04}


def _sw(stage: str, beat: float) -> float:
    """十六分音符的摇摆：落在每拍第 2、4 个十六分上的往后挪。"""
    frac = beat % 0.5
    return beat + (SWING[stage] if abs(frac - 0.25) < 1e-6 else 0.0)


def groove(stage: str, ck: Clock, mx: Mix, rng, quiet_bars=(), kicks=None) -> None:
    """鼓。kicks 给一个列表时，把每下底鼓的 (秒, 力度) 记进去，伴奏拿它做「呼吸」（见 duck）。"""
    for bar in range(int(ck.lo / 4), int(ck.hi / 4)):
        b0 = bar * 4
        ag = _arc(b0)
        turn = bar % 4 == 3  # 句尾那一小节
        quiet = bar in quiet_bars

        def hit(x, beat, g, pan=0.0, late=0.0, j=0.003):
            t = max(0.0, ck.t(_sw(stage, b0 + beat) + late) + _jit(rng, j))
            mx.add(x, t, g * ag, pan=pan)
            return t

        def kick(vel, beat, g, long=False):
            t = hit(inst.rnb_kick(vel, long=long), beat, g)
            if kicks is not None:
                kicks.append((t, vel))

        if stage == "child":  # 楼下跳皮筋的拍手：二、四拍拍手，一、三拍一个很轻的软底鼓
            if not quiet:
                for beat in (0, 2):
                    kick(0.55, beat, 0.45)
            for beat in (1, 3):
                hit(inst.rnb_snare(0.55 + float(rng.uniform(-0.05, 0.05)), bar * 2 + beat), beat, 0.5, 0.15, 0.0, 0.006)
            if turn:
                hit(inst.rnb_snare(0.35, bar + 70), 3.5, 0.35, 0.15)
        elif stage == "teen":  # 90 年代原声 R&B：底鼓切分，军鼓靠后，十六分踩镲有轻有重
            kp = [0, 1.75, 2.5] if not turn else [0, 1.75, 2.25, 3.5]
            if not quiet:
                for beat in kp:
                    kick(0.75 if beat == 0 else 0.6, beat, 0.55)
                for beat in (1, 3):
                    hit(inst.rnb_snare(0.7, bar * 2 + beat), beat, 0.55, -0.05, 0.03)
                if rng.uniform() < 0.5:  # 鬼音
                    hit(inst.rnb_snare(0.18, bar + 40), 2.75, 0.4, -0.05)
            for i in range(16):
                v = (0.55 if i % 4 == 0 else 0.42 if i % 2 == 0 else 0.26) * float(rng.uniform(0.85, 1.1))
                hit(inst.rnb_hat(v, bar * 16 + i), i * 0.25, 0.8 if not quiet else 0.5, 0.3)
        elif stage == "young":  # neo-soul：底鼓懒，军鼓叠拍手很靠后，踩镲八分为主偶尔带十六分
            kp = [0, 0.75, 2.25] if not turn else [0, 0.75, 2.25, 3.25, 3.75]
            if not quiet:
                for beat in kp:
                    kick(0.8 if beat == 0 else 0.62, beat, 0.55, long=beat == 0)
                for beat in (1, 3):
                    hit(inst.rnb_snare(0.75, bar * 2 + beat), beat, 0.55, -0.08, 0.04)
            for i in range(8):
                v = (0.5 if i % 2 == 0 else 0.32) * float(rng.uniform(0.85, 1.1))
                hit(inst.rnb_hat(v, bar * 8 + i), i * 0.5, 0.85 if not quiet else 0.55, 0.3)
                if i % 4 == 3 and rng.uniform() < 0.6:
                    hit(inst.rnb_hat(0.22, bar * 8 + i + 400), i * 0.5 + 0.25, 0.7, 0.3)
        elif stage == "middle":  # 中年不上鼓：二、四拍打响指，每小节第一拍一个很轻很长的低音鼓
            if not quiet:
                kick(0.45, 0, 0.35, long=True)
            for beat in (1, 3):
                hit(inst.snap(0.55 + float(rng.uniform(-0.06, 0.06)), bar * 2 + beat), beat, 0.5, 0.2, 0.03, 0.005)


# R&B 贝斯的走法（拍, 拍数, 相对根音的半音, 从哪滑进来）：根音落地，切分，五度滑进来，句尾往上带
RB_BASS = [(0, 1.25, 0, 0), (1.75, 0.25, 12, 0), (2.5, 0.9, 7, -2), (3.5, 0.4, 10, 0)]
RB_BASS_TURN = [(0, 1.25, 0, 0), (1.75, 0.5, 7, 0), (2.5, 0.5, 12, -1), (3.25, 0.5, 10, 0), (3.75, 0.25, 7, 0)]


def rb_bass(stage: str, ck: Clock, mx: Mix, ch, gain: float) -> None:
    for b, beats, name in ch:
        root = CHORD[name][0]
        bar = int(b // 4)
        pat = RB_BASS_TURN if bar % 4 == 3 and beats >= 4 else RB_BASS
        for off, d, iv, sl in pat:
            if off >= beats:
                continue
            base = 38 if name == "D/F#" and iv not in (0, 12) else root  # D/F#：五度、六度按真根音 D 算（A、B），不是 F# 上面的 C#、D#
            m = base + (iv if iv != 10 or name in ("A7sus4", "Em7", "Bm7", "F#m7") else 9)  # 小七度只在属 / 小和弦上
            mx.add(inst.rbass(m, d * ck.spb, 0.7 if off == 0 else 0.55, sl), ck.t(_sw(stage, b + off)), gain * _arc(b))


def duck(x: np.ndarray, hits, length: float, depth_db: float, release: float, wrap: bool = True) -> np.ndarray:
    """现代流行那种「呼吸」：每下底鼓把伴奏压下去一点，再慢慢松开（sidechain）。
    hits 是 [(秒, 力度), ...]；循环开头那几下也在 length 处再算一遍，折回来的余音跟着一起呼吸，接缝不跳。"""
    n = len(x)
    env = np.zeros(n + sec(1.0))
    a = sec(0.006)
    k = sec(release * 5)
    shape = np.exp(-np.arange(k) / (SR * release))
    shape[:a] = np.linspace(0.0, 1.0, a)
    for t, v in list(hits) + ([(t + length, v) for t, v in hits if t < 1.0] if wrap else []):
        i = sec(t)
        if i >= n:
            continue
        j = min(len(env), i + k)
        env[i:j] = np.maximum(env[i:j], shape[:j - i] * min(1.0, v / 0.75))
    g = db(-depth_db * env[:n])
    return x * (g[:, None] if x.ndim == 2 else g)


# 倒放的人声：每四小节一句的开头，前面先「吸」一口气，像现代流行歌里段落之间的那一下。音是下一句和弦里稳的那个
SWELL_NOTE = {"D": 69, "G": 71}


def swell(ck: Clock, mx: Mix, gain: float, bars=(0, 4, 8, 12)) -> None:
    for bar in bars:
        b = bar * 4
        if bar == 0 and ck.lo == 0 and ck.hi == BEATS:
            end = ck.length  # 第一句的那一口气放在一遍的最后，循环回来正好接上
        elif ck.lo < b < ck.hi:
            end = ck.t(b)
        else:
            continue
        name = chord_at(b)
        m = SWELL_NOTE.get(name, 69)
        d = 1.5 * ck.spb
        y = inst.sustained_line([(0.0, d, m, 0.62)], d + 0.4, "vox", seed=700 + bar, level=0.5)
        y = reverb(y, rt60=2.2, wet=0.8, dry=0.45, bright=3800, seed=710 + bar, low_cut=220.0)
        y = y[::-1]  # 倒过来：混响的尾巴先慢慢鼓起来，最后停在字头上
        y = y[:-sec(0.16)]  # 去掉倒过来的起音（会先鼓起来再弱下去），让它在最响的地方戛然而止，正好落在下一拍
        keep = sec(2.0 * ck.spb)
        y = y[-keep:]
        y = fade(y * np.linspace(0.0, 1.0, len(y))[:, None] ** 1.5, 0.002, 0.004)
        mx.add(y, max(0.0, end - len(y) / SR), gain)


# ---- 伴奏 ----

def bed(stage: str, ck: Clock) -> Mix:
    rng = np.random.default_rng({"child": 1, "teen": 2, "young": 3, "middle": 4, "old": 5}[stage])
    mx = Mix(ck.length + 1.0)
    spb = ck.spb
    ch = [(b, beats, name) for b, beats, name in chords() if ck.has(b)]

    def at(beat, amount=0.004):  # 不全在格子上
        return max(0.0, ck.t(beat) + _jit(rng, amount))

    if stage == "child":
        for b, beats, name in ch:
            root = CHORD[name][0]
            v = voicing(name, b, b + beats, stage, penta=stage in BED_PENTA)  # 童年只用五声里的色彩音：加九、加六，甜不磨
            ag = _arc(b)
            pat = [v[0], v[2], v[1], v[3]]
            if int(b // 4) % 4 == 3:  # 每句最后一小节倒着拨，不让耳朵记住一个死循环
                pat = [v[3], v[2], v[1], v[2]]
            n8 = int(beats * 2)
            for i in range(n8):
                if i % 2 == 1 and i < n8 - 1 and rng.uniform() < 0.1:
                    continue  # 偶尔漏拨一下
                acc = 0.62 if i % 4 == 0 else (0.5 if i % 2 == 0 else 0.4)
                mx.add(inst.kalimba(pat[i % 4], 0.45, round(acc + float(rng.uniform(-0.05, 0.05)), 2)),
                       at(b + i * 0.5), 0.5 * ag, pan=0.18 * (1 if i % 2 else -1))
            mx.add(inst.bass(root, beats * spb * 0.9, 0.6), ck.t(b), 0.55 * ag)
        for bar in range(int(ck.lo / 4), int(ck.hi / 4)):
            for beat in (1, 3):  # 皮筋落地的那一下
                mx.add(inst.shaker(0.5 * float(rng.uniform(0.8, 1.1)), bar * 4 + beat), at(bar * 4 + beat, 0.006),
                       0.5 * _arc(bar * 4), pan=0.3)
            if bar % 4 == 0:
                mx.add(inst.triangle(0.5), ck.t(bar * 4), 0.6, pan=-0.35)
        groove(stage, ck, mx, rng, quiet_bars=(8, 9, 10, 11))

    elif stage == "teen":
        harm, low, kicks = Mix(ck.length + 1.0), Mix(ck.length + 1.0), []
        for b, beats, name in ch:
            root = CHORD[name][0]
            c = voicing(name, b, b + beats, stage)  # 七、九、十一：吉他分解和弦拨到有颜色的那几个音
            ag = _arc(b)
            pat = [root + 12, c[1], c[2], c[3], c[0], c[2], c[3], c[1]]
            if int(b // 4) % 4 == 3:
                pat = [root + 12, c[3], c[1], c[2], c[0], c[1], c[2], c[3]]  # 两拍的和弦落在 c[2]，别让 C# 拖进下一个和弦
            for i in range(int(beats * 2)):
                v = 0.62 if i == 0 else 0.46 + float(rng.uniform(-0.06, 0.06))
                harm.add(inst.guitar(pat[i % 8], 1.4 * spb, round(v, 2), True), at(_sw(stage, b + i * 0.5), 0.008),
                         1.0 * ag, pan=-0.12)
        rb_bass(stage, ck, low, ch, 0.75)
        groove(stage, ck, mx, rng, quiet_bars=(8, 9), kicks=kicks)
        whole = ck.lo == 0 and ck.hi == BEATS  # 一生那段只截了几小节，不用回绕
        mx.add(duck(harm.buf, kicks, ck.length, 2.0, 0.5 * spb, whole), 0.0)  # 原声的，呼吸浅一点
        mx.add(duck(low.buf, kicks, ck.length, 1.5, 0.35 * spb, whole), 0.0)
        swell(ck, mx, 0.5)
        hiss = lp(colored(sec(ck.length), rng, -1.0), 7000) * db(-58)  # 随身听的底噪
        mx.add(fade(hiss, 0.3, 0.3), 0.0)

    elif stage == "young":
        rh, low, kicks = Mix(ck.length + 1.0), Mix(ck.length + 1.0), []
        mel = _lines_for(stage, eve_line=False)
        for b, beats, name in ch:
            ag = _arc(b)
            c = voicing(name, b, b + beats, stage)  # neo-soul 的大九、小九、十一
            # 电钢的节奏型每四小节换一种（第 9~12 小节鼓撤了，就按住不动），不让一句话说四遍一模一样
            hits = YOUNG_COMP[int(b // 4) // 4 % 4] if beats >= 4 else [(0.0, 1.6)]
            for off, d in hits:
                spread = float(rng.uniform(0.004, 0.011))  # 手指按下去有先有后
                v = round(0.55 + float(rng.uniform(-0.05, 0.04)), 2)
                for j, m in enumerate(c):
                    rh.add(inst.epiano(m, d * spb, v), ck.t(_sw(stage, b + off)) + j * spread, 0.6 * ag)
            # neo-soul 的「滑进去」：换和弦前一个十六分，先按高半音的下一个和弦，再落下去。
            # 只在电钢已经松手、而且两条旋律（A、B 曲）那一下都没在唱的时候
            # 旋律按真响的长度算（电吉他拖 1.25 倍还带回声），往前看一拍；滑音里跟「合」的音差半音的不按，剩不到三个就不滑
            nb = b + beats
            if beats >= 4 and max(o + d for o, d in hits) <= 3.75 and nb < ck.hi and not _sounding(mel, nb - 1.0, nb):
                b2, n2, name2 = chord_span(nb)
                he_pcs = {(m - KEY) % 12 for m in CHORD[name][2] + [he_color(name, b, nb, stage)]}
                slide = [m + 1 for m in voicing(name2, b2, b2 + n2, stage) if not _rubs(m + 1, he_pcs)]
                if len(slide) >= 3:
                    for j, m in enumerate(slide):
                        rh.add(inst.epiano(m, 0.15 * spb, 0.4), ck.t(_sw(stage, nb - 0.25)) + j * 0.004, 0.45 * ag)
        rb_bass(stage, ck, low, ch, 0.8)
        groove(stage, ck, mx, rng, quiet_bars=(8, 9, 10, 11), kicks=kicks)
        # 左右颤，一拍一个来回；跟着底鼓呼吸
        whole = ck.lo == 0 and ck.hi == BEATS
        mx.add(duck(inst.rhodes_trem(rh.mono(), 1.0 / spb, 0.3), kicks, ck.length, 3.0, 0.55 * spb, whole), 0.0)
        mx.add(duck(low.buf, kicks, ck.length, 1.5, 0.35 * spb, whole), 0.0)
        swell(ck, mx, 0.5)

    elif stage == "middle":
        total = ck.length + 2.0
        lines = [[], [], [], []]
        for b, beats, name in ch:
            root = CHORD[name][0]
            ag = _arc(b)
            for i, m in enumerate(voicing(name, b, b + beats, stage)):  # 弦垫按大九、小九、十一，像老电影里的弦乐
                lines[i].append((ck.t(b), beats * spb, m, 0.6 * ag))
            mx.add(inst.piano(root, 2.2 * spb, 0.5), ck.t(b), 1.2 * ag, pan=-0.15)
            if beats >= 4:
                mx.add(inst.piano(root + 7, 1.6 * spb, 0.4), at(b + 1, 0.006), 1.0 * ag, pan=-0.1)
                mx.add(inst.piano(root + 12, 2.0 * spb, 0.42), at(b + 2, 0.006), 1.0 * ag, pan=-0.05)
        for i, ln in enumerate(lines):
            y = inst.ensemble_line(ln, total, "pad", seed=60 + i, level=0.5, voices=3, spread=10.0)
            mx.add(y, 0.0, 0.36, pan=(-0.45, -0.15, 0.15, 0.45)[i])
        groove(stage, ck, mx, rng, quiet_bars=(8, 9, 10, 11, 15))

    elif stage == "old":
        # 暖垫按真的和弦走，尼龙吉他一小节拨四下（少年那把吉他，慢下来了），底下一点唱片的沙沙声
        total = ck.length + 2.0
        lines = [[], [], [], []]
        for b, beats, name in ch:
            root, tones, _ = CHORD[name]
            ag = _arc(b)
            # 暖垫多一个加六 / 加九（只用五声里的，和尼龙吉他按的三和弦不磨），像老唱片里的爵士抒情
            for i, m in enumerate(voicing(name, b, b + beats, stage, penta=stage in BED_PENTA)):
                lines[i].append((ck.t(b), beats * spb, m, 0.55 * ag))
            pat = [root, tones[0], tones[1], tones[2]]
            for i in range(int(beats)):
                if i == 3 and rng.uniform() < 0.3:
                    continue
                v = 0.5 if i == 0 else 0.38 + float(rng.uniform(-0.05, 0.05))
                mx.add(inst.guitar(pat[i % 4] + (12 if i else 0), 1.8 * spb, round(v, 2), True), at(b + i, 0.01),
                       0.9 * ag, pan=-0.15)
        for i, ln in enumerate(lines):
            y = inst.ensemble_line(ln, total, "warm", seed=70 + i, level=0.5, voices=2, spread=7.0)
            mx.add(y, 0.0, 0.36, pan=(-0.4, -0.12, 0.12, 0.4)[i])
        crackle = np.zeros(sec(ck.length))
        pops = rng.integers(0, len(crackle), int(ck.length * 9))
        crackle[pops] = rng.uniform(-1, 1, len(pops)) * rng.uniform(0.2, 1.0, len(pops)) ** 3
        crackle = lp(hp(crackle, 900), 6000) * db(-30) + lp(colored(len(crackle), rng, -1.0), 3500) * db(-62)
        mx.add(fade(crackle, 0.3, 0.3), 0.0)
    return mx


YOUNG_COMP = [
    [(0.0, 1.4), (1.5, 1.6)],
    [(0.0, 1.0), (1.5, 0.5), (2.5, 1.4)],
    [(0.0, 3.6)],
    [(0.0, 1.4), (1.5, 1.0), (3.5, 0.5)],
]


# ---- 早上：亮、稀、高 ----

def morn(stage: str, ck: Clock) -> Mix:
    """高音区一下一下地点，只用和弦里本来就有的五声音；底下挂一层很轻的「泛音」长音。"""
    cfg = MORN[stage]
    rng = np.random.default_rng(500 + list(STAGES).index(stage))
    hit = getattr(inst, cfg["inst"])
    mx = Mix(ck.length + 1.0)
    prev = None
    for bar in range(int(ck.lo / 4), int(ck.hi / 4)):
        offs = cfg["pat"][bar % len(cfg["pat"])]
        if bar == BARS - 1:
            offs = [0]  # 最后一小节两条旋律落在一起，上面只留一个点
        for off in offs:
            beat = bar * 4 + off
            pcs = safe_pcs(chord_at(beat)) - bed_rubs(stage, beat)  # 伴奏按着大七（C#）的时候不点 D
            b1, n1, _ = chord_span(beat)
            if stage not in BED_PENTA and b1 + n1 - beat < 2.0:  # 铃声会拖进下一个和弦：那边按着 C# 也躲开
                pcs2 = pcs - bed_rubs(stage, (b1 + n1) % BEATS)
                if pcs2:
                    pcs = pcs2
            cand = [m for m in range(cfg["lo"], cfg["hi"] + 1) if (m - KEY) % 12 in pcs]
            if prev is None or prev not in cand:
                i = int(rng.integers(len(cand)))
            else:  # 往旁边走一两步，大多往下（像雪花往下落）
                j = cand.index(prev)
                step = int(rng.choice([-2, -1, -1, 1, 2]))
                i = int(np.clip(j + step, 0, len(cand) - 1))
                if i == j and len(cand) > 1:
                    i = j - 1 if j > 0 else j + 1
            m = cand[i]
            prev = m
            vel = round(float(np.clip(rng.uniform(0.42, 0.6) * _arc(beat, 0.6), 0.3, 0.8)), 2)
            mx.add(hit(m, vel), max(0.0, ck.t(beat) + _jit(rng, 0.005)), 0.6,
                   pan=float(np.clip((m - (cfg["lo"] + cfg["hi"]) / 2) / 14.0, -0.5, 0.5)))
    # 乐句转折点（第 5、13 小节开头）轻轻缀一下夏夜风铃，严格取安全五声音
    if stage != "old":
        for bar in (4, 12):
            b = bar * 4.0
            if not ck.has(b):
                continue
            pcs = safe_pcs(chord_at(b)) - bed_rubs(stage, b)
            cand = [m for m in range(81, 94) if (m - KEY) % 12 in pcs]
            if cand:
                cm = cand[(bar // 4 + list(STAGES).index(stage)) % len(cand)]
                mx.add(inst.windchime(cm, 1.8, 0.52), ck.t(b) + 0.015, 0.22,
                       pan=-0.32 if bar == 4 else 0.32)
    # 「泛音」：两三个和弦音在很高的地方挂着，像早上的光
    total = ck.length + 2.0
    lines = [[], []]
    for b, beats, name in chords():
        if not ck.has(b):
            continue
        top = sorted(m for m in range(86, 99) if (m - KEY) % 12 in safe_pcs(name) - bed_rubs(stage, b))[:2]
        for i, m in enumerate(top):
            lines[i].append((ck.t(b), beats * ck.spb, m, 0.6))
    for i, ln in enumerate(lines):
        y = inst.ensemble_line(ln, total, "glass", seed=520 + i, level=0.5, voices=2, spread=5.0)
        mx.add(y, 0.0, cfg["glass"], pan=-0.3 + 0.6 * i)
    return mx


# ---- 傍晚：暖、低、长 ----

def _thin(line):
    """拆稀：一小节只留第一个音，拉长到下一个留下的音。"""
    keep = []
    for beat, dur, deg, o in line:
        if keep and int(keep[-1][0] // 4) == int(beat // 4):
            continue
        keep.append([beat, dur, deg, o])
    for i in range(len(keep) - 1):
        keep[i][1] = min(4.0, keep[i + 1][0] - keep[i][0]) - 0.5
        if clashes([tuple(keep[i])], strict=True):  # 拉长以后碰到下一个和弦里没有的音，就在换和弦前收住
            keep[i][1] = next(bb + nb for bb, nb, _ in chords() if bb <= keep[i][0] < bb + nb) - keep[i][0]
    return [tuple(n) for n in keep]


def eve(stage: str, ck: Clock) -> np.ndarray:
    """低音弦乐（或暖垫）托着，上面一条柔的副旋律。只用和弦里本来就有的五声音。返回立体声。"""
    cfg = EVE[stage]
    rng = np.random.default_rng(600 + list(STAGES).index(stage))
    total = ck.length + 2.0
    spb = ck.spb
    # 垫：根音 + 往上八度附近的两个和弦音，开放排列，暖但不糊
    pads = [[], [], []]
    for b, beats, name in chords():
        if not ck.has(b):
            continue
        root = CHORD[name][0]
        pcs = safe_pcs(name)
        ups = [m for m in range(root + 12, root + 24) if (m - KEY) % 12 in pcs]
        voice = [root, ups[0], next((m for m in ups if m - ups[0] >= 3), ups[-1])]
        ag = _arc(b, 0.8)
        for i, m in enumerate(voice):
            pads[i].append((ck.t(b), beats * spb, m, (0.5, 0.62, 0.55)[i] * ag))
    out = np.zeros((sec(total), 2))
    for i, ln in enumerate(pads):
        y = inst.ensemble_line(ln, total, cfg["pad"], seed=610 + i, level=0.5, voices=3, spread=9.0)
        out += to_stereo(y, (0.0, -0.35, 0.35)[i]) * (0.45, 0.34, 0.32)[i]
    # 副旋律
    line = _thin(EVE_LINE) if cfg.get("sparse") else EVE_LINE
    h_line = humanize(line, seed=630 + list(STAGES).index(stage), timing_ms=11.0,
                      vel_var=0.05, beats=BEATS, bpm=60.0 / spb)
    feels = _feel(line, rng)
    seq = []
    for (hb, dur, deg, o, h_vel), ((orig_b, _, _, _), dv, dt) in zip(h_line, feels):
        if not ck.has(orig_b):
            continue
        t = 0.0 if (ck.lo == 0.0 and orig_b <= 1e-6) else max(0.0, ck.t(hb) + dt * 0.8)
        vel = float(np.clip((0.62 + 0.55 * dv) * h_vel * _reunion_swell(orig_b) * _arc(orig_b, 0.6), 0.4, 0.9))
        seq.append((t, dur * spb, P(deg, o + cfg["oct"]), vel))
    if cfg["lead"] == "harmonica":
        lead = inst.sustained_line(seq, total, "harmonica", seed=630, level=0.5)
    else:
        lead = inst.sustained_line(seq, total, cfg["lead"], seed=630, level=0.55)
    if cfg["far"] > 0:  # 远处的：高频先没了
        lead = lp(lead, 5000 - 5000 * cfg["far"], 4)
    out += to_stereo(lead, 0.12) * 0.9
    out = hp(out, 45)
    return peak(out, 260, 0.9, -2.0)


# ------------------------------------------------------------ 成品 ----

def _space(x, stage: str, seed: int, extra_wet: float = 0.0):
    cfg = STAGES[stage]
    predelay, damp, width = HALL_CFG[stage]
    # 同一阶段复用缓存厅堂脉冲，按 extra_wet 调节声部纵深，湿声单独高通避免低频浑浊
    wet = float(np.clip(cfg["wet"] + extra_wet, 0.0, 0.85))
    return _hall_pad(x, decay=cfg["rt"], predelay=predelay, damp=damp, wet=wet, width=width, low_cut=160.0)


def _narrow(x, width: float):
    """收窄立体声：side 乘 width。垫在后面的层不用那么宽，给两条旋律让出左右，也省一点码率。"""
    mid, side = (x[:, 0] + x[:, 1]) * 0.5, (x[:, 0] - x[:, 1]) * 0.5 * width
    return np.stack([mid + side, mid - side], axis=1)


def arrange(stage: str, bpm: float | None = None, bars=(0, BARS), lines=None, extra: bool = False) -> dict:
    """渲染一个阶段的分轨（带混响，未折回循环）。lines 可以替换两条旋律（做默契乐句用）。
    extra=True 时连 B 曲和早上 / 傍晚两层一起做（循环用）；默认只做原来那四条（一生那一页用）。"""
    cfg = STAGES[stage]
    ck = Clock(bpm or cfg["bpm"], bars)

    def melody(qline, mline, seed):
        q = voice_q(stage, ck, qline, seed=11 + seed).buf.mean(axis=1)
        m = voice_m(stage, ck, mline, seed=seed)
        if cfg["q"][0] == "egtr":
            q = echo(q, 0.75 * ck.spb, 0.4, 0.22, 2600, 3).mean(axis=1)
        if cfg["m"][0] == "lead":
            m = echo(m, 0.75 * ck.spb, 0.4, 0.2, 2400, 3).mean(axis=1)
        if stage in MEL_DIP:
            m = peak(m, 210, 0.8, MEL_DIP[stage])
        return _space(to_stereo(q, PAN_Q), stage, 5, 0.04), _space(to_stereo(m, PAN_M), stage, 9, 0.04)

    qa, ma = melody(None if lines is None else lines[0], None if lines is None else lines[1], 0)
    b = bed(stage, ck).buf
    if BED_DIP[stage]:
        b = peak(b, 250, 0.9, BED_DIP[stage])
    stems = {
        "bed": _space(b, stage, 3),
        "qing": qa,
        "mei": ma,
        "he": _space(voice_he(ck, HE_MODEL.get(stage, "pad"), stage) * 0.55, stage, 13, 0.08),
    }
    if extra:
        qb, mb = melody(*B_LINES[stage], 100)
        stems["qing_b"], stems["mei_b"] = qb, mb
        stems["morn"] = _narrow(_space(morn(stage, ck).buf, stage, 19, 0.12), 0.6)
        # 傍晚那层 8 kHz 以上本来就没东西，剩下的混响噪声切掉（暖，也省码率）
        stems["eve"] = _narrow(lp(_space(eve(stage, ck), stage, 23, 0.06 + 0.2 * EVE[stage]["far"]), 8000, 4), 0.5)
    return dict(stems=stems, length=ck.length, spb=ck.spb)


def stage_loops(stage: str) -> dict:
    """可循环的八条分轨 + 元数据。全部用同一个增益：四条原分轨全开时落在目标响度上，
    新加的四条按 BALANCE 相对伴奏摆好。同一阶段每条的采样数完全相同。"""
    a = arrange(stage, extra=True)
    n = sec(a["length"])
    stems = {k: loop_wrap(a["stems"][k], n) for k in STEM_KEYS}
    if stage == "teen":  # 磁带的抖晃，全部一起抖
        stems = {k: warp(v, 4.0, (29, 263), a["length"]) for k, v in stems.items()}
    # 极克制的磁带/电子管微暖母带染色（80 ms 环绕预热保证循环接缝零跳变）
    drive = WARM_DRIVE[stage]
    stems = {k: _warm_loop(v, drive) for k, v in stems.items()}
    # 平衡：两条旋律各比伴奏响一点，「合」垫在最底下。按各轨自己出声的部分量响度。
    rel = dict(BALANCE, **STAGE_BALANCE.get(stage, {}))
    base = lufs(np.concatenate([stems["bed"], stems["bed"]]))
    for k in STEM_KEYS[1:]:
        stems[k] = stems[k] * db(base + rel[k] - rel["bed"] - lufs(np.concatenate([stems[k], stems[k]])))
    full = stems["bed"] + stems["qing"] + stems["mei"] + stems["he"]
    g = db(TARGET_LUFS - lufs(np.concatenate([full, full])))
    # 峰值按最满的组合算（A 或 B 曲 + 两层全开），哪种组合都不削波
    worst = max(peak_db(stems["bed"] + stems[q] + stems[m] + stems["he"] + stems["morn"] + stems["eve"])
                for q, m in (("qing", "mei"), ("qing_b", "mei_b")))
    over = worst + 20 * np.log10(g) + 2.0
    if over > 0:
        g *= db(-over)
    stems = {k: v * g for k, v in stems.items()}
    if len({len(v) for v in stems.values()}) != 1:  # 差一个采样都会越放越错位
        raise ValueError("%s 的分轨不一样长：%s" % (stage, {k: len(v) for k, v in stems.items()}))
    return dict(stems=stems, length=n / 44100.0, bpm=STAGES[stage]["bpm"], bar=4 * a["spb"])


# ---- 默契乐句：不循环的小段，叠在配乐上面 ----

CALL_Q = [(0, 1, 3, 0), (1, 1, 5, 0), (2, 2, 6, 0)]            # 小皮球——
CALL_M = [(0, 1, 5, 0), (1, 1, 3, 0), (2, 2, 2, 0)]            # 架脚踢——
RUN_UP = [(0, .5, 3, 0), (.5, .5, 5, 0), (1, .5, 6, 0), (1.5, .5, 1, 1)]
RUN_DOWN = [(0, .5, 6, 0), (.5, .5, 5, 0), (1, .5, 3, 0), (1.5, .5, 2, 0)]


def _shift(line, beats):
    return [(b + beats, d, deg, o) for b, d, deg, o in line]


def stinger(stage: str, kind: str) -> np.ndarray:
    cfg = STAGES[stage]
    bpm = min(cfg["bpm"], 88)  # 快的阶段也别抢
    ck = Clock(bpm, (0, 3))
    spb = ck.spb
    if kind == "call_qing":
        q = voice_q(stage, ck, CALL_Q).buf
        return level(trim(_space(to_stereo(q.mean(axis=1), PAN_Q), stage, 5, 0.06)), TARGET_LUFS + 2, -3)
    if kind == "call_mei":
        m = voice_m(stage, ck, CALL_M)
        return level(trim(_space(to_stereo(m, PAN_M), stage, 9, 0.06)), TARGET_LUFS + 2, -3)
    mx = Mix(ck.length + 1.0)
    if kind == "resonance":
        # 青往上，梅接着往下，落在同一个音上；底下把和弦托开
        q = voice_q(stage, ck, RUN_UP + [(4, 4, 1, 0)]).buf.mean(axis=1)
        m = voice_m(stage, ck, _shift(RUN_DOWN, 2) + [(4, 4, 1, 0)])
        mx.add(q, 0, 1.0, PAN_Q)
        mx.add(m, 0, 1.0, PAN_M)
        t0 = ck.t(4)
        for j, mm in enumerate([50, 57, 64, 66, 69, 74, 78]):
            mx.add(inst.kalimba(mm, 1.0, 0.55), t0 + j * 0.07, 0.4, pan=-0.4 + 0.13 * j)
        mx.add(inst.music_box(P(1, 2), 1.0, 0.5), t0 + 0.55, 0.3, pan=0.2)
        mx.add(inst.music_box(P(5, 2), 1.0, 0.45), t0 + 0.75, 0.28, pan=-0.2)
        pad = inst.ensemble_line([(t0, 3.5 * spb, 62, 0.7), ], ck.length + 1.0, "pad", 81) + \
            inst.ensemble_line([(t0, 3.5 * spb, 66, 0.6)], ck.length + 1.0, "pad", 82) + \
            inst.ensemble_line([(t0, 3.5 * spb, 57, 0.6)], ck.length + 1.0, "pad", 83)
        mx.add(pad, 0, 0.5)
        mx.add(inst.bass(38, 3.0 * spb, 0.7), t0, 0.6)
    elif kind == "mismatch":
        # 两个人同时开口，梅晚了十六分之一拍（套印没对准），一个往上走一个往下走，最后隔着九度各停各的；
        # 低音从底下垫一个 G，把这点别扭接住，不让话掉地上
        q = voice_q(stage, ck, RUN_UP + [(2.0, 4.5, 2, 1)]).buf.mean(axis=1)
        m = voice_m(stage, ck, _shift(RUN_DOWN[:3], 0.25) + [(1.75, 4.75, 1, 0)])
        mx.add(q, 0, 1.0, PAN_Q)
        mx.add(m, 0, 1.0, PAN_M)
        mx.add(inst.woodblock(0.6, 0.9, 3), ck.t(2.25), 0.5, pan=0.1)
        t0 = ck.t(3.5)
        mx.add(inst.bass(43, 3.0 * spb, 0.7), t0, 0.7)
        pad = inst.ensemble_line([(t0, 3.0 * spb, 59, 0.6)], ck.length + 1.0, "pad", 84) + \
            inst.ensemble_line([(t0, 3.0 * spb, 66, 0.5)], ck.length + 1.0, "pad", 85)
        mx.add(pad, 0, 0.45)
    y = _space(mx.buf, stage, 17, 0.06)
    return level(trim(y), TARGET_LUFS + 3, -2)


# ---- 标题、投胎、一生 ----

# 标题底下那层慢 lo-fi R&B 各件相对八音盒多响（LU，按各自出声的部分量）
TITLE_MIX = {"he": -9.0, "keys": -5.0, "drums": -10.0, "bass": -11.0, "vinyl": -26.0}


def _at_lufs(x: np.ndarray, rel: float, ref: float) -> np.ndarray:
    return x * db(ref + rel - lufs(np.concatenate([x, x])))


def title_loop() -> dict:
    """标题：八音盒一个人把两个人的话都说了。慢，像回忆。
    11-18 起底下垫了一层慢的 lo-fi R&B：电钢按大九、小九（慢慢地左右颤），软底鼓、靠后的军鼓、很轻的踩镲、
    暖贝斯、唱片的沙沙声。头四小节只有八音盒和电钢，第 5 小节鼓和贝斯进来，最后四小节鼓撤掉，
    循环回去又只剩八音盒一个人。"""
    ck = Clock(76)
    spb = ck.spb
    mx = Mix(ck.length + 2)
    rng = np.random.default_rng(5)
    hq = humanize(Q_FULL, seed=501, timing_ms=11.0, vel_var=0.06, beats=BEATS, bpm=76.0)
    for (hb, dur, deg, o, hv), (orig_b, _, _, _) in zip(hq, Q_FULL):
        t = 0.0 if orig_b <= 1e-6 else max(0.0, ck.t(hb) + abs(_jit(rng, 0.006)))
        vel = round(float(np.clip(0.8 * hv * _reunion_swell(orig_b), 0.42, 0.98)), 2)
        mx.add(inst.music_box(P(deg, o + 1), dur * spb, vel), t, 0.5, pan=-0.2)
    hm = humanize(M_FULL, seed=502, timing_ms=11.5, vel_var=0.06, beats=BEATS, bpm=76.0)
    for (hb, dur, deg, o, hv), (orig_b, _, _, _) in zip(hm, M_FULL):
        if orig_b >= 60:
            continue
        t = max(0.0, ck.t(hb) + abs(_jit(rng, 0.006)))
        vel = round(float(np.clip(0.6 * hv * _reunion_swell(orig_b), 0.34, 0.90)), 2)
        mx.add(inst.music_box(P(deg, o), dur * spb, vel), t, 0.42, pan=0.2)
    for b, beats, name in chords():
        root, tones, _ = CHORD[name]
        mx.add(inst.music_box(root + 24, beats * spb, 0.5), ck.t(b), 0.22)
    he = voice_he(ck)
    # 电钢：一个和弦按两下，长的那下压在拍上，短的那下在第三拍后半拍
    rh = Mix(ck.length + 1.0)
    for b, beats, name in chords():
        c = voicing(name, b, b + beats)
        hits = [(0.0, beats - 0.35)] if beats < 4 else [(0.0, 2.3), (2.5, 1.3)]
        for off, d in hits:
            v = round(0.42 + float(rng.uniform(-0.04, 0.04)), 2)
            for j, m in enumerate(c):
                rh.add(inst.epiano(m, d * spb, v), ck.t(b + off) + j * 0.01 + abs(_jit(rng, 0.006)), 0.5)
    keys = inst.rhodes_trem(rh.mono(), 0.5 / spb, 0.22)  # 两拍一个来回，比青年那把慢
    # 鼓：第 5~12 小节。八分音符的后半拍晚一点（lo-fi 的懒），军鼓再往后靠
    dr, kicks = Mix(ck.length + 1.0), []

    def sw8(beat):
        return beat + (0.07 if abs(beat % 1.0 - 0.5) < 1e-6 else 0.0)

    for bar in range(4, 12):
        b0 = bar * 4
        for beat in ((0, 2.5) if bar % 2 == 0 else (0, 1.5, 2.5)):
            t = max(0.0, ck.t(sw8(b0 + beat)) + _jit(rng, 0.004))
            dr.add(inst.rnb_kick(0.7 if beat == 0 else 0.55), t, 1.0)
            kicks.append((t, 0.7))
        for beat in (1, 3):
            dr.add(inst.rnb_snare(0.6, bar * 2 + beat + 300), ck.t(b0 + beat + 0.04) + _jit(rng, 0.004), 0.9, pan=-0.05)
        for i in range(8):
            v = (0.45 if i % 2 == 0 else 0.3) * float(rng.uniform(0.85, 1.1))
            dr.add(inst.rnb_hat(v, bar * 8 + i + 300), ck.t(sw8(b0 + i * 0.5)) + _jit(rng, 0.003), 1.0, pan=0.25)
    drums = lp(dr.buf, 6500, 2)  # 像从唱片里放出来的，顶上收一点
    # 贝斯：第 5~16 小节，根音落地，第三拍后半拍带一下五度
    bs = Mix(ck.length + 1.0)
    for b, beats, name in chords():
        if b < 16:
            continue
        root = CHORD[name][0]
        bs.add(inst.rbass(root, min(1.6, beats - 0.2) * spb, 0.7), ck.t(b), 1.0)
        if beats >= 4:
            fifth = 45 if name == "D/F#" else root + 7  # D/F# 的五度是 A，不是 F# 上面的 C#
            bs.add(inst.rbass(fifth, 0.9 * spb, 0.5, -2), ck.t(sw8(b + 2.5)), 1.0)
    nv, xf = sec(ck.length), sec(1.0)  # 多生成一秒，首尾交叉淡化，接缝处沙沙声不断
    vinyl = np.zeros(nv + xf)
    pops = rng.integers(0, len(vinyl), int((ck.length + 1.0) * 7))
    vinyl[pops] = rng.uniform(-1, 1, len(pops)) * rng.uniform(0.2, 1.0, len(pops)) ** 3
    vinyl = lp(hp(vinyl, 900), 6000) + lp(colored(len(vinyl), rng, -1.0), 3500) * db(-30)
    ramp = np.sin(np.linspace(0.0, np.pi / 2, xf))
    vinyl = np.concatenate([vinyl[:xf] * ramp + vinyl[nv:] * ramp[::-1], vinyl[xf:nv]])

    box = _hall_pad(mx.buf, decay=2.2, predelay=0.022, damp=4400.0, wet=0.30, width=1.05, low_cut=160.0)
    n = sec(ck.length)
    ref = lufs(np.concatenate([loop_wrap(box, n)] * 2))
    parts = {
        "he": _hall_pad(he, decay=2.2, predelay=0.022, damp=4400.0, wet=0.34, width=1.05, low_cut=160.0),
        "keys": _hall_pad(duck(keys, kicks, ck.length, 2.0, 0.5 * spb), decay=2.0, predelay=0.020, damp=4500.0,
                          wet=0.22, width=1.0, low_cut=160.0),
        "drums": _hall_pad(drums, decay=1.2, predelay=0.014, damp=4000.0, wet=0.12, width=0.85, low_cut=200.0),
        "bass": to_stereo(duck(bs.mono(), kicks, ck.length, 1.5, 0.35 * spb)),
        "vinyl": to_stereo(vinyl),
    }
    out = loop_wrap(box, n)
    for k, x in parts.items():
        out = out + _at_lufs(loop_wrap(x, n), TITLE_MIX[k], ref)
    out = _warm_loop(out, 0.16)
    return dict(audio=level(out, -23.0, -3), length=ck.length)


def roll_loop() -> dict:
    """投胎：悬着的八小节，没有旋律，等一个结果。"""
    ck = Clock(92, (0, 8))
    mx = Mix(ck.length + 1)
    rng = np.random.default_rng(9)
    prog = ["Dadd9", "Dadd9", "Gmaj7", "Gmaj7", "Bm7", "Bm7", "A7sus4", "A7sus4"]
    raw_hits = []
    for bar, name in enumerate(prog):
        root, tones, he = CHORD[name]
        c = [_pick(v, set(), False) for v in COLOR[name]]  # 没有旋律，色彩音全按：D6/9、Gmaj9、Bm9、A9sus4
        pat = [c[0], c[2], c[3], c[2], c[1], c[2], c[3], c[1]]
        for i in range(8):
            if rng.uniform() < 0.12 and i % 2 == 1:
                continue
            base_v = 0.5 + 0.12 * (i % 4 == 0)
            raw_hits.append((bar * 4 + i * 0.5, 0.4, pat[i], 0, base_v, i))
        mx.add(inst.bass(root, 3.5 * ck.spb, 0.55), ck.t(bar * 4), 0.5)
        mx.add(inst.shaker(0.4, bar), ck.t(bar * 4 + 1), 0.4, pan=0.3)
        mx.add(inst.shaker(0.4, bar + 30), ck.t(bar * 4 + 3), 0.4, pan=0.3)
        if bar % 2 == 0:
            mx.add(inst.music_box(tones[2] + 24, 1.0, 0.5), ck.t(bar * 4 + 2.5), 0.22, pan=-0.3)
    for hb, dur_b, m, _, vel, i in humanize(raw_hits, seed=901, timing_ms=8.0, vel_var=0.05, beats=32.0, bpm=92.0):
        mx.add(inst.kalimba(m, dur_b, round(float(np.clip(vel, 0.3, 0.85)), 2)), ck.t(hb), 0.5,
               pan=0.25 * np.sin(i * 1.3))
    n = sec(ck.length)
    y = loop_wrap(_hall_pad(mx.buf, decay=1.6, predelay=0.016, damp=4800.0, wet=0.25, width=1.0, low_cut=160.0), n)
    y = _warm_loop(y, 0.12)
    return dict(audio=level(y, -22.0, -3), length=ck.length)


ENDING_SECONDS = 61.135


def ending() -> dict:
    """一生：同一个主题从头到尾走一遍，每四小节老一个阶段，最后八音盒一个人收尾。不循环。"""
    bpm = 74
    order = [("child", (0, 4)), ("teen", (4, 8)), ("young", (8, 12)), ("middle", (12, 14)), ("old", (14, 16))]
    spb = 60.0 / bpm
    mx = Mix(16 * 4 * spb + 12)
    for stage, bars in order:
        a = arrange(stage, bpm, bars)
        g = {"child": 0.0, "teen": 2.0, "young": 0.0, "middle": 3.0, "old": 3.0}[stage]
        for k, v in a["stems"].items():
            w = 1.0 if k != "he" else (0.5 if bars[0] >= 8 else 0.0)
            mx.add(v, bars[0] * 4 * spb, db(g) * w)
    # 最后那个合音之后，八音盒把「小皮球」再说一遍，越说越慢
    t = 16 * 4 * spb + 1.2
    coda = Mix(9)
    for i, (deg, gap) in enumerate([(3, 0.0), (5, 1.0), (6, 2.25)]):
        coda.add(inst.music_box(P(deg, 1), 2.0, 0.7 - 0.08 * i), gap, 0.5)
    mx.add(_hall_pad(coda.buf, decay=2.8, predelay=0.024, damp=4400.0, wet=0.34, width=1.05, low_cut=150.0), t)
    # 一生回放的时间表（client/scripts/ui/life_replay_timeline.gd 的 LENGTH）认这个长度：换乐器、改混响都不许变
    y = trim(mx.buf, -62, 1.5)[:sec(ENDING_SECONDS)]
    y = np.concatenate([y, np.zeros((sec(ENDING_SECONDS) - len(y), 2))])
    y = warmth(y, drive=0.16)
    return dict(audio=level(y, -20.0, -2), length=len(y) / 44100.0)
