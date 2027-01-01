// 一世的开头（docs/FOCUS.md 第 8 节）：推开家门就是头一回见面，认识了当场定心思，剩下半天剪过去。
// 钉住：头一天的头一件事就是见面 / 之前没有别的事插进来 / 没见过面指不了 TA 选什么 / 定了心思那半天算剪接 / 别的日子照旧。
import assert from "node:assert/strict";
import { G, C as REAL, NAMES } from "./harness.mjs";
import { allHomes } from "./homes.mjs";

const C = allHomes(REAL);
const ROLES = ["qing", "mei"];
const FIRST = C.events.filter((e) => e.cue && e.cue.first).map((e) => e.id);
const ON = { qing: true, mei: true };
const sceneOf = (s, r) => G("worldSceneAt")(C, s.world.actors[r].y).id;

/** 真投胎：按人家定住处（对门、不住一处都有） */
function born(seed) {
  const s = G("lifeCreate")(seed, C, undefined, undefined, true);
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  return s;
}

const seen = new Set();
for (let seed = 1; seed <= 60; seed++) {
  const s = born(seed);
  assert.equal(s.turn, 0);
  const apart = s.persons.qing.flags.includes("p_apart");
  assert.equal(G("asideWho")(s, C, { eventId: C.events.find((e) => e.kind === "solo").id, kind: "solo", roles: ["qing"], choices: {}, shadow: [] }) === null, apart, "没见过面的指不了");
  assert.equal(G("focusDue")(s, C, "qing"), false, "先见着人再定心思");
  const tick = G("worldAdvance")(s, C, 0.1, ON);
  assert.ok(tick.started && FIRST.includes(tick.started.eventId), `第 ${seed} 世头一件事是 ${tick.started && tick.started.eventId}`);
  seen.add(tick.started.eventId);
  const ev = G("lifeFindEvent")(C, tick.started.eventId);
  assert.ok(G("worldOverlaps")(ev.when, s.world.slot), "钟拨到了那一段");
  for (const r of ROLES) assert.equal(sceneOf(s, r), C.map.zones.find((z) => z.id === ev.where).scene, "两个人都在那儿");
  for (const r of ROLES) G("worldChoose")(s, C, r, ev.options[0].id, false);
  assert.equal(s.world.event, null);
  assert.ok(ROLES.every((r) => s.persons[r].flags.includes("p_known")), "认识了");
  s.world.fate.qing = s.world.fate.mei = "c_rainy_day"; // 这一天本来还排着别的事：不许插在见面和心思中间
  assert.equal(G("worldAdvance")(s, C, 0.1, ON).started, null, "见完面接着就是问心思，没有别的事抢在前头");
  for (const r of ROLES) assert.equal(G("focusDue")(s, C, r), true, "认识了就问心思放哪儿");
  assert.equal(G("focusPick")(s, C, "qing", "you").error, undefined);
  assert.equal(G("skimDay")(s, C), true, "剩下半天剪过去");
}
assert.ok(seen.size >= 3, `对门、不住一处、一富一穷都碰上过：${[...seen]}`);

// 接着已经过了一半的头一天（旧存档）：不拨钟，照老样子走过去碰上
{
  const s = born(5);
  s.world.slot = 2;
  s.world.minute = 720;
  s.world.fate.qing = s.world.fate.mei = null;
  for (const r of ROLES) { const a = s.world.actors[r]; const b = G("worldHomeBed")(s, C, r); a.x = b.at[0]; a.y = b.at[1]; }
  G("worldAdvance")(s, C, 0.1, ON);
  assert.equal(s.world.slot, 2);
  assert.equal(s.world.event, null);
  // 那天没碰上，第二天早上还从这儿开始；见过了就再也不来
  G("lifeEndDay")(s, C);
  G("worldStartDay")(s, C);
  const t = G("worldAdvance")(s, C, 0.1, ON);
  assert.ok(t.started && FIRST.includes(t.started.eventId), "第二天早上补上");
  for (const r of ROLES) G("worldChoose")(s, C, r, G("lifeFindEvent")(C, t.started.eventId).options[0].id, false);
  assert.equal(G("cueFirst")(s, C), null);
}
console.log("opening.test ✓");
