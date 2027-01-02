// 「一个人过」的对门：电脑陪着过的那个人（安装包里的单机，2026-11-28）。
// 网页版（web/local.js）在浏览器里跑这同一个人；这里把它搬进服务器的房间，手机上不用配对码也能从投胎过到结局。
// 规则一行不改：TA 走的是和真人一样的消息（MOVE / ACT / CHOOSE / PASS / ROLL / AGAIN），经 room.ts 的 roomHandle 处理。
// TA 只在真人在房间里时动（人走了，房间停着等人），不进存档：房间重新拉起来，TA 从头想。
//
// 性子（从 tools/playthrough.mjs「认真的人」改来，只管一个座位）：
//   先赶主线、再上学上班、再看命运今天准备的事，饿了吃困了睡；
//   你在做正经事，TA 多半过来一起（搭伴）；不然朝下一道关使劲，心情差了先玩。
//   事件里看完字再选，默契越高越可能和你想到一块儿去，但到不了九成（各走各的那一半玩法得留着）。
//
// 像个人（2026-12-19，docs/PAL.md）：
//   会开口——约你去做一件事（先走到你跟前）、放下手里的事过来找你、你来了招呼一声。话在 content/pal.yaml，
//     记在 pal.say 上，随 WORLD 的 actors[role].say 发给客户端（n 递增才是新的一句）。真人的座位没有这一栏。
//   定了也还看着你——TA 定了自己的事以后看见你去做别的正经事，可能撤回来（CANCEL）过去找你，一段只改一回主意。
//   有自己的心愿（wish.ts）——一个人就能了的自己去做；要两个人的来约你；你心里那桩要两个人的，TA 也替你想着。
//   你先定了，TA 不磨蹭。

/** 两个座位上的人没起名字就叫这个：你当青，对门是阿蘅；你当梅，对门是小满 */
var PAL_NAMES: { [R in Role]: string } = { qing: "小满", mei: "阿蘅" };
/** 电脑对门在存档里的「用户 id」：不是 Nakama 的真用户，进不了房间，也收不到通知 */
var PAL_USER_PREFIX = "pal:";

/** look：对门正看着我眼前这件事（插一手，aside.ts）；hand：两个人正牵着（room_walk.ts） */
interface PalMate { here: boolean; call: string | null; look?: boolean; hand?: boolean }

interface PalState {
  role: Role;
  /** 还要等几跳再动（看字、走神、按钮按下去以后的那一下） */
  wait: number;
  plan: PalPlan | null;
  moveSeq: number;
  /** 今天看过的提示（命运的事）：一段只去一回 */
  tried: { [k: string]: boolean };
  slotKey: string;
  evKey: string;
  joinedYou: boolean;
  rollAt: number;
  againSent: boolean;
  /** 调试（TONGSUI_DEBUG 的自动驾驶）：只走路做事，事件和投胎、再来一世留给真人的界面 */
  hands?: boolean;
  /** 照着心思过（focus.ts，room.ts 的 roomAuto）：坐在真人的座位上，空下来做什么听 palFocus 的。hands 一定也开着 */
  auto?: boolean;
  /** 照着心思过的时候，对门是不是也在照着过、定的是不是同一样（房间每一跳告诉它） */
  pact?: boolean;
  /** 这一段等了对门几秒 */
  waited?: number;
  /** 对门在不在（真人连着，或者电脑坐着），和 TA 这会儿是不是正来叫我去做哪件事（房间每一跳告诉它） */
  mate?: PalMate;
  /** 眼前这件是你的事：TA 打算插什么手、还掂量几跳（aside.ts）；是 TA 的事、你正看着：为你多等了几跳 */
  hint?: { id: string; grab: boolean; wait: number } | null;
  held?: number;
  /** 正跟你商量的那件事（talk.ts）：到了哪一步、还掂量几跳、坚持过一回没有 */
  talk?: { step: string; wait: number; stood: boolean };
  /** 照着心思过的时候，今天去找过对门几回；这一段掂量过了 */
  sought?: { turn: number; n: number };
  seekKey?: string;
  /** 岔口：TA 正做着一件跟我心思不沾边的事，问一声过不过去。n 递增才是新的一问，left 还等几秒，yes 人点了过去；days 今天问过几回 */
  ask?: { n: number; turn: number; times: number; label: string; left: number; yes: boolean };
  /** 今天空下来做过的那几件：换着花样来 */
  did?: { turn: number; acts: string[] };
  /** 腻不腻：近来各样事做过几回，过一天淡掉三成。自己挑事的时候先挑不腻的（palTired） */
  worn?: { turn: number; n: { [act: string]: number } };
  /** 定心思（focus.ts）：为哪一天的掂量、还琢磨几跳。每回整条换掉 */
  aim?: { k: string; wait: number };
  /** 上回写信是哪一天（分在两片的那几年：收到信隔天回一封，好些天没写也写一封） */
  letterTurn?: number;
  /** 说出口的那一句：n 递增才是新的一句，k 是哪一类（pal.yaml 的 lines），t 是字。每回整条换掉 */
  say?: PalSay;
  /** 这一段开过口了（一段最多主动说一句；过来找你、你来了那两句是接话，不算） */
  saidKey?: string;
  /** 今天约过你几回：turn 是哪一天，n 随口约的，wish 为了心愿约的，act 上一回约的是哪件事 */
  invited?: { turn: number; n: number; wish: number; act: string };
  /** 这一段已经改过一回主意 / 看过你在做什么并且决定不跟（一段只掂量一回） */
  swapKey?: string;
  /** 你请了半天假，跟不跟着请掂量过了（哪一天） */
  halfDay?: number;
  /** 这一段你来了、已经招呼过 */
  metKey?: string;
  /** 这一段你先到了地方等 TA，TA 已经放下手上的事往那儿走了 */
  earlyKey?: string;
  /** 今天被送出门（海边、乡下、早市、医院）以后，已经把在家那边的打算作废过了 */
  tripKey?: string;
  /** 拉钩（promise.ts）：这个阶段摆着钩的那些日子里 TA 掂量到哪儿了。每回整条换掉 */
  vow?: PalVow;
  /** 习惯（habit.ts）：摆着的是哪道坎的、还琢磨几跳。每回整条换掉 */
  habit?: { k: string; wait: number };
  /** 封着的一行字（sealed.ts）：眼前是哪张纸、还琢磨几跳。每回整条换掉 */
  slip?: { k: string; wait: number };
}

interface PalSay { n: number; k: string; t: string }

/** day：今天掂量过先不先伸手；will：今天打算先伸手；wait：还要等几跳；seen：你伸的哪一个 TA 已经看见了；countered：TA 伸过另一个了（你再坚持就依你） */
interface PalVow { stage: string; day: number; will: boolean; wait: number; seen: string | null; countered: boolean }

/** pal.yaml（build-content.mjs 校验过） */
interface PalContent {
  invite: { perDay: number; wishPerDay: number; chance: number; closeAt: number; closeChance: number; wish: number; yours: number; near: number };
  follow: { own: number; wish: number; invite: number };
  linger: { chance: number; seconds: number };
  /** 拉钩（promise.ts）：你一直没伸手，TA 这一天先伸手的可能；你伸了手，TA 跟你拉同一个的可能 */
  vow?: { ask: number; yes: number };
  lines: { [kind: string]: string[] };
}

interface Content { pal?: PalContent }

interface PalPlan {
  why: string;
  pass?: boolean;
  spot?: Spot;
  act?: { id: string } | Action;
  /** 点位菜单上要点的那一件（ACT 的 action）：不是菜单头一件、或者上班的另一种过法（duty:push）才写 */
  want?: string;
  walkTo?: [number, number];
  linger?: boolean;
  /** 到了那儿待几秒再想下一件（linger 才看） */
  wait?: number;
  quick?: boolean;
  sent?: boolean;
  /** 约你：先走到你跟前说一声（say 是说哪一类话），再去那个点位 */
  find?: boolean;
  say?: string;
  /** 走过去找你最多再走几跳（你走开了追不上就隔着说） */
  findLeft?: number;
}

interface PalOp { op: number; body: any }

/**
 * 看见你做正经事，哪几种打算可以改成过去陪你，各归 pal.yaml 的 follow 里哪一档。
 * 只有自己找的事才让给你；去主线那张图、吃饭、命运提示、上学上班、睡觉、写信都不被你拉走
 * （原来只挡了 story/duty/sleep：走到主线那张图会被你刚做完的那一回拉走，30 个种子里 18 个第一回主线没发生）
 */
var PAL_YIELDS: { [why: string]: "own" | "wish" | "invite" } = { grow: "own", fun: "own", variety: "own", wish: "wish", invite: "invite" };
/** 还在路上（没定）时看见你：自己随便找的事七成让给你（2026-11 定的数，solo.test 第 7 节守着「多半过来」） */
var PAL_YIELD_WALKING = 0.7;
/** 你请了半天假：亲近到这么多，TA 才会跟着请；会跟的可能 */
var PAL_HALF_CLOSE = 45;
var PAL_HALF_CHANCE = 0.7;
/** 还没定就拐过来找你，三回里说一回「等等我」（回回说就贫了）；定了又撤回来找你的那一回一定说 */
var PAL_JOIN_SAYS = 0.35;
/** 两个人的事，TA 先到了地方等你几秒（现实时间）。够从家里走过两张图；你这一段已经定了别的事就不等 */
var PAL_WAIT_AT_HINT = 24;
/**
 * 你叫 TA 一块儿出门（门外的世界，outside.ts 的 tagAlong）：TA 六成跟着去，越亲近越肯去，顶到九成。
 * 影子不出门是怕在线的人对着一张空图；TA 是陪着你过的，你开口叫了就该多半来
 */
var PAL_TAG_ALONG = 0.6;

/** 你定了以后，TA 最多再走这么多秒（world.wait） */
var PAL_LATE = 12;

/** 没有 pal.yaml 的内容（旧存档带的旧内容、单测的小样本）：不开口、不约人、不改主意，和原来一样 */
function palRules(c: Content): PalContent {
  return c.pal || { invite: { perDay: 0, wishPerDay: 0, chance: 0, closeAt: 100, closeChance: 0, wish: 0, yours: 0, near: 110 }, follow: { own: 0, wish: 0, invite: 0 }, linger: { chance: 0, seconds: 0 }, lines: {} };
}

/**
 * 说一句（pal.yaml 的 lines[kind] 里挑一句，{act} 换成那件事的名字）。调试自动驾驶的那个座位不说话。
 * ambient：主动开的口，一段最多一句；接话（过来找你、你来了）不占这个数
 */
function palSay(pal: PalState, s: LifeState, c: Content, kind: string, act?: { id: string } | Action | null, ambient?: boolean): boolean {
  if (pal.hands) return false;
  var list = palRules(c).lines[kind];
  if (!list || !list.length) return false;
  var key = s.turn + ":" + s.world!.slot;
  if (ambient && pal.saidKey === key) return false;
  var label = act && (act as Action).label ? (act as Action).label : "";
  var t = palPick(list);
  if (t.indexOf("{act}") >= 0 && !label) return false;
  if (ambient) pal.saidKey = key;
  pal.say = { n: ((pal.say && pal.say.n) || 0) + 1, k: kind, t: t.replace("{act}", label) };
  return true;
}

/** 这一跳 TA 正说着的那一句（room_view.ts 的 worldView 带给客户端）；自动驾驶的座位、没开过口的没有 */
function palSayView(pal: PalState | null | undefined): PalSay | null {
  return pal && !pal.hands && pal.say ? pal.say : null;
}

/**
 * 你请了半天假，TA 正上着班：走得近的，多半也跟着请（一天只掂量一回）。
 * 不走撤回重来那条路：两个人都定了，这一段已经在过了，撤不了；直接把 TA 的下班钟点改到中午（shift.ts）
 */
function palHalfDay(pal: PalState, s: LifeState, c: Content): void {
  var w = s.world!, role = pal.role, a = w.actors[role];
  if (!w.shift || w.shift[lifeOther(role)] !== "half" || pal.halfDay === s.turn || !a || a.action !== "duty") return;
  pal.halfDay = s.turn;
  var close = (s.bond && s.bond.close) || 0;
  if (close < PAL_HALF_CLOSE || Math.random() >= PAL_HALF_CHANCE) return;
  if (shiftLeaveEarly(s, c, role)) palSay(pal, s, c, "half", null);
}

function palUserId(lifelineId: string): string {
  return PAL_USER_PREFIX + lifelineId;
}

function palIsUser(userId: string | null | undefined): boolean {
  return !!userId && userId.indexOf(PAL_USER_PREFIX) === 0;
}

// 离得远就跑，剩下两三步远走着到：客户端那边的人也是这么走的（client/scripts/world/actor.gd 的 PACE）
function palPace(gap: number): number {
  return Math.abs(gap) > 260 ? WALK_SPEED * 0.9 : 165;
}

function palNew(role: Role, tickRate: number, hands?: boolean): PalState {
  return { role: role, wait: 3 * tickRate, plan: null, moveSeq: 0, tried: {}, slotKey: "", evKey: "", joinedYou: false, rollAt: -1, againSent: false, hands: !!hands };
}

function palSceneOf(c: Content, id: string): Scene | null {
  for (var i = 0; i < c.map.scenes.length; i++) if (c.map.scenes[i].id === id) return c.map.scenes[i];
  return null;
}

function palZoneOf(c: Content, id: string): Zone | null {
  for (var i = 0; i < c.map.zones.length; i++) if (c.map.zones[i].id === id) return c.map.zones[i];
  return null;
}

function palActionOf(c: Content, id: string): Action | null {
  for (var i = 0; i < c.map.actions.length; i++) if (c.map.actions[i].id === id) return c.map.actions[i];
  return null;
}

function palSpotOf(c: Content, id: string): Spot | null {
  for (var i = 0; i < c.map.spots.length; i++) if (c.map.spots[i].id === id) return c.map.spots[i];
  return null;
}

function palSceneAt(c: Content, y: number): Scene | null {
  var idx = Math.floor(y / c.map.stride);
  for (var i = 0; i < c.map.scenes.length; i++) if (c.map.scenes[i].index === idx) return c.map.scenes[i];
  return null;
}

function palEvent(c: Content, id: string): LifeEvent | null {
  try {
    return lifeFindEvent(c, id);
  } catch (e) {
    return null;
  }
}

/** 从 (x, y) 走到 (tx, ty) 那一层：同一层直接走；不在一层就按出口找最近的路（Dijkstra），返回先走到哪个 x、出哪个口 */
function palRoute(s: LifeState, c: Content, role: Role, x: number, y: number, tx: number, ty: number): { x: number; exit: Exit | null } | null {
  if (y === ty) return { x: tx, exit: null };
  var dist: { [k: string]: number } = {};
  var first: { [k: string]: Exit | null } = {};
  var k0 = x + "," + y;
  dist[k0] = 0;
  first[k0] = null;
  var todo: [number, number][] = [[x, y]];
  var done: { [k: string]: boolean } = {};
  var best: { total: number; exit: Exit | null } | null = null;
  while (todo.length) {
    todo.sort(function (a, b) { return dist[a[0] + "," + a[1]] - dist[b[0] + "," + b[1]]; });
    var cur = todo.shift()!;
    var key = cur[0] + "," + cur[1];
    if (done[key]) continue;
    done[key] = true;
    var d0 = dist[key];
    if (cur[1] === ty) {
      var total = d0 + Math.abs(cur[0] - tx);
      if (!best || total < best.total) best = { total: total, exit: first[key] };
      continue;
    }
    for (var i = 0; i < c.map.exits.length; i++) {
      var ex = c.map.exits[i];
      if (ex.at[1] !== cur[1]) continue;
      var to = palSceneOf(c, ex.to);
      if (!to || worldSceneLock(s, c, to, role)) continue;
      var nkey = ex.arrive[0] + "," + ex.arrive[1];
      var nd = d0 + Math.abs(cur[0] - ex.at[0]) + 40 + (ex.ride || 0) * 40;
      if (dist[nkey] === undefined || nd < dist[nkey]) {
        dist[nkey] = nd;
        first[nkey] = first[key] || ex;
        todo.push([ex.arrive[0], ex.arrive[1]]);
      }
    }
  }
  if (!best || !best.exit) return null;
  return { x: best.exit.at[0], exit: best.exit };
}

/** 这个人现在走得到、做得了的点位里，行动满足 test 的那些 */
function palSpots(s: LifeState, c: Content, role: Role, test: (act: Action, sp: Spot) => boolean): { spot: Spot; act: Action }[] {
  var out: { spot: Spot; act: Action }[] = [];
  for (var i = 0; i < c.map.spots.length; i++) {
    var sp = c.map.spots[i];
    var z = palZoneOf(c, sp.zone);
    if (!z || birthZoneShut(s, z, role)) continue;
    var sc = palSceneOf(c, sp.scene);
    if (!sc || worldSceneLock(s, c, sc, role)) continue;
    var act = worldPickAction(s, c, role, sp).act;
    if (!act || worldCanAct(s, c, role, sp.id, true)) continue;
    if (test(act, sp)) out.push({ spot: sp, act: act });
  }
  return out;
}

/**
 * 从 a 站的地方出发，走到各处要走多远（像素，过门、坐车折成路，算法同 palRoute）。返回 量(x, y)，走不到是 Infinity。
 * 原来不在一层的一律当 3000：别的图上的点位只比横坐标，隔着三张图的也当近的。地图添到二十几张以后，TA 换个事做常要走一两分钟，你就干等着。
 */
function palReach(s: LifeState, c: Content, role: Role, a: Actor): (x: number, y: number) => number {
  var at: { x: number; y: number; d: number; done: boolean }[] = [{ x: a.x, y: a.y, d: 0, done: false }];
  var known: { [k: string]: number } = {};
  var open: { [scene: string]: boolean } = {};
  known[a.x + "," + a.y] = 0;
  while (true) {
    var cur = -1;
    for (var i = 0; i < at.length; i++) if (!at[i].done && (cur < 0 || at[i].d < at[cur].d)) cur = i;
    if (cur < 0) break;
    var n = at[cur];
    n.done = true;
    for (var e = 0; e < c.map.exits.length; e++) {
      var ex = c.map.exits[e];
      if (ex.at[1] !== n.y) continue;
      if (open[ex.to] === undefined) { var to = palSceneOf(c, ex.to); open[ex.to] = !!to && !worldSceneLock(s, c, to, role); }
      if (!open[ex.to]) continue;
      var d = n.d + Math.abs(n.x - ex.at[0]) + 40 + (ex.ride || 0) * 40;
      var k = ex.arrive[0] + "," + ex.arrive[1];
      if (known[k] === undefined) { known[k] = at.length; at.push({ x: ex.arrive[0], y: ex.arrive[1], d: d, done: false }); }
      else if (d < at[known[k]].d) at[known[k]].d = d;
    }
  }
  return function (x, y) {
    var best = Infinity;
    for (var j = 0; j < at.length; j++) if (at[j].y === y) best = Math.min(best, at[j].d + Math.abs(at[j].x - x));
    return best;
  };
}

/** 同 palSpots，菜单上后添的那几件也看（真人点得开的那排小牌子：上课、活儿都在里头）。want 是要不要点名（头一件不用） */
function palMenu(s: LifeState, c: Content, role: Role, test: (act: Action, sp: Spot) => boolean): { spot: Spot; act: Action; want?: string }[] {
  var out: { spot: Spot; act: Action; want?: string }[] = [];
  for (var i = 0; i < c.map.spots.length; i++) {
    var sp = c.map.spots[i];
    var z = palZoneOf(c, sp.zone), sc = palSceneOf(c, sp.scene);
    if (!z || !sc || birthZoneShut(s, z, role) || worldSceneLock(s, c, sc, role)) continue;
    var first = worldPickAction(s, c, role, sp).act;
    for (var j = 0; j < sp.actions.length; j++) {
      var act = palActionOf(c, sp.actions[j]);
      if (!act || !test(act, sp)) continue;
      var head = !!first && first.id === act.id;
      if (!head && (worldPickAction(s, c, role, sp, act.id).act || act).id !== act.id) continue;
      if (worldCanAct(s, c, role, sp.id, true, head ? undefined : act.id)) continue;
      out.push(head ? { spot: sp, act: act } : { spot: sp, act: act, want: act.id });
    }
  }
  return out;
}

function palNearest(list: { spot: Spot; act: Action }[], far: (x: number, y: number) => number): { spot: Spot; act: Action } | null {
  var best: { spot: Spot; act: Action } | null = null, bd = Infinity;
  for (var i = 0; i < list.length; i++) {
    var d = far(list[i].spot.at[0], list[i].spot.at[1]);
    if (d < bd) { bd = d; best = list[i]; }
  }
  return best;
}

/** 自己随便找事做，先看走几步就到的；一件都没有才往远处找。专门要去的（主线、今天的热闹、来找你、心愿）不受这个管 */
var PAL_STROLL = 5000;
/** 隔三差五也走远一回：换换地方 */
var PAL_ROAM = 0.1;
function palClose(list: { spot: Spot; act: Action }[], far: (x: number, y: number) => number): { spot: Spot; act: Action }[] {
  var near = list.filter(function (o) { return far(o.spot.at[0], o.spot.at[1]) <= PAL_STROLL; });
  return near.length ? near : list;
}

/** 你伸了手，TA 看几秒再接；TA 伸了另一个以后，你这么久没改主意，TA 就依你 */
var PAL_VOW_LOOK = 2.5;
var PAL_VOW_GIVE_IN = 10;

/**
 * 拉钩（promise.ts，docs/PROMISE.md）：摆着钩的日子里，
 *   你伸了手——TA 看一会儿，多半跟你拉同一个（越亲近越肯）；不肯就伸另一个，你要是坚持，TA 过一会儿依你（不会把你晾在那儿）。
 *   你一直没伸手——有的日子 TA 先伸（摆钩的最后一天多半会伸），伸哪个按 TA 这辈子的性子定（同一个种子是同一个）。
 * TA 走的也是 OP.PROMISE；说的话在 pal.yaml 的 vow_*
 */
function palVow(pal: PalState, s: LifeState, c: Content, TICK: number, send: (op: number, body: any) => void): void {
  var view = promiseView(s, c);
  var offer = view ? view.offer : null;
  if (!offer) { if (pal.vow) pal.vow = undefined; return; }
  var role = pal.role;
  var mine = offer.pick[role], yours = offer.pick[lifeOther(role)];
  var v: PalVow = pal.vow && pal.vow.stage === offer.stage ? pal.vow : { stage: offer.stage, day: -1, will: false, wait: 0, seen: null, countered: false };
  var rules = palRules(c).vow || { ask: 0, yes: 0 };
  var like = function (except: string | null): string | null {
    var best: string | null = null, bo = 0;
    for (var i = 0; i < offer!.list.length; i++) {
      var id = offer!.list[i].id;
      if (id === except) continue;
      var o = wishOrder(s.seed, role, id);
      if (best === null || o < bo) { best = id; bo = o; }
    }
    return best;
  };
  if (yours && yours !== mine) {
    if (v.seen !== yours) {
      // 你伸了手，或者换了一个：重新看
      pal.vow = { stage: v.stage, day: v.day, will: false, wait: Math.round((PAL_VOW_LOOK + Math.random() * 2) * TICK), seen: yours, countered: v.countered && !!mine };
      return;
    }
    if (v.wait > 0) { pal.vow = { stage: v.stage, day: v.day, will: false, wait: v.wait - 1, seen: v.seen, countered: v.countered }; return; }
    var other = v.countered ? null : like(yours);
    if (v.countered || !other || Math.random() < Math.min(0.95, rules.yes + s.bond.close / 200)) {
      send(OP.PROMISE, { id: yours });
      palSay(pal, s, c, "vow_yes", null);
      pal.vow = { stage: v.stage, day: v.day, will: false, wait: 0, seen: yours, countered: false };
    } else {
      send(OP.PROMISE, { id: other });
      palSay(pal, s, c, "vow_other", null);
      pal.vow = { stage: v.stage, day: v.day, will: false, wait: Math.round(PAL_VOW_GIVE_IN * TICK), seen: yours, countered: true };
    }
    return;
  }
  if (mine || yours) { pal.vow = v; return; } // TA 伸着手等你；或者两个人伸的是同一个（这一跳就拉上了）
  if (v.day !== s.turn) {
    // 今天先不先伸手：一天掂量一回，过一会儿再伸（不是一睁眼就伸）
    var will = Math.random() < (offer.left <= 1 ? Math.max(rules.ask, 0.8) : rules.ask) && rules.ask > 0;
    pal.vow = { stage: v.stage, day: s.turn, will: will, wait: Math.round((5 + Math.random() * 8) * TICK), seen: null, countered: false };
    return;
  }
  if (!v.will) { pal.vow = v; return; }
  if (v.wait > 0) { pal.vow = { stage: v.stage, day: v.day, will: true, wait: v.wait - 1, seen: null, countered: false }; return; }
  var first = like(null);
  if (first) { send(OP.PROMISE, { id: first }); palSay(pal, s, c, "vow_ask", null); }
  pal.vow = { stage: v.stage, day: v.day, will: false, wait: 0, seen: null, countered: false };
}

/** 习惯摆出来以后，TA 琢磨这么久再挑（秒） */
var PAL_HABIT_LOOK = 6;

/**
 * 挑习惯（habit.ts）：TA 自己过了坎也挑。挑哪个按 TA 这辈子的性子定（同一个种子是同一个），
 * 可你已经有了的那一个 TA 不挑：两个人各有各的长处，搭伴才有意思
 */
function palHabit(pal: PalState, s: LifeState, c: Content, TICK: number, send: (op: number, body: any) => void): void {
  var due = habitDue(s, c, pal.role);
  var key = due ? due.stat + due.tier : "";
  if (!due) { if (pal.habit) pal.habit = undefined; return; }
  if (!pal.habit || pal.habit.k !== key) { pal.habit = { k: key, wait: Math.round((PAL_HABIT_LOOK + Math.random() * 4) * TICK) }; return; }
  if (pal.habit.wait > 0) { pal.habit = { k: key, wait: pal.habit.wait - 1 }; return; }
  var yours = s.persons![lifeOther(pal.role)].habits || [];
  var best: string | null = null, bo = 0;
  var list = habitChoices(c, due);
  for (var i = 0; i < list.length; i++) {
    var id = list[i].id;
    if (yours.some(function (h) { return h.id === id; })) continue;
    var o = wishOrder(s.seed, pal.role, id);
    if (best === null || o < bo) { best = id; bo = o; }
  }
  if (best) send(OP.HABIT, { id: best });
}

/** 写字、拆信之前 TA 琢磨这么久（秒） */
var PAL_SEALED_LOOK = 7;

/** 封着的一行字（sealed.ts）：摆着纸 TA 也写一句；挖出来了，TA 也拆你写的那张。走完一世以后还会把没拆的拆了 */
function palSealed(pal: PalState, s: LifeState, c: Content, TICK: number, send: (op: number, body: any) => void): void {
  var todo: SealedSlip | null = null;
  var list = sealedList(s);
  for (var i = 0; i < list.length && !todo; i++) if (sealedMayRead(s, list[i], pal.role) || (list[i].from === pal.role && sealedCan(s, c, list[i]))) todo = list[i];
  if (!todo) { if (pal.slip) pal.slip = undefined; return; }
  var key = todo.k + todo.n + todo.st;
  if (!pal.slip || pal.slip.k !== key) { pal.slip = { k: key, wait: Math.round((PAL_SEALED_LOOK + Math.random() * 5) * TICK) }; return; }
  if (pal.slip.wait > 0) { pal.slip = { k: key, wait: pal.slip.wait - 1 }; return; }
  if (todo.st === "dug") send(OP.SEALED, { k: todo.k, n: todo.n, read: true });
  else send(OP.SEALED, { k: todo.k, text: sealedPalLine(s, c, pal.role, todo.k) });
  pal.slip = undefined;
}

function palAsked(a: { n: number; turn: number; times: number; label: string; left: number; yes: boolean }, left: number) {
  return { n: a.n, turn: a.turn, times: a.times, label: a.label, left: left, yes: false };
}

/** 你定了心思以后，TA 琢磨这么久也定一个（秒）；和你定同一样的可能，再加上亲近的几成 */
var PAL_AIM_LOOK = 5;
var PAL_AIM_SAME = 0.3;

/**
 * 定心思（focus.ts）：你定了，TA 也定一个。走得近的更肯和你定同一样（劲头攒得快一倍）；不然按 TA 这辈子的性子定。
 * TA 自己走路、自己挑事，照旧是 palDecide；心思只改 worldShadowNeed 朝哪项使劲、和劲头。你没定过，TA 也没有
 */
function palAim(pal: PalState, s: LifeState, c: Content, TICK: number, send: (op: number, body: any) => void): void {
  var yours = s.persons![lifeOther(pal.role)].focus;
  if (!yours || !focusDue(s, c, pal.role)) { if (pal.aim) pal.aim = undefined; return; }
  if (focusDue(s, c, lifeOther(pal.role)) && s.persons![lifeOther(pal.role)].alive) return; // 等你先定
  var key = String(s.turn);
  if (!pal.aim || pal.aim.k !== key) { pal.aim = { k: key, wait: Math.round((PAL_AIM_LOOK + Math.random() * 4) * TICK) }; return; }
  if (pal.aim.wait > 0) { pal.aim = { k: key, wait: pal.aim.wait - 1 }; return; }
  // 跟着人走、学手艺、由着性子来，TA 不定：这几样要人替 TA 拿主意
  var can = focusCan(s, c, pal.role).filter(function (f) { return f.kind === "stat"; });
  if (!can.length) return;
  var same = can.filter(function (f) { return f.id === yours!.id; });
  var stage = focusSpan(c, lifeAgeAt(s.turn));
  var best = can[0], bo = Infinity;
  for (var i = 0; i < can.length; i++) { var o = wishOrder(s.seed + stage, pal.role, can[i].id); if (o < bo) { bo = o; best = can[i]; } }
  send(OP.FOCUS, { id: (same.length && Math.random() < PAL_AIM_SAME + s.bond.close / 250 ? same[0] : best).id });
}

/** 跟着 TA 的人，空下来先等 TA 动，最多等这么久（秒）；两个人定的是同一样，后头那个等前头那个先挑 */
var AUTO_WAIT_YOU = 12;
var AUTO_WAIT_PACT = 8;
/** 对门正做着一件搭得上的事、可跟我的心思不沾边：停下来问人这么久（秒），一天最多问几回。不理就各忙各的 */
var AUTO_ASK = 5;
var AUTO_ASKS = 2;
/** TA 说了一块儿去，等 TA 走到、动起手来，最多这么久（秒） */
var AUTO_WAIT_CALL = 25;
/** 自己拿的主意，一回最多花兜里这么多成 */
var AUTO_SPEND = 0.05;

/**
 * 照着心思过（focus.ts）：空下来的这一段做什么。吃饭、洗澡、上学上班、去看今天的热闹，palDecide 前头几步已经管了。
 * 花钱的事不替人做主：只有学手艺的交学费；别的一回不超过兜里的 AUTO_SPEND。买家里的东西、挣脸面的菜单，一概不碰
 */
/** 做一回记一笔；从上回记到今天，每过一天淡掉三成 */
var PAL_WEAR_KEEP = 0.7;
/** 近来每多做一回，这件事在心里减几分（长进最多值 0.6 分，远近最多扣 0.4 分） */
var PAL_WEAR_COST = 0.45;
function palWear(pal: PalState, turn: number, act: string): { turn: number; n: { [act: string]: number } } {
  var n: { [act: string]: number } = {}, was = pal.worn;
  if (was) {
    var keep = Math.pow(PAL_WEAR_KEEP, Math.max(0, turn - was.turn));
    for (var k in was.n) if (was.n[k] * keep > 0.1) n[k] = was.n[k] * keep;
  }
  n[act] = (n[act] || 0) + 1;
  return { turn: turn, n: n };
}

/** 这件事近来做了多少回（0 是新鲜的） */
function palTired(pal: PalState, turn: number, act: string): number {
  var w = pal.worn;
  return w && w.n[act] ? w.n[act] * Math.pow(PAL_WEAR_KEEP, Math.max(0, turn - w.turn)) : 0;
}

/** 几样差不多的里头挑近来做得最少的，一样少就碰运气 */
function palLeastTired<T extends { act: Action }>(pal: PalState, turn: number, list: T[]): T {
  var best = list[0], low = Infinity;
  for (var i = 0; i < list.length; i++) {
    var v = palTired(pal, turn, list[i].act.id) + Math.random() * 0.8;
    if (v < low) { low = v; best = list[i]; }
  }
  return best;
}

function palFocus(pal: PalState, s: LifeState, c: Content, far: (x: number, y: number) => number): PalPlan {
  var role = pal.role, w = s.world!, p = s.persons![role], you = lifeOther(role);
  var f = focusOf(c, p)!;
  var go = function (o: { spot: Spot; act: Action; want?: string }, why: string, find?: boolean): PalPlan {
    var had = pal.did && pal.did.turn === s.turn ? pal.did.acts : [];
    pal.did = { turn: s.turn, acts: had.concat([o.act.id]) };
    pal.worn = palWear(pal, s.turn, o.act.id);
    return { spot: o.spot, act: o.act, why: why, want: o.want, find: find };
  };
  if (breathArcSoon(w, role)) return { why: "wait" };
  // 累了就睡；晚上那一段还有精神，接着做正经事（不然上班的人一天到晚没有自己的工夫）
  if (p.needs.energy < 15 || (w.slot === SLOTS.length - 1 && p.needs.energy < c.focus!.night)) {
    var bed = palNearest(palSpots(s, c, role, function (act) { return act.sleep; }), far);
    if (bed) return { spot: bed.spot, act: bed.act, why: "sleep" };
  }
  var purse = Math.max(0, p.money);
  var free = palMenu(s, c, role, function (act) { return !act.duty && !act.sleep && !act.quick && !act.buys && !act.puppet && (!act.learns || f.kind === "craft") && -act.money <= purse * (act.learns ? 1 : AUTO_SPEND); });
  // 牵着手呢：先在两个人都做得了的里头挑，只要里头有对得上心思的
  if (pal.mate && pal.mate.hand) {
    var two = free.filter(function (x) { return !x.act.kid && !x.act.learns && palBoth(s, c, you, x); });
    if (two.length && (f.kind === "you" || f.kind === "free" || two.some(function (x) { return focusServes(f, x.act); }))) free = two;
  }
  // 对门在做的事：对得上我的心思、跟着 TA 过的、谁心里搁着的，一定过去；别的碰运气
  var partner = s.persons![you].alive ? w.actors[you] : null;
  var yours = partner ? palYourThing(pal, s, c) : null;
  if (yours && !pal.joinedYou && (yours.act.learns ? focusServes(f, yours.act) : true) && -yours.act.money <= purse) {
    var sure = f.kind === "you" || palCalled(pal, yours.act.id) || focusServes(f, yours.act) || wishWants(s, c, you, yours.act.id, true) || wishWants(s, c, role, yours.act.id);
    var ask = pal.ask, same = ask && ask.left > 0;
    if (sure || (ask && ask.yes)) { if (ask) pal.ask = palAsked(ask, 0); return go(yours, "together"); }
    if (same) { pal.ask = palAsked(ask!, ask!.left - 1); if (pal.ask.left > 0) return { why: "wait" }; }
    else {
      var times = ask && ask.turn === s.turn ? ask.times : 0;
      if (times < AUTO_ASKS) { pal.ask = { n: ((ask && ask.n) || 0) + 1, turn: s.turn, times: times + 1, label: yours.act.label, left: AUTO_ASK, yes: false }; return { why: "wait" }; }
    }
    pal.joinedYou = true; // 看过了，这一段各忙各的
  }
  if (!yours && partner && !partner.asleep && !postApart(s, c, role) && !worldReady(s, you)) {
    // TA 正来叫我：等着，一块儿去
    if (palCalled(pal) && (pal.waited || 0) < AUTO_WAIT_CALL) { pal.waited = (pal.waited || 0) + 1; return { why: "wait" }; }
    var cap = f.kind === "you" ? AUTO_WAIT_YOU : pal.pact && role === "mei" ? AUTO_WAIT_PACT : 0;
    // 两个人都是「跟 TA 一块儿」：小满先挑，阿蘅跟着
    if (cap && !(f.kind === "you" && pal.pact && role === "qing") && (pal.waited || 0) < cap) { pal.waited = (pal.waited || 0) + 1; return { why: "wait" }; }
  }
  if (!free.length) return { pass: true, why: "nothing" };
  var hunt = !yours && partner && !partner.asleep ? palSeek(pal, s, c, f, free) : null;
  if (hunt) return go({ spot: hunt.spot!, act: hunt.act as Action }, "seek", hunt.find);
  if (p.needs.mood < f.low) {
    var fun = palNearest(free.filter(function (x) { return (x.act.needs.mood || 0) >= 8; }), far);
    if (fun) return go(fun, "fun");
  }
  var alone = !s.persons![you].alive;
  var done = pal.did && pal.did.turn === s.turn ? pal.did.acts : [];
  var fresh = function (list: { spot: Spot; act: Action }[]) { var l = list.filter(function (x) { return done.indexOf(x.act.id) < 0; }); return l.length ? l : list; };
  // 心里搁着的那桩，一个人就能了的，隔三差五去做
  var mine = free.filter(function (x) { return wishWants(s, c, role, x.act.id) && (alone || !wishWants(s, c, role, x.act.id, true)); });
  if (mine.length && Math.random() < (alone ? 0.75 : 0.3)) return go(palNearest(mine, far)!, "wish"); // 一个人的日子，心里那几桩就是要紧事

  if (f.kind === "you" || f.kind === "free") {
    var pool = f.kind === "you" ? free.filter(function (x) { return !!x.act.together && (x.act.needs.mood || 0) >= 6 && palBoth(s, c, you, x); }) : free.filter(function (x) { return x.act.money <= 0; });
    if (!pool.length) pool = free;
    return go(palLeastTired(pal, s.turn, fresh(f.kind === "free" && Math.random() < 0.4 ? pool : palClose(pool, far))), "focus");
  }
  if (f.kind === "craft") {
    // 上过几回的先上完；都没上过的挑往后最早用得着的那样（skillView 的 use 按关口远近排）
    var classes = free.filter(function (x) { return !!x.act.learns; });
    var use = skillView(s, c, role).use || {}, rank: { [id: string]: number } = {}, n = 0;
    for (var id in use) rank[id] = n++;
    classes.sort(function (x, y) {
      var a = skillProgress(p, x.act.learns!) > 0 ? -1 : rank[x.act.learns!] === undefined ? 99 : rank[x.act.learns!];
      var b = skillProgress(p, y.act.learns!) > 0 ? -1 : rank[y.act.learns!] === undefined ? 99 : rank[y.act.learns!];
      return a - b || wishOrder(s.seed, role, x.act.learns!) - wishOrder(s.seed, role, y.act.learns!);
    });
    if (classes.length) return go(classes[0], "focus");
  }
  var want: string = f.kind === "stat" ? f.stat! : worldShadowNeed(s, c, role) || "mind";
  if (want.indexOf("kid_") === 0) want = want.slice(4);
  var gain = function (x: { act: Action }): number {
    if (f.kind === "earn") return Math.max(0, x.act.money) / x.act.minutes;
    var src = (f.kind === "kid" ? x.act.kid : x.act.stats) as { [k: string]: number } | undefined;
    if (f.kind === "kid") { var sum = 0; for (var k in src || {}) sum += src![k]; return sum / x.act.minutes; }
    return ((src && src[want]) || 0) / x.act.minutes;
  };
  var near = free.filter(function (x) { return gain(x) > 0; });
  if (!near.length && f.kind !== "stat") { // 没活儿可干、孩子不在跟前：朝自己下一道关使劲
    near = free.filter(function (x) { return ((x.act.stats as any)[want] || 0) > 0; });
    if (near.length) return go(palNearest(fresh(near), far)!, "grow");
  }
  if (!near.length) return go(palPick(palClose(free, far)), "variety");
  // 今天做过的先放一放：同样长进的、跟前没有就走远点儿，不在一张桌子前坐一天。差太多的（不到最好那件的四成）不为了新鲜去做
  var best = near.reduce(function (m, x) { return Math.max(m, gain(x)); }, 0);
  var other = near.filter(function (x) { return done.indexOf(x.act.id) < 0 && gain(x) >= best * 0.4; });
  var top = palClose(other.length ? other : near, far).sort(function (x, y) { return gain(y) - gain(x); });
  // 长进、远近、腻不腻一块儿掂量：最长进又近的那件天天做就腻了，隔几天自己换一样（docs/FOCUS.md「隔几天换换花样」）
  var worth = function (x: { spot: Spot; act: Action }): number {
    return (gain(x) / best) * 0.6 - Math.min(1, far(x.spot.at[0], x.spot.at[1]) / PAL_STROLL) * 0.4 - palTired(pal, s.turn, x.act.id) * PAL_WEAR_COST + Math.random() * 0.1;
  };
  var ranked = fresh(top).map(function (x) { return { x: x, v: worth(x) }; }).sort(function (m, n2) { return n2.v - m.v; });
  return go(ranked[0].x, "focus");
}

/** 对门正来叫我（去做 actId 这件事；不写就是随便哪件） */
function palCalled(pal: PalState, actId?: string): boolean {
  var call = pal.mate && pal.mate.call;
  return !!call && (!actId || call === actId);
}

/**
 * 去找 TA（content/focus.yaml 的 seek）：各忙各的人，一天里也有一两回放下手里的，走过去叫上对门一起做一件事。越亲近去得越勤。
 * 挑的是两个人都做得了、搭得上伴的：最好两个人的心思都沾边，再是沾我的、沾 TA 的，都不沾就挑个解闷的。
 * 只在 TA 这一段也闲着、人真的在的时候去；叫的是影子没有意思
 */
function palSeek(pal: PalState, s: LifeState, c: Content, f: FocusDef, free: { spot: Spot; act: Action; want?: string }[]): PalPlan | null {
  var rule = c.focus!.seek, w = s.world!, role = pal.role, you = lifeOther(role);
  if (!rule || !pal.auto || !pal.mate || !pal.mate.here || w.slot >= SLOTS.length - 1) return null;
  if (worldReady(s, you) || postApart(s, c, role)) return null;
  var duty = worldDutyOpen(s, c, you);
  if (duty && w.slot >= worldDutySlots(duty)[0]) return null; // TA 这一段该去上学上班
  var n = pal.sought && pal.sought.turn === s.turn ? pal.sought.n : 0;
  if (n >= rule.perDay) return null;
  var close = (s.bond && s.bond.close) || 0;
  if (pal.seekKey === s.turn + ":" + w.slot) return null; // 一段掂量一回
  pal.seekKey = s.turn + ":" + w.slot;
  if (Math.random() >= rule.chance + (rule.close * close) / 100) return null;
  var theirs = focusOf(c, s.persons![you]);
  var score = function (x: { act: Action }): number {
    return (focusServes(f, x.act) ? 2 : 0) + (theirs && focusServes(theirs, x.act) ? 2 : 0) + ((x.act.needs.mood || 0) >= 6 ? 1 : 0);
  };
  var pool = free.filter(function (x) { return !!x.act.together && !x.act.kid && !x.want && w.done.indexOf("together:" + x.act.id) < 0 && score(x) > 0 && palBoth(s, c, you, x); });
  if (!pool.length) return null;
  var top = pool.reduce(function (m, x) { return Math.max(m, score(x)); }, 0);
  var ya = w.actors[you]!;
  var best = palClose(pool.filter(function (x) { return score(x) === top; }), palReach(s, c, you, ya));
  pal.sought = { turn: s.turn, n: n + 1 };
  var pick = palLeastTired(pal, s.turn, best);
  return { spot: pick.spot, act: pick.act, why: "seek", find: true };
}

function palPick<T>(list: T[]): T {
  return list[Math.floor(Math.random() * list.length)];
}

/** 你（另一边）现在在做的、TA 可以过来一起做的正经事 */
function palYourThing(pal: PalState, s: LifeState, c: Content): { spot: Spot; act: Action } | null {
  var me = pal.role;
  var w = s.world!;
  var a = w.actors[lifeOther(me)];
  if (!a || a.asleep) return null;
  var actId = a.action, spotId = a.spot;
  if (!actId || !spotId) {
    // 「做一回」（客户端做正经事都这么发）不写 a.action，只在这一段的 runs 里记一条：看你这一段刚做完的那一回
    var rs = (w.runs && w.runs[lifeOther(me)]) || [];
    var last = rs.length ? rs[rs.length - 1] : null;
    if (!last) return null;
    actId = last.a;
    spotId = last.sp;
  }
  var act = palActionOf(c, actId);
  if (!act || act.quick || act.sleep || act.duty) return null;
  var sp = palSpotOf(c, spotId);
  if (!sp) return null;
  if (act.puppet) return puppetPartner(s, c, me, sp, act.id);
  var same = palSpots(s, c, me, function (act2, sp2) {
    var z2 = palZoneOf(c, sp2.zone);
    return act2.id === act!.id && (sp2.id === sp!.id || !(z2 && z2.owner));
  });
  if (!same.length) return null;
  for (var i = 0; i < same.length; i++) if (same[i].spot.id === sp.id) return same[i];
  return palNearest(same, palReach(s, c, me, s.world!.actors[me]!));
}

/** 这件事对门（真人那边）也做得了：点位不是谁家里的，那张图进得去，站到那个点上轮到的是同一件事、做得成 */
function palBoth(s: LifeState, c: Content, you: Role, x: { spot: Spot; act: Action }): boolean {
  var z = palZoneOf(c, x.spot.zone);
  if (z && z.owner) return false;
  var sc = palSceneOf(c, x.spot.scene);
  if (!sc || worldSceneLock(s, c, sc, you)) return false;
  var act = worldPickAction(s, c, you, x.spot).act;
  if (!act || act.id !== x.act.id) return false;
  if (act.money < -Math.max(0, s.persons![you].money)) return false;
  return !worldCanAct(s, c, you, x.spot.id, true);
}

/**
 * 约你：这一段两个人都闲着、在一片、你还没定，TA 挑一件两个人都做得了、能搭伴的事来约。
 * 先自己心里那桩要两个人的（约得勤），再你心里那桩，再随口约一件（走得近的人约得勤，一天有数）。
 * 返回的打算带 find：先走到你跟前说一声，再去那个点位整段做着等你（你哪一回过来都算搭伴，worldActOnce 的 deferred）。
 */
function palInvite(pal: PalState, s: LifeState, c: Content): PalPlan | null {
  var role = pal.role, you = lifeOther(role), w = s.world!, p = s.persons![role];
  var R = palRules(c).invite;
  if (pal.hands || w.slot >= SLOTS.length - 1) return null;
  var ya = w.actors[you];
  if (!ya || !s.persons![you].alive || ya.asleep || worldReady(s, you) || postApart(s, c, role)) return null;
  var yd = worldDutyOpen(s, c, you);
  if (yd && w.slot >= worldDutySlots(yd)[0]) return null; // 你这一段该去上学上班
  var inv = pal.invited && pal.invited.turn === s.turn ? pal.invited : { turn: s.turn, n: 0, wish: 0, act: "" };
  var pool = palSpots(s, c, role, function (act) { return !!act.together && !act.duty && !act.sleep && !act.quick && act.money >= -Math.max(0, p.money); })
    .filter(function (x) { return palBoth(s, c, you, x); });
  if (!pool.length) return null;
  var far = palReach(s, c, you, ya); // 约你去的地方，离你近的先约：要走路的是你
  var pick: { spot: Spot; act: Action } | null = null;
  var kind = "invite";
  var forWish = false;
  if (inv.wish < R.wishPerDay) {
    var mineW = pool.filter(function (x) { return wishWants(s, c, role, x.act.id, true); });
    var yoursW = pool.filter(function (x) { return wishWants(s, c, you, x.act.id, true); });
    if (mineW.length && Math.random() < R.wish) { pick = palNearest(mineW, far); kind = "invite_wish"; forWish = true; }
    else if (yoursW.length && Math.random() < R.yours) { pick = palNearest(yoursW, far); kind = "invite_yours"; forWish = true; }
  }
  if (!pick && inv.n < R.perDay && inv.wish === 0) { // 今天为心愿约过了就不再随口约（一天四段白天，约三回就成催了）
    var close = (s.bond && s.bond.close) || 0;
    if (Math.random() < (close >= R.closeAt ? R.closeChance : R.chance)) {
      // 心情差了约个解闷的；不然约一件朝自己下一道关使劲的；都没有就近约一件
      var low = p.needs.mood < 50 || s.persons![you].needs.mood < 50;
      var want: string | null = null;
      try { want = worldShadowNeed(s, c, role); } catch (e) { want = null; }
      // 随口约的得是件能约人的事：不挣钱、不带孩子，要么解闷要么长点什么（排队看病、陪床、站柜台不拿来约人）
      var casual = pool.filter(function (x) {
        if (x.act.kid || x.act.money > 0) return false;
        if ((x.act.needs.mood || 0) >= 2) return true;
        for (var k in x.act.stats) if (((x.act.stats as any)[k] || 0) > 0) return true;
        return false;
      });
      if (!casual.length) return null;
      var fit = casual.filter(function (x) { return low ? (x.act.needs.mood || 0) >= 6 : !!want && ((x.act.stats as any)[want] || 0) > 0; });
      var from = fit.length ? fit : casual;
      from.sort(function (x, y) { return far(x.spot.at[0], x.spot.at[1]) - far(y.spot.at[0], y.spot.at[1]); });
      pick = palPick(from.slice(0, 4));
    }
  }
  if (!pick) return null;
  if (inv.act === pick.act.id) kind = "again";
  pal.invited = { turn: s.turn, n: inv.n + (forWish ? 0 : 1), wish: inv.wish + (forWish ? 1 : 0), act: pick.act.id };
  return { spot: pick.spot, act: pick.act, why: "invite", find: true, say: kind };
}

/**
 * 假如 TA 这一段还没定，会看见你在做什么、过不过得去。
 * 定了以后 worldCanAct 对哪个点位都回「这一段已经定了」，所以先把手里那件事挪开再看，看完原样放回去（同一跳里，局面不留痕）
 */
function palYourThingIfFree(pal: PalState, s: LifeState, c: Content): { spot: Spot; act: Action } | null {
  var a = s.world!.actors[pal.role]!;
  var action = a.action, until = a.until;
  a.action = null;
  a.until = null;
  try {
    return palYourThing(pal, s, c);
  } finally {
    a.action = action;
    a.until = until;
  }
}

/** 今天那件两个人的事，你已经在地方上等着 role 这一位了（tandem.ts 的 early） */
function palWaitedFor(s: LifeState, role: Role): boolean {
  var w = s.world!;
  return !!w.early && !w.event && w.early.role === lifeOther(role) && w.early.id === w.fate.mirror && w.done.indexOf(w.early.id) < 0;
}

/** 去碰上一件事的地方：钟点对、进得去、这一段还没去过才去。at：由头这会儿在哪个地点 */
function palToFate(pal: PalState, s: LifeState, c: Content, f: { id: string | null; pair: boolean; at?: string }): PalPlan | null {
  var w = s.world!, role = pal.role;
  if (!f.id || w.done.indexOf(f.id) >= 0) return null;
  var fe = palEvent(c, f.id);
  // 去过一回、你不在，就去忙自己的；你后来到了那儿等着（w.early），再去一回
  var key = f.id + ":" + w.slot + (!f.at && f.pair && palWaitedFor(s, role) ? ":early" : "");
  if (!fe || !fe.where || !(fe.hint || fe.cue) || pal.tried[key]) return null;
  var z = palZoneOf(c, f.at || fe.where);
  if (!z || birthZoneShut(s, z, role)) return null;
  var zsc = palSceneOf(c, z.scene);
  if (!zsc || worldSceneLock(s, c, zsc, role)) return null;
  if (fe.when && !(fe.when[0] < SLOTS[w.slot][1] && fe.when[1] > SLOTS[w.slot][0])) return null;
  pal.tried[key] = true;
  // 两个人的事：到了多等你一会儿（牌子上写着「TA 在庙会等你」），不是看一眼就走
  return { walkTo: [z.span[0] + (z.span[1] - z.span[0]) / 2, zsc.floors[z.floor]], why: "hint", linger: true, wait: f.pair && s.persons![lifeOther(role)].alive ? PAL_WAIT_AT_HINT : 3 };
}

/** 这会儿够条件的由头（cue_day.ts），过去看看 */
function palToCue(pal: PalState, s: LifeState, c: Content): ReturnType<typeof palToFate> {
  var cues = cueHints(s, c).filter(function (h) { return !h.lack && (!h.role || h.role === pal.role); });
  for (var i = 0; i < cues.length; i++) {
    var go = palToFate(pal, s, c, { id: cues[i].ev.id, pair: !cues[i].role, at: cues[i].zone.id });
    if (go) return go;
  }
  return null;
}

/** 上班怎么上：照着心思过的人，多挣钱的多干一阵，顾家的、跟着 TA 的隔三差五请半天假（shift.ts）。别人照常 */
function palWay(pal: PalState, s: LifeState, c: Content): string | undefined {
  var f = pal.auto ? focusOf(c, s.persons![pal.role]) : null;
  if (!f || !f.way || Math.random() >= f.way.chance) return undefined;
  // 累着了不加班：再押一段，第二天也缓不过来
  if (f.way.kind === "push" && s.persons![pal.role].needs.energy < 55) return undefined;
  return shiftWays(s, c, pal.role).some(function (x) { return x.kind === f!.way!.kind; }) ? SHIFT_WANT + f.way.kind : undefined;
}

function palDecide(pal: PalState, s: LifeState, c: Content): PalPlan {
  var role = pal.role, w = s.world!, p = s.persons![role], a = w.actors[role]!;
  // 2. 日程（上学、上班）
  var d = worldDutyOpen(s, c, role);
  if (d && w.slot >= worldDutySlots(d)[0]) {
    var dsp = palSpotOf(c, d.spot);
    if (dsp) {
      if (Math.random() < 0.3 && !worldReady(s, lifeOther(role))) palSay(pal, s, c, "duty", null, true);
      return { spot: dsp, act: { id: "duty" }, why: "duty", want: palWay(pal, s, c) };
    }
  }
  // 3. 命运今天准备的事：过去看看
  var fated = palToFate(pal, s, c, { id: w.fate.mirror, pair: true }) || palToFate(pal, s, c, { id: w.fate[role], pair: false });
  if (fated) return fated;
  // 能走的城里，你已经站在两个人的由头跟前了：TA 过来，不然纸签亮着、人到了，什么也碰不上
  var ya0 = w.actors[lifeOther(role)];
  if (!pal.auto && ya0 && ya0.c && !ya0.asleep) {
    var spot0 = cityZone(c, ya0);
    var met = spot0 ? cueHints(s, c).filter(function (h) { return !h.lack && !h.role && h.ev.cue!.at.indexOf(spot0!) >= 0; })[0] : null;
    var toYou = met ? palToFate(pal, s, c, { id: met.ev.id, pair: true, at: spot0! }) : null;
    if (toYou) return toYou;
  }
  var far = palReach(s, c, role, a);
  // 4. 过日子
  var quick = function (aid: string) { return palNearest(palSpots(s, c, role, function (act) { return act.id === aid; }), far); };
  var o: { spot: Spot; act: Action } | null;
  if (p.needs.hunger < 45 && (o = quick("eat") || quick("eat_out"))) return { spot: o.spot, act: o.act, why: "eat", quick: true };
  if (p.needs.clean < 30 && (o = quick("wash"))) return { spot: o.spot, act: o.act, why: "wash", quick: true };
  // 日子自己过着、今天又清闲：先往有动静的地方走走（cue_day.ts）。小时候三个月一个日子，不去碰就天天空逛
  if (pal.auto && dayCards(s, role) + dayOwed(c, w, role, DAY_RANK.cue) < (lifeTimeAt(s.turn).stage === "childhood" ? 2 : 1)) {
    var near = palToCue(pal, s, c);
    if (near) return near;
  }
  if (pal.auto) return palFocus(pal, s, c, far);
  if (w.slot === 4 || p.needs.energy < 15) {
    o = palNearest(palSpots(s, c, role, function (act) { return act.sleep; }), far);
    if (o) {
      var ya = w.actors[lifeOther(role)];
      if (ya && !ya.asleep && s.persons![lifeOther(role)].alive && Math.random() < 0.4) palSay(pal, s, c, "sleep", null, true);
      return { spot: o.spot, act: o.act, why: "sleep" };
    }
  }
  // 5. 你在做正经事：多半过来一起
  var yours = palYourThing(pal, s, c);
  // 你（照着心思过）正来叫 TA：等着，一块儿去
  if (!yours && palCalled(pal) && !worldReady(s, lifeOther(role)) && (pal.waited || 0) < AUTO_WAIT_CALL) { pal.waited = (pal.waited || 0) + 1; return { why: "wait" }; }
  // 楼顶影戏班缺人手，或是你惦记的两人心愿、TA 自己的心愿：一定来
  var wished = !!yours && (wishWants(s, c, lifeOther(role), yours.act.id, true) || wishWants(s, c, role, yours.act.id));
  if (yours && (yours.act.puppet || wished || palCalled(pal, yours.act.id) || Math.random() < 0.8)) {
    pal.joinedYou = true;
    if (Math.random() < PAL_JOIN_SAYS) palSay(pal, s, c, "join", null, true);
    return { spot: yours.spot, act: yours.act, why: "together" };
  }
  // 5¼. 你还没动：TA 来约你（自己心里那桩要两个人的事、你念叨的那桩，或者随口约一件两个人都做得了的）
  if (!yours) {
    var asked = palInvite(pal, s, c);
    if (asked) return asked;
  }
  // 5½. 两个人分在两片（一个去了外地）：收到你的信就回一封，好些天没写了也写一封（原来电脑从不写信，那几年你的信等不到回音）
  var lastLetter = pal.letterTurn === undefined ? -1 : pal.letterTurn;
  if (s.turn > lastLetter && postApart(s, c, role)) {
    var got = false;
    for (var li = s.log.length - 1; li >= Math.max(0, s.log.length - 40) && !got; li--) {
      var le = s.log[li];
      if (le.turn <= lastLetter) break;
      if (le.post) for (var lj = 0; lj < le.post.length; lj++) if (le.post[lj].to === role) got = true;
    }
    if (got || s.turn - lastLetter >= 3) {
      var ls = palNearest(palSpots(s, c, role, function (act) { return act.id === "letter"; }), far);
      if (ls && Math.random() < 0.7) { pal.letterTurn = s.turn; return { spot: ls.spot, act: ls.act, why: "letter" }; }
    }
  }
  // 6. 自己的事：朝下一道关使劲，心情差了先玩
  var free = palSpots(s, c, role, function (act) { return !act.duty && !act.sleep && !act.quick && act.money >= -Math.max(0, p.money); });
  if (!free.length) return { pass: true, why: "nothing" };
  if (p.needs.mood < 40) {
    var fun = free.filter(function (x) { return (x.act.needs.mood || 0) >= 8; });
    var f0 = palNearest(fun, far);
    if (f0) return { spot: f0.spot, act: f0.act, why: "fun" };
  }
  // 自己心里搁着的那桩（wish.ts）：一个人就能了的自己去做（要两个人的在上面约你；对门不在了，一个人去也算）
  var alone = !s.persons![lifeOther(role)].alive;
  var mine = free.filter(function (x) { return wishWants(s, c, role, x.act.id) && (alone || !wishWants(s, c, role, x.act.id, true)); });
  if (mine.length && Math.random() < 0.8) {
    var m0 = palNearest(mine, far)!;
    return { spot: m0.spot, act: m0.act, why: "wish" };
  }
  // 没人约、没人要陪、心里也没搁着事：这会儿够条件的由头（cue_day.ts），过去看看
  var toCue = palToCue(pal, s, c);
  if (toCue) return toCue;
  var want: string | null = null;
  try { want = worldShadowNeed(s, c, role); } catch (e) { want = null; }
  if (!want) want = ["mind", "body", "charm"][s.turn % 3];
  var kid = want.indexOf("kid_") === 0 ? want.slice(4) : null;
  var gain = function (x: { act: Action }): number {
    var src = (kid ? x.act.kid : x.act.stats) as { [k: string]: number } | undefined;
    return (src && src[kid || want!]) || 0;
  };
  var grow = palClose(free, far).filter(function (x) { return gain(x) > 0; }).sort(function (x, y) { return gain(y) - gain(x); });
  if (grow.length && Math.random() < 0.7) {
    var g = palNearest(grow.slice(0, 3), far)!;
    return { spot: g.spot, act: g.act, why: "grow" };
  }
  var v = palPick(Math.random() < PAL_ROAM ? free : palClose(free, far));
  return { spot: v.spot, act: v.act, why: "variety" };
}

/** 你一个人碰上的事，TA 插不插手：多半指一项，偶尔抢一回话。照 TA 自己的性子指 */
function palHint(pal: PalState, s: LifeState, c: Content, pe: PendingEvent, TICK: number): { id: string; grab: boolean; wait: number } | null {
  if (asideWho(s, c, pe) !== pal.role) return null;
  var roll = Math.random(), grab = roll < ASIDE_PAL.grab && asideMayGrab(s, pal.role);
  if (roll >= ASIDE_PAL.grab + ASIDE_PAL.say) return null;
  var id: string;
  try { id = lifeShadowChoose(s, c, pe.roles[0], pe.eventId); } catch (e) { return null; }
  if (Math.random() < 0.5) { // 一半时候按自己的主意，不顺着你平常会选的
    var o = palPick(lifeFindEvent(c, pe.eventId).options.filter(function (x) { return !x.requires; }).concat([lifeFindOption(lifeFindEvent(c, pe.eventId), id)!]));
    id = o.id;
  }
  return { id: id, grab: grab, wait: Math.round((ASIDE_PAL.look + Math.random() * ASIDE_PAL.spread) * TICK) };
}

/**
 * 每跳调一次，返回这一跳 TA 要做的事（消息号 + 消息体，和客户端发的一样）。
 * tickRate：房间一秒几跳；speed：调试快进（1 = 真人的节奏）
 */
/** 跟电脑那一位商量：头一下等你先指几秒；说不拢，多半让你，有时坚持一回、有时猜拳 */
var PAL_TALK = { lead: 5, think: 2.6, more: 2, give: 0.45, fist: 0.35, sly: 0.12, cry: 0.45 };

/** 眼前这件要商量的事，TA 接下来做什么（talk.ts）。每一步掂量一会儿，按到了哪一步记在 pal.talk 上 */
function palTalk(pal: PalState, s: LifeState, c: Content, pe: PendingEvent, TICK: number, send: (op: number, body: any) => void): void {
  var t = pe.talk!, role = pal.role, you = lifeOther(role), ev = palEvent(c, pe.eventId)!, f = t.fist;
  if (t.how) return;
  var close = (s.bond && s.bond.close) || 0, sync = (s.bond && s.bond.sync) || 0;
  var step = pe.eventId + "|" + (f ? f.phase + f.round : (t.point[you] || "") + ">" + (t.point[role] || "") + (t.said && t.said[role] ? "s" : "") + (t.said && t.said[you] ? "y" : ""));
  if (!pal.talk || pal.talk.step !== step) {
    var first = !pal.talk || pal.talk.step.split("|")[0] !== pe.eventId;
    var secs = f ? (f.phase === "sly" ? 0.5 + Math.random() * 0.6 : 0.8 + Math.random() * 1.2) : PAL_TALK.think + Math.random() * PAL_TALK.more;
    pal.talk = { step: step, wait: Math.round(secs * TICK) + (first ? Math.max(0, pal.wait) : 0), stood: !first && !!pal.talk && pal.talk.stood };
  }
  if (pal.talk.wait-- > 0) return;
  if (f) {
    if (f.phase === "hold" && !f.hands[role]) {
      send(OP.TALK, { hold: palFist(s, role, you), sly: fistMaySly(s, role) && Math.random() < PAL_TALK.sly });
    } else if (f.phase === "sly" && f.sly === role && f.hands[you]) {
      // 看见你出的什么了：多半换个赢你的，亲近高了有时候故意输
      var beat = FIST_HANDS.filter(function (h) { return fistBeats(h, f!.hands[you]!) === (Math.random() < close / 260 ? -1 : 1); })[0];
      send(OP.TALK, { hold: beat || f.hands[role] });
    } else if (f.phase === "sly" && f.sly === you && !f.cry) {
      if (Math.random() < PAL_TALK.cry) send(OP.TALK, { cry: true });
      pal.talk.wait = 99 * TICK; // 这一把只掂量一回
    }
    return;
  }
  if (t.kind === "half") {
    if (!t.said![role]) { send(OP.TALK, { say: true }); return; }
    if (t.point[role]) return;
    // 你把那半句念给 TA 了，TA 就对得上；没念的，等你先选，跟着你，或者照自己那半句蒙一个
    var key = ev.ways![t.way || 0].key, fits = talkHalfOf(ev, t, role).fits;
    if (t.said![you]) send(OP.TALK, { point: Math.random() < 0.93 ? key : palPick(ev.options).id });
    else if (t.point[you]) send(OP.TALK, { point: Math.random() < 0.5 + sync / 250 ? t.point[you] : fits[Math.floor(Math.random() * fits.length)] });
    return;
  }
  var yours = t.point[you], mine = t.point[role];
  if (!mine) {
    if (!yours && t.clock < PAL_TALK.lead + pal.wait / TICK) return; // 等你先拿主意
    var id = yours && Math.random() < 0.3 + sync / 250 ? yours : lifeShadowChoose(s, c, role, pe.eventId);
    if (!talkMay(s, c, ev, id)) id = ev.options.filter(function (o) { return talkMay(s, c, ev, o.id); })[0].id;
    send(OP.TALK, { point: id });
    return;
  }
  if (!yours || yours === mine) return;
  var x = Math.random();
  if (x < PAL_TALK.give + close / 300) send(OP.TALK, { give: true });
  else if (pal.talk.stood || x > 1 - PAL_TALK.fist) send(OP.TALK, { fist: true });
  else { pal.talk.stood = true; pal.talk.wait = Math.round(3.5 * TICK); } // 就想要自己这个：再等等你
}

/** TA 出什么：一个人有一个人的毛病，爱出的那一手占四成半；你要是有爱出的，TA 猜得着的时候专克你 */
function palFist(s: LifeState, role: Role, you: Role): FistHand {
  var fav = fistFav(talkTally(s).hist[you]);
  if (fav && fav.n >= 4 && Math.random() < 0.3) return FIST_HANDS.filter(function (h) { return fistBeats(h, fav!.hand) > 0; })[0];
  return Math.random() < 0.18 ? FIST_HANDS[(s.seed + (role === "mei" ? 1 : 0)) % 3] : palPick(FIST_HANDS);
}

function palThink(pal: PalState, s: LifeState | null, c: Content, tickRate: number, speed?: number): PalOp[] {
  var out: PalOp[] = [];
  var TICK = tickRate / Math.max(1, speed || 1); // 快进时「等几秒」按快进折算
  var send = function (op: number, body: any) { out.push({ op: op, body: body }); };
  var role = pal.role;
  if (!s) return out;

  if (s.phase === "roll") {
    pal.againSent = false;
    if (pal.hands) return out;
    var roll = s.rolls && s.rolls[role];
    if (roll && !roll.confirmed) {
      if (pal.rollAt < 0) pal.rollAt = Math.round(6 * TICK + Math.random() * 4 * TICK);
      if (--pal.rollAt <= 0) { send(OP.ROLL, { confirm: true }); pal.rollAt = Math.round(3 * TICK); }
    }
    return out;
  }
  pal.rollAt = -1;
  if (s.phase === "ended") {
    if (pal.hands) return out;
    palSealed(pal, s, c, TICK, send);
    var other0 = lifeOther(role);
    // 你点了「再来一世」，TA 也点；你收回，TA 的票还在（等你再点）
    if (s.again && s.again[other0] && !s.again[role] && !pal.againSent) { send(OP.AGAIN, { yes: true }); pal.againSent = true; }
    return out;
  }
  if (s.phase !== "life" || !s.world || !s.persons) return out;
  var w = s.world;
  var person = s.persons[role];
  if (!person || !person.alive) return out;
  if (!pal.hands) palSealed(pal, s, c, TICK, send); // 封着的一行字：写自己那张，拆你那张。下一件事已经摆上来了也不耽误

  // 事件：看完字再选；默契事件里，默契越高越可能和你想到一块儿去
  if (w.event) {
    if (pal.hands) return out;
    var pe = w.event;
    var key = s.turn + ":" + pe.eventId;
    if (pal.evKey !== key) {
      pal.evKey = key;
      var ev0 = palEvent(c, pe.eventId);
      var len = ((ev0 && ev0.text) || "").length;
      pal.wait = Math.round((pe.kind === "milestone" ? 8 : 3 + len / 14) * TICK);
      pal.held = 0;
      pal.hint = palHint(pal, s, c, pe, TICK);
    }
    if (pal.hint && pal.hint.wait-- <= 0) {
      send(OP.ASIDE, pal.hint.grab ? { grab: pal.hint.id } : { say: pal.hint.id });
      pal.hint = null;
    }
    if (pe.roles.indexOf(role) < 0 || pe.choices[role]) return out;
    // 要两个人同时动手的事（tandem.ts）：TA 不选，把手交出去——服务器照着你的拍子替 TA 数，默契越高跟得越准
    if (tandemIs(c, pe)) {
      if (!(pe.tandem && pe.tandem.auto[role])) send(OP.CHOOSE, { optionId: "on" });
      return out;
    }
    if (pe.talk) { palTalk(pal, s, c, pe, TICK, send); return out; } // 要商量的（talk.ts）
    // 双人戏（duo.ts）：一样把手交出去，服务器替 TA 演（画、猜、扶车把）。演完了还有选项的，往下照常自己选
    if (duoOn(c, pe)) {
      if (!(pe.duo && pe.duo.auto[role])) send(OP.DUO, { auto: true });
      return out;
    }
    // 你正看着、还没指：TA 多等你一会儿
    if (pal.wait <= 0 && !pe.aside && pal.mate && pal.mate.look && (pal.held || 0) < ASIDE_PAL.hold * TICK) { pal.held = (pal.held || 0) + 1; pal.wait = 1; }
    if (pal.wait <= 0 && pe.aside && (pal.held || 0) >= 0) { pal.held = -1; pal.wait = Math.round(1.2 * TICK); } // 看见你盖的印了，愣一下再选
    if (pal.wait-- > 0) return out;
    var ev = palEvent(c, pe.eventId);
    if (!ev || !ev.options || !ev.options.length) return out;
    var locks = (lifeMilestoneLocks(s, c) || {})[role] || {};
    var ok = ev.options.filter(function (o) {
      if (locks[o.id]) return false;
      var rq = o.requires || {};
      if (rq.flags && !lifeHasAll(person.flags, rq.flags)) return false;
      if (rq.notFlags && !lifeHasNone(person.flags, rq.notFlags)) return false;
      if (o.cost && person.money < (ev!.kind === "milestone" ? lifeOptionCost(ev!, o, person) : o.cost)) return false; // 年代挪了积蓄线，要掏的钱跟着挪
      return true;
    });
    if (!ok.length) ok = ev.options.slice(-1);
    var otherRole = lifeOther(role);
    var yourPick = pe.choices[otherRole];
    var sync = (s.bond && s.bond.sync) || 0;
    // TA 是个有自己日子的人：默契低时两三成跟你选到一块儿，默契高时七成上下（web/follow.mjs 实测）。
    // 这是「跟你」的那一份；不跟时 TA 按自己的性子选（影子的选法），本来就可能和你一样
    var follow = pe.kind === "milestone" ? Math.min(0.45, 0.25 + sync / 200) : Math.min(0.45, 0.15 + sync / 150);
    var mine: EventOption | null = null;
    // 产房里隔着小床敲过的那个人，三岁头一回碰上：你钻到桌子底下敲，那头一定也敲（docs/KNOCK.md 第三节）
    if (yourPick === "knock" && knockAgain(s, ev)) {
      for (var ki = 0; ki < ok.length; ki++) if (ok[ki].id === "knock") mine = ok[ki];
    }
    if (yourPick) {
      // 你选的那一项，正是 TA 某一项等着的（「你叫了我就跟去」）：多半跟着去
      var closeNow = (s.bond && s.bond.close) || 0;
      for (var ti = 0; ti < ok.length && !mine; ti++) {
        var along = ok[ti].effects.tagAlong;
        if (along && along.indexOf(yourPick) >= 0 && Math.random() < Math.min(0.9, PAL_TAG_ALONG + closeNow / 250)) mine = ok[ti];
      }
    }
    // 你插了手：抢了话多半由着你，指了一项听不听看默契
    if (pe.aside && Math.random() < (pe.aside.kind === "grab" ? 0.65 : 0.4) + sync / 250) {
      for (var ai = 0; ai < ok.length; ai++) if (ok[ai].id === pe.aside.id) mine = ok[ai];
    }
    if (!mine && yourPick && Math.random() < follow) {
      for (var oi = 0; oi < ok.length; oi++) if (ok[oi].id === yourPick) mine = ok[oi];
    }
    if (!mine && !yourPick && pe.roles.length > 1 && pal.wait > -12 * TICK) return out; // 等你先拿主意（最多再等十几秒）
    if (!mine) {
      try {
        var sh = lifeShadowChoose(s, c, role, pe.eventId);
        for (var si = 0; si < ok.length; si++) if (ok[si].id === sh) mine = ok[si];
      } catch (e) {
        mine = null;
      }
    }
    if (!mine) mine = Math.random() < 0.6 ? ok[0] : palPick(ok);
    send(OP.CHOOSE, { optionId: mine.id });
    pal.wait = Math.round(2 * TICK);
    return out;
  }
  if (!pal.hands) palVow(pal, s, c, TICK, send); // 拉钩：走着、做着事都不耽误伸手
  if (!pal.hands) palHabit(pal, s, c, TICK, send); // 过了坎，自己挑个习惯
  if (!pal.hands) palAim(pal, s, c, TICK, send); // 你定了心思，TA 也定一个
  if (!pal.hands) palHalfDay(pal, s, c);
  if (w.playing) return out;

  var slotKey = s.turn + ":" + w.slot;
  if (slotKey !== pal.slotKey) {
    if (String(s.turn) !== pal.slotKey.split(":")[0]) pal.tried = {};
    pal.slotKey = slotKey;
    pal.plan = null;
    pal.joinedYou = false;
    pal.waited = 0;
    if (pal.ask && pal.ask.left > 0) pal.ask = palAsked(pal.ask, 0);
    // 照着心思过的时候不磨蹭：站一下让人看清换了时候，就动身
    pal.wait = Math.max(pal.wait, Math.round((pal.auto ? 0.8 + Math.random() * 0.6 : 2.5 + Math.random() * 3) * TICK));
    // 有时候多想一会儿再动（不是回回一开头就定）
    var lg = palRules(c).linger;
    if (!pal.hands && Math.random() < lg.chance) pal.wait += Math.round(lg.seconds * (0.5 + Math.random() * 0.5) * TICK);
  }
  // 今天被送出了门（outside.ts 的 goto / tagAlong）：原先的打算是在家那边的（去上班、去书桌），作废，到了地方再想。
  // 不然 TA 刚跟你到海边，就照着老打算坐车回去上班了
  var tripTo = w.trip && w.trip[role];
  if (tripTo && pal.tripKey !== s.turn + ":" + tripTo) {
    pal.tripKey = s.turn + ":" + tripTo;
    pal.plan = null;
    pal.joinedYou = false;
    pal.wait = Math.max(pal.wait, Math.round(1.5 * TICK));
  }
  var a = w.actors[role];
  if (!a) return out;
  var you = lifeOther(role);
  var youReady = worldReady(s, you);
  // 你在那儿等 TA（今天那件两个人的事，你先到了）：TA 自己找的那几种事放下，过去。一段只叫得动一回
  if (!pal.hands && palWaitedFor(s, role) && pal.earlyKey !== slotKey && !a.asleep && a.action !== "duty" && (!a.action || a.from === w.slot)) {
    pal.earlyKey = slotKey;
    if (worldReady(s, role)) send(OP.CANCEL, {});
    pal.plan = null;
    pal.wait = Math.round(0.8 * TICK);
    return out;
  }
  if (worldReady(s, role)) {
    // 定了也还看着你。整段押上的、这一段才开始的、自己找的那几种事才掂量；你已经在这儿搭上伴了就不走
    var cur = a.action ? palActionOf(c, a.action) : null;
    var yieldAs = pal.plan && pal.plan.sent && cur && !cur.duty && !cur.sleep && a.from === w.slot && !a.asleep ? PAL_YIELDS[pal.plan.why] : undefined;
    if (!yieldAs || pal.hands || !s.persons![you].alive) return out;
    if (a.tgMin || a.together) {
      // 你来了：招呼一声（TA 自己过来找你的不算）
      if (pal.metKey !== slotKey) { pal.metKey = slotKey; palSay(pal, s, c, "joined", null); }
      return out;
    }
    if (youReady || pal.swapKey === slotKey) return out;
    var yt = palYourThingIfFree(pal, s, c);
    if (!yt || (yt.spot.id === a.spot && yt.act.id === a.action)) return out;
    pal.swapKey = slotKey; // 看见了：跟不跟就掂量这一回
    var must = !!yt.act.puppet || palCalled(pal, yt.act.id) || wishWants(s, c, you, yt.act.id, true) || wishWants(s, c, role, yt.act.id);
    if (must || Math.random() < palRules(c).follow[yieldAs]) {
      send(OP.CANCEL, {});
      palSay(pal, s, c, "join", null);
      pal.plan = { spot: yt.spot, act: yt.act, why: "together" };
      pal.joinedYou = true;
      pal.wait = Math.round(0.8 * TICK);
    }
    return out;
  }
  if (youReady && pal.wait > TICK) pal.wait = Math.round(TICK); // 你先定了：TA 不磨蹭
  if (pal.wait > 0) { pal.wait--; return out; }
  // 走在路上看见你开始做正经事了：改主意，过去一起（哪几种打算让给你见 PAL_YIELDS）
  if (pal.plan && !pal.plan.sent && !pal.joinedYou && PAL_YIELDS[pal.plan.why]) {
    // 没看见你在做事就下一跳接着看（原来一段只看一回，你晚几秒开始做 TA 就看不见了）；看见了才定下来跟不跟
    var yours = palYourThing(pal, s, c);
    if (yours && !(pal.plan.spot && pal.plan.spot.id === yours.spot.id && (pal.plan.act as any).id === yours.act.id)) {
      var wished2 = wishWants(s, c, you, yours.act.id, true) || wishWants(s, c, role, yours.act.id);
      if (yours.act.puppet || wished2 || palCalled(pal, yours.act.id) || Math.random() < PAL_YIELD_WALKING) {
        pal.plan = { spot: yours.spot, act: yours.act, why: "together" };
        if (Math.random() < PAL_JOIN_SAYS) palSay(pal, s, c, "join", null, true);
      }
      pal.joinedYou = true;
      pal.swapKey = slotKey;
    }
  }
  if (!pal.plan) pal.plan = palDecide(pal, s, c);
  var plan = pal.plan;
  // 你定了、TA 还在路上走：再走十来秒就到哪算哪，别让你点完「就这么过」干等一分多钟。奔着一件事去的、过来找你的接着走
  if (youReady && !plan.pass && !plan.sent && PAL_YIELDS[plan.why] === "own" && s.world!.wait >= PAL_LATE) plan = pal.plan = { pass: true, why: "late" };
  if (plan.why === "wait") { pal.plan = null; pal.wait = Math.round(pal.ask && pal.ask.left > 0 ? tickRate : TICK); return out; } // 等对门先动、等你答「过去吗」（palFocus）：等你答的那几秒不快进
  if (plan.find) {
    // 约你：同一层上先走到你跟前再开口；不在一层、你走开了追不上，就隔着说（牌子上看得见）
    var ya = w.actors[you];
    var near = palRules(c).invite.near;
    plan.findLeft = (plan.findLeft === undefined ? Math.round(7 * TICK) : plan.findLeft) - 1;
    if (ya && ya.y === a.y && Math.abs(ya.x - a.x) > near && plan.findLeft > 0 && !youReady) {
      var gx = ya.x + (a.x > ya.x ? near - 20 : 20 - near);
      var st0 = palPace(gx - a.x) / tickRate;
      send(OP.MOVE, { x: Math.round(a.x + (gx > a.x ? 1 : -1) * Math.min(st0, Math.abs(gx - a.x))), y: a.y, seq: ++pal.moveSeq });
      return out;
    }
    plan.find = false;
    if (palSay(pal, s, c, plan.say || "invite", plan.act as Action, true)) pal.wait = Math.round((youReady ? 0.5 : 1.8) * TICK);
    return out;
  }
  var target = plan.spot ? plan.spot.at : plan.walkTo;
  if (target) {
    var rt = palRoute(s, c, role, a.x, a.y, target[0], target[1]);
    if (!rt) { pal.plan = { pass: true, why: "no-route" }; return out; }
    if (Math.abs(a.x - rt.x) > 4) {
      var step = palPace(rt.x - a.x) / tickRate; // 走路不快进：服务器按真实的时间限速
      var nx = a.x + (rt.x > a.x ? 1 : -1) * Math.min(step, Math.abs(rt.x - a.x));
      send(OP.MOVE, { x: Math.round(nx), y: a.y, seq: ++pal.moveSeq });
      return out;
    }
    if (rt.exit) { send(OP.EXIT, { exit: rt.exit.id, seq: pal.moveSeq }); pal.wait = 4; return out; }
    if (plan.walkTo && plan.linger) { pal.plan = null; pal.wait = Math.round((plan.wait || 3) * TICK); return out; }
    if (plan.walkTo) { pal.plan = { pass: true, why: plan.why + "-arrived" }; pal.wait = 5; return out; }
    var choice = plan.act && "puppet" in plan.act && plan.act.puppet ? plan.act.id : plan.want;
    if (!plan.sent && plan.spot && worldCanAct(s, c, role, plan.spot.id, false, choice)) { pal.plan = { pass: true, why: "greyed" }; return out; }
    if (plan.sent) { pal.plan = { pass: true, why: "failed" }; return out; }
    if (choice && !plan.want) {
      send(OP.ACT, { spot: plan.spot!.id, action: choice, once: true });
      pal.plan = null;
      pal.wait = 2 * TICK;
      return out;
    }
    send(OP.ACT, plan.want ? { spot: plan.spot!.id, action: plan.want } : { spot: plan.spot!.id });
    if (plan.quick) { pal.plan = null; pal.wait = Math.round(1.5 * TICK); } else { plan.sent = true; pal.wait = 5; }
    return out;
  }
  if (plan.pass) { send(OP.PASS, {}); pal.wait = 10; }
  return out;
}
