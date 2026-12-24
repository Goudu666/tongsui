// 性子（server/src/nature.ts、room_nature.ts，docs/NATURE.md）
import assert from "node:assert/strict";
import { G, C, J, NAMES, fakeNakama, room } from "./harness.mjs";

const OP = G("OP");
const N = C.nature;
const life = (seed = 5) => {
  const s = G("lifeCreate")(seed, C, undefined, "c92");
  for (const r of ["qing", "mei"]) G("lifeConfirm")(s, C, r, NAMES);
  s.log = [];
  return s;
};
const plain = C.events.filter((e) => e.kind === "solo" && e.options.length >= 2 && e.options.every((o) => !o.requires && !o.lock) && !(C.secrets || []).some((x) => x.events.includes(e.id)));
/** role 过掉 n 件摆得出 tag 的事，回回都选它；顺手记进长卷 */
const live = (s, role, tag, n, from = 0) => {
  const list = plain.filter((e) => e.options.some((o) => o.tags.includes(tag)) && e.options.some((o) => !o.tags.includes(tag))).slice(0, n);
  list.forEach((e, i) => {
    const o = e.options.find((x) => x.tags.includes(tag));
    G("natureCount")(C, e, o, s.persons[role]);
    s.log.push({ turn: from + i, age: 3 + Math.floor(i / 3), label: "", kind: "solo", minute: 600, events: { qing: null, mei: null, [role]: e.id }, choices: { qing: null, mei: null, [role]: o.id }, shadow: [], resonance: null, text: "" });
  });
  return list;
};
const at10 = (s) => { while (G("lifeAgeAt")(s.turn) < N.ages[0]) s.turn++; G("natureSync")(s, C); return s; };

// ---------- 数 ----------
{
  const s = life();
  live(s, "qing", "adventure", 10);
  const n = s.persons.qing.nature;
  assert.deepEqual([n.n, n.off.adventure, n.got.adventure], [10, 10, 10]);
  assert.ok(n.exp.adventure < 8, "照随便挑一个，选不了这么多回");
  assert.equal(G("natureRank")(C, s.persons.qing)[0], "adventure");
  // 摆得多的那样不占便宜：十回里六回心软、摆了十回；四回不服输、只摆过四回
  const p = { nature: { n: 14, off: { gentle: 10, competitive: 4 }, got: { gentle: 4, competitive: 4 }, exp: { gentle: 4, competitive: 1.3 } } };
  assert.equal(G("natureRank")(C, p)[0], "competitive");
  // 只有一条路可走的不算拿主意；关口不算
  const before = J(s.persons.qing.nature);
  const e = plain[0];
  G("natureCount")(C, { ...e, options: e.options.slice(0, 1) }, e.options[0], s.persons.qing);
  G("natureCount")(C, { ...e, kind: "milestone" }, e.options[0], s.persons.qing);
  assert.deepEqual(J(s.persons.qing.nature), before);
}

// ---------- 真的一件事结下来：本人选的才数，影子替的不数 ----------
{
  const s = life();
  const e = plain[0];
  for (const [who, shadow] of [["qing", false], ["mei", true]]) {
    s.world.event = { eventId: e.id, kind: "solo", roles: [who], choices: {}, shadow: [] };
    G("worldChoose")(s, C, who, e.options[0].id, shadow);
  }
  assert.equal(s.persons.qing.nature.n, 1);
  assert.equal(s.persons.mei.nature, undefined, "影子替选的不算这个人的性子");
}

// ---------- 什么时候问 ----------
{
  const s = life();
  live(s, "qing", "adventure", 9);
  at10(s);
  assert.equal(s.said, undefined, "有一个人还没拿过几回主意：先不问");
  live(s, "mei", "gentle", 9);
  G("natureSync")(s, C);
  G("natureSync")(s, C);
  assert.deepEqual(J(s.said), [{ at: N.ages[0], age: 10 }], "一个岁数只问一回");
  assert.ok(G("natureOwed")(s, "qing") && G("natureOwed")(s, "mei"));
  s.persons.mei.alive = false;
  assert.equal(G("natureOwed")(s, "qing"), null, "只剩一个人了，不问");
}

// ---------- 说、翻开 ----------
{
  const s = life();
  live(s, "qing", "adventure", 9);
  live(s, "mei", "gentle", 9, 1);
  at10(s);
  const say = (r, w, at = N.ages[0]) => G("natureSay")(s, C, r, at, w);
  assert.match(say("qing", "cool").error, /没有这个词/);
  assert.match(say("qing", "gentle", 24).error, /不用说/);
  const close = s.bond.close;
  assert.equal(say("qing", "gentle").entry, undefined);
  assert.match(say("qing", "patient").error, /不用说/, "说了不改");
  let v = J(G("natureView")(s, "mei"))[0];
  assert.deepEqual([v.mine, v.ta, v.open], [null, true, null], "只知道 TA 说过了，不知道说的是什么");
  const { entry } = say("mei", "patient");
  assert.equal(entry.kind, "nature");
  assert.ok(s.bond.close > close, "小的说准了一个，近一点");
  v = J(G("natureView")(s, "qing"))[0];
  assert.deepEqual([v.open.you.said, v.open.you.is, v.open.me.said, v.open.me.is], ["gentle", "gentle", "patient", "adventure"]);
  assert.equal(v.open.me.proof.length, 3);
  assert.ok(v.open.me.proof.every((x) => x.title && x.text && x.age >= 3));
  assert.deepEqual(J(G("natureView")(s, "mei"))[0].open.you, v.open.me, "两边翻开的是同一页");
}

// ---------- 瞒着 TA 的事不拿来作证 ----------
{
  const x = C.secrets.find((k) => k.events.some((id) => C.events.some((e) => e.id === id && e.kind === "solo")));
  const ev = C.events.find((e) => x.events.includes(e.id));
  const o = ev.options.find((k) => x.options.includes(k.id));
  const s = life();
  s.log.push({ turn: 1, age: 20, label: "", kind: "solo", minute: 600, events: { qing: ev.id, mei: null }, choices: { qing: o.id, mei: null }, shadow: [], resonance: null, text: "" });
  assert.equal(G("natureProof")(s, C, "qing", o.tags[0]).length, 0, "还瞒着");
  if (x.knew) { s.persons.mei.flags.push(x.knew); assert.equal(G("natureProof")(s, C, "qing", o.tags[0]).length, 1, "知道了就能摆"); }
}

// ---------- 房间：两个真人各看各的；电脑也会说 ----------
for (const solo of [false, true]) {
  const env = fakeNakama();
  const qing = { userId: "user-a", sessionId: "sa" }, mei = { userId: "user-b", sessionId: "sb" };
  const made = env.rpc("rpcLifelineCreate", qing.userId, solo ? { name: "小满", solo: true, palName: "阿蘅" } : { name: "小满" });
  if (!solo) env.rpc("rpcLifelineJoin", mei.userId, { code: made.code, name: "阿蘅" });
  const R = room(env.nk, env.rpc("rpcLifelineOpen", qing.userId, { lifelineId: made.lifelineId }).matchId);
  R.join(solo ? [qing] : [qing, mei]);
  R.loop([R.msg(qing, OP.ROLL, { confirm: true })].concat(solo ? [] : [R.msg(mei, OP.ROLL, { confirm: true })]));
  for (let i = 0; i < 300 && R.life().phase !== "life"; i++) R.loop();
  const s = R.life();
  s.log = [];
  live(s, "qing", "adventure", 9);
  live(s, "mei", "gentle", 9);
  at10(s);
  G("worldStartDay")(s, C);
  s.world.fate = { mirror: null, qing: null, mei: null };
  R.loop();
  const last = (p) => R.to(p, OP.NATURE).at(-1)?.data.list.at(-1);
  assert.deepEqual([last(qing).mine, last(qing).ta], [null, false]);
  R.loop([R.msg(qing, OP.NATURE, { at: N.ages[0], word: "gentle" })]);
  if (solo) for (let i = 0; i < 200 && !last(qing).open; i++) { R.life().world.event = null; R.loop(); }
  else {
    assert.equal(last(mei).open, null);
    assert.ok(!JSON.stringify(R.to(mei, OP.NATURE)).includes('"gentle"'), "TA 说了什么，翻开以前不发");
    assert.ok(!JSON.stringify(G("snapshot")(R.state, "mei").life.said).includes('"gentle"'));
    R.loop([R.msg(mei, OP.NATURE, { at: N.ages[0], word: "adventure" })]);
    assert.equal(last(mei).open.you.is, "adventure");
  }
  assert.equal(last(qing).open.you.is, "gentle", solo ? "电脑那位也说了" : "翻开");
  assert.ok(R.to(qing, OP.LOG).some((m) => m.data.entries.some((e) => e.kind === "nature")), "写进长卷");
}

console.log("nature.test ✓");
