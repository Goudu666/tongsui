// 事情认得出作品（docs/PURSUITS.md 第 4 节）：事件写 requires.work，照作品单子（LifeState.works）挑一件，正文里的 {work} 换成它的名字。
// 小时候写的歌，三十年后楼下的孩子拿它跳皮筋：说得出是哪一首，才是这个人自己的事。
//
// 不另存「挑的是哪件」：同一份单子、同一件事，挑出来的总是同一件（岁数停着才做得出东西，事情摆着的时候单子不变）。纯函数。

interface WorkNeed {
  /** 哪样爱好做的、做的是哪一样（makes 的 id）、哪一类（tag）。写了几条就都得对上 */
  p?: string; m?: string; tag?: string;
  /** 谁做的：me 自己（不写就是它）、ta 对方、any 都行。mirror 里没有「自己」，一律按 any */
  by?: "me" | "ta" | "any";
  /** true：两个人一起做的才算 */
  with?: boolean;
  /** 至少过了几年 */
  old?: number;
}

interface EventRequires { work?: WorkNeed }
interface EligibleCtx { works?: PursuitWork[]; role?: Role }
interface LogEntry { work?: { [R in Role]?: string } }

/** 对得上的那几件，好的在前 */
function workFit(works: PursuitWork[] | undefined, need: WorkNeed, role: Role | undefined, age: number): PursuitWork[] {
  return (works || []).filter(function (w) {
    if (need.p && w.p !== need.p) return false;
    if (need.m && w.m !== need.m) return false;
    if (need.tag && w.tag !== need.tag) return false;
    if (need.with && !w.with) return false;
    if (role && need.by !== "any" && !need.with && w.by !== (need.by === "ta" ? lifeOther(role) : role)) return false;
    return age - w.age >= (need.old || 0);
  }).sort(function (a, b) { return b.q - a.q || a.id - b.id; });
}

/** 这件事说的是哪一件。最好的四件里头按事件的 id 分开挑，免得一辈子回来的总是同一首 */
function workPick(s: LifeState, ev: LifeEvent, role: Role | undefined): PursuitWork | null {
  var need = ev.requires && ev.requires.work;
  if (!need) return null;
  var fit = workFit(s.works, need, ev.kind === "mirror" ? undefined : role, lifeAgeAt(s.turn)).slice(0, 4), n = 0;
  for (var i = 0; i < ev.id.length; i++) n += ev.id.charCodeAt(i);
  return fit.length ? fit[n % fit.length] : null;
}

/** 摆给人看的那件事要带的名字：{ work: "敲三下" }。不认作品的事是 undefined */
function workName(s: LifeState, c: Content, pe: PendingEvent): string | undefined {
  var ev = lifeFindEvent(c, pe.eventId);
  if (!ev.requires || !ev.requires.work) return undefined;
  var w = workPick(s, ev, pe.roles[0]);
  return w ? w.title : "从前那个"; // 单子满了、那件给挤掉了：话还得说得通
}

/** 结了的事：长卷里记下说的是哪一件，下文、共鸣里的 {work} 也换掉 */
function workLog(s: LifeState, c: Content, pe: PendingEvent, entry: LogEntry): void {
  var name = workName(s, c, pe);
  if (name === undefined) return;
  entry.work = {};
  for (var i = 0; i < pe.roles.length; i++) entry.work[pe.roles[i]] = name;
  entry.text = entry.text.split("{work}").join(name);
}
