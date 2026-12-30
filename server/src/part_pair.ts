// 停下来过日子的时候，两个人互相之间的事（docs/PAIR.md，内容在 content/pursuits/pair.yaml）。纯函数，不依赖 Nakama。
//
//   合做一件  各练各的，一轮一轮往同一件大东西里添；一个人添过六成半就慢一半，剩下的等另一个来。做成了一人起半个名字，谁也看不见谁挑的
//   打赌      四种比法、三种输法，输了真去做
//   搭把手    TA 饿了、累了、没精神、卡在坎上：点一下，人走过去端碗面、捏捏肩、看一眼
//   偷偷做    做着自己的，顺手给 TA 攒一样；TA 只知道你背着手在忙。第二天早上搁在枕头边
//
// 对门是电脑陪着的（或者照着心思过的）：FreeDoing.self 是 true，叫 TA 就答应，也会自己起头。对门是真人：什么都先问一声，不替人答应。
// 不扣东西、不判失败。掷骰子用 freeRand，不动主线的随机数。

type PairNeed = "hungry" | "tired" | "low" | "wall";
type PairStake = "lead" | "serve" | "sign";
type PairBetKind = "xp" | "made" | "stay" | "hungry";

interface PairJointDef { id: string; name: string; ages: [number, number]; parts: { name: string; by: string[]; need: number; steps: string[] }[]; text: string; later: string; money?: number; heads: string[]; tails: string[] }
interface PairGiftDef { id: string; name: string; by: string[]; ages?: [number, number]; need: number; peek: string[]; open: string }
interface PairServeDef { ask: string; yes: string; does: { t: string; ages?: [number, number]; season?: string }[] }
interface PairContent {
  numbers: { total: number; serve: number; nudge: number; close: number; sec: number; offer: number; lead: number; again: number; gift: number; big: number; bigTop: number };
  joints: PairJointDef[];
  bets: { kinds: { id: PairBetKind; name: string; goal?: number; days: number; win: string; late: string }[]; tie: string; stakes: { id: PairStake; name: string; rounds?: number }[]; signs: string[]; sly: string; paid: string };
  serve: { hungry: PairServeDef; tired: PairServeDef; low: PairServeDef; wall: PairServeDef; no: string; thanks: string[] };
  gifts: PairGiftDef[];
  keep: { id: string; label: string; back: string }[];
  cheer: { up: string[]; made: string[]; did: string[] };
  chat: { [line: string]: string[] };
  orders: { [line: string]: [string, string][] };
  /** 手上只练成一小步，拿从前做成的顶上（music、paint） */
  again: { [line: string]: string[] };
  /** 手上在练指头，现学一小段 */
  learn: string[];
  instead: string[];
  bond: { gain: { [k in PairGain]: number }; levels: { need: number; name: string; perk: string }[]; talks: [string, string, string?][]; hands: [string, string][] };
}
type PairGain = "add" | "done" | "serve" | "bet" | "gift" | "hand" | "give";
interface PursuitContent { pair: PairContent }

interface PairTwo { qing: number; mei: number }
/** 等 TA 点头的一件事。left 还摆几秒 */
interface PairOffer { n: number; by: Role; kind: "joint" | "bet"; id: string; stake?: PairStake; left: number }
interface PairState {
  /** 出过几句话；近来的几句，to 是只给谁看的，by 是谁嘴里说的（写了 by 的冒在那个人头上）。k 是哪一类，客户端照它挑怎么演 */
  n: number;
  news: { n: number; k: string; t: string; to?: Role; by?: Role; /** 只演不出字 */ quiet?: true }[];
  offer?: PairOffer;
  joint?: { id: string; parts: number[]; need: number[]; who: PairTwo; hob: { [id: string]: number }; turn: number; slow?: boolean; /** 走到哪儿，报过几回 */ said?: number };
  /** 做成了，正一人起半个名字。a 挑前半个，另一个挑后半个 */
  naming?: { id: string; a: Role; h: number[]; t: number[]; ph?: number; pt?: number; left: number; who: PairTwo; p: string };
  bet?: { kind: PairBetKind; stake: PairStake; by: Role; have: PairTwo; way: { [R in Role]?: string }; until: number };
  /** 输了欠着的。lead：赢的先挑（pick），再做 left 轮；serve、sign：left 秒 */
  owe?: { who: Role; stake: PairStake; left: number; pick?: [string, string][]; way?: string; back?: [string, string]; sign?: string };
  /** 正偷偷做着的，按做的人记 */
  secret: { [R in Role]?: { id: string; n: number; peek: number; day: number } };
  /** 谁跟 TA 点了一样，还等着：TA 在这条线上下一样做成了就送过来 */
  want?: { [R in Role]?: { line: string; i: number; day: number; /** 点的那会儿 up 走到几秒 */ at: number } };
  /** 搁在谁枕头边、还没拆的 */
  box: { [R in Role]?: { id: string; by: Role } };
  kept: { id: string; by: Role; how: string; age: number }[];
  done: { id: string; title: string; age: number; who: PairTwo; /** 上回又碰上它是几岁 */ back?: number }[];
  serve: PairTwo; win: PairTwo; sly: PairTwo;
  /** 替对门拿过几回主意（「听 TA 的」） */
  heed?: PairTwo;
  /** 点的那些，收到过几样 */
  given?: PairTwo;
  /** 几样钟：还差几秒 */
  t: { [k: string]: number };
  /** 谁卡住了、点了「问 TA」，喊真人过去。callLeft 还等几秒，没应就照旧算问过了 */
  call?: Role; callLeft?: number;
  /** 正走过去照顾 TA 的 */
  going: { [R in Role]?: { need: PairNeed; i: number; left: number } };
  /** 这会儿摆得出来的几件（合做的 id），换了一件再抽 */
  menu: string[];
  /** 进了长卷、下一跳发出去的 */
  out?: LogEntry[];
  /** 每个人添过几笔、做成过几样（一直往上数）；另一个人上回还在的时候，数到哪儿了 */
  tally?: { [R in Role]?: PairTally };
  here?: { [R in Role]?: PairTally };
  /** 停下来的日子一共走了几秒（现实里的）：夜里一下跳过去的不算，不然睡一觉就当人出去了 */
  up?: number;
  /** 刚做成一件：go 那个走到另一个跟前，凑一块儿看 */
  meet?: { go: Role; on: boolean; left: number };
  /** 说好了不往 TA 跟前搬的（平常在哪儿都做得了的，就搬到 TA 跟前做） */
  apart?: { [R in Role]?: true };
  /** 合做顺手了：摆好一件自己接下一件，不再问 */
  flow?: boolean;
  /** 答应过照看 TA 的：往后看见 TA 饿了累了自己就过去 */
  kind?: { [R in Role]?: true };
  /** 搭伙攒了多少（两个人合着算） */
  xp?: number;
  /** 今天从哪儿数起，和今天最要紧的一桩（天黑那几秒摆出来） */
  day?: PairDay;
  /** 一个说了半句，另一个过两秒接上 */
  echo?: { by: Role; t: string; left: number };
  /** 近来叫过的好，先不重 */
  said: string[];
}

/** at 是那会儿的 up */
interface PairDay { xp: number; add: PairTwo; serve: PairTwo; top: number; best: string }
interface PairTally { add: number; made: number; lv: number; at: number }

/** quiet 是只进长卷，不再弹一张小纸条：屏幕上已经另外演过了 */
interface LogEntry { quiet?: boolean }
interface LifeState { pair?: PairState }

var PAIR_NEWS = 6;
var PAIR_NEEDS: PairNeed[] = ["wall", "hungry", "tired", "low"];
/** 饿到几成、累到几成、闷到几成，对门看得出来（人自己要到 25、12、15 才停手去吃、去歇） */
var PAIR_AT = { hungry: 42, tired: 30, low: 30 };
/** 电脑陪着的那个想几秒才答应 */
var PAIR_THINK = 4;
/** 天黑那张小条只写得下一桩：哪样要紧些 */
var PAIR_BEST: { [k: string]: number } = { named: 8, give: 7, kept: 6, win: 5, tie: 4, later: 3, serve: 2, step: 1 };
/** 说过的话记几句，记着的先不重 */
var PAIR_SAID = 80;
/** 夸一句，隔几秒才夸下一句：升级、头一回做成的；别的 */
var PAIR_CHEER = [120, 480];
/** 到 TA 跟前站多远 */
var PAIR_NEAR = 84;
/** 隔了几秒没露面，回来才讲一遍 TA 这阵子做了什么 */
var PAIR_AWAY = 120;
/** 做成的东西隔几年能再碰上一回 */
var PAIR_LATER = 7;
/** 搭伙到几级多出来什么，先后和 pair.yaml 的 bond.levels 对着 */
var PAIR_PERKS = { touch: 2, talk: 3, hand: 4, kind: 5, lean: 6, gift: 7, hands: 8, old: 9, hug: 10 };
/** 做成一样那会儿，照岁数和级数做个什么动作（3D 的双人动作，client/scripts/world3d/duo3d.gd） */
var PAIR_TOUCH: { [stage: string]: [string, string] } = { childhood: ["clap", "whisper"], teen: ["bump", "whisper"], young: ["bump", "arm"], middle: ["collar", "arm"], old: ["collar", "arm"] };
/** 起完名字，别的问话至少再等几秒 */
var PAIR_HUSH = 75;
/** 赌完一回（或者说了先不了）歇多久再问赌不赌 */
var PAIR_BET_AGAIN = 1500;
/** 盼头里「满几件」的几级；一辈子要合着做过几样不一样的 */
var PAIR_STEPS = [4, 8, 14, 22, 32, 45];
var PAIR_KINDS = 20;
/** 挨着做的时候站多远：平常、TA 在水里或者绕着跑的 */
var PAIR_SIDE = [130, 230];
/** 端茶倒水、挂牌子：现实里几秒（平常快慢的一天） */
var PAIR_OWE = 300;

function pairNew(): PairState {
  return { n: 0, news: [], secret: {}, box: {}, kept: [], done: [], serve: { qing: 0, mei: 0 }, win: { qing: 0, mei: 0 }, sly: { qing: 0, mei: 0 }, t: {}, going: {}, menu: [], said: [] };
}

function pairOf(s: LifeState): PairState {
  var P = s.pair || (s.pair = pairNew());
  if (!P.day) P.day = pairMark(P); // 旧存档半路接上的，从这会儿数起
  return P;
}

/** 两个人都在世上，才有两个人的事 */
function pairBoth(s: LifeState): boolean {
  return freeAlive(s, "qing") && freeAlive(s, "mei");
}

function pairFind<T extends { id: string }>(list: T[], id: string): T | null {
  for (var i = 0; i < list.length; i++) if (list[i].id === id) return list[i];
  return null;
}

/** 按人记的那几格：整条换掉，不就地加键 */
function pairPut<T>(m: { [R in Role]?: T }, role: Role, v: T | null): { [R in Role]?: T } {
  var out: { [R in Role]?: T } = {}, you = lifeOther(role);
  if (m[you] !== undefined) out[you] = m[you];
  if (v !== null) out[role] = v;
  return out;
}

function pairClock(P: PairState, k: string, sec: number): void {
  var t = pursuitCopy(P.t);
  t[k] = sec;
  P.t = t;
}

function pairReady(P: PairState, k: string): boolean {
  return !(P.t[k] > 0);
}

/** 屏上怎么叫：起过外号的叫外号，和右上角那块牌子一样（docs/PRANK.md 第三节） */
function pairNick(s: LifeState, r: Role): string { return nickName(s, r) || s.persons![r].name; }

/** 字里头的 {a} {b} 换成名字：a 是动手的那个。book 是记进长卷的，写本名 */
function pairWords(s: LifeState, t: string, a: Role, book?: boolean): string {
  return t.split("{a}").join(book ? s.persons![a].name : pairNick(s, a)).split("{b}").join(book ? s.persons![lifeOther(a)].name : pairNick(s, lifeOther(a)));
}

function pairSay(s: LifeState, k: string, text: string, a: Role, to?: Role): void {
  var P = pairOf(s), one: PairState["news"][0] = { n: ++P.n, k: k, t: pairWords(s, text, a) };
  if (to) one.to = to;
  var top = PAIR_BEST[k] || 0, d = P.day || (P.day = pairMark(P));
  if ((!to || k === "serve") && top > d.top && one.t.indexOf("你") < 0) { d.top = top; d.best = k === "named" ? "两个人做成了《" + one.t.split("|")[0] + "》" : one.t; }
  P.news = P.news.concat([one]).slice(-PAIR_NEWS);
}

/** 刚说的那句只演动作，不出字：头几回新鲜，往后天天念叨就吵了 */
function pairHush(P: PairState): void { P.news[P.news.length - 1].quiet = true; }

/** 今天从这儿数起 */
function pairMark(P: PairState): PairDay {
  var n = function (r: Role): number { return P.tally && P.tally[r] ? P.tally[r]!.add : 0; };
  return { xp: P.xp || 0, add: { qing: n("qing"), mei: n("mei") }, serve: { qing: P.serve.qing, mei: P.serve.mei }, top: 0, best: "" };
}

/** 天黑那张小条：攒了多少，各添几笔、各帮几回，最要紧的一桩，明天头一样盼什么 */
function pairToday(s: LifeState, c: Content): any[] {
  var P = s.pair!, d = P.day || pairMark(P), n = pairMark(P), X = c.pursuits!.pair, lv = pairLv(s, c), up = X.bond.levels[lv], left = 0, next = "";
  if (P.joint) for (var i = 0; i < P.joint.need.length; i++) left += Math.max(0, P.joint.need[i] - P.joint.parts[i]);
  if (P.joint && left) next = "再添 " + left + " 笔，" + pairFind(X.joints, P.joint.id)!.name + "就做成了";
  else if (up && up.need - n.xp <= 30) next = "再攒 " + Math.ceil(up.need - n.xp) + "，搭伙就到 " + (lv + 1) + " 级";
  else if (P.bet && s.free) next = P.bet.until - s.free.day > 1 ? "赌的那件，还剩 " + (P.bet.until - s.free.day) + " 天" : "赌的那件，天亮就分输赢";
  else if (up) next = "搭伙 " + (lv + 1) + " 级：" + up.perk;
  return [Math.round((n.xp - d.xp) * 10) / 10, n.add.qing - d.add.qing, n.serve.qing - d.serve.qing, n.add.mei - d.add.mei, n.serve.mei - d.serve.mei, d.best, next];
}

/** 搭伙几级 */
function pairLv(s: LifeState, c: Content): number {
  var x = s.pair && s.pair.xp || 0;
  return c.pursuits!.pair.bond.levels.filter(function (l) { return x >= l.need; }).length;
}

/** 往搭伙里攒一笔；过了一级，两边一起知道，进长卷 */
function pairGain(s: LifeState, c: Content, k: PairGain): void {
  var P = pairOf(s), was = pairLv(s, c), B = c.pursuits!.pair.bond;
  P.xp = Math.round(((P.xp || 0) + B.gain[k]) * 10) / 10;
  var lv = pairLv(s, c);
  if (lv <= was) return;
  var l = B.levels[lv - 1];
  pairSay(s, "grow", lv + "|" + l.name + "|" + l.perk, "qing");
  for (var i = 0; i < ROLES.length; i++) lifeApplySelf(s.persons![ROLES[i]], { mood: 15 });
  pairClose(s, c, 1.5);
  pairLog(s, lifeEntry(s, "pursuit", "两个人搭伙到了 " + lv + " 级：" + l.name + "。" + l.perk + "。"));
}

/** 进长卷；下一跳交出去广播 */
function pairLog(s: LifeState, e: LogEntry): void {
  var P = pairOf(s);
  e.quiet = true;
  s.log.push(e);
  P.out = (P.out || []).concat([e]);
}

function pairOut(P: PairState): LogEntry[] {
  var out = P.out || [];
  delete P.out;
  return out;
}

/** 亲近：和一起练同一样共用一个岁数的顶（common.yaml 的 close） */
function pairClose(s: LifeState, c: Content, add: number): void {
  var yr = pursuitYear(s.persons!.qing, lifeAgeAt(s.turn));
  if (yr.close >= c.pursuits!.close) return;
  var was = s.bond.close;
  lifeApplyBond(s, c, { close: add });
  yr.close = Math.round((yr.close + Math.max(0.05, s.bond.close - was)) * 100) / 100;
}

// ---------- 合做一件 ----------

function pairFits(by: string[], def: PursuitDef): boolean {
  return by.indexOf("any") >= 0 || by.indexOf(def.line) >= 0 || by.indexOf(def.id) >= 0;
}

/** 这个人够得着哪些爱好（岁数、标记合） */
function pairCan(s: LifeState, c: Content, role: Role, by: string[]): PursuitDef[] {
  var p = s.persons![role], age = lifeAgeAt(s.turn);
  return c.pursuits!.list.filter(function (d) { return pairFits(by, d) && age >= d.ages[0] && age <= d.ages[1] && pursuitMeets(p, age, d.requires); });
}

function pairJointOk(s: LifeState, c: Content, j: PairJointDef): boolean {
  var age = lifeAgeAt(s.turn);
  if (age < j.ages[0] || age > j.ages[1]) return false;
  return j.parts.every(function (x) { return ROLES.some(function (r) { return pairCan(s, c, r, x.by).length > 0; }); }) &&
    ROLES.every(function (r) { return j.parts.some(function (x) { return pairCan(s, c, r, x.by).length > 0; }); });
}

function pairNeedAll(j: PairJointDef): number {
  return j.parts.reduce(function (a, x) { return a + x.need; }, 0);
}

function pairSum(list: number[]): number {
  return list.reduce(function (a, b) { return a + b; }, 0);
}

/** 抽三件摆出来：没做过的先来，两个人手上正做的都添得进去的先来，头几件挑小的 */
function pairMenu(s: LifeState, c: Content): string[] {
  var P = pairOf(s), f = s.free, all = c.pursuits!.pair.joints.filter(function (j) { return pairJointOk(s, c, j); });
  var fresh = all.filter(function (j) { return !P.done.some(function (d) { return d.id === j.id; }); });
  var rows = (fresh.length >= 2 ? fresh : all).map(function (j) {
    var v = freeRand(s) * 1.2, on: number[] = [];
    for (var i = 0; i < ROLES.length; i++) {
      var d = f && f.who[ROLES[i]], def = d && pursuitFind(c, d.id);
      if (!def) continue;
      for (var k = 0; k < j.parts.length; k++) if (pairFits(j.parts[k].by, def)) { v += 1; if (on.indexOf(k) < 0) { on.push(k); v += 0.6; } break; }
    }
    v -= (j.parts.length - on.length) * 1.2; // 两个人这会儿谁也不搭的那几样活，越少越好
    v -= P.done.length < 2 ? pairNeedAll(j) / 14 : 0;
    return { id: j.id, v: v };
  });
  rows.sort(function (a, b) { return b.v - a.v || (a.id < b.id ? -1 : 1); });
  return rows.slice(0, 3).map(function (r) { return r.id; });
}

function pairJointStart(s: LifeState, c: Content, id: string, head?: string, by?: Role): void {
  var P = pairOf(s), j = pairFind(c.pursuits!.pair.joints, id)!;
  // 头一件两三分钟就成，往后一件比一件大
  var N = c.pursuits!.pair.numbers, k = Math.min(N.bigTop, 1 + P.done.length * N.big);
  P.joint = { id: id, parts: j.parts.map(function () { return 0; }), need: j.parts.map(function (x) { return Math.round(x.need * k); }), who: { qing: 0, mei: 0 }, hob: {}, turn: s.turn };
  P.menu = [];
  P.flow = true;
  pairSay(s, "joint", (head || "说好了，两个人合做：") + j.name, by || "qing");
}

/** 我这会儿做的，添得进哪一样活。-1 是添不进 */
function pairPart(s: LifeState, c: Content, role: Role, def: PursuitDef): number {
  var P = s.pair, o = P && P.joint, j = o && pairFind(c.pursuits!.pair.joints, o.id);
  if (!o || !j) return -1;
  for (var i = 0; i < j.parts.length; i++) if (o.parts[i] < o.need[i] && pairFits(j.parts[i].by, def)) return i;
  return -1;
}

/** 答应过照看 TA 的，往后看见 TA 饿了累了自己就过去，不用回回来问 */
function pairKind(s: LifeState, c: Content, role: Role): void {
  var P = pairOf(s), d = s.free!.who[role], need = (P.kind && P.kind[role]) || pairLv(s, c) >= PAIR_PERKS.kind ? pairNeed(s, lifeOther(role)) : null;
  if (need && !P.call && !P.meet && d && d.st === "do" && !d.hear && !d.err && pairReady(P, "s_" + role) && freeRand(s) < 0.006) pairServeStart(s, c, role, need);
}

/** 剩下的活两个人手上都不搭（一个弹琴一个看书，还差张封面）：抽空也做，慢一半，别就此搁死在那儿 */
function pairStuck(s: LifeState, c: Content, role: Role): boolean {
  var ta = s.free && s.free.who[lifeOther(role)], td = ta && pursuitFind(c, ta.id);
  return !td || pairPart(s, c, lifeOther(role), td) < 0;
}

/** 做完一轮，往那件东西里添一笔。一个人添过了六成半，再往里添就慢一半：等着 TA 来，可也不用干等 */
function pairAdd(s: LifeState, c: Content, role: Role, def: PursuitDef): void {
  var at = pairPart(s, c, role, def), stuck = at < 0 && !!s.pair && !!s.pair.joint && pairStuck(s, c, role);
  if (stuck) at = s.pair!.joint!.parts.map(function (v, i) { return v < s.pair!.joint!.need[i]; }).indexOf(true);
  if (at < 0) return;
  var P = pairOf(s), o = P.joint!, j = pairFind(c.pursuits!.pair.joints, o.id)!, x = j.parts[at], n = o.parts[at] + 1;
  if (stuck || o.who[role] >= Math.ceil(pairSum(o.need) * c.pursuits!.pair.numbers.total)) { o.slow = !o.slow; if (o.slow) return; }
  o.parts = o.parts.map(function (v, i) { return i === at ? n : v; });
  o.who[role]++;
  pairGain(s, c, "add");
  var y = pairTally(s, role);
  y.add++;
  P.tally = pairPut(P.tally || {}, role, y);
  var hob = pursuitCopy(o.hob);
  hob[def.id] = (hob[def.id] || 0) + 1;
  o.hob = hob;
  var a = Math.floor(((n - 1) * x.steps.length) / o.need[at]), b = Math.floor((n * x.steps.length) / o.need[at]);
  if (b > a && n < o.need[at] && (!o.said || (o.said === 1 && pairSum(o.parts) >= pairSum(o.need) / 2))) { o.said = (o.said || 0) + 1; pairSay(s, "step", x.steps[b - 1], role); } // 开头、过半才说（末一步有「齐了」「做成了」），中间看条往前走
  if (n === o.need[at] && j.parts.length > 1 && !o.parts.every(function (v, i) { return v >= o.need[i]; })) {
    var rest = j.parts.filter(function (y, i) { return o.parts[i] < o.need[i]; }).map(function (y) { return y.name; });
    pairSay(s, "part", x.name + "齐了，还差" + rest.join("、"), role);
  }
  if (!o.parts.every(function (v, i) { return v >= o.need[i]; })) return;
  // 都齐了：一人起半个名字
  var top = def.id;
  for (var id in o.hob) if (o.hob[id] > (o.hob[top] || 0)) top = id;
  var pickOf = function (len: number) { var out: number[] = []; while (out.length < 3) { var k = Math.floor(freeRand(s) * len); if (out.indexOf(k) < 0) out.push(k); } return out; };
  P.naming = { id: j.id, a: freeRand(s) < 0.5 ? "qing" : "mei", h: pickOf(j.heads.length), t: pickOf(j.tails.length), left: c.pursuits!.pair.numbers.offer + 15, who: o.who, p: top };
  delete P.joint;
  P.meet = { go: lifeOther(role), on: false, left: 40 };
  pairSay(s, "made", j.text, role);
}

/** 做成了：一个放下手里的走过去，到了跟前两个人一块儿站一会儿，再各回各的。走不开就算了，不耽误起名字 */
function pairMeet(s: LifeState, c: Content, sec: number): void {
  var P = pairOf(s), m = P.meet!, a = s.world!.actors[lifeOther(m.go)]!, d = s.free!.who[m.go], word = "一块儿看成品", lv = pairLv(s, c), kin = PAIR_TOUCH[kidStage(lifeAgeAt(s.turn))];
  // 搭伙到几级，凑到一块儿的时候做个什么动作
  var act = lv >= PAIR_PERKS.hug ? "kin_hug" : lv >= PAIR_PERKS.lean && kin ? "kin_" + kin[1] : lv >= PAIR_PERKS.touch && kin ? "kin_" + kin[0] : "photo_take", stay = act === "photo_take" ? 7 : 10;
  if ((m.left -= sec) <= 0) { delete P.meet; return; }
  if (!m.on) { m.on = !freeSend(s, c, m.go, [a.x + (a.x > 240 ? -PAIR_NEAR : PAIR_NEAR), a.y], act, stay, word); return; }
  if (!d || !d.err) { delete P.meet; return; }
  if (!d.err.on) return;
  freeSend(s, c, lifeOther(m.go), [a.x, a.y], act, stay, word);
  delete P.meet;
}

/** 两半名字都有了：合起来，记下，两个人都有得赚 */
function pairNamed(s: LifeState, c: Content): void {
  var P = pairOf(s), g = P.naming!, j = pairFind(c.pursuits!.pair.joints, g.id)!, title = j.heads[g.h[g.ph!]] + j.tails[g.t[g.pt!]];
  delete P.naming;
  s.free!.hushNow = Math.max(s.free!.hushNow || 0, PAIR_HUSH); // 才答完两格，别的先等一等
  s.free!.nextKnock = Math.max(s.free!.nextKnock || 0, PAIR_HUSH);
  P.done = P.done.concat([{ id: j.id, title: title, age: lifeAgeAt(s.turn), who: g.who }]).slice(-60);
  var lead: Role = g.who.qing >= g.who.mei ? "qing" : "mei", lv = Math.max(pursuitLv(s.persons!.qing, g.p), pursuitLv(s.persons!.mei, g.p));
  var last = s.works && s.works.length ? s.works[s.works.length - 1].id : 0;
  pursuitKeep(s, c, { id: last + 1, p: g.p, m: "", by: lead, with: true, age: lifeAgeAt(s.turn), turn: s.turn, title: title, q: Math.round(lifeClamp(48 + lv * 5 + (freeRand(s) - 0.5) * 16, 30, 100)), tag: "joint", at: s.free ? freeWhere(s, c, lead) : "" });
  for (var i = 0; i < ROLES.length; i++) {
    var p = s.persons![ROLES[i]], d = s.free && s.free.who[ROLES[i]];
    lifeApplySelf(p, { mood: 20 });
    if (j.money) p.money = Math.round((p.money + j.money) * 10) / 10;
    lifeAddFlags(p, ["pair_joint", "pj_" + j.id]);
    if (d) { d.gift = (d.gift || 0) + 20; d.spark = Math.max(d.spark, c.pursuits!.spark.rounds); }
  }
  pairClose(s, c, 2);
  pairClock(P, "lead", c.pursuits!.pair.numbers.again * (pairSelf(s, "qing") || pairSelf(s, "mei") ? 2 : 1)); // 电脑陪着的歇久一点，少问一个人几句
  var e = lifeEntry(s, "pursuit", pairWords(s, "{a}和{b}合着做成了一件：" + j.name + "，一人起了半个名字，叫《" + title + "》。", lead, true));
  pairLog(s, e);
  pairGain(s, c, "done");
  pairSay(s, "named", title + "|" + j.name + "|" + g.a, lead); // 名字、是件什么、前半个谁起的
}

/** 替自己过日子的那个：手上这样添不进去，就换一样添得进去的 */
function pairLead(s: LifeState, c: Content, role: Role): void {
  var P = s.pair, f = s.free!, d = f.who[role], ta = f.who[lifeOther(role)], o = P && P.joint;
  if (!o || !d || !d.self || d.hear || d.err || (P!.owe && P!.owe.who === role)) return;
  var at = pairPart(s, c, role, pursuitFind(c, d.id)!), his = ta && !ta.hear ? pairPart(s, c, lifeOther(role), pursuitFind(c, ta.id)!) : -1;
  if (at >= 0 && (at !== his || o.parts.filter(function (v, i) { return v < o!.need[i]; }).length < 2)) return; // 添得进，TA 也没在添这一样；或者只剩这一样了
  pairGo(s, c, role, null);
}

/** 去做那件东西里的一样活：练得最久的那样爱好里，做得了的最高的一种。part 是 null 就挑 TA 没在添的那样 */
function pairGo(s: LifeState, c: Content, role: Role, part: number | null): string | null {
  var P = s.pair, o = P && P.joint, j = o && pairFind(c.pursuits!.pair.joints, o.id);
  if (!o || !j) return "手上没有合着做的东西";
  var ta = s.free && s.free.who[lifeOther(role)], td = ta && pursuitFind(c, ta.id), his = td ? pairPart(s, c, lifeOther(role), td) : -1, best: { d: PursuitDef; w: PursuitWay; v: number } | null = null;
  for (var i = 0; i < j.parts.length; i++) {
    if (o.parts[i] >= o.need[i] || (part !== null && part !== i)) continue;
    var list = pairCan(s, c, role, j.parts[i].by);
    for (var k = 0; k < list.length; k++) {
      var w = pairWay(s, c, role, list[k]), v = pursuitLv(s.persons![role], list[k].id) + (i === his ? -20 : 0);
      if (w && (!best || v > best.v)) best = { d: list[k], w: w, v: v };
    }
  }
  if (!best) return "这样你还做不来";
  var self = !!(s.free && s.free.who[role] && s.free.who[role]!.self);
  return freeDo(s, c, role, best.d.id, best.w.id, self);
}

/** 这样爱好里做得了的最高的一种（不要两个人的、冲着 TA 的） */
function pairWay(s: LifeState, c: Content, role: Role, d: PursuitDef): PursuitWay | null {
  var best: PursuitWay | null = null;
  for (var i = 0; i < d.ways.length; i++) {
    var w = d.ways[i];
    if (w.who === "duo" || w.near || pursuitCant(s, c, role, d, w) || !freePlace(s, c, role, w)) continue;
    if (!best || w.lv > best.lv) best = w;
  }
  return best;
}

// ---------- 挨着做 ----------

/** 在 TA 跟前了：同一片地方，隔不了几步 */
function pairBeside(s: LifeState): boolean {
  var a = s.world!.actors.qing, b = s.world!.actors.mei;
  return !!a && !!b && a.y === b.y && Math.abs(a.x - b.x) <= PAIR_SIDE[1] + 20;
}

/** 这个人的活在哪儿都做得了，就搬到 TA 跟前去做。返回搬没搬 */
function pairSide(s: LifeState, c: Content, role: Role): boolean {
  var P = pairOf(s), f = s.free!, d = f.who[role], ta = f.who[lifeOther(role)], def = d && pursuitFind(c, d.id), way = def && pursuitWay(def, d!.way), host = ta && pursuitFind(c, ta.id);
  if (!d || !ta || !way || !host || (P.apart && P.apart[role])) return false;
  if (!way.anywhere || way.near || way.who === "duo" || d.hear || d.err || ta.hear || ta.err || ta.st !== "do" || (d.st !== "do" && d.st !== "go")) return false;
  if (def!.line === "work" || host.line === "work") return false; // 上班的各在各的单位
  var off = PAIR_SIDE[host.id === "swim" || host.id === "run" ? 1 : 0], to: [number, number] = [ta.to[0] + (ta.to[0] > 400 ? -off : off), ta.to[1]];
  if (Math.abs(d.to[1] - to[1]) < 1 && Math.abs(d.to[0] - ta.to[0]) <= off + 1) return false; // 已经挨着了，或者正往那儿走
  if (freeTravel(s, c, role, to, FREE_ENTER)) return false;
  d.sp = null;
  d.to = to;
  d.st = "go";
  return true;
}

/** 隔几秒看一眼：谁的活搬得动，谁就搬过去。两个人都搬得动，后动手的那个搬 */
function pairSides(s: LifeState, c: Content): void {
  var P = pairOf(s), f = s.free!, a = f.who.qing, b = f.who.mei;
  if (!a || !b || !pairReady(P, "side")) return;
  pairClock(P, "side", 4);
  var first: Role = a.n < b.n ? "qing" : "mei";
  if (pairSide(s, c, first) || pairSide(s, c, lifeOther(first))) return;
  // 挨着做着，隔一阵冒一句
  if (!pairBeside(s) || a.st !== "do" || b.st !== "do" || !pairReady(P, "chat")) return;
  pairClock(P, "chat", 150 + freeRand(s) * 120);
  var by: Role = freeRand(s) < 0.5 ? "qing" : "mei", def = pursuitFind(c, f.who[lifeOther(by)]!.id)!, says = c.pursuits!.pair.chat;
  var all = (says[def.id] || []).concat(def.id === def.line ? [] : says[def.line] || []);
  if (P.echo) return;
  if (pairLv(s, c) >= PAIR_PERKS.talk && freeRand(s) < 0.5) {
    var talks = pairTalks(s, c, by), fresh = talks.filter(function (x) { return P.said.indexOf(x[0]) < 0; });
    pairTalk(s, by, (fresh.length ? fresh : talks)[Math.floor(freeRand(s) * (fresh.length || talks.length))]);
    return;
  }
  var list = all.filter(function (t) { return P.said.indexOf(t) < 0; });
  if (!list.length) return;
  var t = list[Math.floor(freeRand(s) * list.length)];
  P.said = P.said.concat([t]).slice(-PAIR_SAID);
  pairSay(s, "chat", t, by);
  P.news[P.news.length - 1].by = by;
}

/** 这会儿说得着的：岁数、季节、早晚对得上；提得出一起做成过什么、对面近来做成了什么 */
function pairTalks(s: LifeState, c: Content, by: Role): [string, string, string?][] {
  var P = pairOf(s), hour = s.free!.min / 60, now = [kidStage(lifeAgeAt(s.turn)) as string, lifeTimeAt(s.turn).season as string, hour < 10 ? "morning" : hour >= 20 ? "night" : ""];
  var work = !!pairWork(s, lifeOther(by));
  return c.pursuits!.pair.bond.talks.filter(function (x) {
    if (x[2] && now.indexOf(x[2]) < 0) return false;
    return (x[0].indexOf("{t}") < 0 || P.done.length > 0) && (x[0].indexOf("{n}") < 0 || P.done.length > 4) && (x[0].indexOf("{w}") < 0 || work);
  });
}

/** 名字自己带着书名号的，不再套一层引号 */
function pairQuote(title: string): string { return title.charAt(0) === "《" ? title : "「" + title + "」"; }

/** 这个人自己近来做成的一样叫什么 */
function pairWork(s: LifeState, role: Role): string {
  var all = (s.works || []).filter(function (w) { return w.by === role && !w.with; });
  return all.length ? all[all.length - 1].title : "";
}

/** 算得上一首、一幅的作品标签：拿得出来给人听、给人看（墙上那幅搬不动，「大横按」不是歌） */
var PAIR_PIECE: { [line: string]: string[] } = { music: ["cover", "song", "disc"], paint: ["crayon", "pencil", "water", "portrait", "illustration", "oil"] };

/** 这条线上自己从前做成的 */
function pairOlds(s: LifeState, role: Role, line: string): PursuitWork[] {
  return (s.works || []).filter(function (w) {
    if (w.by !== role || w.with) return false;
    return w.tag ? PAIR_PIECE[line].indexOf(w.tag) >= 0 : line === "music" && /^v_mu_(?!.*(busk|bridge|window)$)/.test(w.m); // v_ 是会换名字的那几首（「胡同口的动静」）；摆摊、桥洞、窗户底下的写的是地方，不是歌
  });
}

/** 这样乐器几级会的歌都有哪几首（内容里标着 cover 的） */
function pairTunes(s: LifeState, role: Role, def: PursuitDef): string[] {
  var e = s.persons![role].pursuits && s.persons![role].pursuits![def.id], lv = e ? e.lv : 0, out: string[] = [];
  def.ways.forEach(function (way) { (way.makes || []).forEach(function (m) { if (m.tag === "cover" && (m.lv || way.lv || 0) <= lv && m.title.indexOf("{") < 0) out.push(m.title); }); });
  return out;
}

function pairFill(s: LifeState, t: string, by: Role): string {
  var P = pairOf(s), d = P.done[(P.done.length * 7 + P.n) % Math.max(1, P.done.length)];
  return t.replace("{t}", d ? d.title : "").replace("{n}", String(P.done.length)).replace(/「?\{w\}」?/, pairQuote(pairWork(s, lifeOther(by))));
}

/** 一个说半句，另一个接下半句 */
function pairTalk(s: LifeState, by: Role, two: [string, string, string?]): void {
  var P = pairOf(s);
  P.said = P.said.concat([two[0]]).slice(-PAIR_SAID);
  pairSay(s, "chat", pairFill(s, two[0], by), by);
  P.news[P.news.length - 1].by = by;
  P.echo = { by: lifeOther(by), t: pairFill(s, two[1], by), left: 2.6 };
}

function pairEcho(s: LifeState, sec: number): void {
  var P = pairOf(s), e = P.echo;
  if (!e) return;
  if ((e.left -= sec) > 0) return;
  delete P.echo;
  pairSay(s, "chat", e.t, e.by);
  P.news[P.news.length - 1].by = e.by;
}

/** 搭得上手了：挨着做的时候，时不时搭上一手，合着做的那件多添一笔 */
function pairHand(s: LifeState, c: Content, role: Role, def: PursuitDef): void {
  var P = pairOf(s), lv = pairLv(s, c), hands = c.pursuits!.pair.bond.hands;
  if (lv < PAIR_PERKS.hand || !P.joint || !pairBeside(s) || freeRand(s) >= (lv >= PAIR_PERKS.hands ? 0.2 : 0.1)) return;
  pairAdd(s, c, role, def);
  pairGain(s, c, "hand");
  if (!P.echo && pairReady(P, "hand")) { pairClock(P, "hand", 420); var quick = hands.filter(function (x) { return P.said.indexOf(x[0]) < 0; }); if (!quick.length) quick = hands; pairTalk(s, role, quick[Math.floor(freeRand(s) * quick.length)]); }
}

/** 好些年前合着做的那样，这会儿又碰上了：谁也不用点，两个人都看得见，进长卷 */
function pairLater(s: LifeState, c: Content): void {
  var P = pairOf(s), f = s.free!, a = f.who.qing, b = f.who.mei, age = lifeAgeAt(s.turn);
  if (!a || !b || a.n + b.n < 4 || P.meet || P.naming || !pairReady(P, "later")) return;
  var fond = pairLv(s, c) >= PAIR_PERKS.old;
  pairClock(P, "later", (420 + freeRand(s) * 300) * (fond ? 0.5 : 1));
  var old = P.done.filter(function (d) { return age - (d.back || d.age) >= (fond ? PAIR_LATER - 3 : PAIR_LATER) && !!pairFind(c.pursuits!.pair.joints, d.id); });
  if (!old.length) return;
  var x = old[Math.floor(freeRand(s) * old.length)], text = pairFind(c.pursuits!.pair.joints, x.id)!.later.replace("{t}", x.title);
  P.done = P.done.map(function (d) { return d === x ? { id: d.id, title: d.title, age: d.age, who: d.who, back: age } : d; });
  for (var i = 0; i < ROLES.length; i++) lifeApplySelf(s.persons![ROLES[i]], { mood: 10 });
  pairClose(s, c, 1);
  pairSay(s, "later", text, "qing");
  pairLog(s, lifeEntry(s, "pursuit", text + "。"));
}

// ---------- 打赌 ----------

function pairBetStart(s: LifeState, c: Content, kind: PairBetKind, stake: PairStake, by: Role): void {
  var P = pairOf(s), k = pairFind(c.pursuits!.pair.bets.kinds as any[], kind)!, f = s.free!, way: { [R in Role]?: string } = {};
  for (var i = 0; i < ROLES.length; i++) { var d = f.who[ROLES[i]]; if (d) way[ROLES[i]] = d.id; }
  P.bet = { kind: kind, stake: stake, by: by, have: { qing: 0, mei: 0 }, way: way, until: f.day + k.days };
  pairSay(s, "bet", "赌上了：" + k.name + "。输的" + pairFind(c.pursuits!.pair.bets.stakes as any[], stake)!.name, by);
}

/** 问一句赌什么：头一颗总是比谁快的（攒点、做成两样，当天就见输赢），第二颗是比谁熬得住的 */
function pairBetKind(s: LifeState, c: Content, i: number) {
  var P = pairOf(s), n = (s.seed + P.win.qing + P.win.mei) % 2;
  return pairFind(c.pursuits!.pair.bets.kinds as any[], i === 0 ? (n ? "made" : "xp") : n ? "hungry" : "stay")!;
}

/** 赌不赌得成：谁坐得住、谁先饿，得两个人都正做着 */
function pairBetCan(s: LifeState, c: Content, kind: string, stake: string): string | null {
  var P = pairOf(s), B = c.pursuits!.pair.bets, k = pairFind(B.kinds as any[], kind);
  if (!k || !pairFind(B.stakes as any[], stake)) return "没有这种赌法";
  if (!pairBoth(s) || !s.free) return "得两个人都在";
  if (P.bet) return "一回赌一样";
  if (P.owe) return "上一回还没还完呢";
  if (!s.free.who.qing || !s.free.who.mei || s.free.who.qing.hear || s.free.who.mei.hear) return "得两个人都正做着";
  return null;
}

/** 到日子了还没分出来：比一比谁多。只有真一样多才算平手 */
function pairBetDue(s: LifeState, c: Content): void {
  var P = pairOf(s), b = P.bet!, n = b.have;
  if (b.kind === "hungry") n = { qing: Math.round(s.persons!.qing.needs.hunger), mei: Math.round(s.persons!.mei.needs.hunger) }; // 越小越饿
  pairBetEnd(s, c, n.qing === n.mei ? null : n.qing > n.mei ? "qing" : "mei", true);
}

function pairBetEnd(s: LifeState, c: Content, win: Role | null, late?: boolean): void {
  var P = pairOf(s), b = P.bet!, B = c.pursuits!.pair.bets, k = pairFind(B.kinds as any[], b.kind)!;
  delete P.bet;
  pairClock(P, "bet", PAIR_BET_AGAIN);
  if (!win) { pairSay(s, "tie", B.tie, b.by); return; }
  var lose = lifeOther(win), stake = pairFind(B.stakes as any[], b.stake)!;
  P.win[win]++;
  pairGain(s, c, "bet");
  lifeApplySelf(s.persons![win], { mood: 12 });
  lifeApplySelf(s.persons![lose], { mood: 4 });
  pairClose(s, c, 0.6);
  pairSay(s, "win", late ? k.late : k.win, win);
  P.owe = { who: lose, stake: b.stake, left: PAIR_OWE };
  if (b.stake === "sign") P.owe.sign = B.signs[Math.floor(freeRand(s) * B.signs.length)];
  if (b.stake === "lead") { P.owe.left = c.pursuits!.pair.numbers.offer; P.owe.pick = pairOrders(s, c, lose); if (!P.owe.pick.length) delete P.owe; else P.owe.way = ""; }
  if (P.owe && b.stake !== "lead") pairSay(s, "owe", b.stake === "sign" ? "{a}胸前挂上了「" + P.owe.sign + "」，得挂一天" : "{a}这一天给{b}" + stake.name.replace("一天", ""), lose);
}

/** 让输的干点什么去：三样，尽量不是一条线的，也别是 TA 正做着的 */
function pairOrders(s: LifeState, c: Content, role: Role): [string, string][] {
  var now = s.free!.who[role], out: [string, string][] = [], lines: string[] = [], pool = c.pursuits!.list.filter(function (d) { return (!now || d.id !== now.id) && !!pairWay(s, c, role, d); });
  while (out.length < 3 && pool.length) {
    var i = Math.floor(freeRand(s) * pool.length), d = pool.splice(i, 1)[0];
    if (lines.indexOf(d.line) >= 0 && pool.some(function (x) { return lines.indexOf(x.line) < 0; })) continue;
    lines.push(d.line);
    out.push([d.id, pairWay(s, c, role, d)!.id]);
  }
  return out;
}

function pairOrder(s: LifeState, c: Content, i: number): void {
  var P = pairOf(s), o = P.owe, to = o && o.pick && o.pick[i];
  if (!o || !to) return;
  var d = s.free!.who[o.who], self = !!d && !!d.self;
  if (d && !d.hear) o.back = [d.id, d.way];
  var err = freeDo(s, c, o.who, to[0], to[1], self);
  delete o.pick;
  if (err) { delete P.owe; return; }
  o.way = to[1];
  o.left = pairFind(c.pursuits!.pair.bets.stakes as any[], "lead")!.rounds || 3;
  var way = pursuitWay(pursuitFind(c, to[0])!, to[1])!;
  pairSay(s, "owe", "{a}听{b}的，" + way.name + "，三个钟头", o.who);
}

/** 欠着「听安排」的那个换了、停了：耍赖 */
function pairSly(s: LifeState, c: Content): void {
  var P = pairOf(s), o = P.owe;
  if (!o || o.stake !== "lead" || o.pick) return;
  var d = s.free!.who[o.who];
  if (d && d.way === o.way) return;
  P.sly[o.who]++;
  delete P.owe;
  pairSay(s, "sly", c.pursuits!.pair.bets.sly, o.who);
}

/** 三个钟头到了：回去做原来的 */
function pairPaid(s: LifeState, c: Content): void {
  var P = pairOf(s), o = P.owe!, d = s.free!.who[o.who], back = o.back;
  delete P.owe;
  pairSay(s, "paid", c.pursuits!.pair.bets.paid, o.who);
  if (back) freeDo(s, c, o.who, back[0], back[1], !!d && !!d.self);
}

// ---------- 搭把手 ----------

/** TA 这会儿缺什么。没有就 null */
function pairNeed(s: LifeState, role: Role): PairNeed | null {
  var d = s.free && s.free.who[role], p = s.persons![role];
  if (!d || d.st !== "do" || (s.free!.night || 0) > 0) return null;
  var e = pursuitOf(p, d.id);
  if (e && e.wall && !e.wall.how) return "wall";
  if (p.needs.hunger < PAIR_AT.hungry) return "hungry";
  if (p.needs.energy < PAIR_AT.tired) return "tired";
  return p.needs.mood < PAIR_AT.low ? "low" : null;
}

function pairServeStart(s: LifeState, c: Content, by: Role, need: PairNeed): string | null {
  var P = pairOf(s), you = lifeOther(by), def = c.pursuits!.pair.serve[need], age = lifeAgeAt(s.turn), season = lifeTimeAt(s.turn).season;
  if (P.going[by]) return null;
  var can = def.does.map(function (d, i) { return i; }).filter(function (i) { var d = def.does[i]; return (!d.ages || (age >= d.ages[0] && age <= d.ages[1])) && (!d.season || d.season === season); });
  var i = pairFresh(s, can.map(function (x) { return need + x; }), can);
  P.going = pairPut(P.going, by, { need: need, i: i, left: c.pursuits!.pair.numbers.sec });
  pairClock(P, "s_" + by, c.pursuits!.pair.numbers.serve);
  // 手上正做着的：放下活走过去，办完自己回来。手空着的、正吃着歇着的，就算在路上了
  var a = s.world!.actors[you]!;
  freeSend(s, c, by, [a.x + (a.x > 240 ? -PAIR_NEAR : PAIR_NEAR), a.y], need === "hungry" ? "eat" : "listen", c.pursuits!.pair.numbers.sec, pairWords(s, need === "hungry" ? "给{b}端吃的" : "照看{b}", by));
  return null;
}

/** 挑一个近来没用过的，记下。keys 是记的时候叫什么 */
function pairFresh(s: LifeState, keys: string[], of: number[]): number {
  var P = pairOf(s), left = of.map(function (_, i) { return i; }).filter(function (i) { return P.said.indexOf(keys[i]) < 0; });
  if (!left.length) left = of.map(function (_, i) { return i; });
  var at = left[Math.floor(freeRand(s) * left.length)];
  P.said = P.said.concat([keys[at]]).slice(-PAIR_SAID);
  return of[at];
}

/** 到了跟前：真给 */
function pairServeDone(s: LifeState, c: Content, by: Role): void {
  var P = pairOf(s), g = P.going[by]!, S = c.pursuits!.pair.serve, you = lifeOther(by), p = s.persons![you], d = s.free!.who[you];
  P.going = pairPut(P.going, by, null);
  if (g.need === "hungry") lifeApplySelf(p, { hunger: 60, mood: 6 });
  else if (g.need === "tired") lifeApplySelf(p, { energy: 45, mood: 6 });
  else if (g.need === "low") lifeApplySelf(p, { mood: 35 });
  else if (d) {
    pairCalled(s, you);
    if (s.free!.who[by]) s.free!.who[by]!.gift = (s.free!.who[by]!.gift || 0) + 10; // 教一遍，自己也想明白一处
  }
  if (d && (d.st === "eat" || d.st === "rest") && g.need !== "wall") { d.st = "do"; d.m = d.held || 0; } // 正要去吃、去歇的，不用去了
  lifeApplySelf(s.persons![by], { mood: 4 });
  P.serve[by]++;
  pairGain(s, c, "serve");
  pairClose(s, c, c.pursuits!.pair.numbers.close);
  var told = P.serve[by] <= 3 || P.serve[by] % 4 === 0;
  pairSay(s, "serve", S[g.need].does[g.i].t, by, you);
  if (!told) pairHush(P);
  pairSay(s, "thank", S.thanks[pairFresh(s, S.thanks.map(function (_, i) { return "t" + i; }), S.thanks.map(function (_, i) { return i; }))], by, by);
  if (!told) pairHush(P);
}

/** 卡住了点「问 TA」（wall.ts）：对门是真人，就真去叫一声。不用叫（电脑陪着的、隔得开的）返回 false */
function pairCall(s: LifeState, c: Content, role: Role): boolean {
  var you = lifeOther(role), d = s.free && s.free.who[you];
  if (!c.pursuits!.pair || !pairBoth(s) || (d && (d.self || d.err))) return false;
  var P = pairOf(s);
  P.call = role;
  P.callLeft = c.pursuits!.pair.numbers.offer;
  pairSay(s, "asked", "喊了{b}一声，等 TA 过来看看", role, role);
  return true;
}

/** 喊了没人应：照旧算问过了，不耽误升级 */
function pairCalled(s: LifeState, role: Role): void {
  var P = pairOf(s), d = s.free && s.free.who[role], e = d && pursuitOf(s.persons![role], d.id);
  delete P.call;
  if (!d || !e || !e.wall || e.wall.how) return;
  var next: PursuitEntry = pursuitCopy(e as any) as any;
  next.wall = { lv: e.wall.lv, n: e.wall.n, how: "ask" };
  pursuitPut(s.persons![role], d.id, next);
}

// ---------- 出去一会儿再回来 ----------

function pairTally(s: LifeState, role: Role): PairTally {
  var t = s.pair && s.pair.tally && s.pair.tally[role], p = s.persons![role].pursuits || {}, lv = 0;
  for (var id in p) lv += p[id].lv;
  return { add: t ? t.add : 0, made: t ? t.made : 0, lv: lv, at: s.pair && s.pair.up || 0 };
}

/** 客户端隔一阵报一声「我在」。隔久了才来的，把 TA 这阵子做了什么说一遍，只说给他听 */
function pairHere(s: LifeState, c: Content, role: Role): null {
  var P = pairOf(s), you = lifeOther(role), was = P.here && P.here[role], now = pairTally(s, you);
  P.here = pairPut(P.here || {}, role, now);
  if (!was || now.at - was.at < PAIR_AWAY || now.add - was.add + (now.made - was.made + now.lv - was.lv) * 3 < 3) return null; // 就添了一两笔的不值一说
  var j = P.joint && pairFind(c.pursuits!.pair.joints, P.joint.id), out: string[] = [];
  if (now.add > was.add) out.push(j ? "往" + j.name + "里添了 " + (now.add - was.add) + " 笔" : "合着做的添了 " + (now.add - was.add) + " 笔");
  if (now.made > was.made) out.push("做成了 " + (now.made - was.made) + " 样");
  if (now.lv > was.lv) out.push("升了 " + (now.lv - was.lv) + " 级");
  if (out.length) pairSay(s, "back", "你不在这阵子，{a}" + out.join("，"), you, role);
  return null;
}

// ---------- 偷偷做 ----------

function pairGifts(s: LifeState, c: Content, by: Role): PairGiftDef[] {
  var P = pairOf(s), age = lifeAgeAt(s.turn), had = P.kept.filter(function (k) { return k.by === by; }).map(function (k) { return k.id; });
  var d = s.free && s.free.who[by], def = d && pursuitFind(c, d.id);
  var all = c.pursuits!.pair.gifts.filter(function (g) { return (!g.ages || (age >= g.ages[0] && age <= g.ages[1])) && (g.by.indexOf("any") >= 0 || (!!def && pairFits(g.by, def))); });
  var fresh = all.filter(function (g) { return had.indexOf(g.id) < 0; });
  return fresh.length ? fresh : all;
}

function pairSecret(s: LifeState, c: Content, by: Role, id: string): string | null {
  var P = pairOf(s), g = pairFind(pairGifts(s, c, by), id);
  if (!s.free || !pairBoth(s)) return "得两个人都在";
  if (P.secret[by]) return "手上这样还没做完";
  if (P.box[lifeOther(by)]) return "上回那样 TA 还没拆呢";
  if (!pairReady(P, "g_" + by)) return "才送过一样，过两天再说";
  if (!g) return "这会儿做不了这个";
  P.secret = pairPut(P.secret, by, { id: id, n: 0, peek: 0, day: 0 });
  pairSay(s, "secret", "说好了，谁也不告诉。做着手上的，顺手给{b}攒着", by, by);
  return null;
}

/** 凑过去瞄一眼：一天一回，看见一点边角；做的那个知道有人看了 */
function pairPeek(s: LifeState, c: Content, role: Role): string | null {
  var P = pairOf(s), by = lifeOther(role), x = P.secret[by], g = x && pairFind(c.pursuits!.pair.gifts, x.id);
  if (!x || !g || !s.free) return "TA 没在忙什么";
  if (x.day === s.free.day) return "刚瞄过，TA 正防着呢";
  var t = g.peek[x.peek % g.peek.length];
  P.secret = pairPut(P.secret, by, { id: x.id, n: x.n, peek: x.peek + 1, day: s.free.day });
  pairSay(s, "peek", t, by, role);
  pairSay(s, "caught", "{b}凑过来看了一眼，你一把捂住了", by, by);
  return null;
}

function pairOpen(s: LifeState, c: Content, role: Role, i: number): void {
  var P = pairOf(s), b = P.box[role], g = b && pairFind(c.pursuits!.pair.gifts, b.id), k = c.pursuits!.pair.keep[i];
  if (!b || !g || !k) return;
  P.box = pairPut(P.box, role, null);
  P.kept = P.kept.concat([{ id: g.id, by: b.by, how: k.id, age: lifeAgeAt(s.turn) }]).slice(-40);
  lifeApplySelf(s.persons![role], { mood: 25 });
  lifeApplySelf(s.persons![b.by], { mood: 15 });
  lifeAddFlags(s.persons![role], ["pair_gift"]);
  pairClose(s, c, 1.5);
  pairClock(P, "g_" + b.by, c.pursuits!.pair.numbers.gift * PAIR_OWE);
  pairSay(s, "kept", k.back, b.by, b.by);
  pairGain(s, c, "gift");
  var e = lifeEntry(s, "pursuit", pairWords(s, "早上，{b}在枕头边发现{a}给做的一样东西：" + g.open.replace(/你/g, "{b}"), b.by, true));
  pairLog(s, e);
}

// ---------- 叫 TA、答应 ----------

function pairOffer(s: LifeState, c: Content, by: Role, kind: PairOffer["kind"], id: string, stake?: PairStake): string | null {
  var P = pairOf(s), you = lifeOther(by);
  if (P.offer) return P.offer.by === by ? "刚问过，等 TA 答应" : "TA 正问你一件事呢";
  P.offer = { n: ++P.n, by: by, kind: kind, id: id, left: c.pursuits!.pair.numbers.offer };
  if (stake) P.offer.stake = stake;
  if (!s.free!.who[you] || !s.free!.who[you]!.self) pairSay(s, "asked", "跟{b}说了，等一声回话", by, by);
  return null;
}

function pairAnswer(s: LifeState, c: Content, yes: boolean, again?: boolean): void {
  var P = pairOf(s), o = P.offer;
  if (!o) return;
  delete P.offer;
  // 换一件：TA 顺手点名下一件，轮到你答应。单子上点完了才算没谈成
  if (again && o.kind === "joint") {
    P.menu = P.menu.filter(function (id) { return id !== o!.id; });
    var next = pairFind(c.pursuits!.pair.joints, P.menu[0] || "");
    if (next) { pairSay(s, "swap", "{b}说换一件，做" + next.name + "怎么样", o.by, o.by); pairOffer(s, c, lifeOther(o.by), "joint", next.id); return; }
  }
  if (!yes) {
    pairSay(s, "no", o.kind === "bet" ? "{b}没上当" : "{b}说这会儿先不了", o.by, o.by);
    pairClock(P, o.kind === "bet" ? "bet" : "lead", 900);
    return;
  }
  if (o.kind === "joint") { pairJointStart(s, c, o.id); for (var i = 0; i < ROLES.length; i++) pairLead(s, c, ROLES[i]); return; }
  if (!pairBetCan(s, c, o.id, o.stake!)) pairBetStart(s, c, o.id as PairBetKind, o.stake!, o.by);
}

/** 起名字：这个人挑第几个。两半都有了就合起来 */
function pairName(s: LifeState, c: Content, role: Role, i: number): void {
  var g = pairOf(s).naming;
  if (!g || !(i >= 0 && i < 3)) return;
  if (role === g.a) { if (g.ph === undefined) g.ph = i; } else if (g.pt === undefined) g.pt = i;
  if (g.ph !== undefined && g.pt !== undefined) pairNamed(s, c);
}

// ---------- 替自己过日子的那个：答应、起头、搭把手 ----------

function pairSelf(s: LifeState, role: Role): boolean {
  var d = s.free && s.free.who[role];
  return !!d && !!d.self;
}

function pairMind(s: LifeState, c: Content, role: Role): void {
  var P = pairOf(s), you = lifeOther(role), N = c.pursuits!.pair.numbers, o = P.offer;
  if (o && o.by === you && o.left < N.offer - PAIR_THINK) pairAnswer(s, c, o.kind === "joint" || freeRand(s) < 0.85);
  var g = P.naming;
  if (g && g.left < N.offer + 15 - PAIR_THINK && (role === g.a ? g.ph : g.pt) === undefined) pairName(s, c, role, Math.floor(freeRand(s) * 3));
  if (P.owe && P.owe.pick && P.owe.who === you && P.owe.left < N.offer - PAIR_THINK) pairOrder(s, c, Math.floor(freeRand(s) * P.owe.pick.length));
  if (P.box[role] && pairReady(P, "open")) pairOpen(s, c, role, Math.floor(freeRand(s) * c.pursuits!.pair.keep.length));
  // 欠着端茶倒水的，看见就去；平常隔久一点，让真人先有机会照顾 TA、也别抢着照顾真人
  var need = pairNeed(s, you), owes = !!P.owe && P.owe.stake === "serve" && P.owe.who === role;
  if (need && (owes ? pairReady(P, "o_" + role) : pairReady(P, "s_" + role) && freeRand(s) < 0.006)) { pairServeStart(s, c, role, need); if (owes) pairClock(P, "o_" + role, 40); }
  if (P.joint && pairReady(P, "go_" + role)) { pairClock(P, "go_" + role, 15); pairLead(s, c, role); }
  // 起头：对门是真人、手上没有别的两个人的事
  if (pairSelf(s, you) || !s.free!.who[you] || P.offer || P.naming || P.owe) return;
  // 合做不用问：TA 自己起个头，搭得上就往里添，不想做随时搁下
  if (!P.joint && !P.flow && pairReady(P, "lead") && P.menu.length) { pairJointStart(s, c, P.menu[0], "{a}起了个头，两个人合做：", role); return; }
  if (s.free!.hushNow || s.free!.knock || !pairReady(P, "ai")) return;
  pairClock(P, "ai", 120 + freeRand(s) * 90);
  var may = pairWishes(s, c, role), on = s.free!.who[you], line = on ? pursuitFind(c, on.id)!.line : "";
  if (P.done.length && may.length && may[0][0] === line && freeRand(s) < 0.4) { pairWant(s, c, role, line, may[0][1]); return; }
  if (!P.secret[role] && pairReady(P, "g_" + role) && !P.box[you] && freeRand(s) < 0.5) {
    var list = pairGifts(s, c, role);
    if (list.length) { pairSecret(s, c, role, list[Math.floor(freeRand(s) * list.length)].id); return; }
  }
  if (!P.bet && pairReady(P, "bet") && freeRand(s) < 0.6) {
    var B = c.pursuits!.pair.bets, k = B.kinds[Math.floor(freeRand(s) * B.kinds.length)].id, st = B.stakes[Math.floor(freeRand(s) * B.stakes.length)].id;
    if (!pairBetCan(s, c, k, st)) pairOffer(s, c, role, "bet", k, st);
  }
}

// ---------- 点一样 ----------

/** 跟 TA 点一样，点得了哪几样：TA 手上这条线的两样，再加一样 TA 练过、这会儿没在练的 */
function pairWishes(s: LifeState, c: Content, role: Role): [string, number][] {
  var P = pairOf(s), you = lifeOther(role), d = s.free && s.free.who[you], O = c.pursuits!.pair.orders, out: [string, number][] = [];
  if (!d || d.hear || (P.want && P.want[role]) || !pairReady(P, "w_" + role)) return out;
  var line = pursuitFind(c, d.id)!.line, all = O[line] || [], nth = s.seed + (P.given ? P.given[role] : 0);
  if (all.length) out.push([line, nth % all.length], [line, (nth + 1) % all.length]);
  if (pairSelf(s, you)) return out; // 电脑陪着的不为这个换手上的活
  var p = s.persons![you], age = lifeAgeAt(s.turn), more = c.pursuits!.list.filter(function (k) { return k.line !== line && !!O[k.line] && age <= k.ages[1] && pursuitLv(p, k.id) >= 3; }).map(function (k) { return k.line; });
  if (more.length) { var l = more[nth % more.length]; out.push([l, nth % O[l].length]); }
  return out;
}

/** 点下去：不问 TA 答不答应，TA 顶上那张小签写着；有人等着，手上来劲 */
function pairWant(s: LifeState, c: Content, role: Role, line: string, i: number): string | null {
  var P = pairOf(s), d = s.free!.who[lifeOther(role)];
  if (P.want && P.want[role]) return "上一样还没送来呢";
  if (!pairWishes(s, c, role).some(function (o) { return o[0] === line && o[1] === i; })) return "这样这会儿点不了";
  P.want = pairPut(P.want || {}, role, { line: line, i: i, day: s.free!.day, at: P.up || 0 });
  if (d) d.spark = Math.max(d.spark, 3);
  pairSay(s, "want", c.pursuits!.pair.orders[line][i][0], role);
  P.news[P.news.length - 1].by = role;
  return null;
}

/** 这条线上做成了一样：TA 点过的话，放下手里的送过去 */
function pairBring(s: LifeState, c: Content, role: Role, def: PursuitDef, t: PursuitTurn): boolean {
  var P = pairOf(s), you = lifeOther(role), w = P.want && P.want[you];
  if (!w || w.line !== def.line || !t.made || t.made.won === false || (P.up || 0) - w.at < 30) return false; // 刚点就来了，不像是给我做的
  P.want = pairPut(P.want!, you, null);
  P.given = { qing: P.given ? P.given.qing : 0, mei: P.given ? P.given.mei : 0 };
  P.given[you]++;
  pairClock(P, "w_" + you, 420);
  var O = c.pursuits!.pair, n = P.given[you], title = t.made.title, text = O.orders[w.line][w.i][1];
  if (PAIR_PIECE[w.line]) { // 点的是歌、是画：手上这样算不上一首、一幅的，翻一样从前做成的；从前也没有，先拿它顶上
    var olds = pairOlds(s, role, w.line), tunes = w.line === "music" && (!olds.length || n % 3 === 0) ? pairTunes(s, role, def) : [];
    if (olds.length && olds[olds.length - 1].title === title) tunes = []; // 刚做成的就是一首
    if (tunes.length) { title = tunes[(n * 5 + s.turn) % tunes.length]; text = O.learn[n % O.learn.length]; }
    else if (!olds.length) text = O.instead[n % O.instead.length];
    else if (olds[olds.length - 1].title !== title) {
      title = olds[olds.length - 1 - n % olds.length].title;
      if (w.line === "paint" || n % 2) text = O.again[w.line][(n >> 1) % O.again[w.line].length]; // 是歌就照点的弹，隔一回换个说法
    }
  }
  text = text.replace(/「?\{w\}」?/, pairQuote(title));
  pairSay(s, "give", text, role);
  P.news[P.news.length - 1].by = role;
  pairLog(s, lifeEntry(s, "pursuit", pairWords(s, text, role, true)));
  lifeApplySelf(s.persons![you], { mood: 20 });
  lifeApplySelf(s.persons![role], { mood: 10 });
  pairClose(s, c, c.pursuits!.pair.numbers.close);
  pairGain(s, c, "give");
  if (!P.meet && !P.naming) P.meet = { go: role, on: false, left: 40 };
  return true;
}

// ---------- 口子 ----------

/** 每一跳（天黑那几秒 min 是 0）。sec 是现实里几秒 */
function pairTick(s: LifeState, c: Content, sec: number): LogEntry[] {
  var f = s.free, i: number, r: Role;
  if (!f || !c.pursuits || !c.pursuits.pair || !pairBoth(s)) return [];
  var N = c.pursuits.pair.numbers;
  if (!s.pair) { pairOf(s); pairClock(s.pair!, "lead", N.lead); pairClock(s.pair!, "bet", 200); pairClock(s.pair!, "g_qing", 150); pairClock(s.pair!, "g_mei", 150); }
  var P = s.pair!;
  if (!f.who.qing && !f.who.mei) return pairOut(P);
  var t: { [k: string]: number } = {};
  P.up = Math.round(((P.up || 0) + sec) * 10) / 10;
  for (var k in P.t) if (P.t[k] > sec) t[k] = Math.round((P.t[k] - sec) * 100) / 100;
  P.t = t;
  if (!P.joint && !P.naming && !P.menu.length) P.menu = pairMenu(s, c);
  if (f.night > 0) {
    if (P.bet && P.bet.kind === "hungry") pairBetDue(s, c); // 天黑了，谁的肚子也没叫：看谁更饿
    return pairOut(P);
  }
  if (f.knock && f.knock.id.indexOf("pr_lead") === 0) pairClock(P, "lead", 300); // 摆出来没人理，过一阵再说
  if (f.knock && f.knock.id === "pr_bet") pairClock(P, "bet", 900);
  if (f.knock && f.knock.id.indexOf("pr_box") === 0) pairClock(P, "b_" + f.knock.role, 900); // 没拆就先搁着，「和TA」那一页随时拆得了
  if (P.offer) {
    // 对门这会儿正看着别的一格，轮到这句摆上去了再数，别没露面就算人家不理
    if (!f.knock || f.knock.id.indexOf("pr_offer") === 0) P.offer.left -= sec;
    if (P.offer.left <= 0) {
      // 没人答：赌约作罢。合做的那件照样起头，反正是手上练着就往里添，不用谁停下来等谁
      var by = P.offer.by;
      if (P.offer.kind === "joint") { pairSay(s, "start", "{b}正忙着，你先起个头", by, by); pairAnswer(s, c, true); }
      else { pairClock(P, "bet", 240); delete P.offer; pairSay(s, "no", "{b}这会儿腾不出手，回头再问", by, by); }
    }
  }
  if (P.naming) {
    P.naming.left -= sec;
    if (P.naming.left <= 0) { // 谁没起就替谁抓一个，别卡着
      if (P.naming.ph === undefined) P.naming.ph = Math.floor(freeRand(s) * 3);
      if (P.naming.pt === undefined) P.naming.pt = Math.floor(freeRand(s) * 3);
      pairNamed(s, c);
    }
  }
  if (P.meet) pairMeet(s, c, sec);
  pairSides(s, c);
  pairEcho(s, sec);
  pairLater(s, c);
  for (i = 0; i < ROLES.length; i++) {
    r = ROLES[i];
    var g = P.going[r];
    if (!g) continue;
    var d = f.who[r];
    if (d && d.err && !d.err.on) continue; // 还在路上
    if (!d || !d.err) g.left -= sec; // 人归自己走的那个：等一小会儿就算到了
    if ((d && d.err) || g.left <= 0) pairServeDone(s, c, r);
  }
  if (P.call && (P.callLeft = (P.callLeft || 0) - sec) <= 0 && !P.going[lifeOther(P.call)]) pairCalled(s, P.call);
  if (P.owe) {
    if (P.owe.pick) { P.owe.left -= sec; if (P.owe.left <= 0) pairOrder(s, c, Math.floor(freeRand(s) * P.owe.pick.length)); }
    else if (P.owe.stake !== "lead") { P.owe.left -= sec; if (P.owe.left <= 0) { pairSay(s, "paid", P.owe.stake === "sign" ? "{a}把牌子摘下来了" : "{a}伺候了一天，两清了", P.owe.who); delete P.owe; } }
    else pairSly(s, c);
  }
  if (P.bet) {
    // 上一回停下来的日子里赌的：这一回又从头一天数起
    P.bet.until = Math.min(P.bet.until, f.day + pairFind(c.pursuits.pair.bets.kinds as any[], P.bet.kind)!.days);
    var kind = P.bet.kind;
    for (i = 0; i < ROLES.length && P.bet; i++) {
      r = ROLES[i];
      var x = f.who[r];
      if (kind === "stay" && (!x || x.id !== P.bet.way[r])) pairBetEnd(s, c, lifeOther(r));
      else if (kind === "hungry" && x && x.st === "eat") pairBetEnd(s, c, lifeOther(r));
    }
  }
  // 合做惯了的，摆好一件歇一会儿自己接下一件，不再问。搁下过一件就停，等人再起头
  if (P.flow && !P.joint && !P.naming && !P.meet && !P.offer && P.menu.length && f.who.qing && f.who.mei && pairReady(P, "lead")) {
    pairJointStart(s, c, P.menu[0], "趁手热，两个人接着合做：");
    pairHush(P); // 顶上那张小签已经换成新的一件了
    pairClock(P, "lead", N.again);
  }
  for (i = 0; i < ROLES.length; i++) if (pairSelf(s, ROLES[i])) pairMind(s, c, ROLES[i]); else pairKind(s, c, ROLES[i]);
  return pairOut(P);
}

function pairCheer(s: LifeState, c: Content, def: PursuitDef, t: PursuitTurn): string {
  var P = pairOf(s), did = ["sport", "study", "work", "folk"].indexOf(def.line) >= 0, up = !!t.lv && (t.lv > 1 || !t.made), k = up ? "u" : did ? "d" : "m", list = c.pursuits!.pair.cheer[up ? "up" : did ? "did" : "made"], at = list.map(function (_, i) { return k + i; }).filter(function (x) { return P.said.indexOf(x) < 0; });
  var x = at.length ? at[Math.floor(freeRand(s) * at.length)] : k + Math.floor(freeRand(s) * list.length); // 都说过一圈了就从头来，不能没话
  P.said = P.said.concat([x]).slice(-PAIR_SAID);
  return list[Number(x.slice(1))].replace("{p}", def.name).replace("{n}", String(t.lv || "")).replace(/「?\{w\}」?/, pairQuote(t.made ? t.made.title : ""));
}

/** 值不值得夸一句：升级、头一回做成的，隔两分钟；别的隔八分钟 */
function pairWorth(s: LifeState, role: Role, def: PursuitDef, t: PursuitTurn): boolean {
  var w = s.works && s.works.length ? s.works[s.works.length - 1] : null, since = PAIR_CHEER[1] - (pairOf(s).t["ch_" + role] || 0);
  var first = !!w && !!t.made && w.title === t.made.title && s.works!.filter(function (x) { return x.p === w!.p && x.m === w!.m && x.by === role; }).length === 1;
  if (t.lv === 1 && !t.made) return false; // 刚摸着门，还不到夸的时候
  if (!t.lv && t.made && pairOf(s).said.indexOf("@" + t.made.title) >= 0) return false; // 同一个名字的（「换过来了」）夸过就不再夸
  return since >= (t.lv || first ? PAIR_CHEER[0] : PAIR_CHEER[1]);
}

/** 做完一轮 */
function pairRound(s: LifeState, c: Content, role: Role, def: PursuitDef, t: PursuitTurn): void {
  var P = s.pair, you = lifeOther(role), ta = s.free && s.free.who[you];
  if (!P || !pairBoth(s)) return;
  pairAdd(s, c, role, def);
  pairHand(s, c, role, def);
  if (t.made && t.made.won !== false) { var y = pairTally(s, role); y.made++; P.tally = pairPut(P.tally || {}, role, y); }
  // TA 那边的好事落到我这边来：升了级、做成了东西，我这边跟着来劲
  if (ta && !ta.hear && (t.lv || (t.made && t.made.won !== false && t.made.q >= 60))) {
    ta.spark = Math.max(ta.spark, 2);
    lifeApplySelf(s.persons![you], { mood: 4 });
    if (!pairBring(s, c, role, def, t) && pairWorth(s, role, def, t)) {
      pairClock(P, "ch_" + role, PAIR_CHEER[1]);
      if (t.made) P.said = P.said.concat(["@" + t.made.title]).slice(-PAIR_SAID);
      pairSay(s, "cheer", pairCheer(s, c, def, t), role);
      P.news[P.news.length - 1].by = you;
    }
  }
  var x = P.secret[role], g = x && pairFind(c.pursuits!.pair.gifts, x.id);
  if (x && g && x.n < g.need && pairFits(g.by, def)) {
    x.n = Math.min(g.need, x.n + (pairLv(s, c) >= PAIR_PERKS.gift ? 2 : 1));
    if (x.n === g.need) pairSay(s, "ready", "做好了。等{b}睡着，搁到枕头边去", role, role);
  }
  if (P.owe && P.owe.who === role && P.owe.stake === "lead" && !P.owe.pick && --P.owe.left <= 0) pairPaid(s, c);
  var b = P.bet;
  if (!b) return;
  if (b.kind === "xp" || b.kind === "stay") b.have[role] = Math.round((b.have[role] + t.xp) * 10) / 10;
  else if (b.kind === "made" && t.made && t.made.won !== false) b.have[role]++;
  if (b.kind !== "xp" && b.kind !== "made") return;
  if (b.have[role] >= (pairFind(c.pursuits!.pair.bets.kinds as any[], b.kind)!.goal || 1)) pairBetEnd(s, c, role);
}

/** 又是一天：做好的那样搁到枕头边；赌约到了日子 */
function pairDawn(s: LifeState, c: Content): void {
  var P = s.pair;
  if (!P || !s.free || !pairBoth(s)) return;
  P.day = pairMark(P);
  for (var i = 0; i < ROLES.length; i++) {
    var r = ROLES[i], x = P.secret[r], g = x && pairFind(c.pursuits!.pair.gifts, x.id), you = lifeOther(r);
    if (!x || !g || x.n < g.need || P.box[you]) continue;
    P.secret = pairPut(P.secret, r, null);
    P.box = pairPut(P.box, you, { id: g.id, by: r });
    pairClock(P, "open", 8);
    pairSay(s, "left", "趁{b}睡着，搁在枕头边了", r, r);
  }
  for (i = 0; i < ROLES.length; i++) { var w = P.want && P.want[ROLES[i]]; if (w && s.free.day - w.day > 5) P.want = pairPut(P.want!, ROLES[i], null); } // 好几天没等来，不催了
  if (P.bet && s.free.day >= P.bet.until) pairBetDue(s, c);
  P.menu = P.joint ? [] : pairMenu(s, c);
}

/** 这会儿可以来问这个人的（底边那一格）。now 是马上就摆 */
function pairAsks(s: LifeState, c: Content, role: Role): FreeAskDef[] {
  var P = s.pair, f = s.free, out: FreeAskDef[] = [], you = lifeOther(role);
  if (!P || !f || !pairBoth(s) || pairSelf(s, role)) return out;
  var X = c.pursuits!.pair, name = pairNick(s, you), opt = function (label: string): FreeAskOption { return { label: label, text: "" }; };
  var push = function (id: string, text: string, keys: string[], now: 0 | 1 | 2, wait?: number) { var a: FreeAskDef = { id: id, text: pairWords(s, text, you), options: keys.map(opt) }; if (now) a.now = true; if (now === 2 && (!pairSelf(s, you) || !!P!.naming || !!P!.owe)) a.ta = true; if (wait) a.wait = wait; if (/^pr_(lead|bet)/.test(id)) a.soft = true; out.push(a); };
  var g = P.naming, o = P.offer;
  if (g && (role === g.a ? g.ph : g.pt) === undefined) {
    var j = pairFind(X.joints, g.id)!, head = role === g.a;
    push("pr_name" + P.done.length, j.name + "做成了，" + (head ? "你起前半个：《____" + name + "起的》" : "你起后半个：《" + name + "起的____》"), (head ? g.h : g.t).map(function (i) { return head ? j.heads[i] : j.tails[i]; }), 2, Math.ceil(g.left));
  }
  if (P.owe && P.owe.pick && P.owe.who === you) push("pr_order" + P.win[role], "你赢了。让{a}干点什么去？", P.owe.pick.map(function (x) { return pursuitWay(pursuitFind(c, x[0])!, x[1])!.name; }), 2, Math.ceil(P.owe.left));
  if (P.box[role] && pairReady(P, "b_" + role)) push("pr_box" + P.kept.length, "枕头边多了一样东西：" + pairFind(X.gifts, P.box[role]!.id)!.open, X.keep.map(function (k) { return k.label; }), 2, 90);
  if (o && o.by === you) {
    if (o.kind === "joint") { var jd = pairFind(X.joints, o.id)!; push("pr_offer" + o.n, "{a}想和你合做：" + jd.name + "（" + jd.parts.map(function (x) { return x.name; }).join("、") + "）", ["一起做", "换一件", "先不了"], 2, Math.ceil(o.left)); }
    else push("pr_offer" + o.n, "{a}要跟你赌：" + pairFind(X.bets.kinds as any[], o.id)!.name + "。输的" + pairFind(X.bets.stakes as any[], o.stake!)!.name, ["赌就赌", "不上当"], 2, Math.ceil(o.left));
  }
  if (P.call === you && !P.going[role]) push("pr_call", "{a}卡住了，喊你过去看看", ["这就去", X.serve.no], 2, Math.ceil(P.callLeft || 1));
  var need = pairNeed(s, you);
  if (need && !P.call && !(P.kind && P.kind[role]) && pairLv(s, c) < PAIR_PERKS.kind && f.who[role] && pairReady(P, "s_" + role) && pairReady(P, "q_" + role) && !P.going[role]) {
    var S = X.serve[need], td = f.who[you]!, line = pursuitFind(c, td.id)!.line;
    push("pr_serve_" + need, S.ask.replace(/\{b\}/g, "{a}").replace("{stuck}", c.pursuits!.walls.lines[line].stuck), [S.yes, X.serve.no], 2, 25);
  }
  // 平常那种，隔一阵才轮到：起个头
  if (!o && !g && !P.owe && f.who[role] && f.who[you]) {
    if (!P.joint && P.menu.length > 1 && pairReady(P, "lead")) push("pr_lead" + P.done.length, P.done.length ? "《" + P.done[P.done.length - 1].title + "》摆好了。趁手热，再跟{a}合着做一样？" : "两个人都没闲着。要不跟{a}合着做一样？", [pairFind(X.joints, P.menu[0])!.name, pairFind(X.joints, P.menu[1])!.name, "先不了"], role === ((s.seed + P.done.length) % 2 ? "qing" : "mei") ? (P.done.length ? 2 : 1) : 0, 25);
    var gifts = !P.secret[role] && !P.box[you] && pairReady(P, "g_" + role) ? pairGifts(s, c, role) : [];
    if (gifts.length > 1) { var gi = (s.seed + P.kept.length * 7 + f.day) % gifts.length, gj = (gi + 1) % gifts.length; push("pr_gift", "手上有点空。偷偷给{a}做一样？", [gifts[gi].name, gifts[gj].name, "先不了"], 0); }
    if (!P.bet && pairReady(P, "bet")) push("pr_bet", "{a}做得正起劲。跟 TA 赌一把？", ["赌" + pairBetKind(s, c, 0).name, "赌" + pairBetKind(s, c, 1).name, "先不了"], role === ((s.seed + P.win.qing + P.win.mei) % 2 ? "qing" : "mei") ? 2 : 0, 25);
  }
  return out;
}

/** 对门来问主意，role 替 TA 挑了一样：告诉 role 后来怎么样了，听过几回也数着 */
function pairHeed(s: LifeState, c: Content, role: Role, o: FreeAskOption): void {
  var P = pairOf(s), you = lifeOther(role), n = P.heed ? P.heed[role] + 1 : 1;
  P.heed = { qing: role === "qing" ? n : P.heed ? P.heed.qing : 0, mei: role === "mei" ? n : P.heed ? P.heed.mei : 0 };
  pairGain(s, c, "hand");
  pairSay(s, "heed", (n % 5 ? "{a}听了你的。" : "{a}第 " + n + " 回听你的了。") + (o.text && o.text.indexOf("你") < 0 ? o.text : "挑的就是「" + o.label + "」。"), you, role);
}

/** 他答了：第 i 样 */
function pairPicked(s: LifeState, c: Content, role: Role, id: string, i: number): void {
  var P = s.pair, X = c.pursuits!.pair, you = lifeOther(role);
  if (!P) return;
  if (id.indexOf("pr_name") === 0) pairName(s, c, role, i);
  else if (id.indexOf("pr_order") === 0) { if (P.owe && P.owe.who === you) pairOrder(s, c, i); }
  else if (id.indexOf("pr_box") === 0) pairOpen(s, c, role, i);
  else if (id.indexOf("pr_offer") === 0) { if (P.offer && P.offer.by === you) pairAnswer(s, c, i === 0, P.offer.kind === "joint" && i === 1); }
  else if (id === "pr_call") { if (P.call === you) { if (i === 0) pairServeStart(s, c, role, "wall"); else pairCalled(s, you); } }
  else if (id.indexOf("pr_serve_") === 0) {
    var need = pairNeed(s, you);
    if (i === 0) {
      if (need) pairServeStart(s, c, role, need);
      P.kind = pairPut(P.kind || {}, role, true);
      pairSay(s, "kind", "往后{b}饿了累了，你看见就自己过去", role, role);
    }
    pairClock(P, "q_" + role, X.numbers.nudge);
  } else if (id.indexOf("pr_lead") === 0) { if (i < 2 && P.menu[i]) pairHear(s, c, role, { joint: P.menu[i] }); else pairClock(P, "lead", 420); }
  else if (id === "pr_gift") {
    var gifts = pairGifts(s, c, role), gi = (s.seed + P.kept.length * 7 + s.free!.day) % gifts.length;
    if (i < 2) pairSecret(s, c, role, gifts[(gi + i) % gifts.length].id); else pairClock(P, "g_" + role, 420);
  } else if (id === "pr_bet") {
    var k = pairBetKind(s, c, i).id;
    if (i < 2) pairHear(s, c, role, { bet: k, stake: X.bets.stakes[Math.floor(freeRand(s) * X.bets.stakes.length)].id }); else pairClock(P, "bet", PAIR_BET_AGAIN);
  }
}

/** 客户端发来的：{ joint } { bet, stake } { gift } { peek } { go: 第几样活 } { drop: "joint" | "gift" | "offer" } { serve } */
function pairHear(s: LifeState, c: Content, role: Role, body: any): string | null {
  if (!c.pursuits || !c.pursuits.pair || !s.free || !pairBoth(s)) return "得两个人都在，都停下来";
  var P = pairOf(s), X = c.pursuits.pair, you = lifeOther(role);
  if (typeof body.joint === "string") {
    var j = pairFind(X.joints, body.joint);
    if (!j || !pairJointOk(s, c, j)) return "这样还做不了";
    if (P.joint || P.naming) return "手上还有一件没做完";
    return pairOffer(s, c, role, "joint", j.id);
  }
  if (typeof body.bet === "string") {
    var no = pairBetCan(s, c, body.bet, String(body.stake));
    return no || pairOffer(s, c, role, "bet", body.bet, body.stake);
  }
  if (typeof body.gift === "string") return pairSecret(s, c, role, body.gift);
  if (body.here === true) return pairHere(s, c, role);
  if (typeof body.side === "boolean") { P.apart = pairPut(P.apart || {}, role, body.side ? null : true); pairClock(P, "side", 0); return null; }
  if (Array.isArray(body.want)) return pairWant(s, c, role, String(body.want[0]), Number(body.want[1]));
  if (body.peek === true) return pairPeek(s, c, role);
  if (typeof body.open === "number") { if (!P.box[role]) return "枕头边没有东西"; pairOpen(s, c, role, body.open); return null; }
  if (typeof body.go === "number") return pairGo(s, c, role, body.go);
  if (body.serve === true) { var need = pairNeed(s, you); return !need ? "TA 这会儿什么也不缺" : !pairReady(P, "s_" + role) ? "才去过，让 TA 静一静" : pairServeStart(s, c, role, need); }
  if (body.drop === "offer") { if (P.offer && P.offer.by === role) delete P.offer; return null; }
  if (body.drop === "joint") { if (P.joint) { delete P.joint; P.flow = false; pairSay(s, "drop", "那件先搁下了，往后再做", role); pairClock(P, "lead", 900); } return null; }
  if (body.drop === "gift") { P.secret = pairPut(P.secret, role, null); return null; }
  return "没听懂";
}

/** 两边都看得见的那一份。偷偷做的只说谁在忙、忙到几成，不说是什么 */
function pairView(s: LifeState, c: Content): any {
  var P = s.pair;
  if (!P || !c.pursuits || !c.pursuits.pair) return {};
  var out: any = { news: P.news, serve: P.serve, win: P.win, made: P.done.length, last: P.done.length ? P.done[P.done.length - 1].title : "" };
  out.bond = [pairLv(s, c), P.xp || 0];
  if (s.free && s.free.night > 0) out.today = pairToday(s, c);
  if (P.joint) out.joint = { id: P.joint.id, parts: P.joint.parts, need: P.joint.need, who: P.joint.who };
  else if (P.menu.length) out.menu = P.menu;
  if (P.bet) out.bet = { kind: P.bet.kind, stake: P.bet.stake, have: P.bet.have, left: Math.max(0, P.bet.until - (s.free ? s.free.day : 0)) };
  if (P.owe && !P.owe.pick) out.owe = { who: P.owe.who, stake: P.owe.stake, left: P.owe.stake === "lead" ? P.owe.left : Math.ceil(P.owe.left / 10) * 10, way: P.owe.way || "" };
  if (P.owe && P.owe.sign) out.sign = P.owe.sign;
  if (P.want && (P.want.qing || P.want.mei)) out.want = P.want;
  if (P.offer) out.offer = { by: P.offer.by, kind: P.offer.kind, id: P.offer.id };
  if (P.naming) out.naming = { id: P.naming.id };
  var order: any = {}, hush: any = {}, box: any = {}, rest: any = {}, need: any = {};
  for (var i = 0; i < ROLES.length; i++) {
    var r = ROLES[i], x = P.secret[r], g = x && pairFind(c.pursuits.pair.gifts, x.id);
    if (x && g) hush[r] = Math.floor((x.n / g.need) * 100);
    if (P.box[r]) box[r] = true;
    var may = s.free ? pairWishes(s, c, r) : [];
    if (may.length) order[r] = may;
    if (!pairReady(P, "g_" + r)) rest[r] = true;
    var lack = pairNeed(s, r);
    if (lack) need[r] = lack;
  }
  if (P.apart) out.apart = P.apart;
  // 做成的夹在屋里的绳子上：两个人今晚各睡哪张图、床在第几米（客户端照它认是左边那户还是右边那户）
  if (P.done.length && s.world) {
    var at: any = {};
    ROLES.forEach(function (r) { var bed = worldHomeBed(s, c, r); at[r] = [bed.scene, Math.round(bed.at[0] / 100)]; });
    out.line = { ids: P.done.slice(-10).map(function (d) { return d.id; }), at: at, lv: pairLv(s, c) };
  }
  out.hush = hush; out.box = box; out.rest = rest; out.need = need; out.order = order;
  return out;
}

/** 快照里给这一方的：自己偷偷做的是哪样、收着的、送出去的、做成过的 */
function pairSight(s: LifeState, c: Content, role: Role): any {
  var P = s.pair;
  if (!P) return {};
  var x = P.secret[role];
  return { secret: x ? x.id : "", box: P.box[role] ? P.box[role]!.id : "", kept: P.kept, done: P.done, sly: P.sly };
}

/** 盼头：手上那件、这几年再攒几件、一辈子做过二十样不一样的。刚做到的也要报一回满的，挂着它的那一格才知道成了 */
function pairAims(s: LifeState, c: Content, role: Role): AimDef[] {
  var P = s.pair, out: AimDef[] = [];
  if (!P || !c.pursuits || !c.pursuits.pair || !pairBoth(s)) return out;
  var now = P.joint || P.naming, j = now && pairFind(c.pursuits.pair.joints, now.id), n = P.done.length, kinds: string[] = [];
  if (j) {
    var need = pairNeedAll(j), have = P.joint ? pairSum(P.joint.parts) : need;
    if (P.joint) need = pairSum(P.joint.need);
    out.push({ id: "pr_joint_" + j.id, span: "now", name: "和" + pairNick(s, lifeOther(role)) + "做成" + j.name, have: have, need: need, done: "做成了" + j.name, told: true });
  }
  for (var i = 0; i < PAIR_STEPS.length; i++) {
    var step = PAIR_STEPS[i];
    out.push({ id: "pr_n_" + step, span: "years", name: "两个人合着做满 " + step + " 件", have: Math.min(n, step), need: step, unit: "件", done: "满 " + step + " 件了，件件写着两个名字" });
    if (step > n) break;
  }
  // 搭伙的下一级（这几年的）；才升上去的那一级也报一回满的
  var L = c.pursuits.pair.bond.levels, lv = pairLv(s, c), xp = P.xp || 0;
  for (i = Math.max(1, lv - 1); i <= Math.min(lv, L.length - 1); i++) out.push({ id: "pr_lv_" + (i + 1), span: "years", name: "两个人搭伙到 " + (i + 1) + " 级", have: Math.min(xp, L[i].need) - L[i - 1].need, need: L[i].need - L[i - 1].need, done: L[i].name + "：" + L[i].perk, told: true });
  P.done.forEach(function (d) { if (kinds.indexOf(d.id) < 0) kinds.push(d.id); });
  out.push({ id: "pr_kinds", span: "life", name: PAIR_KINDS + " 样不一样的都合着做过", have: Math.min(PAIR_KINDS, kinds.length), need: PAIR_KINDS, unit: "样", done: PAIR_KINDS + " 样都做过了，没有一样是一个人做得成的" });
  return out;
}

/** 替自己过日子的那个挑什么：手上那件还差的活，多几分；TA 正添的那样让给 TA */
function pairLike(s: LifeState, c: Content, role: Role, def: PursuitDef): number {
  var at = pairPart(s, c, role, def);
  if (at < 0) return 0;
  var ta = s.free && s.free.who[lifeOther(role)], td = ta && pursuitFind(c, ta.id);
  return td && pairPart(s, c, lifeOther(role), td) === at && s.pair!.joint!.parts.length > 1 ? 0.4 : 1.2;
}

function pairRepair(s: LifeState, c: Content, notes: string[]): void {
  var P = s.pair;
  if (!P) return;
  if (!c.pursuits || !c.pursuits.pair) { delete s.pair; notes.push("pair 对不上内容，收了"); return; }
  var X = c.pursuits.pair, j = P.joint && pairFind(X.joints, P.joint.id);
  if (P.joint && (!j || j.parts.length !== P.joint.parts.length)) { notes.push("pair.joint " + P.joint.id + " 已不存在，撤了"); delete P.joint; }
  if (P.naming) { var n = pairFind(X.joints, P.naming.id); if (!n || P.naming.h.concat(P.naming.t).some(function (i) { return i >= Math.min(n!.heads.length, n!.tails.length); })) { notes.push("pair.naming " + P.naming.id + " 对不上内容，撤了"); delete P.naming; } }
  if (P.offer && !(P.offer.kind === "joint" ? pairFind(X.joints, P.offer.id) : pairFind(X.bets.kinds as any[], P.offer.id))) delete P.offer;
  if (P.bet && !pairFind(X.bets.kinds as any[], P.bet.kind)) delete P.bet;
  if (P.owe && P.owe.pick) P.owe.pick = P.owe.pick.filter(function (x) { var d = pursuitFind(c, x[0]); return !!d && !!pursuitWay(d, x[1]); });
  if (P.owe && P.owe.pick && !P.owe.pick.length) delete P.owe;
  if (P.want) ROLES.forEach(function (r) { var w = P!.want![r]; if (w && !(X.orders[w.line] && X.orders[w.line][w.i])) P!.want = pairPut(P!.want!, r, null); });
  if (P.owe && P.owe.back) { var bd = pursuitFind(c, P.owe.back[0]); if (!bd || !pursuitWay(bd, P.owe.back[1])) delete P.owe.back; }
  P.menu = P.menu.filter(function (id) { return !!pairFind(X.joints, id); });
  for (var i = 0; i < ROLES.length; i++) {
    var r = ROLES[i], x = P.secret[r], b = P.box[r], w = P.going[r];
    if (x && !pairFind(X.gifts, x.id)) { P.secret = pairPut(P.secret, r, null); notes.push("pair.secret " + x.id + " 已不存在，撤了"); }
    if (b && !pairFind(X.gifts, b.id)) { P.box = pairPut(P.box, r, null); notes.push("pair.box " + b.id + " 已不存在，撤了"); }
    if (w && !(X.serve[w.need] && X.serve[w.need].does[w.i])) P.going = pairPut(P.going, r, null);
  }
}

var PART_PAIR: LifePart = {
  key: "pair",
  keep: ["pair"],
  sight: pairSight,
  tick: pairTick,
  round: function (x) { pairRound(x.s, x.c, x.role, x.def, x.t); },
  dawn: pairDawn,
  asks: pairAsks,
  picked: pairPicked,
  hear: pairHear,
  view: pairView,
  like: pairLike,
  aims: pairAims,
  repair: pairRepair,
};
