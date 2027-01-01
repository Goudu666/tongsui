// 商量着来：两个人的事里，叫你们开口的那几种。纯函数，不依赖 Nakama。设计说明见 docs/DUET.md 第十节。
//
// 默契事件原来只有一张牌子：「不要商量」。事件上写了 talk 的换一张：
//
// agree 商量着来   指到同一项才算数。点一项是指着，对方当场看见你盖的印；指不到一块儿，要么「听 TA 的」，要么「不服，猜拳」。
// half  一人半句   同一件事，两个人手里各有半句话，不念出来谁也猜不准。各选各的，选完才亮。
// fist  猜拳定     没有选项，就一件谁也不想去的事。输了的去。
//
// 猜拳（agree 说不拢、fist 一上来）是两个人各攥一个：都攥好了，一起亮。服务器在亮之前不把手告诉对方。
// 一个年纪能耍一回赖：晚出半拍，先看见 TA 的。TA 那边看得见你手慢了，来得及喊一声「赖皮」；喊冤了算自己输。
//
// 谁开（talkOpen）：房间看两边的安装包都认得才开（room_talk.ts）；没开的照旧各选各的，选完比一比。
// 没人在动的座位：不在场的影子跟着在场的那个走；电脑对门自己拿主意（talkPal）。
//
// 结算走默契事件原来那一套（worldSettle → lifeResolveEvent → talkResolve）。agree 和 fist 不算进默契率（lifeStats）：
// 那个数量的是不商量也想到一块儿；half 算，对上了就是两个人把话说明白了。
//
// 状态：PendingEvent.talk、WorldState.fate.side、DuetState.talk、LogEntry.talk。都是可选字段，不升存档版本。

type TalkKind = "agree" | "half" | "fist";
type FistHand = "rock" | "cut" | "wrap";

/** 指到同一项以后稳住这么久才算数（这当口还能改主意）；说不拢、谁也不动了，先点的那个说了算；不在场的那个多久跟过来（一项都没指的由 wait.ts 数） */
var TALK_HOLD = 0.8;
var TALK_STALE = 60;
var TALK_AWAY = 6;
/** 一人半句：对门不会念（电脑、不在场的），这么久以后它那半句自己亮在你这边 */
var TALK_SAY_AUTO = 3.5;
/** 猜拳：两边都攥好了到亮出来（一起喊的那三声）；耍赖的晚这么久；亮出来看多久；半天不出手的替他出 */
var FIST_BEAT = 1.1;
var FIST_SLY = 1.7;
var FIST_SHOW = 1.7;
var FIST_IDLE = 20;
var FIST_AWAY = 2;
/** 连着几把一样就不争了 */
var FIST_TIES = 3;
/** 出过几把以后才告诉你 TA 爱出什么；历史最多记几把 */
var FIST_BOOK = 4;
var FIST_HIST = 24;
var FIST_HANDS: FistHand[] = ["rock", "cut", "wrap"];
/** 嘴里怎么叫 */
var FIST_NAMES: { [H in FistHand]: string } = { rock: "锤", cut: "剪子", wrap: "包袱" };
/** 出过这么多把，才说得出「一辈子爱出什么」 */
var FIST_KNOWN = 8;
/** 猜过几回以后，剩一个人的时候会想起来（标记 p_fist，content/events/old.yaml 的 o_alone_fist） */
var FIST_MISS = 3;

/** 随机那一格里，要商量的比「不要商量」的容易来这么多 */
var TALK_BOOST = 2;

/** 每个年纪排几件「一人半句」、几件「猜拳定」；一二三保底几件。老了不保：没有主线的日子就那么一两个，占了它别的老事就没处来了 */
var TALK_QUOTA: { [stage: string]: { half: number; fist: number; tandem: number } } = {
  childhood: { half: 3, fist: 2, tandem: 1 },
  teen: { half: 2, fist: 1, tandem: 1 },
  young: { half: 1, fist: 1, tandem: 1 },
  middle: { half: 1, fist: 2, tandem: 1 },
  old: { half: 1, fist: 1, tandem: 0 },
};

/** 排日子的时候，一个年纪算到几岁为止（老了的那段只有几个日子，早点排完） */
var TALK_UNTIL: { [stage: string]: number } = { childhood: 12, teen: 18, young: 30, middle: 58, old: 72 };

/** 半句话和它对得上的那几项。两边对得上的只有一项重着，那就是答案（build-content 会算） */
interface TalkHalf { text: string; fits: string[] }
interface TalkWay { halves: [TalkHalf, TalkHalf]; key: string; text: string }

interface FistState {
  /** hold：各自攥着；beat：都攥好了，正喊那三声；sly：有一个晚了半拍；show：亮出来了 */
  phase: "hold" | "beat" | "sly" | "show";
  /** 这一步从什么时候开始（TalkState.clock 上的秒） */
  at: number;
  round: number;
  ties: number;
  hands: { [R in Role]?: FistHand };
  /** 谁这一把要耍赖（自己知道就行） */
  sly?: Role;
  /** 谁喊了「赖皮」，喊得对不对 */
  cry?: { by: Role; right: boolean };
  win?: Role | null;
  /** 偷看完了还故意输的 */
  soft?: Role;
}

interface TalkState {
  kind: TalkKind;
  clock: number;
  /** agree：指着哪一项（两边都看得见）；half：选了哪一项（选完才亮） */
  point: { [R in Role]?: string };
  /** 头一回自己指的是哪一项：性子照这个记，不照最后定下来的 */
  first: { [R in Role]?: string };
  moved: { [R in Role]: number };
  /** 指到同一项是什么时候 */
  same?: number;
  /** 谁把自己的印挪过去的 */
  gave?: Role;
  fist?: FistState;
  /** half：这一世是哪一问、头半句在谁手里、谁念过了 */
  way?: number;
  lead?: Role;
  said?: { [R in Role]?: boolean };
  /** 定下来了：怎么定的，谁说了算 */
  how?: "agree" | "yield" | "fist" | "tie" | "alone";
  by?: Role;
}

/** 一辈子猜过的拳、商量过的事 */
interface TalkTally {
  /** 指到一块儿的、让了的、猜拳定的 */
  agree: number;
  gave: { [R in Role]: number };
  /** 猜过几回，各赢几回；历来出的手（老的在前）；哪几个年纪耍过赖；叫人逮住几回；偷看了还让的 */
  fists: number;
  win: { [R in Role]: number };
  hist: { [R in Role]: FistHand[] };
  sly: { [R in Role]: string[] };
  caught: { [R in Role]: number };
  soft: { [R in Role]: number };
}

interface TalkContent {
  bond: { agree: Partial<Bond>; yield: Partial<Bond>; fist: Partial<Bond>; found: Partial<Bond> };
  lines: {
    agree: string[]; yield: string[]; fist: string[]; tie: string[];
    /** 猜拳那几种收场多出来的一句 */
    caught: string; wronged: string; sly: string; soft: string;
  };
  /** 头一回喊住耍赖的，留一段回忆 */
  memory: string;
  epitaph: { gave: string; fists: string; sly: string };
}

interface LifeEvent {
  talk?: TalkKind;
  /** half：每一问的两个半句 */
  ways?: TalkWay[];
  /** half：两个人选成一样、可是错了的那句 */
  wrong?: string;
}
interface DuetContent { talk?: TalkContent }
interface DuetState { talk?: TalkTally }
interface PendingEvent { talk?: TalkState }
interface LogEntry {
  /** 商量出来的：怎么定的、谁说了算、猜拳各出了什么；line 是结果卡上多的一句 */
  talk?: { kind: TalkKind; how: string; by?: Role; hands?: { [R in Role]: FistHand }; rounds?: number; line?: string };
}

function talkEvent(c: Content, pe: PendingEvent | null | undefined): LifeEvent | null {
  if (!pe || pe.kind !== "mirror" || !lifeHasEvent(c, pe.eventId)) return null;
  var ev = lifeFindEvent(c, pe.eventId);
  return ev.talk ? ev : null;
}

function talkNew(kind: TalkKind): TalkState {
  return { kind: kind, clock: 0, point: {}, first: {}, moved: { qing: 0, mei: 0 } };
}

function fistNew(at: number): FistState {
  return { phase: "hold", at: at, round: 1, ties: 0, hands: {} };
}

/** 把一件写了 talk 的事摆成要商量的。两边的安装包都认得才调（room_talk.ts）；没调的照旧各选各的 */
function talkOpen(s: LifeState, c: Content, pe: PendingEvent): void {
  var ev = talkEvent(c, pe);
  if (!ev || pe.talk) return;
  var t = talkNew(ev.talk!);
  if (t.kind === "fist") t.fist = fistNew(0);
  if (t.kind === "half") { var q = talkWay(s, ev); t.way = q.way; t.lead = q.lead; t.said = {}; }
  pe.talk = t;
}

/** 这一世问的是哪一问、头半句在谁手里：看种子和日子，两世不一样 */
function talkWay(s: LifeState, ev: LifeEvent): { way: number; lead: Role } {
  var n = s.turn + s.seed;
  return { way: n % ev.ways!.length, lead: Math.floor(n / ev.ways!.length) % 2 ? "mei" : "qing" };
}

/** 这个人手里的半句 */
function talkHalfOf(ev: LifeEvent, t: { way?: number; lead?: Role }, role: Role): TalkHalf {
  return ev.ways![t.way || 0].halves[role === t.lead ? 0 : 1];
}

/** 这一项两个人是不是都走得了：有一个付不起、不够格，就不许指（指了也过不去） */
function talkMay(s: LifeState, c: Content, ev: LifeEvent, id: unknown): boolean {
  var opt = typeof id === "string" ? lifeFindOption(ev, id) : null;
  if (!opt) return false;
  return !lifeGated(ev) || ROLES.every(function (r) { return !cueOptionLock(s, c, r, ev, opt!, 0, lifePairBond(s, r), moneyGrown(s)); });
}

/** 有哪几项两个人走不了（哪一个走不了都算） */
function talkNo(s: LifeState, c: Content, ev: LifeEvent): string[] {
  return ev.options.filter(function (o) { return !talkMay(s, c, ev, o.id); }).map(function (o) { return o.id; });
}

function talkTally(s: LifeState): TalkTally {
  var a = s.duet && s.duet.talk;
  return a || { agree: 0, gave: { qing: 0, mei: 0 }, fists: 0, win: { qing: 0, mei: 0 }, hist: { qing: [], mei: [] }, sly: { qing: [], mei: [] }, caught: { qing: 0, mei: 0 }, soft: { qing: 0, mei: 0 } };
}

/** 这个年纪还能不能耍赖 */
function fistMaySly(s: LifeState, role: Role): boolean {
  return talkTally(s).sly[role].indexOf(lifeTimeAt(s.turn).stage) < 0;
}

/** a 赢不赢 b：1 赢、-1 输、0 一样 */
function fistBeats(a: FistHand, b: FistHand): number {
  if (a === b) return 0;
  return (FIST_HANDS.indexOf(a) + 1) % 3 === FIST_HANDS.indexOf(b) ? 1 : -1;
}

interface TalkOut { error: string | null; entry: LogEntry | null }

// ---------- 动手 ----------

/** 安装包发来的一下（OP.TALK）。晚到的、对不上的当没发生 */
function talkInput(s: LifeState, c: Content, role: Role, body: any): TalkOut {
  var out: TalkOut = { error: null, entry: null };
  var pe = s.world && s.world.event, ev = talkEvent(c, pe);
  if (!pe || !ev || !pe.talk || pe.talk.how || pe.roles.indexOf(role) < 0) return out;
  var t = pe.talk, you = lifeOther(role);
  if (pe.shadow.indexOf(role) >= 0) pe.shadow = pe.shadow.filter(function (r) { return r !== role; }); // 本人回来了
  if (t.fist) {
    fistInput(s, t, role, body);
    return out;
  }
  if (t.kind === "half") {
    if (body.say === true) { t.said![role] = true; t.moved[role] = t.clock; }
    else if (body.point !== undefined) {
      if (!lifeFindOption(ev, String(body.point))) out.error = "没有这个选项";
      else out.entry = talkPick(s, c, pe, role, String(body.point));
    }
    return out;
  }
  if (body.point !== undefined) {
    if (!talkMay(s, c, ev, body.point)) out.error = "这一项你们俩走不了";
    else talkPoint(t, role, String(body.point));
  } else if (body.give === true && t.point[you] && t.point[you] !== t.point[role]) {
    talkPoint(t, role, t.point[you]!);
    t.gave = role;
  } else if (body.fist === true && t.point.qing && t.point.mei && t.point.qing !== t.point.mei) {
    t.fist = fistNew(t.clock);
    t.moved.qing = t.moved.mei = t.clock;
  }
  return out;
}

function talkPoint(t: TalkState, role: Role, id: string): void {
  if (!t.first[role]) t.first[role] = id;
  if (t.point[role] !== id) delete t.gave;
  t.point[role] = id;
  t.moved[role] = t.clock;
  if (t.point[role] !== t.point[lifeOther(role)]) delete t.same;
  else if (t.same === undefined) t.same = t.clock;
}

/** 一人半句：选了就定了。两个人都选了当场结 */
function talkPick(s: LifeState, c: Content, pe: PendingEvent, role: Role, id: string): LogEntry | null {
  var t = pe.talk!;
  t.point[role] = id;
  t.moved[role] = t.clock;
  if (!t.point[lifeOther(role)]) return null;
  t.how = pe.shadow.length ? "alone" : "agree";
  for (var i = 0; i < ROLES.length; i++) pe.choices[ROLES[i]] = t.point[ROLES[i]];
  return worldSettle(s, c, pe);
}

function fistInput(s: LifeState, t: TalkState, role: Role, body: any): void {
  var f = t.fist!, you = lifeOther(role);
  if (body.give === true && t.kind === "agree" && f.phase === "hold") { // 算了，听你的
    delete t.fist;
    talkPoint(t, role, t.point[you]!);
    t.gave = role;
    return;
  }
  if (body.cry === true && (f.phase === "sly" || f.phase === "show") && !f.cry && f.sly !== role) {
    f.cry = { by: role, right: f.sly === you };
    if (f.phase === "sly") { f.phase = "show"; f.at = t.clock; }
    fistJudge(f);
    return;
  }
  if (body.hold === undefined) return;
  var hand = FIST_HANDS.indexOf(body.hold) >= 0 ? (body.hold as FistHand) : null;
  if (f.phase === "sly" && f.sly === role && hand) { // 看见 TA 出的什么了，换一手
    f.hands[role] = hand;
    f.phase = "show";
    f.at = t.clock;
    fistJudge(f);
    return;
  }
  if (f.phase !== "hold") return;
  if (hand) f.hands[role] = hand; else delete f.hands[role];
  if (body.sly === true && hand && fistMaySly(s, role) && !f.sly) f.sly = role;
  else if (f.sly === role && (body.sly === false || !hand)) delete f.sly;
  t.moved[role] = t.clock;
  if (f.hands.qing && f.hands.mei) { f.phase = "beat"; f.at = t.clock; }
}

/** 亮出来了：谁赢。喊「赖皮」喊对了，耍赖的算输；喊冤了，喊的算输 */
function fistJudge(f: FistState): void {
  delete f.soft;
  if (f.cry) { f.win = f.cry.right ? f.cry.by : lifeOther(f.cry.by); return; }
  var b = fistBeats(f.hands.qing!, f.hands.mei!);
  f.win = b === 0 ? null : b > 0 ? "qing" : "mei";
  if (f.sly && f.win === lifeOther(f.sly)) f.soft = f.sly;
}

// ---------- 每一跳 ----------

/** 有事件卡着的时候（world.ts 的 worldAdvance）：钟往前走，指到一块儿的稳一下就算数，拳头到点就亮，不在场的跟过来 */
function talkAdvance(s: LifeState, c: Content, dtSec: number, online: { [R in Role]: boolean }, unhurried: Role | null | undefined, tick: WorldTick): void {
  var pe = s.world!.event!, t = pe.talk!;
  t.clock += Math.max(dtSec, 0);
  var entry: LogEntry | null = null;
  if (t.fist) entry = fistAdvance(s, c, pe, online, unhurried);
  else if (t.kind === "half") {
    for (var i = 0; i < ROLES.length; i++) if (!online[ROLES[i]] && t.clock >= TALK_SAY_AUTO) t.said![ROLES[i]] = true;
  } else if (t.point.qing && t.point.mei) {
    if (t.point.qing === t.point.mei) {
      if (t.clock - (t.same || 0) >= TALK_HOLD) entry = talkSettle(s, c, pe, pe.shadow.length ? "alone" : t.gave ? "yield" : "agree", t.gave ? lifeOther(t.gave) : undefined, t.point.qing);
    } else {
      // 说不拢：不在场的那个跟着在场的；两个人都不动了，后点的那个跟着先点的
      var idle = t.clock - Math.max(t.moved.qing, t.moved.mei);
      var gone = ROLES.filter(function (x) { return !online[x]; });
      var go: Role | null = gone.length === 1 && idle >= TALK_AWAY ? gone[0] : idle >= TALK_STALE ? (t.moved.qing > t.moved.mei ? "qing" : "mei") : null;
      if (go) { talkShade(pe, go); talkPoint(t, go, t.point[lifeOther(go)]!); }
    }
  }
  if (entry) tick.entries.push(entry);
}

function talkShade(pe: PendingEvent, role: Role): void {
  if (pe.shadow.indexOf(role) < 0) pe.shadow.push(role);
}

function fistAdvance(s: LifeState, c: Content, pe: PendingEvent, online: { [R in Role]: boolean }, unhurried: Role | null | undefined): LogEntry | null {
  var t = pe.talk!, f = t.fist!, since = t.clock - f.at;
  if (f.phase === "hold") {
    for (var i = 0; i < ROLES.length; i++) {
      var r = ROLES[i];
      if (f.hands[r]) continue;
      var gone = !online[r];
      if (gone ? since < FIST_AWAY : r === unhurried || since < FIST_IDLE || !f.hands[lifeOther(r)]) continue;
      if (gone) talkShade(pe, r);
      f.hands[r] = FIST_HANDS[Math.floor(lifeRand(s) * 3)];
    }
    if (f.hands.qing && f.hands.mei) { f.phase = "beat"; f.at = t.clock; }
  } else if (f.phase === "beat" && since >= FIST_BEAT) {
    f.at = t.clock;
    if (f.sly) f.phase = "sly";
    else { f.phase = "show"; fistJudge(f); }
  } else if (f.phase === "sly" && since >= FIST_SLY) { // 没换手，就按攥着的出
    f.phase = "show";
    f.at = t.clock;
    fistJudge(f);
  } else if (f.phase === "show" && since >= FIST_SHOW) {
    return fistRound(s, c, pe);
  }
  return null;
}

/** 看完了这一把：记进历史；分出来了就结，一样就再来，连着几把一样就不争了 */
function fistRound(s: LifeState, c: Content, pe: PendingEvent): LogEntry | null {
  var t = pe.talk!, f = t.fist!;
  talkBook(s, function (a) {
    for (var i = 0; i < ROLES.length; i++) {
      var r = ROLES[i], h = a.hist[r].concat([f.hands[r]!]);
      a.hist[r] = h.slice(Math.max(0, h.length - FIST_HIST));
    }
    if (f.sly) {
      a.sly[f.sly] = a.sly[f.sly].concat([lifeTimeAt(s.turn).stage]);
      if (f.cry && f.cry.right) a.caught[f.sly]++;
      if (f.soft) a.soft[f.sly]++;
    }
  });
  if (f.win) return talkSettle(s, c, pe, "fist", f.win, t.kind === "fist" ? undefined : t.point[f.win]);
  f.ties++;
  if (f.ties >= FIST_TIES) {
    var first: Role = t.moved.qing <= t.moved.mei ? "qing" : "mei";
    return talkSettle(s, c, pe, "tie", undefined, t.kind === "fist" ? undefined : t.point[first]);
  }
  t.fist = { phase: "hold", at: t.clock, round: f.round + 1, ties: f.ties, hands: {} };
  t.moved.qing = t.moved.mei = t.clock;
  return null;
}

/** 改一笔账：整份换成新的，不在宿主对象上原地动（见 duet.ts 的 duetOwedOf） */
function talkBook(s: LifeState, edit: (a: TalkTally) => void): void {
  var a: TalkTally = JSON.parse(JSON.stringify(talkTally(s)));
  edit(a);
  duetOf(s).talk = a;
}

// ---------- 结算 ----------

/** 定下来了：两个人都记成选了那一项（猜拳定的：输了的去，赢了的看着），走默契事件原来的结算 */
function talkSettle(s: LifeState, c: Content, pe: PendingEvent, how: "agree" | "yield" | "fist" | "tie" | "alone", by: Role | undefined, id: string | undefined): LogEntry {
  var t = pe.talk!;
  t.how = how;
  if (by) t.by = by;
  for (var i = 0; i < ROLES.length; i++) {
    var r = ROLES[i];
    pe.choices[r] = id !== undefined ? id : by === r ? "stay" : "go";
  }
  if (!pe.shadow.length) {
    talkBook(s, function (a) {
      if (how === "yield") a.gave[lifeOther(by!)]++;
      else if (how === "agree") a.agree++;
      else if (how === "fist" || how === "tie") { a.fists++; if (by) a.win[by]++; }
    });
  }
  return worldSettle(s, c, pe);
}

/**
 * 有人拿 CHOOSE 来选（world.ts 的 worldChoose）：旧安装包、机器人、等够了替人选的影子（wait.ts）。
 * 当成指了一项；影子跟着在场的那个指。
 */
function talkChoose(s: LifeState, c: Content, role: Role, optionId: string, fromShadow: boolean): { error: string | null; entry: LogEntry | null } {
  var pe = s.world!.event!, t = pe.talk!, ev = lifeFindEvent(c, pe.eventId), you = lifeOther(role);
  if (t.fist) return { error: null, entry: null };
  var id = fromShadow && t.point[you] ? t.point[you]! : optionId;
  if (!lifeFindOption(ev, id)) return { error: "没有这个选项", entry: null };
  if (t.kind === "agree" && !talkMay(s, c, ev, id)) {
    if (!fromShadow) return { error: "这一项你们俩走不了", entry: null };
    id = ev.options.filter(function (o) { return talkMay(s, c, ev, o.id); })[0].id; // 至少有两项谁都走得了（build-content）
  }
  if (fromShadow) talkShade(pe, role);
  if (t.kind === "half") return { error: null, entry: talkPick(s, c, pe, role, id) };
  talkPoint(t, role, id);
  return { error: null, entry: null };
}

/** 一步到位（平衡、出图这些不走房间的工具）：各照自己的性子指一项，说不拢就有一半让、一半猜拳；一人半句有七成对得上 */
function talkDice(s: LifeState, c: Content): LogEntry {
  var pe = s.world!.event!, ev = lifeFindEvent(c, pe.eventId);
  talkOpen(s, c, pe);
  var t = pe.talk!;
  if (t.kind === "fist") {
    t.fist!.hands = { qing: FIST_HANDS[Math.floor(lifeRand(s) * 3)], mei: FIST_HANDS[Math.floor(lifeRand(s) * 3)] };
    var win: Role = lifeRand(s) < 0.5 ? "qing" : "mei";
    return talkSettle(s, c, pe, "fist", win, undefined);
  }
  if (t.kind === "half") {
    var key = ev.ways![t.way!].key;
    for (var i = 0; i < ROLES.length; i++) t.point[ROLES[i]] = lifeRand(s) < 0.85 ? key : ev.options[Math.floor(lifeRand(s) * ev.options.length)].id;
    for (var j = 0; j < ROLES.length; j++) pe.choices[ROLES[j]] = t.point[ROLES[j]];
    t.how = "agree";
    return worldSettle(s, c, pe);
  }
  var may = ev.options.filter(function (o) { return talkMay(s, c, ev, o.id); });
  for (var k = 0; k < ROLES.length; k++) {
    var id = lifeShadowChoose(s, c, ROLES[k], ev.id);
    talkPoint(t, ROLES[k], talkMay(s, c, ev, id) ? id : may[Math.floor(lifeRand(s) * may.length)].id);
  }
  if (t.point.qing === t.point.mei) return talkSettle(s, c, pe, "agree", undefined, t.point.qing);
  var by: Role = lifeRand(s) < 0.5 ? "qing" : "mei";
  return talkSettle(s, c, pe, lifeRand(s) < 0.5 ? "yield" : "fist", by, t.point[by]);
}

/** 性子按谁记：商量定的，照自己头一回指的那项；猜拳定的、对答案的不算性子（sim.ts 的 lifeResolveEvent） */
function talkOwn(pe: PendingEvent, ev: LifeEvent, role: Role, picked: EventOption): EventOption | null {
  if (!ev.talk || ev.talk === "agree" && !pe.talk) return picked;
  if (ev.talk !== "agree") return null;
  return lifeFindOption(ev, pe.talk!.first[role] || picked.id) || picked;
}

/** lifeResolveEvent 里，mirror 事件先问这里：是商量出来的就在这儿结（返回 true），不走共鸣 / 错位 */
function talkResolve(s: LifeState, c: Content, pe: PendingEvent, ev: LifeEvent, entry: LogEntry): boolean {
  if (!ev.talk || (ev.talk === "agree" && !pe.talk)) return false;
  var rules = c.duet.talk!, t = pe.talk || null, L = rules.lines;
  var f = t && t.fist;
  var both = function (bond: Partial<Bond>, flags: string[]) {
    lifeApplyBond(s, c, bond);
    lifeAddFlags(s.persons!.qing, flags);
    lifeAddFlags(s.persons!.mei, flags);
  };
  var remember = function (title: string | undefined | null) {
    if (title) s.memories.push({ title: title, eventId: ev.id, turn: s.turn, age: entry.age, vivid: 3 });
  };
  var vars = function (win: Role): { [k: string]: string } { return { a: s.persons![win].name, b: s.persons![lifeOther(win)].name }; };
  var say = function (list: string[], win: Role): string { return duetFill(list[(s.turn * 5 + s.seed) % list.length], vars(win)); };
  var line = "";
  var info: { kind: TalkKind; how: string; by?: Role; hands?: { [R in Role]: FistHand }; rounds?: number; line?: string } = { kind: ev.talk, how: t && t.how ? t.how : "agree" };
  if (s.world) s.world.warm = true;

  if (ev.talk === "half") {
    var q = t && t.way !== undefined ? { way: t.way, lead: t.lead! } : talkWay(s, ev), way = ev.ways![q.way];
    var same = pe.choices.qing === pe.choices.mei, ok = same && pe.choices.qing === way.key;
    entry.resonance = ok;
    info.how = ok ? "found" : same ? "wrong" : "apart";
    if (ok) {
      var res = ev.resonance && ev.resonance[way.key];
      entry.text = way.text;
      both(rules.bond.found, ["p_half"].concat(res ? res.flags : []));
      if (res) remember(res.memory);
    } else if (same) entry.text = ev.wrong || "";
    else { entry.text = ev.dissonance!.text; both(ev.dissonance!.bond, ev.dissonance!.flags); }
    entry.talk = info;
    entry.duet = { outcome: ok ? "res" : "miss" };
    return true;
  }

  entry.resonance = true;
  if (ev.talk === "fist") {
    var win: Role | null = t && t.by ? t.by : pe.choices.qing === pe.choices.mei ? null : pe.choices.qing === "stay" ? "qing" : "mei";
    info.how = win ? "fist" : "tie";
    entry.text = win ? duetFill(ev.dissonance!.text, vars(win)) : ev.resonance!.go.text;
    if (win) { info.by = win; remember(ev.resonance!.stay && ev.resonance!.stay.memory); } else remember(ev.resonance!.go.memory);
    both(rules.bond.fist, !pe.shadow.length && fistCount(s) + 1 >= FIST_MISS ? ["p_fist"] : []);
  } else {
    var hit = ev.resonance && ev.resonance[pe.choices.qing!];
    entry.text = hit ? hit.text : "";
    both(info.how === "yield" ? rules.bond.yield : info.how === "fist" ? rules.bond.fist : rules.bond.agree, hit ? hit.flags : []);
    if (hit && (!t || t.first.qing === t.first.mei)) remember(hit.memory); // 头一下就指到一处的才留一段回忆；劝出来的不留，不然一世多出十来段
    if (t && t.by) info.by = t.by;
    if (info.how === "agree") line = say(L.agree, "qing");
    else if (info.how === "yield") line = say(L.yield, t!.by!);
    else if (info.how === "fist") line = say(L.fist, t!.by!);
    else if (info.how === "tie") line = say(L.tie, "qing");
  }
  if (f && f.hands.qing && f.hands.mei) {
    info.hands = { qing: f.hands.qing, mei: f.hands.mei };
    info.rounds = f.round;
    if (f.cry) {
      line = duetFill(f.cry.right ? L.caught : L.wronged, vars(f.cry.by));
      if (f.cry.right && rules.memory && !duetHasMemory(s, rules.memory)) remember(rules.memory);
    } else if (f.soft) line = duetFill(L.soft, vars(f.soft));
    else if (f.sly) line = duetFill(L.sly, vars(f.sly));
  }
  if (line) info.line = line;
  entry.talk = info;
  entry.duet = { outcome: "res" };
  return true;
}

/** 结局的闲话：谁让得多、猜过几回拳、谁爱耍赖 */
function talkEpitaph(s: LifeState, c: Content): string[] {
  var a = s.duet && s.duet.talk, rules = c.duet.talk, out: string[] = [];
  if (!a || !rules) return out;
  var names = { a: s.persons!.qing.name, b: s.persons!.mei.name };
  if (a.gave.qing + a.gave.mei >= 3) out.push(duetFill(rules.epitaph.gave, { a: names.a, b: names.b, x: a.gave.qing, y: a.gave.mei }));
  if (a.fists >= 3) out.push(duetFill(rules.epitaph.fists, { a: names.a, b: names.b, n: a.fists, x: a.win.qing, y: a.win.mei }));
  for (var i = 0; i < ROLES.length; i++) {
    var r = ROLES[i], n = a.sly[r].length;
    if (n) out.push(duetFill(rules.epitaph.sly, { a: s.persons![r].name, b: s.persons![lifeOther(r)].name, x: n, y: a.caught[r] }));
  }
  return out;
}

// ---------- 给安装包看的 ----------

/**
 * 一个人看得见的那一份（OP.TALK s→c）。守住的几样：half 里对方选了什么、没念过的半句；
 * 猜拳亮出来之前对方攥的是什么、谁要耍赖（耍赖的那个自己先看见，被耍的只看见对方的手慢了）
 */
function talkView(s: LifeState, c: Content, pe: PendingEvent | null | undefined, role: Role): any {
  var ev = talkEvent(c, pe);
  if (!ev || !pe || !pe.talk) return null;
  var t = pe.talk, you = lifeOther(role);
  var out: any = { event: pe.eventId, kind: t.kind };
  if (t.kind === "half") {
    out.mine = talkHalfOf(ev, t, role).text;
    out.ta = t.said![you] ? talkHalfOf(ev, t, you).text : null;
    out.said = !!t.said![role];
    out.pick = t.point[role] || null;
    out.chosen = !!t.point[you];
  }
  if (t.kind === "agree") {
    out.point = { qing: t.point.qing || null, mei: t.point.mei || null };
    out.no = talkNo(s, c, ev);
  }
  var f = t.fist;
  if (f) {
    var open = f.phase === "show", peek = f.phase === "sly" && f.sly === role, a = talkTally(s), hist = a.hist[you];
    out.fist = {
      phase: f.phase, round: f.round, mine: f.hands[role] || null, held: !!f.hands[you],
      ta: open || peek ? f.hands[you]! : null,
      late: f.phase === "sly" ? (f.sly === role ? "me" : "ta") : null,
      win: open ? f.win || null : null, tie: open && !f.win,
      cry: f.cry || null, soft: open && f.soft ? f.soft : null, was: open && f.sly ? f.sly : null,
      sly: fistMaySly(s, role), armed: f.sly === role,
      book: hist.length >= FIST_BOOK ? { last: hist.slice(Math.max(0, hist.length - 5)), fav: fistFav(hist), n: hist.length } : null,
    };
  }
  return out;
}

/** 历来出得最多的那一手；有两样并着就不说 */
function fistFav(hist: FistHand[]): { hand: FistHand; n: number } | null {
  var best: FistHand | null = null, n = 0, twin = false;
  for (var i = 0; i < FIST_HANDS.length; i++) {
    var k = hist.filter(function (h) { return h === FIST_HANDS[i]; }).length;
    if (k > n) { best = FIST_HANDS[i]; n = k; twin = false; } else if (k === n) twin = true;
  }
  return best && !twin ? { hand: best, n: n } : null;
}

/** 两个人都在、真猜过几回：照长卷数，旧安装包一步到位的也算 */
function fistCount(s: LifeState): number {
  return s.log.filter(function (e) { return !!e.talk && (e.talk.how === "fist" || e.talk.how === "tie") && !e.shadow.length; }).length;
}

/** 老了那一把里说得出来的（drama.ts）：这个人历来爱出哪一手、是不是赢得多的那个。猜得少、说不准的不说 */
function fistRecall(s: LifeState, role: Role): { fav: string; lead: boolean } | null {
  var a = talkTally(s), fav = a.hist[role].length >= FIST_KNOWN ? fistFav(a.hist[role]) : null;
  return fav ? { fav: FIST_NAMES[fav.hand], lead: a.win[role] >= a.win[lifeOther(role)] + 2 } : null;
}

/** 这会儿还欠着动作的人（wait.ts 数着等他）：猜拳自己有钟，不在这儿数 */
function talkOwes(pe: PendingEvent): Role[] {
  var t = pe.talk!;
  return t.fist ? [] : pe.roles.filter(function (r) { return !t.point[r]; });
}

// ---------- 排日子 ----------

/** 摊开：这个年纪排 quota 件，第 done 件几岁起来得了。小时候一年四天，一季算四分之一岁：光按整岁数算，回回都在开春那天轮到，秋天的事一辈子排不上 */
function talkSpread(s: LifeState, t: TimeInfo, key: string, lo: number, hi: number, done: number, quota: number): boolean {
  var age = t.age + (t.season ? SEASON_ORDER.indexOf(t.season) / 4 : 0);
  return done < quota && age >= lo + ((hi - lo) * 0.85 * (done + 0.6 * treatHash(s, key + t.stage + done))) / quota;
}

/** 这个年纪里 pick 挑出来的那一类，今天轮到哪一件；没轮到是 null */
function talkDue(s: LifeState, c: Content, t: TimeInfo, seen: { [id: string]: boolean }, key: string, quota: number, mine: (e: LifeEvent) => boolean, ok: (e: LifeEvent) => boolean): string | null {
  var done = 0, lo = 999, hi = TALK_UNTIL[t.stage] || 80, best: LifeEvent | null = null, did = againDid(s);
  var order = function (e: LifeEvent) { return (did.indexOf(e.id) >= 0 ? 1 : 0) + treatHash(s, e.id); }; // 上一世演过的排到后头（again.ts）
  for (var i = 0; i < c.events.length; i++) {
    var e = c.events[i];
    if (e.stage !== t.stage || !mine(e)) continue;
    lo = Math.min(lo, e.requires.minAge || 0);
    if (seen[e.id]) done++;
    else if (ok(e) && (!best || order(e) < order(best))) best = e;
  }
  return best && talkSpread(s, t, key, lo, hi, done, quota) ? best.id : null;
}

/** 「一二三」保底（world.ts 的 worldStartDay）：一个年纪一件，占的是没有关口的那一格；随机抽的话一世碰不上一件 */
function tandemToday(s: LifeState, c: Content, t: TimeInfo, seen: { [id: string]: boolean }, ok: (e: LifeEvent) => boolean): string | null {
  return talkDue(s, c, t, seen, "tandem", (TALK_QUOTA[t.stage] || { tandem: 0 }).tandem, function (e) { return !!e.tandem; }, ok);
}

/** 随机那一格抽不抽得到「一二三」：有保底的年纪不抽，排满了剩下的留给下一世，也不占别的老事的份。老年不保底，照旧随机碰 */
function tandemLoose(e: LifeEvent): boolean {
  return !e.tandem || !(TALK_QUOTA[e.stage] || { tandem: 0 }).tandem;
}

/** 多出来的那一件：一人半句、猜拳定。不看地方，两个人碰在一处、手上都没事就来（talkNow） */
function talkToday(s: LifeState, c: Content, t: TimeInfo, seen: { [id: string]: boolean }, ok: (e: LifeEvent) => boolean): string | null {
  var q = TALK_QUOTA[t.stage];
  if (!q) return null;
  var half = talkDue(s, c, t, seen, "half", q.half, function (e) { return e.talk === "half"; }, ok);
  var fist = talkDue(s, c, t, seen, "fist", q.fist, function (e) { return e.talk === "fist"; }, ok);
  return half && fist ? (treatHash(s, "side" + s.turn) < 0.5 ? half : fist) : half || fist;
}

/** 这一段来不来：两个人都在、都闲着、在一张图上；命运那一件这一段就要来的先让它，刚过完一件两个人的事也缓一段 */
function talkNow(s: LifeState, c: Content, online: { [R in Role]: boolean }): PendingEvent | null {
  var w = s.world!, id = w.fate.side;
  if (!id || w.done.indexOf(id) >= 0 || w.slot < 1 || worldAliveRoles(s).length < 2) return null;
  var a = w.actors.qing!, b = w.actors.mei!, here = worldSceneAt(c, a.y), there = worldSceneAt(c, b.y);
  if (!here || !there || here.id !== there.id || !online.qing || !online.mei || !worldIdle(a) || !worldIdle(b)) return null;
  var m = w.fate.mirror;
  if (m && w.done.indexOf(m) < 0 && worldOverlaps(lifeFindEvent(c, m).when, w.slot)) return null;
  for (var i = s.log.length - 1; i >= 0 && s.log[i].turn === s.turn; i--) {
    var e = s.log[i];
    if (e.kind === "mirror" && e.minute !== null && e.minute >= SLOTS[w.slot][0]) return null;
  }
  return { eventId: id, kind: "mirror", roles: ROLES.slice(), choices: {}, shadow: [] };
}

// ---------- 存档修复 ----------

/** 剧情改了以后（save.ts 的 lifeRepair 调用）：正商量着的那件对不上了，重新摆；排着的那件没了，作废 */
function talkRepair(s: LifeState, c: Content, notes: string[]): void {
  var w = s.world;
  if (!w) return;
  if (w.fate.side && !lifeHasEvent(c, w.fate.side)) { notes.push("fate.side " + w.fate.side + " 已不存在，作废"); delete w.fate.side; }
  var pe = w.event, t = pe && pe.talk;
  if (!pe || !t) return;
  var ev = talkEvent(c, pe);
  var ok = !!ev && ev.talk === t.kind && (t.kind !== "half" || !!ev.ways![t.way || 0]);
  for (var i = 0; ok && i < ROLES.length; i++) {
    var p = t.point[ROLES[i]], q = t.first[ROLES[i]];
    if ((p && !lifeFindOption(ev!, p)) || (q && !lifeFindOption(ev!, q))) ok = false;
  }
  if (ok) return;
  notes.push("商量着的 " + pe.eventId + " 对不上了，重新摆");
  delete pe.talk;
  if (ev) talkOpen(s, c, pe);
}
