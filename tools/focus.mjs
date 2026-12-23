#!/usr/bin/env node
// 比心思：两个人一辈子都定同一样，各跑几世，看有没有哪一样独大（docs/FOCUS.md「量出来的」）。
// 「一回一回按」那一行是全程自己来的认真的人（tools/playthrough.mjs），拿来当尺子：照着过不该比自己来还强。
//
// 用法：npm run server:build && node tools/focus.mjs [每样几世，默认 2] [--only=study,free] [--seed=1]
import { spawn } from "node:child_process";
import { cpus, tmpdir } from "node:os";
import { join } from "node:path";
import { readFileSync, rmSync } from "node:fs";
import { fileURLToPath } from "node:url";
import { C } from "../server/test/harness.mjs";

const args = process.argv.slice(2);
const LIVES = Number(args.find((a) => /^\d+$/.test(a)) || 2);
const opt = (k, d) => (args.find((a) => a.startsWith(`--${k}=`)) || `--${k}=${d}`).slice(k.length + 3);
const ONLY = opt("only", "") ? opt("only", "").split(",") : ["manual", "mix", ...C.focus.list.map((f) => f.id)];
const script = fileURLToPath(new URL("./playthrough.mjs", import.meta.url));

const jobs = ONLY.flatMap((id) => Array.from({ length: LIVES }, (_, i) => ({ id, seed: Number(opt("seed", 1)) + i })));
const got = {};
await Promise.all(Array.from({ length: cpus().length }, async () => {
  while (jobs.length) {
    const { id, seed } = jobs.shift(), file = join(tmpdir(), `focus-${process.pid}-${id}-${seed}.json`);
    const env = { ...process.env, ONCE: id === "manual" ? "1" : "", AUTO: id === "manual" ? "" : "1", FOCUS: id === "manual" || id === "mix" ? "" : id };
    await new Promise((ok) => spawn(process.execPath, [script, "1", `--seed=${seed}`, `--json=${file}`, "--quiet"], { env, stdio: ["ignore", "ignore", "inherit"] }).on("exit", ok));
    (got[id] ||= []).push(JSON.parse(readFileSync(file, "utf8"))[0]);
    rmSync(file);
  }
}));

const avg = (l) => (l.length ? l.reduce((a, b) => a + b, 0) / l.length : 0);
const name = (id) => (id === "manual" ? "一回一回按" : id === "mix" ? "看着关口挑" : C.focus.list.find((f) => f.id === id).name.all);
for (const [turn, label] of [[48, "十八岁"], [60, "三十岁"], [70, "六十岁"]]) {
  console.log(`\n${label}：            心智  体魄  魅力  三项和   积蓄   亲近  本事`);
  for (const id of ONLY) {
    const m = got[id].flatMap((r) => Object.values(r.marks[turn] || {})), f = (k, x = 10) => avg(m.map((p) => p[k])) * x;
    console.log(`  ${name(id).padEnd(8, "　")} ${[f("mind"), f("body"), f("charm"), f("mind") + f("body") + f("charm")].map((x) => String(Math.round(x)).padStart(5)).join(" ")} ${String(Math.round(f("money", 1))).padStart(8)} ${String(Math.round(f("close", 1))).padStart(6)} ${f("skills", 1).toFixed(1).padStart(5)}`);
  }
}
console.log("\n一世：            关口平均分  搭伴  各自的事  两个人的事  现实分钟  活到");
for (const id of ONLY) {
  const l = got[id];
  console.log(`  ${name(id).padEnd(8, "　")} ${avg(l.flatMap((r) => r.gates.flatMap((g) => [g.qing, g.mei])).filter((x) => x !== null)).toFixed(1).padStart(8)} ${String(Math.round(avg(l.map((r) => r.together)))).padStart(8)} ${String(Math.round(avg(l.map((r) => r.events.solo)))).padStart(8)} ${String(Math.round(avg(l.map((r) => r.events.mirror)))).padStart(8)} ${String(Math.round(avg(l.map((r) => r.ticks / 600)))).padStart(10)} ${String(Math.round(avg(l.flatMap((r) => Object.values(r.end.died))))).padStart(8)}`);
}
