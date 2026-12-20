// 「一个人过」的对门：电脑陪着过的那个人（安装包里的单机，2026-11-28）。
// 网页版（web/local.js）在浏览器里跑这同一个人；这里把它搬进服务器的房间，手机上不用配对码也能从投胎过到结局。
// 规则一行不改：TA 走的是和真人一样的消息（MOVE / ACT / CHOOSE / PASS / ROLL / AGAIN），经 main.ts 的 roomHandle 处理。
// TA 只在真人在房间里时动（人走了，房间停着等人），不进存档：房间重新拉起来，TA 从头想。
//
// 性子（从 tools/playthrough.mjs「认真的人」改来，只管一个座位）：
//   先赶主线、再上学上班、再看命运今天准备的事，饿了吃困了睡；
//   你在做正经事，TA 多半过来一起（搭伴）；不然朝下一道关使劲，心情差了先玩。
//   事件里看完字再选，默契越高越可能和你想到一块儿去，但到不了九成（各走各的那一半玩法得留着）。

var PAL_NAME = "阿蘅";
/** 电脑对门在存档里的「用户 id」：不是 Nakama 的真用户，进不了房间，也收不到通知 */
var PAL_USER_PREFIX = "pal:";
var PAL_SLOT_IDS = ["morning", "am", "pm", "evening", "night"];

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
  /** 上回写信是哪一天（分在两片的那几年：收到信隔天回一封，好些天没写也写一封） */
  letterTurn?: number;
}

interface PalPlan {
  why: string;
  pass?: boolean;
  spot?: Spot;
  act?: { id: string } | Action;
  walkTo?: [number, number];
  linger?: boolean;
  quick?: boolean;
  sent?: boolean;
}

interface PalOp { op: number; body: any }

/** 电脑走在路上看见你做正经事，哪几种打算可以改成过去陪你（见 palStep） */
var PAL_YIELDS: { [why: string]: boolean } = { grow: true, fun: true, variety: true };

function palUserId(lifelineId: string): string {
  return PAL_USER_PREFIX + lifelineId;
}

function palIsUser(userId: string | null | undefined): boolean {
  return !!userId && userId.indexOf(PAL_USER_PREFIX) === 0;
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
    if (!z || (z.owner && z.owner !== role)) continue;
    var sc = palSceneOf(c, sp.scene);
    if (!sc || worldSceneLock(s, c, sc, role)) continue;
    var act = worldPickAction(s, c, role, sp).act;
    if (!act || worldCanAct(s, c, role, sp.id, true)) continue;
    if (test(act, sp)) out.push({ spot: sp, act: act });
  }
  return out;
}

function palNearest(list: { spot: Spot; act: Action }[], a: Actor): { spot: Spot; act: Action } | null {
  var best: { spot: Spot; act: Action } | null = null, bd = Infinity;
  for (var i = 0; i < list.length; i++) {
    var o = list[i];
    var d = Math.abs(o.spot.at[0] - a.x) + (o.spot.at[1] === a.y ? 0 : 3000);
    if (d < bd) { bd = d; best = o; }
  }
  return best;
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
  return palNearest(same, s.world!.actors[me]!);
}

function palDecide(pal: PalState, s: LifeState, c: Content): PalPlan {
  var role = pal.role, w = s.world!, p = s.persons![role], a = w.actors[role]!;
  // 1. 纸带上的下一件事（主线）
  var ids = [w.fate.mirror, w.fate[role]];
  for (var i = 0; i < ids.length; i++) {
    var id0 = ids[i];
    if (!id0 || w.done.indexOf(id0) >= 0) continue;
    var st = storyFindEvent(c, id0);
    if (!st) continue;
    if (PAL_SLOT_IDS.indexOf(st.slot) === w.slot) {
      var here = palSceneAt(c, a.y);
      if (here && here.id === st.scene) return { pass: true, why: "story-wait" };
      var sc = palSceneOf(c, st.scene);
      if (!sc) continue;
      var tgt: [number, number] = [sc.width / 2, sc.floors[sc.floors.length - 1]];
      for (var si = 0; si < c.map.spots.length; si++) {
        var sp0 = c.map.spots[si];
        var z0 = palZoneOf(c, sp0.zone);
        if (sp0.scene === st.scene && !(z0 && z0.owner)) { tgt = sp0.at; break; }
      }
      return { walkTo: tgt, why: "story" };
    }
  }
  // 2. 日程（上学、上班）
  var d = worldDutyOpen(s, c, role);
  if (d && w.slot >= worldDutySlots(d)[0]) {
    var dsp = palSpotOf(c, d.spot);
    if (dsp) return { spot: dsp, act: { id: "duty" }, why: "duty" };
  }
  // 3. 命运今天准备的事：过去看看
  var fates = [w.fate.mirror, w.fate[role]];
  for (var j = 0; j < fates.length; j++) {
    var id = fates[j];
    if (!id || w.done.indexOf(id) >= 0 || storyFindEvent(c, id)) continue;
    var fe = palEvent(c, id);
    if (!fe || !fe.where || !fe.hint || pal.tried[id + ":" + w.slot]) continue;
    var z = palZoneOf(c, fe.where);
    if (!z || (z.owner && z.owner !== role)) continue;
    var zsc = palSceneOf(c, z.scene);
    if (!zsc || worldSceneLock(s, c, zsc, role)) continue;
    if (fe.when && !(fe.when[0] < SLOTS[w.slot][1] && fe.when[1] > SLOTS[w.slot][0])) continue;
    pal.tried[id + ":" + w.slot] = true;
    return { walkTo: [z.span[0] + (z.span[1] - z.span[0]) / 2, zsc.floors[z.floor]], why: "hint", linger: true };
  }
  // 4. 过日子
  var quick = function (aid: string) { return palNearest(palSpots(s, c, role, function (act) { return act.id === aid; }), a); };
  var o: { spot: Spot; act: Action } | null;
  if (p.needs.hunger < 45 && (o = quick("eat") || quick("eat_out"))) return { spot: o.spot, act: o.act, why: "eat", quick: true };
  if (p.needs.clean < 30 && (o = quick("wash"))) return { spot: o.spot, act: o.act, why: "wash", quick: true };
  if (w.slot === 4 || p.needs.energy < 15) {
    o = palNearest(palSpots(s, c, role, function (act) { return act.sleep; }), a);
    if (o) return { spot: o.spot, act: o.act, why: "sleep" };
  }
  // 5. 你在做正经事：多半过来一起
  var yours = palYourThing(pal, s, c);
  if (yours && (yours.act.puppet || Math.random() < 0.8)) { pal.joinedYou = true; return { spot: yours.spot, act: yours.act, why: "together" }; }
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
      var ls = palNearest(palSpots(s, c, role, function (act) { return act.id === "letter"; }), a);
      if (ls && Math.random() < 0.7) { pal.letterTurn = s.turn; return { spot: ls.spot, act: ls.act, why: "letter" }; }
    }
  }
  // 6. 自己的事：朝下一道关使劲，心情差了先玩
  var free = palSpots(s, c, role, function (act) { return !act.duty && !act.sleep && !act.quick && act.money >= -Math.max(0, p.money); });
  if (!free.length) return { pass: true, why: "nothing" };
  if (p.needs.mood < 40) {
    var fun = free.filter(function (x) { return (x.act.needs.mood || 0) >= 8; });
    var f0 = palNearest(fun, a);
    if (f0) return { spot: f0.spot, act: f0.act, why: "fun" };
  }
  var want: string | null = null;
  try { want = worldShadowNeed(s, c, role); } catch (e) { want = null; }
  if (!want) want = ["mind", "body", "charm"][s.turn % 3];
  var kid = want.indexOf("kid_") === 0 ? want.slice(4) : null;
  var gain = function (x: { act: Action }): number {
    var src = (kid ? x.act.kid : x.act.stats) as { [k: string]: number } | undefined;
    return (src && src[kid || want!]) || 0;
  };
  var grow = free.filter(function (x) { return gain(x) > 0; }).sort(function (x, y) { return gain(y) - gain(x); });
  if (grow.length && Math.random() < 0.7) {
    var g = palNearest(grow.slice(0, 3), a)!;
    return { spot: g.spot, act: g.act, why: "grow" };
  }
  var v = palPick(free);
  return { spot: v.spot, act: v.act, why: "variety" };
}

/**
 * 每跳调一次，返回这一跳 TA 要做的事（消息号 + 消息体，和客户端发的一样）。
 * tickRate：房间一秒几跳；speed：调试快进（1 = 真人的节奏）
 */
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
    var other0 = lifeOther(role);
    // 你点了「再来一世」，TA 也点；你收回，TA 的票还在（等你再点）
    if (s.again && s.again[other0] && !s.again[role] && !pal.againSent) { send(OP.AGAIN, { yes: true }); pal.againSent = true; }
    return out;
  }
  if (s.phase !== "life" || !s.world || !s.persons) return out;
  var w = s.world;
  var person = s.persons[role];
  if (!person || !person.alive) return out;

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
    }
    if (pe.roles.indexOf(role) < 0 || pe.choices[role]) return out;
    // 要两个人同时动手的事（tandem.ts）：TA 不选，把手交出去——服务器照着你的拍子替 TA 数，默契越高跟得越准
    if (tandemIs(c, pe)) {
      if (!(pe.tandem && pe.tandem.auto[role])) send(OP.CHOOSE, { optionId: "on" });
      return out;
    }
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
    if (yourPick && Math.random() < follow) {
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
  if (w.playing) return out;

  var slotKey = s.turn + ":" + w.slot;
  if (slotKey !== pal.slotKey) {
    if (String(s.turn) !== pal.slotKey.split(":")[0]) pal.tried = {};
    pal.slotKey = slotKey;
    pal.plan = null;
    pal.joinedYou = false;
    pal.wait = Math.max(pal.wait, Math.round((2.5 + Math.random() * 3) * TICK));
  }
  var a = w.actors[role];
  if (!a || worldReady(s, role)) return out;
  if (pal.wait > 0) { pal.wait--; return out; }
  // 走在路上看见你开始做正经事了：改主意，过去一起
  // 只有自己随便找的事（练、玩、换换花样）才让给你；去主线那张图、吃饭、命运提示、上学上班、睡觉、写信都不被你拉走
  // （原来只挡了 story/duty/sleep：走到主线那张图会被你刚做完的那一回拉走，30 个种子里 18 个第一回主线没发生）
  if (pal.plan && !pal.plan.sent && !pal.joinedYou && PAL_YIELDS[pal.plan.why]) {
    // 没看见你在做事就下一跳接着看（原来一段只看一回，你晚几秒开始做 TA 就看不见了）；看见了才定下来跟不跟
    var yours = palYourThing(pal, s, c);
    if (yours) {
      if (yours.act.puppet || Math.random() < 0.7) pal.plan = { spot: yours.spot, act: yours.act, why: "together" };
      pal.joinedYou = true;
    }
  }
  if (!pal.plan) pal.plan = palDecide(pal, s, c);
  var plan = pal.plan;
  var target = plan.spot ? plan.spot.at : plan.walkTo;
  if (target) {
    var rt = palRoute(s, c, role, a.x, a.y, target[0], target[1]);
    if (!rt) { pal.plan = { pass: true, why: "no-route" }; return out; }
    if (Math.abs(a.x - rt.x) > 4) {
      var step = WALK_SPEED * 0.9 / tickRate; // 走路不快进：服务器按真实的时间限速
      var nx = a.x + (rt.x > a.x ? 1 : -1) * Math.min(step, Math.abs(rt.x - a.x));
      send(OP.MOVE, { x: Math.round(nx), y: a.y, seq: ++pal.moveSeq });
      return out;
    }
    if (rt.exit) { send(OP.EXIT, { exit: rt.exit.id, seq: pal.moveSeq }); pal.wait = 4; return out; }
    if (plan.walkTo && plan.linger) { pal.plan = null; pal.wait = Math.round(3 * TICK); return out; }
    if (plan.walkTo) { pal.plan = { pass: true, why: plan.why + "-arrived" }; pal.wait = 5; return out; }
    var choice = plan.act && "puppet" in plan.act && plan.act.puppet ? plan.act.id : undefined;
    if (!plan.sent && plan.spot && worldCanAct(s, c, role, plan.spot.id, false, choice)) { pal.plan = { pass: true, why: "greyed" }; return out; }
    if (plan.sent) { pal.plan = { pass: true, why: "failed" }; return out; }
    if (choice) {
      send(OP.ACT, { spot: plan.spot!.id, action: choice, once: true });
      pal.plan = null;
      pal.wait = 2 * TICK;
      return out;
    }
    send(OP.ACT, { spot: plan.spot!.id });
    if (plan.quick) { pal.plan = null; pal.wait = Math.round(1.5 * TICK); } else { plan.sent = true; pal.wait = 5; }
    return out;
  }
  if (plan.pass) { send(OP.PASS, {}); pal.wait = 10; }
  return out;
}
