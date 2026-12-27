"""night3《十一点半》：夜深了的爵士慢歌，66 BPM，23 小节 84 秒。鼓刷在鼓面上画圈，低音提琴走得很慢，钢琴说一句，萨克斯隔着烟回一句。厨房还亮着一盏灯。"""
from .band import *
from .real import fingers
from .theme import *

INTRO, V1, CH1, OUT = 0, 3, 11, 19
BARS = 23
NIGHT = ["young", "middle", "old"]
V = [["Dmaj9"], ["Bm9"], ["Em9"], ["A13"], ["F#m7"], ["B7"], ["Em9"], ["A13sus"]]
C = [["Gmaj9"], ["Gm6"], ["F#m7"], ["B7"], ["Em9"], ["A13"], ["D6/9"], ["D6/9"]]
VQ = [(.5, .5, 3, 0), (1, .5, 5, 0), (1.5, 1.25, 6, 0), (3, .5, 5, 0), (3.5, 2, 3, 0), (8, .5, 6, 0), (8.5, .5, 1, 1), (9, 1.5, 2, 1), (10.5, .5, 7, 0), (11, .5, 1, 1), (11.5, 2.5, 6, 0),
      (24.5, .5, 5, 0), (25, .5, 6, 0), (25.5, 1.25, 2, 1), (27, .5, 7, 0), (27.5, 2.5, 6, 0)]
VM = [(6.5, .5, 3, 0), (7, .75, 5, 0), (14, .5, 2, 0), (14.5, .5, 3, 0), (15, .75, 6, 0), (16, 1.5, 7, 0), (17.5, .5, 6, 0), (18, 1.5, 5, 0), (20, 1.5, 6, 0), (21.5, .5, 5, 0), (22, 1.5, 6, 0), (30, .5, 6, 0), (30.5, 1.25, 2, 1)]
CQ = [(0, 1.5, 2, 1), (1.5, .5, 1, 1), (2, 1.75, 6, 0), (4, 1.5, 2, 1), (5.5, .5, 1, 1), (6, 1.75, 4, 1), (16, 1.5, 1, 1), (17.5, .5, 7, 0), (18, 1.75, 5, 0), (20, 1.5, 6, 0), (21.5, .5, 7, 0), (22, 1.75, 2, 1)]
CM = [(8, 1.5, 3, 1), (9.5, .5, 2, 1), (10, 1.75, 7, 0), (12, 1.5, 6, 0), (13.5, .5, 5, 0), (14, 1.75, 6, 0), (24, 1.5, 1, 1), (25.5, .5, 6, 0), (26, 3, 5, 0), (30, .5, 3, 0), (30.5, 1.25, 5, 0)]


def build():
    s = Song(66, BARS, swing=.3, name="night3", human=.014)
    B = lambda b: b * 4
    ch = chords([["Em9"], ["A13sus"], ["Dmaj9"]], 0) + chords(V, B(V1)) + chords(C, B(CH1)) + chords([["Em9"], ["A13sus"], ["D6/9"], ["D6/9"]], B(OUT))
    cho = set(range(CH1, OUT))
    ev = merge(groove(range(1, BARS - 1), {"r": "5..43..4", "rim": "......3."}), groove(range(V1, BARS - 1), {"k": "4...3..."}), groove([b for b in cho], {"s": "..3...3."}), {"c": [(B(CH1), .25)], "r": [(B(BARS - 1), .5)]})
    ev["rim"] = [(a, v) for a, v in ev["rim"] if int(a // 4) % 2]
    ev = {"k": ev["k"], "s": ev["s"], "r": ev["r"], "h": [(x, .3) for x, _ in groove(range(V1, BARS - 1), {"h": "..4...4."})["h"]], "stir": [(B(b) + x, .5) for b in range(1, BARS - 1) for x in (0, 2)]}
    kx = lp(live.brushes(s, ev), 9500)     # 鼓刷在鼓皮上画圈，两拍一圈
    s.put("base", "kit", verb(kx, 1.4, .18), -28)
    s.kicks = []
    bs = []
    for i, (b, du, r, h, nm) in enumerate(ch):
        r2 = r if r > 29 else r + 12
        five = r2 + 7 if r2 < 35 else r2 - 5
        nx = ch[i + 1][2] if i + 1 < len(ch) else r
        nx = nx if nx > 29 else nx + 12
        bs += [(b, 3.8, r2, .75)] if b >= B(BARS - 2) or b < B(1) else [(b, 1.9, r2, .85), (b + 2, 1.4, five, .75), (b + 3.5, .45, nx + (1 if r2 > nx else -1), .55)]
    s.put("base", "bass", fingers(s, bs, prog=32, soft=.7), -20)
    pn = []
    for b, du, r, h, nm in ch:
        up = sorted(h)[-4:]
        pn += [(b + .03 * j, 2.8, m, .45) for j, m in enumerate(up)]
        if B(V1) <= b < B(BARS - 2):
            pn += [(b + 2.5 + .02 * j, 1.1, m, .32) for j, m in enumerate(up[1:])]
    s.put("base", "piano", verb(pan(lp(font(s.notes(pn, "pn"), s.n, 0, 0), 6000), .2), 2.0, .24), -19.5)
    gt = [(b + x, .5, m, .4) for b, du, _, h, _ in ch if int(b // 4) in cho for x in (1, 3) for m in sorted(h)[-3:]]
    s.put("base", "guitar", verb(pan(lp(font(s.notes(gt, "gt"), s.n, 0, 26), 3500), -.5), 1.5, .2), -26)
    sg = [(b, du * .99, m, .5) for b, du, _, h, _ in ch if int(b // 4) in cho or b >= B(OUT) for m in h[-3:]]
    s.put("base", "strings", verb(hp(font(s.notes(sg, "sg"), s.n, 0, 48), 180), 3.2, .42), -25)
    q = L([(2, .5, 3, 0), (2.5, .5, 5, 0), (3, 2, 6, 0)], 0, vel=.5) + L(VQ, B(V1), vel=.62) + L(CQ, B(CH1), vel=.72) + L([(0, .5, 3, 0), (.5, .5, 5, 0), (1, 2, 6, 0), (9, 5, 3, 1)], B(OUT), vel=.5)
    m = L(VM, B(V1), vel=.62) + L(CM, B(CH1), vel=.72) + L([(4.5, .5, 5, 0), (5, .5, 6, 0), (5.5, 2, 2, 1)], B(OUT), vel=.55)
    qq = q + [(a, d, mm + 12, v * .7) for a, d, mm, v in q if B(CH1) <= a < B(OUT)]
    s.put("qing", "q", verb(pan(comp(peak(hp(font(s.notes(qq, "q", leg=1.1), s.n, 0, 0), 140), 2600, .8, 1.5), -17, 2.5, .01, .12), -.16), 2.0, .24), -17)
    s.put("mei", "sax", verb(pan(comp(lp(bow(s, m, "sx", 66), 7000), -17, 2.5, .01, .12), .14), 2.2, .28), -17.5)
    hm = under([(a, d, 2 if g == 4 else g, o) for a, d, g, o in CQ + CM], B(CH1))
    s.put("he", "viola", verb(pan(bow(s, hm, "va", 42), .32), 2.4, .32), -25.5)
    s.warm(3, -1.5, .5)
    s.arc([(0, -1.5), (V1, -1), (CH1, 0), (OUT, -1.5)])
    s.bloom([(CH1, OUT)], 1.5, 1, 1)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("outro", OUT)]
