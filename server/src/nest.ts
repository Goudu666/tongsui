// 攒家：自己挣钱，一样一样往屋里添（content/nest.yaml，说明见 docs/HOME.md 第七节）。纯函数，不依赖 Nakama。
//
// 和 home.ts 的分工：那边是爸妈家里按年份自己来的（电视、冰箱），这边是自己挑、自己攒、搬家带得走的。
// 每样东西占一个位子（slot），一个位子只摆一样。摆在今晚睡的那处家里；两个人住到了一起，两份就摆在一个屋。
//
// 不用一直点：说一声「攒这个」，钱够了自己搬回来（nestTry）。TA 可以往里添一把，也可以直接买了送进 TA 屋里。
// 电脑陪着的那个只花停下来的日子里自己挣的（jar），不碰主线那份积蓄：三十岁安家、养老的线不受影响。
// 没定过、没买过的人生一步不差：不吃 s.rng，机器人和影子从来不买。

interface NestDef {
  id: string; shop: string; slot: string; name: string; price: number; minAge: number; from?: number; big?: boolean; carry?: boolean; nice: number;
  x?: { [idOrLine: string]: number };
  rest?: { [when: string]: Partial<Needs> };
  does: string; text: string; by?: string;
  /** 传得下去的 */ keep?: boolean;
  /** 这一样是一处住处：买下来就搬过去 */ house?: string;
  /** 街坊给的：谁给的、身上有哪个标记才送来（买不来、卖不掉，price 是 0） */ folk?: string; flag?: string;
}
interface NestRoom { nice: number; small?: boolean; base: string[] }
interface Content { nest?: { items: NestDef[]; rooms: { [scene: string]: NestRoom }; ranks: { at: number; name: string; text?: string }[]; gift: string[]; chip: string; kept: { own: string; gift: string; again: string }; asks: NestAsk[] } }
/** 屋里的东西惹出来的事（nest.yaml 的 asks）：gets 白得一样，sells 照价卖掉一样 */
interface NestAsk extends FreeAskDef { needs?: string[]; lacks?: string; rank?: number; options: (FreeAskOption & { gets?: string; sells?: string })[] }

interface NestGot { id: string; age: number; by: Role; /** 上一世留下的：谁的、谁送的、传了几回 */ past?: NestPast }
interface NestPast { who: string; ta?: string; n: number }
interface NestOwn {
  got: NestGot[];
  /** 自己攒钱搬过去住的那一处（items 里 house 那几样的 id），和它是哪张图 */
  house?: string; at?: string;
  /** 正攒着哪样；pot 是已经放进去的（谁放了多少） */
  want?: string; pot?: { [R in Role]?: number };
  /** 换下来的那一样，还没定送人还是卖掉 */
  old?: string;
  /** 墙上挂着哪几件作品（LifeState.works 的 id）；pin 是自己挑的那张，排头一个 */
  hang?: number[]; pin?: number;
  /** 到过第几等（ranks 的下标），只升不降 */
  rank: number;
  /** 电脑陪着的那个：停下来的日子里自己挣下的，只花这一份；drip 是哪个岁数给过家用了 */
  jar?: number; drip?: number;
  /** 这个人自己来定过：替自己过日子的时候别再替他花钱 */
  mine?: boolean;
  /** 上回送 TA 东西是哪一天 */
  gave?: number;
}
interface NestNews { n: number; role: Role; kind: "buy" | "gift" | "chip" | "rank" | "sold" | "pass" | "move" | "past" | "folk"; id?: string; by?: Role; text: string; amt?: number; /** 刚升到第几等；跟着搬东西一起升的，up 是那一等的一句 */ rank?: number; up?: string }
interface LifeState { nest?: { [R in Role]: NestOwn } & { /** 最近四件，客户端照 n 认哪件没说过 */ news?: NestNews[] }; /** 上一世留下、还没翻出来的那样 */ keepsake?: { [R in Role]?: { id: string } & NestPast } }

var NEST_FLAG = "nb_";
/** 东西加起来最多快几成；旧东西折几成卖 */
var NEST_CAP = 0.2;
var NEST_RESALE = 0.4;
var NEST_HANG = 5;

function nestFind(c: Content, id: string | undefined | null): NestDef | null {
  var list = c.nest && id ? c.nest.items : [];
  for (var i = 0; i < list.length; i++) if (list[i].id === id) return list[i];
  return null;
}

function nestOf(s: LifeState): NonNullable<LifeState["nest"]> {
  if (!s.nest) s.nest = { qing: { got: [], rank: 0 }, mei: { got: [], rank: 0 } };
  return s.nest;
}

function nestOwn(s: LifeState, role: Role): NestOwn {
  return s.nest ? s.nest[role] : { got: [], rank: 0 };
}

/** 几处住处哪处好。没列的（大杂院、筒子楼、小院）都不如买的 */
var NEST_HOMES = ["building", "newhome", "compound", "villa"];
/** 换房子的时候旧房抵几成；关口上买的那套没有价，按这么多算 */
var NEST_TRADE = 0.8;
var NEST_FIRST_HOME = 140;

/** 自己攒钱搬过去的那处：在哪张图、哪一边。成了一家的住到一块儿，挑好的那处，靠买的人那一边。没搬过是 null */
function nestHouse(s: LifeState, role: Role): { scene: string; side: Role } | null {
  if (!s.nest || !s.persons || lifeAgeAt(s.turn) < 30) return null;
  var you = lifeOther(role), mine = s.nest[role].at, their = lifeHasFlag(s.persons[role], "p_married") && lifeHasFlag(s.persons[you], "p_married") ? s.nest[you].at : undefined;
  if (their && (!mine || NEST_HOMES.indexOf(their) > NEST_HOMES.indexOf(mine) || (their === mine && you === "qing"))) return { scene: their, side: you };
  return mine ? { scene: mine, side: role } : null;
}

function nestMoved(s: LifeState, role: Role): string {
  var h = nestHouse(s, role);
  return h ? h.scene : "";
}

/** 这会儿要多少钱：房子拿手上那套抵一部分 */
function nestPrice(s: LifeState, c: Content, role: Role, d: NestDef): number {
  if (!d.house) return d.price;
  var was = nestFind(c, nestOwn(s, role).house), off = was ? was.price * NEST_TRADE : lifeHasFlag(s.persons![role], "home_own") ? NEST_FIRST_HOME : 0;
  return Math.max(30, Math.round(d.price - off));
}

/** 搬过去：东西跟着人走，屋里几分重算 */
function nestMove(s: LifeState, c: Content, role: Role, d: NestDef): LogEntry[] {
  var o = nestOf(s)[role], p = s.persons![role], you = lifeOther(role), door = "";
  o.house = d.id;
  o.at = d.house;
  if (o.want === d.id) { delete o.want; delete o.pot; }
  lifeAddFlags(p, [NEST_FLAG + d.id, "home_own", "nest_house"].concat(d.house === "newhome" ? [] : ["nest_moved"]));
  var h = nestHouse(s, you), at = h ? h.scene : birthHomeOf(s, you);
  if (at === d.house && !nestShared(s, c) && lifeHasFlag(p, "p_known") && s.persons![you].alive) door = "一开门，对面就是" + s.persons![you].name + "。";
  lifeApplySelf(p, { mood: 25 });
  if (nestShared(s, c)) lifeApplySelf(s.persons![you], { mood: 25 });
  var e = lifeEntry(s, "home", d.text + door);
  e.home = { role: role, item: d.id, name: d.name, bought: true, nest: true };
  s.log.push(e);
  nestTell(s, { role: role, kind: "move", id: d.id, by: role, text: d.text + door });
  return [e].concat(nestGrade(s, c, role, true));
}

/** 今晚睡在哪张图上：东西就摆在那儿 */
function nestAt(s: LifeState, c: Content, role: Role): string {
  return worldHomeBed(s, c, role).scene;
}

/** 靠哪一边：左边那间（青家）还是右边那间。小院里成了一家的都住左屋 */
function nestSide(s: LifeState, c: Content, role: Role): Role {
  var id = worldHomeBed(s, c, role).id;
  return id.slice(-4) === "_mei" ? "mei" : id.slice(-5) === "_qing" ? "qing" : role;
}

function nestRoom(c: Content, scene: string): NestRoom {
  return (c.nest && c.nest.rooms[scene]) || { nice: 0, base: [] };
}

/** 两个人住一个屋：两份东西合着用、合着算 */
function nestShared(s: LifeState, c: Content): boolean {
  var a = s.persons!.qing, b = s.persons!.mei;
  if (!a.alive || !b.alive || nestAt(s, c, "qing") !== nestAt(s, c, "mei")) return false;
  return lifeHasFlag(a, "p_married") && lifeHasFlag(b, "p_married");
}

/** 屋里这会儿摆着的：一个位子一样，挑贵的那样。own 是自己（或者合住的那位）买的，不是屋子本来就有的 */
function nestHere(s: LifeState, c: Content, role: Role): { def: NestDef; own: boolean }[] {
  if (!c.nest) return [];
  var room = nestRoom(c, nestAt(s, c, role)), slots: { [slot: string]: { def: NestDef; own: boolean } } = {}, out: { def: NestDef; own: boolean }[] = [];
  var put = function (id: string, own: boolean) {
    var d = nestFind(c, id);
    if (!d || (own && d.big && room.small)) return; // 小屋子放不下的先存着，搬了大房子再摆
    var was = slots[d.slot];
    if (!was || d.price > was.def.price || (own && d === was.def)) slots[d.slot] = { def: d, own: own };
  };
  room.base.forEach(function (id) { put(id, false); });
  nestOwn(s, role).got.forEach(function (g) { put(g.id, true); });
  if (nestShared(s, c)) nestOwn(s, lifeOther(role)).got.forEach(function (g) { put(g.id, true); });
  c.nest.items.forEach(function (d) { if (slots[d.slot] && slots[d.slot].def === d) out.push(slots[d.slot]); });
  return out;
}

function nestInSlot(s: LifeState, c: Content, role: Role, slot: string): { def: NestDef; own: boolean } | null {
  return nestHere(s, c, role).filter(function (x) { return x.def.slot === slot; })[0] || null;
}

/** 这样东西能不能添进 role 的屋里（钱不在这儿管）。不能的给个原因 */
function nestCant(s: LifeState, c: Content, role: Role, id: string): string | null {
  var d = nestFind(c, id), p = s.persons && s.persons[role];
  if (!d || !p || s.phase !== "life") return "没有这样东西";
  if (!p.alive) return "人已经不在了";
  if (nestOwn(s, role).got.some(function (g) { return g.id === id; })) return nestRoom(c, nestAt(s, c, role)).small && d.big ? "买过了，这屋放不下，先存着" : "已经有了";
  if (d.folk) return nestFolkWhy(s, c, role, d);
  if (d.house) {
    var here = nestAt(s, c, role), sc = c.map.scenes.filter(function (x) { return x.id === here; })[0];
    if (lifeAgeAt(s.turn) < d.minAge) return d.minAge + " 岁再说";
    if (sc && sc.far) return "人在外地，回来再说";
    if (here === d.house) return "就住在这儿";
    return NEST_HOMES.indexOf(here) > NEST_HOMES.indexOf(d.house) ? "现在住的更好" : null;
  }
  var at = nestInSlot(s, c, role, d.slot);
  if (at && at.def.id === id) return "家里有了";
  if (at && at.def.price > d.price) return "家里那样更好";
  if (lifeAgeAt(s.turn) < d.minAge) return d.minAge + " 岁再说";
  if (d.from !== undefined && eraYear(s, c) < d.from) return "外头还没有卖的";
  if (d.big && nestRoom(c, nestAt(s, c, role)).small) return "这屋子小，放不下";
  return null;
}

/** 街坊给的那样为什么还没来 */
function nestFolkWhy(s: LifeState, c: Content, role: Role, d: NestDef): string {
  var def = folkFind(c, d.folk!), life = s.folk && s.folk.who[d.folk!], name = def ? def.name : "";
  if (lifeHasFlag(s.persons![role], d.flag!)) return "过些日子送来";
  if (!life) return "还不认得";
  if (!nestFolkNear(d)) return life.gone ? "没留到你手上" : name + "一直使着呢";
  return life.gone ? "没赶上" : "跟" + name + "处成老交情才有";
}

/** 处到了就送的（得人在跟前）；不是的那几样是人走了留下的 */
function nestFolkNear(d: NestDef): boolean {
  return d.flag === "fk_" + d.folk + "_3";
}

/** 街坊送东西上门：一天最多一样。人在外地的等回来，没赶上的就没赶上 */
function nestFolk(s: LifeState, c: Content, role: Role): LogEntry[] {
  var p = s.persons![role], age = lifeAgeAt(s.turn), f = s.folk;
  if (!f || !p.alive) return [];
  var d = c.nest!.items.filter(function (x) {
    return !!x.folk && lifeHasFlag(p, x.flag!) && age >= x.minAge && (x.from === undefined || eraYear(s, c) >= x.from) && (!nestFolkNear(x) || folkHere(f!.who[x.folk!])) && !nestOwn(s, role).got.some(function (g) { return g.id === x.id; });
  })[0];
  if (!d) return [];
  nestSettle(s, c);
  nestOf(s)[role].got = nestOwn(s, role).got.concat([{ id: d.id, age: age, by: role }]);
  lifeAddFlags(p, [NEST_FLAG + d.id, "nest_folk"]);
  lifeApplySelf(p, { mood: 8 });
  var e = lifeEntry(s, "home", d.text);
  e.home = { role: role, item: d.id, name: d.name, bought: true, nest: true };
  s.log.push(e);
  nestTell(s, { role: role, kind: "folk", id: d.id, by: role, text: d.text });
  return [e].concat(nestGrade(s, c, role, true));
}

/** 还差多少钱：价钱减去罐子里已经有的 */
function nestLeft(s: LifeState, c: Content, d: NestDef, role: Role): number {
  var o = nestOwn(s, role), pot = o.want === d.id && o.pot ? (o.pot.qing || 0) + (o.pot.mei || 0) : 0;
  return Math.max(0, Math.round((nestPrice(s, c, role, d) - pot) * 10) / 10);
}

function nestPay(p: Person, amt: number): void {
  p.money = Math.round((p.money - amt) * 10) / 10;
}

function nestTell(s: LifeState, x: Omit<NestNews, "n">): void {
  var all = nestOf(s), list = all.news || [], n = (list.length ? list[list.length - 1].n : 0) + 1, out: NestNews = { n: n, role: x.role, kind: x.kind, text: x.text };
  if (x.id) out.id = x.id;
  if (x.by) out.by = x.by;
  if (x.amt) out.amt = x.amt;
  if (x.rank) out.rank = x.rank;
  all.news = list.concat([out]).slice(-4);
}

/** 不攒了、换一样攒：各人放进去的退给各人 */
function nestRefund(s: LifeState, role: Role): void {
  var o = nestOf(s)[role];
  ROLES.forEach(function (r) { if (o.pot && o.pot[r]) nestPay(s.persons![r], -o.pot[r]!); });
  delete o.want;
  delete o.pot;
}

/** 东西进门。by 是谁花的钱。钱在外头已经扣了 */
function nestArrive(s: LifeState, c: Content, role: Role, d: NestDef, by: Role): LogEntry[] {
  if (d.house) return nestMove(s, c, role, d);
  var all = nestOf(s), o = all[role], p = s.persons![role], was = o.got.filter(function (g) { return nestFind(c, g.id)!.slot === d.slot; })[0], logs: LogEntry[] = [];
  if (o.want === d.id) { delete o.want; delete o.pot; }
  if (was) {
    if (o.old) nestSell(s, c, role, o.old); // 上回换下来的还没定，先卖了
    o.old = was.id;
  }
  o.got = o.got.filter(function (g) { return g !== was; }).concat([{ id: d.id, age: lifeAgeAt(s.turn), by: by }]);
  lifeAddFlags(p, [NEST_FLAG + d.id]);
  var gift = by !== role, ta = s.persons![by].name, text = d.text;
  if (gift) {
    text = c.nest!.gift[(o.got.length + s.turn) % c.nest!.gift.length].split("{ta}").join(ta).split("{a}").join(d.name);
    lifeAddFlags(p, ["nest_gifted"]);
    lifeAddFlags(s.persons![by], ["nest_gift"]);
    var giver = nestOf(s)[by];
    lifeApplyBond(s, c, { close: giver.gave === s.turn ? 0.4 : Math.min(4, 1 + d.price / 12) }); // 头一样最窝心，一口气送一车不顶用
    giver.gave = s.turn;
  }
  lifeApplySelf(p, { mood: Math.min(14, 4 + d.nice) });
  var e = lifeEntry(s, "home", text);
  e.home = { role: role, item: d.id, name: d.name, bought: true, nest: true };
  if (gift) e.home.from = by;
  s.log.push(e);
  logs.push(e);
  nestTell(s, { role: role, kind: gift ? "gift" : "buy", id: d.id, by: by, text: text });
  return logs.concat(nestGrade(s, c, role, true));
}

interface HomeLogInfo { nest?: boolean; from?: Role }

/** 屋里算几分：屋子本身、每样东西、墙上挂的（一张一分） */
function nestScore(s: LifeState, c: Content, role: Role): number {
  var n = nestRoom(c, nestAt(s, c, role)).nice + nestHere(s, c, role).reduce(function (a, x) { return a + x.def.nice; }, 0) + (nestOwn(s, role).hang || []).length;
  return nestShared(s, c) ? n + (nestOwn(s, lifeOther(role)).hang || []).length : n;
}

function nestRankAt(c: Content, score: number): number {
  var k = 0;
  c.nest!.ranks.forEach(function (r, i) { if (score >= r.at) k = i; });
  return k;
}

/** 头一回到了更好的一等：记一笔，打标记。生下来就在那一等的（nestSettle）不算 */
function nestGrade(s: LifeState, c: Content, role: Role, withNews?: boolean): LogEntry[] {
  var o = nestOf(s)[role], k = nestRankAt(c, nestScore(s, c, role)), p = s.persons![role], logs: LogEntry[] = [];
  if (k <= o.rank || !p.alive) return logs;
  o.rank = k;
  for (var i = 1; i <= k; i++) lifeAddFlags(p, ["nest_" + i]);
  var r = c.nest!.ranks[k], e = lifeEntry(s, "home", r.text || "");
  lifeApplySelf(p, { mood: 10 });
  e.home = { role: role, item: "", name: r.name, nest: true };
  s.log.push(e);
  logs.push(e);
  var last = s.nest!.news && s.nest!.news[s.nest!.news.length - 1];
  if (withNews && last) { last.rank = k; last.up = r.text || ""; }
  else nestTell(s, { role: role, kind: "rank", rank: k, text: r.text || "" });
  return logs;
}

/** 头一回用到：生来那间屋是几等就从几等起，不当成自己攒的 */
function nestSettle(s: LifeState, c: Content): void {
  if (s.nest || !c.nest || !s.persons || s.phase !== "life") return;
  var all = nestOf(s);
  ROLES.forEach(function (r) { all[r].rank = nestRankAt(c, nestScore(s, c, r)); });
}

/** 攒着的那样钱够了：搬回来 */
function nestTry(s: LifeState, c: Content, role: Role): LogEntry[] {
  var o = s.nest && s.nest[role], d = o && nestFind(c, o.want), p = s.persons![role];
  if (!d || nestCant(s, c, role, d.id)) return [];
  var left = nestLeft(s, c, d, role);
  if (p.money < left) return [];
  nestPay(p, left);
  return nestArrive(s, c, role, d, role);
}

function nestSell(s: LifeState, c: Content, role: Role, id: string): number {
  var o = nestOf(s)[role], d = nestFind(c, id), got = d ? Math.max(0.5, Math.round(d.price * NEST_RESALE * 2) / 2) : 0;
  if (o.old === id) delete o.old;
  nestPay(s.persons![role], -got);
  return got;
}

/** 换下来的那样，对门用得上吗 */
function nestPassOk(s: LifeState, c: Content, role: Role): boolean {
  var o = nestOwn(s, role), you = lifeOther(role);
  return !!o.old && !nestShared(s, c) && s.persons![you].alive && lifeHasFlag(s.persons![role], "p_known") && !nestCant(s, c, you, o.old);
}

/** 旧的给 TA 搬去 */
function nestPass(s: LifeState, c: Content, role: Role): LogEntry[] {
  var o = nestOf(s)[role], d = nestFind(c, o.old), you = lifeOther(role);
  if (!d || !nestPassOk(s, c, role)) return [];
  delete o.old;
  nestOf(s)[you].got = nestOwn(s, you).got.filter(function (g) { return nestFind(c, g.id)!.slot !== d!.slot; }).concat([{ id: d.id, age: lifeAgeAt(s.turn), by: role }]);
  lifeAddFlags(s.persons![you], [NEST_FLAG + d.id]);
  lifeApplyBond(s, c, { close: 1.5 });
  var text = s.persons![role].name + "换了新的，旧的" + d.name + "给" + s.persons![you].name + "搬了过去，还擦了一遍。", e = lifeEntry(s, "home", text);
  e.home = { role: you, item: d.id, name: d.name, bought: true, nest: true, from: role };
  s.log.push(e);
  nestTell(s, { role: you, kind: "pass", id: d.id, by: role, text: text });
  return [e].concat(nestGrade(s, c, you, true));
}

/** 客户端发来的一句。返回做不了的原因；做成的记进 out */
function nestHear(s: LifeState, c: Content, role: Role, body: any, out: LogEntry[]): string | null {
  if (!c.nest || !s.persons || s.phase !== "life") return "人生还没开始";
  var p = s.persons[role], you = lifeOther(role), d: NestDef | null, no: string | null, push = function (l: LogEntry[]) { l.forEach(function (e) { out.push(e); }); };
  if (!p.alive) return "你已经不在了";
  nestSettle(s, c);
  var o = nestOf(s)[role];
  o.mine = true;
  if (typeof body.want === "string") {
    if (body.want === "" || body.want === o.want) { nestRefund(s, role); return null; }
    no = nestCant(s, c, role, body.want);
    if (no) return no;
    nestRefund(s, role);
    o.want = body.want;
    push(nestTry(s, c, role));
    return null;
  }
  if (typeof body.buy === "string") {
    d = nestFind(c, body.buy);
    no = nestCant(s, c, role, body.buy);
    if (no || !d) return no;
    var left = nestLeft(s, c, d, role);
    if (p.money < left) return "兜里还不够";
    nestPay(p, left);
    push(nestArrive(s, c, role, d, role));
    return null;
  }
  if (typeof body.gift === "string") {
    if (!lifeHasFlag(p, "p_known")) return "还不认识，送过去要吓着人";
    if (nestShared(s, c)) return "住在一块儿了，往家里添就是";
    d = nestFind(c, body.gift);
    if (d && d.house) return "房子得自己搬，往 TA 攒的那份里添就是";
    no = nestCant(s, c, you, body.gift);
    if (no || !d) return no;
    if (p.money < d.price) return "兜里还不够";
    var yo = nestOf(s)[you];
    if (yo.want === d.id) nestRefund(s, you); // TA 自己正攒着这一样：TA 放进去的退给 TA
    nestPay(p, d.price);
    push(nestArrive(s, c, you, d, role));
    return null;
  }
  if (typeof body.chip === "number") {
    if (!lifeHasFlag(p, "p_known")) return "还不认识";
    return nestChip(s, c, role, body.chip, out);
  }
  if (typeof body.sell === "string") {
    if (!o.got.some(function (g) { return g.id === body.sell; })) return "屋里没有这一样";
    if (o.got.some(function (g) { return g.id === body.sell && !!g.past; })) return "上辈子留下的，舍不得";
    if (nestFind(c, body.sell)!.folk) return "人家送的，不卖";
    o.got = o.got.filter(function (g) { return g.id !== body.sell; });
    var back = nestSell(s, c, role, body.sell);
    nestTell(s, { role: role, kind: "sold", id: body.sell, amt: back, text: "" });
    return null;
  }
  if (body.old === "pass" || body.old === "sell") {
    if (!o.old) return null;
    if (body.old === "pass" && nestPassOk(s, c, role)) push(nestPass(s, c, role));
    else { var was = o.old, sold = nestSell(s, c, role, was); nestTell(s, { role: role, kind: "sold", id: was, amt: sold, text: "" }); }
    return null;
  }
  if (typeof body.pin === "number") {
    if (o.pin === body.pin) delete o.pin;
    else if ((s.works || []).some(function (w) { return w.id === body.pin && w.by === role; })) o.pin = body.pin;
    nestHang(s, c, role);
    return null;
  }
  return "没听懂";
}

/** role 往对门正攒着的那样里添钱 */
function nestChip(s: LifeState, c: Content, role: Role, amt: number, out: LogEntry[]): string | null {
  var you = lifeOther(role), o = nestOf(s)[you], d = nestFind(c, o.want), p = s.persons![role];
  if (!d) return "TA 这会儿没在攒什么";
  amt = Math.round(Math.min(amt, nestLeft(s, c, d, you), p.money) * 10) / 10;
  if (!(amt > 0)) return "兜里还不够";
  nestPay(p, amt);
  var pot: { [R in Role]?: number } = {};
  if (o.pot && o.pot[you]) pot[you] = o.pot[you];
  pot[role] = Math.round((((o.pot && o.pot[role]) || 0) + amt) * 10) / 10;
  o.pot = pot;
  lifeApplyBond(s, c, { close: Math.min(2, 0.5 + amt / 15) });
  lifeAddFlags(s.persons![role], ["nest_both"]);
  lifeAddFlags(s.persons![you], ["nest_both"]);
  nestTell(s, { role: you, kind: "chip", id: d.id, by: role, amt: amt, text: c.nest!.chip.split("{ta}").join(p.name) });
  nestTry(s, c, you).forEach(function (e) { out.push(e); });
  return null;
}

/** 墙上挂哪几件：自己挑的那张在前，余下挑最好的，一条线最多两件 */
function nestHang(s: LifeState, c: Content, role: Role): void {
  var o = nestOf(s)[role], seen: { [line: string]: number } = {}, out: number[] = [];
  var may = (s.works || []).filter(function (w) { var d = pursuitFind(c, w.p); return w.by === role && !!d && nestKind(d) !== ""; });
  if (o.pin !== undefined && may.some(function (w) { return w.id === o.pin; })) out.push(o.pin);
  may.sort(function (a, b) { return b.q - a.q || b.id - a.id; }).forEach(function (w) {
    var d = pursuitFind(c, w.p)!, line = d.line + nestKind(d); // 照片和字都是过日子这条线的，各挂各的
    if (out.length >= NEST_HANG || out.indexOf(w.id) >= 0 || (seen[line] || 0) >= 2) return;
    seen[line] = (seen[line] || 0) + 1;
    out.push(w.id);
  });
  o.hang = out;
}

/** 这样爱好做出来的东西怎么上墙：画 pic、相片 photo、字 ink、奖状 award、海报 bill、写的 page。上不了墙的（饭菜、花）是空的 */
function nestKind(d: PursuitDef): string {
  if (d.id === "photo" || d.id === "ink") return d.id;
  return ({ paint: "pic", sport: "award", study: "award", music: "bill", read: "page" } as { [line: string]: string })[d.line] || "";
}

/** 又是一天（主线的、停下来的都算）：攒够了搬回来，换下来的没人答就卖了，墙上重挂一遍 */
function nestDay(s: LifeState, c: Content, free: boolean): LogEntry[] {
  if (!c.nest || !s.persons) return [];
  var logs = nestFound(s, c).concat(nestFolk(s, c, "qing"), nestFolk(s, c, "mei"));
  if (!s.nest) return logs;
  ROLES.forEach(function (r) {
    if (!s.persons![r].alive) { if (s.nest![r].want) nestRefund(s, r); return; }
    if (!free && s.nest![r].old) nestSell(s, c, r, s.nest![r].old!);
    nestHang(s, c, r);
    logs = logs.concat(nestTry(s, c, r), nestGrade(s, c, r));
  });
  return logs;
}

/** 几岁起翻得着上一世留下的那样 */
var NEST_FOUND_AGE = 7;

/** 走的时候留哪一样：TA 送的在前，再是跟得最久的 */
function nestKeep(s: LifeState, c: Content, role: Role): ({ id: string } & NestPast) | null {
  var best: NestGot | null = null, p = s.persons![role], score = function (g: NestGot) { return (g.by !== role ? 1000 : 0) + (g.past ? 100 : 0) - g.age; };
  nestOwn(s, role).got.forEach(function (g) { var d = nestFind(c, g.id); if (d && d.keep && (!best || score(g) > score(best))) best = g; });
  var g = best as NestGot | null, had = s.keepsake && s.keepsake[role];
  if (!g) return had || null; // 走得早，那样还没翻出来：接着往下留
  var out: { id: string } & NestPast = { id: g.id, who: p.name, n: g.past ? g.past.n + 1 : 1 };
  if (g.by !== role) out.ta = s.persons![lifeOther(role)].name;
  return out;
}

/** 投胎：两个人各把自己那一样带到下一世（legacy.ts 的 legacyRebirth） */
function nestCarry(s: LifeState, c: Content, next: LifeState): void {
  if (!c.nest || !s.persons) return;
  ROLES.forEach(function (r) { var k = nestKeep(s, c, r); if (k) (next.keepsake = next.keepsake || {})[r] = k; });
}

/** 到了岁数，在自己屋里翻出上一世留下的那样。那会儿外头还没有这种东西的，等有了再翻出来 */
function nestFound(s: LifeState, c: Content): LogEntry[] {
  var logs: LogEntry[] = [], age = lifeAgeAt(s.turn);
  if (!s.keepsake || age < NEST_FOUND_AGE) return logs;
  ROLES.forEach(function (r) {
    var k = s.keepsake![r], d = k && nestFind(c, k.id), p = s.persons![r];
    if (!k || !d || !p.alive || (d.from !== undefined && eraYear(s, c) < d.from)) return;
    delete s.keepsake![r];
    if (nestOwn(s, r).got.some(function (g) { return nestFind(c, g.id)!.slot === d!.slot; })) return; // 这个位子已经自己添了
    nestSettle(s, c);
    var past: NestPast = { who: k.who, n: k.n };
    if (k.ta) past.ta = k.ta;
    nestOf(s)[r].got = nestOf(s)[r].got.concat([{ id: d.id, age: age, by: r, past: past }]);
    lifeAddFlags(p, [NEST_FLAG + d.id, "nest_kept"]);
    lifeApplySelf(p, { mood: 8 });
    var e = lifeEntry(s, "home", c.nest!.kept[k.n > 1 ? "again" : k.ta ? "gift" : "own"].split("{a}").join(d.name).split("{who}").join(k.who).split("{ta}").join(k.ta || ""));
    e.home = { role: r, item: d.id, name: d.name, bought: true, nest: true };
    s.log.push(e);
    logs.push(e);
    nestTell(s, { role: r, kind: "past", id: d.id, by: r, text: e.text });
  });
  return logs;
}

/** 结局那段字里的一句 */
function nestKeepText(s: LifeState, c: Content, role: Role): string {
  var k = c.nest ? nestKeep(s, c, role) : null, d = k && nestFind(c, k.id);
  return d && nestOwn(s, role).got.some(function (g) { return g.id === d!.id; }) ? "屋里的" + d.name + "没有卖，留着给往后的人。" : "";
}

/** 做完一轮：电脑陪着的把挣的记进自己那一份；人攒着的，钱一够就搬 */
function nestRound(s: LifeState, c: Content, role: Role, t: PursuitTurn, self: boolean): LogEntry[] {
  if (!c.nest) return [];
  nestSettle(s, c);
  var o = nestOf(s)[role];
  if (t.made && t.made.work) nestHang(s, c, role);
  if (self && t.money > 0) o.jar = Math.round(((o.jar || 0) + t.money) * 10) / 10;
  return self ? [] : nestTry(s, c, role).concat(t.made ? nestGrade(s, c, role) : []);
}

/** 这样东西对这个人有多大用：练得最多的那样沾光的往前排 */
function nestTaste(s: LifeState, c: Content, role: Role, d: NestDef): number {
  var v = d.nice / (6 + d.price), p = s.persons![role];
  for (var k in d.x || {}) c.pursuits!.list.forEach(function (h) { if (h.id === k || h.line === k) v = Math.max(v, d.x![k] * (1 + pursuitLv(p, h.id))); });
  return v + freeRand(s) * 0.25;
}

function nestPick(s: LifeState, c: Content, role: Role, purse: number): NestDef | null {
  var best: NestDef | null = null, bv = 0;
  c.nest!.items.forEach(function (d) {
    if (d.house || d.price > purse || nestCant(s, c, role, d.id)) return;
    var v = nestTaste(s, c, role, d);
    if (!best || v > bv) { best = d; bv = v; }
  });
  return best;
}

/** 停下来的日子又过了一天，电脑陪着的那个琢磨琢磨：给你添一把、送你一样、给自己买一样，或者接着攒 */
function nestPal(s: LifeState, c: Content, role: Role): LogEntry[] {
  if (!c.nest || !s.persons || !s.persons[role].alive) return [];
  nestSettle(s, c);
  var o = nestOf(s)[role], p = s.persons[role], you = lifeOther(role), yo = nestOf(s)[you], age = lifeAgeAt(s.turn), out: LogEntry[] = [], known = lifeHasFlag(p, "p_known") && s.persons[you].alive;
  if (o.mine) return [];
  if (o.drip !== age) { o.drip = age; o.jar = Math.round(((o.jar || 0) + Math.min(6, Math.max(0, p.money) * 0.05)) * 10) / 10; } // 一岁一回，家用里匀出一点
  var purse = Math.min(o.jar || 0, p.money), spend = function (n: number) { o.jar = Math.max(0, Math.round(((o.jar || 0) - n) * 10) / 10); }, roll = freeRand(s);
  if (purse < 1) return out;
  var want = nestFind(c, yo.want);
  if (known && want && roll < 0.45) {
    var give = Math.round(Math.min(purse * 0.6, nestLeft(s, c, want, you) * 0.5) * 10) / 10;
    if (give >= 0.5) { spend(give); nestChip(s, c, role, give, out); return out; }
  }
  if (known && !nestShared(s, c) && roll > 0.8) {
    var g = nestPick(s, c, you, purse * 0.8);
    if (g && g.id !== yo.want) { spend(g.price); nestPay(p, g.price); return out.concat(nestArrive(s, c, you, g, role)); }
  }
  var d = roll < 0.75 ? nestPick(s, c, role, purse) : null;
  if (d) { spend(d.price); nestPay(p, d.price); out = out.concat(nestArrive(s, c, role, d, role)); if (o.old) { if (nestPassOk(s, c, role)) out = out.concat(nestPass(s, c, role)); else nestSell(s, c, role, o.old); } }
  return out;
}

/** 做这样的时候，手边的东西让熟练度多几成。屋里的得人在屋里，带得出门的走到哪儿都算 */
function nestBoost(s: LifeState, c: Content, role: Role, def: PursuitDef): { x: number; by: string } {
  var none = { x: 1, by: "" };
  if (!c.nest || !s.world || !s.world.actors[role]) return none;
  var sc = worldSceneAt(c, s.world.actors[role]!.y), home = !!sc && sc.id === nestAt(s, c, role), sum = 0, top = 0, by = "";
  var list = home ? nestHere(s, c, role).map(function (x) { return x.def; }) : [];
  nestOwn(s, role).got.forEach(function (g) { var d = nestFind(c, g.id); if (d && d.carry && list.indexOf(d) < 0 && !list.some(function (x) { return x.slot === d!.slot; })) list.push(d); });
  list.forEach(function (d) {
    var v = d.x ? (d.x[def.id] !== undefined ? d.x[def.id] : d.x[def.line] || 0) : 0;
    sum += v;
    if (v > top) { top = v; by = d.by || ""; }
  });
  return sum > 0 ? { x: Math.round((1 + Math.min(NEST_CAP, sum)) * 1000) / 1000, by: by } : none;
}

/** 歇着的时候多缓过来多少。when：eat 吃饭 / sit 坐一会儿 / dawn 早上醒来。前两样得在家里 */
function nestRest(s: LifeState, c: Content, role: Role, when: string): Partial<Needs> {
  var out: any = {};
  if (!c.nest || !s.world || !s.world.actors[role]) return out;
  var sc = worldSceneAt(c, s.world.actors[role]!.y);
  if (when !== "dawn" && (!sc || sc.id !== nestAt(s, c, role))) return out;
  nestHere(s, c, role).forEach(function (x) { var r = x.def.rest && x.def.rest[when]; for (var k in r || {}) out[k] = (out[k] || 0) + (r as any)[k]; });
  return out;
}

/** 屋里那些东西还值多少（走的时候论家底用） */
function nestWorth(s: LifeState, c: Content, role: Role): number {
  var o = nestOwn(s, role), house = nestFind(c, o.house), base = c.birth.later.assets["home_own"] || 0;
  return Math.round(o.got.reduce(function (a, g) { var d = nestFind(c, g.id); return a + (d ? d.price * NEST_RESALE : 0); }, house ? house.price - base : 0)); // 房子按价算，home_own 那份已经算过的减掉
}

/** 给客户端的：两个人屋里各有什么、攒着什么、还有什么买不了为什么 */
function nestView(s: LifeState, c: Content): any {
  if (!c.nest || !s.persons || s.phase !== "life" || !s.world) return {};
  var q = s.persons.qing, m = s.persons.mei, key = [s.seed, s.turn, c.version, q.alive, m.alive, q.flags.length, m.flags.length, JSON.stringify(s.nest || 0)].join("|");
  if (!nestSeen || nestSeen.key !== key) nestSeen = { key: key, view: nestLook(s, c) };
  return nestSeen.view;
}

/** 上一份算好的：一秒要看五回，家里一天也变不了几回。丢了重算就是 */
var nestSeen: { key: string; view: any } | null = null;

function nestLook(s: LifeState, c: Content): any {
  var out: any = { shared: nestShared(s, c) }, homes = c.nest!.items.filter(function (d) { return !!d.house; });
  ROLES.forEach(function (r) {
    var o = nestOwn(s, r), at = nestAt(s, c, r), here = nestHere(s, c, r), score = nestScore(s, c, r), k = nestRankAt(c, score), next = c.nest!.ranks[k + 1], no: { [id: string]: string } = {};
    c.nest!.items.forEach(function (d) { var why = nestCant(s, c, r, d.id); if (why) no[d.id] = why; });
    var v: any = { at: at, side: nestSide(s, c, r), put: here.filter(function (x) { return x.own; }).map(function (x) { return x.def.id; }), base: here.filter(function (x) { return !x.own; }).map(function (x) { return x.def.id; }), own: o.got.map(function (g) { return g.id; }), hang: o.hang || [], score: score, rank: k, next: next ? next.at : 0, no: no, price: {} };
    homes.forEach(function (d) { v.price[d.id] = nestPrice(s, c, r, d); });
    if (o.house) v.house = o.house;
    o.got.forEach(function (g) { if (g.past) v.past = g.id; });
    if (o.want) v.want = [o.want, (o.pot && o.pot[r]) || 0, (o.pot && o.pot[lifeOther(r)]) || 0];
    if (o.old) v.old = [o.old, nestPassOk(s, c, r) ? 1 : 0];
    if (o.pin !== undefined) v.pin = o.pin;
    out[r] = v;
  });
  if (s.nest && s.nest.news) out.news = s.nest.news;
  return out;
}

/** 交给「盼头」的：正攒着的那样 */
function nestAims(s: LifeState, c: Content, role: Role): AimDef[] {
  var d = nestFind(c, nestOwn(s, role).want), all = d ? nestPrice(s, c, role, d) : 0;
  return d ? [{ id: "nest_" + d.id, span: d.price <= 6 ? "now" : d.price <= 28 ? "years" : "life", name: "攒" + d.name, have: Math.floor(Math.min(all, all - nestLeft(s, c, d, role) + Math.max(0, s.persons![role].money))), need: all, done: d.house ? "够了，这就搬家" : "够了，这就搬回来" }] : [];
}

/** 屋里的东西惹出来的事：人在自己家里才来。白得的那样得真摆得下，照价卖的得是自己买的 */
function nestAsks(s: LifeState, c: Content, role: Role): FreeAskDef[] {
  if (!c.nest || !s.world || !s.world.actors[role]) return [];
  var sc = worldSceneAt(c, s.world.actors[role]!.y), age = lifeAgeAt(s.turn), p = s.persons![role], ta = s.persons![lifeOther(role)];
  if (!sc || sc.id !== nestAt(s, c, role)) return [];
  var here = nestHere(s, c, role), has = function (id: string) { return here.some(function (x) { return x.def.id === id; }); }, k = nestRankAt(c, nestScore(s, c, role));
  return c.nest.asks.filter(function (a) {
    if ((a.needs || []).some(function (id) { return !has(id); }) || (a.rank || 0) > k) return false;
    if (a.ages && (age < a.ages[0] || age > a.ages[1])) return false;
    if (a.lacks && nestCant(s, c, role, a.lacks)) return false;
    if (a.duo && (!ta.alive || !lifeHasFlag(p, "p_known") || !!(s.free && s.free.who[lifeOther(role)] && !s.free.who[lifeOther(role)]!.self))) return false; // 对门是真人、手上正忙着，不替 TA 说话
    return !a.options.some(function (o) { return !!o.sells && !nestOwn(s, role).got.some(function (g) { return g.id === o.sells; }); });
  });
}

function nestPicked(s: LifeState, c: Content, role: Role, id: string, i: number): void {
  var a = c.nest!.asks.filter(function (x) { return x.id === id; })[0], o = a && a.options[i], d = o && nestFind(c, o.gets || o.sells), own = nestOf(s)[role];
  if (!o || !d) return;
  if (o.gets && !nestCant(s, c, role, d.id)) {
    if (own.want === d.id) nestRefund(s, role);
    nestArrive(s, c, role, d, role);
  } else if (o.sells) {
    own.got = own.got.filter(function (g) { return g.id !== d!.id; });
    nestPay(s.persons![role], -d.price);
    nestTell(s, { role: role, kind: "sold", id: d.id, amt: d.price, text: "" });
  }
}

/** 内容修复（save.ts 的 lifeRepair）：已经没有的东西收走 */
function nestRepair(s: LifeState, c: Content, notes: string[]): void {
  if (s.keepsake) ROLES.forEach(function (r) { var k = s.keepsake![r]; if (k && !nestFind(c, k.id)) { notes.push("keepsake." + r + " 的 " + k.id + " 已不存在，摘掉"); delete s.keepsake![r]; } });
  if (!s.nest) return;
  ROLES.forEach(function (r) {
    var o = s.nest![r], kept = o.got.filter(function (g) { return !!nestFind(c, g.id); });
    if (kept.length < o.got.length) { notes.push("nest." + r + " 有 " + (o.got.length - kept.length) + " 样东西已不存在，收走"); o.got = kept; }
    if (o.house && !nestFind(c, o.house)) { notes.push("nest." + r + " 的房子 " + o.house + " 已不存在，搬回去"); delete o.house; delete o.at; }
    if (o.want && !nestFind(c, o.want)) { notes.push("nest." + r + " 攒着的 " + o.want + " 已不存在，钱退回去"); if (s.persons) nestRefund(s, r); else { delete o.want; delete o.pot; } }
    if (o.old && !nestFind(c, o.old)) { notes.push("nest." + r + " 换下来的 " + o.old + " 已不存在，收走"); delete o.old; }
    var ids = (s.works || []).map(function (w) { return w.id; });
    if (o.hang) o.hang = o.hang.filter(function (id) { return ids.indexOf(id) >= 0; });
  });
}
