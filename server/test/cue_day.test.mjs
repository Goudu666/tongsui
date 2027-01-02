// 由头落到日子里（docs/CUES.md，server/src/cue_day.ts、content/events/deeds.yaml、cues.yaml）。钉住：
// 走到那儿、钟点对、条件够才碰上，不够就没有 / 差一样的灰着露出来、写明差什么 / 同一件事的几种写法一辈子只碰上一种 / 一天里有数 /
// 一直不去也没人催，日子照过到头 / 拿掉的旧事还叫得出名字、不再来 / 排着旧事的老存档打得开、往下过得动 / 发给手机的那几行字。
import assert from "node:assert/strict";
import { G, C, NAMES, J } from "./harness.mjs";

const ROLES = ["qing", "mei"];
let birth = 5;
Math.random = () => { birth = (Math.imul(birth, 1664525) + 1013904223) >>> 0; return birth / 4294967296; };
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age >= age) return t; return -1; };
const ev = (id) => G("lifeFindEvent")(C, id);
const zone = (id) => C.map.zones.find((z) => z.id === id);
const both = { qing: true, mei: true };

/** 到 age 岁的早上，今天没有别的事找上来 */
function dayAt(age, slot = 0, seed = 11) {
  const s = G("lifeCreate")(seed, C, undefined, "c92");
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  s.turn = turnAtAge(age);
  G("worldStartDay")(s, C);
  s.world.fate = { mirror: null, qing: null, mei: null };
  s.world.off = { qing: true, mei: true };
  s.world.slot = slot;
  s.world.minute = G("SLOTS")[slot][0];
  return s;
}
function stand(s, r, zid) {
  const z = zone(zid), sc = C.map.scenes.find((x) => x.id === z.scene);
  Object.assign(s.world.actors[r], { x: (z.span[0] + z.span[1]) / 2, y: sc.floors[z.floor ?? sc.floors.length - 1], action: null, spot: null, asleep: false });
}
const stats = (s, v) => { for (const r of ROLES) for (const k of ["body", "mind", "charm", "luck"]) s.persons[r].stats[k] = v; };
const step = (s, online = both) => G("worldAdvance")(s, C, 0.1, online);
const started = (s) => { const t = step(s); return t.started && t.started.eventId; };
const hints = (s) => Array.from(G("cueHints")(s, C));

// ---------- 走到那儿、钟点对、条件够 ----------
{
  const s = dayAt(13, 3); // 傍晚
  stats(s, 5);
  for (const r of ROLES) stand(s, r, "shed");
  assert.equal(started(s), "cu_shed_race", "两个人都到了车棚，傍晚，体魄够：碰上了");
  const far = dayAt(13, 3);
  stats(far, 5);
  stand(far, "qing", "shed"); stand(far, "mei", "radio_room");
  assert.notEqual(started(far), "cu_shed_race", "只到了一个人的，不算");
  const early = dayAt(13, 1);
  stats(early, 5);
  for (const r of ROLES) stand(early, r, "shed");
  assert.notEqual(started(early), "cu_shed_race", "上午去，还没人比");
}

// ---------- 差一样：灰着露出来，写明差什么；够了就亮 ----------
{
  const grey = (s, id) => hints(s).find((h) => h.ev.id === id);
  let found = null;
  for (let seed = 1; seed <= 60 && !found; seed++) {
    const s = dayAt(13, 3, seed);
    stats(s, 1);
    for (const r of ROLES) s.persons[r].money = 0;
    const g = hints(s).find((h) => h.lack && JSON.stringify(h.ev.cue.need).includes("stats"));
    if (g) found = { s, g };
  }
  assert.ok(found, "差一点的露得出来");
  assert.ok(found.g.lack.length > 0 && found.g.ev.cue.lack, "写着差哪一样，还有人搭一句话");
  assert.ok(hints(found.s).filter((h) => h.lack).length === 1, "灰的最多一个");
  for (const r of ROLES) stand(found.s, r, found.g.zone.id);
  assert.notEqual(started(found.s), found.g.ev.id, "差着的走过去也不开始");
  stats(found.s, 10);
  const now = grey(found.s, found.g.ev.id);
  assert.ok(!now || !now.lack, "够了就不灰了");
}

// ---------- 两条路：没本事的掏钱也行 ----------
{
  const s = dayAt(13, 3);
  stats(s, 1);
  for (const r of ROLES) s.persons[r].money = 0;
  for (const r of ROLES) stand(s, r, "shed");
  assert.notEqual(started(s), "cu_shed_race");
  const rich = dayAt(13, 3);
  stats(rich, 1);
  rich.persons.mei.money = 30;
  for (const r of ROLES) stand(rich, r, "shed");
  assert.equal(started(rich), "cu_shed_race", "一个人掏得出就行");
  for (const e of C.events.filter((x) => x.id.startsWith("cu_") && x.cue.need)) assert.ok((e.cue.need.any || []).length >= 2, `${e.id}：至少两条路`);
  for (const e of C.events.filter((x) => x.cue)) assert.ok(e.options.some((o) => !o.need && !o.requires && !o.cost), `${e.id}：碰上了总有一样谁都能选的`);
}

// ---------- 一件事的几种写法，一辈子只碰上一种；一天里有数 ----------
{
  const groups = {};
  for (const e of C.events) if (e.cue?.group) (groups[e.cue.group] ??= []).push(e);
  const g = Object.values(groups).find((l) => l.length > 1);
  const s = dayAt(13, 1);
  const seen = { [g[0].id]: true };
  assert.equal(G("cueSpent")(s, C, g[1], null, seen), true, "碰上过一种，别的写法不再来");
  assert.equal(G("cueSpent")(s, C, g[1], null, {}), false);
  const d = dayAt(13, 3);
  stats(d, 8);
  for (const r of ROLES) stand(d, r, "shed");
  assert.equal(started(d), "cu_shed_race");
  for (const r of ROLES) G("worldChoose")(d, C, r, "cut");
  assert.ok(d.log.some((e) => e.events.qing === "cu_shed_race" && e.events.mei === "cu_shed_race"), "落进长卷");
  assert.equal(G("cueRoom")(d, C, null), false, "一天里两个人的碰上一件就够了");
  assert.ok(!hints(d).some((h) => !h.role), "剩下的明天再说，今天不露了");
}

// ---------- 一直不去：没人催，什么也不扣，这辈子照样过到头 ----------
{
  const keep = G("cueAt");
  G("cueAt = function () { return null; }");
  const s = G("lifeCreate")(77, C, undefined, undefined, true);
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  let guard = 0;
  while (s.phase !== "ended" && ++guard < 4e5) {
    const t = G("worldAdvance")(s, C, 0.5, { qing: false, mei: false });
    if (t.started) for (const r of t.started.roles) if (s.world.event) G("worldChoose")(s, C, r, G("lifeShadowChoose")(s, C, r, t.started.eventId), true);
  }
  G("(function (f) { cueAt = f; })")(keep);
  assert.equal(s.phase, "ended", "一件由头也没碰上，也过得到头");
  assert.ok(s.ending && s.ending.pair, "也有结局");
  const met = s.log.filter((e) => ROLES.some((r) => e.events[r] && ev(e.events[r]).cue));
  assert.ok(met.every((e) => ev(e.events.qing).cue.first), "除了头一回见面，一件都没有");
}

// ---------- 拿掉的旧事：叫得出名字，不再来；排着它的老存档往下过得动 ----------
{
  const gone = Object.keys(C.retired);
  assert.ok(gone.length > 150);
  const live = new Set(C.events.map((e) => e.id));
  for (const id of gone) { assert.ok(!live.has(id), `${id} 拿掉了就不在内容里`); assert.ok(ev(id).title, `${id} 还叫得出名字`); }
  const s = dayAt(40, 1);
  s.log.push({ turn: s.turn - 1, age: 39, label: "", kind: "mirror", minute: 600, events: { qing: gone[0], mei: gone[0] }, choices: { qing: "a", mei: "a" }, shadow: [], resonance: null, text: "从前的一件。" });
  s.memories.push({ title: "从前", eventId: gone[0], turn: s.turn - 1, age: 39, vivid: 2 });
  s.world.fate = { mirror: gone[1], qing: gone[2], mei: null, force: [gone[1]] };
  const back = J(s);
  G("lifeUpgrade")(back);
  G("lifeRepair")(back, C);
  assert.equal(back.world.fate.force, undefined, "到点必演的单子没有了");
  assert.equal(back.log.length, s.log.length, "长卷一条不少");
  assert.equal(back.memories.length, s.memories.length, "回忆一条不少");
  const day = back.turn;
  for (let i = 0; i < 2e5 && back.turn === day && back.phase === "life"; i++) {
    const t = G("worldAdvance")(back, C, 0.5, { qing: false, mei: false });
    if (t.started) { assert.ok(live.has(t.started.eventId), "拿掉的不会再开始"); for (const r of t.started.roles) if (back.world.event) G("worldChoose")(back, C, r, G("lifeShadowChoose")(back, C, r, t.started.eventId), true); }
  }
  assert.ok(back.turn > day, "第二天照样来");
}

// ---------- 正停在一件拿掉了的事上的老存档 ----------
{
  const gone = Object.keys(C.retired);
  const s = dayAt(40, 1);
  s.world.event = { eventId: gone[3], kind: "mirror", roles: ["qing", "mei"], choices: { qing: null, mei: null }, shadow: [] };
  const back = J(s);
  G("lifeRepair")(back, C);
  assert.equal(back.world.event, null, "那张卡收了，日子接着过");
  assert.doesNotThrow(() => step(back));
}
console.log("✓ 由头：走到、钟点、条件 / 灰着的锁写明差什么 / 至少两条路 / 几种写法只来一种、一天有数 / 一件不碰也过得到头 / 拿掉的旧事留着名字、老存档往下过得动");

// ---------- 走着玩的人按「接着过」，今天还空着：带到一件事跟前 ----------
{
  const at = [0, 0, 0, 0];
  const press = (s, pal = "mei") => { assert.equal(G("worldPass")(s, C, "qing"), null); const ok = G("cueCome")(s, C, "qing", pal); if (ok) delete s.world.ready.qing; return ok; };
  const fresh = () => { const s = dayAt(13, 3); stats(s, 5); s.world.actors.qing.c = at; return s; };
  const s = fresh();
  assert.equal(press(s), true, "纸签上有事，一件还没碰上：带过去");
  const t = step(s, { qing: true, mei: false });
  assert.ok(t.started && ev(t.started.eventId).cue, "下一跳就碰上了");
  assert.equal(s.world.come, undefined, "不留东西");

  const old = fresh(); delete old.world.actors.qing.c;
  assert.equal(press(old), false, "横版的客户端照旧，按了就是过");
  const met = fresh();
  met.log.push({ turn: met.turn, age: 13, kind: "solo", events: { qing: "u_note", mei: null }, choices: { qing: null, mei: null }, shadow: [], text: "" });
  assert.equal(press(met), false, "今天碰上过一件了：不打扰");
  const own = fresh(); own.world.fate.qing = C.events.find((e) => e.kind === "solo" && e.stage === "teen" && !e.where && !e.cue).id;
  assert.equal(press(own), false, "没写地点的小事自己会来，不抢");

  // 今天排在某个地点的那件：电脑陪着的一块儿到；对面是真人，等 TA 也按了
  const mev = C.events.find((e) => e.kind === "mirror" && e.stage === "teen" && e.where && !e.cue && !e.when && G("cueReach")(fresh(), C, ROLES, e.where, null));
  const m = fresh(); m.world.fate.mirror = mev.id;
  assert.equal(press(m), true);
  assert.equal(started(m), mev.id, "排好的那件先来");
  const two = fresh(); two.world.fate.mirror = mev.id; two.world.done = C.events.filter((e) => e.cue).map((e) => e.id); two.world.actors.mei.c = at;
  assert.equal(press(two, null), false, "对面是真人、还没按：不拽人");
  delete two.world.ready.qing; two.world.ready.mei = true;
  assert.equal(press(two, null), true);
  assert.equal(started(two), mev.id, "两个人都按了，一块儿到");

  // 带过去了没碰上（比如刚好让别的事占了）：这一段照样过，不把人晾着
  const miss = fresh(); miss.world.come = ["qing"]; miss.world.done = C.events.filter((e) => e.cue).map((e) => e.id);
  step(miss);
  assert.ok(miss.world.ready.qing && !miss.world.come, "没碰上就是过");
  console.log("✓ 接着过：今天还空着就带到一件事跟前；碰上过的、自己会来的、横版的、对面真人没按的都不动");
}
