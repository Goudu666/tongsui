// 家里安排的（docs/BIRTH.md 第十节）：头等人家隔三差五给两个人备下一件高兴的事，车来把两个人一块儿接过去。
//
// 事件上写 treat: true（content/events/rich_joy.yaml）。写了的：
//   - 不进随机池，另排在 fate.treat 上：那天原来有什么照旧有什么，这是多出来的一件。
//     十三岁以后主线把日子排满了，随机的默契事一辈子才轮到三四回，分量写得再重也抽不到；
//   - 哪个年纪排几件写在 TREAT_QUOTA，摊在那个年纪的头尾之间；这一世轮到哪几件按种子定，两世不重样；
//   - 不吃随机数：没有这种人家的一生，一步都不变；
//   - 先让主线和关口。到了它写的 when 里最晚的那一段（最早傍晚），两个人都在、都闲着就来，不用人走到哪儿去找；睡早了、忙着没赶上，明天还来；
//   - 谁出的钱（treatPaid）：成家以前是家里的，家里不管了（fam_cut）就没有。三十岁起花的是自己的，跟家里闹翻了也照样有，手头得够得上小康。
//     败了（fam_fallen）的没有。写 treat: free 的不花谁的钱（老司机歇班来的那一趟），不看这些；
//   - 小时候两个人得在一片。成年以后住外地的也接得来，说走就走的那几件连海边都去得了；过完了，下一段车把人送回自己的床边（treatHome）。

/** 每个年纪最多排几件 */
var TREAT_QUOTA: { [stage: string]: number } = { childhood: 2, teen: 2, young: 2, middle: 2, old: 1 };
/** 最早第几段（SLOTS：早上 / 上午 / 下午 / 傍晚 / 晚上）。写了 when、早早就过去了的照 when */
var TREAT_SLOT = 3;
/** 几岁起花自己的（和安家那一关同岁） */
var TREAT_OWN_AGE = 30;
/** 跟家里闹翻了的，自己手头够得上第几等人家才摆得起 */
var TREAT_OWN_TIER = 2;
/** 出口上写的路程有这么多分钟，那张图就算远：过完了车送回来 */
var TREAT_LONG = 60;

interface LifeEvent {
  /** 头等人家安排的（treat.ts）：不进随机池，另排一格，两个人一块儿被接过去 */
  treat?: boolean;
  /** 不花谁的钱：家里不管了、败了也来 */
  treatFree?: boolean;
  /** 摆给不是头等人家的那一个看的正文（「TA 打了一个电话」那一头）。没写两个人看一样的 */
  textTa?: string;
}
interface PendingEvent {
  /** 家里的车把人接过来的（treat.ts）：客户端先演车到，再摆卡 */
  ride?: boolean;
}

/** 0 到 1 之间，同一世同一个名字永远一样 */
function treatHash(s: LifeState, key: string): number {
  var h = (s.seed ^ 0x5bd1e995) >>> 0;
  for (var i = 0; i < key.length; i++) h = Math.imul(h ^ key.charCodeAt(i), 0x01000193) >>> 0;
  h = Math.imul(h ^ (h >>> 15), 0x2c1b3c6d) >>> 0;
  return ((h ^ (h >>> 13)) >>> 0) / 4294967296;
}

/** 这件事有没有人摆得起 */
function treatPaid(s: LifeState, c: Content, t: TimeInfo, ev: LifeEvent): boolean {
  if (ev.treatFree) return true;
  for (var i = 0; i < ROLES.length; i++) {
    var p = s.persons![ROLES[i]];
    if (!lifeHasFlag(p, "born_villa") || lifeHasFlag(p, "fam_fallen")) continue;
    if (!lifeHasFlag(p, "fam_cut") || (t.age >= TREAT_OWN_AGE && birthWorthTier(c, p) >= TREAT_OWN_TIER)) return true;
  }
  return false;
}

/** 这个人今天车接不接得来。住在家这一片的总接得来；住外地的成年以后接得来，出了国的、在部队里的不行 */
function treatReach(s: LifeState, c: Content, t: TimeInfo, role: Role): boolean {
  if (!outsideFar(s, c, role)) return true;
  var p = s.persons![role];
  if (t.stage !== "young" && t.stage !== "middle") return false;
  return t.age >= 22 || (!lifeHasFlag(p, "uni_abroad") && !lifeHasFlag(p, "army"));
}

/** 出门才到得了的图（海边、TA 念书的那座城）：平常锁着，成年以后车送得到。外地那座城得有人住在那儿才去 */
function treatAbroad(s: LifeState, c: Content, t: TimeInfo, sc: Scene): boolean {
  if (!sc.far || (t.stage !== "young" && t.stage !== "middle")) return false;
  return !!sc.trip || outsideFar(s, c, "qing") || outsideFar(s, c, "mei");
}

/**
 * 今天家里备下了哪一件，没有就是 null。
 * ok：岁数、标记，和随机的默契事一样看；open：这件事出在的那张图两个人平常都去得了（worldStartDay）
 */
function treatToday(s: LifeState, c: Content, t: TimeInfo, seen: { [id: string]: boolean }, ok: (e: LifeEvent) => boolean, open: (e: LifeEvent) => boolean): string | null {
  var quota = TREAT_QUOTA[t.stage] || 0, done = 0, lo = 999, hi = 0;
  var can: LifeEvent[] = [];
  for (var i = 0; i < c.events.length; i++) {
    var e = c.events[i];
    if (!e.treat || e.stage !== t.stage) continue;
    lo = Math.min(lo, e.requires.minAge || 0);
    hi = Math.max(hi, e.requires.maxAge || (e.requires.minAge || 0) + 12);
    if (seen[e.id]) done++;
    else if (ok(e) && treatPaid(s, c, t, e) && (treatAbroad(s, c, t, treatScene(c, e)) || open(e))) can.push(e);
  }
  if (!can.length || done >= quota) return null;
  // 摊开：第几件从这个年纪的几分之几起排
  if (t.age < lo + (hi - lo) * (done + 0.5 * treatHash(s, t.stage + done)) / quota) return null;
  if (!treatReach(s, c, t, "qing") || !treatReach(s, c, t, "mei")) return null;
  var best = can[0];
  for (var j = 1; j < can.length; j++) if (treatHash(s, can[j].id) < treatHash(s, best.id)) best = can[j];
  return best.id;
}

function treatScene(c: Content, ev: LifeEvent): Scene {
  return lifeAt(lifeMapIndex(c).scenes, lifeAt(lifeMapIndex(c).zones, ev.where!).scene);
}

/** 从第几段起来：when 里最晚的那一段，最早傍晚；整个窗口都在傍晚以前的，就是窗口的末一段 */
function treatSlot(ev: LifeEvent): number {
  var last = 0;
  for (var i = 0; i < SLOTS.length; i++) if (worldOverlaps(ev.when, i)) last = i;
  return Math.min(last, TREAT_SLOT);
}

/** 今天的主线还没过、也还没错过：让它 */
function treatWaits(s: LifeState, c: Content): boolean {
  var w = s.world!, ids = [w.fate.mirror, w.fate.qing, w.fate.mei];
  for (var i = 0; i < ids.length; i++) {
    var st = ids[i] ? storyFindEvent(c, ids[i]!) : null;
    if (st && w.done.indexOf(st.id) < 0 && storySlotIndex(st) >= w.slot) return true;
  }
  return false;
}

/** 这一段来不来；来就把两个人送过去、把事情摆上，返回它 */
function treatNow(s: LifeState, c: Content, online: { [R in Role]: boolean }): PendingEvent | null {
  var w = s.world!, id = w.fate.treat;
  if (!id || w.done.indexOf(id) >= 0) return null;
  var ev = lifeFindEvent(c, id);
  if (!storyNow(ev, w.slot) || w.slot < treatSlot(ev) || treatWaits(s, c) || worldAliveRoles(s).length < 2) return null;
  var zone = lifeAt(lifeMapIndex(c).zones, ev.where!), sc = treatScene(c, ev), t = lifeTimeAt(s.turn);
  var abroad = treatAbroad(s, c, t, sc), away = false;
  for (var i = 0; i < ROLES.length; i++) {
    var a = w.actors[ROLES[i]]!;
    // 在线的人手上没事才接；影子刚替他定下的，撤下来
    var free = online[ROLES[i]] ? worldIdle(a) : !a.asleep && (!a.action || a.from === w.slot);
    if (!free || (worldFarAt(c, a) !== !!sc.far && !abroad && !treatReach(s, c, t, ROLES[i]))) return null;
    var at = worldSceneAt(c, a.y);
    if (at && at.id === sc.id) continue;
    if (!abroad && worldSceneLock(s, c, sc, ROLES[i])) return null;
    away = true;
  }
  var stand = treatStand(c, zone);
  for (var j = 0; j < ROLES.length; j++) {
    var r = ROLES[j], b = w.actors[r]!;
    if (b.action) worldCancel(s, c, r);
    delete w.ready[r];
    if (!away) continue;
    b.x = stand[0] + (r === "mei" ? 60 : 0);
    b.y = stand[1];
    outsideSeen(s, sc, r);
    if (abroad) {
      if (!w.trip) w.trip = {};
      w.trip[r] = sc.id; // 今天这张图对他开着（worldSceneLock）
    }
    if (treatLong(c, sc) || worldFarAt(c, b) !== !!worldSceneOf(c, treatBed(s, c, r)).far) {
      if (!w.ferry) w.ferry = {};
      w.ferry[r] = sc.id;
    }
  }
  var pe: PendingEvent = { eventId: id, kind: "mirror", roles: ROLES.slice(), choices: {}, shadow: [] };
  if (away) pe.ride = true;
  return pe;
}

/** 站在哪儿：那一片头一个点位跟前 */
function treatStand(c: Content, zone: Zone): [number, number] {
  for (var i = 0; i < c.map.spots.length; i++) if (c.map.spots[i].zone === zone.id) return [c.map.spots[i].at[0], c.map.spots[i].at[1]];
  return outsideLanding(c, lifeAt(lifeMapIndex(c).scenes, zone.scene));
}

/** 从那张图自己走不回来：出门才到得了的，或者每个出口都得坐上一趟车 */
function treatLong(c: Content, sc: Scene): boolean {
  if (sc.trip) return true;
  var outs = c.map.exits.filter(function (x) { return x.scene === sc.id; });
  return outs.length > 0 && outs.every(function (x) { return (x.ride || 0) >= TREAT_LONG; });
}

/** 今晚睡哪张床。住外地、今天让主线叫回来了的（w.back）睡家里，夜里可能还有一件；别的和早上醒来的是同一张 */
function treatBed(s: LifeState, c: Content, role: Role): Spot {
  return s.world!.back && outsideFar(s, c, role) ? worldBedAt(s, c, role) : worldHomeBed(s, c, role);
}

/**
 * 车把接出来的人送回自己的床边：过完那件事的下一段一开头；事情就出在末一段的，当场送。
 * 睡下了的、手上有事的不动；已经自己回来了的不动
 */
function treatHome(s: LifeState, c: Content) {
  var w = s.world!;
  if (!w.ferry) return;
  for (var i = 0; i < ROLES.length; i++) {
    var r = ROLES[i], from = w.ferry[r], a = w.actors[r];
    if (!from || !a || !worldIdle(a)) continue;
    var at = worldSceneAt(c, a.y), bed = treatBed(s, c, r);
    if ((at && at.id === from) || worldFarAt(c, a) !== !!worldSceneOf(c, bed).far) {
      a.x = bed.at[0];
      a.y = bed.at[1];
    }
    if (w.trip && w.trip[r] === from) delete w.trip[r];
  }
  delete w.ferry;
}
