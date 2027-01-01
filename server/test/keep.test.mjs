// 留一天（server/src/keep.ts、room_keep.ts，docs/KEEP.md）
import assert from "node:assert/strict";
import { G, C, J, NAMES, fakeNakama, room } from "./harness.mjs";

const OP = G("OP");
const qing = { userId: "user-a", sessionId: "sa" };
const mei = { userId: "user-b", sessionId: "sb" };
const CH1 = C.events.filter((e) => e.cue && e.kind === "mirror" && e.stage === "childhood").map((e) => e.id);
const life = (seed = 5) => {
  const s = G("lifeCreate")(seed, C, undefined, undefined, true);
  G("lifeConfirm")(s, C, "qing", NAMES);
  G("lifeConfirm")(s, C, "mei", NAMES);
  return s;
};
/** 往长卷里写一条：第几个日子、什么事、想到一块儿没有 */
const note = (s, turn, kind, id, text, resonance = null) => {
  const e = { turn, age: G("lifeAgeAt")(turn), label: "", kind, minute: 600, events: { qing: id, mei: id }, choices: { qing: null, mei: null }, shadow: [], resonance, text };
  s.log.push(e);
  return e;
};
/** 过了三年的一段童年：四件两个人的事、三回一起走的路 */
const childhood = (s) => {
  s.log = []; s.memories = [];
  note(s, 0, "mirror", CH1[0], "敲了三下。", true);
  note(s, 1, "together", null, "你们是一路去的。");
  note(s, 2, "mirror", CH1[1], "都是一头的灰。", false);
  note(s, 4, "mirror", CH1[2], "撞在兔子头顶上。", true);
  s.memories.push({ title: "半空撞上的圈", eventId: CH1[2], turn: 4, age: 4, vivid: 3 });
  note(s, 5, "together", null, "你们是一路去的。");
  note(s, 6, "mirror", CH1[3], "滚了一地。", false);
  note(s, 9, "together", null, "拽着线跑。");
  note(s, 10, "solo", null, "没念到名字。");
  note(s, 13, "mirror", CH1[1], "第二章的事。", true);
  return s;
};
const picks = (s) => J(s.keep.map((k) => [k.ch, k.qing ?? null, k.mei ?? null]));

// ---------- 摆哪几天 ----------
{
  const s = childhood(life());
  const days = J(G("keepDays")(s, C, 1));
  assert.deepEqual(days.map((d) => d.turn), [0, 2, 4, 9], "三件两个人的事，加一个没什么事的日子，按先后排");
  assert.equal(days[2].text, "撞在兔子头顶上。");
  assert.ok(days[3].plain && days[3].text === "拽着线跑。", "没什么事的那天，挑做得最少的那件");
  assert.ok(days.every((d) => d.title && d.age >= 3 && d.age <= 5));
  assert.deepEqual(J(G("keepDays")(childhood(life()), C, 1)), days, "同一段日子摆出来的是同几天");
  assert.equal(G("keepDays")(s, C, 5).length, 0);
}

// ---------- 什么时候摆 ----------
{
  const s = childhood(life());
  s.turn = 11; G("keepSync")(s, C, 5);
  assert.equal(s.keep, undefined, "还在这一章里不摆");
  s.turn = 12; G("keepSync")(s, C, 5);
  assert.deepEqual(picks(s), [[1, null, null]]);
  G("keepSync")(s, C, 5);
  assert.equal(s.keep.length, 1, "摆过的不再摆");
  const bare = life(); bare.log = []; bare.turn = 12; G("keepSync")(bare, C, 5);
  assert.equal(bare.keep, undefined, "凑不出两天就不问");
  const end = childhood(life()); end.turn = 7; end.phase = "ended"; G("keepSync")(end, C, 4);
  assert.deepEqual(picks(end), [[1, null, null]], "没到章末就走完了，结局上补这一章");
}

// ---------- 各留一天 ----------
{
  const s = childhood(life());
  s.turn = 12; G("keepSync")(s, C, 5);
  const [close, sync] = [s.bond.close, s.bond.sync];
  assert.ok(G("keepPick")(s, C, "qing", 1, 3).error, "没摆出来的日子留不了");
  assert.ok(G("keepPick")(s, C, "qing", 2, 4).error);
  assert.ok(G("keepPick")(s, C, "qing", NaN, NaN).error);
  assert.deepEqual(J(G("keepPick")(s, C, "qing", 1, 4)), {});
  assert.ok(G("keepPick")(s, C, "qing", 1, 0).error, "留下就不改");
  const seen = J(G("keepView")(s, "mei"))[0];
  assert.deepEqual([seen.mine, seen.ta, seen.same, seen.theirs], [null, true, null, null], "只说 TA 留过了，不说哪天");
  assert.equal(G("keepPick")(s, C, "mei", 1, 4).same, true);
  assert.ok(s.bond.close > close && s.bond.sync > sync, "留的是同一天，近一点");
  assert.equal(G("keepView")(s, "qing")[0].theirs, 4, "是同一天，当场就说");
  assert.deepEqual(J(s), J(JSON.parse(JSON.stringify(s))), "存得下来");
}
{
  const s = childhood(life());
  s.turn = 12; G("keepSync")(s, C, 5);
  const close = s.bond.close;
  G("keepPick")(s, C, "qing", 1, 4);
  assert.equal(G("keepPick")(s, C, "mei", 1, 9).same, false);
  assert.equal(s.bond.close, close, "不是同一天，不扣什么");
  const v = J(G("keepView")(s, "qing"))[0];
  assert.deepEqual([v.same, v.theirs], [false, null], "只说不是同一天");
  assert.ok(!JSON.stringify(G("keepView")(s, "qing")).includes('"mei"'), "发出去的那份里翻不出 TA 留的哪天");
  s.phase = "ended";
  assert.equal(G("keepView")(s, "qing")[0].theirs, 9, "走完了才摊开");
}
{
  const s = childhood(life());
  s.turn = 12; G("keepSync")(s, C, 5);
  s.persons.qing.alive = false;
  assert.ok(G("keepPick")(s, C, "qing", 1, 4).error, "走了的，等结局上再挑");
  G("keepPick")(s, C, "mei", 1, 0);
  s.phase = "ended";
  assert.equal(G("keepView")(s, "qing")[0].theirs, null, "自己还没留，先不给看 TA 的");
  assert.ok(!G("keepPick")(s, C, "qing", 1, 4).error);
  assert.equal(G("keepView")(s, "qing")[0].theirs, 0);
}

// ---------- 电脑那一位 ----------
{
  const got = {};
  let quiet = 0;
  for (let seed = 1; seed <= 200; seed++) {
    const s = childhood(life(seed));
    s.turn = 12; G("keepSync")(s, C, 5);
    const t = G("keepTaste")(s, "mei", 1);
    assert.equal(t, G("keepTaste")(s, "mei", 1), "同一个人问两回，答的是同一天");
    got[t] = (got[t] || 0) + 1;
    if (t === 9) quiet++;
  }
  assert.equal(Object.keys(got).length, 4, "哪天都有人留");
  assert.ok(Object.values(got).every((n) => n < 120), "没有一天是人人都留的：" + JSON.stringify(got));
  assert.ok(quiet > 20 && quiet < 80, "三成左右的人爱留没什么事的那天：" + quiet);
}

// ---------- 房间 ----------
const start = (solo) => {
  const { rpc, nk, record } = fakeNakama();
  const v = String(G("PROTOCOL_VERSION"));
  const a = rpc("rpcLifelineCreate", qing.userId, { name: "小青", solo });
  if (!solo) rpc("rpcLifelineJoin", mei.userId, { code: a.code, name: "小梅" });
  const R = room(nk, rpc("rpcLifelineOpen", qing.userId, { lifelineId: a.lifelineId }).matchId);
  const who = solo ? [qing] : [qing, mei];
  for (const p of who) R.attempt(p, { protocol: v });
  R.join(who);
  R.loop(who.map((p) => R.msg(p, OP.ROLL, { confirm: true })));
  for (let i = 0; i < 300 && R.life().phase !== "life"; i++) R.loop();
  assert.equal(R.life().phase, "life");
  return { R, record: () => record(a.lifelineId) };
};
const last = (R, p) => R.to(p, OP.KEEP).at(-1)?.data.list;
const shelf = (R) => { const s = childhood(R.life()); s.keep = [{ ch: 1, days: G("keepDays")(s, C, 1) }]; };
{
  const { R, record } = start(false);
  assert.equal(last(R, qing), undefined, "没摆出来不吭声");
  assert.deepEqual(J(R.sent.filter((x) => x.op === OP.SNAPSHOT).at(-1).data.life.keep), [], "快照里有这一栏，安装包知道服务器认");
  shelf(R); R.loop();
  assert.equal(last(R, qing)[0].days.length, 4);
  const n = R.to(qing, OP.KEEP).length;
  R.loop(); R.loop();
  assert.equal(R.to(qing, OP.KEEP).length, n, "没变就不再发");
  R.loop([R.msg(qing, OP.KEEP, { ch: 1, turn: 4 })]);
  assert.equal(last(R, mei)[0].ta, true);
  assert.equal(last(R, mei)[0].theirs, null);
  R.loop([R.msg(mei, OP.KEEP, { ch: 1, turn: 9 })]);
  assert.deepEqual([last(R, mei)[0].same, last(R, qing)[0].same], [false, false]);
  R.loop([R.msg(mei, OP.KEEP, { ch: 1, turn: 4 })]);
  assert.ok(R.to(mei, OP.ERROR).length > 0, "留下就不改");
  const s = R.life();
  s.phase = "ended"; s.world = null;
  s.keep = s.keep.concat([{ ch: 2, days: [{ turn: 13, age: 6, title: "甲", text: "甲" }, { turn: 14, age: 6, title: "乙", text: "乙" }] }]);
  R.loop([R.msg(qing, OP.KEEP, { ch: 2, turn: 13 })]);
  assert.equal(last(R, qing)[0].theirs, 9, "走完了，两排都摊开");
  assert.equal(last(R, qing)[1].theirs, null);
  assert.equal(record().life.keep[1].qing, 13, "结局上补的那一天当场存下");
}
{
  const { R } = start(true);
  shelf(R);
  for (let i = 0; i < 40; i++) R.loop();
  assert.equal(last(R, qing)[0].ta, false, "TA 也得想一会儿");
  for (let i = 0; i < 160; i++) R.loop();
  assert.equal(last(R, qing)[0].ta, true, "没等你，TA 自己留了");
  assert.equal(last(R, qing)[0].theirs, null);
}
console.log("keep.test: 留一天全部通过");
