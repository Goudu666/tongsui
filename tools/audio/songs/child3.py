"""child3《捉迷藏》：吉普赛摇摆，176 BPM，60 小节 82 秒。两把木吉他一拍一下地打，单簧管满院子跑，木琴在后头找。当中全停下来数数，数完了，都藏好了没有。"""
from . import live
from .band import *
from .theme import *

INTRO, V1, CH1, BRK, CH2, OUT = 0, 4, 20, 36, 40, 56
BARS = 60
A = [["D6/9"], ["B7"], ["E7"], ["A7"], ["D6/9"], ["B7"], ["E7"], ["A7"]]
A2 = A[:6] + [["Em7", "A7"], ["D6/9"]]
C = [["G6"], ["Gm6"], ["D/F#"], ["B7"], ["E7"], ["A7"], ["D6/9"], ["D6/9"], ["G6"], ["Gm6"], ["F#m7"], ["B7"], ["Em7"], ["A7"], ["D6/9"], ["D6/9"]]
VQ = [(0, .5, 3, 0), (.5, .5, 5, 0), (1, 1, 6, 0), (2, .5, 5, 0), (2.5, 1, 3, 0), (4, .5, 5, 0), (4.5, 1, 3, 0), (6, 1.5, 5, 0), (8, .5, 6, 0), (8.5, .5, 2, 1), (9, 1, 6, 0), (10.5, 1, 2, 0), (12, 1, 5, 0), (13, 2, 3, 0)]
VM = [(16, .5, 1, 1), (16.5, .5, 6, 0), (17, 1, 5, 0), (18, .5, 6, 0), (18.5, 1, 3, 0), (20, .5, 6, 0), (20.5, 1, 5, 0), (22, 1.5, 3, 0), (24, .5, 2, 0), (24.5, .5, 3, 0), (25, 1, 6, 0), (26.5, 1, 7, 0), (28, 1, 6, 0), (29, 2, 5, 0)]
VM2 = VM[:8] + [(24, .5, 2, 1), (24.5, .5, 7, 0), (25, 1, 5, 0), (26, .5, 7, 0), (26.5, 1, 2, 1), (28, 2.5, 1, 1)]
CQ = [(0, 1, 2, 1), (1, .5, 1, 1), (1.5, 1.5, 6, 0), (3.5, .5, 1, 1), (4, 1, 2, 1), (5, .5, 2, 1), (5.5, 2, 1, 1), (8, 1, 3, 1), (9, .5, 2, 1), (9.5, 1.5, 1, 1), (11.5, .5, 6, 0), (12, 1, 5, 0), (13, 2.5, 3, 0),
      (32, 1, 2, 1), (33, .5, 1, 1), (33.5, 1.5, 6, 0), (35.5, .5, 1, 1), (36, 1, 2, 1), (37, .5, 2, 1), (37.5, 2, 1, 1), (40, 1, 3, 1), (41, .5, 2, 1), (41.5, 1.5, 5, 1), (43.5, .5, 3, 1), (44, 1, 3, 1), (45, 2.5, 5, 0)]
CM = [(16, 1, 6, 0), (17, .5, 7, 0), (17.5, 1.5, 2, 1), (19.5, .5, 7, 0), (20, 1, 2, 1), (21, .5, 7, 0), (21.5, 2, 5, 0), (24, .5, 3, 0), (24.5, .5, 5, 0), (25, .5, 6, 0), (25.5, .5, 1, 1), (26, 2.5, 3, 1),
      (48, 1, 2, 1), (49, .5, 7, 0), (49.5, 1.5, 6, 0), (51.5, .5, 7, 0), (52, 1, 2, 1), (53, .5, 2, 1), (53.5, 1.5, 3, 1), (55.5, .5, 2, 1), (56, 3, 1, 1), (60, .5, 5, 0), (60.5, .5, 6, 0), (61, 1.5, 1, 1)]


def build():
    s = Song(176, BARS, name="child3", human=.007)
    B = lambda b: b * 4
    ch = chords([["D6/9"], ["B7"], ["Em7"], ["A7"]], 0) + chords(A + A2, B(V1)) + chords(C, B(CH1)) + chords([["B7"], ["B7"], ["E7"], ["A7"]], B(BRK)) + chords(C, B(CH2)) + chords([["Em7", "A7"], ["D6/9"], ["D6/9"], ["D6/9"]], B(OUT))
    lilt = lambda b: b if b % 1 == 0 else np.floor(b) + .64
    quiet = {BRK, BRK + 1, BRK + 2, OUT + 2, OUT + 3}
    cho = set(range(CH1, BRK)) | set(range(CH2, OUT))
    play = [b for b in range(BARS) if b not in quiet]
    ev = {x: [] for x in live.BRUSH}
    for b in play:
        o = B(b)
        ev["r"] += [(o, .4), (o + 1, .55), (o + 1.64, .3), (o + 2, .42), (o + 3, .55), (o + 3.64, .3)]
        ev["h"] += [(o + 1, .5), (o + 3, .5)]
        ev["k"] += [(o, .4), (o + 2, .34)] if b not in cho else [(o + k, .42) for k in range(4)]
        ev["s"] += [(o + 1, .34), (o + 3, .42)] + ([(o + 2.64, .22)] if b % 2 else []) + ([(o + 3.32, .3), (o + 3.64, .42)] if b % 4 == 3 else [])
    ev["c"] += [(B(b), .45) for b in (CH1, CH2, OUT + 1)]
    s.put("drums", "brush", verb(live.brushes(s, ev), .7, .16), -26)
    tick = [(B(BRK) + k, .8 if k % 4 == 0 else .55) for k in range(12)]              # 数数：一下一下，越数越急
    tick += [(B(BRK + 2) + 2 + k * .5, .6 + .1 * k) for k in range(4)]
    clap = [(B(b) + k, .6) for b in sorted(cho) for k in (1, 3)]
    s.put("drums", "hand", verb(live.hands(s, {"tap": tick + [(b, v * .5) for b, v in clap], "slap": clap}), .8, .2), -27)
    s.kicks = []

    bs = []
    for i, (b, du, r, h, nm) in enumerate(ch):
        bar, nx, r2 = b // 4, ch[i + 1][2] if i + 1 < len(ch) else r, r + 12 if r < 33 else r
        if bar in quiet:
            bs += [(b, 1.2, r2, .9)] if bar in (BRK, OUT + 2) else []
        elif bar in cho and du == 4:                                                  # 副歌走起来
            third = next((x - 12 for x in h if (x - r) % 12 in (3, 4)), r2 + 4)
            nn = nx + 12 if nx < 33 else nx
            bs += [(b, .95, r2, .95), (b + 1, .9, third if abs(third - r2) < 9 else r2 + 7, .8), (b + 2, .95, r2 + 7 if r2 < 38 else r2 - 5, .85), (b + 3, .9, nn + (1 if nn < r2 else -1), .8)]
        else:
            bs += [(b, .95, r2, .95)] + ([(b + 2, .95, r2 + 7 if r2 < 38 else r2 - 5, .85)] if du == 4 else [])
    ub = font(s.notes(bs, "ub"), s.n, 0, 32)
    s.put("base", "bass", verb(phone(peak(comp(norm_(hp(ub, 40)), -20, 3, .01, .1), 100, .8, 1.5).mean(1)), .6, .08), -18.5)

    def pompe(seed, vel):
        g = strum(bars_of(ch, set(play)), "D-D-D-D-", vel, seed=seed)                 # 一拍一下，刚响就捂上；二四拍重
        return [(a, min(d, .42 if int(a + .05) % 2 == 0 else .26), m, min(1, v * (1.18 if int(a + .05) % 2 else .86)), *r) for a, d, m, v, *r in g]
    gt = pan(wood(s, pompe(1, .8), "g1").mean(1), -.62) + pan(wood(s, pompe(2, .75), "g2", 1).mean(1), .62)
    s.put("base", "guitar", verb(gt, .7, .12), -16)
    pz = [(b + o, .4, m + 12, .6) for b, du, _, h, _ in ch if b // 4 in cho for o in ((1.64, 3.64) if du == 4 else (1.64,)) for m in h[1:3]]
    s.put("base", "pizz", verb(width(font(s.notes(pz, "pz"), s.n, 0, 45), 1.3), 1.2, .22), -25)
    br = [(b + o, d, m, .7) for b, du, _, h, _ in ch if b // 4 in cho and b // 4 % 4 == 3 for o, d in ((0, .4), (1.64, .3), (2.64, .9)) for m in h[-3:]]
    s.put("base", "horns", verb(pan(font(s.notes(br, "br"), s.n, 0, 61), -.3), 1.2, .2), -22.5)

    q = L([(0, .5, 3, 0), (.5, .5, 5, 0), (1, 1.25, 6, 0), (2.5, .5, 1, 1), (3, .5, 6, 0), (4, .5, 5, 0), (4.5, 1.5, 3, 0)], 0, vel=.7) + L(VQ, B(V1), vel=.75) + L(VQ, B(V1 + 8), vel=.78) + L(CQ, B(CH1), vel=.85) + L([(1, .4, 5, 0), (3, .4, 3, 0)], B(BRK), vel=.5) + L(CQ, B(CH2), vel=.88) + L([(0, 1, 2, 1), (1, .5, 1, 1), (1.5, 1, 6, 0), (4, .5, 5, 0), (4.5, .5, 6, 0), (5, 2, 1, 1)], B(OUT), vel=.75)
    m = L([(8, .5, 2, 1), (8.5, .5, 1, 1), (9, 1.25, 6, 0), (10.5, 1, 5, 0), (12, 2.5, 3, 0)], 0, vel=.7) + L(VM, B(V1), vel=.75) + L(VM2, B(V1 + 8), vel=.78) + L(CM, B(CH1), vel=.85) + L([(12, .5, 6, 0), (12.5, .5, 7, 0), (13, .5, 2, 1), (13.5, 1.5, 3, 1)], B(BRK), vel=.7) + L(CM, B(CH2), vel=.88) + L([(8, .4, 3, 1), (10, .4, 1, 1)], B(OUT), vel=.6)
    q, m = [[(lilt(a), *r) for a, *r in x] for x in (q, m)]
    cl = bow(s, q, "cl", 71, 0, 2, .012)
    s.put("qing", "clar", verb(pan(peak(cl, 2200, .8, 1.5), -.16), 1.3, .2), -14)
    N = s.notes(m, "m", leg=1.1)
    xy = norm_(font(N, s.n, 0, 13)) + .55 * norm_(font([(a, d, mm - 12, v) for a, d, mm, v in N], s.n, 0, 12)) + .25 * norm_(font([(a, d, mm + 12, v * .6) for a, d, mm, v in N if d > .3], s.n, 0, 9))
    s.put("mei", "xylo", verb(pan(xy, .18), 1.4, .22), -17.5)
    hm = under(CQ + CM, B(CH1)) + under(CQ + CM, B(CH2))
    hm = [(lilt(a), *r) for a, *r in hm]
    s.put("he", "viola", verb(pan(bow(s, hm, "va", 41), .35), 1.5, .25), -26)
    s.warm(2, -1.5, 1.5)
    s.arc([(0, -1.5), (V1, -1.5), (CH1, 0), (BRK, -2), (CH2, .3), (OUT, -.5)])
    s.bloom([(CH1, BRK), (CH2, OUT)], 2, 1, 1)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("break", BRK), ("chorus2", CH2), ("outro", OUT)]
