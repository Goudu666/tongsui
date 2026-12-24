// 对 tools/net_side.sh 两边的记录：两台机器以为的「同一刻」真差多少毫秒（同一台机器上跑，墙上的钟是同一个），流星那一句路上走了多久。
import { readFileSync } from "node:fs";

const [q, m] = process.argv.slice(2).map((f) => readFileSync(f, "utf8").trim().split("\n").map((l) => JSON.parse(l)));
const of = (list, k) => list.filter((x) => x.k === k);
const mid = (a) => [...a].sort((x, y) => x - y)[Math.floor(a.length / 2)];
const ended = [q, m].map((l) => of(l, "end").at(-1));
let bad = ended.some((e) => !e || !e.ok);
if (of(q, "side_now").length && of(m, "side_now").length) {
  // 各自「共同的钟减墙上的钟」：两边一样就是对准了
  const line = (l) => of(l, "side_now").map((x) => [x.wall, (x.now - x.wall) * 1000]);
  const a = line(q), b = line(m);
  let j = 0;
  const gaps = a.map(([w, v]) => { while (j + 1 < b.length && b[j + 1][0] <= w) j++; return v - b[j][1]; });
  const worst = Math.max(...gaps.map(Math.abs));
  console.log(`两边的「同一刻」差：中位 ${mid(gaps).toFixed(1)} 毫秒，最多 ${worst.toFixed(1)} 毫秒（${gaps.length} 帧）`);
  if (worst > 40) bad = true;
}
const lag = [...of(q, "side_lag"), ...of(m, "side_lag")].map((x) => x.ms);
if (lag.length) console.log(`甩出去到 TA 那边听见：中位 ${mid(lag).toFixed(0)} 毫秒，最多 ${Math.max(...lag).toFixed(0)} 毫秒（${lag.length} 颗）`);
const [ka, kb] = [q, m].map((l) => of(l, "side_kite")[0]);
if (!ka || !kb || JSON.stringify(ka.stars) !== JSON.stringify(kb.stars) || Math.abs(ka.at - kb.at) > 0.001) { console.log("✗ 两边的天不一样", ka, kb); bad = true; }
console.log(bad ? "✗ 拼一片天没走完" : "✓ 拼一片天：两个真客户端从上楼顶走到各拿半张，两边的星在同一处、风筝同一刻起来");
process.exit(bad ? 1 : 0);
