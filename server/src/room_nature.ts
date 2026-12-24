// 性子在房间里的那一半（规则在 nature.ts）：收谁说了什么，变了就把各自看得见的那一份发给各自，电脑那一位想一会儿也说一句。

interface LifelineMatch {
  /** 上回告诉两边的是什么样子：变了才再发 */
  natureTold?: string;
  /** 电脑那一位哪一回、到哪一跳说 */
  naturePal?: { at: number; tick: number };
}

/** 电脑那一位想多久（秒），最少和最多再加多少 */
var NATURE_PAL_LOOK = 6;
var NATURE_PAL_MORE = 8;

function natureHear(d: nkruntime.MatchDispatcher, s: LifelineMatch, role: Role, body: any, sender: nkruntime.Presence | null) {
  var got = natureSay(s.record.life!, CONTENT, role, Number(body.at), String(body.word));
  if (got.error) sendError(d, sender, got.error);
  else if (got.entry) broadcastLog(d, s, [got.entry]);
}

/** 电脑那一位怎么说你：默契越高看得越准，看走眼的时候说的也是你排第二、第三的那样 */
function naturePalWord(life: LifeState, role: Role): string {
  var rank = natureRank(CONTENT, life.persons![lifeOther(role)]);
  var sure = Math.min(85, 40 + life.bond.sync * 0.6);
  return knockDice(life, 41, 100) < sure ? rank[0] : rank[Math.min(rank.length - 1, 1 + knockDice(life, 43, 2))];
}

function natureTick(d: nkruntime.MatchDispatcher, s: LifelineMatch) {
  var life = s.record.life!, pal = s.record.solo;
  if (pal && s.presences[lifeOther(pal)]) {
    var owed = natureOwed(life, pal), p = s.naturePal;
    if (owed && (!p || p.at !== owed.at)) s.naturePal = { at: owed.at, tick: s.tick + (NATURE_PAL_LOOK + knockDice(life, 37, NATURE_PAL_MORE)) * TICK_RATE };
    else if (owed && p && s.tick >= p.tick) natureHear(d, s, pal, { at: owed.at, word: naturePalWord(life, pal) }, null);
  }
  var key = (life.said || []).map(function (x) { return x.at + (x.qing || "-") + (x.mei || "-"); }).join(" ");
  if (key === (s.natureTold || "")) return;
  s.natureTold = key;
  for (var r in s.presences) send(d, OP.NATURE, { list: natureView(life, r as Role) }, [s.presences[r as Role]!]);
}
