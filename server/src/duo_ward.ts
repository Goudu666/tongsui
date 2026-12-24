// 双人戏「后半夜」（五十来岁，老人住院，两个人在病房外头的长椅上守着）：挂在主线「病房」前头。规矩和底子见 duo.ts。
//
// 手指头按着，就是醒着。人越坐越困，困到头了自己就睡过去；手一松也就合上眼，靠到对方肩膀上。再按下去就醒了。
// 按着往对方那边划一下：TA 醒着，是递一杯热水（TA 能少困一会儿）；TA 睡着了，是把衣服给 TA 盖上。自己的困，自己解不了。
// 后半夜护士出来一趟，说里头稳住了。谁醒着谁听得见；睡着的那个，得等醒着的告诉 TA。两个人都睡着了，天亮时身上多一条毯子。
//
// 上一世守过的（d.again）：上回守着的那个，这回先困、困得快；上回睡了的那个，这回撑得住。
//
// 没有要赢的。谁也没合眼、一个睡一个守、轮着来、都睡过去了，各有一句话。
//
// 服务器替着守（auto）的时候：看你困了递水，你睡着了给你盖上、硬撑着；你醒着，它自己困了就靠过来睡一会儿。

/** 从一点守到五点半，放成多少秒；天亮以后再看多久 */
var WARD_NIGHT = 42;
var WARD_DAWN = 5;
/** 一秒困多少、睡着了一秒缓过来多少、一杯水顶多少、起头就有几分困 */
var WARD_TIRE = 1 / 17;
var WARD_REST = 1 / 7;
var WARD_CUP = 0.36;
var WARD_START = 0.3;
/** 第二世：上回守着的那个起头多困几分、困得快几倍；另一个困得慢 */
var WARD_OWED = [0.2, 1.5, 0.65];
/** 松开手多久算合上眼了；睡过去以后多久才叫得醒 */
var WARD_NOD = 0.8;
var WARD_DEEP = 1.2;
/** 隔多久能再递一杯 */
var WARD_CUP_REST = 4;
/** 护士什么时候出来（一夜的几成，从、到） */
var WARD_NURSE = [0.55, 0.72];
/** 睡了多少秒以内算没合眼、多少秒以上算睡了一觉 */
var WARD_WINK = 1.6;
var WARD_SLEPT = 7;

interface WardOne {
  tired: number;
  asleep: boolean;
  /** 松开手多久了；睡下是什么时候 */
  loose: number;
  since: number;
  /** 一共睡了几秒；每一觉从什么时候到什么时候 */
  slept: number;
  naps: number[][];
  /** 身上盖着衣服；递出去几杯水、上一杯是什么时候 */
  coat: boolean;
  cups: number;
  cupAt: number;
}
interface WardState {
  phase: "night" | "dawn";
  since: number;
  qing: WardOne;
  mei: WardOne;
  /** 护士什么时候出来；谁听见了；毯子盖上了没有 */
  nurse: number;
  heard: Role[];
  came: boolean;
  blanket: boolean;
  /** 替着守的那个：什么时候递水、盖衣服 */
  auto: number;
  /** 上一世守着的那个，这回先困 */
  owed?: Role;
  tick: number;
}
interface DuoState { ward?: WardState }

function wardOne(tired: number): WardOne {
  return { tired: tired, asleep: false, loose: 0, since: 0, slept: 0, naps: [], coat: false, cups: 0, cupAt: -9 };
}

var DUO_WARD: DuoScene = {
  open: function (s, c, d) {
    d.ward = {
      phase: "night", since: 0, qing: wardOne(WARD_START + 0.15 * lifeRand(s)), mei: wardOne(WARD_START + 0.15 * lifeRand(s)),
      nurse: WARD_NIGHT * (WARD_NURSE[0] + (WARD_NURSE[1] - WARD_NURSE[0]) * lifeRand(s)), heard: [], came: false, blanket: false, auto: 3, tick: 0,
    };
    var past = againDuo(s, "ward");
    if (past) { var owed = past.kept || past.lead; d.ward.owed = owed; d.ward[owed].tired += WARD_OWED[0]; }
  },

  input: function (s, c, d, role, body, out) {
    var w = d.ward!, me = w[role];
    if (w.phase !== "night") return;
    if (typeof body.on === "boolean") {
      if (body.on && me.asleep && d.clock - me.since < WARD_DEEP) return; // 刚睡着，叫不醒
      me.loose = body.on ? 0 : Math.max(me.loose, 0.001);
      if (body.on && me.asleep) wardWake(d, w, role, out);
    }
    if (body.give) wardGive(d, w, role, out);
  },

  step: function (s, c, d, dt, out) {
    var w = d.ward!;
    if (w.phase === "dawn") return d.clock - w.since < WARD_DAWN ? null : wardHow(w);
    for (var i = 0; i < ROLES.length; i++) {
      var r = ROLES[i], one = w[r];
      if (d.auto[r]) wardAuto(s, d, w, r, out);
      if (one.asleep) {
        one.slept += dt;
        one.tired = Math.max(0, one.tired - WARD_REST * dt);
        continue;
      }
      one.tired = Math.min(1, one.tired + WARD_TIRE * (w.owed ? WARD_OWED[w.owed === r ? 1 : 2] : 1) * dt);
      if (one.loose > 0) one.loose += dt;
      if (one.loose > WARD_NOD || one.tired >= 1) {
        one.asleep = true;
        one.since = d.clock;
        one.naps.push([Math.round(d.clock * 10), 0]);
        duoTell(d, null, { r: r, asleep: true }, out);
      }
    }
    if (!w.came && d.clock >= w.nurse) wardNurse(d, w, out);
    if (w.tick++ % 3 === 0) for (var j = 0; j < ROLES.length; j++) duoTell(d, ROLES[j], { s: wardNums(d, w, ROLES[j]) }, out);
    if (d.clock < WARD_NIGHT) return null;
    for (var k = 0; k < ROLES.length; k++) wardClose(d, w[ROLES[k]]);
    w.phase = "dawn";
    w.since = d.clock;
    duoTellFull(s, c, d, out);
    return null;
  },

  full: function (s, c, d, role) {
    var w = d.ward!;
    return {
      phase: w.phase, s: wardNums(d, w, role), night: WARD_NIGHT, asleep: { qing: w.qing.asleep, mei: w.mei.asleep },
      // 睡着的时候叫人盖上的，醒了才看见
      coat: { qing: w.qing.coat, mei: w.mei.coat }, came: w.came, heard: w.heard.indexOf(role) >= 0,
      cups: { qing: w.qing.cups, mei: w.mei.cups }, blanket: w.phase === "dawn" && w.blanket,
      owed: w.owed || "",
      naps: w.phase === "dawn" ? { qing: w.qing.naps, mei: w.mei.naps } : null,
    };
  },

  /** 坐着就是了，不催 */
  owes: function () { return 0; },

  dice: function (s, c, d) {
    var w = d.ward!, x = lifeRand(s), a: Role = lifeRand(s) < 0.5 ? "qing" : "mei";
    if (w.owed) { a = w.owed; x = x < 0.25 ? x : 0.25 + (x - 0.25) * 0.8; } // 多半是上回守着的那个先睡过去
    var b = lifeOther(a);
    w.phase = "dawn";
    if (x < 0.25) { w.qing.cups = 2 + Math.floor(lifeRand(s) * 2); w.mei.cups = 2; w.heard = ["qing", "mei"]; }
    else if (x < 0.55) wardPretend(w[a], 14, 34);
    else if (x < 0.8) { wardPretend(w[a], 8, 18); wardPretend(w[b], 24, 35); }
    else { wardPretend(w[a], 16, 40); wardPretend(w[b], 20, 40); w.blanket = true; }
    if (x < 0.8 && w.heard.length === 0) w.heard = [b];
    return wardHow(w);
  },

  keep: function (s, c, d) {
    var w = d.ward!, a: Role = w.mei.slept > w.qing.slept ? "mei" : "qing", cups = w.qing.cups + w.mei.cups;
    return {
      keep: { night: WARD_NIGHT, naps: { qing: w.qing.naps, mei: w.mei.naps }, coat: { qing: w.qing.coat, mei: w.mei.coat }, cups: { qing: w.qing.cups, mei: w.mei.cups }, nurse: Math.round(w.nurse * 10), heard: w.heard, blanket: w.blanket, owed: w.owed || "" },
      words: { s: s.persons![a].name, w: s.persons![lifeOther(a)].name, n: WARD_COUNT[Math.min(cups, WARD_COUNT.length - 1)] },
    };
  },
};

var WARD_COUNT = ["零", "一", "两", "三", "四", "五", "六", "七", "八", "九", "十来"];

/** 怎么守过来的。owed：上回守着的睡了一宿，上回睡了的守着（第二世才有） */
function wardHow(w: WardState): string {
  if (w.blanket) return "blanket";
  var a = w.qing.slept, b = w.mei.slept;
  if (a < WARD_WINK && b < WARD_WINK) return "both";
  if (Math.max(a, b) < WARD_SLEPT || Math.min(a, b) >= WARD_WINK) return "turns";
  return w.owed && w[w.owed].slept >= WARD_SLEPT ? "owed" : "lean";
}

/** 几成夜了、自己困成什么样、对方困成什么样（百分之一）：对方犯困，边上的人看得出来 */
function wardNums(d: DuoState, w: WardState, role: Role): number[] {
  return [Math.min(100, Math.round((d.clock / WARD_NIGHT) * 100)), Math.round(w[role].tired * 100), Math.round(w[lifeOther(role)].tired * 100)];
}

function wardClose(d: DuoState, one: WardOne) {
  if (one.asleep) one.naps[one.naps.length - 1][1] = Math.round(d.clock * 10);
}

function wardWake(d: DuoState, w: WardState, r: Role, out: DuoMsg[]) {
  var one = w[r];
  wardClose(d, one);
  one.asleep = false;
  one.loose = 0;
  duoTell(d, null, { r: r, asleep: false }, out);
}

/** 往对方那边划一下：醒着的递水，睡着的盖衣服 */
function wardGive(d: DuoState, w: WardState, r: Role, out: DuoMsg[]) {
  var o = lifeOther(r), me = w[r], ta = w[o];
  if (me.asleep) return;
  if (ta.asleep) {
    if (ta.coat) return;
    ta.coat = true;
    duoTell(d, null, { r: r, coat: o }, out);
    return;
  }
  if (d.clock - me.cupAt < WARD_CUP_REST) return;
  me.cupAt = d.clock;
  me.cups++;
  ta.tired = Math.max(0, ta.tired - WARD_CUP);
  duoTell(d, null, { r: r, cup: me.cups }, out);
}

/** 护士出来一趟：醒着的听得见，睡着的听不见；都睡着了，盖上一条毯子 */
function wardNurse(d: DuoState, w: WardState, out: DuoMsg[]) {
  w.came = true;
  for (var i = 0; i < ROLES.length; i++) {
    if (w[ROLES[i]].asleep) { duoTell(d, ROLES[i], { hush: 1 }, out); continue; }
    w.heard.push(ROLES[i]);
    duoTell(d, ROLES[i], { nurse: 1 }, out);
  }
  if (w.heard.length === 0) w.blanket = true;
}

/** 掷出来的那一觉 */
function wardPretend(one: WardOne, from: number, to: number) {
  one.slept = to - from;
  one.naps = [[from * 10, to * 10]];
  one.coat = true;
}

/** 替着守的那个 */
function wardAuto(s: LifeState, d: DuoState, w: WardState, r: Role, out: DuoMsg[]) {
  var me = w[r], ta = w[lifeOther(r)];
  if (me.asleep) {
    // 缓过来了就醒；对方也睡着了，它睡得浅，先醒
    if (d.clock - me.since > WARD_DEEP && me.tired < (ta.asleep ? 0.45 : 0.12)) wardWake(d, w, r, out);
    return;
  }
  if (me.tired > 0.86 && !ta.asleep && me.loose === 0) me.loose = 0.001;       // 你醒着，它就放心睡
  if (ta.asleep && me.tired > 0.9 && d.clock - ta.since < 12) me.tired = 0.9;   // 你睡着了，它硬撑着
  if (d.clock < w.auto) return;
  if (ta.asleep ? !ta.coat && d.clock - ta.since > 1.5 : ta.tired > 0.62) {
    w.auto = d.clock + 4 + 3 * lifeRand(s);
    wardGive(d, w, r, out);
  }
}
