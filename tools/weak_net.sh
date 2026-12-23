#!/usr/bin/env bash
# 信号不好也要连得回来：一条会使坏的网线（flaky_proxy.mjs）夹在客户端和 Nakama 中间，一种坏法来一遍（client/tests/weak_net.gd）。
# 先起服务器：npm run server:build && docker compose -f deploy/docker-compose.yml up -d
# 用法：GODOT=/path/to/godot bash tools/weak_net.sh [Nakama 的 host:port，默认 127.0.0.1:7350]
set -euo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
node tools/flaky_proxy.mjs --listen=7360 --to="${1:-127.0.0.1:7350}" --control=7361 &
proxy=$!
trap 'kill $proxy 2>/dev/null || true' EXIT
sleep 0.5
log="$(mktemp)"
rc=0
timeout 118 "$GODOT" --headless --path "${CLIENT_DIR:-client}" res://tests/weak_net.tscn -- --server=http://127.0.0.1:7360 --control=127.0.0.1:7361 --device="weak-$(date +%s)" >"$log" 2>&1 || rc=$?
grep -E '^\[|SCRIPT ERROR' "$log" || true
if [ $rc -ne 0 ] || grep -q "SCRIPT ERROR" "$log"; then echo "✗ 失败，日志：$log"; exit 1; fi
echo "✓ 信号不好也连得回来"
