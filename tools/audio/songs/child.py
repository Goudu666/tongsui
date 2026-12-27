"""child《小皮球》：玩具流行，116 BPM，40 小节。主歌唱的就是楼下跳皮筋那句「小皮球，架脚踢」，副歌的钩子方方正正，还没学会切分。"""
from .engine import *
from .palette import *
from .theme import *

INTRO, V1, PRE, CH1, BRK, CH2, OUT = 0, 4, 12, 16, 24, 28, 36
BARS = 40
CHO = [["Gadd9"], ["A9sus4"], ["F#m11"], ["Bm7"], ["Em9"], ["A9sus4"], ["D"], ["D6/9"]]
VER = [["D"], ["Bm7"], ["Gmaj9"], ["A13sus"]]


def build():
    s = Song(116, BARS, swing=.18, name="child", human=.004)
    B = lambda b: b * 4
    ch = (prog(VER, 0) + prog(VER * 2, B(V1)) + prog([["Em9"], ["F#m11"], ["Gmaj9"], ["A9sus4"]], B(PRE)) + prog(CHO, B(CH1)) +
          prog([["Gmaj9"], ["D/F#"], ["Em9"], ["A9sus4"]], B(BRK)) + prog(CHO, B(CH2)) + prog([["Gmaj9"], ["A9sus4"], ["D"], ["D"]], B(OUT)))
    cho = set(range(CH1, CH1 + 8)) | set(range(CH2, CH2 + 8))
    full = set(range(V1, OUT + 2)) - set(range(PRE, CH1))

    k, cl, tb, wb, sn, pop = [], [], [], [], [], []
    for b in range(2, OUT + 2):
        o = B(b)
        if b < V1:
            wb += [(o + x, v) for x, v in ((0, .8), (1, .8), (2, .8), (2.75, .5), (3, .7), (3.5, .6))]
            continue
        if PRE <= b < CH1:
            wb += [(o + i, .7) for i in range(4 if b < CH1 - 1 else 3)]
            tb += [(o + i * .5, .6 if i % 2 else .4) for i in range(8 if b < CH1 - 1 else 6)]
            if b == CH1 - 1:
                sn += [(o + i * .25, .35 + .05 * i) for i in range(12)]
            continue
        k += [(o, 1), (o + 2, .9)] + ([(o + 1.5, .6), (o + 3.5, .5)] if b in cho else [(o + 2.75, .5)])
        cl += [(o + 1, .9), (o + 3, 1)] + ([(o + 3.5, .6)] if b % 4 == 3 else [])
        tb += [(o + i * .25, [.75, .3, .55, .35][i % 4]) for i in range(16)] if b in cho else [(o + i * .5, .5 if i % 2 else .35) for i in range(8)]
        wb += [(o + .75, .5), (o + 1.5, .6), (o + 2.5, .6)] if b % 2 == 0 else [(o + .75, .5), (o + 1.75, .5), (o + 2.25, .5), (o + 3.25, .6)]
        if b % 2:
            pop += [(o + 3.75, .7)]
        if b in (V1 + 7, CH1 + 7, CH2 + 7, BRK + 3):
            sn += [(o + 3, .6), (o + 3.25, .45), (o + 3.5, .7), (o + 3.75, .8)]
    s.kicks = [x for x, _ in k]
    s.put("drums", "kick", s.hits(k, kick(58, 150, .025, .14, .2, 1.3), "k", human=0), -21)
    s.put("drums", "clap", verb(s.hits(cl, lambda v, i: mix((clap(.09, 1700, i % 3), 1), (fit(shot("perc_snap"), clap(.09, 1700, 0)), .5)), "c"), .6, .2), -22)
    s.put("drums", "snare", verb(s.hits(sn, hp(snare(240, .07), 180), "s"), .6, .15), -28)
    s.put("drums", "tamb", s.hits(tb, lambda v, i: shaker(.03, i % 6), "t", p=.25), -38)
    s.put("drums", "wood", verb(s.hits(wb, lambda v, i: shot("elec_wood", (12, 15, 10)[i % 3]), "w", p=-.3), .5, .12), -40)
    s.put("drums", "pop", verb(pingpong(s.hits(pop, lambda v, i: shot("elec_blip2", (0, 5, 7, 2)[i % 4]), "p", p=.3), s.t(.5), .3, .3), .8, .2), -38)
    s.put("drums", "crash", verb(s.hits([(B(CH1), 1), (B(CH2), 1), (B(OUT), .6)], lp(hp(shot("drum_splash_soft"), 600), 9000), "cr"), 1.2, .2), -35)

    # 贝斯：一蹦一蹦，根音和五音轮着
    bs = []
    for i, (b, du, r, h, nm) in enumerate(ch):
        bar = int(b // 4)
        r = r + 12 if r < 33 else r
        if bar in full:
            bs += [(b, .4, r, .95), (b + 1.5, .2, r + 12, .6), (b + 2, .4, r + 7 if r < 40 else r - 5, .85), (b + 3.5, .2, r + 12, .6)]
        elif bar >= 2:
            bs += [(b, 3 if bar >= OUT + 2 else 1.6, r, .8)]
    x = mix((mono_line(s.notes(bs, "b", human=0), s.n, .01, 1, 0, 0, 1, 380, 1500, .07, .9, .003, .06, (5, 0, 1), s=.5), .7), (font(s.notes(bs, "b", human=0), s.n, 0, 32), 1))
    s.put("base", "bass", s.duck(phone(sat(x, 1.5).mean(1)), .25, .1), -18)

    # 尤克里里：二四拍往上带，副歌十六分扫
    def uke(b, du, r, h, nm):
        hh = [m + 12 if m < 60 else m for m in h]
        bar = int(b // 4)
        if bar >= OUT + 2 or bar in range(PRE, CH1):
            return strum(hh, b, 2.6, .6)
        pat = [(0, .2, .5, 0), (1, .3, .8, 0), (1.5, .15, .5, 1), (2.5, .15, .5, 1), (3, .3, .85, 0), (3.5, .2, .55, 1)] if bar in cho else [(1, .3, .75, 0), (1.5, .15, .4, 1), (3, .3, .75, 0)]
        return sum((strum(hh, b + a, d, v, u) for a, d, v, u in pat), [])
    u = font(s.notes(voiced(ch, range(BARS), uke), "u"), s.n, 8, 24)
    s.put("base", "uke", verb(pan(peak(hp(u, 250), 480, .8, -4), .35), .7, .12), -24)
    mb = voiced(ch, set(range(BARS)) - set(range(OUT + 2, BARS)), lambda b, du, r, h, nm: [(b + i * .5, .3, sorted(h)[[0, 2, 1, 3, 2, 1, 3, 2][i]] + 12, .7 if i % 4 == 0 else .45) for i in range(8)])
    s.put("base", "marimba", verb(pan(peak(font(s.notes(mb, "mb"), s.n, 0, 12), 500, .8, -3), -.35), .9, .15), -30)
    pad = s.play(voiced(ch, cho | set(range(PRE, CH1)), lambda b, du, r, h, nm: [(b, du * .98, m, .6) for m in h]), lambda m, d, v: synth(m, d, v, 6, 18, 1, 0, 1100, 1200, .8, .7, .03, .5, .8, .25), "pad", human=0)
    s.put("base", "pad", s.duck(verb(hp(pad, 260), 1.2, .2), .35, .22), -29)

    # 旋律
    vq = [(0, 1, 3, 0), (1, 1, 5, 0), (2, 1.75, 6, 0), (4, 1, 5, 0), (5, 1, 3, 0), (6, 1.75, 2, 0),
          (16, 1, 3, 0), (17, 1, 5, 0), (18, 1.75, 6, 0), (20, .5, 5, 0), (20.5, .5, 6, 0), (21, 1, 5, 0), (22, 1.75, 3, 0)]
    vm = [(8, .5, 3, 0), (8.5, .5, 5, 0), (9, .5, 6, 0), (9.5, .5, 1, 1), (10, 1, 6, 0), (11, 1, 5, 0), (12, 2.75, 3, 0),
          (24, .5, 3, 0), (24.5, .5, 5, 0), (25, .5, 6, 0), (25.5, .5, 1, 1), (26, 1, 6, 0), (27, 1, 5, 0), (28, 2.75, 2, 0)]
    q = L(vq[:6], 0, vel=.7) + L(vq, B(V1), vel=.75) + L(PRE_Q, B(PRE), vel=.7) + L(square(HOOK_Q), B(CH1)) + L([(0, .5, 6, 0), (.5, .5, 5, 0), (1, .5, 6, 0), (1.5, .5, 1, 1), (2, 1, 2, 1), (3, 1, 1, 1), (4, .5, 6, 0), (4.5, .5, 5, 0), (5, 2, 3, 0)], B(BRK), vel=.7) + \
        L(square(HOOK_Q), B(CH2)) + L(square(HOOK_Q[:5]), B(OUT), vel=.65)
    m = L(vm[:7], 0, vel=.65) + L(vm, B(V1), vel=.75) + L(PRE_M, B(PRE), vel=.7) + L(square(HOOK_M), B(CH1)) + L([(8, .5, 5, 0), (8.5, .5, 6, 0), (9, .5, 1, 1), (9.5, .5, 2, 1), (10, 1, 3, 1), (11, 1, 1, 1), (12, 2.5, 2, 1)], B(BRK), vel=.7) + \
        L(square(HOOK_M), B(CH2)) + L([(8, .5, 5, 0), (8.5, .5, 2, 0), (9, 3, 1, 0)], B(OUT), vel=.65)
    s.put("qing", "lead_q", q_child(s, q), -19)
    s.put("mei", "lead_m", m_child(s, m), -16.5)

    s.put("he", "harm", m_child(s, L(square(HOOK_H), B(CH1), vel=.6) + L(square(HOOK_H), B(CH2), vel=.65), "h"), -27)
    ar = voiced(ch, cho, lambda b, du, r, h, nm: [(b + i * .25, .12, (sorted(h) + [sorted(h)[0] + 12])[(i * 3) % 5] + 12, .7 if i % 4 == 0 else .45) for i in range(16)])
    s.put("he", "chip", verb(pingpong(lp(s.play(ar, lambda m, d, v: synth(m, d, v, 1, 0, 0, 1, 3000, 1500, .05, .7, .002, .08, .15, .04), "ar", human=0), 5000), s.t(.75), .3, .25), .8, .15), -35)
    night(s, ch)
    s.warm(3, -1, -.5, -4)
    s.arc([(0, -1.5), (V1, -2.5), (PRE, -2.5), (CH1, 0), (BRK, -2.5), (CH2, .3), (OUT, -2)])
    s.bloom([(CH1, BRK), (CH2, OUT)], 4, 1.5, 0)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("pre", PRE), ("chorus", CH1), ("break", BRK), ("chorus2", CH2), ("outro", OUT)]
