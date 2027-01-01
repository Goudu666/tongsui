// 能走的城里能做的事（docs/TOWN_DEEDS.md）。清单在 content/town.yaml，城图上的地点在 content/town.places.json。
// 位置一律是城图的米（actors[谁].c，city.ts）；没报过 c 的是横版，照老地图的 zone 认。

interface TownPlace { id: string; name: string; x: number; y: number; r: number; at: "out" | "in" | "top"; /** 归哪块场景，一次只装一块 */ b: string; /** 街铺到了，走得到 */ laid: boolean }
interface TownGives { body?: number; mind?: number; charm?: number; mood?: number; hunger?: number; energy?: number; money?: number; close?: number; xp?: { [id: string]: number }; flags?: string[] }
interface TownDeed {
  id: string; act: string; like: string; sec: number;
  whose?: "mine" | "theirs"; when?: [number, number]; seasons?: string[]; requires?: CueNeed; need?: CueNeed; lack?: string;
  again?: "once" | { rest?: number; age?: boolean };
  says: string[]; gives: TownGives;
  best?: { need: CueNeed; says: string[]; gives: TownGives }[];
  nth?: { n: number; says: string; gives: TownGives }[];
  two?: { says: string; close?: number };
  mark?: string; /** 坐哪儿做，false 是站着做；客户端用 */ seat?: false | [number, number, number, number];
}
interface TownThing {
  id: string; name: string; place: string; at: [number, number]; h: number; seat?: [number, number, number, number];
  spots: string[]; does: string[]; /** 点名在这儿做的做法 */ ways?: string[]; work: string[]; hires: string[]; acts: string[]; home?: string[]; deeds: TownDeed[];
}
interface TownContent { places: TownPlace[]; things: TownThing[]; folk: { [scene: string]: [number, string][] } }
interface Content { town?: TownContent }

/** 楼顶这几处，脚底下得有这么高才算在上头 */
var TOWN_TOP = 3;

/** 城图上这一点在哪个地点：圈套着圈的认小的；站在楼顶上的认楼顶。哪儿都不挨着返回 null */
function townAt(c: Content, x: number, y: number, h?: number): string | null {
  var list = c.town ? c.town.places : [], best: TownPlace | null = null, up = (h || 0) >= TOWN_TOP;
  for (var i = 0; i < list.length; i++) {
    var p = list[i], dx = p.x - x, dy = p.y - y;
    if (dx * dx + dy * dy > p.r * p.r || (p.at === "top" && !up)) continue;
    if (!best || (up && p.at === "top" && best.at !== "top") || (p.r < best.r && !(up && best.at === "top" && p.at !== "top"))) best = p;
  }
  return best ? best.id : null;
}

// ---------- 局面 ----------

/** 手上正做着的一件小事。k：deed 清单里的，act 老地图上的行动，folk 跟街坊说话，sleep 睡觉 */
interface TownAct { th: string; k: "deed" | "act" | "folk" | "sleep"; id: string; label: string; like: string; sec: number; left: number }
/** 刚做完的那一件给人看的：n 变了才是新的 */
interface TownLast {
  n: number; th: string; id: string; text: string; s: Partial<Stats>; mood?: number; xp?: { [id: string]: number };
  /** 挣了还是花了几个钱，写好的字 */
  money?: string;
  /** 练着练着升了级：[哪样, 几级] */
  lv?: [string, number][];
  /** 两个人一起做的 */
  ta?: boolean;
  /** 在墙上、树上留下的一行 */
  mark?: string; /** 坐哪儿做，false 是站着做；客户端用 */ seat?: false | [number, number, number, number];
}
interface TownState {
  /** 城里过到第几天：做完歇几天的按它数。停下来的日子过一夜、主线翻一天，都加一 */
  day: number;
  /** 座位上有真人的是哪几个（room_free.ts 每跳报） */
  here?: Role[];
  who: { [R in Role]?: TownAct };
  last: { [R in Role]?: TownLast };
  /** 刚做完那件是多少秒以前 */
  ago: { [R in Role]?: number };
  /** 今天做了几回，键是 角色.哪件 */
  today: { [key: string]: number };
  /** 上回做是第几天（rest）或几岁（age），键是 角色.哪件。只记要歇的那些 */
  on: { [key: string]: number };
  /** 停下来的那一天里钟走到了几点 [哪一天, 几点]：接着过的时候钟从这儿往后走，不往回拨 */
  clk?: [number, number];
  /** 留在东西上的一行行字 */
  marks: { [thing: string]: { t: string; age: number }[] };
  /** 这会儿在哪个地点，几时算过一回「去过」 */
  at: { [R in Role]?: { p: string; m: number } };
  /** 攒着的零头：长大以后一瓶汽水只值几厘，够一角了再动兜里的 */
  coin: { [R in Role]?: number };
}
interface LifeState { town?: TownState }
interface FreeDoing { /** 在城里哪样东西跟前做（town.yaml 的 id） */ town?: string; /** 在路上多久了（秒） */ road?: number }

/** 够得着：离那样东西多远（米）能动手；做爱好的走到这么近就算到了 */
var TOWN_REACH = 14;
var TOWN_THERE = 7;
/** 走了这么多秒还没到，就当到了：人被什么绊住了，别让 TA 一直走 */
var TOWN_ROAD = 45;
/** 两个人隔这么近算一起；前后差这么多秒做完同一件也算 */
var TOWN_NEAR = 12;
var TOWN_SAME = 15;
/** 你走出这么远，电脑陪着的那个就撂下手上的跟上来 */
var TOWN_FOLLOW = 30;
/** 一天里头几回给足，往后只剩一点高兴 */
var TOWN_FULL = 2;
var TOWN_LESS = 0.3;
/** 隔这么多分钟再来，算又去过一回 */
var TOWN_VISIT = 15;
/** 一样东西上最多留几行字 */
var TOWN_MARKS = 6;
/** 一个岁数里零活最多挣多少（小时候的块） */
var TOWN_PAY = 6;
/** 天黑到天亮：到了第二天 06:30 还没睡，日子照翻 */
var TOWN_DAWN = 1440 + 390;
/** 这个钟点以后睡下就到天亮；早于它是眯一会儿 */
var TOWN_BED = 1200;

function townOf(s: LifeState): TownState {
  if (!s.town) s.town = { day: 1, who: {}, last: {}, ago: {}, today: {}, on: {}, marks: {}, at: {}, coin: {} };
  return s.town;
}

/** 在能走的城里：有人报过城图上的位置 */
function townOn(s: LifeState, c: Content): boolean {
  var w = s.world;
  return !!c.town && !!w && ROLES.some(function (r) { return !!w!.actors[r] && !!w!.actors[r]!.c; });
}

/** 走着玩的人到不到得了那个老地点：街铺到了的才算。横版的哪儿都到得了。早上排事的时候人还没报位置，照 s.city 记的认 */
function townWalks(s: LifeState, c: Content, zone: string): boolean {
  if (!c.town || (!townOn(s, c) && !(s.city && s.city.area))) return true;
  return c.town.places.some(function (p) { return p.id === zone && p.laid; });
}

function townThing(c: Content, id: string | null | undefined): TownThing | null {
  var list = c.town && id ? c.town.things : [];
  for (var i = 0; i < list.length; i++) if (list[i].id === id) return list[i];
  return null;
}

function townDeed(th: TownThing | null, id: string): TownDeed | null {
  return (th && th.deeds.filter(function (d) { return d.id === id; })[0]) || null;
}

/** 离那样东西多远；没报过位置是无穷远。楼顶上的东西，人也得在楼顶上 */
function townDist(s: LifeState, role: Role, th: TownThing): number {
  var a = s.world && s.world.actors[role], p = a && a.c;
  if (!p || Math.abs(p[2] - th.h) > TOWN_TOP) return Infinity;
  return Math.sqrt((p[0] - th.at[0]) * (p[0] - th.at[0]) + (p[1] - th.at[1]) * (p[1] - th.at[1]));
}

function townBeside(s: LifeState): boolean {
  var d = cityGap(s);
  return d !== null && d <= TOWN_NEAR && s.persons!.qing.alive && s.persons!.mei.alive;
}

/** 座位上没有真人的那个：电脑陪着的 */
function townPal(s: LifeState, role: Role): boolean {
  var h = s.town && s.town.here;
  return !!h && h.length > 0 && h.indexOf(role) < 0;
}

/** 这会儿几点（分钟）。停下来的日子过了半夜接着往上加 */
function townMin(s: LifeState): number {
  return s.free ? s.free.min : Math.max(s.world!.minute, townClk(s));
}

/** 今天在街上钟已经走到几点了。没在街上停过是 0 */
function townClk(s: LifeState): number {
  var k = s.town && s.town.clk;
  return k && k[0] === s.turn ? k[1] : 0;
}

/** 街上耽搁的是今天的工夫：记住钟走到了几点。过了夜的是多出来的日子，钟照旧回到停下来的那一刻 */
function townKeepClk(s: LifeState, f: FreeState): void {
  if (f.day === 1) townOf(s).clk = [s.turn, Math.floor(Math.min(f.min, SLOTS[SLOTS.length - 1][1] - 1))];
  else if (s.town) delete s.town.clk;
}

/** 这一段的钟点在街上已经走过去了：没什么可再定的 */
function townLate(s: LifeState): boolean {
  return !s.free && !!s.world && townClk(s) >= SLOTS[s.world.slot][1];
}

var TOWN_SLOT_IDS = ["morning", "am", "pm", "evening", "night"];
/** 几点的街坊、几点开门的店：一天从 06:30 起，后半夜算在头一天里 */
function townSlot(s: LifeState): string {
  return TOWN_SLOT_IDS[worldSlotAt(Math.max(390, townMin(s)))];
}

// ---------- 谁家、谁在 ----------

function townHome(s: LifeState, c: Content, role: Role, th: TownThing): boolean {
  return !!th.home && th.home.indexOf(worldHomeBed(s, c, role).scene) >= 0;
}

/** 这会儿街坊们各站在哪样东西跟前。给了 work 就顺便写上各在做什么动作 */
function townFolk(s: LifeState, c: Content, work?: { [who: string]: string }): { [who: string]: string } {
  var f = s.folk, out: { [who: string]: string } = {}, slot = townSlot(s);
  if (!f || !c.folk || !c.town) return out;
  folkDefs(c).forEach(function (def) {
    var life = f!.who[def.id];
    if (!life || !folkHere(life)) return;
    for (var i = 0; i < def.days.length; i++) {
      var d = def.days[i];
      if (d.slots.indexOf(slot) < 0 || !folkMeets(life, d, f!.age)) continue;
      var rows = (d.map && c.town!.folk[d.map]) || [], best = "", bd = Infinity;
      rows.forEach(function (r) { var x = Math.abs(r[0] - (d.at || 0)); if (x < bd) { bd = x; best = r[1]; } });
      if (best) out[def.id] = best;
      if (best && work && d.work) work[def.id] = d.work;
      return;
    }
  });
  return out;
}

// ---------- 能做什么 ----------

/** 跟前能做的一样。k：deed / act / folk / sleep 是做一下的，do 是一直做下去的（爱好、上班），hire 是去那一行干 */
interface TownOffer { k: TownAct["k"] | "do" | "hire"; id: string; way?: string; label: string; /** 做不了，差什么 */ lack?: string; lv?: number; /** TA 正做着这样 */ ta?: boolean; /** 头一回 */ fresh?: boolean; w: number }

/** 这件小事这会儿摆不摆出来：藏着的条件、钟点、季节、歇够了没有 */
function townShown(s: LifeState, c: Content, role: Role, th: TownThing, d: TownDeed): boolean {
  var m = Math.max(390, townMin(s)), key = role + "." + d.id, t = s.town;
  if (d.whose && townHome(s, c, role, th) !== (d.whose === "mine")) return false;
  if (d.when && (m < d.when[0] || m >= d.when[1])) return false;
  if (d.seasons && !roamSeason(s, d)) return false;
  if (!cueFits(s, c, role, d.requires)) return false;
  if (d.again === "once") return cityCount(s, d.id, role) === 0;
  var was = t ? t.on[key] : undefined;
  if (d.again && was !== undefined) {
    if (d.again.rest && t!.day - was < d.again.rest) return false;
    if (d.again.age && was === lifeAgeAt(s.turn)) return false;
  }
  return true;
}

/** 老地图上的行动，搬到街上做一下。hide：跟这个人没关系，不摆 */
function townActCant(s: LifeState, c: Content, role: Role, act: Action): { hide?: boolean; lack?: string } {
  var rq = act.requires || {}, p = s.persons![role], age = lifeAgeAt(s.turn), m = townMin(s);
  if (act.duty || act.sleep || act.puppet) return { hide: true };
  if ((rq.minAge !== undefined && age < rq.minAge) || (rq.maxAge !== undefined && age > rq.maxAge)) return { hide: true };
  if (!lifeHasAll(p.flags, rq.flags) || !lifeHasNone(p.flags, rq.notFlags)) return { hide: true };
  if (act.kid || rq.kidAge) { var k = kidAgeFor(s, role); if (k === null || (rq.kidAge && (k < rq.kidAge[0] || k > rq.kidAge[1]))) return { hide: true }; }
  if (rq.home && rq.home.some(function (x) { return !homeHas(p, x); })) return { hide: true };
  if (rq.hours && (m < rq.hours[0] || m >= rq.hours[1])) return { hide: true };
  if (act.id === "letter" && (!postApart(s, c, role) || postWroteToday(s, role))) return { hide: true };
  if (act.buys && homeCantBuy(s, c, role, null, act)) return { hide: true };
  if (act.learns) { var no = skillCant(s, c, role, act); if (no) return skillHas(p, act.learns) ? { hide: true } : { lack: no }; }
  if (act.money < 0 && p.money < -act.money) return { lack: "要 " + moneyText(-act.money, moneyGrown(s)) };
  return {};
}

/** 这种做法能不能在这样东西跟前做 */
function townHosts(s: LifeState, c: Content, role: Role, th: TownThing, def: PursuitDef, way: PursuitWay): boolean {
  var mine = townHome(s, c, role, th);
  if (th.home && !mine) return false; // 别人家门口，进不去
  if (def.line === "folk") return townFolk(s, c)[way.id.split("_")[1]] === th.id;
  if (th.ways && th.ways.indexOf(way.id) >= 0) return true;
  if (th.does.indexOf(def.id) < 0 && th.work.indexOf(def.id) < 0) return false;
  if (way.anywhere || th.work.indexOf(def.id) >= 0) return true;
  if (way.spots.some(function (x) { return th.spots.indexOf(x) >= 0; })) return true;
  return mine && way.spots.some(function (x) { var sp = palSpotOf(c, x); return !!sp && th.home!.indexOf(sp.scene) >= 0; });
}

/** 一样爱好在这儿：会的里头最靠上的那种；一种都不会就给头一种，写着差什么 */
function townPursuit(s: LifeState, c: Content, role: Role, th: TownThing, def: PursuitDef): TownOffer | null {
  var age = lifeAgeAt(s.turn), best: PursuitWay | null = null, shut: PursuitWay | null = null, p = s.persons![role], no = "";
  if (age < def.ages[0] || age > def.ages[1] || !pursuitMeets(p, age, def.requires)) return null;
  for (var i = 0; i < def.ways.length; i++) {
    var w = def.ways[i];
    if (w.near || w.who === "duo" || !townHosts(s, c, role, th, def, w)) continue;
    var cant = pursuitCant(s, c, role, def, w);
    if (!cant) { if (!best || w.lv >= best.lv) best = w; }
    else if (!shut || w.lv < shut.lv) { shut = w; no = cant; }
  }
  var way = best || shut, ta = s.free && s.free.who[lifeOther(role)];
  if (!way) return null;
  var o: TownOffer = { k: "do", id: def.id, way: way.id, label: def.line === "work" ? "上班：" + way.name : def.line === "folk" ? way.name : def.name + "：" + way.name, lv: pursuitLv(p, def.id), w: 20 + pursuitLv(p, def.id) };
  if (!best) { o.lack = no; o.w = 1; }
  if (ta && ta.id === def.id && townBeside(s)) { o.ta = true; o.w += 60; }
  return o;
}

/** 跟前这样东西，这个人这会儿能做的，要紧的在前。灰着的最多留一件 */
function townOffers(s: LifeState, c: Content, role: Role, th: TownThing): TownOffer[] {
  var out: TownOffer[] = [], p = s.persons![role], age = lifeAgeAt(s.turn), mine = townHome(s, c, role, th), ta = s.town && s.town.who[lifeOther(role)];
  th.deeds.forEach(function (d) {
    if (!townShown(s, c, role, th, d)) return;
    var o: TownOffer = { k: "deed", id: d.id, label: d.act, w: 40 }, n = cityCount(s, d.id, role), today = s.town ? s.town.today[role + "." + d.id] || 0 : 0;
    if (!n) { o.fresh = true; o.w += 20; }
    o.w -= today * 12;
    if (ta && ta.id === d.id) { o.ta = true; o.w += 60; }
    if (!cueFits(s, c, role, d.need)) { o.lack = cueLack(s, c, role, d.need); o.w = 3; }
    else if ((d.gives.money || 0) < 0 && townPurse(s, role) < -d.gives.money!) { o.lack = "兜里没钱"; o.w = 2; }
    out.push(o);
  });
  var folk = townFolk(s, c);
  for (var who in folk) {
    if (folk[who] !== th.id) continue;
    var def = folkFind(c, who)!, call = s.town ? s.town.today[role + ".chat_" + who] || 0 : 0;
    out.push({ k: "folk", id: who, label: "跟" + def.name + "说话", w: 56 - call * 25 });
  }
  if (!th.home || mine) {
    var my = careerOf(c, p, age);
    c.pursuits!.list.forEach(function (def) {
      if (def.line === "work" ? my.id !== def.id || th.work.indexOf(def.id) < 0 : def.line === "folk" ? th.does.indexOf("visit") < 0 : th.does.indexOf(def.id) < 0 && !(th.ways && def.ways.some(function (w) { return th.ways!.indexOf(w.id) >= 0; }))) return;
      var o = townPursuit(s, c, role, th, def);
      if (!o) return;
      if (def.line === "work") o.w += 25;
      out.push(o);
    });
    th.hires.forEach(function (id) {
      if (my.id === id || my.why === "small" || my.why === "study") return;
      var no = careerCant(s, c, role, id), d = pursuitFind(c, id);
      if (d && age < JOB_OFF.age) out.push(no ? { k: "hire", id: id, label: "来干" + d.name, lack: no, w: 2 } : { k: "hire", id: id, label: "来干" + d.name, w: my.why === "none" ? 30 : 5 });
    });
    th.acts.forEach(function (id) {
      var act = worldFindAction(c, id), no = townActCant(s, c, role, act), n = s.town ? s.town.today[role + "." + id] || 0 : 0;
      if (no.hide) return;
      var o: TownOffer = { k: "act", id: id, label: act.label, w: 30 - n * 12 };
      if ((act.needs.hunger || 0) > 0) o.w = p.needs.hunger < 40 ? 70 : p.needs.hunger >= 90 ? 0 : 22; // 饿了先看见吃的
      if (ta && ta.id === id) { o.ta = true; o.w += 60; }
      if (no.lack) { o.lack = no.lack; o.w = 1; }
      out.push(o);
    });
  }
  if (mine) out.push({ k: "sleep", id: "sleep", label: townMin(s) >= TOWN_BED ? "回屋睡觉" : "回屋眯一会儿", w: townMin(s) >= 1320 || p.needs.energy < 25 ? 80 : townMin(s) >= TOWN_BED ? 35 : p.needs.energy < 50 ? 25 : 2 });
  out.sort(function (a, b) { return (a.lack ? 1 : 0) - (b.lack ? 1 : 0) || b.w - a.w; });
  var grey = 0;
  return out.filter(function (o) { return !o.lack || ++grey <= 2; });
}

// ---------- 做 ----------

/** 兜里有多少，按清单上写钱的口径：小时候的块。长大以后清单上一块当十块花，兜里一份是 MONEY_YEAR 块 */
function townPurse(s: LifeState, role: Role): number {
  var m = s.persons![role].money + ((s.town && s.town.coin[role]) || 0);
  return moneyGrown(s) ? (m * MONEY_YEAR) / 10 : m;
}

/** 清单上的钱进出兜里。零头攒着，够一角再动。返回写给人看的字 */
function townMoney(s: LifeState, c: Content, role: Role, v: number): string {
  var t = townOf(s), p = s.persons![role], grown = moneyGrown(s), unit = grown ? (v * 10) / MONEY_YEAR : v;
  if (v > 0) {
    var yr = pursuitYear(p, lifeAgeAt(s.turn)), had = (yr.pay || {}).town || 0, got = Math.min(unit, Math.max(0, TOWN_PAY - had));
    if (got <= 0) return "";
    yr.pay = yr.pay || {};
    yr.pay.town = Math.round((had + got) * 1000) / 1000;
    unit = got;
  }
  var sum = Math.round(((t.coin[role] || 0) + unit) * 1000) / 1000, whole = (sum < 0 ? -1 : 1) * Math.floor(Math.abs(sum) * 10 + 1e-6) / 10, coin: any = {};
  for (var r in t.coin) coin[r] = (t.coin as any)[r];
  coin[role] = Math.round((sum - whole) * 1000) / 1000;
  t.coin = coin;
  p.money = Math.max(0, Math.round((p.money + whole) * 10) / 10);
  var y = Math.round(Math.abs(grown ? unit * MONEY_YEAR : unit) * 10) / 10;
  return (v > 0 ? "挣了 " : "花了 ") + (y < 1 ? Math.round(y * 10) + " 毛" : y + " 块");
}

/** 停了手上的小事 */
function townDrop(s: LifeState, role: Role): void {
  if (s.town && s.town.who[role]) s.town.who = townWith(s.town.who, role, null);
}

function townWith<T>(was: { [R in Role]?: T }, role: Role, v: T | null): { [R in Role]?: T } {
  var out: { [R in Role]?: T } = {}, you = lifeOther(role);
  if (was[you] !== undefined) out[you] = was[you];
  if (v !== null) out[role] = v;
  return out;
}

/** 动手做跟前的一件。做不了返回原因。pal：电脑陪着的那个，不用真走到 */
function townStart(s: LifeState, c: Content, role: Role, th: TownThing | null, k: string, id: string, pal?: boolean): string | null {
  var no = freeCant(s, c, role);
  if (no) return no;
  if (!th) return "这儿没有这样东西";
  if (!pal && townDist(s, role, th) > TOWN_REACH) return "走近一点";
  var age = lifeAgeAt(s.turn), a: TownAct, p = s.persons![role];
  if (k === "deed") {
    var d = townDeed(th, id);
    if (!d || !townShown(s, c, role, th, d)) return "这会儿不行";
    if (!cueFits(s, c, role, d.need)) return d.lack && cityTellOnce(s, d.id) ? d.lack : "差着呢：" + cueLack(s, c, role, d.need);
    if ((d.gives.money || 0) < 0 && townPurse(s, role) < -d.gives.money!) return "摸了摸兜，钱不够";
    a = { th: th.id, k: "deed", id: id, label: d.act, like: d.like, sec: d.sec, left: d.sec };
  } else if (k === "act") {
    if (th.acts.indexOf(id) < 0) return "这儿没有这件事";
    if (th.home && !townHome(s, c, role, th)) return "这是别人家";
    var act = worldFindAction(c, id), cant = townActCant(s, c, role, act), sec = Math.round(lifeClamp(act.minutes / 12, 3, 9));
    if (cant.hide || cant.lack) return cant.lack || "这会儿不行";
    a = { th: th.id, k: "act", id: id, label: act.label, like: id, sec: sec, left: sec };
  } else if (k === "folk") {
    if (townFolk(s, c)[id] !== th.id) return "人刚走开";
    a = { th: th.id, k: "folk", id: id, label: "跟" + folkFind(c, id)!.name + "说话", like: "chat", sec: 5, left: 5 };
  } else if (k === "sleep") {
    if (!townHome(s, c, role, th)) return "这不是你的家";
    a = { th: th.id, k: "sleep", id: "sleep", label: "睡着了", like: "sleep", sec: 12, left: 12 };
  } else return "没有这回事";
  freeStart(s, c);
  if (!s.free!.night && s.free!.who[role]) freeStop(s, role);
  if (!pal) s.free!.off = freeOffWith(s.free!, role, true);
  var t = townOf(s);
  t.who = townWith(t.who, role, a);
  if (pal) townGoes(s, role, th);
  // 电脑陪着的就在跟前、手上没事：两个人做才有意思的，一块儿来
  var you = lifeOther(role);
  if (!pal && k === "deed" && townPal(s, you) && freeAlive(s, you) && !t.who[you] && !s.free!.who[you] && townBeside(s) && townDeed(th, id)!.two) townStart(s, c, you, th, k, id, true);
  return null;
}

/** 电脑陪着的那个挪到东西跟前：城图上的位置由规则说，画面上走过去归客户端 */
function townGoes(s: LifeState, role: Role, th: TownThing): void {
  var a = s.world!.actors[role], side = role === "mei" ? 1.1 : -1.1;
  if (a) a.c = [cityRound(th.at[0] + side), th.at[1], th.h, 0];
}

function townSaid(s: LifeState, role: Role, id: string, says: string[]): string {
  return says[cityCount(s, id, role) % says.length];
}

/** 给这一下该给的。full 是今天头几回。能力值和停下来练的合着封顶，攒不出第二条路 */
function townGive(s: LifeState, c: Content, role: Role, g: TownGives, full: boolean, out: TownLast, logs: LogEntry[], units?: boolean): void {
  var p = s.persons![role], age = lifeAgeAt(s.turn), yr = pursuitYear(p, age), P = c.pursuits!, eff = worldEfficiency(c, p), k: string, x = full ? 1 : TOWN_LESS;
  if (full) for (var i = 0; i < 3; i++) {
    var sk = (["body", "mind", "charm"] as ("body" | "mind" | "charm")[])[i], v = g[sk], left = P.grow - yr[sk];
    if (!v || left <= 0.02) continue;
    var was = p.stats[sk], d: any = {};
    d[sk] = v * eff;
    lifeApplySelf(p, d, growthCtx(s, c, "action", true));
    var got = Math.min(p.stats[sk] - was, left * 0.25);
    p.stats[sk] = Math.round((was + got) * 1000) / 1000;
    yr[sk] = Math.round((yr[sk] + got) * 1000) / 1000;
    if (got > 0) out.s[sk] = Math.round(((out.s[sk] || 0) + got) * 1000) / 1000;
  }
  lifeApplySelf(p, { mood: (g.mood || 0) * x, hunger: g.hunger || 0, energy: g.energy || 0 });
  if (g.mood) out.mood = Math.round((out.mood || 0) + g.mood * x);
  if (g.money && (g.money < 0 || full)) {
    if (units) { // 老行动写的是兜里的份
      if (g.money > 0) out.money = townMoney(s, c, role, moneyGrown(s) ? (g.money * MONEY_YEAR) / 10 : g.money);
      else { p.money = Math.max(0, Math.round((p.money + g.money) * 10) / 10); out.money = "花了 " + moneyText(-g.money, moneyGrown(s)); }
    } else out.money = townMoney(s, c, role, g.money);
  }
  if (full) for (k in g.xp || {}) {
    var def = pursuitFind(c, k);
    if (!def || age < def.ages[0] || age > def.ages[1]) continue;
    var t: PursuitTurn = { xp: 0, s: {}, money: 0 };
    logs.push.apply(logs, pursuitGain(s, c, role, def, g.xp![k], P.autoTop, t));
    var xp = pursuitCopy(out.xp);
    xp[k] = (xp[k] || 0) + g.xp![k];
    out.xp = xp;
    if (t.lv) out.lv = (out.lv || []).concat([[k, t.lv]]);
  }
  if (g.flags) lifeAddFlags(p, g.flags);
  if (g.close && full) townClose(s, c, role, g.close);
}

/** 亲近一个岁数里也有个顶，跟停下来练的合着算 */
function townClose(s: LifeState, c: Content, role: Role, v: number): void {
  var yr = pursuitYear(s.persons![role], lifeAgeAt(s.turn)), was = s.bond.close;
  if (yr.close >= c.pursuits!.close) return;
  lifeApplyBond(s, c, { close: v });
  yr.close = Math.round((yr.close + Math.max(0.05, s.bond.close - was)) * 100) / 100;
}

/** 这件是不是两个人一块儿做的：TA 正做着同一件，或者刚做完，又在跟前 */
function townBoth(s: LifeState, role: Role, id: string): boolean {
  var t = s.town!, you = lifeOther(role), o = t.who[you], l = t.last[you];
  return townBeside(s) && ((!!o && o.id === id) || (!!l && l.id === id && (t.ago[you] || 0) <= TOWN_SAME));
}

/** 做完了一件 */
function townDone(s: LifeState, c: Content, role: Role, a: TownAct): LogEntry[] {
  var t = s.town!, key = role + "." + (a.k === "folk" ? "chat_" : "") + a.id, n = (t.today[key] || 0) + 1, full = n <= TOWN_FULL, logs: LogEntry[] = [], th = townThing(c, a.th), p = s.persons![role];
  var was = t.last[role], out: TownLast = { n: (was ? was.n : 0) + 1, th: a.th, id: a.id, text: "", s: {} }, both = townBoth(s, role, a.id);
  t.who = townWith(t.who, role, null);
  var today = pursuitCopy(t.today);
  today[key] = n;
  t.today = today;
  if (a.k === "deed") {
    var d = townDeed(th, a.id);
    if (!d) return logs;
    var best = (d.best || []).filter(function (b) { return cueFits(s, c, role, b.need); })[0], nth = cityCount(s, d.id, role) + 1, at = (d.nth || []).filter(function (x) { return x.n === nth; })[0];
    out.text = at ? at.says : both && d.two && nth % 2 === 1 ? d.two.says : townSaid(s, role, d.id, best ? best.says : d.says);
    townGive(s, c, role, best ? best.gives : d.gives, full, out, logs);
    if (at) townGive(s, c, role, at.gives, true, out, logs);
    if (both) { out.ta = true; if (d.two && d.two.close && full) townClose(s, c, role, d.two.close); }
    if (d.again && typeof d.again === "object") { var on = pursuitCopy(t.on); on[key] = d.again.age ? lifeAgeAt(s.turn) : t.day; t.on = on; }
    if (d.mark && (nth === 1 || (d.again && typeof d.again === "object"))) {
      var line = d.mark!.split("{me}").join(p.name).split("{ta}").join(s.persons![lifeOther(role)].name).split("{age}").join(String(lifeAgeAt(s.turn))).split("{n}").join(String(nth));
      var all = pursuitCopy(t.marks), had = all[a.th] || [];
      if (!had.some(function (m) { return m.t === line; })) {
        // 头一行总留着：小时候刻的那道，老了还在
        all[a.th] = (had.length >= TOWN_MARKS ? [had[0]].concat(had.slice(2)) : had).concat([{ t: line, age: lifeAgeAt(s.turn) }]);
        t.marks = all;
        out.mark = line;
      }
    }
    cityDid(s, role, d.id);
  } else if (a.k === "act") logs = townActed(s, c, role, worldFindAction(c, a.id), full, both, out);
  else if (a.k === "folk") townChat(s, c, role, a.id, full, out);
  else { // 眯了一会儿
    lifeApplySelf(p, { energy: 40, mood: 4 });
    partRest(s, c, role, "sit");
    out.text = "眯了一会儿，窗帘那边还亮着。";
  }
  t.last = townWith(t.last, role, out);
  t.ago = townWith(t.ago, role, 0);
  return logs;
}

/** 老行动做了一回 */
function townActed(s: LifeState, c: Content, role: Role, act: Action, full: boolean, both: boolean, out: TownLast): LogEntry[] {
  var logs: LogEntry[] = [], p = s.persons![role], g: TownGives = { mood: act.needs.mood || 0, hunger: act.needs.hunger || 0, energy: act.needs.energy || 0, money: act.money }, k: string;
  for (k in act.stats) (g as any)[k] = (act.stats as any)[k];
  townGive(s, c, role, g, full, out, logs, true);
  out.text = both && act.together ? townTogether(s, act) : act.label + "，做完了。";
  if (both && act.together) { out.ta = true; if (full) townClose(s, c, role, (act.together.bond as any).close || 0.5); lifeApplySelf(p, { mood: act.together.needs.mood || 0 }); cityDid(s, role, act.id); }
  if (act.kid && full) { var kid = kidOf(s, role); if (kid) kidGrow(s, c, kid, act.kid); }
  if (act.id === "letter") { postWrite(s, c, role); out.text = "信投进去了，听见落到底的一声。"; }
  if (act.buys) { var bought = homeBuy(s, c, role, act); if (bought) { logs.push(bought); out.text = bought.text; } }
  if (full) {
    var w: any = act.learns ? skillStep(s, c, role, act, 1) : circleWalk(c, p, act, 1);
    if (w && w.tp) out.text = act.label + "，第 " + Math.floor(w.tp[0]) + " 回，要 " + w.tp[1] + " 回。";
    if (w && w.tie) out.text = act.learns ? "学会了：" + w.tie.l + "。" : "往后，" + w.tie.l + "。";
    if (w && w.log) logs.push(w.log);
  }
  return logs;
}

/** 搭伴那一句：挑这个岁数能说的，一回换一句 */
function townTogether(s: LifeState, act: Action): string {
  var age = lifeAgeAt(s.turn), says = (act.together!.text ? [act.together!.text] : []).concat((act.together!.more || []).filter(function (l) { return age >= (l.from || 0) && age <= (l.to || 999); }).map(function (l) { return l.text; }));
  return says.length ? says[cityCount(s, act.id) % says.length] : "你们一起" + act.label + "。";
}

/** 跟街坊说话：说一句，熟一点 */
function townChat(s: LifeState, c: Content, role: Role, who: string, full: boolean, out: TownLast): void {
  var f = s.folk, def = folkFind(c, who), life = f && f.who[who], id = "chat_" + who;
  if (!f || !def || !life) { out.text = "人走开了。"; return; }
  var tie = f.tie[role][who], leak = tie && !tie.cold ? folkLeak(s, c, role, def) : null, can = def.says.filter(function (x) { return folkMeets(life!, x, f!.age) && (!x.mem || lifeHasFlag(s.persons![role], "fk_" + who + "_" + x.mem)); });
  if (leak) folkTold(s, role, who, leak.key);
  var text = tie && tie.cold ? "" : leak ? leak.text : can.length ? can[cityCount(s, id, role) % can.length].text : "";
  out.text = text ? def.name + "：「" + text + "」" : tie && tie.cold ? def.name + "看了你一眼，没接话。" : def.name + "冲你点了点头。";
  folkNearCapped(s, c, role, who, full ? c.folk!.call : 0.2);
  lifeApplySelf(s.persons![role], { mood: full ? 5 : 1 });
  out.mood = full ? 5 : 1;
  cityDid(s, role, id);
}

// ---------- 爱好、上班 ----------

/** 一样爱好在城里哪儿做：说好了哪样东西就在那儿；正做着的那处还做得了就不挪；再没有就最近的。sp 是老点位，作品上记的、旧画面照它 */
function townPlace(s: LifeState, c: Content, role: Role, way: PursuitWay, want?: string | null): { sp: string | null; to: [number, number]; town?: string } | null {
  var def = c.pursuits!.list.filter(function (d) { return d.ways.indexOf(way) >= 0; })[0], a = s.world!.actors[role]!, now = s.free && s.free.who[role], best: TownThing | null = null, bd = Infinity;
  if (!def) return null;
  c.town!.things.forEach(function (th) {
    if (!townHosts(s, c, role, th, def, way)) return;
    var p = a.c, d = th.id === want ? -2 : now && now.town === th.id ? -1 : p ? Math.sqrt((p[0] - th.at[0]) * (p[0] - th.at[0]) + (p[1] - th.at[1]) * (p[1] - th.at[1])) + (Math.abs(p[2] - th.h) > TOWN_TOP ? 60 : 0) : 500;
    if (d < bd) { bd = d; best = th; }
  });
  if (!best) return way.anywhere ? { sp: null, to: [a.x, a.y] } : null;
  var th = best as TownThing, sp = way.spots.filter(function (x) { return th.spots.indexOf(x) >= 0; })[0] || th.spots[0], at = sp ? palSpotOf(c, sp) : null;
  return { sp: at ? at.id : null, to: at ? [at.at[0], at.at[1]] : [a.x, a.y], town: th.id };
}

/** 往那样东西走着：到了没有。人自己在画面上走，这边只看报上来的位置 */
function townArrive(s: LifeState, c: Content, role: Role, d: FreeDoing, sec: number): boolean {
  var th = townThing(c, d.town), a = s.world!.actors[role]!;
  if (th) {
    d.road = (d.road || 0) + sec;
    if (townPal(s, role)) { if (d.road < 3) return false; townGoes(s, role, th); }
    else if (townDist(s, role, th) > TOWN_THERE && d.road < TOWN_ROAD) return false;
  }
  delete d.road;
  a.x = d.to[0];
  a.y = d.to[1];
  return true;
}

// ---------- 钟 ----------

/** 现实里一秒过几分钟：都闲着慢慢走，一个人忙快一点，都忙着才照点的快慢 */
function townPace(s: LifeState, speed: number): number {
  var here = (s.town && s.town.here) || [], busy = here.filter(function (r) { return !!s.free!.who[r] && s.free!.who[r]!.st !== "go"; }).length;
  return !busy ? 1 : busy >= here.length ? speed : Math.min(speed, 2);
}

/** 天亮了还没睡的：日子照翻，手上的接着做 */
function townRoll(s: LifeState, c: Content): LogEntry[] {
  var f = s.free!;
  f.day++;
  f.min = FREE_DAWN;
  sportDawn(s, c);
  ROLES.forEach(function (r) { if (freeAlive(s, r)) lifeApplySelf(s.persons![r], { energy: -20 }); });
  return partDawn(s, c);
}

/** 都睡下了，就到天亮 */
function townAsleep(s: LifeState): boolean {
  var t = s.town, f = s.free!;
  if (!t || f.night > 0 || f.min < TOWN_BED) return false;
  var here = (t.here || []).filter(function (r) { return freeAlive(s, r); });
  return here.length > 0 && here.every(function (r) { return !!t!.who[r] && t!.who[r]!.k === "sleep"; });
}

/** 电脑陪着的那个手空着：看看你跟前有什么，顺手做一件。没有合适的返回 false，去做爱好；true 是这一阵先不用挑 */
function townSpare(s: LifeState, c: Content, role: Role): boolean {
  var you = lifeOther(role), list: { th: TownThing; d: TownDeed; v: number }[] = [], busy = !!s.free!.who[you] || !!s.town!.who[you];
  if (freeRand(s) < (busy ? 0.3 : 0.75)) return !busy; // 你还在走，TA 多半就跟着走
  c.town!.things.forEach(function (th) {
    if (townDist(s, you, th) > 22) return;
    th.deeds.forEach(function (d) {
      if ((d.gives.money || 0) < 0 || !townShown(s, c, role, th, d) || !cueFits(s, c, role, d.need)) return;
      list.push({ th: th, d: d, v: freeRand(s) - (s.town!.today[role + "." + d.id] || 0) * 0.5 });
    });
  });
  list.sort(function (a, b) { return b.v - a.v; });
  return list.length > 0 && list[0].v > 0 && !townStart(s, c, role, list[0].th, "deed", list[0].d.id, true);
}

/** 手上正做着，人却走远了。电脑陪着的那个：你走远了 TA 就跟上来 */
function townLeft(s: LifeState, c: Content, role: Role, th: string): boolean {
  var t = townThing(c, th), gap = cityGap(s);
  return townPal(s, role) ? gap !== null && gap > TOWN_FOLLOW : !!t && townDist(s, role, t) > TOWN_REACH + 4;
}

function townTick(s: LifeState, c: Content, sec: number, min: number): LogEntry[] {
  var t = s.town, logs: LogEntry[] = [];
  if (!t || !s.free || !townOn(s, c)) return logs;
  for (var i = 0; i < ROLES.length; i++) {
    var r = ROLES[i], a = t.who[r], actor = s.world!.actors[r], f = s.free.who[r];
    if (!actor || !freeAlive(s, r)) continue;
    if (t.ago[r] !== undefined) t.ago[r] = t.ago[r]! + sec;
    if (s.free.night > 0) continue;
    if (a) {
      if (townLeft(s, c, r, a.th)) { townDrop(s, r); continue; }
      a.left = Math.max(0, a.left - sec);
      // 晚上睡下的等另一个也睡下；等不来，睡够了自己醒
      if (a.left <= 0) logs = logs.concat(townDone(s, c, r, a));
    } else if (f) {
      if (f.town && f.st !== "go" && townLeft(s, c, r, f.town)) freeStop(s, r);
    } else {
      lifeApplySelf(s.persons![r], { hunger: (-4 * min) / 60, energy: (-2.5 * min) / 60 });
      var ta = s.world!.actors[lifeOther(r)];
      if (townPal(s, r) && ta && ta.c) actor.c = [cityRound(ta.c[0] + 1.2), ta.c[1], ta.c[2], ta.c[3]]; // 手空着就跟在旁边
    }
    if (!actor.c) continue;
    var p = townAt(c, actor.c[0], actor.c[1], actor.c[2]), now = (t.day - 1) * 1440 + s.free.min, was = t.at[r];
    if (p && (!was || was.p !== p || now - was.m >= 1440)) {
      if (!townPal(s, r) && (!was || was.p !== p || now - was.m >= TOWN_VISIT)) cityVisit(s, p);
      t.at = townWith(t.at, r, { p: p, m: now });
    }
  }
  return logs;
}

/** 跟前这几样，各能做什么 */
function townLook(s: LifeState, c: Content, role: Role, ids: any): any {
  var out: any = {};
  if (!c.town || !s.persons || s.phase !== "life" || !s.world) return out;
  (Array.isArray(ids) ? ids : [ids]).slice(0, 8).forEach(function (id: any) {
    var th = townThing(c, String(id));
    if (th) out[th.id] = townOffers(s, c, role, th).map(function (o) { var x: any = {}; for (var k in o) if (k !== "w") x[k] = (o as any)[k]; return x; });
  });
  return out;
}

var PART_TOWN: LifePart = {
  key: "town",
  keep: ["town"],
  tick: townTick,
  dawn: function (s) {
    var t = s.town;
    if (!t) return;
    t.day++;
    t.today = {};
    ROLES.forEach(function (r) { if (t!.who[r] && t!.who[r]!.k === "sleep") townDrop(s, r); });
  },
  turn: function (s) { if (s.town) { s.town.day++; s.town.today = {}; s.town.who = {}; s.town.at = {}; } },
  hear: function (s, c, role, body) {
    if (!c.town) return "这儿还没有这回事";
    if (body.look !== undefined) return null;
    if (s.free && s.free.night > 0) return "天还没亮";
    return townStart(s, c, role, townThing(c, String(body.at)), String(body.k), String(body.id));
  },
  reply: function (s, c, role, body) { return body.look !== undefined ? { look: townLook(s, c, role, body.look) } : null; },
  view: function (s, c) {
    if (!townOn(s, c) || s.phase !== "life") return {};
    var t = s.town, who: any = {}, work: any = {}, out: any = { folk: townFolk(s, c, work), work: work };
    if (!t) return out;
    for (var i = 0; i < ROLES.length; i++) {
      var a = t.who[ROLES[i]];
      if (a) who[ROLES[i]] = { th: a.th, k: a.k, id: a.id, label: a.label, like: a.like, sec: a.sec };
    }
    out.who = who; out.last = t.last; out.marks = t.marks;
    return out;
  },
  repair: function (s, c, notes) {
    var t = s.town as any;
    if (!t) return;
    if (!c.town || typeof t !== "object" || !t.who || !t.on || !t.today) { delete s.town; notes.push("town 坏了，从空的开始"); return; }
    if (t.clk && !(Array.isArray(t.clk) && typeof t.clk[1] === "number")) delete t.clk;
    ROLES.forEach(function (r) {
      var a = s.town!.who[r], th = a && townThing(c, a.th);
      if (a && (!th || (a.k === "deed" && !townDeed(th, a.id)))) { townDrop(s, r); notes.push("town." + r + " 正做的 " + a.id + " 已不存在，停手"); }
      var d = s.free && s.free.who[r];
      if (d && d.town && !townThing(c, d.town)) delete d.town;
    });
    var marks: any = {}, on: any = {}, known: any = {};
    c.town.things.forEach(function (th) { th.deeds.forEach(function (d) { known[d.id] = 1; }); });
    for (var k in t.marks || {}) if (townThing(c, k)) marks[k] = t.marks[k];
    for (k in t.on) if (known[k.slice(k.indexOf(".") + 1)]) on[k] = t.on[k];
    s.town!.marks = marks; s.town!.on = on;
  },
};
