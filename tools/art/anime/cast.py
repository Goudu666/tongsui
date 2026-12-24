"""日漫脸的人。face 里的长度是毫米、角度是度、倍数是倍数，意思见 head.py 的 Face；ink 是眼线睫毛眉的笔触，坐标见 ink.py。"""
CAST = {
    # 阿蘅：短圆的鹅蛋脸收到一个小尖颏，圆而上挑的猫眼、开扇双眼皮、睫毛成撮；弯细眉，唇有颜色，左眼下一颗泪痣
    "mei_young": dict(base="girl", locks="girl2", body="mei_young", tall=1.66, heads=7.25, skin="#FBE4D8", shade="#D98F86", hair="#38242A", lip="#DB6A70", blush=.60, mole=(54, -16.5),
                      rest=dict(mouthSmileLeft=.24, mouthSmileRight=.24), iris=("#34101F", "#A03A50", "#F6B48E"), brow="#5A3B3E",
                      figure=dict(shoulder=.17, chest=.10, neck=.18, hands=.16, legs=.13, waist=.12, feet=.08),
                      face=dict(cheek=1.0, jaw=.955, chin_side=.90, chin=.90, long=.5, tilt=6, eye_w=1.07, eye_h=.93, eye_low=.95, iris=.95, eye_y=0, nose_y=-1, nose_z=-1.0, mouth_y=.5, mouth_w=1.05, ear=.56),
                      ink=dict(at=[22, 90, 200, 310, 385, 404], thick=[4, 20, 36, 46, 47, 40],
                               wing=[([(330, 22), (400, 24), (440, 42), (476, 76)], [44, 42, 20, .2])],
                               tips=[(346, 402, 84, 24), (292, 334, 72, 18), (236, 262, 58, 13), (120, 100, 42, 10)],
                               fold=[([(66, 40), (150, 62), (260, 74), (360, 76), (424, 82)], [.4, 4.0, 4.6, 4.4, .3])],
                               low=[([(215, 1), (300, 2.5), (380, 1), (410, -5)], [.3, 5.5, 8, 7])], low_tips=[(322, 336, 24, 7), (358, 380, 28, 8), (286, 292, 17, 5)],
                               lash=[(400, 470, 62, 17), (362, 418, 74, 16), (318, 356, 72, 14), (270, 292, 62, 11), (222, 230, 50, 9), (120, 104, 34, 7)],
                               brow=dict(path=[(64, 214), (130, 192), (230, 172), (300, 178), (372, 208)], w=[20, 30, 27, 17, .3], hair=[([(56, 198), (84, 180), (120, 174)], [.3, 9, 2]), ([(54, 230), (80, 224), (110, 208)], [.3, 9, 5])]))),
    # 小满：长而利落的脸、下颌有角，内双的凤眼窄长，浓眉压着眼，左眉断一道
    "qing_young": dict(base="boy", locks="boy", body="qing_young", tall=1.76, heads=7.25, skin="#F7DCCB", shade="#CE8878", hair="#20242F", lip="#CC8478", blush=.12,
                       rest=dict(mouthSmileLeft=.26, mouthSmileRight=.10), iris=("#0E1F2B", "#2C6F80", "#A6E2D6"), brow="#1C1F29",
                       figure=dict(shoulder=.17, chest=.12, neck=.16, hands=.16, legs=.09, waist=.06, feet=.16),
                       face=dict(cheek=.975, jaw=.925, chin_side=.86, chin=.84, long=1.0, tilt=3, eye_w=1.02, eye_h=.90, eye_low=.88, iris=.93, eye_y=0, nose_y=1.0, nose_z=-1.5, mouth_y=1.5, mouth_w=.74, ear=.52),
                       ink=dict(at=[16, 90, 200, 310, 392, 408], thick=[4, 19, 28, 34, 34, 24],
                                wing=[([(340, 14), (408, 12), (450, 20), (488, 40)], [30, 27, 14, .2])],
                                tips=[(362, 414, 56, 16)],
                                fold=[([(110, 40), (230, 52), (330, 54), (440, 48)], [.3, 3.8, 4.6, .3])],
                                low=[([(230, 1), (320, 2), (392, 0), (416, -6)], [.3, 4.5, 6.5, 5])], low_tips=[],
                                lash=[(396, 452, 36, 11), (350, 392, 40, 10)],
                                brow=dict(path=[(60, 218), (116, 203), (220, 182), (312, 172), (410, 202)], w=[24, 34, 31, 21, .3], hair=[([(50, 200), (78, 186), (124, 178)], [.3, 9, 3]), ([(48, 232), (72, 229), (106, 218)], [.3, 8, 5])],
                                          gap=[([(300, 222), (326, 128)], [8, 6])]))),
}


def deep(a, b):
    """b 盖在 a 上；嵌套的字典一层层盖，别的整个换。"""
    out = dict(a)
    for k, v in b.items():
        out[k] = deep(a[k], v) if isinstance(v, dict) and isinstance(a.get(k), dict) else v
    return out


def pen(c, thick=1, lash=1, brow=1, wing=True, tips=True, calm=0):
    """眼线、睫毛、眉整个加重减轻：小孩没有眼线的尾巴，老人的睫毛稀了。calm 是眉头抬高几格，压着眼的眉就松开了。"""
    c = dict(c, thick=[x * thick for x in c["thick"]], lash=[(x, t, h * lash, w * lash) for x, t, h, w in c["lash"]] if lash else [])
    if wing is None:
        c["wing"] = []
    elif not wing:
        c["wing"] = [([(x, y * .45) for x, y in q], [x * .55 for x in w]) for q, w in c["wing"]]
    if not tips:
        c["tips"], c["low_tips"] = [], []
    up = lambda q: [(x, y - calm * max(0, 1 - x / 240)) for x, y in q]
    b = c["brow"]
    c["brow"] = dict(b, path=up(b["path"]), w=[x * brow for x in b["w"]], hair=[(up(q), [x * brow for x in w]) for q, w in b["hair"]])
    return c


# 别的岁数：认得出是同一个人（眼角的斜度、断眉、泪痣、发色都留着），改的是比例。小孩眼大脸短，大人眼窄脸长，老人眼尾往下带。him 是小满这一头和 pen 不一样的地方：男的不画睫毛
STAGES = {
    "childhood": dict(
        mei=dict(tall=1.12, heads=5.1, skin="#FDE6DA", blush=.95, lip="#E08A84", rest=dict(mouthSmileLeft=.34, mouthSmileRight=.34),
                 face=dict(cheek=1.09, jaw=1.13, chin_side=1.13, chin=1.12, long=-8.0, eye_w=1.06, eye_h=1.10, eye_low=1.12, iris=1.10, tilt=4, eye_y=-2, nose_y=2.5, nose_z=-3.5, mouth_y=2.5, mouth_w=.86, ear=.55, brow_y=0, contour=.5), mole=(52, -19)),
        qing=dict(tall=1.14, heads=5.1, skin="#FAE1D0", blush=.80, lip="#D98E80", rest=dict(mouthSmileLeft=.40, mouthSmileRight=.20),
                  face=dict(cheek=1.08, jaw=1.12, chin_side=1.12, chin=1.10, long=-11, eye_w=1.04, eye_h=1.20, eye_low=1.12, iris=1.08, tilt=1, eye_y=-3, nose_y=3.5, nose_z=-6, mouth_y=5, mouth_w=.62, ear=.55, brow_y=1, contour=.5)),
        pen=dict(thick=.86, lash=.7, brow=.72, wing=False, tips=False), him=dict(wing=None, thick=.72, lash=0, brow=.62), calm=(38, 74)),
    "teen": dict(
        mei=dict(tall=1.52, heads=6.5, blush=.80, lip="#E07C78", face=dict(cheek=1.03, jaw=1.0, chin_side=.95, chin=.94, long=-2.0, eye_w=1.07, eye_h=1.02, eye_low=1.02, iris=1.0, nose_z=-2.0, mouth_w=.95)),
        qing=dict(tall=1.55, heads=6.5, blush=.35, face=dict(cheek=1.0, jaw=.96, chin_side=.92, chin=.92, long=-3.5, eye_w=1.03, eye_h=1.02, eye_low=.98, iris=.99, tilt=2, nose_z=-3.0, nose_y=2, mouth_y=2.5, mouth_w=.68)),
        pen=dict(thick=.94, lash=.85, brow=.85, wing=False), him=dict(wing=None, thick=.90, lash=0), calm=(20, 48)),
    "middle": dict(
        mei=dict(tall=1.64, heads=7.35, skin="#F3D6C5", lip="#C8625F", blush=.35, lines=dict(laugh=.30, laugh_long=.62, bag=.26), rest=dict(mouthSmileLeft=.22, mouthSmileRight=.22),
                 face=dict(cheek=.985, jaw=.965, chin_side=.95, chin=.96, long=4.5, eye_w=.99, eye_h=.70, eye_low=.78, iris=.80, tilt=4, nose_z=0, nose_y=-1.5, mouth_y=0, mouth_w=1.10, brow_y=.5)),
        qing=dict(tall=1.74, heads=7.35, skin="#E9C6AF", shade="#BC7B69", blush=.0, lip="#B77468", rest=dict(mouthSmileLeft=.52, mouthSmileRight=.38), lines=dict(laugh=.26, laugh_long=.50, bag=.18, frown=0),
                  face=dict(cheek=.99, jaw=1.03, chin_side=1.06, chin=1.10, long=7.0, eye_w=.98, eye_h=.72, eye_low=.80, iris=.82, tilt=3, nose_z=0, nose_y=0, mouth_y=1, mouth_w=.80, brow_y=1)),
        pen=dict(thick=.86, lash=.65, brow=1.05, wing=False), him=dict(wing=None, thick=.80, lash=0, brow=1.10), calm=(34, 54)),
    "old": dict(
        mei=dict(tall=1.55, heads=6.9, nape=5, skin="#EACBB8", shade="#BE8273", lip="#B9706A", blush=.45, hair="#8E8683", brow="#8F827E", lines=dict(laugh=.62, laugh_long=1.0, bag=.50, crow=.50, fore=.32, jowl=.30), rest=dict(mouthSmileLeft=.30, mouthSmileRight=.30),
                 face=dict(cheek=1.0, jaw=1.03, chin_side=1.0, chin=.98, long=1.5, eye_w=.97, eye_h=.62, eye_low=.72, iris=.78, tilt=-1, droop=2.2, nose_z=.5, nose_y=-3, mouth_y=-.5, mouth_w=1.06, brow_y=.5, ear=.70)),
        qing=dict(tall=1.64, heads=6.95, skin="#E0B99F", shade="#AE705F", blush=.10, lip="#A9695F", hair="#9A9796", brow="#8B8784", rest=dict(mouthSmileLeft=.72, mouthSmileRight=.64, eyeHappyLeft=.22, eyeHappyRight=.22), lines=dict(laugh=.46, laugh_long=.80, bag=.34, crow=.60, fore=.24, jowl=.14, frown=0),
                  face=dict(cheek=.98, jaw=1.06, chin_side=1.09, chin=1.12, long=6.5, eye_w=.96, eye_h=.62, eye_low=.74, iris=.76, tilt=0, droop=1.6, nose_z=.5, nose_y=-1, mouth_y=.5, mouth_w=.80, brow_y=2, ear=.66)),
        pen=dict(thick=.66, lash=.0, brow=1.0, wing=False, tips=False), him=dict(wing=None, thick=.62, brow=1.0), calm=(40, 66)),
}
for _s, _a in STAGES.items():
    for _w in "mei", "qing":
        _y = CAST[_w + "_young"]
        _c = deep(_y, _a[_w])
        _c.update(body="%s_%s" % (_w, _s), figure={}, ink=pen(_y["ink"], **{**_a["pen"], **(_a["him"] if _w == "qing" else {})}, calm=_a["calm"][_w == "qing"]))
        CAST["%s_%s" % (_w, _s)] = _c


# 街坊：先定一个人是什么人，脸型、眼睛、鼻子、眉、嘴一起往那边推，全涂黑也认得出，凑近了也不是同一双眼睛。
# 画得比主角省：眼睛小、颜色平，不抢主角的戏。最后一格是眼线和眉的笔触：pen() 的几个数，加上 ink 直接换掉哪几笔（calm 对换掉的眉不起作用）
SMILE = lambda k: dict(mouthSmileLeft=k, mouthSmileRight=k)
SQUINT = lambda k: dict(eyeHappyLeft=k, eyeHappyRight=k)
FOLK = {
    # 上班族：瘦长脸，单眼皮往下耷，困困的；细眉
    "man": ("qing", "middle", dict(figure=dict(shoulder=.10, chest=.12, neck=.08, waist=.05), tall=1.70, skin="#F2D2BC", shade="#C3806E", hair="#26242A", lines=dict(laugh=.14, laugh_long=.45, bag=.46, frown=0), form=.75, lips=.55, rest=SMILE(.30), iris=("#14110F", "#4E3A30", "#A98468"),
                                   face=dict(cheek=.93, jaw=.90, chin_side=.88, chin=.92, long=8.0, temple=.97, eye_w=1.0, eye_h=.62, eye_low=.86, iris=.76, tilt=-5, eye_x=.5, nose_y=-1.5, nose_z=2.5, nose_w=.95, brow_z=1.0, mouth_w=.72, mouth_y=0)),
            dict(ink=dict(thick=[4, 13, 19, 22, 20, 12], wing=[], fold=[([(120, 34), (230, 44), (330, 46), (430, 36)], [.3, 3.4, 3.8, .3])],
                          brow=dict(path=[(78, 190), (140, 180), (230, 174), (320, 180), (404, 206)], w=[14, 22, 22, 15, .3], hair=[])))),
    # 师傅：方脸，宽下巴，浓平眉，眉骨压着一双细长眼，蒜头鼻，胡茬
    "worker": ("qing", "middle", dict(figure=dict(shoulder=-.07, chest=-.05, neck=-.10), tall=1.70, skin="#DCA988", shade="#A5624C", hair="#201E22", lines=dict(laugh=.40, laugh_long=.80, bag=.20, crow=.30), form=1.0, lips=.6, stubble=.55, rest=SMILE(.62), iris=("#100C0B", "#3E2A20", "#8C6246"),
                                      face=dict(cheek=1.05, jaw=1.20, chin_side=1.34, chin=1.40, long=3.0, temple=1.03, eye_w=.96, eye_h=.62, eye_low=.74, iris=.80, tilt=-3, eye_x=1.0, eye_y=-1, nose_y=-2.0, nose_z=1.0, nose_w=1.45, brow_z=3.0, apple=1.0, mouth_w=1.14, mouth_y=1, ear=.72)),
               dict(ink=dict(thick=[4, 18, 26, 28, 28, 18], wing=[], fold=[([(150, 34), (260, 40), (360, 40), (430, 32)], [.3, 3.6, 3.8, .3])],
                             brow=dict(path=[(56, 168), (120, 162), (220, 164), (320, 176), (420, 212)], w=[30, 48, 52, 42, 6], hair=[([(46, 158), (72, 144), (118, 140)], [.3, 10, 3])])))),
    # 大叔：圆脸，笑得眼睛只剩两道弯，大鼻头，双下巴
    "uncle": ("qing", "old", dict(figure=dict(belly=.066, shoulder=.02, neck=-.12), tall=1.66, skin="#EDC0A0", shade="#B87660", hair="#4A4646", brow="#38343A", lines=dict(laugh=.50, laugh_long=.75, bag=.22, crow=.50, fore=.22, frown=0), form=.55, lips=.6, stubble=.22, blush=.75, nose_red=.55, rest={**SMILE(.95), **SQUINT(.86)}, iris=("#100C0B", "#3E2A20", "#8C6246"),
                                 face=dict(cheek=1.16, jaw=1.30, chin_side=1.32, chin=1.24, long=-3.0, temple=1.02, eye_w=.90, eye_h=.66, eye_low=.70, iris=.66, tilt=-2, droop=1.0, eye_x=1.5, eye_y=-1, nose_y=-1.0, nose_z=1.0, nose_w=1.75, brow_z=1.5, apple=4.0, mouth_w=1.20, mouth_y=2, ear=.95)),
              dict(ink=dict(thick=[4, 20, 30, 32, 28, 16], wing=[([(340, 14), (404, 2), (448, -14)], [26, 20, .3])], fold=[],
                            brow=dict(path=[(84, 180), (150, 160), (240, 154), (330, 168), (400, 200)], w=[22, 38, 40, 28, 2], hair=[])))),
    # 老爷子：长脸凹腮，颧骨高，长寿眉往下垂，山羊胡
    "grandpa": ("qing", "old", dict(tall=1.60, skin="#EBCBB2", shade="#BC8470", hair="#C4C0BC", brow="#D9D4CE", form=1.15, lips=.5, blush=.30, lines=dict(laugh=.62, laugh_long=.9, bag=.55, crow=.52, fore=.42, jowl=.20, frown=0), rest={**SMILE(.55), **SQUINT(.30)}, iris=("#17130F", "#5A4634", "#B09070"),
                                   face=dict(cheek=.95, jaw=.88, chin_side=.90, chin=.98, long=9.0, temple=.98, eye_w=.94, eye_h=.54, eye_low=.62, iris=.70, tilt=-5, droop=3.0, nose_y=-4.0, nose_z=2.0, nose_w=1.2, brow_z=2.5, apple=1.5, mouth_w=.86, mouth_y=1, ear=.92)),
                dict(ink=dict(brow=dict(path=[(70, 176), (140, 166), (240, 164), (340, 182), (424, 226), (446, 250)], w=[26, 44, 46, 36, 20, .3], hair=[([(300, 176), (380, 206), (416, 246)], [6, 14, .3]), ([(60, 188), (84, 178), (124, 172)], [.3, 10, 3])])))),
    # 年轻女的：小圆脸，下垂眼，眉淡
    "woman": ("mei", "middle", dict(tall=1.60, skin="#FBE2D4", hair="#2E2224", brow="#6A4C44", lip="#D8636A", lines=dict(), form=.30, blush=.75, mole=None, rest=SMILE(.40), iris=("#2A1712", "#8A5A38", "#E8BE86"),
                                   face=dict(cheek=1.02, jaw=.97, chin_side=.92, chin=.92, long=-.5, eye_w=1.05, eye_h=.94, eye_low=1.0, iris=.98, tilt=-4, eye_y=-1, nose_y=1.0, nose_z=-1.5, nose_w=.92, mouth_w=.88, mouth_y=1)),
              dict(lash=.9, wing=True, ink=dict(wing=[([(330, 22), (400, 10), (440, 2), (470, -10)], [40, 34, 16, .2])], brow=dict(path=[(84, 196), (150, 186), (236, 180), (310, 186), (372, 208)], w=[12, 22, 22, 14, .3], hair=[])))),
    # 大姨：满月脸，细挑眉（纹过的），眼尾上挑，口红
    "aunt": ("mei", "middle", dict(figure=dict(belly=.022, waist=-.06, chest=-.04, neck=-.06), tall=1.58, skin="#F3CDB2", shade="#C98C78", hair="#3A2622", brow="#3A2A2A", lip="#C8202F", lip_k=1.0, lines=dict(laugh=.42, laugh_long=.80, bag=.22, crow=.25), form=.55, blush=.95, mole=(33, -47), rest=SMILE(.75), iris=("#160D0B", "#5A3222", "#C08056"),
                                  face=dict(cheek=1.17, jaw=1.22, chin_side=1.16, chin=1.04, long=-2.0, temple=1.02, eye_w=.98, eye_h=.74, eye_low=.74, iris=.80, tilt=8, eye_x=1.0, nose_y=-1.0, nose_z=.0, nose_w=1.30, apple=3.5, mouth_w=1.18, mouth_y=1)),
             dict(wing=True, lash=.9, ink=dict(brow=dict(path=[(76, 180), (140, 160), (230, 142), (310, 146), (396, 190)], w=[9, 17, 19, 14, .3], hair=[])))),
    # 老太太：小圆脸，眼睛笑成两道弯，嘴往里瘪
    "granny": ("mei", "old", dict(tall=1.50, skin="#F2D2BE", shade="#C48A78", hair="#B4AEAA", brow="#B4ACA6", form=.6, blush=.95, mole=None, lines=dict(laugh=.55, laugh_long=.85, bag=.30, crow=.62, fore=.30, jowl=.26), rest={**SMILE(.90), **SQUINT(.90)},
                                 face=dict(cheek=1.12, jaw=1.14, chin_side=1.02, chin=.92, long=-5.0, eye_w=.92, eye_h=.66, eye_low=.70, iris=.72, tilt=-4, droop=1.5, eye_x=.5, eye_y=-2, nose_y=-1.0, nose_z=.0, nose_w=1.35, apple=4.0, mouth_w=.82, mouth_y=1.5)),
               dict(thick=1.0, ink=dict(brow=dict(path=[(100, 176), (160, 164), (240, 162), (320, 180), (370, 206)], w=[10, 20, 22, 14, .3], hair=[])))),
    # 小胖子：腮帮子鼓着，粗短眉挑着，脸上一块创可贴
    "boy": ("qing", "childhood", dict(figure=dict(belly=.045), tall=1.15, skin="#F4CBAC", shade="#CC8468", blush=1.0, plaster=(44, -24, 18), rest=dict(mouthSmileLeft=.95, mouthSmileRight=.70), iris=("#160D0B", "#5E3420", "#CC8650"),
                                      face=dict(cheek=1.20, jaw=1.28, chin_side=1.20, chin=1.12, long=-12, eye_w=1.0, eye_h=1.14, eye_low=1.12, iris=1.06, tilt=-1, eye_x=1.0, ear=.95, nose_w=1.35, nose_z=-4, apple=3.0, mouth_w=.88, mouth_y=5)),
            dict(ink=dict(brow=dict(path=[(118, 138), (176, 128), (250, 132), (322, 156)], w=[22, 40, 38, 6], hair=[])))),
    # 小丫头：圆脸大眼，八字小短眉
    "girl": ("mei", "childhood", dict(tall=1.12, skin="#FCE2D3", hair="#2A2024", brow="#5A403A", mole=None, blush=1.0, rest=SMILE(.62), iris=("#1D0F18", "#6A3A5A", "#D898A8"),
                                      face=dict(cheek=1.14, jaw=1.18, chin_side=1.12, chin=1.04, long=-10, eye_w=1.04, eye_h=1.08, eye_low=1.12, iris=1.06, tilt=-2, nose_w=1.1, apple=2.0, mouth_w=.78, mouth_y=3)),
             dict(ink=dict(brow=dict(path=[(120, 158), (180, 154), (250, 162), (306, 182)], w=[10, 24, 22, .3], hair=[])))),
}
for _n, (_w, _s, _d, _p) in FOLK.items():
    _y, _a = CAST[_w + "_young"], STAGES[_s]
    _c = deep(CAST["%s_%s" % (_w, _s)], _d)
    for _q in "lines", "rest":                        # 借来的那张脸上的皱纹、嘴角不要，照自己写的来
        _c[_q] = _d.get(_q, {})
    _c["slope"] = 5 if _s == "childhood" else 10       # 肩往下溜一点
    _c["iris"] = _d.get("iris", ("#180C0B", "#6B3A28", "#D08C5C"))
    _p = dict(_p)
    _own = _p.pop("ink", {})
    _k = {**_a["pen"], **(_a["him"] if _w == "qing" else {}), "calm": _a["calm"][_w == "qing"], **_p}
    _i = pen(_y["ink"], **_k)
    _i["brow"].pop("gap", None)                       # 断眉只有小满有
    _i.update(_own)
    _c.update(body="folk_" + _n, ink=_i)
    CAST["folk_" + _n] = _c
# 青年小满：眉头抬一点，不说话的时候别像在生气（别的岁数是从原来那份推的，各有各的 calm）
CAST["qing_young"]["ink"] = pen(CAST["qing_young"]["ink"], calm=16)
