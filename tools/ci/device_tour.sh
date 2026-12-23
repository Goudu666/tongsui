#!/usr/bin/env bash
# 在一台开着的安卓设备（CI 里是模拟器）上装包、走一圈（client/tests/device_tour.gd）：每到一处拍屏、量内存，
# 街上那一站切到后台二十秒再回来。最后没走完、闪退、脚本或着色器报错、内存过线，都算失败。
#   bash tools/ci/device_tour.sh <apk> <存东西的目录>
set -uo pipefail
apk="$1"; out="$2"; pkg="${3:-com.goudu.tongsui}"
MAX_MB="${MAX_MB:-1600}"   # 整个进程（含模拟器里算在进程头上的显存）最多占这么多
mkdir -p "$out"
adb wait-for-device
adb shell wm size 720x1280
adb logcat -G 8M; adb logcat -c
adb install -r "$apk" || exit 1
t0=$(date +%s)
adb shell monkey -p "$pkg" -c android.intent.category.LAUNCHER 1 >/dev/null
seen=0; bad=""; peak=0
while :; do
  sleep 2
  adb logcat -d -v brief >"$out/logcat.txt" 2>/dev/null
  # 新出现的 [tour] 行
  mapfile -t lines < <(grep -o '\[tour\].*' "$out/logcat.txt")
  while (( seen < ${#lines[@]} )); do
    l="${lines[$seen]}"; seen=$((seen + 1)); echo "$l"
    if [[ "$l" == *SHOT* ]]; then
      name="${l##*SHOT }"; name="${name%%[^a-z]*}"
      adb exec-out screencap -p >"$out/$name.png"
      mb=$(adb shell dumpsys meminfo "$pkg" | tee "$out/mem_$name.txt" | awk '/TOTAL PSS:/{print int($3/1024); exit}')
      echo "       内存 ${mb:-?} MB"
      (( ${mb:-0} > peak )) && peak=$mb
      if [[ "$name" == street ]]; then
        echo "       按 HOME，二十秒后回来"
        adb shell input keyevent KEYCODE_HOME; sleep 20
        adb shell dumpsys meminfo "$pkg" >"$out/mem_background.txt"
        adb shell monkey -p "$pkg" -c android.intent.category.LAUNCHER 1 >/dev/null
        sleep 4; adb exec-out screencap -p >"$out/street_back.png"
      fi
    fi
  done
  grep -q '\[tour\].*DONE' "$out/logcat.txt" && break
  if (( $(date +%s) - t0 > 40 )) && [[ -z "$(adb shell pidof "$pkg")" ]]; then bad="程序没了（闪退或被系统杀掉）"; break; fi
  if (( $(date +%s) - t0 > 900 )); then bad="十五分钟没走完"; break; fi
done
adb logcat -d >"$out/logcat.txt"
# 截图缩小一份打进日志：产物的下载地址有的机器连不上，日志总看得到。取出来：tools/ci/tour_shots.py <日志文件> <目录>
if python3 -c 'import PIL' 2>/dev/null || pip install -q pillow --break-system-packages >/dev/null 2>&1; then
  echo "::group::截图"
  for f in "$out"/*.png; do
    python3 -c 'import sys,io,base64;from PIL import Image;b=io.BytesIO();Image.open(sys.argv[1]).convert("RGB").resize((960,540)).save(b,"JPEG",quality=72);print("SHOTDATA",sys.argv[2],base64.b64encode(b.getvalue()).decode())' "$f" "$(basename "$f" .png)" || true
  done
  echo "::endgroup::"
fi
errs="$(grep -E 'SCRIPT ERROR|SHADER ERROR|Shader compilation failed|FATAL EXCEPTION|Fatal signal|JavaException|ANR in com.goudu.tongsui' "$out/logcat.txt" | sort | uniq -c | sort -rn | head -20)"
echo; echo "内存最高 $peak MB"
grep -q '\[tour\].*RESUMED' "$out/logcat.txt" || bad="${bad:-切到后台没回来}"
(( peak > MAX_MB )) && bad="${bad:-内存 $peak MB，过了 $MAX_MB}"
[[ -n "$errs" ]] && { echo "$errs"; bad="${bad:-日志里有报错}"; }
[[ -n "$bad" ]] && { echo "✗ $bad"; exit 1; }
echo "✓ 走完一圈，切后台回得来"
