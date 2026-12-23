// 拉钩（content/promises.yaml，设计说明见 docs/PROMISE.md）。纯函数，不依赖 Nakama。
//
// 小时候拉过的钩，三十岁那年还算不算数——这个游戏讲的就是这件事，原来却没有地方让两个人自己说一句「说好了」。
// 这里做的就是这个：
//   每个阶段有一段日子摆着两三个钩（promiseOffer）→ 一个人伸手（promisePick），对门挑了同一个就拉上了：
//   长卷上记一句，钩记进 LifeState.promises → 到了岁数那天早上看一眼（promiseSync，sim.ts 的 lifeEndDay 调）：
//   兑上了，心情好一截、亲近一点、记一段共同回忆；没兑上，长卷上也记一句，不罚。
//   人走的时候，拉过几回、兑上几回，写进结局（promiseEndingText）。
//
// 不伸手就什么都不发生：影子、机器人从不伸手（伸手只能走 OP.PROMISE，它们不发），
// 所以没拉钩的人生一步不差——不吃 s.rng，不动属性、钱、关口的线、寿命（server/test/promise.test.mjs 钉着）。
// 拉上了以后只多三样：兑上那天的心情和亲近、一段回忆、还开着的钩让那几件默契事更容易出来（promiseBoost）。
// 兑没兑上只读存档里已经有的东西（标记、亲近、远近、搭伴的回数、早上在哪儿醒来）。
//
// 记在 LifeState.promises（LIFE_VERSION 11 起有，旧存档升上来是空的）。
// 局面里的对象不就地加键（goja 宿主对象的规矩）：每回都是整条 s.promises 换掉。

interface PromiseKeep {
  /** 两个人都带着 / 谁也没带 */
  flags: string[];
  notFlags: string[];
  minClose: number | null;
  maxDistance: number | null;
  /** 拉钩以后搭伴做事的回数（长卷上的 together） */
  together: number | null;
  /** 两个人都还住在楼里自己家 */
  home: boolean;
  /** 两个人都没去外地 */
  city: boolean;
}

interface PromiseDef {
  id: string;
  stage: Stage;
  title: string;
  /** 拉钩的时候说的那句 */
  text: string;
  /** 怎么算兑上（给人看的规矩） */
  how: string;
  /** 到几岁看 */
  due: number;
  /** by：那个岁数以前哪天够上哪天算；at：就看那个岁数那天早上 */
  when: "by" | "at";
  keep: PromiseKeep;
  /** 钩还开着的时候，这几件默契事的权重乘 x */
  boost: { events: string[]; x: number } | null;
  /** 这几个钩里有一个已经拉上了，这个就不摆 */
  not: string[];
  /** door：只摆给住对门的两个人；apart：只摆给不住一处的；null：谁都摆（docs/BIRTH.md） */
  homes: "door" | "apart" | null;
  kept: string;
  missed: string | null;
  gone: string | null;
  memory: string;
}

interface PromiseContent {
  mood: number;
  close: number;
  /** 人不齐了的那一句（哪个钩没写自己的就用它） */
  gone: string;
  stages: { [stage: string]: { from: number; turns: number } };
  list: PromiseDef[];
}

/**
 * 一个钩。asked：有人伸了手，还没拉上（pick 里是各人伸的哪一个）；open：拉上了，等着到岁数；
 * kept / missed：兑上了 / 没兑上；skipped：伸了手没人接、或者内容里已经没有这个钩了
 */
interface PromiseEntry {
  id: string;
  stage: Stage;
  madeTurn: number;
  dueAge: number;
  title: string;
  pick: { [R in Role]?: string };
  state: "asked" | "open" | "kept" | "missed" | "skipped";
  keptTurn?: number;
}

interface Content { promises?: PromiseContent }

interface LifeState {
  /** 拉过的钩（promise.ts）。LIFE_VERSION 11 起有 */
  promises?: PromiseEntry[];
}

/** 长卷上的一条：made 拉上了 / kept 兑上了 / missed 没兑上。made：拉钩那年几岁；gone：人不齐了 */
interface PromiseLogInfo { id: string; title: string; state: "made" | "kept" | "missed"; due: number; by: boolean; made: number; gone?: boolean }

interface LogEntry { promise?: PromiseLogInfo }

/** 发给客户端的（WORLD 的 promise）：offer 是这会儿摆着的钩和两个人各伸了哪一个；open 是拉上了还没到岁数的 */
interface PromiseCard { id: string; title: string; text: string; how: string; due: number; by: boolean }
interface PromiseView {
  offer: { stage: Stage; left: number; list: PromiseCard[]; pick: { [R in Role]: string | null } } | null;
  open: { id: string; title: string; how: string; due: number; by: boolean; made: number }[];
}

var PROMISE_PREFIX = "promise_";
var PROMISE_NUM = ["零", "一", "两", "三", "四", "五", "六", "七", "八", "九"];

function promiseFind(c: Content, id: string): PromiseDef | null {
  var list = c.promises ? c.promises.list : [];
  for (var i = 0; i < list.length; i++) if (list[i].id === id) return list[i];
  return null;
}

function promiseList(s: LifeState): PromiseEntry[] {
  return s.promises || [];
}

/** 「两回」「三回」：十以内写汉字 */
function promiseCount(n: number): string {
  return (n >= 0 && n < PROMISE_NUM.length ? PROMISE_NUM[n] : String(n)) + "回";
}

/**
 * 今天是不是摆着钩的日子：这个阶段从 from 岁那天起的头 turns 个日子。只看岁数，不看拉没拉过。
 * left：连今天还剩几个日子
 */
function promiseWindow(s: LifeState, c: Content): { stage: Stage; left: number } | null {
  var P = c.promises;
  if (!P || s.phase !== "life") return null;
  var t = lifeTimeAt(s.turn);
  var rule = P.stages[t.stage];
  if (!rule || t.age < rule.from) return null;
  // 这个阶段里、够了岁数的日子，今天是第几个：往回数（一个窗口最多十来个日子）
  var before = 0;
  while (before < rule.turns && s.turn - before - 1 >= 0) {
    var bt = lifeTimeAt(s.turn - before - 1);
    if (bt.stage !== t.stage || bt.age < rule.from) break;
    before++;
  }
  if (before >= rule.turns) return null;
  return { stage: t.stage, left: rule.turns - before };
}

/** 这个钩现在够不够得上。since：从哪一天起数搭伴的回数（拉钩那天）；不数回数的钩用不上 */
function promiseHolds(s: LifeState, c: Content, d: PromiseDef, since: number): boolean {
  if (!s.persons || !s.persons.qing.alive || !s.persons.mei.alive) return false;
  var k = d.keep;
  if (k.home && !birthNextDoor(s)) return false;
  for (var i = 0; i < ROLES.length; i++) {
    var p = s.persons[ROLES[i]];
    if (!lifeHasAll(p.flags, k.flags) || !lifeHasNone(p.flags, k.notFlags)) return false;
    if (k.home || k.city) {
      var bed = worldHomeBed(s, c, ROLES[i]);
      if (k.city && lifeAt(lifeMapIndex(c).scenes, bed.scene).far) return false;
      if (k.home && bed !== worldBedAt(s, c, ROLES[i])) return false;
    }
  }
  if (k.minClose !== null && s.bond.close < k.minClose) return false;
  if (k.maxDistance !== null && s.bond.distance > k.maxDistance) return false;
  if (k.together !== null && promiseTogether(s, since) < k.together) return false;
  return true;
}

/**
 * 正在进行的关口里，哪条路会破掉一个还开着的钩：{ role: { optionId: 钩的名字 } }，都不破返回 null。
 * 只看「谁也不走远」「一直住对门」「住得近一点」这几个看人住在哪的：选了以后到兑的那个岁数人在外地，或者搬走了。
 * 只提一句，不拦：钩是自己拉的，路也是自己选的（docs/PROMISE.md）
 */
function promiseWarns(s: LifeState, c: Content): { [R in Role]?: { [optionId: string]: string } } | null {
  var pe = s.world && s.world.event;
  if (!pe || pe.kind !== "milestone" || !s.persons || !s.persons.qing.alive || !s.persons.mei.alive) return null;
  var ev = lifeFindEvent(c, pe.eventId);
  var out: { [R in Role]?: { [optionId: string]: string } } = {};
  var any = false;
  for (var i = 0; i < promiseList(s).length; i++) {
    var e = promiseList(s)[i], d = e.state === "open" ? promiseFind(c, e.id) : null;
    if (!d || !(d.keep.home || d.keep.city)) continue;
    for (var j = 0; j < pe.roles.length; j++) {
      var r = pe.roles[j], flags = s.persons[r].flags;
      if (promiseAway(c, flags, e.dueAge, d.keep.home)) continue; // 早就破了，不赖这一回
      for (var k = 0; k < ev.options.length; k++) {
        var o = ev.options[k];
        if (!promiseAway(c, flags.concat(o.effects.flags || []), e.dueAge, d.keep.home)) continue;
        var row = out[r] || (out[r] = {});
        row[o.id] = d.title;
        any = true;
      }
    }
  }
  return any ? out : null;
}

/** 带着这些标记活到 age 岁：人在外地；home 再加上搬出了自己家（worldHomeBed 的那几样） */
function promiseAway(c: Content, flags: string[], age: number, home: boolean): boolean {
  var duty = lifeTrack(c, { flags: flags } as Person, age).duty;
  if (duty && lifeAt(lifeMapIndex(c).scenes, lifeAt(lifeMapIndex(c).spots, duty.spot).scene).far) return true;
  return home && age >= 30 && ["home_own", "home_rent", "home_share"].some(function (f) { return flags.indexOf(f) >= 0; });
}

/** 从 since 那天起搭伴做过几回事（长卷上的 together） */
function promiseTogether(s: LifeState, since: number): number {
  var n = 0;
  for (var i = s.log.length - 1; i >= 0; i--) {
    var e = s.log[i];
    if (e.turn < since) break; // 长卷是按日子先后记的
    if (e.kind === "together") n++;
  }
  return n;
}

/** 这会儿摆着的钩。两个人都得在；这个阶段已经拉上过（或者伸了手没人接、过了日子）就不摆了 */
function promiseOffer(s: LifeState, c: Content): { stage: Stage; left: number; list: PromiseDef[] } | null {
  var P = c.promises;
  var win = promiseWindow(s, c);
  if (!P || !win || !s.persons || !s.persons.qing.alive || !s.persons.mei.alive) return null;
  var mine = promiseList(s);
  var made: { [id: string]: boolean } = {};
  for (var i = 0; i < mine.length; i++) {
    if (mine[i].stage === win.stage && mine[i].state !== "asked") return null;
    if (mine[i].state === "open" || mine[i].state === "kept") made[mine[i].id] = true;
  }
  var list: PromiseDef[] = [];
  for (var j = 0; j < P.list.length; j++) {
    var d = P.list[j];
    if (d.stage !== win.stage) continue;
    if (d.homes && (d.homes === "door") !== birthNextDoor(s)) continue;
    if (d.not.some(function (n) { return made[n]; })) continue;
    // 已经够上了的不摆（两个人小时候都去过海边了，就不拉「去看一回海」）。数回数的从拉钩那天起数，摆的时候一定是零
    if (d.when === "by" && d.keep.together === null && promiseHolds(s, c, d, s.turn)) continue;
    list.push(d);
  }
  return list.length ? { stage: win.stage, left: win.left, list: list } : null;
}

function promiseInfo(e: PromiseEntry, d: PromiseDef | null, state: "made" | "kept" | "missed"): PromiseLogInfo {
  return { id: e.id, title: e.title, state: state, due: e.dueAge, by: !!d && d.when === "by", made: lifeAgeAt(e.madeTurn) };
}

/**
 * 伸手（id 是伸哪一个；null 是把手收回去）。两个人伸的是同一个就拉上了，返回长卷上那一条。
 * 只有摆着钩的日子伸得了；伸了不一样的两个，各自摆着，谁改成对方那个都算拉上
 */
function promisePick(s: LifeState, c: Content, role: Role, id: string | null): { error?: string; entry?: LogEntry } {
  var offer = promiseOffer(s, c);
  if (!offer) return { error: "这会儿没有钩可拉" };
  var def: PromiseDef | null = null;
  for (var i = 0; i < offer.list.length; i++) if (offer.list[i].id === id) def = offer.list[i];
  if (id !== null && !def) return { error: "这会儿拉不了这个钩" };
  var rest: PromiseEntry[] = [];
  var pick: { [R in Role]?: string } = {};
  var all = promiseList(s);
  for (var j = 0; j < all.length; j++) {
    var e = all[j];
    if (e.stage === offer.stage && e.state === "asked") {
      for (var r = 0; r < ROLES.length; r++) if (e.pick[ROLES[r]]) pick[ROLES[r]] = e.pick[ROLES[r]];
    } else rest.push(e);
  }
  // 摆着的钩变了（刚够上的那个撤下去了）：伸在撤掉的那个上的手不算了
  for (var r2 = 0; r2 < ROLES.length; r2++) {
    var had = pick[ROLES[r2]];
    if (had && !offer.list.some(function (x) { return x.id === had; })) delete pick[ROLES[r2]];
  }
  if (id === null) delete pick[role];
  else pick[role] = id;
  var other = lifeOther(role);
  if (def && pick[other] === id) {
    var made: PromiseEntry = { id: def.id, stage: offer.stage, madeTurn: s.turn, dueAge: def.due, title: def.title, pick: pick, state: "open" };
    s.promises = rest.concat([made]);
    var entry = lifeEntry(s, "promise", def.text);
    entry.promise = promiseInfo(made, def, "made");
    s.log.push(entry);
    return { entry: entry };
  }
  var first = pick[role] || pick[other];
  s.promises = first ? rest.concat([{ id: first, stage: offer.stage, madeTurn: s.turn, dueAge: 0, title: "", pick: pick, state: "asked" }]) : rest;
  return {};
}

/**
 * 新的一天开张之前（岁数已经翻到今天）：伸了手没人接、摆钩的日子过了的，作罢；拉上的钩够上了就兑、到了岁数没够上就记一句。
 * 往 out 里放长卷（lifeEndDay 发出去）。一个钩都没有的人生，这里什么都不做
 */
function promiseSync(s: LifeState, c: Content, out: LogEntry[]): void {
  var all = promiseList(s);
  if (!all.length || !s.persons) return;
  var P = c.promises;
  var age = lifeAgeAt(s.turn);
  var win = promiseWindow(s, c);
  var both = s.persons.qing.alive && s.persons.mei.alive;
  var none = !s.persons.qing.alive && !s.persons.mei.alive;
  var list: PromiseEntry[] = [];
  var changed = false;
  for (var i = 0; i < all.length; i++) {
    var e = all[i];
    if (e.state === "asked") {
      if (both && win && win.stage === e.stage) list.push(e);
      else { list.push(promiseWith(e, "skipped")); changed = true; }
      continue;
    }
    var d = e.state === "open" ? promiseFind(c, e.id) : null;
    if (!d || !P) { list.push(e); continue; }
    var due = age >= e.dueAge;
    var holds = both && (d.when === "by" || due) && promiseHolds(s, c, d, e.madeTurn);
    if (holds) {
      var kept = promiseWith(e, "kept");
      kept.keptTurn = s.turn;
      list.push(kept);
      changed = true;
      for (var r = 0; r < ROLES.length; r++) if (P.mood) lifeApplySelf(s.persons[ROLES[r]], { mood: P.mood });
      if (P.close) lifeApplyBond(s, c, { close: P.close });
      s.memories.push({ title: d.memory, eventId: PROMISE_PREFIX + d.id, turn: s.turn, age: age, vivid: 3 });
      var ke = lifeEntry(s, "promise", d.kept);
      ke.promise = promiseInfo(e, d, "kept");
      s.log.push(ke);
      out.push(ke);
    } else if (due || none) {
      // 到了岁数没够上；或者两个人都走了，钩还开着。有一个先走了的，等到那个岁数再说（留下的那个人那天会想起来）
      list.push(promiseWith(e, "missed"));
      changed = true;
      var text = both ? d.missed || P.gone : (due && d.gone) || P.gone;
      var me = lifeEntry(s, "promise", text);
      me.promise = promiseInfo(e, d, "missed");
      if (!both) me.promise.gone = true;
      s.log.push(me);
      out.push(me);
    } else list.push(e);
  }
  if (changed) s.promises = list;
}

/** 换一个状态的同一个钩（整条新建，不在宿主对象上改） */
function promiseWith(e: PromiseEntry, state: PromiseEntry["state"]): PromiseEntry {
  var o: PromiseEntry = { id: e.id, stage: e.stage, madeTurn: e.madeTurn, dueAge: e.dueAge, title: e.title, pick: { qing: e.pick.qing, mei: e.pick.mei }, state: state };
  if (e.keptTurn !== undefined) o.keptTurn = e.keptTurn;
  return o;
}

/** 还开着的钩让这件默契事的权重乘几（world.ts 抽今天的事时用）。没有钩就是 1：抽的还是那一个数，结果一样 */
function promiseBoost(s: LifeState, c: Content, eventId: string): number {
  var all = promiseList(s);
  var x = 1;
  for (var i = 0; i < all.length; i++) {
    if (all[i].state !== "open") continue;
    var d = promiseFind(c, all[i].id);
    if (d && d.boost && d.boost.events.indexOf(eventId) >= 0) x = Math.max(x, d.boost.x);
  }
  return x;
}

function promiseCard(d: PromiseDef): PromiseCard {
  return { id: d.id, title: d.title, text: d.text, how: d.how, due: d.due, by: d.when === "by" };
}

/** 发给客户端的：这会儿摆着的钩、各伸了哪一个，和拉上了还没到岁数的。什么都没有返回 null */
function promiseView(s: LifeState, c: Content): PromiseView | null {
  if (!c.promises || s.phase !== "life") return null;
  var offer = promiseOffer(s, c);
  var all = promiseList(s);
  var open: PromiseView["open"] = [];
  var pick: { [R in Role]: string | null } = { qing: null, mei: null };
  for (var i = 0; i < all.length; i++) {
    var e = all[i];
    if (e.state === "open") {
      var d = promiseFind(c, e.id);
      if (d) open.push({ id: e.id, title: e.title, how: d.how, due: e.dueAge, by: d.when === "by", made: lifeAgeAt(e.madeTurn) });
    } else if (e.state === "asked" && offer && e.stage === offer.stage) {
      for (var r = 0; r < ROLES.length; r++) {
        var id = e.pick[ROLES[r]];
        if (id && offer.list.some(function (x) { return x.id === id; })) pick[ROLES[r]] = id;
      }
    }
  }
  if (!offer && !open.length) return null;
  return { offer: offer ? { stage: offer.stage, left: offer.left, list: offer.list.map(promiseCard), pick: pick } : null, open: open };
}

/** 结局里的那一句：两个人拉过几回钩、兑上几回。一回都没拉过不写 */
function promiseEndingText(s: LifeState): string {
  var all = promiseList(s);
  var made = 0, kept = 0;
  for (var i = 0; i < all.length; i++) {
    if (all[i].state === "kept") { made++; kept++; }
    else if (all[i].state === "missed" || all[i].state === "open") made++;
  }
  if (!made) return "";
  if (made === 1) return kept ? "两个人拉过一回钩，兑上了。\n" : "两个人拉过一回钩，没兑上。\n";
  if (kept === made) return "两个人拉过的" + promiseCount(made) + "钩，都兑上了。\n";
  if (!kept) return "两个人拉过" + promiseCount(made) + "钩，一回也没兑上。\n";
  return "两个人拉过" + promiseCount(made) + "钩，兑上了" + promiseCount(kept) + "。\n";
}

/** 内容修复（save.ts 的 lifeRepair）：还开着、伸着手的钩，内容里已经没有了：作罢，不抛错 */
function promiseRepair(s: LifeState, c: Content, notes: string[]): void {
  var all = promiseList(s);
  var list: PromiseEntry[] = [];
  var changed = false;
  for (var i = 0; i < all.length; i++) {
    var e = all[i];
    if ((e.state === "open" || e.state === "asked") && !promiseFind(c, e.id)) {
      notes.push("promise " + e.id + " 已不存在，作罢");
      list.push(promiseWith(e, "skipped"));
      changed = true;
    } else list.push(e);
  }
  if (changed) s.promises = list;
}
