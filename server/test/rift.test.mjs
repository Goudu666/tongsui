// 真闹翻一回，再和好（server/src/rift.ts，content/events/rift.yaml）。钉住：
// 年三十过完当天夜里就是它，别的时候不来 / 有一个人把实话说了就断，都咽回去、赔不是的不断 / 影子不替人说那一句、不替人扭头走 /
// 隔三个日子才碰得上，住外地的回来待两天也碰得上，没和好的中年再有一回 / 和好了能跟对门过、往后的事照旧轮得到 / 旧账翻的是真做过的事，两块屏幕对得上。
import assert from "node:assert/strict";
import { G, C, NAMES, J } from "./harness.mjs";

const ROLES = ["qing", "mei"];
const BROKE = ["p_estranged", "p_fight_night"];
const evOf = (id) => C.events.find((e) => e.id === id);
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age >= age) return t; return -1; };

function lifeAt(age, flags = [], seed = 11) {
  const s = G("lifeCreate")(seed, C, undefined, "c92");
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  for (const r of ROLES) s.persons[r].flags = s.persons[r].flags.filter((f) => f !== "p_apart").concat("p_known", flags);
  s.turn = turnAtAge(age);
  G("worldStartDay")(s, C);
  s.world.fate.milestone = null;
  return s;
}
const log = (s, id, qing, mei, turn = 1, resonance = qing === mei) => s.log.push({ turn, age: 3, label: "", kind: "mirror", events: { qing: qing && id, mei: mei && id }, choices: { qing, mei }, shadow: [], resonance, text: "" });
const begin = (s) => { const out = { entries: [], started: null }; return G("riftBegin")(s, C, out) ? out.started.eventId : null; };
const at = (s, slot) => { s.world.slot = slot; s.world.minute = G("SLOTS")[slot][0]; };
const pick = (s, q, m) => { G("worldChoose")(s, C, "qing", q, false); G("worldChoose")(s, C, "mei", m, false); return s.log.filter((e) => e.kind === "mirror").pop(); };
const has = (s, f) => ROLES.map((r) => s.persons[r].flags.includes(f));

// ---------- 那天夜里 ----------
{
  const night = (id = "s4_new_year", flags = []) => { const s = lifeAt(24, flags); s.bond.close = 60; log(s, id, "roof", "roof", s.turn); return s; };
  for (const id of ["s4_new_year", "s4_new_year_bags", "s4_new_year_apart"]) assert.equal(begin(night(id)), "rf_night", `${id} 过完接着就是它`);
  for (const id of ["s4_new_year_cold", "s4_new_year_shut"]) assert.equal(begin(night(id)), null, `${id}：本来就冷着脸，不接`);
  assert.equal(begin(night("s4_new_year", ["p_married"])), null, "成了家的不来");
  assert.equal(begin(lifeAt(24)), null, "没过年三十，不来");
  const next = night(); next.turn += 1;
  assert.equal(begin(next), null, "只在当天夜里");
  const late = night(); late.log.push({ ...late.log[0], kind: "together", events: { qing: null, mei: null } });
  assert.equal(begin(late), "rf_night", "后头跟着同框那样的条目，也认得出刚过完年三十");

  const said = (q, m) => { const s = night(); begin(s); const e = pick(s, q, m); return { s, e, close: s.bond.close - 60, broke: has(s, "p_estranged") }; };
  for (const [q, m] of [["sharp", "sorry"], ["swallow", "sharp"], ["sharp", "up"], ["sharp", "sharp"], ["up", "up"]]) {
    const r = said(q, m);
    assert.deepEqual(J(r.broke), [true, true], `${q}/${m}：两个人都断了`);
    assert.ok(has(r.s, "p_fight_night").every(Boolean) && r.close <= -8, `${q}/${m}：亲近当场掉一截（${r.close}）`);
  }
  for (const [q, m] of [["sorry", "sorry"], ["swallow", "swallow"], ["sorry", "swallow"], ["up", "sorry"]]) assert.deepEqual(J(said(q, m).broke), [false, false], `${q}/${m}：没断`);
  const one = said("sharp", "sorry");
  assert.equal(one.e.text, evOf("rf_night").anyone.sharp.text);
  assert.equal(one.s.memories.filter((x) => x.eventId === "rf_night").length, 1, "记得住");
  assert.equal(begin(one.s), null, "一辈子只这一夜");
  console.log("✓ 闹翻：年三十当天夜里 / 有一个人把实话说了就断 / 咽回去、赔不是的不断 / 只这一夜");
}

// ---------- 影子不替人选收不回来的那样 ----------
{
  for (const id of ["rf_night", "rf_queue", "rf_door", "rf_last"]) {
    const bad = Object.keys(evOf(id).anyone);
    for (let i = 0; i < 60; i++) {
      const s = lifeAt(24, [], 100 + i);
      for (const t of ["competitive", "solitude"]) s.persons.mei.tags[t] = 9;
      assert.ok(!bad.includes(G("lifeShadowChoose")(s, C, "mei", id)), `${id}：影子不替人选 ${bad}`);
    }
  }
  console.log("✓ 闹翻：影子不替人说那一句，也不替人扭头走");
}

// ---------- 又碰上 ----------
{
  const broke = (age, days, flags = []) => { const s = lifeAt(age, BROKE.concat(flags)); s.bond.close = 45; log(s, "rf_night", "sharp", "sorry", s.turn - days, false); return s; };
  const gap = G("RIFT_GAP");
  for (const [flags, id, slot] of [[["p_apart"], "rf_queue", 0], [[], "rf_door", 4]]) {
    const soon = broke(27, gap - 1, flags); at(soon, slot);
    assert.equal(begin(soon), null, `${id}：才隔了 ${gap - 1} 个日子，不来`);
    for (let k = 0; k < 5; k++) { const s = broke(27, gap, flags); at(s, k); assert.equal(begin(s), k === slot ? id : null, `${id} 只在第 ${slot} 段`); }
    const reach = Object.keys(evOf(id).resonance).filter((o) => o !== "back");
    for (const a of reach) for (const b of [...reach, "back"]) {
      const s = broke(27, gap, flags); at(s, slot); begin(s); pick(s, a, b);
      assert.deepEqual(J(has(s, "p_reunited")), [b !== "back", b !== "back"], `${id} ${a}/${b}`);
    }
  }
  // 有一个住外地：回来待两天，照样碰得上，过完了车送回去；出了国的、在部队的回不来
  const away = (more = []) => { const s = broke(27, gap, ["p_apart"]); s.persons.mei.flags.push("left_city", ...more); G("worldStartDay")(s, C); s.world.fate.milestone = null; at(s, 0); assert.ok(G("outsideFar")(s, C, "mei"), "住外地"); return s; };
  const far = away(), home = G("worldHomeBed")(far, C, "mei").at;
  const scene = (s, r) => G("worldSceneAt")(C, s.world.actors[r].y).id;
  assert.equal(begin(far), "rf_queue");
  assert.deepEqual([scene(far, "qing"), scene(far, "mei")], ["street", "street"], "两个人都在队里");
  const pre = (s) => G("dramaBefore")(s, C, s.world.event).qing.map((l) => l.t);
  assert.ok(pre(far).some((t) => t.includes("回来待两天")) && !pre(far).some((t) => t.includes("换条路走")));
  pick(far, "tug", "call");
  at(far, 1); G("treatHome")(far, C);
  assert.deepEqual(J([far.world.actors.mei.x, far.world.actors.mei.y]), J([home[0], home[1]]), "过完了送回外地");
  assert.equal(scene(far, "qing"), "street", "没出门的那个不动");
  const gone = away(); gone.turn = turnAtAge(21); gone.persons.mei.flags.push("army");
  assert.equal(begin(gone), null, "在部队的回不来");
  // 没和好的，中年再有一回
  const again = broke(36, 9); log(again, "rf_door", "knock", "back", again.turn - gap + 1, false); at(again, 3);
  assert.equal(begin(again), null, "上回没和好，也得隔几个日子");
  again.log[again.log.length - 1].turn -= 1;
  assert.equal(begin(again), "rf_last");
  pick(again, "give", "half");
  assert.deepEqual(J(has(again, "p_reunited")), [true, true]);
  // 和好了：跟对门过、没吵翻才有的事，都轮得到
  const wed = evOf("m_wed").options.find((o) => o.id === "us");
  const lock = (flags) => { const s = lifeAt(28, flags); return G("lifeOptionLock")(evOf("m_wed"), wed, s.persons.qing, 0, 80); };
  assert.ok(lock(BROKE), "断着的，走不了「跟对门过」");
  assert.equal(lock(BROKE.concat("p_reunited")), lock([]), "和好了的，和没吵过的一样");
  console.log("✓ 和好：隔三个日子 / 队是早上的、停电是晚上的 / 住外地的回来碰上、过完了送回去 / 有一个扭头就没成 / 中年再有一回 / 和好了照样能成家");
}

// ---------- 翻的是真做过的事，两块屏幕对得上 ----------
{
  const s = lifeAt(24);
  log(s, "s1_door", "knock", "candy"); log(s, "s3_note", "keep", "read"); log(s, "m_gaokao", "local", "away");
  const pe = { eventId: "rf_night", kind: "mirror", roles: ROLES, choices: {}, shadow: [] };
  const v = G("dramaBefore")(s, C, pe), q = v.qing.map((l) => l.t), m = v.mei.map((l) => l.t);
  const quotes = (ls) => ls.map((t) => (/「.*」/.exec(t) || [])[0]).filter(Boolean).sort();
  assert.deepEqual(J(quotes(q)), J(quotes(m)), "两块屏幕上翻的是同一笔账");
  assert.ok(q.some((t) => t.startsWith("梅说") && t.includes("拆没拆")) && m.some((t) => t.startsWith("你说") && t.includes("拆没拆")), "没拆的是青，说的是梅");
  assert.ok(q.some((t) => t.includes("敲三下")) && m.some((t) => t.includes("化得粘手")), "一直翻到三岁各自做的那件");
  // 两个人的账是同一笔：不把一句话说两遍
  const t = lifeAt(24); log(t, "s1_door", "knock", "knock"); log(t, "s3_note", "keep", "keep");
  const same = G("dramaBefore")(t, C, pe).qing.map((l) => l.t);
  assert.ok(same.includes("你说：「你不也一样。」") && same.filter((x) => x.includes("拆没拆")).length === 1, same.join(" / "));
  // 说了那一句的人，和好那天先说不算；没说的不说
  const e = (id, a, b) => ({ turn: s.turn, age: 24, label: "", kind: "mirror", events: { qing: id, mei: id }, choices: { qing: a, mei: b }, shadow: [], text: "" });
  assert.ok(G("dramaAfter")(s, C, e("rf_night", "sharp", "sorry")).mei.some((l) => l.t.includes("不敲了")), "那句实话说的是三岁先敲门的那个");
  s.log.push(e("rf_night", "sharp", "sorry"));
  const mend = G("dramaAfter")(s, C, e("rf_door", "knock", "open"));
  assert.ok(mend.qing.some((l) => l.t === "你说：「那天那句，不算。」") && mend.mei.some((l) => l.t === "青说：「那天那句，不算。」"));
  assert.ok(!G("dramaAfter")(s, C, e("rf_door", "back", "open")).qing.some((l) => l.t.includes("不算")), "扭头走了的不说");
  console.log("✓ 闹翻、和好：旧账是真做过的事 / 两块屏幕对得上 / 说了那一句的，和好那天说不算");
}
