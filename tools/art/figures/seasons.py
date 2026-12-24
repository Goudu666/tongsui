"""四季换装：同一个人夏天、冬天另穿的那身。裁法全借 wardrobe.py，这里只定款式、尺寸和缝在外头的小件。

选款式照胶囊衣橱（capsule wardrobe）的路子：一个人四季的衣服共用一套点缀色，换季也认得出是谁。阿蘅身上总有一点红，小满总有一点青；
发卡、耳机这类贴身的小件跟着人走。一身衣服三种以上料子（material breakup），大块素、小块花，花的不超过三成。
夏天看层次少了以后的剪影：袖口、裤脚、下摆往外张，露出手腕脚腕；冬天看叠穿（layering）：最外头那件最鼓，领口、下摆露出里头一道。
"""
import numpy as np
from scipy.ndimage import gaussian_filter, gaussian_filter1d

import drape as D
import wardrobe as W
from drape import unit
from wardrobe import Cloth, lerp, piece, seam, step, stitch

SHORT = .43  # 短袖剪到袖子的几成：上臂三分之二，胳膊肘露在外头
AIRY = lerp([0, .09, .18, .30, .43, 1], [.001, .003, .011, .019, .026, .026])  # 短袖的松量：越到袖口越张


def ends(X, close, v=0):
    """一圈布在第 v 行有多长。"""
    d = np.diff(X[v], axis=0, append=X[v][:1] if close else None) if close else np.diff(X[v], axis=0)
    return float(np.linalg.norm(d, axis=1).sum())


def sleeve_hem(S, n, slot="top", wide=.12, off=.0030):
    """短袖口折上来的一道边。"""
    q = gaussian_filter1d(W.cuff(S, 1 - wide, 1.0, off), .8, axis=0)
    return piece("sleevecuff_" + n, q, True, slot, (3, 5), relief=lambda s, r, W_, H: stitch(r - .005, s, on=np.ones_like(s * r)) + stitch(H - r - .004, s, on=np.ones_like(s * r)))


def shirt_relief(front, yoke=.105, hem=.012):
    """衬衫：过肩、后背一道工字褶、两条侧缝，门襟折边两趟明线，下摆窄卷边。front 门襟多宽。"""
    def f(s, r, W_, H):
        one = np.ones_like(s * r)
        m = np.minimum(s, W_ - s)
        y = r - yoke - .010 * np.cos(s / W_ * 2 * np.pi)
        z = seam(y) + stitch(y - .004, s, on=one) + seam(s - W_ * .27) + seam(s - W_ * .73)
        z = z - .0018 * W.bump(np.abs(s - W_ * .5) - .012, .003) * (y > 0) * np.exp(-np.maximum(y, 0) / .22)
        z = z + .0014 * step(front - m, .001) + stitch(m - front + .004, r, on=one) + stitch(m - .004, r, on=one)
        return z + stitch(H - r - hem, s, on=one)
    return f


def arm_relief(s, r, W_, H):
    return seam(s - W_ * .02)


def buttons(c, side, rows, k, r=.0062, h=.0030, slot="paper"):
    """门襟上一排小扣子。rows 是从领口往下几米。"""
    return [piece("zip_btn%d" % i, W.stud(c, side, y, r * k, h), True, slot, (1, 1), flat=True) for i, y in enumerate(rows)]


# —————————————————————————— 夏天

def boy_young_summer(body):
    """小满二十来岁的夏天：青绿的古巴领短袖衬衫敞着，里头白圆领衫，浅色牛仔裤卷边，还是那双高帮鞋、那副耳机。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.76
        c = Cloth(C, False)
        out = buttons(c, -.012 * k, np.array([.30, .46, .62, .78, .93]) * c.down[-1], k)
        out.append(piece("placket_pocket0", W.patch(c, .098 * k, .165 * k, .098 * k, .108 * k, .0030, tilt=.04, point=.010 * k, round_=.03), False, "top", (1, 1), flip=False,
                         relief=lambda s_, r_, W_, H_: stitch(np.minimum(np.minimum(s_, W_ - s_), H_ - r_) - .004, s_ + r_) + stitch(r_ - .020, s_) + .0012 * step(.020 - r_, .001)))
        out += [sleeve_hem(S, n, "trim") for n, S in (("l", SL), ("r", SR))]
        for n, L in zip("lr", s.legs):
            q = gaussian_filter1d(W.cuff(gaussian_filter(L, (3, 6, 0), mode=("nearest", "wrap", "nearest")), .910, 1.0, .0055), 1.0, axis=0)
            out.append(piece("legcuff_" + n, q, True, "extra", (3, 5), hang=lambda x: s.J["kn_l"][1] - x[:, 1], relief=lambda s_, r_, W_, H_: stitch(H_ - r_ - .006, s_, on=np.ones_like(s_ * r_))))
        return out + W.phones(s, C, K)
    return W._suit(body, False,
                   dict(stuff="wool", rise=.10, hem=-.010, floor=.050, cut=.93, sink=.0, wide=1.0, relief=W.jean_relief, cuffed=.935, shoes="hitop", gravity=1.5, ease=lerp([0, .15, .3, .55, .8, 1], [.002, .004, .005, .007, .007, .007]),
                        slack=lerp([0, .15, .5, .6, 1], [1, 1.0, 1.02, 1.01, 1.02])),
                   dict(hem=.010, dip=.050, ease=lerp([0, .3, .6, .95, 1], [.005, .007, .010, .015, .016]), relief=lambda s, r, W_, H: stitch(H - r - .014, s)),
                   dict(stuff="crepe", hem=-.030, open=11.0, lip=True, short=SHORT, cap=.62, relief=shirt_relief(.030), arm=arm_relief, ease=lerp([0, .12, .3, .5, .75, 1], [.005, .008, .020, .028, .034, .040]), sleeve=AIRY),
                   dict(low=.20, neck=50, lapel=False), dict(wide=.03, stand=.024, fall=.058, tip=.088, gorge=.97, notch=.004, soft=True), ("inner",), more)


def girl_young_summer(body):
    """阿蘅二十来岁的夏天：米白底小红花的连衣裙，小翻领，灯笼短袖，腰上一根红带子在后头系个结，白短袜，红皮鞋。"""
    def more(s, K, C, SL, SR):
        k = s.H / 1.70
        X = np.roll(K, K.shape[1] // 2, axis=1)
        c, _, _ = W.turn(X, D.Hull([W.shell(K, True)]), .075, wide=.02, stand=.008 * k, fall=.050 * k, tip=.066 * k, gorge=.97, notch=.006, soft=True)
        out = [piece("shirtcollar", c, False, "inner", (2, 2), relief=W.edge_relief), piece("vee_pipe", W.piping(W.afloat(c[-1], D.Hull([W.shell(K, True)]), .0030 * k), .0022 * k), True, "accent", (2, 1))]
        q = Cloth(K, True)
        waist = np.interp(s.J["hips"][1] + .100 * k, K[..., 1].mean(1)[::-1], q.down[::-1])
        mid = lambda v: ends(K[:, :K.shape[1] // 2 + 1], False, int(np.interp(v, q.down, np.arange(len(K)))))
        u = .5
        out.append(piece("placket", W.ribbon(K, True, [(u, .055), (u, (waist - .004 * k) / q.down[-1])], .026 * k, .0022, n=70, m=5, soft=3), False, "inner", (2, 1), flip=False, relief=lambda s_, r, W_, H: stitch(np.minimum(s_, W_ - s_) - .003, r)))
        for i, y in enumerate(np.linspace(.050 * k, waist - .030 * k, 5)):
            out.append(piece("zip_btn%d" % i, W.stud(q, mid(y), y, .0062 * k, .0052), True, "accent", (1, 1), flat=True))
        for n, S in (("l", SL), ("r", SR)):
            out.append(sleeve_hem(S, n, "inner", .13, .0032))
        b = s.skirt[3, 0] * [0, 1, 1] + np.array([0, .008, -.024]) * k
        out += [piece("waistbow_%d" % i, p, True, "accent", (1, 1)) for i, p in enumerate(W.bow(b, (1, 0, 0), (0, 1, -.1), .088 * k, tails=1.9))]
        return out + [piece("hairpin_%d" % i, p, True, "stripe", (1, 1), flat=True) for i, p in enumerate(W.hairpins(s, [(47, 30, 72, 14), (50, 13, 69, 31)]))]
    return W._young(body, True, dict(slot="top", hem=.045, neck=.006, dip=.020, ease=lerp([0, .3, .6, 1], [.004, .007, .007, .005])),
                    dict(ease=lerp([0, .06, .14, .24, .32, .37, 1], [.002, .010, .028, .038, .022, .012, .012]), short=.37),
                    dict(kind="skirt", rise=.140, even=True, flare=.235, pleats=16, deep=.017, long=.90, snug=.011, band_off=.0035, under=1.24, true=True, slot="bottom", band="accent", sock=.26, shoes="mary"), None, more)


def boy_middle_summer(body):
    """中年小满的夏天：细条短袖衬衫扣着，胸前一只兜，兜里别着钢笔，深色长裤，棕皮带扣从衬衫底下露不出来，皮鞋。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.74
        c = Cloth(C, False)
        H = c.down[-1]
        out = buttons(c, .010 * k, np.array([.13, .27, .41, .55, .69, .83]) * H, k)
        out.append(piece("placket_pocket0", W.patch(c, .100 * k, .170 * k, .100 * k, .112 * k, .0032, tilt=.04, point=.008 * k, round_=.06), False, "top", (1, 1), flip=False,
                         relief=lambda s_, r_, W_, H_: stitch(np.minimum(np.minimum(s_, W_ - s_), H_ - r_) - .004, s_ + r_) + stitch(r_ - .022, s_) + .0012 * step(.022 - r_, .001)))
        out.append(piece("placket_pen", W.patch(c, .122 * k, .158 * k, .0062 * k, .046 * k, .0085, round_=.1, m=7), False, "accent", (2, 1), flip=False))  # 笔帽的卡子
        out.append(piece("placket_pen1", W.patch(c, .122 * k, .164 * k, .0024 * k, .030 * k, .0125, round_=.1, m=5), False, "metal", (3, 1), flip=False))
        return out + [sleeve_hem(S, n) for n, S in (("l", SL), ("r", SR))]
    return W._suit(body, False, dict(W.TROUSERS, shoes="derby", relief=W.jean_relief, ease=lerp([0, .15, .3, .55, .8, 1], [.004, .009, .013, .019, .022, .023])), dict(hem=.02, dip=.045, show=.22, ease=lerp([0, 1], [.004, .007]), relief=lambda s, r, W_, H: 0 * s * r),
                   dict(stuff="crepe", hem=-.035, open=.3, lip=True, short=SHORT, cap=.62, relief=shirt_relief(.022), arm=arm_relief, ease=lerp([0, .12, .3, .5, .75, 1], [.005, .009, .022, .030, .032, .034]), sleeve=AIRY),
                   dict(low=.055, neck=14, lapel=False), dict(wide=.02, stand=.026, fall=.042, tip=.068, gorge=.97, notch=.004, soft=True), ("inner",), more)


def boy_old_summer(body, also=None, paint=None):
    """老年小满的夏天：月白的短袖褂子，两只胸兜，立领换成小翻领，浅灰长裤，布鞋。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.70
        c = Cloth(C, False)
        out = buttons(c, .010 * k, np.array([.11, .27, .43, .59, .75, .90]) * c.down[-1], k, slot="accent")
        for j, sd in enumerate((.098, -.098)):
            out.append(piece("placket_pocket%d" % j, W.patch(c, sd * k, .170 * k, .096 * k, .106 * k, .0032, tilt=.04 * np.sign(sd), round_=.10), False, "top", (1, 1), flip=False, relief=W.flap_relief))
            out.append(piece("placket_flap%d" % j, W.patch(c, sd * k, .164 * k, .102 * k, .036 * k, .0070, tilt=.04 * np.sign(sd), point=.010 * k, round_=.06), False, "trim", (1, 1), flip=False, relief=W.flap_relief))
            out.append(piece("zip_flap%d" % j, W.stud(c, sd * k, .195 * k, .0056 * k, .0105), True, "accent", (1, 1), flat=True))
        return out + [sleeve_hem(S, n) for n, S in (("l", SL), ("r", SR))] + (also(s, C, K, SL, SR) if also else [])
    return W._suit(body, False, dict(W.TROUSERS, shoes="cloth"), dict(hem=.02, dip=.045, show=.22, ease=lerp([0, 1], [.004, .007]), relief=lambda s, r, W_, H: 0 * s * r),
                   dict(stuff="crepe", hem=-.060, open=.3, lip=True, short=SHORT + .02, cap=.62, relief=shirt_relief(.020), arm=arm_relief, ease=lerp([0, .12, .3, .5, .75, 1], [.006, .010, .026, .036, .040, .044]), sleeve=AIRY),
                   dict(low=.05, neck=13, lapel=False), dict(wide=.02, stand=.024, fall=.040, tip=.058, gorge=.97, notch=.004, soft=True), ("inner",), more, paint)


def girl_middle_summer(body):
    """中年阿蘅的夏天：米白短袖衬衫掖进高腰的墨蓝长裙，领口系一条梅红小丝巾，棕皮带，平底鞋。"""
    def more(s, K, C, SL, SR):
        k = s.H / 1.70
        X = np.roll(K, K.shape[1] // 2, axis=1)
        c, _, _ = W.turn(X, D.Hull([W.shell(K, True)]), .075, wide=.02, stand=.014 * k, fall=.040 * k, tip=.062 * k, gorge=.97, notch=.006, soft=True)
        out = [piece("shirtcollar", c, False, "inner", (2, 2), relief=W.edge_relief)]
        q = Cloth(K, True)
        waist = np.interp(s.J["hips"][1] + .120 * k, K[..., 1].mean(1)[::-1], q.down[::-1])
        mid = lambda v: ends(K[:, :K.shape[1] // 2 + 1], False, int(np.interp(v, q.down, np.arange(len(K)))))
        for i, y in enumerate(np.linspace(.085 * k, waist - .030 * k, 4)):
            out.append(piece("zip_btn%d" % i, W.stud(q, mid(y), y, .0056 * k, .0034), True, "metal", (1, 1), flat=True))
        p = K[int(.060 * len(K)), K.shape[1] // 2]
        out += [piece("tie_%d" % i, b, True, "accent", (1, 1)) for i, b in enumerate(W.bow(np.array([0, p[1] - .006, p[2] + .012]), (1, 0, 0), (0, 1, .15), .046 * k, tails=2.2))]
        out += [sleeve_hem(S, n, "inner", .13, .0032) for n, S in (("l", SL), ("r", SR))]
        b = s.skirt[3, s.skirt.shape[1] // 2]
        a = np.linspace(-np.pi, np.pi, 30)
        ring = np.array([0, b[1] - .004 * k, b[2] + .0110]) + np.stack([np.sign(np.cos(a)) * np.abs(np.cos(a)) ** .35 * .019 * k, np.sign(np.sin(a)) * np.abs(np.sin(a)) ** .35 * .017 * k, 0 * a], 1)
        out.append(piece("belt_buckle_a", W.piping(np.vstack([ring, ring[1:2]]), .0026 * k), True, "metal", (1, 2)))
        return out + W.hairstick(s, "side")
    return W._young(body, True, dict(slot="inner", hem=.045, neck=.008, dip=.022, ease=lerp([0, .3, .6, 1], [.004, .010, .012, .008])),
                    dict(ease=lerp([0, .06, .14, .26, .36, .43, 1], [.002, .006, .016, .022, .022, .022, .022]), short=.42),
                    dict(kind="skirt", rise=.140, even=True, flare=.085, pleats=12, deep=.020, long=.66, snug=.011, band_off=.0040, under=.95, true=True, slot="bottom", band="leather", sock=.10, shoes="pump"), None, more)


def girl_old_summer(body):
    """老年阿蘅的夏天：斜襟短袖布衫，浅底小梅花，梅红滚边、盘扣，宽腿的薄裤子，布鞋。"""
    return W.girl_old(body, thin=True)


def aunt_summer(body):
    """摆摊的大姨夏天：碎花短袖衫，小翻领，底下两只大兜好装零钱，深色薄裤，布鞋。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.60
        c = Cloth(C, False)
        out = buttons(c, .010 * k, np.array([.12, .29, .46, .63, .80]) * c.down[-1], k)
        for j, sd in enumerate((.112, -.112)):
            out.append(piece("placket_pocket%d" % j, W.patch(c, sd * k, .72 * c.down[-1], .108 * k, .110 * k, .0032, round_=.12), False, "trim", (2, 2), flip=False, relief=W.flap_relief))
        return out + [sleeve_hem(S, n) for n, S in (("l", SL), ("r", SR))]
    return W._suit(body, True, dict(W.TROUSERS, shoes="cloth"), dict(hem=.05, dip=.040, show=.20, ease=lerp([0, 1], [.004, .008])),
                   dict(stuff="crepe", hem=-.030, open=.3, lip=True, short=SHORT + .02, cap=.62, relief=lambda s, r, W_, H: seam(s - W_ * .27) + seam(s - W_ * .73) + stitch(H - r - .012, s), arm=arm_relief,
                        ease=lerp([0, .12, .3, .5, .75, 1], [.006, .009, .021, .026, .028, .032]), sleeve=AIRY),
                   dict(low=.05, neck=12, lapel=False), dict(wide=.02, stand=.018, fall=.036, tip=.048, gorge=.97, notch=.003, soft=True), ("inner",), more)


def granny_summer(body):
    """街坊老太太夏天：斜襟短袖布衫，和老年阿蘅一个裁法，素一档，不插红簪子。"""
    return W.girl_old(body, thin=True, stick=False)


# —————————————————————————— 冬天

def hood(s, C, slot="top", big=1.0, trim=None):
    """放下来的帽子：领口后头垂着的一只口袋，前头两边收窄，接到锁骨上。截面是一个压扁的圈，朝上那面塌进去一道，那是帽口。
    trim：帽口镶的一圈毛边用哪个颜色。"""
    k = s.H / 1.70 * big
    n, m = 96, 34
    ring = C[2]
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(ring, axis=0), axis=1))])
    t = np.linspace(.035, .965, n)
    p = gaussian_filter1d(np.stack([np.interp(t * d[-1], d, ring[:, c]) for c in range(3)], 1), 3, axis=0, mode="nearest")
    o = unit((p - ring.mean(0)) * [1, 0, 1])
    o = unit(gaussian_filter1d(o, 4, axis=0, mode="nearest"))
    b = np.sin(np.pi * np.clip(t, 0, 1)) ** 2.4
    b = np.clip(b * 1.06, 0, 1)
    end = np.clip(np.minimum(t - t[0], t[-1] - t) / .05, 0, 1) ** .5
    a = np.linspace(-np.pi, np.pi, m, endpoint=False)  # 0 朝外，正数朝上
    thick, tall = (.010 + .030 * b) * k * np.maximum(end, .08), (.016 + .058 * b) * k * np.maximum(end, .08)
    c = p + o * (thick * .95 + .004)[:, None] + np.array([0, 1.0, 0]) * ((.014 - .042 * b) * k)[:, None]
    ca, sa = np.sign(np.cos(a)) * np.abs(np.cos(a)) ** .85, np.sin(a)
    dip = np.exp(-((a - np.pi * .52) / .42) ** 2)  # 帽口塌下去
    up = tall[:, None] * sa[None] - (.030 * k * b)[:, None] * dip[None]
    fold = 1 + .07 * np.sin(2 * a[None] + t[:, None] * 17) + .05 * np.sin(3 * a[None] - t[:, None] * 23)
    X = c[:, None] + o[:, None] * (thick[:, None] * ca[None] * fold)[..., None] + np.array([0, 1.0, 0]) * (up * fold)[..., None]
    X[..., 2] -= (b[:, None] * (.018 * k) * np.clip(-sa, 0, 1)[None])  # 底下的尖往后坠
    X = D.clear(X, True, D.Hull([W.shell(C, False)]), .004)
    X = gaussian_filter(X, (1.5, .8, 0), mode=("nearest", "wrap", "nearest"))
    out = [piece("collar_hood", X, True, slot, (3, 2), relief=lambda s_, r, W_, H: seam(r - H * .5) + stitch(r - H * .5 - .004, s_, on=np.ones_like(s_ * r)))]
    if trim:
        i = int(np.argmin(np.abs(a - .62)))
        line = X[3:-3, i]
        out.append(piece("collar_fur", fur(line, .013 * k), True, trim, (1, 1)))
    return out


def fur(line, r, m=16, seed=4):
    """毛领、毛边：一条粗细不匀、一簇一簇的管子。"""
    q = np.random.default_rng(seed)
    p = W.piping(line, r, n=m)
    c = p.mean(1, keepdims=True)
    w = gaussian_filter(q.normal(0, 1, p.shape[:2]), (1.0, .7), mode=("nearest", "wrap"))
    end = np.clip(np.minimum(np.arange(len(p)), len(p) - 1 - np.arange(len(p))) / 3, .15, 1)[:, None, None]
    return c + (p - c) * (1 + .42 * w / w.std() * .5)[..., None] * end


def toggles(c, rows, k, half=.052):
    """牛角扣：一边一块皮三角，一根绳从这头绕到那头，中间横着一枚木头扣。"""
    out = []
    at = lambda x, y: c.at(*c.uv(np.asarray(x, float), np.asarray(y, float)))
    for i, y in enumerate(rows):
        for j, sg in enumerate((1, -1)):
            out.append(piece("placket_tog%d%d" % (i, j), W.patch(c, sg * half * k, y - .013 * k, .030 * k, .026 * k, .0036, round_=.25, n=7, m=9), False, "leather", (1, 1), flip=False, relief=W.flap_relief))
            for z, dy in enumerate((-.0042, .0042)):
                x = np.linspace(half, .004, 12) * sg * k
                p, n = at(x, np.full(12, y + dy * k))
                out.append(piece("zip_cord%d%d%d" % (i, j, z), W.piping(p + n * .0062, .0019 * k, n=6), True, "leather", (1, 1), flat=True))
        p, n = at(np.linspace(-.024, .024, 13) * k, np.full(13, y))
        n = n.mean(0)
        t = np.linspace(-1, 1, 13)
        r = .0064 * k * np.sqrt(np.clip(1 - np.abs(t) ** 3.2, .02, 1)) * (1 - .22 * t)  # 一头粗一头细，像牛角
        x = unit(p[-1] - p[0])
        y_ = np.cross(n, x)
        a = np.linspace(-np.pi, np.pi, 10, endpoint=False)[:, None]
        mid = p.mean(0) + n * .0125 * k
        out.append(piece("zip_horn%d" % i, np.stack([mid + x * u * .024 * k + (n * np.cos(a) + y_ * np.sin(a)) * q for u, q in zip(t, r)]), True, "metal", (1, 1), flat=True))
    return out


def mittens(s, C, k):
    """孩子的手闷子：一根绳挂在脖子上，两只垂在身子两边。"""
    c, out = Cloth(C, False), []
    H = c.down[-1]
    for j, sg in enumerate((1, -1)):
        side = .150 * k
        t = np.linspace(0, 1, 40)
        p, n = c.at(*c.uv(sg * (.040 + (side - .040 * k) * t ** 1.4) * 1.0, .020 * k + (H * .80 - .020 * k) * t))
        p = gaussian_filter1d(p + n * .012 * k, 2, axis=0, mode="nearest")
        out.append(piece("strap_cord%d" % j, W.piping(p, .0030 * k, n=7), True, "extra", (2, 1), flat=True))
        q, nn = p[-1], unit(n[-6:].mean(0) * [1, 0, 1])
        x = np.cross([0, 1.0, 0], nn)
        a = np.linspace(-np.pi, np.pi, 22, endpoint=False)
        v = np.linspace(0, 1, 20)
        w = np.interp(v, [0, .04, .22, .30, .55, .85, 1], [.55, .80, .80, .86, 1.0, .84, .03])
        X = np.stack([q + nn * .010 * k + np.array([0, -1.0, 0]) * u * .105 * k + (x * np.cos(a)[:, None] * .034 + nn * np.sin(a)[:, None] * .019) * z * k for u, z in zip(v, w)])
        out.append(piece("strap_mitt%d" % j, X, True, "extra", (1, 1), relief=lambda s_, r, W_, H_: .0012 * W.bump((s_ / .0055) % 1 - .5, .5) * (r < .24 * H_) + .0010 * W.bump((r / .0060) % 1 - .5, .5) * (r >= .24 * H_)))
        th = np.stack([q + nn * .010 * k + (x * -sg * (.026 + .016 * u) + np.array([0, -1.0, 0]) * (.044 + .030 * u) + (x * np.cos(a)[:, None] * .012 + nn * np.sin(a)[:, None] * .011) * np.sqrt(max(1 - u ** 3, .01))) * k for u in np.linspace(0, 1, 9)])
        out.append(piece("strap_thumb%d" % j, th, True, "extra", (1, 2), flat=True))
    return out


def down_relief(pitch):
    """羽绒服的绗线：和 puffed 的格子对齐，线上一道窄沟、一趟针脚；前襟一条拉链。"""
    def f(s, r, W_, H):
        n = max(2, round(H / pitch))
        k = (r / H * n + .5) % 1 - .5
        d = k * H / n
        return seam(d) * 1.2 + stitch(d - .0025, s, on=np.ones_like(s * r)) - .0010 * W.bump(np.minimum(s, W_ - s) - .012, .002)
    return f


def girl_young_winter(body):
    """阿蘅二十来岁的冬天：燕麦色牛角扣大衣，帽子放下来，大红毛线围巾，格子裙摆露一截，黑连裤袜，短靴。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.66
        c = Cloth(C, False)
        out = toggles(c, np.array([.150, .262, .374, .486]) * k, k)
        for j, sd in enumerate((.118, -.118)):
            out.append(piece("placket_pocket%d" % j, W.patch(c, sd * k, .425 * k, .125 * k, .140 * k, .0046, round_=.10), False, "top", (1, 1), relief=W.flap_relief, flip=False))
            out.append(piece("placket_flap%d" % j, W.patch(c, sd * k, .415 * k, .132 * k, .046 * k, .0090, round_=.14), False, "trim", (1, 1), relief=W.flap_relief, flip=False))
        for n, S in (("l", SL), ("r", SR)):
            out.append(piece("sleevecuff_" + n, gaussian_filter1d(W.cuff(S, .900, .945, .0050), .8, axis=0), True, "trim", (2, 6), relief=lambda s_, r_, W_, H_: stitch(np.minimum(r_, H_ - r_) - .004, s_)))
        out += hood(s, C) + W.scarf(s, C)
        return out + [piece("hairpin_%d" % i, q, True, "stripe", (1, 1), flat=True) for i, q in enumerate(W.hairpins(s, [(47, 30, 72, 14), (50, 13, 69, 31)]))]
    return W._suit(body, True,
                   dict(kind="skirt", stuff="crepe", rise=.105, hem=1.14, flare=.25, pleats=22, deep=.021, keep=.16, shoes="boot"),
                   dict(hem=.06, dip=.020, roll=.050, show=.25, ease=lerp([0, .3, .6, .95, 1], [.005, .006, .007, .010, .008])),
                   dict(stuff="wool", hem=-.130, open=.3, shut=1, nip=W.WAIST - .06, hold=.35, slack=1.0, gravity=.6, cap=.18, lip=True, broad=lerp([0, .62, 1], [1, 1.0, 1.04]), relief=lambda s, r, W_, H: seam(s - W_ * .5) + seam(s - W_ * .27) + seam(s - W_ * .73) + seam(r - .118 - .012 * np.cos(s / W_ * 2 * np.pi)) + stitch(r - .124 - .012 * np.cos(s / W_ * 2 * np.pi), s) + stitch(H - r - .014, s) + stitch(np.minimum(s, W_ - s) - .010, r),
                        limp=lerp([0, .15, .42, .56, .75, 1], [1, 1.0, 1.03, 1.03, 1.01, 1.0]), arm=lambda s, r, W_, H: seam(s - W_ * .02) + seam(s - W_ * .30),
                        ease=lerp([0, .10, .25, .42, .55, .75, 1], [.005, .008, .016, .018, .022, .044, .062]), sleeve=lerp([0, .09, .18, .5, .9, 1], [.001, .002, .008, .012, .014, .016])),
                   None, None, ("inner",), more)


def boy_young_winter(body):
    """小满二十来岁的冬天：墨青短羽绒服，一格一格鼓着，帽子放下来，拉链拉到胸口，灰毛衣，深色牛仔裤卷着边，高帮鞋。领子高，耳机挂不住，收起来了。"""
    pitch = .072
    def more(s, C, K, SL, SR):
        k = s.H / 1.76
        out = []
        for i, u in enumerate((.004, .996)):
            out.append(piece("zip_%d" % i, W.ribbon(C, False, [(u, .05), (u, .985)], .012, .003), False, "metal", (4, 2), flip=False, relief=lambda s_, r, W_, H: .0014 * W.bump((r / .0042) % 1 - .5, .4)))
        for n, S in (("l", SL), ("r", SR)):
            out.append(piece("sleevecuff_" + n, gaussian_filter1d(W.cuff(S, .945, 1.0, .0040), .8, axis=0), True, "trim", (3, 4), relief=lambda s_, r_, W_, H_: .0012 * W.bump((s_ / .0060) % 1 - .5, .5)))
        c = Cloth(C, False)
        out.append(piece("placket_tab", W.patch(c, .110 * k, .190 * k, .030 * k, .018 * k, .0060, round_=.1), False, "stripe", (3, 3), flip=False))
        for n, L in zip("lr", s.legs):
            q = gaussian_filter1d(W.cuff(gaussian_filter(L, (3, 6, 0), mode=("nearest", "wrap", "nearest")), .910, 1.0, .0055), 1.0, axis=0)
            out.append(piece("legcuff_" + n, q, True, "extra", (3, 5), hang=lambda x: s.J["kn_l"][1] - x[:, 1], relief=lambda s_, r_, W_, H_: stitch(H_ - r_ - .006, s_, on=np.ones_like(s_ * r_))))
        return out + hood(s, C)
    return W._suit(body, False,
                   dict(stuff="wool", rise=.10, hem=-.010, floor=.050, cut=.93, sink=.0, wide=1.0, relief=W.jean_relief, cuffed=.935, shoes="hitop", gravity=1.5, ease=lerp([0, .15, .3, .55, .8, 1], [.002, .004, .005, .007, .007, .007]),
                        slack=lerp([0, .15, .5, .6, 1], [1, 1.0, 1.02, 1.01, 1.02])),
                   dict(hem=.060, dip=.030, roll=.050, ease=lerp([0, .3, .6, .95, 1], [.006, .008, .010, .014, .011])),
                   dict(stuff="wool", hem=-.010, open=5.0, cap=.24, lip=True, puff=(pitch, .013), relief=down_relief(pitch), arm=down_relief(pitch), limp=lerp([0, 1], [1, 1.02]),
                        ease=lerp([0, .12, .3, .5, .75, .92, 1], [.008, .014, .026, .030, .030, .022, .012]), sleeve=lerp([0, .09, .18, .5, .9, 1], [.002, .006, .016, .020, .020, .010])),
                   None, None, ("inner",), more, {})


def girl_middle_winter(body, stick=True):
    """中年阿蘅的冬天：酒红长羽绒服到大腿，帽口一圈毛边，米白围巾，深色长裤，短靴样子的皮鞋。"""
    pitch = .088
    def more(s, C, K, SL, SR):
        k = s.H / 1.64
        out = [piece("zip_0", W.ribbon(np.concatenate([C[:, -30:-1], C[:, 1:30]], 1), False, [(.5, .03), (.5, .985)], .026, .0055, n=90), False, "trim", (3, 1), flip=False, relief=lambda s_, r, W_, H: stitch(np.minimum(s_, W_ - s_) - .004, r))]
        c = Cloth(C, False)
        for i, y in enumerate(np.linspace(.10, .56, 6) * k):
            out.append(piece("zip_btn%d" % i, W.stud(c, .002, y, .0072 * k, .0100, "rivet"), True, "metal", (1, 1), flat=True))
        for n, S in (("l", SL), ("r", SR)):
            out.append(piece("sleevecuff_" + n, gaussian_filter1d(W.cuff(S, .945, 1.0, .0040), .8, axis=0), True, "trim", (3, 4), relief=lambda s_, r_, W_, H_: .0012 * W.bump((s_ / .0060) % 1 - .5, .5)))
        return out + hood(s, C, trim="extra") + W.scarf(s, C) + (W.hairstick(s, "side") if stick else [])
    return W._suit(body, True, dict(W.TROUSERS, shoes="pump", stuff="crepe", rise=.115, gravity=2.0, ease=lerp([0, .15, .3, .55, .8, 1], [.003, .006, .010, .014, .017, .018])),
                   dict(hem=.09, dip=.020, roll=.050, show=.25, ease=lerp([0, .3, .6, .95, 1], [.006, .007, .009, .013, .010])),
                   dict(stuff="wool", hem=-.170, open=.3, lip=True, cap=.24, puff=(pitch, .010), relief=down_relief(pitch), arm=down_relief(pitch), gravity=.6, hold=.4, nip=.50, slack=1.0, limp=lerp([0, 1], [1, 1.02]),
                        ease=lerp([0, .11, .24, .38, .50, .65, .82, 1], [.005, .008, .012, .010, .004, .013, .024, .030]), sleeve=lerp([0, .09, .18, .5, .9, 1], [.001, .003, .008, .010, .010, .006])),
                   None, None, ("inner",), more)


def boy_middle_winter(body):
    """中年小满的冬天：炭灰呢子大衣到大腿，青围巾，毛衣，深色长裤，皮鞋。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.74
        c = Cloth(C, False)
        out = [piece("zip_btn%d" % i, W.stud(c, .022 * k, y * c.down[-1], .0118 * k, .0055), True, "metal", (1, 1), flat=True) for i, y in enumerate((.40, .54, .68))]
        for j, sd in enumerate((.150, -.150)):
            out.append(piece("placket_flap%d" % j, W.patch(c, sd * k, .60 * c.down[-1], .130 * k, .050 * k, .0050, tilt=.08 * np.sign(sd), round_=.12), False, "trim", (1, 1), relief=W.flap_relief, flip=False))
        for n, S in (("l", SL), ("r", SR)):
            q = Cloth(S, True)
            for i in range(3):
                out.append(piece("sleevebtn%d_%s" % (i, n), W.stud(q, (.68 if n == "l" else .32) * ends(S, True, -8), -(.022 + .020 * i) * k, .0070 * k, .0035), True, "metal", (1, 1), flat=True))
        return out + W.scarf(s, C)
    return W._suit(body, False, dict(W.TROUSERS, shoes="derby", relief=W.jean_relief, ease=lerp([0, .15, .3, .55, .8, 1], [.004, .009, .013, .019, .022, .023])), dict(hem=.02, dip=.046, show=.55, ease=lerp([0, .3, .6, .95, 1], [.006, .008, .012, .016, .012])),
                   dict(stuff="wool", hem=-.200, open=.3, lip=True, cap=.24, hold=.45, nip=.55, gravity=.7, slack=1.0, pocket=(.125, .50), buttons=(), ease=lerp([0, .12, .3, .48, .7, 1], [.006, .010, .024, .026, .034, .050]), sleeve=lerp([0, .09, .18, .5, .9, 1], [.002, .004, .011, .014, .014, .015])),
                   dict(low=.34, neck=60), dict(wide=.082, stand=.026, fall=.044, tip=.062), ("inner",), more)


def _kid(body, girl, coat, more, shoes):
    """孩子的冬衣：棉袄加棉裤，照 1.7 米的人写尺寸，自己缩。"""
    k = float(np.asarray(body["v"])[:, 1].max()) / 1.70
    q = lambda f: (lambda v: f(v) * k)
    coll = coat.pop("coll", (None, None))
    coat = dict(coat, hem=coat["hem"] * k, ease=q(coat["ease"]), sleeve=q(coat["sleeve"]))
    if coat.get("puff"):
        coat["puff"] = (coat["puff"][0] * k, coat["puff"][1] * k)
    return W._suit(body, girl, dict(W.TROUSERS, rise=.10 * k, hem=-.018, cut=.97, sink=.008, shoes=shoes, ease=q(lerp([0, .15, .3, .55, .8, 1], [.008, .018, .030, .040, .042, .038]))),
                   dict(hem=.04 * k, dip=W.NECK, show=.20, ease=q(lerp([0, 1], [.006, .012]))), coat, *coll, ("inner",), more)


def bows(s):
    """羊角辫上的两个蝴蝶结。"""
    out = []
    for sg in (1, -1):
        at = W.head_at(s, 112 * sg, 27, .36)
        o = unit((at - s.b["skull"][0]) * [1, .3, 1])
        x = unit(np.cross([0, 1.0, 0], o))
        out += [piece("hairbow%d_%d" % (sg, i), q, True, "accent", (1, 1)) for i, q in enumerate(W.bow(at + o * .006 + np.array([0, .014, 0]), x + np.array([0, .25, 0]), (0, 1, 0), .058))]
    return out


SOFT = dict(wide=.03, stand=.014, fall=.030, tip=.040, gorge=.97, notch=.004, soft=True)  # 孩子的小翻领


def girl_childhood_autumn(body):
    """童年阿蘅的春秋：杏黄的毛线开衫扣着，里头翻出白衬衫小圆领，梅红灯芯绒裤子，红皮鞋。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.70
        c = Cloth(C, False)
        out = [piece("placket", W.ribbon(np.concatenate([C[:, -30:-1], C[:, 1:30]], 1), False, [(.5, .02), (.5, .985)], .034 * k, .0046 * k, n=80), False, "trim", (3, 1), flip=False, relief=lambda s_, r, W_, H: .0010 * W.bump((r / .0050) % 1 - .5, .5))]
        out += [piece("zip_btn%d" % i, W.stud(c, .001, y, .0125 * k, .0110 * k), True, "accent", (1, 1), flat=True) for i, y in enumerate(np.linspace(.10, .90, 5) * c.down[-1])]
        for j, sd in enumerate((.112, -.112)):
            out.append(piece("placket_pocket%d" % j, W.patch(c, sd * k, .62 * c.down[-1], .098 * k, .100 * k, .0050 * k, round_=.12), False, "top", (1, 1), flip=False, relief=lambda s_, r, W_, H: .0016 * step(.020 - r, .001) + .0010 * W.bump((s_ / .0050) % 1 - .5, .5) * (r < .020)))
        for n, S in (("l", SL), ("r", SR)):
            out.append(piece("sleevecuff_" + n, gaussian_filter1d(W.cuff(S, .925, 1.0, .0040 * k), .8, axis=0), True, "trim", (3, 4), relief=lambda s_, r_, W_, H_: .0012 * W.bump((s_ / .0050) % 1 - .5, .5)))
        return out + bows(s)
    return _kid(body, True, dict(stuff="knit", hem=-.050, open=.3, lip=True, cap=.14, relief=lambda s, r, W_, H: .0016 * step(.034 - (H - r), .002) + .0010 * (H - r < .034) * W.bump((s / .0055) % 1 - .5, .5), arm=arm_relief, coll=(dict(low=.055, neck=14, lapel=False), dict(SOFT, fall=.034, tip=.044)),
                                 ease=lerp([0, .12, .3, .5, .85, 1], [.007, .012, .026, .036, .040, .028]), sleeve=lerp([0, .09, .18, .5, .85, 1], [.002, .006, .016, .022, .023, .016])), more, "mary")


def boy_childhood_autumn(body):
    """童年小满的春秋：青色的小夹克，拉链拉到胸口，领子、袖口、下摆是藏青罗纹，里头白背心领，灯芯绒长裤，球鞋。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.70
        c = Cloth(C, False)
        rib = lambda s_, r_, W_, H_: .0012 * W.bump((s_ / .0050) % 1 - .5, .5)
        out = [piece("zip_%d" % i, W.ribbon(C, False, [(u, .22), (u, .985)], .010 * k, .003 * k), False, "metal", (4, 2), flip=False, relief=lambda s_, r, W_, H: .0014 * W.bump((r / .0042) % 1 - .5, .4)) for i, u in enumerate((.004, .996))]
        out.append(piece("zip_pull", W.patch(c, .002, .22 * c.down[-1] + .010 * k, .010 * k, .030 * k, .0085 * k, round_=.3), False, "metal", (1, 1), flip=False))
        for j, sd in enumerate((.118, -.118)):
            out.append(piece("placket_pocket%d" % j, W.patch(c, sd * k, .56 * c.down[-1], .016 * k, .125 * k, .0040 * k, tilt=.42 * np.sign(sd), round_=.06), False, "trim", (1, 1), flip=False, relief=W.flap_relief))
        for n, S in (("l", SL), ("r", SR)):
            out.append(piece("sleevecuff_" + n, gaussian_filter1d(W.cuff(S, .925, 1.0, .0040 * k), .8, axis=0), True, "trim", (3, 4), relief=rib))
        return out
    return _kid(body, False, dict(stuff="wool", hem=-.035, open=.3, lip=True, cap=.14, relief=lambda s, r, W_, H: seam(s - W_ * .27) + seam(s - W_ * .73) + seam(r - .085) + .0018 * step(.034 - (H - r), .002) + .0010 * (H - r < .034) * W.bump((s / .0060) % 1 - .5, .5), arm=arm_relief, coll=(dict(low=.22, neck=40, lapel=False), dict(SOFT, gorge=.45)),
                                  ease=lerp([0, .12, .3, .5, .85, 1], [.008, .013, .030, .042, .048, .032]), sleeve=lerp([0, .09, .18, .5, .85, 1], [.003, .007, .019, .026, .027, .018])), more, "sneaker")


def girl_childhood_winter(body):
    """童年阿蘅的冬天：梅红的小棉袄一格格鼓着，帽口一圈白毛边，脖子上挂着一副毛线手闷子，深蓝棉裤，红棉鞋。"""
    pitch = .082
    def more(s, C, K, SL, SR):
        k = s.H / 1.70
        mid = np.concatenate([C[:, -30:-1], C[:, 1:30]], 1)
        out = [piece("zip_0", W.ribbon(mid, False, [(.5, .03), (.5, .985)], .034 * k, .0080 * k, n=80), False, "trim", (3, 1), flip=False, relief=lambda s_, r, W_, H: stitch(np.minimum(s_, W_ - s_) - .003, r))]
        c = Cloth(C, False)
        for i, y in enumerate(np.linspace(.13, .84, 5) * c.down[-1]):
            out.append(piece("zip_btn%d" % i, W.stud(c, .001, y, .0130 * k, .0150 * k), True, "inner", (1, 1), flat=True))
        for n, S in (("l", SL), ("r", SR)):
            out.append(piece("sleevecuff_" + n, gaussian_filter1d(W.cuff(S, .925, 1.0, .0060 * k), .8, axis=0), True, "extra", (3, 4), relief=lambda s_, r_, W_, H_: .0012 * W.bump((s_ / .0050) % 1 - .5, .5)))
        return out + bows(s) + hood(s, C, trim="paper") + mittens(s, C, k)
    return _kid(body, True, dict(stuff="wool", hem=-.075, open=.3, lip=True, cap=.14, puff=(pitch, .020), relief=down_relief(pitch * .58), arm=down_relief(pitch * .58), gravity=.6,
                                 ease=lerp([0, .12, .3, .5, .75, 1], [.010, .020, .040, .050, .054, .040]), sleeve=lerp([0, .09, .18, .5, .85, 1], [.004, .010, .024, .032, .032, .018])), more, "mary")


def boy_childhood_winter(body):
    """童年小满的冬天：军绿的小棉大衣，栽绒领子翻着，两排扣，青围巾，藏青棉裤，球鞋。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.70
        c = Cloth(C, False)
        H = c.down[-1]
        out = []
        for i, y in enumerate((.20, .38, .56, .74)):
            for j, sd in enumerate((.058, -.058)):
                out.append(piece("zip_btn%d%d" % (i, j), W.stud(c, sd * k, y * H, .0150 * k, .0070 * k), True, "metal", (1, 1), flat=True))
        for j, sd in enumerate((.150, -.150)):
            out.append(piece("placket_flap%d" % j, W.patch(c, sd * k, .60 * H, .130 * k, .056 * k, .0070 * k, tilt=.06 * np.sign(sd), round_=.14), False, "trim", (1, 1), relief=W.flap_relief, flip=False))
        for n, S in (("l", SL), ("r", SR)):
            out.append(piece("sleevecuff_" + n, gaussian_filter1d(W.cuff(S, .890, 1.0, .0070 * k), .8, axis=0), True, "leather", (2, 4)))
        ring = C[3]
        o = unit((ring - ring.mean(0)) * [1, 0, 1])
        line = ring[6:-6] + o[6:-6] * .016 * k + np.array([0, .016 * k, 0])  # 栽绒领：一圈厚绒卷
        out.append(piece("collar_fur", fur(line[::2], .030 * k, m=18), True, "leather", (1, 1)))
        return out + W.scarf(s, C)
    return _kid(body, False, dict(stuff="wool", hem=-.150, open=.3, lip=True, cap=.14, gravity=.7, relief=lambda s, r, W_, H: seam(s - W_ * .5) + seam(s - W_ * .27) + seam(s - W_ * .73) + stitch(H - r - .012, s) + stitch(np.abs(np.minimum(s, W_ - s) - .050), r),
                                  arm=arm_relief, ease=lerp([0, .12, .3, .5, .75, 1], [.010, .018, .038, .048, .058, .072]), sleeve=lerp([0, .09, .18, .5, .85, 1], [.004, .010, .024, .032, .032, .030])), more, "sneaker")
