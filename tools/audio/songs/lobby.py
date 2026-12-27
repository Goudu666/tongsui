"""lobby《旋转门》：法式浩室，122 BPM，36 小节 71 秒。一段四小节的迪斯科从滤波器后头慢慢放出来，底鼓一下，整首歌跟着吸一口气。"""
from . import layers
from .engine import *
from .palette import *
from .theme import *

INTRO, V1, CH1, BRK, CH2, OUT = 0, 4, 12, 20, 24, 32
BARS = 36
LOOP = [["Gmaj9"], ["D/F#"], ["Em9"], ["A13sus"]]
PLACE = {"scenes": ["store", "hotel"], "instead_of": ["mus_store", "mus_hotel"]}


def build():
    s = Song(122, BARS, swing=.1, name="lobby", human=.002)
    B = lambda b: b * 4
    ch = prog(LOOP * 8, 0) + prog([["Gmaj9"], ["A13sus"], ["D6/9"], ["D6/9"]], B(OUT))
    cho = set(range(CH1, BRK)) | set(range(CH2, OUT))
    on = set(range(2, OUT + 2)) - set(range(BRK, CH2))
    k, cl, hh, oh, sh, rm = [], [], [], [], [], []
    for b in range(OUT + 2):
        o = B(b)
        if b in on and b not in (CH1 - 1,):
            k += [(o + i, 1) for i in range(4)]
        elif b == CH1 - 1:
            k += [(o, 1), (o + 1, 1), (o + 2, 1)]
        if b in on and b >= V1:
            cl += [(o + 1, 1), (o + 3, 1)]
            oh += [(o + i + .5, .85) for i in range(4)]
        if b >= BRK and b < CH2:
            rm += [(o + 1, .6), (o + 3, .7)]
            if b == CH2 - 1:
                cl += [(o + i * .25, .3 + .05 * i) for i in range(12)]
        sh += [(o + i * .25, [.8, .4, .6, .45][i % 4]) for i in range(16)]
        if b in cho:
            hh += [(o + i * .25, .5) for i in range(16) if i % 4 in (1, 3)]
    s.kicks = [x for x, _ in k]
    kd = kick(51, 210, .028, .2, .45, 2.2)
    s.put("drums", "kick", s.hits(k, kd * .85 + fit(shot("bd_haus"), kd) * .4, "k", human=0), -14.5)
    s.put("drums", "clap", verb(s.hits(cl, lambda v, i: mix((clap(.14, 1500, i % 3), 1), (fit(snare(210, .09), clap(.14, 1500, 0)), .5)), "c"), .9, .2), -18.5)
    s.put("drums", "open", lp(s.hits(oh, hat(.12, 7000, 9), "o"), 12000), -33)
    s.put("drums", "hat", lp(s.hits(hh, lambda v, i: hat(.018, 8200, i % 4), "h", p=.2), 12000), -36)
    s.put("drums", "shaker", s.hits(sh, lambda v, i: shaker(.04, i % 6), "sh", p=-.3), -33)
    s.put("drums", "snap", verb(s.hits(rm, shot("perc_snap"), "r"), 1.2, .3), -31)
    s.put("drums", "crash", verb(s.hits([(B(V1), .7), (B(CH1), 1), (B(CH2), 1), (B(OUT), .8)], lp(shot("drum_splash_hard"), 9500), "cr"), 1.8, .25), -33)
    f = s.buf()
    s.add(f, s.t(B(CH2) - 8), riser(s.t(7), 400, 9000, 91))
    s.put("drums", "riser", f, -32)

    bs = []
    for i, (b, du, r, h, nm) in enumerate(ch):
        bar = int(b // 4)
        r2 = r + 12 if r < 30 else r
        if bar in on and bar >= V1 and bar < OUT + 2:
            bs += [(b, .3, r2, .95), (b + .75, .2, r2, .7), (b + 1.25, .2, r2 + 12, .8), (b + 1.75, .4, r2, .85), (b + 2.5, .2, r2 + 12, .8), (b + 2.75, .2, r2 + 10 if "maj" not in nm else r2 + 9, .7), (b + 3.25, .3, r2 + 7, .8), (b + 3.75, .2, r2 + 12, .7)]
        elif bar == OUT + 2:
            bs += [(b, 5, r2, .8)]
    s.put("base", "bass", s.duck(bass(s, bs, pop=.6, drive=2.0), .5, .16), -18.5)

    # 「采样」：弦乐、电钢、吉他先压成一段旧唱片，再从滤波器后头放出来
    sg = voiced(ch, range(OUT + 2), lambda b, du, r, h, nm: [(b + a, d, m + 12, v) for m in sorted(h)[1:] for a, d, v in ((0, 1.4, .8), (1.75, .5, .7), (2.5, 1.3, .8))])
    ek = voiced(ch, range(OUT + 3), lambda b, du, r, h, nm: sum((strum(h, b + a, d, v, gap=.004) for a, d, v in ((0, .4, .9), (.75, .4, .7), (1.75, .4, .85), (2.5, .3, .7), (3.25, .5, .8))), []) if b < B(OUT + 2) else strum(h, b, 5, .8))
    gt = voiced(ch, range(OUT + 2), lambda b, du, r, h, nm: sum((strum([m + 12 for m in sorted(h)[-3:]], b + a, .1, v, gap=.005) for a, v in ((.25, .6), (.5, .8), (1, .5), (1.25, .7), (1.5, .8), (2.25, .6), (2.75, .8), (3, .5), (3.5, .8), (3.75, .6))), []))
    smp = mix((font(s.notes(sg, "sg"), s.n, 0, 48), 1), (ep(s, ek, bright=1.5), .9), (pan(hp(font(s.notes(gt, "gt"), s.n, 8, 28), 400), .4), .5))
    smp = sat(comp(norm(hp(smp, 200)), -18, 4, .005, .1), 2.0)
    smp = s.sweep(smp, [(0, 350), (B(V1), 900), (B(CH1) - 1, 3500), (B(CH1), 9000), (B(BRK), 9000), (B(BRK) + 1, 700), (B(CH2) - 1, 7000), (B(CH2), 10000), (B(OUT), 9000), (B(BARS), 1500)], q=1.3)
    s.put("base", "loop", s.duck(verb(width(smp, 1.2), 1.0, .12), .7, .26), -22.5)
    pad = s.play(voiced(ch, cho | set(range(BRK, CH2)), lambda b, du, r, h, nm: [(b, du * .98, m, .6) for m in h]), lambda m, d, v: synth(m, d, v, 7, 20, 1, 0, 1000, 1500, .8, .7, .04, .5, .8, .3), "pad", human=0)
    s.put("base", "pad", s.duck(verb(hp(pad, 240), 2, .3), .7, .28), -27)

    # 两小节一句的切片人声，反反复复；第二遍换成那段钩子
    cq = [(0, .4, 6, 0), (.75, .4, 6, 0), (1.5, .9, 1, 1), (2.75, .4, 6, 0), (3.5, .9, 5, 0)]
    cm = [(8, .4, 5, 0), (8.75, .4, 5, 0), (9.5, .9, 6, 0), (10.75, .4, 5, 0), (11.5, 1.4, 3, 0), (13.5, .4, 2, 0), (14, .4, 3, 0), (14.5, 1, 5, 0)]
    q = L(cq, B(V1), vel=.7) + L(cq, B(V1 + 4), vel=.7) + L(cq, B(CH1)) + L(cq, B(CH1 + 4)) + L(cq, B(BRK), vel=.6) + L(HOOK_Q, B(CH2)) + L(cq, B(OUT), vel=.6)
    m = L(cm, B(V1), vel=.7) + L(cm, B(V1 + 4), vel=.7) + L(cm, B(CH1)) + L(cm, B(CH1 + 4)) + L(cm[:5], B(BRK), vel=.6) + L(HOOK_M[:5] + [(24, .5, 6, 0), (24.5, .5, 1, 1), (25, .75, 2, 1), (26, .5, 3, 1), (26.5, 1, 2, 1), (27.5, 2.5, 6, 0)], B(CH2)) + L([(8, 4, 6, 0)], B(OUT), vel=.6)
    talk = lambda seq, key, vs, sd: verb(pingpong(comp(hp(mix((vox_line(s.notes(seq, key), vs, s.n, .03, (5.4, 12, .3), .04, .008, .07, sd, 4, 12), 1), (mono_line(s.notes(seq, key), s.n, .02, 3, 9, .5, 0, 900, 3000, .12, 2.0, .004, .07, (5, 0, 1), s=.6, seed=sd), .5)), 250), -20, 3, .004, .1), s.t(.75), .4, .25), 1.5, .2)
    s.put("qing", "q", pan(talk(q, "q", ["a", "e", "a", "o"], 92), -.12), -21.3)
    s.put("mei", "m", pan(talk(m, "m", ["o", "a", "ua", "e"], 93), .12), -18.3)
    layers.tails(s, ch, q + m, (0, 9), -26.5)
    s.warm(2, -1, 0, -3)
    s.arc([(0, -2.5), (V1, -2), (CH1, 0), (BRK, -2.5), (CH2, .3), (OUT, -1.5)], stems=("drums", "base", "he"))
    s.bloom([(CH1, BRK), (CH2, OUT)], 3, 3, 2)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("break", BRK), ("chorus2", CH2), ("outro", OUT)]
