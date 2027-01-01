// 轮着来（docs/PURSUITS.md 3f）：点一下，这样爱好里会的几种自己换着来。开了新的先去试，做成一样换一样，累了挑轻省的，伤着了挑伤着也能干的。
// 点了哪一种就一直做那一种的，不归这儿管。

interface FreeDoing {
  /** 轮着来：近来换过哪几种，头一个是这会儿的 */
  mix?: string[];
}

/** 客户端点「轮着来」，way 写这个 */
var MIX_WAY = "mix";
/** 一种少说做几轮再换；一直没做成什么，做满几轮也换 */
var MIX_LEAST = 5;
var MIX_MOST = 15;
/** 近来换过的记几种 */
var MIX_KEEP = 16;

/** 这种做法手上有没有还没做成过的，做到几成（没有是 -1） */
function mixMake(s: LifeState, role: Role, def: PursuitDef, way: PursuitWay): number {
  var e = pursuitOf(s.persons![role], def.id), m = e && pursuitNext(s, role, way, e, s.free ? freeMate(s, role) : null);
  if (!e) return way.makes.length ? 0 : -1;
  return !m || (m.again && e.done && e.done[m.id]) ? -1 : ((e.wip && e.wip[m.id]) || 0) / m.rounds;
}

/** 下一种练什么。past 是近来练过的，头一个是这会儿的 */
function mixNext(s: LifeState, c: Content, role: Role, def: PursuitDef, past: string[], at?: string): PursuitWay | null {
  var doing = s.free && s.free.who[role], stay = at || (doing && doing.id === def.id ? doing.town : undefined);
  var p = s.persons![role], lv = pursuitLv(p, def.id), here = worldSceneAt(c, s.world!.actors[role]!.y), best: PursuitWay | null = null, bv = 0;
  var want = p.aims ? ["now", "years"].map(function (k) { var a = p.aims![k]; return a && a.do && a.do[0] === def.id ? a.do[1] : ""; }) : [];
  def.ways.forEach(function (w) {
    if (w.who === "duo" || w.near || pursuitCant(s, c, role, def, w)) return; // 得凑上 TA 的，留给人自己点
    var at = freePlace(s, c, role, w, stay);
    if (!at || (stay && at.town !== stay)) return; // 城里：坐下了就在这儿轮，不来回跑
    var i = past.indexOf(w.id), sc = worldSceneAt(c, at.to[1]), make = mixMake(s, role, def, w);
    var v = (i < 0 ? MIX_KEEP / 2 : i / 2) + w.lv * 0.25 + (w.xp - 1) * 2 + (make >= 0 ? 1.5 + make : 0) + (sc === here ? 1 : 0) + freeRand(s) * 1.5;
    if (i < 0 && w.lv === lv) v += 6; // 刚会的，先去试试
    if (want.indexOf(w.id) >= 0) v += 2.5; // 挂着的盼头要的那种
    if (p.needs.energy < 35 && (w.needs.energy || 0) < -4) v -= 5;
    if (i === 0) v -= 50; // 就剩这一种才接着
    if (!best || v > bv) { best = w; bv = v; }
  });
  return best;
}

/** 换成 way 接着轮。刚过的那一轮留着，客户端才看得见升级和做成的 */
function mixTurn(s: LifeState, c: Content, role: Role, way: string): boolean {
  var f = s.free!, d = f.who[role]!, id = d.id, past = d.mix || [], last = d.last;
  if (way === d.way || freeDo(s, c, role, id, way, d.self)) return false;
  var now = f.who[role]!;
  now.mix = [way].concat(past.filter(function (x) { return x !== way; })).slice(0, MIX_KEEP);
  if (last) now.last = last;
  return true;
}

/** 一轮过完了，轮着来的看看换不换 */
function mixRound(s: LifeState, c: Content, role: Role, t: PursuitTurn): void {
  var d = s.free!.who[role]!, def = pursuitFind(c, d.id)!;
  if (!d.mix || !((t.open && t.open.length) || (t.made && d.n >= MIX_LEAST) || d.n >= MIX_MOST)) return;
  var way = mixNext(s, c, role, def, d.mix);
  if (way) mixTurn(s, c, role, way.id);
}

/** 手上这种做不下去了（伤着了、岁数过了）：换一种还做得了的。换不了返回 false */
function mixSave(s: LifeState, c: Content, role: Role, why: string): boolean {
  var f = s.free!, d = f.who[role], def = d && pursuitFind(c, d.id), way = d && d.mix && def ? mixNext(s, c, role, def, d.mix) : null;
  if (!way || !mixTurn(s, c, role, way.id)) return false;
  f.visit = { n: (f.visit ? f.visit.n : 0) + 1, text: why.split("。")[0] + "，先去" + way.name, role: role };
  return true;
}
