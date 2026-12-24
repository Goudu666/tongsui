// 心愿（docs/WISH.md）：六十岁以后心里搁着的几桩事。
// 钉住：内容接得上（每桩都有地方做、够得着）/ 六十岁那天早上才有、同一个种子抽的是同一批、不吃随机数 /
// 一段只记一回 / 和对门的那桩得搭伴，对门后到也算，对门不在了一个人也算 /
// 了了：标记、心情、长卷、共同回忆、再冒出一桩（到 most 为止）/ 整段押上也记 /
// 纸带：关口还在前头时挂在关口上，过完了摆心愿；lifeGoal（影子、机器人用的）不变 / 收工页 / 结局里那一段 / 旧存档第二天补上。
import assert from "node:assert/strict";
import { G, C, NAMES, J } from "./harness.mjs";

const ROLES = ["qing", "mei"];
const SLOTS = G("SLOTS");
const W = C.wishes;
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age === age) return t; return -1; };
const act = (id) => C.map.actions.find((a) => a.id === id);
const spot = (id) => C.map.spots.find((sp) => sp.id === id);
const wish = (id) => W.list.find((d) => d.id === id);
const scene = (id) => C.map.scenes.find((sc) => sc.id === id);
function at(s, r, id) { const a = s.world.actors[r]; a.x = spot(id).at[0]; a.y = spot(id).at[1]; }

/** age 岁那天（歇着的日子，没有日程挡着），停在第 slot 段 */
function dayAt(age, slot, seed = 11) {
  const s = G("lifeCreate")(seed, C, undefined, "c92");
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  s.turn = turnAtAge(age);
  G("worldStartDay")(s, C);
  const w = s.world;
  w.fate = { mirror: null, qing: null, mei: null };
  w.rest = true;
  w.slot = slot;
  w.minute = SLOTS[slot][0];
  for (const r of ROLES) {
    const p = s.persons[r];
    p.stats = { body: 5, mind: 5, charm: 5, luck: 5 };
    p.needs = { hunger: 80, energy: 90, mood: 60, clean: 80 };
    p.money = 50;
  }
  return s;
}
const give = (s, r, ...ids) => { s.persons[r].wishes = ids.map((id) => ({ id, n: 0 })); };
const mine = (s, r, id) => s.persons[r].wishes.find((x) => x.id === id);
const doIt = (s, r, sp, a) => G("worldAct")(s, C, r, sp, true, a);
/** 下一段（钟拨到下一段的开头，定了的撤掉） */
function nextSlot(s) {
  const w = s.world;
  w.slot += 1;
  w.minute = SLOTS[w.slot][0];
  w.ready = {};
  w.runs = {};
  for (const r of ROLES) { const a = w.actors[r]; a.spent = 0; delete a.spentSlot; a.action = null; }
}

// ---------- 0. 内容：每桩心愿都够得着 ----------
{
  assert.ok(W && W.list.length >= 16, "心愿至少十六桩");
  assert.ok(W.first >= 2 && W.most >= W.first && W.specific >= 1 && W.specific < W.first, "头一回几桩、最多几桩、其中几桩从这辈子里来");
  assert.equal(W.fromAge, 60, "六十岁那天早上");
  const open = W.list.filter((d) => !d.any.length);
  assert.ok(open.length >= W.most, "谁都可能有的要够一个人抽满");
  assert.ok(open.some((d) => d.pair), "谁都可能有的里头得有一桩是和对门的");
  for (const d of W.list) {
    assert.ok(d.need >= 2 && d.need <= 4, `${d.id}：两回到四回`);
    assert.ok(!/[他她]/.test(d.title + d.from + d.done + (d.alone || "") + d.left), `${d.id}：不写他她`);
    assert.equal(!!d.alone, d.pair, `${d.id}：和对门的那桩才有「一个人了了」那一句`);
    let lasting = false;
    for (const id of d.acts) {
      const a = act(id);
      assert.ok(a && !a.quick && !a.sleep && !a.duty, `${d.id}.${id}：得是一件正经做的事`);
      if (d.pair) assert.ok(a.together, `${d.id}.${id}：和对门的那桩得是能搭伴的事`);
      const spots = C.map.spots.filter((sp) => sp.actions.includes(id) && !scene(sp.scene).far);
      assert.ok(spots.length > 0, `${d.id}.${id}：得摆在不出远门就到得了的点位上`);
      const rq = a.requires || {};
      if ((rq.minAge || 0) <= W.fromAge && rq.maxAge === undefined && !(rq.flags || []).some((f) => !d.any.includes(f))) lasting = true;
    }
    assert.ok(lasting, `${d.id}：至少有一样事八十岁以后还做得了`);
  }
}

// ---------- 1. 六十岁那天早上才有；同一个种子同一批；不吃随机数 ----------
{
  const young = dayAt(55, 1);
  const none = [];
  G("wishSync")(young, C, none);
  assert.equal(none.length, 0, "五十五岁：还没有");
  assert.equal(young.persons.qing.wishes, undefined);
  assert.equal(G("wishGoal")(young, C, "qing"), null);

  const s = dayAt(60, 1);
  s.persons.qing.flags = s.persons.qing.flags.concat(["p_pigeon", "pingshu", "erhu"]);
  const rng = JSON.stringify(s.rng);
  const out = [];
  G("wishSync")(s, C, out);
  assert.equal(JSON.stringify(s.rng), rng, "抽心愿不吃随机数：原来每个种子的人生一步不差");
  assert.equal(out.length, 2, "一人一条长卷");
  for (const r of ROLES) {
    const ws = s.persons[r].wishes;
    assert.equal(ws.length, W.first, `${r}：头一回 ${W.first} 桩`);
    assert.ok(ws.every((x) => x.n === 0 && x.done === undefined));
    assert.ok(ws.some((x) => wish(x.id).pair), `${r}：至少一桩是和对门的`);
    assert.equal(new Set(ws.map((x) => x.id)).size, ws.length, "不重样");
  }
  const own = s.persons.qing.wishes.filter((x) => wish(x.id).any.length);
  assert.equal(own.length, W.specific, `从这辈子里来的正好 ${W.specific} 桩（身上有三桩的由头）`);
  for (const x of own) assert.ok(wish(x.id).any.some((f) => s.persons.qing.flags.includes(f)), `${x.id}：身上有它的由头`);
  assert.ok(s.persons.mei.wishes.every((x) => !wish(x.id).any.length || wish(x.id).any.some((f) => s.persons.mei.flags.includes(f))), "没有由头的不会得那一桩");
  const e = out.find((x) => x.wish.role === "qing");
  assert.equal(e.kind, "wish");
  assert.equal(e.text, "青心里还搁着三桩事。");
  assert.deepEqual(J(e.wish.new.map((x) => x.id)), J(s.persons.qing.wishes.map((x) => x.id)));
  assert.ok(e.wish.new.every((x) => x.title && x.from), "卡片上要写哪一桩、从哪儿来");
  assert.ok(s.log.includes(e), "记进长卷");

  // 再来一回：一样的种子、一样的标记，抽的是同一批
  const s2 = dayAt(60, 1);
  s2.persons.qing.flags = s2.persons.qing.flags.concat(["p_pigeon", "pingshu", "erhu"]);
  G("wishSync")(s2, C, []);
  assert.deepEqual(J(s2.persons.qing.wishes), J(s.persons.qing.wishes), "同一个种子同一批");
  // 换个种子：不都一样（谁都可能有的那几桩按种子排先后）
  const seen = new Set();
  for (let seed = 1; seed <= 8; seed++) { const sx = dayAt(60, 1, seed); G("wishSync")(sx, C, []); seen.add(sx.persons.qing.wishes.map((x) => x.id).join()); }
  assert.ok(seen.size >= 4, "八个种子至少四种抽法：" + seen.size);

  // 有了就不再抽
  const again = [];
  G("wishSync")(s, C, again);
  assert.equal(again.length, 0, "第二天早上不再抽");
  // 旧存档：六十五岁的人没有 wishes，下一个早上补上；走了的人不补
  const old = dayAt(65, 1);
  old.persons.mei.alive = false;
  const late = [];
  G("wishSync")(old, C, late);
  assert.equal(late.length, 1);
  assert.equal(old.persons.qing.wishes.length, W.first);
  assert.equal(old.persons.mei.wishes, undefined);
}

// ---------- 2. 一个人的那桩：做一回记一回，一段只记一回 ----------
{
  const s = dayAt(65, 1);
  give(s, "qing", "choir", "book", "chess");
  at(s, "qing", "pavilion_choir");
  const r1 = doIt(s, "qing", "pavilion_choir", "choir");
  assert.equal(r1.error, null);
  assert.equal(mine(s, "qing", "choir").n, 1, "唱了一回");
  assert.deepEqual(J(s.world.actors.qing.did.tp), [1, wish("choir").need, "心愿"], "头上飘「心愿 1/2」");
  assert.ok(!r1.logs, "没了的时候不发长卷");
  // 同一段里再唱一回：不记
  s.world.actors.qing.spent = 0;
  delete s.world.ready.qing;
  assert.equal(doIt(s, "qing", "pavilion_choir", "choir").error, null);
  assert.equal(mine(s, "qing", "choir").n, 1, "一段只记一回");
  assert.ok(!s.world.actors.qing.did.tp, "没记数就不飘");
  // 不相干的事：一桩都不动
  nextSlot(s);
  at(s, "qing", "chess_table");
  assert.equal(doIt(s, "qing", "chess_table", "chess").error, null);
  assert.equal(mine(s, "qing", "chess").n, 0, "和对门的那桩，一个人下不算");
  assert.equal(mine(s, "qing", "book").n, 0);
}

// ---------- 3. 和对门的那桩：搭伴才算；对门后到，先做的那一回补上 ----------
{
  const s = dayAt(65, 2);
  give(s, "qing", "chess", "book", "choir");
  give(s, "mei", "chess", "lake", "poem");
  at(s, "qing", "chess_table");
  assert.equal(doIt(s, "qing", "chess_table", "chess").error, null);
  assert.equal(mine(s, "qing", "chess").n, 0, "对门还没来：不算");
  assert.deepEqual(J(s.world.actors.qing.did.tp), [0, 2, "等对门一块儿"], "头上飘一句：差的是对门");
  at(s, "mei", "chess_table");
  assert.equal(doIt(s, "mei", "chess_table", "chess").error, null);
  assert.equal(mine(s, "mei", "chess").n, 1, "后到的这一回算搭伴");
  assert.equal(mine(s, "qing", "chess").n, 1, "先做的那一回也补上");
  assert.deepEqual(J(s.world.actors.qing.did.tp), [1, 2, "心愿"], "补上的那一下也飘");
  // 下一段两个人再下一盘：都了了
  nextSlot(s);
  const mood0 = s.persons.qing.needs.mood, close0 = s.bond.close, mem0 = s.memories.length;
  assert.equal(doIt(s, "qing", "chess_table", "chess").error, null);
  const r = doIt(s, "mei", "chess_table", "chess");
  assert.equal(r.error, null);
  for (const role of ROLES) {
    const p = s.persons[role];
    assert.equal(mine(s, role, "chess").done, 65, `${role}：了了，记着是哪年`);
    assert.ok(p.flags.includes("wish_chess"), "打上标记");
    assert.equal(p.wishes.length, W.first + 1, "了了一桩，心里又冒出一桩");
    assert.equal(p.wishes[p.wishes.length - 1].n, 0);
  }
  assert.ok(s.persons.qing.needs.mood > mood0, "心情好一截");
  assert.ok(s.bond.close > close0, "和对门一块儿了的：更近");
  const mems = s.memories.slice(mem0).filter((m) => m.eventId === "wish_chess");
  assert.equal(mems.length, 2, "两个人各了各的那一桩，各记一段");
  assert.equal(mems[0].title, wish("chess").memory);
  const logs = r.logs.filter((e) => e.kind === "wish");
  assert.equal(logs.length, 2, "两个人了了的那两条都当场发出去（先做的那条跟着后到的这一下）");
  const eq = logs.find((e) => e.wish.role === "qing");
  assert.equal(eq.text, wish("chess").done);
  assert.equal(eq.wish.id, "chess");
  assert.deepEqual(J(eq.wish.count), [1, W.first + 1]);
  assert.equal(eq.wish.new.length, 1, "卡片上写得出新冒出来的是哪一桩");
  assert.ok(!eq.wish.alone);
  assert.equal(s.world.actors.mei.did.tie.f, "wish_chess", "头上飘印");
  assert.equal(s.world.actors.mei.did.tie.k, "心愿");
  assert.equal(s.log.filter((e) => e.kind === "wish" && e.wish.id === "chess").length, 2, "长卷里一人一条");
}

// ---------- 4. 到 most 桩为止；从这辈子里来的先冒出来 ----------
{
  const s = dayAt(65, 1);
  s.persons.qing.flags = s.persons.qing.flags.concat(["p_pigeon"]);
  give(s, "qing", "choir", "book", "chess");
  const finish = (id) => {
    const d = wish(id);
    const p = s.persons.qing;
    p.wishes = p.wishes.map((x) => (x.id === id ? { id, n: d.need - 1 } : x));
    const sp = C.map.spots.find((x) => x.actions.includes(d.acts[0]) && !scene(x.scene).far);
    at(s, "qing", sp.id);
    s.world.slot = SLOTS.findIndex((sl) => { const h = (act(d.acts[0]).requires || {}).hours; return !h || (sl[0] >= h[0] && sl[0] < h[1]); });
    s.world.minute = SLOTS[s.world.slot][0];
    s.world.ready = {};
    s.world.actors.qing.spent = 0;
    const r = doIt(s, "qing", sp.id, d.acts[0]);
    assert.equal(r.error, null, id + "：" + r.error);
    assert.ok(mine(s, "qing", id).done !== undefined, id + " 了了");
    return r.logs.find((e) => e.kind === "wish");
  };
  const e1 = finish("choir");
  assert.equal(s.persons.qing.wishes.length, 4);
  assert.equal(e1.wish.new[0].id, "pigeon", "再冒出来的先是这辈子留下的");
  const e2 = finish("book");
  assert.equal(s.persons.qing.wishes.length, W.most);
  s.turn += 1; // 换一天（同一段的戳不撞）
  const e3 = finish("pigeon");
  assert.equal(s.persons.qing.wishes.length, W.most, `最多 ${W.most} 桩`);
  assert.ok(!e3.wish.new, "满了就不再冒");
  assert.deepEqual(J(e3.wish.count), [3, W.most]);
  assert.ok(e2.wish.count[0] === 2);
  assert.equal(new Set(s.persons.qing.wishes.map((x) => x.id)).size, W.most, "不重样");
}

// ---------- 5. 对门不在了：和对门的那桩一个人也能了，写的是另一句，不记共同回忆 ----------
{
  const s = dayAt(75, 2);
  give(s, "qing", "chess", "book", "choir");
  s.persons.qing.wishes = [{ id: "chess", n: 1 }, { id: "book", n: 0 }, { id: "choir", n: 0 }];
  s.persons.mei.alive = false;
  const mem0 = s.memories.length;
  at(s, "qing", "chess_table");
  const r = doIt(s, "qing", "chess_table", "chess");
  assert.equal(r.error, null);
  const st = mine(s, "qing", "chess");
  assert.ok(st.done === 75 && st.alone === true, "一个人了了");
  const e = r.logs.find((x) => x.kind === "wish");
  assert.equal(e.text, wish("chess").alone, "写的是一个人的那一句");
  assert.equal(e.wish.alone, true);
  assert.equal(s.memories.length, mem0, "不记共同回忆");
  const g = G("wishGoal")(s, C, "qing");
  assert.ok(!g.lines.some((l) => l.by.includes("和对门")), "纸带上不再写「和对门」");
}

// ---------- 5½. TA 先走了，心里还有没了的：接过来一桩，接着往下做 ----------
{
  const s = dayAt(75, 2);
  s.persons.mei.wishes = [{ id: "tea", n: 0 }, { id: "chess", n: 1 }, { id: "book", n: 3, done: 72 }];
  s.persons.qing.wishes = [{ id: "choir", n: 2, done: 71 }];
  const out = [];
  G("wishSync")(s, C, out);
  assert.equal(out.length, 0, "两个人都在，各是各的");
  s.persons.mei.alive = false;
  G("wishSync")(s, C, out);
  assert.equal(out.length, 1);
  assert.equal(out[0].wish.of, "mei");
  assert.equal(JSON.stringify(mine(s, "qing", "chess")), JSON.stringify({ id: "chess", n: 1, of: "mei" }), "差得最少的那桩，接着 TA 做到的地方");
  G("wishSync")(s, C, out);
  assert.equal(out.length, 1, "只接一桩");
  assert.ok(G("wishEndingText")(s, C).startsWith("青心里的一桩事，都了了。"), "接过来的不算自己的");
  const need = wish("chess").need;
  s.persons.qing.wishes = s.persons.qing.wishes.map((w) => (w.of ? { ...w, n: need - 1 } : w));
  at(s, "qing", "chess_table");
  const e = doIt(s, "qing", "chess_table", "chess").logs.find((x) => x.kind === "wish");
  assert.equal(e.wish.of, "mei");
  assert.equal(e.wish.new, undefined, "替 TA 了的，自己心里不再冒新的");
  assert.ok(G("wishEndingText")(s, C).includes(`「${wish("chess").title}」那一桩，是青替着了了的。`));
}

// ---------- 6. 整段押上（做到点）也记一回 ----------
{
  const s = dayAt(65, 1);
  give(s, "qing", "choir", "book", "chess");
  at(s, "qing", "pavilion_choir");
  assert.equal(G("worldAct")(s, C, "qing", "pavilion_choir", false, "choir").error, null);
  assert.equal(mine(s, "qing", "choir").n, 0, "押上的时候还没记");
  const got = G("worldFinish")(s, C, "qing");
  assert.equal(got.length, 0);
  assert.equal(mine(s, "qing", "choir").n, 1, "到点结算记一回");
  assert.deepEqual(J(s.world.actors.qing.did.tp), [1, 2, "心愿"]);
  // 第二段押上：了了，结算把那条长卷交出来
  nextSlot(s);
  s.world.slot = 1; s.world.minute = SLOTS[1][0]; s.turn += 1;
  assert.equal(G("worldAct")(s, C, "qing", "pavilion_choir", false, "choir").error, null);
  const fin = G("worldFinish")(s, C, "qing");
  assert.equal(fin.length, 1);
  assert.equal(fin[0].wish.id, "choir");
  assert.equal(s.world.actors.qing.did.tie.f, "wish_choir");
}

// ---------- 7. 纸带：关口在前头挂在关口上；过完了摆心愿；lifeGoal 不变 ----------
{
  const s = dayAt(65, 1);
  give(s, "qing", "tea", "choir", "book");
  const gate = G("lifeGoal")(s, C, "qing");
  assert.ok(gate && gate.id === "m_evening" && gate.wishes === undefined, "lifeGoal 只认关口（影子、机器人按它挑事）");
  const tape = G("wishTape")(s, C, "qing");
  assert.equal(tape.id, "m_evening", "七十岁那道关还在前头：纸带摆关口");
  assert.ok(tape.wishes && tape.wishes.wish && tape.wishes.lines.length === 3, "心愿挂在上头");
  assert.equal(G("wishTape")(s, C, "mei").wishes, undefined, "没有心愿的人照旧");
  const l = tape.wishes.lines[0];
  assert.deepEqual(J([l.id, l.text, l.unit, l.have, l.need, l.ok, l.from]), ["tea", wish("tea").title, "回", 0, wish("tea").need, false, wish("tea").from]);
  assert.equal(l.by, "和对门 · " + wish("tea").where);
  assert.equal(tape.wishes.lines[1].by, wish("choir").where);

  const t = dayAt(75, 1);
  assert.equal(G("lifeGoal")(t, C, "qing"), null, "七十五岁：没有关口了");
  assert.equal(G("wishTape")(t, C, "qing"), null, "没有心愿：纸带空着（旧安装包那句话）");
  give(t, "qing", "tea", "choir", "book");
  t.persons.qing.wishes = [{ id: "tea", n: 2, done: 71 }, { id: "choir", n: 1 }, { id: "book", n: 9 }];
  const w = G("wishTape")(t, C, "qing");
  assert.ok(w.wish && w.id === "wish" && w.title === "心愿" && w.turns === 0);
  assert.equal(w.done, 1);
  assert.deepEqual(J(w.lines.map((x) => [x.have, x.need, x.ok])), [[2, 2, true], [1, 2, false], [3, 3, false]], "记多了也不冒过线");
  // 内容里删掉了的心愿：不摆，不报错
  t.persons.qing.wishes = [{ id: "gone_wish", n: 1 }, { id: "choir", n: 1 }];
  assert.equal(G("wishTape")(t, C, "qing").lines.length, 1);
  assert.equal(G("wishStep")(t, C, "qing", act("chess"), true), null);
}

// ---------- 8. 收工页：今天往前挪的那一桩，没有「还剩几个日子」 ----------
{
  const s = dayAt(75, 1);
  give(s, "qing", "choir", "book", "tea");
  G("worldStartDay")(s, C);
  s.world.fate = { mirror: null, qing: null, mei: null };
  s.world.rest = true;
  s.world.slot = 1; s.world.minute = SLOTS[1][0];
  assert.equal(s.world.goal0.qing.id, "wish", "早上记下的是心愿");
  at(s, "qing", "pavilion_choir");
  assert.equal(doIt(s, "qing", "pavilion_choir", "choir").error, null);
  const day = G("lifeEndDay")(s, C).find((e) => e.kind === "day");
  const g = day.goal.qing;
  assert.ok(g && g.wish === true, "收工页说的是心愿：" + JSON.stringify(g));
  assert.deepEqual(J([g.line, g.unit, g.have0, g.have, g.need, g.ok]), [wish("choir").title, "回", 0, 1, 2, false]);
  assert.equal(g.alt, undefined, "心愿没有「来不及，换一条」");
}

// ---------- 9. 结局里那一段 ----------
{
  const s = dayAt(75, 1);
  assert.equal(G("wishEndingText")(s, C), "", "没有心愿的不写");
  s.persons.qing.wishes = [{ id: "tea", n: 2, done: 71 }, { id: "choir", n: 2, done: 72 }, { id: "book", n: 3, done: 74 }];
  s.persons.mei.wishes = [{ id: "tea", n: 2, done: 71 }, { id: "lake", n: 1 }, { id: "poem", n: 0 }];
  assert.equal(G("wishEndingText")(s, C), `青心里的三桩事，都了了。\n梅心里的三桩事，了了一桩。${wish("lake").left}；${wish("poem").left}。\n`);
  s.persons.mei.wishes = [{ id: "lake", n: 1 }];
  assert.ok(G("wishEndingText")(s, C).includes(`梅心里搁着一桩事，都没来得及。${wish("lake").left}。`));
}

// ---------- 10. 一天一天过：六十岁那天早上长卷里有那一条，往后纸带上一直有 ----------
{
  const s = G("lifeCreate")(5, C, undefined, "c92");
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  s.turn = turnAtAge(60) - 1;
  G("worldStartDay")(s, C);
  s.world.fate = { mirror: null, qing: null, mei: null };
  const out = G("lifeEndDay")(s, C);
  assert.equal(G("lifeTimeAt")(s.turn).age, 60);
  const got = out.filter((e) => e.kind === "wish");
  assert.equal(got.length, ROLES.filter((r) => s.persons[r].alive).length, "六十岁那天早上，活着的一人一条");
  for (const r of ROLES) if (s.persons[r].alive) assert.ok(G("wishTape")(s, C, r).wishes, "纸带上挂着");
  assert.ok(s.world.goal0, "新的一天照常开张");
}

console.log("✓ 内容：" + W.list.length + " 桩心愿，每桩都有不出远门、八十岁以后还做得了的事");
console.log("✓ 六十岁那天早上才有 / 同一个种子同一批 / 不吃随机数 / 旧存档第二天补上");
console.log("✓ 一段只记一回 / 和对门的那桩搭伴才算、后到也补上、对门不在了一个人也算");
console.log("✓ 了了：标记、心情、长卷、共同回忆、再冒出一桩，到 " + W.most + " 桩为止 / 整段押上也记");
console.log("✓ 纸带：关口在前头挂在关口上，过完了摆心愿，lifeGoal 不变 / 收工页 / 结局里那一段");

// ---------- 11. 电脑对门（pal.ts）：你做的是那桩要两个人的事，TA 一定来 ----------
{
  const s = dayAt(65, 2);
  give(s, "qing", "chess", "book", "choir");
  assert.equal(G("wishWants")(s, C, "qing", "chess", true), true);
  assert.equal(G("wishWants")(s, C, "qing", "choir", true), false, "一个人的那桩不算「要两个人的」");
  assert.equal(G("wishWants")(s, C, "qing", "choir"), true);
  assert.equal(G("wishWants")(s, C, "mei", "chess"), false, "没有心愿的人");
  s.persons.qing.wishes = [{ id: "chess", n: 2, done: 65 }];
  assert.equal(G("wishWants")(s, C, "qing", "chess"), false, "了了的不算");
  give(s, "qing", "chess", "book", "choir");
  at(s, "qing", "chess_table");
  assert.equal(doIt(s, "qing", "chess_table", "chess").error, null);
  for (const r of ROLES) s.persons[r].needs = { hunger: 80, energy: 90, mood: 80, clean: 80 };
  const real = Math.random;
  Math.random = () => 0.99; // 掷得再不巧也来（原来八成）。vm 里的 Math 就是这一个（harness.mjs）
  const pal = G("palNew")("mei", 5);
  const plan = G("palDecide")(pal, s, C);
  s.persons.qing.wishes = [];
  const plain = G("palDecide")(G("palNew")("mei", 5), s, C);
  Math.random = real;
  assert.notEqual(plain.why, "together", "不是心愿的事，掷得不巧就不来（对照）");
  assert.equal(plan.why, "together", "TA 过来陪你下：" + JSON.stringify(plan.why));
  assert.equal(plan.act.id, "chess");
}
console.log("✓ 电脑对门：你做那桩要两个人的事，TA 一定来");

// 对门走了：了了一桩再冒出来的，不会是要两个人做的
{
  const pairs = W.list.filter((d) => d.pair).map((d) => d.id);
  let withTa = 0;
  for (let seed = 1; seed <= 40; seed++) {
    const s = dayAt(80, 1, seed);
    s.persons.qing.wishes = [];
    withTa += G("wishPick")(s, C, "qing", 3, false).filter((d) => pairs.includes(d.id)).length;
    s.persons.mei.alive = false;
    assert.ok(G("wishPick")(s, C, "qing", 3, false).every((d) => !pairs.includes(d.id)), "种子 " + seed);
  }
  assert.ok(withTa > 0, "TA 还在的时候照样有要两个人的（对照）");
}
console.log("✓ 心愿：对门走了，不再冒出要两个人做的");
