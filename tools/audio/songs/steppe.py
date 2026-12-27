"""steppe《跑马》：草原民谣摇滚，126 BPM，34 小节 65 秒。三根弦的弹拨滚着往前跑，手鼓打马蹄，琴弓拉长调，副歌失真吉他垫底。坡一直抬到天边，马群往那边去。"""
from . import layers, live
from .band import *
from .theme import *
from .voice import sing

INTRO, V1, CH1, BRK, CH2, OUT = 0, 4, 12, 20, 24, 32
BARS = 34
PLACE = {"scenes": ["steppe"]}
VER = [["Bm7"], ["D"], ["G"], ["A"], ["Bm7"], ["D"], ["Em7"], ["A"]]
CHO = [["G"], ["D"], ["A"], ["Bm7"], ["G"], ["D/F#"], ["Em7", "A"], ["D"]]
VQ = [(0, 1.5, 6, 0), (1.5, .5, 1, 1), (2, 2, 2, 1), (4, 1, 3, 1), (5, .5, 2, 1), (5.5, 2.5, 1, 1), (16, 1.5, 6, 0), (17.5, .5, 1, 1), (18, 2, 2, 1), (20, 1, 5, 1), (21, .5, 3, 1), (21.5, 2.5, 2, 1)]
VM = [(8, 1.5, 2, 1), (9.5, .5, 1, 1), (10, 2, 6, 0), (12, 1, 5, 0), (13, .5, 6, 0), (13.5, 2.5, 5, 0), (24, 1.5, 2, 1), (25.5, .5, 1, 1), (26, 2, 6, 0), (28, 1, 5, 0), (29, .5, 6, 0), (29.5, 2, 2, 1)]
CQ = [(0, 1, 5, 1), (1, .5, 3, 1), (1.5, 2, 2, 1), (4, 1, 3, 1), (5, .5, 2, 1), (5.5, 2, 1, 1), (8, 1, 2, 1), (9, .5, 3, 1), (9.5, 1.5, 5, 1), (11, 1, 3, 1), (12, 1, 2, 1), (13, .5, 1, 1), (13.5, 2, 6, 0)]
CM = [(16, 1, 5, 1), (17, .5, 3, 1), (17.5, 2, 2, 1), (20, 1, 3, 1), (21, .5, 2, 1), (21.5, 2, 1, 1), (24, 1, 5, 0), (25, .5, 6, 0), (25.5, .5, 1, 1), (26, 1, 2, 1), (27, 1, 3, 1), (28, 3.5, 1, 1)]


def build():
    s = Song(126, BARS, name="steppe", human=.006)
    B = lambda b: b * 4
    ch = chords([["Bm7"], ["Bm7"], ["G"], ["A"]], 0) + chords(VER, B(V1)) + chords(CHO, B(CH1)) + chords([["Bm7"], ["Bm7"], ["G"], ["A"]], B(BRK)) + chords(CHO, B(CH2)) + chords([["D"], ["D"]], B(OUT))
    cho = set(range(CH1, BRK)) | set(range(CH2, OUT))
    g16 = lambda bars, p: groove(bars, p, step=.25)
    run = [b for b in range(2, OUT) if b not in (BRK, BRK + 1)]
    hd = merge(g16(run, {"dum": "9.......8.......", "thud": "....7.......7...", "tom": "..53..53..53..54"}), g16(cho, {"tap": "6.436.436.436.43", "dum": "......6.......6."}),
               g16([BRK, BRK + 1], {"dum": "8..............."}), g16([CH1 - 1, CH2 - 1], {"tom": "........55667789"}), {"dum": [(B(OUT), 1.0)]})
    s.put("drums", "hand", verb(live.hands(s, hd), .9, .2), -18.5)
    ev = merge(g16(sorted(cho), {"k": "9.....6.8.......", "s": "....8.......8...", "h": "5.4.5.4.5.4.5.4."}), {"c": [(B(CH1), .6), (B(CH2), .7), (B(CH2 + 4), .4), (B(OUT), .6)], "k": [(B(OUT), .9)]})
    s.kicks = sorted(x for x, _ in ev["k"])
    s.put("drums", "kit", drums(s, ev, room=.25, rt=.7, squash=.4), -21)

    bs = []
    for b, du, r, h, nm in ch:
        r2 = r if r > 29 else r + 12
        if b < B(2) or b >= B(OUT):
            bs += [(b, 3.5, r2, .8)] if b != B(BARS - 1) else []
            continue
        for k in np.arange(0, du, 2):
            bs += [(b + k, .7, r2, .92), (b + k + 1, .4, r2, .7), (b + k + 1.5, .4, r2 + (12 if r2 < 33 else 0), .75)]
    s.put("base", "bass", pbass(s, bs, dirt=1.5), -13.5)
    # 弹拨：长短短、长短短，马蹄的点子
    pk = []
    for b, du, r, h, nm in ch:
        if b >= B(OUT):
            pk += [(b + .04 * j, 3, m, .7) for j, m in enumerate((50, 57, 62, 66))] if b == B(OUT) else []
            continue
        up = sorted({m + 12 if m < 55 else m for m in h})
        for i in range(int(du)):
            for x, j, v in ((0, 0, .8), (.5, 1 + i % 2, .55), (.75, 2, .62)):
                pk.append((b + i + x, .5, up[j % len(up)], v))
    lute = font(s.notes(pk, "pk"), s.n, 0, 106)
    s.put("base", "lute", verb(pan(peak(hp(lute, 110), 2400, .8, 2), -.4), .9, .14), -16)
    s.put("base", "guitar", verb(pan(wood(s, strum(bars_of(ch, set(range(V1, OUT))), "D.DU.UDU", .6), "gt"), .45), .8, .12), -19)
    pw = strum(bars_of(ch, cho), "D...D...", .8, strings=(0, 3))
    s.put("base", "crunch", verb(guitars(s, pw, "cr", "crunch", .5, .9, -2), .9, .12), -25)
    dro = [(b, du * .99, m, .5) for b, du, _, h, _ in ch for m in h[-3:]]
    s.put("base", "strings", verb(hp(font(s.notes(dro, "sg"), s.n, 0, 48), 160), 2.6, .32), -25.5)
    # 长调：过门里一个人在坡上喊，尾音往下滑
    q = L([(0, 3.5, 6, 0), (4, 1, 1, 1), (5, 2.5, 2, 1), (8, 1.5, 5, 1), (9.5, .5, 3, 1), (10, 2, 2, 1), (12, 3, 6, 0)], 0, vel=.7) + L(VQ, B(V1), vel=.75) + L(CQ, B(CH1), vel=.85) + L(CQ, B(CH2), vel=.9)
    m = L(VM, B(V1), vel=.75) + L(CM, B(CH1), vel=.85) + L([(0, 3, 3, 1), (3, .5, 5, 1), (3.5, 4, 6, 1), (8, 1, 5, 1), (9, .5, 3, 1), (9.5, 2, 2, 1), (12, 3.5, 2, 1)], B(BRK), vel=.85) + L(CM, B(CH2), vel=.9) + L([(0, 5, 1, 1)], B(OUT), vel=.7)
    low = [(a, d, mm - 12, v) for a, d, mm, v in q]
    fd = norm_(bow(s, low, "mk", 42, 0, 2, .01)) + .6 * norm_(bow(s, low, "mf", 110, 0, 1, .014)) + .35 * norm_(bow(s, q, "mh", 40, 0, 0, .012))
    s.put("qing", "q", verb(pan(comp(peak(fd, 1200, .8, 2), -20, 2.5, .01, .12), -.1), 1.8, .22), -19.5)
    N = s.notes(m, "m", late=.012)
    v = norm_(st(sing([(a, d, mm - 12, vv, *r) for a, d, mm, vv, *r in N], s.n, ("a", "o", "ua"), seed=77, man=True))) + .4 * norm_(st(sing(N, s.n, ("a", "o"), seed=78)))
    s.put("mei", "m", verb(pingpong(pan(comp(peak(hp(v, 160), 2800, .8, 2), -20, 3, .008, .1), .12), s.t(.75), .3, .16), 2.2, .26), -19.5)
    s.put("he", "low", verb(pan(bow(s, under(CQ + CM, B(CH1)) + under(CQ + CM, B(CH2)), "va", 41), .35), 1.8, .26), -21)
    s.warm(3, -2, 2)
    s.arc([(0, -2.5), (V1, -1.5), (CH1, 0), (BRK, -2.5), (CH2, .4), (OUT, 0)])
    s.bloom([(CH1, BRK), (CH2, OUT)], 2.5, 1, 1)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("break", BRK), ("chorus2", CH2), ("outro", OUT)]
