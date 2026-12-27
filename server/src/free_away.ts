// 关了游戏，手上的活没搁下（docs/PURSUITS.md 3i）：停下来的日子里点了一样，人走开以后角色照着那样接着练，回来头一眼看见练到了哪儿、做成了什么。
// 岁数、几点、过到第几天都不动，也没人来问话：只有手上那一样往前走。比人在的时候慢得多，有个顶，免得关着比开着划算。
// 两个人都走了才算；有一个人在，日子自己就在过（free.ts）。

/** 走开以后做成的，说给回来的那个人听。hours 是走开了几个钟头 */
interface AwayDone { id: string; n: number; lv0: number; lv: number; made: string[]; hours: number }

interface LifelineRecord {
  /** 房间里最后还有人的时候（ms）。每回存档都记一笔，没来得及说再见的也算得出来 */
  idle?: number;
  /** 走开以后做成的，还没告诉他的 */
  did?: { [R in Role]?: AwayDone };
}

/** 现实里走开一个钟头，做几轮（人在的时候平常快慢是一百八十轮）；最多算几轮：八个钟头，睡一觉起来正好 */
var AWAY_HOUR = 6;
var AWAY_MAX = 48;
/** 少过这么多轮的不提也不算：切出去回个消息，二十分钟以内 */
var AWAY_LEAST = 2;
/** 做成的最多念几样的名字 */
var AWAY_NAMES = 3;

/** 走开了 hours 个钟头，各人手上那样往前走。返回各人做成了什么 */
function awayRun(s: LifeState, c: Content, hours: number): { [R in Role]?: AwayDone } {
  var out: { [R in Role]?: AwayDone } = {}, f = s.free, rounds = Math.min(AWAY_MAX, Math.floor(hours * AWAY_HOUR));
  if (!f || rounds < AWAY_LEAST) return out;
  for (var i = 0; i < ROLES.length; i++) {
    var r = ROLES[i], d = f.who[r];
    if (!d || d.hear || !freeAlive(s, r)) continue;
    var id = d.id, sum = f.sum[r][id], n0 = sum ? sum.n : 0, lv0 = pursuitLv(s.persons![r], id), made: string[] = [], n = 0;
    // 一下六十分钟：正在做就是一轮，在路上、吃饭、歇着的那几下只把那件事做完
    for (var k = 0; k < rounds * 2 + 8 && n < rounds; k++) {
      d = f.who[r];
      if (!d || d.id !== id || d.hear) break; // 自己换了一样、停了手：到这儿为止
      var was = d.k;
      freeStep(s, c, r, 60, 9999, 60, { logs: [] });
      if (d.k === was) continue;
      n++;
      if (d.last && d.last.made && d.last.made.won !== false && !d.last.made.head) made.push(d.last.made.title);
    }
    n = f.sum[r][id] ? f.sum[r][id].n - n0 : 0;
    if (n >= AWAY_LEAST) out[r] = { id: id, n: n, lv0: lv0, lv: pursuitLv(s.persons![r], id), made: made, hours: Math.floor(hours) };
  }
  return out;
}

/** 头一个人回来了：把走开的这一段补上，记在各人名下。长卷里添的那几条另有一张单子说，「你不在的时候」不再说一遍 */
function awayBack(state: LifelineMatch, now: number): void {
  var rec = state.record, life = rec.life, idle = rec.idle;
  delete rec.idle;
  if (!idle || !life || life.phase !== "life" || !life.free) return;
  var log = life.log.length, got = awayRun(life, CONTENT, (now - idle) / 3600000), did = rec.did || {}, end = life.log.length;
  for (var i = 0; i < ROLES.length; i++) {
    var r = ROLES[i], g = got[r], old = did[r], mark = rec.left && rec.left[r];
    if (mark && mark.log === log) rec.left![r] = { life: mark.life, turn: mark.turn, log: end, at: mark.at };
    if (!g || rec.solo === r) continue;
    // 上一回的还没说：同一样接着加，换了一样就只说这回的
    did[r] = old && old.id === g.id ? { id: g.id, n: old.n + g.n, lv0: old.lv0, lv: g.lv, made: old.made.concat(g.made), hours: old.hours + g.hours } : g;
  }
  if (did.qing || did.mei) rec.did = did;
}

/** 说给回来的这个人听，说完就清 */
function awayTell(state: LifelineMatch, role: Role): { id: string; n: number; lv0: number; lv: number; made: string[]; more: number; hours: number } | null {
  var did = state.record.did, d = did && did[role];
  if (!did || !d) return null;
  delete did[role];
  if (!did.qing && !did.mei) delete state.record.did;
  return { id: d.id, n: d.n, lv0: d.lv0, lv: d.lv, made: d.made.slice(-AWAY_NAMES), more: Math.max(0, d.made.length - AWAY_NAMES), hours: d.hours };
}
