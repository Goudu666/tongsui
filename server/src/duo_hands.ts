// 双人戏「头一回牵手」（二十来岁，夜里往回走）：两个人各管自己那只手。规矩和底子见 duo.ts。
//
// 走着     手指头按住往中间挪，手就往那边伸；松开，手自己慢慢收回来。对方那只伸到哪儿，看得见。
//          路灯隔一盏坏一盏：走到亮的底下，谁的手还伸着，就自己缩回去（记一回）。黑的地方再接着来。
//          头一回碰上只是手背蹭了一下，两只手都弹开；再碰上，两个人都别动，挨够一会儿，就牵上了。
//          谁都能伸过当中去够对方，也能等着对方来。
// 牵着     两根手指头都按着，就是牵着。没有要做的事；手指头动一动是捏 TA 一下，TA 手里震一下。走到楼门口也没人叫松。谁先抬手，戏就在那儿完；谁都不抬，就走过了头。
//
// 上一世牵过的（d.again）：亮的那盏一闪一闪的，要坏不坏。走到底下，两只手都没缩，它就灭了，接着就是一段黑路。
//
// 服务器替着动（auto）的时候：趁黑一点一点往前伸，见亮就收，偶尔收慢了；你伸过来它就迎上来，牵上以后不先松。

/** 黑的一段走多久（从、到）、亮的一段走多久 */
var HANDS_DARK = [5, 8];
var HANDS_LIT = 2.6;
/** 走到亮处以后这么一会儿还不算（手还没来得及收，网络也要走一趟） */
var HANDS_MERCY = 0.7;
/** 第二世：走到要坏的那盏底下，等多久看两只手都在不在 */
var HANDS_FLICKER = 1.5;
/** 手伸到哪儿以内，灯底下也看不出来 */
var HANDS_SAFE = 0.45;
/** 手最远伸到哪儿（1 是两个人正当中） */
var HANDS_REACH = 1.6;
/** 两只手加起来伸够这么多就碰上了；要挨多久才算牵上 */
var HANDS_MEET = 1.9;
var HANDS_HOLD = 1.5;
/** 头一回蹭着以后，多久走到亮的底下 */
var HANDS_SOON = 0.8;
/** 没按着的手一秒收回来多少；弹开、缩回去以后多久不听使唤 */
var HANDS_BACK = 0.4;
var HANDS_STUN = 0.8;
/** 牵上以后走多久到楼门口、再走多久算走过了头；手滑了一下，这么久之内按回来不算松 */
var HANDS_DOOR = 12;
var HANDS_PAST = 9;
var HANDS_SLIP = 1.2;
/** 替着动的那只：一秒伸多少、收多少、见亮收慢了的机会 */
var HANDS_AUTO_OUT = 0.34;
var HANDS_AUTO_IN = 1.5;
var HANDS_AUTO_SLOW = 0.18;
/** 捏一下：隔多久才能再捏；替着动的那只隔多久捏回来 */
var HANDS_SQUEEZE = 0.5;
var HANDS_AUTO_BACK = 0.9;

interface HandsState {
  phase: "walk" | "hold";
  /** 手伸到哪儿：0 垂在自己身边，1 是两个人正当中，再多就伸到对方那边去了 */
  at: { [R in Role]: number };
  down: { [R in Role]?: boolean };
  /** 弹开以后到钟上什么时候才听使唤 */
  stun: { [R in Role]: number };
  lit: boolean;
  /** 上一回变亮、变黑是什么时候；下一回是什么时候 */
  turned: number;
  next: number;
  /** 叫灯照回去几回 */
  shy: { [R in Role]: number };
  /** 手背碰过没有；这一回挨了多久 */
  touched: boolean;
  near: number;
  /** 牵上的那一下，谁伸得更远；牵了多久；到楼门口没有；松开多久了 */
  first: Role | null;
  held: number;
  door: boolean;
  loose: { [R in Role]: number };
  /** 替着动的那只这回收慢了 */
  slow: boolean;
  /** 捏了几下、上一下是什么时候；替着动的那只什么时候捏回来（0 不欠） */
  squeeze: { [R in Role]: number };
  squeezed: { [R in Role]: number };
  back: number;
  /** 走过去就灭了的灯有几盏（第二世才有） */
  blown?: number;
}
interface DuoState { hands?: HandsState }

var DUO_HANDS: DuoScene = {
  open: function (s, c, d) {
    d.hands = {
      phase: "walk", at: { qing: 0, mei: 0 }, down: {}, stun: { qing: 0, mei: 0 }, lit: false, turned: 0, next: HANDS_DARK[1],
      shy: { qing: 0, mei: 0 }, touched: false, near: 0, first: null, held: 0, door: false, loose: { qing: 0, mei: 0 }, slow: false,
      squeeze: { qing: 0, mei: 0 }, squeezed: { qing: -9, mei: -9 }, back: 0,
    };
  },

  input: function (s, c, d, role, body, out) {
    var h = d.hands!;
    if (body.down === false) {
      delete h.down[role];
      duoTell(d, lifeOther(role), { r: role, down: false }, out);
      return;
    }
    if (h.phase === "hold") {
      if (body.down === true && !h.down[role]) {
        h.down[role] = true;
        duoTell(d, lifeOther(role), { r: role, down: true }, out);
      }
      if (body.squeeze) handsSqueeze(d, h, role, out);
      return;
    }
    var p = Number(body.p);
    if (!isFinite(p) || d.clock < h.stun[role]) return;
    h.at[role] = lifeClamp(p / 100, 0, HANDS_REACH);
    h.down[role] = true;
    duoTell(d, lifeOther(role), { r: role, p: Math.round(h.at[role] * 100), down: true }, out);
  },

  step: function (s, c, d, dt, out) {
    var h = d.hands!;
    if (h.phase === "walk") { handsWalk(s, c, d, h, dt, out); return null; }
    var i: number, r: Role;
    for (i = 0; i < ROLES.length; i++) {
      r = ROLES[i];
      h.loose[r] = h.down[r] || d.auto[r] ? 0 : h.loose[r] + dt;
    }
    if (h.loose.qing > HANDS_SLIP || h.loose.mei > HANDS_SLIP) return handsHow(h);
    if (h.loose.qing === 0 && h.loose.mei === 0) h.held += dt;
    if (h.back && d.clock >= h.back) {
      h.back = 0;
      for (i = 0; i < ROLES.length; i++) if (d.auto[ROLES[i]]) handsSqueeze(d, h, ROLES[i], out);
    }
    if (!h.door && h.held >= HANDS_DOOR) {
      h.door = true;
      duoTell(d, null, { door: 1 }, out);
    }
    return h.held >= HANDS_DOOR + HANDS_PAST ? handsHow(h) : null;
  },

  full: function (s, c, d, role) {
    var h = d.hands!;
    return {
      phase: h.phase, at: { qing: Math.round(h.at.qing * 100), mei: Math.round(h.at.mei * 100) }, down: { qing: !!h.down.qing || !!d.auto.qing, mei: !!h.down.mei || !!d.auto.mei },
      lit: h.lit, next: handsNext(d, h), touched: h.touched, held: Math.round(h.held * 10) / 10, door: h.door,
    };
  },

  owes: function (d, role) {
    var h = d.hands!;
    return h.phase === "walk" && h.at[role] < HANDS_SAFE ? d.clock - d.moved[role] : 0;
  },

  dice: function (s, c, d) {
    var h = d.hands!, x = lifeRand(s);
    if (h.phase === "walk") {
      h.first = lifeRand(s) < 0.5 ? "qing" : "mei";
      h.shy = { qing: Math.floor(lifeRand(s) * 3), mei: Math.floor(lifeRand(s) * 3) };
      h.held = x < 0.4 ? HANDS_DOOR + HANDS_PAST : HANDS_DOOR + 1 + Math.floor(lifeRand(s) * 6);
      h.door = true;
      h.loose[lifeRand(s) < 0.5 ? "qing" : "mei"] = HANDS_SLIP;
      if (d.again && lifeRand(s) < 0.6) h.blown = 1;
    }
    return handsHow(h);
  },

  keep: function (s, c, d) {
    var h = d.hands!, lamps = h.shy.qing + h.shy.mei;
    var let_go: Role = h.loose.mei > h.loose.qing ? "mei" : "qing";
    return {
      keep: { secs: Math.round(h.held), first: h.first, squeeze: { qing: h.squeeze.qing, mei: h.squeeze.mei }, shy: { qing: h.shy.qing, mei: h.shy.mei }, blown: h.blown || 0, past: h.held >= HANDS_DOOR + HANDS_PAST },
      words: { c: s.persons![let_go].name, o: s.persons![lifeOther(let_go)].name, n: HANDS_COUNT[Math.min(lamps, HANDS_COUNT.length - 1)] },
    };
  },
};

var HANDS_COUNT = ["零", "一", "两", "三", "四", "五", "六", "七", "八", "九", "十来"];

/** 怎么成的：走到灯底下谁也没缩、灯自己灭了的先算（第二世才有）；再是走过了头的；没走过头、一路叫灯照回去好几回的是一种；再看松手的时候到没到楼门口 */
function handsHow(h: HandsState): string {
  if (h.blown) return "dark";
  if (h.held >= HANDS_DOOR + HANDS_PAST) return "past";
  if (h.shy.qing + h.shy.mei >= 3) return "lamps";
  return h.door ? "door" : "short";
}

function handsWalk(s: LifeState, c: Content, d: DuoState, h: HandsState, dt: number, out: DuoMsg[]) {
  var i: number, r: Role;
  if (d.clock >= h.next) {
    h.lit = !h.lit;
    h.turned = d.clock;
    h.next = d.clock + (h.lit ? HANDS_LIT : HANDS_DARK[0] + lifeRand(s) * (HANDS_DARK[1] - HANDS_DARK[0]));
    h.slow = h.lit && lifeRand(s) < HANDS_AUTO_SLOW;
    duoTell(d, null, { lit: h.lit ? 1 : 0, next: handsNext(d, h) }, out);
  }
  for (i = 0; i < ROLES.length; i++) {
    r = ROLES[i];
    if (d.auto[r]) handsAuto(d, h, r, dt, out);
    else if (!h.down[r] && h.at[r] > 0) h.at[r] = Math.max(0, h.at[r] - HANDS_BACK * dt);
  }
  if (h.lit) {
    h.near = 0;
    if (d.clock - h.turned < (d.again ? HANDS_FLICKER : HANDS_MERCY)) return;
    if (d.again && h.at.qing > HANDS_SAFE && h.at.mei > HANDS_SAFE) { // 谁也没缩：灯先撑不住了
      h.lit = false;
      h.touched = true;
      h.blown = (h.blown || 0) + 1;
      h.turned = d.clock;
      h.next = d.clock + HANDS_DARK[1];
      duoTell(d, null, { lit: 0, blown: h.blown, next: handsNext(d, h) }, out);
      return;
    }
    for (i = 0; i < ROLES.length; i++) {
      r = ROLES[i];
      if (h.at[r] <= HANDS_SAFE) continue;
      h.shy[r]++;
      handsOff(d, h, r, 0);
      duoTell(d, null, { shy: r }, out);
    }
    return;
  }
  if (h.at.qing + h.at.mei < HANDS_MEET) { h.near = Math.max(0, h.near - dt * 2); return; }
  if (!h.touched) { // 头一回只是蹭了一下
    h.touched = true;
    h.next = Math.min(h.next, d.clock + HANDS_SOON); // 刚蹭着，就走到了亮的底下
    handsOff(d, h, "qing", 0.5);
    handsOff(d, h, "mei", 0.5);
    duoTell(d, null, { touch: 1, next: handsNext(d, h) }, out);
    return;
  }
  h.near += dt;
  if (h.near < HANDS_HOLD) return;
  h.first = h.at.qing > h.at.mei + 0.05 ? "qing" : h.at.mei > h.at.qing + 0.05 ? "mei" : null;
  h.phase = "hold";
  for (i = 0; i < ROLES.length; i++) h.down[ROLES[i]] = true;
  duoTellFull(s, c, d, out);
}

/** 离下一回变亮、变黑还有几秒：前头那盏灯，屏幕上看得见它过来 */
function handsNext(d: DuoState, h: HandsState): number {
  return Math.round(Math.max(0, h.next - d.clock) * 10) / 10;
}

/** 手缩回去、弹开：手指头得重新按 */
function handsOff(d: DuoState, h: HandsState, r: Role, to: number) {
  h.at[r] = to;
  delete h.down[r];
  h.stun[r] = d.clock + HANDS_STUN;
}

/** 捏 TA 一下 */
function handsSqueeze(d: DuoState, h: HandsState, r: Role, out: DuoMsg[]) {
  if (d.clock - h.squeezed[r] < HANDS_SQUEEZE || !h.down[r] && !d.auto[r]) return;
  h.squeezed[r] = d.clock;
  h.squeeze[r]++;
  duoTell(d, null, { squeeze: r }, out);
  if (d.auto[lifeOther(r)] && !d.auto[r]) h.back = d.clock + HANDS_AUTO_BACK;
}

/** 替着动的那只手 */
function handsAuto(d: DuoState, h: HandsState, r: Role, dt: number, out: DuoMsg[]) {
  if (d.clock < h.stun[r]) return;
  var o = lifeOther(r), was = h.at[r];
  var dark = d.clock - h.turned;
  var goal = h.lit ? 0.2 : Math.min(0.72, 0.1 + dark * 0.14); // 越走越往外伸一点，停在差一拳的地方
  if (!h.lit && h.at[o] >= 0.75) goal = Math.min(HANDS_REACH, HANDS_MEET + 0.03 - h.at[o]); // 你伸过来了，迎上去
  if (h.lit && h.slow) goal = was;
  if (h.lit && d.again && h.at[o] > HANDS_SAFE) goal = Math.max(was, 0.7); // 你没缩，它也不缩
  var step = (goal < was ? HANDS_AUTO_IN : HANDS_AUTO_OUT) * dt;
  h.at[r] = was + lifeClamp(goal - was, -step, step);
  if (Math.round(was * 100) !== Math.round(h.at[r] * 100)) duoTell(d, null, { r: r, p: Math.round(h.at[r] * 100), down: true }, out);
}
