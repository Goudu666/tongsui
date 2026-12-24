// 插一手：对方一个人碰上的事，你也看得见，能指一项，能抢着替 TA 答。纯函数，不依赖 Nakama。设计说明见 docs/DUET.md 第八节。
//
// 一辈子里一半的事是一个人的事。原来 TA 碰上事，这边只有一句「TA 那边好像遇到了一件事」，然后干等着。这里把那一截还给两个人：
//
// 看    TA 的那张卡，这边也有一张小的：什么事、几个选项。瞒着 TA 的事（secrets.yaml）不给看，照旧只有一句。
// 指    点一项，那一项边上当场盖上你的印；可以改主意再指。选还是 TA 自己选，听不听由 TA。
// 抢话  一个年纪一回：替 TA 把话说了。TA 可以由着你，也可以不让，自己另选一项。
//
// 没有倒计时：TA 选了就算完。听没听、让没让，结果卡上写一句，两边都看得见；一辈子听了几回、没听几回，结局念叨里数出来。
//
// 状态：PendingEvent.aside（这件事上指的哪一项）、DuetState.aside（一辈子的数、哪个年纪抢过话了）、LogEntry.aside。都是可选字段，不升存档版本。

/** 你指的、你抢的哪一项 */
interface Aside { by: Role; kind: "say" | "grab"; id: string }
interface PendingEvent { aside?: Aside }
interface LogEntry {
  /** 对方插了手：by 是插手的那个，id 是 TA 指的那一项，heed 听了没有，line 结果卡上的一句 */
  aside?: { by: Role; kind: "say" | "grab"; id: string; heed: boolean; line: string };
}
/** 一个人给对方出过的主意：said 几回、heard 听了几回、grab 抢过几回话、let 由着抢了几回；at 是抢过话的那几个年纪 */
interface AsideTally { said: number; heard: number; grab: number; let: number; at: string[] }
interface DuetState { aside?: { [R in Role]?: AsideTally } }
interface AsideContent {
  bond: { heed: Partial<Bond>; let: Partial<Bond> };
  lines: { heed: string; defy: string; let: string; bar: string };
  epitaph: string;
}
interface DuetContent { aside?: AsideContent }

function asideTally(s: LifeState, role: Role): AsideTally {
  var a = s.duet && s.duet.aside && s.duet.aside[role];
  return a || { said: 0, heard: 0, grab: 0, let: 0, at: [] };
}

/** 眼前这件事，另一个人插得上手：是一个人的事、两个人都在世、不是瞒着 TA 的那几件。插得上手的那个人；插不上是 null */
function asideWho(s: LifeState, c: Content, pe: PendingEvent | null | undefined): Role | null {
  if (!pe || pe.kind !== "solo" || pe.roles.length !== 1 || !c.duet.aside || !s.persons) return null;
  var by = lifeOther(pe.roles[0]);
  if (!lifeHasFlag(s.persons.qing, "p_known")) return null; // 还没见过面，指什么指
  if (!s.persons.qing.alive || !s.persons.mei.alive) return null;
  if ((c.secrets || []).some(function (x) { return x.events.indexOf(pe.eventId) >= 0; })) return null;
  return by;
}

/** 这个年纪还抢不抢得了话 */
function asideMayGrab(s: LifeState, by: Role): boolean {
  return asideTally(s, by).at.indexOf(lifeTimeAt(s.turn).stage) < 0;
}

/** 给客户端看的：谁插得上手、还能不能抢话、已经指了哪一项 */
function asideView(s: LifeState, c: Content, pe: PendingEvent): { by: Role; grab: boolean; kind?: string; id?: string } | null {
  var by = asideWho(s, c, pe);
  if (!by) return null;
  var out: { by: Role; grab: boolean; kind?: string; id?: string } = { by: by, grab: asideMayGrab(s, by) };
  if (pe.aside) { out.kind = pe.aside.kind; out.id = pe.aside.id; }
  return out;
}

/** 指一项（grab 是抢话）。TA 走不了的那一项（钱不够、门槛没到）指了也白指，不收 */
function asidePoint(s: LifeState, c: Content, role: Role, id: unknown, grab: boolean): string | null {
  var pe = s.world && s.world.event;
  if (asideWho(s, c, pe) !== role) return "这会儿插不上手";
  var ev = lifeFindEvent(c, pe!.eventId), opt = typeof id === "string" ? lifeFindOption(ev, id) : null;
  if (!opt || (lifeGated(ev) && lifeOptionLock(ev, opt, s.persons![pe!.roles[0]], 0, lifePairBond(s, pe!.roles[0]), moneyGrown(s)))) return "这一项 TA 走不了";
  if (pe!.aside && pe!.aside.kind === "grab") return "话已经抢出去了";
  if (grab && !asideMayGrab(s, role)) return "这个年纪抢过一回了";
  pe!.aside = { by: role, kind: grab ? "grab" : "say", id: opt.id };
  return null;
}

/** 事情结了：听没听，记一笔，结果卡上多一句（worldSettle 调用）。影子替 TA 选的不算：TA 没看见 */
function asideAfter(s: LifeState, c: Content, pe: PendingEvent, entry: LogEntry): void {
  var a = pe.aside, C = c.duet.aside, owner = pe.roles[0];
  if (!a || !C || pe.shadow.indexOf(owner) >= 0) return;
  var opt = lifeFindOption(lifeFindEvent(c, pe.eventId), a.id);
  if (!opt) return;
  var heed = pe.choices[owner] === a.id, grab = a.kind === "grab";
  var t = asideTally(s, a.by);
  var d = duetOf(s), all: { [R in Role]?: AsideTally } = {};
  for (var i = 0; i < ROLES.length; i++) if (d.aside && d.aside[ROLES[i]]) all[ROLES[i]] = d.aside[ROLES[i]];
  all[a.by] = {
    said: t.said + (grab ? 0 : 1), heard: t.heard + (!grab && heed ? 1 : 0), grab: t.grab + (grab ? 1 : 0), let: t.let + (grab && heed ? 1 : 0),
    at: grab ? t.at.concat([lifeTimeAt(s.turn).stage]) : t.at,
  };
  d.aside = all;
  if (heed) growthBond(s, c, grab ? C.bond.let : C.bond.heed);
  var line = grab ? (heed ? C.lines.let : C.lines.bar) : heed ? C.lines.heed : C.lines.defy;
  entry.aside = {
    by: a.by, kind: a.kind, id: a.id, heed: heed,
    line: duetFill(line, { a: s.persons![owner].name, b: s.persons![a.by].name, x: opt.text }),
  };
}

/** 结局的闲话：各给对方出过几回主意、听了几回 */
function asideEpitaph(s: LifeState, c: Content): string[] {
  var C = c.duet.aside, out: string[] = [];
  if (!C) return out;
  for (var i = 0; i < ROLES.length; i++) {
    var t = asideTally(s, ROLES[i]), n = t.said + t.grab;
    if (n >= 3) out.push(duetFill(C.epitaph, { a: s.persons![ROLES[i]].name, b: s.persons![lifeOther(ROLES[i])].name, x: n, y: t.heard + t.let }));
  }
  return out;
}

/** 电脑对门看你碰上事：多半掂量几秒指一项，偶尔抢一回话。按 TA 自己的性子指，不是哪项划算 */
var ASIDE_PAL = { say: 0.55, grab: 0.06, look: 2.5, spread: 3, hold: 10 };
