"""没有耳朵的混音检查：各八度的分量（对着流行歌的长期平均谱）、主旋律压不压得住、左右、段落起伏。
python3 -m songs.check young …"""
import json
import sys

import numpy as np
import soundfile as sf

from . import engine as E
from .build import OUT

BANDS = [31.5, 63, 125, 250, 500, 1000, 2000, 4000, 8000, 16000]
POP = np.array([-6, 0, 0, -3, -5, -7.5, -10, -13, -17, -25.0])   # 流行歌八度带平均（Pestana 2013 的大概形状）


def bands(x):
    X = (np.abs(np.fft.rfft(x, axis=0)) ** 2).sum(1)
    f = np.fft.rfftfreq(len(x), 1 / E.SR)
    return np.array([10 * np.log10(X[(f >= b / 2 ** .5) & (f < b * 2 ** .5)].sum() + 1e-9) for b in BANDS])


def report(name):
    x, _ = sf.read(OUT / name / "demo.wav")
    info = json.load(open(OUT / name / "info.json"))
    b = bands(x)
    d = b - POP
    d -= np.median(d[1:9])
    print("== %s  %.1f LUFS  峰均比 %.1f dB  左右相关 %.2f" % (name, E.loud(x), 20 * np.log10(np.abs(x).max() / x.std()), np.corrcoef(x.T)[0, 1]))
    print("   比流行歌多/少(dB): " + " ".join("%s:%+.0f" % (str(int(k)) if k < 1000 else "%dk" % (k / 1000), v) for k, v in zip(BANDS, d)))
    z = np.load(OUT / name / "stems.npz")
    lead = z["qing"] + z["mei"]
    rest = z["drums"] + z["base"] + z["he"]
    bar = info.get("beats", 4) * 60 / info["bpm"]
    secs = info["sections"] + [["end", info["bars"]]]
    for (n, a), (_, c) in zip(secs[:-1], secs[1:]):
        i, j = int(a * bar * E.SR), int(c * bar * E.SR)
        s = E.loud(x[i:j])
        l, r = bands(lead[i:j]), bands(rest[i:j])
        m = 10 * np.log10(np.sum(10 ** (l[4:8] / 10))) - 10 * np.log10(np.sum(10 ** (r[4:8] / 10)))
        sd = {k: E.loud(z[k][i:j]) for k in z.files}
        print("   %-8s %5.1f LUFS  主旋律比伴奏(350–5600Hz) %+.1f dB  " % (n, s, m) + " ".join("%s %.0f" % kv for kv in sd.items() if kv[1] > -60))


if __name__ == "__main__":
    for n in sys.argv[1:]:
        report(n)
