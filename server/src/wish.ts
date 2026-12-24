// 心愿（content/wishes.yaml，设计说明见 docs/WISH.md）。纯函数，不依赖 Nakama。
//
// 七十岁那道关过完，纸带上原来写的是「往后没有非过不可的关了」，剩下的日子就没有东西可冲。
// 现实里退了休的人心里是有事的：小时候养过的那只鸽子、说好了一块儿去看的海、摆了半辈子没下完的那盘棋。
// 这里做的就是这个：
//   六十岁那天早上，每个人从这辈子留下的标记里得几桩心愿（wishSync）→ 去做那几样事，一段算一回（wishStep，world.ts 做完一件事时调）
//   → 做够了就了了：长卷上记一句、打标记 wish_<id>、心情好一截，和对门一块儿了的再记一段共同回忆 → 心里又冒出一桩，补到 most 桩为止。
//   人走的时候，了了几桩、哪桩没了，写进结局（wishEndingText）。
// 关口都过完以后，纸带上摆的就是心愿（wishTape → wishGoal，和关口共用 GoalView：一桩心愿一条线，单位是「回」）；
// 七十岁那道关还在前头的时候纸带照旧摆关口，心愿挂在 GoalView.wishes 上，点开纸带看得见。
// lifeGoal 不动（影子、机器人按它挑事做）：给人看的那一层走 wishTape。
//
// 抽哪几桩不吃随机数（按种子、角色、心愿 id 算一个定数排先后）：加了这个系统，原来每个种子的人生一步不差。
// 记在 Person.wishes（可选字段，用到时才建，旧存档没有也不用升版本：下一个早上补上）。
// 局面里的对象不就地加键（goja 宿主对象的规矩）：每回都是整条 p.wishes 换掉。

interface WishDef {
  id: string;
  /** 纸带上的线名：要去做的那件事 */
  title: string;
  /** 这一桩是从哪儿来的：这辈子留下的哪件事 */
  from: string;
  /** 身上有其中一个标记才会有这一桩；空的是谁都可能有的 */
  any: string[];
  /** 要和对门搭伴做才算（对门先走了以后，一个人做也算） */
  pair: boolean;
  /** 做这几样里的哪一样都算 */
  acts: string[];
  /** 去哪儿做 */
  where: string;
  /** 要几回（一段算一回） */
  need: number;
  /** 了了那天长卷上的一句 */
  done: string;
  /** pair 的：对门不在了，一个人了了的那一句 */
  alone: string | null;
  /** 人走的时候还没了：结局里的那半句 */
  left: string;
  /** 和对门一块儿了的，记进共同回忆的名字 */
  memory: string;
}

interface WishContent {
  fromAge: number;
  first: number;
  most: number;
  specific: number;
  mood: number;
  close: number;
  list: WishDef[];
}

/** 一桩心愿做到哪儿了。at：上一回是哪一段记的（turn × 10 + 段），同一段里做几回只记一回；done：了了那年几岁；alone：对门不在了，一个人了的；of：这一桩原来是谁的（TA 先走了，留下的那个接过来的） */
interface WishState { id: string; n: number; at?: number; done?: number; alone?: boolean; of?: Role }

interface Content { wishes?: WishContent }

interface Person {
  /** 心愿（wish.ts）：六十岁起才有。先后就是得来的先后 */
  wishes?: WishState[];
}

/** 长卷上的一条：new 是这一回新得的几桩；id 是了了的那桩，count 是 [了了几桩, 一共几桩] */
interface WishLogInfo { role: Role; id?: string; title?: string; alone?: boolean; count?: [number, number]; of?: Role; new?: { id: string; title: string; from: string }[] }

interface LogEntry { wish?: WishLogInfo }

interface GoalLine {
  /** 心愿的线：这一桩是从哪儿来的（点开纸带，线底下那句小字） */
  from?: string;
}

interface GoalView {
  /** 这一条纸带摆的是心愿，不是关口：没有「还有几个日子」，done 是了了几桩 */
  wish?: boolean;
  done?: number;
  /** 关口还在前头的时候，心愿挂在这儿（点开纸带看得见） */
  wishes?: GoalView;
}

interface DayGoal {
  /** 这一条说的是心愿：没有「还剩几个日子」 */
  wish?: boolean;
}

var WISH_PREFIX = "wish_";
var WISH_NUM = ["零", "一", "两", "三", "四", "五", "六", "七", "八", "九"];

function wishFind(c: Content, id: string): WishDef | null {
  var list = c.wishes ? c.wishes.list : [];
  for (var i = 0; i < list.length; i++) if (list[i].id === id) return list[i];
  return null;
}

/** 「三桩」「两桩」：十以内写汉字 */
function wishCount(n: number): string {
  return (n >= 0 && n < WISH_NUM.length ? WISH_NUM[n] : String(n)) + "桩";
}

/** 排先后用的定数：同一个种子、同一个人、同一桩心愿永远是同一个数。不动 s.rng */
function wishOrder(seed: number, role: Role, id: string): number {
  var str = String(seed) + ":" + role + ":" + id;
  var h = 7;
  for (var i = 0; i < str.length; i++) h = (h * 131 + str.charCodeAt(i)) % 1000003; // 一直在整数的安全范围里，哪个引擎算都一样
  return h;
}

/** 这个人还没有的心愿里，接下来该得的 n 桩。first：头一回（从这辈子里来的最多 specific 桩，至少带一桩和对门的） */
function wishPick(s: LifeState, c: Content, role: Role, n: number, first: boolean): WishDef[] {
  var W = c.wishes;
  if (!W || n <= 0 || !s.persons) return [];
  var p = s.persons[role];
  var have: { [id: string]: boolean } = {};
  for (var i = 0; i < (p.wishes || []).length; i++) have[p.wishes![i].id] = true;
  var own: WishDef[] = [], open: WishDef[] = [];
  for (var j = 0; j < W.list.length; j++) {
    var d = W.list[j];
    if (have[d.id] || (d.pair && !s.persons[lifeOther(role)].alive)) continue; // 对门走了：不再冒出要两个人做的
    if (!d.any.length) open.push(d);
    else if (d.any.some(function (f) { return p.flags.indexOf(f) >= 0; })) own.push(d);
  }
  var by = function (a: WishDef, b: WishDef) { return wishOrder(s.seed, role, a.id) - wishOrder(s.seed, role, b.id) || (a.id < b.id ? -1 : 1); };
  own.sort(by);
  open.sort(by);
  var out: WishDef[] = [];
  var take = function (d: WishDef | undefined) { if (d && out.indexOf(d) < 0 && out.length < n) out.push(d); };
  if (first) {
    for (var k = 0; k < own.length && k < W.specific; k++) take(own[k]);
    // 至少一桩是和对门的：后半生不是一个人的事
    if (!out.some(function (x) { return x.pair; }) && out.length < n) take(own.filter(function (x) { return x.pair; })[0] || open.filter(function (x) { return x.pair; })[0]);
    for (var o = 0; o < open.length; o++) take(open[o]);
    for (var r = 0; r < own.length; r++) take(own[r]);
  } else {
    // 了了一桩再冒出来的：先是这辈子留下的，没有了才是谁都有的
    for (var r2 = 0; r2 < own.length; r2++) take(own[r2]);
    for (var o2 = 0; o2 < open.length; o2++) take(open[o2]);
  }
  return out;
}

function wishNew(list: WishDef[]): { id: string; title: string; from: string }[] {
  return list.map(function (d) { return { id: d.id, title: d.title, from: d.from }; });
}

/**
 * 新的一天开张之前：到了岁数还没有心愿的人，得头一回那几桩。往 out 里放长卷（lifeEndDay 发出去）。
 * 旧存档里六十多岁的人没有 wishes：下一个早上在这儿补上
 */
function wishSync(s: LifeState, c: Content, out: LogEntry[]): void {
  var W = c.wishes;
  if (!W || !W.list.length || s.phase !== "life" || !s.persons) return;
  var age = lifeAgeAt(s.turn);
  if (age < W.fromAge) return;
  for (var i = 0; i < ROLES.length; i++) {
    var role = ROLES[i];
    var p = s.persons[role];
    if (p.alive && p.wishes) {
      var took = wishTake(s, c, role);
      if (took) out.push(took);
    }
    if (!p.alive || p.wishes) continue;
    var got = wishPick(s, c, role, W.first, true);
    p.wishes = got.map(function (d) { return { id: d.id, n: 0 }; });
    if (!got.length) continue;
    var e = lifeEntry(s, "wish", p.name + "心里还搁着" + wishCount(got.length) + "事。");
    e.wish = { role: role, new: wishNew(got), count: [0, got.length] };
    s.log.push(e);
    out.push(e);
  }
}

/**
 * TA 先走了，心里还有没了的：留下的那个人接过来一桩，只接一桩。挑做得最多的那桩（差得最少，TA 最惦记），一样多挑和自己的那桩。
 * 接着 TA 做到的地方往下做，不从头来。原来对门一走，剩下的日子一天只有一件小事；这是给那几天的
 */
function wishTake(s: LifeState, c: Content, role: Role): LogEntry | null {
  var p = s.persons![role], from = lifeOther(role), gone = s.persons![from];
  if (!p.alive || gone.alive || !p.wishes || !gone.wishes) return null;
  if (p.wishes.some(function (w) { return !!w.of; })) return null;
  var best: WishState | null = null, bd: WishDef | null = null;
  for (var i = 0; i < gone.wishes.length; i++) {
    var st = gone.wishes[i], d = wishFind(c, st.id);
    if (!d || st.done !== undefined || p.wishes.some(function (w) { return w.id === st.id; })) continue;
    if (!best || st.n > best.n || (st.n === best.n && d.pair && !bd!.pair)) { best = st; bd = d; }
  }
  if (!best || !bd) return null;
  p.wishes = p.wishes.concat([{ id: best.id, n: best.n, of: from }]);
  var e = lifeEntry(s, "wish", gone.name + "心里还搁着一桩事，" + p.name + "接过来了。");
  e.wish = { role: role, of: from, new: wishNew([bd]), count: [wishDone(p), p.wishes.length] };
  s.log.push(e);
  return e;
}

/**
 * 做完一件事（一回一回做的那一回、整段押上的那一段）：这件事算在哪桩心愿上就记一回，一段只记一回。
 * 够了就了了。返回挂到 did 上的飘字（tp 做到第几回、或者「等对门一块儿」 / tie 了了）和长卷；和心愿不相干返回 null
 */
function wishStep(s: LifeState, c: Content, role: Role, act: Action, together: boolean): { tie?: { f: string; l: string; k?: string }; tp?: [number, number, string]; logs: LogEntry[] } | null {
  var W = c.wishes;
  if (!W || !s.persons || !s.world) return null;
  var p = s.persons[role];
  if (!p.alive || !p.wishes || !p.wishes.length) return null;
  var other = s.persons[lifeOther(role)];
  var stamp = s.turn * 10 + s.world.slot;
  var age = lifeAgeAt(s.turn);
  var list: WishState[] = [];
  var out: { tie?: { f: string; l: string; k?: string }; tp?: [number, number, string]; logs: LogEntry[] } = { logs: [] };
  var hit = false;
  var waiting: [number, number, string] | null = null;
  var finished: WishDef[] = [], owed: { [id: string]: Role } = {};
  for (var i = 0; i < p.wishes.length; i++) {
    var st = p.wishes[i];
    var d = wishFind(c, st.id);
    if (!d || st.done !== undefined || d.acts.indexOf(act.id) < 0 || st.at === stamp) {
      list.push(st);
      continue;
    }
    if (d.pair && other.alive && !together) {
      // 这桩得两个人：一个人做了不算，头上飘一句，让人知道差的是对门（对门这一段后到，worldJoinLate 再补上）
      if (!waiting) waiting = [st.n, d.need, "等对门一块儿"];
      list.push(st);
      continue;
    }
    hit = true;
    var ns: WishState = { id: st.id, n: st.n + 1, at: stamp };
    if (st.of) ns.of = st.of;
    if (ns.n >= d.need) {
      ns.done = age;
      if (d.pair && !other.alive) ns.alone = true;
      finished.push(d);
      if (st.of) owed[d.id] = st.of;
    } else if (!out.tp) out.tp = [ns.n, d.need, "心愿"];
    list.push(ns);
  }
  if (!hit) return waiting ? { tp: waiting, logs: [] } : null;
  p.wishes = list;
  for (var f = 0; f < finished.length; f++) {
    var fd = finished[f];
    var alone = fd.pair && !other.alive;
    lifeAddFlags(p, [WISH_PREFIX + fd.id]);
    if (W.mood) lifeApplySelf(p, { mood: W.mood });
    if (fd.pair && !alone) {
      if (W.close) lifeApplyBond(s, c, { close: W.close });
      s.memories.push({ title: fd.memory, eventId: WISH_PREFIX + fd.id, turn: s.turn, age: age, vivid: 3 });
    }
    // 了了一桩，心里又冒出一桩（补到 most 桩为止）
    var more: WishDef[] = p.wishes.length < W.most && !owed[fd.id] ? wishPick(s, c, role, 1, false) : [];
    if (more.length) p.wishes = p.wishes.concat(more.map(function (m) { return { id: m.id, n: 0 }; }));
    var e = lifeEntry(s, "wish", alone && fd.alone ? fd.alone : fd.done);
    e.wish = { role: role, id: fd.id, title: fd.title, count: [wishDone(p), p.wishes.length] };
    if (alone) e.wish.alone = true;
    if (owed[fd.id]) e.wish.of = owed[fd.id];
    if (more.length) e.wish.new = wishNew(more);
    s.log.push(e);
    out.logs.push(e);
    out.tie = { f: WISH_PREFIX + fd.id, l: "了了一桩", k: "心愿" };
  }
  return out;
}

/** 这件事是不是算在这个人哪桩还没了的心愿上（电脑对门拿它决定陪不陪、去不去，pal.ts） */
function wishWants(s: LifeState, c: Content, role: Role, actId: string, pairOnly?: boolean): boolean {
  var ws = s.persons ? s.persons[role].wishes || [] : [];
  for (var i = 0; i < ws.length; i++) {
    if (ws[i].done !== undefined) continue;
    var d = wishFind(c, ws[i].id);
    if (d && (!pairOnly || d.pair) && d.acts.indexOf(actId) >= 0) return true;
  }
  return false;
}

/** 了了几桩 */
function wishDone(p: Person): number {
  var n = 0;
  for (var i = 0; i < (p.wishes || []).length; i++) if (p.wishes![i].done !== undefined) n++;
  return n;
}

/** 纸带上的心愿：一桩一条线，单位是「回」。没有心愿（没到岁数、内容里没写）返回 null */
function wishGoal(s: LifeState, c: Content, role: Role): GoalView | null {
  if (!c.wishes || !s.persons) return null;
  var p = s.persons[role];
  if (!p.alive || !p.wishes || !p.wishes.length) return null;
  var withOther = s.persons[lifeOther(role)].alive;
  var lines: GoalLine[] = [];
  for (var i = 0; i < p.wishes.length; i++) {
    var st = p.wishes[i];
    var d = wishFind(c, st.id);
    if (!d) continue; // 内容里删掉了的心愿：不摆（存档里留着，不碍事）
    var gl: GoalLine = { id: st.id, text: d.title, by: (d.pair && withOther ? "和对门 · " : "") + d.where, unit: "回", have: Math.min(st.n, d.need), need: d.need, ok: st.done !== undefined };
    gl.from = d.from;
    lines.push(gl);
  }
  if (!lines.length) return null;
  return { id: "wish", title: "心愿", age: lifeAgeAt(s.turn), turns: 0, lines: lines, wish: true, done: wishDone(p) };
}

/**
 * 纸带上摆什么（发给客户端的 goals、收工页的 goal）：下一道关；关口都过完了就是心愿。
 * 关口还在前头的时候，心愿挂在那道关的 wishes 上。
 * 影子、机器人照旧只认关口（lifeGoal）：它们按关口的线挑事做，心愿是给人的
 */
function wishTape(s: LifeState, c: Content, role: Role): GoalView | null {
  var gate = lifeGoal(s, c, role);
  var wish = wishGoal(s, c, role);
  if (!gate) return wish;
  if (wish) gate.wishes = wish;
  return gate;
}

/** 结局里的那一段：每个人了了几桩、哪桩没了。没有心愿的人（没活到那个岁数）不写 */
function wishEndingText(s: LifeState, c: Content): string {
  if (!c.wishes || !s.persons) return "";
  var out = "";
  for (var r = 0; r < ROLES.length; r++) {
    var p = s.persons[ROLES[r]];
    if (!p.wishes || !p.wishes.length) continue;
    var left: string[] = [], took = "";
    var total = 0;
    var heir = s.persons[lifeOther(ROLES[r])];
    for (var i = 0; i < p.wishes.length; i++) {
      var d = wishFind(c, p.wishes[i].id);
      if (!d || p.wishes[i].of) continue; // 接过来的那桩算在原来那个人头上
      total++;
      if (p.wishes[i].done !== undefined) continue;
      var id = p.wishes[i].id;
      if ((heir.wishes || []).some(function (w) { return w.id === id && !!w.of && w.done !== undefined; })) took = d.title;
      else left.push(d.left);
    }
    if (!total) continue;
    var done = total - left.length - (took ? 1 : 0);
    if (took) {
      out += p.name + "心里的" + wishCount(total) + "事，" + (done ? "了了" + wishCount(done) + "。" : "都没来得及。") + (left.length ? left.join("；") + "。" : "");
      out += "「" + took + "」那一桩，是" + heir.name + "替着了了的。\n";
      continue;
    }
    if (!left.length) out += p.name + "心里的" + wishCount(total) + "事，都了了。\n";
    else if (!done) out += p.name + "心里搁着" + wishCount(total) + "事，都没来得及。" + left.join("；") + "。\n";
    else out += p.name + "心里的" + wishCount(total) + "事，了了" + wishCount(done) + "。" + left.join("；") + "。\n";
  }
  return out;
}
