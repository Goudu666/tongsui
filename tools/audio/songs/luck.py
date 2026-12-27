"""luck / rich《投了个好胎》：豪华陷阱嘻哈，140 BPM（对半拍）。前 8 小节是 roll 的「等开奖」，中间一拍全静，然后「中了」。

小样是两段连着的（build()）；进游戏时「等」是 roll.py（循环），「中了」是 rich.py（build(short=True)，副歌一遍，放完自然收住）。"""
from .engine import *
from .theme import *

WAIT, WIN, END = 0, 8, 24
W = [["Bm"], ["Bm"], ["G"], ["G"], ["Em"], ["Em"], ["F#"], ["F#"]]
R1 = [["Gmaj9"], ["A13sus"], ["F#m11"], ["Bm9"], ["Em9"], ["A13"], ["Bm9", "Gmaj9"], ["D6/9"]]
R2 = [["Gmaj9"], ["A13sus"], ["F#m11"], ["Bm9"], ["Em9"], ["F#7#5"], ["Bm9", "Gmaj9"], ["Bb6/9", "C9"]]


def build(short=False):
    END = 16 if short else 24
    BARS = END + 4
    s = Song(140, BARS, tail=1.0, name="demo", human=.003)
    B = lambda b: b * 4
    cw = prog(W, 0)
    cr_ = prog(R1, B(WIN)) + ([] if short else prog(R2, B(WIN + 8))) + prog([["Gmaj9"], ["A13"], ["D6/9"], ["D6/9"]], B(END))

    # ---- 等：拨弦十六分、秒针、心跳、合唱往上顶 ----
    piz, st8, cho, sub = [], [], [], []
    pat = [0, 2, 1, 2, 3, 2, 1, 2]
    for b, du, r, h, nm in cw:
        bar = int(b // 4)
        up = sorted(h)
        for i in range(8):
            piz += [(b + i * .5, .3, up[pat[i]], (.8 if i % 4 == 0 else .5) + bar * .02)]
            if bar >= 4:
                piz += [(b + i * .5 + .25, .2, up[pat[(i + 3) % 8]] + 12, .3)]
        if bar >= 2:
            cho += [(b, du * .98, m, .4 + bar * .05) for m in up[1:]]
        sub += [(b, .6, r + 12 if r < 33 else r, .9), (b + 1.5, .5, r + 12 if r < 33 else r, .6)]
    cut = s.t(B(WIN) - 1)                  # 最后一拍全静
    pz = font(s.notes(piz, "pz"), s.n, 0, 45)
    hp_ = font(s.notes([(a, .3, m + 12, v * .6) for a, _, m, v in piz], "hr"), s.n, 0, 46)
    w1 = verb(hp(pz / np.abs(pz).max() + .4 * hp_ / np.abs(hp_).max(), 180), 1.6, .25)
    s.put("base", "pizz", _gate(w1, cut), -23)
    tr = font(s.notes([(b, du * .99, m, .5 + int(b // 4) * .05) for b, du, r, h, _ in cw for m in (r + 12, r + 24, sorted(h)[1])], "tr"), s.n, 40, 44)
    s.put("base", "trem", _gate(verb(s.sweep(tr, [(0, 500), (B(WIN) - 1, 5000), (B(BARS), 5000)]), 2.0, .3), cut), -21)
    gr = s.play([(b, du * .98, r + 12, .8) for b, du, r, h, _ in cw], lambda m, d, v: synth(m, d, v, 5, 20, .8, 0, 160, 500, .8, 1.4, .02, .5, .8, .1, 4), "gr", human=0)
    s.put("base", "growl", _gate(s.sweep(gr, [(0, 200), (B(WIN) - 1, 2600), (B(BARS), 2600)]), cut), -21)
    c = font(s.notes(cho, "ch", human=0), s.n, 0, 48)
    c = s.auto(hp(c, 200), [(0, -8), (B(WIN) - 1, 3), (B(BARS), 3)])
    s.put("base", "strings", _gate(verb(c, 2.4, .35), cut), -25)
    hb = s.play(sub, lambda m, d, v: st(sat(np.sin(TAU * hz(m) * np.arange(n_of(.5)) / SR) * np.exp(-np.arange(n_of(.5)) / SR / .16), 2.0)) * v, "hb", human=0)
    s.put("base", "heart", _gate(hb, cut), -22)
    tick = [(B(b) + i, .9 if i % 2 == 0 else .6) for b in range(WIN) for i in range(4)][:-1]
    s.put("drums", "tick", verb(s.hits(tick, lambda v, i: hat(.012, 5200, i % 2 + 20), "tick", human=0), .8, .2), -33)
    roll = [(B(4) + i * .5, .15 + i * .012) for i in range(16)] + [(B(6) + i * .25, .3 + i * .016) for i in range(16)] + [(B(7) + i * .125, .45 + i * .02) for i in range(24)]
    s.put("drums", "roll", _gate(verb(s.hits(roll, lambda v, i: hp(snare(210, .09), 150), "roll", human=0), 1.0, .2), cut), -23)
    f = s.buf()
    s.add(f, s.t(B(4)), riser(cut - s.t(B(4)), 300, 9000, 5, tone=47))
    s.put("drums", "riser", f, -24)
    # 问句：钩子的头三个音，问了没人答
    ask = L([(0, .5, 3, 0), (.5, .5, 5, 0), (1, 2, 6, 0)], B(1), vel=.7) + L([(0, .5, 3, 0), (.5, .5, 5, 0), (1, 2, 6, 0)], B(3), vel=.75) + \
        L([(0, .5, 5, 0), (.5, .5, 6, 0), (1, 1, 1, 1)], B(5), vel=.8) + L([(0, .5, 5, 0), (.5, .5, 6, 0), (1, 1, 1, 1)], B(6), vel=.85) + \
        L([(0, .5, 6, 0), (.5, .5, 1, 1), (1, 1.8, 2, 1)], B(7), vel=.9)

    # ---- 中了：鼓 ----
    k, sn, hh, oh = [], [], [], []
    for b in range(WIN, END + 2):
        o, v = B(b), (b - WIN) % 4
        k += [[(o, 1), (o + 1.5, .8), (o + 2.75, .9)], [(o, 1), (o + .75, .7), (o + 2.5, .9), (o + 3.25, .7)],
              [(o, 1), (o + 1.5, .8), (o + 2.75, .9), (o + 3.5, .7)], [(o, 1), (o + .75, .8), (o + 1.5, .7), (o + 3, .9)]][v]
        sn += [(o + 2, 1)]
        if v == 3:
            sn += [(o + 3.5, .6), (o + 3.75, .8)]
        hh += [(o + i * .5, .75 if i % 2 == 0 else .55) for i in range(8)]
        hh += [[(o + 1.5 + i / 6, .45 + .05 * i) for i in range(3)], [(o + 3 + i * .125, .3 + .05 * i) for i in range(8)],
               [(o + .75, .5), (o + 2.75, .5)], [(o + 2.5 + i / 12, .3 + .03 * i) for i in range(12)]][v]
        oh += [(o + 3.5, .7)] if v in (0, 2) else []
    s.kicks = [x for x, _ in k]
    s.put("drums", "kick", s.hits(k, kick(46, 210, .028, .16, .5, 2.4), "k", human=0), -19.5)
    cs = clap(.2) * .9 + _fit(snare(205, .13), clap(.2)) * .7
    s.put("drums", "clap", verb(s.hits(sn, cs, "s", human=0), 1.0, .22, 9000), -20)
    s.put("drums", "hat", lp(s.hits(hh, lambda v, i: hat(.016 + .01 * v, 8800, i % 4), "h", human=0, p=.12), 13500), -31)
    s.put("drums", "open", lp(s.hits(oh, hat(.12, 7600, 8), "o", p=-.15), 12500), -33)
    s.put("drums", "crash", verb(s.hits([(B(WIN), 1), (B(WIN + 8), .9), (B(END), .8 if not short else 0), (B(END + 2), .8)], lp(shot("drum_splash_hard"), 11000), "cr"), 2, .3), -31)
    s.put("drums", "till", verb(s.hits([(B(WIN), 1), (B(WIN + 8), .8), (B(END + 2), .7)], hp(shot("perc_till"), 500), "till"), 1.2, .25), -27)
    s.put("drums", "boom", s.hits([(B(WIN), 1), (B(END + 2), .8)], lp(shot("misc_cineboom")[:n_of(3.5)], 500), "bm"), -25)

    # ---- 808：跟着底鼓走，句尾滑上去 ----
    b8 = []
    for i, (b, du, r, h, nm) in enumerate(cr_):
        bar = int(b // 4)
        if bar >= END + 2:
            b8 += [(b, 3.8, 38, .9)] if bar == END + 2 else []
            continue
        kk = [x for x in s.kicks if b <= x < b + du]
        for j, x in enumerate(kk):
            e = kk[j + 1] if j + 1 < len(kk) else b + du
            b8 += [(x, (e - x) * .98, r, .95)]
        if (bar - WIN) % 4 == 3:
            b8[-1] = (b8[-1][0], .5, r, .95)
            b8 += [(b8[-1][0] + .5, .5, r + 12, .85, .16)]
    x = mono_line(s.notes(b8, "808", human=0), s.n, .05, 1, 0, 0, 0, 200, 700, .05, .8, .002, .1, (5, 0, 1), sub=0, s=.8)
    f0 = mono_line(s.notes([(a, d, m + 12, *r) for a, d, m, *r in b8], "808", human=0), s.n, .05, 1, 0, 0, 0, 100, 0, .05, .7, .002, .1, (5, 0, 1), sub=2.2, s=.8)
    x = peak(sat(f0 / np.abs(f0).max() * 1.0 + .5 * x / np.abs(x).max(), 3.6), 120, .8, 3)
    s.put("base", "808", s.duck(lp(x, 4500), .45, .07), -16)

    # ---- 铜管、弦乐断奏、和弦 ----
    br, stc, ep = [], [], []
    for b, du, r, h, nm in cr_:
        bar = int(b // 4)
        hh_ = sorted(h)
        if bar >= END + 2:
            if bar == END + 2:
                br += [(b, 5, m, .95) for m in hh_ + [62, 74]]
                stc += [(b, 5, m + 12, .8) for m in hh_]
            continue
        for a, d, v in ([(0, .35, 1), (1.5, .3, .8), (2.75, .5, .95)] if (bar - WIN) % 2 == 0 else [(0, .35, 1), (.75, .25, .75), (2.5, .3, .85), (3.25, .5, .95)]):
            if a < du:
                br += [(b + a, d, m, v) for m in hh_[1:]] + [(b + a, d, hh_[0] + 12, v * .9)]
        stc += [(b + i * .5, .28, hh_[[3, 2, 1, 2][i % 4]] + 12, .85 if i % 4 == 0 else .6) for i in range(int(du * 2))]
        ep += [(b, du * .98, m, .6) for m in hh_]
    br += [(b, d, m - 12, v) for b, d, m, v in br if m < 64]
    b1 = font(s.notes(br, "br"), s.n, 0, 61) + .7 * font(s.notes([x for x in br if x[2] < 64], "br"), s.n, 0, 57)
    b2 = s.play(br, lambda m, d, v: synth(m, d, v, 5, 12, .8, 0, 900, 4200, .12, .8, .012, .3, .6, .09), "br")
    bb = comp(b1 / np.abs(b1).max() + .5 * b2 / np.abs(b2).max(), -18, 3, .006, .1)
    s.put("base", "brass", s.duck(verb(width(peak(hp(bb, 110), 220, .8, 2), 1.2), 1.3, .22), .3, .1), -18.5)
    sc = font(s.notes(stc, "stc"), s.n, 20, 48) + .6 * font(s.notes(stc, "stc"), s.n, 0, 45)
    s.put("base", "stacc", verb(width(hp(sc, 300), 1.3), 1.6, .28), -25)
    pad = s.play(ep, lambda m, d, v: synth(m, d, v, 6, 18, 1, 0, 900, 1200, .6, .7, .03, .5, .8, .3), "pad", human=0)
    s.put("base", "pad", s.duck(verb(hp(pad, 220), 1.8, .3), .5, .2), -26)
    gl = [(B(b) - 1 + i / 14, .3, m, .5 + i * .03) for b in {WIN + 8, END} for i, m in enumerate([62, 64, 66, 69, 71, 74, 76, 78, 81, 83, 86, 88, 90, 93])]
    s.put("base", "harp", verb(font(s.notes(gl, "gl"), s.n, 0, 46), 2, .35), -27)

    # ---- 主旋律 ----
    q = ask + L(HOOK_Q, B(WIN), oct=0) + ([] if short else L(HOOK2_Q, B(WIN + 8))) + L([(0, .5, 3, 0), (.5, .5, 5, 0), (1, 1.25, 6, 0), (2.5, 1, 3, 1), (3.5, 2, 2, 1), (5.5, .5, 1, 1), (6, .5, 2, 1), (6.5, 1, 3, 1), (8, 5, 1, 1)], B(END))
    m = L(HOOK_M, B(WIN)) + ([] if short else L(HOOK2_M, B(WIN + 8))) + L([(8, 5, 3, 1)], B(END))
    qn, mn = s.notes(q, "q", leg=.95), s.notes(m, "m", leg=.95)
    t1 = font(qn, s.n, 0, 56, vib=(5.5, 14, .3))                       # 小号
    t2 = mono_line(qn, s.n, .03, 5, 14, .7, 0, 1800, 4200, .2, .9, .004, .1, (5.5, 12, .3), s=.7, seed=6)
    t3 = s.play(q, lambda mm, d, v: fm(mm + 12, max(.4, d), v, 3.0, 1.0, .25, 1.2, .3, .2), "q")
    t4 = font([(a, d, m - 12, v) for a, d, m, v in qn], s.n, 0, 60)
    lq = t1 / np.abs(t1).max() + .6 * t4 / np.abs(t4).max() + .4 * t2 / np.abs(t2).max() + .12 * t3 / np.abs(t3).max()
    s.put("qing", "lead_q", verb(pingpong(pan(comp(peak(hp(lq, 230), 2700, .8, 2), -20, 3, .005, .1), -.1), s.t(.75), .35, .2), 1.8, .22), -17.5)
    v1 = vox_line(mn, ["a", "a", "a", "e", "a"], s.n, .045, (5.6, 20, .26), .05, .012, .1, 21, 4, 12)
    v2 = mono_line(mn, s.n, .04, 5, 14, .8, 0, 2000, 3800, .25, .9, .005, .1, (5.5, 14, .3), s=.8, seed=7)
    v3 = font(mn, s.n, 0, 61)
    v4 = font([(a, d, m - 12, v) for a, d, m, v in mn], s.n, 0, 57) + font(mn, s.n, 0, 48)
    lm = .35 * v1 / np.abs(v1).max() + .5 * v2 / np.abs(v2).max() + .9 * v3 / np.abs(v3).max() + .7 * v4 / np.abs(v4).max()
    s.put("mei", "lead_m", verb(pingpong(pan(comp(peak(hp(lm, 240), 3000, .8, 2.5), -20, 3, .005, .1), .1), s.t(.75), .35, .2), 1.8, .24), -17.5)
    bl = [(b + a, .3, sorted(h)[j] + 12, v) for b, du, r, h, _ in cr_ if b < B(END + 2) for a, j, v in ((.25, 3, .7), (.75, 2, .5), (1.25, 1, .6), (2.25, 3, .7), (2.75, 1, .5), (3.25, 2, .6)) if a < du]
    s.put("he", "bling", verb(pingpong(s.play(bl, lambda mm, d, v: fm(mm, .3, v, 3.5, .9, .1, .5, .3, .15), "bl"), s.t(.5), .4, .3), 2, .3), -33)
    hv = vox_line(s.notes(L(HOOK_H, B(WIN if short else WIN + 8), vel=.6), "he"), ["a", "a", "o"], s.n, .05, (5.4, 16, .3), .06, .02, .12, 22, 5, 16)
    s.put("he", "harm", verb(width(hp(hv, 260), 1.7), 2, .3), -25)
    s.arc([(0, 0), (4, 0), (WIN, .8), (END, .3), (END + 2, -1)])
    s.bloom([(WIN, BARS + 1)], 4.5, 4, 3)
    for k in ("base", "drums"):
        s.stems[k] = shelf(s.stems[k], 70, -3, high=False)
    return s


def _gate(x, t):
    i = n_of(t)
    x = x.copy()
    k = n_of(.03)
    x[i - k:i] *= np.linspace(1, 0, k)[:, None]
    x[i:] = 0
    return x


def _fit(x, like):
    y = np.zeros_like(like)
    k = min(len(x), len(like))
    y[:k] = x[:k]
    return y


SECTIONS = [("wait", WAIT), ("win", WIN), ("end", END)]
