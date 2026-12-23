// 上班日自己拿主意（content/shifts.yaml、server/src/shift.ts，说明见 docs/CAREER.md 第八节）。
// 钉住：每个行当三种过法都摆得出来 / 照常的一个数不差 / 代价和好处都真的结到账上、没有一种稳赢 / 请了假下午真是自己的 /
// 撤得回来 / 攒够回数打标记、后头的事碰得上 / 晚上有主线的那天不摆加班 / 不上班的人没有 / 消息里带着代价 / 电脑扮的 TA 会跟着请 / 存档往返。
import assert from "node:assert/strict";
import { G, C, NAMES, J } from "./harness.mjs";

const ROLES = ["qing", "mei"];
const S = C.shifts;
const SLOTS = G("SLOTS");
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age >= age) return t; return -1; };

/** 两个人都是某一行、今天要上班、今天没有别的事的一个早上 */
function morning(job, age = 24, seed = 11, flags = []) {
  const s = G("lifeCreate")(seed, C, undefined, "c92");
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  s.turn = turnAtAge(age);
  for (const r of ROLES) s.persons[r].flags.push(job === "job_away" ? "left_city" : job, ...flags);
  G("worldStartDay")(s, C);
  Object.assign(s.world, { rest: false, off: {}, event: null, fate: { mirror: null, qing: null, mei: null } });
  for (const r of ROLES) Object.assign(s.persons[r].needs, { hunger: 80, energy: 80, mood: 70 });
  return s;
}
/** 走到上班的那一段，站到报到的点上 */
function arrive(s, r = "qing") {
  const d = G("worldDuty")(s, C, r);
  const sp = C.map.spots.find((x) => x.id === d.spot);
  s.world.slot = G("worldDutySlots")(d)[0];
  s.world.minute = SLOTS[s.world.slot][0];
  Object.assign(s.world.actors[r], { x: sp.at[0], y: sp.at[1] });
  return sp.id;
}
const act = (s, spot, want, r = "qing") => G("worldAct")(s, C, r, spot, true, want).error;
/** 干到下班，结算。返回这一天这个人身上变了多少 */
function finish(s, r = "qing") {
  const p = s.persons[r], a = s.world.actors[r];
  const was = { money: p.money, energy: p.needs.energy, mood: p.needs.mood, stats: J(p.stats) };
  s.world.minute = a.until;
  G("worldFinish")(s, C, r);
  return { money: p.money - was.money, energy: p.needs.energy - was.energy, mood: p.needs.mood - was.mood, grew: ["body", "mind", "charm"].reduce((n, k) => n + p.stats[k] - was.stats[k], 0) };
}

// ---------- 1. 每个行当：三种过法 ----------
for (const [job, name] of Object.entries(S.jobs)) {
  const got = {};
  for (const want of [undefined, "duty:push", "duty:half"]) {
    const s = morning(job);
    const spot = arrive(s);
    const base = J(G("worldDuty")(s, C, "qing"));
    const ways = J(G("shiftWays")(s, C, "qing"));
    if (!want) {
      assert.ok(ways.some((w) => w.kind === "half" && w.label === name.half), `${job}：半天的摆得出来`);
      // 外地的厂子本来就干到晚上：没有哪一段能再占了
      assert.equal(ways.some((w) => w.kind === "push"), G("worldDutySlots")(base)[1] < SLOTS.length - 1, `${job}：后头还有一段才能多干`);
    } else if (!ways.some((w) => "duty:" + w.kind === want)) {
      assert.match(act(s, spot, want), /今天不行/);
      continue;
    }
    assert.equal(act(s, spot, want), null, `${job} ${want}`);
    const a = s.world.actors.qing;
    assert.equal(a.action, "duty", "做的还是日程那一件：动作、搭伴的口径不变");
    if (want === "duty:half") assert.equal(a.until, S.until);
    if (want === "duty:push") assert.equal(a.until, SLOTS[G("worldDutySlots")(base)[1] + 1][1], "多占一段");
    if (!want) assert.deepEqual(J(G("worldDuty")(s, C, "qing")), base, "照常：日程一个字不变");
    got[want || "plain"] = finish(s);
  }
  const { plain, half } = got, push = got["duty:push"], off = got["duty:half"] || half;
  assert.ok(off.money < plain.money && off.energy > plain.energy && off.mood > plain.mood, `${job}：半天的钱少、不累、心情好`);
  if (push) {
    assert.ok(push.money > plain.money && push.energy < plain.energy && push.mood < plain.mood, `${job}：多干的钱多、更累、心情差`);
    assert.ok(push.grew >= plain.grew, `${job}：多干的长得不比照常少`);
  }
}
console.log(`✓ ${Object.keys(S.jobs).length} 个行当的上班日都有得挑，每种都有得有失`);

// ---------- 2. 请了假，下午是自己的；定了还能撤 ----------
{
  const s = morning("job_desk");
  const spot = arrive(s);
  assert.equal(act(s, spot, "duty:half"), null);
  assert.equal(G("worldCancel")(s, C, "qing"), null, "这一段还没过，撤得回来");
  assert.equal(s.world.shift.qing, undefined);
  assert.equal(s.world.dutyDone.qing, false);
  assert.equal(G("shiftWays")(s, C, "qing").length, 2, "撤了重新挑");
  assert.equal(act(s, spot, "duty:half"), null);
  finish(s);
  s.world.slot = 2; s.world.minute = SLOTS[2][0];
  assert.equal(G("worldDutyOpen")(s, C, "qing"), null, "下午不用再去报到");
  const read = C.map.actions.find((x) => !x.duty && !x.sleep && !x.quick);
  assert.equal(G("worldChosen")(s, C, "qing", read, 2), true, "下午做的算自己挑的，不算逃班");
  assert.equal(act(s, spot, "duty:push"), "今天不行", "一天只上一个班");
  assert.equal(s.world.shift.mei, undefined, "对门照常");
}
console.log("✓ 请了假下午是自己的，定了还能撤");

// ---------- 3. 攒够回数，后头有话等着；存档往返 ----------
for (const [kind, ids] of [["push", { 24: "sh_list", 33: "sh_bowl" }], ["half", { 24: "sh_sheet", 33: "sh_weekday" }]]) {
  const rule = S[kind];
  const s = morning("job_desk");
  for (let i = 1; i <= rule.after; i++) {
    Object.assign(s.world, { dutyDone: {}, shift: {} });
    const spot = arrive(s);
    assert.equal(act(s, spot, "duty:" + kind), null);
    finish(s);
    assert.equal(s.persons.qing.shifts[kind], i);
    assert.equal(s.persons.qing.flags.includes(rule.flag), i >= rule.after, `第 ${i} 回`);
  }
  const back = J(s);
  assert.deepEqual(J(G("lifeUpgrade")(back)), [], "可选字段，存档不用升版本");
  G("lifeRepair")(back, C);
  assert.deepEqual(J(back.persons.qing.shifts), J(s.persons.qing.shifts), "存档往返不丢");
  assert.equal(s.persons.mei.shifts, undefined, "没挑过的人不记");
  // 真在排得出来的日子里碰得上
  for (const [age, id] of Object.entries(ids)) {
    let hit = 0;
    for (let seed = 1; seed <= 400 && !hit; seed++) {
      const d = morning("job_desk", Number(age), seed, [rule.flag, "p_married"]);
      G("worldStartDay")(d, C);
      if (d.world.fate.qing === id || d.world.fate.mei === id) hit = seed;
    }
    assert.ok(hit, `${id}：${age} 岁排得上`);
  }
}
console.log("✓ 同一种过法攒够三回打标记，后头的四件事都排得上");

// ---------- 4. 不该有的时候没有 ----------
{
  const s = morning("job_teach");
  arrive(s);
  const evening = C.story.events.find((e) => G("storySlotIndex")(e) === G("worldDutySlots")(G("worldDuty")(s, C, "qing"))[1] + 1);
  s.world.fate.mirror = evening.id;
  assert.deepEqual(J(G("shiftWays")(s, C, "qing")).map((w) => w.kind), ["half"], "晚一段排着主线：不摆加班，免得把那件事错过去");
  s.world.rest = true;
  assert.equal(G("shiftWays")(s, C, "qing").length, 0, "歇着的日子");
  const kid = morning("job_desk", 10);
  assert.equal(G("shiftWays")(kid, C, "qing").length, 0, "上学的孩子");
  const old = { ...C, shifts: undefined };
  const m = morning("job_desk");
  assert.equal(G("shiftWays")(m, old, "qing").length, 0, "老内容没有这张表：天天照常");
}
// 影子和机器人不点菜单：永远照常
{
  const s = morning("job_desk");
  arrive(s);
  G("worldShadowAct")(s, C, "qing");
  assert.equal(s.world.actors.qing.action, "duty");
  assert.ok(!s.world.shift || !s.world.shift.qing);
}
console.log("✓ 歇着、上学、晚上有主线、老内容、影子：都照旧");

// ---------- 5. 一个人过：电脑扮的 TA ----------
{
  const real = Math.random;
  const day = (close, roll) => {
    const s = morning("job_desk");
    s.bond.close = close;
    const spot = arrive(s), pal = G("palNew")("mei", 10);
    arrive(s, "mei");
    assert.equal(act(s, spot, undefined, "mei"), null);
    assert.equal(act(s, spot, "duty:half"), null);
    Math.random = () => roll;
    try { s.world.playing = true; for (let i = 0; i < 5; i++) G("palThink")(pal, s, C, 10); } finally { Math.random = real; }
    return { s, pal };
  };
  const near = day(80, 0);
  assert.equal(near.s.world.shift.mei, "half", "走得近的跟着请");
  assert.equal(near.s.world.actors.mei.until, S.until);
  assert.equal(near.pal.say.k, "half");
  assert.equal(day(80, 0.99).s.world.shift.mei, undefined, "也有走不开的时候");
  assert.equal(day(10, 0).s.world.shift.mei, undefined, "不熟的不跟");
}
console.log("✓ 你请了半天假，走得近的 TA 多半也请");
console.log("shift.test ✓");
