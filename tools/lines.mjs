#!/usr/bin/env node
// 重摆关口的线：成长规则改了以后（rules.yaml 的 growth），属性的分布变了，看属性的线得跟着挪，难度才和原来一样。
//
// 做法是「按名次对」：同一批种子、同一批机器人，改之前有百分之几的人够得着这条线，改之后就把线放在同样百分比的人够得着的地方。
// 所以挪的只是数，谁够得着、谁够不着的比例不变（docs/GROWTH.md 5.7）。
//
// 用法：
//   1. 改之前：npm run server:build && cp server/build/index.js /tmp/old.js
//   2. 改 rules.yaml，npm run build
//   3. node tools/balance.mjs --lives 600 --quiet --build /tmp/old.js --raw /tmp/raw_old.json
//      node tools/balance.mjs --lives 600 --quiet --raw /tmp/raw_new.json
//   4. node tools/lines.mjs /tmp/raw_old.json /tmp/raw_new.json [--from 8.0]
//
// 只看属性的线（体魄、心智、魅力、运气），钱和亲近的线不归成长规则管。--from：只列这个数以上的线（十分制，默认 8.0）。
// 打出来的是建议：挪不挪、挪多少，还得过一遍 tools/sprint.mjs 和 npm test（means / legacy / paths 钉着几条比例）。
import { readFileSync } from "node:fs";
import vm from "node:vm";

const args = process.argv.slice(2);
const files = args.filter((a) => !a.startsWith("--") && a.endsWith(".json"));
const fromArg = args.indexOf("--from");
const FROM = fromArg >= 0 ? Number(args[fromArg + 1]) : 8.0;
if (files.length !== 2) { console.error("用法：node tools/lines.mjs <改之前的 raw.json> <改之后的 raw.json> [--from 8.0]"); process.exit(1); }

const code = readFileSync(new URL("../server/build/index.js", import.meta.url), "utf8");
const ctx = vm.createContext({ console, JSON, Math, Date });
vm.runInContext(code, ctx);
const C = vm.runInContext("CONTENT", ctx);
const STATS = ["body", "mind", "charm", "luck"];
const CN = { body: "体魄", mind: "心智", charm: "魅力", luck: "运气" };

const load = (f) => JSON.parse(readFileSync(f, "utf8")).people;
const before = load(files[0]), after = load(files[1]);

/** 这个人到 age 岁那道关时的属性：那天之前最后一个日子收工时的数（关口在那一岁的头一天）。没活到返回 null */
function statsAt(person, age) {
  let last = null;
  for (const t of person.track) { if (t.age >= age) break; last = t; }
  if (!last) return null;
  if (person.died !== null && person.died !== undefined && person.died < age) return null;
  return last;
}
const score = (st, w) => Object.entries(w).reduce((sum, [k, x]) => sum + st[k] * x, 0);
const scoresAt = (people, age, w) => people.map((p) => statsAt(p, age)).filter(Boolean).map((st) => score(st, w)).sort((a, b) => a - b);
/** 够得着 line 的人占几成 */
const reach = (sorted, line) => { let n = 0; for (const v of sorted) if (v >= line) n++; return sorted.length ? n / sorted.length : 0; };
/** 让 share 这么多的人够得着的线 */
const lineFor = (sorted, share) => (sorted.length ? sorted[Math.min(sorted.length - 1, Math.max(0, Math.round(sorted.length * (1 - share))))] : 0);
const pct = (x) => (x * 100).toFixed(1).padStart(5) + "%";
const label = (w) => Object.entries(w).map(([k, x]) => CN[k] + (x === 1 ? "" : "×" + x)).join(" + ");

const rows = [];
for (const ev of C.events.filter((e) => e.kind === "milestone" && typeof e.age === "number")) {
  const lines = [];
  for (const o of ev.options) {
    const w = o.score || ev.score;
    if (typeof o.min === "number" && w && Object.keys(w).every((k) => STATS.includes(k))) lines.push({ what: o.id, w, min: o.min });
  }
  for (const g of ev.grades || []) if (g.min > 0 && ev.score && Object.keys(ev.score).every((k) => STATS.includes(k))) lines.push({ what: "名次「" + g.label + "」", w: ev.score, min: g.min });
  for (const l of lines) {
    if (l.min < FROM) continue;
    const a = scoresAt(before, ev.age, l.w), b = scoresAt(after, ev.age, l.w);
    const share = reach(a, l.min);
    const now = reach(b, l.min);
    // 一个人都够不着的线（或者人人都够得着）名次对不出来：按两边最高（最低）的那个人差多少挪
    const next = share === 0 ? l.min - (a[a.length - 1] - b[b.length - 1]) : share === 1 ? l.min - (a[0] - b[0]) : lineFor(b, share);
    rows.push({ gate: ev.id, age: ev.age, what: l.what, by: label(l.w), min: l.min, share, now, next: Math.round(next * 10) / 10 });
  }
}

console.log(`\n══ 重摆关口的线：${before.length} 个人改之前 / ${after.length} 个人改之后，只列 ${FROM} 以上看属性的线 ══\n`);
console.log("关口          岁  哪条线                        看什么                 线     原来够得着  不挪的话   建议");
for (const r of rows) {
  const moved = Math.abs(r.next - r.min) >= 0.05;
  console.log(
    r.gate.padEnd(12), String(r.age).padStart(3), " " + r.what.padEnd(26 - [...r.what].filter((ch) => ch.charCodeAt(0) > 255).length),
    r.by.padEnd(22 - [...r.by].filter((ch) => ch.charCodeAt(0) > 255).length), r.min.toFixed(1).padStart(4), "  " + pct(r.share), "   " + pct(r.now), "   " + (moved ? r.next.toFixed(1) + (r.next < r.min ? " ↓" : " ↑") : "不动"),
  );
}
console.log("\n「原来够得着」是所有活到那个岁数的人里的比例（不分走的是哪条路），只用来对名次，不是这条路上的通过率。");
