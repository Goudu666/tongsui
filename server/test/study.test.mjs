// 念书这条路（docs/STUDY.md）：考研 → 毕业 → 答辩 → 留校 / 研究所 → 副高 → 正高，没上大学的自考、三四十岁再考。钉住：
// 哪道门给谁开 / 走进去日子和工钱跟着换 / 不念了出得来 / 练到七级往上才低几分 / 考试排名次、压过沈舟 / 投稿会退也会登 /
// 自考本科念得完、念完能考研 / 旧存档补上 uni / 念着书的时候，要一份工作才说得通的事不来。
import assert from "node:assert/strict";
import { G, C, J, NAMES } from "./harness.mjs";

const ROLES = ["qing", "mei"];
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age === age) return t; return -1; };
const ev = (id) => C.events.find((e) => e.id === id);
const opt = (e, id) => ev(e).options.find((o) => o.id === id);
const STATS = ["body", "mind", "charm", "luck"];
const def = C.pursuits.list.find((k) => k.id === "study");

function lifeAt(seed, age, { flags = [], stat = 9.9, money = 60, lv = 0 } = {}) {
  const s = G("lifeCreate")(seed, C, undefined, "c92");
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  s.turn = turnAtAge(age);
  for (const r of ROLES) {
    const p = s.persons[r];
    for (const k of STATS) p.stats[k] = stat;
    p.money = money;
    if (lv) G("pursuitGain")(s, C, r, def, C.pursuits.xp[lv - 1], 10, { xp: 0, s: {}, money: 0 });
    for (const k of STATS) p.stats[k] = stat;
    p.flags.push(...flags);
  }
  G("worldStartDay")(s, C);
  return s;
}
function meet(s, r, id) {
  s.world.event = { eventId: id, kind: ev(id).kind, roles: [r], choices: {}, shadow: [] };
  return (G("lifeMilestoneLocks")(s, C) || {})[r] || {};
}
const choose = (s, r, id, option) => { meet(s, r, id); const out = G("worldChoose")(s, C, r, option, false); assert.equal(out.error, null, `${id}.${option}：${out.error}`); return out; };
const track = (s, r, age) => G("lifeTrack")(C, s.persons[r], age);

// ---------- 1. 从二十二岁走到四十五岁 ----------
{
  const s = lifeAt(3, 22, { flags: ["uni", "uni_near"], lv: 5 }), p = s.persons.qing, seen = [];
  const step = (age, id, option) => { s.turn = turnAtAge(age); choose(s, "qing", id, option); const t = track(s, "qing", age === 45 ? 46 : age); seen.push(`${age} ${t.label} ${t.duty.money}`); return t.id; };
  assert.equal(step(22, "m_job", "grad"), "grad");
  assert.equal(step(25, "m_grad", "phd"), "phd");
  assert.ok(!p.flags.includes("grad") && p.flags.includes("ms"), "毕了业，念研究生那段收起来");
  assert.equal(step(29, "m_phd", "stay"), "job_univ");
  assert.ok(!p.flags.includes("phd") && p.flags.includes("scholar"));
  assert.equal(step(36, "m_rise2", "ac_univ"), "job_univ_r2");
  assert.equal(step(45, "m_midlife", "prof"), "job_univ_r3");
  assert.ok(p.flags.includes("mid_post") && p.flags.includes("prof"));
  assert.equal(G("lifeTrack")(C, p, 61).id, "retired");
  console.log(`✓ 一路念上去：${seen.join(" → ")}`);
}

// ---------- 2. 门给谁开 ----------
{
  const lock = (o) => meet(lifeAt(5, 22, o), "qing", "m_job").grad;
  assert.equal(lock({ flags: ["uni"], lv: 5 }), undefined);
  assert.equal(lock({ flags: ["uni"], lv: 4 }), opt("m_job", "grad").lockBy.uni, "念过大学、级数不够：告诉还差什么");
  assert.equal(lock({ flags: [], lv: 6 }), opt("m_job", "grad").lock, "没念过大学：藏起来");
  assert.match(lock({ flags: ["uni"], lv: 5, stat: 5 }), /分，线是/);
  // 二十五、二十九那两道关只有念着的人过；念着书的不过「站住脚」
  for (const [age, id, flag] of [[25, "m_grad", "grad"], [29, "m_phd", "phd"]]) {
    assert.equal(lifeAt(6, age, { flags: ["job_desk"] }).world.fate.milestone ?? null, null, `${age} 岁：上班的人没有这道关`);
    assert.equal(lifeAt(6, age, { flags: [flag] }).world.fate.milestone, id);
  }
  assert.equal(lifeAt(6, 26, { flags: ["phd"] }).world.fate.milestone ?? null, null, "读着博士，二十六岁不过站住脚");
  // 每道关都有一条谁都走得了的
  for (const id of ["m_grad", "m_phd"]) assert.ok(ev(id).options.some((o) => !o.min && !o.cost && !o.requires), id);
  const s = lifeAt(7, 29, { flags: ["phd", "grad"], stat: 3 }), left = Object.keys(meet(s, "qing", "m_phd"));
  assert.ok(!left.includes("teach"), "答辩没过，也有去处");
}

// ---------- 3. 不念了，出得来 ----------
{
  const s = lifeAt(8, 27, { flags: ["phd"] });
  s.world.event = { eventId: "sd_third", kind: "solo", roles: ["qing"], choices: {}, shadow: [] };
  assert.equal(G("worldChoose")(s, C, "qing", "quit", false).error, null);
  assert.equal(track(s, "qing", 27).id, "job_teach_r1", "第三年不念了，第二天去中学上课");
}

// ---------- 4. 练到七级往上，几道关低几分；六级（平常写作业到得了的）一分不动 ----------
{
  const min = (id, o, lv) => G("lifeOptionMin")(opt(id, o), lifeAt(9, 42, { lv }).persons.qing);
  for (const [id, o] of [["m_gaokao", "away"], ["m_job", "grad"], ["m_midlife", "prof"]]) {
    assert.equal(min(id, o, 6), min(id, o, 0), `${id}.${o}：六级和没练一样`);
    assert.ok(min(id, o, 10) < min(id, o, 0), `${id}.${o}：十级低几分`);
  }
  const p = lifeAt(9, 42, { lv: 10 }).persons.qing;
  assert.match(G("eraLineWhy")(C, opt("m_midlife", "prof"), p.flags, false), /好好学习 10 级 -3/, "纸带上写明白为什么低");
}

// ---------- 5. 考试：念得好的进前几名、压过沈舟；不上心的名次靠后 ----------
const rounds = (s, r, way, n, each) => {
  const w = def.ways.find((x) => x.id === way), out = [];
  G("freeStart")(s); // 真走起来是先停下来的：骰子也归那一份（freeRand）
  for (let i = 0; i < n; i++) {
    const t = G("pursuitRound")(s, C, r, def, w, { spark: 1, mate: null, nth: i, at: "" }).t;
    out.push(t);
    if (each) each(t, i);
  }
  return out;
};
{
  const run = (stat, lv) => {
    const best = [];
    for (let seed = 1; seed <= 12; seed++) {
      const s = lifeAt(seed, 16, { flags: ["school_near"], stat, lv });
      for (const f of ["vocational", "zhongzhuan"]) s.persons.qing.flags = s.persons.qing.flags.filter((x) => x !== f);
      rounds(s, "qing", "st_paper", 16);
      const own = JSON.parse(s.persons.qing.pursuits.study.own);
      assert.equal(own.ex, 4, "掐表做卷子，四轮考一场");
      best.push(own.best.senior);
      if (own.best.senior === 1) assert.ok(s.persons.qing.flags.includes("st_first"));
    }
    return best.sort((a, b) => a - b)[6];
  };
  const good = run(9.4, 7), so = run(6.5, 4);
  assert.ok(good <= 3 && so > 60, `念得好的 ${good} 名，不上心的 ${so} 名`);
  const s = lifeAt(2, 30, { lv: 5 });
  rounds(s, "qing", "st_home", 20);
  assert.equal(JSON.parse(s.persons.qing.pursuits.study.own).ex, undefined, "出了学校不考试");
  console.log(`✓ 考试：五百六十个人里，心智 94 分、七级的排 ${good}，心智 65 分、四级的排 ${so}`);
}

// ---------- 6. 投稿：会退、会登，登过三篇有记号 ----------
{
  let back = 0, pubs = 0;
  for (let seed = 1; seed <= 6; seed++) {
    const s = lifeAt(seed, 27, { flags: ["uni", "phd", "maj_math"], lv: 7, stat: 9.3 });
    s.works = [];
    rounds(s, "qing", "st_write", 60, (t) => { s.persons.qing.needs = { hunger: 80, energy: 80, mood: 60, clean: 80 }; if (/退/.test(t.say || "")) back++; });
    const w = s.works.filter((x) => x.tag === "paper");
    assert.ok(w.length >= 3 && s.persons.qing.flags.includes("st_pub3"), `六十轮登了 ${w.length} 篇`);
    assert.equal(w[0].title, "《一个反例》");
    assert.equal(new Set(w.map((x) => x.title)).size, w.length, "题目不重");
    pubs += w.length;
  }
  assert.ok(back >= 4, "也有退稿");
  console.log(`✓ 投稿：六个人各写六十轮，登了 ${pubs} 篇，退了 ${back} 回`);
}

// ---------- 7. 没上过大学：自考念完本科，能去考研 ----------
{
  const s = lifeAt(4, 20, { lv: 4, stat: 9.5 }), p = s.persons.qing;
  p.flags = p.flags.filter((f) => !/^uni/.test(f));
  rounds(s, "qing", "st_zikao", 50, () => { p.needs = { hunger: 80, energy: 80, mood: 60, clean: 80 }; });
  assert.ok(p.flags.includes("sd_zk") && p.flags.includes("uni"), "专科、本科两张文凭都念下来了");
  assert.equal(G("pursuitCant")(s, C, "qing", def, def.ways.find((w) => w.id === "st_zikao")), null, "念完了还能接着考");
  s.turn = turnAtAge(22);
  assert.equal(meet(s, "qing", "m_job").grad, undefined, "自考出来的也能考研");
}

// ---------- 8. 旧存档 ----------
{
  const s = lifeAt(4, 21, { flags: ["uni_away"] });
  for (const r of ROLES) s.persons[r].flags = s.persons[r].flags.filter((f) => f !== "uni");
  s.persons.mei.flags = s.persons.mei.flags.filter((f) => f !== "uni_away");
  G("lifeRepair")(s, C);
  assert.deepEqual(J(ROLES.map((r) => s.persons[r].flags.includes("uni"))), [true, false], "旧存档里念着大学的补上 uni");
}

// ---------- 9. 念着书的人，不来要一份工作才说得通的事；每个专业四五十岁各有一件 ----------
{
  const JOB = ["cr_boss_move", "cr_yearend", "j_first_wage", "sv_files", "y_letter_city", "c_wedding", "tr_window", "fa_sea_quota"];
  for (const id of JOB) for (const f of ["grad", "phd"]) assert.ok(ev(id).requires.notFlags.includes(f), `${id} 不给念着书的人（${f}）`);
  for (const o of opt("sd_major", "math") && ev("sd_major").options) {
    const maj = o.effects.flags[0], hit = C.events.filter((e) => e.arc === "field.2" && (e.requires.flags || []).includes(maj));
    assert.equal(hit.length, 1, `${maj} 有它自己的那一天`);
    assert.ok(C.endings.lives.some((l) => (l.requires.flags || []).some((f) => /^st_f_/.test(f) && hit[0].options.every((x) => x.effects.flags.includes(f)))), `${maj} 有它自己的一生`);
    assert.ok(def.ways.some((w) => w.makes.some((m) => (m.requires.flags || []).includes(maj) && m.feat)), `${maj} 有它自己的一件大东西`);
    assert.ok(G("STUDY_PAPERS")[maj].length >= 5);
  }
  for (let lv = 0; lv <= 10; lv++) assert.ok(def.ways.some((w) => w.lv === lv || w.makes.some((m) => m.lv === lv)), `${lv} 级开得出东西`);
}

// ---------- 10. 每件事、每种结局都走得到：从生下来就有的标记和练得出来的级数出发，一轮一轮往外发 ----------
// story.test 那几千世不点爱好，这条路上的事它碰不着，在这儿按链条钉着
{
  const mine = (e) => /^sd_/.test(e.id) || e.id === "m_grad" || e.id === "m_phd";
  const own = new Set([...C.families.flatMap((f) => f.traits), "p_known"]);
  for (const k of C.pursuits.list) {
    for (let lv = 1; lv <= 10; lv++) own.add(`pu_${k.id}_${lv}`);
    for (const f of [...(k.gives ?? []), ...k.ways.flatMap((w) => w.makes.flatMap((m) => [...(m.flags ?? []), `pm_${k.id}_${m.id}`]))]) own.add(f);
  }
  const can = (rq) => [...(rq?.flags ?? []), ...(rq?.ta?.flags ?? [])].every((f) => own.has(f)) && !(rq?.flags ?? []).some((f) => (rq.notFlags ?? []).includes(f));
  for (let grew = true; grew;) {
    grew = false;
    for (const e of [...C.events, ...C.events.filter((e) => e.cue)].filter((x) => can(x.requires))) {
      const flags = [...e.options.filter((o) => can(o.requires)).flatMap((o) => o.effects?.flags ?? []), ...e.options.flatMap((o) => o.check?.success?.flags ?? []),
        ...Object.values(e.resonance ?? {}).flatMap((r) => r.flags ?? [])];
      for (const f of flags) if (!own.has(f)) { own.add(f); grew = true; }
    }
  }
  const lost = C.events.filter((e) => mine(e) && !can(e.requires)).map((e) => `${e.id}（${e.requires.flags.filter((f) => !own.has(f))}）`);
  assert.equal(lost.join("、"), "", "碰不上的事");
  for (const e of C.events.filter(mine)) for (const o of e.options) assert.ok(can(o.requires), `${e.id}.${o.id} 走不到`);
  const LIVES = ["l_field_math", "l_field_star", "l_field_bridge", "l_field_med", "l_field_word", "l_prof", "l_lab", "l_late_uni", "l_quit", "l_zikao", "l_bell", "l_sd_errata", "l_sd_flyleaf", "l_sd_errbook", "l_sd_asked"];
  for (const id of LIVES) {
    const e = C.endings.lives.find((x) => x.id === id);
    assert.ok(can(e.requires), `${id} 凑不齐：${e.requires.flags.filter((f) => !own.has(f))}`);
    // 只带着它要的那几样的人，一生小结就是它（没被排在前头的挡住）
    const p = { flags: [...e.requires.flags], stats: { body: 5, mind: 8, charm: 5, luck: 5 }, diedAtAge: 78 };
    assert.equal(C.endings.lives.find((x) => G("lifeLifeEndingOk")(p, x)).id, id);
  }
  for (const id of ["e_star", "e_lunchbox"]) assert.ok(can(C.endings.pair.find((x) => x.id === id).requires), `${id} 走得到`);
  console.log(`✓ 都走得到：${C.events.filter(mine).length} 件事、${LIVES.length + 2} 种结局，标记一件一件发得出来`);
}

// ---------- 11. 往后回来的：升得快的人也攒得下那几样；老了再碰上的还是当年那一件；让着别的剧情线 ----------
{
  const s = lifeAt(6, 15, { lv: 8, stat: 9 });
  s.works = [];
  rounds(s, "qing", "st_hard", 60, () => { s.persons.qing.needs = { hunger: 80, energy: 80, mood: 60, clean: 80 }; });
  for (const m of ["gift", "wrong", "stack"]) assert.ok(s.works.some((w) => w.m === m), `一直啃难题，${m} 也捎带着有了`);

  s.turn = turnAtAge(24);
  const gift = s.works.find((w) => w.m === "gift").id, age = () => G("lifeAgeAt")(s.turn);
  const go = (id, o) => {
    const e = ev(id), rq = e.requires.work;
    assert.ok(G("workFit")(s.works, rq, "qing", age()).length, `${id} 碰得上`);
    assert.equal(G("workPick")(s, e, "qing").id, gift, `${id} 说的是老师送的那一本`);
    s.log.push(G("lifeResolveEvent")(s, C, { eventId: id, kind: "solo", roles: ["qing"], choices: { qing: o }, shadow: [] }));
  };
  assert.equal(G("workFit")(s.works, ev("sd_pass_on").requires.work, "qing", age()).length, 0, "没来过信的，老了不提扉页");
  go("sd_flyleaf", "reply");
  s.turn = turnAtAge(45); go("sd_sickbed", "tell");
  s.turn = turnAtAge(70); go("sd_pass_on", "sign");
  assert.ok(s.persons.qing.flags.includes("sd_gift_on"));

  const back = C.events.filter((e) => /^sd_/.test(e.id) && e.weight < 1);
  assert.ok(back.length >= 23 && back.every((e) => e.arc && e.kind === "solo"), "都挂在 arc 上，一定来");
  // 爱好和工作的往事都让着爱人、心愿那些长线（0.5），彼此一样重，抽着来；别的线都在念书的前头
  const soft = (e) => /^(sd|sp|wj|wk)_/.test(e.id) || /^(pb|rb|past|mu|lv|sport|job)/.test(e.arc);
  const others = C.events.filter((e) => e.arc && !soft(e));
  assert.ok(others.length && others.every((e) => e.weight >= 1), "别的线同一天先来，不给念书的挤掉：" + others.filter((e) => e.weight < 1).map((e) => e.id).join(" "));
  console.log(`✓ 往后回来的：${back.length} 件，老师送的那本书从二十来岁问到七十岁，说的是同一本`);
}

console.log("✓ 念书这条路：门给谁开 / 换路换工钱 / 出得来 / 七级往上低几分 / 自考接得上考研 / 旧存档 / 不来说不通的事");
