// 一个人过时对门的那个人像不像个人（pal.ts，docs/PAL.md）。
// （vm 里出来的数组和这边的 [] 不是一个 Array，deepEqual 比不了：比长度，或者先 Array.from）
// 钉住：话都在 pal.yaml、{act} 填得上、一段最多主动说一句、自动驾驶的座位不说话 /
// 约你：自己心里那桩要两个人的事先约、再替你想着你那桩、随口约一天有数；先走到你跟前再开口，然后去那儿整段做着等你，你来了算搭伴、招呼一声 /
// 你该上学上班、你已经定了、两个人不在一片：不约 /
// 定了也还看着你：看见你做别的正经事，掂量一回，撤回来过去找你（你那桩要两个人的事一定来）；一段只改一回主意 /
// 自己一个人就能了的心愿自己去做 / 你先定了 TA 不磨蹭 / 说的那句随 WORLD 发给客户端。
import assert from "node:assert/strict";
import { G, C, NAMES, fakeNakama, room } from "./harness.mjs";

const ROLES = ["qing", "mei"];
const SLOTS = G("SLOTS");
const OP = G("OP");
const TICK = 10;
const P = C.pal;
const spot = (id) => C.map.spots.find((sp) => sp.id === id);
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age === age) return t; return -1; };
const give = (s, r, ...ids) => { s.persons[r].wishes = ids.map((id) => ({ id, n: 0 })); };
const put = (s, r, x, y) => { const a = s.world.actors[r]; a.x = x; a.y = y; };
const STREET_Y = spot("chess_table").at[1];

/** age 岁那天（歇着的日子，没有日程、没有命运安排的事），停在第 slot 段；两个人都在街上 */
function dayAt(age, slot, seed = 11) {
  const s = G("lifeCreate")(seed, C, undefined, "c92");
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  s.turn = turnAtAge(age);
  G("worldStartDay")(s, C);
  const w = s.world;
  w.fate = { mirror: null, qing: null, mei: null };
  w.rest = true;
  w.slot = slot;
  w.minute = SLOTS[slot][0];
  for (const r of ROLES) {
    const p = s.persons[r];
    p.stats = { body: 5, mind: 5, charm: 5, luck: 5 };
    p.needs = { hunger: 80, energy: 90, mood: 60, clean: 80 };
    p.money = 50;
  }
  put(s, "qing", 600, STREET_Y);
  put(s, "mei", 1500, STREET_Y);
  return s;
}

/** 掷骰子掷出固定的数（vm 里的 Math 就是这一个，见 harness.mjs） */
function rolled(v, fn) {
  const real = Math.random;
  Math.random = () => v;
  try { return fn(); } finally { Math.random = real; }
}

/** 把电脑这一跳要发的消息照规则办了（和 room.ts 的 roomHandle 一个意思，走路不限速） */
function apply(s, role, o) {
  const a = s.world.actors[role];
  if (o.op === OP.MOVE) { a.x = o.body.x; a.y = o.body.y; return null; }
  if (o.op === OP.EXIT) return G("worldExit")(s, C, role, o.body.exit);
  if (o.op === OP.ACT) return G("worldAct")(s, C, role, o.body.spot, o.body.once, o.body.action).error;
  if (o.op === OP.CANCEL) return G("worldCancel")(s, C, role);
  if (o.op === OP.PASS) return G("worldPass")(s, C, role);
  if (o.op === OP.PROMISE) return G("promisePick")(s, C, role, o.body.id).error || null; // 摆着钩的岁数 TA 可能先伸手（promise.test.mjs 另查）
  throw new Error("电脑发了没想到的消息 " + o.op);
}

/** 让电脑一跳一跳想下去，直到 until() 成立；返回这中间发过的消息号 */
function think(pal, s, until, max = 6000) {
  const seen = [];
  for (let i = 0; i < max; i++) {
    for (const o of G("palThink")(pal, s, C, TICK)) {
      seen.push(o.op);
      const err = apply(s, pal.role, o);
      assert.ok(!err, "电脑发的消息服务器都认：" + err);
    }
    if (until()) return seen;
  }
  throw new Error("等了 " + max + " 跳也没等到");
}

// ---------- 1. 话：都在 pal.yaml，填得上，说得有数 ----------
{
  for (const k of ["invite", "invite_wish", "invite_yours", "again", "join", "joined", "duty", "sleep"]) assert.ok(P.lines[k].length >= 2, k + " 至少两句（不然回回一样）");
  const s = dayAt(65, 1);
  const pal = G("palNew")("mei", TICK);
  const chess = C.map.actions.find((a) => a.id === "chess");
  assert.equal(G("palSayView")(pal), null, "没开过口");
  assert.equal(G("palSay")(pal, s, C, "invite", chess, true), true);
  assert.ok(pal.say.t.includes(chess.label) && !pal.say.t.includes("{"), "那件事的名字填进去了：" + pal.say.t);
  assert.deepEqual([pal.say.n, pal.say.k], [1, "invite"]);
  assert.equal(G("palSay")(pal, s, C, "duty", null, true), false, "一段最多主动说一句");
  assert.equal(pal.say.n, 1);
  assert.equal(G("palSay")(pal, s, C, "join", null), true, "接话不占这个数");
  assert.equal(pal.say.n, 2, "n 递增，客户端靠它认新的一句");
  assert.equal(G("palSay")(pal, s, C, "invite", null), false, "约人的话没有那件事就不说");
  assert.equal(G("palSay")(pal, s, C, "nothing", null), false, "没有这一类话");
  const hands = G("palNew")("mei", TICK, true);
  assert.equal(G("palSay")(hands, s, C, "join", null), false, "调试自动驾驶的座位不说话");
  assert.equal(G("palSayView")(hands), null);
  // 内容里没有 pal.yaml（旧内容）：不开口、不约人，和原来一样过
  const bare = { ...C, pal: undefined };
  assert.equal(G("palSay")(G("palNew")("mei", TICK), s, bare, "join", null), false);
  assert.equal(rolled(0, () => G("palInvite")(G("palNew")("mei", TICK), s, bare)), null);
}
console.log("✓ 话：八类都在 pal.yaml、{act} 填得上、一段最多主动一句、自动驾驶不说话、没有 pal.yaml 的内容照旧");

// ---------- 2. 约你：TA 心里那桩要两个人的事 ----------
{
  const s = dayAt(65, 2); // 棋摊下午才摆
  give(s, "mei", "chess");
  const pal = G("palNew")("mei", TICK);
  const a = s.world.actors.mei;
  const seen = rolled(0, () => think(pal, s, () => !!pal.say));
  assert.equal(pal.say.k, "invite_wish", "约的是自己心里那桩");
  assert.ok(pal.say.t.includes("棋摊下盘棋"), pal.say.t);
  assert.ok(seen.includes(OP.MOVE), "先走过来");
  assert.ok(Math.abs(a.x - s.world.actors.qing.x) <= P.invite.near, `走到你跟前才开口（隔着 ${Math.abs(a.x - s.world.actors.qing.x)}）`);
  assert.equal(a.action, null, "开口的时候还没定");
  rolled(0, () => think(pal, s, () => !!a.action));
  assert.deepEqual([a.action, a.spot], ["chess", "chess_table"], "然后去棋摊，整段做着等你");
  assert.equal(pal.invited.wish, 1);
  // 你来了，哪一回来都算搭伴；TA 招呼一声
  put(s, "qing", spot("chess_table").at[0], STREET_Y);
  const did = G("worldAct")(s, C, "qing", "chess_table", true, "chess");
  assert.equal(did.error, null);
  assert.equal(s.world.actors.qing.did.tg, true, "你过来下一盘：搭上了");
  const n0 = pal.say.n;
  rolled(0.99, () => G("palThink")(pal, s, C, TICK));
  assert.deepEqual([pal.say.n, pal.say.k], [n0 + 1, "joined"], "你来了，招呼一声");
  rolled(0, () => { for (let i = 0; i < 50; i++) G("palThink")(pal, s, C, TICK); });
  assert.equal(pal.say.n, n0 + 1, "只招呼一回，也不走");
  assert.equal(a.action, "chess");
}

// ---------- 3. 替你想着：你心里那桩要两个人的事 ----------
{
  const s = dayAt(65, 2);
  give(s, "qing", "chess");
  const plan = rolled(0, () => G("palDecide")(G("palNew")("mei", TICK), s, C));
  assert.deepEqual([plan.why, plan.say, plan.act.id, plan.find], ["invite", "invite_yours", "chess", true]);
}

// ---------- 4. 随口约：一天有数；同一件事约第二回换一句；该不约的时候不约 ----------
{
  const s = dayAt(30, 1);
  const pal = G("palNew")("mei", TICK);
  const first = rolled(0, () => G("palDecide")(pal, s, C));
  assert.deepEqual([first.why, first.say], ["invite", "invite"], "随口约一件");
  assert.ok(first.act.together, "约的是能搭伴的事");
  assert.equal(G("palBoth")(s, C, "qing", first), true, "你也做得了");
  assert.ok(!first.act.kid && first.act.money <= 0, "约的不是挣钱、带孩子的事");
  s.world.slot = 2;
  const second = rolled(0, () => G("palDecide")(pal, s, C));
  assert.notEqual(second.why, "invite", `一天随口约 ${P.invite.perDay} 回就够了`);
  // 为了心愿可以多约一回，约的还是那件事就换一句
  const s2 = dayAt(65, 2);
  give(s2, "mei", "chess");
  const pal2 = G("palNew")("mei", TICK);
  rolled(0, () => G("palDecide")(pal2, s2, C));
  s2.world.slot = 3;
  const again = rolled(0, () => G("palDecide")(pal2, s2, C));
  assert.deepEqual([again.why, again.say], ["invite", "again"]);
  assert.notEqual(rolled(0, () => G("palDecide")(pal2, s2, C)).why, "invite", `为了心愿一天最多约 ${P.invite.wishPerDay} 回`);
  // 不约：你已经定了 / 夜里 / 掷得不巧 / 自动驾驶
  const s3 = dayAt(30, 1);
  s3.world.ready = { qing: true };
  assert.equal(rolled(0, () => G("palInvite")(G("palNew")("mei", TICK), s3, C)), null, "你已经定了");
  const s4 = dayAt(30, 4);
  assert.equal(rolled(0, () => G("palInvite")(G("palNew")("mei", TICK), s4, C)), null, "夜里不约");
  const s5 = dayAt(30, 1);
  assert.equal(rolled(0.99, () => G("palInvite")(G("palNew")("mei", TICK), s5, C)), null, "不是回回都约");
  assert.equal(rolled(0, () => G("palInvite")(G("palNew")("mei", TICK, true), s5, C)), null, "自动驾驶不约");
  // 你这一段该去上班：不约
  const s6 = dayAt(30, 1);
  s6.world.rest = false;
  const duty = G("worldDutyOpen")(s6, C, "qing");
  if (duty && s6.world.slot >= G("worldDutySlots")(duty)[0]) assert.equal(rolled(0, () => G("palInvite")(G("palNew")("mei", TICK), s6, C)), null, "你该上班");
}
console.log("✓ 约你：自己那桩先约、替你想着你那桩、随口约一天有数；走到跟前再开口，去那儿等你，你来了搭上伴、招呼一声");

// ---------- 5. 定了也还看着你 ----------
/** TA 按自己的打算定下一件事（不约、不是心愿），你去做另一件；返回 { s, pal, yours } */
function committed(wishFor) {
  const s = dayAt(65, 2);
  const pal = G("palNew")("mei", TICK);
  const a = s.world.actors.mei;
  rolled(0.5, () => think(pal, s, () => !!a.action));
  assert.ok(["grow", "variety"].includes(pal.plan.why), "自己找的事：" + pal.plan.why);
  assert.equal(G("worldReady")(s, "mei"), true);
  const yours = a.action === "chess" ? ["river_fish", "fish"] : ["chess_table", "chess"];
  if (wishFor) give(s, wishFor, "chess");
  put(s, "qing", spot(yours[0]).at[0], spot(yours[0]).at[1]);
  assert.equal(G("worldAct")(s, C, "qing", yours[0], true, yours[1]).error, null);
  return { s, pal, a, yours, was: a.action };
}
{
  // 掷得不巧：不跟，而且这一段不再掂量
  const { s, pal, a, was } = committed();
  assert.equal(rolled(0.99, () => G("palThink")(pal, s, C, TICK)).length, 0, "不跟");
  assert.equal(pal.swapKey, pal.slotKey);
  rolled(0, () => { for (let i = 0; i < 30; i++) assert.equal(G("palThink")(pal, s, C, TICK).length, 0); });
  assert.equal(a.action, was, "一段只掂量一回");
}
{
  // 掷得巧：撤回来，说一声，过去找你，你先做的那一回补上搭伴
  const { s, pal, a, yours } = committed();
  const ops = rolled(0, () => G("palThink")(pal, s, C, TICK));
  assert.deepEqual(Array.from(ops, (o) => o.op), [OP.CANCEL], "撤回自己那件事");
  assert.equal(apply(s, "mei", ops[0]), null);
  assert.equal(pal.say.k, "join");
  assert.equal(a.action, null);
  rolled(0.5, () => think(pal, s, () => !!a.action));
  assert.deepEqual([a.spot, a.action], yours, "过来和你做同一件事");
  assert.equal(s.world.runs.qing[0].tg, true, "你先做的那一回算搭伴");
  assert.equal(rolled(0, () => G("palThink")(pal, s, C, TICK)).length, 0, "过来了就不再改");
}
{
  // 你做的是心里那桩要两个人的事：掷得再不巧也来
  const { s, pal, yours } = committed("qing");
  if (yours[1] === "chess") {
    const ops = rolled(0.99, () => G("palThink")(pal, s, C, TICK));
    assert.deepEqual(Array.from(ops, (o) => o.op), [OP.CANCEL], "那桩事一定来");
  }
}
{
  // 你已经定了：不折腾了（撤回来只会让你干等）
  const { s, pal } = committed();
  s.world.ready.qing = true;
  assert.equal(rolled(0, () => G("palThink")(pal, s, C, TICK)).length, 0);
}
console.log("✓ 定了也还看着你：掂量一回，撤回来过去找你、你先做的那回补上搭伴；你那桩要两个人的事一定来；你定了就不折腾");

// ---------- 6. 自己的心愿自己去做 / 你先定了不磨蹭 / 发给客户端 ----------
{
  const s = dayAt(65, 1);
  give(s, "mei", "choir", "chess");
  s.world.ready = { qing: true }; // 你定了：不约，自己过
  const plan = rolled(0.5, () => G("palDecide")(G("palNew")("mei", TICK), s, C));
  assert.deepEqual([plan.why, plan.act.id], ["wish", "choir"], "一个人就能了的那桩自己去做（要两个人的不一个人去）");
  // 对门不在了：要两个人的那桩一个人去也算
  s.persons.qing.alive = false;
  s.world.slot = 2; // 棋摊下午才摆
  give(s, "mei", "chess");
  const lone = rolled(0.5, () => G("palDecide")(G("palNew")("mei", TICK), s, C));
  assert.deepEqual([lone.why, lone.act.id], ["wish", "chess"]);
}
{
  const s = dayAt(30, 1);
  const pal = G("palNew")("mei", TICK);
  rolled(0, () => G("palThink")(pal, s, C, TICK));
  assert.ok(pal.wait > 2 * TICK, "平时一段开头想两三秒");
  s.world.ready = { qing: true };
  rolled(0, () => G("palThink")(pal, s, C, TICK));
  assert.ok(pal.wait <= TICK, `你先定了，TA 不磨蹭（还等 ${pal.wait} 跳）`);
}
{
  const { nk, rpc } = fakeNakama();
  const made = rpc("rpcLifelineCreate", "u-pal-view", { name: "小满", solo: true });
  const r = room(nk, rpc("rpcLifelineOpen", "u-pal-view", { lifelineId: made.lifelineId }).matchId);
  const me = { userId: "u-pal-view", sessionId: "s1", username: "me", node: "n" };
  r.attempt(me, { protocol: String(G("PROTOCOL_VERSION")) });
  r.join([me]);
  for (let i = 0; i < 12 * TICK; i++) r.loop();
  r.loop([r.msg(me, OP.ROLL, { confirm: true })]);
  assert.equal(G("worldView")(r.state).actors.mei.say, undefined, "没开口就没有这一栏");
  r.state.pals.mei.say = { n: 3, k: "join", t: "等等我，一块儿。" };
  const view = G("worldView")(r.state);
  assert.deepEqual({ ...view.actors.mei.say }, { n: 3, k: "join", t: "等等我，一块儿。" }, "说的那句随 WORLD 发出去");
  assert.equal(view.actors.qing.say, undefined, "真人的座位没有");
}
console.log("✓ 自己的心愿自己去做 / 你先定了不磨蹭 / 说的那句随 WORLD 的 actors[role].say 发给客户端");

// ---------- 7. 你叫 TA 一块儿出门，TA 多半跟着去 ----------
{
  const ask = (roll, close) => {
    const s = dayAt(26, 0);
    s.bond.close = close;
    s.world.event = { eventId: "out_sea_back", kind: "mirror", roles: ["qing", "mei"], choices: {}, shadow: [] };
    const pal = G("palNew")("mei", TICK);
    // 你还没拿主意：TA 等着
    for (let i = 0; i < 8 * TICK; i++) assert.equal(G("palThink")(pal, s, C, TICK).length, 0, "你没选，TA 先不选");
    assert.equal(G("worldChoose")(s, C, "qing", "invite", false).error, null);
    let picked = null;
    rolled(roll, () => {
      for (let i = 0; i < 30 * TICK && !picked; i++) for (const o of G("palThink")(pal, s, C, TICK)) if (o.op === OP.CHOOSE) picked = o.body.optionId;
    });
    return picked;
  };
  assert.equal(ask(0.5, 0), "follow", "你说「一块儿去」，TA 六成跟着去");
  assert.equal(ask(0.85, 80), "follow", "越亲近越肯去（顶到九成）");
  assert.notEqual(ask(0.95, 100), "follow", "也有请不下假的时候");
  // TA 跟着去了：两个人都到了海边
  const s = dayAt(26, 0);
  s.world.event = { eventId: "out_sea_back", kind: "mirror", roles: ["qing", "mei"], choices: {}, shadow: [] };
  G("worldChoose")(s, C, "qing", "invite", false);
  assert.equal(G("worldChoose")(s, C, "mei", "follow", false).error, null);
  const at = (r) => G("worldSceneAt")(C, s.world.actors[r].y).id;
  assert.deepEqual([at("qing"), at("mei")], ["seaside", "seaside"]);
  // 你自己去（没叫 TA）：TA 不会凭空跟来
  const t = dayAt(26, 0);
  t.world.event = { eventId: "out_sea_back", kind: "mirror", roles: ["qing", "mei"], choices: {}, shadow: [] };
  const pal2 = G("palNew")("mei", TICK);
  G("worldChoose")(t, C, "qing", "go", false);
  let p2 = null;
  rolled(0.5, () => { for (let i = 0; i < 30 * TICK && !p2; i++) for (const o of G("palThink")(pal2, t, C, TICK)) if (o.op === OP.CHOOSE) p2 = o.body.optionId; });
  assert.ok(p2 && p2 !== "follow" && p2 !== "invite", `你一个人去，TA 留在家（选了 ${p2}）`);
}
{
  // TA 跟到了海边：原先在家那边的打算（去上班）作废，这一天就在海边过，不坐车回去
  for (const seed of [11, 12, 13]) {
    const s = dayAt(26, 0, seed);
    s.world.rest = false;
    const pal = G("palNew")("mei", TICK);
    // 先让 TA 照平常想好今天干什么、走出去几步
    for (let i = 0; i < 12 * TICK; i++) for (const o of G("palThink")(pal, s, C, TICK)) apply(s, "mei", o);
    s.world.event = { eventId: "out_sea_back", kind: "mirror", roles: ["qing", "mei"], choices: {}, shadow: [] };
    G("worldChoose")(s, C, "qing", "invite", false);
    assert.equal(G("worldChoose")(s, C, "mei", "follow", false).error, null);
    const at = () => G("worldSceneAt")(C, s.world.actors.mei.y).id;
    assert.equal(at(), "seaside");
    let acted = null;
    for (let i = 0; i < 120 * TICK && !acted; i++) {
      for (const o of G("palThink")(pal, s, C, TICK)) {
        const err = apply(s, "mei", o);
        if (o.op === OP.ACT && !err) acted = o.body.spot;
        if (o.op === OP.PASS) acted = "pass";
      }
      assert.equal(at(), "seaside", `TA 跟到了海边就待在海边（seed ${seed}，第 ${i} 跳）`);
    }
    assert.ok(acted, "到了海边 TA 找得到事做");
    if (acted !== "pass") assert.equal(C.map.spots.find((x) => x.id === acted).scene, "seaside", "做的是海边的事");
  }
}
console.log("✓ 你叫 TA 一块儿出门：六成跟着去、越亲近越肯、也有来不了的时候 / 你自己去 TA 不跟 / 跟到了就待在那儿，不照老打算回去上班");
{
  // 今天那件两个人的事（庙会上套圈）：TA 先到了多等你一会儿；你先到了，TA 放下自己找的事赶过来
  const ev = "pl_fr_ring";
  const zone = C.map.zones.find((z) => z.id === C.events.find((e) => e.id === ev).where);
  const mid = (zone.span[0] + zone.span[1]) / 2, fairY = C.map.scenes.find((x) => x.id === zone.scene).floors[zone.floor];
  const run = (s, pal, sec, until) => {
    for (let i = 0; i < sec * TICK; i++) {
      for (const o of G("palThink")(pal, s, C, TICK)) apply(s, "mei", o);
      G("tandemEarly")(s, C, 1 / TICK, { qing: true, mei: true });
      if (until(i)) return i / TICK;
    }
    return -1;
  };
  const there = (s) => G("worldInZone")(C, s.world.actors.mei, zone.id);
  const a = dayAt(8, 3), pa = G("palNew")("mei", TICK);
  a.world.fate.mirror = ev;
  assert.ok(run(a, pa, 90, () => there(a)) > 0, "TA 往庙会去");
  assert.ok(run(a, pa, 20, () => !there(a) || G("worldReady")(a, "mei")) < 0, "到了至少等你二十秒，不做别的");
  assert.equal(G("tandemEarlyView")(a, C).role, "mei", "牌子上写得出 TA 在等你");
  put(a, "mei", 1500, STREET_Y);
  assert.equal(G("tandemEarlyView")(a, C), null, "TA 走开了，牌子上不再写在等");
  // 你先到：TA 正在做自己找的事，撤下来去找你
  const b = dayAt(8, 3), pb = G("palNew")("mei", TICK);
  b.world.fate.mirror = ev;
  pb.tried[ev + ":3"] = true; // 这一段已经去看过一回，你不在
  put(b, "mei", ...spot("chess_table").at);
  assert.equal(G("worldAct")(b, C, "mei", "chess_table").error, null);
  put(b, "qing", mid, fairY);
  assert.ok(run(b, pb, 90, () => there(b)) > 0, "你在庙会上等，TA 赶过来");
}
console.log("✓ 两个人的事：TA 先到了等你二十来秒 / 你先到了，TA 撤下手上的事赶过来");
{
  // 自己随便找事做，走几步就到：九成以上在 PAL_STROLL 以内；量路要算上过门，隔着图的不算近
  const s = dayAt(26, 2), a = s.world.actors.mei;
  const far = G("palReach")(s, C, "mei", a);
  assert.equal(far(a.x + 500, a.y), 500, "同一层：横着走多远就是多远");
  const river = C.map.spots.find((x) => x.scene === "river");
  assert.ok(far(...river.at) > 500 && far(...river.at) < Infinity, "隔一张图：走得到，过门也算路");
  assert.equal(G("palNearest")([{ spot: river }, { spot: spot("chess_table") }], far).spot.id, "chess_table", "近的是街上这张棋桌，不是横坐标碰巧挨着的别的图");
  s.world.done = C.events.filter((e) => e.cue).map((e) => e.id); // 由头有自己的去处（cue_day.ts），这儿只看随便找的
  let n = 0, long = 0;
  for (let i = 0; i < 300; i++) {
    const plan = G("palDecide")(G("palNew")("mei", TICK), s, C);
    if (!plan.spot || !["grow", "variety"].includes(plan.why)) continue;
    n++;
    if (far(...plan.spot.at) > G("PAL_STROLL")) long++;
  }
  assert.ok(n > 60 && long / n < 0.12, `随便找的 ${n} 件事里有 ${long} 件要走远路`);
}
console.log("✓ 自己找事做先看近处：量路算上过门，隔着图的不再当近的");

// 影子替对门过来搭伴的那一笔也要交出来（原来 worldShadowGo 把它扔了：长卷里有，手机上没有「你们俩一起」的提示）
{
  let met = 0;
  for (let seed = 1; seed <= 40; seed++) {
    const s = dayAt(65, 2, seed); // 棋摊下午才摆
    put(s, "qing", spot("chess_table").at[0], STREET_Y);
    assert.equal(G("worldAct")(s, C, "qing", "chess_table", true, "chess").error, null);
    s.world.ready.qing = true;
    const from = s.log.length;
    const got = G("worldAdvance")(s, C, 0.1, { qing: true, mei: false }, null).entries;
    const logged = s.log.slice(from).filter((e) => e.kind === "together");
    met += logged.length;
    for (const e of logged) assert.ok(got.includes(e), `第 ${seed} 局：「${e.text}」只进了长卷，没交给这一跳`);
  }
  assert.ok(met >= 5, `影子过来搭伴的局数够看（${met}）`);
}
console.log("✓ 影子过来搭伴的那一笔交给这一跳发出去");
