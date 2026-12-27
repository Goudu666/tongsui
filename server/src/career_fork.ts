// 六级那天挑的两条路，往后过成两样（docs/WORK.md 第 3b 节，内容在 content/forks.yaml）。纯函数，掷骰子只用 freeRand。
//   带人的（lead）：手底下三个人，隔几轮派一个出去，办得好不好都长本事；点了名的长得快。出挑了，别处来要，放不放你定。
//   磨手艺的（hand）：别人做不了的难题一件一件送上门。成不成看级数，没成的过一阵再来，下回把握大些；拉上对头一起，更稳，功劳对半。
// 带出来的人、做成的难题记在 Person.did，换了行当再回来还在。

interface CareerDef { /** [叫什么, 来的那天, 长了本事, 出挑那天] */ crew: string[][]; /** [叫什么, 送来时说的, 这回没成, 做成了] */ hard: string[][]; /** 六十岁退下来：末一天，往后四回。{人} 是接班的 */ off: string[] }
interface CareerCrew {
  /** 三个人各攒了几分；各有几轮没派出去 */
  pts: number[]; idle: number[];
  /** 点了名多教教的；上回派人是第几轮、派了几回；刚发生的那句 */
  pick?: number; at: number; n: number; say?: string;
}
interface CareerHard {
  /** 上一件是第几轮了结的；手上这件干了几轮；试过几回；拉上对头了 */
  at: number; on?: number; tries: number; with?: boolean; say?: string;
}
interface CareerJob { crew?: CareerCrew; hard?: CareerHard }
interface Person { /** 两条路上的：做成的难题 "build.h0"、出挑的人 "build.c1"、放走的人 "build.g1" */ did?: string[] }

/** 隔几轮派一个；到几分长了本事、到几分出挑；办好了、办砸了、点了名各加几分；几轮没派就念叨一句；一个人长一截，大伙快多少 */
var JOB_CREW = { every: 7, grow: 4, out: 10, good: 2, bad: 1, pick: 1, idle: 26, x: 0.04 };
/** 头一件隔几轮来、往后隔几轮、没成的隔几轮再来；一件干几轮；各要几级；头一回的把握，多一级、多试一回、拉上对头各加多少 */
var JOB_HARD = { first: 10, every: 22, again: 14, work: 9, lv: [6, 7, 8, 9], p: 0.42, up: 0.1, tries: 0.24, foe: 0.24 };

var CREW_GOOD = ["{人}回来了，步子轻得很，先喝了一大杯水", "{人}办得比交代的还多出一点", "那边捎话来，下回还要{人}", "{人}干完了，在门口站着等你看", "{人}回来没说话，把活往你跟前一推", "{人}一路小跑回来的，鞋带都散了", "{人}把干完的数给你听，数到一半笑了", "{人}说办好了，说得挺轻，耳朵是红的", "有人在外头夸{人}，{人}装没听见", "{人}多跑了一趟，把人家的也捎上了", "{人}没等你问，先把经过说了一遍"];
var CREW_BAD = ["{人}站在门口没进来。你倒了杯水端过去", "{人}办砸了一半，你陪着补到天黑", "{人}说，再来一回。你说，行", "那边没说什么，{人}自己念叨了一路", "{人}忘带了一样，来回跑了三趟", "{人}把哪儿错了写在手心上，给你看", "{人}中午没吃饭，你给留了一份"];
var CREW_IDLE = ["{人}好些天没派出去，把桌子擦了两遍", "{人}老往你这边看", "{人}把鞋带系好，又解开了"];

function careerDid(p: Person, key: string): boolean {
  return (p.did || []).indexOf(key) >= 0;
}

function careerDo(p: Person, key: string): void {
  if (!careerDid(p, key)) p.did = (p.did || []).concat([key]);
}

/** 手底下的人这会儿的样子：0 刚来、1 长了本事、2 出挑了、3 放走了 */
function careerCrewAt(p: Person, id: string, w: CareerCrew, i: number): number {
  return careerDid(p, id + ".g" + i) ? 3 : careerDid(p, id + ".c" + i) ? 2 : (w.pts[i] || 0) >= JOB_CREW.grow ? 1 : 0;
}

/** 还在长的那几个 */
function careerCrewLeft(p: Person, id: string, w: CareerCrew): number[] {
  return [0, 1, 2].filter(function (i) { return careerCrewAt(p, id, w, i) < 2; });
}

/** 做成了几件难题，也就是轮到第几件 */
function careerHardDone(p: Person, k: CareerDef): number {
  return k.hard.filter(function (_, i) { return careerDid(p, k.id + ".h" + i); }).length;
}

/** 带人的过一轮：到点了派一个出去。点了名的，两回里有一回是 TA；没点名的派歇得最久的 */
function careerCrew(s: LifeState, role: Role, k: CareerDef, j: CareerJob): PursuitMade | null {
  var p = s.persons![role], w = j.crew;
  if (j.path !== "lead") return null;
  if (!w) {
    j.crew = { pts: [0, 0, 0], idle: [2, 1, 0], at: j.n, n: 0 };
    return { head: "手底下有人了", title: k.crew.map(function (x) { return x[0]; }).join("、"), text: k.crew[0][1], keep: false };
  }
  for (var i = 0; i < 3; i++) w.idle[i]++;
  var left = careerCrewLeft(p, k.id, w);
  if (!left.length) return null;
  if (j.n - w.at < JOB_CREW.every) {
    // 头几轮把另外两位也介绍了；闲久了的念叨一句
    if (!w.n && j.n - w.at < 5 && (j.n - w.at) % 2 === 0) careerSay(s, role, k.crew[(j.n - w.at) / 2][1]);
    else if (j.n - w.at === 3) {
      var bored = left.filter(function (x) { return w!.idle[x] >= JOB_CREW.idle; })[0];
      if (bored !== undefined) careerSay(s, role, CREW_IDLE[w.n % CREW_IDLE.length].replace("{人}", k.crew[bored][0]));
    }
    return null;
  }
  var named = w.pick !== undefined && left.indexOf(w.pick) >= 0, go = named && w.n % 2 === 0 ? w.pick! : left.slice().sort(function (a, b) { return w!.idle[b] - w!.idle[a]; })[0];
  var was = careerCrewAt(p, k.id, w, go), good = freeRand(s) < 0.45 + was * 0.2 + (w.pick === go ? 0.1 : 0), name = k.crew[go][0];
  w.at = j.n;
  w.n++;
  w.idle[go] = 0;
  w.pts[go] += (good ? JOB_CREW.good : JOB_CREW.bad) + (w.pick === go ? JOB_CREW.pick : 0);
  j.perf += good ? 4 : 1;
  if (w.pts[go] >= JOB_CREW.out) {
    careerDo(p, k.id + ".c" + go);
    if (w.pick === go) delete w.pick;
    w.say = k.crew[go][3];
    lifeApplySelf(p, { mood: 10 });
    var all = [0, 1, 2].every(function (x) { return careerDid(p, k.id + ".c" + x); });
    return { head: all ? "三个人都出挑了" : "手底下的人出挑了", title: name, text: k.crew[go][3], feat: true, keep: false, xp: 2.5, money: 5, flags: all ? ["wk_crew"] : [] };
  }
  if (!was && w.pts[go] >= JOB_CREW.grow) {
    w.say = k.crew[go][2];
    return { head: "手底下的人长了本事", title: name, text: k.crew[go][2], keep: false, xp: 1.6 };
  }
  var line = good ? CREW_GOOD : CREW_BAD;
  w.say = line[(w.pts[go] + go) % line.length].replace("{人}", name) + "。";
  careerSay(s, role, w.say.slice(0, -1));
  if (good) lifeApplySelf(p, { mood: 3 });
  return null;
}

/** 出挑了还没定去留的 */
function careerCrewAsk(s: LifeState, role: Role, k: CareerDef, j: CareerJob): FreeAskDef | null {
  var p = s.persons![role], who = !j.crew ? undefined : [0, 1, 2].filter(function (i) { return careerDid(p, k.id + ".c" + i) && !careerDid(p, k.id + ".g" + i) && !careerDid(p, k.id + ".s" + i); })[0];
  if (who === undefined) return null;
  var name = k.crew[who][0];
  return { id: JOB_ASK + "let" + who, who: k.people.mate, text: "别处听说了" + name + "，想来要人。放不放？", options: [{ label: "放", text: "送到路口，" + name + "回头挥了三回手。", xp: 20, mood: 8 }, { label: "留下", text: name + "听说了，说，本来也没想走。", mood: 10 }] };
}

/** 手底下有人，大伙一起快：长了本事的算一截，出挑的算两截，放走的不算 */
function careerCrewX(p: Person, k: CareerDef, j: CareerJob): number {
  var w = j.crew;
  return !w ? 1 : 1 + JOB_CREW.x * [0, 1, 2].reduce(function (n, i) { var at = careerCrewAt(p, k.id, w!, i); return n + (at === 3 ? 0 : at); }, 0);
}

/** 这会儿有几成把握 */
function careerHardOdds(j: CareerJob, i: number, lv: number): number {
  var h = j.hard!;
  return Math.min(0.96, Math.max(0.1, JOB_HARD.p + (lv - JOB_HARD.lv[i]) * JOB_HARD.up + h.tries * JOB_HARD.tries + (h.with ? JOB_HARD.foe : 0)));
}

/** 磨手艺的过一轮：难题送上门，干够几轮见分晓 */
function careerHard(s: LifeState, role: Role, k: CareerDef, j: CareerJob, lv: number, way: PursuitWay): PursuitMade | null {
  var p = s.persons![role], h = j.hard, i = careerHardDone(p, k), def = k.hard[i];
  if (j.path !== "hand" || !def) return null;
  if (!h) { h = j.hard = { at: j.n + JOB_HARD.first - JOB_HARD.every, tries: 0 }; return null; }
  if (h.on === undefined) {
    if (lv < JOB_HARD.lv[i] || j.n - h.at < (h.tries ? JOB_HARD.again : JOB_HARD.every)) return null;
    h.on = 0;
    h.say = def[1];
    return { head: h.tries ? "上回没成的，又来了" : "难题送上门了", title: def[0], text: def[1], keep: false };
  }
  h.on += way.lv >= lv - 3 ? 1 : 0.5;
  if (h.on < JOB_HARD.work) return null;
  var won = freeRand(s) < careerHardOdds(j, i, lv), both = !!h.with;
  h.at = j.n;
  delete h.on;
  delete h.with;
  if (!won) {
    h.tries++;
    h.say = def[2];
    return { head: "这回没成", title: def[0], text: def[2], keep: false, xp: 1.8 };
  }
  h.tries = 0;
  h.say = def[3];
  careerDo(p, k.id + ".h" + i);
  careerNear(j, "boss", 0.5);
  if (both) careerNear(j, "foe", 1.5);
  lifeApplySelf(p, { mood: 12 });
  return { head: both ? "跟" + k.people.foe + "一块做成的" : "别人做不了的，做成了", rate: 5, title: def[0], text: def[3], feat: true, xp: both ? 2.2 : 3, money: both ? 5 : 10, tag: "hard", flags: i === k.hard.length - 1 ? ["wk_hard"] : [] };
}

/** 页上点一下：带人的点名多教谁（再点一下算了），磨手艺的拉不拉上对头 */
function careerForkHear(s: LifeState, c: Content, role: Role, body: any): string | null {
  var j = careerJob(s, c, role), k = j && careerFind(c, j.id), w = j && j.crew, h = j && j.hard;
  if (!j || !k) return "先找份工作";
  if (typeof body.teach === "number") {
    if (!w || careerCrewLeft(s.persons![role], k.id, w).indexOf(body.teach) < 0) return "这会儿不用教";
    if (w.pick === body.teach) delete w.pick; else w.pick = body.teach;
    return null;
  }
  if (!h || h.on === undefined) return "手上没有难题";
  if (h.with) delete h.with; else h.with = true;
  return null;
}

/** 给客户端的：名字和长话在内容里，这儿只发数 */
function careerForkSee(s: LifeState, role: Role, k: CareerDef, j: CareerJob, lv: number, out: any): void {
  var p = s.persons![role], w = j.crew, h = j.hard, i = careerHardDone(p, k);
  if (j.path === "lead" && w) {
    out.crew = { at: [0, 1, 2].map(function (x) { return careerCrewAt(p, k.id, w!, x); }), pts: w.pts.map(function (n) { return Math.min(100, Math.round((n / JOB_CREW.out) * 100)); }), go: Math.max(0, JOB_CREW.every - (j.n - w.at)) };
    if (w.pick !== undefined) out.crew.pick = w.pick;
    if (w.say) out.crew.say = w.say;
  }
  if (j.path === "hand" && h) {
    out.hard = { i: i, tries: h.tries };
    if (h.say) out.hard.say = h.say;
    if (h.on !== undefined) { out.hard.pct = Math.round((h.on / JOB_HARD.work) * 100); out.hard.odds = Math.round(careerHardOdds(j, i, lv) * 10); }
    else if (i < k.hard.length) { if (lv < JOB_HARD.lv[i]) out.hard.lv = JOB_HARD.lv[i]; else out.hard.wait = Math.max(1, (h.tries ? JOB_HARD.again : JOB_HARD.every) - (j.n - h.at)); }
    if (h.with) out.hard.both = true;
  }
}

/** 跟上司一样大了，话里改口 */
function careerForkCall(k: CareerDef, lv: number, m: PursuitMade): PursuitMade {
  m.text = careerCall(k, lv, m.text);
  return m;
}

// ---------- 六十岁以后 ----------
interface CareerJob { /** 退下来了：第几轮退的、接班的叫什么、往后的日子过到第几回 */ off?: { n: number; who: string; k: number } }

/** 退下来以后隔几轮有一回；三级以上才算有份工可退 */
var JOB_OFF = { age: 60, lv: 3, every: 13 };
var JOB_OFF_AT = ["有人还记得", "又过了些日子", "路上碰见的", "这一行的事"];
/** 退下来以后，屋里飘过去的 */
var JOB_OFF_SAY = ["{人}看见你来，先把椅子让出来", "{人}干到一半，回头看了你一眼", "新来的悄悄问{人}，那是谁", "有人喊了声师傅，你跟{人}一块儿回了头", "{人}给你倒了杯茶，茶叶放多了", "你伸手去够从前搁东西的地方，{人}没挪过"];

/** 接班的：带出来还在身边的，再是带过的，再是教出来的，都没有就是新来的 */
function careerHeir(s: LifeState, c: Content, role: Role, k: CareerDef, j: CareerJob): string {
  var p = s.persons![role], w = j.crew, own = [0, 1, 2].filter(function (i) { return careerDid(p, k.id + ".c" + i) && !careerDid(p, k.id + ".g" + i); });
  if (own.length) return k.crew[own[0]][0];
  if (w) { var top = [0, 1, 2].filter(function (i) { return !careerDid(p, k.id + ".g" + i); }).sort(function (a, b) { return w!.pts[b] - w!.pts[a]; }); if (top.length) return k.crew[top[0]][0]; }
  if (j.taught && j.pupil) return c.work!.pupils[(j.pupil.i + c.work!.pupils.length - 1) % c.work!.pupils.length].name;
  return k.crew[2][0];
}

/** 六十岁起过一轮：头一轮是退下来那天，往后隔一阵一回。没有考评、没有对头、没人派活 */
function careerOff(s: LifeState, c: Content, role: Role, k: CareerDef, j: CareerJob, lv: number): PursuitMade | null {
  if (!j.off) {
    if (lifeAgeAt(s.turn) < JOB_OFF.age || lv < JOB_OFF.lv) return null;
    j.off = { n: j.n, who: careerHeir(s, c, role, k, j), k: 0 };
    delete j.task;
    delete j.big;
    lifeApplySelf(s.persons![role], { mood: 8 });
    return { head: "退下来那天", title: careerTitle(c, s.persons![role], k.id, lv), text: k.off[0].replace("{人}", j.off.who), feat: true, keep: false, xp: 2, money: 6, flags: ["wk_off"] };
  }
  if (j.off.k >= k.off.length - 1 || j.n - j.off.n < JOB_OFF.every) return null;
  j.off.n = j.n;
  j.off.k++;
  lifeApplySelf(s.persons![role], { mood: 8 });
  return { head: "退下来以后", title: JOB_OFF_AT[j.off.k - 1], text: k.off[j.off.k].split("{人}").join(j.off.who), feat: j.off.k === k.off.length - 1, keep: false, xp: 2 };
}

// ---------- 干活碰上的老熟人（docs/WORK.md 第 3d 节，内容在 content/known.yaml） ----------
interface CareerDef { known: { who: string; says: string[] }[] }
interface CareerJob { /** 上回碰上老熟人是第几轮 */ met?: number }
interface Person { /** 老熟人："med0" 来过几回、头一回那年你几岁。换了行当再回来还认得 */ known?: { [key: string]: number[] } }

/** 头一回要干几轮、往后隔几轮；第几回要离头一回几年 */
var JOB_KNOWN = { first: 16, every: 20, years: [0, 0, 4, 12, 24] };
var JOB_KNOWN_AT = ["头一回见", "又来了", "隔了几年", "好些年没见", "还记得"];

/** 过一轮：到日子的来一位，来得少的先来 */
function careerKnown(s: LifeState, role: Role, k: CareerDef, j: CareerJob): PursuitMade | null {
  var p = s.persons![role], age = lifeAgeAt(s.turn), all = p.known || {};
  if (j.n - (j.met || 0) < (j.met ? JOB_KNOWN.every : JOB_KNOWN.first)) return null;
  var due = [0, 1].filter(function (i) {
    var x = all[k.id + i];
    return !x || (x[0] < JOB_KNOWN.years.length && age - x[1] >= JOB_KNOWN.years[x[0]]);
  }).sort(function (a, b) { return (all[k.id + a] || [0])[0] - (all[k.id + b] || [0])[0]; });
  if (!due.length) return null;
  var key = k.id + due[0], was = all[key] || [0, age], next: { [key: string]: number[] } = {};
  for (var o in all) next[o] = all[o];
  next[key] = [was[0] + 1, was[1]];
  p.known = next;
  j.met = j.n;
  lifeApplySelf(p, { mood: 6 });
  return { head: JOB_KNOWN_AT[was[0]], title: k.known[due[0]].who, text: k.known[due[0]].says[was[0]], feat: was[0] === JOB_KNOWN.years.length - 1, keep: false, xp: 1.6 };
}

/** 履历那页看的：哪一行的第几位，来过几回 */
function careerKnownSee(p: Person): (string | number)[][] {
  var all = p.known || {};
  return Object.keys(all).map(function (o) { return [o.slice(0, -1), +o.slice(-1), all[o][0]]; });
}

/** 读旧档：没有了的那行，老熟人也摘掉 */
function careerKnownFix(c: Content, all: { [key: string]: number[] }): { [key: string]: number[] } {
  var out: { [key: string]: number[] } = {};
  for (var o in all) if (careerFind(c, o.slice(0, -1))) out[o] = all[o];
  return out;
}
