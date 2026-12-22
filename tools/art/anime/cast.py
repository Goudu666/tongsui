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
                 face=dict(cheek=1.09, jaw=1.13, chin_side=1.13, chin=1.12, long=-8.0, eye_w=1.06, eye_h=1.10, eye_low=1.12, iris=1.10, tilt=4, eye_y=-2, nose_y=2.5, nose_z=-3.5, mouth_y=2.5, mouth_w=.86, ear=.55, brow_y=0), mole=(52, -19)),
        qing=dict(tall=1.14, heads=5.1, skin="#FAE1D0", blush=.80, lip="#D98E80", rest=dict(mouthSmileLeft=.40, mouthSmileRight=.20),
                  face=dict(cheek=1.08, jaw=1.12, chin_side=1.12, chin=1.10, long=-11, eye_w=1.04, eye_h=1.20, eye_low=1.12, iris=1.08, tilt=1, eye_y=-3, nose_y=3.5, nose_z=-6, mouth_y=5, mouth_w=.62, ear=.55, brow_y=1)),
        pen=dict(thick=.86, lash=.7, brow=.72, wing=False, tips=False), him=dict(wing=None, thick=.72, lash=0, brow=.62), calm=(38, 74)),
    "teen": dict(
        mei=dict(tall=1.52, heads=6.5, blush=.80, lip="#E07C78", face=dict(cheek=1.03, jaw=1.0, chin_side=.95, chin=.94, long=-2.0, eye_w=1.07, eye_h=1.02, eye_low=1.02, iris=1.0, nose_z=-2.0, mouth_w=.95)),
        qing=dict(tall=1.55, heads=6.5, blush=.35, face=dict(cheek=1.0, jaw=.96, chin_side=.92, chin=.92, long=-3.5, eye_w=1.03, eye_h=1.02, eye_low=.98, iris=.99, tilt=2, nose_z=-3.0, nose_y=2, mouth_y=2.5, mouth_w=.68)),
        pen=dict(thick=.94, lash=.85, brow=.85, wing=False), him=dict(wing=None, thick=.90, lash=0), calm=(20, 34)),
    "middle": dict(
        mei=dict(tall=1.64, heads=7.35, skin="#F3D6C5", lip="#C8625F", blush=.35, lines=dict(laugh=.30, laugh_long=.62, bag=.26), rest=dict(mouthSmileLeft=.22, mouthSmileRight=.22),
                 face=dict(cheek=.985, jaw=.965, chin_side=.95, chin=.96, long=4.5, eye_w=.99, eye_h=.70, eye_low=.78, iris=.80, tilt=4, nose_z=0, nose_y=-1.5, mouth_y=0, mouth_w=1.10, brow_y=.5)),
        qing=dict(tall=1.74, heads=7.35, skin="#E9C6AF", shade="#BC7B69", blush=.0, lip="#B77468", rest=dict(mouthSmileLeft=.34, mouthSmileRight=.22), lines=dict(laugh=.42, laugh_long=.72, bag=.36, frown=.28),
                  face=dict(cheek=.99, jaw=1.03, chin_side=1.06, chin=1.10, long=7.0, eye_w=.96, eye_h=.60, eye_low=.70, iris=.74, tilt=1, nose_z=0, nose_y=0, mouth_y=1, mouth_w=.80, brow_y=0)),
        pen=dict(thick=.86, lash=.65, brow=1.05, wing=False), him=dict(wing=None, thick=.80, lash=0, brow=1.18), calm=(34, 40)),
    "old": dict(
        mei=dict(tall=1.55, heads=6.9, skin="#EACBB8", shade="#BE8273", lip="#B9706A", blush=.45, hair="#8E8683", brow="#8F827E", lines=dict(laugh=.62, laugh_long=1.0, bag=.50, crow=.50, fore=.32, jowl=.30), rest=dict(mouthSmileLeft=.30, mouthSmileRight=.30),
                 face=dict(cheek=1.0, jaw=1.03, chin_side=1.0, chin=.98, long=1.5, eye_w=.97, eye_h=.62, eye_low=.72, iris=.78, tilt=-1, droop=2.2, nose_z=.5, nose_y=-3, mouth_y=-.5, mouth_w=1.06, brow_y=.5, ear=.70)),
        qing=dict(tall=1.64, heads=6.95, skin="#E0B99F", shade="#AE705F", blush=.10, lip="#A9695F", hair="#9A9796", brow="#8B8784", rest=dict(mouthSmileLeft=.40, mouthSmileRight=.32), lines=dict(laugh=.70, laugh_long=1.0, bag=.58, crow=.52, fore=.45, jowl=.36, frown=.34),
                  face=dict(cheek=.98, jaw=1.06, chin_side=1.09, chin=1.12, long=6.5, eye_w=.94, eye_h=.50, eye_low=.62, iris=.68, tilt=-2, droop=2.4, nose_z=.5, nose_y=-1, mouth_y=.5, mouth_w=.80, brow_y=-1, ear=.66)),
        pen=dict(thick=.66, lash=.0, brow=1.0, wing=False, tips=False), him=dict(wing=None, thick=.62, brow=1.15), calm=(40, 56)),
}
for _s, _a in STAGES.items():
    for _w in "mei", "qing":
        _y = CAST[_w + "_young"]
        _c = deep(_y, _a[_w])
        _c.update(body="%s_%s" % (_w, _s), figure={}, ink=pen(_y["ink"], **{**_a["pen"], **(_a["him"] if _w == "qing" else {})}, calm=_a["calm"][_w == "qing"]))
        CAST["%s_%s" % (_w, _s)] = _c


# 街坊：借主角那一档岁数的脸，换脸型、肤色、眉眼。画得比主角省：眼睛小一圈、颜色是平常的深棕，不抢主角的戏
FOLK = {
    "man": ("qing", "middle", dict(tall=1.70, skin="#F2D2BC", shade="#C3806E", hair="#26242A", lines=dict(laugh=.22, laugh_long=.55, bag=.18, frown=0), form=.8, lips=.6, rest=dict(mouthSmileLeft=.44, mouthSmileRight=.44),
                                   face=dict(jaw=1.0, chin=1.04, chin_side=1.0, long=3.5, eye_h=.76, eye_low=.80, iris=.84, tilt=0, nose_y=1, nose_z=0, mouth_w=.92)), dict(brow=.92, calm=74)),
    "worker": ("qing", "middle", dict(tall=1.70, skin="#E3B697", shade="#AE6E58", hair="#201E22", lines=dict(laugh=.34, laugh_long=.75, bag=.22), form=1.0, lips=.6, stubble=.50, rest=dict(mouthSmileLeft=.58, mouthSmileRight=.58),
                                      face=dict(cheek=1.02, jaw=1.08, chin_side=1.12, chin=1.18, long=4.0, eye_h=.72, eye_low=.76, iris=.82, tilt=1, nose_z=.5, mouth_w=1.02)), dict(brow=1.25, calm=70)),
    "uncle": ("qing", "old", dict(tall=1.66, skin="#EBC4A6", shade="#B97A64", hair="#4A4646", brow="#3E3A3A", lines=dict(laugh=.48, laugh_long=.8, bag=.34, crow=.40, fore=.18, jowl=.18, frown=0), form=.8, lips=.6, stubble=.34, blush=.35, rest=dict(mouthSmileLeft=.62, mouthSmileRight=.62),
                                 face=dict(cheek=1.05, jaw=1.14, chin_side=1.18, chin=1.18, long=2.0, eye_h=.68, eye_low=.72, iris=.78, tilt=-2, nose_z=1.0, mouth_w=1.0)), dict(brow=1.10, calm=68)),
    "grandpa": ("qing", "old", dict(tall=1.60, skin="#EBCBB2", shade="#BC8470", hair="#C4C0BC", brow="#A8A3A0", form=.9, lips=.55, stubble=.30, beard="#B8B4B0", blush=.30, lines=dict(laugh=.55, laugh_long=.9, bag=.42, crow=.45, fore=.34, jowl=.26, frown=0), rest=dict(mouthSmileLeft=.6, mouthSmileRight=.6),
                                   face=dict(cheek=.96, jaw=.99, chin_side=1.02, chin=1.04, long=6.0, eye_h=.60, eye_low=.66, iris=.76, tilt=-4, nose_z=1.0)), dict(brow=1.45, calm=88)),
    "woman": ("mei", "middle", dict(tall=1.60, skin="#F9DECE", hair="#2E2224", brow="#4A3532", lines=dict(laugh=.12, laugh_long=.5, bag=.10), form=.45, blush=.5, mole=None,
                                   face=dict(cheek=1.02, jaw=1.0, chin_side=.97, chin=.96, long=1.5, eye_h=.88, eye_low=.90, iris=.90, tilt=3)), dict(lash=.8, wing=True)),
    "aunt": ("mei", "middle", dict(tall=1.58, skin="#F3D2BA", shade="#C98C78", hair="#3A2C2A", brow="#4E3B36", lines=dict(laugh=.34, laugh_long=.75, bag=.24, crow=.25), form=.6, blush=.7, mole=None, rest=dict(mouthSmileLeft=.6, mouthSmileRight=.6),
                                  face=dict(cheek=1.08, jaw=1.12, chin_side=1.12, chin=1.10, long=0, eye_h=.80, eye_low=.82, iris=.86, tilt=0, nose_z=.5)), {}),
    "granny": ("mei", "old", dict(tall=1.50, skin="#F0D0BA", shade="#C48A78", hair="#B4AEAA", brow="#A09894", form=.6, blush=.6, mole=None, lines=dict(laugh=.50, laugh_long=.9, bag=.38, crow=.45, fore=.22, jowl=.22), rest=dict(mouthSmileLeft=.65, mouthSmileRight=.65),
                                 face=dict(cheek=1.05, jaw=1.10, chin_side=1.08, chin=1.04, long=-1.0, eye_h=.64, eye_low=.70, iris=.80, tilt=-3)), {}),
    "boy": ("qing", "childhood", dict(tall=1.15, skin="#F6D6BC", shade="#D08C74", rest=dict(mouthSmileLeft=.55, mouthSmileRight=.55), face=dict(eye_h=1.08, eye_low=1.05, iris=1.02, ear=.72, mouth_w=.80)), dict(calm=130)),
    "girl": ("mei", "childhood", dict(tall=1.12, skin="#FBE0D0", hair="#2A2024", brow="#4A3532", mole=None, rest=dict(mouthSmileLeft=.5, mouthSmileRight=.5), face=dict(eye_h=1.02, eye_low=1.04, iris=1.02, tilt=2)), {}),
}
for _n, (_w, _s, _d, _p) in FOLK.items():
    _y, _a = CAST[_w + "_young"], STAGES[_s]
    _c = deep(CAST["%s_%s" % (_w, _s)], dict(_d, iris=("#180C0B", "#6B3A28", "#D08C5C")))
    _k = {**_a["pen"], **(_a["him"] if _w == "qing" else {}), "calm": _a["calm"][_w == "qing"], **_p}
    _i = pen(_y["ink"], **_k)
    _i["brow"].pop("gap", None)                       # 断眉只有小满有
    _c.update(body="folk_" + _n, ink=_i)
    CAST["folk_" + _n] = _c
