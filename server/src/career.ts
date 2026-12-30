// 工作（docs/WORK.md）：一个人干哪一行、怎么换、怎么开店、考评、对头、身边三个人的关系。纯函数，掷骰子只用 freeRand。
//
// 手上的活（一轮一轮、升级、业绩）是 pursuit.ts 那一套，内容在 content/pursuits/work.yaml：一行是一样「爱好」，十级就是职位。
// 干哪一行只看身上的标记（主线认的那几个 job_），不另记一份：主线换了工作，这儿跟着换。Person.job 记的是标记装不下的。

interface CareerSide { label: string; text: string; fx: { r?: number; guests?: number; mood?: number; money?: number; xp?: number; perf?: number; spark?: boolean } }
type CareerWho = "boss" | "mate" | "foe";
interface CareerNeed { any: string[]; say: string; money?: number }
interface CareerDef {
  id: string; flags: string[]; all?: boolean; need: CareerNeed; kin: string[]; in: string; out: string;
  people: { boss: string; mate: string; foe: string; /** 你升到几级（跟上司一样大了），上司改叫什么 */ old?: [number, string] };
  review: { name: string; good: string; fair: string; poor: string };
  seat: string[];
  fork: { text: string; lead: { label: string; text: string; ranks: string[] }; hand: { label: string; text: string; ranks: string[] } };
  ways: { lead: string[]; hand: string[] };
  small: { boss: string[]; mate: string[]; foe: string[] };
  days: { name: string; /** 头一年的、下一年的，轮着来 */ in: string[]; good: string[]; fair: string }[];
  beats: { who: CareerWho; lv: number; text: string[]; a: CareerSide; b: CareerSide }[];
  /** 大活：两件，前后各做一件 */
  greats: { name: string; steps: string[]; snag: string; a: { label: string; text: string }; b: { label: string; text: string }; end: string[] }[];
}
interface CareerShop { id: string; name: string; sign: string; need: CareerNeed; cost: number; also?: string; goods: { title: string; text: string }[]; guests: string[]; show?: { line?: string; p?: string; tags: string[]; say: string[] }; grow: { title: string; text: string; cost: number }[]; regulars: { who: string; beats: { text: string[]; a: CareerSide; b: CareerSide }[] }[] }
interface Content { work?: { careers: CareerDef[]; shops: CareerShop[]; pupils: { name: string; in: string; steps: string[]; out: string; back: string }[]; /** 只有停下来干活才打得上的标记 */ gives: string[]; /** 后头的人，各行共用（ahead.yaml），空当场填 */ behind: string[] } }

/** 店里的账。ta：在 TA 店里帮忙，账都记在 TA 那边 */
interface CareerTill {
  k: string; ta?: boolean; goods: number; n: number; guests: number;
  /** 做大了几步；熟客来过几回、各挑了哪样（第几位、第几回 → a / b）；上回有熟客来、上回问要不要做大，是第几轮 */
  grow?: number; got?: { [i: string]: string }; seen?: number; asked?: number;
  /** 这一天来了几位（day 是哪一岁哪一天）；开张以来最多的一天 */
  day?: string; today?: number; best?: number;
  /** 摆进店里的自己的作品（LifeState.works 的 id） */
  hung?: number[];
}

/** 一份工作。换一行就从头来一份（级数记在 Person.pursuits 里，不丢） */
interface CareerJob {
  id: string;
  /** 干了几轮；上回有人来说话、上回考评是第几轮 */
  n: number; beat: number; rev: number;
  /** 这一轮考评攒了几分 */
  perf: number;
  /** 三个人各近到什么份上（0 到 10）；对头的熟练度 */
  r: { boss: number; mate: number; foe: number }; foe: number;
  /** 对头这一阵的劲头（1 平常，大了是憋着劲，小了是泄了气） */
  heat?: number;
  /** 八级那个位置：open 还空着、me 我先坐上的、foe 让对头坐了 */
  seat?: "open" | "me" | "foe";
  /** 来过的那几件，各挑了哪样：a、b */
  got: { [i: string]: string };
  /** 上回有人来请（别的行当、空着的门脸）是第几轮 */
  asked?: number;
  /** 评过几回好、上一回是哪档 */
  stars: number; grade?: string;
  /** 六级那天挑的 */
  path?: "lead" | "hand";
  /** 今天交代的活：哪种做法、干几轮、干了几轮、自由日子里第几天 */
  task?: { way: string; need: number; n: number; day: number; turn: number };
  /** 自己的店 */
  shop?: CareerTill;
  /** 十级以后跟着学的人：清单里第几个、走了几步（0 是刚来）、上一步是第几轮；教出来过几个 */
  pupil?: { i: number; k: number; n: number }; taught?: number;
  /** 上过几天班（day 是最近那天：哪一岁哪一天）；今天是大日子的：清单里第几个、干了几轮、里头几轮是够难的活 */
  work?: number; day?: string; big?: { i: number; n: number; hard: number };
  /** 手上的大活：第几件、做完几步、这一步干了几轮、岔子上挑了哪样；上一件是第几轮做成的（或者回掉的） */
  great?: { i: number; k: number; n: number; pick?: "a" | "b" }; greatAt?: number;
  /** 从前干过哪几行 */
  was?: string[];
}
interface Person { job?: CareerJob; /** 做成过的大活：哪一行、第几件，一件一个 "build0" */ greats?: string[] }

var JOB_AGE = 22;
/** 换一行摘掉的：哪一行的标记、升到的级、没着落的、从前的铺子 */
var JOB_DROPS = ["job_desk", "job_pull", "job_teach", "job_trade", "job_craft", "job_labor", "job_succeed", "job_odd", "mu_pro", "job_cook", "job_news", "job_art", "job_coach", "job_med", "rank1", "rank2", "no_job", "own_stall", "own_shop", "shop_shaky", "shop_closed"];
/** 级数和主线两级对得上的地方：五级是 rank1（二十七岁起），八级是 rank2（三十七岁起）。早一岁让给主线那两道关 */
var JOB_RANKS: { flag: string; lv: number; age: number }[] = [{ flag: "rank1", lv: 5, age: 27 }, { flag: "rank2", lv: 8, age: 37 }];
/** 平常日子上一天班给多少熟练度；没升过级的最多到四级，升过一级的到五级，两级的到八级 */
var JOB_DAY_XP = 9;
/** 考评隔几轮；起步几分，过一轮加几分（干的活比级数低两级以上的只加一点） */
var JOB_REVIEW = 34;
var JOB_PERF = { from: 20, hard: 1.5, easy: 0.6, task: 14, more: 6, good: 82, fair: 52 };
/** 今天交代的活：干几轮；交上去给几倍熟练度 */
var JOB_TASK = 3;
/** 有人来说话至少隔几轮；隔到这么久还没轮上就算等不得的 */
var JOB_BEAT = 10;
var JOB_BEAT_LATE = 20;
/** 店里添一样招牌货要干几轮（一样比一样久）；客人到这些数各记一笔 */
var JOB_GOODS = 12;
/** 做大一步：客人多几成；一位客人留下多少（做大几步多几倍）；隔几轮房东才再来问一回；hang 是摆出一件自己的作品，多来几位；比从前最多的一天多出这么些才算新的 */
var JOB_GROW = { hang: 25, guests: 0.35, take: 0.0015, ask: 45, best: 1.1 };
var JOB_BEST = [" 位，开张以来最多的一天", " 位，找零的硬币都用光了", " 位，门槛擦得发亮", " 位，数了两遍才信"];
/** 熟客隔几轮来一回；隔到这么久还没轮上就算等不得的 */
var JOB_REGULAR = 13;
var JOB_REGULAR_LATE = 22;
var JOB_GUESTS = [100, 300, 1000, 3000, 10000, 30000];
var JOB_GUEST_NAMES = ["第一百位客人", "第三百位客人", "第一千位客人", "第三千位客人", "第一万位客人", "第三万位客人"];
var JOB_GUEST_TEXTS = [
  "你没说破，多给了一点。人家走到门口，回头又看了看招牌。",
  "一个孩子，兜里的钱不够。你说，正好。",
  "你数着呢。门一响，你先站起来了，人家倒吓了一跳。",
  "从前常来的那个孩子，领着自己的孩子来了。",
  "是个问路的。你把人让进来，倒了杯茶。",
  "数到这儿你把本子合上了。往后不数了。",
];

/** 考评得了优，第二回起换着说（头一回用这一行自己写的那句） */
var JOB_AGAIN = ["{人}没看别人的，先看了你一眼。", "又是你。{人}说，这回换个词夸，想了半天没想出来。", "{人}跟新来的说，照着这样干。新来的看了看你的手。", "{人}说，这一回的留着，年底拿出来给人看。", "有人问你怎么干的，你说就这么干的。"];
var JOB_AGAIN_SHOP = ["比上个月又多出一截。你把算盘倒过来，摇了摇，里头一个子儿也没藏。", "{人}来道喜，顺手买走三样，照价给的钱。", "盘到末一格，正好天亮。门外头已经站了一个人。", "账本换了本新的。旧的那本，边都翻毛了。"];
/** 合格的，第二回起换着说 */
var JOB_FAIR = ["跟上回一样。{人}说，再添一件硬的就够了。", "{人}在本子上画了个勾，抬头问，累了吧。", "{人}说，底子有，劲还没使全。", "差一点。{人}拿橡皮擦了擦，又没改。"];
/** 你升上去那天，对头在做什么：早就在那儿的、处得近的、处得远的 */
var JOB_FOE_UP = {
  ahead: ["{人}冲你点了点头，早一步在那儿了", "{人}往边上挪了挪，给你腾了个地方", "{人}说，等你半天了"],
  near: ["{人}头一个过来，跟你握了握手", "{人}往你手里塞了个橘子", "{人}说，下回就轮到我了"],
  far: ["{人}在门口站了站，没进来", "{人}今天走得很晚，灯还亮着", "{人}抬头看了看你，又低头干活去了", "{人}从你身边走过去，走得很快"],
};

/** 考评过后没几天，对头换个劲头：憋着劲的时候两三级一口气赶上来，泄了气就停在那儿 */
var JOB_HEAT = {
  at: 3, up: 1.8, down: 0.45,
  hot: ["{人}这几天来得比谁都早", "{人}把你的名字写在了本子头一页", "{人}中午也不歇了，饭端在手里吃", "{人}看见你，步子快了一截"],
  cold: ["{人}这一阵老看窗户外头", "{人}请了几天假，回来也没说去哪儿了", "{人}叹了口气，把本子合上了", "{人}跟人说，歇一歇再说"],
};
/** 抢位置：几级归谁；从哪一级起算数；十级又空出来 */
var JOB_SEAT = { lv: 8, from: 5, back: 10 };

function careerFind(c: Content, id: string | null | undefined): CareerDef | null {
  var list = c.work && id ? c.work.careers : [];
  for (var i = 0; i < list.length; i++) if (list[i].id === id) return list[i];
  return null;
}

function careerShop(c: Content, id: string | null | undefined): CareerShop | null {
  var list = c.work && id ? c.work.shops : [];
  for (var i = 0; i < list.length; i++) if (list[i].id === id) return list[i];
  return null;
}

/** 这个人这会儿干的是哪一行。没有的写原因：small 还小、study 还在念书或者做学问、none 没着落 */
function careerOf(c: Content, p: Person, age: number): { id: string; why?: "small" | "study" | "none" } {
  if (age < JOB_AGE) return { id: "", why: "small" };
  if (lifeHasFlag(p, "grad") || lifeHasFlag(p, "phd") || lifeHasFlag(p, "job_univ") || lifeHasFlag(p, "job_lab")) return { id: "", why: "study" };
  if ((lifeHasFlag(p, "own_shop") && !lifeHasFlag(p, "shop_closed")) || lifeHasFlag(p, "own_stall")) return { id: "shop" };
  if (lifeHasFlag(p, "no_job")) return { id: "", why: "none" };
  var list = c.work ? c.work.careers : [], got = "";
  for (var i = 0; i < list.length; i++) {
    var k = list[i], on = k.all ? lifeHasAll(p.flags, k.flags) : k.flags.some(function (f) { return lifeHasFlag(p, f); });
    if (on && (!got || k.all)) got = k.id; // 乐团是打零工加一个 mu_pro，比跑车的认得细
  }
  if (!got && lifeHasFlag(p, "left_city") && !lifeHasFlag(p, "came_back")) got = "office"; // 在外地上班的
  return got ? { id: got } : { id: "", why: "none" };
}

function careerNew(c: Content, id: string, was?: CareerJob): CareerJob {
  var j: CareerJob = { id: id, n: 0, beat: 0, rev: 0, perf: JOB_PERF.from, r: { boss: 2, mate: 2, foe: 2 }, foe: 0, got: {}, stars: 0 };
  if (was) j.was = (was.was || []).filter(function (x) { return x !== id && x !== was.id; }).concat([was.id]).slice(-4);
  return j;
}

/** 手上这份工作的账。主线换了工作的，这儿跟着换一份新的 */
function careerJob(s: LifeState, c: Content, role: Role): CareerJob | null {
  var p = s.persons![role], id = careerOf(c, p, lifeAgeAt(s.turn)).id;
  if (!id) return null;
  if (!p.job || p.job.id !== id) {
    p.job = careerNew(c, id, p.job);
    p.job.foe = c.pursuits!.xp[Math.max(0, pursuitLv(p, id) - 1)] * (pursuitLv(p, id) ? 1 : 0.3);
  }
  return p.job;
}

function careerMeets(p: Person, n: CareerNeed): boolean {
  return !n.any.length || n.any.some(function (f) { return lifeHasFlag(p, f); });
}

/** 用得上的那几样爱好里最高的一样 */
function careerKin(c: Content, p: Person, k: CareerDef, shop?: CareerShop | null): { id: string; name: string; lv: number } {
  var ids = k.kin.slice(), best = { id: "", name: "", lv: 0 };
  if (shop) shop.need.any.forEach(function (f) { var m = /^pu_([a-z]+)_\d+$/.exec(f); if (m) ids.push(m[1]); });
  if (shop && /^pl_/.test(shop.need.any[0] || "")) { var line = shop.need.any[0].split("_")[1]; c.pursuits!.list.forEach(function (d) { if (d.line === line) ids.push(d.id); }); }
  ids.forEach(function (id) { var lv = pursuitLv(p, id); if (lv > best.lv) best = { id: id, name: pursuitFind(c, id)!.name, lv: lv }; });
  return best;
}

/** 换不换得了这一行。换不了返回原因 */
function careerCant(s: LifeState, c: Content, role: Role, id: string): string | null {
  var p = s.persons![role], k = careerFind(c, id), age = lifeAgeAt(s.turn), now = careerOf(c, p, age);
  if (!k) return "没有这一行";
  if (now.why === "small") return JOB_AGE + " 岁再说";
  if (now.why === "study") return "还在念书做学问";
  if (now.id === id) return "正干着这一行";
  if (age >= JOB_OFF.age) return "这岁数，不换行了";
  if (!careerMeets(p, k.need)) return k.need.say;
  if (k.need.money && p.money < k.need.money) return k.need.say;
  return null;
}

/** 级数提到至少 lv 级：会别的手艺的人起步高几级，主线升了级的跟上 */
function careerLift(s: LifeState, c: Content, role: Role, id: string, lv: number): LogEntry[] {
  var p = s.persons![role], def = pursuitFind(c, id)!, e = pursuitOf(p, id);
  if (lv <= 0 || pursuitLv(p, id) >= lv) return [];
  return pursuitGain(s, c, role, def, c.pursuits!.xp[lv - 1] - (e ? e.xp : 0), Math.min(9, lv), { xp: 0, s: {}, money: 0 });
}

function careerSwap(s: LifeState, c: Content, role: Role, k: CareerDef, flags: string[], text: string): void {
  var p = s.persons![role], old = p.job, before = careerFind(c, careerOf(c, p, lifeAgeAt(s.turn)).id);
  p.flags = p.flags.filter(function (f) { return JOB_DROPS.indexOf(f) < 0; });
  lifeAddFlags(p, flags.concat(["switched", "wk_moved"]));
  p.job = careerNew(c, k.id, old && old.id !== k.id ? old : undefined);
  if (s.free && s.free.who[role] && pursuitFind(c, s.free.who[role]!.id)!.line === "work") freeStop(s, role);
  var e = lifeEntry(s, "pursuit", (before ? before.out : "") + text);
  e.pursuit = { role: role, id: k.id, name: pursuitFind(c, k.id)!.name };
  s.log.push(e);
}

function careerPay(p: Person, cost: number): void {
  p.money = Math.round((p.money - cost) * 10) / 10;
}

/** 换一行。做不了返回原因 */
function careerHire(s: LifeState, c: Content, role: Role, id: string): string | null {
  var err = careerCant(s, c, role, id), k = careerFind(c, id), p = s.persons![role];
  if (err || !k) return err || "没有这一行";
  if (k.need.money) careerPay(p, k.need.money);
  careerSwap(s, c, role, k, k.all ? k.flags : [k.flags[0]], k.in);
  careerSettle(s, c, role, k, null);
  return null;
}

/** 起步几级：旁的本事带过来的，加上从前干这行练到的；对头照你的起步摆 */
function careerSettle(s: LifeState, c: Content, role: Role, k: CareerDef, shop: CareerShop | null): void {
  var p = s.persons![role], kin = careerKin(c, p, k, shop), head = Math.max(0, Math.min(4, Math.floor((kin.lv - 2) / 2)));
  careerLift(s, c, role, k.id, head);
  p.job!.foe = Math.round((((pursuitOf(p, k.id) || { xp: 0 }).xp) || 6) * 0.9);
  careerRank(s, c, role);
}

/** 主线里做买卖、开店的：门脸有了，还没说卖什么。这时候挂招牌不要本钱。下岗支的摊、人在外地的不算 */
function careerBare(s: LifeState, c: Content, role: Role): boolean {
  var p = s.persons![role];
  if (lifeHasFlag(p, "own_stall") || (lifeHasFlag(p, "left_city") && !lifeHasFlag(p, "came_back"))) return false;
  return !(p.job && p.job.shop) && careerOf(c, p, lifeAgeAt(s.turn)).id === "shop";
}

/** 开得了哪种店。开不了返回原因 */
function careerOpenCant(s: LifeState, c: Content, role: Role, kind: string): string | null {
  var p = s.persons![role], k = careerShop(c, kind), age = lifeAgeAt(s.turn), now = careerOf(c, p, age);
  if (!k) return "没有这样店";
  if (now.why === "small") return JOB_AGE + " 岁再说";
  if (now.why === "study") return "还在念书做学问";
  if (lifeHasFlag(p, "left_city") && !lifeHasFlag(p, "came_back")) return "人在外地，回来再开";
  if (p.job && p.job.shop && now.id === "shop") return p.job.shop.k === kind ? "正开着" : "先守好这一间";
  if (!careerMeets(p, k.need)) return k.need.say;
  if (p.money < k.cost && !careerBare(s, c, role)) return "本钱还差一点";
  return null;
}

/** 招牌：名字的末一个字。两个人守着的是两个字 */
function careerSign(s: LifeState, c: Content, role: Role): string {
  var j = s.persons![role].job, ta = lifeOther(role), tj = s.persons![ta].job;
  if (!j || !j.shop) return "";
  var owner = j.shop.ta ? ta : role, both = j.shop.ta || !!(tj && tj.shop && tj.shop.ta), k = careerShop(c, j.shop.k), tail = function (r: Role) { return s.persons![r].name.slice(-1); };
  return k ? k.sign.replace("{字}", tail(owner) + (both ? tail(lifeOther(owner)) : "")) : "";
}

/** 自己开店：哪一行干着都行。原来做买卖的，升到的级还在 */
function careerOpen(s: LifeState, c: Content, role: Role, kind: string): string | null {
  var err = careerOpenCant(s, c, role, kind), k = careerShop(c, kind), p = s.persons![role], shop = careerFind(c, "shop")!;
  if (err || !k) return err || "没有这样店";
  if (careerBare(s, c, role)) { // 店早就是自己的：干出来的级数、跟人的交情都留着，只是挂上招牌
    var j = careerJob(s, c, role)!, e = lifeEntry(s, "pursuit", "");
    j.shop = { k: k.id, goods: 0, n: 0, guests: 0 };
    p.flags = p.flags.filter(function (f) { return f !== "job_trade"; });
    lifeAddFlags(p, ["own_shop", "wk_open"]);
    e.text = "「" + careerSign(s, c, role) + "」挂上了招牌。";
    e.pursuit = { role: role, id: shop.id, name: pursuitFind(c, shop.id)!.name };
    s.log.push(e);
    return null;
  }
  careerPay(p, k.cost);
  careerSwap(s, c, role, shop, ["own_shop", "wk_open"], "");
  p.job!.shop = { k: k.id, goods: 0, n: 0, guests: 0 };
  s.log[s.log.length - 1].text += "「" + careerSign(s, c, role) + "」开张了。" + shop.in;
  careerSettle(s, c, role, shop, k);
  return null;
}

/** 去 TA 店里一起守着 */
function careerJoin(s: LifeState, c: Content, role: Role): string | null {
  var ta = s.persons![lifeOther(role)], p = s.persons![role], now = careerOf(c, p, lifeAgeAt(s.turn)), t = ta.job, k = t && t.shop && careerShop(c, t.shop.k);
  if (now.why === "small" || now.why === "study") return "这会儿还不行";
  if (!t || !t.shop || !k || t.shop.ta || !ta.alive || careerOf(c, ta, lifeAgeAt(s.turn)).id !== "shop") return "TA 还没有店";
  if (p.job && p.job.shop && now.id === "shop") return "自己的店还开着";
  careerSwap(s, c, role, careerFind(c, "shop")!, ["own_shop", "wk_open", "wk_two"], "");
  lifeAddFlags(ta, ["wk_two"]);
  p.job!.shop = { k: k.id, ta: true, goods: 0, n: 0, guests: 0 };
  s.log[s.log.length - 1].text += "招牌重新写过，两个人的字挨在一起：「" + careerSign(s, c, role) + "」。";
  careerSettle(s, c, role, careerFind(c, "shop")!, k);
  lifeApplyBond(s, c, { close: 3 });
  return null;
}

/** 店里的账记在谁那儿 */
function careerTill(s: LifeState, role: Role): CareerTill | null {
  var j = s.persons![role].job, t = s.persons![lifeOther(role)].job;
  if (!j || !j.shop) return null;
  return j.shop.ta && t && t.shop && !t.shop.ta && t.shop.k === j.shop.k ? t.shop : j.shop;
}

/** 级数够了就把主线那两级打上（工钱、安家、争位子都认它们）；主线先升了的，级数跟上来 */
function careerRank(s: LifeState, c: Content, role: Role): void {
  var p = s.persons![role], age = lifeAgeAt(s.turn), id = careerOf(c, p, age).id;
  if (!id) return;
  for (var i = 0; i < JOB_RANKS.length; i++) {
    var k = JOB_RANKS[i];
    if (lifeHasFlag(p, k.flag)) careerLift(s, c, role, id, k.lv);
    else if (age >= k.age && pursuitLv(p, id) >= k.lv && (!i || lifeHasFlag(p, "rank1"))) lifeAddFlags(p, [k.flag]);
  }
}

/** 职位怎么叫：六级那天挑了路的，八级往上各叫各的 */
function careerTitle(c: Content, p: Person, id: string, lv: number): string {
  var k = careerFind(c, id), def = pursuitFind(c, id), path = p.job && p.job.id === id ? p.job.path : undefined;
  if (!def || lv < 1) return "新来的";
  return (k && path && lv >= 8 && k.fork[path].ranks[lv - 8]) || def.ranks[lv - 1];
}

/** 你升到跟上司一样大了，话里的上司跟着改口：处长改叫老处长 */
function careerCall(k: CareerDef, lv: number, text: string): string {
  var o = k.people.old;
  return o && lv >= o[0] ? text.replace(new RegExp(k.people.boss + "|老?" + k.people.boss.slice(-2), "g"), o[1]) : text;
}

/** 交代下来的活：够得着的里头挑一种，多半是最高那两级的 */
function careerAssign(s: LifeState, c: Content, role: Role, j: CareerJob): void {
  var def = pursuitFind(c, j.id)!, lv = pursuitLv(s.persons![role], j.id), old = j.task && j.task.way;
  var can = def.ways.filter(function (w) { return w.lv <= lv && w.who !== "duo" && w.id !== old && !pursuitCant(s, c, role, def, w); }).sort(function (a, b) { return b.lv - a.lv; }).slice(0, 4);
  if (!can.length) { delete j.task; return; }
  j.task = { way: can[Math.floor(freeRand(s) * can.length)].id, need: JOB_TASK, n: 0, day: s.free!.day, turn: s.turn };
}

function careerSay(s: LifeState, role: Role, text: string): void {
  var f = s.free;
  if (f) f.visit = { n: (f.visit ? f.visit.n : 0) + 1, text: text, role: role };
}

function careerNear(j: CareerJob, who: CareerWho, n: number): void {
  j.r[who] = Math.round(lifeClamp(j.r[who] + n, 0, 10) * 10) / 10;
}

/** 考评：攒的分够哪档。好的给一截熟练度和奖金 */
function careerReviewSay(k: CareerDef, j: CareerJob, g: "good" | "fair" | "poor", again: boolean): string {
  var list = g === "good" ? (j.id === "shop" ? JOB_AGAIN_SHOP : JOB_AGAIN) : JOB_FAIR;
  return !again || g === "poor" || (g === "fair" && j.id === "shop") ? k.review[g] : list[(g === "good" ? j.stars - 1 : Math.floor(j.n / JOB_REVIEW)) % list.length].replace("{人}", k.people.boss);
}

/** 这回考评要攒几分才算优：拿过的优越多，盯得越紧。到第五颗星往后，光埋头干不够，得交一件交代的活 */
function careerGood(j: CareerJob): number {
  return JOB_PERF.good + Math.min(5, j.stars) * JOB_PERF.more - j.r.boss * 1.5;
}

function careerReview(s: LifeState, c: Content, role: Role, k: CareerDef, j: CareerJob, lv: number): PursuitMade {
  var p = s.persons![role], g: "good" | "fair" | "poor" = j.perf >= careerGood(j) ? "good" : j.perf + j.r.boss * 1.5 >= JOB_PERF.fair ? "fair" : "poor";
  var again = g === "good" ? j.stars > 0 : j.grade !== undefined;
  j.grade = g;
  j.rev = j.n;
  j.perf = JOB_PERF.from;
  var out: PursuitMade = { head: k.review.name, rate: g === "good" ? 5 : g === "fair" ? 3 : 1, title: g === "good" ? "优" : g === "fair" ? "合格" : "要改", text: careerCall(k, lv, careerReviewSay(k, j, g, again)), keep: false };
  if (g === "good") {
    j.stars++;
    out.xp = 3;
    out.money = Math.round((1 + lv * 0.4) * 10) / 10;
    lifeApplySelf(p, { mood: 8 });
    careerNear(j, "boss", 1);
    out.flags = ["wk_star"].concat(j.stars >= 3 ? ["wk_star3"] : []);
  } else if (g === "fair") out.xp = 1.3;
  else { lifeApplySelf(p, { mood: -6 }); careerNear(j, "boss", -0.5); }
  return out;
}

/** 店里过一轮：来了几位客人、该不该添一样新的、到没到整数 */
function careerShopRound(s: LifeState, c: Content, role: Role, lv: number): PursuitMade | null {
  var t = careerTill(s, role), k = t && careerShop(c, t.k);
  if (!t || !k) return null;
  careerShopDay(s, c, role, t);
  var was = t.guests, come = Math.round((2 + lv + t.goods * 2) * (1 + (t.grow || 0) * JOB_GROW.guests) * (0.7 + freeRand(s) * 0.6));
  t.n++;
  t.guests += come;
  t.today = (t.today || 0) + come;
  if (t.goods < k.goods.length && t.n >= JOB_GOODS * (t.goods + 1) * (1 + t.goods * 0.25)) {
    var g = k.goods[t.goods++];
    return { head: "店里添了一样", title: g.title, text: g.text, feat: true, xp: 1.6, money: 2 + t.goods * 2, tag: "shop", flags: t.goods >= k.goods.length ? ["wk_goods"] : [] };
  }
  for (var i = 0; i < JOB_GUESTS.length; i++) if (was < JOB_GUESTS[i] && t.guests >= JOB_GUESTS[i]) return { head: "数着呢", title: JOB_GUEST_NAMES[i], text: JOB_GUEST_TEXTS[i], feat: i >= 2, xp: 1.4, money: 1 + i, tag: "shop" };
  return null;
}

/** 摆得进这样店的、守店的人自己做的，挑最好的一件还没摆过的 */
function careerHang(s: LifeState, c: Content, role: Role, t: CareerTill): void {
  var show = careerShop(c, t.k)!.show, hung = t.hung || [], ta = s.persons![lifeOther(role)].job, two = !!(ta && ta.shop && ta.shop.k === t.k && (ta.shop.ta || s.persons![role].job!.shop!.ta));
  if (!show) return;
  var best = (s.works || []).filter(function (w) {
    var d = pursuitFind(c, w.p);
    return (w.by === role || w.with || two) && hung.indexOf(w.id) < 0 && show!.tags.indexOf(w.tag || "") >= 0 && !!d && (!show!.p || show!.p === w.p) && (!show!.line || show!.line === d.line);
  }).sort(function (a, b) { return b.q - a.q || a.id - b.id; })[0];
  if (!best) return;
  t.hung = hung.concat([best.id]);
  t.guests += JOB_GROW.hang;
  t.today = (t.today || 0) + JOB_GROW.hang;
  lifeApplySelf(s.persons![role], { mood: 6 });
  careerSay(s, role, show.say[hung.length % show.say.length].replace("{作品}", best.title.replace(/[《》]/g, "")));
}

/** 换了一天：昨天的账结一结。做得越大，一位客人留下的越多 */
function careerShopDay(s: LifeState, c: Content, role: Role, t: CareerTill): void {
  var day = s.turn + "." + s.free!.day, n = t.today || 0;
  if (t.day === day) return;
  var record = false;
  if (t.day && n) {
    careerPay(s.persons![role], -Math.round(n * JOB_GROW.take * (1 + (t.grow || 0)) * 10) / 10);
    record = n > (t.best || 0) * JOB_GROW.best;
    if (record) {
      if (t.best) careerSay(s, role, "昨天来了 " + n + JOB_BEST[s.free!.day % JOB_BEST.length]);
      t.best = n;
    }
  }
  t.day = day;
  t.today = 0;
  if (!record) careerHang(s, c, role, t);
}

/** 把店做大：下一步是哪样，这会儿办不办得成。办不成返回原因 */
function careerGrowCant(s: LifeState, c: Content, role: Role): string | null {
  var t = careerTill(s, role), k = t && careerShop(c, t.k), g = k && k.grow[t!.grow || 0];
  if (!t || !k || careerOf(c, s.persons![role], lifeAgeAt(s.turn)).id !== "shop") return "还没有店";
  if (!g) return "已经够大了";
  if (t.goods < (t.grow || 0) + 1) return "先添一样招牌货";
  return s.persons![role].money < g.cost ? "钱还差一点" : null;
}

function careerGrow(s: LifeState, c: Content, role: Role): string | null {
  var err = careerGrowCant(s, c, role), t = careerTill(s, role), k = t && careerShop(c, t.k);
  if (err || !t || !k) return err || "还没有店";
  var g = k.grow[t.grow || 0], sign = careerSign(s, c, role);
  careerPay(s.persons![role], g.cost);
  t.grow = (t.grow || 0) + 1;
  lifeApplySelf(s.persons![role], { mood: 10 });
  if (t.grow >= k.grow.length) lifeAddFlags(s.persons![role], ["wk_big"]);
  var e = lifeEntry(s, "pursuit", "「" + sign + "」添了" + g.title + "。" + g.text);
  e.pursuit = { role: role, id: "shop", name: pursuitFind(c, "shop")!.name };
  s.log.push(e);
  careerSay(s, role, g.text);
  return null;
}

/** 对头也在往上走：落下多了赶一赶，领先多了等一等；隔一阵换一回劲头 */
function careerFoe(s: LifeState, c: Content, role: Role, k: CareerDef, j: CareerJob, lv: number): void {
  if (j.n - j.rev === JOB_HEAT.at) {
    var roll = freeRand(s), hot = roll < 0.4, line = hot ? JOB_HEAT.hot : JOB_HEAT.cold;
    j.heat = hot ? JOB_HEAT.up : roll < 0.65 ? JOB_HEAT.down : 1;
    if (j.heat !== 1) careerSay(s, role, line[Math.floor(j.n / JOB_REVIEW) % line.length].replace("{人}", k.people.foe));
  }
  var was = pursuitLevelOf(c, j.foe), xp = 10 * pursuitSteep(c, pursuitFind(c, j.id)!, was) * (0.7 + freeRand(s) * 0.7) * (was < lv - 1 ? 1.5 : was > lv ? 0.35 : 1) * (j.heat || 1);
  j.foe = Math.round(Math.min(j.foe + xp, c.pursuits!.xp[9] - 1) * 10) / 10; // 十级只有一个，对头最多跟到九级
  var now = pursuitLevelOf(c, j.foe);
  if (now <= was || now < 3 || (now === JOB_SEAT.lv && j.seat === "open")) return;
  var name = pursuitFind(c, j.id)!.ranks[now - 1];
  careerSay(s, role, k.people.foe + (now > lv ? "抢先一步：" : ["也赶上来了：", "也到了：", "没落下："][now % 3]) + name);
}

/** 大日子：上几天班轮一个；干几轮算过完；里头几轮够难才算漂亮；那天手快多少 */
var JOB_BIG = { every: 4, need: 8, hard: 6, x: 1.35 };

/** 今天这个大日子是第几年的：0、1 轮着 */
function careerYear(k: CareerDef, j: CareerJob): number {
  return Math.floor((Math.floor((j.work || 0) / JOB_BIG.every) - 1) / k.days.length) % 2;
}

/** 上班的一轮算进日子里。大日子早上说一声，干够了、或者拖到了第二天，给一张 */
function careerBig(s: LifeState, role: Role, k: CareerDef, j: CareerJob, lv: number, way: PursuitWay): PursuitMade | null {
  var day = s.turn + "." + s.free!.day, was = j.big, end = false;
  if (j.day !== day) {
    j.day = day;
    j.work = (j.work || 0) + 1;
    end = !!was;
    if (was) delete j.big;
    if (j.work % JOB_BIG.every === 0) {
      j.big = { i: (j.work / JOB_BIG.every - 1) % k.days.length, n: 0, hard: 0 };
      careerSay(s, role, "今天" + k.days[j.big.i].name + "。" + careerCall(k, lv, k.days[j.big.i].in[careerYear(k, j)]));
    }
  }
  if (j.big) {
    j.big.n++;
    if (way.lv >= lv - 2) j.big.hard++;
    if (j.big.n >= JOB_BIG.need) { was = j.big; end = true; delete j.big; }
  }
  if (!end || !was) return null;
  var d = k.days[was.i], good = was.hard >= JOB_BIG.hard;
  j.perf += good ? JOB_PERF.task : 4;
  if (good) { careerNear(j, "boss", 0.5); careerNear(j, "mate", 0.5); }
  lifeApplySelf(s.persons![role], { mood: good ? 9 : 3 });
  return { head: "大日子", rate: good ? 5 : 3, title: d.name, text: careerCall(k, lv, good ? d.good[careerYear(k, j)] : d.fair), feat: good, keep: false, xp: good ? 3 : 1.5, money: Math.round((good ? 2 + lv * 0.5 : 1) * 10) / 10 };
}

/** 大活：几级来问、第二件要几级；一件五步，头一件和第二件一步各干几轮；隔几轮再问，隔到 late 还没轮上就马上问；岔子出在做完几步的时候 */
var JOB_GREAT = { lv: 7, more: 9, steps: 5, need: [14, 18], rest: 30, late: 45, snag: 2 };
var JOB_GREAT_AT = ["开了头", "有点样子了", "过了一半", "就差末一步"];

/** 这一行里还没做过的大活 */
function careerGreats(s: LifeState, role: Role, k: CareerDef): number[] {
  return k.greats.map(function (_, i) { return i; }).filter(function (i) {
    return (s.persons![role].greats || []).indexOf(k.id + i) < 0;
  });
}

/** 大活过一轮：够数了走一步，五步做成。岔子没人答就照头一样算 */
function careerGreat(s: LifeState, role: Role, k: CareerDef, j: CareerJob, lv: number, way: PursuitWay): PursuitMade | null {
  var g = j.great, def = g && k.greats[g.i];
  if (!g || !def) return null;
  g.n += way.lv >= lv - 3 ? 1 : 0.5;
  if (g.n < careerGreatNeed(s, role, k)) return null;
  g.n = 0;
  g.k++;
  j.perf += 6;
  if (g.k < JOB_GREAT.steps) return { head: def.name, title: JOB_GREAT_AT[g.k - 1], text: def.steps[g.k - 1], keep: false, xp: 1.8 };
  s.persons![role].greats = (s.persons![role].greats || []).concat([k.id + g.i]);
  delete j.great;
  j.greatAt = j.n;
  careerNear(j, "boss", 1);
  careerNear(j, "mate", 1);
  careerNear(j, "foe", 1);
  lifeApplySelf(s.persons![role], { mood: 14 });
  return { head: "大活做成了", rate: 5, title: def.name, text: def.end[g.pick === "b" ? 1 : 0], feat: true, xp: 3, money: 14, tag: "great", flags: s.persons![role].greats!.length > 1 ? ["wk_great", "wk_great2"] : ["wk_great"] };
}

/** 一步要干几轮：头一件短些 */
function careerGreatNeed(s: LifeState, role: Role, k: CareerDef): number {
  return JOB_GREAT.need[careerGreats(s, role, k).length < k.greats.length ? 1 : 0];
}

/** 跟着学的人隔几轮走一步；一个出师了，隔几轮再来下一个 */
var JOB_PUPIL = { step: 13, rest: 9 };

/** 十级以后带人：来一个，四步，出师，再来一个。从前教出来的偶尔捎句话 */
function careerPupil(s: LifeState, c: Content, role: Role, j: CareerJob, lv: number): PursuitMade | null {
  var list = c.work!.pupils, u = j.pupil, at = c.work!.careers.map(function (k) { return k.id; }).indexOf(j.id); // 哪一行头一个来的都不一样
  if (lv < 10 || !list.length) return null;
  if (!u) { j.pupil = { i: ((j.taught || 0) + at) % list.length, k: -1, n: j.n }; return null; }
  if (j.n - u.n < (u.k < 0 ? JOB_PUPIL.rest : JOB_PUPIL.step)) {
    if (u.k === 1 && j.taught && j.n - u.n === 6) careerSay(s, role, list[(u.i + list.length - 1) % list.length].back);
    return null;
  }
  var who = list[u.i % list.length];
  u.n = j.n;
  u.k++;
  if (u.k === 0) return { head: "来了个跟着学的", title: who.name, text: who.in, keep: false };
  if (u.k <= who.steps.length) return { head: "跟着你学，" + ["头一步", "第二步", "第三步", "末一步"][u.k - 1], title: who.name, text: who.steps[u.k - 1], keep: false, xp: 1.4 };
  j.taught = (j.taught || 0) + 1;
  j.pupil = { i: (j.taught + at) % list.length, k: -1, n: j.n };
  lifeApplySelf(s.persons![role], { mood: 8 });
  return { head: "出师了", title: who.name, text: who.out, feat: true, keep: false, xp: 2.5, money: 6, flags: ["wk_taught"] };
}

/** 八级那个位置只有一个，谁先到归谁。让对头坐了的，十级那天又空出来 */
function careerSeat(s: LifeState, c: Content, role: Role, k: CareerDef, j: CareerJob, lv: number): PursuitMade | null {
  var foe = pursuitLevelOf(c, j.foe);
  if (!j.seat && lv >= JOB_SEAT.from && lv < JOB_SEAT.lv && foe < JOB_SEAT.lv) {
    j.seat = "open";
    careerSay(s, role, k.seat[0] + "空着，" + k.people.foe + "也在看");
  } else if (j.seat === "open" && lv >= JOB_SEAT.lv) {
    j.seat = "me";
    lifeApplySelf(s.persons![role], { mood: 10 });
    return { head: "先坐上了", title: k.seat[0], text: k.seat[1], feat: true, keep: false, xp: 2.5, money: 5 };
  } else if (j.seat === "open" && foe >= JOB_SEAT.lv) {
    j.seat = "foe";
    lifeApplySelf(s.persons![role], { mood: -5 });
    careerNear(j, "mate", 1);
    return { head: "慢了一步", title: k.seat[0], text: k.seat[2], keep: false, xp: 1.5 };
  } else if (j.seat === "foe" && lv >= JOB_SEAT.back) {
    j.seat = "me";
    lifeApplySelf(s.persons![role], { mood: 10 });
    return { head: "轮到你了", title: k.seat[0], text: k.seat[3], feat: true, keep: false, xp: 2, money: 5 };
  }
  return null;
}
