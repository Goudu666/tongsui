// 留一天在房间里的那一半（规则在 keep.ts）：收谁留了哪天，变了就把各自看得见的那一份发给各自，电脑那一位隔一会儿也留一天。

interface LifelineMatch {
  /** 上回告诉两边的是什么样子（谁在哪一章留过没有）：变了才再发。丢了无非多发一回 */
  keepTold?: string;
  /** 电脑那一位哪一章、到哪一跳留 */
  keepPal?: { ch: number; at: number };
}

/** 电脑那一位翻多久才定（秒），最少和最多再加多少 */
var KEEP_PAL_LOOK = 7;
var KEEP_PAL_MORE = 9;

function keepHear(nk: nkruntime.Nakama, logger: nkruntime.Logger, d: nkruntime.MatchDispatcher, s: LifelineMatch, role: Role, body: any, sender: nkruntime.Presence | null) {
  var life = s.record.life!;
  var got = keepPick(life, CONTENT, role, Number(body.ch), Number(body.turn));
  if (got.error) { sendError(d, sender, got.error); return; }
  if (life.phase === "ended") save(nk, logger, s, s.tick); // 走完了的不会再有翻天那一回存
}

function keepKey(life: LifeState): string {
  return (life.keep || []).map(function (k) { return k.ch + (k.qing === undefined ? "-" : "q") + (k.mei === undefined ? "-" : "m"); }).join(" ") + (life.phase === "ended" ? "." : "");
}

function keepTick(nk: nkruntime.Nakama, logger: nkruntime.Logger, d: nkruntime.MatchDispatcher, s: LifelineMatch) {
  var life = s.record.life!, pal = s.record.solo;
  if (pal && s.presences[lifeOther(pal)]) {
    var ch = keepOwed(life, pal), p = s.keepPal;
    if (ch && (!p || p.ch !== ch)) s.keepPal = { ch: ch, at: s.tick + (KEEP_PAL_LOOK + knockDice(life, 11 + ch, KEEP_PAL_MORE)) * TICK_RATE };
    else if (ch && p && s.tick >= p.at) keepHear(nk, logger, d, s, pal, { ch: ch, turn: keepTaste(life, pal, ch) }, null);
  }
  var key = keepKey(life);
  if (key === (s.keepTold || "")) return;
  s.keepTold = key;
  for (var r in s.presences) send(d, OP.KEEP, { list: keepView(life, r as Role) }, [s.presences[r as Role]!]);
}
