"""dunes《沙山》：沙漠迷幻放克，96 BPM，26 小节 65 秒。鼓干得没有房间，贝斯自己唱，一把清音电吉他泡在弹簧混响里，三弦和杯子鼓从西边来。太阳落到沙脊后头，影子一寸一寸爬上来。"""
from . import layers, live
from .band import *
from .theme import *

INTRO, V1, CH1, BRK, CH2, OUT = 0, 2, 10, 16, 18, 24
BARS = 26
PLACE = {"scenes": ["dunes"]}
VER = [["Bm7"], ["Bm7"], ["Em7"], ["F#m7"], ["Bm7"], ["Bm7"], ["Gmaj7"], ["A"]]
CHO = [["Gmaj7"], ["A"], ["Bm7"], ["D"], ["Em7"], ["F#m7"]]
VQ = [(.5, .5, 6, 0), (1, .5, 1, 1), (1.5, 1, 2, 1), (2.5, .5, 1, 1), (3, 1.5, 6, 0), (8.5, .5, 5, 0), (9, .5, 6, 0), (9.5, 1, 2, 1), (10.5, .5, 7, 0), (11, 1, 2, 0),
      (16.5, .5, 6, 0), (17, .5, 1, 1), (17.5, 1, 2, 1), (18.5, .5, 3, 1), (19, 2, 6, 0), (24.5, .5, 2, 1), (25, .5, 1, 1), (25.5, 1.5, 1, 1), (28.5, .5, 6, 0), (29, .5, 5, 0), (29.5, 2, 2, 1)]
VM = [(5, .5, 2, 1), (5.5, .5, 3, 1), (6, .5, 2, 1), (6.5, 1, 6, 0), (13, .5, 1, 1), (13.5, .5, 6, 0), (14, 1.5, 3, 0), (21, .5, 2, 1), (21.5, .5, 3, 1), (22, 1.5, 6, 1)]
CQ = [(0, 1, 2, 1), (1, .5, 3, 1), (1.5, 1.5, 5, 1), (4, 1, 2, 1), (5, .5, 7, 0), (5.5, 2, 6, 0), (8, 1, 6, 0), (9, .5, 1, 1), (9.5, 1.5, 2, 1), (12, 1, 3, 1), (13, .5, 2, 1), (13.5, 2, 6, 0)]
CM = [(3, .5, 5, 0), (3.5, .5, 7, 0), (7.5, .5, 6, 0), (11, .5, 3, 1), (11.5, .5, 5, 1), (16, 1, 2, 1), (17, .5, 7, 0), (17.5, 2, 5, 0), (20, 1, 6, 0), (21, .5, 5, 0), (21.5, 2, 3, 0)]


def build():
    s = Song(96, BARS, swing=.1, name="dunes", human=.007)
    B = lambda b: b * 4
    ch = chords([["Bm7"], ["Bm7"]], 0) + chords(VER, B(V1)) + chords(CHO, B(CH1)) + chords([["Bm7"], ["Bm7"]], B(BRK)) + chords(CHO, B(CH2)) + chords([["Bm7"], ["Bm7"]], B(OUT))
    cho = set(range(CH1, BRK)) | set(range(CH2, OUT))
    g = lambda bars, p: groove(bars, p, step=.25)
    play = [b for b in range(1, BARS - 1)]
    ev = merge(g([b for b in play if b % 2], {"k": "9..5..7...8.....", "s": "....8..3.2..8...", "h": "6.5.6.5.6.5.6.5."}), g([b for b in play if b % 2 == 0], {"k": "9..5..7...8..5..", "s": "....8..3.2..8..4", "h": "6.5.6.5.6.5.6..5"}),
               g(sorted(cho), {"tb": "....5.......5..."}), {"k": [(B(BARS - 1), .9)], "c": [(B(BARS - 1), .3)]})
    s.kicks = sorted(x for x, _ in ev["k"])
    s.put("drums", "kit", lp(comp(drums(s, ev, room=.03, rt=.2, squash=.55, tune=-1), -20, 5, .003, .08), 8500), -15)
    hd = merge(g(range(0, BARS - 1), {"doum": "7.....6.....5...", "tek": "...5......5...4.", "ka": "..2..2...2...2.2"}), g([BRK, BRK + 1], {"slap": "....7.......7.7."}))
    s.put("drums", "darbuka", verb(pan(live.hands(s, hd), -.45), .5, .12), -22.5)

    # 贝斯：圆，闷，自己是一条旋律
    bs = []
    for i, (b, du, r, h, nm) in enumerate(ch):
        r2 = r if r > 29 else r + 12
        if b >= B(BARS - 1):
            bs += [(b, 3, r2, .9)]
            continue
        line = ((0, .9, 0, .95), (1.5, .4, 0, .7), (2, .4, 7, .8), (2.5, .4, 10, .8), (3, .8, 12, .85)) if i % 2 == 0 else ((0, .9, 0, .95), (1, .4, 12, .75), (1.75, .7, 10, .8), (2.5, .4, 7, .8), (3, .4, 5, .7), (3.5, .4, 7, .7))
        if nm in ("Gmaj7", "D", "A"):
            line = tuple((a, d, {10: 9, 5: 4}.get(k, k), v) for a, d, k, v in line)
        bs += [(b + a, d, r2 + k, v) for a, d, k, v in line]
    s.put("base", "bass", lp(pbass(s, bs, dirt=1.1), 2600), -12)
    st2 = strum(bars_of(ch, set(range(V1, BARS - 1))), "..x.D.x...x.D.x.", .55, step=.25, strings=(2, 5), gap=.005)
    s.put("base", "chop", verb(pan(amp(di(s, [(a, min(d, .22), *r) for a, d, *r in st2], "ch", .7), "clean", -2), .55), 1.6, .3), -24.5)
    org = [(b, du * .98, m, .45) for b, du, _, h, _ in ch if int(b // 4) in cho or int(b // 4) >= V1 + 4 for m in h[-3:]]
    s.put("base", "organ", verb(lp(organ(s, org, prog=16, fast=False, drive=.2), 3800), 1.4, .2), -26.5)
    # 三弦的弹拨：一句问话，问完空着
    rf = []
    for k in list(range(0, V1)) + list(range(BRK, CH2)) + [V1 + 1, V1 + 5, CH1 + 5, CH2 + 5]:
        rf += [(B(k) + a, d, mm, v) for a, d, mm, v in ((0, .25, 59, .7), (.25, .25, 62, .6), (.5, .5, 64, .75), (1.25, .25, 66, .7), (1.5, .25, 64, .6), (1.75, .75, 62, .7), (3, .25, 57, .6), (3.25, .5, 59, .75))]
    s.put("base", "lute", verb(pingpong(pan(peak(hp(font(s.notes(rf, "rf"), s.n, 0, 106), 150), 2500, .8, 2), -.5), s.t(.75), .3, .2), 1.5, .22), -17.5)
    # 主旋律：清音电吉他，弹簧混响开大，隔八度再叠一条很轻的
    q = L(VQ, B(V1), vel=.75) + L(CQ, B(CH1), vel=.82) + L(CQ, B(CH2), vel=.86) + L([(0, .5, 6, 0), (.5, .5, 5, 0), (1, 5, 6, 0)], B(OUT), vel=.65)
    m = L(VM, B(V1), vel=.72) + L(CM, B(CH1), vel=.78) + L(CM, B(CH2), vel=.82)
    vib = (5.0, 16, .2)
    gq = norm_(font(s.notes(q, "q", leg=1.05), s.n, 0, 27, vib=vib)) + .4 * norm_(st(amp(di(s, q, "qd", .6, 1), "clean", 0)))
    s.put("qing", "q", verb(pingpong(pan(comp(peak(hp(gq, 170), 2400, .8, 2), -20, 3, .005, .12), -.12), s.t(.75), .35, .2), 2.6, .34, 5200), -19)
    gm = norm_(font(s.notes([(a, d, mm + 12 if mm < 74 else mm, v) for a, d, mm, v in m], "m"), s.n, 0, 106, vib=(5.5, 14, .15))) + .4 * norm_(font(s.notes(m, "m2"), s.n, 0, 27, vib=vib))
    s.put("mei", "m", verb(pingpong(pan(comp(hp(gm, 200), -20, 3, .005, .12), .16), s.t(.5), .35, .2), 2.4, .32), -20.5)
    s.put("he", "strings", verb(hp(font(s.notes(under(CQ, B(CH1)) + under(CQ, B(CH2)), "vl"), s.n, 0, 48), 250), 2.6, .36), -28)
    # 十二轮：电钢走分解和弦，铜管和萨克斯一高一低接话，副歌两个人声按住和弦
    ld = [x[:4] for x in q + m]
    layers.arp(s, ch, (0, 4), -16.9, lo=64, p=-.4, name="keys", shape=(0, 3, 1, 2, 4, 1, 3, 2))
    layers.reply(s, ch, ld, (0, 61), -16.9)
    layers.reply(s, ch, ld, (0, 66), -16.9, lo=55, hi=70, p=-.35, name="sax", vel=.7, blown=True)
    layers.oohs(s, ch, cho, -16.9)
    s.warm(3, -2, 1)
    s.arc([(0, -1.5), (V1, -1), (CH1, 0), (BRK, -1.5), (CH2, .4), (OUT, -1)])
    s.bloom([(CH1, BRK), (CH2, OUT)], 2, 1, 1)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("break", BRK), ("chorus2", CH2), ("outro", OUT)]
