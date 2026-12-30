// 体育自己的规矩（server/src/sport.ts，docs/SPORT.md）。钉住：
// 内容齐整 / 本事高的多半赢、差得远也不是必输 / 对手记得上回 / 老输给同一个人会摸着门道 / 破纪录只往好里走 /
// 伤了停得住、上不了场、养得好、老伤留着 / 两个人之间的账两边对得上 / 不抽主线的随机数、存档往返一样 / 选拔到退下来的事件都够得着。
import assert from "node:assert/strict";
import { G, C, J, NAMES } from "./harness.mjs";

const ROLES = ["qing", "mei"], S = C.sport, SPORTS = Object.keys(S.risk);
const defs = SPORTS.map((id) => C.pursuits.list.find((k) => k.id === id));
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age >= age) return t; return -1; };
function lifeAt(age, sd = 11) {
  const s = G("lifeCreate")(sd, C, undefined, "c92");
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  s.turn = turnAtAge(age);
  G("worldStartDay")(s, C);
  s.world.fate = { mirror: null, qing: null, mei: null };
  G("freeStart")(s);
  return s;
}
const wayOf = (id) => C.pursuits.list.flatMap((d) => d.ways).find((w) => w.id === id);
const ask = (s, id, way, lv, more = {}) => G("sportRound")({ s, c: C, role: "qing", id, way: wayOf(way), lv, age: G("lifeAgeAt")(s.turn), duo: false, nth: 0, own: {}, ...more });
const rested = (s) => { for (const r of ROLES) { s.persons[r].needs.energy = 80; G("sportWell")(C, s.persons[r]); } };

// ---------- 0. 内容 ----------
{
  for (const d of defs) {
    assert.equal(d.line, "sport");
    for (let lv = 0; lv <= 10; lv++) assert.ok(d.ways.some((w) => w.lv === lv), `${d.name} ${lv} 级开得出新练法`);
    assert.ok(d.ways.some((w) => w.who === "duo"), `${d.name}：有一种要两个人的`);
    // 哪儿伤了都还有能干的，老了也有
    for (const part of S.risk[d.id].at) assert.ok(d.ways.some((w) => w.lv <= 1 && !(w.requires.notFlags ?? []).includes(`inj_${part}`)), `${d.name}：${part} 伤了也有能干的`);
    assert.ok(d.ways.filter((w) => !(w.requires.maxAge < 70)).length >= 5, `${d.name}：七十岁还有得练`);
  }
  // 每场比赛，做得了它的岁数里都有对手
  for (const [id, m] of Object.entries(S.matches)) {
    const w = wayOf(id), d = defs.find((k) => k.ways.includes(w));
    if (!d) { assert.ok(C.pursuits.list.some((k) => G("SPORT_MIND").includes(k.id) && k.ways.some((y) => y.id === id)), `${id}：是下棋的（live.test 管）`); continue; }
    const lo = Math.max(d.ages[0], w.requires.minAge ?? 0, 14), hi = Math.min(d.ages[1], w.requires.maxAge ?? 99, 50);
    for (let a = lo; a <= hi; a++) assert.ok(m.foes.some((f) => { const x = S.foes.find((k) => k.id === f); return a >= x.when[0] && a <= x.when[1]; }), `${w.name} ${a} 岁碰得上人`);
  }
}

// ---------- 1. 本事说了算，可不是死的 ----------
for (const d of C.pursuits.list.filter((x) => x.line === "sport")) assert.ok(G("SPORT_PRIME")[d.id], `${d.id}：sport.ts 的 SPORT_PRIME 没写，比赛不会来`);
for (const [id, way] of [["pingpong", "sp_pp_yard"], ["run", "sp_rn_five"], ["basketball", "sp_bk_half"], ["football", "sp_fb_wild"], ["swim", "sp_sw_stone"], ["badminton", "sp_bd_yard"]]) {
  const rate = (lv) => {
    let won = 0, all = 0;
    for (let sd = 1; sd <= 24; sd++) {
      const s = lifeAt(22, sd * 31);
      for (let i = 0; i < 30; i++) { rested(s); const r = ask(s, id, way, lv); if (r?.made && r.made.won !== undefined && !/纪录/.test(r.made.title)) { all++; won += r.made.won ? 1 : 0; } }
    }
    assert.ok(all > 100, `${id}：打得着比赛（${all}）`);
    return won / all;
  };
  const low = rate(3), high = rate(9);
  assert.ok(high > low + 0.25, `${id}：练到九级比三级赢得多（${low.toFixed(2)} → ${high.toFixed(2)}）`);
  assert.ok(high < 0.99 && low > 0.01, `${id}：没有铁定的输赢`);
}

// ---------- 2. 对手记得上回；老输给一个人，慢慢摸着门道 ----------
{
  const s = lifeAt(20), p = s.persons.qing, foe = S.foes.find((f) => f.id === "pp_kui"), note = (won) => G("sportNote")(s, C, p, foe, { won, score: "", gap: won ? 1 : -1 }, 20);
  assert.equal(note(false).text, foe.meet, "头一回碰上，说这个人");
  note(false);
  const learned = G("sportLearn")(p, foe);
  assert.ok(learned > 0);
  const first = note(true);
  assert.equal(first.text, foe.first, "老输，头一回赢");
  assert.ok(first.first);
  assert.equal(G("sportLearn")(p, foe), 0);
  assert.equal(G("sportNote")(s, C, p, foe, { won: true, score: "", gap: 1 }, 31).text, foe.back, "隔了十一年又碰上");
  assert.deepEqual(J(p.sport.foes.pp_kui), { w: 2, l: 2, age: 31, from: 20, up: 2 });
}

// ---------- 3. 纪录只往好里走；头名只有头一回进长卷 ----------
{
  const s = lifeAt(24, 5), p = s.persons.qing;
  let cups = [], best = Infinity;
  for (let i = 0; i < 400; i++) {
    rested(s);
    const r = ask(s, "run", "sp_rn_city", 10);
    if (/头名/.test(r?.made?.title ?? "")) cups.push(r.made);
    ask(s, "run", "sp_rn_five", 10);
    if (p.sport.best["5"] !== undefined) { assert.ok(p.sport.best["5"] <= best); best = p.sport.best["5"]; }
  }
  assert.ok(best > 780 && best < 1200, `十级五公里跑多少秒：${best}`);
  assert.ok(cups.length >= 2 && cups[0].feat && cups.slice(1).every((m) => !m.feat), "头名");
  assert.ok(p.flags.includes("sp_cup") && p.flags.includes("sp_cup_city"));
}

// ---------- 4. 伤：停得住、上不了场、养得好、同一处伤两回留老伤 ----------
{
  const s = lifeAt(20, 3), p = s.persons.qing, def = defs.find((d) => d.id === "football"), way = wayOf("sp_fb_full");
  p.pursuits = { football: { xp: 1500, n: 0, lv: 8, from: 12 } };
  let stops = 0, scar = 0;
  for (let i = 0; i < 6000 && scar < 2; i++) {
    const r = ask(s, "football", "sp_fb_full", 8);
    if (!r?.stop) continue;
    stops++;
    const h = p.sport.hurt;
    assert.ok(p.flags.includes(`inj_${h.at}`));
    assert.ok(G("pursuitCant")(s, C, "qing", def, way), "伤着上不了场");
    assert.equal(G("pursuitCant")(s, C, "qing", def, wayOf("sp_fb_fetch")), null, "捡球还是行的");
    let n = 0;
    while (p.sport.hurt && n < 40) { ask(s, "football", "sp_fb_fetch", 8); n++; }
    assert.ok(n <= 10 && !p.flags.some((f) => f.startsWith("inj_")), `养了 ${n} 轮就好了`);
    assert.equal(G("pursuitCant")(s, C, "qing", def, way), null);
    scar = Math.max(...Object.values(p.sport.scars));
  }
  assert.ok(stops >= 2 && p.flags.includes("sp_hurt") && p.flags.includes("sp_scar"));
  const was = G("sportPower")(p, "football", 8, 20);
  p.sport.scars = {};
  assert.ok(G("sportPower")(p, "football", 8, 20) > was, "老伤拖后腿");
  // 往前过一天也好；伤的当天不算
  p.sport.hurt = { at: "knee", left: 9, turn: s.turn }; p.flags.push("inj_knee");
  G("sportNight")(s, C);
  assert.ok(p.flags.includes("inj_knee"));
  s.turn += 1;
  G("sportNight")(s, C);
  assert.ok(!p.flags.includes("inj_knee"));
}

// ---------- 5. 两个人之间的账 ----------
{
  const s = lifeAt(20, 9);
  s.persons.qing.pursuits = { pingpong: { xp: 0, n: 0, lv: 2, from: 8 } };
  s.persons.mei.pursuits = { pingpong: { xp: 0, n: 0, lv: 2, from: 8 } };
  const got = { qing: [], mei: [] };
  for (let i = 0; i < 120; i++) for (const role of ROLES) { rested(s); const r = ask(s, "pingpong", "sp_pp_pick", 2, { role, duo: true }); if (r?.made) got[role].push(r.made); }
  assert.ok(got.qing.length >= 15 && got.qing.length === got.mei.length, "每回两个人都听得见");
  got.qing.forEach((m, i) => { const a = m.title.match(/\d+/g), b = got.mei[i].title.match(/\d+/g); assert.deepEqual(a, b.reverse(), "两边的比分反过来念"); });
  const v = s.versus.pingpong;
  assert.ok(v.qing > 1 && v.mei > 1 && s.persons.mei.flags.includes("sp_vs"));
}

// ---------- 6. 不动主线的随机数；存档往返一样 ----------
{
  const a = lifeAt(20, 77), rng = a.rng;
  for (const r of ROLES) a.persons[r].pursuits = { basketball: { xp: 300, n: 0, lv: 4, from: 8 } };
  assert.equal(G("freeDo")(a, C, "qing", "basketball", "sp_bk_half"), null);
  assert.equal(G("freeDo")(a, C, "mei", "basketball", "sp_bk_half"), null);
  const b = J(a), run = (s) => { for (let i = 0; i < 4000; i++) G("freeTick")(s, C, 1, 0.33, 1); return J(s); };
  assert.deepEqual(run(a), run(b));
  assert.equal(a.rng, rng);
  assert.ok(Object.keys(a.persons.qing.sport.foes).length >= 2);
  assert.ok(JSON.stringify(a.persons.qing.sport).length < 6000, "账本不会越记越长");
}

// ---------- 6b. 内容改了：没了的对手划掉 ----------
{
  const s = lifeAt(20), p = s.persons.qing, notes = [];
  p.sport = { n: {}, foes: { nobody: { w: 1, l: 0, age: 9 }, pp_kui: { w: 1, l: 1, age: 19 } }, last: "nobody", cups: {}, best: {}, scars: {}, said: [], told: [] };
  G("sportRepair")(s, C, notes);
  assert.deepEqual(Object.keys(p.sport.foes), ["pp_kui"]);
  assert.ok(p.sport.last === undefined && notes.length === 1);
}

// ---------- 6c. 练到头以后：徒弟从头教到走，八级往后一直有动静，话不老那两句 ----------
{
  for (const [sport, k] of Object.entries(C.sport.pupils)) {
    const s = lifeAt(35, 21), p = s.persons.qing, titles = [];
    for (let i = 0; i < 900 && (p.sport?.kids?.[sport]?.i ?? 0) < k.list.length; i++) { rested(s); const r = ask(s, sport, k.way, 10); if (r?.made) titles.push(r.made.title); }
    for (const kid of k.list) {
      assert.ok(titles.indexOf("来了个" + kid.name) < titles.findIndex((x) => x.endsWith("输给" + kid.name)), `${kid.name} 先来，后赢你`);
      assert.ok(titles.findIndex((x) => x.endsWith("输给" + kid.name)) < titles.indexOf("教出来的" + kid.name), `${kid.name} 赢了你才走`);
    }
    assert.ok(p.flags.includes(G("SPORT_MIND").includes(sport) ? "cs_taught" : "sp_taught"));
    for (let i = 0; i < 12; i++) { rested(s); const r = ask(s, sport, k.way, 10); if (r?.made) titles.push(r.made.title); }
    assert.ok(titles.some((x) => x.endsWith("回来了")), "都教出来以后有人回来看看");
  }
  for (const def of C.pursuits.list.filter((d) => d.line === "sport")) for (const w of def.ways.filter((x) => x.lv >= 8)) {
    const s = lifeAt(30, 5), said = {};
    let quiet = 0, worst = 0;
    for (let i = 0; i < 80; i++) {
      rested(s); delete s.persons.qing.sport?.hurt;
      const r = ask(s, def.id, w.id, w.lv);
      if (r?.made || r?.stop) { worst = Math.max(worst, quiet); quiet = 0; } else quiet++;
      if (r?.say) said[r.say] = (said[r.say] ?? 0) + 1;
    }
    assert.ok(worst <= 10, `${w.name}：隔了 ${worst} 轮没动静`);
    assert.ok(Math.max(...Object.values(said)) <= 12, `${w.name}：同一句念了 ${Math.max(...Object.values(said))} 回`);
  }
}

// ---------- 6d. 打再多场，赛后的话也不重（字在 content/sport_lines.yaml，细数用 tools/matches.mjs） ----------
{
  const list = C.pursuits.list.filter((d) => S.after[d.id]);
  assert.equal(list.length, SPORTS.length + G("SPORT_MIND").length);
  for (const d of list) {
    const s = lifeAt(22, 13), p = s.persons.qing, ways = d.ways.filter((w) => S.matches[w.id] && !S.matches[w.id].pair && !(w.requires.maxAge < 60)), heard = new Map(), told = [];
    for (let i = 0; told.length < 200 && i < 6000; i++) {
      s.turn = turnAtAge(22 + Math.floor(told.length / 6)); rested(s);
      const r = ask(s, d.id, ways[Math.floor(i / 12) % ways.length].id, 8);
      if (r?.made?.won === undefined) continue;
      assert.ok(!/[{}]|undefined|NaN/.test(r.made.title + r.made.text), `${d.name}：没填上的空「${r.made.text}」`);
      told.push(r.made.text);
    }
    assert.equal(told.length, 200, `${d.name}：打得满两百场`);
    told.forEach((t, i) => heard.set(t, [...(heard.get(t) ?? []), i]));
    const most = Math.max(...[...heard.values()].map((x) => x.length));
    assert.ok(heard.size >= 110 && most <= 5, `${d.name}：两百场里 ${heard.size} 句不一样的，最多的一句听了 ${most} 回`);
    let near = 0;
    for (const at of heard.values()) for (let i = 1; i < at.length; i++) if (at[i] - at[i - 1] <= 20) near++;
    assert.ok(near <= 3, `${d.name}：二十场以内又听见的 ${near} 回`);
    assert.ok(JSON.stringify(p.sport).length < 6000, "账本不会越记越长");
  }
}

// ---------- 6e. 说的是真事：账本说连着三回，才说连着三回；小一辈的长大了换话；从前的存档（记的是整句）接得上 ----------
{
  const s = lifeAt(30, 4), p = s.persons.qing, kui = S.foes.find((f) => f.id === "pp_kui"), zz = S.foes.find((f) => f.id === "pp_zhuang"), kinds = (f, was, won, more = {}, age = 30) => [...G("sportTales")(p, f, was, { won, score: "", gap: 0, a: 2, b: 1, ...more }, age, "")];
  p.sport = { n: {}, foes: { pp_kui: { w: 3, l: 5, age: 29, from: 12, up: 2 } }, cups: {}, best: {}, scars: {}, said: [], told: ["从前记的是整句的一句话。"] };
  const was = J(p.sport.foes.pp_kui), after = G("sportEnter")(p, kui, true, 30);
  assert.deepEqual(J(after), was);
  assert.ok(kinds(kui, after, true).includes("streak") && kinds(kui, after, true).includes("years") && !kinds(kui, after, true).includes("back"));
  const lost = G("sportEnter")(p, kui, false, 30);
  assert.ok(kinds(kui, lost, false).includes("drop") && kinds(kui, lost, false).includes("round") && kinds(kui, lost, false, { open: true }).includes("fold"));
  for (const [age, grown] of [[46, false], [70, true]]) {
    const said = new Set(), t = lifeAt(age, 4), q = t.persons.qing;
    for (let i = 0; i < 80; i++) said.add(G("sportNote")(t, C, q, zz, { won: false, score: "", gap: -0.5 }, age).text);
    assert.equal(zz.grown.lose.some((x) => said.has(x)), grown, `壮壮 ${age - 34} 岁`);
    assert.equal(zz.lose.some((x) => said.has(x)), !grown);
  }
}

// ---------- 7. 路上的事：带着练出来的标记都够得着，接得上 ----------
{
  const events = C.events.filter((e) => e.id.startsWith("sp_")), gives = new Set();
  assert.ok(events.length >= 18);
  for (const e of [...C.events]) for (const o of e.options) for (const f of o.effects.flags ?? []) gives.add(f);
  for (const k of C.checks) for (const f of k.fail.flags ?? []) gives.add(f);
  for (const e of events) for (const f of e.requires.flags ?? []) if (f.startsWith("rx_")) assert.ok(gives.has(f), `${e.id} 要的 ${f} 有地方给`);
  const lives = C.endings.lives.filter((l) => l.id.startsWith("l_sp_"));
  assert.ok(lives.length >= 9);
  for (const l of lives) for (const f of l.requires.flags) if (f.startsWith("rx_")) assert.ok(gives.has(f), `${l.id} 要的 ${f} 有地方给`);
}

console.log("✓ 体育：本事说了算、对手记得上回、纪录只往好里走、伤了停得住养得好、两个人的账对得上、不动主线的随机数、路上的事接得上");
