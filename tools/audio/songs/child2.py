"""child2《跳房子》：儿童斯卡，144 BPM，44 小节。反拍的尤克里里和小吉他、走着的低音、长号小号、木琴、口风琴，一蹦一蹦的。"""
from . import layers
from .band import *
from .palette import night
from .theme import *

INTRO, V1, CH1, BRK, CH2, OUT = 0, 4, 12, 20, 24, 40
BARS = 44
VER = [["D"], ["D"], ["G"], ["A"], ["D"], ["Bm7"], ["G"], ["A"]]
CHO = [["D"], ["Bm7"], ["Gmaj7"], ["A"], ["D"], ["Bm7"], ["G", "A"], ["D"]]
CHO2 = [["G"], ["D/F#"], ["Em7"], ["A"], ["G"], ["F#7"], ["Bm7", "A"], ["D"]]
VQ = [(0, .5, 3, 0), (.5, .5, 5, 0), (1, 1, 6, 0), (2, .5, 5, 0), (2.5, 1, 3, 0), (4, .5, 5, 0), (4.5, .5, 3, 0), (5, 2, 2, 0),
      (16, .5, 3, 0), (16.5, .5, 5, 0), (17, 1, 6, 0), (18, .5, 1, 1), (18.5, 1, 6, 0), (20, .5, 5, 0), (20.5, .5, 6, 0), (21, 2, 5, 0)]
VM = [(8, .5, 3, 0), (8.5, .5, 5, 0), (9, .5, 6, 0), (9.5, .5, 5, 0), (10, .5, 6, 0), (10.5, 1, 1, 1), (12, .5, 2, 1), (12.5, .5, 1, 1), (13, .5, 6, 0), (13.5, 1.5, 5, 0),
      (24, .5, 6, 0), (24.5, .5, 6, 0), (25, .5, 5, 0), (25.5, .5, 6, 0), (26, .5, 1, 1), (26.5, 1, 6, 0), (28, .5, 5, 0), (28.5, .5, 5, 0), (29, .5, 6, 0), (29.5, 1.5, 5, 0)]
CQ = [(0, .5, 1, 1), (.5, .5, 1, 1), (1, .5, 2, 1), (1.5, 1, 3, 1), (3, .5, 2, 1), (3.5, 1.5, 1, 1), (5.5, .5, 6, 0), (6, .5, 1, 1), (6.5, 1, 6, 0),
      (8, .5, 1, 1), (8.5, .5, 1, 1), (9, .5, 2, 1), (9.5, 1, 3, 1), (11, .5, 2, 1), (11.5, 2.5, 2, 1)]
CM = [(16, .5, 3, 1), (16.5, .5, 3, 1), (17, .5, 2, 1), (17.5, 1, 1, 1), (19, .5, 6, 0), (19.5, 1.5, 1, 1), (21.5, .5, 6, 0), (22, .5, 1, 1), (22.5, 1, 2, 1),
      (24, .5, 6, 0), (24.5, .5, 1, 1), (25, .5, 2, 1), (25.5, .5, 1, 1), (26, 1, 7, 0), (27, 1, 2, 1), (28, 2.5, 1, 1)]
DQ = [(0, 1, 2, 1), (1, .5, 1, 1), (1.5, 1, 2, 1), (3, .5, 1, 1), (3.5, 2.5, 6, 0), (8, 1, 1, 1), (9, .5, 7, 0), (9.5, 1, 1, 1), (11, .5, 7, 0), (11.5, 2.5, 5, 0)]
DM = [(16, 1, 2, 1), (17, .5, 3, 1), (17.5, 1, 2, 1), (19, .5, 1, 1), (19.5, 2.5, 3, 1), (24, 1, 2, 1), (25, .5, 1, 1), (25.5, .5, 6, 0), (26, 1, 7, 0), (27, 1, 2, 1), (28, 3, 1, 1)]


def build():
    s = Song(144, BARS, swing=0, name="child2", human=.005)
    B = lambda b: b * 4
    ch = chords([["D"], ["G"], ["D"], ["A"]], 0) + chords(VER, B(V1)) + chords(CHO, B(CH1)) + chords([["Bm7"], ["G"], ["Em7"], ["A"]], B(BRK)) + chords(CHO, B(CH2)) + chords(CHO2, B(CH2 + 8)) + chords([["D"], ["Bm7"], ["G", "A"], ["D"]], B(OUT))
    cho = set(range(CH1, BRK)) | set(range(CH2, OUT))
    last = [CH1 - 1, BRK - 1, CH2 - 1, CH2 + 7, OUT - 1]
    ev = merge(groove([b for b in range(1, BARS - 1) if b not in last and b not in range(BRK, CH2)], {"k": "..8...8.", "rim": "..8...8.", "h": "64746474"}),
               groove([b for b in cho if b not in last], {"s": "..7...8.", "tb": ".6.6.6.6"}), groove(range(BRK, CH2 - 1), {"k": "8.......", "tb": "..6...6.", "h": "5.6.5.6."}),
               *[fill(b, i % 2) for i, b in enumerate(last)], {"c": [(B(b), .75) for b in (V1, CH1, CH2, CH2 + 8, OUT)], "k": [(B(BARS - 1), .9), (B(BARS - 1) + 1.5, .9)], "s": [(B(BARS - 1), .8), (B(BARS - 1) + 1.5, .9)]})
    s.kicks = sorted(x for x, _ in ev["k"])
    s.put("drums", "kit", drums(s, ev, tune=1.5, room=.25, squash=.25), -19)
    wb = [(B(b) + x, .2, m, v) for b in range(V1, OUT) for x, m, v in ((0, 76, .5), (1.5, 77, .5), (2.5, 77, .4), (3, 76, .5))]
    s.put("drums", "block", verb(pan(font(s.notes(wb, "wb"), s.n, 128, 0), .5), .6, .15), -32)
    bs = []
    for i, (b, du, r, h, nm) in enumerate(ch):
        nx = ch[i + 1][2] if i + 1 < len(ch) else r
        r2 = r if r > 30 else r + 12
        if b >= B(BARS - 1):
            bs += [(b, .4, r2, 1), (b + 1.5, .4, r2, 1)]
            continue
        third = 3 if nm in ("Bm7", "Em7", "F#m7") else 4
        walk = [0, third, 7, 9 if third == 4 else 10] if du == 4 else [0, third]
        bs += [(b + j, .8, r2 + x - (12 if r2 + x > 47 else 0), .95 if j == 0 else .8) for j, x in enumerate(walk)]
    s.put("base", "bass", pbass(s, bs, prog=32, dirt=1.3, pick=.3), -18)
    off = lambda bars: [(b + k + .5 + j * .006, .17, m + 12, .8 if k % 2 else .68, 0, False) for b, du, _, h, _ in ch if int(b // 4) in bars for k in range(int(du)) for j, m in enumerate(sorted(h)[-3:][::-1])]
    uk = off(range(0, BARS - 1)) + [(B(BARS - 1) + x + j * .008, .3, m + 12, .9, 0, False) for x in (0, 1.5) for j, m in enumerate((57, 62, 66, 69))]
    s.put("base", "uke", verb(pan(font(s.notes([u[:4] for u in sorted(uk)], "uk"), s.n, 8, 24), -.5), .7, .14), -21.5)
    s.put("base", "skank", verb(pan(amp(di(s, off(cho), "sk", .8), "clean"), .5), .7, .14), -24)
    org_ = [(b + k + x, .22, m, .6) for b, du, _, h, _ in ch if int(b // 4) in cho for k in range(int(du)) for x in (.5, .75) for m in h[1:]]
    s.put("base", "bubble", lp(organ(s, org_, "bub", 17), 4500), -28)
    # 铜管：一问一答地插嘴
    hn = []
    for b, du, r, h, nm in ch:
        bar = int(b // 4)
        if bar in cho and bar % 4 == 3 or bar in (3, OUT + 2):
            hn += [(b + x, d, m, v) for x, d, v in ((0, .3, .9), (.5, .3, .8), (1.5, .3, .9), (2, .9, 1)) if x < du for m in h[-3:]]
        elif bar in cho and bar % 2 == 1:
            hn += [(b + x, .25, m, .75) for x in (2.5, 3) if x < du for m in h[-3:]]
    hn += [(B(BARS - 1) + x, .3, m, 1) for x in (0, 1.5) for m in (62, 66, 69)]
    s.put("base", "horns", verb(width(mix_((font(s.notes(hn, "hn"), s.n, 0, 61), 1), (font(s.notes([(a, d, m - 12, v) for a, d, m, v in hn], "tb"), s.n, 0, 57), .5)), 1.2), 1.0, .18), -23)

    q = L([(0, .5, 3, 0), (.5, .5, 5, 0), (1, 1, 6, 0), (4, .5, 2, 1), (4.5, .5, 1, 1), (5, 1.5, 6, 0)], 0, vel=.75) + L(VQ, B(V1), vel=.75) + L(CQ, B(CH1)) + L([(0, 1, 3, 0), (1, 1, 5, 0), (2, 1.5, 6, 0), (8, 1, 2, 1), (9, 1, 1, 1), (10, 1.5, 6, 0)], B(BRK), vel=.65) + L(CQ, B(CH2)) + L(DQ, B(CH2 + 8)) + L(CQ[:9], B(OUT), vel=.75)
    m = L([(8, .5, 3, 0), (8.5, .5, 5, 0), (9, 1, 6, 0), (12, .5, 2, 1), (12.5, .5, 1, 1), (13, 2, 2, 1)], 0, vel=.75) + L(VM, B(V1), vel=.75) + L(CM, B(CH1)) + L([(4, 1, 2, 1), (5, 1, 1, 1), (6, 1.5, 6, 0), (12, .5, 5, 0), (12.5, .5, 6, 0), (13, .5, 7, 0), (13.5, 1.5, 2, 1)], B(BRK), vel=.65) + L(CM, B(CH2)) + L(DM, B(CH2 + 8)) + L([(8, .5, 6, 0), (8.5, .5, 1, 1), (9, .5, 2, 1), (9.5, .5, 1, 1), (10, 1, 7, 0), (11, .5, 2, 1), (12, .4, 1, 1), (13.5, .4, 1, 1)], B(OUT), vel=.8)
    N = s.notes(q, "q")
    x = norm_(font([(a, max(d, .3), mm + 12, v) for a, d, mm, v in N], s.n, 0, 13)) + .8 * norm_(font([(a, max(d, .4), mm + 12, v) for a, d, mm, v in N], s.n, 0, 9)) * .4 + .7 * norm_(font(N, s.n, 8, 24))
    s.put("qing", "lead_q", verb(pan(x, -.14), 1.0, .16), -18)
    N = s.notes(m, "m", leg=.96)
    y = norm_(font(N, s.n, 0, 20, vib=(5.5, 8, .25))) + .6 * norm_(font(N, s.n, 0, 78, vib=(5.8, 16, .2)))                # 口风琴和口哨
    s.put("mei", "lead_m", verb(pan(peak(hp(y, 280), 2500, .8, 2), .14), 1.1, .18), -18)
    kids = under(CQ + CM, B(CH1)) + under(CQ + CM, B(CH2)) + under(DQ + DM, B(CH2 + 8))
    s.put("he", "kids", verb(width(hp(font(s.notes([(a, d, mm + 12, v) for a, d, mm, v in kids], "kd"), s.n, 0, 74), 300), 1.3), 1.4, .25), -26)
    # 十二轮加的三层：拨弦、竖琴、单簧管，都听得见，抽掉就觉得空
    layers.plucks(s, ch, -21.8)
    layers.arp(s, ch, (0, 46), -21.8, lo=62, p=-.45, name="harp", shape=(0, 1, 2, 3, 4, 5, 4, 2))
    layers.counterline(s, ch, [x[:4] for x in q + m], (0, 71), -21.8, lo=58, hi=72, p=.3, name="clar")
    night(s, ch, -26, rt=2.2)
    s.warm(2, -2, 1.5)
    s.arc([(0, -1), (V1, -2.2), (CH1, 0), (BRK, -3), (CH2, .2), (CH2 + 8, .5), (OUT, 0)])
    s.bloom([(CH1, BRK), (CH2, OUT)], 2.5, 1, 1)
    return s


def mix_(*xs):
    return sum(norm_(x) * g for x, g in xs)


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("break", BRK), ("chorus2", CH2), ("outro", OUT)]
