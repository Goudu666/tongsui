"""teen2《下课铃》：独立摇滚，164 BPM，56 小节。两把吉他、一套真鼓。跑着下楼的那种快，跟《车棚后面》换着放。

青是左手边那把一颗一颗拨的亮吉他，梅是一直拖着不断的过载吉他：一个抛，一个接着往上托。"""
from . import layers
from .band import *
from .palette import night
from .theme import *

INTRO, V1, PRE, CH1, BRK, CH2, OUT = 0, 8, 16, 20, 36, 40, 56
BARS = 60
VER = [["D"], ["A/C#"], ["Bm7"], ["Gadd9"]]
CHO = [["Gmaj7"], ["Asus4"], ["F#m"], ["Bm"], ["Gmaj7"], ["A"], ["D"], ["D/F#"]]
CHO2 = [["Gmaj7"], ["Asus4"], ["F#m"], ["Bm"], ["Em9"], ["A"], ["D"], ["D"]]
# 副歌：第一句从最高处往下掉两级一台阶，第二句够到再上头的 5'，落回 1'
CQ = [(0, 1, 3, 1), (1, .5, 3, 1), (1.5, .5, 2, 1), (2, .5, 1, 1), (2.5, 1, 6, 0), (3.5, 1.5, 2, 1), (5, .5, 1, 1), (5.5, .5, 7, 0), (6, 1.5, 5, 0),
      (8, .5, 7, 0), (8.5, .5, 5, 0), (9, .5, 7, 0), (9.5, 2, 2, 1), (11.5, 3.5, 1, 1)]
CM = [(16, 1, 3, 1), (17, .5, 3, 1), (17.5, .5, 2, 1), (18, .5, 1, 1), (18.5, 1, 2, 1), (19.5, 1, 3, 1), (20.5, .5, 5, 1), (21, 1.5, 5, 1), (22.5, 1, 2, 1),
      (23.5, 1, 3, 1), (24.5, .5, 2, 1), (25, 4.5, 1, 1)]
CQ2 = CQ[:9] + [(8, .5, 7, 0), (8.5, .5, 5, 0), (9, .5, 7, 0), (9.5, 1, 2, 1), (10.5, 1, 5, 1), (11.5, 3.5, 3, 1)]
CM2 = CM[:9] + [(23.5, 1, 3, 1), (24.5, .5, 2, 1), (25, 5.5, 1, 1)]
VQ = [(.5, .5, 3, 0), (1, .5, 3, 0), (1.5, .5, 5, 0), (2, 1, 6, 0), (3, .5, 5, 0), (3.5, 2, 5, 0), (6, .5, 3, 0), (6.5, 1, 2, 0)]
VM = [(8.5, .5, 2, 0), (9, .5, 2, 0), (9.5, .5, 3, 0), (10, 1, 5, 0), (11, .5, 3, 0), (11.5, 3, 2, 0)]
PQ = [(0, 1.5, 5, 0), (1.5, .5, 6, 0), (2, 2, 1, 1), (8, 1.5, 6, 0), (9.5, .5, 7, 0), (10, 2, 1, 1)]
PM = [(4, 1.5, 7, 0), (5.5, .5, 1, 1), (6, 2, 2, 1), (12, 1.5, 1, 1), (13.5, 2, 2, 1)]


def build():
    s = Song(164, BARS, name="teen2", human=.004)
    B = lambda b: b * 4
    ch = (chords([["Dsus2"], ["Asus4"], ["Bm7"], ["Gadd9"]] * 2, 0) + chords(VER * 2, B(V1)) + chords([["Em7"], ["F#m7"], ["Gadd9"], ["Asus4"]], B(PRE)) + chords(CHO + CHO2, B(CH1)) +
          chords([["Bm7"], ["Gadd9"], ["Dsus2"], ["Asus2"]], B(BRK)) + chords(CHO + CHO2, B(CH2)) + chords([["Gadd9"], ["Asus4"], ["D"], ["D"]], B(OUT)))
    cho = [b for b in range(CH1, BRK)] + [b for b in range(CH2, OUT)]

    ev = merge(
        groove(range(4, V1 - 1), {"k": "9..5.8..", "s": "..9...9.", "h": "85858585"}),
        fill(V1 - 1, 0),
        groove(range(V1, PRE), {"k": "9..5.8..", "s": "..8...9.", "h": "74747474"}),
        groove(range(PRE, CH1 - 1), {"k": "9.9.9.9.", "t3": "7.7.7.77", "s": "......7."}), fill(CH1 - 1, 1),
        groove([b for b in cho if b % 2 == 0 and b not in (CH1 + 7, BRK - 1, OUT - 1)], {"k": "9.68..8.", "s": "..9...9.", "o": "8.7.8.7."}),
        groove([b for b in cho if b % 2 and b not in (CH1 + 7, BRK - 1, OUT - 1)], {"k": "9..8.8.6", "s": "..9...9.", "o": "8.7.8.7."}),
        fill(CH1 + 7, 0), fill(BRK - 1, 1), fill(OUT - 1, 0),
        groove(range(BRK, CH2 - 1), {"rim": "..7...7.", "h": "53535353", "k": "7......."}), fill(CH2 - 1, 1),
        groove([OUT, OUT + 1], {"k": "9..8.8..", "s": "..9...9.", "o": "8.7.8.7."}), {"k": [(B(OUT + 2), 1)], "c": [(B(b), v) for b, v in ((V1, .6), (CH1, 1), (CH1 + 8, .9), (CH2, 1), (CH2 + 8, .9), (OUT, .9), (OUT + 2, 1))],
                                                                                             "c2": [(B(b), .8) for b in (4, CH1, CH2, OUT + 2)]})
    s.kicks = sorted(x for x, _ in ev["k"])
    s.put("drums", "kit", drums(s, ev, room=.3, squash=.5), -16)

    bs = []
    for i, (b, du, r, h, nm) in enumerate(ch):
        bar = int(b // 4)
        nx = ch[i + 1][2] if i + 1 < len(ch) else r
        if bar < 4 or bar >= OUT + 2:
            bs += [(b, 7, r, .9)] if bar == OUT + 2 else []
        elif BRK <= bar < CH2:
            bs += [(b, 3.8, r + 12 if r < 33 else r, .7)]
        else:
            bs += [(b + k * .5, .46, r if k < 7 else (nx - 1 if nx > r else nx + 1 if nx < r else r + 7), 1 if k % 2 == 0 else .8) for k in range(8)]
    s.put("base", "bass", pbass(s, bs, dirt=2.0, pick=.4), -16.8)

    low = strum(bars_of(ch, set(range(V1, PRE))), "x.x.x.xx", .6, strings=(0, 3)) + strum(bars_of(ch, set(range(PRE, CH1))), "DDDDDDDD", .7, strings=(0, 3))
    s.put("base", "chug", guitars(s, low, "chug", "crunch", .5, damp=.25), -23)
    big = strum(bars_of(ch, set(cho) | {OUT, OUT + 1, OUT + 2, OUT + 3} | set(range(4, V1))), "D.DUDUDU", .85)
    big = [x for x in big if x[0] < B(OUT + 2) or x[0] < B(OUT + 2) + .3]
    big = [(a, 7.5, *r) if a >= B(OUT + 2) else (a, *[d], *r) for a, d, *r in big]
    s.put("base", "wall", guitars(s, big, "wall", "crunch", .7, drive=2), -19.2)
    jan = picking(bars_of(ch, set(range(0, OUT))), "b3214312", .7, .5, 1.4)
    s.put("base", "jangle", verb(pingpong(pan(amp(di(s, jan, "jan", .9), "clean"), .35), s.t(.75), .3, .25), 1.6, .22), -25)

    q = (L(HOOK_Q[:5], 0, vel=.7) + L(VQ, B(V1), vel=.75) + L(VQ, B(V1 + 4), vel=.75) + L(PQ, B(PRE), vel=.8) + L(CQ, B(CH1)) + L(CQ2, B(CH1 + 8)) +
         L(HOOK_Q[:5], B(BRK), vel=.65) + L(CQ, B(CH2)) + L(CQ2, B(CH2 + 8)) + L(HOOK_Q[:4] + [(3.5, 4, 1, 1)], B(OUT), vel=.75))
    m = (L(HOOK_M[:5], 0, vel=.7) + L(VM, B(V1), vel=.75) + L(VM, B(V1 + 4), vel=.75) + L(PM, B(PRE), vel=.8) + L(CM, B(CH1)) + L(CM2, B(CH1 + 8)) +
         L(HOOK_M[:5], B(BRK), vel=.6) + L(CM, B(CH2)) + L(CM2, B(CH2 + 8)) + L([(8, 7, 3, 1)], B(OUT), vel=.7))
    qd = [(a, d * .97, mm, v, -1.0 if d >= 1.5 else 0.0) for a, d, mm, v in q]
    a1 = amp(di(s, qd, "lead", .9, 0, damp=.06), "crunch", -4) + .5 * amp(di(s, [(a, d, mm + 12, v, 0.0) for a, d, mm, v, _ in qd], "lead8", .8, 1), "clean")
    s.put("qing", "lead_q", verb(pingpong(pan(comp(st(a1), -20, 3, .006, .1), -.15), s.t(.75), .32, .22), 1.5, .2), -16.8)
    md = [(a, d * 1.02, mm, v, -2.0 if d >= 1 else 0.0) for a, d, mm, v in m]
    n = s.notes([x[:4] for x in md], "lm")
    body_ = font([(a, d, mm, .9, *((-1.5,) if d > .5 else ())) for a, d, mm, v in n], s.n, 0, 29, vib=(5.4, 22, .22), slide_t=.05).mean(1)
    a2 = amp(norm_(di(s, md, "lm", .5, 2, damp=.03, t60=9) + .8 * norm_(body_)), "drive", -4)
    s.put("mei", "lead_m", verb(pingpong(pan(comp(st(a2), -22, 3, .006, .12), .15), s.t(.75), .35, .25), 1.8, .24), -16.8)

    hm = L([(b, d, *{3: (1, 1), 2: (7, 0), 1: (6, 0), 6: (3, 0), 7: (5, 0), 5: (3, 0)}[g]) if o < 1 or g != 5 else (b, d, 3, 1) for b, d, g, o in CQ + CM], B(CH1 + 8), vel=.6)
    hm += [(a + B(CH2 - CH1 - 8), d, mm, v) for a, d, mm, v in hm] + [(a + B(CH2 - CH1), d, mm, v) for a, d, mm, v in hm]
    hv = font(s.notes(hm, "he"), s.n, 0, 27, vib=(5.2, 12, .3)).mean(1)
    s.put("he", "harm", verb(width(chorus(pan(amp(hv, "crunch", -3), -.4) + pan(amp(np.roll(hv, 700), "crunch", -3, 1), .4)), 1.3), 1.8, .3), -25)
    layers.arp(s, ch, (0, 27), -28)
    night(s, ch, -26)
    s.warm(3, -4, 1.5)
    s.arc([(0, -3), (4, -.5), (V1, -2.5), (PRE, -1.2), (CH1, 0), (BRK, -3.5), (CH2, .4), (OUT, 0)])
    s.bloom([(CH1, BRK), (CH2, OUT)], 2.5, 1.5, 1)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("pre", PRE), ("chorus", CH1), ("break", BRK), ("chorus2", CH2), ("outro", OUT)]
