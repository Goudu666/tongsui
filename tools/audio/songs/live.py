"""真录音的乐器：把 SFZ 采样库（一件乐器几层力度、同一个音录好几遍）按谱子弹出来。

库都是 CC0 或 CC BY，不放进仓库，下载地址和许可见 docs/AUDIO_STUDY.md 第 5 节。放在 TONGSUI_SFZ 目录里；弹的程序是 sfizz_render（TONGSUI_SFIZZ）。
同一份谱子两次出来一样：随机数的种子在程序里是定死的。
"""
from __future__ import annotations

import json
import os
import struct
import subprocess
import tempfile
from pathlib import Path

from .engine import *

LIB = Path(os.environ.get("TONGSUI_SFZ", "/home/user/lib"))
BIN = os.environ.get("TONGSUI_SFIZZ", str(LIB / "sfizz-src/build/clients/sfizz_render"))
DIV = 4800                                                     # 一拍 0.5 秒，一格 0.104 毫秒


def _vlq(n):
    b = [n & 127]
    while n > 127:
        n >>= 7
        b.append(n & 127 | 128)
    return bytes(b[::-1])


def sfz(notes, n, path, cc=(), bend=2.0, keys=(), slide_t=.05, vib=None, tail=1.0, poly=128):
    """notes: (秒, 秒, midi, 力度 0~1[, 从差几个半音滑进来[, 一直弯着几个半音]])。cc: [(号, 值)] 开头定好；[(号, 值, 秒)] 弹到那儿再变。
    keys: [(秒, midi)] 换奏法的键。bend 库里弯音轮推到头是几个半音。返回立体声，和整首一样长。"""
    ev = []
    for c in cc:
        ev.append((c[2] if len(c) > 2 else 0.0, 0, bytes([0xB0, c[0], int(np.clip(c[1], 0, 127))])))
    for t, k in keys:
        ev += [(t, 1, bytes([0x90, k, 90])), (t + .02, 1, bytes([0x80, k, 0]))]
    wheel = lambda semis: struct.pack("BBB", 0xE0, *divmod(int(np.clip(8192 + semis / bend * 8191, 0, 16383)), 128)[::-1])
    for x in notes:
        t, d, m, v = max(0.0, x[0]), x[1], int(x[2]), float(x[3])
        ev += [(t, 3, bytes([0x90, m, int(np.clip(v * 127, 1, 127))])), (t + d, 1, bytes([0x80, m, 0]))]
        sl = x[4] if len(x) > 4 else 0.0
        off = x[5] if len(x) > 5 else 0.0
        if off:
            ev.append((t, 2, wheel(off)))
        if sl or vib:
            for k in range(int((d if vib else slide_t * 3) / .006) + 1):
                q = k * .006
                b = off + sl * np.exp(-q / (slide_t * .45))
                if vib and q > vib[2]:
                    b += vib[1] / 100 * min(1, (q - vib[2]) / .3) * np.sin(TAU * vib[0] * (q - vib[2]))
                ev.append((t + q, 2, wheel(b)))
            if t + d + .3 < n / SR and not off:
                ev.append((t + d, 2, wheel(0)))
    ev.sort(key=lambda e: (round(e[0] * 2 * DIV), e[1]))
    trk, at = b"", 0
    for t, _, msg in ev:
        k = round(t * 2 * DIV)
        trk += _vlq(k - at) + msg
        at = k
    trk += _vlq(int(tail * 2 * DIV)) + b"\xff\x2f\x00"
    with tempfile.TemporaryDirectory() as tmp:
        mid, wav = Path(tmp) / "a.mid", Path(tmp) / "a.wav"
        mid.write_bytes(b"MThd" + struct.pack(">IHHH", 6, 0, 1, DIV) + b"MTrk" + struct.pack(">I", len(trk)) + trk)
        subprocess.run([BIN, "--sfz", str(LIB / path), "--midi", str(mid), "--wav", str(wav), "-s", str(SR), "-q", "3", "-p", str(poly), "--float"],
                       check=True, stdout=subprocess.DEVNULL, stderr=subprocess.DEVNULL)
        y = sf.read(wav, always_2d=True)[0]
    out = np.zeros((n, 2))
    k = min(n, len(y))
    out[:k] = y[:k]
    if not np.abs(out).max():
        raise RuntimeError("%s 没出声：%d 个音，头一个 %s" % (path, len(notes), notes[:1]))
    return out


# ------------------------------------------------------------ 音色库的号 → 真录音 ----

V = "VSCO-2-CE/"
K = "karoryfer."
BASS = K + "black-and-blue-basses/Programs/03-babyblue_all.sfz"
MAP = {  # (bank, prog): [(最低, 最高, 文件, 弯音几个半音, cc)]，按音区分给不同的乐器
    (0, 0): [(0, 127, "SplendidGrandPiano/Splendid Grand Piano.sfz", 2, ())],
    (8, 0): [(0, 127, "SplendidGrandPiano/Splendid Grand Piano.sfz", 2, ())],
    (0, 4): [(0, 127, "jlearman.jRhodes3d/jRhodes3d-st.sfz", 2, ())],
    (0, 9): [(67, 94, V + "Glockenspiel.sfz", 2, ())],
    (0, 12): [(41, 93, V + "Marimba.sfz", 2, ())],
    (0, 13): [(55, 94, V + "Xylophone.sfz", 2, ())],
    (0, 24): [(29, 88, "spanish-classical-guitar/SpanishClassicalGuitar-20190618.sfz", 2, ())],
    (0, 26): [(0, 127, K + "shinyguitar/Programs/main.sfz", 2, ((100, 50),))],
    (0, 27): [(0, 127, K + "emilyguitar/emily_clean.sfz", 12, ())],
    (0, 32): [(24, 60, K + "meatbass/Programs/pizz_three.sfz", 2, ())],
    (0, 33): [(28, 67, BASS, 12, ())],
    (0, 36): [(28, 67, BASS, 12, ())],
    (0, 40): [(0, 127, V + "SViolinVib.sfz", 2, ())],
    (0, 44): [(36, 52, V + "CelloEnsTrem.sfz", 2, ()), (53, 61, V + "ViolaEnsTrem.sfz", 2, ()), (62, 85, V + "ViolinEnsTrem.sfz", 2, ())],
    (0, 45): [(0, 47, V + "CelloEnsPizz.sfz", 2, ()), (48, 59, V + "ViolaEnsPizz.sfz", 2, ()), (60, 127, V + "ViolinEnsPizz.sfz", 2, ())],
    (0, 46): [(0, 127, V + "Harp.sfz", 2, ())],
    (0, 48): [(0, 52, V + "CelloEnsSusVib.sfz", 2, ()), (53, 61, V + "ViolaEnsSusVib.sfz", 2, ()), (62, 127, V + "ViolinEnsSusVib.sfz", 2, ())],
    (0, 49): [(0, 52, V + "CelloEnsSusVib.sfz", 2, ()), (53, 61, V + "ViolaEnsSusVib.sfz", 2, ()), (62, 127, V + "ViolinEnsSusVib.sfz", 2, ())],
    (0, 56): [(0, 127, V + "TrumpetSusVib.sfz", 2, ())],
    (0, 57): [(0, 127, V + "TromboneSus.sfz", 2, ())],
    (0, 60): [(0, 127, V + "FHornSus.sfz", 2, ())],
    (0, 61): [(0, 57, V + "TromboneSus.sfz", 2, ()), (58, 127, V + "TrumpetSus.sfz", 2, ())],
    (0, 65): [(49, 81, K + "weresax/Programs/Sax.sfz", 12, ())],
    (0, 68): [(58, 127, V + "OboeSusVib.sfz", 2, ())],
    (0, 71): [(0, 127, V + "ClarinetSus.sfz", 2, ())],
    (0, 73): [(59, 127, V + "FluteSusVib.sfz", 2, ())],
    (0, 75): [(58, 85, "VCSL-pick/recorder.sfz", 2, ())],       # 竹笛、排箫：竖笛
    (0, 22): [(48, 96, "VCSL-pick/harmonica.sfz", 2, ())],       # 口琴：真吹的，轻的平着吹，重的带颤
    (0, 106): [(48, 83, "VCSL-pick/strum.sfz", 12, ())],         # 三味线：三根弦的弹拨
    (0, 107): [(45, 85, "VCSL-pick/tranh.sfz", 12, ())],         # 日本筝：越南弹筝
}
MAP[40, 44] = MAP[0, 44]
MAP[20, 48] = [(36, 52, V + "CelloEnsSpic.sfz", 2, ()), (53, 61, V + "ViolaEnsSpic.sfz", 2, ()), (62, 100, V + "ViolinEnsSpic.sfz", 2, ())]
CAL = Path(__file__).with_name("live_cal.json")                # 每个键实测偏几分音、差几分贝、起音慢多少，见 calibrate()
USED = set()                                                   # 这一首弹到过哪些库


def ready():
    return not os.environ.get("TONGSUI_GM") and Path(BIN).exists()


@lru_cache(maxsize=None)
def _file(path):
    """有的库要自己的播放器先定一个路径，照着另写一份。"""
    p = LIB / path
    if "shinyguitar" not in path:
        return path
    q = p.with_name("tongsui_" + p.name)
    if not q.exists():
        q.write_text("#define $sample_dir ../Samples\n" + p.read_text())
    return str(q.relative_to(LIB))


@lru_cache(maxsize=1)
def _cal():
    return json.loads(CAL.read_text()) if CAL.exists() else {}


def play(notes, n, bank, prog, slide_t=.05, vib=None):
    """font() 的真录音版；没有这件的录音，或者有音在它的音域外头，就返回 None。
    管弦那套库一个键一个毛病（偏音、忽大忽小、起得慢），分成几条互不重叠的声部弹，一个音一个音地补。"""
    rows = MAP.get((bank, prog))
    if not rows or not notes or not ready():
        return None
    if any(not any(a <= x[2] <= z for a, z, *_ in rows) for x in notes):
        return None
    for a, z, path, *_ in rows:                                # 音域里头也有没录的键，量过、响过的才算数
        cal = _cal().get(path)
        if cal and any(a <= x[2] <= z and str(int(x[2])) not in cal for x in notes):
            return None
    out = np.zeros((n, 2))
    for a, z, path, bend, cc in rows:
        part = sorted((*x[:4], x[4] if len(x) > 4 else 0.0) for x in notes if a <= x[2] <= z and x[0] < n / SR)
        if not part:
            continue
        USED.add(path.split("/")[0])
        cal = _cal().get(path)
        if not cal:
            mono = all(p[0] + p[1] <= q[0] + .06 for p, q in zip(part, part[1:]))              # 弯音是整件乐器一起弯，叠着的音就不弯
            out += sfz([(t, d, m, v, sl if mono else 0.0) for t, d, m, v, sl in part], n, _file(path), cc, bend, slide_t=slide_t, vib=vib if mono else None)
            continue
        lanes = []
        for x in part:
            c = next((c for c in lanes if c[-1][0] + c[-1][1] <= x[0] + .02), None)
            if c is None:
                lanes.append([x])
            else:
                c.append(x)
        for c in lanes:
            fix = [cal.get(str(int(x[2])), (0, 0, 0)) for x in c]
            N = [(max(0, t - q[2]), d + q[2] * .5, m, v, sl, -q[0] / 100) for (t, d, m, v, sl), q in zip(c, fix)]
            y = sfz(N, n, _file(path), cc, bend, slide_t=slide_t, vib=vib)
            g = np.interp(np.arange(n) / SR, *zip(*sum(([(x[0] - .004, db(-p[1])), (x[0], db(-q[1]))] for x, p, q in zip(N, [fix[0]] + fix, fix)), [])))
            out += y * g[:, None]
    return out


KIT = "virtuosity_drums/Programs/02-full-kit.sfz"
GMKEY = dict(k=36, s=38, rim=88, h=42, hh=42, o=42, r=51, bell=53, c=49, c2=57, t1=48, t2=43, t3=41, sh=82, tb=54, cb=56)


def kit(s, ev, key="kit", room=.22, tight=.5, human=1.0):
    """整套真鼓，分三条出来：底鼓、军鼓、镲片通鼓和手里拿的小件。每一条都带着头顶、中间、房间几支话筒，合起来才是一间屋。
    左手的小碎音、重音自动换录音；同一件连着打，左右手一轻一重；踩镲半开靠踏板（CC4）。"""
    USED.add("virtuosity_drums")
    g = rng(s.name, key, "live")
    out = []
    mic = [(105, 110), (107, 60), (109, int(np.clip(room * 260, 0, 127))), (111, 30)]
    for names, cc in ((("k",), [(103, 0), (71, int(tight * 127))]), (("s", "rim"), [(101, 0)]), (tuple(x for x in GMKEY if x not in ("k", "s", "rim", "sh", "tb", "cb")), [(101, 0), (103, 40)]), (("sh", "tb", "cb"), [(101, 0), (103, 40)])):
        N, ped = [], []
        for nm in names:
            for i, (bt, v) in enumerate(sorted(ev.get(nm, []))):
                k = GMKEY[nm]
                if nm == "s" and v > .93:
                    k = 40 if i % 2 else 38
                v = float(np.clip(v * (1 + .06 * g.normal()) * (.94 if nm in ("h", "sh", "tb") and i % 2 else 1), .04, 1))
                t = max(0.0, s.t(bt) + g.normal() * s.human * .7 * human)
                if nm in ("o", "hh"):                                         # 开着的踩镲天生比合着的响十分贝，真鼓手也是轻轻带一下
                    v *= .5 if nm == "o" else .7
                N.append((t, .1, k, v))
                if nm in ("h", "hh", "o"):
                    ped.append((4, {"h": 127, "hh": 80, "o": 20}[nm], max(0, t - .01)))
        hats = sorted((bt, nm) for nm in ("h", "hh", "o") if nm in names for bt, _ in ev.get(nm, []))
        N += [(max(0.0, s.t(b[0]) - .012), .05, 44, .16) for a, b in zip(hats, hats[1:]) if a[1] == "o" and b[1] != "o"]     # 下一下之前脚先踩下去，开着的那声就收住
        out.append(sfz(N, s.n, KIT, mic + cc + ped) if N else np.zeros((s.n, 2)))
    return out[0], out[1], out[2] + out[3] * db(-14)                       # 沙锤、铃鼓贴着话筒录的，比踩镲响十几分贝，退到后面去


SWIRL = K + "swirly-drums/Programs/Full_kit.sfz"
BRUSH = dict(k=36, s=38, dig=39, stir=60, stir2=64, h=44, hh=46, r=51, c=49)


def brushes(s, ev, key="br"):
    """鼓刷那一套（Swirly Drums，全程拿刷子录的）：stir 在鼓皮上画圈，s 是刷子拍一下，h 是脚踩镲。返回一条，画圈那声本来就轻，单独提。"""
    USED.add("karoryfer.swirly-drums")
    g = rng(s.name, key, "swirl")
    out = s.buf()
    for names, up in ((("stir", "stir2"), 13), (tuple(x for x in BRUSH if x not in ("stir", "stir2")), 0)):
        N = [(max(0.0, s.t(bt) + g.normal() * s.human * .7), .6 if nm in ("stir", "stir2") else .1, BRUSH[nm], float(np.clip(v * (1 + .08 * g.normal()), .04, 1)))
             for nm in names for bt, v in ev.get(nm, [])]
        if N:
            out += sfz(N, s.n, SWIRL) * db(up)
    return out


HAND = dict(dum=36, thud=38, tom=40, tap=42, doum=48, tek=52, ka=53, slap=55)


def hands(s, ev, key="hd"):
    """手鼓：dum、thud 大鼓面敞着打、闷着打，tom、tap 小鼓面；doum、tek、ka、slap 是杯子鼓的低音、边音、拍击。"""
    USED.add("VCSL-pick")
    N = [(max(0.0, x[0]), .3, HAND[nm], float(np.clip(x[3], .05, 1))) for nm in ev for x in s.notes([(b, .3, 60, v) for b, v in ev[nm]], (key, nm))]
    return sfz(N, s.n, "VCSL-pick/hands.sfz")


def calibrate():
    """给管弦库的每个键量一遍：偏几分音、比这件乐器的中位数响几分贝、几秒才响起来。结果写进 live_cal.json。"""
    res = {}
    for path, bend, cc in sorted({r[2:] for rows in MAP.values() for r in rows if r[2].startswith(V)}):
        got = {}
        for m in range(28, 97):
            try:
                y = sfz([(.05, 1.6, m, .7)], int(SR * 1.9), path, cc, bend).mean(1)
            except RuntimeError:
                continue
            y = y[int(.05 * SR):]
            e = np.sqrt(np.maximum(0, uniform_filter1d(y ** 2, 1200)))
            s = y[int(.25 * SR):int(1.45 * SR)]
            mag = np.abs(np.fft.rfft(s * np.hanning(len(s)), 1 << 19))
            cs = np.arange(-45, 46)
            tot = lambda o: sum(mag[np.round(hz(m + o + cs / 100) * k * (1 << 19) / SR).astype(int)] / k ** .3 for k in range(1, 6) if hz(m + o) * k < 9000)
            c = int(cs[np.argmax(tot(0))])
            lv = 20 * np.log10(np.percentile(e[:int(1.4 * SR)], 80) + 1e-9)
            at = np.argmax(e > db(lv - 5)) / SR
            got[m] = [c if abs(c) < 42 else 0, lv, round(float(np.clip(at - .02, 0, .14)), 3)]
        if got:
            mid = np.median([v[1] for v in got.values()])
            res[path] = {str(m): [v[0], round(float(np.clip(v[1] - mid, -9, 9)), 1), v[2]] for m, v in got.items() if v[1] > mid - 25}
            print(path, len(res[path]), "偏音最多", max(abs(v[0]) for v in res[path].values()), "分；起音最慢", max(v[2] for v in res[path].values()))
    CAL.write_text(json.dumps(res, separators=(",", ":")))


if __name__ == "__main__":
    calibrate()
