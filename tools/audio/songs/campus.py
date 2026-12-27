"""campus《银杏道》：卧室流行，92 BPM，32 小节 83 秒。两把清音电吉他过合唱效果器一左一右分着弹，鼓干干的贴着耳朵，人声小声叠两遍，像戴着耳机从银杏底下骑过去。"""
from . import layers
from .band import *
from .engine import vox_line
from .theme import *

INTRO, V1, CH1, BRK, CH2, OUT = 0, 4, 12, 20, 22, 30
BARS = 32
PLACE = {"scenes": ["campus"]}
VER = [["Dmaj7"], ["Bm7"], ["Gmaj7"], ["A13sus"]] * 2
CHO = [["Gmaj7"], ["A"], ["F#m7"], ["Bm7"], ["Em7"], ["A13sus"], ["D"], ["Dmaj7"]]
VQ = [(.5, .5, 5, 0), (1, .5, 5, 0), (1.5, .5, 3, 0), (2, 1, 5, 0), (3.5, 1.5, 6, 0), (5.5, .5, 5, 0), (6, .5, 3, 0), (6.5, 1.25, 1, 0),
      (16.5, .5, 5, 0), (17, .5, 5, 0), (17.5, .5, 6, 0), (18, 1, 5, 0), (19.5, 1.5, 6, 0), (21.5, .5, 5, 0), (22, .5, 3, 0), (22.5, 1.25, 5, 0)]
VM = [(8.5, .5, 6, 0), (9, .5, 7, 0), (9.5, .5, 6, 0), (10, 1, 5, 0), (11.5, 1.5, 3, 0), (13.5, .5, 2, 0), (14, .5, 3, 0), (14.5, 1.25, 2, 0),
      (24.5, .5, 6, 0), (25, .5, 1, 1), (25.5, .5, 7, 0), (26, 1, 6, 0), (27.5, 1.5, 5, 0), (29.5, .5, 6, 0), (30, .5, 5, 0), (30.5, .5, 6, 0), (31, .5, 1, 1), (31.5, .5, 2, 1)]
CQ = [(0, 1.5, 3, 1), (1.5, .5, 2, 1), (2, 1, 1, 1), (3, .5, 6, 0), (3.5, 2, 2, 1), (6, .5, 7, 0), (6.5, .5, 1, 1), (7, .75, 2, 1),
      (16, 1.5, 2, 1), (17.5, .5, 1, 1), (18, 1, 6, 0), (19, .5, 1, 1), (19.5, 2, 3, 1), (22, .5, 2, 1), (22.5, .5, 1, 1), (23, .75, 2, 1)]
CM = [(8, 1.5, 2, 1), (9.5, .5, 1, 1), (10, 1, 7, 0), (11, .5, 5, 0), (11.5, 2, 6, 0), (14, .5, 5, 0), (14.5, .5, 6, 0), (15, .75, 1, 1),
      (24, 1.5, 1, 1), (25.5, .5, 6, 0), (26, 1, 5, 0), (27, .5, 6, 0), (27.5, 2.5, 3, 0)]
CM2 = CM[:8] + [(24, 1.5, 2, 1), (25.5, .5, 3, 1), (26, 1, 2, 1), (27, 3.5, 1, 1)]


def hush(s, seq, key, seed, vow=("u", "o", "ua", "o")):
    """贴着话筒小声唱，叠两遍。"""
    N = s.notes(seq, key, late=.012)
    a = vox_line(N, list(vow), s.n, .06, (5.3, 14, .34), .12, .02, .14, seed, 2, 6)
    b = vox_line(s.notes(seq, key + "2", late=.022), list(vow), s.n, .07, (5.0, 16, .36), .14, .02, .14, seed + 7, 2, 7)
    return norm_(a) + .4 * (pan(b, -.6) + pan(np.roll(b, 700, 0), .6)) / (np.abs(b).max() + 1e-9)


def build():
    s = Song(92, BARS, swing=.08, name="campus", human=.006)
    B = lambda b: b * 4
    ch = chords([["Dmaj7"], ["Bm7"], ["Gmaj7"], ["Gm6"]], 0) + chords(VER, B(V1)) + chords(CHO, B(CH1)) + chords([["Gmaj7"], ["Gm6"]], B(BRK)) + chords(CHO, B(CH2)) + chords([["Gm6"], ["Dmaj7"]], B(OUT))
    cho = set(range(CH1, BRK)) | set(range(CH2, OUT))
    main = [b for b in range(V1, OUT) if b not in (BRK, BRK + 1, CH1 - 1)]
    ev = merge(groove([b for b in main if b % 2 == 0], {"k": "8..3..7.", "s": "..8...8.", "h": "65656565"}),
               groove([b for b in main if b % 2], {"k": "8..5.7..", "s": "..8...83", "h": "6565656."}),
               groove([b for b in cho if b % 2], {"o": ".......5"}), groove(cho, {"tb": "..4...4."}),
               groove([2, 3], {"h": "4.4.4.4."}), groove([CH1 - 1], {"k": "8..5....", "s": "..8..568", "h": "6565...."}),
               {"c": [(B(b), .5) for b in (CH1, CH2)], "k": [(B(BRK), .8), (B(OUT), .7)], "s": [(B(BRK + 2) - 1, .6), (B(BRK + 2) - .5, .8)]})
    s.kicks = sorted(x for x, _ in ev["k"])
    s.put("drums", "kit", lp(comp(drums(s, ev, room=.08, rt=.3, squash=.6), -20, 5, .003, .09), 8800), -17.5)

    bs = []
    for i, (b, du, r, h, nm) in enumerate(ch):
        nx = ch[i + 1][2] if i + 1 < len(ch) else r
        r2 = r if r > 29 else r + 12
        if b < B(2):
            continue
        if int(b // 4) in cho:
            bs += [(b, 1.3, r2, .9), (b + 1.5, .4, r2 + 7 if r2 < 36 else r2 - 5, .65), (b + 2, .9, r2, .8), (b + 3, .4, r2 + 12 if r2 < 34 else r2, .7), (b + 3.5, .4, nx + (12 if nx < 30 else 0) + (2 if nx < r2 else -2), .6)]
        else:
            bs += [(b, 1.8, r2, .85), (b + 2.5, .4, r2, .5), (b + 3, .8, r2 + 7 if r2 < 36 else r2 - 5, .65)]
    s.put("base", "bass", pbass(s, bs, dirt=1.3), -16)

    # 两把吉他：左边分解和弦，右边高把位答一句，都过合唱效果器
    gl = picking(bars_of(ch, set(range(0, BARS))), "b.324.23", .62, .5, 2.4)
    gr = picking(bars_of(ch, set(range(2, OUT))), "..1.2.1.", .5, .5, 1.8)
    L1 = chorus(st(amp(di(s, gl, "gl", .55, 0), "clean", -2)), .0028, .9, .5)
    R1 = chorus(st(amp(di(s, [(a, d, m + 12, v, *r) for a, d, m, v, *r in gr], "gr", .6, 1), "clean", -2, 1)), .0028, .7, .5)
    s.put("base", "gtr_l", verb(pan(lp(L1, 9500), -.65), 1.1, .15), -20.5)
    s.put("base", "gtr_r", verb(pan(lp(R1, 9500), .65), 1.4, .2), -24.5)
    em = norm_(font(s.notes([(a, d, m, v) for a, d, m, v, *_ in gl], "em"), s.n, 0, 27))
    s.put("base", "gtr_real", verb(pan(chorus(em, .002, .8, .4), -.35), 1.1, .14), -22)
    s.put("base", "strum", verb(pan(chorus(st(amp(di(s, strum(bars_of(ch, cho), "D..uD.xU", .6, strings=(1, 5)), "st", .5, 2), "clean", 0)), .002, .8, .4), .4), .9, .12), -25)
    ep = [(b, du * .97, m, .5) for b, du, _, h, _ in ch for m in h[-3:]]
    s.put("base", "rhodes", verb(lp(font(s.notes(ep, "ep"), s.n, 0, 4), 5000), 1.6, .25), -25)

    q = L([(2, .5, 3, 0), (2.5, .5, 5, 0), (3, 2.5, 6, 0)], 0, vel=.55) + L(VQ, B(V1), vel=.68) + L(CQ, B(CH1), vel=.8) + L([(0, .5, 3, 0), (.5, .5, 5, 0), (1, 2.5, 6, 0)], B(BRK), vel=.6) + L(CQ, B(CH2), vel=.85) + L([(0, 1, 2, 1), (1, 1, 1, 1), (2, 1.75, 5, 0), (4, 3, 3, 0)], B(OUT), vel=.55)
    m = L([(8, .5, 2, 1), (8.5, .5, 1, 1), (9, 2.5, 6, 0)], 0, vel=.55) + L(VM, B(V1), vel=.7) + L(CM, B(CH1), vel=.8) + L(CM2, B(CH2), vel=.85)
    N = s.notes(q, "q", leg=1.05)
    qx = norm_(lp(font(N, s.n, 8, 0), 5200)) + .55 * norm_(chorus(font(N, s.n, 0, 27), .002, .8, .4))
    qx = comp(peak(hp(qx, 170), 2600, .8, 2), -20, 3, .006, .1)
    s.put("qing", "q", verb(pingpong(pan(qx, -.12), .1, .0, .16, n=1), 1.2, .16), -16.6)
    mx = comp(peak(hp(hush(s, m, "m", 61), 190), 2900, .8, 2.5), -20, 3, .006, .1)
    s.put("mei", "m", verb(pingpong(mx, .1, .0, .16, n=1), 1.3, .18), -18)
    hm = under(CQ + CM, B(CH1)) + under(CQ + CM2[:8], B(CH2))
    s.put("he", "v", verb(pan(hush(s, hm, "h", 83, ("u", "u", "o")), .3), 1.8, .26), -24)
    layers.tails(s, ch, q + m, (0, 9), -31, lo=79)
    s.warm(3, -2, 1)
    s.arc([(0, -2), (V1, -2), (CH1, 0), (BRK, -3), (CH2, .4), (OUT, -3)])
    s.bloom([(CH1, BRK), (CH2, OUT)], 2, 1.2, 1.2)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("break", BRK), ("chorus2", CH2), ("outro", OUT)]
