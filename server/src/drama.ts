// 重场戏：一件事弹卡之前先演几句、选完以后再演几句（content/drama.yaml，写法见 docs/DRAMA.md）。
// 只管话，不管规矩：这里不改局面，关掉它一辈子的走法逐字节不变。
// 话在服务器上拼好再发：句子要翻从前选过什么，客户端手里的长卷只有最近一截（room_view.ts 的 logTotal）。
// 两个人各拼一份：「你」是看的那个人，{ta} 是另一个。
// 发出去两处：EVENT 带 drama（选之前），LOG 的那一条带 drama（选之后；讣告带的是那一页上多出来的一行）。都不进长卷、不进存档，旧包不认也不碍事。

/** 给客户端的一句。v：这是谁写的 / 说的（信、纸条），用那个人的颜色；c：这一句响什么（audio_director 的 cue） */
interface DramaLine { t: string; v?: Role; /** 纸上落的款，没有就落名字 */ n?: string; c?: string }
type DramaView = { [R in Role]?: DramaLine[] };

/** 内容里的一条（build-content 把光写一句话的也整成 { say }）。条件都满足、句子里的 {…} 都填得上，才说 */
interface DramaItem {
  say?: string;
  /** 从上往下，头一条说得出来的 */
  any?: DramaItem[];
  /** 看我选了什么 / TA 选了什么 */
  me?: { [option: string]: string | string[] };
  ta?: { [option: string]: string | string[] };
  /** 「我的/TA 的」 */
  pair?: { [picks: string]: string };
  /** 选得一样 / 不一样才说。同一条路上的（joins：托关系上重点、交钱上重点）算一样，和结果卡一个口径 */
  same?: boolean;
  /** 这件事是两个人一块儿过的 / 只有自己在过（孩子的关口，没成一家的各过各的；老伴儿走了的也是一个人） */
  both?: boolean;
  /** 两个人都在河畔里住着（一个在外地就碰不上面） */
  near?: boolean;
  /** 两个人里有一个选了这几样之一才说；mine 是只看我 */
  either?: string[];
  mine?: string[];
  /** 谁也没选这几样才说 */
  none?: string[];
  /** 两个人标记的并集 */
  flags?: string[];
  notFlags?: string[];
  /** 只看我身上 / 只看 TA 身上：一个人知道、另一个不知道的事，两块屏幕上各说各的 */
  meHas?: string[];
  taHas?: string[];
  /** 我身上 / TA 身上没有的才说 */
  meNot?: string[];
  taNot?: string[];
  /** 这里头的 {…} 翻得出来才说 */
  if?: string;
  /** 这里头有一样翻得出来，就不说 */
  unless?: string[];
  /** 一个人喊、另一个人听：喊的那块屏上说 me，听的那块屏上说 ta。by 是 0 / 1，几处轮着来；同一处哪个人喊，看这一世的种子 */
  call?: { by: number; me: string | string[]; ta: string | string[] };
  voice?: "me" | "ta";
  /** 落款前头加几个字（小时候的阿蘅）：故事里的人写的，别像对面那个真人刚写的 */
  by?: string;
  /** 两张纸写的一模一样（三岁选了同一样）：第二张不念了，说这一句 */
  twin?: string;
  cue?: string;
}
/** 从前选过什么，现在怎么说。键是选项 id，或者「事件.选项」（窄的先认）；"*" 是选了哪样都行；"_" 是没经过那件事 */
interface DramaRecall { from: string[]; as: { [pick: string]: string } }
interface Drama { before?: DramaItem[]; after?: DramaItem[]; /** 已经走了的那个人在旁边看见的 */ watch?: { [option: string]: string | string[] };
  /** TA 不在了，头一个早上：选完照旧等 TA 选，等不来，说这一句（只有客户端用，ui/event_cards.gd） */ wait?: string;
  /** 各自的事（solo）：TA 那边不知道是什么事，只看见这一句（提示条，不演） */ other?: { [option: string]: string } }
interface DramaContent { recall: { [name: string]: DramaRecall }; list: { [event: string]: Drama } }
interface Content { drama?: DramaContent }
interface LogEntry { /** 选完以后的几句（只在发给客户端的那一份上，不进长卷） */ drama?: DramaView }

/** 讣告那一页上多出来的话写在这个名字底下 */
var DRAMA_DEATH = "death";
/** 哪几样话让给玩的人自己写的字：recall 的名字 → 写了字的人身上的标记 */
var DRAMA_SEALED: { [name: string]: string } = { box_in: "p_sl_box", box_do: "p_sl_box", box_knock: "p_sl_box", box_other: "p_sl_box", note: "p_sl_note" };
/** 从前的话里还能套从前的话（盒子里的信又看三岁那年选了什么），最多套几层 */
var DRAMA_DEPTH = 4;

/** 这个人在这几件事里头一回碰上的那件、选了哪一样 */
function dramaPicked(s: LifeState, role: Role, from: string[]): { id: string; pick: string } | null {
  for (var i = 0; i < s.log.length; i++) {
    var e = s.log[i], id = e.events[role];
    if (!id || from.indexOf(id) < 0) continue;
    var pick = e.choices[role] || (e.results && e.results[role] ? e.results[role]!.option : null);
    if (pick) return { id: id, pick: pick };
  }
  return null;
}

function dramaRecall(s: LifeState, c: Content, name: string, role: Role, depth: number): string | null {
  var rc = c.drama!.recall[name];
  if (!rc || depth > DRAMA_DEPTH) return null;
  // 小时候真写了字的（sealed.ts）：兜底的信不念，让给他自己写的。只有一个人写了，两张也都让开：
  // 没写的那张拆开是白纸，前头要是刚念过一封他的信，就对不上了
  if (DRAMA_SEALED[name] && ROLES.some(function (r) { return lifeHasFlag(s.persons![r], DRAMA_SEALED[name]); })) return null;
  var got = dramaPicked(s, role, rc.from);
  var raw = got ? rc.as[got.id + "." + got.pick] || rc.as[got.pick] || rc.as["*"] : rc.as._;
  return raw ? dramaFill(s, c, raw, role, depth + 1) : null;
}

/** 填 {me} {ta} {me.xx} {ta.xx}：都从 role 这个人看。{me.nick} 是对门给我起的外号。有一处填不上，这句就不说 */
function dramaFill(s: LifeState, c: Content, text: string, role: Role, depth: number): string | null {
  var lost = false;
  var out = text.replace(/\{(me|ta)(?:\.([a-z_]+))?\}/g, function (_all: string, who: string, name: string | undefined, at: number) {
    var r = who === "me" ? role : lifeOther(role);
    if (name === "nick") { // 外号（nick.ts）：没起过的，这句不说
      var nk = nickName(s, r);
      if (!nk) lost = true;
      return nk;
    }
    if (name === "fist_fav" || name === "fist_lead") { // 猜了一辈子拳数出来的（talk.ts）；fist_lead 只当条件用，不出字
      var fs = fistRecall(s, r);
      if (!fs || (name === "fist_lead" && !fs.lead)) lost = true;
      return fs && name === "fist_fav" ? fs.fav : "";
    }
    if (name) {
      var v = dramaRecall(s, c, name, r, depth);
      if (v === null) lost = true;
      return v || "";
    }
    var nm = s.persons![r].name;
    var next = text.charAt(at + _all.length);
    return /[\u4e00-\u9fff]/.test(next) ? nameThen(nm) : nm;
  });
  return lost ? null : out;
}

/** 两个人各选了什么。both：是不是两个人一块儿过的；same：走的是不是同一条路（两个人都选了才有） */
type DramaPicks = { [R in Role]?: string | null } & { both?: boolean; same?: boolean };

/** 一条内容拼成几句（多半是一句，说不出来就是空的） */
function dramaItem(s: LifeState, c: Content, it: DramaItem, role: Role, picks: DramaPicks): DramaLine[] {
  var mine = picks[role] || "", theirs = picks[lifeOther(role)] || "";
  if (it.flags || it.notFlags) {
    var both = s.persons!.qing.flags.concat(s.persons!.mei.flags);
    if (!lifeHasAll(both, it.flags) || !lifeHasNone(both, it.notFlags)) return [];
  }
  var myFlags = s.persons![role].flags, taFlags = s.persons![lifeOther(role)].flags;
  if (!lifeHasAll(myFlags, it.meHas) || !lifeHasAll(taFlags, it.taHas) || !lifeHasNone(myFlags, it.meNot) || !lifeHasNone(taFlags, it.taNot)) return [];
  if (it.both !== undefined && !!picks.both !== it.both) return [];
  if (it.near !== undefined && ROLES.every(function (r) { return s.persons![r].alive && !outsideFar(s, c, r); }) !== it.near) return [];
  if (it.same !== undefined && picks.same !== it.same) return [];
  if (it.either && it.either.indexOf(mine) < 0 && it.either.indexOf(theirs) < 0) return [];
  if (it.mine && it.mine.indexOf(mine) < 0) return [];
  if (it.none && (it.none.indexOf(mine) >= 0 || it.none.indexOf(theirs) >= 0)) return [];
  if (it.if && dramaFill(s, c, it.if, role, 0) === null) return [];
  if (it.unless && it.unless.some(function (x) { return dramaFill(s, c, x, role, 0) !== null; })) return [];
  if (it.any) {
    for (var i = 0; i < it.any.length; i++) {
      var got = dramaItem(s, c, it.any[i], role, picks);
      if (got.length) return got;
    }
    return [];
  }
  var raw = it.call ? (ROLES[(it.call.by + s.seed) % 2] === role ? it.call.me : it.call.ta) : it.me ? it.me[mine] : it.ta ? it.ta[theirs] : it.pair ? it.pair[mine + "/" + theirs] : it.say;
  if (!raw) return [];
  var out: DramaLine[] = [];
  var list = typeof raw === "string" ? [raw] : raw;
  // 喊了一声，底下才有人应：头一句填不上，后头的也不说
  if (it.call && dramaFill(s, c, list[0], role, 0) === null) return [];
  for (var j = 0; j < list.length; j++) {
    var t = dramaFill(s, c, list[j], role, 0);
    if (!t) continue;
    var line: DramaLine = { t: t };
    if (it.voice) line.v = it.voice === "me" ? role : lifeOther(role);
    if (it.by && line.v) line.n = it.by + s.persons![line.v].name;
    if (it.cue) line.c = it.cue;
    // 句子里自己敲了三下的，不用每条都写 cue
    else if (/敲了三下|，三下。$/.test(t)) line.c = "knock";
    out.push(line);
  }
  return out;
}

function dramaLines(s: LifeState, c: Content, items: DramaItem[] | undefined, role: Role, picks: DramaPicks): DramaLine[] {
  var out: DramaLine[] = [];
  // 纸上写的什么，不算名字
  var bare = function (l: DramaLine): string { return l.t.split(s.persons!.qing.name).join("").split(s.persons!.mei.name).join(""); };
  for (var i = 0; i < (items || []).length; i++) {
    var got = dramaItem(s, c, items![i], role, picks), twin = items![i].twin;
    // 不是纸上写的、是嘴里说的：比引号里那句
    var quote = function (l: DramaLine): string { return l.v ? bare(l) : (/「.*」/.exec(l.t) || [""])[0]; };
    if (twin && got.length === 1 && quote(got[0]) && out.some(function (l) { return !!l.v === !!got[0].v && quote(l) === quote(got[0]); })) got = [{ t: dramaFill(s, c, twin, role, 0) || twin }];
    out = out.concat(got);
  }
  return out;
}

function dramaOf(c: Content, id: string | null): Drama | null {
  return (id && c.drama && c.drama.list[id]) || null;
}

/** 一件事刚开始：弹卡之前各人要看的几句。没有就是 null */
function dramaBefore(s: LifeState, c: Content, pe: PendingEvent): DramaView | null {
  var sc = dramaOf(c, pe.eventId);
  if (!sc || !sc.before || !s.persons) return null;
  var out: DramaView = {}, any = false;
  for (var i = 0; i < pe.roles.length; i++) {
    var lines = dramaLines(s, c, sc.before, pe.roles[i], { both: pe.roles.length > 1 });
    if (lines.length) { out[pe.roles[i]] = lines; any = true; }
  }
  return any ? out : null;
}

/** 一件事定了：各人选完以后看的几句。一个人已经走了的，看见的是 watch 里的那一句 */
function dramaAfter(s: LifeState, c: Content, e: LogEntry): DramaView | null {
  if (!s.persons) return null;
  var out: DramaView = {}, any = false;
  var picks: DramaPicks = { qing: e.choices.qing, mei: e.choices.mei };
  picks.both = !!e.events.qing && e.events.qing === e.events.mei && !!picks.qing && !!picks.mei;
  var ev = picks.both && dramaOf(c, e.events.qing) ? lifeFindEvent(c, e.events.qing!) : null;
  if (ev && picks.qing && picks.mei) picks.same = lifeRoad(ev, picks.qing) === lifeRoad(ev, picks.mei);
  for (var i = 0; i < ROLES.length; i++) {
    var r = ROLES[i], o = lifeOther(r);
    var lines: DramaLine[] = [];
    if (e.kind === "death") lines = dramaLines(s, c, (dramaOf(c, DRAMA_DEATH) || {}).after, e.gone || r, {}); // 两个人看的是同一句，都从走了的那个人说
    else if (e.kind === "mirror" || e.kind === "solo" || e.kind === "milestone") {
      var sc = dramaOf(c, e.events[r] || e.events[o]);
      if (!sc) continue;
      if (e.events[r]) lines = dramaLines(s, c, sc.after, r, picks);
      else if (!s.persons[r].alive && sc.watch) lines = dramaLines(s, c, [{ ta: sc.watch }], r, picks);
      else if (s.persons[r].alive && sc.other) lines = dramaLines(s, c, [{ ta: sc.other }], r, picks);
    }
    if (lines.length) { out[r] = lines; any = true; }
  }
  return any ? out : null;
}

/** 发出去的那几条日志：是重场戏的挂上 drama（另抄一份，长卷里那一份不动） */
function dramaEntries(s: LifeState | null, c: Content, entries: LogEntry[]): LogEntry[] {
  if (!s || !c.drama) return entries;
  return entries.map(function (e) {
    var v = dramaAfter(s, c, e);
    if (!v) return e;
    var copy: any = {};
    for (var k in e) copy[k] = (e as any)[k];
    copy.drama = v;
    return copy as LogEntry;
  });
}
