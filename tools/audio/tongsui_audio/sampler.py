"""真乐器：用 MuseScore_General 音色库（MIT 许可）把 inst.py 里的乐器一件件换成录下来的。

谱子、混音、混响全不动：这里的函数和 inst.py 里同名的那件参数一样，返回值也一样（单声道 numpy），
只是声音从音色库里来。音量在参考音上和原来合成的那件对齐，所以 music.py 里各处的倍数不用重调。

音色库不进仓库（80 MB），第一次用时从 Ubuntu 的软件源下载，校验 sha256，放在 ~/.cache/tongsui/。
也可以自己指：TONGSUI_SF=/路径/MuseScore_General_Full.sf3。许可全文和来源见 docs/AUDIO.md §8。
"""
from __future__ import annotations

import ctypes
import hashlib
import io
import os
import subprocess
import tarfile
import urllib.request
from functools import lru_cache
from pathlib import Path

import numpy as np

from .dsp import SR, TAU, _k_weight, db, fade, lp, midi, peak, sec, shelf

DEB = "http://archive.ubuntu.com/ubuntu/pool/universe/m/musescore-general-soundfont/musescore-general-soundfont_0.2.1-1_all.deb"
DEB_SHA = "e6af0c766f01aef2602ecf785633d152be6a262907426ad2bdc1e873516ae183"
SF3 = "MuseScore_General_Full.sf3"
CACHE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "tongsui"


# ------------------------------------------------------------ 音色库 ----

def soundfont() -> Path:
    if os.environ.get("TONGSUI_SF"):
        return Path(os.environ["TONGSUI_SF"])
    out = CACHE / SF3
    if out.exists():
        return out
    CACHE.mkdir(parents=True, exist_ok=True)
    print("下载音色库（75 MB，只这一次）→ %s" % out, flush=True)
    raw = urllib.request.urlopen(DEB, timeout=120).read()
    if hashlib.sha256(raw).hexdigest() != DEB_SHA:
        raise RuntimeError("音色库的校验和对不上，没有用它：" + DEB)
    at = 8  # deb 是个 ar 包：60 字节的头，后面跟内容，按偶数对齐
    while at < len(raw):
        name, size = raw[at:at + 16].decode().strip(), int(raw[at + 48:at + 58])
        body = raw[at + 60:at + 60 + size]
        at += 60 + size + size % 2
        if name.startswith("data.tar"):
            if ".zst" in name:
                body = subprocess.run(["zstd", "-dc"], input=body, capture_output=True, check=True).stdout
            with tarfile.open(fileobj=io.BytesIO(body)) as tar:
                m = next(m for m in tar.getmembers() if m.name.endswith(SF3))
                tmp = out.with_suffix(".%d" % os.getpid())
                tmp.write_bytes(tar.extractfile(m).read())
                tmp.replace(out)
    return out


class _Synth:
    """一个进程一个 FluidSynth，混响、合唱都关掉（空间感由 dsp.py 的厅堂给）。"""

    def __init__(self):
        import fluidsynth as fsmod
        self.fs = fsmod.Synth(gain=0.6, samplerate=float(SR), **{
            "synth.reverb.active": 0, "synth.chorus.active": 0, "synth.dynamic-sample-loading": 1, "synth.polyphony": 128})
        self.sf = self.fs.sfload(str(soundfont()))
        if self.sf < 0:
            raise RuntimeError("音色库读不进来：%s" % soundfont())
        self.write = fsmod.cfunc("fluid_synth_write_float", ctypes.c_int, ("synth", ctypes.c_void_p, 1),
                                 ("len", ctypes.c_int, 1), ("lbuf", ctypes.c_void_p, 1), ("loff", ctypes.c_int, 1),
                                 ("lincr", ctypes.c_int, 1), ("rbuf", ctypes.c_void_p, 1), ("roff", ctypes.c_int, 1),
                                 ("rincr", ctypes.c_int, 1))

        self.gen = fsmod.cfunc("fluid_synth_set_gen", ctypes.c_int, ("synth", ctypes.c_void_p, 1), ("ch", ctypes.c_int, 1),
                               ("param", ctypes.c_int, 1), ("value", ctypes.c_float, 1))

    def frames(self, n: int) -> np.ndarray:
        """往后渲染 n 个采样。FluidSynth 里头 64 个一块，所以 n 一律凑成 64 的倍数：
        起音才总落在块头上，同一个音两次渲染逐字节相同。"""
        n = -(-n // 64) * 64
        l, r = np.zeros(n, "<f4"), np.zeros(n, "<f4")
        if n:
            self.write(self.fs.synth, n, l.ctypes.data, 0, 1, r.ctypes.data, 0, 1)
        return (l.astype(np.float64) + r) * 0.5

    def program(self, ch: int, bank: int, prog: int):
        """换乐器，顺便把上一件留下的一切清干净：同一个音不管前面渲染过什么，出来都一样。"""
        self.fs.system_reset()
        self.frames(4096)  # 上一个音让系统复位掐掉时还有一小截在缓冲里，先放干净
        self.fs.program_select(ch, self.sf, bank, prog)
        self.fs.cc(ch, 11, 127)
        self.fs.cc(ch, 7, 110)
        self.fs.cc(ch, 101, 0), self.fs.cc(ch, 100, 0), self.fs.cc(ch, 6, BEND), self.fs.cc(ch, 38, 0)
        self.fs.pitch_bend(ch, 0)


BEND = 12  # 弯音范围（半音）
_one: _Synth | None = None


def synth() -> _Synth:
    global _one
    if _one is None:
        _one = _Synth()
    return _one


def _vel(v: float, lo: int = 34, hi: int = 112) -> int:
    return int(np.clip(round(lo + (hi - lo) * v), 1, 127))


@lru_cache(maxsize=4096)
def _note(bank: int, prog: int, key: int, vel: int, dur: float, tail: float, bend: float = 0.0, slide: float = 0.0) -> np.ndarray:
    """一个音：按下 dur 秒，松手再等 tail 秒。slide：从差这么多半音的地方滑进来。"""
    s = synth()
    s.program(0, bank, prog)
    s.frames(64)
    s.fs.pitch_bend(0, int((bend + slide) / BEND * 8191))
    s.fs.noteon(0, key, vel)
    out = []
    if slide:
        for i in range(48):
            out.append(s.frames(128))
            s.fs.pitch_bend(0, int((bend + slide * np.exp(-(i + 1) * 128 / SR / 0.035)) / BEND * 8191))
    left = max(0, sec(dur) - sum(map(len, out)))
    out.append(s.frames(left))
    s.fs.noteoff(0, key)
    out.append(s.frames(sec(tail)))
    y = np.concatenate(out)
    return fade(y, 0.0004, min(0.08, tail * 0.5))


def _loud(y: np.ndarray) -> float:
    """最响的 0.3 秒有多响（K 加权）。长短不一样的音也比得了。"""
    k = _k_weight(np.pad(np.asarray(y, dtype=np.float64), (0, sec(0.3))))
    c = np.cumsum(np.concatenate([[0.0], k ** 2]))
    w = sec(0.3)
    return 10 * np.log10(np.max(c[w:] - c[:-w]) / w + 1e-14)


_gain: dict = {}


def _match(name: str, make, ref) -> float:
    """这件乐器整体乘多少：参考音上和合成的那件一样响。"""
    if name not in _gain:
        _gain[name] = db(_loud(ref()) - _loud(make()))
    return _gain[name]


# ------------------------------------------------------------ 拨、敲 ----
# 名字: (bank, program, 移调, 尾巴秒, 参考音, 高切, 力度下限, 力度上限)
PLUCK = {
    "music_box": (0, 10, 0, 1.8, 74, 9000, 40, 110),
    "kalimba": (0, 108, 0, 0.9, 66, 7000, 40, 105),
    "guitar": (0, 25, 0, 0.5, 66, 7500, 30, 100),      # 钢弦，青的旋律
    "nylon": (0, 24, 0, 0.5, 62, 6000, 30, 95),        # 尼龙，伴奏
    "egtr": (0, 26, 0, 0.5, 66, 6000, 40, 105),        # 爵士吉他，颈拾音器
    "piano": (8, 0, 0, 0.6, 66, 9000, 26, 92),         # Mellow Grand：斯坦威收了一点亮
    "epiano": (0, 4, 0, 0.5, 62, 5500, 36, 100),       # 音叉式电钢
    "vibes": (0, 11, 0, 1.2, 66, 7000, 36, 100),
    "bass": (0, 32, 0, 0.2, 43, 1800, 50, 105),        # 低音提琴拨奏
    "rbass": (0, 33, 0, 0.12, 43, 1700, 50, 105),      # 指弹电贝斯
    "glock": (0, 9, 0, 2.0, 86, 8000, 30, 90),
    "harmonic": (0, 31, 0, 2.4, 78, 6000, 34, 95),     # 吉他泛音
    "celesta": (0, 8, 0, 1.6, 80, 7000, 34, 95),
}


def _pluck(name: str, m: float, dur: float, vel: float, ref, slide: float = 0.0, tail: float | None = None) -> np.ndarray:
    bank, prog, tr, tl, rk, cut, lo, hi = PLUCK[name]
    if tail is not None:
        tl = tail
    key = int(round(m))

    def make(k, d, v, s=0.0):
        return lp(_note(bank, prog, k + tr, _vel(v, lo, hi), round(d, 4), tl, m - key if k == key else 0.0, s), cut)

    g = _match(name, lambda: make(rk, 1.0, 0.7), ref)
    return make(key, dur, vel, slide) * g


# ------------------------------------------------------------ 吟 ----
# 名字: (bank, program, 八度, 高切, 力度, 起音秒, 滑音秒, 揉弦(Hz, 音分, 延迟), 收音秒)
LINE = {
    "recorder": (0, 74, 0, 6500, (50, 95), 0.02, 0.0, (4.7, 5.0, 0.35), 0.10),
    "harmonica": (0, 22, 0, 6000, (45, 95), 0.03, 0.02, (0, 0, 0), 0.12),
    "lead": (0, 64, 0, 5200, (45, 92), 0.03, 0.045, (5.1, 8.0, 0.32), 0.16),    # 高音萨克斯：商场一关门就放《回家》的那些年
    "cello": (0, 42, 0, 6000, (48, 100), 0.05, 0.06, (5.2, 7.0, 0.30), 0.25),
    "clarinet": (0, 71, 0, 5500, (45, 95), 0.03, 0.02, (4.6, 3.0, 0.45), 0.14),
    "ocarina": (0, 79, 0, 5000, (45, 90), 0.03, 0.02, (4.8, 6.0, 0.40), 0.18),
    "melodica": (0, 21, 0, 4500, (45, 85), 0.03, 0.0, (0, 0, 0), 0.10),
    "viola": (0, 41, 0, 5000, (45, 90), 0.08, 0.06, (5.0, 6.0, 0.35), 0.35),
    "flugel": (0, 60, 0, 4000, (40, 80), 0.04, 0.03, (4.8, 4.0, 0.45), 0.25),   # 圆号
    "erhu": (0, 110, 0, 5200, (55, 105), 0.04, 0.09, (5.9, 24.0, 0.20), 0.12),  # 民间提琴加上二胡的滑和揉
    "strings": (0, 49, 0, 5000, (40, 85), 0.25, 0.0, (0, 0, 0), 1.2),
    "warm": (0, 49, 0, 2400, (36, 78), 0.40, 0.0, (0, 0, 0), 1.4),
    "pad": (0, 49, 0, 4200, (40, 85), 0.25, 0.0, (0, 0, 0), 1.0),
    "vox": (0, 53, 0, 5000, (45, 90), 0.12, 0.03, (0, 0, 0), 0.45),
}
# 起音改快多少（音量包络的 attack，时间音分，-1200 是快一倍）。弓弦的录音起得慢，唱旋律会拖在拍子后头
ATTACK = {"cello": -3600, "viola": -3000, "strings": -900, "pad": -900, "flugel": -1200, "erhu": -1200}
GEN_ATTACK = 34


@lru_cache(maxsize=512)
def _off(model: str, key: int) -> float:
    """这个键录得偏了多少（半音）。先放一个平的长音量一下，正式渲染时补回来；偏得离谱的多半是量错了，不补。"""
    bank, prog = LINE[model][:2]
    if model in ("strings", "warm", "pad", "erhu"):  # 一组人拉的、本来就大幅揉弦的：量不准，录音自己是准的
        return 0.0
    y = _note(bank, prog, key, 80, 1.1, 0.1)[sec(0.3):][:32768]
    n = 1 << 19
    mag = np.abs(np.fft.rfft(y * np.hanning(len(y)), n))
    cs = np.arange(-40, 41, 1.0)
    f = midi(key + cs / 100.0)
    s = sum(mag[np.round(f * k * n / SR).astype(int)] / k ** 0.3 for k in range(1, 5) if midi(key) * k < 9000)
    c = float(cs[int(np.argmax(s))])
    return c / 100.0 if abs(c) < 35 else 0.0


CTL = 128  # 每隔多少个采样推一次弯音和表情


def line(notes, total: float, model: str, level: float = 0.5) -> np.ndarray:
    """一串音 (秒, 时值, 音高, 力度) 连成一条旋律。每个音先按录音的偏差校准。相邻的音挨着就滑过去，长音晚一点才开始揉。
    两个声道轮着用：上一个音的余音不会被下一个音的弯音拽走。"""
    bank, prog, octv, cut, (vlo, vhi), att, glide, (vr, vd, vdelay), rel = LINE[model]
    notes = sorted(notes)
    off = {int(round(x[2])) + 12 * octv: 0.0 for x in notes}
    off = {k: _off(model, k) for k in off}
    s = synth()
    s.program(0, bank, prog)
    for ch in (1, 2):
        s.fs.program_select(ch, s.sf, bank, prog)
        s.fs.cc(ch, 7, 110)
        s.fs.cc(ch, 101, 0), s.fs.cc(ch, 100, 0), s.fs.cc(ch, 6, BEND), s.fs.cc(ch, 38, 0)
    for ch in range(3):
        s.gen(s.fs.synth, ch, GEN_ATTACK, float(ATTACK.get(model, 0)))
    n = sec(total)
    ev = []
    for i, (st, du, m, vel) in enumerate(notes):
        prev = notes[i - 1] if i else None
        tied = prev is not None and st - (prev[0] + prev[1]) < 0.03
        ev.append(dict(on=sec(max(0.0, st)), off=sec(st + du + (0.03 if tied or i + 1 < len(notes) and notes[i + 1][0] - st - du < 0.03 else 0.0)),
                       m=m, vel=vel, ch=i % 3, frm=np.clip(prev[2] - m, -2.5, 2.5) if tied and glide else 0.0, du=du, done=False, on_=False))
    out, at = [], 0
    while at < n:
        t = at
        for e in ev:
            if not e["on_"] and e["on"] <= t:
                e["on_"] = True
                e["t0"] = t
                e["key"] = int(round(e["m"])) + 12 * octv
                s.fs.cc(e["ch"], 11, 40)
                s.fs.pitch_bend(e["ch"], int((e["m"] - round(e["m"]) - off[e["key"]] + e["frm"]) / BEND * 8191))
                s.fs.noteon(e["ch"], e["key"], _vel(e["vel"], vlo, vhi))
            if e["on_"] and not e["done"]:
                x = (t - e["t0"]) / SR
                b = e["m"] - round(e["m"]) - off[e["key"]]
                if e["frm"]:
                    b += e["frm"] * np.exp(-x / (glide * 0.45))
                if vd and x > vdelay:
                    b += vd / 100.0 * min(1.0, (x - vdelay) / 0.35) * np.sin(TAU * vr * (x - vdelay))
                s.fs.pitch_bend(e["ch"], int(b / BEND * 8191))
                # 一个音里的呼吸：起来、撑住、长音往后收一点
                u = min(1.0, x / max(att, 0.001))
                arch = 0.86 + 0.14 * np.sin(np.pi * min(1.0, x / max(0.4, e["du"])))
                s.fs.cc(e["ch"], 11, int(np.clip(127 * (0.35 + 0.65 * u) * arch, 1, 127)))
                if t >= e["off"]:
                    s.fs.noteoff(e["ch"], e["key"])
                    e["done"] = True
        out.append(s.frames(CTL))
        at += CTL
    y = fade(np.concatenate(out)[:n], 0.0, 0.05)
    y = lp(y, cut)
    return y * level


def ref_line(model: str):
    m = {"cello": 57, "warm": 57, "strings": 57, "pad": 62, "viola": 62}.get(model, 69)
    return [(0.0, 1.5, m, 0.72)]


# ------------------------------------------------------------ 鼓 ----
# 名字: (鼓组, 键, 参考力度下限, 上限, 尾巴秒, 高切)
KIT = {
    "kick": (40, 36, 40, 105, 0.5, 2600), "kick808": (25, 36, 45, 105, 0.9, 1800), "snare": (40, 38, 30, 95, 0.45, 7000),
    "clap": (8, 39, 35, 90, 0.35, 6000), "hat": (32, 42, 20, 85, 0.12, 11000), "rim": (8, 37, 40, 95, 0.2, 7000),
    "shaker": (8, 82, 40, 95, 0.2, 10000), "triangle": (8, 81, 30, 80, 2.0, 11000), "ride": (40, 51, 25, 80, 1.8, 9000),
    "tamb": (8, 54, 30, 85, 0.4, 10000),
}


def hit(name: str, vel: float, ref, seed: int = 0) -> np.ndarray:
    kit, key, lo, hi, tail, cut = KIT[name]
    y = lp(_note(128, kit, key, _vel(vel, lo, hi), 0.05, tail), cut)
    g = _match("kit_" + name, lambda: lp(_note(128, kit, key, _vel(0.7, lo, hi), 0.05, tail), cut), ref)
    return y * g
