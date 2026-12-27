"""python3 -m songs.shorts [child teen …]  → shorts/<年纪>_<哪样>.flac 和 grow_<年纪>.flac，一共 44 段。

一个年纪的八样排在一条时间线上一次弹完再切开，乐器和那个年纪的歌是同一套。长短按播放器的接法算：
过线、名次放到只剩 1.5 秒时副歌进来，长大只剩 0.2 秒时副歌进来，所以这两个点都落在新歌的拍子上。"""
import sys
from multiprocessing import Pool

import soundfile as sf

from .deliver import OUT, tp
from .engine import *
from .palette import *
from .theme import *

# 年纪: (拍速, 过线几拍后进副歌, 名次几拍后进)。中年、老年的歌慢，这里按能把话说完的拍子走
GRID = dict(child=(116, 4, 8), teen=(132, 4, 8), young=(108, 4, 8), middle=(84, 4, 6), old=(132, 6, 10))
SONG_BPM = dict(child=116, teen=132, young=108, middle=84, old=66)
KINDS = ("rise", "pass", "top", "miss", "call_qing", "call_mei", "resonance", "mismatch")
SLOT = 20                                                              # 一样占几拍
PREV = dict(teen="child", young="teen", middle="young", old="middle")


def chords(s, age, seq, key="c"):
    """那个年纪的和弦：小时候尤克里里和钟琴，少年合唱效果的吉他，青年铜管和锯齿墙，中年电钢，老了钢琴和弦乐。seq: (拍, 拍数, 和弦名, 力度)"""
    nt, lo = [], []
    for b, d, nm, v in seq:
        r, h = CH[nm]
        nt += strum(h, b, d, v, gap=.02 if age in ("middle", "old") else .008)
        lo += [(b, d, r + 12 if r < 33 else r, v)]
    N = lambda q, o=0: s.notes([(b, d, m + 12 * o, v) for b, d, m, v in q], key)
    if age == "child":
        x = mix((font(N(nt, 1), s.n, 0, 24), 1), (font(N(nt, 1), s.n, 0, 9), .35))
        y = font(N(lo), s.n, 0, 32)
    elif age == "teen":
        x = mix((chorus(font(N(nt), s.n, 0, 27), .0025, .8, .5), 1), (s.play(nt, lambda m, d, v: synth(m, d, v, 5, 14, 1, 0, 900, 1800, .6, .7, .01, .4, .7, .3), key), .5))
        y = mono_line(N(lo), s.n, .02, 2, 8, .2, 0, 300, 900, .2, .9, .004, .1, (5, 0, 1), sub=.5)
    elif age == "young":
        br = font(N(nt), s.n, 0, 61)
        wl = s.play([(b, d, m + o, v) for b, d, m, v in nt for o in (0, 12)], lambda m, d, v: synth(m, d, v, 7, 20, 1, 0, 1400, 4000, .5, .7, .008, .5, .7, .3), key)
        x = mix((br, .6), (wl, 1), (ep(s, nt, key), .6))
        y = bass(s, lo, key, pop=0)
    elif age == "middle":
        x = mix((ep(s, nt, key), 1), (hp(font(N(nt), s.n, 0, 49), 250), .4))
        y = bass(s, lo, key, pop=0)
    else:
        x = mix((lp(font(N(nt), s.n, 8, 0), 6500), 1), (hp(font(N(nt), s.n, 0, 49), 200), .45))
        y = lp(font(N(lo), s.n, 8, 0), 3000)
    return verb(width(hp(x, 200), 1.25), 1.8, .25), st(sat(norm(y), 1.4).mean(1))


def drums(s, age, big, small, fill):
    """big 是砸下来的那几下，small 是拍手，fill 是滚上去的。老了只剩很轻的一声。"""
    out = s.buf()
    k = dict(child=kick(58, 150, .025, .14, .2, 1.3), teen=kick(52, 190, .03, .2, .4, 1.9), young=kick(50, 190, .03, .24, .4, 2.0), middle=kick(48, 150, .03, .2, .2, 1.6), old=kick(46, 90, .03, .3, 0, 1.0))[age]
    lv = dict(child=(-24, -23, -33), teen=(-20, -21, -30), young=(-18, -20, -29), middle=(-22, -23, -34), old=(-28, None, -40))[age]
    snr = snare(dict(child=240, middle=180).get(age, 200), .1)
    s.put("drums", "k", s.hits(big, k, "k", human=0), lv[0])
    s.put("drums", "cr", verb(s.hits(big, lp(shot("drum_splash_soft" if age in ("child", "old") else "drum_splash_hard"), 9500), "cr"), 1.8, .3), lv[2])
    if lv[1] is not None:
        s.put("drums", "c", verb(s.hits(small, lambda v, i: mix((clap(.13, 1500, i % 3), 1), (fit(snr, clap(.13, 1500, 0)), .7)), "c"), 1.0, .2), lv[1])
        s.put("drums", "f", verb(s.hits(fill, (lambda v, i: shot("elec_wood", (12, 15, 10)[i % 3])) if age == "child" else snr, "f"), .8, .2), lv[1] - 5)
    return out


def life(age):
    bpm, p4, t4 = GRID[age]
    s = Song(bpm, len(KINDS) * SLOT // 4, tail=2, name="shorts_" + age, human=.004)
    at = {k: i * SLOT for i, k in enumerate(KINDS)}
    sq = square if age in ("child", "old") else list
    sec = lambda t: t * bpm / 60
    q, m, c, big, small, fill = [], [], [], [], [], []

    # 数分：悬在五级和弦上往上爬，越爬越密，最后一下留空等结果
    o, n = at["rise"], sec(2.7)
    steps = [5, 6, 8, 9, 10, 12, 13, 15, 16, 17]
    k = min(len(steps), int(n * 2))
    q += [(o + i * n / k, .45, P((x - 1) % 7 + 1, (x - 1) // 7), .45 + .4 * i / k) for i, x in enumerate(steps[:k])]
    c += [(o, n, "A9sus4", .45)]
    fill += [(o + n - 2 + i * .25, .25 + .07 * i) for i in range(8)] if age != "old" else []
    ris = s.buf()
    s.add(ris, s.t(o), riser(2.7, 500, 6000, 5, tone=P(5)))

    # 过线：3 5 6 2' 1' 一口气唱完，正好砸回家
    a = [(0, .5, 3, 0), (.5, .5, 5, 0), (1, .75, 6, 0), (1.75, .75, 2, 1), (2.5, 2, 1, 1)]
    o = at["pass"]
    q += L(a, o, vel=.9)
    m += L([(b, d, x, y) for b, d, x, y in a], o, vel=.85, oct=-1 if age == "old" else 0)
    c += [(o, 1.7, "Gmaj9", .85), (o + 1.75, .7, "A9sus4", .7), (o + 2.5, 5, "D6/9", .9)]
    big += [(o, .8), (o + 2.5, 1)]
    small += [(o + 1, .8), (o + 2.5, 1), (o + 3.5, .6)]
    # 名次：前两秒就是过线那段，后头再往上翻一层（这里只写多出来的）
    o = at["top"]
    b0 = max(4, int(np.ceil(sec(2.0))))
    q += L([(b0, .5, 3, 1), (b0 + .5, .5, 5, 1), (b0 + 1, 3, 6, 1)], o, vel=.9)
    m += L([(b0, .5, 1, 1), (b0 + .5, .5, 2, 1), (b0 + 1, 3, 3, 1)], o, vel=.9, oct=-1 if age == "old" else 0)
    c += [(o + b0, .9, "Gadd9", .9), (o + b0 + 1, 4.5, "D6/9", 1)]
    big += [(o + b0, .8), (o + b0 + 1, 1)]
    small += [(o + b0 + 1, 1), (o + b0 + 2, .7), (o + b0 + 3, .8)]
    fill += [(o + b0 - .5 + i * .25, .6 + .1 * i) for i in range(2)]
    # 差一点：够到七音，差半步没到家，软软地落下来
    o = at["miss"]
    q += L([(0, .5, 5, 0), (.5, .5, 6, 0), (1, 1.4, 7, 0), (2.5, .5, 6, 0), (3, .5, 5, 0), (3.5, 3, 3, 0)], o, vel=.6)
    c += [(o, 2.4, "A13", .5), (o + 2.5, .9, "Gmaj9", .45), (o + 3.5, 3.5, "Bm9", .5)]
    # 各自半句
    z = 1.5 if age == "old" else 1                                     # 老了说话慢
    q += L([(b * z, d * z, x, y) for b, d, x, y in sq(HOOK_Q[:5])], at["call_qing"], vel=.75)
    c += [(at["call_qing"], 3.4 * z, "Gmaj9", .45), (at["call_qing"] + 3.5 * z, 3 * z, "A13sus", .4)]
    m += L([((b - 8) * z, d * z, x, y) for b, d, x, y in sq(HOOK_M[:5])], at["call_mei"], vel=.75, oct=-1 if age == "old" else 0)
    c += [(at["call_mei"], 3.4 * z, "F#m11", .45), (at["call_mei"] + 3.5 * z, 3 * z, "Bm9", .4)]
    # 合上了：两个人一起把最后一句唱完，落在同一个音上
    o = at["resonance"]
    e = [(0, .5, 6, 0), (.5, .5, 1, 1), (1, .75, 2, 1), (2, .5, 3, 1), (2.5, 1, 2, 1), (3.5, 4.5, 1, 1)]
    q += L([(0, .5, 3, 0), (.5, .5, 6, 0), (1, .75, 6, 0), (2, .5, 1, 1), (2.5, 1, 6, 0), (3.5, 4.5, 1, 1)], o, vel=.8) + L([(5, .5, 5, 1), (5.5, .5, 6, 1), (6, 2.5, 1, 2)], o, vel=.45)
    m += L(e, o, vel=.9, oct=-1 if age == "old" else 0)
    c += [(o, 1.9, "Em9", .7), (o + 2, 1.4, "A9sus4", .7), (o + 3.5, 6, "D6/9", .9)]
    big += [(o, .6), (o + 3.5, 1)]
    small += [(o + 1, .7), (o + 3, .7), (o + 3.5, .9)]
    # 没合上：你抢我的话，我抢你的话，都停住，再小声各说各的
    o = at["mismatch"]
    q += L([(0, .5, 3, 0), (.5, .5, 5, 0), (1, .9, 6, 0)], o, vel=.8) + L([(4, .5, 3, 0), (4.5, 1, 5, 0)], o, vel=.5)
    m += L([(1.25, .5, 2, 1), (1.75, .4, 1, 1)], o, vel=.8, oct=-1 if age == "old" else 0) + L([(5.75, .5, 6, 0), (6.25, 2.5, 5, 0)], o, vel=.5, oct=-1 if age == "old" else 0)
    c += [(o, 1.9, "Gmaj9", .55), (o + 5.5, 4, "A9sus4", .4)]
    small += [(o + 2.5, .5)]

    hi, lo = chords(s, age, c)
    s.put("base", "chords", hi, -21.5)
    s.put("base", "low", lo, -25)
    s.put("base", "riser", ris, -33)
    drums(s, age, big, small, fill)
    s.put("qing", "q", Q[age](s, q), -20)
    s.put("mei", "m", M[age](s, m), -20)
    x = sum(fold(s.stems).values())
    cut = lambda k, t: x[n_of(s.t(at[k])):][:n_of(t)].copy()
    lens = {"rise": 2.7, "pass": p4 * 60 / bpm + 1.5, "top": t4 * 60 / bpm + 1.5, "miss": 4.2, "call_qing": max(3.4, 7 * z * 60 / bpm), "call_mei": max(3.4, 7 * z * 60 / bpm), "resonance": max(6.0, 10 * 60 / bpm), "mismatch": max(5.0, 9 * 60 / bpm)}
    out = {age + "_" + k: cut(k, min(v, 8.0)) for k, v in lens.items()}
    out[age + "_top"] += cut("pass", lens["top"])
    return out


def grow(age):
    """长大：前一个年纪的人先开口，说到一半换成现在的声音，鼓一滚，正好接上新歌副歌的第一拍。"""
    bpm, old_ = SONG_BPM[age], PREV[age]
    bars = 3 if bpm > 100 else 2
    s = Song(bpm, bars, tail=2, name="grow_" + age, human=.004)
    o = (bars - 1) * 4
    if bars == 3:
        q1, m1 = L([(0, .5, 3, 0), (.5, .5, 5, 0), (1, 2.5, 6, 0)], vel=.75), L([(4, .5, 2, 1), (4.5, .5, 1, 1), (5, 2, 6, 0)], vel=.75)
        c1 = [(0, 3.9, "Gmaj9", .6), (4, 3.4, "Em9", .6)]
    else:
        q1, m1 = L([(0, .5, 3, 0), (.5, .5, 5, 0), (1, 1, 6, 0)], vel=.75), L([(2, .5, 2, 1), (2.5, .5, 1, 1), (3, .9, 6, 0)], vel=.75)
        c1 = [(0, 1.9, "Gmaj9", .6), (2, 1.8, "Em9", .6)]
    up = [(0, 1, 5, 0), (1, 1, 6, 0), (2, 1, 1, 1), (3, .9, 2, 1)]
    lo_oct = -1 if age == "old" else 0
    for a, c, lu in ((old_, c1, -23), (age, [(o, 1.9, "A9sus4", .7), (o + 2, 1.9, "A13sus", .85)], -20)):
        hi, lo = chords(s, a, c, "c" + a)
        s.put("base", "ch" + a, hi, lu)
        s.put("base", "lo" + a, lo, lu - 4)
    s.put("qing", "q1", Q[old_](s, q1, "q1"), -21)
    s.put("mei", "m1", M[old_](s, m1, "m1"), -21)
    s.put("qing", "q2", Q[age](s, L(up, o, vel=.85), "q2"), -19.5)
    s.put("mei", "m2", M[age](s, L(up, o, vel=.85, oct=lo_oct), "m2"), -19.5)
    f = s.buf()
    t = min(s.t(o + 4) - .3, 3.5)
    s.add(f, s.t(o + 4) - t, riser(t, 400, 8000, 7, tone=P(5)))
    s.put("base", "riser", f, -30)
    drums(s, age, [(o, .8)], [(o + 1, .7)], [(o + 2 + i * .25, .4 + .07 * i) for i in range(8)])
    x = sum(fold(s.stems).values())
    return {"grow_" + age: x[:n_of(bars * 240 / bpm + .2)]}


def master_short(x, rise=False):
    x = mono_low(shelf(hp(x, 30), 11500, -4.5), 130)
    x = comp(x, -20, 1.8, .02, .15) * 1.0
    for _ in range(3):
        x = limit(x * db(-17 - loud(x)), -2.2)
    k = n_of(.08 if rise else min(1.4, len(x) / SR * .35))
    x[-k:] *= np.cos(np.linspace(0, np.pi / 2, k))[:, None]
    return x


def one(job):
    kind, age = job
    d = OUT / "shorts"
    d.mkdir(parents=True, exist_ok=True)
    rep = []
    for name, x in (life if kind == "life" else grow)(age).items():
        y = master_short(x, name.endswith("rise") or name.startswith("grow"))
        sf.write(d / (name + ".flac"), y, SR, subtype="PCM_24")
        rep.append("%-18s %.2fs %.1f LUFS %.1f" % (name, len(y) / SR, loud(y), tp(y)))
    print("\n".join(rep), flush=True)


if __name__ == "__main__":
    ages = sys.argv[1:] or list(GRID)
    with Pool(4) as p:
        p.map(one, [("life", a) for a in ages] + [("grow", a) for a in ages if a in PREV], chunksize=1)
