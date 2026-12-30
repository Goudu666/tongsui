"""old《慢慢走》：一架软钢琴、一把大提琴，66 BPM，24 小节。主歌又唱回「小皮球，架脚踢」，副歌的钩子也摆方正了，和小时候一个唱法，慢了一半。"""
from . import layers
from .engine import *
from .palette import *
from .theme import *

INTRO, V1, CH1, INT, OUT = 0, 2, 10, 18, 20
BARS = 24
CHO = [["Gmaj9"], ["A9sus4"], ["F#m11"], ["Bm7"], ["Em9"], ["A9sus4"], ["D"], ["D6/9"]]
VER = [["D"], ["A/C#"], ["Bm7"], ["D/F#"], ["Gmaj9"], ["D/F#"], ["Em9"], ["A9sus4"]]


def build():
    s = Song(66, BARS, name="old", human=.008)
    B = lambda b: b * 4
    ch = prog([["Gmaj9"], ["A9sus4"]], 0) + prog(VER, B(V1)) + prog(CHO, B(CH1)) + prog([["Gmaj9"], ["Gm6"]], B(INT)) + prog([["Gmaj9"], ["A9sus4"], ["D"], ["D"]], B(OUT))
    cho = set(range(CH1, CH1 + 8))
    k = [(B(b) + x, v) for b in range(V1 + 4, OUT) for x, v in ((0, .8), (.5, .45))]        # 心跳
    s.kicks = []
    s.put("drums", "heart", lp(s.hits(k, kick(46, 90, .03, .2, .0, 1.0), "k"), 900), -30)
    br = {"stir": [(B(b) + i, .35) for b in cho for i in (0, 2)], "stir2": [(B(b) + i, .4) for b in cho for i in (1, 3)], "s": [(B(b) + i, .16) for b in cho for i in (1, 3)]}
    s.put("drums", "brush", verb(lp(live.brushes(s, br), 7500), 1.4, .2), -39)

    def piano(b, du, r, h, nm):
        bar = int(b // 4)
        hs = sorted(h)
        r = r + 12 if r < 38 else r
        if bar >= OUT + 2:
            return ([(b, 7, r, .5)] + strum(hs + [hs[1] + 12], b, 7, .45, gap=.06)) if bar == OUT + 2 else []
        v = .47 if bar in cho else .46
        out = [(b, 3.9, r, v)]
        for i, (a, j) in enumerate(((.5, 0), (1, 1), (1.5, 2), (2, 3), (2.5, 2), (3, 1), (3.5, 2)) if bar in cho else ((1, 0), (1.5, 1), (2, 2), (3, 1))):
            out.append((b + a, 1.6, hs[j], v * (.8 - .05 * (i % 2))))
        return out
    p = lp(font(s.notes(voiced(ch, range(BARS), piano), "pn", human=.01), s.n, 8, 0), 6500)
    s.put("base", "piano", verb(width(peak(hp(p, 70), 380, .7, -4), 1.2), 2.6, .32, 7000), -22)
    ny = voiced(ch, set(range(V1, BARS - 2)), lambda b, du, r, h, nm: [(b + a, .9, sorted(h)[j] + (12 if j == 0 else 0), .5) for a, j in ((0, 1), (.75, 2), (2, 3), (2.75, 0))])
    s.put("base", "nylon", verb(pan(hp(font(s.notes(ny, "ny"), s.n, 0, 24), 180), .3), 1.8, .25), -29)
    stg = font(s.notes(voiced(ch, set(range(V1 + 4, BARS)), lambda b, du, r, h, nm: [(b, du * .99, m, .45) for m in sorted(h)[:3]] + [(b, du * .99, (r + 12 if r < 38 else r), .5)]), "st", human=0), s.n, 0, 49)
    s.put("base", "strings", verb(width(peak(lp(hp(stg, 90), 7000), 420, .7, -3), 1.3), 3.0, .4, 6500), -29)

    vq = [(0, 1, 3, 0), (1, 1, 5, 0), (2, 1.9, 6, 0), (4, 1, 5, 0), (5, 1, 3, 0), (6, 1.9, 2, 0),
          (16, 1, 5, 0), (17, 1, 6, 0), (18, 1.9, 1, 1), (20, 1, 6, 0), (21, 1, 5, 0), (22, 1.9, 3, 0)]
    vm = [(8, 1, 3, 0), (9, 1, 6, 0), (10, 1.9, 5, 0), (12, 3.5, 3, 0), (24, 1, 5, 0), (25, 1, 3, 0), (26, 1.9, 2, 0), (28, 3.5, 1, 0)]
    q = L(vq, B(V1), vel=.6) + L(square(HOOK_Q), B(CH1), vel=.68) + L(square(HOOK_Q[:5]), B(OUT), vel=.5)
    m = L([(8, 1, 3, 0), (9, 1, 6, 0), (10, 1.9, 5, 0), (12, 3.5, 3, 0), (24, 1, 5, 0), (25, 1, 3, 0), (26, 1.9, 2, 0), (28, 3.5, 5, -1)], B(V1), vel=.65, oct=-1) + L(square(HOOK_M), B(CH1), vel=.75, oct=-1) + \
        L([(0, 2, 6, 0), (2, 2, 5, 0), (4, 3.5, 2, 0)], B(INT), vel=.6, oct=-1) + L([(8, 1, 5, 0), (9, 1, 2, 0), (10, 4.5, 1, 0)], B(OUT), vel=.6, oct=-1)
    s.put("qing", "lead_q", q_old(s, q), -19.5)
    s.put("mei", "lead_m", m_old(s, m), -19.5)
    s.put("he", "harm", m_old(s, L(square(HOOK_H), B(CH1), vel=.55, oct=-1), "h"), -26)
    s.put("he", "celesta", verb(font(s.notes(voiced(ch, cho, lambda b, du, r, h, nm: [(b + 1.5, 1, sorted(h)[3] + 12, .4), (b + 2.5, 1, sorted(h)[2] + 12, .35)]), "ce"), s.n, 0, 8), 2.6, .4), -33)
    layers.arp(s, ch, (0, 46), -32.5, .25)                    # 竖琴轻轻滚着，填在钢琴的空当里
    # 十二轮：圆号在底下走副旋律，副歌小提琴高八度叠着主旋律，两个人声按住和弦
    layers.counterline(s, ch, [x[:4] for x in q + m], (0, 60), -26.8, lo=52, hi=69, p=.3, name="horn")
    layers.octave(s, [x[:4] for x in q + m], cho, (0, 48), -26.8)
    layers.oohs(s, ch, cho, -26.8)
    night(s, ch, -26, step=1.0, rt=3.0)
    s.arc([(0, 0), (V1, 0), (CH1, -.6), (INT, -.5), (OUT, -1)])
    s.bloom([(CH1, INT)], 2, 3, 0)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("interlude", INT), ("outro", OUT)]
