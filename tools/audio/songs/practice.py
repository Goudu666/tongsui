"""一直弹琴的时候听见的：同一段主题，手生、会了、手熟三个样子，吉他和钢琴各一套，首尾接得上。

    python3 -m songs.practice        # 在 tools/audio 里跑，出 client/audio/sfx/play_{guitar,piano,huqin,sing_f,sing_m,choir}_{raw,mid,good}.ogg，记进 manifest.json

手生：一个音一个音地找，弹错了停一下重来，和弦按不实。会了：拍子稳，和弦整。手熟：旋律、和弦、低音一只手里全有。
速度对着小人的手（pursuit3d.gd 的 _strum、_keys：吉他一秒 1.15 到 1.62 拍，琴 0.95 到 1.55 拍）。
"""
from pathlib import Path

from . import live, voice
from .band import bars_of, chords, picking, steel, strum as strums
from .engine import *
from .palette import norm
from .theme import *

ROWS = [["G"], ["A"], ["F#m"], ["Bm"], ["Em"], ["A"], ["D"], ["D"]]
HOOK = sorted(HOOK_Q + HOOK_M)


def clumsy(seq, key, slow=1.0):
    """新手：该连的断了，错按旁边一个键，停住，再弹对。每四小节错一回，错在哪儿是定死的。"""
    g, out, late = rng("clumsy", key), [], 0.0
    for i, (b, d, m, v) in enumerate(seq):
        late = max(0.0, late * .5 + g.normal() * .05)
        if i % 9 == 4:                                                    # 错了，「啧」，重来
            out.append((b + late, .3, m + (1 if i % 2 else -1), v * .8))
            late += .42
        out.append((b + late, min(d, .8) * .8, m, v * (.75 + .2 * g.random())))
    return out


def guitar(level):
    s = Song({"raw": 72, "mid": 84, "good": 95}[level], 8, name="guitar" + level, human={"raw": .012, "mid": .006, "good": .004}[level])
    s.n += SR * 4
    if level == "raw":
        a = [(*x, 0, False) for x in clumsy(L(HOOK[:5] + HOOK[5:10], 0, vel=.6), "g")]
        c = [x for bar in (4, 5, 6) for x in strums(bars_of(chords([["Em"], ["A"], ["D"]], 16), {bar}), "D.D.D...", .55)]
        g = rng("dead")
        c = [(b, d, m, v, i, True if g.random() < .3 else mu) for b, d, m, v, i, mu in c]        # 有几根弦没按实，噗的一声
        x = steel(s, [*[(b, d, m, v, i, mu) for b, d, m, v, i, mu in a], *c], "g")
    elif level == "mid":
        x = steel(s, strums(bars_of(chords(ROWS), range(8)), "D.DU.UDU", .62), "g")
    else:
        pk = picking(bars_of(chords(ROWS), range(8)), "b.3.b.4.", .42, ring=2.6)
        x = norm(steel(s, pk, "p")) * .75 + norm(steel(s, [(*x, 0, False) for x in L(HOOK, 0, vel=.75)], "m"))
        if live.ready():
            x = x + .5 * norm(live.sfz([(s.t(b), d * .6, m, v) for b, d, m, v in L(HOOK, 0, vel=.7)], s.n, live._file(live.K + "shinyguitar/Programs/main.sfz"), ((100, 127),)))
    return s, peak(hp(x, 75), 3200, .8, 2)


def piano(level):
    s = Song({"raw": 62, "mid": 78, "good": 90}[level], 8, name="piano" + level, human={"raw": .012, "mid": .006, "good": .004}[level])
    s.n += SR * 4
    mel = L(HOOK, 0, oct=0, vel=.55)
    if level == "raw":
        q = clumsy(mel[:16], "p")
        q += [(b, 1.2, m, .4) for b, _, low, h, _ in chords(ROWS[:3], 0) for m in (low + 12,)]
    elif level == "mid":
        q = mel + [(b + k * 2, 1.9, m, .4) for b, du, low, h, nm in prog([["G"], ["A"], ["F#m11"], ["Bm7"], ["Em"], ["A"], ["D"], ["D"]]) for k in (0, 1) for m in ([low + 12] if k == 0 else [x - 12 if x > 64 else x for x in h[:3]])]
    else:
        q = [(b, d * 1.1, m + 12, v * 1.1) for b, d, m, v in mel] + [(b, d, m, v * .7) for b, d, m, v in mel if d >= 1]
        for b, du, low, h, nm in prog([["Gmaj9"], ["A13sus"], ["F#m11"], ["Bm9"], ["Em9"], ["A13"], ["D6/9"], ["D6/9"]]):
            run = [low, low + 12, *h, h[1], h[0]]
            q += [(b + i * .5, 2.2 if i else 3.9, m, (.5 if i == 0 else .33)) for i, m in enumerate(run[:8])]
    N = [(t, d + (.0 if level == "raw" else .15), m, v) for t, d, m, v, *_ in s.notes(q, "p")]
    return s, font(N, s.n, 0, 0)


def _erhu(N, n, key, rough=0.0):
    """小提琴的录音，过二胡的身子：蟒皮蒙的小琴筒，低的没有，中间鼻音重；音和音之间滑过去。"""
    x = font(N, n, 0, 40, slide_t=.07, vib=(5.8, 30, .22))
    x = norm(hp(x, 260))
    if rough:                                                       # 弓没走直：毛毛的一层沙声跟着响
        e = np.sqrt(np.maximum(0, uniform_filter1d(x.mean(1) ** 2, 2000)))
        x = x + rough * (hp(lp(rng(key, "bow").standard_normal(n), 6000), 1500) * e)[:, None]
    return lp(peak(peak(peak(x, 620, 1.4, 4), 1350, 1.6, 5), 2900, 1.2, 4), 7500)


def huqin(level):
    s = Song({"raw": 60, "mid": 72, "good": 80}[level], 8, name="huqin" + level, human={"raw": .012, "mid": .006, "good": .005}[level])
    s.n += SR * 4
    seq = L(HOOK, 0, vel=.62)
    if level == "raw":
        q = [(b, d, m, v, 1.1 if i % 5 == 2 else 0.0) for i, (b, d, m, v) in enumerate(clumsy(seq[:16], "h"))]       # 摸着音找，好几个是从旁边滑上去的
        return s, _erhu([(*x[:4], y[4]) for x, y in zip(s.notes([z[:4] for z in q], "h"), q)], s.n, "h", .35)
    q = []
    for i, (b, d, m, v) in enumerate(seq):
        if level == "good" and d >= 1.5:                                                    # 长音前头垫一个倚音
            q.append((b - .12, .12, m + 2, v * .7))
        q.append((b, d * 1.02, m, v))
    N = s.notes(q, "h", leg=1.02)
    N = [(a, d, m, v, (-2.0 if level == "good" else -1.0) if d > .5 and i % 2 == 0 else -.4) for i, (a, d, m, v, *_) in enumerate(N)]
    return s, _erhu(N, s.n, "h", .1 if level == "mid" else .04)


def _off(N, key, cents, late):
    """唱不准：一个音偏一点，进得有早有晚。"""
    g = rng("off", key)
    return [(max(0, a + g.normal() * late), d, m + g.normal() * cents / 100, v, *r) for a, d, m, v, *r in N]


def sing(level, man):
    s = Song({"raw": 72, "mid": 80, "good": 84}[level], 8, name="sing" + level, human=.006)
    s.n += SR * 4
    N = s.notes([(b, d, m - (12 if man else 0), v) for b, d, m, v in L(HOOK, 0, vel=.7)], "s", leg=.96)
    N = _off(N, level + str(man), {"raw": 34, "mid": 10, "good": 3}[level], {"raw": .045, "mid": .015, "good": .008}[level])
    if level == "raw":
        N = [(a, d * .72, *r) for a, d, *r in N]                                             # 一口气撑不满
    y = voice.sing(N, s.n, {"raw": ("u",), "mid": ("u", "o"), "good": ("ua", "a", "o", "a")}[level], ("sg", level, man), man, scoop={"raw": 1.8, "mid": 1.0, "good": .7}[level],
                   vib=(5.4, {"raw": 0, "mid": 14, "good": 34}[level], .3), breath={"raw": 1.5, "mid": 1.15, "good": .95}[level])
    return s, peak(hp(st(y), 90), 3000, .8, 2)


def choir(level):
    """带街坊合唱：三个声部，十一个人。生的时候各唱各的，练好了齐。"""
    s = Song(78, 8, name="choir" + level, human=.004)
    s.n += SR * 4
    tune = s.notes(L(HOOK, 0, vel=.7), "c", leg=.98)
    scale = [60, 62, 64, 66, 67, 69, 71, 73, 74, 76, 78, 79, 81, 83]
    down = lambda m, k: scale[max(0, min(range(len(scale)), key=lambda i: abs(scale[i] - m)) - k)]
    low = [(s.t(b), s.t(b + du) - s.t(b), r + 12 if r < 40 else r, .6) for b, du, r, _, _ in chords(ROWS)]
    out = np.zeros((s.n, 2))
    c, late = {"raw": (30, .06), "mid": (13, .025), "good": (6, .012)}[level]
    for i in range(11):
        man = i >= 6
        N = tune if i < 4 else [(a, d, down(m, 2), v) for a, d, m, v, *_ in tune] if i < 6 else [(a, d, m - 12, v) for a, d, m, v, *_ in tune] if i < 9 else low
        y = voice.sing(_off(N, (level, i), c, late), s.n, ("a", "o") if i % 2 else ("o", "a"), ("ch", i), man, vib=(5.2 + .1 * i, 14, .35))
        p = (i * 4 % 11) / 5 - 1
        out += pan(st(y), p * .7) * (.8 if i >= 9 else 1)
    return s, hp(out, 80)


def loop(s, x):
    """尾巴叠回开头，接缝听不出来。"""
    n = n_of(s.bars * 4 * 60 / s.bpm)
    y = x[:n].copy()
    t = x[n:]
    y[:len(t)] += t[:n]
    return y


def render(name):
    kind, level = name.rsplit("_", 1)
    s, x = {"guitar": guitar, "piano": piano, "huqin": huqin, "sing_f": lambda v: sing(v, False), "sing_m": lambda v: sing(v, True), "choir": choir}[kind](level)
    y = loop(s, verb(norm(x), *((1.3, .24) if kind == "choir" else (.5, .12))))
    y = comp(y * db(-20 - loud(y)), -22, 2, .01, .15)
    return limit(y * db(-19 - loud(y)), -3)


def made_song():
    """写成一首歌那一下：主题的末一句落在主和弦上，钢琴带着木吉他和钟琴，四秒收住。"""
    s = Song(92, 2, name="made", human=.004)
    s.n = int(SR * 5.2)
    tune = [(0, .5, 74, .7), (.5, .5, 73, .7), (1, .5, 71, .75), (1.5, .5, 73, .75), (2, 3.5, 74, .85)]
    pn = tune + [(0, 1, 43, .5), (0, 1, 59, .4), (1, 1, 45, .5), (1, 1, 61, .4), (2, 4, 38, .65), (2.03, 4, 57, .5), (2.06, 4, 62, .5), (2.09, 4, 66, .55), (2.12, 4, 69, .55)]
    x = norm(font(s.notes(pn, "p"), s.n, 0, 0)) + .5 * norm(steel(s, strums([(0, 1, "G"), (1, 1, "A"), (2, 4, "D")], "D.D.D.......", .6), "g")) + .3 * norm(font(s.notes([(b, d, m + 12, v) for b, d, m, v in tune], "gl"), s.n, 0, 9))
    y = verb(x, 1.4, .2)
    y[-n_of(1.2):] *= np.linspace(1, 0, n_of(1.2))[:, None] ** 1.5
    return limit(y * db(-18 - loud(y)), -3)


NAMES = [k + "_" + v for k in ("guitar", "piano", "huqin", "sing_f", "sing_m", "choir") for v in ("raw", "mid", "good")]

if __name__ == "__main__":
    import json

    from tongsui_audio.dsp import lufs, peak_db, write_ogg
    out = Path(__file__).resolve().parents[3] / "client" / "audio"
    man = json.loads((out / "manifest.json").read_text())
    import sys
    for nm in [x for x in NAMES if not sys.argv[1:] or x.rsplit("_", 1)[0] in sys.argv[1:]]:
        y = render(nm).mean(1)
        rel = "sfx/play_%s.ogg" % nm
        write_ogg(out / rel, y, 1.0)
        man["files"][rel] = dict(seconds=round(len(y) / SR, 3), lufs=round(lufs(y), 1), peak=round(peak_db(y), 1), loop=True, bytes=(out / rel).stat().st_size)
        print(rel, man["files"][rel])
    if not sys.argv[1:] or "made_song" in sys.argv[1:]:
        y = made_song()
        write_ogg(out / "sfx/made_song.ogg", y, 2.0)
        man["files"]["sfx/made_song.ogg"] = dict(seconds=round(len(y) / SR, 3), lufs=round(lufs(y), 1), peak=round(peak_db(y), 1), loop=False, bytes=(out / "sfx/made_song.ogg").stat().st_size)
    man["files"] = dict(sorted(man["files"].items()))
    (out / "manifest.json").write_text(json.dumps(man, ensure_ascii=False, indent=1) + "\n")
