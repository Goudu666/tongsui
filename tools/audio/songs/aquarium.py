"""aquarium《水底下》：梦泡流行（dream pop），84 BPM，24 小节 69 秒。隔着玻璃的时候高音全闷在水里，走进海底隧道那一下整片亮开；钟琴像气泡一串一串往上冒。"""
from . import layers, live
from .band import *
from .theme import *
from .voice import sing

INTRO, V1, CH1, OUT = 0, 3, 11, 21
BARS = 24
PLACE = {"scenes": ["aquarium"]}
VER = [["Gmaj9"], ["A13sus"], ["Dmaj9"], ["Bm9"], ["Gmaj9"], ["A13sus"], ["Em9"], ["A13sus"]]
CHO = [["Gmaj9"], ["D/F#"], ["Em9"], ["A13sus"], ["Gmaj9"], ["D/F#"], ["Em9", "A13sus"], ["Bm9"], ["Gmaj9", "A13sus"], ["Dmaj9"]]
VQ = [(0, 1.5, 3, 0), (1.5, .5, 5, 0), (2, 1.75, 6, 0), (4, 1, 5, 0), (5, .5, 3, 0), (5.5, 2, 2, 0), (16, 1.5, 3, 0), (17.5, .5, 5, 0), (18, 1.75, 2, 1), (20, 1, 1, 1), (21, .5, 6, 0), (21.5, 2, 5, 0)]
VM = [(8, 1.5, 6, 0), (9.5, .5, 5, 0), (10, 1.75, 3, 0), (12, 1, 2, 1), (13, .5, 1, 1), (13.5, 2, 6, 0), (24, 1.5, 6, 0), (25.5, .5, 7, 0), (26, 1.75, 5, 0), (28, 1, 6, 0), (29, .5, 5, 0), (29.5, 2, 6, 0)]
CQ = [(0, 1.5, 2, 1), (1.5, .5, 3, 1), (2, 1.75, 5, 1), (4, 1.5, 3, 1), (5.5, .5, 2, 1), (6, 1.75, 1, 1), (16, 1.5, 2, 1), (17.5, .5, 3, 1), (18, 1.75, 5, 1), (20, 1, 3, 1), (21, .5, 5, 1), (21.5, 2, 6, 1), (32, 1, 3, 1), (33, 1, 2, 1), (34, 1, 2, 1), (35, 1, 6, 0)]
CM = [(8, 1.5, 1, 1), (9.5, .5, 6, 0), (10, 1.75, 2, 1), (12, 1.5, 3, 1), (13.5, .5, 2, 1), (14, 1.75, 6, 0), (24, 1, 2, 1), (25, 1, 5, 1), (26, 1, 3, 1), (27, .75, 2, 1), (28, 3.5, 1, 1), (36, 3.5, 5, 0)]


def build():
    s = Song(84, BARS, swing=.06, name="aquarium", human=.008)
    B = lambda b: b * 4
    ch = chords([["Gmaj9"], ["A13sus"], ["Gmaj9"]], 0) + chords(VER, B(V1)) + chords(CHO, B(CH1)) + chords([["Gmaj9"], ["A13sus"], ["Dmaj9"]], B(OUT))
    cho = set(range(CH1, OUT))
    g = lambda bars, p: groove(bars, p, step=.25)
    play = [b for b in range(V1, OUT) if b != CH1 - 1]
    ev = merge(g([b for b in play if b % 2 == 0], {"k": "9.......4.6.....", "s": "........8.......", "h": "4.3.4.3.4.3.4.3."}), g([b for b in play if b % 2], {"k": "9.....5.........", "s": "........8.....2.", "h": "4.3.4.3.4.3.4.35"}),
               g(sorted(cho), {"r": "5...4...5...4...", "sh": "3.4.3.4.3.4.3.4."}), g([CH1 - 1], {"k": "8...............", "t2": "............6.7.", "t3": "..............78"}),
               {"c": [(B(CH1), .5), (B(CH1 + 8), .4), (B(OUT), .4)], "k": [(B(OUT), .7)]})
    s.kicks = sorted(x for x, _ in ev["k"])
    kit = drums(s, ev, room=.4, rt=1.4, squash=.4, tune=-1)
    s.put("drums", "kit", kit, -20)

    bs = []
    for i, (b, du, r, h, nm) in enumerate(ch):
        r2 = r if r > 29 else r + 12
        if b < B(1):
            continue
        nx = ch[i + 1][2] if i + 1 < len(ch) else r
        nx = nx if nx > 29 else nx + 12
        if b >= B(OUT) or b < B(V1):
            bs += [(b, du * .95, r2, .75)]
        else:
            bs += [(b, 1.8 if du == 4 else 1.4, r2, .9)] + ([(b + 2.5, .9, r2, .7), (b + 3.5, .45, nx + (2 if r2 > nx else -2), .6)] if du == 4 else [(b + 1.5, .4, r2 + 7 if r2 < 36 else r2 - 5, .6)])
    s.put("base", "bass", pbass(s, bs, dirt=1.1), -14.5)
    # 两把清音电吉他，合唱效果器加长混响，一左一右地泡着
    gl = picking(bars_of(ch, set(range(0, OUT + 2))), "b.3.2.3.4.3.2.3.", .58, .25, 2.4)
    gr = picking(bars_of(ch, cho), "..1...2...1...2.", .5, .25, 2.4)
    s.put("base", "gtr", verb(pan(chorus(st(font(s.notes([x[:4] for x in gl], "gl"), s.n, 0, 27)), .0035, .6, .5), -.55), 2.8, .34), -20.5)
    s.put("base", "gtr2", verb(pingpong(pan(chorus(st(font(s.notes([(a, d, m + 12 if m < 74 else m, v) for a, d, m, v, *_ in gr], "gr"), s.n, 0, 27)), .0035, .5, .5), .6), s.t(.75), .35, .25), 3.0, .38), -25)
    ep = [(b + .015 * j, du * .97, m, .5) for b, du, _, h, _ in ch for j, m in enumerate(h[-4:])]
    s.put("base", "rhodes", verb(chorus(font(s.notes(ep, "ep"), s.n, 0, 4), .003, .5, .4), 2.2, .3), -21)
    sg = [(b, du * .99, m, .5) for b, du, _, h, _ in ch if int(b // 4) in cho or b < B(V1) or b >= B(OUT) for m in h[-3:]]
    s.put("base", "strings", verb(hp(font(s.notes(sg, "sg"), s.n, 0, 48), 200), 3.4, .42), -24)
    # 气泡：钟琴和竖琴一串五个音往上冒，越冒越密越轻，每两小节从不同的地方冒一串
    bell, side = s.buf(), 1
    for b in range(1, BARS - 1):
        if b in range(V1, CH1) and b % 2:
            continue
        c = next(c for c in ch if c[0] <= B(b) + 2.5 < c[0] + c[1])
        up = sorted({m + 12 * k for m in c[3] for k in (1, 2)} - {m for m in range(96, 130)})[-6:]
        x = [(B(b) + 2.5 + t, 1.2, m, v) for t, m, v in zip((0, .3, .55, .76, .94, 1.08), up, (.6, .52, .46, .4, .35, .3))]
        N, side = s.notes(x, ("bb", b)), -side
        bell += pan(norm_(font(N, s.n, 0, 9)).mean(1) + .9 * norm_(font([(a, d, m - 12, v) for a, d, m, v in N], s.n, 0, 46)).mean(1), .7 * side)
    s.put("base", "bubble", verb(pingpong(bell, s.t(.5), .35, .25), 3.0, .4), -26.5)

    q = L([(4, 1.5, 3, 0), (5.5, .5, 5, 0), (6, 1.75, 6, 0)], 0, vel=.6) + L(VQ, B(V1), vel=.7) + L(CQ, B(CH1), vel=.82) + L([(0, 1.5, 2, 1), (1.5, .5, 1, 1), (2, 1.75, 6, 0), (8, 3.5, 3, 0)], B(OUT), vel=.6)
    m = L([(8, 1.5, 2, 1), (9.5, .5, 1, 1), (10, 1.75, 6, 0)], 0, vel=.6) + L(VM, B(V1), vel=.72) + L(CM, B(CH1), vel=.84) + L([(4, 1.5, 6, 0), (5.5, .5, 5, 0), (6, 1.75, 3, 0)], B(OUT), vel=.58)
    N = s.notes(q, "q", leg=1.08)
    lead = norm_(font([(a, d, mm, v, -.6 if d > 1.2 else 0.0) for a, d, mm, v, *_ in N], s.n, 0, 27, vib=(5.0, 12, .4))) + .5 * norm_(font(N, s.n, 0, 4))
    s.put("qing", "q", verb(pingpong(pan(comp(peak(chorus(lead, .002, .7, .3), 2300, .8, 2), -20, 3, .006, .12), -.12), s.t(.75), .35, .2), 2.4, .3), -17.5)
    v = norm_(st(sing(s.notes(m, "m", late=.012), s.n, ("u", "a", "o"), seed=51, breath=1.2))) + .4 * norm_(st(sing(s.notes(m, "m2", late=.03), s.n, ("u", "o"), seed=52, breath=1.2)))
    s.put("mei", "m", verb(pingpong(pan(comp(peak(hp(v, 180), 2900, .8, 2), -20, 3, .008, .1), .12), s.t(.75), .35, .22), 2.8, .34), -17.5)
    hm = under(CQ + CM, B(CH1))
    s.put("he", "v", verb(pan(sing(s.notes(hm, "h", late=.02), s.n, ("u", "o"), seed=53), -.4) + pan(sing(s.notes(hm, "h2", late=.035), s.n, ("o", "u"), seed=54), .5), 3.0, .4), -24)
    layers.counterline(s, ch, q + m, (0, 60), -28, bars=cho)
    s.warm(3, -2, 1)
    s.arc([(0, -2.5), (V1, -1.5), (CH1, 0), (OUT, -2)])
    s.bloom([(CH1, OUT)], 3, 1.5, 1.5)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("outro", OUT)]
