#!/usr/bin/env bash
# 「拼一片天」：两个真客户端连真 Nakama 走一遍，量两边以为的「同一刻」真差多少（client/tests/net_side.gd，docs/SIDE.md）。
# 先起服务器（同 tools/net_e2e.sh）。用法：GODOT=/path/to/godot bash tools/net_side.sh [--server=http://127.0.0.1:7350]
#   RENDER="--rendering-driver opengl3 --resolution 1170x540" 真画出来，再带 --shots=<目录> 存图
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
CLIENT="${CLIENT_DIR:-client}"
OUT="${OUT:-$(mktemp -d /tmp/tongsui-side.XXXX)}"
mkdir -p "$OUT"
run="$(date +%s)$RANDOM"
rm -f "$OUT/code"
for who in qing mei; do
  [ $who = mei ] && sleep 2.7  # 两台机器的钟本来就差着
  # shellcheck disable=SC2086
  XDG_DATA_HOME="$OUT/$who-home" timeout "${LIMIT:-170}" "$GODOT" ${RENDER:---headless} --path "$CLIENT" res://tests/net_side.tscn -- \
    --device="side-$who-$run" --bot="$who" --codefile="$OUT/code" --trace="$OUT/$who.ndjson" --until=0 --think=0.3 "$@" >"$OUT/$who.log" 2>&1 &
done
wait
grep -hE "^\[|SCRIPT ERROR" "$OUT/qing.log" "$OUT/mei.log" | tail -30
node tools/net_side_check.mjs "$OUT/qing.ndjson" "$OUT/mei.ndjson"
