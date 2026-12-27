"""VCSL（Versilian Community Sample Library，CC0，https://github.com/sgossner/VCSL）里挑的几件：弹拨的筝（越南弹筝，和古筝一家）、三根弦的弹拨、竖笛、口琴、手鼓。

库里没有配好的 SFZ，这里下单条录音，量准音高，写成 SFZ 给 live.py 弹：
    python3 -m songs.vcsl          # 下到 TONGSUI_SFZ/VCSL-pick/，写 tranh.sfz、strum.sfz、recorder.sfz、harmonica.sfz、hands.sfz
筝是照五声定的弦，当中的音拿最近的那根弯过去，和真筝按弦一样。"""
import re
import subprocess
import urllib.parse
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor

import numpy as np
import soundfile as sf

from .live import LIB

URL = "https://raw.githubusercontent.com/sgossner/VCSL/master/"
AT = LIB / "VCSL-pick"
Z, F, M = "Chordophones/Zithers/Dan Tranh/", "Aerophones/Edge-blown Aerophones/", "Membranophones/Struck Membranophones/"
NOTE = dict(zip(("C", "C#", "D", "D#", "E", "F", "F#", "G", "G#", "A", "A#", "B"), range(12)))
HANDS = {  # 哪个键 → 哪几条（轮着用）
    36: ["Frame Drum/HDrumL_Hit_v%d_rr%d_Sum"], 38: ["Frame Drum/HDrumL_HitMuted_v%d_rr%d_Sum"], 40: ["Frame Drum/HDrumS_Hit_v%d_rr%d_Sum"], 42: ["Frame Drum/HDrumS_HitMuted_v%d_rr%d_Sum"],
    48: ["Darbuka/Darbuka_1_hit_vl%d_rr%d"], 50: ["Darbuka/Darbuka_2_hit_vl%d_rr%d"], 52: ["Darbuka/Darbuka_3_hit_vl%d_rr%d"], 53: ["Darbuka/Darbuka_4_hit_vl%d_rr%d"], 55: ["Darbuka/Darbuka_5_hit_vl%d_rr%d"]}


def names():
    git = ["git", "-C", str(LIB / "VCSL"), "ls-tree", "-r", "--name-only", "HEAD"]
    if not (LIB / "VCSL").exists():
        subprocess.run(["git", "clone", "-q", "--depth", "1", "--filter=blob:none", "--no-checkout", "https://github.com/sgossner/VCSL", str(LIB / "VCSL")], check=True)
    return subprocess.run(git, check=True, capture_output=True, text=True).stdout.replace('"', "").splitlines()


def get(path):
    p = AT / path.replace("#", "s").replace(" ", "_").replace("/", "__")
    if not p.exists():
        subprocess.run(["curl", "-sfL", "-m", "60", "-o", str(p), URL + urllib.parse.quote(path)], check=True)
    return p


def cents(p, want):
    """偏几分音：前六个泛音加起来最响的那个位置。"""
    y, sr = sf.read(p, always_2d=True)
    y = y.mean(1)
    on = int(np.argmax(np.abs(y) > np.abs(y).max() * .1))
    s = y[on + int(.15 * sr):on + int(1.2 * sr)]
    mag = np.abs(np.fft.rfft(s * np.hanning(len(s)), 1 << 19))
    at = lambda c: sum(np.log(mag[round(440 * 2 ** ((want + c / 100 - 69) / 12) * k * (1 << 19) / sr)] + 1e-3) for k in range(1, 7) if 440 * 2 ** ((want - 69) / 12) * k < sr / 2.2)
    return max(range(-60, 61, 2), key=at), on


def tuned(out, files, layer, extra="", spread=2):
    """一件有音高的：files 是 {路径: (音, 第几层力度)}。一个音管上下 spread 个半音，挨着的各管一半。"""
    keys = sorted({m for m, _ in files.values()})
    rows = ["<global> %s" % extra]
    by = defaultdict(list)
    for f, (m, v) in files.items():
        by[m, v].append(f)
    for i, m in enumerate(keys):
        lo = m - spread if i == 0 else (keys[i - 1] + m) // 2 + 1
        hi = m + spread if i == len(keys) - 1 else (m + keys[i + 1]) // 2
        got = sorted(v for k, v in by if k == m)
        for j, v in enumerate(got):
            a = 0 if j == 0 else layer[v]
            b = 127 if j == len(got) - 1 else layer[got[j + 1]] - 1
            for k, f in enumerate(sorted(by[m, v])):
                p = get(f)
                c, on = cents(p, m)
                rows.append("<region> sample=%s lokey=%d hikey=%d pitch_keycenter=%d tune=%d lovel=%d hivel=%d offset=%d%s" % (
                    p.name, lo, hi, m, -c, a, b, max(0, on - 200), " seq_length=%d seq_position=%d" % (len(by[m, v]), k + 1) if len(by[m, v]) > 1 else ""))
    (AT / out).write_text("\n".join(rows) + "\n")
    print(out, len(rows) - 1, "条")


def main():
    AT.mkdir(parents=True, exist_ok=True)
    every = names()
    note = lambda a, o: NOTE[a] + 12 * (int(o) + 2)                    # 库里写的八度比实际低一个
    pick = lambda rx: {f: re.search(rx, f) for f in every if re.search(rx, f)}
    tranh = pick(r"Dan Tranh/Normal/([A-G]#?)(\d)_(mf|f|ff)_\d\.wav")
    strum = pick(r"Strumstick/Finger/.*_Main_([A-G]#?)(\d)_vl(\d)_rr\d\.wav")
    rec = pick(r"Baroque Tenor Recorder/SusVib/.*_([A-G]#?)(\d)_rr1_Main\.wav")
    harp = pick(r"Harmonica-Hohner-Super64/Sustains/(Normal|Vib)/.*_([CEG])(\d)\.wav")
    hands = [M + r % (v, n) + ".wav" for k in HANDS.values() for r in k for v in (1, 2, 3) for n in (1, 2)]
    hands = [f for f in hands if f in every]
    with ThreadPoolExecutor(10) as t:
        list(t.map(get, [*tranh, *strum, *rec, *harp, *hands]))
    tuned("tranh.sfz", {f: (note(q[1], q[2]), {"mf": 0, "f": 1, "ff": 2}[q[3]]) for f, q in tranh.items()}, [0, 70, 100], "ampeg_release=1.2 amp_veltrack=70 bend_up=1200 bend_down=-1200")
    tuned("strum.sfz", {f: (note(q[1], q[2]), int(q[3]) - 1) for f, q in strum.items()}, [0, 60, 95], "ampeg_release=0.5 amp_veltrack=70 bend_up=1200 bend_down=-1200")
    tuned("recorder.sfz", {f: (note(q[1], q[2]), 0) for f, q in rec.items()}, [0], "ampeg_attack=0.03 ampeg_release=0.12 amp_veltrack=40 bend_up=200 bend_down=-200")
    tuned("harmonica.sfz", {f: (note(q[2], q[3]), {"Normal": 0, "Vib": 1}[q[1]]) for f, q in harp.items()}, [0, 74], "ampeg_attack=0.02 ampeg_release=0.12 amp_veltrack=45 bend_up=200 bend_down=-200")
    rows = ["<global> loop_mode=one_shot amp_veltrack=80"]
    for key, stems in HANDS.items():
        have = sorted({int(re.search(r"_vl?(\d)_", f)[1]) for f in hands for r in stems if f.startswith(M + r.split("%d")[0])})
        for i, v in enumerate(have):
            takes = [f for n in (1, 2) for r in stems for f in [M + r % (v, n) + ".wav"] if f in hands]
            for j, f in enumerate(takes):
                rows.append("<region> sample=%s key=%d lovel=%d hivel=%d seq_length=%d seq_position=%d" % (get(f).name, key, 128 * i // len(have), 128 * (i + 1) // len(have) - 1, len(takes), j + 1))
    (AT / "hands.sfz").write_text("\n".join(rows) + "\n")
    print("hands.sfz", len(rows) - 1, "条")


if __name__ == "__main__":
    main()
