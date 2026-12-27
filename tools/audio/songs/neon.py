"""neon《灯管》：合成器浪潮，B 小调，104 BPM，28 小节 65 秒。滚着走的十六分贝斯、关了门的军鼓混响、又长又直的锯齿主音。"""
from . import layers
from .engine import *
from .palette import *
from .theme import *

INTRO, V1, CH1, OUT = 0, 4, 10, 26
BARS = 28
KEY_NAME = "Bm"
VER = [["Bm(add9)"], ["Gadd9"], ["Em9"], ["F#"], ["Bm(add9)"], ["A/C#"]]
CHO = [["Gadd9"], ["A"], ["Bm7"], ["D/F#"], ["Gadd9"], ["A"], ["F#"], ["Bm7"]]
PLACE = {"zones": ["rink"], "scenes": ["arcade"], "instead_of": ["mus_disco", "mus_chip"]}
CQ = [(0, 1.5, 2, 1), (1.5, 1.5, 3, 1), (3, 1, 5, 1), (4, 2.5, 3, 1), (6.5, 1, 2, 1), (16, 1.5, 2, 1), (17.5, 1.5, 3, 1), (19, 1, 5, 1), (20, 2, 6, 1), (22, 1.5, 5, 1)]
CM = [(8, 1.5, 6, 0), (9.5, 1.5, 1, 1), (11, 1, 2, 1), (12, 3, 1, 1), (24, 1.5, 3, 1), (25.5, 2.5, 7, 0), (28, 3.5, 6, 0)]


def build():
    s = Song(104, BARS, name="neon", human=.0015)
    B = lambda b: b * 4
    ch = prog(VER[:2] * 2, 0) + prog(VER, B(V1)) + prog(CHO * 2, B(CH1)) + prog([["Bm(add9)"], ["Bm(add9)"]], B(OUT))
    cho = set(range(CH1, OUT))
    k, sn, hh, tm = [], [], [], []
    for b in range(2, OUT):
        o = B(b)
        if b == CH1 - 1:
            k += [(o, 1), (o + 1, 1)]
            tm += [(o + 2 + i * .25, .7 + .04 * i, 50 - (i // 2) * 3) for i in range(8)]
            continue
        k += [(o + i, 1) for i in range(4)] if b in cho else [(o, 1), (o + 2, .95), (o + 2.5, .6)]
        if b >= V1:
            sn += [(o + 1, 1), (o + 3, 1)]
        hh += [(o + i * .25, [.6, .3, .7, .3][i % 4]) for i in range(16)]
        if b % 8 == 1 and b in cho:
            tm += [(o + 3 + i * .25, .9, 50 - i * 3) for i in range(4)]
    s.kicks = [x for x, _ in k]
    s.put("drums", "kick", s.hits(k, kick(50, 200, .03, .2, .4, 2.2), "k", human=0), -16)
    ss = s.hits(sn, mix((snare(185, .16), 1), (fit(clap(.15), snare(185, .16)), .7)), "s", human=0)
    room = verb(ss, 2.2, 1, 9000, .004, only=True)                        # 门混响：大厅的尾巴，到点一刀切
    g = np.zeros(s.n)
    for bt, _ in sn:
        i = int(s.t(bt) * SR)
        g[i:i + n_of(.26)] = 1
    s.put("drums", "snare", mix((ss, 1), (room * uniform_filter1d(g, n_of(.01))[:, None], .75)), -22.5)
    s.put("drums", "hat", lp(s.hits(hh, lambda v, i: hat(.02, 7800, i % 3), "h", p=.1, human=0), 12000), -33)
    tms = s.buf()
    for bt, v, m in tm:
        n = n_of(.45)
        t = np.arange(n) / SR
        x = np.sin(TAU * np.cumsum(hz(m) * (1 + .6 * np.exp(-t / .04))) / SR) * np.exp(-t / .14)
        s.add(tms, s.t(bt), sat(st(x), 1.8), v, (m - 45) / 10)
    s.put("drums", "toms", verb(tms, 1.2, .3), -25)
    s.put("drums", "crash", verb(s.hits([(B(V1), .6), (B(CH1), 1), (B(CH1 + 8), .9), (B(OUT), .9)], lp(shot("drum_splash_hard"), 9500), "cr"), 2, .3), -33)

    bs = voiced(ch, range(OUT), lambda b, du, r, h, nm: [(b + i * .25, .2, (r + 12 if r < 31 else r) + (12 if i % 4 == 2 else 0), .9 if i % 4 == 0 else .7) for i in range(int(du * 4))]) + [(B(OUT), 7, 35, .9)]
    x = s.play(bs, lambda m, d, v: synth(m, d, v, 2, 9, .25, 0, 260, 1900, .09, 1.5, .003, .15, .55, .04, 4, .5), "b", human=0)
    x = s.sweep(x, [(0, 500), (B(V1), 1200), (B(CH1) - 1, 2500), (B(CH1), 6000), (B(OUT), 6000), (B(BARS), 400)])
    s.put("base", "bass", s.duck(phone(sat(norm(x), 1.8)), .5, .14), -18.5)
    pd = voiced(ch, range(BARS), lambda b, du, r, h, nm: [(b, du * .99, m, .7) for m in h] + [(b, du * .99, r + 24 if r < 33 else r + 12, .6)])
    pad = s.play(pd, lambda m, d, v: synth(m, d, v, 7, 20, 1, 0, 900, 1800, 1.0, .8, .06, .6, .8, .5), "pad", human=0)
    s.put("base", "pad", s.duck(verb(chorus(hp(pad, 200), .003, .5, .6), 2.4, .3), .35, .2), -23.5)
    ar = voiced(ch, set(range(V1, OUT)), lambda b, du, r, h, nm: [(b + i * .25, .15, (sorted(h) + [sorted(h)[0] + 12, sorted(h)[1] + 12])[[0, 2, 3, 4, 5, 4, 3, 2][i % 8]] + 12, .7 if i % 4 == 0 else .5) for i in range(int(du * 4))])
    a = s.play(ar, lambda m, d, v: synth(m, d, v, 2, 8, .5, 1, 900, 3500, .08, 1.2, .002, .12, .2, .06), "ar", human=0)
    gt = [(b + k * .5, .3, m, .6 if k % 2 else .45) for b, du, _, h, _ in ch if V1 <= int(b // 4) < OUT for k in range(int(du * 2)) for m in sorted(h)[1:]]
    s.put("base", "strum", s.duck(verb(width(chorus(font(s.notes(gt, "gt"), s.n, 0, 27)), 1.3), 1.4, .2), .3, .14), -27)     # 反拍上一把闷着扫的清音吉他
    s.put("he", "arp", s.duck(verb(pingpong(hp(a, 400), s.t(.75), .45, .4), 1.8, .25), .35, .16), -28)
    q = L([(0, 1.5, 6, 0), (1.5, 1.5, 7, 0), (3, 1, 2, 1), (4, 3, 6, 0), (8, 1.5, 1, 1), (9.5, 1.5, 7, 0), (11, 1, 6, 0)], B(V1), vel=.65) + L(CQ, B(CH1)) + L(CQ, B(CH1 + 8))
    m = L([(12, 3.5, 7, 0), (16, 1.5, 6, 0), (17.5, 1.5, 7, 0), (19, 1, 2, 1), (20, 2.5, 3, 1)], B(V1), vel=.65) + L(CM, B(CH1)) + L(CM, B(CH1 + 8)) + L([(0, .5, 3, 0), (.5, .5, 5, 0), (1, 5, 6, 0)], B(OUT), vel=.6)
    ld = lambda seq, key, sd: verb(pingpong(comp(peak(hp(mono_line(s.notes(seq, key), s.n, .06, 5, 16, .7, 0, 1500, 3200, .4, .8, .008, .15, (5.4, 18, .3), s=.9, seed=sd), 230), 2800, .8, 2), -20, 3, .006, .1), s.t(.75), .42, .28), 2.4, .3)
    gq = verb(pingpong(comp(peak(hp(chorus(font(s.notes(q, "q", leg=.98), s.n, 0, 27)), 200), 2800, .8, 2), -20, 3, .006, .1), s.t(.75), .4, .24), 2.2, .26)
    s.put("qing", "q", norm(gq) + .35 * norm(ld(q, "q", 81)), -22)
    s.put("mei", "m", .7 * norm(ld(m, "m", 82)) + .7 * norm(m_young(s, m)), -22)
    layers.arp(s, ch, (0, 9), -30)                            # 远处一层钟琴，合成器的骨架上多一点亮
    s.warm(2.5, -.5, 0, -3)
    s.arc([(0, -2.5), (V1, -2), (CH1, 0), (OUT, -1.5)])
    s.bloom([(CH1, OUT)], 4, 3, 2)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("outro", OUT)]
