// 捎一程（birth.yaml 的 lift，docs/BIRTH.md 第十节）：富贵人家叫司机，穷人家的孩子抄近路，不用一张图一张图地走。
//
// 走的是 EXIT（24），不添消息号：
//   exit "car:cinema" / "lane:market"   叫车去、抄近路去。落在 stops 写的地方，没写就是头一个入口，不占这一段的时候
//   exit "lift"                         这一段里 TA 刚叫过：车来接我，或者跟着 TA 钻，到同一处去
// 谁也不会被别人搬走：TA 自己按了才动（电脑陪着的那个座位由 room.ts 替它按）。
// 能去哪儿照旧归 worldSceneLock 管：没认识的人家、还没到岁数的地方，司机也不送。

interface LiftRule { label: string; flags: string[]; notFlags?: string[]; minAge?: number; to: string[]; stops?: { [scene: string]: number } }
interface WorldState {
  /** 这一段里谁刚叫过车（抄过近路）、去了哪儿。可选：旧存档没有，新的一天清掉 */
  lift?: { role: Role; by: string; to: string; slot: number };
}

/** 这个人会哪一种；都不会是 null */
function liftKind(s: LifeState, c: Content, role: Role): string | null {
  var rules = c.birth.lift || {}, p = s.persons![role], age = lifeAgeAt(s.turn);
  for (var k in rules) if (age >= (rules[k].minAge || 0) && lifeHasAll(p.flags, rules[k].flags) && lifeHasNone(p.flags, rules[k].notFlags)) return k;
  return null;
}

/** 从哪个门进那张图：头一个通到那儿的出口 */
function liftDoor(c: Content, to: string): Exit | null {
  for (var i = 0; i < c.map.exits.length; i++) if (c.map.exits[i].to === to) return c.map.exits[i];
  return null;
}

/** EXIT 带的是不是这一路的 */
function liftIs(exitId: string): boolean {
  return exitId === "lift" || exitId.indexOf("car:") === 0 || exitId.indexOf("lane:") === 0;
}

/** 走之前的那几样（活着、没在过、没定下别的）worldExit 已经看过了 */
function liftGo(s: LifeState, c: Content, role: Role, exitId: string): string | null {
  var w = s.world!, a = w.actors[role]!, to: string;
  if (exitId === "lift") {
    if (!w.lift || w.lift.role === role || w.lift.slot !== w.slot) return "车已经开走了";
    to = w.lift.to;
  } else {
    var by = exitId.slice(0, exitId.indexOf(":")), rule = (c.birth.lift || {})[by];
    to = exitId.slice(by.length + 1);
    if (!rule || liftKind(s, c, role) !== by) return "没有车来接你";
    if (rule.to.indexOf(to) < 0) return by === "car" ? "那儿司机不去" : "那边没有近路";
  }
  var door = liftDoor(c, to);
  if (!door) return "没有这个地方";
  var sc = lifeAt(lifeMapIndex(c).scenes, to);
  if (worldSceneAt(c, a.y)!.id === to) return "已经在这儿了";
  var lock = worldSceneLock(s, c, sc, role);
  if (lock) return lock;
  var way = exitId === "lift" ? w.lift!.by : exitId.slice(0, exitId.indexOf(":"));
  var stop = ((c.birth.lift || {})[way] || { stops: null }).stops || {};
  a.x = stop[to] || door.arrive[0];
  a.y = door.arrive[1];
  outsideSeen(s, sc, role);
  if (exitId !== "lift") w.lift = { role: role, by: way, to: to, slot: w.slot };
  return null;
}

/** WORLD 里的那一栏：各自会哪一种；这一段里谁刚叫过、去了哪儿、另一个人跟不跟得去（ok） */
function liftView(s: LifeState, c: Content): { can: { [R in Role]: string | null }; on: { role: Role; by: string; to: string; ok: boolean } | null } {
  var w = s.world!, l = w.lift && w.lift.slot === w.slot ? w.lift : null;
  return { can: { qing: liftKind(s, c, "qing"), mei: liftKind(s, c, "mei") }, on: l ? { role: l.role, by: l.by, to: l.to, ok: !worldSceneLock(s, c, lifeAt(lifeMapIndex(c).scenes, l.to), lifeOther(l.role)) } : null };
}
