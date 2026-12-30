// 体育自己的规矩：比赛照练出来的本事当场算，对手有名有姓、记得上回，会伤、会好，两个人一辈子互相赢了几回。
// 说明见 docs/SPORT.md。练法在 content/pursuits/sport.yaml，对手和话在 content/sport.yaml，路上碰的事在 content/events/sport.yaml。
// 下棋（过日子那条线）的输赢也借这儿：本事看见识不看身子骨，伤不着人，标记是 cs_ 打头，体育那些事不会认错人。
// 纯函数，不依赖 Nakama。主循环（free.ts）每过一轮来问一次 sportRound，日子往前过一天来一次 sportNight。
//
// 没有一处要人操作：人只管点「打街道比赛」，打谁、几比几、赢没赢，都在这儿按两边的本事掷出来。

type SportPart = "wrist" | "shoulder" | "knee" | "ankle";

interface SportCup { name: string; rounds: number; champ: string; money: number }
interface SportMatch { every: number; foes: string[]; pair: boolean; dist: number; cup: SportCup | null }
interface SportFoe {
  id: string; sport: string; name: string; age: number; lv: number; when: [number, number];
  /** 一队人：年纪不往上走，总有新的补上 */
  team: boolean;
  /** 永远是十六七的孩子 */
  young: boolean;
  /** 两个人一块儿上的对手 */
  pair: boolean;
  /** 领跑的气球：永远那个配速 */
  steady: boolean;
  meet: string; win: string[]; lose: string[]; first: string; back: string;
  /** 小一辈的长到十八岁以后换的话 */
  grown?: { win: string[]; lose: string[] };
}
interface SportTalk { raw: string[]; good: string[]; old: string[]; rival: string[]; near: string[]; vs: string[] }
interface SportAfter { tight: string[]; rout: string[]; beaten: string[]; win: string[]; lose: string[]; again: string[] }
/** 不是比赛的练法：每几轮记一回数，破了自己的纪录才说 */
interface SportDrill { every: number; name: string; unit: string; at: [number, number]; less: boolean; lines: string[] }
/** 一个徒弟：从头一天到走了，后来又回来 */
interface SportPupil { name: string; meet: string; up: string[]; win: string; beat: string; leave: string; back: string }
interface SportClass { way: string; every: number; hold: string[]; list: SportPupil[] }
/** 没有比赛的练法，隔几轮碰上一件零碎的事 */
interface SportBits { every: number; list: { title: string; text: string }[] }
interface SportContent {
  pupils: { [sport: string]: SportClass };
  bits: { [way: string]: SportBits };
  drills: { [way: string]: SportDrill };
  matches: { [way: string]: SportMatch };
  foes: SportFoe[];
  hurts: { [P in SportPart]: { name: string; mend: number; stop: string; well: string } };
  risk: { [sport: string]: { at: SportPart[]; chance: number } };
  talk: { [sport: string]: SportTalk };
  after: { [sport: string]: SportAfter };
  versus: { [sport: string]: { win: string[]; lose: string[]; tie: string[] } };
  /** 照这场真出了什么事说的；两个人的总账变了样；教出来的徒弟又有信儿 */
  tale: { [kind: string]: string[] };
  ledger: { [kind: string]: string[] };
  visit: string[];
}
interface Content { sport?: SportContent }

/** 和一个对手的账：赢了几回、输了几回、上回是几岁 */
interface SportBook { w: number; l: number; age: number; /** 连着输了几回：输一回摸着一点门道 */ run?: number; /** 连着赢了几回 */ up?: number }
interface PersonSport {
  /** 每种练法练了几轮 */
  n: { [way: string]: number };
  foes: { [foe: string]: SportBook };
  /** 上一场碰的是谁：不连着碰两回 */
  last?: string;
  /** 头上刚冒过的几句；赛后说过的（一句记一个短号，sportKey）：先让没说过的来 */
  said: string[];
  told: string[];
  /** 每种杯赛拿过几回头名 */
  cups: { [way: string]: number };
  /** 跑步、游泳每个距离最快多少秒；练法的 id 是那种练法最好的数 */
  best: { [dist: string]: number };
  /** 伤着的地方、还要养几轮、哪一天伤的 */
  hurt?: { at: SportPart; left: number; turn: number };
  /** 同一处伤过几回。两回以上就是老伤，不会再全好 */
  scars: { [part: string]: number };
  /** 手上这个徒弟：第几个、教到第几段、跟你比过几回。i 到头了就是都教出来了 */
  kids?: { [sport: string]: { i: number; k: number; t: number; /** 一个一个走的时候我几岁 */ out?: number[] } };
}
interface Person { sport?: PersonSport }

/** 两个人之间的账：各赢几回；seen 是还没告诉过谁 */
interface SportVersus { n: number; qing: number; mei: number; tell?: { [R in Role]?: "win" | "lose" | "tie" } }
interface LifeState { versus?: { [sport: string]: SportVersus } }

/** 到几岁还在长、几岁开始往下走、一年走多少 */
var SPORT_PRIME: { [sport: string]: [number, number, number] } = {
  pingpong: [18, 40, 0.55], badminton: [18, 35, 0.8], run: [18, 38, 0.8], basketball: [18, 32, 0.95], football: [18, 31, 1], swim: [17, 36, 0.6],
  chess: [20, 60, 0.3], // 棋下得老
};
/** 三局两胜的，一局打到几分 */
var SPORT_SETS: { [sport: string]: number } = { pingpong: 11, badminton: 21 };
/** 照盘算、三盘两胜的：身子骨换成见识，输了也不伤筋动骨 */
var SPORT_MIND = ["chess"];
var SPORT_LEVEL = 8.5;
/** 小时候每差一岁少多少 */
var SPORT_GREEN = 2.6;
var SPORT_SCAR = 5;
/** 两个人自己比，几轮比一回 */
var SPORT_VERSUS = 6;
/** 同一种比赛打到第几轮以后，隔得久一倍才来一场：头一阵新鲜，后来是日子 */
var SPORT_OFTEN = 14;
/** 赛后说过的话记几句 */
var SPORT_TOLD = 160;
/** 赛后三堆话各占多少：这场真出了什么事、这个对手、这样运动 */
var SPORT_SHARE = [0.4, 0.3, 0.3];
/** 小这么多岁往上的算小一辈；到这个岁数算长大了 */
var SPORT_KID = 20;
var SPORT_GROWN = 18;
var SPORT_SAID = 60;
/** 徒弟教到能赢头一场的时候几级，往后跟你比一回长多少 */
var SPORT_PUPIL_LV = 7.5;
var SPORT_PUPIL_UP = 0.8;
/** 隔了几年算「又碰上了」 */
var SPORT_LONG = 8;
var SPORT_PARTS: SportPart[] = ["wrist", "shoulder", "knee", "ankle"];

function sportMind(sport: string): boolean {
  return SPORT_MIND.indexOf(sport) >= 0;
}

/** 这样运动打的标记：sp_cup；下棋是 cs_cup */
function sportFlag(p: Person, sport: string, what: string): void {
  lifeAddFlags(p, [(sportMind(sport) ? "cs_" : "sp_") + what]);
}

function sportOf(p: Person): PersonSport {
  if (!p.sport) p.sport = { n: {}, foes: {}, cups: {}, best: {}, scars: {}, said: [], told: [] };
  return p.sport;
}

function sportFoe(c: Content, id: string): SportFoe | null {
  var list = c.sport ? c.sport.foes : [];
  for (var i = 0; i < list.length; i++) if (list[i].id === id) return list[i];
  return null;
}

/** 岁数给的加减：小时候没长开，过了好年纪一年一年往下走 */
function sportAge(sport: string, age: number): number {
  var a = SPORT_PRIME[sport];
  if (age < a[0]) return -(a[0] - age) * SPORT_GREEN;
  return age > a[1] ? -(age - a[1]) * a[2] : 0;
}

/** 这个人这样运动现在几斤几两（0 到 100 上下）。等级是大头，身子骨、岁数、老伤、累不累都算 */
function sportPower(p: Person, sport: string, lv: number, age: number): number {
  var sp = p.sport, scars = 0;
  if (sp) for (var i = 0; i < SPORT_PARTS.length; i++) if ((sp.scars[SPORT_PARTS[i]] || 0) >= 2) scars++;
  return Math.max(1, lv * SPORT_LEVEL + ((sportMind(sport) ? p.stats.mind : p.stats.body) - 5) * 1.6 + sportAge(sport, age) - scars * SPORT_SCAR - (p.needs.energy < 25 ? 5 : 0));
}

/** 跟这个人打，摸着了多少门道：连着输一回多一点，赢了就清掉 */
function sportLearn(p: Person, f: SportFoe): number {
  var b = p.sport && p.sport.foes[f.id];
  return b && b.run ? Math.min(12, b.run * 1.5) : 0;
}

function sportFoePower(f: SportFoe, age: number): number {
  if (f.steady) return f.lv * SPORT_LEVEL;
  var a = f.young ? 17 : f.team ? Math.min(age + f.age, Math.max(28, f.age + 24)) : age + f.age;
  return Math.max(1, f.lv * SPORT_LEVEL + sportAge(f.sport, a));
}

/** 掷一局：到 to 分，领先两分才算完 */
function sportGame(s: LifeState, chance: number, to: number): [number, number] {
  var a = 0, b = 0;
  while ((a < to && b < to) || Math.abs(a - b) < 2) {
    if (freeRand(s) < chance) a++; else b++;
    if (a + b > to * 4) { if (a === b) a++; break; }
  }
  return [a, b];
}

function sportGoals(s: LifeState, mean: number): number {
  var n = 0, left = Math.exp(-mean), k = freeRand(s);
  while (k > left && n < 9) { n++; k *= freeRand(s); }
  return n;
}

/** 「3 小时 41 分」「23 分 08 秒」「38 秒 4」 */
function sportClock(sec: number): string {
  if (sec >= 3600) return Math.floor(sec / 3600) + " 小时 " + Math.floor((sec % 3600) / 60) + " 分";
  if (sec >= 60) { var r = Math.floor(sec % 60); return Math.floor(sec / 60) + " 分 " + (r < 10 ? "0" : "") + r + " 秒"; }
  return Math.floor(sec) + " 秒 " + Math.floor((sec % 1) * 10);
}

var SPORT_DIST: { [d: string]: string } = { "1.5": "一千五", "5": "五公里", "42.2": "马拉松", "0.05": "五十米", "0.1": "一百米" };

/** 这么大本事，这个距离要多少秒（没算临场） */
function sportPace(sport: string, dist: number, power: number): number {
  var k = lifeClamp(power, 1, 95) / 100;
  if (sport === "swim") return dist * 1000 * (1.55 - 1.0 * k);
  // 四小时的气球（六级，力道 51）正好四小时，练到头也就两小时二十来分
  var perKm = dist > 20 ? 497 - 307 * k : 470 - 285 * k;
  return dist * perKm * (dist > 20 ? 1 : 0.94);
}

/** gap：差多少，-1 到 1，正的是赢的 */
interface SportScore {
  won: boolean; score: string; gap: number; sec?: number;
  /** 两边各多少分、几个球；差几秒；一局一局打的，头一局赢没赢、末一局几比几 */
  a?: number; b?: number; by?: number; open?: boolean; end?: [number, number];
}

/** 打一场：两边的力道进去，比分出来 */
function sportPlay(s: LifeState, sport: string, m: SportMatch, mine: number, f: SportFoe, his: number): SportScore {
  var d = mine - his, a = 0, b = 0, open: boolean | undefined, end: [number, number] | undefined;
  if (sport === "run" || sport === "swim") {
    // 今天腿轻不轻：上下各七分力。气球不分哪天
    var t = sportPace(sport, m.dist, mine + (freeRand(s) - 0.5) * 14), u = sportPace(sport, m.dist, his + (f.steady ? 0 : (freeRand(s) - 0.5) * 14));
    return { won: t < u, score: sportClock(t), gap: lifeClamp((u - t) / u * 8, -1, 1), sec: Math.round(t * 10) / 10, by: Math.abs(u - t) };
  }
  if (sportMind(sport)) { // 三盘两胜，一盘一盘掷：差一级就看得出来
    var o = 0.5 + lifeClamp(d * 0.012, -0.4, 0.4);
    while (a < 2 && b < 2) { if (freeRand(s) < o) a++; else b++; if (a + b === 1) open = a > 0; }
  } else if (SPORT_SETS[sport]) { // 三局两胜
    var p = 0.5 + lifeClamp(d * 0.007, -0.32, 0.32);
    while (a < 2 && b < 2) { var g = sportGame(s, p, SPORT_SETS[sport]); if (g[0] > g[1]) a++; else b++; if (a + b === 1) open = a > 0; end = g; }
  } else if (sport === "basketball") {
    var q = 0.5 + lifeClamp(d * 0.006, -0.3, 0.3);
    if (m.cup) { // 整场：一人一回合，两分三分
      for (var i = 0; i < 38 || a === b; i++) {
        if (freeRand(s) < 0.22 + q * 0.5) a += freeRand(s) < 0.2 ? 3 : 2;
        if (freeRand(s) < 0.72 - q * 0.5) b += freeRand(s) < 0.2 ? 3 : 2;
      }
    } else { var h = sportGame(s, q, 11); a = h[0]; b = h[1]; }
  } else {
    var mean = m.cup ? 1.3 : 2.2;
    a = sportGoals(s, mean * Math.exp(lifeClamp(d * 0.022, -1.2, 1.2)));
    b = sportGoals(s, mean * Math.exp(-lifeClamp(d * 0.022, -1.2, 1.2)));
    if (a === b) { if (freeRand(s) < 0.5 + lifeClamp(d * 0.006, -0.3, 0.3)) a++; else b++; } // 踢到分出来为止
  }
  return { won: a > b, score: a + " 比 " + b, a: a, b: b, open: open, end: end, gap: SPORT_SETS[sport] || sportMind(sport) ? (a - b) / 2 : sport === "football" ? lifeClamp((a - b) / 5, -1, 1) : lifeClamp((a - b) / (m.cup ? 30 : 9), -1, 1) };
}

/** 这个人不在了（sport_back.ts 的 gone） */
function sportGone(sp: PersonSport, id: string): boolean {
  return !!(sp.foes[id] && sp.foes[id].gone);
}

/** 这会儿碰得上的对手：岁数对得上；差得太远的少碰，上一场刚碰过的先让开，输过还没赢回来的多碰 */
function sportPick(s: LifeState, c: Content, p: Person, m: SportMatch, age: number, mine: number): SportFoe | null {
  var sp = sportOf(p), pool: SportFoe[] = [];
  for (var i = 0; i < m.foes.length; i++) {
    var f = sportFoe(c, m.foes[i]);
    if (f && age >= f.when[0] && age <= f.when[1] && !sportGone(sp, f.id)) pool.push(f);
  }
  if (!pool.length) return null;
  var sum = 0, w = pool.map(function (x) {
    var b = sp.foes[x.id], k = 1 / (1 + Math.pow((sportFoePower(x, age) - mine) / 14, 2));
    if (x.id === sp.last && pool.length > 1) k *= 0.15;
    if (b && b.l > b.w) k *= 1.6;
    if (b && age - b.age >= SPORT_LONG) k *= 3;
    sum += k;
    return k;
  });
  var r = freeRand(s) * sum;
  for (var j = 0; j < pool.length; j++) { r -= w[j]; if (r <= 0) return pool[j]; }
  return pool[pool.length - 1];
}

/** 一句话的短号：账上记这个，不记整句 */
function sportKey(line: string): string {
  return aimHash(line).toString(36);
}

/** 从几句里挑一句：说过的先让开，都说过了就挑隔得最久的。told 是说过的那些，就地记上 */
function sportSay(s: LifeState, list: string[], told: string[]): string {
  var fresh = list.filter(function (x) { return told.indexOf(sportKey(x)) < 0; });
  var pick = fresh.length ? fresh[Math.floor(freeRand(s) * fresh.length)]
    : list.reduce(function (a, b) { return told.indexOf(sportKey(b)) < told.indexOf(sportKey(a)) ? b : a; });
  var at = told.indexOf(sportKey(pick));
  if (at >= 0) told.splice(at, 1);
  told.push(sportKey(pick));
  if (told.length > SPORT_TOLD) told.splice(0, told.length - SPORT_TOLD);
  return pick;
}

/** 记这一场以前，跟这个人的账是什么样 */
type SportWas = SportBook | null;

/** 记一笔账，回来的是记以前的样子 */
function sportEnter(p: Person, f: SportFoe, won: boolean, age: number): SportWas {
  var sp = sportOf(p), b = sp.foes[f.id], was: SportWas = b ? { w: b.w, l: b.l, age: b.age, from: b.from, run: b.run, up: b.up } : null;
  if (!b) b = sp.foes[f.id] = { w: 0, l: 0, age: age, from: age };
  if (won) { b.w++; b.up = (b.up || 0) + 1; delete b.run; } else { b.l++; b.run = (b.run || 0) + 1; delete b.up; }
  b.age = age;
  sp.last = f.id;
  if (b.w >= 2 && b.l >= 2 && b.w + b.l >= 6) sportFlag(p, f.sport, "rival");
  if (sportFirst(was, won, age)) sportFlag(p, f.sport, "beat");
  return was;
}

/** 老输给 TA，这是头一回赢 */
function sportFirst(was: SportWas, won: boolean, age: number): boolean {
  return !!was && won && was.w === 0 && was.l >= 2 && age - was.age < SPORT_LONG;
}

function sportGap(sec: number): string {
  return sportClock(sec).replace(" 0", " ");
}

/** 这场真出了什么事：一样一条，说得上的都列出来 */
function sportTales(p: Person, f: SportFoe, was: SportBook, r: SportScore, age: number, cup: string): string[] {
  var b = p.sport!.foes[f.id], won = r.won, small = f.young || f.age <= -SPORT_KID, out: string[] = [];
  var add = function (kind: string, on: boolean | undefined) { if (on) out.push(kind); };
  add(cup, !!cup);
  if (!f.steady) { // 气球、匣子不跟人算账
    add("back", won && !!was.run && was.run < 3);
    add("drop", !won && !!was.up);
    add("streak", (b.up || 0) >= 3);
    add("slump", (b.run || 0) >= 3);
    add("even", b.w === b.l && b.w >= 2);
    add("lead", won && b.w === b.l + 1 && b.l >= 2);
    add("trail", !won && b.l === b.w + 1 && b.w >= 2);
    add("round", (b.w + b.l) % 10 === 0);
    add("years", !f.young && b.from !== undefined && age - b.from >= 10);
    add("turn", won && r.open === false);
    add("fold", !won && r.open === true);
    add("kid", small && !won);
    add("elder", small && won);
    add(won ? "old_win" : "old_lose", age >= 60 && !small && !f.team && !f.pair);
    add(won ? "tired_win" : "tired_lose", p.needs.energy < 25);
  }
  add("long", !!r.end && r.a! + r.b! === 3 && Math.max(r.end[0], r.end[1]) > SPORT_SETS[f.sport] + 1);
  if (f.sport === "football") { add("shut", r.b === 0); add("blank", r.a === 0); add("flood", won && r.a! >= 5); add("drown", !won && r.b! >= 5); }
  if (f.sport === "basketball") add("edge", Math.abs(r.a! - r.b!) <= 2);
  return out;
}

/** 跑步、游泳看表的那几样。best 是这一场以前最好的 */
function sportClocks(r: SportScore, best: number | undefined, age: number): { [kind: string]: string } {
  var out: { [kind: string]: string } = {};
  if (r.sec === undefined) return out;
  if (r.by! >= 0.1 && r.by! < r.sec * 0.01) out.hair = sportGap(r.by!);
  if (best !== undefined && r.sec > best + 0.1 && r.sec < best * 1.02) out.near = sportGap(r.sec - best);
  if (best !== undefined && age >= 45 && r.sec > best * 1.12) out.slow = sportGap(r.sec - best);
  return out;
}

/**
 * 赛后说哪一句。头一回碰上、隔了多少年、头一回赢，这三样先说，只说一次；
 * 平常从三堆里挑：这场真出了什么事、这个对手、这样运动。说过的让开，三堆都说完了就挑隔得最久的。
 */
function sportLine(s: LifeState, c: Content, p: Person, f: SportFoe, was: SportWas, r: SportScore, age: number, best?: number, cup?: string): string {
  if (!was) return f.meet;
  var sp = sportOf(p);
  if (age - was.age >= SPORT_LONG && sp.told.indexOf(sportKey(f.back)) < 0) return sportSay(s, [f.back], sp.told);
  if (sportFirst(was, r.won, age)) return f.first;
  var b = sp.foes[f.id], won = r.won, a = c.sport!.after[f.sport], tale = c.sport!.tale, clocks = sportClocks(r, best, age);
  var fresh = function (x: string) { return sp.told.indexOf(sportKey(x)) < 0; };
  var kinds = sportTales(p, f, was, r, age, cup || "").concat(Object.keys(clocks));
  var open = kinds.map(function (k) { return tale[k].filter(function (x) { return !f.steady || x.indexOf("{foe}") < 0; }); }).filter(function (l) { return l.some(fresh); });
  var who = f.grown && age + f.age >= SPORT_GROWN ? f.grown : f;
  var tight = Math.abs(r.gap) < 0.2 || ((!!SPORT_SETS[f.sport] || sportMind(f.sport)) && Math.abs(r.gap) <= 0.5);
  var piles = [open.length ? open[Math.floor(freeRand(s) * open.length)] : [], won ? who.win : who.lose, (won ? a.win : a.lose).concat(tight ? a.tight : r.gap > 0.75 ? a.rout : r.gap < -0.75 ? a.beaten : [])];
  var sum = 0, odds = piles.map(function (l, i) { var k = l.some(fresh) ? SPORT_SHARE[i] : 0; sum += k; return k; }), roll = freeRand(s) * sum, i = 0;
  while (i < 2 && (roll -= odds[i]) > 0) i++;
  var line = sportSay(s, sum > 0 ? piles[i] : piles[1].concat(piles[2]), sp.told), d = "";
  for (var k in clocks) if (tale[k].indexOf(line) >= 0) d = clocks[k];
  var fill: { [hole: string]: string | number } = {
    foe: f.name, n: won ? b.up || 0 : b.run || 0, w: b.w, l: b.l, all: b.w + b.l, y: b.from === undefined ? 0 : age - b.from, d: d,
    a: r.end ? r.end[0] : r.a || 0, b: r.end ? r.end[1] : r.b || 0,
  };
  return slotFill(s, c, line.replace(/\{(foe|n|w|l|all|y|d|a|b)\}/g, function (all, hole) { return String(fill[hole]); }));
}

/** 记一笔账，挑出这一场该说的那一句 */
function sportNote(s: LifeState, c: Content, p: Person, f: SportFoe, r: SportScore, age: number, best?: number): { text: string; first: boolean } {
  var was = sportEnter(p, f, r.won, age);
  return { text: sportLine(s, c, p, f, was, r, age, best), first: sportFirst(was, r.won, age) };
}

/** 单场 */
function sportSingle(s: LifeState, c: Content, p: Person, sport: string, m: SportMatch, age: number, mine: number): PursuitMade | null {
  var f = sportPick(s, c, p, m, age, mine);
  if (!f) return null;
  var r = sportPlay(s, sport, m, mine + sportLearn(p, f), f, sportFoePower(f, age)), sp = sportOf(p), key = String(m.dist), old = sp.best[key], note = sportNote(s, c, p, f, r, age, old);
  if (r.sec === undefined) return { title: r.score + (r.won ? " 赢" : " 输") + f.name, text: note.text, won: r.won, feat: note.first && f.lv >= 7, keep: note.first, tag: "beat" };
  var what = SPORT_DIST[key];
  var best = old === undefined || r.sec < old - 0.05;
  if (best) sp.best[key] = r.sec;
  if (sport === "run" && m.dist > 40 && !lifeHasFlag(p, "sp_mara")) {
    lifeAddFlags(p, ["sp_mara"]);
    return { title: "头一个马拉松", text: "四十二公里，" + r.score + "。过了线不会走路了，倒着下的台阶。", won: true, feat: true, tag: "cup" };
  }
  if (best && old !== undefined) return { title: what + "新纪录", text: r.score + "，快了 " + sportGap(old - r.sec) + "。" + (r.won ? f.name + "在后头。" : ""), won: true };
  return { title: what + " " + r.score, text: note.text, won: r.won, feat: note.first && f.lv >= 8, keep: note.first, tag: "beat" };
}

function sportNum(n: number): string {
  return n <= 10 ? "零一二三四五六七八九十".charAt(n) : String(n);
}

/** 一场杯赛：对手从弱到强排着来，输了就停在那一轮 */
function sportCup(s: LifeState, c: Content, p: Person, sport: string, m: SportMatch, way: string, age: number, mine: number): PursuitMade | null {
  var cup = m.cup!, foes = m.foes.map(function (id) { return sportFoe(c, id); }).filter(function (f) { return !!f && age >= f.when[0] && age <= f.when[1] && !sportGone(sportOf(p), f.id); }) as SportFoe[];
  if (!foes.length) return null;
  foes.sort(function (a, b) { return sportFoePower(a, age) - sportFoePower(b, age); });
  foes = foes.slice(-cup.rounds);
  var i = 0, f = foes[0], r: SportScore = { won: false, score: "", gap: 0 }, was: SportWas = null;
  for (; i < foes.length; i++) {
    f = foes[i];
    r = sportPlay(s, sport, m, mine + sportLearn(p, f), f, sportFoePower(f, age));
    was = sportEnter(p, f, r.won, age);
    if (!r.won) break;
  }
  if (r.won) {
    var sp = sportOf(p), nth = (sp.cups[way] = (sp.cups[way] || 0) + 1);
    sportFlag(p, sport, "cup");
    if (way.slice(-5) === "_city") sportFlag(p, sport, "cup_city");
    var line = nth > 1 ? slotFill(s, c, sportSay(s, c.sport!.after[sport].again, sp.told)) : cup.champ;
    return { title: cup.name + (nth > 1 ? "第" + sportNum(nth) + "个" : "") + "头名", text: line, won: true, money: cup.money, feat: nth === 1, keep: nth === 1, tag: "cup" };
  }
  var left = foes.length - i;
  return { title: cup.name + (left === 1 ? "第二名" : left === 2 && foes.length > 2 ? "进了前四" : "头一轮"), text: sportLine(s, c, p, f, was, r, age, undefined, foes.length < 2 ? "" : left === 1 ? "last_cup" : i === 0 ? "first_out" : ""), won: false };
}

/** 两个人自己比一回，记一辈子的账。谁先到这一轮谁来掷，另一个那一轮把结果领走 */
function sportVersus(s: LifeState, c: Content, role: Role, sport: string, age: number, often: number): PursuitMade | null {
  if (!s.versus) s.versus = {};
  var v = s.versus[sport] || (s.versus[sport] = { n: 0, qing: 0, mei: 0 }), other = lifeOther(role), ps = s.persons!, lines = c.sport!.versus[sport];
  if (!v.tell && role === "qing") {
    v.n++;
    if (v.n % often) return null;
    var d = sportPower(ps.qing, sport, pursuitLv(ps.qing, sport), age) - sportPower(ps.mei, sport, pursuitLv(ps.mei, sport), age);
    var p = 0.5 + lifeClamp(d * 0.012, -0.38, 0.38), r = freeRand(s);
    if (freeRand(s) < 0.08) v.tell = { qing: "tie", mei: "tie" };
    else if (r < p) { v.qing++; v.tell = { qing: "win", mei: "lose" }; }
    else { v.mei++; v.tell = { qing: "lose", mei: "win" }; }
    if (v.qing + v.mei >= 10) { sportFlag(ps.qing, sport, "vs"); sportFlag(ps.mei, sport, "vs"); }
  }
  var how = v.tell && v.tell[role];
  if (!how) return null;
  delete v.tell![role];
  if (!v.tell![other]) delete v.tell;
  var me = v[role], ta = v[other], told = sportOf(ps[role]).told, all = c.sport!.ledger;
  var kinds = how === "tie" ? [] : [me === ta && me >= 2 && "even", how === "win" && me === ta + 1 && ta >= 2 && "lead", how === "lose" && ta === me + 1 && me >= 2 && "trail", (me + ta) % 10 === 0 && "round", how === "win" && me - ta >= 8 && "far", how === "lose" && ta - me >= 8 && "behind"]
    .filter(function (k) { return !!k && all[k].some(function (x) { return told.indexOf(sportKey(x)) < 0; }); }) as string[];
  var line = sportSay(s, kinds.length && freeRand(s) < 0.6 ? all[kinds[Math.floor(freeRand(s) * kinds.length)]] : lines[how].concat(all[how]), told);
  line = line.replace("{me}", String(me)).replace("{ta}", String(ta)).replace("{all}", String(me + ta));
  return { title: "跟 TA，" + me + " 比 " + ta, text: line, won: how === "win", keep: false };
}

/** 练着记的那个数：照等级往上走，今天状态有好有坏。破了纪录才出来 */
function sportDrill(s: LifeState, c: Content, p: Person, sport: string, way: string, lv: number, age: number): PursuitMade | null {
  var d = c.sport!.drills[way], sp = sportOf(p);
  if (!d || sp.n[way] % d.every) return null;
  var k = lifeClamp(lv + sportAge(sport, age) / SPORT_LEVEL + (freeRand(s) - 0.5) * 1.4, 0, 10.4) / 10;
  var v = Math.max(1, Math.round(d.at[0] * Math.pow(d.at[1] / d.at[0], k))), old = sp.best[way];
  if (old !== undefined && (d.less ? v >= old : v <= old)) return null;
  sp.best[way] = v;
  if (old === undefined) return null; // 头一回只是记下来
  return { title: d.name + " " + v + " " + d.unit, text: sportSay(s, d.lines, sp.told) + "上回是 " + old + "。", won: true, keep: false };
}

/**
 * 带徒弟：头一天、慢慢会了、自己赢了一场、跟你比（照两边的本事掷，没赢着就再练几轮再来）、走了。一个走了下一个来，
 * 三个都教出来以后，隔些日子有人回来看看。
 */
function sportPupil(s: LifeState, c: Content, p: Person, sport: string, way: string, age: number, mine: number): PursuitMade | null {
  var k = c.sport!.pupils[sport], sp = sportOf(p);
  if (!k || k.way !== way) return null;
  var all = sp.kids || (sp.kids = {}), at = all[sport] || (all[sport] = { i: 0, k: 0, t: 0 }), n = sp.n[way];
  if (at.i >= k.list.length) {
    if (n % (k.every * 3)) return null;
    var who = k.list[Math.floor(n / (k.every * 3)) % k.list.length];
    if (sp.told.indexOf(sportKey(who.back)) < 0) return { title: who.name + "回来了", text: sportSay(s, [who.back], sp.told), won: true, keep: false };
    return { title: who.name + "又有信儿了", text: who.name + slotFill(s, c, sportSay(s, c.sport!.visit, sp.told)), won: true, keep: false };
  }
  if (n % k.every) return null;
  var kid = k.list[at.i], step = at.k++;
  if (step === 0) return { title: "来了个" + kid.name, text: kid.meet, keep: false };
  if (step <= 2) return { title: kid.name, text: kid.up[step - 1], keep: false };
  if (step === 3) return { title: kid.name + "赢了头一场", text: kid.win, won: true, keep: false };
  if (step === 4) return { title: kid.name, text: kid.up[2], keep: false };
  if (step === 5) {
    var lv = Math.min(10, SPORT_PUPIL_LV + at.t * SPORT_PUPIL_UP), far = sport === "run" ? 5 : sport === "swim" ? 0.05 : 0;
    var r = sportPlay(s, sport, { every: 0, foes: [], pair: false, dist: far, cup: null }, mine, { steady: false } as SportFoe, lv * SPORT_LEVEL);
    if (!r.won) return { title: r.score + " 输给" + kid.name, text: kid.beat, won: false, keep: false };
    at.k--; at.t++;
    return { title: r.score + " 赢" + kid.name, text: kid.name + sportSay(s, k.hold, sp.told), won: true, keep: false };
  }
  at.i++; at.k = 0; at.t = 0;
  at.out = (at.out || []).concat([age]);
  sportFlag(p, sport, "taught");
  return { title: "教出来的" + kid.name, text: kid.leave, won: true, feat: true, tag: "pupil" };
}

/** 零碎：照写的先后一件一件来，碰完一轮再从头 */
function sportBit(c: Content, p: Person, way: string): PursuitMade | null {
  var b = c.sport!.bits[way], n = sportOf(p).n[way];
  if (!b || n % b.every) return null;
  var x = b.list[(n / b.every - 1) % b.list.length];
  return { title: x.title, text: x.text, keep: false };
}

/** 这一轮伤着了没有：比赛和下狠劲的才算，岁数、累、老伤都往上加 */
function sportRisk(s: LifeState, c: Content, p: Person, sport: string, way: PursuitWay, age: number): SportPart | null {
  var risk = c.sport!.risk[sport], sp = sportOf(p);
  if (!risk || (way.xp || 1) < 1.2) return null;
  var k = risk.chance * (age < 12 ? 0.3 : age > 30 ? 1 + (age - 30) * 0.03 : 1) * (p.needs.energy < 25 ? 2 : 1);
  var at = risk.at[Math.floor(freeRand(s) * risk.at.length)];
  if (sp.scars[at]) k *= 1.6;
  return freeRand(s) < k ? at : null;
}

/** 养好了：摘掉伤的标记，说一句 */
function sportWell(c: Content, p: Person): string | null {
  var sp = p.sport, h = sp && sp.hurt;
  if (!sp || !h) return null;
  delete sp.hurt;
  lifeDropFlags(p, ["inj_" + h.at]);
  return c.sport!.hurts[h.at].well;
}

function sportTalkOf(s: LifeState, c: Content, p: Person, role: Role, x: PursuitCtx): string | null {
  var t = c.sport!.talk[x.id], sp = sportOf(p), r = freeRand(s);
  // 头上刚冒过的几句先让开，都冒过了才轮回来
  var pick = function (list: string[]) {
    var fresh = list.filter(function (l) { return sp.said.indexOf(l) < 0; });
    return fresh.length ? fresh[Math.floor(freeRand(s) * fresh.length)] : null;
  };
  if (!t) return null;
  var v = s.versus && s.versus[x.id];
  if (x.duo && v && v.qing + v.mei >= 3 && r < 0.12) {
    var me = String(v[role]), ta = String(v[lifeOther(role)]);
    return pick(t.vs.map(function (l) { return l.replace("{me}", me).replace("{ta}", ta); }));
  }
  if (r < 0.15 && sp.last) {
    var b = sp.foes[sp.last], f = sportFoe(c, sp.last);
    if (b && f && !f.steady && b.l > b.w) return pick(t.rival.map(function (l) { return l.replace("{foe}", f!.name); })); // 填好了再比：说没说过，认的是说出口的那句
  }
  if (x.age >= 60 && r < 0.4) return pick(t.old);
  if ((x.lv === 3 || x.lv === 6 || x.lv === 9) && r < 0.32) return pick(t.near);
  // 这种练法自己的话：头十轮手生，往后手熟（九级十级才开的练法等不到再升两级，照轮数算）。都说过了就说这样运动的
  var says = x.duo && x.way.says.mate && freeRand(s) < 0.4 ? x.way.says.mate : sp.n[x.way.id] <= 10 && x.lv < x.way.lv + 2 ? x.way.says.raw : x.way.says.good;
  return (r > 0.55 && pick(says)) || pick(x.lv >= 4 ? t.good : t.raw) || pick(says);
}

/** 每过一轮来问一次（pursuit_sport.ts 的 round） */
function sportRound(x: PursuitCtx): ReturnType<NonNullable<PursuitHooks["round"]>> {
  var s = x.s, c = x.c, p = s.persons![x.role], sport = x.id, way = x.way;
  if (!c.sport || !SPORT_PRIME[sport]) return null;
  var sp = sportOf(p), n = (sp.n[way.id] = (sp.n[way.id] || 0) + 1), m = c.sport.matches[way.id];
  if (x.lv >= 10) sportFlag(p, sport, "ten");
  if (sp.hurt && !sportMind(sport) && --sp.hurt.left <= 0) return { say: sportWell(c, p)! };
  if (!sp.hurt && !sportMind(sport)) {
    var at = sportRisk(s, c, p, sport, way, x.age);
    if (at) {
      sp.scars[at] = (sp.scars[at] || 0) + 1;
      sp.hurt = { at: at, left: c.sport.hurts[at].mend, turn: s.turn };
      lifeAddFlags(p, sp.scars[at] >= 2 ? ["inj_" + at, "sp_hurt", "sp_scar"] : ["inj_" + at, "sp_hurt"]);
      return { stop: c.sport.hurts[at].stop };
    }
  }
  var mine = sportPower(p, sport, x.lv, x.age), made: PursuitMade | null = null;
  if (m && n % (n > SPORT_OFTEN ? m.every * 2 : m.every) === 0) {
    if (m.pair) { // 两个人一头：本事取平均，越合拍越高
      var mate = s.persons![lifeOther(x.role)];
      mine = (mine + sportPower(mate, sport, pursuitLv(mate, sport), x.age)) / 2 + lifeClamp(s.bond.sync / 12, 0, 8);
    }
    made = m.cup ? sportCup(s, c, p, sport, m, way.id, x.age, mine) : sportSingle(s, c, p, sport, m, x.age, mine);
  }
  if (!made && x.duo && !(m && (m.pair || m.cup))) made = sportVersus(s, c, x.role, sport, x.age, way.who === "duo" && sportMind(sport) ? 2 : SPORT_VERSUS); // 坐下来就是为了下这一盘的，勤一点
  if (!made && !m) made = sportDrill(s, c, p, sport, way.id, x.lv, x.age);
  if (!made) made = sportPupil(s, c, p, sport, way.id, x.age, mine) || sportBit(c, p, way.id);
  if (made) return { made: made };
  if (freeRand(s) < echoOdds(pursuitOf(p, sport) ? pursuitOf(p, sport)!.n : 0)) return { echo: true }; // 让一份给当场拼的（pursuit_echo.ts）
  var say = sportTalkOf(s, c, p, x.role, x);
  if (!say) return null;
  sp.said = sp.said.concat([say]).slice(-SPORT_SAID);
  return { say: say };
}

/** 一天过完：伤着的那天不算，往后过一天就好了（一天是好几个月） */
function sportNight(s: LifeState, c: Content) {
  if (!c.sport || !s.persons) return;
  for (var i = 0; i < ROLES.length; i++) {
    var p = s.persons[ROLES[i]];
    if (p.sport && p.sport.hurt && s.turn > p.sport.hurt.turn) sportWell(c, p);
  }
}

/** 停下来过的日子又过了一夜：伤轻一截。在做别的也一样养着 */
function sportDawn(s: LifeState, c: Content) {
  if (!c.sport || !s.persons) return;
  for (var i = 0; i < ROLES.length; i++) {
    var p = s.persons[ROLES[i]];
    if (p.sport && p.sport.hurt && (p.sport.hurt.left -= 4) <= 0) sportWell(c, p);
  }
}

/** 内容修复（save.ts 的 lifeRepair）：已经没有的对手从账上划掉，伤的地方不认识了就当好了 */
function sportRepair(s: LifeState, c: Content, notes: string[]): void {
  for (var i = 0; i < ROLES.length && s.persons; i++) {
    var p = s.persons[ROLES[i]], sp = p && p.sport;
    if (!sp) continue;
    var foes: { [id: string]: SportBook } = {}, gone = 0;
    for (var id in sp.foes) { if (sportFoe(c, id)) foes[id] = sp.foes[id]; else gone++; }
    if (gone) { sp.foes = foes; notes.push("persons." + ROLES[i] + " 的老对手有 " + gone + " 个已不存在，划掉"); }
    if (sp.last && !foes[sp.last]) delete sp.last;
    for (var ks in sp.kids || {}) if (!(c.sport && c.sport.pupils[ks])) delete sp.kids![ks]; // 教到第几个超了内容，就当都教出来了（sportPupil 自己认）
    if (sp.hurt && !(c.sport && c.sport.hurts[sp.hurt.at])) { lifeDropFlags(p, ["inj_" + sp.hurt.at]); delete sp.hurt; }
  }
}
