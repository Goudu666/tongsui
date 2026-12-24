#!/usr/bin/env bash
# 端到端联机测试：真 PostgreSQL + 真 Nakama（加载 server/build/index.js）+ 两个真 Godot 客户端进程。
# 四段，共用一台 Nakama：
#   1. 走一遍玩家会走的路：开人生线 → 对方输配对码加入 → 都进房间 → 重抽 → 确认投胎 → 收到实时世界（client/tests/e2e_online.gd）
#   2. 断网重连：两个人同框各走到一个地方，其中一个中途把 socket 硬断、靠自动重连回来，
#      两边都走到了、互相看到对方停在对的位置（client/tests/net_e2e.gd；本地单跑用 tools/net_e2e.sh）
#   3. 信号不好：中间夹一条会使坏的网线，掉进黑洞、进房没回音、掐断、切后台，一种来一遍，都要自己回到人生里
#      （client/tests/weak_net.gd + tools/flaky_proxy.mjs；本地单跑用 tools/weak_net.sh）
#   4. 一起过完头一天：真界面，只按看得见的按钮，过完把两边的长卷、快照、街上逐条对一遍
#      （client/tests/two_lives.gd；本地用 tools/two_lives.sh 能一直过到结局）
#
#   npm run server:build && bash tools/fetch_addons.sh --no-font   # 先准备好模块和插件
#   bash tools/ci/e2e_online.sh
#
# 需要 docker。镜像：postgres:16-alpine、heroiclabs/nakama:3.41.0、barichello/godot-ci:4.7.2
set -euo pipefail
cd "$(dirname "$0")/../.."
ROOT="$PWD"
GODOT_IMAGE="${GODOT_IMAGE:-barichello/godot-ci:4.7.2}"
NET="tongsui-e2e-$$"
DIR="$(mktemp -d)"
chmod 777 "$DIR"

[[ -f server/build/index.js ]] || { echo "缺 server/build/index.js，先 npm run server:build" >&2; exit 1; }
[[ -d client/addons/com.heroiclabs.nakama ]] || { echo "缺 nakama-godot 插件，先 bash tools/fetch_addons.sh --no-font" >&2; exit 1; }

cleanup() {
  docker rm -f "$NET-host" "$NET-join" "$NET-one" "$NET-two" "$NET-qing" "$NET-mei" "$NET-weak" "$NET-proxy" "$NET-nakama" "$NET-pg" >/dev/null 2>&1 || true
  docker network rm "$NET" >/dev/null 2>&1 || true
}
trap cleanup EXIT

docker network create "$NET" >/dev/null
docker run -d --name "$NET-pg" --network "$NET" -e POSTGRES_DB=nakama -e POSTGRES_PASSWORD=e2e postgres:16-alpine >/dev/null
for _ in $(seq 1 30); do docker exec "$NET-pg" pg_isready -U postgres -d nakama >/dev/null 2>&1 && break; sleep 1; done

docker run -d --name "$NET-nakama" --network "$NET" \
  -v "$ROOT/server/build:/nakama/data/modules:ro" \
  -v "$ROOT/deploy/nakama/local.yml:/nakama/data/local.yml:ro" \
  --entrypoint /bin/sh heroiclabs/nakama:3.41.0 -ecx \
  "/nakama/nakama migrate up --database.address postgres:e2e@$NET-pg:5432/nakama && exec /nakama/nakama --config /nakama/data/local.yml --database.address postgres:e2e@$NET-pg:5432/nakama" >/dev/null
for _ in $(seq 1 60); do docker logs "$NET-nakama" 2>&1 | grep -q "Startup done" && break; sleep 1; done
docker logs "$NET-nakama" 2>&1 | grep -o '同岁 server module loaded[^"]*' || { docker logs "$NET-nakama" | tail -30; exit 1; }

echo "▶ 导入客户端资源"
docker run --rm -v "$ROOT:/w" -w /w "$GODOT_IMAGE" \
  sh -c 'timeout 1500 godot --headless --editor --quit --path client >/dev/null 2>&1; [ $? -ne 124 ]' \
  || { echo "✗ 导入资源 25 分钟没走完"; exit 1; }

# 起两个客户端容器，等它们退出，把各自的日志（只留测试自己打的行和报错）打出来；有一个退出码非零就算失败
#   run_pair <段名> <容器甲> <甲的 godot 参数> <容器乙> <乙的 godot 参数>
run_pair() {
  local what="$1" a="$2" a_args="$3" b="$4" b_args="$5" status=0 who args code
  echo "▶ $what"
  for who in "$a" "$b"; do
    if [[ "$who" == "$a" ]]; then args="$a_args"; else args="$b_args"; fi
    docker run -d --name "$NET-$who" --network "$NET" -v "$ROOT:/w" -v "$DIR:/e2e" -w /w "$GODOT_IMAGE" \
      sh -c "timeout ${LIMIT:-120} godot --headless --path client $args --server=http://$NET-nakama:7350" >/dev/null
  done
  for who in "$a" "$b"; do
    code="$(docker wait "$NET-$who")"
    echo "── 客户端 $who（退出码 $code）"
    docker logs "$NET-$who" 2>&1 | grep -E '^\[|SCRIPT ERROR|ERROR' | grep -v fontconfig || true
    [[ "$code" == 0 ]] || status=1
    # 脚本或着色器报错时 Godot 照常跑、退出码还是 0：日志里有就算失败（着色器编不过，用它的东西在真机上是白模）
    if docker logs "$NET-$who" 2>&1 | grep -E 'SCRIPT ERROR|SHADER ERROR' >/dev/null; then echo "   日志里有 SCRIPT ERROR / SHADER ERROR"; status=1; fi
  done
  if [[ $status -ne 0 ]]; then
    echo "── Nakama 日志"
    docker logs "$NET-nakama" 2>&1 | tail -40
    echo "✗ $what：失败" >&2
    exit 1
  fi
  echo "✓ $what：通过"
}

run_pair "开线 → 配对 → 进房间 → 重抽 → 投胎 → 收到实时世界" \
  host "res://tests/e2e_online.tscn -- --device=e2e-host-$$ --e2e=host --e2e-dir=/e2e" \
  join "res://tests/e2e_online.tscn -- --device=e2e-join-$$ --e2e=join --e2e-dir=/e2e"

run_pair "同框走动 → 一方硬断 socket → 自动重连 → 两边位置对得上" \
  qing "res://tests/net_e2e.tscn -- --device=net-e2e-qing-$$ --bot=qing --codefile=/e2e/net-code" \
  mei  "res://tests/net_e2e.tscn -- --device=net-e2e-mei-$$ --bot=mei --codefile=/e2e/net-code"

LIMIT=300 run_pair "一起过完头一天" \
  one "res://tests/two_lives.tscn -- --device=two-qing-$$ --bot=qing --codefile=/e2e/two-code --trace=/e2e/two-qing.ndjson --until=1 --seed=3" \
  two "res://tests/two_lives.tscn -- --device=two-mei-$$ --bot=mei --codefile=/e2e/two-code --trace=/e2e/two-mei.ndjson --until=1 --seed=3"
node tools/two_lives_check.mjs "$DIR/two-qing.ndjson" "$DIR/two-mei.ndjson"

echo "▶ 信号不好 → 自己连回来"
docker run -d --name "$NET-proxy" --network "$NET" -v "$ROOT/tools:/t:ro" node:22-alpine \
  node /t/flaky_proxy.mjs --bind=0.0.0.0 --listen=7360 --to="$NET-nakama:7350" --control=7361 >/dev/null
sleep 1
docker run -d --name "$NET-weak" --network "$NET" -v "$ROOT:/w" -w /w "$GODOT_IMAGE" \
  sh -c "timeout 130 godot --headless --path client res://tests/weak_net.tscn -- --server=http://$NET-proxy:7360 --control=$NET-proxy:7361 --device=weak-$$-ci" >/dev/null
code="$(docker wait "$NET-weak")"
docker logs "$NET-weak" 2>&1 | grep -E '^\[|SCRIPT ERROR' || true
if [[ "$code" != 0 ]] || docker logs "$NET-weak" 2>&1 | grep -q 'SCRIPT ERROR'; then echo "✗ 信号不好：失败" >&2; exit 1; fi

echo "✓ 端到端联机测试通过"
