"""两个人搂着跳的那支曲子：全套配乐的主题改成三拍子。跳起来一轮三十二拍（八小节方步，外加八拍转圈、贴着、踩了脚），曲子也写三十二拍，
末了八拍拖住一个长音，正好让人转完那一圈。

    python3 -m songs.waltz        # 在 tools/audio 里跑，出 client/audio/sfx/waltz_*.ogg、sway_*.ogg、radio_fox.ogg、radio_jive.ogg、stage_show.ogg、pad_*.ogg，记进 manifest.json

waltz  慢三步：吉他嘣嚓嚓、手风琴、小提琴，家里收音机那个味道。快慢两版（手生的、上了岁数的跳得慢），剩下那点差头由游戏调
sway   厨房里慢慢晃：一把吉他，嘴里哼着，青哼一遍，梅哼一遍
radio  一个人跟着收音机扭的快四：单簧管一遍、小提琴一遍，收音机那个窄窄的声音。首尾相接，一分钟九十三拍，和 daily3d.gd 的 _dance 一步一拍
jive   十几二十岁的跟着收音机跳扭扭舞、查尔斯顿：老摇滚，走着的低音提琴、钢琴、萨克斯。首尾相接，一拍 0.375 秒，和 steps3d.gd 的 BEAT 一样
show   上台跳的那一回：同一支老摇滚，铜管多，五十六拍收住
pad    踩跳舞毯：锯齿波合成器加电子鼓，全套配乐的副歌原样搬过来。快中慢三版，一拍踩一下
一拍几秒和 client/scripts/world3d/ballroom3d.gd、pad3d.gd 是同一份数，client/tests/unit_work_sound.gd 会对。
"""
from . import voice
from .band import bars_of, bow, chords, drums, groove, picking, wood
from .engine import *
from .palette import norm
from .theme import HOOK_M, HOOK_Q, P, prog

BEATS = 32
KINDS = {"waltz": .74, "waltz_slow": .90, "sway": 1.0}          # 一拍几秒
# (拍, 拍数, 级, 八度)
A = [(0, .5, 3, 0), (.5, .5, 5, 0), (1, 2, 6, 0), (3, 1, 2, 1), (4, 1.9, 1, 1), (6, .5, 2, 1), (6.5, .5, 1, 1), (7, 2, 6, 0), (9, 1, 3, 0), (10, 1.9, 5, 0),
     (12, .5, 3, 0), (12.5, .5, 5, 0), (13, 2, 6, 0), (15, 1, 3, 1), (16, 1.9, 2, 1), (18, .5, 3, 1), (18.5, .5, 2, 1), (19, 1, 1, 1), (20, 1, 6, 0), (21, 2.7, 1, 1)]
B = [(0, .5, 1, 1), (.5, .5, 2, 1), (1, 2, 3, 1), (3, 1, 5, 1), (4, 1.9, 3, 1), (6, .5, 2, 1), (6.5, .5, 3, 1), (7, 1, 2, 1), (8, 1, 1, 1), (9, 2.8, 6, 0),
     (12, .5, 1, 1), (12.5, .5, 2, 1), (13, 2, 3, 1), (15, 1, 2, 1), (16, 1.9, 6, 0), (18, .5, 5, 0), (18.5, .5, 6, 0), (19, 1, 1, 1), (20, 1, 2, 1), (21, 2.7, 1, 1)]
TAG = [(24, .5, 5, 0), (24.5, .5, 6, 0), (25, .5, 1, 1), (25.5, .5, 2, 1), (26, 1, 3, 1), (27, 1, 2, 1), (28, 3.2, 1, 1)]
CHORDS = {"a": [["D"], ["Bm"], ["G"], ["A"], ["D"], ["F#m"], ["G"], ["D"]], "b": [["Bm"], ["F#m"], ["G"], ["D"], ["G"], ["Em"], ["A7"], ["D"]]}


def line(seq, oct=0, vel=.75):
    top = max(P(d, o) for _, _, d, o in seq)
    return [(b, du, P(d, o) + 12 * oct, vel * (1.12 if b % 3 == 0 else 1.0) * (1.06 if P(d, o) == top else 1)) for b, du, d, o in seq]


def harmony(side):
    ch = chords(CHORDS[side], 0, 3)
    low = {n: (r, h) for _, _, r, h, n in chords([["G"], ["A7"], ["D"]], 0, 3)}
    return ch + [(24, 2, *low["G"], "G"), (26, 2, *low["A7"], "A7"), (28, 4, *low["D"], "D")]


def dance(kind, side):
    s = Song(60 / KINDS[kind], BEATS, tail=2.6, beats=1, name="waltz_%s_%s" % (kind, side), human=.008)
    ch = harmony(side)
    tune = line((A if side == "a" else B) + TAG)
    bar = lambda b: b < 24
    bs = [(b, .95 if bar(b) else du * .9, r if r > 31 else r + 12, .85) for b, du, r, _, _ in ch]
    bass = phone(norm(font(s.notes(bs, "bs"), s.n, 0, 32)))
    chop = [(b + k + .012 * i, .5, m, .5 if k == 1 else .42) for b, du, _, h, _ in ch if bar(b) for k in (1, 2) for i, m in enumerate(h[-3:])]
    chop += [(b + .03 * i, du, m, .5) for b, du, _, h, _ in ch if not bar(b) for i, m in enumerate(h)]
    gt = pan(wood(s, chop, "gt").mean(1), -.3)
    if side == "a":                                             # 头一遍手风琴，第二遍小提琴接过去，手风琴退到后头垫着
        lead = lp(font(s.notes(tune, "ac", leg=1.0), s.n, 0, 21, vib=(5.4, 6, .4)), 6500)
        back = [(b + 1, du - 1.1, m, .4) for b, du, _, h, _ in ch if du > 1.5 for m in h[-3:]]
        pad = font(s.notes(back, "vn"), s.n, 0, 48) * .8
    else:
        lead = bow(s, tune, "vn", 40, 0, 1.2, .01)
        back = [(b, du * .96, m, .42) for b, du, _, h, _ in ch for m in h[-3:]]
        pad = lp(font(s.notes(back, "ac"), s.n, 0, 21), 3800)
    lead = comp(st(norm(lead)), -20, 2.5, .01, .15)
    return s, norm(bass) * db(-3) + norm(gt) * db(-4) + lead * db(1) + norm(pad) * db(-11)


def hum(kind, side):
    s = Song(60 / KINDS[kind], BEATS, tail=2.6, beats=1, name="sway_" + side, human=.01)
    ch, man = harmony(side), side == "a"
    gt = wood(s, picking(bars_of(ch, range(BEATS), 1), "b.3.2.", .5, .5, 2.6), "gt")
    mel = line(A + TAG, -1 if man else 0, .7) if man else line([(b, d, x, o - (1 if side == "b" else 0)) for b, d, x, o in B + TAG], 0, .7)
    N = s.notes(mel, "v", leg=.97, late=.02)
    v = voice.sing(N, s.n, ("u", "u", "o"), ("sway", side), man, scoop=.8, vib=(5.0, 22, .4), breath=1.4)
    return s, norm(gt) * db(-2) + norm(comp(peak(hp(st(v), 90), 2800, .8, 1.5), -20, 2.5, .01, .15))


# 快四：十六小节，前八小节单簧管，后八小节小提琴
FOX = [(0, .5, 3, 0), (.5, .5, 5, 0), (1, 1, 6, 0), (2.5, .5, 2, 1), (3, 1, 1, 1), (4, 1.5, 6, 0), (5.5, .5, 5, 0), (6, 1.5, 3, 0),
       (8, .5, 2, 0), (8.5, .5, 3, 0), (9, 1, 5, 0), (10.5, .5, 1, 1), (11, 1, 7, 0), (12, 2.5, 6, 0), (15, .5, 5, 0), (15.5, .5, 6, 0),
       (16, .5, 3, 0), (16.5, .5, 5, 0), (17, 1, 6, 0), (18.5, .5, 3, 1), (19, 1, 2, 1), (20, 1.5, 7, 0), (21.5, .5, 6, 0), (22, 1.5, 7, 0),
       (24, 1, 1, 1), (25, .5, 6, 0), (25.5, .5, 5, 0), (26, 1.5, 6, 0), (28, 1, 2, 0), (29, 1, 3, 0), (30, 1.5, 5, 0)]
TROT = [(32, 1, 2, 1), (33, .5, 1, 1), (33.5, .5, 6, 0), (34, 1.5, 2, 1), (36, 1, 2, 1), (37, .5, 3, 1), (37.5, .5, 2, 1), (38, 1.5, 6, 0),
        (40, 1, 1, 1), (41, .5, 6, 0), (41.5, .5, 5, 0), (42, 1.5, 1, 1), (44, 2, 6, 0), (47, .5, 5, 0), (47.5, .5, 6, 0),
        (48, 1, 2, 1), (49, .5, 1, 1), (49.5, .5, 7, 0), (50, 1.5, 2, 1), (52, 1, 3, 1), (53, 1, 2, 1), (54, 1.5, 7, 0),
        (56, 1, 2, 1), (57, 1, 7, 0), (58, 1.5, 5, 0), (60, 1, 3, 0), (61, 1, 5, 0), (62, 1.5, 6, 0)]
FOX_CH = [["D"], ["Bm"], ["Em7"], ["A7"], ["D"], ["F#7"], ["Bm"], ["A7"], ["G"], ["G"], ["D"], ["Bm"], ["E7"], ["E7"], ["A7"], ["A7"]]


def radio():
    s = Song(93, 16, swing=.3, tail=3, name="radio", human=.006)
    ch = chords(FOX_CH)
    bs = [(b + k, .9, (r if r > 31 else r + 12) + (0 if k == 0 else 7 if r < 36 else -5), .85) for b, _, r, _, _ in ch for k in (0, 2)]
    bass = phone(norm(font(s.notes(bs, "bs"), s.n, 0, 32)))
    chop = [(b + k + .01 * i, .28 if k % 2 else .4, m, .55 if k % 2 else .3) for b, _, _, h, _ in ch for k in range(4) for i, m in enumerate(h[-3:])]
    gt = wood(s, chop, "gt")
    kit = drums(s, groove(range(16), {"h": "3.6.3.63", "k": "4...4...", "s": "..2...2."}), room=.2, rt=.4)
    cl = font(s.notes(line(FOX, 0, .75), "cl", leg=.95), s.n, 0, 71, vib=(5.2, 8, .35))
    vn = bow(s, line(TROT, 0, .75), "vn", 40, 0, 1.2, .01)
    ans = [(b + 1, 2.6, m, .4) for b, _, _, h, _ in ch for m in h[-3:]]
    pad = lp(font(s.notes(ans, "ac"), s.n, 0, 21), 3500)
    x = norm(bass) * db(-3) + norm(gt) * db(-5) + norm(kit) * db(-9) + (norm(cl) + norm(vn)) * db(1) + norm(pad) * db(-13)
    x = lp(hp(verb(x, .7, .12), 130), 6500)                     # 收音机的小喇叭
    n = n_of(64 * 60 / 93)
    y = x[:n].copy()
    y[:len(x) - n] += x[n:]                                     # 尾巴叠回开头，接得上
    y = comp(st(y.mean(1)) * db(-20 - loud(st(y.mean(1)))), -22, 2, .01, .15)
    return limit(y * db(-19 - loud(y)), -3)


# 老摇滚：十六小节，前八小节萨克斯，中间四小节铜管一问一答，末了四小节收回来
JIVE = [(0, .5, 3, 0), (.5, .5, 5, 0), (1, 1, 6, 0), (2.5, .5, 6, 0), (3, .5, 5, 0), (3.5, 1, 6, 0), (5, .5, 1, 1), (5.5, 1.5, 6, 0),
        (8, .5, 3, 0), (8.5, .5, 5, 0), (9, 1, 6, 0), (10.5, .5, 1, 1), (11, .5, 6, 0), (11.5, 1, 2, 1), (13, .5, 1, 1), (13.5, 1.5, 6, 0),
        (16, .5, 1, 1), (16.5, .5, 1, 1), (17, 1, 3, 1), (18.5, .5, 2, 1), (19, .5, 1, 1), (19.5, 1, 6, 0), (21, .5, 5, 0), (21.5, 1.5, 6, 0),
        (24, .5, 3, 0), (24.5, .5, 5, 0), (25, .5, 6, 0), (25.5, .5, 5, 0), (26, .5, 3, 0), (26.5, 1, 2, 0), (28, .5, 2, 0), (28.5, .5, 3, 0), (29, 1.5, 1, 0),
        (32, .5, 2, 1), (32.5, .5, 2, 1), (33, 1, 3, 1), (34.5, 1, 2, 1), (40, .5, 2, 1), (40.5, .5, 1, 1), (41, 1, 7, 0), (42.5, 1, 6, 0),
        (48, .5, 3, 1), (48.5, .5, 2, 1), (49, 1, 1, 1), (50.5, .5, 6, 0), (51, .5, 1, 1), (51.5, 1, 6, 0), (53, .5, 5, 0), (53.5, 1.5, 3, 0),
        (56, .5, 3, 0), (56.5, .5, 5, 0), (57, .5, 6, 0), (57.5, .5, 1, 1), (58, .5, 2, 1), (58.5, 1, 1, 1), (60, 2, 1, 1)]
JIVE_CH = [["D"], ["Bm7"], ["D"], ["Bm7"], ["G"], ["G"], ["Em7"], ["A7"], ["G"], ["G"], ["A7"], ["A7"], ["D"], ["Bm7"], ["Em7"], ["D", "A7"]]


# 上台那一支：前十二小节一样，末了两小节收住，第五十六拍一起砸下来，正好是亮相（curtain3d.gd）
SHOW = [x for x in JIVE if x[0] < 48] + [(48, .5, 3, 1), (48.5, .5, 2, 1), (49, .5, 1, 1), (49.5, .5, 2, 1), (50, 1, 3, 1), (51, 1, 5, 1), (52, .5, 3, 1), (52.5, .5, 2, 1), (53, .5, 1, 1), (53.5, .5, 6, 0), (54, .5, 1, 1), (54.5, 1, 2, 1), (56, 2.5, 1, 1)]


def jive(show=False):
    """show：上台跳的，不过收音机，铜管多，末了收住；不然是收音机里那支，首尾相接。"""
    s = Song(160, 16, swing=.3, tail=3, name="jive", human=.005)
    ch = chords(JIVE_CH[:12] + [["D", "Bm7"], ["Em7", "A7"]] if show else JIVE_CH)
    bs = [(56, 2.4, 38, .95)] if show else []
    for b, du, r, _, nm in ch:
        r2, three = r if r > 31 else r + 12, 3 if "m" in nm else 4
        bs += [(b + k, .85, r2 + x - (12 if r2 + x > 47 else 0), .92 if k == 0 else .8) for k, x in enumerate((0, three, 7, 9 if three == 4 else 10)[:int(du)])]
    bass = phone(norm(font(s.notes(bs, "bs"), s.n, 0, 32)))
    ev = {**groove(range(14 if show else 16), {"r": "7.56.567", "k": "6.4.6.4.", "s": "..8...9."}), "c": [(0, .5), (32, .5)], "t2": [(31, .6), (63, .6)], "t3": [(31.5, .7), (63.5, .7)]}
    if show:
        ev.update(c=[(0, .6), (16, .5), (32, .7), (48, .6), (56, 1)], t2=[(31, .7), (55, .9)], t3=[(31.5, .8), (55.33, .9), (55.67, 1)], k=ev["k"] + [(56, 1)])
    kit = drums(s, ev, room=.25, rt=.4)
    chop = [(b + k + .006 * i, .2, m + (12 if m < 57 else 0), .7) for b, du, _, h, _ in ch for k in range(1, int(du), 2) for i, m in enumerate(h[-3:])]
    gt = wood(s, sorted(chop), "gt")
    end = [(56 + .02 * i, 2.4, m, .8) for i, m in enumerate((50, 57, 62, 66, 69, 71))] if show else []
    pn = end + [(b + k * .5, .3, m + 12, .72 if k % 2 == 0 else .5) for b, du, _, h, _ in ch for k in range(int(du * 2)) for m in (h[-3:] if k % 4 in (0, 3) else h[-1:])]
    piano = font(s.notes(pn, "pn"), s.n, 0, 0)
    sax = bow(s, line(SHOW if show else JIVE, 0, .85), "sx", 65, 0, 2.5, .0)
    ans = [(b + x, d, m, .85) for b, _, _, h, _ in ch if b in ((36, 44, 4, 12, 20, 28) if show else (36, 44, 4, 12)) for x, d in ((1.5, .3), (2.5, .3), (3, .6)) for m in h[-3:]]
    if show:
        ans += [(b + x, d, m, .9) for b, x, d in ((48, 0, .3), (48, 1.5, .3), (52, 0, .3), (52, 1.5, .3), (54, 0, .4), (54, 1, .4), (56, 0, 2.2)) for m in (62, 66, 69)]
    brass = font(s.notes(ans, "br"), s.n, 0, 61)
    x = norm(bass) * db(-2) + norm(kit) * db(-5) + norm(gt) * db(-8) + norm(piano) * db(-7) + norm(sax) * db(1) + norm(hp(brass, 180)) * db(-5)
    if show:
        x = verb(x + norm(hp(brass, 180)) * db(-8), 1.3, .16)
        x = x[:n_of(56 * JIVE_BEAT + 2.6)]
        x[-n_of(1.2):] *= np.linspace(1, 0, n_of(1.2))[:, None] ** 1.5
        x = comp(x * db(-20 - loud(x)), -20, 2.5, .008, .12)
        return limit(x * db(-18 - loud(x)), -2.5)
    x = lp(hp(verb(x, .6, .1), 110), 8000)
    n = n_of(64 * JIVE_BEAT)
    y = x[:n].copy()
    y[:len(x) - n] += x[n:]
    y = comp(st(y.mean(1)) * db(-20 - loud(st(y.mean(1)))), -20, 2.5, .008, .12)
    return limit(y * db(-19 - loud(y)), -3)


JIVE_BEAT = .375
PAD = {"pad_fast": .50, "pad_mid": .58, "pad_slow": .70}          # 一拍几秒
PAD_CH = [["Bm"], ["G"], ["D"], ["A"], ["Bm"], ["G"], ["Em"], ["A"], ["G"], ["A"], ["Bm"], ["D"], ["G"], ["A"], ["Bm"], ["D"]]


def pad(name):
    """十六小节六十四拍，首尾相接：前八小节分解和弦打底，后八小节副歌。"""
    s = Song(60 / PAD[name], 16, tail=2.5, name=name, human=0)
    ch, B = prog(PAD_CH), range(64)
    drop = [b for b in B if b != 31]
    kk, cp, ht = kick(50, 200, .03, .22, .35, 1.8), clap(.15), hat(.04)
    beat = s.hits([(b, .95) for b in drop], kk, "k") + .5 * s.hits([(b, .8) for b in drop if b % 2], cp, "c") + .32 * s.hits([(b + .5, .8) for b in B], ht, "h") + .12 * s.hits([(b + q, .5) for b in B for q in (.25, .75)], ht, "h2")
    beat += .5 * s.hits([(31 + q, .5 + .15 * i) for i, q in enumerate((0, .25, .5, .75))], cp, "f")                       # 进副歌前头那一串
    s.kicks = drop
    low = [(b + q, .42, (r if r > 31 else r + 12) + (12 if q else 0), .9) for bar, _, r, _, _ in ch for b in np.arange(bar, bar + 4) for q in (0, .5)]
    bass = phone(norm(mono_line(s.notes(low, "bs"), s.n, 0, 2, 8, .2, 0, 700, 2600, .12)))
    arp = [(bar + .25 * i, .22, sorted(h)[(0, 2, 1, 3)[i % 4]] + (12 if i % 8 > 3 else 0), .7 - .15 * (i % 2)) for bar, _, _, h, _ in ch for i in range(16)]
    arps = s.play(arp, lambda m, d, v: synth(m, d, v, 3, 9, .7, 0, 1800, 3500, .1), "ar")
    saw = [(b, 3.9, m, .5) for b, _, _, h, _ in ch if b >= 32 for m in h]
    saws = s.duck(s.play(saw, lambda m, d, v: synth(m, d, v, 7, 18, 1, 0, 3200, 1500), "sw"), .6, .3)
    tune = line([(32 + b, d, x, o) for b, d, x, o in HOOK_Q + HOOK_M], 0, .85) + [(b, .45, m + 12, .6) for b, m in ((3, 66), (3.5, 69), (7, 71), (7.5, 69), (11, 66), (11.5, 69), (15, 73), (15.5, 71), (19, 66), (19.5, 69), (23, 71), (23.5, 74), (27, 71), (27.5, 69))]
    lead = s.play(tune, lambda m, d, v: synth(m, d, v, 5, 14, .8, 0, 4200, 3000, .2), "ld")
    x = norm(beat) + norm(bass) * db(-2) + norm(s.duck(arps, .4)) * db(-9) + norm(saws) * db(-10) + verb(norm(lead), .9, .16) * db(0)
    n = n_of(64 * PAD[name])
    y = x[:n].copy()
    y[:len(x) - n] += x[n:]
    y = comp(st(hp(lp(y, 9500), 60).mean(1)), -18, 3, .005, .1)
    y = comp(y * db(-20 - loud(y)), -20, 2, .01, .15)
    return limit(y * db(-19 - loud(y)), -3)


def render(name):
    if name in PAD:
        return pad(name)
    if name == "radio_fox":
        return radio()
    if name == "radio_jive":
        return jive()
    if name == "stage_show":
        return jive(True)
    kind, side = name.rsplit("_", 1)
    s, x = (hum if kind == "sway" else dance)(kind, side)
    y = verb(x, 1.1, .17)
    y[-n_of(1.4):] *= np.linspace(1, 0, n_of(1.4))[:, None] ** 1.5
    y = comp(st(y.mean(1)) * db(-20 - loud(st(y.mean(1)))), -22, 2, .01, .15)
    return limit(y * db(-19 - loud(y)), -3)


NAMES = [k + "_" + x for k in KINDS for x in "ab"] + ["radio_fox", "radio_jive", "stage_show", *PAD]

if __name__ == "__main__":
    from .made import save
    import sys
    save([n for n in NAMES if not sys.argv[1:] or n in sys.argv[1:]], render, "")
