"""真的录下来的声音：公鸡、猫狗、海浪、雨、脚步……取自 FSD50K（freesound）里标 CC0 的录音。

哪个素材用哪条录音、从第几秒剪到第几秒，都在 field.json：
  id / set   freesound 的编号，在 FSD50K 的 dev 还是 eval 里      by / title   谁录的，叫什么
  sha        原始文件的校验和                                     cut          [从第几秒, 几秒]
  lufs       单发放到多响（换录音之前那一版的响度，混音表就不用重调）
  join       有这一栏的是循环：尾巴这么多秒交叉叠回开头            hp / lp      切掉多少赫兹以下 / 以上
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
CACHE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "tongsui" / "field"
CLIPS = json.loads(Path(__file__).with_name("field.json").read_text())


@lru_cache(maxsize=8)
def _raw(name: str) -> np.ndarray:
    c = CLIPS[name]
    p = CACHE / (c["id"] + ".wav")
    if not p.exists():
        CACHE.mkdir(parents=True, exist_ok=True)
        p.write_bytes(urllib.request.urlopen(URL % (c["set"], c["id"]), timeout=120).read())
    if hashlib.sha256(p.read_bytes()).hexdigest() != c["sha"]:
        raise RuntimeError("录音的校验和对不上：%s（%s）" % (name, p))
    y = read_audio(p)
    return y.mean(axis=1) if y.ndim == 2 else y


def clip(name: str) -> np.ndarray:
    """剪好的一条。单发是单声道；循环左右错开半段叠一点，铺在四周不挤在正中间。"""
    c = CLIPS[name]
    y = _raw(name)
    a, n = sec(c["cut"][0]), sec(c["cut"][1])
    y = y[a:a + n]
    if "hp" in c:
        y = hp(y, c["hp"])
    if "lp" in c:
        y = lp(y, c["lp"])
    if "join" not in c:
        return fade(y, 0.004, min(0.12, len(y) / SR * 0.3))
    y = loop_xfade(y, c["join"])
    side = np.roll(y, len(y) // 2)
    return np.stack([y + 0.45 * side, y - 0.45 * side], axis=1)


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
