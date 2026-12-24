// 双人戏「传纸条」（八岁，上课的时候）：一个人画，一个人猜，画完换手。规矩和底子见 duo.ts。
//
// 画的人   三个词里挑一个，手指头直接在纸上画。猜的人看得见每一笔，也能拿自己的颜色往上添（打个问号、画个箭头）。
// 猜的人   八张小纸片里点一张。猜错了那张划掉，接着猜，不扣什么；结算的时候写「先猜成了什么」。
// 老师     背对着抄题，隔一阵回一次头：粉笔先停，然后转身。这时候谁的笔还在纸上走，粉笔头就飞过来，
//          这张纸条最后叫老师收走、贴在黑板边上。不算输，是另一种「怎么成的」。
//
// 服务器替着动（auto）的时候：画的照 content/duo.yaml 里的样子一笔一笔画，偶尔没听见粉笔停了；猜的真看你画的是什么：
// 拿你的笔画和八张纸片上的样子比（点云比对，见 noteApart），像谁猜谁，所以画得好 TA 真猜得着，画岔了 TA 真会猜岔。
//
// 上一世传过的（d.again）：头一张的三个词里有一个是上回那张，挑了它，纸背面透出上回的印子，照着描就是；对方那边看不见。
//
// 纸是 1000 × 640 的格子。一笔存成一串字：头一个字母是谁画的（q / m），后面四个字一个点，x、y 各两位三十六进制。

var NOTE_W = 1000;
var NOTE_H = 640;
/** 一张纸最多这么多个点、一条消息最多带这么多个点 */
var NOTE_POINTS = 700;
var NOTE_CHUNK = 60;
var NOTE_TILES = 8;
var NOTE_PICKS = 3;
/** 猜着以后亮多久再换手 */
var NOTE_SHOW = 3.2;
/** 老师：背对着抄多久（从、到）、粉笔停了多久才转身、看多久 */
var NOTE_CHALK = [6, 12];
var NOTE_WARN = 1.3;
var NOTE_LOOK = 2.4;
/** 转过来以后这么一会儿还不算（手还没来得及抬，网络也要走一趟） */
var NOTE_MERCY = 0.6;
/** 替着画的那一位：一秒走多远、两笔之间歇多久、头一笔之前想多久 */
var NOTE_AUTO_SPEED = 420;
var NOTE_AUTO_LIFT = 0.45;
var NOTE_AUTO_THINK = 1.8;
/** 替着猜的那一位：看见第一笔以后多久才开口、猜错以后多久再开口 */
var NOTE_AUTO_FIRST = 6;
var NOTE_AUTO_AGAIN = 4.5;
/** 一张画了这么久还没停手：不等 TA 歇笔了，照猜。不然一直涂下去，这一场收不了 */
var NOTE_AUTO_LONG = 40;
/** 粉笔停了、替着画的那一位没听见的机会 */
var NOTE_AUTO_DEAF = 0.16;
/** 两团点平均差多少（纸的一格是 1）以内，算「看着就是它」 */
var NOTE_SURE = 0.13;

interface NoteWord { id: string; text: string; ink: string[] }
interface DuoSceneContent { words?: NoteWord[] }

interface NoteState {
  /** 第几张纸条：0 是 lead 画，1 是另一个画 */
  turn: number;
  phase: "pick" | "draw" | "show";
  /** 这一幕从什么时候开始（钟上的秒） */
  since: number;
  /** 三个词里挑一个 */
  picks: string[];
  word: string;
  /** 猜的人面前那八张小纸片，和划掉的几张（下标） */
  tiles: string[];
  wrong: number[];
  /** 纸上的笔画；pen 是每个人手里那一笔是第几条（-1：抬着） */
  ink: string[];
  pen: { [R in Role]: number };
  points: number;
  /** 上一笔是什么时候落的 */
  inkAt: number;
  /** 老师：0 背对着、1 粉笔停了、2 转过来了；next 是下一回变是什么时候 */
  look: number;
  next: number;
  /** 叫老师看见了几回、头一回是谁 */
  caught: number;
  who: Role | null;
  /** 传完的那几张 */
  done: NoteSheet[];
  /** 上一世头一张画的：哪个词、怎么画的 */
  old?: { word: string; ink: string[] };
  /** 替着画的那一位：第几笔、笔画上走了多远；替着猜的那一位：什么时候开口 */
  auto: { stroke: number; at: number; hold: number; guess: number; asked: boolean; brave: boolean };
}

/** 一张传完的纸条。how：got 猜着了、told 凑到耳朵边上说的 */
interface NoteSheet { by: Role; word: string; ink: string[]; wrong: string[]; how: string }

interface DuoState { note?: NoteState }

// ---------- 词 ----------

function noteWords(c: Content): NoteWord[] {
  return (c.duo && c.duo.note && c.duo.note.words) || [];
}

function noteWord(c: Content, id: string): NoteWord {
  var ws = noteWords(c), key = id.charAt(0) === "@" ? "@" : id;
  for (var i = 0; i < ws.length; i++) if (ws[i].id === key) return ws[i];
  return ws[0];
}

/** 纸片上的字。「@qing」「@mei」是他俩自己：画 TA */
function noteText(s: LifeState, c: Content, id: string): string {
  if (id === "@qing") return s.persons!.qing.name;
  if (id === "@mei") return s.persons!.mei.name;
  return noteWord(c, id).text;
}

/** 从一堆里摸几个，不重样 */
function noteDraw(s: LifeState, from: string[], n: number): string[] {
  var pool = from.slice(), out: string[] = [];
  while (out.length < n && pool.length) {
    var i = Math.floor(lifeRand(s) * pool.length);
    out.push(pool[i]);
    pool = pool.slice(0, i).concat(pool.slice(i + 1));
  }
  return out;
}

function noteDrawer(d: DuoState): Role {
  return d.note!.turn === 0 ? d.lead : lifeOther(d.lead);
}

/** 换一张新纸：三个词，头一张里必有一个是「画 TA」 */
function noteFresh(s: LifeState, c: Content, d: DuoState, turn: number) {
  var n = d.note!;
  var used = n.done.map(function (x) { return x.word; }).concat(n.tiles.slice(0, turn ? 4 : 0));
  var pool = noteWords(c).map(function (w) { return w.id; }).filter(function (id) { return id !== "@" && used.indexOf(id) < 0; });
  n.turn = turn;
  n.phase = "pick";
  n.since = d.clock;
  var must = ["@" + lifeOther(noteDrawer(d))];
  if (!turn && n.old && must.indexOf(n.old.word) < 0) must.push(n.old.word);
  n.picks = noteDraw(s, noteDraw(s, pool.filter(function (id) { return must.indexOf(id) < 0; }), NOTE_PICKS - must.length).concat(must), NOTE_PICKS);
  n.word = "";
  n.tiles = [];
  n.wrong = [];
  n.ink = [];
  n.pen = { qing: -1, mei: -1 };
  n.points = 0;
  n.inkAt = d.clock;
  n.auto = { stroke: 0, at: 0, hold: d.clock + NOTE_AUTO_THINK, guess: 0, asked: false, brave: false };
  d.moved = { qing: d.clock, mei: d.clock };
}

/** 替着挑：有上一世那张，一半时候挑它 */
function noteAutoPick(s: LifeState, n: NoteState): number {
  var old = !n.turn && n.old ? n.picks.indexOf(n.old.word) : -1;
  return old >= 0 && lifeRand(s) < 0.5 ? old : Math.floor(lifeRand(s) * n.picks.length);
}

/** 这会儿画的正是上一世那张 */
function noteSame(n: NoteState): boolean {
  return !n.turn && !!n.old && n.word === n.old.word;
}

function notePick(s: LifeState, c: Content, d: DuoState, i: number, out: DuoMsg[]) {
  var n = d.note!;
  var id = n.picks[i];
  if (n.phase !== "pick" || !id) return;
  n.word = id;
  // 八张里总有他俩的名字：猜的人免不了要疑心「画的是我吗」
  var must = [id];
  for (var r = 0; r < ROLES.length; r++) if (must.indexOf("@" + ROLES[r]) < 0) must.push("@" + ROLES[r]);
  var rest = noteWords(c).map(function (w) { return w.id; }).filter(function (x) { return x !== "@" && must.indexOf(x) < 0; });
  n.tiles = noteDraw(s, must.concat(noteDraw(s, rest, NOTE_TILES - must.length)), NOTE_TILES);
  n.phase = "draw";
  n.since = d.clock;
  n.inkAt = d.clock;
  n.auto.hold = d.clock + NOTE_AUTO_THINK;
  d.moved = { qing: d.clock, mei: d.clock };
  duoTellFull(s, c, d, out);
}

// ---------- 笔 ----------

function noteNum(v: number, max: number): string {
  var t = Math.max(0, Math.min(max, Math.round(v))).toString(36);
  return t.length < 2 ? "0" + t : t;
}

function notePts(pts: number[][]): string {
  return pts.map(function (p) { return noteNum(p[0], NOTE_W) + noteNum(p[1], NOTE_H); }).join("");
}

/** 安装包发来的几个点：只认四个字一个、落在纸上的 */
function noteClean(raw: any): string {
  var t = String(raw || "").slice(0, NOTE_CHUNK * 4), out = "";
  for (var i = 0; i + 4 <= t.length; i += 4) {
    var x = parseInt(t.substr(i, 2), 36), y = parseInt(t.substr(i + 2, 2), 36);
    if (isFinite(x) && isFinite(y)) out += noteNum(x, NOTE_W) + noteNum(y, NOTE_H);
  }
  return out;
}

/** 纸上走了一截。fresh：新起的一笔 */
function noteInk(d: DuoState, role: Role, pts: string, fresh: boolean, out: DuoMsg[]) {
  var n = d.note!;
  var room = NOTE_POINTS - n.points;
  if (n.phase !== "draw" || !pts || room <= 0) return;
  pts = pts.slice(0, room * 4);
  if (fresh || n.pen[role] < 0) {
    n.ink = n.ink.concat([(role === "qing" ? "q" : "m") + pts]);
    n.pen[role] = n.ink.length - 1;
    fresh = true;
  } else {
    var at = n.pen[role];
    n.ink = n.ink.map(function (x, i) { return i === at ? x + pts : x; });
  }
  n.points += pts.length / 4;
  if (role === noteDrawer(d)) n.inkAt = d.clock;
  duoTell(d, lifeOther(role), { ink: pts, r: role, n: fresh ? 1 : 0 }, out);
  // 老师正看着呢
  if (n.look === 2 && n.next - d.clock < NOTE_LOOK - NOTE_MERCY) {
    n.caught += 1;
    if (!n.who) n.who = role;
    n.pen = { qing: -1, mei: -1 };
    n.look = 0;
    n.next = d.clock + NOTE_CHALK[1];
    duoTell(d, null, { caught: role, look: 0 }, out);
  }
}

// ---------- 猜 ----------

function noteGuess(s: LifeState, c: Content, d: DuoState, i: number, out: DuoMsg[]) {
  var n = d.note!;
  if (n.phase !== "draw" || !(i >= 0 && i < n.tiles.length) || n.wrong.indexOf(i) >= 0) return;
  if (n.tiles[i] === n.word) { noteTurnOver(s, c, d, "got", out); return; }
  n.wrong = n.wrong.concat([i]);
  duoTell(d, null, { wrong: i }, out);
  if (n.wrong.length >= n.tiles.length - 1) noteTurnOver(s, c, d, "told", out);
}

/** 这一张传完了：亮一会儿 */
function noteTurnOver(s: LifeState, c: Content, d: DuoState, how: string, out: DuoMsg[]) {
  var n = d.note!;
  n.done = n.done.concat([{ by: noteDrawer(d), word: n.word, ink: n.ink, wrong: n.wrong.map(function (i) { return n.tiles[i]; }), how: how }]);
  n.phase = "show";
  n.since = d.clock;
  n.pen = { qing: -1, mei: -1 };
  n.look = 0;
  duoTellFull(s, c, d, out);
}

/** 一笔一笔摊成点，挪到中间、缩成一样大 */
function noteCloud(ink: string[], only: string | null): number[][] {
  var segs: number[][] = [], total = 0;
  for (var i = 0; i < ink.length; i++) {
    if (only && ink[i].charAt(0) !== only) continue;
    var px = 0, py = 0;
    for (var j = 1; j + 4 <= ink[i].length; j += 4) {
      var x = parseInt(ink[i].substr(j, 2), 36), y = parseInt(ink[i].substr(j + 2, 2), 36);
      if (j > 1) {
        var l = Math.sqrt((x - px) * (x - px) + (y - py) * (y - py));
        if (l > 0) { segs.push([px, py, x, y, l]); total += l; }
      }
      px = x; py = y;
    }
  }
  var N = 28, pts: number[][] = [];
  if (total <= 0) return pts;
  var step = total / N, need = step / 2, run = 0;
  for (var k = 0; k < segs.length && pts.length < N; k++) {
    var g = segs[k];
    while (run + g[4] >= need && pts.length < N) {
      var f = (need - run) / g[4];
      pts.push([g[0] + (g[2] - g[0]) * f, g[1] + (g[3] - g[1]) * f]);
      need += step;
    }
    run += g[4];
  }
  var x0 = 1e9, y0 = 1e9, x1 = -1e9, y1 = -1e9;
  for (var p = 0; p < pts.length; p++) { x0 = Math.min(x0, pts[p][0]); x1 = Math.max(x1, pts[p][0]); y0 = Math.min(y0, pts[p][1]); y1 = Math.max(y1, pts[p][1]); }
  var size = Math.max(x1 - x0, y1 - y0, 1);
  return pts.map(function (q) { return [(q[0] - (x0 + x1) / 2) / size, (q[1] - (y0 + y1) / 2) / size]; });
}

/** 两团点有多不像：每个点找对面最近的那个，两头各算一遍取大的 */
function noteApart(a: number[][], b: number[][]): number {
  if (!a.length || !b.length) return 9;
  var one = function (p: number[][], q: number[][]) {
    var sum = 0;
    for (var i = 0; i < p.length; i++) {
      var best = 9;
      for (var j = 0; j < q.length; j++) {
        var dx = p[i][0] - q[j][0], dy = p[i][1] - q[j][1], dd = dx * dx + dy * dy;
        if (dd < best) best = dd;
      }
      sum += Math.sqrt(best);
    }
    return sum / p.length;
  };
  return Math.max(one(a, b), one(b, a));
}

/** 看着最像哪一张：[下标, 差多少]。划掉的不看 */
function noteLike(c: Content, d: DuoState): [number, number] {
  var n = d.note!;
  var mine = noteCloud(n.ink, noteDrawer(d) === "qing" ? "q" : "m");
  var best = -1, gap = 9;
  for (var i = 0; i < n.tiles.length; i++) {
    if (n.wrong.indexOf(i) >= 0) continue;
    var a = noteApart(mine, noteCloud(noteWord(c, n.tiles[i]).ink, null));
    if (a < gap) { gap = a; best = i; }
  }
  return [best, gap];
}

// ---------- 服务器替着动 ----------

/** 替着画：照样子一笔一笔走，老师要回头就停手 */
function noteAutoDraw(s: LifeState, c: Content, d: DuoState, role: Role, dt: number, out: DuoMsg[]) {
  var n = d.note!;
  if (n.phase === "pick") {
    if (d.clock - n.since > NOTE_AUTO_THINK) notePick(s, c, d, noteAutoPick(s, n), out);
    return;
  }
  if (n.phase !== "draw" || (n.look > 0 && !n.auto.brave) || d.clock < n.auto.hold) return;
  var strokes = noteWord(c, n.word).ink;
  if (n.auto.stroke >= strokes.length) return;
  var st = strokes[n.auto.stroke];
  var fresh = n.auto.at === 0;
  var go = NOTE_AUTO_SPEED * dt, pts = "", i = 1 + n.auto.at * 4;
  var px = -1, py = -1;
  while (i + 4 <= st.length && (go > 0 || pts === "")) {
    var x = parseInt(st.substr(i, 2), 36), y = parseInt(st.substr(i + 2, 2), 36);
    if (px >= 0) go -= Math.sqrt((x - px) * (x - px) + (y - py) * (y - py));
    pts += noteNum(x + (lifeRand(s) - 0.5) * 9, NOTE_W) + noteNum(y + (lifeRand(s) - 0.5) * 9, NOTE_H);
    px = x; py = y;
    i += 4;
    n.auto.at += 1;
  }
  noteInk(d, role, pts, fresh, out);
  if (i + 4 > st.length) { n.auto.stroke += 1; n.auto.at = 0; n.auto.hold = d.clock + NOTE_AUTO_LIFT; n.pen[role] = -1; }
}

/** 替着猜：等看见几笔再开口。像得很就猜它；不像又画了半天，也硬猜一个 */
function noteAutoGuess(s: LifeState, c: Content, d: DuoState, role: Role, out: DuoMsg[]) {
  var n = d.note!;
  if (n.phase !== "draw" || n.points < 6 || n.look === 2) return;
  if (!n.auto.guess) { n.auto.guess = d.clock + NOTE_AUTO_FIRST; return; }
  if (d.clock < n.auto.guess) return;
  n.auto.guess = d.clock + NOTE_AUTO_AGAIN;
  var like = noteLike(c, d);
  var resting = d.clock - n.inkAt > 2.5;
  // 没把握、那边又还在画：先在纸边上打个问号
  if (like[1] > NOTE_SURE && !resting && !n.auto.asked) {
    n.auto.asked = true;
    noteInk(d, role, notePts([[868, 118], [876, 92], [900, 80], [926, 90], [932, 116], [916, 140], [900, 158], [898, 186]]), true, out);
    n.pen[role] = -1;
    noteInk(d, role, notePts([[897, 212], [901, 218]]), true, out);
    n.pen[role] = -1;
    return;
  }
  if (like[1] > NOTE_SURE && !resting && d.clock - n.since < NOTE_AUTO_LONG) return;
  noteGuess(s, c, d, like[0], out);
}

// ---------- 这一场 ----------

var DUO_NOTE: DuoScene = {
  open: function (s, c, d) {
    d.note = {
      turn: 0, phase: "pick", since: 0, picks: [], word: "", tiles: [], wrong: [], ink: [], pen: { qing: -1, mei: -1 }, points: 0, inkAt: 0,
      look: 0, next: 9, caught: 0, who: null, done: [], auto: { stroke: 0, at: 0, hold: 0, guess: 0, asked: false, brave: false },
    };
    var past = againDuo(s, "note"), id = past && past.word;
    if (id === "@") d.note.old = { word: "@" + lifeOther(d.lead), ink: past!.ink || [] };
    else if (id && noteWord(c, id).id === id) d.note.old = { word: id, ink: past!.ink || [] };
    noteFresh(s, c, d, 0);
  },

  input: function (s, c, d, role, body, out) {
    var n = d.note!;
    var mine = noteDrawer(d) === role;
    if (typeof body.pick === "number") { if (mine) notePick(s, c, d, body.pick, out); return; }
    if (typeof body.guess === "number") { if (!mine) noteGuess(s, c, d, body.guess, out); return; }
    if (body.tell) { if (mine && n.phase === "draw") noteTurnOver(s, c, d, "told", out); return; }
    if (typeof body.ink === "string") noteInk(d, role, noteClean(body.ink), !!body.n, out);
    if (body.up) { n.pen[role] = -1; duoTell(d, lifeOther(role), { up: 1, r: role }, out); }
  },

  step: function (s, c, d, dt, out) {
    var n = d.note!;
    if (n.phase === "show") {
      if (d.clock - n.since < NOTE_SHOW) return null;
      if (n.turn === 0) { noteFresh(s, c, d, 1); duoTellFull(s, c, d, out); return null; }
      return noteHow(n);
    }
    var drawer = noteDrawer(d), other = lifeOther(drawer);
    // 老师只在有人画的时候走动
    if (n.phase === "draw" && n.points > 0 && d.clock >= n.next) {
      n.look = (n.look + 1) % 3;
      n.next = d.clock + (n.look === 1 ? NOTE_WARN : n.look === 2 ? NOTE_LOOK : NOTE_CHALK[0] + lifeRand(s) * (NOTE_CHALK[1] - NOTE_CHALK[0]));
      if (n.look === 1) n.auto.brave = !n.caught && lifeRand(s) < NOTE_AUTO_DEAF;
      duoTell(d, null, { look: n.look }, out);
    }
    if (d.auto[drawer]) noteAutoDraw(s, c, d, drawer, dt, out);
    if (d.auto[other]) noteAutoGuess(s, c, d, other, out);
    return null;
  },

  full: function (s, c, d, role) {
    var n = d.note!;
    var mine = noteDrawer(d) === role, open = n.phase === "show";
    var say = function (id: string) { return noteText(s, c, id); };
    return {
      turn: n.turn, phase: n.phase, by: noteDrawer(d),
      picks: mine && n.phase === "pick" ? n.picks.map(say) : [],
      word: (mine || open) && n.word ? say(n.word) : "",
      tiles: n.tiles.map(say), wrong: n.wrong, ink: n.ink, look: n.look, caught: n.caught,
      how: open ? n.done[n.done.length - 1].how : "",
      // 上一世那张：三个词里是哪一个、纸背面的印子。猜的人等亮出来了才看得见
      mark: mine && n.phase === "pick" && !n.turn && n.old ? n.picks.indexOf(n.old.word) : -1,
      old: noteSame(n) && (mine || open) ? n.old!.ink : [],
    };
  },

  owes: function (d, role) {
    var n = d.note!;
    if (n.phase === "show") return 0;
    if (noteDrawer(d) === role) return n.phase === "pick" || n.points === 0 ? d.clock - n.since : 0;
    return n.phase === "draw" && n.points > 0 ? d.clock - n.inkAt : 0;
  },

  /** 没人在场的那几世：两张都照样子画，猜没猜着看默契 */
  dice: function (s, c, d) {
    var n = d.note!;
    while (n.done.length < 2) {
      if (n.phase === "show" || n.done.length > n.turn) noteFresh(s, c, d, 1);
      if (n.phase === "pick") notePick(s, c, d, noteAutoPick(s, n), []);
      var miss: number[] = [];
      for (var i = 0; i < n.tiles.length && miss.length < 2; i++) if (n.tiles[i] !== n.word && lifeRand(s) > 0.6 + 0.35 * tandemShare(s, c)) miss.push(i);
      n.wrong = miss;
      n.ink = noteWord(c, n.word).ink.map(function (x) { return (noteDrawer(d) === "qing" ? "q" : "m") + x.slice(1); });
      noteTurnOver(s, c, d, "got", []);
    }
    return noteHow(n);
  },

  keep: function (s, c, d) {
    var n = d.note!;
    var say = function (id: string) { return noteText(s, c, id); };
    var keep = {
      caught: n.caught, who: n.who,
      sheets: n.done.map(function (x) { return { by: x.by, id: x.word, word: say(x.word), ink: x.ink, wrong: x.wrong.map(say), how: x.how }; }),
    };
    var words: { [k: string]: string } = { x: n.done.length ? say(n.done[0].word) : "", y: n.done.length > 1 ? say(n.done[1].word) : "", z: "", w: "" };
    // z：头一回猜岔成了什么；w：那一张本来画的是什么；c：谁叫老师看见的
    for (var i = 0; i < n.done.length && !words.z; i++) if (n.done[i].wrong.length) { words.z = say(n.done[i].wrong[0]); words.w = say(n.done[i].word); }
    for (var j = 0; j < n.done.length; j++) if (n.done[j].how === "told" && !words.t) words.t = say(n.done[j].word);
    words.c = n.who ? s.persons![n.who].name : "";
    return { keep: keep, words: words };
  },
};

/** 怎么成的：叫老师收走了 / 又是上一世那张，还猜着了 / 有一张是凑到耳朵边上说的 / 都是一眼猜着 / 猜岔过 */
function noteHow(n: NoteState): string {
  if (n.caught) return "caught";
  if (n.old && n.done[0].word === n.old.word && n.done[0].how === "got") return "same";
  if (n.done.some(function (x) { return x.how === "told"; })) return "told";
  return n.done.every(function (x) { return !x.wrong.length; }) ? "quick" : "wrong";
}
