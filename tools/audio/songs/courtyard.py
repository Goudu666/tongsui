"""courtyard《葡萄架》：波萨诺瓦，132 BPM，36 小节 65 秒。尼龙吉他、低音提琴、敲鼓边，长笛和吉他你一句我一句，午后的树影子。"""
from .engine import *
from .palette import *
from .theme import *

INTRO, V1, CH1, OUT = 0, 4, 20, 32
BARS = 36
A1 = [["D6/9"], ["D6/9"], ["Em9"], ["A13"], ["Dmaj9"], ["B9"], ["Em9"], ["A13"]]
B1 = [["Gmaj9"], ["Gm6"], ["F#m11"], ["B9"], ["Em9"], ["A13"], ["D6/9"], ["D6/9"]]
PLACE = {"scenes": ["villa", "nook"]}
# 自己的旋律：半音往下溜，懒懒的
VQ = [(0, 1.5, 3, 1), (1.5, .5, 2, 1), (2, 1, 1, 1), (3, .5, 6, 0), (3.5, 3, 5, 0), (16, 1.5, 3, 1), (17.5, .5, 2, 1), (18, 1, 1, 1), (19, .5, 7, 0), (19.5, 2.5, 6, 0)]
VM = [(8, 1.5, 2, 1), (9.5, .5, 1, 1), (10, 1, 6, 0), (11, .5, 5, 0), (11.5, 3, 7, 0), (24, 1, 5, 0), (25, .5, 6, 0), (25.5, 1.5, 2, 1), (27.5, .5, 1, 1), (28, 3, 7, 0)]
CQ = [(0, .5, 6, 0), (.5, .5, 7, 0), (1, 1.5, 2, 1), (2.5, 1.5, 3, 1), (4.5, 2.5, 1, 1), (16, .5, 5, 0), (16.5, .5, 6, 0), (17, 1.5, 1, 1), (18.5, 1.5, 2, 1), (20.5, 2, 7, 0)]
CM = [(8, .5, 5, 0), (8.5, .5, 6, 0), (9, 1.5, 7, 0), (10.5, 1.5, 6, 0), (12.5, 2.5, 5, 0), (22.5, .5, 6, 0), (23, .5, 7, 0), (23.5, 4, 1, 1)]


def build():
    s = Song(132, BARS, swing=.05, name="courtyard", human=.006)
    B = lambda b: b * 4
    ch = prog(A1[:4], 0) + prog(A1 * 2, B(V1)) + prog(B1 + A1[:4], B(CH1)) + prog([["Em9"], ["A13sus"], ["D6/9"], ["D6/9"]], B(OUT))
    rim, sh, k, br = [], [], [], []
    for b in range(2, OUT + 2):
        o = B(b)
        rim += [(o + x, .8) for x in ((0, 1.5, 3) if b % 2 == 0 else (1, 2.5))]
        sh += [(o + i * .5, .7 if i % 2 else .45) for i in range(8)]
        k += [(o, .8), (o + 1.5, .5), (o + 2, .75), (o + 3.5, .5)]
        if b >= CH1 and b < OUT:
            br += [(o + i, .1, 51, .4 if i % 2 else .3) for i in range(4)]
    s.put("drums", "rim", verb(font(s.notes([(a, .1, 37, v) for a, v in rim], "r"), s.n, 128, 8), .9, .2), -27)
    s.put("drums", "shaker", s.hits(sh, lambda v, i: shaker(.05, i % 6), "s", p=.3), -34)
    s.put("drums", "kick", s.hits(k, lp(kick(52, 100, .03, .13, .0, 1.0), 900), "k"), -28)
    s.put("drums", "ride", lp(font(s.notes(br, "br"), s.n, 128, 40), 8000), -36)
    bs = []
    for b, du, r, h, nm in ch:
        r2 = r + 12 if r < 30 else r
        if b >= B(OUT + 2):
            bs += [(b, 6, 38, .8)] if b == B(OUT + 2) else []
            continue
        f = 7 if nm != "Gm6" else 7
        bs += [(b, 1.4, r2, .85), (b + 1.5, .4, r2 + f if r2 < 38 else r2 - 5, .6), (b + 2, 1.4, r2 + f if r2 < 38 else r2 - 5, .8), (b + 3.5, .4, r2, .6)]
    s.put("base", "bass", bass(s, bs, pop=0, prog=32, drive=1.2, sub=.4), -20)
    def gtr(b, du, r, h, nm):
        if b >= B(OUT + 2):
            return strum([38 + 12] + h + [74], b, 7, .7, gap=.07) if b == B(OUT + 2) else []
        pat = ((0, .9), (1.5, .9), (3, .9)) if int(b // 4) % 2 == 0 else ((.5, .9), (2, .4), (2.5, 1.2))
        return [(b, 1.4, r + 12 if r + 12 < 52 else r, .6)] + sum((strum(h, b + a, d, .68, gap=.006) for a, d in pat), [])
    s.put("base", "nylon", verb(width(peak(hp(font(s.notes(voiced(ch, range(BARS), gtr), "g"), s.n, 0, 24), 120), 3000, .8, 2), 1.3), 1.4, .2), -20)
    s.put("base", "ep", verb(ep(s, voiced(ch, set(range(CH1, OUT)), lambda b, du, r, h, nm: strum(h, b + .5, 3, .5)), trem=.6), 1.8, .25), -27)
    stg = font(s.notes(voiced(ch, set(range(CH1, BARS)), lambda b, du, r, h, nm: [(b, du * .99, m + 12, .5) for m in sorted(h)[1:3]]), "st", human=0), s.n, 0, 49)
    s.put("base", "strings", verb(width(lp(hp(stg, 300), 7000), 1.3), 2.4, .4), -28)
    q = L(VQ[:5], B(V1), vel=.7) + L(VQ[5:], B(V1) , vel=.7) + L(VQ, B(V1 + 8), vel=.75) + L(CQ, B(CH1), vel=.8) + L(VQ[:5], B(CH1 + 8), vel=.75) + L([(0, 1, 3, 0), (1, 1, 5, 0), (2, 3, 6, 0)], B(OUT), vel=.6)
    m = L(VM, B(V1), vel=.7) + L(VM, B(V1 + 8), vel=.75) + L(CM, B(CH1), vel=.8) + L([(8, 1.5, 2, 1), (9.5, .5, 1, 1), (10, 1, 6, 0), (11, .5, 5, 0), (11.5, 3.5, 7, 0)], B(CH1 + 8), vel=.75) + L([(6.5, .5, 2, 1), (7, .5, 3, 1), (7.5, 5, 1, 1)], B(OUT), vel=.6)
    s.put("qing", "q", q_middle(s, q), -18.5)
    N = s.notes(m, "m", leg=.97)
    N = [(a, d, mm, v, *((-.8,) if d > 1.2 else ())) for a, d, mm, v in N]
    fl = mix((font(N, s.n, 0, 73, vib=(5.0, 16, .35)), 1), (vox_line([x[:4] for x in N], ["u"], s.n, .05, (5, 14, .3), .14, .03, .1, 99, 2, 8), .3))
    s.put("mei", "m", verb(pingpong(pan(peak(hp(fl, 300), 2500, .8, 2), .14), s.t(1.5), .3, .1), 1.9, .28), -18.5)
    s.put("he", "vibes", verb(font(s.notes(voiced(ch, set(range(CH1, OUT)), lambda b, du, r, h, nm: [(b + 1, 1, sorted(h)[3] + 12, .5), (b + 2.5, 1, sorted(h)[1] + 12, .45)]), "v"), s.n, 0, 11), 2, .35), -29)
    s.arc([(0, -1.5), (V1, -1.5), (CH1, .3), (OUT, -1.5)])
    s.bloom([(CH1, OUT)], 3, 4, 3)
    return s


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("outro", OUT)]
