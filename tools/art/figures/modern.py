"""街坊的「现在」（2010 年以后）：同一条街换了年代，站着的人也换一身。裁法借 wardrobe.py、seasons.py，这里只定款式和缝在外头的小件。

怎么认出是现在的人：拉链代替扣子，帽衫和羽绒代替棉袄，球鞋配什么都行，衣服松一号，颜色亮一档、大块拼色；
老人穿的是儿女买的：冲锋衣、羽绒坎肩、棒球帽。没有一件印着真牌子。大红和青绿是两个主角的记号，街坊照旧不用。
孩子一年四季的校服还是运动服，冬天外头套羽绒服；照大人裁一身再按骨头改小，见最底下的 main。
"""
import numpy as np
from scipy.interpolate import PchipInterpolator
from scipy.ndimage import gaussian_filter1d

import seasons as Y
import wardrobe as W
import wealth_teen as T
from wardrobe import Cloth, lerp, piece, seam, step, stitch

PLAIN = lambda s, r, W_, H: 0 * s * r
RIB = lambda s, r, W_, H: .0013 * W.bump((s / .0055) % 1 - .5, .5)
JEANS = dict(stuff="wool", rise=.10, hem=-.030, floor=.040, cut=.975, sink=.012, wide=1.0, relief=W.jean_relief, gravity=1.6, shoes="sneaker",
             ease=lerp([0, .15, .3, .55, .8, 1], [.003, .007, .011, .015, .017, .018]), slack=lerp([0, .15, 1], [1, 1.0, 1.015]))
WIDE = dict(JEANS, ease=lerp([0, .15, .3, .55, .8, 1], [.003, .008, .018, .034, .046, .056]))  # 阔腿的


def ribbed(tall):
    """下摆、袖口一圈罗纹，往上收住。"""
    return lambda s, r, W_, H: .0020 * step(tall - (H - r), .003) + .0012 * (H - r < tall) * W.bump((s / .0060) % 1 - .5, .5)


def zips(C, a, b, width=.011, slot="metal"):
    """敞开的拉链：两边门襟各一条牙。"""
    return [piece("zip_%d" % i, W.ribbon(C, False, [(u, a), (u, b)], width, .0028), False, slot, (4, 2), flip=False, relief=lambda s, r, W_, H: .0014 * W.bump((r / .0042) % 1 - .5, .4)) for i, u in enumerate((.004, .996))]


def placket(C, a=.03, b=.985, width=.016, slot="trim"):
    """拉上的拉链：正中一道，外头压着挡风的边。"""
    mid = np.concatenate([C[:, -30:-1], C[:, 1:30]], 1)
    return [piece("zip_0", W.ribbon(mid, False, [(.5, a), (.5, b)], width, .0050, n=100), False, slot, (3, 1), flip=False,
                  relief=lambda s, r, W_, H: .0016 * W.bump((r / .0044) % 1 - .5, .4) * (np.abs(s - W_ / 2) < W_ * .22))]


def cuffs(SL, SR, a=.935, off=.0038, slot="trim", relief=RIB):
    return [piece("sleevecuff_" + n, gaussian_filter1d(W.cuff(S, a, 1.0, off), .8, axis=0), True, slot, (3, 5), relief=relief) for n, S in (("l", SL), ("r", SR))]


def slash(c, side, down, k, slot="trim", long=.13):
    """斜插兜。"""
    return [piece("placket_pocket%d" % j, W.patch(c, sd * k, down, .015 * k, long * k, .0036, tilt=.42 * np.sign(sd), round_=.06), False, slot, (1, 1), flip=False, relief=W.flap_relief) for j, sd in enumerate((side, -side))]


def cords(C, k, slot="paper", long=.15):
    """帽衫领口垂下来的两根抽绳。"""
    c = Cloth(C, False)
    out = []
    for j, sd in enumerate((.040, -.040)):
        t = np.linspace(0, 1, 30)
        u, v = c.uv(np.full(30, sd * k) + .006 * np.sin(t * 5 + j) * k, (.040 + (long + .012 * j) * t) * k)
        p, n = c.at(u, v)
        out.append(piece("frog_cord%d" % j, W.piping(p + n * .0060, .0030 * k), True, slot, (1, 1)))
    return out


def bands(rows, slot="paper", arm=None):
    """一圈一圈的道子：反光条、拼色、条纹。rows 是 [(从几成, 到几成)]。"""
    z = [(slot, a, b, 0, 1) for a, b in rows]
    s = [(slot, a, b, 0, 1) for a, b in (arm if arm is not None else rows)]
    return dict(coat=z, sleeve_l=s, sleeve_r=s)


def shell_of(b, big):
    """照头的大小裁帽子：眉毛往上那半个脑袋的中心和三个半径。"""
    v, eye = np.asarray(b["head"], float), np.asarray(b["eye"], float)
    q = v[v[:, 1] > eye[1] + .012]
    c = np.array([0, eye[1] + .012, (q[:, 2].max() + q[:, 2].min()) / 2])
    return c, np.array([np.abs(q[:, 0]).max(), v[:, 1].max() - c[1], np.ptp(q[:, 2]) / 2]) * 1.03 * big


def ball_cap(b, slot="leather", big=1.10):
    """棒球帽：六片布圆圆地收到顶，前头一块弯檐。"""
    c, R = shell_of(b, big)
    n, m = 72, 17
    az = np.linspace(-np.pi, np.pi, n + 1)
    co, si = np.cos(az), np.sin(az)
    prof = PchipInterpolator([0, .25, .5, .75, 1], [[1.02, .30], [1.06, .60], [.98, .88], [.64, 1.08], [0, 1.14]])
    X = []
    for u in np.linspace(0, 1, m):
        k, y = prof(u)
        X.append(np.stack([si * k, y - .16 * np.maximum(-co, 0) ** 1.5 * (1 - u) + .05 * np.maximum(co, 0) * np.sin(np.pi * u), co * k + .05 * np.maximum(co, 0) * np.sin(np.pi * u)], 1))
    X = np.array(X)
    gore = lambda s, r, W_, H: seam((((s / W_ * 6 + .5) % 1) - .5) * W_ / 6) + stitch(H - r - .012, s, on=np.ones_like(s * r))
    out = [piece("hairpin_cap", c + X[::-1] * R, True, slot, (1, 2), relief=gore)]
    a = np.linspace(-.95, .95, 41)
    rim = np.stack([np.interp(a, az, X[1][:, d]) for d in range(3)], 1)
    w = np.sqrt(np.maximum(1 - (a / .95) ** 2, 0)) ** .7
    V = np.array([rim + np.stack([.02 * a * t, -(.05 * t + .16 * t * (a / .95) ** 2) * w - .02, .74 * t * w], 1) for t in np.linspace(0, 1, 11)])
    out.append(piece("hairpin_peak", c + np.concatenate([V, (V - [0, .030, 0])[::-1]]) * R, False, slot, (2, 1), relief=W.edge_relief))
    t = np.linspace(-np.pi, np.pi, 13)
    top = X[-1].mean(0)
    out.append(piece("hairpin_knob", c + np.array([top + np.stack([np.sin(t) * r, 0 * t + h, np.cos(t) * r], 1) for r, h in ((.0, .03), (.05, .024), (.06, -.02))]) * R, True, slot, (1, 1), flat=True))
    return out


def helmet(b, slot="leather", edge="ink", big=1.17):
    """送餐的半盔：圆壳扣到耳朵上头，前头一弯短檐，帽口一圈黑边，下巴底下一根带子。"""
    c, R = shell_of(b, big)
    n, m = 72, 15
    az = np.linspace(-np.pi, np.pi, n + 1)
    co, si = np.cos(az), np.sin(az)
    t = np.linspace(0, np.pi / 2, m)
    low = .26 - .26 * np.abs(si) ** 3 - .16 * np.maximum(-co, 0) ** 2  # 前头高，耳朵和后脑压得低
    X = np.array([np.stack([si * np.cos(a) ** .72 * 1.08, low * (1 - np.sin(a)) + 1.02 * np.sin(a), co * np.cos(a) ** .72 * 1.05], 1) for a in t])
    ridge = 1 + .035 * np.exp(-(az / .16) ** 2)[None, :, None] * np.sin(np.linspace(0, np.pi, m))[:, None, None]  # 额前正中一道棱
    X = X * ridge
    vents = lambda s, r, W_, H: sum(-.0030 * W.bump(np.abs(s - W_ * (.5 + q)) , .004) * step(r - H * .30, .002) * step(H * .62 - r, .002) for q in (-.12, -.07, .07, .12))  # 两边各两道通风口
    out = [piece("hairpin_cap", c + X[::-1] * R, True, slot, (1, 2), relief=vents)]
    ring = X[0] * R + c
    o = W.unit((ring - ring.mean(0)) * [1, 0, 1])
    q = np.linspace(-np.pi, np.pi, 9)
    out.append(piece("hairpin_rim", np.array([ring + o * (np.cos(a) * .0055) + np.array([0, 1.0, 0]) * np.sin(a) * .0075 for a in q]), True, edge, (1, 2), flat=True))
    a = np.linspace(-.85, .85, 33)
    rim = np.stack([np.interp(a, az, X[1][:, d]) for d in range(3)], 1)
    w = np.sqrt(np.maximum(1 - (a / .85) ** 2, 0)) ** .7
    V = np.array([rim + np.stack([0 * a, -.10 * u * w, .36 * u * w], 1) for u in np.linspace(0, 1, 7)])
    out.append(piece("hairpin_peak", c + np.concatenate([V, (V - [0, .035, 0])[::-1]]) * R, False, edge, (2, 1)))
    return out


# —————————————————————————— 春秋

def man(body):
    """三十来岁的男人：拉链帽衫敞着，里头白 T 恤，直筒牛仔裤，白球鞋。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.70
        c = Cloth(C, False)
        out = zips(C, .05, .985) + Y.hood(s, C, big=1.08) + cords(C, k)
        out += slash(c, .125, .60 * c.down[-1], k, "top", .15)
        return out + cuffs(SL, SR, .925, slot="top")
    return W._suit(body, False, JEANS, dict(hem=-.020, dip=.040, relief=PLAIN, ease=lerp([0, .3, .6, .95, 1], [.006, .009, .016, .024, .022])),
                   dict(stuff="wool", hem=-.045, open=6.0, lip=True, cap=.24, relief=lambda s, r, W_, H: seam(s - W_ * .27) + seam(s - W_ * .73) + ribbed(.052)(s, r, W_, H), arm=Y.arm_relief,
                        ease=lerp([0, .12, .3, .5, .85, 1], [.007, .012, .030, .042, .048, .028]), sleeve=lerp([0, .09, .18, .5, .85, 1], [.002, .006, .016, .023, .023, .010])),
                   None, None, ("inner",), more)


def worker(body):
    """送餐的：防风骑行服拉着拉链，胸口和袖子两道反光条，肩上拼一块深色，深色长裤，运动鞋。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.70
        c = Cloth(C, False)
        out = placket(C, .02, .985) + [piece("collar", W.upright(C, .050, .16), False, "trim", (2, 4), relief=W.edge_relief)]
        out += slash(c, .118, .62 * c.down[-1], k)
        return out + cuffs(SL, SR, .94)
    z = bands([(.44, .50)], "paper", [(.52, .59)])
    z["coat"] = [("trim", 0, .20, 0, 1)] + z["coat"]
    for n in "lr":
        z["sleeve_" + n] = [("trim", 0, .20, 0, 1)] + z["sleeve_" + n]
    return W._suit(body, False, dict(W.TROUSERS, shoes="sneaker"), dict(hem=.02, dip=.045, show=.20, ease=lerp([0, 1], [.004, .008])),
                   dict(stuff="wool", hem=-.055, open=.3, lip=True, cap=.24, relief=lambda s, r, W_, H: seam(r - .20 * H) + seam(r - .44 * H) + seam(r - .50 * H) + ribbed(.030)(s, r, W_, H), arm=Y.arm_relief,
                        ease=lerp([0, .12, .3, .5, .85, 1], [.006, .010, .028, .040, .046, .030]), sleeve=lerp([0, .09, .18, .5, .85, 1], [.002, .005, .014, .020, .021, .012])),
                   None, None, ("inner",), more, z)


def uncle(body):
    """五六十岁的大叔：布面夹克敞着，里头 Polo 衫领子翻出来，两粒扣，深裤，皮鞋。"""
    def more(s, C, K, SL, SR):
        return W.shirt_collar(K, s.H / 1.70, .030, .058) + zips(C, .06, .985, .009) + cuffs(SL, SR, .935, slot="top")
    return W._suit(body, False, dict(W.TROUSERS, shoes="derby"), dict(hem=.022, dip=.045, relief=PLAIN, ease=lerp([0, .3, .6, .95, 1], [.006, .010, .016, .018, .012])),
                   dict(stuff="wool", hem=-.030, open=8.0, lip=True, cap=.24, relief=W.jacket_relief, arm=Y.arm_relief,
                        ease=lerp([0, .12, .3, .5, .85, 1], [.006, .010, .028, .040, .044, .024]), sleeve=lerp([0, .09, .18, .5, .85, 1], [.002, .005, .014, .019, .019, .009])),
                   dict(low=.10, neck=44, lapel=False), dict(wide=.03, stand=.026, fall=.040, tip=.052, gorge=.60, notch=.004, soft=True), ("inner",), more,
                   dict(knit=[("accent", a, a + .020, 0, 1) for a in np.arange(.16, .98, .075)]))


def _vest(body, girl, pants, collar, hem=-.020, pitch=.070):
    """羽绒坎肩套在长袖外头：袖子染成里头那件的颜色。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.66
        c = Cloth(C, False)
        out = placket(C, .02, .985, .018)
        out += collar(s, C, K, k) + slash(c, .118, .62 * c.down[-1], k)
        return out + cuffs(SL, SR, .93, slot="inner", relief=lambda s_, r, W_, H: stitch(r - .005, s_, on=np.ones_like(s_ * r)) + stitch(H - r - .005, s_, on=np.ones_like(s_ * r)))
    arm = [("inner", 0, 1, 0, 1)]
    return W._suit(body, girl, pants, dict(hem=.02, dip=.035, show=.25, ease=lerp([0, 1], [.004, .008])),
                   dict(stuff="wool", hem=hem, open=.3, lip=True, cap=.12, vest=True, puff=(pitch, .011), relief=Y.down_relief(pitch), arm=Y.arm_relief, gravity=.6, limp=lerp([0, .5, 1], [1, 1.05, 1.03]),
                        ease=lerp([0, .12, .3, .5, .75, 1], [.008, .012, .024, .032, .036, .034]), sleeve=lerp([0, .09, .18, .5, .9, 1], [.001, .003, .010, .016, .017, .014])),
                   None, None, ("inner",), more, dict(sleeve_l=arm, sleeve_r=arm))


def grandpa(body):
    """遛弯的老头：羽绒坎肩，格子衬衫，深色休闲裤，软底鞋。棒球帽在 looks.py 里给。"""
    return _vest(body, False, dict(W.TROUSERS, shoes="sneaker"), lambda s, C, K, k: [piece("collar", W.upright(C, .038, .10), False, "trim", (2, 4), relief=W.edge_relief)])


def granny(body):
    """老太太：羽绒坎肩长一点，里头碎花衫，脖子上一条小丝巾，软底鞋。"""
    return _vest(body, True, dict(W.TROUSERS, shoes="cloth"), lambda s, C, K, k: W.scarf(s, C), hem=-.060, pitch=.064)


def woman(body):
    """二三十岁的女人：燕麦色长开衫敞着，里头白 T 恤，阔腿牛仔裤，小白鞋。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.62
        c = Cloth(C, False)
        out = [piece("placket_%d" % i, W.ribbon(C, False, [(u, .004), (u, .985)], .034, .0040, n=140), False, "trim", (3, 1), flip=False, relief=lambda s_, r, W_, H: .0010 * W.bump((s_ / .0050) % 1 - .5, .5)) for i, u in enumerate((.010, .990))]
        for j, sd in enumerate((.150, -.150)):
            out.append(piece("placket_pocket%d" % j, W.patch(c, sd * k, .60 * c.down[-1], .110 * k, .120 * k, .0046, round_=.10), False, "top", (1, 1), flip=False, relief=lambda s_, r, W_, H: .0016 * step(.018 - r, .001) + .0010 * W.bump((s_ / .0050) % 1 - .5, .5) * (r < .018)))
        return out + cuffs(SL, SR, .92, .0042)
    knit = W.knit_relief(.050)
    return W._suit(body, True, WIDE, dict(hem=.030, dip=.045, relief=PLAIN, ease=lerp([0, .3, .6, .95, 1], [.005, .007, .012, .016, .012])),
                   dict(stuff="knit", hem=-.230, open=10.0, lip=True, cap=.20, relief=knit, arm=knit, hold=.3, nip=.5, ease=lerp([0, .12, .3, .5, .75, 1], [.006, .010, .022, .026, .034, .038]), sleeve=lerp([0, .09, .18, .5, .9, 1], [.002, .005, .014, .021, .024, .014])),
                   None, None, ("inner",), more)


def aunt(body):
    """跳广场舞的大姨：冲锋衣拉到领口，肩膀和袖子上半截拼一块浅的，帽子放在背后，绸丝巾，深裤，运动鞋。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.60
        c = Cloth(C, False)
        return placket(C, .03, .985, .017) + Y.hood(s, C, slot="trim") + W.scarf(s, C) + slash(c, .118, .60 * c.down[-1], k) + cuffs(SL, SR, .94, relief=PLAIN)
    yoke = [("trim", 0, .24, 0, 1)]
    return W._suit(body, True, dict(W.TROUSERS, shoes="sneaker"), dict(hem=.05, dip=.035, show=.20, ease=lerp([0, 1], [.004, .008])),
                   dict(stuff="wool", hem=-.080, open=.3, lip=True, cap=.20, relief=lambda s, r, W_, H: seam(r - .24 * H) + seam(s - W_ * .27) + seam(s - W_ * .73) + stitch(H - r - .014, s), arm=Y.arm_relief,
                        ease=lerp([0, .12, .3, .5, .75, 1], [.006, .010, .025, .031, .034, .036]), sleeve=lerp([0, .09, .18, .5, .9, 1], [.002, .005, .014, .020, .021, .014])),
                   None, None, ("inner",), more, dict(coat=yoke, sleeve_l=[("trim", 0, .30, 0, 1)], sleeve_r=[("trim", 0, .30, 0, 1)]))


def pupil(body):
    """小学生的运动服校服，合身的，拉链拉到胸口。道子的画法在 wealth_teen.py。照大人裁，再改小给孩子（main）。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.70
        c = Cloth(C, False)
        out = [piece("zip_%d" % i, W.ribbon(C, False, [(u, .26), (u, .985)], .010 * k, .003 * k), False, "metal", (4, 2), flip=False, relief=lambda s_, r, W_, H: .0014 * W.bump((r / .0042) % 1 - .5, .4)) for i, u in enumerate((.004, .996))]
        return out + slash(c, .118, .58 * c.down[-1], k) + cuffs(SL, SR, .925)
    z = dict(T._stripes())
    for n, u in (("l", .75), ("r", .25)):
        z["leg_" + n] = [("paper", 0, 1, u - .035, u + .035)]
    return T._tracksuit(body, False, more, "sneaker", .26, dict(ease=lerp([0, 1], [.006, .012])), z)


# —————————————————————————— 夏天

def man_summer(body):
    """大 T 恤、到膝盖的短裤、球鞋，短袜露一道边。"""
    def more(s, K, C, SL, SR):
        k = s.H / 1.70
        return [piece("neckband", gaussian_filter1d(W.cuff(K, 0, .040, .0040 * k), 1.0, axis=0), True, "top", (3, 4), relief=RIB)] + [Y.sleeve_hem(S, n, "top", .09, .0034) for n, S in (("l", SL), ("r", SR))]
    return W._young(body, False, dict(slot="top", hem=-.070, neck=.006, dip=.030, ease=lerp([0, .3, .6, 1], [.005, .014, .022, .026])), dict(ease=lerp([0, .09, .18, .4, .55, 1], [.003, .008, .024, .038, .044, .046]), loose=True, short=.47),
                    dict(kind="shorts", rise=.115, sock=.30, shoes="sneaker", ease=lerp([0, .15, .3, .6, 1], [.006, .016, .030, .040, .042])), None, more, dict(shirt=[("accent", .36, .46, .36, .64)]))


def _polo(body, girl, paint, pants, hem, k_=1.70):
    """短袖翻领衫：领口两粒扣，袖口、下摆平车。"""
    def more(s, C, K, SL, SR):
        k = s.H / k_
        out = Y.buttons(Cloth(C, False), .006 * k, np.array([.060, .110]) * k, k)
        out.append(piece("placket", W.ribbon(np.concatenate([C[:, -30:-1], C[:, 1:30]], 1), False, [(.5, .01), (.5, .25)], .026 * k, .0026, n=60), False, "top", (3, 1), flip=False, relief=lambda s_, r, W_, H: stitch(np.minimum(s_, W_ - s_) - .003, r, on=np.ones_like(s_ * r))))
        out.append(piece("placket1", W.ribbon(np.concatenate([C[:, -30:-1], C[:, 1:30]], 1), False, [(.5, .24), (.5, .99)], .008 * k, .0014, n=90), False, "top", (3, 1), flip=False))  # 套头的：门襟往下没有缝，盖住
        return out + [Y.sleeve_hem(S, n, "trim", .09) for n, S in (("l", SL), ("r", SR))]
    return W._suit(body, girl, pants, dict(hem=.02, dip=.045, show=.22, ease=lerp([0, 1], [.004, .007]), relief=PLAIN),
                   dict(stuff="crepe", hem=hem, open=.3, lip=True, short=Y.SHORT, cap=.62, relief=lambda s, r, W_, H: seam(s - W_ * .27) + seam(s - W_ * .73) + stitch(H - r - .012, s), arm=Y.arm_relief,
                        ease=lerp([0, .12, .3, .5, .75, 1], [.005, .009, .022, .030, .032, .030]), sleeve=Y.AIRY),
                   dict(low=.05, neck=13, lapel=False), dict(wide=.02, stand=.020, fall=.038, tip=.052, gorge=.97, notch=.004, soft=True), ("inner",), more, paint)


def worker_summer(body):
    """送餐的夏天：短袖翻领衫，胸口一道反光条，肩上拼深色。"""
    z = bands([(.44, .49)], "paper", [])
    z["coat"] = [("trim", 0, .20, 0, 1)] + z["coat"]
    z["sleeve_l"] = z["sleeve_r"] = [("trim", 0, .36, 0, 1)]
    return _polo(body, False, z, dict(W.TROUSERS, shoes="sneaker"), -.045)


def uncle_summer(body):
    """大叔夏天：横条纹的 Polo 衫，深色长裤，皮鞋。"""
    rows = [("accent", a, a + .022, 0, 1) for a in np.arange(.30, .95, .085)]
    return _polo(body, False, dict(coat=rows, sleeve_l=[("accent", .5, .56, 0, 1), ("accent", .74, .80, 0, 1)], sleeve_r=[("accent", .5, .56, 0, 1), ("accent", .74, .80, 0, 1)]), dict(W.TROUSERS, shoes="derby"), -.020)


def grandpa_summer(body):
    """老头夏天：速干的翻领短袖，领子、肩上拼一块深的，长裤，软底鞋，棒球帽。"""
    yoke = [("trim", 0, .17, 0, 1)]
    return _polo(body, False, dict(coat=yoke, sleeve_l=[("trim", 0, .30, 0, 1)], sleeve_r=[("trim", 0, .30, 0, 1)]), dict(W.TROUSERS, shoes="sneaker"), -.030, 1.66)


def aunt_summer(body):
    """跳广场舞的大姨夏天穿队服：亮颜色的翻领短袖，胸前两道边，白裤子，运动鞋。"""
    sash = [("paper", .30, .35, 0, 1), ("accent", .37, .40, 0, 1)]
    return _polo(body, True, dict(coat=sash, sleeve_l=[("paper", .62, .72, 0, 1)], sleeve_r=[("paper", .62, .72, 0, 1)]), dict(WIDE, stuff="crepe", relief=lambda s, r, W_, H: seam(s - W_ * .02), shoes="sneaker"), -.030, 1.60)


def woman_summer(body):
    """宽松的短袖衬衫，垂坠的阔腿裤，小白鞋。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.62
        c = Cloth(C, False)
        return Y.buttons(c, .010 * k, np.array([.14, .30, .46, .62, .78]) * c.down[-1], k) + [Y.sleeve_hem(S, n, "top", .14) for n, S in (("l", SL), ("r", SR))]
    return W._suit(body, True, dict(WIDE, stuff="crepe", relief=lambda s, r, W_, H: seam(s - W_ * .02)), dict(hem=.05, dip=.045, show=.22, ease=lerp([0, 1], [.004, .007]), relief=PLAIN),
                   dict(stuff="crepe", hem=-.010, open=.3, lip=True, short=Y.SHORT + .03, cap=.62, relief=Y.shirt_relief(.020), arm=Y.arm_relief, ease=lerp([0, .12, .3, .5, .75, 1], [.005, .009, .020, .026, .030, .032]), sleeve=Y.AIRY),
                   dict(low=.10, neck=22, lapel=False), dict(wide=.03, stand=.018, fall=.036, tip=.058, gorge=.97, notch=.004, soft=True), ("inner",), more)


# —————————————————————————— 冬天

def _down(body, girl, hem, pitch, tall, pants, big=1.0, trim=None, wrap=False, more_=None, ease=None, kid=False):
    """羽绒服拉着拉链，帽子放在背后。trim 帽口镶一圈毛，wrap 围巾。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.70
        out = placket(C, .02, .985, .020 * k if kid else .020) + Y.hood(s, C, big=big, trim=trim)
        out += cuffs(SL, SR, .945, .0040)
        return out + (W.scarf(s, C) if wrap else []) + (more_(s, C, K, SL, SR) if more_ else [])
    coat = dict(stuff="wool", hem=hem, open=.3, lip=True, cap=.24, puff=(pitch, tall), relief=Y.down_relief(pitch), arm=Y.down_relief(pitch), gravity=.6, limp=lerp([0, 1], [1, 1.02]),
                ease=ease or lerp([0, .12, .3, .5, .75, .92, 1], [.008, .014, .028, .034, .036, .032, .024]), sleeve=lerp([0, .09, .18, .5, .9, 1], [.002, .006, .016, .020, .020, .010]))
    if kid:
        return Y._kid(body, girl, dict(coat, cap=.14, ease=lerp([0, .12, .3, .5, .75, 1], [.010, .020, .040, .050, .054, .040]), sleeve=lerp([0, .09, .18, .5, .85, 1], [.004, .010, .024, .032, .032, .018])), more, "sneaker")
    return W._suit(body, girl, pants, dict(hem=.060, dip=.030, roll=.050, show=.25, ease=lerp([0, .3, .6, .95, 1], [.006, .008, .010, .014, .011])), coat, None, None, ("inner",), more)


def man_winter(body):
    """短羽绒服，牛仔裤，球鞋。"""
    return _down(body, False, -.050, .078, .014, JEANS, 1.05)


def woman_winter(body):
    """长羽绒服快到膝盖，帽口一圈毛，围巾。"""
    return _down(body, True, -.290, .092, .012, dict(JEANS, shoes="boot"), 1.0, "extra", True, ease=lerp([0, .11, .24, .38, .50, .65, .82, 1], [.006, .010, .018, .020, .018, .024, .032, .036]))


def aunt_winter(body):
    """过胯的羽绒服，亮颜色，毛线围巾。"""
    return _down(body, True, -.140, .084, .013, dict(W.TROUSERS, shoes="sneaker"), 1.0, None, True)


def grandpa_winter(body):
    """老头的深色羽绒服，过胯。"""
    return _down(body, False, -.130, .088, .012, dict(W.TROUSERS, shoes="sneaker"), .95)


def padded(body):
    """孩子的短羽绒服，底下是校服裤子。也是照大人裁再改小。"""
    return _down(body, False, -.060, .100, .020, None, 1.0, kid=True)


# —————————————————————————— 孩子的：大人的样子改小

def main():
    """孩子没有身子可照着裁（anime/make.py），街坊里的男人裁一身合适的，按骨头改小（swim.py 的 hand_down）。先拿 dress.py 把样子裁好：
        dress.py folk_man_pupil、folk_man_padded --base 底模 --body 身子 --only cloth --out 目录
        modern.py --base 底模 --out 目录"""
    import argparse
    import json
    import os

    import dress
    import glb
    import looks
    import rehair
    import swim
    a = argparse.ArgumentParser()
    a.add_argument("--base", required=True)
    a.add_argument("--out", required=True)
    a.add_argument("--game", default=os.path.join(os.path.dirname(os.path.abspath(__file__)), "../../../client/art3d/humans"))
    o = a.parse_args()
    A = dress.load(os.path.join(o.base, "folk_man.glb"))[1]
    for own in ("folk_boy", "folk_girl"):
        B = dress.load(os.path.join(o.base, own + ".glb"))[1]
        skin = dress.load(os.path.join(o.game, own + ".glb"))[0]["skin"]
        J = {x[0]: x[3][:3, 3] for x in B}
        for donor, tail, wide in (("folk_man_pupil", "_now", 1.14), ("folk_man_padded", "_now_winter", 1.10)):
            who = own + tail
            m = swim.hand_down(dict(rehair.parts(os.path.join(o.out, donor + "_wear.glb")))["cloth"], A, B, wide)
            low = J["sh_l"][1] + .010  # 孩子脖子短，领子往下压一截，别埋着下巴
            m["v"][:, 1] -= np.maximum(m["v"][:, 1] - low, 0) * (.30 if "padded" in donor else 0)
            part = np.array([x[0].split("_")[0] for x in B])[skin["j"][np.arange(len(skin["v"])), skin["w"].argmax(1)]]
            v = skin["v"]
            over = np.isin(part, ("sh", "sb", "el", "eb")) | np.isin(part, ("tw",)) & (v[:, 1] > J["hand_l"][1] + .030)  # 袖子、裤腿、鞋里头的皮都不要，脖子和手留着
            over |= np.isin(part, ("th", "hb", "kn", "kb", "an", "ft"))
            glb.write(os.path.join(o.out, who + "_wear.glb"), B, [("cloth", m)], {})
            json.dump(dress.spots(skin, np.nonzero(over[skin["t"]].all(1))[0]), open(os.path.join(o.out, who + "_hide.json"), "w"), separators=(",", ":"))
            x = looks.LOOKS[who]
            first = own == "folk_boy"
            if first:
                os.replace(os.path.join(o.out, donor + "_cloth.png"), os.path.join(o.out, who + "_cloth.png"))
            dress.install(who, own, o.out, o.game, dict(pal=x["pal"], weave=x["weave"], **({} if first else dict(cloth="folk_boy" + tail))), x["tex"])
            print(who, len(m["t"]), "面，盖住", int(over.sum()), "个点")


if __name__ == "__main__":
    main()
