// 能走的城（docs/WALK.md「规则装在包里」）：人在城图上站哪儿。
//
// 客户端在 MOVE 里带一样 c = [往东几米, 往北几米, 离地几米, 朝哪（弧度，0 朝南、π/2 朝东）]，WORLD.actors[谁].c 原样发回。
// 横版的 x、y 不动：点位、出口、听得见听不见这些老规则照旧认它。没带过 c 的（横版）这一栏一直没有。
// 走得快不快、撞没撞墙由客户端管：两个人自己玩，不防作弊，只挡住坏数据。

interface Actor {
  /** 在城图上站哪儿（米）：[x, y, 离地, 朝哪]。只有走着玩的客户端会报 */
  c?: [number, number, number, number];
  /** 在城的哪一块（城图「场景」的 id）：两块里的人谁也看不见谁 */
  b?: string;
  /** 在地铁站里（b 那一块的站）：[东, 高, 南, 朝哪, 几号线, 车在干什么, 停哪一侧, 这一趟第几秒, 车听不听这台的]。站里自己的坐标，规则不看，原样给对面那台 */
  u?: number[];
  /** 日子照着心思自己过，人在街上接着逛：x、y 归替他过日子的那个，由头认脚底下的 c */
  o?: boolean;
}

interface CityState {
  /** 各自去过城的哪几块：地图上点一下就到的是去过的 */
  area?: { [R in Role]?: string[] };
}

/** 城图再怎么扩也出不了这么远 */
var CITY_FAR = 2000;

/** 报上来的那四个数收不收。收了记在人身上；b 是哪一块，没说就当和从前一样 */
function cityMove(s: LifeState, role: Role, c: any, b?: any): boolean {
  var a = s.world && s.world.actors[role];
  if (!a || !Array.isArray(c) || c.length !== 4) return false;
  for (var i = 0; i < 4; i++) if (typeof c[i] !== "number" || !isFinite(c[i]) || Math.abs(c[i]) > CITY_FAR) return false;
  a.c = [cityRound(c[0]), cityRound(c[1]), cityRound(c[2]), cityRound(c[3])];
  if (typeof b === "string" && /^[a-z]{1,16}$/.test(b) && a.b !== b) { a.b = b; cityArrive(s, role, b); }
  return true;
}

/** 站里的那几个数：没带就是在街上 */
function cityUnder(a: Actor | null | undefined, u: any): void {
  if (!a) return;
  if (Array.isArray(u) && u.length === 9 && u.every(function (v: any) { return typeof v === "number" && isFinite(v) && Math.abs(v) <= 1000; })) a.u = u.map(cityRound);
  else delete a.u;
}

/** 头一回踏进哪一块，记一笔。最多记三十块，坏数据撑不大存档 */
function cityArrive(s: LifeState, role: Role, b: string): void {
  var all = cityOf(s), area = all.area || (all.area = {}), mine = area[role] || (area[role] = []);
  if (mine.indexOf(b) < 0 && mine.length < 30) mine.push(b);
}

function cityRound(v: number): number {
  return Math.round(v * 100) / 100;
}

/** 两个人在城图上隔多远（米），在两块里就是够不着；有一个没报过是 null */
function cityGap(s: LifeState): number | null {
  var w = s.world, q = w && w.actors.qing && w.actors.qing.c, m = w && w.actors.mei && w.actors.mei.c;
  if (q && m && w!.actors.qing!.b && w!.actors.mei!.b && w!.actors.qing!.b !== w!.actors.mei!.b) return CITY_FAR;
  return q && m ? Math.sqrt((q[0] - m[0]) * (q[0] - m[0]) + (q[1] - m[1]) * (q[1] - m[1])) : null;
}

/** 走着玩的人走进哪一处（town.ts 的 townAt），就把横版的 x、y 放到那一处头一个点位上：同在一处、听得见、地方上的事，老规则照样算数。
 *  城图上新添的地方老地图里没有，x、y 留在上一处；手上有事的（自由日子里的也算）不挪 */
function cityStand(s: LifeState, c: Content, role: Role): void {
  var a = s.world && s.world.actors[role];
  if (!a || !a.c || !worldIdle(a) || (s.free && s.free.who[role])) return;
  var z = townAt(c, a.c[0], a.c[1], a.c[2]);
  if (!z || worldZoneAt(c, a.x, a.y) === z) return;
  for (var i = 0; i < c.map.spots.length; i++) if (c.map.spots[i].zone === z) { a.x = c.map.spots[i].at[0]; a.y = c.map.spots[i].at[1]; return; }
}

/** 碰上事的时候人算在哪个地点：自己逛着的认脚底下的，别的照旧 */
function cityZone(c: Content, a: Actor): string | null {
  if (!a.o || !a.c) return worldZoneAt(c, a.x, a.y);
  var z = townAt(c, a.c[0], a.c[1], a.c[2]);
  return z && lifeMapIndex(c).zones[z] ? z : null; // 城图上新添的地方老地图里没有：没有由头挂在那儿
}

/** 在不在 where 那儿：自己逛着的同样认脚底下的，替他过日子的那个走到了不算，不然逛到一半让人拽走 */
function cityIn(c: Content, a: Actor, where: string | null): boolean {
  return a.o && a.c ? !where || cityZone(c, a) === where : worldInZone(c, a, where);
}

/** 自己逛着的腾得出手：替他做着的那件事放得下，上学上班、睡着了不算 */
function cityLoose(a: Actor): boolean {
  return !!a.o && !a.asleep && (!a.action || !worldFindAction(CONTENT, a.action).duty);
}

/** 翻过一天，人还站在昨晚站的那儿：不然存下来的没有位置，退了再进来人回到家门口 */
function cityKeep(was: Actor | null | undefined, now: Actor): void {
  if (!was || !was.c) return;
  now.c = was.c;
  if (was.b) now.b = was.b;
  if (was.o) now.o = true;
}

function cityForget(a: Actor | null | undefined): void {
  if (a) { delete a.c; delete a.b; delete a.u; delete a.o; }
}

/** 收一条带位置的 MOVE。被牵着的那个也报（TA 跟在哪儿由自己那台算），只是不拿它挪老点位；一个人过的，电脑陪着的 TA 走到哪儿由这台替他报（t） */
function cityHear(state: LifelineMatch, role: Role, body: any): void {
  var life = state.record.life!, you = lifeOther(role), a = life.world && life.world.actors[role];
  if (body.c === undefined) { if (typeof body.x === "number" && !walkProxy(state, role)) { cityForget(a); if (state.record.solo === you) cityForget(life.world && life.world.actors[you]); } return; } // 换回横版的客户端接着过：照旧按横版的远近算。替着走的（pal.ts）发来的不算
  var moved = cityMove(life, role, body.c, body.b), own = roomAutoOn(state, role);
  if (a) { if (own && body.o === true) a.o = true; else delete a.o; }
  if (moved && !own && !walkHeld(state, role)) cityStand(life, CONTENT, role); // 日子自己过着的时候 x、y 归替他走的那个
  cityUnder(a, body.u);
  if (life.world) cityOf(life).hand = !!(state.walk && state.walk.pair);
  if (life.world && typeof body.sky === "string" && /^[a-z]{1,16}$/.test(body.sky)) cityOf(life).sky = body.sky;
  if (body.t !== undefined && state.record.solo === you) cityMove(life, you, body.t, body.tb);
}

/** 走着玩的：走到跟前伸手，电脑陪着的那个把手上的事放下就来。上班上学、睡着了不算 */
function cityCome(state: LifelineMatch, you: Role): void {
  var life = state.record.life!, a = life.world && life.world.actors[you], gap = cityGap(life);
  if (state.record.solo !== you || !a || !a.action || a.asleep || gap === null || gap > WALK_REACH_M) return;
  if (!worldFindAction(CONTENT, a.action).duty) worldCancel(life, CONTENT, you);
}
