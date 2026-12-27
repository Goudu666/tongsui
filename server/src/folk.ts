// 街坊朋友（docs/FOLK.md，内容在 content/folk.yaml）：十二个有名有姓的人，各过各的一辈子。纯函数，不依赖 Nakama。
//
// 主线每过一岁，他们也过一岁（folkAge）：一个人一岁最多出一件大事，按岁数的窗口、身上的记号、你做过的事来定。
// 这条命里谁走哪条路由种子定死（folkDice），不碰主线的随机数；同一个种子、同样做过的事，结果一样。
// 你和他们处得怎么样按人分开算（tie）：常走动的（最多两个）自己就长，别的淡一点，到过的那一层不往下掉。
// 停下来的日子里怎么来敲门、旁边点拨，在 part_folk.ts。

interface FolkWhen { ages?: [number, number]; st?: string[]; no?: string[] }
interface FolkTurn extends FolkWhen { id: string; age: [number, number]; fork?: string; w?: number; sway?: { [flag: string]: number }; with?: { [who: string]: string[] }; set?: string[]; drop?: string[]; end?: "died" | "left"; text: string; mine?: { text: string; mood?: number; money?: number; mind?: number; charm?: number }; /** 做过这件事的，这件大事换成这个样；by 是跟你什么关系 */ yours?: { flag: string; text: string; by: string }[] }
interface FolkAsk extends FolkWhen { id: string; lv?: number; far?: boolean; text: string; options: (FreeAskOption & { fk: number; mem?: string })[] }
interface FolkDef {
  id: string; name: string; kin: string; old?: string; sex: "m" | "f"; born: number; since: number; npc?: string;
  temper: string[]; want: string; meets: string; top: string; fond?: string[];
  gives: { [lv: string]: { text: string; mood?: number; money?: number } };
  mems: { [key: string]: string };
  bye: { near?: string; far?: string; gone?: string };
  turns: FolkTurn[];
  days: (FolkWhen & { slots: string[]; map?: string; at?: number; work?: string; do: string })[];
  says: (FolkWhen & { mem?: string; text: string })[];
  asks: FolkAsk[];
  /** 串门的做法（content/pursuits/folk.yaml）收不收你 */
  calls?: { way: string; lv?: number; st?: string[]; no?: string[]; why?: string }[];
}
interface FolkContent {
  at: number[]; names: string[]; keep: number; year: number; dawn: number; call: number; round: number; cap: number; lose: number; mark: number; due: number; coach: number; cold: number;
  beats: { who: string[]; ages: [number, number]; with?: { [who: string]: string[] }; text: string }[];
  spats: { id: string; who: string; lv: number; ages: [number, number]; both?: string; st?: string[]; with?: { [who: string]: string[] }; not?: string; text: string }[];
  peace: { text: string; options: (FreeAskOption & { fk: number })[] };
  /** 从这位嘴里听见对门的事：both 是你们俩都跟这位说得上话，随口捎一句（{ta} 是对门的名字）；leak 是说起 TA 从前做过的一件，后头跟的半句，near 人还在，gone 人已经走了 */
  both: string[]; leak: { near: string[]; gone: string[] };
  folks: FolkDef[];
}
interface Content { folk?: FolkContent }
/** 和街坊朋友里那一位的事：不进随机池，抽到小事的那天换成它。lv 处到几层才来，dead 人走了以后的 */
interface LifeEvent { folk?: { who: string; st?: string[]; no?: string[]; lv?: number; dead?: boolean } }
interface OptionEffects { folk?: { [who: string]: number } }

/** 一位街坊过到哪儿了。st、news 存成一串字：一秒要抄十回，字比数组便宜。st「,cook,shop,」；news「;8,soup;12,fight」（岁数,哪件事，头一条是 meet） */
interface FolkLife { st: string; news: string; gone?: "died" | "left"; end?: number }
/** 我和这位处得怎么样。c 几分，top 到过第几层，keep 常走动，cold 冷着还有几岁，cap [岁数, 这一岁停下来的日子里长了多少]，
 *  mem「;10,taught;24,_2」做过的事和到了第几层（_ 开头）、闹的别扭（! 开头）、TA 家哪件大事换了个样（「=seat.0」因为我，「~seat.0」因为对门）；told「,egg,」对门为这位做过的事里，我听这位说起过的 */
interface FolkTie { c: number; top: number; keep?: boolean; cold?: number; cap?: [number, number]; mem: string; told?: string }
interface FolkState {
  age: number;
  who: { [id: string]: FolkLife };
  tie: { [R in Role]: { [id: string]: FolkTie } };
  /** 问过的那几件是几岁问的 */
  asked: { [R in Role]: { [ask: string]: number } };
  /** 自己动过「常走动」没有：动过的，空着就空着 */
  hand: { [R in Role]?: boolean };
  /** 串门的时候唠过哪几件：[几岁, 「,duan.hurt,both3,」]，长一岁重新数 */
  gab?: { [R in Role]?: [number, string] };
}
interface LifeState { folk?: FolkState }

var FOLK_ASK_AGAIN = 5;    // 同一件事隔几岁才再来问
var FOLK_SPAT = 0.3;       // 够上了闹别扭的条件，一岁有几成真闹起来
var FOLK_MORNING = [6, 2]; // 一个日子早上，街坊一共最多给多少心情、多少钱

function folkDefs(c: Content): FolkDef[] {
  return c.folk ? c.folk.folks : [];
}

function folkFind(c: Content, id: string): FolkDef | null {
  return folkDefs(c).filter(function (d) { return d.id === id; })[0] || null;
}

/** 0 ~ 1，只看种子和这一串字 */
function folkDice(s: LifeState, key: string): number {
  var h = (2166136261 ^ s.seed) >>> 0, t = key + ":" + s.seed;
  for (var i = 0; i < t.length; i++) { h = (h ^ t.charCodeAt(i)) >>> 0; h = (h + (h << 1) + (h << 4) + (h << 7) + (h << 8) + (h << 24)) >>> 0; }
  h = (h ^ (h >>> 15)) >>> 0; h = (h + (h << 3)) >>> 0; h = (h ^ (h >>> 11)) >>> 0;
  return h / 4294967296;
}

function folkHas(life: FolkLife | undefined, st: string): boolean {
  return !!life && life.st.indexOf("," + st + ",") >= 0;
}

function folkMeets(life: FolkLife, w: FolkWhen, age: number): boolean {
  return (!w.ages || (age >= w.ages[0] && age <= w.ages[1]))
    && (w.st || []).every(function (x) { return folkHas(life, x); })
    && !(w.no || []).some(function (x) { return folkHas(life, x); });
}

function folkWith(f: FolkState, w: { [who: string]: string[] } | undefined): boolean {
  for (var who in w || {}) if (!w![who].every(function (x) { return folkHas(f.who[who], x); })) return false;
  return true;
}

function folkDid(life: FolkLife, id: string): boolean {
  return (life.news + ";").indexOf("," + id + ";") >= 0;
}

/** 还在、也没去外地：走得着的 */
function folkHere(life: FolkLife | undefined): boolean {
  return !!life && !life.gone && !folkHas(life, "away");
}

/** 处到第几层 */
function folkLv(c: Content, tie: FolkTie | undefined): number {
  var lv = 0;
  if (tie) for (var i = 0; i < c.folk!.at.length; i++) if (tie.c >= c.folk!.at[i]) lv = i;
  return lv;
}

function folkTie(f: FolkState, role: Role, id: string): FolkTie {
  return f.tie[role][id] || (f.tie[role][id] = { c: 0, top: 0, mem: "" });
}

function folkNote(tie: FolkTie, age: number, key: string): void {
  if ((tie.mem + ";").indexOf("," + key + ";") < 0) tie.mem += ";" + age + "," + key;
}

/** 不走动的淡到哪儿为止：一条街上住了十年的，见面总要点个头；为 TA 做过的事，一件是一件，淡不下去。光靠这些处不到说得上话 */
function folkRest(c: Content, f: FolkState, tie: FolkTie, id: string): number {
  var met = parseInt((f.who[id].news || "").replace(/^;/, ""), 10), did = tie.mem.split(";").filter(function (x) { return !!x && !/,[_=~]/.test(x); }).length;
  return Math.min(c.folk!.at[2] - 2, (f.age - met >= 10 ? c.folk!.at[1] : 0) + did * c.folk!.mark);
}

/** 近几分（负的是疏远）。到过的那一层保底；升了一层打标记 fk_<谁>_<层>，关口的线、多活几年都认它 */
function folkNear(s: LifeState, c: Content, role: Role, id: string, d: number): void {
  var f = s.folk, p = s.persons![role];
  if (!f || !f.who[id] || !p.alive) return;
  var tie = folkTie(f, role, id);
  tie.c = Math.round(lifeClamp(tie.c + d, c.folk!.at[tie.top], 100) * 10) / 10;
  var lv = folkLv(c, tie);
  for (var k = tie.top + 1; k <= lv; k++) if (k >= 2) {
    lifeAddFlags(p, ["fk_" + id + "_" + k]);
    folkNote(tie, f.age, "_" + k);
  }
  tie.top = Math.max(tie.top, lv);
}

/** 停下来的日子里长的：一岁一个人有个顶，不然停着就能把一条街处成自己人 */
function folkNearCapped(s: LifeState, c: Content, role: Role, id: string, d: number): void {
  var f = s.folk!, tie = folkTie(f, role, id);
  if (tie.cold) return;
  if (!tie.cap || tie.cap[0] !== f.age) tie.cap = [f.age, 0];
  var up = Math.min(d, c.folk!.cap - tie.cap[1]);
  if (up <= 0) return;
  tie.cap = [f.age, Math.round((tie.cap[1] + up) * 10) / 10];
  folkNear(s, c, role, id, up);
}

/** 记下为 TA 做过的一件事（标记 fk_<谁>_<哪件>） */
function folkMem(s: LifeState, role: Role, id: string, mem: string): void {
  var f = s.folk;
  if (!f || !f.who[id]) return;
  lifeAddFlags(s.persons![role], ["fk_" + id + "_" + mem]);
  folkNote(folkTie(f, role, id), f.age, mem);
}

/** 这一岁轮到出哪件事。岔路和单件都按窗口摊开：还剩几年，就有几分之一的可能是今年；窗口末一年一定出 */
function folkPick(s: LifeState, f: FolkState, def: FolkDef, life: FolkLife, age: number): FolkTurn | null {
  var forks: { [k: string]: FolkTurn[] } = {}, keys: string[] = [];
  def.turns.forEach(function (t) {
    if (age < t.age[0] || age > t.age[1] || folkDid(life, t.id)) return;
    if (t.fork && def.turns.some(function (x) { return x.fork === t.fork && folkDid(life, x.id); })) return;
    if (!folkMeets(life, { st: t.st, no: t.no }, age) || !folkWith(f, t.with)) return;
    if (t.w !== undefined && t.w < 1 && folkDice(s, def.id + t.id) >= t.w) return; // w 小于一：这辈子有几成可能
    var k = t.fork || t.id;
    if (!forks[k]) { forks[k] = []; keys.push(k); }
    forks[k].push(t);
  });
  // 快到末一年的先说
  var left = function (k: string): number { return Math.max.apply(null, forks[k].map(function (t) { return t.age[1]; })) - age; };
  keys.sort(function (a, b) { return left(a) - left(b); });
  for (var i = 0; i < keys.length; i++) {
    if (folkDice(s, def.id + keys[i] + age) >= 1 / (left(keys[i]) + 1)) continue;
    var can = forks[keys[i]], sum = 0;
    var ws = can.map(function (t) {
      var w = Math.max(1, t.w || 1);
      for (var flag in t.sway || {}) if (ROLES.some(function (r) { return lifeHasFlag(s.persons![r], flag); })) w += t.sway![flag];
      sum += (w = Math.max(0, w));
      return w;
    });
    if (sum <= 0) return can[0];
    var x = folkDice(s, def.id + keys[i] + "which") * sum;
    for (var j = 0; j < can.length; j++) { x -= ws[j]; if (x < 0) return can[j]; }
    return can[can.length - 1];
  }
  return null;
}

/** 那家的事落到我身上一笔（turns 的 mine）。正闹别扭的、人在外地的没有；旧存档补着过的那些年也不补发 */
function folkMine(s: LifeState, c: Content, def: FolkDef, m: { mood?: number; money?: number; mind?: number; charm?: number }): void {
  ROLES.forEach(function (role) {
    var p = s.persons![role];
    if (!p.alive || folkTie(s.folk!, role, def.id).cold || outsideFar(s, c, role)) return;
    lifeApplySelf(p, { mood: m.mood || 0, mind: m.mind || 0, charm: m.charm || 0 });
    if (m.money) p.money = Math.round((p.money + m.money) * 10) / 10;
  });
}

/** 谁做过的事让这件大事换了个样：记在两个人各自那一栏，做过的那个近一点 */
function folkDue(s: LifeState, c: Content, def: FolkDef, t: FolkTurn, age: number): void {
  (t.yours || []).some(function (y, i) {
    var by = ROLES.filter(function (r) { return lifeHasFlag(s.persons![r], y.flag); });
    if (!by.length) return false;
    ROLES.forEach(function (r) {
      var mine = by.indexOf(r) >= 0;
      folkNote(folkTie(s.folk!, r, def.id), age, (mine ? "=" : "~") + t.id + "." + i);
      if (mine) folkNear(s, c, r, def.id, c.folk!.due);
    });
    return true;
  });
}

/** 那件大事后来是哪个样：换过的照换过的说 */
function folkSaid(f: FolkState, def: FolkDef, t: FolkTurn): string {
  var m = new RegExp(",[=~]" + t.id + "\\.(\\d+)").exec(folkTie(f, "qing", def.id).mem), y = m && (t.yours || [])[+m[1]];
  return y ? y.text : t.text;
}

/** 街坊们过一岁 */
function folkAge(s: LifeState, c: Content, age: number, live: boolean): void {
  var f = s.folk!, F = c.folk!;
  f.age = age;
  folkDefs(c).forEach(function (def) {
    if (age === def.since) f.who[def.id] = { st: ",", news: ";" + age + ",meet" };
    var life = f.who[def.id];
    if (!life || life.gone) return;
    var t = age > def.since ? folkPick(s, f, def, life, age) : null;
    if (!t) return;
    (t.drop || []).forEach(function (x) { life.st = life.st.replace("," + x + ",", ","); });
    (t.set || []).forEach(function (x) { if (!folkHas(life, x)) life.st += x + ","; });
    life.news += ";" + age + "," + t.id;
    if (t.end) { life.gone = t.end; life.end = age; }
    if (!live) return; // 旧存档补着过的那些年：那会儿做没做过说不准，也不补发
    folkDue(s, c, def, t, age);
    if (t.mine) folkMine(s, c, def, t.mine);
  });
  ROLES.forEach(function (role) {
    if (!s.persons![role].alive) return;
    // 分座位那年，班里总有一个人坐到你旁边：不用挑，先有一位
    if (age === 7 && !f.hand[role] && f.who.tian && f.who.fang) folkTie(f, role, folkDice(s, "desk") < 0.5 === (role === "qing") ? "tian" : "fang").keep = true;
    for (var id in f.who) {
      var tie = folkTie(f, role, id);
      if (f.who[id].gone) { if (tie.keep) delete tie.keep; continue; }
      if (tie.cold) { tie.cold -= 1; if (tie.cold <= 0) delete tie.cold; continue; }
      folkNear(s, c, role, id, tie.keep ? F.year : lifeClamp(folkRest(c, f, tie, id) - tie.c, -F.lose, F.lose));
    }
    folkFill(s, c, role);
    folkSpat(s, c, role, age);
  });
}

/** 从没自己挑过、手边又空了（搬走了、不在了）：最熟的那位接着走动 */
function folkFill(s: LifeState, c: Content, role: Role): void {
  var f = s.folk!, best: string | null = null;
  if (f.hand[role]) return;
  for (var id in f.tie[role]) if (f.tie[role][id].keep) return;
  for (var k in f.tie[role]) if (folkHere(f.who[k]) && folkLv(c, f.tie[role][k]) >= 1 && (!best || f.tie[role][k].c > f.tie[role][best].c)) best = k;
  if (best) f.tie[role][best].keep = true;
}

function folkSpat(s: LifeState, c: Content, role: Role, age: number): void {
  var f = s.folk!;
  c.folk!.spats.some(function (x) {
    var life = f.who[x.who], tie = f.tie[role][x.who], both = x.both ? f.tie[role][x.both] : null;
    if (!folkHere(life) || !tie || tie.cold || !tie.keep && !x.both || folkLv(c, tie) < x.lv || (tie.mem + ";").indexOf(",!" + x.id + ";") >= 0) return false;
    if (!folkMeets(life, { ages: x.ages, st: x.st }, age) || !folkWith(f, x.with)) return false;
    if (x.both && !(folkHere(f.who[x.both]) && both && folkLv(c, both) >= 1 && (both.keep || tie.keep))) return false;
    if (x.not && lifeHasFlag(s.persons![role], "fk_" + x.who + "_" + x.not)) return false;
    if (folkDice(s, x.id + role + age) >= FOLK_SPAT) return false;
    tie.cold = c.folk!.cold;
    folkNote(tie, age, "!" + x.id);
    return true; // 一岁最多跟一个人闹
  });
}

/** 街坊们跟到今天的岁数。旧存档里没有他们的，从三岁起补着过一遍 */
function folkSync(s: LifeState, c: Content): void {
  if (!c.folk || !s.persons) return;
  var now = lifeAgeAt(s.turn), live = !!s.folk;
  if (!s.folk) s.folk = { age: 2, who: {}, tie: { qing: {}, mei: {} }, asked: { qing: {}, mei: {} }, hand: {} };
  for (var a = s.folk.age + 1; a <= now; a++) folkAge(s, c, a, live);
}

/** 过了一个日子：岁数跟上，早上的那点好处（面多一把、椅子空着） */
function folkTurn(s: LifeState, c: Content): void {
  if (!c.folk) return;
  folkSync(s, c);
  ROLES.forEach(function (role) { folkMorning(s, c, role); });
}

function folkMorning(s: LifeState, c: Content, role: Role): void {
  var f = s.folk, p = s.persons![role], mood = 0, money = 0;
  if (!f || !p.alive || outsideFar(s, c, role)) return;
  folkDefs(c).forEach(function (def) {
    var tie = f!.tie[role][def.id];
    if (!tie || tie.cold || !folkHere(f!.who[def.id])) return;
    for (var lv = 2; lv <= tie.top; lv++) { var g = def.gives[lv]; if (g) { mood += g.mood || 0; money += g.money || 0; } }
  });
  if (mood) lifeApplySelf(p, { mood: Math.min(FOLK_MORNING[0], mood) });
  if (money) p.money = Math.round((p.money + Math.min(FOLK_MORNING[1], money)) * 10) / 10;
}

/** 一个年纪里，抽到小事的日子最多换几回 */
var FOLK_QUOTA: { [stage: string]: number } = { childhood: 1, teen: 2, young: 3, middle: 3, old: 2 };

/** 已经排了一件的日子，几成换成街坊的。三十六岁往后几年才一个日子，处了半辈子的人该露面了，换得勤一点 */
var FOLK_SWAP: { [stage: string]: number } = { childhood: .5, teen: .5, young: .5, middle: .7, old: .7 };

/** 今天已经排了几样以内，算空着（breath.ts 的 breathCrowd） */
var FOLK_ROOM = 2;

/**
 * 今天命运给这个人排了一件小事：要是有街坊的事等着，换成它（那天还是一件，不多出来）。
 * 常走动的、记着你做过什么的先来。收从前那一笔的小事（breathBacks）不换。没有就是 null。
 */
function folkToday(s: LifeState, c: Content, role: Role, ok: (e: LifeEvent) => boolean, held: boolean): string | null {
  var f = s.folk;
  if (!f || outsideFar(s, c, role)) return null;
  var stage = lifeTimeAt(s.turn).stage, seen = lifeSeenIds(s, role), n = 0, sum = 0;
  var can = c.events.filter(function (e) {
    if (!e.folk || e.stage !== stage) return false;
    if (seen[e.id]) { n++; return false; }
    var life = f!.who[e.folk.who], tie = f!.tie[role][e.folk.who];
    if (!life || (life.gone === "died") !== !!e.folk.dead || (!e.folk.dead && !folkHere(life) && (e.folk.st || []).indexOf("away") < 0)) return false;
    return folkLv(c, tie) >= (e.folk.lv || 0) && folkMeets(life, { st: e.folk.st, no: e.folk.no }, f!.age) && ok(e);
  });
  // 从前帮过一把、入过一股，几十年后的下文：不占名额，轮到了先来它
  var owed = can.filter(function (e) { return (e.requires.flags || []).some(function (x) { return /^fk_/.test(x); }); });
  if (owed.length) can = owed;
  // 十岁才同班的（魏来、秦燕）来得晚，小时候那一件多半早让院里的占了：十岁起再给一件
  else if (n >= FOLK_QUOTA[stage] + (stage === "childhood" && lifeAgeAt(s.turn) >= 10 ? 1 : 0)) return null;
  if (!can.length) return null;
  // 已经排了一件的，不是天天换：窗口窄的那几件（六十五岁那天的结伴出门、借钱）一辈子就这一天，回回换掉就再也碰不上
  if (held && !owed.length && folkDice(s, "swap" + role + s.turn) >= FOLK_SWAP[stage]) return null;
  var ws = can.map(function (e) {
    var tie = f!.tie[role][e.folk!.who], w = e.weight * (tie && tie.keep ? 4 : 1) * (e.folk!.dead ? 4 : 1);
    sum += w;
    return w;
  });
  var x = folkDice(s, "today" + role + s.turn) * sum;
  for (var i = 0; i < can.length; i++) { x -= ws[i]; if (x < 0) return can[i].id; }
  return can[can.length - 1].id;
}

/** 事件里选完一项：近了远了，记下做过的事。远得多的（八分以上）就冷下来 */
function folkChose(s: LifeState, c: Content, role: Role, o: EventOption): void {
  if (!s.folk || !c.folk) return;
  (o.effects.flags || []).forEach(function (x) {
    var m = /^fk_([a-z]+)_([a-z]+)$/.exec(x), def = m && folkFind(c, m[1]);
    if (def && def.mems[m![2]]) folkMem(s, role, m![1], m![2]);
  });
  for (var id in o.effects.folk || {}) {
    var d = o.effects.folk![id];
    folkNear(s, c, role, id, d);
    if (d <= -8 && s.folk.who[id]) folkTie(s.folk, role, id).cold = c.folk.cold;
  }
}

/** 这条线是哪位街坊挪的：「方小雨 -1」 */
function folkLineName(c: Content, flag: string): string {
  var m = /^fk_([a-z]+)_\d$/.exec(flag), def = m && folkFind(c, m[1]);
  return def ? def.name : "";
}

/** 存档里悬着的旧名字 */
function folkRepair(s: LifeState, c: Content, notes: string[]): void {
  var f = s.folk;
  if (!f) return;
  if (!c.folk) { delete s.folk; return; }
  for (var id in f.who) if (!folkFind(c, id)) {
    notes.push("folk." + id + " 已不存在，摘掉");
    delete f.who[id]; delete f.tie.qing[id]; delete f.tie.mei[id];
  }
}
