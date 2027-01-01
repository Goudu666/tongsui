"""pocket《口袋亮了》：这十来年满街都在放的那种慢 R&B，70 BPM（踩镲按一百四数），22 小节 75 秒。808 低音往下滑，踩镲碎成三十二分，
和弦泡在水里；口袋里叮一声，TA 来消息了，旋律就从那两个音接着往下唱。「现在」的市中心放它。"""
from . import layers
from .band import *
from .band import FRETS
from .campus import hush
from .real import suitcase
from .theme import *
from .voice import sing

INTRO, V1, CH1, BRK, CH2, OUT = 0, 2, 6, 14, 16, 20
BARS = 22
PLACE = {"blocks": ["zhongxin"]}
VER = [["Gmaj9"], ["F#m11"], ["Bm9"], ["Am9", "D13"]]
CHO = [["Gmaj9"], ["A13sus"], ["Bm9"], ["Em9", "A13sus"]]
# 主歌贴着说话走：十六分，句尾甩一下
VQ = [(0, .5, 5, 0), (.5, .25, 6, 0), (.75, .5, 5, 0), (1.25, .25, 3, 0), (1.5, 1, 5, 0), (2.75, .25, 3, 0), (3, .25, 2, 0), (3.25, 1.25, 3, 0),
      (8, .5, 6, 0), (8.5, .25, 1, 1), (8.75, .5, 6, 0), (9.25, .25, 5, 0), (9.5, 1, 6, 0), (10.75, .25, 5, 0), (11, .25, 3, 0), (11.25, 1.25, 5, 0)]
VM = [(5, .25, 2, 0), (5.25, .25, 3, 0), (5.5, .5, 5, 0), (6, .75, 6, 0), (6.75, 1, 5, 0),
      (13, .25, 5, 0), (13.25, .25, 6, 0), (13.5, .5, 1, 1), (14, .75, 2, 1), (14.75, 1, 6, 0)]
# 副歌：头两个音就是来消息那声「叮咚」（3' 落到 1'）
CQ = [(0, .75, 3, 1), (.75, 1.25, 1, 1), (2.25, .25, 6, 0), (2.5, .5, 1, 1), (3, .5, 2, 1), (3.5, 1.25, 6, 0),
      (8, .75, 3, 1), (8.75, 1.25, 1, 1), (10.25, .25, 1, 1), (10.5, .5, 2, 1), (11, .5, 3, 1), (11.5, 1.25, 5, 1)]
CM = [(5, .25, 6, 0), (5.25, .25, 5, 0), (5.5, .5, 6, 0), (6, 1, 2, 1), (7, .75, 1, 1),
      (13, .25, 3, 1), (13.25, .25, 2, 1), (13.5, .5, 1, 1), (14, .75, 6, 0), (14.75, 1.1, 1, 1)]


def b808(s, seq):
    """808：正弦往下掉着起，长长地拖；挨着的音滑过去。推热一点，小喇叭上也听得见它的上头。"""
    x = mono_line(s.notes(seq, "808", human=0), s.n, .07, 1, 0, 0, 0, 190, 420, .09, .7, .003, .16, (5, 0, 1), s=.8)
    return norm_(sat(norm_(x) * .9, 2.6)) * .8 + norm_(x) * .5


def build():
    s = Song(70, BARS, name="pocket", human=.004)
    B = lambda b: b * 4
    ch = prog(VER[:2], 0) + prog(VER, B(V1)) + prog(CHO * 2, B(CH1)) + prog([["Gmaj9"], ["A13sus"]], B(BRK)) + prog(CHO, B(CH2)) + prog([["Gmaj9"], ["Dmaj9"]], B(OUT))
    cho = set(range(CH1, BRK)) | set(range(CH2, OUT))
    g = lambda bars, p: groove(bars, p, step=.25)
    body = [b for b in range(V1, OUT) if b not in (BRK, BRK + 1)]
    kk = merge(g([b for b in body if b % 2 == 0], {"k": "9..5..8...7....."}), g([b for b in body if b % 2], {"k": "9.....8..7....6."}), {"k": [(B(OUT), .9)]})
    s.kicks = sorted(x for x, _ in kk["k"])
    s.put("drums", "kick", s.hits(kk["k"], kick(50, 190, .03, .16, .3, 1.8), "k", human=0), -19.5)
    sn = [(B(b) + x, v) for b in body for x, v in ((1, .9), (3, 1))]
    s.put("drums", "clap", verb(mix_(s.hits(sn, clap(.13), "c", human=0), s.hits(sn, snare(205, .09), "s", human=0)), 1.1, .2), -23)
    hh = []
    for b in body + [CH1 - 1]:
        for i in range(16):
            hh.append((B(b) + i * .25, (.75, .35, .55, .35)[i % 4]))
        roll = {0: (1.5, 4, .125), 1: (3.5, 6, 1 / 12), 2: (2.75, 2, .125), 3: (3, 8, .125)}[b % 4]      # 一小节碎一回，每回碎得不一样
        hh += [(B(b) + roll[0] + roll[2] * i, .3 + .07 * i) for i in range(roll[1])]
    s.put("drums", "hat", pan(s.hits(hh, lambda v, i: hat(.022, 8200, i % 3), "h", human=.0015), .22), -31)
    rim = g(body, {"rim": "...4......5..4.."})
    s.put("drums", "perc", drums(s, rim, room=.3, rt=.8), -30)
    s.put("drums", "crash", verb(s.hits([(B(CH1), .8), (B(CH2), .9), (B(OUT), .7)], lp(shot("drum_splash_soft"), 9000), "cr"), 2.4, .35), -33)

    lo = []
    for b, du, r, h, nm in ch:
        bar, r2 = int(b // 4), r if r >= 31 else r + 12
        if bar < V1 or bar in (BRK, BRK + 1):
            continue
        if bar >= OUT:
            lo.append((b, du * .9, r2, .8))
        elif du < 3:
            lo += [(b, 1.4, r2, .9), (b + 1.5, .45, r2, .75)]
        else:
            lo += [(b, 1.4, r2, .95), (b + 1.5, .9, r2, .8), (b + 2.5, .9, r2 + (7 if r2 < 36 else -5), .85), (b + 3.5, .45, r2 + 12 if r2 < 36 else r2, .7)]
    s.put("base", "808", s.duck(phone(st(b808(s, lo))), .35, .08), -16.5)
    ep = [(b + x + .012 * i, d, m, v) for b, du, _, h, _ in ch for x, d, v in ((0, min(du, 2.4) * .95, .6),) + (((2.5, 1.3, .5),) if du > 3 else ()) for i, m in enumerate(h)]
    wet = chorus(suitcase(s, ep), .0035, .45, .5)
    s.put("base", "rhodes", verb(s.sweep(wet, [(0, 900), (B(V1), 2200), (B(CH1), 5200), (B(BRK), 1200), (B(CH2), 6000), (B(BARS), 1500)]), 2.0, .26), -17)
    pad = s.play([(b, du * .99, m, .5) for b, du, _, h, _ in ch for m in h[-3:]], lambda m, d, v: synth(m, d, v, 7, 18, 1, 0, 700, 700, 1.0, .7, .25, .5, .9, .7), "pad", human=0)
    s.put("base", "pad", s.duck(verb(hp(pad, 240), 3.0, .4), .3, .14), -27)
    soft = [(*c[:4], {'F#m11': 'F#m7'}.get(c[4], c[4])) for c in ch]
    gt = picking([c for c in bars_of(soft, set(range(V1, OUT + 1))) if c[-1] in FRETS], "b...2.3.1...3.2.", .5, .25, 1.6)
    s.put("base", "gtr", verb(pingpong(pan(amp(di(s, gt, "gt", .6), "clean", -4), -.42), s.t(.75), .36, .28), 2.0, .28), -23.5)
    # 来消息那一声：叮咚
    note = [(B(b), .5, P(3, 2), .8) for b in (0, CH1, BRK, CH2, OUT)] + [(B(b) + .75, 1.2, P(1, 2), .8) for b in (0, CH1, BRK, CH2, OUT)]
    s.put("base", "ding", verb(pingpong(pan(font(s.notes(note, "nt"), s.n, 0, 9), .35), s.t(.75), .4, .35), 2.2, .3), -27)
    chop = [(B(b) + x, .18, m, v) for b in sorted(cho) for x, m, v in ((1.75, 78, .5), (2, 81, .5), (3.75, 76, .45))]
    s.put("base", "chop", verb(pingpong(pan(hush(s, chop, "c", 77, ("a", "u")), -.4), s.t(.5), .3, .25), 1.6, .25), -28)

    q = L(VQ, B(V1), vel=.7) + L(CQ, B(CH1), vel=.82) + L(CQ, B(CH1 + 4), vel=.84) + L([(0, .75, 3, 1), (.75, 2, 1, 1)], B(BRK), vel=.6) + L(CQ, B(CH2), vel=.88) + L([(0, .75, 3, 1), (.75, 2, 1, 1)], B(OUT), vel=.62)
    m = L(VM, B(V1), vel=.72) + L(CM, B(CH1), vel=.84) + L(CM, B(CH1 + 4), vel=.86) + L([(4, .5, 6, 0), (4.5, .5, 1, 1), (5, 2.2, 2, 1)], B(BRK), vel=.66) + L(CM, B(CH2), vel=.9) + L([(4, 3, 5, 0)], B(OUT), vel=.6)
    N = s.notes(q, "q", leg=1.04)
    qx = norm_(st(amp(di(s, [(a, d, mm, v, 0.0) for a, d, mm, v in q], "q", .7, 1), "clean", -2))) + .55 * norm_(font(N, s.n, 0, 11))
    s.put("qing", "q", verb(pingpong(pan(comp(hp(qx, 180), -20, 2.5, .008, .12), -.14), s.t(.75), .34, .24), 2.0, .26), -17.5)
    v = norm_(st(sing(s.notes(m, "m", late=.014), s.n, ("a", "u", "o"), seed=41)))
    s.put("mei", "m", verb(pingpong(pan(comp(peak(hp(v, 200), 2900, .8, 2), -20, 3, .006, .1), .13), s.t(.75), .32, .22), 2.0, .26), -17.5)
    hm = under(CQ + CM, B(CH1 + 4)) + under(CQ + CM, B(CH2))
    s.put("he", "v", verb(pan(hush(s, hm, "h", 84, ("u", "o", "a")), .3), 2.2, .32), -24.5)
    layers.reply(s, ch, [x[:4] for x in q + m], (0, 11), -25, step=.25)
    layers.tails(s, ch, [x[:4] for x in q + m], (0, 89), -29, lo=76)
    s.warm(3, -2, 1)
    s.arc([(0, -2.5), (V1, -1.5), (CH1, 0), (BRK, -2.5), (CH2, .4), (OUT, -1.5)])
    s.bloom([(CH1, BRK), (CH2, OUT)], 2.5, 1.5, 1.4)
    return s


def mix_(a, b):
    return norm_(a) + .7 * norm_(b)


SECTIONS = [("intro", INTRO), ("verse", V1), ("chorus", CH1), ("break", BRK), ("chorus2", CH2), ("outro", OUT)]
