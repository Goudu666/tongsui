"""真录音：recordings/ 里那两卷（自来水、洗碗），剪一段出来用。来源和许可见 recordings/README.md。"""
from __future__ import annotations

from functools import lru_cache
from pathlib import Path

import numpy as np

from .dsp import bp, fade, hp, loop_xfade, read_audio, sec, white

HERE = Path(__file__).resolve().parents[1] / "recordings"


@lru_cache(maxsize=4)
def _reel(name: str) -> np.ndarray:
    y = read_audio(HERE / (name + ".flac"))
    return y / np.abs(y).max()


def cut(name: str, at: float, dur: float, low: float = 90.0) -> np.ndarray:
    """从第 at 秒剪 dur 秒，单声道。"""
    y = _reel(name)[sec(at): sec(at + dur)]
    return fade(hp(y, low), 0.004, 0.03)


def loop(name: str, at: float, dur: float, rng, air: float = 0.12) -> np.ndarray:
    """剪一段接成循环。录音只到 8 kHz，上头那点水汽拿噪声跟着它的起伏补。"""
    y = _reel(name)[sec(at): sec(at + dur + 1.5)]
    env = np.convolve(np.abs(y), np.hanning(1024) / 512, mode="same")
    y = hp(y, 90) + bp(white(len(y), rng), 7000, 15000) * env * air * 4
    return loop_xfade(y, 1.5)
