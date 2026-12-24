// 敲三下在房间里的那一半：一下一下转给对门，三下凑齐了交给规则（knock.ts），一个人过时电脑那一位怎么应。
//
// 每一下马上转，不等三下敲完：对门的手机跟着响、跟着震，TA 知道你正在敲。节奏不靠到得准不准：
// 每一下带着「离头一下多少毫秒」，对门按这个数排着响（client/scripts/duet/knock_ui.gd）。
// 走了的那个人敲的不一下一下转：对面先静下来，再把三下一起放出来。
//
// 房间里只放丢了也不要紧的：这一回敲到第几下、对门刚敲过还剩几秒能应、电脑排着要敲的那一回。

interface LifelineMatch {
  /** 正敲着的这一回：每一下离头一下多少毫秒 */
  knockHand?: { [R in Role]?: { o: number[]; at: number } };
  /** 刚敲完一回、等对门应的那个人 */
  knockCall?: { role: Role; at: number };
  /** 电脑那一位排着要敲的一回；why 是为什么敲（answer 应你 / lead 等不来你起头 / night 夜里想起来 / last 走了以后的那一回） */
  knockPal?: { at: number; gaps: KnockGaps; turn: number; why: "answer" | "lead" | "night" | "last" };
  /** 电脑哪一天主动敲过（一天最多一回） */
  knockPalDay?: number;
}

/** 三下得在这么久以内敲完，隔太久那几下就不算了 */
var KNOCK_HAND_SECONDS = 5;
/** 对门敲完以后多久之内敲回去算应 */
var KNOCK_ANSWER_SECONDS = 20;
/** 电脑起头、产房里隔壁小床敲的几样节奏 */
var KNOCK_TUNES: KnockGaps[] = [[230, 520], [520, 230], [340, 340], [260, 760], [640, 260]];

/** 定下来的一件事拿同一个种子算，不碰人生的随机数 */
function knockDice(life: LifeState, salt: number, n: number): number {
  var x = ((life.seed || 1) * 31 + life.turn * 7919 + salt * 104729) % 2147483647;
  x = (x * 48271) % 2147483647;
  return Math.floor((x / 2147483647) * n);
}

function knockSendTo(d: nkruntime.MatchDispatcher, s: LifelineMatch, role: Role, body: any) {
  var p = s.presences[role];
  if (p) send(d, OP.KNOCK, body, [p]);
}

/** 安装包敲了一下 */
function knockHear(d: nkruntime.MatchDispatcher, s: LifelineMatch, role: Role, body: any, sender: nkruntime.Presence | null) {
  var life = s.record.life!;
  if (!knockCan(life, role)) { sendError(d, sender, "这会儿敲不了"); return; }
  if (body.ready === true) {
    knockSendTo(d, s, lifeOther(role), { role: role, ready: true });
    var k = knockOf(life);
    if (life.phase === "life" && s.record.solo === lifeOther(role) && !k.code && !k.lead) knockPalPlan(s, "lead", KNOCK_TUNES[knockDice(life, 3, KNOCK_TUNES.length)], 7);
    return;
  }
  var i = Number(body.i), o = Number(body.o);
  if (!(i === 0 || i === 1 || i === 2)) { sendError(d, sender, "敲的是第几下没听清"); return; }
  var hands: { [R in Role]?: { o: number[]; at: number } } = {};
  if (s.knockHand && s.knockHand[lifeOther(role)]) hands[lifeOther(role)] = s.knockHand[lifeOther(role)];
  var hand = s.knockHand && s.knockHand[role];
  if (i === 0) hand = { o: [0], at: s.tick };
  else {
    if (!hand || hand.o.length !== i || s.tick - hand.at > KNOCK_HAND_SECONDS * TICK_RATE) return; // 前面那一下丢了：这一回不算，从头再敲
    var gap = o - hand.o[i - 1];
    if (!(gap >= KNOCK_GAP[0] && gap <= KNOCK_GAP[1])) return;
    hand = { o: hand.o.concat([o]), at: hand.at };
  }
  var gone = life.phase === "life" && !life.persons![role].alive;
  if (!gone) knockSendTo(d, s, lifeOther(role), { role: role, i: i, o: hand.o[i] });
  // 人先伸了手：电脑那边排着要自己敲的先收回去，听你的
  if (s.record.solo && role !== s.record.solo && s.knockPal && s.knockPal.why !== "last") delete s.knockPal;
  if (i < 2) { hands[role] = hand; s.knockHand = hands; return; }
  s.knockHand = hands;
  var gaps = knockGaps(hand.o[1], hand.o[2] - hand.o[1]);
  if (gaps) knockDone(d, s, role, gaps);
}

/** 三下敲完了：交给规则，结果告诉两边 */
function knockDone(d: nkruntime.MatchDispatcher, s: LifelineMatch, role: Role, gaps: KnockGaps) {
  var life = s.record.life!;
  var call = s.knockCall;
  var answering = !!call && call.role !== role && s.tick - call.at <= KNOCK_ANSWER_SECONDS * TICK_RATE;
  var out = knockPhrase(life, CONTENT, role, gaps, answering);
  if (!out) return;
  if (answering) delete s.knockCall;
  else s.knockCall = { role: role, at: s.tick };
  var body: any = { role: role, done: true };
  for (var k in out) if (k !== "entry") body[k] = (out as any)[k];
  if (out.what === "code") body.code = knockOf(life).code;
  send(d, OP.KNOCK, body);
  if (out.entry) broadcastLog(d, s, [out.entry]);
  if (s.record.solo === lifeOther(role)) knockPalHeard(s, life, role, out);
}

// ---------- 电脑那一位（一个人过） ----------

function knockPalPlan(s: LifelineMatch, why: "answer" | "lead" | "night" | "last", gaps: KnockGaps, seconds: number) {
  s.knockPal = { at: s.tick + Math.round(seconds * TICK_RATE), gaps: gaps, turn: s.record.life!.turn, why: why };
}

/** 照着敲，手上总差一点点 */
function knockPalCopy(life: LifeState, gaps: KnockGaps): KnockGaps {
  var a = 0.94 + knockDice(life, gaps[0], 13) / 100, b = 0.94 + knockDice(life, gaps[1] + 1, 13) / 100;
  return [Math.max(KNOCK_GAP[0], Math.min(KNOCK_GAP[1], Math.round(gaps[0] * a))), Math.max(KNOCK_GAP[0], Math.min(KNOCK_GAP[1], Math.round(gaps[1] * b)))];
}

/** 听见人敲完了：该不该应、什么时候应 */
function knockPalHeard(s: LifelineMatch, life: LifeState, human: Role, out: KnockOut) {
  var k = knockOf(life), pal = lifeOther(human);
  if (out.what === "ward") { if (!out.answer) knockPalPlan(s, "answer", knockPalCopy(life, out.gaps), 1.1); return; }
  if (out.what === "lead") { knockPalPlan(s, "answer", knockPalCopy(life, out.gaps), 1.4); return; }
  if (out.shut) return; // 吵翻了：听得见，不敲回去
  if (out.what === "hi" && !out.answer) { knockPalPlan(s, "answer", k.code ? k.code.gaps : knockPalCopy(life, out.gaps), 1.6 + knockDice(life, k.count[human], 20) / 10); return; }
  // 人走了：头一天敲，没有人应。往后哪天再敲，隔了很久，响了三下
  if (out.what === "alone" && !life.persons![pal].alive && !k.last && k.alone !== undefined && life.turn > k.alone) {
    knockPalPlan(s, "last", k.code ? k.code.gaps : out.gaps, 6);
    return;
  }
  // 先走的是你：你敲了那一回，TA 停下来，敲回去。没有人应了
  if (out.what === "last") knockPalPlan(s, "answer", k.code ? k.code.gaps : out.gaps, 6);
}

/** 每一跳看一眼：产房里隔壁先敲、排着的到点了、夜里想起来敲一回 */
function knockTick(d: nkruntime.MatchDispatcher, s: LifelineMatch) {
  var pal = s.record.solo, life = s.record.life;
  if (!pal || !life || !s.presences[lifeOther(pal)]) return;
  if (life.phase === "roll") {
    var w = knockOf(life).ward;
    // 隔壁那张小床先醒的。不是头一世：TA 敲的是上一世你们俩那段
    if (!w || !w[pal]) knockDone(d, s, pal, knockPast(life) || KNOCK_TUNES[knockDice(life, 1, KNOCK_TUNES.length)]);
  }
  var p = s.knockPal;
  if (!p) { if (life.phase === "life") knockPalNight(s, life, pal); return; }
  if (s.tick < p.at) return;
  delete s.knockPal;
  if (p.turn !== life.turn && p.why !== "last") return;
  if (!knockCan(life, pal)) return;
  if (life.phase !== "life" || life.persons![pal].alive) {
    var at = [0, p.gaps[0], p.gaps[0] + p.gaps[1]];
    for (var i = 0; i < 3; i++) knockSendTo(d, s, lifeOther(pal), { role: pal, i: i, o: at[i] });
  }
  knockDone(d, s, pal, p.gaps);
}

/** 有了暗号以后，隔几天晚上 TA 会先敲：定下来的头一晚一定敲，往后十天里三四天 */
function knockPalNight(s: LifelineMatch, life: LifeState, pal: Role) {
  var k = life.knock, w = life.world;
  if (!k || !k.code || !w || w.event || w.slot < SLOTS.length - 1 || s.knockPalDay === life.turn) return;
  s.knockPalDay = life.turn;
  if (!life.persons![pal].alive || knockShut(life)) return;
  if (life.turn !== k.code.turn && knockDice(life, 5, 10) >= 4) return;
  knockPalPlan(s, "night", k.code.gaps, 3 + knockDice(life, 7, 6));
}
