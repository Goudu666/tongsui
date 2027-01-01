// 人生层：抽卡、时间、事件结算、生老病死。纯函数，不依赖 Nakama，可在 Node 里单测。
// 河畔里的实时部分（走动、吃饭睡觉、触发事件）在 world.ts。

var ROLES: Role[] = ["qing", "mei"];
var MEMORY_FADE_EVERY = 8;
var SEASON_ORDER: Season[] = ["spring", "summer", "autumn", "winter"];
var SEASON_LABEL = ["立春", "立夏", "立秋", "立冬"];
/** 考试的发挥：手气 ±SWING_RANGE/2，运气每高于 5 一点再加 SWING_LUCK */
var SWING_RANGE = 0.5;
var SWING_LUCK = 0.04;
var STAT_KEYS: StatKey[] = ["body", "mind", "charm", "luck"];
var STAT_LABEL: { [k: string]: string } = { body: "体魄", mind: "心智", charm: "魅力", luck: "运气", money: "积蓄", close: "亲近", kid_body: "孩子的体魄", kid_mind: "孩子的心智", kid_charm: "孩子的魅力" };

/** 时间的密度：每个回合是人生里被「放大」的一天，回合之间的日子一笔带过。越长大，跳得越远。 */
var STAGE_TABLE: { stage: Stage; fromAge: number; turnsPerYear: number; years: number }[] = [
  { stage: "childhood", fromAge: 3, turnsPerYear: 4, years: 9 },
  { stage: "teen", fromAge: 12, turnsPerYear: 2, years: 6 },
  { stage: "young", fromAge: 18, turnsPerYear: 1, years: 12 },
  { stage: "middle", fromAge: 30, turnsPerYear: 1 / 3, years: 30 },
  { stage: "old", fromAge: 60, turnsPerYear: 1 / 5, years: 1000 },
];

// ---------- 随机数（mulberry32，状态存进存档，保证可复现） ----------

function lifeRand(s: { rng: number }): number {
  s.rng = (s.rng + 0x6d2b79f5) | 0;
  var t = s.rng;
  t = Math.imul(t ^ (t >>> 15), t | 1);
  t ^= t + Math.imul(t ^ (t >>> 7), t | 61);
  return ((t ^ (t >>> 14)) >>> 0) / 4294967296;
}

function lifePickWeighted<T>(s: { rng: number }, items: T[], weight: (x: T) => number): T | null {
  var total = 0;
  for (var i = 0; i < items.length; i++) total += weight(items[i]);
  if (total <= 0) return null;
  var r = lifeRand(s) * total;
  for (var j = 0; j < items.length; j++) {
    r -= weight(items[j]);
    if (r < 0) return items[j];
  }
  return items[items.length - 1];
}

function lifeClamp(v: number, lo: number, hi: number): number {
  return v < lo ? lo : v > hi ? hi : v;
}

function lifeOther(r: Role): Role {
  return r === "qing" ? "mei" : "qing";
}

// ---------- 时间 ----------

/**
 * 第几个日子是什么时候。规则里到处都问，一辈子问上百万回，回回现拼「8 岁 · 春」那行字最费工夫：
 * 头 LIFE_TIMES_KEPT 个日子（一辈子八十来个）算过一回就记着，给出去的是抄件，拿去改了也不碍事。记在闭包里，理由同 lifeIndex。
 */
var LIFE_TIMES_KEPT = 400;
var lifeTimeKept = (function () {
  var kept: { [turn: number]: TimeInfo } = {};
  return function (turn: number): TimeInfo {
    var hit = kept[turn];
    if (hit) return hit;
    var t = lifeTimeWork(turn);
    if (turn >= 0 && turn < LIFE_TIMES_KEPT && turn === Math.floor(turn)) kept[turn] = t;
    return t;
  };
})();

function lifeTimeAt(turn: number): TimeInfo {
  var t = lifeTimeKept(turn);
  return { age: t.age, stage: t.stage, season: t.season, label: t.label };
}

/** 只问几岁的：不抄整份 */
function lifeAgeAt(turn: number): number {
  return lifeTimeKept(turn).age;
}

function lifeTimeWork(turn: number): TimeInfo {
  var start = 0;
  for (var i = 0; i < STAGE_TABLE.length; i++) {
    var st = STAGE_TABLE[i];
    var turns = Math.round(st.years * st.turnsPerYear);
    if (turn < start + turns || i === STAGE_TABLE.length - 1) {
      var k = turn - start;
      var age = Math.floor(st.fromAge + k / st.turnsPerYear);
      if (st.stage === "childhood") {
        var si = k % 4;
        return { age: age, stage: st.stage, season: SEASON_ORDER[si], label: age + " 岁 · " + SEASON_LABEL[si] };
      }
      if (st.stage === "teen") {
        return { age: age, stage: st.stage, season: null, label: age + " 岁 · " + (k % 2 === 0 ? "上学期" : "下学期") };
      }
      if (st.stage === "young") return { age: age, stage: st.stage, season: null, label: age + " 岁" };
      return { age: age, stage: st.stage, season: null, label: age + " 岁那几年" };
    }
    start += turns;
  }
  throw new Error("unreachable");
}

// ---------- 开局：抽家庭、天赋、属性 ----------

function lifeFind<T extends { id: string }>(list: T[], id: string): T {
  for (var i = 0; i < list.length; i++) if (list[i].id === id) return list[i];
  throw new Error("not found: " + id);
}

/** 地图的索引：点位、地方、行动、图按 id 找。影子每一段要把两百来个点位看一遍，回回从头扫太慢。规矩同 lifeIndex */
interface LifeMapIndex {
  spots: { [id: string]: Spot };
  zones: { [id: string]: Zone };
  scenes: { [id: string]: Scene };
  actions: { [id: string]: Action };
}

function lifeTable<T extends { id: string }>(list: T[]): { [id: string]: T } {
  var out: { [id: string]: T } = Object.create(null);
  for (var i = 0; i < list.length; i++) if (!out[list[i].id]) out[list[i].id] = list[i];
  return out;
}

var lifeMapIndex = (function () {
  var spots: Spot[] | null = null;
  var zones: Zone[] | null = null;
  var scenes: Scene[] | null = null;
  var actions: Action[] | null = null;
  var n = -1;
  var idx: LifeMapIndex;
  return function (c: Content): LifeMapIndex {
    var m = c.map;
    var len = m.spots.length + m.zones.length + m.scenes.length + m.actions.length;
    if (m.spots === spots && m.zones === zones && m.scenes === scenes && m.actions === actions && len === n) return idx;
    idx = { spots: lifeTable(m.spots), zones: lifeTable(m.zones), scenes: lifeTable(m.scenes), actions: lifeTable(m.actions) };
    spots = m.spots;
    zones = m.zones;
    scenes = m.scenes;
    actions = m.actions;
    n = len;
    return idx;
  };
})();

/** 从索引里拿一样，没有就抛（和 lifeFind 一样） */
function lifeAt<T>(table: { [id: string]: T }, id: string): T {
  var hit = table[id];
  if (!hit) throw new Error("not found: " + id);
  return hit;
}

/** 内容的索引：按 id 找事件、关口单子（顺序和 c.events 里一样） */
interface LifeIndex {
  byId: { [id: string]: LifeEvent };
  /** 由头（cue_day.ts）：全部、按地点分、按同一件事的几种写法分 */
  cues: LifeEvent[];
  cueAt: { [place: string]: LifeEvent[] };
  cueGroup: { [group: string]: string[] };
  /** 拿掉了的旧事留下的名字：长卷里还记着它们 */
  retired: { [id: string]: LifeEvent };
  milestones: LifeEvent[];
  kidGates: LifeEvent[];
}

/**
 * 内容是死的，事件上千件：每回从头扫一遍找一件事、找关口太慢（worldView 每秒五回，回回要找下一道关）。
 * 按 c.events 这条数组认内容，换了一份或者长短变了就重建（单测里会换内容）。
 * 记在闭包里：Nakama 每个虚拟机起来以后把模块加载完那一刻全局变量拿着的对象、数组都冻住（freezeGlobalObject，只冻一层），
 * 往它们上面加属性、push 会抛 TypeError（严格模式）；全局变量本身重新指到新对象上不抛。闭包里的怎么写都冻不到，省得记这条规矩。
 */
var lifeIndex = (function () {
  var events: LifeEvent[] | null = null;
  var n = -1;
  var idx: LifeIndex;
  return function (c: Content): LifeIndex {
    if (c.events === events && c.events.length === n) return idx;
    var next: LifeIndex = { byId: Object.create(null), cues: [], cueAt: Object.create(null), cueGroup: Object.create(null), retired: Object.create(null), milestones: [], kidGates: [] };
    for (var i = 0; i < c.events.length; i++) {
      var ev = c.events[i];
      if (!next.byId[ev.id]) next.byId[ev.id] = ev; // 重名的认头一件，和从头扫一样
      if (ev.kind === "milestone") {
        next.milestones.push(ev);
        if (typeof ev.kidAge === "number") next.kidGates.push(ev);
      }
      if (!ev.cue) continue;
      next.cues.push(ev);
      for (var j = 0; j < ev.cue.at.length; j++) (next.cueAt[ev.cue.at[j]] = next.cueAt[ev.cue.at[j]] || []).push(ev);
      if (ev.cue.group) (next.cueGroup[ev.cue.group] = next.cueGroup[ev.cue.group] || []).push(ev.id);
    }
    for (var old in c.retired || {}) {
      next.retired[old] = { id: old, kind: "mirror", stage: "childhood", seasons: [], weight: 0, where: null, when: null, hint: null, requires: {}, title: c.retired![old], text: "", options: [], resonance: null, dissonance: null };
    }
    events = c.events;
    n = c.events.length;
    idx = next;
    return idx;
  };
})();

/**
 * 抽一次。exceptFamily：两户人家是邻居，不能是同一家。
 * 四项属性的合计人人一样（rules.roll.budget）：生在几等人家是另一回事，不拿能力值补，也不拿能力值扣（birth.ts）。
 * 人家和天赋的加成先占掉一部分点数，剩下的随机分。所以没有「强」的出身，只有长得不一样的出身。
 */
/** fam 给了就是人家已经定了（重抽）：只抽天赋和能力值。apart：真投胎，两个人不投到同一处（birth.ts） */
function lifeRollOnce(s: { rng: number }, c: Content, exceptFamily: string | null, legacy?: Legacy, fixed?: string, apart?: boolean): { familyId: string; talentId: string; stats: Stats } {
  var rr = c.rules.roll;
  var fam = fixed ? lifeFind(c.families, fixed) : birthFamily(s, c, exceptFamily, !!apart);
  var tal = lifePickWeighted(s, legacyTalents(c, legacy), function (t) { return t.weight; })!; // 藏着的天赋要先出过那件事
  var keys: StatKey[] = ["body", "mind", "charm", "luck"];
  // 每项随机分到的底子在 [lo, hi] 里。加成大的那一项上限要让出来、加成是负的下限要垫上去，
  // 这样加完以后还在 0~10 里，不用再夹（夹掉的点数就丢了，合计就不等了）
  var bonus: Stats = { body: 0, mind: 0, charm: 0, luck: 0 };
  var hi: Stats = { body: 0, mind: 0, charm: 0, luck: 0 };
  var stats: Stats = { body: 0, mind: 0, charm: 0, luck: 0 };
  var pool = rr.budget + rr.wealthAdjust[fam.wealth];
  var room = 0;
  for (var b = 0; b < keys.length; b++) {
    var kb = keys[b];
    bonus[kb] = (fam.bonus[kb] || 0) + (tal.bonus[kb] || 0);
    stats[kb] = Math.max(rr.statMin, -bonus[kb]);
    hi[kb] = Math.max(stats[kb], Math.min(rr.statMax, 10 - bonus[kb]));
    pool -= stats[kb] + bonus[kb];
    room += hi[kb] - stats[kb];
  }
  // 内容校验（build-content.mjs）保证每种人家 × 天赋都分得下去；这里再夹一次只是不让坏数据卡死循环
  pool = lifeClamp(pool, 0, room);
  while (pool > 0) {
    var k = keys[Math.floor(lifeRand(s) * 4)];
    if (stats[k] < hi[k]) { stats[k] += 1; pool -= 1; }
  }
  for (var i = 0; i < keys.length; i++) stats[keys[i]] = lifeClamp(stats[keys[i]] + bonus[keys[i]], 0, 10);
  return { familyId: fam.id, talentId: tal.id, stats: stats };
}

/** legacy：这条人生线之前几世留下的东西（legacy.ts）。头一世不传 */
/** cohort：出生年代（content/eras.yaml 的 id）。不写 = 默认年代（九十年代初生，数值按它校的）；真开局由 rpc.ts / 再来一世用 eraPickCohort 抽 */
/** born：真投胎，按人家的档位各住各的（birth.ts）。不写 = 两个人都住老楼（测试、平衡工具都按它跑） */
function lifeCreate(seed: number, c: Content, legacy?: Legacy, cohort?: string, born?: boolean): LifeState {
  var s: LifeState = {
    version: LIFE_VERSION,
    contentVersion: c.version,
    seed: seed,
    rng: seed | 0,
    phase: "roll",
    turn: 0,
    rolls: null as any,
    persons: null,
    bond: { sync: 0, close: 10, distance: 0 },
    memories: [],
    log: [],
    world: null,
    legacy: legacy || legacyNew(),
    kids: [],
    promises: [],
  };
  var q = lifeRollOnce(s, c, null, s.legacy, undefined, born);
  var m = lifeRollOnce(s, c, q.familyId, s.legacy, undefined, born);
  s.rolls = {
    qing: { familyId: q.familyId, talentId: q.talentId, stats: q.stats, rerollsLeft: c.rules.roll.rerolls, confirmed: false },
    mei: { familyId: m.familyId, talentId: m.talentId, stats: m.stats, rerollsLeft: c.rules.roll.rerolls, confirmed: false },
  };
  birthSettle(s, c, !!born); // 住在哪儿
  legacyRoll(s, c); // 第几世、家业、摆在面前的老物件
  var dc = eraDefaultCohort(c);
  s.cohort = cohort || (dc ? dc.id : undefined); // 两个人同一年生（era.ts）
  s.eras = [];
  return s;
}

/** 重抽：只换天赋和能力值，生在哪户人家不能换。返回错误信息或 null */
function lifeReroll(s: LifeState, c: Content, role: Role): string | null {
  if (s.phase !== "roll") return "已经开始了";
  var r = s.rolls[role];
  if (r.confirmed) return "已经确认了";
  if (r.rerollsLeft <= 0) return "没有重抽次数了";
  var next = lifeRollOnce(s, c, null, s.legacy, r.familyId);
  r.talentId = next.talentId;
  r.stats = next.stats;
  r.rerollsLeft -= 1;
  return null;
}

/** 确认抽卡。两人都确认后人生开始，返回 true */
function lifeConfirm(s: LifeState, c: Content, role: Role, names: { [R in Role]: string }): boolean {
  if (s.phase !== "roll") return false;
  s.rolls[role].confirmed = true;
  if (!s.rolls.qing.confirmed || !s.rolls.mei.confirmed) return false;
  s.persons = { qing: lifeNewPerson(s, c, s.rolls.qing, names.qing), mei: lifeNewPerson(s, c, s.rolls.mei, names.mei) };
  birthMark(s, c); // 几等人家、住哪儿、两个人差几等
  legacyBirth(s, c); // 家业、带着的老物件、上一世留在河畔里的痕迹
  eraStart(s, c); // 生之前的年代大事悄悄生效（era.ts）
  homeSync(s, c, null); // 生下来家里已经有的东西（home.ts）
  s.phase = "life";
  worldStartDay(s, c);
  return true;
}

function lifeNewPerson(s: LifeState, c: Content, r: Roll, name: string): Person {
  var fam = lifeFind(c.families, r.familyId);
  var tal = lifeFind(c.talents, r.talentId);
  return {
    name: name,
    alive: true,
    lifespan: growthBornLifespan(s, c),
    diedAtAge: null,
    familyId: fam.id,
    talentId: tal.id,
    stats: { body: r.stats.body, mind: r.stats.mind, charm: r.stats.charm, luck: r.stats.luck },
    born: { body: r.stats.body, mind: r.stats.mind, charm: r.stats.charm, luck: r.stats.luck },
    needs: { hunger: 80, energy: 90, mood: 70, clean: 80 },
    money: fam.money,
    moodSum: 0,
    moodDays: 0,
    active: { body: false, mind: false },
    flags: fam.traits.concat(tal.flags),
    tags: {},
  };
}

// ---------- 人生路线与关口 ----------

/** 这个人现在走在哪条路上：按年龄和标记从上往下取第一条符合的（最后一条兜底） */
function lifeTrack(c: Content, p: Person, age: number): Track {
  for (var i = 0; i < c.tracks.length; i++) {
    var t = c.tracks[i];
    var rq = t.requires || {};
    if (lifeInRange(age, rq.minAge, rq.maxAge) && lifeHasAll(p.flags, rq.flags) && lifeHasNone(p.flags, rq.notFlags)) return t;
  }
  return c.tracks[c.tracks.length - 1];
}

/** 日志里最后记下的这个人走的路：关口上的 results.track，或者一天小结里的 track。都没有是 "" */
function lifeLastTrack(s: LifeState, role: Role): string {
  for (var i = s.log.length - 1; i >= 0; i--) {
    var e = s.log[i];
    if (e.track && e.track[role]) return e.track[role]!;
    if (e.kind === "milestone" && e.results && e.results[role]) return e.results[role]!.track;
  }
  return "";
}

function lifeRound1(v: number): number {
  return Math.round(v * 10) / 10;
}

/** 按权重算分：属性乘权重相加，money 是积蓄，close 是两个人的亲近（要传 bond，不传按 0 算） */
function lifeScore(p: Person, w: ScoreWeights, bond?: Bond): number {
  var total = 0;
  for (var k in w) {
    var weight = (w as any)[k] as number;
    // kid_*：孩子的属性（family.ts → lifeKidBind 先挂上）
    total += weight * (k === "money" ? p.money : k === "close" ? (bond ? bond.close : 0) : k.indexOf("kid_") === 0 ? kidScoreStat(p, k) : p.stats[k as StatKey]);
  }
  return Math.round(total * 100) / 100;
}

/** 算关口的线用的亲近。对门不在了返回 undefined：要两个人才走得成的路，一个人走不了 */
function lifePairBond(s: LifeState, role: Role): Bond | undefined {
  var o = s.persons ? s.persons[lifeOther(role)] : null;
  return o && o.alive ? s.bond : undefined;
}

/** 这条线按原数给人看：积蓄是块，亲近本来就是 0~100。不乘 10，也不算考场上的发挥 */
function lifeScoreRaw(w: ScoreWeights): boolean {
  return !!(w.money || w.close);
}

function lifeOptionWeights(ev: LifeEvent, o: EventOption): ScoreWeights {
  return o.score || ev.score || {};
}

/** 「心智」「心智和魅力」：这条线看的是什么 */
/**
 * 给人看的分数：属性 × 10，往下取整（57.9 分不能显示成 58 分然后告诉他没过 58 的线）。
 * 属性本身还是 0~10，只有显示在关口和目标上的时候才换成百分制，读起来像考分。
 */
function lifePoints(v: number): number {
  return Math.floor(v * 10 + 1e-6);
}

/** 百分制带一位小数（往下取整）：整数部分和 lifePoints 一样 */
function lifeFinePoints(v: number): number {
  return Math.floor(v * 100 + 1e-5) / 10; // ε 是 lifePoints 的十倍：floor(这个数) 恒等于 lifePoints(v)
}

function lifeWeightsLabel(w: ScoreWeights): string {
  var parts: string[] = [];
  for (var k in w) parts.push(STAT_LABEL[k] || k);
  return parts.join("和");
}

/** 这个年纪的关口（没有就是 null） */
function lifeMilestoneAt(c: Content, age: number): LifeEvent | null {
  var ms = lifeIndex(c).milestones;
  for (var i = 0; i < ms.length; i++) if (ms[i].age === age) return ms[i];
  return null;
}

/** 这个人过不过这个关口（辍学的人不参加中考） */
function lifeMilestoneFor(ev: LifeEvent, p: Person): boolean {
  var rq = ev.requires || {};
  return p.alive && lifeHasAll(p.flags, rq.flags) && lifeHasNone(p.flags, rq.notFlags);
}

/** 这条路走不走得了。走不了返回原因（给玩家看的），走得了返回 null。swing 是这次的发挥 */
/** grown：成年以后钱按年写（money.ts）。只管那句话怎么写，走不走得了不看它 */
function lifeOptionLock(ev: LifeEvent, o: EventOption, p: Person, swing: number, bond?: Bond, grown?: boolean): string | null {
  var rq = o.requires || {};
  if (!lifeHasAll(p.flags, rq.flags) || !lifeHasNone(p.flags, rq.notFlags)) {
    // 带着 lockBy 里的标记的人看到的是那一句（断了供的殷实人家：「家里已经不管你了」，docs/MEANS.md 第八节）
    if (o.lockBy) for (var lf in o.lockBy) if (lifeHasFlag(p, lf)) return o.lockBy[lf];
    // 家里断了的人看到的是「家里已经不管你了」，别的人家看到的是这条路自己的 lock（docs/MEANS.md 第九节）
    for (var fl = 0; fl < (o.flagLocks || []).length; fl++) if (p.flags.indexOf(o.flagLocks![fl].flag) >= 0) return o.flagLocks![fl].text;
    return o.lock || "这条路不是给你留的"; // 家里拿不出这笔钱（docs/MEANS.md）
  }
  var line = lifeOptionMin(o, p); // 年代挪过的线（era.ts）
  if (line) {
    var w = lifeOptionWeights(ev, o);
    if (w.close && !bond) return "对门已经空了";
    var have = lifeScore(p, w, bond) + (lifeScoreRaw(w) ? 0 : swing);
    if (have < line) {
      return w.money
        ? "积蓄 " + moneyText(Math.floor(have), !!grown) + "，要 " + moneyText(line, !!grown)
        : w.close
          ? "亲近 " + Math.floor(have) + " 分，线是 " + line + " 分"
          : lifeWeightsLabel(w) + " " + lifePoints(have) + " 分，线是 " + lifePoints(line) + " 分";
    }
  }
  var cost = lifeOptionCost(ev, o, p);
  if (cost && p.money < cost) return "积蓄 " + moneyText(Math.floor(p.money), !!grown) + "，要 " + moneyText(cost, !!grown);
  return null;
}

/**
 * 正在进行的关口里，每个人每条路要掏多少钱：{ role: { optionId: 钱 } }（年代挪过的、家里替出的已经算掉，lifeOptionCost）。
 * 不要钱的路不写；锁着的路也写（锁上那句自己带数，客户端只在走得了的路上写「要花」）。不在关口里、谁都没有要花钱的路返回 null。
 * 原来路票上只写走不走得了：三十岁租一间房，存折上少了六成，选之前、揭晓时都没有一个字（docs/MONEY.md 第一节）
 */
function lifeMilestoneCosts(s: LifeState, c: Content): { [R in Role]?: { [optionId: string]: number } } | null {
  var pe = s.world && s.world.event;
  if (!pe || pe.kind !== "milestone") return null;
  var ev = lifeFindEvent(c, pe.eventId);
  var out: { [R in Role]?: { [optionId: string]: number } } = {};
  var any = false;
  for (var i = 0; i < pe.roles.length; i++) {
    var r = pe.roles[i];
    var costs: { [optionId: string]: number } = {};
    for (var j = 0; j < ev.options.length; j++) {
      var cost = ev.options[j].cost ? lifeOptionCost(ev, ev.options[j], s.persons![r]) : 0;
      if (cost > 0) { costs[ev.options[j].id] = cost; any = true; }
    }
    out[r] = costs;
  }
  return any ? out : null;
}

/**
 * 关口揭晓给人看的几样（client/scripts/ui/reveal.gd 拿它演：分数往上数、过线盖章、差几分停在线前）。
 * 只是把已经算出来的东西换成 score 的口径交出去，不影响结算。
 *   line   选的这条路的线
 *   luck   这一场的发挥（含默契托住的 steady）；看原数的线（积蓄、亲近）不算发挥，没有这两项
 *   差几分没够上的那条不在这儿：用 atlasMilestoneNear 给的 results.near（和锁上那句、结局页的「差一点」同一个数）
 */
function lifeReveal(ev: LifeEvent, o: EventOption, swing: number, steady: number, p?: Person) {
  var out: { line?: number; luck?: number; steady?: number } = {};
  var ow = lifeOptionWeights(ev, o);
  var line = p ? lifeOptionMin(o, p) : o.min || 0;
  if (line) out.line = lifeScoreRaw(ow) ? line : lifePoints(line);
  if (!lifeScoreRaw(o.min ? ow : ev.score || {})) {
    var sl = Math.round(swing * 10) || 0;
    if (sl !== 0) out.luck = sl;
    var st = Math.round(steady * 10);
    if (st > 0) out.steady = st;
  }
  return out;
}

function lifeRevealExtras(r: { line?: number; luck?: number; steady?: number }, x: ReturnType<typeof lifeReveal>) {
  if (x.line !== undefined) r.line = x.line;
  if (x.luck !== undefined) r.luck = x.luck;
  if (x.steady !== undefined) r.steady = x.steady;
}

/** 关口上这条路算哪条路：花钱进的重点、托关系进的单位，和考进去的是同一条（joins），两个人还是同路 */
function lifeRoad(ev: LifeEvent, optionId: string): string {
  var o = lifeFindOption(ev, optionId);
  return (o && o.joins) || optionId;
}

/** 关口一条路都走不通时走的那条：线最低的（一样低取写在后面的，内容里兜底的路习惯写在最后） */
function lifeMilestoneFallback(ev: LifeEvent): EventOption {
  // 只看谁都走得了的路：挂了标记的（接班、家里出钱的）不是兜底
  var open = ev.options.filter(function (o) { var rq = o.requires || {}; return !(rq.flags && rq.flags.length) && !(rq.notFlags && rq.notFlags.length); });
  if (!open.length) open = ev.options;
  var best = open[0];
  for (var i = 1; i < open.length; i++) {
    if ((open[i].min || 0) <= (best.min || 0)) best = open[i];
  }
  return best;
}

/** 这件事的选项有没有门槛：关口、由头，还有挂了家境标记或要花钱的普通事件（docs/MEANS.md 第三节） */
function lifeGated(ev: LifeEvent): boolean {
  if (ev.kind === "milestone" || ev.cue) return true;
  for (var i = 0; i < ev.options.length; i++) {
    var rq = ev.options[i].requires;
    if (ev.options[i].cost || (rq && ((rq.flags && rq.flags.length) || (rq.notFlags && rq.notFlags.length)))) return true;
  }
  return false;
}

/** 正在进行的关口里，每个人哪些路是锁着的：{ role: { optionId: 原因 } }。不在关口里返回 null */
function lifeMilestoneLocks(s: LifeState, c: Content): { [R in Role]?: { [optionId: string]: string } } | null {
  var pe = s.world && s.world.event;
  if (!pe) return null;
  var ev = lifeFindEvent(c, pe.eventId);
  if (!lifeGated(ev)) return null;
  lifeKidBind(s); // 主线和普通事件的选项也可以有门槛：家底、积蓄
  var out: { [R in Role]?: { [optionId: string]: string } } = {};
  for (var i = 0; i < pe.roles.length; i++) {
    var r = pe.roles[i];
    var locks: { [optionId: string]: string } = {};
    for (var j = 0; j < ev.options.length; j++) {
      var why = cueOptionLock(s, c, r, ev, ev.options[j], (pe.swing && pe.swing[r]) || 0, lifePairBond(s, r), moneyGrown(s));
      if (why) locks[ev.options[j].id] = why;
    }
    out[r] = locks;
  }
  return out;
}

/** 从现在到满 age 岁的第一天，还要过几个日子（今天就是那天返回 0） */
function lifeTurnsUntilAge(turn: number, age: number): number {
  for (var k = 0; k < 400; k++) if (lifeAgeAt(turn + k) >= age) return k;
  return 400;
}

/** have / need：给人看的数。属性类的线按「分」算（属性 × 10，满分 100），钱类的按块 */
// hx：分数线的「攒着的」那一截，百分制带一位小数往下取整（have 是它的整数部分）。小时候一回只长零点几分，界面拿它让尺上的点和分数后面的小数挪一挪
/** era：这条线被哪几件年代大事挪了（「考大学 +7」，era.ts → eraLineWhy）；没挪就不发 */
// pull：这条我还差，到时候对门拉得动（pull.ts → pullGoalHint），界面写「TA 能拉你 3 分」
/** cost / short：线够了、要交的钱还差（坐办公室头一年垫的那一笔）。ok 只看线（旧客户端照 ok 画），short 是还差几块 */
interface GoalLine { id: string; text: string; by: string; unit: string; have: number; need: number; ok: boolean; hx?: number; pull?: PullOffer; era?: string; cost?: number; short?: number }
/** kid：这是孩子的关口（age 是到时候爹妈的岁数）；also：另一道（自己的、孩子的）下一道关，比这一道远 */
interface GoalView { id: string; title: string; age: number; turns: number; lines: GoalLine[]; kid?: boolean; also?: GoalView }

/**
 * 目标条上摆哪几档名次（grades 的下标，从高到低）：比这个人走得了的最高那条路还高的。
 * 「差一点」（atlas.ts → atlasMilestoneNear）也只认这几档，两边是同一套线。
 */
function lifeTapeGrades(ev: LifeEvent, p: Person): number[] {
  var gw = ev.score || {};
  if (!ev.grades || lifeScoreRaw(gw) || !lifeWeightsLabel(gw)) return [];
  var top = 0;
  for (var j = 0; j < ev.options.length; j++) {
    var o = ev.options[j];
    if (!o.min) continue;
    var orq = o.requires || {};
    if (!lifeHasAll(p.flags, orq.flags) || !lifeHasNone(p.flags, orq.notFlags)) continue;
    var w = lifeOptionWeights(ev, o);
    if (w.money) continue;
    var line = lifeOptionMin(o, p);
    top = Math.max(top, lifeScoreRaw(w) ? line : lifePoints(line));
  }
  var out: number[] = [];
  for (var gi = ev.grades.length - 1; gi >= 0; gi--) if (lifePoints(ev.grades[gi].min) > top) out.push(gi);
  return out;
}

/**
 * 界面上常驻的那一条：下一个关口是什么、还有几个日子、每条路的线离你还有多远。
 * 这是日常行动的目的。没有带线的关口了（退休以后）返回 null。
 */
function lifeGoal(s: LifeState, c: Content, role: Role): GoalView | null {
  if (s.phase !== "life") return null;
  var p = s.persons![role];
  if (!p.alive) return null;
  var age = lifeAgeAt(s.turn);
  var seen = lifeSeenIds(s, role);
  lifeKidBind(s);
  var best: LifeEvent | null = null;
  // 孩子的下一道关（docs/FAMILY.md）：和自己的下一道关比谁近，近的那道摆在纸带上，另一道挂在 also 上（「今天押谁」）
  var kid = kidOf(s, role);
  var kbest: LifeEvent | null = null;
  var ms = lifeIndex(c).milestones;
  for (var i = 0; i < ms.length; i++) {
    var ev = ms[i];
    if (seen[ev.id] || !lifeMilestoneFor(ev, p)) continue;
    if (!ev.options.some(function (o) { return !!o.min; })) continue; // 没有线的关口不算目标
    if (kidIsGate(ev)) {
      if (kid && (!kbest || ev.kidAge! < kbest.kidAge!)) kbest = ev;
      continue;
    }
    if (ev.age! < age) continue;
    if (!best || ev.age! < best.age!) best = ev;
  }
  var own = best ? lifeGoalView(s, c, role, best, best.age!, lifeTurnsUntilAge(s.turn, best.age!)) : null;
  var kg = kbest && kid ? lifeGoalView(s, c, role, kbest, kid.bornAge + kbest.kidAge!, kidGateTurns(s, c, kid, kbest)) : null;
  if (kg) kg.kid = true;
  if (!own || !kg) return own || kg;
  var first = kg.turns < own.turns ? kg : own;
  var second = first === kg ? own : kg;
  first.also = second;
  return first;
}

/** 一道关摆在纸带上的样子：每条路的线离你还有多远 */
function lifeGoalView(s: LifeState, c: Content, role: Role, best: LifeEvent, atAge: number, turns: number): GoalView {
  var p = s.persons![role];
  // 线按关口那一年的年代标记算（era.ts）：关口那天早上才发生、才过期的大事，纸带上早早就是那天的数
  var at = { flags: eraFlagsAt(s, c, p, eraYear(s, c, atAge)) } as Person;
  var lines: GoalLine[] = [];
  for (var j = 0; j < best.options.length; j++) {
    var o = best.options[j];
    if (!o.min) continue;
    var orq = o.requires || {};
    if (!lifeHasAll(at.flags, orq.flags) || !lifeHasNone(at.flags, orq.notFlags)) continue; // 不是给这个人留的路不摆在目标条上
    var w = lifeOptionWeights(best, o);
    var have = lifeScore(p, w, lifePairBond(s, role));
    var raw = lifeScoreRaw(w);
    var need = lifeOptionMin(o, at);
    var gl: GoalLine = { id: o.id, text: o.text, by: lifeWeightsLabel(w), unit: w.money ? "块" : "分", have: raw ? Math.floor(have) : lifePoints(have), need: raw ? need : lifePoints(need), ok: have >= need };
    if (!raw) gl.hx = lifeFinePoints(have);
    var why = eraLineWhy(c, o, at.flags, raw);
    if (why) gl.era = why;
    if (!gl.ok) { var ph = pullGoalHint(s, c, role, best, o); if (ph) gl.pull = ph; }
    // 还没够着：哪样本事学到手这条线能低几分（skill.ts）
    if (!gl.ok) { var sh = skillLineHints(c, p, o, at.flags, eraYear(s, c, atAge), raw, lifeAgeAt(s.turn)); if (sh.length) gl.sk = sh; }
    else if (!w.money && o.cost) {
      var gcost = lifeOptionCost(best, o, p);
      if (gcost > p.money) {
        gl.cost = gcost;
        gl.short = Math.ceil(gcost - p.money - 1e-6);
        var pc = pullGoalHint(s, c, role, best, o);
        if (pc) gl.pull = pc;
      }
    }
    lines.push(gl);
  }
  // 比最高那条路还高的名次（grades）也摆上来：起点高的人不会开局就无事可冲，每道关都还有一条够一够的线
  var gw = best.score || {};
  var gis = lifeTapeGrades(best, at);
  var ghave = lifeScore(p, gw, lifePairBond(s, role));
  for (var gi = 0; gi < gis.length; gi++) {
    var gr = best.grades![gis[gi]];
    lines.push({ id: "grade:" + gis[gi], text: gr.label, by: lifeWeightsLabel(gw), unit: "分", have: lifePoints(ghave), need: lifePoints(gr.min), ok: ghave >= gr.min, hx: lifeFinePoints(ghave) });
  }
  return { id: best.id, title: best.title, age: atAge, turns: turns, lines: lines };
}

// ---------- 效果 ----------

function lifeHasFlag(p: Person, f: string): boolean {
  return p.flags.indexOf(f) >= 0;
}

/** g：长属性时的场合（见 growth.ts → growthCtx）。只改需求的调用可以不传 */
function lifeApplySelf(p: Person, d: SelfDelta, g?: GrowCtx) {
  for (var k in d) {
    var v = (d as any)[k] as number;
    if (k === "body" || k === "mind" || k === "charm" || k === "luck") {
      if (g) growthApply(p, k, v, g);
      else p.stats[k] = lifeClamp(Math.round((p.stats[k] + v) * 1000) / 1000, 0, 10);
    } else if (k === "hunger" || k === "energy" || k === "mood") {
      // clean 11-11 砍了，旧存档里带着的清洁不再变
      if (k === "mood" && v < 0 && lifeHasFlag(p, "tal_sunny")) v = v / 2;
      p.needs[k] = lifeClamp(p.needs[k] + v, 0, 100);
    }
  }
}

/** 亲近和默契越高越难涨（见 growth.ts → growthBond） */
function lifeApplyBond(s: LifeState, c: Content, d: Partial<Bond>) {
  growthBond(s, c, d);
}

// ---------- 事件 ----------

function lifeHasAll(flags: string[], need: string[] | undefined): boolean {
  if (!need) return true;
  for (var i = 0; i < need.length; i++) if (flags.indexOf(need[i]) < 0) return false;
  return true;
}

function lifeHasNone(flags: string[], banned: string[] | undefined): boolean {
  if (!banned) return true;
  for (var i = 0; i < banned.length; i++) {
    if (flags.indexOf(banned[i]) < 0) continue;
    // 「没吵翻」：吵翻过、后来和好了的也算。两个标记都留着（街坊记得），可往后的事照旧轮得到他们俩，二十八岁也还能跟对门过
    if (banned[i] === "p_estranged" && flags.indexOf("p_reunited") >= 0) continue;
    return false;
  }
  return true;
}

/** 已经遇到过的事件。传 role 时只算这个人遇到过的（solo 每个人一生各遇一次，比如两个人都要高考） */
function lifeSeenIds(s: LifeState, role?: Role): { [id: string]: boolean } {
  var seen: { [id: string]: boolean } = {};
  for (var i = 0; i < s.log.length; i++) {
    var e = s.log[i].events;
    if (e.qing && role !== "mei") seen[e.qing] = true;
    if (e.mei && role !== "qing") seen[e.mei] = true;
  }
  return seen;
}

/** 数值在 [lo, hi] 里（没写的一边不限） */
function lifeInRange(v: number, lo: number | undefined, hi: number | undefined): boolean {
  return (lo === undefined || v >= lo) && (hi === undefined || v <= hi);
}

function lifeEligible(ev: LifeEvent, t: TimeInfo, flags: string[], seen: { [id: string]: boolean }, ctx?: EligibleCtx): boolean {
  if (ev.cue) return false; // 由头不进随机池：人走到那儿、条件对上才来（cue_day.ts）
  if (ev.stage !== t.stage) return false;
  if (seen[ev.id]) return false;
  if (ev.seasons.length > 0 && (t.season === null || ev.seasons.indexOf(t.season) < 0)) return false;
  var rq = ev.requires || {};
  if (!lifeInRange(t.age, rq.minAge, rq.maxAge)) return false;
  if (ctx) {
    var b = ctx.bond;
    if (!lifeInRange(b.close, rq.minClose, rq.maxClose)) return false;
    if (!lifeInRange(b.sync, rq.minSync, rq.maxSync)) return false;
    if (!lifeInRange(b.distance, rq.minDistance, rq.maxDistance)) return false;
    if (rq.alone !== undefined && rq.alone !== ctx.alone) return false;
  } else if (rq.alone === true) {
    return false;
  }
  // 孩子在这个岁数段才发生（docs/FAMILY.md）：没孩子不发生。mirror 看两家里任一个孩子
  if (rq.kidAge) {
    var kas = ctx ? (ctx.kidAges || (ctx.kidAge !== undefined ? [ctx.kidAge] : [])) : [];
    if (!kas.some(function (ka) { return ka >= rq.kidAge![0] && ka <= rq.kidAge![1]; })) return false;
  }
  if (rq.ta && !(ctx && ctx.ta && lifeHasAll(ctx.ta, rq.ta.flags) && lifeHasNone(ctx.ta, rq.ta.notFlags))) return false;
  if (rq.work && !(ctx && workFit(rq.work.past ? ctx.past : ctx.works, rq.work, ev.kind === "mirror" ? undefined : ctx.role, t.age).length)) return false; // 认作品的事（pursuit_work.ts）
  if (rq.who && !(ctx && ctx.who && ctx.who(rq.who))) return false; // 老对手、徒弟（sport_back.ts）
  if (!birthRequires(rq, flags)) return false;
  return lifeHasAll(flags, rq.flags) && lifeHasNone(flags, rq.notFlags);
}

/** 给人打标记（不重复） */
function lifeAddFlags(p: Person, flags: string[] | undefined) {
  if (!flags) return;
  for (var i = 0; i < flags.length; i++) if (!lifeHasFlag(p, flags[i])) p.flags.push(flags[i]);
}

/** effects.flagsIf：按选之前的标记挑出这个人还要打上的（清贫人家没拿助学金的上大学背助学贷款） */
function lifeFlagsIf(p: Person, list: OptionEffects["flagsIf"]): string[] {
  var out: string[] = [];
  if (!list) return out;
  for (var i = 0; i < list.length; i++) {
    var w = list[i];
    if (lifeHasAll(p.flags, w.flags) && lifeHasNone(p.flags, w.notFlags)) out = out.concat(w.add);
  }
  return out;
}

/** 关口的 expect：这个人带着哪个 exp_*、走的这条路（按 joins 算）不在爸妈的单子上。断了供（fam_cut）的不再看 */
function lifeExpectMissed(ev: LifeEvent, o: EventOption, p: Person): boolean {
  if (!ev.expect || lifeHasFlag(p, "fam_cut")) return false;
  var road = o.joins || o.id;
  for (var f in ev.expect) if (lifeHasFlag(p, f) && ev.expect[f].indexOf(road) < 0) return true;
  return false;
}

/**
 * 记一回脸色（docs/MEANS.md 第八节）：头一回打 strain1，已经有了的打 fam_cut（家里不管了）。
 * 普通事件里写成两个选项各带 requires（notFlags: [strain1] 打 strain1 / flags: [strain1] 打 fam_cut），这里是关口上按 expect 记的那一回
 */
function lifeFace(p: Person) {
  if (lifeHasFlag(p, "fam_cut")) return;
  lifeAddFlags(p, [lifeHasFlag(p, "strain1") ? "fam_cut" : "strain1"]);
}

/** 摘标记：跳槽、转行的时候原来那一行和升到的那一级不跟着走（effects.drop） */
function lifeDropFlags(p: Person, flags: string[] | undefined) {
  if (!flags || !flags.length) return;
  p.flags = p.flags.filter(function (f) { return flags.indexOf(f) < 0; });
}

/** 按 id 找一件事。拿掉了的旧事也找得着：只剩名字，没有选项（长卷、回忆里还记着） */
function lifeFindEvent(c: Content, id: string): LifeEvent {
  var ix = lifeIndex(c);
  var ev = ix.byId[id] || ix.retired[id];
  if (ev) return ev;
  throw new Error("not found: " + id);
}

/** 这件事还在不在。拿掉了的旧事不算在：不能再碰上，也没有选项可查 */
function lifeHasEvent(c: Content, id: string | null | undefined): boolean {
  return !!id && !!lifeIndex(c).byId[id];
}

function lifeFindOption(ev: LifeEvent, optionId: string): EventOption | null {
  for (var i = 0; i < ev.options.length; i++) if (ev.options[i].id === optionId) return ev.options[i];
  return null;
}

/** 影子：按玩家过去的性格标签替他选择 */
/** 影子不替人做的决定：考过了线还去复读（小康白白用掉那笔钱）。只有没过线的才复读 */
function lifeShadowSkips(o: EventOption, p: Person): boolean {
  return o.effects.flags.indexOf("retake") >= 0 && !lifeHasFlag(p, "gaokao_bad");
}

/** 选了就跟对门远一截的那种（字面上看得见，docs/DRAMA.md 第七节） */
function lifeOptionHurts(o: EventOption): boolean {
  var b = o.effects && o.effects.bond;
  return !!(b && (b.close || 0) < 0);
}

function lifeShadowChoose(s: LifeState, c: Content, role: Role, eventId: string): string {
  var ev = lifeFindEvent(c, eventId);
  var tags = s.persons![role].tags;
  lifeKidBind(s);
  var pe = s.world && s.world.event;
  var swing = (pe && pe.eventId === eventId && pe.swing && pe.swing[role]) || 0;
  // 对门选了一条要你拉的路、你也走得了：影子跟着走这条（影子自己不去赌要人拉的路）
  var follow = pe && pe.eventId === eventId ? pullShadowFollow(s, c, ev, pe, role) : null;
  if (follow) return follow;
  var best: EventOption[] = [];
  var bestScore = -1;
  var me = s.persons![role];
  // 人不在，影子不替他跟爸妈翻脸（记脸色两回就断供，挡不回来）：爸妈单子上有够得着的路，就只在那几条里挑
  var keepFace = false;
  if (ev.kind === "milestone" && ev.expect) {
    for (var k = 0; k < ev.options.length; k++) {
      var ok = ev.options[k];
      if (!lifeOptionLock(ev, ok, me, swing, lifePairBond(s, role)) && !lifeExpectMissed(ev, ok, me) && !lifeShadowSkips(ok, me)) { keepFace = true; break; }
    }
  }
  // 影子不出门（outside.ts）：带 goto / tagAlong 的项，还有别的能选就不选
  var gated = lifeGated(ev);
  var open = ev.options.filter(function (x) { return !gated || !cueOptionLock(s, c, role, ev, x, swing, lifePairBond(s, role)); });
  // 伤人的话得本人说：人不在的时候，影子不替他把对门推开（只有伤人的可选才选它）。关口照旧按路选，那是一辈子的事
  var kind = ev.kind === "milestone" ? [] : ev.options.filter(function (x) { return !lifeOptionHurts(x) && !(ev.anyone && ev.anyone[x.id]); });
  for (var i = 0; i < ev.options.length; i++) {
    var o = ev.options[i];
    if (kind.length && kind.indexOf(o) < 0) continue;
    // 关口：走不了的路影子也不能替他选。够得着的路里，影子偏向线最高的那条（人往高处走），再看性格
    if (gated && cueOptionLock(s, c, role, ev, o, swing, lifePairBond(s, role))) continue;
    if (outsideShadowStays(o, open)) continue;
    if (ev.anyone && ev.anyone[o.id]) continue; // 一个人选了就收不回来的那样，影子不替人选（rift.ts）
    if (ev.kind === "milestone" && (lifeShadowSkips(o, me) || (keepFace && lifeExpectMissed(ev, o, me)))) continue;
    var score = ev.kind === "milestone" ? (o.min || 0) * 0.01 : 0;
    for (var j = 0; j < o.tags.length; j++) score += tags[o.tags[j]] || 0;
    if (score > bestScore) { bestScore = score; best = [o]; }
    else if (score === bestScore) best.push(o);
  }
  // 一条都走不通（内容写漏了兜底的路）：走线最低的那条。build-content 会拦，这里是热更新内容时的最后一道
  if (best.length === 0) return lifeMilestoneFallback(ev).id;
  return best[Math.floor(lifeRand(s) * best.length)].id;
}

function lifeEntry(s: LifeState, kind: LogEntry["kind"], text: string): LogEntry {
  var t = lifeTimeAt(s.turn);
  return {
    turn: s.turn, age: t.age, label: t.label, kind: kind, minute: s.world ? s.world.minute : null,
    events: { qing: null, mei: null }, choices: { qing: null, mei: null }, shadow: [], resonance: null, text: text,
  };
}

/** 结算一个事件（mirror 两人、solo 一人），返回日志 */
/** 选之前、选之后各拍一张：属性按成长账的口径（百分制一位小数），别的是原数 */
function lifeGotSnap(s: LifeState, p: Person): EventGot {
  return {
    body: lifeFinePoints(p.stats.body), mind: lifeFinePoints(p.stats.mind), charm: lifeFinePoints(p.stats.charm), luck: lifeFinePoints(p.stats.luck),
    hunger: Math.round(p.needs.hunger), energy: Math.round(p.needs.energy), mood: Math.round(p.needs.mood),
    money: Math.round(p.money), close: Math.round(s.bond.close), sync: Math.round(s.bond.sync),
  };
}

/** 两张一比，只留变了的项；什么都没变就是 null */
function lifeGot(a: EventGot, b: EventGot): EventGot | null {
  var out: EventGot = {};
  var any = false;
  for (var k in b) {
    var d = Math.round(((b as any)[k] - (a as any)[k]) * 10) / 10;
    if (d) { (out as any)[k] = d; any = true; }
  }
  return any ? out : null;
}

function lifeResolveEvent(s: LifeState, c: Content, pe: PendingEvent): LogEntry {
  var ev = lifeFindEvent(c, pe.eventId);
  var entry = lifeEntry(s, pe.kind, "");
  if (pe.kind === "mirror") birthMeet(s, entry); // 一起过完头一件事，就算认识了
  var grow = growthCtx(s, c, "event");
  lifeKidBind(s);
  entry.shadow = pe.shadow.slice();
  // 关口：要人拉的路，对门走了就拉过去（钱真塞过去），没走就换成自己够得着的（pull.ts）
  var gate = pullResolve(s, c, ev, pe);
  if (gate) entry.gate = gate;
  for (var i = 0; i < pe.roles.length; i++) {
    var role = pe.roles[i];
    var o = lifeFindOption(ev, pe.choices[role]!)!;
    entry.events[role] = ev.id;
    entry.choices[role] = o.id;
    var me = s.persons![role];
    var other = s.persons![lifeOther(role)];
    if (ev.kind === "milestone") {
      // 关口：先记成绩（事实），再走选的那条路（选择）
      var w = lifeOptionWeights(ev, o);
      var swing = (pe.swing && pe.swing[role]) || 0;
      var gw = ev.score || {};
      var gscore = lifeScore(me, gw, s.bond) + (lifeScoreRaw(gw) ? 0 : swing);
      var grade: Grade | null = null;
      for (var g = 0; g < (ev.grades || []).length; g++) if (gscore >= ev.grades![g].min) { grade = ev.grades![g]; break; }
      // 成绩单上的数要在扣钱、长属性之前算：那是走进考场那一刻的本事
      var sw = o.min ? w : gw;
      // 差一点：离哪条没走成的路最近（结局页上「差一点」读它，见 atlas.ts）。也是走进考场那一刻的数
      var near = atlasMilestoneNear(ev, o.id, me, swing, lifePairBond(s, role), gscore);
      var shown = lifeScoreRaw(sw) ? Math.floor(lifeScore(me, sw, s.bond)) : lifePoints(lifeScore(me, sw, s.bond) + swing);
      // 塞过去的钱：成绩单上记的是进门前自己兜里的数，塞的那一截揭晓时单画（entry.gate.pull）
      if (sw.money && pe.pull) {
        var pl = pe.pull[role], po = pe.pull[lifeOther(role)];
        if (pl && pl.unit === "块") shown = Math.floor(shown - pl.gap);
        if (po && po.unit === "块" && po.by === role) shown = Math.floor(shown + po.gap);
      }
      // 揭晓演出要的几样（线、发挥），也是走进考场那一刻的。差一点的那条就是上面的 near，不另算
      var reveal = lifeReveal(ev, o, swing, (pe.steady && pe.steady[role]) || 0, me);
      if (grade) lifeAddFlags(me, grade.flags);
      var cost = lifeOptionCost(ev, o, me);
      var purse = me.money;
      if (cost) me.money = Math.max(0, me.money - cost);
      var paid = Math.round((purse - me.money) * 10) / 10; // 这一关真掏出去的（兜里不够数的只掏到见底）
      if (o.effects.money) me.money += o.effects.money; // 助学金、家里出的钱
      lifeApplySelf(me, o.effects.self, grow);
      if (other.alive) lifeApplySelf(other, o.effects.other, grow);
      lifeApplyBond(s, c, o.effects.bond);
      var also = lifeFlagsIf(me, o.effects.flagsIf);
      var face = lifeExpectMissed(ev, o, me); // 选之前的标记：走的不是爸妈心里那条路
      lifeDropFlags(me, o.effects.drop);
      lifeAddFlags(me, o.effects.flags);
      lifeAddFlags(me, also);
      skillGive(c, me, o.effects.learn); // 关口不许写 learn（build-content），留着无害
      if (face) lifeFace(me);
      circleFade(c, ev, me); // 换了学校就换了老师（circle.ts）
      if (!entry.results) entry.results = {};
      var scored = false;
      for (var swk in sw) scored = true;
      // 成家那一关按亲近看能不能走到一起，不是卷子：走了不看线的路（和别人成家、一个人过），揭晓时不拿亲近数一遍分
      if (!o.min && sw.close) scored = false;
      entry.results[role] = {
        score: shown,
        // 走的是不看分的路、这一关也没有统一的卷子：没有分数可记。score 照旧是数字（旧安装包拿它当数字用），画不画看 scored
        scored: scored,
        unit: sw.money ? "块" : "分",
        grade: grade && grade.label ? grade.label : null, // 兜底那档不写字
        option: o.id,
        track: lifeTrack(c, me, entry.age).id,
      };
      // 过这道关之前走在哪条路上（长卷里上回记下的）：和 track 一样就是这一关没换路，揭晓卡不写「从今天起」（成家、安家不换行当）。头一道关之前没有记录，不写
      var was = lifeLastTrack(s, role);
      if (was) entry.results[role]!.was = was;
      // 这一关掏了多少、掏完兜里还剩多少（别的进项、出项都算完以后的数）：揭晓卡在自己走的那条路底下写一句
      if (paid > 0) { entry.results[role]!.paid = paid; entry.results[role]!.left = Math.floor(me.money); }
      lifeRevealExtras(entry.results[role]!, reveal);
      if (near) entry.results[role]!.near = near;
    } else {
      // 检定：这个选项成不成，看本事也看运气（见 growth.ts → growthResolveCheck）
      var before = pe.kind === "solo" ? lifeGotSnap(s, me) : null;
      var out = growthResolveCheck(s, c, pe, ev, o, role, entry);
      if (o.cost) me.money = Math.max(0, me.money - o.cost); // 由头、普通事件里花的钱（选之前已经按积蓄上过锁）
      lifeApplySelf(me, out.self, grow);
      if (other.alive) lifeApplySelf(other, o.effects.other, grow);
      lifeApplyBond(s, c, o.effects.bond);
      var ok = out.flags === o.effects.flags; // 检定没成（换了 fail 的标记）就不摘、不给钱、不看人打标记
      var also2 = ok ? lifeFlagsIf(me, o.effects.flagsIf) : [];
      if (ok) lifeDropFlags(me, o.effects.drop);
      if (ok && o.effects.money) me.money += o.effects.money; // 没成就没有这笔钱
      lifeAddFlags(me, out.flags);
      lifeAddFlags(me, also2);
      if (ok) folkChose(s, c, role, o); // 街坊那边近了远了（folk.ts）
      if (ok) cueGive(s, c, role, o.effects); // 熟练度、捡到的东西、推得开的门（cue_day.ts）
      // 这件事里上的那几回课（skill.ts）：记到长卷这一条上，客户端结这件事的时候说一声
      var notes = ok ? skillGive(c, me, o.effects.learn) : [];
      if (notes.length) { if (!entry.learn) entry.learn = {}; entry.learn[role] = notes; }
      if (before) {
        // 自己那件事：选了以后发生了什么（下文）、身上变了什么。挂了检定的那句已经在 entry.text 里了
        if (!entry.text && o.after) entry.text = o.after;
        var got = lifeGot(before, lifeGotSnap(s, me));
        if (got) { if (!entry.got) entry.got = {}; entry.got[role] = got; }
      }
    }
    if (pe.shadow.indexOf(role) < 0) {
      var own = talkOwn(pe, ev, role, o); // 商量定的，照自己头一回指的那项记（talk.ts）
      if (own) {
        natureCount(c, ev, own, me);
        for (var j = 0; j < own.tags.length; j++) me.tags[own.tags[j]] = (me.tags[own.tags[j]] || 0) + 1;
      }
    }
  }
  // 默契事件：选得不一样、但一个抛一个接，duet.ts 按「搭上了」结算，就不走下面的共鸣 / 错位了。
  // 关口：两个人都过这一关时，走了同一条路算共鸣，分开走算错位（关口不接「搭上了」和猜 TA）
  // 要两个人同时动手的事（tandem.ts）：齐没齐在那边已经定了，这儿只管记；整件事就是一场双人戏的（duo.ts）也一样
  if ((pe.kind === "mirror" && !talkResolve(s, c, pe, ev, entry) && !tandemResolve(s, c, pe, ev, entry) && !duoResolve(s, c, pe, ev, entry) && !duetCatch(s, c, pe, ev, entry)) || (pe.kind === "milestone" && pe.roles.length === 2)) {
    if (lifeRoad(ev, pe.choices.qing!) === lifeRoad(ev, pe.choices.mei!)) {
      entry.resonance = true;
      if (s.world) s.world.warm = true;
      var res = ev.resonance && ev.resonance[lifeRoad(ev, pe.choices.qing!)];
      if (res) {
        lifeApplyBond(s, c, res.bond);
        lifeAddFlags(s.persons!.qing, res.flags);
        lifeAddFlags(s.persons!.mei, res.flags);
        entry.text = res.text;
        if (res.memory) s.memories.push({ title: res.memory, eventId: ev.id, turn: s.turn, age: entry.age, vivid: 3 });
      } else if (pe.kind === "mirror") {
        lifeApplyBond(s, c, { sync: 1 });
        entry.text = "你们选了同一个答案。";
      }
    } else {
      entry.resonance = false;
      var one = riftAnyone(ev, pe.choices); // 有一个人选了就算数的那样（rift.ts）
      var apart = one || ev.dissonance;
      if (apart) {
        lifeApplyBond(s, c, apart.bond);
        lifeAddFlags(s.persons!.qing, apart.flags);
        lifeAddFlags(s.persons!.mei, apart.flags);
        entry.text = apart.text;
      }
      if (one && one.memory) s.memories.push({ title: one.memory, eventId: ev.id, turn: s.turn, age: entry.age, vivid: 3 });
    }
  }
  if (pe.kind === "mirror") knockMeet(s, ev); // 头一回碰上：往后能定暗号了（knock.ts）
  if (pe.kind === "milestone" && pe.roles.length === 2) pullReunion(s, c, ev, entry); // 上一道关走散了，这一道又走到一块儿
  workLog(s, c, pe, entry); // 说的是哪首歌、哪张画（pursuit_work.ts）
  s.log.push(entry);
  kidSync(s, c); // 拿到 has_kid 的人：生一个孩子（family.ts）
  return entry;
}

// ---------- 一天结束 → 跳到人生的下一个「被放大的一天」 ----------

/**
 * 睡前那一句。认真过的日子十天有八天是累狠了的，原来天天「累得倒头就睡」，日结卡头一行回回一样。
 * 按日子轮着说，同一天两个人一样的还是并成一句（下面 sleeps 比的是这一句）
 */
var SLEEP_TIRED = ["累得倒头就睡", "沾上枕头就着了", "眼皮打架，没等关灯就睡了", "躺下就没了动静"];
var SLEEP_FINE = ["睡得很香", "一觉睡到天亮", "睡得踏踏实实", "睡得安安稳稳"];
/** 累狠了，可是早早就睡下了（rules.yaml → daily.earlyBed）：第二天缓得过来 */
var SLEEP_EARLY = ["累了一天，早早睡下了", "天刚黑就躺下了", "没熬夜，早早关了灯", "回来就睡了，睡得沉"];
function lifeSleepWords(turn: number, tired: boolean, early?: boolean): string {
  var list = tired ? (early ? SLEEP_EARLY : SLEEP_TIRED) : SLEEP_FINE;
  return list[((turn * 7) % list.length + list.length) % list.length];
}

function lifeEndDay(s: LifeState, c: Content): LogEntry[] {
  var out: LogEntry[] = [];
  var persons = s.persons!;
  var w = s.world!;
  var summary = lifeEntry(s, "day", "");
  var parts: string[] = [];
  // 记下今天的心气，亲近变淡，岁数不饶人（要赶在下面「心情回归日常」之前）
  var missed = missedView(s, c, growthDayEnd(s, c)); // 没碰上的那天，两边各说一句（missed.ts）。趁今天还没翻过去
  focusDayEnd(s, c); // 今天照着心思过没有（focus.ts）
  kidDayEnd(s, c); // 孩子不押也自己长一点（family.ts）
  kidSync(s, c);
  var prevAge = lifeAgeAt(s.turn);
  var sleeps: string[] = [];
  var sleepers: string[] = [];
  var cash: { [R in Role]?: number } = {};
  var cashAny = false;
  for (var i = 0; i < ROLES.length; i++) {
    var p = persons[ROLES[i]];
    if (!p.alive) continue;
    // 晚上过完都去睡了。累狠了的人倒头就睡，第二天也缓不过来；
    // 可要是早早就睡下了（上了一天班直接回家睡，没加班没串门），第二天缓得过来大半：熬一晚，累一天（rules.yaml → daily.earlyBed）
    var tired = p.needs.energy < 15;
    var eb = c.rules.daily.earlyBed;
    var slept = w.actors[ROLES[i]];
    var early = !!eb && prevAge >= eb.from && !!slept && slept.asleep && slept.bed !== undefined && slept.bed <= eb.before;
    // 该上学的日子一整天没去报到：班主任晚上找上门来（rules.yaml → growth.truant，world.ts → worldTruantDay）。那几段长的本来就打了折（乘 truant.x）
    var truant = worldTruantDay(s, c, ROLES[i]);
    if (truant < 0) lifeApplySelf(p, { mood: truant });
    sleeps.push(truant < 0 ? "逃了一天学，晚上班主任找上门来，" + (tired ? "挨完说累得倒头就睡" : "挨了一顿说才睡下") : lifeSleepWords(s.turn, tired, early));
    sleepers.push(p.name);
    if (p.dayStart) {
      var gain: Partial<Stats> = {};
      for (var gk = 0; gk < STAT_KEYS.length; gk++) {
        var dv = Math.round((p.stats[STAT_KEYS[gk]] - p.dayStart[STAT_KEYS[gk]]) * 100) / 100;
        if (dv !== 0) gain[STAT_KEYS[gk]] = dv;
      }
      if (!summary.gains) summary.gains = {};
      summary.gains[ROLES[i]] = gain;
    }
    // 这一天兜里净多了多少（工钱减去花销，关口上交的学费首付也算在里头）：收工那一页写一句，上了一天班不至于只落一句「没长什么」
    if (p.dayMoney !== undefined) {
      var dm = Math.round((p.money - p.dayMoney) * 10) / 10;
      if (dm !== 0) { cash[ROLES[i]] = dm; cashAny = true; }
    }
    // 一辈子最高到过多少（结局页「一生」的圆表画浅色那一截）：每天收工时和今天的比一比。整条换掉，不在宿主对象上原地改
    var best = p.peak || p.born;
    var peak: Stats = { body: 0, mind: 0, charm: 0, luck: 0 };
    for (var pk = 0; pk < STAT_KEYS.length; pk++) {
      var sk = STAT_KEYS[pk];
      peak[sk] = Math.max(best ? best[sk] : p.stats[sk], p.stats[sk]);
    }
    p.peak = peak;
    // 这一天收工时走在哪条路上：和上回记下的不一样才记。关口以外换的路（辍学、下岗、摆摊、到岁数退下来）只有这里记得住，
    // 结局页「一生」那张纸的「一路」按它画（client/scripts/ui/life_summary.gd）
    var road = lifeTrack(c, p, prevAge).id;
    if (road !== lifeLastTrack(s, ROLES[i])) {
      if (!summary.track) summary.track = {};
      summary.track[ROLES[i]] = road;
    }
    // 回合之间的日子：需求回到日常水平，心情慢慢回归
    p.needs.hunger = 75;
    p.needs.energy = Math.max(tired ? (early ? eb!.energy : 65) : 90, habitVal(c, p, "wake")); // 睡得香（habit.ts）
    p.needs.mood = Math.min(100, Math.round(p.needs.mood * 0.6 + 60 * 0.4) + habitVal(c, p, "forget")); // 不记仇
  }
  // 两个人一个样就并成一句（「两个人都睡得很香」），不一样才各说各的
  if (sleeps.length === 2 && sleeps[0] === sleeps[1]) parts.push("两个人都" + sleeps[0]);
  else for (var si = 0; si < sleeps.length; si++) parts.push(sleepers[si] + sleeps[si]);
  summary.text = "这一天过去了。" + parts.join("，") + "。";
  out.push(summary);
  // 先占好位置（死讯、年代大事排在它后面），下面还要往上挂 goal、post：挂完再 s.log[si0] = summary 写回去。
  // 长卷是宿主数组（见 store.ts roomPlain），push 进去的那一份当场就导出了，之后改 summary 进不了存档
  var si0 = s.log.length;
  s.log.push(summary);
  backNight(s, c, out); // 夜里脱了衣服，才看见背上那张纸（back.ts）

  sportNight(s, c); // 伤着的，过了这一天就养好了（sport.ts）
  s.turn += 1;
  partTurn(s, c); // 自由日子的几个口子（parts.ts）跟着过一天
  // 朝下一道关挪了多少（「再过一天」的钩子：照这样还要几个日子）
  for (var gi = 0; gi < ROLES.length; gi++) {
    if (!persons[ROLES[gi]].alive || !w.goal0) continue;
    var dg = worldDayGoal(s, c, ROLES[gi], w.goal0[ROLES[gi]]);
    if (!dg) continue;
    if (!summary.goal) summary.goal = {};
    summary.goal[ROLES[gi]] = dg;
  }
  for (var m = 0; m < s.memories.length; m++) {
    var mem = s.memories[m];
    if (mem.vivid > 0 && (s.turn - mem.turn) % MEMORY_FADE_EVERY === 0) mem.vivid -= 1;
  }

  // 生老病死：大限看命数、体魄、一辈子的心气，还有对门的那个人（见 growth.ts → growthLimit）
  var gone = growthDeaths(s, c, prevAge);
  for (var d = 0; d < gone.length; d++) {
    var pp = persons[gone[d]];
    var de = lifeEntry(s, "death", nameThen(pp.name) + "在 " + pp.diedAtAge + " 岁那年离开了。");
    de.gone = gone[d];
    de.age = pp.diedAtAge!;
    out.push(de);
    s.log.push(de);
    // 人刚走，剩下的那个第二天早上不会哼着歌蹦。过几个日子自己缓过来（上面的「不记仇」）
    if (persons[lifeOther(gone[d])].alive) lifeApplySelf(persons[lifeOther(gone[d])], { mood: GONE_MOOD });
  }

  // 拉过的钩（promise.ts）：够上了就兑，到了岁数没够上记一句。赶在结局之前：两个人都走了，还开着的钩在这儿了结
  promiseSync(s, c, out);
  habitSync(s, c, out); // 养满年头的习惯长一档（habit.ts）

  // 路上的信：今天早上该到的送到（post.ts），挂在「这一天过去了」那条上
  postDeliver(s, c, summary);
  s.log[si0] = summary; // goal、post 挂好了，写回长卷（见上面 si0）
  // 今天的时间花在了哪：只发给客户端的那一份带上，长卷里那一份不带（一辈子七十几天，存档不用背着）
  // 兜里净多了多少（money）也一样只给客户端
  if (w.segs || cashAny || missed) {
    var si = out.indexOf(summary);
    if (si >= 0) {
      var copy: any = {};
      for (var ck in summary) copy[ck] = (summary as any)[ck];
      if (w.segs) copy.spent = w.segs;
      if (cashAny) copy.money = cash;
      if (missed) copy.missed = missed;
      out[si] = copy as LogEntry;
    }
  }

  if (!persons.qing.alive && !persons.mei.alive) {
    s.phase = "ended";
    s.world = null;
    legacyDerive(s); // 这一世走完才看得出来的事（同一年走的、干了一辈子同一行……），结局读得到
    s.ending = lifeEnding(s, c);
    legacyAbsorb(s, c); // 记进传承：各自留下了什么，街坊记住了什么
    atlasAbsorb(s, c); // 差一点就……；这一世的结局记进图鉴
    backLast(s, c, out); // 贴在身上、到最后也没看着的那张（back.ts）
    sealedLast(s, c); // 小时候封着、到这会儿也没挖着的那几行字，翻出来
    var end = lifeEntry(s, "end", lifeEndingText(s, c, s.ending) + promiseEndingText(s) + sealedEndingText(s) + wishEndingText(s, c) + lifeEpitaph(s));
    out.push(end);
    s.log.push(end);
  } else {
    eraTick(s, c, out); // 到了年份的年代大事（era.ts），赶在新一天开张之前：今天的行动和关口按新的规矩
    homeSync(s, c, out); // 家里添了什么、收起了什么（home.ts）：三档人家各按各的年份
    nestDay(s, c, false).forEach(function (e) { out.push(e); }); // 自己攒着的那样，钱够了搬回来（nest.ts）
    wishSync(s, c, out); // 六十岁那天早上：心里还搁着几桩事（wish.ts）
    worldStartDay(s, c);
  }
  natureSync(s, c); // 到了岁数，互相说说对方是个什么样的人（nature.ts）
  keepSync(s, c, prevAge); // 一章过完，摆几天出来各留一天（keep.ts）
  return out;
}

/** 一生的统计：默契事件数、共鸣数、默契率、同框次数 */
function lifeStats(s: LifeState): { mirrors: number; hits: number; rate: number; together: number } {
  var mirrors = 0, hits = 0, together = 0;
  for (var i = 0; i < s.log.length; i++) {
    var e = s.log[i];
    if (e.kind === "mirror" && !(e.talk && e.talk.kind !== "half")) { mirrors++; if (e.resonance) hits++; } // 商量出来的、猜拳定的不算默契（talk.ts）
    if (e.kind === "together") together++;
  }
  return { mirrors: mirrors, hits: hits, rate: mirrors > 0 ? Math.round((hits / mirrors) * 100) : 0, together: together };
}

// ---------- 结局 ----------

function lifePairEndingOk(s: LifeState, e: PairEnding, st: { rate: number; together: number }): boolean {
  var rq = e.requires || {};
  var flags = s.persons!.qing.flags.concat(s.persons!.mei.flags);
  if (!lifeHasAll(flags, rq.flags) || !lifeHasNone(flags, rq.notFlags)) return false;
  if (!lifeInRange(s.bond.close, rq.minClose, rq.maxClose)) return false;
  if (!lifeInRange(s.bond.sync, rq.minSync, rq.maxSync)) return false;
  if (!lifeInRange(s.bond.distance, rq.minDistance, rq.maxDistance)) return false;
  if (!lifeInRange(s.memories.length, rq.minMemories, rq.maxMemories)) return false;
  if (!lifeInRange(st.rate, rq.minRate, rq.maxRate)) return false;
  return rq.minTogether === undefined || st.together >= rq.minTogether;
}

function lifeLifeEndingOk(p: Person, e: LifeEnding): boolean {
  var rq = e.requires || {};
  if (!lifeHasAll(p.flags, rq.flags) || !lifeHasNone(p.flags, rq.notFlags)) return false;
  for (var k in rq.stats || {}) if (p.stats[k as StatKey] < ((rq.stats as any)[k] as number)) return false;
  return lifeInRange(p.diedAtAge === null ? 0 : p.diedAtAge, rq.minDiedAge, rq.maxDiedAge);
}

/** 按顺序取第一个满足条件的结局（内容校验保证最后一条没有条件，必然兜底） */
function lifeEnding(s: LifeState, c: Content): EndingResult {
  var st = lifeStats(s);
  var pair = c.endings.pair[c.endings.pair.length - 1].id;
  for (var i = 0; i < c.endings.pair.length; i++) {
    if (lifePairEndingOk(s, c.endings.pair[i], st)) { pair = c.endings.pair[i].id; break; }
  }
  var lives: { [R in Role]: string } = { qing: "", mei: "" };
  for (var r = 0; r < ROLES.length; r++) {
    var p = s.persons![ROLES[r]];
    lives[ROLES[r]] = c.endings.lives[c.endings.lives.length - 1].id;
    for (var j = 0; j < c.endings.lives.length; j++) {
      if (lifeLifeEndingOk(p, c.endings.lives[j])) { lives[ROLES[r]] = c.endings.lives[j].id; break; }
    }
  }
  var out: EndingResult = { pair: pair, lives: lives };
  for (var q = 0; q < ROLES.length; q++) {
    var later = birthLater(c, s.persons![ROLES[q]], nestWorth(s, c, ROLES[q]));
    if (later !== null) (out.later = out.later || {})[ROLES[q]] = later;
  }
  return out;
}

/** 长卷末尾的结局文字：两人的结局 + 各自的一生 */
/** 对门走了，剩下那个人的心情掉多少 */
var GONE_MOOD = -30;

/** 名字后头接汉字：「小满在」「Tom 在」。名字末尾是字母数字才空一格 */
function nameThen(name: string): string {
  return /[A-Za-z0-9]$/.test(name) ? name + " " : name;
}

/** 内容里的 {name}（后头习惯空一格）换成名字，空不空格看名字 */
function nameIn(text: string, name: string): string {
  return text.split("{name} ").join(nameThen(name)).split("{name}").join(name);
}

function lifeEndingText(s: LifeState, c: Content, e: EndingResult): string {
  var pe = lifeFind(c.endings.pair, e.pair);
  var own = !birthNextDoor(s) && pe.apart; // 不住一处的有另一份就用那一份
  var out = "「" + ((own && own.title) || pe.title) + "」" + (own ? own.text : pe.text) + "\n";
  for (var r = 0; r < ROLES.length; r++) {
    var p = s.persons![ROLES[r]];
    var le = lifeFind(c.endings.lives, e.lives[ROLES[r]]);
    out += p.name + " ·「" + le.title + "」" + nameIn(le.text, p.name);
    var later = e.later && e.later[ROLES[r]];
    out += (typeof later === "number" ? birthLaterText(s, c, ROLES[r], later) : "") + nestKeepText(s, c, ROLES[r]) + "\n";
  }
  return out;
}

/** 人生长卷底部的题词 */
function lifeEpitaph(s: LifeState): string {
  var st = lifeStats(s);
  var together = st.together, rate = st.rate;
  return "你们一起过了 " + s.turn + " 个被记住的日子，同框 " + together + " 次，留下 " + s.memories.length + " 段共同回忆，默契率 " + rate + "%。";
}
