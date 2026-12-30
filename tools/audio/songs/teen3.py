"""teen3《课间十分钟》：俱乐部节拍的流行（Jersey club），134 BPM，44 小节 79 秒。底鼓一小节蹦五下，上头的和弦、吉他、小声的人声却都是软的：心跳得比脸上看着快。"""
from . import layers
from .band import *
from .campus import hush
from .real import suitcase
from .theme import *
from .voice import sing

INTRO, V1, CH1, BRK, CH2, OUT = 0, 4, 12, 20, 24, 40
BARS = 44
V = [["Gmaj9"], ["A"], ["F#m7"], ["Bm9"], ["Em9"], ["F#m7"], ["Gmaj9"], ["A13sus"]]
C = [["Gmaj9"], ["A"], ["F#m7"], ["Bm9"], ["Gmaj9"], ["A"], ["Dmaj9"], ["Dmaj9"]]
VQ = [(0, .5, 5, 0), (.5, .5, 5, 0), (1, .75, 3, 0), (1.75, .75, 5, 0), (2.5, 1, 6, 0), (4, .5, 5, 0), (4.5, .5, 3, 0), (5, .75, 5, 0), (5.75, 1.5, 2, 0),
      (16, .5, 2, 1), (16.5, .5, 2, 1), (17, .75, 1, 1), (17.75, .75, 6, 0), (18.5, 1, 3, 0), (20, .5, 5, 0), (20.5, .5, 5, 0), (21, .75, 3, 0), (21.75, 1.5, 2, 0)]
VM = [(8, .5, 3, 0), (8.5, .5, 3, 0), (9, .75, 5, 0), (9.75, .75, 3, 0), (10.5, 1, 2, 0), (12, .5, 3, 0), (12.5, .5, 5, 0), (13, .75, 6, 0), (13.75, 1.75, 5, 0),
      (24, .5, 6, 0), (24.5, .5, 7, 0), (25, .75, 2, 1), (25.75, .75, 1, 1), (26.5, 1, 6, 0), (28, .5, 5, 0), (28.5, .5, 6, 0), (29, 2, 2, 1)]
CQ = [(0, .75, 2, 1), (.75, .75, 3, 1), (1.5, .5, 2, 1), (2, 1.5, 6, 0), (4, .75, 2, 1), (4.75, .75, 3, 1), (5.5, .5, 2, 1), (6, 1.5, 5, 0),
      (16, .75, 2, 1), (16.75, .75, 3, 1), (17.5, .5, 5, 1), (18, 1.5, 3, 1), (20, .75, 2, 1), (20.75, .75, 3, 1), (21.5, .5, 2, 1), (22, 1.5, 7, 0)]
CM = [(8, .75, 7, 0), (8.75, .75, 2, 1), (9.5, .5, 7, 0), (10, 1.5, 5, 0), (12, .75, 6, 0), (12.75, .75, 1, 1), (13.5, .5, 2, 1), (14, 1.5, 3, 1),
      (24, .75, 6, 0), (24.75, .75, 5, 0), (25.5, .5, 3, 0), (26, 1.5, 5, 0), (28, .5, 3, 0), (28.5, .5, 5, 0), (29, 2, 6, 0)]


def build():
    s = Song(134, BARS, name="teen3", human=.005)
    B = lambda b: b * 4
    ch = chords([["Gmaj9"], ["A"], ["F#m7"], ["Bm9"]], 0) + chords(V, B(V1)) + chords(C, B(CH1)) + chords([["Em9"], ["F#m7"], ["Gmaj9"], ["A13sus"]], B(BRK)) + chords(C * 2, B(CH2)) + chords([["Gmaj9"], ["A"], ["Dmaj9"], ["Dmaj9"]], B(OUT))
    g = lambda bars, p: groove(bars, p, step=.25)
    cho = set(range(CH1, BRK)) | set(range(CH2, OUT))
    club, soft = "9...9...9..7..7.", "8.......7..6...."                              # 蹦五下的那个底鼓；主歌只露个头
    fills_ = {V1 - 1, CH1 - 1, CH2 - 1}
    kk = merge(g(sorted(cho - {BRK - 1, CH2 + 7}), {"k": club}), g([BRK - 1, CH2 + 7], {"k": "9...9...9..7...."}), g([b for b in range(V1, CH1 - 1)], {"k": soft}), {"k": [(B(OUT), .9)]})
    s.kicks = sorted(x for x, _ in kk["k"])
    s.put("drums", "kick", s.hits([(b, v) for b, v in kk["k"]], kick(52, 180, .03, .17, .2, 1.6), "k", human=0), -18.5)
    top = merge(g([b for b in range(V1, OUT) if b not in fills_ and not BRK <= b < CH2], {"rim": "....7.......7...", "h": "4.5.4.5.4.5.4.52", "sh": "2121212121212121"}), g(sorted(cho), {"s": "....5.......5..2", "k": "7.......6......."}),
                g(sorted(fills_), {"s": "7...6..6.6..7777"}), g(range(BRK, CH2 - 1), {"sh": "2121212121212121", "rim": "............6..."}), {"c": [(B(b), .5) for b in (CH1, CH2, CH2 + 8, OUT)]})
    s.put("drums", "kit", drums(s, top, room=.18, rt=.5, squash=.35), -21)
    bs = []
    for b, du, r, h, nm in ch:
        bar, r2 = b // 4, r if r > 29 else r + 12
        if bar in cho:
            bs += [(b, .9, r2, .95), (b + 1, .9, r2, .8), (b + 2, .7, r2, .9), (b + 2.75, .7, r2 + 7 if r2 < 36 else r2 - 5, .8), (b + 3.5, .45, r2, .75)]
        elif V1 <= bar < CH1:
            bs += [(b, 1.8, r2, .85), (b + 2.75, 1.1, r2, .7)]
        elif bar >= BRK and bar != OUT + 3:
            bs += [(b, 3.8 if bar != OUT + 2 else 7, r2, .75)]
    s.put("base", "bass", pbass(s, bs, dirt=1.2), -12.5)
    ep = [(b + x, d, m, v) for b, du, _, h, _ in ch for x, d, v in (((0, .7, .6), (.75, .7, .45), (1.5, 1.1, .55), (2.75, 1.1, .45)) if b // 4 in cho else ((0, 3.8, .5),)) for m in h]
    s.put("base", "rhodes", verb(suitcase(s, ep), 1.5, .2), -16)
    gt = picking(bars_of(ch, set(range(0, OUT + 2))), "b.3.1.2.3.1.2.3.", .5, .25, 1.4)
    s.put("base", "gtr", verb(pingpong(pan(amp(di(s, gt, "gt", .6), "clean", -3), .45), s.t(.75), .3, .2), 1.8, .24), -23)
    pad = [(b, du * .99, m, .5) for b, du, _, h, _ in ch if b // 4 in cho or b // 4 >= BRK for m in h[-3:]]
    s.put("base", "strings", verb(lp(hp(font(s.notes(pad, "st"), s.n, 0, 48), 240), 4500), 2.6, .4), -28)
    chop = [(B(b) + x, .2, m, v) for b in sorted(cho) for x, m, v in ((.5, 78, .5), (1.25, 81, .45), (3, 78, .5), (3.25, 76, .4)) if b % 2]        # 切碎的一声「呜」，当打击乐用
    s.put("base", "chop", verb(pan(hush(s, chop, "c", 77, ("o", "u")), -.45), 1.4, .25), -29)
    q = L([(0, .5, 3, 0), (.5, .5, 5, 0), (1, 1.25, 6, 0), (2.5, 1, 2, 1), (3.5, 2.25, 7, 0)], 0, vel=.55) + L(VQ, B(V1), vel=.65) + L(CQ, B(CH1), vel=.75) + L([(0, 1.5, 2, 1), (4, 1.5, 5, 0)], B(BRK), vel=.55) + L(CQ, B(CH2), vel=.78) + L(CQ, B(CH2 + 8), vel=.8) + L([(0, .75, 2, 1), (.75, .75, 3, 1), (1.5, .5, 2, 1), (2, 1.5, 6, 0), (8, 5, 5, 0)], B(OUT), vel=.6)
    m = L([(8, .5, 2, 1), (8.5, .5, 7, 0), (9, 1.25, 6, 0), (10.5, 1, 3, 0), (12, 2.5, 5, 0)], 0, vel=.5) + L(VM, B(V1), vel=.65) + L(CM, B(CH1), vel=.78) + L([(8, 1.5, 6, 0), (12, .5, 5, 0), (12.5, .5, 6, 0), (13, 2, 2, 1)], B(BRK), vel=.6) + L(CM, B(CH2), vel=.8) + L(CM, B(CH2 + 8), vel=.82) + L([(4, .75, 2, 1), (4.75, .75, 3, 1), (5.5, .5, 2, 1), (6, 1.5, 5, 0), (9, 5, 1, 1)], B(OUT), vel=.55)
    N = s.notes(q, "q", leg=1.02)
    qx = norm_(st(amp(di(s, [(a, d, mm, v, 0.0) for a, d, mm, v in q], "q", .7, 1), "clean", -2))) + .5 * norm_(font([(a, d, mm + 12, v * .7) for a, d, mm, v in N], s.n, 0, 12))
    s.put("qing", "q", verb(pingpong(pan(comp(hp(qx, 170), -20, 2.5, .008, .12), -.14), s.t(.75), .3, .2), 1.8, .24), -18.5)
    v = norm_(st(sing(s.notes(m, "m", late=.01), s.n, ("u", "a", "o"), seed=33))) + .4 * norm_(st(font(s.notes(m, "ml"), s.n, 0, 73)))
    s.put("mei", "m", verb(pingpong(pan(comp(peak(hp(v, 200), 2800, .8, 2), -20, 2.8, .008, .12), .12), s.t(.75), .25, .16), 2.0, .26), -21.5)
    hm = under(CQ + CM, B(CH1)) + under(CQ + CM, B(CH2)) + under(CQ + CM, B(CH2 + 8))
    s.put("he", "v", verb(pan(hush(s, hm, "h", 84, ("u", "u", "o")), .32), 2.2, .32), -26)
    # 十二轮：铜管趁主旋律歇气接话
    layers.reply(s, ch, [x[:4] for x in q + m], (0, 61), -17.3)
    s.warm(2.5, -2, 1)
    s.arc([(0, -2.5), (V1, -1.5), (CH1, 0), (BRK, -3), (CH2, .3), (OUT, -1.5)])
    s.bloom([(CH1, BRK), (CH2, OUT)], 2, 1.5, 1)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("break", BRK), ("chorus2", CH2), ("outro", OUT)]
