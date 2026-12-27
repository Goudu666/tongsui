/**
 * 换口气（docs/PACE.md）：刚过完一件事，歇几秒再摆下一件，别一张牌还没放下又弹一张。
 *
 * 缓的只有平常的小事：各自碰上的、随机的默契事、家里安排的、一人半句和猜拳、一辈子的线。
 * 外地的电话也缓，同样只缓短的那几秒。主线、关口、最后那几天照原来的钟点来，一秒不耽误。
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
function breathKeep(s: LifeState, c: Content, story: { mirror: string | null; qing?: string | null; mei?: string | null }, msDue: boolean, fate: WorldState["fate"], role: Role, ev: LifeEvent): boolean {
  var keep = BREATH_CROWD[Math.min(breathCrowd(s, story, msDue, fate, role), BREATH_CROWD.length - 1)];
  if (keep >= 1 || breathLeads(ev) || breathBacks(c, ev)) return true;
  if ((ev.requires.flags || []).length > 0) keep = (1 + keep) / 2;
  return lifeRand(s) < keep;
}

/** 今天已经排了几样 */
function breathCrowd(s: LifeState, story: { mirror: string | null; qing?: string | null; mei?: string | null }, msDue: boolean, fate: WorldState["fate"], role: Role): number {
  // 十二岁以前三个月就是一个日子，一世一半的日子在这儿：每天都当已经排了一样
  return (lifeTimeAt(s.turn).stage === "childhood" ? 1 : 0) + (msDue ? 1 : 0) + (story.mirror || fate.mirror ? 1 : 0) + (story[role] ? 1 : 0) + (fate.side ? 1 : 0) + (fate.treat ? 1 : 0) + (fate.arc && fate.arc[role] ? 1 : 0);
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
  if (c.story) c.story.events.forEach(function (e) { scan(e, null); });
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

/** 平常的小事这会儿先别来（both 是两个人一起的那种）：还没歇够，或者今天的主线就在这一段等着（让它先来，免得小事刚完主线又弹出来） */
function breathHold(s: LifeState, c: Content, both: boolean): boolean {
  var w = s.world!;
  if (both ? breathShort(w) : w.breath !== undefined) return true;
  var ids = [w.fate.mirror, w.fate.qing, w.fate.mei];
  for (var i = 0; i < ids.length; i++) {
    var id = ids[i];
    if (!id || w.done.indexOf(id) >= 0) continue;
    var ev = storyFindEvent(c, id);
    if (ev && storyNow(ev, w.slot)) return true;
  }
  return false;
}

/** 一辈子的线今晚轮到他、只是还差这口气：先别急着去睡（pal.ts） */
function breathArcSoon(w: WorldState, role: Role): boolean {
  var id = w.fate.arc && w.fate.arc[role];
  return w.slot >= ARC_SLOT && breathShort(w) && !!id && w.done.indexOf(id) < 0;
}
