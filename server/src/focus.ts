// 心思：每过一道关定一回「这几年心思放在哪儿」，定了日子就自己往下过，碰上事才停下来问人。
// 内容在 content/focus.yaml，设计说明见 docs/FOCUS.md。纯函数，不依赖 Nakama；空下来挑哪件事做在 pal.ts 的 focusDecide（那边掷骰子）。
//
// 为什么有这一层：量下来一个人过完一辈子要按两千四百下，里头真在拿主意的不到一成二，剩下的是走路、换图、同一件事按好几回。
// 成长该靠几个有分量的决定，不该靠手指头。所以把「每一段做什么」收成「这几年图什么」，一辈子定十来回，回回有得有失。
//
// 状态：Person.focus（现在这一段）、Person.focused（过完的几段），都是可选字段，旧存档不用升版本。身上另带 fo_<id> 标记。
// 没定过心思的人（影子、机器人、旧安装包）一分不变：focusGrow 是 1，命运的机会照旧，不多掷一次随机数。
// 谁来走路、谁来按，是房间的事：room.ts 的 roomAuto 在这个人的座位上坐一个 palThink，走的是和真人一样的消息。

type FocusKind = "stat" | "earn" | "craft" | "kid" | "you" | "free";

interface FocusDef {
  id: string;
  kind: FocusKind;
  stat?: StatKey;
  /** 各阶段的叫法，没写的用 all */
  name: { all: string } & { [K in Stage]?: string };
  do: string;
  cost: string;
  up: string[];
  down: string[];
  low: number;
  way?: { kind: ShiftKind; chance: number };
  age?: [number, number];
  flags?: string[];
  on: string;
}

interface FocusContent { ages: number[]; grow: number; max: number; pact: number; night: number; keep: number; seek?: { perDay: number; chance: number; close: number }; list: FocusDef[] }

interface Content { focus?: FocusContent }

/** 定下来的心思。st、money、close 是定的那天的数，算「这几年长了多少」用；n 照着过了几天，k 劲头攒了几格，tg 和 TA 一起的分钟，acts 每件事做了多少分钟 */
interface FocusEntry {
  id: string; age: number; turn: number;
  /** 日子自己过（开着）还是自己来 */
  on: boolean;
  n: number; k: number; tg: number;
  acts: { [label: string]: number };
  st: Stats; money: number; close: number;
}
/** 过完的一段：从几岁到几岁、长了多少、最常做的是哪件 */
interface FocusPast { id: string; from: number; to: number; days: number; n: number; tg: number; top: string; min: number; d: Partial<Stats>; money: number; close: number }

interface Person { focus?: FocusEntry; focused?: FocusPast[] }

interface LogEntry { focus?: { role: Role; id: string; name: string } }

/** 照这样过到下一道关：盯着哪条线、现在几分、大概能到几分、线是几分 */
interface FocusAim { gate: string; line: string; have: number; to: number; need: number }

/** WORLD 里的。can：现在摆得出来的几样；due：到了该重新定的时候；auto：这会儿是日子自己在过（客户端别拿摇杆的预测去顶）；last：上一段过得怎么样（该定的时候才带） */
interface FocusView {
  id: string | null; on: boolean; auto: boolean; n: number; x: number; pact: boolean;
  can: string[]; due: boolean; aim?: { [id: string]: FocusAim }; last?: FocusPast | null;
  /** 岔口：TA 在做的那件事（act），还等几秒 */
  ask?: { n: number; act: string; left: number };
  /** 各忙各的时候有一个放下手里的去找另一个（room.ts 的 roomSeek）：n 换了才是新的一回 */
  seek?: { n: number; by: Role; act: string };
}

var FOCUS_PREFIX = "fo_";
var FOCUS_DONE_PREFIX = "fd_";
/** 各自碰上事的机会：平常七成，由着性子来的人九成（world.ts 的 worldStartDay） */
var FOCUS_SOLO = 0.7;
var FOCUS_FREE_SOLO = 0.9;

function focusFind(c: Content, id: string | null | undefined): FocusDef | null {
  var list = c.focus && id ? c.focus.list : [];
  for (var i = 0; i < list.length; i++) if (list[i].id === id) return list[i];
  return null;
}

function focusOf(c: Content, p: Person): FocusDef | null {
  return p.focus ? focusFind(c, p.focus.id) : null;
}

/** 今天各自碰上事的机会 */
function focusSolo(c: Content, p: Person): number {
  var f = focusOf(c, p);
  return f && f.kind === "free" ? FOCUS_FREE_SOLO : FOCUS_SOLO;
}

function focusName(f: FocusDef, stage: Stage): string {
  return f.name[stage] || f.name.all;
}

/** 这个岁数落在第几段（focus.yaml 的 ages） */
function focusSpan(c: Content, age: number): number {
  var ages = c.focus ? c.focus.ages : [], n = -1;
  for (var i = 0; i < ages.length; i++) if (age >= ages[i]) n = i;
  return n;
}

/** 这会儿摆得出来的几样 */
function focusCan(s: LifeState, c: Content, role: Role): FocusDef[] {
  if (!c.focus || s.phase !== "life" || !s.persons || !s.persons[role].alive) return [];
  var p = s.persons[role], age = lifeAgeAt(s.turn);
  return c.focus.list.filter(function (f) {
    if (f.age && (age < f.age[0] || age > f.age[1])) return false;
    if (!lifeHasAll(p.flags, f.flags)) return false;
    if (f.kind === "you" && !s.persons![lifeOther(role)].alive) return false;
    if (f.kind === "kid" && kidAgeFor(s, role) === null) return false;
    if (f.kind === "craft") {
      var open = skillView(s, c, role).open;
      for (var k in open) return true;
      return false;
    }
    return true;
  });
}

/** 头一回见面还没演的那一会儿：先不问，也定不了 */
function focusEarly(s: LifeState, c: Content): boolean {
  return s.turn < 1 && !!worldOpeningEvent(s, c);
}

/** 该重新定了：头一回在认识了 TA 之后；往后每过一道关。今天的关口还没过完先不问 */
function focusDue(s: LifeState, c: Content, role: Role): boolean {
  if (!c.focus || s.phase !== "life" || !s.persons || !s.world || !s.persons[role].alive || focusEarly(s, c)) return false;
  if (worldMilestoneDue(s)) return false;
  var f = s.persons[role].focus;
  if (!f) return true;
  if (!focusFind(c, f.id)) return true;
  return focusSpan(c, lifeAgeAt(s.turn)) > focusSpan(c, f.age);
}

/** 过完的这一段收个尾：长了多少、最常做哪件事 */
function focusClose(s: LifeState, f: FocusEntry, p: Person): FocusPast {
  var top = "", min = 0;
  for (var k in f.acts) if (f.acts[k] > min) { top = k; min = f.acts[k]; }
  var d: Partial<Stats> = {};
  for (var i = 0; i < STAT_KEYS.length; i++) {
    var v = Math.round((p.stats[STAT_KEYS[i]] - f.st[STAT_KEYS[i]]) * 100) / 100;
    if (v !== 0) d[STAT_KEYS[i]] = v;
  }
  return {
    id: f.id, from: f.age, to: lifeAgeAt(s.turn), days: s.turn - f.turn, n: f.n, tg: Math.round(f.tg), top: top, min: Math.round(min), d: d,
    money: Math.round(p.money - f.money), close: Math.round(s.bond.close - f.close),
  };
}

/** 定心思。接着上一段的（还是同一样），劲头不断 */
function focusPick(s: LifeState, c: Content, role: Role, id: string): { error?: string; entry?: LogEntry } {
  var def = focusFind(c, id);
  if (!def || !focusCan(s, c, role).some(function (f) { return f.id === id; })) return { error: "这会儿定不了这个" };
  if (focusEarly(s, c)) return { error: "先见着人再说" };
  var p = s.persons![role], was = p.focus;
  if (was && was.id === id && !focusDue(s, c, role)) {
    p.focus = focusWith(was, { on: true });
    return {};
  }
  // 一天里反复改主意的不留案底：昨天以前定的才算过了一段
  if (was && s.turn > was.turn) {
    var past = focusClose(s, was, p);
    p.focused = (p.focused || []).concat([past]);
    if (c.focus && past.n >= c.focus.keep) lifeAddFlags(p, [FOCUS_DONE_PREFIX + was.id]);
  }
  if (was) lifeDropFlags(p, [FOCUS_PREFIX + was.id]);
  p.focus = {
    id: id, age: lifeAgeAt(s.turn), turn: s.turn, on: true, n: 0, k: was && was.id === id ? was.k : 0, tg: 0, acts: {},
    st: worldStatsCopy(p), money: p.money, close: s.bond.close,
  };
  lifeAddFlags(p, [FOCUS_PREFIX + id]);
  if (was && was.id === id) return {};
  var e = lifeEntry(s, "focus", def.on);
  e.focus = { role: role, id: id, name: focusName(def, lifeTimeAt(s.turn).stage) };
  s.log.push(e);
  return { entry: e };
}

/** 整条换掉：局面里的对象不就地加键 */
function focusWith(f: FocusEntry, d: Partial<FocusEntry>): FocusEntry {
  var out: any = {};
  for (var k in f) out[k] = (f as any)[k];
  for (var j in d) out[j] = (d as any)[j];
  return out;
}

/** 开着还是关着（自己来） */
function focusSwitch(s: LifeState, role: Role, on: boolean): string | null {
  var p = s.persons && s.persons[role];
  if (!p || !p.focus) return "还没定心思呢";
  p.focus = focusWith(p.focus, { on: on });
  return null;
}

/** 这件事算不算照着心思过 */
function focusServes(f: FocusDef, act: Action): boolean {
  if (f.kind === "stat") return ((act.stats as any)[f.stat!] || 0) > 0 && !act.duty;
  if (f.kind === "earn") return !act.duty && act.money > 0;
  if (f.kind === "craft") return !!act.learns;
  if (f.kind === "kid") return !!act.kid;
  return false; // you、free 不看是哪件事，focusDayEnd 另算
}

/** 劲头：这件事多长几成（1 是照常）。没定心思的人、不对路的事都是 1 */
function focusGrow(c: Content, p: Person, act: Action): number {
  var f = focusOf(c, p);
  return f && p.focus && focusServes(f, act) ? 1 + focusBonus(c, p) : 1;
}

function focusBonus(c: Content, p: Person): number {
  return c.focus && p.focus ? Math.min(c.focus.max, Math.round(p.focus.k * c.focus.grow * 1000) / 1000) : 0;
}

/** 两个人定的是同一样 */
function focusPact(s: LifeState): boolean {
  var q = s.persons!.qing, m = s.persons!.mei;
  return q.alive && m.alive && !!q.focus && !!m.focus && q.focus.id === m.focus.id;
}

/** 收工（赶在翻日子之前）：今天照着心思过没有，过了的劲头长一格 */
function focusDayEnd(s: LifeState, c: Content): void {
  if (!c.focus || !s.world || !s.persons) return;
  var pact = focusPact(s);
  for (var r = 0; r < ROLES.length; r++) {
    var p = s.persons[ROLES[r]];
    var def = p.alive ? focusOf(c, p) : null;
    if (!def || !p.focus) continue;
    var segs = (s.world.segs && s.world.segs[ROLES[r]]) || [];
    var acts: { [label: string]: number } = {}, tg = 0, hit = false, seen: { [id: string]: boolean } = {}, kinds = 0;
    for (var k in p.focus.acts) acts[k] = p.focus.acts[k];
    for (var i = 0; i < segs.length; i++) {
      var act = worldFindAction(c, segs[i].a), min = segs[i].t - segs[i].f;
      if (segs[i].tg) tg += min;
      if (act.duty) continue;
      if (!seen[act.id]) { seen[act.id] = true; kinds++; }
      if (focusServes(def, act)) hit = true;
      if (focusServes(def, act) || (def.kind === "you" && segs[i].tg) || def.kind === "free") acts[segs[i].l] = (acts[segs[i].l] || 0) + Math.round(min);
    }
    if (def.kind === "you") hit = tg > 0;
    if (def.kind === "free") hit = kinds > 0;
    p.focus = focusWith(p.focus, { acts: acts, tg: p.focus.tg + tg, n: p.focus.n + (hit ? 1 : 0), k: Math.min(99, p.focus.k + (hit ? (pact ? c.focus.pact : 1) : 0)) });
  }
}

// ---------- 照这样过下去 ----------

/** 一天里能自己支配的分钟（不算晚上那一段）：日程占掉的刨出去 */
function focusFreeMin(c: Content, d: Duty | null): number {
  var ds = d ? worldDutySlots(d) : null, n = 0;
  for (var i = 0; i < SLOTS.length - 1; i++) if (!ds || i < ds[0] || i > ds[1]) n += worldSlotLeft(c, i, 0);
  return n;
}

/**
 * 照这样过到下一道关，盯着的那条线大概能到几分：一天一天往下推，用的是真的成长规则（growthApply），日子按七成上学、三成歇着平均。
 * 只推长属性的那几样；别的心思看不到分上。推的是个大概：搭伴、事件、习惯都没算，真过下来多半比这个高一点
 */
function focusAim(s: LifeState, c: Content, role: Role, f: FocusDef): FocusAim | null {
  var p = s.persons![role], g = lifeGoal(s, c, role);
  if (g && g.kid) g = g.also || null;
  if (!g || f.kind !== "stat" || g.turns < 1) return null;
  var ev = lifeFindEvent(c, g.id), k = f.stat!;
  var lines = g.lines.filter(function (l) { return l.unit === "分" && l.by !== "亲近"; });
  if (!lines.length) return null;
  var me: Person = { stats: worldStatsCopy(p), born: p.born, flags: p.flags, active: { body: false, mind: false } } as any;
  var momentum = p.focus && p.focus.id === f.id ? p.focus.k : 0, F = c.focus!;
  for (var t = 0; t < g.turns; t++) {
    var at = { turn: s.turn + t } as LifeState, age = lifeAgeAt(at.turn);
    var tr = lifeTrack(c, p, age), best = 0;
    for (var i = 0; i < c.map.actions.length; i++) {
      var a = c.map.actions[i], rq = a.requires || {};
      var v = !a.duty && !a.quick && !a.menu && !a.learns && a.money >= 0 && a.minutes > 0 ? ((a.stats as any)[k] || 0) / a.minutes : 0;
      if (v > best && age >= (rq.minAge || 0) && age <= (rq.maxAge || 999) && !rq.home && lifeHasAll(p.flags, rq.flags) && lifeHasNone(p.flags, rq.notFlags)) best = v;
    }
    var min = tr.duty ? 0.7 * focusFreeMin(c, tr.duty) + 0.3 * focusFreeMin(c, tr.restDuty || null) : focusFreeMin(c, null);
    var x = 1 + Math.min(F.max, (momentum + t) * F.grow);
    growthApply(me, k, best * min * x, growthCtx(at, c, "action", true));
    if (tr.duty) for (var j = 0; j < STAT_KEYS.length; j++) growthApply(me, STAT_KEYS[j], ((tr.duty.stats as any)[STAT_KEYS[j]] || 0) * 0.7, growthCtx(at, c, "action"));
  }
  var out: FocusAim | null = null, gap = 0;
  for (var n = 0; n < lines.length; n++) {
    var o = ev.options.filter(function (x2) { return x2.id === lines[n].id; })[0];
    var w = o ? lifeOptionWeights(ev, o) : ev.score || {};
    if (!(w as any)[k]) continue;
    var to = lifePoints(lifeScore(me, w, lifePairBond(s, role)));
    var one: FocusAim = { gate: g.title, line: lines[n].text, have: lines[n].have, to: Math.max(to, lines[n].have), need: lines[n].need };
    // 够得着的里头挑最高的那条；一条都够不着就说差得最少的那条
    var d = one.to - one.need;
    if (!out || (d >= 0 ? gap < 0 || one.need > out.need : gap < 0 && d > gap)) { out = one; gap = d; }
  }
  return out;
}

/** 该定的时候把几样各自「照这样能到哪儿」算出来。WORLD 一秒五回，记一份：一天里只算一次。整条重新赋值（Nakama 冻住全局对象） */
var focusAimKey: { [R in Role]: string } = { qing: "", mei: "" };
var focusAimHeld: { [R in Role]: { [id: string]: FocusAim } } = { qing: {}, mei: {} };
function focusAims(s: LifeState, c: Content, role: Role, can: FocusDef[]): { [id: string]: FocusAim } {
  var p = s.persons![role];
  var key = c.version + "|" + s.seed + "|" + (s.life || 1) + "|" + s.turn + "|" + s.world!.slot + "|" + p.flags.length + "|" + can.length;
  if (focusAimKey[role] === key) return focusAimHeld[role];
  var out: { [id: string]: FocusAim } = {};
  for (var i = 0; i < can.length; i++) { var a = focusAim(s, c, role, can[i]); if (a) out[can[i].id] = a; }
  focusAimKey = role === "qing" ? { qing: key, mei: focusAimKey.mei } : { qing: focusAimKey.qing, mei: key };
  focusAimHeld = role === "qing" ? { qing: out, mei: focusAimHeld.mei } : { qing: focusAimHeld.qing, mei: out };
  return out;
}

// ---------- 给人看、修存档 ----------

function focusView(s: LifeState, c: Content, role: Role, auto: boolean, ask?: { n: number; act: string; left: number } | null, seek?: { n: number; by: Role; act: string } | null): FocusView | null {
  if (!c.focus || s.phase !== "life" || !s.persons || !s.persons[role].alive) return null;
  var p = s.persons[role], f = p.focus || null, can = focusCan(s, c, role), due = focusDue(s, c, role);
  var v: FocusView = {
    id: f ? f.id : null, on: !!f && f.on, auto: auto, n: f ? f.n : 0, x: Math.round(focusBonus(c, p) * 100), pact: focusPact(s),
    can: focusEarly(s, c) ? [] : can.map(function (d) { return d.id; }), due: due,
  };
  if (ask) v.ask = ask;
  if (seek) v.seek = seek;
  if (due) {
    v.aim = focusAims(s, c, role, can);
    v.last = f && s.turn > f.turn ? focusClose(s, f, p) : null;
  }
  return v;
}

/** 内容修复（save.ts 的 lifeRepair）：内容里已经没有的心思摘掉，重新定 */
function focusRepair(s: LifeState, c: Content, notes: string[]): void {
  if (!s.persons) return;
  for (var r = 0; r < ROLES.length; r++) {
    var p = s.persons[ROLES[r]];
    if (!p) continue;
    if (p.focus && !focusFind(c, p.focus.id)) {
      notes.push("persons." + ROLES[r] + " 的心思 " + p.focus.id + " 已不存在，重新定");
      lifeDropFlags(p, [FOCUS_PREFIX + p.focus.id]);
      delete p.focus;
    }
    if (p.focused && p.focused.some(function (x) { return !focusFind(c, x.id); })) p.focused = p.focused.filter(function (x) { return !!focusFind(c, x.id); });
  }
}
