// 权威实时房间「lifeline」：Nakama 的七个房间回调、收消息（roomHandle）、每一跳（lifelineLoop）、存档和出错回滚。
// 碰 Nakama 的壳文件之一。规则都在别的文件里（world.ts、sim.ts……），这里只管收、调、发、存。
// 每个回调第一句 state = roomPlain(state)（arch.test.mjs 守着）。

/**
 * 房间存档。一条人生线同一时间只有一个房间在写：带着上次写入的版本号做条件写入。
 * 写不进去说明存档被别人动过。还是我的房间（比如在 Nakama 控制台里手动改过）就以房间里的为准重写；
 * 已经是别的房间的了，就把自己标成 superseded，不再写，免得把对方的进度盖回去。
 */
function save(nk: nkruntime.Nakama, logger: nkruntime.Logger, s: LifelineMatch, tick: number): boolean {
  s.lastSaveTick = tick;
  if (s.superseded) return false;
  if (s.presences.qing || s.presences.mei) s.record.idle = Date.now(); // 走开了多久从这儿数（free_away.ts）
  try {
    s.version = saveLifeline(nk, s.record, s.version);
    return true;
  } catch (e) {
    try {
      var cur = loadLifelineVersioned(nk, s.lifelineId, true);
      if (cur && cur.rec.matchId === s.matchId) {
        s.version = saveLifeline(nk, s.record, cur.version);
        return true;
      }
      s.superseded = true;
      logger.warn("lifeline %s: room %s superseded by %s, stop saving", s.lifelineId, String(s.matchId), String(cur ? cur.rec.matchId : null));
    } catch (e2) {
      // 存储暂时不可用：这次没存上，下个存档点再试
      logger.error("lifeline %s: save failed: %s / %s", s.lifelineId, String(e), String(e2));
    }
    return false;
  }
}

/** 这条人生线上哪些座位由电脑陪着：一个人过的对门；调试服务器上的自动驾驶连真人那个座位也算（只走路做事） */
function roomPals(ctx: nkruntime.Context, rec: LifelineRecord): { [R in Role]?: PalState } | undefined {
  var pals: { [R in Role]?: PalState } = {};
  var any = false;
  if (rec.solo) { pals[rec.solo] = palNew(rec.solo, TICK_RATE); any = true; }
  if (rec.solo && rec.pilot && debugOn(ctx)) { var h = lifeOther(rec.solo); pals[h] = palNew(h, TICK_RATE, true); any = true; }
  return any ? pals : undefined;
}

var matchInit: nkruntime.MatchInitFunction<LifelineMatch> = function (ctx, logger, nk, params) {
  var got = loadLifelineVersioned(nk, params.lifelineId);
  if (!got || !got.rec.life) throw new Error("lifeline not ready: " + params.lifelineId);
  var rec = got.rec;
  if (rec.matchId && rec.matchId !== ctx.matchId && roomUsable(nk, rec)) throw new Error(DUP_MATCH + rec.matchId);
  // 存档可能是旧结构、旧剧情下存的：先升级结构，再摘掉新内容里已经不存在的引用（见 save.ts）
  var fixed = lifeUpgrade(rec.life);
  // 修复本身出了毛病（比如没想到的坏数据）不能把这条线永远锁住：记下来，照常开房间
  try {
    fixed = fixed.concat(lifeRepair(rec.life!, CONTENT));
  } catch (e) {
    logger.error("lifeline %s repair failed, opening as is: %s", rec.id, String(e && (e as any).stack ? (e as any).stack : e));
  }
  if (fixed.length > 0) logger.info("lifeline %s save brought up to date: %s", rec.id, fixed.join("; "));
  // 一条人生线同一时间只能有一个房间：带版本号写入，和另一个同时拉起的房间比快
  rec.matchId = ctx.matchId || null;
  rec.matchClaimedAt = Date.now();
  var version = saveLifeline(nk, rec, got.version);
  logger.info("lifeline %s room %s opened: phase=%s turn=%d content=%s", rec.id, String(ctx.matchId), rec.life!.phase, rec.life!.turn, CONTENT.version);
  return {
    state: {
      lifelineId: rec.id, matchId: ctx.matchId || null, record: rec, version: version, superseded: false,
      presences: {}, lastMoveTick: {}, moveSeq: {}, hold: null, seen: null, lastSaveTick: 0, emptyTicks: 0, tick: 0, leftAt: {}, protocols: {},
      pals: roomPals(ctx, rec), speed: debugOn(ctx) ? Math.max(1, Math.min(20, Number(ctx.env["TONGSUI_SPEED"]) || 1)) : 1,
    },
    tickRate: TICK_RATE,
    label: JSON.stringify({ lifeline: rec.id }),
  };
};

var matchJoinAttempt: nkruntime.MatchJoinAttemptFunction<LifelineMatch> = function (ctx, logger, nk, dispatcher, tick, state, presence, metadata) {
  state = roomPlain(state);
  var role = roleOf(state.record, presence.userId);
  if (!role) return { state: state, accept: false, rejectMessage: "not a member" };
  // 进房时报上安装包的协议版本（3 起才报）。报了又比能进来的最旧版本还旧的挡在门外（lifeline_open 已经拦过一道，这里防绕过去的）；
  // 没报的按能进来的最旧版本算
  var told = Math.floor(Number(metadata && metadata.protocol)) || 0;
  if (told > 0 && told < MIN_CLIENT_PROTOCOL) return { state: state, accept: false, rejectMessage: "请装最新版" };
  state.protocols[role] = Math.max(MIN_CLIENT_PROTOCOL, told);
  return { state: state, accept: true };
};

/** 这个人走了：记下日子走到哪儿、长卷写到哪儿。一个人过的线不记：你一走日子就停着 */
function roomLeft(state: LifelineMatch, role: Role): void {
  var life = state.record.life;
  if (!life || state.record.solo || life.phase !== "life") return;
  var left = state.record.left || (state.record.left = {});
  // 放榜的结果还压着（tell.ts）：那一条他还没听全，回来要是已经说破了，得让他看见
  left[role] = { life: life.life || 1, turn: life.turn, log: life.tell ? life.tell.at : life.log.length, at: Date.now() };
}

/** 这个人回来了：他走了以后过了几天、长卷从第几条起是他没看见的。什么都没过就是 null */
function roomAway(state: LifelineMatch, role: Role): { turn: number; days: number; log: number } | null {
  var life = state.record.life;
  var mark = state.record.left && state.record.left[role];
  if (!life || !mark || life.phase !== "life" || mark.life !== (life.life || 1)) return null;
  if (life.tell && mark.log >= life.tell.at) return null; // 还压着：接着说就是了
  if (life.turn <= mark.turn && life.log.length <= mark.log) return null;
  return { turn: mark.turn, days: life.turn - mark.turn, log: mark.log };
}

var matchJoin: nkruntime.MatchJoinFunction<LifelineMatch> = function (ctx, logger, nk, dispatcher, tick, state, presences) {
  state = roomPlain(state);
  state.tick = tick;
  worldDelta.forget(); // 进门的人手里没有上一份 WORLD：下一回发整份
  if (!state.presences.qing && !state.presences.mei) awayBack(state, Date.now());
  for (var i = 0; i < presences.length; i++) {
    var role = roleOf(state.record, presences[i].userId)!;
    // 同一个人换了连接（断线重连、切网络）：新连接顶掉旧的，旧连接的 leave 会被忽略
    state.presences[role] = presences[i];
    // 重连后客户端的 MOVE 序号从头开始
    delete state.moveSeq[role];
    delete state.lastMoveTick[role];
    delete state.leftAt[role];
    if (state.prankTold) delete state.prankTold[role]; // 换了连接的手里没有上一份
    if (state.pen) delete state.pen[role];
    sideLeave(dispatcher, state, role);
    if (state.walk) { state.walk.pair = null; delete state.walk.ready[role]; }
    if (state.talkReady) delete state.talkReady[role];
    if (state.autos) delete state.autos[role]; // 新进门的：照着过的从头来，那张没关的卡也不算数了
    // 影子正替他做事的话，停下来把身体还给他
    if (state.record.life) worldReclaim(state.record.life, role);
    // TA 不在房间里：发一条通知，TA 在大厅也能知道「对门上线了」
    var other = lifeOther(role);
    var otherId = state.record.members[other];
    if (otherId && !palIsUser(otherId) && !state.presences[other]) {
      try {
        nk.notificationsSend([
          { userId: otherId, subject: "partner_online", content: { lifelineId: state.lifelineId, name: state.record.names[role] }, code: NOTIFY_PARTNER_ONLINE, persistent: false },
        ]);
      } catch (e) {
        logger.warn("notify partner failed: %s", String(e));
      }
    }
  }
  for (var j = 0; j < presences.length; j++) {
    var jr = roleOf(state.record, presences[j].userId)!;
    var snap: any = snapshot(state, jr);
    var away = roomAway(state, jr);
    if (away) snap.away = away; // 只在进门这一份里带：你不在的时候过了什么
    send(dispatcher, OP.SNAPSHOT, snap, [presences[j]]);
    var did = awayTell(state, jr);
    if (did) send(dispatcher, OP.PURSUIT, { away: did }, [presences[j]]);
    if (state.record.left) delete state.record.left[jr];
  }
  state.emptyTicks = 0;
  send(dispatcher, OP.PRESENCE, { online: online(state), protocols: protocols(state) });
  return { state: state };
};

var matchLeave: nkruntime.MatchLeaveFunction<LifelineMatch> = function (ctx, logger, nk, dispatcher, tick, state, presences) {
  state = roomPlain(state);
  state.record.idle = Date.now();
  for (var i = 0; i < presences.length; i++) {
    var role = roleOf(state.record, presences[i].userId);
    if (role && state.presences[role] && state.presences[role]!.sessionId === presences[i].sessionId) {
      delete state.presences[role];
      sideLeave(dispatcher, state, role);
      state.leftAt[role] = tick;
      roomLeft(state, role);
    }
  }
  send(dispatcher, OP.PRESENCE, { online: online(state), protocols: protocols(state) });
  save(nk, logger, state, tick);
  return { state: state };
};

function sendError(dispatcher: nkruntime.MatchDispatcher, to: nkruntime.Presence | null, msg: string) {
  if (!to) return; // 电脑陪着的座位：不用回话
  send(dispatcher, OP.ERROR, { message: msg }, [to]);
}

/** 日志发给两边。有瞒着 TA 的事（secret.ts）、有结果还没亲口说的（tell.ts）就各发各的：被瞒的那一边只收到一句「有件事没跟你说」 */
function broadcastLog(dispatcher: nkruntime.MatchDispatcher, state: LifelineMatch, entries: LogEntry[]) {
  if (entries.length === 0) return;
  var life = state.record.life!;
  if (!life.tell && !secretAny(life, CONTENT, entries)) { send(dispatcher, OP.LOG, { entries: entries }); return; }
  ROLES.forEach(function (r) {
    var p = state.presences[r];
    if (p) send(dispatcher, OP.LOG, { entries: entries.map(function (e) { return tellMask(life, r, secretMask(life, CONTENT, r, e)); }) }, [p]);
  });
}

/**
 * 规则代码抛错了。这一跳可能只改了一半，内存里的状态不可信，不能存：
 * 丢掉它，回到上一次存档（最多丢 30 秒），关房。客户端会自动重连，从存档重新拉起房间接着玩。
 * 存档上只记一笔出错的次数和原因、清掉 matchId（让重连立刻能拉起新房间），不碰 life。
 */
function faultClose(nk: nkruntime.Nakama, logger: nkruntime.Logger, dispatcher: nkruntime.MatchDispatcher, state: LifelineMatch, tick: number, e: any): null {
  var msg = String(e && e.message ? e.message : e);
  var life = state.record.life;
  logger.error(
    "lifeline %s room fault at tick %d (phase=%s turn=%d minute=%s event=%s): %s\n%s",
    state.lifelineId, tick, life ? life.phase : "?", life ? life.turn : -1,
    String(life && life.world ? Math.floor(life.world.minute) : null),
    String(life && life.world && life.world.event ? life.world.event.eventId : null),
    msg, String((e && e.stack) || ""),
  );
  try {
    send(dispatcher, OP.ERROR, { message: "服务器这边出了点岔子，正在回到刚才的存档……", fault: true });
  } catch (e1) {
    // 通知发不出去也要把下面的善后做完
  }
  try {
    var cur = loadLifelineVersioned(nk, state.lifelineId, true);
    if (cur && cur.rec.matchId === state.matchId) {
      cur.rec.matchId = null;
      cur.rec.matchClaimedAt = 0;
      cur.rec.faults = (cur.rec.faults || 0) + 1;
      cur.rec.lastFault = msg.substring(0, 300);
      saveLifeline(nk, cur.rec, cur.version);
    }
  } catch (e2) {
    logger.error("lifeline %s: could not record fault: %s", state.lifelineId, String(e2));
  }
  return null;
}

var matchLoop: nkruntime.MatchLoopFunction<LifelineMatch> = function (ctx, logger, nk, dispatcher, tick, state, messages) {
  state = roomPlain(state); // 见 hostPlain：宿主对象进门先换成普通对象
  try {
    return lifelineLoop(ctx, logger, nk, dispatcher, tick, state, messages);
  } catch (e) {
    return faultClose(nk, logger, dispatcher, state, tick, e);
  }
};

// 街上打招呼。跟走路、做事用两只钟：只认房间的 tick，不碰游戏里的分钟、随机数、感情和长卷。
interface LifelineMatch {
  lastEmoteTick?: { [R in Role]?: number };
  emoteReply?: { at: number; kind: string; turn: number; sessionId: string };
  /** 正看着对方那张卡的（插一手，aside.ts）：看的是哪件事 */
  looks?: { [R in Role]?: string };
}

var EMOTE_KINDS = ["wave", "joy", "shy", "five", "sad", "beckon"];

/** 只取服务器这一刻的人和位置，自己也收到同一份回执。换了连接也按原座位限速。 */
function emoteShow(d: nkruntime.MatchDispatcher, s: LifelineMatch, role: Role, kind: string): boolean {
  var life = s.record.life!;
  if (life.phase !== "life" || !life.world || !life.persons || !life.persons.qing.alive || !life.persons.mei.alive) return false;
  var a = life.world.actors[role];
  if (!a || a.asleep) return false;
  var scene = worldSceneAt(CONTENT, a.y);
  if (!scene) return false;

  var last = s.lastEmoteTick || (s.lastEmoteTick = {});
  var prev = last[role];
  if (prev !== undefined && s.tick - prev < 2 * TICK_RATE) return false;
  last[role] = s.tick;
  sendSince(d, s, EMOTE_SINCE_PROTOCOL, OP.EMOTE, { role: role, kind: kind, map: scene.id, x: a.x, tick: s.tick });
  return true;
}

function emoteSend(d: nkruntime.MatchDispatcher, s: LifelineMatch, role: Role, kind: unknown, sender: nkruntime.Presence | null): void {
  if (typeof kind !== "string" || EMOTE_KINDS.indexOf(kind) < 0) {
    sendError(d, sender, "这个手势没看懂");
    return;
  }
  if (!sender || (s.protocols[role] || 0) < EMOTE_SINCE_PROTOCOL || !emoteShow(d, s, role, kind)) return;

  // 一个人过（网页和联机共用）：叫一声、招手、击掌都搭理，别的偶尔应一声。等八拍，免得两只手同时举起来。
  if (s.record.solo === lifeOther(role) && (kind === "wave" || kind === "beckon" || kind === "five" || s.tick % 3 === 0)) {
    var answer = kind === "five" || kind === "joy" ? kind : "wave";
    s.emoteReply = { at: s.tick + 8, kind: answer, turn: s.record.life!.turn, sessionId: sender.sessionId };
  }
}

function emoteAnswer(d: nkruntime.MatchDispatcher, s: LifelineMatch): void {
  var pending = s.emoteReply;
  if (!pending || s.tick < pending.at) return;
  delete s.emoteReply;
  var pal = s.record.solo;
  if (!pal || s.record.life!.turn !== pending.turn) return;
  var human = s.presences[lifeOther(pal)];
  if (human && human.sessionId === pending.sessionId) emoteShow(d, s, pal, pending.kind);
}

// ---------- 合影（photo.ts，docs/UI.md「拍照模式」） ----------

/** 记在房间上，不进存档：重进房间就当没叫过 */
interface LifelineMatch { photo?: PhotoAsk | null; photoShot?: number }

function photoRoom(d: nkruntime.MatchDispatcher, s: LifelineMatch, role: Role, body: any, sender: nkruntime.Presence | null): void {
  var life = s.record.life!, other = lifeOther(role);
  if (body.ask !== undefined) {
    if (s.record.solo !== other && !s.presences[other]) { sendError(d, sender, "TA 这会儿不在"); return; }
    var got = photoCall(s.photo || null, life, CONTENT, role, body.ask, s.tick);
    s.photo = got.ph;
    if (got.error) sendError(d, sender, got.error);
  } else if (typeof body.yes === "boolean") {
    s.photo = photoAnswer(s.photo || null, role, body.yes, s.tick);
  } else if (body.film !== undefined) {
    var ph = s.photo;
    if (!ph || ph.st !== "yes" || ph.by !== role) return; // 正好散了：他自己那张已经洗好了，不用报错
    if (s.photoShot !== undefined && s.tick - s.photoShot < TICK_RATE) return;
    var film = photoFilm(body.film, ph);
    if (!film) { sendError(d, sender, "底片坏了，对门没洗出来"); return; }
    s.photoShot = s.tick;
    s.photo = { by: ph.by, pose: ph.pose, map: ph.map, st: "yes", at: s.tick, turn: ph.turn };
    var to = s.presences[other];
    if (to) send(d, OP.PHOTO, { by: role, film: film }, [to]);
  }
}

/** 站好了等着按快门：这一会儿两个人都别自己走开 */
function photoStill(s: LifelineMatch): boolean {
  return !!s.photo && s.photo.st !== "no";
}

function photoTick(s: LifelineMatch): void {
  var ph = s.photo;
  if (!ph) return;
  var here = online(s), life = s.record.life!;
  if (!here.qing || !here.mei) { s.photo = null; return; }
  ph = photoKeep(ph, life, CONTENT, s.tick, TICK_RATE);
  var pal = s.record.solo;
  if (ph && pal && ph.st === "ask" && ph.by !== pal && s.tick - ph.at >= PHOTO_PAL * TICK_RATE) {
    ph = photoAnswer(ph, pal, true, s.tick);
    if (s.pals && s.pals[pal]) palSay(s.pals[pal]!, life, CONTENT, "photo_yes", null);
  }
  s.photo = ph;
}

// ---------- 照着心思过（focus.ts，docs/FOCUS.md） ----------

/**
 * 真人座位上的那双手。pal 是走路做事的那一份（pal.ts，hands + auto）；
 * mine：到哪一段为止归人自己来（日子 × 5 + 第几段）；hold：人正看着一张卡、正在拍照，先站着。都不进存档：重进房间照着过
 */
interface RoomAuto { pal: PalState; mine: number; hold: boolean; legs: number }
interface LifelineMatch { autos?: { [R in Role]?: RoomAuto } }

function roomSlotNo(life: LifeState): number {
  return life.turn * SLOTS.length + (life.world ? life.world.slot : 0);
}

function roomAutoOf(state: LifelineMatch, role: Role): RoomAuto {
  var all = state.autos || (state.autos = {});
  var a = all[role];
  if (!a) { a = { pal: palNew(role, TICK_RATE, true), mine: -1, hold: false, legs: 0 }; a.pal.auto = true; a.pal.wait = 0; all[role] = a; }
  return a;
}

/** 走着玩的城里不递卡，到了该重新定的岁数，没定之前先照老心思过：不然日子在街上悄悄停住，没人知道为什么。上头「定个心思」照样亮着 */
function roomSameOld(life: LifeState, role: Role): boolean {
  var a = life.world!.actors[role], id = life.persons![role].focus!.id;
  return !!a && !!a.c && !worldMilestoneDue(life) && focusCan(life, CONTENT, role).some(function (f) { return f.id === id; });
}

/** 这会儿这个人的日子是不是自己在过：定了心思、开着、人在房间里、这一段没被要回去、也不到重新定的时候 */
function roomAutoOn(state: LifelineMatch, role: Role): boolean {
  var life = state.record.life!;
  if (life.free) return false; // 岁数停着：那一套也停着（free.ts 自己替他挑）
  if (!state.presences[role] || life.phase !== "life" || !life.world || !life.persons || state.record.solo === role || state.record.pilot) return false;
  var p = life.persons[role];
  if (!p.alive || !p.focus || !p.focus.on) return false;
  if (focusDue(life, CONTENT, role) && !roomSameOld(life, role)) return false;
  return roomSlotNo(life) > (state.autos && state.autos[role] ? state.autos[role]!.mine : -1);
}

/** 这一段归人自己来：定下来还没开始过的撤回来。已经在过了的，从下一段起 */
function roomMine(state: LifelineMatch, role: Role): void {
  var life = state.record.life!, a = roomAutoOf(state, role);
  a.mine = roomSlotNo(life) + (life.world!.playing ? 1 : 0);
  a.pal.plan = null;
  if (!life.world!.playing && !life.world!.event && worldReady(life, role)) worldCancel(life, CONTENT, role);
}

/** 岔口：照着过的人正停下来问「TA 在……，过去吗」。没在问是 null */
function roomAsk(state: LifelineMatch, role: Role): { n: number; act: string; left: number } | null {
  var a = state.autos && state.autos[role], q = a && a.pal.ask;
  return q && q.left > 0 && !q.yes && roomAutoOn(state, role) ? { n: q.n, act: q.label, left: q.left } : null;
}

function roomFocus(dispatcher: nkruntime.MatchDispatcher, state: LifelineMatch, role: Role, body: any, sender: nkruntime.Presence | null): void {
  var life = state.record.life!;
  if (life.phase !== "life" || !life.world) { sendError(dispatcher, sender, "这会儿没有心思可定"); return; }
  if (typeof body.id === "string") {
    var got = focusPick(life, CONTENT, role, body.id);
    if (got.error) { sendError(dispatcher, sender, got.error); return; }
    if (state.record.solo !== role) roomAutoOf(state, role).mine = -1;
    if (got.entry) broadcastLog(dispatcher, state, [got.entry]);
  } else if (typeof body.on === "boolean") {
    var err = focusSwitch(life, role, body.on);
    if (err) sendError(dispatcher, sender, err);
    else if (body.on) roomAutoOf(state, role).mine = -1;
    else roomMine(state, role);
  } else if (typeof body.mine === "boolean") {
    if (!body.mine) roomAutoOf(state, role).mine = -1;
    else if (roomAutoOn(state, role)) roomMine(state, role);
  } else if (body.join === true) {
    var j = roomAutoOf(state, role).pal;
    if (j.ask && j.ask.left > 0) j.ask = { n: j.ask.n, turn: j.ask.turn, times: j.ask.times, label: j.ask.label, left: j.ask.left, yes: true };
  } else if (typeof body.hold === "boolean") {
    roomAutoOf(state, role).hold = body.hold;
  }
}

/** 照着过的人走这么久（秒）还没走到门口，就剪掉；剪到地方，离要去的点位还有这么远（像素，走三秒）。一个人赶路的短一截，两个人牵着的长一截 */
var AUTO_LEG = 1;
var AUTO_LEG_TWO = 5;
var AUTO_ENTER_ONE = 300;
/** 照着过的一段少长这么多：人自己过得去，可自己上手的那一段总要更值（不然谁还插手） */
var AUTO_KEEN = 0.9;
var AUTO_ENTER = 1000;

/**
 * 省略（电影里的剪接）：照着过的人出了门，中间路过的几张图不一张一张走给人看，直接到要去的那一张。
 * 规矩一条不省：每个出口照样过 worldExit（锁着的过不去、坐车过桥照样花这一段的时间）。想看路上的，自己走
 */
function roomCut(state: LifelineMatch, role: Role, pal: PalState, enter: number): void {
  var plan = pal.plan, to = plan && (plan.spot ? plan.spot.at : plan.walkTo);
  if (to) walkTravel(state, role, to, enter);
}

/** 今天剪着过（skim.ts）：日子得是两边都在自己过。有一个人想自己走、在城里自己逛着，就照常的快慢 */
function roomSkims(state: LifelineMatch, life: LifeState): boolean {
  if (!skimDay(life, CONTENT)) return false;
  if (backOn(life, "qing") || backOn(life, "mei")) return false; // 有人背着一张纸：这一天慢慢过，好让人看
  if (roomStroll(state, life) < 1) return false;
  for (var i = 0; i < ROLES.length; i++) if (state.record.solo !== ROLES[i] && !roomAutoOn(state, ROLES[i])) return false;
  return true;
}

/** 一个人过、在城里：你这一段已经定了，电脑陪着的那个在旧图上怎么走谁也看不见，直接切到跟前，别让你干等 */
function roomUnseen(state: LifelineMatch, life: LifeState): boolean {
  var pal = state.record.solo;
  if (!pal || !life.world || !life.persons || !townOn(life, CONTENT)) return false;
  var you = lifeOther(pal);
  return life.persons[you].alive && worldReady(life, you) && !roomAutoOn(state, you);
}

/** 钟在街上已经走过去的那几段，自己拿主意的人不用再定一回。照着心思过的照旧一段段过 */
function roomLate(state: LifelineMatch, life: LifeState): void {
  if (life.phase !== "life" || !life.persons || !townLate(life) || life.world!.playing || life.world!.event) return;
  for (var i = 0; i < ROLES.length; i++) {
    var r = ROLES[i];
    if (state.presences[r] && life.persons[r].alive && !roomAutoOn(state, r) && !worldReady(life, r)) worldPass(life, CONTENT, r);
  }
}

/** 替座位想事的那一份快慢：剪着过的日子掂量得快，眼前摆着事的时候照常 */
function roomPalSpeed(state: LifelineMatch, life: LifeState): number {
  var base = roomSpeed(state, life);
  return !life.world!.event && (roomSkims(state, life) || roomUnseen(state, life)) ? Math.max(base, SKIM_SPEED) : base;
}

/** 剪着过的日子，要动身就直接切到跟前。锁着过不去、去找人说话、牵着手的，照常走。剪掉了返回 true */
function roomSkip(state: LifelineMatch, life: LifeState, role: Role, pal: PalState, op: number): boolean {
  if ((op !== OP.MOVE && op !== OP.EXIT) || !pal.plan || pal.plan.find || (state.walk && state.walk.pair) || !(roomSkims(state, life) || roomUnseen(state, life))) return false;
  var a = life.world!.actors[role]!, x = a.x, y = a.y;
  roomCut(state, role, pal, SKIM_ENTER);
  return a.x !== x || a.y !== y;
}

/** 告诉替人走路的那个（或者电脑）：对门人在不在；TA 是不是正来叫我去做一件事（照着过的去找人 seek，电脑来约 invite） */
function roomMate(state: LifelineMatch, role: Role): PalMate {
  var you = lifeOther(role), auto = roomAutoOn(state, you);
  var them = auto ? roomAutoOf(state, you).pal : state.pals ? state.pals[you] : null;
  var plan = them && them.plan;
  var call = plan && plan.act && (auto ? plan.why === "seek" : plan.why === "invite") ? plan.act.id : null;
  var pe = state.record.life!.world ? state.record.life!.world!.event : null;
  return { here: !!state.presences[you] || state.record.solo === you, call: call, look: !!pe && !!state.looks && state.looks[you] === pe.eventId, hand: !!state.walk && !!state.walk.pair };
}

/** 照着过的两个人里，这会儿正有一个去找另一个：n 换了才是新的一回，by 是谁去的，act 是叫 TA 做什么 */
function roomSeek(state: LifelineMatch): { n: number; by: Role; act: string } | null {
  var life = state.record.life!;
  for (var i = 0; i < ROLES.length; i++) {
    var a = state.autos && state.autos[ROLES[i]], plan = a && a.pal.plan;
    if (plan && plan.why === "seek" && plan.act && roomAutoOn(state, ROLES[i])) return { n: roomSlotNo(life) * 2 + i, by: ROLES[i], act: (plan.act as Action).label };
  }
  return null;
}

/** 照着过的座位这一跳走一步。走的是和真人一样的规矩；走路不经过 MOVE 的序号（那是客户端自己的账） */
function roomAuto(nk: nkruntime.Nakama, logger: nkruntime.Logger, dispatcher: nkruntime.MatchDispatcher, state: LifelineMatch, role: Role): void {
  var life = state.record.life!;
  if (!roomAutoOn(state, role)) return;
  var a = roomAutoOf(state, role), w = life.world!;
  if (a.hold || w.event || life.tell || photoStill(state) || walkHeld(state, role)) return;
  // 两个人定的是同一样，对门又真的坐在那儿（照着过的、或者电脑）：等 TA 先挑，好凑成搭伴
  a.pal.pact = focusPact(life) && (roomAutoOn(state, lifeOther(role)) || state.record.solo === lifeOther(role));
  a.pal.mate = roomMate(state, role);
  var ops: PalOp[] = [];
  try {
    ops = palThink(a.pal, life, CONTENT, TICK_RATE, roomPalSpeed(state, life));
  } catch (e) {
    logger.warn("lifeline %s: auto %s: %s", state.lifelineId, role, String(e));
    a.pal.plan = null;
  }
  for (var i = 0; i < ops.length; i++) {
    if (roomSkip(state, life, role, a.pal, ops[i].op)) a.legs = 0;
    else if (ops[i].op === OP.EXIT) {
      if (!worldExit(life, CONTENT, role, ops[i].body.exit)) roomCut(state, role, a.pal, state.walk && state.walk.pair ? AUTO_ENTER : AUTO_ENTER_ONE);
      a.legs = 0;
    } else if (ops[i].op === OP.MOVE) {
      var with2 = !!(state.walk && state.walk.pair), me0 = life.world!.actors[role]!, mx = ops[i].body.x;
      if (with2 && lifeAgeAt(life.turn) >= WALK_OLD_AGE) mx = me0.x + Math.max(-WALK_OLD_SPEED / TICK_RATE, Math.min(WALK_OLD_SPEED / TICK_RATE, mx - me0.x)); // 老了搀着，慢下来
      worldMove(life, CONTENT, role, mx, ops[i].body.y, 1 / TICK_RATE);
      if (++a.legs % ((with2 ? AUTO_LEG_TWO : AUTO_LEG) * TICK_RATE)) continue;
      // 门口还远着：剪过去。两个人牵着的，在这张图里一路走给人看；一个人赶路没什么可看，走出几步就到跟前
      var plan = a.pal.plan, to = plan && (plan.spot ? plan.spot.at : plan.walkTo);
      if (to && (!with2 || to[1] !== me0.y)) roomCut(state, role, a.pal, with2 ? AUTO_ENTER : AUTO_ENTER_ONE);
    }
    else roomHandle(nk, logger, dispatcher, state, role, ops[i].op, ops[i].body, null);
    if (ops[i].op !== OP.MOVE) a.legs = 0;
    var me = life.world && life.world.actors[role];
    if (ops[i].op === OP.ACT && me && me.action && me.eff !== undefined && me.action !== "duty") me.eff = me.eff * AUTO_KEEN;
  }
}

/** 真人发来的走路做事：正照着过的时候，走路那一条不认（多半是交手前路上的旧包），别的就是他自己上手了，这一段归他 */
function roomTookOver(state: LifelineMatch, role: Role, op: number, body: any): boolean {
  if (op !== OP.MOVE && op !== OP.ACT && op !== OP.EXIT && op !== OP.PASS && op !== OP.CANCEL) return true;
  if (!roomAutoOn(state, role)) return true;
  if (op === OP.MOVE) { if (body.c !== undefined) cityHear(state, role, body); return false; } // 走着玩的：日子自己过，脚还归人，站在哪儿照样记
  roomMine(state, role);
  return op !== OP.CANCEL; // 撤回已经撤过了
}

/** 双人戏里的一下（duo.ts）：马上转给说过「我看着呢」的那几个 */
function roomDuo(d: nkruntime.MatchDispatcher, s: LifelineMatch, msgs: DuoMsg[]): void {
  for (var i = 0; i < msgs.length; i++) {
    var to: nkruntime.Presence[] = [];
    for (var j = 0; j < msgs[i].to.length; j++) { var p = s.presences[msgs[i].to[j]]; if (p) to.push(p); }
    if (to.length) send(d, OP.DUO, msgs[i].body, to);
  }
}

/** 插一手（aside.ts）：当场告诉两边 */
function roomAside(d: nkruntime.MatchDispatcher, s: LifelineMatch, role: Role, body: any, sender: nkruntime.Presence | null): void {
  var life = s.record.life!, pe = life.world && life.world.event;
  if (asideWho(life, CONTENT, pe) !== role) return; // 事情刚好结了：路上的那一下当没发生
  var out: any = { event: pe!.eventId, by: role };
  if (typeof body.look === "boolean") {
    var looks = s.looks || (s.looks = {});
    if (body.look) looks[role] = pe!.eventId; else delete looks[role];
    out.kind = "look"; out.on = body.look;
  } else {
    var grab = body.grab !== undefined, err = asidePoint(life, CONTENT, role, grab ? body.grab : body.say, grab);
    if (err) { sendError(d, sender, err); return; }
    out.kind = grab ? "grab" : "say"; out.id = pe!.aside!.id;
  }
  var to: nkruntime.Presence[] = [];
  for (var i = 0; i < ROLES.length; i++) { var p = s.presences[ROLES[i]]; if (p) to.push(p); }
  if (to.length) send(d, OP.ASIDE, out, to);
}

/**
 * 一条房间消息（客户端发来的，或者电脑陪着的座位想做的）：按消息号交给规则。
 * sender 是真人的连接；电脑的座位是 null（出错不用回话，TA 下一跳自己换主意）
 */
function roomHandle(nk: nkruntime.Nakama, logger: nkruntime.Logger, dispatcher: nkruntime.MatchDispatcher, state: LifelineMatch, role: Role, op: number, body: any, sender: nkruntime.Presence | null): void {
  var life = state.record.life!;
  var tick = state.tick;

  if (op === OP.PURSUIT) { roomFreeHear(nk, logger, dispatcher, state, role, body, sender); return; }
  if (life.free && FREE_SHUT.indexOf(op) >= 0) { sendError(dispatcher, sender, "日子停在这儿呢，接着过了再说"); return; }
  if (op === OP.MOVE) cityHear(state, role, body);
  if (op === OP.MOVE && life.free && life.free.who[role]) return; // 正一直做着：走路那一下不认，要走先停手
  if (op === OP.WALK && life.free && (body.hold === true || (body.go !== undefined && life.free.who[role]))) { sendError(dispatcher, sender, "手上正做着呢"); return; }
  if (life.world) breathPage(life.world, op, body);
  if (op === OP.ROLL) {
    if (body.reroll) {
      var err = lifeReroll(life, CONTENT, role);
      if (err) sendError(dispatcher, sender, err);
      send(dispatcher, OP.ROLL_STATE, { rolls: rollsView(life) });
    } else if (body.heirloom !== undefined) {
      var perr = legacyPick(life, role, body.heirloom === null ? null : String(body.heirloom));
      if (perr) sendError(dispatcher, sender, perr);
      send(dispatcher, OP.ROLL_STATE, { rolls: rollsView(life) });
    } else if (body.confirm) {
      var started = lifeConfirm(life, CONTENT, role, state.record.names);
      send(dispatcher, OP.ROLL_STATE, { rolls: rollsView(life) });
      if (started) {
        save(nk, logger, state, tick);
        for (var rr in state.presences) send(dispatcher, OP.SNAPSHOT, snapshot(state, rr as Role), [state.presences[rr as Role]!]);
      }
    }
  } else if (op === OP.MOVE) {
    if (walkHeld(state, role)) return; // 被牵着走：路上的旧包
    var seq = Number(body.seq) || 0;
    var lastSeq = state.moveSeq[role] || 0;
    if (seq > 0 && seq <= lastSeq) return; // 乱序或重复的旧包
    var last = state.lastMoveTick[role];
    var dt = last === undefined ? 0.2 : Math.min((tick - last) / TICK_RATE, MOVE_MAX_DT);
    state.lastMoveTick[role] = tick;
    if (seq > 0) state.moveSeq[role] = seq;
    worldMove(life, CONTENT, role, Number(body.x), Number(body.y), dt);
  } else if (life.tell && (op === OP.ACT || op === OP.EXIT || op === OP.PASS || op === OP.CANCEL)) {
    sendError(dispatcher, sender, "先把那张纸的事说完");
  } else if (op === OP.ACT) {
    // once：做一回当场结算（协议 7）；旧包不带，整段做到点。action：点位菜单上点的那一件（协议 8）；不带就是菜单头一件
    var res = worldAct(life, CONTENT, role, String(body.spot), body.once === true, typeof body.action === "string" && body.action ? body.action : undefined);
    if (res.error) sendError(dispatcher, sender, res.error);
    if (res.together) broadcastLog(dispatcher, state, [res.together]);
    if (res.logs && res.logs.length) broadcastLog(dispatcher, state, res.logs); // 攒钱买回来的东西（home.ts）
    if (!res.error) walkAct(nk, logger, dispatcher, state, role, body); // 牵着手的：另一个跟着做
  } else if (op === OP.CHOOSE) {
    var peek = tellBefore(state);
    var ch = worldChoose(life, CONTENT, role, String(body.optionId), false);
    if (ch.error) sendError(dispatcher, sender, ch.error);
    if (ch.entry) {
      tellCatch(state, [ch.entry], peek);
      broadcastLog(dispatcher, state, dramaEntries(life, CONTENT, [ch.entry]));
    }
  } else if (op === OP.PASS) {
    var pe1 = worldPass(life, CONTENT, role);
    if (!pe1 && cueCome(life, CONTENT, role, state.record.solo || null)) delete life.world!.ready[role]; // 今天还空着：先去碰一件（cue_day.ts）
    if (pe1) sendError(dispatcher, sender, pe1);
  } else if (op === OP.CANCEL) {
    var ce = worldCancel(life, CONTENT, role);
    if (ce) sendError(dispatcher, sender, ce);
  } else if (op === OP.EXIT) {
    var xe = worldExit(life, CONTENT, role, String(body.exit));
    if (xe) sendError(dispatcher, sender, xe);
    else {
      if (state.walk && state.walk.pair) state.walk.pair.lead = role; // 牵着手的：谁先迈出门，谁领着
      // 走之前路上发出去的 MOVE 还会陆续到：那是上一张图里的横坐标，不能拿来挪这边的人
      var xs = Number(body.seq) || 0;
      if (xs > (state.moveSeq[role] || 0)) state.moveSeq[role] = xs;
      // 一个人过：叫了车、抄了近路，电脑陪着的那个跟着一块儿去
      var ride = state.record.solo;
      if (ride && ride !== role && liftIs(String(body.exit)) && body.exit !== "lift") worldExit(life, CONTENT, ride, "lift");
    }
  } else if (op === OP.ECHO) {
    var echo = duetEcho(life, CONTENT, role, Number(body.turn), body.optionId);
    if (echo.error) sendError(dispatcher, sender, echo.error);
    if (echo.entry) broadcastLog(dispatcher, state, [echo.entry]);
  } else if (op === OP.EMOTE) {
    emoteSend(dispatcher, state, role, body.kind, sender);
  } else if (op === OP.GATE) {
    var mate = state.presences[lifeOther(role)];
    if (life.phase === "roll" && mate) send(dispatcher, OP.GATE, { role: role, on: body.on === true }, [mate]);
  } else if (op === OP.PROMISE) {
    if (life.phase !== "life") { sendError(dispatcher, sender, "这会儿没有钩可拉"); return; }
    var pr = promisePick(life, CONTENT, role, typeof body.id === "string" ? body.id : null);
    if (pr.error) sendError(dispatcher, sender, pr.error);
    if (pr.entry) broadcastLog(dispatcher, state, [pr.entry]);
  } else if (op === OP.WALK) {
    walkHandle(nk, logger, dispatcher, state, role, body, sender);
  } else if (op === OP.KNOCK) {
    knockHear(dispatcher, state, role, body, sender);
  } else if (op === OP.NATURE) {
    natureHear(dispatcher, state, role, body, sender);
  } else if (op === OP.NICK) {
    nickHear(nk, logger, dispatcher, state, role, body, sender);
  } else if (op === OP.BACK) {
    backHear(nk, logger, dispatcher, state, role, body, sender);
  } else if (op === OP.TELL) {
    tellHear(dispatcher, state, role, body, sender);
  } else if (op === OP.KEEP) {
    keepHear(nk, logger, dispatcher, state, role, body, sender);
  } else if (op === OP.FOCUS) {
    roomFocus(dispatcher, state, role, body, sender);
  } else if (op === OP.SIDE) {
    sideHear(dispatcher, state, role, body);
  } else if (op === OP.PHOTO) {
    photoRoom(dispatcher, state, role, body, sender);
  } else if (op === OP.HABIT) {
    var hp = habitPick(life, CONTENT, role, String(body.id));
    if (hp.error) sendError(dispatcher, sender, hp.error);
    if (hp.entry) broadcastLog(dispatcher, state, [hp.entry]);
  } else if (op === OP.SEALED) {
    if (body.hold !== undefined) {
      var pen = state.pen || (state.pen = {});
      if (body.hold !== true) delete pen[role];
      else if (pen[role] === undefined && sealedBusy(life, CONTENT, role)) pen[role] = tick;
    } else if (body.read) {
      var sr = sealedRead(life, CONTENT, role, body.k, body.n);
      if (sr.error) sendError(dispatcher, sender, sr.error);
      if (sr.entry) broadcastLog(dispatcher, state, [sr.entry]);
    } else {
      var sw = sealedWrite(life, CONTENT, role, body.k, body.text);
      if (sw) sendError(dispatcher, sender, sw);
      else save(nk, logger, state, tick); // 真人打的字，掉了就没有第二份：当场存
    }
  } else if (op === OP.TANDEM) {
    // 点的那一下按安装包报的时刻算（它估的房间钟，秒）：折成「多少秒以前」，报得离谱的按刚到算
    var ago = 0;
    if (body.tap && typeof body.t === "number" && isFinite(body.t)) {
      ago = tick / TICK_RATE - body.t;
      if (ago < -0.2 || ago > TANDEM_MAX_AGO) ago = 0;
    }
    var td = body.tap ? tandemTap(life, CONTENT, role, Math.max(0, ago)) : tandemGrip(life, CONTENT, role, body.grip);
    if (td.error) sendError(dispatcher, sender, td.error);
    for (var bi = 0; bi < td.beats.length; bi++) sendSince(dispatcher, state, TANDEM_SINCE_PROTOCOL, OP.TANDEM, td.beats[bi]);
    if (td.entry) {
      broadcastLog(dispatcher, state, dramaEntries(life, CONTENT, [td.entry]));
    }
  } else if (op === OP.TALK) {
    talkHear(dispatcher, state, role, body, sender);
  } else if (op === OP.ASIDE) {
    roomAside(dispatcher, state, role, body, sender);
  } else if (op === OP.DUO) {
    var du = duoInput(life, CONTENT, role, body, !sender);
    if (du.error) sendError(dispatcher, sender, du.error);
    roomDuo(dispatcher, state, du.msgs);
    if (du.entry) broadcastLog(dispatcher, state, dramaEntries(life, CONTENT, [du.entry]));
  } else if (op === OP.AGAIN) {
    if (life.phase !== "ended") { sendError(dispatcher, sender, "这一世还没走完"); return; }
    // 票记在存档里（重连、重启、回滚都不丢），变了就马上存一次；换世在下面，两票齐了就换。
    // 没变的（连着点）不写存储，回执照发：客户端拿它对齐自己的按钮
    var want = body.yes !== false;
    var had = !!(life.again && life.again[role]);
    legacyAgain(life, role, want);
    if (had !== want) save(nk, logger, state, tick);
    sendSince(dispatcher, state, LEGACY_SINCE_PROTOCOL, OP.AGAIN, { again: life.again });
  }
}

/**
 * 房间走多快。一个人过、你先走了：剩下的是电脑陪着的那个人一个人的日子，你只能看着，放快些（一天半分多钟）。
 * 两个真人联机不快：还在的那个人在好好过。
 */
var GONE_SPEED = 6;
function roomSpeed(state: LifelineMatch, life: LifeState): number {
  var base = state.speed || 1;
  var pal = state.record.solo;
  if (!pal || state.record.pilot || life.phase !== "life" || !life.persons) return base;
  return life.persons[pal].alive && !life.persons[lifeOther(pal)].alive ? Math.max(base, GONE_SPEED) : base;
}

/** 有人在街上自己逛着，日子放慢：不然二十来秒一天，看见哪儿有事，走到天都黑了 */
var STROLL_PACE = 0.4;
function roomStroll(state: LifelineMatch, life: LifeState): number {
  for (var i = 0; i < ROLES.length; i++) { var a = life.world && life.world.actors[ROLES[i]]; if (a && a.o && state.record.solo !== ROLES[i] && roomAutoOn(state, ROLES[i])) return STROLL_PACE; }
  return 1;
}

/** 你走了十年往后，TA 的日子不再一件件演：每一段都歇着，几秒翻过一天。最多能差二十八年，全演完要看四五分钟 */
var GONE_WATCH_YEARS = 10;
function roomHurry(state: LifelineMatch, life: LifeState, pal: Role): boolean {
  if (state.record.solo !== pal || state.record.pilot || life.phase !== "life" || !life.world || !life.persons || life.world.event) return false;
  var you = life.persons[lifeOther(pal)];
  return life.persons[pal].alive && !you.alive && lifeAgeAt(life.turn) - (you.diedAtAge || 0) >= GONE_WATCH_YEARS;
}

/** 对着一张纸最多停这么久（秒）：写完、合上就接着走；手机放桌上了也不能一直停着 */
var SEALED_HOLD = 120;
/** 正对着纸的人。不在场、过了时候的不算 */
function roomPens(state: LifelineMatch): Role[] {
  return ROLES.filter(function (r) { return !!state.presences[r] && !!state.pen && state.pen[r] !== undefined && state.tick - state.pen[r]! < SEALED_HOLD * TICK_RATE; });
}

/** 几张纸到哪一步了：变了就告诉两边。封着的字不在里头（sealedView） */
function sealedPush(d: nkruntime.MatchDispatcher, state: LifelineMatch): void {
  var life = state.record.life!;
  var list = life.sealed && life.sealed.length ? sealedView(life, CONTENT) : null;
  var now = list ? JSON.stringify({ list: list, pen: roomPens(state) }) : "";
  if (now === (state.sealedSent || "")) return;
  state.sealedSent = now;
  send(d, OP.SEALED, { list: list || [], pen: roomPens(state) });
}

/** 这一跳日子走不走（wait.ts 的 waitRuns；有人正对着纸写字、拆信，停着等他；两个人都在楼顶看天，也停着） */
function roomRuns(state: LifelineMatch, life: LifeState): boolean {
  if (life.free) return false; // 岁数停着（free.ts）
  if (roomPens(state).length || sideStill(state) || life.tell) return false; // 正等着人亲口说（tell.ts），也停着
  var here = online(state);
  var gone = 0;
  if ((here.qing || here.mei) && life.persons) {
    for (var i = 0; i < ROLES.length; i++) {
      var r = ROLES[i];
      if (here[r] || !life.persons[r].alive) continue;
      // 旧存档没记过他几时走的：从现在算起
      if (!state.record.left || !state.record.left[r]) roomLeft(state, r);
      var mark = state.record.left && state.record.left[r];
      if (mark) gone = Date.now() - mark.at;
    }
  }
  return waitRuns(life, here, gone);
}

/** 眼前这件事在等人：数着，到点了影子替他选（wait.ts 的 waitEvent） */
function roomHold(state: LifelineMatch, life: LifeState, dispatcher: nkruntime.MatchDispatcher, runs: boolean): void {
  var pe = life.world!.event;
  if (!pe) { state.hold = null; state.seen = null; return; }
  var here = online(state);
  var key = waitKey(life);
  var seen = state.seen && state.seen.key === key ? state.seen.roles : {};
  for (var i = 0; i < ROLES.length; i++) if (here[ROLES[i]]) seen[ROLES[i]] = true;
  state.seen = { key: key, roles: seen };
  // 日子停着就不数：两个人都切出去商量，回来还是这张卡
  var h = runs ? waitEvent(life, CONTENT, here, seen, roomUnhurried(state)) : null;
  if (!h) { state.hold = null; return; }
  if (!state.hold || state.hold.key !== h.key) state.hold = { key: h.key, since: state.tick };
  if (state.tick - state.hold.since < h.secs * TICK_RATE) return;
  state.hold = null;
  for (var k = 0; k < h.roles.length; k++) {
    var sc = worldChoose(life, CONTENT, h.roles[k], lifeShadowChoose(life, CONTENT, h.roles[k], pe.eventId), true);
    if (sc.entry) broadcastLog(dispatcher, state, dramaEntries(life, CONTENT, [sc.entry]));
  }
}

var lifelineLoop: nkruntime.MatchLoopFunction<LifelineMatch> = function (ctx, logger, nk, dispatcher, tick, state, messages) {
  var life = state.record.life!;
  state.tick = tick;
  if (state.superseded) return null; // 存档归别的房间了：悄悄退场，不存档

  for (var i = 0; i < messages.length; i++) {
    var msg = messages[i];
    var role = roleOf(state.record, msg.sender.userId);
    if (!role) continue;
    var body: any;
    try {
      body = JSON.parse(nk.binaryToString(msg.data));
    } catch (e) {
      sendError(dispatcher, msg.sender, "bad json");
      continue;
    }
    // 边界上先把形状验了：消息体必须是对象（null、数字、数组都不行），消息号必须是客户端该发的
    if (!body || typeof body !== "object" || Array.isArray(body) || CLIENT_OPS.indexOf(msg.opCode) < 0) {
      sendError(dispatcher, msg.sender, "bad message");
      continue;
    }

    if (msg.opCode === OP.PING) {
      send(dispatcher, OP.PONG, { t: body.t, tick: tick }, [msg.sender]);
      continue;
    }
    // 旧连接（已被同一个人的新连接顶掉）发来的东西不算数
    var current = state.presences[role];
    if (!current || current.sessionId !== msg.sender.sessionId) continue;
    if (!roomTookOver(state, role, msg.opCode, body)) continue;
    roomHandle(nk, logger, dispatcher, state, role, msg.opCode, body, msg.sender);
  }

  if (state.emoteReply) emoteAnswer(dispatcher, state);
  if (state.photo) photoTick(state);
  knockTick(dispatcher, state);
  keepTick(nk, logger, dispatcher, state);
  natureTick(dispatcher, state);
  prankTick(nk, logger, dispatcher, state);
  tellTick(nk, logger, dispatcher, state);

  roomLate(state, life);
  // 电脑陪着的座位（一个人过；调试自动驾驶连真人那个座位也走）：真人在房间里才动
  if (state.pals && !life.free) {
    for (var pr0 in state.pals) {
      var palRole = pr0 as Role;
      var pal = state.pals[palRole]!;
      var human = state.record.solo ? lifeOther(state.record.solo) : palRole;
      if (!state.presences[human]) continue;
      if (life.tell || photoStill(state) || walkHeld(state, palRole)) continue;
      if (roomHurry(state, life, palRole)) {
        if (!worldReady(life, palRole)) worldPass(life, CONTENT, palRole);
        continue;
      }
      var ops: PalOp[] = [];
      try {
        pal.mate = roomMate(state, palRole);
        ops = palThink(pal, life, CONTENT, TICK_RATE, life.world ? roomPalSpeed(state, life) : roomSpeed(state, life));
      } catch (e) {
        logger.warn("lifeline %s: pal %s: %s", state.lifelineId, palRole, String(e));
        pal.plan = null;
      }
      for (var oi = 0; oi < ops.length; oi++) if (!roomSkip(state, life, palRole, pal, ops[oi].op)) roomHandle(nk, logger, dispatcher, state, palRole, ops[oi].op, ops[oi].body, null);
      life = state.record.life!;
    }
  }

  for (var au = 0; au < ROLES.length; au++) roomAuto(nk, logger, dispatcher, state, ROLES[au]);
  if (!life.free) walkTick(dispatcher, state);
  roomFreeTick(nk, logger, dispatcher, state);
  life = state.record.life!;

  // 两个人都点了「再来一世」：先把走完的这一世归档，再在同一份存档上换成新的一世，像翻天那样马上存。
  // 放在这里而不是消息处理里：票在存档里，上次归档完没来得及换就断了的，房间重新拉起后接着换
  if (legacyAgainReady(life)) {
    archiveLife(nk, state.record);
    life = state.record.life = legacyRebirth(life, CONTENT);
    save(nk, logger, state, tick);
    logger.info("lifeline %s: life %d begins", state.lifelineId, life.life || 1);
    for (var ar in state.presences) send(dispatcher, OP.SNAPSHOT, snapshot(state, ar as Role), [state.presences[ar as Role]!]);
  }

  if (life.phase === "life") {
    var w = life.world!;
    var runs = roomRuns(state, life);
    roomHold(state, life, dispatcher, runs);

    if (runs) {
      // 要动手的事：在场的旧安装包不认识它，那个座位由服务器跟着数
      if (w.event && tandemIs(CONTENT, w.event)) {
        for (var ti = 0; ti < ROLES.length; ti++) {
          var tr = ROLES[ti];
          if (state.presences[tr] && (state.protocols[tr] || 0) < TANDEM_SINCE_PROTOCOL && !tandemOf(w.event).auto[tr]) tandemHandOver(w.event, tr, false);
        }
      }
      // 有事摆着的时候不快进：双人戏、一二三的钟得和真人的手一样快
      var peek = tellBefore(state); // 只剩一条路的关口不摆卡，当场就结
      var t = worldAdvance(life, CONTENT, (w.event ? 1 : roomSpeed(state, life) * roomStroll(state, life)) / TICK_RATE, steering(state), roomUnhurried(state));
      tellCatch(state, t.entries, peek);
      if (t.started) talkBegin(state, t.started);
      if (t.started && !tellCard(dispatcher, state, t.started)) send(dispatcher, OP.EVENT, { event: eventView(life, t.started), locks: lifeMilestoneLocks(life, CONTENT), pulls: lifeMilestonePulls(life, CONTENT), costs: lifeMilestoneCosts(life, CONTENT), hooks: promiseWarns(life, CONTENT) });
      if (t.duo) roomDuo(dispatcher, state, t.duo);
      if (t.beats) for (var tb = 0; tb < t.beats.length; tb++) sendSince(dispatcher, state, TANDEM_SINCE_PROTOCOL, OP.TANDEM, t.beats[tb]);
      broadcastLog(dispatcher, state, dramaEntries(life, CONTENT, t.entries));
      if (t.dayEnded) {
        save(nk, logger, state, tick);
        for (var pr in state.presences) send(dispatcher, OP.SNAPSHOT, snapshot(state, pr as Role), [state.presences[pr as Role]!]);
      }
    }
    if (tick % WORLD_BROADCAST_EVERY === 0 && life.world) worldDelta.send(dispatcher, state, worldView(state));
  }

  sealedPush(dispatcher, state);
  talkTell(dispatcher, state);

  if (tick - state.lastSaveTick >= SAVE_EVERY_SECONDS * TICK_RATE) save(nk, logger, state, tick);

  // 空房间超时关闭
  if (!state.presences.qing && !state.presences.mei) {
    state.emptyTicks += 1;
    if (state.emptyTicks >= EMPTY_CLOSE_SECONDS * TICK_RATE) {
      closeRoom(nk, logger, state, "empty");
      return null;
    }
  }
  return { state: state };
};

var matchTerminate: nkruntime.MatchTerminateFunction<LifelineMatch> = function (ctx, logger, nk, dispatcher, tick, state) {
  state = roomPlain(state);
  closeRoom(nk, logger, state, "terminate");
  return { state: state };
};

/** 房间关闭：存档，并清掉存档里的 matchId，下次 lifeline_open 重新拉起 */
function closeRoom(nk: nkruntime.Nakama, logger: nkruntime.Logger, state: LifelineMatch, why: string) {
  // 服务器要关、人还连着：也算从这一刻走开的
  for (var i = 0; i < ROLES.length; i++) if (state.presences[ROLES[i]]) roomLeft(state, ROLES[i]);
  state.record.matchId = null;
  state.record.matchClaimedAt = 0;
  var saved = save(nk, logger, state, state.tick);
  logger.info("lifeline %s room %s closed (%s): turn=%d saved=%s", state.lifelineId, String(state.matchId), why, state.record.life ? state.record.life.turn : -1, String(saved));
}

var matchSignal: nkruntime.MatchSignalFunction<LifelineMatch> = function (ctx, logger, nk, dispatcher, tick, state, data) {
  state = roomPlain(state);
  return { state: state, data: data };
};
