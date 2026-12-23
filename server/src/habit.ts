// 习惯：三项各有三道坎，过一道就从三个习惯里挑一个，跟一辈子；养满十年、三十年各长一档。
// 内容在 content/habits.yaml，设计说明见 docs/HABIT.md。纯函数，不依赖 Nakama。
//
// 为什么有这一层：属性原来只是一把尺子，长了几分除了离关口近一点，日子一点不变；成年以后连尺子都不动了。
// 习惯把「数大了一截」换成「这个人从此多了一样本领」，而且每个人挑得不一样。
//
// 状态：Person.habits（可选字段，和 learn、ties 一样，旧存档不用升版本）。身上另外带 hb_<id> 标记，内容里能认。
// 改规矩的地方都只问一句 habitVal(p, fx)，没有习惯的人是 0：影子、机器人不挑，校准过的数一分不动。
// 哪几处问了：world.ts（做事、花钱、路上、工钱、搭伴）、growth.ts（岁数、亲近、检定）、sim.ts（睡觉）、
// skill.ts（上课）、circle.ts（门路）、pull.ts（拉一把）、worldMilestone（临场）。走路快不快只有客户端管（服务器只限速）。

type HabitStat = "body" | "mind" | "charm";

interface Habit {
  id: string;
  stat: HabitStat;
  tier: number;
  name: string;
  fx: string;
  /** 刚养成 / 十年 / 三十年 各是多少 */
  v: number[];
  /** 三档各自写给人看的一句（build-content 把 {v} 换好了） */
  does: string[];
  on: string;
  ten: string;
  thirty: string;
}

interface HabitContent {
  tiers: { need: number; age: number; name: { [stat: string]: string } }[];
  years: number[];
  cap: number;
  list: Habit[];
}

interface Content { habits?: HabitContent }

/** 养成了的一个。lv 是第几档（0 起），fx、v 不存：改了内容跟着变 */
interface HabitEntry { id: string; age: number; turn: number; lv: number }

interface Person { habits?: HabitEntry[] }

/** 日志里的习惯。lv 0 是刚养成，1、2 是满十年、三十年 */
interface HabitLogInfo { role: Role; id: string; name: string; lv: number; does: string }
interface LogEntry { habit?: HabitLogInfo }

/** WORLD 里的：养成了哪些 [id, 第几档, 几岁养成的]；这会儿该挑哪一道坎的（没有是 null） */
interface HabitView { got: [string, number, number][]; offer: { stat: HabitStat; tier: number } | null }

/** 这一回做事是哪几个习惯帮上了忙：[id, 多长几成的百分数]（0 是不按成长算的，比如省了钱） */
type HabitNote = [string, number];
interface Did { hb?: HabitNote[] }

var HABIT_PREFIX = "hb_";
var HABIT_STATS: HabitStat[] = ["body", "mind", "charm"];

/** 按 id 找得快一点。只能整条重新赋值（真 Nakama 冻住全局对象，docs/SKILLS.md 六点五） */
var habitTableOf: Content | null = null;
var habitTable: { [id: string]: Habit } = {};

function habitFind(c: Content, id: string): Habit | null {
  if (habitTableOf !== c) {
    var t: { [id: string]: Habit } = {};
    var list = c.habits ? c.habits.list : [];
    for (var i = 0; i < list.length; i++) t[list[i].id] = list[i];
    habitTable = t;
    habitTableOf = c;
  }
  return Object.prototype.hasOwnProperty.call(habitTable, id) ? habitTable[id] : null;
}

/** 这个人身上改 fx 这条规矩的习惯和它现在的数。没有返回 null */
function habitOn(c: Content, p: Person, fx: string): { id: string; v: number } | null {
  if (!p.habits) return null;
  for (var i = 0; i < p.habits.length; i++) {
    var h = habitFind(c, p.habits[i].id);
    if (h && h.fx === fx) return { id: h.id, v: h.v[Math.min(p.habits[i].lv, h.v.length - 1)] };
  }
  return null;
}

function habitVal(c: Content, p: Person, fx: string): number {
  var h = habitOn(c, p, fx);
  return h ? h.v : 0;
}

// ---------- 过坎、挑 ----------

/** 这项一辈子最高到过多少（老了掉下去的不算白过） */
function habitBest(p: Person, k: HabitStat): number {
  return Math.max(p.stats[k], p.peak ? p.peak[k] : 0);
}

/**
 * 这会儿该挑哪一道坎的：过了、岁数到了、还没挑过。一天最多挑一个（几道坎一起过的，一天一个地来），
 * 先挑低的坎；一样高的先挑这个人最拿手的那项
 */
function habitDue(s: LifeState, c: Content, role: Role): { stat: HabitStat; tier: number } | null {
  if (!c.habits || s.phase !== "life" || !s.persons) return null;
  var p = s.persons[role];
  if (!p.alive) return null;
  var age = lifeAgeAt(s.turn);
  var mine = p.habits || [];
  var taken: { [key: string]: boolean } = {};
  for (var i = 0; i < mine.length; i++) {
    if (mine[i].turn === s.turn) return null;
    var h = habitFind(c, mine[i].id);
    if (h) taken[h.stat + h.tier] = true;
  }
  for (var t = 0; t < c.habits.tiers.length; t++) {
    var tier = c.habits.tiers[t];
    if (age < tier.age) break;
    var best: HabitStat | null = null;
    for (var k = 0; k < HABIT_STATS.length; k++) {
      var st = HABIT_STATS[k];
      if (taken[st + (t + 1)] || habitBest(p, st) < tier.need) continue;
      if (!best || p.stats[st] > p.stats[best]) best = st;
    }
    if (best) return { stat: best, tier: t + 1 };
  }
  return null;
}

/** 这道坎上摆的三个 */
function habitChoices(c: Content, due: { stat: HabitStat; tier: number }): Habit[] {
  return c.habits ? c.habits.list.filter(function (h) { return h.stat === due.stat && h.tier === due.tier; }) : [];
}

function habitLog(s: LifeState, role: Role, h: Habit, lv: number): LogEntry {
  var e = lifeEntry(s, "habit", lv === 0 ? h.on : lv === 1 ? h.ten : h.thirty);
  e.habit = { role: role, id: h.id, name: h.name, lv: lv, does: h.does[lv] };
  s.log.push(e);
  return e;
}

/** 挑一个。只能挑这会儿摆着的那三个里的 */
function habitPick(s: LifeState, c: Content, role: Role, id: string): { error?: string; entry?: LogEntry } {
  var due = habitDue(s, c, role);
  if (!due) return { error: "这会儿没有习惯可挑" };
  var h = habitFind(c, id);
  if (!h || h.stat !== due.stat || h.tier !== due.tier) return { error: "这会儿挑不了这个" };
  var p = s.persons![role];
  p.habits = (p.habits || []).concat([{ id: h.id, age: lifeAgeAt(s.turn), turn: s.turn, lv: 0 }]);
  lifeAddFlags(p, [HABIT_PREFIX + h.id]);
  return { entry: habitLog(s, role, h, 0) };
}

/** 新的一天（岁数已经翻过来了）：养满年头的长一档，长卷上记一句 */
function habitSync(s: LifeState, c: Content, out: LogEntry[]): void {
  if (!c.habits || !s.persons) return;
  var age = lifeAgeAt(s.turn);
  for (var r = 0; r < ROLES.length; r++) {
    var p = s.persons[ROLES[r]];
    if (!p.alive || !p.habits) continue;
    var next: HabitEntry[] = [];
    var changed = false;
    for (var i = 0; i < p.habits.length; i++) {
      var e = p.habits[i];
      var lv = 0;
      for (var y = 0; y < c.habits.years.length; y++) if (age - e.age >= c.habits.years[y]) lv = y + 1;
      var h = habitFind(c, e.id);
      if (lv > e.lv && h) {
        next.push({ id: e.id, age: e.age, turn: e.turn, lv: lv });
        changed = true;
        out.push(habitLog(s, ROLES[r], h, lv));
      } else next.push(e);
    }
    if (changed) p.habits = next;
  }
}

// ---------- 改规矩 ----------

/**
 * 自己挑的事这一回多长几成，是哪几个习惯帮的。times 是做了几遍，again 是里头有几遍是接着做的，first 是里头有几遍是今天头一回。
 * 日程（上学上班）只吃「学到老」。几个叠起来不超过 cap
 */
function habitGrow(s: LifeState, c: Content, role: Role, duty: boolean, slot: number, times: number, again: number, first: number): { x: number; by: HabitNote[] } {
  var p = s.persons![role];
  var by: HabitNote[] = [];
  if (!c.habits || !p.habits || !(times > 0)) return { x: 1, by: by };
  var sum = 0;
  var add = function (fx: string, share: number) {
    var h = share > 0 ? habitOn(c, p, fx) : null;
    if (!h) return;
    var v = h.v * Math.min(1, share);
    sum += v;
    by.push([h.id, Math.round(v * 100)]);
  };
  if (lifeAgeAt(s.turn) >= 30) add("late", 1);
  if (!duty) {
    if (slot === 0) add("dawn", 1);
    if (!worldDuty(s, c, role)) add("free", 1);
    add("streak", again / times);
    add("fresh", first / times);
  }
  return { x: 1 + Math.min(sum, c.habits.cap), by: by };
}

/** 搭伴的那一回，倍率里有谁的习惯在使劲（worldBoost 已经算进去了，这儿只是报个名）：自己爱问人、取长补短，TA 带得动人 */
function habitPair(c: Content, p: Person, other: Person): HabitNote[] {
  var by: HabitNote[] = [];
  var ask = habitOn(c, p, "together");
  var copy = habitOn(c, p, "lead");
  var guide = other.alive ? habitOn(c, other, "mentor") : null;
  if (ask) by.push([ask.id, Math.round(ask.v * 100)]);
  if (guide) by.push([guide.id, Math.round(guide.v * 100)]);
  if (copy) by.push([copy.id, 0]);
  return by;
}

/** 触类旁通：长心智的时候，体魄、魅力里弱的那项跟着长一点。改的是还没按年纪折算的那份数 */
function habitSpill(c: Content, p: Person, gains: SelfDelta): HabitNote | null {
  var h = habitOn(c, p, "spill");
  var mind = (gains as any).mind as number;
  if (!h || !(mind > 0)) return null;
  var low: HabitStat = p.stats.body < p.stats.charm ? "body" : "charm";
  (gains as any)[low] = ((gains as any)[low] || 0) + mind * h.v;
  return [h.id, 0];
}

/** 做事费的精力、掉的心情：使不完的劲、心宽。只动往下掉的那一半 */
function habitNeeds(c: Content, p: Person, needs: SelfDelta): SelfDelta {
  if (!p.habits) return needs;
  var out: SelfDelta = {};
  for (var k in needs) {
    var v = (needs as any)[k] as number;
    if (v < 0 && k === "energy") v *= 1 - habitVal(c, p, "stamina");
    if (v < 0 && k === "mood") v *= 1 - habitVal(c, p, "easy");
    (out as any)[k] = v;
  }
  return out;
}

/** 记账：平日花出去的钱省回一截。paid 是正数，返回退回多少（已经加回兜里） */
function habitThrift(c: Content, p: Person, paid: number): number {
  var v = paid > 0 ? habitVal(c, p, "thrift") : 0;
  if (!v) return 0;
  var back = Math.round(paid * v * 10) / 10;
  p.money = Math.round((p.money + back) * 10) / 10;
  return back;
}

// ---------- 给人看、修存档 ----------

function habitView(s: LifeState, c: Content, role: Role): HabitView | null {
  if (!c.habits || s.phase !== "life" || !s.persons || !s.persons[role].alive) return null;
  var got: [string, number, number][] = [];
  var mine = s.persons[role].habits || [];
  for (var i = 0; i < mine.length; i++) got.push([mine[i].id, mine[i].lv, mine[i].age]);
  return { got: got, offer: habitDue(s, c, role) };
}

/** 内容修复（save.ts 的 lifeRepair）：内容里已经没有的习惯摘掉，那道坎空出来，重新挑一个 */
function habitRepair(s: LifeState, c: Content, notes: string[]): void {
  if (!s.persons) return;
  for (var r = 0; r < ROLES.length; r++) {
    var p = s.persons[ROLES[r]];
    if (!p || !p.habits) continue;
    var keep = p.habits.filter(function (e) { return !!habitFind(c, e.id); });
    if (keep.length === p.habits.length) continue;
    for (var i = 0; i < p.habits.length; i++) {
      var id = p.habits[i].id;
      if (habitFind(c, id)) continue;
      notes.push("persons." + ROLES[r] + " 的习惯 " + id + " 已不存在，摘掉");
      lifeDropFlags(p, [HABIT_PREFIX + id]);
    }
    p.habits = keep;
  }
}
