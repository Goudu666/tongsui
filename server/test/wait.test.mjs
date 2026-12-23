// 两个人的日子里谁等谁（src/wait.ts）和「你不在的时候」（room.ts 的 roomLeft / roomAway）：
//   1) 一件事摆着：一直不在的等 12 秒；看着卡走开的等 1 分钟，关口 3 分钟；在线不动的，对门选完才开始数
//   2) 两个人都切出去：不数，回来还是那张卡
//   3) 到几秒、等的是谁，两边都看得见（WORLD 的 hold）；这一段也一样
//   4) 只有走了的那个人在看：日子停着；活着的那个三天没来，影子替他过完
//   5) 回来：告诉你过了几天、长卷从第几条起没看见；一个人过的不提
import assert from "node:assert/strict";
import { G, C, J, fakeNakama, room } from "./harness.mjs";

const HZ = 10;
/** 两个人开了局的房间，日子安安静静（今天没安排事） */
function pair() {
  const { nk, rpc } = fakeNakama();
  const a = rpc("rpcLifelineCreate", "user-a", { name: "小青" });
  rpc("rpcLifelineJoin", "user-b", { code: a.code, name: "小梅" });
  const { matchId } = rpc("rpcLifelineOpen", "user-a", { lifelineId: a.lifelineId });
  const R = room(nk, matchId);
  let n = 0;
  const p = { qing: { userId: "user-a", sessionId: "a0" }, mei: { userId: "user-b", sessionId: "b0" } };
  const enter = (r) => { p[r] = { userId: p[r].userId, sessionId: `${r}${++n}` }; R.attempt(p[r], { protocol: String(G("PROTOCOL_VERSION")) }); R.join([p[r]]); return p[r]; };
  const exit = (r) => R.leave([p[r]]);
  enter("qing"); enter("mei");
  R.loop([R.msg(p.qing, 2, { confirm: true }), R.msg(p.mei, 2, { confirm: true })]);
  assert.equal(R.life().phase, "life");
  R.life().world.fate = { mirror: null, qing: null, mei: null };
  R.life().world.event = null;
  return { R, p, enter, exit, nk, id: a.lifelineId, rpc };
}
const put = (R, id, kind, roles = ["qing", "mei"]) => { R.life().world.event = { eventId: id, kind, roles, choices: {}, shadow: [] }; };
const secs = (R, s) => { for (let i = 0; i < Math.round(s * HZ); i++) if (!R.loop()) return false; return true; };
/** 从现在起几秒以后这件事结了；等到 max 秒还没结就是 null */
function settles(R, max) { for (let i = 1; i <= max * HZ; i++) { if (!R.loop()) return "关房"; if (!R.life().world.event) return i / HZ; } return null; }
const world = (R) => R.sent.filter((m) => m.op === 7).reduce((acc, m) => (m.data && m.data.dl ? { ...acc, ...m.data } : m.data), {});
const near = (got, want, why) => assert.ok(typeof got === "number" && Math.abs(got - want) <= 1.5, `${why}：该等 ${want} 秒，等了 ${got}`);
const CAT = "c_stray_cat";
const cat = C.events.find((e) => e.id === CAT).options[0].id;
const GATE_EV = C.events.find((e) => e.kind === "milestone");
const GATE = GATE_EV.id;

// ---------- 1. 等多久 ----------
{
  let { R, p, exit } = pair();
  exit("mei"); secs(R, 1);
  put(R, CAT, "mirror"); R.loop([R.msg(p.qing, 6, { optionId: cat })]);
  near(settles(R, 40), 12, "这件事摆出来以前就不在的");
  assert.deepEqual(J(R.life().log.at(-1).shadow), ["mei"]);

  ({ R, p, exit } = pair());
  put(R, CAT, "mirror"); R.loop([R.msg(p.qing, 6, { optionId: cat })]);
  exit("mei");
  near(settles(R, 100), 60, "看着卡走开的");

  ({ R, p, exit } = pair());
  put(R, GATE, "milestone"); secs(R, 1);
  const open = GATE_EV.options.find((o) => !G("lifeOptionLock")(GATE_EV, o, R.life().persons.qing, 0, R.life().bond, false));
  R.loop([R.msg(p.qing, 6, { optionId: open.id })]);
  assert.ok(R.life().world.event.choices.qing, "青先定了");
  exit("mei");
  near(settles(R, 220), 180, "关口上走开的（去商量了）");

  ({ R, p } = pair());
  put(R, CAT, "mirror");
  assert.equal(settles(R, 200), null, "两个人都在、都没选：谁也没在等谁，不数");
  R.loop([R.msg(p.qing, 6, { optionId: cat })]);
  near(settles(R, 120), 90, "在线不动的，对门选完才开始数");

  // 对门自己的一件事（solo）：眼前什么都停住，另一个人从一开头就在等
  ({ R, p } = pair());
  const solo = C.events.find((e) => e.kind === "solo" && e.options.length > 1);
  put(R, solo.id, "solo", ["mei"]);
  near(settles(R, 120), 90, "对门自己的事不动");
  console.log("✓ 等多久：一直不在 12 秒 / 看着卡走开 1 分钟、关口 3 分钟 / 在线不动 90 秒，对门选完才数 / 都在都没选不数");
}

// ---------- 2. 都切出去 ----------
{
  const { R, p, enter, exit } = pair();
  put(R, GATE, "milestone"); secs(R, 1);
  exit("qing"); exit("mei");
  assert.ok(secs(R, 100), "房间还在");
  assert.equal(R.life().world.event?.eventId, GATE, "两个人都去微信上商量：影子谁也不替");
  assert.deepEqual(J(R.life().world.event.choices), {});
  enter("mei"); secs(R, 100);
  assert.equal(R.life().world.event?.eventId, GATE, "梅先回来：青也是看着卡走的，一样等");
  const snap = R.to(p.mei, 1).at(-1).data;
  assert.equal(snap.away, undefined, "什么都没过：不说「你不在的时候」");
  console.log("✓ 两个人都切出去：不数，回来还是那张卡");
}

// ---------- 3. 看得见还有几秒 ----------
{
  const { R, p, exit, enter } = pair();
  put(R, CAT, "mirror"); secs(R, 1);
  assert.equal(world(R).hold, null);
  R.loop([R.msg(p.qing, 6, { optionId: cat })]); secs(R, 1);
  let h = world(R).hold;
  assert.equal(h.role, "mei"); assert.equal(h.away, false); assert.equal(h.slot, false);
  assert.ok(h.sec >= 87 && h.sec <= 90, `还有 ${h.sec} 秒`);
  exit("mei"); secs(R, 1);
  h = world(R).hold;
  assert.equal(h.away, true); assert.ok(h.sec <= 60 && h.sec > 57);
  enter("mei"); secs(R, 1);
  assert.ok(world(R).hold.sec > 87, "人回来了：从头数");
  R.loop([R.msg(p.mei, 6, { optionId: cat })]); secs(R, 1);
  assert.equal(world(R).hold, null, "都选了：没在等");
  // 这一段：青歇着，梅还没定
  R.life().world.fate = { mirror: null, qing: null, mei: null };
  R.life().world.playing = false;
  R.loop([R.msg(p.qing, 22, {})]); secs(R, 5);
  h = world(R).hold;
  assert.equal(h.role, "mei"); assert.equal(h.slot, true);
  assert.ok(h.sec <= 86 && h.sec >= 83, `这一段还等 ${h.sec} 秒`);
  assert.equal(world(R).still, false);
  console.log("✓ 看得见：等的是谁、还有几秒、TA 在不在 / 人回来从头数 / 这一段也一样");
}

// ---------- 4. 只有走了的那个人在看 ----------
{
  const { R, p, enter, exit } = pair();
  R.life().persons.qing.alive = false; R.life().persons.qing.diedAtAge = 70;
  exit("mei"); R.loop();
  const at = () => [R.life().turn, R.life().world.minute, R.life().world.slot];
  const was = at();
  secs(R, 300);
  assert.deepEqual(at(), was, "活着的那个人不在：日子停着，不由影子替 TA 过掉");
  assert.equal(world(R).still, true);
  enter("mei"); R.loop(); R.loop();
  assert.equal(world(R).still, false, "TA 回来，接着过");
  exit("mei"); R.loop();
  R.state.record.left.mei.at -= 3 * 24 * 3600 * 1000 + 1000;
  for (let i = 0; i < 6000 && R.life().turn === was[0]; i++) R.loop();
  assert.ok(R.life().turn > was[0] || R.life().phase === "ended", "三天没来：影子替 TA 过，这一世总有个头");
  void p;
  console.log("✓ 只有走了的那个人在看：日子停着 / 活着的回来接着过 / 三天没来，影子替他过完");
}

// ---------- 5. 你不在的时候 ----------
{
  const { R, p, enter, exit, nk, id, rpc } = pair();
  secs(R, 1);
  exit("mei"); enter("mei");
  assert.equal(R.to(p.mei, 1).at(-1).data.away, undefined, "断了一下就回来：不提");
  const turn = R.life().turn, log = R.life().log.length;
  exit("mei");
  // 青一个人过：什么都不做，一段一段歇过去
  for (let i = 0; i < 40000 && R.life().turn < turn + 2; i++) {
    const pe = R.life().world.event;
    const ms = [];
    if (pe && pe.roles.includes("qing") && !pe.choices.qing) ms.push(R.msg(p.qing, 6, { optionId: G("lifeShadowChoose")(R.life(), C, "qing", pe.eventId) }));
    else if (!pe && !G("worldReady")(R.life(), "qing")) ms.push(R.msg(p.qing, 22, {}));
    R.loop(ms);
  }
  assert.equal(R.life().turn, turn + 2);
  // 青也走了，房间关掉；第二天梅先回来，房间从存档重开
  exit("qing");
  while (R.loop());
  const again = room(nk, rpc("rpcLifelineOpen", "user-b", { lifelineId: id }).matchId);
  const back = { userId: "user-b", sessionId: "later" };
  again.join([back]);
  const away = again.to(back, 1).at(-1).data.away;
  assert.deepEqual(away, { turn, days: 2, log }, "过了几天、从哪条起没看见");
  again.leave([back]);
  again.join([{ ...back, sessionId: "later2" }]);
  assert.equal(again.to({ sessionId: "later2" }, 1).at(-1).data.away, undefined, "说过一遍就不说了");
  console.log("✓ 你不在的时候：几天、长卷从第几条起 / 断一下不提 / 关房、隔天再来也记着 / 只说一遍");
}
