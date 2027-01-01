// 「由头」：一件事什么时候能碰上。格式的全文在 docs/CUES.md，走路版、横版、街上一直能做的事（town.yaml）都问这一份，不另写第二套。
//
//   requires  藏着的条件：对不上，根本没有这件事
//   need      亮着的锁：对不上，看得见，按钮灰着，写「吉他 3 级」（cueLack）
//
// 两块写法一模一样；一块里写几样，就得样样都对。判断只读局面，不掷骰子，不改东西。
// 人在哪个地点（where / been）由 cuePlace 说了算：能走的城里按米数认（town.ts 的 townAt），横版是旧图上的 zone。

/** 一个人身上能问的。ta / both / either 里头也只认这几样 */
interface CueWho {
  /** 能力值，0 到 10，到了就行 */
  stats?: { [k: string]: number };
  /** 哪样爱好或哪一行几级（content/pursuits 的 id） */
  skill?: { [id: string]: number };
  /** 身上有这么多 */
  money?: number;
  tier?: number[];
  /** 有其中一个天赋 */
  talent?: string[];
  flags?: string[];
  notFlags?: string[];
  /** 口袋里有这样东西，或者带着这件老物件出生的 */
  has?: string[];
}

interface EventRequires { /** 由头藏着的条件也写得了这两样，意思同 CueNeed */ did?: { [id: string]: number }; since?: { [id: string]: number } }
interface CueNeed extends CueWho {
  minAge?: number; maxAge?: number;
  minClose?: number; maxClose?: number; minSync?: number; maxSync?: number; minDistance?: number; maxDistance?: number;
  gap?: number[]; alone?: boolean; kidAge?: number[];
  local?: boolean; near?: boolean; work?: WorkNeed; who?: WhoNeed;
  ta?: CueWho; either?: CueWho; both?: CueWho;
  /** 这件事两个人合起来做过几回；「事.选项」只数选了那一样的 */
  did?: { [id: string]: number };
  /** 只数自己的 */
  didSelf?: { [id: string]: number };
  /** 上回做它是几年以前。没做过不算 */
  since?: { [id: string]: number };
  /** 两个人合起来去过这地方几回 */
  been?: { [place: string]: number };
  /** near 两人都在跟前，hand 牵着手，apart TA 在城里别处，alone 跟前没有 TA */
  with?: "near" | "hand" | "apart" | "alone";
  /** 和哪位街坊处到第几层 */
  folk?: { [who: string]: number };
  sky?: string[];
  eras?: number[];
  any?: CueNeed[];
  not?: CueNeed;
}

/** 横版里两个人隔多远算在跟前（像素，同一层）；走路版按米 */
var CUE_NEAR_PX = 420;
var CUE_NEAR_M = 12;
var CUE_WHO = ["stats", "skill", "money", "tier", "talent", "flags", "notFlags", "has"];

/** 两个人这会儿隔着多远：in 在跟前，out 不在跟前，null TA 不在了（或者日子还没开始） */
function cueDist(s: LifeState, c: Content): "in" | "out" | null {
  var w = s.world, p = s.persons;
  if (!w || !p || !p.qing.alive || !p.mei.alive) return null;
  var a = w.actors.qing as any, b = w.actors.mei as any;
  if (!a || !b) return null;
  if (a.b && b.b && a.b !== b.b) return "out"; // 走路版：两个人在城里不同的块
  if (a.c && b.c) { // 走路版：脚底下的米数 [x, y]
    var dx = a.c[0] - b.c[0], dy = a.c[1] - b.c[1];
    return dx * dx + dy * dy <= CUE_NEAR_M * CUE_NEAR_M ? "in" : "out";
  }
  return a.y === b.y && Math.abs(a.x - b.x) <= CUE_NEAR_PX ? "in" : "out";
}

/** 这个人这会儿在哪个地点 */
function cuePlace(s: LifeState, c: Content, role: Role): string | null {
  var a = s.world && s.world.actors[role];
  return !a ? null : a.c ? townAt(c, a.c[0], a.c[1], a.c[2]) : worldZoneAt(c, a.x, a.y);
}

/** 现在是哪个年代：80 / 90 / 0 / 10 / 20 / 30，和街景六套对着 */
function cueEra(s: LifeState, c: Content): number {
  var y = eraYear(s, c);
  return y < 1990 ? 80 : y < 2000 ? 90 : y < 2010 ? 0 : y < 2020 ? 10 : y < 2030 ? 20 : 30;
}

function cueEvery(o: { [k: string]: number } | undefined, f: (k: string, n: number) => boolean): boolean {
  for (var k in o || {}) if (!f(k, o![k])) return false;
  return true;
}

/** 一个人身上的一样对不对得上 */
function cueWho1(s: LifeState, c: Content, role: Role, k: string, v: any): boolean {
  var p = s.persons![role];
  if (k === "stats") return cueEvery(v, function (x, n) { return ((p.stats as any)[x] || 0) >= n - 1e-6; });
  if (k === "skill") return cueEvery(v, function (x, n) { return pursuitLv(p, x) >= n; });
  if (k === "money") return p.money >= v;
  if (k === "tier") return birthRequires({ tier: v } as EventRequires, p.flags);
  if (k === "talent") return v.indexOf(p.talentId) >= 0;
  if (k === "flags") return lifeHasAll(p.flags, v);
  if (k === "notFlags") return lifeHasNone(p.flags, v);
  if (k === "has") return (v as string[]).every(function (x) { return cityHas(s, role, x); });
  return false;
}

function cueWhoFits(s: LifeState, c: Content, role: Role, q: CueWho): boolean {
  for (var k in q) if (!cueWho1(s, c, role, k, (q as any)[k])) return false;
  return true;
}

/**
 * 条件对不对得上。role 是谁碰上的；两个人一起碰上的（mirror）传 null：能力、本事、钱、东西有一个人够就行，
 * 标记照老规矩看两个人合起来的。
 */
function cueFits(s: LifeState, c: Content, role: Role | null, q: CueNeed | null | undefined): boolean {
  if (!q) return true;
  for (var k in q) if (!cueFits1(s, c, role, k, (q as any)[k])) return false;
  return true;
}

function cueFits1(s: LifeState, c: Content, role: Role | null, k: string, v: any): boolean {
  var ps = s.persons!, age = lifeAgeAt(s.turn), b = s.bond;
  var who: Role[] = role ? [role] : ROLES;
  if (CUE_WHO.indexOf(k) >= 0) {
    if (!role && (k === "flags" || k === "notFlags")) {
      var all = ps.qing.flags.concat(ps.mei.flags);
      return k === "flags" ? lifeHasAll(all, v) : lifeHasNone(all, v);
    }
    return who.some(function (r) { return cueWho1(s, c, r, k, v); });
  }
  switch (k) {
    case "minAge": return age >= v;
    case "maxAge": return age <= v;
    case "minClose": return b.close >= v;
    case "maxClose": return b.close <= v;
    case "minSync": return b.sync >= v;
    case "maxSync": return b.sync <= v;
    case "minDistance": return b.distance >= v;
    case "maxDistance": return b.distance <= v;
    case "gap": return birthRequires({ gap: v } as EventRequires, ps.qing.flags);
    case "alone": return who.some(function (r) { return !ps[lifeOther(r)].alive === v; });
    case "kidAge": return who.some(function (r) { var n = kidAgeFor(s, r); return n !== null && n >= v[0] && n <= v[1]; });
    case "local": return who.some(function (r) { return outsideFar(s, c, r) !== v; });
    case "near": return ROLES.every(function (r) { return !ps[r].alive || !outsideFar(s, c, r); });
    case "work": return workFit(v.past ? workPast(s) : s.works, v, role || undefined, age).length > 0;
    case "who": return who.some(function (r) { return whoFit(s, c, r, v).length > 0; });
    case "ta": return who.some(function (r) { return cueWhoFits(s, c, lifeOther(r), v); });
    case "either": return ROLES.some(function (r) { return cueWhoFits(s, c, r, v); });
    case "both": return ROLES.every(function (r) { return cueWhoFits(s, c, r, v); });
    case "did": return cueEvery(v, function (x, n) { return cityCount(s, x) >= n; });
    case "didSelf": return cueEvery(v, function (x, n) { return who.some(function (r) { return cityCount(s, x, r) >= n; }); });
    case "since": return cueEvery(v, function (x, n) { var at = cityLast(s, x); return at !== null && age - at >= n; });
    case "been": return cueEvery(v, function (x, n) { return cityBeen(s, x) >= n; });
    case "folk": return cueEvery(v, function (x, n) { return who.some(function (r) { return !!s.folk && folkLv(c, s.folk.tie[r][x]) >= n; }); });
    case "sky": return v.indexOf((s.city && s.city.sky) || "clear") >= 0;
    case "eras": return v.indexOf(cueEra(s, c)) >= 0;
    case "with": {
      var d = cueDist(s, c);
      if (v === "near") return d === "in";
      if (v === "hand") return d === "in" && !!(s.city && s.city.hand);
      if (v === "apart") return d === "out";
      return d !== "in";
    }
    case "any": return (v as CueNeed[]).some(function (x) { return cueFits(s, c, role, x); });
    case "not": return !cueFits(s, c, role, v);
  }
  return false; // 不认得的条件当对不上：宁可不来，不能乱来（写错了 npm run content 先报）
}

/** 差哪一样的短字，写在灰按钮上（「吉他 3 级」「体魄 45」「要两个人」）。没差返回空字；说不清的一律「这会儿不行」 */
function cueLack(s: LifeState, c: Content, role: Role | null, q: CueNeed | null | undefined): string {
  if (!q) return "";
  for (var k in q) {
    var v = (q as any)[k];
    if (cueFits1(s, c, role, k, v)) continue;
    return cueLack1(s, c, role, k, v);
  }
  return "";
}

function cueLack1(s: LifeState, c: Content, role: Role | null, k: string, v: any): string {
  var x: string, p = s.persons![role || "qing"];
  if (k === "stats") for (x in v) if (role === null || ((p.stats as any)[x] || 0) < v[x] - 1e-6) return STAT_LABEL[x] + " " + lifePoints(v[x]);
  if (k === "skill") for (x in v) if (role === null || pursuitLv(p, x) < v[x]) { var d = pursuitFind(c, x); return (d ? d.name : x) + " " + v[x] + " 级"; }
  if (k === "money") return "要 " + moneyText(v, moneyGrown(s));
  if (k === "with" || k === "both") return v === "alone" || v === "apart" ? "得一个人来" : v === "hand" ? "得牵着手" : "要两个人";
  if (k === "has") return "少一样东西";
  if (k === "folk") return "还不太熟";
  if (k === "minAge") return v + " 岁以后";
  if (k === "minClose") return "还不太熟";
  if (k === "did" || k === "didSelf" || k === "been") return "还得多来几回";
  if (k === "any") { // 哪条都行的，说离得最近的那条：只差一样的先说
    var list = (v as CueNeed[]).slice().sort(function (a, b) { return cueShort(s, c, role, a) - cueShort(s, c, role, b); });
    return list.length ? cueLack(s, c, role, list[0]) : "这会儿不行";
  }
  return "这会儿不行";
}

/** 差几样 */
function cueShort(s: LifeState, c: Content, role: Role | null, q: CueNeed): number {
  var n = 0;
  for (var k in q) {
    var v = (q as any)[k];
    if (v && typeof v === "object" && !(v instanceof Array)) { // { guitar: 3, chess: 2 }：一样一样数
      for (var x in v) { var one: any = {}; one[x] = v[x]; if (!cueFits1(s, c, role, k, one)) n++; }
    } else if (!cueFits1(s, c, role, k, v)) n++;
  }
  return n;
}

/** 写得多细：每写一样一分，里头又分几样的按样数算，any 按最细的那块算。同一个地方几件都对得上，细的先出 */
function cueFine(q: CueNeed | null | undefined): number {
  var n = 0;
  for (var k in q || {}) {
    var v = (q as any)[k];
    if (k === "any") n += (v as CueNeed[]).reduce(function (m, x) { return Math.max(m, cueFine(x)); }, 0);
    else if (k === "ta" || k === "both" || k === "either" || k === "not") n += cueFine(v);
    else if (v && typeof v === "object" && !(v instanceof Array)) n += Object.keys(v).length;
    else n += 1;
  }
  return n;
}
