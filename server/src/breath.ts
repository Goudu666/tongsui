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
var BREATH_CROWD = [1, 0.35, 0.15, 0.1];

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
 * 只有他这样的人才碰得上的（这户人家的、这一行的、从前选出来的）减一半：全按谁都碰得上的减，窗口窄的那几件一辈子也轮不到
 */
function breathKeep(s: LifeState, story: { mirror: string | null; qing?: string | null; mei?: string | null }, msDue: boolean, fate: WorldState["fate"], role: Role, ev: LifeEvent): boolean {
  // 十二岁以前三个月就是一个日子，一世一半的日子在这儿：每天都当已经排了一样
  var n = (lifeTimeAt(s.turn).stage === "childhood" ? 1 : 0) + (msDue ? 1 : 0) + (story.mirror || fate.mirror ? 1 : 0) + (story[role] ? 1 : 0) + (fate.side ? 1 : 0) + (fate.treat ? 1 : 0) + (fate.arc && fate.arc[role] ? 1 : 0);
  var keep = BREATH_CROWD[Math.min(n, BREATH_CROWD.length - 1)];
  if (keep >= 1 || breathLeads(ev)) return true;
  if ((ev.requires.flags || []).length > 0) keep = (1 + keep) / 2;
  return lifeRand(s) < keep;
}

/** 这件事有没有下文：选了会留下标记（成家、要孩子、拜师、开铺子） */
function breathLeads(ev: LifeEvent): boolean {
  return ev.options.some(function (o) {
    var e = o.effects;
    return e.flags.length > 0 || !!(e.drop && e.drop.length) || !!(e.flagsIf && e.flagsIf.length);
  });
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
