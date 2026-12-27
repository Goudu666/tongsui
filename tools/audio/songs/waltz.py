"""两个人搂着跳的那支曲子：全套配乐的主题改成三拍子。跳起来一轮三十二拍（八小节方步，外加八拍转圈、贴着、踩了脚），曲子也写三十二拍，
末了八拍拖住一个长音，正好让人转完那一圈。

    python3 -m songs.waltz        # 在 tools/audio 里跑，出 client/audio/sfx/waltz_*.ogg、sway_*.ogg，记进 manifest.json

waltz  慢三步：吉他嘣嚓嚓、手风琴、小提琴，家里收音机那个味道。快慢两版（手生的、上了岁数的跳得慢），剩下那点差头由游戏调
sway   厨房里慢慢晃：一把吉他，嘴里哼着，青哼一遍，梅哼一遍
一拍几秒和 client/scripts/world3d/ballroom3d.gd 是同一份数，client/tests/unit_work_sound.gd 会对。
"""
from . import voice
from .band import bars_of, bow, chords, picking, strum, wood
from .engine import *
from .palette import norm
from .theme import P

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


def render(name):
    kind, side = name.rsplit("_", 1)
    s, x = (hum if kind == "sway" else dance)(kind, side)
    y = verb(x, 1.1, .17)
    y[-n_of(1.4):] *= np.linspace(1, 0, n_of(1.4))[:, None] ** 1.5
    y = comp(st(y.mean(1)) * db(-20 - loud(st(y.mean(1)))), -22, 2, .01, .15)
    return limit(y * db(-19 - loud(y)), -3)


NAMES = [k + "_" + x for k in KINDS for x in "ab"]

if __name__ == "__main__":
    from .made import save
    save(NAMES, render, "")
