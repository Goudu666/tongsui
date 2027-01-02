#!/usr/bin/env bash
# 在一台开着的安卓设备（CI 里是模拟器）上装包、走一圈（client/tests/device_tour.gd）：每到一处拍屏、量内存，
# 街上那一站切到后台二十秒再回来，早市那一站换系统主题色（换壁纸就会这样）、开粗体字、调大字号。最后没走完、闪退、脚本或着色器报错、内存过线，都算失败。
#   bash tools/ci/device_tour.sh <apk> <存东西的目录>
set -uo pipefail
apk="$1"; out="$2"; pkg="${3:-com.goudu.tongsui}"
MAX_S="${MAX_S:-900}"      # 多少秒还没走完就算失败
MAX_MB="${MAX_MB:-1600}"   # 整个进程（含模拟器里算在进程头上的显存）最多占这么多
mkdir -p "$out"
adb wait-for-device
adb shell wm size 720x1280
adb shell settings put secure immersive_mode_confirmations confirmed   # 「正在全屏显示」的系统提示会盖住画面、抢走焦点
adb logcat -G 16M; adb logcat -c
adb install -r "$apk" || exit 1
# 刚开机、刚改屏幕大小、刚装完包，系统还在一条条发通知；等它静下来再打开，省得界面刚起来就被系统重建
timeout 60 adb shell am wait-for-broadcast-idle >/dev/null 2>&1 || echo "       系统一分钟还没静下来，照样打开"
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
        # 回来的头几秒屏上是空的：画面要等引擎在新的屏面上画出第一帧，机器慢的时候一帧不止四秒。
        # 等到有画面再留图，三十秒还是空的就留那张空的，让 tour_check.py 判它不过（一色的图压完只有几 KB）
        back=$(date +%s); sleep 4
        while adb exec-out screencap -p >"$out/street_back.png"; do
          (( $(wc -c <"$out/street_back.png") > 100000 || $(date +%s) - back >= 30 )) && break
          sleep 2
        done
        echo "       回来 $(( $(date +%s) - back )) 秒后留的图"
      fi
      if [[ "$name" == market ]]; then
        echo "       换系统主题色、开粗体字、调大字号"
        was="$(adb shell pidof "$pkg")"
        adb shell "settings put secure theme_customization_overlay_packages '{\"android.theme.customization.system_palette\":\"FF5722\",\"android.theme.customization.accent_color\":\"FF5722\",\"android.theme.customization.color_source\":\"preset\"}'"
        adb shell settings put secure font_weight_adjustment 300
        adb shell settings put system font_scale 1.3
        sleep 8
        if [[ -z "$was" || "$(adb shell pidof "$pkg")" != "$was" ]] || adb logcat -d -b events | grep -q "wm_relaunch.*$pkg"; then
          bad="程序没了：改了系统设置，游戏被拆了重建（清单里的 configChanges，见 tools/ci/android_template.py）"; break 2
        fi
      fi
    fi
  done
  grep -q '\[tour\].*DONE' "$out/logcat.txt" && break
  if (( $(date +%s) - t0 > 40 )) && [[ -z "$(adb shell pidof "$pkg")" ]]; then bad="程序没了（闪退或被系统杀掉）"; break; fi
  if (( $(date +%s) - t0 > MAX_S )); then bad="$((MAX_S / 60)) 分钟没走完"; break; fi
done
adb logcat -d -v brief >"$out/logcat.txt"
if [[ "$bad" == 程序没了* ]]; then
  # 只看报错那几级看不出是谁关的：把系统记的界面起落（重建、销毁、杀进程）和引擎最后几十行都打出来
  echo "::group::程序是怎么没的"
  adb logcat -d -b events -v time | grep -E "$pkg|configuration_changed" | cut -c1-260 | tail -40
  echo "----"
  adb logcat -d -v time | grep -E "[VDIWEF]/(godot|Godot|GodotActivity|ActivityManager|ActivityTaskManager|AndroidRuntime|libc|DEBUG|lowmemorykiller)" | cut -c1-260 | tail -80
  echo "::endgroup::"
fi
# 拍屏和引擎自己那一帧各缩小一份打进日志（产物的下载地址有的机器连不上，日志总看得到），顺手查是不是真有画面。
# 取出来：tools/ci/tour_shots.py <日志文件> <目录>
python3 -c 'import PIL' 2>/dev/null || pip install -q pillow --break-system-packages >/dev/null 2>&1
echo "::group::截图"
python3 tools/ci/tour_check.py "$out" || bad="${bad:-屏上没有画面，或几处拍出来一个样}"
echo "::endgroup::"
echo "::group::引擎和显卡驱动的报错"
grep -E '^[EWF]/(godot|Godot|libEGL|EGL|GLES|emugl|OpenGL|libc|AndroidRuntime)' "$out/logcat.txt" | sed -E 's/\( *[0-9]+\)//' | cut -c1-300 | sort | uniq -c | sort -rn | head -60
echo "::endgroup::"
errs="$(grep -E 'SCRIPT ERROR|SHADER ERROR|Shader compilation failed|Program linking failed|FATAL EXCEPTION|Fatal signal|JavaException|ANR in com.goudu.tongsui' "$out/logcat.txt" | sort | uniq -c | sort -rn | head -20)"
echo; echo "内存最高 $peak MB"
grep -q '\[tour\].*RESUMED' "$out/logcat.txt" || bad="${bad:-切到后台没回来}"
(( peak > MAX_MB )) && bad="${bad:-内存 $peak MB，过了 $MAX_MB}"
[[ -n "$errs" ]] && { echo "$errs"; bad="${bad:-日志里有报错}"; }
[[ -n "$bad" ]] && { echo "✗ $bad"; exit 1; }
echo "✓ 走完一圈，切后台回得来"
