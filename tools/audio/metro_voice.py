#!/usr/bin/env python3
"""地铁的报站：一条条念出来，存到 client/audio/metro/。

嗓子是 Kokoro-82M v1.1-zh（Apache-2.0，https://huggingface.co/hexgrad/Kokoro-82M-v1.1-zh），
用 sherpa-onnx（Apache-2.0）在电脑上念好，游戏里只放录好的，不带模型。

    python3 -m venv /tmp/tts && /tmp/tts/bin/pip install sherpa-onnx soundfile numpy scipy
    KOKORO=模型文件夹 /tmp/tts/bin/python tools/audio/metro_voice.py      # 模型：csukuangfj/kokoro-int8-multi-lang-v1_1

添一站：在 STOPS 里添一行，再跑一遍。喇叭味在这儿加（掐头去尾、压平），站厅的回声是游戏里加的。
"""
import json
import os
import subprocess
import sys
from pathlib import Path

import numpy as np
import sherpa_onnx as so
from scipy.signal import butter, resample_poly, sosfilt

OUT = Path(__file__).resolve().parents[2] / "client/audio/metro"
SR = 44100
WHO = 27          # 二百五十赫兹上下的女声，八个字的话念得一清二楚
STOPS = {"laochang": "火车站", "xuexiao": "东大街", "zhongxin": "百货大楼", "gongyuan": "公园",          # 一号线，照开的先后
         "xiaoqu": "新小区", "zaoshi": "戏台", "dayuan": "医院", "daxue": "大学"}                       # 二号线，在百货大楼换
ENDS = ("laochang", "gongyuan", "xiaoqu", "daxue")
LINES = {"in": "列车即将进站，请您先下后上，站在黄色安全线以内。",
         **{"to_" + k: "开往%s方向的列车，即将进站。" % STOPS[k] for k in ENDS},
         "swap": "换乘一号线、二号线的乘客，请在本站下车。",
         "shut": "车门即将关闭，请勿手扶车门。",
         "mind": "上下楼梯，请您慢行，照看好老人和孩子。",
         **{"next_" + k: "下一站，%s。要下车的乘客，请提前做好准备。" % v for k, v in STOPS.items()},
         **{"at_" + k: "乘客您好，%s到了，请带好随身物品。" % v for k, v in STOPS.items()}}


def voice():
    d = os.environ["KOKORO"].rstrip("/") + "/"
    return so.OfflineTts(so.OfflineTtsConfig(
        model=so.OfflineTtsModelConfig(kokoro=so.OfflineTtsKokoroModelConfig(
            model=d + "model.int8.onnx", voices=d + "voices.bin", tokens=d + "tokens.txt", data_dir=d + "espeak-ng-data",
            dict_dir=d + "dict", lexicon=d + "lexicon-us-en.txt," + d + "lexicon-zh.txt"), num_threads=4)))


def horn(y: np.ndarray, sr: int) -> np.ndarray:
    """车站喇叭：260 到 7500 赫兹，轻的抬起来、响的压下去，头尾留一点空。"""
    y = resample_poly(np.asarray(y, dtype=float), SR, sr)
    y = sosfilt(butter(4, [260, 7500], "band", fs=SR, output="sos"), y)
    hot = np.flatnonzero(np.abs(y) > np.abs(y).max() * 0.02)
    y = y[max(0, hot[0] - 1800):hot[-1] + 2600]
    e = np.sqrt(np.convolve(y ** 2, np.hanning(1400) / np.hanning(1400).sum(), "same")) + 1e-4
    y = y / e ** 0.45
    y = y / np.abs(y).max()
    y = np.tanh(y * 1.8) / np.tanh(1.8) * 0.72
    y[-3600:] *= np.linspace(1, 0, 3600) ** 1.5
    return y


def main(only=()):
    OUT.mkdir(parents=True, exist_ok=True)
    tts, secs = voice(), {}
    if only:                                          # 只重念开头是这几个字的，别的时长照旧
        secs = json.loads((OUT / "say.json").read_text())["seconds"]
    for k, text in LINES.items():
        if only and not k.startswith(tuple(only)):
            continue
        a = tts.generate(text, sid=WHO, speed=0.95)
        y = horn(a.samples, a.sample_rate)
        secs[k] = round(len(y) / SR, 2)
        subprocess.run(["ffmpeg", "-loglevel", "error", "-y", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "pipe:0", "-map_metadata", "-1",
                        "-fflags", "+bitexact", "-flags:a", "+bitexact", "-ar", "32000", "-c:a", "libvorbis", "-q:a", "3", str(OUT / ("say_%s.ogg" % k))],
                       input=(y * 32767).round().astype("<i2").tobytes(), check=True)
        print(k, text, secs[k])
    (OUT / "say.json").write_text(json.dumps({"stops": STOPS, "lines": {"一号线": ["laochang", "xuexiao", "zhongxin", "gongyuan"], "二号线": ["xiaoqu", "zaoshi", "zhongxin", "dayuan", "daxue"]}, "words": LINES, "seconds": secs}, ensure_ascii=False, indent=1) + "\n")


if __name__ == "__main__":
    main(sys.argv[1:])
