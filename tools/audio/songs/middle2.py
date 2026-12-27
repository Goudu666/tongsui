"""middle2《周末买菜》：民谣，96 BPM，34 小节。两把木吉他，一把指弹一把扫，箱鼓、低音提琴、口琴、小提琴。没有一样插电的。"""
from . import layers
from .band import *
from .palette import night
from .theme import *

INTRO, V1, CH1, BRK, CH2, OUT = 0, 4, 12, 20, 22, 30
BARS = 34
VER = [["Dsus2"], ["Gmaj7"], ["D"], ["A7sus4"], ["Bm7"], ["Gmaj7"], ["Em7"], ["Asus4"]]
CHO = [["Gmaj7"], ["D/F#"], ["Em7"], ["D"], ["Gmaj7"], ["A"], ["Bm7", "A/C#"], ["D"]]
CHO2 = [["Gmaj7"], ["D/F#"], ["Em7"], ["Bm7"], ["Gmaj7"], ["A"], ["D"], ["D"]]
VQ = [(0, .5, 3, 0), (.5, .5, 3, 0), (1, .5, 2, 0), (1.5, 1, 3, 0), (2.5, .5, 5, 0), (3, 2, 6, 0), (5.5, .5, 5, 0), (6, .5, 5, 0), (6.5, 1.5, 3, 0),
      (16, .5, 1, 1), (16.5, .5, 1, 1), (17, .5, 7, 0), (17.5, 1, 6, 0), (18.5, .5, 5, 0), (19, 2, 6, 0), (21.5, .5, 5, 0), (22, .5, 3, 0), (22.5, 1.5, 2, 0)]
VM = [(8, .5, 3, 0), (8.5, .5, 3, 0), (9, .5, 2, 0), (9.5, 1, 1, 0), (10.5, .5, 2, 0), (11, .5, 3, 0), (11.5, 2.5, 2, 0),
      (24, .5, 3, 0), (24.5, .5, 5, 0), (25, .5, 6, 0), (25.5, 1, 5, 0), (26.5, .5, 3, 0), (27, 1, 2, 0), (28, 2, 5, 0), (30.5, .5, 5, 0), (31, .5, 6, 0), (31.5, .5, 7, 0)]
CQ = [(0, 1.5, 1, 1), (1.5, .5, 2, 1), (2, 1, 3, 1), (3, .5, 2, 1), (3.5, 2, 1, 1), (6, .5, 6, 0), (6.5, .5, 5, 0), (7, .5, 6, 0), (7.5, 2, 1, 1), (10, .5, 7, 0), (10.5, .5, 1, 1), (11, .5, 7, 0), (11.5, 3, 6, 0)]
CM = [(16, 1.5, 1, 1), (17.5, .5, 2, 1), (18, 1, 3, 1), (19, .5, 5, 1), (19.5, 2, 3, 1), (22, .5, 2, 1), (22.5, .5, 1, 1), (23, .5, 2, 1), (23.5, 1.5, 3, 1), (25, .5, 2, 1), (25.5, 1, 1, 1), (26.5, 1, 7, 0), (27.5, 3.5, 1, 1)]
CM2 = CM[:9] + [(25, .5, 2, 1), (25.5, .5, 1, 1), (26, 5, 1, 1)]


def build():
    s = Song(96, BARS, swing=.12, name="middle2", human=.007)
    B = lambda b: b * 4
    ch = (chords([["Dsus2"], ["Gmaj7"], ["Dsus2"], ["A7sus4"]], 0) + chords(VER, B(V1)) + chords(CHO, B(CH1)) + chords([["Dsus2"], ["Gmaj7"]], B(BRK)) +
          chords(CHO2, B(CH2)) + chords([["Gmaj7"], ["D/F#"], ["Dsus2"], ["D"]], B(OUT)))
    cho = set(range(CH1, BRK)) | set(range(CH2, OUT))
    ev = merge(groove(range(V1 + 2, CH1 - 1), {"k": "7..56...", "rim": "..5...6.", "sh": "64646464"}), {"k": [(B(CH1 - 1), .7)], "rim": [(B(CH1 - 1) + x, .6) for x in (1, 2.5, 3, 3.5)]},
               groove(cho, {"k": "8..58..4", "s": "..4...5.", "rim": "..6...7.", "sh": "75757575", "tb": "..6...6."}), groove([OUT, OUT + 1], {"k": "7...6...", "rim": "..5...5.", "sh": "64646464"}))
    s.kicks = sorted(x for x, _ in ev["k"])
    s.put("drums", "kit", lp(drums(s, ev, room=.45, rt=.45, squash=.15), 11000), -22)
    cajon = [(b, .3, 41 if k == "k" else 64, v * .8) for k in ("k", "rim") for b, v in ev[k]]
    s.put("drums", "conga", verb(font(s.notes(cajon, "cj"), s.n, 128, 8), .5, .2), -27)
    bs = []
    for i, (b, du, r, h, nm) in enumerate(ch):
        nx = ch[i + 1][2] if i + 1 < len(ch) else r
        r2 = r if r > 29 else r + 12
        if int(b // 4) < 2 or b >= B(OUT + 3):
            continue
        bs += [(b, 1.4 if du > 2 else .95, r2, .9)] + ([(b + 1.5, .4, r2, .5), (b + 2, 1.3, r2 + 7 if r2 < 35 else r2 - 5, .8), (b + 3.5, .4, nx + (12 if nx < 30 else 0) + (2 if nx < r2 else -2), .5)] if du > 2 and b < B(OUT + 2) else [])
    from .real import fingers
    s.put("base", "bass", fingers(s, bs, prog=32, soft=.7), -16.5)
    pk = picking(bars_of(ch, set(range(0, OUT + 2))), "p.3b2.1b", .68, .5, 2.2) + picking(bars_of(ch, set(range(0, OUT + 2))), "..2...3.", .4, .5, 1.5)
    pk += strum([(B(OUT + 2), 8, "Dsus2")], "d...............", .5, gap=.05)
    s.put("base", "finger", verb(pan(steel(s, sorted(pk), "pk"), -.4), 1.1, .16), -19)
    st2 = strum(bars_of(ch, cho), "D.dU.UdU", .62, gap=.013)
    s.put("base", "strum", verb(pan(steel(s, st2, "st", 1, True), .55), .9, .13), -21.5)
    pn = [(b + k, 1.1, m + (12 if j == 2 else 0), .5) for b, du, _, h, _ in ch if int(b // 4) in cho for k in range(0, int(du), 2) for j, m in enumerate(h[-3:])]
    s.put("base", "piano", verb(font(s.notes(pn, "pn"), s.n, 8, 0), 1.8, .28), -26)
    vc = [(b, du, h[0] if h[0] > 48 else h[0] + 12, .6) for b, du, _, h, _ in ch if int(b // 4) in cho]
    s.put("base", "cello", verb(pan(font(s.notes(vc, "vc", human=0), s.n, 0, 42, vib=(5, 9, .3)), .15), 2.0, .3), -26)

    q = L([(2, .5, 3, 0), (2.5, .5, 5, 0), (3, 2, 6, 0), (6, .5, 2, 1), (6.5, 1.5, 1, 1)], 0, vel=.6) + L(VQ, B(V1), vel=.7) + L(CQ, B(CH1)) + L(HOOK_Q[:5], B(BRK), vel=.6) + L(CQ, B(CH2)) + L([(0, 1, 3, 1), (1, 1, 2, 1), (2, 2, 1, 1), (8, .5, 3, 0), (8.5, .5, 5, 0), (9, 4, 6, 0)], B(OUT), vel=.55)
    m = L([(10, .5, 2, 1), (10.5, .5, 1, 1), (11, 2, 6, 0), (14, .5, 3, 0), (14.5, 1.3, 5, 0)], 0, vel=.6) + L(VM, B(V1), vel=.7) + L(CM, B(CH1)) + L(CM2, B(CH2)) + L([(4, 1, 6, 0), (5, 1, 5, 0), (6, 2, 3, 0), (10, .5, 2, 1), (10.5, .5, 1, 1), (11, 3, 1, 1)], B(OUT), vel=.55)
    qd = [(a, d * 1.3, mm, v, 0, False) for a, d, mm, v in q]
    qo = [(a + .01, d, mm - 12, v * .5, 0, False) for a, d, mm, v in q if d >= 1]
    mand = font(s.notes(q, "mn", leg=1.2), s.n, 16, 25)
    s.put("qing", "lead_q", verb(pan(comp(peak(norm_(steel(s, sorted(qd + qo), "lead", 2)) + .45 * norm_(mand), 2500, .8, 2), -20, 3, .006, .1), -.15), 1.4, .2), -16.6)
    har = bow(s, m, "har", 22, 0, 1, .01)
    fid = bow(s, [x for x in m if x[0] >= B(CH1)], "fid", 40, 0, 1, .015)
    s.put("mei", "lead_m", verb(pan(comp(norm_(lp(har, 6500)) + .55 * norm_(fid), -20, 2.5, .01, .12), .15), 1.8, .24), -16.6)
    hm = under(CQ + CM, B(CH1))
    s.put("he", "viola", verb(pan(bow(s, hm + [(a + B(CH2 - CH1), d, mm, v) for a, d, mm, v in hm if a < B(CH1) + 26], "va", 41), .3), 2, .3), -25)
    layers.arp(s, ch, (0, 46), -29.5, .25)
    night(s, ch, -26, rt=2.4)
    s.warm(4, -2, 1)
    s.arc([(0, -2), (V1, -2.4), (CH1, 0), (BRK, -3), (CH2, .4), (OUT, -2)])
    s.bloom([(CH1, BRK), (CH2, OUT)], 2.5, 1.5, 1.5)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("break", BRK), ("chorus2", CH2), ("outro", OUT)]
