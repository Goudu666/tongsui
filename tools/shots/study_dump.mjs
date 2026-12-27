#!/usr/bin/env node
// 「好好学习」（docs/STUDY.md）那几张图的数据：四道关口和几件念书人才碰得上的事，锁着的理由、结果都是服务器真算的。
// 用法：npm run server:build && node tools/shots/study_dump.mjs <输出.json>，再跑 tools/shots/study.gd
import { writeFileSync } from "node:fs";
import { G, C, J } from "../../server/test/harness.mjs";

const ROLES = ["qing", "mei"], NAMES = { qing: "小满", mei: "阿蘅" };
const def = C.pursuits.list.find((k) => k.id === "study");
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age === age) return t; return -1; };
const GATES = [
  { name: "job", id: "m_job", age: 22, flags: ["uni", "uni_away"], mind: { qing: 9.6, mei: 8.7 }, lv: { qing: 6, mei: 3 }, choose: { qing: "grad", mei: "desk" } },
  { name: "grad", id: "m_grad", age: 25, flags: ["uni", "uni_away", "grad"], mind: { qing: 9.7, mei: 9.0 }, lv: { qing: 7, mei: 5 }, choose: { qing: "phd", mei: "desk" } },
  { name: "phd", id: "m_phd", age: 29, flags: ["uni", "uni_away", "ms", "phd"], mind: { qing: 9.8, mei: 9.7 }, lv: { qing: 8, mei: 7 }, choose: { qing: "stay", mei: "lab" } },
];
const EVENTS = [["sd_f_star", 21], ["sd_window", 16], ["sd_chalk", 34], ["sd_late_exam", 36]];

function lifeAt(age, x) {
  const s = G("lifeCreate")(21, C, undefined, "c92");
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  s.turn = turnAtAge(age);
  for (const r of ROLES) {
    const p = s.persons[r];
    if (x.lv) G("pursuitGain")(s, C, r, def, C.pursuits.xp[x.lv[r] - 1], 10, { xp: 0, s: {}, money: 0 });
    Object.assign(p.stats, { body: 6.1, charm: 6.4, luck: 5.5, mind: x.mind ? x.mind[r] : 8.8 });
    p.money = 40;
    p.flags.push(...(x.flags || []));
  }
  G("worldStartDay")(s, C);
  return s;
}
const out = { gates: [], events: [] };
for (const g of GATES) {
  const s = lifeAt(g.age, g);
  const pe = (s.world.event = { eventId: g.id, kind: "milestone", roles: ROLES, choices: {}, shadow: [], swing: { qing: 0.2, mei: -0.1 } });
  const card = { event: J(pe), locks: J(G("lifeMilestoneLocks")(s, C)) };
  const goals = Object.fromEntries(ROLES.map((r) => [r, J(G("lifeGoal")(s, C, r))]));
  const entry = J(G("lifeResolveEvent")(s, C, { ...J(pe), choices: g.choose }));
  out.gates.push({ name: g.name, turn: s.turn, card, goals, entry });
}
for (const [id, age] of EVENTS) {
  const e = C.events.find((v) => v.id === id);
  if (!e) throw new Error("没有这件事：" + id);
  const s = lifeAt(age, { flags: e.requires.flags });
  out.events.push({ id, age, turn: s.turn, entry: J(G("lifeResolveEvent")(s, C, { eventId: id, kind: "solo", roles: ["qing"], choices: { qing: e.options[0].id }, shadow: [] })) });
}
writeFileSync(process.argv[2], JSON.stringify(out));
console.log(out.gates.map((g) => g.name + "：" + JSON.stringify(g.card.locks)).join("\n"));
console.log(out.events.map((e) => e.id + "：" + e.entry.text).join("\n"));
