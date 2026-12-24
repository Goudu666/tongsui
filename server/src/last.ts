// 先走的那个人：最后一个傍晚，和剩下的那个人的第一个早上（content/events/last.yaml，文字的写法见 docs/DRAMA.md）。
// 这几件不进随机池（events 上写着 fixed: true，lifeEligible 不认），到了时候由这里直接开始，不用人走过去：
//   傍晚   照现在的身子（growthLimit）过不到下一个日子的那天，到了傍晚。两个人都在、在一片地方，就碰一回面。
//          不说是最后一回：选的那句话第二天早上、讣告上才用得着。之后又撑过去了的，就是平常的一个傍晚
//   早上   对门是昨天夜里走的：今天一早先过这一件，别的往后排
// 局面里不另存东西：讣告在长卷里，过没过看 lifeSeenIds

/** 不进随机池的事：什么时候发生由代码定 */
interface LifeEvent { fixed?: boolean }

/** 两个人认不认识（住对门的、老存档一直算认识） */
function lastKnown(s: LifeState): boolean {
  return birthNextDoor(s) || lifeHasFlag(s.persons!.qing, "p_known");
}

var LAST_EVENING_SLOT = 3; // 傍晚那一段（SLOTS 里的第几段）

/** 头一件合这个人（mirror 是两个人的并集）的：按文件里的顺序 */
function lastPick(s: LifeState, c: Content, kind: "mirror" | "solo", role: Role | null): LifeEvent | null {
  var flags = role ? s.persons![role].flags : s.persons!.qing.flags.concat(s.persons!.mei.flags);
  for (var i = 0; i < c.events.length; i++) {
    var e = c.events[i];
    if (!e.fixed || e.kind !== kind || e.stage !== "old") continue; // 年轻时候那几件是 rift.ts 的
    var rq = e.requires || {};
    if (lifeHasAll(flags, rq.flags) && lifeHasNone(flags, rq.notFlags)) return e;
  }
  return null;
}

function lastSeen(s: LifeState, c: Content, kind: "mirror" | "solo", role: Role): boolean {
  var seen = lifeSeenIds(s, role);
  return c.events.some(function (e) { return !!e.fixed && e.stage === "old" && e.kind === kind && !!seen[e.id]; });
}

/** 对门是不是昨天夜里走的 */
function lastJustGone(s: LifeState, role: Role): boolean {
  if (s.persons![lifeOther(role)].alive) return false;
  for (var i = s.log.length - 1; i >= 0 && s.log[i].turn >= s.turn - 1; i--) {
    var e = s.log[i];
    if (e.kind === "death" && e.turn === s.turn && (e.gone ? e.gone !== role : true)) return true;
  }
  return false;
}

/** 手上的事放下（同关口：前几段就在做的照常结算，这一段才定的撤回来） */
function lastDrop(s: LifeState, c: Content, role: Role) {
  var w = s.world!, a = w.actors[role]!;
  if (a.action && a.from !== undefined && a.from < w.slot) worldFinish(s, c, role);
  else if (a.action) worldCancel(s, c, role);
  worldClearAction(a);
  delete w.ready[role];
}

/** 今天早上、今天傍晚该不该过这一件。开始了就返回 true（out.started） */
function lastBegin(s: LifeState, c: Content, out: WorldTick): boolean {
  var w = s.world!;
  var alive = worldAliveRoles(s);
  if (alive.length === 1) {
    var r = alive[0];
    if (!lastKnown(s) || !lastJustGone(s, r) || lastSeen(s, c, "solo", r)) return false;
    var me = lastPick(s, c, "solo", r);
    if (!me) return false;
    lastDrop(s, c, r);
    w.event = { eventId: me.id, kind: "solo", roles: [r], choices: {}, shadow: [] };
    out.started = w.event;
    return true;
  }
  if (worldMilestoneDue(s)) return false; // 今天有关口的，先过关
  var next = lifeAgeAt(s.turn + 1);
  if (alive.length < 2 || next < c.rules.lifespan.min || !lastKnown(s)) return false;
  var asleep = alive.every(function (x) { return w.actors[x]!.asleep; });
  if (w.slot < LAST_EVENING_SLOT && !asleep) return false;
  if (!alive.some(function (x) { return growthLimit(s, c, x) <= next; })) return false;
  if (alive.some(function (x) { return lastSeen(s, c, "mirror", x); })) return false;
  if (worldFarAt(c, w.actors.qing!) !== worldFarAt(c, w.actors.mei!)) return false; // 隔着一趟车，碰不上
  var ev = lastPick(s, c, "mirror", null);
  if (!ev) return false;
  if (asleep && w.slot < LAST_EVENING_SLOT) { // 都早早睡下了：钟拨到傍晚，再把人叫起来（同 worldStoryForce）
    w.slot = LAST_EVENING_SLOT;
    w.minute = SLOTS[w.slot][0];
    worldSlotReset(w);
  }
  for (var i = 0; i < alive.length; i++) lastDrop(s, c, alive[i]);
  // 两口子在家里，别的在河边
  var home = lifeHasFlag(s.persons!.qing, "p_married");
  var at = home ? worldHomeBed(s, c, "qing") : storyPlace(s, c, "river", "qing");
  if (at) for (var j = 0; j < alive.length; j++) {
    var a = w.actors[alive[j]]!;
    a.x = at.at[0] + j * 70;
    a.y = at.at[1];
  }
  w.event = { eventId: ev.id, kind: "mirror", roles: alive.slice(), choices: {}, shadow: [] };
  out.started = w.event;
  return true;
}
