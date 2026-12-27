// 关了游戏，手上的活没搁下（src/free_away.ts）：走开多久练多少、有个顶、不动岁数和钟；两个人都走了才算，各说各的，说一遍就清
import assert from "node:assert/strict";
import { G, C, J, NAMES, fakeNakama, room } from "./harness.mjs";

const HOUR = 3600e3, real = Date.now;
let shift = 0;
G("Date").now = () => real() + shift;

/** 二十五岁，青弹着吉他，梅画着画。solo：梅由电脑陪着 */
function life(who = ["qing", "mei"]) {
  const s = G("lifeCreate")(11, C, undefined, "c92");
  for (const r of ["qing", "mei"]) G("lifeConfirm")(s, C, r, NAMES);
  while (G("lifeTimeAt")(s.turn).age < 25) s.turn++;
  G("worldStartDay")(s, C);
  s.world.fate = { mirror: null, qing: null, mei: null };
  const what = { qing: ["guitar", "music"], mei: ["paint", "paint"] };
  for (const r of who) assert.equal(G("freeDo")(s, C, r, what[r][0], C.pursuits.list.find((k) => k.id === what[r][0]).ways[0].id), null);
  return s;
}

// ---------- 1. 走开多久，练多少 ----------
{
  const by = (h) => { const s = life(), was = J([s.turn, s.free.day, s.free.min]); const got = G("awayRun")(s, C, h); assert.deepEqual(J([s.turn, s.free.day, s.free.min]), was, "岁数、第几天、几点都不动"); return [s, got]; };
  assert.deepEqual(J(by(0.3)[1]), {}, "切出去一会儿的不算");
  const [s, one] = by(1), [t, night] = by(8), [, week] = by(24 * 7);
  assert.equal(one.qing.n, 6);
  assert.equal(night.qing.n, 48);
  assert.equal(week.qing.n, 48, "有个顶：关着不比开着划算");
  assert.ok(night.qing.lv > one.qing.lv - 1 && night.qing.made.length > one.qing.made.length, J(night.qing) + "");
  assert.equal(night.mei.id, "paint");
  assert.equal(t.free.sum.qing.guitar.n, 48, "收场那一句也算上");
  assert.deepEqual(J(JSON.parse(JSON.stringify(t))), J(t));
  const stats = (x) => x.persons.qing.stats.charm + x.persons.qing.stats.mind;
  assert.ok(stats(t) >= stats(s), "能力值也跟着长");
}

// ---------- 2. 进出房间 ----------
{
  const { nk, rpc, record } = fakeNakama();
  const a = rpc("rpcLifelineCreate", "user-a", { name: "小青" });
  rpc("rpcLifelineJoin", "user-b", { code: a.code, name: "小梅" });
  let n = 0;
  const p = { qing: { userId: "user-a" }, mei: { userId: "user-b" } };
  const open = () => room(nk, rpc("rpcLifelineOpen", "user-a", { lifelineId: a.lifelineId }).matchId);
  const enter = (R, r) => { p[r] = { ...p[r], sessionId: `${r}${++n}` }; R.attempt(p[r], { protocol: String(G("PROTOCOL_VERSION")) }); R.join([p[r]]); };
  const told = (R, r) => R.to(p[r], 51).map((x) => x.data.away).filter(Boolean);
  let R = open();
  enter(R, "qing"); enter(R, "mei");
  R.state.record.life = life();
  R.loop();
  R.leave([p.mei]);
  shift += 3 * HOUR; // 青还在：日子自己在过，不另算
  R.loop();
  enter(R, "mei");
  assert.equal(told(R, "mei").length, 0, "有一个人在的那段不算走开");
  R.leave([p.mei]); shift += HOUR; R.loop();
  R.leave([p.qing]);
  const lv = R.life().persons.qing.pursuits?.guitar?.xp ?? 0;
  shift += 5 * HOUR;
  enter(R, "qing");
  const q = told(R, "qing");
  assert.equal(q.length, 1);
  assert.ok(q[0].id === "guitar" && q[0].n === 30 && q[0].hours === 5, JSON.stringify(q[0]));
  assert.ok(q[0].made.length <= 3 && R.life().persons.qing.pursuits.guitar.xp > lv);
  const snap = R.to(p.qing, 1).at(-1)?.data;
  assert.ok(!snap?.away, "长卷里添的那几条，另一张单子说了");
  assert.equal(R.state.record.did.mei.n, 30, "梅的先记着");
  enter(R, "mei");
  assert.equal(told(R, "mei")[0].id, "paint");
  assert.equal(R.state.record.did, undefined, "说过就清");
  // 房间关了、连再见都没说上：照最后一回存档算
  R.leave([p.mei]);
  G("save")(nk, { info() {}, warn() {}, error() {} }, R.state, 999);
  delete R.state.presences.qing;
  shift += 2 * HOUR;
  for (let i = 0; i < 2000 && R.loop(); i++);
  assert.ok(record(a.lifelineId).idle > 0);
  R = open();
  enter(R, "qing");
  assert.equal(told(R, "qing")[0].n, 12);
}

console.log("✓ 走开以后：手上的活没搁下，一个钟头六轮、四十八轮封顶，岁数和钟都不动；两个人都走了才算，各说各的");
