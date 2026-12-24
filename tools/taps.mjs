#!/usr/bin/env node
// 数按了多少下：一天、一年、一辈子各按几下，里头几下是在拿主意、几下是没有取舍的重复。
// 过日子的是 tools/playthrough.mjs 里「认真的人」（两个座位都是），走真房间、发真消息，照着消息数。
//
// 用法：npm run server:build && node tools/taps.mjs [几世，默认 4] [--seed=1] [--json=out.json] [--auto=0|1|2]
//   --auto=0  全程自己来：一回一回地按（12-24 以前客户端的默认按法）
//   --auto=1  定了心思就让日子自己走，碰上事才动手（docs/FOCUS.md）
//   --auto=2  同上，一天里头自己插手一段
import { spawn } from "node:child_process";
import { cpus, tmpdir } from "node:os";
import { join } from "node:path";
import { readFileSync, writeFileSync, rmSync } from "node:fs";
import { fileURLToPath } from "node:url";

const args = process.argv.slice(2);
const LIVES = Number(args.find((a) => /^\d+$/.test(a)) || 4);
const opt = (k, d) => (args.find((a) => a.startsWith(`--${k}=`)) || `--${k}=${d}`).slice(k.length + 3);
const SEED = Number(opt("seed", 1)), AUTO = opt("auto", "0"), OUT = opt("json", "");
const script = fileURLToPath(new URL("./playthrough.mjs", import.meta.url));

/** 按的每一下归哪一类。think：换一个选法结果就不一样；chore：不按不行、按了也没得选 */
export const KINDS = {
  gate: ["关口选路", "think"], event: ["事情里选一样", "think"], pick: ["定心思、挑习惯", "think"], do: ["挑一件事做", "think"], pass: ["这一段歇着", "think"],
  again: ["同一件事再按一回", "chore"], duty: ["去上学、上班", "chore"], sleep: ["睡觉", "chore"], quick: ["吃饭", "chore"],
  mine: ["把这一段要回来", "think"], join: ["岔口上过去找 TA", "think"], hold: ["牵上 TA、松手", "think"],
  walk: ["推着人走一截", "chore"], exit: ["出门、换图", "chore"], close: ["合上结果卡", "chore"], day: ["翻过收工页", "chore"],
};

function run(seed) {
  const file = join(tmpdir(), `taps-${process.pid}-${seed}.json`);
  return new Promise((ok, fail) => {
    const env = { ...process.env, TAPS: "1", ONCE: AUTO === "1" ? "" : "1", AUTO: AUTO === "0" ? "" : AUTO };
    const p = spawn(process.execPath, [script, "1", `--seed=${seed}`, `--json=${file}`, "--quiet"], { env, stdio: ["ignore", "ignore", "inherit"] });
    p.on("exit", (code) => {
      if (code) return fail(new Error(`seed ${seed} 退出码 ${code}`));
      const rep = JSON.parse(readFileSync(file, "utf8"))[0];
      rmSync(file);
      ok(rep);
    });
  });
}

const seeds = Array.from({ length: LIVES }, (_, i) => SEED + i), reps = [];
await Promise.all(Array.from({ length: Math.min(LIVES, cpus().length) }, async () => {
  while (seeds.length) reps.push(await run(seeds.shift()));
}));

const AGES = [["童年 3~11", 0, 36], ["少年 12~17", 36, 48], ["青年 18~29", 48, 60], ["中年 30~59", 60, 70], ["老年 60~", 70, 999]];
const sum = (o, side) => Object.entries(o).reduce((n, [k, v]) => n + (!side || KINDS[k][1] === side ? v : 0), 0);
const total = {}, stage = AGES.map(() => ({ days: 0, all: 0, think: 0, max: 0 }));
let people = 0, days = 0, years = 0, minutes = 0;
for (const r of reps) {
  minutes += r.ticks / 600;
  for (const role of ["qing", "mei"]) {
    people++;
    years += r.end.died[role] - 3;
    for (const d of r.days) {
      const t = d.taps[role];
      if (!sum(t)) continue;
      days++;
      for (const k in t) total[k] = (total[k] || 0) + t[k];
      const st = stage[AGES.findIndex(([, a, b]) => d.turn >= a && d.turn < b)];
      st.days++; st.all += sum(t); st.think += sum(t, "think"); st.max = Math.max(st.max, sum(t));
    }
  }
}
const all = sum(total), think = sum(total, "think"), f1 = (x) => x.toFixed(1);
const out = { auto: AUTO, together: reps.reduce((n, r) => n + r.together, 0) / reps.length, gates: reps.flatMap((r) => r.gates.flatMap((g) => [g.qing, g.mei])).filter((x) => x !== null).reduce((a, x, _, l) => a + x / l.length, 0), lives: reps.length, life: all / people, day: all / days, year: all / years, think: think / people, chore: (all - think) / people, minutes: minutes / reps.length, kinds: Object.fromEntries(Object.entries(total).map(([k, v]) => [k, v / people])), stages: stage.map((s, i) => ({ name: AGES[i][0], day: s.all / s.days, think: s.think / s.days, max: s.max })) };
console.log(`${reps.length} 世、${people} 个人，每人平均（--auto=${AUTO}）`);
console.log(`  一辈子 ${Math.round(out.life)} 下，一天 ${f1(out.day)} 下，一年 ${f1(out.year)} 下；现实 ${Math.round(out.minutes)} 分钟`);
console.log(`  拿主意的 ${Math.round(out.think)} 下（${Math.round(100 * think / all)}%），没得选的 ${Math.round(out.chore)} 下；平均 ${f1(out.minutes * 60 / out.think)} 秒拿一回主意`);
console.log(`  搭伴一世 ${Math.round(out.together)} 回；关口上平均 ${f1(out.gates)} 分；服务器回错 ${JSON.stringify(reps.map((r) => r.errors).filter((e) => Object.keys(e).length))}，卡住 ${reps.reduce((n, r) => n + r.stalls.length, 0)} 回`);
console.log(`  一天的现实时间：${[["free", "走路、站着"], ["play", "看这一段过去"], ["event", "眼前摆着事"], ["card", "看结果"]].map(([k, n]) => `${n} ${f1(reps.reduce((x, r) => x + (r.time[k] || 0) / r.days.length, 0) / reps.length)} 秒`).join("、")}`);
for (const [k, [name, side]] of Object.entries(KINDS)) if (total[k]) console.log(`    ${side === "think" ? "主意" : "重复"}  ${name.padEnd(9, "　")} ${Math.round(total[k] / people)}`);
for (const s of out.stages) console.log(`  ${s.name}：一天 ${f1(s.day)} 下，其中主意 ${f1(s.think)}，最多的一天 ${s.max}`);
if (OUT) writeFileSync(OUT, JSON.stringify(out, null, 1));
