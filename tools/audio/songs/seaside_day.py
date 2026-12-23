"""seaside_day《海边那班车》：大太阳底下的城市流行，118 BPM，32 小节 65 秒。勾弦贝斯、铜管、康加鼓，跟《压马路》一个白天一个晚上。"""
from .engine import *
from .palette import *
from .theme import *

INTRO, V1, CH1, OUT = 0, 4, 12, 28
BARS = 32
CHO = [["Dmaj9"], ["D/F#"], ["Gmaj9"], ["A13sus"], ["Dmaj9"], ["Am9", "D13"], ["Gmaj9"], ["Gm6", "A13sus"]]
VER = [["Gmaj9"], ["F#m11"], ["Em9"], ["A13"]]
PLACE = {"scenes": ["seaside", "park"]}
# 自己的一段旋律：一上来就在高处，往下荡
CQ = [(0, 1.5, 3, 1), (1.5, .5, 2, 1), (2, .5, 1, 1), (2.5, 1.5, 6, 0), (4.5, .5, 5, 0), (5, .5, 6, 0), (5.5, 1.5, 1, 1),
      (16, 1.5, 3, 1), (17.5, .5, 2, 1), (18, .5, 1, 1), (18.5, 1.5, 5, 1), (20.5, .5, 3, 1), (21, .5, 2, 1), (21.5, 1.5, 1, 1)]
CM = [(8, 1.5, 2, 1), (9.5, .5, 1, 1), (10, .5, 6, 0), (10.5, 1.5, 5, 0), (12.5, .5, 3, 0), (13, .5, 5, 0), (13.5, 1.5, 6, 0),
      (24, .5, 6, 0), (24.5, .5, 1, 1), (25, .5, 2, 1), (25.5, 1, 3, 1), (26.5, .75, 2, 1), (28, .5, 1, 1), (28.5, .5, 2, 1), (29, 2, 1, 1)]
VQ = [(.5, .5, 6, 0), (1, .5, 6, 0), (1.5, 1, 5, 0), (2.5, .5, 3, 0), (3, 1.5, 5, 0), (16.5, .5, 6, 0), (17, .5, 6, 0), (17.5, 1, 1, 1), (18.5, .5, 6, 0), (19, 1.5, 5, 0)]
VM = [(8.5, .5, 5, 0), (9, .5, 5, 0), (9.5, 1, 3, 0), (10.5, .5, 2, 0), (11, 2, 3, 0), (24.5, .5, 5, 0), (25, .5, 6, 0), (25.5, 1, 1, 1), (26.5, .5, 2, 1), (27, 1.5, 6, 0), (29, .5, 5, 0), (29.5, .5, 6, 0), (30, .75, 5, 0)]


def build():
    s = Song(118, BARS, swing=.08, name="seaside", human=.003)
    B = lambda b: b * 4
    ch = prog(CHO[:4], 0) + prog(VER * 2, B(V1)) + prog(CHO * 2, B(CH1)) + prog([["Gmaj9"], ["A13sus"], ["D6/9"], ["D6/9"]], B(OUT))
    cho = set(range(CH1, OUT))
    k, sn, hh, oh, cg, tb = [], [], [], [], [], []
    for b in range(BARS - 2):
        o = B(b)
        cg += [(o + x, v, t) for x, v, t in ((0, .5, 0), (.75, .6, 1), (1.5, .8, 1), (2, .4, 0), (2.75, .6, 1), (3, .7, 0), (3.5, .8, 1), (3.75, .5, 1))]
        if b < 2:
            continue
        if b == CH1 - 1:
            k += [(o, 1), (o + 1, .8), (o + 2, .9)]
            sn += [(o + 1, .9), (o + 2, .5), (o + 2.25, .6), (o + 2.5, .8), (o + 2.75, .95)]
            continue
        k += [(o + i, 1 if i % 2 == 0 else .9) for i in range(4)] + [(o + 2.75, .5)]
        sn += [(o + 1, .95), (o + 3, 1)] + ([(o + 3.5, .5), (o + 3.75, .7)] if b % 4 == 3 else [])
        hh += [(o + i * .25, [.6, .3, 0, .35][i % 4]) for i in range(16) if i % 4 != 2]
        oh += [(o + i + .5, .8 if b in cho else .5) for i in range(4)]
        if b in cho:
            tb += [(o + i * .25, .7 if i % 4 == 2 else .4) for i in range(16)]
    s.kicks = [x for x, _ in k]
    kd = kick(52, 165, .03, .17, .3, 1.7)
    s.put("drums", "kick", s.hits(k, kd * .8 + fit(shot("bd_haus"), kd) * .4, "k", human=0), -19.5)
    s.put("drums", "snare", verb(s.hits(sn, lambda v, i: mix((snare(205, .11), 1), (fit(clap(.12), snare(205, .11)), .6)), "s", late=.004), .8, .18), -20.5)
    s.put("drums", "hat", lp(s.hits(hh, lambda v, i: hat(.022, 7800, i % 5), "h", p=.18), 12000), -34)
    s.put("drums", "open", lp(s.hits(oh, hat(.1, 7200, 9), "o", p=-.15), 11500), -33)
    s.put("drums", "tamb", s.hits(tb, lambda v, i: shaker(.035, i % 6), "t", p=-.35), -37)
    s.put("drums", "conga", verb(pan(font(s.notes([(a, .2, (64, 63)[t], v) for a, v, t in cg], "cg"), s.n, 128, 8), .35), .8, .15), -29)
    s.put("drums", "crash", verb(s.hits([(B(V1), .7), (B(CH1), 1), (B(CH1 + 8), .9), (B(OUT), .8)], lp(shot("drum_splash_hard"), 9500), "cr"), 1.4, .2), -34)

    bs = []
    for i, (b, du, r, h, nm) in enumerate(ch):
        nx = ch[i + 1][2] if i + 1 < len(ch) else r
        bar = int(b // 4)
        r2 = r + 12 if r < 30 else r
        if bar >= OUT + 2:
            bs += [(b, 5, r2, .9)] if bar == OUT + 2 else []
        elif du == 4:
            bs += [(b, .4, r2, 1), (b + .5, .2, r2 + 12, .8), (b + 1.25, .2, r2, .7), (b + 1.5, .2, r2 + 12, .85), (b + 2, .4, r2 + 7, .9), (b + 2.5, .2, r2 + 12, .8), (b + 3, .3, r2 + (9 if "maj" in nm else 10), .8), (b + 3.5, .2, r2 + 12, .8), (b + 3.75, .2, nx + (12 if nx < 30 else 0) + (1 if nx < r else -1), .7)]
        else:
            bs += [(b, .4, r2, 1), (b + .5, .2, r2 + 12, .8), (b + 1, .3, r2 + 7, .8), (b + 1.5, .3, r2 + 12, .8)]
    s.put("base", "bass", s.duck(bass(s, bs, pop=.9, prog=36, drive=1.6), .25, .1), -19)
    s.put("base", "ep", s.duck(verb(ep(s, voiced(ch, range(BARS), lambda b, du, r, h, nm: sum((strum(h, b + a, d, v, gap=.008) for a, d, v in ([(0, .4, .8), (.75, .4, .6), (1.5, .8, .75), (2.75, .3, .6), (3.5, .4, .7)] if b < B(OUT + 2) else [(0, 5, .8)] if b < B(OUT + 3) else []) if a < du), [])), bright=1.6), 1.1, .15), .25, .14), -24)
    gt = voiced(ch, set(range(2, OUT + 2)), lambda b, du, r, h, nm: sum((strum([m + 12 for m in sorted(h)[-3:]], b + a, d, v, gap=.006) for a, d, v in ((0, .1, .5), (.25, .1, .7), (.75, .16, .85), (1.25, .1, .6), (1.5, .16, .8), (2.25, .1, .6), (2.5, .16, .85), (2.75, .08, .4), (3.25, .16, .8), (3.75, .1, .6)) if a < du), []))
    g = comp(hp(font(s.notes(gt, "g"), s.n, 8, 28) + .5 * font(s.notes(gt, "g"), s.n, 0, 27), 450), -22, 4, .003, .08)
    s.put("base", "guitar", verb(pan(st(peak(g, 2500, .9, 2).mean(1)), -.55), .8, .12), -28.5)
    br = voiced(ch, cho, lambda b, du, r, h, nm: sum(([(b + a, d, m, v) for m in sorted(h)[1:]] + [(b + a, d, sorted(h)[0] + 12, v)] for a, d, v in (((3, .2, .8), (3.5, .35, 1)) if int(b // 4) % 2 else ((1.5, .2, .7),)) if a < du), []))
    s.put("base", "brass", verb(width(hp(mix((font(s.notes(br, "br"), s.n, 0, 61), 1), (s.play(br, lambda m, d, v: synth(m, d, v, 5, 12, .8, 0, 900, 4000, .12, .8, .01, .3, .6, .08), "br"), .4)), 220), 1.2), 1.2, .2), -24)
    sg = voiced(ch, cho, lambda b, du, r, h, nm: [(b, du * .98, max(h) + 12, .6), (b, du * .98, sorted(h)[1] + 12, .5)])
    s.put("base", "strings", s.duck(verb(width(hp(font(s.notes(sg, "sg", human=0), s.n, 0, 48), 380), 1.3), 1.8, .3), .3, .18), -28)
    q = L(CQ[:7], 0, vel=.6) + L(VQ, B(V1), vel=.7) + L(CQ, B(CH1)) + L(CQ, B(CH1 + 8)) + L(HOOK_Q[:5], B(OUT), vel=.65)
    m = L(CM[:7], 0, vel=.6) + L(VM, B(V1), vel=.7) + L(CM, B(CH1)) + L(CM, B(CH1 + 8)) + L([(8, .5, 2, 1), (8.5, .5, 1, 1), (9, 4, 1, 1)], B(OUT), vel=.65)
    s.put("qing", "q", q_young(s, q), -18.5)
    N = s.notes(m, "m")
    fl = font(N, s.n, 0, 73, vib=(5.2, 14, .3))
    s.put("mei", "m", .8 * norm(m_young(s, m)) + .6 * norm(verb(pan(hp(fl, 300), .12), 1.5, .2)), -18.5)
    s.put("he", "harm", verb(width(hp(vox_line(s.notes([(b, d, mm - (3 if (mm - 62) % 12 in (2, 7, 11) else 4 if (mm - 62) % 12 in (4, 9) else 5), v * .7) for b, d, mm, v in L(CQ + CM, B(CH1 + 8))], "h"), ["a", "o"], s.n, .05, (5.4, 16, .3), .06, .02, .12, 71, 4, 14), 260), 1.6), 1.8, .3), -27)
    s.arc([(0, -2), (V1, -2.5), (CH1, 0), (OUT, -1.5)])
    s.bloom([(CH1, OUT)], 4.5, 3.5, 3)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("outro", OUT)]
