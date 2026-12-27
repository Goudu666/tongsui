// 十级往上（src/part_master.ts）：第一层有人来跟着学，教到出师；第二层有人点名；第三层认个叫法。没点着做的不来找；头上的话两个人合着歇
import assert from "node:assert/strict";
import { G, C, J, NAMES } from "./harness.mjs";

const P = C.pursuits, M = P.master, TOP = P.xp[9];
function life(age, ring, id = "guitar", way = "mu_gt_chord") {
  const s = G("lifeCreate")(9, C, undefined, "c92");
  for (const r of ["qing", "mei"]) G("lifeConfirm")(s, C, r, NAMES);
  while (G("lifeTimeAt")(s.turn).age < age) s.turn++;
  G("worldStartDay")(s, C);
  s.world.fate = { mirror: null, qing: null, mei: null };
  s.persons.qing.pursuits = { [id]: { xp: TOP + P.ring * ring, n: 200, lv: 10, from: 8 } };
  assert.equal(G("freeDo")(s, C, "qing", id, way), null);
  return s;
}
/** 走 n 轮，问话照 pick 答：-1 是不理 */
function play(s, rounds, pick = () => 0, look = () => {}) {
  const asked = [], made = [], from = s.free.who.qing.k; let n = 0, k = from, still = 0;
  while (s.free?.who.qing && s.free.who.qing.k - from < rounds && still++ < 40000) {
    G("freeTick")(s, C, 0.6, 0.2, 3);
    const f = s.free, d = f.who.qing;
    if (!d) break;
    if (f.knock?.role === "qing" && f.knock.id !== n) { n = f.knock.id; asked.push(n); const i = pick(n); if (i >= 0) { G("freeAskPick")(s, C, "qing", i); n = 0; } }
    if (d.k !== k) { k = d.k; if (d.last.made) made.push(d.last.made); look(s); }
  }
  return { asked, made };
}

{ // 收下一个，教到出师，进长卷；过两年捎话回来
  const s = life(25, 1.1), says = new Set();
  const got = play(s, 75, (id) => id === "ms_show" ? 1 : 0, (s) => s.free.visit && says.add(s.free.visit.text));
  assert.ok(got.asked.includes("ms_kid") && got.asked.includes("ms_show"), got.asked.join());
  const [id, pid, age] = s.master.qing.out[0], kid = M.kids.find((k) => k.id === id);
  assert.deepEqual([pid, age], ["guitar", 25]);
  const card = got.made.find((x) => x.title === kid.name + "出师了");
  assert.equal(card.text, kid.firm, "挑了毛病，出师那句不一样");
  assert.ok(s.log.some((e) => e.text === kid.firm && e.pursuit.id === "guitar"));
  for (const t of kid.steps) assert.ok(says.has(t), t);
  assert.ok(!s.works.some((w) => w.title === card.title), "人不进作品单子");
  assert.equal(G("masterVisits")(s, C, "qing").length, 0);
  s.turn += 40;
  assert.deepEqual(J(G("masterVisits")(s, C, "qing").map((x) => x.text)), J(kid.later));
  assert.notEqual(G("masterNext")(s, C, "mei", "guitar")?.id, id, "教过的不会再来");
  assert.ok(G("masterAims")(s, C, "qing").some((a) => a.id === "ms_out3" && a.have === 1 && a.need === 3));
}
{ // 没人理：过一阵再来，跟着学的也不会卡着不出师
  const s = life(25, 1.1), no = play(s, 40, () => 1);
  assert.equal(s.master.qing.p.guitar.kid, undefined);
  assert.ok(no.asked.filter((x) => x === "ms_kid").length <= 2, "推了的，三十轮以后才再来");
  // 没收的那位不会隔一会儿又来问，换一个人来
  const w = life(25, 1.1), came = [];
  play(w, 130, (id) => { if (id === "ms_kid") came.push(G("masterNext")(w, C, "qing", "guitar").id); return 1; });
  assert.ok(came.length >= 3 && new Set(came).size === came.length, came.join());
  const t = life(25, 1.1);
  play(t, 80, (id) => id === "ms_kid" ? 0 : -1);
  assert.equal(t.master.qing.out.length, 1);
}
{ // 点名来要的、街上的叫法
  const s = life(25, 3.2), got = play(s, 160);
  assert.equal(got.asked[0], "ms_style");
  assert.ok(M.styles.music.includes(s.master.qing.p.guitar.style));
  const want = got.made.filter((x) => x.head === "点名要的");
  assert.ok(want.length >= 1 && got.asked.some((x) => x.startsWith("ms_order_")), got.asked.join());
  for (const x of want) { assert.ok(!/[{}]/.test(x.title + x.text)); assert.ok(s.works.some((w) => w.title === x.title && w.by === "qing")); }
  const v = G("masterView")(s, C).qing;
  assert.ok(v.style && v.out >= 1);
  assert.deepEqual(J(JSON.parse(JSON.stringify(s))), J(s));
}
{ // 不到头一层、太小、自己挑的、上班的都不来
  for (const s of [life(25, 0.2), life(14, 1.2)]) { play(s, 12); assert.equal(s.master, undefined); }
  const s = life(25, 2);
  s.free.who.qing.self = true;
  assert.equal(G("masterNow")(s, C, "qing"), null);
  assert.equal(G("masterLines")(C, P.list.find((x) => x.id === "office")), null);
  for (const k of P.list) if (G("masterLines")(C, k)) assert.ok(M.styles[k.line].length >= 4, k.id);
}
{ // 内容里去掉的
  const s = life(25, 1), notes = [];
  s.master = { qing: { p: { guitar: { n: 3, kid: { id: "没有的", n: 1, k: 0 }, style: "没有的" }, 没有的: { n: 1 } }, out: [["没有的", "guitar", 20], [M.kids[0].id, "guitar", 20]] }, mei: { p: {}, out: [] } };
  G("masterRepair")(s, C, notes);
  assert.deepEqual(J(s.master.qing), { p: { guitar: { n: 3 } }, out: [[M.kids[0].id, "guitar", 20]] });
  assert.equal(notes.length, 3);
}
{ // 头上随口的话：两个人合着歇，轮着说
  const s = life(25, 0.2), by = { qing: 0, mei: 0 }, k = {};
  G("freeDo")(s, C, "mei", "paint", "pt_crayon");
  let last = -99, close = 0;
  for (let i = 0; i < 3600 * 5; i++) {
    G("freeTick")(s, C, 0.6, 0.2, 3);
    for (const r of ["qing", "mei"]) { const d = s.free.who[r]; if (d?.last && k[r] !== d.k) { k[r] = d.k; if (d.last.say) { by[r]++; if (i / 5 - last < 25) close++; last = i / 5; } } }
  }
  const all = by.qing + by.mei;
  assert.ok(all > 40 && all < 110, `一小时 ${all} 句`);
  assert.ok(Math.min(by.qing, by.mei) > all * 0.25, JSON.stringify(by));
  assert.ok(close < all * 0.1, `挨着说的 ${close} 回`);
}
{ // 问话里的空当场填：同一个空填同一个，字不剩花括号，答得了
  const s = life(25, 0.2), a = P.asks.find((x) => x.id === "ak_v_lost"), one = G("freeAskFill")(s, C, a);
  assert.equal(G("freeAskFill")(s, C, P.asks.find((x) => x.id === "ak_bowl")), null, "没有空的原样");
  const who = P.slots.who.find((w) => one.text.startsWith(w));
  assert.ok(who && one.options[0].text.includes(who), one.text + one.options[0].text);
  for (const x of P.asks) { const f = G("freeAskFill")(s, C, x); if (f) assert.ok(!/[{}]/.test(JSON.stringify([f.text, f.options.map((o) => o.text)]))); }
  G("freeAskPut")(s, "qing", a, undefined, one);
  assert.equal(G("freeAskView")(s, C).text, one.text);
  assert.equal(G("freeAskPick")(s, C, "qing", 0), null);
  assert.equal(s.free.visit.text, one.options[0].text);
}
console.log("✓ 十级往上：有人跟着学到出师、有人点名来要、街上起个叫法；头上的话两个人合着歇；问话里的空当场填");
