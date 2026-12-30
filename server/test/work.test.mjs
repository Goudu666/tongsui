// 工作（docs/WORK.md）：干哪一行看身上的标记、换一行、开店、两个人一起守店、考评、交代的活、对头、身边的人记得上回的事、
// 级数和主线两级互相跟上、不点的人主线不动。节奏用 `node tools/freebeat.mjs --id=office` 量，这里只钉规矩。
import assert from "node:assert/strict";
import { G, C, J, NAMES } from "./harness.mjs";

const ROLES = ["qing", "mei"], W = C.work;
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age >= age) return t; return -1; };
const hob = (id) => C.pursuits.list.find((k) => k.id === id), career = (id) => W.careers.find((k) => k.id === id);
function lifeAt(age, { flags = [], money = 60, seed = 11, lv = {} } = {}) {
  const s = G("lifeCreate")(seed, C, undefined, "c92");
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  s.turn = turnAtAge(age);
  G("worldStartDay")(s, C);
  s.world.fate = { mirror: null, qing: null, mei: null };
  const p = s.persons.qing;
  p.money = money;
  p.flags = p.flags.filter((f) => !G("JOB_DROPS").includes(f)).concat(flags);
  for (const [id, n] of Object.entries(lv)) G("pursuitGain")(s, C, "qing", hob(id), C.pursuits.xp[n - 1], 10, { xp: 0, s: {}, money: 0 });
  for (const [id, n] of Object.entries(lv)) if (G("pursuitLv")(p, id) < n) { p.pursuits[id].over = 10; delete p.pursuits[id].wall; G("pursuitGain")(s, C, "qing", hob(id), C.pursuits.xp[n - 1] - p.pursuits[id].xp, 10, { xp: 0, s: {}, money: 0 }); }
  for (const [id, n] of Object.entries(lv)) assert.equal(G("pursuitLv")(p, id), n);
  return s;
}
const hear = (s, body, r = "qing") => G("PART_WORK").hear(s, C, r, body);
const of = (s, r = "qing") => G("careerOf")(C, s.persons[r], G("lifeAgeAt")(s.turn));
const track = (s, r = "qing") => G("lifeTrack")(C, s.persons[r], G("lifeAgeAt")(s.turn));
/** 做 n 轮，返回每一轮 */
function rounds(s, id, way, n, on = () => {}) {
  assert.equal(G("freeDo")(s, C, "qing", id, way), null);
  const out = [];
  let k = s.free.who.qing.k;
  for (let t = 0; out.length < n && t < 400000; t++) {
    G("freeTick")(s, C, 0.3, 0.1, 3);
    const d = s.free.who.qing;
    if (s.free.knock) on(s);
    if (!d) assert.equal(G("freeDo")(s, C, "qing", id, way), null);
    else if (d.k !== k) { k = d.k; if (d.last) out.push(d.last); s.persons.qing.needs = { hunger: 90, energy: 90, mood: 80, clean: 80 }; }
  }
  return out;
}

// ---------- 1. 干哪一行只看标记 ----------
{
  for (const k of W.careers) assert.equal(of(lifeAt(30, { flags: k.all ? J(k.flags) : [k.flags[0]] })).id, k.id, k.id);
  assert.equal(of(lifeAt(30, { flags: ["job_pull"] })).id, "office");
  assert.equal(of(lifeAt(30, { flags: ["left_city"] })).id, "office", "在外地上班的");
  assert.equal(of(lifeAt(30, { flags: ["job_desk", "own_shop"] })).id, "shop", "开了铺子的按铺子算");
  assert.deepEqual(J(of(lifeAt(40, { flags: ["job_succeed", "laid_off", "no_job"] }))), { id: "", why: "none" });
  assert.deepEqual(J(of(lifeAt(26, { flags: ["phd"] }))), { id: "", why: "study" });
  assert.equal(of(lifeAt(18)).why, "small");
  // 别的行当做不了，自己这行做得了；没着落的先找工作
  const s = lifeAt(25, { flags: ["job_craft"] }), cant = (x, id) => G("pursuitCant")(x, C, "qing", hob(id), hob(id).ways[0]);
  assert.equal(cant(s, "craft"), null);
  assert.equal(cant(s, "med"), "你不干这一行");
  assert.equal(cant(lifeAt(40, { flags: ["no_job"] }), "craft"), "先找份工作");
  // 每一行的路和工钱跟着标记走，升一级路也换一条、工钱高一截
  for (const id of ["chef", "news", "art", "coach", "med"]) {
    const pay = [[], ["rank1"], ["rank1", "rank2"]].map((up, i) => { const t = track(lifeAt(40, { flags: [...J(career(id).flags), ...up] })); assert.equal(t.id, `${career(id).flags[0]}${["", "_r1", "_r2"][i]}`); return t.duty.money; });
    assert.ok(pay[0] < pay[1] && pay[1] < pay[2], `${id} 升一级多挣一截：${pay}`);
  }
  for (const k of W.careers) { const s1 = lifeAt(24, { flags: J(k.flags) }), t = track(s1); assert.ok(t.duty && t.duty.money > 0, `${k.id} 有一份工`); }
  console.log(`✓ ${W.careers.length} 行：标记认得出是哪一行，别行的活做不了`);
}

// ---------- 2. 换一行 ----------
{
  const s = lifeAt(30, { flags: ["job_desk", "rank1"], lv: { read: 6 } }), p = s.persons.qing;
  assert.equal(hear(s, { hire: "med" }), career("med").need.say);
  assert.equal(hear(s, { hire: "office" }), "正干着这一行");
  assert.equal(hear(s, { hire: "zz" }), "没有这一行");
  assert.equal(hear(s, { hire: "news" }), null, "读书六级，报馆收");
  assert.equal(of(s).id, "news");
  assert.ok(!p.flags.includes("job_desk") && !p.flags.includes("rank1") && p.flags.includes("switched"), "原来那一行、升到的级都摘了");
  assert.equal(track(s).id, "job_news", "第二天就去报馆上班");
  assert.equal(G("pursuitLv")(p, "news"), 2, "读书的底子，起步高两级");
  assert.deepEqual(J(p.job.was ?? []), [], "没停下来干过的，不算有老同事");
  assert.equal(hear(s, { hire: "chef" }), null);
  assert.deepEqual(J(p.job.was), ["news"]);
  assert.ok(G("PART_WORK").visits.call(null, Object.assign(s, { free: s.free ?? { who: {} } }), C, "qing").some((v) => v.text.includes("老段")), "从前的搭档捎话来");
  // 掉过头回去，级数还在
  s.free = undefined;
  assert.equal(hear(s, { hire: "news" }), null);
  assert.equal(G("pursuitLv")(p, "news"), 2);
  // 在念书的、太小的换不了
  assert.match(hear(lifeAt(25, { flags: ["grad"] }), { hire: "chef" }), /念书/);
  assert.match(hear(lifeAt(18), { hire: "chef" }), /22/);
  console.log("✓ 换一行：门槛、起步、摘干净、老搭档还认得");
}

// ---------- 3. 开店、两个人守一间 ----------
{
  const s = lifeAt(32, { flags: ["job_cook"], lv: { chef: 6 }, money: 50 }), p = s.persons.qing, noodle = W.shops.find((k) => k.id === "noodle");
  assert.equal(hear(s, { open: "clinic" }), "医院六级");
  assert.equal(hear(lifeAt(32, { flags: ["job_cook"], lv: { chef: 6 }, money: 3 }), { open: "noodle" }), "本钱还差一点");
  assert.equal(hear(lifeAt(32, { flags: ["left_city", "sk_cook"], money: 90 }), { open: "noodle" }), "人在外地，回来再开");
  assert.equal(hear(s, { open: "noodle" }), null);
  assert.equal(p.money, 50 - noodle.cost);
  assert.equal(track(s).id, "job_own");
  assert.equal(of(s).id, "shop");
  const sign = G("careerSign")(s, C, "qing");
  assert.equal(sign, p.name.slice(-1) + "记面馆");
  assert.ok(s.log.at(-1).text.includes(sign) || s.log.some((e) => e.text.includes(sign)), "长卷上记着哪天开的张");
  assert.equal(G("pursuitCant")(s, C, "qing", hob("chef"), hob("chef").ways[0]), null, "面馆里照样颠勺");
  assert.equal(hear(s, { open: "grocer" }), "先守好这一间");
  // TA 来一起守
  const before = s.bond.close;
  assert.equal(hear(s, { join: true }, "mei"), null);
  assert.equal(of(s, "mei").id, "shop");
  assert.equal(G("careerSign")(s, C, "qing"), G("careerSign")(s, C, "mei"), "一块招牌");
  assert.equal(G("careerSign")(s, C, "qing").length, sign.length + 1, "两个人的字");
  assert.ok(s.bond.close > before);
  // 招牌货一样样添出来，客人越来越多
  const made = rounds(s, "shop", "wk_sh_mind", 60).filter((t) => t.made).map((t) => t.made.title);
  assert.ok(made.includes(noodle.goods[0].title) && made.includes(noodle.goods[1].title), made.join());
  assert.ok(G("careerTill")(s, "mei").guests > 100 && G("careerTill")(s, "mei") === p.job.shop, "账记在一本上");
  // 换走了，店就没了；JSON 往返一字不差
  assert.deepEqual(J(s.persons.qing.job), JSON.parse(JSON.stringify(s.persons.qing.job)));
  assert.equal(hear(s, { hire: "chef" }), null);
  assert.ok(!p.flags.includes("own_shop") && !p.job.shop);
  assert.equal(G("careerJoin")(lifeAt(30, { flags: ["job_desk"] }), C, "qing"), "TA 还没有店");
  console.log(`✓ 开店：「${sign}」开张、两个人的字、招牌货、客人，账记在一处`);
}

// ---------- 4. 从新来的干到升职：考评、交代的活、对头、三个人 ----------
{
  const s = lifeAt(27, { flags: ["job_desk"], seed: 13 }), p = s.persons.qing, seen = [];
  const all = rounds(s, "office", "wk_of_copy", 230, (x) => { // 七级起大活也占来问的空，多走几轮
    const k = x.free.knock, v = G("freeAskView")(x, C);
    if (k.id.startsWith("wk_")) seen.push([k.id, v.text, v.who]);
    G("freeAskPick")(x, C, "qing", 0);
  });
  const made = all.filter((t) => t.made).map((t) => t.made.head);
  assert.ok(made.filter((t) => t === "季度考评").length >= 3, "隔一阵考评一回");
  assert.ok(p.job.foe > 200, "对头也在往上走");
  assert.ok(p.flags.includes("wk_lead") || G("pursuitLv")(p, "office") < 6, "六级那天问一回往哪头走");
  const people = seen.filter((x) => x[0].startsWith("wk_b")).map((x) => x[2]);
  assert.ok(new Set(people).size < people.length, `同一个人来过不止一回：${people}`);
  assert.equal(new Set(seen.filter((x) => x[0].startsWith("wk_b")).map((x) => x[0])).size, people.length, "一件事只来一回");
  // 五级、二十七岁：主线那一级跟上了，工钱涨了
  assert.ok(G("pursuitLv")(p, "office") >= 5);
  assert.ok(p.flags.includes("rank1"));
  assert.equal(track(s).id, "job_desk_r1");
  // 老干头一级的活，考评上不去
  const lazy = lifeAt(27, { flags: ["job_desk"], lv: { office: 5 } });
  rounds(lazy, "office", "wk_of_copy", 36);
  assert.equal(lazy.persons.qing.job.grade, "poor", "五级的人天天抄文件，评不上");
  const keen = lifeAt(27, { flags: ["job_desk"], lv: { office: 5 } });
  rounds(keen, "office", "wk_of_lead", 36);
  assert.notEqual(keen.persons.qing.job.grade, "poor");
  console.log(`✓ 上班：${all.length} 轮升到 ${G("careerTitle")(C, p, "office", G("pursuitLv")(p, "office"))}，来过 ${people.length} 回人（${people.join("、")}）`);
}

// ---------- 5. 上回挑了什么，这回认得 ----------
{
  for (const k of W.careers) for (const [i, b] of k.beats.entries()) {
    if (b.text.length < 2) continue;
    const prev = k.beats.slice(0, i).map((x, n) => [x, n]).filter(([x]) => x.who === b.who).at(-1)[1];
    const j = { got: { [prev]: "a" } };
    assert.equal(G("careerLast")(k, j, i), "a");
    j.got[prev] = "b";
    assert.equal(G("careerLast")(k, j, i), "b");
  }
  const s = lifeAt(27, { flags: ["job_desk"], lv: { office: 4 } });
  const j = G("careerJob")(s, C, "qing");
  G("freeDo")(s, C, "qing", "office", "wk_of_copy");
  j.n = 20; j.got = { 0: "b", 1: "b" };
  const texts = G("PART_WORK").asks(s, C, "qing").map((a) => a.text);
  assert.ok(texts.includes(career("office").beats[3].text[1]), "孙姐记得饭盒搁在暖气上");
  assert.ok(texts.every((t) => [...t].length <= 32));
  G("PART_WORK").picked(s, C, "qing", "wk_b3", 0);
  assert.equal(j.got[3], "a");
  assert.equal(j.beat, 20, "说过话，歇一阵再来人");
  assert.equal(G("PART_WORK").asks(s, C, "qing").filter((a) => a.id.startsWith("wk_b")).length, 0);
  console.log("✓ 同一个人再来，说的是上回那件事");
}

// ---------- 6. 主线和级数互相跟上；不点的人关口的线不动 ----------
{
  const s = lifeAt(28, { flags: ["job_teach", "rank1"] });
  G("PART_WORK").turn(s, C);
  assert.equal(G("pursuitLv")(s.persons.qing, "teach"), 5, "主线当上班主任的，级数跟到五级");
  assert.equal(G("careerTitle")(C, s.persons.qing, "teach", 5), "班主任");
  const plain = lifeAt(22, { flags: ["job_desk"] });
  for (let i = 0; i < 60; i++) G("PART_WORK").turn(plain, C);
  assert.equal(G("pursuitLv")(plain.persons.qing, "office"), 4, "平常上班最多干到四级");
  const up = C.events.find((e) => e.id === "m_rise").options.find((o) => o.id === "up_desk");
  const at = (flags) => { const x = lifeAt(26, { flags: ["job_desk", ...flags] }); for (const k of ["body", "mind", "charm", "luck"]) x.persons.qing.stats[k] = up.min - 0.15; x.world.event = { eventId: "m_rise", kind: "milestone", roles: ["qing"], choices: {}, shadow: [] }; return (G("lifeMilestoneLocks")(x, C) || {}).qing?.up_desk; };
  assert.match(at(["pu_office_4"]) ?? "", /分，线是/, "平常人的线一分不动");
  assert.equal(at(["pu_office_5"]), undefined, "停下来干到组长的，站住脚那道关低两分");
  // 每一行都有八级九级十级的两套叫法
  for (const k of W.careers) { const q = { job: { id: k.id, path: "hand" } }; assert.equal(G("careerTitle")(C, q, k.id, 10), k.fork.hand.ranks[2]); }
  console.log("✓ 主线升了级、级数升到了，两边互相跟上；不点的人线不动");
}

// ---------- 7. 盼头、存档修复 ----------
{
  const s = lifeAt(30, { flags: ["job_cook", "sk_cook"], lv: { chef: 5 }, money: 20 }), aims = J(G("PART_WORK").aims(s, C, "qing"));
  assert.deepEqual(aims.map((a) => a.span), ["now", "now", "years", "life", "years", "years"], "刚升上来的那级也交（满的），盼头那边才认得出是做成了");
  assert.ok(aims.every((a) => a.name && a.need > 0 && a.have <= a.need && a.done));
  assert.ok(aims.some((a) => a.id.startsWith("wk_shop_")));
  G("careerJob")(s, C, "qing");
  s.persons.qing.job.shop = { k: "zz", goods: 0, n: 0, guests: 0 };
  s.persons.qing.job.task = { way: "zz", need: 3, n: 0, day: 1, turn: 1 };
  const notes = [];
  G("PART_WORK").repair(s, C, notes);
  assert.ok(!s.persons.qing.job.shop && !s.persons.qing.job.task && notes.length);
  s.persons.qing.job.id = "zz";
  G("PART_WORK").repair(s, C, notes);
  assert.equal(s.persons.qing.job, undefined);
  console.log("✓ 盼头有近有远；旧 id 摘得掉");
}

// ---------- 8. 对头的劲头、八级那个位置、十级以后带人、换着说的话、挣多少 ----------
{
  const job = (over) => { const s = lifeAt(33, { flags: ["job_cook"], lv: { chef: over.lv ?? 6 } }); G("careerJob")(s, C, "qing"); return Object.assign(s.persons.qing.job, { n: 50, rev: 40, beat: 50 }, over.job), s; };
  const seat = (s) => { G("freeStart")?.(s); return G("careerSeat")(s, C, "qing", career("chef"), s.persons.qing.job, G("pursuitLv")(s.persons.qing, "chef")); };
  const top = C.pursuits.xp, [name, win, lose, back] = career("chef").seat;
  const s = job({ job: { foe: 10 } });
  assert.equal(seat(s), null);
  assert.equal(s.persons.qing.job.seat, "open", "两个人都没到八级，位置空着");
  assert.ok(G("PART_WORK").view(s, C).qing.seat === "open");
  s.persons.qing.job.foe = top[7] + 1;
  assert.deepEqual([seat(s).text, s.persons.qing.job.seat], [lose, "foe"], "对头先到八级，让它坐了");
  assert.equal(seat(s), null, "只说一回");
  const w = job({ lv: 8, job: { foe: 10, seat: "open" } });
  assert.deepEqual([seat(w).title, w.persons.qing.job.seat], [name, "me"], "自己先到");
  const b = job({ lv: 10, job: { foe: top[9], seat: "foe" } });
  assert.equal(seat(b).text, back, "十级那天又空出来");
  assert.equal(seat(job({ lv: 9, job: { foe: 10 } })), null, "来的时候就过了八级的，没有这回事");
  assert.ok(win);
  // 带人：来、四步、出师，换下一个；没到十级不来
  const h = job({ lv: 10, job: { seat: "me" } }), j = h.persons.qing.job, said = [];
  G("freeStart")?.(h);
  for (let i = 0; i < 160; i++) { j.n++; const m = G("careerPupil")(h, C, "qing", j, 10); if (m) said.push(m.text); }
  const at0 = W.careers.findIndex((k) => k.id === j.id), [a1, a2] = [0, 1].map((n) => W.pupils[(at0 + n) % W.pupils.length]); // 哪一行头一个来的都不一样
  assert.deepEqual(said.slice(0, 7), [a1.in, ...J(a1.steps), a1.out, a2.in], "一个教完了再来一个");
  assert.equal(j.taught, 2);
  assert.equal(G("careerPupil")(job({}), C, "qing", {}, 9), null);
  assert.equal(new Set(W.pupils.map((x) => x.name)).size, W.pupils.length);
  // 一直能做的那几样换着说，说完一圈才回头
  for (const k of W.careers) for (const y of hob(k.id).ways) for (const m of y.makes.filter((x) => x.again)) {
    const n = m.also.length + 1, texts = Array.from({ length: n }, (_, i) => G("pursuitTold")(m, i + 1).text);
    assert.ok(n >= (y.lv >= 8 ? 6 : 3) && new Set(texts).size === n && G("pursuitTold")(m, n + 1).text === m.text, `${y.id}.${m.id} 有 ${n} 句轮着说`);
  }
  // 挣钱：一小时净攒六十到两百，家里的价目照它定
  const e = lifeAt(33, { flags: ["job_cook"], lv: { chef: 5 }, money: 0 });
  rounds(e, "chef", "wk_ck_night", 180);
  assert.ok(e.persons.qing.money > 60 && e.persons.qing.money < 200, `一小时净攒 ${e.persons.qing.money}`);
  console.log(`✓ 八级那个位置谁先到归谁；十级以后带人（${W.pupils.length} 个）；话换着说；一小时净攒 ${Math.round(e.persons.qing.money)}`);
}

// ---------- 9. 有人来请：别的行当、空着的门脸 ----------
{
  const s = lifeAt(33, { flags: ["job_desk", "pu_read_4"], lv: { office: 5, read: 6 }, money: 5 });
  assert.equal(G("freeDo")(s, C, "qing", "office", "wk_of_books"), null);
  const j = G("careerJob")(s, C, "qing"), offers = () => G("PART_WORK").asks(s, C, "qing").filter((a) => /^wk_(go|let)_/.test(a.id));
  Object.assign(j, { n: 45, rev: 40 });
  assert.equal(offers().length, 0, "还没评过优，没人来请");
  j.stars = 1;
  const [a] = offers();
  assert.equal(a.id, "wk_go_teach", "读书六级，学校来请");
  assert.ok(a.text.includes("葛老师"));
  G("PART_WORK").picked(s, C, "qing", a.id, 1);
  assert.equal(of(s).id, "office");
  j.n += 100;
  // 回绝过的不再来问，换下一家。去了，手上接着就干那边的活
  assert.equal(offers()[0].id, "wk_go_news");
  G("PART_WORK").picked(s, C, "qing", "wk_go_news", 0);
  assert.equal(of(s).id, "news");
  assert.equal(s.free.who.qing.id, "news", "过去就接着干");
  // 门脸：本钱只收一回
  const t = lifeAt(33, { flags: ["job_cook", "sk_cook", "pu_chef_4"], lv: { chef: 6 }, money: 80 }), q = t.persons.qing;
  G("freeDo")(t, C, "qing", "chef", "wk_ck_wok");
  Object.assign(G("careerJob")(t, C, "qing"), { n: 45, rev: 40 });
  const let_ = G("PART_WORK").asks(t, C, "qing").find((x) => x.id.startsWith("wk_let_")), kind = W.shops.find((x) => x.id === let_.id.slice(7));
  t.free.knock = { role: "qing", id: let_.id, part: "work", def: let_, left: 8 };
  assert.equal(G("freeAskPick")(t, C, "qing", 0), null);
  assert.equal(q.job.shop.k, kind.id);
  assert.equal(q.money, 80 - kind.cost, "本钱只收一回");
  assert.equal(t.free.who.qing.id, "shop");
  console.log(`✓ 有人来请：学校、报馆来要人、「${kind.name}」的门脸空出来，点一下就过去接着干`);
}

// ───────────────────────── 10. 把店做大，熟客记得你
{
  const s = lifeAt(33, { flags: ["job_cook", "sk_cook", "pu_chef_4"], lv: { chef: 6 }, money: 60 }), p = s.persons.qing, noodle = W.shops.find((x) => x.id === "noodle");
  assert.equal(G("careerOpen")(s, C, "qing", "noodle"), null);
  const till = p.job.shop, hear = (b) => G("PART_WORK").hear(s, C, "qing", b);
  G("freeDo")(s, C, "qing", "chef", "wk_ck_wok"); // 面馆里颠勺，熟客照样来
  assert.equal(hear({ grow: true }), "先添一样招牌货");
  till.goods = 1;
  p.money = noodle.grow[0].cost - 1;
  assert.equal(hear({ grow: true }), "钱还差一点");
  p.money = noodle.grow[0].cost + 3;
  assert.equal(hear({ grow: true }), null);
  assert.deepEqual([till.grow, p.money], [1, 3], "钱只收一回");
  assert.ok(s.log.at(-1).text.includes(noodle.grow[0].title), "长卷上记着");
  // 六回来问，第二回起说的是上回挑的那样
  let last = {};
  for (let n = 0; n < 6; n++) {
    till.n += G("JOB_REGULAR");
    const a = G("PART_WORK").asks(s, C, "qing").find((x) => /^wk_r/.test(x.id)), [i, b] = a.id.slice(4).split("_").map(Number), def = noodle.regulars[i].beats[b];
    assert.equal(a.text, def.text[b && last[i] === 1 ? 1 : 0]);
    assert.ok(!G("PART_WORK").asks(s, C, "qing").some((x) => x.id === "wk_b0"), "手上练着后厨，铺子那几位不来插话");
    s.free.knock = { role: "qing", id: a.id, part: "work", def: a, left: 8 };
    last[i] = n % 3 ? 1 : 0;
    assert.equal(G("freeAskPick")(s, C, "qing", last[i]), null);
  }
  till.n += 99;
  assert.ok(!G("PART_WORK").asks(s, C, "qing").some((x) => /^wk_r/.test(x.id)), "两位各来三回，不重来");
  assert.ok(p.flags.includes("wk_regular"));
  assert.equal(String(G("PART_WORK").view(s, C).qing.shop.met), "3,3");
  // 房东来问那一下，点了就办，也只收一回
  till.goods = 3; p.money = 200;
  for (const g of noodle.grow.slice(1)) {
    till.n += 99;
    const a = G("PART_WORK").asks(s, C, "qing").find((x) => x.id === "wk_grow"), was = p.money;
    s.free.knock = { role: "qing", id: a.id, part: "work", def: a, left: 8 };
    assert.equal(G("freeAskPick")(s, C, "qing", 0), null);
    assert.equal(p.money, was - g.cost);
  }
  assert.ok(till.grow === 3 && p.flags.includes("wk_big") && hear({ grow: true }) === "已经够大了");
  // 过了一天，账结到兜里
  const day = p.money; till.day = "x"; till.today = 500;
  G("careerShopDay")(s, C, "qing", till);
  assert.equal(p.money, day + 3); assert.equal(till.best, 500);
  assert.equal(JSON.stringify(JSON.parse(JSON.stringify(s)).persons.qing.job), JSON.stringify(p.job), "全在存档里");
  console.log("✓ 店做大三步，两位熟客各来三回，记得上回；一天一结账");
}

// ───────────────────────── 11. 大日子：上四天班轮一个，早上说一声，干难的活才漂亮
{
  const play = (way) => {
    const s = lifeAt(33, { flags: ["job_cook"], lv: { chef: 6 } }), p = s.persons.qing, out = [], k = career("chef"), w = hob("chef").ways.find((x) => x.id === way);
    G("freeDo")(s, C, "qing", "chef", way);
    G("careerJob")(s, C, "qing");
    for (let d = 1; d <= 9; d++) {
      s.free.day = d;
      for (let n = 0; n < 9; n++) { const m = G("careerBig")(s, "qing", k, p.job, 6, w); if (m) out.push([d, m.title, m.text]); if (d === 4 && !n) { assert.ok(s.free.visit.text.startsWith("今天" + k.days[0].name)); assert.ok(G("PART_WORK").boost(s, C, "qing", hob("chef"), w).by.includes(k.days[0].name), "那天手快"); assert.equal(G("PART_WORK").view(s, C).qing.big.length, 3); } }
    }
    return { out, k, s };
  };
  const hard = play("wk_ck_wok"), easy = play("wk_ck_wash");
  assert.deepEqual(hard.out, [[4, hard.k.days[0].name, hard.k.days[0].good[0]], [8, hard.k.days[1].name, hard.k.days[1].good[0]]]);
  assert.equal(easy.out[0][2], easy.k.days[0].fair, "挑轻省的干，凑合过去");
  // 干到一半歇了，第二天补一张凑合的
  const { s } = hard, p = s.persons.qing; p.job.work = 11; s.free.day = 20;
  assert.equal(G("careerBig")(s, "qing", hard.k, p.job, 6, hob("chef").ways[0]), null);
  s.free.day = 21;
  assert.equal(G("careerBig")(s, "qing", hard.k, p.job, 6, hob("chef").ways[0]).text, hard.k.days[2].fair);
  assert.equal([4, 5, 12, 13, 16, 24, 28].map((w) => G("careerYear")(hard.k, { work: w })).join(""), "0000110", "三个轮完换一年的话");
  for (const c of W.careers) assert.ok(c.days.length >= 3 && c.days.every((d) => d.in.length === 2 && d.good.length === 2));
  console.log("✓ 大日子：四天一个，早上说一声，干难的活才办得漂亮");
}

// ───────────────────────── 12. 自己做的摆进自己的店；两个人守着的，TA 做的也摆
{
  const s = lifeAt(33, { flags: ["job_desk", "pu_read_5"], money: 60 }), p = s.persons.qing;
  assert.equal(G("careerOpen")(s, C, "qing", "books"), null);
  G("freeStart")(s);
  const till = p.job.shop, work = (id, title, by, q, tag = "poem", k = "read") => ({ id, p: k, m: "x", by, with: false, age: 20, turn: 40, title, q, tag, at: "home" });
  s.works = [work(1, "第七级", "qing", 60), work(2, "《河对岸》", "qing", 90, "mybook"), work(3, "TA 写的", "mei", 99), work(4, "一本闲书", "qing", 99, "book"), work(5, "一张画", "qing", 99, "poem", "paint")];
  const day = () => { s.free.day++; till.today = 0; G("careerShopDay")(s, C, "qing", till); };
  day();
  assert.deepEqual([...till.hung], [2], "先摆最好的，别人写的、别的线的不算");
  assert.ok(s.free.visit.text.includes("《河对岸》"), "书名号不重");
  assert.equal(till.today, G("JOB_GROW").hang);
  day(); day();
  assert.deepEqual([...till.hung], [2, 1], "一件只摆一回");
  assert.equal(String(G("PART_WORK").view(s, C).qing.shop.hung), "河对岸,第七级");
  assert.equal(G("careerJoin")(s, C, "mei"), null);
  day();
  assert.deepEqual([...till.hung], [2, 1, 3], "一起守着了，TA 写的也摆");
  for (const k of W.shops) if (k.show) assert.equal(k.show.say.length, 3);
  console.log("✓ 自己做的摆进自己的店，一件一回；两个人守着的都算");
}

// ───────────────────────── 13. 大活：七级来问，两件挑一件；做到一半出岔子；做成了进作品单子；九级再来另一件；没人答也做得成
{
  const s = lifeAt(33, { flags: ["job_craft"], money: 20 }), p = s.persons.qing, k = W.careers.find((x) => x.id === "craft"), PW = G("PART_WORK");
  G("careerJob")(s, C, "qing");
  G("careerLift")(s, C, "qing", "craft", 6);
  const j = p.job, def = C.pursuits.list.find((x) => x.id === "craft"), way = def.ways.find((w) => w.lv === 6);
  j.path = "hand";
  assert.equal(G("careerGreatAsk")(s, "qing", k, j, 6), null, "六级还早");
  const ask = G("careerGreatAsk")(s, "qing", k, j, 7);
  assert.equal(ask.options.map((o) => o.label).join(), k.greats.map((g) => g.name).join());
  PW.picked(s, C, "qing", "wk_great", 1);
  assert.equal(j.great.i, 1);
  const run = (n) => { const out = []; for (let i = 0; i < n; i++) { const m = G("careerGreat")(s, "qing", k, j, 7, way); if (m) out.push(m); } return out; };
  const need = G("JOB_GREAT").need;
  assert.equal(run(need[0] * 2).map((m) => m.text).join(), k.greats[1].steps.slice(0, 2).join());
  assert.equal(G("careerGreatAsk")(s, "qing", k, j, 7).text, k.greats[1].snag);
  PW.picked(s, C, "qing", "wk_snag", 1);
  assert.equal(G("careerGreatAsk")(s, "qing", k, j, 7), null, "岔子只出一回");
  assert.equal(JSON.stringify(PW.view(s, C).qing.great), JSON.stringify([k.greats[1].name, 2, 0, need[0], k.greats[1].steps[1]]));
  const end = run(need[0] * 3).pop();
  assert.equal(end.text, k.greats[1].end[1]);
  assert.equal(end.tag, "great");
  assert.equal(String(p.greats), "craft1");
  j.n += G("JOB_GREAT").rest;
  assert.equal(G("careerGreatAsk")(s, "qing", k, j, 8), null, "第二件要九级");
  assert.equal(G("careerGreatAsk")(s, "qing", k, j, 9).options[0].label, k.greats[0].name);
  PW.picked(s, C, "qing", "wk_great", 1);
  assert.equal(G("careerGreatAsk")(s, "qing", k, j, 9), null, "回了就隔一阵再问");
  j.n += G("JOB_GREAT").rest;
  PW.picked(s, C, "qing", "wk_great", 0);
  assert.equal(j.great.i, 0);
  const two = run(need[1] * 5).pop();
  assert.equal(two.text, k.greats[0].end[0], "没人答岔子也做得成，照头一样算");
  assert.equal(String(two.flags), "wk_great,wk_great2");
  assert.ok(PW.aims(s, C, "qing").some((a) => a.id === "wk_great_craft1" && a.have === a.need));
  // 真的过一轮一轮，作品单子上记得下来
  const s2 = lifeAt(33, { flags: ["job_craft"], money: 20 });
  G("careerJob")(s2, C, "qing"); G("careerLift")(s2, C, "qing", "craft", 7);
  s2.persons.qing.job.path = "hand"; s2.persons.qing.job.great = { i: 0, k: 4, n: 13.5 };
  assert.equal(G("freeDo")(s2, C, "qing", "craft", way.id), null);
  for (let i = 0; i < 6000 && s2.persons.qing.job.great; i++) G("freeTick")(s2, C, 0.3, 0.1, 3);
  assert.ok((s2.works || []).some((w) => w.title === k.greats[0].name && w.tag === "great"), "做成了进作品单子");
  assert.ok(s2.persons.qing.flags.includes("wk_great"));
  s2.persons.qing.greats = ["craft0", "gone1"];
  G("PART_WORK").repair(s2, C, []);
  assert.equal(String(G("PART_WORK").view(s2, C).qing.done), "craft0", "没有了的那一行，摘掉");
  console.log("✓ 大活两件：七级挑一件，岔子记得住，做成进单子，九级再来另一件");
}

// ---------- 14. 主线里开的店先挂招牌；好几家都有话的，轮着开口 ----------
{
  const PW = G("PART_WORK"), s = lifeAt(24, { flags: ["job_trade"], money: 1, lv: { read: 5 } }), p = s.persons.qing;
  assert.equal(of(s).id, "shop");
  assert.ok(PW.view(s, C).qing.bare, "门脸有了，还没说卖什么");
  assert.equal(G("careerOpenCant")(s, C, "qing", "grocer"), null, "挂招牌不要本钱");
  assert.equal(G("careerOpenCant")(s, C, "qing", "clinic"), W.shops.find((k) => k.id === "clinic").need.say, "不会的还是开不了");
  assert.equal(G("freeDo")(s, C, "qing", "shop", hob("shop").ways[0].id), null);
  const ask = PW.asks(s, C, "qing")[0];
  assert.equal(ask.id, "wk_kind_books_grocer");
  p.flags.push("rank1"); s.persons.qing.job.r.mate = 5;
  PW.picked(s, C, "qing", ask.id, 0);
  assert.equal(p.job.shop.k, "books");
  assert.equal(p.money, 1);
  assert.equal(p.job.r.mate, 5, "跟人的交情留着");
  assert.ok(["rank1", "own_shop", "wk_open"].every((f) => p.flags.includes(f)) && !p.flags.includes("job_trade") && !p.flags.includes("wk_moved"));
  assert.ok(s.free.who.qing, "手上的活没停");
  assert.ok(!PW.view(s, C).qing.bare);
  assert.ok(!PW.asks(s, C, "qing").some((a) => /kind/.test(a.id)));
  assert.equal(G("careerOpenCant")(s, C, "qing", "grocer"), "先守好这一间");
  const turn = G("freeAskTurn"), all = [["pair", 1], ["pair", 2], ["work", 3], ["work", 4]].map(([key, id]) => ({ key, def: { id } }));
  const heard = (spoke) => { s.free.spoke = spoke; return turn(s, all).map((x) => x.def.id).join(); };
  assert.equal(heard(undefined), "1,2", "都没开过口，照排好的先后");
  assert.equal(heard(["pair"]), "3,4");
  assert.equal(heard(["work", "pair"]), "3,4", "最久没开口的先来");
  assert.equal(heard(["pair", "folk", "work"]), "1,2");
  console.log("✓ 主线里开的店：挂招牌不要钱，级数和交情留着；几家都有话的轮着来");
}

// ---------- 15. 六级那天挑的两条路：带人的、磨手艺的 ----------
{
  const PW = G("PART_WORK"), CREW = G("JOB_CREW"), HARD = G("JOB_HARD");
  const start = (path, lv = 8, seed = 11) => {
    const s = lifeAt(33, { flags: ["job_labor"], money: 20, seed });
    G("careerJob")(s, C, "qing"); G("careerLift")(s, C, "qing", "build", lv);
    s.persons.qing.job.path = path;
    s.free = s.free || null;
    assert.equal(G("freeDo")(s, C, "qing", "build", hob("build").ways[0].id), null);
    return [s, s.persons.qing, s.persons.qing.job, career("build")];
  };
  // 带人：头一轮见着三个人；点了名的长得快；三个都出挑，打上标记；别处来要，放走了就不算在一起快的里头
  {
    const [s, p, j, k] = start("lead"), out = [];
    const turn = () => { j.n++; const m = G("careerCrew")(s, "qing", k, j); if (m) out.push(m); };
    turn();
    assert.equal(out[0].title, k.crew.map((x) => x[0]).join("、"));
    assert.equal(hear(s, { teach: 1 }), null);
    assert.equal(PW.view(s, C).qing.crew.pick, 1);
    assert.equal(hear(s, { teach: 7 }), "这会儿不用教");
    for (let i = 0; i < 400 && !out.some((m) => m.flags?.length); i++) turn();
    const best = out.filter((m) => /出挑/.test(m.head));
    assert.equal(best[0].title, k.crew[1][0], "点了名的头一个出挑");
    assert.equal(best.map((m) => m.title).sort().join(), J(k.crew).map((x) => x[0]).sort().join());
    assert.equal(String(best[2].flags), "wk_crew");
    assert.ok(out.filter((m) => /长了本事/.test(m.head)).length === 3, "每个人先长本事，再出挑");
    assert.equal(G("careerCrew")(s, "qing", k, j), null, "都出挑了，不再派");
    const x3 = G("careerCrewX")(p, k, j);
    assert.ok(x3 > 1.2, "三个人顶上来，大伙都快");
    const ask = PW.asks(s, C, "qing").find((a) => /let\d/.test(a.id));
    assert.ok(ask, "别处来要人");
    PW.picked(s, C, "qing", ask.id, 0);
    assert.ok(p.flags.includes("wk_let") && G("careerCrewX")(p, k, j) < x3);
    const next = PW.asks(s, C, "qing").find((a) => /let\d/.test(a.id));
    assert.ok(next && next.id !== ask.id, "一个人只来要一回");
    PW.picked(s, C, "qing", next.id, 1);
    assert.ok(!PW.asks(s, C, "qing").some((a) => a.id === next.id));
    // 换了行当再回来，带出来的人还在
    const did = [...p.did];
    assert.equal(hear(s, { hire: "haul" }), null);
    assert.equal(hear(s, { hire: "build" }), null);
    p.job.path = "lead"; p.job.n++; G("careerCrew")(s, "qing", k, p.job);
    assert.equal(p.did.join(), did.join());
    assert.equal(PW.view(s, C).qing.crew.at.filter((x) => x >= 2).length, 3);
  }
  // 磨手艺：一件一件来，没成的过一阵把握更大；拉上对头更稳，跟对头近一截
  {
    const [s, p, j, k] = start("hand", 6), way = hob("build").ways.at(-1);
    const go = (n, lv) => { const out = []; for (let i = 0; i < n; i++) { j.n++; const m = G("careerHard")(s, "qing", k, j, lv, way); if (m) out.push(m); } return out; };
    assert.equal(hear(s, { both: true }), "手上没有难题");
    assert.equal(go(HARD.first + 1, 6).pop().title, k.hard[0][0]);
    const odds = PW.view(s, C).qing.hard.odds;
    assert.equal(hear(s, { both: true }), null);
    assert.ok(PW.view(s, C).qing.hard.odds > odds, "拉上对头，把握大些");
    assert.equal(hear(s, { both: true }), null);
    assert.ok(!PW.view(s, C).qing.hard.both, "再点一下，自己来");
    const first = G("careerHardOdds")(j, 0, 6);
    j.hard.tries = 1;
    assert.ok(G("careerHardOdds")(j, 0, 6) > first + 0.2, "试过一回，下回把握大");
    j.hard.tries = 0;
    const seen = go(600, 10), won = seen.filter((m) => m.tag === "hard");
    assert.equal(won.map((m) => m.title).join(), k.hard.map((x) => x[0]).join(), "四件照次序做成");
    assert.equal(String(won[3].flags), "wk_hard");
    for (const m of seen.filter((m) => m.head === "这回没成")) assert.ok(k.hard.some((x) => x[2] === m.text));
    assert.ok(PW.aims(s, C, "qing").some((a) => a.id === "wk_hard_build" && a.have === 4));
    p.did.push("gone.h1");
    PW.repair(s, C, []);
    assert.ok(!p.did.includes("gone.h1"));
  }
  // 难度不够的不送来
  {
    const [s, , j, k] = start("hand", 6);
    s.persons.qing.did = ["build.h0", "build.h1", "build.h2"];
    for (let i = 0; i < 100; i++) { j.n++; assert.equal(G("careerHard")(s, "qing", k, j, 6, hob("build").ways[0]), null); }
    assert.equal(PW.view(s, C).qing.hard.lv, HARD.lv[3]);
    assert.ok(CREW.every > 0);
  }
  console.log("✓ 六级挑的两条路：带人的一个个出挑、放得走；难题一件件送来，没成的下回把握更大");
}

// ---------- 16. 六十岁退下来以后 ----------
{
  const PW = G("PART_WORK"), s = lifeAt(61, { flags: ["job_craft"], money: 20 }), p = s.persons.qing, k = career("craft"), way = hob("craft").ways[4];
  G("careerJob")(s, C, "qing"); G("careerLift")(s, C, "qing", "craft", 8);
  p.job.path = "lead"; p.job.crew = { pts: [2, 9, 1], idle: [0, 0, 0], at: 0, n: 5 };
  const made = rounds(s, "craft", way.id, 75).filter((t) => t.made).map((t) => t.made);
  const day = made.findIndex((m) => m.head === "退下来那天");
  assert.ok(day >= 0 && day < 2);
  assert.equal(p.job.off.who, k.crew[1][0], "带得最好的那个接班");
  assert.equal(made[day].text, k.off[0].replace("{人}", k.crew[1][0]));
  const back = made.filter((m) => m.head === "退下来以后");
  assert.equal(back.length, 4, "往后四回，各来一回");
  assert.ok(back.every((m) => !m.text.includes("{人}")));
  assert.ok(!made.some((m) => /师傅过目|大日子|交差|手底下/.test(m.head)), "没有考评、大日子、派下来的活");
  const v = PW.view(s, C).qing;
  assert.equal(v.off[1], 4);
  assert.ok(!("rev" in v) && !("task" in v) && !("foe" in v));
  assert.ok(!PW.asks(s, C, "qing").some((a) => /_b\d|fork|go_|let/.test(a.id)), "同事不来问了");
  assert.equal(hear(s, { hire: "haul" }), "这岁数，不换行了");
  // 还没到岁数的、刚沾边的，不退
  const young = lifeAt(50, { flags: ["job_craft"] });
  G("careerJob")(young, C, "qing"); G("careerLift")(young, C, "qing", "craft", 8);
  assert.ok(!rounds(young, "craft", way.id, 5).some((t) => t.made && /退下来/.test(t.made.head)));
  console.log("✓ 六十岁退下来：带出来的人接班，往后四回，没有考评也没人派活");
}

// ---------- 17. 老熟人：隔几年还回来 ----------
{
  const s = lifeAt(24, { flags: ["job_med", "maj_med"], money: 40 }), p = s.persons.qing, k = career("med"), way = hob("med").ways[0], heads = ["头一回见", "又来了", "隔了几年", "好些年没见", "还记得"];
  const seen = () => rounds(s, "med", way.id, 90).filter((t) => t.made && heads.includes(t.made.head)).map((t) => t.made);
  const to = (age) => { while (G("lifeTimeAt")(s.turn).age < age) s.turn++; };
  G("careerJob")(s, C, "qing");
  const first = seen();
  assert.equal(first.map((m) => m.head).join(), "头一回见,头一回见,又来了,又来了", "眼下只来两回，后头的要等几年");
  assert.equal(first.map((m) => m.title).join(), [k.known[0].who, k.known[1].who, k.known[0].who, k.known[1].who].join());
  to(29);
  assert.equal(seen().map((m) => m.head).join(), "隔了几年,隔了几年");
  // 换了行当再回来，还认得
  G("careerHire")(s, C, "qing", "haul");
  rounds(s, "haul", hob("haul").ways[0].id, 40);
  assert.ok(p.known.haul0 && p.known.med0[0] === 3);
  G("careerHire")(s, C, "qing", "med");
  to(40);
  assert.equal(seen().map((m) => m.text).join(), [k.known[0].says[3], k.known[1].says[3]].join());
  to(50); // 退下来以后也来
  const last = seen();
  assert.equal(last.map((m) => m.head).join(), "还记得,还记得");
  assert.ok(last.every((m) => s.log.some((l) => l.text === m.text)), "末一回上长卷");
  assert.equal(seen().length, 0, "五回说完就不来了");
  const v = G("PART_WORK").view(s, C).qing;
  assert.deepEqual(JSON.parse(JSON.stringify(v.known.find((x) => x[0] === "med" && x[1] === 0))), ["med", 0, 5]);
  // 没有了的那行，读档时摘掉
  p.known = { ...p.known, gone0: [2, 30] };
  G("PART_WORK").repair(s, C, []);
  assert.ok(!p.known.gone0 && p.known.med0);
  console.log("✓ 老熟人：眼下两回，隔四年、十二年、二十四年再来，换了行也认得");
}

// ---------- 18. 前头的人，后头的人：干到头还有盼头 ----------
{
  const s = lifeAt(36, { flags: ["job_craft"] }), p = s.persons.qing, k = career("craft"), way = hob("craft").ways.find((w) => w.lv >= 8), heads = ["听说了一位", "前头还有人", "赶了一半", "赶上了", "前头没人了", "后头的人"];
  const run = (n) => rounds(s, "craft", way.id, n).filter((t) => t.made && heads.includes(t.made.head)).map((t) => t.made);
  const aims = () => G("PART_WORK").aims(s, C, "qing");
  G("careerJob")(s, C, "qing");
  G("careerLift")(s, C, "qing", "craft", 7);
  p.pursuits.craft.xp = C.pursuits.xp[6]; // 刚到七级，还没人说起
  assert.ok(!("ahead" in G("PART_WORK").view(s, C).qing) && !aims().some((a) => /ahead_|front_/.test(a.id)));
  G("careerLift")(s, C, "qing", "craft", 10);
  const all = run(700), front = all.filter((m) => m.head !== "后头的人"), back = all.filter((m) => m.head === "后头的人");
  assert.equal(front.map((m) => m.title).join(), k.ahead.flatMap((x) => [x[0], x[0], x[0]]).join(), "一位一位来，一位三句");
  assert.equal(front.map((m) => m.text).join(), k.ahead.flatMap((x) => x.slice(1)).join());
  assert.equal(front.at(-1).head, "前头没人了");
  assert.ok(k.ahead.every((x) => s.log.some((l) => l.text === x[3])), "赶上的那天上长卷");
  assert.ok(p.flags.includes("wk_ahead"));
  assert.ok(G("lifeFind")(C.endings.lives, "l_wj_ahead") && C.endings.lives.findIndex((l) => l.id === "l_wj_ahead") < C.endings.lives.findIndex((l) => l.id === "l_wj_greats"), "两件大活总比前头五位先做完，结局得先看前头");
  assert.ok(back.length >= 13 && !back.some((m) => /[{}]/.test(m.text)), "后头一直有人来");
  assert.equal(new Set(back.slice(0, 13).map((m) => m.text)).size, 13, "十三个人十三样来法");
  assert.equal(p.ahead.craft[3], back.length);
  assert.deepEqual(JSON.parse(JSON.stringify(G("PART_WORK").view(s, C).qing.ahead)).slice(0, 1), [5]);
  assert.ok(aims().find((a) => a.id === "wk_front_craft").have === 5 && aims().some((a) => /^wk_behind_craft/.test(a.id) && a.have < a.need), "都赶上了，盼头还有下一个");
  // 差着级数的先不说起；干太浅的活算半轮；换行再回来接着赶
  const q = lifeAt(36, { flags: ["job_craft"] });
  G("careerJob")(q, C, "qing"); G("careerLift")(q, C, "qing", "craft", 8);
  q.persons.qing.ahead = { craft: [1, 0, 0, 0] };
  assert.equal(G("careerAhead")(q, C, "qing", k, 8, way), null);
  assert.equal(G("PART_WORK").view(q, C).qing.ahead[4], 9, "九级再打听");
  q.persons.qing.ahead = { craft: [0, 3, 1, 0], gone: [2, 0, 0, 0] };
  G("careerAhead")(q, C, "qing", k, 8, hob("craft").ways[0]);
  assert.equal(q.persons.qing.ahead.craft[1], 3.5);
  G("PART_WORK").repair(q, C, []);
  assert.ok(!q.persons.qing.ahead.gone && q.persons.qing.ahead.craft, "没有了的那行摘掉");
  // 六级往后一轮长得少，对头跟着一样慢
  assert.equal(G("pursuitSteep")(C, hob("craft"), 5), 1);
  assert.ok(G("pursuitSteep")(C, hob("craft"), 6) < 0.8 && G("pursuitSteep")(C, hob("guitar"), 9) === 1);
  console.log("✓ 前头的五位一位一位赶上，赶完了后头一直有人来，盼头不断");
}
