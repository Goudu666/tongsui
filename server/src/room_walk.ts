// 两个人一起走（docs/DUET.md 第九节）：按住 TA，就牵上了。
//
// 牵着的时候：
//   领着的（lead）怎么走，跟着的就挨在边上怎么走，步子一样快；过门、上下楼、坐车都一块儿，路上花的钟点也一样花。
//   谁动手做一件事，另一个也跟着做（各人的床、各人的班除外）：这就是搭伴。
//   跟着的那个随时能接过来领路（take），也随时能松手（off）。
// 自己松开的：天黑翻篇、一个睡下了、各上各的班、命运把两个人送去了两个地方。
//
// 一个人赶路（go）：点 TA 的牌子就到 TA 跟前，点该去的那块牌子就到那儿，路上的几张图不一张一张走。
// 每个出口照样过 worldExit：锁着的过不去，坐车过桥照样花这一段的时间。
//
// 牵着手是眼前的事，不进存档（和照着过的那双手、敲门一样，记在房间里）。

/** 离得多近按得住（像素）；跟着的那个挨在边上多远（小时候一个拽着一个跑，胳膊拉得开；老了搀着，挨得紧）；老了一秒走多少 */
var WALK_REACH = 320;
/** 走着玩的：离得多近牵得上（米） */
var WALK_REACH_M = 4;
var WALK_GAP = 56;
var WALK_GAP_KID = 72;
var WALK_GAP_OLD = 38;
var WALK_OLD_AGE = 60;
var WALK_OLD_SPEED = 122;
/** 自己过日子的两个人，挨着、手上又都没事：一段掂量一回，牵不牵上。底数加上亲近那一截 */
var WALK_DRIFT = 0.45;
var WALK_DRIFT_CLOSE = 0.5;

interface WalkPair { lead: Role; n: number; turn: number; slot: number; side: number; y: number; ride: number; busy?: boolean }
interface WalkState { n: number; pair: WalkPair | null; ready: { [R in Role]?: boolean }; tried: number; quiet: number }
interface LifelineMatch { walk?: WalkState }
interface DuetContent { walk?: { folks: { [stage: string]: string[] } } }

function walkOf(state: LifelineMatch): WalkState {
  return state.walk || (state.walk = { n: 0, pair: null, ready: {}, tried: -1, quiet: -1 });
}

/** 这个座位是不是有人替着走（照着心思过的、电脑陪着的、不在线的影子） */
function walkProxy(state: LifelineMatch, role: Role): boolean {
  return !state.presences[role] || state.record.solo === role || roomAutoOn(state, role);
}

/** 现在牵不牵得上。牵得上返回 null */
function walkRefuse(state: LifelineMatch): string | null {
  var life = state.record.life!, w = life.world;
  if (life.phase !== "life" || !w || w.playing || w.event) return "这会儿腾不出手";
  var q = w.actors.qing, m = w.actors.mei;
  if (!q || !m || !life.persons!.qing.alive || !life.persons!.mei.alive) return "身边没有人";
  if (!lifeHasFlag(life.persons!.qing, "p_known")) return "还不认识呢";
  if (!worldIdle(q) || !worldIdle(m)) return "有一个手上正忙";
  var gap = cityGap(life); // 走着玩的按米数算
  if (gap !== null ? gap > WALK_REACH_M : q.y !== m.y || Math.abs(q.x - m.x) > WALK_REACH) return "走近一点";
  return null;
}

function walkTell(d: nkruntime.MatchDispatcher, state: LifelineMatch, body: any): void {
  var to: nkruntime.Presence[] = [];
  for (var i = 0; i < ROLES.length; i++) { var p = state.presences[ROLES[i]]; if (p && walkOf(state).ready[ROLES[i]]) to.push(p); }
  if (to.length) send(d, OP.WALK, body, to);
}

function walkJoin(state: LifelineMatch, lead: Role): void {
  var w = state.record.life!.world!, st = walkOf(state), a = w.actors[lead]!, b = w.actors[lifeOther(lead)]!;
  st.pair = { lead: lead, n: ++st.n, turn: state.record.life!.turn, slot: w.slot, side: b.x < a.x ? -1 : 1, y: a.y, ride: walkRide(a, w.slot) };
}

/** 松手。why：off 松开的，act 各忙各的，far 去了两个地方，shut 那边 TA 进不去 */
function walkDrop(d: nkruntime.MatchDispatcher, state: LifelineMatch, why: string, by?: Role): void {
  var st = walkOf(state);
  if (!st.pair) return;
  st.pair = null;
  walkTell(d, state, { kind: "off", why: why, by: by });
}

function walkRide(a: Actor, slot: number): number {
  return a.rideSlot === slot ? a.ride || 0 : 0;
}

/** WORLD 里的那一份：谁领着，led 是这会儿正被领着走的那个。没牵着是空的（安装包看见有这一栏，就知道这台服务器认得牵手） */
function walkView(state: LifelineMatch): { lead?: Role; n?: number; led?: Role | null } {
  var p = state.walk && state.walk.pair;
  if (!p) return {};
  var you = lifeOther(p.lead);
  return { lead: p.lead, n: p.n, led: walkHeld(state, you) ? you : null };
}

/** 跟着的那个这会儿不用自己拿主意：领着的还没定下来。领着的定了、又没跟成的，照旧自己想 */
function walkHeld(state: LifelineMatch, role: Role): boolean {
  var p = state.walk && state.walk.pair, w = state.record.life!.world;
  return !!p && !!w && p.lead !== role && !w.event && !w.playing && !worldReady(state.record.life!, p.lead);
}

function walkHandle(nk: nkruntime.Nakama, logger: nkruntime.Logger, d: nkruntime.MatchDispatcher, state: LifelineMatch, role: Role, body: any, sender: nkruntime.Presence | null): void {
  var st = walkOf(state), you = lifeOther(role);
  if (body.ready === true) { st.ready[role] = true; return; }
  if (body.go !== undefined) { walkGo(d, state, role, body, sender); return; }
  if (body.off === true) {
    if (st.pair) st.quiet = st.pair.turn;
    walkDrop(d, state, "off", role);
    return;
  }
  if (body.take === true) {
    if (st.pair && st.pair.lead !== role) { st.pair.lead = role; st.pair.side = -st.pair.side; }
    return;
  }
  if (body.hold !== true || st.pair) return;
  cityCome(state, you);
  var err = walkRefuse(state);
  if (!err && state.presences[you] && state.record.solo !== you && !st.ready[you]) err = "TA 那边的安装包还不会牵手";
  if (err) { sendError(d, sender, err); return; }
  walkJoin(state, role);
  walkTell(d, state, { kind: "hold", by: role });
}

/** 有一个做成了一件事：另一个跟着做同一件。各人的床不跟；上班上学的，正好是同一个地方才跟 */
function walkAct(nk: nkruntime.Nakama, logger: nkruntime.Logger, d: nkruntime.MatchDispatcher, state: LifelineMatch, role: Role, body: any): void {
  var p = state.walk && state.walk.pair, life = state.record.life!;
  if (!p || p.busy || !life.world) return;
  var you = lifeOther(role), sp = lifeAt(lifeMapIndex(CONTENT).spots, String(body.spot));
  var want = typeof body.action === "string" && body.action ? body.action : undefined;
  var act = sp ? worldPickAction(life, CONTENT, you, sp, want).act : null;
  if (!act || act.sleep || act.puppet || worldCanAct(life, CONTENT, you, sp.id, false, act.duty ? undefined : want)) return;
  p.busy = true;
  roomHandle(nk, logger, d, state, you, OP.ACT, act.duty ? { spot: sp.id } : body, null);
  p.busy = false;
  if (!act.quick && !act.duty) walkTell(d, state, { kind: "pull", by: role, act: act.label });
}

/** 每一跳：跟着的那个挨过去；领着的过了门，一块儿过 */
function walkTick(d: nkruntime.MatchDispatcher, state: LifelineMatch): void {
  var life = state.record.life!, w = life.world, st = state.walk;
  if (photoStill(state)) return; // 站好了等着按快门：谁也不挪
  if (life.phase === "life" && w) walkDrift(d, state);
  if (!st || !st.pair) return;
  var p = st.pair;
  if (life.phase !== "life" || !w || p.turn !== life.turn) { st.pair = null; return; }
  var you = lifeOther(p.lead), a = w.actors[p.lead], b = w.actors[you];
  if (!a || !b || !life.persons!.qing.alive || !life.persons!.mei.alive) { st.pair = null; return; }
  if (w.trip && (w.trip.qing || w.trip.mei)) { walkDrop(d, state, "far"); return; }
  if (a.asleep || b.asleep) { walkDrop(d, state, "act"); return; }
  if (!worldIdle(a) || !worldIdle(b)) {
    // 忙着的时候不跟；做的不是一个地方的事，就是各忙各的去了
    if (!worldIdle(a) && !worldIdle(b) && a.spot !== b.spot) walkDrop(d, state, "act");
    p.y = -1;
    return;
  }
  // 领着的已经定了（就这么过），跟着的还没：不拽着 TA，让 TA 自己走去做事。拽着的话 TA 走一步退一步，要站满九十秒（SLOT_PATIENCE）
  // 走开了就算松了手，下一段挨着了还能再牵
  if (worldReady(life, p.lead) && !worldReady(life, you)) {
    if (a.y !== b.y || Math.abs(a.x - b.x) > WALK_GAP_KID * 2) walkDrop(d, state, "act");
    return;
  }
  if (a.c && b.c) { // 走着玩的：脚底下怎么跟是客户端的事，这边只管两个人算在一处
    b.x = a.x + p.side * WALK_GAP;
    b.y = p.y = a.y;
    return;
  }
  var slot = w.slot, age = lifeAgeAt(life.turn), gap = age < 12 ? WALK_GAP_KID : age >= WALK_OLD_AGE ? WALK_GAP_OLD : WALK_GAP;
  if (a.y !== b.y) {
    if (b.y !== p.y) { walkDrop(d, state, "far"); return; } // 不是一块儿走散的（刚各忙完各的）：不硬拽
    var to = worldSceneAt(CONTENT, a.y);
    if (!to || worldSceneLock(life, CONTENT, to, you)) { walkDrop(d, state, "shut", p.lead); return; }
    var cost = walkRide(a, slot) - (p.slot === slot ? p.ride : 0);
    b.x = lifeClamp(a.x + p.side * gap, 0, to.width); // 门口常挨着图边：站出去半步，这会儿关了房间，再开就被 lifeRepair 送回家了
    b.y = a.y;
    outsideSeen(life, to, you);
    if (cost > 0) { b.ride = walkRide(b, slot) + cost; b.rideSlot = slot; }
  }
  p.y = a.y;
  p.slot = slot;
  p.ride = walkRide(a, slot);
  var sc = worldSceneAt(CONTENT, a.y);
  var x = a.x + p.side * gap;
  if (x < 0 || (sc && x > sc.width)) { p.side = -p.side; x = a.x + p.side * gap; }
  var step = (WALK_SPEED * 1.25) / TICK_RATE;
  b.x += Math.max(-step, Math.min(step, x - b.x));
}

/**
 * 两边都是日子自己在过的（或者电脑陪着的那个）：挨着、手上又都没事，就牵上，接着的事一块儿干。
 * 一段掂量一回；今天有人松过手就算了；该各上各的班的不牵
 */
function walkDrift(d: nkruntime.MatchDispatcher, state: LifelineMatch): void {
  var life = state.record.life!, w = life.world!, st = walkOf(state), key = roomSlotNo(life);
  if (st.pair || st.tried === key || st.quiet === life.turn || w.slot >= SLOTS.length - 1) return;
  if (roomSkims(state, life)) return; // 剪着过的日子换地方是切过去的，牵上手反倒没路可走；要慢慢过的那天再牵
  if (!walkSelf(state, "qing") || !walkSelf(state, "mei") || walkRefuse(state)) return;
  st.tried = key;
  var dq = worldDutyOpen(life, CONTENT, "qing"), dm = worldDutyOpen(life, CONTENT, "mei");
  if ((dq || dm) && !(dq && dm && dq.spot === dm.spot)) {
    if ((dq && w.slot >= worldDutySlots(dq)[0]) || (dm && w.slot >= worldDutySlots(dm)[0])) return;
  }
  var close = (life.bond && life.bond.close) || 0;
  // 照这一世的随机数算一个，不往前拨它：牵不牵手不该把后面抽到的事换掉
  if (lifeRand({ rng: (life.rng + key * 7919) >>> 0 }) >= WALK_DRIFT + (WALK_DRIFT_CLOSE * close) / 100) return;
  walkJoin(state, key % 2 ? "qing" : "mei"); // 一段换一个领着：两个人的心思都照顾到
  walkTell(d, state, { kind: "drift", by: st.pair!.lead });
}

/** 照着心思过的，人在线、正开着；或者电脑陪着的那个。真人自己走着的不替他牵 */
function walkSelf(state: LifelineMatch, role: Role): boolean {
  return state.record.solo === role ? !!state.presences[lifeOther(role)] && roomAutoOn(state, lifeOther(role)) : roomAutoOn(state, role);
}

/** 一个人赶路：go 是 "mate"、点位的 id、"zone:<地方>" 或者 "scene:<图>" */
function walkGo(d: nkruntime.MatchDispatcher, state: LifelineMatch, role: Role, body: any, sender: nkruntime.Presence | null): void {
  var life = state.record.life!, w = life.world, a = w && w.actors[role];
  if (life.phase !== "life" || !w || !a) { sendError(d, sender, "人生还没开始"); return; }
  if (roomAutoOn(state, role)) roomMine(state, role);
  if (w.playing) { sendError(d, sender, "这一段正在过"); return; }
  if (w.event && w.event.roles.indexOf(role) >= 0) { sendError(d, sender, "先做完眼前的选择"); return; }
  if (!worldIdle(a)) { sendError(d, sender, a.asleep ? "已经睡下了" : "这一段已经定了"); return; }
  var go = String(body.go), to: [number, number] | null = null;
  if (go === "mate") {
    var b = w.actors[lifeOther(role)];
    if (!b || !life.persons![lifeOther(role)].alive) { sendError(d, sender, "身边没有人"); return; }
    if (!lifeHasFlag(life.persons![role], "p_known")) { sendError(d, sender, "还不认识呢"); return; }
    to = [b.x, b.y];
  } else if (go.indexOf("zone:") === 0) {
    var z = palZoneOf(CONTENT, go.slice(5)), zs = z && palSceneOf(CONTENT, z.scene);
    if (z && zs) to = [z.span[0] + (z.span[1] - z.span[0]) / 2, zs.floors[z.floor]];
  } else if (go.indexOf("scene:") === 0) {
    var sc = palSceneOf(CONTENT, go.slice(6));
    if (sc && sc.id === worldSceneAt(CONTENT, a.y)!.id) return;
    if (sc) to = walkInto(sc);
  } else {
    var sp = palSpotOf(CONTENT, go);
    if (sp) to = [sp.at[0], sp.at[1]];
  }
  if (!to) { sendError(d, sender, "没有这个地方"); return; }
  var err = walkTravel(state, role, to, WALK_ENTER);
  if (err) sendError(d, sender, go === "mate" ? "TA 那儿你进不去，喊一声吧" : err);
  // 走之前路上发出去的 MOVE 还会陆续到：那是老地方的横坐标，不能拿来挪这边的人（同 EXIT）
  var xs = Number(body.seq) || 0;
  if (xs > (state.moveSeq[role] || 0)) state.moveSeq[role] = xs;
}

/** 只说去哪张图的：奔谁都能用的头一个点位，没有就奔当中 */
function walkInto(sc: Scene): [number, number] {
  for (var i = 0; i < CONTENT.map.spots.length; i++) {
    var sp = CONTENT.map.spots[i], z = palZoneOf(CONTENT, sp.zone);
    if (sp.scene === sc.id && !(z && z.owner)) return [sp.at[0], sp.at[1]];
  }
  return [sc.width / 2, sc.floors[sc.floors.length - 1]];
}

/** 到了地方还差这么远：最后几步自己走过去 */
var WALK_ENTER = 300;

/** 省略（电影里的剪接）：中间路过的几张图不走给人看，直接到要去的那一张，离要去的那一点还有 enter 远。返回走不到的原因 */
function walkTravel(state: LifelineMatch, role: Role, to: [number, number], enter: number): string | null {
  var life = state.record.life!, a = life.world!.actors[role]!;
  for (var n = 0; n < 16; n++) {
    var rt = palRoute(life, CONTENT, role, a.x, a.y, to[0], to[1]);
    if (!rt) return "那儿现在去不了";
    if (!rt.exit) {
      if (Math.abs(a.x - rt.x) > enter) a.x = rt.x + (a.x > rt.x ? enter : -enter);
      return null;
    }
    a.x = rt.x;
    var err = worldExit(life, CONTENT, role, rt.exit.id);
    if (err) return err;
  }
  return "那儿现在去不了";
}
