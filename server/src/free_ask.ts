// 做着做着有人来问一句（docs/PURSUITS.md 第 3c 节，内容在 content/pursuits/asks.yaml）：八九分钟一回，两样里挑一样，
// 不挑就过去了，手上的活一直没停。纯函数；掷骰子用 freeRand，不动主线的随机数。

interface FreeAskOption { label: string; text: string; mood?: number; money?: number; spark?: boolean; xp?: number; close?: number }
/** p 只在练这样爱好的时候问。now、wait 只有口子（parts.ts）用：now 马上摆，不等那八九分钟（十分钟最多插一回，ta 是真人叫的，不受这条管）；wait 自己定摆几秒；who 来的是谁，原样发给客户端 */
interface FreeAskDef { id: string; line?: string; p?: string; now?: boolean; ta?: boolean; wait?: number; who?: string; ages?: [number, number]; lv?: number; duo?: boolean; /** 在屋里才说得通 */ home?: boolean; text: string; options: FreeAskOption[] }
interface PursuitContent { asks: FreeAskDef[] }
interface FreeState {
  /** 正等着谁答：left 还等几秒 */
  knock?: { n: number; id: string; role: Role; left: number; /** 口子当场拼的那件：谁的，原样存着 */ part?: string; def?: FreeAskDef };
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

function freeAskPut(s: LifeState, role: Role, a: FreeAskDef, part?: string, def?: FreeAskDef | null): void {
  var f = s.free!, d = f.who[role];
  f.knocked = (f.knocked || []).concat([a.id]).slice(-ASK_KEEP);
  f.knock = { n: d ? d.k : 0, id: a.id, role: role, left: a.wait || ASK_WAIT };
  if (def) f.knock.def = def;
  if (part) { f.knock.part = part; f.knock.def = a; f.spoke = (f.spoke || []).filter(function (k) { return k !== part; }).concat([part]); }
}

/** 走一跳：到点了就挑一件问。只问人点着做的，替自己过日子的那个不问 */
function freeAskTick(s: LifeState, c: Content, sec: number): void {
  var f = s.free!, rest = f.missed;
  if (rest) {
    f.missed = {};
    for (var gone in rest) if (rest[gone] > sec) f.missed[gone] = rest[gone] - sec;
    if (!Object.keys(f.missed).length) delete f.missed;
  }
  if (f.knock) {
    f.knock.left -= sec;
    if (f.knock.left <= 0) { f.missed = f.missed || {}; f.missed[f.knock.id] = ASK_REST; }
    if (f.knock.left <= 0 || (!f.knock.part && !f.who[f.knock.role]) || !freeAlive(s, f.knock.role)) { delete f.knock; f.nextNow = ASK_NOW; }
    return;
  }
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
      var press = freeAskParts(s, c, who).filter(function (x) { return !!x.def.now && ((!!x.def.ta && live) || (full && !f.hushNow)); });
      var hot = press.filter(function (x) { return !!x.def.ta && live; })[0] || freeAskTurn(s, press)[0]; // 真人叫的最先
      if (hot) {
        freeAskPut(s, who, hot.def, hot.key);
        if (!(hot.def.ta && live)) f.hushNow = ASK_HOT;
        f.nextKnock = Math.max(f.nextKnock || 0, ASK_PUSH);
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
  // 口子那边有话（街坊、同事、家里），一半让给它们
  var theirs = freeAskTurn(s, freeAskParts(s, c, role).filter(function (x) { return !x.def.now && past.indexOf(x.def.id) < 0; }));
  if (theirs.length && freeRand(s) < 0.5) { var t = theirs[Math.floor(freeRand(s) * theirs.length)]; freeAskPut(s, role, t.def, t.key); return; }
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

/** 答一样。做不了返回原因 */
function freeAskPick(s: LifeState, c: Content, role: Role, at: number): string | null {
  var f = s.free, k = f && f.knock;
  if (!f || !k || k.role !== role) return null;
  var a = freeAskOf(s, c, k.id), o = a && a.options[at], p = s.persons![role], d = f.who[role];
  if (!a || !o || (!d && !k.part)) return null;
  if (o.money && p.money + o.money < 0) return "兜里不够";
  if (o.money) p.money = Math.round((p.money + o.money) * 10) / 10;
  if (o.mood) lifeApplySelf(p, { mood: o.mood });
  if (o.close) lifeApplyBond(s, c, { close: o.close });
  if (o.spark && d) d.spark = Math.max(d.spark, c.pursuits!.spark.rounds);
  if (o.xp && d) d.gift = (d.gift || 0) + o.xp; // 跟下一轮一起涨：升了级，横幅和新做法才跟得上
  delete f.knock;
  f.nextNow = ASK_NOW;
  if (o.text) f.visit = { n: (f.visit ? f.visit.n : 0) + 1, text: o.text, role: role };
  var part = k.part && partFind(k.part);
  if (part && part.picked) part.picked(s, c, role, a.id, at);
  return null;
}

/** 给客户端的：谁、问什么、两样怎么写 */
function freeAskView(s: LifeState, c: Content): any {
  var k = s.free && s.free.knock, a = k && freeAskOf(s, c, k.id);
  if (!k || !a) return null;
  var out: any = { role: k.role, id: a.id, text: a.text, options: a.options.map(function (o) { return o.money && o.money < 0 ? o.label + " · 花 " + moneyText(-o.money, moneyGrown(s)) : o.label; }) };
  if (k.part) out.part = k.part;
  if (a.who) out.who = a.who;
  return out;
}
