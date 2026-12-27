"""market《赶集》：放克，106 BPM，32 小节 72 秒。勾弦贝斯、哇音吉他、击弦古钢琴、铜管、康加鼓，从肉案子跟前一拐一拐地挤过去。"""
from .band import *
from .theme import *

INTRO, V1, CH1, BRK, CH2, OUT = 0, 4, 12, 20, 22, 30
BARS = 32
PLACE = {"scenes": ["market", "fair"], "zones": ["market"]}
VAMP = [["Bm7"], ["E7"]]
CHO = [["Gmaj7"], ["A13sus"], ["F#m7"], ["Bm7"], ["Gmaj7"], ["A13sus"], ["Bm7"], ["Bm7"]]
VQ = [(.5, .25, 6, 0), (.75, .25, 6, 0), (1, .5, 1, 1), (1.75, .25, 6, 0), (2, .5, 5, 0), (2.75, .75, 6, 0),
      (8.5, .25, 6, 0), (8.75, .25, 6, 0), (9, .5, 1, 1), (9.75, .25, 2, 1), (10, .5, 3, 1), (10.75, .5, 2, 1), (11.5, .5, 1, 1)]
VM = [(4, .5, 2, 1), (4.75, .25, 2, 1), (5, .5, 3, 1), (5.75, .25, 2, 1), (6, .5, 7, 0), (6.75, 1, 6, 0),
      (12, .5, 2, 1), (12.75, .25, 2, 1), (13, .5, 3, 1), (13.75, .75, 6, 1), (14.75, .25, 3, 1), (15, .75, 2, 1)]
CQ = [(0, .75, 3, 1), (.75, .75, 2, 1), (1.5, .5, 1, 1), (2, .75, 2, 1), (2.75, 1, 6, 0), (4, .75, 3, 1), (4.75, .75, 2, 1), (5.5, .5, 1, 1), (6, .75, 2, 1), (6.75, 1, 5, 1),
      (16, .75, 3, 1), (16.75, .75, 2, 1), (17.5, .5, 1, 1), (18, .75, 2, 1), (18.75, 1, 6, 0), (20, .5, 5, 0), (20.5, .5, 7, 0), (21, .5, 2, 1), (21.5, 1.75, 3, 1)]
CM = [(8, .75, 3, 1), (8.75, .75, 2, 1), (9.5, .5, 7, 0), (10, .5, 5, 0), (10.75, .5, 7, 0), (11.25, .5, 5, 0), (12, .25, 6, 0), (12.25, .25, 1, 1), (12.5, 1, 2, 1), (13.75, .25, 1, 1), (14, 1.5, 6, 0),
      (24, .25, 6, 0), (24.25, .25, 1, 1), (24.5, .5, 2, 1), (25, .5, 3, 1), (25.75, .25, 2, 1), (26, .5, 1, 1), (26.75, .25, 6, 0), (27, 1.5, 6, 0)]


def build():
    s = Song(106, BARS, swing=.16, name="market", human=.004)
    B = lambda b: b * 4
    ch = chords(VAMP * 2, 0) + chords(VAMP * 4, B(V1)) + chords(CHO, B(CH1)) + chords([["Em7"], ["F#7"]], B(BRK)) + chords(CHO, B(CH2)) + chords(VAMP[:1] * 2, B(OUT))
    cho = set(range(CH1, BRK)) | set(range(CH2, OUT))
    g16 = lambda bars, p: groove(bars, p, step=.25)
    main = [b for b in range(2, OUT) if b not in (CH1 - 1, BRK, BRK + 1, OUT - 1)]
    ev = merge(g16([b for b in main if b % 2 == 0], {"k": "9..5..8...6.....", "s": "....9..2.2..9..3", "h": "7363736373637363"}),
               g16([b for b in main if b % 2], {"k": "9..5......86..5.", "s": "....9..2.3..9...", "h": "736373637363736.", "o": "...............7"}),
               g16([b for b in cho if b != OUT - 1], {"tb": "..5...6...5...6."}), g16([CH1 - 1, OUT - 1], {"k": "9..5..8.8.......", "s": "....9.....678989", "h": "73637363........"}),
               g16([BRK], {"k": "9.......8.......", "h": "5.5.5.5.5.5.5.5."}), g16([BRK + 1], {"k": "9.......9.......", "s": "..........567899"}),
               {"c": [(B(b), .8) for b in (V1, CH1, CH2, OUT)], "c2": [(B(CH2 + 4), .6)], "k": [(B(OUT), 1)], "s": [(B(OUT) + 1.5, .9)]})
    s.kicks = sorted(x for x, _ in ev["k"])
    s.put("drums", "kit", drums(s, ev, room=.16, rt=.35, squash=.5), -17)
    cg = [(B(b) + x, .2, m, v) for b in range(0, OUT) for x, m, v in ((0, 64, .5), (.75, 63, .6), (1, 62, .5), (1.5, 63, .8), (2, 64, .5), (2.5, 63, .5), (2.75, 63, .7), (3.5, 64, .8), (3.75, 64, .6))]
    s.put("drums", "conga", verb(pan(font(s.notes(cg, "cg"), s.n, 128, 8), .5), .6, .15), -25)
    cb = [(B(b) + x, .1, 56, .5) for b in cho for x in (0, 1, 2, 3)]
    s.put("drums", "bell", verb(pan(font(s.notes(cb, "cb"), s.n, 128, 8), -.6), .5, .1), -34)

    bs = []
    for i, (b, du, r, h, nm) in enumerate(ch):
        nx = ch[i + 1][2] if i + 1 < len(ch) else r
        r = r if r > 27 else r + 12
        sev = 11 if nm == "Gmaj7" else 10
        if b >= B(OUT):
            bs += [(b, .5, r, 1), (b + 1.5, .3, r + 12, .9)] if b == B(OUT) else []
        else:
            bs += [(b, .4, r, 1), (b + .75, .15, r, .7), (b + 1, .15, r + 12, .95), (b + 1.75, .2, r + sev, .7), (b + 2, .15, r + 12, .9), (b + 2.5, .3, r, .85), (b + 3, .2, r + 7, .75), (b + 3.25, .15, r + sev, .7),
                   (b + 3.5, .2, r + 12, .9), (b + 3.75, .2, nx + (1 if nx < r else -1), .7)]
    slap = norm_(pbass(s, bs, prog=33, dirt=1.7, pick=.4)) + .55 * norm_(st(font(s.notes(bs, "pb"), s.n, 0, 36).mean(1)))
    s.put("base", "bass", comp(slap, -18, 4, .004, .08), -16.5)
    cl = [(b + x, d, m + 0, v) for b, du, _, h, _ in ch if b < B(OUT) for x, d, v in ((0, .12, .8), (.5, .1, .5), (.75, .2, .85), (1.5, .1, .6), (1.75, .2, .9), (2.5, .1, .6), (3, .1, .5), (3.25, .2, .85)) for m in h[1:]]
    cx = norm_(font(s.notes(cl, "cl"), s.n, 0, 7))
    e = np.abs(lp(np.abs(cx.mean(1)), 9))
    wah = svf(cx, 420 + 2600 * np.clip(e / np.percentile(e, 98), 0, 1), 3.2, 1)                  # 自动哇音：弹得重，嘴张得大
    s.put("base", "clav", verb(pan(amp(wah.mean(1) + .25 * cx.mean(1), "chump"), -.55), .6, .1), -21.5)
    gt = strum([(b, du, n) for b, du, n in bars_of(ch, set(range(2, OUT)))], "x.xDx.Ux..xDx.U.", .8, step=.25, strings=(2, 5), gap=.005)
    s.put("base", "guitar", verb(pan(amp(di(s, gt, "gt", .9), "clean", 2), .55), .6, .1), -22)
    og = [(b, du * .97, m, .7) for b, du, _, h, _ in ch if int(b // 4) in cho | {BRK, BRK + 1} for m in h]
    s.put("base", "organ", organ(s, og, "og", 17), -26)
    hn = []
    for b, du, r, h, nm in ch:
        bar = int(b // 4)
        top = sorted(h)[-3:]
        if bar in cho:
            hit = ((2.75, .8, 1),) if bar % 2 == 0 else ((.5, .15, .8), (1.5, .15, .85), (3, .2, .9), (3.5, .25, 1))
        elif V1 <= bar < CH1 and bar % 4 == 3:
            hit = ((1.5, .15, .85), (2, .15, .85), (2.75, .15, .9), (3, .7, 1))
        elif bar in (BRK, BRK + 1):
            hit = ((0, 3.6, .7),)
        elif bar in (3, OUT):
            hit = ((0, .2, 1), (1.5, .25, 1))
        else:
            continue
        hn += [(b + x, d, m, v, *((-1.0,) if d > .5 else ())) for x, d, v in hit for m in top]
    hn = [n for n in hn if n[0] < B(OUT) or n[0] < B(OUT) + 2]
    ho = norm_(font(s.notes(hn, "hn"), s.n, 0, 61)) + .5 * norm_(font(s.notes([(a, d, m - 12, v) for a, d, m, v, *_ in hn], "bs"), s.n, 0, 67)) + .4 * norm_(font(s.notes([x[:4] for x in hn if x[2] == max(y[2] for y in hn if y[0] == x[0])], "tp"), s.n, 0, 56))
    s.put("base", "horns", verb(width(peak(hp(ho, 180), 2500, .8, 2), 1.3), .9, .16), -20)

    q = L(VQ, B(V1), vel=.75) + L(VQ, B(V1 + 4), vel=.8) + L(CQ, B(CH1)) + L(CQ, B(CH2))
    m = L(VM[:6], B(V1), vel=.75) + L(VM[6:], B(V1), vel=.75) + L(VM, B(V1 + 4), vel=.8) + L(CM, B(CH1)) + L(CM, B(CH2))
    qd = [(a, d, mm, v, -1.0 if d >= .7 else 0.0) for a, d, mm, v in q]
    s.put("qing", "q", verb(pan(comp(st(amp(di(s, qd, "ld", .7, 0, damp=.06), "crunch", -2)), -20, 3, .005, .1), -.12), 1.0, .16), -16)
    sx = bow(s, m, "sax", 65, 0, 2.5, .008)
    s.put("mei", "m", verb(pan(comp(sx, -20, 3, .006, .1), .12), 1.0, .16), -16)
    hm = under(CQ + CM, B(CH2))
    s.put("he", "tenor", verb(pan(bow(s, hm, "tn", 66), .35), 1.1, .18), -24)
    s.warm(3.5, -3, 1)
    s.arc([(0, -1), (V1, -2), (CH1, 0), (BRK, -1.5), (CH2, .4), (OUT, 0)])
    s.bloom([(CH1, BRK), (CH2, OUT)], 2.5, 1, 1)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("break", BRK), ("chorus2", CH2), ("outro", OUT)]
