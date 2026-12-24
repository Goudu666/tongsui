// 双人戏「下楼」（七十来岁，三层楼梯）：一个扶着，一个靠着。规矩和底子见 duo.ts。
//
// 别的几场半道都换手，这一场不换：腿脚好的那个扶，从头扶到底。年轻的时候轮着来，老了有一截是换不回来的。
//   扶着的  手指头按着，胳膊就伸着；按着往下划，先下一级，站住了等。
//   靠着的  手指头按着，就搭着 TA 的胳膊；按着往下划，跟着下一级。膝盖疼不疼，只有自己知道，对方只看得见皱眉头。
// 扶着的走快了，一下子差出两级，就把 TA 拽了一下。不搭胳膊也能下：扶着墙，膝盖更疼。
// 楼道的灯一会儿就灭：靠着的空着一只手，拍一下就亮。灯灭着往下迈，看不见台阶。
// 到了缓台，谁往上划一下都能歇：靠着的坐下，说起从前的一件事（真是这一世里记住的）；扶着的点一下，是给 TA 捶捶腿。
//
// 上一世下过的（d.again）：第二个缓台上坐着的时候，靠着的那个能说「换我扶你」。最后六级换过来走。
//
// 没有要赢的，也不倒计时。一趟没歇、歇了几回、走快了又回去接、扶着墙自己下的，各有一句话。

/** 三跑楼梯，一跑几级 */
var STAIRS_FLIGHT = 6;
var STAIRS_ALL = 18;
/** 搭着胳膊下一级、扶着墙下一级、让人拽了一下，膝盖各疼多少；站着、坐着，一秒缓过来多少；捶一下 */
var STAIRS_KNEE = 0.085;
var STAIRS_WALL = 0.17;
var STAIRS_JERK = 0.1;
var STAIRS_EASE = 0.02;
var STAIRS_SIT = 0.11;
var STAIRS_RUB = 0.05;
/** 灯亮多久；下一级要多久（没站稳之前不能再下） */
var STAIRS_LIGHT = 9;
var STAIRS_PACE = 0.55;
/** 出了楼门，在太阳底下站多久 */
var STAIRS_OUT = 5;
/** 腿脚差多少以内，上一世谁扶的，这一世换另一个；换过来以后，新靠着的那个膝盖有几分疼 */
var STAIRS_CLOSE = 8;
var STAIRS_SWAP_KNEE = 0.3;
/** 走快了几回、扶着墙几级，才算那么一种走法 */
var STAIRS_MANY_JERK = 3;
var STAIRS_MANY_WALL = 5;

interface StairsRest { at: number; title: string; age: number }
interface StairsState {
  phase: "down" | "out";
  since: number;
  /** 最后一层换过来扶了（第二世才有） */
  swapped?: boolean;
  /** 扶着的那个是谁：腿脚好的 */
  arm: Role;
  /** 各自下了几级；上一级是什么时候下的 */
  n: { [R in Role]: number };
  at: { [R in Role]: number };
  /** 手指头按着：扶着的是胳膊伸着，靠着的是搭着 */
  on: { [R in Role]: boolean };
  knee: number;
  /** 灯什么时候灭 */
  light: number;
  /** 正坐着歇；这一趟歇过的（在第几级、说起了哪件事） */
  sit: boolean;
  rests: StairsRest[];
  jerks: number;
  walls: number;
  claps: number;
  rubs: number;
  auto: number;
  tick: number;
}
interface DuoState { stairs?: StairsState }

var DUO_STAIRS: DuoScene = {
  open: function (s, c, d) {
    // 谁扶谁不掷骰子：看腿脚。一样的，照这一天轮到谁拿头一样家什；上一世下过的，差不离就换个人扶
    var q = s.persons!.qing.stats.body, m = s.persons!.mei.stats.body;
    if (Math.abs(q - m) >= (d.again ? STAIRS_CLOSE : 1)) d.lead = q > m ? "qing" : "mei";
    d.stairs = {
      phase: "down", since: 0, arm: d.lead, n: { qing: 0, mei: 0 }, at: { qing: -9, mei: -9 }, on: { qing: false, mei: false },
      knee: 0.12, light: STAIRS_LIGHT, sit: false, rests: [], jerks: 0, walls: 0, claps: 0, rubs: 0, auto: 1.5, tick: 0,
    };
  },

  input: function (s, c, d, role, body, out) {
    var w = d.stairs!;
    if (w.phase !== "down") return;
    if (typeof body.on === "boolean" && w.on[role] !== body.on) {
      w.on[role] = body.on;
      duoTell(d, lifeOther(role), { r: role, on: body.on }, out);
    }
    if (body.step) stairsStep(s, d, w, role, out);
    if (body.tap) stairsTap(d, w, role, out);
    if (body.rest) stairsRest(s, d, w, role, out);
    if (body.swap) stairsSwap(s, c, d, w, role, out);
  },

  step: function (s, c, d, dt, out) {
    var w = d.stairs!;
    if (w.phase === "out") return d.clock - w.since < STAIRS_OUT ? null : stairsHow(w);
    w.knee = Math.max(0, w.knee - (w.sit ? STAIRS_SIT : STAIRS_EASE) * dt);
    for (var i = 0; i < ROLES.length; i++) if (d.auto[ROLES[i]]) stairsAuto(s, c, d, w, ROLES[i], out);
    if (w.tick++ % 3 === 0) for (var j = 0; j < ROLES.length; j++) duoTell(d, ROLES[j], { s: stairsNums(d, w, ROLES[j]) }, out);
    if (w.n.qing < STAIRS_ALL || w.n.mei < STAIRS_ALL || d.clock - Math.max(w.at.qing, w.at.mei) < 1.2) return null;
    w.phase = "out";
    w.since = d.clock;
    duoTellFull(s, c, d, out);
    return null;
  },

  full: function (s, c, d, role) {
    var w = d.stairs!;
    return { phase: w.phase, arm: w.arm, n: w.n, on: w.on, sit: w.sit, flight: STAIRS_FLIGHT, all: STAIRS_ALL, rests: w.rests, again: !!d.again, swapped: !!w.swapped, s: stairsNums(d, w, role) };
  },

  /** 扶着的先下，靠着的后下；坐着歇的时候等靠着的起身 */
  owes: function (d, role) {
    var w = d.stairs!, b = lifeOther(w.arm);
    if (w.phase !== "down") return 0;
    var turn: Role = w.sit || w.n[w.arm] > w.n[b] ? b : w.arm;
    return turn === role ? d.clock - Math.max(w.at.qing, w.at.mei, 0) : 0;
  },

  dice: function (s, c, d) {
    var w = d.stairs!, x = lifeRand(s);
    w.phase = "out";
    w.n = { qing: STAIRS_ALL, mei: STAIRS_ALL };
    w.sit = false;
    if (d.again && x < 0.5) { stairsRemember(s, w, STAIRS_FLIGHT * 2); w.swapped = true; return stairsHow(w); }
    if (x < 0.55) { stairsRemember(s, w, STAIRS_FLIGHT); if (x < 0.3) stairsRemember(s, w, STAIRS_FLIGHT * 2); }
    else if (x < 0.75) w.jerks = STAIRS_MANY_JERK;
    else if (x < 0.9) w.walls = STAIRS_MANY_WALL;
    return stairsHow(w);
  },

  keep: function (s, c, d) {
    var w = d.stairs!, last = w.rests[w.rests.length - 1];
    return {
      keep: { arm: d.lead, swap: !!w.swapped, all: STAIRS_ALL, flight: STAIRS_FLIGHT, rests: w.rests, jerks: w.jerks, walls: w.walls, claps: w.claps, rubs: w.rubs },
      words: { n: STAIRS_COUNT[Math.min(w.rests.length, 2)], m: last ? last.title : "" },
    };
  },
};

var STAIRS_COUNT = ["零", "一", "两"];

/** 怎么下来的。最后一层换过来扶的先算；扶着墙的、走快了的要攒够了才算；别的看歇没歇 */
function stairsHow(w: StairsState): string {
  if (w.swapped) return "swap";
  if (w.walls >= STAIRS_MANY_WALL) return "wall";
  if (w.jerks >= STAIRS_MANY_JERK) return "fast";
  return w.rests.length ? "rest" : "one";
}

/** 灯还亮几成；膝盖疼成什么样（百分之一）：自己的是实数，对方看见的只是皱没皱眉头 */
function stairsNums(d: DuoState, w: StairsState, role: Role): number[] {
  var knee = Math.round(w.knee * 100);
  return [Math.max(0, Math.round(((w.light - d.clock) / STAIRS_LIGHT) * 100)), role === w.arm ? (knee > 65 ? 100 : knee > 40 ? 50 : 0) : knee];
}

/** 站在缓台上（头一级都没下的不算） */
function stairsLanding(n: number): boolean {
  return n > 0 && n < STAIRS_ALL && n % STAIRS_FLIGHT === 0;
}

function stairsStep(s: LifeState, d: DuoState, w: StairsState, r: Role, out: DuoMsg[]) {
  var a = w.arm, b = lifeOther(a);
  if (d.clock - w.at[r] < STAIRS_PACE || w.n[r] >= STAIRS_ALL) return;
  if (w.sit) {
    if (r !== b) return;            // 坐着呢：什么时候起身，听靠着的
    w.sit = false;
    w.at[r] = d.clock;
    duoTell(d, null, { up: 1 }, out);
    return;
  }
  if (r === a) {
    if (w.n[a] - w.n[b] >= 2) return;
    w.n[a]++;
    w.at[a] = d.clock;
    // 差出两级，或者灯灭着往下迈：手上一紧，把 TA 拽了一下
    var jerk = w.n[a] - w.n[b] >= 2 || d.clock > w.light;
    if (jerk) {
      w.jerks++;
      w.knee = Math.min(1, w.knee + STAIRS_JERK);
    }
    duoTell(d, null, { r: a, n: w.n[a], jerk: jerk }, out);
    return;
  }
  if (w.n[b] >= w.n[a]) return;     // 下头没有人站着，不往下迈
  if (w.knee >= 1) { duoTell(d, b, { sore: 1 }, out); return; }
  var held = w.on[a] && w.on[b];
  w.n[b]++;
  w.at[b] = d.clock;
  w.knee = Math.min(1, w.knee + (held ? STAIRS_KNEE : STAIRS_WALL));
  if (!held) w.walls++;
  duoTell(d, null, { r: b, n: w.n[b], wall: !held }, out);
}

/** 点一下：靠着的拍一下手，灯亮；歇着的时候，扶着的给 TA 捶腿 */
function stairsTap(d: DuoState, w: StairsState, r: Role, out: DuoMsg[]) {
  if (r === w.arm) {
    if (!w.sit) return;
    w.rubs++;
    w.knee = Math.max(0, w.knee - STAIRS_RUB);
    duoTell(d, null, { rub: w.rubs }, out);
    return;
  }
  w.claps++;
  w.light = d.clock + STAIRS_LIGHT;
  duoTell(d, null, { clap: w.claps }, out);
}

/** 在缓台上歇一会儿：两个人都站到了才坐得下；一个缓台坐一回 */
function stairsRest(s: LifeState, d: DuoState, w: StairsState, r: Role, out: DuoMsg[]) {
  var n = w.n.qing;
  if (w.sit || n !== w.n.mei || !stairsLanding(n)) return;
  if (w.rests.length && w.rests[w.rests.length - 1].at === n) return;
  w.sit = true;
  w.light = d.clock + STAIRS_LIGHT * 2;
  stairsRemember(s, w, n);
  duoTell(d, null, { rest: w.rests[w.rests.length - 1], by: r }, out);
}

/** 第二世，第二个缓台上，还没换过 */
function stairsMaySwap(d: DuoState, w: StairsState): boolean {
  return !!d.again && !w.swapped && w.n.qing === STAIRS_FLIGHT * 2 && w.n.mei === w.n.qing;
}

/** 坐着的时候，靠着的说「换我扶你」：从这儿起换过来 */
function stairsSwap(s: LifeState, c: Content, d: DuoState, w: StairsState, r: Role, out: DuoMsg[]) {
  if (!w.sit || r === w.arm || !stairsMaySwap(d, w)) return;
  w.swapped = true;
  w.arm = r;
  w.sit = false;
  w.knee = STAIRS_SWAP_KNEE;
  w.on = { qing: false, mei: false };
  w.at = { qing: d.clock, mei: d.clock };
  w.light = d.clock + STAIRS_LIGHT;
  duoTellFull(s, c, d, out);
}

/** 坐下来说起的那件事：这一世里记住的，挑记得牢的、早的，不重样。没有记住的就不说 */
function stairsRemember(s: LifeState, w: StairsState, n: number) {
  var told = w.rests.map(function (x) { return x.title; });
  var all = s.memories.filter(function (m) { return !!m.title && m.age < 60 && told.indexOf(m.title) < 0; });
  var top = 0;
  for (var i = 0; i < all.length; i++) top = Math.max(top, all[i].vivid);
  var pick = lifePickWeighted(s, all, function (m) { return m.vivid >= top ? 3 : 1; });
  w.rests.push({ at: n, title: pick ? pick.title : "", age: pick ? Math.floor(pick.age) : 0 });
}

/** 替着动的那个 */
function stairsAuto(s: LifeState, c: Content, d: DuoState, w: StairsState, r: Role, out: DuoMsg[]) {
  var a = w.arm, b = lifeOther(a);
  if (!w.on[r]) { w.on[r] = true; duoTell(d, lifeOther(r), { r: r, on: true }, out); }
  if (d.clock < w.auto) return;
  var wait = function (t: number) { w.auto = d.clock + t * (0.8 + 0.4 * lifeRand(s)); };
  if (r === a) {
    if (w.sit) { if (d.clock - w.at[b] > 1 && w.knee > 0.1) stairsTap(d, w, a, out); wait(0.9); return; }
    // 灯灭着不往下迈；TA 皱眉头了，到缓台就让 TA 坐下
    if (w.n[a] === w.n[b] && d.clock - w.at[b] > 0.8) {
      var tired = (w.knee > 0.5 || stairsMaySwap(d, w)) && stairsLanding(w.n[a]) && !stairsRested(w);
      if (tired) stairsRest(s, d, w, a, out);
      else if (d.clock <= w.light) stairsStep(s, d, w, a, out);
      wait(0.7);
    }
    return;
  }
  if (d.clock > w.light - 1) { stairsTap(d, w, b, out); wait(0.5); return; }
  if (w.sit && stairsMaySwap(d, w)) { if (w.knee < 0.3) { stairsSwap(s, c, d, w, b, out); wait(1.2); } return; } // 歇好了，换我扶你
  if (w.sit) { if (w.knee < 0.08) { stairsStep(s, d, w, b, out); wait(0.8); } return; }
  if (w.n[a] > w.n[b]) { if (d.clock - w.at[a] > 0.8) { stairsStep(s, d, w, b, out); wait(0.7); } return; }
  if ((w.knee > 0.55 || stairsMaySwap(d, w)) && stairsLanding(w.n[b]) && !stairsRested(w)) { stairsRest(s, d, w, b, out); wait(3); }
}

function stairsRested(w: StairsState): boolean {
  return !!w.rests.length && w.rests[w.rests.length - 1].at === w.n.qing;
}
