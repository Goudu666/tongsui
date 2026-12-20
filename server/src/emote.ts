// 街上打招呼。跟走路、做事用两只钟：只认房间的 tick，不碰游戏里的分钟、随机数、感情和长卷。
interface LifelineMatch {
  lastEmoteTick?: { [R in Role]?: number };
  emoteReply?: { at: number; kind: string; turn: number; sessionId: string };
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
