// 城里的账：谁在哪儿做过什么、做过几回、口袋里揣着什么、哪道门开过（docs/CUES.md 第六节）。
// 都在 LifeState.city 里，全是可选字段，不抬存档版本。「由头」的 did / since / been / has 从这儿问（cue.ts）。

/** 一件事的账：两个人合起来几回，各自几回，每个选项几回（带谁的），上回几岁、第几天 */
interface CityDid { n: number; by: { [R in Role]?: number }; pick?: { [opt: string]: number }; age: number; day: number }
interface CityState {
  did: { [id: string]: CityDid };
  /** 去过几回 */
  been: { [place: string]: number };
  /** 推得开的门、翻得过的墙 */
  open?: string[];
  /** 留在地方上的东西：在哪儿、是什么、几岁留的 */
  marks?: { at: string; what: string; age: number }[];
  /** 口袋里的 */
  bag?: { [R in Role]?: string[] };
  /** 差一点的时候说过的那句，一辈子一回 */
  told?: string[];
  /** 这会儿的天、牵没牵着手：走路版报上来的，没有就当晴天、没牵 */
  sky?: string;
  hand?: boolean;
}
interface LifeState { city?: CityState }

function cityOf(s: LifeState): CityState {
  if (!s.city) s.city = { did: {}, been: {} };
  return s.city;
}

/** 记一回。pick 是选了哪一样 */
function cityDid(s: LifeState, role: Role, id: string, pick?: string): void {
  var all = cityOf(s).did, d = all[id] || { n: 0, by: {}, age: 0, day: 0 };
  d.n += 1;
  d.by[role] = (d.by[role] || 0) + 1;
  if (pick) {
    var m = d.pick || {};
    m[pick] = (m[pick] || 0) + 1;
    m[role + "." + pick] = (m[role + "." + pick] || 0) + 1;
    d.pick = m;
  }
  d.age = lifeAgeAt(s.turn);
  d.day = s.turn;
  all[id] = d;
}

/**
 * 做过几回。key 是一件事的 id，或者「事.选项」。不写 role 就数两个人合起来的。
 * 账上没有的到别处找：平常碰上的事在长卷里（一件一回），两个人一起做的行动在 traces 里（回数按一起做的算，不分谁）
 */
function cityCount(s: LifeState, key: string, role?: Role): number {
  var dot = key.indexOf("."), id = dot < 0 ? key : key.slice(0, dot), pick = dot < 0 ? "" : key.slice(dot + 1);
  var d = s.city && s.city.did[id];
  if (d) return (pick ? (d.pick || {})[role ? role + "." + pick : pick] : role ? d.by[role] : d.n) || 0;
  var tr = !pick && s.traces && s.traces[id];
  if (tr) return tr.length;
  var n = 0;
  for (var i = 0; i < s.log.length; i++) {
    var e = s.log[i], hit = 0;
    for (var j = 0; j < ROLES.length; j++) {
      var r = ROLES[j];
      if (e.events && e.events[r] === id && (!role || role === r) && (!pick || e.choices[r] === pick)) hit = 1; // 两个人一起的那件算一回
    }
    n += hit;
  }
  return n;
}

/** 上回做它是几岁；没做过 null */
function cityLast(s: LifeState, id: string): number | null {
  var d = s.city && s.city.did[id];
  if (d) return d.age;
  var tr = s.traces && s.traces[id];
  if (tr && tr.length) return tr[tr.length - 1];
  for (var i = s.log.length - 1; i >= 0; i--) {
    var e = s.log[i];
    if (e.events && (e.events.qing === id || e.events.mei === id)) return e.age;
  }
  return null;
}

/** 去过一回（隔多久算下一回由报的那边管） */
function cityVisit(s: LifeState, place: string): void {
  var b = cityOf(s).been;
  b[place] = (b[place] || 0) + 1;
}

function cityBeen(s: LifeState, place: string): number {
  return (s.city && s.city.been[place]) || 0;
}

function cityHas(s: LifeState, role: Role, item: string): boolean {
  if ((s.persons![role] as any).heirloomId === item) return true;
  var bag = s.city && s.city.bag && s.city.bag[role];
  return !!bag && bag.indexOf(item) >= 0;
}

function cityTake(s: LifeState, role: Role, item: string): void {
  var c = cityOf(s), bag = c.bag || (c.bag = {});
  if (!cityHas(s, role, item)) bag[role] = (bag[role] || []).concat([item]);
}

function cityLose(s: LifeState, role: Role, item: string): void {
  var bag = s.city && s.city.bag;
  if (bag && bag[role]) bag[role] = bag[role]!.filter(function (x) { return x !== item; });
}

function cityOpen(s: LifeState, door: string): void {
  var c = cityOf(s);
  if ((c.open || []).indexOf(door) < 0) c.open = (c.open || []).concat([door]);
}

function cityIsOpen(s: LifeState, door: string): boolean {
  return !!(s.city && s.city.open && s.city.open.indexOf(door) >= 0);
}

/** 一处一样东西只留一份 */
function cityMark(s: LifeState, at: string, what: string): void {
  var c = cityOf(s), list = c.marks || [];
  if (!list.some(function (m) { return m.at === at && m.what === what; })) c.marks = list.concat([{ at: at, what: what, age: lifeAgeAt(s.turn) }]);
}

/** 差一点的时候那一句：头一回问返回 true，往后都是 false */
function cityTellOnce(s: LifeState, id: string): boolean {
  var c = cityOf(s), list = c.told || [];
  if (list.indexOf(id) >= 0) return false;
  c.told = list.concat([id]);
  return true;
}

var PART_CITY: LifePart = {
  key: "city",
  keep: ["city"],
  repair: function (s, c, notes) {
    var x = s.city as any;
    if (!x) return;
    if (typeof x !== "object" || !x.did || !x.been) { notes.push("city 坏了，从空的开始"); s.city = { did: (x && x.did) || {}, been: (x && x.been) || {} }; }
  },
};
