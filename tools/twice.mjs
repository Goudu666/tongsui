#!/usr/bin/env node
// 连着走两世，数一数第二世有几处真的和头一世不一样（docs/DUET.md 第十一节「第二世不重样」）。
// 走的是通关机器人（tools/playthrough.mjs，日子自己过），第二世是「再来一世」投的胎，带着头一世的小传。
//
// 用法：npm run server:build && node tools/twice.mjs [--seeds=3,5] [--keep=目录]      存档留在 --keep 里（默认 /tmp/twice）
//       node tools/twice.mjs --read=目录                                               不重走，读上回留下的
import { spawn } from "node:child_process";
import { existsSync, mkdirSync, readFileSync } from "node:fs";
import { fileURLToPath } from "node:url";

const arg = (k, d) => (process.argv.find((a) => a.startsWith(`--${k}=`)) || `--${k}=${d}`).slice(k.length + 3);
const READ = arg("read", ""), DIR = READ || arg("keep", "/tmp/twice");
const SEEDS = arg("seeds", "3,5").split(",").map(Number);
const C = JSON.parse(readFileSync(new URL("../client/data/content.json", import.meta.url), "utf8"));
const at = (seed, n) => `${DIR}/${seed}-${n}.json`;
mkdirSync(DIR, { recursive: true });

const walk = (args) => new Promise((ok, no) => {
  const p = spawn(process.execPath, [fileURLToPath(new URL("playthrough.mjs", import.meta.url)), "1", "--quiet", ...args], { env: { ...process.env, AUTO: "1" }, stdio: ["ignore", "ignore", "inherit"] });
  p.on("exit", (code) => (code ? no(new Error(`没走通：${args.join(" ")}`)) : ok()));
});
async function pair(seed) {
  await walk([`--seed=${seed}`, `--life=${at(seed, 1)}`]);
  await walk([`--seed=${seed + 1000}`, `--from=${at(seed, 1)}`, `--life=${at(seed, 2)}`]);
}
if (!READ) await Promise.all(SEEDS.map(pair));

const ev = new Map(C.events.concat(C.story.events).map((e) => [e.id, e]));
const NAME = { note: "传纸条", bike: "骑车过桥", torch: "认座位", hands: "头一回牵手", rain: "共一把伞", ward: "后半夜", stairs: "下楼", alibi: "串供" };
const zh = (r) => (r === "qing" ? "小满" : "阿蘅");
/** 一世里两个人一起动手的那几回：键是哪一场（串供按哪一件事分） */
function scenes(s) {
  const m = new Map();
  for (const e of s.log) if (e.duo) m.set(e.duo.scene === "alibi" ? e.events.qing : e.duo.scene, { ...e.duo, title: e.duo.scene === "alibi" ? "串供·" + ev.get(e.events.qing).title : NAME[e.duo.scene], age: e.age });
  return m;
}
/** 商量、一人半句、猜拳、一二三演过哪几件 */
const shared = (s, by) => new Set(s.log.filter((e) => e.kind === "mirror" && by(ev.get(e.events.qing) || {})).map((e) => e.events.qing));

/** 第二世才有的那几种收场（content/duo.yaml 每场 outs 的头一段）：走成了，不光是遇上 */
const FORK = { note: "same", bike: "hop", hands: "dark", torch: "guide", rain: "patch", ward: "owed", stairs: "swap" };
const KINDS = [["商量着来", (e) => e.talk === "agree"], ["一人半句", (e) => e.talk === "half"], ["猜拳", (e) => e.talk === "fist"], ["一二三", (e) => e.tandem], ["别的默契事", (e) => !e.talk && !e.tandem && !e.duo && !e.chapter]];
/** 一个人碰上的老事 */
const alone = (s, r) => new Set(s.log.filter((e) => e.kind === "solo" && e.events[r] && !(ev.get(e.events[r]) || {}).chapter).map((e) => e.events[r]));

const sum = { both: 0, swap: 0, fork: 0, took: 0, asks: 0, again: 0 }, kinds = {};
const count = (name, p, q) => {
  const k = (kinds[name] = kinds[name] || { n: 0, same: 0 }), same = [...q].filter((x) => p.has(x)).length;
  k.n += q.size; k.same += same;
  return `${name} ${p.size} → ${q.size} 件，见过的 ${same}`;
};
for (const seed of SEEDS) {
  if (!existsSync(at(seed, 2))) continue;
  const [a, b] = [1, 2].map((n) => JSON.parse(readFileSync(at(seed, n), "utf8")));
  const A = scenes(a), B = scenes(b);
  console.log(`\n=== 种子 ${seed}：头一世 ${A.size} 场，第二世 ${B.size} 场`);
  for (const [k, y] of B) {
    const x = A.get(k), was = x && x.keep && x.keep.rows ? x.keep.rows.map((r) => r.id) : null, now = y.keep && y.keep.rows ? y.keep.rows.map((r) => r.id) : null;
    const say = [];
    if (x) {
      sum.both++;
      if (x.lead !== y.lead) sum.swap++;
      say.push(x.lead !== y.lead ? `换手 ${zh(x.lead)}→${zh(y.lead)}` : `还是${zh(y.lead)}先`);
      if (was) { const same = now.filter((q) => was.includes(q)).length; sum.asks += now.length; sum.again += same; say.push(`题 ${was.join("/")} → ${now.join("/")}，重了 ${same} 道`); }
    } else say.push("头一世没演过");
    if (y.again) sum.fork++;
    if (FORK[y.scene] === y.out) { sum.took++; say.push("走成了第二世才有的那种"); }
    console.log(`  ${String(y.age).padStart(2)} 岁 ${y.title}：${x ? x.out + " → " : ""}${y.out}；${say.join("；")}`);
  }
  console.log("  " + KINDS.map(([name, by]) => count(name, shared(a, by), shared(b, by))).concat(["qing", "mei"].map((r) => count(`${zh(r)}自己的事`, alone(a, r), alone(b, r)))).join("；"));
  const page = a.legacy.past[a.legacy.past.length - 1];
  console.log(`  带过去的：外号 ${JSON.stringify(page.nick || null)}；画 ${Object.keys(page.back || {}).length} 张，又贴出去 ${b.log.filter((e) => e.back && e.back.past).length} 张；小传这一页 ${JSON.stringify(page).length} 字节`);
}
console.log(`\n两世都演过的 ${sum.both} 场：换手 ${sum.swap}，规矩多一处不一样 ${sum.fork}，走成第二世才有的收场 ${sum.took}；串供 ${sum.asks} 道题里重了 ${sum.again} 道`);
console.log(Object.entries(kinds).map(([k, v]) => `${k} ${v.n} 件里见过的 ${v.same}`).join("；"));
