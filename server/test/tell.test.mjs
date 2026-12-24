// 亲口告诉 TA（server/src/tell.ts、room_tell.ts，docs/TELL.md）：说之前对门那儿一个字都没有；说了、接了才打开；等不来人不卡住；旧安装包照旧。
import assert from "node:assert/strict";
import { G, C, J, NAMES, fakeNakama, room, logger } from "./harness.mjs";

const OP = G("OP");
const T = C.tell;
const ROLES = ["qing", "mei"];
const qing = { userId: "user-a", sessionId: "sa" }, mei = { userId: "user-b", sessionId: "sb" };
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age === age) return t; return -1; };

// ---------- 词都在：怎么说 × 怎么接 × 过没过 × 在哪儿，一句不缺 ----------
for (const h of T.hows) for (const res of h.when === "any" ? ["ok", "bad"] : [h.when]) for (const place of ["teen", "young", "far"]) {
  for (const t of place === "far" ? h.farTakes : h.takes) {
    const say = T.says[[h.id, res, place, t].join(".")];
    assert.ok(say && say.text && T.takes[t], `${h.id}.${res}.${place}.${t}`);
    assert.equal(!!say.memory, res === "bad", "没过线、接住了的那回留一段回忆");
  }
}

/** 开一局，走到 age 岁那天早上。stats 是两个人的脑子；solo 是电脑陪着；hi 是哪几边的安装包懂这个 */
function open({ age = 15, mind = { qing: 5, mei: 9.4 }, solo = false, hi = ROLES, flags = {}, tune } = {}) {
  const env = fakeNakama();
  const made = env.rpc("rpcLifelineCreate", qing.userId, solo ? { name: NAMES.qing, solo: true, palName: NAMES.mei } : { name: NAMES.qing });
  if (!solo) env.rpc("rpcLifelineJoin", mei.userId, { code: made.code, name: NAMES.mei });
  const R = room(env.nk, env.rpc("rpcLifelineOpen", qing.userId, { lifelineId: made.lifelineId }).matchId);
  R.env = env; R.id = made.lifelineId;
  R.who = solo ? [qing] : [qing, mei];
  R.join(R.who);
  R.me = Object.keys(R.state.presences).find((r) => R.state.presences[r].userId === qing.userId);
  R.p = solo ? { [R.me]: qing } : { [R.me]: qing, [G("lifeOther")(R.me)]: mei };
  R.loop(R.who.map((p) => R.msg(p, OP.ROLL, { confirm: true })));
  for (let i = 0; i < 300 && R.life().phase !== "life"; i++) R.loop();
  R.loop(ROLES.filter((r) => hi.includes(r) && R.p[r]).map((r) => R.msg(R.p[r], OP.TELL, { hi: true })));
  const s = R.life();
  s.log = [];
  for (const r of ROLES) {
    s.persons[r].stats.luck = 5;
    s.persons[r].stats.mind = mind[r];
    for (const f of ["p_known", ...(flags[r] || [])]) if (!s.persons[r].flags.includes(f)) s.persons[r].flags.push(f);
  }
  s.turn = turnAtAge(age);
  if (tune) tune(s);
  G("worldStartDay")(s, C);
  for (const r of ROLES) s.world.fate[r] = null;
  s.world.fate.mirror = null;
  return R;
}
/** 走到关口摆出来；只有一条路的当场就结了 */
function gate(R, id) {
  const s = R.life();
  if (id) s.world.fate.milestone = id;
  for (let i = 0; i < 900; i++) { R.loop(); if ((R.life().world.event && R.life().world.event.kind === "milestone") || R.life().tell) return R.life().world.event; }
  assert.fail("没等到关口");
}
/** 发给 role 的、从第 from 条起的全部消息，连同这会儿重进房会拿到的快照 */
const heard = (R, role, from) => R.sent.slice(from).filter((x) => x.to === null || x.to.includes(R.p[role].sessionId));
/** 两边各挑一条走得了的路（qing 挑最不看分的，mei 挑最看分的） */
function choose(R, pick = {}) {
  const pe = R.life().world.event;
  if (!pe) return; // 两个人都只剩一条路：当场就结了
  const ev = C.events.find((e) => e.id === pe.eventId);
  for (const r of pe.roles) {
    if (!R.p[r] || !R.life().world.event || R.life().world.event.choices[r]) continue;
    const locks = (G("lifeMilestoneLocks")(R.life(), C) || {})[r] || {};
    const can = ev.options.filter((o) => !locks[o.id] && G("lifeHasAll")(R.life().persons[r].flags, (o.requires || {}).flags) && G("lifeHasNone")(R.life().persons[r].flags, (o.requires || {}).notFlags));
    can.sort((a, b) => (b.min || 0) - (a.min || 0));
    const o = pick[r] ? pick[r](can) : r === "qing" ? can.at(-1) : can[0];
    R.loop([R.msg(R.p[r], OP.CHOOSE, { optionId: o.id })]);
  }
}
const tellOf = (R, role) => R.to(R.p[role], OP.TELL).at(-1)?.data;
const say = (R, role, how) => R.loop([R.msg(R.p[role], OP.TELL, { how })]);
const take = (R, role, t) => R.loop([R.msg(R.p[role], OP.TELL, { take: t })]);

// ---------- 两个人一台一部：中考，青没过，梅过了 ----------
{
  const R = open();
  const from0 = R.sent.length;
  gate(R, "m_senior");
  const card = (r) => heard(R, r, from0).filter((x) => x.op === OP.EVENT && x.data.tell).at(-1).data;
  assert.deepEqual([Object.keys(card("qing").locks), Object.keys(card("mei").locks)].flat().filter((r) => r === "mei").length <= 1, true);
  assert.ok(!card("mei").locks?.qing && !card("qing").locks?.mei, "对门够不够得着，选的时候不给看");
  assert.ok(!card("mei").event.swing?.qing && !card("qing").event.swing?.mei, "今天发挥得怎么样，也不给看");
  const before = J(R.life().persons), closeWas = R.life().bond.close, from = R.sent.length;
  choose(R);
  const t = R.life().tell;
  assert.ok(t, "压下来了");
  assert.deepEqual([t.ok.qing, t.ok.mei, t.place], [false, true, "teen"]);
  const real = R.life().log[t.at];
  for (let i = 0; i < 60; i++) R.loop();
  assert.ok(R.life().tell, "没人催，日子停着等");
  const min = R.life().world.minute;
  for (let i = 0; i < 20; i++) R.loop();
  assert.equal(R.life().world.minute, min, "钟没走");

  for (const r of ROLES) {
    const o = G("lifeOther")(r), all = JSON.stringify(heard(R, r, from).map((x) => x.data));
    const res = real.results[o];
    assert.ok(!all.includes(`"${res.text}"`) && !all.includes(res.text), `${r} 收到的里没有 ${o} 的结果`);
    if (res.path) assert.ok(!all.includes(res.path) || JSON.stringify(real.results[r]).includes(res.path) , "路也没有");
    assert.ok(!all.includes(real.resonance?.text || real.text), "两个人之间的那句也先不发");
    const log = heard(R, r, from).filter((x) => x.op === OP.LOG).flatMap((x) => x.data.entries).find((e) => e.kind === "milestone");
    assert.ok(log.hush && log.results[r] && !log.results[o] && log.choices[o] === null, "自己的在，对门的不在");
    const snap = J(G("snapshot")(R.state, r)).life;
    assert.deepEqual(snap.persons, before, "快照里两个人还是关口以前的样子，数字一个没动");
    assert.equal(snap.bond.close, closeWas);
    assert.ok(!snap.log.at(-1).results[o]);
    assert.ok(!("was" in snap) && !JSON.stringify(snap.tell).includes(res.text));
    assert.equal(snap.tell.owes, true);
    assert.equal(snap.tell.ta, null, "没走过来以前，什么都不说");
    assert.deepEqual(snap.tell.mine.hows.map((h) => h.id), r === "qing" ? ["plain", "straight", "guess"] : ["run", "straight", "guess"], "过没过，摆的说法不一样");
  }
  // 青绷着脸走过来：梅看见的只是绷着的脸，过没过的两种人摆的接法一模一样
  const n = R.sent.length;
  say(R, "qing", "straight");
  const v = tellOf(R, "mei").tell;
  assert.equal(v.ta.see, "青走过来站住，脸上什么也看不出来。");
  assert.deepEqual(J(v.ta.takes.map((x) => x.id)), J(T.hows.find((h) => h.id === "straight").takes));
  assert.ok(!JSON.stringify(heard(R, "mei", n).map((x) => x.data)).includes(real.results.qing.text));
  assert.equal(tellOf(R, "qing").tell.mine.how, "straight");
  // 梅也想好怎么说了：先来的先说
  say(R, "mei", "run");
  assert.equal(tellOf(R, "qing").tell.ta, null, "一回一个人");
  const mood = J(R.life().persons);
  take(R, "mei", "beside");
  const told = tellOf(R, "mei").tell.told.qing;
  assert.deepEqual([told.how, told.take, told.ok], ["straight", "beside", false]);
  assert.equal(told.say, T.says["straight.bad.teen.beside"].text.replace(/\{a\}/g, "青").replace(/\{b\}/g, "梅"));
  assert.equal(told.result.text, real.results.qing.text, "接了，纸才打开");
  assert.ok(R.life().persons.qing.needs.mood > mood.qing.needs.mood || mood.qing.needs.mood >= 100, "没过的那个缓过来得多");
  assert.ok(R.life().memories.some((m) => m.title === T.says["straight.bad.teen.beside"].memory), "没考上、有人接住了的那天，留下一段");
  assert.ok(tellOf(R, "qing").tell.ta, "轮到梅说");
  assert.ok(!JSON.stringify(heard(R, "qing", from).map((x) => x.data)).includes(real.results.mei.text), "梅的还压着");
  const n2 = R.sent.length;
  take(R, "qing", "hug");
  assert.ok(!R.life().tell);
  for (const r of ROLES) {
    const m = R.to(R.p[r], OP.TELL).at(-1).data;
    assert.equal(m.tell, null);
    assert.ok(m.done.results.qing && m.done.results.mei && m.done.told.mei.take === "hug" && !m.done.hush, "整条放开");
    const snap = J(G("snapshot")(R.state, r)).life;
    assert.equal(snap.tell, null);
    assert.deepEqual(snap.persons, J(R.life().persons));
    assert.ok(snap.log.at(-1).told.qing.say);
  }
  assert.ok(R.sent.length > n2);
  const e = R.life().log.find((x) => x.told);
  assert.equal(e.kind, "milestone");
  for (let i = 0; i < 5; i++) R.loop();
  assert.ok(R.env.record(R.id), "存了档");
  // 老了再来一回：想得起上回
  const s = R.life(), h = T.hows.find((x) => x.id === "straight");
  assert.equal(G("tellAgain")(s, h, "qing", s.log.length), "上回青也绷着脸，那回是真没过。");
  assert.equal(G("tellAgain")(s, h, "mei", s.log.length), null, "上回不是这么说的，不提");
}

// ---------- 亲近一道关只加一回，跟过没过没有关系 ----------
{
  const gain = [];
  for (const mind of [{ qing: 5, mei: 5 }, { qing: 9.4, mei: 9.4 }]) {
    const R = open({ mind });
    gate(R, "m_senior"); choose(R, { qing: (c) => c[0] });
    const c = R.life().bond.close = 40; // 亲近越高长得越慢：拿同一个底子比
    for (const r of ROLES) { say(R, r, "guess"); take(R, G("lifeOther")(r), "food"); }
    gain.push(Math.round((R.life().bond.close - c) * 100) / 100);
  }
  assert.equal(gain[0], gain[1], "考没考上，亲近长的一样多");
  assert.ok(gain[0] > 0 && gain[0] <= T.gain.close * 1.5);
}

// ---------- 不能替人说、不能乱接；压着的时候别的事先不做 ----------
{
  const R = open();
  gate(R, "m_senior"); choose(R);
  take(R, "mei", "hug");
  assert.deepEqual(J(R.life().tell.told), {}, "没人走过来，接不了");
  say(R, "qing", "run");
  assert.equal(R.life().tell.line.length, 0, "没过线的，没有「举起来跑过去」这一样");
  say(R, "qing", "plain"); say(R, "qing", "guess");
  assert.equal(R.life().tell.line[0].how, "plain", "挑了不改");
  take(R, "qing", "beside");
  assert.deepEqual(J(R.life().tell.told), {}, "自己接不了自己的");
  take(R, "mei", "hug");
  assert.deepEqual(J(R.life().tell.told), {}, "没有这么个接法");
  const n = R.sent.length;
  R.loop([R.msg(mei, OP.ACT, { spot: "x" })]);
  assert.ok(R.sent.slice(n).some((x) => x.op === OP.ERROR && x.data.message.includes("那张纸")));
}

// ---------- 走开了：等一会儿，纸自己打开，日子接着过 ----------
{
  const R = open();
  gate(R, "m_senior"); choose(R);
  say(R, "qing", "plain"); say(R, "mei", "run");
  R.leave([R.p.mei]);
  const c = R.life().bond.close;
  for (let i = 0; i < (G("HOLD_STEPPED_OUT") + 3) * 10; i++) R.loop();
  assert.ok(R.life().tell.told.qing, "没人接，纸自己打开");
  assert.equal(R.life().tell.told.qing.take, null);
  assert.ok(R.life().tell.told.qing.say.startsWith("青等了一会儿"));
  assert.equal(R.life().bond.close, c, "没人接的，什么也不加");
  // 回来了：手里还攥着自己的，照样能说
  R.join([R.p.mei]);
  R.loop([R.msg(R.p.mei, OP.TELL, { hi: true })]);
  assert.ok(tellOf(R, "mei").tell.told.qing);
  take(R, "qing", "hug");
  assert.ok(!R.life().tell);
}

// ---------- 都在线、谁也不动：也有个头 ----------
{
  const R = open();
  gate(R, "m_senior"); choose(R);
  say(R, "qing", "plain");
  for (let i = 0; i < (G("HOLD_IDLE_GATE") * 2 + 5) * 10; i++) R.loop();
  assert.ok(!R.life().tell, "不会一直停在这儿");
}

// ---------- 有一边的安装包不懂：照旧两边一起揭晓，消息一个字不多 ----------
for (const hi of [[], ["qing"], ["mei"]]) {
  const R = open({ hi });
  const from = R.sent.length;
  gate(R, "m_senior"); choose(R);
  assert.ok(!R.life().tell);
  const e = R.sent.slice(from).filter((x) => x.op === OP.LOG).flatMap((x) => x.data.entries).find((x) => x.kind === "milestone");
  assert.ok(e.results.qing && e.results.mei && !e.hush && !e.told);
  assert.ok(!R.sent.slice(from).some((x) => x.op === OP.TELL));
  assert.ok(R.sent.slice(from).some((x) => x.op === OP.EVENT && x.to === null && !x.data.tell), "卡也是照旧的那一份");
}

// ---------- 还没认识的、别的关，不走这一套 ----------
{
  const R = open({ tune: (s) => { for (const r of ROLES) s.persons[r].flags = s.persons[r].flags.filter((f) => f !== "p_known"); } });
  gate(R, "m_senior"); choose(R);
  assert.ok(!R.life().tell, "还不认识，没有谁可告诉");
}

// ---------- 只有一个人轮得到（TA 早就不念书了）：他说，TA 接 ----------
{
  const R = open({ age: 18, mind: { qing: 9.4, mei: 5 }, flags: { mei: ["vocational"] } });
  gate(R, "m_gaokao"); choose(R, { qing: (c) => c[0] });
  assert.deepEqual(J(R.life().tell.roles), ["qing"]);
  assert.equal(R.life().tell.place, "young");
  assert.equal(tellOf(R, "mei").tell.mine, null);
  say(R, "qing", "run"); take(R, "mei", "sit");
  assert.ok(!R.life().tell);
}

// ---------- 住得远：打电话，词是电话里的 ----------
{
  const R = open({ age: 19, mind: { qing: 9.4, mei: 5 }, flags: { qing: ["retake"], mei: ["uni_away"] } });
  assert.ok(G("outsideFar")(R.life(), C, "mei"));
  gate(R, "m_retake"); choose(R, { qing: (c) => c[0] });
  assert.deepEqual([R.life().tell.place, J(R.life().tell.roles)], ["far", ["qing"]]);
  say(R, "qing", "straight");
  assert.ok(tellOf(R, "mei").tell.far && tellOf(R, "mei").tell.ta.see.startsWith("电话响了"));
  take(R, "mei", "eat");
  assert.ok(!R.life().tell);
  assert.equal(R.life().log.at(-1).told.qing.say, G("tellFill")(R.life(), T.says["straight.ok.far.eat"].text, "qing"));
}

// ---------- 一个人过：电脑那位会接，也会说 ----------
for (let k = 0; k < 6; k++) {
  const R = open({ solo: true, hi: ROLES, mind: k % 2 ? { qing: 5, mei: 9.4 } : { qing: 9.4, mei: 5 }, tune: (s) => { s.seed = 100 + k; } });
  gate(R, "m_senior"); choose(R, { qing: (c) => c[0], mei: (c) => c[0] });
  for (let i = 0; i < 400 && !R.life().tell; i++) R.loop();
  assert.ok(R.life().tell, "电脑陪着也走这一套");
  let ticks = 0;
  while (R.life().tell && ticks++ < 1200) {
    const v = tellOf(R, R.me)?.tell;
    if (v?.ta && ticks % 30 === 0) take(R, R.me, v.ta.takes[k % 4].id);
    else if (v?.mine && !v.mine.how && ticks > 60) say(R, R.me, v.mine.hows[k % 3].id);
    else R.loop();
  }
  assert.ok(!R.life().tell, "说完了");
  assert.ok(ticks < 500, `两张纸说完用了 ${ticks / 10} 秒`);
  const e = R.life().log.find((x) => x.told);
  assert.ok(ROLES.every((r) => e.told[r] && e.told[r].take), "两边都有人接");
}

// ---------- 说到一半两个人都走了、房间散了：回来接着说；内容对不上的才放开，长卷那一条是全的 ----------
/** 都走了，房间关了，再开一间 */
function reopen(R) {
  R.leave(R.who);
  for (let i = 0; i < 3000 && R.loop(); i++);
  const id = R.env.rpc("rpcLifelineOpen", qing.userId, { lifelineId: R.id }).matchId;
  const N = room(R.env.nk, id);
  return Object.assign(N, { env: R.env, id: R.id, who: R.who, me: R.me, p: R.p });
}
{
  const R = open();
  gate(R, "m_senior"); choose(R); say(R, "qing", "plain");
  const s = J(R.life());
  assert.ok(s.tell);
  assert.deepEqual(J(G("lifeRepair")(J(s), C)).filter((n) => n.includes("tell")), []);
  for (const bad of [(x) => { x.tell.line[0].how = "没有"; }, (x) => { x.tell.at = 999; }, (x) => { x.tell.event = "m_x"; }]) {
    const x = J(s); bad(x);
    const notes = G("lifeRepair")(x, C);
    assert.ok(!x.tell && x.log.at(-1).results.qing && x.log.at(-1).results.mei && JSON.stringify(notes).includes("tell"));
  }

  const N = reopen(R);
  N.join(N.who);
  const snap = N.to(N.p.mei, OP.SNAPSHOT).at(-1).data;
  assert.ok(snap.life.tell.ta && !snap.away, "进门就看见 TA 还站在跟前，不说「你不在的时候」");
  assert.equal(snap.life.log.at(-1).results.qing, undefined, "还没说，照旧不漏");
  N.loop(ROLES.map((r) => N.msg(N.p[r], OP.TELL, { hi: true })));
  take(N, "mei", snap.life.tell.ta.takes[0].id);
  say(N, "mei", "guess"); take(N, "qing", tellOf(N, "qing").tell.ta.takes[0].id);
  assert.ok(!N.life().tell && ROLES.every((r) => N.life().log.at(-1).told[r].take), "接着说完了");
}
{
  const R = open();
  gate(R, "m_senior"); choose(R);
  const N = reopen(R);
  N.join(N.who); // 两边都不说 hi：旧安装包
  for (let i = 0; i < 200 && N.life().tell; i++) N.loop();
  assert.ok(!N.life().tell, "没人懂这一套，也不把日子停在这儿");
}
// ---------- TA 走开了，纸自己打开；TA 回来看得见这一条 ----------
{
  const R = open();
  gate(R, "m_senior"); choose(R);
  const at = R.life().tell.at;
  say(R, "qing", "plain");
  R.leave([R.p.mei]);
  for (let i = 0; i < 3000 && R.life().tell; i++) R.loop();
  assert.ok(!R.life().tell && R.life().log[at].told.qing.take === null);
  R.join([R.p.mei]);
  assert.ok(R.to(R.p.mei, OP.SNAPSHOT).at(-1).data.away.log <= at, "没听见的那条算在「你不在的时候」里");
}

assert.deepEqual(logger.lines.filter((l) => l[0] === "error"), [], "房间里没有吞掉的错");
console.log("tell.test ✓");
