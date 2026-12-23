// 本事（content/skills.yaml，设计说明见 docs/SKILLS.md）。纯函数，不依赖 Nakama。
//
// 十八岁以后属性差不多长到头了，关口却还有五六道。现实里成年人接着长的不是「心智」这个数，是一样一样学到手的东西：
// 驾照、夜大文凭、外语、会计证、一门手艺、会水、会做饭。这里做的就是这个：
//   报名（头一回交学费）→ 一回一回去上（map.yaml 里带 learns 的行动，下了班、放了学的那一段）→ 上满了，要考的考一回 → 拿到手。
// 拿到手是一个标记 sk_<id>，一辈子都在。它的用处都落在已有的东西上，不另起货币、不另起属性：
//   - 关口的线：skills.yaml 的 lines 编进关口选项的 eraLines（和年代挪线同一条路，lifeOptionMin 一处算），有这张证的人那条线低几分；
//   - 工钱：rules.yaml 的 daily.wageFlags；
//   - 去处：行动的 requires.flags（有驾照才开得了夜班出租）；
//   - 寿数：rules.yaml 的 lifespan.flags。
// 没到手以前记在 Person.learn（可选字段，用到时才建，旧存档没有也不用升版本）。
//
// 上课那一回长的属性按 growth.learnFloor 托底：学一样新东西，再满的人也还学得进去（growth.ts → growthApply）。
// 学到一半纸带上看得见：这条线考下驾照能低 4 分，你上了 2/4 回（GoalLine.sk）。

interface SkillExam {
  /** 考的是什么：属性权重（和关口的 score 一个口径） */
  score: ScoreWeights;
  /** 难度：分数和它一样高时把握是 rules.check.base */
  dc: number;
  /** 没考过飘的字（≤ 6 字）：「科目二挂了」 */
  fail: string;
}

interface Skill {
  id: string;
  /** 给人看的名字（≤ 5 字）：驾照 */
  name: string;
  /** 上课时飘的字的前半截（≤ 4 字）：学车 → 「学车 2/4」 */
  learn: string;
  /** 有它的人怎么叫（≤ 7 字）：有驾照 → 纸带上「有驾照的低 4 分」 */
  can: string;
  /** 拿到手那天长卷上的一句 */
  got: string;
  /** 上几回 */
  times: number;
  /** 学费：头一回去的时候交，交过就不退 */
  fee: number;
  /** 这一年起外头才有教的（日历年，只在引擎里算）。null = 一直有 */
  from: number | null;
  exam: SkillExam | null;
}

interface SkillContent {
  list: Skill[];
  /** 学到手这么多样，打上 sk_many（结局页的「技多不压身」） */
  many: number;
}

interface Content { skills?: SkillContent }

interface Person {
  /** 本事（skill.ts）：学到第几回的，本事 id → 回数（可以是小数：一段剩下的时间不够上完一整回） */
  learn?: { [skillId: string]: number };
}

interface Action {
  /** 上这门课（skills.yaml 的 id）：做一回记一回，上满了拿到手 */
  learns?: string;
  /** 这件事上不另收这样本事的学费（学校里跟着念、殷实人家一回回交钱的班）。在这儿上过的回数照样算 */
  learnFree?: boolean;
}

interface SkillLogInfo { role: Role; id: string; name: string }

interface LogEntry { skill?: SkillLogInfo }

/** 纸带上的提示：这条线，考下这样本事能低几分（d 是给人看的口径，负数），我上到第几回了 */
interface SkillView { got: string[]; open: { [actionId: string]: [number, number, number] }; use?: { [skillId: string]: [string, number, string] } }
interface SkillHint { id: string; name: string; can: string; d: number; n: number; times: number }

interface GoalLine { sk?: SkillHint[] }

var SKILL_PREFIX = "sk_";
var SKILL_MANY = "sk_many";

function skillList(c: Content): Skill[] {
  return c.skills ? c.skills.list : [];
}

function skillFind(c: Content, id: string): Skill | null {
  var list = skillList(c);
  for (var i = 0; i < list.length; i++) if (list[i].id === id) return list[i];
  return null;
}

/** sk_license → 那样本事；不是本事的标记返回 null */
function skillOfFlag(c: Content, flag: string): Skill | null {
  return flag.indexOf(SKILL_PREFIX) === 0 ? skillFind(c, flag.slice(SKILL_PREFIX.length)) : null;
}

function skillHas(p: Person, id: string): boolean {
  return lifeHasFlag(p, SKILL_PREFIX + id);
}

/** 上到第几回了（没报名是 0） */
function skillProgress(p: Person, id: string): number {
  return (p.learn && p.learn[id]) || 0;
}

/** 这一年外头有没有教这个的 */
function skillOpenAt(sk: Skill, year: number): boolean {
  return sk.from === null || !year || year >= sk.from;
}

/** role 现在能不能上 act 这门课。能返回 null；不能返回给人看的原因 */
function skillCant(s: LifeState, c: Content, role: Role, act: Action): string | null {
  var sk = act.learns ? skillFind(c, act.learns) : null;
  if (!sk || !s.persons) return "这儿没有教这个的";
  var p = s.persons[role];
  // 菜单上的课学会了就撤。不在菜单上的（夜校）学会了照常去：它原来就是没念大学的人晚上长心智最快的那件事，拿到文凭以后接着听课
  if (skillHas(p, sk.id)) return act.menu ? "已经学会了" : null;
  if (!skillOpenAt(sk, eraYear(s, c))) return "外头还没有教这个的";
  if (!act.learnFree && !(skillProgress(p, sk.id) > 0) && p.money < sk.fee) return "学费 " + moneyText(sk.fee, moneyGrown(s)) + "，手头不够";
  return null;
}

/** 这个人去上这门课，这一回要不要交学费（没报过名、学费不是零）。影子不替不在的人交（world.ts 的 worldShadowStep） */
function skillFeeDue(c: Content, p: Person, act: Action): boolean {
  var sk = act.learns ? skillFind(c, act.learns) : null;
  return !!sk && sk.fee > 0 && !act.learnFree && !skillHas(p, sk.id) && !(skillProgress(p, sk.id) > 0);
}

/**
 * 事件里上的那几回课（effects.learn）：暑假班报了书法、家里天天一页大字。
 * 算报了名（后头去上不再交学费），可不替人学完：最多记到差一回，最后那一回、要考的那一回得自己去。
 * 整条赋值，不往局面里的对象上就地加键
 */
function skillGive(c: Content, p: Person, learn?: { [id: string]: number }): LearnNote[] {
  var notes: LearnNote[] = [];
  if (!learn) return notes;
  var next: { [id: string]: number } = {};
  for (var k in p.learn || {}) next[k] = p.learn![k];
  for (var id in learn) {
    var sk = skillFind(c, id);
    if (!sk || skillHas(p, id) || !(learn[id] > 0)) continue;
    next[id] = Math.min(sk.times - 1, Math.round((skillProgress(p, id) + learn[id]) * 100) / 100);
    // 给人看的那一行：「练字 3/5」（长卷这一条上带着，客户端结了这件事的时候说一声）
    notes.push({ id: sk.id, l: sk.learn, n: Math.floor(next[id] * 10) / 10, t: sk.times });
  }
  if (notes.length) p.learn = next;
  return notes;
}

/** 这个人这个岁数还学不学得了：教它的行动里有一件的 maxAge 还没过、标记也对（不看 minAge：还没到岁数的，提前说是好事） */
function skillTeachable(c: Content, sk: Skill, p: Person, age: number): boolean {
  var acts = skillTaughtBy(c, sk.id);
  for (var i = 0; i < acts.length; i++) {
    var rq = acts[i].requires || {};
    if (typeof rq.maxAge === "number" && age > rq.maxAge) continue;
    if (!lifeHasAll(p.flags, rq.flags) || !lifeHasNone(p.flags, rq.notFlags)) continue; // 不是给这个人开的班（殷实人家的少年宫、念了大学的不上夜校）
    return true;
  }
  return false;
}

var skillTaughtOf: Content | null = null;
var skillTaught: { [skillId: string]: Action[] } = {};
/** 哪些行动教这样本事（内容表不变，只数一遍） */
function skillTaughtBy(c: Content, id: string): Action[] {
  if (skillTaughtOf !== c) {
    // 先在局部变量里攒好再整条赋给全局：真 Nakama 把全局变量指着的对象冻住，往上加键会抛错（[[tongsui-goja-host-arrays]] 同一类坑）
    var built: { [skillId: string]: Action[] } = {};
    for (var i = 0; i < c.map.actions.length; i++) {
      var a = c.map.actions[i];
      if (a.learns) (built[a.learns] = built[a.learns] || []).push(a);
    }
    skillTaught = built;
    skillTaughtOf = c;
  }
  return skillTaught[id] || [];
}

/** 考一回的把握（和事件检定同一条公式：rules.yaml → check） */
function skillExamChance(c: Content, p: Person, ex: SkillExam): number {
  var r = c.rules.check;
  var ch = r.base + (lifeScore(p, ex.score) - ex.dc) * r.perPoint + (p.stats.luck - 5) * r.luck + legacyCheckBonus(c, p);
  return lifeClamp(ch, r.min, r.max);
}

/** 这个人学到手了几样 */
function skillCount(c: Content, p: Person): number {
  var n = 0;
  var list = skillList(c);
  for (var i = 0; i < list.length; i++) if (skillHas(p, list[i].id)) n++;
  return n;
}

/**
 * 上完一回（或几回）带 learns 的课：头一回交学费，记数，上满了考（要考的），过了就拿到手。
 * times 是这一回上了几遍（一件一件做是 use / minutes，整段是 scale）。
 * 返回给 did 挂的那一截（和门路共用 tie / tp 两个字段，旧安装包照样飘字）；拿到手的那一条长卷在 log 里（已经进了 s.log）
 */
function skillStep(s: LifeState, c: Content, role: Role, act: Action, times: number): { tie?: { f: string; l: string; k?: string }; tp?: [number, number, string]; log?: LogEntry } | null {
  var sk = act.learns ? skillFind(c, act.learns) : null;
  if (!sk || !s.persons || !(times > 0)) return null;
  var p = s.persons[role];
  if (skillHas(p, sk.id)) return null;
  var had = skillProgress(p, sk.id);
  if (!(had > 0) && !act.learnFree) {
    if (p.money < sk.fee) return null; // 整段押上以后钱花到别处去了：这一回白坐，没报上名
    p.money = Math.round((p.money - sk.fee) * 10) / 10;
    habitThrift(c, p, sk.fee);
  }
  if (!p.learn) p.learn = {};
  var n = Math.round((had + times * (habitVal(c, p, "learn") || 1)) * 100) / 100; // 上手快（habit.ts）
  if (n < sk.times - 1e-6) {
    p.learn[sk.id] = n;
    return { tp: [Math.floor(n * 10) / 10, sk.times, sk.learn] };
  }
  // 上满了。要考的考一回：没过退回差一回，再去一回接着考
  if (sk.exam && lifeRand(s) >= skillExamChance(c, p, sk.exam)) {
    p.learn[sk.id] = sk.times - 1;
    return { tp: [sk.times - 1, sk.times, sk.exam.fail] };
  }
  delete p.learn[sk.id];
  lifeAddFlags(p, [SKILL_PREFIX + sk.id]);
  if (c.skills && skillCount(c, p) >= c.skills.many) lifeAddFlags(p, [SKILL_MANY]);
  var e = lifeEntry(s, "skill", sk.got);
  e.skill = { role: role, id: sk.id, name: sk.name };
  s.log.push(e);
  return { tie: { f: SKILL_PREFIX + sk.id, l: sk.name + "到手了", k: "本事" }, log: e };
}

/**
 * 这条路的线，哪几样还没到手的本事挪得动它（纸带上的提示）。flags 是关口那一年这个人身上的标记，year 是关口那一年。
 * 只说往下挪的；到那一年外头还没有教的不说。raw：这条线按原数给人看（积蓄、亲近），否则按百分制
 */
function skillLineHints(c: Content, p: Person, o: EventOption, flags: string[], year: number, raw: boolean, age: number): SkillHint[] {
  var out: SkillHint[] = [];
  if (!o.eraLines || !c.skills) return out;
  for (var i = 0; i < o.eraLines.length; i++) {
    var el = o.eraLines[i];
    if (el.flags.length !== 1 || el.d >= 0 || flags.indexOf(el.flags[0]) >= 0) continue;
    var sk = skillOfFlag(c, el.flags[0]);
    if (!sk || !skillOpenAt(sk, year) || !skillTeachable(c, sk, p, age)) continue; // 过了岁数学不了的不提（三十多岁不提夜大，六十多岁不提会水）
    out.push({ id: sk.id, name: sk.name, can: sk.can, d: raw ? Math.round(el.d) : Math.round(el.d * 10), n: Math.floor(skillProgress(p, sk.id) * 10) / 10, times: sk.times });
  }
  return out;
}

var skillGatesOf: Content | null = null;
var skillGates: LifeEvent[] = [];
/** 有哪条线认本事的关口，按年纪从小到大（内容表不变，只数一遍） */
function skillGateList(c: Content): LifeEvent[] {
  if (skillGatesOf === c) return skillGates;
  var out: LifeEvent[] = [];
  for (var i = 0; i < c.events.length; i++) {
    var ev = c.events[i];
    if (ev.kind !== "milestone" || typeof ev.age !== "number" || kidIsGate(ev)) continue;
    var hit = false;
    for (var j = 0; j < ev.options.length && !hit; j++) {
      var els = ev.options[j].eraLines || [];
      for (var k = 0; k < els.length; k++) if (els[k].flags.length === 1 && skillOfFlag(c, els[k].flags[0])) { hit = true; break; }
    }
    if (hit) out.push(ev);
  }
  out.sort(function (x, y) { return x.age! - y.age!; });
  skillGatesOf = c;
  skillGates = out;
  return out;
}

/**
 * 往后看：每样还没到手的本事，最近的哪道关上用得着、那条线低几分（本事 id → [关口的名字, 低几分, 单位]）。
 * 纸带上只摆眼前这一道关，成年以后一道关前头只有两三个日子，等摆出来再学就晚了；课的按钮上写的是这个，人才能提前几年打算。
 * 只看这个人现在走得上的路（选项的 requires 按现在身上的标记算），同一道关上挑挪得最多的那条。
 * 键的先后就是关口的远近（近的先放进去）：客户端纸带上「往后用得着」照这个先后挑头两样，别改成按本事 id 排
 */
function skillUse(s: LifeState, c: Content, role: Role): { [skillId: string]: [string, number, string] } {
  var out: { [skillId: string]: [string, number, string] } = {};
  var p = s.persons![role];
  var gates = skillGateList(c);
  if (!gates.length) return out;
  var age = lifeAgeAt(s.turn);
  var seen = lifeSeenIds(s, role);
  var from: { [skillId: string]: string } = {};
  for (var i = 0; i < gates.length; i++) {
    var ev = gates[i];
    if (ev.age! < age || seen[ev.id] || !lifeMilestoneFor(ev, p)) continue;
    var year = eraYear(s, c, ev.age!);
    var flags = eraFlagsAt(s, c, p, year);
    for (var j = 0; j < ev.options.length; j++) {
      var o = ev.options[j];
      if (!o.min || !o.eraLines) continue;
      var rq = o.requires || {};
      if (!lifeHasAll(flags, rq.flags) || !lifeHasNone(flags, rq.notFlags)) continue;
      var ow = lifeOptionWeights(ev, o);
      var raw = lifeScoreRaw(ow);
      for (var k = 0; k < o.eraLines.length; k++) {
        var el = o.eraLines[k];
        if (el.flags.length !== 1 || el.d >= 0 || flags.indexOf(el.flags[0]) >= 0) continue;
        var sk = skillOfFlag(c, el.flags[0]);
        if (!sk || !skillOpenAt(sk, year) || !skillTeachable(c, sk, p, age)) continue;
        if (from[sk.id] && from[sk.id] !== ev.id) continue; // 更近的那道关已经占了
        var d = raw ? Math.round(el.d) : Math.round(el.d * 10);
        if (!out[sk.id] || d < out[sk.id][1]) { out[sk.id] = [ev.title, d, ow.money ? "块" : "分"]; from[sk.id] = ev.id; }
      }
    }
  }
  return out;
}

/**
 * WORLD 里的 skills：这个人学到手的（got，本事 id）、这会儿报得了名或者正在上的课（open：行动 id → [上到第几回, 要几回, 这一回要交的学费]）。
 * 客户端照着它决定点位菜单上显示不显示这门课、按钮上写「学费 25 块」还是「2/4 回」
 */
function skillView(s: LifeState, c: Content, role: Role): SkillView {
  if (!s.persons || !c.skills) return { got: [], open: {} };
  // 记一份（评审 #115）：WORLD 一秒发五回、每回两个人各算一遍，可它只在换日子、长卷多了一条、身上的标记变了、多上了一回课的时候才变。
  // 真 goja 里不记的话一跳从 2 ms 涨到 6 ms。钥匙是它读的那几样拼的字符串，几盘同时开着也各用各的。
  // 记在模块里、不进存档；每回整条重新赋值，不往全局对象上加键（真 Nakama 把全局变量指着的对象冻住，加键会抛错）。结果只读不改
  var p = s.persons[role];
  var key = role + "|" + (s.life || 0) + "|" + eraYear(s, c, 0) + "|" + s.turn + "|" + s.log.length + "|" + (p.alive ? 1 : 0) + "|" + p.flags.join(",") + "|";
  var list0 = skillList(c);
  for (var li = 0; li < list0.length; li++) { var pn = skillProgress(p, list0[li].id); if (pn > 0) key += list0[li].id + ":" + pn + ","; }
  if (skillViewMemoOf !== c) { skillViewMemo = []; skillViewMemoOf = c; }
  for (var mi = 0; mi < skillViewMemo.length; mi++) if (skillViewMemo[mi].k === key) return skillViewMemo[mi].v;
  var made = skillViewMake(s, c, role);
  skillViewMemo = skillViewMemo.slice(-7).concat([{ k: key, v: made }]);
  return made;
}

var skillViewMemo: { k: string; v: SkillView }[] = [];
var skillViewMemoOf: Content | null = null;

function skillViewMake(s: LifeState, c: Content, role: Role): SkillView {
  var out: SkillView = { got: [], open: {} };
  var p = s.persons![role];

  var list = skillList(c);
  for (var i = 0; i < list.length; i++) if (skillHas(p, list[i].id)) out.got.push(list[i].id);
  var year = eraYear(s, c);
  var age = lifeAgeAt(s.turn);
  var opened: { [skillId: string]: boolean } = {};
  for (var j = 0; j < c.map.actions.length; j++) {
    var a = c.map.actions[j];
    var sk = a.learns ? skillFind(c, a.learns) : null;
    if (!sk || skillHas(p, sk.id) || !skillOpenAt(sk, year)) continue;
    // 这个岁数、这个人上不了的课不发（二十岁的人不用收「放了学跟读外语」）：WORLD 一秒发五回，包小一点
    var rq = a.requires || {};
    if ((typeof rq.minAge === "number" && age < rq.minAge) || (typeof rq.maxAge === "number" && age > rq.maxAge)) continue;
    if (!lifeHasAll(p.flags, rq.flags) || !lifeHasNone(p.flags, rq.notFlags)) continue;
    var n = skillProgress(p, sk.id);
    out.open[a.id] = [Math.floor(n * 10) / 10, sk.times, n > 0 || a.learnFree ? 0 : sk.fee];
    opened[sk.id] = true;
  }
  // 往后看的那句只写在课的按钮上：只发这会儿有课可上的那几样（三岁的孩子不用收「七十」那道关的提示）
  if (p.alive) {
    var all = skillUse(s, c, role);
    var use: { [skillId: string]: [string, number, string] } = {};
    var any = false;
    for (var u in all) if (opened[u]) { use[u] = all[u]; any = true; }
    if (any) out.use = use;
  }
  return out;
}
