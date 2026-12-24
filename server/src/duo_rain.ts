// 双人戏「共一把伞」（三十来岁，下班赶上大雨，两个人一把伞走一条街）：一个举伞，一个看路，走到半道换手。规矩和底子见 duo.ts。
//
// 举伞的  手指头左右挪，伞就往谁那边偏：偏过去的那边淋不着，另一边全湿。汽车过来得往马路那边挡一下，风来了得扶住。
// 看路的  左一步右一步绕水坑；觉得伞太往自己这边偏，能把伞把推回去。
// 两个人都点「不打了」，把伞一收，跑回去。
//
// 上一世打过的（d.again）：伞还是上回那把，补丁那儿漏，漏在谁肩上谁湿。举伞的能把伞转半圈，漏的那块换到另一边。
//
// 湿了多少，路上只知道自己的；到了檐下才看见对方湿成什么样。小满（qing）走马路那边，阿蘅（mei）走铺子那边，两台机器上一个样。
//
// 服务器替着动（auto）的时候：举伞的往对方那边偏，车来了挡一下；看路的绕着水坑走，伞偏得太过就推一把。

/** 一段走多少米、走多快；换手歇多久、到了檐下看多久、收了伞跑多久 */
var RAIN_LEG = 14;
var RAIN_PACE = 0.82;
var RAIN_SWAP = 1.8;
var RAIN_DOOR = 5;
var RAIN_RUN = 3.4;
/** 伞正着打，两个人各湿外头那半边：一秒湿多少；偏过去的那边、另一边 */
var RAIN_WET = 0.011;
var RAIN_WET_OUT = 0.034;
/** 踩进水坑、叫汽车溅着，各湿多少（溅的时候马路那边的多） */
var RAIN_PUDDLE = 0.05;
var RAIN_CAR = [0.16, 0.05];
/** 伞往马路那边偏到多少算挡住了 */
var RAIN_BLOCK = -0.3;
/** 推一把推多少、一秒缩回去多少、隔多久能再推；风一阵多大、多久 */
var RAIN_NUDGE = 0.6;
var RAIN_NUDGE_BACK = 0.4;
var RAIN_NUDGE_REST = 2.5;
var RAIN_GUST = 0.7;
var RAIN_GUST_LEN = 1.7;
/** 第二世那把旧伞：漏的那边一秒多湿多少；转一回伞隔多久；替着举的愣多久才转 */
var RAIN_LEAK = 0.02;
var RAIN_TURN_REST = 0.8;
var RAIN_AUTO_TURN = 2.5;
/** 隔几跳报一回走到哪儿；走出多远以后才能说不打了 */
var RAIN_EVERY = 2;
var RAIN_RUN_FROM = 4;

/** 路上的一样东西：第几米；水坑占哪几条道（0 铺子跟前 1 当中 2 马路边），car 是一辆汽车 */
interface RainThing { x: number; at?: number[]; car?: boolean; done?: boolean; miss?: boolean }
interface RainState {
  phase: "walk" | "swap" | "run" | "door";
  turn: number;
  since: number;
  pos: number;
  lane: number;
  /** 伞往哪边偏：-1 全给马路那边的（qing），1 全给铺子那边的（mei）。举伞的给多少、推了多少、风吹了多少 */
  tilt: number;
  nudge: number;
  gust: number;
  gustAt: number;
  gustTo: number;
  way: RainThing[];
  wet: { [R in Role]: number };
  run: { [R in Role]?: boolean };
  ran: boolean;
  splash: number;
  nudges: number;
  tick: number;
  stepAt: number;
  nudgeAt: number;
  auto: { step: number; nudge: number };
  /** 旧伞漏在谁那边；上回转伞是什么时候；谁把它转到过自己这边 */
  leak?: Role;
  turnAt?: number;
  took?: { [R in Role]?: boolean };
}
interface DuoState { rain?: RainState }

/** 谁举着伞：头一段是 lead，走到半道换手 */
function rainHolder(d: DuoState): Role {
  return d.rain!.turn === 0 ? d.lead : lifeOther(d.lead);
}
/** 伞实际偏到哪儿 */
function rainLean(r: RainState): number {
  return lifeClamp(r.tilt + r.nudge + r.gust, -1, 1);
}
/** 哪一边：qing 走马路那边（-1），mei 走铺子那边（1） */
function rainSide(role: Role): number {
  return role === "qing" ? -1 : 1;
}

/** 这条街上有什么：隔两米来米一样，水坑为主，一段里夹两辆车 */
function rainWay(s: LifeState): RainThing[] {
  var out: RainThing[] = [], was = 1;
  for (var leg = 0; leg < 2; leg++) {
    var cars = [2, 4];
    for (var i = 0; i < 5; i++) {
      var x = leg * RAIN_LEG + 3 + i * 2.35 + lifeRand(s) * 0.5;
      var miss = lifeRand(s) < 0.28; // 替着看路的走了神
      if (cars.indexOf(i) >= 0) { out.push({ x: x, car: true, miss: miss }); continue; }
      // 总有一条道是干的；多半堵着这会儿正走的那条
      var free = Math.floor(lifeRand(s) * 3);
      if (free === was) free = (free + 1) % 3;
      var at = [0, 1, 2].filter(function (l) { return l !== free; });
      if (lifeRand(s) < 0.45) at = [was];
      else was = free;
      out.push({ x: x, at: at, miss: miss });
    }
  }
  return out;
}

var DUO_RAIN: DuoScene = {
  open: function (s, c, d) {
    d.rain = {
      phase: "walk", turn: 0, since: 0, pos: 0, lane: 1, tilt: 0, nudge: 0, gust: 0, gustAt: 5 + 2 * lifeRand(s), gustTo: 0, way: rainWay(s),
      wet: { qing: 0, mei: 0 }, run: {}, ran: false, splash: 0, nudges: 0, tick: 0, stepAt: -9, nudgeAt: 0, auto: { step: 0, nudge: 4 },
    };
    if (d.again) { d.rain.leak = lifeOther(d.lead); d.rain.turnAt = 0; d.rain.took = {}; } // 起头漏在看路的那边
  },

  input: function (s, c, d, role, body, out) {
    var r = d.rain!;
    if (r.phase !== "walk") return;
    if (typeof body.run === "boolean" && r.pos >= RAIN_RUN_FROM && !!r.run[role] !== body.run) {
      r.run[role] = body.run;
      duoTell(d, null, { r: role, run: body.run }, out);
      if (r.run.qing && r.run.mei) rainRun(s, c, d, out);
      return;
    }
    if (rainHolder(d) === role) {
      if (typeof body.tilt === "number" && isFinite(body.tilt)) {
        r.tilt = lifeClamp(body.tilt / 100, -1, 1);
        duoTell(d, lifeOther(role), { tilt: Math.round(r.tilt * 100) }, out);
      }
      if (body.turn) rainTurn(d, r, role, out);
      return;
    }
    if (body.step === 1 || body.step === -1) rainStep(d, r, body.step, out);
    if (body.nudge) rainNudge(d, r, role, out);
  },

  step: function (s, c, d, dt, out) {
    var r = d.rain!, held = d.clock - r.since;
    if (r.phase === "swap") {
      if (held < RAIN_SWAP) return null;
      r.phase = "walk";
      r.turn = 1;
      r.since = d.clock;
      r.run = {};
      r.gustAt = d.clock + 4 + 2 * lifeRand(s);
      duoTellFull(s, c, d, out);
      return null;
    }
    if (r.phase === "run") {
      r.pos = Math.min(RAIN_LEG * 2, r.pos + 3 * dt);
      if (held < RAIN_RUN) return null;
      rainDoor(s, c, d, out);
      return null;
    }
    if (r.phase === "door") return held < RAIN_DOOR ? null : rainHow(r);
    rainAuto(s, c, d, r, out);
    if (r.ran) return null;
    r.pos += RAIN_PACE * dt;
    r.nudge = rainEase(r.nudge, RAIN_NUDGE_BACK * dt);
    if (d.clock >= r.gustAt) {
      r.gustTo = lifeRand(s) < 0.5 ? -1 : 1;
      r.gust = r.gustTo * RAIN_GUST;
      r.gustAt = d.clock + 6 + 3 * lifeRand(s);
      duoTell(d, null, { gust: r.gustTo }, out);
    } else r.gust = rainEase(r.gust, (RAIN_GUST / RAIN_GUST_LEN) * dt);
    // 淋
    var lean = rainLean(r);
    for (var i = 0; i < ROLES.length; i++) {
      var k = lean * rainSide(ROLES[i]); // 伞往这个人这边偏了多少
      rainSoak(r, ROLES[i], (k >= 0 ? RAIN_WET * (1 - k) : RAIN_WET + (RAIN_WET_OUT - RAIN_WET) * -k) * dt);
    }
    if (r.leak) rainSoak(r, r.leak, RAIN_LEAK * dt);
    rainMeet(d, r, out);
    if (r.tick++ % RAIN_EVERY === 0) {
      for (var j = 0; j < ROLES.length; j++) duoTell(d, ROLES[j], { s: rainNums(r, ROLES[j]) }, out);
    }
    if (r.pos < RAIN_LEG * (r.turn + 1)) return null;
    if (r.turn === 1) { rainDoor(s, c, d, out); return null; }
    r.phase = "swap";
    r.since = d.clock;
    r.tilt = r.nudge = r.gust = 0;
    duoTellFull(s, c, d, out);
    return null;
  },

  full: function (s, c, d, role) {
    var r = d.rain!, done = r.phase === "door";
    return {
      phase: r.phase, turn: r.turn, holder: rainHolder(d), s: rainNums(r, role), lane: r.lane, tilt: Math.round(r.tilt * 100), leg: RAIN_LEG, pace: RAIN_PACE,
      way: r.way.map(function (w) { return w.car ? { x: Math.round(w.x * 100), car: true } : { x: Math.round(w.x * 100), at: w.at }; }),
      run: { qing: !!r.run.qing, mei: !!r.run.mei }, ran: r.ran, leak: r.leak || "",
      // 对方湿成什么样，到了檐下才看见
      wet: done ? { qing: Math.round(r.wet.qing * 100), mei: Math.round(r.wet.mei * 100) } : null,
    };
  },

  /** 路自己会走，不等谁 */
  owes: function () { return 0; },

  dice: function (s, c, d) {
    var r = d.rain!, x = lifeRand(s);
    r.phase = "door";
    r.wet = { qing: 0.3 + 0.2 * lifeRand(s), mei: 0.3 + 0.2 * lifeRand(s) };
    if (x < 0.15) { r.ran = true; r.wet = { qing: 1, mei: 1 }; }
    else if (r.leak && x < 0.6) { r.took = { qing: true, mei: true }; r.wet[lifeOther(d.lead)] += 0.3; }
    else if (x < 0.35) r.splash = 5;
    else if (x < 0.75) { r.wet[rainHolder(d)] = 0.85; r.wet[lifeOther(rainHolder(d))] = 0.08; }
    return rainHow(r);
  },

  keep: function (s, c, d) {
    var r = d.rain!, w: Role = r.wet.mei > r.wet.qing ? "mei" : "qing";
    return {
      keep: { wet: { qing: Math.round(r.wet.qing * 100), mei: Math.round(r.wet.mei * 100) }, splash: r.splash, nudges: r.nudges, ran: r.ran, old: !!r.leak },
      words: { w: s.persons![w].name, d: s.persons![lifeOther(w)].name },
    };
  },
};

/** 怎么成的：收了伞跑回去的 / 旧伞漏，两个人都往自己这边转 / 水坑踩了一路 / 有一个湿了大半边 / 一人湿一边 */
function rainHow(r: RainState): string {
  if (r.ran) return "run";
  if (r.took && r.took.qing && r.took.mei) return "patch";
  if (r.splash >= 4) return "splash";
  return Math.abs(r.wet.qing - r.wet.mei) >= 0.28 ? "tilt" : "half";
}

/** 走到哪儿（厘米）、伞偏到哪儿、自己湿了多少（百分之一） */
function rainNums(r: RainState, role: Role): number[] {
  return [Math.round(r.pos * 100), Math.round(rainLean(r) * 100), Math.round(r.wet[role] * 100)];
}

function rainEase(v: number, by: number): number {
  return v > 0 ? Math.max(0, v - by) : Math.min(0, v + by);
}

function rainSoak(r: RainState, role: Role, by: number) {
  r.wet[role] = Math.min(1, r.wet[role] + by);
}

/** 往旁边让一步：1 往马路那边，-1 往铺子那边 */
function rainStep(d: DuoState, r: RainState, by: number, out: DuoMsg[]) {
  var to = r.lane + by;
  if (to < 0 || to > 2 || d.clock - r.stepAt < 0.25) return;
  r.stepAt = d.clock;
  r.lane = to;
  duoTell(d, null, { lane: to }, out);
}

/** 把伞转半圈：漏的那块换到另一边 */
function rainTurn(d: DuoState, r: RainState, role: Role, out: DuoMsg[]) {
  if (!r.leak || d.clock - r.turnAt! < RAIN_TURN_REST) return;
  r.turnAt = d.clock;
  r.leak = lifeOther(r.leak);
  if (r.leak === role) r.took![role] = true;
  duoTell(d, null, { leak: r.leak, r: role }, out);
}

/** 把伞把往举伞的那边推一把 */
function rainNudge(d: DuoState, r: RainState, role: Role, out: DuoMsg[]) {
  if (d.clock < r.nudgeAt) return;
  r.nudgeAt = d.clock + RAIN_NUDGE_REST;
  r.nudge = -rainSide(role) * RAIN_NUDGE;
  r.nudges++;
  duoTell(d, null, { r: role, nudge: 1 }, out);
}

/** 走到跟前了：水坑踩没踩着、车溅没溅着 */
function rainMeet(d: DuoState, r: RainState, out: DuoMsg[]) {
  for (var i = 0; i < r.way.length; i++) {
    var w = r.way[i];
    if (w.done || r.pos < w.x) continue;
    w.done = true;
    if (w.car) {
      var hit = rainLean(r) > RAIN_BLOCK && r.lane > 0;
      if (hit) { rainSoak(r, "qing", RAIN_CAR[0]); rainSoak(r, "mei", RAIN_CAR[1]); r.splash++; }
      duoTell(d, null, { car: i, hit: hit }, out);
    } else if (w.at!.indexOf(r.lane) >= 0) {
      rainSoak(r, "qing", RAIN_PUDDLE);
      rainSoak(r, "mei", RAIN_PUDDLE);
      r.splash++;
      duoTell(d, null, { puddle: i }, out);
    }
  }
}

function rainRun(s: LifeState, c: Content, d: DuoState, out: DuoMsg[]) {
  var r = d.rain!;
  r.phase = "run";
  r.since = d.clock;
  r.ran = true;
  r.wet = { qing: 1, mei: 1 };
  duoTellFull(s, c, d, out);
}

function rainDoor(s: LifeState, c: Content, d: DuoState, out: DuoMsg[]) {
  d.rain!.phase = "door";
  d.rain!.since = d.clock;
  duoTellFull(s, c, d, out);
}

/** 服务器替着举、替着看路 */
function rainAuto(s: LifeState, c: Content, d: DuoState, r: RainState, out: DuoMsg[]) {
  var holder = rainHolder(d), guide = lifeOther(holder), next: RainThing | null = null;
  for (var i = 0; i < r.way.length && !next; i++) if (!r.way[i].done) next = r.way[i];
  var near = next && next.x - r.pos < 1.7 ? next : null;
  if (d.auto[holder]) {
    if (r.leak === guide && !r.took![holder] && d.clock - r.since > RAIN_AUTO_TURN) rainTurn(d, r, holder, out);
    var want = rainSide(guide) * 0.55 - r.gust * 0.6;
    if (near && near.car && !near.miss) want = -0.8;
    var tilt = r.tilt + lifeClamp(want - r.tilt, -0.09, 0.09);
    if (Math.abs(tilt - r.tilt) > 0.01) { r.tilt = lifeClamp(tilt, -1, 1); duoTell(d, null, { tilt: Math.round(r.tilt * 100) }, out); }
  }
  if (d.auto[guide]) {
    if (near && near.at && !near.miss && near.at.indexOf(r.lane) >= 0 && d.clock >= r.auto.step) {
      r.auto.step = d.clock + 0.5;
      var free = [0, 1, 2].filter(function (l) { return near!.at!.indexOf(l) < 0; });
      free.sort(function (a, b) { return Math.abs(a - r.lane) - Math.abs(b - r.lane); });
      rainStep(d, r, free[0] > r.lane ? 1 : -1, out);
    }
    if (rainLean(r) * rainSide(guide) > 0.5 && d.clock >= r.auto.nudge) { r.auto.nudge = d.clock + 5; rainNudge(d, r, guide, out); }
  }
  // 对面是真人、说不打了：跟
  for (var j = 0; j < ROLES.length; j++) {
    if (!d.auto[ROLES[j]] || r.run[ROLES[j]] || !r.run[lifeOther(ROLES[j])] || r.pos < RAIN_RUN_FROM + 1) continue;
    r.run[ROLES[j]] = true;
    duoTell(d, null, { r: ROLES[j], run: true }, out);
    rainRun(s, c, d, out);
    return;
  }
}
