"""lantern《放灯》：后摇，76 BPM，24 小节 76 秒。一把吉他带着长回声起头，一层一层往上堆，第十四小节整片亮起来。没有人唱，河灯和雪都走得慢。"""
from . import layers, live
from .band import *
from .theme import *

INTRO, V1, CH1, OUT = 0, 4, 14, 22
BARS = 24
PLACE = {"scenes": ["lantern", "snowtown"]}
A = [["Dsus2"], ["Dsus2"], ["Bm11"], ["Gmaj7"]]
C = [["Gmaj7"], ["D/F#"], ["Bm7"], ["Asus4"], ["Gmaj7"], ["D/F#"], ["Em9"], ["Asus4"]]
Q1 = [(0, 2, 3, 0), (2, 1, 5, 0), (3, 3, 6, 0), (8, 2, 3, 0), (10, 1, 5, 0), (11, 2, 1, 1), (13, 2.5, 6, 0)]
M1 = [(6, 1, 5, 0), (7, 1, 3, 0), (12, 3.5, 2, 1)]
CQ = [(0, 1.5, 3, 1), (1.5, .5, 2, 1), (2, 2, 1, 1), (4, 1.5, 2, 1), (5.5, .5, 1, 1), (6, 2, 6, 0), (16, 1.5, 3, 1), (17.5, .5, 5, 1), (18, 2, 3, 1), (20, 1.5, 2, 1), (21.5, .5, 1, 1), (22, 2, 2, 1)]
CM = [(8, 1.5, 1, 1), (9.5, .5, 2, 1), (10, 1.5, 3, 1), (11.5, .5, 2, 1), (12, 1.5, 2, 1), (13.5, .5, 1, 1), (14, 2, 5, 0), (24, 1.5, 3, 1), (25.5, .5, 2, 1), (26, 1.5, 3, 1), (27.5, .5, 5, 1), (28, 3.8, 5, 1)]


def build():
    s = Song(76, BARS, name="lantern", human=.006)
    B = lambda b: b * 4
    ch = chords(A, 0) + chords(A + A + [["Em9"], ["Asus4"]], B(V1)) + chords(C, B(CH1)) + chords([["Gmaj7"], ["Dsus2"]], B(OUT))
    full = range(CH1, OUT)
    g8 = lambda bars, p: groove(bars, p, step=.25)
    ev = merge(g8(range(V1 + 4, V1 + 8), {"k": "6.....5.........", "t3": "............4..5"}), g8(range(V1 + 8, CH1), {"t3": "5.5.5.5.6.6.6.6.", "t2": "....5...6...6.7.", "k": "7...7...8...8..."}),
               g8([CH1 - 1], {"s": "........45566789"}), g8([b for b in full if b not in (CH1 + 3, OUT - 1)], {"k": "9.....7.8.7.....", "s": "....9.......9...", "r": "8.5.7.5.8.5.7.5."}),
               g8([CH1 + 3, OUT - 1], {"k": "9.....7.8.......", "s": "....9.......6789", "r": "8.5.7.5.8.......", "t1": "........78......", "t3": "..........78...."}),
               {"c": [(B(CH1), 1), (B(CH1 + 4), .95), (B(OUT), .8)], "c2": [(B(CH1), .9), (B(CH1 + 2), .6), (B(CH1 + 6), .6), (B(OUT), .7)], "k": [(B(OUT), .8)]})
    s.kicks = sorted(x for x, _ in ev["k"])
    s.put("drums", "kit", drums(s, ev, room=.6, rt=1.3, squash=.5, tune=-1), -19)
    cy = s.buf()
    for at, beats, g in ((CH1, 8, 1.0), (V1 + 4, 4, .35), (CH1 + 4, 3, .6)):                    # 倒着的镲，吸一口气
        x = rev(live.sfz([(0, 4, 57, .9)], n_of(6), live.KIT, [(101, 0), (103, 40), (105, 110), (107, 60)]) if live.ready() else one_shot("crash20i__crash"), s.t(beats))
        s.add(cy, s.t(B(at)) - len(x) / SR, x, g)
    s.put("drums", "swell", verb(cy, 2, .3), -27)

    s.put("base", "bass", pbass(s, [(b + k, .98, (r if r > 29 else r + 12), .8 if k else .95) for b, du, r, _, _ in ch for k in (range(4) if int(b // 4) in full else (0,)) if V1 + 4 <= b // 4 < BARS]
                                + [(b, 3.9, r if r > 29 else r + 12, .8) for b, du, r, _, _ in ch if V1 + 4 <= b // 4 < CH1 or b >= B(OUT)], dirt=1.5), -18.5)
    d8 = s.t(.75)
    ar = picking(bars_of(ch, set(range(0, OUT + 2))), "b.3.2.1.3.2.b.2.", .75, .25, 2.5)
    g = amp(di(s, ar, "arp", .85, damp=.06, t60=7), "clean", -4)
    s.put("base", "arp", verb(width(pingpong(pan(g, -.2), d8, .5, .55, 5500, 300, 8), 1.3), 3.2, .4, 6500), -23.5)
    # 远处那把：一个音用拨片飞快地来回拨，泡在混响里，像一片光
    tr = []
    for b, du, _, h, _ in ch:
        bar = int(b // 4)
        if bar >= V1 + 4:
            m = max(h) + (12 if bar in full and max(h) < 67 else 0)
            tr += [(b + k / 6, .16, m, .45 + .25 * ((k % 6) == 0) + .1 * np.sin(k / 3)) for k in range(int(du * 6))]
    tz = amp(di(s, [(a, d, m, v, 0, False) for a, d, m, v in tr], "tr", .7, 1), "crunch", -3)
    s.put("base", "tremolo", s.auto(verb(pingpong(pan(tz, .45), d8, .5, .5), 4.0, .8, 6000), [(0, -20), (B(V1 + 4), -12), (B(CH1) - .1, 0), (B(OUT), 0), (B(BARS), -10)]), -25.5)
    wall = strum(bars_of(ch, set(full)), "DUDUDUDUDUDUDUDU", .7, step=.25)
    s.put("base", "wall", verb(guitars(s, wall, "wl", "drive", .5, 1.0, -3), 2.6, .35, 5500), -22.5)
    pad = font(s.notes([(b, du * 1.02, m + o, .6) for b, du, _, h, _ in ch for m in h[1:] for o in ((0, 12) if int(b // 4) in full else (0,))], "st", human=0), s.n, 0, 49)
    s.put("base", "strings", s.auto(verb(width(hp(pad, 220), 1.4), 3.5, .5), [(0, -6), (B(V1), -4), (B(CH1) - .1, 0), (B(BARS), -3)]), -26)
    pn = [(b + x, 2.2, m, v) for b, du, _, h, _ in ch if b >= B(V1) for x, m, v in ((0, h[0], .5), (0, h[-1] + 12, .55), (2, h[-2] + 12, .4))]
    s.put("base", "piano", verb(font(s.notes(pn, "pn"), s.n, 8, 0), 3.2, .5), -24)
    gl = [(b + x, .8, h[-1 - j] + 24, .5) for b, du, _, h, _ in ch if int(b // 4) in full for x, j in ((.5, 0), (1.5, 1), (2.5, 0), (3.25, 2))]
    s.put("base", "bells", verb(pan(font(s.notes(gl, "gl"), s.n, 0, 9), -.3), 3, .5), -31)

    q = L(Q1, 0, vel=.55) + L(Q1, B(V1), vel=.6) + L(Q1, B(V1 + 4), vel=.7) + L([(0, 2, 1, 1), (2, 2, 2, 1), (4, 1.5, 3, 1), (5.5, 2.4, 2, 1)], B(V1 + 8), vel=.75) + L(CQ, B(CH1)) + L([(0, 1.5, 3, 1), (1.5, .5, 2, 1), (2, 5.5, 1, 1)], B(OUT), vel=.55)
    m = L(M1, B(V1), vel=.6) + L(M1, B(V1 + 4), vel=.7) + L(CM, B(CH1))
    qd = [(a, d * 1.05, mm, v, -1.0 if d >= 1.5 else 0.0) for a, d, mm, v in q]
    lead = amp(di(s, qd, "ld", .6, 0, damp=.03, t60=9), "crunch", -2)
    s.put("qing", "q", verb(pingpong(pan(comp(st(lead), -22, 3, .008, .15), -.12), d8, .45, .35), 3.0, .4), -17)
    mh = s.notes(m + [(a, d, mm + 12, v) for a, d, mm, v in m if a >= B(CH1)], "vn", human=0)
    far = norm_(font(s.notes(m, "hn"), s.n, 0, 60)) + .5 * norm_(font(mh, s.n, 0, 48)) if live.ready() else norm_(bow(s, m, "vc", 42, 0, 2))     # 圆号，后头跟着一片弦乐
    s.put("mei", "m", verb(pingpong(pan(far, .12), d8, .35, .2), 3.0, .4), -17)
    # 十二轮：马林巴走分解和弦，高潮里两个人声按住和弦
    layers.arp(s, ch, (0, 12), -22.7, lo=60, p=.45, name="marimba", shape=(0, 2, 1, 3, 2, 4, 3, 1))
    layers.oohs(s, ch, full, -22.7)
    s.warm(4, -4.5, 2)
    s.arc([(0, -5), (V1, -4), (V1 + 4, -2.8), (V1 + 8, -1.6), (CH1, 0), (OUT, -3)])
    s.bloom([(CH1, OUT)], 3, 1.5, 1)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("outro", OUT)]
