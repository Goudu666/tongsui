// 盼头（docs/PURSUITS.md 第 8 节）：停下来的日子里，屏上一直挂着三样想做成的事，眼前的、这几年的、这辈子的，各走到几成。
// 不用管它：做成一样，自己照手上在做的、快成了的、合脾气的补上一样。想自己挑的点开换，挑过的一直留到做成。
// 只存挑了哪样、这会儿几成（两秒数一回），候选现找，不进存档。纯函数，不掷骰子。

type AimSpan = "now" | "years" | "life";

/** 这辈子那一格（content/pursuits/aims.yaml） */
interface AimLife { id: string; name: string; done: string; make?: [string, string]; count?: { tag?: string; p?: string; line?: string; with?: boolean; n?: number; /** 有几个不一样的岁数做成过 */ ages?: number }; lvs?: { n: number; lv: number } }

/** 挂着的一样。have、need 按「轮」算（口子交来的按它自己的单位）；left 照现在这样再做几轮；p 是哪样爱好的 */
interface AimPick { id: string; name: string; have: number; need: number; left?: number; unit?: string; p?: string; do?: [string, string]; mine?: boolean; base?: number; on?: string; /** 多少回没动了 */ still?: number; done: string; told?: boolean }

interface Person {
  aims?: { [span: string]: AimPick };
  /** 做成过的（这几年、这辈子的），不再冒出来 */
  aimed?: string[];
}
interface FreeState {
  aimT?: number;
  /** 各人刚做成的那样：n 是第几回，next 是补上来的 */
  aimed?: { [r in Role]?: { n: number; span: AimSpan; name: string; done: string; next: string } };
  /** 各人挂了半天没人理、换下来的那几条 */
  aimOff?: { [role: string]: string[] };
}

var AIM_SPANS: AimSpan[] = ["now", "years", "life"];
/** 一轮大约长多少熟练度（十点乘上心情、灵感），只拿来估还要几轮 */
var AIM_XP = 11;
/** 搁着的做到几成才值得提一句 */
var AIM_SHELF = 0.3;
/** 等着日子的，过一年抵几轮 */
var AIM_YEAR = 2;
/** 等到这个岁数以后才到日子的，不提了 */
var AIM_OLD = 90;
var AIM_KEEP = 60;
/** 按岁数算的，只指望到这个岁数 */
var AIM_LAST = 80;
var AIM_LIST = 6;
/** 两秒看一回，一百五十回（五分钟）没动的，换一样提（这辈子那格不换） */
var AIM_STILL = 150;
/** 眼前那条没人理，两分半就换；换下来的近几条先不再提 */
var AIM_STILL_NOW = 75;
var AIM_OFF = 4;

function aimXp(p: Person, id: string): number { var e = pursuitOf(p, id); return e ? e.xp : 0; }

/** 练到 lv 级一共要多少熟练度 */
function aimNeed(c: Content, lv: number): number { return lv > 0 ? c.pursuits!.xp[Math.min(lv, 10) - 1] : 0; }

/** 这样爱好里这会儿最该做的一种：要的那种做得了就是它，不然挑做得了的里头最难的 */
function aimWay(s: LifeState, c: Content, role: Role, def: PursuitDef, want?: string): [string, string] | undefined {
  var best: PursuitWay | null = null;
  for (var i = 0; i < def.ways.length; i++) {
    var w = def.ways[i];
    if (w.who === "duo" || (w.near && w.id !== want) || pursuitCant(s, c, role, def, w)) continue;
    if (w.id === want) return [def.id, w.id];
    if (!best || w.lv >= best.lv) best = w;
  }
  return best ? [def.id, best.id] : undefined;
}

function aimMake(def: PursuitDef, id: string): { way: PursuitWay; make: PursuitMake } | null {
  for (var i = 0; i < def.ways.length; i++) for (var j = 0; j < def.ways[i].makes.length; j++) if (def.ways[i].makes[j].id === id) return { way: def.ways[i], make: def.ways[i].makes[j] };
  return null;
}

/** 要等日子的（make.after）一环扣一环：先做成头一环，过几年才轮得到下一环。从头一环排到这一样 */
function aimChain(def: PursuitDef, x: { way: PursuitWay; make: PursuitMake }): { way: PursuitWay; make: PursuitMake }[] {
  var out = [x], at: { way: PursuitWay; make: PursuitMake } | null = x;
  while (at && at.make.after && out.length < 8) { at = aimMake(def, at.make.after.m); if (at) out.unshift(at); }
  return out;
}

/** 练到能做、再把它做成，一共几轮、走了几轮；要等日子的，一年折成两轮算进去。base 是从多少熟练度起头数的，years 是还得过几年 */
function aimToMake(s: LifeState, c: Content, role: Role, def: PursuitDef, x: { way: PursuitWay; make: PursuitMake }, base: number): { have: number; need: number; years: number; do?: [string, string] } {
  var p = s.persons![role], e = pursuitOf(p, def.id), age = lifeAgeAt(s.turn), chain = aimChain(def, x), lv = 0, need = 0, have = 0, years = 0, now = "";
  chain.forEach(function (k) {
    lv = Math.max(lv, k.way.lv, k.make.lv);
    var made = !!(e && e.done && e.done[k.make.id]), wait = k.make.after ? k.make.after.years : 0, rest = made ? 0 : e ? pursuitWait(k.make, e, age) : wait;
    if (rest < 0) rest = wait; // 头一环还没做成，日子还没开始算
    need += k.make.rounds + wait * AIM_YEAR;
    have += (made ? k.make.rounds : (e && e.wip && e.wip[k.make.id]) || 0) + (wait - rest) * AIM_YEAR;
    years += rest;
    if (!made && !now) now = k.way.id;
  });
  var up = Math.max(0, aimNeed(c, lv) - base) / AIM_XP;
  if (!now) return { have: up + need, need: up + need, years: 0, do: aimWay(s, c, role, def, x.way.id) };
  return { have: Math.min(up, Math.max(0, aimXp(p, def.id) - base) / AIM_XP) + have, need: up + need, years: years, do: aimWay(s, c, role, def, now) };
}

/** 有几个岁数做成过：一个岁数只算一回，得往前过才够得着。剩下的岁数不够了返回 null */
function aimAges(s: LifeState, c: Content, role: Role, a: AimLife, out: AimPick): AimPick | null {
  var p = s.persons![role], k = a.count!, age = lifeAgeAt(s.turn), got: number[] = [], best: PursuitDef | null = null, top = 0, last = age;
  c.pursuits!.list.forEach(function (d) {
    if ((k.p && d.id !== k.p) || (k.line && d.line !== k.line)) return;
    var e = pursuitOf(p, d.id);
    ((e && (k.with ? e.both : e.ages)) || []).forEach(function (x) { if (got.indexOf(x) < 0) got.push(x); });
    if (age < d.ages[0] || age > d.ages[1]) return;
    top = Math.max(top, d.ages[1]);
    if (!best || pursuitLv(p, d.id) > pursuitLv(p, best.id)) best = d;
  });
  var more = got.indexOf(age) < 0 ? 1 : 0;
  for (var t = s.turn + 1; t < s.turn + 200; t++) {
    var x = lifeAgeAt(t);
    if (x > Math.min(top, AIM_LAST)) break;
    if (x !== last) { last = x; more++; }
  }
  if (!best || (got.length < k.ages! && got.length + more < k.ages!)) return null;
  out.need = k.ages!;
  out.have = Math.min(got.length, k.ages!);
  out.unit = out.have + "/" + k.ages;
  if (!k.with) { out.p = (best as PursuitDef).id; out.do = aimWay(s, c, role, best); }
  return out;
}

/** 照 id 现算这一样走到哪儿了；没有这一样、这辈子做不了了，返回 null */
function aimRead(s: LifeState, c: Content, role: Role, id: string, base: number, theirs: AimDef[]): AimPick | null {
  var p = s.persons![role], P = c.pursuits!, age = lifeAgeAt(s.turn), bit = id.split(":"), def = pursuitFind(c, bit[1]), x: any, out: AimPick;
  if (bit[0] === "lv") {
    var lv = Number(bit[2]);
    if (!def || age > def.ages[1] || (lv === pursuitLv(p, def.id) + 1 && lv > pursuitCap(c, age))) return null; // 岁数压着的下一级不提，隔几级的是这几年的事，照攒
    var open = def.ways.filter(function (w) { return w.lv === lv && w.who !== "duo" && pursuitMeets(p, age, w.requires); })[0];
    var from = aimNeed(c, lv - 1), need = (aimNeed(c, lv) - from) / AIM_XP;
    out = { id: id, name: open ? (lv === pursuitLv(p, def.id) + 1 ? "再练一级：" : def.name + " " + lv + " 级：") + open.name : def.name + "练到 " + lv + " 级", have: pursuitLv(p, def.id) >= lv ? need : Math.min(need * 0.99, Math.max(0, aimXp(p, def.id) - from) / AIM_XP), need: need, p: def.id, do: aimWay(s, c, role, def), done: def.name + " " + lv + " 级了" };
  } else if (bit[0] === "mk" || bit[0] === "wip") {
    x = def && aimMake(def, bit[2]);
    if (!def || !x || age > def.ages[1] || !pursuitMeets(p, age, x.way.requires) || !pursuitMeets(p, age, x.make.requires)) return null;
    var e = pursuitOf(p, def.id), go = aimToMake(s, c, role, def, x, bit[0] === "wip" ? aimNeed(c, 10) : base);
    if (bit[0] === "wip") go.have = (e && e.wip && e.wip[bit[2]]) || go.need; // 搁着的不见了就是做成了；从前做成过一回的（again），这一回照样从头数
    out = { id: id, name: bit[0] === "wip" ? varyTitle(s, c, role, x.make, e) : def.name + "：" + x.make.title, have: go.have, need: go.need, p: def.id, do: go.do, done: varyFill(s, c, role, x.make, (e && e.done && e.done[bit[2]] ? e.done[bit[2]] - 1 : 0), x.make.text) };
    if (go.years) out.unit = "再过 " + go.years + " 年";
  } else if (bit[0].indexOf("al_") === 0) {
    var a = P.aims.life.filter(function (l) { return l.id === id; })[0];
    if (!a) return null;
    out = { id: id, name: a.name, have: 0, need: 1, done: a.done };
    if (a.make) {
      def = pursuitFind(c, a.make[0])!; x = aimMake(def, a.make[1])!;
      if (age > def.ages[1] || (x.way.requires.maxAge !== undefined && age > x.way.requires.maxAge) || !lifeHasNone(p.flags, x.way.requires.notFlags)) return null;
      var m = aimToMake(s, c, role, def, x, 0);
      if (age + m.years > AIM_OLD) return null;
      if (m.years) out.unit = "要过 " + m.years + " 年";
      out.have = m.have; out.need = m.need; out.p = def.id; out.do = m.do;
    } else if (a.lvs) {
      var goal = aimNeed(c, a.lvs.lv), tops = P.list.map(function (d) { return { d: d, xp: Math.min(goal, pursuitLv(p, d.id) >= a.lvs!.lv ? goal : aimXp(p, d.id) * 0.999) }; }).sort(function (q, r) { return r.xp - q.xp; }).slice(0, a.lvs.n);
      var next = tops.filter(function (t) { return t.xp < goal; })[0];
      out.need = (goal * a.lvs.n) / AIM_XP;
      out.have = next ? tops.reduce(function (n, t) { return n + t.xp; }, 0) / AIM_XP : out.need;
      if (next) { out.p = next.d.id; out.do = aimWay(s, c, role, next.d); }
    } else if (a.count && a.count.ages) {
      return aimAges(s, c, role, a, out);
    } else if (a.count) {
      var k = a.count, all = k.n!, n = (s.works || []).filter(function (w) {
        var d = pursuitFind(c, w.p);
        return (k.with ? w.with : w.by === role) && (!k.tag || w.tag === k.tag) && (!k.p || w.p === k.p) && (!k.line || (!!d && d.line === k.line));
      }).length;
      // 还没练到能做这一类的，先数练到那儿的路
      var way: { d: PursuitDef; lv: number; gap: number; w: string } | null = null;
      if (k.tag) P.list.forEach(function (d) {
        if ((k.p && d.id !== k.p) || (k.line && d.line !== k.line) || age > d.ages[1]) return;
        d.ways.forEach(function (w) {
          if (w.who === "duo" || !w.makes.some(function (y) { return y.tag === k.tag && !y.with; })) return;
          var gap = Math.max(0, aimNeed(c, w.lv) - aimXp(p, d.id));
          if (!way || gap < way.gap) way = { d: d, lv: w.lv, gap: gap, w: w.id };
        });
      });
      var got = way as { d: PursuitDef; lv: number; gap: number; w: string } | null, road = got ? aimNeed(c, got.lv) : 0;
      if (k.tag && !got) return null;
      out.need = road / AIM_XP + all * 8;
      out.have = n >= all ? out.need : (got ? (road - got.gap) / AIM_XP : 0) + n * 8;
      if (got) { out.p = got.d.id; out.do = aimWay(s, c, role, got.d, got.w); }
      out.unit = Math.min(n, all) + "/" + all;
    }
  } else {
    x = theirs.filter(function (t) { return t.id === id; })[0];
    if (!x) return null;
    out = { id: id, name: x.name, have: x.have, need: x.need, done: x.done };
    if (x.told) out.told = true;
    if (x.do) { out.do = x.do; out.p = x.do[0]; }
    out.unit = x.unit ? Math.floor(x.have) + "/" + x.need + x.unit : "";
    if (!out.unit) { delete out.unit; out.left = Math.max(1, Math.ceil(x.need - x.have)); } // 没写单位的按轮算
    return out;
  }
  out.left = Math.max(1, Math.ceil(out.need - out.have));
  return out;
}

/** 这一格能挑的 id，还没算几成 */
function aimIds(s: LifeState, c: Content, role: Role, span: AimSpan, theirs: AimDef[]): string[] {
  var p = s.persons![role], P = c.pursuits!, age = lifeAgeAt(s.turn), out: string[] = [], d = s.free && s.free.who[role], done = p.aimed || [];
  theirs.forEach(function (t) { if (t.span === span) out.push(t.id); });
  if (span === "life") out = out.concat(P.aims.life.map(function (a) { return a.id; }));
  else P.list.forEach(function (def) {
    var e = pursuitOf(p, def.id), hot = !!d && !d.hear && d.id === def.id;
    if (age < def.ages[0] || age > def.ages[1] || !pursuitMeets(p, age, def.requires) || (!hot && !(e && e.lv > 0))) return;
    var lv = e ? e.lv : 0;
    if (span === "now") {
      if (lv < 10 && def.line !== "work") out.push("lv:" + def.id + ":" + (lv + 1)); // 上班升一级由 part_work.ts 自己交
      var full = lv >= Math.min(10, pursuitCap(c, age));
      // 岁数压着、或者到顶了，没有下一级可练：做得了、还没做成过的头一样
      if (full && def.line !== "work") {
        var fresh = "";
        def.ways.forEach(function (w) {
          if (fresh || w.near || w.who === "duo" || pursuitCant(s, c, role, def, w)) return;
          w.makes.forEach(function (y) { if (!fresh && !y.again && !y.with && y.lv <= lv && pursuitMeets(p, age, y.requires) && !(e && e.done && e.done[y.id])) fresh = y.id; });
        });
        if (fresh) out.push("mk:" + def.id + ":" + fresh);
      }
      for (var m in (e && e.wip) || {}) {
        var x = aimMake(def, m);
        if (x && !(x.make.with && x.make.with.length) && (full || e!.wip![m] >= x.make.rounds * AIM_SHELF) && !pursuitCant(s, c, role, def, x.way)) out.push("wip:" + def.id + ":" + m);
      }
      return;
    }
    // 这几年：再往上开的做法里，头一样留得下来的
    var top: { id: string; lv: number } | null = null;
    def.ways.forEach(function (w) {
      if (w.who === "duo" || w.near || w.lv < Math.min(lv + 2, 10)) return; // 隔一级往上的：早开了的、马上就开的，不会顺手就去把它做完
      w.makes.forEach(function (y) {
        var need = Math.max(w.lv, y.lv);
        if (y.after || y.again || y.with || need <= lv || (e && e.done && e.done[y.id]) || (top && need >= top.lv)) return;
        top = { id: y.id, lv: need };
      });
    });
    // 种下去、泡上的，等着日子的
    if (e) def.ways.forEach(function (w) { w.makes.forEach(function (y) { if (y.after && !(e!.done && e!.done[y.id]) && pursuitWait(y, e!, age) > 0 && lv >= Math.max(w.lv, y.lv)) out.push("mk:" + def.id + ":" + y.id); }); });
    if (top) out.push("mk:" + def.id + ":" + (top as { id: string }).id);
    if (lv < 10 && def.line !== "work") out.push("lv:" + def.id + ":" + (lv < 4 ? 5 : lv < 7 ? 8 : 10));
  });
  return out.filter(function (id) { return done.indexOf(id) < 0; });
}

/** 是不是手上正做着的那件 */
function aimInHand(s: LifeState, c: Content, role: Role, make: string): boolean {
  var d = s.free!.who[role]!, def = pursuitFind(c, d.id), way = def && pursuitWay(def, d.way), e = pursuitOf(s.persons![role], d.id);
  var at = way && e ? pursuitNext(s, role, way, e, freeMate(s, role)) : null;
  return !!at && at.id === make;
}

/** 一格的候选，照合不合适排好。skip 是别的格子里挂着的 */
function aimPool(s: LifeState, c: Content, role: Role, span: AimSpan, theirs: AimDef[]): AimPick[] {
  var p = s.persons![role], d = s.free && s.free.who[role], cur = d && !d.hear ? d.id : "", line = cur ? pursuitFind(c, cur)!.line : "";
  var others = AIM_SPANS.filter(function (x) { return x !== span && p.aims && p.aims[x]; }).map(function (x) { return p.aims![x]; });
  var used = others.map(function (a) { return a.id; });
  // 眼前的和这几年的别挤在一条线上；这辈子那一格随它
  var kin = AIM_SPANS.filter(function (x) { return x !== span && x !== "life" && span !== "life" && p.aims && p.aims[x]; }).map(function (x) { return p.aims![x]; }).map(function (a) { var q = pursuitFind(c, a.p); return q ? q.line : a.id; });
  others.forEach(function (a) { // 同一样东西别在两格里各挂一回
    var l = c.pursuits!.aims.life.filter(function (x) { return x.id === a.id && !!x.make; })[0], b = a.id.split(":");
    if (l) used.push("mk:" + l.make!.join(":"));
    if (b[0] === "mk") c.pursuits!.aims.life.forEach(function (x) { if (x.make && x.make[0] === b[1] && x.make[1] === b[2]) used.push(x.id); });
  });
  var rows: { a: AimPick; v: number }[] = [];
  aimIds(s, c, role, span, theirs).forEach(function (id) {
    if (used.indexOf(id) >= 0) return;
    var bit = id.split(":"), e = pursuitOf(p, bit[1]), hand = bit[0] === "wip" && !!d && d.id === bit[1] && !!e && aimInHand(s, c, role, bit[2]), base = bit[0] === "mk" && e ? aimNeed(c, e.lv) : 0, a = aimRead(s, c, role, id, base, theirs);
    if (!a || a.have >= a.need) return;
    if (base) a.base = base;
    var k = a.have / a.need, def = pursuitFind(c, a.p), v = k * (span === "now" ? 0.8 : 0.5) + lifeRand({ rng: (s.seed ^ aimHash(id) ^ (role === "mei" ? 7919 : 0)) >>> 0 }) * 0.25;
    if (a.p && a.p === cur) v += span === "now" ? 0.5 : 0.35;
    else if (def && def.line === line) v += 0.1;
    if (hand) v -= 1; // 手上这件顶上那条已经写着，别的都没有了才提
    if (span === "now" && a.left && a.left > 30) v -= 0.6; // 十分钟往外的不算眼前
    if (span === "years" && a.left && a.left > 200) v -= 0.3;
    if (a.unit && bit[0] === "mk") v -= 0.25; // 干等着的，今天做什么都动不了它
    if (def) v += temperLike(c, p, def.line) * 0.4 + Math.min(0.2, pursuitLv(p, def.id) * 0.03);
    else if (id.indexOf("al_") !== 0) v += 0.3; // 别处的事（工作、家、街坊），难得有一样
    if (kin.indexOf(def ? def.line : id) >= 0) v -= 0.3 * kin.filter(function (x) { return x === (def ? def.line : id); }).length;
    rows.push({ a: a, v: v });
  });
  return rows.sort(function (x, y) { return y.v - x.v || (x.a.id < y.a.id ? -1 : 1); }).map(function (r) { return r.a; });
}

function aimHash(t: string): number {
  var h = 2166136261;
  for (var i = 0; i < t.length; i++) h = Math.imul ? Math.imul(h ^ t.charCodeAt(i), 16777619) : ((h ^ t.charCodeAt(i)) * 403) >>> 0;
  return h >>> 0;
}

function aimSet(p: Person, span: AimSpan, a: AimPick | null): void {
  var all: { [span: string]: AimPick } = {};
  for (var k in p.aims || {}) if (k !== span) all[k] = p.aims![k];
  if (a) all[span] = a;
  p.aims = all;
}

/** 数一遍：做成的收掉，空着的、换了事做以后不相干的补上 */
function aimSync(s: LifeState, c: Content, role: Role): LogEntry[] {
  var p = s.persons![role], d = s.free && s.free.who[role], cur = d && !d.hear ? d.id : "", logs: LogEntry[] = [], theirs = partAims(s, c, role);
  if (!p.alive || !c.pursuits) return logs;
  AIM_SPANS.forEach(function (span) {
    var was = p.aims && p.aims[span], a = was ? aimRead(s, c, role, was.id, was.base || 0, theirs) : null;
    if (was && a) {
      if (was.mine) a.mine = true;
      if (was.base) a.base = was.base;
      a.on = was.on;
      a.still = a.have > was.have ? 0 : (was.still || 0) + 1;
      if (span !== "life" && !a.mine && a.still > (span === "now" ? AIM_STILL_NOW : AIM_STILL)) { aimOff(s, role, a.id); a = null; was = undefined; }
    }
    if (was && a) {
      if (a.have >= a.need) {
        logs = logs.concat(aimHit(s, role, span, a));
        a = null; was = undefined;
      } else if (!a.mine && cur && was.on !== cur && a.p !== cur && a.have / a.need < (span === "now" ? 0.6 : span === "years" ? 0.35 : 0.12)) a = null; // 改做别的了，才起头的就不提了
      else if (cur && !a.on) a.on = cur;
    }
    if (!a) {
      var pool = aimPool(s, c, role, span, theirs);
      var off = (s.free && s.free.aimOff && s.free.aimOff[role]) || [];
      a = pool.filter(function (x) { return off.indexOf(x.id) < 0; })[0] || pool[0] || null;
      if (a && cur) a.on = cur;
      var hit = s.free && s.free.aimed && s.free.aimed[role];
      if (a && hit && hit.span === span && !hit.next) hit.next = a.name;
    }
    aimSet(p, span, a);
  });
  return logs;
}

/** 挂了半天没人理的，记下来 */
function aimOff(s: LifeState, role: Role, id: string): void {
  var f = s.free, ta = lifeOther(role), all: { [role: string]: string[] } = {};
  if (!f) return;
  if (f.aimOff && f.aimOff[ta]) all[ta] = f.aimOff[ta];
  all[role] = ((f.aimOff && f.aimOff[role]) || []).filter(function (x) { return x !== id; }).concat([id]).slice(-AIM_OFF);
  f.aimOff = all;
}

function aimHit(s: LifeState, role: Role, span: AimSpan, a: AimPick): LogEntry[] {
  var p = s.persons![role], f = s.free;
  if (f && !a.told) {
    var ta = lifeOther(role), was = f.aimed || {}, now: FreeState["aimed"] = {};
    if (was[ta]) now![ta] = was[ta];
    now![role] = { n: (was[role] ? was[role]!.n : 0) + 1, span: span, name: a.name, done: a.done, next: "" };
    f.aimed = now;
  }
  lifeApplySelf(p, { mood: span === "life" ? 25 : span === "years" ? 12 : 4 });
  if (span === "now") return [];
  p.aimed = (p.aimed || []).concat([a.id]).slice(-AIM_KEEP);
  if (span !== "life") return [];
  lifeAddFlags(p, ["aim_life", a.id]);
  var e = lifeEntry(s, "pursuit", a.done);
  e.pursuit = { role: role, id: a.p || "", name: a.name, aim: a.name };
  s.log.push(e);
  return [e];
}

/** 给客户端的：[id, 叫什么, 几成（一百分）, 还要几轮（-1 是说不准）, 写成「3/10」的那种数, 点一下去做哪样, 是不是自己挑的] */
function aimRow(a: AimPick): any[] {
  return [a.id, a.name, Math.min(99, Math.floor((a.have / Math.max(0.01, a.need)) * 100)), a.left === undefined ? -1 : a.left, a.unit || "", a.do || null, a.mine ? 1 : 0];
}

var PART_AIMS: LifePart = {
  key: "aims",
  tick: function (s, c, sec) {
    var f = s.free!;
    f.aimT = (f.aimT || 0) - sec;
    if (f.aimT > 0) return;
    f.aimT = 2;
    return aimSync(s, c, "qing").concat(aimSync(s, c, "mei"));
  },
  round: function (x) { return aimSync(x.s, x.c, x.role); },
  like: function (s, c, role, def) {
    var p = s.persons![role], v = temperLike(c, p, def.line);
    if (p.aims) AIM_SPANS.forEach(function (k) { if (p.aims![k] && p.aims![k].p === def.id) v += k === "now" ? 0.1 : 0.2; }); // 心里惦记着的
    return v;
  },
  view: function (s) {
    var out: any = {};
    ROLES.forEach(function (r) {
      var p = s.persons![r], row: any = {};
      if (!p || !p.alive || !p.aims) return;
      AIM_SPANS.forEach(function (k) { if (p.aims![k]) row[k] = aimRow(p.aims![k]); });
      var hit = s.free && s.free.aimed && s.free.aimed[r];
      if (hit) row.hit = [hit.n, hit.span, hit.name, hit.done, hit.next];
      out[r] = row;
    });
    return out;
  },
  hear: function (s, c, role, body) {
    if (body.list) return null;
    var span = body.span as AimSpan, p = s.persons![role];
    if (AIM_SPANS.indexOf(span) < 0) return "没有这一格";
    var a = aimPool(s, c, role, span, partAims(s, c, role)).filter(function (x) { return x.id === body.id; })[0];
    if (!a) return "这一样这会儿挑不了";
    a.mine = true;
    aimSet(p, span, a);
    return null;
  },
  reply: function (s, c, role) {
    var out: any = {}, theirs = partAims(s, c, role);
    AIM_SPANS.forEach(function (k) { out[k] = aimPool(s, c, role, k, theirs).slice(0, AIM_LIST).map(aimRow); });
    return out;
  },
  repair: function (s, c, notes) {
    ROLES.forEach(function (r) {
      var p = s.persons && s.persons[r];
      if (!p || !p.aims) return;
      AIM_SPANS.forEach(function (k) {
        var a = p!.aims![k], bit = a ? a.id.split(":") : [];
        if (!a || bit.length < 2 || pursuitFind(c, bit[1]) || !(bit[0] === "lv" || bit[0] === "mk" || bit[0] === "wip")) return;
        notes.push("persons." + r + " 的盼头 " + a.id + " 已不存在，摘掉");
        aimSet(p!, k, null);
      });
    });
  },
};
