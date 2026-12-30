"""lijiang《竹筏》：国风慢拍（downtempo），80 BPM，22 小节 66 秒。筝一颗一颗地落，竖笛在对岸答，底下电钢琴、低音提琴、松松的干鼓。筏子不用撑，水自己带着走。"""
from . import layers, live
from .band import *
from .theme import *

INTRO, V1, CH1, OUT = 0, 3, 11, 20
BARS = 22
PLACE = {"scenes": ["lijiang"]}
V = [["Gmaj7"], ["F#m7"], ["Bm9"], ["A"]] * 2
C = [["Gmaj9"], ["A"], ["F#m7"], ["Bm7"], ["Em9"], ["A"], ["Dmaj9"], ["Bm9"], ["A13sus"]]
VQ = [(0, .5, 3, 1), (.5, .5, 2, 1), (1, 1, 1, 1), (2, 1.5, 6, 0), (4, .5, 5, 0), (4.5, .5, 1, 1), (5, 2, 6, 0), (16, .5, 3, 1), (16.5, .5, 5, 1), (17, 1, 3, 1), (18, 1.5, 2, 1), (20, .5, 1, 1), (20.5, .5, 2, 1), (21, 2, 6, 0)]
VM = [(8, 1, 2, 1), (9, .5, 1, 1), (9.5, 2, 6, 0), (12, 1, 5, 0), (13, .5, 6, 0), (13.5, 2, 2, 1), (24, 1, 2, 1), (25, .5, 3, 1), (25.5, 2, 1, 1), (28, 1, 6, 0), (29, .5, 1, 1), (29.5, 2, 2, 1)]
CQ = [(0, .5, 5, 1), (.5, .5, 6, 1), (1, 1, 5, 1), (2, 1.5, 3, 1), (4, .5, 2, 1), (4.5, .5, 3, 1), (5, 2, 2, 1), (8, .5, 1, 1), (8.5, .5, 2, 1), (9, 1, 3, 1), (10, 1.5, 6, 0), (24, .5, 5, 1), (24.5, .5, 3, 1), (25, 2, 2, 1), (28, .5, 1, 1), (28.5, .5, 2, 1), (29, 2, 6, 0)]
CM = [(12, 1, 2, 1), (13, .5, 3, 1), (13.5, 2, 5, 1), (16, 1, 5, 1), (17, .5, 3, 1), (17.5, 2, 2, 1), (20, 1, 3, 1), (21, .5, 2, 1), (21.5, 2, 6, 0), (32, 1, 6, 0), (33, .5, 1, 1), (33.5, 2.25, 2, 1)]


def build():
    s = Song(80, BARS, swing=.18, name="lijiang", human=.01)
    B = lambda b: b * 4
    ch = chords([["Gmaj9"], ["A13sus"], ["Gmaj9"]], 0) + chords(V, B(V1)) + chords(C, B(CH1)) + chords([["Gmaj9"], ["Dmaj9"]], B(OUT))
    cho = set(range(CH1, OUT))
    g = lambda bars, p: groove(bars, p, step=.25)
    play = [b for b in range(V1, OUT) if b != CH1 - 1]
    ev = merge(g([b for b in play if b % 2], {"k": "8.....5...7.....", "s": "....6.......6...", "h": "4.3.4.3.4.3.4.3."}), g([b for b in play if b % 2 == 0], {"k": "8.....5..67.....", "s": "....6..2....6..3", "h": "4.3.4.3.4.3.4..3"}),
               g([CH1 - 1], {"k": "8...............", "s": "....6.......5.67"}), {"k": [(B(OUT), .7)], "r": [(B(CH1), .3)]})
    s.kicks = sorted(x for x, _ in ev["k"])
    s.put("drums", "kit", lp(comp(drums(s, ev, room=.1, rt=.35, squash=.5, tune=-2), -20, 4, .004, .1), 7000), -20)
    hd = g(range(1, OUT), {"dum": "5.........4.....", "tap": "......3..3....2."})
    s.put("drums", "hand", verb(pan(live.hands(s, hd), .4), 1.2, .24), -26)

    bs = []
    for i, (b, du, r, h, nm) in enumerate(ch):
        r2 = r if r > 29 else r + 12
        if b < B(1):
            continue
        nx = ch[i + 1][2] if i + 1 < len(ch) else r
        nx = nx if nx > 29 else nx + 12
        bs += [(b, 3.5, r2, .8)] if b >= B(OUT) else [(b, 1.4, r2, .9), (b + 1.5, .7, r2 + 7 if r2 < 36 else r2 - 5, .6), (b + 2.5, .9, r2, .75), (b + 3.5, .45, nx + (2 if r2 > nx else -2), .6)]
    s.put("base", "bass", norm_(font(s.notes(bs, "bs"), s.n, 0, 32)) * .5 + pbass(s, bs, dirt=1.1) * .7, -14)
    ep = [(b + .02 * j, du * .96, m, .5) for b, du, _, h, _ in ch for j, m in enumerate(h[-4:])] + [(b + 2.5, .6, m, .35) for b, du, _, h, _ in ch for m in h[-2:]]
    s.put("base", "rhodes", verb(lp(font(s.notes(ep, "ep"), s.n, 0, 4), 4800), 1.8, .26), -21)
    # 筝铺底：五声的琶音，一上一下，像水面
    PENTA = [m for m in range(55, 86) if m % 12 in (2, 4, 6, 9, 11)]
    ar = []
    for b, du, r, h, nm in ch:
        up = [m for m in PENTA if any((m - x) % 12 == 0 for x in h) or m % 12 in (2, 9)][:7]
        for i, (j, v) in enumerate(((0, .55), (2, .4), (3, .45), (4, .5), (3, .38), (2, .42), (1, .36), (2, .4))):
            ar.append((b + i * .5, 1.6, up[j % len(up)], v))
    s.put("base", "zheng", verb(pan(hp(font(s.notes(ar, "ar"), s.n, 0, 107), 160), .42), 2.2, .3), -23)
    gl = [(B(b) - 1 + i * .06, 2, m, .3 + .03 * i) for b in (V1, CH1, OUT) for i, m in enumerate(PENTA[-13:])]
    s.put("base", "gliss", verb(pan(font(s.notes(gl, "gl"), s.n, 0, 107), -.3), 2.8, .36), -29)
    sg = [(b, du * .99, m, .5) for b, du, _, h, _ in ch if int(b // 4) in cho or b < B(V1) for m in h[-3:]]
    s.put("base", "strings", verb(lp(hp(font(s.notes(sg, "sg"), s.n, 0, 48), 200), 6000), 3, .4), -26.5)
    q = L([(0, .5, 3, 0), (.5, .5, 5, 0), (1, 2, 6, 0), (8, .5, 5, 0), (8.5, .5, 6, 0), (9, 2, 1, 1)], 0, vel=.55) + L(VQ, B(V1), vel=.68) + L(CQ, B(CH1), vel=.78) + L([(0, .5, 3, 1), (.5, .5, 2, 1), (1, 2, 6, 0), (4, 3.5, 5, 0)], B(OUT), vel=.55)
    m = L([(4, .5, 2, 1), (4.5, .5, 1, 1), (5, 2, 6, 0)], 0, vel=.55) + L(VM, B(V1), vel=.7) + L(CM, B(CH1), vel=.8)
    # 主旋律的筝：长音先按弦滑进来，短音带一点倚音
    N = [(a, d * 1.6, mm, v, -2.0 if d >= 1.5 else 0.0) for a, d, mm, v in s.notes(q, "q")]
    qx = norm_(font(N, s.n, 0, 107, vib=(5.4, 14, .25), slide_t=.09)) + .3 * norm_(font(s.notes(q, "q2"), s.n, 0, 24))
    s.put("qing", "q", verb(pingpong(pan(comp(peak(hp(qx, 170), 2800, .8, 2), -20, 2.5, .004, .12), -.14), s.t(.75), .3, .18), 1.9, .24), -19.5)
    fl = norm_(bow(s, m, "fl", 75, 0, 0, .02)) + .25 * norm_(bow(s, m, "f2", 73, 0, 0, .03))
    s.put("mei", "flute", verb(pingpong(pan(comp(fl, -20, 2.5, .01, .12), .14), s.t(.75), .3, .18), 2.4, .3), -17.5)
    s.put("he", "viola", verb(pan(bow(s, under(CQ + CM, B(CH1)), "va", 41), .3), 2.4, .32), -29)
    # 十二轮：马林巴走分解和弦，副歌小提琴高八度叠着主旋律，两个人声按住和弦
    layers.arp(s, ch, (0, 12), -23, lo=60, p=.45, name="marimba", shape=(0, 2, 1, 3, 2, 4, 3, 1))
    layers.octave(s, [x[:4] for x in q + m], cho, (0, 48), -23)
    layers.oohs(s, ch, cho, -23)
    s.warm(3, -2, 1)
    s.arc([(0, -2), (V1, -1), (CH1, 0), (OUT, -1.5)])
    s.bloom([(CH1, OUT)], 2, 1, 1)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("outro", OUT)]
