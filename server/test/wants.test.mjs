// 一辈子的线和没告诉 TA 的事（server/src/arc.ts、secret.ts，docs/WANTS.md）：
// arc 不进随机池、傍晚一定来、同一步只来一回；requires.ta 看对方的标记；瞒着的事 TA 只收到一句，知道了、走完了才摊开。
// 用自己造的几件事，不挑着仓库里的内容测：内容改了这里不该红。
import assert from "node:assert/strict";
import { G, C, J, NAMES } from "./harness.mjs";

const ROLES = ["qing", "mei"];
const ON = { qing: true, mei: true };
const opt = (id, flags = []) => ({ id, text: id, tags: ["gentle"], requires: {}, effects: { self: { mood: 1 }, other: {}, bond: {}, flags } });
const solo = (id, more) => ({ ...J(C.events.find((e) => e.kind === "solo")), id, where: null, when: null, hint: null, seasons: [], weight: 1, title: id, text: id, ...more });
/** 一份只有这几件随机事的内容 */
const withEvents = (events, secrets = []) => ({ ...C, version: `wants-${events.map((e) => e.id).join()}`, events: [...C.events.filter((e) => e.kind === "milestone"), ...events], secrets });
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age === age) return t; return -1; };

function lifeAt(c, age, flags = {}) {
  const s = G("lifeCreate")(11, c);
  for (const r of ROLES) G("lifeConfirm")(s, c, r, NAMES);
  for (const r of ROLES) s.persons[r].flags.push(...(flags[r] ?? []));
  s.turn = turnAtAge(age);
  G("worldStartDay")(s, c);
  s.world.event = null;
  return s;
}
/** 过到第 slot 段，看命运这会儿给不给（主线那天的先摘掉） */
function fateAt(s, c, slot) {
  s.world.slot = slot;
  s.world.minute = G("SLOTS")[slot][0];
  for (const r of ROLES) { s.world.actors[r].state = "idle"; }
  s.world.fate = { arc: s.world.fate.arc };
  const out = { started: null, entries: [] };
  G("worldFate")(s, c, ON, out);
  return out.started;
}
const choose = (s, c, role, id) => {
  const r = G("worldChoose")(s, c, role, id, false);
  assert.equal(r.error, null, `选得了 ${id}`);
  return s.log[s.log.length - 1];
};

// ---------- 1. arc：不进随机池，傍晚来，同一步只来一回 ----------
{
  const a = solo("t_a", { arc: "t.1", stage: "young", requires: { minAge: 22, maxAge: 24, flags: ["mine"] }, options: [opt("x"), opt("y")] });
  const b = { ...J(a), id: "t_b" };
  const c = withEvents([a, b]);
  const s = lifeAt(c, 22, { qing: ["mine"] });
  assert.ok(["t_a", "t_b"].includes(s.world.fate.arc.qing), "够条件的那天就排上了");
  assert.equal(s.world.fate.qing ?? null, null, "随机池里没有它");
  assert.equal(s.world.fate.arc.mei, undefined, "没有那个标记的人没有");
  assert.equal(fateAt(s, c, 1), null, "上午不来");
  const pe = fateAt(s, c, 3);
  assert.deepEqual(J([pe.kind, pe.roles]), ["solo", ["qing"]], "傍晚来");
  choose(s, c, "qing", "x");
  s.turn = turnAtAge(23);
  G("worldStartDay")(s, c);
  assert.equal(s.world.fate.arc, undefined, "另一个版本也不来了：同一步只有一回");
  const w = lifeAt(withEvents([a, { ...b, weight: 3 }]), 22, { qing: ["mine"] });
  assert.equal(w.world.fate.arc.qing, "t_b", "weight 大的先来");
  const m = withEvents([{ ...a, when: [390, 480] }]);
  assert.equal(fateAt(lifeAt(m, 22, { qing: ["mine"] }), m, 0).eventId, "t_a", "写了 when 的照 when");
  console.log("✓ arc：不跟随机池抢，傍晚一定来，几个版本只来一个");
}

// ---------- 2. requires.ta：看对方的标记 ----------
{
  const e = solo("t_ta", { arc: "t.2", stage: "young", requires: { minAge: 22, maxAge: 24, ta: { flags: ["did"], notFlags: ["said"] } }, options: [opt("x"), opt("y")] });
  const c = withEvents([e]);
  assert.deepEqual(J(lifeAt(c, 22, { mei: ["did"] }).world.fate.arc), { qing: "t_ta" }, "对方有，我才碰上；对方自己不碰上");
  assert.equal(lifeAt(c, 22, { mei: ["did", "said"] }).world.fate.arc, undefined, "notFlags 也看对方");
  assert.equal(lifeAt(c, 22, { qing: [], mei: [] }).world.fate.arc, undefined, "都没有就没有");
  const day = lifeAt(c, 22, { mei: ["did"] });
  day.persons.mei.flags.push("said");
  assert.equal(fateAt(day, c, 3), null, "排好了以后对方先说了：这一版不来");
  const pool = withEvents([{ ...J(e), arc: undefined }]);
  let hit = 0;
  for (let i = 0; i < 40; i++) { const s = lifeAt(pool, 22, { mei: ["did"] }); s.rng = i * 7919 + 1; G("worldStartDay")(s, pool); hit += s.world.fate.qing === "t_ta" ? 1 : 0; assert.equal(s.world.fate.mei ?? null, null); }
  assert.ok(hit > 0, "没写 arc 的随机事也认 ta");
  console.log("✓ requires.ta：看对方走到了哪儿");
}

// ---------- 3. 没告诉 TA 的事 ----------
{
  const hid = solo("t_hid", { arc: "t.3", stage: "young", requires: { minAge: 22, maxAge: 24, flags: ["mine"] }, options: [opt("hide", ["did"]), opt("open")] });
  const secrets = [{ id: "s", events: ["t_hid"], options: ["hide"], line: "{name}没告诉{ta}。", knew: "found", told: "said" }];
  const c = withEvents([hid], secrets);
  const play = (id) => { const s = lifeAt(c, 22, { qing: ["mine"] }); fateAt(s, c, 3); return [s, choose(s, c, "qing", id)]; };

  const [s, e] = play("hide");
  const mask = (r, x = e) => G("secretMask")(s, c, r, x);
  assert.equal(mask("qing"), e, "自己看见的是原样");
  const seen = mask("mei");
  assert.equal(seen.kind, "hush");
  assert.ok(!JSON.stringify(seen).includes("t_hid") && !JSON.stringify(seen).includes("hide"), "TA 那份里没有哪件事、选了什么");
  assert.equal(G("secretAny")(s, c, [e]), true);
  assert.equal(s.log[s.log.length - 1].events.qing, "t_hid", "存档里一个字不少");

  const [o, oe] = play("open");
  assert.equal(G("secretMask")(o, c, "mei", oe), oe, "没瞒的那一项照旧说");
  assert.equal(G("secretAny")(o, c, [oe]), false);

  s.persons.mei.flags.push("found");
  assert.equal(mask("mei"), e, "TA 自己碰上了就不遮了");
  s.persons.mei.flags.pop();
  s.persons.qing.flags.push("said");
  assert.equal(mask("mei"), e, "说了也不遮了");
  s.persons.qing.flags.pop();

  assert.deepEqual(J(G("secretList")(s, c)), [{ role: "qing", age: 22, text: "青没告诉梅。", knew: false }], "走完了摊开：谁、哪年、TA 知不知道");
  s.phase = "ended";
  assert.equal(mask("mei"), e, "走完了不遮");
  console.log("✓ 瞒着的事：TA 只收到一句，知道了或者走完了才摊开");
}

// ---------- 4. 房间里发出去的：两边各收各的 ----------
if (C.secrets.length) {
  const x = C.secrets[0], id = x.events[0];
  const s = lifeAt(C, 23);
  const e = { ...J(G("lifeEntry")(s, "solo", "")), events: { qing: id, mei: null }, choices: { qing: x.options[0], mei: null } };
  s.log.push(e);
  const sent = [];
  const dispatcher = { broadcastMessage: (op, data, to) => sent.push([JSON.parse(data).entries, to?.map((p) => p.sessionId)]) };
  G("broadcastLog")(dispatcher, { record: { life: s }, presences: { qing: { sessionId: "q" }, mei: { sessionId: "m" } } }, [e]);
  assert.deepEqual(sent.map(([es, to]) => [to[0], es[0].kind]), [["q", "solo"], ["m", "hush"]], "自己收到原样的，TA 收到一句");
  const snap = J(G("secretMask")(s, C, "mei", s.log[s.log.length - 1]));
  assert.equal(snap.kind, "hush", "重连拿到的长卷里也遮着");
  console.log("✓ 房间：同一条日志，两边各收各的");
}

// ---------- 5. requires.near：两个人都住在河畔里才来 ----------
{
  const c = withEvents([solo("t_near", { arc: "t.5", stage: "young", requires: { minAge: 20, maxAge: 24, near: true }, options: [opt("x"), opt("y")] })]);
  const s = lifeAt(c, 20);
  assert.ok(s.world.fate.arc?.qing, "都在家就来");
  s.persons.mei.flags.push("uni_away");
  G("worldStartDay")(s, c);
  if (G("outsideFar")(s, c, "mei")) assert.equal(s.world.fate.arc, undefined, "TA 在外地念书，抬脚碰不上，先不来");
  else assert.fail("在外地念书的人该算在外地");
  console.log("✓ requires.near：抬脚碰得上才来");
}

// ---------- 6. 仓库里登记的那几件都对得上 ----------
{
  for (const x of C.secrets) {
    assert.ok(x.line.includes("{name}"), `${x.id} 写明是谁`);
    for (const id of x.events) assert.equal(C.events.find((e) => e.id === id)?.kind, "solo", `${x.id} 指着 ${id}`);
  }
  for (const e of C.events.filter((x) => x.arc)) assert.ok(e.kind === "solo" && !e.where, `${e.id} 不用人走到哪儿去找`);
  console.log(`✓ 登记着 ${C.secrets.length} 件瞒着的事，${new Set(C.events.map((e) => e.arc).filter(Boolean)).size} 步一定来的线`);
}
