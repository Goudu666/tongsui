// 亲口告诉 TA 在房间里的那一半（规则在 tell.ts）：谁的安装包懂这个、什么时候压下来、等人等多久、电脑那一位怎么说怎么接，变了就把各自看得见的那一份发给各自。

interface LifelineMatch {
  /** 说过「我懂」（{ hi }）的连接。有一边没说过，就照旧两边一起揭晓 */
  tellHi?: { [R in Role]?: string };
  /** 上回告诉两边的是什么样子：变了才再发 */
  tellTold?: string;
  /** 从哪一跳起在等同一个人 */
  tellHold?: { key: string; since: number };
  /** 电脑那一位的下一步，到哪一跳做 */
  tellPal?: { key: string; at: number };
}

/** 电脑那一位：先开口的，等你看完自己的（秒）；后开口的，等你看完它怎么接的；接你的，等你走到跟前 */
var TELL_PAL_FIRST = 7, TELL_PAL_NEXT = 5, TELL_PAL_TAKE = 3, TELL_PAL_MORE = 3;
/** 它是哪样的人，先想到哪样接法（nature.yaml 的六样） */
var TELL_PAL_TAKES: { [tag: string]: string[] } = {
  adventure: ["jump", "go", "grab", "loud", "come"], gentle: ["hug", "beside", "food", "stay", "eat"], responsible: ["soda", "fail", "come"],
  patient: ["quiet", "stare", "wait", "hear"], competitive: ["knew", "pass", "sure", "urge"], solitude: ["sit", "quiet", "breath", "hear"],
};

/** 这个座位上的人在，而且他的安装包懂这一套。电脑陪着的什么都懂 */
function tellHere(s: LifelineMatch, r: Role): boolean {
  if (s.record.solo === r) return present(s, r);
  var p = s.presences[r];
  return !!p && !!s.tellHi && s.tellHi[r] === p.sessionId;
}

/** 两边都懂、都在，才压。调试自动驾驶不压：没有人在看 */
function tellReady(s: LifelineMatch): boolean {
  return !s.record.pilot && tellHere(s, "qing") && tellHere(s, "mei");
}

/** 眼看着要结一道这样的关：先抄一份。不是就返回 null */
function tellBefore(s: LifelineMatch): { [key: string]: string } | null {
  var life = s.record.life!;
  return tellSoon(life, CONTENT) && tellReady(s) ? tellPeek(life) : null;
}

/** 结出来的这几条里有没有要压的 */
function tellCatch(s: LifelineMatch, entries: LogEntry[], peek: { [key: string]: string } | null): void {
  if (!peek) return;
  for (var i = 0; i < entries.length; i++) if (tellBegin(s.record.life!, CONTENT, entries[i], peek)) return;
}

/** 关口摆出来的那张卡：这几道关上，对门的底细各看各的。返回 true 是已经发了 */
function tellCard(d: nkruntime.MatchDispatcher, s: LifelineMatch, pe: PendingEvent): boolean {
  if (!tellHidesCard(CONTENT, pe) || !tellReady(s)) return false;
  var life = s.record.life!, drama = dramaBefore(life, CONTENT, pe) || undefined;
  for (var r0 in s.presences) {
    var r = r0 as Role;
    send(d, OP.EVENT, {
      event: tellCardEvent(r, eventView(life, pe)), locks: tellOwn(r, lifeMilestoneLocks(life, CONTENT)), pulls: lifeMilestonePulls(life, CONTENT),
      costs: tellOwn(r, lifeMilestoneCosts(life, CONTENT)), hooks: tellOwn(r, promiseWarns(life, CONTENT)), drama: drama, tell: true,
    }, [s.presences[r]!]);
  }
  return true;
}

function tellSend(d: nkruntime.MatchDispatcher, s: LifelineMatch, role: Role): void {
  var p = s.presences[role];
  if (p && tellHere(s, role)) send(d, OP.TELL, { tell: tellView(s.record.life!, CONTENT, role) }, [p]);
}

function tellHear(d: nkruntime.MatchDispatcher, s: LifelineMatch, role: Role, body: any, sender: nkruntime.Presence | null): void {
  var life = s.record.life!;
  if (body.hi === true) {
    if (!sender) return;
    var hi: { [R in Role]?: string } = {};
    if (s.tellHi && s.tellHi.qing) hi.qing = s.tellHi.qing;
    if (s.tellHi && s.tellHi.mei) hi.mei = s.tellHi.mei;
    hi[role] = sender.sessionId;
    s.tellHi = hi;
    if (life.tell) tellSend(d, s, role);
    return;
  }
  // 两台手机差半秒点的：晚到的那一下不算错，不用报
  if (!life.tell) return;
  var err = body.how !== undefined ? tellHow(life, CONTENT, role, String(body.how)) : tellTake(life, CONTENT, role, String(body.take));
  if (err) sendError(d, sender, err);
}

/** 电脑那一位这会儿该做什么：说（how）、接（take），没有是 null */
function tellPalDue(s: LifelineMatch, t: TellState, pal: Role): { key: string; secs: number } | null {
  var life = s.record.life!, human = lifeOther(pal), now = tellNow(t), more = knockDice(life, 53, TELL_PAL_MORE + 1);
  if (now === human) return { key: "take", secs: TELL_PAL_TAKE + more };
  if (t.roles.indexOf(pal) < 0 || tellPicked(t, pal)) return null;
  if (t.roles.indexOf(human) < 0 || knockDice(life, 59, 100) < 40) return { key: "how", secs: TELL_PAL_FIRST + more };
  return t.told[human] ? { key: "how", secs: TELL_PAL_NEXT + more } : null; // 等你先说
}

function tellPalHow(life: LifeState, ok: boolean): string {
  var roll = knockDice(life, 61, 100);
  if (ok) return roll < 32 ? "straight" : roll < 50 ? "guess" : "run";
  return roll < 35 ? "straight" : roll < 50 ? "guess" : "plain";
}

function tellPalTake(life: LifeState, pal: Role, takes: string[]): string {
  var like = TELL_PAL_TAKES[natureRank(CONTENT, life.persons![pal])[0]] || [];
  var fit = takes.filter(function (t) { return like.indexOf(t) >= 0; });
  return fit.length && knockDice(life, 67, 100) < 65 ? fit[0] : takes[knockDice(life, 71, takes.length)];
}

function tellPalAct(d: nkruntime.MatchDispatcher, s: LifelineMatch, t: TellState, pal: Role): void {
  var due = tellPalDue(s, t, pal), life = s.record.life!;
  if (!due) return;
  if (!s.tellPal || s.tellPal.key !== due.key) { s.tellPal = { key: due.key, at: s.tick + due.secs * TICK_RATE }; return; }
  if (s.tick < s.tellPal.at) return;
  if (due.key === "how") tellHear(d, s, pal, { how: tellPalHow(life, !!t.ok[pal]) }, null);
  else tellHear(d, s, pal, { take: tellPalTake(life, pal, tellTakes(t, tellHowOf(CONTENT, tellPicked(t, lifeOther(pal))!)!)) }, null);
  delete s.tellPal;
}

/** 在等谁。one 是有人正等着他（不然只有他走开了才数） */
function tellWaits(t: TellState): { role: Role; from: Role; one: boolean }[] {
  var now = tellNow(t);
  if (now) return [{ role: lifeOther(now), from: now, one: true }];
  var left = t.roles.filter(function (r) { return !t.told[r]; });
  return left.map(function (r) { return { role: r, from: r, one: left.length === 1 }; });
}

/** 等够了：走开的按切出去算，在线不动的按关口算（wait.ts）。一个人过的，不催你 */
function tellPatience(s: LifelineMatch, t: TellState): void {
  var waits = tellWaits(t), key = "", secs = 0, from: Role | null = null;
  if (!tellHere(s, "qing") && !tellHere(s, "mei")) {
    // 房间重开以后（tellFits），进来的安装包都不懂这一套：没人会说，等一会儿就全打开，别把日子停在这儿
    if (!s.presences.qing && !s.presences.mei) { delete s.tellHold; return; }
    if (!s.tellHold || s.tellHold.key !== "old") { s.tellHold = { key: "old", since: s.tick }; return; }
    if (s.tick - s.tellHold.since < HOLD_GONE * TICK_RATE) return;
    delete s.tellHold;
    for (var j = 0; j < t.roles.length; j++) tellGiveUp(s.record.life!, CONTENT, t.roles[j]);
    return;
  }
  for (var i = 0; i < waits.length && !from; i++) {
    var x = waits[i], gone = !tellHere(s, x.role);
    if (!gone && (!x.one || x.role === roomUnhurried(s))) continue;
    key = x.role + "|" + x.from + "|" + (gone ? "gone" : "idle");
    secs = gone ? HOLD_STEPPED_OUT : HOLD_IDLE_GATE;
    from = x.from;
  }
  if (!from) { delete s.tellHold; return; }
  if (!s.tellHold || s.tellHold.key !== key) { s.tellHold = { key: key, since: s.tick }; return; }
  if (s.tick - s.tellHold.since < secs * TICK_RATE) return;
  delete s.tellHold;
  tellGiveUp(s.record.life!, CONTENT, from);
}

function tellTick(nk: nkruntime.Nakama, logger: nkruntime.Logger, d: nkruntime.MatchDispatcher, s: LifelineMatch): void {
  var life = s.record.life!, t = life.tell;
  if (!t) return;
  var pal = s.record.solo;
  if (pal && s.presences[lifeOther(pal)]) tellPalAct(d, s, t, pal);
  tellPatience(s, t);
  t = life.tell!;
  var key = t.event + t.turn + t.line.map(function (x) { return x.role + x.how; }).join() + (t.told.qing ? "q" : "") + (t.told.mei ? "m" : "");
  if (key !== s.tellTold) {
    s.tellTold = key;
    for (var r in s.presences) tellSend(d, s, r as Role);
  }
  var e = tellDone(life);
  if (!e) return;
  delete s.tellPal;
  delete s.tellHold;
  var full = dramaEntries(life, CONTENT, [e])[0];
  send(d, OP.TELL, { tell: null, done: full });
  save(nk, logger, s, s.tick);
}
