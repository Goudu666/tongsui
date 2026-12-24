// 性子（设计说明见 docs/NATURE.md）。纯函数，不依赖 Nakama；什么时候告诉谁、电脑那一位怎么说在 room_nature.ts。
//
// 事件里每个选项都写着一样性子（tags）。这里数两样：摆在面前过几回、真选了几回。比「谁都会选的那几回」多出来的，就是这个人的性子。
// 到了那几个岁数，两个人各说一回：你觉得 TA 是个什么样的人。都说了再翻开，跟 TA 这些年真选过的比，还摆三件 TA 选过的事作证。
//
// 只数本人选的：影子替选的、关口（那是看分的）不算。不吃 s.rng，不动属性、钱、寿命。
// 记在 Person.nature 和 LifeState.said，都是可选字段，不升存档版本。作证的那几件抄一份存着，不记内容的 id。

interface NatureDef { id: string; name: string; line: string; could: string; did: string }

interface Content { nature?: { ages: number[]; least: number; right: { close: number; sync: number }; list: NatureDef[] } }

/** off 摆在面前过几回，got 选了几回，exp 照「随便挑一个」该选几回；n 一共拿过几回主意 */
interface NatureCount { n: number; off: { [tag: string]: number }; got: { [tag: string]: number }; exp: { [tag: string]: number } }

interface Person { nature?: NatureCount }

/** 作证的一件：几岁，哪件事，选了什么 */
interface NatureProof { age: number; title: string; text: string }

/** 翻开的那一半：TA 真是哪样（is）、摆过几回选了几回、作证的几件 */
interface NatureTruth { is: string; off: number; got: number; proof: NatureProof[] }

/** 一回：几岁问的（ages 里的那个数），qing / mei 说对方是哪样；都说了才有 truth（truth.qing 说的是 qing 自己真是哪样） */
interface NatureSaid { at: number; age: number; qing?: string; mei?: string; truth?: { [R in Role]: NatureTruth } }

interface LifeState { said?: NatureSaid[] }

/** 发给安装包的：mine 我说 TA 是哪样；ta 对门说了没有；open 都说了翻开的那一页（me 是说我的，you 是说 TA 的） */
interface NatureView { at: number; age: number; mine: string | null; ta: boolean; open: { me: NatureShown; you: NatureShown } | null }
interface NatureShown extends NatureTruth { said: string }

/** 作证摆几件 */
var NATURE_PROOF = 3;
/** 摆在面前不到这么多回的，不拿来说人 */
var NATURE_SEEN = 3;

/** 选定了一件事：把面前摆过哪几样、选了哪一样记下来 */
function natureCount(c: Content, ev: LifeEvent, o: EventOption, me: Person): void {
  if (!c.nature || ev.kind === "milestone") return;
  var open = ev.options.filter(function (x) { return x.id === o.id || !lifeOptionLock(ev, x, me, 0); });
  if (open.length < 2) return;
  var was = me.nature || { n: 0, off: {}, got: {}, exp: {} };
  var off: { [tag: string]: number } = {}, got: { [tag: string]: number } = {}, exp: { [tag: string]: number } = {};
  for (var i = 0; i < c.nature.list.length; i++) {
    var id = c.nature.list[i].id, share = open.filter(function (x) { return x.tags.indexOf(id) >= 0; }).length / open.length;
    off[id] = (was.off[id] || 0) + (share > 0 ? 1 : 0);
    got[id] = (was.got[id] || 0) + (o.tags.indexOf(id) >= 0 ? 1 : 0);
    exp[id] = Math.round(((was.exp[id] || 0) + share) * 1000) / 1000;
  }
  me.nature = { n: was.n + 1, off: off, got: got, exp: exp };
}

/** 比随便挑多出来多少（标准差的个数）：摆得多的那几样不占便宜 */
function natureLift(n: NatureCount, id: string): number {
  if ((n.off[id] || 0) < NATURE_SEEN || !n.got[id]) return -Infinity;
  return (n.got[id] - n.exp[id]) / Math.sqrt(n.exp[id] + 0.5);
}

/** 从最像的排起。一样像的照内容里的先后（goja 的 sort 不保证稳定，自己比到底） */
function natureRank(c: Content, p: Person): string[] {
  var n = p.nature, list = (c.nature ? c.nature.list : []).map(function (d, i) { return { id: d.id, i: i, w: n ? natureLift(n, d.id) : -Infinity }; });
  return list.filter(function (x) { return x.w > -Infinity; }).sort(function (a, b) { return b.w === a.w ? a.i - b.i : b.w - a.w; }).map(function (x) { return x.id; });
}

/** 作证的几件：选了这样性子的事，隔开了挑，自己的事在前头。还瞒着 TA 的不摆（secret.ts） */
function natureProof(s: LifeState, c: Content, role: Role, id: string): NatureProof[] {
  var own: { turn: number; p: NatureProof }[] = [], both: { turn: number; p: NatureProof }[] = [];
  for (var i = 0; i < s.log.length; i++) {
    var e = s.log[i], evId = e.events[role], pick = e.choices[role];
    if ((e.kind !== "solo" && e.kind !== "mirror") || !evId || !pick || e.shadow.indexOf(role) >= 0 || !lifeHasEvent(c, evId)) continue;
    var ev = lifeFindEvent(c, evId), o = lifeFindOption(ev, pick);
    var hush = secretOf(c, e, role);
    if (!o || o.tags.indexOf(id) < 0 || hush && !secretOut(s, hush, role)) continue;
    (e.kind === "solo" ? own : both).push({ turn: e.turn, p: { age: e.age, title: ev.title, text: o.text } });
  }
  var from = own.length >= NATURE_PROOF ? own : own.concat(both).sort(function (a, b) { return a.turn - b.turn; });
  if (from.length <= NATURE_PROOF) return from.map(function (x) { return x.p; });
  var out: NatureProof[] = [];
  for (var k = 0; k < NATURE_PROOF; k++) out.push(from[Math.round(k * (from.length - 1) / (NATURE_PROOF - 1))].p);
  return out;
}

/** 新的一天：到了岁数、两个人都拿过够多回主意了，摆出来问 */
function natureSync(s: LifeState, c: Content): void {
  if (!c.nature || s.phase !== "life" || !s.persons) return;
  var age = lifeAgeAt(s.turn), all = s.said || [], at = 0;
  for (var i = 0; i < c.nature.ages.length; i++) if (age >= c.nature.ages[i]) at = c.nature.ages[i];
  if (!at || all.some(function (x) { return x.at === at; })) return;
  for (var j = 0; j < ROLES.length; j++) {
    var p = s.persons[ROLES[j]];
    if (!p.alive || !p.nature || p.nature.n < c.nature.least || !natureRank(c, p).length) return;
  }
  s.said = all.concat([{ at: at, age: age }]);
}

/** role 这会儿该说哪一回；没有是 null。上一回没说的就算了，只问最近的 */
function natureOwed(s: LifeState, role: Role): NatureSaid | null {
  var all = s.said || [], x = all[all.length - 1];
  return x && s.phase === "life" && s.persons![role].alive && s.persons![lifeOther(role)].alive && x[role] === undefined ? x : null;
}

/** 说一句：TA 是哪样的人。说了不改。两个人都说了就翻开，返回写进长卷的那一条 */
function natureSay(s: LifeState, c: Content, role: Role, at: number, word: string): { error?: string; entry?: LogEntry } {
  var owed = natureOwed(s, role);
  if (!c.nature || !owed || owed.at !== at) return { error: "这会儿不用说" };
  if (!c.nature.list.some(function (d) { return d.id === word; })) return { error: "没有这个词" };
  var next: NatureSaid = { at: owed.at, age: owed.age };
  if (owed.qing !== undefined) next.qing = owed.qing;
  if (owed.mei !== undefined) next.mei = owed.mei;
  next[role] = word;
  var entry: LogEntry | undefined;
  if (next.qing !== undefined && next.mei !== undefined) {
    var truth = {} as { [R in Role]: NatureTruth };
    for (var i = 0; i < ROLES.length; i++) {
      var r = ROLES[i], p = s.persons![r], is = natureRank(c, p)[0];
      truth[r] = { is: is, off: p.nature!.off[is], got: p.nature!.got[is], proof: natureProof(s, c, r, is) };
    }
    next.truth = truth;
    var right = (next.qing === truth.mei.is ? 1 : 0) + (next.mei === truth.qing.is ? 1 : 0);
    if (right) lifeApplyBond(s, c, { close: c.nature.right.close * right, sync: c.nature.right.sync * right });
    entry = lifeEntry(s, "nature", "互相说了说，对方是个什么样的人。");
    entry.nature = { at: next.at, qing: next.qing, mei: next.mei, is: { qing: truth.qing.is, mei: truth.mei.is } };
  }
  s.said = s.said!.map(function (x) { return x.at === next.at ? next : x; });
  return entry ? { entry: entry } : {};
}

/** 长卷上的那一条：qing、mei 是各自说对方的那个词，is 是各自真是哪样 */
interface LogEntry { nature?: { at: number; qing: string; mei: string; is: { [R in Role]: string } } }

function natureView(s: LifeState, role: Role): NatureView[] {
  var other = lifeOther(role);
  return (s.said || []).map(function (x): NatureView {
    var t = x.truth, shown = function (who: Role, said: string): NatureShown { var y = t![who]; return { said: said, is: y.is, off: y.off, got: y.got, proof: y.proof }; };
    return { at: x.at, age: x.age, mine: x[role] === undefined ? null : x[role]!, ta: x[other] !== undefined, open: t ? { me: shown(role, x[other]!), you: shown(other, x[role]!) } : null };
  });
}
