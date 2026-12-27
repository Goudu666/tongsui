"""village《二八大杠》：蓝草，116 BPM，32 小节 66 秒。班卓琴滚着弹、曼陀林切反拍、小提琴、低音提琴一跳一跳，骑着大车子去赶集。"""
from . import layers
from .band import *
from .theme import *

INTRO, V1, CH1, BRK, CH2, OUT = 0, 2, 10, 18, 22, 30
BARS = 32
PLACE = {"scenes": ["village", "zoo", "steppe"]}
VER = [["D"], ["D"], ["G"], ["D"], ["D"], ["Bm7"], ["G", "A"], ["D"]]
CHO = [["G"], ["D"], ["A"], ["Bm7"], ["G"], ["D/F#"], ["Em7", "A"], ["D"]]
VQ = [(0, .5, 3, 0), (.5, .5, 5, 0), (1, .5, 6, 0), (1.5, 1, 5, 0), (2.5, .5, 3, 0), (3, 1, 5, 0), (4, .5, 6, 0), (4.5, .5, 5, 0), (5, .5, 3, 0), (5.5, 1.5, 2, 0),
      (16, .5, 3, 0), (16.5, .5, 5, 0), (17, .5, 6, 0), (17.5, 1, 1, 1), (18.5, .5, 6, 0), (19, 1, 5, 0), (20, .5, 6, 0), (20.5, .5, 1, 1), (21, .5, 2, 1), (21.5, 1.5, 6, 0)]
VM = [(8, .5, 6, 0), (8.5, .5, 1, 1), (9, .5, 2, 1), (9.5, 1, 1, 1), (10.5, .5, 6, 0), (11, 1, 1, 1), (12, .5, 6, 0), (12.5, .5, 5, 0), (13, .5, 3, 0), (13.5, 2, 5, 0),
      (24, .5, 1, 1), (24.5, .5, 1, 1), (25, .5, 6, 0), (25.5, .5, 5, 0), (26, .5, 2, 1), (26.5, .5, 1, 1), (27, 1, 7, 0), (28, 2.5, 1, 1)]
CQ = [(0, 1, 2, 1), (1, .5, 1, 1), (1.5, .5, 6, 0), (2, 1.5, 1, 1), (4, 1, 3, 1), (5, .5, 2, 1), (5.5, 1.5, 1, 1), (8, 1, 2, 1), (9, .5, 3, 1), (9.5, .5, 2, 1), (10, .5, 7, 0), (10.5, 1, 5, 0), (12, .5, 6, 0), (12.5, .5, 1, 1), (13, 2, 2, 1)]
CM = [(16, 1, 2, 1), (17, .5, 1, 1), (17.5, .5, 2, 1), (18, 1.5, 5, 1), (20, 1, 3, 1), (21, .5, 2, 1), (21.5, 1.5, 1, 1), (24, .5, 2, 1), (24.5, .5, 3, 1), (25, .5, 2, 1), (25.5, .5, 1, 1), (26, 1, 7, 0), (27, 1, 6, 0), (28, 3, 1, 1)]


def build():
    s = Song(116, BARS, swing=.0, name="village", human=.006)
    B = lambda b: b * 4
    ch = chords([["D"], ["A"]], 0) + chords(VER, B(V1)) + chords(CHO, B(CH1)) + chords([["Bm7"], ["G"], ["D"], ["A"]], B(BRK)) + chords(CHO, B(CH2)) + chords([["G", "A"], ["D"]], B(OUT))
    cho = set(range(CH1, BRK)) | set(range(CH2, OUT))
    # 刷子打的火车拍：咔哒咔哒，重在后半拍
    tr = [(B(b) + i * .25, .1, 38, (.62 if i % 4 == 2 else .3 if i % 2 == 0 else .2) * (1 if b in cho else .8)) for b in range(1, OUT + 1) for i in range(16)]
    kk = [(B(b) + x, .3, 36, .6) for b in range(1, OUT + 1) for x in (0, 2)]
    s.kicks = sorted(x[0] for x in kk)
    s.put("drums", "train", verb(font(s.notes(tr + kk, "tr"), s.n, 128, 40), .5, .18), -22.5)
    ev = {"tb": [(B(b) + x, .6) for b in cho for x in (1, 3)], "c": [(B(CH1), .35), (B(CH2), .4)]}
    s.put("drums", "tamb", drums(s, ev, squash=0), -32)
    bs = []
    for b, du, r, h, nm in ch:
        r2 = r if r > 30 else r + 12
        bs += [(b, .8, r2, .95)] + ([(b + 2, .8, r2 + 7 if r2 < 35 else r2 - 5, .85)] if du > 2 else [])
        if du > 2 and int(b // 4) % 4 == 3:
            bs += [(b + 3, .8, r2 + (4 if nm != "Bm7" else 3), .8)]
    s.put("base", "bass", pbass(s, bs, prog=32, dirt=1.2, pick=.35), -17)
    # 班卓：三个指头滚，重音三个三个地错开
    roll = [(b + i * .25, .5, f, .78 if i % 3 == 0 else .5) for b, du, _, h, _ in ch for i in range(int(du * 4)) for f in ([h[-1] + 12 if h[-1] < 64 else h[-1], h[-2], h[-3]][(i % 8) % 3],) if b < B(BARS - 1)]
    roll += [(B(BARS - 1) + i * .05, 3, m, .6) for i, m in enumerate((62, 66, 69, 74))]
    s.put("base", "banjo", verb(pan(peak(font(s.notes(roll, "bj"), s.n, 0, 105), 1800, .8, 1.5), -.5), .7, .12), -21)
    chop = [(b + k + .5 + j * .005, .1, m + 12, .85) for b, du, _, h, _ in ch if b < B(BARS - 1) for k in np.arange(0, du, 1.0) for j, m in enumerate(h[-3:])]
    s.put("base", "chop", verb(pan(font(s.notes(chop, "mc"), s.n, 16, 25), .55), .6, .12), -24)
    st2 = strum(bars_of(ch, set(range(V1, OUT + 1))), "B.DUB.DU", .62)
    s.put("base", "guitar", verb(pan(wood(s, st2, "gt"), .2), .8, .12), -21.5)
    dro = [(b, du * .98, m, .5) for b, du, _, h, _ in ch if int(b // 4) in cho for m in (h[0] if h[0] > 54 else h[0] + 12, h[1] + 12 if h[1] < 60 else h[1])]
    s.put("base", "fiddles", verb(pan(font(s.notes(dro, "dr"), s.n, 0, 41, vib=(5, 8, .3)), -.2), 1.3, .2), -26.5)

    q = L([(0, .5, 3, 0), (.5, .5, 5, 0), (1, 1, 6, 0), (2.5, .5, 2, 1), (3, 1, 1, 1)], 0, vel=.7) + L(VQ, B(V1), vel=.75) + L(CQ, B(CH1)) + L([(0, .5, 6, 0), (.5, .5, 1, 1), (1, 1, 2, 1), (2, .5, 1, 1), (2.5, 1, 6, 0), (8, .5, 3, 0), (8.5, .5, 5, 0), (9, 1, 6, 0), (10, .5, 5, 0), (10.5, 1, 3, 0)], B(BRK), vel=.75) + L(CQ, B(CH2)) + L([(0, .5, 1, 1), (.5, .5, 1, 1), (1, .5, 6, 0), (1.5, .5, 5, 0)], B(OUT), vel=.75)
    m = L([(4, .5, 2, 1), (4.5, .5, 1, 1), (5, 1, 6, 0), (6.5, .5, 3, 0), (7, 1, 5, 0)], 0, vel=.7) + L(VM, B(V1), vel=.75) + L(CM, B(CH1)) + L([(4, .5, 2, 1), (4.5, .5, 1, 1), (5, 1, 6, 0), (6, .5, 1, 1), (6.5, 1, 2, 1), (12, .5, 5, 0), (12.5, .5, 6, 0), (13, .5, 7, 0), (13.5, 2, 2, 1)], B(BRK), vel=.75) + L(CM, B(CH2)) + L([(2, .5, 2, 1), (2.5, .5, 1, 1), (3, .5, 7, 0), (3.5, .5, 2, 1), (4, 3, 1, 1)], B(OUT), vel=.75)
    # 曼陀林：长音是来回拨出来的
    mn = []
    for a, d, mm, v in q:
        k = max(1, int(round(d / .25))) if d >= 1 else 1
        mn += [(a + i * .25, .25 if k > 1 else d, mm, v * (1 if i == 0 else .6)) for i in range(k)]
    x = norm_(font(s.notes(mn, "mn"), s.n, 16, 25)) + .5 * norm_(wood(s, [(a, d, mm, v, 0, False) for a, d, mm, v in q], "ld", 2))
    s.put("qing", "q", verb(pan(comp(peak(x, 2500, .8, 1.5), -20, 3, .006, .1), -.14), .9, .15), -17.8)
    s.put("mei", "m", verb(pan(bow(s, m, "fd", 110, 0, 1, .006), .14), 1.1, .18), -17.8)
    s.put("he", "fd2", verb(pan(bow(s, under(CQ + CM, B(CH2)), "fd2", 40, 0, 0), .4), 1.2, .2), -24)
    layers.counterline(s, ch, q + m, (0, 48), -26, 50, 67)     # 大提琴、中提琴走副旋律
    s.warm(2.5, -1.5, 3)
    s.arc([(0, -1), (V1, -2), (CH1, 0), (BRK, -2), (CH2, .4), (OUT, 0)])
    s.bloom([(CH1, BRK), (CH2, OUT)], 2.5, 1, 1)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("break", BRK), ("chorus2", CH2), ("outro", OUT)]
