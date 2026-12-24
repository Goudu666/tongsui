// 商量着来（docs/DUET.md 第十节，server/src/talk.ts、room_talk.ts、content/talk.yaml、events/half.yaml、events/fist.yaml）。钉住：
// 挂牌子的事没有一项会掉亲近 / 指、改、听你的、不服猜拳 / 猜拳谁赢、一样再来、连着三把不争 / 耍赖一个年纪一回、喊对喊冤 / 亮之前谁也看不见对方的手 /
// 一人半句只给自己那一半、念了才给、对得上只有一项 / 商量的不算默契率、不欠回话 / 影子跟着在场的 / 排日子一个年纪几件 / 房间：两边都认得才开 / 电脑对门 / 存档往返、修复。
import assert from "node:assert/strict";
import { G, C, NAMES, J, fakeNakama, room, logger } from "./harness.mjs";

const OP = G("OP"), TICK = 10, ROLES = ["qing", "mei"];
let birth = 41;
Math.random = () => { birth = (Math.imul(birth, 1664525) + 1013904223) >>> 0; return birth / 4294967296; };
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age >= age) return t; return -1; };
const book = J(C), all = [...book.events, ...book.story.events], evOf = (id) => all.find((e) => e.id === id);
const both = { qing: true, mei: true };

function lifeAt(age, seed = 11) {
  const s = G("lifeCreate")(seed, C, undefined, "c92");
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  s.turn = turnAtAge(age);
  G("worldStartDay")(s, C);
  return s;
}
function put(s, id, open = true) {
  s.world.event = { eventId: id, kind: "mirror", roles: ["qing", "mei"], choices: {}, shadow: [] };
  if (open) G("talkOpen")(s, C, s.world.event);
  return s;
}
const act = (s, r, body) => G("talkInput")(s, C, r, body);
/** 走这么多秒；结了就返回那一条 */
const run = (s, secs, online = both) => {
  for (let i = 0; i < secs * TICK; i++) { const t = G("worldAdvance")(s, C, 1 / TICK, online); if (t.entries.length) return t.entries[0]; }
  return null;
};
const view = (s, r) => J(G("talkView")(s, C, s.world.event, r));
const AGREE = all.filter((e) => e.talk === "agree"), HALF = book.events.filter((e) => e.talk === "half"), FIST = book.events.filter((e) => e.talk === "fist");
const plain = AGREE.find((e) => e.stage === "childhood" && e.options.length >= 3 && !e.options.some((o) => o.cost || o.requires));
const [A, B, D] = plain.options.map((o) => o.id);

// ---------- 1. 内容 ----------
{
  assert.equal(OP.TALK, 46);
  assert.ok(Array.from(G("CLIENT_OPS")).includes(46));
  assert.ok(AGREE.length >= 100 && HALF.length >= 12 && FIST.length >= 14, `${AGREE.length} / ${HALF.length} / ${FIST.length}`);
  for (const e of AGREE) {
    for (const o of e.options) assert.ok(!((o.effects.bond.close || 0) < 0), `${e.id}.${o.id} 会掉亲近，不许商量：TA 自己转身才有分量`);
    assert.ok(!e.duo && !e.tandem && !e.anyone && !(e.catches || []).length, e.id);
    assert.ok(!/_(shut|cold|thin)/.test(e.id), `${e.id} 是吵翻了、疏远了的变体，两个人不说话`);
  }
  for (const e of HALF) for (const w of e.ways) {
    const fit = w.halves[0].fits.filter((x) => w.halves[1].fits.includes(x));
    assert.deepEqual(J(fit), [w.key], `${e.id} 两个半句对得上的只有一项`);
    for (const h of w.halves) assert.ok(h.fits.length >= 2, `${e.id} 光看一半猜不准`);
  }
  for (const stage of Object.keys(G("TALK_QUOTA"))) for (const k of ["half", "fist"]) {
    const have = (k === "half" ? HALF : FIST).filter((e) => e.stage === stage).length;
    assert.ok(have > G("TALK_QUOTA")[stage][k], `${stage} 的 ${k} 至少比一世排的多一件，再玩一世才不重样`);
  }
}

// ---------- 2. 商量着来 ----------
{
  const s = put(lifeAt(8), plain.id);
  assert.ok(act(s, "qing", { point: "nope" }).error);
  act(s, "qing", { point: A });
  assert.deepEqual(view(s, "mei").point, { qing: A, mei: null }, "指了，对方当场看见");
  assert.equal(run(s, 5), null, "一个人指着不算数");
  act(s, "mei", { point: B });
  assert.equal(run(s, 5), null, "说不拢不算数");
  act(s, "mei", { point: A });
  assert.equal(run(s, 0.4), null, "稳一下才算");
  act(s, "mei", { point: D });
  assert.equal(run(s, 2), null, "这当口还能改主意");
  act(s, "mei", { point: A });
  const c0 = s.bond.close, y0 = s.bond.sync;
  const e = run(s, 2);
  assert.ok(e, "指到一块儿了");
  assert.equal(e.talk.how, "agree");
  assert.deepEqual(J(e.choices), { qing: A, mei: A });
  assert.equal(e.text, plain.resonance[A].text);
  assert.ok(e.talk.line);
  assert.ok(s.bond.close >= c0 && s.bond.sync === y0, "添亲近，不添默契");
  assert.equal(G("lifeStats")(s).mirrors, 0, "不算进默契率");
  assert.equal(s.world.event, null);
  assert.deepEqual(J(s.log.at(-1).talk), J(e.talk), "进了长卷");
}
{
  const s = put(lifeAt(8), plain.id);
  assert.equal(act(s, "qing", { give: true }).entry, null, "TA 还没指，没法听 TA 的");
  act(s, "qing", { point: A }); act(s, "mei", { point: B });
  act(s, "qing", { give: true });
  const e = run(s, 2);
  assert.equal(e.talk.how, "yield");
  assert.equal(e.talk.by, "mei");
  assert.equal(e.choices.qing, B);
  assert.ok(e.talk.line && !/[{}]/.test(e.talk.line), e.talk.line);
  assert.equal(s.duet.talk.gave.qing, 1);
  const own = plain.options.find((o) => o.id === A).tags[0];
  if (own) assert.ok(s.persons.qing.tags[own] >= 1, "性子照自己头一回指的那项记");
}

// ---------- 3. 猜拳 ----------
{
  const beats = G("fistBeats");
  assert.deepEqual([beats("rock", "cut"), beats("cut", "wrap"), beats("wrap", "rock"), beats("cut", "rock"), beats("wrap", "wrap")], [1, 1, 1, -1, 0]);
  const fight = () => { const s = put(lifeAt(8), plain.id); act(s, "qing", { point: A }); act(s, "mei", { point: B }); act(s, "mei", { fist: true }); return s; };
  let s = fight();
  act(s, "qing", { hold: "rock" });
  assert.equal(view(s, "mei").fist.held, true, "知道 TA 攥好了");
  assert.ok(!JSON.stringify(view(s, "mei")).includes("rock"), "不知道攥的是什么");
  act(s, "mei", { hold: "cut" });
  run(s, 0.5);
  assert.ok(!JSON.stringify(view(s, "mei")).includes("rock"), "喊完那三声才亮");
  run(s, 0.8);
  assert.equal(view(s, "mei").fist.ta, "rock");
  assert.equal(view(s, "mei").fist.win, "qing");
  let e = run(s, 3);
  assert.equal(e.talk.how, "fist");
  assert.deepEqual([e.talk.by, e.choices.mei], ["qing", A], "谁赢听谁的");
  assert.deepEqual(J(e.talk.hands), { qing: "rock", mei: "cut" });
  assert.equal(s.duet.talk.fists, 1);
  // 一样：再来；连着三把，照先指的
  s = fight();
  for (let k = 0; k < 3; k++) { for (const r of ROLES) act(s, r, { hold: "wrap" }); e = run(s, 3.2); }
  assert.equal(e.talk.how, "tie");
  assert.equal(e.talk.rounds, 3);
  assert.deepEqual(J(s.duet.talk.hist.qing), ["wrap", "wrap", "wrap"]);
  // 算了，听你的
  s = fight();
  act(s, "qing", { give: true });
  assert.equal(run(s, 2).talk.by, "mei");
}
{
  // 耍赖：看见 TA 的再出；TA 只看见手慢了
  const slow = () => { const s = put(lifeAt(8), FIST.find((e) => e.stage === "childhood").id); act(s, "qing", { hold: "cut", sly: true }); act(s, "mei", { hold: "rock" }); run(s, 1.2); return s; };
  let s = slow();
  assert.equal(s.world.event.talk.fist.phase, "sly");
  assert.equal(view(s, "qing").fist.ta, "rock", "先看见 TA 的");
  assert.equal(view(s, "mei").fist.ta, null);
  assert.equal(view(s, "mei").fist.late, "ta", "只看见对方慢了");
  act(s, "qing", { hold: "wrap" });
  let e = run(s, 3);
  assert.equal(e.talk.by, "qing");
  assert.ok(e.text.includes(NAMES.mei) && !/[{}]/.test(e.text), e.text);
  assert.deepEqual(J(s.duet.talk.sly.qing), ["childhood"]);
  put(s, FIST.find((x) => x.stage === "childhood").id);
  act(s, "qing", { hold: "cut", sly: true });
  assert.equal(view(s, "qing").fist.armed, false, "一个年纪一回");
  // 喊住了
  s = slow();
  act(s, "mei", { cry: true });
  e = run(s, 3);
  assert.equal(e.talk.by, "mei");
  assert.equal(s.duet.talk.caught.qing, 1);
  assert.ok(e.talk.line.includes("赖皮"));
  assert.ok(s.memories.some((m) => m.title === C.duet.talk.memory));
  // 喊冤了
  s = put(lifeAt(8), FIST[0].id);
  act(s, "qing", { hold: "cut" }); act(s, "mei", { hold: "rock" });
  act(s, "qing", { cry: true });
  assert.equal(s.world.event.talk.fist.cry, undefined, "还没亮，没什么可喊的");
  run(s, 1.2);
  act(s, "mei", { cry: true });
  assert.equal(run(s, 3).talk.by, "qing", "喊冤了算自己输");
  // 偷看了还让
  s = slow();
  act(s, "qing", { hold: "cut" });
  e = run(s, 3);
  assert.deepEqual([e.talk.by, s.duet.talk.soft.qing], ["mei", 1]);
  // 出过几把以后说得出 TA 爱出什么
  s.duet.talk.hist.mei = ["rock", "rock", "rock", "cut", "wrap"];
  put(s, FIST[1].id);
  assert.deepEqual(view(s, "qing").fist.book.fav, { hand: "rock", n: 3 });
}

// ---------- 3½. 一辈子的拳，老了有个说法 ----------
{
  const id = FIST.find((e) => e.stage === "old").id, s = lifeAt(70), hand = "rock";
  const say = (r) => { const v = G("dramaAfter")(s, C, { turn: s.turn, kind: "mirror", events: { qing: id, mei: id }, choices: { qing: "stay", mei: "go" } }); return v && v[r] ? J(v[r]).map((l) => l.t) : null; };
  assert.equal(say("qing"), null, "没猜过几回，不说");
  G("talkBook")(s, (a) => { a.fists = 9; a.win = { qing: 6, mei: 3 }; a.hist.qing = [...Array(6).fill(hand), "cut", "wrap"]; });
  assert.ok(say("mei")[0].includes("锤") && say("mei")[0].endsWith("你说。"), "输得多的那个说破：" + say("mei"));
  assert.ok(say("qing")[0].includes("锤") && say("qing")[1].endsWith("你说。"), "两块屏幕上说的是同一段：" + say("qing"));
  G("talkBook")(s, (a) => { a.win = { qing: 5, mei: 4 }; });
  assert.equal(say("qing"), null, "差不多的，不说谁让着谁");
  G("talkBook")(s, (a) => { a.win = { qing: 6, mei: 3 }; a.hist.qing = ["rock", "rock", "rock", "wrap", "wrap", "wrap", "cut", "cut"]; });
  assert.equal(say("qing"), null, "说不准爱出什么的，不说");

  // 剩一个人：那三样真玩过的才想得起来
  const lone = (flags) => { const x = lifeAt(76); x.persons.mei.alive = false; x.persons.qing.flags.push(...flags); return ["o_alone_fist", "o_alone_half", "o_alone_tandem"].filter((k) => G("lifeEligible")(evOf(k), G("lifeTimeAt")(x.turn), x.persons.qing.flags, {}, { bond: x.bond, alone: true })); };
  assert.deepEqual(lone([]), []);
  assert.deepEqual(lone(["p_fist"]), ["o_alone_fist"]);
  assert.deepEqual(lone(["p_half", "p_tandem"]), ["o_alone_half", "o_alone_tandem"]);
  // 标记是真玩出来的：猜到第三回才有
  const p = lifeAt(8);
  for (let i = 0; i < 3; i++) {
    assert.ok(!p.persons.qing.flags.includes("p_fist"), `才 ${i} 回`);
    put(p, FIST[i].id); act(p, "qing", { hold: "rock" }); act(p, "mei", { hold: "cut" }); run(p, 5);
  }
  assert.ok(ROLES.every((r) => p.persons[r].flags.includes("p_fist")));
}

// ---------- 4. 一人半句 ----------
{
  const h = HALF[0], s = put(lifeAt(8), h.id), t = s.world.event.talk, w = h.ways[t.way];
  const q = view(s, "qing"), m = view(s, "mei");
  assert.deepEqual([q.mine, m.mine].sort(), w.halves.map((x) => x.text).sort(), "一人一半");
  assert.equal(q.ta, null);
  act(s, "mei", { say: true });
  assert.equal(view(s, "qing").ta, m.mine, "念了才给");
  act(s, "qing", { point: w.key });
  assert.equal(view(s, "mei").chosen, true);
  assert.ok(!JSON.stringify(view(s, "mei")).includes(`"${w.key}"`), "选了什么，选完才亮");
  const e = act(s, "mei", { point: w.key }).entry;
  assert.deepEqual([e.talk.how, e.resonance, e.text], ["found", true, w.text]);
  assert.equal(G("lifeStats")(s).hits, 1, "对上了算默契");
  const miss = h.options.find((o) => o.id !== w.key).id;
  const go = (a, b) => { const x = put(lifeAt(8), h.id); act(x, "qing", { point: a }); return act(x, "mei", { point: b }).entry; };
  assert.equal(go(miss, miss).text, h.wrong);
  assert.equal(go(miss, w.key).text, h.dissonance.text);
  const other = lifeAt(9); put(other, h.id);
  const seen = new Set(); for (let k = 0; k < 4; k++) { const x = lifeAt(8, 11 + k); put(x, h.id); seen.add(x.world.event.talk.way + x.world.event.talk.lead); }
  assert.equal(seen.size, 4, "两问、谁拿头半句，轮着来");
}

// ---------- 5. 影子、旧路 ----------
{
  const alone = { qing: true, mei: false };
  let s = put(lifeAt(8), plain.id);
  act(s, "qing", { point: B });
  assert.deepEqual(J(G("waitEvent")(s, C, alone, {}, null)).roles, ["mei"]);
  G("worldChoose")(s, C, "mei", G("lifeShadowChoose")(s, C, "mei", plain.id), true);
  let e = run(s, 2, alone);
  assert.equal(e.choices.mei, B, "影子跟着在场的那个");
  assert.equal(e.talk.how, "alone");
  assert.deepEqual(J(e.shadow), ["mei"]);
  assert.equal(s.duet.owed.mei.length, 0, "不欠回话");
  s = put(lifeAt(8), FIST[0].id);
  act(s, "qing", { hold: "rock" });
  let k = 0; e = null; while (!e && k++ < 6) { act(s, "qing", { hold: "rock" }); e = run(s, 6, alone); }
  assert.ok(e, "一个人在也猜得完");
  s = put(lifeAt(8), HALF[0].id);
  run(s, 4, alone);
  assert.ok(view(s, "qing").ta, "TA 不在，那半句自己亮在这边");
  // 两边都不动了：后点的跟着先点的
  s = put(lifeAt(8), plain.id);
  act(s, "qing", { point: A }); run(s, 1); act(s, "mei", { point: B });
  e = run(s, 70);
  assert.equal(e.choices.mei, A);
  // 没开（旧安装包）：照旧各选各的
  s = put(lifeAt(8), plain.id, false);
  G("worldChoose")(s, C, "qing", A, false);
  e = G("worldChoose")(s, C, "mei", B, false).entry;
  assert.equal(e.talk, undefined);
  assert.equal(e.text, plain.dissonance.text);
  s = put(lifeAt(8), FIST[0].id, false);
  G("worldChoose")(s, C, "qing", "go", false);
  e = G("worldChoose")(s, C, "mei", "stay", false).entry;
  assert.equal(e.talk.by, "mei");
  // 开了以后拿 CHOOSE 来的，当成指了一项
  s = put(lifeAt(8), plain.id);
  G("worldChoose")(s, C, "qing", A, false); G("worldChoose")(s, C, "mei", A, false);
  assert.ok(run(s, 2));
  for (const ev of [plain, HALF[0], FIST[0]]) for (let i = 0; i < 20; i++) { const x = lifeAt(8, i + 1); x.world.event = { eventId: ev.id, kind: "mirror", roles: ROLES.slice(), choices: {}, shadow: [] }; assert.ok(G("talkDice")(x, C).text); }
}

// ---------- 6. 都走得了的才能指 ----------
{
  const paid = AGREE.find((e) => e.options.some((o) => o.cost) && e.stage !== "childhood");
  const s = put(lifeAt((paid.requires.minAge || 14) + 1), paid.id), dear = paid.options.find((o) => o.cost).id;
  s.persons.qing.money = 9999; s.persons.mei.money = 0;
  assert.ok(view(s, "qing").no.includes(dear));
  assert.ok(act(s, "qing", { point: dear }).error, "TA 付不起，你也指不了");
}

// ---------- 7. 排日子 ----------
{
  const met = { half: 0, fist: 0, tandem: 0 }; let lives = 0;
  for (let seed = 1; seed <= 12; seed++) {
    const s = G("lifeCreate")(seed, C, undefined, "c92"), got = {};
    for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
    lives++;
    for (let turn = 1; turn < 90 && s.persons.qing.alive && s.persons.mei.alive; turn++) {
      s.turn = turn;
      if (G("lifeTimeAt")(turn).age > 75) break;
      G("worldStartDay")(s, C);
      const w = s.world, side = w.fate.side, m = w.fate.mirror && evOf(w.fate.mirror);
      // 那天排的都演过了：主线、双人戏没演过会一直占着，一二三就轮不上
      for (const id of [side, w.fate.mirror]) if (id) s.log.push({ turn, age: 0, label: "", kind: "mirror", events: { qing: id, mei: id }, choices: { qing: "go", mei: "go" }, shadow: [], resonance: true, text: "" });
      for (const id of [side, m && m.tandem ? m.id : null]) if (id) {
        const e = evOf(id), k = e.talk || "tandem", key = e.stage + k;
        got[key] = (got[key] || 0) + 1; met[k]++;
        assert.ok(got[key] <= G("TALK_QUOTA")[e.stage][k] + (k === "tandem" && e.stage === "old" ? 9 : 0), `${key} 排多了`); // 老年不保底，随机碰
      }
      if (side) assert.ok(["half", "fist"].includes(evOf(side).talk));
      assert.ok(!w.fate.mirror || !["half", "fist"].includes(evOf(w.fate.mirror).talk), "一人半句、猜拳定不抢命运那一格");
    }
  }
  assert.ok(met.half / lives >= 7 && met.fist / lives >= 6 && met.tandem / lives >= 3, `一世排上 一人半句 ${met.half / lives}、猜拳 ${met.fist / lives}、一二三 ${met.tandem / lives}`);
  // 碰在一处、都闲着才来
  const s = lifeAt(9), w = s.world;
  w.fate = { mirror: null, qing: null, mei: null, side: FIST[0].id };
  w.slot = 2; w.minute = G("SLOTS")[2][0];
  Object.assign(w.actors.mei, { x: w.actors.qing.x + 40, y: w.actors.qing.y });
  assert.equal(G("talkNow")(s, C, both).eventId, FIST[0].id);
  assert.equal(G("talkNow")(s, C, { qing: true, mei: false }), null, "TA 不在，改天");
  w.actors.mei.action = "rest";
  assert.equal(G("talkNow")(s, C, both), null, "TA 手上有事");
}

// ---------- 8. 房间 ----------
const presence = (userId) => ({ userId, sessionId: `s-${userId}` });
function open(solo) {
  const env = fakeNakama();
  let id;
  if (solo) id = env.rpc("rpcLifelineCreate", "u-qing", { name: "阿蘅", solo: true }).lifelineId;
  else {
    const d = env.rpc("rpcLifelineCreate", "u-qing", { name: "阿蘅", role: "qing" });
    env.rpc("rpcLifelineJoin", "u-mei", { code: d.code, name: "小满" });
    id = d.lifelineId;
  }
  logger.lines.length = 0;
  return room(env.nk, env.rpc("rpcLifelineOpen", "u-qing", { lifelineId: id }).matchId);
}
{
  const R = open(false);
  const qing = presence("u-qing"), mei = presence("u-mei");
  R.join([qing, mei]);
  R.loop([R.msg(qing, OP.ROLL, { confirm: true }), R.msg(mei, OP.ROLL, { confirm: true })]);
  const quiet = () => assert.equal((logger.lines || []).filter((x) => /error/i.test(JSON.stringify(x))).length, 0, "房间里没有抛过错：" + JSON.stringify(logger.lines).slice(0, 400));
  const start = (id) => { const w = R.life().world; w.event = null; delete w.breath; w.fate = { mirror: null, qing: null, mei: null, side: id }; w.done = w.done.filter((x) => x !== id); R.life().turn = turnAtAge(8); w.slot = 2; w.minute = G("SLOTS")[2][0]; for (const r of ROLES) Object.assign(w.actors[r], { action: null, spot: null, until: null, asleep: false }); w.ready = {}; w.playing = false; w.actors.mei.x = w.actors.qing.x + 40; w.actors.mei.y = w.actors.qing.y; R.life().log = []; for (let i = 0; i < 5 && !(R.life().world.event); i++) R.loop([]); assert.equal(R.life().world.event?.eventId, id); };
  R.loop([R.msg(qing, OP.TALK, { ready: true })]);
  start(FIST[0].id);
  assert.equal(R.life().world.event.talk, undefined, "有一边的安装包不认得，不开");
  R.loop([R.msg(mei, OP.TALK, { ready: true })]);
  start(FIST[1].id);
  const last = (p) => R.to(p, OP.TALK).at(-1)?.data;
  assert.equal(last(qing).kind, "fist");
  const ev = R.to(qing, OP.EVENT).at(-1).data.event;
  assert.deepEqual(ev.talk, { kind: "fist" }, "EVENT 上只说开了");
  R.loop([R.msg(qing, OP.TALK, { hold: "rock" })]);
  assert.equal(last(mei).fist.held, true);
  R.loop([R.msg(mei, OP.TALK, { hold: "cut" })]);
  for (let i = 0; i < 8; i++) R.loop([]);
  const hush = JSON.stringify([R.to(mei, OP.TALK), R.to(mei, OP.WORLD), R.to(mei, OP.EVENT), R.to(mei, OP.SNAPSHOT)].map((x) => x.map((y) => y.data)));
  assert.ok(!hush.includes('"rock"'), "亮之前，发给小满的哪一条里都没有阿蘅的手");
  for (let i = 0; i < 40; i++) R.loop([]);
  const done = R.to(mei, OP.LOG).at(-1).data.entries[0];
  assert.equal(done.talk.by, "qing");
  // 商量着：断线重连，整份再给一回
  start(HALF[0].id);
  assert.ok(last(qing).mine);
  R.leave([mei]); R.join([mei]);
  R.loop([R.msg(mei, OP.TALK, { ready: true })]);
  assert.equal(last(mei).event, HALF[0].id);
  // 走不了的那项：摆卡的时候就说；手快点了的，把真的那份再给他（不然两个人都点了它，就都以为在等对方）
  const key = C.events.concat(C.story?.events || []).find((e) => e.id === "s2_road_apart") || G("lifeFindEvent")(C, "s2_road_apart");
  assert.equal(key.talk, "agree");
  const w = R.life().world;
  w.event = { eventId: key.id, kind: "mirror", roles: ROLES.slice(), choices: {}, shadow: [] };
  for (const r of ROLES) R.life().persons[r].flags = R.life().persons[r].flags.filter((f) => f !== "fam_poor");
  G("talkOpen")(R.life(), C, w.event);
  R.loop([]);
  assert.deepEqual(J(G("eventView")(R.life(), w.event).talk), { kind: "agree", no: ["key"] });
  const told = R.to(qing, OP.TALK).length;
  R.loop([R.msg(qing, OP.TALK, { point: "key" })]);
  assert.equal(R.to(qing, OP.TALK).length, told + 1, "没算数，真的那份再给一回");
  assert.equal(last(qing).point.qing, null);
  R.loop([R.msg(mei, OP.TALK, { point: { toString: () => "x" } }), R.msg(mei, OP.TALK, { hold: 3 }), R.msg(qing, OP.TALK, {})]);
  quiet();
}
{
  // 电脑对门：三种都过得完
  const R = open(true);
  const qing = presence("u-qing");
  R.join([qing]);
  R.loop([R.msg(qing, OP.ROLL, { confirm: true })]);
  for (let i = 0; i < 300 && R.life().phase !== "life"; i++) R.loop([]);
  R.loop([R.msg(qing, OP.TALK, { ready: true })]);
  const hows = {};
  for (let n = 0; n < 60; n++) {
    const ev = [plain, HALF[n % HALF.length], FIST[n % FIST.length]][n % 3];
    const life = R.life(), w = life.world;
    w.event = { eventId: ev.id, kind: "mirror", roles: ROLES.slice(), choices: {}, shadow: [] };
    G("talkOpen")(life, C, w.event);
    if (n % 2) life.turn = turnAtAge(8 + (n % 6)); // 换一天，电脑才当是新的一件
    else life.turn = turnAtAge(9 + (n % 5));
    const before = life.log.length; let i = 0;
    for (; i < 900 && R.life().log.length === before; i++) {
      const t = R.life().world.event?.talk; if (!t) break;
      const msg = [];
      if (i === 20 && t.kind === "agree") msg.push({ point: A });
      if (i === 20 && t.kind === "half") msg.push({ say: true });
      if (i > 60 && t.kind === "half" && !t.point.qing) msg.push({ point: ev.ways[t.way].key });
      if (t.fist && t.fist.phase === "hold" && !t.fist.hands.qing && i % 12 === 0) msg.push({ hold: ["rock", "cut", "wrap"][n % 3], sly: true });
      if (i === 200 && t.kind === "agree" && !t.fist && t.point.mei !== t.point.qing) msg.push({ fist: true });
      R.loop(msg.map((b) => R.msg(qing, OP.TALK, b)));
    }
    const e = R.life().log.slice(before).find((x) => x.talk);
    assert.ok(e, `${ev.id} 卡住了：${JSON.stringify(R.life().world.event)}`);
    hows[ev.talk + ":" + e.talk.how] = (hows[ev.talk + ":" + e.talk.how] || 0) + 1;
  }
  assert.ok(Object.keys(hows).length >= 4, JSON.stringify(hows));
  assert.equal((logger.lines || []).filter((x) => /error|pal /i.test(JSON.stringify(x))).length, 0, JSON.stringify(logger.lines).slice(0, 400));
  console.log("  电脑对门怎么收场：" + JSON.stringify(hows));
}

// ---------- 9. 存档 ----------
{
  const s = put(lifeAt(8), plain.id);
  act(s, "qing", { point: A }); act(s, "mei", { point: B }); act(s, "mei", { fist: true }); act(s, "mei", { hold: "cut" });
  assert.deepEqual(J(JSON.parse(JSON.stringify(s))), J(s), "全在存档里");
  s.world.event.talk.point.qing = "gone_option";
  s.world.fate.side = "gone_event";
  const notes = G("lifeRepair")(s, C);
  assert.ok(notes.some((n) => n.includes("重新摆")) && notes.some((n) => n.includes("fate.side")), notes.join());
  assert.deepEqual(J(s.world.event.talk.point), {});
  assert.equal(s.world.fate.side, undefined);
  if (s.duet) delete s.duet.talk;
  assert.deepEqual(J(G("talkEpitaph")(s, C)), []);
  G("talkBook")(s, (a) => { a.fists = 31; a.win = { qing: 14, mei: 17 }; a.gave = { qing: 9, mei: 14 }; a.sly.mei = ["childhood", "teen"]; a.caught.mei = 1; });
  const say = G("talkEpitaph")(s, C);
  assert.equal(say.length, 3);
  assert.ok(!/[{}]/.test(say.join("")), say.join("/"));
  console.log("  结局念叨：" + say.join(" / "));
}
console.log("✓ 商量着来：指、让、猜拳、耍赖、一人半句、影子、旧安装包、排日子、房间、电脑对门、存档");
