"""teen《车棚后面》：两步车库（2-step），132 BPM，48 小节。底鼓跳着走，合成人声轻轻的，是现在十几岁的人会循环的那种歌。"""
from .engine import *
from .palette import *
from .theme import *

INTRO, V1, PRE, CH1, BRK, CH2, OUT = 0, 4, 12, 16, 32, 36, 44
BARS = 48
CHO = [["Gmaj9"], ["A13sus"], ["F#m11"], ["Bm9"], ["Em9"], ["A13sus"], ["D6/9"], ["D6/9"]]
VER = [["Bm9"], ["Gmaj9"], ["Em9"], ["A9sus4"]]


def build():
    s = Song(132, BARS, swing=.26, name="teen", human=.003)
    B = lambda b: b * 4
    ch = (prog(VER, 0) + prog(VER * 2, B(V1)) + prog([["Gmaj9"], ["F#m11"], ["Em9"], ["A9sus4"]], B(PRE)) + prog(CHO * 2, B(CH1)) +
          prog(VER, B(BRK)) + prog(CHO, B(CH2)) + prog([["Gmaj9"], ["A13sus"], ["D6/9"], ["D6/9"]], B(OUT)))
    cho = set(range(CH1, CH1 + 16)) | set(range(CH2, CH2 + 8))

    k, sn, gh, hh, oh, rim = [], [], [], [], [], []
    for b in range(2, OUT + 2):
        o = B(b)
        if b < V1:
            hh += [(o + i * .25, [.7, .3, .6, .4][i % 4]) for i in range(16)]
            continue
        if PRE <= b < CH1:
            rim += [(o + 1, .7), (o + 3, .8)]
            hh += [(o + i * .5, .5) for i in range(8 if b < CH1 - 1 else 6)]
            if b == CH1 - 1:
                sn += [(o + i * .25, .3 + .05 * i) for i in range(12)]
            continue
        k += [(o, 1), (o + 2.5, .9)] + ([(o + 1.75, .6)] if b % 2 else [(o + 3.75, .5)] if b in cho else [])
        sn += [(o + 1, .95), (o + 3, 1)]
        gh += [(o + 1.75, .5), (o + 2.25, .4)] if b % 2 == 0 else [(o + .75, .35), (o + 2.25, .5), (o + 3.75, .5)]
        hh += [(o + i * .25, v) for i, v in enumerate([.3, .35, .8, .3, .25, .4, .8, .35, .3, .35, .8, .3, .25, .4, .8, .45])]
        if b in cho:
            oh += [(o + .5, .7), (o + 2.5, .6)]
            rim += [(o + 1.25, .5), (o + 2, .5), (o + 3.5, .6)]
        if b in (V1 + 7, CH1 + 7, CH1 + 15, CH2 + 7):
            sn += [(o + 3.5, .7), (o + 3.75, .85)]
    s.kicks = [x for x, _ in k]
    s.put("drums", "kick", s.hits(k, kick(52, 190, .026, .15, .35, 1.9), "k", human=0), -19)
    s.put("drums", "snare", verb(s.hits(sn, lambda v, i: mix((clap(.1, 1700, i % 3), 1), (fit(hp(snare(230, .08), 150), clap(.1, 1700, 0)), .9)), "s"), .7, .18), -19.5)
    s.put("drums", "ghost", s.hits(gh, lp(snare(250, .05), 5000), "g"), -33)
    s.put("drums", "rim", verb(s.hits(rim, lambda v, i: shot("elec_wood", 10), "r", p=.3), .5, .1), -33)
    s.put("drums", "hat", lp(s.hits(hh, lambda v, i: hat(.016 + .014 * v, 8200, i % 5), "h", p=.15), 12500), -30.5)
    s.put("drums", "open", lp(s.hits(oh, hat(.08, 7600, 9), "o", p=-.2), 12000), -34)
    s.put("drums", "crash", verb(s.hits([(B(CH1), 1), (B(CH1 + 8), .7), (B(CH2), 1), (B(OUT), .7)], lp(shot("drum_splash_hard"), 9500), "cr"), 1.6, .25), -34)
    f = s.buf()
    s.add(f, s.t(B(CH1) - 9), riser(s.t(8), 500, 8000, 12)), s.add(f, s.t(B(CH2) - 4), riser(s.t(4), 800, 9000, 13))
    s.put("drums", "riser", f, -34)

    bs = []
    for i, (b, du, r, h, nm) in enumerate(ch):
        bar = int(b // 4)
        r = r + 12 if r < 31 else r
        nx = ch[i + 1][2] if i + 1 < len(ch) else r
        nx = nx + 12 if nx < 31 else nx
        if bar < V1 or bar >= OUT + 2 or PRE <= bar < CH1:
            if bar >= 2:
                bs += [(b, 2.8 if bar == CH1 - 1 else 3.6, r, .8)]
            continue
        bs += [(b, .7, r, 1), (b + 1.5, .3, r, .75), (b + 2.5, .45, r, .9), (b + 3.25, .2, r + 12, .7), (b + 3.75, .22, nx + (1 if nx < r else -1), .7)]
    N = s.notes(bs, "b", human=0)
    sub = mono_line(N, s.n, .04, 1, 0, 0, 0, 180, 500, .1, .8, .004, .07, (5, 0, 1), sub=0, s=.85)
    org = mono_line(oct(N, 1), s.n, .03, 2, 6, .3, 1, 300, 1400, .09, 1.3, .003, .06, (5, 0, 1), s=.5, seed=8)
    x = sat(mix((lp(sub, 300), 1), (org, .65)), 2.0)
    grit = lp(hp(np.tanh(8 * norm(x)), 300), 1500)
    x = x + grit * db(loud(x) - 9 - loud(grit))
    s.put("base", "bass", s.duck(st(peak(x, 115, .8, 3).mean(1)), .45, .1), -19)

    def keys(b, du, r, h, nm):
        bar = int(b // 4)
        if bar >= OUT + 2:
            return strum(h, b, 6, .7) if bar == OUT + 2 else []
        if bar < V1 or PRE <= bar < CH1:
            return strum(h, b, 3.7, .6)
        pat = [(.5, .3, .8), (1.25, .3, .6), (2.25, .3, .75), (3.0, .2, .5), (3.5, .4, .8)] if bar in cho else [(0, .9, .65), (1.5, .4, .5), (2.75, .8, .6)]
        return sum((strum(h, b + a, d, v, gap=.006) for a, d, v in pat), [])
    s.put("base", "ep", s.duck(verb(ep(s, voiced(ch, range(BARS), keys), bright=1.6), 1.3, .2), .3, .14), -23.5)
    ga = voiced(ch, range(BARS), lambda b, du, r, h, nm: [(b + i * .5, .7, (sorted(h) + [sorted(h)[1] + 12])[[0, 2, 4, 3, 1, 3, 4, 2][i]] + (12 if i % 2 else 0), .7 if i % 3 == 0 else .5) for i in range(8)] if int(b // 4) < OUT + 2 else [])
    g = chorus(font(s.notes(ga, "ga"), s.n, 0, 27), .0022, .8, .6)
    s.put("base", "guitar", verb(pingpong(pan(hp(g, 260), .4), s.t(.75), .35, .2), 1.6, .22), -26.5)
    pad = s.play(voiced(ch, cho | set(range(0, V1)) | set(range(PRE, CH1)), lambda b, du, r, h, nm: [(b, du * .98, m, .6) for m in h] + [(b, du * .98, max(h) + 12, .4)]), lambda m, d, v: synth(m, d, v, 7, 20, 1, 0, 900, 900, 1, .7, .08, .5, .85, .5), "pad", human=0)
    s.put("base", "pad", s.duck(verb(hp(pad, 260), 2.4, .35), .45, .2), -28)

    vq = [(.5, .5, 6, 0), (1, .5, 6, 0), (1.5, .5, 5, 0), (2, 1.25, 6, 0), (3.5, .5, 3, 0), (4, 1.5, 5, 0),
          (16.5, .5, 6, 0), (17, .5, 6, 0), (17.5, .5, 5, 0), (18, 1.25, 6, 0), (19.5, .5, 1, 1), (20, 1.5, 6, 0), (21.5, .5, 5, 0), (22, 1, 3, 0)]
    vm = [(8.5, .5, 1, 1), (9, .5, 1, 1), (9.5, .5, 6, 0), (10, 1.25, 1, 1), (11.5, .5, 6, 0), (12, 2, 5, 0),
          (24.5, .5, 5, 0), (25, .5, 6, 0), (25.5, .5, 1, 1), (26, 1.25, 6, 0), (27.5, .5, 5, 0), (28, 2, 2, 0), (30, .5, 3, 0), (30.5, .5, 5, 0), (31, .75, 6, 0)]
    pq = [(0, .5, 3, 0), (.5, .5, 5, 0), (1, 1, 6, 0), (2, 1.5, 5, 0), (8, .5, 5, 0), (8.5, .5, 6, 0), (9, 1, 1, 1), (10, 1.5, 6, 0)]
    pm = [(4, .5, 3, 0), (4.5, .5, 5, 0), (5, 1, 6, 0), (6, 1.5, 3, 0), (12, .5, 6, 0), (12.5, .5, 1, 1), (13, 1.75, 2, 1)]
    q = L(HOOK_Q[:5], 0, vel=.6) + L(vq, B(V1), vel=.7) + L(pq, B(PRE), vel=.7) + L(HOOK_Q, B(CH1)) + L(HOOK2_Q, B(CH1 + 8)) + L(vq[:6], B(BRK), vel=.6) + L(HOOK_Q, B(CH2)) + L(HOOK_Q[:5], B(OUT), vel=.6)
    m = L(HOOK_M[:5], 0, vel=.6) + L(vm, B(V1), vel=.7) + L(pm, B(PRE), vel=.7) + L(HOOK_M, B(CH1)) + L(HOOK2_M, B(CH1 + 8)) + L(vm[:6], B(BRK), vel=.6) + L(HOOK_M, B(CH2)) + L([(8, .5, 2, 1), (8.5, .5, 1, 1), (9, 1.25, 6, 0), (10.5, 3, 5, 0)], B(OUT), vel=.6)
    s.put("qing", "lead_q", q_teen(s, q), -19)
    s.put("mei", "lead_m", m_teen(s, m), -19)

    hv = vox_line(s.notes(L(HOOK_H, B(CH1), vel=.6) + L(HOOK_H, B(CH1 + 8), vel=.6) + L(HOOK_H, B(CH2), vel=.65), "he"), ["u", "o", "u", "a"], s.n, .05, (5.4, 14, .3), .12, .03, .15, 51, 4, 14)
    s.put("he", "harm", verb(width(hp(hv, 280), 1.7), 2.2, .35), -26.5)
    cp = voiced(ch, cho, lambda b, du, r, h, nm: [(b + a, .18, sorted(h)[j] + 12, v) for a, j, v in ((.75, 2, .7), (1.25, 3, .6), (2.0, 1, .7), (2.75, 3, .6), (3.25, 2, .7))])
    cv = vox_line(s.notes(cp, "cp"), ["a", "o", "e", "a"], s.n, .0, (5, 0, 1), .05, .006, .05, 52, 2, 8)
    s.put("he", "chop", verb(pingpong(width(hp(cv, 350), 1.5), s.t(.75), .45, .35), 1.6, .25), -29)
    night(s, ch, -27, step=.5)
    s.warm(2.5, -1.5, 1, -3.5)
    s.arc([(0, -2), (V1, -2.8), (PRE, -2), (CH1, 0), (BRK, -3), (CH2, .4), (OUT, -2)])
    s.bloom([(CH1, BRK), (CH2, OUT)], 3.5, 3, 2.5)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("pre", PRE), ("chorus", CH1), ("break", BRK), ("chorus2", CH2), ("outro", OUT)]
