#!/usr/bin/env node
// 习惯的蒙特卡洛：同一批种子、同一种活法，换不同的挑法把人生过到三十岁，看属性多长多少、关口和行当变没变容易（docs/HABIT.md 第四节）。
// 用法：npm run build && node tools/habits.mjs [每格几世，默认 24] [--until=31] [--only=活法名]
//
// 看三件事：
//   一、膨胀：挑了习惯的人比不挑的强多少（全是白送的，得压得住）；
//   二、主导策略：有没有哪一种挑法处处最好（有就不用挑了）；
//   三、找事由：二十二岁那道关上，坐办公室的人有没有变得太多。
import { WAYS, live, climb, C, G } from "./paths.mjs";

const args = process.argv.slice(2);
const N = Number(args.find((a) => /^\d+$/.test(a)) || 24);
const UNTIL = Number((args.find((a) => a.startsWith("--until=")) || "--until=31").slice(8));
const ONLY = (args.find((a) => a.startsWith("--only=")) || "").slice(7);
const ROLES = ["qing", "mei"];

/** 几种挑法：每道坎上按先后要哪一个（写不全的随便挑） */
const BUILDS = {
  不挑: null,
  随便挑: [],
  一个人苦练: ["busy", "sit", "letgo", "streak", "link", "earn", "tough", "late", "easy"],
  早起型: ["busy", "fresh", "letgo", "dawn", "link", "earn", "tough", "late", "easy"],
  两个人搭: ["sleep", "ask", "laugh", "grit", "link", "copy", "tough", "sure", "guide"],
  会过日子: ["legs", "sit", "sweet", "grit", "quick", "earn", "go", "ledger", "hand"],
};
const ways = ["不上心", "一个人念书", "搭伴念书", "嘴甜人缘好", "混着来"].filter((w) => !ONLY || w === ONLY);

let seedState = 1;
const rand = () => { seedState = (seedState * 1103515245 + 12345) % 2147483648; return seedState / 2147483648; };

/** 摆着就挑（真人是看见了随手挑的，机器人借「空闲时想做什么」那一问来挑） */
function pick(s, role, want) {
  const due = G("habitDue")(s, C, role);
  if (!due) return;
  const list = G("habitChoices")(C, due);
  const h = list.find((x) => want.includes(x.id)) || list[Math.floor(rand() * list.length)];
  const r = G("habitPick")(s, C, role, h.id);
  if (r.error) throw new Error(r.error);
}

const out = [];
for (const wn of ways) for (const [bn, want] of Object.entries(BUILDS)) {
  const base = WAYS[wn];
  const way = want ? { ...base, each: (s, r) => { pick(s, r, want); return base.each(s, r); } } : base;
  const acc = { n: 0, stat: { body: 0, mind: 0, charm: 0 }, at18: { body: 0, mind: 0, charm: 0 }, open: {}, money: 0, got: 0, all: 0, jobs: {} };
  seedState = 7;
  for (let i = 1; i <= N; i++) {
    const { s, marks } = live(i * 7919, way, UNTIL, climb);
    for (const r of ROLES) {
      const p = s.persons[r];
      acc.n++;
      for (const k of Object.keys(acc.stat)) acc.stat[k] += p.stats[k];
      acc.money += p.money;
      acc.got += (p.habits || []).length;
      const job = p.flags.find((f) => f.startsWith("job_")) || (p.flags.includes("left_city") ? "left_city" : "-");
      acc.jobs[job] = (acc.jobs[job] || 0) + 1;
      for (const id of Object.keys(marks)) {
        const m = marks[id][r];
        if (!m) continue;
        const o = (acc.open[id] ||= { n: 0, hit: {} });
        o.n++;
        for (const x of m.open) o.hit[x] = (o.hit[x] || 0) + 1;
        if (m.stats && C.events.find((e) => e.id === id).age === 18) for (const k of Object.keys(acc.at18)) acc.at18[k] += m.stats[k];
      }
    }
  }
  out.push([wn, bn, acc]);
}
const f = (x) => (x * 10).toFixed(0).padStart(4);
const stones = C.events.filter((e) => e.kind === "milestone" && e.age && e.age >= 12 && e.age < UNTIL).sort((a, b) => a.age - b.age);
/** 每道关看分的线里最高的那条：最能看出膨胀 */
const topOf = (e) => [...e.options].filter((o) => o.min && !G("lifeScoreRaw")(o.score || e.score || {}) && !(o.requires?.flags || []).length).sort((a, b) => b.min - a.min)[0];
const cols = stones.map((e) => [e, topOf(e)]).filter(([, o]) => o);
console.log(`每格 ${N} 世 ${N * 2} 个人，过到 ${UNTIL - 1} 岁。「线」是这道关看分的线里最高那条，够得着的人占几成\n`);
let last = "";
for (const [wn, bn, a] of out) {
  if (wn !== last) console.log(`【${wn}】  十八岁 体 心 魅 ｜ 最后 体 心 魅 ｜ 习惯 ｜ ${cols.map(([e, o]) => `${e.age}岁${o.id}`).join("  ")} ｜ 坐办公室 外地`);
  last = wn;
  const nn = a.n;
  const lines = cols.map(([e, o]) => { const m = a.open[e.id]; return (m ? Math.round(((m.hit[o.id] || 0) / m.n) * 100) + "%" : "-").padStart(5 + o.id.length); }).join("  ");
  console.log(`  ${bn.padEnd(6, "　")} ${f(a.at18.body / nn)}${f(a.at18.mind / nn)}${f(a.at18.charm / nn)} ｜${f(a.stat.body / nn)}${f(a.stat.mind / nn)}${f(a.stat.charm / nn)} ｜ ${(a.got / nn).toFixed(1)} ｜ ${lines} ｜ ${Math.round(((a.jobs.job_desk || 0) / nn) * 100)}%  ${Math.round(((a.jobs.left_city || 0) / nn) * 100)}%  积蓄 ${Math.round(a.money / nn)}`);
}
