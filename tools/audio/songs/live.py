"""真录音的乐器：把 SFZ 采样库（一件乐器几层力度、同一个音录好几遍）按谱子弹出来。

库都是 CC0 或 CC BY，不放进仓库，下载地址和许可见 docs/AUDIO_STUDY.md 第 5 节。放在 TONGSUI_SFZ 目录里；弹的程序是 sfizz_render（TONGSUI_SFIZZ）。
同一份谱子两次出来一样：随机数的种子在程序里是定死的。
"""
from __future__ import annotations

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
    """notes: (秒, 秒, midi, 力度 0~1[, 从差几个半音滑进来])。cc: [(号, 值)] 开头定好；[(号, 值, 秒)] 弹到那儿再变。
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
        if sl or vib:
            for k in range(int((d if vib else slide_t * 3) / .006) + 1):
                q = k * .006
                b = sl * np.exp(-q / (slide_t * .45))
                if vib and q > vib[2]:
                    b += vib[1] / 100 * min(1, (q - vib[2]) / .3) * np.sin(TAU * vib[0] * (q - vib[2]))
                ev.append((t + q, 2, wheel(b)))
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
