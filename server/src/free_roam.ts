// 换个地方（docs/PURSUITS.md 3i，内容在 content/pursuits/roam.yaml）：停下来的日子里天一亮，隔三差五带上手上的家伙，去好看的地方练。
// 点的还是那一样，练的还是那一种，换的是坐在哪儿。两个人都带得走就一块儿去。头一天在点的时候说好的地方，三天里有一天在家。

interface RoamPlace { sp: string; name: string; only?: string[]; not?: string[]; seasons?: string[]; see: { text: string; mood: number; seasons?: string[] }[] }
interface PursuitContent { roam: { with: { [id: string]: string }; ways: { [id: string]: string[] }; places: RoamPlace[] } }

interface FreeState {
  /** 今天去哪个点位；没有就是在老地方 */
  roam?: string;
  /** 今天这处是头一回来：客户端自动留张相片 */
  first?: boolean;
  /** 近来去过的，先不再去 */
  went?: string[];
}
interface LifeState {
  /** 这辈子带着手上的活去过哪几处（点位的 id）。头一回去的那天有灵感 */
  roamed?: string[];
}

/** 近来去过的这几处先不去 */
var ROAM_KEEP = 5;
/** 逢几天在家待一天 */
var ROAM_HOME = 3;
/** 两个人在一处，各往旁边让开这么多 */
var ROAM_BESIDE = 75;

function roamPlace(c: Content, sp: string | undefined): RoamPlace | null {
  var list = c.pursuits!.roam.places;
  for (var i = 0; sp && i < list.length; i++) if (list[i].sp === sp) return list[i];
  return null;
}

/** 画面上是哪一季，和客户端 life_time.gd 的 season_of 一个算法：小时候照节气，念书照学期，往后一回合一年，轮着来 */
function roamSeason(s: LifeState, x: { seasons?: string[] }): boolean {
  var t = lifeTimeAt(s.turn), now = t.season || (t.stage === "teen" ? (t.label.indexOf("上学期") >= 0 ? "autumn" : "spring") : SEASON_ORDER[s.turn % 4]);
  return !x.seasons || x.seasons.indexOf(now) >= 0;
}

/** 这种做法带不带得走。冲着 TA 的不挪：两个人已经凑在一处了 */
function roamCan(c: Content, def: PursuitDef, way: PursuitWay): boolean {
  var R = c.pursuits!.roam, own = R.ways[def.id];
  if (!R.with[def.id] || way.near) return false;
  return own ? own.indexOf(way.id) >= 0 : !!way.anywhere;
}

/** 这个人今天去不去得了那儿 */
function roamOpen(s: LifeState, c: Content, role: Role, id: string, place: RoamPlace): boolean {
  if (!roamSeason(s, place) || (place.only && place.only.indexOf(id) < 0) || (place.not && place.not.indexOf(id) >= 0)) return false;
  var a = s.world!.actors[role]!, sp = palSpotOf(c, place.sp), z = sp && palZoneOf(c, sp.zone), sc = sp && palSceneOf(c, sp.scene);
  return !!sp && !!z && !!sc && !birthZoneShut(s, z, role) && (worldSceneAt(c, a.y) === sc || !worldSceneLock(s, c, sc, role)) && palReach(s, c, role, a)(sp.at[0], sp.at[1]) < Infinity;
}

/** 今天出门的话站哪儿。不出门、这一种带不走、去不了，是 null */
function roamAt(s: LifeState, c: Content, role: Role, def: PursuitDef, way: PursuitWay): { sp: null; to: [number, number] } | null {
  var place = s.free && roamPlace(c, s.free.roam);
  if (!place || !roamCan(c, def, way) || !roamOpen(s, c, role, def.id, place)) return null;
  var at = palSpotOf(c, place.sp)!.at;
  return { sp: null, to: [at[0] + (role === "qing" ? -ROAM_BESIDE : ROAM_BESIDE), at[1]] };
}

/** 天亮了：今天去哪儿。逢三在家；带得走的人里头，一处都去得了的才去 */
function roamDawn(s: LifeState, c: Content): void {
  var f = s.free!, R = c.pursuits!.roam, last = f.roam, who: { r: Role; id: string }[] = [];
  delete f.roam;
  delete f.first;
  if (f.day % ROAM_HOME === 0) return;
  ROLES.forEach(function (r) {
    var d = f.who[r], def = d && !d.hear && freeAlive(s, r) ? pursuitFind(c, d.id) : null, way = def && pursuitWay(def, d!.way);
    if (def && way && roamCan(c, def, way)) who.push({ r: r, id: def.id });
  });
  if (!who.length) return;
  var went = f.went || [], can = R.places.filter(function (p) { return p.sp !== last && went.indexOf(p.sp) < 0 && who.every(function (x) { return roamOpen(s, c, x.r, x.id, p); }); });
  if (!can.length) { f.went = went.slice(-Math.floor(went.length / 2)); return; }
  var place = can[Math.floor(freeRand(s) * can.length)], first = (s.roamed || []).indexOf(place.sp) < 0;
  f.roam = place.sp;
  f.went = went.concat([place.sp]).slice(-ROAM_KEEP);
  if (first) f.first = true;
  if (first) s.roamed = (s.roamed || []).concat([place.sp]);
  who.forEach(function (x) {
    if (!first) return;
    lifeApplySelf(s.persons![x.r], { mood: 8 });
    f.who[x.r]!.spark = Math.max(f.who[x.r]!.spark, c.pursuits!.spark.rounds);
  });
  var one = who.length === 1 ? who[0] : null;
  f.visit = { n: (f.visit ? f.visit.n : 0) + 1, text: (one ? R.with[one.id] : "两个人一块儿") + "，去" + place.name + (first ? "。头一回来" : "") };
  if (one) f.visit.role = one.r;
}

/** 在那儿看得见的 */
function roamSee(s: LifeState, c: Content, role: Role): { text: string; mood: number }[] {
  var place = roamPlace(c, s.free!.roam), sp = place && palSpotOf(c, place.sp), a = s.world!.actors[role]!;
  return place && sp && Math.abs(a.y - sp.at[1]) < 1 ? place.see.filter(function (x) { return roamSeason(s, x); }) : [];
}

/** 内容里去掉的地方不留着 */
function roamRepair(s: LifeState, c: Content, notes: string[]): void {
  var ok = function (sp: string) { return !!roamPlace(c, sp); }, f = s.free;
  if (s.roamed && !s.roamed.every(ok)) { notes.push("roamed 里有没了的地方，去掉"); s.roamed = s.roamed.filter(ok); }
  if (!f) return;
  if (f.roam && !ok(f.roam)) { notes.push("free.roam " + f.roam + " 已不存在，作废"); delete f.roam; delete f.first; }
  if (f.went && !f.went.every(ok)) f.went = f.went.filter(ok);
}
