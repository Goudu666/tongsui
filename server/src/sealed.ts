// 封着的一行字（content/sealed.yaml，设计说明见 docs/SEALED.md）。纯函数，不依赖 Nakama。
//
// 八岁埋铁皮盒子那天、十来岁课本里夹纸条那天，两个人各写一行字给对方，封起来，老了才拆。
// 联机时写的是两个真人，所以这里只有一条要紧的规矩：封着的时候，谁也看不到上头写了什么。
//   发出去的只有 sealedView()：封着的只说「谁写的、写没写完」，字一个都不带；snapshot() 把 LifeState.sealed 整个摘掉。
//   写的人自己也看不到、改不了：封上就是封上了（sealedWrite 只认还空着的）。
//   长卷、日志、服务器日志里都不记字，拆开的那一刻才写进长卷。
//
// 一张纸的一生：open（摆着，能写）→ sealed（写完了，或者过了岁数空着）→ dug（挖出来了，等收信的人拆）→ read（拆了，两边都看得见）。
//   一个人先走了：留下的人拆 TA 写的那张；写给走了的人的那张留着，等两个人都走完，在结局页上由 TA 自己拆（sealedRead 的 ended）。
//   没挖、没拆的：带进下一世（sealedCarry），从 past 那几件事里挖出来，n 是写的那一世。
//
// 不写字的人生一步不差：影子、机器人从不写（写只能走 OP.SEALED），不吃 s.rng，不动属性、亲近、长卷（sealed.test 钉着）。
// 记在 LifeState.sealed（可选字段，用到才建，旧存档不用升版本）。整条换掉，不就地改（goja 宿主对象的规矩）。

type SealedKind = "box" | "note";

interface SealedRule {
  flag: string;
  /** 写了字的那个人身上打的标记：剧情里兜底的那封信看见它就不念 */
  wrote: string;
  from: number;
  until: number;
  /** 过完就拆的那几件事，build-content.mjs 按章节和 id 开头算好的 */
  dig: string[];
  stay: string[];
  memory: string;
  mine: string[];
  pal: { text: string; flags: string[] }[];
}

interface SealedContent {
  max: number;
  mood: number;
  moodAlone: number;
  close: number;
  past: string[];
  pastStay: string[];
  pastBoost: number;
  kinds: { [k: string]: SealedRule };
}

interface SealedSlip {
  k: SealedKind;
  from: Role;
  /** 写的那一世 */
  n: number;
  /** 几岁摆出来的、几岁写的、几岁拆的（0 是还没有） */
  at: number;
  wrote: number;
  opened: number;
  text: string;
  st: "open" | "sealed" | "dug" | "read";
  /** 挖到了，两个人都说再埋回去：这一世走完也不翻出来，留给下一世 */
  stay?: boolean;
}

interface Content { sealed?: SealedContent }
interface LifeState { sealed?: SealedSlip[] }

/** 长卷上的一条（kind "sealed"）：拆开了。past：上一世写的 */
interface SealedLogInfo { k: SealedKind; from: Role; text: string; wrote: number; past?: boolean }
interface LogEntry { sealed?: SealedLogInfo }

/** 发给客户端的一张。text、wrote 只有拆开了才有；past 是上一世写的；gone 是写的人已经不在了 */
interface SealedCard { k: SealedKind; from: Role; n: number; at: number; st: SealedSlip["st"]; past: boolean; can?: boolean; text?: string; wrote?: number; opened?: number }

/** 带着往下走的最多几张（一世四张） */
var SEALED_KEEP = 8;

function sealedRule(c: Content, k: string): SealedRule | null {
  return (c.sealed && c.sealed.kinds[k]) || null;
}

function sealedList(s: LifeState): SealedSlip[] {
  return s.sealed || [];
}

function sealedLife(s: LifeState): number {
  return s.life || 1;
}

function sealedWith(x: SealedSlip, d: { [k: string]: any }): SealedSlip {
  var o: any = {};
  for (var k in x) o[k] = (x as any)[k];
  for (var j in d) o[j] = d[j];
  return o as SealedSlip;
}

/** 收拾玩家打的字：换行和看不见的字符去掉，空白并成一个，按字（不是按编码单位）截到 max 个 */
function sealedClean(raw: unknown, max: number): string {
  if (typeof raw !== "string") return "";
  var t = raw.slice(0, 400).replace(/[\u0000-\u001f\u007f-\u009f\u200b-\u200f\u2028-\u202e\u2060-\u206f\ufeff]/g, " ").replace(/\s+/g, " ").replace(/^ | $/g, "");
  var out = "", n = 0;
  for (var i = 0; i < t.length && n < max; i++, n++) {
    var u = t.charCodeAt(i);
    var pair = u >= 0xd800 && u <= 0xdbff && i + 1 < t.length && t.charCodeAt(i + 1) >= 0xdc00 && t.charCodeAt(i + 1) <= 0xdfff;
    if (!pair && u >= 0xd800 && u <= 0xdfff) { n--; continue; } // 落单的半个字
    out += pair ? t.charAt(i) + t.charAt(++i) : t.charAt(i);
  }
  return out.replace(/ $/, "");
}

/** 这张纸这会儿还写得了：摆着、没过岁数、写的人在 */
function sealedCan(s: LifeState, c: Content, x: SealedSlip): boolean {
  var r = sealedRule(c, x.k);
  return !!r && s.phase === "life" && !!s.persons && x.st === "open" && x.n === sealedLife(s) && s.persons[x.from].alive && lifeAgeAt(s.turn) < r.until;
}

/** 一件事刚过完（world.ts 的 worldSettle）：该摆纸的摆纸，该挖出来的挖出来 */
function sealedAfterEvent(s: LifeState, c: Content, pe: PendingEvent): void {
  var C = c.sealed;
  if (!C || !s.persons) return;
  var age = lifeAgeAt(s.turn), life = sealedLife(s);
  var list = sealedList(s);
  var next = list;
  var both = s.persons.qing.alive && s.persons.mei.alive;
  var stays = function (ids: string[]) { return pe.roles.length > 0 && pe.roles.every(function (r) { return ids.indexOf(pe.choices[r]!) >= 0; }); };
  for (var k in C.kinds) {
    var R = C.kinds[k];
    var mine = next.filter(function (x) { return x.k === k && x.n === life; });
    if (!mine.length) {
      if (both && age >= R.from && age < R.until && lifeHasFlag(s.persons.qing, R.flag) && lifeHasFlag(s.persons.mei, R.flag))
        next = next.concat(ROLES.map(function (r) { return { k: k as SealedKind, from: r, n: life, at: age, wrote: 0, opened: 0, text: "", st: "open" as "open" }; }));
    } else if (R.dig.indexOf(pe.eventId) >= 0) {
      if (stays(R.stay)) next = next.map(function (x) { return x.k === k && x.n === life && x.st !== "read" ? sealedWith(x, { stay: true }) : x; });
      else next = sealedDig(next, function (x) { return x.k === k && x.n === life; });
    }
  }
  if (C.past.indexOf(pe.eventId) >= 0 && !stays(C.pastStay)) next = sealedDig(next, function (x) { return x.n < life; });
  if (next !== list) s.sealed = next;
}

/** 挖出来：两张都空着的当没有过，不摆出来让人白拆 */
function sealedDig(list: SealedSlip[], which: (x: SealedSlip) => boolean): SealedSlip[] {
  var hit = list.filter(function (x) { return which(x) && (x.st === "open" || x.st === "sealed"); });
  if (!hit.length) return list;
  var worth = hit.some(function (x) { return x.text !== ""; });
  return list.map(function (x) { return hit.indexOf(x) < 0 ? x : sealedWith(x, { st: worth ? "dug" : "read" }); });
}

/** 两个人都走完了（sim.ts 收尾）：这一世没碰上挖盒子那件事的，收拾屋子的时候翻出来，在结局页上拆。
 *  真人写的那一行，不能因为那天没走到河边就再也见不着；自己说了埋回去的才留给下一世 */
function sealedLast(s: LifeState, c: Content): void {
  if (!c.sealed || !s.sealed) return;
  var life = sealedLife(s);
  for (var k in c.sealed.kinds) s.sealed = sealedDig(s.sealed, function (x) { return x.k === k && x.n === life && !x.stay; });
}

/** 写上，封死。返回错在哪；封上了就再也改不了 */
function sealedWrite(s: LifeState, c: Content, role: Role, k: unknown, raw: unknown): string | null {
  var list = sealedList(s);
  for (var i = 0; i < list.length; i++) {
    var x = list[i];
    if (x.k !== k || x.from !== role || x.n !== sealedLife(s)) continue;
    if (!sealedCan(s, c, x)) return "封上了，改不了";
    var text = sealedClean(raw, c.sealed!.max);
    if (!text) return "还一个字没写";
    s.sealed = list.map(function (y) { return y === x ? sealedWith(x, { text: text, wrote: lifeAgeAt(s.turn), st: "sealed" }) : y; });
    lifeAddFlags(s.persons![role], [sealedRule(c, x.k)!.wrote]);
    return null;
  }
  return "这会儿没有纸可写";
}

/** 能拆这张的人：收信的那个。活着的时候挖出来就能拆；走了的人等这一世走完 */
function sealedMayRead(s: LifeState, x: SealedSlip, role: Role): boolean {
  if (x.st !== "dug" || x.from === role || !s.persons) return false;
  return s.phase === "ended" || (s.phase === "life" && s.persons[role].alive);
}

/** 拆开对方写的那张。看见字的人心情好一截，两个人亲近一点，长卷上记下来 */
function sealedRead(s: LifeState, c: Content, role: Role, k: unknown, n: unknown): { error?: string; entry?: LogEntry } {
  var list = sealedList(s);
  for (var i = 0; i < list.length; i++) {
    var x = list[i];
    if (x.k !== k || x.n !== Number(n) || !sealedMayRead(s, x, role)) continue;
    var me = s.persons![role], other = s.persons![x.from];
    var age = s.phase === "ended" ? me.diedAtAge || lifeAgeAt(s.turn) : lifeAgeAt(s.turn);
    var past = x.n < sealedLife(s);
    s.sealed = list.map(function (y) { return y === x ? sealedWith(x, { st: "read", opened: age }) : y; });
    if (!x.text) return {};
    var C = c.sealed!, R = sealedRule(c, x.k);
    if (s.phase === "life") {
      lifeApplySelf(me, { mood: other.alive ? C.mood : C.moodAlone });
      if (other.alive) lifeApplyBond(s, c, { close: C.close });
    }
    if (R && !past && !s.memories.some(function (m) { return m.eventId === "sealed_" + x.k; })) s.memories.push({ title: R.memory, eventId: "sealed_" + x.k, turn: s.turn, age: age, vivid: 3 });
    var entry = lifeEntry(s, "sealed", (past ? "上一世，" : x.wrote + " 岁那年，") + other.name + "写的：「" + x.text + "」");
    entry.age = age;
    entry.sealed = { k: x.k, from: x.from, text: x.text, wrote: x.wrote };
    if (past) entry.sealed.past = true;
    s.log.push(entry);
    return { entry: entry };
  }
  return { error: "这张这会儿拆不了" };
}

/** 发给客户端的那几张。两个人看到的是同一份：封着的没有字，也不说空没空着。什么都没有返回 null */
function sealedView(s: LifeState, c: Content): SealedCard[] | null {
  if (!c.sealed || s.phase === "roll") return null;
  var list = sealedList(s), out: SealedCard[] = [];
  var life = sealedLife(s);
  for (var i = 0; i < list.length; i++) {
    var x = list[i];
    // 上一世没挖出来的不告诉人（挖着了才知道）；写和拆都是空的那种（两张白纸）也不提
    if (x.n < life && x.st !== "dug" && x.st !== "read") continue;
    var can = sealedCan(s, c, x);
    var o: SealedCard = { k: x.k, from: x.from, n: x.n, at: x.at, st: x.st === "open" && !can ? "sealed" : x.st, past: x.n < life };
    if (can) o.can = true;
    if (x.st === "read") {
      if (!x.opened) continue;
      o.text = x.text;
      o.wrote = x.wrote;
      o.opened = x.opened;
    }
    out.push(o);
  }
  return out.length ? out : null;
}

/** 这个人这会儿有没有纸摆在手里（写或者拆）：房间据此让日子停一停（room.ts 的 roomRuns） */
function sealedBusy(s: LifeState, c: Content, role: Role): boolean {
  return sealedList(s).some(function (x) { return (x.from === role && sealedCan(s, c, x)) || x.st === "dug"; });
}

/** 换世：写了字、没拆的带走。说了埋回去的，和结局那一刻摆在眼前也没去拆的，照样埋着 */
function sealedCarry(s: LifeState): SealedSlip[] {
  var left = sealedList(s).filter(function (x) { return x.text !== "" && x.st !== "read"; }).map(function (x) { return sealedWith(x, { st: "sealed" }); });
  return left.slice(Math.max(0, left.length - SEALED_KEEP));
}

/** 手里有上一世没拆的：把它挖出来的那几件更容易来。没有就是 1，抽的还是那一个数 */
function sealedBoost(s: LifeState, c: Content, eventId: string): number {
  var C = c.sealed;
  if (!C || C.past.indexOf(eventId) < 0) return 1;
  var life = sealedLife(s);
  return sealedList(s).some(function (x) { return x.n < life && x.st === "sealed"; }) ? C.pastBoost : 1;
}

/** 结局里的那一句：还有写了字没拆的。只说还在，不说写了什么 */
function sealedEndingText(s: LifeState): string {
  var count = function (n: number) { return (n === 1 ? "一张" : PROMISE_NUM[Math.min(n, 9)] + "张") + "没拆的纸。\n"; };
  var dug = sealedList(s).filter(function (x) { return x.text !== "" && x.st === "dug"; });
  var found = dug.length ? "收拾屋子的时候，翻出来" + count(dug.length) : "";
  var left = sealedList(s).filter(function (x) { return x.text !== "" && x.st !== "read" && x.st !== "dug"; });
  if (!left.length) return found;
  var box = left.some(function (x) { return x.k === "box"; });
  return found + (box ? "第三棵柳树底下，还埋着" : "旧课本里，还夹着") + count(left.length);
}

/** 电脑对门写哪一句：按 TA 这辈子的种子定，不吃随机数 */
function sealedPalLine(s: LifeState, c: Content, role: Role, k: string): string {
  var R = sealedRule(c, k);
  if (!R) return "";
  var best = "", bo = 0;
  for (var i = 0; i < R.pal.length; i++) {
    if (!lifeHasAll(s.persons![role].flags, R.pal[i].flags)) continue;
    var o = wishOrder(s.seed, role, "sealed_" + k + i);
    if (best === "" || o < bo) { best = R.pal[i].text; bo = o; }
  }
  return best;
}

/** 内容修复（save.ts 的 lifeRepair）：这种纸没了，摘掉 */
function sealedRepair(s: LifeState, c: Content, notes: string[]): void {
  var list = sealedList(s);
  var kept = list.filter(function (x) { return !!sealedRule(c, x.k); });
  if (kept.length === list.length) return;
  notes.push("sealed " + (list.length - kept.length) + " 张纸的来由已不存在，收起");
  s.sealed = kept;
}
