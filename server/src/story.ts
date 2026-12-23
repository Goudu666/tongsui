// 主线：七章，每章三件一定会发生的事（content/story.yaml，tools/build-content.mjs 校验后原样带进 CONTENT.story）。
// 上面是类型，下面是引擎：怎么挑变体、纸带上的「下一件事」、章末强制发生（挑法和 test/mainline.test.mjs 一致）。

type StoryScene = "building" | "street" | "river" | "primary" | "middle" | "across" | "away" | "newhome" | "rental" | "park" | "hospital" | "market" | "seaside" | "village" | "yard" | "tongzi" | "compound" | "villa" | "fair" | "cinema" | "funfair" | "library" | "station" | "nook";
type StorySlot = "morning" | "am" | "pm" | "evening" | "night";

interface StoryChapter {
  id: string;
  title: string;
  /** [起始岁, 结束岁]，章和章首尾相接 */
  ages: number[];
  /** 这一章新开的地图 */
  opens: StoryScene[];
  /** 章首那一句 */
  intro: string;
  /** 两个人不住一处时章首卡上换成的字（客户端 ui/near.gd） */
  apart?: { title?: string; intro?: string };
  /** 收尾的关口（落在这一章里，或下一章的头一天） */
  closes: string[];
  /** 躲不过：一直没去，章里剩的日子不够了就硬塞（前三章，小时候住对门躲不开）。不写就是错过了就过去了 */
  must?: boolean;
}

interface StoryOption extends EventOption {
  /** 只看选的那个人自己的标记（同关口选项） */
  requires: { flags?: string[]; notFlags?: string[] };
  /** 选了花掉的积蓄 */
  cost?: number;
}

interface StoryEvent extends LifeEvent {
  chapter: number;
  beat: number;
  scene: StoryScene;
  slot: StorySlot;
  /** 纸带上「下一件事」 */
  next: string;
  /** 顶替随机池里的哪些旧事件 */
  replaces: string[];
  options: StoryOption[];
}

interface StoryContent {
  chapters: StoryChapter[];
  events: StoryEvent[];
}

interface Content { story: StoryContent }

// ---------- 引擎 ----------
//
// 进度不另存：长卷里出现过某一件的哪个变体，这一件就算过了（lifeSeenIds）。所以老存档不用升级。
// 一章三件按这一章的日子摊开：这一章空着的日子（关口那天不算）有 D 个，第 k 件从第 ⌊(k−1)(D−1)/3⌋ 个起排上
//   （章长最多算 15 年，第七章 60~74）。中年以后一个日子是三五年，按岁数摊的话第三件排上那天就是章里最后一天。
//   关口那天（到了那个年纪的第一天）不排主线：考试、报到是那天早上的事。
// 排上了就占掉当天命运的那一格（mirror 或这个人的 solo），在纸带上写「下一件事」。走到那张图、那一段才发生。
// 过完一件，同一天后面的段还能接着排下一件（中老年一个日子是三五年，第七章只有一个空着的日子）。
// 错过（用户 12-01：自由度高、不必按主线走）：除了前三章（must，小时候住对门躲不开），主线是去了才有、不去就错过的路。
//   第 k 件排上以后一直没去，到了第 k+1 件排得上的日子它就过去了，接着排下一件；章过完了，这一章没去的都算错过。
//   错过的件给这个人打 sm_<章>_<件>（比如 sm_3_1），一共错过 4 件以上再打 sm_drift、8 件以上 sm_far：
//   后面的变体和两人结局读这些标记（各走各的、楼里的邻居）。
// must 的章一直没去：章里剩下的空日子不比剩下的件数多的时候，这一天到了它自己那一段就强制发生（fate.force），
//   人放到那张图上；那一段已经过去了（或者人都睡下了）才马上发生。
// 只欠这一章的：中途接进来的老存档，前几章没过的不补。

var STORY_SLOT_IDS: StorySlot[] = ["morning", "am", "pm", "evening", "night"];
var STORY_SPAN_MAX = 15;

function storyIs(ev: LifeEvent | null | undefined): ev is StoryEvent {
  return !!ev && (ev as StoryEvent).chapter !== undefined;
}

function storyFindEvent(c: Content, id: string): StoryEvent | null {
  return lifeIndex(c).storyById[id] || null;
}

/** 这个岁数在第几章（从 1 起；没有就是 0） */
function storyChapterAt(c: Content, age: number): number {
  var chs = c.story ? c.story.chapters : [];
  for (var i = 0; i < chs.length; i++) if (age >= chs[i].ages[0] && age <= chs[i].ages[1]) return i + 1;
  return 0;
}

/** 这一章最后排得上的那一岁（第七章到死，排法上按 15 年算） */
function storyChapterLast(ch: StoryChapter): number {
  return Math.min(ch.ages[1], ch.ages[0] + STORY_SPAN_MAX - 1);
}

/** 第 n 章的几件事，每件是一串变体（按文件顺序） */
function storyBeats(c: Content, n: number): StoryEvent[][] {
  var out: StoryEvent[][] = [];
  var list = c.story ? c.story.events : [];
  for (var i = 0; i < list.length; i++) {
    var e = list[i];
    if (e.chapter !== n) continue;
    while (out.length < e.beat) out.push([]);
    out[e.beat - 1].push(e);
  }
  return out;
}

/**
 * 这两个人轮得到的变体（birth.ts）：不住一处的人生里，事情落在别人家那张图上的、真对门才有的，都摘掉。
 * 一件的变体摘空了，这一件就跳过去（storyNextBeat），不然后面的都排不上。真对门的原样返回
 */
function storyBeatsOf(s: LifeState, c: Content, n: number): StoryEvent[][] {
  var beats = storyBeats(c, n);
  if (birthNextDoor(s)) return beats;
  var both = s.persons!.qing.alive && s.persons!.mei.alive;
  return beats.map(function (vs) {
    return vs.filter(function (e) {
      if (((e.requires && e.requires.flags) || []).indexOf("p_door") >= 0) return false;
      if (e.kind === "mirror") return both && birthEventHere(s, c, e, ROLES);
      if (both && e.requires && e.requires.alone === true) return false;
      return ROLES.some(function (r) { return birthEventHere(s, c, e, [r]); });
    });
  });
}

/**
 * 这个日子是不是关口那天：到了有关口的那个年纪的第一天。
 * 要带着某个标记才过的关口（19 岁再考一回只有复读的人过）不算：大多数人那天是空着的，
 * 原来算进去，第四章第一件「送行」最早 20 岁才排上，两成拖到 23~25 岁、排在工作以后。
 * 复读的人那天照样让给关口（storyToday 的 milestone），主线挪到下一天。
 */
function storyMilestoneDay(c: Content, turn: number): boolean {
  var age = lifeAgeAt(turn);
  var ms = lifeMilestoneAt(c, age);
  if (!ms || ms.withStory || (ms.requires && ms.requires.flags && ms.requires.flags.length)) return false;
  return turn === 0 || lifeAgeAt(turn - 1) < age;
}

/** 这一章的日子（withMilestones 为假时关口那天不算），按先后 */
var storyChapterDays = (function () {
  // 只看内容，和谁的一辈子没关系：算过一回就记着（一天要问好几回）。换了内容（lifeIndex 换了一份）就重算。给出去的只读
  var of: LifeIndex | null = null;
  var kept: { ch: StoryChapter; from: number; to: number; all: boolean; days: number[] }[] = [];
  return function (c: Content, ch: StoryChapter, withMilestones: boolean): number[] {
    var now = lifeIndex(c);
    if (now !== of) { of = now; kept = []; }
    for (var i = 0; i < kept.length; i++) {
      var k = kept[i];
      if (k.ch === ch && k.all === withMilestones && k.from === ch.ages[0] && k.to === ch.ages[1]) return k.days;
    }
    var days = storyChapterDaysWork(c, ch, withMilestones);
    kept.push({ ch: ch, from: ch.ages[0], to: ch.ages[1], all: withMilestones, days: days });
    return days;
  };
})();

function storyChapterDaysWork(c: Content, ch: StoryChapter, withMilestones: boolean): number[] {
  var last = storyChapterLast(ch);
  var out: number[] = [];
  for (var t = 0; t < 400; t++) {
    var age = lifeAgeAt(t);
    if (age > last) break;
    if (age >= ch.ages[0] && (withMilestones || !storyMilestoneDay(c, t))) out.push(t);
  }
  return out;
}

/**
 * 这一章紧：不算关口那天，空着的日子比要过的事还少。第七章就是这样：60 岁以后五年一个日子，60、65、70 里
 * 60 退休、70 七十都是关口，只剩 65 一天，三件事（公园、挖盒子、长椅）原来全挤在 65 岁那一天、一件接一件硬塞。
 * 紧的章关口那天也排（关口在早上，主线在它写的那一段），一天一件：退休那天去公园，65 挖盒子，70 岁傍晚坐长椅。
 */
function storyTight(c: Content, ch: StoryChapter): boolean {
  var n = c.story ? c.story.chapters.indexOf(ch) + 1 : 0;
  return n > 0 && storyChapterDays(c, ch, false).length < storyBeats(c, n).length;
}

/** 这一章能排主线的日子（关口那天不算；紧的章算上），按先后 */
function storyFreeDays(c: Content, ch: StoryChapter): number[] {
  return storyChapterDays(c, ch, storyTight(c, ch));
}

/** 第 k 件（从 0 起）从哪个日子起排得上：按这一章空着的日子摊开。紧的章一天一件 */
function storyOpenTurn(c: Content, ch: StoryChapter, k: number, count: number): number {
  var days = storyFreeDays(c, ch);
  if (days.length === 0) return 0;
  if (storyTight(c, ch)) return days[Math.min(k, days.length - 1)];
  return days[Math.floor((k * (days.length - 1)) / Math.max(count, 1))];
}

/** 随机池里被主线顶替掉的旧事件（旧 id 不删：存档、传承还引用着） */
function storyReplaced(c: Content): { [id: string]: boolean } {
  var out: { [id: string]: boolean } = {};
  var list = c.story ? c.story.events : [];
  for (var i = 0; i < list.length; i++) for (var j = 0; j < list[i].replaces.length; j++) out[list[i].replaces[j]] = true;
  return out;
}

/** 这个人这一章该过第几件（从 0 起；这一章都过完了返回件数） */
function storyNextBeat(s: LifeState, beats: StoryEvent[][], role: Role, c?: Content, ch?: StoryChapter): number {
  var seen = lifeSeenIds(s, role);
  // 从过了的最后一件往后数：前面没过的已经错过了，不回头补
  var k = beats.length;
  while (k > 0 && !storyBeatDone(seen, beats[k - 1])) k--;
  while (k < beats.length && !beats[k].length) k++; // 这两个人轮不到的一件，跳过去
  if (k >= beats.length) return beats.length;
  // 错过：这一件摆出来过（进过哪天的纸带，人有机会去），下一件也排得上了，它就过去了。
  // 没摆出来过的（让给了关口、家里的事）不算过去，接着排——「没去才错过」，不是日历翻过去就算
  if (c && ch && !ch.must) {
    var n = c.story.chapters.indexOf(ch) + 1, flags = s.persons![role].flags;
    while (k < beats.length - 1 && s.turn >= storyOpenTurn(c, ch, k + 1, beats.length) && (!beats[k].length || flags.indexOf(storyShownFlag(n, k)) >= 0)) k++;
    while (k < beats.length && !beats[k].length) k++;
  }
  return k;
}

/** 第 n 章第 k 件（从 0 起）摆出来过的标记 */
function storyShownFlag(n: number, k: number): string {
  return "ss_" + n + "_" + (k + 1);
}

/** 纸带上摆着的主线记成「摆出来过」：mirror 两个人都记，各自的只记自己。幂等 */
function storyMarkShown(s: LifeState, c: Content, fate?: WorldState["fate"]) {
  var fa = fate || (s.world ? s.world.fate : null);
  if (!fa) return;
  var slots: ("mirror" | "qing" | "mei")[] = ["mirror", "qing", "mei"];
  for (var i = 0; i < slots.length; i++) {
    var id = fa[slots[i]];
    var e = id ? storyFindEvent(c, id) : null;
    if (!e) continue;
    var who: Role[] = slots[i] === "mirror" ? ROLES.slice() : [slots[i] as Role];
    var f = storyShownFlag(e.chapter, e.beat - 1);
    for (var j = 0; j < who.length; j++) {
      var p = s.persons![who[j]];
      if (p.alive && p.flags.indexOf(f) < 0) p.flags.push(f);
    }
  }
}

function storyBeatDone(seen: { [id: string]: boolean }, variants: StoryEvent[]): boolean {
  for (var j = 0; j < variants.length; j++) if (seen[variants[j].id]) return true;
  return false;
}

/** 这个人错过了几件主线（sm_ 标记） */
function storyMissedCount(p: Person): number {
  var n = 0;
  for (var i = 0; i < p.flags.length; i++) if (/^sm_\d+_\d+$/.test(p.flags[i])) n++;
  return n;
}

/**
 * 记下错过的主线：这一章里已经过去的件，和上一章摆出来过、没去的件（上一章过完了）。只记活着的人；must 的章不记。
 * 错过 4 件以上打 sm_drift，8 件以上打 sm_far。幂等：storyToday 一天里会算好几回。
 */
function storyMarkMissed(s: LifeState, c: Content, n: number) {
  var persons = s.persons!;
  for (var i = 0; i < ROLES.length; i++) {
    var p = persons[ROLES[i]];
    if (!p.alive) continue;
    var seen = lifeSeenIds(s, ROLES[i]);
    for (var m = Math.max(1, n - 1); m <= n; m++) {
      var ch = c.story.chapters[m - 1];
      if (!ch || ch.must) continue;
      var beats = storyBeatsOf(s, c, m);
      var upto = m < n ? beats.length : storyNextBeat(s, beats, ROLES[i], c, ch);
      for (var k = 0; k < upto; k++) {
        if (!beats[k].length) continue;
        var f = "sm_" + m + "_" + (k + 1);
        // 章末结账也只记摆出来过的：没摆到眼前过的（一直让给关口、家里的事）不算人没去
        if (m < n && p.flags.indexOf(storyShownFlag(m, k)) < 0) continue;
        if (!storyBeatDone(seen, beats[k]) && p.flags.indexOf(f) < 0) p.flags.push(f);
      }
    }
    var cnt = storyMissedCount(p);
    if (cnt >= 4 && p.flags.indexOf("sm_drift") < 0) p.flags.push("sm_drift");
    if (cnt >= 8 && p.flags.indexOf("sm_far") < 0) p.flags.push("sm_far");
  }
}

/** 从今天起，这一章还剩几个能排主线的日子（关口那天不算，tight 时算；数到 limit 为止） */
function storyDaysLeft(c: Content, turn: number, last: number, limit: number, tight?: boolean): number {
  var n = 0;
  for (var k = 0; n <= limit && lifeAgeAt(turn + k) <= last; k++) if (tight || !storyMilestoneDay(c, turn + k)) n++;
  return n;
}

/**
 * 今天的主线：{ mirror, qing, mei, force }。挑法同 test/mainline.test.mjs：两个人都在、又在同一件上，
 * 先找头一个够得着的 mirror（两个人标记的并集）；没有就每人各找头一个够得着的 solo（只看自己，alone = 对门不在了）。
 */
function storyToday(s: LifeState, c: Content, t: TimeInfo, milestone: boolean): { mirror: string | null; qing: string | null; mei: string | null; force: string[]; last?: string[] } {
  var out = { mirror: null as string | null, qing: null as string | null, mei: null as string | null, force: [] as string[], last: [] as string[] };
  var n = storyChapterAt(c, t.age);
  if (n === 0) return out;
  var ch = c.story.chapters[n - 1];
  var tight = storyTight(c, ch);
  if (milestone && !tight) return out; // 关口那天让给关口（紧的章除外，见 storyTight）
  var beats = storyBeatsOf(s, c, n);
  var persons = s.persons!;
  storyMarkMissed(s, c, n);
  var tt: TimeInfo = { age: t.age, stage: t.stage, season: null } as TimeInfo;
  var at: { [R in Role]?: number } = {};
  for (var i = 0; i < ROLES.length; i++) {
    var r = ROLES[i];
    if (!persons[r].alive) continue;
    var k = storyNextBeat(s, beats, r, c, ch);
    if (k < beats.length && s.turn >= storyOpenTurn(c, ch, k, beats.length)) at[r] = k;
  }
  // 章里剩的日子不够了：must 的章硬塞（force）；能错过的章不硬塞，只记进 last，家里的事不再抢它（world.ts homeFirst）
  var short = function (r: Role) {
    var remain = beats.length - at[r]!;
    return storyDaysLeft(c, s.turn, storyChapterLast(ch), remain, tight) <= remain;
  };
  var left = function (r: Role) {
    return ch.must && short(r);
  };
  if (persons.qing.alive && persons.mei.alive && at.qing !== undefined && at.qing === at.mei) {
    var both = persons.qing.flags.concat(persons.mei.flags);
    var vs = beats[at.qing];
    for (var j = 0; j < vs.length; j++) {
      if (vs[j].kind === "mirror" && birthEventHere(s, c, vs[j], ROLES) && lifeEligible(vs[j], tt, both, {}, { bond: s.bond, alone: false })) { out.mirror = vs[j].id; break; }
    }
    if (out.mirror) {
      if (left("qing") || left("mei")) out.force.push(out.mirror);
      else if (short("qing") || short("mei")) out.last.push(out.mirror);
      return out;
    }
  }
  for (var q = 0; q < ROLES.length; q++) {
    var role = ROLES[q];
    if (at[role] === undefined) continue;
    var alone = !persons[lifeOther(role)].alive;
    var list = beats[at[role]!];
    for (var m = 0; m < list.length; m++) {
      if (list[m].kind === "solo" && birthEventHere(s, c, list[m], [role]) && lifeEligible(list[m], tt, persons[role].flags, {}, { bond: s.bond, alone: alone, ta: persons[lifeOther(role)].flags })) { out[role] = list[m].id; break; }
    }
    if (out[role] && left(role)) out.force.push(out[role]!);
    else if (out[role] && short(role)) out.last.push(out[role]!);
  }
  return out;
}

/** 这个人今天还没过的主线事件在哪张图（那张图今天给他开着：第一次自己过桥就是主线带过去的） */
function storySceneToday(s: LifeState, c: Content, role: Role): string | null {
  var w = s.world;
  if (!w) return null;
  var ids = [w.fate.mirror, w.fate[role]];
  for (var i = 0; i < ids.length; i++) {
    var e = ids[i] ? storyFindEvent(c, ids[i]!) : null;
    if (e && w.done.indexOf(e.id) < 0) return e.scene;
  }
  return null;
}

/** 事件这时候能不能在这儿发生：主线看图和那一段，随机的看地点和钟点 */
function storyHere(c: Content, ev: LifeEvent, a: Actor | null): boolean {
  if (!a) return false;
  if (storyIs(ev)) { var sc = worldSceneAt(c, a.y); return !!sc && sc.id === ev.scene; }
  return worldInZone(c, a, ev.where);
}

function storyNow(ev: LifeEvent, slot: number): boolean {
  if (storyIs(ev)) return STORY_SLOT_IDS[slot] === ev.slot;
  return worldOverlaps(ev.when, slot);
}

/** 主线事件写的那一段是第几段 */
function storySlotIndex(ev: StoryEvent): number {
  return STORY_SLOT_IDS.indexOf(ev.slot);
}

/** 强制发生时把人放到那张图上：头一个不在别人家的点位 */
function storyPlace(s: LifeState, c: Content, scene: string, role: Role): Spot | null {
  for (var i = 0; i < c.map.spots.length; i++) {
    var sp = c.map.spots[i];
    if (sp.scene !== scene) continue;
    var z = lifeAt(lifeMapIndex(c).zones, sp.zone);
    if (!birthZoneShut(s, z, role)) return sp;
  }
  return null;
}

/** 这个人这一章剩下的几件，从明天起一天一件还排得下（排不下的今天就得接着来） */
function storyRoomFromTomorrow(s: LifeState, c: Content, role: Role): boolean {
  var n = storyChapterAt(c, lifeAgeAt(s.turn));
  if (n === 0 || !s.persons![role].alive) return true;
  var ch = c.story.chapters[n - 1];
  var beats = storyBeatsOf(s, c, n);
  var remain = beats.length - storyNextBeat(s, beats, role, c, ch);
  if (remain <= 0) return true;
  return storyDaysLeft(c, s.turn + 1, storyChapterLast(ch), remain, storyTight(c, ch)) >= remain;
}

/**
 * 过完一件主线：同一天后面的段还能接着排下一件。随机的那一格已经让给主线了，排不上就空着。
 * 下一件写在这一段或更早的段（第三章三件都在晚上）：今天不接着来——一件刚完下一件马上又来，三件能挤进同一个晚上、同一分钟里。
 * 挪到往后的日子，只要这一章从明天起还排得下；排不下的照旧今天接着来
 */
function storyAfter(s: LifeState, c: Content, eventId: string) {
  var w = s.world;
  if (!w || !storyFindEvent(c, eventId)) return;
  var t = lifeTimeAt(s.turn);
  var next = storyToday(s, c, t, !!w.fate.milestone && !kidIsGate(lifeFindEvent(c, w.fate.milestone)) && !lifeFindEvent(c, w.fate.milestone).withStory); // 孩子的关口、withStory 的关口那天主线照排
  var nowSlot = w.slot;
  var keys: ("mirror" | "qing" | "mei")[] = ["mirror", "qing", "mei"];
  for (var ki = 0; ki < keys.length; ki++) {
    var nid = next[keys[ki]];
    var nev = nid ? storyFindEvent(c, nid) : null;
    if (!nev || storySlotIndex(nev) > nowSlot) continue;
    var who: Role[] = keys[ki] === "mirror" ? ROLES.slice() : [keys[ki] as Role];
    if (!who.every(function (r) { return storyRoomFromTomorrow(s, c, r); })) continue;
    next[keys[ki]] = null;
    next.force = next.force.filter(function (x) { return x !== nid; });
  }
  var slots: ("mirror" | "qing" | "mei")[] = ["mirror", "qing", "mei"];
  for (var i = 0; i < slots.length; i++) {
    var cur = w.fate[slots[i]];
    var mine = cur ? storyFindEvent(c, cur) : null;
    // 排得上下一件，那一格就换成它（哪怕那一格还是没发生的随机事件）；排不上，只把过完的主线清掉，没发生的随机事件留着
    if (next[slots[i]]) w.fate[slots[i]] = next[slots[i]];
    else if (mine && w.done.indexOf(mine.id) >= 0) w.fate[slots[i]] = null;
  }
  // 两个人这一件合着过完了，下一件是各自的：mirror 那一格空出来
  if (next.mirror === null && w.fate.mirror && storyFindEvent(c, w.fate.mirror) && w.done.indexOf(w.fate.mirror) >= 0) w.fate.mirror = null;
  w.fate.force = next.force.length ? next.force : undefined;
  if (!w.fate.force) delete w.fate.force;
  storyMarkShown(s, c);
}

/** 纸带：这一章、今天的下一件事（每个人一句，mirror 两个人是同一句） */
function storyView(s: LifeState, c: Content): { chapter: number; title: string; intro: string; next: { [R in Role]?: string | null }; force: boolean } | null {
  var w = s.world;
  if (!w || !c.story) return null;
  var n = storyChapterAt(c, lifeAgeAt(s.turn));
  if (n === 0) return null;
  var ch = c.story.chapters[n - 1];
  var own = (!birthNextDoor(s) && ch.apart) || {};
  var next: { [R in Role]?: string | null } = {};
  var force = false;
  for (var i = 0; i < ROLES.length; i++) {
    var r = ROLES[i];
    next[r] = null;
    var ids = [w.fate.mirror, w.fate[r]];
    for (var j = 0; j < ids.length; j++) {
      var e = ids[j] ? storyFindEvent(c, ids[j]!) : null;
      if (e && w.done.indexOf(e.id) < 0 && (e.kind === "solo" || j === 0)) {
        next[r] = e.next;
        if ((w.fate.force || []).indexOf(e.id) >= 0) force = true;
        break;
      }
    }
  }
  return { chapter: n, title: own.title || ch.title, intro: own.intro || ch.intro, next: next, force: force };
}
