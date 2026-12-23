// 习惯（docs/HABIT.md）：属性过一道坎，从三个习惯里挑一个，跟一辈子；养满十年、三十年各长一档。
// 钉住：内容齐全 / 过坎和岁数 / 一天挑一个、先低坎 / 只能挑摆着的 / 养满年头长一档 / 老了掉下去的坎不收回 /
// 每一条规矩真的改了数、叠起来有封顶 / 不挑的人一分不动 / 内容修复、存档往返 / 房间里的消息、WORLD、电脑对门自己挑且不重样。
import assert from "node:assert/strict";
import { G, C, NAMES, J, fakeNakama, room } from "./harness.mjs";

const ROLES = ["qing", "mei"];
const OP = G("OP");
const H = C.habits;
const def = (id) => H.list.find((h) => h.id === id);
const byFx = (fx) => H.list.find((h) => h.fx === fx);
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age >= age) return t; return -1; };
const due = (s, r = "qing") => J(G("habitDue")(s, C, r));
const pick = (s, id, r = "qing") => G("habitPick")(s, C, r, id);
const near = (a, b, msg) => assert.ok(Math.abs(a - b) < 1e-6, `${msg}：${a} ≈ ${b}`);

function lifeAt(age, seed = 11) {
  const s = G("lifeCreate")(seed, C, undefined, "c92");
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  s.turn = turnAtAge(age);
  G("worldStartDay")(s, C);
  for (const r of ROLES) for (const k of ["body", "mind", "charm"]) { s.persons[r].stats[k] = 3; if (s.persons[r].peak) s.persons[r].peak[k] = 3; }
  return s;
}
/** 直接给一个习惯（量规矩用，不走过坎） */
function give(s, id, r = "qing", lv = 0) {
  const p = s.persons[r];
  p.habits = (p.habits || []).concat([{ id, age: 7, turn: 0, lv }]);
}

// ---------- 0. 内容 ----------
{
  assert.equal(H.tiers.length, 3);
  for (const st of ["body", "mind", "charm"]) for (const tier of [1, 2, 3]) assert.equal(H.list.filter((h) => h.stat === st && h.tier === tier).length, 3, `${st} 第 ${tier} 道坎摆三个`);
  assert.equal(new Set(H.list.map((h) => h.fx)).size, H.list.length, "一个习惯改一条规矩，不重样");
  for (const h of H.list) {
    assert.ok(h.v[0] < h.v[1] && h.v[1] < h.v[2], `${h.id}：越养越灵`);
    assert.equal(h.does.length, 3);
    assert.ok(h.does.every((d) => !d.includes("{v}")), `${h.id}：数填好了`);
  }
  assert.equal(OP.HABIT, 35);
  assert.ok(Array.from(G("CLIENT_OPS")).includes(OP.HABIT));
}

// ---------- 1. 过坎、岁数、先后 ----------
{
  const [t1, t2, t3] = H.tiers;
  const s = lifeAt(t1.age - 1);
  s.persons.qing.stats.body = t1.need;
  assert.equal(due(s), null, "分到了，岁数没到");
  s.turn = turnAtAge(t1.age);
  assert.deepEqual(due(s), { stat: "body", tier: 1 });
  assert.equal(due(s, "mei"), null, "对门没到分");
  s.persons.qing.stats.body = t1.need - 0.01;
  assert.equal(due(s), null, "差一点也不算");
  // 几道坎一起过的：先低坎，一样高的先拿手的
  s.turn = turnAtAge(t3.age);
  Object.assign(s.persons.qing.stats, { body: t3.need, mind: 9.5, charm: t1.need });
  assert.deepEqual(due(s), { stat: "mind", tier: 1 });
  assert.match(pick(s, "dawn").error, /挑不了/, "还没轮到的坎挑不了");
  assert.match(pick(s, "legs").error, /挑不了/, "别的项挑不了");
  assert.match(pick(s, "nope").error, /挑不了/);
  const rng = s.rng;
  const e = pick(s, "ask").entry;
  assert.equal(e.kind, "habit");
  assert.equal(e.text, def("ask").on);
  assert.deepEqual(J(e.habit), { role: "qing", id: "ask", name: def("ask").name, lv: 0, does: def("ask").does[0] });
  assert.equal(s.log.at(-1), e);
  assert.equal(s.rng, rng, "挑习惯不吃随机数");
  assert.ok(s.persons.qing.flags.includes("hb_ask"));
  assert.equal(due(s), null, "一天只养成一个");
  assert.match(pick(s, "sit").error, /没有习惯可挑/);
  s.turn++;
  assert.deepEqual(due(s), { stat: "body", tier: 1 }, "第二天接着下一项");
  pick(s, "legs"); s.turn++;
  pick(s, "laugh"); s.turn++;
  assert.deepEqual(due(s), { stat: "mind", tier: 2 }, "低坎都挑完了才到第二道");
  assert.ok(t2.need > t1.need);
  // 老了掉下去的不算白过：到过的坎照样能挑
  const o = lifeAt(70);
  o.persons.qing.peak = { ...o.persons.qing.stats, body: 8 };
  assert.deepEqual(due(o), { stat: "body", tier: 1 });
  o.persons.qing.alive = false;
  assert.equal(due(o), null);
  assert.equal(G("habitView")(o, C, "qing"), null);
}

// ---------- 2. 养满年头长一档 ----------
{
  const s = lifeAt(20);
  s.persons.qing.stats.body = 7;
  pick(s, "legs");
  const wake = (age) => { s.turn = turnAtAge(age); const out = []; G("habitSync")(s, C, out); return out; };
  assert.equal(wake(29).length, 0);
  const ten = wake(30);
  assert.equal(ten.length, 1);
  assert.equal(ten[0].text, def("legs").ten);
  assert.equal(ten[0].habit.lv, 1);
  assert.equal(G("habitVal")(C, s.persons.qing, "walk"), def("legs").v[1]);
  assert.equal(wake(35).length, 0, "一档只说一回");
  const old = wake(50);
  assert.equal(old[0].habit.lv, 2);
  assert.equal(old[0].habit.does, def("legs").does[2]);
  assert.deepEqual(J(G("habitView")(s, C, "qing").got), [["legs", 2, 20]]);
}

// ---------- 3. 每一条规矩都真的改了数 ----------
{
  const v0 = (fx) => byFx(fx).v[0];
  // 状态打折
  const s = lifeAt(20), p = s.persons.qing;
  p.needs = { hunger: 80, energy: 10, mood: 0, clean: 80 };
  near(G("worldEfficiency")(C, p), 0.36, "心情坏又累");
  give(s, "sit"); give(s, "grit");
  near(G("worldEfficiency")(C, p), Math.round(v0("steady") * v0("grit") * 100) / 100, "坐得住、扛得住");
  // 成长加成
  const g = lifeAt(35);
  const grow = (duty, slot, times, again, first) => J(G("habitGrow")(g, C, "qing", duty, slot, times, again, first));
  assert.deepEqual(grow(false, 0, 1, 1, 0), { x: 1, by: [] }, "没有习惯：乘一");
  give(g, "dawn");
  near(grow(false, 0, 1, 0, 1).x, 1 + v0("dawn"), "早上");
  near(grow(false, 2, 1, 0, 1).x, 1, "下午不算");
  near(grow(true, 0, 1, 0, 1).x, 1, "上学上班不算");
  give(g, "streak"); give(g, "fresh"); give(g, "late");
  near(grow(true, 0, 1, 0, 1).x, 1 + v0("late"), "学到老：上班也算");
  near(grow(false, 0, 1, 1, 0).x, 1 + Math.min(H.cap, v0("dawn") + v0("streak") + v0("late")), "叠起来有封顶");
  near(grow(false, 2, 4, 3, 1).x, 1 + Math.min(H.cap, v0("late") + v0("streak") * 0.75 + v0("fresh") * 0.25), "整段的按几遍折");
  g.turn = turnAtAge(25);
  near(grow(false, 2, 1, 1, 0).x, 1 + v0("streak"), "三十以前「学到老」不算");
  assert.deepEqual(grow(false, 2, 1, 1, 0).by, [["streak", Math.round(v0("streak") * 100)]]);
  // 搭伴
  const t = lifeAt(20);
  t.persons.mei.stats.mind = 5;
  const b0 = G("worldBoost")(C, t.persons.qing, t.persons.mei, "mind");
  give(t, "ask"); give(t, "guide", "mei");
  near(G("worldBoost")(C, t.persons.qing, t.persons.mei, "mind") - b0, v0("together") + v0("mentor"), "爱问人、带得动人");
  give(t, "copy");
  near(G("worldBoost")(C, t.persons.qing, t.persons.mei, "mind") - b0, v0("together") + v0("mentor") + (b0 - G("TOGETHER_BOOST")) * v0("lead"), "取长补短");
  // 触类旁通：弱的那项跟着长
  const gains = { mind: 0.4 };
  t.persons.qing.stats.body = 2; give(t, "link");
  G("habitSpill")(C, t.persons.qing, gains);
  near(gains.body, 0.4 * v0("spill"), "触类旁通");
  // 精力、心情少费
  give(t, "tough"); give(t, "easy");
  const n = G("habitNeeds")(C, t.persons.qing, { energy: -10, mood: -10, hunger: -10 });
  near(n.energy, -10 * (1 - v0("stamina")), "使不完的劲"); near(n.mood, -10 * (1 - v0("easy")), "心宽"); near(n.hunger, -10, "别的不动");
  assert.equal(G("habitNeeds")(C, t.persons.qing, { mood: 8 }).mood, 8, "往上涨的不打折");
  // 钱
  give(t, "ledger"); t.persons.qing.money = 100;
  near(G("habitThrift")(C, t.persons.qing, 20), 20 * v0("thrift"), "记账");
  near(t.persons.qing.money, 100 + 20 * v0("thrift"), "省下来的回到兜里");
  // 工钱
  const work = C.tracks.find((x) => x.duty && x.duty.money > 1);
  const w0 = G("worldWage")(C, t.persons.qing, work.duty, 20);
  give(t, "earn");
  near(G("worldWage")(C, t.persons.qing, work.duty, 20), Math.round(w0 * (1 + v0("wage")) * 10) / 10, "会办事");
  // 门路：一回顶一回半
  const walk = C.map.actions.find((a) => a.tie);
  const c1 = lifeAt(20), c2 = lifeAt(20);
  give(c2, "sweet");
  const nOf = (x) => { G("circleWalk")(C, x.persons.qing, walk, 1); return Object.values(x.persons.qing.ties || {})[0]; };
  near(nOf(c2) / nOf(c1), v0("tie"), "嘴甜");
  // 检定
  const ck = { stat: "mind", dc: 5 };
  const a = lifeAt(20), q0 = G("growthCheckChance")(C, ck, a.persons.qing, null, 0).p;
  give(a, "sure");
  near(G("growthCheckChance")(C, ck, a.persons.qing, null, 0).p - q0, v0("check"), "心里有数");
}
{
  // 睡觉、岁数、亲近、见面：一天过完比一比（两份一样的人生，只差一个习惯）
  const night = (age, id, prep) => {
    const out = [null, id].map((h) => {
      const s = lifeAt(age);
      if (h) give(s, h);
      prep(s);
      G("lifeEndDay")(s, C);
      return s;
    });
    return out;
  };
  const tired = (s) => { s.persons.qing.needs.energy = 2; s.persons.qing.needs.mood = 20; };
  let [x, y] = night(20, "sleep", tired);
  assert.ok(y.persons.qing.needs.energy >= byFx("wake").v[0] && y.persons.qing.needs.energy >= x.persons.qing.needs.energy, "睡得香");
  [x, y] = night(20, "letgo", tired);
  near(y.persons.qing.needs.mood - x.persons.qing.needs.mood, byFx("forget").v[0], "不记仇");
  [x, y] = night(72, "stroll", (s) => { s.persons.qing.stats.body = 8; });
  assert.ok(y.persons.qing.stats.body > x.persons.qing.stats.body, "饭后走走：掉得少");
  [x, y] = night(20, "miss", (s) => { s.bond.close = 80; s.world.warm = false; });
  assert.ok(y.bond.close > x.bond.close, "惦记人：淡得慢");
}

// ---------- 4. 做一件事：身上的提示、不挑的人一分不动 ----------
{
  const act = C.map.actions.find((a) => a.stats && a.stats.mind > 0 && !a.duty && !a.quick && !a.learns && a.money >= 0 && C.map.spots.some((sp) => sp.actions.includes(a.id)));
  const sp = C.map.spots.find((x) => x.actions.includes(act.id));
  const go = (id) => {
    const s = lifeAt(20);
    s.persons.qing.needs = { hunger: 80, energy: 80, mood: 60, clean: 80 };
    if (id) give(s, id);
    G("worldActOnce")(s, C, "qing", sp, act, 1, 60);
    return s;
  };
  const none = go(null), had = go("fresh");
  const did = (s) => s.world.actors.qing.did;
  assert.ok(did(none), `${act.id} 做成了`);
  assert.equal(did(none).hb, undefined, "没有习惯：不带这个字段");
  assert.deepEqual(J(did(had).hb), [["fresh", Math.round(def("fresh").v[0] * 100)]]);
  assert.ok(had.persons.qing.stats.mind > none.persons.qing.stats.mind);
}
{
  // 影子替两个人过一辈子：摆过，没人挑，存档里就没有这个字段
  const s = G("lifeCreate")(5, C, undefined, "c92");
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  const online = { qing: false, mei: false };
  let guard = 0;
  while (s.phase !== "ended" && guard++ < 400000) {
    G("worldAdvance")(s, C, 0.1, online);
    const pe = s.world && s.world.event;
    if (pe) for (const r of pe.roles) if (s.world.event === pe && !pe.choices[r]) G("worldChoose")(s, C, r, G("lifeShadowChoose")(s, C, r, pe.eventId), false);
  }
  assert.equal(s.phase, "ended");
  for (const r of ROLES) assert.equal(s.persons[r].habits, undefined);
  assert.ok(!s.log.some((e) => e.kind === "habit"));
}

// ---------- 5. 内容修复、存档往返 ----------
{
  const s = lifeAt(20);
  s.persons.qing.stats.body = 7;
  pick(s, "legs");
  give(s, "gone_habit");
  s.persons.qing.flags.push("hb_gone_habit");
  const back = J(s);
  assert.deepEqual(J(G("lifeUpgrade")(J(s))), [], "可选字段，存档不用升版本");
  const notes = Array.from(G("lifeRepair")(back, C));
  assert.ok(notes.some((n) => n.includes("gone_habit")));
  assert.deepEqual(J(back.persons.qing.habits.map((h) => h.id)), ["legs"]);
  assert.ok(!back.persons.qing.flags.includes("hb_gone_habit") && back.persons.qing.flags.includes("hb_legs"));
  assert.ok(!Array.from(G("lifeRepair")(back, C)).some((n) => n.includes("习惯")), "修过的不再报");
}

// ---------- 6. 房间里：消息、WORLD、电脑对门 ----------
{
  const TICK = G("TICK_RATE");
  const { nk, rpc } = fakeNakama();
  const ME = "user-habit";
  const made = rpc("rpcLifelineCreate", ME, { name: "小满", solo: true });
  const opened = rpc("rpcLifelineOpen", ME, { lifelineId: made.lifelineId });
  const r = room(nk, opened.matchId);
  const me = { userId: ME, sessionId: "s-habit", username: "me", node: "n" };
  assert.ok(r.attempt(me, { protocol: String(G("PROTOCOL_VERSION")) }).accept);
  r.join([me]);
  for (let i = 0; i < 12 * TICK; i++) r.loop();
  r.loop([r.msg(me, OP.ROLL, { confirm: true })]);
  assert.equal(r.life().phase, "life");
  const world = () => { let w = {}; for (const m of r.to(me, OP.WORLD)) w = { ...w, ...m.data }; return w; };
  r.loop();
  const theirs = r.state.record.solo, mine = G("lifeOther")(theirs);
  assert.deepEqual(world().habits[mine], { got: [], offer: null }, "三岁：什么都没有");
  const life = r.life(); // 每个 tick 换一份普通对象：往后都重新拿
  const habits = (x) => J((r.life().persons[x].habits || []).map((h) => h.id));
  life.turn = turnAtAge(H.tiers[0].age);
  G("worldStartDay")(life, C);
  life.world.fate = { mirror: null, qing: null, mei: null };
  for (const x of ROLES) { life.persons[x].stats.body = H.tiers[0].need + 0.5; life.persons[x].stats.mind = 3; life.persons[x].stats.charm = 3; }
  for (let i = 0; i < 3; i++) r.loop();
  assert.deepEqual(world().habits[mine].offer, { stat: "body", tier: 1 });
  r.loop([r.msg(me, OP.HABIT, { id: "calm" })]);
  assert.equal(habits(mine).length, 0, "不在摆着的三个里：不收");
  r.loop([r.msg(me, OP.HABIT, {})]);
  assert.equal(habits(mine).length, 0, "坏消息不收");
  // 挑 TA 本来最想挑的那一个：TA 就得换一个
  const want = H.list.filter((h) => h.stat === "body" && h.tier === 1).map((h) => h.id).sort((a, b) => G("wishOrder")(life.seed, theirs, a) - G("wishOrder")(life.seed, theirs, b));
  r.loop([r.msg(me, OP.HABIT, { id: want[0] })]);
  assert.deepEqual(habits(mine), [want[0]]);
  const logs = r.to(me, OP.LOG).flatMap((m) => m.data.entries || []).filter((e) => e.kind === "habit");
  assert.equal(logs.length, 1, "养成了，长卷来一条");
  for (let i = 0; i < 12 * TICK; i++) r.loop();
  assert.deepEqual(habits(theirs), [want[1]], "电脑对门琢磨一会儿也挑，不和你重样");
  assert.deepEqual(world().habits[mine], { got: [[want[0], 0, H.tiers[0].age]], offer: null });
}

console.log("habit.test ✓");
