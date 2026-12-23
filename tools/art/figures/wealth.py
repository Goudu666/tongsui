"""家境从衣服上看得出来：富贵人家的一身、穷人家的一身。裁法借 wardrobe.py 和 seasons.py，这里定款式。

怎么让人一眼分出来（戏服行里管这叫身份符号，status signifier）：
- 富贵：浅色、挺括、合身。米白大衣沾不得灰，得有人伺候；肩线正好卡在肩头上，衣长过臀，驳头宽，金扣子成双成对。
  料子有光（缎子）有肌理（粗花呢），颜色少，一处亮眼的就够（focal point），别的地方干干净净。
- 清贫：衣服比人大一号，是大人改下来的（hand-me-down）；洗得发白；胳膊肘、膝盖的补丁压着密密的针脚（sashiko、boro 那种走针）；
  裤脚放过一回，放出来那截颜色深；毛衣是拆了旧毛线重织的，一道一个颜色。不演惨：补丁配得上色，套袖是碎花的，穿得精神。
两边都守老规矩：阿蘅身上总有一点红，小满总有一点青。
"""
import numpy as np
from scipy.ndimage import gaussian_filter, gaussian_filter1d

import drape as D
import seasons as Y
import wardrobe as W
from drape import unit
from wardrobe import Cloth, lerp, piece, seam, step, stitch


# —————————————————————————— 小件

def furry(X, close, tall=.007, seed=3, part=(0, 1)):
    """毛领：照布面往外长一层高低不匀的毛尖，一簇一簇的。part 从第几成到第几成的行长毛（领座不长）。"""
    q = np.random.default_rng(seed)
    N = D.normals(X, close)
    if ((X - X.mean(1, keepdims=True)) * N).sum() < 0:
        N = -N
    N = unit(gaussian_filter(N, (2, 2, 0), mode="nearest"))
    w = gaussian_filter(q.normal(0, 1, X.shape[:2]), (.8, 1.3))
    w = np.clip(.85 + .24 * w / w.std(), .3, 1.5)
    v = np.linspace(0, 1, len(X))[:, None]
    u = np.linspace(0, 1, X.shape[1])[None]
    e = np.clip(np.minimum(v - part[0], part[1] - v) / .12, 0, 1) ** .5 * (1 if close else np.clip(np.minimum(u, 1 - u) / .03, .25, 1))
    return X + N * (tall * w * e)[..., None] - np.array([0, .35, 0]) * (tall * w * e)[..., None]


def plush(line, r, n=130, m=26, seed=4):
    """蓬松的毛围脖：一条粗管子，面上是细细的毛尖，两头收圆。"""
    q = np.random.default_rng(seed)
    line = np.asarray(line, float)
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    t = np.linspace(0, d[-1], n)
    p = W.piping(np.stack([np.interp(t, d, line[:, c]) for c in range(3)], 1), r, n=m)
    c = p.mean(1, keepdims=True)
    w = gaussian_filter(q.normal(0, 1, p.shape[:2]), (.7, .7), mode=("nearest", "wrap"))
    e = np.sqrt(np.clip(np.minimum(t, d[-1] - t) / r, .03, 1))[:, None, None]
    return c + (p - c) * (1 + .11 * w / w.std())[..., None] * e


def pearls(line, r, count):
    """一串珠子：一根粗细一鼓一鼓的管子。"""
    line = np.asarray(line, float)
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(line, axis=0), axis=1))])
    t = np.linspace(0, d[-1], count * 6 + 1)
    p = np.stack([np.interp(t, d, line[:, c]) for c in range(3)], 1)
    q = W.piping(p, .001, n=8)
    c = q.mean(1, keepdims=True)
    q = c + (q - c) / .001
    big = r * np.maximum(np.abs(np.sin(np.pi * np.arange(len(p)) / 6)) ** .55, .18)
    return c + (q - c) * big[:, None, None]


def necklace(K, close, start, drop, gap=.004, n=60, over=None):
    """贴着领口垂一圈的线：两头在脖子后侧，中间垂下去 drop 米。start 从第几行起。K 从后背正中起绕一圈。over 是罩在外头的那件，挂在它外面。"""
    c = Cloth(K, close)
    a = np.linspace(.16, .84, n)
    f = np.clip(1 - np.abs(a - .5) / .34, 0, 1)
    y = start + drop * f ** 1.6
    v = np.interp(y, c.down, np.arange(len(c.down)))
    p, nn = c.at(a * (K.shape[1] - 1), v)
    return W.afloat(p + nn * gap, D.Hull([W.shell(K, close)] + ([] if over is None else [W.shell(over, False)])), gap)


def beret(s, tilt=13, big=1.0):
    """贝雷帽：扣在头顶偏后，往她右边塌。头发外皮最厚的地方快到头半径的一倍半（HAIR_OUT），帽子得整个罩得住。"""
    c, R = s.b["skull"]
    a = np.linspace(-np.pi, np.pi, 72, endpoint=False)
    q = np.array([(1.26, .62), (1.30, .66), (1.33, .74), (1.44, .80), (1.66, .90), (1.80, 1.05), (1.82, 1.24), (1.72, 1.45), (1.46, 1.62), (1.05, 1.72), (.55, 1.77), (.04, 1.78)])
    t = np.linspace(0, 1, 40)
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))])
    r, y = [gaussian_filter1d(np.interp(t * d[-1], d, q[:, k]), 1.0, mode="nearest") for k in (0, 1)]
    soft = np.clip((y - .85) / .4, 0, 1)[:, None]
    puff = 1 + soft * (.035 * np.sin(3 * a + .4) + .022 * np.sin(7 * a + 1.3))[None]
    sag = soft * (np.clip(-np.sin(a - .35), 0, 1) ** 2)[None]  # 塌下来的那一边：她右手边，靠前一点
    w = r[:, None] * puff * (1 + .10 * sag)
    X = np.stack([w * np.sin(a)[None], y[:, None] - .16 * sag + 0 * a[None], w * np.cos(a)[None]], -1) * R * big
    X = c + X @ _spin(tilt, 2).T @ _spin(-9, 0).T + np.array([0, -.02, -.10]) * R
    stem = np.stack([X[-1].mean(0) + np.array([0, h, 0]) + np.stack([np.cos(b) * z, 0 * b, np.sin(b) * z], 1) for h, z in ((-.004, .004), (.006, .0034), (.014, .003), (.016, .0004)) for b in [np.linspace(-np.pi, np.pi, 8, endpoint=False)]])
    band = X[:4] + unit((X[:4] - X[:4].mean(1, keepdims=True)) * [1, 0, 1]) * .0016
    return [piece("hairpin_hat", X, True, "accent", (1, 2), relief=lambda s_, r_, W_, H_: 0 * s_ * r_), piece("hairpin_hatband", band, True, "ink", (1, 2)), piece("hairpin_hatstem", stem, True, "accent", (1, 1), flat=True)]


def _spin(deg, axis):
    c, s = np.cos(np.radians(deg)), np.sin(np.radians(deg))
    m = np.eye(3)
    i, j = [(1, 2), (2, 0), (0, 1)][axis]
    m[i, i] = m[j, j] = c
    m[i, j], m[j, i] = -s, s
    return m


def sunhat(s, brim=2.55):
    """宽檐草帽：帽顶扣在头上，檐子前后微微垂、两边略翘，一条红缎带绕一圈，在后头打个结。"""
    c, R = s.b["skull"]
    a = np.linspace(-np.pi, np.pi, 96, endpoint=False)
    crown = [(.04, 1.76), (.55, 1.75), (1.02, 1.70), (1.26, 1.56), (1.34, 1.30), (1.37, 1.0), (1.40, .74)]
    q = np.array(crown)
    d = np.concatenate([[0], np.cumsum(np.linalg.norm(np.diff(q, axis=0), axis=1))])
    t = np.linspace(0, d[-1], 24)
    r, y = np.interp(t, d, q[:, 0]), np.interp(t, d, q[:, 1])
    X = np.stack([r[:, None] * np.sin(a)[None], y[:, None] + 0 * a[None], r[:, None] * np.cos(a)[None]], -1)
    e = np.linspace(0, 1, 20)[1:]
    rb = 1.40 + (brim - 1.40) * e
    wave = .05 * np.sin(3 * a + .8) + .03 * np.sin(5 * a)
    yb = .74 - .02 * e[:, None] - (e[:, None] ** 1.5) * (.20 * np.cos(a)[None] ** 2 - .10 * np.sin(a)[None] ** 2) + e[:, None] ** 2 * wave[None]
    B = np.stack([rb[:, None] * np.sin(a)[None], yb, rb[:, None] * np.cos(a)[None]], -1)
    X = np.vstack([X, B])
    lip = X[-1:] - np.array([0, .035, 0])
    X = np.vstack([X, lip, X[-2:-1] - np.array([0, .035, 0])])
    m = _spin(-9, 0)
    put = lambda x: c + (x @ m.T) * R + np.array([0, .0, -.06]) * R
    ring = np.stack([np.stack([r_ * np.sin(a), h + 0 * a, r_ * np.cos(a)], 1) for r_, h in ((1.380, 1.02), (1.410, 1.00), (1.432, .82), (1.420, .77))])
    straw = lambda s_, r_, W_, H_: .0010 * W.bump((r_ / .0052) % 1 - .5, .42) + .0005 * W.bump((s_ / .0060 + .5 * np.floor(r_ / .0052)) % 1 - .5, .3)
    out = [piece("hairpin_hat", put(X), True, "paper", (1, 2), relief=straw), piece("hairpin_hatband", put(ring), True, "accent", (1, 2))]
    k = put(np.array([[0, .88, -1.46]]))[0]
    return out + [piece("hairpin_hatbow_%d" % i, p, True, "accent", (1, 1)) for i, p in enumerate(W.bow(k, (1, 0, 0), (0, 1, -.2), .060, tails=2.3))]


def watch(s, n="l", at=.90, slot="metal"):
    """金表：表链绕手腕一圈，外侧一只圆表盘。"""
    J, sg = s.J, 1 if n == "l" else -1
    el, wr = J["el_" + n], J["hand_" + n]
    o, ax = el + (wr - el) * at, unit(wr - el)
    v = s.limb.v if hasattr(s.limb, "v") else s.skin[0]
    v = v[(np.linalg.norm(v - o, axis=1) < .06)]
    out_ = unit(np.array([sg, 0, .25]) - ax * (np.array([sg, 0, .25]) @ ax))
    y = np.cross(ax, out_)
    q = v - o
    h = q @ ax
    q, r = q[np.abs(h) < .008], None
    ang, rad = np.arctan2(q @ y, q @ out_), np.hypot(q @ y, q @ out_)
    a = np.linspace(-np.pi, np.pi, 40, endpoint=False)
    r = np.array([np.max(rad[np.abs(np.angle(np.exp(1j * (ang - b)))) < .35], initial=.018) for b in a])
    r = gaussian_filter1d(r, 2, mode="wrap") + .0022
    ring = lambda up, e: o + ax * up + (out_ * np.cos(a)[:, None] + y * np.sin(a)[:, None]) * (r + e)[:, None]
    X = np.stack([ring(u, e) for u, e in ((-.0075, -.002), (-.0070, .0012), (0, .0018), (.0070, .0012), (.0075, -.002))])
    c = o + out_ * (r[len(a) // 2] + .001)
    b = np.linspace(-np.pi, np.pi, 24, endpoint=False)
    disc = lambda rr, z: c + out_ * z + (ax * np.cos(b)[:, None] + y * np.sin(b)[:, None]) * rr
    dial = np.stack([disc(rr, z) for rr, z in ((.0005, .0034), (.0098, .0034))])
    case = np.stack([disc(rr, z) for rr, z in ((.0098, .0036), (.0112, .0044), (.0128, .0036), (.0130, -.001))])
    return [piece("wrist_band", X, True, slot, (1, 1), relief=lambda s_, r_, W_, H_: .0010 * W.bump((s_ / .0060) % 1 - .5, .4)), piece("wrist_dial", dial, True, "paper", (1, 1), flat=True), piece("wrist_case", case, True, slot, (1, 1), flat=True)]


def mend(X, close, side, down, w, h, slot="leather", tilt=.05, name="placket_mend"):
    """一块补丁：四角略圆，四边压线，里头的走针在着色器里（料子 sashiko）。"""
    return piece(name, W.patch(Cloth(X, close), side, down, w, h, .0026, tilt=tilt, round_=.05), False, slot, (1, 1), flip=False, relief=lambda s_, r_, W_, H_: stitch(np.minimum(np.minimum(s_, W_ - s_), np.minimum(r_, H_ - r_)) - .004, s_ + r_))


def ring_len(X, v):
    return Y.ends(X, True, int(np.clip(v, 0, 1) * (len(X) - 1)))


def knee(s, n, w=.105, h=.135, slot="leather", up=.055, tilt=.05, name="leg"):
    """膝盖上的补丁。腿的那一圈从后头正中起，绕到前头是一半。"""
    L = s.legs["lr".index(n)]
    c = Cloth(L, True)
    y = np.interp(s.J["kn_" + n][1] + up, L[..., 1].mean(1)[::-1], c.down[::-1])
    p = mend(L, True, .5 * ring_len(L, y / c.down[-1]), y, w, h, slot, tilt)
    return dict(p, name="legpatch_" + n)


def elbow(S, n, w=.075, h=.115, slot="leather", at=.44):
    """胳膊肘上的补丁：朝外偏后。"""
    c = Cloth(S, True)
    return dict(mend(S, True, (.86 if n == "l" else .14) * ring_len(S, at), at * c.down[-1], w, h, slot, .0), name="sleevepatch_" + n)


def let_down(slot="metal", a=.925):
    """裤脚放过一回：放出来的那一截没晒过，颜色深，上头还留着原来那道折印。染在裤腿上，给 _suit 的 paint 用。"""
    return {"leg_" + n: [("socks", a, a + .010, 0, 1), (slot, a + .010, 1, 0, 1)] for n in "lr"}


def gold(c, rows, k, half=.052, r=.0125, slot="metal"):
    """双排扣。rows 是从领口往下几米，half 离正中多远。"""
    return [piece("zip_btn%d%d" % (i, j), W.stud(c, sd * k, y, r * k, .0062, "rivet"), True, slot, (1, 1), flat=True) for i, y in enumerate(rows) for j, sd in enumerate((half, -half))]


def cuff_buttons(SL, SR, k, slot="metal", n=3, r=.0074):
    return [piece("sleevebtn%d_%s" % (i, m), W.stud(Cloth(S, True), (.70 if m == "l" else .30) * Y.ends(S, True, -8), -(.022 + .019 * i) * k, r * k, .0040, "rivet"), True, slot, (1, 1), flat=True) for m, S in (("l", SL), ("r", SR)) for i in range(n)]


def creased(s, r, W_, H):
    """熨出来的裤线：前后正中各一道棱。"""
    return seam(np.minimum(np.abs(s - W_ * .25), np.abs(s - W_ * .75))) + .0030 * np.exp(-np.abs(np.minimum(np.abs(s - W_ * .5), np.minimum(s, W_ - s))) / .004)


LONG = lerp([0, .15, .42, .56, .75, 1], [1, 1.0, 1.03, 1.03, 1.01, 1.0])  # 硬大衣的袖子：不堆褶
SLIM = dict(W.TROUSERS, shoes="derby", relief=creased, ease=lerp([0, .15, .3, .55, .8, 1], [.003, .006, .009, .013, .015, .016]))


def _sash(out):
    """裙腰只留上半截：下摆大的裙子一过腰就往外张，腰头跟着张成一圈荷叶边。"""
    return [dict(p, X=p["X"][: 2 + len(p["X"]) // 2]) if p["name"] == "waistband" else p for p in out]


def _fur_collar(out):
    """把翻领换成毛领。"""
    return [dict({a: b for a, b in p.items() if a != "relief"}, X=furry(p["X"], False, .0085, 3, (.12, 1.06)), slot="extra", every=(1, 2)) if p["name"] == "collar" else p for p in out]


# —————————————————————————— 青年 · 富贵

def boy_young_rich(body):
    """小满的富贵一身：驼色双排扣长大衣敞着穿，宽驳头，金扣子，脖子上搭一条青绸长巾，米白高领，压了裤线的黑裤子，金皮带扣，擦得能照人的黑皮鞋。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.76
        c = Cloth(C, False)
        H = c.down[-1]
        out = [piece("zip_btn%d%d" % (i, j), W.stud(c, sd * k, y * H, .0128 * k, .0062, "rivet"), True, "metal", (1, 1), flat=True) for i, y in enumerate((.47, .59, .71)) for j, sd in enumerate((.026, .092, -.092))]
        for j, sd in enumerate((.158, -.158)):
            out.append(piece("placket_flap%d" % j, W.patch(c, sd * k, .655 * H, .135 * k, .048 * k, .0050, tilt=.08 * np.sign(sd), round_=.10), False, "trim", (1, 1), relief=W.flap_relief, flip=False))
        out += silk(s, K, k)
        return out + cuff_buttons(SL, SR, k)
    out = W._suit(body, False, SLIM, dict(hem=.02, dip=.030, roll=.056, ease=lerp([0, .3, .6, .95, 1], [.006, .008, .010, .012, .010])),
                   dict(stuff="wool", hem=-.270, open=15.0, lip=True, cap=.20, slack=1.0, gravity=.7, limp=LONG, broad=lerp([0, .62, 1], [1, 1.0, 1.03]), relief=lambda s, r, W_, H: seam(s - W_ * .5) + seam(s - W_ * .27) + seam(s - W_ * .73) + stitch(np.minimum(s, W_ - s) - .009, r) + stitch(H - r - .014, s), arm=lambda s, r, W_, H: seam(s - W_ * .02) + seam(s - W_ * .30),
                        ease=lerp([0, .10, .25, .42, .53, .68, .85, 1], [.005, .009, .018, .017, .014, .024, .040, .054]), sleeve=lerp([0, .09, .18, .5, .9, 1], [.001, .002, .008, .011, .012, .013])),
                   dict(low=.44, neck=62), dict(wide=.110, stand=.028, fall=.048, tip=.068, gorge=.80), ("inner",), more)
    return out


def silk(s, K, k, slot="accent", width=.054, long=(.66, .57)):
    """搭在脖子上的一条绸巾，不打结，压在大衣里头、毛衣外头：后脖子一道卷，前头两边顺着敞开的门襟垂下来，一边长一边短。"""
    c = Cloth(K, True)
    hull = D.Hull([W.shell(K, True)])
    out = []
    for i, x in enumerate((-1, 1)):
        u = lambda v: .5 + x * np.interp(v, (0, .04, .12, .30, 1), (.225, .140, .070, .043, .040))
        X = W.ribbon(K, True, [(u(v), v) for v in np.linspace(.004, long[i], 14)], width * k, .0062, n=80, m=13, soft=4)
        N = D.normals(X, False)
        N = N * np.sign(N[..., 2].sum())
        v, w = np.meshgrid(np.linspace(0, 1, 13), np.linspace(0, 1, 80))
        narrow = .56 + .44 * np.clip(w / .45, 0, 1)  # 上头攥着，往下散开
        mid = X[:, 6:7]
        X = mid + (X - mid) * narrow[..., None] + N * (.0026 * np.sin(v * 13 + i) * (1.1 - .6 * w))[..., None] * k
        out.append(piece("placket_silk%d" % i, X, False, slot, (2, 1), flip=False, relief=lambda s_, r_, W_, H_: -.0025 * W.bump((s_ / .0062) % 1 - .5, .32) * step(.030 - (H_ - r_), .002)))
    a = np.linspace(-.27, .27, 80) % 1.0  # 从左前绕过后脖子到右前
    f = np.clip(1 - np.abs(np.linspace(-1, 1, 80)), 0, 1)
    p, n = c.at(a * (K.shape[1] - 1), np.full(80, .004 * len(K)))
    p = W.afloat(p + n * .010 * k + np.array([0, 1.0, 0]) * (.004 + .020 * np.minimum(f * 2, 1))[:, None] * k, hull, .010 * k)
    q = W.piping(gaussian_filter1d(p, 2, axis=0, mode="nearest"), .013 * k, n=16)
    m = q.mean(1, keepdims=True)
    t = np.linspace(0, 2 * np.pi, 16, endpoint=False)[None, :, None]
    out.append(piece("collar_silk", m + (q - m) * (1 + .20 * np.sin(3 * t + np.linspace(0, 9, 80)[:, None, None])), True, slot, (1, 1)))
    return out


def girl_young_rich(body):
    """阿蘅的富贵一身：米白掺金的粗花呢短外套，酒红滚边，四只小兜、一排金扣，领口一只酒红缎子大蝴蝶结，缎子百褶裙，歪戴一顶红贝雷帽，长串珍珠。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.66
        c = Cloth(C, False)
        H = c.down[-1]
        braid = lambda s_, r, W_, H_: .0012 * W.bump((r / .0048 + s_ / .0048) % 1 - .5, .4) + .0010 * W.bump((r / .0048 - s_ / .0048) % 1 - .5, .4)
        out = [piece("placket_%d" % i, W.ribbon(C, False, [(u, .02), (u, .975)], .017 * k, .0036, n=70), False, "trim", (2, 1), flip=False, relief=braid) for i, u in enumerate((.010, .990))]
        out.append(piece("hemband", W.ribbon(C, False, [(0, .975), (1, .975)], .017 * k, .0040, n=170), False, "trim", (3, 1), flip=False, relief=braid))
        out.append(piece("hemband_neck", W.ribbon(C, False, [(0, .022), (1, .022)], .015 * k, .0040, n=130), False, "trim", (3, 1), flip=False, relief=braid))
        for i, y in enumerate((.12, .30, .48, .66, .84)):
            out.append(piece("zip_btn%d" % i, W.stud(c, .020 * k, y * H, .0098 * k, .0075, "rivet"), True, "metal", (1, 1), flat=True))
        for a, (y, w, h) in enumerate(((.33, .074, .062), (.70, .090, .076))):
            for j, sd in enumerate((.105 + .010 * a, -.105 - .010 * a)):
                out.append(piece("placket_pocket%d%d" % (a, j), W.patch(c, sd * k, y * H, w * k, h * k, .0040, round_=.08), False, "top", (1, 1), flip=False, relief=W.flap_relief))
                out.append(piece("placket_welt%d%d" % (a, j), W.patch(c, sd * k, y * H - .002, (w + .004) * k, .014 * k, .0066, round_=0), False, "trim", (1, 1), flip=False, relief=braid))
                out.append(piece("zip_pk%d%d" % (a, j), W.stud(c, sd * k, y * H + .024 * k, .0066 * k, .0085, "rivet"), True, "metal", (1, 1), flat=True))
        for n, S in (("l", SL), ("r", SR)):
            out.append(piece("sleevecuff_" + n, gaussian_filter1d(W.cuff(S, .955, 1.0, .0042), .8, axis=0), True, "trim", (2, 4), relief=braid))
        out += cuff_buttons(SL, SR, k, n=2)[:]
        p = K[int(.02 * len(K)), K.shape[1] // 2]
        out += [piece("collar_bow%d" % i, b, True, "bottom", (1, 1)) for i, b in enumerate(W.bow(np.array([0, p[1] - .004, p[2] + .026]), (1, 0, 0), (0, 1, .12), .088 * k, tails=1.9))]
        out.append(piece("strap_pearl", pearls(necklace(K, True, .016, .175 * k, .0065, over=C), .0040 * k, 50), True, "paper", (1, 1), flat=True))
        return out + beret(s)
    return W._suit(body, True, dict(kind="skirt", stuff="crepe", rise=.105, hem=1.10, flare=.27, pleats=20, deep=.024, shoes="boot"),
                   dict(hem=.06, dip=.020, roll=.044, ease=lerp([0, .3, .6, .95, 1], [.005, .006, .007, .010, .008])),
                   dict(stuff="wool", hem=.030, open=2.2, shut=1, nip=.72, hold=.55, slack=1.0, gravity=.6, cap=.18, lip=True, limp=LONG, broad=lerp([0, .62, 1], [1, 1.0, 1.02]), relief=lambda s, r, W_, H: seam(s - W_ * .5) + seam(s - W_ * .20) + seam(s - W_ * .80), arm=lambda s, r, W_, H: seam(s - W_ * .02),
                        ease=lerp([0, .10, .25, .45, .65, .80, 1], [.004, .006, .010, .010, .009, .014, .026]), sleeve=lerp([0, .09, .18, .5, .9, 1], [.0005, .002, .0065, .0085, .010, .012])),
                   None, None, ("inner",), more)


def boy_young_rich_summer(body):
    """小满夏天的富贵一身：孔雀青的真丝短袖衬衫，领口敞着，珍珠贝扣子，奶白的亚麻长裤压着裤线，细皮带金扣，乐福鞋，腕上一块金表。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.76
        c = Cloth(C, False)
        out = Y.buttons(c, -.012 * k, np.array([.34, .49, .64, .79, .93]) * c.down[-1], k, r=.0066, slot="paper")
        out.append(piece("placket_pocket0", W.patch(c, .098 * k, .165 * k, .092 * k, .100 * k, .0030, tilt=.04, round_=.12), False, "top", (1, 1), flip=False, relief=lambda s_, r_, W_, H_: stitch(np.minimum(np.minimum(s_, W_ - s_), H_ - r_) - .004, s_ + r_) + .0012 * step(.018 - r_, .001)))
        out += [Y.sleeve_hem(S, n, "top") for n, S in (("l", SL), ("r", SR))]
        for i, x in enumerate((-1, 1)):  # 前襟、下摆一道细白滚边，睡衣领衬衫的样子
            u = .004 if x < 0 else .996
            out.append(piece("placket_pipe%d" % i, W.ribbon(C, False, [(u, .20), (u, .985)], .0055, .0030, n=60, m=5), False, "paper", (3, 1), flip=False))
        chain = necklace(K, True, .012, .050 * k, .0036)
        out.append(piece("strap_chain", pearls(chain, .0026 * k, 46), True, "metal", (1, 1), flat=True))
        return out + watch(s)
    return W._suit(body, False, dict(SLIM, shoes="loafer", hem=-.028, ease=lerp([0, .15, .3, .55, .8, 1], [.004, .009, .014, .018, .018, .016])),
                   dict(hem=.010, dip=.060, ease=lerp([0, .3, .6, .95, 1], [.004, .006, .008, .012, .012]), relief=lambda s, r, W_, H: 0 * s * r),
                   dict(stuff="crepe", hem=-.045, open=7.0, lip=True, short=Y.SHORT, cap=.62, relief=Y.shirt_relief(.030), arm=Y.arm_relief, ease=lerp([0, .12, .3, .5, .75, 1], [.005, .008, .020, .027, .032, .038]), sleeve=Y.AIRY),
                   dict(low=.24, neck=54, lapel=False), dict(wide=.03, stand=.022, fall=.050, tip=.084, gorge=.97, notch=.004, soft=True), ("inner",), more)


def girl_young_rich_summer(body):
    """阿蘅夏天的富贵一身：象牙白缎子长裙，灯笼袖，腰上一条正红的缎带，三圈珍珠，宽檐草帽系着红带子，白袜子红皮鞋。"""
    def more(s, K, C, SL, SR):
        k = s.H / 1.70
        hull = D.Hull([W.shell(K, True)])
        X = np.roll(K, K.shape[1] // 2, axis=1)
        c, _, _ = W.turn(X, hull, .060, wide=.02, stand=.006 * k, fall=.066 * k, tip=.074 * k, gorge=.97, notch=.006, soft=True)
        out = [piece("shirtcollar", c, False, "inner", (2, 2), relief=W.edge_relief), piece("vee_pipe", pearls(W.afloat(c[-1], hull, .0034 * k), .0030 * k, 74), True, "paper", (1, 1), flat=True)]
        for n, S in (("l", SL), ("r", SR)):
            out.append(Y.sleeve_hem(S, n, "inner", .12, .0034))
        out += [piece("strap_pearl%d" % i, pearls(necklace(np.roll(K, 0, axis=1), True, .020 + .004 * i, d * k, .0062), .0040 * k, m), True, "paper", (1, 1), flat=True) for i, (d, m) in enumerate(((.085, 40), (.125, 48)))]
        b = s.skirt[3, 0] * [0, 1, 1] + np.array([0, .010, -.026]) * k
        out += [piece("waistbow_%d" % i, p, True, "accent", (1, 1)) for i, p in enumerate(W.bow(b, (1, 0, 0), (0, 1, .32), .125 * k, tails=2.6))]
        return out + sunhat(s)
    out = W._young(body, True, dict(slot="top", hem=.045, neck=.006, dip=.020, ease=lerp([0, .3, .6, 1], [.004, .007, .007, .005])),
                    dict(ease=lerp([0, .06, .14, .24, .32, .37, 1], [.002, .014, .040, .052, .030, .012, .012]), short=.37),
                    dict(kind="skirt", rise=.140, even=True, flare=.33, pleats=18, deep=.022, long=.70, snug=.011, band_off=.0040, under=1.10, true=True, slot="bottom", band="accent", sock=.26, shoes="mary"), None, more)
    return _sash(out)


def boy_young_rich_winter(body):
    """小满冬天的富贵一身：墨黑长大衣，一圈黑毛领，三排金扣，青绿的羊绒围巾，一圈黑毛袖口，皮鞋。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.76
        c = Cloth(C, False)
        H = c.down[-1]
        out = gold(c, np.array([.36, .49, .62, .75]) * H, k, half=.056)
        for j, sd in enumerate((.155, -.155)):
            out.append(piece("placket_flap%d" % j, W.patch(c, sd * k, .625 * H, .140 * k, .050 * k, .0050, tilt=.08 * np.sign(sd), round_=.10), False, "trim", (1, 1), relief=W.flap_relief, flip=False))
        for n, S in (("l", SL), ("r", SR)):
            out.append(piece("sleevecuff_" + n, furry(gaussian_filter1d(W.cuff(S, .905, 1.0, .0060), .8, axis=0), True, .0050, 5), True, "extra", (1, 2)))
        return out + W.scarf(s, C, .007)
    out = W._suit(body, False, SLIM, dict(hem=.02, dip=.030, roll=.050, show=.45, ease=lerp([0, .3, .6, .95, 1], [.006, .008, .010, .012, .010])),
                  dict(stuff="wool", hem=-.265, open=.3, shut=1, meet=True, lip=True, cap=.20, hold=.55, nip=.50, gravity=.6, slack=1.0, limp=LONG, broad=lerp([0, .62, 1], [1, 1.0, 1.03]), relief=W.peacoat_relief(.082, .34), arm=lambda s, r, W_, H: seam(s - W_ * .02) + seam(s - W_ * .30),
                       ease=lerp([0, .10, .25, .42, .50, .68, .85, 1], [.006, .010, .019, .018, .012, .022, .040, .056]), sleeve=lerp([0, .09, .18, .5, .9, 1], [.001, .003, .010, .013, .014, .015])),
                  dict(low=.32, neck=60, lapel=True), dict(wide=.100, stand=.034, fall=.060, tip=.080, gorge=.80), ("inner",), more)
    return _fur_collar(out)


def girl_young_rich_winter(body):
    """阿蘅冬天的富贵一身：雪白的收腰大衣，下摆散开，一圈蓬松的毛领、毛袖口，双排金扣，正红的贝雷帽、裙子、皮靴。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.66
        c = Cloth(C, False)
        H = c.down[-1]
        out = gold(c, np.array([.28, .39, .50, .61]) * H, k, half=.044, r=.0115)
        for j, sd in enumerate((.135, -.135)):
            out.append(piece("placket_flap%d" % j, W.patch(c, sd * k, .640 * H, .110 * k, .040 * k, .0048, tilt=.10 * np.sign(sd), round_=.12), False, "trim", (1, 1), relief=W.flap_relief, flip=False))
        for n, S in (("l", SL), ("r", SR)):
            out.append(piece("sleevecuff_" + n, furry(gaussian_filter1d(W.cuff(S, .885, 1.0, .0100), .8, axis=0), True, .0060, 5), True, "extra", (1, 2)))
        ring = C[3]
        o = unit((ring - ring.mean(0)) * [1, 0, 1])
        t = np.linspace(0, 1, 90)
        d = np.linspace(0, 1, len(ring))
        p = np.stack([np.interp(.01 + .98 * t, d, ring[:, q]) for q in range(3)], 1)
        o = unit(np.stack([np.interp(.01 + .98 * t, d, o[:, q]) for q in range(3)], 1))
        f = np.clip(np.minimum(t, 1 - t) / .22, 0, 1)
        p = p + o * (.012 + .012 * f)[:, None] * k + np.array([0, 1.0, 0]) * ((-.012 + .020 * f) * k)[:, None]
        out.append(piece("collar_fur", plush(gaussian_filter1d(p, 2, axis=0, mode="nearest"), .033 * k), True, "extra", (1, 1)))
        return out + beret(s)
    return W._suit(body, True, dict(kind="skirt", stuff="crepe", rise=.105, hem=1.06, flare=.30, pleats=22, deep=.023, keep=.20, shoes="boot"),
                   dict(hem=.06, dip=.020, roll=.050, show=.25, ease=lerp([0, .3, .6, .95, 1], [.005, .006, .007, .010, .008])),
                   dict(stuff="wool", hem=-.175, open=.3, shut=1, meet=True, nip=.50, hold=.60, slack=1.0, gravity=.6, cap=.18, lip=True, limp=LONG, broad=lerp([0, .62, 1], [1, 1.0, 1.08]), relief=W.peacoat_relief(.066, .04), arm=lambda s, r, W_, H: seam(s - W_ * .02) + seam(s - W_ * .30),
                        ease=lerp([0, .10, .22, .36, .46, .51, .60, .80, 1], [.005, .007, .010, .010, .005, .002, .014, .058, .100]), sleeve=lerp([0, .09, .18, .5, .9, 1], [.0005, .002, .006, .009, .010, .011])),
                   None, None, ("inner",), more)


# —————————————————————————— 青年 · 清贫

def boy_young_poor(body):
    """小满的穷人家一身：他爸的旧工装，大一号，洗得发白，袖子挽两道露出没晒过的里子，肩上胳膊肘各一块补丁；里头青白海魂衫，膝盖补过、裤脚放过的裤子，解放鞋。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.76
        c = Cloth(C, False)
        out = Y.buttons(c, -.013 * k, np.array([.16, .32, .48, .64, .80, .94]) * c.down[-1], k, r=.0078, slot="paper")
        for j, sd in enumerate((.098, -.098)):
            out.append(piece("placket_pocket%d" % j, W.patch(c, sd * k, .180 * k, .108 * k, .120 * k, .0038, tilt=.05 * np.sign(sd), round_=.06), False, "top", (1, 1), flip=False, relief=W.flap_relief))
            out.append(piece("placket_flap%d" % j, W.patch(c, sd * k, .174 * k, .114 * k, .038 * k, .0076, tilt=.05 * np.sign(sd), point=.010 * k, round_=.05), False, "trim", (1, 1), flip=False, relief=W.flap_relief))
        W_ = Y.ends(C, False, int(.10 * len(C)))
        out.append(mend(C, False, .285 * W_, .050 * k, .115 * k, .080 * k, "leather", .06, "placket_mend0"))
        out.append(mend(C, False, -.135 * k, .66 * c.down[-1], .092 * k, .084 * k, "extra", -.10, "placket_mend1"))
        for n, S in (("l", SL), ("r", SR)):
            for i, (a, b, o) in enumerate(((.815, .905, .0075), (.835, .925, .0120))):  # 挽了两道
                out.append(piece("sleevecuff%d_%s" % (i, n), gaussian_filter1d(W.cuff(S, a, b, o), .8, axis=0), True, "inner" if i == 0 else "trim", (2, 5), relief=lambda s_, r_, W2, H_: stitch(np.minimum(r_, H_ - r_) - .005, s_) + .0012 * np.sin(s_ * 160) * np.exp(-r_ / .01)))
        out.append(elbow(SL, "l", slot="leather"))
        return out + [knee(s, "r", slot="extra", tilt=.03), dict(knee(s, "l", .090, .080, "leather", .02, -.06), name="legpatch2_l")]
    bands = [("accent", v, v + .026, 0, 1) for v in np.arange(.085, .95, .058)]
    return W._suit(body, False, dict(W.TROUSERS, shoes="sneaker", hem=-.028, relief=W.jean_relief, ease=lerp([0, .15, .3, .55, .8, 1], [.005, .012, .018, .024, .026, .024])),
                   dict(hem=.040, dip=.050, ease=lerp([0, .3, .6, .95, 1], [.004, .006, .009, .014, .014]), relief=lambda s, r, W_, H: 0 * s * r),
                   dict(stuff="wool", hem=-.070, open=8.5, cap=.26, lip=True, relief=Y.shirt_relief(.032, yoke=.150), arm=lambda s, r, W_, H: seam(s - W_ * .02) + stitch(s - W_ * .02 - .005, r),
                        ease=lerp([0, .12, .3, .5, .75, 1], [.007, .012, .032, .042, .048, .052]), sleeve=lerp([0, .09, .18, .5, .9, 1], [.002, .006, .018, .024, .024, .022]), limp=lerp([0, .15, .42, .56, .75, 1], [1, 1.02, 1.08, 1.07, 1.05, 1.03])),
                   dict(low=.13, neck=50, lapel=False), dict(wide=.03, stand=.024, fall=.046, tip=.074, gorge=.97, notch=.004, soft=True), ("inner",), more, dict(knit=bands, neckband=[("accent", .4, .75, 0, 1)], **let_down()))


def girl_young_poor(body):
    """阿蘅的穷人家一身：拆了旧毛线重织的毛衣，一道一个颜色，碎花套袖，领口翻出洗薄了的白衬衫领；裤子膝盖补着一块花布，裤脚放过一回；黑布鞋，头上一根红毛线扎的结。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.66
        c = Cloth(C, False)
        rib = lambda s_, r_, W_, H_: .0012 * W.bump((s_ / .0050) % 1 - .5, .5)
        out = [piece("placket", W.ribbon(np.concatenate([C[:, -30:-1], C[:, 1:30]], 1), False, [(.5, .02), (.5, .985)], .030 * k, .0044, n=80), False, "trim", (3, 1), flip=False, relief=lambda s_, r, W_, H: .0010 * W.bump((r / .0050) % 1 - .5, .5))]
        tone = ("accent", "metal", "accent", "paper", "accent", "metal")  # 扣子也是凑的，颜色不一样
        out += [piece("zip_btn%d" % i, W.stud(c, .001, y, .0088 * k, .0095), True, tone[i], (1, 1), flat=True) for i, y in enumerate(np.linspace(.09, .92, 6) * c.down[-1])]
        for n, S in (("l", SL), ("r", SR)):  # 套袖：两头抽了松紧，中间鼓着
            q = W.cuff(S, .50, .985, .0050, 1.0)
            t = np.linspace(0, 1, len(q))[:, None]
            N = D.normals(q, True)
            N = N * np.sign(((q - q.mean(1, keepdims=True)) * N).sum())
            a = np.linspace(0, 2 * np.pi, q.shape[1])[None]
            puff = .0085 * np.clip(np.minimum(t, 1 - t) / .16, 0, 1) ** .6 + .0016 * np.sin(a * 17) * np.exp(-np.minimum(t, 1 - t) / .10)
            out.append(piece("sleevecuff_" + n, gaussian_filter1d(q + N * puff[..., None], .8, axis=0), True, "leather", (2, 3), relief=lambda s_, r_, W_, H_: .0012 * W.bump(np.minimum(r_, H_ - r_) - .010, .0025) + stitch(np.minimum(r_, H_ - r_) - .016, s_)))
        out += [knee(s, "l", .100, .120, "leather", .050, .06), dict(knee(s, "r", .078, .072, "extra", .015, -.05), name="legpatch2_r")]
        at = W.head_at(s, 58, 24, .33)
        o = unit(at - s.b["skull"][0])
        x = unit(np.cross([0, 1.0, 0], o))
        return out + [piece("hairpin_%d" % i, q, True, "stripe", (1, 1)) for i, q in enumerate(W.bow(at + o * .004, x + np.array([0, .3, 0]), (0, 1, 0), .034, tails=1.4))]
    rows = [("trim", .10, .155), ("paper", .155, .185), ("extra", .30, .375), ("trim", .375, .395), ("accent", .50, .565), ("paper", .565, .59), ("extra", .70, .755), ("trim", .755, .80)]
    zone = [(c, a, b, 0, 1) for c, a, b in rows]
    arm = [(c, a, b, 0, 1) for c, a, b in (("trim", .16, .21), ("paper", .21, .235), ("extra", .30, .36), ("accent", .42, .48))]
    out = W._suit(body, True, dict(W.TROUSERS, shoes="cloth", stuff="wool", hem=-.012, relief=W.jean_relief, ease=lerp([0, .15, .3, .55, .8, 1], [.004, .009, .014, .019, .021, .020])),
                  dict(hem=.05, dip=.045, show=.22, ease=lerp([0, 1], [.004, .008]), relief=lambda s, r, W_, H: 0 * s * r),
                  dict(stuff="knit", hem=-.020, open=.3, lip=True, cap=.24, relief=lambda s, r, W_, H: .0016 * step(.034 - (H - r), .002) + .0010 * (H - r < .034) * W.bump((s / .0055) % 1 - .5, .5), arm=Y.arm_relief,
                       ease=lerp([0, .12, .3, .5, .85, 1], [.005, .008, .017, .020, .024, .015]), sleeve=lerp([0, .09, .18, .5, .85, 1], [.001, .003, .010, .013, .012, .010])),
                  dict(low=.075, neck=18, lapel=False), dict(wide=.02, stand=.018, fall=.040, tip=.056, gorge=.97, notch=.004, soft=True), ("inner",), more, dict(coat=zone, sleeve_l=arm, sleeve_r=arm, **let_down("ink")))
    return [dict(p, slot="inner") if p["name"] == "collar" else p for p in out]


def boy_young_poor_summer(body):
    """小满夏天的穷人家一身：青白海魂衫，外头一件洗得发白的旧短袖褂子敞着，肩头一块补丁，裤脚放过一回，解放鞋。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.76
        c = Cloth(C, False)
        out = Y.buttons(c, -.012 * k, np.array([.20, .38, .56, .74, .92]) * c.down[-1], k, slot="paper")
        out.append(piece("placket_pocket0", W.patch(c, .100 * k, .170 * k, .104 * k, .114 * k, .0032, tilt=.05, round_=.05), False, "top", (1, 1), flip=False, relief=W.flap_relief))
        W_ = Y.ends(C, False, int(.10 * len(C)))
        out.append(mend(C, False, -.285 * W_, .048 * k, .110 * k, .078 * k, "leather", -.06, "placket_mend0"))
        out.append(mend(C, False, .120 * k, .70 * c.down[-1], .080 * k, .076 * k, "extra", .10, "placket_mend1"))
        out += [Y.sleeve_hem(S, n, "trim", .16, .0036) for n, S in (("l", SL), ("r", SR))]
        return out + [knee(s, "l", slot="extra", tilt=.04)]
    bands = [("accent", v, v + .026, 0, 1) for v in np.arange(.085, .97, .056)]
    return W._suit(body, False, dict(W.TROUSERS, shoes="sneaker", hem=-.016, relief=W.jean_relief, ease=lerp([0, .15, .3, .55, .8, 1], [.005, .011, .016, .021, .022, .020])),
                   dict(hem=.030, dip=.050, ease=lerp([0, .3, .6, .95, 1], [.005, .008, .012, .017, .018]), relief=lambda s, r, W_, H: 0 * s * r),
                   dict(stuff="crepe", hem=-.030, open=12.0, lip=True, short=Y.SHORT + .02, cap=.62, relief=Y.shirt_relief(.030), arm=Y.arm_relief, ease=lerp([0, .12, .3, .5, .75, 1], [.006, .010, .026, .036, .042, .046]), sleeve=Y.AIRY),
                   dict(low=.20, neck=52, lapel=False), dict(wide=.03, stand=.022, fall=.048, tip=.072, gorge=.97, notch=.004, soft=True), ("inner",), more, dict(knit=bands, neckband=[("accent", .4, .75, 0, 1)], **let_down()))


def girl_young_poor_summer(body):
    """阿蘅夏天的穷人家一身：洗淡了的碎花短袖衫，蓝布裙子长个子接过一截，接的是同一块花布；黑布鞋，红毛线结。"""
    def more(s, K, C, SL, SR):
        k = s.H / 1.70
        hull = D.Hull([W.shell(K, True)])
        X = np.roll(K, K.shape[1] // 2, axis=1)
        c, _, _ = W.turn(X, hull, .065, wide=.02, stand=.010 * k, fall=.040 * k, tip=.050 * k, gorge=.97, notch=.006, soft=True)
        out = [piece("shirtcollar", c, False, "inner", (2, 2), relief=W.edge_relief)]
        q = Cloth(K, True)
        waist = np.interp(s.J["hips"][1] + .100 * k, K[..., 1].mean(1)[::-1], q.down[::-1])
        mid = lambda v: Y.ends(K[:, :K.shape[1] // 2 + 1], False, int(np.interp(v, q.down, np.arange(len(K)))))
        for i, (y, t) in enumerate(zip(np.linspace(.060 * k, waist - .030 * k, 5), ("paper", "paper", "accent", "paper", "paper"))):
            out.append(piece("zip_btn%d" % i, W.stud(q, mid(y), y, .0062 * k, .0040), True, t, (1, 1), flat=True))
        out += [Y.sleeve_hem(S, n, "top", .13, .0032) for n, S in (("l", SL), ("r", SR))]
        at = W.head_at(s, 58, 24, .33)
        o = unit(at - s.b["skull"][0])
        return out + [piece("hairpin_%d" % i, p, True, "stripe", (1, 1)) for i, p in enumerate(W.bow(at + o * .004, unit(np.cross([0, 1.0, 0], o)) + np.array([0, .3, 0]), (0, 1, 0), .034, tails=1.4))]
    out = W._young(body, True, dict(slot="top", hem=.045, neck=.006, dip=.022, ease=lerp([0, .3, .6, 1], [.005, .010, .011, .008])),
                    dict(ease=lerp([0, .06, .14, .26, .36, .43, 1], [.002, .007, .018, .025, .026, .026, .026]), short=.42),
                    dict(kind="skirt", rise=.140, even=True, flare=.17, pleats=14, deep=.016, long=.80, snug=.011, band_off=.0040, under=1.10, true=True, slot="bottom", band="metal", sock=.26, shoes="cloth"), None, more)
    return _sash(out)


def boy_young_poor_winter(body):
    """小满冬天的穷人家一身：军绿棉大衣，咖啡色的毛领子竖着，双排铜扣，肩上补过，青毛线围巾，解放鞋。大得能把两个人裹进去。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.76
        c = Cloth(C, False)
        H = c.down[-1]
        out = gold(c, np.array([.30, .43, .56, .69]) * H, k, half=.062, r=.0120)
        for j, sd in enumerate((.165, -.165)):
            out.append(piece("placket_pocket%d" % j, W.patch(c, sd * k, .640 * H, .135 * k, .062 * k, .0064, tilt=.10 * np.sign(sd), round_=.10), False, "trim", (1, 1), flip=False, relief=W.flap_relief))
        W_ = Y.ends(C, False, int(.10 * len(C)))
        out.append(mend(C, False, .290 * W_, .060 * k, .110 * k, .078 * k, "leather", .06, "placket_mend0"))
        out.append(elbow(SR, "r", .085, .115, "leather"))
        for n, S in (("l", SL), ("r", SR)):
            out.append(piece("sleevecuff_" + n, gaussian_filter1d(W.cuff(S, .900, .955, .0050), .8, axis=0), True, "trim", (2, 6), relief=lambda s_, r_, W2, H_: stitch(np.minimum(r_, H_ - r_) - .005, s_)))
        return out + W.scarf(s, C, .007)
    pad = lambda s, r, W_, H: .0005 * W.bump((r / .085) % 1 - .5, .4) + seam(s - W_ * .5) + seam(s - W_ * .27) + seam(s - W_ * .73) + stitch(H - r - .014, s)
    out = W._suit(body, False, dict(W.TROUSERS, shoes="sneaker", hem=-.022, relief=W.jean_relief, ease=lerp([0, .15, .3, .55, .8, 1], [.006, .014, .020, .026, .028, .026])), dict(hem=.02, dip=.046, show=.45, ease=lerp([0, .3, .6, .95, 1], [.006, .008, .012, .016, .012])),
                  dict(stuff="wool", hem=-.250, open=.3, shut=1, meet=True, lip=True, cap=.24, hold=.30, nip=.55, gravity=.7, slack=1.0, limp=lerp([0, .15, .42, .56, .75, 1], [1, 1.02, 1.06, 1.05, 1.04, 1.02]), relief=lambda s, r, W_, H: pad(s, r, W_, H) + W.peacoat_relief(.090, .24)(s, r, W_, H), arm=lambda s, r, W_, H: seam(s - W_ * .02) + .0005 * W.bump((r / .085) % 1 - .5, .4),
                       ease=lerp([0, .12, .3, .48, .7, 1], [.009, .018, .040, .046, .056, .068]), sleeve=lerp([0, .09, .18, .5, .9, 1], [.003, .009, .024, .029, .029, .030])),
                  dict(low=.22, neck=56, lapel=True), dict(wide=.090, stand=.040, fall=.066, tip=.088, gorge=.74), ("inner",), more, let_down("ink"))
    return _fur_collar(out)


def girl_young_poor_winter(body):
    """阿蘅冬天的穷人家一身：大红大花的棉袄，立领盘扣，姥姥絮的棉花，蓝布套袖，红毛线围巾，厚棉裤膝盖上补着花布，黑棉鞋。"""
    def more(s, C, K, SL, SR):
        k = s.H / 1.66
        c = Cloth(C, False)
        out = [piece("collar", W.upright(C, .044, .30), False, "trim", (2, 4), relief=W.edge_relief)]
        out.append(piece("placket", W.ribbon(np.concatenate([C[:, -30:-1], C[:, 1:30]], 1), False, [(.5, .015), (.5, .985)], .016, .0050, n=90), False, "trim", (3, 1), flip=False, relief=lambda s_, r, W_, H: stitch(np.minimum(s_, W_ - s_) - .003, r)))
        X = np.concatenate([C[:, -40:-1], C[:, 1:40]], 1)
        q = Cloth(X, False)
        for i, y in enumerate((.075, .27, .465, .66, .855)):  # 一字盘扣
            u0 = .5 * (X.shape[1] - 1)
            run = np.linalg.norm(np.diff(X[int(y * (len(X) - 1))], axis=0), axis=-1).mean()
            for j, d in enumerate((-1, 1)):
                t = np.linspace(0, 1, 24)
                x, z = d * (.005 + .034 * np.sin(np.pi * t) ** .8), .0052 * np.sin(2 * np.pi * t)
                w, n = q.at(u0 + x / run, y * (len(X) - 1) + z / q.down[-1] * (len(X) - 1))
                out.append(piece("frog_%d_%d" % (i, j), W.piping(w + n * .0095, .0024), True, "trim", (1, 1)))
            w, n = q.at(np.array([u0]), np.array([y * (len(X) - 1.0)]))
            a, b = np.linspace(-np.pi, np.pi, 12, endpoint=False), np.linspace(.05, np.pi - .05, 7)[:, None]
            out.append(piece("frog_%d_k" % i, w[0] + n[0] * .011 + np.stack([np.sin(b) * np.cos(a), np.sin(b) * np.sin(a), np.cos(b) + 0 * a], -1) * .0058, True, "trim", (1, 1)))
        out.append(piece("hemband", W.ribbon(C, False, [(0, .984), (1, .984)], .018, .0060, n=160), False, "trim", (4, 1), flip=False))
        for n, S in (("l", SL), ("r", SR)):
            q_ = W.cuff(S, .56, .985, .0050)
            t = np.linspace(0, 1, len(q_))[:, None]
            N = D.normals(q_, True)
            N = N * np.sign(((q_ - q_.mean(1, keepdims=True)) * N).sum())
            puff = .0075 * np.clip(np.minimum(t, 1 - t) / .16, 0, 1) ** .6
            out.append(piece("sleevecuff_" + n, gaussian_filter1d(q_ + N * puff[..., None], .8, axis=0), True, "leather", (2, 4), relief=lambda s_, r_, W_, H_: .0012 * W.bump(np.minimum(r_, H_ - r_) - .010, .0025) + stitch(np.minimum(r_, H_ - r_) - .016, s_)))
        at = W.head_at(s, 58, 24, .33)
        o = unit(at - s.b["skull"][0])
        return out + W.scarf(s, C, .007) + [dict(knee(s, "l", .105, .125, "top", .050, .06))] + [piece("hairpin_%d" % i, p, True, "stripe", (1, 1)) for i, p in enumerate(W.bow(at + o * .004, unit(np.cross([0, 1.0, 0], o)) + np.array([0, .3, 0]), (0, 1, 0), .034, tails=1.4))]
    return W._suit(body, True, dict(W.TROUSERS, shoes="cloth", hem=-.020, relief=W.jean_relief, ease=lerp([0, .15, .3, .55, .8, 1], [.006, .014, .021, .027, .029, .027])), dict(hem=.05, dip=.040, show=.20, ease=lerp([0, 1], [.004, .008])),
                   dict(stuff="wool", hem=-.055, open=.3, lip=True, cap=.24, relief=W.quilt_relief, arm=W.quilt_relief, ease=lerp([0, .12, .3, .5, .75, 1], [.006, .012, .025, .030, .037, .044]), sleeve=lerp([0, .09, .18, .5, .9, 1], [.002, .006, .016, .020, .020, .018])),
                   None, None, ("inner",), more)
