// 投胎：生在几等人家、住在哪儿（content/birth.yaml，设计见 docs/BIRTH.md）。
//
// 家境分五等，一等一个住处，投胎那一刻定，不能重抽；两个人各定各的，除了老楼不会投到同一处。
// 原来的规则到处都当两个人住对门（一张 building 图，左边青家右边梅家）。现在「谁住哪张图」记在 LifeState.abode 上：
//   birthHomeOf      这个人生在哪张图上（老存档没有 abode，就是老楼）
//   birthZoneShut    这间屋不是 role 能随便进的（对门家、或者空着没人投到的那一户）
//   birthSceneLock   别人家那张图：住那儿的随时进，认识了的可以上门
//   birthEventHere   事情落在某一家图里的，只给住那儿的人
// 两个人身上的标记（birthMark，一辈子不摘）：tier0~4、born_<图>、p_door / p_apart、gap_0~4；p_known 是认识了（birthMeet）。
//
// lifeCreate 不传 born 就是两个人都住老楼（老存档的样子）：测试和平衡工具按它跑，和出生年代的默认一个意思；
// 真开局（rpc.ts、再来一世）传 true。

interface BirthTier {
  tier: number;
  rank: string;
  name: string;
  /** 住处那张图 */
  home: string;
  place: string;
  line: string;
  /** 投胎推开门以后看见的三眼，一眼一句（配 client/art/keyart/birth_<图>_1~3.jpg） */
  shots: string[];
  /** 这家有什么招，三样（推门以后写在两家底下） */
  perks: { name: string; text: string }[];
  weight: number;
  worth: number;
  wake: Partial<Needs>;
  allowance: { [stage: string]: number };
}

/** 走的时候落到哪一等（birth.yaml 的 later） */
interface BirthLater { minAge: number; assets: { [flag: string]: number }; lines: { [move: string]: string } }
interface Content { birth: { tiers: BirthTier[]; later: BirthLater; lift?: { [kind: string]: LiftRule } } }
interface EndingResult {
  /** 走的时候的家境是第几等（0~4）。走得早的不论，没有这个人；老存档整个没有 */
  later?: { [R in Role]?: number };
}
interface Family { tier: number }
interface Scene {
  /** 这张图是某一等人家住的地方 */
  home?: boolean;
}
interface EventRequires {
  /** 自己是第几等人家 [最低, 最高]（各自的事） */
  tier?: [number, number];
  /** 两个人差几等 [最小, 最大] */
  gap?: [number, number];
}
interface LifeState {
  /** 两个人各生在哪张图上。老存档没有 = 都在老楼 */
  abode?: { [R in Role]: string };
}

var BIRTH_OLD_HOME = "building";
/** 家里给零花给到这个岁数 */
var BIRTH_ALLOWANCE_UNTIL = 21;

function birthFamilyTier(c: Content, familyId: string): BirthTier {
  var ts = c.birth.tiers, t = 2;
  for (var i = 0; i < c.families.length; i++) if (c.families[i].id === familyId) t = c.families[i].tier;
  for (var j = 0; j < ts.length; j++) if (ts[j].tier === t) return ts[j];
  return ts[0];
}

/**
 * 先定第几等，再在那一等里定哪一户。except 是另一个人那一户：不会是同一家；
 * apart 时也不会投到同一处（老楼除外：那一处两户门对门）
 */
function birthFamily(s: { rng: number }, c: Content, except: string | null, apart: boolean): Family {
  var other = except ? birthFamilyTier(c, except) : null;
  var open = function (t: BirthTier) { return c.families.filter(function (f) { return f.tier === t.tier && f.id !== except; }); };
  var tiers = c.birth.tiers.filter(function (t) { return open(t).length > 0 && !(apart && other && birthTierHome(c, other) === birthTierHome(c, t) && birthTierHome(c, t) !== BIRTH_OLD_HOME); });
  var tier = lifePickWeighted(s, tiers, function (t) { return t.weight; })!;
  return lifePickWeighted(s, open(tier), function (f) { return f.weight; })!;
}

function birthHomeOf(s: LifeState, role: Role): string {
  return (s.abode && s.abode[role]) || BIRTH_OLD_HOME;
}

/** 两个人住同一处（真对门） */
function birthNextDoor(s: LifeState): boolean {
  return birthHomeOf(s, "qing") === birthHomeOf(s, "mei");
}

/** 这一等人家住哪张图。那张图还没画出来（内容里没有）就先住老楼 */
function birthTierHome(c: Content, t: BirthTier): string {
  for (var i = 0; i < c.map.scenes.length; i++) if (c.map.scenes[i].id === t.home) return t.home;
  return BIRTH_OLD_HOME;
}

/** 定住处：born 是真投胎（按档位），不是就都住老楼。在 lifeCreate 抽完人家以后调 */
function birthSettle(s: LifeState, c: Content, born: boolean) {
  s.abode = {
    qing: born ? birthTierHome(c, birthFamilyTier(c, s.rolls.qing.familyId)) : BIRTH_OLD_HOME,
    mei: born ? birthTierHome(c, birthFamilyTier(c, s.rolls.mei.familyId)) : BIRTH_OLD_HOME,
  };
  if (!birthNextDoor(s)) s.bond.close = 0; // 还不认识：住对门的一生下来就有那一点亲近，隔着半座城的没有
}

/** 两个人一出生就带着的标记。老存档在 lifeRepair 里补。幂等 */
function birthMark(s: LifeState, c: Content) {
  if (!s.persons) return;
  var gap = Math.abs(birthFamilyTier(c, s.persons.qing.familyId).tier - birthFamilyTier(c, s.persons.mei.familyId).tier);
  for (var i = 0; i < ROLES.length; i++) {
    var p = s.persons[ROLES[i]];
    lifeAddFlags(p, ["tier" + birthFamilyTier(c, p.familyId).tier, "born_" + birthBornIn(s, ROLES[i]), "gap_" + gap]);
    lifeAddFlags(p, birthNextDoor(s) ? ["p_door", "p_known"] : ["p_apart"]);
  }
}

/** 认识了：头一回一起过完一件事，或者头一回搭伴。从此上得了对方家的门。entry 是那件事的日志，记一笔 meet，客户端弹一张卡 */
function birthMeet(s: LifeState, entry: LogEntry) {
  if (!s.persons || lifeHasFlag(s.persons.qing, "p_known")) return;
  lifeAddFlags(s.persons.qing, ["p_known"]);
  lifeAddFlags(s.persons.mei, ["p_known"]);
  entry.meet = true;
}

/** 搬家（大杂院拆了，eras.yaml 的 hits.move）：换住处，两个人的标记跟着换。返回这一搬是不是搬成了真对门 */
function birthMove(s: LifeState, role: Role, home: string): boolean {
  if (birthHomeOf(s, role) === home) return false;
  var was = birthNextDoor(s);
  s.abode = { qing: birthHomeOf(s, "qing"), mei: birthHomeOf(s, "mei") };
  s.abode[role] = home;
  var now = birthNextDoor(s);
  if (was === now || !s.persons) return false;
  for (var i = 0; i < ROLES.length; i++) {
    var p = s.persons[ROLES[i]];
    p.flags = p.flags.filter(function (f) { return f !== (now ? "p_apart" : "p_door"); });
    lifeAddFlags(p, now ? ["p_door", "p_moved_door"] : ["p_apart"]);
  }
  return now;
}

/** 生下来住的那张图（born_ 标记）。搬过家的和今天住的不是一处；没有标记的按今天住的算 */
function birthBornIn(s: LifeState, role: Role): string {
  var fl = s.persons ? s.persons[role].flags : [];
  for (var i = 0; i < fl.length; i++) if (fl[i].indexOf("born_") === 0) return fl[i].slice(5);
  return birthHomeOf(s, role);
}

/** 这间屋 role 进不进得去做事：不是自己家的都不行。对方不住这张图，那一户就是不认识的人家 */
function birthZoneShut(s: LifeState, z: Zone, role: Role): boolean {
  if (!z.owner) return false;
  if (z.owner === role && birthHomeOf(s, role) === z.scene) return false;
  var h = nestHouse(s, role); // 自己攒钱搬过去的那一处（nest.ts）
  return !h || h.scene !== z.scene || h.side !== z.owner;
}

/** 这间屋住的是谁：TA、自己，或者谁也没投到（null） */
function birthZoneOf(s: LifeState, z: Zone): Role | null {
  if (!z.owner) return null;
  if (birthHomeOf(s, z.owner) === z.scene) return z.owner;
  var h = nestHouse(s, z.owner);
  return h && h.scene === z.scene && h.side === z.owner ? z.owner : null;
}

/** 别人家那张图进不进得去。不是家的图、自己家返回 null */
function birthSceneLock(s: LifeState, sc: Scene, role: Role): string | null {
  var mine = nestHouse(s, role), their = nestHouse(s, lifeOther(role));
  if (!sc.home || birthHomeOf(s, role) === sc.id || (mine && mine.scene === sc.id)) return null;
  if (birthHomeOf(s, lifeOther(role)) !== sc.id && !(their && their.scene === sc.id)) return "这儿没有认识的人";
  return lifeHasFlag(s.persons![role], "p_known") ? null : "还不认识，不好上门";
}

/** 事情落在谁家那张图里的，只给住那儿的人。写了 p_apart 的是上门：进得去就行。roles 是要到场的人 */
function birthEventHere(s: LifeState, c: Content, ev: LifeEvent, roles: Role[]): boolean {
  var id = storyIs(ev) ? ev.scene : ev.where ? lifeAt(lifeMapIndex(c).zones, ev.where).scene : null;
  if (!id) return true;
  var sc = lifeAt(lifeMapIndex(c).scenes, id);
  if (!sc.home) return true;
  var visit = ((ev.requires && ev.requires.flags) || []).indexOf("p_apart") >= 0;
  for (var i = 0; i < roles.length; i++) {
    if (birthHomeOf(s, roles[i]) === sc.id) continue;
    if (!visit || birthSceneLock(s, sc, roles[i])) return false;
  }
  return true;
}

/** 标记里记着的数：tier3 → 3、gap_2 → 2。没有返回 null */
function birthFlagNum(flags: string[], prefix: string): number | null {
  for (var i = 0; i < flags.length; i++) {
    if (flags[i].indexOf(prefix) !== 0) continue;
    var n = Number(flags[i].slice(prefix.length));
    if (!isNaN(n)) return n;
  }
  return null;
}

/** requires.tier / requires.gap。没有标记的（单测里手搭的人）不拦 */
function birthRequires(rq: EventRequires, flags: string[]): boolean {
  if (rq.tier) { var t = birthFlagNum(flags, "tier"); if (t !== null && (t < rq.tier[0] || t > rq.tier[1])) return false; }
  if (rq.gap) { var g = birthFlagNum(flags, "gap_"); if (g !== null && (g < rq.gap[0] || g > rq.gap[1])) return false; }
  return true;
}

/** 早上醒来：家里的早饭、被窝，和给的零花。按住处算：老存档里住老楼的人照旧 */
function birthMorning(s: LifeState, c: Content, role: Role) {
  var p = s.persons![role];
  var home = birthHomeOf(s, role), t: BirthTier | null = null;
  for (var i = 0; i < c.birth.tiers.length; i++) if (c.birth.tiers[i].home === home) t = c.birth.tiers[i];
  var now = lifeTimeAt(s.turn);
  if (!t || now.age > BIRTH_ALLOWANCE_UNTIL) return; // 成了年，日子是自己的了
  lifeApplySelf(p, t.wake);
  var give = t.allowance[now.stage] || 0;
  if (give && !lifeHasFlag(p, "fam_cut")) p.money = Math.round((p.money + give) * 10) / 10;
}

/** 手头够得上哪一等：兜里的钱加上房子，够得着哪一等的 worth 就是哪一等 */
function birthWorthTier(c: Content, p: Person, things?: number): number {
  var l = c.birth.later, worth = p.money + (things || 0), t = 0;
  for (var f in l.assets) if (lifeHasFlag(p, f)) worth += l.assets[f];
  for (var i = 0; i < c.birth.tiers.length; i++) if (worth >= c.birth.tiers[i].worth) t = c.birth.tiers[i].tier;
  return t;
}

/** 走的时候落到哪一等。走得早的不论。things 是屋里那些东西折价值多少（nest.ts 的 nestWorth） */
function birthLater(c: Content, p: Person, things?: number): number | null {
  return p.diedAtAge === null || p.diedAtAge < c.birth.later.minAge ? null : birthWorthTier(c, p, things);
}

/** 结局那段字里的一句：生在哪儿，走到了哪一等 */
function birthLaterText(s: LifeState, c: Content, role: Role, later: number): string {
  var d = later - birthFamilyTier(c, s.persons![role].familyId).tier, place = "", born = birthBornIn(s, role);
  for (var i = 0; i < c.birth.tiers.length; i++) if (c.birth.tiers[i].home === born) place = c.birth.tiers[i].place;
  var line = c.birth.later.lines[d >= 2 ? "far_up" : d === 1 ? "up" : d === 0 ? "same" : d === -1 ? "down" : "far_down"];
  return line.split("{place}").join(place).split("{now}").join(c.birth.tiers[later].name);
}

/** 投胎页上头那一条（SNAPSHOT 的 rolls[role].home）：几等人家、住哪儿、家里什么样 */
function birthView(s: LifeState, c: Content, role: Role): { tier: number; rank: string; name: string; place: string; line: string; map: string; shots: string[]; perks: { name: string; text: string }[]; gate: boolean } {
  var t = birthFamilyTier(c, s.rolls[role].familyId), map = birthHomeOf(s, role), at = t;
  // 真住的那张图和这一等的住处不是一处（那张图还没画、老存档）：住处写真住的那儿
  for (var i = 0; i < c.birth.tiers.length; i++) if (c.birth.tiers[i].home === map) at = c.birth.tiers[i];
  return { tier: t.tier, rank: t.rank, name: t.name, place: at.place, line: at.line, map: map, shots: at.shots, perks: at.perks, gate: true };
}
