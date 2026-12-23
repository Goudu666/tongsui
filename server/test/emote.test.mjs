// 协议 11 打招呼：走真的房间消息循环，明确它只是一条转发，不能改一生。
import assert from "node:assert/strict";
import { G, C, J, fakeNakama, room } from "./harness.mjs";

const OP = G("OP");
const qing = { userId: "user-a", sessionId: "sa" };
const mei = { userId: "user-b", sessionId: "sb" };
const current = G("PROTOCOL_VERSION");

function start(partner = current) {
  const { rpc, nk, record } = fakeNakama();
  const a = rpc("rpcLifelineCreate", qing.userId, { name: "小青", solo: !partner });
  if (partner) rpc("rpcLifelineJoin", mei.userId, { code: a.code, name: "小梅" });
  const open = rpc("rpcLifelineOpen", qing.userId, { lifelineId: a.lifelineId });
  const R = room(nk, open.matchId);
  assert.ok(R.attempt(qing, { protocol: String(current) }).accept);
  if (partner) assert.ok(R.attempt(mei, { protocol: String(partner) }).accept);
  R.join(partner ? [qing, mei] : [qing]);
  const greet = (sender, kind, extra = {}) => R.msg(sender, OP.EMOTE, { kind, ...extra });
  assert.ok(R.loop([greet(qing, "wave")]));
  assert.equal(R.to(qing, OP.EMOTE).length, 0, "还没投胎");
  R.loop((partner ? [qing, mei] : [qing]).map((p) => R.msg(p, OP.ROLL, { confirm: true })));
  for (let n = 0; R.life().phase !== "life" && n < 150; n++) assert.ok(R.loop());
  assert.equal(R.life().phase, "life");
  return { R, greet, saved: () => record(a.lifelineId) };
}

// 投胎推门（37）：只在投胎那一段转给对门，不写进这一世
{
  const { rpc, nk } = fakeNakama();
  const a = rpc("rpcLifelineCreate", qing.userId, { name: "小青" });
  rpc("rpcLifelineJoin", mei.userId, { code: a.code, name: "小梅" });
  const R = room(nk, rpc("rpcLifelineOpen", qing.userId, { lifelineId: a.lifelineId }).matchId);
  for (const p of [qing, mei]) assert.ok(R.attempt(p, { protocol: String(current) }).accept);
  R.join([qing, mei]);
  const before = JSON.stringify(R.life().rolls);
  R.loop([R.msg(qing, OP.GATE, { on: true, tier: 4 }), R.msg(mei, OP.GATE, { on: "yes" })]);
  assert.deepEqual(J(R.to(mei, OP.GATE).at(-1).data), { role: "qing", on: true });
  assert.deepEqual(J(R.to(qing, OP.GATE).at(-1).data), { role: "mei", on: false });
  assert.equal(JSON.stringify(R.life().rolls), before, "推门不改家境");
  R.loop([qing, mei].map((p) => R.msg(p, OP.ROLL, { confirm: true })));
  const n = R.to(mei, OP.GATE).length;
  R.loop([R.msg(qing, OP.GATE, { on: true })]);
  assert.equal(R.to(mei, OP.GATE).length, n, "出生以后就没有门了");
}

assert.equal(OP.EMOTE, 33);
assert.equal(G("EMOTE_SINCE_PROTOCOL"), 11);
for (const old of [9, 10]) {
  const { R, greet } = start(old);
  assert.ok(R.loop([greet(qing, "wave")]));
  assert.equal(R.to(qing, OP.EMOTE).length, 1);
  assert.equal(R.to(mei, OP.EMOTE).length, 0);
  assert.equal(R.to(mei, OP.ERROR).length, 0);
  assert.ok(R.loop([R.msg(mei, OP.PING, { t: 88 })]));
  assert.equal(R.to(mei, OP.PONG).at(-1).data.t, 88, "旧包还在正常收发");
}

{
  const { R, greet, saved } = start();
  const bad = [null, undefined, -1, {}, ["wave"], "constructor", "__proto__", "hi", "wave "];
  assert.ok(R.loop(bad.map((k) => greet(qing, k))));
  assert.equal(R.to(qing, OP.ERROR).length, bad.length);
  assert.equal(R.to(mei, OP.ERROR).length, 0);
  assert.equal(R.to(qing, OP.EMOTE).length, 0, "手势只认白名单");
  const a = R.life().world.actors.qing;
  const map = G("worldSceneAt")(C, a.y).id;
  const tick = R.state.tick + 1;
  const fake = { role: "mei", map: "fake", tick: 1000000, x: -1, words: "hello" };
  for (let i = 0; i < 5; i++) assert.ok(R.loop([greet(qing, "beckon", fake)]));
  assert.deepEqual(R.to(mei, OP.EMOTE).map((m) => m.data), [{ role: "qing", map, tick, x: a.x, kind: "beckon" }]);
  assert.ok(R.loop([greet(mei, "joy")]));
  assert.equal(R.to(qing, OP.EMOTE).at(-1).data.role, "mei", "两边分开计时");
  const again = { ...qing, sessionId: "sa2" };
  R.attempt(again, { protocol: String(current) });
  R.join([again]);
  while (R.state.tick < tick + 19) assert.ok(R.loop([greet(again, "wave")]));
  assert.equal(R.to(again, OP.EMOTE).length, 0, "重连也要等足 20 跳");
  assert.ok(R.loop([greet(qing, "sad"), greet(again, "five")]));
  assert.equal(R.to(again, OP.EMOTE).length, 1);
  assert.equal(R.to(again, OP.EMOTE)[0].data.kind, "five", "第 20 跳能发，旧连接无效");
  assert.equal(R.to(qing, OP.EMOTE).length, 2, "旧连接只收到重连前的两条");
  R.leave([again]);
  assert.ok(!JSON.stringify(saved()).includes("lastEmoteTick"), "限速不进存档");
}

{
  // 同一局同时推进两份。把打招呼以外的输入都固定，整个 LifeState 应逐字段相同。
  const { R, greet } = start();
  const twin = start().R;
  twin.state.record.life = J(R.life());
  const kinds = ["wave", "shy", "sad", "joy", "five", "beckon"];
  for (const k of kinds) {
    assert.ok(R.loop([greet(qing, k)]));
    assert.ok(twin.loop());
    for (let i = 1; i < 20; i++) { assert.ok(R.loop()); assert.ok(twin.loop()); }
  }
  assert.deepEqual(R.to(mei, OP.EMOTE).map((m) => m.data.kind), kinds);
  assert.deepEqual(J(R.life()), J(twin.life()), "不改钟、不改随机数、不改长卷");
  R.life().persons.mei.alive = false;
  assert.ok(R.loop([greet(qing, "wave")]));
  assert.equal(R.to(qing, OP.EMOTE).length, kinds.length, "一人不在世就停");
}

for (const rejoin of [false, true]) {
  const { R, greet, saved } = start(null);
  assert.ok(R.loop([greet(qing, "wave")]));
  if (rejoin) {
    R.leave([qing]);
    assert.ok(!JSON.stringify(saved()).includes("emoteReply"), "等回礼也不进存档");
    R.join([{ ...qing, sessionId: "sa2" }]);
  }
  for (let i = 0; i < 8; i++) assert.ok(R.loop());
  const received = R.sent.filter((m) => m.op === OP.EMOTE);
  assert.equal(received.length, rejoin ? 1 : 2, "电脑等一等再回，重连不补旧消息");
  if (!rejoin) {
    assert.equal(received[1].data.role, "mei");
    assert.equal(received[1].data.kind, "wave");
    assert.equal(received[1].data.tick - received[0].data.tick, 8);
  }
}

console.log("✓ 街上打招呼：六种手势、权威坐标、旧包、两秒冷却、重连、单机回礼、不改人生");
