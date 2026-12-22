"""每个人的脸和身子的参数。名字都是底模形变的名字（MakeHuman 的叫法），旁边注了它对应的解剖说法。"""
YOUNG = {
    "mei_young": dict(sex="female", age="young", height=1.66, weight="averageweight", muscle=0.45, slim=0.6, ideal=.3, figure=dict(shoulder=.10, chest=.10, head=1.125, neck=.10, hands=.08), iris_r=.0097, clean=1, canon=dict(lobe=9, jaw=.95, jaws=8, back=.45, zyg=127.5, w_sub=.945, w_sto=.885, w_chin=.775, w_tip=.56, sub=44, sto=60, chin=87.5, alar=26.5, mouth=.84, lip=.86, eye_w=36.5, ic=29.5, eye_h=1.48, nose_z=2.4, mouth_z=-2.4, chin_z=2.4, ball=1.95, out=-1.8), skin="#F4D3C4", iris=("#120A08", "#4A2C1C"), lips="#D9777A", brow_color="#3A2219", brow=dict(gap=.0182, arch=.0003, tail=.0065, thick=.0044, count=520, len=.0060, w=.00026, under=.55), face={
        "head/head-oval": .6, "head/head-scale-horiz-decr": .45, "head/head-scale-vert-decr": .2, "unit/eyeBlinkLeft": .05, "unit/eyeBlinkRight": .05, "unit/mouthSmileLeft": .14, "unit/mouthSmileRight": .14,
        # 眼裂：高度、外眦上扬、眼距；上睑沟由 eyefold 管
        "eyes/*-eye-scale-incr": .35, "eyes/*-eye-height2-incr": .12, "eyes/*-eye-height1-incr": .1, "eyes/*-eye-height3-incr": .2, "eyes/*-eye-corner2-up": .5, "eyes/*-eye-bag-decr": .1, "eyebrows/eyebrows-trans-backward": .45,
        # 鼻根、鼻背、鼻翼、鼻尖
        "nose/nose-width1-decr": .35, "nose/nose-width2-decr": .6, "nose/nose-width3-decr": .9, "nose/nose-point-width-decr": .7, "nose/nose-greek-incr": .12, "nose/nose-scale-vert-decr": .3, "nose/nose-point-up": .25, "nose/nose-flaring-decr": .5, "nose/nose-volume-decr": .2, 
        # 丘比特弓、唇珠、口角
        "mouth/mouth-scale-horiz-decr": .45, "mouth/mouth-scale-vert-decr": .35, "mouth/mouth-cupidsbow-incr": .5, "mouth/mouth-angles-up": .4, "mouth/mouth-trans-up": .25, "mouth/mouth-upperlip-middle-down": .15,
        # 下颌角、颏点
        "chin/chin-width-decr": .6, "chin/chin-bones-decr": .45, "chin/chin-prominent-incr": .3, "chin/chin-height-decr": .3, "cheek/*-cheek-volume-incr": .0, "head/head-round": .15, "cheek/*-cheek-bones-decr": .2,
        "neck/neck-scale-horiz-decr": .3, "neck/measure-neck-height-decr": .4, "ears/*-ear-scale-decr": .3, "ears/*-ear-wing-decr": .5}),
    "qing_young": dict(sex="male", age="young", height=1.76, weight="averageweight", muscle=0.35, slim=0.75, ideal=.1, figure=dict(shoulder=.10, chest=.10, head=1.12, neck=.10, hands=.08), iris_r=.0094, clean=1, canon=dict(jaw=.95, jaws=5, back=.5, zyg=129.5, w_sub=.94, w_sto=.865, w_chin=.755, w_tip=.60, sub=47.5, sto=65, chin=96, alar=27, mouth=.84, lip=.95, eye_w=36, ic=30.5, eye_h=1.68, nose_z=1.6, mouth_z=-4.0, chin_z=1.8, ball=1.92, out=-1.8), skin="#EAC3AA", iris=("#0E0807", "#3E2518"), lips="#C27A72", brow_color="#1E1311", brow=dict(gap=.0178, arch=.0010, tail=.0070, thick=.0056, count=760, len=.0070, w=.00030, under=.7), face={
        "head/head-oval": .35, "head/head-scale-horiz-decr": .35, "head/head-scale-vert-decr": .15, "unit/eyeBlinkLeft": .04, "unit/eyeBlinkRight": .04, "unit/mouthSmileLeft": .13, "unit/mouthSmileRight": .13,
        "eyes/*-eye-scale-incr": .3, "eyes/*-eye-height2-incr": .1, "eyes/*-eye-height1-incr": .1, "eyes/*-eye-corner2-up": .35, "eyes/*-eye-bag-decr": .2,
        "nose/nose-width1-decr": .3, "nose/nose-width2-decr": .5, "nose/nose-width3-decr": .8, "nose/nose-point-width-decr": .55, "nose/nose-greek-incr": .15, "nose/nose-flaring-decr": .4, "nose/nose-scale-vert-decr": .15,
        "mouth/mouth-cupidsbow-incr": .4, "mouth/mouth-scale-horiz-decr": .25, "mouth/mouth-scale-vert-decr": .3, "mouth/mouth-upperlip-height-decr": .25, "mouth/mouth-angles-up": .3, "mouth/mouth-trans-up": .12, "mouth/mouth-upperlip-middle-down": .15,
        "chin/chin-width-decr": .3, "chin/chin-bones-decr": .1, "chin/chin-prominent-incr": .45, "chin/chin-height-decr": .15, "cheek/*-cheek-volume-decr": .3,
        "eyebrows/eyebrows-trans-down": .15, "eyebrows/eyebrows-trans-backward": .55, "ears/*-ear-wing-decr": .5, "ears/*-ear-scale-decr": .15}),
}

# 同一个人的另外四个岁数：脸型的底子不变（YOUNG 里那些形变照旧，乘 keep），比例按那个岁数的真人改，再添上那个岁数才有的东西。
# canon 里是毫米：颧宽、眼到鼻下、眼到口裂、眼到颏、鼻翼宽、睑裂宽、内眦间距。小孩的下半张脸短，老人的上唇长、口裂和颏靠近。
KID = {"head/head-age-decr": .2, "cheek/*-cheek-volume-incr": .35, "nose/nose-greek-incr": -.35, "nose/nose-point-up": .35, "chin/chin-prominent-incr": -.25}
AGES = {
    "childhood": dict(age=("child", "young", .0), minor=True, keep=.55, weight="averageweight", slim=.0, lines=0, hold=.6, blush=.9, brow=(.72, .8, .9), iris_r=.0086, clean=.9, figure=dict(shoulder=.10, chest=.04, head=1.15, neck=.20, hands=.04), face=KID,
                      mei=dict(height=1.12, blink=.04, canon=dict(lobe=8, jaw=.95, jaws=6, back=.5, zyg=119, w_sub=.97, w_sto=.92, w_chin=.82, w_tip=.62, sub=34.5, sto=47.5, chin=71, alar=23.5, mouth=.82, lip=.78, eye_w=32.5, ic=28, eye_h=1.6, ball=1.80, out=-.6)),
                      qing=dict(height=1.14, blink=.04, canon=dict(lobe=6, jaw=.95, jaws=5, back=.5, zyg=121, w_sub=.97, w_sto=.92, w_chin=.82, w_tip=.63, sub=35, sto=48.5, chin=73, alar=24.5, mouth=.84, lip=.84, eye_w=32, ic=28.5, eye_h=1.55, ball=1.80, out=-.6))),
    "teen": dict(age=("child", "young", .62), minor=True, keep=.85, weight="averageweight", slim=.35, lines=0, hold=.85, blush=.85, brow=(.88, .9, .95), iris_r=.0088, clean=.9, face={"cheek/*-cheek-volume-incr": .12, "nose/nose-greek-incr": -.12},
                 mei=dict(height=1.52, blink=.05, canon=dict(zyg=125, w_sub=.94, w_sto=.87, w_chin=.77, w_tip=.58, sub=42, sto=58, chin=86, alar=26.5, mouth=.88, lip=.82, lobe=8, jaw=.95, jaws=6, back=.5, eye_w=34.5, ic=29.5, eye_h=1.5, ball=1.85, out=-.6)),
                 qing=dict(height=1.55, blink=.05, canon=dict(zyg=127, w_sub=.94, w_sto=.86, w_chin=.765, w_tip=.60, sub=44, sto=61, chin=92, alar=28, mouth=.88, lip=.92, jaw=.95, jaws=5, back=.5, eye_w=34, ic=30.5, eye_h=1.6, ball=1.85, out=-.6))),
    "middle": dict(age=("young", "old", .42), keep=.8, weight="averageweight", slim=.1, lines=.40, hold=.75, blush=.7, brow=(1, .95, 1), iris_r=.0078, clean=.6, face={"eyes/*-eye-corner2-up": -.25, "ears/*-ear-lobe-decr": .4, "eyes/*-eye-bag-incr": .25, "mouth/mouth-laugh-lines-in": .3},
                   mei=dict(height=1.64, blink=.08, canon=dict(zyg=136, w_sub=.94, w_sto=.83, w_chin=.69, w_tip=.54, sub=47, sto=65, chin=97, alar=29.5, mouth=.94, lip=.84, lobe=7, jaw=.95, jaws=5, back=.5, eye_w=33.5, ic=31, eye_h=1.55, nose_z=1.5, ball=1.85, out=-.6)),
                   qing=dict(height=1.74, blink=.08, canon=dict(zyg=141, w_sub=.945, w_sto=.835, w_chin=.70, w_tip=.57, sub=51, sto=71, chin=109, alar=31.5, mouth=.94, lip=.90, jaw=.95, jaws=4, back=.5, eye_w=33.5, ic=32, eye_h=1.6, nose_z=1, ball=1.85, out=-.6))),
    "old": dict(age=("young", "old", .92), keep=.6, weight="averageweight", slim=.25, lines=.9, hold=.30, blush=.6, brow=(1, .7, 1.05), iris_r=.0074, clean=.4, face={"eyes/*-eye-corner2-up": -.55, "eyes/*-eye-bag-incr": .5, "mouth/mouth-laugh-lines-in": .6, "cheek/*-cheek-volume-decr": .25, "ears/*-ear-lobe-incr": .15},
                mei=dict(height=1.55, blink=.12, brow_color="#77706C", canon=dict(zyg=135, w_sub=.94, w_sto=.84, w_chin=.72, w_tip=.57, sub=48, sto=67, chin=95, alar=34, mouth=1.02, lip=.64, eye_w=32, ic=31, eye_h=1.75, ball=1.82, out=-.4)),
                qing=dict(height=1.64, blink=.12, brow_color="#8A8582", canon=dict(zyg=140, w_sub=.94, w_sto=.84, w_chin=.72, w_tip=.59, sub=52, sto=73, chin=108, alar=38, mouth=1.04, lip=.66, eye_w=32, ic=32, eye_h=1.8, ball=1.82, out=-.4))),
}
TONE = {"childhood": ("#F6D6C8", "#EFCBB5"), "teen": ("#F4D3C5", "#EBC5AE"), "middle": ("#E9C6B2", "#DBB196"), "old": ("#E0BBA4", "#D2A88D")}
LIPS = {"childhood": ("#DE8C8A", "#D08E86"), "teen": ("#DB8180", "#C6827A"), "middle": ("#C4706E", "#AE7268"), "old": ("#B47A74", "#A3736A")}


def _aged(who, stage):
    y, a = YOUNG[who + "_young"], AGES[stage]
    b = a[who]
    c = {k: a[k] for k in ("age", "weight", "slim", "lines", "blush", "iris_r")}
    c["ideal"], c["figure"] = y["ideal"], dict(y["figure"], **a.get("figure", {}))
    c["clean"] = a.get("clean", 0)
    c.update(sex=y["sex"], muscle=y["muscle"], minor=a.get("minor", False), iris=y["iris"], height=b["height"])
    c["canon"] = {"ball": 1.72, "hold": a.get("hold", 1), **b["canon"]}
    c["skin"], c["lips"] = TONE[stage][who == "qing"], LIPS[stage][who == "qing"]
    f = {k: w * a["keep"] for k, w in y["face"].items() if not k.startswith("unit/")}
    for k, w in a["face"].items():
        f[k] = f.get(k, 0) + w
    for q in "Left", "Right":
        f["unit/eyeBlink" + q], f["unit/mouthSmile" + q] = b.get("blink", .13 if who == "qing" else .16), .14
    c["face"] = f
    wide, thick, long_ = a["brow"]
    c["brow"] = dict(y["brow"], thick=y["brow"]["thick"] * wide, count=int(y["brow"]["count"] * thick), len=y["brow"]["len"] * long_, gap=y["brow"]["gap"] * (.92 if a.get("minor") else 1))
    if "brow_color" in b or "brow_color" in y:
        c["brow_color"] = b.get("brow_color", y.get("brow_color"))
    return c


CAST = dict(YOUNG, **{"%s_%s" % (w, s): _aged(w, s) for s in AGES for w in ("mei", "qing")})


# 街坊：借主角那一档岁数的比例，换一副脸型、胖瘦、肤色。canon 里写的是在那一档上加减几毫米；face 是另加的形变。
FOLK = {
    "man": ("qing", "middle", dict(age=("young", "old", .16), height=1.70, weight="averageweight", slim=.2, lines=.16, skin="#E0B898", canon=dict(zyg=2, alar=1, chin=-2, eye_w=-1.5, eye_h=-.05), face={"head/head-square": .35, "nose/nose-width3-incr": .4, "nose/nose-hump-incr": .25, "eyebrows/eyebrows-trans-down": .2})),
    "worker": ("qing", "middle", dict(age=("young", "old", .22), height=1.70, weight="averageweight", slim=0, muscle=1.0, lines=.28, skin="#CF9C78", canon=dict(zyg=4, alar=2, eye_w=-1, w_sto=.03, w_chin=.02), face={"head/head-square": .6, "chin/chin-width-incr": .4, "cheek/*-cheek-bones-incr": .4, "nose/nose-flaring-incr": .3})),
    "uncle": ("qing", "old", dict(age=("young", "old", .58), height=1.66, weight="maxweight", slim=0, fat=.45, lines=.55, skin="#D9A988", brow_color="#4A4442", canon=dict(zyg=5, w_sto=.03, w_chin=.05, sub=-1, eye_h=-.02), face={"head/head-fat-incr": .55, "neck/neck-double-incr": .5, "nose/nose-width3-incr": .5, "nose/nose-volume-incr": .3})),
    "grandpa": ("qing", "old", dict(height=1.60, slim=.6, lines=1.0, skin="#D8AE90", brow_color="#B9B4B0", canon=dict(zyg=-3, chin=2, alar=-1), face={"head/head-rectangular": .4, "cheek/*-cheek-volume-decr": .5, "nose/nose-hump-incr": .4, "eyebrows/eyebrows-trans-down": .3})),
    "woman": ("mei", "middle", dict(age=("young", "old", .10), height=1.60, slim=.35, lines=.08, blush=.8, skin="#EFCDB9", lips="#CC7674", canon=dict(zyg=-1, sub=-1, sto=-2, chin=-5, alar=-1, eye_w=0, ic=1, eye_h=.03), face={"head/head-round": .4, "nose/nose-point-up": .2, "eyes/*-eye-corner2-down": .3})),
    "aunt": ("mei", "middle", dict(age=("young", "old", .52), height=1.58, weight="maxweight", slim=0, fat=.38, lines=.45, skin="#E6BFA4", canon=dict(zyg=4, w_sto=.03, w_chin=.04, alar=2, chin=-2, eye_w=-1), face={"head/head-round": .5, "head/head-fat-incr": .4, "neck/neck-double-incr": .4, "nose/nose-width3-incr": .4})),
    "granny": ("mei", "old", dict(height=1.50, slim=.1, lines=1.0, skin="#E0B79C", brow_color="#A8A09C", canon=dict(zyg=2, chin=-4, alar=1), face={"head/head-round": .6, "mouth/mouth-angles-up": .4, "nose/nose-width3-incr": .3})),
    "boy": ("qing", "childhood", dict(height=1.15, skin="#E9BE9E", canon=dict(zyg=2, alar=1, eye_w=-1.5, ic=1), face={"head/head-round": .5, "ears/*-ear-wing-incr": .6, "nose/nose-width3-incr": .4})),
    "girl": ("mei", "childhood", dict(height=1.12, skin="#F0CDB8", canon=dict(zyg=1, eye_w=-1, ic=1.5, alar=1), face={"head/head-round": .6, "eyes/*-eye-corner2-down": .3})),
}


def _folk(name):
    who, stage, d = FOLK[name]
    c = _aged(who, stage)
    c.update({k: w for k, w in d.items() if k not in ("canon", "face")})
    c["canon"] = {k: w + d["canon"].get(k, 0) for k, w in c["canon"].items()}
    c["face"] = dict(c["face"])
    for k, w in d["face"].items():
        c["face"][k] = c["face"].get(k, 0) + w
    c["level"] = 0                                    # 街上的人离得远，头少细分一层
    return c


CAST.update({"folk_" + n: _folk(n) for n in FOLK})
