// 敲三下（server/src/knock.ts、room_knock.ts，docs/KNOCK.md）
import assert from "node:assert/strict";
import { G, C, J, NAMES, fakeNakama, room } from "./harness.mjs";

const OP = G("OP");
const qing = { userId: "user-a", sessionId: "sa" };
const mei = { userId: "user-b", sessionId: "sb" };
const life = (seed = 5) => {
  const s = G("lifeCreate")(seed, C, undefined, undefined, true);
  G("lifeConfirm")(s, C, "qing", NAMES);
  G("lifeConfirm")(s, C, "mei", NAMES);
  assert.equal(s.phase, "life");
  return s;
};
const phrase = (s, role, gaps, answering = false) => G("knockPhrase")(s, C, role, gaps, answering);

// ---------- 像不像 ----------
const same = G("knockSame");
assert.ok(same([230, 520], [250, 500]));
assert.ok(same([230, 520], [300, 680]), "快慢差一点不要紧");
assert.ok(!same([230, 520], [520, 230]), "哪段长哪段短反了");
assert.ok(!same([230, 520], [380, 380]));
assert.ok(!same([200, 200], [900, 900]), "比例一样，可慢得太多");
for (const bad of [[NaN, 200], [undefined, 200], ["200", 200], [10, 200], [200, 9999], [200, Infinity]]) assert.equal(G("knockGaps")(...bad), null);
assert.deepEqual(J(G("knockGaps")(200.4, 300.6)), [200, 301]);

// ---------- 定暗号 ----------
{
  const s = life();
  const close = s.bond.close;
  G("knockMeet")(s, { id: "s1_door", chapter: 2, beat: 1 });
  assert.equal(s.knock, undefined, "只有主线头一件算头一回碰上");
  G("knockMeet")(s, { id: "s1_door", chapter: 1, beat: 1 });
  assert.ok(["door", "board"].includes(G("knockView")(s).ask));
  assert.equal(phrase(s, "qing", [200, 500]).what, "lead");
  assert.equal(phrase(s, "qing", [500, 200]).what, "lead", "自己又敲一遍是换个节奏");
  assert.equal(phrase(s, "mei", [200, 500]).what, "miss");
  const got = phrase(s, "mei", [480, 210]);
  assert.equal(got.what, "code");
  assert.ok(got.same);
  assert.deepEqual(J(s.knock.code.gaps), [500, 200], "记的是起头那个人的");
  assert.equal(s.knock.code.by, "qing");
  assert.equal(s.knock.ask, undefined);
  assert.ok(s.persons.qing.flags.includes("p_code") && s.persons.mei.flags.includes("p_code"));
  assert.ok(s.bond.close > close);
  assert.equal(s.memories.at(-1).title, "三下暗号");
  assert.equal(s.log.at(-1).kind, "knock");
  assert.deepEqual(J(s), J(JSON.parse(JSON.stringify(s))), "存得下来");
}
{
  const s = life();
  phrase(s, "mei", [200, 700]);
  assert.equal(phrase(s, "qing", [700, 200]).what, "miss");
  assert.equal(phrase(s, "qing", [700, 200]).what, "miss");
  const got = phrase(s, "qing", [700, 200]);
  assert.equal(got.what, "code", "学三回还不像也算数");
  assert.equal(got.same, false);
}

// ---------- 产房里敲过的，头一回碰上也在桌子底下敲 ----------
{
  const meet = G("palEvent")(C, "s1_meet");
  const pick = (warded) => {
    const s = life(9);
    if (warded) s.knock = { count: { qing: 0, mei: 0 }, both: 0, ward: { qing: [200, 400], mei: [260, 640] } };
    s.world.event = { eventId: "s1_meet", kind: meet.kind, roles: ["qing", "mei"], choices: { qing: "knock" }, shadow: [] };
    const pal = G("palNew")("mei", 10);
    for (let i = 0; i < 600; i++) {
      const got = G("palThink")(pal, s, C, 10).find((o) => o.op === OP.CHOOSE);
      if (got) return got.body.optionId;
    }
    return null;
  };
  for (let i = 0; i < 20; i++) assert.equal(pick(true), "knock");
  assert.ok(Array.from({ length: 60 }, () => pick(false)).some((id) => id !== "knock"), "没在产房敲过的，TA 照自己的性子选");
}

// ---------- 吵翻了没和好：听得见，暖不回来 ----------
{
  const s = life(30);
  s.knock = { count: { qing: 1, mei: 1 }, both: 1, code: { by: "qing", gaps: [200, 500], turn: 0, age: 3 } };
  G("lifeAddFlags")(s.persons.mei, ["p_estranged"]);
  const mood = s.persons.qing.needs.mood;
  assert.equal(phrase(s, "qing", [200, 500]).shut, true, "打在谁身上都算");
  assert.equal(G("knockPhrase")(s, C, "mei", [200, 500], true).shut, true, "真人敲回去也算敲了，门不开");
  assert.equal(s.knock.both, 1);
  assert.equal(s.persons.qing.needs.mood, mood);
  assert.equal(s.knock.day, undefined, "亲近照常淡");
  G("lifeAddFlags")(s.persons.qing, ["p_reunited"]);
  const got = G("knockPhrase")(s, C, "mei", [200, 500], true);
  assert.equal(got.shut, undefined);
  assert.equal(s.knock.both, 2, "和好了就和从前一样");
}

// ---------- 最后一个傍晚那天夜里敲过没有，留到第二天早上 ----------
{
  const s = life(12);
  s.knock = { count: { qing: 1, mei: 1 }, both: 1, code: { by: "qing", gaps: [200, 500], turn: 0, age: 3 } };
  phrase(s, "qing", [200, 500]);
  assert.ok(!s.persons.qing.flags.includes("rx_kn_last"), "平常的夜里不打");
  const e = G("lifeEntry")(s, "mirror", "");
  e.events = { qing: "ls_evening_wed", mei: "ls_evening_wed" };
  s.log.push(e);
  phrase(s, "mei", [200, 500]);
  assert.ok(s.persons.mei.flags.includes("rx_kn_last") && !s.persons.qing.flags.includes("rx_kn_last"), "谁敲的打在谁身上");
  s.turn += 1; G("knockDawn")(s);
  assert.ok(s.persons.mei.flags.includes("rx_kn_last"), "第二天早上还在");
  s.turn += 1; G("knockDawn")(s);
  assert.ok(!s.persons.mei.flags.includes("rx_kn_last") && s.knock.eve === undefined, "都没走，再过一天就摘掉");
}

// ---------- 平时：一天只暖一回，淡得慢一半 ----------
const coded = () => { const s = life(); phrase(s, "qing", [200, 500]); phrase(s, "mei", [200, 500]); return s; };
{
  const s = coded();
  s.persons.qing.needs.mood = s.persons.mei.needs.mood = 50;
  assert.equal(phrase(s, "qing", [200, 500]).same, true);
  assert.equal(s.persons.qing.needs.mood, 50, "没人应，不加");
  phrase(s, "mei", [210, 480], true);
  assert.equal(s.persons.qing.needs.mood, 53);
  phrase(s, "mei", [200, 500]); phrase(s, "qing", [200, 500], true);
  assert.equal(s.persons.mei.needs.mood, 53, "一天只暖一回");
  assert.equal(s.knock.both, 2);
  assert.equal(G("knockDrift")(s, 2), 1);
  s.turn += 1;
  assert.equal(G("knockDrift")(s, 2), 2);
}

// ---------- 一个人先走 ----------
{
  const s = coded();
  s.persons.qing.alive = false;
  assert.ok(G("knockCan")(s, "qing"));
  assert.equal(phrase(s, "mei", [200, 500]).what, "alone");
  assert.equal(s.knock.alone, s.turn);
  const got = phrase(s, "qing", [200, 500]);
  assert.equal(got.what, "last");
  assert.ok(got.same);
  assert.equal(G("knockCan")(s, "qing"), false, "就这一回");
  assert.equal(phrase(s, "qing", [200, 500]), null);
  assert.equal(s.log.filter((e) => e.knock?.what === "last").length, 1);
  assert.equal(phrase(s, "mei", [200, 500]).what, "alone", "活着的那个照样敲得了，没有人应");
}

// ---------- 下一世听得见 ----------
{
  const s = coded();
  s.phase = "ended"; s.world = null; s.persons.qing.diedAtAge = 80; s.persons.mei.diedAtAge = 81;
  s.ending = G("lifeEnding")(s, C);
  G("legacyAbsorb")(s, C);
  assert.deepEqual(J(s.legacy.past.at(-1).knock), [200, 500]);
  const n = G("legacyRebirth")(s, C);
  assert.equal(n.knock, undefined, "暗号不带过去，得重新认识");
  assert.deepEqual(J(n.legacy.past.at(-1).knock), [200, 500]);
  G("lifeConfirm")(n, C, "qing", NAMES); G("lifeConfirm")(n, C, "mei", NAMES);
  phrase(n, "mei", [205, 490]);
  assert.equal(phrase(n, "qing", [205, 490]).again, true, "这一世又敲出了同一段");
}

// ---------- 房间：两个真人 ----------
const start = (solo) => {
  const { rpc, nk } = fakeNakama();
  const v = String(G("PROTOCOL_VERSION"));
  const a = rpc("rpcLifelineCreate", qing.userId, { name: "小青", solo });
  if (!solo) rpc("rpcLifelineJoin", mei.userId, { code: a.code, name: "小梅" });
  const R = room(nk, rpc("rpcLifelineOpen", qing.userId, { lifelineId: a.lifelineId }).matchId);
  const who = solo ? [qing] : [qing, mei];
  for (const p of who) assert.ok(R.attempt(p, { protocol: v }).accept);
  R.join(who);
  const tap = (p, i, o) => R.msg(p, OP.KNOCK, { i, o });
  const knock = (p, [x, y]) => R.loop([tap(p, 0, 0), tap(p, 1, x), tap(p, 2, x + y)]);
  const until = (f, n = 300) => { for (let i = 0; i < n && !f(); i++) assert.ok(R.loop()); return f(); };
  const born = () => { R.loop(who.map((p) => R.msg(p, OP.ROLL, { confirm: true }))); assert.ok(until(() => R.life().phase === "life")); };
  return { R, tap, knock, until, born };
};
{
  const { R, tap, knock, born } = start(false);
  knock(qing, [300, 400]);
  assert.deepEqual(R.to(mei, OP.KNOCK).map((m) => m.data).slice(0, 3), [{ role: "qing", i: 0, o: 0 }, { role: "qing", i: 1, o: 300 }, { role: "qing", i: 2, o: 700 }]);
  assert.ok(R.to(qing, OP.KNOCK).every((m) => m.data.done), "自己那几下不转回来");
  assert.deepEqual(J(R.life().knock.ward.qing), [300, 400], "后来的人照样听得见");
  born();
  R.loop([tap(qing, 1, 300)]);
  R.loop([tap(qing, 0, 0), tap(qing, 2, 500)]);
  R.loop([tap(qing, 0, 0), tap(qing, 1, 20)]);
  assert.equal(R.life().knock.count.qing, 0, "跳着敲、抖出来的不算");
  for (const bad of [{}, { i: -1 }, { i: 3, o: 1 }, { i: "x" }]) { R.loop([R.msg(qing, OP.KNOCK, bad)]); }
  assert.ok(R.to(qing, OP.ERROR).length >= 1);
  knock(qing, [200, 500]);
  knock(mei, [210, 490]);
  assert.equal(R.to(qing, OP.KNOCK).filter((m) => m.data.what === "code").length, 1);
  assert.deepEqual(J(R.life().knock.code.gaps), [200, 500]);
  R.life().persons.qing.alive = false;
  const before = R.to(mei, OP.KNOCK).length;
  R.loop([tap(qing, 0, 0), tap(qing, 1, 200)]);
  assert.equal(R.to(mei, OP.KNOCK).length, before, "走了的人敲的，三下齐了才一起放");
  R.loop([tap(qing, 2, 700)]);
  assert.equal(R.to(mei, OP.KNOCK).at(-1).data.what, "last");
}

// ---------- 房间：一个人过 ----------
{
  const { R, knock, until, born } = start(true);
  R.loop();
  assert.ok(R.life().knock.ward.mei, "隔壁小床先敲");
  knock(qing, [300, 400]);
  born();
  R.loop([R.msg(qing, OP.KNOCK, { ready: true })]);
  assert.ok(until(() => R.life().knock.lead?.role === "mei", 120), "等不来你，TA 先起头");
  const g = R.life().knock.lead.gaps;
  knock(qing, g);
  assert.ok(R.life().knock.code, "照着敲回去，定下了");
  const n = R.to(qing, OP.KNOCK).length;
  knock(qing, g);
  assert.ok(until(() => R.to(qing, OP.KNOCK).slice(n).some((m) => m.data.role === "mei" && m.data.done && m.data.answer), 80), "平时敲，TA 会应");
  // TA 先走：头一天没人应；过几天再敲，隔很久响了三下
  R.life().persons.mei.alive = false;
  knock(qing, g);
  assert.ok(!until(() => !!R.life().knock.last, 120));
  R.life().knock.alone -= 1;
  knock(qing, g);
  assert.ok(until(() => !!R.life().knock.last, 120), "那一回");
  assert.equal(R.life().knock.last.by, "mei");
}
console.log("✓ 敲三下：像不像、定暗号、平时、最后一回、下一世、房间里转、电脑那一位");
