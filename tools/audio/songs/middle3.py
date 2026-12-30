"""middle3《晾衣绳》：雷鬼里最软的那一路（lovers rock），76 BPM，28 小节 88 秒。底鼓不踩第一拍，和军鼓边一起落在第三拍；吉他和风琴全在反拍上，贝斯唱主角。
礼拜天的太阳，被单在绳子上一鼓一鼓。"""
from . import layers
from .band import *
from .palette import night
from .theme import *
from .voice import sing

INTRO, V1, CH1, BRK, CH2, OUT = 0, 2, 10, 18, 19, 27
BARS = 28
VER = [["D"], ["Bm7"], ["G"], ["A"]] * 2
CHO = [["Gmaj7"], ["F#m7"], ["Em7"], ["D"], ["Gmaj7"], ["F#m7"], ["Em7", "A"], ["D"]]
# 主旋律留着「3 5 6」，长音都晃到后半拍
VQ = [(.5, .5, 3, 0), (1, .5, 5, 0), (1.5, 1, 6, 0), (2.5, .5, 5, 0), (3, .5, 3, 0), (4, .5, 6, 0), (4.5, .5, 5, 0), (5, 1.5, 3, 0),
      (16.5, .5, 3, 0), (17, .5, 5, 0), (17.5, 1, 6, 0), (18.5, .5, 1, 1), (19, .5, 6, 0), (20, .5, 1, 1), (20.5, .5, 6, 0), (21, 1.5, 5, 0)]
VM = [(8.5, .5, 2, 1), (9, .5, 1, 1), (9.5, 1, 6, 0), (10.5, .5, 1, 1), (11, .5, 6, 0), (12, .5, 5, 0), (12.5, .5, 6, 0), (13, 2, 2, 0),
      (24.5, .5, 2, 1), (25, .5, 1, 1), (25.5, 1, 6, 0), (26.5, .5, 5, 0), (27, .5, 6, 0), (28, .5, 7, 0), (28.5, .5, 1, 1), (29, 1.75, 2, 1)]
CQ = [(0, 1, 3, 1), (1, .5, 2, 1), (1.5, 1.5, 1, 1), (3.5, .5, 1, 1), (4, 1, 2, 1), (5, .5, 1, 1), (5.5, 1.5, 6, 0),
      (16, 1, 3, 1), (17, .5, 2, 1), (17.5, 1.5, 1, 1), (19.5, .5, 1, 1), (20, .5, 5, 1), (20.5, .5, 3, 1), (21, 2, 2, 1)]
CM = [(8, 1, 1, 1), (9, .5, 7, 0), (9.5, 1.5, 6, 0), (11.5, .5, 5, 0), (12, .5, 6, 0), (12.5, .5, 5, 0), (13, 2, 3, 0),
      (24, 1, 2, 1), (25, .5, 3, 1), (25.5, .5, 2, 1), (26, 1, 7, 0), (27, .5, 6, 0), (27.5, 3, 1, 1)]


def build():
    s = Song(76, BARS, swing=.26, name="middle3", human=.007)
    B = lambda b: b * 4
    ch = chords([["Gmaj7"], ["A"]], 0) + chords(VER, B(V1)) + chords(CHO, B(CH1)) + chords([["Gm6"]], B(BRK)) + chords(CHO, B(CH2)) + chords([["D6/9"]], B(OUT))
    cho = set(range(CH1, BRK)) | set(range(CH2, OUT))
    main = [b for b in range(1, OUT) if b != BRK]
    drop = {"k": "....9...", "rim": "....8...", "h": ".6464646", "o": "........"}
    ev = merge(groove([b for b in main if b not in cho], drop), groove([b for b in cho if b % 4 != 1], {"k": "....9...", "s": "....7...", "rim": "....7..3", "h": ".6565656"}),
               groove([b for b in cho if b % 4 == 1], {"k": "....9...", "s": "....7...", "rim": "......57", "h": ".656565.", "o": ".......6"}),
               {"t1": [(B(1) - 1, .7), (B(CH1) - 1, .6), (B(CH1) - .67, .7)], "t2": [(B(1) - .67, .75), (B(CH2) - .67, .7)], "t3": [(B(1) - .33, .8), (B(CH1) - .33, .8), (B(CH2) - .33, .8)],
                "c": [(B(CH1), .55), (B(CH2), .6)], "k": [(B(1), .7), (B(CH1), .8), (B(CH2), .8), (B(OUT), .8)]})
    s.kicks = sorted(x for x, _ in ev["k"])
    s.put("drums", "kit", lp(drums(s, ev, room=.3, rt=.5, squash=.3, tune=-1), 12000), -18.5)
    cg = [(B(b) + x, .2, m, v) for b in range(V1, OUT) for x, m, v in ((1.5, 63, .5), (2.5, 64, .45), (3, 64, .6), (3.5, 63, .65))]
    s.put("drums", "conga", verb(pan(font(s.notes(cg, "cg"), s.n, 128, 8), .55), .9, .2), -27)

    bs = []
    for i, (b, du, r, h, nm) in enumerate(ch):
        r2 = r if r > 29 else r + 12
        five, bar = (r2 + 7 if r2 < 35 else r2 - 5), int(b // 4)
        third = r2 + (3 if nm in ("Bm7", "F#m7", "Em7", "Gm6") else 4)
        if b >= B(OUT):
            bs += [(b, 3, r2, .9)]
        elif du < 3:
            bs += [(b, .8, r2, .95), (b + 1, .4, r2, .7), (b + 1.5, .4, five, .7)]
        elif bar % 2 == 0:
            bs += [(b, .9, r2, .95), (b + 1, .4, r2, .7), (b + 1.5, .8, third, .75), (b + 2.5, .4, five, .75), (b + 3, .8, r2, .8)]
        else:
            bs += [(b + .5, .4, r2, .75), (b + 1, .8, r2, .9), (b + 2, .4, five, .75), (b + 2.5, .4, third, .7), (b + 3, .4, r2, .8), (b + 3.5, .4, r2 + 2, .6)]
    s.put("base", "bass", peak(lp(pbass(s, bs, dirt=1.2), 3500), 90, .8, 2.5), -14.5)

    sk = strum(bars_of(ch, set(range(0, OUT))), "..x.D.x.", .75, step=.5, strings=(2, 5), gap=.005)          # 反拍：第二、四拍一刮就收
    sk = [(a, min(d, .16), *r) for a, d, *r in sk]
    sk2 = [(b + x, .14, m + 12, .7) for b, du, _, h, _ in ch if b < B(OUT) for x in np.arange(1, du, 2) for m in h[-3:]]
    s.put("base", "skank", verb(pan(amp(di(s, sorted(sk + [(a, d, m, v, 0, False) for a, d, m, v in sk2]), "sk", .7), "clean", 0), .55), .8, .16), -21.5)
    bub = [(b + x, d, m, v) for b, du, _, h, _ in ch if b < B(OUT) for k in np.arange(0, du, 1) for x, d, v in ((k + .5, .22, .7), (k + .75, .12, .4)) for m in h[-3:]]
    s.put("base", "bubble", pan(organ(s, bub, "bub", 16, fast=False, drive=.2), -.5), -23.5)
    pn = [(b + x, .3, m, .62) for b, du, _, h, _ in ch if b < B(OUT) for x in np.arange(1, du, 2) for m in h[-3:]]
    s.put("base", "piano", verb(pan(font(s.notes(pn, "pn"), s.n, 0, 0), -.2), 1.0, .16), -25)
    pad = [(b, du * .98, m, .5) for b, du, _, h, _ in ch if int(b // 4) in cho | {BRK, OUT} for m in h[-3:]]
    s.put("base", "strings", verb(hp(font(s.notes(pad, "sg"), s.n, 0, 48), 200), 2.0, .3), -28)
    hn = [(b + x, d, m, v) for b, du, _, h, _ in ch if int(b // 4) in cho and int(b // 4 - (CH1 if b < B(BRK) else CH2)) % 4 == 3 for x, d, v in ((1.5, .3, .8), (2.5, .3, .85), (3, .8, .9)) for m in h[-3:]]
    s.put("base", "horns", verb(pan(hp(font(s.notes(hn, "hn"), s.n, 0, 61), 180), .25), 1.2, .22), -23)

    q = L([(2, .5, 3, 0), (2.5, .5, 5, 0), (3, 2, 6, 0)], 0, vel=.6) + L(VQ, B(V1), vel=.7) + L(CQ, B(CH1), vel=.8) + L([(0, .5, 2, 0), (.5, .5, 5, 0), (1, 2.5, 2, 1)], B(BRK), vel=.6) + L(CQ, B(CH2), vel=.85)
    m = L([(6, .5, 2, 1), (6.5, .5, 1, 1), (7, .75, 6, 0)], 0, vel=.6) + L(VM, B(V1), vel=.7) + L(CM, B(CH1), vel=.8) + L(CM, B(CH2), vel=.85) + L([(0, 3, 3, 1)], B(OUT), vel=.5)
    qx = norm_(font(s.notes([(a, d, mm, v) for a, d, mm, v in q], "q", leg=1.05), s.n, 0, 24)) + .6 * norm_(font(s.notes(q, "q2", leg=1.0), s.n, 0, 26))
    s.put("qing", "q", verb(pingpong(pan(comp(peak(hp(qx, 130), 2400, .8, 2.5), -20, 3, .006, .1), -.14), s.t(.75), .3, .16), 1.3, .18), -16.4)
    N = s.notes(m, "m", late=.014)
    v = norm_(st(sing(N, s.n, ("o", "a", "u"), seed=5))) + .3 * norm_(st(font(N, s.n, 0, 73)))
    s.put("mei", "m", verb(pingpong(pan(comp(peak(hp(st(v), 190), 2900, .8, 2), -20, 3, .008, .11), .12), s.t(.75), .32, .18), 1.6, .22), -16.4)
    hm = under(CQ + CM, B(CH1)) + under(CQ + CM, B(CH2))
    s.put("he", "tenor", verb(pan(bow(s, hm, "tn", 65), .35), 1.6, .26), -27)
    layers.tails(s, ch, q + m, (0, 12), -29, lo=74)
    layers.reply(s, ch, q + m, (0, 61), -18.5)                     # 歇气的地方铜管接话，副歌两个人在后头「唔」
    layers.oohs(s, ch, cho, -18.5)
    night(s, ch, -28, rt=2.4)
    s.warm(4, -2, 1)
    s.arc([(0, -1.5), (V1, -1.6), (CH1, 0), (BRK, -3), (CH2, .4), (OUT, -2)])
    s.bloom([(CH1, BRK), (CH2, OUT)], 2.2, 1.2, 1.2)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("break", BRK), ("chorus2", CH2), ("outro", OUT)]
