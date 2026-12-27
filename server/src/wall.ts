// 坎（docs/PURSUITS.md「半路卡一回」）：练到要紧的那几级之前，熟练度到九成就慢下来，「这一段老过不去」。
// 不点也会自己磨过去；点一下能快些：再磨磨、找人问、搁两天。过去那一下，横幅上写的是怎么过的。纯函数。
//
// 只有停下来练的才碰得上（平常日子里顺带练的不卡）。记在 PursuitEntry 里：wall 是正卡着的，over 是过到哪一级了。

type WallHow = "wait" | "grind" | "ask" | "leave";
interface WallText { stuck: string; wait: string; grind: string; ask: string; leave: string }
interface PursuitContent { walls: { at: number[]; rounds: number; fee: number; lines: { [line: string]: WallText }; pursuits?: { [id: string]: Partial<WallText> } } }

interface PursuitEntry {
  /** 正卡在几级跟前；n 磨了几成（到 walls.rounds 就过）；back 搁着的，自由日子里第几天能回来接；turn 是搁下那天 */
  wall?: { lv: number; n: number; how?: WallHow; back?: number; turn?: number };
  over?: number;
}
interface PursuitTurn { over?: { lv: number; text: string } }

/** 卡住以前走到几成 */
var WALL_AT = 0.9;
var WALL_REST = 2;

/** 坎上的话：这样爱好自己有写就用自己的，没写用这条线的 */
function wallText(c: Content, def: PursuitDef, k: keyof WallText): string {
  var W = c.pursuits!.walls, own = W.pursuits && W.pursuits[def.id];
  return (own && own[k]) || W.lines[def.line][k];
}

/** 做完一轮要加 xp：碰上坎就换成慢慢挪的那一点。改 e 上的 wall、over，返回真加多少 */
function wallGain(s: LifeState, c: Content, def: PursuitDef, e: PursuitEntry, cap: number, xp: number, out: PursuitTurn): number {
  var P = c.pursuits!, W = P.walls, lv = pursuitLevelOf(c, e.xp) + 1;
  if (W.at.indexOf(lv) < 0 || lv > cap || (e.over || 0) >= lv) return xp;
  var lo = lv > 1 ? P.xp[lv - 2] : 0, hi = P.xp[lv - 1], at = lo + (hi - lo) * WALL_AT, on = e.wall && e.wall.lv === lv ? e.wall : null;
  if (!on && e.xp + xp < at) return xp;
  var how: WallHow = (on && on.how) || "wait", n = on ? on.n : 0;
  var rested = !!on && how === "leave" && (s.turn > on.turn! || !s.free || s.free.day >= on.back!);
  n += rested || how === "ask" ? W.rounds : how === "grind" ? 2 : 1;
  if (n < W.rounds) {
    e.wall = { lv: lv, n: n };
    if (on && on.how) e.wall.how = how;
    if (on && on.back !== undefined) { e.wall.back = on.back; e.wall.turn = on.turn; }
    return Math.max(0, Math.round((at + ((hi - at) * 0.9 * n) / W.rounds - e.xp) * 10) / 10);
  }
  delete e.wall;
  e.over = lv;
  out.over = { lv: lv, text: wallText(c, def, how === "leave" && !rested ? "wait" : how) };
  return Math.max(xp, Math.ceil(hi - e.xp));
}

/** 找人问要什么：TA 比我强就问 TA，不花钱；没成年的问大人，也不花；不然交学费 */
function wallAsk(s: LifeState, c: Content, role: Role, id: string, lv: number): { ta?: boolean; fee: number } {
  var you = lifeOther(role);
  if (freeAlive(s, you) && pursuitLv(s.persons![you], id) >= lv) return { ta: true, fee: 0 };
  return { fee: lifeAgeAt(s.turn) < 18 ? 0 : c.pursuits!.walls.fee * lv };
}

/** 人点了怎么过。做不了返回原因 */
function wallChoose(s: LifeState, c: Content, role: Role, how: string): string | null {
  var d = s.free && s.free.who[role], p = s.persons![role], was = d && pursuitOf(p, d.id);
  if (!d || !was || !was.wall || was.wall.how) return null;
  if (how !== "grind" && how !== "ask" && how !== "leave") return "没有这个办法";
  var e: PursuitEntry = pursuitCopy(was as any) as any, w: PursuitEntry["wall"] = { lv: was.wall.lv, n: was.wall.n, how: how as WallHow };
  if (how === "ask") {
    var ask = wallAsk(s, c, role, d.id, w!.lv);
    if (ask.ta && pairCall(s, c, role)) return null; // 对门是真人：真去叫一声（part_pair.ts），没应再照旧算
    if (ask.fee > p.money) return "学费还差一点";
    if (ask.fee) p.money = Math.round((p.money - ask.fee) * 10) / 10;
    if (ask.ta) lifeApplyBond(s, c, { close: 1 });
  } else if (how === "grind") lifeApplySelf(p, { mood: -6 });
  else { w!.back = s.free!.day + WALL_REST; w!.turn = s.turn; }
  e.wall = w;
  pursuitPut(p, d.id, e);
  if (how === "leave") freeStop(s, role);
  return null;
}

/** 给客户端看的：卡在几级、大概还要几轮、选了没有、找人问要多少 */
function wallView(s: LifeState, c: Content, role: Role, id: string, e: PursuitEntry | null): any {
  if (!e || !e.wall) return null;
  var w = e.wall, W = c.pursuits!.walls, left = W.rounds - w.n, ask = wallAsk(s, c, role, id, w.lv);
  var out: any = { lv: w.lv, left: w.how === "ask" ? 1 : w.how === "grind" ? Math.ceil(left / 2) : left, text: wallText(c, pursuitFind(c, id)!, "stuck") };
  if (w.how) out.how = w.how;
  else { out.fee = ask.fee; if (ask.ta) out.ta = true; }
  return out;
}
