"""python3 -m songs.build young title …  → 分轨、成品。在 tools/audio 里跑。TONGSUI_SONGS 指输出目录。"""
import importlib
import json
import os
import sys
import time
from multiprocessing import Pool
from pathlib import Path

import numpy as np
import soundfile as sf

from . import engine as E

OUT = Path(os.environ.get("TONGSUI_SONGS", "/tmp/songs"))


def mixdown(s, names=("drums", "base", "qing", "mei", "he")):
    return sum(s.stems[k] for k in names)


def one(name):
    t = time.time()
    mod = importlib.import_module("songs." + name)
    s = mod.build()
    s.stems = E.fold(s.stems)
    d = OUT / name
    d.mkdir(parents=True, exist_ok=True)
    x = mod.finish(s) if hasattr(mod, "finish") else E.master(mixdown(s))
    sf.write(d / "demo.wav", x, E.SR, subtype="PCM_16")
    np.savez(d / "stems.npz", **{k: v.astype(np.float32) for k, v in s.stems.items()})
    json.dump(dict(tracks=s.tracks, bpm=s.bpm, bars=s.bars, beats=s.beats, sections=getattr(mod, "SECTIONS", [])), open(d / "info.json", "w"), ensure_ascii=False)
    print("%s %.1fs 长，%.1f LUFS，用了 %.0fs" % (name, len(x) / E.SR, E.loud(x), time.time() - t), flush=True)


if __name__ == "__main__":
    names = sys.argv[1:]
    if len(names) == 1:
        one(names[0])
    else:
        with Pool(min(4, len(names))) as p:
            p.map(one, names, chunksize=1)
