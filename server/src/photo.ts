// 合影（设计说明见 docs/UI.md「拍照模式」）：叫一声，两个人都点头才摆姿势；按了快门，把底片（镜头、钟点、姿势几个数）
// 转给对门，两台机器各洗一张。纯函数，不依赖 Nakama；发消息在 room.ts 的 photoRoom。
//
// 记在房间上，不进存档：它不改日子、不动感情，人走开、换图、来了事，这一回就算了。

interface PhotoAsk {
  by: Role;
  /** 摆哪个姿势：客户端 photo_finder.gd 的 POSES 序号 */
  pose: number;
  map: string;
  st: "ask" | "yes" | "no";
  /** 上一回有动静是哪一跳：叫了没人应、站好了没人按，过一阵自己散 */
  at: number;
  turn: number;
}

/** 站多近才叫得着（像素） */
var PHOTO_NEAR = 480;
/** 叫了一声等多久、摇头给人看多久、站好了最多站多久（秒） */
var PHOTO_WAIT = 20;
var PHOTO_NO = 2;
var PHOTO_STAND = 90;
/** 电脑陪着的那个人，叫 TA 以后过这么久点头（秒） */
var PHOTO_PAL = 1.2;
var PHOTO_POSES = 64;

/** 两个人这会儿能不能一起拍：醒着、在一张图上、站得近、眼前没有事。能就是图的 id，不能是 null */
function photoMap(s: LifeState, c: Content): string | null {
  var w = s.world;
  if (s.phase !== "life" || !w || w.event || !s.persons || !s.persons.qing.alive || !s.persons.mei.alive) return null;
  var a = w.actors.qing, b = w.actors.mei;
  if (!a || !b || a.asleep || b.asleep || Math.abs(a.y - b.y) > 60 || Math.abs(a.x - b.x) > PHOTO_NEAR) return null;
  var sc = worldSceneAt(c, a.y);
  return sc ? sc.id : null;
}

/** 叫 TA 一起（已经站好了的，就是换个姿势） */
function photoCall(ph: PhotoAsk | null, s: LifeState, c: Content, role: Role, pose: unknown, tick: number): { ph: PhotoAsk | null; error?: string } {
  if (typeof pose !== "number" || pose !== Math.floor(pose) || pose < 0 || pose >= PHOTO_POSES) return { ph: ph, error: "这个姿势没看懂" };
  var map = photoMap(s, c);
  if (!map) return { ph: ph, error: "两个人站到一块儿才拍得着" };
  // 他正好也在叫我：那就是都点了头
  var yes = !!ph && (ph.st === "yes" || (ph.st === "ask" && ph.by !== role));
  if (ph && ph.st === "yes" && ph.by !== role) return { ph: ph, error: "TA 正拿着相机呢" };
  return { ph: { by: role, pose: pose, map: map, st: yes ? "yes" : "ask", at: tick, turn: s.turn } };
}

/** 被叫的那个人点头、摇头；站好了以后谁说不拍了都散 */
function photoAnswer(ph: PhotoAsk | null, role: Role, yes: boolean, tick: number): PhotoAsk | null {
  if (!ph) return null;
  if (ph.st === "yes" || ph.by === role) return yes ? ph : null;
  if (ph.st !== "ask") return ph;
  return { by: ph.by, pose: ph.pose, map: ph.map, st: yes ? "yes" : "no", at: tick, turn: ph.turn };
}

/** 每一跳：过了时候、人走开了、来了事，就散 */
function photoKeep(ph: PhotoAsk, s: LifeState, c: Content, tick: number, rate: number): PhotoAsk | null {
  var secs = (tick - ph.at) / rate;
  if (ph.turn !== s.turn || photoMap(s, c) !== ph.map) return null;
  if (ph.st === "ask" && secs >= PHOTO_WAIT) return { by: ph.by, pose: ph.pose, map: ph.map, st: "no", at: tick, turn: ph.turn };
  if (secs >= (ph.st === "no" ? PHOTO_NO : PHOTO_STAND) && ph.st !== "ask") return null;
  return ph;
}

/** 发给客户端的那一栏。没人叫就是空的 {}：有这一栏，安装包才知道这个服务器认得合影 */
function photoView(ph: PhotoAsk | null | undefined): any {
  return ph ? { by: ph.by, pose: ph.pose, st: ph.st } : {};
}

/**
 * 底片是对门的机器要照着洗的，只留认得的那几样，数都得是数，别的一概不转。
 * 不对就是 null。写法见 photo_finder.gd 的 film()
 */
function photoFilm(raw: any, ph: PhotoAsk): any {
  if (!raw || typeof raw !== "object" || Array.isArray(raw) || raw.map !== ph.map) return null;
  var num = function (v: any): boolean { return typeof v === "number" && isFinite(v) && Math.abs(v) < 1e7; };
  var word = function (v: any): boolean { return typeof v === "string" && v.length <= 16; };
  var out: any = { v: 1, map: raw.map };
  var nums = ["y", "m", "t", "pose", "h"], words = ["w", "se", "st"];
  for (var i = 0; i < nums.length; i++) { if (!num(raw[nums[i]])) return null; out[nums[i]] = raw[nums[i]]; }
  for (var j = 0; j < words.length; j++) { if (!word(raw[words[j]])) return null; out[words[j]] = raw[words[j]]; }
  if (!Array.isArray(raw.who) || raw.who.length > 2 || !Array.isArray(raw.turn) || raw.turn.length !== 2 || !num(raw.turn[0]) || !num(raw.turn[1])) return null;
  out.turn = [raw.turn[0], raw.turn[1]];
  out.who = [];
  for (var k = 0; k < raw.who.length; k++) {
    var p = raw.who[k];
    if (!Array.isArray(p) || (p[0] !== "qing" && p[0] !== "mei") || !num(p[1])) return null;
    out.who.push([p[0], p[1]]);
  }
  out.on = Array.isArray(raw.on) ? raw.on.filter(function (r: any) { return r === "qing" || r === "mei"; }).slice(0, 2) : [];
  var fr = raw.fr;
  if (!fr || typeof fr !== "object" || !Array.isArray(fr.a) || fr.a.length !== 3 || !num(fr.a[0]) || !num(fr.a[1]) || !num(fr.a[2])) return null;
  out.fr = { a: [fr.a[0], fr.a[1], fr.a[2]] };
  var lens = ["y", "p", "d", "l", "r", "b", "f", "k", "s"];
  for (var n = 0; n < lens.length; n++) { if (!num(fr[lens[n]])) return null; out.fr[lens[n]] = fr[lens[n]]; }
  return out;
}
