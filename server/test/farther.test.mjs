// 有一个在外地的那几年（server/src/farther.ts，content/events/far.yaml）。钉住：
// 隔着两片地方的晚上是电话、外地的回来那天是回来一趟的 / 一天一场、一辈子一回 / 今天有主线、有关口、断着来往、有一个睡了的不来 /
// 演过的那天只淡四成，跟敲过取小的 / 收工页不再说「没说上话」 / 每场都有一样把人撇下的，影子不替人选，两块屏幕各看见各的 / 半句话老了在长椅上说完。
import assert from "node:assert/strict";
import { G, C, NAMES, J } from "./harness.mjs";

const ROLES = ["qing", "mei"];
const LIST = J(G("FAR_LIST"));
const evOf = (id) => C.events.find((e) => e.id === id);
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age >= age) return t; return -1; };

/** 阿蘅住外地的一世，停在这个岁数的夜里；back 是今天回来了 */
function lifeAt(age, { back = false, flags = [], seed = 11 } = {}) {
  const s = G("lifeCreate")(seed, C, undefined, "c92");
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  for (const r of ROLES) s.persons[r].flags = s.persons[r].flags.filter((f) => f !== "p_apart").concat("p_known", flags);
  s.persons.mei.flags.push("left_city");
  s.turn = turnAtAge(age);
  G("worldStartDay")(s, C);
  const w = s.world;
  Object.assign(w.fate, { milestone: null, mirror: null, qing: null, mei: null, force: [] });
  assert.ok(G("outsideFar")(s, C, "mei") && !G("outsideFar")(s, C, "qing"), "只有一个住外地");
  w.back = back; w.warm = false;
  const bed = (r) => G("worldHomeBed")(s, C, r).at;
  for (const r of ROLES) { const at = bed(back ? "qing" : r); Object.assign(w.actors[r], { x: at[0], y: at[1], asleep: false }); }
  at(s, 4);
  return s;
}
const at = (s, slot) => { s.world.slot = slot; s.world.minute = G("SLOTS")[slot][0]; };
const begin = (s) => { const out = { entries: [], started: null }; return G("farBegin")(s, C, out) ? out.started.eventId : null; };
const pick = (s, q, m) => { G("worldChoose")(s, C, "qing", q, false); G("worldChoose")(s, C, "mei", m, false); return s.log.filter((e) => e.kind === "mirror").pop(); };
const PLAIN = LIST.filter((x) => !x.gates), NIGHT = LIST.filter((x) => x.gates); // 平常的 / 过大关当天夜里的
const kindOf = (id) => evOf(id).options.find((o) => !evOf(id).anyone[o.id]).id;

// ---------- 什么时候来 ----------
{
  for (const back of [false, true]) for (const age of [22, 40]) {
    const id = begin(lifeAt(age, { back }));
    assert.equal(LIST.find((x) => x.id === id)?.back, back, `${age} 岁，${back ? "回来了" : "隔着两片地方"}：${id}`);
    assert.equal(evOf(id).stage, age < 30 ? "young" : "middle");
  }
  for (const slot of [0, 1, 2]) { const s = lifeAt(22); at(s, slot); assert.equal(begin(s), null, "天没黑不来"); }
  const none = (why, f, o) => { const s = lifeAt(22, o); f(s); assert.equal(begin(s), null, why); };
  none("今天有关口，还没过", (s) => { s.world.fate.milestone = "m_settle"; });
  none("今天有主线", (s) => { s.world.fate.mirror = C.story.events.find((e) => e.kind === "mirror").id; });
  none("断着来往", () => {}, { flags: ["p_estranged"] });
  none("有一个睡了", (s) => { s.world.actors.mei.asleep = true; });
  none("自己坐车去看过 TA 了", (s) => { s.world.warm = true; });
  none("都住老楼", (s) => { s.persons.mei.flags = s.persons.mei.flags.filter((f) => f !== "left_city"); });
  const late = lifeAt(40); late.turn = turnAtAge(61); assert.equal(begin(late), null, "六十岁以后不来");
  const wait = lifeAt(22); wait.world.fate.mirror = "mt_wonton"; at(wait, 3);
  assert.equal(begin(wait), null, "傍晚还有别的事没碰上：先让它");
  at(wait, 4); assert.ok(begin(wait), "到夜里就不等了");
  console.log("✓ 在外地：隔着是电话、回来是见面 / 傍晚以后 / 有主线、关口、断着来往、睡了、去看过的都不来");
}

// ---------- 一天一场，一辈子一回 ----------
{
  for (const back of [false, true]) for (const wed of [[], ["p_married"]]) {
    const s = lifeAt(22, { back, flags: wed }), seen = [];
    for (let age = 22; age < 60; age++) {
      s.turn = turnAtAge(age); s.world.warm = false;
      const id = begin(s);
      if (!id) continue;
      pick(s, kindOf(id), kindOf(id));
      assert.equal(begin(s), null, "一天就一场");
      seen.push(id);
    }
    assert.equal(new Set(seen).size, seen.length, "一辈子一回");
    const could = PLAIN.filter((x) => x.back === back && G("lifeHasAll")(wed, evOf(x.id).requires.flags) && G("lifeHasNone")(wed, evOf(x.id).requires.notFlags) && evOf(x.id).requires.maxAge >= 33).map((x) => x.id);
    assert.deepEqual(could.filter((id) => !seen.includes(id)), [], `${back ? "回来" : "电话"}${wed}：轮得到的都轮到了`);
    assert.equal(seen.includes("fr_home"), back && wed.length > 0, "进自己家门那场只给成了家的");
  }
  console.log("✓ 在外地：一天一场，一辈子一回，轮得到的都轮得到");
}

// ---------- 过大关的当天夜里 ----------
{
  const gates = C.events.filter((e) => e.kind === "milestone").map((e) => e.id);
  for (const { id, back, gates: g } of NIGHT) for (const m of g) {
    assert.ok(gates.includes(m), `${id}：${m} 是一道关`);
    assert.ok(!C.tell.gates.includes(m), `${m} 那天已经亲口说过了，夜里不再来一回`);
    const rq = evOf(id).requires, age = rq.minAge + 1;
    const s = lifeAt(age, { back, flags: rq.flags });
    s.world.fate.milestone = m;
    assert.equal(begin(s), null, `${m} 还没过：不来`);
    s.world.done.push(m);
    s.world.fate.force = [C.story.events[0].id]; assert.equal(begin(s), null, "当天还有主线：不来"); s.world.fate.force = [];
    const got = LIST.find((x) => x.id === begin(s)); // 孩子的关口写了两场，来哪场一世一个样
    assert.ok(got && got.back === back && got.gates.includes(m), `${m} 过完了的夜里：${got?.id}`);
    const other = lifeAt(age, { back: !back }); other.world.fate.milestone = m; other.world.done.push(m);
    const o = LIST.find((x) => x.id === begin(other));
    assert.ok(!o || o.back === !back, "一头一个人的和见着面的不串");
    const plain = lifeAt(age, { back });
    assert.ok(!NIGHT.some((x) => x.id === begin(plain)), "平常的日子不来");
  }
  const s = lifeAt(27); s.world.fate.milestone = "m_rise"; s.world.done.push("m_rise");
  assert.equal(begin(s), null, "没写给它的关口，当天夜里什么也不加");
  console.log("✓ 过大关的当天夜里：过完了才来、只来写给那道关的、当天有主线的不来");
}

// ---------- 演过的那天淡得少 ----------
{
  const s = lifeAt(22), K = G("FAR_KEEP");
  assert.equal(G("farDrift")(s, 5), 5);
  const id = begin(s);
  pick(s, kindOf(id), kindOf(id));
  assert.equal(G("farDrift")(s, 5), 5 * K);
  assert.ok(K >= 0.4, "一天最多少淡六成");
  s.world.warm = false;
  assert.equal(G("missedView")(s, C, 9), null, "通过话的那天，收工页不说「没说上话」");
  s.turn += 1; assert.equal(G("farDrift")(s, 5), 5, "只管当天");
  assert.ok(G("missedView")(s, C, 9), "没通话的那天照旧说");
  console.log("✓ 在外地：说上话的那天只淡四成，只管当天");
}

// ---------- 撇下人的那一样 ----------
{
  for (const { id } of LIST) {
    const ev = evOf(id), bad = Object.keys(ev.anyone);
    assert.equal(bad.length, 1, id);
    const o = ev.options.find((x) => x.id === bad[0]), self = o.effects.self;
    assert.ok(o.effects.bond.close <= -4 && Object.values(self).some((v) => v > 0), `${id}：选的人落了好处，对门远了一截`);
    for (let i = 0; i < 40; i++) {
      const s = lifeAt(Math.max(23, evOf(id).requires.minAge + 1), { seed: 100 + i });
      for (const t of ["competitive", "solitude"]) s.persons.mei.tags[t] = 9;
      assert.notEqual(G("lifeShadowChoose")(s, C, "mei", id), bad[0], `${id}：影子不替人撇下对门`);
    }
    const s = lifeAt(40), kind = kindOf(id);
    const e = { turn: s.turn, age: 40, label: "", kind: "mirror", events: { qing: id, mei: id }, choices: { qing: bad[0], mei: kind }, shadow: [], text: "" };
    const v = G("dramaAfter")(s, C, e);
    assert.ok(v.qing.length && v.mei.length && v.qing[0].t !== v.mei[0].t, `${id}：两块屏幕各看见各的`);
  }
  // 小事里也一样：有不伤人的可选，影子就不选伤人的
  const hurts = (o) => (o.effects?.bond?.close || 0) < 0;
  let n = 0;
  for (const ev of C.events) {
    if (ev.kind === "milestone" || !ev.options.some(hurts) || ev.options.every((o) => hurts(o) || ev.anyone?.[o.id])) continue;
    n++;
    for (let i = 0; i < 4; i++) {
      const s = lifeAt(24, { seed: 300 + i });
      for (const t of ["competitive", "solitude", "adventure"]) s.persons.mei.tags[t] = 9;
      const got = G("lifeShadowChoose")(s, C, "mei", ev.id), o = ev.options.find((x) => x.id === got);
      assert.ok(!hurts(o), `${ev.id}.${o.id}：伤人的话得本人说`);
    }
  }
  assert.ok(n > 100, `数得着的有 ${n} 件`);
  console.log(`✓ 撇下人的那一样：选的人有好处 / 影子不替人选（${n} 件小事也一样）/ 两块屏幕各看见各的`);
}

// ---------- 老了收回来 ----------
{
  const old = (id, q, m) => { const s = lifeAt(24); s.log.push({ turn: s.turn, age: 40, label: "", kind: "mirror", events: { qing: id, mei: id }, choices: { qing: q, mei: m }, shadow: [], text: "" }); s.turn = turnAtAge(72); return s; };
  const lines = (s, items, role) => G("dramaLines")(s, C, items, role, { qing: "note", mei: "note" }).map((l) => l.t);
  const bench = C.drama.list.s7_bench.after;
  const s = old("fr_last", "go", "rest");
  assert.equal(lines(s, bench, "qing")[0], "梅说：「那年站台上那半句，是说你鞋带开了。」");
  assert.equal(lines(s, bench, "mei")[0], "你说：「那年站台上那半句，是说你鞋带开了。」");
  assert.ok(lines(old("fr_last", "go", "go"), bench, "qing").includes("你说：「你的也开了。」"));
  assert.ok(!lines(old("fr_last", "rest", "lift"), bench, "qing").some((t) => t.includes("鞋带")), "没撇下过的不说");
  for (const id of ["ls_morning", "ls_morning_wed", "ls_morning_shut"]) {
    const v = C.drama.list[id].before, r = old("fr_eight", "ring", "drop");
    assert.ok(lines(r, v, "qing").some((t) => t.includes("八点的电话")) && !lines(r, v, "mei").some((t) => t.includes("八点的电话")), `${id}：没接电话的那个才想起来`);
    for (const [ev, cold, warm, word] of [["fg_night", "early", "hear", "后半夜的电话"], ["fg_key", "small", "mail", "多配的钥匙"]]) {
      const n = old(ev, cold, warm);
      assert.ok(lines(n, v, "qing").some((t) => t.includes(word)) && !lines(n, v, "mei").some((t) => t.includes(word)), `${id}：${ev} 也收得回来`);
    }
  }
  console.log("✓ 老了收回来：半句话在长椅上说完 / 没接的电话，一个人的早上才想起来");
}
