// 做着做着有人来问一句（docs/PURSUITS.md 第 3c 节，内容在 content/pursuits/asks.yaml）：八九分钟一回，两样里挑一样，
// 不挑就过去了，手上的活一直没停。纯函数；掷骰子用 freeRand，不动主线的随机数。

interface FreeAskOption { label: string; text: string; mood?: number; money?: number; spark?: boolean; xp?: number; close?: number }
interface FreeAskDef { id: string; line?: string; ages?: [number, number]; lv?: number; duo?: boolean; text: string; options: FreeAskOption[] }
interface PursuitContent { asks: FreeAskDef[] }
interface FreeState {
  /** 正等着谁答：left 还等几分钟 */
  knock?: { n: number; id: string; role: Role; left: number };
  nextKnock?: number;
  /** 近来问过的，别老问那几件 */
  knocked?: string[];
}

/** 两回之间隔多少分钟，问话摆多久。都按平常快慢的钟算：快进的时候不会问得更勤，也来得及看 */
var KNOCK_GAP = [1300, 1900];
var KNOCK_WAIT = 150;
var KNOCK_KEEP = 14;

function freeAskOf(c: Content, id: string): FreeAskDef | null {
  return c.pursuits!.asks.filter(function (a) { return a.id === id; })[0] || null;
}

/** 走一跳：到点了就挑一件问。只问人点着做的，替自己过日子的那个不问 */
function freeAskTick(s: LifeState, c: Content, min: number): void {
  var f = s.free!;
  if (f.knock) {
    f.knock.left -= min;
    if (f.knock.left <= 0 || !f.who[f.knock.role]) delete f.knock;
    return;
  }
  if (f.nextKnock === undefined) f.nextKnock = KNOCK_GAP[0] * 0.6;
  f.nextKnock -= min;
  if (f.nextKnock > 0) return;
  var roles = ROLES.filter(function (r) { var d = f.who[r]; return !!d && !d.self && d.st === "do" && freeAlive(s, r); });
  if (!roles.length) { f.nextKnock = 60; return; }
  var role = roles[Math.floor(freeRand(s) * roles.length)], d = f.who[role]!, line = pursuitFind(c, d.id)!.line, age = lifeAgeAt(s.turn), lv = pursuitLv(s.persons![role], d.id);
  var past = f.knocked || [], other = lifeOther(role), ta = f.who[other];
  // 写到 TA 的那几件：对门是真人、手上正忙着，就别替 TA 说话
  var both = freeAlive(s, other) && (!ta || !!ta.self);
  var can = c.pursuits!.asks.filter(function (a) {
    return past.indexOf(a.id) < 0 && (!a.line || a.line === line) && (!a.ages || (age >= a.ages[0] && age <= a.ages[1])) && lv >= (a.lv || 0) && (!a.duo || both);
  });
  f.nextKnock = KNOCK_GAP[0] + freeRand(s) * (KNOCK_GAP[1] - KNOCK_GAP[0]);
  if (!can.length) { f.knocked = past.slice(-3); return; }
  var own = can.filter(function (a) { return !!a.line; });
  if (own.length && freeRand(s) < 0.7) can = own; // 一多半认得手上在做什么
  var a = can[Math.floor(freeRand(s) * can.length)];
  f.knocked = past.concat([a.id]).slice(-KNOCK_KEEP);
  f.knock = { n: d.k, id: a.id, role: role, left: KNOCK_WAIT };
}

/** 答一样。做不了返回原因 */
function freeAskPick(s: LifeState, c: Content, role: Role, at: number, logs: LogEntry[]): string | null {
  var f = s.free, k = f && f.knock;
  if (!f || !k || k.role !== role) return null;
  var a = freeAskOf(c, k.id), o = a && a.options[at], p = s.persons![role], d = f.who[role];
  if (!a || !o || !d) return null;
  if (o.money && p.money + o.money < 0) return "兜里不够";
  if (o.money) p.money = Math.round((p.money + o.money) * 10) / 10;
  if (o.mood) lifeApplySelf(p, { mood: o.mood });
  if (o.close) lifeApplyBond(s, c, { close: o.close });
  if (o.spark) d.spark = Math.max(d.spark, c.pursuits!.spark.rounds);
  if (o.xp) { var got = pursuitGain(s, c, role, pursuitFind(c, d.id)!, o.xp, 10, { xp: 0, s: {}, money: 0 }); for (var i = 0; i < got.length; i++) logs.push(got[i]); }
  delete f.knock;
  f.visit = { n: (f.visit ? f.visit.n : 0) + 1, text: o.text, role: role };
  return null;
}

/** 给客户端的：谁、问什么、两样怎么写 */
function freeAskView(s: LifeState, c: Content): any {
  var k = s.free && s.free.knock, a = k && freeAskOf(c, k.id);
  if (!k || !a) return null;
  return { role: k.role, id: a.id, text: a.text, options: a.options.map(function (o) { return o.money && o.money < 0 ? o.label + " · 花 " + -o.money : o.label; }) };
}
