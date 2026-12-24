// 没碰上的那天：两个人一整天没说上话，亲近往下掉（growth.ts 的 growthDayEnd）。从前掉得没声没响，过了好些年才看见数小了。
// 收工那一页给两块屏幕各说一句：今天是怎么错过的（content/drama.yaml 的 missed，docs/DRAMA.md 第九节）。
// 只管话，不管规矩：掉多少不在这里定。话只发给客户端，不进长卷、不进存档；老包不认也不碍事。

/** 一条：late / wait 是一个回来得晚、一个在等，同一回事两边各看各的；both 是两边一样 */
interface MissedLine { when: "shut" | "far" | "late" | "same"; stage?: Stage[]; flags?: string[]; notFlags?: string[]; late?: string; wait?: string; both?: string }
interface DramaContent { missed?: MissedLine[] }
/** 发给客户端的：今天怎么错过的，亲近淡了多少 */
interface MissedView { t: string; v: number }
interface LogEntry { missed?: { [R in Role]?: MissedView } }

/** 淡得看不出来的（小时候一天零点几）不提 */
var MISSED_MIN = 0.8;
/** 两个人收工差这么久（分钟）、晚的那个过了几点，才算「一个回来得晚」 */
var MISSED_GAP = 120;
var MISSED_LATE = 1170;

function missedEnd(s: LifeState, role: Role): number {
  var list = (s.world && s.world.segs && s.world.segs[role]) || [];
  var end = 0;
  for (var i = 0; i < list.length; i++) end = Math.max(end, list[i].t);
  return end;
}

/** 今天是谁回来得晚（没有就是 null） */
function missedLate(s: LifeState): Role | null {
  var q = missedEnd(s, "qing"), m = missedEnd(s, "mei");
  if (Math.abs(q - m) < MISSED_GAP || Math.max(q, m) < MISSED_LATE) return null;
  return q > m ? "qing" : "mei";
}

/** drop 是今天淡掉的亲近。要赶在日子翻过去之前问（world.segs 还是今天的） */
function missedView(s: LifeState, c: Content, drop: number): { [R in Role]?: MissedView } | null {
  var list = c.drama && c.drama.missed;
  if (!list || drop < MISSED_MIN || !s.persons || !s.world || s.world.warm || farToday(s)) return null; // 回来了一趟、见过面的那天不说「没碰上」
  var stage = lifeTimeAt(s.turn).stage;
  var both = s.persons.qing.flags.concat(s.persons.mei.flags);
  var late = missedLate(s);
  var whens: MissedLine["when"][] = lifeHasFlag(s.persons.qing, "p_estranged") && !lifeHasFlag(s.persons.qing, "p_reunited") ? ["shut"]
    : ROLES.some(function (r) { return outsideFar(s, c, r); }) ? ["far"] : late ? ["late"] : ["same"];
  var fit = list.filter(function (l) {
    return whens.indexOf(l.when) >= 0 && (!l.stage || l.stage.indexOf(stage) >= 0) && lifeHasAll(both, l.flags) && lifeHasNone(both, l.notFlags);
  });
  if (!fit.length) return null;
  var l = fit[s.turn % fit.length];
  var out: { [R in Role]?: MissedView } = {};
  for (var i = 0; i < ROLES.length; i++) {
    var r = ROLES[i];
    var t = dramaFill(s, c, l.both || (r === late ? l.late : l.wait) || "", r, 0);
    if (t) out[r] = { t: t, v: Math.round(drop * 10) / 10 };
  }
  return out;
}
