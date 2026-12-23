"""从安卓模拟器那趟的日志里把截图取出来（device_tour.sh 打进去的）。

gh api repos/<仓库>/actions/jobs/<job>/logs > tour.log && python3 tools/ci/tour_shots.py tour.log /tmp/tour
"""
import base64
import pathlib
import re
import sys

out = pathlib.Path(sys.argv[2])
out.mkdir(parents=True, exist_ok=True)
for name, data in re.findall(r"SHOTDATA ([a-z_]+) ([A-Za-z0-9+/=]+)", pathlib.Path(sys.argv[1]).read_text(encoding="utf-8", errors="replace")):
    (out / f"{name}.jpg").write_bytes(base64.b64decode(data))
    print(out / f"{name}.jpg")
