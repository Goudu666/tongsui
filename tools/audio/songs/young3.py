"""young3《夜宵》：非洲流行（afrobeats），104 BPM，36 小节 83 秒。底鼓和鼓边三三二地错着走，沙锤不停，贝斯像木鼓一样会往下滑；尼龙吉他、马林巴一问一答。
夏天夜里的大排档，谁都不急着回家。"""
from . import layers
from .band import *
from .engine import vox_line
from .palette import night
from .theme import *
from .voice import sing

INTRO, V1, CH1, BRK, CH2, OUT = 0, 4, 12, 20, 24, 32
BARS = 36
VER = [["Bm7"], ["Gmaj7"], ["D"], ["A"]] * 2
CHO = [["Gmaj7"], ["A"], ["F#m7"], ["Bm7"], ["Gmaj7"], ["A"], ["D"], ["D"]]
VQ = [(.5, .5, 6, 0), (1, .25, 6, 0), (1.5, .5, 1, 1), (2, .25, 6, 0), (2.5, .5, 5, 0), (3, .75, 3, 0), (4.5, .5, 3, 0), (5, .25, 5, 0), (5.5, 1, 6, 0),
      (16.5, .5, 6, 0), (17, .25, 6, 0), (17.5, .5, 1, 1), (18, .25, 2, 1), (18.5, .5, 1, 1), (19, .75, 6, 0), (20.5, .5, 6, 0), (21, .25, 5, 0), (21.5, 1, 3, 0)]
VM = [(8.5, .5, 3, 1), (9, .25, 2, 1), (9.5, .5, 1, 1), (10, .25, 2, 1), (10.5, .5, 1, 1), (11, .75, 6, 0), (12.5, .5, 5, 0), (13, .25, 6, 0), (13.5, 1, 2, 0),
      (24.5, .5, 3, 1), (25, .25, 2, 1), (25.5, .5, 1, 1), (26, .25, 2, 1), (26.5, .5, 3, 1), (27, .75, 5, 1), (28.5, .5, 3, 1), (29, .25, 2, 1), (29.5, 1.5, 2, 1)]
# 副歌：「3' 3' 2' 1'」一句喊两遍，落点抢在前半拍
CQ = [(0, .5, 3, 1), (.75, .5, 3, 1), (1.5, .5, 2, 1), (2, .5, 1, 1), (2.75, 1, 6, 0), (4, .5, 2, 1), (4.75, .5, 2, 1), (5.5, .5, 1, 1), (6, .5, 7, 0), (6.75, 1, 5, 0),
      (16, .5, 3, 1), (16.75, .5, 3, 1), (17.5, .5, 2, 1), (18, .5, 1, 1), (18.75, 1, 3, 1), (20, .5, 2, 1), (20.75, .5, 2, 1), (21.5, .5, 1, 1), (22, .5, 2, 1), (22.75, 1, 5, 1)]
CM = [(8, .5, 1, 1), (8.75, .5, 1, 1), (9.5, .5, 7, 0), (10, .5, 6, 0), (10.75, 1, 5, 0), (12, .5, 6, 0), (12.75, .5, 6, 0), (13.5, .5, 1, 1), (14, 1.5, 2, 1),
      (24, .5, 3, 1), (24.75, .5, 2, 1), (25.5, .5, 1, 1), (26, .5, 6, 0), (26.75, 1.25, 1, 1), (28.5, .5, 5, 0), (29, .5, 6, 0), (29.5, 2, 1, 1)]


def build():
    s = Song(104, BARS, swing=.1, name="young3", human=.004)
    B = lambda b: b * 4
    ch = chords([["Bm7"], ["Gmaj7"], ["D"], ["A"]], 0) + chords(VER, B(V1)) + chords(CHO, B(CH1)) + chords([["Bm7"], ["Gmaj7"], ["Em7"], ["A"]], B(BRK)) + chords(CHO, B(CH2)) + chords([["Gmaj7"], ["A"], ["D"], ["D"]], B(OUT))
    cho = set(range(CH1, BRK)) | set(range(CH2, OUT))
    g16 = lambda bars, p: groove(bars, p, step=.25)
    main = [b for b in range(2, BARS - 1) if b not in (CH1 - 1, BRK, BRK + 1, CH2 - 1)]
    ev = merge(g16([b for b in main if b % 2 == 0], {"k": "9.....7...9.....", "rim": "...7..6.....7...", "h": "5.3.5.3.5.3.5.3."}),
               g16([b for b in main if b % 2], {"k": "9.....7...9...6.", "rim": "...7..6.....7..5", "h": "5.3.5.3.5.3.5..6"}),
               g16([b for b in cho], {"s": "......5.....8...", "tb": "....5.......5..."}), g16(range(0, BARS - 1), {"sh": "5243524352435243"}),
               g16([CH1 - 1, CH2 - 1], {"k": "9.....7.........", "rim": "...7..6..7.7.777", "s": "............5678"}), g16([BRK, BRK + 1], {"k": "9...............", "rim": "...6..6.....6..."}),
               {"c": [(B(b), .55) for b in (CH1, CH2)], "k": [(B(BARS - 1), .9)], "t1": [(B(V1) - .5, .7)], "t2": [(B(V1) - .25, .8)]})
    s.kicks = sorted(x for x, _ in ev["k"])
    s.put("drums", "kit", drums(s, ev, room=.12, rt=.35, squash=.35), -18.5)
    cg = [(B(b) + x, .2, m, v) for b in range(0, BARS - 1) for x, m, v in ((0, 64, .5), (.75, 63, .75), (1.25, 62, .5), (1.5, 63, .7), (2.25, 64, .55), (2.75, 63, .8), (3.25, 62, .5), (3.5, 64, .8), (3.75, 64, .55))]
    s.put("drums", "conga", verb(pan(font(s.notes(cg, "cg"), s.n, 128, 8), .5), .7, .16), -22)
    bo = [(B(b) + x, .2, m, v) for b in range(4, BARS - 1) for x, m, v in ((.5, 60, .6), (1, 61, .5), (2, 60, .55), (2.5, 60, .7), (3, 61, .65))]
    s.put("drums", "bongo", verb(pan(font(s.notes(bo, "bo"), s.n, 128, 8), -.55), .6, .14), -26)

    bs, lg = [], []
    for i, (b, du, r, h, nm) in enumerate(ch):
        r2 = r if r > 29 else r + 12
        if b < B(2):
            continue
        if b >= B(BARS - 1):
            bs += [(b, 2, r2, .9)]
            continue
        nx = ch[i + 1][2] if i + 1 < len(ch) else r
        bs += [(b, .6, r2, .95), (b + 1.5, .4, r2, .8), (b + 2.5, .7, r2 + 7 if r2 < 36 else r2 - 5, .85), (b + 3.5, .4, nx + (12 if nx < 30 else 0), .7)]
        if int(b // 4) in cho:
            lg += [(b + .75, .3, r2 + 12, .7), (b + 1.75, .3, r2 + 12, .8, 3.0), (b + 2.25, .3, r2 + 7, .7), (b + 3.25, .5, r2 + 12, .85, 4.0)]
    s.put("base", "bass", pbass(s, bs, dirt=1.4), -16)
    logd = lambda m, d, v: fm(m, .42, v, 1.0, 1.4, .06, .34, .12, .3)
    lx = s.play([(a, d, m, v) for a, d, m, v, *_ in lg], logd, "log", human=.002)
    s.put("base", "log", sat(lp(lx, 1800), 1.6), -21)

    # 尼龙吉他在低把位绕，马林巴反着节拍答
    gt, mb = [], []
    for b, du, r, h, nm in ch:
        if b >= B(BARS - 1):
            continue
        up = sorted(m + 12 if m < 62 else m for m in h)
        for x, j, v in ((0, 0, .7), (.75, 2, .75), (1.5, 1, .6), (2, 3, .8), (2.75, 2, .7), (3.5, 1, .6)):
            gt.append((b + x, .6, up[j % len(up)], v))
        for x, j, v in ((.5, 3, .6), (1.25, 2, .7), (1.75, 3, .6), (3, 2, .7), (3.25, 1, .55)):
            mb.append((b + x, .3, up[j % len(up)] + 12, v))
    s.put("base", "nylon", verb(pan(peak(hp(font(s.notes(gt, "gt"), s.n, 0, 24), 150), 3000, .8, 2), -.45), 1.0, .16), -20)
    s.put("base", "marimba", verb(pingpong(pan(font(s.notes([x for x in mb if x[0] >= B(2)], "mb"), s.n, 0, 12), .5), s.t(.75), .25, .14), 1.1, .16), -23.5)
    st2 = strum(bars_of(ch, cho), "..x.D.x...U.x.D.", .55, step=.25, strings=(2, 5), gap=.006)
    s.put("base", "chop", verb(pan(amp(di(s, [(a, min(d, .2), *r) for a, d, *r in st2], "ch", .8), "clean", -1), .7), .7, .12), -26)
    ep = [(b, du * .97, m, .5) for b, du, _, h, _ in ch for m in h[-3:]]
    s.put("base", "rhodes", verb(font(s.notes(ep, "ep"), s.n, 0, 4), 1.6, .24), -24.5)
    sg = [(b, du * .98, m + 12, .5) for b, du, _, h, _ in ch if int(b // 4) in cho for m in h[-2:]]
    s.put("base", "strings", verb(hp(font(s.notes(sg, "sg"), s.n, 0, 48), 300), 2.2, .3), -27)
    hook = L([(0, .25, 3, 0), (.5, .25, 5, 0), (1, .5, 6, 0), (1.75, .25, 2, 1), (2.25, .75, 1, 1), (4, .25, 3, 0), (4.5, .25, 5, 0), (5, .5, 6, 0), (5.75, .25, 1, 1), (6.25, .75, 6, 0)], 0, vel=.7)
    seqk = [(a + B(k), d, m + 12, v) for k in (0, 2, BRK, BRK + 2) for a, d, m, v in hook]

    q = L(VQ, B(V1), vel=.72) + L(CQ, B(CH1), vel=.82) + L(CQ, B(CH2), vel=.86) + L([(0, .5, 3, 1), (.75, .5, 2, 1), (1.5, 1.5, 1, 1), (8, 3, 6, 0)], B(OUT), vel=.6)
    m = L(VM, B(V1), vel=.74) + L(CM, B(CH1), vel=.82) + L(CM, B(CH2), vel=.86) + L([(4, .5, 2, 1), (4.75, .5, 1, 1), (5.5, 1.5, 5, 0), (12, 2.5, 1, 1)], B(OUT), vel=.6)
    qq = q + seqk
    qx = norm_(font(s.notes(qq, "q", leg=1.0), s.n, 0, 27, vib=(5.3, 9, .3))) + .5 * norm_(font(s.notes(qq, "q2"), s.n, 0, 24)) + .3 * norm_(font(s.notes([(a, .3, mm + 12, v) for a, d, mm, v in qq], "q3"), s.n, 0, 12))
    s.put("qing", "q", verb(pingpong(pan(comp(peak(hp(qx, 170), 2600, .8, 2.5), -20, 3, .005, .1), -.14), s.t(.75), .32, .18), 1.2, .16), -16.2)
    N = s.notes(m, "m", late=.01)
    v = norm_(st(sing(N, s.n, ("a", "o"), seed=9)))
    s.put("mei", "m", verb(pingpong(pan(comp(peak(hp(v, 210), 3000, .8, 2), -20, 3, .006, .1), .12), s.t(.75), .32, .2), 1.5, .2), -16.2)
    hm = under(CQ + CM, B(CH1)) + under(CQ + CM, B(CH2))
    hv = norm_(vox_line(s.notes(hm, "h", late=.014), ["a", "o"], s.n, .05, (5.3, 14, .3), .1, .02, .12, 31, 3, 9))
    s.put("he", "gang", verb(pan(hv, .0), 1.5, .24), -23.5)
    layers.tails(s, ch, q + m, (0, 73), -30, lo=78)
    night(s, ch, -26, rt=2.2)
    s.warm(3.5, -2.5, 1)
    s.arc([(0, -1.5), (V1, -1.8), (CH1, 0), (BRK, -2.5), (CH2, .4), (OUT, -1.5)])
    s.bloom([(CH1, BRK), (CH2, OUT)], 2.5, 1.2, 1.2)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("break", BRK), ("chorus2", CH2), ("outro", OUT)]
