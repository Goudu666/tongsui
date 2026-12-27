// 头上冒的话里，当场拼的那一份（docs/PURSUITS.md 3e）：想起自己做过的哪一样、这会儿几点、练了多少个钟头、TA 在那头干什么。
// 写死的话听几个钟头就听完了，这一份跟着这个人走：做得越多，想得起来的越多。句子在 content/pursuits/common.yaml 的 echoes。

interface PursuitContent {
  /** not 是哪几条线不说这句（串门的不说「搁在柜子上」）。when 是这会儿几点到几点。{work} 做过的一样、{hours} 练了多少个钟头、{ta} 对门的名字、{way} TA 正做的、{hobby} TA 做的那样爱好、{lv} TA 几级 */
  echoes: { line?: string; not?: string[]; when?: [number, number]; ages?: [number, number]; text: string }[];
}

/** 几级起才有得想 */
var ECHO_LV = 2;
/** 几句里头有几句是这样的 */
var ECHO_ODDS = 0.35;
/** 练了这么多轮以后（四十来分钟），写死的那些都听过了，多半句句是这样的 */
var ECHO_LONG = 120;
var ECHO_ODDS_LONG = 0.65;
/** 练了 n 轮的人，几句里头有几句是当场拼的 */
function echoOdds(n: number): number {
  return n >= ECHO_LONG ? ECHO_ODDS_LONG : ECHO_ODDS;
}

/** 只从近来做成的这么多样里想 */
var ECHO_WORKS = 40;

function echoSay(s: LifeState, c: Content, role: Role, def: PursuitDef, e: PursuitEntry, age: number, mute: { [line: string]: number } | undefined): string | null {
  var f = s.free, you = lifeOther(role), p = s.persons![role], hour = f ? f.min / 60 : 12;
  if (!f || !f.who || e.lv < ECHO_LV) return null;
  var works = (s.works || []).filter(function (w) { return w.by === role && w.p === def.id; }).slice(-ECHO_WORKS);
  var ta = f.who[you], td = ta && !ta.hear && ta.st === "do" && freeAlive(s, you) ? pursuitFind(c, ta.id) : null, tw = td && pursuitWay(td, ta!.way);
  var can = c.pursuits!.echoes.filter(function (x) {
    if ((x.line && x.line !== def.line) || (x.not && x.not.indexOf(def.line) >= 0) || (x.when && (hour < x.when[0] || hour >= x.when[1])) || (x.ages && (age < x.ages[0] || age > x.ages[1]))) return false;
    if (x.text.indexOf("{work}") >= 0 && !works.length) return false;
    if (/\{(ta|way|hobby|lv)\}/.test(x.text) && (!tw || (x.text.indexOf("{lv}") >= 0 && !pursuitLv(s.persons![you], td!.id)))) return false;
    return x.text.indexOf("{hours}") < 0 || e.n >= 50;
  });
  var open = can.filter(function (x) { return x.text.indexOf("{") >= 0; });
  if (e.n >= ECHO_LONG && open.length && freeRand(s) < 0.7) can = open; // 练久了，没有空的那些也听熟了
  for (var i = 0; i < 3 && can.length; i++) {
    var x = can[Math.floor(freeRand(s) * can.length)], w = works[Math.floor(freeRand(s) * works.length)];
    var say = x.text.replace("{work}", w ? "「" + w.title.replace(/[《》「」]/g, "") + "」" : "").replace("{hours}", String(Math.floor(e.n / 10) * 10))
      .replace("{ta}", s.persons![you].name || "").replace("{way}", tw ? tw.name : "").replace("{hobby}", td ? td.name : "").replace("{lv}", td ? String(pursuitLv(s.persons![you], td.id)) : "");
    say = slotFill(s, c, say);
    if (!mute || mute[say] === undefined) return say;
  }
  return null;
}
