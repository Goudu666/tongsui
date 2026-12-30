// 停下来过日子时两个人之间的事（server/src/part_pair.ts，docs/PAIR.md）。钉住：
// 合做一件：叫了 TA、答应了才开始，没人答也照样起头，换一件轮到 TA 点名 / 两个人都往里添，一个人添多了只慢不停 / 名字一人半个，挑的时候互相看不见 /
// 打赌四种输赢、三样赌注、耍赖 / 搭把手真的管饱、真的过坎 / 偷偷做的那样对门的机器上没有、天亮在枕头边 /
// 卡住了问 TA，真人真的收到 / 一个人不在了就没有这些 / 存档往返、内容改了摘得掉 / 真房间里两个连接走一遍。
import assert from "node:assert/strict";
import { G, C, J, NAMES, fakeNakama, room } from "./harness.mjs";

const ROLES = ["qing", "mei"], P = C.pursuits, X = P.pair, N = X.numbers, OP = G("OP");
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age >= age) return t; return -1; };
const hob = (id) => P.list.find((k) => k.id === id);
const start = (s, r, id) => assert.equal(G("freeDo")(s, C, r, id, hob(id).ways.find((w) => w.lv === 0).id), null);

/** 两个真人各做各的 */
function two(age = 25, a = "guitar", b = "read", sd = 11) {
  const s = G("lifeCreate")(sd, C, undefined, "c92");
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  s.turn = turnAtAge(age);
  G("worldStartDay")(s, C);
  s.world.fate = { mirror: null, qing: null, mei: null };
  start(s, "qing", a);
  start(s, "mei", b);
  G("freeTick")(s, C, 0.3, 0.1, 3);
  return s;
}
/** 过现实里这么多秒；each 返回 true 就停 */
function run(s, sec, each) {
  for (let t = 0; t < sec && s.free; t += 0.2) {
    G("freeTick")(s, C, 0.6, 0.2, 3);
    if (each && each(s)) return true;
  }
  return !each;
}
const hear = (s, r, body) => G("pairHear")(s, C, r, body);
const said = (s, k) => s.pair.news.filter((n) => n.k === k);
/** 底边摆给这个人的那一件，等它出来 */
const knock = (s, r, id, sec = 6) => assert.ok(run(s, sec, (x) => x.free.knock && x.free.knock.role === r && x.free.knock.id.startsWith(id)), `${r} 该看见 ${id}`);
const pick = (s, r, i) => assert.equal(G("freeAskPick")(s, C, r, i), null);

// ---------- 0. 内容 ----------
{
  assert.ok(X.joints.length >= 20 && X.gifts.length >= 12);
  for (const age of [6, 9, 12, 16, 20, 30, 45, 60, 75]) {
    const s = two(age, "read", "read");
    const ok = X.joints.filter((j) => G("pairJointOk")(s, C, j));
    assert.ok(ok.length >= 3, `${age} 岁有得挑：${ok.length} 件`);
  }
}

// ---------- 1. 合做一件：叫 TA、答应、往里添、一人起半个名字 ----------
{
  const s = two(), id = s.pair.menu[0];
  assert.equal(s.pair.menu.length, 3);
  assert.equal(hear(s, "qing", { joint: id }), null);
  assert.match(hear(s, "mei", { joint: id }), /TA 正问你/);
  knock(s, "mei", "pr_offer", 2);
  pick(s, "mei", 0);
  assert.equal(s.pair.joint.id, id);
  assert.match(hear(s, "qing", { joint: id }), /没做完/);
  const was = s.bond.close, moods = J(s.persons);
  assert.ok(run(s, 900, (x) => !!x.pair.naming), "两个人各做各的，十几分钟里做得成");
  const J2 = J(s);
  assert.ok(run(J2, 40, (x) => ROLES.every((r) => x.free.who[r].err?.on && x.free.who[r].err.act === "photo_take")), "做成了，两个人凑到一块儿看");
  assert.ok(Math.abs(J2.world.actors.qing.x - J2.world.actors.mei.x) < 120 && J2.world.actors.qing.y === J2.world.actors.mei.y);
  assert.ok(run(J2, 60, (x) => ROLES.every((r) => x.free.who[r].st === "do" && !x.free.who[r].err)), "看完各回各的");
  const g = J(s.pair.naming), j = X.joints.find((x) => x.id === id);
  assert.ok(g.who.qing > 0 && g.who.mei > 0, "两个人都添了");
  const pv = J(G("pairView")(s, C)), view = JSON.stringify({ ...pv, news: pv.news.filter((x) => x.k !== "cheer") }); // 叫好的「行啊你」撞上名字里的「你」不算漏
  for (const w of [...g.h.map((i) => j.heads[i]), ...g.t.map((i) => j.tails[i])]) assert.ok(!view.includes(w), "名字没起好，谁也看不见有哪些字");
  G("pairName")(s, C, g.a, 1);
  assert.ok(s.pair.naming && !JSON.stringify(G("pairView")(s, C)).includes(j.heads[g.h[1]]), "一个起了，另一个不知道是什么");
  G("pairName")(s, C, g.a, 2);
  assert.equal(s.pair.naming.ph, 1, "起了就不改了");
  G("pairName")(s, C, g.a === "qing" ? "mei" : "qing", 0);
  const title = j.heads[g.h[1]] + j.tails[g.t[0]];
  assert.equal(s.pair.done[0].title, title);
  assert.ok(said(s, "named")[0].t.startsWith(title + "|"));
  assert.ok(s.works.some((w) => w.title === title && w.with), "收在攒下的那一页");
  assert.ok(s.persons.qing.flags.includes("pj_" + id) && s.persons.mei.flags.includes("pair_joint"));
  assert.ok(s.bond.close >= was && s.persons.qing.needs && moods);
  run(s, 1);
  assert.ok(s.log.some((l) => l.text.includes(title)), "进长卷");
}

// ---------- 1b. 没人答也照样起头；换一件轮到 TA 点名 ----------
{
  const s = two(), [a, b] = s.pair.menu;
  hear(s, "qing", { joint: a });
  assert.ok(run(s, N.offer + 3, (x) => !!x.pair.joint), "TA 没空答，先起个头，谁也不等谁");
  const t = two();
  hear(t, "qing", { joint: a });
  knock(t, "mei", "pr_offer", 2);
  pick(t, "mei", 1);
  assert.deepEqual([t.pair.offer.by, t.pair.offer.id], ["mei", b]);
  knock(t, "qing", "pr_offer", 2);
  pick(t, "qing", 0);
  assert.equal(t.pair.joint.id, b);
  const u = two();
  hear(u, "qing", { joint: a });
  knock(u, "mei", "pr_offer", 2);
  pick(u, "mei", 2);
  assert.ok(!u.pair.offer && !u.pair.joint && said(u, "no").length === 1);
}

// ---------- 1c. 一个人往里添：过了六成半慢一半，可一直在走 ----------
{
  const s = two(25, "read", "read"), j = X.joints.find((x) => x.parts.length > 1 && x.parts.every((p) => p.by.some((b) => ["read", "study"].includes(b)) || p.by.includes("any"))) ?? null;
  const solo = X.joints.find((x) => x.parts.length === 1 && G("pairJointOk")(s, C, x)) ?? j;
  G("pairJointStart")(s, C, solo.id);
  const all = s.pair.joint.need[0], def = P.list.find((d) => G("pairFits")(solo.parts[0].by, d));
  let n = 0;
  while (s.pair.joint && n < 200) { G("pairAdd")(s, C, "qing", def); n++; }
  assert.ok(n > all && n <= all + Math.ceil(all * 0.35) + 2, `要 ${all} 轮的，一个人做了 ${n} 轮也做得成`);
}

// ---------- 2. 打赌 ----------
{
  const bet = (kind, stake, a, b) => { const s = two(25, a, b); s.pair.t = {}; assert.equal(hear(s, "qing", { bet: kind, stake }), null); knock(s, "mei", "pr_offer", 2); pick(s, "mei", 0); assert.equal(s.pair.bet.kind, kind); return s; };
  let s = bet("xp", "serve");
  assert.match(hear(s, "mei", { bet: "xp", stake: "serve" }), /一回赌一样/);
  assert.ok(run(s, 900, (x) => !x.pair.bet), "两三天里分得出来");
  assert.equal(s.pair.win.qing + s.pair.win.mei, 1);
  assert.equal(s.pair.owe.stake, "serve");
  assert.ok(run(s, 400, (x) => !x.pair.owe), "伺候一天就两清");

  s = bet("stay", "sign");
  G("freeStop")(s, "mei");
  run(s, 1);
  assert.equal(s.pair.win.qing, 1, "先站起来的输");
  assert.ok(X.bets.signs.includes(G("pairView")(s, C).sign));

  // 隔了几天又停下来，日子从头数：赌约不会越拖越长
  s = bet("xp", "serve");
  s.pair.bet = { ...s.pair.bet, until: 40 };
  run(s, 1);
  assert.equal(s.pair.bet.until, s.free.day + X.bets.kinds.find((k) => k.id === "xp").days);
  // 到日子了：比一比，不再动不动就打平
  s = bet("stay", "serve", "guitar", "read");
  s.pair.bet = { ...s.pair.bet, have: { qing: 30, mei: 20 } };
  G("pairBetDue")(s, C);
  assert.equal(said(s, "win")[0].t.includes("练得多"), true);
  s = bet("hungry", "serve");
  s.persons.qing.needs.hunger = 40;
  s.persons.mei.needs.hunger = 60;
  G("pairBetDue")(s, C);
  assert.equal(s.pair.win.mei, 1, "天黑了谁也没叫：更饿的那个输");
  // 叫好的话都说过一圈也有话说（从前这儿会没话，整间屋子的钟跟着停）
  const gt = C.pursuits.list.find((k) => k.id === "guitar");
  s.pair.said = X.cheer.up.map((_, i) => "u" + i).concat(X.cheer.made.map((_, i) => "m" + i), X.cheer.did.map((_, i) => "d" + i));
  assert.match(G("pairCheer")(s, C, gt, { lv: 5 }), /吉他/, "夸的是哪一样，说得出来");
  assert.match(G("pairCheer")(s, C, gt, { made: { title: "没人来的站台", q: 80 } }), /「没人来的站台」/);
  // 夸一句歇一阵：升级、头一回做成的两分钟，别的八分钟
  const W = globalThis.PAIR_CHEER ?? [120, 480];
  s.pair.t = {};
  assert.ok(G("pairWorth")(s, "qing", gt, { made: { title: "x", q: 80 } }));
  s.pair.t = { ch_qing: W[1] - 60 };
  assert.ok(!G("pairWorth")(s, "qing", gt, { lv: 5 }), "才夸过");
  s.pair.t = { ch_qing: W[1] - W[0] };
  assert.ok(G("pairWorth")(s, "qing", gt, { lv: 5 }) && !G("pairWorth")(s, "qing", gt, { made: { title: "x", q: 80 } }));

  s = bet("hungry", "lead");
  s.persons.mei.needs.hunger = 20;
  assert.ok(run(s, 120, (x) => !x.pair.bet));
  assert.equal(s.pair.win.qing, 1);
  knock(s, "qing", "pr_order", 3);
  assert.equal(s.free.knock.options?.length ?? G("freeAskView")(s, C).options.length, 3);
  const to = s.pair.owe.pick[1];
  pick(s, "qing", 1);
  assert.deepEqual([s.free.who.mei.id, s.free.who.mei.way], J(to), "输的真去做那样");
  const paid = J(s);
  assert.ok(run(s, 400, (x) => !x.pair.owe));
  assert.equal(s.free.who.mei.id, "read", "三个钟头到了，回去做原来的");
  start(paid, "mei", "read");
  G("freeTick")(paid, C, 0.6, 0.2, 3);
  assert.equal(paid.pair.sly.mei, 1, "没到点就跑了，算耍赖");

  s = two();
  s.pair.t = {};
  hear(s, "qing", { bet: "xp", stake: "sign" });
  assert.ok(run(s, N.offer + 3, (x) => !x.pair.offer));
  assert.ok(!s.pair.bet, "没人答，赌约作罢");
  assert.match(hear(s, "qing", { bet: "没有的", stake: "sign" }), /没有这种/);
}

// ---------- 3. 搭把手 ----------
{
  const s = two();
  assert.match(hear(s, "qing", { serve: true }), /什么也不缺/);
  assert.ok(run(s, 60, (x) => x.free.who.mei.st === "do" && x.free.who.qing.st === "do"));
  s.persons.mei.needs.hunger = 38;
  const was = s.persons.mei.needs.hunger, id = s.free.who.qing.id;
  assert.equal(hear(s, "qing", { serve: true }), null);
  assert.ok(run(s, 90, (x) => x.pair.serve.qing === 1), "走过去了");
  assert.ok(s.persons.mei.needs.hunger > was + 40, "真的管饱");
  assert.ok(said(s, "serve")[0].to === "mei" && said(s, "thank")[0].to === "qing");
  assert.ok(!said(s, "serve")[0].quiet, "头几回说出来");
  assert.ok(run(s, 60, (x) => x.free.who.qing.st === "do" && x.free.who.qing.id === id), "办完自己回来接着做");
  s.persons.mei.needs.hunger = 38;
  assert.match(hear(s, "qing", { serve: true }), /才去过/);
}

// ---------- 3b. 卡住了问 TA：对门是真人，真的收到 ----------
{
  const lv = P.walls.at[0], at = () => {
    const s = two(25, "guitar", "guitar");
    s.persons.mei.pursuits = { guitar: { xp: P.xp[lv - 1], n: 1, lv, from: 10 } };
    s.persons.qing.pursuits = { guitar: { xp: P.xp[lv - 1] - 15, n: 5, lv: lv - 1, from: 18 } };
    assert.ok(run(s, 120, (x) => !!x.persons.qing.pursuits.guitar.wall));
    assert.equal(G("wallChoose")(s, C, "qing", "ask"), null);
    return s;
  };
  const s = at();
  assert.ok(!s.persons.qing.pursuits.guitar.wall.how, "还没过，等 TA 来");
  knock(s, "mei", "pr_call", 2);
  pick(s, "mei", 0);
  assert.ok(run(s, 90, (x) => x.pair.serve.mei === 1));
  assert.ok(!s.persons.qing.pursuits.guitar.wall || s.persons.qing.pursuits.guitar.wall.how === "ask");
  const t = at();
  assert.ok(run(t, N.offer + 5, (x) => !x.pair.call), "没人应，照旧算问过了");
  assert.ok(!t.persons.qing.pursuits.guitar.wall || t.persons.qing.pursuits.guitar.wall.how === "ask");
}

// ---------- 4. 偷偷做一样 ----------
{
  const s = two();
  s.pair.t = {};
  const g = G("pairGifts")(s, C, "qing")[0];
  assert.equal(hear(s, "qing", { gift: g.id }), null);
  assert.equal(G("pairSight")(s, C, "qing").secret, g.id);
  const leak = () => { const all = JSON.stringify([G("pairView")(s, C), G("pairSight")(s, C, "mei")]); return all.includes(`"${g.id}"`) || all.includes(g.name) || all.includes(g.open); };
  assert.ok(!leak(), "对门的机器上查不出是什么");
  assert.equal(hear(s, "mei", { peek: true }), null);
  assert.match(hear(s, "mei", { peek: true }), /刚瞄过/);
  assert.ok(said(s, "peek")[0].to === "mei" && said(s, "caught")[0].to === "qing");
  assert.ok(run(s, 700, (x) => { assert.ok(x.pair.box.mei || !leak()); return !!x.pair.box.mei; }), "天亮了，搁在枕头边");
  knock(s, "mei", "pr_box", 40); // 屏幕底下要是正摆着别的，等它过去
  pick(s, "mei", 0);
  assert.deepEqual(J(s.pair.kept[0]), { id: g.id, by: "qing", how: "out", age: 25 });
  assert.match(hear(s, "qing", { gift: g.id }), /才送过/);
  assert.match(hear(s, "mei", { gift: "没有的" }), /做不了/);
}

// ---------- 4a. 少问几句：接着做、照看 TA、没拆的，都不用回回来问 ----------
{
  const s = two();
  G("pairJointStart")(s, C, "song");
  s.pair.joint.parts = s.pair.joint.need.map((n) => n - 1);
  assert.ok(run(s, 400, (x) => x.pair.done.length === 1), "做成了，名字也起了");
  assert.ok(run(s, 200, (x) => !!x.pair.joint), "歇一会儿自己接下一件");
  assert.match(said(s, "joint").at(-1).t, /接着合做/);
  const line = G("pairView")(s, C).line;
  assert.deepEqual(J(line.ids), ["song"], "做成的夹到绳子上");
  assert.ok(G("palSceneOf")(C, line.at.qing[0]) && line.at.qing[1] > 0);
  hear(s, "qing", { drop: "joint" });
  assert.ok(!run(s, 200, (x) => !!x.pair.joint), "搁下了就不再自己起头");

  const w = two();
  w.persons.mei.needs.hunger = 25;
  knock(w, "qing", "pr_serve_", 60);
  pick(w, "qing", 0);
  assert.ok(w.pair.kind.qing && !w.pair.kind.mei);
  const n = w.pair.serve.qing;
  let asked = 0;
  assert.ok(run(w, 900, (x) => { x.persons.mei.needs.hunger = Math.min(x.persons.mei.needs.hunger, 25); if (x.free.knock?.id.startsWith("pr_serve_") && x.free.knock.role === "qing") asked++; return x.pair.serve.qing >= n + 3; }), "往后看见就自己过去");
  assert.equal(asked, 0);

  const b = two();
  b.pair.box = { mei: { id: X.gifts[0].id, by: "qing" } };
  knock(b, "mei", "pr_box", 40);
  delete b.free.knock;
  assert.ok(!run(b, 200, (x) => !!x.free.knock?.id.startsWith("pr_box")), "没理就先搁着，不追着问");
  assert.equal(G("pairSight")(b, C, "mei").box, X.gifts[0].id);
  assert.equal(G("pairSight")(b, C, "qing").box, "");
  assert.equal(hear(b, "mei", { open: 1 }), null);
  assert.equal(b.pair.kept[0].how, X.keep[1].id);
  assert.match(hear(b, "mei", { open: 1 }), /没有/);
}

// ---------- 4a1. 盼头：做到了的也报一回满的，下一级接着摆出来 ----------
{
  const s = two(), one = (id) => ({ id, title: id, age: 20, who: { qing: 2, mei: 2 } }), aims = () => Object.fromEntries(G("pairAims")(s, C, "qing").map((a) => [a.id, a]));
  s.pair.done = ["song", "tape", "song", "kite"].map(one);
  let a = aims();
  assert.equal(a.pr_n_4.have, 4);
  assert.equal(a.pr_n_8.have, 4);
  assert.ok(!a.pr_n_14);
  assert.equal(a.pr_kinds.have, 3);
}

// ---------- 4a1b. 搭伙：一直往上攒，过一级两边一起知道，到了级真多出来一样 ----------
{
  const L = X.bond.levels, K = globalThis.PAIR_PERKS ?? { touch: 2, talk: 3, hand: 4, kind: 5, lean: 6, gift: 7, hands: 8, old: 9, hug: 10 };
  const s = two();
  assert.equal(G("pairLv")(s, C), 1);
  s.pair.xp = L[1].need - 1;
  G("pairGain")(s, C, "serve");
  assert.equal(G("pairLv")(s, C), 2);
  assert.equal(said(s, "grow")[0].t, `2|${L[1].name}|${L[1].perk}`);
  assert.ok(!said(s, "grow")[0].to && s.log.some((e) => e.text.includes("搭伙到了 2 级")));
  G("pairGain")(s, C, "add");
  assert.equal(said(s, "grow").length, 1, "没过级不说");
  assert.equal(JSON.stringify(G("pairView")(s, C).bond), JSON.stringify([2, s.pair.xp]));
  // 做成了凑到一块儿，照级数做个动作
  for (const [age, lv, act] of [[8, 1, "photo_take"], [8, K.touch, "kin_clap"], [25, K.touch, "kin_bump"], [25, K.lean, "kin_arm"], [70, K.touch, "kin_collar"], [70, K.hug, "kin_hug"]]) {
    const t = two(age);
    t.pair.xp = L[lv - 1].need;
    t.pair.meet = { go: "mei", on: false, left: 40 };
    assert.ok(run(t, 45, (x) => ROLES.every((r) => x.free.who[r]?.err?.on && x.free.who[r].err.act === act)), `${age} 岁、搭伙 ${lv} 级：${act}`);
  }
  // 不用开口：没问过也自己过去
  const k = two();
  k.pair.xp = L[K.kind - 1].need;
  k.persons.mei.needs.hunger = 30;
  assert.ok(run(k, 240, (x) => !!x.pair.going.qing), "饿了，人自己过去");
  // 接得上话：一个说完，两三秒后另一个接上
  const t = two();
  t.pair.xp = L[K.talk - 1].need;
  G("pairTalk")(t, "qing", X.bond.talks[0]);
  run(t, 4);
  const two2 = said(t, "chat").filter((n) => X.bond.talks[0].includes(n.t));
  assert.equal(two2.map((n) => n.by).join(), "qing,mei");
  // 送的东西快一倍
  const g = two(), gift = X.gifts.find((x) => x.by.includes("any"));
  g.pair.xp = L[K.gift - 1].need;
  g.pair.secret = { qing: { id: gift.id, n: 0, peek: 0, day: 0 } };
  G("pairRound")(g, C, "qing", C.pursuits.list.find((d) => d.id === "guitar"), { xp: 5 });
  assert.equal(g.pair.secret.qing.n, 2);
}

// ---------- 4a1c. 天黑那几秒：今天两个人一块儿过了什么 ----------
{
  const s = two();
  G("pairOf")(s);
  assert.equal(G("pairView")(s, C).today, undefined, "天没黑不发");
  G("pairGain")(s, C, "serve");
  s.pair.serve.mei++;
  G("pairSay")(s, "serve", "{a}端来一碗面", "mei");
  G("pairSay")(s, "step", "{a}添了一句", "qing");
  s.free.night = 3;
  const t = G("pairView")(s, C).today;
  assert.equal(t.length, 7);
  assert.ok(t[0] === X.bond.gain.serve && t[4] === 1 && t[2] === 0, "各帮几回数得对");
  assert.ok(t[5].endsWith("端来一碗面"), "只写最要紧的一桩：" + t[5]);
  assert.ok(t[6].length > 3, "明天有个盼头");
  s.free.night = 0;
  G("pairDawn")(s, C);
  s.free.night = 3;
  assert.ok(G("pairView")(s, C).today[0] === 0 && !G("pairView")(s, C).today[5], "天亮从头数");
}

// ---------- 4a1d. 跟 TA 点一样：不用答应，TA 这条线上下一样做成了就送过来 ----------
{
  const s = two(), gt = C.pursuits.list.find((k) => k.id === "guitar"), rd = C.pursuits.list.find((k) => k.id === "read");
  s.pair.t = {};
  const may = J(G("pairWishes")(s, C, "mei"));
  assert.ok(may.length >= 2 && may[0][0] === "music", "点的是青手上那条线");
  assert.match(hear(s, "mei", { want: ["paint", 0] }), /点不了/);
  assert.match(hear(s, "mei", { want: ["没有", -3] }), /点不了/);
  assert.equal(hear(s, "mei", { want: may[0] }), null);
  assert.match(hear(s, "mei", { want: may[1] }), /还没送来/);
  assert.equal(said(s, "want")[0].by, "mei");
  assert.ok(J(G("pairView")(s, C)).want.mei.line === "music" && !J(G("pairView")(s, C)).order?.mei, "顶上写着，没送来以前不再点");
  assert.ok(s.free.who.qing.spark >= 3, "有人等着，来劲");
  const made = { made: { title: "没人来的站台", text: "", q: 40, with: false } }, xp = s.pair.xp || 0;
  assert.ok(!G("pairBring")(s, C, "mei", rd, made), "自己点的不能自己做");
  assert.ok(!G("pairBring")(s, C, "qing", rd, made), "别的线上做成的不算");
  assert.ok(!G("pairBring")(s, C, "qing", gt, { made: { ...made.made, won: false } }), "没成的不送");
  assert.ok(!G("pairBring")(s, C, "qing", gt, made), "刚点就做成的不算");
  s.pair.up = (s.pair.up || 0) + 40;
  s.persons.mei.needs.mood = 40;
  assert.ok(G("pairBring")(s, C, "qing", gt, made));
  assert.ok(said(s, "give")[0].t.includes("没人来的站台") && !said(s, "give")[0].to, "两边都看得见");
  assert.ok(said(s, "give")[0].by, "是谁做的，票上要用");
  assert.ok(s.pair.meet.go === "qing" && s.persons.mei.needs.mood === 60 && s.pair.xp > xp && s.pair.given.mei === 1);
  assert.ok(!s.pair.want.mei && !G("pairWishes")(s, C, "mei").length, "才送来，过一阵再点");
  s.pair.want = { mei: { line: "music", i: 0, day: s.free.day, at: 0 } };
  assert.ok(G("pairBring")(s, C, "qing", gt, { made: { ...made.made, title: "《左手的茧》", bit: true } }));
  assert.ok(X.instead.some((t) => said(s, "give").at(-1).t.endsWith(t.slice(-4))) && said(s, "give").at(-1).t.includes("《左手的茧》") && !said(s, "give").at(-1).t.includes("「《"), "只练成一小步，先拿它顶上；名字带着书名号的不再套引号");
  // 从前正经做成过一首：翻出来弹。「大横按」那样的不是歌，不算
  const work = (id, m, title, tag) => ({ id, p: "guitar", m, by: "qing", with: false, age: 20, turn: 1, title, q: 50, at: "", ...(tag ? { tag } : {}) });
  s.works = [work(1, "a", "夜班车", "cover"), work(2, "v_mu_gt_copy", "胡同口的动静"), work(3, "cross", "大横按"), work(4, "b", "七十大寿", "gig")];
  assert.deepEqual(J(G("pairOlds")(s, "qing", "music")).map((w) => w.title), ["夜班车", "胡同口的动静"]);
  for (let i = 0; i < 8; i++) {
    s.pair.want = { mei: { line: "music", i: 0, day: s.free.day, at: 0 } };
    assert.ok(G("pairBring")(s, C, "qing", gt, { made: { ...made.made, title: "换过来了", bit: true } }));
    assert.match(said(s, "give").at(-1).t, /「(夜班车|胡同口的动静)」/);
  }
  s.works = [];
  // 起过外号的，屏上叫外号；记进长卷的还是本名
  s.nick = { mei: { n: "夜猫子", st: "ok", at: 1 } };
  assert.match(G("pairWords")(s, "{a}看{b}", "qing"), /看夜猫子$/);
  assert.ok(!G("pairWords")(s, "{a}看{b}", "qing", true).includes("夜猫子"));
  delete s.nick;
  // 好几天没等来就不催了；存档里点的那样没了就撤
  s.pair.t = {};
  assert.equal(hear(s, "mei", { want: J(G("pairWishes")(s, C, "mei"))[0] }), null);
  const old = J(s);
  old.pair.want.mei.i = 99;
  G("pairRepair")(old, C, []);
  assert.ok(!old.pair.want.mei);
  s.free.day += 6;
  G("pairDawn")(s, C);
  assert.ok(!s.pair.want.mei);
}

// ---------- 4a1e. 搭话分时候：岁数、早晚对得上；没一起做成过的，不提 ----------
{
  const s = two(), has = (w) => G("pairTalks")(s, C, "qing").some((x) => x[0].includes(w) || x[2] === w);
  s.free.min = 8 * 60;
  s.works = [];
  s.pair.done = [];
  assert.ok(has("morning") && !has("night") && has("young") && !has("childhood") && !has("old"));
  assert.ok(!has("{t}") && !has("{n}") && !has("{w}"));
  s.free.min = 21 * 60;
  s.works = [{ id: 1, p: "read", m: "x", by: "mei", with: false, age: 25, turn: 1, title: "雨天的窗户", q: 50, at: "home" }];
  s.pair.done = [{ id: "song", title: "半夜的水壶", age: 24, who: { qing: 1, mei: 1 } }];
  assert.ok(has("night") && !has("morning") && has("{t}") && has("{w}") && !G("pairTalks")(s, C, "mei").some((x) => x[0].includes("{w}")), "提的是对面做的那样");
  assert.equal(G("pairFill")(s, "「{t}」和「{w}」", "qing"), "「半夜的水壶」和「雨天的窗户」");
  // 说过的先不重
  s.pair.said = [];
  const picks = X.serve.hungry.does.map((_, i) => i), got = picks.map(() => G("pairFresh")(s, picks.map((i) => "h" + i), picks));
  assert.equal(new Set(got).size, picks.length, "一圈说完才从头来");
}

// ---------- 4a2. 好些年前合着做的，又碰上了 ----------
{
  const s = two(40, "guitar", "read");
  s.pair.done = [{ id: "song", title: "只有两句的自行车", age: 25, who: { qing: 7, mei: 7 } }, { id: "tape", title: "夏天录的喷嚏", age: 38, who: { qing: 7, mei: 7 } }];
  assert.ok(run(s, 300, () => said(s, "later").length > 0), "隔了十五年的那首歌");
  assert.ok(said(s, "later")[0].t.includes("《只有两句的自行车》") && !said(s, "later")[0].to);
  assert.equal(s.pair.done[0].back, G("lifeAgeAt")(s.turn));
  s.pair.t = {};
  assert.ok(!run(s, 60, () => said(s, "later").length > 1), "才碰上过的、才做成的，不提");
}

// ---------- 4b. 出去一会儿再回来：TA 这阵子做了什么，说给回来的那个听 ----------
{
  const s = two();
  hear(s, "qing", { here: true });
  run(s, 20);
  hear(s, "qing", { here: true });
  s.free.day += 1;
  hear(s, "qing", { here: true });
  assert.equal(said(s, "back").length, 0, "一直在的不说，睡过一夜也不说");
  G("pairJointStart")(s, C, "song");
  s.pair.t = {};
  run(s, 140);
  hear(s, "qing", { here: true });
  assert.match(said(s, "back")[0].t, /^你不在这阵子，梅(往一首歌里|合着做的)添了 \d+ 笔/);
  assert.equal(said(s, "back")[0].to, "qing");
}

// ---------- 4c. 挨着做：手上的活搬得动，就搬到 TA 跟前 ----------
{
  const gap = (s) => (s.world.actors.qing.y === s.world.actors.mei.y ? Math.abs(s.world.actors.qing.x - s.world.actors.mei.x) : Infinity);
  const s = two(25, "guitar", "read");
  assert.ok(run(s, 60, (x) => gap(x) <= 131 && ROLES.every((r) => x.free.who[r].st === "do")), "搬过来了，两个人都在做");
  assert.deepEqual([s.free.who.qing.id, s.free.who.mei.id], ["guitar", "read"], "做的还是自己那样");
  const at = J(s.free.who.mei.to);
  run(s, 20);
  assert.deepEqual(J(s.free.who.mei.to), at, "挨着了就不再挪来挪去");
  assert.ok(run(s, 300, () => said(s, "chat").length > 0), "隔一阵冒一句");
  const n = said(s, "chat")[0], other = s.free.who[n.by === "qing" ? "mei" : "qing"].id;
  assert.ok(!n.to && [...(X.chat[hob(other).id] ?? []), ...X.chat[hob(other).line]].includes(n.t), "说的是 TA 手上那样");
  const w = two(25, "guitar", "read");
  hear(w, "mei", { side: false });
  hear(w, "qing", { side: false });
  start(w, "mei", "read");
  run(w, 30);
  assert.ok(gap(w) > 500 && G("pairView")(w, C).apart.mei, "说了不搬就不搬");
  hear(w, "mei", { side: true });
  assert.ok(run(w, 60, (x) => gap(x) <= 131), "又想挨着了，再搬过来");
}

// ---------- 5. 一个人不在了，就没有两个人的事 ----------
{
  const s = two(70, "read", "read");
  s.persons.mei.alive = false;
  delete s.free.who.mei;
  if (!G("pairBoth")(s)) {
    assert.equal(hear(s, "qing", { joint: s.pair.menu[0] }), "得两个人都在，都停下来");
    assert.deepEqual(J(G("pairAsks")(s, C, "qing")), []);
    assert.deepEqual(J(G("pairAims")(s, C, "qing")), []);
    run(s, 30);
  } else assert.fail("换个写法标记人不在了");
}

// ---------- 6. 存档往返、内容改了摘得掉 ----------
{
  const s = two();
  s.pair.t = {};
  hear(s, "qing", { joint: s.pair.menu[0] });
  hear(s, "mei", { gift: G("pairGifts")(s, C, "mei")[0].id });
  run(s, 200);
  const a = J(s), b = J(s);
  run(a, 300);
  const c = J(b);
  run(c, 300);
  assert.deepEqual(J(a), J(c), "存了再接着过，一个字不差");
  const x = J(s);
  x.pair.joint = { id: "没了", parts: [0], need: [1], who: { qing: 0, mei: 0 }, hob: {}, turn: 0 };
  x.pair.bet = { kind: "没了", stake: "sign", by: "qing", have: { qing: 0, mei: 0 }, way: {}, until: 9 };
  x.pair.secret = { qing: { id: "没了", n: 1, peek: 0, day: 0 } };
  x.pair.box = { mei: { id: "没了", by: "qing" } };
  x.pair.menu = ["没了"];
  G("lifeRepair")(x, C);
  assert.ok(!x.pair.joint && !x.pair.bet && !x.pair.secret.qing && !x.pair.box.mei && !x.pair.menu.length);
  run(x, 60);
}

// ---------- 7. 真房间，两个连接 ----------
{
  const { nk, rpc } = fakeNakama(), qing = { userId: "user-a", sessionId: "sa" }, mei = { userId: "user-b", sessionId: "sb" };
  const a = rpc("rpcLifelineCreate", qing.userId, { name: "小青" });
  rpc("rpcLifelineJoin", mei.userId, { code: a.code, name: "小梅" });
  const r = room(nk, rpc("rpcLifelineOpen", qing.userId, { lifelineId: a.lifelineId }).matchId);
  for (const p of [qing, mei]) assert.ok(r.attempt(p, { protocol: String(G("PROTOCOL_VERSION")) }).accept);
  r.join([qing, mei]);
  r.loop([qing, mei].map((p) => r.msg(p, OP.ROLL, { confirm: true })));
  for (let n = 0; r.life().phase !== "life" && n < 150; n++) assert.ok(r.loop());
  Object.assign(r.life(), { turn: turnAtAge(25) });
  Object.assign(r.life().world, { event: null, playing: false, fate: { mirror: null, qing: null, mei: null } });
  const tell = (p, body) => assert.ok(r.loop([r.msg(p, OP.PURSUIT, body)]));
  tell(qing, { do: "guitar", way: hob("guitar").ways.find((w) => w.lv === 0).id });
  tell(mei, { do: "read", way: hob("read").ways.find((w) => w.lv === 0).id });
  for (let i = 0; i < 20; i++) r.loop();
  const s = r.life();
  assert.ok(s.pair && s.pair.menu.length === 3);
  s.pair.t = {};
  tell(qing, { part: "pair", joint: s.pair.menu[0] });
  for (let i = 0; i < 12; i++) r.loop();
  const seen = r.to(mei, OP.WORLD).map((m) => m.data.free?.knock).filter(Boolean);
  assert.ok(seen.some((k) => k.role === "mei" && /想和你合做/.test(k.text)), "TA 那台机器上问出来了");
  tell(mei, { pick: 0 });
  for (let i = 0; i < 6; i++) r.loop();
  assert.ok(r.to(qing, OP.WORLD).some((m) => m.data.part_pair?.joint), "两边都看得见手上那件");
  const g = G("pairGifts")(r.life(), C, "qing")[0], from = r.sent.length;
  tell(qing, { part: "pair", gift: g.id });
  for (let i = 0; i < 30; i++) r.loop();
  const later = r.sent.slice(from);
  assert.ok(later.some((m) => m.to && m.to.includes("sa") && JSON.stringify(m.data).includes(g.id)), "自己那台知道在做什么");
  for (const m of later) if (m.to === null || m.to.includes("sb")) assert.ok(!JSON.stringify({ ...m.data, part_home: null }).includes(`"${g.id}"`), "对门那台一个字也收不到");
}
console.log("✓ 两个人一起过自由日子：合做、打赌、搭把手、偷偷做一样");

// ---------- 街坊、上班的事也轮得到；来问的时候「听 TA 的」 ----------
{
  // 两个真人各做各的一个钟头：街坊、家里、上班这些每二十分钟总得来一回，两个人的事照样来
  const known = (s) => { G("folkSync")(s, C); for (const id in s.folk.who) for (const r of ROLES) G("folkTie")(s.folk, r, id).c = 40; return s; }; // 街坊都说得上话
  let theirs = 0, ours = 0, folk = 0;
  for (const sd of [11, 12, 13]) {
    const s = known(two(25, "guitar", "read", sd)), at = { last: 0, id: "", n: { qing: 0, mei: 0 } };
    let t = 0;
    run(s, 3600, (x) => {
      t += 0.2;
      for (const r of ROLES) if (!x.free.who[r]) start(x, r, r === "qing" ? "guitar" : "read");
      const k = x.free.knock;
      if (!k) { at.id = ""; return false; }
      if (at.id === k.id + k.role) return false;
      at.id = k.id + k.role;
      if (k.part === "pair") ours++;
      else { theirs++; if (k.part === "folk") folk++; assert.ok(t - at.last < 1200, `隔了 ${Math.round((t - at.last) / 60)} 分钟才来一回别的`); at.last = t; assert.ok(k.may || k.def.options.length !== 3, "两样的都多一样听 TA 的"); }
      G("freeAskPick")(x, C, k.role, at.n[k.role]++ % 2);
      return false;
    });
  }
  assert.ok(folk / 3 >= 2.5 && theirs / 3 >= 5 && ours / 3 >= 12, `一小时别的 ${theirs / 3} 回，两个人的 ${ours / 3} 回`);

  const put = (r = "qing") => {
    const s = known(two());
    delete s.free.knock;
    G("freeAskPut")(s, r, { id: "fa_tian_taste", who: "tian", text: "尝尝咸淡？", options: [{ label: "淡了", text: "又添了一勺盐。", mood: 6 }, { label: "正好", text: "你喝了一碗。", money: -5 }] }, "folk");
    s.persons.qing.money = 0;
    return s;
  };
  let s = put();
  const v = J(G("freeAskView")(s, C));
  assert.deepEqual(v.options.map((o) => o.split(" ")[0]), ["淡了", "正好", `听${NAMES.mei ?? s.persons.mei.name}的`]);
  pick(s, "qing", 2);
  assert.deepEqual([s.free.knock.role, s.free.knock.from], ["mei", "qing"]);
  const w = J(G("freeAskView")(s, C));
  assert.ok(w.from === "qing" && w.options.length === 2 && w.who === "tian" && w.text.endsWith("问你的主意：\n尝尝咸淡？"), "换 TA 看见，来的还是那位");
  assert.match(G("freeAskPick")(s, C, "mei", 1), /兜里不够/, "花的是来问的那个人的钱");
  s.persons.qing.needs.mood = s.persons.mei.needs.mood = 40;
  const close = s.bond.close, mei = s.persons.mei.needs.mood;
  pick(s, "mei", 0);
  assert.ok(!s.free.knock && s.free.visit.role === "qing" && /说「淡了」。又添了一勺盐。/.test(s.free.visit.text));
  assert.ok(s.persons.qing.needs.mood > 40 && s.persons.mei.needs.mood === mei, "算在来问的那个人头上");
  assert.ok(s.bond.close > close && s.pair.heed.mei === 1 && said(s, "heed")[0].to === "mei" && said(s, "heed")[0].t.includes("听了你的"));
  assert.ok(s.folk.asked.qing.fa_tian_taste !== undefined && s.folk.asked.mei.fa_tian_taste === undefined, "街坊那边记在来问的那个人名下");

  assert.equal(G("freeAskTold")("师傅听见了你昨天那段：「你来听听。」你俩都在，等你开口。", "阿蘅"), "师傅听见了阿蘅昨天那段：「你来听听。」你俩都在，等阿蘅开口。", "换 TA 看，话外头的你是来问的那个人");
  s = put(); pick(s, "qing", 2);
  assert.ok(run(s, 60, (x) => x.free.knock && !x.free.knock.from), "TA 没顾上，还给自己挑");
  assert.ok(s.free.knock.role === "qing" && s.free.knock.id === "fa_tian_taste_b" && /没顾上，你自己定。\n尝尝咸淡？$/.test(s.free.knock.def.text) && s.free.knock.def.options.length === 2);
  pick(s, "qing", 0);
  assert.equal(s.free.visit.text, "又添了一勺盐。");

  s = put(); s = J(s); pick(s, "qing", 2); s = J(s); // 存一回、再进来，还接得上
  G("freeStop")(s, "mei"); delete s.free.who.mei;
  run(s, 1);
  assert.equal(s.free.knock.role, "qing", "TA 停了手，也还给自己挑");
  s = put(); s.free.who.mei.self = true;
  assert.match(G("freeAskPick")(s, C, "qing", 2), /不在/);
  assert.ok(s.free.knock, "还能挑别的");
  console.log(`✓ 两个真人时一小时别的问话 ${(theirs / 3).toFixed(1)} 回、两个人的 ${(ours / 3).toFixed(1)} 回；听 TA 的：换 TA 挑、没顾上还回来、存档接得上`);
}

// ---------- 问话的总数：电脑陪着的时候，五条线都接着，一小时也就十来回 ----------
for (const id of ["guitar", "run"]) {
  const s = two(25, id), def = hob(id);
  G("freePick")(s, C, "mei", null);
  let last = null, n = 0;
  for (let t = 0; t < 3600; t++) {
    if (!s.free?.who.qing) def.ways.filter((w) => w.who !== "duo" && !w.near).some((w) => !G("freeDo")(s, C, "qing", id, w.id));
    if (!s.free.who.mei) G("freePick")(s, C, "mei", null);
    G("freeTick")(s, C, 3, 1, 3);
    const k = s.free.knock;
    if (k && k !== last && k.role === "qing") n++;
    last = k ?? last;
  }
  assert.ok(n >= 5 && n <= 15, `${id}：一小时问了 ${n} 回`);
}
console.log("✓ 问话的总数压得住");
