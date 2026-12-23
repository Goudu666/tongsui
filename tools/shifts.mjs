#!/usr/bin/env node
// 上班日怎么上的蒙特卡洛：同一批种子、同一种活法，二十二岁以后换不同的上法过到四十五岁，看有没有哪一种处处最好（docs/CAREER.md 第八节）。
// 用法：npm run build && node tools/shifts.mjs [每格几世，默认 16] [--until=46] [--only=活法名]
//
// 看两件事：
//   一、主导策略：每一列都赢的上法不许有（有就不用挑了）；
//   二、照常这一行和没有这套规矩时一个数不差（机器人和影子不点菜单）。
import { WAYS, live, climb, C, G } from "./paths.mjs";

const args = process.argv.slice(2);
const N = Number(args.find((a) => /^\d+$/.test(a)) || 16);
const UNTIL = Number((args.find((a) => a.startsWith("--until=")) || "--until=46").slice(8));
const ONLY = (args.find((a) => a.startsWith("--only=")) || "").slice(7);
const ROLES = ["qing", "mei"];
const age = (s) => G("lifeTimeAt")(s.turn).age;

const SHIFTS = {
  照常: () => null,
  天天加班: () => "push",
  天天请假: () => "half",
  // 真人多半这样：早上起来没缓过来、心情差就请，关口就在眼前就加
  看着办: (s, r) => {
    const n = s.persons[r].needs, g = G("lifeGoal")(s, C, r);
    if (n.energy < 70 || n.mood < 45) return "half";
    return g && g.turns <= 2 ? "push" : null;
  },
};
const ways = ["混着来", "搭伴念书", "嘴甜人缘好"].filter((w) => !ONLY || w === ONLY);
const has = (p, f) => p.flags.includes(f);

console.log(`每格 ${N} 世 ${N * 2} 个人，过到 ${UNTIL - 1} 岁\n`);
for (const wn of ways) {
  console.log(`【${wn}】   升过一级 升过两级 三十岁够买房 ｜ 体 心 魅 ｜ 积蓄 ｜ 心气 ｜ 亲近 默契`);
  for (const [name, shift] of Object.entries(SHIFTS)) {
    const a = { n: 0, r1: 0, r2: 0, buy: 0, settle: 0, body: 0, mind: 0, charm: 0, money: 0, mood: 0, close: 0, sync: 0 };
    for (let i = 1; i <= N; i++) {
      const mood0 = {};
      const way = { ...WAYS[wn], shift: (s, r) => {
        if (!mood0[r]) mood0[r] = [s.persons[r].moodSum, s.persons[r].moodDays];
        return age(s) >= 22 ? shift(s, r) : null;
      } };
      const { s, marks } = live(i * 7919, way, UNTIL, climb);
      a.close += s.bond.close * 2; a.sync += s.bond.sync * 2;
      for (const r of ROLES) {
        const p = s.persons[r];
        a.n++;
        if (has(p, "rank1") || has(p, "rank2")) a.r1++;
        if (has(p, "rank2")) a.r2++;
        const m = marks.m_settle?.[r];
        if (m) { a.settle++; if (m.open.includes("buy")) a.buy++; }
        for (const k of ["body", "mind", "charm"]) a[k] += p.stats[k];
        a.money += p.money;
        const m0 = mood0[r] || [0, 0];
        a.mood += (p.moodSum - m0[0]) / Math.max(1, p.moodDays - m0[1]);
      }
    }
    const pct = (x, n) => (Math.round((x / Math.max(1, n)) * 100) + "%").padStart(7);
    const v = (x, k = 1) => ((x / a.n) * k).toFixed(0).padStart(4);
    console.log(`  ${name.padEnd(5, "　")}${pct(a.r1, a.n)} ${pct(a.r2, a.n)} ${pct(a.buy, a.settle)}      ｜${v(a.body, 10)}${v(a.mind, 10)}${v(a.charm, 10)} ｜ ${v(a.money)} ｜ ${v(a.mood)} ｜ ${v(a.close)} ${v(a.sync)}`);
  }
}
