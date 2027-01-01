/**
 * 换口气（docs/PACE.md）：刚过完一件事，歇几秒再摆下一件，别一张牌还没放下又弹一张。
 *
 * 缓的只有平常的小事：各自碰上的、随机的默契事、家里安排的、一人半句和猜拳、一辈子的线。
 * 外地的电话也缓，同样只缓短的那几秒。主线、关口、最后那几天照原来的钟点来，一秒不耽误。
 * 一天也有个头：一个人最多过 DAY_CAP 件，排不下的挪到后几天（s.later）。
 * 这几秒里日子照样在走。一段在眼前过完了也算歇过（world.ts 的 worldSlotReset）：手快的人几秒钟过一段，不能让他把该来的事都躲过去。
 */

/** 上一件结完，隔这么多秒（房间的钟）。结果卡自己翻过去要两三秒，算在里头 */
var BREATH_SEC = 12;
/** 两个人一起的那几样先来：只歇这么多秒。一个人的小事让着它们 */
var BREATH_BOTH = 6;
/** 一天里已经排了几样，没有下文的小事留下来的机会：排得越满留得越少。什么都没排的日子照旧 */
var BREATH_CROWD = [1, 0.3, 0.12, 0.08];

/** 平常小事里抽一件：收得回从前那一笔的，分量乘这么多。占的是平常小事的位子，一世不多来几件 */
var BREATH_BACK = 2;
/** 一个标记底下挂的事超过这么多件，说的就是过的什么日子，不是从前那一笔 */
var BREATH_BACK_MANY = 8;

interface WorldState {
  /** 还要歇几秒。可选：不用歇的、旧存档没有 */
  breath?: number;
}

/** 刚结完一件 */
function breathTake(w: WorldState): void {
  w.breath = BREATH_SEC;
}

/** 起外号、说说 TA、留一天、挑习惯、定心思：不算事件，也是一张牌。答完了一样歇口气（room.ts） */
function breathPage(w: WorldState, op: number, body: any): void {
  if (op === OP.NICK || op === OP.NATURE || op === OP.KEEP || op === OP.HABIT || (op === OP.FOCUS && typeof body.id === "string")) breathTake(w);
}

/** 每一跳往下减（没有事摆着的时候才走） */
function breathStep(w: WorldState, dtSec: number): void {
  if (w.breath === undefined) return;
  w.breath -= Math.max(dtSec, 0);
  if (w.breath <= 0) delete w.breath;
}

/**
 * 今天排得满不满：主线、关口、两个人的事、家里安排的、另加的一件、一辈子的线，一样算一样。满的日子，抽到的那件小事不一定留（worldStartDay）。
 * 有下文的一定留（breathLeads）：少来一回，后头几十年的线和结局就断了。
 * 收从前那一笔的也一定留（breathBacks）：小时候选的那一下，等了几十年才轮到它有下文。
 * 只有他这样的人才碰得上的（这户人家的、这一行的、从前选出来的）减一半：全按谁都碰得上的减，窗口窄的那几件一辈子也轮不到
 */
function breathKeep(s: LifeState, c: Content, msDue: boolean, fate: WorldState["fate"], role: Role, ev: LifeEvent): boolean {
  var keep = BREATH_CROWD[Math.min(breathCrowd(s, msDue, fate, role), BREATH_CROWD.length - 1)];
  if (keep >= 1 || breathLeads(ev) || breathBacks(c, ev)) return true;
  if ((ev.requires.flags || []).length > 0) keep = (1 + keep) / 2;
  return lifeRand(s) < keep;
}

/** 今天已经排了几样 */
function breathCrowd(s: LifeState, msDue: boolean, fate: WorldState["fate"], role: Role): number {
  // 十二岁以前三个月就是一个日子，一世一半的日子在这儿：每天都当已经排了一样
  return (lifeTimeAt(s.turn).stage === "childhood" ? 1 : 0) + (msDue ? 1 : 0) + (fate.mirror ? 1 : 0) + (fate.side ? 1 : 0) + (fate.treat ? 1 : 0) + (fate.arc && fate.arc[role] ? 1 : 0);
}

/** 这件事有没有下文：选了会留下标记（成家、要孩子、拜师、开铺子） */
function breathLeads(ev: LifeEvent): boolean {
  return ev.options.some(function (o) {
    var e = o.effects;
    return e.flags.length > 0 || !!(e.drop && e.drop.length) || !!(e.flagsIf && e.flagsIf.length);
  });
}

/**
 * 这件事收不收得回从前的一笔：它要的标记里，有一个是别的随机事里选出来的。
 * 关口、主线也给的（成家、上哪儿上班），底下挂着一大串事的（有了孩子、断了来往），那是「他过的什么日子」，不算伏笔
 */
function breathBacks(c: Content, ev: LifeEvent): boolean {
  if (breathBackOf !== c) { breathBackIds = breathBackMake(c); breathBackOf = c; }
  return breathBackIds[ev.id] === true;
}

/** 算一遍记下来：排一天的事要问几百回。整条重新赋值，不往全局对象上加键（docs/SKILLS.md 第 6.5 节） */
var breathBackIds: { [id: string]: boolean } = {};
var breathBackOf: Content | null = null;

function breathBackMake(c: Content): { [id: string]: boolean } {
  var by: { [flag: string]: { [id: string]: boolean } } = {}; // 标记 -> 哪几件随机事选得出来
  var born: { [flag: string]: boolean } = {}; // 关口、主线也给的
  var add = function (flags: string[] | undefined, id: string | null): void {
    for (var i = 0; flags && i < flags.length; i++) {
      if (id === null) { born[flags[i]] = true; continue; }
      if (!by[flags[i]]) by[flags[i]] = {};
      by[flags[i]][id] = true;
    }
  };
  var scan = function (ev: LifeEvent, id: string | null): void {
    ev.options.forEach(function (o) {
      add(o.effects.flags, id);
      (o.effects.flagsIf || []).forEach(function (x) { add(x.add, id); });
    });
    var same = ev.resonance || {};
    Object.keys(same).forEach(function (k) { add((same[k] as { flags?: string[] }).flags, id); });
    if (ev.dissonance) add((ev.dissonance as { flags?: string[] }).flags, id);
  };
  c.events.forEach(function (e) { scan(e, e.kind === "mirror" || e.kind === "solo" ? e.id : null); });
  var needs = function (e: LifeEvent): string[] {
    var rq = e.requires || {};
    return (rq.flags || []).concat((rq.either && rq.either.flags) || []);
  };
  var small = c.events.filter(function (e) { return e.kind === "mirror" || e.kind === "solo"; });
  var hung: { [flag: string]: number } = {}; // 标记底下挂着几件
  small.forEach(function (e) { needs(e).forEach(function (f) { hung[f] = (hung[f] || 0) + 1; }); });
  var out: { [id: string]: boolean } = {};
  small.forEach(function (e) {
    needs(e).forEach(function (f) {
      if (!born[f] && hung[f] <= BREATH_BACK_MANY && by[f] && Object.keys(by[f]).some(function (id) { return id !== e.id; })) out[e.id] = true;
    });
  });
  return out;
}

/** 两个人的事也还得再等等：离上一件太近 */
function breathShort(w: WorldState): boolean {
  return w.breath !== undefined && w.breath > BREATH_SEC - BREATH_BOTH;
}

/** 平常的小事这会儿先别来（both 是两个人一起的那种）：还没歇够 */
function breathHold(s: LifeState, both: boolean): boolean {
  var w = s.world!;
  return both ? breathShort(w) : w.breath !== undefined;
}

/** 一辈子的线今晚轮到他、只是还差这口气：先别急着去睡（pal.ts） */
function breathArcSoon(w: WorldState, role: Role): boolean {
  var id = w.fate.arc && w.fate.arc[role];
  return w.slot >= ARC_SLOT && breathShort(w) && !!id && w.done.indexOf(id) < 0;
}

// ---------- 一天有个头（docs/PACE.md 第 2 节） ----------

/** 一个人一天最多几件：关口、两个人的、各自的、由头都算 */
var DAY_CAP = 4;
/** 挪下来的最多攒几件，再多的是早先的先放下 */
var LATER_KEEP = 4;
/** 谁先占位子：关口 > 傍晚才来的那几样（一辈子的线、家里安排的、多出来的一件）> 两个人的事 > 各自的小事 > 由头 */
var DAY_RANK = { gate: 0, eve: 1, both: 2, solo: 3, cue: 4 };

interface LifeState {
  /** 那天排不下、挪到后几天的：both 是两个人的，qing、mei 是各自的。可选：没有就是没挪过 */
  later?: { both?: string[]; qing?: string[]; mei?: string[] };
}

/** 这个人今天已经过了几件 */
function dayCards(s: LifeState, role: Role): number {
  var n = 0;
  for (var i = s.log.length - 1; i >= 0 && s.log[i].turn === s.turn; i--) if (s.log[i].events[role]) n++;
  return n;
}

/** 今天排着、还没来的，排在 rank 前头的有几件。过了钟点来不了的不算 */
function dayOwed(c: Content, w: WorldState, role: Role, rank: number): number {
  var f = w.fate, due = function (id: string | null | undefined, r: number): number {
    if (!id || r >= rank || w.done.indexOf(id) >= 0 || !lifeHasEvent(c, id)) return 0;
    var when = lifeFindEvent(c, id).when;
    return !when || when[1] > SLOTS[w.slot][0] ? 1 : 0;
  };
  return due(f.milestone, DAY_RANK.gate) + due(f.arc && f.arc[role], DAY_RANK.eve) + due(f.treat, DAY_RANK.eve) + due(f.side, DAY_RANK.eve) + due(f.mirror, DAY_RANK.both) + due(f[role], DAY_RANK.solo);
}

/** 这几个人今天还放不放得下一件 rank 这一档的：先给排在前头的留好位子 */
function dayFits(s: LifeState, c: Content, roles: Role[], rank: number): boolean {
  return roles.every(function (r) { return dayCards(s, r) + dayOwed(c, s.world!, r, rank) < DAY_CAP; });
}

/** 挪到后几天 */
function dayLater(s: LifeState, whose: "both" | Role, id: string): void {
  var old = (s.later && s.later[whose]) || [];
  if (old.indexOf(id) >= 0) return;
  var next: { both?: string[]; qing?: string[]; mei?: string[] } = { };
  (["both", "qing", "mei"] as ("both" | Role)[]).forEach(function (k) { if (s.later && s.later[k]) next[k] = s.later[k]; });
  next[whose] = old.concat([id]).slice(-LATER_KEEP);
  s.later = next;
}

/**
 * 今天已经放不下的，从今天拿下来。两个人的随机事、各自的小事挪到后几天；
 * 别的几样自己会再排（一辈子的线、家里安排的、多出来的一件，明天照样够条件），只是今天先不来（worldFate 里问 dayFits）
 */
function dayShelve(s: LifeState, c: Content): void {
  var w = s.world!, alive = worldAliveRoles(s), m = w.fate.mirror;
  if (s.turn === 0) return;
  if (m && w.done.indexOf(m) < 0 && !dayFits(s, c, alive, DAY_RANK.both)) {
    dayLater(s, "both", m);
    w.fate.mirror = null;
  }
  for (var i = 0; i < alive.length; i++) {
    var id = w.fate[alive[i]];
    if (!id || w.done.indexOf(id) >= 0 || dayFits(s, c, [alive[i]], DAY_RANK.solo)) continue;
    dayLater(s, alive[i], id);
    w.fate[alive[i]] = null;
  }
}

/** 早上排事：从前挪下来的，今天够条件的头一件先来，不用再抽。碰上过的、过了那个年纪的丢掉 */
function dayResume(s: LifeState, c: Content, whose: "both" | Role, ok: (e: LifeEvent) => boolean): string | null {
  var list = s.later && s.later[whose];
  if (!list || !list.length) return null;
  var t = lifeTimeAt(s.turn), seen = lifeSeenIds(s, whose === "both" ? undefined : whose), got: string | null = null;
  var rest = list.filter(function (id) {
    if (!lifeHasEvent(c, id) || seen[id]) return false;
    var e = lifeFindEvent(c, id);
    if (e.stage !== t.stage || (e.requires.maxAge !== undefined && t.age > e.requires.maxAge)) return false;
    if (got || !ok(e)) return true;
    got = id;
    return false;
  });
  dayKeep(s, whose, rest);
  return got;
}

/** 这一格还剩哪几件；都空了就不在存档里留东西 */
function dayKeep(s: LifeState, whose: "both" | Role, rest: string[]): void {
  if (rest.length) s.later![whose] = rest;
  else delete s.later![whose];
  if (!s.later!.both && !s.later!.qing && !s.later!.mei) delete s.later;
}

/** 剧情改了以后（save.ts 的 lifeRepair）：挪下来的那件没了，作废 */
function dayRepair(s: LifeState, c: Content, notes: string[]): void {
  (["both", "qing", "mei"] as ("both" | Role)[]).forEach(function (k) {
    var list = s.later && s.later[k];
    if (!list) return;
    dayKeep(s, k, list.filter(function (id) {
      if (lifeHasEvent(c, id)) return true;
      notes.push("later." + k + " " + id + " 已不存在，作废");
      return false;
    }));
  });
}
