// 心思（docs/FOCUS.md）：过一道关定一回这几年图什么，定了日子自己往下过，碰上事才停下来问人。
// 钉住：没定过的人一分不变 / 什么时候该定、摆得出哪几样 / 劲头怎么攒、换了归零、两个人一样快一倍 / 收工记账 / 内容修复、存档往返 /
// 房间：定了不用再按、人自己走完一天；自己上手的那一段归人、下一段接着；看着卡不走；路上的旧 MOVE 不顶；岔口；电脑对门也定；离开的人不照着过。
import assert from "node:assert/strict";
import { G, C, NAMES, J, fakeNakama, room } from "./harness.mjs";

const ROLES = ["qing", "mei"];
const OP = G("OP");
const F = C.focus;
const TICK = 10;
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age >= age) return t; return -1; };
const can = (s, r = "qing") => J(G("focusCan")(s, C, r).map((f) => f.id));
const pick = (s, id, r = "qing") => G("focusPick")(s, C, r, id);
const due = (s, r = "qing") => G("focusDue")(s, C, r);
// 房间里的机器人掷 Math.random：按固定的种子来，红了能照着重放
let birth = 97;
Math.random = () => { birth = (Math.imul(birth, 1664525) + 1013904223) >>> 0; return birth / 4294967296; };

function lifeAt(age, seed = 11) {
  const s = G("lifeCreate")(seed, C, undefined, "c92");
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  s.turn = turnAtAge(age);
  G("worldStartDay")(s, C);
  s.world.fate = { mirror: null, qing: null, mei: null };
  return s;
}

// ---------- 0. 内容、消息号 ----------
{
  assert.equal(OP.FOCUS, 40);
  assert.ok(Array.from(G("CLIENT_OPS")).includes(OP.FOCUS));
  for (const f of F.list) {
    assert.ok(f.down.length && f.cost, `${f.id}：没有白给的`);
    for (const st of ["childhood", "teen", "young", "middle", "old"]) assert.ok(G("focusName")(f, st), `${f.id} 在 ${st} 有叫法`);
  }
}

// ---------- 1. 什么时候定、摆哪几样 ----------
{
  const s = lifeAt(3);
  s.world.fate.mirror = "s1_meet";
  assert.equal(due(s), false, "头一回见面还没演，先不问");
  assert.match(pick(s, "study").error, /见着人/);
  assert.equal(G("skimDay")(s, C), false, "见面那一场不剪");
  s.world.done.push("s1_meet");
  assert.equal(due(s), true, "认识了就问头一回");
  assert.deepEqual(can(s), ["study", "body", "people", "you", "free"], "三岁：挣钱、手艺、孩子都不摆");
  assert.match(pick(s, "earn").error, /定不了/);
  s.world.fate.milestone = "m_x";
  assert.equal(due(s), false, "关口还没过完先不问");
  delete s.world.fate.milestone;
  const e = pick(s, "study");
  assert.equal(e.entry.kind, "focus");
  assert.equal(due(s), false);
  s.turn = turnAtAge(F.ages[1]) - 1;
  assert.equal(due(s), false, "没到下一道");
  s.turn = turnAtAge(F.ages[1]);
  assert.equal(due(s), true, "到了岁数再问");
  assert.ok(can(lifeAt(20)).includes("earn") && !can(lifeAt(20)).includes("home"), "没孩子不摆陪孩子");
  const k = lifeAt(32);
  k.persons.qing.flags.push("has_kid");
  G("kidSync")(k, C);
  assert.ok(can(k).includes("home"));
  k.persons.mei.alive = false;
  assert.ok(!can(k).includes("you"), "对门走了，不摆跟 TA 一块儿");
}

// ---------- 2. 没定过的人一分不变；劲头 ----------
{
  const s = lifeAt(8);
  const p = s.persons.qing;
  const study = C.map.actions.find((a) => !a.duty && !a.quick && a.stats.mind > 0), run = C.map.actions.find((a) => !a.duty && a.stats.body > 0 && !a.stats.mind);
  assert.equal(G("focusGrow")(C, p, study), 1);
  assert.equal(G("focusSolo")(C, p), 0.7, "没定过：各自的事还是七成");
  const before = JSON.stringify(s);
  G("focusDayEnd")(s, C);
  assert.equal(JSON.stringify(s), before, "收工也不动");
  pick(s, "study");
  assert.equal(G("focusGrow")(C, p, study), 1, "刚定下来还没有劲头");
  const day = (r = "qing", a = study.id) => { s.world.segs = { [r]: [{ f: 960, t: 1080, a, l: "写作业", tg: true }] }; G("focusDayEnd")(s, C); };
  day();
  assert.equal(G("focusGrow")(C, p, study), 1 + F.grow);
  assert.equal(G("focusGrow")(C, p, run), 1, "不对路的事不多长");
  day("qing", run.id);
  assert.equal(p.focus.n, 1, "没照着过的那天不算");
  for (let i = 0; i < 9; i++) day();
  assert.equal(G("focusGrow")(C, p, study), 1 + F.max, "封顶");
  assert.equal(p.focus.acts["写作业"], 1200);
  // 同一天改主意不留案底；隔天换了收成一段
  s.turn += 1;
  pick(s, "body");
  assert.equal(p.focused.length, 1);
  assert.deepEqual([p.focused[0].id, p.focused[0].top, p.focused[0].n], ["study", "写作业", 10]);
  assert.ok(p.flags.includes("fd_study") && p.flags.includes("fo_body") && !p.flags.includes("fo_study"), "标记跟着换");
  assert.equal(G("focusGrow")(C, p, run), 1, "换了心思，劲头从头攒");
  pick(s, "free");
  assert.equal(p.focused.length, 1, "一天里反复改不留案底");
  assert.equal(G("focusSolo")(C, p), 0.9, "由着性子来：碰上的事多");
  // 接着来：劲头不断
  p.focus = { ...p.focus, id: "body", k: 3, age: F.ages[1] };
  p.flags = p.flags.filter((f) => f !== "fo_free").concat("fo_body");
  s.turn = turnAtAge(F.ages[3]);
  pick(s, "body");
  assert.equal(p.focus.k, 3);
}

// ---------- 3. 两个人一样，劲头快一倍 ----------
{
  const s = lifeAt(8);
  pick(s, "study"); pick(s, "study", "mei");
  assert.equal(G("focusPact")(s), true);
  const study = C.map.actions.find((a) => !a.duty && !a.quick && a.stats.mind > 0);
  s.world.segs = { qing: [{ f: 960, t: 1080, a: study.id, l: "写作业" }], mei: [] };
  G("focusDayEnd")(s, C);
  assert.equal(s.persons.qing.focus.k, F.pact);
  assert.equal(s.persons.mei.focus.k, 0, "没照着过的那个不沾光");
}

// ---------- 4. 照这样过到哪儿 ----------
{
  const s = lifeAt(10); // 九岁那道关已经过了，眼前是小升初
  for (const r of ROLES) Object.assign(s.persons[r].stats, { mind: 4, body: 4, charm: 4 });
  const v = J(G("focusView")(s, C, "qing", false));
  assert.equal(v.due, true);
  assert.ok(v.aim.study, "念书说得出能到几分");
  assert.ok(v.aim.study.to > v.aim.study.have, `朝着它使劲会涨：${JSON.stringify(v.aim.study)}`);
  assert.equal(v.aim.free, undefined, "看不到分上的不说");
  assert.deepEqual(J(G("focusView")(s, C, "qing", false)), v, "同一天再问一遍是同一份");
}

// ---------- 5. 内容修复、存档往返 ----------
{
  const s = lifeAt(8);
  pick(s, "study");
  s.persons.qing.focus = { ...s.persons.qing.focus, id: "gone" };
  s.persons.qing.flags.push("fo_gone");
  s.persons.qing.focused = [{ id: "gone2" }, { id: "body" }];
  const notes = [];
  G("focusRepair")(s, C, notes);
  assert.equal(s.persons.qing.focus, undefined);
  assert.ok(!s.persons.qing.flags.includes("fo_gone") && notes.length === 1);
  assert.deepEqual(J(s.persons.qing.focused.map((x) => x.id)), ["body"]);
  s.turn += 1;
  pick(s, "body");
  assert.deepEqual(J(JSON.parse(JSON.stringify(s))), J(s));
}

// ---------- 6. 房间：两个真人 ----------
function pair(age = 8) {
  const env = fakeNakama();
  const qa = { userId: "u-q", sessionId: "s-q", username: "q" }, ma = { userId: "u-m", sessionId: "s-m", username: "m" };
  const made = env.rpc("rpcLifelineCreate", qa.userId, { name: "小青" });
  env.rpc("rpcLifelineJoin", ma.userId, { code: made.code, name: "小梅" });
  const open = env.rpc("rpcLifelineOpen", qa.userId, { lifelineId: made.lifelineId });
  const r = room(env.nk, open.matchId);
  r.join([qa, ma]);
  r.loop([r.msg(qa, OP.ROLL, { confirm: true }), r.msg(ma, OP.ROLL, { confirm: true })]);
  const life = r.life();
  life.turn = turnAtAge(age);
  G("worldStartDay")(life, C);
  life.world.fate = { mirror: null, qing: null, mei: null };
  const world = (who) => { let w = {}; for (const m of r.to(who, OP.WORLD)) w = { ...w, ...m.data }; return w; };
  // 新的一天命运又会排上事，摆出来就停下来等人：这里只看平常日子，一件不留
  const loop = (msgs) => { const w = r.life().world; w.fate = { mirror: null, qing: null, mei: null }; w.event = null; r.loop(msgs); };
  return { r, qa, ma, world, loop };
}
{
  const { r, qa, ma, world, loop } = pair();
  const at = () => ({ ...r.life().world.actors.qing });
  const x0 = at().x;
  for (let i = 0; i < 5 * TICK; i++) loop();
  assert.equal(at().x, x0, "没定心思：谁也不替你动");
  assert.equal(world(qa).focus.qing.due, true);
  loop([r.msg(qa, OP.FOCUS, { id: "study" }), r.msg(ma, OP.FOCUS, { id: "body" })]);
  assert.equal(r.life().persons.qing.focus.id, "study");
  loop(); loop();
  assert.equal(world(qa).focus.qing.auto, true);
  // 看着一张卡：先别走
  loop([r.msg(qa, OP.FOCUS, { hold: true })]);
  const x1 = at();
  for (let i = 0; i < 4 * TICK; i++) loop();
  assert.deepEqual([at().x, at().y, at().action], [x1.x, x1.y, x1.action], "看着卡的时候人不动");
  loop([r.msg(qa, OP.FOCUS, { hold: false })]);
  // 路上的旧 MOVE 不顶；自己上手的那一段归人
  for (let i = 0; i < 25; i++) loop();
  const mid = at();
  loop([r.msg(qa, OP.MOVE, { x: mid.x + 400, y: mid.y, seq: 1 })]);
  assert.ok(Math.abs(at().x - mid.x) < 60, "照着过的时候，走路的旧包不认");
  // 走着玩的城：脚还归人，站在哪儿照样记，日子接着自己过，只是慢下来
  const street = C.town.places.find((p) => p.id === "breakfast");
  loop([r.msg(qa, OP.MOVE, { c: [street.x, street.y, 0, 0], b: "hepan", sky: "clear", seq: 2, o: true })]);
  assert.equal(at().c[0], street.x);
  assert.equal(at().o, true);
  assert.equal(G("roomAutoOn")(r.state, "qing"), true, "在街上逛不算上手");
  assert.ok(G("roomStroll")(r.state, r.life()) < 1 && !G("roomSkims")(r.state, r.life()), "有人在逛：日子放慢，不剪");
  const held = r.life().turn;
  r.life().turn = turnAtAge(F.ages.find((a) => a > 8));
  assert.ok(due(r.life()) && G("roomAutoOn")(r.state, "qing"), "在城里到了该重新定的岁数：没定之前照老心思过，日子不悄悄停住");
  const was = r.life().world.actors.qing.c;
  delete r.life().world.actors.qing.c;
  assert.ok(!G("roomAutoOn")(r.state, "qing"), "横版递着卡，照旧等人定");
  r.life().world.actors.qing.c = was;
  r.life().turn = held;
  loop([r.msg(qa, OP.MOVE, { c: [street.x, street.y, 0, 0], b: "hepan", sky: "clear", seq: 3 })]);
  assert.equal(at().o, undefined);
  assert.equal(G("roomStroll")(r.state, r.life()), 1, "停下来看日子过：照常的快慢");
  while (r.life().world.playing) loop(); // 正过着的那一段不算：等到下一段开头再上手，不靠走路快慢碰巧赶上
  loop([r.msg(qa, OP.FOCUS, { mine: true })]);
  const slot = r.life().world.slot, own = at();
  assert.equal(G("roomAutoOn")(r.state, "qing"), false);
  for (let i = 0; i < 4 * TICK; i++) loop();
  assert.equal(at().x, own.x, "这一段归我：不替我走");
  loop([r.msg(qa, OP.PASS, {})]);
  for (let i = 0; i < 120 * TICK && r.life().world.slot === slot; i++) loop();
  assert.equal(G("roomAutoOn")(r.state, "qing"), true, "过了这一段，接着照着过");
  // 一下不按，一天自己过完（碰上事的那天要停下来等人，所以把命运清空）
  const turn = r.life().turn;
  let n = 0;
  while (r.life().turn === turn && n++ < 400 * TICK) loop();
  assert.equal(r.life().turn, turn + 1, "一天自己过完了");
  const day = r.to(qa, OP.LOG).flatMap((m) => m.data.entries || []).filter((e) => e.kind === "day").pop();
  assert.ok(day.spent.qing.length >= 1, `做了几件事：${JSON.stringify(day.spent.qing)}`);
  assert.ok(r.life().persons.qing.focus.n >= 0);
  // 碰上事：停下来等人，不替人选
  r.life().world.event = { eventId: C.events.find((e) => e.kind === "solo").id, kind: "solo", roles: ["qing"], choices: {}, shadow: [] };
  for (let i = 0; i < 10 * TICK; i++) r.loop();
  assert.ok(r.life().world.event && !r.life().world.event.choices.qing, "事情摆着等本人");
  r.life().world.event = null;
  // 关了：一直自己来
  r.loop([r.msg(qa, OP.FOCUS, { on: false })]);
  assert.equal(G("roomAutoOn")(r.state, "qing"), false);
  r.loop([r.msg(qa, OP.FOCUS, { on: true })]);
  assert.equal(G("roomAutoOn")(r.state, "qing"), true);
  r.leave([qa]);
  assert.equal(G("roomAutoOn")(r.state, "qing"), false, "人走了归影子");
  // 两个人都照着过，刚连回来（那双手还没长出来）：头一跳就去问对门在干什么，房间不能倒（12-24）
  r.join([qa]);
  const both = r.life();
  for (const k of ["qing", "mei"]) if (!both.persons[k].focus) pick(both, G("focusCan")(both, C, k)[0]);
  delete r.state.autos;
  assert.ok(G("roomAutoOn")(r.state, "qing") && G("roomAutoOn")(r.state, "mei"));
  assert.equal(r.loop(), true);
}

// ---------- 6b. 剪接（skim.ts）：小时候没有要紧事的日子快快过去 ----------
{
  const day = (age, more = 1) => { const s = lifeAt(age); s.turn += more; G("worldStartDay")(s, C); s.world.fate = { mirror: null, qing: null, mei: null }; delete s.world.trip; return s; };
  const skims = (s) => G("skimDay")(s, C);
  assert.equal(skims(day(7)), true, "七岁的平常日子剪着过");
  assert.equal(skims(day(6, 0)), false, "一段的头一天慢慢过");
  assert.equal(skims(day(9, -1)), false, "一段的最后一天也慢慢过：收工页后头要问留哪天");
  assert.equal(skims(day(C.focus.skim)), false, "大了一个日子顶半年往上，不剪");
  const gate = day(7);
  gate.world.fate.milestone = "m_x";
  assert.equal(skims(gate), false, "过关口的日子不剪");
  gate.world.done.push("m_x");
  assert.equal(skims(gate), true, "关口过完了，剩下的半天照剪");
  const first = lifeAt(3);
  first.turn = 0;
  G("worldStartDay")(first, C);
  assert.equal(skims(first), false, "头一回还没碰上，不剪");
  const out = day(7);
  out.world.trip = { qing: "river" };
  assert.equal(skims(out), false, "出了门的日子不剪");
  const one = day(7);
  one.persons.mei.alive = false;
  assert.equal(skims(one), false, "只剩一个人的日子不剪");

  // 房间里：两个人都照着过才剪；同一天，剪着过的快一半不止，做的事一件不少
  const live = (skim) => {
    birth = 97;
    const was = C.focus.skim;
    C.focus.skim = skim;
    const { r, qa, ma, world, loop } = pair(7);
    r.life().turn++;
    G("worldStartDay")(r.life(), C);
    loop([r.msg(qa, OP.FOCUS, { id: "body" }), r.msg(ma, OP.FOCUS, { id: "you" })]);
    loop(); loop();
    const said = world(qa).skim;
    const turn = r.life().turn;
    let n = 0;
    while (r.life().turn === turn && n++ < 400 * TICK) loop();
    const e = r.to(qa, OP.LOG).flatMap((m) => m.data.entries || []).filter((x) => x.kind === "day").pop();
    C.focus.skim = was;
    return { said, secs: n / TICK, mins: e.spent.qing.reduce((a, x) => a + x.t - x.f, 0), r, qa, ma, loop };
  };
  const slow = live(0), fast = live(12);
  assert.equal(slow.said, false);
  assert.equal(fast.said, true, "客户端知道今天剪着过");
  assert.ok(fast.secs < slow.secs * 0.6, `剪着过 ${fast.secs} 秒，照常 ${slow.secs} 秒`);
  assert.ok(fast.mins >= slow.mins * 0.8, `正经事没少做：${fast.mins} 对 ${slow.mins} 分钟`);
  const { r, qa } = fast;
  if (G("roomSkims")(r.state, r.life())) {
    r.loop([r.msg(qa, OP.FOCUS, { mine: true })]);
    assert.equal(G("roomSkims")(r.state, r.life()), false, "有一个人想自己走：照常的快慢");
  }
}

// ---------- 7. 岔口：TA 在做别的事，问一声 ----------
{
  const s = lifeAt(9);
  pick(s, "study");
  const pal = G("palNew")("qing", TICK, true);
  pal.auto = true;
  s.world.slot = 3; s.world.minute = 930;
  s.world.dutyDone = { qing: true, mei: true };
  s.world.done = C.events.filter((e) => e.cue).map((e) => e.id); // 今天清闲会先往有由头的地方走，这儿只看岔口
  s.persons.qing.needs = { hunger: 90, energy: 90, mood: 80, clean: 90 };
  const play = G("palSpots")(s, C, "mei", (a) => a.together && !a.stats.mind && !a.duty && !a.quick && !a.puppet && !a.money).find((o) => !C.map.zones.find((z) => z.id === o.spot.zone).owner);
  assert.ok(play, "找得到一件能搭伴、不长心智的事");
  Object.assign(s.world.actors.mei, { x: play.spot.at[0], y: play.spot.at[1], action: play.act.id, spot: play.spot.id, from: 3, until: 1110 });
  const plan = () => G("palDecide")(pal, s, C);
  assert.equal(plan().why, "wait");
  assert.equal(pal.ask.label, play.act.label);
  pal.ask = { ...pal.ask, yes: true };
  const go = plan();
  assert.equal(go.why, "together", "点了过去就过去");
  assert.equal(go.act.id, play.act.id);
}

// ---------- 7¼. 会腻：近来做得多的，差不多的里头先挑别的 ----------
{
  const pal = G("palNew")("qing", TICK, true);
  for (let i = 0; i < 4; i++) pal.worn = G("palWear")(pal, 10, "rope");
  pal.worn = G("palWear")(pal, 10, "kite");
  assert.equal(G("palTired")(pal, 10, "rope"), 4);
  assert.equal(G("palTired")(pal, 10, "swim"), 0, "没做过的是新鲜的");
  assert.ok(G("palTired")(pal, 12, "rope") < 2, "隔两天就淡了一半");
  const list = ["rope", "kite", "swim"].map((id) => ({ act: { id } }));
  for (let i = 0; i < 50; i++) assert.equal(G("palLeastTired")(pal, 10, list).act.id, "swim");
  const later = G("palWear")(pal, 30, "swim");
  assert.deepEqual({ ...later.n }, { swim: 1 }, "很久没做的就忘了");
}

// ---------- 7½. 各忙各的，也会去找对方 ----------
{
  // 这一对从自己的种子开始，前头几节多掷少掷一回都不换人：换一对人，六天里送到的从 3 回到 13 回都有（二十四对平均 6 回）
  birth = 7654321;
  // 两个人心思不一样，都照着过：有一个放下手里的去叫，另一个等着，一块儿去，算搭伴
  const { r, qa, ma, world, loop } = pair();
  r.life().bond.close = 100;
  loop([r.msg(qa, OP.FOCUS, { id: "study" }), r.msg(ma, OP.FOCUS, { id: "body" })]);
  let sought = 0, met = 0, last = null, shown = false, told = 0, held = 0;
  for (let day = 0; day < 6; day++) {
    const turn = r.life().turn;
    r.life().bond.close = 100;
    for (let n = 0; r.life().turn === turn && n < 400 * TICK; n++) {
      loop();
      const seek = G("roomSeek")(r.state);
      if (seek && (!last || seek.n !== last.n)) { sought++; last = seek; shown = false; held = 0; }
      if (!seek || shown) continue;
      assert.ok(++held <= 3, "叫人的那一声送到了两边"); // 一叫就碰上了的（两个人本来挨着）来不及发，不算
      const heard = world(ma).focus.mei.seek; // WORLD 一秒五回，晚一两跳才到
      if (heard && heard.n === seek.n) { shown = true; told++; assert.deepEqual(J(heard), J(world(qa).focus.qing.seek), "两边都看得见是谁来叫谁"); }
    }
  }
  assert.ok(told >= 5, "叫人的那一声送到了两边：" + told);
  met = r.life().log.filter((e) => e.kind === "together").length;
  assert.ok(sought >= 4 && met >= 4, `六天里去找了 ${sought} 回，搭伴 ${met} 回`);
  assert.ok(sought <= 6 * 2 * F.seek.perDay, "一天就那么几回");
  // TA 自己来的：照样去叫，可绝不替 TA 动
  r.life().persons.mei.focus.on = false;
  const x = r.life().world.actors.mei.x;
  for (let i = 0; i < 20 * TICK; i++) loop();
  assert.equal(r.life().world.actors.mei.x, x, "自己来的那个，谁也不替 TA 走");
  // TA 不在：不去找影子
  r.leave([ma]);
  for (let i = 0; i < 60 * TICK; i++) { loop(); assert.equal(G("roomSeek")(r.state), null, "人不在，不去叫影子"); }
}

// ---------- 8. 一个人过：电脑对门也定，不抢在你前头 ----------
{
  const env = fakeNakama();
  const me = { userId: "u-solo", sessionId: "s-solo", username: "me" };
  const made = env.rpc("rpcLifelineCreate", me.userId, { name: "小青", solo: true });
  const r = room(env.nk, env.rpc("rpcLifelineOpen", me.userId, { lifelineId: made.lifelineId }).matchId);
  r.join([me]);
  for (let i = 0; i < 12 * TICK; i++) r.loop();
  r.loop([r.msg(me, OP.ROLL, { confirm: true })]);
  assert.equal(r.life().phase, "life");
  const theirs = r.state.record.solo;
  const life = r.life();
  life.turn = turnAtAge(8);
  G("worldStartDay")(life, C);
  life.world.fate = { mirror: null, qing: null, mei: null };
  life.world.done = C.events.filter((e) => e.cue).map((e) => e.id); // 家门口也有由头（cu_stair_post）：牌摆着的时候谁也不定心思，这儿只看定不定
  for (let i = 0; i < 12 * TICK; i++) r.loop();
  assert.equal(r.life().persons[theirs].focus, undefined, "你没定，TA 也没有");
  r.loop([r.msg(me, OP.FOCUS, { id: "study" })]);
  for (let i = 0; i < 15 * TICK; i++) r.loop();
  assert.ok(r.life().persons[theirs].focus, "你定了，TA 琢磨一会儿也定一个");
  assert.equal(G("roomAutoOn")(r.state, theirs), false, "TA 的座位归 TA 自己走");
}

console.log("focus.test ✓");
