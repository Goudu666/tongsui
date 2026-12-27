// 十级往上，一层功夫一样新的（docs/PURSUITS.md 3j，字在 content/pursuits/master.yaml）：
// 第一层有人来跟着学，一步一步教到出师；第二层有人点名来要一件；第三层街上管这一手叫个名字。
// 三样都不用动手：来问一句，点一下，手上的活照做，一轮一轮就教出来、交出去了。没点着做的那位（self）不来找。掷骰子用 aimHash，不另存。

interface MasterKid { id: string; name: string; come: string; steps: string[]; show: string; kind: string; firm: string; later: string[] }
interface MasterOrder { ask: string; title: string; text: string }
interface PursuitContent {
  master: { pace: { steps: number[]; out: number; rest: number; no: number; order: number; again: number }; kids: MasterKid[]; styles: { [line: string]: string[] }; orders: { [line: string]: MasterOrder[] } };
}

/** 一样爱好十级往上的事。n 是上了头一层以后做了几轮 */
interface MasterOne {
  n: number;
  /** 正跟着学的：n 学了几轮，k 走到第几步，how 头一件拿来的时候怎么说的 */
  kid?: { id: string; n: number; k: number; how?: "kind" | "firm" };
  /** 做到第几轮以后再有人来 */
  next?: number;
  /** 没收过几回：没收的那位先不来，换下一个人 */
  no?: number;
  /** 正做着的点名那件：第几件，还要几轮 */
  order?: { i: number; left: number };
  /** 做到第几轮以后再有人点名，交过几件 */
  nextOrder?: number;
  given?: number;
  /** 街上管这一手叫什么 */
  style?: string;
}
interface MasterSide {
  p: { [pursuit: string]: MasterOne };
  /** 出师了的：[谁, 学的哪样, 那年几岁] */
  out: [string, string, number][];
}
interface LifeState { master?: { [r in Role]: MasterSide } }

/** 几岁起才有人来跟着学 */
var MASTER_AGE = 16;
var MASTER_XP = 14;

function masterSide(s: LifeState, role: Role): MasterSide | null { return s.master ? s.master[role] : null; }

/** 街上那位正做着的是哪样，几层功夫了。没到头一层、上班、串门的不算 */
function masterNow(s: LifeState, c: Content, role: Role): { def: PursuitDef; ring: number } | null {
  var d = s.free && s.free.who[role], def = d ? pursuitFind(c, d.id) : null, p = s.persons![role];
  if (!d || d.self || d.hear || !def || !masterLines(c, def) || lifeAgeAt(s.turn) < MASTER_AGE) return null;
  var e = pursuitOf(p, def.id), ring = e ? pursuitRing(c, e) : 0;
  return ring > 0 ? { def: def, ring: ring } : null;
}

/** 这样爱好点名来要的那几件。没写的（上班、串门）不归这儿 */
function masterLines(c: Content, def: PursuitDef): MasterOrder[] | null {
  var o = c.pursuits!.master.orders;
  return o[def.id] || o[def.line] || null;
}

function masterKid(c: Content, id: string): MasterKid | null { return c.pursuits!.master.kids.filter(function (k) { return k.id === id; })[0] || null; }

/** 下一个来的是谁：两个人教过的、正教着的都不算 */
function masterNext(s: LifeState, c: Content, role: Role, pid: string): MasterKid | null {
  var used: { [id: string]: boolean } = {};
  ROLES.forEach(function (r) {
    var m = masterSide(s, r);
    if (!m) return;
    m.out.forEach(function (x) { used[x[0]] = true; });
    for (var k in m.p) if (m.p[k].kid) used[m.p[k].kid!.id] = true;
  });
  var can = c.pursuits!.master.kids.filter(function (k) { return !used[k.id]; });
  var m = masterSide(s, role), no = (m && m.p[pid] && m.p[pid].no) || 0;
  return can.length ? can[(aimHash(s.seed + role + pid + can.length) + no) % can.length] : null;
}

/** 点名的第 i 件，空都填好了：来问的时候和交出去的时候是同一个人 */
function masterOrder(s: LifeState, c: Content, role: Role, def: PursuitDef, i: number): MasterOrder {
  var list = masterLines(c, def)!, o = list[(aimHash(s.seed + role + def.id) + i) % list.length];
  var fill = function (t: string) { return varyFill(s, c, role, { id: "order_" + def.id, vary: true } as PursuitMake, i, t); };
  return { ask: fill(o.ask), title: fill(o.title), text: fill(o.text) };
}

/** 两个名字里认一个 */
function masterStyles(s: LifeState, c: Content, role: Role, def: PursuitDef): [string, string] {
  var list = c.pursuits!.master.styles[def.line], at = aimHash(s.seed + def.id + (role === "qing" ? 0 : 1));
  return [list[at % list.length], list[(at + 1 + (at >>> 8) % (list.length - 1)) % list.length]];
}

function masterAsks(s: LifeState, c: Content, role: Role): FreeAskDef[] {
  var at = masterNow(s, c, role), m = masterSide(s, role), M = c.pursuits!.master, one = at && m && m.p[at.def.id];
  if (!at || !one) return [];
  if (at.ring >= 3 && !one.style) {
    var two = masterStyles(s, c, role, at.def);
    return [{ id: "ms_style", now: true, text: "街上给你这一手" + at.def.name + "起了两个叫法。认哪个？", options: two.map(function (x) { return { label: x, text: "往后街上就这么叫了：" + x + "。", mood: 8, spark: true }; }) }];
  }
  var kid = one.kid && masterKid(c, one.kid.id);
  if (kid && one.kid!.k === M.pace.steps.length - 1 && one.kid!.n >= M.pace.steps[one.kid!.k]) {
    return [{ id: "ms_show", now: true, text: kid.show, options: [{ label: "先夸一句", text: kid.name + "没绷住，笑了半天。", mood: 6 }, { label: "挑一处毛病", text: kid.name + "记下来了，写得很用力。", xp: MASTER_XP }] }];
  }
  // 点名的和来学的轮着来：交出去的不比教出来的多，先问点名的
  if (at.ring >= 2 && !one.order && one.n >= (one.nextOrder || 0) && (one.kid || (one.given || 0) <= m!.out.length)) {
    var i = one.given || 0, o = masterOrder(s, c, role, at.def, i);
    return [{ id: "ms_order_" + at.def.id + i, now: true, text: o.ask, options: [{ label: "接了", text: "说好了，做着手上的，顺手就给办了。", mood: 3 }, { label: "推了", text: "说过一阵再来。你接着做手上的。", xp: 6 }] }];
  }
  if (!one.kid && one.n >= (one.next || 0)) {
    var come = masterNext(s, c, role, at.def.id);
    if (come) return [{ id: "ms_kid", now: true, text: come.come, options: [{ label: "收下", text: come.name + "坐到边上来了。", mood: 5 }, { label: "先不收", text: come.name + "说过一阵再来问。", xp: 5 }] }];
  }
  return [];
}

function masterPicked(s: LifeState, c: Content, role: Role, id: string, i: number): void {
  var at = masterNow(s, c, role), m = masterSide(s, role), one = at && m && m.p[at.def.id], pace = c.pursuits!.master.pace;
  if (!at || !one) return;
  if (id === "ms_style") { one.style = masterStyles(s, c, role, at.def)[i]; return; }
  if (id === "ms_show") { if (one.kid) { one.kid.how = i ? "firm" : "kind"; one.kid.k++; } return; }
  if (id === "ms_kid") {
    var come = masterNext(s, c, role, at.def.id);
    if (i === 0 && come && !one.kid) one.kid = { id: come.id, n: 0, k: 0 };
    else { one.next = one.n + pace.no; one.no = (one.no || 0) + 1; }
    return;
  }
  if (id.indexOf("ms_order_") !== 0) return;
  if (i === 0) one.order = { i: one.given || 0, left: pace.order };
  else { one.given = (one.given || 0) + 1; one.nextOrder = one.n + pace.again; }
}

/** 过了一轮：跟着学的往前走一步，点名的那件少一轮。这一轮已经出了别的，就等下一轮再说 */
function masterRound(x: PartRound): LogEntry[] {
  var s = x.s, c = x.c, at = masterNow(s, c, x.role), pace = c.pursuits!.master.pace;
  if (x.self || !at || at.def.id !== x.def.id) return [];
  if (!s.master) s.master = { qing: { p: {}, out: [] }, mei: { p: {}, out: [] } };
  var m = s.master[x.role], one = m.p[at.def.id] || (m.p[at.def.id] = { n: 0 }), t = x.t, p = s.persons![x.role];
  one.n++;
  if (one.kid) one.kid.n++;
  if (one.order && one.order.left > 0) one.order.left--;
  if (t.made) return [];
  if (one.order && one.order.left <= 0) {
    var o = masterOrder(s, c, x.role, at.def, one.order.i), q = Math.round(lifeClamp(70 + Math.min(at.ring, 12) + freeRand(s) * 18, 5, 100));
    var last = s.works && s.works.length ? s.works[s.works.length - 1].id : 0;
    pursuitKeep(s, c, { id: last + 1, p: at.def.id, m: "", by: x.role, with: false, age: lifeAgeAt(s.turn), turn: s.turn, title: o.title, q: q, at: "" });
    t.made = { title: o.title, text: o.text, q: q, with: false, head: "点名要的", rate: Math.round(lifeClamp(q / 20, 1, 5)) };
    t.money = (t.money || 0) + pursuitPay(c, p, pursuitYear(p, lifeAgeAt(s.turn)), at.def, 10, 4 + Math.min(at.ring, 8) / 2);
    lifeApplySelf(p, { mood: 6 });
    one.given = (one.given || 0) + 1;
    one.nextOrder = one.n + pace.again;
    delete one.order;
    return [];
  }
  var u = one.kid, kid = u && masterKid(c, u.id);
  if (!u || !kid) return [];
  if (u.n >= pace.out) {
    m.out.push([kid.id, at.def.id, lifeAgeAt(s.turn)]);
    delete one.kid;
    one.next = one.n + pace.rest;
    t.made = { title: kid.name + "出师了", text: u.how === "firm" ? kid.firm : kid.kind, q: 100, with: false, head: "带出来的第 " + m.out.length + " 个", rate: 5 };
    lifeApplySelf(p, { mood: 12 });
    var log = lifeEntry(s, "pursuit", t.made.text);
    log.pursuit = { role: x.role, id: at.def.id, name: at.def.name };
    s.log.push(log);
    return [log];
  }
  if (!t.step && u.k < kid.steps.length && u.n >= pace.steps[u.k]) masterTell(s, x.role, kid.steps[u.k++]);
  // 拿来头一件的时候问话没排上队、也没人答：当是夸了，别卡着不出师
  if (u.k === kid.steps.length && u.n >= pace.out - 2) { u.k++; u.how = "kind"; }
  return [];
}

/** 飘过的一句，只跟一个人说 */
function masterTell(s: LifeState, role: Role, text: string): void {
  var f = s.free!;
  f.visit = { n: (f.visit ? f.visit.n : 0) + 1, text: text, role: role };
}

/** 出师了的，过两年捎句话回来 */
function masterVisits(s: LifeState, c: Content, role: Role): { text: string; mood: number }[] {
  var m = masterSide(s, role), age = lifeAgeAt(s.turn), out: { text: string; mood: number }[] = [];
  if (m) m.out.forEach(function (x) {
    var kid = masterKid(c, x[0]);
    if (kid && age - x[2] >= 2) kid.later.forEach(function (t) { out.push({ text: t, mood: 8 }); });
  });
  return out;
}

function masterAims(s: LifeState, c: Content, role: Role): AimDef[] {
  var m = masterSide(s, role), out: AimDef[] = [], at = masterNow(s, c, role), M = c.pursuits!.master;
  if (!m) return out;
  var put = function (kid: MasterKid, pid: string, n: number) {
    var def = pursuitFind(c, pid), go = def ? aimWay(s, c, role, def) : undefined;
    if (def) out.push({ id: "ms_" + kid.id, span: "years", name: "把" + kid.name + "带出师", have: Math.min(n, M.pace.out), need: M.pace.out, do: go, done: kid.name + "出师了。" });
  };
  for (var pid in m.p) { var u = m.p[pid].kid, kid = u && masterKid(c, u.id); if (u && kid) put(kid, pid, u.n); }
  var last = m.out[m.out.length - 1], done = last && masterKid(c, last[0]); // 刚出师的也留着交一份满的，盼头那边才认得出是做成了
  if (last && done) put(done, last[1], M.pace.out);
  if (m.out.length || at) [3, 6, 10].forEach(function (n, i, all) {
    if (i && m!.out.length < all[i - 1]) return;
    out.push({ id: "ms_out" + n, span: "life", name: "带出" + ["三", "六", "十"][i] + "个徒弟", have: Math.min(n, m!.out.length), need: n, unit: "个", done: ["三个徒弟坐一桌，抢着给你倒茶。", "六个徒弟里，有两位自己也收徒弟了。", "十个徒弟站一排，照相的往后退了三回。"][i] });
  });
  return out;
}

/** 屏幕上要的：叫法、跟着学的那位走到几成、点名的那件几成 */
function masterView(s: LifeState, c: Content): any {
  var out: any = {};
  if (s.master) ROLES.forEach(function (r) {
    var m = s.master![r], at = masterNow(s, c, r), one = at && m.p[at.def.id], pace = c.pursuits!.master.pace, row: any = {};
    if (m.out.length) row.out = m.out.length;
    if (at && one) {
      var kid = one.kid && masterKid(c, one.kid.id);
      if (one.style) row.style = one.style;
      if (kid) row.kid = [kid.name, Math.floor(Math.min(1, one.kid!.n / pace.out) * 100)];
      if (one.order) row.order = [masterOrder(s, c, r, at.def, one.order.i).title, Math.floor((1 - one.order.left / pace.order) * 100)];
    }
    out[r] = row;
  });
  return out;
}

/** 内容里去掉的人、爱好、叫法不留着 */
function masterRepair(s: LifeState, c: Content, notes: string[]): void {
  if (!s.master || !c.pursuits) return;
  ROLES.forEach(function (r) {
    var m = s.master![r];
    for (var pid in m.p) {
      var def = pursuitFind(c, pid), one = m.p[pid];
      if (!def || !masterLines(c, def)) { notes.push("master." + pid + " 已不存在，去掉"); delete m.p[pid]; continue; }
      if (one.kid && !masterKid(c, one.kid.id)) { notes.push("master 的 " + one.kid.id + " 已不存在，去掉"); delete one.kid; }
      if (one.style && (c.pursuits!.master.styles[def.line] || []).indexOf(one.style) < 0) delete one.style;
    }
    if (!m.out.every(function (x) { return !!masterKid(c, x[0]) && !!pursuitFind(c, x[1]); })) { notes.push("出师的里有没了的人，去掉"); m.out = m.out.filter(function (x) { return !!masterKid(c, x[0]) && !!pursuitFind(c, x[1]); }); }
  });
}

var PART_MASTER: LifePart = {
  key: "master", keep: ["master"],
  round: masterRound, asks: masterAsks, picked: masterPicked, visits: masterVisits, aims: masterAims, view: masterView, repair: masterRepair,
};
