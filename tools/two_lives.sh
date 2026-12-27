#!/usr/bin/env bash
# 两个人联机过一辈子：两个真客户端（真界面，无头）连真 Nakama，从大厅开线一直过到结局，再把两边的记录对一遍。
# 做法见 client/tests/two_lives.gd，怎么看结果见 docs/TECH.md「两个人过一辈子」。
#
# 服务器要开调试快进，不然一辈子要一个多钟头：
#   nakama … --runtime.env TONGSUI_DEBUG=1 --runtime.env TONGSUI_SPEED=5
# 用法：GODOT=/path/to/godot bash tools/two_lives.sh [--until=20] [--think=6] [--seed=3]
#   只给一边的参数写在环境变量里：QING="--faults=idle:60@5" MEI="--faults=drop@3,sleep:20@9,lobby:15@14"
#   某一边写了 quit@N：那个进程真的退出，过 AWAY 秒（默认 20）再开一回接着过
set -uo pipefail
cd "$(dirname "$0")/.."
GODOT="${GODOT:-godot}"
CLIENT="${CLIENT_DIR:-client}"
OUT="${OUT:-$(mktemp -d /tmp/tongsui-two.XXXX)}"
mkdir -p "$OUT"
run="${RUN:-$(date +%s)$RANDOM}"  # 写死 RUN 和 OUT，再带 --resume，就是同两个人接着上回那条线
code="$OUT/code"
rm -f "$code"
# 接着上回那条线走：上回的记录挪开，不然两趟的同一跳会拿来互相比，报出假的「对不上」
for who in qing mei; do [ -f "$OUT/$who.ndjson" ] && mv -f "$OUT/$who.ndjson" "$OUT/$who.last.ndjson"; done

side() {
  local who="$1" extra="$2" more=""
  shift 2
  local n=0 rc
  while :; do
    # shellcheck disable=SC2086
    XDG_DATA_HOME="$OUT/$who-home" "$GODOT" ${RENDER:---headless} --path "$CLIENT" res://tests/two_lives.tscn -- \
      --device="two-$who-$run" --bot="$who" --codefile="$code" --trace="$OUT/$who.ndjson" "$@" $extra $more >"$OUT/$who.$n.log" 2>&1
    rc=$?
    [ $rc -eq 7 ] || return $rc
    sleep "${AWAY:-20}"
    n=$((n + 1))
    more="--resume"
    extra="${extra/quit@+([a-z0-9])/}"  # 出过的那一回划掉，后头还写着的下回再出
  done
}
shopt -s extglob

side qing "${QING:-}" "$@" & q=$!
side mei "${MEI:-}" "$@" & m=$!
rc=0
wait $q || rc=1
wait $m || rc=1
grep -hE "FAIL|PASS|出岔子|屏幕外头" "$OUT"/*.log || true
if grep -hE "SCRIPT ERROR|SHADER ERROR" -A3 "$OUT"/*.log | sort | uniq -c | sort -rn | head -20 | grep .; then rc=1; fi
node tools/two_lives_check.mjs "$OUT/qing.ndjson" "$OUT/mei.ndjson" || rc=1
echo "记录在 $OUT"
exit $rc
