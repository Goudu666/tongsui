// 使坏在房间里的那一半（规则在 back.ts、nick.ts）：收谁贴了什么、起了什么；各人看得见的那一份变了就只发给他；
// 街坊那半句；电脑那一位也会使坏、也会顶嘴。
//
// 贴条那一头，发给背着纸的人的东西和平常一模一样。街坊那半句两边都收，背上什么都没有的时候偶尔也有，
// 所以听见了也作不得准。

interface LifelineMatch {
  /** 上回告诉各人的是什么样子：变了才再发 */
  prankTold?: { [R in Role]?: { back: string; nick: string } };
  /** 街坊：上回各人在哪张图、今天说过几回、从哪一跳起再能说 */
  prankFolk?: { [R in Role]?: { map: string; turn: number; n: number; next: number } };
  /** 各人上回摸后背是哪一段：没摸着的，这一段里不再摸 */
  prankFelt?: { [R in Role]?: number };
  /** 电脑那一位：起名字、点头、贴、摸，各等到哪一跳 */
  prankPal?: { key: string; at: number };
  prankPalBack?: { key: string; at: number };
}

/** 街坊一天最多说几回；背上有纸、换了张图的时候说的机会；没纸的时候 */
var PRANK_FOLK_DAY = 3;
var PRANK_FOLK_ON = 70;
var PRANK_FOLK_OFF = 2;
/** 换了图以后等几秒才说 */
var PRANK_FOLK_WAIT = 2;
/** 电脑起外号、点头之前想多久（秒），最多再加多少 */
var PRANK_PAL_LOOK = 4;
var PRANK_PAL_MORE = 4;
/** 电脑头一个外号不肯认的机会 */
var PRANK_PAL_VETO = 35;
/** 电脑背着纸：自己摸着的机会（不然就到夜里），最早最晚多少秒 */
var PRANK_PAL_FEEL = 50;
var PRANK_PAL_FEEL_AT = [35, 80];

function prankTo(d: nkruntime.MatchDispatcher, s: LifelineMatch, role: Role, op: number, body: any): void {
  var p = s.presences[role];
  if (p) send(d, op, body, [p]);
}

function nickHear(nk: nkruntime.Nakama, logger: nkruntime.Logger, d: nkruntime.MatchDispatcher, s: LifelineMatch, role: Role, body: any, sender: nkruntime.Presence | null): void {
  var life = s.record.life!;
  if (life.phase !== "life") { sendError(d, sender, "这会儿不用起"); return; }
  var got = typeof body.yes === "boolean" ? nickAnswer(life, role, body.yes) : nickGive(life, CONTENT, role, body.n === undefined ? null : body.n);
  if (got.error) { sendError(d, sender, got.error); return; }
  if (got.entry) broadcastLog(d, s, [got.entry]);
  if (sender) save(nk, logger, s, s.tick); // 真人起的名字，掉了就没有第二份
}

function backHear(nk: nkruntime.Nakama, logger: nkruntime.Logger, d: nkruntime.MatchDispatcher, s: LifelineMatch, role: Role, body: any, sender: nkruntime.Presence | null): void {
  var life = s.record.life!;
  if (body.feel === true) {
    var felt = s.prankFelt || (s.prankFelt = {}), slot = life.phase === "life" && life.world ? roomSlotNo(life) : -1;
    if (slot < 0 || !life.persons![role].alive || life.world!.event) return;
    var e = felt[role] === slot ? null : backFeel(life, CONTENT, role);
    if (e) broadcastLog(d, s, [e]);
    else { prankTo(d, s, role, OP.BACK, { none: true, again: felt[role] === slot }); felt[role] = slot; }
    return;
  }
  var err = backStick(life, CONTENT, role, body.ink);
  if (err) { prankTo(d, s, role, OP.BACK, { no: err }); return; }
  if (sender) save(nk, logger, s, s.tick); // 真人画的，掉了就没有第二份
}

/** 街坊看见了，说半句 */
function prankFolks(d: nkruntime.MatchDispatcher, s: LifelineMatch, life: LifeState): void {
  var w = life.world!, list = CONTENT.prank!.back.folks;
  if (w.event || lifeAgeAt(life.turn) < CONTENT.prank!.back.from) return;
  for (var i = 0; i < ROLES.length; i++) {
    var who = ROLES[i], a = w.actors[who];
    if (!a || a.asleep) continue;
    var sc = worldSceneAt(CONTENT, a.y), all = s.prankFolk || (s.prankFolk = {}), f = all[who];
    if (!sc) continue;
    if (!f || f.turn !== life.turn) f = { map: "", turn: life.turn, n: 0, next: 0 };
    if (f.map !== sc.id) f = { map: sc.id, turn: f.turn, n: f.n, next: s.tick + PRANK_FOLK_WAIT * TICK_RATE };
    else if (f.next && s.tick >= f.next) {
      var x = backOn(life, who), on = !!x && x.place === "back";
      // 一张图问一回。贴上去以后没换过图的，也算换了一回（next 由下面 on 的那一支重新上）
      var say = f.n < PRANK_FOLK_DAY && knockDice(life, 61 + s.tick % 997, 100) < (on ? PRANK_FOLK_ON : PRANK_FOLK_OFF);
      f = { map: f.map, turn: f.turn, n: f.n + (say ? 1 : 0), next: 0 };
      if (say) for (var j = 0; j < ROLES.length; j++) prankTo(d, s, ROLES[j], OP.BACK, { say: knockDice(life, 67 + s.tick % 991, list.length), who: who });
    }
    all[who] = f;
  }
}

/** 电脑那一位画什么：老了只画花和心 */
function prankPalDraw(life: LifeState, pal: Role): string[] {
  var v = backView(life, CONTENT, pal)!, ids = v.draws;
  if (v.past) return v.past.ink; // 上辈子那张还在手里，先贴它
  var list = CONTENT.prank!.back.draws.filter(function (x) { return ids.indexOf(x.id) >= 0; });
  return list[knockDice(life, 71, list.length)].ink;
}

function prankPal(nk: nkruntime.Nakama, logger: nkruntime.Logger, d: nkruntime.MatchDispatcher, s: LifelineMatch, life: LifeState, pal: Role): void {
  var you = lifeOther(pal), P = CONTENT.prank!, look = function (salt: number) { return s.tick + (PRANK_PAL_LOOK + knockDice(life, salt, PRANK_PAL_MORE)) * TICK_RATE; };
  // 外号：该 TA 说的时候想一会儿再说
  var v = nickView(life, CONTENT, pal)!, todo = v.answer ? "answer" + v.theirs!.n : v.ask ? "ask" + v.ask : "";
  if (!todo) delete s.prankPal;
  else if (!s.prankPal || s.prankPal.key !== todo) s.prankPal = { key: todo, at: look(73) };
  else if (s.tick >= s.prankPal.at) {
    delete s.prankPal;
    if (v.answer) nickHear(nk, logger, d, s, pal, { yes: !!v.theirs!.last || knockDice(life, 79, 100) >= PRANK_PAL_VETO }, null);
    else nickHear(nk, logger, d, s, pal, { n: v.ask === "still" ? null : nickPalPick(life, CONTENT, pal) }, null);
  }
  // 贴条：背着的时候多半自己摸着；轮到 TA 使坏的那天，挨近了站一会儿就贴
  var mine = backOn(life, pal), key = "", wait = 0;
  if (mine) {
    if (mine.turn === life.turn && knockDice(life, 83, 100) < PRANK_PAL_FEEL) { key = "feel" + mine.turn; wait = PRANK_PAL_FEEL_AT[0] + knockDice(life, 89, PRANK_PAL_FEEL_AT[1] - PRANK_PAL_FEEL_AT[0]); }
  } else if (!backRefuse(life, CONTENT, pal, P.back.pal.gap) && (backView(life, CONTENT, pal)!.free || knockDice(life, 97, 100) < P.back.pal.chance)) { key = "stick" + life.turn; wait = 2; }
  if (!key) { delete s.prankPalBack; return; }
  if (!s.prankPalBack || s.prankPalBack.key !== key) { s.prankPalBack = { key: key, at: s.tick + wait * TICK_RATE }; return; }
  if (s.tick < s.prankPalBack.at || !s.presences[you]) return;
  delete s.prankPalBack;
  backHear(nk, logger, d, s, pal, mine ? { feel: true } : { ink: prankPalDraw(life, pal) }, null);
}

function prankTick(nk: nkruntime.Nakama, logger: nkruntime.Logger, d: nkruntime.MatchDispatcher, s: LifelineMatch): void {
  var life = s.record.life!, pal = s.record.solo;
  if (!CONTENT.prank) return;
  if (life.phase === "life" && life.world) {
    for (var i = 0; i < ROLES.length; i++) backHold(life, ROLES[i], !present(s, ROLES[i]));
    prankFolks(d, s, life);
    broadcastLog(d, s, backNoon(life, CONTENT));
    if (pal && s.presences[lifeOther(pal)]) prankPal(nk, logger, d, s, life, pal);
  }
  var told = s.prankTold || (s.prankTold = {});
  for (var j = 0; j < ROLES.length; j++) {
    var r = ROLES[j], had = told[r];
    if (!s.presences[r]) { delete told[r]; continue; }
    var b = JSON.stringify(backView(life, CONTENT, r)), n = JSON.stringify(nickView(life, CONTENT, r));
    if (!had || had.back !== b) prankTo(d, s, r, OP.BACK, { view: JSON.parse(b) });
    if (!had || had.nick !== n) prankTo(d, s, r, OP.NICK, { view: JSON.parse(n) });
    told[r] = { back: b, nick: n };
  }
}
