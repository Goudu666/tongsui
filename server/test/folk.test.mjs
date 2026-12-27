// 街坊朋友（server/src/folk.ts、part_folk.ts，docs/FOLK.md）：十二个人各过各的一辈子，记得你做过什么；常走动的自己就近，不用一直点。
import assert from "node:assert/strict";
import { G, C, J, NAMES } from "./harness.mjs";
import { periodCheck, periodTable } from "../../tools/period.mjs";

const ROLES = ["qing", "mei"], F = C.folk;
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age >= age) return t; return -1; };
const news = (s, id) => (s.folk.who[id]?.news ?? "").split(";").filter(Boolean).map((x) => x.split(",")).map(([a, k]) => [Number(a), k]);
/** 过到几岁，flags 是谁身上先带着什么 */
function at(seed, age, flags = {}) {
  const s = G("lifeCreate")(seed, C);
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  for (const r of ROLES) s.persons[r].flags.push(...(flags[r] ?? []));
  s.turn = turnAtAge(age);
  G("folkSync")(s, C);
  return s;
}

/** 影子替两个人过完一世 */
function playLife(seed, near = []) {
  const s = G("lifeCreate")(seed, C);
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  for (let n = 0; s.phase !== "ended"; n++) {
    G("worldAdvance")(s, C, 0.1, { qing: false, mei: false });
    const pe = s.world?.event;
    if (pe) for (const r of pe.roles) G("worldChoose")(s, C, r, G("lifeShadowChoose")(s, C, r, pe.eventId), true);
    // near：一直走动着的几位，处成说得上话的
    if (s.folk) for (const id of near) for (const r of ROLES) if (s.folk.who[id] && !s.folk.who[id].gone) G("folkTie")(s.folk, r, id).c = Math.max(40, G("folkTie")(s.folk, r, id).c);
    assert.ok(n < 400000, "人生没有结束");
  }
  return s;
}

// ---------- 自己过日子 ----------
{
  const lives = Array.from({ length: 300 }, (_, i) => at(i * 31 + 7, 90));
  for (const d of F.folks) {
    const n = lives.map((s) => news(s, d.id).length - 1);
    assert.ok(Math.min(...n) >= 3, `${d.name}：几十年里至少变三回（最少 ${Math.min(...n)}）`);
    for (const t of d.turns) assert.ok(lives.some((s) => news(s, d.id).some(([, k]) => k === t.id)), `${d.name} 的 ${t.id} 三百世里一回都没出`);
    for (const s of lives) {
      const got = news(s, d.id), ages = got.map(([a]) => a);
      assert.equal(new Set(ages).size, ages.length, `${d.name} 一岁最多一件`);
      const forks = got.map(([, k]) => d.turns.find((t) => t.id === k)?.fork).filter(Boolean);
      assert.equal(new Set(forks).size, forks.length, `${d.name}：岔路只走一条`);
      for (const [a, k] of got) { const t = d.turns.find((x) => x.id === k); if (t) assert.ok(a >= t.age[0] && a <= t.age[1], `${d.name}.${k} 出在 ${a} 岁`); }
    }
  }
  assert.deepEqual(J(at(5, 60).folk), J(at(5, 60).folk), "同一个种子，同一条命");
  console.log("✓ 十二个人各过各的：每人至少变三回 / 一岁最多一件 / 岔路只走一条 / 写了的大事都出得来");
}

// ---------- 他们的事碰得着我 ----------
{
  const s = at(11, 41), p = s.persons.qing, fat = F.folks.find((d) => d.id === "tian").turns.find((t) => t.mine?.mood > 0);
  p.needs.mood = 40;
  const mood = (cold) => { p.needs.mood = 40; if (cold) G("folkTie")(s.folk, "qing", "tian").cold = 1; else delete G("folkTie")(s.folk, "qing", "tian").cold; G("folkMine")(s, C, F.folks.find((d) => d.id === "tian"), fat.mine); return p.needs.mood; };
  assert.ok(mood(false) > 40, "田壮家的事，落到我身上一笔");
  assert.equal(mood(true), 40, "正闹别扭的没有");
  console.log("✓ 碰得着我：他们家的事落到我身上一笔，闹别扭的时候没有");
}

// ---------- 你做过的事改他们的路 ----------
{
  const share = (id, turn, flags) => Array.from({ length: 200 }, (_, i) => at(i * 17 + 3, 70, { qing: flags })).filter((s) => news(s, id).some(([, k]) => k === turn)).length / 2;
  for (const [id, turn, flag] of [["tian", "open", "fk_tian_lent"], ["fang", "key", "fk_fang_spoke"], ["ding", "son", "fk_ding_wrote"], ["he", "heir", "fk_he_sent"], ["wei", "safe", "fk_wei_warned"], ["yuan", "sharp", "fk_yuan_visit"], ["miao", "music", "pl_music_5"]]) {
    const a = share(id, turn, []), b = share(id, turn, [flag]);
    assert.ok(b > a + 10, `${flag}：${turn} 从 ${a}% 到 ${b}%，帮了和没帮一个样`);
  }
  // 只有一条路的大事，做过的也换个样：两个人看见的是同一件，做过的那个近一点；补着过的那些年不算
  const s = at(12, 6);
  s.persons.mei.flags.push("fk_ding_wrote");
  s.turn = Array.from({ length: 400 }, (_, t) => t).find((t) => G("lifeTimeAt")(t).age >= 15);
  G("folkSync")(s, C);
  const letter = F.folks.find((d) => d.id === "ding").turns.find((t) => t.id === "letter");
  assert.match(s.folk.tie.mei.ding.mem, /,=letter\.0/, "是我的缘故");
  assert.match(s.folk.tie.qing.ding.mem, /,~letter\.0/, "是对门的缘故");
  assert.equal(G("folkSaid")(s.folk, F.folks.find((d) => d.id === "ding"), letter), letter.yours[0].text);
  const was = { qing: s.folk.tie.qing.ding.c, mei: s.folk.tie.mei.ding.c };
  G("folkDue")(s, C, F.folks.find((d) => d.id === "ding"), letter, 15);
  assert.ok(s.folk.tie.mei.ding.c > was.mei && s.folk.tie.qing.ding.c === was.qing, "做过的那个近一点");
  delete s.folk;
  G("folkSync")(s, C);
  assert.ok(s.folk.who.ding && !/[=~]/.test(JSON.stringify(s.folk.tie)), "旧存档补着过的，不硬说是谁的缘故");
  // 每件大事都有来由：从前的事、别人的事，或者你做过什么
  const why = (t) => (t.st ?? []).length || t.with || Object.keys(t.sway ?? {}).length || (t.yours ?? []).length;
  const loose = F.folks.flatMap((d) => d.turns.filter((t) => !why(t)).map((t) => `${d.id}.${t.id}`));
  assert.equal(loose.length, 0, `没来由的大事：${loose.join("、")}`);
  console.log("✓ 做过的事改他们的路：借过钱的馆子多半开得起来，劝过的多半收得住手；没得选的那几件也换个样，件件有来由");
}

// ---------- 处得深：不用点；冷了会好；到过的那一层不掉 ----------
{
  const s = at(11, 30);
  for (const r of ROLES) {
    const kept = Object.keys(s.folk.tie[r]).filter((k) => s.folk.tie[r][k].keep);
    assert.equal(kept.length, 1, "什么都不点，也有一位从小处到大的");
    assert.ok(s.folk.tie[r][kept[0]].c >= F.at[3], "二十几年，处成老交情");
    assert.ok(s.persons[r].flags.includes(`fk_${kept[0]}_3`), "升了层打标记");
  }
  const id = Object.keys(s.folk.tie.qing).find((k) => s.folk.tie.qing[k].keep), tie = s.folk.tie.qing[id];
  assert.notEqual(id, Object.keys(s.folk.tie.mei).find((k) => s.folk.tie.mei[k].keep), "两个人的同桌不是同一位");
  const hear = (b) => G("folkHear")(s, C, "qing", b);
  assert.equal(hear({ keep: id }), null);
  assert.ok(!tie.keep && s.folk.hand.qing, "放下了");
  for (let a = 31; a <= 60; a++) G("folkAge")(s, C, a);
  assert.equal(s.folk.tie.qing[id].c, F.at[s.folk.tie.qing[id].top], "几十年没走动，老交情还是老交情");
  assert.ok(!Object.values(s.folk.tie.qing).some((t) => t.keep), "自己放下的，不替他再挑");
  const alive = F.folks.filter((d) => s.folk.who[d.id] && !s.folk.who[d.id].gone).map((d) => d.id);
  for (const k of alive.slice(0, F.keep)) assert.equal(hear({ keep: k }), null);
  assert.match(hear({ keep: alive[F.keep] }), /先放下一位/);
  assert.match(hear({ keep: "nobody" }), /还不认得/);
  // 冷了：交情不长，说句话就好；不说，过两岁也好
  const t0 = s.folk.tie.qing[alive[0]];
  G("folkChose")(s, C, "qing", { effects: { flags: [], folk: { [alive[0]]: -9 } } });
  assert.ok(t0.cold > 0, "得罪狠了，冷下来");
  const c0 = t0.c;
  G("folkAge")(s, C, 61);
  assert.equal(t0.c, c0, "冷着的时候不长");
  hear({ peace: alive[0] });
  assert.ok(!t0.cold && t0.c > c0, "先开口的，好得快");
  console.log("✓ 处得深：从小有一位 / 常走动的自己长 / 最多两位 / 到过的那一层不掉 / 冷了会好");
}

// ---------- 停下来的日子 ----------
{
  const s = at(11, 27);
  G("worldStartDay")(s, C);
  G("freeStart")(s);
  const tie = s.folk.tie.qing;
  const asks = G("folkAsks")(s, C, "qing");
  assert.ok(asks.length >= 1 && asks.every((a) => a.who && a.options.length === 2), "有人来敲门");
  const before = tie[asks[0].who].c;
  G("folkPicked")(s, C, "qing", asks[0].id, 0);
  assert.ok(tie[asks[0].who].c > before || before === 100, "答了就近一点");
  assert.ok(!G("folkAsks")(s, C, "qing").some((a) => a.id === asks[0].id), "刚问过的不再问");
  // 内行在旁边：贺师傅会拉胡琴
  G("folkNear")(s, C, "qing", "he", 60);
  assert.equal(G("folkCoach")(s, C, "qing", "huqin")?.id, "he");
  assert.equal(G("folkCoach")(s, C, "mei", "huqin"), null, "没处到的不来");
  // 停着一直做，一个岁数里交情有个顶
  const c1 = tie.he.c;
  for (let i = 0; i < 400; i++) G("folkNearCapped")(s, C, "qing", "he", F.round);
  assert.ok(tie.he.c <= c1 + F.cap + 1e-6, "停着不走，也处不成一条街的自己人");
  const v = G("folkView")(s, C);
  assert.ok(JSON.stringify(v).length < 2600, `发给客户端的不大（${JSON.stringify(v).length}）`);
  assert.deepEqual(J(s), J(J(s)));
  console.log("✓ 停下来的日子：来敲门 / 答了就近 / 内行点拨 / 有顶 / 发出去的不大");
}

// ---------- 从街坊嘴里听见 TA 做过的事 ----------
{
  const s = at(12, 30), tie = (r) => s.folk.tie[r].tian, def = F.folks.find((d) => d.id === "tian");
  for (const r of ROLES) { tie(r).mem = ""; tie(r).keep = true; delete tie(r).cold; tie(r).c = 60; tie(r).top = 3; }
  s.folk.who.tian = { st: ",cook,", news: ";7,meet" };
  assert.equal(G("folkLeak")(s, C, "qing", def), null, "TA 什么也没做过，没得说");
  tie("mei").mem = ";10,egg;24,lent";
  const one = G("folkLeak")(s, C, "qing", def);
  assert.ok(one.key === "egg" && one.text.startsWith(NAMES.mei + " 10 岁那年，给过我一个鸡蛋。"), one.text);
  const hear = G("folkVisits")(s, C, "qing").find((v) => v.said);
  assert.ok(hear.text.startsWith("田壮路过：「" + NAMES.mei), hear.text);
  const mood = s.persons.qing.needs.mood;
  hear.said();
  assert.ok(s.persons.qing.needs.mood > mood && G("folkView")(s, C).qing.tian[5] === ",egg,", "听过了，记在那一页上");
  assert.match(G("folkLeak")(s, C, "qing", def).text, new RegExp(`^24 岁那年，开馆子的钱，有${NAMES.mei}一份。`), "一回说一件，说过的不重");
  assert.equal(G("folkLeak")(s, C, "mei", def), null, "我没做过的，TA 那边也没得听");
  s.free = { ...(s.free ?? {}), day: 1, who: { qing: { id: "visit", way: "fk_tian_veg", st: "do" } } };
  assert.ok(!G("folkVisits")(s, C, "qing").some((v) => v.text.startsWith("田壮路过")), "正坐在田壮跟前，田壮不会又从边上路过");
  delete s.free;
  s.persons.mei.alive = false;
  assert.ok(F.leak.gone.some((x) => G("folkLeak")(s, C, "qing", def).text.endsWith(x)), "人走了，换一种说法");
  console.log("✓ 听街坊说起 TA：一件说一回 / 名字对得上 / 人走了还有人说");
}

// ---------- 主线里的大事 ----------
{
  const evs = C.events.filter((e) => e.folk);
  const seen = new Map(), per = [];
  for (let i = 0; i < 24; i++) {
    const s = playLife(i * 101 + 9);
    let n = 0;
    for (const e of s.log) for (const r of ROLES) if (e.kind === "solo" && e.events[r] && evs.some((x) => x.id === e.events[r])) { n++; seen.set(e.events[r], (seen.get(e.events[r]) ?? 0) + 1); }
    per.push(n / 2);
  }
  const avg = per.reduce((a, b) => a + b, 0) / per.length;
  assert.ok(avg >= 5 && avg <= 13, `一个人一世碰上 ${avg.toFixed(1)} 件`);
  console.log(`✓ 主线：二十四世，一个人平均碰上 ${avg.toFixed(1)} 件，碰到过 ${seen.size} / ${evs.length} 种`);
}

// ---------- 要处得深才有的那几件：挑了常走动，就碰得上 ----------
{
  const deep = new Map(C.events.filter((e) => e.folk?.lv).map((e) => [e.id, e.folk.who]));
  assert.ok(deep.size >= 3);
  for (let i = 1; i <= 60 && deep.size > 0; i++) {
    const s = playLife(i * 71, [...new Set(deep.values())]);
    for (const e of s.log) for (const r of ROLES) deep.delete(e.events?.[r]);
  }
  assert.deepEqual([...deep.keys()], [], "处深了，六十世里也没碰上");
  console.log("✓ 处深了的那几件：挑了常走动就碰得上");
}

// ---------- 存档 ----------
{
  const s = at(3, 50), was = J(s);
  delete s.folk;
  G("folkSync")(s, C);
  assert.equal(s.folk.age, was.folk.age, "旧存档补着过一遍");
  s.folk.who.nobody = { st: ",", news: "" };
  const notes = [];
  G("folkRepair")(s, C, notes);
  assert.ok(!s.folk.who.nobody && notes.length === 1);
  console.log("✓ 存档：旧的补得上，没了的人摘得掉");
}

// ---------- 年代：这些话五个出生年代都读得 ----------
{
  const stage = (a) => (a <= 12 ? "childhood" : a <= 18 ? "teen" : a <= 32 ? "young" : a <= 59 ? "middle" : "old"), events = [];
  const put = (id, ages, text) => { for (const st of new Set([stage(ages[0]), stage(ages[1])])) events.push({ id, stage: st, requires: { minAge: ages[0], maxAge: ages[1] }, text, options: [] }); };
  for (const d of F.folks) {
    for (const t of d.turns) put(`${d.id}.${t.id}`, t.age, t.text);
    for (const x of d.says) put(`${d.id}.says`, x.ages ?? [d.since, 80], x.text);
    for (const x of d.days) put(`${d.id}.days`, x.ages ?? [d.since, 80], x.do);
    for (const a of d.asks) put(a.id, a.ages ?? [d.since, 80], [a.text, ...a.options.flatMap((o) => [o.label, o.text])].join(" "));
  }
  assert.deepEqual(periodCheck({ ...C, events, story: { events: [] } }, { ...periodTable(), keep: {} }).findings.map((f) => `${f.id}：${f.why}`), []);
  console.log("✓ 年代：说法都对得上");
}
