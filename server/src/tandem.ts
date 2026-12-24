// 「一二三」：两个人得同时动手的事。纯函数，不依赖 Nakama。设计说明见 docs/DUET.md 第六节。
//
// 默契事件原来只有一种做法：各选各的，选完比一比。这里是另一种：不选，动手。三步连成一件事——
//
// 等        今天命运准备的那件默契事，一个人先走到了地方、对门还没来：记下他等了多久（现实里的秒）。
//           人到齐了事才发生；等的那一截写进那天的结算（entry.waited），等久了留一段回忆。所有默契事件都算，不只是要动手的。
// 一人一头  带 tandem 的默契事件（content/events/tandem.yaml）开始以后先攥住：东西两头，一人一头，先到先得。
//           攥到同一头的那个被弹开（另一头还空着）。两头都有人了才往下。
// 一二三    游戏不替人倒数。每人点三下：一、二、三。对门每点一下，这边马上知道（OP.TANDEM，客户端拿它闪一下、震一下）。
//           头两下是找对方的拍子，只有第三下算数：两个人的第三下差在 ok 毫秒以内就是齐了。
//           没齐可以再数，最多 tries 回。头一回就齐、数了几回才齐、几回都没齐，是三种结算。
//
// 对门不是人在数的时候（不在线的影子、一个人过的那位电脑对门、不认识这套的旧安装包、半天不动的人）由服务器跟着数（auto）：
// 它等人先起头，照着人头两下的间隔去够第三下，默契越高够得越准。所以一个人也玩得了，而且玩的是「数得稳，TA 才跟得上」。
//
// 结算走默契事件原来那一套（lifeResolveEvent）：齐了两个人都记成选了 on，没齐都记成 off，
// tandemResolve 接管「共鸣 / 错位」那一步。计入默契率、长卷、回忆，一样不少。
//
// 时间：这件事自己有一个钟（TandemState.clock，事件开始以来的秒，tandemAdvance 往前拨）。
// 人点的那一下按安装包报上来的时刻算（room.ts 折成「多少秒以前」），不然两个人的差会被每秒十跳的房间量成 100 毫秒一格。
//
// 状态：PendingEvent.tandem / waited、WorldState.early、LogEntry.tandem / waited。都是可选字段，不升存档版本。

/** 攥住以后多久不动，影子替他动（人可能走开了）。一个人过的那个真人不催 */
var TANDEM_PATIENCE = 30;
/** 起了头的一回最多数这么久：一个数完了、另一个迟迟不数，这一回算没齐 */
var TANDEM_ROUND_MAX = 8;
/** 自己两下之间最少隔这么久（连点、手抖的那一下不算） */
var TANDEM_MIN_GAP = 0.25;
/** 安装包报上来的时刻最多往回认这么久 */
var TANDEM_MAX_AGO = 1.5;
/** 跟着数的那一位：看见人起头以后多久跟上第一下 */
var TANDEM_AUTO_REACT = 0.32;
/** 人一直不起头，跟着数的那一位等这么久自己先数（它数得很匀：一下 TANDEM_AUTO_BEAT 秒） */
var TANDEM_AUTO_LEAD = 5;
var TANDEM_AUTO_BEAT = 0.8;
/** 跟着数的那一位第三下最多偏多少秒：默契低的时候、默契到顶的时候 */
var TANDEM_AUTO_OFF = [0.36, 0.09];
/** 第几遍（「第二遍」，不是 duetCount 的「两」） */
var TANDEM_NTH = ["", "一", "二", "三", "四", "五"];

interface TandemDef {
  /** 两个人中间的那样东西，客户端按它画（client/scripts/duet/tandem_ui.gd 的 THINGS；不认识的画成一根杠） */
  thing: string;
  /** 两头叫什么（「前头」「后头」） */
  ends: [string, string];
  /** 第三下喊的那个字（「起」「抖」） */
  call: string;
  /** 数了不止一回才齐的那句和回忆；不写就用头一回齐了的 */
  again: { text: string; memory: string | null; bond: Partial<Bond>; flags: string[] } | null;
}

interface TandemState {
  /** grip：还在攥两头；count：在数 */
  phase: "grip" | "count";
  /** 谁攥着哪一头（0 / 1） */
  ends: { [R in Role]?: number };
  /** 第几回数（从 1 起） */
  round: number;
  /** 这一回每个人点下的几拍：这件事自己的钟上的秒 */
  taps: { [R in Role]: number[] };
  /** 这件事开始以来的秒 */
  clock: number;
  /** 每个人上回动手（或者轮到他动手）是什么时候 */
  moved: { [R in Role]: number };
  /** 这一回头一下是什么时候落的（0：还没人起头）；since 是这一回从什么时候开始等人起头 */
  roundAt: number;
  since: number;
  /** 服务器跟着数的座位 */
  auto: { [R in Role]?: boolean };
  /** 跟着数的那一位接下来要点的几下（钟上的秒，从早到晚） */
  plan: { [R in Role]?: number[] };
  /** 没齐的那几回，第三下各差了多少毫秒（-1：有人没数完） */
  gaps: number[];
  /** 齐了的那一回差多少毫秒（结算时填） */
  hit?: number;
  /** 这一回是跟着数的那一位起的头（人一直没动） */
  lead?: Role;
}

/** 房间要马上转给两边的一下（OP.TANDEM s→c）：谁攥住了哪头 / 谁点了第几下 / 这一回没齐 */
interface TandemBeat { role?: Role; grip?: number | null; tap?: number; round?: number; miss?: number; bump?: Role }

interface TandemOut { error: string | null; entry: LogEntry | null; beats: TandemBeat[] }

interface TandemContent {
  /** 第三下差在多少毫秒以内：分毫不差 / 齐了 */
  tight: number;
  ok: number;
  /** 最多数几回 */
  tries: number;
  /** 齐了、而且分毫不差，默契再添这么多 */
  tightSync: number;
  lines: { tight: string; again: string; shadow: string };
}

interface WaitContent {
  /** 等了多少秒算：先到一步 / 等了一阵 / 等了很久 */
  secs: [number, number, number];
  lines: [string, string, string];
  /** 等了一阵以上，亲近添这么多 */
  close: number;
  /** 等了很久留下的回忆（一辈子一回） */
  memory: string;
}

interface LifeEvent { tandem?: TandemDef }
interface DuetContent { tandem?: TandemContent; wait?: WaitContent }
interface PendingEvent {
  tandem?: TandemState;
  /** 这件事之前谁先到的、等了多少秒（world.early 挪过来的） */
  waited?: { role: Role; sec: number };
}
interface WorldState {
  /** 今天那件默契事（id），谁先到了地方在等，等了多少秒 */
  early?: { id: string; role: Role; sec: number };
}
interface WorldTick { beats?: TandemBeat[] }
interface LogEntry {
  /** 要动手的那种默契事怎么结的：out 是 tight（分毫不差）/ together（齐了）/ again（数了几回才齐）/ apart（没齐） */
  tandem?: { out: string; ends: { [R in Role]: number }; round: number; gap: number | null; gaps: number[]; auto: Role[]; lines: string[] };
  /** 谁先到的、等了多少秒、卡上多的那一句 */
  waited?: { role: Role; sec: number; line: string };
}

function tandemRules(c: Content): TandemContent {
  var t = c.duet && c.duet.tandem;
  return t || { tight: 120, ok: 300, tries: 3, tightSync: 1, lines: { tight: "", again: "", shadow: "" } };
}

function tandemIs(c: Content, pe: PendingEvent | null | undefined): boolean {
  return !!pe && pe.kind === "mirror" && lifeHasEvent(c, pe.eventId) && !!lifeFindEvent(c, pe.eventId).tandem;
}

/** 这件事的动手状态：没有就现建（测试、旧存档里直接摆出来的事件） */
function tandemOf(pe: PendingEvent): TandemState {
  if (!pe.tandem) pe.tandem = { phase: "grip", ends: {}, round: 1, taps: { qing: [], mei: [] }, clock: 0, moved: { qing: 0, mei: 0 }, roundAt: 0, since: 0, auto: {}, plan: {}, gaps: [] };
  return pe.tandem;
}

// ---------- 等 ----------

/**
 * 每一跳（world.ts 的 worldAdvance，命运触发之前）：今天那件默契事，正好只有一个人到了地方、对门在线却还没来，就算他在等。
 * 对门不在线不算（影子一叫就到）；人走开了不清零，回来接着算；换成另一个人先到，从头算。
 */
function tandemEarly(s: LifeState, c: Content, dtSec: number, online: { [R in Role]: boolean }) {
  var w = s.world!;
  var id = w.fate.mirror;
  if (!id || w.done.indexOf(id) >= 0 || !lifeHasEvent(c, id)) { if (w.early) delete w.early; return; }
  if (w.early && w.early.id !== id) delete w.early;
  var roles = worldAliveRoles(s);
  if (roles.length < 2 || !online.qing || !online.mei) return;
  var mev = lifeFindEvent(c, id);
  if (!storyNow(mev, w.slot)) return;
  var here: Role[] = [];
  for (var i = 0; i < roles.length; i++) if (worldIdle(w.actors[roles[i]]) && storyHere(c, mev, w.actors[roles[i]])) here.push(roles[i]);
  if (here.length !== 1) return;
  if (!w.early || w.early.role !== here[0]) w.early = { id: id, role: here[0], sec: 0 };
  w.early.sec += Math.max(dtSec, 0);
}

/** 给客户端看的：谁在哪儿等、等了多久（对门的牌子上写「TA 在海河边等你」） */
function tandemEarlyView(s: LifeState, c: Content): { role: Role; sec: number; at: string } | null {
  var w = s.world;
  if (!w || !w.early || w.event || w.early.id !== w.fate.mirror || w.done.indexOf(w.early.id) >= 0 || !lifeHasEvent(c, w.early.id)) return null;
  var wc = c.duet && c.duet.wait;
  if (!wc || w.early.sec < 1) return null;
  var mev = lifeFindEvent(c, w.early.id);
  // 等不及走开了、去忙别的了：这会儿没在等（sec 留着，回来接着算）
  var wa = w.actors[w.early.role];
  if (!worldIdle(wa) || !storyHere(c, mev, wa)) return null;
  var at = "";
  if (mev.where) at = lifeAt(lifeMapIndex(c).zones, mev.where).name;
  else if (storyIs(mev)) at = lifeAt(lifeMapIndex(c).scenes, mev.scene).name;
  return { role: w.early.role, sec: Math.floor(w.early.sec), at: at };
}

/** 等了多久算第几档（0：前后脚到的，不提） */
function tandemWaitTier(c: Content, sec: number): number {
  var wc = c.duet && c.duet.wait;
  if (!wc) return 0;
  var tier = 0;
  for (var i = 0; i < wc.secs.length; i++) if (sec >= wc.secs[i]) tier = i + 1;
  return tier;
}

/** 默契事件开始（world.ts 的 worldFate）：等的那一截挪到这件事上；要动手的事把状态摆好 */
function tandemStart(s: LifeState, c: Content, pe: PendingEvent) {
  var w = s.world!;
  if (w.early) {
    if (w.early.id === pe.eventId && tandemWaitTier(c, w.early.sec) > 0) pe.waited = { role: w.early.role, sec: Math.round(w.early.sec) };
    delete w.early;
  }
  if (tandemIs(c, pe)) tandemOf(pe);
}

/** 默契事件结算以后（world.ts 的 worldSettle，entry 写回长卷之前）：等的那一截写上去 */
function tandemWaited(s: LifeState, c: Content, pe: PendingEvent, entry: LogEntry) {
  var wc = c.duet && c.duet.wait;
  if (!wc || !pe.waited || pe.kind !== "mirror") return;
  var tier = tandemWaitTier(c, pe.waited.sec);
  if (tier <= 0) return;
  var r = pe.waited.role, o = lifeOther(r);
  var names = { a: s.persons![r].name, b: s.persons![o].name };
  entry.waited = { role: r, sec: pe.waited.sec, line: duetFill(wc.lines[tier - 1], names) };
  if (tier >= 2 && wc.close) lifeApplyBond(s, c, { close: wc.close });
  if (tier >= 3 && wc.memory && !duetHasMemory(s, wc.memory)) s.memories.push({ title: wc.memory, eventId: pe.eventId, turn: s.turn, age: entry.age, vivid: 2 });
}

// ---------- 一人一头 ----------

function tandemOut(): TandemOut {
  return { error: null, entry: null, beats: [] };
}

/** 两头都有人了：开始数 */
function tandemGripped(t: TandemState, out: TandemBeat[]) {
  if (t.phase !== "grip" || t.ends.qing === undefined || t.ends.mei === undefined || t.ends.qing === t.ends.mei) return;
  t.phase = "count";
  t.round = 1;
  t.taps = { qing: [], mei: [] };
  t.plan = {};
  delete t.lead;
  t.roundAt = 0;
  t.since = t.clock;
  t.moved = { qing: t.clock, mei: t.clock };
  out.push({ round: 1 });
}

/** 攥住一头（end 是 0 / 1），或者松手（null）。那一头对门攥着了：攥不上，回一个 bump 让客户端把手弹开 */
function tandemGrip(s: LifeState, c: Content, role: Role, end: any): TandemOut {
  var out = tandemOut();
  var w = s.world;
  if (!w || !w.event || w.event.roles.indexOf(role) < 0 || !tandemIs(c, w.event)) { out.error = "现在没有要你搭手的事"; return out; }
  var t = tandemOf(w.event);
  if (t.phase !== "grip") return out; // 已经在数了：手不松
  t.moved[role] = t.clock;
  if (t.auto[role]) tandemTakeBack(w.event, role); // 本人回来动手了
  if (end === null || end === undefined) {
    if (t.ends[role] !== undefined) { delete t.ends[role]; out.beats.push({ role: role, grip: null }); }
    return out;
  }
  var e = Number(end) === 1 ? 1 : 0;
  if (t.ends[lifeOther(role)] === e) { out.beats.push({ bump: role, grip: e }); return out; }
  if (t.ends[role] === e) return out;
  t.ends[role] = e;
  out.beats.push({ role: role, grip: e });
  tandemGripped(t, out.beats);
  return out;
}

// ---------- 一二三 ----------

/** 默契折成 0~1（和关口上拉一把同一把尺子） */
function tandemShare(s: LifeState, c: Content): number {
  return pullSyncShare(c, s.bond.sync);
}

/** 这一回重来（没齐、或者有人没数完） */
function tandemNextRound(t: TandemState) {
  t.round += 1;
  t.taps = { qing: [], mei: [] };
  t.plan = {};
  delete t.lead;
  t.roundAt = 0;
  t.since = t.clock;
  t.moved = { qing: t.clock, mei: t.clock };
}

/** 人点了一下以后，跟着数的那一位排它接下来的几下 */
function tandemFollow(s: LifeState, c: Content, t: TandemState, human: Role) {
  var a = lifeOther(human);
  if (!t.auto[a] || t.auto[human]) return;
  if (t.lead === a) return; // 它起的头：照自己的拍子数完，人去跟它
  var ht = t.taps[human], at = t.taps[a];
  var plan = t.plan[a] || [];
  if (ht.length === 1) {
    // 看见人起头了，跟上第一下
    if (at.length + plan.length === 0) t.plan[a] = [Math.max(t.clock, ht[0] + TANDEM_AUTO_REACT + lifeRand(s) * 0.1)];
    return;
  }
  if (ht.length !== 2) return; // 第三下不用再排：人点第二下的时候已经排好了
  var beat = ht[1] - ht[0];
  var next: number[] = [];
  var last = at.length ? at[at.length - 1] : -1;
  if (at.length === 0) { last = plan.length ? plan[0] : Math.max(t.clock, ht[0] + TANDEM_AUTO_REACT); next.push(last); }
  if (at.length <= 1) { last = Math.max(ht[1] + 0.1 + lifeRand(s) * 0.06, last + TANDEM_MIN_GAP, t.clock); next.push(last); }
  // 第三下：照人头两下的间隔往后够。默契越高偏得越少
  var off = TANDEM_AUTO_OFF[0] + (TANDEM_AUTO_OFF[1] - TANDEM_AUTO_OFF[0]) * tandemShare(s, c);
  next.push(Math.max(ht[1] + beat + (lifeRand(s) * 2 - 1) * off, last + TANDEM_MIN_GAP, t.clock));
  t.plan[a] = next;
}

/** 两个人都数完了：比第三下。齐了就结；没齐再来一回，回数用完也结 */
function tandemJudge(s: LifeState, c: Content, pe: PendingEvent, out: TandemOut) {
  var t = pe.tandem!;
  var rules = tandemRules(c);
  var done = t.taps.qing.length >= 3 && t.taps.mei.length >= 3;
  var late = t.roundAt > 0 && t.clock - t.roundAt > TANDEM_ROUND_MAX;
  if (!done && !late) return;
  var gap = done ? Math.round(Math.abs(t.taps.qing[2] - t.taps.mei[2]) * 1000) : -1;
  if (done && gap <= rules.ok) {
    t.hit = gap;
    out.entry = tandemSettle(s, c, pe, true);
    return;
  }
  t.gaps = t.gaps.concat([gap]);
  if (t.round >= rules.tries) { out.entry = tandemSettle(s, c, pe, false); return; }
  out.beats.push({ miss: gap, round: t.round + 1 });
  tandemNextRound(t);
}

/** 点一下。ago：这一下是多少秒以前点的（安装包报的时刻折过来的，room.ts 夹过范围） */
function tandemTap(s: LifeState, c: Content, role: Role, ago: number): TandemOut {
  var out = tandemOut();
  var w = s.world;
  if (!w || !w.event || w.event.roles.indexOf(role) < 0 || !tandemIs(c, w.event)) { out.error = "现在没有要你搭手的事"; return out; }
  var pe = w.event;
  var t = tandemOf(pe);
  if (t.phase !== "count") return out; // 还没攥住就点的：不算
  var mine = t.taps[role];
  if (mine.length >= 3) return out;
  if (t.auto[role]) tandemTakeBack(pe, role); // 本人回来动手了
  var at = t.clock - lifeClamp(isFinite(ago) ? ago : 0, 0, TANDEM_MAX_AGO);
  at = Math.max(at, t.since); // 不能点在这一回开始以前
  if (mine.length && at - mine[mine.length - 1] < TANDEM_MIN_GAP) return out;
  mine.push(at);
  t.moved[role] = t.clock;
  if (!t.roundAt) t.roundAt = Math.max(at, 1e-3);
  out.beats.push({ role: role, tap: mine.length, round: t.round });
  tandemFollow(s, c, t, role);
  tandemJudge(s, c, pe, out);
  return out;
}

/** 两个座位都不是人在数：按默契掷一回（默契低四成半齐，到顶九成） */
function tandemDice(s: LifeState, c: Content, pe: PendingEvent): LogEntry {
  var t = tandemOf(pe);
  if (t.ends.qing === undefined || t.ends.mei === undefined || t.ends.qing === t.ends.mei) t.ends = { qing: 0, mei: 1 };
  var ok = lifeRand(s) < 0.45 + 0.45 * tandemShare(s, c);
  return tandemSettle(s, c, pe, ok);
}

/** 交给服务器跟着数。shadow：是不在场的那个人的影子（长卷上记「影子」） */
function tandemHandOver(pe: PendingEvent, role: Role, shadow: boolean) {
  var t = tandemOf(pe);
  t.auto[role] = true;
  if (shadow && pe.shadow.indexOf(role) < 0) pe.shadow.push(role);
}

/** 本人回来动手了：座位还给他，长卷上不记影子 */
function tandemTakeBack(pe: PendingEvent, role: Role) {
  var t = tandemOf(pe);
  delete t.auto[role];
  delete t.plan[role];
  if (t.lead === role) delete t.lead;
  pe.shadow = pe.shadow.filter(function (r) { return r !== role; });
}

/**
 * 要动手的事上来了一个 CHOOSE（world.ts 的 worldChoose）：这个座位不会数——电脑对门、不认识这套的旧安装包、
 * 没人在场时替人选的影子。交给服务器跟着数；两个座位都这样就掷一回
 */
function tandemChoose(s: LifeState, c: Content, role: Role, fromShadow: boolean): { error: string | null; entry: LogEntry | null } {
  var pe = s.world!.event!;
  tandemHandOver(pe, role, fromShadow);
  var t = pe.tandem!;
  if (t.auto.qing && t.auto.mei) return { error: null, entry: tandemDice(s, c, pe) };
  return { error: null, entry: null };
}

/**
 * 每一跳（world.ts 的 worldAdvance，有事件卡着的时候）：钟往前走；不在场的、半天不动的座位交给服务器；
 * 跟着数的那一位攥另一头、到点点它的那几下；起了头的一回数太久算没齐。
 */
function tandemAdvance(s: LifeState, c: Content, dtSec: number, online: { [R in Role]: boolean }, unhurried: Role | null | undefined, tick: WorldTick) {
  var w = s.world!;
  var pe = w.event;
  if (!pe || !tandemIs(c, pe)) return;
  var t = tandemOf(pe);
  var beats: TandemBeat[] = [];
  t.clock += Math.max(dtSec, 0);
  for (var i = 0; i < pe.roles.length; i++) {
    var r = pe.roles[i];
    if (t.auto[r]) continue;
    if (!online[r]) { tandemHandOver(pe, r, true); continue; }
    var owes = t.phase === "grip" ? t.ends[r] === undefined : t.taps[r].length < 3;
    if (owes && r !== unhurried && t.clock - t.moved[r] > TANDEM_PATIENCE) tandemHandOver(pe, r, true);
  }
  var settled: LogEntry | null = null;
  if (t.auto.qing && t.auto.mei) settled = tandemDice(s, c, pe);
  else if (t.phase === "grip") {
    for (var j = 0; j < pe.roles.length; j++) {
      var ar = pe.roles[j], hr = lifeOther(ar);
      if (!t.auto[ar] || t.ends[ar] !== undefined) continue;
      // 人攥了哪头，它过半秒攥另一头；人迟迟不攥，它先攥后头
      var he = t.ends[hr];
      if (he !== undefined && t.clock - t.moved[hr] >= 0.5) { t.ends[ar] = he === 0 ? 1 : 0; beats.push({ role: ar, grip: t.ends[ar] }); }
      else if (he === undefined && t.clock >= 4) { t.ends[ar] = 1; beats.push({ role: ar, grip: 1 }); }
    }
    tandemGripped(t, beats);
  } else {
    var out = tandemOut();
    for (var k = 0; k < pe.roles.length && !out.entry; k++) {
      var xr = pe.roles[k];
      if (!t.auto[xr]) continue;
      // 人一直不起头：它先数，数得很匀
      if (!t.roundAt && !(t.plan[xr] || []).length && t.taps[xr].length === 0 && t.clock - t.since >= TANDEM_AUTO_LEAD) {
        t.plan[xr] = [t.clock, t.clock + TANDEM_AUTO_BEAT, t.clock + TANDEM_AUTO_BEAT * 2];
        t.lead = xr;
      }
      var plan = t.plan[xr] || [];
      while (plan.length && plan[0] <= t.clock && t.taps[xr].length < 3) {
        var at = plan[0];
        plan = plan.slice(1);
        t.taps[xr].push(at);
        if (!t.roundAt) t.roundAt = Math.max(at, 1e-3);
        beats.push({ role: xr, tap: t.taps[xr].length, round: t.round });
      }
      t.plan[xr] = plan;
    }
    tandemJudge(s, c, pe, out);
    beats = beats.concat(out.beats);
    settled = out.entry;
  }
  if (beats.length) tick.beats = (tick.beats || []).concat(beats);
  if (settled) tick.entries.push(settled);
}

// ---------- 结算 ----------

/** 定下来：齐了两个人都记成选了 on，没齐都记成 off，走默契事件原来的结算（worldSettle → lifeResolveEvent → tandemResolve） */
function tandemSettle(s: LifeState, c: Content, pe: PendingEvent, ok: boolean): LogEntry {
  var id = ok ? "on" : "off";
  for (var i = 0; i < pe.roles.length; i++) pe.choices[pe.roles[i]] = id;
  return worldSettle(s, c, pe);
}

/**
 * lifeResolveEvent 里，mirror 事件先问这里：是要动手的事就在这儿结（返回 true），不走选项那一套的共鸣 / 错位。
 * 没有动手的状态（直接摆出来、两边都选了的）：都选 on 算齐了
 */
function tandemResolve(s: LifeState, c: Content, pe: PendingEvent, ev: LifeEvent, entry: LogEntry): boolean {
  var def = ev.tandem;
  if (!def) return false;
  var rules = tandemRules(c);
  var t = pe.tandem;
  var ok = pe.choices.qing === "on" && pe.choices.mei === "on";
  var round = t ? t.round : 1;
  var gap = t && t.hit !== undefined ? t.hit : null;
  var ends = { qing: t && t.ends.qing !== undefined ? t.ends.qing : 0, mei: t && t.ends.mei !== undefined ? t.ends.mei : 1 };
  if (ends.qing === ends.mei) ends = { qing: 0, mei: 1 };
  var auto: Role[] = [];
  for (var i = 0; i < ROLES.length; i++) if (t && t.auto[ROLES[i]]) auto.push(ROLES[i]);
  var front: Role = ends.qing === 0 ? "qing" : "mei";
  var names = { a: s.persons![front].name, b: s.persons![lifeOther(front)].name };
  var out = !ok ? "apart" : round > 1 ? "again" : gap !== null && gap <= rules.tight ? "tight" : "together";
  var lines: string[] = [];
  entry.resonance = ok;
  if (ok) {
    if (s.world) s.world.warm = true;
    lifeAddFlags(s.persons!.qing, ["p_tandem"]);
    lifeAddFlags(s.persons!.mei, ["p_tandem"]);
    var first = ev.resonance && ev.resonance.on;
    var res = out === "again" && def.again ? def.again : first;
    if (res) {
      lifeApplyBond(s, c, res.bond);
      lifeAddFlags(s.persons!.qing, res.flags);
      lifeAddFlags(s.persons!.mei, res.flags);
      entry.text = duetFill(res.text, names);
      if (res.memory) s.memories.push({ title: res.memory, eventId: ev.id, turn: s.turn, age: entry.age, vivid: 3 });
    }
    if (out === "tight") {
      if (rules.tightSync) lifeApplyBond(s, c, { sync: rules.tightSync });
      if (rules.lines.tight) lines.push(rules.lines.tight);
    }
    if (out === "again" && rules.lines.again) lines.push(duetFill(rules.lines.again, { n: TANDEM_NTH[round] || String(round) }));
  } else if (ev.dissonance) {
    lifeApplyBond(s, c, ev.dissonance.bond);
    lifeAddFlags(s.persons!.qing, ev.dissonance.flags);
    lifeAddFlags(s.persons!.mei, ev.dissonance.flags);
    entry.text = duetFill(ev.dissonance.text, names);
  }
  // 影子替着数的：卡上说一句（两个人都不在场的那种不说，没人看）
  if (pe.shadow.length === 1 && rules.lines.shadow) {
    lines.push(duetFill(rules.lines.shadow, { a: s.persons![lifeOther(pe.shadow[0])].name, b: s.persons![pe.shadow[0]].name }));
  }
  entry.duet = { outcome: ok ? "res" : "miss" };
  entry.tandem = { out: out, ends: ends, round: round, gap: gap, gaps: t ? t.gaps.slice() : [], auto: auto, lines: lines };
  return true;
}

/** 给客户端看的（WORLD 和快照里 event 的 tandem）：攥到哪一步、谁数了几下。不带钟上的时刻 */
function tandemView(c: Content, pe: PendingEvent | null): any {
  if (!pe || !tandemIs(c, pe)) return null;
  var t = tandemOf(pe);
  var rules = tandemRules(c);
  return {
    phase: t.phase,
    ends: { qing: t.ends.qing === undefined ? null : t.ends.qing, mei: t.ends.mei === undefined ? null : t.ends.mei },
    round: t.round,
    tries: rules.tries,
    taps: { qing: t.taps.qing.length, mei: t.taps.mei.length },
    gaps: t.gaps,
    auto: { qing: !!t.auto.qing, mei: !!t.auto.mei },
  };
}
