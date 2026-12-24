// 互相起外号（content/prank.yaml 的 nick，设计说明见 docs/PRANK.md）。纯函数，不依赖 Nakama；收发和电脑那一位在 room_prank.ts。
//
// 六岁那年（那会儿还不认识的，认识以后），各给对方起一个。TA 当场看得见，可以「不许叫」，就一回，换来的那个说什么也得认。
// 二十六岁再问一回：还这么叫，还是换一个。往后一辈子，牌子上、招呼里、戏里头，喊的都是它。
//
// 记在 LifeState.nick，键是被叫的那个人。可选字段，旧存档没有就是没起过，不升存档版本。整条换掉，不就地改。
// 只有本人起得了（OP.NICK）：没起的人生一步不差，不吃 s.rng，不动属性、亲近。

interface NickContent { ages: number[]; late: number[]; max: number; grown: number; kid: string[]; adult: string[] }

interface NickName {
  /** 叫什么。空的是还没起（只有 skip） */
  n: string;
  /** ask 等 TA 点头；no 叫 TA 顶回来了，得换一个；ok 认了 */
  st: "ask" | "no" | "ok";
  /** 几岁定下来的（ok 才有） */
  at?: number;
  /** 已经顶回去过一回：第二个不许再顶 */
  vetoed?: boolean;
  /** 从前叫过的，换掉了 */
  was?: string[];
  /** 问到第几回了（ages、late 里的岁数）：起了、说了「还这么叫」、说了「先不起」都算问过 */
  asked: number;
}

/** 发给一个人看的。mine 是我管 TA 叫什么，theirs 是 TA 管我叫什么；ask 是这会儿该我说了：new 起一个 / redo 叫顶回来了换一个 / still 还这么叫吗 */
interface NickView { ask: "new" | "redo" | "still" | null; answer: boolean; mine: NickShown | null; theirs: NickShown | null; list: string[]; max: number; past?: string }
interface NickShown { n: string; st: NickName["st"]; last?: boolean }

interface PrankContent { nick: NickContent }
interface Content { prank?: PrankContent }
interface LifeState { nick?: { [R in Role]?: NickName } }
interface PastLife { nick?: { [R in Role]?: string } }
/** 长卷上的一条（kind "nick"）：who 往后就叫这个了 */
interface LogEntry { nick?: { who: Role; n: string; was?: string } }

function nickOf(s: LifeState, who: Role): NickName | null {
  return (s.nick && s.nick[who]) || null;
}

/** 认了的那个外号；没有是空的 */
function nickName(s: LifeState, who: Role): string {
  var x = nickOf(s, who);
  return x && x.at !== undefined ? (x.st === "ok" ? x.n : (x.was && x.was[x.was.length - 1]) || "") : "";
}

function nickPut(s: LifeState, who: Role, x: NickName): void {
  var next: { [R in Role]?: NickName } = {};
  for (var i = 0; i < ROLES.length; i++) { var old = nickOf(s, ROLES[i]); if (old) next[ROLES[i]] = old; }
  var y: any = {}; // 没有的那几项不留个 undefined 在存档里
  for (var k in x) if ((x as any)[k] !== undefined) y[k] = (x as any)[k];
  next[who] = y as NickName;
  s.nick = next;
}

/** 到今天该问到哪一回了（ages 里不超过今天的最大那个；bare 是还没起的，late 也算）；还不到、不认识、有人不在了、正吵翻着是 0 */
function nickDue(s: LifeState, c: Content, bare?: boolean): number {
  if (!c.prank || s.phase !== "life" || !s.persons) return 0;
  var q = s.persons.qing, m = s.persons.mei, age = lifeAgeAt(s.turn), due = 0;
  if (!q.alive || !m.alive || !lifeHasFlag(q, "p_known") || knockShut(s)) return 0;
  var ages = bare ? c.prank.nick.ages.concat(c.prank.nick.late) : c.prank.nick.ages;
  for (var i = 0; i < ages.length; i++) if (age >= ages[i] && ages[i] > due) due = ages[i];
  return due;
}

/** 这会儿该这个人说什么 */
function nickAsk(s: LifeState, c: Content, giver: Role): NickView["ask"] {
  var x = nickOf(s, lifeOther(giver)), due = nickDue(s, c, !x || !x.n);
  if (!due) return null;
  if (!x) return "new";
  if (x.st === "no") return "redo";
  if (x.st === "ask" || x.asked >= due) return null;
  return x.n ? "still" : "new";
}

/** 起一个（或者换一个）。n 是 null：先不起 / 还这么叫 */
function nickGive(s: LifeState, c: Content, giver: Role, raw: unknown): { error?: string; entry?: LogEntry } {
  var ask = nickAsk(s, c, giver), who = lifeOther(giver), x = nickOf(s, who), due = nickDue(s, c, !x || !x.n);
  if (!ask) return { error: "这会儿不用起" };
  if (raw === null) {
    if (ask === "redo") { // 顶回来了，也不换了：有从前叫惯的就还叫那个，没有就算了
      var old = x!.was || [];
      nickPut(s, who, x!.at !== undefined && old.length ? { n: old[old.length - 1], st: "ok", at: x!.at, vetoed: x!.vetoed, was: old.slice(0, -1), asked: due } : { n: "", st: "ok", vetoed: true, asked: due });
      return {};
    }
    nickPut(s, who, x ? { n: x.n, st: "ok", at: x.at, vetoed: x.vetoed, was: x.was, asked: due } : { n: "", st: "ok", asked: due });
    return {};
  }
  var n = sealedClean(raw, c.prank!.nick.max);
  if (!n) return { error: "还没起呢" };
  if (n === s.persons![who].name) return { error: "这不就是 TA 的名字吗" };
  if (ask === "still" && n === x!.n) return nickGive(s, c, giver, null);
  if (ask === "redo" && n === x!.n) return { error: "刚说了不许叫这个" };
  var was = ask === "still" ? (x!.was || []).concat([x!.n]) : x ? x.was : undefined;
  // 顶过一回的，这一个说什么也得认
  var forced = ask === "redo";
  nickPut(s, who, { n: n, st: forced ? "ok" : "ask", at: forced ? lifeAgeAt(s.turn) : x ? x.at : undefined, vetoed: ask === "still" ? undefined : x ? x.vetoed : undefined, was: was, asked: due });
  return forced ? { entry: nickLog(s, who) } : {};
}

/** 被叫的那个人：行吧 / 不许叫 */
function nickAnswer(s: LifeState, who: Role, yes: boolean): { error?: string; entry?: LogEntry } {
  var x = nickOf(s, who);
  if (!x || x.st !== "ask" || s.phase !== "life") return { error: "没有外号等着你点头" };
  if (!yes && x.vetoed) return { error: "说过一回不许了，这回得认" };
  nickPut(s, who, { n: x.n, st: yes ? "ok" : "no", at: yes ? lifeAgeAt(s.turn) : x.at, vetoed: yes ? x.vetoed : true, was: x.was, asked: x.asked });
  return yes ? { entry: nickLog(s, who) } : {};
}

function nickLog(s: LifeState, who: Role): LogEntry {
  var x = nickOf(s, who)!, giver = s.persons![lifeOther(who)].name, me = s.persons![who].name;
  var was = x.was && x.was[x.was.length - 1];
  var e = lifeEntry(s, "nick", was ? nameThen(giver) + "不再管" + nameThen(me) + "叫「" + was + "」了，改叫「" + x.n + "」。" : "从今天起，" + nameThen(giver) + "管" + nameThen(me) + "叫「" + x.n + "」。");
  e.nick = { who: who, n: x.n };
  if (was) e.nick.was = was;
  s.log.push(e);
  return e;
}

function nickView(s: LifeState, c: Content, role: Role): NickView | null {
  if (!c.prank || s.phase === "roll" || !s.persons) return null;
  var show = function (who: Role): NickShown | null {
    var x = nickOf(s, who);
    if (!x || !x.n) return null;
    return x.vetoed && x.st === "ask" ? { n: x.n, st: x.st, last: true } : { n: x.n, st: x.st };
  };
  var N = c.prank.nick, theirs = show(role), other = lifeOther(role);
  var out: NickView = {
    ask: nickAsk(s, c, role), answer: !!theirs && theirs.st === "ask" && s.phase === "life" && s.persons[role].alive && s.persons[other].alive, mine: show(other), theirs: theirs,
    list: lifeAgeAt(s.turn) >= N.grown ? N.adult : N.kid, max: N.max,
  };
  // 上一世叫过什么：起名字的时候淡淡地写在底下
  var past = s.legacy && s.legacy.past, last = past && past[past.length - 1];
  if (out.ask === "new" && last && last.nick && last.nick[other]) out.past = last.nick[other];
  return out;
}

/** 这一世叫过什么，跟着小传走（legacy.ts） */
function nickKeep(s: LifeState): { [R in Role]?: string } | null {
  var out: { [R in Role]?: string } = {}, any = false;
  for (var i = 0; i < ROLES.length; i++) { var n = nickName(s, ROLES[i]); if (n) { out[ROLES[i]] = n; any = true; } }
  return any ? out : null;
}

/** 电脑那一位起哪一个：按这辈子的种子定，不吃随机数 */
function nickPalPick(s: LifeState, c: Content, giver: Role): string {
  var N = c.prank!.nick, list = lifeAgeAt(s.turn) >= N.grown ? N.adult : N.kid, x = nickOf(s, lifeOther(giver)), mine = nickOf(s, giver);
  var best = "", bo = 0;
  for (var i = 0; i < list.length; i++) {
    if ((x && x.n === list[i]) || (mine && mine.n === list[i])) continue;
    var o = wishOrder(s.seed, giver, "nick_" + list[i]);
    if (best === "" || o < bo) { best = list[i]; bo = o; }
  }
  return best;
}
