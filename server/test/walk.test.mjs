// 两个人一起走（docs/DUET.md 第九节）：按住 TA 就牵上，一个领着、一个跟着；一个人赶路直接到。
// 钉住：什么时候牵不上 / 跟着的挨在边上、过门一块儿过、路上的钟点一样花 / 换人领、松手 / 一个做事另一个跟着做、各人的床不跟 /
// 锁着的地方松开手 / 照着过的自己会牵、松过手今天就算了 / 旧安装包不会牵手 / 直接到：出口的规矩一条不省 / 不进存档。
import assert from "node:assert/strict";
import { G, C, J, fakeNakama, room, logger } from "./harness.mjs";

const OP = G("OP");
let birth = 77;
Math.random = () => { birth = (Math.imul(birth, 1664525) + 1013904223) >>> 0; return birth / 4294967296; };
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age >= age) return t; return -1; };

/** 真房间，两个真人，都到了 age 岁的早上，站在河畔里的街上，今天没有事找上来 */
function pair(age = 8, ready = true) {
  const env = fakeNakama();
  const qa = { userId: "u-qing", sessionId: "s-qing", username: "qing" }, ma = { userId: "u-mei", sessionId: "s-mei", username: "mei" };
  const made = env.rpc("rpcLifelineCreate", qa.userId, { name: "小青" });
  env.rpc("rpcLifelineJoin", ma.userId, { code: made.code, name: "小梅" });
  const r = room(env.nk, env.rpc("rpcLifelineOpen", qa.userId, { lifelineId: made.lifelineId }).matchId);
  r.join([qa, ma]);
  r.loop([r.msg(qa, OP.ROLL, { confirm: true }), r.msg(ma, OP.ROLL, { confirm: true })]);
  const s = r.life();
  s.turn = turnAtAge(age);
  for (const p of [s.persons.qing, s.persons.mei]) if (!p.flags.includes("p_known")) p.flags.push("p_known");
  G("worldStartDay")(s, C);
  quiet(s);
  if (ready) r.loop([r.msg(qa, OP.WALK, { ready: true }), r.msg(ma, OP.WALK, { ready: true })]);
  stand(r, 1000, 1100);
  return { r, qa, ma, say: (p, b) => r.loop([r.msg(p, OP.WALK, b)]), told: (p) => r.to(p, OP.WALK).map((x) => x.data), errs: (p) => r.to(p, OP.ERROR).map((x) => x.data.message) };
}
G("cueRoom = function () { return false; }"); // 这一份不看由头
const quiet = (s) => { s.world.fate = { mirror: null, qing: null, mei: null }; s.world.off = { qing: true, mei: true }; };
const street = C.map.scenes.find((x) => x.id === "street"), Y = street.floors[street.floors.length - 1];
function stand(r, x1, x2, y = Y) { const w = r.life().world; Object.assign(w.actors.qing, { x: x1, y, action: null, asleep: false }); Object.assign(w.actors.mei, { x: x2, y, action: null, asleep: false }); }
const at = (r, k) => r.life().world.actors[k];
const led = (r) => J(G("walkView")(r.state));

// ---------- 1. 牵不牵得上 ----------
{
  assert.equal(OP.WALK, 44);
  assert.ok(Array.from(G("CLIENT_OPS")).includes(OP.WALK));
  const { r, qa, say, errs } = pair();
  stand(r, 1000, 1000 + G("WALK_REACH") + 40);
  say(qa, { hold: true });
  assert.deepEqual([errs(qa).pop(), led(r)], ["走近一点", {}]);
  stand(r, 1000, 1100);
  r.life().persons.qing.flags = r.life().persons.qing.flags.filter((f) => f !== "p_known");
  say(qa, { hold: true });
  assert.equal(errs(qa).pop(), "还不认识呢");
  r.life().persons.qing.flags.push("p_known");
  at(r, "mei").asleep = true;
  say(qa, { hold: true });
  assert.deepEqual(led(r), {}, "睡着的牵不走");
}
{
  const { r, qa, ma, say, errs } = pair(8, false);
  say(qa, { ready: true });
  say(qa, { hold: true });
  assert.ok(/安装包/.test(errs(qa).pop()), "TA 那台不会牵手：不替 TA 走");
  say(ma, { ready: true });
  say(qa, { hold: true });
  assert.equal(led(r).lead, "qing");
}

// ---------- 2. 跟着走、一块儿过门、换人领、松手 ----------
{
  const { r, qa, ma, say, told } = pair();
  say(qa, { hold: true });
  assert.deepEqual([led(r).lead, led(r).led], ["qing", "mei"]);
  assert.ok(told(ma).some((x) => x.kind === "hold" && x.by === "qing"), "TA 那边也知道");
  let far = 0;
  for (let i = 1; i <= 40; i++) {
    r.loop([r.msg(qa, OP.MOVE, { x: at(r, "qing").x + 30, y: Y, seq: i }), r.msg(ma, OP.MOVE, { x: 200, y: Y, seq: i })]);
    if (i > 5) far = Math.max(far, Math.abs(at(r, "qing").x - at(r, "mei").x));
  }
  assert.ok(at(r, "qing").x > 1900 && far < 110, `一直挨着（最远 ${far}）；被牵着的那个路上的旧包不算`);
  // 过门：头一个要花钟点的出口
  const ex = C.map.exits.find((e) => e.scene === "street" && e.at[1] === Y && !G("worldSceneLock")(r.life(), C, C.map.scenes.find((x) => x.id === e.to), "mei") && !G("worldSceneLock")(r.life(), C, C.map.scenes.find((x) => x.id === e.to), "qing"));
  stand(r, ex.at[0], ex.at[0] + 60);
  r.loop();
  r.loop([r.msg(qa, OP.EXIT, { exit: ex.id })]);
  r.loop();
  assert.equal(at(r, "qing").y, ex.arrive[1]);
  assert.equal(at(r, "mei").y, ex.arrive[1], "一块儿过去了");
  assert.equal((at(r, "mei").ride || 0) > 0, (at(r, "qing").ride || 0) > 0, "路上花的钟点一样花");
  // 接过来领
  say(ma, { take: true });
  assert.deepEqual([led(r).lead, led(r).led], ["mei", "qing"]);
  const x0 = at(r, "mei").x, y0 = at(r, "mei").y;
  for (let i = 1; i <= 10; i++) r.loop([r.msg(ma, OP.MOVE, { x: at(r, "mei").x + (x0 > 500 ? -30 : 30), y: y0, seq: 100 + i })]);
  assert.ok(Math.abs(at(r, "mei").x - x0) > 200 && Math.abs(at(r, "mei").x - at(r, "qing").x) < 110, "这回是 TA 领着");
  say(qa, { off: true });
  assert.deepEqual(led(r), {});
  assert.ok(told(ma).some((x) => x.kind === "off" && x.why === "off" && x.by === "qing"));
  assert.ok(!JSON.stringify(r.life()).includes('"walk"'), "眼前的事，不进存档");
}

// ---------- 2b. 领着的已经定了这一段：跟着的自己走得开，不拽回来（拽过，两个人拔河站满九十秒） ----------
{
  const { r, qa, ma, say } = pair();
  say(qa, { hold: true });
  r.loop();
  r.loop([r.msg(qa, OP.PASS, {})]);
  assert.ok(G("worldReady")(r.life(), "qing") && led(r).lead === "qing" && !led(r).led, "定了还牵着，跟着的自己拿主意");
  const from = at(r, "mei").x;
  for (let i = 1; i <= 12; i++) r.loop([r.msg(ma, OP.MOVE, { x: at(r, "mei").x + 30, y: Y, seq: i })]);
  assert.ok(at(r, "mei").x > from + 300, `走得开（${from} 到 ${at(r, "mei").x}）`);
  assert.deepEqual(led(r), {}, "走开了就算松了手");
  assert.notEqual(r.state.walk.quiet, r.life().turn, "不算今天松过手，下一段还能再牵");
}

// ---------- 3. 一个动手，另一个跟着做；床各是各的；天黑翻篇就松开 ----------
{
  const { r, qa, say, told, ma } = pair();
  say(qa, { hold: true });
  const s = r.life(), w = s.world;
  w.slot = 2;
  const sp = C.map.spots.find((x) => { const a = G("worldPickAction")(s, C, "qing", x).act, z = C.map.zones.find((q) => q.id === x.zone); return x.scene === "street" && x.at[1] === Y && !z.owner && a && a.together && !a.quick && !a.duty && !G("worldCanAct")(s, C, "qing", x.id, true) && !G("worldCanAct")(s, C, "mei", x.id, true); });
  stand(r, sp.at[0], sp.at[0] + 60);
  r.loop();
  r.loop([r.msg(qa, OP.ACT, { spot: sp.id })]);
  assert.equal(at(r, "qing").action, at(r, "mei").action, "跟着做同一件");
  assert.ok(at(r, "qing").action && at(r, "mei").together, "算搭伴");
  assert.ok(told(ma).some((x) => x.kind === "pull" && x.by === "qing" && x.act));
  assert.equal(r.to(ma, OP.ERROR).length, 0);
}
{
  const { r, qa, say } = pair();
  say(qa, { hold: true });
  at(r, "qing").asleep = true;
  r.loop();
  assert.deepEqual([led(r), at(r, "mei").asleep], [{}, false], "一个睡下了，手就松开了");
}
{
  const { r, qa, say } = pair();
  say(qa, { hold: true });
  at(r, "mei").y = C.map.scenes.find((x) => x.id === "park").floors[0];
  r.loop();
  r.loop();
  assert.deepEqual(led(r), {}, "散在两张图上的，不硬拽");
}

// ---------- 4. 日子自己过着的：挨着就会牵上，换着领；松过手，今天就算了 ----------
{
  // 十岁、没有要紧事的那天是剪着过的（skim.ts）：换地方直接切过去，不牵
  const { r } = pair(10);
  const s = r.life();
  s.bond.close = 100;
  for (const k of ["qing", "mei"]) G("focusPick")(s, C, k, G("focusCan")(s, C, k)[0].id || G("focusCan")(s, C, k)[0]);
  s.turn += 1;
  G("worldStartDay")(s, C);
  quiet(s);
  stand(r, 1000, 1080);
  assert.ok(G("roomSkims")(r.state, s), "这天该剪着过");
  for (let k = 0; k < 20; k++) { r.state.walk.tried = -1; r.loop(); assert.deepEqual(led(r), {}, "剪着过的日子不自己牵"); if (r.life().world.event || !G("roomSkims")(r.state, s)) break; stand(r, 1000, 1080); }
}
{
  const { r, qa, ma, say, told } = pair(14);
  const s = r.life();
  s.bond.close = 100;
  for (const k of ["qing", "mei"]) { const pick = G("focusCan")(s, C, k)[0]; assert.ok(!G("focusPick")(s, C, k, pick.id || pick).error); }
  assert.ok(G("roomAutoOn")(r.state, "qing") && G("roomAutoOn")(r.state, "mei"));
  stand(r, 1000, 1080);
  let got = 0;
  for (let k = 0; k < 20 && !got; k++) { r.state.walk.tried = -1; r.loop(); if (led(r).lead) got = 1; stand(r, 1000, 1080); }
  assert.deepEqual(logger.lines.filter((l) => l[0] === "error"), []);
  assert.ok(got && told(qa).some((x) => x.kind === "drift"), "自己就牵上了");
  say(ma, { off: true });
  for (let k = 0; k < 40; k++) { stand(r, 1000, 1080); r.state.walk.tried = -1; r.loop(); assert.deepEqual(led(r), {}, "今天松过手了"); if (r.life().world.event) break; }
}

// 过门落脚的地方挨着图边：跟着的那个也站在图里头。站出去半步，这会儿两个人都掉了线、房间关了再开，就被当成站在地图外面送回家
{
  const { r, qa, say } = pair(20);
  const river = C.map.scenes.find((x) => x.id === "river"), y = river.floors[0];
  for (const [x, side] of [[river.width - 5, 1], [5, -1]]) {
    say(qa, { off: true });
    stand(r, 1000, 1000 + side * 60);
    r.state.walk.quiet = -1;
    say(qa, { hold: true });
    assert.equal(led(r).lead, "qing");
    r.loop();
    Object.assign(at(r, "qing"), { x, y });
    r.loop();
    const m = at(r, "mei");
    assert.ok(m.y === y && m.x >= 0 && m.x <= river.width, `跟过来了，站在图里（${m.x} / ${river.width}）`);
  }
}

// 顺手的事一段只做一回：做过了的写在 WORLD 的 quick 里，按钮照它灰掉（按了只会被挡回来）
{
  const { r, qa, errs } = pair(20);
  const act = C.map.actions.find((a) => a.id === "wash" && a.quick) || C.map.actions.find((a) => a.quick && !a.requires && !(a.needs.hunger > 0));
  const sp = C.map.spots.find((x) => x.action === act.id && G("worldSceneAt")(C, x.at[1]).id === "street") || C.map.spots.find((x) => x.action === act.id && !G("worldCanAct")(r.life(), C, "qing", x.id, true));
  Object.assign(at(r, "qing"), { x: sp.at[0], y: sp.at[1] });
  assert.deepEqual(J(G("worldView")(r.state).quick), []);
  r.loop([r.msg(qa, OP.ACT, { spot: sp.id, action: act.id })]);
  assert.equal(errs(qa).pop(), undefined);
  assert.deepEqual(J(G("worldView")(r.state).quick), ["qing:" + act.id]);
}

// ---------- 5. 一个人赶路 ----------
{
  const { r, qa, say, errs } = pair(20);
  const park = C.map.scenes.find((x) => x.id === "river");
  Object.assign(at(r, "mei"), { x: park.width / 2, y: park.floors[park.floors.length - 1] });
  const n = errs(qa).length;
  say(qa, { go: "mate", seq: 50 });
  assert.equal(errs(qa).length, n, errs(qa).pop());
  assert.equal(at(r, "qing").y, at(r, "mei").y, "到 TA 那张图了");
  assert.ok(Math.abs(at(r, "qing").x - at(r, "mei").x) <= G("WALK_ENTER") + 1, "最后几步自己走");
  const x = at(r, "qing").x;
  r.loop([r.msg(qa, OP.MOVE, { x: 10, y: 0, seq: 49 })]);
  assert.equal(at(r, "qing").x, x, "走之前的旧包不算");
  // 锁着的过不去，照实说
  const bar = C.map.scenes.find((sc) => G("worldSceneLock")(r.life(), C, sc, "qing"));
  if (bar) { say(qa, { go: "scene:" + bar.id }); assert.notEqual(G("worldSceneAt")(C, at(r, "qing").y).id, bar.id); assert.ok(errs(qa).length > n); }
  for (const bad of ["nope", "zone:nope", "scene:nope", { a: 1 }, null]) say(qa, { go: bad });
  assert.ok(errs(qa).length > n);
}

console.log("walk.test ✓");
