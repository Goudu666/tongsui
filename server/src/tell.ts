// 亲口告诉 TA（设计说明见 docs/TELL.md）。纯函数，不依赖 Nakama；谁在场、等多久、电脑那一位怎么说在 room_tell.ts。
//
// 放榜那几道关（content/tell.yaml 的 gates），结果先各看各的：挑一样怎么说，对门挑一样怎么接，接了，那张纸才在对门那儿打开。
//
// 难在藏。关口一结，两个人的属性、积蓄、路、回忆、亲近全跟着变，纸带上、快照里到处看得出来。所以不一栏一栏地遮：
// 结之前把会变的那几栏抄一份（was），说完以前，往外发的东西（快照、WORLD）一律照抄的那一份算（tellSight），
// 长卷上那一条另遮（tellMask）。发给谁都是同一份旧的，自己的结果只在长卷那一条和 tellView 里。
//
// 状态：LifeState.tell（正在说的这一道，说完就没了，不进长卷）；LogEntry.told（怎么说的、怎么接的，留在长卷上）。都是可选字段。
// 不吃 s.rng：没有它，一辈子的走法逐字节不变。

interface TellSay { text: string; memory?: string }
interface TellHow {
  id: string;
  when: "ok" | "bad" | "any";
  text: string;
  far: string;
  takes: string[];
  farTakes: string[];
  see: { teen: string; young: string; far: string };
  again?: { ok: string; bad: string };
}
interface TellContent {
  gates: string[];
  gain: { close: number; ok: { from: number; to: number }; bad: { from: number; to: number } };
  hows: TellHow[];
  takes: { [id: string]: string };
  /** 键是「怎么说.过没过.在哪儿.怎么接」：straight.bad.teen.soda */
  says: { [key: string]: TellSay };
  alone: string;
}
interface Content { tell?: TellContent }

/** 怎么说的、怎么接的、说完那一句。take 是 null：没人接，纸自己打开的 */
interface Told { how: string; take: string | null; ok: boolean; say: string }
interface LogEntry {
  told?: { [R in Role]?: Told };
  /** 只在发出去的那一份上：这一条还压着，等人亲口说 */
  hush?: boolean;
}

interface TellState {
  event: string;
  turn: number;
  /** 长卷里是第几条 */
  at: number;
  /** 谁有结果要说 */
  roles: Role[];
  /** 过没过（说的人自己看得见） */
  ok: { [R in Role]?: boolean };
  /** 在哪儿说：teen / young 当面，far 打电话 */
  place: "teen" | "young" | "far";
  /** 挑好了怎么说的，按先后。头一个还没打开的，就是正在说的那个 */
  line: { role: Role; how: string }[];
  told: { [R in Role]?: Told };
  /** 关口结之前，那几栏原来的样子 */
  was: { [key: string]: any };
}
interface LifeState { tell?: TellState | null }

/** 发给一个人看的 */
interface TellView {
  id: string;
  turn: number;
  far: boolean;
  /** 我有没有结果要说；我能挑哪几样；我挑了哪样 */
  mine: { ok: boolean; hows: { id: string; text: string }[]; how: string | null; see: string | null } | null;
  /** TA 正站在跟前：什么样子、上回怎么样、我能怎么接 */
  ta: { how: string; see: string; again: string | null; takes: { id: string; text: string }[] } | null;
  /** TA 有没有结果、还没说 */
  owes: boolean;
  /** 已经打开的 */
  told: { [R in Role]?: Told & { result: any; choice: string | null } };
}

/** 关口结之前抄一份。长卷只往后添，不用抄；world 里没有分数，也不抄 */
var TELL_SKIP = ["log", "rng", "seed", "world", "legacy", "tell"];

function tellGate(c: Content, id: string | null | undefined): boolean {
  return !!c.tell && !!id && c.tell.gates.indexOf(id) >= 0;
}

/** 这会儿会不会马上结一道这样的关：正摆着的，或者今天一早要过的 */
function tellSoon(s: LifeState, c: Content): boolean {
  var w = s.world;
  if (s.phase !== "life" || !w || s.tell || !s.persons || !s.persons.qing.alive || !s.persons.mei.alive) return false;
  if (w.event) return w.event.shadow.length === 0 && tellGate(c, w.event.eventId);
  return worldMilestoneDue(s) && tellGate(c, w.fate.milestone);
}

function tellPeek(s: LifeState): { [key: string]: string } {
  var out: { [key: string]: string } = {};
  for (var k in s) if (TELL_SKIP.indexOf(k) < 0) out[k] = JSON.stringify((s as any)[k]) || "null";
  return out;
}

/** 看分的路一条也没走成，走的是不看分的那条，才算没过。够得着、自己不去的，算过了 */
function tellOk(c: Content, ev: LifeEvent, role: Role, e: LogEntry, was: Person): boolean {
  var res = e.results![role]!;
  if (e.gate && e.gate.miss && e.gate.miss[role]) return false;
  var low = ev.grades && ev.grades.length ? ev.grades[ev.grades.length - 1].label : "";
  if (low && res.grade === low) return false;
  if (res.line !== undefined) return true;
  var swing = (res.luck || 0) / 10, shut = false;
  for (var i = 0; i < ev.options.length; i++) {
    var o = ev.options[i], rq = o.requires || {};
    if (!o.min || !lifeHasAll(was.flags, rq.flags) || !lifeHasNone(was.flags, rq.notFlags)) continue;
    if (lifePoints(lifeScore(was, lifeOptionWeights(ev, o)) + swing) >= lifePoints(lifeOptionMin(o, was))) return true;
    shut = true;
  }
  return !shut;
}

/** 刚结了一道这样的关：压下来，等各自去说。peek 是结之前抄的那一份。不该压的（影子替选的、只有一条路的、还不认识的）返回 false */
function tellBegin(s: LifeState, c: Content, e: LogEntry, peek: { [key: string]: string }): boolean {
  var id = e.events.qing || e.events.mei;
  if (e.kind !== "milestone" || !tellGate(c, id) || !e.results || e.shadow.length || s.tell || !s.persons) return false;
  if (!s.persons.qing.alive || !s.persons.mei.alive || !lifeHasFlag(s.persons.qing, "p_known")) return false;
  var ev = lifeFindEvent(c, id!), at = -1;
  for (var i = s.log.length - 1; i >= 0; i--) if (s.log[i].turn === e.turn && s.log[i].kind === e.kind && (s.log[i].events.qing || s.log[i].events.mei) === id) { at = i; break; }
  if (at < 0) return false;
  var was: { [key: string]: any } = {};
  for (var k in s) {
    if (TELL_SKIP.indexOf(k) >= 0) continue;
    if ((JSON.stringify((s as any)[k]) || "null") !== (peek[k] || "null")) was[k] = JSON.parse(peek[k] || "null");
  }
  if (!was.persons) was.persons = JSON.parse(peek.persons);
  var roles = ROLES.filter(function (r) { return !!e.results![r]; });
  var ok: { [R in Role]?: boolean } = {};
  for (var j = 0; j < roles.length; j++) ok[roles[j]] = tellOk(c, ev, roles[j], e, was.persons[roles[j]]);
  s.tell = { event: id!, turn: e.turn, at: at, roles: roles, ok: ok, place: e.age < 18 ? "teen" : "young", line: [], told: {}, was: was };
  // 住得远不远照结之前的算：考上外地的那位今天还没走，这会儿打电话说等于先漏了底
  var sight = tellSight(s);
  if (ROLES.some(function (r) { return outsideFar(sight, c, r); })) s.tell.place = "far";
  return true;
}

/** 存档里没说完的这一份还接得上：关口、说法都还在内容里，长卷上那一条也对得上 */
function tellFits(s: LifeState, c: Content): boolean {
  var t = s.tell!, e = s.log[t.at];
  if (s.phase !== "life" || !s.persons || !s.persons.qing.alive || !s.persons.mei.alive || !tellGate(c, t.event) || !lifeHasEvent(c, t.event)) return false;
  if (!e || e.kind !== "milestone" || e.turn !== t.turn || (e.events.qing || e.events.mei) !== t.event || !e.results || !t.was || !t.was.persons) return false;
  return t.roles.every(function (r) { return !!e.results![r]; }) && t.line.every(function (x) { return !!tellHowOf(c, x.how); });
}

/** 正站在对门跟前、等对门接的那个 */
function tellNow(t: TellState): Role | null {
  for (var i = 0; i < t.line.length; i++) if (!t.told[t.line[i].role]) return t.line[i].role;
  return null;
}

function tellHowOf(c: Content, id: string): TellHow | null {
  for (var i = 0; i < c.tell!.hows.length; i++) if (c.tell!.hows[i].id === id) return c.tell!.hows[i];
  return null;
}

function tellPicked(t: TellState, role: Role): string | null {
  for (var i = 0; i < t.line.length; i++) if (t.line[i].role === role) return t.line[i].how;
  return null;
}

function tellHows(c: Content, t: TellState, role: Role): TellHow[] {
  return c.tell!.hows.filter(function (h) { return h.when === "any" || (h.when === "ok") === !!t.ok[role]; });
}

function tellTakes(t: TellState, h: TellHow): string[] {
  return t.place === "far" ? h.farTakes : h.takes;
}

/** 挑怎么说。挑了不改 */
function tellHow(s: LifeState, c: Content, role: Role, id: string): string | null {
  var t = s.tell;
  if (!t || t.roles.indexOf(role) < 0 || tellPicked(t, role)) return "这会儿没有要说的";
  if (!tellHows(c, t, role).some(function (h) { return h.id === id; })) return "没有这么个说法";
  t.line = t.line.concat([{ role: role, how: id }]);
  return null;
}

/** 接 */
function tellTake(s: LifeState, c: Content, role: Role, id: string): string | null {
  var t = s.tell, from = t ? tellNow(t) : null;
  if (!t || !from || from === role) return "这会儿没人跟你说什么";
  var h = tellHowOf(c, tellPicked(t, from)!)!;
  if (tellTakes(t, h).indexOf(id) < 0) return "没有这么个接法";
  var ok = !!t.ok[from], say = c.tell!.says[[h.id, ok ? "ok" : "bad", t.place, id].join(".")];
  tellOpen(s, c, from, { how: h.id, take: id, ok: ok, say: say ? tellFill(s, say.text, from) : "" });
  var g = c.tell!.gain, mood = ok ? g.ok : g.bad;
  lifeApplySelf(s.persons![from], { mood: mood.from });
  lifeApplySelf(s.persons![role], { mood: mood.to });
  if (say && say.memory && !s.memories.some(function (m) { return m.title === say.memory; })) s.memories.push({ title: say.memory, eventId: t.event, turn: t.turn, age: s.log[t.at].age, vivid: 3 });
  // 亲近一道关只加一回，不管两个人几张纸
  if (g.close && ROLES.filter(function (r) { return !!t!.told[r] && !!t!.told[r]!.take; }).length === 1) lifeApplyBond(s, c, { close: g.close });
  return null;
}

/** 等不来了：没挑说法的、没人接的，纸自己打开，什么也不加 */
function tellGiveUp(s: LifeState, c: Content, role: Role): void {
  var t = s.tell;
  if (!t || t.told[role] || t.roles.indexOf(role) < 0) return;
  tellOpen(s, c, role, { how: tellPicked(t, role) || "", take: null, ok: !!t.ok[role], say: tellFill(s, c.tell!.alone, role) });
}

function tellOpen(s: LifeState, c: Content, role: Role, x: Told): void {
  var told: { [R in Role]?: Told } = {}, was = s.tell!.told;
  if (was.qing) told.qing = was.qing;
  if (was.mei) told.mei = was.mei;
  told[role] = x;
  s.tell!.told = told;
}

/** 都说完了：怎么说的、怎么接的写进长卷那一条，压着的都放开。还没说完返回 null */
function tellDone(s: LifeState): LogEntry | null {
  var t = s.tell;
  if (!t || t.roles.some(function (r) { return !t!.told[r]; })) return null;
  var e = s.log[t.at];
  e.told = t.told;
  s.log[t.at] = e; // 宿主数组要写回去，见 worldSettle
  delete s.tell;
  return e;
}

function tellFill(s: LifeState, text: string, from: Role): string {
  var name = function (r: Role) { return s.persons![r].name; };
  return text.replace(/\{([ab])\}/g, function (all: string, k: string, at: number) {
    var n = name(k === "a" ? from : lifeOther(from));
    return /[\u4e00-\u9fff]/.test(text.charAt(at + all.length)) ? nameThen(n) : n;
  });
}

/** 上一回也是这么说的，那回过没过 */
function tellAgain(s: LifeState, h: TellHow, from: Role, before: number): string | null {
  if (!h.again) return null;
  for (var i = before - 1; i >= 0; i--) {
    var x = s.log[i].told && s.log[i].told![from];
    if (x) return x.how === h.id && x.take ? tellFill(s, x.ok ? h.again.ok : h.again.bad, from) : null;
  }
  return null;
}

// ---------- 往外发的 ----------

/** 压着的时候，往外发的东西照这一份算：会露底的那几栏是关口结之前的样子，长卷只到那一条为止 */
function tellSight(s: LifeState, viewer?: Role): LifeState {
  var t = s.tell;
  if (!t) return s;
  var out: any = {};
  for (var k in s) if (k !== "tell") out[k] = (s as any)[k];
  for (var w in t.was) out[w] = t.was[w];
  var page = s.log.slice(0, t.at);
  if (viewer) page.push(tellMask(s, viewer, s.log[t.at]));
  out["log"] = page; // 这一份是发出去的抄本，不是存档里的那条长卷
  return out as LifeState;
}

/** 长卷上压着的那一条，发给 viewer 的样子：自己的结果在，对门的、两个人之间的都没有 */
function tellMask(s: LifeState, viewer: Role, e: LogEntry): LogEntry {
  var t = s.tell;
  if (!t || e.turn !== t.turn || e.kind !== "milestone" || (e.events.qing || e.events.mei) !== t.event) return e;
  var other = lifeOther(viewer), mine = t.roles.indexOf(viewer) >= 0;
  var out: LogEntry = {
    turn: e.turn, age: e.age, label: e.label, kind: e.kind, minute: e.minute,
    events: { qing: e.events.qing, mei: e.events.mei }, choices: { qing: null, mei: null }, shadow: [], resonance: null, text: "", results: {}, hush: true,
  };
  if (mine) {
    out.choices[viewer] = e.choices[viewer];
    out.results![viewer] = e.results![viewer];
  }
  // 一个人拉了另一个一把：拉的、被拉的都知道自己那一头，揭晓的尺子上要画
  var pull = e.gate && e.gate.pull && e.gate.pull[viewer];
  if (pull) { out.gate = { pull: {}, lines: [] }; out.gate.pull![viewer] = pull; }
  if (t.told[other] && e.results![other]) {
    out.results![other] = e.results![other];
    out.choices[other] = e.choices[other];
  }
  return out;
}

function tellView(s: LifeState, c: Content, role: Role): TellView | null {
  var t = s.tell;
  if (!t || !c.tell) return null;
  var other = lifeOther(role), now = tellNow(t), far = t.place === "far", e = s.log[t.at];
  var told: TellView["told"] = {};
  for (var i = 0; i < ROLES.length; i++) {
    var x = t.told[ROLES[i]];
    if (x) told[ROLES[i]] = { how: x.how, take: x.take, ok: x.ok, say: x.say, result: e.results![ROLES[i]], choice: e.choices[ROLES[i]] };
  }
  var ta: TellView["ta"] = null, picked = tellPicked(t, role);
  if (now === other) {
    var h = tellHowOf(c, tellPicked(t, other)!)!;
    ta = { how: h.id, see: tellFill(s, h.see[t.place], other), again: tellAgain(s, h, other, t.at), takes: tellTakes(t, h).map(function (id) { return { id: id, text: c.tell!.takes[id] }; }) };
  }
  return {
    id: t.event, turn: t.turn, far: far,
    mine: t.roles.indexOf(role) >= 0 ? { ok: !!t.ok[role], hows: tellHows(c, t, role).map(function (x) { return { id: x.id, text: far ? x.far : x.text }; }), how: picked,
      see: picked ? tellFill(s, tellHowOf(c, picked)!.see[t.place], role) : null } : null,
    ta: ta, owes: t.roles.indexOf(other) >= 0 && !t.told[other], told: told,
  };
}

// ---------- 选路的那张卡 ----------

/** 选路的时候也别漏：对门够不够得着、今天发挥得怎么样、是不是只剩一条路，都是 TA 的事。拉一把的那几条照给（那是要商量的） */
function tellHidesCard(c: Content, pe: PendingEvent | null | undefined): boolean {
  return !!pe && pe.kind === "milestone" && tellGate(c, pe.eventId);
}

function tellOwn<T>(role: Role, by: { [R in Role]?: T } | null | undefined): { [R in Role]?: T } {
  var out: { [R in Role]?: T } = {};
  if (by && by[role] !== undefined) out[role] = by[role];
  return out;
}

function tellCardEvent(role: Role, pe: any): any {
  var out: any = {};
  for (var k in pe) out[k] = pe[k];
  out.choices = tellOwn(role, pe.choices);
  out.swing = tellOwn(role, pe.swing);
  out.steady = tellOwn(role, pe.steady);
  return out;
}
