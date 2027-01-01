"""四面走的街上，三处有人在弄出调子来的地方。

    KOKORO=模型文件夹 python town_cries.py drill pavilion     # 先把喊拍子的、唱的念好（见 town_cries.py）
    python3 -m songs.street                                 # 在 tools/audio 里跑，出 client/audio/amb/drill_song.ogg、arcade_room.ogg、pavilion_song.ogg，记进 manifest.json

drill_song     学校大喇叭放的操：两节，每节四个八拍，真有人喊「一二三四五六七八，二二三四」。一分钟 116 拍，首尾相接
arcade_room    游戏厅：五台机子各放各的招客曲，都定在同一个调、同样快慢的倍数上，合在一起乱而不吵；底下是投币、打中、摇杆和按键
pavilion_song  公园亭子里：一把胡琴托着一位大姐清唱，两句，当中胡琴接话
"""
import os
from pathlib import Path

from .band import bow, chords, drums, groove, wood
from .engine import *
from .opera import hit, strike
from .palette import norm
from .practice import _erhu
from .theme import P

HOME = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "tongsui"


def wrap(x, n):
    """尾巴叠回开头，接得上。"""
    y = x[:n].copy()
    y[:len(x) - n] += x[n:]
    return y


# ------------------------------------------------------------------ 课间操
# 一节三十二拍。头一节抬手踏步，短音多；第二节伸展，音拉长
STEP = [(0, 1, 5, 0), (1, 1, 1, 1), (2, 1, 3, 1), (3, 1, 1, 1), (4, 1.5, 2, 1), (5.5, .5, 1, 1), (6, 2, 6, 0), (8, 1, 6, 0), (9, 1, 1, 1), (10, 1, 2, 1), (11, 1, 1, 1), (12, 1.5, 6, 0), (13.5, .5, 5, 0), (14, 2, 3, 0),
        (16, 1, 5, 0), (17, 1, 1, 1), (18, 1, 3, 1), (19, 1, 5, 1), (20, 1.5, 3, 1), (21.5, .5, 2, 1), (22, 2, 1, 1), (24, 1, 2, 1), (25, 1, 3, 1), (26, 1, 2, 1), (27, 1, 6, 0), (28, 1, 5, 0), (29, 1, 7, 0), (30, 2, 1, 1)]
REACH = [(0, 3, 3, 1), (3, 1, 2, 1), (4, 3, 1, 1), (7, 1, 5, 0), (8, 3, 6, 0), (11, 1, 1, 1), (12, 4, 5, 0), (16, 3, 3, 1), (19, 1, 5, 1), (20, 3, 2, 1), (23, 1, 1, 1), (24, 2, 6, 0), (26, 2, 7, 0), (28, 3.5, 1, 1)]
STEP_CH = [["D"], ["G"], ["G"], ["A"], ["D"], ["G"], ["Em"], ["A", "D"]]
REACH_CH = [["Bm"], ["D"], ["G"], ["A"], ["Bm"], ["G"], ["Em", "A"], ["D"]]


def drill():
    bars = 18                                                            # 头尾各一小节过门：八拍里镲和鼓领着，喊拍子的换口气
    s = Song(116, bars, tail=2.5, name="drill", human=.004)
    rows = [["A"]] + STEP_CH + [["A"]] + REACH_CH
    ch = chords(rows)
    tune = [(4 + b, d * .9, P(x, o), .85) for b, d, x, o in STEP] + [(40 + b, d * .96, P(x, o), .8) for b, d, x, o in REACH]
    lead = [(b, x) for b, x in enumerate((5, 6, 7, 2))]
    pick = [(b, .9, P(x, 0 if x > 4 else 1), .8) for b, x in lead] + [(36 + b, .9, P(x, 0 if x > 4 else 1), .8) for b, x in lead]
    brass = font(s.notes([q for q in tune if q[0] < 36] + pick, "tp", leg=.9), s.n, 0, 61)
    strings = bow(s, [q for q in tune if q[0] >= 36], "vn", 48, 0, 1.0, .01)
    piano = font(s.notes([(b, d, m + 12, v * .8) for b, d, m, v in tune], "pn"), s.n, 0, 0)
    bs = [(b + k, .8, (r if r > 31 else r + 12) + (0 if k % 4 == 0 else -5), .85) for b, du, r, _, _ in ch for k in range(0, int(du), 2)]
    bass = phone(norm(font(s.notes(bs, "bs"), s.n, 0, 32)))
    off = [(b + k, .4, m, .6) for b, du, _, h, _ in ch for k in range(1, int(du), 2) for m in h[-3:]]
    chop = font(s.notes(off, "ac"), s.n, 0, 21)
    pad = font(s.notes([(b, du * .97, m, .45) for b, du, _, h, _ in ch if b >= 36 for m in h[-3:]], "pad"), s.n, 0, 48)
    kit = drums(s, groove(range(bars), {"k": "6...6...", "s": "..5...55", "h": "3.3.3.3."}), room=.2, rt=.4)
    y = norm(brass) * db(0) + norm(strings) * db(0) + norm(piano) * db(-7) + norm(bass) * db(-4) + norm(chop) * db(-9) + norm(pad) * db(-10) + norm(kit) * db(-8)
    y = y.mean(1)
    sung = np.zeros(len(y))
    for part in (4, 40):
        for i in range(4):
            v = np.load(HOME / "drill" / ("%d.npy" % i))
            a = n_of(s.t(part + i * 8)) if hasattr(s, "t") else n_of((part + i * 8) * 60 / 116)
            v = v[:len(sung) - a]
            sung[a:a + len(v)] += v / np.abs(v).max()
    e = np.sqrt(np.maximum(0, uniform_filter1d(sung ** 2, n_of(.12))))
    y = y / np.sqrt(np.mean(y ** 2)) * .1 * db(-7 * np.clip(e / (e.max() * .3), 0, 1)) + sung / (np.sqrt(np.mean(sung[np.abs(sung) > .02] ** 2))) * .18
    y = lp(hp(hp(y, 300), 300), 4600)                                     # 电线杆上两只大喇叭，隔着操场一先一后
    y = np.tanh(peak(y, 1300, .9, 3) * 3) / 3
    y = np.concatenate([y, np.zeros(SR)])
    for late, g in ((.19, .22), (.37, .1)):
        k = n_of(late)
        y[k:] += lp(y[:-k].copy(), 2200) * g
    y = verb(np.stack([y, y], 1), 1.2, .14, 3800).mean(1)
    return wrap(y, n_of(bars * 4 * 60 / 116)), True


# ------------------------------------------------------------------ 游戏厅
def chip(m, d, duty=.25, v=1.0, arp=()):
    """方波：老机子只有这几样音色。arp 一个音里飞快地轮着几个音，听着像和弦。"""
    n = n_of(d)
    t = np.arange(n) / SR
    f = hz(m) * (2 ** (np.array(arp, float)[(t * 50).astype(int) % len(arp)] / 12) if len(arp) else 1)
    ph = (np.cumsum(f * np.ones(n)) / SR) % 1.0
    y = lp(np.where(ph < duty, 1.0, -1.0) - (2 * duty - 1), 8500)
    e = np.minimum(1, t / .002) * np.exp(-t / (d * 1.5)) * np.clip((d - t) / .006, 0, 1)
    return y * e * v


def noise(d, dec, hold=1, key=0, v=1.0):
    g = rng("arcade", key)
    n = n_of(d)
    x = np.repeat(g.standard_normal(n // hold + 1), hold)[:n]
    return np.sign(x) * np.exp(-np.arange(n) / SR / dec) * v


def put(out, at, y):
    a = n_of(at) % len(out)
    k = min(len(y), len(out) - a)
    out[a:a + k] += y[:k]
    out[:len(y) - k] += y[k:]


def arcade():
    beat = .4                                                             # 一分钟 150 拍；慢的那台 75，快的那台 150，齿轮咬着
    total = 64 * beat
    n = n_of(total)
    g = rng("arcade", "room")
    booth = {k: np.zeros(n) for k in ("fight", "race", "space", "puzzle", "far")}
    D = lambda x, o=0: P(x, o)
    roots = [1, 6, 4, 5, 1, 6, 2, 5]
    # 格斗：低音八分音符赶着走，主题短句，打中了「嘭」
    for b in range(64):
        r = D(roots[(b // 8) % 8], -2)
        for h in (0, .5):
            put(booth["fight"], (b + h) * beat, chip(r + (12 if h else 0), beat * .42, .5, .55))
        if b % 2:
            put(booth["fight"], b * beat, noise(.12, .035, 2, b, .35))
    riff = [(0, .5, 6, 0), (.5, .5, 6, 0), (1, .5, 1, 1), (1.5, 1, 3, 1), (3, .5, 2, 1), (3.5, .5, 1, 1), (4, 1, 2, 1), (5, .5, 1, 1), (5.5, 1.5, 6, 0)]
    for bar in range(0, 64, 16):
        for b, d, x, o in riff + [(q[0] + 8, q[1], q[2], q[3]) for q in riff[:5]] + [(12, 3, 5, 0)]:
            put(booth["fight"], (bar + b) * beat, chip(D(x, o), d * beat * .92, .25, .5))
    for t in np.sort(g.uniform(0, total, 15)):
        put(booth["fight"], t, noise(.22, .06, 9, int(t * 100), .9) + .5 * np.sin(2 * np.pi * np.cumsum(150 * np.exp(-np.arange(n_of(.22)) / SR / .05) + 45) / SR))
    # 赛车：长音和弦轮着滚，引擎在底下拉上去又落下来
    for i in range(8):
        r = roots[i]
        put(booth["race"], i * 8 * beat, chip(D(r, 0), 8 * beat * .97, .125, .32, (0, 4 if r in (1, 4, 5) else 3, 7, 12)))
        put(booth["race"], i * 8 * beat, chip(D([3, 1, 6, 2, 5, 3, 4, 7][i], 1), 3.6 * beat, .25, .35))
    t = np.arange(n) / SR
    rpm = 70 + 60 * ((t / 3.2) % 1) + 25 * np.sin(2 * np.pi * t / total)
    booth["race"] += .3 * lp(np.sign(np.sin(2 * np.pi * np.cumsum(rpm) / SR)), 900)
    # 打飞机：啾啾啾，隔一阵炸一个
    for k in range(46):
        at, m = g.uniform(0, total), n_of(.13)
        put(booth["space"], at, .4 * np.sign(np.sin(2 * np.pi * np.cumsum(1900 * np.exp(-np.arange(m) / SR / .05) + 260) / SR)) * np.linspace(1, 0, m))
    for k in range(7):
        put(booth["space"], g.uniform(0, total), noise(.7, .2, 20, 50 + k, .6))
    # 方块：一条跳着走的小调，慢一半
    for i in range(32):
        x = [1, 3, 5, 3, 6, 5, 3, 2, 1, 2, 3, 5, 6, 5, 6, 1][i % 16]
        put(booth["puzzle"], i * 2 * beat, chip(D(x, 1 if x != 1 or i % 16 < 15 else 2), beat * .8, .5, .4))
        put(booth["puzzle"], (i * 2 + 1) * beat, chip(D(x, 0), beat * .5, .5, .22))
    # 投了币：叮——咚；过关一串往上爬
    for k in range(7):
        at = g.uniform(0, total)
        put(booth["far"], at, chip(D(6, 1), .07, .5, .7)), put(booth["far"], at + .07, chip(D(2, 2), .4, .5, .7))
    for k in range(3):
        at = (k * 20 + 9) * beat
        for j, x in enumerate((1, 3, 5, 1, 3, 5)):
            put(booth["far"], at + j * .07, chip(D(x, 1 + j // 3), .08, .25, .6))
    # 每台一只自己的小喇叭：大小、闷亮、远近都不一样
    how = {"fight": (190, 5200, 0), "race": (140, 3800, -5), "space": (420, 6500, -8), "puzzle": (500, 4200, -7), "far": (600, 5500, -6)}
    y = np.zeros(n + n_of(1.2))
    for k, (lo, hi, v) in how.items():
        x = np.concatenate([booth[k][-n_of(.5):], booth[k]])
        x = lp(hp(x, lo), hi)[n_of(.5):]
        y[:n] += x / np.sqrt(np.mean(x ** 2)) * db(v)
    # 摇杆咔嗒、按键啪啪啪：一阵一阵地拍
    tap = np.zeros(n)
    at = 0.0
    while at < total - 1:
        burst = int(g.integers(3, 11))
        for j in range(burst):
            c = hit("板") * g.uniform(.4, 1)
            put(tap, at + j * g.uniform(.085, .11), lp(hp(c, 900), 6000))
        at += burst * .1 + g.uniform(.15, .8)
    y[:n] += tap / np.abs(tap).max() * 1.4
    y = verb(np.stack([y, y], 1), .55, .2, 4200).mean(1)
    return wrap(y, n), True


# ------------------------------------------------------------------ 亭子
OPEN = [(0, 1, 69), (1, .5, 71), (1.5, .5, 69), (2, 1, 66), (3, .5, 64), (3.5, .5, 66), (4, 1.5, 69), (5.5, .5, 66), (6, 1.9, 64)]
REPLY = [(0, .5, 66), (.5, .5, 69), (1, 1, 71), (2, .5, 69), (2.5, .5, 66), (3, .9, 69)]
CLOSE = [(0, .5, 62), (.5, .5, 64), (1, 1, 66), (2, .5, 64), (2.5, .5, 62), (3, 2.6, 62)]


def pavilion():
    import town_cries as tc
    B = tc.PAVILION_BEAT
    total = 8 + 8 + 4 + 8 + 6
    n = n_of(total * B)
    N, sung, drum = [(b, d, m, .8) for b, d, m in OPEN], np.zeros(n + SR * 3), []
    at = 8
    for i, notes in enumerate(tc.PAVILION.values()):
        y = np.load(HOME / "pavilion" / ("%d.npy" % i))
        a = n_of(at * B)
        sung[a:a + len(y)] += y / np.abs(y).max()
        b = at
        for q in notes:                                                   # 胡琴跟着嗓子走，低声托着
            k = len(q) - 1
            N += [(b + j * q[0] / k, q[0] / k, m, .38) for j, m in enumerate(q[1:])]
            b += q[0]
        drum += [(t * B, "板", .8) for t in range(at, at + 8, 2)]
        at += 8
        rest = REPLY if i == 0 else CLOSE
        N += [(at + b, d, m, .8) for b, d, m in rest]
        at += 4 if i == 0 else 6
    hu = _erhu([(b * B + .01, d * B * 1.0, m, v, -.8 if d >= 1 else -.3) for b, d, m, v in N], n + SR * 3, "pavilion", .05).mean(1)
    e = np.sqrt(np.maximum(0, uniform_filter1d(sung ** 2, n_of(.35))))
    hu = norm(hu) * db(-9 * np.clip(e / (e.max() * .25), 0, 1))
    sing = sung / np.sqrt(np.mean(sung[np.abs(sung) > .02] ** 2))
    hu = hu / np.sqrt(np.mean(hu ** 2))
    d = strike(drum, n + SR * 3, "pavilion")
    y = hu * .085 + sing * .13 + d * .12
    y = verb(np.stack([y, y], 1), .8, .13, 4500).mean(1)
    return wrap(y, n), True


WHAT = {"drill_song": drill, "arcade_room": arcade, "pavilion_song": pavilion}

if __name__ == "__main__":
    import json
    import sys

    from tongsui_audio.dsp import lufs, peak_db, write_ogg
    out = Path(__file__).resolve().parents[3] / "client" / "audio"
    had = {}
    for nm in sys.argv[1:] or WHAT:
        y, loop = WHAT[nm]()
        y = y * db(-19 - loud(np.stack([y, y], 1)))
        y = limit(np.stack([y, y], 1), -4).mean(1)
        rel = "amb/%s.ogg" % nm
        write_ogg(out / rel, y, 2.0)
        had[rel] = dict(seconds=round(len(y) / SR, 3), lufs=round(lufs(y), 1), peak=round(peak_db(y), 1), **({"loop": True} if loop else {}), bytes=(out / rel).stat().st_size)
        print(rel, had[rel])
    man = json.loads((out / "manifest.json").read_text())
    man["files"] = dict(sorted({**man["files"], **had}.items()))
    (out / "manifest.json").write_text(json.dumps(man, ensure_ascii=False, indent=1) + "\n")
