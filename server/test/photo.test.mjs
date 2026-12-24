// 合影（photo.ts，docs/UI.md「拍照模式」）：叫一声、点头才摆、按了快门底片到对门手里。
// 钉住：没点头发不出底片 / 摇头、没人应、走开、换天自己散 / 底片只留认得的几样 / 只到对门那一边 / 不进存档、不改一生 / 电脑陪着的自己点头。
import assert from "node:assert/strict";
import { G, C, J, fakeNakama, room } from "./harness.mjs";

const OP = G("OP");
const qing = { userId: "user-a", sessionId: "sa" };
const mei = { userId: "user-b", sessionId: "sb" };
const current = G("PROTOCOL_VERSION");
let seed = 41;
Math.random = () => { seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0; return seed / 4294967296; };

function start(solo = false) {
  const { rpc, nk, record } = fakeNakama();
  const a = rpc("rpcLifelineCreate", qing.userId, { name: "小青", solo });
  if (!solo) rpc("rpcLifelineJoin", mei.userId, { code: a.code, name: "小梅" });
  const open = rpc("rpcLifelineOpen", qing.userId, { lifelineId: a.lifelineId });
  const R = room(nk, open.matchId);
  const who = solo ? [qing] : [qing, mei];
  for (const p of who) assert.ok(R.attempt(p, { protocol: String(current) }).accept);
  R.join(who);
  R.loop(who.map((p) => R.msg(p, OP.ROLL, { confirm: true })));
  for (let n = 0; R.life().phase !== "life" && n < 150; n++) assert.ok(R.loop());
  assert.equal(R.life().phase, "life");
  // 站到一块儿
  const w = R.life().world;
  w.event = null;
  w.fate = { mirror: null, qing: null, mei: null }; // 只看拍照：今天什么事也没有
  w.actors.mei.y = w.actors.qing.y;
  w.actors.mei.x = w.actors.qing.x + 90;
  const say = (p, body) => assert.ok(R.loop([R.msg(p, OP.PHOTO, body)]));
  const seen = () => { for (let i = 0; i < 2; i++) assert.ok(R.loop()); return R.to(qing, OP.WORLD).reduce((v, m) => ({ ...v, ...m.data }), {}).photo; };
  return { R, say, seen, saved: () => record(a.lifelineId) };
}
const at = (R) => G("worldSceneAt")(C, R.life().world.actors.qing.y).id;
const film = (R, more = {}) => ({ v: 1, map: at(R), y: 800, m: 600, w: "", se: "spring", st: "childhood", t: 3.2, pose: 1, h: 1, who: [["qing", 700], ["mei", 790]], turn: [0, 0], on: ["qing"],
  fr: { a: [7, 1, 0], y: 12, p: 3, d: 5, l: 50, r: 0, b: 0.5, f: 0, k: 1, s: 1 }, ...more });

assert.equal(OP.PHOTO, 36);

{
  const { R, say, seen, saved } = start();
  assert.deepEqual(J(seen()), {}, "没人叫也带着这一栏：安装包靠它知道服务器认得");
  say(qing, { film: film(R) });
  assert.equal(R.to(mei, OP.PHOTO).length, 0, "没点头，底片出不去");
  say(qing, { ask: 1 });
  assert.deepEqual(J(seen()), { by: "qing", pose: 1, st: "ask" });
  say(qing, { yes: true });
  assert.equal(seen().st, "ask", "自己不能替对门点头");
  say(mei, { yes: true });
  assert.equal(seen().st, "yes");
  say(qing, { ask: 3 });
  assert.deepEqual(J(seen()), { by: "qing", pose: 3, st: "yes" }, "站好了换姿势不用再问");
  say(mei, { ask: 2 });
  assert.equal(R.to(mei, OP.ERROR).length, 1, "TA 正拿着相机");
  say(mei, { film: film(R) });
  assert.equal(R.to(qing, OP.PHOTO).length, 0, "拿相机的那个人才发得了");
  say(qing, { film: film(R, { junk: "x".repeat(9000), who: [["qing", 700, "extra"], ["mei", 790]] }) });
  assert.equal(R.to(qing, OP.PHOTO).length, 0, "自己那张自己已经洗了");
  assert.deepEqual(J(R.to(mei, OP.PHOTO).map((m) => m.data)), [{ by: "qing", film: film(R) }], "只留认得的那几样");
  say(qing, { film: film(R) });
  assert.equal(R.to(mei, OP.PHOTO).length, 1, "一秒一张");
  for (let i = 0; i < 10; i++) R.loop();
  for (const bad of [null, 3, [], {}, film(R, { map: "moon" }), film(R, { y: "1" }), film(R, { who: [["dog", 1]] }), film(R, { turn: [1] }), film(R, { fr: { a: [1, 2] } }), film(R, { se: "a".repeat(99) })]) say(qing, { film: bad });
  assert.equal(R.to(mei, OP.PHOTO).length, 1, "坏底片不转");
  R.life().world.actors.mei.x += 900;
  assert.deepEqual(J(seen()), {}, "走开了就散");
  say(qing, { ask: 1 });
  assert.deepEqual(J(seen()), {}, "离得远叫不着");
  assert.ok(!JSON.stringify(saved()).includes('"photo"'), "不进存档");
}

{
  const { R, say, seen } = start();
  say(qing, { ask: 1 });
  say(mei, { yes: false });
  assert.equal(seen().st, "no");
  for (let i = 0; i < 25; i++) R.loop();
  assert.deepEqual(J(seen()), {}, "摇头给人看两秒就收");
  say(qing, { ask: 1 });
  say(mei, { ask: 4 });
  assert.deepEqual(J(seen()), { by: "mei", pose: 4, st: "yes" }, "两个人同时叫对方：都点头了");
  say(qing, { yes: false });
  assert.deepEqual(J(seen()), {}, "谁说不拍了都散");
  say(qing, { ask: 1 });
  for (let i = 0; i < 205; i++) { R.life().world.event = null; R.loop(); }
  assert.equal(seen().st, "no", "二十秒没人应");
  for (const bad of ["1", 1.5, -1, 999, null, {}]) say(qing, { ask: bad });
  assert.ok(R.to(qing, OP.ERROR).length >= 6);
  R.leave([mei]);
  say(qing, { ask: 1 });
  assert.deepEqual(J(seen()), {}, "人不在叫不着");
}

{
  const { R, say, seen } = start(true);
  say(qing, { ask: 1 });
  let v;
  for (let i = 0; i < 12 && (v = seen()).st !== "yes"; i++) assert.ok(R.loop());
  assert.equal(v.st, "yes", "电脑陪着的过一会儿点头");
  assert.equal(R.state.pals.mei.say.k, "photo_yes");
  const x = R.life().world.actors.mei.x;
  for (let i = 0; i < 50; i++) { R.life().world.event = null; R.loop(); }
  assert.equal(R.life().world.actors.mei.x, x, "站好了不自己走开");
  say(qing, { film: film(R) });
  assert.equal(R.to(qing, OP.PHOTO).length, 0);
}
console.log("✓ 合影：点头才摆 / 底片只到对门、只留认得的 / 散得干净 / 不进存档 / 电脑陪着的会应");
