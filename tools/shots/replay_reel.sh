#!/usr/bin/env bash
# 「一生回放」整段录成视频（1280×720，30 帧，带结局曲，一分钟出头）。用法：bash tools/shots/replay_reel.sh <输出.mp4> [life.json]
#   GODOT=/path/to/godot   默认找 PATH 里的 godot；需要 ffmpeg。RES=1920x1080 换分辨率
# 给开发时看效果、对拍子用，不是游戏里的功能。
set -euo pipefail
root="$(cd "$(dirname "$0")/../.." && pwd)"
out="${1:-$root/replay.mp4}"
life="${2:-$root/tools/shots/ending_sample.json}"
tmp="$(mktemp -d)"
godot="${GODOT:-godot}"
cmd=("$godot" --path "$root/client" --rendering-driver opengl3 --resolution "${RES:-1280x720}" \
  --write-movie "$tmp/reel.avi" --fixed-fps 30 --script "$root/tools/shots/replay.gd" -- --movie "--life=$life")
if [[ -z "${DISPLAY:-}" ]] && command -v xvfb-run >/dev/null; then
  xvfb-run -a -s "-screen 0 2000x1200x24" "${cmd[@]}"
else
  "${cmd[@]}"
fi
ffmpeg -y -loglevel error -i "$tmp/reel.avi" -c:v libx264 -pix_fmt yuv420p -crf 24 -preset slow -c:a aac -b:a 128k -movflags +faststart "$out"
rm -rf "$tmp"
echo "✓ $out"
