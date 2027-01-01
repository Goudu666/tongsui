// 停下来过的日子（docs/PURSUITS.md）：岁数停在这儿，点一样就一直做下去。纯函数，不依赖 Nakama。
//
// 主线那一天原样冻着：谁站在哪儿、饱饿精力，都收在 LifeState.free.keep 里；「接着往前过」的时候原样放回去，日子从停下来的那一刻接着走。
// 所以这里怎么过，都不翻日子、不长岁数、不抽主线的随机数（掷骰子用 freeRand）。带得走的只有练出来的：熟练度、能力值、作品、亲近、挣的钱，心情往高了算。
//
// 这儿有自己的钟（free.min，06:30 到 22:00），一轮一个钟头。人的动静一共几样（FreeDoing.st）：
//   go 走过去 → do 做着 → eat 饿了去吃 / rest 累了歇会儿 → do …… 天黑了都睡（free.night 数着秒），第二天早上接着 go

interface FreeErrand { to: [number, number]; sec: number; act: string; word?: string; /** 到了，正做着 */ on?: boolean }
interface FreeDoing {
  id: string; way: string;
  st: "go" | "do" | "eat" | "rest" | "hear";
  /** 不是自己在做，是坐在 TA 旁边听 TA 弹（做法里写了 near 的）。back 是听之前在做什么，听完回去 */
  hear?: boolean; back?: { id: string; way: string; self?: boolean; mix?: string[] };
  /** 去哪个点位、站哪儿。sp 是 null：就地做 */
  sp: string | null; to: [number, number];
  /** 这一轮（或者这顿饭、这一歇）过了几分钟；这一坐做了几轮 */
  m: number; n: number;
  /** 去吃饭、歇会儿之前，这一轮过了几分钟：回来接着 */
  held?: number;
  /** 灵感还管几轮 */
  spark: number;
  /** 自己挑的（电脑陪着的、照着心思过的），不是人点的：第二天可能换一样 */
  self?: boolean;
  /** 刚过的那一轮：k 是第几回，变了才是新的 */
  k: number; last?: PursuitTurn;
  /** 离开手上的活去办件小事（给 TA 端碗面、下楼拿个快递）：走到 to，做 act 那件行动 sec 秒，再回来接着这一轮 */
  err?: FreeErrand;
  /** 上回头上冒的那句 */
  /** 近来头上冒过的话，第几轮说的 */
  heard?: { [line: string]: number };
  /** 答了问话得的熟练度，跟下一轮一起涨 */
  gift?: number;
}

interface FreeState {
  day: number; min: number; night: number; rng: number;
  keep: { [R in Role]: { actor: Actor | null; needs: Needs } };
  who: { [R in Role]?: FreeDoing };
  /** 人点了停：这一阵别替他挑 */
  off: { [R in Role]?: boolean };
  /** 停手的由头（口子说的 stop，或者 TA 走开了） */
  why?: { [R in Role]?: string };
  /** 有一个想往前走：过到第几天就走；more 是对方要过几回「再三天」 */
  ask?: { by: Role; due: number; more: number };
  visit?: { n: number; text: string; role?: Role };
  nextVisit: number;
  /** 头上刚冒过一句：谁说的，还安静几秒 */
  hush?: { by: Role; left: number };
  /** 近来来过的，先不再来 */
  visited?: string[];
  /** 这一阵各自做了几轮、做成了几样，收场那一句用 */
  sum: { [R in Role]: { [id: string]: { n: number; made: number; lv0: number } } };
}

interface LifeState { free?: FreeState }

var FREE_DAWN = 390;
var FREE_DUSK = 1320;
/** 一夜在现实里几秒 */
var FREE_NIGHT = 4;
/** 想往前走的，最多等几天；待着的那个最多要几回 */
var FREE_STAY = 3;
var FREE_MORE = 2;
var FREE_ENTER = 420;
/** 坐在旁边听的离多远：再近，琴头就挡着脸了 */
var FREE_BESIDE = 130;

function freeRand(s: LifeState): number {
  return s.free ? lifeRand(s.free) : 0.5;
}

function freeAlive(s: LifeState, role: Role): boolean {
  return !!s.persons && s.persons[role].alive && !!s.world && !!s.world.actors[role];
}

/** 这会儿停不停得下来。停不了返回原因 */
function freeCant(s: LifeState, c: Content, role: Role): string | null {
  if (!c.pursuits || s.phase !== "life" || !s.world || !s.persons) return "人生还没开始";
  if (!freeAlive(s, role)) return "你已经不在了";
  if (s.free) return null;
  if (s.turn < 1 && worldOpeningEvent(s, c)) return "先见着人再说";
  if (s.tell) return "先把那张纸的事说完";
  if (s.world.event) return "先做完眼前的选择";
  if (s.world.playing && !(s.world.actors[role] && s.world.actors[role]!.o)) return "这一段正在过"; // 日子自己过着、人在街上逛的：看见什么想做，这一段就停在半道上
  return null;
}

/** 岁数停下来：主线那一天收好，两个人都腾出手 */
function freeStart(s: LifeState, c?: Content): void {
  if (s.free) return;
  var w = s.world!, keep: any = {}, sum: any = {};
  for (var i = 0; i < ROLES.length; i++) {
    var r = ROLES[i], a = w.actors[r], n = s.persons![r].needs;
    keep[r] = { actor: a, needs: { hunger: n.hunger, energy: n.energy, mood: n.mood, clean: n.clean } };
    sum[r] = {};
    if (a) w.actors[r] = { x: a.x, y: a.y, action: null, spot: null, until: null, asleep: false, shadow: false } as Actor;
    if (a && a.c) w.actors[r]!.c = a.c;
  }
  s.free = {
    day: 1, min: Math.max(FREE_DAWN, c && townOn(s, c) ? townMin(s) : Math.min(w.minute, FREE_DUSK - 240)), night: 0, rng: (s.seed ^ (s.turn * 7919 + 17)) >>> 0,
    keep: keep, who: {}, off: {}, nextVisit: 300, sum: sum,
  };
}

/** 接着往前过：主线那一天原样放回去。返回长卷上的那一句（没怎么过就没有） */
function freeEnd(s: LifeState, c: Content): LogEntry | null {
  var f = s.free;
  if (!f) return null;
  for (var i = 0; i < ROLES.length; i++) {
    var r = ROLES[i], k = f.keep[r], p = s.persons![r], now = s.world!.actors[r];
    if (k.actor && now && now.c) { k.actor.c = now.c; if (now.b) k.actor.b = now.b; k.actor.o = true; } // 城里的人还站在原地；脚底下是哪儿就算哪儿，别按停下来之前的地方碰上事
    s.world!.actors[r] = k.actor;
    townDrop(s, r);
    p.needs = { hunger: k.needs.hunger, energy: k.needs.energy, mood: Math.max(k.needs.mood, p.needs.mood), clean: k.needs.clean };
  }
  if (townOn(s, c)) townKeepClk(s, f);
  var e = freeEntry(s, c, f);
  delete s.free;
  return e;
}

/** 往前过那一下给本人看的：停了几天，练得最多的三样 [哪样, 几轮, 做成几样, 从几级, 到几级] */
function freeSum(s: LifeState, role: Role): { days: number; rows: any[][] } | null {
  var f = s.free, rows: any[][] = [];
  if (!f) return null;
  for (var id in f.sum[role]) { var x = f.sum[role][id]; if (x.n > 0) rows.push([id, x.n, x.made, x.lv0, pursuitLv(s.persons![role], id)]); }
  rows.sort(function (a, b) { return b[1] - a[1]; });
  return { days: f.day, rows: rows.slice(0, 3) };
}

/** did：各人那几天做得最像样的一件，[几分像样, 怎么写] */
interface LogEntry { free?: { days: number; did?: { [r in Role]?: [number, string] } } }

/** 停下来那几天，长卷上怎么开头。头一回用头一句，往后轮着来 */
var FREE_HEADS = ["{age} 岁上停了停，多过了 {n} 天。", "{age} 岁那年，日子慢下来 {n} 天。", "{age} 岁的日历上，多出来 {n} 天。", "{age} 岁，有 {n} 天没往前赶。"];

function freeDid(s: LifeState, c: Content, f: FreeState): { [r in Role]?: [number, string] } {
  var out: { [r in Role]?: [number, string] } = {};
  for (var i = 0; i < ROLES.length; i++) {
    var r = ROLES[i], top = "", n = 0, sum = f.sum[r];
    for (var id in sum) if (sum[id].n > n) { n = sum[id].n; top = id; }
    var def = pursuitFind(c, top);
    if (!def || n < 3) continue;
    var lv = pursuitLv(s.persons![r], top), x = sum[top], book = def.line === "study", name = book ? "念书" : def.name;
    out[r] = lv > x.lv0 ? [2, name + (book ? "念到了 " : "练到了 ") + lv + " 级"] : x.made ? [1, name + "，做成了 " + x.made + " 样"] : [0, "一直在" + (book || def.line === "read" ? "" : "练") + name];
  }
  return out;
}

/** 收场那一句。同一岁里停了几回只留一条：天数加起来，各人留最像样的一件 */
function freeEntry(s: LifeState, c: Content, f: FreeState): LogEntry | null {
  var did = freeDid(s, c, f), age = lifeAgeAt(s.turn), at = -1, seen = 0, days = f.day, parts: string[] = [];
  if (!did.qing && !did.mei) return null;
  for (var i = 0; i < s.log.length; i++) if (s.log[i].free) { seen++; if (s.log[i].age === age) { at = i; seen--; } }
  var was = at >= 0 ? s.log[at].free! : null;
  if (was) days += was.days;
  for (i = 0; i < ROLES.length; i++) {
    var r = ROLES[i], old = was && was.did && was.did[r], now = did[r];
    if (old && (!now || old[0] > now[0])) did[r] = old;
    if (did[r]) parts.push(s.persons![r].name + did[r]![1]);
  }
  var e = lifeEntry(s, "pursuit", FREE_HEADS[seen % FREE_HEADS.length].replace("{age}", String(age)).replace("{n}", String(days)) + parts.join("，") + "。");
  e.free = { days: days, did: did };
  if (at >= 0) s.log[at] = e;
  else s.log.push(e);
  return e;
}

/** 走到那一点跟前去：中间的图不一张一张走，到了那张图离要去的地方还差 enter。返回走不到的原因 */
function freeTravel(s: LifeState, c: Content, role: Role, to: [number, number], enter: number): string | null {
  if (townOn(s, c)) return null; // 能走的城里，路是人自己走的（town.ts 的 townArrive）
  var a = s.world!.actors[role]!;
  for (var n = 0; n < 16; n++) {
    var rt = palRoute(s, c, role, a.x, a.y, to[0], to[1]);
    if (!rt) return "那儿现在去不了";
    if (!rt.exit) {
      if (Math.abs(a.x - to[0]) > enter) a.x = to[0] + (a.x > to[0] ? enter : -enter);
      return null;
    }
    a.x = rt.x;
    var err = worldExit(s, c, role, rt.exit.id);
    if (err) return err;
  }
  return "那儿现在去不了";
}

/** 孩子上课的地方：大人只在没有别处可去的时候才去 */
var FREE_CLASS = ["classroom", "middle_class"];

/** 这种做法去哪儿做：这张图上就有的先用；没有，今晚睡的那处家里做得了就回家（挑的那页票上写的就是家里）；再没有，够得着的里头最近的。一处都去不了、又写了 anywhere 的，就地 */
function freePlace(s: LifeState, c: Content, role: Role, way: PursuitWay, at?: string): { sp: string | null; to: [number, number]; town?: string } | null {
  if (townOn(s, c)) return townPlace(s, c, role, way, at);
  var a = s.world!.actors[role]!, far = palReach(s, c, role, a), here = worldSceneAt(c, a.y), home = worldHomeBed(s, c, role).scene, best: Spot | null = null, br = 9, bd = Infinity, grown = lifeAgeAt(s.turn) > 22;
  for (var i = 0; i < way.spots.length; i++) {
    var sp = palSpotOf(c, way.spots[i]), z = sp && palZoneOf(c, sp.zone), sc = sp && palSceneOf(c, sp.scene);
    if (!sp || !z || !sc || birthZoneShut(s, z, role) || (here !== sc && worldSceneLock(s, c, sc, role))) continue;
    var d = far(sp.at[0], sp.at[1]), r = grown && FREE_CLASS.indexOf(sp.zone) >= 0 ? 3 : here === sc ? 0 : sp.scene === home ? 1 : 2; // 大人不去占教室
    if (d < Infinity && (r < br || (r === br && d < bd))) { br = r; bd = d; best = sp; }
  }
  if (best) return { sp: best.id, to: [best.at[0], best.at[1]] };
  return way.anywhere ? { sp: null, to: [a.x, a.y] } : null;
}

/** 开始做一样，或者换一样。做不了返回原因 */
function freeDo(s: LifeState, c: Content, role: Role, id: string, wayId: string, self?: boolean, thing?: string): string | null {
  var def = pursuitFind(c, id), way = def && pursuitWay(def, wayId);
  if (!def || !way) return "没有这样爱好";
  var no = pursuitCant(s, c, role, def, way);
  if (no) return no;
  freeStart(s, c);
  var f = s.free!, was = f.who[role], you = lifeOther(role), ta = f.who[you], town = townOn(s, c), at: { sp: string | null; to: [number, number]; town?: string } | null = (town ? null : roamAt(s, c, role, def, way)) || freePlace(s, c, role, way, thing);
  if (!at) return "那儿现在去不了";
  // 两个人做同一样：挨着。位子有人了就挪开一步
  if (!town && ta && ta.id === id && Math.abs(ta.to[1] - at.to[1]) < 1 && Math.abs(ta.to[0] - at.to[0]) < 60) at.to = [ta.to[0] + (ta.to[0] > 200 ? -86 : 86), at.to[1]];
  var err = freeTravel(s, c, role, at.to, FREE_ENTER);
  if (err) {
    if (!way.anywhere) return err;
    var a = s.world!.actors[role]!;
    at = { sp: null, to: [a.x, a.y] };
  }
  // 一整格换掉。同一样爱好换做法，灵感还在
  var d: FreeDoing = { id: id, way: wayId, st: "go", sp: at.sp, to: at.to, m: 0, n: 0, spark: was && was.id === id ? was.spark : 0, k: was ? was.k : 0 };
  if (self) d.self = true;
  if (at.town) d.town = at.town;
  townDrop(s, role);
  if (was && was.id === id && was.heard) d.heard = was.heard;
  if (was && was.id === id && was.gift) d.gift = was.gift;
  freeSet(f, role, d);
  if (!f.sum[role][id]) f.sum[role][id] = { n: 0, made: 0, lv0: pursuitLv(s.persons![role], id) };
  return null;
}

/** TA 做的这样是不是冲着我来的：正做着，做法写了 near */
function freeCall(s: LifeState, c: Content, by: Role): PursuitWay | null {
  var d = s.free && s.free.who[by], def = d && !d.hear && pursuitFind(c, d.id), way = def && pursuitWay(def, d!.way);
  return way && way.near ? way : null;
}

/** 「弹给 TA 听」「你写，TA 画」：把另一个带到 by 跟前来。听的坐在旁边，画的就在旁边画。self 是替自己过日子的那个。来不了返回原因 */
function freeBring(s: LifeState, c: Content, by: Role, self: boolean): string | null {
  var way = freeCall(s, c, by), you = lifeOther(by), f = s.free!;
  if (!way || !freeAlive(s, you)) return "TA 这会儿没在做";
  var host = f.who[by]!, was = f.who[you], to: [number, number] = [host.to[0] + (host.to[0] > 240 ? -FREE_BESIDE : FREE_BESIDE), host.to[1]], err: string | null;
  if (way.near !== "hear") {
    if (!was || was.id !== way.near) { err = freePick(s, c, you, way.near!); if (err) return err; if (!self) delete f.who[you]!.self; }
    var d = f.who[you]!, own = pursuitWay(pursuitFind(c, d.id)!, d.way)!;
    if (d.id !== way.near || !own.anywhere) return null; // 得在自己那个地方做的，就在那儿做
    err = freeTravel(s, c, you, to, FREE_ENTER);
    if (!err) { d.sp = null; d.to = to; if (host.town) d.town = host.town; if (d.st === "do") d.st = "go"; }
    return err;
  }
  err = freeTravel(s, c, you, to, FREE_ENTER);
  if (err) return err;
  var next: FreeDoing = { id: host.id, way: host.way, st: "go", sp: null, to: to, m: 0, n: 0, spark: 0, k: was ? was.k : 0, hear: true };
  if (was) { if (was.hear) { if (was.back) next.back = was.back; } else { next.back = { id: was.id, way: was.way }; if (was.self) next.back.self = true; if (was.mix) next.back.mix = was.mix; } }
  if (self) next.self = true;
  if (host.town) { next.town = host.town; next.to = [host.to[0], host.to[1]]; townDrop(s, you); }
  freeSet(f, you, next);
  return null;
}

/** 听着的那个：TA 还在弹就接着听；TA 换了、停了，回去做原来的 */
function freeHearing(s: LifeState, c: Content, role: Role, d: FreeDoing): boolean {
  var by = lifeOther(role), host = s.free!.who[by], way = freeAlive(s, by) ? freeCall(s, c, by) : null;
  if (host && way && way.near === "hear" && host.id === d.id && host.way === d.way) return true;
  var b = d.back;
  freeSet(s.free!, role, null);
  if (b && !freeDo(s, c, role, b.id, b.way, b.self) && b.mix) s.free!.who[role]!.mix = b.mix;
  return false;
}

function freeSet(f: FreeState, role: Role, d: FreeDoing | null): void {
  var you = lifeOther(role), who: any = {};
  if (f.who[you]) who[you] = f.who[you];
  if (d) who[role] = d;
  f.who = who;
  if (f.why) { var why: any = {}; if (f.why[you]) why[you] = f.why[you]; f.why = why; }
}

function freeStop(s: LifeState, role: Role, why?: string): void {
  var f = s.free;
  if (!f) return;
  freeSet(f, role, null);
  if (why) { var all: any = { }; if (f.why && f.why[lifeOther(role)]) all[lifeOther(role)] = f.why[lifeOther(role)]; all[role] = why; f.why = all; }
}

/**
 * 替自己过日子的那个（电脑陪着的、照着心思过的）挑一样。mate 是被叫着一起的。
 * 平常挑自己喜欢的：这辈子的底子定一份偏好，练得越久越舍不得换，每天还有一点一时兴起
 */
function freePick(s: LifeState, c: Content, role: Role, mate: string | null): string | null {
  var list = c.pursuits!.list, best: { d: PursuitDef; w: PursuitWay; v: number } | null = null, p = s.persons![role], f = s.free!;
  for (var i = 0; i < list.length; i++) {
    var d = list[i], way: PursuitWay | null = null;
    for (var j = 0; j < d.ways.length; j++) {
      var w = d.ways[j];
      if ((w.who === "duo" || w.near) && mate !== d.id) continue; // 冲着 TA 的，自己不会没头没脑地来一段
      if (pursuitCant(s, c, role, d, w) || !freePlace(s, c, role, w)) continue;
      if (!way || w.lv > way.lv || (w.lv === way.lv && freeRand(s) < 0.5)) way = w;
    }
    if (!way) continue;
    var like = lifeRand({ rng: (s.seed + i * 104729 + (role === "mei" ? 7919 : 0)) >>> 0 });
    var now = f && f.who[role], tired = !!now && !!now.self && now.id === d.id && now.n >= temperStay(c, p) ? 0.7 : 0; // 坐久了，换一样
    var v = like * 0.6 - tired + Math.min(0.5, pursuitLv(p, d.id) * 0.07) + freeRand(s) * 0.25 + (mate === d.id ? 10 : 0) + partLike(s, c, role, d, way);
    if (!best || v > best.v) best = { d: d, w: way, v: v };
  }
  if (!best) return "没有做得了的";
  var err = freeDo(s, c, role, best.d.id, best.w.id, true);
  if (!err && f) f.off = (function () { var o: any = {}; if (f.off[lifeOther(role)]) o[lifeOther(role)] = true; return o; })();
  return err;
}

/** TA 这会儿在做哪样。坐着听的写 hear，不算在弹；还在路上的不算 */
function freeMate(s: LifeState, role: Role): { id: string; way: string } | null {
  var you = lifeOther(role), ta = s.free!.who[you];
  return ta && ta.st !== "go" && freeAlive(s, you) ? { id: ta.id, way: ta.hear ? "hear" : ta.way } : null;
}

/** TA 不在跟前：不在世了、不在这张图上、隔得远 */
function freeAlone(s: LifeState, c: Content, role: Role): boolean {
  return freeWhere(s, c, role).split("|")[4] !== "1";
}

/** 作品上记的地方：图|横坐标|季节|几点|两个人在不在一块儿 */
function freeWhere(s: LifeState, c: Content, role: Role): string {
  var a = s.world!.actors[role]!, b = s.world!.actors[lifeOther(role)], sc = worldSceneAt(c, a.y);
  var near = !!b && s.persons![lifeOther(role)].alive && (townOn(s, c) ? townBeside(s) : b.y === a.y && Math.abs(b.x - a.x) < 400);
  return [sc ? sc.id : "", Math.round(a.x), lifeTimeAt(s.turn).season || "", Math.floor(s.free!.min), near ? 1 : 0].join("|");
}

interface FreeOut { logs: LogEntry[]; dawn?: boolean; end?: boolean }

/** 走一跳。min 是这一跳过几分钟（快慢已经乘进去了），sec 是现实里几秒，spd 是快几倍（走路跟着快一点） */
function freeTick(s: LifeState, c: Content, min: number, sec: number, spd: number): FreeOut {
  var f = s.free!, out: FreeOut = { logs: [] }, i: number;
  var busy = ROLES.filter(function (r) { return !!f.who[r] && freeAlive(s, r); }), town = townOn(s, c);
  if (!busy.length && !town) return out; // 横版：都停了手，钟也停着。城里的钟一直走
  if (f.night > 0) {
    f.night = Math.max(0, f.night - sec);
    out.logs = partTick(s, c, sec, 0);
    if (f.night > 0) return out;
    freeDawn(s, c);
    out.logs = out.logs.concat(partDawn(s, c));
    out.dawn = true;
    if (f.ask && f.day >= f.ask.due) out.end = true;
    return out;
  }
  f.min += min;
  if (f.hush) { f.hush.left -= sec; if (f.hush.left <= 0) delete f.hush; }
  if (town) { // 城里没人催着睡：两个都睡下了才翻到天亮，一夜没睡也照翻
    if (townAsleep(s)) { f.night = FREE_NIGHT; return out; }
    if (f.min >= TOWN_DAWN) { out.logs = townRoll(s, c); out.dawn = true; return out; }
  } else if (f.min >= FREE_DUSK) { freeDusk(s, c); return out; }
  for (i = 0; i < busy.length; i++) freeStep(s, c, busy[i], min, sec * Math.min(spd, 3), sec, out);
  f.nextVisit -= min;
  if (f.nextVisit <= 0 && busy.length) freeVisit(s, c, busy);
  freeAskTick(s, c, sec);
  out.logs = out.logs.concat(partTick(s, c, sec, min));
  return out;
}

/** 头上冒过一句，两个人合着安静这么多秒（现实里的）；到了后半截让给另一位先说。随口的话才受管，比赛、赶功课这些要紧的照冒 */
var FREE_TALK = 50;
var FREE_TURN = 20;

function freeQuiet(s: LifeState, role: Role): boolean {
  var h = s.free!.hush, you = s.free!.who[lifeOther(role)];
  return !!h && h.left > (h.by !== role || !you || you.st !== "do" ? FREE_TURN : 0);
}

/** 一句话说过以后，隔这么多轮（平常快慢十分钟）才再说 */
var FREE_HUSH = 30;

function freeHeard(was: { [line: string]: number } | undefined, k: number, say?: string): { [line: string]: number } {
  var out: { [line: string]: number } = {};
  for (var x in was) if (k - was![x] < FREE_HUSH) out[x] = was![x];
  if (say) out[say] = k;
  return out;
}

/** 打发这个人去办件小事，口子（parts.ts）用。word 是顶上那条写什么（「把汤端过去」）。手上没活、在路上、吃着歇着的先不去。去不了返回原因 */
function freeSend(s: LifeState, c: Content, role: Role, to: [number, number], act: string, sec: number, word?: string): string | null {
  var d = s.free && s.free.who[role];
  if (!d || d.err || (d.st !== "do" && d.st !== "hear")) return "这会儿走不开";
  var err = freeTravel(s, c, role, to, FREE_ENTER);
  if (err) return err;
  d.err = { to: to, sec: sec, act: act };
  if (word) d.err.word = word;
  return null;
}

/** 往 to 走一跳。返回到了没有 */
function freeWalk(s: LifeState, c: Content, role: Role, to: [number, number], walk: number): boolean {
  var a = s.world!.actors[role]!, dx = to[0] - a.x, step = WALK_SPEED * walk;
  if (townOn(s, c)) return true; // 打发去办件小事：就在跟前办了
  if (a.y !== to[1]) { a.x = to[0]; freeTravel(s, c, role, to, FREE_ENTER); return a.y === to[1] && a.x === to[0]; }
  if (Math.abs(dx) <= step) { a.x = to[0]; return true; }
  a.x += dx > 0 ? step : -step;
  return false;
}

function freeStep(s: LifeState, c: Content, role: Role, min: number, walk: number, sec: number, out: FreeOut): void {
  var f = s.free!, d = f.who[role]!, p = s.persons![role], P = c.pursuits!;
  if (d.hear && !freeHearing(s, c, role, d)) return;
  if (d.err) {
    if (!d.err.on) d.err.on = freeWalk(s, c, role, d.err.to, walk);
    else if ((d.err.sec -= sec) <= 0) { delete d.err; d.st = "go"; }
    return;
  }
  if (d.st === "go") {
    if (townOn(s, c) ? townArrive(s, c, role, d, sec) : freeWalk(s, c, role, d.to, walk)) d.st = d.hear ? "hear" : "do";
    return;
  }
  d.m += min;
  if (d.st === "hear") {
    if (d.m >= 60) { d.m -= 60; lifeApplySelf(p, { mood: 6, hunger: -3 }); }
    return;
  }
  if (d.st === "eat" || d.st === "rest") {
    if (d.m < 30) return;
    lifeApplySelf(p, d.st === "eat" ? { hunger: 65, mood: 4 } : { energy: 45, mood: 30 });
    partRest(s, c, role, d.st === "eat" ? "eat" : "sit");
    d.st = "do";
    d.m = d.held || 0;
    return;
  }
  if (d.m >= 60) {
    var def = pursuitFind(c, d.id), way = def && pursuitWay(def, d.way);
    if (!def || !way) { freeStop(s, role); return; }
    d.m -= 60;
    var mate = freeMate(s, role);
    if (way.who === "duo" && !(mate && mate.id === d.id)) { freeStop(s, role, "TA 走开了，一个人做不来"); return; }
    var got = pursuitRound(s, c, role, def, way, { spark: d.spark > 0 ? P.spark.x : 1, mate: mate, nth: d.n, at: freeWhere(s, c, role), mute: d.heard, quiet: freeQuiet(s, role), gift: d.gift, alone: freeAlone(s, c, role) });
    delete d.gift;
    lifeApplySelf(p, way.needs);
    lifeApplySelf(p, { hunger: -5 });
    if (d.spark > 0) d.spark--;
    else if (p.needs.mood >= 65 && freeRand(s) < P.spark.chance) d.spark = P.spark.rounds;
    d.n++;
    d.k++;
    d.last = got.t;
    // 作品的那一条跟着送过去：长卷还没到，画画的卡这会儿就要照着它画
    var w = got.t.made && s.works && s.works.length ? s.works[s.works.length - 1] : null;
    if (got.t.made && w && w.by === role && w.turn === s.turn && w.title === got.t.made.title) {
      got.t.made.work = { id: w.id, p: w.p, m: w.m, by: w.by, with: w.with, age: w.age, turn: w.turn, title: w.title, q: w.q, at: w.at };
      if (w.tag) got.t.made.work.tag = w.tag;
    }
    if (!d.self && (got.t.lv || got.t.made || got.t.step)) f.nextVisit = FREE_QUIET[0] + freeRand(s) * FREE_QUIET[1];
    d.heard = freeHeard(d.heard, d.k, got.t.say);
    if (got.t.say) f.hush = { by: role, left: FREE_TALK };
    f.sum[role][d.id].n++;
    if (got.t.made && got.t.made.won !== false && !got.t.made.head) f.sum[role][d.id].made++;
    out.logs = out.logs.concat(got.logs, partRound({ s: s, c: c, role: role, def: def, way: way, t: got.t, self: !!d.self }));
    if (f.who[role] !== d) return; // 口子把人叫走了
    if (got.t.stop) { if (!mixSave(s, c, role, got.t.stop)) freeStop(s, role, got.t.stop); return; }
    if (pursuitCant(s, c, role, def, way)) { if (!mixSave(s, c, role, "这会儿做不了这个了")) freeStop(s, role, "这会儿做不了这个了"); return; }
    // 自己挑的那个：开了新做法就换上；坐够了、手上这样也做成了，换一样过过
    if (d.self && got.t.open && got.t.open.length) freePick(s, c, role, d.id);
    else if (d.self && (got.t.made ? d.n >= temperStay(c, p) : d.n >= temperStay(c, p) * 1.5)) freePick(s, c, role, null); // 坐不住的，没做成也搁下
    else mixRound(s, c, role, got.t);
    var then = f.who[role], to = then && then.id === def.id && !then.hear ? pursuitWay(def, then.way) : null;
    if (got.t.made && got.t.made.won !== false && to) got.t.made.next = pursuitLead(s, c, role, def, to, freeMate(s, role));
  }
  if (f.who[role] !== d) return;
  if (p.needs.hunger < 25 || p.needs.energy < 12 || p.needs.mood < 15) {
    d.held = d.m;
    d.st = p.needs.hunger < 25 ? "eat" : "rest"; // 心情见了底也歇一会儿：一直闷着头，越做越慢
    d.m = 0;
  }
}

/** 天黑了：都回去睡 */
function freeDusk(s: LifeState, c: Content): void {
  var f = s.free!;
  f.min = FREE_DUSK;
  f.night = FREE_NIGHT;
  for (var i = 0; i < ROLES.length; i++) {
    var r = ROLES[i];
    if (!freeAlive(s, r)) continue;
    if (f.who[r]) delete f.who[r]!.err;
    var bed = worldHomeBed(s, c, r);
    if (bed && !freeTravel(s, c, r, [bed.at[0], bed.at[1]], 0)) s.world!.actors[r]!.x = bed.at[0];
  }
}

/** 又是一天：睡醒了，接着昨天的做 */
function freeDawn(s: LifeState, c: Content): void {
  var f = s.free!;
  f.day++;
  f.min = FREE_DAWN;
  sportDawn(s, c);
  if (!townOn(s, c)) roamDawn(s, c);
  for (var i = 0; i < ROLES.length; i++) {
    var r = ROLES[i], d = f.who[r], p = s.persons![r];
    p.needs = { hunger: Math.max(70, p.needs.hunger), energy: 100, mood: Math.round(p.needs.mood + (60 - p.needs.mood) * 0.3), clean: p.needs.clean };
    partRest(s, c, r, "dawn");
    if (!d || !freeAlive(s, r) || d.hear) continue;
    if (d.self && freeRand(s) < 0.25) { freePick(s, c, r, null); continue; }
    if (d.st === "eat" || d.st === "rest") d.m = d.held || 0;
    var again = freeDo(s, c, r, d.id, d.way, d.self, d.town), now = f.who[r];
    if (again) { freeStop(s, r, again); continue; }
    now!.m = d.m; now!.n = d.n; now!.spark = d.spark;
    if (d.last) now!.last = d.last;
    if (d.mix) now!.mix = d.mix;
  }
  // 睡醒了各回各的地方：昨天在听的、在旁边画的，接着凑过来
  for (i = 0; i < ROLES.length; i++) {
    var call = freeCall(s, c, ROLES[i]), ta = f.who[lifeOther(ROLES[i])];
    if (!call || !ta || !(ta.hear || (ta.self && call.near !== "hear"))) continue;
    if (freeBring(s, c, ROLES[i], !!ta.self) && ta.hear) freeStop(s, lifeOther(ROLES[i]));
  }
}

/** 安静多少分钟来个小岔子（平常快慢六十到七十几秒）。升了级、做成了、有进展就重新数：热闹的时候不凑，闷的时候才来 */
var FREE_QUIET = [180, 40];

/** 近来来过的岔子记几样，这几样先不来 */
var VISIT_KEEP = 40;

/** 做着做着来的小岔子：不弹卡，飘一句，心情好一点，或者来了灵感 */
function freeVisit(s: LifeState, c: Content, busy: Role[]): void {
  var f = s.free!, age = lifeAgeAt(s.turn), P = c.pursuits!;
  f.nextVisit = FREE_QUIET[0] + freeRand(s) * FREE_QUIET[1];
  var doing = busy.filter(function (r) { return !!f.who[r] && f.who[r]!.st === "do"; }); // 这一跳里刚停了手的（受伤、做不了了）不算
  if (!doing.length) { f.nextVisit = 60; return; }
  // 一半是口子那边的（街坊楼下喊一声、家里的灯坏了）：只跟一个人说
  var who = doing[Math.floor(freeRand(s) * doing.length)], theirs = lifeParts().reduce(function (out: { text: string; mood?: number; spark?: boolean; said?: () => void }[], p) { return out.concat(p.visits ? p.visits(s, c, who) : []); }, townOn(s, c) ? [] : roamSee(s, c, who))
    .filter(function (v) { return (f.visited || []).indexOf(v.text) < 0; });
  if (theirs.length && freeRand(s) < 0.5) {
    var one = theirs[Math.floor(freeRand(s) * theirs.length)];
    if (one.mood) lifeApplySelf(s.persons![who], { mood: one.mood });
    if (one.said) one.said();
    if (one.spark) f.who[who]!.spark = Math.max(f.who[who]!.spark, P.spark.rounds);
    f.visited = (f.visited || []).concat([one.text]).slice(-VISIT_KEEP);
    f.visit = { n: (f.visit ? f.visit.n : 0) + 1, text: one.text, role: who };
    return;
  }
  var ids = doing.map(function (r) { return f.who[r]!.id; }), lines = ids.map(function (id) { return pursuitFind(c, id)!.line; });
  var past = f.visited || [];
  var can = P.visits.filter(function (v) { return past.indexOf(v.text) < 0 && (!v.ages || (age >= v.ages[0] && age <= v.ages[1])) && (!v.line || lines.indexOf(v.line) >= 0) && (!v.p || ids.indexOf(v.p) >= 0) && !(v.home && lines.indexOf("sport") >= 0); });
  var own = can.filter(function (v) { return !!v.line || !!v.p; });
  if (own.length && freeRand(s) < 0.6) can = own; // 一多半认得他在干什么
  var fresh = can.filter(function (v) { return v.text.indexOf("{") >= 0; });
  if (fresh.length && freeRand(s) < 0.5) can = fresh; // 一半挑当场填名字的：写死的那些留着慢慢用
  if (!can.length) { f.visited = past.slice(-Math.floor(past.length / 2)); return; }
  var v = can[Math.floor(freeRand(s) * can.length)];
  for (var i = 0; i < doing.length; i++) {
    if ((v.line && lines[i] !== v.line) || (v.p && ids[i] !== v.p)) continue;
    if (v.mood) lifeApplySelf(s.persons![doing[i]], { mood: v.mood });
    if (v.spark) f.who[doing[i]]!.spark = Math.max(f.who[doing[i]]!.spark, P.spark.rounds);
  }
  f.visited = past.concat([v.text]).slice(-VISIT_KEEP);
  f.visit = { n: (f.visit ? f.visit.n : 0) + 1, text: slotFill(s, c, v.text) };
}

/** 想往前走。返回 true 是这就走 */
function freeGo(s: LifeState, role: Role, taBusy: boolean): boolean {
  var f = s.free;
  if (!f) return false;
  if (!taBusy || (f.ask && f.ask.by !== role)) return true;
  if (!f.ask) f.ask = { by: role, due: f.day + FREE_STAY, more: 0 };
  return false;
}

/** 还想待的那个：再要三天 */
function freeStay(s: LifeState, role: Role): string | null {
  var f = s.free;
  if (!f || !f.ask || f.ask.by === role) return null;
  if (f.ask.more >= FREE_MORE) return "说好了的，到时候就走";
  f.ask = { by: f.ask.by, due: f.ask.due + FREE_STAY, more: f.ask.more + 1 };
  return null;
}

/** 给客户端的那一份 */
function freeView(s: LifeState, c: Content): any {
  var f = s.free;
  if (!f) return {};
  var who: any = {};
  for (var i = 0; i < ROLES.length; i++) {
    var r = ROLES[i], d = f.who[r];
    if (!d) continue;
    var def = pursuitFind(c, d.id), way = def && pursuitWay(def, d.way), e = pursuitOf(s.persons![r], d.id);
    var m = way && pursuitNext(s, r, way, e || { xp: 0, n: 0, lv: 0, from: 0 }, freeMate(s, r));
    who[r] = { id: d.id, way: d.way, st: f.night > 0 ? "sleep" : d.st, m: d.st === "do" ? Math.floor(d.m) : 0, n: d.n, k: d.k, spark: d.spark, last: d.last || null };
    if (d.self) who[r].self = true;
    if (d.mix) who[r].mix = true;
    if (d.town) who[r].town = d.town;
    if (d.err && !f.night) { who[r].st = d.err.on ? "err" : "go"; who[r].err = d.err.word || ""; }
    var wall = d.hear ? null : wallView(s, c, r, d.id, e);
    if (wall) who[r].wall = wall;
    var vs = s.versus && s.versus[d.id], hurt = s.persons![r].sport && s.persons![r].sport!.hurt;
    if (vs && vs.n) who[r].vs = [vs[r], vs[lifeOther(r)]];
    if (hurt && c.sport && c.sport.hurts[hurt.at]) who[r].hurt = [c.sport.hurts[hurt.at].name, hurt.left];
    if (m) who[r].make = [varyTitle(s, c, r, m, e), Math.floor((((e && e.wip && e.wip[m.id]) || 0) / m.rounds) * 100), m.rounds];
    var wait = def && !d.hear ? pursuitDue(s.persons![r], def, e, lifeAgeAt(s.turn)) : null;
    if (wait) who[r].wait = wait; // 养着的花、泡着的酒：往前过几年才等得到
  }
  var out: any = { day: f.day, min: Math.floor(f.min) % 1440, night: f.night > 0, who: who };
  if (f.ask) out.ask = { by: f.ask.by, left: Math.max(0, f.ask.due - f.day), more: FREE_MORE - f.ask.more };
  if (f.visit) out.visit = f.visit;
  if (f.roam) out.roam = f.roam;
  if (f.first) out.first = true;
  var knock = freeAskView(s, c);
  if (knock) out.knock = knock;
  if (f.why) out.why = f.why;
  return out;
}

/** 人做着的时候，WORLD 里替他报的动作、点位、睡没睡：旧安装包照着这几栏也演得出来 */
function freeAct(s: LifeState, c: Content, role: Role): { act: string | null; spot: string | null; sleep: boolean } | null {
  var f = s.free;
  if (!f) return null;
  if (f.night > 0) return { act: null, spot: null, sleep: true };
  var d = f.who[role];
  if (d && d.err) return { act: d.err.on ? d.err.act : null, spot: null, sleep: false };
  if (!d || d.st === "go") return { act: null, spot: null, sleep: false };
  if (d.st === "eat") return { act: "eat", spot: null, sleep: false };
  if (d.st === "hear") return { act: "listen", spot: null, sleep: false };
  if (d.st === "rest") return { act: "balcony", spot: null, sleep: false };
  var def = pursuitFind(c, d.id), way = def && pursuitWay(def, d.way);
  return { act: way ? way.like : null, spot: d.sp, sleep: false };
}

/** 内容改了：正做着的那样没了就停手 */
function freeRepair(s: LifeState, c: Content, notes: string[]): void {
  var f = s.free;
  if (c.pursuits) roamRepair(s, c, notes);
  if (!f) return;
  if (!c.pursuits || !s.world || s.phase !== "life") { delete s.free; notes.push("停下来的日子对不上内容，收了"); return; }
  for (var i = 0; i < ROLES.length; i++) {
    var d = f.who[ROLES[i]], def = d && pursuitFind(c, d.id);
    if (d && (!def || !pursuitWay(def, d.way))) { freeStop(s, ROLES[i]); notes.push("free." + ROLES[i] + " 正做的 " + d.id + "/" + d.way + " 已不存在，停手"); }
  }
  if (s.free && f.knock && !freeAskOf(s, c, f.knock.id)) { delete f.knock; notes.push("free.knock 问的那件已不存在，撤了"); }
}
