"""python3 -m songs.deliver young …  → TONGSUI_DELIVER（默认 /tmp/songs/deliver）/<id>/ 的分轨和 song.json，交给 pack_songs.py 压进游戏。

年纪的歌交六条（第二首、第三首 teen2、young3 这些白天放，不交 night），夜里的歌（模块里写 NIGHT）交 base、qing、mei、he 四条，按地方放的歌交 drums 和 base 两条，循环的和短的交一条成品。交之前自己先验一遍。"""
import importlib
import json
import os
import sys
from multiprocessing import Pool
from pathlib import Path

import numpy as np
import soundfile as sf
from scipy.signal import resample_poly

from . import engine as E
from . import live

OUT = Path(os.environ.get("TONGSUI_DELIVER", "/tmp/songs/deliver"))
CREDITS = ["MuseScore_General 音色库，MIT，https://packages.ubuntu.com/noble/musescore-general-soundfont",
           "sonic-pi-samples 单发采样，CC0，https://github.com/sonic-pi-net/sonic-pi/tree/dev/etc/samples"]
LIBS = {  # live.USED 里的库名 → 出处
    "SplendidGrandPiano": "Splendid Grand Piano，AKAI 录音，公有领域，https://github.com/sfzinstruments/SplendidGrandPiano",
    "jlearman.jRhodes3d": "jRhodes3d，Jeff Learman，CC BY 4.0，https://github.com/sfzinstruments/jlearman.jRhodes3d",
    "VSCO-2-CE": "VSCO 2 Community Edition，Versilian Studios，CC0，https://github.com/sgossner/VSCO-2-CE",
    "virtuosity_drums": "Virtuosity Drums，Versilian Studios 与 Karoryfer Samples，CC0，https://github.com/sfzinstruments/virtuosity_drums",
    "karoryfer.swirly-drums": "Swirly Drums，Karoryfer Samples，CC0，https://github.com/sfzinstruments/karoryfer.swirly-drums",
    "karoryfer.black-and-blue-basses": "Black And Blue Basses，Karoryfer Samples，CC0，https://github.com/sfzinstruments/karoryfer.black-and-blue-basses",
    "karoryfer.meatbass": "Meatbass，Karoryfer Samples，CC0，https://github.com/sfzinstruments/karoryfer.meatbass",
    "karoryfer.emilyguitar": "Emilyguitar，Karoryfer Samples，CC0，https://github.com/sfzinstruments/karoryfer.emilyguitar",
    "karoryfer.shinyguitar": "Shinyguitar，Karoryfer Samples，CC0，https://github.com/sfzinstruments/karoryfer.shinyguitar",
    "spanish-classical-guitar": "Spanish classical guitar，FreePats，CC0，https://github.com/freepats/spanish-classical-guitar",
    "VCSL-pick": "Versilian Community Sample Library，Versilian Studios，CC0，https://github.com/sgossner/VCSL",
    "karoryfer.weresax": "Weresax，Karoryfer Samples，CC0，https://github.com/sfzinstruments/karoryfer.weresax",
}
KIT = "Colombo Acoustic Drumkit，Marcos Guglielmetti，GPL（用在曲子里不受 GPL 约束），https://packages.ubuntu.com/noble/hydrogen-drumkits"
AGES = ("child", "teen", "young", "middle", "old")
SECOND = tuple(a + "2" for a in AGES) + ("young3", "middle3", "old3", "child3", "teen3")      # 一个年纪的第二首、第三首
LOOPS = ("title", "roll")
SHORTS = ("rich",)


def tp(x):
    return 20 * np.log10(np.abs(resample_poly(x, 4, 1, axis=0)).max() + 1e-12)


def one(name):
    mod = importlib.import_module("songs." + name)
    live.USED.clear()
    s = mod.build()
    s.stems = E.fold(s.stems)
    info = dict(id=name, name=mod.__doc__.split("《")[1].split("》")[0] if "《" in mod.__doc__ else name, bpm=s.bpm, beats=s.beats,
                key=getattr(mod, "KEY_NAME", "D"), bars=s.bars, seconds=round(s.bars * s.beats * 60 / s.bpm, 4),
                sections=[dict(name=a, bar=b) for a, b in mod.SECTIONS], mono=[], credits=CREDITS + [LIBS[k] for k in LIBS if k in live.USED] + [KIT] * (not live.ready() and "kit" in s.tracks))
    n = E.n_of(s.bars * s.beats * 60 / s.bpm)
    if name in LOOPS:
        x = mod.finish(s, -18.0)
        x = E.limit(x, -2.2)
        files = {"mix": x}
    elif name in SHORTS or name == "ending":
        st = E.deliver(s, {"mix": sum(v for k, v in s.stems.items() if k != "night")}, -16.0 if name in SHORTS else -18.0)
        files = {"mix": _tail(st["mix"], getattr(mod, "FADE", 1.2))}
    else:
        stems = dict(s.stems)
        if name in SECOND:
            info["age"] = name[:-1]
            stems.pop("night")
        elif hasattr(mod, "NIGHT"):                       # 夜里的歌：轻的鼓跟着 base 走，入夜不撤
            stems["base"] = stems["base"] + stems.pop("drums", 0) + stems.pop("night", 0)
        elif name not in AGES:
            stems = {"drums": stems["drums"], "base": sum(v for k, v in stems.items() if k not in ("drums", "night"))}
        files = {k: _tail(v[:n], .6) for k, v in E.deliver(s, stems).items()}
    for k in ("HITS", "PLACE", "NIGHT"):
        if hasattr(mod, k):
            info[k.lower()] = getattr(mod, k)
    # 主旋律站中间，左右只差在回声上；和声、鼓要是本来就窄（两边比中间低 8 dB、20 dB 以上），也存单声道省体积
    side = lambda x: 20 * np.log10(np.std(x[:, 0] - x[:, 1]) / np.std(x.sum(1)) + 1e-9)
    info["mono"] = [k for k in files if k in ("qing", "mei") or (name in AGES + SECOND or hasattr(mod, "NIGHT")) and (k == "he" and side(files[k]) < -8 or k == "drums" and side(files[k]) < -20)]
    d = OUT / ("shorts" if name in SHORTS else name)
    d.mkdir(parents=True, exist_ok=True)
    for k, v in files.items():
        sf.write(d / ((name if name in SHORTS else k) + ".flac"), v, E.SR, subtype="PCM_24")
    json.dump(info, open(d / ((name if name in SHORTS else "song") + ".json"), "w"), ensure_ascii=False, indent=1)
    rep = ["%-6s %6.2fs" % (name, len(next(iter(files.values()))) / E.SR)]
    full = sum(v for k, v in files.items() if k != "night")
    rep.append("全开 %.1f LUFS 真峰 %.1f" % (E.loud(full), tp(full)))
    if name in AGES:
        for lab, ks in (("一个人", ("base", "qing")), ("夜里", ("base", "night", "qing", "mei"))):
            y = sum(files[k] for k in ks)
            rep.append("%s %.1f / %.1f" % (lab, E.loud(y), tp(y)))
    if name in LOOPS:                                   # 接口：最后一个采样到第一个采样的跳，和歌里平常的跳比
        j = np.abs(full[0] - full[-1]).max()
        rep.append("接口跳 %.4f（平常 99.9%% 在 %.4f 内）" % (j, np.percentile(np.abs(np.diff(full, axis=0)), 99.9)))
    rep.append("单声道 " + ",".join(info["mono"]))
    print("  ".join(rep), flush=True)


def _tail(x, sec):
    k = min(len(x), E.n_of(sec))
    x = x.copy()
    x[-k:] *= np.cos(np.linspace(0, np.pi / 2, k))[:, None]
    return x


if __name__ == "__main__":
    with Pool(4) as p:
        p.map(one, sys.argv[1:], chunksize=1)
