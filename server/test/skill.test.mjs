// 本事（docs/SKILLS.md）：现实里一样一样学到手的东西。
// 钉住：内容接得上（每样有处学、有处用，挪线只往下）/ 报名交学费（只交一回、交不起报不上）/ 一回回记数 /
// 上满了拿到手（标记、长卷、菜单上就没了、开出营生）/ 要考的考得砸（退回差一回，再去一回接着考）/
// 外头还没有教的年头学不了 / 学到手关口的线低几分、纸带上提前说得出 / 学新东西属性顶满了也长得动 /
// 整段押上也记数 / 机器人和影子不上课（夜校除外）。
import assert from "node:assert/strict";
import { G, C, NAMES } from "./harness.mjs";

const ROLES = ["qing", "mei"];
const SLOTS = G("SLOTS");
const ON = { qing: true, mei: true };
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age === age) return t; return -1; };
const ev = (id) => C.events.find((e) => e.id === id);
const opt = (eid, oid) => ev(eid).options.find((o) => o.id === oid);
const act = (id) => C.map.actions.find((a) => a.id === id);
const spot = (id) => C.map.spots.find((sp) => sp.id === id);
const skill = (id) => C.skills.list.find((k) => k.id === id);
function at(s, r, id) { const a = s.world.actors[r]; a.x = spot(id).at[0]; a.y = spot(id).at[1]; }

/** age 岁那天（歇着的日子，没有日程挡着），停在第 slot 段。cohort：哪一年生的那一拨（c65 / c92） */
function dayAt(age, slot, cohort = "c92", seed = 11) {
  const s = G("lifeCreate")(seed, C, undefined, cohort);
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
    p.needs = { hunger: 80, energy: 90, mood: 80, clean: 80 };
    p.flags = p.flags.filter((f) => !f.startsWith("tal_") && !f.startsWith("uni_"));
    p.money = 50;
  }
  return s;
}
const doIt = (s, r, sp, a) => G("worldAct")(s, C, r, sp, true, a);
/** 这一段从头再来一回（测试里一段上好几回课：钟拨回去，定了的撤掉） */
function again(s, r) { const a = s.world.actors[r]; a.spent = 0; delete a.spentSlot; delete s.world.ready[r]; }
/** 把随机数钉住（考试用）：v 越大越考不过 */
const realRand = G("lifeRand");
const setRand = G("(function (f) { lifeRand = f; })");
const pinRand = (v) => setRand(() => v);
const freeRand = () => setRand(realRand);

// ---------- 0. 内容：每样本事有处学、有处用 ----------
{
  assert.ok(C.skills.list.length >= 8, "本事至少八样");
  const read = new Set();
  for (const a of C.map.actions) for (const f of a.requires.flags || []) read.add(f);
  for (const f of Object.keys(C.rules.daily.wageFlags || {})) read.add(f);
  for (const f of Object.keys(C.rules.lifespan.flags || {})) read.add(f);
  for (const k of C.skills.list) {
    const taught = C.map.actions.filter((a) => a.learns === k.id);
    assert.ok(taught.length > 0, `${k.name}：得有地方学`);
    for (const a of taught) assert.ok(C.map.spots.some((sp) => sp.actions.includes(a.id)), `${a.id}：得摆在哪个点位上`);
    const lines = [];
    for (const e of C.events) for (const o of e.options) for (const l of o.eraLines || []) if (l.flags[0] === "sk_" + k.id) lines.push([e.id, o.id, l.d]);
    assert.ok(lines.length > 0 || read.has("sk_" + k.id), `${k.name}：学到手得有用`);
    for (const [e, o, d] of lines) assert.ok(d < 0, `${k.name} 挪 ${e}.${o}：只往下挪`);
    assert.ok(!/\d{4}/.test(k.got), `${k.name}：不写年份`);
  }
  // 不点菜单的（机器人、影子、旧安装包）不上课：夜校是原来就有的那一样，除外
  // 原来就有、不在菜单上的四件：夜校、殷实人家的少年宫游泳、学琴和外语班（评审 #115：同一样东西，三档人家各有各的路拿到）
  const OLD = ["night_class", "swim_class", "lang_class", "piano"];
  for (const a of C.map.actions.filter((x) => x.learns && !OLD.includes(x.id))) assert.ok(a.menu, `${a.id}：上课只在菜单上`);
  for (const id of OLD) assert.ok(act(id).learns && !act(id).menu, `${id}：原来就有的事，现在也算数`);
  // 带着对门去的课不另收学费（不然等于替人报了名）；学校里跟着念的不要钱
  for (const a of C.map.actions.filter((x) => x.learns && x.bring)) assert.ok(a.learnFree || !skill(a.learns).fee, `${a.id}：带着去的课不另收学费`);
  assert.ok(act("english_corner").learnFree && act("lang_class").learnFree && !act("learn_english").learnFree);
  // 本事开出来的营生：都在菜单上，都要一样本事，挣得比别的路上那一样（2 块）多
  const jobs = C.map.actions.filter((x) => x.money > 0 && (x.requires.flags || []).some((f) => f.startsWith("sk_")));
  assert.ok(jobs.length >= 6, `本事开出来的营生 ${jobs.length} 样`);
  for (const j of jobs) assert.ok(j.money >= 3 && C.map.spots.some((sp) => sp.actions.includes(j.id)), `${j.id}：挣 ${j.money} 块，有处做`);
  for (const k of C.skills.list.filter((x) => x.fee >= 4)) assert.ok(jobs.some((j) => j.requires.flags.includes("sk_" + k.id)), `${k.name}：交了学费的本事都开得出一样营生`);
  // 不要钱、不用考、谁都上得了的那几样凑不满「技多」
  const easy = C.skills.list.filter((x) => !x.fee && !x.exam);
  assert.ok(C.skills.many > easy.length, `技多不压身：不要钱也不用考的 ${easy.length} 样凑不满（${easy.map((x) => x.name).join("、")}）`);
  assert.ok((act("night_cab").requires.flags || []).includes("sk_license"), "开夜班出租：得有驾照");
  console.log(`✓ 内容：${C.skills.list.length} 样本事，每样有处学、有处用，挪线只往下`);
}

// ---------- 1. 报名：头一回交学费，只交一回；交不起报不上 ----------
{
  const s = dayAt(20, 4);
  const k = skill("english");
  at(s, "qing", "uni_night");
  s.persons.qing.money = k.fee - 1;
  const no = doIt(s, "qing", "uni_night", "learn_english");
  assert.ok(/学费/.test(no.error || ""), `学费不够报不上名：${no.error}`);
  assert.equal(s.persons.qing.money, k.fee - 1, "没报上，钱不动");
  s.persons.qing.money = 30;
  assert.equal(doIt(s, "qing", "uni_night", "learn_english").error, null);
  const d = s.world.actors.qing.did;
  assert.equal(s.persons.qing.money, 30 - k.fee, "头一回交了学费");
  assert.equal(d.m, -k.fee, "这一回的账上记着学费");
  assert.equal(JSON.stringify(d.tp), JSON.stringify([1, k.times, k.learn]), `飘「${k.learn} 1/${k.times}」`);
  assert.equal(s.persons.qing.learn.english, 1);
  assert.equal(JSON.stringify(G("skillView")(s, C, "qing").open.learn_english), JSON.stringify([1, k.times, 0]), "按钮上：上到第 1 回，不用再交学费");
  assert.equal(JSON.stringify(G("skillView")(s, C, "mei").open.learn_english), JSON.stringify([0, k.times, k.fee]), "对门还没报名：按钮上写学费");
  again(s, "qing");
  assert.equal(doIt(s, "qing", "uni_night", "learn_english").error, null);
  assert.equal(s.persons.qing.money, 30 - k.fee, "第二回不再交学费");
  assert.equal(s.persons.qing.learn.english, 2);
  console.log(`✓ 报名：学费 ${k.fee} 块头一回交、只交一回 / 交不起报不上 / 一回回记数`);

  // ---------- 2. 上满了：拿到手 ----------
  assert.ok(k.times >= 3 && !k.exam, "这一段拿一样不用考、三回以上的本事试");
  s.persons.qing.learn.english = k.times - 1;
  again(s, "qing");
  const res = doIt(s, "qing", "uni_night", "learn_english");
  assert.equal(res.error, null);
  const d3 = s.world.actors.qing.did;
  assert.equal(d3.tie?.f, "sk_english", "上满了：拿到手");
  assert.equal(d3.tie?.k, "本事");
  assert.ok(s.persons.qing.flags.includes("sk_english"));
  assert.ok(!("english" in s.persons.qing.learn), "到手了就不再记回数");
  assert.equal(res.logs?.length, 1, "拿到手那一条长卷发出去");
  const e = s.log[s.log.length - 1];
  assert.equal(e.kind, "skill");
  assert.equal(JSON.stringify(e.skill), JSON.stringify({ role: "qing", id: "english", name: k.name }));
  assert.equal(e.text, k.got);
  again(s, "qing");
  assert.equal(doIt(s, "qing", "uni_night", "learn_english").error, "已经学会了", "学会了菜单上就没了");
  // 往后看：对门还没学，按钮上写后头最近用得着的那道关；自己学到手了就不写了
  const use = G("skillView")(s, C, "mei").use || {};
  assert.ok(Array.isArray(use.english) && use.english[1] < 0 && C.events.some((ev) => ev.kind === "milestone" && ev.title === use.english[0]), `往后看：${JSON.stringify(use.english)}`);
  assert.ok(!("english" in (G("skillView")(s, C, "qing").use || {})), "到手了的不再往后看");
  assert.equal((use.cook || [])[2], "分", "亲近的线按分说，不是块");
  for (const id in use) { const ev = C.events.find((x) => x.kind === "milestone" && x.title === use[id][0]); assert.ok(ev.age >= 20, `${id}：只看还没过的关（${ev.title}）`); }
  // 键的先后就是关口的远近（近的在前）：客户端纸带上「往后用得着」照这个先后挑头两样（goal_panel.gd 的 soon_list）
  const useAges = Object.keys(use).map((id) => C.events.find((x) => x.kind === "milestone" && x.title === use[id][0]).age);
  assert.deepEqual(useAges, useAges.slice().sort((x, y) => x - y), `往后看：近的关口排前头（${useAges}）`);
  const v = G("skillView")(s, C, "qing");
  assert.ok(v.got.includes("english") && !("learn_english" in v.open));
  console.log("✓ 上满了：打上标记 / 记一条长卷 / 菜单上就没了");
}

// ---------- 3. 要考的：考砸了退回差一回，再去一回接着考；考过了开出营生 ----------
{
  const s = dayAt(24, 3);
  const k = skill("license");
  at(s, "qing", "drive_yard");
  s.persons.qing.learn = { license: k.times - 1 };
  pinRand(0.999);
  assert.equal(doIt(s, "qing", "drive_yard", "learn_drive").error, null);
  const d = s.world.actors.qing.did;
  assert.equal(JSON.stringify(d.tp), JSON.stringify([k.times - 1, k.times, k.exam.fail]), `没考过：飘「${k.exam.fail}」`);
  assert.ok(!s.persons.qing.flags.includes("sk_license"));
  assert.equal(s.persons.qing.learn.license, k.times - 1, "退回差一回");
  assert.equal(s.persons.qing.money, 50, "补考不再交学费");
  again(s, "qing");
  pinRand(0);
  assert.equal(doIt(s, "qing", "drive_yard", "learn_drive").error, null);
  freeRand();
  assert.ok(s.persons.qing.flags.includes("sk_license"), "再去一回，考过了");
  // 把握跟着本事走：心智体魄高的更有把握
  const lo = G("skillExamChance")(C, { stats: { body: 3, mind: 3, charm: 5, luck: 5 }, flags: [] }, k.exam);
  const hi = G("skillExamChance")(C, { stats: { body: 8, mind: 8, charm: 5, luck: 5 }, flags: [] }, k.exam);
  assert.ok(lo < 0.4 && hi > 0.8, `路考的把握：三分的人 ${lo}，八分的人 ${hi}`);
  // 开夜班出租：有驾照才轮得到
  const s2 = dayAt(24, 4);
  at(s2, "qing", "drive_yard");
  assert.notEqual(doIt(s2, "qing", "drive_yard", "night_cab").error, null, "没驾照开不了出租");
  s2.persons.qing.flags.push("sk_license");
  const before = s2.persons.qing.money;
  assert.equal(doIt(s2, "qing", "drive_yard", "night_cab").error, null);
  assert.ok(s2.persons.qing.money > before, "开一晚上出租挣着钱了");
  console.log(`✓ 要考的：没考过退回差一回、不再交学费 / 再去一回考过了 / 把握 ${Math.round(lo * 100)}% ~ ${Math.round(hi * 100)}% / 有驾照开得了夜班出租`);
}

// ---------- 4. 年头：外头还没有教的学不了 ----------
{
  const s = dayAt(20, 4, "c65");
  at(s, "qing", "uni_night");
  assert.equal(doIt(s, "qing", "uni_night", "learn_computer").error, "外头还没有教这个的", "六五年生的二十岁：还没有电脑班");
  assert.ok(!("learn_computer" in G("skillView")(s, C, "qing").open), "菜单上不摆");
  assert.equal(doIt(s, "qing", "uni_night", "learn_english").error, null, "外语班那时候已经有了");
  console.log("✓ 年头：六五年生的二十岁学不了电脑，学得了外语");
}

// ---------- 5. 用处：关口的线低几分，纸带上提前说得出 ----------
{
  const s = dayAt(24, 4);
  const p = s.persons.qing;
  p.flags = p.flags.filter((f) => !f.startsWith("job_")).concat(["job_craft"]);
  p.stats.mind = 8;
  const o = opt("m_rise", "to_desk");
  const base = G("lifeOptionMin")(o, p);
  const goal = G("lifeGoal")(s, C, "qing");
  assert.equal(goal.id, "m_rise");
  const line = goal.lines.find((l) => l.id === "to_desk");
  assert.ok(line && !line.ok, "上夜大考进机关：还没够着");
  const hint = (line.sk || []).find((h) => h.id === "diploma");
  assert.ok(hint, "纸带上说得出：夜大文凭挪得动这条线");
  assert.equal(JSON.stringify(hint), JSON.stringify({ id: "diploma", name: "夜大文凭", can: "有夜大文凭", d: -6, n: 0, times: skill("diploma").times }));
  p.learn = { diploma: 3.5 };
  assert.equal(G("lifeGoal")(s, C, "qing").lines.find((l) => l.id === "to_desk").sk.find((h) => h.id === "diploma").n, 3.5, "上到第几回跟着走");
  p.flags.push("sk_diploma");
  assert.equal(Math.round((base - G("lifeOptionMin")(o, p)) * 10), 6, "文凭到手：线低 6 分");
  const after = G("lifeGoal")(s, C, "qing").lines.find((l) => l.id === "to_desk");
  assert.equal(after.need, line.need - 6, "纸带上的线跟着低了");
  assert.ok(/夜大文凭 -6/.test(after.era || ""), `纸带上写着为什么低了：${after.era}`);
  assert.ok(!(after.sk || []).some((h) => h.id === "diploma"), "到手了就不再提示");
  // 锁上那句、差几分用的是同一条线
  p.stats.mind = base - 0.3;
  assert.equal(G("lifeOptionLock")(ev("m_rise"), o, { ...p, money: 99 }, 0), null, "有文凭：差三分的人过得去");
  assert.notEqual(G("lifeOptionLock")(ev("m_rise"), o, { ...p, money: 99, flags: p.flags.filter((f) => f !== "sk_diploma") }, 0), null, "没文凭：过不去");
  // 积蓄的线按块挪
  const tl = opt("m_rise2", "top_labor");
  assert.equal(G("lifeOptionMin")(tl, { flags: [] }) - G("lifeOptionMin")(tl, { flags: ["sk_license"] }), 10, "有驾照：自己拉一班人少要十块本钱");
  // 工钱：有文凭的高一小截
  assert.ok(C.rules.daily.wageFlags.sk_diploma > 1 && C.rules.daily.wageFlags.sk_diploma <= 1.1);
  console.log("✓ 用处：文凭到手那条线低 6 分 / 纸带上提前说、到手以后写明 / 锁和线是同一个数 / 积蓄的线按块挪");
}

// ---------- 6. 学新东西，属性顶满了也长得动 ----------
{
  const grow = (actionId, spotId) => {
    const s = dayAt(24, 4);
    const p = s.persons.qing;
    p.stats.mind = 9.6;
    p.born.mind = 2; // 底子低、长到了头：别的事只剩 floor 那一点
    at(s, "qing", spotId);
    assert.equal(doIt(s, "qing", spotId, actionId).error, null, actionId);
    return p.stats.mind - 9.6;
  };
  const learn = grow("learn_computer", "uni_night");
  const plain = grow("read_store", "book_shelf");
  assert.ok(learn > plain * 2, `顶满了的人：上一回电脑班长 ${learn.toFixed(3)}，蹲书店只长 ${plain.toFixed(3)}`);
  console.log(`✓ 学新东西：心智 96 分的人上一回课长 ${(learn * 10).toFixed(2)} 分，蹲书店 ${(plain * 10).toFixed(2)} 分`);
}

// ---------- 7. 整段押上（不点「做一回」的旧按法、机器人上夜校）也记数、也拿得到手 ----------
{
  const s = dayAt(20, 4);
  const p = s.persons.qing;
  const k = skill("diploma");
  at(s, "qing", "uni_night");
  p.learn = { diploma: k.times - 1 };
  pinRand(0);
  assert.equal(G("worldAct")(s, C, "qing", "uni_night", false).error, null, "不点菜单：轮到夜校");
  assert.equal(s.world.actors.qing.action, "night_class");
  G("worldPass")(s, C, "mei");
  const sent = [];
  const didBefore = (s.world.actors.qing.did && s.world.actors.qing.did.n) || 0;
  for (let i = 0; i < 4000 && !p.flags.includes("sk_diploma") && s.world.slot === 4; i++) {
    const tick = G("worldAdvance")(s, C, 0.1, ON);
    for (const e of (tick && tick.entries) || []) sent.push(e);
  }
  freeRand();
  assert.ok(p.flags.includes("sk_diploma"), "整段上完：文凭到手");
  assert.ok(s.log.some((e) => e.kind === "skill" && e.skill.id === "diploma"), "长卷上有这一条");
  // 评审 #115：这条路以前闷声到手，屏幕上没有印、对门那边也没那一行字
  assert.equal(sent.filter((e) => e.kind === "skill" && e.skill.id === "diploma").length, 1, "到手那一条当场发出去，只发一回");
  assert.equal(s.log.filter((e) => e.kind === "skill" && e.skill.id === "diploma").length, 1, "长卷里也只记一回");
  const skillAt = sent.findIndex((e) => e.kind === "skill");
  const dayAt2 = sent.findIndex((e) => e.kind === "day");
  assert.ok(dayAt2 < 0 || skillAt < dayAt2, "晚上那一段上完天就收了：到手那条排在收工那条前头");
  // 印挂在 did 上（晚上那段收工时 did 跟着清掉，那一回只有那行字）：单独结算一回看
  const s2 = dayAt(20, 4);
  const p2 = s2.persons.qing;
  at(s2, "qing", "uni_night");
  p2.learn = { diploma: k.times - 1 };
  pinRand(0);
  assert.equal(G("worldAct")(s2, C, "qing", "uni_night", false).error, null);
  const got = G("worldFinish")(s2, C, "qing");
  freeRand();
  const did = s2.world.actors.qing.did;
  assert.ok(got.length === 1 && got[0].kind === "skill" && got[0].skill.id === "diploma", "结算返回到手那一条");
  assert.ok(did && did.n === didBefore + 1 && did.a === "night_class" && did.tie && did.tie.f === "sk_diploma" && did.tie.k === "本事", "did 上挂着那枚印：" + JSON.stringify(did));
  assert.equal(s2.world.actors.qing.action, null, "事做完了，手上空着");
  // 没上满的那一回：did 上是「上了几回」那行小字，不发长卷
  const s3 = dayAt(20, 4);
  at(s3, "qing", "uni_night");
  s3.persons.qing.money = 50;
  assert.equal(G("worldAct")(s3, C, "qing", "uni_night", false).error, null);
  assert.equal(G("worldFinish")(s3, C, "qing").length, 0, "头一回：没有长卷");
  const did3 = s3.world.actors.qing.did;
  assert.ok(did3 && did3.tp && did3.tp[1] === k.times && !did3.tie, "did 上是回数：" + JSON.stringify(did3));
  console.log("✓ 整段押上：夜校照样记回数，上满考过拿到文凭 / 到手那条当场发出去 / did 上挂印和回数");
}

// ---------- 8. 技多不压身 ----------
{
  const s = dayAt(30, 3);
  const p = s.persons.qing;
  p.flags.push("sk_swim", "sk_cook", "sk_taiji", "sk_abacus", "sk_run");
  assert.equal(C.skills.many, 6);
  assert.ok(!p.flags.includes("sk_many"), "不要钱的五样不算技多");
  p.learn = { grade: skill("grade").times - 1 };
  at(s, "qing", "bike_bench");
  pinRand(0);
  assert.equal(doIt(s, "qing", "bike_bench", "learn_craft").error, null);
  freeRand();
  assert.ok(p.flags.includes("sk_grade") && p.flags.includes("sk_many"), `第 ${C.skills.many} 样到手：打上 sk_many`);
  console.log(`✓ 学到手 ${C.skills.many} 样：打上 sk_many`);
}

// ---------- 9. 影子不替不在的人交学费（评审 #115）----------
{
  let paid = 0, followed = 0, free = 0;
  for (let i = 0; i < 60; i++) {
    const s = dayAt(30, 3, "c92", 100 + i);
    at(s, "qing", "drive_yard"); at(s, "mei", "drive_yard");
    assert.equal(doIt(s, "qing", "drive_yard", "learn_drive").error, null);
    const m0 = s.persons.mei.money;
    s.world.actors.mei.shadow = true;
    G("worldShadowStep")(s, C, "mei");
    if (s.world.actors.mei.action === "learn_drive") followed++;
    for (let k = 0; k < 4000 && s.world && s.world.slot === 3; k++) G("worldAdvance")(s, C, 1, { qing: false, mei: false }, null);
    if (s.persons.mei.money < m0 - 20 || (s.persons.mei.learn && s.persons.mei.learn.license)) paid++;
  }
  assert.equal(followed, 0, "没报过名的影子不跟着去驾校");
  assert.equal(paid, 0, "不在的人一分学费没交、一回没记");
  // 报了名的照跟（不再交钱）
  for (let i = 0; i < 60; i++) {
    const s = dayAt(30, 3, "c92", 100 + i);
    at(s, "qing", "drive_yard"); at(s, "mei", "drive_yard");
    s.persons.mei.learn = { license: 1 };
    doIt(s, "qing", "drive_yard", "learn_drive");
    s.world.actors.mei.shadow = true;
    G("worldShadowStep")(s, C, "mei");
    if (s.world.actors.mei.action === "learn_drive") free++;
  }
  assert.ok(free > 0, "报了名的影子照样跟着去上");
  console.log(`✓ 影子：没报过名、要交学费的课不跟（60 回 0 回）/ 报了名的照跟（${free} 回）`);
}

// ---------- 10. 过了岁数学不了的不提；不是给这个人开的班不算 ----------
{
  const s = dayAt(33, 3);
  const p = s.persons.qing;
  p.flags = p.flags.filter((f) => !f.startsWith("rank") && !f.startsWith("job_")).concat(["job_desk"]);
  const gl = G("lifeGoal")(s, C, "qing");
  const all = gl.lines.flatMap((l) => l.sk || []).map((h) => h.id);
  assert.ok(!all.includes("diploma"), `三十三岁纸带上不提夜大文凭（夜校二十九岁就不收了）：${all}`);
  const use = G("skillView")(s, C, "qing").use || {};
  assert.ok(!("diploma" in use), "按钮上往后看的也不提");
  const o = dayAt(60, 1);
  const ou = G("skillView")(o, C, "qing").use || {};
  assert.ok(!("swim" in ou) && !("cook" in ou) && "taiji" in ou, `六十岁不提会水、做饭，提太极：${Object.keys(ou)}`);
  // open 只发这个岁数上得了的课
  const open = G("skillView")(dayAt(20, 4), C, "qing").open;
  assert.ok(!("english_corner" in open) && !("learn_taiji" in open) && "learn_english" in open, `二十岁的人收到的课：${Object.keys(open)}`);
  console.log("✓ 提示：三十三岁不提夜大、六十岁不提会水和做饭 / 二十岁只收这个岁数上得了的课");
}

// ---------- 11. 同一样东西，三档人家各有各的路 ----------
{
  // 殷实人家的少年宫：上满了也是会水，被带去的对门跟着学会
  const s = dayAt(8, 3);
  const [rich, poor] = ["qing", "mei"];
  s.persons[rich].flags.push("fam_rich");
  s.persons[poor].flags = s.persons[poor].flags.filter((f) => f !== "fam_rich");
  const k = skill("swim");
  const sp = C.map.spots.find((x) => x.actions.includes("swim_class"));
  for (const r of ROLES) { at(s, r, sp.id); s.persons[r].learn = { swim: k.times - 1 }; }
  assert.equal(doIt(s, rich, sp.id, "swim_class").error, null);
  assert.ok(s.persons[rich].flags.includes("sk_swim"), "少年宫上满了：会水");
  // 学校里跟着念外语不要钱；殷实人家的外语班不另收报名费
  const t = dayAt(14, 3);
  at(t, "qing", "middle_desk");
  t.persons.qing.money = 0;
  assert.equal(doIt(t, "qing", "middle_desk", "english_corner").error, null, "一分钱没有也跟得了读");
  assert.equal(t.persons.qing.money, 0);
  assert.equal(t.persons.qing.learn.english, 1);
  assert.equal(G("skillView")(t, C, "qing").open.english_corner[2], 0, "按钮上不写学费");
  // 文凭到手以后夜校照常去（不在菜单上的课不撤）
  const n = dayAt(24, 4);
  at(n, "qing", "uni_night");
  n.persons.qing.flags.push("sk_diploma");
  assert.equal(G("worldAct")(n, C, "qing", "uni_night", false).error, null);
  assert.equal(n.world.actors.qing.action, "night_class", "有文凭的人晚上还能去听课");
  console.log("✓ 三档人家：少年宫学的也是会水 / 学校里跟读不要钱 / 文凭到手夜校照常去");
}

// ---------- 12. 本事开出营生：学费是投出去的 ----------
{
  const s = dayAt(30, 4);
  const p = s.persons.qing;
  at(s, "qing", "shop_counter");
  assert.ok(doIt(s, "qing", "shop_counter", "side_books").error, "没有会计证代不了账");
  p.flags.push("sk_ledger");
  const m0 = p.money;
  assert.equal(doIt(s, "qing", "shop_counter", "side_books").error, null);
  assert.equal(p.money, m0 + act("side_books").money, "代一回账挣 4 块");
  const k = skill("ledger");
  console.log(`✓ 营生：有会计证代一回账 ${act("side_books").money} 块，学费 ${k.fee} 块 ${Math.ceil(k.fee / act("side_books").money)} 个晚上挣回来`);
}

// ---------- 13. WORLD 上那一份是记下来的：同一个局面不重算，变了就重算 ----------
{
  const s = dayAt(24, 4);
  const v1 = G("skillView")(s, C, "qing");
  assert.equal(G("skillView")(s, C, "qing"), v1, "同一个局面：同一份");
  at(s, "qing", "uni_night");
  assert.equal(doIt(s, "qing", "uni_night", "learn_computer").error, null);
  const v2 = G("skillView")(s, C, "qing");
  assert.notEqual(v2, v1, "上了一回课：重算");
  assert.equal(v2.open.learn_computer[0], 1);
  assert.equal(JSON.stringify(Object.keys(v2.open)), JSON.stringify(Object.keys(v1.open)), "键的顺序不变");
  console.log("✓ 记一份：同一个局面不重算 / 上了一回课重算 / 键序稳定");
}

// ---------- 15. 小时候学的四样：放了学的那一段，各家各有各的路 ----------
{
  // 清贫人家的孩子：少年宫的器乐班交不起，茶馆的弦师不要钱
  const s = dayAt(10, 3);
  const p = s.persons.qing;
  p.money = 3;
  at(s, "qing", "palace_piano");
  const k = skill("music");
  assert.ok(doIt(s, "qing", "palace_piano", "learn_music").error, "手头 3 块，器乐班的 8 块交不起");
  assert.equal(p.money, 3);
  at(s, "qing", "tea_seat");
  assert.equal(doIt(s, "qing", "tea_seat", "learn_music_tea").error, null, "茶馆的弦师：不要钱");
  assert.equal(p.money, 3, "一分没花");
  assert.equal(p.learn.music, 1);
  // 殷实人家去琴房学的也是这一样，一回回交钱，不另收报名费
  assert.ok(act("piano").learns === "music" && act("piano").learnFree && act("learn_music_tea").learnFree && !act("learn_music").learnFree);
  // 两处学的回数接着算；学到手，十六岁起茶馆的场子能伴奏
  p.learn = { music: k.times - 1 };
  assert.equal(doIt(s, "qing", "tea_seat", "learn_music_tea").error, null);
  assert.ok(p.flags.includes("sk_music"), "学到手");
  const s16 = dayAt(16, 4);
  at(s16, "qing", "tea_stage");
  assert.ok(doIt(s16, "qing", "tea_stage", "side_music").error, "不会的人伴奏不了");
  s16.persons.qing.flags.push("sk_music");
  const m0 = s16.persons.qing.money;
  assert.equal(doIt(s16, "qing", "tea_stage", "side_music").error, null);
  assert.equal(Math.round((s16.persons.qing.money - m0) * 10) / 10, act("side_music").money, "伴奏一场挣 3 块");

  // 九岁学完长跑：三年级进体校那条线低 4 分
  const s9 = dayAt(9, 3);
  const sport = C.events.find((e) => e.id === "m_club").options.find((o) => o.id === "sport");
  assert.ok(sport.eraLines && sport.eraLines.some((l) => l.flags[0] === "sk_run" && l.d < 0), "长跑挪体校那条线");
  s9.persons.qing.learn = { run: skill("run").times - 1 };
  at(s9, "qing", "school_yard");
  assert.equal(doIt(s9, "qing", "school_yard", "learn_run").error, null);
  assert.ok(s9.persons.qing.flags.includes("sk_run"));
  // 十八岁以后这四样都没处学了（小时候的事）
  for (const id of ["learn_brush", "learn_music", "learn_music_tea", "learn_abacus", "learn_run"]) assert.ok(act(id).requires.maxAge <= 17 && act(id).menu, id);
  // 那五件事：不会的人看见灰着的那一条，写着差什么
  for (const [ev, flag] of [["sv_board_title", "sk_brush"], ["sv_red_paper", "sk_brush"], ["sv_empty_stool", "sk_music"], ["sv_till", "sk_abacus"], ["sv_last_lap", "sk_run"]]) {
    const e = C.events.find((x) => x.id === ev);
    const locked = e.options.filter((o) => o.requires && (o.requires.flags || []).includes(flag));
    assert.ok(locked.length === 1 && locked[0].lock && e.options.length === 3, `${ev}：一条给会的人，写着差什么`);
  }
  // 老事件接上了：拉了几年二胡的直接算会；暑假班报了书法、林家天天一页大字的，算报了名、上了几回，剩下的自己去补（评审 #119）
  const opt = (ev, o) => C.events.find((e) => e.id === ev).options.find((x) => x.id === o);
  const gives = (ev, o, f) => (opt(ev, o).effects.flags || []).includes(f);
  assert.ok(gives("c_guitar", "learn", "sk_music") && gives("c_erhu_downstairs", "play", "sk_music") && gives("c_erhu_downstairs", "old", "sk_music"));
  assert.equal(JSON.stringify(opt("km_classes", "brush").effects.learn), JSON.stringify({ brush: 3 }));
  assert.equal(JSON.stringify(opt("km_classes", "abacus").effects.learn), JSON.stringify({ abacus: 2 }));
  assert.equal(JSON.stringify(opt("f_lin_copybook", "finish").effects.learn), JSON.stringify({ brush: 2 }));
  for (const e of C.events) for (const o of e.options) {
    assert.ok(!(o.effects.flags || []).includes("sk_brush"), `${e.id}.${o.id}：字不靠一回选择到手`);
    for (const [id, n] of Object.entries(o.effects.learn || {})) assert.ok(n >= 1 && n < skill(id).times, `${e.id}.${o.id}：一件事不替人学完`);
  }
  {
    const sK = dayAt(9, 3);
    const pk = sK.persons.qing;
    pk.money = 0;
    const before = pk.learn;
    G("skillGive")(C, pk, { brush: 3 });
    assert.equal(pk.learn.brush, 3, "暑假班：上了三回");
    assert.notEqual(pk.learn, before, "整条赋值，不就地加键");
    G("skillGive")(C, pk, { brush: 3 });
    assert.equal(pk.learn.brush, skill("brush").times - 1, "再多也只记到差一回");
    assert.ok(!pk.flags.includes("sk_brush"));
    at(sK, "qing", "desk_qing");
    assert.equal(doIt(sK, "qing", "desk_qing", "learn_brush").error, null, "报过名了：一分钱没有也接着上");
    assert.ok(pk.flags.includes("sk_brush") && pk.money === 0, "最后一回自己上完，到手");
    G("skillGive")(C, pk, { brush: 2 });
    assert.ok(!pk.learn || !pk.learn.brush, "会了的人不再记回数");
  }
  // 走真的事件结算：长卷这一条上带着「练字 3/5」，客户端结这件事的时候说一声；没上课的选项不带
  {
    const sE = dayAt(8, 3);
    const res = (ev, o) => G("lifeResolveEvent")(sE, C, { eventId: ev, kind: "solo", roles: ["qing"], choices: { qing: o }, shadow: [] });
    const e1 = res("km_classes", "brush");
    assert.equal(JSON.stringify(e1.learn), JSON.stringify({ qing: [{ id: "brush", l: skill("brush").learn, n: 3, t: skill("brush").times }] }));
    assert.equal(sE.persons.qing.learn.brush, 3);
    const e2 = res("f_lin_copybook", "finish");
    assert.equal(e2.learn.qing[0].n, skill("brush").times - 1, "两回都碰上：封在差一回");
    assert.ok(!sE.persons.qing.flags.includes("sk_brush"));
    assert.equal(res("km_classes", "draw").learn, undefined, "报画画：不记");
  }
  const sErhu = dayAt(10, 3);
  sErhu.persons.qing.flags.push("sk_music");
  sErhu.persons.qing.money = 20;
  at(sErhu, "qing", "palace_piano");
  assert.ok(doIt(sErhu, "qing", "palace_piano", "learn_music").error, "会了的人不再报器乐班");
  assert.equal(sErhu.persons.qing.money, 20, "也不交学费");
  // 学会了还去上的课（夜校、琴房这些不在菜单上的，学会了照常去）不再按「学新东西」托底
  {
    const grow = (has) => {
      const sg = dayAt(24, 4);
      const pg = sg.persons.qing;
      if (has) pg.flags.push("sk_diploma");
      pg.stats.mind = 9.6;
      pg.money = 30;
      at(sg, "qing", "uni_night");
      const m0 = pg.stats.mind;
      assert.equal(G("worldAct")(sg, C, "qing", "uni_night", true, "night_class").error, null);
      return pg.stats.mind - m0;
    };
    const fresh = grow(false), known = grow(true);
    assert.ok(fresh > known * 1.3 && known >= 0, `学会以后不托底：还在学 ${fresh.toFixed(3)}，学会了 ${known.toFixed(3)}`);
  }
  console.log("✓ 小时候学的：器乐班 8 块交不起、茶馆弦师不要钱 / 琴房学的也算 / 十六岁起伴奏挣钱 / 九岁练完长跑体校线低 4 分 / 暑假班记三回不替人学完 / 学会以后不托底");
}

// ---------- 锁上那句话不和这个人念过的书打架（docs/EVENTS.md 第八节「人念过什么书」） ----------
// 实机 12-20：重点大学毕业、坐着办公室的人碰上「进修半年」，头一条路锁着，写的是「你没有那张文凭」
{
  const UNI = ["uni_away", "uni_near", "uni_abroad"];
  const needs = { sk_diploma: UNI, sk_english: ["uni_abroad"] }; // 靠这样本事开的路：念过这些书的人碰不上这件事
  let n = 0;
  for (const e of C.events) {
    if (e.kind === "milestone") continue;
    for (const o of e.options) {
      if (!o.lock) continue;
      for (const f of (o.requires && o.requires.flags) || []) {
        if (!needs[f]) continue;
        n++;
        const not = (e.requires && e.requires.notFlags) || [];
        for (const u of needs[f]) assert.ok(not.includes(u), `${e.id}.${o.id} 锁上写「${o.lock}」：${u} 的人不该碰上（事件的 notFlags 里排掉）`);
      }
    }
  }
  assert.ok(n >= 3, `带锁的文凭、外语路至少三条（${n}）`);
  const t30 = G("lifeTimeAt")((() => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age === 30) return t; })());
  const seat = C.events.find((e) => e.id === "sv_one_seat");
  assert.equal(G("lifeEligible")(seat, t30, ["job_desk", "uni_away"], {}), false, "念过大学、坐办公室的三十岁：碰不上「进修半年」");
  assert.equal(G("lifeEligible")(seat, t30, ["job_desk"], {}), true, "没念过大学的照旧碰得上");
  console.log(`✓ 锁上那句话对得上人：靠夜大文凭、外语开的 ${n} 条带锁的路，念过大学的 / 留过学的碰不上那件事`);
}
