// 由头怎么落到日子里：人走到那儿、钟点对、条件够，就碰上（docs/CUES.md）。判条件在 cue.ts，这儿管「这会儿来不来」「今天还有哪些能碰上」。
//   - 不排日子，不掷骰子，不催。条件一直对着就一直在那儿，一辈子没走过去也就没碰上，什么也不扣
//   - 同一个地方几件都对得上，写得细的先来（cueFine）；一样细的照文件里的先后
//   - 一天里两个人的最多 CUE_PAIR 件，各自的最多一件：剩下的明天还在
//   - group 是同一件事的几种写法（两家住对门的、隔着半座城的），碰上过一种，别的就不来了

interface CueDef {
  /** 在哪儿：地点 id，几个都行。旧图上没有的（走路版才有的）在这儿当没有 */
  at: string[];
  /** 按钮上的字 */
  act: string;
  /** 没走到跟前露的马脚 */
  look?: { see?: string; hear?: string; far?: number };
  /** 亮着的锁 */
  need?: CueNeed;
  /** 差一点的时候说的那句 */
  lack?: string;
  /** 不写是一辈子一回。rest 歇几天；age 每个岁数一回；always 随时 */
  again?: { rest?: number; age?: boolean; always?: boolean };
  group?: string;
  /** 一世的头一件：头一天就是它 */
  first?: boolean;
  /** 事来找人（走路版认） */
  seek?: boolean;
}
interface LifeEvent { cue?: CueDef }
interface EventOption { /** 亮着的锁，写法同 cue.need */ need?: CueNeed }
interface OptionEffects { xp?: { [id: string]: number }; item?: string; lose?: string; open?: string; mark?: { at: string; what: string } }
interface Content { /** 拿掉了的旧事：id → 名字。长卷、回忆里还记着它们（content/retired.yaml） */ retired?: { [id: string]: string } }

/** 一天里两个人的由头最多几件；中年以后一个日子是三五年，放宽一件 */
var CUE_PAIR = 1;
var CUE_PAIR_LATE = 2;

/** 旧图上它能在哪几个地点碰上：别人家的图、这辈子进不去的不算 */
function cueZones(s: LifeState, c: Content, ev: LifeEvent, role: Role | null): Zone[] {
  var ix = lifeMapIndex(c), out: Zone[] = [], who: Role[] = role ? [role] : ROLES;
  var visit = ((ev.requires.flags || []) as string[]).indexOf("p_apart") >= 0;
  for (var i = 0; i < ev.cue!.at.length; i++) {
    var z = ix.zones[ev.cue!.at[i]];
    if (!z) continue;
    var sc = lifeAt(ix.scenes, z.scene);
    if (sc.home && !who.every(function (r) { return birthHomeOf(s, r) === sc.id || (visit && !birthSceneLock(s, sc, r)); })) continue;
    out.push(z);
  }
  return out;
}

/** 上回碰上是第几天；没碰上过 -1 */
function cueLastTurn(s: LifeState, id: string, role: Role | null): number {
  for (var i = s.log.length - 1; i >= 0; i--) {
    var e = s.log[i].events;
    if (role ? e[role] === id : e.qing === id || e.mei === id) return s.log[i].turn;
  }
  return -1;
}

/** 碰上过了，还没到能再来的时候。group 里的别的写法也算 */
function cueSpent(s: LifeState, c: Content, ev: LifeEvent, role: Role | null, seen: { [id: string]: boolean }): boolean {
  var q = ev.cue!;
  if (q.group && lifeIndex(c).cueGroup[q.group].some(function (id) { return id !== ev.id && seen[id]; })) return true;
  if (!seen[ev.id]) return false;
  if (!q.again) return true;
  if (q.again.always) return false;
  var last = cueLastTurn(s, ev.id, role);
  return q.again.age ? lifeAgeAt(last) >= lifeAgeAt(s.turn) : s.turn - last < (q.again.rest || 1);
}

/** 条件上碰不碰得上（不看这会儿人在哪儿、几点）。need 没过的另算 */
function cueOpen(s: LifeState, c: Content, ev: LifeEvent, role: Role | null, seen: { [id: string]: boolean }): boolean {
  if (role ? !s.persons![role].alive : worldAliveRoles(s).length < 2) return false;
  if (ev.cue!.first) return false; // 头一天专有的（cueFirst）
  if (ev.seasons.length) {
    var season = lifeTimeAt(s.turn).season;
    if (season === null || ev.seasons.indexOf(season) < 0) return false;
  }
  return !cueSpent(s, c, ev, role, seen) && cueFits(s, c, role, ev.requires as CueNeed) && cueZones(s, c, ev, role).length > 0;
}

/** 今天已经碰上几件了。role 空着问两个人的 */
function cueToday(s: LifeState, c: Content, role: Role | null): number {
  var n = 0;
  for (var i = s.log.length - 1; i >= 0 && s.log[i].turn === s.turn; i--) {
    var e = s.log[i], id = role ? e.kind === "solo" && e.events[role] : e.kind === "mirror" && e.events.qing;
    if (id && lifeHasEvent(c, id) && lifeFindEvent(c, id).cue) n++;
  }
  return n;
}

function cueRoom(s: LifeState, c: Content, role: Role | null): boolean {
  if (s.turn === 0 || !dayFits(s, c, role ? [role] : worldAliveRoles(s), DAY_RANK.cue)) return false; // 今天满了，或者剩下的位子要留给排好的那几件（breath.ts）
  if (role) return cueToday(s, c, role) < 1;
  var st = lifeTimeAt(s.turn).stage;
  return cueToday(s, c, null) < (st === "middle" || st === "old" ? CUE_PAIR_LATE : CUE_PAIR);
}

/** 有没有下文：选了会留下标记（埋了盒子、起了外号），往后几十年认它 */
function cueLeads(ev: LifeEvent): boolean {
  var same = ev.resonance || {};
  return breathLeads(ev) || Object.keys(same).some(function (k) { return ((same[k] as { flags?: string[] }).flags || []).length > 0; });
}

/** 有下文的在前（玩一下就完的小事多了，不能把它们挤得一辈子轮不到），再是写得细的，一样细的照文件里的先后 */
function cueSort(list: LifeEvent[]): LifeEvent[] {
  return list.map(function (e, i) { return { e: e, i: i, n: cueFine(e.requires as CueNeed) + cueFine(e.cue!.need), up: cueLeads(e) ? 1 : 0 }; })
    .sort(function (a, b) { return b.up - a.up || b.n - a.n || a.i - b.i; }).map(function (x) { return x.e; });
}

/** 在这个地点、这一段，这一位（两个人的传 null）碰得上哪一件 */
function cueAt(s: LifeState, c: Content, role: Role | null, place: string): LifeEvent | null {
  var all = lifeIndex(c).cueAt[place], w = s.world!;
  if (!all) return null;
  var kind = role ? "solo" : "mirror";
  var near = all.filter(function (e) { return e.kind === kind && w.done.indexOf(e.id) < 0 && worldOverlaps(e.when, w.slot); });
  if (!near.length || !cueRoom(s, c, role)) return null;
  var seen = lifeSeenIds(s, role || undefined);
  var fit = near.filter(function (e) {
    return cueOpen(s, c, e, role, seen) && cueFits(s, c, role, e.cue!.need) && cueZones(s, c, e, role).some(function (z) { return z.id === place; });
  });
  return fit.length ? cueSort(fit)[0] : null;
}

/** 两个人一起的：两个都闲着、都在它那几个地点里（隔着楼道的两间屋也算） */
function cuePair(s: LifeState, c: Content, place: { [R in Role]: string | null }): LifeEvent | null {
  if (!place.qing || !place.mei) return null;
  var zs = lifeMapIndex(c).zones;
  if (lifeAt(zs, place.qing).scene !== lifeAt(zs, place.mei).scene) return null; // 得在一张图上
  var a = cueAt(s, c, null, place.qing);
  if (a && a.cue!.at.indexOf(place.mei) >= 0) return a;
  var b = place.mei === place.qing ? null : cueAt(s, c, null, place.mei);
  return b && b.cue!.at.indexOf(place.qing) >= 0 ? b : null;
}

/** 一世的头一件：按两户人家挑一种写法，不掷骰子。见过了就是 null */
function cueFirst(s: LifeState, c: Content): LifeEvent | null {
  for (var i = 0; i < s.log.length; i++) {
    var id = s.log[i].events.qing;
    if (id && lifeHasEvent(c, id) && lifeFindEvent(c, id).cue && lifeFindEvent(c, id).cue!.first) return null;
  }
  var fit = lifeIndex(c).cues.filter(function (e) { return !!e.cue!.first && cueFits(s, c, null, e.requires as CueNeed) && cueZones(s, c, e, null).length > 0; });
  return fit.length ? cueSort(fit)[0] : null;
}

/** 今天还碰得上的一件：在哪儿、谁的、几点。lack 是差的那一样（灰着） */
interface CueHint { ev: LifeEvent; zone: Zone; role: Role | null; lack: string }

function cueStat(p: Person): number { return Math.floor((p.stats.body + p.stats.mind + p.stats.charm + p.stats.luck) * 10); }

/**
 * 今天地图上露出来的：够条件的最多 CUE_HINTS 件，差一点的最多一件。两个人的在前，各自的各一件。
 * 客户端每秒问五回，结果按局面记着（只是缓存，丢了重算）
 */
var CUE_HINTS = 3;
var cueHints = (function () {
  var key = "", kept: CueHint[] = [], of: Content | null = null;
  return function (s: LifeState, c: Content): CueHint[] {
    var w = s.world, p = s.persons;
    if (!w || !p || s.turn === 0) return [];
    var k = [s.seed, s.turn, w.slot, s.log.length, w.done.length, p.qing.flags.length, p.mei.flags.length, Math.floor(s.bond.close), Math.floor(p.qing.money), Math.floor(p.mei.money), p.qing.alive, p.mei.alive, cueStat(p.qing), cueStat(p.mei)].join("|");
    if (k === key && of === c) return kept;
    kept = cueHintsWork(s, c);
    key = k;
    of = c;
    return kept;
  };
})();

function cueHintsWork(s: LifeState, c: Content): CueHint[] {
  var w = s.world!, out: CueHint[] = [], grey: CueHint | null = null, used: { [zone: string]: boolean } = {};
  var who: (Role | null)[] = [null, "qing", "mei"];
  for (var i = 0; i < who.length; i++) {
    var r = who[i];
    if (!cueRoom(s, c, r)) continue;
    var seen = lifeSeenIds(s, r || undefined), groups: { [g: string]: boolean } = {}, n = 0;
    var list = cueSort(lifeIndex(c).cues.filter(function (e) {
      return e.kind === (r ? "solo" : "mirror") && w.done.indexOf(e.id) < 0 && (!e.when || e.when[1] > SLOTS[w.slot][0]) && cueOpen(s, c, e, r, seen);
    }));
    // 露得出来的就那么几件：有下文的照旧在前，别的天天换着露，不然排在后头的一辈子不露面
    var lead = list.filter(cueLeads), rest = list.filter(function (e) { return !cueLeads(e); }), turn: { [id: string]: number } = {};
    rest.forEach(function (e) { turn[e.id] = treatHash(s, e.id + s.turn); });
    var of: { [g: string]: string } = {}; // 同一件事的几种写法，还是写得细的那种
    rest = rest.filter(function (e) { var g = e.cue!.group; if (!g) return true; if (of[g]) return false; of[g] = e.id; return true; });
    list = lead.concat(rest.sort(function (x, y) { return turn[x.id] - turn[y.id]; }));
    for (var j = 0; j < list.length; j++) {
      var e = list[j], g = e.cue!.group;
      if (g && groups[g]) continue;
      if (g) groups[g] = true;
      var z = cueZones(s, c, e, r).filter(function (x) {
        var sc = lifeAt(lifeMapIndex(c).scenes, x.scene);
        return !used[x.id] && townWalks(s, c, x.id) && (r ? [r] : ROLES).every(function (y) { return !worldSceneLock(s, c, sc, y) && !birthZoneShut(s, x, y) && !!sc.far === outsideFar(s, c, y); });
      })[0];
      if (!z) continue;
      var lack = cueLack(s, c, r, e.cue!.need);
      if (lack) { if (!grey && e.cue!.lack) grey = { ev: e, zone: z, role: r, lack: lack }; continue; }
      if (n >= (r ? 1 : CUE_HINTS)) continue;
      n++;
      used[z.id] = true;
      out.push({ ev: e, zone: z, role: r, lack: "" });
    }
  }
  return grey && !used[grey.zone.id] ? out.concat([grey]) : out;
}

/** 选项上差的那一样；没差返回 null。门槛的别的几样（标记、钱、分数）还是 lifeOptionLock */
function cueOptionLock(s: LifeState, c: Content, role: Role, ev: LifeEvent, o: EventOption, swing: number, bond?: Bond, grown?: boolean): string | null {
  return cueLack(s, c, role, o.need) || lifeOptionLock(ev, o, s.persons![role], swing, bond, grown);
}

/** 选了以后另外得的：熟练度、捡到和用掉的东西、推得开的门、留在地方上的记号 */
function cueGive(s: LifeState, c: Content, role: Role, e: OptionEffects): LogEntry[] {
  var out: LogEntry[] = [];
  for (var id in e.xp || {}) {
    var def = pursuitFind(c, id), p = s.persons![role], was = pursuitOf(p, id);
    // 平常日子里碰上的：攒到眼下这一级的顶，不替人跳级；一级还没有的，到一级为止
    if (def) out = out.concat(pursuitGain(s, c, role, def, e.xp![id], Math.min(9, was ? was.lv + 1 : 1), { xp: 0, s: {}, money: 0 }));
  }
  if (e.item) cityTake(s, role, e.item);
  if (e.lose) cityLose(s, role, e.lose);
  if (e.open) cityOpen(s, e.open);
  if (e.mark) cityMark(s, e.mark.at, e.mark.what);
  return out;
}

// ---------- 按「接着过」，今天还什么都没碰上 ----------

interface WorldState {
  /** 刚按了「接着过」、让人带到一件事跟前的：下一跳碰上就碰上，没碰上这一段照过。可选：只在这一跳里有 */
  come?: Role[];
}

/** 这件事这会儿带不带得过去：在哪个地点。null 是去不成 */
function cueReach(s: LifeState, c: Content, who: Role[], zone: string | null | undefined, when: [number, number] | null | undefined): Zone | null {
  var z = zone ? lifeMapIndex(c).zones[zone] : null, sc = z ? lifeAt(lifeMapIndex(c).scenes, z.scene) : null;
  if (!z || !sc || !worldOverlaps(when, s.world!.slot) || !townWalks(s, c, z.id)) return null;
  return who.every(function (r) { return !worldSceneLock(s, c, sc!, r) && !birthZoneShut(s, z!, r) && !!sc!.far === outsideFar(s, c, r); }) ? z : null;
}

/**
 * 走着玩的人按「接着过」，今天还一件都没碰上：把今天排在某个地点的那件、或者纸签上的一件带到跟前，不让一天空着翻过去。
 * 碰上过的日子、自己会来的不管。pal 是电脑陪着的那个座位，两个人的事叫得动 TA；
 * 对面是真人，要等 TA 也按了「接着过」。带得成就把人搁到那儿、返回 true，下一跳 worldFate 照常开始
 */
function cueCome(s: LifeState, c: Content, role: Role, pal: Role | null): boolean {
  var w = s.world!, a = w.actors[role], f = w.fate, mine = f[role];
  if (s.turn === 0 || !a || !a.c || a.o || !worldIdle(a) || breathHold(s, false) || w.slot < Math.floor(treatHash(s, "come" + role + s.turn) * 3)) return false;
  if (dayCards(s, role) > 0) return false;
  // 自己会来的：关口、傍晚轮到的一辈子的线、没写地点的小事。猜拳、家里安排的（side、treat）不算，两个人不在一处就一直来不了
  var owed = [f.milestone, f.arc && f.arc[role], mine && !lifeFindEvent(c, mine).where ? mine : null];
  if (owed.some(function (id) { return !!id && w.done.indexOf(id) < 0; })) return false;
  var you = lifeOther(role), b = w.actors[you];
  // 手上刚替 TA 定下的事放得下；上学上班、睡着了的叫不动
  var free = !!b && s.persons![you].alive && !b.asleep && (!b.action || (b.from === w.slot && !worldFindAction(c, b.action).duty));
  var pair = pal === you ? free : free && !!b!.c && worldIdle(b!) && !!w.ready[you];
  var to: Zone | null = null, who: Role[] = [];
  var put = function (roles: Role[], zone: string | null | undefined, when: [number, number] | null | undefined) {
    if (!to && zone) { to = cueReach(s, c, roles, zone, when); who = roles; }
  };
  if (pair && f.mirror && w.done.indexOf(f.mirror) < 0) put([role, you], lifeFindEvent(c, f.mirror).where, lifeFindEvent(c, f.mirror).when);
  if (mine && w.done.indexOf(mine) < 0) put([role], lifeFindEvent(c, mine).where, lifeFindEvent(c, mine).when);
  cueHints(s, c).forEach(function (h) {
    if (!h.lack && (h.role ? h.role === role : pair)) put(h.role ? [role] : [role, you], h.zone.id, h.ev.when);
  });
  if (!to) return false;
  var z: Zone = to, sc = lifeAt(lifeMapIndex(c).scenes, z.scene)!;
  who.forEach(function (r) {
    var x = w.actors[r]!;
    if (x.action) { worldCancel(s, c, r); worldClearAction(x); }
    x.x = (z.span[0] + z.span[1]) / 2;
    x.y = sc.floors[z.floor];
  });
  w.come = [role];
  return true;
}
