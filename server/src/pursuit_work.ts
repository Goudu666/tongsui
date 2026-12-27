// 事情认得出作品（docs/PURSUITS.md 第 4 节）：事件写 requires.work，照作品单子（LifeState.works）挑一件，正文里的 {work} 换成它的名字。
// 小时候写的歌，三十年后楼下的孩子拿它跳皮筋：说得出是哪一首，才是这个人自己的事。
//
// 不另存「挑的是哪件」：同一份单子、同一件事，挑出来的总是同一件（岁数停着才做得出东西，事情摆着的时候单子不变）。纯函数。

interface WorkNeed {
  /** 哪样爱好做的、做的是哪一样（makes 的 id）、哪一类（tag，写几类就是哪一类都行）。写了几条就都得对上 */
  p?: string; m?: string; tag?: string | string[];
  /** 谁做的：me 自己（不写就是它）、ta 对方、any 都行。mirror 里没有「自己」，一律按 any */
  by?: "me" | "ta" | "any";
  /** true：两个人一起做的才算 */
  with?: boolean;
  /** 至少过了几年 */
  old?: number;
  /** 从前那件事里说过的那一件（事件 id）：八岁在末一页夹了张纸的那本，六十岁掉出来的得是同一本 */
  seen?: string;
  /** true：说的是上辈子做的那一件（legacy.works，最近的一世里找）。写了它，old 不算数 */
  past?: boolean;
}

interface EventRequires { work?: WorkNeed }
/** on：说起过它的事，按先后。留过话的不再给挤出单子（pursuit.ts 的 pursuitKeep） */
interface PursuitWork { on?: string[] }
/** 上辈子的那几件单子（legacy.works）也照作品的样子存着，多一个是第几世的 */
interface PursuitWork { life?: number }
/** past 是上辈子的单子 */
interface EligibleCtx { works?: PursuitWork[]; past?: PursuitWork[]; role?: Role }
interface LogEntry { work?: { [R in Role]?: string } }

/** 上辈子留下的单子。老存档里的没有记是哪一样、画在哪儿，照样叫得出名字 */
function workPast(s: LifeState): PursuitWork[] | undefined {
  return s.legacy && (s.legacy.works as any as PursuitWork[] | undefined);
}

/** 对得上的那几件，好的在前 */
function workFit(works: PursuitWork[] | undefined, need: WorkNeed, role: Role | undefined, age: number): PursuitWork[] {
  var fit = (works || []).filter(function (w) {
    if (need.p && w.p !== need.p) return false;
    if (need.m && w.m !== need.m) return false;
    if (need.tag && ([] as string[]).concat(need.tag).indexOf(w.tag || "") < 0) return false;
    if (need.with && !w.with) return false;
    if (need.seen && (w.on || []).indexOf(need.seen) < 0) return false;
    if (role && need.by !== "any" && !need.with && w.by !== (need.by === "ta" ? lifeOther(role) : role)) return false;
    return !!need.past || age - w.age >= (need.old || 0);
  });
  if (need.past) { // 隔了几世的不提，只说最近的那一世
    var last = fit.reduce(function (n, w) { return Math.max(n, w.life || 0); }, 0);
    fit = fit.filter(function (w) { return (w.life || 0) === last; });
  }
  return fit.sort(function (a, b) { return b.q - a.q || (a.id || 0) - (b.id || 0); });
}

/** 这件事说的是哪一件。最好的四件里头按事件的 id 分开挑，免得一辈子回来的总是同一首 */
function workPick(s: LifeState, ev: LifeEvent, role: Role | undefined): PursuitWork | null {
  var need = ev.requires && ev.requires.work;
  if (!need) return null;
  var fit = workFit(need.past ? workPast(s) : s.works, need, ev.kind === "mirror" ? undefined : role, lifeAgeAt(s.turn)).slice(0, 4), n = 0;
  for (var i = 0; i < ev.id.length; i++) n += ev.id.charCodeAt(i);
  return fit.length ? fit[n % fit.length] : null;
}

/** 当场起的名字自己带着书名号（vary.yaml），事件的正文里又写了一层：外头那层去掉，里头的换成单的 */
function workBare(title: string): string {
  return title.replace(/^《([^《》]*)》$/, "$1").replace(/《/g, "〈").replace(/》/g, "〉");
}

/** 摆给人看的那件事要带的名字：{ work: "敲三下" }。不认作品的事是 undefined */
function workName(s: LifeState, c: Content, pe: PendingEvent): string | undefined {
  var ev = lifeFindEvent(c, pe.eventId);
  if (ev.requires && ev.requires.who) { var hit = whoPick(s, c, ev, pe.roles[0]); return hit ? hit.name : ev.requires.who.pupil ? "从前那个徒弟" : "从前那个对手"; } // 老对手（sport_back.ts）
  if (!ev.requires || !ev.requires.work) return undefined;
  var w = workPick(s, ev, pe.roles[0]);
  return w ? workBare(w.title) : "从前那个"; // 单子满了、那件给挤掉了：话还得说得通
}

/** 说的是一张画：把那张画也送过去，卡上摆的就是当年那一张（paint_art.gd 认 id，在自己画的那台设备上存着） */
function workPiece(s: LifeState, c: Content, pe: PendingEvent): PursuitWork | undefined {
  var ev = lifeFindEvent(c, pe.eventId);
  if (ev.requires && ev.requires.who) return whoPiece(s, c, ev, pe.roles[0]);
  var w = ev.requires && ev.requires.work ? workPick(s, ev, pe.roles[0]) : null;
  if (!w) return undefined;
  var out: PursuitWork = { id: w.id, p: w.p, m: w.m, by: w.by, with: w.with, age: w.age, turn: w.turn, title: workBare(w.title), q: w.q, at: w.at };
  if (w.tag) out.tag = w.tag;
  if (w.life) out.life = w.life;
  return out;
}

/** 结了的事：长卷里记下说的是哪一件，下文、共鸣里的 {work} 也换掉 */
function workLog(s: LifeState, c: Content, pe: PendingEvent, entry: LogEntry): void {
  var name = workName(s, c, pe);
  if (name === undefined) return;
  entry.work = {};
  for (var i = 0; i < pe.roles.length; i++) entry.work[pe.roles[i]] = name;
  entry.text = entry.text.split("{work}").join(name);
  var ev = lifeFindEvent(c, pe.eventId), who = whoPick(s, c, ev, pe.roles[0]);
  if (who && who.book) { who.book.on = (who.book.on || []).concat([pe.eventId]); if (ev.requires!.who!.gone) who.book.gone = true; }
  var hit = workPick(s, ev, pe.roles[0]);
  if (!hit) return;
  var mark = function (w: PursuitWork): PursuitWork {
    if (w !== hit) return w;
    var on = pursuitCopy(w as any) as any as PursuitWork;
    on.on = (w.on || []).concat([pe.eventId]);
    return on;
  };
  if (ev.requires!.work!.past) s.legacy!.works = workPast(s)!.map(mark) as any;
  else s.works = s.works!.map(mark);
}
