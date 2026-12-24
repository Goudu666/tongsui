// 「双人戏」：一辈子里各演一回、两个人四只手都得动的几场（串供演五回，回回是另一件事）。这里是公用的底子，一场一个文件（duo_note.ts……）。
// 纯函数，不依赖 Nakama。设计说明见 docs/DUET.md 第七节，文案和挂在哪件事上写在 content/duo.yaml。
//
// 一场戏挂在一件默契事上，两种挂法：
//   整件事就是这场戏（alone）  没有选项，戏怎么演完的就怎么结（传纸条）
//   挂在一件主线上              先演戏，演完照旧选那几个选项；结算卡上多一句「怎么成的」。主线的标记、分支一样不动
//
// 规矩：不倒计时，不判失败，只有「怎么成的」不一样；一个人在动手，另一个人手上也有事；下一场换手。
//
// 和「一二三」（tandem.ts）一样，这场戏自己有一个钟（DuoState.clock），事件卡着的时候 worldAdvance 每一跳拨它。
// 屏幕上每一下（一笔、一脚、一松手）走 OP.DUO 马上转给对方，不等 5 赫兹的 WORLD。只发给说过「我看着呢」（hi）的安装包：
// 旧安装包不认识这套，照旧看见选项卡，选了就是把手交给服务器（auto），对面那个人照演。
//
// 状态：PendingEvent.duo、LogEntry.duo。都是可选字段，不升存档版本。

/** 在线、却一直没说「我看着呢」（旧安装包、开场的字还没看完）：多久以后服务器先替他动着。之前钟不走，等他 */
var DUO_HELLO = 30;
/** 轮到他动手、他半天不动：多久以后服务器替他动。他一伸手就还给他 */
var DUO_PATIENCE = 45;
/** 命运给一个人生只排一回的那几场（alone）：到了岁数以后，头几天先不排，免得每一世都在同一天 */
var DUO_SPREAD = 3;

/** 转给安装包的一下。to 是收的人（只有说过 hi 的） */
interface DuoMsg { to: Role[]; body: any }

interface DuoState {
  scene: string;
  /** 演的是哪件事：一场戏演好几回、每回一件事的（串供）看它。老存档演到一半的没有 */
  event?: string;
  /** 开演以来的秒。两个人都看着了（hi）才开始走；held 是等人看完开场的字等了多久 */
  clock: number;
  held: number;
  /** 上一世演过这一场：这回多一处头一世没有的小岔（again.ts），各场自己认 */
  again?: boolean;
  /** 谁拿头一样家什（谁先画、谁蹬车、谁打手电） */
  lead: Role;
  /** 谁的安装包说过「我看着呢」 */
  hi: { [R in Role]?: boolean };
  /** 没说过 hi、交给服务器替动的，跟对方说过「TA 好了」没有：不说，对方那边一直是「等 TA 看完」，点什么都不算 */
  told?: { [R in Role]?: boolean };
  /** 服务器替着动的座位 */
  auto: { [R in Role]?: boolean };
  /** 每个人上回动手是什么时候 */
  moved: { [R in Role]: number };
  /** 演完了：怎么成的（content.duo[scene].outs 的键） */
  over?: string;
  /** 记进长卷的那一点（画了什么、谁湿了肩膀） */
  keep?: any;
}

/** 怎么成的：一句话、留下的一样东西、两个人之间添了什么。ok: false 是没成（只有整件事就是这场戏的才用） */
interface DuoOut { ok?: boolean; text: string; memory: string | null; bond: Partial<Bond>; flags: string[] }
interface DuoSceneContent {
  outs: { [out: string]: DuoOut };
  /** 挂在主线上的：开场那张纸上写什么（不写就用那件事自己的标题和字） */
  intro?: { title: string; text: string };
  /** 上一世演过的：开场那张纸底下多的一句 */
  again?: string;
}
interface DuoContent { [scene: string]: DuoSceneContent }

interface LifeEvent {
  /** 这件事里有一场双人戏。alone：整件事就是这场戏，没有选项 */
  duo?: { scene: string; alone: boolean };
}
interface Content { duo?: DuoContent }
interface PendingEvent { duo?: DuoState }
interface WorldTick { duo?: DuoMsg[] }
interface LogEntry {
  /** 双人戏是怎么成的。line：挂在主线上的那种，结算卡上多的一句（整件事就是戏的，那句在 text 里） */
  duo?: { scene: string; out: string; lead: Role; auto: Role[]; again?: boolean; line?: string; keep?: any };
}

/** 一场戏要会的几样。d 里自己那一格（d.note……）由 open 建 */
interface DuoScene {
  open(s: LifeState, c: Content, d: DuoState): void;
  /** 这个人动了一下。body 是安装包发来的，什么都可能有，自己验 */
  input(s: LifeState, c: Content, d: DuoState, role: Role, body: any, out: DuoMsg[]): void;
  /** 每一跳：钟已经拨过了。演完了返回怎么成的，没演完返回 null */
  step(s: LifeState, c: Content, d: DuoState, dt: number, out: DuoMsg[]): string | null;
  /** 这个人看得见的整份（开场、重连、换幕时发）。只有一个人该知道的（画的是什么）在这儿把关 */
  full(s: LifeState, c: Content, d: DuoState, role: Role): any;
  /** 轮到这个人动手已经多少秒了；没轮到他是 0 */
  owes(d: DuoState, role: Role): number;
  /** 两头都没有人在动：掷一回，返回怎么成的 */
  dice(s: LifeState, c: Content, d: DuoState): string;
  /** 记进长卷的，和那句话里要填的词 */
  keep(s: LifeState, c: Content, d: DuoState): { keep: any; words: { [k: string]: string } };
}

function duoScene(id: string): DuoScene | null {
  if (id === "note") return DUO_NOTE;
  if (id === "hands") return DUO_HANDS;
  if (id === "bike") return DUO_BIKE;
  if (id === "torch") return DUO_TORCH;
  if (id === "rain") return DUO_RAIN;
  if (id === "ward") return DUO_WARD;
  if (id === "stairs") return DUO_STAIRS;
  if (id === "alibi") return DUO_ALIBI;
  return null;
}

/** 怎么成的那几段：一场演好几回的，一件事一份 */
function duoOuts(c: Content, scene: string, eventId: string): { [out: string]: DuoOut } {
  var def = c.duo![scene];
  return def.cases && def.cases[eventId] ? def.cases[eventId].outs : def.outs;
}

function duoDef(c: Content, pe: PendingEvent | null | undefined): { scene: string; alone: boolean } | null {
  if (!pe || pe.kind !== "mirror" || !lifeHasEvent(c, pe.eventId)) return null;
  var def = lifeFindEvent(c, pe.eventId).duo;
  return def && duoScene(def.scene) && c.duo && c.duo[def.scene] ? def : null;
}

/** 这件事里有一场戏，而且还没演完 */
function duoOn(c: Content, pe: PendingEvent | null | undefined): boolean {
  return !!duoDef(c, pe) && !(pe!.duo && pe!.duo.over);
}

/** 这场戏的状态：没有就现开。谁拿头一样家什看这是第几天，换着来；上一世演过的，换另一个人先来 */
function duoOf(s: LifeState, c: Content, pe: PendingEvent): DuoState {
  if (!pe.duo) {
    var def = duoDef(c, pe)!;
    var past = againDuo(s, def.scene, pe.eventId);
    var d: DuoState = { scene: def.scene, event: pe.eventId, clock: 0, held: 0, lead: past ? lifeOther(past.lead) : (s.turn + s.seed) % 2 === 0 ? "qing" : "mei", hi: {}, auto: {}, moved: { qing: 0, mei: 0 } };
    if (past) d.again = true;
    pe.duo = d;
    duoScene(def.scene)!.open(s, c, d);
  }
  return pe.duo!;
}

/** 说给谁听：role 不写就是两个人都听。没说过 hi 的不发 */
function duoTell(d: DuoState, role: Role | null, body: any, out: DuoMsg[]) {
  var to = ROLES.filter(function (r) { return !!d.hi[r] && (role === null || role === r); });
  if (to.length) out.push({ to: to, body: body });
}

/** 换幕了：两个人各发一份自己看得见的 */
function duoTellFull(s: LifeState, c: Content, d: DuoState, out: DuoMsg[]) {
  for (var i = 0; i < ROLES.length; i++) duoTell(d, ROLES[i], { full: duoFull(s, c, d, ROLES[i]) }, out);
}

function duoFull(s: LifeState, c: Content, d: DuoState, role: Role): any {
  var f = duoScene(d.scene)!.full(s, c, d, role);
  f.scene = d.scene;
  f.lead = d.lead;
  if (d.again) f.again = true;
  f.ready = { qing: !!d.hi.qing || !!d.auto.qing, mei: !!d.hi.mei || !!d.auto.mei };
  f.auto = { qing: !!d.auto.qing, mei: !!d.auto.mei };
  return f;
}

/** 交给服务器替他动。shadow：不在场的那个人的影子（长卷上记「影子」） */
function duoHandOver(pe: PendingEvent, role: Role, shadow: boolean) {
  var d = pe.duo!;
  d.auto[role] = true;
  if (shadow && pe.shadow.indexOf(role) < 0) pe.shadow.push(role);
}

/** 本人回来了 */
function duoTakeBack(pe: PendingEvent, role: Role) {
  var d = pe.duo!;
  delete d.auto[role];
  d.moved[role] = d.clock;
  pe.shadow = pe.shadow.filter(function (r) { return r !== role; });
}

interface DuoResult { error: string | null; entry: LogEntry | null; msgs: DuoMsg[] }

/** 安装包发来的一下（OP.DUO）。hi 是「我看着呢」：回一整份给他。pal 是电脑陪着的座位：只有它能说 auto，把手交给服务器 */
function duoInput(s: LifeState, c: Content, role: Role, body: any, pal?: boolean): DuoResult {
  var out: DuoResult = { error: null, entry: null, msgs: [] };
  var pe = s.world && s.world.event;
  if (!pe || pe.roles.indexOf(role) < 0 || !duoOn(c, pe)) return out; // 晚到的一下：戏已经演完了，不用报错
  var d = duoOf(s, c, pe);
  if (pal) {
    duoHandOver(pe, role, false);
    return out;
  }
  if (d.auto[role]) duoTakeBack(pe, role);
  if (body.hi) {
    d.hi[role] = true;
    d.moved[role] = d.clock;
    duoTell(d, role, { full: duoFull(s, c, d, role) }, out.msgs);
    duoTell(d, lifeOther(role), { hi: role }, out.msgs);
    return out;
  }
  d.moved[role] = d.clock;
  duoScene(d.scene)!.input(s, c, d, role, body, out.msgs);
  return out;
}

/** 演完了。整件事就是这场戏的当场结；挂在主线上的往下选选项（旧安装包早选好了的，凑齐了就一起结） */
function duoEnd(s: LifeState, c: Content, pe: PendingEvent, how: string, msgs: DuoMsg[]): LogEntry | null {
  var d = pe.duo!;
  var def = duoDef(c, pe)!;
  var kept = duoScene(d.scene)!.keep(s, c, d);
  d.keep = kept.keep;
  duoTell(d, null, { over: how, keep: kept.keep }, msgs);
  d.over = how;
  if (def.alone) {
    var o = duoOuts(c, d.scene, pe.eventId)[how];
    for (var i = 0; i < pe.roles.length; i++) pe.choices[pe.roles[i]] = o && o.ok === false ? "off" : "on";
    return worldSettle(s, c, pe);
  }
  pe.shadow = pe.shadow.filter(function (r) { return !!pe.choices[r]; }); // 戏里替他动过不算：下头的选项他自己来选，就不是影子选的
  return pe.roles.every(function (r) { return !!pe.choices[r]; }) ? worldSettle(s, c, pe) : null;
}

/** 每一跳（world.ts 的 worldAdvance，有事件卡着的时候） */
function duoAdvance(s: LifeState, c: Content, dtSec: number, online: { [R in Role]: boolean }, unhurried: Role | null | undefined, tick: WorldTick) {
  var pe = s.world!.event!;
  var d = duoOf(s, c, pe);
  var scene = duoScene(d.scene)!;
  var msgs: DuoMsg[] = [];
  var dt = Math.max(dtSec, 0);
  var ready = pe.roles.every(function (r) { return !!d.hi[r] || !!d.auto[r]; });
  if (ready) d.clock += dt; else d.held += dt;
  for (var i = 0; i < pe.roles.length; i++) {
    var r = pe.roles[i];
    if (d.auto[r]) continue;
    if (!online[r]) { duoHandOver(pe, r, true); continue; }
    if (r === unhurried) continue;
    if ((!d.hi[r] && d.held > DUO_HELLO) || Math.min(scene.owes(d, r), d.clock - d.moved[r]) > DUO_PATIENCE) duoHandOver(pe, r, true);
  }
  for (var j = 0; j < pe.roles.length; j++) {
    var x = pe.roles[j];
    if (!d.auto[x] || d.hi[x] || d.told && d.told[x]) continue;
    d.told = d.told || {};
    d.told[x] = true;
    duoTell(d, lifeOther(x), { hi: x }, msgs);
  }
  var how = d.auto.qing && d.auto.mei ? scene.dice(s, c, d) : ready ? scene.step(s, c, d, dt, msgs) : null;
  var entry = how ? duoEnd(s, c, pe, how, msgs) : null;
  if (msgs.length) tick.duo = (tick.duo || []).concat(msgs);
  if (entry) tick.entries.push(entry);
}

/**
 * 戏还没演完就来了一个 CHOOSE（world.ts 的 worldChoose）：旧安装包、机器人、没人在场时替人选的影子。
 * 把手交给服务器；两边都这样就不演了，掷一回。返回结算了的那一条（整件事就是这场戏的）
 */
function duoChoose(s: LifeState, c: Content, role: Role, fromShadow: boolean): LogEntry | null {
  var pe = s.world!.event!;
  var d = duoOf(s, c, pe);
  duoHandOver(pe, role, fromShadow);
  return d.auto.qing && d.auto.mei ? duoEnd(s, c, pe, duoScene(d.scene)!.dice(s, c, d), []) : null;
}

/** {a} 是拿头一样家什的那个人，{b} 是另一个；别的词由那场戏自己给 */
function duoSay(s: LifeState, d: DuoState, tpl: string, words: { [k: string]: string }): string {
  var vars: { [k: string]: string } = { a: s.persons![d.lead].name, b: s.persons![lifeOther(d.lead)].name };
  for (var k in words) vars[k] = words[k];
  return duetFill(tpl, vars);
}

/** 怎么成的那一份，落到两个人身上：关系、共同标记、一样留下来的东西。返回填好的那句话 */
function duoApply(s: LifeState, c: Content, pe: PendingEvent, entry: LogEntry): string {
  var d = pe.duo!;
  var o = duoOuts(c, d.scene, pe.eventId)[d.over!];
  if (!o) return "";
  lifeApplyBond(s, c, o.bond);
  lifeAddFlags(s.persons!.qing, o.flags);
  lifeAddFlags(s.persons!.mei, o.flags);
  if (o.memory) s.memories.push({ title: o.memory, eventId: pe.eventId, turn: s.turn, age: entry.age, vivid: 3 });
  var auto = ROLES.filter(function (r) { return !!d.auto[r]; });
  entry.duo = { scene: d.scene, out: d.over!, lead: d.lead, auto: auto };
  if (d.again) entry.duo.again = true;
  if (d.keep) entry.duo.keep = d.keep;
  return duoSay(s, d, o.text, duoScene(d.scene)!.keep(s, c, d).words);
}

/** lifeResolveEvent 里，mirror 事件先问这里：整件事就是一场戏的，在这儿结（返回 true） */
function duoResolve(s: LifeState, c: Content, pe: PendingEvent, ev: LifeEvent, entry: LogEntry): boolean {
  var def = duoDef(c, pe);
  if (!def || !def.alone) return false;
  if (!pe.duo || !pe.duo.over) { // 测试、旧存档里直接摆出来又两边都选了的：掷一回
    var d = duoOf(s, c, pe);
    d.over = duoScene(d.scene)!.dice(s, c, d);
    d.keep = duoScene(d.scene)!.keep(s, c, d).keep;
  }
  var o = duoOuts(c, pe.duo!.scene, pe.eventId)[pe.duo!.over!];
  entry.resonance = !(o && o.ok === false);
  if (entry.resonance && s.world) s.world.warm = true;
  entry.text = duoApply(s, c, pe, entry);
  entry.duet = { outcome: entry.resonance ? "res" : "miss" };
  return true;
}

/** 挂在主线上的那种：选项照常结完了，再添上「怎么成的」那一句（world.ts 的 worldSettle，entry 写回长卷之前） */
function duoAfter(s: LifeState, c: Content, pe: PendingEvent, entry: LogEntry) {
  var def = duoDef(c, pe);
  if (!def || def.alone || !pe.duo || !pe.duo.over) return;
  var line = duoApply(s, c, pe, entry);
  if (line && entry.duo) entry.duo.line = line;
}

/** 给两边看的那一层（EVENT、WORLD、快照里 event 的 duo）：有一场什么戏、演完没有。细的走 OP.DUO */
function duoView(s: LifeState, c: Content, pe: PendingEvent | null): any {
  if (!pe || !duoDef(c, pe)) return null;
  var d = duoOf(s, c, pe);
  var v: any = { scene: d.scene, alone: duoDef(c, pe)!.alone, lead: d.lead, over: d.over || null };
  if (d.again) v.again = true;
  return v;
}

// ---------- 排日子 ----------

/** 命运今天要不要排一场戏（world.ts 的 worldStartDay）：到了岁数、还没演过、今天没有主线和关口占着。一辈子一回，不掷骰子，免得有人一世都碰不上 */
function duoToday(s: LifeState, c: Content, t: TimeInfo, seen: { [id: string]: boolean }): string | null {
  if (!s.persons!.qing.alive || !s.persons!.mei.alive) return null;
  var both = s.persons!.qing.flags.concat(s.persons!.mei.flags);
  for (var i = 0; i < c.events.length; i++) {
    var e = c.events[i];
    if (!e.duo || !e.duo.alone || seen[e.id] || !lifeEligible(e, t, both, seen, { bond: s.bond, alone: false })) continue;
    // 岁数刚到的头几天看种子错开；窗口快过去了就不挑了
    var from = e.requires.minAge || 0, last = e.requires.maxAge === undefined || t.age >= e.requires.maxAge;
    if (!last && t.age === from && (s.turn + s.seed) % (DUO_SPREAD + 1) !== 0) continue;
    return e.id;
  }
  return null;
}
