// 拉钩（docs/PROMISE.md）：每个阶段可以和对门拉一回钩，到了岁数兑不兑得上都记进长卷。
// （vm 里出来的数组和这边的 [] 不是一个 Array，deepEqual 比不了：比长度，或者先 Array.from / J）
// 钉住：内容接得上 / 哪些日子摆着钩 / 一个人伸手不算、两个人伸同一个才拉上、收得回去、一个阶段只拉一回 /
// 伸了手没人接，过了日子作罢 / by 的钩哪天够上哪天兑、at 的钩只看那个岁数那天 / 没兑上记一句、不罚 /
// 有一个先走了：等到那个岁数再说；两个人都走了当场了结 / 数回数的从拉钩那天起数 / 住在哪 /
// 还开着的钩让那几件事更容易来，没有钩乘的是 1 / 不伸手的人生里什么都没有 / 存档升级和内容修复 / 结局那一句 /
// 房间里：OP.PROMISE、WORLD 的 promise、电脑对门接钩和先伸手。
import assert from "node:assert/strict";
import { G, C, NAMES, J, fakeNakama, room } from "./harness.mjs";

const ROLES = ["qing", "mei"];
const OP = G("OP");
const P = C.promises;
const def = (id) => P.list.find((d) => d.id === id);
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age === age) return t; return -1; };
const pick = (s, r, id) => G("promisePick")(s, C, r, id);
const view = (s) => J(G("promiseView")(s, C));
const entry = (s, id) => s.promises.find((e) => e.id === id);
const logs = (s) => s.log.filter((e) => e.kind === "promise");

/** age 岁的头一天早上 */
function lifeAt(age, seed = 11) {
  const s = G("lifeCreate")(seed, C, undefined, "c92");
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  s.turn = turnAtAge(age);
  G("worldStartDay")(s, C);
  return s;
}
/** 拨到 age 岁的头一天早上，照 lifeEndDay 的先后看一眼钩。返回这一回发出去的长卷 */
function wake(s, age) {
  s.turn = turnAtAge(age);
  const out = [];
  G("promiseSync")(s, C, out);
  return out;
}
/** 两个人拉上这个钩 */
function hook(s, id) {
  assert.equal(pick(s, "qing", id).error, undefined);
  const res = pick(s, "mei", id);
  assert.ok(res.entry, `${id} 拉上了`);
  return res.entry;
}

// ---------- 0. 内容 ----------
{
  assert.ok(P && P.list.length >= 8, "至少八个钩");
  assert.deepEqual(Object.keys(P.stages).sort(), ["childhood", "middle", "teen", "young"], "童年到中年四个阶段拉钩，老了有心愿");
  for (const [st, rule] of Object.entries(P.stages)) {
    for (const homes of ["door", "apart"]) {
      const mine = P.list.filter((d) => d.stage === st && (!d.homes || d.homes === homes));
      assert.ok(mine.length >= 2 && mine.length <= 3, `${st}（${homes}）：两到三个`);
    }
    assert.equal(G("lifeTimeAt")(turnAtAge(rule.from)).stage, st, `${st}：from 落在这个阶段里`);
  }
  for (const d of P.list) {
    assert.ok(d.due > P.stages[d.stage].from, `${d.id}：拉完以后才到岁数`);
    assert.equal(G("lifeTimeAt")(turnAtAge(d.due)).age, d.due, `${d.id}：${d.due} 岁那年有日子`);
    assert.ok(d.missed || d.gone, `${d.id}：没兑上有话说`);
    for (const id of d.boost ? d.boost.events : []) assert.equal(C.events.find((e) => e.id === id).kind, "mirror", `${d.id}：给机会的得是默契事`);
  }
  assert.ok(G("LIFE_VERSION") >= 11, "拉钩占的是存档 11 版");
  assert.equal(OP.PROMISE, 34);
  assert.ok(Array.from(G("CLIENT_OPS")).includes(OP.PROMISE));
}

// ---------- 1a. 住对门的和不住一处的，摆的钩不一样（docs/BIRTH.md） ----------
{
  for (const [st, only] of [["childhood", { door: "door", apart: "tram" }], ["teen", { door: "sash", apart: "same" }]]) {
    const s = lifeAt(P.stages[st].from);
    const ids = () => J(G("promiseOffer")(s, C).list.map((d) => d.id));
    assert.ok(ids().includes(only.door) && !ids().includes(only.apart), `${st}：住对门的摆 ${only.door}`);
    s.abode = { qing: "building", mei: "villa" };
    assert.equal(G("birthNextDoor")(s), false);
    assert.ok(ids().includes(only.apart) && !ids().includes(only.door), `${st}：不住一处的摆 ${only.apart}`);
  }
}

// ---------- 1. 哪些日子摆着钩 ----------
{
  const rule = P.stages.childhood;
  const s = lifeAt(rule.from - 1);
  assert.equal(G("promiseOffer")(s, C), null, "没到岁数不摆");
  assert.equal(view(s), null, "什么都没有就不发");
  s.turn = turnAtAge(rule.from);
  const offer = G("promiseOffer")(s, C);
  assert.equal(offer.stage, "childhood");
  assert.equal(offer.left, rule.turns);
  assert.equal(offer.list.length, P.list.filter((d) => d.stage === "childhood" && d.homes !== "apart").length);
  s.turn += rule.turns - 1;
  assert.equal(G("promiseOffer")(s, C).left, 1, "最后一个日子");
  s.turn += 1;
  assert.equal(G("promiseOffer")(s, C), null, "过了日子就收了");
  s.turn = turnAtAge(65);
  assert.equal(G("promiseOffer")(s, C), null, "老了不拉钩");
  // 已经够上了的不摆：两个人小时候都去过海边了
  const t = lifeAt(rule.from);
  for (const r of ROLES) t.persons[r].flags.push("saw_sea");
  assert.ok(!Array.from(G("promiseOffer")(t, C).list).some((d) => d.id === "sea"), "都看过海了，不摆「去看一回海」");
  // 有一个不在了不摆
  const u = lifeAt(rule.from);
  u.persons.mei.alive = false;
  assert.equal(G("promiseOffer")(u, C), null);
}

// ---------- 2. 伸手、拉上、收回 ----------
{
  const s = lifeAt(P.stages.childhood.from);
  const rng0 = s.rng, mood0 = s.persons.qing.needs.mood, close0 = s.bond.close;
  assert.match(pick(s, "qing", "seventy").error, /拉不了/, "不是这个阶段的钩");
  assert.match(pick(s, "qing", "nope").error, /拉不了/);
  assert.equal(pick(s, "qing", "sea").error, undefined);
  assert.equal(entry(s, "sea").state, "asked", "一个人伸了手，还没拉上");
  assert.deepEqual(view(s).offer.pick, { qing: "sea", mei: null });
  assert.equal(view(s).open.length, 0);
  assert.equal(logs(s).length, 0, "没拉上不记长卷");
  // 对门伸了另一个：各摆各的
  assert.equal(pick(s, "mei", "door").entry, undefined);
  assert.deepEqual(view(s).offer.pick, { qing: "sea", mei: "door" });
  assert.equal(s.promises.length, 1, "伸着的手只占一条");
  // 收回去
  pick(s, "mei", null);
  assert.deepEqual(view(s).offer.pick, { qing: "sea", mei: null });
  pick(s, "qing", null);
  assert.equal(s.promises.length, 0, "两只手都收回去了，什么都没留下");
  // 一个改成对方那个：拉上了
  pick(s, "qing", "sea");
  pick(s, "mei", "door");
  const made = pick(s, "qing", "door").entry;
  assert.equal(made.kind, "promise");
  assert.equal(made.text, def("door").text, "长卷上记的是拉钩时说的那句");
  assert.deepEqual(J(made.promise), { id: "door", title: def("door").title, state: "made", due: 30, by: false, made: P.stages.childhood.from });
  const e = entry(s, "door");
  assert.equal(e.state, "open");
  assert.equal(e.madeTurn, s.turn);
  assert.equal(e.dueAge, 30);
  assert.deepEqual(J(e.pick), { qing: "door", mei: "door" });
  assert.equal(s.promises.length, 1);
  assert.equal(G("promiseOffer")(s, C), null, "这个阶段拉过了，不再摆");
  assert.match(pick(s, "qing", "sea").error, /没有钩/);
  assert.equal(view(s).offer, null);
  assert.deepEqual(view(s).open, [{ id: "door", title: def("door").title, how: def("door").how, due: 30, by: false, made: P.stages.childhood.from }]);
  // 拉钩本身什么都不动：不吃随机数，不长心情，不长亲近
  assert.equal(s.rng, rng0);
  assert.equal(s.persons.qing.needs.mood, mood0);
  assert.equal(s.bond.close, close0);
  // 下一个阶段还能再拉一回
  s.turn = turnAtAge(P.stages.teen.from);
  assert.equal(G("promiseOffer")(s, C).stage, "teen");
  hook(s, "sash");
  assert.equal(s.promises.filter((x) => x.state === "open").length, 2);
  assert.deepEqual(J(G("lifeUpgrade")(J(s))), [], "存档往返不用再升");
}

// ---------- 3. 伸了手没人接：过了日子作罢 ----------
{
  const s = lifeAt(P.stages.childhood.from);
  pick(s, "qing", "best");
  let out = wake(s, P.stages.childhood.from + 1);
  assert.equal(entry(s, "best").state, "asked", "摆钩的日子里一直伸着");
  s.turn = turnAtAge(P.stages.childhood.from) + P.stages.childhood.turns;
  out = [];
  G("promiseSync")(s, C, out);
  assert.equal(entry(s, "best").state, "skipped");
  assert.equal(out.length, 0, "没拉上的不记长卷");
  assert.equal(G("promiseEndingText")(s), "", "没拉上的不算拉过");
  // 下一个阶段照样摆
  s.turn = turnAtAge(P.stages.teen.from);
  assert.ok(G("promiseOffer")(s, C));
}

// ---------- 4. by 的钩：哪天够上哪天兑 ----------
{
  const s = lifeAt(P.stages.childhood.from);
  hook(s, "sea");
  assert.equal(wake(s, 12).length, 0, "还没够上，也没到岁数：不动");
  assert.equal(entry(s, "sea").state, "open");
  for (const r of ROLES) s.persons[r].flags.push("saw_sea");
  const mood0 = { qing: s.persons.qing.needs.mood, mei: s.persons.mei.needs.mood }, close0 = s.bond.close, mem0 = s.memories.length, rng0 = s.rng;
  const out = wake(s, 13);
  assert.equal(out.length, 1);
  assert.equal(out[0].kind, "promise");
  assert.equal(out[0].text, def("sea").kept);
  assert.equal(out[0].age, 13, "记在兑上的那一天");
  assert.deepEqual(J(out[0].promise), { id: "sea", title: def("sea").title, state: "kept", due: 30, by: true, made: P.stages.childhood.from });
  assert.equal(entry(s, "sea").state, "kept");
  assert.equal(entry(s, "sea").keptTurn, s.turn);
  for (const r of ROLES) assert.equal(s.persons[r].needs.mood, Math.min(100, mood0[r] + P.mood), "兑上了，心情好一截");
  assert.ok(s.bond.close > close0 && s.bond.close <= close0 + P.close, "亲近一点（越亲近涨得越慢，growth.ts 的规矩）");
  assert.equal(s.memories.length, mem0 + 1);
  assert.equal(s.memories.at(-1).title, def("sea").memory);
  assert.equal(s.memories.at(-1).eventId, "promise_sea");
  assert.equal(s.rng, rng0, "兑钩不吃随机数");
  assert.equal(s.log.at(-1), out[0], "长卷里也有这一条");
  assert.equal(wake(s, 30).length, 0, "兑过了，到岁数不再记");
  assert.equal(G("promiseEndingText")(s), "两个人拉过一回钩，兑上了。\n");
  // 青年的「攒够假去看海」：小时候那个钩拉上了（开着或兑上了）就不摆
  s.turn = turnAtAge(P.stages.young.from);
  assert.ok(!Array.from(G("promiseOffer")(s, C).list).some((d) => d.id === "seaback"));
}
{
  // 到了岁数没够上：记一句，不罚
  const s = lifeAt(P.stages.childhood.from);
  hook(s, "sea");
  s.persons.qing.flags.push("saw_sea"); // 只有一个人去过
  wake(s, 29);
  assert.equal(entry(s, "sea").state, "open");
  const before = J({ p: s.persons, b: s.bond, m: s.memories.length });
  const out = wake(s, 30);
  assert.equal(out.length, 1);
  assert.equal(out[0].text, def("sea").missed);
  assert.equal(out[0].promise.state, "missed");
  assert.equal(out[0].promise.gone, undefined);
  assert.equal(entry(s, "sea").state, "missed");
  assert.deepEqual(J({ p: s.persons, b: s.bond, m: s.memories.length }), before, "没兑上什么都不扣");
  assert.equal(G("promiseEndingText")(s), "两个人拉过一回钩，没兑上。\n");
}

// ---------- 5. at 的钩：只看那个岁数那天 ----------
{
  const s = lifeAt(P.stages.childhood.from);
  hook(s, "best");
  s.bond.close = 95;
  assert.equal(wake(s, 17).length, 0, "早够上了也得等到那天");
  s.bond.close = def("best").keep.minClose - 1;
  const out = wake(s, 18);
  assert.equal(out[0].text, def("best").missed, "到了那天差一点：没兑上");
  const t = lifeAt(P.stages.childhood.from);
  hook(t, "best");
  t.bond.close = def("best").keep.minClose;
  assert.equal(wake(t, 18)[0].text, def("best").kept);
}

// ---------- 6. 人不齐了 ----------
{
  // 有一个先走了：等到那个岁数（留下的那个人那天想起来）
  const s = lifeAt(P.stages.middle.from);
  hook(s, "sixty");
  s.bond.close = 90;
  s.persons.mei.alive = false;
  assert.equal(wake(s, 57).length, 0, "还没到六十：先不提");
  const out = wake(s, 60);
  assert.equal(out[0].text, def("sixty").gone);
  assert.equal(out[0].promise.state, "missed");
  assert.equal(out[0].promise.gone, true);
  // 这个钩没写自己的 gone：用最上面那句
  const t = lifeAt(P.stages.middle.from);
  hook(t, "meal");
  t.persons.qing.alive = false;
  assert.equal(wake(t, 60)[0].text, P.gone);
  // 两个人都走了，钩还开着：当场了结（结局之前）
  const u = lifeAt(P.stages.middle.from);
  hook(u, "seventy");
  u.persons.qing.alive = false;
  u.persons.mei.alive = false;
  const end = wake(u, 39);
  assert.equal(end[0].text, P.gone);
  assert.equal(end[0].promise.gone, true);
  assert.equal(entry(u, "seventy").state, "missed");
  // 都好好的：七十岁那天兑上
  const v = lifeAt(P.stages.middle.from);
  hook(v, "seventy");
  assert.equal(wake(v, 65).length, 0);
  assert.equal(wake(v, 70)[0].text, def("seventy").kept);
}

// ---------- 7. 数回数的：从拉钩那天起数 ----------
{
  const s = lifeAt(P.stages.teen.from);
  const tg = (turn) => { const e = G("lifeEntry")(s, "together", "一块儿"); e.turn = turn; s.log.push(e); };
  for (let i = 0; i < 20; i++) tg(s.turn - 1); // 拉钩以前搭过的伴不算
  assert.ok(Array.from(G("promiseOffer")(s, C).list).some((d) => d.id === "walk"), "以前搭过多少回都照样摆");
  hook(s, "walk");
  const need = def("walk").keep.together;
  for (let i = 0; i < need - 1; i++) tg(s.turn);
  assert.equal(wake(s, P.stages.teen.from + 1).length, 0, "差一回");
  tg(s.turn);
  assert.equal(wake(s, P.stages.teen.from + 2)[0].text, def("walk").kept);
}

// ---------- 8. 住在哪 ----------
{
  // 都还住在楼里
  const s = lifeAt(P.stages.childhood.from);
  hook(s, "door");
  assert.equal(wake(s, 30)[0].text, def("door").kept);
  // 有一个三十岁安家搬走了
  const t = lifeAt(P.stages.childhood.from);
  hook(t, "door");
  t.persons.mei.flags.push("home_own");
  t.turn = turnAtAge(30);
  assert.equal(G("worldHomeBed")(t, C, "mei").scene, "newhome");
  assert.equal(wake(t, 30)[0].text, def("door").missed);
  // 「谁也不走远」：搬去新家不算走远，去了外地才算
  const far = C.tracks.find((tr) => tr.duty && C.map.scenes.find((sc) => sc.id === C.map.spots.find((sp) => sp.id === tr.duty.spot).scene).far);
  assert.ok(far, "内容里有在外地的路");
  const u = lifeAt(P.stages.teen.from);
  hook(u, "near");
  assert.equal(wake(u, 19)[0].text, def("near").kept, "都在家：兑上了");
  assert.equal(G("promiseHolds")(u, C, def("near"), 0), true);
  u.turn = turnAtAge(19);
  const real = G("worldHomeBed")(u, C, "qing");
  assert.equal(C.map.scenes.find((sc) => sc.id === real.scene).far, false);
}

// ---------- 9. 还开着的钩给机会；没有钩乘的是 1 ----------
{
  const s = lifeAt(P.stages.childhood.from);
  for (const id of def("sea").boost.events) assert.equal(G("promiseBoost")(s, C, id), 1, "没拉钩：权重不动");
  pick(s, "qing", "sea");
  assert.equal(G("promiseBoost")(s, C, "out_sea_1"), 1, "只伸了手不算");
  pick(s, "mei", "sea");
  for (const id of def("sea").boost.events) assert.equal(G("promiseBoost")(s, C, id), def("sea").boost.x);
  assert.equal(G("promiseBoost")(s, C, "out_village_1"), 1, "别的事不动");
  for (const r of ROLES) s.persons[r].flags.push("saw_sea");
  wake(s, 12);
  assert.equal(G("promiseBoost")(s, C, "out_sea_1"), 1, "兑上了就不再给");
}

// ---------- 10. 不伸手的人生：什么都没有 ----------
{
  // 影子替两个人过完一辈子（谁也不发 PROMISE）：存档里一个钩都没有，长卷里没有一条 promise，结局里没有那一句
  const s = G("lifeCreate")(5, C, undefined, "c92");
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  const online = { qing: false, mei: false };
  let guard = 0, offered = 0;
  while (s.phase !== "ended" && guard++ < 400000) {
    if (G("promiseOffer")(s, C)) offered++;
    G("worldAdvance")(s, C, 0.1, online);
    if (s.world && s.world.event) {
      const pe = s.world.event;
      for (const r of pe.roles) {
        if (s.world.event !== pe) break;
        if (!pe.choices[r]) G("worldChoose")(s, C, r, G("lifeShadowChoose")(s, C, r, pe.eventId), false);
      }
    }
  }
  assert.equal(s.phase, "ended");
  assert.ok(offered > 0, "这一辈子里摆过钩");
  assert.equal(s.promises.length, 0);
  assert.equal(logs(s).length, 0);
  assert.ok(!s.log.at(-1).text.includes("拉过"));
}

// ---------- 11. 存档升级、内容修复 ----------
{
  const s = lifeAt(P.stages.childhood.from);
  const old = J(s);
  delete old.promises;
  old.version = 10;
  assert.deepEqual(J(G("lifeUpgrade")(old)), ["v10→v11", "v11→v12"]);
  assert.equal(old.promises.length, 0);
  assert.equal(old.version, G("LIFE_VERSION"));
  assert.equal(G("promiseOffer")(old, C).stage, "childhood", "升上来的旧存档到了日子照样拉得了");
  // 内容里已经没有的钩：作罢，不抛错；兑过的留着
  hook(s, "sea");
  s.promises = Array.from(s.promises).concat([
    { id: "gone_one", stage: "teen", madeTurn: 40, dueAge: 24, title: "没了的钩", pick: { qing: "gone_one", mei: "gone_one" }, state: "open" },
    { id: "gone_two", stage: "young", madeTurn: 50, dueAge: 30, title: "", pick: { qing: "gone_two" }, state: "asked" },
    { id: "gone_three", stage: "middle", madeTurn: 60, dueAge: 60, title: "兑过的", pick: {}, state: "kept", keptTurn: 66 },
  ]);
  const notes = [];
  G("promiseRepair")(s, C, notes);
  assert.equal(notes.length, 2);
  assert.equal(entry(s, "gone_one").state, "skipped");
  assert.equal(entry(s, "gone_two").state, "skipped");
  assert.equal(entry(s, "gone_three").state, "kept");
  assert.equal(entry(s, "sea").state, "open");
  assert.ok(Array.from(G("lifeRepair")(J(s), C)).every((n) => !n.includes("promise")), "修过的不再报");
  assert.doesNotThrow(() => wake(s, 60));
  assert.doesNotThrow(() => view(s));
}

// ---------- 12. 结局那一句 ----------
{
  const s = lifeAt(P.stages.childhood.from);
  const st = (...states) => { s.promises = states.map((state, i) => ({ id: "x" + i, stage: "teen", madeTurn: 1, dueAge: 20, title: "", pick: {}, state })); return G("promiseEndingText")(s); };
  assert.equal(st(), "");
  assert.equal(st("skipped", "asked"), "");
  assert.equal(st("kept", "kept", "kept"), "两个人拉过的三回钩，都兑上了。\n");
  assert.equal(st("missed", "missed"), "两个人拉过两回钩，一回也没兑上。\n");
  assert.equal(st("kept", "missed", "kept", "skipped"), "两个人拉过三回钩，兑上了两回。\n");
  // 街坊记住的事「说话算话」（remembered.yaml 的 r_promises）：兑上两回以上、一回没落空，人生结束时打 x_promises_kept（legacy.ts）
  const told = (...states) => { st(...states); s.persons.qing.flags = s.persons.qing.flags.filter((f) => f !== "x_promises_kept"); s.persons.mei.flags = s.persons.mei.flags.filter((f) => f !== "x_promises_kept"); G("legacyDerive")(s); return s.persons.qing.flags.includes("x_promises_kept") && s.persons.mei.flags.includes("x_promises_kept"); };
  assert.equal(told("kept", "kept"), true, "兑上两回");
  assert.equal(told("kept", "kept", "open", "skipped"), true, "还开着的、没拉成的不碍事");
  assert.equal(told("kept"), false, "一回是碰巧");
  assert.equal(told("kept", "kept", "missed"), false, "有一回没兑上就不算");
  assert.equal(told(), false);
  assert.ok(C.remembered.some((r) => r.id === "r_promises" && r.requires.flags.includes("x_promises_kept")), "街坊记住的事里有这一条");
}

// ---------- 13. 房间里：消息、WORLD、电脑对门 ----------
{
  const TICK = G("TICK_RATE");
  const { nk, rpc } = fakeNakama();
  const ME = "user-vow";
  const made = rpc("rpcLifelineCreate", ME, { name: "小满", solo: true });
  const opened = rpc("rpcLifelineOpen", ME, { lifelineId: made.lifelineId });
  const r = room(nk, opened.matchId);
  const me = { userId: ME, sessionId: "s-vow", username: "me", node: "n" };
  assert.ok(r.attempt(me, { protocol: String(G("PROTOCOL_VERSION")) }).accept);
  r.join([me]);
  for (let i = 0; i < 12 * TICK; i++) r.loop();
  r.loop([r.msg(me, OP.ROLL, { confirm: true })]);
  assert.equal(r.life().phase, "life");
  const world = () => { let w = {}; for (const m of r.to(me, OP.WORLD)) w = { ...w, ...m.data }; return w; };
  r.loop();
  assert.equal(world().promise, null, "三岁：没有钩");
  // 拨到八岁那天
  const life = r.life();
  life.turn = turnAtAge(P.stages.childhood.from);
  G("worldStartDay")(life, C);
  life.world.fate = { mirror: null, qing: null, mei: null };
  life.bond.close = 100;
  const real = Math.random;
  try {
    Math.random = () => 0.5; // 今天 TA 不先伸手（0.5 > ask），接钩时肯跟（0.5 < yes + 亲近）
    for (let i = 0; i < 3; i++) r.loop();
    assert.equal(world().promise.offer.stage, "childhood");
    assert.deepEqual(world().promise.offer.pick, { qing: null, mei: null });
    r.loop([r.msg(me, OP.PROMISE, { id: "nope" })]);
    assert.match(r.to(me, OP.ERROR).at(-1).data.message, /拉不了/);
    r.loop([r.msg(me, OP.PROMISE, { id: "sea" })]);
    r.loop();
    assert.equal(world().promise.offer.pick.qing, "sea");
    // TA 看几秒，跟你拉同一个
    let got = null;
    for (let i = 0; i < 12 * TICK && !got; i++) {
      r.loop();
      got = r.to(me, OP.LOG).flatMap((m) => m.data.entries).find((e) => e.kind === "promise");
    }
    assert.ok(got, "TA 接了钩，长卷发下来了");
    assert.equal(got.promise.id, "sea");
    assert.equal(got.promise.state, "made");
    assert.equal(r.life().promises[0].state, "open");
    for (let i = 0; i < 3; i++) r.loop();
    assert.equal(world().promise.offer, null);
    assert.equal(world().promise.open[0].id, "sea");
    assert.equal(world().actors.mei.say.k, "vow_yes", "接钩的时候说了一句");
    // 快照里带着拉过的钩（重进房间的人看得见）
    assert.equal(G("snapshot")(r.state, "qing").life.promises[0].id, "sea");
  } finally { Math.random = real; }
}
{
  // 你一直不伸手：有的日子 TA 先伸；TA 不肯跟的时候伸另一个，你坚持 TA 就依你
  const TICK = 10;
  const mk = () => {
    const s = lifeAt(P.stages.childhood.from);
    s.world.fate = { mirror: null, qing: null, mei: null };
    return { s, pal: G("palNew")("mei", TICK) };
  };
  const said = []; // 伸手那一跳说的是哪一类话（后面再开口约人会把它盖掉）
  const run = (s, pal, secs, roll) => {
    const real = Math.random;
    const sent = [];
    said.length = 0;
    Math.random = () => roll;
    try {
      for (let i = 0; i < secs * TICK; i++) for (const o of G("palThink")(pal, s, C, TICK)) if (o.op === OP.PROMISE) { sent.push(o.body.id); said.push(pal.say && pal.say.k); assert.equal(pick(s, "mei", o.body.id).error, undefined); }
    } finally { Math.random = real; }
    return sent;
  };
  const a = mk();
  assert.equal(run(a.s, a.pal, 30, 0.9).length, 0, "今天不想伸手（0.9 > ask）就不伸");
  const b = mk();
  const asked = run(b.s, b.pal, 30, 0.1);
  assert.equal(asked.length, 1, "先伸手，一天只伸一回");
  assert.equal(view(b.s).offer.pick.mei, asked[0]);
  assert.deepEqual(said, ["vow_ask"]);
  assert.ok(pick(b.s, "qing", asked[0]).entry, "你接了：拉上了");
  // 最后一个日子多半会伸
  const c = mk();
  c.s.turn += P.stages.childhood.turns - 1;
  assert.equal(run(c.s, c.pal, 30, 0.7).length, 1);
  // 不肯跟：伸另一个；你不改，过一会儿依你
  const d = mk();
  d.s.bond.close = 0;
  pick(d.s, "qing", "door");
  const first = run(d.s, d.pal, 6, 0.99);
  assert.equal(first.length, 1);
  assert.notEqual(first[0], "door", "TA 想拉的是另一个");
  assert.deepEqual(said, ["vow_other"]);
  assert.equal(d.s.promises[0].state, "asked");
  assert.equal(view(d.s).offer.pick.qing, "door");
  const then = run(d.s, d.pal, 15, 0.99);
  assert.deepEqual(then, ["door"], "你坚持，TA 依你");
  assert.deepEqual(said, ["vow_yes"]);
  assert.equal(entry(d.s, "door").state, "open");
  // 自动驾驶的座位不伸手
  const e = mk();
  e.pal.hands = true;
  pick(e.s, "qing", "door");
  assert.equal(run(e.s, e.pal, 30, 0.1).length, 0);
}

// ---------- 路票上提一句：走了会破掉哪个还开着的钩 ----------
{
  const gate = (s, id) => { s.world.event = { eventId: id, kind: "milestone", roles: ["qing", "mei"], choices: {}, shadow: [] }; return J(G("promiseWarns")(s, C) ?? null); };
  const s = lifeAt(18);
  const uni = C.events.find((e) => e.id !== "m_wed" && e.kind === "milestone" && e.age === 18);
  const away = J(uni.options.filter((o) => (o.effects.flags || []).some((f) => ["uni_away", "uni_abroad", "army"].includes(f))).map((o) => o.id).sort());
  assert.ok(away.length, "十八岁那道关得有去外地的路");
  assert.equal(gate(s, uni.id), null, "没拉过钩不提");
  const made = (id) => [{ id, stage: def(id).stage, madeTurn: 0, dueAge: def(id).due, title: def(id).title, pick: { qing: id, mei: id }, state: "open" }];
  s.promises = made("near");
  const warn = gate(s, uni.id);
  assert.deepEqual(Object.keys(warn.qing).sort(), away, "去外地的每一条都提，留下的都不提");
  assert.equal(warn.mei[away[0]], def("near").title);
  s.promises = [{ ...made("near")[0], state: "kept" }];
  assert.equal(gate(s, uni.id), null, "已经兑上的不提");
  s.promises = made("sixty");
  assert.equal(gate(s, uni.id), null, "和住在哪没关系的钩不提");
  s.promises = made("near");
  s.persons.qing.flags.push("uni_away");
  assert.equal(gate(s, uni.id)?.qing, undefined, "早就破了的，不赖这一回");
  console.log("✓ 路票上提一句会破掉哪个钩：只提住处那几个 / 兑上的、早破了的不提");
}

console.log("promise.test ✓");
