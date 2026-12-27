"""old2《下盘棋》：爵士华尔兹，三拍子，每分钟 144 拍，64 小节。鼓刷、低音提琴、钢琴、单簧管，四个老头老太太在公园里坐着弹。"""
from .band import *
from .palette import night
from .palette import strum as roll
from .real import archtop, upright
from .theme import *

INTRO, V1, CH1, BRK, CH2, OUT = 0, 8, 24, 40, 44, 60
BARS = 66
BEATS = 3
# 贝斯根音，右手按的（不带根音）
JZ = {"Dmaj9": (38, [54, 57, 61, 64]), "B7b9": (35, [57, 60, 63, 66]), "Em9": (40, [55, 59, 62, 66]), "A13": (33, [55, 61, 66, 71]), "A7": (33, [55, 59, 61, 64]), "F#m7": (30, [57, 61, 64, 69]),
      "Gmaj9": (31, [59, 62, 66, 69]), "Gm6": (31, [58, 62, 64, 69]), "D/F#": (30, [57, 62, 64, 69]), "Bm9": (35, [57, 61, 62, 66]), "E13": (40, [56, 61, 62, 66]), "D6/9": (38, [54, 59, 64, 69]), "Am9": (33, [55, 59, 60, 64]), "D13": (38, [54, 60, 64, 71])}
A = ["Dmaj9", "Bm9", "Em9", "A13", "F#m7", "Bm9", "Em9", "A7"]
A2 = ["Dmaj9", "Bm9", "Em9", "A13", "F#m7", "Bm9", "Em9", "D6/9"]
C = ["Gmaj9", "Gm6", "F#m7", "Bm9", "Em9", "A13", "Am9", "D13", "Gmaj9", "Gm6", "F#m7", "B7b9", "Em9", "A13", "D6/9", "D6/9"]
VQ = [(0, 1, 3, 0), (1, 1, 5, 0), (2, 1, 6, 0), (3, 2, 1, 1), (5, 1, 6, 0), (6, 2.5, 5, 0), (9, 1, 3, 0), (10, 1.5, 6, 0)]
VM = [(12, 1, 5, 0), (13, 1, 6, 0), (14, 1, 7, 0), (15, 2, 1, 1), (17, 1, 6, 0), (18, 1.5, 2, 1), (19.5, .5, 1, 1), (20, 1, 6, 0), (21, 2.5, 5, 0)]
VM2 = VM[:5] + [(18, 1, 5, 0), (19, 1, 3, 0), (20, 1, 2, 0), (21, 3, 1, 0)]
CQ = [(0, 2, 2, 1), (2, 1, 1, 1), (3, 2.5, 2, 1), (6, 2, 7, 0), (8, 1, 6, 0), (9, 2.5, 1, 1),
      (24, 2, 2, 1), (26, 1, 3, 1), (27, 2.5, 2, 1), (30, 2, 5, 0), (32, 1, 7, 0), (33, 2.5, 6, 0)]
CM = [(12, 2, 1, 1), (14, 1, 6, 0), (15, 2, 3, 0), (17, 1, 5, 0), (18, 3, 5, 0), (21, 1, 6, 0), (22, 1, 1, 1), (23, 1, 2, 1),
      (36, 1, 6, 0), (37, 1, 1, 1), (38, 1, 2, 1), (39, 2, 3, 1), (41, 1, 2, 1), (42, 5, 1, 1)]


def seq(names, bar):
    return [((bar + i) * BEATS, BEATS, *JZ[n], n) for i, n in enumerate(names)]


def build():
    s = Song(144, BARS, beats=BEATS, name="old2", human=.010)
    B = lambda b: b * BEATS
    ch = seq(A2, 0) + seq(A + A2, V1) + seq(C, CH1) + seq(["Em9", "A7", "Dmaj9", "B7b9"], BRK) + seq(C, CH2) + seq(["Gmaj9", "Gm6", "D6/9", "D6/9", "D6/9", "D6/9"], OUT)
    lilt = lambda b: b if b % 1 == 0 else np.floor(b) + .66                          # 八分音符摇着走
    # 鼓刷：右手叮、叮嗒叮，左手在鼓皮上画圈
    br, k = [], []
    for b in range(4, OUT + 2):
        o = B(b)
        br += [(o, .4, 51, .5), (o + 1, .3, 51, .55), (o + 1.66, .3, 51, .38), (o + 2, .3, 51, .55), (o + 1, .2, 42 if b % 2 else 44, .45)] + ([(o + 2.66, .3, 38, .35)] if b % 4 == 3 else [])
        k += [(o, .3, 36, .42)] + ([(o + 1.66, .3, 38, .3)] if b % 2 and b > V1 else [])
    br += [(B(b), 3, 49, .35) for b in (CH1, CH2, OUT + 2)]
    swirl = s.buf()
    n = np.arange(s.n) / SR
    ph = (n * 144 / 60) % 3
    env = (.35 + .65 * np.exp(-((ph - 1.0) / .28) ** 2) + .5 * np.exp(-((ph - 2.0) / .3) ** 2)) * ((n > s.t(B(4))) & (n < s.t(B(OUT + 2))))
    swirl += lp(hp(rng("swirl").standard_normal((s.n, 2)), 1800), 7500) * uniform_filter1d(env, 900)[:, None]
    s.put("drums", "brush", verb(width(font([(s.t(a), d, m, v) for a, d, m, v in br + k], s.n, 128, 40), .8), .8, .25), -25)
    s.put("drums", "swirl", verb(pan(swirl, .2), .7, .2), -36)
    s.kicks = []

    bs = []
    for i, (b, du, r, h, nm) in enumerate(ch):
        nx = ch[i + 1][2] if i + 1 < len(ch) else r
        bar = b // BEATS
        r2 = r + 12 if r < 33 else r
        if bar >= OUT + 2:
            bs += [(b, 9, r2, .7)] if bar == OUT + 2 else []
        elif CH1 <= bar < BRK or bar >= CH2:                                          # 副歌走起来，一拍一个
            third = next((x - 12 for x in h if (x - r) % 12 in (3, 4)), r2 + 4)
            bs += [(b, .95, r2, .9), (b + 1, .95, third if abs(third - r2) < 9 else r2 + 7, .75), (b + 2, .95, nx + (12 if nx < 33 else 0) + (1 if nx < r else -1), .75)]
        else:
            bs += [(b, 2.4, r2, .85)] + ([(b + 2.66, .3, r2 + 7 if r2 < 38 else r2 - 5, .5)] if bar % 2 else [])
    ub = font(s.notes(bs, "ub"), s.n, 0, 32)
    s.put("base", "bass", verb(st((norm_(ub) + .6 * norm_(upright(s.notes(bs, "ub"), s.n))).mean(1)), .7, .1), -17.5)
    pn = []
    for b, du, r, h, nm in ch:
        bar = b // BEATS
        if bar >= OUT + 2:
            pn += roll(h + [74], b, 9, .5, gap=.09) if bar == OUT + 2 else []
            continue
        pn += [(b + o, d, m, v) for m in h for o, d, v in (((1, .5, .42), (1.66, 1.1, .5)) if bar % 2 == 0 else ((1, 1.6, .5),))]
    s.put("base", "piano", verb(pan(font(s.notes(pn, "pn"), s.n, 0, 0), .32), 1.5, .2), -22.5)
    gt = [(b + o + j * .012, .16, m, .5) for b, du, _, h, _ in ch if V1 <= b // BEATS < OUT + 2 for o in (0, 1, 2) for j, m in enumerate(h[:3])]
    s.put("base", "guitar", verb(pan(archtop(s.notes(gt, "gt"), s.n, "gt"), -.5), .9, .15), -27.5)
    vc = [(b, du, m + 12, .5) for b, du, _, h, _ in ch if b // BEATS in range(CH1, BRK) or b // BEATS >= CH2 for m in h[1:3]]
    s.put("base", "strings", verb(width(hp(font(s.notes(vc, "vc", human=0), s.n, 0, 49), 280), 1.3), 2.6, .4), -28.5)

    q = L(VQ[:8], B(0), vel=.55) + L(VQ, B(V1), vel=.65) + L(VQ, B(V1 + 8), vel=.7) + L(CQ, B(CH1), vel=.75) + L([(6, 1, 3, 0), (7, 1, 5, 0), (8, 1, 6, 0), (9, 2, 5, 0)], B(BRK), vel=.6) + L(CQ, B(CH2), vel=.78) + L([(0, 1, 3, 1), (1, 1, 2, 1), (2, 1, 1, 1), (3, 3, 2, 1), (6, 5, 6, 0)], B(OUT), vel=.5)
    m = L(VM2, B(0), vel=.55) + L(VM, B(V1), vel=.65) + L(VM2, B(V1 + 8), vel=.7) + L(CM, B(CH1), vel=.75) + L([(0, 1, 2, 1), (1, 1, 1, 1), (2, 1, 6, 0), (3, 2.5, 5, 0)], B(BRK), vel=.6) + L(CM, B(CH2), vel=.78) + L([(8, 1, 3, 0), (9, 1, 5, 0), (10, 6, 1, 1)], B(OUT), vel=.45)
    q, m = [[(lilt(a), *r) for a, *r in x] for x in (q, m)]
    N = s.notes(q, "q", leg=1.08)
    grace = [(max(0, a - .07), .08, mm - 1, v * .5) for a, d, mm, v in N if d > .75]
    x = norm_(font(N + grace, s.n, 0, 0)) + .4 * norm_(font([(a + .006, d, mm + 12, v * .7) for a, d, mm, v in N if d > .5], s.n, 0, 0))
    s.put("qing", "lead_q", verb(pan(peak(x, 2300, .8, 2), -.15), 1.8, .24), -17.8)
    cl = bow(s, m, "cl", 71, 0, 2, .02)
    s.put("mei", "lead_m", verb(pan(cl, .15), 2.1, .3), -17.8)
    hm = under(CQ + CM, B(CH1)) + under(CQ + CM, B(CH2))
    s.put("he", "flugel", verb(pan(lp(bow(s, hm, "fg", 60), 4500), .35), 2.2, .35), -25.5)
    ng = [(b, du, r, h, nm) for b, du, r, h, nm in ch]
    night(s, ng, -26, step=1.0, rt=2.8)
    s.warm(4, -3, 0)
    s.arc([(0, -2), (V1, -2), (CH1, 0), (BRK, -2.5), (CH2, .4), (OUT, -2)])
    s.bloom([(CH1, BRK), (CH2, OUT)], 2.5, 1.5, 1.5)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("break", BRK), ("chorus2", CH2), ("outro", OUT)]
