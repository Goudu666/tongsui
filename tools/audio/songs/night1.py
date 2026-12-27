"""night1《台灯底下》：夜里的慢节奏 R&B，76 BPM，26 小节 82 秒。电钢琴软软地按着，鼓像隔着一层被子，钢片琴和一点点人声小声说话。写作业写到十点半，或者加完班还不想睡。"""
from .band import *

from .campus import hush
from .real import suitcase
from .theme import *
from .voice import sing

INTRO, V1, CH1, OUT = 0, 4, 12, 22
BARS = 26
NIGHT = ["teen", "young"]
V = [["Gmaj9"], ["F#m7"], ["Em9"], ["A13sus"]] * 2
C = [["Gmaj9"], ["A"], ["F#m7"], ["Bm9"], ["Em9"], ["A13sus"], ["Dmaj9"], ["Bm9"], ["Em9"], ["A13sus"]]
VQ = [(.5, .5, 3, 0), (1, .5, 5, 0), (1.5, 1.5, 6, 0), (3.5, .5, 5, 0), (4, 2.5, 3, 0), (8.5, .5, 3, 0), (9, .5, 5, 0), (9.5, 1, 2, 1), (10.5, .5, 1, 1), (11, 1, 5, 0), (12, 2.5, 6, 0),
      (24.5, .5, 5, 0), (25, .5, 6, 0), (25.5, 1.5, 2, 1), (27, 1, 7, 0), (28, 3, 6, 0)]
VM = [(6.5, .5, 5, 0), (7, .75, 6, 0), (14.5, .5, 3, 0), (15, .75, 5, 0), (16.5, .5, 3, 0), (17, .5, 5, 0), (17.5, 1.5, 1, 1), (19.5, .5, 7, 0), (20, 2.5, 5, 0)]
CQ = [(0, 1, 3, 1), (1, .5, 2, 1), (1.5, 1.5, 1, 1), (3.5, .5, 1, 1), (4, 2.5, 2, 1), (8, 1, 5, 0), (9, .5, 6, 0), (9.5, 1.5, 7, 0), (11.5, .5, 1, 1), (12, 2.5, 1, 1),
      (24, 1, 2, 1), (25, .5, 1, 1), (25.5, 2, 5, 0)]
CM = [(16, 1, 2, 1), (17, .5, 3, 1), (17.5, 1.5, 1, 1), (19.5, .5, 7, 0), (20, 2.5, 6, 0), (28, 1, 6, 0), (29, .5, 5, 0), (29.5, 2, 2, 1), (32, 1, 1, 1), (33, .5, 6, 0), (33.5, 2, 5, 0), (36, 3, 6, 0)]


def build():
    s = Song(76, BARS, swing=.16, name="night1", human=.01)
    B = lambda b: b * 4
    ch = chords([["Gmaj9"], ["A13sus"]] * 2, 0) + chords(V, B(V1)) + chords(C, B(CH1)) + chords([["Gmaj9"], ["A13sus"], ["Dmaj9"], ["Dmaj9"]], B(OUT))
    g = lambda bars, p: groove(bars, p, step=.25)
    play = [b for b in range(V1, OUT + 1) if b != CH1 - 1]
    ev = merge(g([b for b in play if b % 2 == 0], {"k": "7......4..6.....", "rim": "....6.......6...", "h": "3.2.3.2.3.2.3.2."}), g([b for b in play if b % 2], {"k": "7......4..5...3.", "rim": "....6.......6..3", "h": "3.2.3.2.3.2.3..2"}),
               g([CH1 - 1], {"k": "7...............", "rim": "....5.......4.55"}))
    s.kicks = sorted(x for x, _ in ev["k"])
    s.put("base", "kit", lp(drums(s, ev, room=.2, rt=.6, squash=.25, tune=-2), 5200), -22)
    bs = []
    for b, du, r, h, nm in ch:
        r2 = r if r > 29 else r + 12
        bs += [(b, 3.6, r2, .8)] if b < B(V1) or b >= B(OUT) else [(b, 1.6, r2, .9), (b + 1.75, .6, r2, .6), (b + 2.5, 1.3, r2 + 7 if r2 < 36 else r2 - 5, .75)]
    s.put("base", "bass", pbass(s, bs, dirt=1.1), -17.5)
    ep = [(b + x, d, m, v) for b, du, _, h, _ in ch for x, d, v in (((0, 2.3, .55), (2.5, 1.4, .4)) if B(V1) <= b < B(OUT) else ((0, 3.8, .5),)) for m in h]
    s.put("base", "rhodes", verb(suitcase(s, ep), 1.8, .22), -18.5)
    gt = picking(bars_of(ch, set(range(CH1, OUT))), "b..2.1.3..2.1...", .5, .25, 2.2)
    s.put("base", "gtr", verb(pan(amp(di(s, gt, "gt", .5), "clean", -3), .5), 2.0, .3), -26)
    pad = [(b, du * .99, m, .5) for b, du, _, h, _ in ch for m in h[-3:]]
    s.put("base", "strings", verb(lp(hp(font(s.notes(pad, "st"), s.n, 0, 48), 220), 3500), 3, .45), -30)
    q = L([(1, .5, 3, 0), (1.5, .5, 5, 0), (2, 2.5, 6, 0), (9, .5, 3, 0), (9.5, .5, 5, 0), (10, 2.5, 2, 1)], 0, vel=.5) + L(VQ, B(V1), vel=.6) + L(CQ, B(CH1), vel=.7) + L([(1, .5, 3, 0), (1.5, .5, 5, 0), (2, 2, 6, 0), (8, 5, 3, 1)], B(OUT), vel=.5)
    m = L(VM, B(V1), vel=.6) + L(CM, B(CH1), vel=.72) + L([(4, .5, 5, 0), (4.5, .5, 6, 0), (5, 2, 2, 1)], B(OUT), vel=.5)
    N = s.notes(q, "q", leg=1.1)
    qx = norm_(font(N, s.n, 8, 0)) + .45 * norm_(font([(a, d, mm + 12, v) for a, d, mm, v in N], s.n, 0, 8))
    s.put("qing", "q", verb(pingpong(pan(comp(hp(qx, 160), -20, 2.5, .01, .12), -.14), s.t(.75), .3, .2), 2.2, .28), -17.5)
    v = norm_(st(sing(s.notes(m, "m", late=.012), s.n, ("u", "o"), seed=21))) + .35 * norm_(st(font(s.notes(m, "ml"), s.n, 0, 73)))
    s.put("mei", "m", verb(pan(comp(peak(hp(v, 200), 2800, .8, 1.5), -20, 2.5, .01, .12), .12), 2.4, .3), -18)
    hm = under(CQ, B(CH1)) + under(CM, B(CH1))
    s.put("he", "v", verb(pan(hush(s, hm, "h", 83, ("u", "u", "o")), .3), 2.4, .34), -28)
    s.warm(3, -2.5, 1)
    s.arc([(0, -2), (V1, -1.5), (CH1, 0), (OUT, -1.5)])
    s.bloom([(CH1, OUT)], 1.5, 1, 1)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("outro", OUT)]
