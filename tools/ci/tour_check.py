"""看安卓模拟器那趟拍到的是不是真画面（device_tour.sh 调）：太平的、和别处一模一样的都算没拍到。图缩小一份打进日志。

python3 tools/ci/tour_check.py <存截图和 logcat.txt 的目录>
"""
import base64
import hashlib
import io
import pathlib
import re
import sys

from PIL import Image, ImageFile, ImageStat

ImageFile.LOAD_TRUNCATED_IMAGES = True  # 日志偶尔丢一行，剩下的照看

out = pathlib.Path(sys.argv[1])
parts: dict[str, dict[int, str]] = {}
for name, i, data in re.findall(r"\[own\] ([a-z_]+) (\d+) ([A-Za-z0-9+/=]+)", (out / "logcat.txt").read_text(encoding="utf-8", errors="replace")):
    parts.setdefault(name, {})[int(i)] = data
for name, p in parts.items():
    (out / f"own_{name}.jpg").write_bytes(base64.b64decode("".join(p[k] for k in sorted(p))))

seen: dict[str, str] = {}
bad = []
shots = sorted([*out.glob("*.png"), *out.glob("own_*.jpg")])
for f in shots:
    try:
        im = Image.open(f).convert("RGB").resize((960, 540))
    except OSError as e:
        bad.append(f"{f.stem} 打不开：{e}")
        continue
    b = io.BytesIO()
    im.save(b, "JPEG", quality=72)
    print("SHOTDATA", f.stem, base64.b64encode(b.getvalue()).decode())
    spread = sum(ImageStat.Stat(im).stddev) / 3
    key = hashlib.md5(im.tobytes()).hexdigest()
    note = "太平，没有画面" if spread < 20 else f"和 {seen[key]} 一模一样" if key in seen else ""
    seen.setdefault(key, f.stem)
    print(f"{f.stem}：明暗起伏 {spread:.0f} {note}")
    if note:
        bad.append(f"{f.stem} {note}")
if not shots:
    bad.append("一张都没拍到")
if bad:
    print("✗ " + "；".join(bad))
    sys.exit(1)
