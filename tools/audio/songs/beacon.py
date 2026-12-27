"""beacon《四道光》：水手号子民谣，八六拍，96 BPM，30 小节 75 秒。守塔人一支口琴，底下的人一齐接一句；四声钟绕着人转一圈，和灯塔的四道光一样。"""
from . import live
from .band import *
from .theme import *
from .voice import sing

INTRO, V1, CH1, BRK, CH2, OUT = 0, 2, 10, 18, 20, 28
BARS = 30
PLACE = {"scenes": ["beacon"]}
T = 1 / 3                                                      # 一拍三份：短的一份，长的两份
VER = [["Em"], ["D"], ["Em"], ["A"], ["Em"], ["D"], ["G", "A"], ["Em"]]
CHO = [["G"], ["D"], ["A"], ["Bm7"], ["G"], ["D/F#"], ["Em7", "A"], ["D"]]
BR = [["Em"], ["A"]]


def jig(rows):
    """[(第几拍, "2:3 1:5 …")]：几份、哪一级（带 ' 的高八度）→ (拍, 拍数, 级, 八度)。"""
    out = []
    for at, text in rows:
        for w in text.split():
            k, d = w.split(":")
            if d != "-":
                out.append((at, int(k) * T, int(d[0]), d.count("'")))
            at += int(k) * T
    return out


VQ = jig([(0, "2:2 1:3 2:4 1:5 3:6 2:5 1:3"), (4, "3:5 2:3 1:2 5:1"), (16, "2:6 1:6 3:2' 2:1' 1:6 2:1' 1:7"), (20, "3:6 2:5 1:3 5:5")])
VM = jig([(8, "2:2 1:3 2:4 1:5 2:6 1:1' 2:7 1:6"), (12, "3:5 2:6 1:5 5:3"), (24, "2:5 1:6 2:6 1:7 2:2' 1:1' 2:7 1:5"), (28, "3:6 2:5 1:3 5:2")])
CQ = jig([(0, "3:2' 2:1' 1:6 4:6 1:5"), (4, "2:5 1:6 2:1' 1:2' 5:3'"), (16, "3:2' 2:1' 1:6 4:2' 1:2'"), (20, "2:3' 1:3' 2:5' 1:3' 5:2'")])
CM = jig([(8, "3:2' 2:7 1:6 4:5 1:5"), (12, "2:6 1:7 2:1' 1:2' 5:1'"), (24, "2:2' 1:1' 2:6 1:5 2:6 1:7 2:2' 1:7"), (28, "8:1'")])


def build():
    s = Song(96, BARS, name="beacon", human=.007)
    B = lambda b: b * 4
    ch = chords([["Em"], ["D"]], 0) + chords(VER, B(V1)) + chords(CHO, B(CH1)) + chords(BR, B(BRK)) + chords(CHO, B(CH2)) + chords([["G", "A"], ["D"]], B(OUT))
    cho = set(range(CH1, BRK)) | set(range(CH2, OUT))
    g12 = lambda bars, p: groove(bars, p, step=T)
    # 手鼓：八六拍的「哒嘀嗒」，一、四重；副歌加跺脚和拍手
    hd = merge(g12(range(V1, OUT), {"dum": "8.....7.....", "thud": "...6.....6.4", "tap": ".353.4.353.5"}), g12(sorted(cho), {"dum": "9..7..9..7..", "slap": "...8.....8.."}),
               g12([CH1 - 1, CH2 - 1], {"tom": "......667889"}), {"dum": [(B(OUT), .9), (B(OUT) + 2, .7), (B(OUT + 1), 1.0)]})
    s.put("drums", "hand", verb(live.hands(s, hd), 1.0, .2), -22)
    ev = merge(g12(sorted(cho), {"k": "9.....8....5", "s": "...8.....8..", "h": "4.34.34.34.3"}), g12(range(V1 + 4, CH1), {"k": "7.....6.....", "h": "4..4.34..4.3"}),
               {"c": [(B(CH1), .5), (B(CH2), .6), (B(OUT + 1), .5)], "t2": [(B(CH1) - T * 2, .6), (B(CH2) - T * 2, .7)], "t3": [(B(CH1) - T, .7), (B(CH2) - T, .8)], "k": [(B(OUT + 1), .8)]})
    s.kicks = sorted(x for x, _ in ev["k"])
    s.put("drums", "kit", drums(s, ev, room=.32, rt=.9, squash=.35), -22)

    bs = []
    for b, du, r, h, nm in ch:
        r2 = r if r > 29 else r + 12
        if b < B(V1) or b >= B(OUT + 1):
            bs += [(b, 3.6, r2, .75)]
            continue
        for k in np.arange(0, du, 2):
            bs += [(b + k, 1.5, r2, .92), (b + k + 5 * T, .3, r2 + 7 if r2 < 36 else r2 - 5, .62)]
    s.put("base", "bass", pbass(s, bs), -11.5)
    body = set(range(V1, OUT))
    gt = pan(wood(s, strum(bars_of(ch, body), "D.dDudD.dDud", .68, step=T), "g1").mean(1), -.5) + pan(wood(s, strum(bars_of(ch, body), "DudD.dDudD.d", .6, step=T, seed=3), "g2", 1).mean(1), .55)
    s.put("base", "guitar", verb(gt, .9, .14), -12.5)
    pk = []                                                                              # 三根弦的弹拨，一份一个音地滚
    for b, du, r, h, nm in ch:
        if b >= B(OUT + 1):
            pk += [(b + .05 * j, 3, m, .6) for j, m in enumerate((50, 57, 62, 66, 69))]
            continue
        up = sorted({m + 12 if m < 57 else m for m in h})
        for i in range(int(round(du * 3))):
            if b >= B(V1) or i % 6 < 3:
                pk.append((b + i * T, .6, up[(0, 2, 1, 3, 2, 1)[i % 6] % len(up)], (.7, .45, .5)[i % 3]))
    s.put("base", "lute", verb(pan(peak(hp(font(s.notes(pk, "pk"), s.n, 0, 106), 130), 2600, .8, 2), .4), 1.1, .18), -20)
    ac = [(b, du * .98, m, .55) for b, du, _, h, _ in ch if b >= B(V1) for m in h[-3:]]
    s.put("base", "reed", verb(pan(lp(font(s.notes(ac, "ac"), s.n, 0, 21), 5000), -.3), 1.6, .22), -29.5)
    sg = [(b, du * .99, m, .5) for b, du, _, h, _ in ch for m in h[-3:]]
    s.put("base", "strings", verb(hp(font(s.notes(sg, "sg"), s.n, 0, 48), 170), 2.8, .34), -28)
    ce = [(b, du * .98, m, .55) for b, du, r, h, _ in ch if b >= B(V1) for m in (r + 12 if r < 36 else r, r + 19 if r < 36 else r + 7)]
    s.put("base", "drone", verb(pan(hp(font(s.notes(ce, "ce"), s.n, 0, 48), 90), .2), 1.8, .22), -28)
    # 四道光：每小节四声钟，左、前、右、后，一圈一圈地转
    bell = s.buf()
    for k, p in enumerate((-.85, -.15, .85, .15)):
        nt = [(b + (k if du == 4 else k / 2), 1.6, sorted(h)[-4:][(0, 2, 3, 1)[k]] + 12, (.75, .6, .65, .45)[k]) for b, du, _, h, _ in ch if du == 4 or k % 2 == 0]
        nt = [x for x in nt if int(x[0] // 4) in cho or x[0] < B(V1) or x[0] >= B(BRK) and x[0] < B(CH2) or x[0] >= B(OUT)]
        N = s.notes(nt, ("bl", k))
        bell += pan(norm_(font(N, s.n, 0, 9)).mean(1) + .8 * norm_(font([(a, d, m - 12, v) for a, d, m, v in N], s.n, 0, 46)).mean(1), p)
    s.put("base", "beam", verb(pingpong(bell, s.t(T * 2), .25, .15), 2.8, .34), -27)

    q = L(jig([(0, "3:6 2:5 1:3 6:5"), (4, "2:3 1:5 2:6 1:5 3:3")]), 0, vel=.7) + L(VQ, B(V1), vel=.76) + L(CQ, B(CH1), vel=.86) + L(CQ, B(CH2), vel=.9) + L(jig([(0, "3:2' 3:1' 3:7 3:5"), (4, "9:6")]), B(OUT), vel=.7)
    m = L(VM, B(V1), vel=.78) + L(CM, B(CH1), vel=.86) + L(jig([(0, "3:2' 2:1' 1:6 4:6 1:5"), (4, "2:5 1:6 2:7 1:1' 5:2'")]), B(BRK), vel=.8) + L(CM, B(CH2), vel=.9) + L(jig([(4, "9:1'")]), B(OUT), vel=.65)
    s.put("qing", "harp", verb(pan(comp(peak(bow(s, q, "q", 22, slide=False), 1800, .8, 1.5), -20, 2.5, .01, .12), -.14), 1.7, .22), -12.5)
    N = s.notes(m, "m", late=.01)
    down = [(a, d, mm - 12, v, *r) for a, d, mm, v, *r in N]
    fd = norm_(bow(s, m, "fd", 40, 0, 1, .012))                                          # 小提琴贴着嗓子一起走，嗓子才不孤
    man = .75 * norm_(st(sing(down, s.n, ("o", "a", "ua"), seed=91, man=True))) + .3 * norm_(st(sing(N, s.n, ("a", "o"), seed=92))) + .75 * fd
    s.put("mei", "m", verb(pan(comp(peak(hp(man, 150), 2600, .8, 2), -20, 3, .008, .1), .12), 1.9, .24), -21.5)
    # 底下的人：副歌一齐唱三度六度
    h = s.notes(under(CQ + CM, B(CH1)) + under(CQ + CM, B(CH2)), "h", late=.02)
    crew = pan(sing([(a, d, mm - (12 if mm > 66 else 0), v, *r) for a, d, mm, v, *r in h], s.n, ("o", "a"), seed=93, man=True, vib=(5.0, 14, .35)), -.6) + pan(sing(h, s.n, ("o", "a"), seed=94, vib=(5.3, 14, .35)), .6)
    s.put("he", "crew", verb(hp(crew, 170), 2.2, .32), -23)
    s.warm(3, -2, 1)
    s.arc([(0, -2), (V1, -1.5), (CH1, 0), (BRK, -2), (CH2, .4), (OUT, -.5)])
    s.bloom([(CH1, BRK), (CH2, OUT)], 2.5, 1, 1)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("break", BRK), ("chorus2", CH2), ("outro", OUT)]
