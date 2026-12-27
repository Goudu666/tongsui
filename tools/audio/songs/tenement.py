"""tenement《一间屋》：lo-fi，76 BPM，20 小节 63 秒。旧电钢、软鼓、口琴，屋子小，灯是暖的。整套里只有这一首是 lo-fi。"""
from . import layers
from .engine import *
from .palette import *
from .theme import *

INTRO, V1, CH1, OUT = 0, 2, 10, 18
BARS = 20
A1 = [["Em9"], ["A13sus"], ["Dmaj9"], ["Bm9"]]
B1 = [["Gmaj9"], ["A13sus"], ["F#m11"], ["Bm9"], ["Em9"], ["A13"], ["D6/9"], ["D6/9"]]
PLACE = {"scenes": ["rental", "yard"]}
VQ = [(.5, .5, 5, 0), (1, .5, 6, 0), (1.5, 1.5, 5, 0), (3.5, .5, 3, 0), (4, 2, 2, 0), (16.5, .5, 5, 0), (17, .5, 6, 0), (17.5, 1.5, 1, 1), (19.5, .5, 6, 0), (20, 2, 5, 0)]
VM = [(8.5, .5, 3, 0), (9, .5, 5, 0), (9.5, 1.5, 3, 0), (11.5, .5, 2, 0), (12, 2.5, 6, -1), (24.5, .5, 6, 0), (25, .5, 5, 0), (25.5, 1.5, 3, 0), (27.5, .5, 2, 0), (28, 2.5, 3, 0)]


def build():
    s = Song(76, BARS, swing=.2, name="tenement", human=.006)
    B = lambda b: b * 4
    ch = prog([["Gmaj9"], ["A13sus"]], 0) + prog(A1 * 2, B(V1)) + prog(B1, B(CH1)) + prog([["D6/9"], ["D6/9"]], B(OUT))
    k, sn, hh, gh = [], [], [], []
    for b in range(V1, OUT):
        o = B(b)
        if b == CH1 - 1:
            k += [(o, 1), (o + 1.75, .7)]
            sn += [(o + 1, .9)]
            continue
        k += [(o, 1), (o + 1.75, .7), (o + 2.5, .85)]
        sn += [(o + 1, .9), (o + 3, 1)]
        gh += [(o + 1.75, .4), (o + 2.25, .4)]
        hh += [(o + i * .5, .6 if i % 2 == 0 else .4) for i in range(8)] + [(o + 2.75, .35)]
    s.kicks = [x for x, _ in k]
    s.put("drums", "kick", s.hits(k, lp(kick(50, 130, .03, .17, .1, 1.5), 3500), "k", human=0), -20)
    s.put("drums", "snare", verb(s.hits(sn, lp(mix((snare(185, .1), 1), (fit(shot("perc_snap"), snare(185, .1)), .4)), 7500), "s", late=.018), .7, .15), -21)
    s.put("drums", "ghost", s.hits(gh, lp(snare(190, .05), 3000), "g", late=.01), -34)
    s.put("drums", "hat", lp(s.hits(hh, lambda v, i: hat(.02, 7000, i % 5), "h", late=.006, p=.15), 9500), -32.5)
    bs = [(b, 1.6, r + (12 if r < 30 else 0), .9) for b, du, r, h, _ in ch if b < B(OUT)] + [(b + 1.75, .5, r + (12 if r < 30 else 0), .6) for b, du, r, h, _ in ch if b < B(OUT)] + [(b + 2.5, 1.2, r + (19 if r < 30 else 7 if r < 36 else -5), .75) for b, du, r, h, _ in ch if b < B(OUT)] + [(B(OUT), 6, 38, .8)]
    s.put("base", "bass", s.duck(bass(s, bs, pop=0, prog=32, drive=1.5, late=.008), .16, .2), -19.5)
    e = ep(s, voiced(ch, range(BARS), lambda b, du, r, h, nm: strum(h, b, 3.4, .72, gap=.02) + strum(h[2:], b + 2.5, 1, .45) if b < B(OUT) else (strum(h + [74], b, 7, .65, gap=.05) if b == B(OUT) else [])), late=.012)
    t = np.arange(s.n)                                                       # 旧磁带：慢的晃加一点快的抖
    w = t - (np.sin(TAU * .55 * t / SR) * 8 / (TAU * .55) + np.sin(TAU * 6.3 * t / SR) * 2 / (TAU * 6.3)) / 1200 * np.log(2) * SR
    e = np.stack([np.interp(w, t, e[:, c]) for c in (0, 1)], 1)
    s.put("base", "ep", s.duck(verb(lp(sat(norm(e), 1.3), 6500), 1.3, .18), .2, .24), -20)
    s.put("base", "nylon", verb(pan(hp(font(s.notes(voiced(ch, set(range(CH1, OUT)), lambda b, du, r, h, nm: [(b + a, .8, sorted(h)[j] + (12 if j < 2 else 0), .55) for a, j in ((.5, 1), (1.25, 2), (2, 3), (2.75, 0), (3.5, 2))]), "ny"), s.n, 0, 24), 200), -.35), 1.2, .2), -26)
    nz = lp(hp(rng("vinyl").standard_normal((s.n, 2)), 500), 5000) * .15
    g = rng("crackle")
    for i in g.integers(0, s.n - 200, int(s.n / SR * 7)):
        nz[i:i + 60] += g.normal(0, 1, (1, 2)) * np.exp(-np.arange(60) / 9)[:, None] * g.random() * 3
    s.put("base", "vinyl", nz, -50)
    pad = s.play(voiced(ch, range(BARS), lambda b, du, r, h, nm: [(b, du * .99, m, .6) for m in h]), lambda m, d, v: synth(m, d, v, 5, 14, 1, 0, 700, 300, 1.2, .7, .3, .5, .9, .6), "pad", human=0)
    s.put("base", "pad", s.duck(verb(hp(pad, 230), 2, .3), .22, .24), -29)
    q = L(VQ, B(V1), vel=.65) + L(HOOK_Q, B(CH1), vel=.75) + L([(1, 1, 3, 0), (2, 1, 5, 0), (3, 4, 6, 0)], B(OUT), vel=.5)
    m = L(VM, B(V1), vel=.65) + L(HOOK_M, B(CH1), vel=.75)
    s.put("qing", "q", q_middle(s, q), -18.5)
    N = s.notes(m, "m", late=.012)
    hm = mix((lp(font([(a, d, mm, v, *((-1.0,) if d > .9 else ())) for a, d, mm, v in N], s.n, 0, 22, slide_t=.08, vib=(5.2, 12, .35)), 5000), 1), (vox_line(N, ["u", "o"], s.n, .06, (5, 14, .3), .12, .03, .12, 101, 3, 9), .5))
    s.put("mei", "m", verb(pan(hp(hm, 260), .12), 1.6, .25), -19)
    s.put("he", "bell", verb(font(s.notes(voiced(ch, set(range(CH1, OUT)), lambda b, du, r, h, nm: [(b + 1.5, 1, sorted(h)[3] + 12, .45), (b + 3.25, .7, sorted(h)[1] + 12, .4)]), "v"), s.n, 0, 11), 1.8, .3), -29)
    layers.arp(s, ch, (0, 46), -30)
    s.warm(1, -1, 1.5)
    s.arc([(0, -1), (V1, -2), (CH1, .2), (OUT, -1.5)])
    s.bloom([(CH1, OUT)], 3, 3, 3)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("outro", OUT)]
