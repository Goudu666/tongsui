// 背后贴条（content/prank.yaml 的 back，设计说明见 docs/PRANK.md）。纯函数，不依赖 Nakama；收发、街坊那半句、电脑那一位在 room_prank.ts。
//
// 自己画一张，趁 TA 不留神贴上去。只有一条要紧的规矩：TA 那边什么都不许知道。
//   发给 TA 的快照里没有 LifeState.back（room_view.ts 摘掉），backView() 只说「我贴的那张」，贴的时候也不进长卷、不进 WORLD。
//   揭下来的那一刻才写进长卷，两边一起看见（prank.test 把发给 TA 的每个字节都翻一遍）。
//
// 一张纸怎么完：
//   felt   TA 自己摸着了（按住自己，摸摸后背）
//   noon   塞在饭盒盖底下的，中午就翻着
//   day    夜里脱衣服才看见
//   gone   老了垫在药盒底下的，隔几天才翻着，那会儿贴的人已经不在了
//   lost   TA 到最后也没看着：等这一世走完，记在长卷里
// 真人不在线的那几天，纸一直在背上，等 TA 回来那天夜里才揭。
//
// 贴过一回隔几岁才能再贴；叫人贴了的那一位，揭下来就能还一张（还的那张不再算账，不然没完）。
// 没贴过的人生一步不差：不吃 s.rng，不动属性、亲近，揭下来的那一刻两个人的心情各好一点。
// 记在 LifeState.back，可选字段，旧存档没有就是没贴过，不升存档版本。整条换掉，不就地改。

interface BackPlace { id: string; until: number; put: string; noon?: boolean; stay?: number; felt: string; day: string }
interface BackDraw { id: string; text: string; from: number; until: number; ink: string[] }
interface BackContent {
  from: number; gap: number; reach: number; points: number; mood: number;
  pal: { gap: number; chance: number };
  places: BackPlace[]; gone: string; lost: string; past: string; folks: string[]; draws: BackDraw[];
}

type BackHow = "felt" | "noon" | "day" | "gone" | "lost";

interface BackNote {
  ink: string[];
  /** 哪天、几岁、几点贴的 */
  turn: number;
  age: number;
  minute: number;
  place: string;
  /** 还的那一张 */
  rev?: boolean;
  /** 上一世画的那张，又贴出去了（again.ts） */
  past?: boolean;
  /** 带着它的真人不在线：不揭，等 TA 回来 */
  hold?: boolean;
}

interface BackState {
  /** 键是背着纸的那个人 */
  on?: { [R in Role]?: BackNote };
  /** 各自上一回使坏是几岁 */
  last?: { [R in Role]?: number };
  /** 谁手里有「还一张」 */
  free?: { [R in Role]?: boolean };
  /** 到最后也没看着的，键是没看着的那个人 */
  lost?: { [R in Role]?: BackNote };
}

/** 发给一个人看的。on 是我贴在 TA 身上、还没揭的那张；ready 是这会儿使不使得了坏（离得近不近客户端自己看） */
interface BackView { ready: boolean; free: boolean; place: string; put: string; reach: number; points: number; on: { ink: string[]; put: string } | null; draws: string[]; /** 上一世画的那张 */ past?: PastBack }

/** 长卷上的一条（kind "back"）：揭下来了 */
interface BackLogInfo { by: Role; who: Role; ink: string[]; place: string; put: string; how: BackHow; age: number; rev?: boolean; past?: boolean }

interface PrankContent { back: BackContent }
interface LifeState { back?: BackState }
interface LogEntry { back?: BackLogInfo }

function backOn(s: LifeState, who: Role): BackNote | null {
  return (s.back && s.back.on && s.back.on[who]) || null;
}

/** 换掉一格：别的照抄。v 是 null 就是拿走 */
function backSet(s: LifeState, key: "on" | "last" | "free" | "lost", who: Role, v: any): void {
  var old: any = s.back || {}, next: any = {};
  for (var k in old) next[k] = old[k];
  var cell: any = {};
  for (var r in old[key] || {}) if (r !== who) cell[r] = old[key][r];
  if (v !== null) cell[who] = v;
  next[key] = cell;
  s.back = next;
}

function backPlace(c: Content, age: number): BackPlace {
  var list = c.prank!.back.places;
  for (var i = 0; i < list.length; i++) if (age < list[i].until) return list[i];
  return list[list.length - 1];
}

function backPlaceOf(c: Content, id: string): BackPlace {
  var list = c.prank!.back.places;
  for (var i = 0; i < list.length; i++) if (list[i].id === id) return list[i];
  return list[0];
}

/** 收一张画：一笔一串字，头一个字母是谁画的，后面四个字一个点（和传纸条一个写法，duo_note.ts）。不成样子的笔扔掉，一共最多 points 个点 */
function backInk(raw: unknown, by: Role, points: number): string[] {
  var out: string[] = [], left = points;
  if (!Array.isArray(raw)) return out;
  for (var i = 0; i < raw.length && i < 80 && left > 0; i++) {
    if (typeof raw[i] !== "string") continue;
    var t = (raw[i] as string).slice(1, 1 + left * 4), pts = "";
    for (var j = 0; j + 4 <= t.length; j += 4) {
      var q = t.substr(j, 4);
      if (/^[0-9a-z]{4}$/.test(q)) pts += noteNum(parseInt(q.substr(0, 2), 36), NOTE_W) + noteNum(parseInt(q.substr(2, 2), 36), NOTE_H);
    }
    if (!pts) continue;
    left -= pts.length / 4;
    out.push((by === "qing" ? "q" : "m") + pts);
  }
  return out;
}

/** 使不使得了坏，先不管站得近不近。使得了返回 null */
function backSoft(s: LifeState, c: Content, giver: Role, gap?: number): string | null {
  if (!c.prank || s.phase !== "life" || !s.persons || !s.world) return "这会儿使不了坏";
  var B = c.prank.back, who = lifeOther(giver), age = lifeAgeAt(s.turn);
  if (!s.persons[giver].alive || !s.persons[who].alive) return "身边没有人";
  if (age < B.from) return "再大一点";
  if (!lifeHasFlag(s.persons.qing, "p_known")) return "还不认识呢";
  if (knockShut(s)) return "正闹着别扭呢";
  if (backOn(s, who)) return "TA 身上那张还没揭呢";
  var last = s.back && s.back.last && s.back.last[giver];
  if (!(s.back && s.back.free && s.back.free[giver]) && last !== undefined && age - last < (gap || B.gap)) return "刚使过坏，TA 正提防着";
  return null;
}

/** 这一下贴不贴得上 */
function backRefuse(s: LifeState, c: Content, giver: Role, gap?: number): string | null {
  var soft = backSoft(s, c, giver, gap);
  if (soft) return soft;
  var w = s.world!, a = w.actors[giver], b = w.actors[lifeOther(giver)];
  if (w.event) return "这会儿腾不出手";
  if (!a || !b || a.asleep || b.asleep) return "睡下了，明天再说";
  if (a.y !== b.y || Math.abs(a.x - b.x) > c.prank!.back.reach) return "够不着，走近一点";
  return null;
}

/** 贴上去。贴的是什么只有自己知道，长卷上一个字也不记 */
function backStick(s: LifeState, c: Content, giver: Role, raw: unknown): string | null {
  var err = backRefuse(s, c, giver);
  if (err) return err;
  var ink = backInk(raw, giver, c.prank!.back.points);
  if (!ink.length) return "纸上还什么都没有";
  var age = lifeAgeAt(s.turn), who = lifeOther(giver);
  var note: BackNote = { ink: ink, turn: s.turn, age: age, minute: Math.floor(s.world!.minute), place: backPlace(c, age).id };
  var old = againBack(s, giver);
  if (old && old.ink.join() === ink.join()) note.past = true;
  if (s.back && s.back.free && s.back.free[giver]) { note.rev = true; backSet(s, "free", giver, null); }
  else backSet(s, "last", giver, age);
  backSet(s, "on", who, note);
  return null;
}

function backFill(s: LifeState, text: string, who: Role, put: string): string {
  var name = function (t: string, tag: string, nm: string) { return t.split(tag).map(function (x, i, all) { return x + (i < all.length - 1 ? (/^[\u4e00-\u9fff]/.test(all[i + 1]) ? nameThen(nm) : nm) : ""); }).join(""); };
  return name(name(text, "{w}", s.persons![who].name), "{g}", s.persons![lifeOther(who)].name).split("{put}").join(put);
}

/** 揭下来：写进长卷，两边一起看见。返回那一条 */
function backOff(s: LifeState, c: Content, who: Role, how: BackHow): LogEntry | null {
  var x = how === "lost" ? (s.back && s.back.lost && s.back.lost[who]) || null : backOn(s, who);
  if (!x) return null;
  var B = c.prank!.back, by = lifeOther(who), pl = backPlaceOf(c, x.place);
  backSet(s, how === "lost" ? "lost" : "on", who, null);
  var e = lifeEntry(s, "back", backFill(s, how === "lost" ? B.lost : how === "gone" ? B.gone : how === "day" ? pl.day : pl.felt, who, pl.put) + (x.past ? B.past : ""));
  e.back = { by: by, who: who, ink: x.ink, place: pl.id, put: pl.put, how: how, age: x.age };
  if (x.rev) e.back.rev = true;
  if (x.past) e.back.past = true;
  s.log.push(e);
  if (how === "lost") return e;
  for (var i = 0; i < ROLES.length; i++) if (s.persons![ROLES[i]].alive) lifeApplySelf(s.persons![ROLES[i]], { mood: B.mood });
  if (!x.rev && s.persons![by].alive) backSet(s, "free", who, true);
  return e;
}

/** 摸摸后背 */
function backFeel(s: LifeState, c: Content, who: Role): LogEntry | null {
  return s.phase === "life" && s.persons && s.persons[who].alive && !(s.world && s.world.event) ? backOff(s, c, who, "felt") : null;
}

/** 到了中午，饭盒盖底下的那张自己就翻着了 */
function backNoon(s: LifeState, c: Content): LogEntry[] {
  var out: LogEntry[] = [], w = s.world;
  if (!s.back || !c.prank || !w || w.event || w.minute < 720) return out;
  for (var i = 0; i < ROLES.length; i++) {
    var x = backOn(s, ROLES[i]);
    if (!x || x.hold || !backPlaceOf(c, x.place).noon || (x.turn === s.turn && x.minute >= 690)) continue;
    var e = backOff(s, c, ROLES[i], "noon");
    if (e) out.push(e);
  }
  return out;
}

/** 夜里（sim.ts 的 lifeEndDay，还没翻篇的时候）：脱了衣服，看见了 */
function backNight(s: LifeState, c: Content, out: LogEntry[]): void {
  if (!s.back || !c.prank) return;
  for (var i = 0; i < ROLES.length; i++) {
    var who = ROLES[i], x = backOn(s, who);
    if (!x) continue;
    if (!s.persons![who].alive) { backSet(s, "lost", who, x); backSet(s, "on", who, null); continue; }
    if (x.hold || s.turn - x.turn < (backPlaceOf(c, x.place).stay || 0)) continue;
    var e = backOff(s, c, who, s.persons![lifeOther(who)].alive ? "day" : "gone");
    if (e) out.push(e);
  }
}

/** 两个人都走完了：到最后也没看着的那张，收进长卷（赶在「结局」那一条前头） */
function backLast(s: LifeState, c: Content, out: LogEntry[]): void {
  if (!s.back || !c.prank) return;
  for (var i = 0; i < ROLES.length; i++) {
    var x = backOn(s, ROLES[i]);
    if (x) { backSet(s, "lost", ROLES[i], x); backSet(s, "on", ROLES[i], null); }
    var e = backOff(s, c, ROLES[i], "lost");
    if (e) out.push(e);
  }
}

/** 带着纸的真人在不在线：不在就先不揭 */
function backHold(s: LifeState, who: Role, away: boolean): void {
  var x = backOn(s, who);
  if (!x || !!x.hold === away) return;
  var y: any = {};
  for (var k in x) if (k !== "hold") y[k] = (x as any)[k];
  if (away) y.hold = true;
  backSet(s, "on", who, y);
}

function backView(s: LifeState, c: Content, role: Role): BackView | null {
  if (!c.prank || s.phase !== "life" || !s.persons) return null;
  var B = c.prank.back, age = lifeAgeAt(s.turn), pl = backPlace(c, age), mine = backOn(s, lifeOther(role)), old = againBack(s, role);
  var out: BackView = {
    ready: !backSoft(s, c, role), free: !!(s.back && s.back.free && s.back.free[role]), place: pl.id, put: pl.put, reach: B.reach, points: B.points,
    on: mine ? { ink: mine.ink, put: backPlaceOf(c, mine.place).put } : null,
    draws: B.draws.filter(function (d) { return age >= d.from && age < d.until; }).map(function (d) { return d.id; }),
  };
  if (old) out.past = old;
  return out;
}

/** 内容修复（save.ts）：贴的地方没了，当没贴过 */
function backRepair(s: LifeState, c: Content, notes: string[]): void {
  if (!s.back || !c.prank) return;
  (["on", "lost"] as ("on" | "lost")[]).forEach(function (key) {
    ROLES.forEach(function (r) {
      var x = s.back![key] && s.back![key]![r];
      if (!x || c.prank!.back.places.some(function (p) { return p.id === x!.place; })) return;
      notes.push("back." + key + "." + r + " 贴的地方已不存在，揭掉");
      backSet(s, key, r, null);
    });
  });
}
