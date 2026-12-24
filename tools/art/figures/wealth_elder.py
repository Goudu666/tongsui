"""家境穿在身上，中年和老年的。青年的在 wealth.py，好些裁法是同一个，换料子、换颜色、换帽子。

富贵的老派头：旗袍配白狐围脖、貂皮大衣、细条纹西装、黑大衣配礼帽、织金的缎袄、对襟唐装。
清贫的也有自己的体面：洗薄了的工装扣到最上头一粒，补丁压得平平整整，套袖是新做的花布。
阿蘅头上到老都有一点红，小满到老都有一点青。
老年的春秋那身絮了棉花、镶了毛边，冬天也穿它，不另做。"""
import numpy as np
from scipy.ndimage import gaussian_filter1d

import drape as D
import seasons as Y
import wardrobe as W
import wealth as R
from drape import unit
from wardrobe import Cloth, lerp, piece, seam, stitch
from wealth import _sash, creased, elbow, furry, knee, let_down, mend, necklace, pearls, plush, watch
from wealth_kids import _kid
from wealth_teen import _necktie

ROWS = (.075, .27, .465, .66, .855)


# —————————————————————————— 小件

def fedora(s, slot="ink", band="accent", big=1.0):
    """礼帽：帽顶前头捏一道，中间凹下去，檐子两边翘、前头压低。"""
    hat, ribbon = R.sunhat(s, 2.02)[:2]
    c, r = s.b["skull"]
    X = c + (hat["X"] - c) * big
    ribbon = dict(ribbon, X=c + (ribbon["X"] - c) * big)
    p = (X - c) / r
    top = np.clip((p[..., 1] - 1.15) / .55, 0, 1)
    X[..., 1] += r * .26 * np.clip((p[..., 1] - .80) / .5, 0, 1)  # 帽顶比草帽高
    X[..., 1] -= r * top * .20 * np.exp(-(p[..., 0] / .42) ** 2)  # 顶上一道沟
    X[..., 0] -= r * p[..., 0] * top * .20 * np.clip(p[..., 2] + .1, 0, 1)  # 前头捏进去
    rim = np.clip((np.hypot(p[..., 0], p[..., 2]) - 1.42) / .6, 0, 1)
    X[..., 1] += r * rim * (.30 * np.clip(np.abs(p[..., 0]) - .9, 0, 1) - .10 * np.clip(p[..., 2] - .8, 0, 1))
    return [dict(hat, X=X, slot=slot, relief=lambda s_, r_, W_, H_: 0 * s_ * r_), dict(ribbon, slot=band)]


def frogs(C, rows=ROWS, slot="trim", collar=(.044, .30), hem=True):
    """中式衣服正中的零碎：立领、一字盘扣、门襟、下摆的滚边。"""
    out = [piece("collar", W.upright(C, *collar), False, slot, (2, 4), relief=W.edge_relief)]
    X = np.concatenate([C[:, -40:-1], C[:, 1:40]], 1)
    out.append(piece("placket", W.ribbon(X[:, 10:-10], False, [(.5, .015), (.5, .985)], .012, .0050, n=90), False, slot, (3, 1), flip=False, relief=lambda s_, r, W_, H: stitch(np.minimum(s_, W_ - s_) - .003, r)))
    q, u0 = Cloth(X, False), .5 * (X.shape[1] - 1)
    a, b = np.linspace(-np.pi, np.pi, 12, endpoint=False), np.linspace(.05, np.pi - .05, 7)[:, None]
    ball = np.stack([np.sin(b) * np.cos(a), np.sin(b) * np.sin(a), np.cos(b) + 0 * a], -1)
    t = np.linspace(0, 1, 24)
    for i, y in enumerate(rows):
        run = np.linalg.norm(np.diff(X[int(y * (len(X) - 1))], axis=0), axis=-1).mean()
        for j, d in enumerate((-1, 1)):
            x, z = d * (.005 + .038 * np.sin(np.pi * t) ** .8), .0060 * np.sin(2 * np.pi * t)
            w, n = q.at(u0 + x / run, y * (len(X) - 1) + z / q.down[-1] * (len(X) - 1))
            out.append(piece("frog_%d_%d" % (i, j), W.piping(w + n * .0095, .0027), True, slot, (1, 1)))
        w, n = q.at(np.array([u0]), np.array([y * (len(X) - 1.0)]))
        out.append(piece("frog_%d_k" % i, w[0] + n[0] * .011 + ball * .0064, True, slot, (1, 1)))
    if hem:
        out.append(piece("hemband", W.ribbon(C, False, [(0, .984), (1, .984)], .018, .0060, n=160), False, slot, (4, 1), flip=False))
    return out


def fur_trim(C, SL, SR, k, thick=.030, cuff=.900):
    """领口一圈毛、两只毛袖口。"""
    out = [piece("sleevecuff_" + n, furry(gaussian_filter1d(W.cuff(S, cuff, 1.0, .0085), .8, axis=0), True, .0055, 5), True, "extra", (1, 2)) for n, S in (("l", SL), ("r", SR))]
    ring = C[3]
    o = unit((ring - ring.mean(0)) * [1, 0, 1])
    line = ring[4:-4] + o[4:-4] * .018 * k + np.array([0, .004 * k, 0])
    return [piece("collar_fur", plush(gaussian_filter1d(line, 2, axis=0, mode="nearest"), thick * k), True, "extra", (1, 1))] + out


def stole(K, k, r=.031):
    """白狐围脖：从左胸上去，绕过后颈，搭到右胸，两头圆圆的。"""
    c, t = Cloth(K, True), np.linspace(0, 1, 120)
    side = np.clip(1 - np.minimum(t, 1 - t) / .30, 0, 1)  # 两头 1，脖子后面 0
    u = np.where(t < .5, .5 - .062 - .438 * (1 - side) ** 1.8 * np.minimum(1, t / .5) ** .6, .5 + .062 + .438 * (1 - side) ** 1.8 * np.minimum(1, (1 - t) / .5) ** .6) % 1
    v = np.interp(.034 * k + .285 * k * side ** 1.2, c.down, np.arange(len(c.down)))
    p, n = c.at(u * (K.shape[1] - 1), v)
    line = gaussian_filter1d(p + n * r * .72 * k, 4, axis=0, mode="nearest")
    return [piece("collar_fur", plush(line, r * k, n=130), True, "extra", (1, 1))]


# —————————————————————————— 中年 · 富贵

def boy_middle_rich(body):
    """中年小满的富贵一身：藏青细条纹双排扣西装，宽驳头，雪白衬衫，青缎领带，胸袋露一角青绸，金表，黑皮鞋。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.70
        c = Cloth(C, False)
        H = c.down[-1]
        out = W.shirt_collar(K, k, .034, .064)[:2] + _necktie(K, k) + R.gold(c, np.array([.52, .66]) * H, k, half=.054, r=.0112)
        out.append(piece("placket_pocket0", W.patch(c, .108 * k, .315 * H, .088 * k, .020 * k, .0048 * k, tilt=.10, round_=.06), False, "trim", (1, 1), flip=False, relief=W.flap_relief))
        out.append(piece("placket_hanky", W.patch(c, .108 * k, .315 * H - .020 * k, .050 * k, .024 * k, .0040 * k, tilt=.10, round_=-.5), False, "accent", (1, 1), flip=False))
        for j, sd in enumerate((.132, -.132)):
            out.append(piece("placket_flap%d" % j, W.patch(c, sd * k, .665 * H, .128 * k, .044 * k, .0056 * k, tilt=.08 * np.sign(sd), round_=.10), False, "trim", (1, 1), flip=False, relief=W.flap_relief))
        for n, S in (("l", SL), ("r", SR)):
            out.append(piece("sleevecuff_" + n, gaussian_filter1d(W.cuff(S, .968, 1.0, .0032 * k), .8, axis=0), True, "inner", (2, 4)))
        return out + R.cuff_buttons(SL, SR, k) + watch(s, at=.94)
    out = _kid(body, False, dict(shoes="derby", relief=creased, hem=-.014, ease=lerp([0, .15, .3, .55, .8, 1], [.004, .009, .013, .017, .019, .019])),
               dict(stuff="wool", hem=-.060, open=.3, shut=1, meet=True, lip=True, cap=.20, nip=.46, hold=.5, slack=1.0, relief=lambda s, r, W_, H: seam(s - W_ * .5) + seam(s - W_ * .24) + seam(s - W_ * .76) + stitch(H - r - .009, s), arm=lambda s, r, W_, H: seam(s - W_ * .02),
                    ease=lerp([0, .12, .3, .46, .62, .85, 1], [.004, .009, .019, .017, .020, .027, .032]), sleeve=lerp([0, .09, .18, .5, .85, 1], [.001, .003, .010, .013, .014, .014])), more,
               knit=dict(hem=.072, dip=.046, show=.55, ease=lerp([0, 1], [.004, .009])), lap=dict(low=.40, neck=56, lapel=True), coll=dict(wide=.094, stand=.022, fall=.042, tip=.062, gorge=.78))
    return [p for p in out if p["name"] != "neckband"]


def _qipao(body, more, short, sleeve, long=.62):
    out = W._young(body, True, dict(slot="top", hem=.050, neck=.004, dip=.010, ease=lerp([0, .3, .6, 1], [.003, .005, .005, .004])),
                   dict(ease=sleeve, short=short),
                   dict(kind="skirt", rise=.140, even=True, flare=.030, pleats=0, deep=0, taper=.14, long=long, snug=.010, band_off=.0016, under=1.02, true=True, slot="bottom", band="top", sock=.10, shoes="pump"), None, more)
    return [p for p in out if p["name"] != "waistband"]


def girl_middle_rich(body):
    """中年阿蘅的富贵一身：酒红织金缎的旗袍，金滚边金盘扣，立领，肩上搭一条雪白的狐狸围脖，珍珠长链，红簪子，红皮鞋。"""
    def more(s, K, C, SL, SR):
        k = s.H / 1.64
        X = np.roll(K, -(K.shape[1] // 2), axis=1)
        X = np.concatenate([X, X[:, :1]], 1)  # 正中接上，当一片敞着的布使
        out = [piece("collar", W.upright(X, .044, .30), False, "top", (2, 4)), piece("collar_pipe", W.piping(W.upright(X, .044, .30)[8], .0020), True, "trim", (2, 1), flat=True)]
        c = Cloth(X, False)
        way = [(.998, .010), (.960, .10), (.880, .20), (.800, .30)]
        out.append(piece("placket", W.ribbon(X, False, way, .0075, .0032, n=80), False, "trim", (3, 1), flip=False))
        for n, S in (("l", SL), ("r", SR)):
            out.append(piece("sleevecuff_" + n, gaussian_filter1d(W.cuff(S, .955, 1.0, .0030), .8, axis=0), True, "trim", (2, 4)))
        out.append(piece("strap_pearl", pearls(necklace(K, True, .030, .250 * k, .0062), .0044 * k, 60), True, "paper", (1, 1), flat=True))
        return out + stole(K, k) + W.hairstick(s, "side")
    return _qipao(body, more, .86, lerp([0, .09, .18, .5, .86, 1], [.001, .003, .008, .010, .014, .014]))


def boy_middle_rich_summer(body):
    """中年小满夏天的富贵一身：月白真丝衬衫敞着领，金链子金表，驼色西裤压着裤线，乐福鞋，奶白的礼帽系一道青缎。"""
    return R.boy_young_rich_summer(body, hat=lambda s: fedora(s, "ink", "accent", 1.07))


def girl_middle_rich_summer(body):
    """中年阿蘅夏天的富贵一身：香槟色缎子长裙，灯笼袖，三圈珍珠，腰里红绸带在后头打个大结，象牙白的宽檐帽也系着红带子。"""
    return R.girl_young_rich_summer(body)


def boy_middle_rich_winter(body):
    """中年小满冬天的富贵一身：黑呢子长大衣敞着，青绸长巾搭在里头，黑礼帽。往街口一站，像老电影里走出来的。"""
    return R.boy_young_rich(body, hat=lambda s: fedora(s, "ink", "trim", 1.07))


def girl_middle_rich_winter(body):
    """中年阿蘅冬天的富贵一身：长到大腿的貂皮大衣，领子袖口都是蓬的，底下露一截酒红的裙子，红皮靴，红簪子。"""
    out = R.girl_young_rich_winter(body, hat=lambda s: W.hairstick(s, "side"))
    return [p for p in out if not p["name"].startswith("placket_flap")]


# —————————————————————————— 中年 · 清贫

def boy_middle_poor(body):
    """中年小满的穷人家一身：厂里发的旧工装，洗得发白，肩上肘上补着，袖子挽两道，青白海魂衫，解放鞋。"""
    return R.boy_young_poor(body)


def girl_middle_poor(body):
    """中年阿蘅的穷人家一身：旧毛线拆了重织的开衫，碎花套袖，膝盖补着花布，黑布鞋，红簪子。"""
    return R.girl_young_poor(body, hair=lambda s: W.hairstick(s, "side"))


def boy_middle_poor_summer(body):
    """中年小满夏天的穷人家一身：海魂衫外头敞着旧短袖褂子，肩头一块补丁，裤脚放过一回。"""
    return R.boy_young_poor_summer(body)


def girl_middle_poor_summer(body):
    """中年阿蘅夏天的穷人家一身：洗淡了的碎花短袖衫，藏蓝布裙接过一截，黑布鞋，红簪子。"""
    return R.girl_young_poor_summer(body, hair=lambda s: W.hairstick(s, "side"))


def boy_middle_poor_winter(body):
    """中年小满冬天的穷人家一身：蓝布棉大衣，咖啡色毛领，肩上补过，青毛线围巾。"""
    return R.boy_young_poor_winter(body)


def girl_middle_poor_winter(body):
    """中年阿蘅冬天的穷人家一身：小碎花的棉袄，立领盘扣，蓝布套袖，红毛线围巾，厚棉裤。"""
    return R.girl_young_poor_winter(body, hair=lambda s: W.hairstick(s, "side"))


# —————————————————————————— 老年 · 富贵

TANG = dict(stuff="wool", hem=-.075, open=.3, lip=True, cap=.24, relief=lambda s, r, W_, H: seam(s - W_ * .27) + seam(s - W_ * .73), arm=lambda s, r, W_, H: seam(s - W_ * .02),
            ease=lerp([0, .12, .3, .5, .75, 1], [.006, .010, .024, .032, .040, .050]), sleeve=lerp([0, .09, .18, .5, .9, 1], [.002, .005, .014, .019, .022, .026]))


def boy_old_rich(body):
    """老年小满的富贵一身：墨青织金的缎子唐装，金盘扣，雪白的里袖翻出来，一圈黑毛领，金表，压线的黑裤子，黑礼帽。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.70
        out = frogs(C)
        for n, S in (("l", SL), ("r", SR)):
            out.append(piece("sleevecuff_" + n, gaussian_filter1d(W.cuff(S, .900, 1.0, .0050), .8, axis=0), True, "inner", (2, 4), relief=W.edge_relief))
        trim = fur_trim(C, SL, SR, k, .026)[:1]
        return [p for p in out if p["name"] != "collar"] + trim + watch(s, at=.95) + fedora(s, "ink", "accent", 1.07)
    return W._suit(body, False, dict(W.TROUSERS, shoes="derby", relief=creased), dict(hem=-.020, dip=.045, ease=lerp([0, 1], [.004, .008])), TANG, None, None, ("inner",), more)


def girl_old_rich(body):
    """老年阿蘅的富贵一身：大红织金的缎面棉袄，斜襟金盘扣，领口袖口一圈白狐毛，一串长珍珠，髻上插红簪子。"""
    def also(s, C, K, SL, SR):
        k = s.H / 1.60
        X = np.roll(np.concatenate([C, C[:, :1]], 1)[:, :-1], C.shape[1] // 2, axis=1)
        return fur_trim(C, SL, SR, k, .027, .905) + [piece("strap_pearl", pearls(necklace(X, True, .040, .230 * k, .0080), .0044 * k, 56), True, "paper", (1, 1), flat=True)]
    out = W.girl_old(body, also=also)
    seen = set()  # 毛袖口换掉滚边的袖口
    return [p for p in reversed(out) if not (p["name"] in seen or seen.add(p["name"])) and p["name"] != "collar"][::-1]


def boy_old_rich_summer(body):
    """老年小满夏天的富贵一身：米白暗花缎的对襟短褂，青盘扣，金表，浅灰长裤，奶白礼帽。"""
    def more(s, C, K, SL, SR):
        return frogs(C) + [Y.sleeve_hem(S, n, "inner", .14, .0036) for n, S in (("l", SL), ("r", SR))] + watch(s, at=.95) + fedora(s, "ink", "accent", 1.07)
    return W._suit(body, False, dict(W.TROUSERS, shoes="loafer", relief=creased), dict(hem=.02, dip=.045, show=.22, ease=lerp([0, 1], [.004, .007]), relief=lambda s, r, W_, H: 0 * s * r),
                   dict(TANG, stuff="crepe", hem=-.060, short=Y.SHORT + .03, cap=.62, sleeve=Y.AIRY), None, None, ("inner",), more)


def girl_old_rich_summer(body):
    """老年阿蘅夏天的富贵一身：香槟色织锦缎的斜襟短衫，红滚边红盘扣，两圈珍珠，红簪子。"""
    def also(s, C, K, SL, SR):
        k = s.H / 1.60
        X = np.roll(C, C.shape[1] // 2, axis=1)
        return [piece("strap_pearl%d" % i, pearls(necklace(X, True, .030 + .004 * i, d * k, .0070), .0042 * k, m), True, "paper", (1, 1), flat=True) for i, (d, m) in enumerate(((.120, 44), (.190, 52)))]
    return W.girl_old(body, thin=True, also=also)


# —————————————————————————— 老年 · 清贫

def _patched(knees=("l",), slot="leather", elbows=True, sleeves=False):
    def also(s, C, K, SL, SR):
        k = s.H / 1.70
        W_ = Y.ends(C, False, int(.10 * len(C)))
        out = [mend(C, False, .285 * W_, .052 * k, .105 * k, .076 * k, slot, .06, "placket_mend0"), mend(C, False, -.130 * k, .74 * Cloth(C, False).down[-1], .086 * k, .078 * k, "extra", -.08, "placket_mend1")]
        if elbows:
            out += [elbow(SL, "l", .078 * k, .110 * k, slot), elbow(SR, "r", .078 * k, .110 * k, slot)]
        if sleeves:  # 套袖
            for n, S in (("l", SL), ("r", SR)):
                q = W.cuff(S, .54, .985, .0056)
                t = np.linspace(0, 1, len(q))[:, None]
                N = D.normals(q, True)
                N = N * np.sign(((q - q.mean(1, keepdims=True)) * N).sum())
                out.append(piece("sleevecuff_" + n, gaussian_filter1d(q + N * (.0075 * np.clip(np.minimum(t, 1 - t) / .16, 0, 1) ** .6)[..., None], .8, axis=0), True, slot, (2, 4), relief=lambda s_, r_, W2, H_: .0012 * W.bump(np.minimum(r_, H_ - r_) - .010, .0025) + stitch(np.minimum(r_, H_ - r_) - .016, s_)))
        return out + [knee(s, n, .100 * k, .115 * k, slot, .045 * k, .05) for n in knees]
    return also


def _last(out):
    """同名的只留后做的那件（套袖换掉滚边的袖口）。"""
    seen = set()
    return [p for p in reversed(out) if not (p["name"] in seen or seen.add(p["name"]))][::-1]


def boy_old_poor(body):
    """老年小满的穷人家一身：穿了一辈子的中山装，洗成灰蓝，扣得整整齐齐，肩上肘上膝上补得平平的，青毛线围巾，布鞋。"""
    return W.boy_old(body, also=_patched(("l",)), paint=let_down("ink"))


def girl_old_poor(body):
    """老年阿蘅的穷人家一身：洗旧了的暗红布棉袄，斜襟布盘扣，蓝底碎花套袖，肩头膝盖补着花布，布鞋，红簪子。"""
    return _last(W.girl_old(body, also=_patched(("l",), elbows=False, sleeves=True), paint=let_down("ink")))


def boy_old_poor_summer(body):
    """老年小满夏天的穷人家一身：洗薄了的旧布褂，青扣子，肩头补一块，裤子膝盖补一块，布鞋。"""
    return Y.boy_old_summer(body, also=_patched(("l",), elbows=False), paint=let_down("ink"))


def girl_old_poor_summer(body):
    """老年阿蘅夏天的穷人家一身：洗淡了的碎花斜襟短衫，蓝布滚边，肩头补着一块，宽裤子，布鞋，红簪子。"""
    return W.girl_old(body, thin=True, also=_patched(("r",), elbows=False), paint=let_down("ink"))
