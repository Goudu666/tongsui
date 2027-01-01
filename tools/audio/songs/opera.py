"""早市戏台上的那出戏，和拉洋片的锣鼓。

    KOKORO=模型文件夹 python town_cries.py opera     # 先把四句唱词念好（见 town_cries.py）
    python3 -m songs.opera                         # 在 tools/audio 里跑，出 client/audio/amb/opera_*.ogg、peep_gongs.ogg、drum_toy.ogg，记进 manifest.json

opera_song    一段唱：冲头开场，胡琴过门，四句，句和句之间胡琴接话，末了锣鼓收住。四十八秒，首尾相接
opera_gongs_* 光有锣鼓：冲头（大锣和镲一替一下）、四击头（亮相用的四下）、小锣打上（人慢慢走上来）
peep_gongs    拉洋片：一根绳子牵着鼓、锣、镲，一扯全响，越扯越快，末一下收住
大锣敲下去调门往下掉，小锣往上翘；镲一夹就停。都拿真锣真镲的录音改（VSCO 2 CE、Swirly Drums，CC0）。
"""
import os
from functools import lru_cache
from pathlib import Path

import soundfile as sf
from scipy.signal import resample_poly

from .engine import *
from .palette import norm
from .practice import _erhu

LIB = Path(os.environ.get("TONGSUI_SFZ", "/home/user/lib"))
GONG = LIB / "VSCO-2-CE/VSCO 1 Percussion/varMetal"
SWIRL = LIB / "karoryfer.swirly-drums/Samples"
LINES = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "tongsui" / "opera"
BEAT = .75


@lru_cache(maxsize=None)
def _wav(p):
    y, sr = sf.read(p, always_2d=True)
    y = y.mean(1)
    y = resample_poly(y, SR, sr) if sr != SR else y
    a = np.flatnonzero(np.abs(y) > np.abs(y).max() * .03)[0]
    return y[max(0, a - 40):]


def _bend(y, rate, semis, tau, sec):
    """放快 rate 倍，敲下去以后调门在 tau 秒里挪 semis 个半音。"""
    t = np.arange(n_of(sec)) / SR
    r = rate * 2 ** (semis / 12 * (1 - np.exp(-t / tau)))
    return np.interp(np.cumsum(r), np.arange(len(y)), y, right=0)


@lru_cache(maxsize=None)
def hit(k, hard=2):
    """仓 大锣带镲、才 镲、台 小锣、大 板鼓、板 檀板、鼓 拉洋片那面小堂鼓"""
    t = lambda y: np.arange(len(y)) / SR
    if k == "仓":
        y = _bend(_wav(GONG / "Gong/gong_smack_low_1.wav"), 1.0, -2.6, .16, 2.2)
        y = norm(hp(y, 260) * np.exp(-t(y) / .9)) + .5 * norm(_bend(_wav(GONG / "Gong/gong_smack_1.wav"), 1.25, -2.0, .16, 2.2) * np.exp(-t(y) / .4))
        c = hit("才")
        y[:len(c)] += .3 * norm(c)
        y = lp(y, 6000)
        y = norm(peak(peak(lp(y, 2600), 520, .7, 2.5), 1100, 1.0, 2)) + .6 * norm(hp(y, 2600))
    elif k == "台":
        y = _bend(_wav(GONG / "Gong/gong_smack_low_1.wav"), 1.75, 2.2, .09, .9)
        y = hp(y, 560) * np.exp(-t(y) / .24)
        y = norm(peak(lp(y, 2400), 1050, .9, 3)) + .5 * norm(lp(hp(y, 2400), 6000))
    elif k == "才":
        y = _wav(GONG / "Cymbals/clash/crash_hit_ff_tight.wav")[:n_of(.5)]
        y = hp(y * np.exp(-np.maximum(0, t(y) - .05) / .07), 380)
        y = lp(peak(y, 900, .8, 5), 7500)
    elif k == "大":
        y = _bend(_wav(SWIRL / ("hbongo/hbongo_vl%d_rr%d.wav" % (6 + 2 * (hard > 1), 1 + hard % 4))), 1.9, 0, 1, .16)
        y = hp(y, 420) * np.exp(-t(y) / .035)
    elif k == "鼓":
        y = _bend(_wav(SWIRL / ("hbongo/hbongo_vl9_rr%d.wav" % (1 + hard % 4))), .8, -.8, .05, .5)
        y = y * np.exp(-t(y) / .12)
    else:
        y = _bend(_wav(LIB / "VSCO-2-CE/Percussion/Claves1_Hit_v2_rr1_Sum.wav"), .55, 0, 1, .25)
        y = y * np.exp(-t(y) / .05)
    y = y / np.abs(y).max()
    y[-400:] *= np.linspace(1, 0, 400)
    return y


LOUD = {"仓": 0, "才": -6, "台": -6, "大": -9, "板": -13, "鼓": -5}


def strike(seq, n, key):
    """seq: (第几秒, 什么, 力度)"""
    g, out = rng("opera", key), np.zeros(n)
    for i, (at, k, v) in enumerate(seq):
        y = hit(k, i % 4) * db(LOUD[k]) * v * (1 + .12 * g.normal())
        a = max(0, int((at + g.normal() * .006) * SR))
        y = y[:max(0, n - a)]
        out[a:a + len(y)] += y
    return out


CHONG = [(0, "大", .7), (.5, "大", .9), *[(1 + i * .5, "仓" if i % 2 == 0 else "才", 1) for i in range(6)]]
SIJI = [(0, "大", .8), (.25, "大", .6), (.5, "台", 1), (1, "仓", 1), (2, "才", .9), (2.5, "台", .9), (3, "仓", 1), (4, "才", .9), (4.5, "台", .9), (5, "仓", 1.15)]
XIAO = [(0, "大", .8), (.5, "大", .6), *[q for b in range(0, 12, 2) for q in [(1 + b, "台", 1), (1.75 + b, "大", .5), (2 + b, "台", .8), (2.5 + b, "大", .5)]], (13, "台", 1.1)]


def beats(seq, spb, at=0.0):
    return [(at + b * spb, k, v) for b, k, v in seq]


UP = 5                                                                  # 过门写在 A 上，唱的是 D
# 胡琴的过门：(拍, 拍数, midi)，开头八拍，句间四拍三样
INTRO = [(0, .5, 76), (.5, .5, 73), (1, .5, 71), (1.5, .5, 73), (2, .5, 76), (2.5, .5, 78), (3, .5, 76), (3.5, .5, 73), (4, .25, 71), (4.25, .25, 73), (4.5, .25, 76), (4.75, .25, 73), (5, .5, 71), (5.5, .5, 69),
         (6, .5, 66), (6.5, .5, 69), (7, .9, 69)]
GAPS = [[(0, .25, 71), (.25, .25, 73), (.5, .25, 76), (.75, .25, 78), (1, .5, 76), (1.5, .5, 73), (2, .25, 71), (2.25, .25, 73), (2.5, .5, 69), (3, .9, 71)],
        [(0, .5, 69), (.5, .25, 66), (.75, .25, 69), (1, .5, 71), (1.5, .5, 73), (2, .25, 76), (2.25, .25, 73), (2.5, .5, 71), (3, .9, 69)],
        [(0, .5, 76), (.5, .25, 78), (.75, .25, 81), (1, .5, 78), (1.5, .5, 76), (2, .25, 73), (2.25, .25, 76), (2.5, .5, 73), (3, .9, 71)]]


def song():
    import town_cries
    total = 64
    n = n_of(total * BEAT)
    N, drum, sung = [], beats(CHONG, BEAT), np.zeros(n + SR * 3)
    N += [(4 + b, d, m + UP, .8) for b, d, m in INTRO]
    at = 12
    for i, notes in enumerate(town_cries.SUNG.values()):
        y = np.load(LINES / ("%d.npy" % i))
        a = n_of(at * BEAT)
        sung[a:a + len(y)] += y / np.abs(y).max()
        b = at
        for q in notes:                                                  # 胡琴托着唱腔走，字里的每个音都跟上
            k = len(q) - 1
            for j, m in enumerate(q[1:]):
                N.append((b + j * q[0] / k, q[0] / k, m, .34))
            b += q[0]
        drum += [(t * BEAT, "板" if t % 2 == 0 else "大", .9 if t % 2 == 0 else .45) for t in range(at, at + 8)]
        at += 8
        if i < 3:
            N += [(at + b, d, m + UP, .85) for b, d, m in GAPS[i]]
            drum += [(t * BEAT, "板" if t % 2 == 0 else "大", .9 if t % 2 == 0 else .5) for t in range(at, at + 4)]
            if i == 1:
                drum += beats([(3, "台", .7), (3.5, "台", .8)], BEAT, at * BEAT)
            at += 4
    drum += beats(SIJI, BEAT, at * BEAT)
    hu = _erhu([(b * BEAT + .01, d * BEAT * .97, m, v, -.5 if d >= .5 else 0) for b, d, m, v in N], n + SR * 3, "opera", .1).mean(1)
    hu = peak(hp(hu, 400), 2600, 1.0, 4)                                 # 京胡比二胡亮、窄
    pluck = font([(b * BEAT, .18, m, v * .8) for b, d, m, v in N if d >= .25], n + SR * 3, 0, 105).mean(1)      # 月琴一路点着
    e = np.sqrt(np.maximum(0, uniform_filter1d(sung ** 2, n_of(.35))))
    under = db(-12 * np.clip(e / (e.max() * .25), 0, 1))                   # 人一开口，胡琴月琴就让到底下
    y = (norm(hu) * db(0) + norm(hp(pluck, 300)) * db(-6)) * under + .9 * sung / (np.sqrt(np.mean(sung[sung != 0] ** 2)) * 9) * db(8)
    d = strike(drum, n + SR * 3, "song")
    return y, d, n


def level(x):
    return x / (np.sqrt(np.mean(x[np.abs(x) > np.abs(x).max() * .02] ** 2)) + 1e-9)


def out_door(y, wet=.2, rt=1.1):
    return verb(np.stack([y, y], 1), rt, wet, 4500).mean(1)


def render(name):
    """返回 (单声道, 循不循环)"""
    if name == "opera_song":
        y, d, n = song()
        x = out_door(level(y) * .1 + d / np.abs(d).max() * 1.1)
        x[:len(x) - n] += x[n:]                                          # 尾巴叠回开头，接得上
        return x[:n], True
    if name == "peep_gongs":
        seq, t = [], 0.0
        for i, gap in enumerate([.62, .6, .56, .5, .44, .38, .32, .27, .24, .22, .21, .2, .2, .5]):
            seq += [(t, "鼓", 1), (t + gap * .5, "鼓", .6), (t, "仓" if i % 2 == 0 else "台", .8), (t + gap * .5, "才", .9)]
            t += gap
        seq += [(t, "鼓", 1), (t, "仓", 1), (t, "才", 1)]
        x = strike(seq, n_of(t + 2.4), name)
    elif name == "drum_toy":                                             # 拨浪鼓：两个小锤，一甩一对，末了搓一串
        seq = [(t + d, "鼓", v) for t in (0, .42, .84) for d, v in ((0, 1), (.13, .8))] + [(1.3 + i * .105, "鼓", 1 - .05 * i) for i in range(9)]
        x = resample_poly(strike(seq, n_of(3.6), name), 5, 8)
    else:
        k, spb = {"opera_gongs_a": (CHONG + [(b + 4, x, v) for b, x, v in SIJI], .5), "opera_gongs_b": (XIAO, .42)}[name]
        x = strike(beats(k, spb), n_of(max(b for b, _, _ in k) * spb + 2.4), name)
    x = out_door(x, .16)
    x[-n_of(.5):] *= np.linspace(1, 0, n_of(.5))
    return x, False


if __name__ == "__main__":
    import json
    import sys

    from tongsui_audio.dsp import lufs, peak_db, write_ogg
    out = Path(__file__).resolve().parents[3] / "client" / "audio"
    had = {}
    for nm in sys.argv[1:] or ("opera_song", "opera_gongs_a", "opera_gongs_b", "peep_gongs", "drum_toy"):
        y, loop = render(nm)
        y = limit(np.stack([y, y], 1) / np.abs(y).max() * db(2 if loop else 0), -4).mean(1)
        rel = "amb/%s.ogg" % nm
        write_ogg(out / rel, y, 2.0)
        had[rel] = dict(seconds=round(len(y) / SR, 3), lufs=round(lufs(y), 1), peak=round(peak_db(y), 1), **({"loop": True} if loop else {}), bytes=(out / rel).stat().st_size)
        print(rel, had[rel])
    man = json.loads((out / "manifest.json").read_text())
    man["files"] = dict(sorted({**man["files"], **had}.items()))
    (out / "manifest.json").write_text(json.dumps(man, ensure_ascii=False, indent=1) + "\n")
