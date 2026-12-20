#!/usr/bin/env bash
# 着色器编译检查：client/shaders 下所有 .gdshader 用真渲染器（OpenGL 3，和手机上的 GL Compatibility 同一条路）编一遍。
# 无头的单测不编着色器，写错了 CI 照样全绿（12-20 的 surface.gdshader 就是这么进的 main，3D 场景一片白）。
#   GODOT=/path/to/godot bash tools/ci/shader_check.sh
# 没有显示器的机器要有 xvfb-run（apt-get install -y xvfb libgl1-mesa-dri）。
set -euo pipefail
cd "$(dirname "$0")/../.."
GODOT="${GODOT:-godot}"
CLIENT="${CLIENT_DIR:-client}"
log="$(mktemp)"
cmd=("$GODOT" --path "$CLIENT" --rendering-driver opengl3 --resolution 320x180 -s "$PWD/tools/ci/shader_check.gd")
if [[ -z "${DISPLAY:-}" ]]; then
  command -v xvfb-run >/dev/null || { echo "✗ 没有显示器也没有 xvfb-run，着色器编不了"; exit 1; }
  cmd=(xvfb-run -a -s "-screen 0 640x360x24" "${cmd[@]}")
fi
timeout 300 "${cmd[@]}" >"$log" 2>&1 || true
n="$(grep -oE "^SHADERS [0-9]+" "$log" | grep -oE "[0-9]+" || true)"
if [[ -z "$n" ]]; then
  echo "✗ 着色器检查没跑完"; cat "$log"; exit 1
fi
if grep -qE "SHADER ERROR|Shader compilation failed" "$log"; then
  echo "✗ 有着色器编不过："
  grep -E -B2 -A6 "SHADER ERROR|Shader compilation failed" "$log" | grep -v "^ALSA" || true
  exit 1
fi
echo "✓ $n 个着色器都编得过"
