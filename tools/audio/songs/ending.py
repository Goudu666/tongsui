"""ending《一生》：从小到老一首走完，96 BPM，26 小节 65 秒。同一句话唱五遍，每四小节长大一回；最后两个人一起唱完，留下八音盒三下：3、5、6，又是「小皮球」开头那三个音。"""
from . import layers
from .engine import *
from .palette import *
from .theme import *

CHILD, TEEN, YOUNG, MID, OLD, CLOSE = 0, 4, 8, 12, 16, 20
BARS = 26
FADE = 2.5
CHS = ([["D"], ["A9sus4"], ["Bm7"], ["A9sus4"]] + [["Gmaj9"], ["A13sus"], ["F#m11"], ["Bm9"]] + [["Gmaj9"], ["A13"], ["D/F#"], ["Bm9"]] +
       [["Em9"], ["F#7#5"], ["Bm9"], ["Am9", "D13"]] + [["Gmaj9"], ["D/F#"], ["Em9"], ["A9sus4"]] + [["Gmaj9", "A13sus"], ["D6/9"], ["D"], ["D"], ["D"], ["D"]])
BELLS = [88, 91, 94]                                   # 收住以后那三下在第几拍


def build():
    s = Song(96, BARS, swing=.08, name="ending", human=.004)
    B = lambda b: b * 4
    ch = prog(CHS, 0)
    child, teen, young, mid, old, close = (set(range(a, z)) for a, z in ((0, TEEN), (TEEN, YOUNG), (YOUNG, MID), (MID, OLD), (OLD, CLOSE), (CLOSE, BARS)))

    # ---- 鼓：木鱼拍手 → 两步 → 四四拍 → 松下来 → 只剩心跳 ----
    k, kt, sn, cl, sf, hh, oh, sh, wb, hb = ([] for _ in range(10))
    for b in range(OLD + 4):
        o, last = B(b), b % 4 == 3
        if b in child:
            wb += [(o + x, v) for x, v in ((0, .7), (.75, .5), (1.5, .6), (2.5, .6), (3.25, .5))]
            kt += [(o, .8), (o + 2, .7)] if b else []
            cl += [(o + 1, .6), (o + 3, .7)] if b else []
            sn += [(o + 3 + i * .25, .3 + .1 * i) for i in range(4)] if last else []
        elif b in teen:
            k += [(o, 1), (o + 1.75, .6), (o + 2.5, .9)] if b % 2 == 0 else [(o, 1), (o + 2.25, .8), (o + 2.75, .5)]
            sn += [(o + 1, .85), (o + 3, .9)]
            hh += [(o + i * .25, [.6, .2, .5, .35][i % 4]) for i in range(16) if i % 4 != 1]
            sn += [(o + 3.25, .5), (o + 3.5, .7), (o + 3.75, .9)] if last else []
        elif b in young:
            k += [(o + i, 1) for i in range(4)]
            sn += [(o + 1, 1), (o + 3, 1)]
            cl += [(o + 1, 1), (o + 3, 1)]
            hh += [(o + i * .25, .5) for i in range(16) if i % 4 in (1, 3)]
            oh += [(o + i + .5, .8) for i in range(4)]
            sh += [(o + i * .25, .6 if i % 4 == 2 else .35) for i in range(16)]
            sn += [(o + 3.5, .6), (o + 3.75, .8)] if last else []
        elif b in mid:
            k += [(o, .9), (o + 1.75, .55), (o + 2.5, .75)]
            sf += [(o + 1, .7), (o + 3, .8)]
            hh += [(o + i * .5, .5 if i % 2 == 0 else .3) for i in range(8)]
        else:
            hb += [(o, .8), (o + .5, .45), (o + 2, .7), (o + 2.5, .4)]
    s.kicks = sorted(x for x, _ in k)
    s.put("drums", "kick", s.hits(k, kick(51, 185, .03, .2, .3, 1.9), "k", human=0), -19.5)
    s.put("drums", "tok", s.hits(kt, kick(58, 150, .025, .14, .2, 1.3), "kt"), -24)
    s.put("drums", "snare", verb(s.hits(sn, lambda v, i: snare(200, .11), "s"), .9, .2), -22)
    s.put("drums", "soft", verb(s.hits(sf, lp(mix((snare(180, .12), 1), (fit(shot("perc_snap"), snare(180, .12)), .6)), 7000), "sf", late=.014), 1.0, .2), -23)
    s.put("drums", "clap", verb(s.hits(cl, lambda v, i: clap(.12, 1500, i % 3), "c"), 1.0, .22), -25)
    s.put("drums", "hat", lp(s.hits(hh, lambda v, i: hat(.02, 7800, i % 5), "h", p=.18), 11500), -34)
    s.put("drums", "open", lp(s.hits(oh, hat(.1, 7200, 9), "o", p=-.15), 11500), -33)
    s.put("drums", "shaker", s.hits(sh, lambda v, i: shaker(.035, i % 6), "sh", p=-.3), -37)
    s.put("drums", "wood", verb(s.hits(wb, lambda v, i: shot("elec_wood", (12, 15, 10)[i % 3]), "w", p=-.3), .6, .15), -30)
    s.put("drums", "heart", lp(s.hits(hb, kick(46, 90, .03, .2, .0, 1.0), "hb"), 900), -31)
    s.put("drums", "crash", verb(s.hits([(B(TEEN), .4), (B(YOUNG), 1), (B(MID), .5)], lp(shot("drum_splash_hard"), 9500), "cr"), 1.8, .3), -34)
    f = s.buf()
    for b, sec, g in ((TEEN, 1.2, .5), (YOUNG, 2.4, 1), (MID, 1.4, .5), (OLD, 1.6, .4), (CLOSE, 1.6, .3)):       # 每长大一回，前面吸一口气
        s.add(f, s.t(B(b)) - sec, rev(fm(74, 1.2, .8) + fm(81, 1.2, .7), sec) * g)
    s.put("he", "suck", f, -31)

    # ---- 贝斯 ----
    up = lambda r: r + 12 if r < 30 else r
    bb = voiced(ch, child, lambda b, du, r, h, nm: [(b, .4, up(r), .8), (b + 1.5, .2, up(r) + 12, .5), (b + 2, .4, up(r) + (7 if r < 36 else -5), .7)])
    bt = voiced(ch, teen, lambda b, du, r, h, nm: [(b, 1.2, up(r), .9), (b + 1.75, .5, up(r), .6), (b + 2.5, .9, up(r) + 7 if r < 34 else up(r), .8), (b + 3.5, .4, up(r) + 12, .6)])
    by = voiced(ch, young, lambda b, du, r, h, nm: [(b, .4, up(r), 1), (b + .5, .2, up(r) + 12, .8), (b + 1.25, .2, up(r), .7), (b + 1.5, .2, up(r) + 12, .8), (b + 2, .4, up(r), .9), (b + 2.5, .2, up(r) + 12, .8), (b + 3, .3, up(r) + 7, .8), (b + 3.5, .2, up(r) + 12, .8)])
    bm = voiced(ch, mid, lambda b, du, r, h, nm: [(b, du * .45, up(r), .85)] + ([(b + 1.75, .4, up(r), .55), (b + 2.5, 1.2, up(r) + 7 if r < 34 else up(r), .7)] if du == 4 else [(b + 1.25, .5, up(r) + 7, .6)]))
    s.put("base", "bass_toy", s.duck(st(sat(font(s.notes(bb, "bb"), s.n, 0, 32), 1.4)), .1, .1), -24)
    s.put("base", "bass", s.duck(bass(s, bt + by + bm, pop=.7), .3, .12), -20)

    # ---- 和弦：每个年纪换一样乐器 ----
    uk = voiced(ch, child, lambda b, du, r, h, nm: sum((strum([m + 12 for m in h[:3]], b + a, .3, v, u) for a, v, u in ((0, .7, 0), (1, .5, 0), (1.5, .5, 1), (2, .6, 0), (3, .5, 0), (3.5, .5, 1))), []))
    s.put("base", "uke", verb(width(hp(font(s.notes(uk, "uk"), s.n, 0, 24), 250), 1.2), .9, .15), -26)
    gt = voiced(ch, teen, lambda b, du, r, h, nm: [(b + i * .5, .9, (sorted(h) + [sorted(h)[1] + 12])[[0, 2, 4, 3, 1, 3, 2, 4][i]] + (12 if i == 0 else 0), .6) for i in range(8)])
    s.put("base", "guitar", verb(pan(chorus(hp(font(s.notes(gt, "gt"), s.n, 0, 27), 200), .0025, .8, .5), -.3), 1.5, .22), -25)
    ek = voiced(ch, teen | young, lambda b, du, r, h, nm: sum((strum(h, b + a, d, v, gap=.008) for a, d, v in ((0, .5, .7), (.75, .4, .55), (1.5, .8, .65), (2.75, .4, .6), (3.5, .4, .6)) if a < du), [])) + \
        voiced(ch, mid, lambda b, du, r, h, nm: strum(h, b, du * .6, .7, gap=.02) + strum(h[1:], b + du * .625, du * .3, .5, gap=.015))
    s.put("base", "ep", s.duck(verb(ep(s, ek), 1.3, .18), .25, .14), -23.5)
    br = voiced(ch, young, lambda b, du, r, h, nm: [(b + a, d, m, v) for m in h for a, d, v in (((3, .2, .8), (3.5, .35, 1)) if int(b // 4) % 2 else ((1.5, .25, .8),))])
    s.put("base", "brass", verb(hp(mix((font(s.notes(br, "br"), s.n, 0, 61), 1), (s.play(br, lambda m, d, v: synth(m, d, v, 5, 12, .8, 0, 900, 4000, .12, .8, .01, .3, .6, .08), "br"), .5)), 220), 1.2, .2), -25)
    wl = s.play(voiced(ch, young, lambda b, du, r, h, nm: [(b, du * .98, m + 12 * j, .6) for m in h for j in (0, 1)]), lambda m, d, v: synth(m, d, v, 7, 20, 1, 0, 1400, 3000, .8, .7, .02, .5, .8, .25), "wl", human=0)
    s.put("base", "wall", s.duck(verb(width(hp(wl, 260), 1.2), 1.8, .25), .6, .2), -26)

    def piano(b, du, r, h, nm):
        bar, hs, r = int(b // 4), sorted(h), r + 12 if r < 38 else r
        if bar >= CLOSE + 1:
            return [(b, 6, r, .45)] + strum(hs + [hs[1] + 12], b, 6, .42, gap=.06) if bar == CLOSE + 1 else []
        return [(b, du * .97, r, .5)] + [(b + a, 1.5, hs[j], .45) for a, j in ((.5, 0), (1, 1), (1.5, 2), (2, 3), (2.5, 2), (3, 1), (3.5, 2)) if a < du]
    s.put("base", "piano", verb(width(peak(hp(lp(font(s.notes(voiced(ch, old | close, piano), "pn", human=.01), s.n, 8, 0), 6500), 80), 380, .7, -3.5), 1.2), 2.6, .32, 7000), -23)
    stg = voiced(ch, young | mid | old | close, lambda b, du, r, h, nm: [(b, du * .99 if b < B(BARS - 1) else 2.5, m + (12 if b < B(MID) else 0), .5) for m in sorted(h)[:3]] if b < B(CLOSE + 4) else [])
    s.put("base", "strings", verb(width(peak(lp(hp(font(s.notes(stg, "st", human=0), s.n, 0, 49), 200), 7000), 420, .7, -3), 1.3), 2.8, .4, 6500), -27.5)

    # ---- 同一句话，五个年纪的两个人 ----
    ask, ans = HOOK_Q[:5], HOOK_M[:5]
    top = HOOK_Q[5:10], [(b, d, x, o) for b, d, x, o in HOOK_M[5:]]
    last = [(24, .5, 6, 0), (24.5, .5, 1, 1), (25, 1, 2, 1), (26, .5, 3, 1), (26.5, 1, 2, 1), (27.5, 4, 1, 1)]
    q = {"child": L(square(ask), B(CHILD), vel=.7), "teen": L(ask, B(TEEN), vel=.75), "young": L(top[0], B(YOUNG) - 16, vel=.9),
         "middle": L([(b - 0, d, x, o) for b, d, x, o in ask], B(MID) + 8, vel=.7), "old": L(square(ask), B(OLD), vel=.6) + L(last, B(CLOSE) - 24, vel=.55)}
    m = {"child": L(square(ans), B(CHILD), vel=.7), "teen": L(ans, B(TEEN), vel=.75), "young": L(top[1], B(YOUNG) - 16, vel=.9),
         "middle": L([(b - 8, d, x, o) for b, d, x, o in ans[:4]] + [(3.5, 2.25, 5, 0)], B(MID), vel=.75), "old": L(square(ans), B(OLD), vel=.65, oct=-1) + L(last, B(CLOSE) - 24, vel=.65, oct=-1)}
    for k_, lu in (("child", -21), ("teen", -20), ("young", -16.3), ("middle", -20), ("old", -21)):
        s.put("qing", "q_" + k_, Q[k_](s, q[k_], "q" + k_), lu)
        s.put("mei", "m_" + k_, M[k_](s, m[k_], "m" + k_), lu)
    hv = [(b, d, x, o) for b, d, x, o in HOOK_H if b >= 16 and b < 32]
    s.put("he", "harm", verb(width(hp(vox_line(s.notes(L(hv, B(YOUNG) - 16, vel=.6), "h"), ["o", "a"], s.n, .05, (5.4, 16, .3), .06, .02, .12, 111, 5, 16), 260), 1.7), 2, .35), -27)
    s.put("he", "bells", verb(font(s.notes([(b, 3, n, .7) for b, n in zip(BELLS, (78, 81, 83))], "bell", human=0), s.n, 0, 10), 3.0, .4), -23)
    layers.arp(s, ch, (0, 9), -31)
    s.arc([(CHILD, -1.5), (TEEN, -1), (YOUNG, 1), (MID, -1), (OLD, -1), (CLOSE, -1.5)])
    s.bloom([(YOUNG, MID)], 4, 3, 3)
    return s


SECTIONS = [("child", CHILD), ("teen", TEEN), ("young", YOUNG), ("middle", MID), ("old", OLD), ("close", CLOSE)]
HITS = [b * 60 / 96 for b in BELLS]
