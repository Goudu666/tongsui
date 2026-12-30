"""night2《纳凉》：夏夜的小夜曲，三拍子，84 BPM，38 小节 81 秒。一把尼龙吉他慢慢地分着弹，竖琴一两点，单簧管在旁边接话。竹床搬到院子里，扇子有一下没一下。"""
from . import layers
from .band import *
from .theme import *

INTRO, V1, CH1, OUT = 0, 4, 20, 34
BARS = 38
NIGHT = ["child", "middle", "old"]
R = [["D"], ["D/F#"], ["Gmaj7"], ["A7"], ["Bm7"], ["F#m7"], ["Gmaj7"], ["A7"]]
V = R + [["D"], ["D/F#"], ["Gmaj7"], ["A7"], ["Bm7"], ["Em7"], ["A7"], ["D"]]
C = [["Gmaj7"], ["A7"], ["F#m7"], ["Bm7"], ["Em7"], ["A7"], ["D"], ["D/F#"], ["Gmaj7"], ["A7"], ["Bm7"], ["Em7"], ["A7"], ["D"]]
Q = [(0, 1.5, 3, 0), (1.5, .5, 5, 0), (2, 1, 3, 0), (3, 2.5, 5, 0), (6, 1.5, 6, 0), (7.5, .5, 5, 0), (8, 1, 3, 0), (9, 2.5, 2, 0),
     (24, 1.5, 3, 0), (25.5, .5, 5, 0), (26, 1, 1, 1), (27, 2.5, 6, 0), (30, 1.5, 1, 1), (31.5, .5, 7, 0), (32, 1, 6, 0), (33, 2.5, 2, 0)]
M = [(12, 1.5, 3, 0), (13.5, .5, 5, 0), (14, 1, 6, 0), (15, 2.5, 5, 0), (18, 1.5, 3, 0), (19.5, .5, 5, 0), (20, 1, 6, 0), (21, 2.5, 5, 0),
     (36, 1.5, 6, 0), (37.5, .5, 5, 0), (38, 1, 3, 0), (39, 2.5, 5, 0), (42, 1.5, 2, 0), (43.5, .5, 3, 0), (44, 1, 7, -1), (45, 2.5, 1, 0)]
CQ = [(0, 2, 1, 1), (2, 1, 2, 1), (3, 2.5, 7, 0), (6, 2, 7, 0), (8, 1, 1, 1), (9, 2.5, 6, 0), (24, 2, 1, 1), (26, 1, 2, 1), (27, 2.5, 5, 1), (30, 2, 3, 1), (32, 1, 2, 1), (33, 2.5, 5, 0)]
CM = [(12, 2, 5, 0), (14, 1, 6, 0), (15, 2.5, 5, 0), (18, 1.5, 3, 0), (19.5, .5, 5, 0), (20, 1, 6, 0), (21, 2.5, 5, 0), (36, 2, 5, 0), (38, 1, 2, 0), (39, 2.5, 1, 0)]


def build():
    s = Song(84, BARS, beats=3, name="night2", human=.012)
    B = lambda b: b * 3
    ch = chords([["D"], ["Gmaj7"], ["D"], ["A7"]], 0, 3) + chords(V, B(V1), 3) + chords(C, B(CH1), 3) + chords([["Gmaj7"], ["A7"], ["D"], ["D"]], B(OUT), 3)
    cho = set(range(CH1, OUT))
    gt = []
    for b, du, r, h, nm in ch:
        up = sorted(h)
        r2 = r if r >= 40 else r + 12
        if b >= B(BARS - 2):
            gt += [(b + .06 * j, 5, x, .5) for j, x in enumerate([r2] + up)] if b == B(BARS - 2) else []
            continue
        for x, m, v in ((0, r2, .7), (.5, up[0], .45), (1, up[1], .5), (1.5, up[2 % len(up)], .55), (2, up[1], .45), (2.5, up[-1], .5)):
            gt.append((b + x, 2.6 if x == 0 else 1.6, m, v))
    s.put("base", "nylon", verb(pan(peak(hp(font(s.notes(gt, "gt"), s.n, 0, 24), 75), 2800, .8, 1.5), -.12), 1.8, .2), -13.5)
    bs = [(b, 2.8, r if r > 29 else r + 12, .7) for b, du, r, h, nm in ch if b >= B(V1 + 8)]
    s.put("base", "bass", verb(font(s.notes(bs, "db"), s.n, 0, 32), 1.2, .12), -21)
    sg = [(b, du * .99, m, .5) for b, du, _, h, _ in ch if b >= B(V1 + 8) for m in h[-3:]]
    s.put("base", "strings", verb(hp(font(s.notes(sg, "sg"), s.n, 0, 48), 180), 3, .4), -27.5)
    hp_ = [(b + x, 2, sorted(h)[j % len(h)] + 12, .5) for b, du, _, h, _ in ch if int(b // 3) in cho for x, j in ((1, 0), (1.5, 1), (2, 2), (2.5, 3))]
    # 鼓刷：头一拍踩一下，后两拍在鼓皮上蹭，摇着蒲扇的那个劲儿
    ev = {"k": [(B(b), .35) for b in range(V1 + 8, BARS - 2)], "s": [(B(b) + x, .3 if x == 1 else .22) for b in range(V1 + 8, BARS - 2) for x in (1, 2)], "r": [(B(b), .25) for b in cho]}
    s.put("base", "brush", verb(lp(live.brushes(s, ev), 9000), 1.4, .24), -29)
    s.put("base", "harp", verb(pan(font(s.notes(hp_, "hp"), s.n, 0, 46), .45), 2.6, .34), -25)
    q = L([(6, 1.5, 3, 0), (7.5, .5, 5, 0), (8, 1, 3, 0), (9, 2.5, 5, 0)], 0, vel=.5) + L(Q, B(V1), vel=.65) + L(CQ, B(CH1), vel=.72) + L([(0, 1.5, 3, 0), (1.5, .5, 5, 0), (2, 1, 3, 0), (3, 2.5, 5, 0)], B(OUT), vel=.5)
    m = L(M, B(V1), vel=.65) + L(CM, B(CH1), vel=.72) + L([(6, 5, 1, 0)], B(OUT), vel=.5)
    N = s.notes(q, "q", leg=1.1)
    qx = norm_(font([(a, d, mm + 12, v) for a, d, mm, v in N], s.n, 0, 11)) + .7 * norm_(font([(a, d, mm + 12, v) for a, d, mm, v in N], s.n, 0, 46))
    s.put("qing", "q", verb(pan(comp(hp(qx, 200), -22, 2, .01, .12), -.16), 2.4, .3), -18)
    s.put("mei", "m", verb(pan(comp(bow(s, m, "cl", 71, 0, 2, .02), -22, 2.5, .01, .12), .14), 2.4, .3), -17)
    hm = under(CQ + CM, B(CH1))
    s.put("he", "v", verb(pan(bow(s, hm, "va", 41), .32), 2.6, .34), -25)
    # 十二轮：电钢走分解和弦，拨弦往上拨，圆号在底下走副旋律，后半首两个人声按住和弦
    layers.arp(s, ch, (0, 4), -20.6, lo=64, p=-.4, name="keys", shape=(0, 3, 1, 2, 4, 1, 3, 2))
    layers.plucks(s, ch, -20.6)
    layers.counterline(s, ch, [x[:4] for x in q + m], (0, 60), -20.6, lo=52, hi=69, p=.3, name="horn")
    layers.oohs(s, ch, cho, -20.6)
    s.warm(2, -1.5, 1)
    s.arc([(0, -1.5), (V1, -1), (CH1, 0), (OUT, -2)])
    s.bloom([(CH1, OUT)], 1.5, 1, 1)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("outro", OUT)]
