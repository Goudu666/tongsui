// 上班日自己拿主意（content/shifts.yaml，说明见 docs/CAREER.md 第八节）。
//
// 有事由的大人到了上班的地方，除了照常，还能多干一阵（push）、少干半天（half）。
// 选了哪种记在 w.shift[role] 上，worldDuty 返回的就是改过的那一份副本：几点下班、占几段、挣多少、累多少全跟着变，
// 别处（结算、客户端的牌子、时间条）不用各自再认一遍。没选的人 w.shift 是空的，数和原来一个不差。
// 影子、机器人、旧安装包不点菜单，永远是照常。

type ShiftKind = "push" | "half";
var SHIFT_NEEDS: (keyof Needs)[] = ["hunger", "energy", "mood"];
var SHIFT_KINDS: ShiftKind[] = ["push", "half"];
/** 菜单上点的那一件：「duty:push」。行动本身还是 duty，演的动作、搭伴的口径都不变 */
var SHIFT_WANT = "duty:";

function shiftJob(c: Content, p: Person, age: number): { [k in ShiftKind]: string } | null {
  var r = c.shifts;
  if (!r || age < r.ages[0] || age > r.ages[1]) return null;
  var tr = lifeTrack(c, p, age);
  return r.jobs[tr.group || tr.id] || null;
}

/** 从点的那一件里认出是哪种；不是这回事返回 null */
function shiftOfWant(want: string | undefined): ShiftKind | null {
  if (!want || want.indexOf(SHIFT_WANT) !== 0) return null;
  var k = want.slice(SHIFT_WANT.length);
  return k === "push" || k === "half" ? k : null;
}

/** 照这种过法，今天这份日程是什么样（副本）。这一行没有这回事、挪不出那一段的返回 null。base 是照常的那一份 */
function shiftDuty(c: Content, p: Person, age: number, base: Duty, kind: ShiftKind): Duty | null {
  var job = shiftJob(c, p, age);
  if (!job) return null;
  var ds = worldDutySlots(base);
  var rule = c.shifts![kind];
  var until: number, wage: number, stats: number, needs = 1;
  if (kind === "push") {
    if (ds[1] >= SLOTS.length - 1) return null;
    until = SLOTS[ds[1] + 1][1];
    wage = rule.wage || 1;
    stats = rule.stats || 1;
  } else {
    until = c.shifts!.until;
    if (SLOTS[ds[0]][0] >= until || SLOTS[ds[1]][1] <= until) return null;
    // 按干了的那几个钟头折：到中午，占整份的几成
    wage = stats = needs = (until - SLOTS[ds[0]][0]) / (SLOTS[ds[1]][1] - SLOTS[ds[0]][0]);
  }
  var out: Duty = { label: kind === "push" ? job.push : base.label, spot: base.spot, arrive: base.arrive, until: until, needs: {}, stats: {}, money: base.money * wage };
  for (var i = 0; i < STAT_KEYS.length; i++) {
    var sv = base.stats[STAT_KEYS[i]];
    if (sv) out.stats[STAT_KEYS[i]] = sv * stats;
  }
  for (var j = 0; j < SHIFT_NEEDS.length; j++) {
    var nk = SHIFT_NEEDS[j];
    var nv = (base.needs[nk] || 0) * needs + (rule.needs[nk] || 0);
    if (nv) out.needs[nk] = Math.round(nv * 10) / 10;
  }
  return out;
}

/** 今天这会儿摆得出来的几种（还没去报到的时候）。晚上排着主线的那天不摆「多干一阵」：占掉那一段，那件事就错过了 */
function shiftWays(s: LifeState, c: Content, role: Role): { kind: ShiftKind; label: string; duty: Duty }[] {
  var out: { kind: ShiftKind; label: string; duty: Duty }[] = [];
  var base = worldDutyOpen(s, c, role);
  if (!base || s.world!.rest) return out;
  var p = s.persons![role], age = lifeAgeAt(s.turn);
  var job = shiftJob(c, p, age);
  if (!job) return out;
  for (var i = 0; i < SHIFT_KINDS.length; i++) {
    var k = SHIFT_KINDS[i];
    var d = shiftDuty(c, p, age, base, k);
    if (!d || (k === "push" && shiftStoryIn(s, c, role, worldDutySlots(d)[1]))) continue;
    out.push({ kind: k, label: job[k], duty: d });
  }
  return out;
}

/** 这个人今天的主线是不是就落在这一段 */
function shiftStoryIn(s: LifeState, c: Content, role: Role, slot: number): boolean {
  var f = s.world!.fate;
  var ids = [f.mirror, f[role]];
  for (var i = 0; i < ids.length; i++) {
    var ev = ids[i] && s.world!.done.indexOf(ids[i]!) < 0 ? storyFindEvent(c, ids[i]!) : null;
    if (ev && storySlotIndex(ev) === slot) return true;
  }
  return false;
}

function shiftHas(s: LifeState, c: Content, role: Role, kind: ShiftKind): boolean {
  var ways = shiftWays(s, c, role);
  for (var i = 0; i < ways.length; i++) if (ways[i].kind === kind) return true;
  return false;
}

/** 记下（或者撤掉）今天的过法。整条换掉，不在局面的对象上就地加键 */
function shiftSet(w: WorldState, role: Role, kind: ShiftKind | null) {
  var next: { [R in Role]?: ShiftKind } = {};
  for (var i = 0; i < ROLES.length; i++) {
    var v = ROLES[i] === role ? kind : w.shift && w.shift[ROLES[i]];
    if (v) next[ROLES[i]] = v;
  }
  w.shift = next;
}

/** 已经在班上了，改成干到中午就走（一个人过时，电脑扮的 TA 看你请了假也跟着请，pal.ts）。改不了返回 false */
function shiftLeaveEarly(s: LifeState, c: Content, role: Role): boolean {
  var w = s.world!, a = w.actors[role];
  if (!a || a.action !== "duty" || w.rest || (w.shift && w.shift[role]) || SLOTS[w.slot][1] > (c.shifts ? c.shifts.until : 0)) return false;
  var base = worldDuty(s, c, role);
  var d = base && shiftDuty(c, s.persons![role], lifeAgeAt(s.turn), base, "half");
  if (!d) return false;
  shiftSet(w, role, "half");
  a.until = d.until;
  return true;
}

/** 下了班：这种过法记一回，攒够了打标记（后头的事从标记里来） */
function shiftTally(s: LifeState, c: Content, role: Role) {
  var kind = s.world!.shift && s.world!.shift[role];
  if (!kind || !c.shifts) return;
  var p = s.persons![role], rule = c.shifts[kind];
  var n = { push: (p.shifts && p.shifts.push) || 0, half: (p.shifts && p.shifts.half) || 0 };
  n[kind]++;
  p.shifts = n;
  if (n[kind] >= rule.after && !lifeHasFlag(p, rule.flag)) p.flags.push(rule.flag);
}

/** 客户端按钮和牌子上要的那几样：一份日程到几点、挣多少、累多少 */
function shiftFace(c: Content, p: Person, d: Duty, age: number): { until: number; money: number; energy: number } {
  return { until: d.until, money: worldWage(c, p, d, age), energy: d.needs.energy || 0 };
}
