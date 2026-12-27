"""title《同岁》：未来贝斯味的流行，80 BPM（鼓按 160 的碎拍走），20 小节 60 秒，无缝循环。

一架钢琴和一声「啊」先把钩子说完，攒四小节，整面墙的锯齿和弦掀开来。"""
from . import layers
from .engine import *
from .theme import *

A, BLD, DROP, POST = 0, 4, 8, 16
BARS = 20
P1 = [["Gmaj9"], ["A13sus"], ["F#m11"], ["Bm9"]]
P2 = [["Em9"], ["A13sus"], ["Bm9", "Gmaj9"], ["D6/9"]]
PD = [["Gmaj9"], ["A13sus"], ["F#m11"], ["Bm9"], ["Em9"], ["F#7#5"], ["Bm9", "Gmaj9"], ["Bb6/9", "C9"]]


def build():
    s = Song(80, BARS, tail=5, name="title", human=.004)
    B = lambda b: b * 4
    ch = prog(P1, 0) + prog(P2, B(BLD)) + prog(PD, B(DROP)) + prog([["Gmaj9"], ["D/F#"], ["Em9"], ["A9sus4"]], B(POST))

    # ---- 鼓 ----
    k, sn, hh, oh, cl, tk = [], [], [], [], [], []
    for b in range(BARS):
        o = B(b)
        if b < BLD:
            tk += [(o + 1, .5), (o + 3, .6)] if b >= 2 else []
        elif b < DROP:
            if b < DROP - 1:
                k += [(o, .8), (o + 2.5, .6)] if b < DROP - 2 else [(o + i, .7) for i in range(4)]
                tk += [(o + 1, .8), (o + 3, .9)]
                hh += [(o + i * .5, .5 if i % 2 else .35) for i in range(8)]
                if b == DROP - 2:
                    sn += [(o + i * .5, .3 + .03 * i) for i in range(8)]
            else:
                sn += [(o + i * .25, .5 + .03 * i) for i in range(8)] + [(o + 2 + i * .125, .72 + .02 * i) for i in range(8)]
                hh += [(o + i * .25, .5) for i in range(12)]
        elif b < POST:
            v = b % 2
            k += [(o, 1), (o + .75, .75), (o + 2.25, .9), (o + 2.75, .6)] if not v else [(o, 1), (o + 1.5, .8), (o + 2.25, .9), (o + 3.5, .7)]
            sn += [(o + 1, 1), (o + 3, 1)]
            cl += [(o + 1, 1), (o + 3, 1)]
            hh += [(o + i * .25, .7 if i % 2 == 0 else .4) for i in range(16)]
            hh += [(o + 1.75 + i * .0833, .35 + .08 * i) for i in range(3)] if not v else [(o + 3.5 + i * .0625, .3 + .05 * i) for i in range(8)]
            oh += [(o + .5, .6), (o + 2.5, .7)]
            if b in (DROP + 3, POST - 1):
                sn += [(o + 3.25, .5), (o + 3.5, .7), (o + 3.625, .5), (o + 3.75, .9)]
        else:
            k += [(o, .75), (o + 2.25, .6)] if b < BARS - 1 else [(o, .7)]
            tk += [(o + 1, .8), (o + 3, .8)]
            hh += [(o + i * .25, .4 if i % 2 == 0 else .22) for i in range(16)] if b < BARS - 1 else []
    s.kicks = sorted(x for x, _ in k)
    kd = kick(44, 200, .032, .26, .4, 2.0)
    s.put("drums", "kick", s.hits(k, kd, "k", human=0), -19)
    sd = snare(188, .15)
    s.put("drums", "snare", verb(s.hits(sn, lambda v, i: sd if v > .8 else hp(sd, 120 + 400 * (1 - v)), "s"), .9, .22, 9000, .01), -21)
    s.put("drums", "clap", verb(s.hits(cl, clap(.17), "c", late=.004), 1.2, .28), -24)
    s.put("drums", "snap", verb(s.hits(tk, shot("perc_snap"), "t", late=.008), 1.1, .3), -29)
    s.put("drums", "hat", lp(s.hits(hh, lambda v, i: hat(.018 + .01 * v, 8500, i % 5), "h", p=.15), 13000), -33)
    s.put("drums", "open", lp(s.hits(oh, hat(.09, 7500, 9), "o", p=-.2), 12000), -34)
    cr = s.hits([(B(DROP), 1), (B(DROP + 4), .6), (B(POST), .7)], lp(shot("drum_splash_hard"), 10000), "cr")
    im = s.hits([(B(DROP), 1), (B(POST), .5)], lp(shot("misc_cineboom")[:n_of(3)], 400), "im")
    s.put("drums", "crash", verb(cr, 2.0, .3), -32)
    s.put("drums", "boom", hp(im, 45), -31)
    f = s.buf()
    s.add(f, s.t(B(DROP - 2)), riser(s.t(7), 400, 10000, 2, tone=50))
    s.put("drums", "riser", f, -29)

    # ---- 低音 ----
    bs, b8 = [], []
    for i, (b, du, r, h, nm) in enumerate(ch):
        bar = int(b // 4)
        r2 = r + 12 if r < 33 else r
        if DROP <= bar < POST:
            pt = [(0, .7, 0), (.75, 1.4, 0), (2.25, .45, 0), (2.75, 1.2, 0)] if du == 4 else [(0, .7, 0), (.75, .5, 0), (1.5, .45, 0)]
            b8 += [(b + a, d, r + iv if r > 32 else r + iv, .95) for a, d, iv in pt]
        elif bar >= BLD:
            bs += [(b, du * .95 if bar != DROP - 1 else 2.6, r2, .7)]
        elif bar >= 2:
            bs += [(b, du * .95, r2, .5)]
    x = mono_line(s.notes([(a, d, m + 12, v) for a, d, m, v in b8], "808", human=0), s.n, .06, 1, 0, 0, 0, 260, 900, .09, .8, .003, .08, (5, 0, 1), sub=1.2, s=.85)
    x = sat(x / np.abs(x).max(), 2.4)
    mid = s.play([(a, d, m + 12, v) for a, d, m, v in b8], lambda m, d, v: synth(m, d, v, 5, 14, .7, 0, 500, 1500, .12, 1.1, .004, .3, .5, .06), "mb", human=0)
    x = peak(x / np.abs(x).max(), 130, .8, 3) + .5 * hp(mid, 180) / np.abs(mid).max()
    s.put("base", "bass", s.duck(phone(shelf(lp(x, 5000), 70, -3.5, high=False)), .75, .16), -18.5)
    y = mono_line(s.notes(bs, "sub", human=0), s.n, .08, 2, 5, 0, 0, 300, 500, .3, .7, .02, .2, (5, 0, 1), s=.9)
    s.put("base", "sub", s.duck(sat(y / np.abs(y).max(), 1.8), .4, .2), -23)

    # ---- 钢琴（前奏、攒劲、收尾）----
    pn = []
    for b, du, r, h, nm in ch:
        bar = int(b // 4)
        if DROP <= bar < POST:
            continue
        v = .45 if bar < BLD else .58
        pn += [(b, du * .98, r + 12, v)] + [(b + .02 * j, du * .5, m, v) for j, m in enumerate(h)]
        if du == 4:
            pn += [(b + 1.5 + .012 * j, 1.0, m, v * .75) for j, m in enumerate(h[1:])] + [(b + 2.5 + .012 * j, 1.4, m, v * .85) for j, m in enumerate(h)]
            pn += [(b + 3.5, .5, h[-1] + 12, v * .6)]
    p = font(s.notes(pn, "pn", human=.007), s.n, 8, 0)
    p = lp(peak(hp(p, 120), 300, .8, -3), 7500)
    s.put("base", "piano", s.duck(verb(p, 2.2, .3, 6000), .2, .2), -22)

    # ---- 掀开来的那面墙：锯齿和弦按切分一下一下打 ----
    stab = []
    for i, (b, du, r, h, nm) in enumerate(ch):
        bar = int(b // 4)
        if not DROP <= bar < POST:
            continue
        pt = ([(0, .68), (.75, .6), (1.5, .45), (2.0, .2), (2.25, .45), (2.75, .7), (3.5, .45)] if bar % 2 == 0 else
              [(0, .68), (.75, .7), (1.5, .3), (1.833, .3), (2.167, .3), (2.5, .45), (3, .45), (3.5, .45)])
        for a, d in pt:
            if a < du:
                for j, m in enumerate(h):
                    stab += [(b + a, d, m, .85), (b + a, d, m + 12, .7 if j < 3 else .5)]
                stab += [(b + a, d, r + 24 if r < 33 else r + 12, .8)]
    w = s.play(stab, lambda m, d, v: synth(m, d, v, 7, 22, 1, 0, 1500, 6500, .34, .7, .012, .5, .75, .06, 2, 0, .05, .03), "w", human=0)
    w = shelf(peak(peak(hp(w, 170), 420, .8, -4), 1000, .7, -3), 6500, 0)
    w = s.duck(verb(width(w, 1.25), 1.5, .22), .8, .24)
    s.put("base", "wall", w, -27.5)
    # 墙不能全是锯齿：真弦乐长长地垫着，钢琴和清音电吉他跟着切分一起敲
    drop_ch = [c for c in ch if DROP <= int(c[0] // 4) < POST]
    st_ = font(s.notes([(b, du, m + o, .75) for b, du, _, h, _ in drop_ch for m in h for o in (0, 12)], "st", human=0), s.n, 0, 48)
    hit = [(b + a, d, m, .75) for b, du, _, h, _ in drop_ch for a, d in ((0, .7), (.75, .6), (1.5, .5), (2.25, .45), (2.75, .7), (3.5, .45)) if a < du for m in h]
    s.put("base", "strings", s.duck(verb(hp(st_, 200), 1.8, .25), .4, .22), -27)
    s.put("base", "keys", s.duck(verb(hp(font(s.notes(hit, "ky"), s.n, 0, 0), 160), 1.2, .16), .4, .2), -19)
    s.put("base", "gtr", s.duck(verb(width(chorus(font(s.notes(hit, "gt"), s.n, 0, 27)), 1.3), 1.2, .16), .3, .2), -25)
    pad = s.play([(b, du * .99, m, .6) for b, du, r, h, _ in ch for m in h], lambda m, d, v: synth(m, d, v, 6, 16, 1, 0, 700, 500, 1.5, .7, .3, .5, .85, .8), "pad", human=0)
    pad = s.sweep(hp(pad, 220), [(0, 900), (B(BLD), 1200), (B(DROP) - 1, 6000), (B(DROP), 1500), (B(POST), 3000), (B(BARS), 900)])
    s.put("base", "pad", s.duck(verb(pad, 2.8, .4), .5, .3), -28)

    # ---- 主旋律：青是一颗一颗的拨弦钟，梅是切片人声。掀开以后两个叠着锯齿一起唱 ----
    q = L(HOOK_Q[:5], 0, vel=.7) + L(HOOK_Q[5:], B(BLD) - 16, vel=.75) + L(HOOK_Q, B(DROP)) + L(HOOK_Q[:5], B(POST), vel=.6)
    m = L(HOOK_M[:5], 0, vel=.7) + L([(8, .5, 6, 0), (8.5, .5, 1, 1), (9, .75, 2, 1), (10, .5, 3, 1), (10.5, 1, 2, 1), (11.5, 2.75, 1, 1)], B(BLD), vel=.75) + \
        L(HOOK_M, B(DROP)) + L([(8, .5, 2, 1), (8.5, .5, 1, 1), (9, 1.25, 6, 0), (10.5, 1, 3, 0), (11.5, 3, 5, 0)], B(POST), vel=.6)
    qn, mn = s.notes(q, "q", leg=.98), s.notes(m, "m")
    drop = lambda N: [x for x in N if s.t(B(DROP)) - .1 <= x[0] < s.t(B(POST)) - .1]
    a1 = s.play(q, _bell, "q")
    a2 = mono_line(drop(qn), s.n, .035, 5, 14, .8, 0, 2200, 4200, .3, .9, .004, .1, (5.5, 12, .3), s=.8, seed=3)
    lq = a1 / np.abs(a1).max() + .62 * a2 / np.abs(a2).max()
    lq = comp(peak(hp(lq, 230), 2800, .8, 2), -20, 3, .004, .1)
    s.put("qing", "lead_q", verb(pingpong(pan(lq, -.1), s.t(.75), .4, .25), 2.0, .25), -18.5)
    v1 = vox_line(mn, ["ua", "a", "a", "o", "a"], s.n, .055, (5.6, 24, .26), .06, .015, .12, 11, 3, 10)
    v2 = mono_line(drop(mn), s.n, .05, 5, 15, .9, 0, 2000, 3800, .3, .9, .006, .1, (5.5, 14, .3), s=.8, seed=4)
    lm = v1 / np.abs(v1).max() + .5 * v2 / np.abs(v2).max()
    lm = comp(peak(peak(hp(lm, 240), 3000, .8, 2.5), 520, .8, -1.5), -20, 3, .005, .1)
    s.put("mei", "lead_m", verb(pingpong(pan(lm, .1), s.t(.75), .4, .25), 2.2, .28), -15.5)

    # ---- 和声、切片、星星点点 ----
    hv = vox_line(s.notes(L(HOOK_H, B(DROP), vel=.6), "he"), ["o", "a", "a", "o"], s.n, .05, (5.4, 16, .3), .06, .02, .12, 12, 5, 16)
    s.put("he", "harm", verb(width(hp(hv, 260), 1.7), 2.2, .35), -26)
    arp = []
    for b, du, r, h, _ in ch:
        bar = int(b // 4)
        if DROP <= bar < POST or bar >= BLD + 2 and bar < DROP - 1:
            up = [m + 12 for m in h] + [h[1] + 24, h[2] + 12]
            arp += [(b + i * .25, .2, up[(i * 5) % len(up)], .7 if i % 4 == 0 else .45) for i in range(int(du * 4))]
    ar = s.play(arp, lambda mm, d, v: synth(mm, d, v, 2, 8, .5, 1, 900, 3500, .06, 1.0, .002, .12, .1, .08), "arp", human=0)
    s.put("he", "arp", s.duck(verb(pingpong(hp(ar, 500), s.t(.75), .4, .35), 2, .3), .5, .2), -32)
    r1 = rev(fm(74, 1.0, .8) + fm(78, 1.0, .8) + fm(81, 1.0, .8), 1.4)
    f = s.buf()
    for b in (BLD, DROP, POST):
        s.add(f, s.t(B(b)) - 1.4, r1)
    s.put("he", "suck", f, -30)
    layers.arp(s, ch, (0, 9), -29.5)
    s.arc([(0, 0), (BLD, -.5), (DROP, .5), (POST, -.5)])
    s.bloom([(DROP, POST)], 5, 3, 3)
    return s


def _bell(m, d, v):
    x = np.array(fm(m, max(d, .35), v, 2.0, 1.1, .3, 1.3, .3, .12))
    y = fm(m + 12, .3, v, 3.0, .8, .12, .5, .1, .1)
    k = min(len(x), len(y))
    x[:k] += .35 * y[:k]
    return x


def loop(s, x):
    n = n_of(s.bars * 4 * 60 / s.bpm)
    y = x[:n].copy()
    y[:len(x) - n] += x[n:]
    return y


def finish(s, target=-12.0):
    """循环：尾巴折回开头，连放两遍过母带，取第二遍，接口就没有缝。"""
    x = loop(s, sum(s.stems.values()))
    return master(np.concatenate([x, x]), target)[len(x):]


SECTIONS = [("intro", A), ("build", BLD), ("drop", DROP), ("post", POST)]
