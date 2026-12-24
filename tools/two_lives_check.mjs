// 两个人联机过一辈子的两份记录（client/tests/two_lives.gd 写的），对一遍：
//   1. 看到的是不是同一件事：每一条长卷、每一天早上的快照、同一跳的 WORLD，两边一样不一样
//   2. 干等：各自在等 TA 的时候一共多久、最长一回多久、是为了什么等
//   3. 按不着的按钮、报错的那几句、卡死
// 用法：node tools/two_lives_check.mjs <青.ndjson> <梅.ndjson> [--json]
import { readFileSync } from "node:fs";

const [a, b] = process.argv.slice(2, 4).map((f) => readFileSync(f, "utf8").trim().split("\n").map((l) => JSON.parse(l)));
const sides = { 青: a, 梅: b };
const bad = [];
const note = [];

/** 这一边断着线、退出去的那几截：[从, 到]（自己的钟）。那会儿的 LOG、WORLD 收不到，不算对不上 */
const sorted = (o) => (o && typeof o === "object" && !Array.isArray(o) ? Object.fromEntries(Object.keys(o).sort().map((k) => [k, sorted(o[k])])) : Array.isArray(o) ? o.map(sorted) : o);
const key = (o) => JSON.stringify(sorted(o));

// ---- 长卷 ----
const logs = (rows) => {
  const m = new Map();
  for (const r of rows) if (r.k === "log") {
    const k = key(r.e);
    m.set(k, (m.get(k) || 0) + 1);
  }
  return m;
};
const faulty = [a, b].map((rows) => rows.some((r) => r.k === "fault" || r.k === "conn"));
const la = logs(a), lb = logs(b);
let same = 0;
// 瞒着 TA 的那几件（server/src/secret.ts）本来就两样：当事人看到事，对门同一天只看到一句「有件事没跟你说」（kind hush）
const hushAt = (m) => new Set([...m.keys()].map((k) => JSON.parse(k)).filter((e) => e.kind === "hush").map((e) => e.turn));
const [ha, hb] = [hushAt(la), hushAt(lb)];
const secret = (k, mine, theirs) => { const e = JSON.parse(k); return e.kind === "hush" ? !theirs.has(e.turn) : e.kind === "solo" && theirs.has(e.turn) && !mine.has(e.turn); };
let kept = 0;
for (const [k, n] of la) if (lb.get(k) === n) same++; else if (secret(k, ha, hb)) kept++; else bad.push([faulty[1], `长卷只有青看到（青 ${n} 回，梅 ${lb.get(k) || 0} 回）：${k.slice(0, 240)}`]);
for (const [k, n] of lb) if (!la.has(k) && !secret(k, hb, ha)) bad.push([faulty[0], `长卷只有梅看到（${n} 回）：${k.slice(0, 240)}`]);

// ---- 快照：同一天早上两边手里的两个人 ----
// 房间关过又开的，跳数从头数：连第几天一起对，不然会拿两个房间的头一跳去比
const snaps = (rows) => new Map(rows.filter((r) => r.k === "snap").map((r) => [`${r.life}/${r.phase}/${r.turn}/${r.tick}`, r]));
const sa = snaps(a), sb = snaps(b);
let snapSame = 0;
for (const [k, r] of sa) {
  const o = sb.get(k);
  if (!o) continue;
  const pick = (x) => key({ p: x.persons, b: x.bond, m: x.memories, a: x.abode, t: x.total, e: x.ending, l: x.log });
  if (pick(r) === pick(o)) snapSame++;
  else bad.push([false, `快照对不上（${k}）：\n    青 ${pick(r).slice(0, 400)}\n    梅 ${pick(o).slice(0, 400)}`]);
}

// ---- WORLD：同一跳 ----
const worlds = (rows) => new Map(rows.filter((r) => r.k === "w").map((r) => [`${r.turn}/${r.tick}`, r.h]));
const wa = worlds(a), wb = worlds(b);
let worldSame = 0, worldDiff = 0;
for (const [t, h] of wa) if (wb.has(t)) { if (wb.get(t) === h) worldSame++; else worldDiff++; }
// 同一天里关过又开的，同一个跳数还可能不是同一刻：出过岔子的只报数
if (worldDiff) bad.push([faulty[0] || faulty[1], `WORLD 同一跳对不上：${worldDiff} 回（对得上 ${worldSame} 回）`]);

console.log(`长卷 ${same} 条两边一样${kept ? `，${kept} 条是瞒着对方的` : ""}；快照 ${snapSame} 份一样；WORLD ${worldSame} 回一样`);

// ---- 干等 ----
for (const [who, rows] of Object.entries(sides)) {
  const spent = {};
  const end = rows.filter((r) => r.k === "end");
  for (const e of end) for (const [k, v] of Object.entries(e.spent || {})) spent[k] = (spent[k] || 0) + v;
  const all = Object.values(spent).reduce((x, y) => x + y, 0) || 1;
  const waits = rows.filter((r) => r.k === "waited").sort((x, y) => y.secs - x.secs);
  console.log(`${who}：${Object.entries(spent).sort((x, y) => y[1] - x[1]).map(([k, v]) => `${k} ${v.toFixed(0)}s（${Math.round((v / all) * 100)}%）`).join("，")}`);
  if (waits.length) console.log(`   最长的几回等：${waits.slice(0, 6).map((w) => `第${w.turn}天 ${w.what} ${w.secs}s`).join("；")}`);
  const off = rows.filter((r) => r.k === "press" && r.off);
  if (off.length) bad.push([false, `${who}：按钮在屏幕外头 ${off.length} 回：${[...new Set(off.map((r) => r.text))].slice(0, 5).join(" ／ ")}`]);
  for (const r of rows.filter((r) => r.k === "stuck")) bad.push([false, `${who}：卡死 ${key(r).slice(0, 600)}`]);
  for (const r of rows.filter((r) => r.k === "leak")) bad.push([false, `${who}：${r.text}`]);
  const said = {};
  for (const r of rows.filter((r) => r.k === "failed")) said[r.text] = (said[r.text] || 0) + 1;
  for (const [t, n] of Object.entries(said)) note.push(`${who} 看到「${t}」${n} 回`);
  if (!end.length || !end[end.length - 1].ok) bad.push([false, `${who} 没走到头：${end.length ? end[end.length - 1].why : "进程没了"}`]);
}
for (const n of note) console.log("  · " + n);
const hard = bad.filter((x) => !x[0]);
for (const [soft, t] of bad.slice(0, 40)) console.log(`${soft ? "  ?" : "  ✗"} ${t}`);
console.log(hard.length ? `✗ ${hard.length} 处对不上` : "✓ 两边看到的是同一辈子");
process.exit(hard.length ? 1 : 0);
