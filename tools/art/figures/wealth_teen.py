"""家境穿在身上，少年的：富贵一套、清贫一套，都是校服。大人的在 wealth.py，孩子的在 wealth_kids.py。

少年这几年天天穿校服，家境就藏在校服里：
- 富贵：私立学校的。象牙白小西装滚着边，金扣金徽，料子挺，两个人站一起是一对。
- 清贫：公立学校的运动服，哥姐传下来的。大一号，洗得发白，肘上膝上补过，裤脚放过一回；里头那件毛衣是家里织的，比校服鲜亮。
阿蘅每身有一点红，小满每身有一点青。"""
import numpy as np
from scipy.ndimage import gaussian_filter1d

import wardrobe as W
from wardrobe import Cloth, lerp, piece, seam, step, stitch
from wealth import creased, cuff_buttons, elbow, gold, knee, mend
from wealth_kids import _kid

BLAZER = dict(ease=lerp([0, .12, .3, .5, .62, .85, 1], [.004, .008, .018, .020, .019, .026, .034]), sleeve=lerp([0, .09, .18, .5, .85, 1], [.001, .003, .010, .013, .014, .014]))


def _necktie(K, k, slot="accent"):
    """领带：一只上宽下窄的结，底下一条越往下越宽的带子，压进驳头里头。"""
    b = W.ribbon(K, True, [(.5, .018), (.5, .345)], .056 * k, .0095 * k, n=60, m=9, soft=5)
    mid = b.mean(1, keepdims=True)
    b = mid + (b - mid) * np.linspace(.50, 1.1, len(b))[:, None, None]
    a = np.linspace(-np.pi, np.pi, 28, endpoint=False)
    ring = lambda y, w, d: np.stack([np.sign(np.sin(a)) * np.abs(np.sin(a)) ** .7 * w, np.full(len(a), y), np.sign(np.cos(a)) * np.abs(np.cos(a)) ** .7 * d - y * .25], 1)
    o = b[0].mean(0) + np.array([0, .006, .005]) * k
    knot = np.array([o + ring(y, w, d) * k for y, w, d in ((.016, .002, .002), (.016, .0165, .008), (.012, .0185, .0105), (0, .0165, .0115), (-.012, .0130, .0100), (-.016, .0115, .0070), (-.016, .002, .002))])
    return [piece("tie_0", b, False, slot, (2, 2), flip=False), piece("tie_1", knot, True, slot, (1, 1))]


def _piped(out, k, slot="accent"):
    """翻领、驳头的外沿滚一道边；脖子上那圈毛衣领不要，里头是衬衫。"""
    more = []
    for p in out:
        if p["name"] in ("collar", "lapel_0", "lapel_1"):
            more.append(piece("lapelpipe_" + p["name"][-1], W.piping(p["X"][-1], .0019 * k), True, slot, (2, 2), flat=True))
    return [p for p in out if p["name"] != "neckband"] + more


def _crest(c, side, down, k):
    """胸前口袋上的金徽：盾形，里头还是两个套着的圈（同岁）。"""
    return [dict(p, slot={"inner": "metal", "accent": "accent"}[p["slot"]], X=p["X"] + np.array([.0016, 0, .0062]) * k) for p in W.school_badge(c, side, down, k * 1.35)]


def _blazer(s, C, K, SL, SR, pipe="accent"):
    """小西装上的零碎：门襟、下摆、袖口滚边，三只贴兜，兜口也滚一道，金扣，金徽。"""
    k = s.H / 1.70
    c = Cloth(C, False)
    H = c.down[-1]
    out = [piece("hemband", W.ribbon(C, False, [(0, .985), (1, .985)], .0085 * k, .0036 * k, n=170), False, pipe, (3, 1), flip=False)]
    for a, (y, w, h, side) in enumerate(((.36, .074, .070, (.092,)), (.74, .108, .104, (.108, -.108)))):
        for j, sd in enumerate(side):
            out.append(piece("placket_pocket%d%d" % (a, j), W.patch(c, sd * k, y * H, w * k, h * k, .0040 * k, tilt=.04 * np.sign(sd), round_=.12), False, "trim", (1, 1), flip=False, relief=W.flap_relief))
            out.append(piece("placket_welt%d%d" % (a, j), W.patch(c, sd * k, y * H + .001 * k, w * k, .0095 * k, .0062 * k, tilt=.04 * np.sign(sd), round_=0), False, pipe, (1, 1), flip=False))
    out += _crest(c, .092 * k, .36 * H + .040 * k, k)
    for n, S in (("l", SL), ("r", SR)):
        out.append(piece("sleevecuff_" + n, gaussian_filter1d(W.cuff(S, .972, 1.0, .0030 * k), .8, axis=0), True, "inner", (2, 4)))
        out.append(piece("sleeveband_" + n, gaussian_filter1d(W.cuff(S, .930, .945, .0034 * k), .8, axis=0), True, pipe, (1, 4)))
    return out + gold(c, np.array([.60, .76]) * H, k, half=.044, r=.0118)


def _coat(**kw):
    return dict(dict(stuff="wool", hem=-.030, open=.3, shut=1, meet=True, lip=True, cap=.22, nip=.42, relief=lambda s, r, W_, H: seam(s - W_ * .5) + seam(s - W_ * .22) + seam(s - W_ * .78) + stitch(H - r - .008, s), arm=lambda s, r, W_, H: seam(s - W_ * .02)), **BLAZER, **kw)


LAP = dict(lap=dict(low=.44, neck=52, lapel=True), coll=dict(wide=.074, stand=.018, fall=.036, tip=.052, gorge=.78))


def boy_rich(body):
    """少年小满的富贵一身：私立中学的校服。象牙白双排扣小西装滚青边，金扣金徽，雪白衬衫，青缎领带，藏青长裤压着裤线，乐福鞋。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.70
        return W.shirt_collar(K, k, .032, .058)[:2] + _necktie(K, k) + _blazer(s, C, K, SL, SR)
    return _piped(_kid(body, False, dict(shoes="loafer", relief=creased, hem=-.012, ease=lerp([0, .15, .3, .55, .8, 1], [.005, .010, .015, .020, .022, .022])), _coat(), more, knit=dict(show=.55, ease=lerp([0, 1], [.004, .009])), **LAP), float(np.asarray(body["v"])[:, 1].max()) / 1.70)


def girl_rich(body):
    """少年阿蘅的富贵一身：同一所学校。象牙白双排扣小西装滚红边，金扣金徽，红缎大领结，红格子百褶裙，黑裤袜，系带短靴，马尾上一只红缎带。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.70
        p = K[int(.050 * len(K)), K.shape[1] // 2]
        out = W.shirt_collar(K, k, .032, .054)[:2] + [piece("collar_bow%d" % i, b, True, "accent", (1, 1)) for i, b in enumerate(W.bow(p + np.array([0, -.010, .024]) * k, (1, 0, 0), (0, 1, .12), .078 * k, tails=1.5))]
        at = W.head_at(s, 180, 45, .58)
        out += [piece("hairbow_%d" % i, q, True, "accent", (1, 1)) for i, q in enumerate(W.bow(at + np.array([0, .012, -.012]), (1, 0, 0), (0, .9, -.5), .100, tails=1.6))]
        return out + _blazer(s, C, K, SL, SR)
    return _piped(_kid(body, True, dict(kind="skirt", stuff="crepe", rise=.105, hem=1.0, flare=.20, pleats=22, deep=.022, keep=.08, shoes="boot"), _coat(), more, knit=dict(show=.55, ease=lerp([0, 1], [.004, .009])), **LAP), float(np.asarray(body["v"])[:, 1].max()) / 1.70)


# —————————————————————————— 清贫

def _track(s, C, K, SL, SR, zip_to=.30):
    """旧运动服上的零碎：拉链、斜插兜、挽起来的袖口。"""
    k = s.H / 1.70
    c = Cloth(C, False)
    out = [piece("zip_%d" % i, W.ribbon(C, False, [(u, zip_to), (u, .985)], .008 * k, .002), False, "metal", (4, 2), flip=False, relief=lambda s_, r, W_, H: .0014 * W.bump((r / .0042) % 1 - .5, .4)) for i, u in enumerate((.004, .996))]
    out += W.school_badge(c, .098 * k, .190 * k, k)
    for j, sd in enumerate((.112, -.112)):
        out.append(piece("placket_pocket%d" % j, W.patch(c, sd * k, .66 * c.down[-1], .013 * k, .130 * k, .0034 * k, tilt=.42 * np.sign(sd), round_=.06), False, "trim", (1, 1), flip=False))
    rib = lambda s_, r_, W_, H_: .0012 * W.bump((s_ / .0060) % 1 - .5, .5)
    for n, S in (("l", SL), ("r", SR)):
        for i, (a, b, o) in enumerate(((.815, .920, .0080), (.850, .950, .0140))):
            out.append(piece("sleevecuff%d_%s" % (i, n), gaussian_filter1d(W.cuff(S, a, b, o * k), .8, axis=0), True, "trim", (2, 5), relief=rib))
    return out


def _stripes():
    """肩上、袖子和裤腿外侧的道子；裤脚放出来那截颜色深，道子到那儿就断了。"""
    side = lambda u, a, b: [("paper", a, b, u - .035, u + .035), ("accent", a, b, u + .050, u + .072)]
    leg = lambda u: side(u, 0, .915) + [("socks", .915, .925, 0, 1), ("ink", .925, 1, 0, 1)]
    return dict(coat=[(c, a, b, u, v) for c, a, b in (("paper", .285, .385), ("accent", .395, .415)) for u, v in ((0, .172), (.318, .682), (.828, 1))],
                sleeve_l=side(.75, .10, .80), sleeve_r=side(.25, .10, .80), leg_l=leg(.75), leg_r=leg(.25))


def _tracksuit(body, girl, more, shoes, low, knit, paint=None):
    hem = lambda s, r, W_, H: .0016 * step(.036 - (H - r), .002) + .0008 * (H - r < .036) * W.bump((s / .0065) % 1 - .5, .5)
    return _kid(body, girl, dict(shoes=shoes, hem=-.026, relief=lambda s, r, W_, H: seam(s - W_ * .02), ease=lerp([0, .15, .3, .55, .8, 1], [.008, .018, .030, .044, .047, .043])),
                dict(stuff="wool", hem=-.085, open=.3, lip=True, cap=.26, relief=lambda s, r, W_, H: seam(s - W_ * .27) + seam(s - W_ * .73) + hem(s, r, W_, H), arm=lambda s, r, W_, H: seam(s - W_ * .02),
                     ease=lerp([0, .12, .3, .5, .85, 1], [.008, .016, .040, .056, .064, .044]), sleeve=lerp([0, .09, .18, .5, .85, 1], [.003, .009, .024, .032, .034, .028])), more,
                dict(_stripes(), **(paint or {})), knit=knit, lap=dict(low=low, neck=46, lapel=False), coll=dict(wide=.03, stand=.024, fall=.042, tip=.054, gorge=.45, notch=.004, soft=True))


def boy_poor(body):
    """少年小满的穷人家一身：表哥传下来的运动服，大一号，洗得发灰，肘上膝上补着靛蓝布，袖子挽两道，裤脚放过；里头是青白条的旧海魂衫，解放鞋。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.70
        out = _track(s, C, K, SL, SR) + [elbow(SL, "l", .080 * k, .110 * k), elbow(SR, "r", .080 * k, .110 * k)]
        return out + [knee(s, "l", .112 * k, .130 * k, "leather", .050 * k, .05), dict(knee(s, "r", .085 * k, .080 * k, "extra", .010 * k, -.06), name="legpatch2_r")]
    return _tracksuit(body, False, more, "sneaker", .30, dict(ease=lerp([0, 1], [.006, .012])),
                      dict(knit=[("accent", a, a + .016, 0, 1) for a in np.arange(.085, .60, .042)]))


def girl_poor(body):
    """少年阿蘅的穷人家一身：表姐传下来的运动服，大一号，胳膊肘补的是红花布；里头一件妈妈织的红毛衣，高领；裤脚放过，黑布鞋，马尾扎红毛线。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.70
        out = _track(s, C, K, SL, SR, .34) + [elbow(SL, "l", .082 * k, .112 * k), elbow(SR, "r", .082 * k, .112 * k)]
        W_ = np.linalg.norm(np.diff(C[int(.74 * len(C))], axis=0), axis=1).sum()
        out.append(dict(mend(C, False, .12 * W_, .80 * Cloth(C, False).down[-1], .062 * k, .054 * k, "leather", .10), name="placket_mend0"))
        at = W.head_at(s, 180, 45, .58)
        out += [piece("hairbow_%d" % i, q, True, "stripe", (1, 1)) for i, q in enumerate(W.bow(at + np.array([0, .012, -.012]), (1, 0, 0), (0, .9, -.5), .054, tails=1.3))]
        return out + [knee(s, "l", .110 * k, .120 * k, "leather", .045 * k, .06)]
    return _tracksuit(body, True, more, "cloth", .34, dict(dip=.020, roll=.046, ease=lerp([0, .3, .6, .95, 1], [.005, .007, .009, .012, .010])))
