// 爱好（content/pursuits/*.yaml，说明见 docs/PURSUITS.md）：一轮值多少熟练度、几级、长多少能力值、做出了什么。纯函数，不依赖 Nakama。
//
// 一轮一轮怎么来（走过去、饿了吃、困了睡、几点了）归 free.ts；这儿只管「做完一轮，这个人身上变了什么」。
// 平常日子里做的那几件（counts）也算练，在 world.ts 结算那件事的时候顺手记一笔（pursuitCount）。
//
// 记在 Person.pursuits（可选字段，用到时才建）。升级是标记 pu_<爱好>_<级>，一辈子都在，事件、关口、结局直接认。

interface PursuitMake {
  id: string; title: string; text: string; rounds: number; lv: number;
  requires: { minAge?: number; maxAge?: number; flags?: string[]; notFlags?: string[] };
  steps?: string[]; with?: string[]; money?: number; feat?: boolean; again?: boolean; flags?: string[]; tag?: string;
  /** false：一段小事，不算一件作品，不进单子（剪指甲、停电接着弹） */
  keep?: false;
  /** 一直能出的，头几回各有各的名字，用完了才叫 title */
  titles?: string[];
  /** 又做成一回的时候说的话：第二回起跟着轮，text 只是头一句 */
  also?: string[];
  /** 做到第 at 回换一副样子：换名字、换话、给标记（番茄炒蛋做到第十二回，叫「不看就会的番茄炒蛋」） */
  nth?: { at: number; title?: string; text: string; flags?: string[]; feat?: boolean }[];
  /** 得先做成过 m，再过这么多年：花过了一年才开，腌的蒜过了年才能开坛。日子停着不算，往前过了才算 */
  after?: { m: string; years: number };
  /** 书法：纸上真写的那几个字，轮着写（客户端 scripts/ui/ink_art.gd） */
  ink?: string[];
}

interface PursuitWay {
  id: string; name: string; lv: number; spots: string[]; anywhere: boolean;
  /** 借哪件行动的动作和声音 */
  like: string;
  requires: { minAge?: number; maxAge?: number; flags?: string[]; notFlags?: string[] };
  lock?: string;
  who?: "solo" | "duo";
  /** 是做给 TA 的：TA 得在跟前。hear 是坐在旁边听，别的是 TA 那会儿该做的那样爱好（free.ts 的 freeBring） */
  near?: string;
  stats: Partial<Stats>; needs: Partial<Needs>; money: number; xp: number;
  says: { raw: string[]; good: string[]; mate?: string[] };
  makes: PursuitMake[];
}

interface PursuitDef {
  id: string; line: string; name: string; ages: [number, number];
  requires: { flags?: string[]; notFlags?: string[] };
  counts: string[]; ranks: string[]; ways: PursuitWay[];
  /** 口子（pursuit_<线>.ts）里发的标记，登记在这儿 */
  gives?: string[];
}

interface PursuitContent {
  /** 一条条线，按钮页照这个先后摆 */
  lines: { id: string; name: string; mark: string; corner?: string; up?: string; pay?: number[]; over?: number; steep?: [number, number]; page?: string }[];
  xp: number[]; ring: number; round: number; caps: [number, number][]; auto: number; autoTop: number; grow: number; growLv: number; close: number; levelStat: number; duo: number; teach: number;
  spark: { chance: number; rounds: number; x: number };
  pay: number[]; works: number;
  visits: { line?: string; p?: string; ages?: [number, number]; /** 在屋里才说得通，练体育的时候不来 */ home?: boolean; text: string; mood?: number; spark?: boolean }[];
  list: PursuitDef[];
}

interface Content { pursuits?: PursuitContent }

/** 一样爱好练到哪儿了。xp 熟练度；n 亲手来过几轮；lv 上回算的是几级（封着的时候比熟练度该有的低） */
interface PursuitEntry {
  xp: number; n: number; lv: number; from: number;
  /** 手上那样东西做到第几轮了，做成过的有哪些（again 的记回数） */
  wip?: { [makeId: string]: number };
  done?: { [makeId: string]: number };
  /** 哪几个岁数做成过东西；both 是两个人一起做成的 */
  ages?: number[]; both?: number[];
  /** 有别的东西等着它的那几样（after），头一回做成是几岁 */
  at?: { [makeId: string]: number };
  /** 各条线自己的一格（PursuitCtx.own），存成一段文字：对象太多，房间一秒十跳都要拷一遍（store.ts 的 roomPlain） */
  own?: string;
}

/** 停下来练的这个岁数里已经长了多少（到 grow 就只长手艺），挣了多少 */
interface PursuitYear { age: number; body: number; mind: number; charm: number; close: number; money: number; /** 自己有一张挣钱表的线（工作），各封各的 */ pay?: { [line: string]: number } }

interface PursuitWork { id: number; p: string; m: string; by: Role; with: boolean; age: number; turn: number; title: string; q: number; tag?: string; at: string }

interface Person { pursuits?: { [id: string]: PursuitEntry }; pursuitYear?: PursuitYear }
interface LifeState { works?: PursuitWork[] }
interface Legacy { works?: { life: number; p: string; by: Role; with: boolean; name: string; age: number; title: string; q: number; tag?: string; /** 画存在本机的哪一张、是哪一样、在哪儿做的。老存档没有 */ id?: number; m?: string; turn?: number; at?: string; on?: string[] }[] }
interface LogEntry { pursuit?: { role: Role; id: string; name: string; lv?: number; rank?: string; work?: string; /** 做成了这辈子的一样盼头 */ aim?: string } }

interface PursuitCtx { s: LifeState; c: Content; role: Role; id: string; way: PursuitWay; lv: number; age: number; duo: boolean; nth: number; own: any }
/** won 是 false（输了）、keep 是 false（平常赢一场）的都不进作品单子。m 是 makes 里哪一样：写了就记成做成过它（pursuitSide） */
/** head 是卡上那行小字（不写就是「做成了」），写了就不打星；rate 是要打几颗星（考评） */
interface PursuitMade { m?: string; title: string; text: string; head?: string; rate?: number; won?: boolean; keep?: boolean; money?: number; feat?: boolean; xp?: number; tag?: string; flags?: string[] }
interface PursuitHooks { round?(x: PursuitCtx): { made?: PursuitMade; say?: string; stop?: string; /** 这一轮的话让给当场拼的那一份 */ echo?: boolean } | null }

/** 做完一轮，给人看的 */
interface PursuitTurn {
  xp: number; s: Partial<Stats>; money: number;
  /** 升了几级就是新的级数和叫法；open 是新开的做法 */
  lv?: number; rank?: string; open?: string[];
  /** 十级往上，功夫又厚了一层：第几层 */
  ring?: number;
  /** 熟练度够了，岁数压着 */
  held?: boolean;
  /** 这个岁数能力值长够了 */
  full?: boolean;
  step?: string; made?: { title: string; text: string; q: number; with: boolean; won?: boolean; /** 练出来的一小步，不是一件作品 */ bit?: true; head?: string; rate?: number; work?: PursuitWork; /** 接着做哪一样、起了几成头 */ next?: [string, number] };
  say?: string; stop?: string;
}

var PURSUIT_PREFIX = "pu_";
var PURSUIT_OWN_MAX = 48000;
/** 一轮最多长掉剩下空间的几成 */
var PURSUIT_EASE = 0.07;
/** 能一直出的那种东西，单子上一样只留最好的几件 */
var PURSUIT_SAME = 6;

function pursuitFind(c: Content, id: string | null | undefined): PursuitDef | null {
  var list = c.pursuits && id ? c.pursuits.list : [];
  for (var i = 0; i < list.length; i++) if (list[i].id === id) return list[i];
  return null;
}

function pursuitWay(def: PursuitDef, id: string | null | undefined): PursuitWay | null {
  for (var i = 0; i < def.ways.length; i++) if (def.ways[i].id === id) return def.ways[i];
  return null;
}

function pursuitOf(p: Person, id: string): PursuitEntry | null {
  return (p.pursuits && p.pursuits[id]) || null;
}

function pursuitLv(p: Person, id: string): number {
  var e = pursuitOf(p, id);
  return e ? e.lv : 0;
}

/** 熟练度该有几级（不看岁数） */
function pursuitLevelOf(c: Content, xp: number): number {
  var t = c.pursuits!.xp, n = 0;
  while (n < t.length && xp >= t[n]) n++;
  return n;
}

function pursuitCap(c: Content, age: number): number {
  var caps = c.pursuits!.caps;
  for (var i = 0; i < caps.length; i++) if (age < caps[i][0]) return caps[i][1];
  return 10;
}

/** 离下一级走了几成（0～100） */
/** 功夫几层了：十级往上每攒 ring 熟练度算一层，没有顶 */
function pursuitRing(c: Content, e: PursuitEntry): number {
  var P = c.pursuits!;
  return e.lv < P.xp.length ? 0 : Math.max(0, Math.floor((e.xp - P.xp[P.xp.length - 1]) / P.ring));
}

function pursuitPct(c: Content, e: PursuitEntry): number {
  var t = c.pursuits!.xp;
  if (e.lv >= t.length) return Math.floor((((e.xp - t[t.length - 1]) % c.pursuits!.ring) / c.pursuits!.ring) * 100);
  var lo = e.lv > 0 ? t[e.lv - 1] : 0;
  return Math.floor(lifeClamp((e.xp - lo) / (t[e.lv] - lo), 0, 1) * 100);
}

/** 挪关口线的标记 pu_<爱好>_<级>（build-content 编进 eraLines）给人看怎么叫；不是这种标记返回空的 */
function pursuitLineName(c: Content, flag: string): string {
  var m = /^pu_([a-z0-9]+)_(\d+)$/.exec(flag), def = m ? pursuitFind(c, m[1]) : null;
  return def ? def.name + " " + m![2] + " 级" : "";
}

function pursuitMeets(p: Person, age: number, rq: PursuitWay["requires"]): boolean {
  if (rq.minAge !== undefined && age < rq.minAge) return false;
  if (rq.maxAge !== undefined && age > rq.maxAge) return false;
  return lifeHasAll(p.flags, rq.flags) && lifeHasNone(p.flags, rq.notFlags);
}

/** 这个人这会儿做不做得了这种做法。做不了返回给人看的原因 */
function pursuitCant(s: LifeState, c: Content, role: Role, def: PursuitDef, way: PursuitWay): string | null {
  var p = s.persons![role], age = lifeAgeAt(s.turn);
  if (age < def.ages[0]) return "还太小了，" + def.ages[0] + " 岁再说";
  if (age > def.ages[1]) return "身子骨不许了";
  if (!pursuitMeets(p, age, def.requires)) return "这样还轮不到你";
  if (pursuitLv(p, def.id) < way.lv) return way.lv + " 级才会";
  if (!pursuitMeets(p, age, way.requires)) return way.lock || "这会儿做不了";
  return partCant(s, c, role, def, way);
}

/** 整条赋值，不往局面里的对象上就地加键 */
function pursuitPut(p: Person, id: string, e: PursuitEntry): void {
  var all: { [id: string]: PursuitEntry } = {};
  for (var k in p.pursuits || {}) all[k] = p.pursuits![k];
  all[id] = e;
  p.pursuits = all;
}

function pursuitCopy<T>(m: { [k: string]: T } | undefined): { [k: string]: T } {
  var out: { [k: string]: T } = {};
  for (var k in m || {}) out[k] = m![k];
  return out;
}

/** 停下来练的这个岁数的账：换了岁数从头记 */
function pursuitYear(p: Person, age: number): PursuitYear {
  if (!p.pursuitYear || p.pursuitYear.age !== age) p.pursuitYear = { age: age, body: 0, mind: 0, charm: 0, close: 0, money: 0 };
  return p.pursuitYear;
}

function pursuitLine(c: Content, def: PursuitDef): PursuitContent["lines"][0] {
  return c.pursuits!.lines.filter(function (l) { return l.id === def.line; })[0];
}

/** 后半截走得慢的那条线（工作），这一级打几折 */
function pursuitSteep(c: Content, def: PursuitDef, lv: number): number {
  var k = pursuitLine(c, def).steep;
  return k && lv >= k[0] ? k[1] : 1;
}

function pursuitHooks(line: string): PursuitHooks {
  if (line === "music") return PURSUIT_MUSIC;
  if (line === "study") return PURSUIT_STUDY;
  if (line === "read") return PURSUIT_READ;
  if (line === "paint") return PURSUIT_PAINT;
  if (line === "sport") return PURSUIT_SPORT;
  if (line === "work") return PURSUIT_JOB;
  if (line === "live") return PURSUIT_LIVE;
  return {};
}

function pursuitOwn(e: PursuitEntry): any {
  try { return e.own ? JSON.parse(e.own) : {}; } catch (x) { return {}; }
}

/**
 * 记熟练度、看升没升级。top 是这一笔最多能把人推到几级（平常日子里做的事有个顶）。
 * 升了：打标记、最长的那项能力另加一点；3、5、7、10 级进长卷
 */
/** 第 lv 级叫什么。工作挑过路的，八级往上各叫各的（career.ts） */
function pursuitRank(c: Content, p: Person, def: PursuitDef, lv: number): string {
  return def.line === "work" ? careerTitle(c, p, def.id, lv) : def.ranks[lv - 1];
}

/** 这样爱好最长哪样能力 */
function pursuitBest(def: PursuitDef): StatKey {
  var best: StatKey = "mind", bv = -1, sum: any = {};
  def.ways.forEach(function (w) { for (var sk in w.stats) { sum[sk] = (sum[sk] || 0) + (w.stats as any)[sk]; if (sum[sk] > bv) { bv = sum[sk]; best = sk as StatKey; } } });
  return best;
}

function pursuitGain(s: LifeState, c: Content, role: Role, def: PursuitDef, xp: number, top: number, out: PursuitTurn): LogEntry[] {
  var P = c.pursuits!, p = s.persons![role], age = lifeAgeAt(s.turn), was = pursuitOf(p, def.id), logs: LogEntry[] = [];
  var e: PursuitEntry = { xp: 0, n: 0, lv: 0, from: age };
  for (var k in was || {}) (e as any)[k] = (was as any)[k];
  var rings = pursuitRing(c, e);
  if (top < 10) xp = Math.max(0, Math.min(xp, P.xp[top] - 1 - e.xp)); // 平常日子里做的，攒到顶上那一级就不再往前推
  else out.xp = xp = wallGain(s, c, def, e, pursuitCap(c, age), xp, out); // 坎只卡停下来练的（wall.ts）
  e.xp = Math.round((e.xp + xp) * 10) / 10;
  var full = pursuitLevelOf(c, e.xp), lv = Math.max(e.lv, Math.min(full, pursuitCap(c, age)));
  if (full > lv) out.held = true;
  for (var n = e.lv + 1; n <= lv; n++) {
    lifeAddFlags(p, [PURSUIT_PREFIX + def.id + "_" + n]);
    if (n === 2 || n === 5 || n === 8) lifeAddFlags(p, ["pl_" + def.line + "_" + n]);
  }
  if (lv > e.lv) {
    var best = pursuitBest(def);
    var before = p.stats[best];
    if (top >= 10) { // 只有停下来练的才另加：平常做事该长多少，成长规则已经算过了
      p.stats[best] = lifeClamp(Math.round((before + P.levelStat * (lv - e.lv)) * 1000) / 1000, 0, 10);
      out.s[best] = Math.round(((out.s[best] || 0) + p.stats[best] - before) * 1000) / 1000;
    }
    out.lv = lv;
    out.rank = pursuitRank(c, p, def, lv);
    out.open = def.ways.filter(function (w) { return w.lv > e.lv && w.lv <= lv && pursuitMeets(p, age, w.requires); }).map(function (w) { return w.name; });
    var mark = [10, 7, 5, 3].filter(function (m) { return m <= lv && m > e.lv; })[0];
    if (mark) {
      var up = pursuitLine(c, def).up; // 上班写「升到组长」
      var g = lifeEntry(s, "pursuit", def.name + (up ? "，" + up + pursuitRank(c, p, def, mark) : "练到第 " + mark + " 级，" + def.ranks[mark - 1]) + "。");
      g.pursuit = { role: role, id: def.id, name: def.name, lv: mark, rank: pursuitRank(c, p, def, mark) };
      s.log.push(g);
      logs.push(g);
    }
    e.lv = lv;
  }
  var ring = pursuitRing(c, e);
  if (ring > rings && top >= 10) {
    // 能力值一个岁数封顶，功夫这一份另算：到了顶的人停下来也还有东西长
    var bk = pursuitBest(def), b0 = p.stats[bk];
    p.stats[bk] = lifeClamp(Math.round((b0 + P.levelStat * 0.5 * (ring - rings)) * 1000) / 1000, 0, 10);
    out.s[bk] = Math.round(((out.s[bk] || 0) + p.stats[bk] - b0) * 1000) / 1000;
    out.ring = ring;
    if (ring === 1 || ring % 5 === 0) {
      var h = lifeEntry(s, "pursuit", def.name + "到了十级还在往上走，功夫第 " + ring + " 层。");
      h.pursuit = { role: role, id: def.id, name: def.name };
      s.log.push(h);
      logs.push(h);
    }
  }
  pursuitPut(p, def.id, e);
  return logs;
}

/** 这样东西还要等几年：0 是等到了（或者不用等），-1 是前头那样还没做成过。一直能出的（春联）：头一副以后，隔这么多年一副 */
function pursuitWait(m: PursuitMake, e: PursuitEntry, age: number): number {
  if (!m.after) return 0;
  var at = e.at && (m.again && e.at[m.id] !== undefined ? e.at[m.id] : e.at[m.after.m]);
  return at === undefined ? -1 : Math.max(0, at + m.after.years - age);
}

/** 这样爱好里正等着日子的，最快到的那一样：[叫什么, 还要几年]。「明年：茉莉开花」 */
function pursuitDue(p: Person, def: PursuitDef, e: PursuitEntry | null, age: number): [string, number] | null {
  var best: [string, number] | null = null;
  if (!e || !e.at) return null;
  for (var i = 0; i < def.ways.length; i++) for (var j = 0; j < def.ways[i].makes.length; j++) {
    var m = def.ways[i].makes[j], y = pursuitWait(m, e, age);
    if (y <= 0 || (e.done && e.done[m.id]) || !pursuitMeets(p, age + y, m.requires)) continue;
    if (!best || y < best[1]) best = [m.title, y];
  }
  return best;
}

/**
 * 捎带着做完的：升得快的人，前头那几种做法里还有没碰过的（一本没翻的小说、一张没画的人像），做着后头的也慢慢补上。
 * 只补 tags 里的那几类、一个人做得了的、做一回就完的。gap 轮补一样；own.side 数着轮数。返回快补完的那一样和还差几轮
 */
function pursuitSide(x: PursuitCtx, tags: string[], gap: number): { m: PursuitMake; left: number } | null {
  var p = x.s.persons![x.role], def = pursuitFind(x.c, x.id)!, e = pursuitOf(p, x.id);
  for (var i = 0; i < def.ways.length; i++) {
    var w = def.ways[i];
    if (w.id === x.way.id || w.lv >= x.way.lv || w.who || !pursuitMeets(p, x.age, w.requires)) continue;
    for (var j = 0; j < w.makes.length; j++) {
      var m = w.makes[j];
      if (m.again || m.with || m.lv > x.lv || tags.indexOf(m.tag || "") < 0 || (e && e.done && e.done[m.id]) || !pursuitMeets(p, x.age, m.requires)) continue;
      x.own.side = (x.own.side || 0) + 1;
      var left = Math.max(0, gap - x.own.side);
      if (!left) x.own.side = 0;
      return { m: m, left: left };
    }
  }
  return null;
}

function pursuitSideMade(m: PursuitMake): PursuitMade {
  return { m: m.id, title: m.title, text: m.text, money: m.money, feat: m.feat, tag: m.tag, flags: m.flags };
}

/** 这一回做成了怎么说：第 n 回的那副样子（nth）、轮着说的话（also） */
function pursuitTold(m: PursuitMake, n: number): { title: string; text: string; flags?: string[]; feat?: boolean } {
  var out: { title: string; text: string; flags?: string[]; feat?: boolean } = { title: (m.titles && m.titles[n - 1]) || m.title, text: m.text, flags: m.flags, feat: m.feat };
  var list = [m.text].concat(m.also || []);
  out.text = list[(n - 1) % list.length];
  (m.nth || []).forEach(function (x) {
    if (n < x.at) return;
    if (x.title) out.title = x.title; // 换了名字就一直叫这个
    if (n !== x.at) return;
    out.text = x.text;
    out.feat = x.feat;
    if (x.flags) out.flags = (m.flags || []).concat(x.flags);
  });
  return out;
}

/** 手上轮到哪样东西：照写的先后，头一样够得着、没做成过的；都做成了就在 again 的里头挑做得最少的。要两个人凑的（with），TA 这会儿没在凑就先跳过 */
function pursuitNext(s: LifeState, role: Role, way: PursuitWay, e: PursuitEntry, mate: { id: string; way: string } | null): PursuitMake | null {
  var p = s.persons![role], age = lifeAgeAt(s.turn), best: PursuitMake | null = null, bn = 0;
  for (var i = 0; i < way.makes.length; i++) {
    var m = way.makes[i], n = (e.done && e.done[m.id]) || 0;
    if (m.lv > e.lv || (m.with && !pursuitWithOk(m, way, mate)) || !pursuitMeets(p, age, m.requires) || pursuitWait(m, e, age)) continue;
    if (!m.again) { if (!n) return m; continue; }
    if (m.vary) n /= VARY_SHARE;
    if (!best || n < bn) { best = m; bn = n; }
  }
  return best;
}

/** 刚做成一样，手还热着：下一样起一成多的头。带步子的不许跳过头一步。返回 [叫什么, 几成] */
var PURSUIT_LEAD = 0.12;
function pursuitLead(s: LifeState, c: Content, role: Role, def: PursuitDef, way: PursuitWay, mate: { id: string; way: string } | null): [string, number] | undefined {
  var p = s.persons![role], was = pursuitOf(p, def.id), m = was && pursuitNext(s, role, way, was, mate);
  if (!was || !m) return undefined;
  var n = (was.wip && was.wip[m.id]) || 0, steps = m.steps ? m.steps.length : 0;
  if (!n) {
    n = Math.ceil(m.rounds * PURSUIT_LEAD);
    while (n > 0 && Math.floor((n * steps) / m.rounds) > 0) n--;
    if (n > 0 && n < m.rounds) {
      var e = pursuitCopy(was as any) as any as PursuitEntry;
      e.wip = pursuitCopy(was.wip);
      e.wip[m.id] = n;
      pursuitPut(p, def.id, e);
    }
  }
  return [varyTitle(s, c, role, m, was), Math.floor((n / m.rounds) * 100)];
}

/** 两个人凑着做的：TA 这会儿正做的（爱好 id、做法 id）对得上没有 */
function pursuitWithOk(m: PursuitMake, way: PursuitWay, mate: { id: string; way: string } | null): boolean {
  if (!m.with) return false;
  if (!mate) return false;
  return m.with.indexOf(mate.way) >= 0 || m.with.indexOf(mate.id) >= 0 || (m.with.indexOf("same") >= 0 && mate.way === way.id);
}

function pursuitAge(was: number[] | undefined, age: number): number[] {
  return was && was.indexOf(age) >= 0 ? was : (was || []).concat([age]);
}

/** 留一件作品。一直能出的（again）一样只留最好的几件；整张单子满了，先丢分数最低的 */
function pursuitKeep(s: LifeState, c: Content, w: PursuitWork): void {
  var list = (s.works || []).concat([w]);
  var same = list.filter(function (x) { return x.by === w.by && x.p === w.p && x.m === w.m && !!x.m && !x.on; });
  if (same.length > PURSUIT_SAME) {
    var worst = same.reduce(function (a, b) { return b.q < a.q ? b : a; });
    list = list.filter(function (x) { return x !== worst; });
  }
  if (list.length > c.pursuits!.works) {
    var low = -1;
    for (var i = 0; i < list.length - 1; i++) if (!list[i].on && (low < 0 || list[i].q < list[low].q)) low = i;
    if (low < 0) low = 0;
    list = list.filter(function (x, i) { return i !== low; });
  }
  s.works = list;
}

/** 挣的钱按这一个日子封顶，超出的只给一成（工作这条线自己写了几成） */
function pursuitPay(c: Content, p: Person, yr: PursuitYear, def: PursuitDef, lv: number, money: number): number {
  if (money <= 0) { var cost = Math.min(p.money, -money); p.money = Math.round((p.money - cost) * 10) / 10; return -cost; }
  var line = pursuitLine(c, def), own = line.pay, had = own ? (yr.pay || {})[def.line] || 0 : yr.money;
  var room = Math.max(0, (own || c.pursuits!.pay)[lv] - had), got = Math.round((Math.min(money, room) + Math.max(0, money - room) * (line.over || 0.1)) * 10) / 10;
  had = Math.round((had + got) * 10) / 10;
  if (own) { yr.pay = yr.pay || {}; yr.pay[def.line] = had; } else yr.money = had;
  p.money = Math.round((p.money + got) * 10) / 10;
  return got;
}

/**
 * 做完一轮。spark 是灵感乘的数；mate 是 TA 这会儿在做什么；at 是作品上记的地方；nth 是这一坐第几轮（从 0 数）；alone 是 TA 不在跟前
 */
function pursuitRound(s: LifeState, c: Content, role: Role, def: PursuitDef, way: PursuitWay, o: { spark: number; mate: { id: string; way: string } | null; nth: number; at: string; mute?: { [line: string]: number }; quiet?: boolean; gift?: number; alone?: boolean }): { t: PursuitTurn; logs: LogEntry[] } {
  var P = c.pursuits!, p = s.persons![role], age = lifeAgeAt(s.turn), yr = pursuitYear(p, age);
  var duo = !!o.mate && o.mate.id === def.id && way.who !== "solo", eff = worldEfficiency(c, p), lv0 = pursuitLv(p, def.id);
  var t: PursuitTurn = { xp: 0, s: {}, money: 0 }, logs: LogEntry[] = [], k: string;

  // 口子（pursuit_<线>.ts）先说
  var hooks = pursuitHooks(def.line), e0 = pursuitOf(p, def.id), own = e0 ? pursuitOwn(e0) : {}, said: ReturnType<NonNullable<PursuitHooks["round"]>> = null;
  if (hooks.round) said = hooks.round({ s: s, c: c, role: role, id: def.id, way: way, lv: lv0, age: age, duo: duo, nth: o.nth, own: own });

  // 能力值：和平常做事一样的成长规则，一个岁数里封顶
  for (k in way.stats) {
    var sk = k as "body" | "mind" | "charm", left = P.grow + P.growLv * Math.floor(lv0 / 3) - yr[sk];
    if (left <= 0.02) { t.full = true; continue; }
    var was = p.stats[sk];
    lifeApplySelf(p, (function () { var d: any = {}; d[sk] = (way.stats as any)[sk] * eff; return d; })(), growthCtx(s, c, "action", true));
    var got = Math.min(p.stats[sk] - was, left * PURSUIT_EASE); // 越靠近这个岁数的顶长得越慢：头一阵长得快，往后一直有，二十来分钟才到
    p.stats[sk] = Math.round((was + got) * 1000) / 1000;
    yr[sk] = Math.round((yr[sk] + got) * 1000) / 1000;
    if (got > 0) (t.s as any)[sk] = Math.round(got * 1000) / 1000;
  }

  // 熟练度。家里的好椅子、熟人指点一句，都在 parts.ts 的 boost 里
  var help = partBoost(s, c, role, def, way);
  if (help.x > 1 && help.by) t.by = help.by;
  t.xp = Math.round(P.round * pursuitSteep(c, def, lv0) * way.xp * help.x * eff * o.spark * (!duo ? 1 : pursuitLv(s.persons![lifeOther(role)], def.id) >= lv0 + 2 ? P.teach : P.duo) * ((said && said.made && said.made.xp) || 1) * 10) / 10 + (o.gift || 0);
  logs = logs.concat(pursuitGain(s, c, role, def, t.xp, 10, t));
  var e = pursuitCopy(pursuitOf(p, def.id) as any) as any as PursuitEntry;
  e.n = (e.n || 0) + 1;
  if (hooks.round) { var text = JSON.stringify(own); if (text.length <= PURSUIT_OWN_MAX) e.own = text; }

  // 手上那样东西
  var made: PursuitMade | null = (said && said.made) || null, mid = "", withTa = duo && !!made && !made.m; // 顺手补的那件是自己的，不算两个人的
  if (!made) {
    var m = pursuitNext(s, role, way, e, o.mate);
    if (m) {
      var n = ((e.wip && e.wip[m.id]) || 0) + 1, wip = pursuitCopy(e.wip);
      var steps = varySteps(s, c, role, def, m, (e.done && e.done[m.id]) || 0);
      if (steps && steps.length) {
        var a = Math.floor(((n - 1) * steps.length) / m.rounds), b = Math.floor((n * steps.length) / m.rounds);
        if (b > a) t.step = steps[b - 1];
      }
      if (n >= m.rounds) {
        delete wip[m.id];
        var done = pursuitCopy(e.done), nth = done[m.id] || 0;
        done[m.id] = (done[m.id] || 0) + 1;
        e.done = done;
        var told = pursuitTold(m, done[m.id]), mm = m.id;
        if ((m.again && m.after) || done[mm] === 1 && def.ways.some(function (w) { return w.makes.some(function (x) { return !!x.after && x.after.m === mm; }); })) { e.at = pursuitCopy(e.at); e.at[mm] = age; }
        made = { title: varyFill(s, c, role, m, nth, told.title), text: varyFill(s, c, role, m, nth, told.text), money: m.money, feat: told.feat, tag: m.tag, flags: told.flags, keep: m.keep };
        mid = m.id; withTa = !!m.with || duo;
        if (!m.again) lifeAddFlags(p, ["pm_" + def.id + "_" + m.id]);
      } else wip[m.id] = n;
      e.wip = wip;
    }
  }
  if (made && !mid && made.m) {
    mid = made.m;
    var had = pursuitCopy(e.done);
    had[mid] = (had[mid] || 0) + 1;
    e.done = had;
    if (e.wip && e.wip[mid]) { var rest = pursuitCopy(e.wip); delete rest[mid]; e.wip = rest; } // 从前起了个头搁着的，也算做完了
    lifeAddFlags(p, ["pm_" + def.id + "_" + mid]);
  }
  if (made) {
    e.ages = pursuitAge(e.ages, age);
    if (withTa) e.both = pursuitAge(e.both, age);
  }
  pursuitPut(p, def.id, e);
  if (made) {
    var q = Math.round(lifeClamp(28 + e.lv * 6 + Math.min(pursuitRing(c, e), 12) + (eff - 0.9) * 30 + (freeRand(s) - 0.5) * 20, 5, 100));
    if (made.flags) lifeAddFlags(p, made.flags);
    if (made.won !== false && made.keep !== false) {
      var last = s.works && s.works.length ? s.works[s.works.length - 1].id : 0;
      var work: PursuitWork = { id: last + 1, p: def.id, m: mid, by: role, with: withTa, age: age, turn: s.turn, title: made.title, q: q, at: o.at };
      if (made.tag) work.tag = made.tag;
      pursuitKeep(s, c, work);
    }
    t.made = { title: made.title, text: made.text, q: q, with: withTa };
    if (made.feat || made.keep === false) t.made.bit = true;
    if (made.won !== undefined) t.made.won = made.won;
    if (made.head) t.made.head = made.head;
    if (made.rate) t.made.rate = made.rate;
    if (made.feat) {
      var g = lifeEntry(s, "pursuit", made.text);
      g.pursuit = { role: role, id: def.id, name: def.name, work: made.title };
      s.log.push(g);
      logs.push(g);
    }
  }
  var money = way.money + ((made && made.money) || 0);
  if (money) t.money = pursuitPay(c, p, yr, def, e.lv, money);

  // 两个人做同一样：亲近
  if (duo && yr.close < P.close) {
    var bc = s.bond.close;
    lifeApplyBond(s, c, { close: 0.4 });
    yr.close = Math.round((yr.close + Math.max(0.05, s.bond.close - bc)) * 100) / 100;
  }

  // 头上冒的话：有步子、有成的就不抢话
  if (said && said.say && !(o.mute && o.mute[said.say] !== undefined)) t.say = said.say;
  else if (!o.quiet && !t.step && !t.made && !(way.near && o.alone)) { // 冲着 TA 说的话，TA 不在跟前就不说
    var green = way.lv >= 9 ? o.nth < 6 : e.lv < way.lv + 2; // 九级、十级才开的，等级再高不上去：照这回做了几轮算手生
    var says = duo && o.mate!.way !== "hear" && way.says.mate && freeRand(s) < 0.4 ? way.says.mate : green ? way.says.raw : way.says.good;
    // 近来说过的先不说；都说过了就安静着，手上的活还在动，不差这一句
    says = says.filter(function (x) { return !o.mute || o.mute[x] === undefined; });
    var echo = !says.length || (said && said.echo) || freeRand(s) < echoOdds(e.n) ? echoSay(s, c, role, def, e, age, o.mute) : null;
    if (echo) t.say = echo;
    else if (says.length) t.say = says[Math.floor(freeRand(s) * says.length)];
  }
  if (said && said.stop) t.stop = said.stop;
  return { t: t, logs: logs };
}

/** 平常日子里做了 counts 里的事：记一笔。times 是做了几遍 */
function pursuitCount(s: LifeState, c: Content, role: Role, act: Action, times: number): LogEntry[] {
  if (!c.pursuits || !(times > 0) || act.duty || act.sleep) return [];
  for (var i = 0; i < c.pursuits.list.length; i++) {
    var def = c.pursuits.list[i];
    if (def.counts.indexOf(act.id) < 0) continue;
    return pursuitGain(s, c, role, def, c.pursuits.auto * Math.min(times, 3), c.pursuits.autoTop, { xp: 0, s: {}, money: 0 });
  }
  return [];
}

/** WORLD 里的那一份：各样几级、离下一级几成、是不是岁数压着、手上那样东西做到几成 */
function pursuitView(s: LifeState, c: Content, role: Role): { [id: string]: number[] } {
  var out: { [id: string]: number[] } = {}, p = s.persons![role];
  if (!c.pursuits || !p.pursuits) return out;
  for (var i = 0; i < c.pursuits.list.length; i++) {
    var id = c.pursuits.list[i].id, e = p.pursuits[id];
    if (!e) continue;
    out[id] = [e.lv, pursuitPct(c, e), pursuitLevelOf(c, e.xp) > e.lv ? 1 : 0];
    if (e.lv >= c.pursuits.xp.length) out[id].push(pursuitRing(c, e)); // 第四格：功夫几层
  }
  return out;
}

/** 发出去的快照不带各条线自己的一格 */
function pursuitSight(persons: LifeState["persons"]): LifeState["persons"] {
  if (!persons || (!persons.qing.pursuits && !persons.mei.pursuits)) return persons;
  var out: any = {};
  for (var i = 0; i < ROLES.length; i++) {
    var p: any = pursuitCopy(persons[ROLES[i]] as any);
    if (p.pursuits) {
      var all: any = {};
      for (var k in p.pursuits) { all[k] = pursuitCopy(p.pursuits[k]); delete all[k].own; }
      p.pursuits = all;
    }
    out[ROLES[i]] = p;
  }
  return out;
}

/** 留得下来的几类：自己写的、看过的书、画、歌。下辈子碰得上的就是它们（requires.work.past） */
var PURSUIT_LAST: { [tag: string]: string } = {
  mybook: "wrote", picturebook: "wrote", poem: "wrote", book: "book", song: "song",
  crayon: "paint", pencil: "paint", water: "paint", portrait: "paint", oil: "paint", illustration: "paint",
};
/** 一世留几件 */
var PURSUIT_LEFT = 8;

/** 走完一世：挑几件记进传承，一直翻得到，下辈子还碰得上。先是两个人留得下来的各挑一件（这辈子回来找过人的排前头），剩下的给最好的 */
function pursuitCarry(s: LifeState): void {
  if (!s.works || !s.works.length || !s.persons) return;
  var lg = legacyOf(s), life = s.life || 1;
  if (lg.works && lg.works.some(function (w) { return w.life === life; })) return;
  var worth = function (w: PursuitWork): number { return w.q + (w.on ? w.on.length * 10 : 0); }, had: { [k: string]: boolean } = {};
  var rank = s.works.slice().sort(function (a, b) { return worth(b) - worth(a) || a.id - b.id; });
  var best = rank.filter(function (w) {
    var kind = PURSUIT_LAST[w.tag || ""], k = w.by + kind;
    if (!kind || had[k]) return false;
    return (had[k] = true);
  });
  best = best.concat(rank.filter(function (w) { return best.indexOf(w) < 0; })).slice(0, PURSUIT_LEFT);
  lg.works = (lg.works || []).concat(best.map(function (w) {
    var out: any = { life: life, p: w.p, by: w.by, with: w.with, name: s.persons![w.by].name, age: w.age, title: w.title, q: w.q, id: w.id, m: w.m, turn: w.turn, at: w.at };
    if (w.tag) out.tag = w.tag;
    return out;
  })).slice(-120);
}

/** 内容修复（save.ts 的 lifeRepair）：已经没有的爱好摘掉 */
function pursuitRepair(s: LifeState, c: Content, notes: string[]): void {
  for (var r = 0; r < ROLES.length && s.persons; r++) {
    var p = s.persons[ROLES[r]], all: { [id: string]: PursuitEntry } = {}, gone = false;
    if (!p || !p.pursuits) continue;
    for (var id in p.pursuits) {
      if (pursuitFind(c, id)) all[id] = p.pursuits[id];
      else { gone = true; notes.push("persons." + ROLES[r] + " 的爱好 " + id + " 已不存在，摘掉"); }
    }
    if (gone) p.pursuits = all;
  }
  if (s.works) {
    var kept = s.works.filter(function (w) { return !!pursuitFind(c, w.p); });
    if (kept.length < s.works.length) { notes.push("作品里有 " + (s.works.length - kept.length) + " 件的爱好已不存在，收走"); s.works = kept; }
  }
  freeRepair(s, c, notes);
  partRepair(s, c, notes);
}
