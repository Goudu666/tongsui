// 自由日子的口子（docs/PURSUITS.md 第 7 节）：工作、家、街坊、两个人、盼头各有一个自己的文件（part_<名>.ts），
// 往停下来的日子里添东西都从这儿接，不用改 free.ts、room_free.ts。没填的钩子当没有。纯函数，掷骰子只用 freeRand。

interface PartRound { s: LifeState; c: Content; role: Role; def: PursuitDef; way: PursuitWay; t: PursuitTurn; self: boolean }

/** 想做成的一样事：现在几成。span：眼前的、这几年的、这辈子的；do 是点一下就去做的那样 [爱好, 做法]；done 是做成那天的一句 */
interface AimDef { id: string; span: "now" | "years" | "life"; name: string; have: number; need: number; unit?: string; do?: [string, string]; done: string; /** 做成那一刻自己另有一张要落，这边不再报一遍 */ told?: boolean }

interface LifePart {
  key: string;
  /** LifeState 上归你的那几栏：快照里不原样发。要给谁看什么，写 sight */
  keep?: string[];
  /** 只发给 role 的那一份，快照里的 part_<名>。进门、过了一天的时候发，瞒着 TA 的放这儿 */
  sight?(s: LifeState, c: Content, role: Role): any;
  /** 每一跳（一秒十回）：数时间用，别的放 round、dawn。天黑那几秒也来（min 是 0）。sec 现实里几秒，min 钟上几分钟 */
  tick?(s: LifeState, c: Content, sec: number, min: number): LogEntry[] | void;
  /** 做完一轮（钟上一个钟头，平常快慢二十秒）。t 是这一轮长了什么，self 是没人管、自己挑的 */
  round?(x: PartRound): LogEntry[] | void;
  /** 停下来的日子又过了一天，人都睡醒了 */
  dawn?(s: LifeState, c: Content): LogEntry[] | void;
  /** 这会儿可以来问这个人的：写法同 asks.yaml，字当场拼好也行，原样发。id 带自己的前缀（pr_、fk_）。
   *  now：等不得的（TA 叫了我、TA 饿了），马上摆，不占那八九分钟；wait：自己定摆几秒 */
  asks?(s: LifeState, c: Content, role: Role): FreeAskDef[];
  /** 答了你那件的第 i 样。心情、钱、亲近、灵感、熟练度公共层已经给了 */
  picked?(s: LifeState, c: Content, role: Role, id: string, i: number): void;
  /** 飘过的一句，不用答。said：真挑中了这句，做点什么 */
  visits?(s: LifeState, c: Content, role: Role): { text: string; mood?: number; spark?: boolean; said?: () => void }[];
  /** 客户端发来的 { part: 名, … }。平常日子里也收。返回字是做不了的原因 */
  hear?(s: LifeState, c: Content, role: Role, body: any): string | null;
  /** 听完了（hear 没说不行）只回给发的人的一份，客户端那边是 on_reply。要翻一页才算得出来的放这儿，别挂在 view 上一直发 */
  reply?(s: LifeState, c: Content, role: Role, body: any): any;
  /** WORLD.part_<名>，平常日子里也发。两个人收到的是同一份，瞒着谁的别放 */
  view?(s: LifeState, c: Content): any;
  /** 没人管的那个挑做什么的时候，这种做法多几分（一般在 -1 到 1） */
  like?(s: LifeState, c: Content, role: Role, def: PursuitDef, way: PursuitWay): number;
  /** 这样他做不做得了，标记写不下的（哪一行收不收他）。返回字是做不了的原因，客户端那边写 parts/<名>.gd 的 lock */
  cant?(s: LifeState, c: Content, role: Role, def: PursuitDef, way: PursuitWay): string | null;
  /** 主线翻过一天（s.turn 已经加了一），平常日子里也来：街坊跟着长岁数 */
  turn?(s: LifeState, c: Content): void;
  /** 手上这样能快多少：x 乘几，by 是哪样东西帮的忙。几个口子乘起来封顶 PART_BOOST */
  boost?(s: LifeState, c: Content, role: Role, def: PursuitDef, way: PursuitWay): { x: number; by: string } | null;
  /** 吃饭（eat）、歇着（sit）、睡一夜（dawn）多恢复多少 */
  rest?(s: LifeState, c: Content, role: Role, how: "eat" | "sit" | "dawn"): Partial<Needs> | null;
  /** 交给「盼头」的候选 */
  aims?(s: LifeState, c: Content, role: Role): AimDef[];
  /** 存档里悬着的旧 id 在这儿摘掉 */
  repair?(s: LifeState, c: Content, notes: string[]): void;
}

interface PursuitTurn { /** 哪样东西帮了忙 */ by?: string }

var PART_BOOST = 1.3;

function lifeParts(): LifePart[] {
  return [PART_AIMS, PART_PAIR, PART_WORK, PART_HOME, PART_FOLK, PART_MASTER, PART_CITY, PART_TOWN];
}

function partFind(key: string): LifePart | null {
  return lifeParts().filter(function (p) { return p.key === key; })[0] || null;
}

function partRound(x: PartRound): LogEntry[] {
  return lifeParts().reduce(function (out: LogEntry[], p) { return out.concat((p.round && p.round(x)) || []); }, []);
}

function partTick(s: LifeState, c: Content, sec: number, min: number): LogEntry[] {
  return lifeParts().reduce(function (out: LogEntry[], p) { return out.concat((p.tick && p.tick(s, c, sec, min)) || []); }, []);
}

function partDawn(s: LifeState, c: Content): LogEntry[] {
  return lifeParts().reduce(function (out: LogEntry[], p) { return out.concat((p.dawn && p.dawn(s, c)) || []); }, []);
}

function partTurn(s: LifeState, c: Content): void {
  lifeParts().forEach(function (p) { if (p.turn) p.turn(s, c); });
}

function partCant(s: LifeState, c: Content, role: Role, def: PursuitDef, way: PursuitWay): string | null {
  return lifeParts().reduce(function (no: string | null, p) { return no || (p.cant ? p.cant(s, c, role, def, way) : null); }, null);
}

function partLike(s: LifeState, c: Content, role: Role, def: PursuitDef, way: PursuitWay): number {
  return lifeParts().reduce(function (v, p) { return v + (p.like ? p.like(s, c, role, def, way) : 0); }, 0);
}

function partBoost(s: LifeState, c: Content, role: Role, def: PursuitDef, way: PursuitWay): { x: number; by: string } {
  var x = 1, top = 1, by = "";
  lifeParts().forEach(function (p) {
    var b = p.boost && p.boost(s, c, role, def, way);
    if (!b) return;
    x *= b.x;
    if (b.x > top) { top = b.x; by = b.by; }
  });
  return { x: lifeClamp(x, 0.5, PART_BOOST), by: by };
}

function partRest(s: LifeState, c: Content, role: Role, how: "eat" | "sit" | "dawn"): void {
  lifeParts().forEach(function (p) {
    var n = p.rest && p.rest(s, c, role, how);
    if (n) lifeApplySelf(s.persons![role], n);
  });
}

function partAims(s: LifeState, c: Content, role: Role): AimDef[] {
  return lifeParts().reduce(function (out: AimDef[], p) { return out.concat(p.aims ? p.aims(s, c, role) : []); }, []);
}

/** 快照里哪几栏是口子的存档，不原样发 */
function partHides(k: string): boolean {
  return lifeParts().some(function (p) { return !!p.keep && p.keep.indexOf(k) >= 0; });
}

function partSights(s: LifeState, c: Content, role: Role, view: any): void {
  lifeParts().forEach(function (p) { if (p.sight) view["part_" + p.key] = p.sight(s, c, role); });
}

/** WORLD 里各口子的那几栏 */
function partViews(s: LifeState, c: Content, out: any): any {
  lifeParts().forEach(function (p) { if (p.view) out["part_" + p.key] = p.view(s, c); });
  return out;
}

function partHear(s: LifeState, c: Content, role: Role, body: any): string | null {
  var p = partFind(String(body.part));
  return p && p.hear ? p.hear(s, c, role, body) : "这儿还没有这回事";
}

function partReply(s: LifeState, c: Content, role: Role, body: any): any {
  var p = partFind(String(body.part));
  return p && p.reply ? p.reply(s, c, role, body) : null;
}

function partRepair(s: LifeState, c: Content, notes: string[]): void {
  lifeParts().forEach(function (p) { if (p.repair) p.repair(s, c, notes); });
}
