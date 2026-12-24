#!/usr/bin/env node
// 两个人有多少时候在一起：跑几世通关机器人（playthrough.mjs，走真房间），数每个人碰上的事里，另一个人在里头做什么。
//
//   两个人的   事情本来就是两个人的（默契事、要动手的、一起过的关口）
//   插了手的   事情是一个人的，另一个人看见了、伸了手（aside.ts）
//   干看着     事情是一个人的，另一个人只能等他选完
//
// 用法：npm run server:build && node tools/together.mjs [几世，默认 8] [--seed=1]
// 改前改后用同样的种子和世数比。机器人的手速是估的（playthrough.mjs 的 THINK），占几成比现实分钟可信。
import { spawn } from "node:child_process";
import { mkdtempSync, readFileSync } from "node:fs";
import { cpus, tmpdir } from "node:os";
import { join } from "node:path";

const args = process.argv.slice(2);
const N = Number(args.find((a) => /^\d+$/.test(a)) || 8);
const SEED = Number((args.find((a) => a.startsWith("--seed=")) || "--seed=1").slice(7));
const dir = mkdtempSync(join(tmpdir(), "together-"));
const pass = args.filter((a) => a.startsWith("--") && !a.startsWith("--seed="));

const runOne = (seed) => new Promise((ok, no) => {
  const out = join(dir, seed + ".json");
  const p = spawn(process.execPath, [new URL("./playthrough.mjs", import.meta.url).pathname, "1", "--quiet", "--seed=" + seed, "--json=" + out, ...pass], { stdio: ["ignore", "ignore", "inherit"] });
  p.on("exit", (code) => (code ? no(new Error("seed " + seed + " 退出码 " + code)) : ok(JSON.parse(readFileSync(out, "utf8"))[0])));
});

const seeds = Array.from({ length: N }, (_, i) => SEED + i);
const lives = [];
await Promise.all(Array.from({ length: Math.min(N, Math.max(1, cpus().length)) }, async () => { while (seeds.length) lives.push(await runOne(seeds.shift())); }));
lives.sort((a, b) => a.seed - b.seed);

/** 一件事对没轮到的那个人来说是什么 */
const share = (b) => (b.roles.length === 2 ? "both" : b.hand ? "hand" : "watch");
const STAGES = [["头一个钟头", (b) => b.at < 3600], ["3–12 岁", (b) => b.age < 12], ["12–18 岁", (b) => b.age >= 12 && b.age < 18], ["18–30 岁", (b) => b.age >= 18 && b.age < 30], ["30–60 岁", (b) => b.age >= 30 && b.age < 60], ["60 岁以后", (b) => b.age >= 60], ["一辈子", () => true]];
const pct = (a, b) => (b ? Math.round((100 * a) / b) + "%" : "—");
console.log(`${N} 世（种子 ${SEED}–${SEED + N - 1}）。只数两个人都活着的日子；一个人碰上的事 = 两个人的 + 自己的`);
console.log("段落\t一个人碰上几件\t两个人的\t插了手的\t一起经历的合计\t干看着的现实秒\t两个人的现实秒");
for (const [name, test] of STAGES) {
  let both = 0, hand = 0, watch = 0, tw = 0, tb = 0;
  for (const L of lives) for (const b of L.beats) {
    if (b.alive < 2 || !test(b)) continue;
    const k = share(b);
    // 按人头数：两个人的那件，两个人各碰上一回；一个人的那件只算他碰上一回
    if (k === "both") { both += 2; tb += b.sec; } else if (k === "hand") { hand += 1; tb += b.sec; } else { watch += 1; tw += b.sec; }
  }
  const all = both + hand + watch;
  console.log([name, (all / 2 / N).toFixed(1), pct(both, all), pct(hand, all), pct(both + hand, all), Math.round(tw / N), Math.round(tb / N)].join("\t"));
}
const first = lives.map((L) => L.beats.filter((b) => b.at < 3600 && b.alive === 2));
const uniq = (f) => (first.reduce((n, l) => n + l.filter(f).length, 0) / N).toFixed(1);
console.log(`头一个钟头：过到 ${lives.map((L) => L.firstHour && L.firstHour.age).join("、")}；两个人的事 ${uniq((b) => share(b) === "both")} 件，插了手的 ${uniq((b) => share(b) === "hand")} 件，其中要动手或者较劲的 ${uniq((b) => b.play)} 件`);
console.log(`一世平均现实 ${Math.round(lives.reduce((n, L) => n + L.ticks / 600, 0) / N)} 分钟；卡住 ${lives.reduce((n, L) => n + L.stalls.length, 0)} 回；服务器回错 ${lives.reduce((n, L) => n + Object.values(L.errors).reduce((a, b) => a + b, 0), 0)} 回`);
const st = lives.reduce((o, L) => { for (const k in L.stroll) o[k] = (o[k] || 0) + L.stroll[k]; return o; }, {});
console.log(`两个人都活着的时间里：在同一张图上 ${pct(st.same, st.t)}（挨着 ${pct(st.near, st.t)}）；一个人在走路 ${pct(st.solo, st.t)}（两个人平均），两个人一块儿走 ${pct(st.duo, st.t)}`);
