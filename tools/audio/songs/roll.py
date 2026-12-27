"""roll《等开奖》：B 小调，140 BPM 对半拍，12 小节 20.6 秒无缝循环。钩子的头三个音一遍遍地问，没人答。"""
from . import layers
from .engine import *
from .palette import *
from .theme import *
from .title import finish  # noqa: F401  循环的收尾是同一套

BARS = 12
W = [["Bm"], ["Bm"], ["G"], ["G"], ["Em"], ["Em"], ["F#"], ["F#"], ["Bm"], ["G"], ["Em"], ["F#"]]


def build():
    s = Song(140, BARS, tail=3, name="roll", human=.003)
    B = lambda b: b * 4
    ch = prog(W, 0)
    piz, st8, sub, cho = [], [], [], []
    pat = [0, 2, 1, 2, 3, 2, 1, 2]
    for b, du, r, h, nm in ch:
        bar, up = int(b // 4), sorted(h)
        r = r + 12 if r < 33 else r
        piz += [(b + i * .5, .3, up[pat[i]], .8 if i % 4 == 0 else .5) for i in range(8)]
        if bar >= 4:
            piz += [(b + i * .5 + .25, .2, up[pat[(i + 3) % 8]] + 12, .35) for i in range(8)]
        cho += [(b, du * .98, m, .45 + .03 * bar) for m in up[1:]]
        sub += [(b, 1.2, r, 1), (b + 1.5, .9, r, .7)] + ([(b + 2.75, 1.0, r, .85)] if bar >= 4 else [])
    s.put("base", "pizz", verb(hp(mix((font(s.notes(piz, "pz"), s.n, 0, 45), 1), (font(s.notes(oct(s_seq(piz), 0), "hr"), s.n, 0, 46), .4)), 180), 1.6, .25), -23)
    tr = font(s.notes([(b, du * .99, m, .6) for b, du, r, h, _ in ch for m in (r + 12, r + 24, sorted(h)[1])], "tr"), s.n, 40, 44)
    s.put("base", "trem", verb(s.sweep(tr, [(0, 900), (B(8), 3500), (B(BARS), 900), (B(BARS) + 8, 900)]), 2.0, .3), -28)
    gr = s.play([(b, du * .98, r + 12, .8) for b, du, r, h, _ in ch], lambda m, d, v: synth(m, d, v, 5, 20, .8, 0, 160, 500, .8, 1.4, .02, .5, .8, .1, 4), "gr", human=0)
    s.put("base", "growl", s.sweep(gr, [(0, 300), (B(10), 1800), (B(BARS), 300), (B(BARS) + 8, 300)]), -22)
    s.put("base", "strings", verb(hp(font(s.notes(cho, "ch", human=0), s.n, 0, 48), 160), 2.2, .3), -30)
    x = mono_line(s.notes([(a, d, m + 12, v) for a, d, m, v in sub], "808", human=0), s.n, .05, 1, 0, 0, 0, 100, 200, .05, .7, .002, .1, (5, 0, 1), sub=2.0, s=.8)
    x = sat(norm(x), 3.0)
    s.put("base", "808", shelf(lp(x, 4000), 120, -4, high=False), -20)

    k, sn, hh, tick = [], [], [], []
    for b in range(BARS):
        o = B(b)
        tick += [(o + i, .9 if i % 2 == 0 else .6) for i in range(4)]
        if b >= 4:
            k += [(o, 1), (o + 1.5, .7), (o + 2.75, .85)]
            sn += [(o + 2, 1)]
            hh += [(o + i * .5, .7 if i % 2 == 0 else .5) for i in range(8)] + ([(o + 3 + i * .125, .3 + .05 * i) for i in range(8)] if b % 2 else [(o + 1.5 + i / 6, .4 + .05 * i) for i in range(3)])
        if b == BARS - 1:
            sn += [(o + 3 + i * .125, .35 + .06 * i) for i in range(8)]
    s.put("drums", "tick", verb(s.hits(tick, lambda v, i: hat(.012, 5200, i % 2 + 20), "tick", human=0), .8, .2), -33)
    s.put("drums", "kick", s.hits(k, kick(46, 200, .028, .15, .4, 2.0), "k", human=0), -21)
    s.put("drums", "clap", verb(s.hits(sn, lambda v, i: mix((clap(.18), 1), (fit(shot("perc_snap"), clap(.18)), .8)), "s", human=0), 1.1, .25), -20)
    s.put("drums", "hat", lp(s.hits(hh, lambda v, i: hat(.016 + .01 * v, 8800, i % 4), "h", human=0, p=.12), 12500), -38)
    f = s.buf()
    s.add(f, s.t(B(8)), riser(s.t(16), 300, 8000, 5, tone=47))
    s.put("drums", "riser", f, -28)

    ask = [(b, L([(0, .5, a, 0), (.5, .5, c, o1), (1, 2, e, o2)], B(b), vel=.75)) for b, a, c, o1, e, o2 in
           ((1, 3, 5, 0, 6, 0), (3, 3, 5, 0, 6, 0), (5, 5, 6, 0, 1, 1), (7, 5, 6, 0, 2, 1), (9, 6, 1, 1, 2, 1), (11, 6, 1, 1, 2, 1))]
    q = sum((x for i, (_, x) in enumerate(ask) if i % 2 == 0), [])
    m = sum((x for i, (_, x) in enumerate(ask) if i % 2), [])
    lead = lambda seq, key: mix((font(s.notes(seq, key), s.n, 8, 0), 1), (font(oct(s.notes(seq, key), 1), s.n, 0, 9), .4), (font(s.notes(seq, key), s.n, 0, 60), .4))
    s.put("qing", "ask_q", verb(pingpong(pan(lead(q, "q"), -.2), s.t(.75), .4, .3), 2.2, .35), -17)
    s.put("mei", "ask_m", verb(pingpong(pan(lead(m, "m"), .2), s.t(.75), .4, .3), 2.2, .35), -20)
    layers.arp(s, ch, (0, 9), -33, .25)
    return s


def s_seq(seq):
    return [(a, d, m + 12, v * .6) for a, d, m, v in seq]


SECTIONS = [("loop", 0)]
