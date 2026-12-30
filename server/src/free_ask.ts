// 做着做着有人来问一句（docs/PURSUITS.md 第 3c 节，内容在 content/pursuits/asks.yaml）：八九分钟一回，两样里挑一样，
// 不挑就过去了，手上的活一直没停。纯函数；掷骰子用 freeRand，不动主线的随机数。

interface FreeAskOption { label: string; text: string; mood?: number; money?: number; spark?: boolean; xp?: number; close?: number }
/** p 只在练这样爱好的时候问。now、wait 只有口子（parts.ts）用：now 马上摆，不等那八九分钟（十分钟最多插一回，ta 是真人叫的，不受这条管）；wait 自己定摆几秒；who 来的是谁，原样发给客户端 */
interface FreeAskDef { id: string; line?: string; p?: string; now?: boolean; ta?: boolean; wait?: number; who?: string; ages?: [number, number]; lv?: number; duo?: boolean; /** 在屋里才说得通 */ home?: boolean; /** 没人按、自己起的头（两个人那条线的打赌、起头、搭把手）：两个真人时几件合着隔一阵才来一件 */ soft?: boolean; text: string; options: FreeAskOption[] }
interface PursuitContent { asks: FreeAskDef[] }
interface FreeState {
  /** 正等着谁答：left 还等几秒 */
  knock?: { n: number; id: string; role: Role; left: number; /** 口子当场拼的那件：谁的，原样存着 */ part?: string; def?: FreeAskDef; /** 问的是 from，他说「听 TA 的」，这会儿等 role 拿主意 */ from?: Role; /** 换过去之前原来怎么说的 */ own?: string; /** 第三样「听 TA 的」摆着 */ may?: true };
  /** 两个真人时，自己起头的那种还要歇多久 */
  nextSoft?: number;
  /** 口子那边等不得的，隔几秒看一回 */
  nextNow?: number;
  nextTa?: number;
  /** 还要多久才能再插一件急事 */
  hushNow?: number;
  /** 近来是哪几个口子来问的，先来的在前：下一回先让最久没开口的那家 */
  spoke?: string[];
  nextKnock?: number;
  /** 没人答就过去了的，还要歇多少秒才再问 */
  missed?: { [askId: string]: number };
  /** 近来问过的，别老问那几件 */
  knocked?: string[];
}

/** 两回之间隔多少秒，问话摆多久。按现实里的钟算：快进的时候不会问得更勤，也来得及看 */
var ASK_GAP = [450, 570];
var ASK_WAIT = 50;
var ASK_KEEP = 40;

/** 口子的急事多久看一回；问过一件以后歇多久；急事自己多久才能再插一回，插了以后平常那回至少再等多久。合起来一小时十回上下 */
var ASK_LOOK = 2;
var ASK_NOW = 45;
var ASK_TA = 0.5;
var ASK_HOT = 600;
var ASK_PUSH = 270;
/** 两个真人一起玩：两个人的急话不再把街坊、上班的往后推四分半，只留这么久喘口气；轮到别家的时候几成先问街坊、同事、家里；
 *  没人按、自己起的头几件合着隔多久来一件；「听 TA 的」等 TA 多久，听一回亲近多少 */
var ASK_TWO = { push: 40, part: 0.9, soft: 600, let: 35, close: 0.8 };
/** 没人答就过去了的同一件，至少歇这么久再问 */
var ASK_REST = 900;

function freeAskOf(s: LifeState, c: Content, id: string): FreeAskDef | null {
  var k = s.free && s.free.knock;
  if (k && k.id === id && k.def) return k.def;
  return c.pursuits!.asks.filter(function (a) { return a.id === id; })[0] || null;
}

/** 口子那边这会儿想问这个人的 */
function freeAskParts(s: LifeState, c: Content, role: Role): { key: string; def: FreeAskDef }[] {
  var rest = s.free!.missed || {};
  return lifeParts().reduce(function (out: { key: string; def: FreeAskDef }[], p) {
    return out.concat((p.asks ? p.asks(s, c, role) : []).filter(function (a) { return !rest[a.id]; }).map(function (a) { return { key: p.key, def: a }; }));
  }, []);
}

/** 好几家都有话：只留最久没开口的那一家的，一家里头照它自己排的先后 */
function freeAskTurn(s: LifeState, all: { key: string; def: FreeAskDef }[]): { key: string; def: FreeAskDef }[] {
  var spoke = s.free!.spoke || [], first = all.reduce(function (k: string, x) { return !k || spoke.indexOf(x.key) < spoke.indexOf(k) ? x.key : k; }, "");
  return all.filter(function (x) { return x.key === first; });
}

/** 一件里的空当场填好，同一个空填同一个；来的人、东西回回不一样。不用填的原样 */
function freeAskFill(s: LifeState, c: Content, a: FreeAskDef): FreeAskDef | null {
  if (JSON.stringify(a).indexOf("{who}") < 0 && !/\{(thing|place|when)\}/.test(JSON.stringify(a))) return null;
  var got: { [slot: string]: string } = {}, fill = function (t: string) {
    return t.replace(/\{(\w+)\}/g, function (all, k) { return got[k] || (got[k] = slotFill(s, c, all)); });
  };
  var out = JSON.parse(JSON.stringify(a)) as FreeAskDef;
  out.text = fill(a.text);
  out.options.forEach(function (o) { o.text = fill(o.text); });
  return out;
}

/** 两个都是真人，都停在这儿做着自己的 */
function freeTwo(s: LifeState): boolean {
  var f = s.free!, a = f.who.qing, b = f.who.mei;
  return !!a && !!b && !a.self && !b.self && !a.err && !b.err && freeAlive(s, "qing") && freeAlive(s, "mei");
}

/** 街坊、同事来问，两个真人都在：多一样「听 TA 的」，点了就换对门替他拿主意 */
function freeAskMay(s: LifeState, role: Role, a: FreeAskDef): FreeAskDef {
  var out: FreeAskDef = { id: a.id, text: a.text, options: a.options.concat([{ label: "听" + pairNick(s, lifeOther(role)) + "的", text: "" }]) };
  if (a.who) out.who = a.who;
  return out;
}

function freeAskPut(s: LifeState, role: Role, a: FreeAskDef, part?: string, def?: FreeAskDef | null): void {
  var f = s.free!, d = f.who[role];
  f.knocked = (f.knocked || []).concat([a.id]).slice(-ASK_KEEP);
  f.knock = { n: d ? d.k : 0, id: a.id, role: role, left: a.wait || ASK_WAIT };
  if (def) f.knock.def = def;
  if (part) { f.knock.part = part; f.knock.def = a; f.spoke = (f.spoke || []).filter(function (k) { return k !== part; }).concat([part]); }
  var one = def || a;
  if (part !== "pair" && !a.ta && one.options.length === 2 && freeTwo(s)) { f.knock.def = freeAskMay(s, role, one); f.knock.may = true; }
}

/** 说给来问的那个人听的，换对门看：话外头的「你」换成 TA 的名字，引号里人家当面说的不动 */
function freeAskTold(t: string, name: string): string {
  return t.split("「").map(function (x, i) {
    var at = i ? x.indexOf("」") + 1 : 0;
    return x.slice(0, at) + x.slice(at).replace(/你(?!们|俩)/g, name);
  }).join("「");
}

/** 「听 TA 的」：同一件换对门来答，挑中的还算在来问的那个人头上 */
function freeAskLet(s: LifeState, role: Role): void {
  var k = s.free!.knock!, a = k.def!, you = lifeOther(role);
  delete k.may;
  k.own = a.text;
  k.from = role; k.role = you; k.left = ASK_TWO.let;
  k.def = { id: a.id, text: pairNick(s, role) + "问你的主意：\n" + freeAskTold(a.text, pairNick(s, role)), options: a.options.slice(0, 2) };
  if (a.who) k.def.who = a.who;
}

/** TA 没顾上：还给来问的那个人自己挑。换个 id，那边的屏幕才当新的一件摆出来 */
function freeAskBack(s: LifeState): void {
  var k = s.free!.knock!, a = k.def!, from = k.from!;
  k.role = from; k.left = ASK_WAIT; k.id = a.id + "_b";
  delete k.from;
  k.def = { id: a.id, text: pairNick(s, lifeOther(from)) + "没顾上，你自己定。\n" + k.own, options: a.options };
  if (a.who) k.def.who = a.who;
  delete k.own;
}

/** 走一跳：到点了就挑一件问。只问人点着做的，替自己过日子的那个不问 */
function freeAskTick(s: LifeState, c: Content, sec: number): void {
  var f = s.free!, rest = f.missed;
  if (rest) {
    f.missed = {};
    for (var gone in rest) if (rest[gone] > sec) f.missed[gone] = rest[gone] - sec;
    if (!Object.keys(f.missed).length) delete f.missed;
  }
  if (f.nextSoft) f.nextSoft = Math.max(0, f.nextSoft - sec);
  if (f.knock) {
    f.knock.left -= sec;
    if (f.knock.from && (f.knock.left <= 0 || !freeAlive(s, f.knock.role) || !f.who[f.knock.role]) && freeAlive(s, f.knock.from)) { freeAskBack(s); return; }
    if (f.knock.left <= 0) { f.missed = f.missed || {}; f.missed[f.knock.def ? f.knock.def.id : f.knock.id] = ASK_REST; }
    if (f.knock.left <= 0 || (!f.knock.part && !f.who[f.knock.from || f.knock.role]) || !freeAlive(s, f.knock.role)) { delete f.knock; f.nextNow = ASK_NOW; }
    return;
  }
  var two = freeTwo(s);
  // 等不得的：手上没活的人也问得着
  if (f.hushNow) f.hushNow = Math.max(0, f.hushNow - sec);
  f.nextNow = (f.nextNow === undefined ? ASK_LOOK : f.nextNow) - sec;
  // TA 亲手点了叫我的（ta）不等那四十几秒：对面正看着屏幕等回话
  f.nextTa = (f.nextTa || 0) - sec;
  if (f.nextTa <= 0 || f.nextNow <= 0) {
    var full = f.nextNow <= 0;
    f.nextTa = ASK_TA;
    if (full) f.nextNow = ASK_LOOK;
    for (var i = 0; i < ROLES.length; i++) {
      var who = ROLES[(i + f.day) % 2], own0 = f.who[who];
      if (!freeAlive(s, who) || (own0 && (own0.self || own0.err))) continue;
      var you = f.who[lifeOther(who)], live = !(you && you.self); // 对门是电脑陪着的，没人在屏幕那头等：不算亲手叫的，照样排队
      var press = freeAskParts(s, c, who).filter(function (x) { return !!x.def.now && !(two && x.def.soft && f.nextSoft) && ((!!x.def.ta && live) || (full && !f.hushNow)); });
      var hot = press.filter(function (x) { return !!x.def.ta && live; })[0] || freeAskTurn(s, press)[0]; // 真人叫的最先
      if (hot) {
        freeAskPut(s, who, hot.def, hot.key);
        if (!(hot.def.ta && live)) f.hushNow = ASK_HOT;
        if (hot.def.soft) f.nextSoft = ASK_TWO.soft;
        f.nextKnock = Math.max(f.nextKnock || 0, two ? ASK_TWO.push : ASK_PUSH);
        return;
      }
    }
  }
  if (f.nextKnock === undefined) f.nextKnock = ASK_GAP[0] * 0.6;
  f.nextKnock -= sec;
  if (f.nextKnock > 0) return;
  var roles = ROLES.filter(function (r) { var d = f.who[r]; return !!d && !d.self && d.st === "do" && freeAlive(s, r); });
  if (!roles.length) { f.nextKnock = 20; return; }
  var role = roles[Math.floor(freeRand(s) * roles.length)], d = f.who[role]!, line = pursuitFind(c, d.id)!.line, age = lifeAgeAt(s.turn), lv = pursuitLv(s.persons![role], d.id);
  var past = f.knocked || [], other = lifeOther(role), ta = f.who[other];
  f.nextKnock = ASK_GAP[0] + freeRand(s) * (ASK_GAP[1] - ASK_GAP[0]);
  // 口子那边有话（街坊、同事、家里），一半让给它们；两个真人时多半让给它们，来问哪个人都行，先挑最久没开口的那家
  var calm = function (r: Role): { key: string; def: FreeAskDef }[] { return freeAskParts(s, c, r).filter(function (x) { return !x.def.now && past.indexOf(x.def.id) < 0; }); };
  var theirs = freeAskTurn(s, calm(role)), asked = role;
  if (two) {
    var mine = calm(role).filter(function (x) { return x.key !== "pair"; }), yours = (ta && ta.st === "do" ? calm(other) : []).filter(function (x) { return x.key !== "pair"; }), next = freeAskTurn(s, mine.concat(yours))[0];
    if (next) {
      if (!mine.some(function (x) { return x.key === next.key; })) { asked = other; mine = yours; }
      theirs = mine.filter(function (x) { return x.key === next.key; });
    }
  }
  if (theirs.length && freeRand(s) < (two ? ASK_TWO.part : 0.5)) { var t = theirs[Math.floor(freeRand(s) * theirs.length)]; freeAskPut(s, asked, t.def, t.key); return; }
  // 写到 TA 的那几件：对门是真人、手上正忙着，就别替 TA 说话
  var both = freeAlive(s, other) && (!ta || !!ta.self);
  var may = c.pursuits!.asks.filter(function (a) {
    return (!a.line || a.line === line) && (!a.p || a.p === d.id) && (!a.ages || (age >= a.ages[0] && age <= a.ages[1])) && lv >= (a.lv || 0) && (!a.duo || both) && !(a.home && line === "sport");
  });
  var can = may.filter(function (a) { return past.indexOf(a.id) < 0; });
  if (!can.length) { // 能问的都问过一圈了：忘掉早先那一半，近来那几件还是不问
    past = f.knocked = past.slice(-Math.floor(may.length / 2));
    can = may.filter(function (a) { return past.indexOf(a.id) < 0; });
  }
  if (!can.length) return;
  var own = can.filter(function (a) { return !!a.line || !!a.p; });
  if (own.length && freeRand(s) < 0.7) can = own; // 一多半认得手上在做什么
  var open = can.filter(function (a) { return a.text.indexOf("{") >= 0; });
  if (open.length && freeRand(s) < 0.5) can = open; // 一半挑当场填名字的，写死的留着慢慢用
  var one = can[Math.floor(freeRand(s) * can.length)];
  freeAskPut(s, role, one, undefined, freeAskFill(s, c, one));
}

/** 答一样。做不了返回原因。替 TA 拿主意的，账全算在来问的那个人（own）头上 */
function freeAskPick(s: LifeState, c: Content, role: Role, at: number): string | null {
  var f = s.free, k = f && f.knock;
  if (!f || !k || k.role !== role) return null;
  if (k.may && at === 2) {
    if (freeTwo(s)) { freeAskLet(s, role); return null; }
    return pairNick(s, lifeOther(role)) + "这会儿不在，你自己定";
  }
  var own = k.from || role, a = freeAskOf(s, c, k.id), o = a && a.options[at], p = s.persons![own], d = f.who[own];
  if (!a || !o || (!d && !k.part)) return null;
  if (o.money && p.money + o.money < 0) return k.from ? pairNick(s, own) + "兜里不够" : "兜里不够";
  if (o.money) p.money = Math.round((p.money + o.money) * 10) / 10;
  if (o.mood) lifeApplySelf(p, { mood: o.mood });
  if (o.close) lifeApplyBond(s, c, { close: o.close });
  if (o.spark && d) d.spark = Math.max(d.spark, c.pursuits!.spark.rounds);
  if (o.xp && d) d.gift = (d.gift || 0) + o.xp; // 跟下一轮一起涨：升了级，横幅和新做法才跟得上
  delete f.knock;
  f.nextNow = ASK_NOW;
  if (o.text) f.visit = { n: (f.visit ? f.visit.n : 0) + 1, text: k.from ? pairNick(s, role) + "说「" + o.label + "」。" + o.text : o.text, role: own };
  var part = k.part && partFind(k.part);
  if (part && part.picked) part.picked(s, c, own, a.id, at);
  if (k.from) { lifeApplyBond(s, c, { close: ASK_TWO.close }); pairHeed(s, c, role, o); }
  return null;
}

/** 给客户端的：谁、问什么、两样怎么写 */
function freeAskView(s: LifeState, c: Content): any {
  var k = s.free && s.free.knock, a = k && freeAskOf(s, c, k.id);
  if (!k || !a) return null;
  var out: any = { role: k.role, id: k.id, text: a.text, options: a.options.map(function (o) { return o.money && o.money < 0 ? o.label + " · 花 " + moneyText(-o.money, moneyGrown(s)) : o.label; }) };
  if (k.part) out.part = k.part;
  if (k.from) out.from = k.from;
  if (a.who) out.who = a.who;
  return out;
}
