// 封着的一行字（docs/SEALED.md）：小时候两个人各写一行，封起来，老了才拆。
// 钉住：内容接得上 / 埋了盒子才摆纸、空盒子抱回家不摆 / 封上改不了 / 字怎么收拾 / 隔天、隔年再写、过了岁数空着 /
// 挖出来才能拆、只拆对方那张、都选埋回去就不拆 / 一个人先走：留下的拆、写给走了的那张等走完再拆 / 没拆的带进下一世挖出来 /
// 封着的字在哪儿都看不到：快照、每一条发出去的消息、RPC、通知、服务器日志 / 断线重连 / 对着纸的时候日子停着 /
// 电脑对门也写也拆 / 不写字的人生一步不差 / 存档往返和内容修复。
import assert from "node:assert/strict";
import { G, C, NAMES, J, fakeNakama, room, logger } from "./harness.mjs";

const ROLES = ["qing", "mei"];
const OP = G("OP");
const S = C.sealed;
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age === age) return t; return -1; };
const write = (s, r, k, text) => G("sealedWrite")(s, C, r, k, text);
const read = (s, r, k, n = 1) => G("sealedRead")(s, C, r, k, n);
const view = (s) => J(G("sealedView")(s, C));
const slip = (s, k, from, n = 1) => s.sealed.find((x) => x.k === k && x.from === from && x.n === n);

function lifeAt(age, seed = 11) {
  const s = G("lifeCreate")(seed, C, undefined, "c92");
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  s.turn = turnAtAge(age);
  G("worldStartDay")(s, C);
  return s;
}
/** 到 age 岁，当场过一件事。picks 是各人选的；一个人的事只写一个 */
function live(s, id, picks, age) {
  if (age) s.turn = turnAtAge(age);
  const ev = G("lifeFindEvent")(C, id);
  const roles = Object.keys(picks);
  s.world.event = { eventId: id, kind: ev.kind, roles, choices: { ...picks }, shadow: [] };
  return G("worldSettle")(s, C, s.world.event);
}
const both = (o) => ({ qing: o, mei: o });
const bury = (s, o = "marble") => live(s, "s2_capsule", both(o), 8);

// ---------- 0. 内容 ----------
{
  assert.ok(S.kinds.box.dig.includes("s7_dig") && S.kinds.box.dig.includes("s7_dig_alone") && S.kinds.box.dig.includes("s7_dig_cold"), "挖盒子的几种都算");
  assert.ok(S.kinds.note.dig.includes("s7_bench_note_alone"), "长椅的几种都算");
  // 主线里要求 p_capsule 的挖盒子那件都在里头，新添的变体也落不下
  for (const e of C.story.events) if (e.chapter === 7 && e.beat === 2 && (e.requires.flags || []).includes("p_capsule")) assert.ok(S.kinds.box.dig.includes(e.id), e.id);
}

// ---------- 1. 摆纸、写、封 ----------
{
  const s = lifeAt(8);
  bury(s, "keep");
  assert.equal(s.sealed, undefined, "空盒子抱回家：没有东西埋下去，不摆纸");
  bury(s);
  assert.equal(s.sealed.length, 2, "选弹球也一样，盒子埋下去就能写");
  assert.deepEqual(view(s).map((x) => [x.from, x.st, x.can]), [["qing", "open", true], ["mei", "open", true]]);
  const mood = s.persons.qing.needs.mood, close = s.bond.close;
  assert.equal(write(s, "qing", "box", "  你老了\n也得跟我玩\u200b  "), null);
  assert.equal(slip(s, "box", "qing").text, "你老了 也得跟我玩", "换行、看不见的字符收拾干净");
  assert.ok(s.persons.qing.flags.includes("p_sl_box") && !s.persons.mei.flags.includes("p_sl_box"), "标记只打在写的人身上");
  assert.deepEqual([s.persons.qing.needs.mood, s.bond.close], [mood, close], "写不长东西");
  assert.match(write(s, "qing", "box", "我改主意了"), /改不了/);
  assert.equal(slip(s, "box", "qing").text, "你老了 也得跟我玩");
  assert.ok(write(s, "mei", "box", "   \n"), "一个字没写不算");
  assert.ok(write(s, "mei", "note", "还没到夹纸条的时候"));
  bury(s);
  assert.equal(s.sealed.length, 2, "再埋一回也还是那两张");
  assert.ok(!JSON.stringify(view(s)).includes("跟我玩"));
  assert.ok(!JSON.stringify(s.log).includes("跟我玩") && !JSON.stringify(s.memories).includes("跟我玩"), "长卷里也没有");
}
{
  const clean = (t) => G("sealedClean")(t, 20);
  assert.equal(clean("一二三四五六七八九十一二三四五六七八九十多了"), "一二三四五六七八九十一二三四五六七八九十");
  assert.equal([...clean("🎈".repeat(30))].length, 20, "表情按一个字算，不劈成半个");
  assert.equal(clean("a\ud83d"), "a", "落单的半个字去掉");
  assert.equal(clean("\u202e倒着写"), "倒着写");
  for (const bad of [null, 3, {}, undefined, []]) assert.equal(clean(bad), "");
}

// ---------- 2. 隔天、隔年再写；过了岁数就空着封死 ----------
{
  const s = lifeAt(8);
  bury(s);
  write(s, "qing", "box", "等你写");
  s.turn = turnAtAge(11);
  assert.equal(view(s).find((x) => x.from === "mei").can, true, "十一岁还写得了");
  assert.equal(write(s, "mei", "box", "我来晚了"), null);
  assert.equal(slip(s, "box", "mei").wrote, 11);
  const t = lifeAt(8);
  bury(t);
  write(t, "qing", "box", "你没写");
  t.turn = turnAtAge(12);
  assert.deepEqual(view(t).map((x) => x.st), ["sealed", "sealed"], "过了岁数两张都是封着的，看不出谁空着");
  assert.ok(write(t, "mei", "box", "补一句"));
  live(t, "s7_dig", both("open"), 65);
  assert.equal(view(t).find((x) => x.from === "mei").text, undefined, "没拆也不说是白纸");
  assert.equal(read(t, "qing", "box").entry, undefined, "白纸：拆是拆了，长卷不记");
  assert.deepEqual(view(t).find((x) => x.from === "mei"), { k: "box", from: "mei", n: 1, at: 8, st: "read", past: false, text: "", wrote: 0, opened: 65 });
  assert.ok(read(t, "mei", "box").entry);
}

// ---------- 3. 挖和拆 ----------
{
  const s = lifeAt(8);
  bury(s);
  write(s, "qing", "box", "弹球是我拿的");
  write(s, "mei", "box", "我早就知道");
  assert.ok(read(s, "mei", "box").error, "没挖出来拆不了");
  live(s, "s7_dig", both("rebury"), 65);
  assert.ok(view(s).every((x) => x.st === "sealed"), "都说埋回去：不拆");
  live(s, "s7_dig", { qing: "rebury", mei: "rest" });
  assert.ok(view(s).every((x) => x.st === "dug" && x.text === undefined), "有一个想看就挖出来了；没拆还是看不到");
  assert.ok(read(s, "qing", "box", 2).error, "别的世没有");
  s.bond.close = 40; s.persons.qing.needs.mood = 50;
  const e = read(s, "qing", "box").entry;
  assert.equal(e.kind, "sealed");
  assert.deepEqual(J(e.sealed), { k: "box", from: "mei", text: "我早就知道", wrote: 8 });
  assert.equal(e.text, "8 岁那年，梅写的：「我早就知道」");
  assert.equal(s.persons.qing.needs.mood, 50 + S.mood);
  assert.ok(s.bond.close > 40);
  assert.ok(read(s, "qing", "box").error, "拆过了");
  assert.equal(view(s).find((x) => x.from === "qing").text, undefined, "青写的那张梅还没拆：青也看不到自己写了什么");
  read(s, "mei", "box");
  assert.equal(s.memories.filter((m) => m.eventId === "sealed_box").length, 1, "两张算一段回忆");
  assert.equal(G("sealedEndingText")(s), "");
  // 两张都没写：不摆出来让人白拆
  const t = lifeAt(8);
  bury(t);
  live(t, "s7_dig", both("open"), 65);
  assert.equal(view(t), null);
}

// ---------- 4. 一个人先走 ----------
{
  const s = lifeAt(12);
  s.turn = turnAtAge(14);
  live(s, "s3_note", both("read"), 14);
  assert.equal(s.sealed.length, 2);
  write(s, "qing", "note", "上课我看的不是黑板");
  write(s, "mei", "note", "我怕毕业");
  s.turn = turnAtAge(65);
  s.persons.mei.alive = false; s.persons.mei.diedAtAge = 63;
  live(s, "s7_bench_note_alone", { qing: "fold" });
  assert.ok(read(s, "mei", "note").error, "走了的人这会儿拆不了");
  const close = s.bond.close;
  assert.equal(read(s, "qing", "note").entry.sealed.text, "我怕毕业");
  assert.equal(s.bond.close, close, "人不在了，亲近不长");
  assert.equal(view(s).find((x) => x.from === "qing").text, undefined, "写给 TA 的那张还没人拆");
  // 两个人都走完了：TA 自己拆
  s.persons.qing.alive = false; s.persons.qing.diedAtAge = 80;
  s.phase = "ended"; s.world = null;
  s.log.push(G("lifeEntry")(s, "end", "完"));
  const e = read(s, "mei", "note").entry;
  assert.equal(e.age, 63);
  assert.equal(s.log.at(-1).sealed.text, "上课我看的不是黑板");
}

// ---------- 5. 没拆的带进下一世，挖出来 ----------
{
  const s = lifeAt(8);
  bury(s);
  write(s, "qing", "box", "下辈子还找你");
  s.phase = "ended"; s.world = null; s.life = 1; s.legacy = G("legacyNew")();
  assert.match(G("sealedEndingText")(s), /^第三棵柳树底下，还埋着一张没拆的纸。/);
  const n = G("legacyRebirth")(J(s), C);
  n.life = 2;
  assert.equal(n.sealed.length, 1, "空着的那张不带");
  assert.ok(!JSON.stringify(n.legacy).includes("下辈子"), "传承是发给客户端的：字不许在里头");
  for (const r of ROLES) G("lifeConfirm")(n, C, r, NAMES);
  assert.equal(view(n), null, "没挖着之前，不告诉人有这么一张");
  assert.equal(G("sealedBoost")(n, C, "l_capsule_found"), S.pastBoost);
  assert.equal(G("sealedBoost")(n, C, "c_xiaohui"), 1);
  live(n, "l_capsule_found", both("bury"), 9);
  assert.equal(view(n), null);
  live(n, "l_capsule_found", { qing: "open", mei: "bury" }, 9);
  assert.deepEqual(view(n).map((x) => [x.st, x.past, x.n]), [["dug", true, 1]]);
  const e = read(n, "mei", "box", 1).entry;
  assert.match(e.text, /^上一世，.+写的：「下辈子还找你」$/);
  assert.equal(e.sealed.past, true);
  assert.equal(G("sealedBoost")(n, C, "l_capsule_found"), 1, "拆过了就不再催");
  // 这一世照样埋自己的，和上一世的不混
  bury(n);
  assert.equal(n.sealed.filter((x) => x.n === 2).length, 2);
}

// ---------- 5.5 那天没碰上挖盒子：走完了翻出来；说了埋回去的不翻 ----------
{
  const s = lifeAt(8);
  bury(s);
  write(s, "qing", "box", "那天没走到河边");
  const back = J(s);
  s.phase = "ended"; s.world = null;
  G("sealedLast")(s, C);
  assert.deepEqual(view(s).map((x) => x.st), ["dug", "dug"]);
  assert.ok(!JSON.stringify(view(s)).includes("河边"), "翻出来了，没拆之前还是不给看");
  assert.equal(G("sealedEndingText")(s), "收拾屋子的时候，翻出来一张没拆的纸。\n");
  assert.equal(read(s, "mei", "box").entry.sealed.text, "那天没走到河边");
  live(back, S.kinds.box.dig[0], both("rebury"), 65);
  back.phase = "ended"; back.world = null;
  G("sealedLast")(back, C);
  assert.deepEqual(back.sealed.map((x) => [x.st, x.stay]), [["sealed", true], ["open", true]]);
  const empty = lifeAt(8);
  bury(empty);
  empty.phase = "ended"; empty.world = null;
  G("sealedLast")(empty, C);
  assert.equal(view(empty), null, "两张白纸，不提");
  assert.equal(G("sealedEndingText")(empty), "");
}

// ---------- 6. 真的房间：两个人，封着的字一个都不漏 ----------
{
  const { nk, rpc, record } = fakeNakama();
  const made = rpc("rpcLifelineCreate", "u-q", { name: "小满" });
  rpc("rpcLifelineJoin", "u-m", { code: made.code, name: "阿蘅" });
  const opened = rpc("rpcLifelineOpen", "u-q", { lifelineId: made.lifelineId });
  const r = room(nk, opened.matchId);
  const Q = { userId: "u-q", sessionId: "s-q" }, M = { userId: "u-m", sessionId: "s-m" };
  for (const p of [Q, M]) r.attempt(p, { protocol: String(G("PROTOCOL_VERSION")) });
  r.join([Q, M]);
  r.loop([r.msg(Q, OP.ROLL, { confirm: true }), r.msg(M, OP.ROLL, { confirm: true })]);
  assert.equal(r.life().phase, "life");
  assert.equal(r.sent.filter((x) => x.op === OP.SEALED).length, 0, "没有纸就不发");
  const step = (f) => { const s = r.life(); f(s); r.loop(); };
  step((s) => bury(s));
  const last = (p) => r.to(p, OP.SEALED).at(-1).data;
  assert.equal(last(Q).list.length, 2, "埋下去的那一刻两边都收到");

  // 对着纸的时候日子停着；合上接着走
  r.loop([r.msg(M, OP.SEALED, { hold: true })]);
  assert.deepEqual(last(Q).pen, ["mei"], "对门看得见 TA 正写着");
  const runs = () => G("roomRuns")(r.state, r.life());
  assert.equal(runs(), false);
  assert.equal(G("worldView")(r.state).still, false, "人在写字，不是不在");
  const SECRET_Q = "密语甲甲甲", SECRET_M = "密语乙乙乙";
  r.loop([r.msg(Q, OP.SEALED, { k: "box", text: SECRET_Q }), r.msg(M, OP.SEALED, { k: "box", text: SECRET_M })]);
  r.loop([r.msg(M, OP.SEALED, { hold: false })]);
  assert.equal(runs(), true);
  assert.equal(record(made.lifelineId).life.sealed.find((x) => x.from === "qing").text, SECRET_Q, "写完当场存下");
  // 偷改、替对方写、乱七八糟的消息
  for (const body of [{ k: "box", text: "改一个" }, { k: "box", from: "mei", text: "替你写" }, { k: "__proto__", text: "x" }, { k: "box", n: 1, read: true }, { k: {}, text: [] }, {}]) r.loop([r.msg(Q, OP.SEALED, body)]);
  assert.deepEqual(r.life().sealed.map((x) => x.text), [SECRET_Q, SECRET_M]);
  // 一直把手机放在纸上：两分钟以后日子照走
  r.life().sealed = r.life().sealed.map((x) => (x.from === "mei" ? { ...x, st: "open" } : x));
  r.loop([r.msg(M, OP.SEALED, { hold: true })]);
  assert.equal(runs(), false);
  r.state.pen.mei -= G("SEALED_HOLD") * G("TICK_RATE");
  assert.equal(runs(), true);
  r.life().sealed = r.life().sealed.map((x) => ({ ...x, st: "sealed" }));

  // 断线重连、换设备、大厅、住户本：封着的都看不到
  r.leave([M]);
  for (let i = 0; i < 30; i++) r.loop();
  const M2 = { userId: "u-m", sessionId: "s-m2" };
  r.join([M2]);
  assert.deepEqual(r.to(M2, OP.SNAPSHOT).at(-1).data.life.sealed.map((x) => x.st), ["sealed", "sealed"], "重连的快照里带着几张纸");
  for (let i = 0; i < 30; i++) r.loop();
  const leaks = () => [JSON.stringify(r.sent), JSON.stringify(nk.notifications), JSON.stringify(logger.lines), JSON.stringify(rpc("rpcLifelineList", "u-m", {})), JSON.stringify(rpc("rpcLifelineOpen", "u-m", { lifelineId: made.lifelineId }))].filter((x) => x.includes("密语")).length;
  assert.equal(leaks(), 0, "封着的时候，发出去的每一条里都没有字");

  // 六十五岁，TA 拆我写的：两边这才看见这一张，另一张照旧封着
  step((s) => live(s, "s7_dig", both("open"), 65));
  assert.equal(leaks(), 0, "挖出来、没拆，还是没有字");
  r.loop([r.msg(M2, OP.SEALED, { k: "box", n: 1, read: true })]);
  assert.equal(last(Q).list.find((x) => x.from === "qing").text, SECRET_Q);
  assert.ok(!JSON.stringify(r.sent).includes(SECRET_M), "只拆了一张");
  assert.equal(r.to(Q, OP.LOG).at(-1).data.entries.at(-1).sealed.text, SECRET_Q);
}

// ---------- 7. 一个人过：电脑对门也写、也拆 ----------
{
  const { nk, rpc } = fakeNakama();
  const made = rpc("rpcLifelineCreate", "u-1", { name: "小满", solo: true });
  const r = room(nk, rpc("rpcLifelineOpen", "u-1", { lifelineId: made.lifelineId }).matchId);
  const me = { userId: "u-1", sessionId: "s-1" };
  r.join([me]);
  r.loop([r.msg(me, OP.ROLL, { confirm: true })]);
  for (let i = 0; i < 200 && r.life().phase !== "life"; i++) r.loop();
  bury(r.life());
  for (let i = 0; i < 200 && r.life().sealed.find((x) => x.from === "mei").st === "open"; i++) r.loop();
  const theirs = r.life().sealed.find((x) => x.from === "mei");
  assert.ok(S.kinds.box.pal.some((x) => x.text === theirs.text), "TA 写了一句");
  r.loop([r.msg(me, OP.SEALED, { k: "box", text: "等我" })]);
  // 真人把日子交给「自己过」（focus.ts）：替他走路的是只有手的 pal，不许替他写字
  const auto = G("palNew")("qing", 10, true), blank = J(r.life());
  auto.auto = true;
  blank.sealed = blank.sealed.map((x) => ({ ...x, st: "open", text: "" }));
  blank.persons.qing.focus = { id: C.focus.list[0].id, age: 8, turn: blank.turn, on: true, st: {}, money: 0, close: 0, n: 0, k: 0, tg: 0, acts: {} };
  for (let i = 0; i < 300; i++) assert.ok(!G("palThink")(auto, blank, C, 10).some((o) => o.op === OP.SEALED), "自己过的日子不替真人写");
  live(r.life(), "s7_dig", both("open"), 65);
  for (let i = 0; i < 200 && r.life().sealed.find((x) => x.from === "qing").st !== "read"; i++) r.loop();
  assert.equal(r.life().sealed.find((x) => x.from === "qing").st, "read", "TA 也拆了你写的");
  assert.equal(theirs.text, G("sealedPalLine")(r.life(), C, "mei", "box"), "同一辈子是同一句");
}

// ---------- 8. 不写字的人生：一步不差 ----------
{
  const run = (on) => {
    const c = on ? C : { ...C, sealed: undefined };
    const s = G("lifeCreate")(5, c, undefined, "c92");
    for (const r of ROLES) G("lifeConfirm")(s, c, r, NAMES);
    let guard = 0;
    while (s.phase !== "ended" && guard++ < 400000) {
      G("worldAdvance")(s, c, 0.1, { qing: false, mei: false });
      const pe = s.world && s.world.event;
      if (pe) for (const r of pe.roles) if (s.world.event === pe && !pe.choices[r]) G("worldChoose")(s, c, r, G("lifeShadowChoose")(s, c, r, pe.eventId), false);
    }
    const slips = s.sealed || [];
    const o = J(s);
    delete o.sealed;
    return { slips, o };
  };
  const a = run(true), b = run(false);
  assert.ok(a.slips.length > 0, "这一辈子埋过盒子");
  assert.ok(a.slips.every((x) => x.text === ""));
  assert.deepEqual(a.o, b.o);
}

// ---------- 9. 内容修复、旧存档 ----------
{
  const s = lifeAt(8);
  bury(s);
  s.sealed = Array.from(s.sealed).concat([{ k: "gone", from: "qing", n: 1, at: 8, wrote: 8, opened: 0, text: "x", st: "sealed" }]);
  assert.ok(Array.from(G("lifeRepair")(s, C)).some((n) => n.includes("sealed")));
  assert.equal(s.sealed.length, 2);
  const old = lifeAt(9);
  assert.equal(G("sealedView")(old, C), null);
  for (const r of ROLES) old.persons[r].flags.push("p_capsule");
  live(old, "c_xiaohui", both(G("lifeFindEvent")(C, "c_xiaohui").options[0].id));
  assert.equal(old.sealed.length, 2, "更新以前埋过盒子、还没过岁数的：补一张纸");
}
console.log("✓ 封着的一行字：摆纸、封死、挖、拆、先走、下一世，封着的时候哪儿都看不到");
