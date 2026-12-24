// 有一个在外地的那几年（content/events/far.yaml，写法见 docs/DRAMA.md 第十一节）。
// 以前这几年一声不响：一天淡三到六点，一辈子按日子扣掉的亲近，四分之三扣在这儿，玩的人只看见数小了。
//   隔着两片地方的那天晚上   通一回电话
//   外地的那个回来一趟的当天   晚上，明早又要走
// 一天最多一场，每场一辈子一回；今天有主线、有关口的不来（一天别压两件重的），正断着来往的不来。
// 过大关的当天夜里另有几场（gates）：关一早就过完了，到了夜里，说的是这件事头一个告诉谁。
// 局面里不另存东西：演过没有看长卷。

/** 演过一场的那天只淡这么多。和隔着老远敲过（KNOCK_KEEP）取小的，不连着乘 */
var FAR_KEEP = 0.4;
var FAR_AGES = [19, 59];
/** 从傍晚那一段起。今天还有别的事两个人没碰上的，先让它，等到夜里 */
var FAR_SLOT = 3;
var FAR_KID = ["mk_school", "mk_junior", "mk_senior", "mk_gaokao"];
/** 电话在前，回来一趟的在后。scene 是把两个人放到哪张图上；没有的就站在各自的地方。写了 gates 的，只在过完那几道关的当天来 */
var FAR_LIST: { id: string; back: boolean; scene: string | null; gates?: string[] }[] = [
  { id: "fr_wind", back: false, scene: null },
  { id: "fr_eight", back: false, scene: null },
  { id: "fr_topic", back: false, scene: null },
  { id: "fr_number", back: false, scene: null },
  { id: "fr_bag", back: true, scene: "street" },
  { id: "fr_see", back: true, scene: "river" },
  { id: "fr_two", back: true, scene: "street" },
  { id: "fr_last", back: true, scene: "street" },
  { id: "fr_photo", back: true, scene: "street" },
  { id: "fr_accent", back: true, scene: "street" },
  { id: "fr_home", back: true, scene: "street" },
  { id: "fr_sleep", back: true, scene: "street" },
  { id: "fr_look", back: true, scene: "street" },
  { id: "fr_table", back: true, scene: "street" },
  { id: "fr_envelope", back: true, scene: "street" },
  { id: "fr_lock", back: true, scene: "street" },
  { id: "fg_wed", back: false, scene: null, gates: ["m_wed"] },
  { id: "fg_key", back: false, scene: null, gates: ["m_settle"] },
  { id: "fg_night", back: false, scene: null, gates: ["m_midlife"] },
  { id: "fg_rise", back: true, scene: "street", gates: ["m_rise2"] },
  { id: "fg_home", back: true, scene: "street", gates: ["m_rise2"] },
  { id: "fg_far", back: false, scene: null, gates: ["m_settle", "m_rise2"] },
  { id: "fg_kid", back: true, scene: "street", gates: FAR_KID },
  { id: "fg_bag", back: true, scene: "street", gates: FAR_KID },
  { id: "fg_busy", back: false, scene: null, gates: FAR_KID },
];

/** 今天演过哪一场（没有就是 null） */
function farToday(s: LifeState): string | null {
  for (var i = s.log.length - 1; i >= 0 && s.log[i].turn === s.turn; i--) {
    var id = s.log[i].kind === "mirror" ? s.log[i].events.qing : null;
    if (id && FAR_LIST.some(function (x) { return x.id === id; })) return id;
  }
  return null;
}

/** 今天该淡多少 */
function farDrift(s: LifeState, drift: number): number {
  return farToday(s) ? drift * FAR_KEEP : drift;
}

/** 今天有主线、关口还没过：让它们。关口过完了的，夜里还能来写给那道关的那一场 */
function farBusy(s: LifeState, c: Content): boolean {
  var f = s.world!.fate;
  if (worldMilestoneDue(s) || (f.force && f.force.length > 0)) return true;
  return [f.mirror, f.qing, f.mei].some(function (id) { return !!id && !!storyFindEvent(c, id); });
}

/** 今天傍晚、夜里该不该过这一场。开始了就返回 true（out.started） */
function farBegin(s: LifeState, c: Content, out: WorldTick): boolean {
  var w = s.world!, age = lifeAgeAt(s.turn);
  if (w.slot < FAR_SLOT || age < FAR_AGES[0] || age > FAR_AGES[1] || worldAliveRoles(s).length < 2 || !lastKnown(s)) return false;
  if (outsideFar(s, c, "qing") === outsideFar(s, c, "mei") || w.actors.qing!.asleep || w.actors.mei!.asleep) return false;
  var flags = s.persons!.qing.flags.concat(s.persons!.mei.flags);
  if (!lifeHasNone(flags, ["p_estranged"]) || farBusy(s, c) || farToday(s)) return false;
  if (w.slot === FAR_SLOT && w.fate.mirror && w.done.indexOf(w.fate.mirror) < 0) return false;
  var apart = worldFarAt(c, w.actors.qing!) !== worldFarAt(c, w.actors.mei!);
  if (apart ? w.warm : !w.back) return false; // 自己坐车去看过 TA 的，不用再演
  var gate = w.fate.milestone, seen = lifeSeenIds(s), best: { id: string; scene: string | null } | null = null;
  for (var i = 0; i < FAR_LIST.length; i++) {
    if (!lifeHasEvent(c, FAR_LIST[i].id)) continue;
    var it = FAR_LIST[i], rq = lifeFind(c.events, it.id).requires;
    if (gate ? !it.gates || it.gates.indexOf(gate) < 0 : it.gates) continue;
    if (it.back === apart || seen[it.id] || age < rq.minAge! || age > rq.maxAge!) continue;
    if (!lifeHasAll(flags, rq.flags) || !lifeHasNone(flags, rq.notFlags)) continue;
    if (!best || treatHash(s, it.id) < treatHash(s, best.id)) best = it; // 哪场先来，一世一个样
  }
  return !!best && riftStart(s, c, best.id, out, best.scene);
}
