"""young《压马路》：城市流行，两个人逛街。108 BPM，40 小节。"""
from .engine import *
from .palette import *
from .theme import *

INTRO, V1, PRE, CH1, BRK, CH2, OUT = 0, 4, 12, 16, 24, 28, 36
CHO = [["Gmaj9"], ["F#7#5"], ["Bm9"], ["Am9", "D13"]]
VER = [["Em9"], ["A13"], ["Dmaj9"], ["Bm9"]]


def build():
    s = Song(108, 40, swing=0.10, tail=0, name="young")
    B = lambda bar: bar * 4
    ch = (prog(CHO, B(INTRO)) + prog(VER + [["Em9"], ["A13sus"], ["Dmaj9"], ["Bm9"]], B(V1)) + prog([["Em9"], ["F#m11"], ["Gmaj9"], ["A9sus4"]], B(PRE)) +
          prog(CHO * 2, B(CH1)) + prog([VER[0], ["A13sus"], *VER[2:]], B(BRK)) + prog(CHO + [["Gmaj9"], ["F#7#5"], ["Bm9"], ["Em9", "A13sus"]], B(CH2)) +
          prog([["Gmaj9"], ["A13sus"], ["D6/9"], ["D6/9"]], B(OUT)))
    cho = list(range(CH1, CH1 + 8)) + list(range(CH2, CH2 + 8))
    groove = list(range(V1, PRE)) + cho + list(range(BRK, CH2)) + [OUT, OUT + 1]

    # ---- 鼓 ----
    k, sn, hh, oh, sh, gh, cl = [], [], [], [], [], [], []
    for b in range(INTRO + 1, OUT + 2):
        o = B(b)
        full = b in cho
        if b < V1:                      # 前奏：只有踩镲和响指，最后一小节鼓过门
            hh += [(o + i * .25, .55 if i % 4 == 2 else .28) for i in range(16)]
            if b == V1 - 1:
                k += [(o + 2, .8), (o + 2.75, .7)]
                sn += [(o + 3, .7), (o + 3.25, .5), (o + 3.5, .85), (o + 3.75, .95)]
            continue
        if PRE <= b < CH1:              # 导歌：底鼓撤，军鼓往里赶，最后一拍全停
            hh += [(o + i * .5, .5 if i % 2 else .35) for i in range(8 if b < CH1 - 1 else 6)]
            if b == CH1 - 2:
                sn += [(o + i * .5, .3 + .04 * i) for i in range(8)]
            elif b == CH1 - 1:
                sn += [(o + i * .25, .45 + .045 * i) for i in range(12)]
            else:
                gh += [(o + 1, .5), (o + 3, .6)]
            continue
        k += [(o, 1.0), (o + 1.5, .72), (o + 2, .92)] + ([(o + 1, .85), (o + 3, .85)] if full else [(o + 2.75, .5)])
        sn += [(o + 1, .95), (o + 3, 1.0)]
        gh += [(o + 1.75, .22), (o + 2.25, .25)] + ([(o + 3.75, .3)] if b % 2 else [])
        hh += [(o + i * .25, (.62 if i % 4 == 0 else .75 if i % 4 == 2 else .34)) for i in range(16) if not (full and i % 4 == 2)]
        if full:
            oh += [(o + i + .5, .8) for i in range(4)]
            cl += [(o + 1, .8), (o + 3, .9)]
            sh += [(o + i * .25, .5 if i % 2 else .8) for i in range(16)]
        elif b >= V1 + 4:
            oh += [(o + 3.5, .55)]
        if b in (V1 + 7, CH1 + 7, CH2 + 3, CH2 + 7):   # 句尾过门
            sn += [(o + 3.25, .5), (o + 3.5, .7), (o + 3.75, .9)]
    s.kicks = sorted(x for x, _ in k)
    kk = s.hits(k, lambda v, i: kick(50, 170, .03, .2, .35, 1.8) * .8 + _pad(shot("bd_haus"), kick(50, 170, .03, .2, .35, 1.8)) * .45, "k", human=0)
    s.put("drums", "kick", kk, -19.5)
    ss = s.hits(sn, lambda v, i: snare(200, .12) if v > .4 else snare(200, .12), "s", late=.004)
    s.put("drums", "snare", verb(ss, .7, .16, 8000, .008), -21.5)
    s.put("drums", "ghost", s.hits(gh, lp(snare(215, .06), 5000), "g"), -36)
    s.put("drums", "clap", verb(s.hits(cl, clap(.13), "c", late=.006), .9, .22), -26)
    h = s.hits(hh, lambda v, i: hat(.022 + .012 * v, 7800, i % 5), "h", p=.18)
    s.put("drums", "hat", lp(h, 12500), -34)
    s.put("drums", "open", lp(s.hits(oh, hat(.11, 7200, 9), "o", p=-.15), 12000), -33.5)
    s.put("drums", "shaker", s.hits(sh, lambda v, i: shaker(.045, i % 6), "sh", p=-.35), -37)
    cr = s.hits([(B(V1), .5), (B(CH1), 1), (B(BRK), .6), (B(CH2), 1), (B(CH2 + 4), .6), (B(OUT), .8)], lp(shot("drum_splash_hard"), 9000), "cr")
    s.put("drums", "crash", verb(cr, 1.4, .2), -35)
    cb = s.hits([(B(b) + x, v) for b in cho for x, v in ((.75, .5), (2.75, .6), (3.25, .4))], lambda v, i: shot("elec_wood", 7), "perc", p=.45)
    s.put("drums", "perc", hp(cb, 300), -39)

    # ---- 贝斯：八度跳，句尾爬到下一个根音 ----
    bs = []
    for i, (b, du, root, _, nm) in enumerate(ch):
        nx = ch[i + 1][2] if i + 1 < len(ch) else root
        bar = int(b // 4)
        if bar < V1 or bar >= OUT + 2:
            bs += [(b, du * .95, root, .75)]
            continue
        if PRE <= bar < CH1:
            bs += [(b, 3.5 if bar < CH1 - 1 else 2.8, root, .8)]
            continue
        r = root if root >= 31 or bar < V1 else root
        maj = nm in ("Gmaj9", "Dmaj9")
        if du == 4:
            pat = [(0, .55, 0, 1), (.75, .22, 12, .7), (1.5, .4, 0, .85), (2, .22, 12, .75), (2.5, .45, 7, .85), (3.25, .2, 9 if maj else 10, .7), (3.5, .25, 12, .85)]
            bs += [(b + a, d, r + iv, v) for a, d, iv, v in pat]
            step = nx - r
            bs += [(b + 3.75, .22, nx + (1 if step < 0 else -1), .7)]
        else:
            bs += [(b + a, d, r + iv, v) for a, d, iv, v in [(0, .5, 0, 1), (.75, .22, 12, .7), (1.25, .3, 7, .8), (1.5, .4, 12, .85)]]
    s.put("base", "bass", s.duck(bass(s, bs), .28, .11), -19.5)

    # ---- 电钢 ----
    ep = []
    for b, du, _, hand, nm in ch:
        bar = int(b // 4)
        if bar >= OUT + 2:
            pat = [(0, 5, .8)] if bar == OUT + 2 else []
        elif bar < V1 or PRE <= bar < CH1 or bar in (OUT, OUT + 1):
            pat = [(0, du * .97, .75)] + ([(2.5, 1.3, .5)] if du == 4 and bar < V1 else [])
        elif du == 4:
            pat = [(0, .5, .8), (1.5, .8, .72), (2.75, .3, .55), (3.5, .45, .7)] if bar in cho else [(0, 1.3, .7), (1.75, 1.0, .55), (3.5, .4, .6)]
        else:
            pat = [(0, .5, .8), (1.5, .45, .7)]
        for a, d, v in pat:
            ep += [(b + a + j * .012, d, m, v * (1 - .05 * j)) for j, m in enumerate(hand)]
    N = s.notes(ep, "ep", late=.004)
    e1 = font(N, s.n, 0, 4)
    e2 = s.buf()
    for a, d, m, v in N:
        s.add(e2, a, fm(m, round(d, 2), round(v, 1), 1.0, 1.3, .5, 1.8, .2, .16))
    e = e1 / np.abs(e1).max() + .5 * e2 / np.abs(e2).max()
    e = chorus(peak(hp(e, 160), 350, .8, -2.5), .0018, .8, .5)
    s.put("base", "ep", s.duck(verb(width(e, 1.25), 1.3, .16), .3, .16), -24)

    # ---- 切音吉他（副歌）----
    gt = []
    for b, du, _, hand, nm in ch:
        bar = int(b // 4)
        if bar in cho or BRK <= bar < CH2:
            hi = [m + 12 if m < 64 else m for m in hand][-3:]
            for a, d, v in [(.25, .1, .5), (.5, .16, .85), (1.0, .08, .4), (1.25, .16, .8), (1.75, .1, .5), (2.25, .16, .75), (2.5, .1, .55), (3.0, .16, .85), (3.25, .08, .4), (3.75, .14, .7)]:
                if a < du:
                    gt += [(b + a + j * .008, d, m, v) for j, m in enumerate(sorted(hi))]
    g = font(s.notes(gt, "gtr"), s.n, 8, 28) + .5 * font(s.notes(gt, "gtr"), s.n, 0, 27)
    g = hp(comp(g / np.abs(g).max(), -22, 4, .003, .08), 420)
    g = peak(g, 2400, .9, 2)
    s.put("base", "guitar", verb(pan(st(g.mean(1)), -.55), .8, .1), -30)

    # ---- 弦乐和铺底 ----
    top = [(b, du * .98, max(h) + 12, .6) for b, du, _, h, _ in ch if int(b // 4) in cho]
    low = [(b, du * .98, sorted(h)[1] + 12, .5) for b, du, _, h, _ in ch if int(b // 4) in cho]
    stg = font(s.notes(top + low, "str", human=.001), s.n, 0, 48)
    s.put("base", "strings", s.duck(verb(width(hp(stg, 350), 1.3), 1.8, .3), .35, .2), -31)
    pad = s.play([(b, du * .99, m, .6) for b, du, _, h, _ in ch if int(b // 4) in list(range(0, V1)) + list(range(PRE, CH1)) + cho for m in h],
                 lambda m, d, v: synth(m, d, v, 6, 18, 1, 0, 900, 700, 1.2, .7, .12, .5, .8, .5), "pad", human=0)
    s.put("base", "pad", s.duck(verb(hp(pad, 220), 2.2, .3), .45, .24), -33)
    up = riser(s.t(B(CH1) - 1) - s.t(B(CH1) - 9), 500, 8000)
    f = s.buf()
    s.add(f, s.t(B(CH1) - 9), up), s.add(f, s.t(B(CH2) - 4), riser(s.t(4), 800, 9000, 1))
    s.put("drums", "riser", f, -34)

    # ---- 主旋律：青是弹拨的合成器加清音吉他，梅是会唱「啊」的那条 ----
    q = (L(HOOK_Q[:5], B(INTRO)) + L(VERSE_Q, B(V1), vel=.7) + L(PRE_Q, B(PRE), vel=.75) + L(HOOK_Q, B(CH1)) + L(HOOK_Q[:5], B(BRK), vel=.65) +
         L(HOOK2_Q, B(CH2)) + L(HOOK_Q[:5], B(OUT), vel=.6))
    m = (L(HOOK_M[:5], B(INTRO)) + L(VERSE_M, B(V1), vel=.7) + L(PRE_M, B(PRE), vel=.75) + L(HOOK_M, B(CH1)) + L(HOOK2_M, B(CH2)) +
         L([(8, .5, 2, 1), (8.5, .5, 1, 1), (9, 1.25, 6, 0), (10.5, 1, 7, 0), (11.5, 3.5, 1, 1)], B(OUT), vel=.6))
    s.put("qing", "lead_q", q_young(s, q), -19)
    s.put("mei", "lead_m", m_young(s, m), -19)

    # ---- 合：副歌里的三度，加一条高处的对旋律 ----
    hm = L(HOOK_H, B(CH1), vel=.6) + L(HOOK_H, B(CH2), vel=.65)
    hn = s.notes(hm, "he")
    hv = vox_line(hn, ["u", "o", "a", "o"], s.n, .05, (5.4, 16, .3), .06, .03, .15, 5, 4, 14)
    s.put("he", "harm", verb(width(hp(hv, 260), 1.6), 2.0, .35), -27)
    bell = [(b + a, .4, mm + 12, v) for b, du, _, h, _ in ch if int(b // 4) in cho for a, mm, v in zip((.25, 1.0, 1.75, 2.5, 3.25), (h * 2), (.7, .5, .6, .5, .6)) if a < du]
    s.put("he", "bell", verb(pingpong(s.play(bell, lambda mm, d, v: fm(mm, .5, v, 3.0, 1.0, .2, .7, .3, .2), "bell"), s.t(.5), .4, .3), 2, .3), -33)

    # ---- 夜：鼓撤了以后顶上来的一层 ----
    ng = [(b + a, 1.4, mm + 12, .5) for b, du, _, h, _ in ch for a, mm in zip(np.arange(0, du, 1.0), h)]
    nn = s.play(ng, lambda mm, d, v: fm(mm, 1.2, v, 1.0, .7, .5, 1.4, .5, .22), "ng", late=.006)
    np_ = s.play([(b, du, mm, .6) for b, du, _, h, _ in ch for mm in h], lambda mm, d, v: synth(mm, d, v, 5, 12, 1, 0, 600, 200, 1, .7, .4, .5, .9, .9), "np", human=0)
    s.put("night", "night", verb(nn / np.abs(nn).max() * .8 + hp(np_, 200) / np.abs(np_).max(), 2.6, .4, 5000), -27)
    s.arc([(0, -1.5), (V1, -3), (PRE, -2), (CH1, 0), (BRK, -3), (CH2, .3), (OUT, -2)])
    s.bloom([(CH1, BRK), (CH2, OUT)], 5, 4, 4)
    return s


def _pad(x, like):
    y = np.zeros_like(like)
    k = min(len(x), len(like))
    y[:k] = x[:k]
    return y


SECTIONS = [("intro", INTRO), ("verse", V1), ("pre", PRE), ("chorus", CH1), ("break", BRK), ("chorus2", CH2), ("outro", OUT)]
