#!/usr/bin/env python3
"""机器耳朵：让一个听音模型（YAMNet，AudioSet 521 类）听一遍，说它像什么。

    python3 tools/audio/ear.py client/audio/amb/*.ogg            # 每个文件最像的六样
    python3 tools/audio/ear.py --want client/audio/amb client/audio/sfx   # 照 ear_want.json 对答案

做声音的人没有耳朵。频谱和响度（analyze.py）说得出响不响、亮不亮，说不出「像不像一锅油」，这个说得出。
它也会听岔：孤零零一声敲击、干巴巴没有房间的声音它常说成「音乐」，所以听之前先放进一间小屋子（--dry 关掉）。
对不上不等于做坏了，对上了也不等于好听，好不好听还是得真人来。

模型不进仓库：第一次用时下载到 ~/.cache/tongsui/（4 MB，Apache-2.0，Google MediaPipe）。需要 ai-edge-litert。
"""
from __future__ import annotations

import argparse
import hashlib
import io
import json
import os
import subprocess
import sys
import urllib.request
import zipfile
from pathlib import Path

import numpy as np

sys.path.insert(0, str(Path(__file__).resolve().parent))

from tongsui_audio.dsp import reverb  # noqa: E402

URL = "https://storage.googleapis.com/mediapipe-models/audio_classifier/yamnet/float32/1/yamnet.tflite"
SHA = "4d8b4a53282dc83ef04e3e7dbc4fbc98082e34e44ed798e16c3a0cdd4c584faf"
CACHE = Path(os.environ.get("XDG_CACHE_HOME", Path.home() / ".cache")) / "tongsui"
WANT = Path(__file__).resolve().parent / "ear_want.json"
RATE = 16000


class Ear:
    def __init__(self):
        from ai_edge_litert.interpreter import Interpreter
        path = CACHE / "yamnet.tflite"
        if not path.exists():
            CACHE.mkdir(parents=True, exist_ok=True)
            raw = urllib.request.urlopen(URL, timeout=60).read()
            if hashlib.sha256(raw).hexdigest() != SHA:
                raise RuntimeError("听音模型的校验和对不上：" + URL)
            path.write_bytes(raw)
        with zipfile.ZipFile(io.BytesIO(path.read_bytes())) as z:
            self.labels = z.read("yamnet_label_list.txt").decode().split("\n")
        self.net = Interpreter(str(path))
        self.net.allocate_tensors()
        self.i, self.o = self.net.get_input_details()[0], self.net.get_output_details()[0]

    def hear(self, x: np.ndarray, room: bool = True) -> np.ndarray:
        """16 kHz 单声道 → 521 类各多像（整段平均和最像的那一刻各占一半）。"""
        if room:
            x = reverb(np.concatenate([x, np.zeros(RATE // 4)]), 0.45, 0.25, 6000, 3).mean(axis=1)
            x = x + np.random.default_rng(0).standard_normal(len(x)) * np.abs(x).max() * 0.0015
        x = (x * 0.5 / (np.abs(x).max() + 1e-9)).astype(np.float32)
        n = int(np.prod(self.i["shape"]))
        x = np.pad(x, (0, max(0, n - len(x))))
        out = []
        for at in range(0, len(x) - n + 1, n // 2):
            self.net.set_tensor(self.i["index"], x[at:at + n].reshape(self.i["shape"]))
            self.net.invoke()
            out.append(self.net.get_tensor(self.o["index"]).ravel().copy())
        s = np.array(out)
        return 0.5 * s.mean(axis=0) + 0.5 * s.max(axis=0)


def load(path) -> np.ndarray:
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-ac", "1", "-ar", str(RATE), "-f", "f32le", "-"],
                         capture_output=True, check=True).stdout
    return np.frombuffer(raw, np.float32).astype(np.float64)


def main():
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("paths", nargs="+")
    ap.add_argument("--want", action="store_true", help="照 ear_want.json（文件名开头 → 该听成什么）对答案，前五名里有就算对")
    ap.add_argument("--dry", action="store_true", help="不加小屋的混响")
    a = ap.parse_args()
    files = [q for p in map(Path, a.paths) for q in (sorted(p.glob("*.ogg")) if p.is_dir() else [p])]
    ear = Ear()
    want = json.loads(WANT.read_text()) if a.want else {}
    good = total = 0
    for f in files:
        keys = [k for k in want if f.stem == k or f.stem.startswith(k + "_")]
        if a.want and not keys:
            continue
        s = ear.hear(load(f), not a.dry)
        order = np.argsort(s)[::-1]
        heard = "  ".join("%s %.2f" % (ear.labels[k], s[k]) for k in order[:4 if a.want else 6])
        mark = ""
        if a.want:
            words = [w.lower() for w in want[max(keys, key=len)]]
            rank = next(r for r, k in enumerate(order, 1) if any(w in ear.labels[k].lower() for w in words) or r == len(order))
            good, total = good + (rank <= 5), total + 1
            mark = "%s #%-3d " % ("✓" if rank <= 5 else "✗", rank)
        print("%s%-22s %s" % (mark, f.stem, heard), flush=True)
    if a.want:
        print("对上 %d / %d" % (good, total))


if __name__ == "__main__":
    main()
