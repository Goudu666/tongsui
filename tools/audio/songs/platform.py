"""platform《站台》：液态鼓打贝斯，172 BPM，48 小节 67 秒。鼓跑得飞快，旋律慢慢走：车快开了，话还没说完。"""
from .engine import *
from .palette import *
from .theme import *

INTRO, CH1, BRK, CH2, OUT = 0, 8, 24, 28, 44
BARS = 48
KEY_NAME = "Bm"
A1 = [["Gmaj9"], ["Gmaj9"], ["A13sus"], ["A13sus"], ["Bm9"], ["Bm9"], ["F#m11"], ["F#m11"]]
A2 = [["Em9"], ["Em9"], ["F#m11"], ["F#m11"], ["Gmaj9"], ["Gmaj9"], ["A13sus"], ["A13sus"]]
PLACE = {"scenes": ["station"]}


def slow(seq):
    """鼓打贝斯里旋律按一半的速度唱。"""
    return [(b * 2, d * 2, x, o) for b, d, x, o in seq]


def build():
    s = Song(172, BARS, name="platform", human=.002)
    B = lambda b: b * 4
    ch = prog(A1, 0) + prog(A1 + A2, B(CH1)) + prog(A2[:4], B(BRK)) + prog(A1 + A2[:5] + [["A"]] + A2[6:], B(CH2)) + prog([["Gmaj9"], ["A13sus"], ["Bm9"], ["Bm9"]], B(OUT))
    run = set(range(CH1, BRK)) | set(range(CH2, OUT))
    k, sn, gh, hh, rd = [], [], [], [], []
    for b in range(BARS - 2):
        o = B(b)
        if 4 <= b < CH1:
            hh += [(o + i * .5, .5 if i % 2 else .35) for i in range(8)]
            if b == CH1 - 1:
                sn += [(o + i * .25, .3 + .04 * i) for i in range(14)]
            continue
        if b not in run:
            hh += [(o + i * .5, .35) for i in range(8)] if b < OUT else []
            continue
        v = b % 2
        k += [(o, 1), (o + 2.5, .95)] if not v else [(o, 1), (o + 1.75, .6), (o + 2.5, .95)]
        sn += [(o + 1, 1), (o + 3, 1)]
        gh += [(o + 1.75, .5), (o + 2.25, .55), (o + 3.75, .5)] if not v else [(o + .75, .4), (o + 2.25, .55), (o + 3.5, .4)]
        hh += [(o + i * .25, [.75, .3, .6, .35][i % 4]) for i in range(16)]
        rd += [(o + i * .5, .5 if i % 2 == 0 else .3) for i in range(8)]
        if b % 8 == 7:
            sn += [(o + 3.25, .5), (o + 3.5, .7), (o + 3.75, .85)]
    s.kicks = [x for x, _ in k]
    s.put("drums", "kick", s.hits(k, kick(54, 220, .022, .12, .5, 2.2), "k", human=0), -19.5)
    s.put("drums", "snare", verb(s.hits(sn, lambda v, i: mix((snare(215, .1), 1), (fit(shot("drum_snare_hard"), snare(215, .1)), .7)), "s"), .7, .16), -18.5)
    s.put("drums", "ghost", s.hits(gh, lambda v, i: hp(shot("drum_snare_soft"), 250), "g"), -29)
    s.put("drums", "hat", lp(s.hits(hh, lambda v, i: hat(.014 + .012 * v, 8200, i % 5), "h", p=.15), 12000), -31)
    s.put("drums", "ride", hp(lp(s.hits(rd, lambda v, i: shot("drum_cymbal_soft"), "rd", p=-.25), 10000), 3000), -36)
    s.put("drums", "crash", verb(s.hits([(B(CH1), 1), (B(CH1 + 8), .7), (B(CH2), 1), (B(CH2 + 8), .7), (B(OUT), .9)], lp(shot("drum_splash_hard"), 9500), "cr"), 2, .3), -32)
    f = s.buf()
    s.add(f, s.t(B(4)), riser(s.t(15), 300, 8000, 95)), s.add(f, s.t(B(BRK)), riser(s.t(15), 300, 9000, 96))
    s.put("drums", "riser", f, -31)

    bs = voiced(ch, run, lambda b, du, r, h, nm: [(b, 1.4, r + (12 if r < 30 else 0), 1), (b + 1.75, .6, r + (12 if r < 30 else 0), .8), (b + 2.5, 1.3, r + (12 if r < 30 else 0) + (7 if int(b // 4) % 2 and r < 35 else 0), .9)]) + [(B(b), 3.8, r + (12 if r < 30 else 0), .7) for b, r in ((BRK, 28), (BRK + 1, 28), (BRK + 2, 30), (BRK + 3, 30), (OUT, 31), (OUT + 1, 33))] + [(B(OUT + 2), 6, 35, .8)]
    N = s.notes(bs, "b", human=0)
    sub = mono_line(N, s.n, .05, 1, 0, 0, 0, 160, 200, .1, .7, .005, .08, (5, 0, 1), s=.95)
    ree = mono_line(oct(N, 1), s.n, .05, 4, 28, .8, 0, 380, 700, .3, .9, .01, .1, (5, 0, 1), s=.9, seed=97)        # 失谐的锯齿慢慢拍，reese
    x = mix((lp(sub, 260), 1), (hp(ree, 160), .55))
    x = sat(x, 1.8)
    s.put("base", "bass", s.duck(peak(x, 115, .8, 3), .5, .09), -18.5)
    pn = voiced(ch, set(range(BARS - 1)), lambda b, du, r, h, nm: ([(b, 1.8, r + 12, .55)] + strum(h, b, 1.4, .62, gap=.02) + strum(h[1:], b + 1.5, .9, .5) + strum([m + 12 for m in h[-2:]], b + 2.5, 1.2, .5)) if b < B(OUT + 2) else strum([r + 12] + h, b, 7, .6, gap=.06))
    p = peak(hp(font(s.notes(pn, "pn", human=.006), s.n, 8, 0), 160), 350, .8, -3)
    s.put("base", "piano", s.duck(verb(p, 2.2, .3), .2, .1), -21)
    pad = s.play(voiced(ch, range(BARS), lambda b, du, r, h, nm: [(b, du * .99, m, .6) for m in h] + [(b, du * .99, max(h) + 12, .4)]), lambda m, d, v: synth(m, d, v, 7, 18, 1, 0, 900, 600, 1.2, .7, .15, .5, .9, .6), "pad", human=0)
    s.put("base", "pad", s.duck(verb(hp(pad, 230), 3.0, .45), .35, .12), -25)
    stg = font(s.notes(voiced(ch, set(range(CH2, OUT)), lambda b, du, r, h, nm: [(b, du * .99, max(h) + 12, .6), (b, du * .99, sorted(h)[1] + 12, .5)]), "st", human=0), s.n, 0, 49)
    s.put("base", "strings", verb(width(hp(stg, 350), 1.3), 2.6, .4), -26)
    q = L(slow(HOOK_Q[:5]), 0, vel=.6) + L(slow(HOOK_Q), B(CH1), vel=.8) + L([(0, 1, 3, 0), (1, 1, 5, 0), (2, 5, 6, 0)], B(BRK), vel=.6) + L(slow(HOOK2_Q), B(CH2), vel=.85)
    m = L(slow(HOOK_M[:5])[0:5], 0, vel=.6) + L(slow(HOOK_M), B(CH1), vel=.8) + L([(8, 1, 6, 0), (9, 1, 1, 1), (10, 5, 2, 1)], B(BRK), vel=.65) + L(slow(HOOK2_M), B(CH2), vel=.85) + L([(1, 1, 1, 0), (2, 1, 2, 0), (3, 8, 3, 0)], B(OUT), vel=.55)
    s.put("qing", "q", .8 * norm(q_teen(s, q)) + .6 * norm(verb(pan(font(s.notes(q, "qp"), s.n, 8, 0), -.1), 2.2, .3)), -18.5)
    s.put("mei", "m", m_teen(s, m), -18)
    hv = vox_line(s.notes(L(slow(HOOK_H), B(CH2), vel=.6), "h"), ["u", "o"], s.n, .08, (5.2, 14, .4), .14, .06, .3, 98, 5, 14)
    s.put("he", "harm", verb(width(hp(hv, 280), 1.7), 3, .45), -26)
    s.arc([(0, -1.5), (CH1, 0), (BRK, -2), (CH2, .3), (OUT, -1.5)])
    s.bloom([(CH1, BRK), (CH2, OUT)], 4, 3, 2)
    return s


SECTIONS = [("intro", INTRO), ("chorus", CH1), ("break", BRK), ("chorus2", CH2), ("outro", OUT)]
