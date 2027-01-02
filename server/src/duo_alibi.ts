// 双人戏「串供」（一辈子五场）：大人把两个人叫到两间屋分开问，三个问题，口供得对上。规矩和底子见 duo.ts，题目和收尾在 content/duo.yaml 的 alibi。
//
// 一场四步：
//   蹲一块儿对词儿  各自趴门缝听见一道题，只写在自己屏幕上：不说出来，TA 就不知道。第三道谁也没听见。两个人都说「走吧」才进去
//   分开问          两边同时问同一道，三张纸片挑一张，说出去收不回来。看不见 TA 答了什么，只知道答了没有
//   咳嗽            点一下咳一声，TA 那边听得见、手机震一下。第几张就咳几声，这个游戏里不教。一阵算一回：
//                   头一回没人理，第二回大人问「嗓子怎么了」，第三回端来一杯水，从此咳不成了
//   对口供          各翻各的那张。对上了盖印，没对上大人念出来
// 没有要赢的：一句没对上的那种写得最好笑，亲近也给得最多。
//
// 上一世问过的（d.again）：先抽没问过的题；谁也没听见的那第三道，门缝里塞着一张旧纸条，先蹲下的那个捡着了，得说给 TA 听。
//
// 存的是「说了哪一张」，不是字：青说「我踢的」和梅说「小满踢的」是同一张（纸片的 of），两块屏幕上先后一样，咳几声两边数得到一块儿。
// 两边答的只在自己翻开以后才发给对方（alibiFull、{ row }），不从别处漏。
//
// 老了那一场的题从这一世里现取：头一回见面在哪儿、谁打的手电……演过的才问。七岁那场要是演过，最后一道就是当年那道原题。

/** 一阵咳嗽：隔这么久再咳算另一阵；一阵最多几声 */
var ALIBI_BREATH = 1.8;
var ALIBI_COUGHS = 6;
/** 两边都答了多久换下一题；一题翻完多久翻下一题；末一题翻完停多久；半天不翻，多久替他翻开 */
var ALIBI_NEXT = 1.5;
var ALIBI_ROW = 3.4;
var ALIBI_END = 3.6;
var ALIBI_FLIP = 9;
/** 商量不催：蹲着多久没动静、一道题多久两边都没答，才开始算「半天不动」 */
var ALIBI_TALK = 120;
var ALIBI_THINK = 60;
var ALIBI_ASKS = 3;

/** 一张纸片：一句话，或者说的是谁（me 是本人怎么说，ta 是对方怎么说，里头的 {ta} 是 of 的名字） */
type AlibiSlip = string | { of: Role; me: string; ta: string };
interface AlibiAsk {
  id: string;
  must?: boolean;
  q: string;
  slips: AlibiSlip[];
  odd: string;
  mine?: string;
  blame?: string;
  /** 老了又问一回的那道：小时候各说的哪一句 */
  then?: { [R in Role]: string };
}
interface AlibiRecall { id: string; q: string; scene?: string; event?: string; slips?: AlibiSlip[] }
interface AlibiCase {
  who: { [R in Role]: string };
  room: string;
  hear: string;
  even: string[];
  sus: string[];
  odd?: string;
  asks: AlibiAsk[];
  recall: AlibiRecall[];
  outs: { [out: string]: DuoOut };
}
interface DuoSceneContent { cases?: { [eventId: string]: AlibiCase } }

interface AlibiCough {
  /** 这一阵几声、最后一声什么时候、咳在第几题上；这一场一共几阵 */
  n: number;
  at: number;
  q: number;
  used: number;
  /** 一共咳了几声（记进长卷） */
  all: number;
}
/** 替着答的那个打算怎么办：lead 是它先咳给你听，at 是想多久，pick 是它看中的那张 */
interface AlibiPlan { lead: boolean; at: number; pick: number; next: number }
interface AlibiState {
  phase: "huddle" | "ask" | "match" | "end";
  since: number;
  asks: AlibiAsk[];
  /** 问到（翻到）第几道 */
  n: number;
  /** 各自趴门缝听见的是第几道 */
  heard: { [R in Role]: number };
  /** 对词儿的时候说好的那张（只有对面是替着动的才用得着：真人自己开口说） */
  told: { [R in Role]?: number };
  go: { [R in Role]?: number };
  ans: { [R in Role]: number[] };
  ansAt: { [R in Role]: number };
  cough: { [R in Role]: AlibiCough };
  /** 翻开了几张 */
  flip: { [R in Role]: number };
  /** 对上了几句（大人那三句按先后用） */
  hits: number;
  plan: { [R in Role]?: AlibiPlan };
}
interface DuoState { alibi?: AlibiState }

var ALIBI_WEATHER: { [season: string]: string } = { spring: "刚开春", summer: "大热天", autumn: "秋天", winter: "大冷天" };
/** 「头一回见面在哪儿」拿来凑数的几处 */
var ALIBI_PLACES = ["street", "river", "market", "primary", "building", "park"];

function alibiCase(c: Content, d: DuoState): AlibiCase {
  return c.duo!.alibi.cases![d.event!];
}

/** 这张纸片从 r 嘴里说出来是哪几个字；r 是 null 就是旁人转述 */
function alibiSay(s: LifeState, x: AlibiSlip, r: Role | null): string {
  if (typeof x === "string") return x;
  return x.of === r ? x.me : duetFill(x.ta, { ta: s.persons![x.of].name });
}

/** 抽一张，从牌里拿走 */
function alibiDraw<T>(s: LifeState, from: T[]): T {
  return from.splice(Math.floor(lifeRand(s) * from.length), 1)[0];
}

/** 抽 n 道：上几世没问过的先来；都问过了，挑隔得最久的 */
function alibiFresh<T extends { id: string }>(s: LifeState, asked: { [ask: string]: number }, list: T[], n: number): T[] {
  var pool = list.slice(), out: T[] = [], late = function (a: T) { return asked[a.id] ? 1 / asked[a.id] : 0; };
  while (out.length < n && pool.length) {
    var best = Math.min.apply(null, pool.map(late)), x = alibiDraw(s, pool.filter(function (a) { return late(a) === best; }));
    out.push(x);
    pool = pool.filter(function (a) { return a !== x; });
  }
  return out;
}

/** 三个里头有一个是真的，别的凑数；按 order 里的先后摆，不露哪个是真的 */
function alibiAmong(s: LifeState, truth: string, order: string[]): string[] {
  var rest = order.filter(function (x) { return x !== truth; });
  var three = [truth, alibiDraw(s, rest), alibiDraw(s, rest)];
  return order.concat(order.indexOf(truth) < 0 ? [truth] : []).filter(function (x) { return three.indexOf(x) >= 0; });
}

/** 老了那场的题：这一世真过过的才问 */
function alibiRecall(s: LifeState, c: Content, k: AlibiCase, asked: { [ask: string]: number }): AlibiAsk[] {
  var asks: AlibiAsk[] = [], last: AlibiAsk | null = null;
  var first: LogEntry | null = null as LogEntry | null, played: { [scene: string]: boolean } = {}, kicked: { [id: string]: LogEntry } = {};
  for (var i = 0; i < s.log.length; i++) {
    var e = s.log[i];
    if (e.kind !== "mirror") continue;
    if (!first) first = e;
    if (e.duo) { played[e.duo.scene] = true; if (e.duo.scene === "alibi" && e.events.qing) kicked[e.events.qing!] = e; }
  }
  for (var j = 0; j < k.recall.length; j++) {
    var a = k.recall[j];
    if (a.scene) {
      if (played[a.scene]) asks.push({ id: a.id, q: a.q, slips: a.slips!, odd: k.odd! });
    } else if (a.id === "kick") {
      var was = kicked[a.event || ""], old = was && was.duo!.keep, from = c.duo!.alibi.cases![a.event!];
      var row = old && old.rows ? old.rows.filter(function (x: any) { return x.id === "kick"; })[0] : null;
      var ask = from ? from.asks.filter(function (x) { return x.id === "kick"; })[0] : null;
      if (row && ask) last = { id: a.id, q: a.q, slips: ask.slips, odd: k.odd!, then: row.a };
    } else if (first) {
      if (a.id === "season") {
        var sea = lifeTimeAt(first.turn).season;
        if (sea) asks.push({ id: a.id, q: a.q, slips: alibiAmong(s, ALIBI_WEATHER[sea], ["spring", "summer", "autumn", "winter"].map(function (x) { return ALIBI_WEATHER[x]; })), odd: k.odd! });
      } else {
        var id = first.events.qing || "", ev = lifeHasEvent(c, id) ? lifeFindEvent(c, id) : null;
        var at = ev && ev.where ? lifeAt(lifeMapIndex(c).zones, ev.where).scene : "street";
        var name = function (x: string) { return lifeAt(lifeMapIndex(c).scenes, x).name; };
        asks.push({ id: a.id, q: a.q, slips: alibiAmong(s, name(at), ALIBI_PLACES.map(name)), odd: k.odd! });
      }
    }
  }
  if (last && asked.kick === 1) last = null; // 上一世刚问过这一道
  var out = alibiFresh(s, asked, asks, ALIBI_ASKS - (last ? 1 : 0));
  if (last) out.push(last);
  // 长卷里翻不出三件的（老存档）：拿头一场题库里不说谁的那几道凑
  var spare = c.duo!.alibi.cases![Object.keys(c.duo!.alibi.cases!)[0]].asks.filter(function (x) { return !x.mine; });
  while (out.length < ALIBI_ASKS) out.push(alibiDraw(s, spare));
  return out;
}

/** 这一场问哪三道：非问不可的那道，别的抽；上一世问过的都让开。摆在第几道不一定 */
function alibiPick(s: LifeState, c: Content, k: AlibiCase, asked: { [ask: string]: number }): AlibiAsk[] {
  if (k.recall.length) return alibiRecall(s, c, k, asked);
  var must = k.asks.filter(function (a) { return a.must && !asked[a.id]; }), rest = k.asks.filter(function (a) { return must.indexOf(a) < 0; });
  var out = must.concat(alibiFresh(s, asked, rest, ALIBI_ASKS - must.length));
  var mixed: AlibiAsk[] = [];
  while (out.length) mixed.push(alibiDraw(s, out));
  return mixed;
}

var DUO_ALIBI: DuoScene = {
  open: function (s, c, d) {
    var none = function (): AlibiCough { return { n: 0, at: -9, q: -1, used: 0, all: 0 }; };
    d.alibi = {
      phase: "huddle", since: 0, asks: alibiPick(s, c, alibiCase(c, d), againAsked(s, d.event!)), n: 0,
      heard: { qing: d.lead === "qing" ? 0 : 1, mei: d.lead === "mei" ? 0 : 1 }, told: {}, go: {},
      ans: { qing: [], mei: [] }, ansAt: { qing: 0, mei: 0 }, cough: { qing: none(), mei: none() }, flip: { qing: 0, mei: 0 }, hits: 0, plan: {},
    };
  },

  input: function (s, c, d, role, body, out) {
    var w = d.alibi!;
    if (body.cough) alibiCough(s, c, d, w, role, out);
    if (body.go && w.phase === "huddle") alibiGo(s, c, d, w, role, out);
    if (typeof body.tell === "number" && w.phase === "huddle" && d.auto[lifeOther(role)] && alibiIs(w, w.heard[role], body.tell)) w.told[role] = body.tell;
    if (typeof body.say === "number" && w.phase === "ask") alibiAnswer(d, w, role, body.say, out);
    if (body.flip && w.phase === "match") alibiFlip(s, c, d, w, role, out);
  },

  step: function (s, c, d, dt, out) {
    var w = d.alibi!, t = d.clock - w.since;
    for (var i = 0; i < ROLES.length; i++) if (d.auto[ROLES[i]]) alibiAuto(s, c, d, w, ROLES[i], out);
    if (w.phase === "ask" && w.ans.qing.length > w.n && w.ans.mei.length > w.n && d.clock - Math.max(w.ansAt.qing, w.ansAt.mei) > ALIBI_NEXT) {
      if (w.n + 1 < w.asks.length) { w.n++; alibiAskStart(s, d, w); } else { w.phase = "match"; w.n = 0; }
      w.since = d.clock;
      duoTellFull(s, c, d, out);
    } else if (w.phase === "match") {
      var open = w.flip.qing > w.n && w.flip.mei > w.n;
      if (!open) {
        for (var j = 0; j < ROLES.length; j++) if (t > (d.auto[ROLES[j]] ? 1.1 : ALIBI_FLIP)) alibiFlip(s, c, d, w, ROLES[j], out);
      } else if (t > ALIBI_ROW) {
        w.since = d.clock;
        if (w.n + 1 < w.asks.length) { w.n++; duoTell(d, null, { next: w.n }, out); } else { w.phase = "end"; duoTell(d, null, { how: alibiHow(w) }, out); }
      }
    }
    return w.phase === "end" && d.clock - w.since > ALIBI_END ? alibiHow(w) : null;
  },

  full: function (s, c, d, role) {
    var w = d.alibi!, k = alibiCase(c, d), o = lifeOther(role);
    var f: any = {
      phase: w.phase, event: d.event, room: k.room, who: k.who, all: w.asks.length, n: w.n,
      wet: w.cough[role].used >= 3, coughs: w.cough[role].used, go: { qing: w.go.qing !== undefined, mei: w.go.mei !== undefined },
    };
    var slips = function (n: number) { return w.asks[n].slips.map(function (x) { return alibiSay(s, x, role); }); };
    if (w.phase === "huddle") {
      f.hear = k.hear;
      f.heard = w.asks[w.heard[role]].q;
      if (d.again && role === d.lead) f.found = w.asks[2].q; // 旧纸条上写着的
      // 对面是替着动的，没法开口跟它说：自己听见的那道，就说哪张，点给它看；它也说一声它听见的
      if (d.auto[o]) { f.plan = slips(w.heard[role]); f.told = w.told[role] === undefined ? -1 : w.told[role]; f.says = alibiPalSays(s, w, o); }
    }
    if (w.phase === "ask") {
      f.q = w.asks[w.n].q;
      f.slips = slips(w.n);
      f.mine = w.ans[role].length > w.n ? w.ans[role][w.n] : -1;
      f.done = { qing: w.ans.qing.length > w.n, mei: w.ans.mei.length > w.n };
    }
    if (w.phase === "match" || w.phase === "end") {
      f.qs = w.asks.map(function (a) { return a.q; });
      f.mine = w.asks.map(function (a, n) { return alibiSay(s, a.slips[w.ans[role][n]], role); });
      f.rows = w.asks.map(function (a, n) { return alibiRow(s, c, d, w, n); });
      if (w.phase === "end") f.how = alibiHow(w);
    }
    return f;
  },

  owes: function (d, role) {
    var w = d.alibi!, o = lifeOther(role), t = d.clock - w.since;
    if (w.phase === "huddle") return w.go[role] !== undefined ? 0 : w.go[o] !== undefined ? d.clock - w.go[o]! : Math.max(0, t - ALIBI_TALK);
    if (w.phase !== "ask" || w.ans[role].length > w.n) return 0;
    return w.ans[o].length > w.n ? d.clock - w.ansAt[o] : Math.max(0, t - ALIBI_THINK);
  },

  dice: function (s, c, d) {
    var w = d.alibi!;
    for (var n = 0; n < w.asks.length; n++) {
      for (var i = 0; i < ROLES.length; i++) {
        var r = ROLES[i], o = lifeOther(r);
        if (w.ans[r].length <= n) w.ans[r].push(w.ans[o].length > n ? alibiGuess(s, w.ans[o][n]) : Math.floor(lifeRand(s) * 3));
      }
    }
    w.phase = "end";
    w.flip = { qing: w.asks.length, mei: w.asks.length };
    return alibiHow(w);
  },

  keep: function (s, c, d) {
    var w = d.alibi!;
    var rows = w.asks.map(function (a, n) {
      var say = function (r: Role) { return alibiSay(s, a.slips[w.ans[r][n]], null); };      // 并排写着，都叫名字：两个「我说的」不是一回事
      var row: any = { id: a.id, q: a.q, a: { qing: say("qing"), mei: say("mei") }, same: alibiSame(w, n) };
      if (a.then) row.then = a.then;
      return row;
    });
    return { keep: { event: d.event, rows: rows, coughs: { qing: w.cough.qing.all, mei: w.cough.mei.all } }, words: {} };
  },
};

function alibiIs(w: AlibiState, n: number, i: number): boolean {
  return i >= 0 && i < w.asks[n].slips.length && i === Math.floor(i);
}

function alibiSame(w: AlibiState, n: number): boolean {
  return w.ans.qing[n] === w.ans.mei[n];
}

function alibiHow(w: AlibiState): string {
  var hit = 0;
  for (var n = 0; n < w.asks.length; n++) if (alibiSame(w, n)) hit++;
  return hit >= w.asks.length ? "all" : hit === 0 ? "none" : hit === 1 ? "one" : "two";
}

/** 「走吧」。两个人都说了才进去 */
function alibiGo(s: LifeState, c: Content, d: DuoState, w: AlibiState, r: Role, out: DuoMsg[]) {
  if (w.go[r] !== undefined) return;
  w.go[r] = d.clock;
  duoTell(d, null, { go: r }, out);
  if (w.go[lifeOther(r)] === undefined) return;
  w.phase = "ask";
  w.since = d.clock;
  for (var i = 0; i < ROLES.length; i++) w.cough[ROLES[i]].n = 0; // 楼道里咳的不算数，那是在对暗号
  alibiAskStart(s, d, w);
  duoTellFull(s, c, d, out);
}

function alibiAnswer(d: DuoState, w: AlibiState, r: Role, i: number, out: DuoMsg[]) {
  if (w.ans[r].length > w.n || !alibiIs(w, w.n, i)) return; // 说出去的话收不回来
  w.ans[r].push(i);
  w.ansAt[r] = d.clock;
  duoTell(d, null, { ans: r }, out);
}

function alibiCough(s: LifeState, c: Content, d: DuoState, w: AlibiState, r: Role, out: DuoMsg[]) {
  if (w.phase !== "huddle" && w.phase !== "ask") return;
  var k = w.cough[r], asking = w.phase === "ask", fresh = d.clock - k.at > ALIBI_BREATH || (asking && k.q !== w.n);
  if (asking && k.used >= 3) return;
  if (fresh) {
    k.n = 0;
    k.q = asking ? w.n : -1;
    if (asking && ++k.used >= 2) {
      duoTell(d, null, { sus: k.used - 1, r: r, line: alibiCase(c, d).sus[k.used - 2] }, out);
      if (k.used >= 3) return; // 水端来了，这一声咽回去了
    }
  }
  k.at = d.clock;
  if (k.n >= ALIBI_COUGHS) return;
  k.n++;
  k.all++;
  duoTell(d, null, { cough: k.n, r: r }, out);
}

/** 翻开自己那张 */
function alibiFlip(s: LifeState, c: Content, d: DuoState, w: AlibiState, r: Role, out: DuoMsg[]) {
  if (w.flip[r] > w.n) return;
  w.flip[r] = w.n + 1;
  if (w.flip[lifeOther(r)] > w.n) {
    w.since = d.clock;
    if (alibiSame(w, w.n)) w.hits++;
  }
  duoTell(d, null, { row: w.n, by: r, now: alibiRow(s, c, d, w, w.n) }, out);
}

/** 对口供的一行：翻开了的才有字；两张都翻开了，才有对没对上、大人说什么 */
function alibiRow(s: LifeState, c: Content, d: DuoState, w: AlibiState, n: number): any {
  var a = w.asks[n], row: any = { a: {} };
  for (var i = 0; i < ROLES.length; i++) if (w.flip[ROLES[i]] > n) row.a[ROLES[i]] = alibiSay(s, a.slips[w.ans[ROLES[i]][n]], ROLES[i]);
  if (w.flip.qing <= n || w.flip.mei <= n) return row;
  row.same = alibiSame(w, n);
  if (typeof a.slips[0] !== "string") row.named = { qing: alibiSay(s, a.slips[w.ans.qing[n]], null), mei: alibiSay(s, a.slips[w.ans.mei[n]], null) };
  var hit = 0;
  for (var j = 0; j <= n; j++) if (alibiSame(w, j)) hit++;
  var self = function (r: Role) { var x = a.slips[w.ans[r][n]]; return typeof x === "string" ? null : x.of === r; };
  row.line = row.same ? alibiCase(c, d).even[hit - 1] : self("qing") && self("mei") && a.mine ? a.mine : self("qing") === false && self("mei") === false && a.blame ? a.blame : a.odd;
  if (a.then) row.then = a.then;
  return row;
}

// ---------- 替着答的那个（电脑对门、影子） ----------

/** 知道对面说了哪张，自己说哪张：跟到一块儿的机会看默契 */
function alibiGuess(s: LifeState, theirs: number): number {
  return lifeRand(s) < 0.35 + s.bond.sync / 200 ? theirs : (theirs + 1 + Math.floor(lifeRand(s) * 2)) % 3;
}

function alibiAskStart(s: LifeState, d: DuoState, w: AlibiState) {
  for (var i = 0; i < ROLES.length; i++) {
    var r = ROLES[i];
    if (!d.auto[r]) continue;
    w.plan[r] = { lead: w.cough[r].used < 2 && lifeRand(s) < 0.4, at: 1.6 + 2.2 * lifeRand(s), pick: Math.floor(lifeRand(s) * 3), next: 0 };
  }
}

/** 它趴门缝听见的那道，跟你说一声；说好了就照着说 */
function alibiPalSays(s: LifeState, w: AlibiState, r: Role): any {
  var i = w.told[r];
  return i === undefined ? null : { q: w.asks[w.heard[r]].q, slip: alibiSay(s, w.asks[w.heard[r]].slips[i], lifeOther(r)) };
}

function alibiAuto(s: LifeState, c: Content, d: DuoState, w: AlibiState, r: Role, out: DuoMsg[]) {
  var o = lifeOther(r), t = d.clock - w.since;
  if (w.phase === "huddle") {
    if (w.told[r] === undefined && t > 2.4) { w.told[r] = Math.floor(lifeRand(s) * 3); duoTell(d, o, { says: alibiPalSays(s, w, r) }, out); }
    if (w.go[o] !== undefined && d.clock - w.go[o]! > 0.9) alibiGo(s, c, d, w, r, out);
    return;
  }
  if (w.phase !== "ask" || w.ans[r].length > w.n) return;
  var p = w.plan[r];
  if (!p) { alibiAskStart(s, d, w); p = w.plan[r]!; } // 半道才接过来的手
  var told = w.heard[r] === w.n ? w.told[r] : w.heard[o] === w.n ? w.told[o] : undefined;
  var ear = w.cough[o], heard = ear.q === w.n ? ear.n : 0, mine = w.cough[r];
  if (told !== undefined) {
    if (t > p.at) alibiAnswer(d, w, r, lifeRand(s) < 0.88 ? told : alibiGuess(s, told), out);
  } else if (heard > 0) { // 听见你咳了：等你咳完，数着来
    if (d.clock - ear.at > 1.3) alibiAnswer(d, w, r, heard <= 3 ? heard - 1 : p.pick, out);
  } else if (p.lead && w.ans[o].length <= w.n) { // 它先咳给你听
    if (t < p.at || d.clock < p.next) return;
    if (mine.q === w.n && mine.n > p.pick) { alibiAnswer(d, w, r, p.pick, out); return; }
    alibiCough(s, c, d, w, r, out);
    p.next = d.clock + (mine.n > p.pick ? 1.4 : 0.55);
  } else if (w.ans[o].length > w.n) {
    if (d.clock - w.ansAt[o] > p.at * 0.7) alibiAnswer(d, w, r, alibiGuess(s, w.ans[o][w.n]), out);
  } else if (t > 18) alibiAnswer(d, w, r, p.pick, out);
}
