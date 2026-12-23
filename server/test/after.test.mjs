// 下文的测试（content/after/*.yaml → 选项的 after，server/src/sim.ts 的 lifeGot，设计说明见 docs/AFTER.md）。
// 测的是规矩：自己那件事选完，日志条目里有下文、有「变了什么」；挂了检定的读检定的那句；默契事件和关口不沾。
// 另钉一条覆盖率：写完了的阶段不许再掉回去（新加的事件要带着下文一起来）。
import assert from "node:assert/strict";
import { G, C, J } from "./harness.mjs";

const NAMES = { qing: "青", mei: "梅" };
function newLife(seed = 11) {
  const s = G("lifeCreate")(seed, C);
  G("lifeConfirm")(s, C, "qing", NAMES);
  G("lifeConfirm")(s, C, "mei", NAMES);
  return s;
}
const checked = new Set(C.checks.map((k) => `${k.event}.${k.option}`));
const resolve = (s, ev, oid, role = "qing") => G("lifeResolveEvent")(s, C, { eventId: ev.id, kind: ev.kind, roles: [role], choices: { [role]: oid }, shadow: [] });

// ---------- 1. 选完有下文，变了什么按成长账的口径记 ----------
{
  const ev = C.events.find((e) => e.id === "c_bite_spring");
  const s = newLife();
  s.persons.qing.needs.mood = 50;
  const before = J(s.persons.qing);
  const close0 = s.bond.close;
  const entry = resolve(s, ev, "send"); // 先去对门看 TA 穿没穿：心情 +2、亲近 +1
  assert.equal(entry.text, ev.options.find((o) => o.id === "send").after, "日志条目的 text 是这一项的下文");
  assert.ok(entry.text.length > 0);
  const got = entry.got.qing;
  assert.equal(got.mood, s.persons.qing.needs.mood - before.needs.mood, "心情变了多少照实记");
  assert.ok(got.mood > 0);
  assert.equal(got.close, Math.round(s.bond.close) - Math.round(close0), "亲近也记");
  assert.equal(got.body, undefined, "没变的项不写");
  assert.equal(entry.got.mei, undefined, "没轮到的人没有");
}

// ---------- 2. 属性按百分制一位小数（和 WORLD 的 fine、关口纸带一个口径） ----------
{
  const ev = C.events.find((e) => e.id === "c_bite_spring");
  const s = newLife();
  const f0 = G("lifeFinePoints")(s.persons.qing.stats.body);
  const entry = resolve(s, ev, "roll"); // 听话穿着出门：体魄 +1、心情 −3
  const f1 = G("lifeFinePoints")(s.persons.qing.stats.body);
  assert.equal(entry.got.qing.body, Math.round((f1 - f0) * 10) / 10);
  assert.ok(entry.got.qing.body > 0 && entry.got.qing.body < 10, "事件里的 +1 折成零点几分到几分");
  assert.ok(entry.got.qing.mood < 0, "掉的也记");
}

// ---------- 3. 花的钱、拿的钱都在里头 ----------
{
  const paid = C.events.find((e) => e.kind === "solo" && e.options.some((o) => o.cost && !checked.has(`${e.id}.${o.id}`) && !o.effects.money));
  const o = paid.options.find((x) => x.cost && !checked.has(`${paid.id}.${x.id}`) && !x.effects.money);
  const s = newLife();
  s.persons.qing.money = 50;
  const entry = resolve(s, paid, o.id);
  assert.equal(entry.got.qing.money, -o.cost, `${paid.id}.${o.id} 花了 ${o.cost} 块`);
}

// ---------- 4. 挂了检定的选项：text 还是检定的那句，got 照记 ----------
{
  const ck = C.checks.find((k) => C.events.find((e) => e.id === k.event && e.kind === "solo"));
  const ev = C.events.find((e) => e.id === ck.event);
  assert.equal(ev.options.find((o) => o.id === ck.option).after, undefined, "挂了检定的选项不写下文");
  const s = newLife();
  const entry = resolve(s, ev, ck.option);
  assert.ok(entry.text === ck.pass || entry.text === ck.fail.text, "读的是检定的 pass / fail");
}

// ---------- 5. 默契事件、关口不沾 ----------
{
  for (const e of C.events) if (e.kind !== "solo") for (const o of e.options) assert.equal(o.after, undefined, `${e.id}.${o.id}: 只有 solo 写下文`);
  const mirror = C.events.find((e) => e.kind === "mirror" && e.stage === "childhood" && !e.requires?.flags?.length);
  const s = newLife();
  const oid = mirror.options[0].id;
  const entry = G("lifeResolveEvent")(s, C, { eventId: mirror.id, kind: "mirror", roles: ["qing", "mei"], choices: { qing: oid, mei: oid }, shadow: [] });
  assert.equal(entry.got, undefined, "默契事件不记 got（两个人的事有共鸣和错位）");
}

// ---------- 6. 覆盖率：写完的阶段守住 ----------
const DONE = { childhood: 0.98, teen: 0.98, young: 0.98, middle: 0.98, old: 0.98 }; // 写完一个阶段在这儿加一行（留 2% 给刚合进来、还没补上的新事件）
const cover = {};
for (const e of C.events) {
  if (e.kind !== "solo") continue;
  const c = (cover[e.stage] ??= { have: 0, need: 0, missing: [] });
  for (const o of e.options) {
    if (checked.has(`${e.id}.${o.id}`)) continue;
    if (e.fixed && C.drama.list[e.id]?.after?.length) continue; // 选完的话写在重场戏里（content/drama.yaml），drama.test 钉着
    c.need++;
    if (o.after) { c.have++; assert.ok([...o.after].length <= 30, `${e.id}.${o.id}: 下文超过 30 个字`); assert.notEqual(o.after, o.text); }
    else c.missing.push(`${e.id}.${o.id}`);
  }
}
for (const [stage, min] of Object.entries(DONE)) {
  const c = cover[stage];
  assert.ok(c.have / c.need >= min, `${stage} 的下文只写了 ${c.have}/${c.need}，缺：${c.missing.slice(0, 8).join("、")}`);
}

console.log("✓ 下文：选完有一句、变了什么照实记（属性按成长账的口径）/ 检定读检定的 / 默契事件和关口不沾 / " +
  Object.entries(cover).map(([st, c]) => `${st} ${c.have}/${c.need}`).join("  "));
