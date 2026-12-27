"""old3《老电台》：老上海的伦巴，100 BPM，36 小节 86 秒。单簧管、小提琴、手风琴似的簧风琴，低音提琴一长两短，沙锤和木鱼敲着三二的点子。
收音机里放了一辈子的那种歌，两个人在厨房里转了半圈。"""
from . import layers
from .band import *
from .palette import night
from .theme import *

INTRO, V1, CH1, BRK, CH2, OUT = 0, 4, 12, 20, 24, 32
BARS = 36
VER = [["D6/9"], ["D6/9"], ["Em7"], ["A7"], ["Em7"], ["A7"], ["D6/9"], ["D"]]
CHO = [["G"], ["Gm6"], ["D/F#"], ["B7"], ["Em7"], ["A7"], ["D"], ["D"]]
VQ = [(0, 1.5, 3, 0), (1.5, .5, 5, 0), (2, 1, 6, 0), (3, 1, 5, 0), (4, 1.5, 3, 0), (5.5, .5, 2, 0), (6, 1.75, 3, 0),
      (16, 1.5, 2, 1), (17.5, .5, 1, 1), (18, 1, 6, 0), (19, 1, 7, 0), (20, 1.5, 5, 0), (21.5, .5, 3, 0), (22, 1.75, 5, 0)]
VM = [(8, 1.5, 5, 0), (9.5, .5, 6, 0), (10, 1, 1, 1), (11, 1, 2, 1), (12, 1.5, 7, 0), (13.5, .5, 6, 0), (14, 1.75, 5, 0),
      (24, 1.5, 6, 0), (25.5, .5, 5, 0), (26, 1, 3, 0), (27, 1, 5, 0), (28, 2.5, 1, 1)]
CQ = [(0, 1.5, 2, 1), (1.5, .5, 1, 1), (2, 1, 6, 0), (3, 1, 1, 1), (4, 1.5, 2, 1), (5.5, .5, 3, 1), (6, 1.75, 4, 1),
      (16, 1.5, 2, 1), (17.5, .5, 1, 1), (18, 1, 6, 0), (19, 1, 1, 1), (20, 1.5, 2, 1), (21.5, .5, 1, 1), (22, 1.75, 7, 0)]
CM = [(8, 1.5, 3, 1), (9.5, .5, 2, 1), (10, 1, 1, 1), (11, 1, 6, 0), (12, 1.5, 6, 0), (13.5, .5, 5, 0), (14, 1.75, 6, 0),
      (24, 1.5, 1, 1), (25.5, .5, 6, 0), (26, 1, 5, 0), (27, 1, 3, 0), (28, 2.75, 1, 1)]


def build():
    s = Song(100, BARS, swing=.05, name="old3", human=.011)
    B = lambda b: b * 4
    ch = chords([["Em7"], ["A7"], ["D6/9"], ["A7"]], 0) + chords(VER, B(V1)) + chords(CHO, B(CH1)) + chords([["Bm7"], ["E7"], ["Em7"], ["A7"]], B(BRK)) + chords(CHO, B(CH2)) + chords([["G"], ["Gm6"], ["D6/9"], ["D6/9"]], B(OUT))
    cho = set(range(CH1, BRK)) | set(range(CH2, OUT))
    ev = merge(groove(range(0, BARS - 1), {"sh": "32423242"}), groove(range(2, BARS - 1), {"rim": "7..7..7." }), groove([b for b in range(3, BARS - 1, 2)], {"rim": "..7.7..."}),
               groove(range(V1, BARS - 1), {"k": "6...5..."}))
    ev["rim"] = sorted(set((a, round(v * .6, 2)) for a, v in ev["rim"] if (int(a // 4) % 2 == 0) == ((a % 4) in (0, 1.5, 3))))       # 一小节三下一小节两下，颂乐的点子
    s.put("drums", "kit", lp(drums(s, ev, room=.4, rt=.7, squash=.1), 8500), -27)
    bo = [(B(b) + x, .2, m, v) for b in range(1, BARS - 1) for x, m, v in ((0, 60, .6), (.5, 60, .35), (1, 60, .5), (1.5, 60, .35), (2, 60, .55), (2.5, 60, .35), (3, 61, .7), (3.5, 60, .4))]
    s.put("drums", "bongo", verb(pan(font(s.notes(bo, "bo"), s.n, 128, 8), .45), .9, .2), -22)
    cg = [(B(b) + x, .2, m, v) for b in range(V1, BARS - 1) for x, m, v in ((1, 62, .5), (3, 64, .6), (3.5, 64, .65))]
    s.put("drums", "conga", verb(pan(font(s.notes(cg, "cg"), s.n, 128, 8), -.4), .9, .2), -25)
    s.kicks = sorted(x for x, _ in ev["k"])

    bs = []
    for i, (b, du, r, h, nm) in enumerate(ch):
        r2 = r if r > 29 else r + 12
        five = r2 + 7 if r2 < 35 else r2 - 5
        bs += [(b, 3, r2, .8)] if b >= B(BARS - 1) else [(b, 1.4, r2, .85), (b + 2, .9, five, .7), (b + 3, .9, r2 if i % 2 else five, .7)]
    s.put("base", "bass", fingers_(s, bs), -16)
    # 钢琴弹伦巴的分解八度；吉他反拍轻轻一刮
    pn = []
    for b, du, r, h, nm in ch:
        if b >= B(BARS - 1):
            pn += [(b + .1 * j, 3, m, .5) for j, m in enumerate(h)]
            continue
        up = sorted(h)[-3:]
        for x, j, v in ((0, 0, .6), (.5, 1, .5), (1, 2, .55), (1.5, 0, .6), (2, 1, .5), (2.5, 2, .5), (3, 0, .55), (3.5, 1, .5)):
            pn += [(b + x, .5, up[j % 3], v), (b + x, .5, up[j % 3] + 12, v * .8)] if x in (0, 1.5, 3) else [(b + x, .5, up[j % 3] + 12, v)]
    s.put("base", "piano", verb(pan(lp(font(s.notes(pn, "pn"), s.n, 0, 0), 7000), .3), 1.8, .24), -21.5)
    gt = [(b + x, .3, m, .5) for b, du, _, h, _ in ch if b < B(BARS - 1) for x in (1, 2, 3) for m in h[-3:]]
    s.put("base", "guitar", verb(pan(font(s.notes(gt, "gt"), s.n, 0, 24), -.5), 1.3, .18), -23.5)
    ac = [(b, du * .97, m, .55) for b, du, _, h, _ in ch if int(b // 4) in cho or b < B(V1) for m in h[-3:]]
    s.put("base", "reed", verb(pan(lp(font(s.notes(ac, "ac"), s.n, 0, 21), 5500), -.25), 1.8, .24), -26)
    sg = [(b, du * .98, m, .55) for b, du, _, h, _ in ch if b >= B(CH1) for m in h[-3:]]
    s.put("base", "strings", verb(hp(font(s.notes(sg, "sg"), s.n, 0, 48), 180), 2.6, .34), -23.5)

    q = L([(0, 1.5, 2, 1), (1.5, .5, 1, 1), (2, 1, 6, 0), (3, 1, 7, 0), (4, 3, 5, 0)], 0, vel=.62) + L(VQ, B(V1), vel=.68) + L(CQ, B(CH1), vel=.76) + L([(0, 1.5, 2, 1), (1.5, .5, 1, 1), (2, 1.75, 6, 0)], B(BRK), vel=.62) + L(CQ, B(CH2), vel=.8) + L([(0, 1.5, 2, 1), (1.5, .5, 1, 1), (2, 1.75, 6, 0), (8, 1.5, 6, 0), (9.5, .5, 5, 0), (10, 5, 3, 0)], B(OUT), vel=.6)
    m = L([(8, 1.5, 3, 0), (9.5, .5, 5, 0), (10, 1.5, 6, 0), (12, 3, 5, 0)], 0, vel=.62) + L(VM, B(V1), vel=.7) + L(CM, B(CH1), vel=.78) + L([(4, 1.5, 6, 0), (5.5, .5, 1, 1), (6, 1.75, 2, 1), (8, 1.5, 2, 1), (9.5, .5, 1, 1), (10, 1.5, 6, 0), (12, 3, 5, 0)], B(BRK), vel=.66) + L(CM, B(CH2), vel=.8) + L([(4, 1.5, 1, 1), (5.5, .5, 2, 1), (6, 1.75, 4, 1), (10, 5, 1, 1)], B(OUT), vel=.58)
    qx = norm_(lp(font(s.notes(q, "q", leg=1.06), s.n, 0, 71, vib=(5.2, 9, .35)), 7500))
    s.put("qing", "clarinet", verb(pan(comp(peak(hp(qx, 140), 2300, .8, 2), -20, 2.5, .01, .12), -.15), 2.0, .26), -17)
    s.put("mei", "violin", verb(pan(comp(bow(s, m, "vn", 40, 0, 0, .014), -20, 2.5, .01, .12), .15), 2.2, .28), -17)
    lo = [(a, d, 2 if g == 4 else g, o) for a, d, g, o in CQ + CM]      # 第四音底下没有好听的三度，跟着唱第二音
    hm = under(lo, B(CH1)) + under(lo, B(CH2))
    s.put("he", "viola", verb(pan(bow(s, hm, "va", 41), .35), 2.2, .3), -25)
    layers.counterline(s, ch, q + m, (0, 42), -28, lo=48, hi=62)
    layers.tails(s, ch, q + m, (0, 46), -29, lo=76)
    night(s, ch, -26, rt=2.8)
    s.warm(3, -1.5, .5)
    s.arc([(0, -1.5), (V1, -1.5), (CH1, 0), (BRK, -2), (CH2, .4), (OUT, -2)])
    s.bloom([(CH1, BRK), (CH2, OUT)], 2, 1, 1)
    return s


def fingers_(s, bs):
    from .real import fingers
    return fingers(s, bs, prog=32, soft=.8)


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("break", BRK), ("chorus2", CH2), ("outro", OUT)]
