// 插一手（docs/DUET.md 第八节）：TA 一个人碰上的事，这边看得见、能指一项、一个年纪能抢一回话。
// 钉住：谁插得上手（瞒着的、两个人的、关口、一个人了都插不上）/ 指了能改、抢了改不了、一个年纪一回 / 听没听怎么记、添多少 /
// 影子选的不算 / 结局念叨 / 房间：两边都收到、事结了路上那一下不算 / 电脑对门会指，也会等你、听你的 / 存档往返。
import assert from "node:assert/strict";
import { G, C, NAMES, J, fakeNakama, room } from "./harness.mjs";

const OP = G("OP"), TICK = 10;
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age >= age) return t; return -1; };
let birth = 41;
Math.random = () => { birth = (Math.imul(birth, 1664525) + 1013904223) >>> 0; return birth / 4294967296; };

function lifeAt(age, seed = 11) {
  const s = G("lifeCreate")(seed, C, undefined, "c92");
  for (const r of ["qing", "mei"]) G("lifeConfirm")(s, C, r, NAMES);
  s.turn = turnAtAge(age);
  G("worldStartDay")(s, C);
  return s;
}
const plain = C.events.find((e) => e.kind === "solo" && e.stage === "childhood" && e.options.length >= 3 && !e.options.some((o) => o.requires || o.cost || (o.effects && (o.effects.goto || o.effects.check))) && !C.checks?.some?.((k) => k.event === e.id));
const put = (s, id = plain.id, who = "qing", kind = "solo") => (s.world.event = { eventId: id, kind, roles: kind === "solo" ? [who] : ["qing", "mei"], choices: {}, shadow: [] });
const who = (s) => G("asideWho")(s, C, s.world.event);
const point = (s, r, id, grab = false) => G("asidePoint")(s, C, r, id, grab);
const [A, B, D] = plain.options.map((o) => o.id);

// ---------- 1. 谁插得上手 ----------
{
  assert.equal(OP.ASIDE, 42);
  assert.ok(Array.from(G("CLIENT_OPS")).includes(OP.ASIDE));
  const s = lifeAt(8);
  put(s);
  assert.equal(who(s), "mei");
  const flags = s.persons.qing.flags;
  s.persons.qing.flags = flags.filter((f) => f !== "p_known");
  assert.equal(who(s), null, "还没见过面，指不了");
  s.persons.qing.flags = flags;
  put(s, plain.id, "mei");
  assert.equal(who(s), "qing");
  put(s, C.events.find((e) => e.kind === "mirror" && !e.duo && !e.tandem).id, "", "mirror");
  assert.equal(who(s), null, "两个人的事各选各的，不许商量");
  assert.ok(C.secrets.length > 0);
  for (const x of C.secrets) for (const id of x.events) { put(s, id); assert.equal(who(s), null, `${id} 是瞒着 TA 的，不给看`); }
  put(s);
  s.persons.mei.alive = false;
  assert.equal(who(s), null, "一个人了");
}

// ---------- 2. 指、改主意、抢话 ----------
{
  const s = lifeAt(8);
  put(s);
  assert.ok(point(s, "qing", A), "自己的事自己选，不用指");
  assert.ok(point(s, "mei", "nope"));
  assert.ok(point(s, "mei", { toString: () => A }), "乱发的不认");
  assert.equal(point(s, "mei", A), null);
  assert.equal(point(s, "mei", B), null, "改主意");
  assert.deepEqual(J(G("asideView")(s, C, s.world.event)), { by: "mei", grab: true, kind: "say", id: B });
  assert.equal(point(s, "mei", D, true), null, "指了以后还能抢");
  assert.ok(point(s, "mei", A), "话抢出去了，改不了");
  assert.deepEqual(J(JSON.parse(JSON.stringify(s))), J(s));
}

// ---------- 3. 听没听 ----------
{
  const run = (grab, pickId, seed = 11) => {
    const s = lifeAt(8, seed);
    put(s);
    if (pickId !== "none") assert.equal(point(s, "mei", A, grab), null);
    const b0 = { ...s.bond };
    const got = G("worldChoose")(s, C, "qing", pickId === "none" ? A : pickId, false);
    assert.ok(got.entry, got.error || "");
    return { s, e: got.entry, close: s.bond.close - b0.close, sync: s.bond.sync - b0.sync };
  };
  const base = run(false, "none"), heed = run(false, A), defy = run(false, B), let_ = run(true, A), bar = run(true, B);
  assert.equal(base.e.aside, undefined, "没人插手，日志上没有这一栏");
  assert.deepEqual([heed.e.aside.heed, defy.e.aside.heed, let_.e.aside.heed, bar.e.aside.heed], [true, false, true, false]);
  assert.ok(heed.close > base.close && heed.sync > base.sync, "听了，近一点");
  assert.ok(let_.sync > heed.sync, "由着抢话，更近一点");
  assert.ok(!/[{}]/.test(heed.e.aside.line + defy.e.aside.line + let_.e.aside.line + bar.e.aside.line), "字都填上了");
  assert.ok(defy.e.aside.line.includes(plain.options[0].text), defy.e.aside.line);
  assert.equal(heed.s.log[heed.s.log.length - 1].aside.id, A, "进了长卷");
  assert.deepEqual(J(G("asideTally")(defy.s, "mei")), { said: 1, heard: 0, grab: 0, let: 0, at: [] });
  // 一个年纪一回
  const s = let_.s;
  put(s);
  assert.equal(G("asideView")(s, C, s.world.event).grab, false);
  assert.ok(point(s, "mei", A, true), "这个年纪抢过了");
  assert.equal(point(s, "mei", A), null, "指还是能指");
  s.turn = turnAtAge(13);
  s.world.event = null;
  put(s);
  assert.equal(point(s, "mei", B, true), null, "换了年纪又有一回");
  // 影子替选的不算：TA 没看见
  const g = lifeAt(8);
  put(g);
  point(g, "mei", A);
  assert.equal(G("worldChoose")(g, C, "qing", A, true).entry.aside, undefined);
  // 结局念叨
  g.duet = { ...G("duetOf")(g), aside: { mei: { said: 6, heard: 4, grab: 1, let: 1, at: ["childhood"] } } };
  const lines = J(G("asideEpitaph")(g, C));
  assert.equal(lines.length, 1);
  assert.ok(lines[0].includes("7") && lines[0].includes("5"), lines[0]);
}

// ---------- 4. 房间：两个真人 ----------
{
  const env = fakeNakama();
  const qa = { userId: "u-q", sessionId: "s-q", username: "q" }, ma = { userId: "u-m", sessionId: "s-m", username: "m" };
  const made = env.rpc("rpcLifelineCreate", qa.userId, { name: "小青" });
  env.rpc("rpcLifelineJoin", ma.userId, { code: made.code, name: "小梅" });
  const r = room(env.nk, env.rpc("rpcLifelineOpen", qa.userId, { lifelineId: made.lifelineId }).matchId);
  r.join([qa, ma]);
  r.loop([r.msg(qa, OP.ROLL, { confirm: true }), r.msg(ma, OP.ROLL, { confirm: true })]);
  for (const p of ["qing", "mei"]) if (!r.life().persons[p].flags.includes("p_known")) r.life().persons[p].flags.push("p_known"); // 认识了才指得了
  put(r.life());
  assert.deepEqual(J(G("eventView")(r.life(), r.life().world.event)).aside, { by: "mei", grab: true });
  r.loop([r.msg(ma, OP.ASIDE, { look: true })]);
  r.loop([r.msg(ma, OP.ASIDE, { say: B })]);
  const heard = (x) => J(r.to(x, OP.ASIDE).map((m) => m.data));
  assert.deepEqual(heard(qa), [{ event: plain.id, by: "mei", kind: "look", on: true }, { event: plain.id, by: "mei", kind: "say", id: B }]);
  assert.deepEqual(heard(ma), heard(qa), "两边都收到");
  r.loop([r.msg(qa, OP.CHOOSE, { optionId: B })]);
  const e = r.to(ma, OP.LOG).flatMap((m) => m.data.entries || []).find((x) => x.aside);
  assert.ok(e && e.aside.heed, "这边看得见听没听");
  const n = heard(ma).length, errs = r.to(ma, OP.ERROR).length;
  r.loop([r.msg(ma, OP.ASIDE, { say: A })]);
  assert.deepEqual([heard(ma).length, r.to(ma, OP.ERROR).length], [n, errs], "事结了：路上那一下当没发生，也不弹错");
}

// ---------- 5. 电脑对门：会指；碰上 TA 的事会等你、多半听你的 ----------
{
  const env = fakeNakama();
  const me = { userId: "u-solo", sessionId: "s-solo", username: "me" };
  const made = env.rpc("rpcLifelineCreate", me.userId, { name: "小青", solo: true });
  const r = room(env.nk, env.rpc("rpcLifelineOpen", me.userId, { lifelineId: made.lifelineId }).matchId);
  r.join([me]);
  for (let i = 0; i < 12 * TICK; i++) r.loop();
  r.loop([r.msg(me, OP.ROLL, { confirm: true })]);
  const pal = r.state.record.solo, mine = G("lifeOther")(pal);
  for (const p of ["qing", "mei"]) if (!r.life().persons[p].flags.includes("p_known")) r.life().persons[p].flags.push("p_known");
  let said = 0, grabbed = 0, early = 0, heed = 0, N = 60;
  const fresh = (role) => { const s = r.life(); s.turn++; s.world.playing = false; s.world.done = []; s.world.fate = { mirror: null, qing: null, mei: null }; put(s, plain.id, role); if (s.duet) delete s.duet.aside; };
  for (let k = 0; k < N; k++) {
    fresh(mine);
    for (let i = 0; i < 8 * TICK && r.life().world.event; i++) { r.loop(); if (r.life().world.event?.aside && i < 2 * TICK) early++; }
    const a = r.life().world.event.aside;
    if (a) a.kind === "grab" ? grabbed++ : said++;
    assert.equal(r.life().world.event.choices[mine], undefined, "指归指，不替你选");
    r.life().world.event = null;
  }
  assert.ok(said > N * 0.35 && said < N * 0.8 && grabbed < N * 0.2, `电脑指了 ${said} 回、抢了 ${grabbed} 回（${N}）`);
  assert.equal(early, 0, "先让你自己看一会儿");
  for (let k = 0; k < N; k++) {
    fresh(pal);
    r.loop([r.msg(me, OP.ASIDE, { look: true })]);
    for (let i = 0; i < 7 * TICK; i++) r.loop();
    assert.ok(r.life().world.event, "你看着，TA 等你一会儿");
    r.loop([r.msg(me, OP.ASIDE, { say: [A, B, D][k % 3] })]);
    let e = null;
    for (let i = 0; i < 10 * TICK && !e; i++) { r.loop(); e = r.life().log.find((x) => x.aside && x.turn === r.life().turn); }
    assert.ok(e, "指了以后 TA 就选了");
    if (e.aside.heed) heed++;
  }
  assert.ok(heed > N * 0.4 && heed < N, `听了 ${heed} 回（${N}）`);
}

console.log("aside.test ✓");
