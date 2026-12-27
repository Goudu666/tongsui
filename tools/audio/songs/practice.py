"""一直弹琴的时候听见的：同一段主题，手生、会了、手熟三个样子，吉他和钢琴各一套，首尾接得上。

    python3 -m songs.practice        # 在 tools/audio 里跑，出 client/audio/sfx/play_{guitar,piano}_{raw,mid,good}.ogg，记进 manifest.json

手生：一个音一个音地找，弹错了停一下重来，和弦按不实。会了：拍子稳，和弦整。手熟：旋律、和弦、低音一只手里全有。
速度对着小人的手（pursuit3d.gd 的 _strum、_keys：吉他一秒 1.15 到 1.62 拍，琴 0.95 到 1.55 拍）。
"""
from pathlib import Path

from . import live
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


def loop(s, x):
    """尾巴叠回开头，接缝听不出来。"""
    n = n_of(s.bars * 4 * 60 / s.bpm)
    y = x[:n].copy()
    t = x[n:]
    y[:len(t)] += t[:n]
    return y


def render(name):
    kind, level = name.split("_")
    s, x = {"guitar": guitar, "piano": piano}[kind](level)
    y = loop(s, verb(norm(x), .5, .12))
    y = comp(y * db(-20 - loud(y)), -22, 2, .01, .15)
    return limit(y * db(-19 - loud(y)), -3)


NAMES = [k + "_" + v for k in ("guitar", "piano") for v in ("raw", "mid", "good")]

if __name__ == "__main__":
    import json

    from tongsui_audio.dsp import lufs, peak_db, write_ogg
    out = Path(__file__).resolve().parents[3] / "client" / "audio"
    man = json.loads((out / "manifest.json").read_text())
    for nm in NAMES:
        y = render(nm).mean(1)
        rel = "sfx/play_%s.ogg" % nm
        write_ogg(out / rel, y, 1.0)
        man["files"][rel] = dict(seconds=round(len(y) / SR, 3), lufs=round(lufs(y), 1), peak=round(peak_db(y), 1), loop=True, bytes=(out / rel).stat().st_size)
        print(rel, man["files"][rel])
    man["files"] = dict(sorted(man["files"].items()))
    (out / "manifest.json").write_text(json.dumps(man, ensure_ascii=False, indent=1) + "\n")
