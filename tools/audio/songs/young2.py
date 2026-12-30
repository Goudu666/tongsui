"""young2《末班车》：八六拍的灵魂慢歌，64 BPM，22 小节。管风琴、清音吉他一颗一颗滚三连音、真鼓、萨克斯。

《压马路》是两个人出去玩的那一面，这首是送到楼下还不想走的那一面。"""
from . import layers
from .band import *
from .palette import night
from .real import suitcase
from .theme import *

INTRO, V1, CH1, BRG, CH2, OUT = 0, 2, 10, 14, 16, 20
BARS = 22
T = 1 / 3
VER = [["D", "F#7"], ["Bm7", "D"], ["Gmaj7", "Gm6"], ["D/F#", "A7sus4"]]
CHO = [["Gmaj7", "A"], ["F#m7", "Bm7"], ["Em9", "A7sus4"], ["D", "D"]]
CHOB = [["Gmaj7", "A"], ["F#m7", "Bm7"], ["Em9", "Gm6"], ["D", "D"]]
# 每拍三连音，句子从弱的那一格起，拖到下一拍上
VQ = [(2 * T, T, 3, 0), (1, 2 * T, 5, 0), (1 + 2 * T, T, 5, 0), (2, 1 + T, 3, 0), (3 + T, T, 3, 0), (3 + 2 * T, T, 2, 0), (4, 1 + T, 1, 0), (5 + T, T, 2, 0), (5 + 2 * T, T, 3, 0), (6, 1.5, 3, 0)]
VM = [(8 + 2 * T, T, 6, 0), (9, 2 * T, 5, 0), (9 + 2 * T, T, 6, 0), (10, 1 + T, 1, 1), (11 + T, T, 7, 0), (11 + 2 * T, T, 6, 0), (12, 1 + T, 6, 0), (13 + T, T, 5, 0), (13 + 2 * T, T, 3, 0), (14, 1.6, 5, 0)]
CQ = [(0, T, 6, 0), (T, T, 7, 0), (2 * T, T, 1, 1), (1, 1, 3, 1), (2, T, 2, 1), (2 + T, T, 1, 1), (2 + 2 * T, 1, 5, 0), (3 + 2 * T, T, 5, 0), (4, 2 * T, 7, 0), (4 + 2 * T, 1, 5, 0), (6, 1.4, 1, 1)]
CM = [(8, T, 5, 0), (8 + T, T, 6, 0), (8 + 2 * T, T, 1, 1), (9, 1, 5, 1), (10, 2 * T, 3, 1), (10 + 2 * T, T, 2, 1), (11, 2 * T, 2, 1), (11 + 2 * T, T, 1, 1), (12, 3, 1, 1)]
CMB = CM[:4] + [(10, 1, 2, 1), (11, 2 * T, 2, 1), (11 + 2 * T, T, 1, 1), (12, 3, 1, 1)]


def build():
    s = Song(64, BARS, name="young2", human=.008)
    B = lambda b: b * 4
    ch = chords([["Gmaj7", "A7sus4"], ["D", "A7sus4"]], 0) + chords(VER * 2, B(V1)) + chords(CHO, B(CH1)) + chords([["Bm7", "E7"], ["Gmaj7", "A7sus4"]], B(BRG)) + chords(CHOB, B(CH2)) + chords([["Gmaj7", "Gm6"], ["D", "D"]], B(OUT))
    cho = set(range(CH1, BRG)) | set(range(CH2, OUT))
    g12 = lambda bars, p: groove(bars, p, step=T)
    ev = merge(g12(range(V1, V1 + 4), {"k": "8.....7....5", "rim": "...7.....7..", "h": "6.36.36.36.3"}),
               g12(range(V1 + 4, CH1 - 1), {"k": "8....67....5", "s": "...7.....8..", "h": "635635635635"}),
               g12([CH1 - 1], {"k": "8.....7.....", "s": "...7.....678", "h": "635635......", "t2": "......7.7..."}),
               g12([b for b in cho if b not in (BRG - 1, OUT - 1)], {"k": "9....68...56", "s": "...8.....9..", "r": "746746746746", "bell": "............"}),
               g12([BRG - 1, OUT - 1], {"k": "9....68.....", "s": "...8.....7.8", "r": "746746......", "t1": "......7.6...", "t3": "..........8."}),
               g12([BRG], {"k": "7...........", "h": "6..5..6..5..", "rim": "...6.....6.."}), g12([BRG + 1], {"k": "7.....7.....", "s": "......345678", "h": "6..5........"}),
               g12([OUT], {"k": "7.....6.....", "rim": "...6.....6..", "h": "6..5..6..5.."}),
               {"c2": [(B(CH1), .8), (B(CH2), .95), (B(OUT + 1), .6)], "c": [(B(CH2 + 2), .7)], "k": [(B(OUT + 1), .6)]})
    s.kicks = sorted(x for x, _ in ev["k"])
    s.put("drums", "kit", drums(s, ev, room=.38, rt=.8, squash=.3), -19)
    bs = []
    for i, (b, du, r, h, nm) in enumerate(ch):
        nx = ch[i + 1][2] if i + 1 < len(ch) else r
        r2 = r if r > 29 else r + 12
        if int(b // 4) < V1 or b >= B(OUT + 1):
            bs += [(b, du * .95 if b < B(OUT + 1) else 3.5, r2, .8)] if b != B(OUT + 1) + 2 else []
            continue
        bs += [(b, 1.25, r2, .95), (b + 1 + 2 * T, .28, r2 + (7 if r2 < 34 else -5), .6)] + ([(b + T * 5, .3, nx + (12 if nx < 30 else 0) + (1 if nx < r else -1), .6)] if i % 2 else [])
    s.put("base", "bass", pbass(s, bs, dirt=1.4, pick=.15), -17.5)
    ar = picking(bars_of(ch, set(range(0, OUT + 1))), "b32123", .7, T, 1.1) + strum([(B(OUT + 1), 4, "D6/9")], "d.......", .6)
    g = amp(di(s, ar, "arp", .7), "chump", -6)
    trem = 1 - .28 * (.5 + .5 * np.sin(TAU * 64 / 60 * 3 * np.arange(s.n) / SR))
    s.put("base", "guitar", verb(pan(g * trem, -.5), 1.6, .25), -24)
    ck = strum(bars_of(ch, cho), ".....", .6, step=1) + [(b + 1 + j * .01, .16, m + 12, .7, 0, False) for b, du, _, h, _ in ch if int(b // 4) in cho for j, m in enumerate(h[-3:])]
    s.put("base", "chop", verb(pan(amp(di(s, sorted(ck), "ck", .8, 1), "clean"), .55), 1.0, .18), -26)
    og = [(b, du * .98, m, .7) for b, du, _, h, _ in ch if int(b // 4) >= V1 + 4 or int(b // 4) < V1 for m in h]
    slow, quick = organ(s, og, "org", 16, False), organ(s, og, "org", 16, True)
    e = np.zeros(s.n)
    for c in (CH1, CH2):
        e[int(s.t(B(c) - 1) * SR):int(s.t(B(c) + (16 if c == CH2 else 15)) * SR)] = 1
    e = uniform_filter1d(e, n_of(.9))[:, None]                                    # 进副歌前拨一下开关，喇叭慢慢转快
    s.put("base", "organ", s.auto(lp(slow * (1 - e) + quick * e, 5500), [(0, 0), (B(CH1) - 2, -1), (B(CH1), 1.5), (B(BRG), 0), (B(CH2), 2), (B(OUT), 0), (B(BARS), -2)]), -21.5)
    pn = [(b + k * T, .9 if k % 3 == 0 else .3, m, (.72 if k % 6 == 0 else .55) if k % 3 == 0 else .4) for b, du, _, h, _ in ch if b < B(OUT + 1) for k in range(int(round(du / T))) if k % 3 != 1 for m in (h[-3:] if k % 3 == 0 else h[-2:])]
    s.put("base", "ep", verb(suitcase(s, pn), 1.4, .2), -20.5)
    sg = [(b, du * 1.0, m + 12, .55) for b, du, _, h, _ in ch if int(b // 4) in cho or int(b // 4) in (BRG, BRG + 1) for m in h[1:]]
    s.put("base", "strings", verb(width(hp(font(s.notes(sg, "sg", human=0), s.n, 0, 49), 280), 1.3), 2.4, .35), -25.5)

    q = L([(2, T, 3, 0), (2 + T, T, 5, 0), (2 + 2 * T, 1 + T, 6, 0), (4, T, 2, 1), (4 + T, 1.5, 1, 1)], 0, vel=.6) + L(VQ, B(V1), vel=.7) + L(VQ, B(V1 + 4), vel=.75) + L(CQ, B(CH1)) + L(CQ, B(CH2), vel=.85) + L([(0, 1, 3, 1), (1, T, 2, 1), (1 + T, 2 * T, 1, 1), (2, 2, 2, 1), (4, 3.5, 1, 1)], B(OUT), vel=.55)
    m = L(VM, B(V1), vel=.7) + L(VM, B(V1 + 4), vel=.75) + L(CM, B(CH1)) + L([(0, 1.5, 1, 1), (1 + 2 * T, T, 2, 1), (2, 1.5, 3, 1), (4, 1, 2, 1), (5, T, 1, 1), (5 + T, 2 * T, 2, 1), (6, 1.6, 5, 1)], B(BRG), vel=.75) + L(CMB, B(CH2), vel=.85) + L([(4 + 2 * T, 3, 5, 0)], B(OUT), vel=.5)
    qd = [(a, d, mm, v, -1.0 if d >= 1 else 0.0) for a, d, mm, v in q]
    lead = amp(di(s, qd, "lead", .55, 0, damp=.08), "chump", 2)
    s.put("qing", "lead_q", verb(pingpong(pan(comp(st(lead), -20, 3, .008, .12), -.12), s.t(1), .3, .16), 1.7, .24), -15.8)
    sx = bow(s, m, "sax", 66, 0, 2.5, .02)
    s.put("mei", "lead_m", verb(pingpong(pan(comp(peak(sx, 500, .8, -1.5), -20, 2.5, .01, .12), .12), s.t(1), .28, .14), 1.9, .26), -15.8)
    ooh = under(CQ + CM, B(CH1))
    ooh = ooh + [(a + B(CH2 - CH1), d, mm, v) for a, d, mm, v in ooh]
    s.put("he", "ooh", verb(width(hp(font(s.notes(ooh, "ooh"), s.n, 0, 53, vib=(5, 12, .3)), 250), 1.5), 2.2, .35), -25)
    # 十二轮：铜管接话，手鼓垫一层
    layers.reply(s, ch, [x[:4] for x in q + m], (0, 61), -21, step=1 / 3)
    layers.handdrum(s, -21, triplet=True)
    night(s, ch, -26, rt=2.8)
    s.warm(2.5, -3.5, .5)
    s.arc([(0, -2.5), (V1, -2.5), (V1 + 4, -1.8), (CH1, 0), (BRG, -2), (CH2, .6), (OUT, -2)])
    s.bloom([(CH1, BRG), (CH2, OUT)], 3, 2, 2)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("bridge", BRG), ("chorus2", CH2), ("outro", OUT)]
