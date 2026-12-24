// 第二世不重样：老戏认得他们（docs/DUET.md 第十一节）。纯函数，不依赖 Nakama。
//
// 一世约一个半钟头，两个人很可能一个周末就玩到第二世。走完一世，从长卷里抄下一小页「上回是怎么演的」，跟着小传（PastLife）走：
//   duo   每场双人戏：谁拿的头一样家什、怎么成的、串供问过哪几道、传过的那张画。下一世换另一个人先来，每场多一处头一世没有的小岔（duo_*.ts 里认 d.again）
//   did   随机碰上过哪些老事：下一世先让没见过的来（一人半句、猜拳、一二三见 talk.ts 的 talkDue，别的见 world.ts 的 worldStartDay）
//   back  到最后也没给对方看着的那张画（没有就是最后贴过的那张）：下一世还能贴（back.ts）
// 都是可选字段：老存档没有，就当头一回演。画只有最近一世的留着，再早的只留字。

/** 传下去的画最多几个点。传纸条的画一张能有七百，描个印子用不着那么密 */
var AGAIN_POINTS = 220;

/** 上一世见过的老事，随机抽的时候分量剩几成 */
var AGAIN_SEEN = 0.12;

interface DuoPast {
  lead: Role;
  out: string;
  /** 串供：问过的题 */
  asks?: string[];
  /** 传纸条：头一张画的是哪个词（@ 是画 TA）、怎么画的 */
  word?: string;
  ink?: string[];
  /** 后半夜：守着的那个（睡得少的） */
  kept?: Role;
}
interface PastBack { ink: string[]; /** 到最后对方也没看着 */ lost?: boolean }
interface PastLife {
  /** 键是哪一场；串供一场一件事，键是事件 id */
  duo?: { [key: string]: DuoPast };
  did?: string[];
  /** 键是画的那个人 */
  back?: { [R in Role]?: PastBack };
}

/** 这场戏记在哪个键底下 */
function againKey(scene: string, eventId: string | null | undefined): string {
  return scene === "alibi" ? eventId || scene : scene;
}

/** 上回演这一场是什么样（从最近的一世往前找）；没演过是 null */
function againDuo(s: LifeState, scene: string, eventId?: string): DuoPast | null {
  var past = s.legacy ? s.legacy.past : [], key = againKey(scene, eventId);
  for (var i = past.length - 1; i >= 0; i--) if (past[i].duo && past[i].duo![key]) return past[i].duo![key];
  return null;
}

/** 串供这件事，每道题最近是几世以前问的（1 是上一世）；没问过的不在里头 */
function againAsked(s: LifeState, eventId: string): { [ask: string]: number } {
  var past = s.legacy ? s.legacy.past : [], out: { [ask: string]: number } = {};
  for (var i = past.length - 1; i >= 0; i--) {
    var d = past[i].duo && past[i].duo![eventId], asks = (d && d.asks) || [];
    for (var j = 0; j < asks.length; j++) if (!out[asks[j]]) out[asks[j]] = past.length - i;
  }
  return out;
}

/** 上一世碰上过的老事 */
function againDid(s: LifeState): string[] {
  var past = s.legacy ? s.legacy.past : [], last = past[past.length - 1];
  return (last && last.did) || [];
}

/** 随机抽老事的时候乘在分量上：上一世见过的少来。不是不来：岁数里只剩它了，还是它 */
function againWeight(did: string[], id: string): number {
  return did.length && did.indexOf(id) >= 0 ? AGAIN_SEEN : 1;
}

/** 上一世他画的、还能再贴一回的那张；这一世贴过了就没有了 */
function againBack(s: LifeState, giver: Role): PastBack | null {
  var past = s.legacy ? s.legacy.past : [], last = past[past.length - 1], x = last && last.back && last.back[giver];
  if (!x) return null;
  var on = s.back && s.back.on && s.back.on[lifeOther(giver)];
  if (on && on.past) return null;
  for (var i = 0; i < s.log.length; i++) { var b = s.log[i].back; if (b && b.past && b.by === giver) return null; }
  return x;
}

/** 画抽稀：一笔隔几个点留一个，头尾都在 */
function againThin(ink: string[], most: number): string[] {
  var n = 0;
  for (var i = 0; i < ink.length; i++) n += (ink[i].length - 1) / 4;
  var every = Math.ceil(n / most);
  if (every <= 1) return ink.slice();
  return ink.map(function (x) {
    var out = x.charAt(0), last = (x.length - 1) / 4 - 1;
    for (var k = 0; k <= last; k++) if (k % every === 0 || k === last) out += x.substr(1 + k * 4, 4);
    return out;
  });
}

function againDuoOf(c: Content, e: LogEntry): DuoPast {
  var x = e.duo!, keep = x.keep || {}, out: DuoPast = { lead: x.lead, out: x.out };
  if (keep.rows) out.asks = keep.rows.map(function (r: any) { return r.id; });
  if (x.scene === "note" && keep.sheets && keep.sheets[0]) {
    var sheet = keep.sheets[0], hit = noteWords(c).filter(function (w) { return w.id === sheet.id || w.text === sheet.word; })[0];
    out.word = hit && hit.id !== "@" ? hit.id : "@"; // 词表里没有的，是谁的名字
    out.ink = againThin(sheet.ink, AGAIN_POINTS);
  }
  if (x.scene === "ward" && keep.naps) {
    var slept = function (r: Role) { return (keep.naps[r] || []).reduce(function (n: number, k: number[]) { return n + k[1] - k[0]; }, 0); };
    if (slept("qing") !== slept("mei")) out.kept = slept("qing") < slept("mei") ? "qing" : "mei";
  }
  return out;
}

/** 走完一世（legacy.ts 的 legacyAbsorb）：把上面几样抄进小传 */
function againKeep(s: LifeState, c: Content, page: PastLife): void {
  var duo: { [key: string]: DuoPast } = {}, did: string[] = [], back: { [R in Role]?: PastBack } = {};
  for (var i = 0; i < s.log.length; i++) {
    var e = s.log[i], id = e.events.qing || e.events.mei, ids = [e.events.qing, e.events.mei];
    if (e.duo) duo[againKey(e.duo.scene, id)] = againDuoOf(c, e);
    for (var j = 0; j < 2; j++) { // 主线和关口世世都来，双人戏另有一页，只记随机碰上的
      var x = ids[j];
      if ((e.kind === "mirror" || e.kind === "solo") && x && did.indexOf(x) < 0 && lifeHasEvent(c, x) && !storyFindEvent(c, x) && !lifeFindEvent(c, x).duo) did.push(x);
    }
    if (e.back && (e.back.how === "lost" || !(back[e.back.by] && back[e.back.by]!.lost))) {
      back[e.back.by] = { ink: againThin(e.back.ink, AGAIN_POINTS) };
      if (e.back.how === "lost") back[e.back.by]!.lost = true;
    }
  }
  if (Object.keys(duo).length) page.duo = duo;
  if (did.length) page.did = did;
  if (back.qing || back.mei) page.back = back;
}

/** 再早的那几世：画和碰上过什么不留了，存档别一世比一世大 */
function againFade(page: PastLife): PastLife {
  if (!page.back && !page.did && !(page.duo && page.duo.note && page.duo.note.ink)) return page;
  var out: any = {};
  for (var k in page) if (k !== "back" && k !== "did") out[k] = (page as any)[k];
  if (page.duo && page.duo.note) {
    out.duo = {};
    for (var key in page.duo) out.duo[key] = page.duo[key];
    var n = page.duo.note;
    out.duo.note = { lead: n.lead, out: n.out, word: n.word };
  }
  return out;
}

/** 发给客户端的那一份传承：上回怎么演的、碰上过什么、画，都不带。画到最后也没让对方看着，不能从快照里漏出去；各场要用的，那场戏自己给 */
function againSight(lg: Legacy): Legacy {
  var out: any = {};
  for (var k in lg) out[k] = (lg as any)[k];
  out.past = lg.past.map(function (p) {
    var one: any = {};
    for (var k in p) if (k !== "duo" && k !== "did" && k !== "back") one[k] = (p as any)[k];
    return one;
  });
  return out;
}

/** 存档修复（legacyRepair）：演的那件事、那场戏没有了，不记着；有这一页之前就走完、还没投胎的一世，补抄一页 */
function againRepair(s: LifeState, c: Content, notes: string[]): void {
  var past = legacyOf(s).past, last = past[past.length - 1];
  if (s.phase === "ended" && s.left && last && last.life === s.life && !last.duo && s.log.some(function (e) { return !!e.duo; })) {
    againKeep(s, c, last);
    notes.push("第 " + last.life + " 世走完时还没有「上回怎么演的」，补记");
  }
  for (var i = 0; i < past.length; i++) {
    var p = past[i];
    if (p.did) p.did = p.did.filter(function (id) { return lifeHasEvent(c, id); });
    for (var key in p.duo || {}) {
      if (duoScene(key) && key !== "alibi" || lifeHasEvent(c, key)) continue;
      notes.push("legacy.past.duo " + key + " 已不存在，摘掉");
      delete p.duo![key];
    }
  }
}
