// 留一天（设计说明见 docs/KEEP.md）。纯函数，不依赖 Nakama；什么时候告诉谁、电脑那一位怎么挑在 room_keep.ts。
//
// 一章过完，把这一章里两个人都在场的日子挑出几天摆出来，两个人各自留一天。
//   留的是同一天   当场揭晓，两个人近一点。
//   不是同一天     只说「不是同一天」，不说 TA 留的是哪天。想知道，自己去问 TA；不然就等这辈子走完，两排摆在一起看。
// 走的时候没到章末的那一章，在结局上补挑。
//
// 摆出来的是三件两个人的事，加一个什么事也没有的日子（一起踢球、一起走回家）。留哪样由人，没有哪天更划算。
// 影子和机器人从不挑（只能走 OP.KEEP），没挑过的人生一步不差：不吃 s.rng，不动属性、钱、关口的线、寿命。
// 记在 LifeState.keep。可选字段，不升存档版本。日子的名字和那句话抄一份存着，不记内容的 id，内容改了也不用修。

/** 摆出来的一天。plain：没什么事的那天 */
interface KeepDay { turn: number; age: number; title: string; text: string; plain?: boolean }

/** 一章：摆了哪几天，各人留了哪天（turn） */
interface KeepChapter { ch: number; days: KeepDay[]; qing?: number; mei?: number }

interface LifeState { keep?: KeepChapter[] }

/** 发给安装包的：mine 我留的；ta 对门留没留；same 都留了以后是不是同一天；theirs 对门留的哪天，走完了才有 */
interface KeepView { ch: number; days: KeepDay[]; mine: number | null; ta: boolean; same: boolean | null; theirs: number | null }

/** 一章摆几件事；凑不出两天就不问 */
var KEEP_EVENTS = 3;
var KEEP_LEAST = 2;
/** 留的是同一天 */
var KEEP_CLOSE = 2;
var KEEP_SYNC = 2;

/** 这个岁数在第几章（story.yaml 的 ages，从 1 数）；没有是 0 */
function keepChapterAt(c: Content, age: number): number {
  var chs = c.story ? c.story.chapters : [];
  for (var i = 0; i < chs.length; i++) if (age >= chs[i].ages[0] && age <= chs[i].ages[1]) return i + 1;
  return 0;
}

/** 一件两个人的事有多值得摆：留下过回忆的、想到一块儿去的在前头，关口垫后（关口长卷上已经有大站了） */
function keepWorth(s: LifeState, e: LogEntry): number {
  var id = e.events.qing, remembered = false;
  for (var i = 0; i < s.memories.length; i++) if (s.memories[i].turn === e.turn && s.memories[i].eventId === id) remembered = true;
  return (remembered ? 4 : 0) + (e.resonance ? 2 : 0) + (e.kind === "mirror" ? 1 : 0);
}

/** 一路上学、一路上班那句：天天都有，不算哪一天。旧存档里没记是哪件事（act），认这一句 */
function keepCommute(c: Content): string {
  for (var i = 0; i < c.map.actions.length; i++) if (c.map.actions[i].id === "duty") return (c.map.actions[i].together || { text: "" }).text || "";
  return "";
}

/** 这一章摆哪几天。同一天只摆一回 */
function keepDays(s: LifeState, c: Content, ch: number): KeepDay[] {
  var events: { e: LogEntry; w: number }[] = [], plain: LogEntry[] = [], times: { [text: string]: number } = {}, commute = keepCommute(c);
  for (var i = 0; i < s.log.length; i++) {
    var e = s.log[i];
    if (!e.text || keepChapterAt(c, e.age) !== ch) continue;
    if (e.kind === "together") { if (e.act === "duty" || e.text === commute) continue; plain.push(e); times[e.text] = (times[e.text] || 0) + 1; }
    else if ((e.kind === "mirror" || e.kind === "milestone") && e.events.qing && e.events.qing === e.events.mei) events.push({ e: e, w: keepWorth(s, e) });
  }
  // 一样重的，先发生的在前（Array.sort 在 goja 里不保证稳定，自己比到底）
  events.sort(function (a, b) { return b.w - a.w || a.e.turn - b.e.turn || (a.e.minute || 0) - (b.e.minute || 0); });
  var out: KeepDay[] = [], used: { [turn: string]: boolean } = {};
  for (var j = 0; j < events.length && out.length < KEEP_EVENTS; j++) {
    var ev = events[j].e;
    if (used[ev.turn]) continue;
    used[ev.turn] = true;
    out.push({ turn: ev.turn, age: ev.age, title: lifeFindEvent(c, ev.events.qing!).title, text: ev.text });
  }
  // 没什么事的那天：这一章里做得最少的那件事
  var pick: LogEntry | null = null;
  for (var k = 0; k < plain.length; k++) {
    if (used[plain[k].turn]) continue;
    if (!pick || times[plain[k].text] < times[pick.text]) pick = plain[k];
  }
  if (pick) out.push({ turn: pick.turn, age: pick.age, title: "没什么事的一天", text: pick.text, plain: true });
  return out.sort(function (a, b) { return a.turn - b.turn; });
}

/** 这一章收尾：摆出来等人挑。摆过的不再摆 */
function keepClose(s: LifeState, c: Content, ch: number): void {
  var all = s.keep || [];
  if (!ch) return;
  for (var i = 0; i < all.length; i++) if (all[i].ch === ch) return;
  var days = keepDays(s, c, ch);
  if (days.length >= KEEP_LEAST) s.keep = all.concat([{ ch: ch, days: days }]);
}

/** 新的一天（岁数已经翻过来了）：跨进新的一章，上一章收尾；这辈子走完了，最后这一章也收尾 */
function keepSync(s: LifeState, c: Content, wasAge: number): void {
  var was = keepChapterAt(c, wasAge);
  if (s.phase === "ended" || keepChapterAt(c, lifeAgeAt(s.turn)) !== was) keepClose(s, c, was);
}

/** 这会儿 role 还能不能挑：活着的随时补得上；走了的等结局上再挑 */
function keepCan(s: LifeState, role: Role): boolean {
  return s.phase === "ended" || s.phase === "life" && !!s.persons && s.persons[role].alive;
}

/** 留一天。留下就不改了 */
function keepPick(s: LifeState, c: Content, role: Role, ch: number, turn: number): { error?: string; same?: boolean } {
  if (!keepCan(s, role)) return { error: "这会儿没有日子可留" };
  var all = s.keep || [], next: KeepChapter[] = [], hit: KeepChapter | null = null;
  for (var i = 0; i < all.length; i++) {
    var k = all[i];
    if (k.ch !== ch || k[role] !== undefined || !k.days.some(function (d) { return d.turn === turn; })) { next.push(k); continue; }
    hit = { ch: k.ch, days: k.days };
    if (k.qing !== undefined) hit.qing = k.qing;
    if (k.mei !== undefined) hit.mei = k.mei;
    hit[role] = turn;
    next.push(hit);
  }
  if (!hit) return { error: "这一天留不了" };
  s.keep = next;
  if (hit.qing === undefined || hit.mei === undefined) return {};
  var same = hit.qing === hit.mei;
  if (same && s.phase === "life") lifeApplyBond(s, c, { close: KEEP_CLOSE, sync: KEEP_SYNC });
  return { same: same };
}

/** 给 role 看的。TA 留的是哪天，走完了、而且自己也留过了，才给 */
function keepView(s: LifeState, role: Role): KeepView[] {
  var other = lifeOther(role);
  return (s.keep || []).map(function (k): KeepView {
    var mine = k[role], ta = k[other];
    var both = mine !== undefined && ta !== undefined;
    return {
      ch: k.ch, days: k.days, mine: mine === undefined ? null : mine, ta: ta !== undefined,
      same: both ? mine === ta : null,
      theirs: ta !== undefined && (mine === ta || s.phase === "ended" && mine !== undefined) ? ta : null,
    };
  });
}

/** 电脑那一位还没挑的头一章；没有是 0 */
function keepOwed(s: LifeState, role: Role): number {
  if (!keepCan(s, role)) return 0;
  var all = s.keep || [];
  for (var i = 0; i < all.length; i++) if (all[i][role] === undefined) return all[i].ch;
  return 0;
}

/** 0 到 1 的偏好，同一个种子是同一个数 */
function keepLean(seed: number, role: Role, id: string): number {
  return wishOrder(seed, role, id + "_keep") / 1000003;
}

/**
 * 电脑那一位留哪天：不看你留了哪天。按 TA 这辈子的性子（同一个种子是同一个答案）：
 * 有的人念旧，爱留头一回的；有的人就爱没什么事的那天；多半留两个人想到一块儿去的那件
 */
function keepTaste(s: LifeState, role: Role, ch: number): number | null {
  var all = s.keep || [], best: number | null = null, top = -Infinity;
  for (var i = 0; i < all.length; i++) {
    if (all[i].ch !== ch) continue;
    var days = all[i].days, quiet = keepLean(s.seed, role, "quiet") < 0.3, first = keepLean(s.seed, role, "first") < 0.3;
    for (var j = 0; j < days.length; j++) {
      var d = days[j], w = keepLean(s.seed + ch, role, d.turn + "day");
      for (var m = 0; m < s.memories.length; m++) if (s.memories[m].turn === d.turn && !d.plain) { w += 0.5; break; }
      if (d.plain) w += quiet ? 1 : -0.3;
      if (first && j === 0) w += 0.6;
      if (w > top) { top = w; best = d.turn; }
    }
  }
  return best;
}
