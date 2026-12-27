// 老对手、徒弟几十年后回来（docs/SPORT.md 第 8 节）：事件写 requires.who，照自己的账（Person.sport）挑一个真打过的，正文里的 {who} 换成 TA 的名字。
// 十二岁输给过的那个人，四十岁开家长会坐在你旁边：说得出是谁，才是这个人自己的事。
//
// {who} 编内容的时候写成 {work}（tools/build-content.mjs），往后走的是作品那条路（pursuit_work.ts）：客户端不用分两种，旧安装包也认。
// 不另存「挑的是谁」：同一本账、同一件事，挑出来的总是同一个。纯函数。

interface WhoNeed {
  /** 哪样运动；不写就是哪样都行 */
  p?: string;
  /** 就是这一个（写几个就是哪个都行）。写了才轮得到一队人、一对人；不写只挑一个一个的人 */
  id?: string | string[];
  /** true：教出来的徒弟，不是对手 */
  pupil?: boolean;
  /** 认识至少几年、至少几年没碰上了、至少打过几场 */
  years?: number; apart?: number; games?: number;
  /** 从前那件事里说过的那一个（事件 id） */
  seen?: string;
  /** true：岁数跟我差不多（上下六岁） */
  peer?: boolean;
  /** true：说完这件事，这个人就不在了。往后场上碰不着 TA，别的事也不再提 */
  gone?: boolean;
}
interface EventRequires { who?: WhoNeed }
interface EligibleCtx { /** 对得上的人有没有 */ who?: (need: WhoNeed) => boolean }
interface SportBook { /** 头一回碰上是几岁 */ from?: number; /** 说起过 TA 的事，按先后 */ on?: string[]; /** 人不在了 */ gone?: boolean }
/** 找着的这个人，按卡上摆得出来的样子 */
interface WhoHit { p: string; name: string; from: number; w: number; l: number; book: SportBook | null }

/** 再老就不写了：六十岁的人，不会在路上碰见一百零几岁的 */
var WHO_OLDEST = 88;
var WHO_PEER = 6;

function whoFit(s: LifeState, c: Content, role: Role, need: WhoNeed): WhoHit[] {
  var sp = s.persons && s.persons[role].sport, age = lifeAgeAt(s.turn), out: WhoHit[] = [];
  if (!sp || !c.sport) return out;
  if (need.pupil) {
    for (var k in sp.kids || {}) {
      var at = sp.kids![k], cls = c.sport.pupils[k];
      if ((need.p && need.p !== k) || !cls) continue;
      for (var i = 0; i < at.i && i < cls.list.length; i++) {
        var left = (at.out || [])[i];
        if (left === undefined || age - left >= (need.apart || 0)) out.push({ p: k, name: cls.list[i].name, from: left === undefined ? age : left, w: 0, l: 0, book: null });
      }
    }
    return out;
  }
  var ids = need.id ? ([] as string[]).concat(need.id) : null;
  for (var j = 0; j < c.sport.foes.length; j++) {
    var f = c.sport.foes[j], b = sp.foes[f.id], from = b && b.from !== undefined ? b.from : b ? b.age : 0;
    if (!b || b.gone || sportMind(f.sport) || (need.p && f.sport !== need.p)) continue;
    if (ids ? ids.indexOf(f.id) < 0 : !need.seen && (f.team || f.pair || f.steady || f.young || age + f.age > WHO_OLDEST)) continue;
    if (age - from < (need.years || 0) || age - b.age < (need.apart || 0) || b.w + b.l < (need.games || 1)) continue;
    if (need.peer && Math.abs(f.age) > WHO_PEER) continue;
    if (need.seen && (b.on || []).indexOf(need.seen) < 0) continue;
    out.push({ p: f.sport, name: f.name, from: from, w: b.w, l: b.l, book: b });
  }
  return out.sort(function (x, y) { return y.w + y.l - x.w - x.l; }); // 打得最多的在前
}

/** 这件事说的是谁：打得最多的三个里头按事件的 id 分开挑 */
function whoPick(s: LifeState, c: Content, ev: LifeEvent, role: Role): WhoHit | null {
  var need = ev.requires && ev.requires.who;
  if (!need) return null;
  var fit = whoFit(s, c, role, need).slice(0, 3), n = 0;
  for (var i = 0; i < ev.id.length; i++) n += ev.id.charCodeAt(i);
  return fit.length ? fit[n % fit.length] : null;
}

/** 卡上摆的那一页：两个人的账（client/scripts/pursuit/keepsake.gd）。形状照作品的，w、l 是各赢几回 */
function whoPiece(s: LifeState, c: Content, ev: LifeEvent, role: Role): PursuitWork | undefined {
  var hit = whoPick(s, c, ev, role);
  if (!hit || !hit.book) return undefined; // 徒弟没有账
  return { id: 0, p: hit.p, m: "", by: role, with: false, age: hit.from, turn: 0, title: hit.name, q: 0, at: "", tag: "foe", won: [hit.w, hit.l] };
}
interface PursuitWork { /** 老对手那一页：我赢几回、TA 赢几回 */ won?: [number, number] }

/** 给排日子的问一句：这样的人有没有（EligibleCtx.who） */
function whoAsk(s: LifeState, c: Content, role: Role): (need: WhoNeed) => boolean {
  return function (need) { return whoFit(s, c, role, need).length > 0; };
}
