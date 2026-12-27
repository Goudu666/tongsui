// 河畔里的世界：一天五段、走动、行动（吃饭/睡觉/上学/玩）、生存需求、同框、按地点触发事件。
// 纯函数，由 room.ts 的房间每 tick 调用；Node 单测里可以直接驱动。
//
// 时间怎么走（2026-11 重做，见 docs/GDD.md「时间」）：
//   一天切成五段（SLOTS）。走路、看、顺手的事（吃饭、洗澡、买早点、敲门）不花时间。
//   每一段两个人各自挑一件正经事（或者「歇着」），两个人都定了，这一段才在眼前过去（PLAY_MIN_PER_SEC），
//   一段做一件事 = 那件事按分钟做了几遍（Actor.scale），所以内部还是按分钟算，成长数值不用推倒。
//   钟点仍然是一天里的第几分钟（w.minute）：定的时候停在这一段的开头，过的时候一路走到这一段的结尾。
//
// 一件一件做（2026-11-11，worldActOnce）：在点位上按一下，就做「一回」这件事——写作业 1.5 小时就是这个人自己的钟往前拨
//   1.5 小时，当场结算，当场看到涨了什么、累了多少。一段里能做好几件，这一段的时间用完（或按「就这么过」）才算这个人定了。
//   两个人各有各的钟（Actor.spent），同一个点做同一件事、各自钟上的时间对得上一半以上，才算搭伴；后到的那个人到的时候，
//   先做的那个也补上搭伴的那一份。「做到点」（worldAct 不带 once）还是原来那样：把这一段剩下的时间整段押上，段末结算。
//   两种做法同样的时间换同样的成长和需求（needs 的折算见 worldNeedsFactor），所以校准过的数不跟着变。

var DAY_START = 390; // 06:30 醒来
var DAY_END = 1320; // 22:00
/** 一天的五段：[从, 到, 名字]。上学上班占中间几段，见 worldDutySlots */
var SLOTS: [number, number, string][] = [[390, 480, "早上"], [480, 720, "上午"], [720, 930, "下午"], [930, 1110, "傍晚"], [1110, 1320, "晚上"]];
/** 两个人都定了以后，这一段在眼前过去有多快：游戏分钟 / 现实秒（三个半钟头约两秒半） */
var PLAY_MIN_PER_SEC = 90;
/** 对门早就定了，你还在转悠：等这么多秒，影子替你定这一段（不设倒计时，只防一个人走开了把另一个人晾着） */
var SLOT_PATIENCE = 90;
var WALK_SPEED = 360; // 像素/秒
var SPOT_RADIUS = 110;
var REST_DAY_CHANCE = 0.3; // 歇着的日子：不上学也不上班，两个人都有一整天
/**
 * 影子（不在线的人）替人过日子，不替人拼：吃饭睡觉、上学上班一样不落，
 * 可空下来的时间只有一部分会跟着对门搭伴（FOLLOW）、一部分会朝下一个关口使劲（STRIVE），不挣外快也不花钱。
 * 这两个数定的是「人不在的时候落下多少」：影子该落在不上心和一半一半之间，不能比本人在的时候还强（tools/paths.mjs 里有影子的活法）
 */
var SHADOW_FOLLOW = 0.2;
var SHADOW_STRIVE = 0.2;
/** 搭伴：两个人同时在同一个点做同一件事，这次的成长乘这个数 */
var TOGETHER_BOOST = 1.5;
var MEMORY_BOOST = 2;
/** 带：TA 这项属性每比你高 1 点，你再多 LEAD_PER_POINT，最多 LEAD_MAX */
var LEAD_PER_POINT = 0.1;
var LEAD_MAX = 0.5;

function worldFindAction(c: Content, id: string): Action {
  return lifeAt(lifeMapIndex(c).actions, id);
}

/**
 * 带标记门槛的行动（requires.flags / notFlags），顺序和 c.map.actions 里一样。worldView 每秒五回拿它给两个人各排一张 unlocks，
 * 一百多件行动里带门槛的只是一小半。和 lifeIndex 一样记在闭包里，换了一份内容就重排。
 */
var worldGatedActions = (function () {
  var actions: Action[] | null = null;
  var n = -1;
  var gated: Action[] = [];
  return function (c: Content): Action[] {
    if (c.map.actions === actions && actions.length === n) return gated;
    var next: Action[] = [];
    for (var i = 0; i < c.map.actions.length; i++) {
      var rq = c.map.actions[i].requires;
      if (rq && (rq.flags || rq.notFlags)) next.push(c.map.actions[i]);
    }
    actions = c.map.actions;
    n = actions.length;
    gated = next;
    return gated;
  };
})();

function worldZoneAt(c: Content, x: number, y: number): string | null {
  for (var i = 0; i < c.map.zones.length; i++) {
    var r = c.map.zones[i].rect;
    if (x >= r[0] && x <= r[0] + r[2] && y >= r[1] && y <= r[1] + r[3]) return c.map.zones[i].id;
  }
  return null;
}

/** 这个世界 y 落在哪张图上 */
function worldSceneAt(c: Content, y: number): Scene | null {
  var i = Math.floor(y / c.map.stride);
  for (var k = 0; k < c.map.scenes.length; k++) if (c.map.scenes[k].index === i) return c.map.scenes[k];
  return null;
}

/**
 * 这个人现在去不去得了这张图。unlock 顶上写的条件都要满足；any 里满足一条就行（河对岸：18 岁，或者 15 岁考上了市重点……）。
 * 今天要去这张图上报到的人（上学、上班）总去得了。去不了返回原因
 */
function worldSceneLock(s: LifeState, c: Content, sc: Scene, role: Role, today?: { duty: Duty | null; story: string | null }): string | null {
  // 今天事件的 goto 把他送来的（跟着家里出门、跟着对门去）：unlock 说不行也开着。早上排事的时候（today）还没出门，不算（outside.ts）
  if (!today && outsideSent(s, role, sc)) return null;
  // 主线带着上门的那天开着；别的时候要认识了才进得了别人家（birth.ts）
  if (sc.home) return (today ? today.story : storySceneToday(s, c, role)) === sc.id ? null : birthSceneLock(s, sc, role);
  if (sc.lodge) return worldLodged(s, c, role) || worldLodged(s, c, lifeOther(role)) ? null : "那院里没有你认识的人"; // 小院：住这儿的，和来串门的对门
  if (sc.trip) return OUTSIDE_TRIP_LOCK; // 海边、乡下：只有 goto 送得来
  var u = sc.unlock;
  if (!u) return null;
  var duty = today ? today.duty : worldDuty(s, c, role);
  if (duty && lifeAt(lifeMapIndex(c).spots, duty.spot).scene === sc.id) return null;
  // 主线今天在这张图上等着他：第一次自己过桥看灯，就是主线带过去的
  if ((today ? today.story : storySceneToday(s, c, role)) === sc.id) return null;
  var age = lifeAgeAt(s.turn);
  var p = s.persons![role];
  var why = function (q: SceneUnlock): string | null {
    // 公园 45 岁才常去、新家 30 岁：二三十岁的人被拦下来，不能说「还太小了」
    if (q.minAge !== undefined && age < q.minAge) return age >= 18 ? "还不到常去" + sc.name + "的时候" : "还太小了，一个人去不了" + sc.name;
    if (q.maxAge !== undefined && age > q.maxAge) return "已经不去" + sc.name + "了";
    if (!lifeHasAll(p.flags, q.flags) || !lifeHasNone(p.flags, q.notFlags)) return "没有去" + sc.name + "的由头";
    return null;
  };
  var top = why(u);
  if (top || !u.any) return top;
  var first: string | null = null;
  for (var i = 0; i < u.any.length; i++) {
    var w = why(u.any[i]);
    if (!w) return null;
    if (!first) first = w;
  }
  return first;
}

function worldIdle(a: Actor | null): boolean {
  return a !== null && a.action === null && !a.asleep;
}

function worldAliveRoles(s: LifeState): Role[] {
  return ROLES.filter(function (r) { return s.persons![r].alive && s.world!.actors[r] !== null; });
}

/** 按归属找点位：自己家的床、自己家的饭桌 */
function worldSpotFor(s: LifeState, c: Content, action: string, role: Role): Spot | null {
  var any: Spot | null = null;
  for (var i = 0; i < c.map.spots.length; i++) {
    var sp = c.map.spots[i];
    if (sp.action !== action) continue;
    var z = lifeAt(lifeMapIndex(c).zones, sp.zone);
    if (z.owner === role && birthHomeOf(s, role) === z.scene) return sp;
    if (!z.owner && !any) any = sp;
  }
  return any;
}

/** 自己家那张床：生在哪张图上就是哪张图上的（birth.ts）。那张图还没有他的床（内容改了）就用老楼的 */
function worldBedAt(s: LifeState, c: Content, role: Role): Spot {
  var bed = worldSpotFor(s, c, "sleep", role);
  if (bed && bed.scene === birthHomeOf(s, role)) return bed;
  for (var i = 0; i < c.map.spots.length; i++) {
    var sp = c.map.spots[i];
    if (sp.scene === BIRTH_OLD_HOME && sp.action === "sleep" && lifeAt(lifeMapIndex(c).zones, sp.zone).owner === role) return sp;
  }
  return bed!;
}

/**
 * 这个人每天早上在哪张床上醒来：走了外地那条路的（上学上班的地方在外地那张图上）在出租屋，
 * 三十岁安家买了房的在新家，别的在楼里自己家。放假的日子也一样在那边醒来，想回来得自己坐车。
 * 生在两处的两个人成了一家（p_married 加 p_apart），三十岁起也住新家：不能领了证还各回各的爸妈家。真对门的不用搬，两扇门就隔着个楼道
 */
function worldHomeBed(s: LifeState, c: Content, role: Role): Spot {
  var p = s.persons![role];
  var age = lifeAgeAt(s.turn);
  var tr = lifeTrack(c, p, age);
  var want: string | null = null;
  var house = nestHouse(s, role);
  if (tr.duty && worldSceneOf(c, lifeAt(lifeMapIndex(c).spots, tr.duty.spot)).far) want = "rental";
  else if (house) return worldBedIn(c, house.scene, house.side) || worldBedAt(s, c, role); // 自己攒钱搬过去的（nest.ts）
  else if (age >= 30 && worldOwnRoof(p)) want = "newhome";
  else if (worldLodged(s, c, role)) {
    want = "nook";
    // 成了一家的住一间屋：两个人都回左屋那张床，右屋空着放东西
    if (lifeHasFlag(p, "p_married")) return worldBedIn(c, want, "qing") || worldBedAt(s, c, role);
  }
  return (want ? worldBedIn(c, want, role) : null) || worldBedAt(s, c, role);
}

/** 一张图上的床（出租屋、新家：不分谁家） */
function worldBedIn(c: Content, scene: string, role?: Role): Spot | null {
  var first: Spot | null = null;
  for (var i = 0; i < c.map.spots.length; i++) {
    var sp = c.map.spots[i];
    if (sp.scene !== scene || sp.actions.indexOf("sleep") < 0) continue;
    // 小院左右两间屋各一张床，按人分（床的 id 以 bed_qing / bed_mei 结尾）；别的图就一张
    if (!role || sp.id === scene + "_bed_" + role || sp.id === "bed_" + role) return sp;
    if (!first) first = sp;
  }
  return first;
}

/** 住在小院里（nook.yaml）：三十岁安家那一关租了房、两家合住的。成了一家的跟着搬的那个走：一个租了、一个说还住老屋，也还是住在一处 */
function worldLodged(s: LifeState, c: Content, role: Role): boolean {
  var p = s.persons![role], o = s.persons![lifeOther(role)];
  if (!p.alive || lifeAgeAt(s.turn) < 30) return false;
  var let0 = function (q: Person) { return lifeHasFlag(q, "home_rent") || lifeHasFlag(q, "home_share"); };
  if (worldOwnRoof(p)) return false;
  return let0(p) || (lifeHasFlag(p, "p_married") && lifeHasFlag(o, "p_married") && let0(o));
}

/** 三十岁以后住新家的：自己买了房，或者不住一处的两个人成了一家 */
function worldOwnRoof(p: Person): boolean {
  return lifeHasFlag(p, "home_own") || lifeHasAll(p.flags, ["p_married", "p_apart"]);
}

function worldSceneOf(c: Content, sp: Spot): Scene {
  return lifeAt(lifeMapIndex(c).scenes, sp.scene);
}

/** 人在不在外地那一片（外地、出租屋）。两片之间只能自己坐车（worldExit），影子和被叫过去的都过不去 */
function worldFarAt(c: Content, a: Actor): boolean {
  var sc = worldSceneAt(c, a.y);
  return !!sc && sc.far;
}

/** 这一段的时间剩不到这么多分钟（最短的正经事也要二十分钟），就算这个人定了（不用再按「就这么过」） */
var READY_LEFT = 20;

/** 这一段在路上花掉的分钟（过桥、坐车） */
function worldRide(a: Actor, slot: number): number {
  return a.rideSlot === slot ? a.ride || 0 : 0;
}

// ---------- 一天五段 ----------

/** 这个钟点在第几段（22:00 以后算最后一段） */
function worldSlotAt(minute: number): number {
  for (var i = 0; i < SLOTS.length; i++) if (minute < SLOTS[i][1]) return i;
  return SLOTS.length - 1;
}

/** 一段钟点 [从, 到] 和第 i 段碰不碰得上。没写钟点的算碰得上 */
function worldOverlaps(win: [number, number] | null | undefined, i: number): boolean {
  if (!win) return true;
  return win[0] < SLOTS[i][1] && win[1] > SLOTS[i][0];
}

/**
 * 日程占哪几段 [第一段, 最后一段]：最晚报到的那一刻所在的段起，到下班那一刻所在的段止。
 * 下班时那一段还剩一大半（上到 16:00 的大学），那一段就还给自己。
 */
function worldDutySlots(d: Duty): [number, number] {
  var from = worldSlotAt(d.arrive[1] - 1);
  var to = worldSlotAt(d.until - 1);
  if (to > from && d.until - SLOTS[to][0] < (SLOTS[to][1] - SLOTS[to][0]) / 2) to -= 1;
  return [from, to];
}

/** 这一段真能花在一件事上的分钟：一段的长度 × slotUse，再扣掉路上的（过桥、坐车） */
function worldSlotLeft(c: Content, slot: number, ride: number): number {
  return (SLOTS[slot][1] - SLOTS[slot][0]) * c.rules.daily.slotUse - ride;
}

/** 这一段里一件一件做掉了多少分钟 */
function worldSpent(a: Actor, slot: number): number {
  return a.spentSlot === slot ? a.spent || 0 : 0;
}

/** 这个人自己的钟：段头 + 路上 + 一件一件做掉的（不超过段尾）。整段的事、上学、睡觉不拨这个钟 */
function worldClock(w: WorldState, a: Actor): number {
  return Math.min(SLOTS[w.slot][0] + worldRide(a, w.slot) + worldSpent(a, w.slot), SLOTS[w.slot][1]);
}

/** 这一段这个人还剩多少分钟能花在事情上 */
function worldTimeLeft(c: Content, w: WorldState, a: Actor): number {
  return worldSlotLeft(c, w.slot, worldRide(a, w.slot)) - worldSpent(a, w.slot);
}

/**
 * 需求按几回算。一段做满 K 回同一件事（K = 这一段的分钟 ÷ 这件事的分钟），需求一共按 1 + (K − 1) × needsUse 回算（rules.yaml）。
 * 摊到每一回上就是 needsUse + (1 − needsUse) ÷ K：一件一件做和「做到点」整段做，同样的时间累得一样多。
 * 一件事比一段还长（早上那一段修车）就按做了几分之几算
 */
function worldNeedsFactor(c: Content, slot: number, act: Action): number {
  var u = worldNeedsUse(c);
  var span = worldSlotLeft(c, slot, 0);
  if (span <= 0 || act.minutes <= 0) return 1;
  return Math.min(1, u + (1 - u) * act.minutes / span);
}

/** 这个人这一段定了没有：按了「就这么过」、在做一件这一段还没完的事、睡了、这一段的时间一件一件用完了，或者已经不在了 */
function worldReady(s: LifeState, role: Role): boolean {
  var w = s.world!;
  var a = w.actors[role];
  if (!a || !s.persons![role].alive) return true;
  if (w.ready[role] || a.asleep) return true;
  return a.action !== null && a.until !== null && a.until > SLOTS[w.slot][0];
}

/** 新的一段：这一段的打算、顺手的事、一件一件做的记录都清掉 */
function worldSlotReset(w: WorldState) {
  delete w.breath; // 一段在眼前过去了，也算歇过一口气（breath.ts）
  w.ready = {};
  w.quick = [];
  w.wait = 0;
  w.runs = {};
  w.paid = [];
}

// ---------- 新的一天 ----------

/** 成家这一块的默契事：两口子、两家孩子、知己的（worldStartDay 里先让它们，不被主线挤掉） */
function worldFamilyMirror(ev: LifeEvent): boolean {
  var f = (ev.requires && ev.requires.flags) || [];
  return f.indexOf("has_kid") >= 0 || f.indexOf("p_married") >= 0 || f.indexOf("p_confidant") >= 0;
}

function worldStartDay(s: LifeState, c: Content) {
  eraSync(s, c); // 年代标记跟上今天的年份（正常过日子 eraTick 已经做了；跳着过的、修过的存档在这儿补上）
  homeSync(s, c, null); // 家里的东西也一样（home.ts）
  var t = lifeTimeAt(s.turn);
  var persons = s.persons!;
  var actors: { [R in Role]: Actor | null } = { qing: null, mei: null };
  for (var i = 0; i < ROLES.length; i++) {
    var r = ROLES[i];
    if (!persons[r].alive) continue;
    // 在自己的床边醒来（外地的在出租屋，买了房的在新家）；两个人睡同一处（都在外地念书）就错开一点
    var bed = worldHomeBed(s, c, r);
    var bx = bed.at[0];
    if (r === "mei" && actors.qing && actors.qing.y === bed.at[1] && Math.abs(actors.qing.x - bx) < 60) bx += 80;
    actors[r] = { x: bx, y: bed.at[1], action: null, spot: null, until: null, asleep: false };
    var st = persons[r].stats;
    persons[r].dayStart = { body: st.body, mind: st.mind, charm: st.charm, luck: st.luck };
    persons[r].dayMoney = persons[r].money;
    birthMorning(s, c, r); // 家里的早饭和零花（birth.ts）
  }

  // 命运给今天准备的事：mirror 一件（两人都在世时），每人 solo 一件。要走到对的地方才会发生。
  var did = againDid(s); // 上一世见过的老事少来（again.ts）
  var seen = lifeSeenIds(s);
  var fate: WorldState["fate"] = { mirror: null, qing: null, mei: null };
  // 主线（story.ts）：今天排上的那一件占掉命运的那一格。先算它，不吃随机数。关口那天不排
  var msToday = lifeMilestoneAt(c, t.age);
  var msDue = !!msToday && ROLES.some(function (r) { return lifeMilestoneFor(msToday!, persons[r]) && !lifeSeenIds(s, r)[msToday!.id]; });
  // 孩子的关口（family.ts）：自己今天没有关口的日子，孩子到了岁数的那道今天过
  // 主线照排（不当自己的关口那样让开）：中年一个日子三年，四道孩子的关口再占四天，第五章的三件就排不下了
  var kidGate = msDue ? null : kidGateToday(s, c);
  var story = storyToday(s, c, t, msDue && !msToday!.withStory); // withStory 的关口（挑大梁）那天主线照排
  var storyScene = function (r: Role): string | null {
    var id = story[r] || story.mirror;
    return id ? storyFindEvent(c, id)!.scene : null;
  };
  // 被主线顶替掉的旧事件不再进随机池
  var replaced = storyReplaced(c);
  // 事情出在哪张图上，那张图这个人得去得了：八岁的孩子遇不上少年宫走廊里的事（除非家里送去学琴），不然这一天命运准备的事白白落空
  var reach = function (e: LifeEvent, r: Role): boolean {
    if (replaced[e.id]) return false;
    if (!e.where) return true;
    var z = lifeAt(lifeMapIndex(c).zones, e.where);
    return !worldSceneLock(s, c, lifeAt(lifeMapIndex(c).scenes, z.scene), r, { duty: lifeTrack(c, persons[r], t.age).duty, story: storyScene(r) });
  };
  var kidAges: number[] = [];
  for (var ki = 0; ki < ROLES.length; ki++) { var ka0 = kidAgeFor(s, ROLES[ki]); if (ka0 !== null) kidAges.push(ka0); }
  var together: EligibleCtx = { bond: s.bond, alone: false, kidAges: kidAges, works: s.works, past: workPast(s) };
  var suits: ((e: LifeEvent) => boolean) | null = null, meetBoth: ((e: LifeEvent) => boolean) | null = null;
  if (persons.qing.alive && persons.mei.alive) {
    var both = persons.qing.flags.concat(persons.mei.flags);
    // requires.either 按各人自己的标记判（outside.ts）：三档人家的「夏天」，两个人里有一个是那一档的就行
    suits = function (e: LifeEvent): boolean { return birthEventHere(s, c, e, ROLES) && lifeEligible(e, t, both, seen, together) && outsideEither(e, [persons.qing.flags, persons.mei.flags]); };
    var open = function (e: LifeEvent): boolean { return reach(e, "qing") && reach(e, "mei"); };
    meetBoth = function (e: LifeEvent): boolean { return suits!(e) && open(e); };
    // 家里安排的（treat.ts）：和下面抽的那件各走各的。自己过关口的那天不排；孩子的关口是早上的事，傍晚照样来
    var treat = msDue ? null : treatToday(s, c, t, seen, suits, open);
    if (treat) fate.treat = treat;
    var mirrors = c.events.filter(function (e) { return e.kind === "mirror" && !e.duo && !e.treat && tandemLoose(e) && (!e.talk || e.talk === "agree") && meetBoth!(e); });
    // 运气好的两个人，命运准备的事也多一点
    var luck = (persons.qing.stats.luck + persons.mei.stats.luck) / 2 - 5;
    if (mirrors.length > 0 && lifeRand(s) < (t.stage === "childhood" ? 0.6 : 0.45) + luck * c.rules.daily.luckFate) {
      fate.mirror = lifePickWeighted(s, mirrors, function (e) { return e.weight * againWeight(did, e.id) * (e.talk ? TALK_BOOST : 1) * promiseBoost(s, c, e.id) * sealedBoost(s, c, e.id); })!.id; // 拉了钩的那几件更容易来（promise.ts），上一世有没拆的字也是（sealed.ts）；都没有乘的是 1
    }
  }
  // 一辈子只演一回的双人戏（duo.ts）：到了岁数、今天又没有主线和关口，就是今天
  // 「一二三」一个年纪保底一件（talk.ts），排在双人戏后头
  if (!story.mirror && !msDue && !kidGate) fate.mirror = duoToday(s, c, t, seen) || (meetBoth && tandemToday(s, c, t, seen, meetBoth)) || fate.mirror;
  var side = suits && !msDue && !kidGate ? talkToday(s, c, t, seen, suits) : null; // 多出来的一件：一人半句、猜拳定（talk.ts）
  if (side) fate.side = side;
  for (var j = 0; j < ROLES.length; j++) {
    var role = ROLES[j];
    if (!persons[role].alive) continue;
    var flags = persons[role].flags;
    var ctx: EligibleCtx = { bond: s.bond, alone: !persons[lifeOther(role)].alive, ta: persons[lifeOther(role)].flags, works: s.works, past: workPast(s), role: role };
    var myKid = kidAgeFor(s, role);
    if (myKid !== null) ctx.kidAge = myKid;
    // solo 按人算：对门遇到过的事，你也可能遇到（但同一天两人不会是同一件）
    var mine = lifeSeenIds(s, role);
    if (fate.qing) mine[fate.qing] = true;
    // 各自的事要对得上人在哪儿：住在外地的人碰不上老楼楼道里的事，命运也不往隔着一趟车的那一片给他排事（outside.ts → outsideLocal）。
    // 两个人的事（mirror）不管：「留下的那个领着回来的那个沿河走」这种，本来就是一个人从外地回来
    var far = outsideFar(s, c, role);
    var mayMeet = function (e: LifeEvent): boolean { return e.kind === "solo" && birthEventHere(s, c, e, [role]) && lifeEligible(e, t, flags, mine, ctx) && outsideEither(e, [flags]) && outsideLocal(s, c, e, far, role) && reach(e, role); };
    // 一辈子的线（arc.ts）：和下面抽的那件各走各的，傍晚来。先排它：今天有它，小事就算多排了一样
    var step = arcToday(s, c, role, mayMeet);
    if (step) { if (!fate.arc) fate.arc = {}; fate.arc[role] = step; }
    var solos = c.events.filter(function (e) { return !e.arc && !e.folk && mayMeet(e); });
    // 六十岁以后五年才一个日子：两个人都在的那两三天，关口、主线已经够满，各自的小事让一让；对门走了以后的日子，每天必有一件，先说那几件跟 TA 有关的
    var lone = t.stage === "old" && ctx.alone;
    var chance = lone ? 1 : t.stage === "old" && msDue && story.mirror ? 0 : focusSolo(c, persons[role]);
    if (solos.length > 0 && lifeRand(s) < chance) {
      var pick = lifePickWeighted(s, solos, function (e) { return againWeight(did, e.id) * (lone && e.requires && e.requires.alone ? e.weight * 3 : e.weight) * (breathBacks(c, e) ? BREATH_BACK : 1); })!; // 收从前那一笔的先来（breath.ts）
      // 满的日子，抽到的不一定留（breath.ts）。六十岁以后不减：五年才一个日子，减了那几件就一辈子轮不到
      if (t.stage === "old" || breathKeep(s, c, story, msDue, fate, role, pick)) fate[role] = pick.id;
    }
    // 街坊朋友的事（folk.ts）：不多挤。谁都碰得上、也没下文的小事换成它；今天本来空着的，也来
    var held = fate[role] ? lifeFindEvent(c, fate[role]!) : null;
    if (held ? !(held.requires.flags || []).length && !breathLeads(held) : breathCrowd(s, story, msDue, fate, role) <= FOLK_ROOM + (t.stage === "childhood" ? 1 : 0)) fate[role] = folkToday(s, c, role, mayMeet, !!held) || fate[role];
  }

  // 主线今天在另一片上（在外地念书的人，过年那天的楼里、临走那天的楼下）：这一天就在那一片醒来——放假回来了、要走的那天还在家。
  // 回来的这一天不上学不上班（歇着）
  var off: { [R in Role]?: boolean } = {};
  var back = false;
  // 两个人的事（不是主线的那些）也一样：一个在外地、一个在河畔里，今天准备的那件就是「TA 回来一趟」——不把人接回来，
  // 隔着四个钟头的车，影子也叫不过来，非得有人先坐一整段的车才碰得上。考试、报到那天不接：人走不开
  var visit: string | null = null;
  if (fate.mirror && !story.mirror && !story.qing && !story.mei && !msDue && !kidGate && outsideFar(s, c, "qing") !== outsideFar(s, c, "mei")) {
    var ve = lifeFindEvent(c, fate.mirror), vw = ve.where;
    if (vw) visit = lifeAt(lifeMapIndex(c).zones, vw).scene;
    else if (ve.duo) visit = worldHomeBed(s, c, outsideFar(s, c, "qing") ? "mei" : "qing").scene; // 双人戏没有定在哪儿：谁在河畔里，就回谁那儿
  }
  for (var hr = 0; hr < ROLES.length; hr++) {
    var hrole = ROLES[hr], ha = actors[hrole], hs = storyScene(hrole) || visit;
    if (!ha || !hs) continue;
    var far = lifeAt(lifeMapIndex(c).scenes, hs).far;
    if (far === worldFarAt(c, ha)) continue;
    var hb = far ? worldBedIn(c, "rental") : worldBedAt(s, c, hrole);
    if (!hb) continue;
    ha.x = hb.at[0] + (hrole === "mei" && actors.qing && actors.qing.y === hb.at[1] && Math.abs(actors.qing.x - hb.at[0]) < 60 ? 80 : 0);
    ha.y = hb.at[1];
    off[hrole] = true;
    back = true;
  }
  // 「回来一趟」只算平常分在两片的：两个人都在外地念书、一起回来过年的，平常就在一块儿
  if (back && persons.qing.alive && persons.mei.alive) {
    back = worldSceneOf(c, worldHomeBed(s, c, "qing")).far !== worldSceneOf(c, worldHomeBed(s, c, "mei")).far;
  }

  // 成家这一块的默契事（两口子、两家孩子：requires 看 has_kid / p_married / p_confidant）抽到了、主线今天又不是非过不可的，先让家里的事：
  // 中年第五、六章几乎天天有一件没过的主线 mirror，不让的话三十到五十九岁的随机 mirror 一件也出不来。
  // 让掉的那件没摆出来过，不算错过，明天接着排（storyNextBeat）；章里剩的日子不够了（force / last）就不让了
  var homeFirst = !!fate.mirror && !!story.mirror && story.force.indexOf(story.mirror) < 0 && (story.last || []).indexOf(story.mirror) < 0 && worldFamilyMirror(lifeFindEvent(c, fate.mirror));
  if (story.mirror && !homeFirst) fate.mirror = story.mirror;
  for (var sr = 0; sr < ROLES.length; sr++) if (story[ROLES[sr]]) fate[ROLES[sr]] = story[ROLES[sr]];
  if (story.force.length > 0) fate.force = story.force;
  storyMarkShown(s, c, fate);

  // 关口：到了年纪的第一天。还有人没过、而且轮得到他，今天早上就发生
  var ms = lifeMilestoneAt(c, t.age);
  if (ms) {
    var due = ROLES.some(function (r) { return lifeMilestoneFor(ms!, persons[r]) && !lifeSeenIds(s, r)[ms!.id]; });
    if (due) fate.milestone = ms.id;
  }
  if (!fate.milestone && kidGate) fate.milestone = kidGate.id;

  // 关口那天不歇：考试、报到都在今天
  var rest = lifeRand(s) < REST_DAY_CHANCE && !fate.milestone;
  // 只给碰上主线的那个人放一天（off），对门照常上学上班：不然两个人白白多出一整天凑在一起，亲近涨得比活法还快
  //   - 回来的那一天（主线在另一片）
  //   - 主线那件事落在大人上班的钟点上（傍晚的楼下、对岸）。上学上班不逃，不然只有碰上歇班日才过得上，
  //     多半拖到章末强制。小孩上学的那几件（一路去上学）本来就写在上学的钟点，不算
  if (msDue && !msToday!.withStory) off = {};  // 主线照排的关口（孩子的、挑大梁）那天，碰上主线的照样放一天
  else {
    for (var sri = 0; sri < ROLES.length; sri++) {
      var sr0 = ROLES[sri];
      var sid = story[sr0] || story.mirror;
      if (off[sr0] || !sid || !persons[sr0].alive || t.age < 18) continue;
      var sd = lifeTrack(c, persons[sr0], t.age).duty;
      var sk = storySlotIndex(storyFindEvent(c, sid)!);
      if (sd && sk >= worldDutySlots(sd)[0] && sk <= worldDutySlots(sd)[1]) off[sr0] = true;
    }
  }
  // 成年以后一个日子就是一年（中年是三年）：歇班那天工钱照发。不然这一年有没有收入全看歇不歇，攒不攒得下钱成了碰运气
  if (t.stage !== "childhood" && t.stage !== "teen") {
    for (var pi = 0; pi < ROLES.length; pi++) {
      var pp = persons[ROLES[pi]];
      if (!rest && !off[ROLES[pi]]) continue;
      var pd = pp.alive ? lifeTrack(c, pp, t.age).duty : null;
      if (pd && pd.money > 0) pp.money += worldWage(c, pp, pd, t.age);
    }
  }

  var goal0: WorldState["goal0"] = {};
  for (var gi = 0; gi < ROLES.length; gi++) {
    var g0 = persons[ROLES[gi]].alive ? wishTape(s, c, ROLES[gi]) : null;
    if (!g0) continue;
    var have0: { [line: string]: number } = {};
    var need0: { [line: string]: number } = {};
    for (var gl = 0; gl < g0.lines.length; gl++) { have0[g0.lines[gl].id] = g0.lines[gl].have; need0[g0.lines[gl].id] = g0.lines[gl].need; }
    goal0[ROLES[gi]] = { id: g0.id, have: have0, need: need0 };
  }

  s.world = {
    goal0: goal0,
    segs: {},
    minute: DAY_START,
    slot: 0,
    ready: {},
    playing: false,
    wait: 0,
    quick: [],
    runs: {},
    paid: [],
    rest: rest,
    off: off,
    back: back,
    dutyDone: {},
    actors: actors,
    event: null,
    fate: fate,
    done: [],
    warm: false,
  };
}

/** 记下今天的一截时间（小结卡上画成一条）。挨着的同一件事并成一截 */
function worldSeg(w: WorldState, role: Role, act: Action, label: string, f: number, t: number, tg: boolean) {
  if (t - f < 1) return;
  if (!w.segs) w.segs = {};
  var list = w.segs[role] || (w.segs[role] = []);
  var last = list.length ? list[list.length - 1] : null;
  if (last && last.a === act.id && Math.abs(last.t - f) < 1 && !!last.tg === tg) { last.t = t; return; }
  var seg: DaySeg = { a: act.id, l: label, f: f, t: t };
  if (tg) seg.tg = true;
  list.push(seg);
}

/**
 * 一天收工：下一道关那条正在够的线，今天挪了多少、照这样还要几个日子。
 * 在 lifeEndDay 里 turn 已经加过一以后调（turns 从明天算起）。今天过了那道关（目标换了）就不写
 */
function worldDayGoal(s: LifeState, c: Content, role: Role, goal0: { id: string; have: { [line: string]: number }; need?: { [line: string]: number } } | undefined): DayGoal | null {
  if (!goal0) return null;
  var g = wishTape(s, c, role);
  if (!g || g.id !== goal0.id || g.lines.length === 0) return null;
  // 够不着的线里，今天挪得最多的那条（你在冲的）；都没挪就最低那条；都够着了就最高那条
  var pick: GoalLine | null = null;
  var gain = function (l: GoalLine) { return l.have - (goal0.have[l.id] === undefined ? l.have : goal0.have[l.id]); };
  for (var i = 0; i < g.lines.length; i++) {
    var l = g.lines[i];
    if (!l.ok) {
      if (!pick || pick.ok || gain(l) > gain(pick) || (gain(l) === gain(pick) && l.need < pick.need)) pick = l;
    } else if (!pick || (pick.ok && l.need > pick.need)) pick = l;
  }
  if (!pick) return null;
  // 冲的那条照今天这样来不及、别的也没有来得及的：说离得最近的那条（纸带上盯着的就是它，goal_panel.gd 的 target_line）。
  // 不然纸带写「领唱还差 4 分」，收工卡写「翻跟头还差 13 分」，头一道关就让人看不懂
  if (!g.wish && !pick.ok && worldDayShort(pick) > gain(pick) * g.turns && !worldDayAlt(g, pick, gain, gain(pick))) {
    for (var ni = 0; ni < g.lines.length; ni++) {
      var nl = g.lines[ni];
      if (!nl.ok && worldDayShort(nl) / Math.max(1, nl.need) < worldDayShort(pick) / Math.max(1, pick.need)) pick = nl;
    }
  }
  var have0 = goal0.have[pick.id] === undefined ? pick.have : goal0.have[pick.id];
  var out: DayGoal = { title: g.title, turns: g.turns, line: pick.text, unit: pick.unit, have0: have0, have: pick.have, need: pick.need, ok: pick.ok };
  if (g.wish) out.wish = true; // 心愿（wish.ts）：没有「还剩几个日子」，收工页换一种说法
  var moved = pick.have - have0;
  if (!pick.ok && moved > 0) out.pace = Math.ceil((pick.need - pick.have) / moved);
  // 本事（skill.ts）：今天学到手一样，这条线低了（need0 是早上的线）；还没到手的，说得出哪样挪得动它
  var n0 = goal0.need ? goal0.need[pick.id] : undefined;
  if (n0 !== undefined && n0 !== pick.need) out.need0 = n0;
  if (pick.sk && pick.sk.length) out.sk = pick.sk;
  var crossed: string[] = [];
  for (var j = 0; j < g.lines.length; j++) {
    var h0 = goal0.have[g.lines[j].id];
    var nd0 = goal0.need && goal0.need[g.lines[j].id] !== undefined ? goal0.need[g.lines[j].id] : g.lines[j].need; // 早上的线：今天本事到手把线拉下来够着的也算
    if (g.lines[j].ok && h0 !== undefined && h0 < nd0) crossed.push(g.lines[j].text);
  }
  if (crossed.length) out.crossed = crossed;
  if (out.pace !== undefined && out.pace > g.turns && !g.wish) {
    var alt = worldDayAlt(g, pick, gain, moved);
    if (alt) out.alt = { line: alt.text, unit: alt.unit, have: alt.have, need: alt.need, ok: alt.ok };
  }
  return out;
}

function worldDayShort(l: GoalLine): number {
  return l.need - l.have;
}

/**
 * 正在冲的那条照今天这样来不及：纸带上近一点、够得着的那条。没够着的线里，今天挪过的照它自己的速度、
 * 没挪过的（同一个单位）照今天冲的那条挪的速度，剩下的日子够得上的，差得最少的那条；
 * 一条都没有就是已经够着的线里最高的（先守住它）。都没有返回 null
 */
function worldDayAlt(g: GoalView, pick: GoalLine, gain: (l: GoalLine) => number, moved: number): GoalLine | null {
  var near: GoalLine | null = null, kept: GoalLine | null = null;
  var room = Math.max(g.turns, 0);
  for (var i = 0; i < g.lines.length; i++) {
    var l = g.lines[i];
    if (l === pick) continue;
    if (l.ok) { if (!kept || l.need > kept.need) kept = l; continue; }
    var short = l.need - l.have;
    var rate = gain(l) > 0 ? gain(l) : l.unit === pick.unit ? moved : 0;
    if (rate <= 0 || short > rate * room) continue;
    if (!near || short < near.need - near.have) near = l;
  }
  return near || kept;
}

// ---------- 走动 ----------

/**
 * 客户端上报位置。服务器只做限速和边界，不做碰撞（合作游戏，信任客户端的走位）。
 * 人只在这一层地面上左右走：y 不认客户端的，上下楼、出门都走出口（worldExit）
 */
function worldMove(s: LifeState, c: Content, role: Role, x: number, y: number, dtSec: number): boolean {
  if (s.phase !== "life") return false;
  var a = s.world!.actors[role];
  if (!worldIdle(a) || !s.persons![role].alive) return false;
  if (typeof x !== "number" || isNaN(x)) return false;
  var sc = worldSceneAt(c, a!.y);
  x = lifeClamp(x, 0, sc ? sc.width : c.map.size[0]);
  var dx = x - a!.x;
  var max = WALK_SPEED * Math.max(dtSec, 0.05) * 1.6 + 30;
  if (Math.abs(dx) > max) x = a!.x + (dx > 0 ? max : -max);
  a!.x = x;
  return true;
}

/** 走出口：门、楼梯、街口。站在出口跟前才行，不花时间。去不了的图回原因 */
function worldExit(s: LifeState, c: Content, role: Role, exitId: string): string | null {
  if (s.phase !== "life" || !s.world) return "人生还没开始";
  var w = s.world;
  var a = w.actors[role];
  if (!a || !s.persons![role].alive) return "你已经不在了";
  if (w.playing) return "这一段正在过";
  if (w.event && w.event.roles.indexOf(role) >= 0) return "先做完眼前的选择";
  if (!worldIdle(a)) return a.asleep ? "已经睡下了" : "这一段已经定了";
  if (liftIs(exitId)) return liftGo(s, c, role, exitId); // 叫车、抄近路（lift.ts）
  var ex: Exit;
  try { ex = lifeFind(c.map.exits, exitId); } catch (e) { return "没有这个出口"; }
  if (Math.abs(ex.at[0] - a.x) > SPOT_RADIUS || Math.abs(ex.at[1] - a.y) > 1) return "走近一点";
  var to = lifeAt(lifeMapIndex(c).scenes, ex.to);
  var lock = worldSceneLock(s, c, to, role);
  if (lock) return lock;
  a.x = ex.arrive[0];
  a.y = ex.arrive[1];
  outsideSeen(s, to, role); // 头一回走进早市（outside.ts）
  // 过桥、坐车：路上的时间从这一段里扣（这一段再做事就只剩扣掉以后的那些；去外地一趟就是一整段）
  if (ex.ride > 0) {
    if (a.rideSlot !== w.slot) a.ride = 0;
    a.ride = (a.ride || 0) + Math.round(ex.ride * (1 - habitVal(c, s.persons![role], "ride"))); // 说走就走（habit.ts）
    a.rideSlot = w.slot;
  }
  return null;
}

// ---------- 行动 ----------

/** 这个人今天的日程。没有（还没上学、退休了、今天歇着）返回 null。歇着的日子只有写了 restDuty 的路才有（清贫人家的孩子看一上午摊） */
function worldDuty(s: LifeState, c: Content, role: Role): Duty | null {
  if (s.world!.off && s.world!.off[role]) return null;
  var tr = lifeTrack(c, s.persons![role], lifeAgeAt(s.turn));
  var d = s.world!.rest ? tr.restDuty || null : tr.duty;
  // 带着 rules.daily.flagDuty 里的标记（家里有人住院的少年）：上学拖到傍晚，歇着的日子在医院（outside.ts，返回副本）
  var today = outsideFlagDuty(s, c, role, d, !!s.world!.rest);
  // 今天这个班挑了别的过法（shift.ts）：几点下班、挣多少、累多少都按那一份
  var way = s.world!.shift && s.world!.shift[role];
  return way && today ? shiftDuty(c, s.persons![role], lifeAgeAt(s.turn), today, way) || today : today;
}

/** 这一天的工钱：路上写的数，乘上关口挣来的那一级、家境的那一截（rules.yaml → daily.wageFlags，wageFlagsFrom 岁起才乘） */
function worldWage(c: Content, p: Person, duty: Duty, age: number): number {
  var m = duty.money;
  var wf = c.rules.daily.wageFlags;
  var from = c.rules.daily.wageFlagsFrom || 0;
  if (m > 0 && wf && age >= from) for (var f in wf) if (lifeHasFlag(p, f)) m *= wf[f];
  if (m > 0) m *= 1 + habitVal(c, p, "wage"); // 会办事（habit.ts）
  if (m > 0) m *= eraWageFactor(c, p); // 年代大事：下海那几年做买卖的、下岗那几年厂里的（era.ts）
  return Math.round(m * 10) / 10;
}

/** 日程现在还去不去得了：今天有、还没去过、没迟到（日程的第一段过去了就是迟到，那一段拿去干别的了） */
/**
 * 这件事算不算自己挑的（rules.yaml → growth.chosenWeight，growth.ts → growthCtx 的 chosen）：日程本身不算；
 * 今天该上学上班（歇着的日子是看摊这类 restDuty）的那几段逃了去做别的也不算。上学前、放了学、没有日程的日子才算
 */
function worldChosen(s: LifeState, c: Content, role: Role, act: Action, slot: number): boolean {
  if (act.duty) return false;
  var d = worldDuty(s, c, role);
  if (!d) return true;
  var ds = worldDutySlots(d);
  return slot < ds[0] || slot > ds[1];
}

/**
 * 逃学（rules.yaml → growth.truant）：今天该上学（不是歇着的日子、没被放一天），这一段是上学的钟点，人却在做别的。
 * 那几段长的打折（growthCtx 的 truant，乘 truant.x）；一整天没去报到的，收工时班主任找上门来（worldTruantDay）。
 * 歇着的日子看摊（restDuty）、跟家里出门、碰上主线放了一天（w.off）、辍学打零工的都不算
 */
function worldTruant(s: LifeState, c: Content, role: Role, act: Action, slot: number): boolean {
  if (act.duty || act.sleep || s.world!.rest) return false;
  var d = worldDuty(s, c, role);
  if (!d) return false;
  var ds = worldDutySlots(d);
  return slot >= ds[0] && slot <= ds[1] && growthTruantAge(c, s.persons![role], lifeAgeAt(s.turn));
}

/** 今天一整天没去上学（该上学的日子、没去报到）：返回心情掉多少（负数），不算逃学返回 0。lifeEndDay 在收工那一页写上 */
function worldTruantDay(s: LifeState, c: Content, role: Role): number {
  var w = s.world!;
  var tr = c.rules.growth.truant;
  if (!tr || w.rest || w.dutyDone[role] || !s.persons![role].alive || !w.actors[role]) return 0;
  if (!worldDuty(s, c, role) || !growthTruantAge(c, s.persons![role], lifeAgeAt(s.turn))) return 0;
  return tr.mood;
}

/**
 * 日程里放了学那一截（殷实人家爸妈报的班、清贫人家帮家里）：比同组本来那条（id 等于 group、下学早的那条）多长的那部分。
 * growth.chosenWeight 那几岁里这一截也按放了学的时间算重，不然爸妈报的班反倒不如回家写作业，跟爸妈摊牌倒成了划算的事。
 * 歇着的日子（restDuty）、不在那几岁、没有同组本来那条的，返回 null
 */
function worldDutyAfter(s: LifeState, c: Content, role: Role, duty: Duty): Partial<Stats> | null {
  var age = lifeAgeAt(s.turn);
  if (s.world!.rest || !duty.stats || growthChosenWeight(c, age) <= 1) return null;
  var tr = lifeTrack(c, s.persons![role], age);
  if (!tr.group || tr.id === tr.group) return null;
  var base: Track | null = null;
  for (var i = 0; i < c.tracks.length; i++) if (c.tracks[i].id === tr.group) base = c.tracks[i];
  if (!base || !base.duty || base.duty.until >= duty.until) return null;
  var out: Partial<Stats> = {};
  var any = false;
  for (var k in duty.stats) {
    var v = ((duty.stats as any)[k] as number) - (((base.duty.stats || {}) as any)[k] || 0);
    if (v > 0) { (out as any)[k] = v; any = true; }
  }
  return any ? out : null;
}

function worldDutyOpen(s: LifeState, c: Content, role: Role): Duty | null {
  var d = worldDuty(s, c, role);
  if (!d || s.world!.dutyDone[role] || s.world!.slot > worldDutySlots(d)[0]) return null;
  return d;
}

/** 这个人这一段里做过的顺手事（行动 id）。w.quick 记的是「谁:哪件」，换一段就清空 */
function worldQuickDone(w: WorldState, role: Role): string[] {
  return w.quick.filter(function (k) { return k.indexOf(role + ":") === 0; }).map(function (k) { return k.slice(role.length + 1); });
}

/**
 * 这个点位现在给这个人做什么。同一个物件不同年纪做不同的事（书桌：翻小人书 → 写作业 → 看书），
 * 取第一个轮得到他的；日程行动只对今天要来这儿报到的人出现。都不合适时返回原因。
 */
/**
 * 这个点位上现在做哪件事。一个点位是一张小菜单（content/maps/*.yaml 的 spots[].actions，协议 8）：
 * want 是玩家在菜单上点的那一件；不给就是菜单上头一件能做的（影子、机器人、旧安装包都这么挑，校准过的数不动）。
 */
function worldPickAction(s: LifeState, c: Content, role: Role, sp: Spot, want?: string): { act: Action | null; why: string } {
  var age = lifeAgeAt(s.turn);
  var p = s.persons![role];
  var slot = s.world!.slot;
  var why = "这儿现在没什么可做的";
  var late: Action | null = null;
  // 上班的另外两种过法（「duty:push」「duty:half」，shift.ts）：做的还是日程这一件
  var way = shiftOfWant(want);
  if (way) {
    var od = worldDutyOpen(s, c, role);
    if (!od || od.spot !== sp.id || !shiftHas(s, c, role, way)) return { act: null, why: "今天不行" };
    want = "duty";
  }
  if (want && sp.actions.indexOf(want) < 0) return { act: null, why: "这儿没有这件事" };
  for (var i = 0; i < sp.actions.length; i++) {
    if (want && sp.actions[i] !== want) continue;
    var act = worldFindAction(c, sp.actions[i]);
    // 菜单上后添的事只在点到时做：不点的（旧安装包、影子、机器人）还是原来那几件，头一件不在钟点上照旧回「现在不是时候」
    if (!want && act.menu) continue;
    if (act.duty) {
      var d = worldDutyOpen(s, c, role);
      if (d && d.spot === sp.id) return { act: act, why: "" };
      continue;
    }
    var rq = act.requires || {};
    if (rq.minAge !== undefined && age < rq.minAge) { why = "还太小了"; continue; }
    if (rq.maxAge !== undefined && age > rq.maxAge) { why = "已经过了那个年纪"; continue; }
    // 带孩子的事：孩子在这个岁数段才做得了（family.ts）
    if (act.kid || rq.kidAge) {
      var ka = kidAgeFor(s, role);
      if (ka === null) { why = "家里没有孩子"; continue; }
      if (rq.kidAge && ka < rq.kidAge[0]) { why = "孩子还太小"; continue; }
      if (rq.kidAge && ka > rq.kidAge[1]) { why = "孩子大了，用不着了"; continue; }
    }
    // 关口上挣来的去处（少年宫、体校）、家里才有的（学琴、厂里的澡堂）：没有那个标记的人看不见它，轮到下一个行动。
    // 对门正在这儿做、而且这件事带得了人，就能跟着做（means.ts）
    if ((!lifeHasAll(p.flags, rq.flags) || !lifeHasNone(p.flags, rq.notFlags)) && !meansGuestOk(s, c, role, sp, act)) { if (want) why = "这件事轮不到你"; continue; }
    // 家里的东西（home.ts）：看点位那一户有没有。去对门家就用对门家的；自己攒钱买的只在自己家、家里还没有的时候
    if (rq.home) {
      var hh = homeHolder(s, c, sp, role);
      var miss = false;
      for (var hi = 0; hi < rq.home.length; hi++) if (!homeHas(hh, rq.home[hi])) miss = true;
      if (miss) { why = hh === p ? "家里没有这样东西" : "TA 家没有这样东西"; continue; }
    }
    if (act.buys) { var nb = homeCantBuy(s, c, role, sp, act); if (nb) { why = nb; continue; } }
    // 本事（skill.ts）：学会了的、外头还没有教的、交不起学费的，轮到下一件
    if (act.learns) { var nl = skillCant(s, c, role, act); if (nl) { why = nl; continue; } }
    // 不在钟点上先轮到下一个：体校四点开练，四点以前操场照样能踢球。
    // 后面没有别的事可做，还是把它给出去：点位上有名字，点了回「现在不是时候」（worldCanAct），不会变成没反应
    if (rq.hours && !worldOverlaps(rq.hours, slot)) { if (!late) late = act; continue; }
    return { act: act, why: "" };
  }
  return { act: late, why: late ? "" : why };
}

/**
 * 现在的状态做事有多少效率：心情越好学得越快（心情 100 → 1.2，50 → 0.9，0 → 0.6），饿着、困着再打折。
 * 所以玩不是浪费时间：玩够了再念书，比闷着头念一天划算。
 */
function worldEfficiency(c: Content, p: Person): number {
  var e = Math.max(0.6 + (p.needs.mood / 100) * 0.6, habitVal(c, p, "steady")); // 坐得住（habit.ts）：心情再差也有个底
  if (p.needs.hunger < 30) e *= 0.6;
  if (p.needs.energy < 25) e *= Math.max(0.6, habitVal(c, p, "grit")); // 扛得住：累着也不怎么打折
  return Math.round(e * 100) / 100;
}

function worldCanAct(s: LifeState, c: Content, role: Role, spotId: string, anywhere?: boolean, want?: string): string | null {
  if (s.phase !== "life") return "人生还没开始";
  var w = s.world!;
  var a = w.actors[role];
  if (!s.persons![role].alive || a === null) return "你已经不在了";
  if (w.playing) return "这一段正在过";
  if (w.event && w.event.roles.indexOf(role) >= 0) return "先做完眼前的选择";
  if (!worldIdle(a)) return a.asleep ? "已经睡下了" : "这一段已经定了";
  if (w.ready[role]) return "这一段已经定了";
  var sp: Spot;
  try { sp = lifeAt(lifeMapIndex(c).spots, spotId); } catch (e) { return "没有这个地方"; }
  var dx = sp.at[0] - a.x, dy = sp.at[1] - a.y;
  if (!anywhere && dx * dx + dy * dy > SPOT_RADIUS * SPOT_RADIUS) return "走近一点";
  // 影子找事、跟着对门、睡觉都是直接到点位上的（anywhere）：那张图这个人去不了，就不能去（上学上班 worldSceneLock 自己放行）
  if (anywhere) {
    var lock = worldSceneLock(s, c, lifeAt(lifeMapIndex(c).scenes, sp.scene), role);
    if (lock) return lock;
    // 外地和河畔里之间隔着一趟车：影子、跟着对门过去的都过不去，得本人坐车
    if (worldSceneOf(c, sp).far !== worldFarAt(c, a)) return "隔着老远";
    // 出门在海边、乡下（trip）：只在这张图里找事做，不会被送到外地那一片去（outside.ts）
    var here = worldSceneAt(c, a.y);
    if (here && here.trip && here.id !== sp.scene) return "隔着老远";
  }
  var pick = worldPickAction(s, c, role, sp, want);
  if (!pick.act) return pick.why;
  var act = pick.act;
  var rq = act.requires || {};
  var p = s.persons![role];
  // 睡觉写着 owner：谁家屋里的床只给谁家的人睡；不分谁家的屋（出租屋、新家、招待所、姥姥家）谁都能睡
  var spOwner = lifeAt(lifeMapIndex(c).zones, sp.zone).owner;
  if (rq.owner && spOwner && spOwner !== role) return "这不是你的家";
  if (spOwner && !birthZoneOf(s, lifeAt(lifeMapIndex(c).zones, sp.zone))) return "这是别人家"; // 没人投到的那一户
  if (rq.hours && !worldOverlaps(rq.hours, w.slot)) return "现在不是时候";
  if (act.duty && w.slot < worldDutySlots(worldDuty(s, c, role)!)[0]) return "还没到点";
  if (act.id === "letter" && !postApart(s, c, role)) return s.persons![lifeOther(role)].alive ? "TA 就在跟前，用不着写信" : "信寄不到了";
  if (act.id === "pair_cook" && !s.persons![lifeOther(role)].alive) return "对门空了，凑不成一锅";
  if (act.id === "letter" && postWroteToday(s, role)) return "今天写过了";
  if (!act.quick && !act.duty && !act.sleep && worldTimeLeft(c, w, a) <= 0) return worldSpent(a, w.slot) > 0 ? "这一段的时间用完了" : "路上把这一段花掉了";
  // 楼顶影戏班不能拿剩下五分钟换一场戏，时间不够不扣也不记
  if (act.puppet && worldTimeLeft(c, w, a) + 1e-6 < act.minutes) return "不够演完这一回，下一段再来";
  var guestHere = meansNeedsHost(p, act);
  var broke = worldFeePaid(w, role, act.id) ? null : meansCantPay(s, role, act, guestHere); // 被带着做的看对门兜里（means.ts）；这一段付过进门钱的不再付
  if (broke) return broke;
  if (act.quick) {
    // 顺手的事不花时间，可也不能一直做：一段里同一件只做一回，吃饱了就不用了
    if (w.quick.indexOf(role + ":" + act.id) >= 0) return "「" + act.label + "」这一段刚做过，等下一段吧";
    if ((act.needs.hunger || 0) > 0 && p.needs.hunger >= 90) return "还不饿";
  }
  return null;
}

/**
 * 两个人这一段做同一件事（同一个点、同一个行动；日程还要走的是同一条路）。
 * 只看两边的计划，谁先定谁后定都一样，改了主意也跟着变。
 */
function worldSameThing(s: LifeState, c: Content, a: Actor | null, b: Actor | null): boolean {
  if (!a || !b || !a.action || a.action !== b.action || a.spot !== b.spot || a.asleep || b.asleep) return false;
  if (worldFindAction(c, a.action).duty) {
    var age = lifeAgeAt(s.turn);
    var tq = lifeTrack(c, s.persons!.qing, age), tm = lifeTrack(c, s.persons!.mei, age);
    return (tq.group || tq.id) === (tm.group || tm.id);
  }
  return true;
}

/**
 * 地方记得他们：哪件事、几岁那年一起做过，记在 LifeState.traces 里。墙上的身高、座椅背上的「正」字照它摆（client traces3d.gd）。
 * 一年一笔。记满了丢掉中间的：头几回和最近的都要留着
 */
var TRACE_MAX = 16;
function worldTrace(s: LifeState, actId: string, age: number) {
  var all = s.traces || (s.traces = {});
  var ages = (all[actId] || []).slice(); // 不原地 push（宿主对象）
  if (ages.length && ages[ages.length - 1] === age) return;
  ages.push(age);
  if (ages.length > TRACE_MAX) ages = ages.slice(0, TRACE_MAX / 2).concat(ages.slice(ages.length - TRACE_MAX / 2));
  all[actId] = ages;
}

/** 搭伴那一句：头一回说 map.yaml 里那句，往后挑这个岁数能说的里头说得最少的（content/together.yaml） */
function worldTogetherLine(s: LifeState, act: Action): string {
  var tg = act.together!, first = tg.text || "你们一起" + act.label + "。";
  if (!tg.more) return first;
  var age = lifeAgeAt(s.turn), said: { [text: string]: number } = {};
  for (var i = 0; i < s.log.length; i++) {
    var e = s.log[i];
    if (e.kind === "together" && e.act === act.id) said[e.text] = (said[e.text] || 0) + 1;
  }
  var best = first;
  for (var j = 0; j < tg.more.length; j++) {
    var l = tg.more[j];
    if (age < (l.from || 0) || age > (l.to || 999)) continue;
    if ((said[l.text] || 0) < (said[best] || 0)) best = l.text;
  }
  return best;
}

/** 搭伴的心情、亲近和那一句话：每种每天只给一次（成长的倍率每次都有）。给了返回日志 */
function worldTogetherBonus(s: LifeState, c: Content, act: Action, deferLog?: boolean): LogEntry | null {
  var w = s.world!;
  w.warm = true; // 今天走动过了：亲近不会淡（growth.ts）
  var key = "together:" + act.id;
  if (!act.together || w.done.indexOf(key) >= 0) return null;
  w.done.push(key);
  // 讨人喜欢的两个人凑一块儿更开心
  var charm = s.persons!.qing.stats.charm + s.persons!.mei.stats.charm - 10;
  var lift = Math.max(0.5, 1 + charm * c.rules.daily.charmTogether);
  var needs: SelfDelta = {};
  for (var nk in act.together.needs) (needs as any)[nk] = ((act.together.needs as any)[nk] as number) * (nk === "mood" ? lift : 1);
  // 有说有笑（habit.ts）：自己的心情多加一截；亲近是两个人的，按两人里高的那个算
  var warm = 0;
  for (var wi = 0; wi < ROLES.length; wi++) {
    var wp = s.persons![ROLES[wi]];
    var wv = habitVal(c, wp, "warm");
    warm = Math.max(warm, wv);
    var mine: SelfDelta = {};
    for (var mk in needs) (mine as any)[mk] = ((needs as any)[mk] as number) * (mk === "mood" ? 1 + wv : 1);
    lifeApplySelf(wp, mine);
  }
  var tb: any = {};
  var tk = act.quick ? 1 : c.rules.bond.slotTogether || 1;
  var cw = c.rules.bond.closeWeight ? c.rules.bond.closeWeight[lifeTimeAt(s.turn).stage] : 1; // 老了，凑一块儿的一段顶好几年
  for (var bk in act.together.bond) tb[bk] = bk === "close" || bk === "sync" ? (act.together.bond as any)[bk] * tk * (bk === "close" ? cw * (1 + warm) : 1) : (act.together.bond as any)[bk];
  lifeApplyBond(s, c, tb);
  var entry = lifeEntry(s, "together", worldTogetherLine(s, act));
  entry.act = act.id;
  worldTrace(s, act.id, entry.age);
  birthMeet(s, entry); // 头一回搭伴也算认识了（birth.ts）
  if (!deferLog) s.log.push(entry); // 演出要先写上共同回忆，再整条写进长卷（Nakama 宿主数组）
  return entry;
}

/** 吃饭：家里的饭桌，殷实人家吃得更开心 */
function worldMealMood(c: Content, p: Person) {
  var wealth = 1; // 这户人家在新内容里没了（见 save.ts）就按普通家境算
  for (var fi = 0; fi < c.families.length; fi++) if (c.families[fi].id === p.familyId) wealth = c.families[fi].wealth;
  lifeApplySelf(p, { mood: wealth * 3 + (lifeHasFlag(p, "tal_foodie") ? 6 : 0) });
}

/**
 * 在一个点位上做事。顺手的事当场就做完；正经事就是这一段的打算（日程从今天该去的那段一直占到下班），
 * 定了这一段就等对门，两个人都定了才过去（worldAdvance）。返回 [错误, 搭伴日志]
 */
/** 这一段这个人做这件事的进门钱已经付过了（被带着的那份也按做事的人记，钱是对门出的） */
function worldFeePaid(w: WorldState, role: Role, actId: string): boolean {
  return !!w.paid && w.paid.indexOf(role + ":" + actId) >= 0;
}

/** 付进门的钱：这一段同一件事只付一回（坐一下午茶社也只付一壶茶钱）。返回付了多少（正数） */
function worldPayFee(s: LifeState, c: Content, role: Role, act: Action, guest: boolean): number {
  var w = s.world!;
  if (act.money >= 0) return 0;
  var payer = guest ? lifeOther(role) : role;
  if (worldFeePaid(w, role, act.id)) return 0;
  s.persons![payer].money += act.money;
  if (!w.paid) w.paid = [];
  w.paid.push(role + ":" + act.id);
  return -act.money - habitThrift(c, s.persons![payer], -act.money); // 记账（habit.ts）：省回来的不算花了
}

/** 这件事今天做过没有（看今天的时间条） */
function worldDidToday(w: WorldState, role: Role, actId: string): boolean {
  var list = (w.segs && w.segs[role]) || [];
  for (var i = 0; i < list.length; i++) if (list[i].a === actId) return true;
  return false;
}

/** 两段时间 [f1, t1)、[f2, t2) 重叠了多少分钟 */
function worldOverlap(f1: number, t1: number, f2: number, t2: number): number {
  return Math.max(0, Math.min(t1, t2) - Math.max(f1, f2));
}

/** 搭伴的倍率：1.5，TA 这项比你高再多一点（带）。习惯（habit.ts）：自己爱问人、取长补短，TA 带得动人，都往上添 */
function worldBoost(c: Content, p: Person, other: Person, k: string): number {
  var lead = other.alive && k in p.stats ? lifeClamp((other.stats[k as StatKey] - p.stats[k as StatKey]) * LEAD_PER_POINT, 0, LEAD_MAX) : 0;
  return TOGETHER_BOOST + lead * (1 + habitVal(c, p, "lead")) + habitVal(c, p, "together") + (other.alive ? habitVal(c, other, "mentor") : 0);
}

/**
 * 对门这一段一件一件做过的、和 [f, t) 在同一个点做同一件事、时间对得上一半以上的那一回（还没跟人搭过伴的）。
 * 「一半」按两回里短的那一回算
 */
function worldPartnerRun(w: WorldState, role: Role, actId: string, spotId: string, f: number, t: number): Run | null {
  var runs = (w.runs && w.runs[lifeOther(role)]) || [];
  for (var i = 0; i < runs.length; i++) {
    var r = runs[i];
    if (r.tg || r.a !== actId || r.sp !== spotId) continue;
    var ov = worldOverlap(f, t, r.f, r.t);
    if (ov > 0 && ov * 2 >= Math.min(t - f, r.t - r.f)) return r;
  }
  return null;
}

/**
 * 对门后来赶上了：先做的那一回补上搭伴多出来的那一份（成长按现在的年纪和底子折算），记成一条 did 给他的客户端飘。
 * 返回补记出来的长卷（先做的那个人有一桩要和对门一块儿做的心愿，这一回才算上，wish.ts）
 */
function worldJoinLate(s: LifeState, c: Content, role: Role, run: Run): LogEntry[] {
  var p = s.persons![role];
  var other = s.persons![lifeOther(role)];
  var a = s.world!.actors[role];
  run.tg = true;
  var segs = s.world!.segs && s.world!.segs[role];
  if (segs) for (var si = 0; si < segs.length; si++) if (segs[si].a === run.a && segs[si].f <= run.f && segs[si].t >= run.t) segs[si].tg = true;
  var extra: SelfDelta = {};
  var b = 0;
  for (var k in run.raw) {
    var m = worldBoost(c, p, other, k);
    b = Math.max(b, m);
    (extra as any)[k] = ((run.raw as any)[k] as number) * (m - 1);
  }
  var before = worldStatsCopy(p);
  var ra = worldFindAction(c, run.a);
  lifeApplySelf(p, extra, growthCtx(s, c, "action", worldChosen(s, c, role, ra, s.world!.slot), worldTruant(s, c, role, ra, s.world!.slot)));
  // 带孩子的那一份也补上搭伴（长在这个人自己的孩子身上）
  var kd: Partial<Stats> | null = null;
  var kid = run.kr ? kidOf(s, role) : null;
  if (kid && run.kr) {
    var kx: Partial<Stats> = {};
    for (var kk in run.kr) { (kx as any)[kk] = ((run.kr as any)[kk] as number) * (TOGETHER_BOOST - 1); b = Math.max(b, TOGETHER_BOOST); }
    kd = kidGrow(s, c, kid, kx);
  }
  var act = worldFindAction(c, run.a);
  var wished = wishStep(s, c, role, act, true); // 一个人先到的那一回当时不算搭伴：这一段记过了的不会再记
  if (!a) return wished ? wished.logs : [];
  var did: Did = { n: ((a.did && a.did.n) || 0) + 1, a: run.a, l: act.label, f: run.f, t: run.t, s: worldStatsDiff(before, p), nd: {}, m: 0, tg: true, b: Math.round(b * 100) / 100, j: true };
  if (kd) did.k = kd;
  if (wished && wished.tie) did.tie = wished.tie;
  if (wished && wished.tp) did.tp = wished.tp;
  a.did = did;
  return wished ? wished.logs : [];
}

function worldStatsCopy(p: Person): Stats {
  return { body: p.stats.body, mind: p.stats.mind, charm: p.stats.charm, luck: p.stats.luck };
}

function worldStatsDiff(before: Stats, p: Person): Partial<Stats> {
  var out: Partial<Stats> = {};
  for (var i = 0; i < STAT_KEYS.length; i++) {
    var k = STAT_KEYS[i];
    var d = Math.round((p.stats[k] - before[k]) * 1000) / 1000;
    if (d !== 0) out[k] = d;
  }
  return out;
}

function worldNeedsDiff(before: Needs, p: Person): Partial<Needs> {
  var out: Partial<Needs> = {};
  var keys: (keyof Needs)[] = ["hunger", "energy", "mood", "clean"];
  for (var i = 0; i < keys.length; i++) {
    var d = Math.round(p.needs[keys[i]] - before[keys[i]]);
    if (d !== 0) out[keys[i]] = d;
  }
  return out;
}

/**
 * 一件一件做：在这个点位上做「一回」这件事（写作业就是一个半钟头）。当场结算：这个人自己的钟往前拨这么多分钟，
 * 属性、需求、钱当场变，这段时间里饿了困了也当场掉。这一段剩的时间不够一整回，就做剩下的那一截（按比例）。
 * 搭伴：对门这一段在同一个点做过同一件事、时间对得上（worldPartnerRun），或者正整段地做着它，这一回就是搭伴。
 */
function worldActOnce(s: LifeState, c: Content, role: Role, sp: Spot, act: Action): { error: string | null; together: LogEntry | null; logs?: LogEntry[] } {
  var w = s.world!;
  var a = w.actors[role]!;
  var p = s.persons![role];
  var other = s.persons![lifeOther(role)];
  var b = w.actors[lifeOther(role)];
  var f = worldClock(w, a);
  var left = worldTimeLeft(c, w, a);
  var use = Math.min(act.minutes, left);
  var times = act.minutes > 0 ? use / act.minutes : 1;
  var t = f + use;
  var guest = meansNeedsHost(p, act);
  var beforeStats = worldStatsCopy(p);
  var beforeNeeds: Needs = { hunger: p.needs.hunger, energy: p.needs.energy, mood: p.needs.mood, clean: p.needs.clean };
  var moneyBefore = p.money;
  var fee = worldPayFee(s, c, role, act, guest);

  // 搭伴：对门一件一件做过的那一回，或者对门正整段地做着它（那一段从他的 start 一直到段尾）
  var run = other.alive ? worldPartnerRun(w, role, act.id, sp.id, f, t) : null;
  var deferred = !run && other.alive && !!b && !b.asleep && b.action === act.id && b.spot === sp.id && b.from === w.slot
    && worldOverlap(f, t, b.start === undefined ? SLOTS[w.slot][0] : b.start, SLOTS[w.slot][1]) * 2 >= use;
  var together = !!run || deferred;

  var eff = worldEfficiency(c, p);
  // 习惯（habit.ts）：接着做的（这一段刚做过的又是它）、今天头一回做的、一早做的、歇着的日子做的，各有各的加成
  var mineRuns = (w.runs && w.runs[role]) || [];
  var again = mineRuns.length > 0 && mineRuns[mineRuns.length - 1].a === act.id;
  var hb = habitGrow(s, c, role, false, w.slot, times, again ? times : 0, worldDidToday(w, role, act.id) ? 0 : times);
  var fx = focusGrow(c, p, act); // 心思的劲头（focus.ts）：没定过心思是 1
  var raw: SelfDelta = {};
  var boosted: SelfDelta = {};
  var bmax = 0;
  for (var k in act.stats) {
    var v = ((act.stats as any)[k] as number) * eff * times * hb.x * fx;
    if (k === "mind" && lifeHasFlag(p, "tal_memory")) v *= MEMORY_BOOST; // 过目不忘：自己坐下来念的时候快一倍
    (raw as any)[k] = v;
    var m = together ? worldBoost(c, p, other, k) : 1;
    bmax = Math.max(bmax, m);
    (boosted as any)[k] = v * m;
  }
  var spilled = habitSpill(c, p, boosted); // 触类旁通
  if (spilled) hb.by.push(spilled);
  if (together) hb.by = hb.by.concat(habitPair(c, p, other));
  // 带孩子（family.ts）：孩子那份按同样的状态、遍数、搭伴倍率，长在自己的孩子身上
  var kraw: Partial<Stats> | null = null;
  var kgot: Partial<Stats> | null = null;
  var kid = act.kid ? kidOf(s, role) : null;
  if (kid && act.kid) {
    kraw = {};
    var kb: Partial<Stats> = {};
    for (var kk in act.kid) {
      var kv = ((act.kid as any)[kk] as number) * eff * times;
      (kraw as any)[kk] = kv;
      (kb as any)[kk] = kv * (together ? TOGETHER_BOOST : 1);
      if (together) bmax = Math.max(bmax, TOGETHER_BOOST);
    }
    kgot = kidGrow(s, c, kid, kb);
  }
  var nf = times * worldNeedsFactor(c, w.slot, act);
  var needs: SelfDelta = {};
  for (var nk in act.needs) (needs as any)[nk] = ((act.needs as any)[nk] as number) * nf;
  needs = habitNeeds(c, p, needs);
  lifeApplySelf(p, boosted, growthCtx(s, c, "action", worldChosen(s, c, role, act, w.slot), worldTruant(s, c, role, act, w.slot), !!act.learns && !skillHas(p, act.learns)));
  lifeApplySelf(p, needs);
  worldDecay(c, p, a, t, use); // 这一个半钟头里自己也饿了、困了
  p.money += Math.round(Math.max(0, act.money) * times * 10) / 10;
  if (act.id === "letter") postWrite(s, c, role); // 信第二天早上到对门（post.ts）
  var walked: { tie?: { f: string; l: string; k?: string }; tp?: [number, number, string]; log?: LogEntry } | null = circleWalk(c, p, act, times); // 攒门路（circle.ts）
  if (act.learns) walked = skillStep(s, c, role, act, times); // 上课（skill.ts）：学费、回数、考试，和门路共用 did 上那两个字段

  a.x = sp.at[0];
  a.y = sp.at[1];
  a.shadow = false;
  a.spent = worldSpent(a, w.slot) + use;
  a.spentSlot = w.slot;
  if (!w.runs) w.runs = {};
  if (!w.runs[role]) w.runs[role] = [];
  var runRec: Run = { a: act.id, sp: sp.id, f: f, t: t, raw: raw, tg: together };
  if (kraw) runRec.kr = kraw;
  w.runs[role]!.push(runRec);
  worldSeg(w, role, act, act.label, f, t, together);

  var entry: LogEntry | null = null;
  var joined: LogEntry[] = [];
  if (together) {
    if (run) joined = worldJoinLate(s, c, lifeOther(role), run);
    else b!.tgMin = (b!.tgMin || 0) + use;
    entry = worldTogetherBonus(s, c, act, !!act.puppet);
  }
  if (act.puppet) walked = puppetStep(s, c, role, act, entry);
  a.did = {
    n: ((a.did && a.did.n) || 0) + 1, a: act.id, l: act.label, f: f, t: t,
    s: worldStatsDiff(beforeStats, p), nd: worldNeedsDiff(beforeNeeds, p), m: Math.round((p.money - moneyBefore) * 10) / 10, tg: together,
  };
  if (together) a.did.b = Math.round(bmax * 100) / 100;
  if (hb.by.length) a.did.hb = hb.by; // 哪几个习惯帮上了忙：客户端跟着这一下亮出来
  if (times < 1) a.did.part = Math.round(times * 100) / 100;
  if (kgot) a.did.k = kgot;
  if (walked && walked.tie) a.did.tie = walked.tie;
  if (walked && walked.tp) a.did.tp = walked.tp;
  // 心愿（wish.ts）：这件事算在哪桩心愿上就记一回。飘字和门路、本事共用 did 上那两个字段，那两样有的时候让它们先
  var wished = wishStep(s, c, role, act, together);
  if (wished && wished.tie && !a.did.tie) a.did.tie = wished.tie;
  if (wished && wished.tp && !a.did.tp) a.did.tp = wished.tp;
  if (fee > 0 && guest) a.did.m = 0; // 被带的那份钱记在对门头上
  if (worldTimeLeft(c, w, a) < READY_LEFT) w.ready[role] = true; // 这一段的时间用完了：定了
  var logs: LogEntry[] = (walked && walked.log ? [walked.log] : []).concat(wished ? wished.logs : [], joined, pursuitCount(s, c, role, act, times)); // 本事到手、心愿了了的那几条长卷
  if (logs.length) return { error: null, together: entry, logs: logs };
  return { error: null, together: entry };
}

/**
 * 在点位上做事。once：一件一件做，做一回当场结算（worldActOnce）；不带 once 是「做到点」，把这一段剩下的时间整段押上，段末结算。
 * 机器人、影子、旧安装包都走「做到点」。
 */
function worldAct(s: LifeState, c: Content, role: Role, spotId: string, once?: boolean, want?: string): { error: string | null; together: LogEntry | null; logs?: LogEntry[] } {
  var err = worldCanAct(s, c, role, spotId, false, want);
  if (err) return { error: err, together: null };
  var w = s.world!;
  var a = w.actors[role]!;
  var p = s.persons![role];
  var sp = lifeAt(lifeMapIndex(c).spots, spotId);
  var act = worldPickAction(s, c, role, sp, want).act!;
  // 排戏这几道工序做完即换菜单（甚至会换对门那一份），不能把一整段预约在同一道工序上
  if (act.puppet && !once) return { error: "戏得一场一场演", together: null };
  outsideSeen(s, worldSceneOf(c, sp), role); // 在那张图上做过事就算来过（影子直接到点位上，不走出口）
  a.x = sp.at[0];
  a.y = sp.at[1];
  a.shadow = false;
  if (once && !act.quick && !act.duty && !act.sleep) return worldActOnce(s, c, role, sp, act);
  if (act.quick) {
    lifeApplySelf(p, act.needs);
    p.money += act.money;
    habitThrift(c, p, -act.money);
    if (act.id === "eat") worldMealMood(c, p);
    w.quick.push(role + ":" + act.id);
    if (act.buys) { var bought = homeBuy(s, c, role, act); return { error: null, together: null, logs: bought ? [bought] : [] }; } // 攒钱买回来的（home.ts）
    // 顺手的事也能搭伴：这一段里对门在同一个点也做过这件事（两扇门同时开了）
    var partner = lifeOther(role);
    var pa = w.actors[partner];
    var near = !!pa && Math.abs(pa.x - sp.at[0]) + Math.abs(pa.y - sp.at[1]) < SPOT_RADIUS * 2;
    var mates = w.quick.indexOf(partner + ":" + act.id) >= 0 && near;
    return { error: null, together: mates ? worldTogetherBonus(s, c, act) : null };
  }
  var tgEntry: LogEntry | null = null;
  var joinLogs: LogEntry[] = [];
  a.action = act.id;
  a.spot = sp.id;
  a.from = w.slot;
  a.eff = worldEfficiency(c, p);
  if (act.sleep) {
    a.asleep = true;
    a.until = null;
    a.bed = worldClock(w, a); // 几点睡下的：早睡的人第二天缓得过来（sim.ts → lifeEndDay）
  } else if (act.duty) {
    shiftSet(w, role, shiftOfWant(want));
    a.until = SLOTS[worldDutySlots(worldDuty(s, c, role)!)[1]][1];
    w.dutyDone[role] = true;
  } else {
    // 一段做一件事，就是这件事做了几遍。use：一段里真花在这件事上的那一份（路上、吃饭、发呆占掉的不算）
    a.until = SLOTS[w.slot][1];
    a.start = worldClock(w, a);
    a.scale = Math.round((worldTimeLeft(c, w, a) / act.minutes) * 100) / 100;
    a.guest = meansNeedsHost(p, act) || undefined; // 对门带着做的（means.ts）
    a.fee = worldPayFee(s, c, role, act, !!a.guest) || undefined; // 花的钱是进门的钱，坐一下午也只付一回；被带的那份对门出
    // 对门这一段一件一件做过同一件事（在这个人整段的时间里）：那几回补上搭伴，这一段按陪了多少分钟给倍率
    var pr = s.persons![lifeOther(role)].alive && w.runs ? w.runs[lifeOther(role)] || [] : [];
    for (var ri = 0; ri < pr.length; ri++) {
      var rr = pr[ri];
      if (rr.tg || rr.a !== act.id || rr.sp !== sp.id) continue;
      var ov = worldOverlap(a.start, a.until, rr.f, rr.t);
      if (ov * 2 < rr.t - rr.f) continue;
      joinLogs = joinLogs.concat(worldJoinLate(s, c, lifeOther(role), rr));
      a.tgMin = (a.tgMin || 0) + (rr.t - rr.f);
      // 搭上了的那一笔要发出去（原来丢了：一个人过时电脑先做、你整段押上，「同框」提示、车铃、搭伴计数都收不到）
      tgEntry = worldTogetherBonus(s, c, act) || tgEntry;
    }
  }
  // 搭伴：先定后定都算，两个人这一段做的是同一件事
  var b = w.actors[lifeOther(role)];
  var same = worldSameThing(s, c, a, b);
  a.together = same;
  if (b && b.from === w.slot) b.together = same;
  if (joinLogs.length) return { error: null, together: tgEntry, logs: joinLogs }; // 对门先做的那一回这才算上的心愿（wish.ts）
  return { error: null, together: tgEntry };
}

/** 这一段先歇着：不做正经事，等这一段过去 */
function worldPass(s: LifeState, c: Content, role: Role): string | null {
  if (s.phase !== "life" || !s.world) return "人生还没开始";
  var w = s.world;
  var a = w.actors[role];
  if (!a || !s.persons![role].alive) return "你已经不在了";
  if (w.playing) return "这一段正在过";
  if (w.event && w.event.roles.indexOf(role) >= 0) return "先做完眼前的选择";
  if (worldReady(s, role)) return "这一段已经定了";
  w.ready[role] = true;
  return null;
}

/** 改主意：这一段还没过，定下的打算（连睡觉、去上学）可以撤回来。前几段就开始了的日程撤不了 */
function worldCancel(s: LifeState, c: Content, role: Role): string | null {
  if (s.phase !== "life" || !s.world) return "人生还没开始";
  var w = s.world;
  var a = w.actors[role];
  if (!a || !s.persons![role].alive) return "你已经不在了";
  if (w.playing) return "这一段正在过";
  if (w.event && w.event.roles.indexOf(role) >= 0) return "先做完眼前的选择";
  if (w.ready[role]) {
    if (!a.action && worldSpent(a, w.slot) > 0 && worldTimeLeft(c, w, a) < READY_LEFT) return "这一段的时间用完了";
    delete w.ready[role];
    return null;
  }
  if (!a.action) return "这一段还没定";
  if (a.from !== undefined && a.from < w.slot) return "已经在" + worldFindAction(c, a.action).label + "了";
  var act = worldFindAction(c, a.action);
  if (act.duty) { w.dutyDone[role] = false; shiftSet(w, role, null); }
  if (!act.duty && !act.sleep && a.fee) { // 进门的钱退回来（被带的退给对门）
    var payer = a.guest ? lifeOther(role) : role;
    s.persons![payer].money += a.fee;
    if (w.paid) w.paid = w.paid.filter(function (k) { return k !== role + ":" + act.id; });
  }
  worldClearAction(a);
  meansHostLeft(s, c, role); // 带人的改了主意，跟着来的那个也撤回来
  var b = w.actors[lifeOther(role)];
  if (b && b.from === w.slot) b.together = false;
  return null;
}

function worldClearAction(a: Actor) {
  a.action = null;
  a.spot = null;
  a.until = null;
  a.asleep = false;
  delete a.from;
  delete a.eff;
  delete a.together;
  delete a.scale;
  delete a.guest;
  delete a.start;
  delete a.tgMin;
  delete a.fee;
}

/**
 * 这一段押上的那件事到点了，结算。返回这一下记进长卷、要当场发出去的那几条（本事到手、心愿了了），没有就是空的：
 * 「做到 18:30」那个按钮走的是这条路，学到手那一下也得有飘印、有那一行字（评审 #115）
 */
function worldFinish(s: LifeState, c: Content, role: Role): LogEntry[] {
  var a = s.world!.actors[role]!;
  var act = worldFindAction(c, a.action!);
  var p = s.persons![role];
  var other = s.persons![lifeOther(role)];
  // 日程的结果写在路上（tracks.yaml），别的行动写在行动自己身上，按这一段里做了几遍放大
  var duty = act.duty ? worldDuty(s, c, role) || lifeTrack(c, p, lifeAgeAt(s.turn)).duty : null; // 歇着的日子是 restDuty
  var times = duty || act.duty ? 1 : a.scale === undefined ? 1 : a.scale;
  var gains: Partial<Stats> = duty ? duty.stats : act.duty ? {} : act.stats;
  var needs: Partial<Needs> = duty ? duty.needs : act.duty ? {} : act.needs;
  var money = duty ? worldWage(c, p, duty, lifeAgeAt(s.turn)) : act.duty ? 0 : Math.max(0, act.money) * times;
  var eff = a.eff === undefined ? 1 : a.eff;
  // 习惯（habit.ts）：整段押上的，头一遍算今天头一回，后头几遍算接着做
  var hslot = a.from !== undefined && a.from >= 0 ? a.from : s.world!.slot;
  var hb = habitGrow(s, c, role, act.duty, hslot, times, Math.max(0, times - 1), worldDidToday(s.world!, role, act.id) ? 0 : Math.min(1, times));
  var fx = focusGrow(c, p, act); // 心思的劲头（focus.ts）：没定过心思是 1
  var stats: SelfDelta = {};
  for (var k in gains) {
    var v = ((gains as any)[k] as number) * eff * times * hb.x * fx;
    if (a.together) {
      v *= worldBoost(c, p, other, k);
    } else if (a.tgMin && !act.duty && a.start !== undefined && a.until !== null) {
      // 对门只是一件一件地陪了一阵：陪了几成时间，搭伴的倍率就给几成
      var share = lifeClamp(a.tgMin / Math.max(1, a.until - a.start), 0, 1);
      v *= 1 + (worldBoost(c, p, other, k) - 1) * share;
    }
    if (k === "mind" && !act.duty && lifeHasFlag(p, "tal_memory")) v *= MEMORY_BOOST; // 过目不忘：自己坐下来念的时候快一倍
    (stats as any)[k] = v;
  }
  // 饱腹、精力、心情、清洁不按遍数整倍放大：一段四个钟头的跳皮筋不是八回跳皮筋那么累。
  // 只乘 1 + (遍数 − 1) × needsUse（rules.yaml），不然小孩上午做一件事精力就见底，下午只能睡，一天五段过成三段
  // （= 每一回按 worldNeedsFactor 算：整段做满的时候和 1 + (遍数 − 1) × needsUse 一样，和一件一件做同样的时间累得一样多）
  var ntimes = duty || act.duty ? times : a.from !== undefined && a.from >= 0 ? times * worldNeedsFactor(c, a.from, act) : times <= 1 ? times : 1 + (times - 1) * worldNeedsUse(c);
  var scaled: SelfDelta = {};
  for (var nk in needs) (scaled as any)[nk] = ((needs as any)[nk] as number) * ntimes;
  scaled = habitNeeds(c, p, scaled);
  habitSpill(c, p, stats); // 触类旁通（habit.ts）：上学长的心智也算
  // 状态、搭伴、天赋先乘好，再交给成长规则按年纪和底子折算（growth.ts → growthApply）
  var after = duty ? worldDutyAfter(s, c, role, duty) : null;
  if (after) {
    // 放了学那一截按自己的时间算（乘 chosenWeight），上学那一份照旧
    var sBase: SelfDelta = {}, sAfter: SelfDelta = {};
    for (var sk in stats) {
      var g0 = (gains as any)[sk] as number;
      var fr = g0 > 0 && (after as any)[sk] ? Math.min(1, ((after as any)[sk] as number) / g0) : 0;
      (sBase as any)[sk] = ((stats as any)[sk] as number) * (1 - fr);
      (sAfter as any)[sk] = ((stats as any)[sk] as number) * fr;
    }
    lifeApplySelf(p, sBase, growthCtx(s, c, "action", false));
    lifeApplySelf(p, sAfter, growthCtx(s, c, "action", true));
  } else {
    lifeApplySelf(p, stats, growthCtx(s, c, "action", !duty && worldChosen(s, c, role, act, hslot), !duty && worldTruant(s, c, role, act, hslot), !duty && !!act.learns && !skillHas(p, act.learns)));
  }
  lifeApplySelf(p, scaled);
  // 带孩子（family.ts）：孩子那份按同样的状态、遍数、搭伴倍率长。两口子一起带同一个孩子，两份都长在这一个身上
  var kid = act.kid && !act.duty ? kidOf(s, role) : null;
  if (kid && act.kid) {
    var kg: Partial<Stats> = {};
    for (var kk in act.kid) {
      var kv = ((act.kid as any)[kk] as number) * eff * times;
      if (a.together) kv *= TOGETHER_BOOST;
      else if (a.tgMin && a.start !== undefined && a.until !== null) kv *= 1 + (TOGETHER_BOOST - 1) * lifeClamp(a.tgMin / Math.max(1, a.until - a.start), 0, 1);
      (kg as any)[kk] = kv;
    }
    kidGrow(s, c, kid, kg);
  }
  if (act.id === "eat") worldMealMood(c, p); // 老存档里还在吃的那一顿
  if (act.id === "letter") postWrite(s, c, role); // 信第二天早上到对门（post.ts）
  if (!duty && !act.duty) circleWalk(c, p, act, times); // 攒门路（circle.ts）：整段做的按遍数记
  // 上课（skill.ts）：整段上的按遍数记。到手了、没考过，都挂到 did 上（头上飘印、飘「路考没过」），到手那条长卷交给这一跳发出去
  var learned = !duty && !act.duty && act.learns ? skillStep(s, c, role, act, times) : null;
  var learnTo = a.until !== null && a.until !== undefined ? a.until : s.world!.minute;
  var learnFrom = a.start !== undefined ? a.start : a.from !== undefined && a.from >= 0 ? SLOTS[a.from][0] : learnTo;
  p.money += Math.round(money * 10) / 10;
  if (a.until !== null && a.from !== undefined && a.from >= 0) {
    var segFrom = a.start !== undefined ? a.start : SLOTS[a.from][0];
    worldSeg(s.world!, role, act, duty ? duty.label : act.label, segFrom, Math.min(a.until, s.world!.minute), !!a.together || (a.tgMin || 0) * 2 >= a.until - segFrom);
  }
  // 心愿（wish.ts）：整段押上的这一段记一回。搭伴的口径和上面记时间条的一样
  var wishTg = !!a.together || (a.until !== null && a.until !== undefined && (a.tgMin || 0) * 2 >= a.until - learnFrom && (a.tgMin || 0) > 0);
  var wished = !duty && !act.duty ? wishStep(s, c, role, act, wishTg) : null;
  if (duty) shiftTally(s, c, role);
  worldClearAction(a);
  var tie = (learned && learned.tie) || (wished && wished.tie) || null;
  var tp = (learned && learned.tp) || (wished && wished.tp) || null;
  if (tie || tp) {
    // 整条赋值（局面里的对象不就地加键，[[goja 宿主对象]] 的规矩）
    var dd: Did = { n: ((a.did && a.did.n) || 0) + 1, a: act.id, l: act.label, f: learnFrom, t: Math.min(learnTo, s.world!.minute), s: {}, nd: {}, m: 0, tg: false };
    if (tie) dd.tie = tie;
    if (tp) dd.tp = tp;
    a.did = dd;
  }
  return (learned && learned.log ? [learned.log] : []).concat(wished ? wished.logs : [], duty ? [] : pursuitCount(s, c, role, act, times));
}

/** 一段里做了好几遍的事，需求按几遍算（rules.yaml → daily.needsUse；没写是老内容，按 1 整倍算） */
function worldNeedsUse(c: Content): number {
  var u = c.rules.daily.needsUse;
  return typeof u === "number" ? u : 1;
}

// ---------- 影子：离线时按需求和习惯自己过日子 ----------

/** 影子去一个点位做事（它不用走路）。做不了返回 false */
function worldShadowGo(s: LifeState, c: Content, role: Role, spot: Spot | null, want?: string): boolean {
  if (!spot || worldCanAct(s, c, role, spot.id, true, want)) return false;
  var pk = worldPickAction(s, c, role, spot, want).act;
  if (pk && pk.puppet) return false; // 不替人挑戏班的路
  if (pk && meansNeedsHost(s.persons![role], pk)) return false; // 影子不被对门带着花钱（means.ts）
  var a = s.world!.actors[role]!;
  a.x = spot.at[0];
  a.y = spot.at[1];
  if (worldAct(s, c, role, spot.id, undefined, want).error) return false;
  a.shadow = true;
  return true;
}

/** 现在能去的点位里，第一个行动符合条件的 */
function worldShadowFind(s: LifeState, c: Content, role: Role, want: (act: Action, sp: Spot) => boolean): Spot | null {
  var found: Spot[] = [];
  for (var i = 0; i < c.map.spots.length; i++) {
    var sp = c.map.spots[i];
    var z = lifeAt(lifeMapIndex(c).zones, sp.zone);
    if (birthZoneShut(s, z, role)) continue; // 影子不上别人家
    var pick = worldPickAction(s, c, role, sp);
    if (pick.act && want(pick.act, sp) && !worldCanAct(s, c, role, sp.id, true)) found.push(sp);
  }
  return found.length ? found[Math.floor(lifeRand(s) * found.length)] : null;
}

/** 下一个关口最缺的那项属性（没有关口了返回 null） */
function worldShadowNeed(s: LifeState, c: Content, role: Role): string | null {
  var own = focusOf(c, s.persons![role]);
  if (own && own.kind === "stat") return own.stat!; // 定了心思的人，不在的时候影子也照着它过（focus.ts）
  var goal = lifeGoal(s, c, role);
  if (!goal) return null;
  var ev = lifeFindEvent(c, goal.id);
  var p = s.persons![role];
  // 盯着还没够着的线里差得最少的那条（差几成，和纸带 goal_panel.target_line 一个算法）；都够着了就盯最高的那条
  var target: EventOption | null = null, tGap = Infinity;
  for (var i = 0; i < ev.options.length; i++) {
    var o = ev.options[i];
    if (!o.min) continue;
    var line = lifeOptionMin(o, p);
    var gap = (line - lifeScore(p, lifeOptionWeights(ev, o), s.bond)) / Math.max(line, 1e-9);
    if (!target) { target = o; tGap = gap; continue; }
    if (gap > 0 && (tGap <= 0 || gap < tGap)) { target = o; tGap = gap; }
    else if (gap <= 0 && tGap <= 0 && line > lifeOptionMin(target, p)) { target = o; tGap = gap; }
  }
  if (!target) return null;
  var w = lifeOptionWeights(ev, target) as { [k: string]: number };
  var best: string | null = null;
  // 孩子的关口是最近要冲的那道：去做带孩子的事（返回 kid_mind 这样的键）
  var keys: string[] = goal.kid ? ["kid_body", "kid_mind", "kid_charm"] : STAT_KEYS;
  // 顶到 10 的那项不练（11-28 关口冲刺调数）：原来只看权重，心智顶到 10 的人冲「心七魅三」那条线天天去念书，一分不挪。
  // 跳过顶满的，剩下的照旧挑权重最重的；全顶满了（线也就够着了）照旧。孩子的关口看的是孩子，不跳
  for (var pass = 0; pass < 2 && !best; pass++) {
    for (var k = 0; k < keys.length; k++) {
      var key = keys[k];
      if (key === "luck" || !w[key]) continue;
      if (pass === 0 && !goal.kid && p.stats[key as StatKey] >= 10) continue;
      if (!best || w[key] > w[best]) best = key;
    }
  }
  return best;
}

/** 影子替不在的人过这一段：先把顺手的事做了（饿了吃、脏了洗），再定一件正经事；实在没有就歇着 */
function worldShadowAct(s: LifeState, c: Content, role: Role) {
  for (var i = 0; i < 4 && !worldReady(s, role); i++) worldShadowStep(s, c, role);
  if (!worldReady(s, role)) s.world!.ready[role] = true;
  s.world!.actors[role]!.shadow = true;
}

function worldShadowStep(s: LifeState, c: Content, role: Role) {
  var w = s.world!;
  var p = s.persons![role];
  var by = function (id: string) { return function (act: Action) { return act.id === id; }; };
  // 1. 过日子：饿了吃，脏了洗（顺手的事，做完还接着定这一段），困了睡，该上学上班就去
  if (p.needs.hunger < 45) {
    var out = w.slot <= 1 && p.money >= 2 && lifeRand(s) < 0.3;
    if (worldShadowGo(s, c, role, worldShadowFind(s, c, role, by(out ? "eat_out" : "eat")))) return;
    if (out && worldShadowGo(s, c, role, worldShadowFind(s, c, role, by("eat")))) return;
  }
  // 主线今天（晚上的那几件也去：睡觉往后挪）这一段在哪张图上等着：去那儿找件事做（到了那儿，worldFate 会让它发生）
  var stId = w.fate[role] && storyFindEvent(c, w.fate[role]!) ? w.fate[role] : w.fate.mirror && storyFindEvent(c, w.fate.mirror) ? w.fate.mirror : null;
  var stEv = stId && w.done.indexOf(stId) < 0 ? storyFindEvent(c, stId) : null;
  var dutyNow = worldDutyOpen(s, c, role);
  if (stEv && storyNow(stEv, w.slot) && !(dutyNow && w.slot === worldDutySlots(dutyNow)[0])) { // 上学上班不逃
    var stScene = stEv.scene;
    if (worldShadowGo(s, c, role, worldShadowFind(s, c, role, function (act, sp) { return sp.scene === stScene && !act.duty && !act.sleep && act.money >= 0; }))) return;
  }
  // 主线今天晚些时候还有一件（楼顶那一晚、过年那一夜）：困了也先撑着，别在那之前睡下
  var later = !!stEv && storySlotIndex(stEv) > w.slot && p.needs.energy >= 8;
  if ((p.needs.energy < 25 && !later) || w.slot >= SLOTS.length - 1) {
    // 先回自己今天醒来的那张床（外地的回出租屋）；去不了（人在另一片）再找这一片里别的床
    if (worldShadowGo(s, c, role, worldHomeBed(s, c, role))) return;
    if (worldShadowGo(s, c, role, worldShadowFind(s, c, role, by("sleep")))) return;
  }
  var duty = worldDutyOpen(s, c, role);
  if (duty && w.slot === worldDutySlots(duty)[0]) {
    if (worldShadowGo(s, c, role, lifeAt(lifeMapIndex(c).spots, duty.spot))) return;
  }
  // 2. TA 这一段定了一件我也能做的事：过去搭伴
  var partner = w.actors[lifeOther(role)];
  // TA 一件一件做的：跟着这一段里 TA 花时间最多的那一件
  var pRuns = (w.runs && w.runs[lifeOther(role)]) || [];
  var pAct = partner ? partner.action : null, pSpot = partner ? partner.spot : null;
  if (partner && !pAct && pRuns.length > 0) {
    var most: { [k: string]: number } = {};
    var best = "";
    for (var pr = 0; pr < pRuns.length; pr++) {
      var key = pRuns[pr].a + "@" + pRuns[pr].sp;
      most[key] = (most[key] || 0) + pRuns[pr].t - pRuns[pr].f;
      if (!best || most[key] > most[best]) best = key;
    }
    pAct = best.split("@")[0];
    pSpot = best.split("@")[1];
  }
  if (partner && pAct && pSpot && !partner.asleep && lifeRand(s) < SHADOW_FOLLOW) {
    var there = lifeAt(lifeMapIndex(c).spots, pSpot);
    // TA 点的是菜单上的哪件就跟哪件
    var pWant = there.actions.indexOf(pAct) >= 0 ? pAct : undefined;
    var mine = worldPickAction(s, c, role, there, pWant).act;
    // 没报过名、要交学费的课不跟：影子不替不在的人花这笔钱（skill.ts，评审 #115）。报了名的、不要钱的照跟
    if (mine && mine.id === pAct && !mine.duty && !skillFeeDue(c, p, mine) && worldShadowGo(s, c, role, there, pWant)) return;
  }
  // 3. 心情差就去玩；不然朝下一个关口使劲；没有关口了就随便转转
  var need = p.needs.mood < 40 ? null : worldShadowNeed(s, c, role);
  if (need && lifeRand(s) < SHADOW_STRIVE) {
    var k = need;
    var kk = k.indexOf("kid_") === 0 ? k.slice(4) : null;
    if (worldShadowGo(s, c, role, worldShadowFind(s, c, role, function (act) { return !act.duty && !act.quick && act.money === 0 && (kk ? !!act.kid && ((act.kid as any)[kk] || 0) > 0 : ((act.stats as any)[k] || 0) > 0); }))) return;
  }
  if (worldShadowGo(s, c, role, worldShadowFind(s, c, role, function (act) { return !act.duty && !act.sleep && !act.quick && act.money >= 0 && (act.needs.mood || 0) >= 8; }))) return;
  // 4. 实在没事做：这一段歇着
  w.ready[role] = true;
}

/** 本人回来了：影子替他定的这一段（还没开始过的）撤回来，让他自己定。睡着了、日程上了一半的不动 */
function worldReclaim(s: LifeState, role: Role): boolean {
  if (s.phase !== "life" || !s.world) return false;
  var w = s.world;
  var a = w.actors[role];
  w.wait = 0; // 本人回来了（影子接没接过手都一样）：重新开始等他，不接着掉线前的钟算
  if (!a || !a.shadow) return false;
  a.shadow = false;
  if (w.playing) return false;
  if (w.ready[role] && !a.action) {
    delete w.ready[role];
    return true;
  }
  if (!a.action || a.asleep || a.action === "duty" || a.from !== w.slot) return false;
  worldClearAction(a);
  var b = w.actors[lifeOther(role)];
  if (b && b.from === w.slot) b.together = false;
  return true;
}

// ---------- 需求随时间变化 ----------

function worldDecay(c: Content, p: Person, a: Actor, minute: number, dm: number) {
  var h = dm / 60;
  var hungerRate = (a.asleep ? 2 : 5) * (lifeHasFlag(p, "tal_foodie") ? 1.4 : 1);
  var energyRate = a.asleep ? -12 : 4;
  if (!a.asleep && lifeHasFlag(p, "tal_owl")) energyRate = minute >= 1200 ? 2 : minute < 480 ? 6 : 4;
  // 体魄好的人醒着不那么容易累
  if (!a.asleep) energyRate *= Math.max(0.5, 1 - (p.stats.body - 5) * c.rules.daily.bodyEnergy);
  // 清洁 11-11 砍了：顺手的事、不占时间，押时间的时候不构成取舍（存档里的 needs.clean 留着，不再变）
  var d: SelfDelta = { hunger: -hungerRate * h, energy: -energyRate * h };
  var moodDrop = 0;
  if (p.needs.hunger < 20) moodDrop += 3;
  if (p.needs.energy < 15) moodDrop += 3;
  if (moodDrop > 0) d.mood = -moodDrop * h;
  lifeApplySelf(p, d);
}

// ---------- 推进 ----------

interface WorldTick {
  entries: LogEntry[];
  started: PendingEvent | null;
  dayEnded: boolean;
}

function worldInZone(c: Content, a: Actor | null, zone: string | null): boolean {
  return a !== null && (zone === null || worldZoneAt(c, a.x, a.y) === zone);
}

/** 今天有关口，而且还没过 */
function worldMilestoneDue(s: LifeState): boolean {
  var w = s.world!;
  return !!w.fate.milestone && w.done.indexOf(w.fate.milestone) < 0;
}

/**
 * 过今天的关口。轮得到的人放下手里的事（睡着的叫醒）一起面对：
 * 两人都只剩一条路可走时不弹窗，直接记进长卷（out.entries）；否则开始事件（out.started）。
 * 返回 false：今天的关口没有人轮得到，记成过了，这一跳照常往下走。
 */
function worldMilestone(s: LifeState, c: Content, out: WorldTick): boolean {
  var w = s.world!;
  var ms = lifeFindEvent(c, w.fate.milestone!);
  var due = worldAliveRoles(s).filter(function (r) { return lifeMilestoneForRole(s, ms, r) && !lifeSeenIds(s, r)[ms.id]; });
  lifeKidBind(s); // 孩子的关口按 kid_* 算分
  if (due.length === 0) {
    w.done.push(ms.id);
    return false;
  }
  var pe: PendingEvent = { eventId: ms.id, kind: "milestone", roles: due, choices: {}, shadow: [], swing: {}, steady: {} };
  var forced = true;
  for (var i = 0; i < due.length; i++) {
    var r = due[i];
    var a = w.actors[r]!;
    if (a.action || a.asleep) {
      // 前几段就在做的事（日程）照常结算到这儿；这一段才定的撤回来，进门的钱退回去
      if (a.action && a.from !== undefined && a.from < w.slot) worldFinish(s, c, r);
      else if (a.action) worldCancel(s, c, r);
      worldClearAction(a);
    }
    delete w.ready[r];
    var luck = s.persons![r].stats.luck;
    var swing = 0;
    if (ms.swing) {
      var hand = (lifeRand(s) - 0.5) * SWING_RANGE;
      if (hand < 0) hand *= 1 - habitVal(c, s.persons![r], "calm"); // 临场不慌（habit.ts）
      // 默契托底：知道对门在考场外头等着，手气差的那一半按默契折掉一些。手气好的时候不多给，属性也不动
      var steady = hand < 0 && lifePairBond(s, r) ? Math.round(-hand * growthSteadyShare(c, s.bond.sync) * 100) / 100 : 0;
      if (steady > 0) pe.steady![r] = steady;
      swing = Math.round((hand + steady + (luck - 5) * SWING_LUCK) * 100) / 100;
    }
    pe.swing![r] = swing;
  }
  // 两个人的发挥都定了再数路：差几分、对门拉得动的那条也算一条能走的路（pull.ts）
  for (var oi = 0; oi < due.length; oi++) {
    var ro = due[oi];
    var open = ms.options.filter(function (o) { return pullOpen(s, c, ms, pe, ro, o); });
    // 一条都走不通（内容写漏了兜底的路）：走线最低的那条，不让这条人生卡在这里
    if (open.length === 0) pe.choices[ro] = lifeMilestoneFallback(ms).id;
    else if (open.length === 1) pe.choices[ro] = open[0].id;
    else forced = false;
  }
  if (forced) {
    out.entries.push(lifeResolveEvent(s, c, pe));
    w.done.push(ms.id);
  } else {
    // 只有一条路的人不用选，但要等另一个人选完一起揭晓
    w.event = pe;
    out.started = pe;
  }
  return true;
}

/** 两个人都定了：这一段开始在眼前过去。搭伴的那一句话、心情和亲近在这时候给（定了又改主意的不算） */
function worldStartPlay(s: LifeState, c: Content, out: WorldTick) {
  var w = s.world!;
  var q = w.actors.qing, m = w.actors.mei;
  if (q && m && s.persons!.qing.alive && s.persons!.mei.alive && q.together && m.together && worldSameThing(s, c, q, m) && q.from === w.slot) {
    var e = worldTogetherBonus(s, c, worldFindAction(c, q.action!));
    if (e) out.entries.push(e);
  }
  w.playing = true;
  w.wait = 0;
  // 两个人这一段一件一件做掉的那些已经过去了：钟从两个人里慢的那个的钟往后走（都做满了，这一段一下子就过去）
  var start = SLOTS[w.slot][1];
  var alive = worldAliveRoles(s);
  for (var i = 0; i < alive.length; i++) start = Math.min(start, SLOTS[w.slot][0] + worldSpent(w.actors[alive[i]]!, w.slot));
  w.minute = Math.max(w.minute, start);
}

/** 这一段在过：钟点往前走，需求跟着变，到点的事结算。走完这一段进下一段，晚上过完这一天就结束 */
function worldPlay(s: LifeState, c: Content, dtSec: number, out: WorldTick): WorldTick {
  var w = s.world!;
  var roles = worldAliveRoles(s);
  var end = SLOTS[w.slot][1];
  var dm = Math.min(Math.max(dtSec, 0) * PLAY_MIN_PER_SEC, end - w.minute);
  w.minute += dm;
  var from = w.minute - dm;
  for (var j = 0; j < roles.length; j++) {
    var a = w.actors[roles[j]]!;
    // 一件一件做掉的那几十分钟当场就掉过了（worldActOnce），这里只掉剩下的
    var ddm = worldOverlap(from, w.minute, SLOTS[w.slot][0] + worldSpent(a, w.slot), end);
    if (ddm > 0) worldDecay(c, s.persons![roles[j]], a, w.minute, ddm);
    if (a.action && a.until !== null && w.minute >= a.until - 1e-6) { var fin = worldFinish(s, c, roles[j]); for (var fi = 0; fi < fin.length; fi++) out.entries.push(fin[fi]); }
  }
  if (w.minute < end - 1e-6) return out;
  w.minute = end;
  w.playing = false;
  worldSlotReset(w);
  var allAsleep = roles.every(function (r) { return w.actors[r]!.asleep; });
  // 都睡下了、今天却还有躲不过的主线：先不收这一天，下一跳 worldStoryForce 把人叫起来
  if (allAsleep && w.slot < SLOTS.length - 1 && worldStoryPending(s, c)) allAsleep = false;
  if (w.slot >= SLOTS.length - 1 || allAsleep) {
    out.entries = out.entries.concat(lifeEndDay(s, c)); // 这一跳里刚到手的本事那一条排在收工前头
    out.dayEnded = true;
    return out;
  }
  w.slot += 1;
  treatHome(s, c); // 接出来的人，车送回去（treat.ts）
  return out;
}

/**
 * unhurried：一个人过的那个真人——没有另一个真人等着，在场的人慢慢想，等多久影子都不替他定（菜单上写着「日子停着等你」）。
 * 电脑那个座位照旧：万一它卡住了，等够了影子替它定
 */
function worldAdvance(s: LifeState, c: Content, dtSec: number, online: { [R in Role]: boolean }, unhurried?: Role | null): WorldTick {
  var out: WorldTick = { entries: [], started: null, dayEnded: false };
  if (s.phase !== "life") return out;
  var w = s.world!;
  if (w.event) {
    // 有人在做选择时，什么都停住。要两个人同时动手的事（tandem.ts）自己有个钟，在这儿走
    // 双人戏（duo.ts）也是：戏演完了才轮到选
    if (duoOn(c, w.event)) duoAdvance(s, c, dtSec, online, unhurried, out);
    else if (w.event.talk) talkAdvance(s, c, dtSec, online, unhurried, out); // 要商量的（talk.ts）
    else tandemAdvance(s, c, dtSec, online, unhurried, out);
    return out;
  }
  breathStep(w, dtSec);
  if (w.playing) return worldPlay(s, c, dtSec, out);
  var roles = worldAliveRoles(s);

  // 关口躲不掉：一天一开头，轮得到的人放下手里的事（睡着的叫起来）一起面对
  // 对门昨天夜里走了：今天早上头一件是这个；过不到下一个日子的那天傍晚也是（last.ts）
  if (lastBegin(s, c, out)) return out;
  if (riftBegin(s, c, out)) return out; // 年三十夜里话赶话，隔几个日子又碰上（rift.ts）
  if (!breathShort(w) && farBegin(s, c, out)) return out; // 有一个在外地：晚上通个电话，或者明早又要走（farther.ts）
  if (worldMilestoneDue(s) && worldMilestone(s, c, out)) return out;
  // 一世的开头：推开家门，头一眼看见的就是 TA
  if (worldOpening(s, c, out)) return out;
  // 主线到了章末还没碰上：一早就发生，不等人走过去
  if (worldStoryForce(s, c, out)) return out;

  // 等（tandem.ts）：今天那件默契事，一个人先到了地方、对门还没来，记下他等了多久
  tandemEarly(s, c, dtSec, online);
  // 触发命运（先于影子定这一段：影子一定下来就不空闲了）
  if (worldFate(s, c, online, out, false)) return out;

  // 影子：等在线的那个人定了再替不在的人定，这样才跟得上去搭伴；两个人都不在就直接定
  for (var i = 0; i < roles.length; i++) {
    var r = roles[i];
    if (online[r] || worldReady(s, r)) continue;
    var o = lifeOther(r);
    if (roles.indexOf(o) < 0 || !online[o] || worldReady(s, o)) worldShadowAct(s, c, r);
  }
  // 影子刚走到主线那张图上：这一段就发生（随机的事不这样，免得影子过的日子比人过的事多）
  if (worldFate(s, c, online, out, true)) return out;
  // 等人：对门在线却一直不定，等够了影子替他定这一段（人可能走开了）
  var waiting = roles.filter(function (r) { return !worldReady(s, r); });
  if (waiting.length > 0 && waiting.length < roles.length) {
    w.wait += Math.max(dtSec, 0);
    if (w.wait >= SLOT_PATIENCE) for (var wi = 0; wi < waiting.length; wi++) if (waiting[wi] !== unhurried) worldShadowAct(s, c, waiting[wi]);
  } else {
    w.wait = 0;
  }

  // 都睡了：这一天到头了（晚上没过完也一样）。今天还有躲不过的主线，先把人叫起来过了它
  if (roles.every(function (r) { return w.actors[r]!.asleep; })) {
    if (worldStoryForce(s, c, out)) return out;
    out.entries = lifeEndDay(s, c);
    out.dayEnded = true;
    return out;
  }
  if (roles.every(function (r) { return worldReady(s, r); })) {
    // 这一段的主角是一件躲不过、又还没碰上的主线：开始过这一段之前先硬塞（影子刚在上面定下来的也一样）
    if (worldStoryForce(s, c, out)) return out;
    worldStartPlay(s, c, out);
  }
  return out;
}

/** 今天还有没发生的、躲不过的主线 */
function worldStoryPending(s: LifeState, c: Content): boolean {
  var w = s.world!;
  var list = w.fate.force || [];
  for (var i = 0; i < list.length; i++) if (w.done.indexOf(list[i]) < 0 && storyFindEvent(c, list[i])) return true;
  return false;
}

/**
 * 章末躲不过的主线：到了它自己那一段，放下手里的事（同关口；上学上班的那一段让出来），人放到那张图上，开始。
 * 那一段已经过去了、或者人都睡下了（今天就要到头了），马上开始。一次一件
 */
function worldStoryForce(s: LifeState, c: Content, out: WorldTick): boolean {
  var w = s.world!;
  var list = w.fate.force || [];
  var sleeping = worldAliveRoles(s).every(function (r) { return w.actors[r]!.asleep; });
  for (var i = 0; i < list.length; i++) {
    var id = list[i];
    if (w.done.indexOf(id) >= 0) continue;
    var ev = storyFindEvent(c, id);
    if (!ev) continue;
    var roles = ev.kind === "mirror" ? worldAliveRoles(s) : ROLES.filter(function (r) { return w.fate[r] === id && s.persons![r].alive; });
    if (storySlotIndex(ev) > w.slot) {
      if (!sleeping) continue; // 还没到它那一段
      // 人都早早睡下了：钟往后拨到它那一段（这中间睡着的人照睡，什么也不做），再把人叫起来
      w.slot = storySlotIndex(ev);
      w.minute = SLOTS[w.slot][0];
      worldSlotReset(w);
    } else if (storySlotIndex(ev) === w.slot && !sleeping && roles.some(function (r) { return !worldReady(s, r); })) {
      // 到了它自己那一段：先把这一段给人，让他自己走过去（纸带、路标都指着那儿），走到了就是照常碰上（worldFate）。
      // 轮得到的人这一段都定了、要开始过了还没碰上，才硬塞（原来一到这一段开头就硬塞，第七章回回是硬塞的）
      continue;
    }
    if (roles.length === 0 || (ev.kind === "mirror" && roles.length < 2)) { w.done.push(id); continue; }
    worldStoryStage(s, c, ev, roles, sleeping, out);
    return true;
  }
  return false;
}

/** 把轮得到的人放到这件主线的那张图上，开始。sleeping：人都是从床上叫起来的 */
function worldStoryStage(s: LifeState, c: Content, ev: StoryEvent, roles: Role[], sleeping: boolean, out: WorldTick): void {
  var w = s.world!;
  var spot0: Spot | null = null;
  // 硬塞：有人被叫醒、手上的事被撤下来、或者被挪到那张图上。人本来就在那张图上、闲着，就是照常碰上的，不算
  var pulled = sleeping;
  for (var k = 0; k < roles.length; k++) {
    var a = w.actors[roles[k]]!;
    var at = worldSceneAt(c, a.y);
    if (a.action || a.asleep || !at || at.id !== ev.scene) pulled = true;
    if (a.action && a.from !== undefined && a.from < w.slot) worldFinish(s, c, roles[k]);
    else if (a.action) { delete w.ready[roles[k]]; worldCancel(s, c, roles[k]); }
    worldClearAction(a);
    delete w.ready[roles[k]];
    // 不在那张图上的，放过去（两个人挨着站）
    var here = worldSceneAt(c, a.y);
    if (!here || here.id !== ev.scene) {
      var sp: Spot | null = spot0 || storyPlace(s, c, ev.scene, roles[k]);
      if (sp) { a.x = sp.at[0] + (spot0 ? 50 : 0); a.y = sp.at[1]; spot0 = spot0 || sp; }
    }
  }
  w.event = { eventId: ev.id, kind: ev.kind, roles: roles, choices: {}, shadow: [] };
  if (pulled) w.event.forced = true;
  out.started = w.event;
}

/** 一世头一天、头一回见面还没演（null 就是演过了，或者今天没排上） */
function worldOpeningEvent(s: LifeState, c: Content): StoryEvent | null {
  var w = s.world;
  if (s.turn !== 0 || !w || !w.fate.mirror || w.done.indexOf(w.fate.mirror) >= 0) return null;
  return storyFindEvent(c, w.fate.mirror);
}

/**
 * 一世的开头：头一天不从床边醒来，钟直接拨到头一回见面的那一段，两个人已经在那儿了（docs/FOCUS.md 第 8 节）。
 * 原来是人先在街上闲逛半天，常常先撞上一件不相干的小事，还没认识的人就来插手了。
 */
function worldOpening(s: LifeState, c: Content, out: WorldTick): boolean {
  var w = s.world!, ev = worldOpeningEvent(s, c), roles = worldAliveRoles(s);
  if (!ev || w.slot !== 0 || roles.length < 2 || roles.some(function (r) { return !worldIdle(w.actors[r]) || worldReady(s, r); })) return false;
  w.slot = storySlotIndex(ev);
  w.minute = SLOTS[w.slot][0];
  worldSlotReset(w);
  worldStoryStage(s, c, ev, roles, false, out);
  delete w.event!.forced; // 不是硬拽来的，本来就从这儿开始
  return true;
}

/**
 * 命运准备的事这时候发不发生。mirror 需要两人都空闲、都在那儿（随机的看地点，主线看图）、这一段碰得上；solo 只看当事人。
 * storyOnly：影子刚替人定完这一段，只再看一眼主线
 */
function worldFate(s: LifeState, c: Content, online: { [R in Role]: boolean }, out: WorldTick, storyOnly: boolean): boolean {
  var w = s.world!;
  var roles = worldAliveRoles(s);
  // 一世的头一天只有头一回见面这一件：见完面接着问心思放哪儿，别让不相干的小事插在中间（worldOpening）。随机的事从第二天起再来
  // 刚过完一件的，也先歇口气（breath.ts）：两个人的事歇得短，一个人的小事歇得长
  var calm = s.turn === 0 || breathHold(s, c, true);
  var still = calm || breathHold(s, c, false);
  if (w.fate.mirror && w.done.indexOf(w.fate.mirror) < 0 && (!(storyOnly || calm) || storyFindEvent(c, w.fate.mirror))) {
    var mev = lifeFindEvent(c, w.fate.mirror);
    // 在线的人要自己走到那里；离线的影子只要没睡着，就会被「叫过来」
    var anyOnline = roles.some(function (r) { return online[r]; });
    var host: Actor | null = null;
    for (var h0 = 0; h0 < roles.length; h0++) if (online[roles[h0]]) host = w.actors[roles[h0]];
    var hostScene = host ? worldSceneAt(c, host.y) : null;
    var available = function (r: Role) {
      var x = w.actors[r]!;
      if (online[r]) return worldIdle(x) && storyHere(c, mev, x);
      // 叫过来也得是他去得了的图（四岁的影子不会被叫到海河边）
      if (anyOnline) return !x.asleep && (x.from === undefined || x.from === w.slot) && !!hostScene && !!hostScene.far === worldFarAt(c, x) && !worldSceneLock(s, c, hostScene, r); // 两片之间叫不过来
      return !x.asleep && storyHere(c, mev, x);
    };
    if (roles.length === 2 && storyNow(mev, w.slot) && roles.every(available)) {
      var anchor: Actor | null = null;
      for (var q0 = 0; q0 < roles.length; q0++) if (online[roles[q0]]) anchor = w.actors[roles[q0]];
      for (var q = 0; q < roles.length; q++) {
        var ax = w.actors[roles[q]]!;
        if (ax.action) worldCancel(s, c, roles[q]);
        if (!online[roles[q]] && anchor) { ax.x = anchor.x + 50; ax.y = anchor.y; delete w.ready[roles[q]]; }
      }
      w.event = { eventId: mev.id, kind: "mirror", roles: roles.slice(), choices: {}, shadow: [] };
      tandemStart(s, c, w.event); // 先到的那个人等了多久；要动手的事把状态摆好
      out.started = w.event;
      return true;
    }
  }
  for (var k = 0; k < roles.length; k++) {
    var role = roles[k];
    var id = w.fate[role];
    if (!id || w.done.indexOf(id) >= 0) continue;
    var sev = lifeFindEvent(c, id);
    var st = storyIs(sev);
    if ((storyOnly || still) && !st) continue;
    // 一辈子的线今天也轮到了：到了它来的钟点，随机的小事让它
    if (!st && w.slot >= ARC_SLOT && w.fate.arc && w.fate.arc[role] && w.done.indexOf(w.fate.arc[role]!) < 0) continue;
    var ok = st || sev.where ? storyHere(c, sev, w.actors[role]) : true;
    // 影子刚替他定了这一段（主线那张图上的事）：撤下来去过主线
    var idle = worldIdle(w.actors[role]) || (storyOnly && !online[role] && !w.actors[role]!.asleep && w.actors[role]!.from === w.slot);
    if (ok && idle && storyNow(sev, w.slot)) {
      if (w.actors[role]!.action) { delete w.ready[role]; worldCancel(s, c, role); worldClearAction(w.actors[role]!); }
      w.event = { eventId: sev.id, kind: "solo", roles: [role], choices: {}, shadow: [] };
      out.started = w.event;
      return true;
    }
  }
  // 家里安排的（treat.ts）：主线过完了、两个人都闲着，车就来
  var treat = storyOnly || calm ? null : treatNow(s, c, online);
  if (treat) {
    w.event = treat;
    out.started = w.event;
    return true;
  }
  // 一人半句、猜拳定（talk.ts）：两个人碰在一处、手上都没事
  var side = storyOnly || calm ? null : talkNow(s, c, online);
  if (side) {
    w.event = side;
    out.started = w.event;
    return true;
  }
  // 一辈子的线（arc.ts）：排在当天那几件后头，人闲着就来
  for (var ar = 0; ar < roles.length && w.fate.arc && !storyOnly && !calm; ar++) {
    var arole = roles[ar];
    var aid = w.fate.arc[arole];
    if (!aid || w.done.indexOf(aid) >= 0 || !worldIdle(w.actors[arole])) continue;
    var aev = lifeFindEvent(c, aid);
    if (!arcNow(aev, w.slot) || !arcStill(s, arole, aev)) continue;
    w.event = { eventId: aid, kind: "solo", roles: [arole], choices: {}, shadow: [] };
    out.started = w.event;
    return true;
  }
  return false;
}

/** 在事件里做选择。全部人选完后结算并返回日志 */
function worldChoose(s: LifeState, c: Content, role: Role, optionId: string, fromShadow: boolean): { error: string | null; entry: LogEntry | null } {
  var w = s.world;
  if (!w || !w.event || w.event.roles.indexOf(role) < 0) return { error: "现在没有要你选的事", entry: null };
  var ev = lifeFindEvent(c, w.event.eventId);
  var opt = lifeFindOption(ev, optionId);
  // 要两个人同时动手的事不是选出来的：发 CHOOSE 的是不会数的座位（电脑对门、旧安装包、没人在场时的影子），交给服务器跟着数
  if (tandemIs(c, w.event)) return tandemChoose(s, c, role, fromShadow);
  // 双人戏还没演完就来选的，也是不会演的座位：把手交给服务器。整件事就是一场戏的到此为止；挂在主线上的，这一选先记着
  if (duoOn(c, w.event)) {
    var acted = duoChoose(s, c, role, fromShadow);
    if (acted || ev.duo!.alone) return { error: null, entry: acted };
  }
  if (w.event.talk) return talkChoose(s, c, role, optionId, fromShadow); // 要商量的：点一项只是指着（talk.ts）
  if (!opt) return { error: "没有这个选项", entry: null };
  if (lifeGated(ev)) {
    lifeKidBind(s);
    var lock = lifeOptionLock(ev, opt, s.persons![role], (w.event.swing && w.event.swing[role]) || 0, lifePairBond(s, role), moneyGrown(s));
    // 差几分、对门拉得动的路可以选：对门也走这条就拉过去，不走就按自己够得着的走（pull.ts）
    if (lock && !pullOffer(s, c, ev, w.event, role, opt)) return { error: "这条路现在走不了（" + lock + "）", entry: null };
  }
  w.event.choices[role] = optionId; // 结算前可以改主意
  if (fromShadow && w.event.shadow.indexOf(role) < 0) w.event.shadow.push(role);
  var pe = w.event;
  var missing = pe.roles.filter(function (r) { return !pe.choices[r]; });
  if (missing.length > 0 || duoOn(c, pe)) return { error: null, entry: null };
  return { error: null, entry: worldSettle(s, c, pe) };
}

/** 一件事每个人都定了：结算，写进长卷，把这件事从眼前拿掉。worldChoose 和要动手的事（tandem.ts 的 tandemSettle）都走这儿 */
function worldSettle(s: LifeState, c: Content, pe: PendingEvent): LogEntry {
  var w = s.world!;
  var li0 = s.log.length; // lifeResolveEvent 把这一笔 push 在这儿
  var entry = lifeResolveEvent(s, c, pe);
  duetAfterEvent(s, c, pe, entry); // 猜 TA 的对错；影子替选的记一笔，等本人回话
  asideAfter(s, c, pe, entry); // 对方指过一项、抢过话：听没听（aside.ts）
  duoAfter(s, c, pe, entry); // 挂在主线上的那场戏是怎么成的（duo.ts）
  tandemWaited(s, c, pe, entry); // 先到的那个人等了多久（tandem.ts）
  // 长卷是宿主数组（store.ts roomPlain）：push 进去的当场就导出了，上面挂的 duet/owed 要写回去，不然存档里没有
  if (s.log.length > li0) s.log[li0] = entry;
  w.done.push(pe.eventId);
  w.event = null;
  breathTake(w);
  if (w.slot >= SLOTS.length - 1) treatHome(s, c); // 末一段才过完的，当场送回去（treat.ts）
  outsideAfterEvent(s, c, pe); // 选了出门的（goto）、跟着对门去的（tagAlong）：送到那张图上（outside.ts）
  sealedAfterEvent(s, c, pe); // 埋了盒子、夹了纸条：摆出纸来写；挖出来了：拆（sealed.ts）
  storyAfter(s, c, pe.eventId); // 过完一件主线，同一天后面的段还能接着排下一件
  return entry;
}
