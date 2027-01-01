// 能走的城（docs/WALK.md「规则装在包里」）：人在城图上站哪儿。
//
// 客户端在 MOVE 里带一样 c = [往东几米, 往北几米, 离地几米, 朝哪（弧度，0 朝南、π/2 朝东）]，WORLD.actors[谁].c 原样发回。
// 横版的 x、y 不动：点位、出口、听得见听不见这些老规则照旧认它。没带过 c 的（横版）这一栏一直没有。
// 走得快不快、撞没撞墙由客户端管：两个人自己玩，不防作弊，只挡住坏数据。

interface Actor {
  /** 在城图上站哪儿（米）：[x, y, 离地, 朝哪]。只有走着玩的客户端会报 */
  c?: [number, number, number, number];
}

/** 城图再怎么扩也出不了这么远 */
var CITY_FAR = 2000;

/** 报上来的那四个数收不收。收了记在人身上 */
function cityMove(s: LifeState, role: Role, c: any): boolean {
  var a = s.world && s.world.actors[role];
  if (!a || !Array.isArray(c) || c.length !== 4) return false;
  for (var i = 0; i < 4; i++) if (typeof c[i] !== "number" || !isFinite(c[i]) || Math.abs(c[i]) > CITY_FAR) return false;
  a.c = [cityRound(c[0]), cityRound(c[1]), cityRound(c[2]), cityRound(c[3])];
  return true;
}

function cityRound(v: number): number {
  return Math.round(v * 100) / 100;
}

/** 两个人在城图上隔多远（米）；有一个没报过是 null */
function cityGap(s: LifeState): number | null {
  var w = s.world, q = w && w.actors.qing && w.actors.qing.c, m = w && w.actors.mei && w.actors.mei.c;
  return q && m ? Math.sqrt((q[0] - m[0]) * (q[0] - m[0]) + (q[1] - m[1]) * (q[1] - m[1])) : null;
}
