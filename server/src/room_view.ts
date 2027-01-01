// 房间往外发的东西：谁在线、发消息、整份快照（SNAPSHOT）、世界状态（WORLD）和它的增量、事件给两边看的那一层。
// 碰 Nakama 的壳文件之一（只用到 dispatcher 和 presence）。这里只读局面，不改局面。
// 不能泄露的东西（TA 选了什么、命运今天安排了什么、随机数）在 snapshot() 和 eventView() 里把关。

/** 这个人「在」：真人连着，或者是电脑陪着的那个座位（一个人过）。电脑的座位只在真人在的时候动，所以真人走了它也不算在 */
function present(s: LifelineMatch, r: Role): boolean {
  if (s.presences[r]) return true;
  return s.record.solo === r && !!s.presences[lifeOther(r)];
}

function online(s: LifelineMatch): { [R in Role]: boolean } {
  return { qing: present(s, "qing"), mei: present(s, "mei") };
}

/** 在线的人各自的安装包协议版本（不在线的是 0）。客户端据此知道对门的包懂不懂新东西，比如「再来一世」。电脑陪着的座位什么都懂 */
function protocols(s: LifelineMatch): { [R in Role]: number } {
  var out = { qing: s.presences.qing ? s.protocols.qing || 0 : 0, mei: s.presences.mei ? s.protocols.mei || 0 : 0 };
  if (s.record.solo && present(s, s.record.solo)) out[s.record.solo] = PROTOCOL_VERSION;
  return out;
}

/** 只发给安装包够新的连接：旧包不认识的消息号不往它那儿送 */
function sendSince(d: nkruntime.MatchDispatcher, s: LifelineMatch, minProtocol: number, op: number, body: any) {
  var to: nkruntime.Presence[] = [];
  for (var i = 0; i < ROLES.length; i++) {
    var p = s.presences[ROLES[i]];
    if (p && (s.protocols[ROLES[i]] || 0) >= minProtocol) to.push(p);
  }
  if (to.length > 0) send(d, op, body, to);
}

/** 给世界用的「在不在」：刚掉线的宽限期内还算在，影子不接手 */
function steering(s: LifelineMatch): { [R in Role]: boolean } {
  var out = online(s);
  for (var i = 0; i < ROLES.length; i++) {
    var r = ROLES[i];
    var left = s.leftAt[r];
    if (!out[r] && left !== undefined && s.tick - left < SHADOW_GRACE_SECONDS * TICK_RATE) out[r] = true;
  }
  return out;
}

function send(d: nkruntime.MatchDispatcher, op: number, body: any, to?: nkruntime.Presence[]) {
  d.broadcastMessage(op, JSON.stringify(body), to || null);
}

/**
 * 发 WORLD。它每秒发五回，一回两千多字节，里头八成半（纸带上的关口、去处、主线、两家的东西、属性……）一天也变不了几回。
 * 认增量的安装包（WORLD_DELTA_SINCE_PROTOCOL）只收和上一回不一样的那几栏：带 dl: 1，客户端并到手里那一份上，tick 回回都带。
 * 头一回、收的人换了（有人进门、重连）、每 WORLD_KEYFRAME_EVERY 回发整份（不带 dl）。旧安装包照旧回回整份，字节和原来一样。
 *
 * 「上一回发了什么」记在闭包里，不进房间的局面：它不是局面，丢了无非多发一回整份；放进局面每一跳都要多拷两千多字节（roomPlain）。
 * Nakama 一个房间一个虚拟机；记在闭包里的缘故见 lifeIndex。单测里一个虚拟机跑好多房间，按房间 + 连接认人。
 */
var worldDelta = (function () {
  var key = "";
  var sent: { [k: string]: string } = {};
  var count = 0;
  var forget = function () { key = ""; };
  var sendWorld = function (d: nkruntime.MatchDispatcher, s: LifelineMatch, view: { [k: string]: any } | null) {
    var fresh: nkruntime.Presence[] = [];
    var old: nkruntime.Presence[] = [];
    for (var i = 0; i < ROLES.length; i++) {
      var p = s.presences[ROLES[i]];
      if (p) ((s.protocols[ROLES[i]] || 0) >= WORLD_DELTA_SINCE_PROTOCOL ? fresh : old).push(p);
    }
    if (!view || fresh.length === 0) {
      key = "";
      send(d, OP.WORLD, view);
      return;
    }
    // 一栏一栏编成 JSON：整份就是把它们拼起来（和 JSON.stringify(view) 一个字不差），比一比哪几栏和上回不一样也是它
    var parts: { [k: string]: string } = {};
    var full: string[] = [];
    for (var k in view) {
      var j = JSON.stringify(view[k]);
      if (j === undefined) continue;
      parts[k] = j;
      full.push(JSON.stringify(k) + ":" + j);
    }
    var whole = "{" + full.join(",") + "}";
    if (old.length > 0) d.broadcastMessage(OP.WORLD, whole, old);
    var now = String(s.matchId);
    for (var f = 0; f < fresh.length; f++) now += "|" + fresh[f].sessionId;
    var same = now === key && count % WORLD_KEYFRAME_EVERY !== 0;
    // 少了一栏（上回有、这回没有）增量说不清，发整份
    if (same) for (var sk in sent) if (parts[sk] === undefined) { same = false; break; }
    if (!same) {
      key = now;
      count = 1;
      sent = parts;
      d.broadcastMessage(OP.WORLD, whole, fresh);
      return;
    }
    count++;
    var diff: string[] = ['"dl":1'];
    for (var pk in parts) if (pk === "tick" || parts[pk] !== sent[pk]) diff.push(JSON.stringify(pk) + ":" + parts[pk]);
    sent = parts;
    d.broadcastMessage(OP.WORLD, "{" + diff.join(",") + "}", fresh);
  };
  // forget：有人进门（matchJoin）就调，下一回一定是整份——同一个连接出去又进来、两回广播之间换了人，光看连接认不出来
  return { send: sendWorld, forget: forget };
})();

var SNAPSHOT_LOG_TAIL = 40;

/**
 * 发给某一方的完整状态。进房、断线重连、开局、每天结束时发。
 * - 只带最近的日志，完整的一生在结局时再取
 * - 不能泄露：TA 在事件里选了什么（默契时刻要「不商量」）、命运给今天安排了什么事、随机数状态
 */
/** 发出去的投胎（SNAPSHOT、ROLL_STATE）：每人多带一条 home，几等人家、住哪儿 */
function rollsView(life: LifeState): any {
  var out: any = {};
  for (var i = 0; i < ROLES.length; i++) {
    var r: any = {};
    for (var k in life.rolls[ROLES[i]]) r[k] = (life.rolls[ROLES[i]] as any)[k];
    r.home = birthView(life, CONTENT, ROLES[i]);
    out[ROLES[i]] = r;
  }
  return out;
}

function snapshot(s: LifelineMatch, role: Role) {
  var life = tellSight(s.record.life!, role); // 有结果还没亲口说的，照关口结之前的样子发（tell.ts）
  var view: any = {};
  for (var k in life) {
    // 封着的字（sealed.ts）一个都不许漏出去，只走 sealedView()
    // 背后贴的条（back.ts）、起的外号（nick.ts）：各人看得见的那一份走 OP.BACK、OP.NICK（room_prank.ts），这儿一个字不带
    // duet 不原样给：里面有「对门当年猜我会选什么」，只走 duetView()
    if (k === "rng" || k === "seed" || k === "world" || k === "duet" || k === "sealed" || k === "back" || k === "nick" || k === "tell" || k === "free" || partHides(k)) continue; // free：停下来的日子，走 WORLD
    view[k] = k === "persons" ? pursuitSight(life.persons) : (life as any)[k]; // 爱好里各条线自己的一格不带（pursuit.ts）
  }
  // 生在几等人家、住哪儿（birth.ts）：投胎页上头那一条、对门牌子上「TA 住哪儿」读它。只加了可选字段
  view.rolls = rollsView(life);
  if (life.legacy) view.legacy = againSight(life.legacy); // 上一世怎么演的、没让对方看着的那张画，不带出去（again.ts）
  view.knock = knockOf(life); // 敲三下（knock.ts）：投胎那会儿还没有 WORLD，安装包看这一栏知道这台服务器认 KNOCK、隔壁小床敲过没有
  view.said = natureView(life, role); // 性子（nature.ts）：TA 说了我什么，两个人都说了才给
  view.tell = tellView(s.record.life!, CONTENT, role); // 亲口告诉 TA（tell.ts）：有这一栏的服务器才认 TELL，没有正在说的是 null
  partSights(life, CONTENT, role, view); // 自由日子的几个口子（parts.ts）各自愿意给这个人看的
  view.keep = keepView(life, role); // 留一天（keep.ts）：TA 留的是哪天，走完了才给
  view.abode = { qing: birthHomeOf(life, "qing"), mei: birthHomeOf(life, "mei") };
  if (life.phase !== "roll") view.duet = duetView(life, role);
  view.sealed = sealedView(life, CONTENT);
  // 出生年代和现在是哪个年代（era.ts）：给人看的名字，不给年份
  var ev0 = eraView(life, CONTENT);
  view.cohort = ev0.cohort;
  view.era = life.phase === "life" ? ev0.era : null;
  delete view.eras;
  // 还欠着话的那几天，日志里的猜测也先摘掉，等回完话再揭晓
  view.log = duetLogView(life, role, life.phase === "ended" ? life.log : life.log.slice(-SNAPSHOT_LOG_TAIL));
  // 瞒着这一边的事遮成一句；走完了就摊开，两个人一起看（secret.ts）
  view.log = view.log.map(function (e: LogEntry) { return secretMask(life, CONTENT, role, e); });
  if (life.phase === "ended") view.secrets = secretList(life, CONTENT);
  view.logTotal = life.log.length;
  var w = life.world;
  if (w) {
    var ev: any = null;
    if (w.event) {
      var hides = tellHidesCard(CONTENT, w.event) && tellReady(s);
      ev = {
        eventId: w.event.eventId,
        kind: w.event.kind,
        roles: w.event.roles,
        chosen: { qing: !!w.event.choices.qing, mei: !!w.event.choices.mei },
        mine: w.event.choices[role] || null,
        locks: hides ? tellOwn(role, lifeMilestoneLocks(life, CONTENT)) : lifeMilestoneLocks(life, CONTENT),
        pulls: lifeMilestonePulls(life, CONTENT),
        costs: hides ? tellOwn(role, lifeMilestoneCosts(life, CONTENT)) : lifeMilestoneCosts(life, CONTENT),
        hooks: hides ? tellOwn(role, promiseWarns(life, CONTENT)) : promiseWarns(life, CONTENT),
        tell: hides,
        tandem: tandemView(CONTENT, w.event),
        duo: duoView(life, CONTENT, w.event),
        talk: talkView(life, CONTENT, w.event, role),
        work: workName(life, CONTENT, w.event),
        piece: workPiece(life, CONTENT, w.event),
      };
    }
    view.world = { minute: Math.floor(Math.max(w.minute, townClk(life))), slot: w.slot, ready: worldReadyView(life), playing: w.playing && !life.free, rest: w.rest, actors: w.actors, event: ev, story: storyView(life, CONTENT) };
  } else {
    view.world = null;
  }
  // solo：一个人过（对门由电脑陪着，pal.ts），客户端据此把「回大厅」带回一个人过那页。新加的可选字段，旧包不认也不碍事
  return { lifelineId: s.lifelineId, names: s.record.names, life: view, you: role, online: online(s), protocols: protocols(s), tick: s.tick, solo: !!s.record.solo };
}

/** EVENT 里发出去的那件事：要动手的事只给看得见的那一层（攥到哪一步），不带钟上的时刻和跟着数的那一位的打算。双人戏（duo.ts）只说有一场什么戏 */
function eventView(life: LifeState, pe: PendingEvent): any {
  var duo = duoView(life, CONTENT, pe);
  var aside = asideView(life, CONTENT, pe);
  var work = workName(life, CONTENT, pe);
  if (!pe.tandem && !duo && !aside && !pe.talk && work === undefined) return pe;
  var out: any = {};
  if (work !== undefined) { out.work = work; out.piece = workPiece(life, CONTENT, pe); } // 正文里的 {work}（pursuit_work.ts）
  if (pe.talk) out.talk = { kind: pe.talk.kind }; // 要商量的（talk.ts）：只说开了，细的各人一份，走 TALK
  if (pe.talk && pe.talk.kind === "agree") out.talk.no = talkNo(life, CONTENT, lifeFindEvent(CONTENT, pe.eventId)); // 走不了的那几项摆卡的时候就得知道
  for (var k in pe) if (k !== "duo" && k !== "talk") out[k] = k === "tandem" ? tandemView(CONTENT, pe) : (pe as any)[k];
  if (duo) out.duo = duo;
  if (aside) out.aside = aside;
  return out;
}

/** 两个人这一段定了没有（客户端画在对门的牌子上：「定了」） */
function worldReadyView(life: LifeState): { [R in Role]: boolean } {
  return { qing: worldReady(life, "qing"), mei: worldReady(life, "mei") };
}

/** 今天命运准备的事，露给客户端的那一点：在哪一片、一句提示。发生以前不说是什么事 */
/** lock：条件差一样的由头，写着差什么（「吉他 3 级」）；cue 是它的 id。旧安装包不认这两样，只看见那句话 */
interface HintView { zone: string; text: string; role?: Role; when?: [number, number]; cue?: string; lock?: string }

/**
 * 今天的日程。open：现在还去不去得了。money / energy：照常上一天挣多少、累多少；
 * ways：还能怎么上（shift.ts），牌子上的字、点了发回来的 id、代价都在里头。都是可选字段，PROTOCOL_VERSION 不动
 */
function worldDutyView(life: LifeState, r: Role, d: Duty, p: Person, age: number) {
  var face = shiftFace(CONTENT, p, d, age);
  var ways = shiftWays(life, CONTENT, r).map(function (x) {
    var f = shiftFace(CONTENT, p, x.duty, age);
    return { id: SHIFT_WANT + x.kind, label: x.label, until: f.until, money: f.money, energy: f.energy };
  });
  return {
    label: d.label, spot: d.spot, arrive: d.arrive, until: d.until, slots: worldDutySlots(d),
    done: !!life.world!.dutyDone[r], open: !!worldDutyOpen(life, CONTENT, r), money: face.money, energy: face.energy, ways: ways,
  };
}

/** 不催的那个人：一个人过时的你（对门是电脑，日子停着等你）。两个真人、调试自动驾驶都没有 */
function roomUnhurried(s: LifelineMatch): Role | null {
  return s.record.solo && !s.record.pilot ? lifeOther(s.record.solo) : null;
}

/** 这会儿在等谁、还有几秒影子替他定（wait.ts）。没人在等就是 null */
function holdView(s: LifelineMatch): HoldView | null {
  var life = s.record.life!;
  var here = online(s);
  if (!life.world!.event) return waitSlot(life, here, roomUnhurried(s));
  var h = s.hold && s.seen ? waitEvent(life, CONTENT, here, s.seen.roles, roomUnhurried(s)) : null;
  if (!h || h.key !== s.hold!.key) return null;
  return { role: h.roles[0], sec: Math.max(0, Math.ceil(h.secs - (s.tick - s.hold!.since) / TICK_RATE)), away: h.away, slot: false };
}

function worldView(s: LifelineMatch) {
  var life = tellSight(s.record.life!);
  var w = life.world;
  if (!w) return null;
  var r1 = function (n: number) { return Math.round(n); };
  var actors: any = {};
  var needs: any = {};
  var money: any = {};
  var stats: any = {};
  var fine: any = {};
  var eff: any = {};
  var goals: any = {};
  var tracks: any = {};
  var age = lifeAgeAt(life.turn);
  for (var i = 0; i < ROLES.length; i++) {
    var r = ROLES[i];
    var a = w.actors[r];
    // seq：服务器已处理到这个人的第几条 MOVE，本地玩家拿它对照自己的历史位置做校正
    // tg：这次是搭伴做的；fr：这件事从第几段开始（比这一段早就撤不回了）；rd：这一段在路上花掉的分钟（过桥、坐车，客户端拿它把按钮灰掉）
    // pm：这个人自己的钟（段头 + 路上 + 一件一件做掉的）；sp：这一段一件一件做掉的分钟；did：刚当场结算的那一件（n 递增，见 types.ts 的 Did）
    actors[r] = a ? { x: r1(a.x), y: r1(a.y), act: a.action, spot: a.spot, sleep: a.asleep, seq: s.moveSeq[r] || 0, tg: !!a.together, fr: a.from, rd: worldRide(a, w.slot), pm: worldClock(w, a), sp: worldSpent(a, w.slot), did: a.did || null } : null;
    if (a && a.c) actors[r].c = a.c; // 走着玩的：城图上站哪儿（city.ts）
    if (a && a.b) actors[r].b = a.b;
    if (a && a.u) actors[r].u = a.u;
    // say：电脑陪着的那个人刚说的一句（pal.ts，一个人过才有）。n 变了才是新的一句。只加了可选字段，PROTOCOL_VERSION 不动
    var said = a && s.pals ? palSayView(s.pals[r]) : null;
    if (said) actors[r].say = said;
    var p = life.persons![r];
    needs[r] = { hunger: r1(p.needs.hunger), energy: r1(p.needs.energy), mood: r1(p.needs.mood), clean: r1(p.needs.clean) };
    money[r] = p.money;
    var fa = a ? freeAct(life, CONTENT, r) : null; // 岁数停着、一直在做一样（free.ts）：动作借的是现成行动的
    if (fa) { actors[r].act = fa.act; actors[r].spot = fa.spot; actors[r].sleep = fa.sleep; }
    if (!p.alive || !a) continue;
    // 孩子（family.ts，docs/FAMILY.md）：没有就不发。只加了可选字段，PROTOCOL_VERSION 不动
    var kv = kidView(life, r);
    if (kv) actors[r].kid = kv;
    var mv = mateView(life, r); // 和别人成了家的那位，在家里露面。同上，只加了可选字段
    if (mv) actors[r].mate = mv;
    stats[r] = { body: lifeRound1(p.stats.body), mind: lifeRound1(p.stats.mind), charm: lifeRound1(p.stats.charm), luck: lifeRound1(p.stats.luck) };
    // fine：三项的百分制带一位小数（往下取整）。stats 按一位小数四舍五入，小时候一回只长零点几分，客户端靠它飘「+0.3」、攒着的那一截
    fine[r] = { body: lifeFinePoints(p.stats.body), mind: lifeFinePoints(p.stats.mind), charm: lifeFinePoints(p.stats.charm) };
    eff[r] = worldEfficiency(CONTENT, p);
    goals[r] = wishTape(life, CONTENT, r); // 下一道关；关口都过完了就是心愿（wish.ts）
    var track = lifeTrack(CONTENT, p, age);
    var d = worldDuty(life, CONTENT, r);
    // open：现在还去不去得了（今天有、还没去、没迟到）。客户端靠它决定报到的点位上显示什么
    // unlocks：这个人在关口上挣来的去处（带 requires.flags 的行动里他走得进去的）。客户端不知道标记，靠这张单子决定点位上显示什么
    var unlocks: string[] = [];
    var gated = worldGatedActions(CONTENT);
    for (var ai = 0; ai < gated.length; ai++) {
      var arq = gated[ai].requires!;
      if (lifeHasAll(p.flags, arq.flags) && lifeHasNone(p.flags, arq.notFlags)) unlocks.push(gated[ai].id);
    }
    unlocks = unlocks.concat(meansGuestUnlocks(life, CONTENT, r)); // 对门正在做、带得了你的（学琴、厂里的澡堂）
    // bed：今晚回哪张床（worldHomeBed：自己家、新家、外地的出租屋）。客户端晚上照它指回家的路。只加了可选字段，PROTOCOL_VERSION 不动
    tracks[r] = { id: track.id, label: track.label, unlocks: unlocks, bed: worldHomeBed(life, CONTENT, r).id, duty: d ? worldDutyView(life, r, d, p, age) : null };
  }
  // 今天命运的「提示」：画在地图上，走近了才知道是什么事
  // role：只轮得到谁（两个人的事不写）；when：碰得上的钟点。客户端拿这两样在出口的门牌底下替他指路（world_view.gd 的 _hint_exits），只加了可选字段
  var hints: HintView[] = [];
  var fates = [w.fate.mirror, w.fate.qing, w.fate.mei];
  for (var f = 0; f < fates.length; f++) {
    var id = fates[f];
    if (!id || w.done.indexOf(id) >= 0) continue;
    var fe = lifeFindEvent(CONTENT, id);
    if (!fe.where || !fe.hint) continue;
    var hv: HintView = { zone: fe.where, text: fe.hint };
    if (f > 0) hv.role = ROLES[f - 1];
    if (fe.when) hv.when = [fe.when[0], fe.when[1]];
    hints.push(hv);
  }
  // 由头（cue_day.ts）：今天够条件的几件露个马脚，差一样的最多露一件
  cueHints(life, CONTENT).forEach(function (h) {
    var q = h.ev.cue!, cv: HintView = { zone: h.zone.id, text: h.lack ? q.lack + "（" + h.lack + "）" : (q.look && (q.look.see || q.look.hear)) || h.ev.title, cue: h.ev.id };
    if (h.role) cv.role = h.role;
    if (h.ev.when) cv.when = [h.ev.when[0], h.ev.when[1]];
    if (h.lack) cv.lock = h.lack;
    hints.push(cv);
  });
  // tandem：要两个人同时动手的事攥到哪一步、各数了几下（tandem.ts）；不是那种事就是 null
  var ev = w.event ? { eventId: w.event.eventId, kind: w.event.kind, roles: w.event.roles, chosen: { qing: !!w.event.choices.qing, mei: !!w.event.choices.mei }, tandem: tandemView(CONTENT, w.event), duo: duoView(life, CONTENT, w.event) } : null;
  // tick：服务器时间轴（每秒 TICK_RATE 跳），客户端按它做插值缓冲
  // bond 一项一项写：局面里的对象每一跳键的先后不一定（goja 里是 Go 的 map），原样交出去 worldDelta 会当成变了
  return partViews(life, CONTENT, {
    tick: s.tick, minute: Math.floor(Math.max(w.minute, townClk(life))), slot: w.slot, ready: worldReadyView(life), playing: w.playing && !life.free, wait: Math.floor(w.wait), rest: w.rest, actors: actors, needs: needs, money: money, event: ev, bond: { sync: life.bond.sync, close: life.bond.close, distance: life.bond.distance }, hints: hints,
    stats: stats, fine: fine, eff: eff, goals: goals, tracks: tracks,
    // 纸带：这一章，和今天的「下一件事」（主线，story.ts）
    story: storyView(life, CONTENT),
    // 现在是哪个年代、街景用哪一套（era.ts）
    era: eraView(life, CONTENT).era,
    // 两户人家这会儿各有什么、谁在自己家买得了什么（home.ts）：客户端照着摆屋里的东西，判 requires.home / buys
    homes: homeView(life, CONTENT),
    buys: { qing: homeBuyList(life, CONTENT, "qing"), mei: homeBuyList(life, CONTENT, "mei") },
    // 本事（skill.ts）：各自学到手的、这会儿报得了名或者正在上的课（按钮上写学费还是第几回）
    skills: { qing: skillView(life, CONTENT, "qing"), mei: skillView(life, CONTENT, "mei") },
    // 习惯（habit.ts）：各自养成了哪些、这会儿该挑哪一道坎的。只加了可选字段，PROTOCOL_VERSION 不动
    habits: { qing: habitView(life, CONTENT, "qing"), mei: habitView(life, CONTENT, "mei") },
    // 心思（focus.ts）：各自定的是哪样、这会儿日子是不是自己在过、该不该重新定。只加了可选字段，PROTOCOL_VERSION 不动
    focus: { qing: focusView(life, CONTENT, "qing", roomAutoOn(s, "qing"), roomAsk(s, "qing"), roomSeek(s)), mei: focusView(life, CONTENT, "mei", roomAutoOn(s, "mei"), roomAsk(s, "mei"), roomSeek(s)) },
    // 剪接（skim.ts）：这会儿是不是剪着过。只加了可选字段，PROTOCOL_VERSION 不动
    skim: roomSkims(s, life),
    // 叫车、抄近路（lift.ts）：各自会哪一种，这一段里谁刚叫过。只加了可选字段，PROTOCOL_VERSION 不动
    lift: liftView(life, CONTENT),
    // 这一段里做过了的顺手的事（"qing:wash"）：同一件一段只做一回，按钮照它灰掉。只加了可选字段，PROTOCOL_VERSION 不动
    quick: w.quick,
    // 等（tandem.ts）：今天那件默契事谁先到了地方、等了多久。没人在等就是 null
    early: tandemEarlyView(life, CONTENT),
    // 拉钩（promise.ts）：这会儿摆着的钩、各伸了哪一个，拉上了还没到岁数的。没有就是 null。只加了可选字段，PROTOCOL_VERSION 不动
    promise: promiseView(life, CONTENT),
    // 合影（photo.ts）：谁叫了谁、点头了没有；没人叫是 {}。只加了可选字段，PROTOCOL_VERSION 不动
    photo: photoView(s.photo),
    // 敲三下（knock.ts）：该不该定暗号、谁起的头、定下来的节奏。有这一栏的服务器才认 KNOCK。只加了可选字段，PROTOCOL_VERSION 不动
    knock: knockView(life),
    walk: walkView(s),
    // 商量着来（talk.ts）：有这一栏的服务器才认 TALK。只加了可选字段，PROTOCOL_VERSION 不动
    talk: {},
    // 爱好（pursuit.ts）：各样几级、离下一级几成、是不是岁数压着；free（free.ts）：岁数停着没有、谁在一直做什么。有 free 这一栏的服务器才认 PURSUIT。没停着是空的。只加了可选字段，PROTOCOL_VERSION 不动
    pursuit: { qing: pursuitView(life, CONTENT, "qing"), mei: pursuitView(life, CONTENT, "mei") },
    free: roomFreeView(s),
    // 等谁、还有几秒影子替他定；still：日子停着（走了的那个人在看，活着的那个人不在）。只加了可选字段，PROTOCOL_VERSION 不动
    hold: holdView(s),
    still: !life.free && !s.record.life!.tell && !roomRuns(s, life) && !roomPens(s).length && !sideStill(s), // 有人对着纸写字、两个人在楼顶看天也停着，那不是「等 TA 回来」（谁在写走 SEALED 的 pen）
  });
}
