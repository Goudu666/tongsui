// 直接在戏台上走完两个人的一辈子。剧情抽样（story.test）不点地图，碰不到这几条路。
import assert from "node:assert/strict";
import { G, C, J, NAMES, fakeNakama, room } from "./harness.mjs";

const roles = ["qing", "mei"];
const stage = C.map.spots.find((sp) => sp.id === "roof_stage");
const work = (s, role, id, once = true) => G("worldAct")(s, C, role, stage.id, once, "puppet_" + id);
function perform(s, role, id) {
  const res = work(s, role, id);
  assert.equal(res.error, null, id + " " + res.error);
  return res.logs?.[0] ?? res.together ?? undefined;
}
function evening(age, s = null, slot = 3) {
  if (!s) {
    s = G("lifeCreate")(11, C);
    for (const r of roles) G("lifeConfirm")(s, C, r, NAMES);
  }
  let t = 0;
  while (G("lifeTimeAt")(t).age < age) t++;
  s.turn = t;
  G("worldStartDay")(s, C);
  const w = s.world;
  w.fate = { mirror: null, qing: null, mei: null };
  w.rest = true;
  w.done = C.events.filter((e) => e.cue).map((e) => e.id); // 楼顶也有由头（cu_eave_kite）：够条件的孩子一站上去就弹牌，没选完开不了锣。这儿只看戏班
  w.slot = slot;
  w.minute = G("SLOTS")[slot][0];
  for (const r of roles) {
    Object.assign(w.actors[r], { x: stage.at[0], y: stage.at[1] });
    w.dutyDone[r] = true;
    s.persons[r].needs = { hunger: 80, mood: 60, energy: 80, clean: 80 };
  }
  return s;
}
const open = (s, r) => J(G("worldView")({ record: { life: s }, moveSeq: {}, presences: {}, tick: 0 }).tracks[r].unlocks);
const finish = (s) => J(G("lifeEnding")(s, C));

// 两道工序能换顺序，担子能换肩，在真存档那样的一次序列化之后还接得上。
for (const [first, second] of [["cut", "voice"], ["voice", "cut"]]) {
  const s = evening(3);
  assert.ok(work(s, "qing", "show").error);
  assert.ok(work(s, "qing", first, false).error, "不能占住一整段反复做");
  assert.equal(s.world.actors.qing.spent ?? 0, 0);
  assert.equal(perform(s, "qing", first).puppet.act, "puppet_" + first);
  assert.ok(!open(s, "mei").includes("puppet_" + first));
  assert.ok(work(s, "mei", first).error);
  assert.ok(!G("worldShadowGo")(s, C, "mei", stage, "puppet_" + second));
  const later = evening(13, J(s));
  assert.equal(perform(later, "mei", second).puppet.memory, "小毛驴开口了");
  assert.equal(later.memories.length, 1);
  assert.ok(later.bond.close > s.bond.close && later.bond.sync > s.bond.sync);
  for (const r of roles) assert.ok(open(later, r).includes("puppet_show"));
  evening(14, later, 0);
  assert.equal(work(later, "mei", "show").error, "现在不是时候");
  evening(14, later);
  perform(later, "qing", "show");
  assert.equal(perform(later, "mei", "show").puppet.memory, "两个人的头一场");
  assert.equal(later.memories.length, 2);
  const firstShow = later.log.filter((e) => e.puppet?.act === "puppet_show");
  assert.equal(firstShow.length, 2);
  assert.equal(firstShow[1].kind, "together");
  assert.equal(later.log.filter((e) => e.text === firstShow[1].text).length, 1, "同台只写一次，搭伴统计和回忆都在");
  assert.ok(work(later, "qing", "paid").error);

  evening(25, later);
  const money = later.persons.qing.money;
  perform(later, "qing", "paid");
  assert.equal(G("moneyText")(later.persons.qing.money - money, G("moneyGrown")(later)), "1200 块", "成年后签下堂会，折子按年写");
  perform(later, "mei", "free");
  assert.ok(!open(later, "qing").includes("puppet_teach") && !open(later, "mei").includes("puppet_gig"));
  assert.ok(work(later, "mei", "paid").error && work(later, "qing", "free").error);
  evening(45, later);
  const beforeGig = later.persons.qing.money;
  perform(later, "qing", "gig");
  assert.equal(G("moneyText")(later.persons.qing.money - beforeGig, G("moneyGrown")(later)), "900 块");
  perform(later, "mei", "teach");
  assert.equal(later.persons.qing.money, money + 7);
  assert.ok(later.world.actors.mei.did.s.charm > 0);
  assert.ok(work(later, "qing", "return").error);

  evening(60, later);
  assert.ok(work(later, "qing", "gig").error);
  perform(later, "qing", "return");
  assert.notEqual(finish(later).pair, "e_puppet");
  assert.equal(perform(later, "qing", "return"), undefined, "独唱不重复记长卷");
  evening(65, later);
  perform(later, "mei", "return");
  assert.equal(perform(later, "qing", "return").puppet.memory, "往后走半步");
  assert.ok(work(later, "mei", "return").error);
  assert.deepEqual(finish(later), { pair: "e_puppet", lives: { qing: "l_puppet_paid", mei: "l_puppet_teacher" } });
}
console.log("✓ 楼顶影戏班：跨年分工 / 时间门槛 / 两条互斥的营生 / 独唱后再同台 / 双人结局和两张个人小结");

// 单人恰好一个傍晚。只有亲自登过台的人能签约，搭档参与过别的工序也不冒领。
{
  const s = evening(7);
  for (const id of ["cut", "voice", "show"]) perform(s, "qing", id);
  assert.equal(s.memories.length, 0);
  assert.equal(s.world.actors.qing.spent, 180);
  evening(24, s, 0);
  const before = JSON.stringify(s);
  assert.match(work(s, "qing", "paid").error, /不够/);
  assert.equal(JSON.stringify(s), before);
  assert.ok(work(s, "mei", "free").error);
  perform(s, "qing", "free");
  assert.equal(s.world.actors.qing.spent, 90);
}
// 留个没完的活儿，老来补戏。只有光顾了戏台但没动过手不算
{
  const s = evening(10);
  perform(s, "qing", "try");
  const blank = evening(60, J(s));
  assert.ok(work(blank, "qing", "finish").error);
  perform(s, "mei", "voice");
  evening(25, s);
  assert.ok(work(s, "qing", "cut").error && work(s, "mei", "free").error);
  evening(60, s);
  perform(s, "qing", "finish");
  perform(s, "mei", "finish");
  assert.equal(s.memories[0].title, "迟了几十年的戏");
  assert.equal(finish(s).lives.qing, "l_puppet_late");
  assert.ok(work(s, "qing", "finish").error);
}
console.log("✓ 一个人也能包下两道工序 / 剩下的时间不够时不扣 / 只动了手没开锣，六十岁能补上");

// 跑电脑本人的决策。跟着真人时必须发带 once 和 action 的 ACT，不能错发成「伸手比一只兔子」
{
  const s = evening(8);
  perform(s, "qing", "cut");
  const pal = G("palNew")("mei", 10);
  pal.slotKey = s.turn + ":" + s.world.slot;
  pal.wait = 0;
  const op = J(G("palThink")(pal, s, C, 10))[0];
  assert.equal(op.op, G("OP").ACT);
  assert.deepEqual(op.body, { action: "puppet_voice", spot: stage.id, once: true });
  perform(s, "mei", "voice");
  perform(s, "qing", "show");
  assert.equal(G("palYourThing")(pal, s, C).act.id, "puppet_show");
  assert.equal(G("puppetPartner")(s, C, "mei", stage, "puppet_paid"), null);
}
// 新版电脑可以放下自己的打算。还在路上和已经定了，都得带上正确的戏台菜单项。
for (const sent of [false, true]) {
  const s = evening(8);
  const pal = G("palNew")("mei", 10);
  pal.slotKey = s.turn + ":" + s.world.slot;
  pal.wait = 0;
  const spot = C.map.spots.find((x) => x.id === "roof_pigeon");
  pal.plan = { spot, act: C.map.actions.find((x) => x.id === "play_roof"), why: "fun", sent };
  if (sent) {
    s.world.actors.mei.x = spot.at[0];
    assert.equal(G("worldAct")(s, C, "mei", spot.id).error, null);
  }
  perform(s, "qing", "voice");
  const before = JSON.stringify(s);
  const random = Math.random;
  let op;
  try {
    Math.random = () => 0.99; // 普通邀约会被婉拒的点数，戏台补位仍得来
    op = J(G("palThink")(pal, s, C, 10))[0];
  } finally { Math.random = random; }
  assert.equal(JSON.stringify(s), before, "改主意只写在电脑心里，等房间收到消息再动局面");
  if (sent) {
    assert.equal(op.op, G("OP").CANCEL);
    assert.equal(pal.plan.act.id, "puppet_cut");
  } else {
    assert.equal(op.op, G("OP").ACT);
    assert.deepEqual(op.body, { action: "puppet_cut", spot: stage.id, once: true });
  }
}
console.log("✓ 电脑对门会主动补位，也能同台演出，改主意时只发消息");

// 同一跳两人点同一道工序，只有先到的那份会扣时间。补足工序后两个人同时上台，存档里也只留一份同台记录。
{
  const { nk, rpc, record } = fakeNakama();
  const op = G("OP");
  const [q, m] = roles.map((role) => ({ userId: "u-" + role, sessionId: "s-" + role }));
  const line = rpc("rpcLifelineCreate", q.userId, { name: NAMES.qing });
  rpc("rpcLifelineJoin", m.userId, { code: line.code, name: NAMES.mei });
  const R = room(nk, rpc("rpcLifelineOpen", q.userId, { lifelineId: line.lifelineId }).matchId);
  R.join([q, m]);
  R.loop([q, m].map((p) => R.msg(p, op.ROLL, { confirm: true })));
  evening(8, R.life());
  const act = (p, job) => R.msg(p, op.ACT, { spot: stage.id, once: true, action: "puppet_" + job });
  R.loop([act(q, "cut"), act(m, "cut")]);
  assert.equal(R.life().world.actors.qing.spent, 60);
  assert.equal(R.life().world.actors.mei.spent ?? 0, 0);
  R.loop([act(m, "voice")]);
  for (const r of roles) assert.ok(open(R.life(), r).includes("puppet_show"));
  R.sent.length = 0;
  R.loop([act(q, "show"), act(m, "show")]);
  const logs = R.sent.filter((x) => x.op === op.LOG).flatMap((x) => x.data.entries);
  assert.deepEqual(logs.map((e) => e.kind), ["puppet", "together"]);
  assert.equal(logs[1].puppet.memory, "两个人的头一场");
  R.leave([q, m]);
  const saved = record(line.lifelineId).life;
  assert.equal(saved.memories.length, 2);
  assert.equal(saved.log.filter((e) => e.puppet?.act === "puppet_show").length, 2);
  for (const r of roles) assert.ok(saved.persons[r].flags.includes("puppet_show"));
}
console.log("✓ 双人房间同一跳抢工序不多扣 / 同时开锣 / 广播不重复 / 离开后存档留着");
