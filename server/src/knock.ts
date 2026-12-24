// 敲三下（设计说明见 docs/KNOCK.md）。纯函数，不依赖 Nakama；收发和电脑那一位怎么应在 room_knock.ts。
//
// 主线从三岁到七十岁一直写着「敲了三下」，可玩的人从没真敲过。这里把它交到手上：
//   产房    投胎之前，两张小床挨着。谁先来谁先敲，后来的人听见的就是那几下（ward）。
//   暗号    三岁头一回碰上以后，一个人起个节奏（lead），另一个照着敲回去。对上了，这段节奏就是两个人的暗号（code）。
//   平时    随时能敲，TA 的手机照着那个节奏响、照着那个节奏震。一天里头一回有敲有应，两个人心里一暖；分在两地的，淡得慢一半。
//   最后    先走的那个人还能敲一回，就一回（last），什么时候敲由 TA 自己定。
//   下一世  隔壁小床敲的，是上一世那段（PastLife.knock）。
//
// 只认三下：主线上二十来处都写「三下」。三下之间是两段空，快慢由人，换一家人就换一段。
// 一下几时落由安装包量（毫秒，从头一下起算），服务器只记两段空，不拿每秒十跳的房间钟去量。
//
// 影子和机器人从不敲（只能走 OP.KNOCK），没敲过的人生一步不差：不吃 s.rng，不动属性、钱、关口的线、寿命。
// 记在 LifeState.knock。可选字段，旧存档没有就是没敲过，不升存档版本。局面里的对象不就地加键：每回整条换掉。

/** 三下之间的两段空（毫秒） */
type KnockGaps = [number, number];

interface KnockCode { by: Role; gaps: KnockGaps; turn: number; age: number }

interface KnockState {
  /** 产房里各人敲的那几下 */
  ward?: { [R in Role]?: KnockGaps };
  /** 该定暗号了：头一回碰上那天打上。way 是隔着什么敲（door：门板，board：早点铺的门板） */
  ask?: { turn: number; way: "door" | "board"; event: string };
  /** 定暗号：谁起的头、什么节奏。miss 是另一个学了几回没学像 */
  lead?: { role: Role; gaps: KnockGaps; miss: number };
  /** 两个人的暗号 */
  code?: KnockCode;
  /** 各人敲过几回、有敲有应几回 */
  count: { [R in Role]: number };
  both: number;
  /** 哪一天有敲有应过（一天只暖一回） */
  day?: number;
  /** 只剩一个人以后头一回敲是哪一天 */
  alone?: number;
  /** 最后一个傍晚那天夜里敲过：哪一天。谁敲过，谁身上有 KNOCK_LAST_FLAG，隔天早上的话照着说，再过一天就摘掉 */
  eve?: number;
  /** 先走的那个人敲的最后一回 */
  last?: { by: Role; gaps: KnockGaps; turn: number };
}

/** 长卷上的一条：code 定下暗号；last 走了的人敲的那一回 */
interface KnockLogInfo { what: "code" | "last"; by: Role; gaps: KnockGaps }

/** 敲完一回，告诉两边的（OP.KNOCK 的 done） */
interface KnockOut {
  /** 这一回算什么：ward 产房 / lead 起了头 / miss 没学像 / code 定下了 / hi 平时敲 / alone 没人应得了 / last 最后一回 */
  what: "ward" | "lead" | "miss" | "code" | "hi" | "alone" | "last";
  gaps: KnockGaps;
  /** 应的是对门刚敲的那一回 */
  answer?: boolean;
  /** 敲的就是暗号 */
  same?: boolean;
  /** 和上一世那段一样 */
  again?: boolean;
  /** 吵翻了还没和好：那边听得见，暖不回来 */
  shut?: boolean;
  entry?: LogEntry;
}

interface LifeState { knock?: KnockState }
interface LogEntry { knock?: KnockLogInfo }
interface PastLife { knock?: KnockGaps }

/** 两下之间最短、最长（毫秒）。再短是手抖，再长就不是一回了 */
var KNOCK_GAP = [90, 1600];
/** 学得像不像：两段空的比例差多少以内、整段的快慢差几成以内 */
var KNOCK_RATIO = 0.13;
var KNOCK_TEMPO = 0.45;
/** 学几回还不像就算数：是两个孩子在敲桌子，不是考试 */
var KNOCK_TRIES = 3;
/** 一天里头一回有敲有应：心情；分在两地的亲近少淡这么多成 */
var KNOCK_MOOD = 3;
var KNOCK_KEEP = 0.5;
/** 最后一个傍晚那天夜里敲过的人（content/drama.yaml 第二天早上的话认它） */
var KNOCK_LAST_FLAG = "rx_kn_last";

function knockOf(s: LifeState): KnockState {
  return s.knock || { count: { qing: 0, mei: 0 }, both: 0 };
}

/** 整条换掉（宿主对象上不加键） */
function knockSet(s: LifeState, patch: Partial<KnockState>): KnockState {
  var out: any = {}, old: any = knockOf(s);
  for (var k in old) out[k] = old[k];
  for (var p in patch) {
    if ((patch as any)[p] === undefined) delete out[p];
    else out[p] = (patch as any)[p];
  }
  s.knock = out as KnockState;
  return s.knock;
}

/** 安装包报上来的两段空：不是数、太短、太长都不认 */
function knockGaps(a: unknown, b: unknown): KnockGaps | null {
  var list = [a, b];
  for (var i = 0; i < 2; i++) {
    var v = list[i];
    if (typeof v !== "number" || !isFinite(v) || v < KNOCK_GAP[0] || v > KNOCK_GAP[1]) return null;
  }
  return [Math.round(a as number), Math.round(b as number)];
}

/** 两段节奏像不像：先看哪段长哪段短，再看整段的快慢 */
function knockSame(a: KnockGaps, b: KnockGaps): boolean {
  var ta = a[0] + a[1], tb = b[0] + b[1];
  if (Math.abs(a[0] / ta - b[0] / tb) > KNOCK_RATIO) return false;
  return Math.abs(ta - tb) / Math.max(ta, tb) <= KNOCK_TEMPO;
}

/** 这会儿这个人敲不敲得了 */
function knockCan(s: LifeState, role: Role): boolean {
  if (s.phase === "roll") return true;
  if (s.phase !== "life" || !s.persons) return false;
  if (s.persons[role].alive) return true;
  // 走了的那个人：对门还在，而且那一回还没用掉
  return s.persons[lifeOther(role)].alive && !knockOf(s).last;
}

/** 这一件是不是头一回碰上，而且两个人在产房里都敲过 */
function knockAgain(s: LifeState, ev: LifeEvent): boolean {
  var ward = knockOf(s).ward, st = ev as StoryEvent;
  return !!ward && !!ward.qing && !!ward.mei && st.chapter === 1 && st.beat === 1;
}

/** 上一世那段暗号；头一世、上一世没定过就没有 */
function knockPast(s: LifeState): KnockGaps | undefined {
  var past = s.legacy ? s.legacy.past : [];
  return past.length ? past[past.length - 1].knock : undefined;
}

/** 主线头一件（两个人头一回碰上）结了：从今天起能定暗号了。sim.ts 的 lifeResolveEvent 调 */
function knockMeet(s: LifeState, ev: LifeEvent) {
  var st = ev as StoryEvent;
  if (st.chapter !== 1 || st.beat !== 1 || knockOf(s).code) return;
  knockSet(s, { ask: { turn: s.turn, way: birthNextDoor(s) ? "door" : "board", event: ev.id } });
}

/**
 * 一个人敲完了三下。answering：对门刚敲过，这一回是在应 TA（room_knock.ts 数着秒）。
 * 敲不了就返回 null
 */
function knockPhrase(s: LifeState, c: Content, role: Role, gaps: KnockGaps, answering: boolean): KnockOut | null {
  if (!knockCan(s, role)) return null;
  var k = knockOf(s), other = lifeOther(role);
  if (s.phase === "roll") {
    var ward: { [R in Role]?: KnockGaps } = {};
    if (k.ward && k.ward[other]) ward[other] = k.ward[other];
    ward[role] = gaps;
    knockSet(s, { ward: ward });
    var before = knockPast(s);
    return { what: "ward", gaps: gaps, answer: answering, again: !!before && knockSame(before, gaps) };
  }
  var persons = s.persons!;
  if (!persons[role].alive) return knockLast(s, role, gaps);

  var count: { [R in Role]: number } = { qing: k.count.qing, mei: k.count.mei };
  count[role] += 1;
  knockSet(s, { count: count });
  if (!persons[other].alive) {
    if (k.alone === undefined) knockSet(s, { alone: s.turn });
    return { what: "alone", gaps: gaps, same: !!k.code && knockSame(gaps, k.code.gaps) };
  }
  if (!k.code) return knockLearn(s, c, role, gaps);

  if (knockEvening(s)) {
    lifeAddFlags(persons[role], [KNOCK_LAST_FLAG]);
    knockSet(s, { eve: s.turn });
  }
  if (knockShut(s)) return { what: "hi", gaps: gaps, answer: answering, same: knockSame(gaps, k.code.gaps), shut: true };
  if (answering) {
    knockSet(s, { both: k.both + 1 });
    if (k.day !== s.turn) {
      knockSet(s, { day: s.turn });
      for (var i = 0; i < ROLES.length; i++) lifeApplySelf(persons[ROLES[i]], { mood: KNOCK_MOOD });
    }
  }
  return { what: "hi", gaps: gaps, answer: answering, same: knockSame(gaps, k.code.gaps) };
}

/** 吵翻了，还没和好（p_estranged 打在谁身上都算，和好了打 p_reunited） */
function knockShut(s: LifeState): boolean {
  var q = s.persons!.qing.flags, m = s.persons!.mei.flags;
  return (q.indexOf("p_estranged") >= 0 || m.indexOf("p_estranged") >= 0) && q.indexOf("p_reunited") < 0 && m.indexOf("p_reunited") < 0;
}

/** 今天傍晚是不是那一件（last.ts 排的 ls_evening*），而且已经过完了 */
function knockEvening(s: LifeState): boolean {
  for (var i = s.log.length - 1; i >= 0 && s.log[i].turn === s.turn; i--) {
    var ids = s.log[i].events;
    if (ids && ids.qing && ids.qing.indexOf("ls_evening") === 0) return true;
  }
  return false;
}

/** 日子翻过一天（sim.ts 的 lifeEndDay，turn 加过了）：昨天夜里的留着给今天早上说，再早的摘掉 */
function knockDawn(s: LifeState) {
  var k = s.knock;
  if (!k || k.eve === undefined || k.eve >= s.turn - 1) return;
  for (var i = 0; i < ROLES.length; i++) lifeDropFlags(s.persons![ROLES[i]], [KNOCK_LAST_FLAG]);
  knockSet(s, { eve: undefined });
}

/** 还没有暗号：头一个敲的人起头，另一个照着敲回去。自己又敲一遍就是换个节奏 */
function knockLearn(s: LifeState, c: Content, role: Role, gaps: KnockGaps): KnockOut {
  var lead = knockOf(s).lead;
  if (!lead || lead.role === role) {
    knockSet(s, { lead: { role: role, gaps: gaps, miss: 0 } });
    return { what: "lead", gaps: gaps };
  }
  var like = knockSame(gaps, lead.gaps);
  if (!like && lead.miss + 1 < KNOCK_TRIES) {
    knockSet(s, { lead: { role: lead.role, gaps: lead.gaps, miss: lead.miss + 1 } });
    return { what: "miss", gaps: gaps };
  }
  var entry = lifeEntry(s, "knock", like ? "敲过去三下，敲回来三下，一模一样。这是你们俩的暗号，没跟第三个人说过。" : "敲过去三下，敲回来三下，不大一样。那也算数，往后就这么敲。");
  entry.knock = { what: "code", by: lead.role, gaps: lead.gaps };
  var ask = knockOf(s).ask;
  knockSet(s, { code: { by: lead.role, gaps: lead.gaps, turn: s.turn, age: entry.age }, lead: undefined, ask: undefined });
  lifeAddFlags(s.persons!.qing, ["p_code"]);
  lifeAddFlags(s.persons!.mei, ["p_code"]);
  lifeApplyBond(s, c, { sync: 2, close: 2 });
  s.memories.push({ title: "三下暗号", eventId: ask ? ask.event : "s1_door", turn: s.turn, age: entry.age, vivid: 3 });
  s.log.push(entry);
  var past = knockPast(s);
  return { what: "code", gaps: gaps, answer: true, same: like, again: !!past && knockSame(past, lead.gaps), entry: entry };
}

/** 走了的那个人敲的最后一回 */
function knockLast(s: LifeState, role: Role, gaps: KnockGaps): KnockOut {
  var code = knockOf(s).code;
  knockSet(s, { last: { by: role, gaps: gaps, turn: s.turn } });
  var other = s.persons![lifeOther(role)];
  lifeApplySelf(other, { mood: 12 });
  var entry = lifeEntry(s, "knock", "边上没有别人。哪儿响了三下。");
  entry.knock = { what: "last", by: role, gaps: gaps };
  s.log.push(entry);
  return { what: "last", gaps: gaps, same: !!code && knockSame(gaps, code.gaps), entry: entry };
}

/** 今天有敲有应过：分在两地、没碰上面的那天，亲近少淡一半（growth.ts 的 growthDayEnd） */
function knockDrift(s: LifeState, drift: number): number {
  return s.knock && s.knock.day === s.turn ? drift * KNOCK_KEEP : drift;
}

/** WORLD 里带的那一栏：安装包照着它决定要不要摆「定暗号」、按钮亮不亮 */
function knockView(s: LifeState): any {
  var k = knockOf(s);
  return {
    ask: k.ask && !k.code ? k.ask.way : null,
    lead: k.lead ? { role: k.lead.role, gaps: k.lead.gaps } : null,
    code: k.code ? { by: k.code.by, gaps: k.code.gaps } : null,
    last: k.last ? k.last.by : null,
  };
}
