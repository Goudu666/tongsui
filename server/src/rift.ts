// 真闹翻一回，再和好（content/events/rift.yaml，写法见 docs/DRAMA.md 第十节）。
// 以前吵翻的几件都压在随机池里，要正好凑齐由头、又正好两个人都走过去：48 世里只碰上 2 世，主线写好的「断了来往」几乎没人看得见。
//   那天夜里  年三十（主线第四章）过完，人还在一块儿，接着就是它
//   和好      断了以后隔 RIFT_GAP 个日子：不住对门的一早在早点铺的队里，住对门的夜里停电；没和好的，中年在小卖部再碰上一回
// 断不断由选项定：有一个人把最难听的实话说了，或者两个人都掉头走了，才断（anyone / resonance 上的 p_estranged）。
// 局面里不另存东西：都从长卷和标记里看。

/** 一个人选了就算数的结果：选得不一样、有一个人选了这几样之一，用它，不用 dissonance。排在前头的先算 */
interface RiftEnd { text: string; memory?: string; bond: Partial<Bond>; flags: string[] }
interface LifeEvent { anyone?: { [optionId: string]: RiftEnd } }

var RIFT_NIGHT = "rf_night";
/** 哪几件过完了接着吵：年三十的几个变体。本来就冷着脸（cold）、已经断了的（shut）不接 */
var RIFT_AFTER = ["s4_new_year", "s4_new_year_bags", "s4_new_year_apart"];
var RIFT_MAKEUP = ["rf_queue", "rf_door", "rf_last"];
/** 断了以后（上一回没和好也一样）隔几个日子才碰得上：得让两个人真有几天谁也不理谁 */
var RIFT_GAP = 3;
/** 和好那件在哪一段、哪张图、几岁到几岁：队是早上的队，停电是晚上。年轻时候错过了，中年再有一回 */
var RIFT_WHEN: { [id: string]: { slot: number; scene: string; from: number; to: number } } = {
  rf_queue: { slot: 0, scene: "street", from: 18, to: 32 },
  rf_door: { slot: 4, scene: "building", from: 18, to: 32 },
  rf_last: { slot: 3, scene: "street", from: 33, to: 59 },
};

/** 选得不一样的两个人里，有没有谁选了一个人就算数的那样 */
function riftAnyone(ev: LifeEvent, picks: { [R in Role]?: string | null }): RiftEnd | null {
  for (var id in ev.anyone || {}) if (picks.qing === id || picks.mei === id) return ev.anyone![id];
  return null;
}

/** 断了（或者上一回没和好）以后过了几个日子。没断、已经和好了的是 -1；找不着是哪天断的（老存档）当早就断了 */
function riftDays(s: LifeState, c: Content): number {
  var f = s.persons!.qing.flags;
  if (f.indexOf("p_estranged") < 0 || f.indexOf("p_reunited") >= 0) return -1;
  for (var i = s.log.length - 1; i >= 0; i--) {
    var e = s.log[i];
    if (e.kind !== "mirror" || !e.events.qing || !e.choices.qing) continue;
    if (RIFT_MAKEUP.indexOf(e.events.qing) >= 0) return s.turn - e.turn; // 碰上了，没和好
    var ev = lifeFindEvent(c, e.events.qing);
    var end = e.resonance ? ev.resonance && ev.resonance[e.choices.qing] : riftAnyone(ev, e.choices) || ev.dissonance;
    if (end && end.flags && end.flags.indexOf("p_estranged") >= 0) return s.turn - e.turn;
  }
  return RIFT_GAP;
}

function riftStart(s: LifeState, c: Content, id: string, out: WorldTick, scene: string | null): boolean {
  var w = s.world!, roles: Role[] = ["qing", "mei"];
  for (var i = 0; i < roles.length; i++) {
    lastDrop(s, c, roles[i]);
    var at = scene ? storyPlace(s, c, scene, roles[i]) : null;
    if (!at) continue;
    var a = w.actors[roles[i]]!;
    a.x = at.at[0] + i * 70;
    a.y = at.at[1];
    if (outsideFar(s, c, roles[i])) (w.ferry = w.ferry || {})[roles[i]] = scene!; // 住外地、回来待两天的：过完了车送回去（treat.ts）
  }
  w.event = { eventId: id, kind: "mirror", roles: roles, choices: {}, shadow: [] };
  out.started = w.event;
  return true;
}

/** 这会儿该不该过这两件里的一件。开始了就返回 true（out.started） */
function riftBegin(s: LifeState, c: Content, out: WorldTick): boolean {
  var w = s.world!;
  var age = lifeAgeAt(s.turn);
  if (worldAliveRoles(s).length < 2 || age < RIFT_WHEN.rf_queue.from || age > RIFT_WHEN.rf_last.to) return false;
  var flags = s.persons!.qing.flags.concat(s.persons!.mei.flags);
  var last: string | null = null; // 今天过的末一件两个人的事（后头可能还跟着同框、拉钩那样的条目）
  for (var k = s.log.length - 1; k >= 0 && s.log[k].turn === s.turn && !last; k--) if (s.log[k].kind === "mirror") last = s.log[k].events.qing;
  if (last && RIFT_AFTER.indexOf(last) >= 0) {
    var night = lifeFind(c.events, RIFT_NIGHT);
    return lifeHasNone(flags, night.requires.notFlags) && !lifeSeenIds(s)[RIFT_NIGHT] && riftStart(s, c, RIFT_NIGHT, out, null);
  }
  var days = riftDays(s, c);
  if (days < RIFT_GAP || worldMilestoneDue(s)) return false;
  var t = lifeTimeAt(s.turn);
  if (!treatReach(s, c, t, "qing") || !treatReach(s, c, t, "mei")) return false; // 出了国的、在部队的回不来；住外地的回来待两天，照样碰得上
  for (var i = 0; i < RIFT_MAKEUP.length; i++) {
    var ev = lifeFind(c.events, RIFT_MAKEUP[i]), when = RIFT_WHEN[ev.id];
    if (w.slot !== when.slot || age < when.from || age > when.to || lifeSeenIds(s)[ev.id]) continue;
    if (!lifeHasAll(flags, ev.requires.flags) || !lifeHasNone(flags, ev.requires.notFlags)) continue;
    return riftStart(s, c, ev.id, out, when.scene);
  }
  return false;
}
