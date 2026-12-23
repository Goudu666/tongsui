"""middle《阳台灯》：neo-soul，84 BPM，32 小节。底鼓钉在格子上，军鼓和电钢往后拖。旋律还是那段，换成吉他的八度和萨克斯，说得慢了。"""
from .engine import *
from .palette import *
from .theme import *

INTRO, V1, CH1, BRG, CH2, OUT = 0, 4, 12, 20, 22, 30
BARS = 32
CHO = [["Gmaj9"], ["F#7#5"], ["Bm9"], ["Am9", "D13"], ["Gmaj9"], ["F#7#5"], ["Bm9"], ["Em9", "A13sus"]]
VER = [["Em9"], ["F#m11"], ["Gmaj9"], ["A13sus"]]


def build():
    s = Song(84, BARS, swing=.24, name="middle", human=.005)
    B = lambda b: b * 4
    ch = prog(CHO[:4], 0) + prog(VER * 2, B(V1)) + prog(CHO, B(CH1)) + prog([["Gm6"], ["A9sus4"]], B(BRG)) + prog(CHO, B(CH2)) + prog([["D6/9"], ["D6/9"]], B(OUT))
    cho = set(range(CH1, CH1 + 8)) | set(range(CH2, CH2 + 8))
    k, sn, gh, hh, rd = [], [], [], [], []
    for b in range(1, OUT + 1):
        o = B(b)
        if b < V1:
            hh += [(o + i * .5, .5 if i % 2 else .3) for i in range(8)]
            sn += [(o + 1, .5), (o + 3, .5)] if b > 1 else []
            continue
        if b in (BRG, BRG + 1):
            sn += [(o + 1, .5), (o + 3, .5)] if b == BRG else [(o + 1, .5)]
            hh += [(o + i * .5, .4) for i in range(8 if b == BRG else 6)]
            continue
        if b == OUT:
            k += [(o, .8)]
            continue
        k += [(o, 1), (o + .75, .6), (o + 2.5, .85)] + ([(o + 3.75, .5)] if b % 2 else [])
        sn += [(o + 1, .9), (o + 3, 1)]
        gh += [(o + 1.75, .4), (o + 2.25, .5)] + ([(o + 3.75, .45)] if b % 2 == 0 else [])
        hh += [(o + i * .25, v) for i, v in enumerate([.7, 0, .5, .6, .35, .5, 0, .6, .4, .6, 0, .5, .7, .35, .5, .35]) if v]
        if b in cho:
            rd += [(o + i, .5 if i % 2 else .35) for i in range(4)] + [(o + i + .75, .22) for i in (0, 2)]
    s.kicks = [x for x, _ in k]
    s.put("drums", "kick", s.hits(k, kick(50, 140, .03, .17, .15, 1.4), "k", human=0), -21)
    s.put("drums", "snare", verb(s.hits(sn, lambda v, i: mix((lp(snare(180, .1), 7000), 1), (fit(shot("perc_snap"), snare(180, .1)), .5)), "s", late=.02), .9, .18), -21.5)
    s.put("drums", "ghost", s.hits(gh, lp(snare(190, .05), 3500), "g", late=.012), -34)
    s.put("drums", "hat", lp(s.hits(hh, lambda v, i: hat(.018 + .016 * v, 7200, i % 5), "h", late=.008, p=.15), 10500), -32.5)
    s.put("drums", "ride", lp(font(s.notes([(a, .1, 51, v) for a, v in rd], "rd"), s.n, 128, 40), 9000), -35)
    s.put("drums", "crash", verb(s.hits([(B(CH1), .8), (B(CH2), .9), (B(OUT), .7)], lp(shot("drum_cymbal_soft"), 8500), "cr"), 1.6, .2), -36)

    bs = []
    for i, (b, du, r, h, nm) in enumerate(ch):
        bar = int(b // 4)
        r2 = r + 12 if r < 30 else r
        nx = ch[i + 1][2] if i + 1 < len(ch) else r
        maj = nm in ("Gmaj9",)
        if bar < 2 or bar >= OUT or bar in (BRG, BRG + 1):
            bs += [(b, min(du, 3.6) * (.95 if bar != BRG + 1 else .75), r2, .75)] if bar >= 1 else []
        elif du == 4:
            bs += [(b, 1.1, r2, .95), (b + 1.75, .22, r2 + 12, .6), (b + 2.5, .8, r2 + 7, .8), (b + 3.5, .25, r2 + (9 if maj else 10), .65), (b + 3.75, .22, nx + (12 if nx < 30 else 0) + (1 if nx < r else -1), .65)]
        else:
            bs += [(b, .9, r2, .95), (b + 1.25, .2, r2 + 7, .6), (b + 1.5, .4, r2 + 12, .7)]
    s.put("base", "bass", s.duck(bass(s, bs, pop=0, prog=33, drive=1.4, late=.012), .2, .16), -19)

    def keys(b, du, r, h, nm):
        bar = int(b // 4)
        if bar >= OUT:
            return strum(h + [h[-1] + 5], b, 6.5, .7, gap=.03) if bar == OUT else []
        if du < 4:
            return strum(h, b, 1.2, .7) + strum(h[1:], b + 1.5, .4, .5)
        a = strum(h, b, 1.4, .72, gap=.016) + strum(h[1:], b + 1.75, 1.3, .55, gap=.012)
        g = [(b + 3.5, .22, m - 1, .5) for m in h[1:]] + [(b + 3.75, .24, m, .55) for m in h[1:]] if bar % 2 == 0 and bar >= V1 else strum(h[2:], b + 3.5, .4, .5)
        return a + g
    e = ep(s, voiced(ch, range(BARS), keys), late=.016, bright=1.2, trem=.6)
    t = np.arange(s.n) / SR
    tr = .16 * np.sin(TAU * s.bpm / 60 * t)[:, None]                         # 音箱左右慢慢颤
    e = e * np.concatenate([1 + tr, 1 - tr], 1)
    s.put("base", "ep", s.duck(verb(e, 1.5, .2), .25, .26), -21.5)
    gt = voiced(ch, set(range(V1, BRG)) | set(range(CH2, OUT)), lambda b, du, r, h, nm: strum([m + 12 for m in h[-3:]], b + 1, .12, .7, gap=.006) + (strum([m + 12 for m in h[-3:]], b + 3, .12, .75, gap=.006) + strum([m + 12 for m in h[-2:]], b + 2.75, .08, .4) if du == 4 else []))
    s.put("base", "guitar", verb(pan(hp(font(s.notes(gt, "gt", late=.01), s.n, 8, 28), 380), .5), 1.0, .15), -31)
    pad = font(s.notes(voiced(ch, cho | {BRG, BRG + 1, OUT, OUT + 1}, lambda b, du, r, h, nm: [(b, du * .98, m + 12, .5) for m in sorted(h)[1:]]), "st", human=0), s.n, 0, 49)
    s.put("base", "strings", s.duck(verb(width(lp(hp(pad, 300), 6000), 1.3), 2.2, .35), .2, .25), -28)

    vq = [(1, .5, 3, 0), (1.5, .5, 5, 0), (2, 1.5, 6, 0), (4.5, .5, 5, 0), (5, 2, 3, 0),
          (17, .5, 3, 0), (17.5, .5, 5, 0), (18, 1, 6, 0), (19, .5, 1, 1), (19.5, 2.5, 6, 0)]
    vm = [(9, .5, 6, 0), (9.5, .5, 5, 0), (10, 1.5, 3, 0), (12.5, .5, 2, 0), (13, 2.25, 3, 0),
          (25, .5, 2, 0), (25.5, .5, 3, 0), (26, 1.5, 5, 0), (28, .5, 3, 0), (28.5, 2.5, 2, 0)]
    q = L(HOOK_Q[:5], 0, vel=.6) + L(vq, B(V1), vel=.65) + L(HOOK_Q, B(CH1), vel=.78) + L(HOOK2_Q, B(CH2), vel=.8)
    m = L(HOOK_M[:5], 0, vel=.6) + L(vm, B(V1), vel=.65) + L(HOOK_M, B(CH1), vel=.78) + L([(1, .5, 5, 0), (1.5, .5, 6, 0), (2, 1.5, 1, 1), (4, 1, 2, 1), (5, 1.75, 1, 1)], B(BRG), vel=.7) + L(HOOK2_M, B(CH2), vel=.8) + L([(.5, .5, 3, 0), (1, .5, 5, 0), (1.5, 4, 6, 0)], B(OUT), vel=.5)
    s.put("qing", "lead_q", q_middle(s, q), -18.5)
    s.put("mei", "lead_m", m_middle(s, m), -18.5)
    hv = vox_line(s.notes(L(HOOK_H, B(CH1), vel=.6) + L(HOOK_H, B(CH2), vel=.6), "he"), ["u", "o"], s.n, .06, (5, 14, .3), .1, .05, .2, 61, 4, 12)
    s.put("he", "harm", verb(width(hp(hv, 260), 1.6), 2.2, .35), -25.5)
    vb = voiced(ch, cho, lambda b, du, r, h, nm: [(b + a, .5, sorted(h)[j] + 12, v) for a, j, v in ((.5, 3, .5), (1.5, 1, .45), (2.5, 2, .5), (3.25, 3, .4)) if a < du])
    s.put("he", "vibes", verb(font(s.notes(vb, "vb", late=.012), s.n, 0, 11), 2, .3), -30)
    night(s, ch, -26)
    s.arc([(0, -2), (V1, -2.6), (CH1, 0), (BRG, -2.5), (CH2, .4), (OUT, -1.5)])
    s.bloom([(CH1, BRG), (CH2, OUT)], 3.5, 4, 5)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("bridge", BRG), ("chorus2", CH2), ("outro", OUT)]
