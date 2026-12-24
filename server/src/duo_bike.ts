// 双人戏「骑车过桥」（十二岁，挂在主线「过桥」上）：一个蹬，一个坐后座，到了桥当中换过来。规矩和底子见 duo.ts。
//
// 上桥     蹬车的左一脚右一脚换着踩；同一只脚连踩两下是踩空，车一晃。后座上的管平衡：手指头往哪边拖，身子就往哪边歪，
//          把车正回来。车越慢越晃。歪过了头，脚点地停一下，接着走。后座上的也能跳下来推，推着快，坐着不出力。
// 桥当中   换人蹬。
// 下桥     不用踩了，越滑越快。前头那个管捏不捏闸，后头那个照样管平衡；谁都能喊。冲得太快又歪过了头，就连人带车躺下。
//
// 上一世骑过的（d.again）：下桥那段有一道坎，两个人心里都有数。过坎的时候两个人都喊着，车就飞过去；没喊齐，颠一下歪一下，捏着闸歪得少。
//
// 服务器替着动（auto）的时候：蹬的有一脚没一脚地踩，偶尔踩空；坐的慢半拍往回正；坐后座的看车快不动了就跳下来推。

/** 上坡、下坡各多长；换人用多久 */
var BIKE_UP = 20;
var BIKE_DOWN = 26;
var BIKE_SWAP = 2.8;
/** 一脚添多少速度、推一下添多少、最快多快；坐着人、没坐人一秒掉多少 */
var BIKE_STEP = 0.34;
var BIKE_PUSH = 0.30;
var BIKE_FAST = 1.7;
var BIKE_DRAG = 0.5;
var BIKE_HEAVY = 0.16;
/** 下坡一秒快多少、最快多快、捏着闸往多慢去、这么快歪过了头就是摔 */
var BIKE_ROLL = 0.55;
var BIKE_ROLL_FAST = 3.4;
var BIKE_BRAKE = 1.2;
var BIKE_CRASH = 1.9;
/** 歪：自己越歪越歪、风和石子推多少、后座能拽回来多少 */
var BIKE_FALL = 0.7;
var BIKE_GUST = 0.32;
var BIKE_HAUL = 1.7;
/** 脚点地、摔了各停多久 */
var BIKE_REST = 1.1;
var BIKE_HURT = 2.6;
/** 替着蹬的几秒一脚、踩空的机会；替着坐的慢多少 */
var BIKE_AUTO_STEP = 0.36;
var BIKE_AUTO_SLIP = 0.05;
var BIKE_AUTO_LAG = 3.2;
/** 第二世才有的那道坎：下桥第几米；颠一下歪多少，捏着闸的时候歪多少；飞过去快多少 */
var BIKE_BUMP = 15;
var BIKE_JOLT = [0.4, 0.15];
var BIKE_HOP = 0.5;
/** 隔几跳发一回车到了哪儿 */
var BIKE_EVERY = 2;

interface BikeState {
  phase: "up" | "swap" | "down";
  /** 这一段走了多远（米） */
  pos: number;
  v: number;
  /** 歪了多少（-1 到 1，正的往右）；后座往哪边使劲；风往哪边推、什么时候变 */
  tilt: number;
  lean: number;
  gust: number;
  gustAt: number;
  /** 上一脚是哪只（-1 还没踩） */
  foot: number;
  /** 后座上的跳下来了没有；下来走了多远 */
  off: boolean;
  offFor: number;
  brake: boolean;
  /** 捏着闸滑了多久、喊着没有、喊了多久 */
  braked: number;
  yell: { [R in Role]?: boolean };
  yelled: { [R in Role]: number };
  /** 到钟上什么时候才接着走（脚点地、换人、摔了） */
  rest: number;
  slips: number;
  dabs: number;
  crash: boolean;
  /** 前头还有那道坎；两个人一块儿飞过去了 */
  bump?: boolean;
  hopped?: boolean;
  tick: number;
  autoStep: number;
  autoOff: boolean;
  /** 上坡蹬不动已经多久了 */
  stuck: number;
}
interface DuoState { bike?: BikeState }

/** 这会儿谁蹬车：上桥是 lead，过了桥当中换过来 */
function bikeRider(d: DuoState): Role {
  return d.bike!.phase === "up" ? d.lead : lifeOther(d.lead);
}

var DUO_BIKE: DuoScene = {
  open: function (s, c, d) {
    d.bike = {
      phase: "up", pos: 0, v: 0, tilt: 0, lean: 0, gust: 0, gustAt: 2, foot: -1, off: false, offFor: 0, brake: false, braked: 0,
      yell: {}, yelled: { qing: 0, mei: 0 }, rest: 0, slips: 0, dabs: 0, crash: false, tick: 0, autoStep: 0.6, autoOff: lifeRand(s) < 0.25, stuck: 0,
    };
    if (d.again) d.bike.bump = true;
  },

  input: function (s, c, d, role, body, out) {
    var b = d.bike!;
    var mine = bikeRider(d) === role;
    if (b.phase === "down" && typeof body.yell === "boolean") {
      if (!!b.yell[role] === body.yell) return;
      b.yell[role] = body.yell;
      duoTell(d, lifeOther(role), { r: role, yell: body.yell }, out);
      return;
    }
    if (mine) {
      if (b.phase === "up" && (body.foot === 0 || body.foot === 1)) bikeStep(d, b, role, body.foot, out);
      if (b.phase === "down" && typeof body.brake === "boolean" && b.brake !== body.brake) {
        b.brake = body.brake;
        duoTell(d, lifeOther(role), { r: role, brake: b.brake }, out);
      }
      return;
    }
    if (typeof body.lean === "number" && isFinite(body.lean)) {
      b.lean = lifeClamp(body.lean / 100, -1, 1);
      duoTell(d, lifeOther(role), { r: role, lean: Math.round(b.lean * 100) }, out);
    }
    if (b.phase !== "up") return;
    if (typeof body.off === "boolean" && body.off !== b.off) bikeOff(d, b, role, body.off, out);
    if (body.push && b.off && d.clock >= b.rest) {
      b.v = Math.min(BIKE_FAST, b.v + BIKE_PUSH);
      duoTell(d, null, { r: role, push: 1 }, out);
    }
  },

  step: function (s, c, d, dt, out) {
    var b = d.bike!;
    if (b.phase === "swap") {
      if (d.clock < b.rest) return null;
      b.phase = "down";
      b.pos = 0;
      b.v = 0.8;
      b.lean = b.tilt = b.gust = 0;
      b.gustAt = d.clock + 1.5;
      d.moved = { qing: d.clock, mei: d.clock };
      duoTellFull(s, c, d, out);
      return null;
    }
    if (d.clock < b.rest) return null;
    if (b.crash) return bikeHow(b); // 躺够了
    bikeAuto(s, d, b, dt, out);
    // 走
    if (b.phase === "up") {
      b.v = Math.max(0, b.v - (BIKE_DRAG + (b.off ? 0 : BIKE_HEAVY)) * dt);
      if (b.off) b.offFor += b.v * dt;
    } else {
      b.v = b.brake ? Math.max(BIKE_BRAKE, b.v - 1.6 * dt) : Math.min(BIKE_ROLL_FAST, b.v + BIKE_ROLL * dt);
      if (b.brake) b.braked += dt;
      for (var i = 0; i < ROLES.length; i++) if (b.yell[ROLES[i]]) b.yelled[ROLES[i]] += dt;
    }
    b.pos += b.v * dt;
    if (b.bump && b.phase === "down" && b.pos >= BIKE_BUMP) bikeBump(d, b, out);
    // 歪：慢了晃，太快了也晃；有人在后头推着就稳
    if (d.clock >= b.gustAt) {
      b.gust = (lifeRand(s) < 0.5 ? -1 : 1) * (0.4 + 0.6 * lifeRand(s)) * BIKE_GUST;
      b.gustAt = d.clock + 1.1 + lifeRand(s) * 1.6;
    }
    var shaky = b.v < 0.15 ? 0.2 : b.phase === "up" ? 1.3 - 0.5 * b.v : 0.6 + 0.16 * b.v;
    if (b.off) shaky *= 0.35;
    b.tilt += (b.tilt * BIKE_FALL * shaky + b.gust * shaky + (b.off ? -b.tilt : b.lean) * BIKE_HAUL * (b.v < 0.15 ? 0.3 : 1)) * dt;
    if (Math.abs(b.tilt) >= 1) bikeOver(d, b, out);
    if (b.tick++ % BIKE_EVERY === 0) duoTell(d, null, { s: bikeNums(b) }, out);
    if (b.phase === "up" && b.pos >= BIKE_UP) {
      b.phase = "swap";
      b.rest = d.clock + BIKE_SWAP;
      b.off = false;
      b.v = b.tilt = b.lean = 0;
      duoTellFull(s, c, d, out);
      return null;
    }
    return b.phase === "down" && b.pos >= BIKE_DOWN ? bikeHow(b) : null;
  },

  full: function (s, c, d, role) {
    var b = d.bike!;
    return {
      phase: b.phase, rider: b.phase === "up" ? d.lead : lifeOther(d.lead), s: bikeNums(b), foot: b.foot, off: b.off, brake: b.brake,
      up: BIKE_UP, down: BIKE_DOWN, crash: b.crash, bump: b.bump ? BIKE_BUMP : 0, yell: { qing: !!b.yell.qing, mei: !!b.yell.mei },
    };
  },

  /** 只等蹬车的（下坡不用等谁：车自己会走） */
  owes: function (d, role) {
    var b = d.bike!;
    return b.phase === "up" && bikeRider(d) === role && !b.off ? d.clock - d.moved[role] : 0;
  },

  dice: function (s, c, d) {
    var b = d.bike!, x = lifeRand(s), y = lifeRand(s);
    b.phase = "down";
    b.hopped = !!b.bump && x >= 0.12 && lifeRand(s) < 0.5;
    if (x < 0.12) b.crash = true;
    else if (x < 0.4) { b.offFor = BIKE_UP; }
    else if (x < 0.6) b.braked = 9;
    else if (x < 0.8) b.dabs = 1 + Math.floor(y * 3);
    return bikeHow(b);
  },

  keep: function (s, c, d) {
    var b = d.bike!;
    var yell = { qing: Math.round(b.yelled.qing), mei: Math.round(b.yelled.mei) };
    return {
      keep: { dabs: b.dabs, slips: b.slips, off: Math.round(b.offFor), yell: yell, crash: b.crash, hop: !!b.hopped },
      words: { n: BIKE_COUNT[Math.min(b.dabs, BIKE_COUNT.length - 1)] },
    };
  },
};

var BIKE_COUNT = ["零", "一", "两", "三", "四", "五", "六", "好几"];

/** 怎么成的：摔了 / 一块儿喊着飞过那道坎 / 上桥多半是推上去的 / 脚点过地 / 下桥捏着闸 / 一口气下来的 */
function bikeHow(b: BikeState): string {
  if (b.crash) return "crash";
  if (b.hopped) return "hop";
  if (b.offFor > BIKE_UP * 0.4) return "push";
  if (b.dabs > 0) return "dab";
  return b.braked > 2 ? "brake" : "fly";
}

/** 车到了哪儿：走了多远（厘米）、多快、歪多少、后座往哪边使劲（都是百分之一） */
function bikeNums(b: BikeState): number[] {
  return [Math.round(b.pos * 100), Math.round(b.v * 100), Math.round(b.tilt * 100), Math.round(b.lean * 100)];
}

function bikeStep(d: DuoState, b: BikeState, role: Role, foot: number, out: DuoMsg[]) {
  if (d.clock < b.rest) return;
  var slip = b.foot === foot;
  b.foot = foot;
  if (slip) {
    b.slips++;
    b.v *= 0.7;
    b.tilt = lifeClamp(b.tilt + (foot ? 0.2 : -0.2), -0.95, 0.95);
  } else b.v = Math.min(BIKE_FAST, b.v + BIKE_STEP);
  duoTell(d, null, slip ? { r: role, foot: foot, slip: 1 } : { r: role, foot: foot }, out);
}

function bikeOff(d: DuoState, b: BikeState, role: Role, off: boolean, out: DuoMsg[]) {
  b.off = off;
  b.lean = 0;
  duoTell(d, null, { r: role, off: off }, out);
}

/** 过那道坎：两个人都喊着，车离了地；不然颠一下 */
function bikeBump(d: DuoState, b: BikeState, out: DuoMsg[]) {
  b.bump = false;
  b.hopped = !!b.yell.qing && !!b.yell.mei;
  if (b.hopped) { b.v = Math.min(BIKE_ROLL_FAST, b.v + BIKE_HOP); b.tilt *= 0.3; }
  else b.tilt = lifeClamp(b.tilt + (b.tilt < 0 || b.tilt === 0 && b.gust < 0 ? -1 : 1) * BIKE_JOLT[b.brake ? 1 : 0], -0.95, 0.95);
  duoTell(d, null, { bump: b.hopped ? 1 : 0 }, out);
}

/** 歪过了头：慢的时候脚一点地，下坡冲得快就摔了 */
function bikeOver(d: DuoState, b: BikeState, out: DuoMsg[]) {
  var side = b.tilt > 0 ? 1 : -1;
  b.crash = b.phase === "down" && b.v > BIKE_CRASH;
  if (!b.crash) b.dabs++;
  b.rest = d.clock + (b.crash ? BIKE_HURT : BIKE_REST);
  b.v = b.phase === "down" ? 0.8 : 0;
  b.tilt = b.gust = 0;
  b.gustAt = b.rest + 1;
  duoTell(d, null, b.crash ? { crash: side } : { dab: side }, out);
}

/** 服务器替着蹬、替着坐 */
function bikeAuto(s: LifeState, d: DuoState, b: BikeState, dt: number, out: DuoMsg[]) {
  var rider = bikeRider(d), seat = lifeOther(rider);
  if (d.auto[rider] && b.phase === "up" && d.clock >= b.autoStep) {
    b.autoStep = d.clock + BIKE_AUTO_STEP * (0.85 + 0.3 * lifeRand(s));
    bikeStep(d, b, rider, lifeRand(s) < BIKE_AUTO_SLIP ? Math.max(0, b.foot) : b.foot === 0 ? 1 : 0, out);
  }
  // 那道坎快到了：替着的那个也张嘴
  if (d.again && b.phase === "down") for (var i = 0; i < ROLES.length; i++) {
    var r = ROLES[i], near = b.pos > BIKE_BUMP - 3.5 && b.pos < BIKE_BUMP + 1.5;
    if (!d.auto[r] || !!b.yell[r] === near) continue;
    b.yell[r] = near;
    duoTell(d, lifeOther(r), { r: r, yell: near }, out);
  }
  if (!d.auto[seat]) return;
  b.stuck = b.phase === "up" && b.v < 0.55 ? b.stuck + dt : 0;
  if (b.phase === "up" && !b.off && (b.autoOff && b.pos > 3 || b.stuck > 4)) bikeOff(d, b, seat, true, out); // 这一位热心，或者前头蹬不动了：下来推
  if (b.off) {
    if (b.tick % 5 === 0) { b.v = Math.min(BIKE_FAST, b.v + BIKE_PUSH); duoTell(d, null, { r: seat, push: 1 }, out); }
    return;
  }
  var want = lifeClamp(-b.tilt * 1.5 - b.gust * 0.7, -1, 1);
  b.lean += (want - b.lean) * Math.min(1, BIKE_AUTO_LAG * dt);
}
