// 「由头」的条件（docs/CUES.md）：cueFits / cueLack / cueFine，和它们问的那本账（part_city.ts）。
import assert from "node:assert/strict";
import { G, C, J, NAMES } from "./harness.mjs";
import { checkNeed } from "../../tools/cue-check.mjs";

const fits = (s, r, q) => G("cueFits")(s, C, r, q);
const lack = (s, r, q) => G("cueLack")(s, C, r, q);
function life(age = 16, seed = 11) {
  const s = G("lifeCreate")(seed, C, undefined, "c92");
  for (const r of ["qing", "mei"]) G("lifeConfirm")(s, C, r, NAMES);
  while (G("lifeAgeAt")(s.turn) < age) s.turn++;
  G("worldStartDay")(s, C);
  for (const r of ["qing", "mei"]) Object.assign(s.persons[r].stats, { body: 3, mind: 3, charm: 3, luck: 3 });
  return s;
}

{
  const s = life(), q = s.persons.qing, m = s.persons.mei;
  // 能力值、本事、钱：到了就行，差一点就不行；差的那样说得出来
  assert.equal(fits(s, "qing", { stats: { body: 4.5 } }), false);
  assert.equal(lack(s, "qing", { stats: { body: 4.5 } }), "体魄 45");
  q.stats.body = 4.5;
  assert.equal(fits(s, "qing", { stats: { body: 4.5 } }), true);
  assert.equal(lack(s, "qing", { stats: { body: 4.5 } }), "");
  assert.equal(lack(s, "qing", { skill: { guitar: 3 } }), "吉他 3 级");
  q.pursuits = { guitar: { lv: 3, xp: 0, t: {} } };
  assert.ok(fits(s, "qing", { skill: { guitar: 3 } }));
  assert.ok(!fits(s, "mei", { skill: { guitar: 3 } }));
  q.money = 5;
  assert.ok(!fits(s, "qing", { money: 20 }) && /^要 /.test(lack(s, "qing", { money: 20 })));
  // 两个人一起碰上的：有一个人够就行；TA、两个人都得、有一个人
  assert.ok(fits(s, null, { stats: { body: 4.5 }, skill: { guitar: 3 } }));
  assert.ok(fits(s, "mei", { ta: { skill: { guitar: 3 } } }) && !fits(s, "qing", { ta: { skill: { guitar: 3 } } }));
  assert.ok(!fits(s, "qing", { both: { stats: { body: 4.5 } } }) && fits(s, "mei", { either: { stats: { body: 4.5 } } }));
  // 标记：两个人一起的看合起来的
  m.flags.push("x_a");
  assert.ok(fits(s, null, { flags: ["x_a"] }) && !fits(s, "qing", { flags: ["x_a"] }) && !fits(s, null, { notFlags: ["x_a"] }));
  // 两条路；反过来
  assert.ok(fits(s, "mei", { any: [{ stats: { body: 9 } }, { flags: ["x_a"] }] }));
  assert.ok(!fits(s, "mei", { not: { flags: ["x_a"] } }));
  assert.equal(lack(s, "qing", { any: [{ skill: { guitar: 9, chess: 9 } }, { stats: { charm: 6 } }] }), "魅力 60", "说离得最近的那条路");
  // 岁数、年代、天
  assert.ok(fits(s, "qing", { minAge: 14, maxAge: 18, eras: [0] }) && !fits(s, "qing", { eras: [80, 90] }));
  assert.ok(fits(s, "qing", { sky: ["clear"] }) && !fits(s, "qing", { sky: ["rain"] }));
  s.city = { did: {}, been: {}, sky: "rain" };
  assert.ok(fits(s, "qing", { sky: ["rain"] }));
  // 不认得的条件当对不上
  assert.equal(fits(s, "qing", { nope: 1 }), false);
  console.log("✓ 由头：能力值、本事、钱、TA、两条路、年代和天，差哪一样说得出来");
}

{
  // 在不在跟前
  const s = life(), a = s.world.actors.qing, b = s.world.actors.mei;
  b.y = a.y; b.x = a.x + 100;
  assert.ok(fits(s, "qing", { with: "near" }) && !fits(s, "qing", { with: "apart" }));
  b.y = a.y + 2000;
  assert.ok(!fits(s, "qing", { with: "near" }) && fits(s, "qing", { with: "apart" }) && fits(s, "qing", { with: "alone" }));
  assert.equal(lack(s, "qing", { with: "near" }), "要两个人");
  a.c = [0, 0]; b.c = [3, 4]; // 走路版按米数
  assert.ok(fits(s, "qing", { with: "near" }));
  b.c = [30, 4];
  assert.ok(!fits(s, "qing", { with: "near" }));
  s.persons.mei.alive = false;
  assert.ok(fits(s, "qing", { with: "alone", alone: true }) && !fits(s, "qing", { with: "apart" }));
}

{
  // 做过几回：账上记的、长卷里的、一起做过的行动
  const s = life();
  G("cityDid")(s, "qing", "cu_x", "push");
  G("cityDid")(s, "mei", "cu_x", "sit");
  assert.ok(fits(s, "qing", { did: { cu_x: 2, "cu_x.push": 1 } }) && !fits(s, "qing", { didSelf: { cu_x: 2 } }));
  assert.ok(fits(s, "mei", { didSelf: { "cu_x.sit": 1 } }) && !fits(s, "mei", { didSelf: { "cu_x.push": 1 } }));
  assert.ok(!fits(s, "qing", { since: { cu_x: 20 } }));
  while (G("lifeAgeAt")(s.turn) < 40) s.turn++;
  assert.ok(fits(s, "qing", { since: { cu_x: 20 } }) && !fits(s, "qing", { since: { cu_never: 1 } }), "没做过不算");
  s.log.push({ turn: 9, age: 8, kind: "mirror", events: { qing: "e1", mei: "e1" }, choices: { qing: "a", mei: "b" }, shadow: [] });
  assert.ok(fits(s, "qing", { did: { e1: 1, "e1.a": 1 } }) && !fits(s, "qing", { did: { e1: 2 } }), "两个人一起的那件算一回");
  assert.ok(fits(s, "mei", { didSelf: { "e1.b": 1 } }) && !fits(s, "mei", { didSelf: { "e1.a": 1 } }));
  s.traces = { knock: [5, 6, 9] };
  assert.ok(fits(s, "qing", { did: { knock: 3 } }));
  G("cityVisit")(s, "bridge");
  assert.ok(fits(s, "qing", { been: { bridge: 1 } }) && !fits(s, "qing", { been: { bridge: 2 } }));
  // 口袋、门、留下的东西、那句话
  G("cityTake")(s, "qing", "h_key");
  assert.ok(fits(s, "qing", { has: ["h_key"] }) && !fits(s, "mei", { has: ["h_key"] }));
  G("cityLose")(s, "qing", "h_key");
  assert.ok(!fits(s, "qing", { has: ["h_key"] }));
  G("cityOpen")(s, "villa_hall"); G("cityOpen")(s, "villa_hall");
  G("cityMark")(s, "bridge", "names"); G("cityMark")(s, "bridge", "names");
  assert.ok(G("cityIsOpen")(s, "villa_hall") && s.city.open.length === 1 && s.city.marks.length === 1);
  assert.ok(G("cityTellOnce")(s, "cu_x") && !G("cityTellOnce")(s, "cu_x"));
  // 存档往返一样；坏了的修得回来
  assert.deepEqual(J(s).city, JSON.parse(JSON.stringify(s.city)));
  s.city = { been: { a: 1 } };
  G("lifeRepair")(s, C);
  assert.ok(s.city.did && s.city.been.a === 1);
  console.log("✓ 城里的账：做过几回、几年以前、去过几回、口袋、推开的门，存档往返和修复");
}

{
  // 写得多细；写错了查得出来
  const fine = G("cueFine");
  assert.equal(fine({ minAge: 8, been: { a: 1, b: 2 }, any: [{ stats: { body: 1, mind: 1 } }, { money: 1 }] }), 5);
  const bad = (q) => { const e = []; checkNeed("x", q, { err: (t) => e.push(t), skills: new Set(["guitar"]), places: new Set(["roof"]), ids: new Set(["cu_x"]), picks: new Set(["cu_x.a"]) }); return e.length; };
  assert.equal(bad({ stats: { body: 4.5 }, skill: { guitar: 3 }, been: { roof: 2 }, did: { cu_x: 1, "cu_x.a": 2 }, with: "near", any: [{ money: 2 }, { ta: { tier: [3, 4] } }] }), 0);
  for (const q of [{ stats: { body: 45 } }, { stats: { looks: 4 } }, { skill: { flute: 2 } }, { been: { moon: 1 } }, { did: { cu_y: 1 } }, { with: "close" }, { any: [{ money: 1 }] }, { ta: { minAge: 3 } }, { sky: ["fog"] }, { nope: 1 }]) assert.ok(bad(q) > 0, JSON.stringify(q));
  console.log("✓ 条件写错了，构建的时候就报");
}
