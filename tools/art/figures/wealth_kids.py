"""家境穿在身上，孩子的（三到十二岁）：富贵一套、清贫一套，春秋、夏、冬各一身。大人的在 wealth.py。

投胎揭晓那一屏，两个三四岁的孩子各站在自己家门口，靠这几身一眼分出谁家富。
富贵的是逢年过节照相馆里的样子：小西装、领结、丝绒裙、毛领。清贫的是大人衣服改小的、兄姐穿剩的：大一号，袖子挽着，补丁是挑过花色的。
阿蘅每身有一点红，小满每身有一点青。"""
import numpy as np
from scipy.ndimage import gaussian_filter, gaussian_filter1d

import drape as D
import seasons as Y
import wardrobe as W
from drape import unit
from wardrobe import Cloth, lerp, piece, seam, step, stitch
from wealth import _sash, beret, creased, elbow, furry, gold, knee, let_down, mend, necklace, pearls, plush, sunhat, _spin


def _kid(body, girl, pants, coat, more, paint=None, knit=None, lap=None, coll=None):
    """孩子的长袖一身，尺寸照一米七的人写，自己缩。"""
    k = float(np.asarray(body["v"])[:, 1].max()) / 1.70
    q = lambda f: (lambda v: f(v) * k)
    coat = dict(coat, hem=coat["hem"] * k, ease=q(coat["ease"]), sleeve=q(coat["sleeve"]))
    if coat.get("puff"):
        coat["puff"] = (coat["puff"][0] * k, coat["puff"][1] * k)
    if pants.get("kind") != "skirt":
        pants = dict(W.TROUSERS, **dict(dict(rise=.10 * k, hem=-.018, cut=.97, sink=.008, relief=W.jean_relief, ease=lerp([0, .15, .3, .55, .8, 1], [.008, .018, .030, .040, .042, .038])), **pants))
        pants["ease"] = q(pants["ease"])
    knit = dict(dict(hem=.04, dip=W.NECK, show=.20, ease=lerp([0, 1], [.006, .012])), **(knit or {}))
    knit = dict(knit, hem=knit["hem"] * k, ease=q(knit["ease"]))
    return W._suit(body, girl, pants, knit, coat, lap, coll, ("inner",), more, paint)


def _collar(K, k, fall=.060, tip=.064, low=.060):
    """里头衬衫的领子翻在外面。返回 (领子, 领边那条线)。"""
    hull = D.Hull([W.shell(K, True)])
    c, _, _ = W.turn(np.roll(K, K.shape[1] // 2, axis=1), hull, low, wide=.02, stand=.008 * k, fall=fall * k, tip=tip * k, gorge=.97, notch=.004, soft=True)
    for _ in range(3):  # 孩子肩窄领子大，后背那半截会陷进衣服里，整片再浮起来一点
        f, n = hull.near(c.reshape(-1, 3))
        f, n = f.reshape(c.shape), n.reshape(c.shape)
        up = np.maximum(.0042 * k - ((c - f) * n).sum(-1), 0) * np.clip(np.arange(len(c)) / 5, 0, 1)[:, None]
        c = c + n * gaussian_filter(up, 1.0, mode="nearest")[..., None]
    return piece("shirtcollar", c, False, "inner", (2, 3), relief=W.edge_relief), W.afloat(c[-1], hull, .0036 * k)


def _tie(K, k, slot="accent", size=.062, out_=.020):
    """领口正中一只领结。"""
    p = K[int(.035 * len(K)), K.shape[1] // 2]
    return [piece("collar_bow%d" % i, b, True, slot, (1, 1)) for i, b in enumerate(W.bow(p + np.array([0, -.004, out_]) * k, (1, 0, 0), (0, 1, .15), size * k))]


def _bows(s, size=.058, slot="accent"):
    """羊角辫上的蝴蝶结，大小自己定。"""
    out = []
    for sg in (1, -1):
        at = W.head_at(s, 112 * sg, 27, .36)
        o = unit((at - s.b["skull"][0]) * [1, .3, 1])
        x = unit(np.cross([0, 1.0, 0], o))
        out += [piece("hairbow%d_%d" % (sg, i), q, True, slot, (1, 1)) for i, q in enumerate(W.bow(at + o * .008 + np.array([0, .014, 0]), x + np.array([0, .25, 0]), (0, 1, 0), size))]
    return out


def ushanka(s, slot="leather", lining="extra"):
    """雷锋帽：棉帽壳，前头翻上去一块毛，两边的护耳放下来盖住耳朵。"""
    c, R = s.b["skull"]
    a = np.linspace(-np.pi, np.pi, 72, endpoint=False)
    q = np.array([(1.50, .52), (1.51, .80), (1.51, 1.10), (1.47, 1.38), (1.32, 1.60), (.95, 1.74), (.50, 1.80), (.04, 1.82)])
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))])
    t = np.linspace(0, d[-1], 30)
    r, y = [gaussian_filter1d(np.interp(t, d, q[:, i]), 1.0, mode="nearest") for i in (0, 1)]
    X = np.stack([r[:, None] * np.sin(a)[None], y[:, None] + 0 * a[None], r[:, None] * np.cos(a)[None]], -1)
    m = _spin(-7, 0)
    put = lambda x: c + (x @ m.T) * R + np.array([0, -.02, -.05]) * R
    out = [piece("hairpin_hat", put(X), True, slot, (1, 2), relief=lambda s_, r_, W_, H_: seam(s_ - W_ * .25) + seam(s_ - W_ * .75))]

    def flap(a0, a1, lo, hi, name, seed, fat=.13):
        """一块毛：从 a0 转到 a1，高低随角度变，厚厚一层，边上收圆。"""
        n, h = 46, 22
        u, v = np.meshgrid(np.linspace(-1, 1, n), np.linspace(-1, 1, h))
        ang = a0 + (a1 - a0) * (u + 1) / 2
        low, top = lo(u), hi(u)
        yy = low + (top - low) * (v + 1) / 2
        edge = np.sqrt(np.clip(1 - np.maximum(np.abs(u), np.abs(v)) ** 6, 0, 1))
        z = np.random.default_rng(seed).normal(0, 1, u.shape)
        z = gaussian_filter(z, (.8, 1.2))
        rr = 1.53 + (fat + .045 * z / z.std() * .6) * edge
        return piece(name, put(np.stack([rr * np.sin(ang), yy, rr * np.cos(ang)], -1)), False, lining, (1, 2), flip=False)
    tip = lambda u: np.clip(1 - np.abs(u) ** 2.4, 0, 1)
    out.append(flap(-.86, .86, lambda u: .70 - .06 * tip(u), lambda u: .98 + .44 * tip(u), "hairpin_hatfront", 3))
    for i, sg in enumerate((1, -1)):
        out.append(flap(sg * 1.60 - .62, sg * 1.60 + .62, lambda u: .52 - 1.02 * tip(u), lambda u: .74 + 0 * u, "hairpin_hatear%d" % i, 5 + i, .10))
    out.append(flap(np.pi - .98, np.pi + .98, lambda u: .16 + 0 * u, lambda u: .70 + 0 * u, "hairpin_hatback", 8, .10))
    star = put(np.array([[0, 1.02, 1.69]]))[0]
    b = np.linspace(-np.pi, np.pi, 10, endpoint=False)
    w = np.where(np.arange(10) % 2, .5, 1.0) * .020
    f = unit(star - c)
    x = unit(np.cross([0, 1.0, 0], f))
    yv = np.cross(f, x)
    return out + [piece("hairpin_hatstar", np.stack([star + f * h + (x * np.sin(b)[:, None] - yv * np.cos(b)[:, None]) * (w * g)[:, None] for h, g in ((-.004, 1.0), (.003, .96), (.006, .02))]), True, "stripe", (1, 1), flat=True)]


SOFT = dict(Y.SOFT)
KID = lerp([0, .12, .3, .5, .85, 1], [.007, .012, .026, .036, .042, .034])


# —————————————————————————— 富贵

def boy_rich(body):
    """小满的富贵一身：藏青小西装，两排金扣，雪白衬衫领，青缎子领结，浅灰长裤压着裤线，胸前口袋露一角手绢，黑皮鞋。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.70
        c = Cloth(C, False)
        H = c.down[-1]
        col, _ = _collar(K, k, .046, .060)
        out = [col] + _tie(K, k, size=.074, out_=.026) + gold(c, np.array([.58, .80]) * H, k, half=.046, r=.0125)
        out.append(piece("placket_pocket0", W.patch(c, .098 * k, .36 * H, .066 * k, .018 * k, .0050 * k, tilt=.10, round_=.06), False, "trim", (1, 1), flip=False, relief=W.flap_relief))
        out.append(piece("placket_hanky", W.patch(c, .098 * k, .36 * H - .020 * k, .044 * k, .022 * k, .0040 * k, tilt=.10, round_=-.5), False, "accent", (1, 1), flip=False))
        for j, sd in enumerate((.112, -.112)):
            out.append(piece("placket_flap%d" % j, W.patch(c, sd * k, .70 * H, .098 * k, .036 * k, .0056 * k, tilt=.08 * np.sign(sd), round_=.10), False, "trim", (1, 1), flip=False, relief=W.flap_relief))
        for n, S in (("l", SL), ("r", SR)):
            out.append(piece("sleevecuff_" + n, gaussian_filter1d(W.cuff(S, .955, 1.0, .0032 * k), .8, axis=0), True, "inner", (2, 4)))
        return out
    return _kid(body, False, dict(shoes="loafer", relief=creased, ease=lerp([0, .15, .3, .55, .8, 1], [.008, .016, .024, .030, .030, .028])),
                dict(stuff="wool", hem=-.035, open=.3, shut=1, meet=True, lip=True, cap=.14, nip=.4, relief=lambda s, r, W_, H: seam(s - W_ * .5) + seam(s - W_ * .22) + seam(s - W_ * .78) + stitch(H - r - .008, s), arm=lambda s, r, W_, H: seam(s - W_ * .02),
                     ease=lerp([0, .12, .3, .5, .85, 1], [.007, .012, .024, .030, .034, .036]), sleeve=lerp([0, .09, .18, .5, .85, 1], [.002, .006, .016, .020, .021, .020])), more,
                lap=dict(low=.42, neck=52, lapel=True), coll=dict(wide=.074, stand=.018, fall=.034, tip=.050, gorge=.78), knit=dict(show=.55))


def girl_rich(body):
    """阿蘅的富贵一身：正红丝绒长袖裙，灯笼袖口，雪白的大圆领沿边一圈珍珠，后腰一只缎子大蝴蝶结，白连裤袜，红漆皮鞋，辫子上两只大红缎结。"""
    def more(s, K, C, SL, SR):
        k = s.H / 1.70
        col, edge = _collar(K, k, .082, .100, .055)
        out = [col, piece("vee_pipe", pearls(edge, .0052 * k, 46), True, "paper", (1, 1), flat=True)] + _tie(K, k, "accent", .058, .030)
        for n, S in (("l", SL), ("r", SR)):
            out.append(piece("sleevecuff_" + n, gaussian_filter1d(W.cuff(S, .925, 1.0, .0050 * k), .8, axis=0), True, "inner", (2, 4), relief=W.edge_relief))
        b = s.skirt[3, 0] * [0, 1, 1] + np.array([0, .012, -.030]) * k
        out += [piece("waistbow_%d" % i, p, True, "accent", (1, 1)) for i, p in enumerate(W.bow(b, (1, 0, 0), (0, 1, .32), .150 * k, tails=2.2))]
        return out + _bows(s, .078)
    return _sash(W._young(body, True, dict(slot="top", hem=.02, neck=.010, dip=W.NECK, ease=lerp([0, .3, 1], [.005, .012, .014])),
                    dict(ease=lerp([0, .09, .18, .4, .70, .90, 1], [.002, .008, .034, .040, .034, .012, .009]), short=.94, cap=.14),
                    dict(kind="skirt", rise=.10, flare=.34, pleats=18, deep=.022, slot="bottom", band="accent", sock=.86, shoes="mary", true=True), None, more))


def _braces(s, K, k, slot="trim"):
    """背带：前头两道上肩，后背交到一处，夹子是金的。"""
    out = []
    for i, sg in enumerate((1, -1)):
        u = lambda x: .5 + (x - .5) * sg
        out.append(piece("strap_%d" % i, W.ribbon(K, True, [(u(.585), .93), (u(.590), .60), (u(.600), .42), (u(.614), .29), (u(.648), .16), (u(.755), .075), (u(.87), .15), (u(.92), .32), (u(.97), .60), (u(.975), .93)], .024 * k, .0080 * k, n=160, m=7, soft=6), False, slot, (2, 2), flip=False, relief=W.edge_relief))
        c = Cloth(K, True)
        p = W.ribbon(K, True, [(u(.585), .86), (u(.584), .94)], .030 * k, .0125 * k, n=12, m=7)
        out.append(piece("strap_clip%d" % i, p, False, "metal", (1, 1), flip=False, flat=True))
    return out


def boy_rich_summer(body):
    """小满夏天的富贵一身：雪白短袖衬衫，青缎领结，藏青背带短裤，金夹子，白长筒袜上两道青，棕皮鞋。"""
    def more(s, K, C, SL, SR):
        k = s.H / 1.70
        col, _ = _collar(K, k, .054, .066)
        q = Cloth(K, True)
        mid = lambda v: Y.ends(K[:, :K.shape[1] // 2 + 1], False, int(np.interp(v, q.down, np.arange(len(K)))))
        out = [col] + _tie(K, k, size=.076, out_=.026) + _braces(s, K, k)
        out += [piece("zip_btn%d" % i, W.stud(q, mid(y), y, .0085 * k, .0050 * k), True, "metal", (1, 1), flat=True) for i, y in enumerate(np.linspace(.16, .62, 4) * q.down[-1])]
        return out + [Y.sleeve_hem(S, n, "inner", .12, .0040 * k) for n, S in (("l", SL), ("r", SR))]
    return W._young(body, False, dict(slot="top", hem=.02, neck=.010, dip=W.NECK, ease=lerp([0, .3, .6, 1], [.005, .012, .016, .014])), dict(ease=lerp([0, .09, .18, .4, .55, 1], [.002, .006, .020, .028, .030, .030])),
                    dict(kind="shorts", rise=.115, sock=.80, shoes="loafer", ease=lerp([0, .15, .3, .6, 1], [.006, .014, .026, .036, .036])), None, more,
                    dict(sock_l=[("stripe", .06, .10, 0, 1), ("stripe", .14, .18, 0, 1)], sock_r=[("stripe", .06, .10, 0, 1), ("stripe", .14, .18, 0, 1)]))


def girl_rich_summer(body):
    """阿蘅夏天的富贵一身：雪白的蓬蓬公主裙，泡泡袖，正红缎腰带后头打个大结，一串小珍珠，小草帽系红带子，白袜红皮鞋。"""
    def more(s, K, C, SL, SR):
        k = s.H / 1.70
        col, edge = _collar(K, k, .080, .086, .055)
        out = [col, piece("vee_pipe", W.piping(edge, .0036 * k), True, "accent", (2, 2))]
        out.append(piece("strap_pearl", pearls(necklace(K, True, .016 * k, .120 * k, .0070), .0056 * k, 34), True, "paper", (1, 1), flat=True))
        out += [Y.sleeve_hem(S, n, "inner", .13, .0040 * k) for n, S in (("l", SL), ("r", SR))]
        b = s.skirt[3, 0] * [0, 1, 1] + np.array([0, .012, -.030]) * k
        out += [piece("waistbow_%d" % i, p, True, "accent", (1, 1)) for i, p in enumerate(W.bow(b, (1, 0, 0), (0, 1, .32), .165 * k, tails=2.2))]
        return out + sunhat(s, 2.20)
    return _sash(W._young(body, True, dict(slot="top", hem=.02, neck=.010, dip=W.NECK, ease=lerp([0, .3, 1], [.005, .012, .012])),
                    dict(ease=lerp([0, .08, .18, .34, .48, .56, 1], [.002, .014, .048, .060, .034, .010, .010])),
                    dict(kind="skirt", rise=.10, flare=.42, pleats=20, deep=.026, slot="bottom", band="accent", sock=.50, shoes="mary", true=True), None, more))


def boy_rich_winter(body):
    """小满冬天的富贵一身：驼色小大衣，深棕毛领，两排金扣，青羊绒围巾，深灰长裤，黑皮鞋。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.70
        c = Cloth(C, False)
        H = c.down[-1]
        out = gold(c, np.array([.30, .46, .62]) * H, k, half=.056, r=.0145)
        for j, sd in enumerate((.140, -.140)):
            out.append(piece("placket_flap%d" % j, W.patch(c, sd * k, .62 * H, .120 * k, .048 * k, .0064 * k, tilt=.08 * np.sign(sd), round_=.12), False, "trim", (1, 1), relief=W.flap_relief, flip=False))
        for n, S in (("l", SL), ("r", SR)):
            out.append(piece("sleevecuff_" + n, gaussian_filter1d(W.cuff(S, .900, 1.0, .0060 * k), .8, axis=0), True, "trim", (2, 4), relief=lambda s_, r_, W2, H_: stitch(r_ - .006, s_)))
        ring = C[3]
        o = unit((ring - ring.mean(0)) * [1, 0, 1])
        line = ring[6:-6] + o[6:-6] * .018 * k + np.array([0, .014 * k, 0])
        out.append(piece("collar_fur", plush(gaussian_filter1d(line, 2, axis=0, mode="nearest"), .034 * k), True, "extra", (1, 1)))
        return out + W.scarf(s, C, .005)
    return _kid(body, False, dict(shoes="loafer", relief=creased, ease=lerp([0, .15, .3, .55, .8, 1], [.008, .016, .024, .030, .030, .028])),
                dict(stuff="wool", hem=-.165, open=.3, shut=1, meet=True, lip=True, cap=.14, gravity=.7, relief=W.peacoat_relief(.076, .20), arm=lambda s, r, W_, H: seam(s - W_ * .02),
                     ease=lerp([0, .12, .3, .5, .75, 1], [.009, .016, .032, .040, .052, .070]), sleeve=lerp([0, .09, .18, .5, .85, 1], [.003, .008, .020, .026, .026, .025])), more)


def girl_rich_winter(body):
    """阿蘅冬天的富贵一身：雪白的小皮草大衣，蓬松毛领毛袖口，三粒红扣，正红贝雷帽，红裙边，红皮靴。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.70
        c = Cloth(C, False)
        H = c.down[-1]
        out = [piece("zip_btn%d" % i, W.stud(c, .001, y, .0200 * k, .0130 * k), True, "accent", (1, 1), flat=True) for i, y in enumerate(np.array([.20, .38, .56]) * H)]
        for n, S in (("l", SL), ("r", SR)):
            out.append(piece("sleevecuff_" + n, furry(gaussian_filter1d(W.cuff(S, .880, 1.0, .0100 * k), .8, axis=0), True, .0055, 5), True, "extra", (1, 2)))
        ring = C[3]
        o = unit((ring - ring.mean(0)) * [1, 0, 1])
        line = ring[3:-3] + o[3:-3] * .020 * k + np.array([0, .010 * k, 0])
        out.append(piece("collar_fur", plush(gaussian_filter1d(line, 2, axis=0, mode="nearest"), .040 * k), True, "extra", (1, 1)))
        return out + beret(s)
    return _kid(body, True, dict(kind="skirt", stuff="crepe", rise=.105, hem=1.02, flare=.30, pleats=18, deep=.023, keep=.10, shoes="boot"),
                dict(stuff="wool", hem=-.150, open=.3, shut=1, meet=True, lip=True, cap=.14, gravity=.6, relief=lambda s, r, W_, H: seam(s - W_ * .5) + seam(s - W_ * .24) + seam(s - W_ * .76) + stitch(H - r - .010, s), arm=lambda s, r, W_, H: seam(s - W_ * .02),
                     ease=lerp([0, .12, .3, .5, .75, 1], [.009, .016, .032, .040, .062, .098]), sleeve=lerp([0, .09, .18, .5, .85, 1], [.003, .008, .020, .026, .026, .024])), more)


# —————————————————————————— 清贫

def boy_poor(body):
    """小满的穷人家一身：姥姥拿剩毛线织的毛衣，青一道灰一道，大得盖住屁股，袖口挽着，胳膊肘补一块；裤子膝盖补过、裤脚放过，解放鞋。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.70
        rib = lambda s_, r_, W_, H_: .0014 * W.bump((s_ / .0052) % 1 - .5, .5)
        out = [piece("placket", W.ribbon(np.concatenate([C[:, -30:-1], C[:, 1:30]], 1), False, [(.5, .02), (.5, .985)], .034 * k, .0052 * k, n=80), False, "trim", (3, 1), flip=False, relief=lambda s_, r, W_, H: .0010 * W.bump((r / .0050) % 1 - .5, .5))]
        c = Cloth(C, False)
        out += [piece("zip_btn%d" % i, W.stud(c, .001, y, .0125 * k, .0115 * k), True, t, (1, 1), flat=True) for i, (y, t) in enumerate(zip(np.linspace(.10, .92, 5) * c.down[-1], ("paper", "metal", "paper", "extra", "paper")))]
        for n, S in (("l", SL), ("r", SR)):
            for i, (a, b, o) in enumerate(((.800, .915, .0100), (.835, .945, .0170))):  # 太长，挽两道
                out.append(piece("sleevecuff%d_%s" % (i, n), gaussian_filter1d(W.cuff(S, a, b, o * k), .8, axis=0), True, "trim", (2, 5), relief=rib))
        out += [elbow(SL, "l", .085 * k, .110 * k, "leather"), elbow(SR, "r", .085 * k, .110 * k, "leather")]
        return out + [knee(s, "l", .120 * k, .130 * k, "leather", .05 * k, .05), dict(knee(s, "r", .095 * k, .085 * k, "extra", .02 * k, -.06), name="legpatch2_r")]
    rows = [("trim", .10, .17), ("paper", .17, .205), ("accent", .30, .40), ("metal", .40, .435), ("trim", .53, .60), ("accent", .70, .79), ("paper", .79, .825)]
    arm = [("accent", .18, .26), ("paper", .26, .29), ("trim", .40, .48), ("accent", .58, .66)]
    zone = lambda r: [(c, a, b, 0, 1) for c, a, b in r]
    return _kid(body, False, dict(shoes="sneaker", hem=-.022), dict(stuff="knit", hem=-.100, open=.3, lip=True, cap=.14, relief=lambda s, r, W_, H: .0016 * step(.034 - (H - r), .002) + .0010 * (H - r < .034) * W.bump((s / .0055) % 1 - .5, .5), arm=Y.arm_relief,
                ease=lerp([0, .12, .3, .5, .85, 1], [.009, .018, .038, .052, .060, .044]), sleeve=lerp([0, .09, .18, .5, .85, 1], [.004, .010, .026, .034, .034, .026])), more,
                dict(coat=zone(rows), sleeve_l=zone(arm), sleeve_r=zone(arm), **let_down("ink")), lap=dict(low=.055, neck=14, lapel=False), coll=dict(SOFT, fall=.034, tip=.046))


def girl_poor(body):
    """阿蘅的穷人家一身：妈妈的蓝布褂子改的，大一号，袖口翻出碎花里子，衣兜是拿花布另缝的；红灯芯绒裤子膝盖补着花，黑布鞋，辫子上扎红毛线。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.70
        c = Cloth(C, False)
        H = c.down[-1]
        out = [piece("zip_btn%d" % i, W.stud(c, .001, y, .0125 * k, .0090 * k), True, t, (1, 1), flat=True) for i, (y, t) in enumerate(zip(np.linspace(.12, .90, 5) * H, ("paper", "paper", "accent", "paper", "paper")))]
        for j, sd in enumerate((.112, -.112)):
            out.append(piece("placket_pocket%d" % j, W.patch(c, sd * k, .58 * H, .112 * k, .116 * k, .0056 * k, tilt=.05 * np.sign(sd), round_=.12), False, "leather", (1, 1), flip=False, relief=W.flap_relief))
        for n, S in (("l", SL), ("r", SR)):
            for i, (a, b, o) in enumerate(((.790, .905, .0100), (.825, .935, .0170))):
                out.append(piece("sleevecuff%d_%s" % (i, n), gaussian_filter1d(W.cuff(S, a, b, o * k), .8, axis=0), True, "leather", (2, 5), relief=lambda s_, r_, W2, H_: stitch(np.minimum(r_, H_ - r_) - .005, s_)))
        W_ = Y.ends(C, False, int(.10 * len(C)))
        out.append(mend(C, False, .285 * W_, .055 * k, .105 * k, .080 * k, "extra", .06, "placket_mend0"))
        return out + [knee(s, "l", .125 * k, .135 * k, "leather", .055 * k, .06), dict(knee(s, "r", .095 * k, .085 * k, "extra", .015 * k, -.06), name="legpatch2_r")] + _bows(s, .050)
    return _kid(body, True, dict(shoes="cloth", hem=-.020), dict(stuff="wool", hem=-.095, open=.3, lip=True, cap=.14, relief=lambda s, r, W_, H: seam(s - W_ * .5) + stitch(H - r - .012, s) + stitch(np.minimum(s, W_ - s) - .012, r), arm=Y.arm_relief,
                ease=lerp([0, .12, .3, .5, .85, 1], [.009, .018, .038, .052, .064, .066]), sleeve=lerp([0, .09, .18, .5, .85, 1], [.004, .010, .026, .034, .034, .030])), more,
                let_down("ink"), lap=dict(low=.060, neck=16, lapel=False), coll=dict(SOFT, fall=.046, tip=.060))


def boy_poor_summer(body):
    """小满夏天的穷人家一身：哥哥穿剩的海魂衫，洗松了，肩膀掉下来，下摆补一块；军绿大裤衩，解放鞋。"""
    def more(s, K, C, SL, SR):
        k = s.H / 1.70
        out = [piece("neckband", gaussian_filter1d(W.cuff(K, 0, .055, .0052 * k), 1.0, axis=0), True, "accent", (3, 4))]
        c = Cloth(K, True)
        out.append(piece("placket_mend0", W.patch(c, .5 * np.linalg.norm(np.diff(K[60], axis=0), axis=1).sum() - .085 * k, .72 * c.down[-1], .110 * k, .100 * k, .0042 * k, tilt=.10, round_=.06), False, "leather", (1, 1), flip=False, relief=lambda s_, r_, W2, H_: stitch(np.minimum(np.minimum(s_, W2 - s_), np.minimum(r_, H_ - r_)) - .004, s_ + r_)))
        return out + [Y.sleeve_hem(S, n, "top", .10, .0036 * k) for n, S in (("l", SL), ("r", SR))]
    bands = [("accent", v, v + .030, 0, 1) for v in np.arange(.30, .95, .068)]
    arm = [("accent", v, v + .045, 0, 1) for v in (.40, .56, .72, .86)]
    return W._young(body, False, dict(slot="top", hem=-.105, neck=.010, dip=W.NECK, ease=lerp([0, .3, .6, 1], [.006, .020, .034, .044])), dict(ease=lerp([0, .09, .18, .4, .55, 1], [.003, .008, .026, .044, .054, .056]), loose=True),
                    dict(kind="shorts", rise=.115, sock=.52, shoes="sneaker", ease=lerp([0, .15, .3, .6, 1], [.008, .022, .042, .060, .062])), None, more, dict(shirt=bands, sleeve_l=arm, sleeve_r=arm))


def girl_poor_summer(body):
    """阿蘅夏天的穷人家一身：洗淡的碎花布衫，蓝布裙子接过一截花边，黑布鞋，红毛线扎的羊角辫。"""
    def more(s, K, C, SL, SR):
        k = s.H / 1.70
        col, _ = _collar(K, k, .046, .054, .060)
        q = Cloth(K, True)
        mid = lambda v: Y.ends(K[:, :K.shape[1] // 2 + 1], False, int(np.interp(v, q.down, np.arange(len(K)))))
        out = [col] + [piece("zip_btn%d" % i, W.stud(q, mid(y), y, .0088 * k, .0052 * k), True, t, (1, 1), flat=True) for i, (y, t) in enumerate(zip(np.linspace(.16, .66, 4) * q.down[-1], ("paper", "accent", "paper", "paper")))]
        return out + [Y.sleeve_hem(S, n, "top", .13, .0036 * k) for n, S in (("l", SL), ("r", SR))] + _bows(s, .050)
    return _sash(W._young(body, True, dict(slot="top", hem=.02, neck=.010, dip=W.NECK, ease=lerp([0, .3, 1], [.006, .016, .018])), dict(ease=lerp([0, .09, .18, .4, .50, .56, 1], [.002, .006, .022, .032, .032, .032, .032])),
                    dict(kind="skirt", rise=.10, flare=.22, pleats=14, deep=.016, slot="bottom", band="metal", sock=.50, shoes="cloth", true=True), None, more))


def boy_poor_winter(body):
    """小满冬天的穷人家一身：大人的军大衣，下摆快拖到脚面，袖子挽上来露着白里子，咖啡色毛领，雷锋帽放着护耳，青毛线围巾，解放鞋。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.70
        c = Cloth(C, False)
        H = c.down[-1]
        out = gold(c, np.array([.26, .40, .54, .68]) * H, k, half=.066, r=.0150)
        for j, sd in enumerate((.165, -.165)):
            out.append(piece("placket_pocket%d" % j, W.patch(c, sd * k, .58 * H, .145 * k, .070 * k, .0072 * k, tilt=.10 * np.sign(sd), round_=.10), False, "trim", (1, 1), flip=False, relief=W.flap_relief))
        for n, S in (("l", SL), ("r", SR)):
            out.append(piece("sleevecuff_" + n, plush_cuff(S, k), True, "paper", (2, 5)))
        ring = C[3]
        o = unit((ring - ring.mean(0)) * [1, 0, 1])
        line = ring[6:-6] + o[6:-6] * .020 * k + np.array([0, .016 * k, 0])
        out.append(piece("collar_fur", plush(gaussian_filter1d(line, 2, axis=0, mode="nearest"), .036 * k), True, "extra", (1, 1)))
        out.append(elbow(SR, "r", .100 * k, .125 * k, "leather"))
        return out + W.scarf(s, C, .005) + ushanka(s, "top", "extra")
    pad = lambda s, r, W_, H: .0005 * W.bump((r / .070) % 1 - .5, .4) + seam(s - W_ * .5) + seam(s - W_ * .27) + seam(s - W_ * .73) + stitch(H - r - .012, s)
    return _kid(body, False, dict(shoes="sneaker", hem=-.018), dict(stuff="wool", hem=-.330, open=.3, shut=1, meet=True, lip=True, cap=.14, gravity=.8, relief=pad, arm=Y.arm_relief,
                ease=lerp([0, .12, .3, .5, .75, 1], [.012, .024, .048, .060, .076, .096]), sleeve=lerp([0, .09, .18, .5, .85, 1], [.005, .012, .030, .040, .040, .038])), more, let_down("ink"))


def plush_cuff(S, k):
    """挽上来的袖口，露着栽绒里子。"""
    return furry(gaussian_filter1d(W.cuff(S, .800, .945, .0130 * k), .8, axis=0), True, .0035, 7)


def girl_poor_winter(body):
    """阿蘅冬天的穷人家一身：大红大花的棉袄，姥姥絮得厚墩墩，盘扣，蓝布套袖，脖子上挂一副红毛线手闷子，棉裤膝盖补着花，黑棉鞋。"""
    pitch = .090
    def more(s, C, K, SL, SR):
        k = s.H / 1.70
        c = Cloth(C, False)
        H = c.down[-1]
        out = [piece("collar", W.upright(C, .040 * k, .30), False, "trim", (2, 4), relief=W.edge_relief)]
        out.append(piece("placket", W.ribbon(np.concatenate([C[:, -30:-1], C[:, 1:30]], 1), False, [(.5, .015), (.5, .985)], .024 * k, .0070 * k, n=90), False, "trim", (3, 1), flip=False, relief=lambda s_, r, W_, H2: stitch(s_ - W_ * .5, r)))
        for i, y in enumerate(np.linspace(.12, .86, 4) * H):
            for j, sd in enumerate((1, -1)):
                x = np.linspace(.006, .046, 12) * sd * k
                p, n = c.at(*c.uv(x, np.full(12, y)))
                out.append(piece("zip_knot%d%d" % (i, j), W.piping(p + n * .0095 * k, .0044 * k, n=7), True, "trim", (1, 1), flat=True))
            out.append(piece("zip_btn%d" % i, W.stud(c, .001, y, .0095 * k, .0170 * k), True, "trim", (1, 1), flat=True))
        for n, S in (("l", SL), ("r", SR)):
            q = W.cuff(S, .50, .985, .0070 * k, 1.0)
            t = np.linspace(0, 1, len(q))[:, None]
            N = D.normals(q, True)
            N = N * np.sign(((q - q.mean(1, keepdims=True)) * N).sum())
            puff = .010 * k * np.clip(np.minimum(t, 1 - t) / .16, 0, 1) ** .6
            out.append(piece("sleevecuff_" + n, gaussian_filter1d(q + N * puff[..., None], .8, axis=0), True, "leather", (2, 3), relief=lambda s_, r_, W_, H_: .0012 * W.bump(np.minimum(r_, H_ - r_) - .010, .0025) + stitch(np.minimum(r_, H_ - r_) - .014, s_)))
        out += [knee(s, "l", .125 * k, .135 * k, "top", .055 * k, .06)]
        return out + _bows(s, .050) + [dict(p, slot="accent") if p["slot"] == "extra" else p for p in Y.mittens(s, C, k)]
    return _kid(body, True, dict(shoes="cloth", hem=-.018), dict(stuff="wool", hem=-.085, open=.3, lip=True, cap=.14, puff=(pitch, .018), relief=Y.down_relief(pitch * .58), arm=Y.down_relief(pitch * .58), gravity=.6,
                ease=lerp([0, .12, .3, .5, .75, 1], [.011, .024, .046, .058, .062, .050]), sleeve=lerp([0, .09, .18, .5, .85, 1], [.004, .012, .028, .036, .036, .024])), more, let_down("ink"))
