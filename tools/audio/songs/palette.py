"""五个年纪各自的两件主奏乐器，和几件大家都用的伴奏。歌、一生回放、短乐句都从这儿拿，所以一听就是同一个人在那个年纪。

青是弹拨的（一颗一颗），梅是唱的（连着的）。小时候是玩具琴和口哨，老了是钢琴和大提琴。
每件返回一整轨立体声，还没定音量。"""
from tongsui_audio import sampler

from . import live
from .engine import *
from .real import archtop, flute, fingers, kit, loose, nylon, room, suitcase, upright  # noqa: F401


def norm(x):
    return x / (np.abs(x).max() + 1e-9)


def mix(*xs):
    """(声音, 比例), … 各自拉平再按比例叠。"""
    return sum(norm(st(x)) * g for x, g in xs)


def bell(m, d, v):
    x = np.array(fm(m, max(d, .35), v, 2.0, 1.1, .3, 1.3, .3, .12))
    y = fm(m + 12, .3, v, 3.0, .8, .12, .5, .1, .1)
    k = min(len(x), len(y))
    x[:k] += .35 * y[:k]
    return x


def oct(N, k):
    return [(a, d, m + 12 * k, v, *r) for a, d, m, v, *r in N]


# ---- 青 ----
def q_child(s, seq, key="q"):
    N = s.notes(seq, key, leg=.9)
    toy = s.play(seq, lambda m, d, v: fm(m + 12, .5, v, 3.0, .9, .1, .7, .35, .25, 7.0), key)
    chip = mono_line(N, s.n, .01, 1, 0, 0, 1, 2600, 1500, .1, .7, .002, .05, (6.5, 10, .25), s=.45, seed=31)
    x = mix((font(oct(N, 1), s.n, 0, 9), .55), (font(N, s.n, 0, 108), .8), (toy, .4), (lp(chip, 5000), .30))
    return verb(pingpong(pan(hp(x, 260), -.12), s.t(.5), .3, .16), 1.0, .16)


def q_teen(s, seq, key="q"):
    N = s.notes(seq, key, leg=.95)
    pl = mono_line(N, s.n, .02, 3, 9, .7, 0, 900, 4200, .1, 1.1, .002, .12, (5.5, 8, .3), s=.4, seed=32)
    x = mix((pl, .7), (chorus(font(N, s.n, 0, 27)), .9), (s.play(seq, bell, key), .3))
    x = comp(peak(hp(x, 240), 2600, .8, 2), -20, 3, .004, .1)
    return verb(pingpong(pan(x, -.12), s.t(.75), .38, .24), 1.6, .22)


def q_young(s, seq, key="q"):
    N = s.notes(seq, key, leg=.97)
    l1 = mono_line(N, s.n, .03, 3, 7, .5, 1, 1500, 3200, .16, 1.0, .003, .12, (5.5, 9, .3), s=.55, seed=1)
    x = mix((l1, 1), (font(N, s.n, 0, 27, vib=(5.3, 10, .3)), .8), (s.play(seq, lambda m, d, v: fm(m + 12, d, v, 2.0, 1.1, .25, .9, .2, .1), key, leg=.97), .28))
    x = comp(peak(hp(x, 220), 2600, .8, 2), -20, 3, .004, .1)
    return verb(pingpong(pan(x, -.12), s.t(.75), .35, .2), 1.5, .16)


def q_middle(s, seq, key="q"):
    """爵士吉他弹八度，Wes Montgomery 那种松。"""
    N = s.notes(seq, key, leg=.98, late=.012)
    N = [(a, d, m, v, *(r or ((-1.0,) if d > .9 else ()))) for a, d, m, v, *r in N]     # 长音从低半音滑进来
    N = loose(N, key, .005, .08)
    x = mix((archtop(N, s.n, key), 1), (archtop([(a + .007, *r) for a, *r in oct(N, -1)], s.n, key + "8"), .75), (font(N, s.n, 0, 26), .18))
    x = comp(peak(lp(hp(x, 140), 5500), 1900, .8, 3), -20, 2.5, .008, .12)
    return verb(pan(x, -.14), 1.5, .2)


def q_old(s, seq, key="q"):
    N = s.notes(seq, key, leg=1.15, human=.012)
    x = mix((lp(font(N, s.n, 8, 0), 7000), 1), (font(oct(N, 1), s.n, 0, 8), .16))
    return verb(pan(hp(x, 140), -.1), 2.8, .36, 5000)


# ---- 梅 ----
def m_child(s, seq, key="m"):
    N = s.notes(seq, key, leg=.98)
    wh = mono_line(N, s.n, .05, 1, 0, 0, 1, 700, 200, .1, .7, .02, .06, (6.0, 22, .2), s=.9, seed=41)   # 滤得只剩身子的方波：口哨
    x = mix((lp(wh, 2600), .6), (font(N, s.n, 0, 78), .55), (vox_line(N, ["u", "i"], s.n, .04, (6, 20, .25), .05, .02, .07, 42, 1, 0), .45))
    return verb(pingpong(pan(hp(x, 300), .12), s.t(.5), .3, .16), 1.0, .18)


def m_teen(s, seq, key="m"):
    N = s.notes(seq, key)
    v = vox_line(N, ["u", "ua", "a", "o"], s.n, .05, (5.4, 14, .3), .13, .02, .12, 43, 3, 9)
    y = mono_line(N, s.n, .04, 4, 12, .9, 0, 1100, 1500, .3, .7, .02, .12, (5.5, 10, .3), s=.8, seed=44)
    x = comp(peak(peak(hp(mix((v, 1), (y, .38)), 250), 3200, .8, 2.5), 520, .8, -2), -20, 3, .006, .1)
    return verb(pingpong(pan(chorus(x, .0018, .6, .4), .12), s.t(.75), .38, .24), 2.0, .26)


def m_young(s, seq, key="m"):
    N = s.notes(seq, key)
    v1 = vox_line(N, ["a", "a", "a", "o", "a"], s.n, .05, (5.6, 20, .26), .05, .014, .1, 2, 3, 9)
    v2 = mono_line(N, s.n, .05, 5, 12, .8, 0, 1400, 2200, .3, .8, .01, .12, (5.6, 14, .28), s=.8, seed=2)
    x = comp(peak(peak(hp(mix((v1, 1), (v2, .45)), 240), 3000, .8, 2.5), 500, .8, -1.5), -20, 3, .005, .1)
    return verb(pingpong(pan(chorus(x, .0015, .5, .35), .12), s.t(.75), .35, .2), 1.6, .2)


def m_middle(s, seq, key="m"):
    N = s.notes(seq, key, late=.016)
    N = [(a, d, m, v, *(r or ((-1.2,) if d > .9 else ()))) for a, d, m, v, *r in N]
    v = vox_line([n[:4] for n in N], ["u", "ua", "o", "a"], s.n, .07, (5, 16, .3), .12, .025, .14, 45, 3, 9)
    y = mono_line([n[:4] for n in N], s.n, .07, 2, 6, .5, 0, 700, 1300, .25, .9, .02, .1, (5, 14, .3), s=.85, seed=46)     # 话筒管那种含着说的合成器
    br = flute([(a, d, m - 12, v) for a, d, m, v, *_ in N], s.n, key)                   # 底下垫一支低八度的长笛，给嗓子一口气
    x = mix((v, 1), (y, .35), (br, .3))
    x = comp(peak(peak(hp(x, 200), 700, .8, -1.5), 3000, .8, 3), -20, 2.5, .01, .12)
    return verb(pingpong(pan(x, .12), s.t(.75), .3, .12), 1.9, .26)


def m_old(s, seq, key="m"):
    N = s.notes(seq, key, leg=1.0, human=.012)
    c = sampler.line([n[:4] for n in N], s.n / SR, "cello")[:s.n]
    return verb(pan(peak(peak(hp(st(np.pad(c, (0, s.n - len(c)))), 110), 350, .8, -3), 2600, .8, 3), .12), 2.8, .36, 6500)


Q = dict(child=q_child, teen=q_teen, young=q_young, middle=q_middle, old=q_old)
M = dict(child=m_child, teen=m_teen, young=m_young, middle=m_middle, old=m_old)


# ---- 伴奏的零件 ----
def ep(s, seq, key="ep", late=.004, bright=1.3, trem=.5):
    """电钢：录音的一层加 FM 的一层。"""
    N = s.notes(seq, key, late=late)
    y = s.buf()
    for a, d, m, v in N:
        s.add(y, a, fm(m, round(d, 2), round(v, 1), 1.0, bright, .5, 1.8, .2, .16))
    return width(chorus(peak(hp(mix((font(N, s.n, 0, 4), 1), (y, .5)), 160), 350, .8, -2.5), .0018, .8, trem), 1.25)


def bass(s, seq, key="bass", pop=.55, prog=33, drive=1.7, late=0.0, sub=.8):
    """指弹贝斯 + 勾弦 + 正弦底，再并一条削得很狠的中频：手机上没有低音，靠它听见贝斯在走。"""
    N = s.notes(seq, key, human=.002, late=late)
    if live.ready():                                            # 真贝斯自己就有身子和手指的声音，压一道、提一点中频就够，别再垫正弦
        y = norm(comp(norm(hp(font(N, s.n, 0, prog).mean(1), 36)), -22, 3.5, .012, .12))
        y = norm(sat(y, 1.15).mean(1))
        return st(peak(peak(y + .15 * norm(hp(lp(y, 3500), 300)), 80, .8, 1.5), 250, .9, -1.5))
    y = norm(font(N, s.n, 0, prog))
    short = [x for x in N if x[1] < .3]
    if pop and short:
        y = y + pop * norm(font(short, s.n, 0, 37))
    b = y + sub * norm(mono_line([(a, d, m, v * .9) for a, d, m, v in N], s.n, voices=1, cut=420, env=900, envd=.12, vib=(5, 0, 1), r=.05, a=.004, q=.8, s=.75))
    b = sat(comp(hp(b, 35), -20, 4, .008, .1), drive)
    grit = lp(hp(np.tanh(8 * norm(b)), 250), 1500)
    b = b + grit * db(loud(b) - 9 - loud(grit))
    return st(peak(b, 105, .8, 3).mean(1))


def strum(hand, b, du, v, up=False, gap=.012):
    """一把扫下去（或者往上带）。"""
    h = sorted(hand, reverse=up)
    return [(b + i * gap, du, m, v * (1 - .04 * i)) for i, m in enumerate(h)]


def voiced(ch, bars, fn):
    """挑出落在这些小节里的和弦，逐个交给 fn(拍, 拍数, 贝斯, 手, 名)。"""
    out = []
    for c in ch:
        if int(c[0] // 4) in bars:
            out += fn(*c)
    return out


def night(s, ch, lu=-26, step=1.0, rt=2.6):
    """入夜那一层：慢慢拨的电钢分解和弦，底下一片暖的长音。给每首歌都来一份，鼓撤了它顶上。"""
    ng = [(b + a, 1.4, sorted(h)[i % len(h)] + (12 if i % 4 != 0 else 0), .55 if i % 4 == 0 else .42) for b, du, _, h, _ in ch for i, a in enumerate(np.arange(0, du, step))]
    nn = s.play(ng, lambda m, d, v: fm(m, 1.3, v, 1.0, .7, .5, 1.5, .5, .2), "ng", late=.006)
    np_ = s.play([(b, du, m, .6) for b, du, _, h, _ in ch for m in h], lambda m, d, v: synth(m, d, v, 5, 12, 1, 0, 600, 200, 1, .7, .4, .5, .9, .9), "np", human=0)
    s.put("night", "night", verb(mix((nn, 1), (hp(np_, 200), .8)), rt, .4, 5000), lu)
