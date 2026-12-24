// 拼一片天（room_side.ts，docs/SIDE.md）：服务器只转话。
// 钉住：没点开的收不到 / 叫得到对门、走开知会 / 话原样到、只到对门 / 太长太密的丢掉、srv 那一栏假冒不了 / 两个人都在的时候日子停着、一个走了接着走 / 眼前有事、一个人过、TA 不在各有一句 / 不进存档。
import assert from "node:assert/strict";
import { G, J, fakeNakama, room } from "./harness.mjs";

const OP = G("OP");
const qing = { userId: "user-a", sessionId: "sa" };
const mei = { userId: "user-b", sessionId: "sb" };
const current = G("PROTOCOL_VERSION");
let seed = 77;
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
  R.life().world.event = null;
  R.life().world.fate = { mirror: null, qing: null, mei: null };
  const say = (p, ...bodies) => assert.ok(R.loop(bodies.map((b) => R.msg(p, OP.SIDE, b))));
  const heard = (p) => J(R.to(p, OP.SIDE).map((m) => m.data));
  return { R, say, heard, saved: () => record(a.lifelineId) };
}

assert.equal(OP.SIDE, 50);

{
  const { R, say, heard, saved } = start();
  say(qing, { f: [1, 2] });
  assert.deepEqual([heard(qing), heard(mei)], [[], []], "没点开就说话，不理");
  say(qing, { hi: 1, t: 5 });
  assert.deepEqual(heard(qing), [{ srv: "wait" }]);
  assert.deepEqual(heard(mei), [{ srv: "call" }], "TA 还没点开：叫一声，话先不转");
  say(qing, { hi: 1, t: 5.2 });
  assert.equal(heard(mei).length, 1, "只叫一声");
  assert.equal(G("sideStill")(R.state), false, "一个人在楼顶，日子照走");
  say(mei, { hi: 1, t: 90 });
  assert.deepEqual(heard(qing).slice(1), [{ hi: 1, t: 90 }]);
  assert.deepEqual(heard(mei).slice(1), [{ srv: "wait" }]);
  assert.equal(G("sideStill")(R.state), true);
  assert.equal(G("roomRuns")(R.state, R.life()), false, "两个人都在，日子停着");
  say(qing, { fling: 3, p: [-40, 50], v: [90, 1.5], at: 6.25, n: 2, t: 6.25, srv: "none" });
  assert.deepEqual(heard(mei).at(-1), { fling: 3, p: [-40, 50], v: [90, 1.5], at: 6.25, n: 2, t: 6.25 }, "原样到，冒充服务器的那一栏抹掉");
  const n = heard(mei).length;
  say(qing, { junk: "x".repeat(900) });
  assert.equal(heard(mei).length, n, "太长的不转");
  say(qing, ...Array.from({ length: 30 }, (_, i) => ({ f: [i, 1] })));
  assert.equal(heard(mei).length, n + 10, "太密的只转前头十句");
  say(mei, { bye: 1 });
  assert.deepEqual(heard(qing).at(-1), { bye: 1 });
  assert.equal(G("roomRuns")(R.state, R.life()), true, "一个下去了，日子接着走");
  say(mei, { hi: 1 });
  R.leave([qing]);
  assert.deepEqual(heard(mei).at(-1), { bye: 1 }, "断线也算走开");
  say(mei, { hi: 1, t: 1 }, { f: [3, 3] });
  assert.equal(heard(mei).at(-1).srv ?? "", "", "已经在等了，不用再说一遍");
  assert.ok(!JSON.stringify(saved()).includes('"side"'), "不进存档");
}
{
  const { R, say, heard } = start();
  say(qing, { hi: 1 });
  say(qing, { bye: 1 });
  assert.deepEqual(heard(mei), [{ srv: "call" }, { srv: "off" }], "等不及走了：那一声也收回");
  R.life().world.event = { eventId: "x", kind: "solo", roles: ["qing"], startedAt: 0, choices: {} };
  R.state.side = undefined;
  G("sideHear")({ broadcastMessage: (op, s, to) => assert.deepEqual([op, JSON.parse(s)], [OP.SIDE, { srv: "busy" }]) }, R.state, "qing", { hi: 1 });
}
{
  const { say, heard } = start(true);
  say(qing, { hi: 1 });
  assert.deepEqual(heard(qing), [{ srv: "none" }], "一个人过：没有第二台");
}
console.log("✓ 拼一片天：没点开的收不到、叫得到对门、原样转、太长太密的丢、两个人都在日子停着、断线算走开、不进存档");
