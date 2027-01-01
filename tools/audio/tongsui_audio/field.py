"""真的录下来的声音：公鸡、猫狗、海浪、雨、脚步……取自 FSD50K（freesound）里标 CC0 的录音。

哪个素材用哪条录音、从第几秒剪到第几秒，都在 field.json：
  id / set   freesound 的编号，在 FSD50K 的 dev 还是 eval 里      by / title   谁录的，叫什么
             set 是 wood 的：id 是 VSCO 2 CE（CC0）里木头家什那一夹的文件名，乒乓球、羽毛球用它
  sha        原始文件的校验和                                     cut          [从第几秒, 几秒]
  lufs       单发放到多响（换录音之前那一版的响度，混音表就不用重调）
  clean      底噪压下去多少分贝：每个频率上最安静的那一成当底噪（房间的嗡嗡、街上的车）
  mix        一件事不止一声的（切两刀、下锅、翻两铲），一段一段拼：每段自己有上面那几栏，另加
             at 第几秒进来   db 比最响的那段轻多少   rate 放快几倍（调门跟着高）   in 慢慢起（秒）
  join       有这一栏的是循环：尾巴这么多秒交叉叠回开头（mix 也能用：几段人声错开叠，就听不出在说什么）            hp / lp      切掉多少赫兹以下 / 以上
原始录音不进仓库，头一回用的时候下载到 ~/.cache/tongsui/field/。响度、修尾、进哪条轨照旧归 amb.py 和 sfx.py 管。
TONGSUI_FIELD=0 退回程序合成的那一版。
"""
from __future__ import annotations

import hashlib
import json
import os
import urllib.request
from functools import lru_cache
from pathlib import Path

import numpy as np

from .dsp import SR, db, fade, hp, loop_xfade, lp, lufs, peak_db, read_audio, sec

URL = "https://huggingface.co/datasets/Fhrozen/FSD50k/resolve/main/clips/%s/%s.wav"
WOOD = "https://raw.githubusercontent.com/sgossner/VSCO-2-CE/master/VSCO%%201%%20Percussion/varWood/%s.wav"
CACHE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "tongsui" / "field"
CLIPS = json.loads(Path(__file__).with_name("field.json").read_text())


@lru_cache(maxsize=8)
def _raw(kind: str, no: str, sha: str) -> np.ndarray:
    p = CACHE / (no + ".wav")
    if not p.exists():
        CACHE.mkdir(parents=True, exist_ok=True)
        p.write_bytes(urllib.request.urlopen(WOOD % no if kind == "wood" else URL % (kind, no), timeout=120).read())
    if hashlib.sha256(p.read_bytes()).hexdigest() != sha:
        raise RuntimeError("录音的校验和对不上：%s" % p)
    y = read_audio(p)
    return y.mean(axis=1) if y.ndim == 2 else y


def clip(name: str) -> np.ndarray:
    """剪好的一条。单发是单声道；循环左右错开半段叠一点，铺在四周不挤在正中间。"""
    c = CLIPS[name]
    if "mix" in c:
        y = _mix(c["mix"])
        return _loop(y, c["join"]) if "join" in c else y
    return _cut(c)


def _loop(y: np.ndarray, join: float) -> np.ndarray:
    y = loop_xfade(y, join)
    side = np.roll(y, len(y) // 2)
    return np.stack([y + 0.45 * side, y - 0.45 * side], axis=1)


def _mix(parts: list) -> np.ndarray:
    """几段拼成一件事。每段先放到一样的峰值，再照 db 分轻重。"""
    out = np.zeros(1)
    for q in parts:
        y = _cut(q)
        y = y / np.abs(y).max() * db(q.get("db", 0.0))
        a = sec(q.get("at", 0.0))
        out = np.pad(out, (0, max(0, a + len(y) - len(out))))
        out[a:a + len(y)] += y
    return out


def _clean(y: np.ndarray, most: float) -> np.ndarray:
    from scipy.signal import istft, stft
    n = 2048
    z = stft(y, SR, nperseg=n, noverlap=n * 3 // 4)[2]
    a = np.abs(z)
    floor = np.percentile(a, 10, axis=1, keepdims=True) * 1.6
    g = np.clip((a / (floor + 1e-9) - 1.0) / 2.0, db(-most), 1.0)
    g = np.minimum(1.0, (g + np.roll(g, 1, 0) + np.roll(g, -1, 0) + np.roll(g, 1, 1)) / 4.0)      # 左右匀一匀，免得留下叮叮的水泡声
    out = istft(z * g, SR, nperseg=n, noverlap=n * 3 // 4)[1]
    return np.pad(out, (0, max(0, len(y) - len(out))))[:len(y)]


def _cut(c: dict) -> np.ndarray:
    y = _raw(c["set"], c["id"], c["sha"])
    if "clean" in c:
        y = _clean(y, c["clean"])
    if "rate" in c:
        y = np.interp(np.arange(0, len(y) - 1, c["rate"]), np.arange(len(y)), y)
    a, n = sec(c["cut"][0]), sec(c["cut"][1])
    y = y[a:a + n]
    if "hp" in c:
        y = hp(y, c["hp"])
    if "lp" in c:
        y = lp(y, c["lp"])
    if "join" not in c:
        return fade(y, c.get("in", 0.004), c.get("out", min(0.12, len(y) / SR * 0.3)))
    return _loop(y, c["join"])


def use(table: dict, prefix: str = "") -> dict:
    """表里有真录音的，换成真录音。"""
    if os.environ.get("TONGSUI_FIELD") == "0":
        return table
    return {k: (lambda n=prefix + k: clip(n)) if prefix + k in CLIPS else v for k, v in table.items()}


def loud(name: str, y: np.ndarray, ceil: float = -2.5) -> np.ndarray:
    """放到该有的响度。真录音尖，够不着的把最尖的那几下压圆，最多压 8 dB，再多就变味了。"""
    want = CLIPS.get(name, {}).get("lufs")
    if want is None or os.environ.get("TONGSUI_FIELD") == "0":
        return y
    for _ in range(3):
        g = min(want - lufs(y), ceil + 8.0 - peak_db(y))
        y = y * db(g)
        top, knee = db(ceil), db(ceil - 6.0)
        a = np.abs(y)
        y = np.where(a > knee, np.sign(y) * (knee + (top - knee) * np.tanh((a - knee) / (top - knee))), y)
    return y
