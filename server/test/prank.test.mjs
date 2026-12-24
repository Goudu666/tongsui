// 使坏：背后贴条、互相起外号（server/src/back.ts、nick.ts、room_prank.ts，docs/PRANK.md）
import assert from "node:assert/strict";
import { G, C, J, NAMES, logger, fakeNakama, room } from "./harness.mjs";

const OP = G("OP");
const B = C.prank.back, N = C.prank.nick;
const ROLES = ["qing", "mei"];
const other = (r) => (r === "qing" ? "mei" : "qing");
/** 一张认得出来的画：正好这一串，别处不会碰巧有 */
const INK = ["q7s7s8t8t9u9u", "q1a2b3c4d5e6f"];
const born = (s) => { for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES); for (const r of ROLES) if (!s.persons[r].flags.includes("p_known")) s.persons[r].flags.push("p_known"); return s; };
const life = (seed = 5) => born(G("lifeCreate")(seed, C, undefined, "c92"));
const toAge = (s, age) => { while (G("lifeAgeAt")(s.turn) < age) s.turn++; G("worldStartDay")(s, C); s.world.fate = { mirror: null, qing: null, mei: null }; s.world.event = null; return s; };
/** 两个人挨着站 */
const near = (s, gap = 80) => { const w = s.world; w.actors.mei.y = w.actors.qing.y; w.actors.mei.x = w.actors.qing.x + gap; w.event = null; for (const r of ROLES) w.actors[r].asleep = false; };
const back = (name, ...a) => G(name)(...a);

// ---------- 什么时候使得了坏 ----------
{
  const s = toAge(life(), 4);
  near(s);
  assert.match(back("backStick", s, C, "qing", INK), /再大一点/);
  toAge(s, B.from);
  near(s, B.reach + 40);
  assert.match(back("backStick", s, C, "qing", INK), /够不着/);
  near(s);
  assert.match(back("backStick", s, C, "qing", []), /什么都没有/);
  assert.match(back("backStick", s, C, "qing", ["q", "zz", 5, null]), /什么都没有/);
  s.world.actors.mei.asleep = true;
  assert.match(back("backStick", s, C, "qing", INK), /睡下/);
  near(s);
  s.persons.mei.flags.push("p_estranged");
  assert.match(back("backStick", s, C, "qing", INK), /别扭/);
  s.persons.mei.flags.push("p_reunited");
  // TA 正忙着的时候正好下手
  s.world.playing = true;
  s.world.actors.mei.action = "homework";
  assert.equal(back("backStick", s, C, "qing", INK), null);
  assert.match(back("backStick", s, C, "qing", INK), /还没揭/);
  assert.equal(s.log.filter((e) => e.kind === "back").length, 0, "贴的时候长卷上一个字也没有");
  assert.deepEqual(J(back("backView", s, C, "qing")).on.ink, INK);
  assert.equal(back("backView", s, C, "mei").on, null);
}

// ---------- 画：谁贴的就是谁的颜色，太长的截断，纸外头的拉回来 ----------
{
  const ink = J(G("backInk")(["q" + "7s7s".repeat(900), INK[0]], "mei", B.points));
  assert.equal(ink.length, 1);
  assert.equal(ink[0][0], "m");
  assert.equal((ink[0].length - 1) / 4, B.points);
  assert.deepEqual(J(G("backInk")(["qzzzz", "q!!!!"], "qing", 10)), ["qrshs"], "落在纸边上");
}

// ---------- 摸着了：写进长卷，两个人都乐，还一张 ----------
{
  const s = toAge(life(), 8);
  near(s);
  back("backStick", s, C, "qing", INK);
  assert.equal(back("backFeel", s, C, "qing"), null, "贴的人自己背上没有");
  s.persons.qing.needs.mood = s.persons.mei.needs.mood = 50;
  const e = back("backFeel", s, C, "mei");
  assert.deepEqual([e.kind, e.back.by, e.back.who, e.back.how, J(e.back.ink)], ["back", "qing", "mei", "felt", INK]);
  assert.ok(!/[{}]/.test(e.text) && e.text.includes(NAMES.mei));
  assert.deepEqual(ROLES.map((r) => s.persons[r].needs.mood), [50 + B.mood, 50 + B.mood]);
  assert.equal(back("backFeel", s, C, "mei"), null, "揭了就没了");
  assert.match(back("backStick", s, C, "qing", INK), /提防/, "刚使过坏");
  assert.ok(back("backView", s, C, "mei").free);
  assert.equal(back("backStick", s, C, "mei", INK), null, "还一张");
  const r = back("backFeel", s, C, "qing");
  assert.ok(r.back.rev);
  assert.ok(!back("backView", s, C, "qing").free, "还的那张不再换一张，不然没完");
  toAge(s, 8 + B.gap);
  near(s);
  assert.equal(back("backStick", s, C, "qing", INK), null, "隔几岁又能使坏了");
}

// ---------- 夜里才看见；饭盒中午就翻着；人不在线就一直带着 ----------
{
  const s = toAge(life(), 10);
  near(s);
  back("backStick", s, C, "mei", INK);
  back("backHold", s, "qing", true);
  let out = [];
  back("backNight", s, C, out);
  assert.equal(out.length, 0, "TA 不在线，纸还在背上");
  back("backHold", s, "qing", false);
  assert.equal(J(s.back.on.qing).hold, undefined);
  const all = G("lifeEndDay")(s, C);
  const e = all.find((x) => x.kind === "back");
  assert.deepEqual([e.back.how, e.back.who, s.log.filter((x) => x.kind === "back").length], ["day", "qing", 1]);

  const lunch = toAge(life(), 50);
  near(lunch);
  lunch.world.minute = 500;
  back("backStick", lunch, C, "qing", INK);
  assert.equal(back("backNoon", lunch, C).length, 0);
  lunch.world.minute = 725;
  assert.deepEqual(J(back("backNoon", lunch, C)).map((x) => [x.back.how, x.back.place]), [["noon", "lunch"]]);
}

// ---------- 药盒最底下一格：隔几天才翻着，那会儿放的人可能已经不在了；自己先走了的，收在长卷里 ----------
{
  const s = toAge(life(), 70);
  near(s);
  back("backStick", s, C, "qing", INK);
  let out = [];
  back("backNight", s, C, out);
  assert.equal(out.length, 0, "头一天翻不到底下那一格");
  s.persons.qing.alive = false;
  s.turn += 2;
  back("backNight", s, C, out);
  assert.equal(out[0].back.how, "gone");
  assert.ok(out[0].text.includes("还在"));
  assert.ok(!back("backView", s, C, "mei").free, "人不在了，没处还");

  const t = toAge(life(), 70);
  near(t);
  back("backStick", t, C, "qing", INK);
  t.persons.mei.alive = false;
  out = [];
  back("backNight", t, C, out);
  assert.equal(out.length, 0, "没看着的，不当场说");
  back("backLast", t, C, out);
  assert.deepEqual([out.length, out[0].back.how, t.log.at(-1).kind], [1, "lost", "back"]);
}

// ---------- 起外号 ----------
{
  const s = toAge(life(), N.ages[0] - 1);
  assert.equal(G("nickAsk")(s, C, "qing"), null);
  toAge(s, N.ages[0]);
  const give = (r, n) => G("nickGive")(s, C, r, n), ans = (r, y) => G("nickAnswer")(s, r, y), ask = (r) => G("nickAsk")(s, C, r);
  assert.deepEqual(ROLES.map(ask), ["new", "new"]);
  assert.match(give("qing", " \n ").error, /还没起/);
  assert.match(give("qing", NAMES.mei).error, /名字/);
  give("qing", "慢半拍慢半拍");
  assert.deepEqual(J(G("nickView")(s, C, "mei")).theirs, { n: "慢半拍慢", st: "ask" }, "截到四个字，TA 当场看得见");
  assert.equal(G("nickName")(s, "mei"), "", "没点头，还不算");
  ans("mei", false);
  assert.equal(ask("qing"), "redo");
  assert.match(give("qing", "慢半拍慢").error, /不许/);
  const e = give("qing", "👾门牙").entry;
  assert.deepEqual([e.kind, e.nick.who, e.nick.n, G("nickName")(s, "mei")], ["nick", "mei", "👾门牙", "👾门牙"], "第二个说什么也得认");
  assert.match(ans("mei", false).error, /没有外号/);
  give("mei", "大个儿");
  assert.equal(ans("qing", true).entry.nick.n, "大个儿");
  assert.deepEqual(ROLES.map(ask), [null, null]);
  // 二十六岁再问一回
  toAge(s, N.ages[1]);
  assert.deepEqual(ROLES.map(ask), ["still", "still"]);
  give("qing", null);
  assert.equal(G("nickName")(s, "mei"), "👾门牙", "还这么叫");
  give("mei", "三分钟");
  assert.equal(G("nickName")(s, "qing"), "大个儿", "新的没点头，叫的还是从前那个");
  const c = ans("qing", true).entry;
  assert.deepEqual([c.nick.was, G("nickName")(s, "qing")], ["大个儿", "三分钟"]);
  assert.match(c.text, /大个儿.*三分钟/);
  // 戏里头喊的是它；没起过的那句不说
  assert.equal(G("dramaFill")(s, C, "「{ta.nick}，走了。」", "qing", 0), "「👾门牙，走了。」");
  assert.equal(G("dramaFill")(s, C, "「{me.nick}，走了。」", "qing", 0), "「三分钟，走了。」");
  assert.equal(G("dramaFill")(life(), C, "「{me.nick}，走了。」", "qing", 0), null);
  assert.deepEqual(J(G("nickKeep")(s)), { mei: "👾门牙", qing: "三分钟" });
  assert.deepEqual(J(s), JSON.parse(JSON.stringify(J(s))));
}
// 先不起的，这一岁不再问，十二岁、十八岁、二十六岁各再问一回；顶回来也不换了的，就没有。起了的，那两回不打扰
{
  const s = toAge(life(), 7);
  G("nickGive")(s, C, "qing", null);
  assert.deepEqual([G("nickAsk")(s, C, "qing"), G("nickName")(s, "mei"), G("nickView")(s, C, "mei").theirs], [null, "", null]);
  G("nickGive")(s, C, "mei", "门牙");
  G("nickAnswer")(s, "qing", false);
  G("nickGive")(s, C, "mei", null);
  assert.equal(G("nickName")(s, "qing"), "");
  const asks = () => ROLES.map((r) => G("nickAsk")(s, C, r));
  assert.deepEqual(asks(), [null, null]);
  toAge(s, N.late[0]);
  assert.deepEqual(asks(), ["new", "new"]);
  G("nickGive")(s, C, "qing", "糖罐儿");
  G("nickAnswer")(s, "mei", true);
  G("nickGive")(s, C, "mei", null);
  assert.deepEqual(asks(), [null, null]);
  toAge(s, N.late[1]);
  assert.deepEqual(asks(), [null, "new"]);
  toAge(s, N.ages[1]);
  assert.deepEqual(asks(), ["still", "new"]);
}

// ---------- 房间：背着纸的那个人，发给 TA 的每个字节里都找不着 ----------
const open = (solo) => {
  const env = fakeNakama();
  const qing = { userId: "user-a", sessionId: "sa" }, mei = { userId: "user-b", sessionId: "sb" };
  const made = env.rpc("rpcLifelineCreate", qing.userId, solo ? { name: "小满", solo: true, palName: "阿蘅" } : { name: "小满" });
  if (!solo) env.rpc("rpcLifelineJoin", mei.userId, { code: made.code, name: "阿蘅" });
  const R = room(env.nk, env.rpc("rpcLifelineOpen", qing.userId, { lifelineId: made.lifelineId }).matchId);
  R.join(solo ? [qing] : [qing, mei]);
  R.loop([R.msg(qing, OP.ROLL, { confirm: true })].concat(solo ? [] : [R.msg(mei, OP.ROLL, { confirm: true })]));
  for (let i = 0; i < 300 && R.life().phase !== "life"; i++) R.loop();
  for (const r of ROLES) if (!R.life().persons[r].flags.includes("p_known")) R.life().persons[r].flags.push("p_known");
  return { env, R, qing, mei, id: made.lifelineId };
};
{
  const { env, R, qing, mei, id } = open(false);
  R.life().log = [];
  toAge(R.life(), 9);
  R.loop();
  near(R.life());
  const from = R.sent.length;
  R.loop([R.msg(qing, OP.BACK, { ink: INK })]);
  assert.ok(R.life().back.on.mei, "贴上了");
  assert.deepEqual(J(env.record(id).life.back.on.mei.ink), INK, "真人画的当场存");
  for (let i = 0; i < 40; i++) { R.life().world.event = null; R.loop(); }
  R.join([mei]); // TA 断线重连，拿一份新的快照
  R.loop();
  const told = R.sent.slice(from).filter((x) => x.to === null || x.to.includes(mei.sessionId));
  const text = JSON.stringify(told);
  assert.ok(told.some((x) => x.op === OP.SNAPSHOT) && told.some((x) => x.op === OP.WORLD));
  for (const s of INK) assert.ok(!text.includes(s.slice(1)), "画的东西漏出去了");
  for (const m of told.filter((x) => x.op === OP.BACK)) assert.ok(m.data.say !== undefined || m.data.view.on === null, "说漏了：" + JSON.stringify(m.data));
  assert.equal(told.find((x) => x.op === OP.SNAPSHOT).data.life.back, undefined);
  assert.ok(!told.some((x) => x.op === OP.LOG && x.data.entries.some((e) => e.kind === "back")));
  assert.deepEqual(R.to(qing, OP.BACK).at(-1).data.view?.on?.ink ?? INK, INK);
  // 摸着了，两边一起看见
  R.life().world.event = null;
  R.loop([R.msg(mei, OP.BACK, { feel: true })]);
  for (const p of [qing, mei]) assert.ok(R.to(p, OP.LOG).some((m) => m.data.entries.some((e) => e.kind === "back" && e.back.how === "felt")));
  // 没有的时候摸：什么也没有，这一段里再摸也不算
  R.loop([R.msg(mei, OP.BACK, { feel: true })]);
  assert.deepEqual(R.to(mei, OP.BACK).at(-1).data, { none: true, again: false });
  near(R.life());
  delete R.life().back.last;
  R.loop([R.msg(qing, OP.BACK, { ink: INK })]);
  R.loop([R.msg(mei, OP.BACK, { feel: true })]);
  assert.deepEqual(R.to(mei, OP.BACK).at(-1).data, { none: true, again: true }, "这一段摸过了，挨着又贴上的摸不着");
  // 够不着的告诉一声为什么
  R.loop([R.msg(qing, OP.BACK, { ink: INK })]);
  assert.match(R.to(qing, OP.BACK).at(-1).data.no, /还没揭/);
}

// ---------- 一个人过：电脑会顶嘴、会使坏、背着纸自己会摸着 ----------
{
  let tease = 0, felt = 0, veto = 0;
  for (let n = 0; n < 6; n++) {
    const { R, qing } = open(true);
    const s = () => R.life();
    s().seed = 100 + n * 77;
    toAge(s(), 6 + n);
    const you = () => { const w = s().world; near(s()); w.playing = true; w.minute = 600; };
    R.loop();
    assert.equal(R.to(qing, OP.NICK).at(-1).data.view.ask, "new");
    R.loop([R.msg(qing, OP.NICK, { n: "门牙" })]);
    for (let i = 0; i < 400; i++) { you(); R.loop(); const v = R.to(qing, OP.NICK).at(-1).data.view; if (v.ask === "redo") { veto++; R.loop([R.msg(qing, OP.NICK, { n: "糖罐儿" })]); } if (v.answer) R.loop([R.msg(qing, OP.NICK, { yes: true })]); }
    assert.ok(G("nickName")(s(), "mei"), "TA 认了一个");
    assert.ok(G("nickName")(s(), "qing"), "TA 也给我起了一个");
    you();
    delete s().back;
    R.loop([R.msg(qing, OP.BACK, { ink: INK })]);
    assert.ok(s().back?.on?.mei);
    for (let i = 0; i < 900 && s().back.on.mei; i++) { you(); R.loop(); }
    if (!s().back.on.mei) felt++;
    if (s().back.free?.mei) { for (let i = 0; i < 60 && !s().back.on.qing; i++) { you(); R.loop(); } assert.ok(s().back.on.qing, "还我一张"); tease++; }
  }
  assert.ok(felt > 0 && felt < 6, `有时候自己摸着，有时候到夜里：${felt}`);
  assert.ok(tease > 0 && veto > 0);
}
assert.deepEqual(logger.lines.filter((l) => l[0] === "error"), []);

console.log("prank.test ✓");
