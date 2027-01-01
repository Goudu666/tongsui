// 停下来过的日子、一直做一样（free.ts、pursuit.ts，docs/PURSUITS.md）的收发：谁点了什么、一跳走多少、替自己过日子的那个挑什么。
// 碰 Nakama 的壳文件之一（只用到 dispatcher 和存档）。

/** spd：各自点的快慢。want：这一段正在过、或者人还忙着，先记下来，腾出空就去。autos：替自己挑过了没有，别一跳问一回 */
interface RoomFree { spd: { [R in Role]?: number }; want?: { role: Role; body: any; at: number }; tried: { [R in Role]?: number } }
interface LifelineMatch { freeing?: RoomFree }

/** 岁数停着的时候不收的消息：主线那一天冻着，这几样都是往那一天里做事 */
var FREE_SHUT = [5, 6, 22, 23]; // ACT CHOOSE PASS CANCEL
/** 现实里一秒过几分钟（一倍速），和能点的几档 */
var FREE_PACE = 1;
var FREE_SPEEDS = [1, 3, 7];
var FREE_SPEED = 3;
/** 眼前有事的时候点了，最多替他记这么久（秒） */
var FREE_WANT = 40;

function roomFreeOf(state: LifelineMatch): RoomFree {
  return state.freeing || (state.freeing = { spd: {}, tried: {} });
}

/** 这个座位这会儿是不是替自己过日子：电脑陪着的，或者人在、照着心思过的 */
function roomFreeSelf(state: LifelineMatch, role: Role): boolean {
  var p = state.record.life!.persons![role];
  if (!p.alive) return false;
  if (state.record.solo === role) return true;
  if (townOn(state.record.life!, CONTENT)) return false; // 城里的人自己走，不替 TA 挑
  return !!state.presences[role] && !!p.focus && p.focus.on;
}

/** 快慢照慢的那个人 */
function roomFreeSpeed(state: LifelineMatch): number {
  var f = roomFreeOf(state), out = 0;
  for (var i = 0; i < ROLES.length; i++) {
    if (!state.presences[ROLES[i]]) continue;
    var v = f.spd[ROLES[i]] || FREE_SPEED;
    out = out ? Math.min(out, v) : v;
  }
  return out || FREE_SPEED;
}

function roomFreeView(state: LifelineMatch): any {
  var life = state.record.life!, v = freeView(life, CONTENT);
  if (!life.free) return state.freeing && state.freeing.want ? { want: state.freeing.want.role } : v;
  v.spd = roomFreeSpeed(state);
  return v;
}

function roomFreeHear(nk: nkruntime.Nakama, logger: nkruntime.Logger, d: nkruntime.MatchDispatcher, state: LifelineMatch, role: Role, body: any, sender: nkruntime.Presence | null): void {
  var life = state.record.life!, f = roomFreeOf(state), you = lifeOther(role), err: string | null = null;
  if (typeof body.spd === "number") {
    if (FREE_SPEEDS.indexOf(body.spd) >= 0) f.spd[role] = body.spd;
    return;
  }
  if (typeof body.do === "string") {
    err = freeCant(life, CONTENT, role);
    if (err && !life.free && life.world && life.persons && life.persons[role].alive && (life.world.playing || life.world.event)) {
      f.want = { role: role, body: { do: body.do, way: String(body.way), duo: body.duo === true, mix: body.mix === true, at: body.at }, at: state.tick }; // 眼前这件事完了就去
      return;
    }
    if (!err) err = roomFreeGo(d, state, role, body);
    if (err) sendError(d, sender, err);
    return;
  }
  if (typeof body.part === "string") {
    err = partHear(life, CONTENT, role, body);
    if (err) sendError(d, sender, err);
    else {
      var part = partFind(body.part)!;
      if (part.sight) roomFreeSnap(d, state); // 只给自己看的那一份跟着换
      if (part.reply && sender) send(d, OP.PURSUIT, { part: part.key, reply: partReply(state.record.life!, CONTENT, role, body) }, [sender]);
    }
    return;
  }
  if (body.stop === true) {
    if (f.want && f.want.role === role) delete f.want;
    townDrop(life, role);
    if (life.free) { freeStop(life, role); life.free.off = freeOffWith(life.free, role, true); }
    return;
  }
  if (!life.free) return;
  if (typeof body.wall === "string") { err = wallChoose(life, CONTENT, role, body.wall); if (err) sendError(d, sender, err); return; }
  if (typeof body.pick === "number") {
    err = freeAskPick(life, CONTENT, role, body.pick);
    if (err) sendError(d, sender, err);
    return;
  }
  // TA 叫我过去听、过去画
  if (body.near === true) { err = freeBring(life, CONTENT, you, false); if (err) sendError(d, sender, err); else life.free.off = freeOffWith(life.free, role, false); return; }
  if (body.stay === true) { err = freeStay(life, role); if (err) sendError(d, sender, err); return; }
  if (body.go === false) { if (life.free.ask && life.free.ask.by === role) delete life.free.ask; return; }
  if (body.go === true) {
    // TA 是真人、在线、手上正忙着：打个商量。别的时候这就走
    var busy = !!state.presences[you] && state.record.solo !== you && !!life.free.who[you];
    if (freeGo(life, role, busy)) roomFreeEnd(nk, logger, d, state);
  }
}

function freeOffWith(f: FreeState, role: Role, on: boolean): FreeState["off"] {
  var out: any = {}, you = lifeOther(role);
  if (f.off[you]) out[you] = true;
  if (on) out[role] = true;
  return out;
}

function roomFreeGo(d: nkruntime.MatchDispatcher, state: LifelineMatch, role: Role, body: any): string | null {
  var life = state.record.life!, you = lifeOther(role), def = pursuitFind(CONTENT, body.do), mix = body.way === MIX_WAY || body.mix === true, at = typeof body.at === "string" ? body.at : undefined;
  var way = def && (body.way === MIX_WAY ? mixNext(life, CONTENT, role, def, [], at) : pursuitWay(def, body.way));
  if (!def || !way) return def && mix ? "这会儿哪种都做不了" : "没有这样爱好";
  var self = roomFreeSelf(state, you), ta = life.free && life.free.who[you];
  if (way.who === "duo" && !self && !(ta && ta.id === def.id)) {
    if (state.presences[you]) send(d, OP.PURSUIT, { ask: "duo", by: role, id: def.id, way: way.id }, [state.presences[you]!]);
    return state.presences[you] ? "叫了 TA，等 TA 也坐下" : "得两个人一起";
  }
  if (state.walk && state.walk.pair) walkDrop(d, state, "act", role);
  var fresh = !life.free, err = freeDo(life, CONTENT, role, def.id, way.id, false, at);
  if (err) { if (fresh && life.free && !life.free.who.qing && !life.free.who.mei) freeEnd(life, CONTENT); return err; }
  if (mix) life.free!.who[role]!.mix = [way.id];
  life.free!.off = freeOffWith(life.free!, role, false);
  // 叫上 TA：替自己过日子的马上跟来，真人收到一声
  if (body.duo === true || way.who === "duo") {
    if (self) freePick(life, CONTENT, you, def.id);
    else if (state.presences[you] && !(ta && ta.id === def.id)) send(d, OP.PURSUIT, { ask: "duo", by: role, id: def.id, way: way.id }, [state.presences[you]!]);
  } else if (way.near) {
    // 冲着 TA 来的：替自己过日子的就坐过来，真人问一声来不来
    ta = life.free!.who[you];
    if (self) { freeBring(life, CONTENT, role, true); life.free!.off = freeOffWith(life.free!, you, false); }
    else if (state.presences[you] && freeAlive(life, you) && !(ta && (ta.hear ? ta.way === way.id : ta.id === way.near))) send(d, OP.PURSUIT, { ask: "near", by: role, id: def.id, way: way.id }, [state.presences[you]!]);
  }
  return null;
}

function roomFreeEnd(nk: nkruntime.Nakama, logger: nkruntime.Logger, d: nkruntime.MatchDispatcher, state: LifelineMatch): void {
  var sums = ROLES.map(function (r) { return { r: r, s: freeSum(state.record.life!, r) }; });
  var e = freeEnd(state.record.life!, CONTENT);
  sums.forEach(function (x) { if (x.s && x.s.rows.length && state.presences[x.r]) send(d, OP.PURSUIT, { done: x.s }, [state.presences[x.r]!]); });
  if (e) broadcastLog(d, state, [e]);
  if (state.autos) for (var i = 0; i < ROLES.length; i++) if (state.autos[ROLES[i]]) state.autos[ROLES[i]]!.pal.plan = null;
  save(nk, logger, state, state.tick);
  roomFreeSnap(d, state);
}

function roomFreeSnap(d: nkruntime.MatchDispatcher, state: LifelineMatch): void {
  for (var r in state.presences) if (state.presences[r as Role]) send(d, OP.SNAPSHOT, snapshot(state, r as Role), [state.presences[r as Role]!]);
}

/** 每一跳 */
function roomFreeTick(nk: nkruntime.Nakama, logger: nkruntime.Logger, d: nkruntime.MatchDispatcher, state: LifelineMatch): void {
  var life = state.record.life!, f = state.freeing;
  if (f && f.want) {
    var w = f.want;
    if (state.tick - w.at > FREE_WANT * TICK_RATE || !state.presences[w.role]) delete f.want;
    else if (!freeCant(life, CONTENT, w.role)) {
      delete f.want;
      var err = roomFreeGo(d, state, w.role, w.body);
      if (err) sendError(d, state.presences[w.role] || null, err);
    }
  }
  if (!life.free) return;
  if (!state.presences.qing && !state.presences.mei) return; // 没人在：停着，回来接着
  var room = roomFreeOf(state), i: number, r: Role, someone = false;
  for (i = 0; i < ROLES.length; i++) if (state.presences[ROLES[i]] && life.free.who[ROLES[i]]) someone = true;
  var town = townOn(life, CONTENT);
  if (town) { someone = true; townOf(life).here = ROLES.filter(function (x) { return !!state.presences[x]; }); }
  // 电脑陪着的、照着心思过的：手空着就自己挑一样
  for (i = 0; i < ROLES.length; i++) {
    r = ROLES[i];
    if (!roomFreeSelf(state, r) || life.free.who[r] || life.free.off[r] || !freeAlive(life, r) || (town && (life.free.night > 0 || life.town!.who[r]))) continue;
    if (state.record.solo === r && !someone) continue;
    if (room.tried[r] !== undefined && state.tick - room.tried[r]! < 5 * TICK_RATE) continue;
    room.tried[r] = state.tick;
    if (!(town && townSpare(life, CONTENT, r))) freePick(life, CONTENT, r, null);
  }
  // 一个人过：你停了手，钟也停着，电脑陪着的那个等你
  if (state.record.solo && !someone) return;
  var k = (town ? townPace(life, roomFreeSpeed(state)) : roomFreeSpeed(state)) * (state.speed || 1), t = freeTick(life, CONTENT, (FREE_PACE * k) / TICK_RATE, 1 / TICK_RATE, k);
  if (t.logs.length) broadcastLog(d, state, t.logs);
  if (t.end) { roomFreeEnd(nk, logger, d, state); return; }
  if (t.dawn) { save(nk, logger, state, state.tick); roomFreeSnap(d, state); }
}
