// 自由日子里的工作（docs/WORK.md）：身边的人来说话、换一行、开店、盼头。钩子见 parts.ts 的 LifePart；账和规则在 career.ts，过一轮在 pursuit_job.ts。

var JOB_ASK = "wk_";

/** 该轮到哪几件：每个人各自的下一件，级数到了、隔得够久 */
function careerBeats(s: LifeState, c: Content, role: Role, k: CareerDef, j: CareerJob): { i: number; who: CareerWho }[] {
  var lv = pursuitLv(s.persons![role], j.id), seen: { [w: string]: boolean } = {}, out: { i: number; who: CareerWho }[] = [];
  if (j.n - j.beat < (j.beat ? JOB_BEAT : 4)) return out;
  for (var i = 0; i < k.beats.length; i++) {
    var b = k.beats[i];
    if (j.got[i] || seen[b.who]) continue;
    seen[b.who] = true;
    if (b.lv <= lv) out.push({ i: i, who: b.who });
  }
  return out;
}

/** 同一个人上回来，挑的是哪样 */
function careerLast(k: CareerDef, j: CareerJob, i: number): string {
  for (var n = i - 1; n >= 0; n--) if (k.beats[n].who === k.beats[i].who && j.got[n]) return j.got[n];
  return "a";
}

function careerFx(o: CareerSide): FreeAskOption {
  var out: FreeAskOption = { label: o.label, text: o.text };
  if (o.fx.mood) out.mood = o.fx.mood;
  if (o.fx.money) out.money = o.fx.money;
  if (o.fx.xp) out.xp = o.fx.xp;
  if (o.fx.spark) out.spark = true;
  return out;
}

/** 店里有人来问：熟客轮着来，第二回起说的是上回那件；钱够了，房东来说隔壁空了。做店里的活、做老手艺都算守着 */
function careerShopAsks(s: LifeState, c: Content, role: Role): FreeAskDef[] {
  var d = s.free && s.free.who[role], t = careerTill(s, role), k = t && careerShop(c, t.k), out: FreeAskDef[] = [];
  if (!d || d.self || !t || !k || (d.id !== "shop" && d.id !== k.also) || careerOf(c, s.persons![role], lifeAgeAt(s.turn)).id !== "shop") return out;
  var got = t.got || {}, g = k.grow[t.grow || 0];
  if (t.n - (t.seen || 0) >= JOB_REGULAR) {
    for (var b = 0; b < 3 && !out.length; b++) for (var i = 0; i < k.regulars.length && !out.length; i++) {
      if (got[i + "_" + b]) continue;
      var r = k.regulars[i], x = r.beats[b];
      out.push({ id: JOB_ASK + "r" + i + "_" + b, now: t.n - (t.seen || 0) >= JOB_REGULAR_LATE, who: r.who, text: x.text[b && got[i + "_" + (b - 1)] === "b" && x.text.length > 1 ? 1 : 0], options: [careerFx(x.a), careerFx(x.b)] });
    }
  }
  if (g && t.n - (t.asked || 0) >= JOB_GROW.ask && !careerGrowCant(s, c, role)) {
    out.push({ id: JOB_ASK + "grow", who: "房东", text: "店里挤得转不开身。" + g.title + "，办不办？", options: [{ label: "办", text: g.text, money: -g.cost }, { label: "再等等", text: "先把货架擦了一遍。", xp: 6 }] });
  }
  return out;
}

/** 主线里开的店还没招牌：问卖什么。会什么就先提什么，小卖部总在末一个 */
function careerKindAsk(s: LifeState, c: Content, role: Role, k: CareerDef): FreeAskDef | null {
  if (!careerBare(s, c, role)) return null;
  var may = c.work!.shops.filter(function (x) { return !careerOpenCant(s, c, role, x.id); }), own = may.filter(function (x) { return x.need.any.length > 0; }).slice(0, 2);
  var list = own.concat(may.filter(function (x) { return !x.need.any.length; }).slice(0, 1));
  if (!list.length) return null;
  var options: FreeAskOption[] = list.map(function (x) { return { label: x.name, text: "招牌挂上去，你退到街对面看了看。", mood: 6 }; });
  if (list.length < 2) options.push({ label: "先空着", text: "门头上还是一块白木板。" });
  return { id: JOB_ASK + "kind_" + list.map(function (x) { return x.id; }).join("_"), now: true, who: k.people.boss, text: "门脸有了，招牌还空着。往后卖什么？", options: options };
}

/** 记下这一回挑了哪样（整条重新赋值，goja 不许往共享的对象里加键） */
function careerGot(j: CareerJob, key: string, pick: string): void {
  var got: { [i: string]: string } = {};
  for (var x in j.got) got[x] = j.got[x];
  got[key] = pick;
  j.got = got;
}

/** 手上正干着自己这一行的 */
function careerAt(s: LifeState, c: Content, role: Role): { j: CareerJob; k: CareerDef } | null {
  var d = s.free && s.free.who[role], j = d && !d.self ? careerJob(s, c, role) : null, k = j && careerFind(c, j.id);
  return j && k && d!.id === j.id ? { j: j, k: k } : null;
}

/** 最近的那个盼头：够格开、还没开的店里最省钱的 */
function careerDream(c: Content, p: Person): CareerShop | null {
  var list = (c.work ? c.work.shops : []).filter(function (k) { return k.need.any.length && careerMeets(p, k.need); });
  return list.sort(function (a, b) { return a.cost - b.cost; })[0] || null;
}

function careerSee(s: LifeState, c: Content, role: Role): any {
  var p = s.persons![role], now = careerOf(c, p, lifeAgeAt(s.turn)), j = p.job && p.job.id === now.id ? p.job : null, k = careerFind(c, now.id);
  if (!k) {
    var idle: any = { why: now.why };
    if (p.greats) idle.done = p.greats;
    if (p.known) idle.known = careerKnownSee(p);
    return idle;
  }
  var lv = pursuitLv(p, now.id), out: any = { id: now.id, lv: lv, title: careerTitle(c, p, now.id, lv) };
  if (p.greats) out.done = p.greats;
  if (p.known) out.known = careerKnownSee(p);
  if (careerBare(s, c, role)) out.bare = true;
  if (!j) return out;
  out.r = [Math.round(j.r.boss), Math.round(j.r.mate), Math.round(j.r.foe)];
  out.foe = pursuitLevelOf(c, j.foe);
  out.rev = Math.max(0, JOB_REVIEW - (j.n - j.rev));
  out.perf = Math.min(100, Math.round((j.perf / careerGood(j)) * 100));
  if (j.stars) out.stars = j.stars;
  if (j.grade) out.grade = j.grade;
  if (j.path) out.path = j.path;
  if (j.heat && j.heat > 1) out.hot = true;
  var days = j.work || 0;
  out.big = j.big ? [k.days[j.big.i].name, 0, JOB_BIG.need - j.big.n] : [k.days[Math.floor(days / JOB_BIG.every) % k.days.length].name, JOB_BIG.every - (days % JOB_BIG.every)];
  if (j.seat) out.seat = j.seat;
  if (j.pupil && j.pupil.k >= 0) out.pupil = [c.work!.pupils[j.pupil.i % c.work!.pupils.length].name, j.pupil.k];
  if (j.taught) out.taught = j.taught;
  if (j.great && k.greats[j.great.i]) out.great = [k.greats[j.great.i].name, j.great.k, Math.floor(j.great.n), careerGreatNeed(s, role, k), j.great.k ? k.greats[j.great.i].steps[j.great.k - 1] : ""];
  if (j.off) { out.off = [j.off.who, j.off.k]; ["rev", "perf", "big", "seat", "hot", "foe"].forEach(function (x) { delete out[x]; }); }
  careerForkSee(s, role, k, j, lv, out);
  var ahead = careerAheadSee(p, k, lv);
  if (ahead) out.ahead = ahead;
  if (j.task && s.free && j.task.turn === s.turn && j.task.day === s.free.day) out.task = [j.task.way, j.task.n, j.task.need];
  var t = careerTill(s, role);
  if (t) {
    out.shop = { k: t.k, sign: careerSign(s, c, role), goods: t.goods, guests: t.guests, ta: !!(j.shop && j.shop.ta), grow: t.grow || 0, today: t.today || 0, best: t.best || 0, cant: careerGrowCant(s, c, role) || "" };
    out.shop.hung = (t.hung || []).slice(-3).map(function (id) { var w = (s.works || []).filter(function (x) { return x.id === id; })[0]; return w ? w.title.replace(/[《》]/g, "") : ""; }).filter(function (x) { return !!x; });
    out.shop.met = careerShop(c, t.k)!.regulars.map(function (_, i) { return [0, 1, 2].filter(function (b) { return !!(t!.got && t!.got[i + "_" + b]); }).length; });
  }
  return out;
}

/** 干出点名堂以后，有人来请：旁的本事够得着的那一行（没去过、没回绝过的里头底子最厚的），够本钱的那种店。隔这么多轮才来一回 */
var JOB_AIM_XP = 11; // 一轮大约长多少熟练度，盼头里拿来估还要几轮
var JOB_OFFER = { gap: 40, lv: 4, kin: 5, shop: 5 };

function careerOffer(s: LifeState, c: Content, role: Role, j: CareerJob, lv: number): FreeAskDef | null {
  var p = s.persons![role], best: CareerDef | null = null, top = JOB_OFFER.kin - 1, dream = careerDream(c, p);
  if (j.shop || lv < JOB_OFFER.lv || j.n - (j.asked || 0) < JOB_OFFER.gap) return null;
  if (dream && lv >= JOB_OFFER.shop && !j.got["let_" + dream.id] && !careerOpenCant(s, c, role, dream.id)) {
    return { id: JOB_ASK + "let_" + dream.id, who: "房东", text: "街上空出来一间门脸，开" + dream.name + "正好。租不租？", options: [{ label: "租，开" + dream.name, text: "钥匙给了你。墙上还留着上一家的钉子。", money: -dream.cost }, { label: "再攒攒", text: "你隔着玻璃往里看了看，把手印擦了。", xp: 6 }] };
  }
  c.work!.careers.forEach(function (k) {
    if (k.id === j.id || k.id === "shop" || j.got["go_" + k.id] || (j.was || []).indexOf(k.id) >= 0 || !careerMeets(p, k.need) || k.need.money) return;
    var kin = careerKin(c, p, k, null).lv;
    if (kin > top) { top = kin; best = k; }
  });
  var to = best as CareerDef | null;
  if (!to || !j.stars) return null;
  var here = careerFind(c, j.id)!;
  return { id: JOB_ASK + "go_" + to.id, who: to.people.mate, text: to.people.mate + "托人捎话：" + pursuitFind(c, to.id)!.name + "缺人，来不来？", options: [{ label: "去那边干", text: to.in }, { label: "这儿挺好", text: here.people.boss + "听说了，什么也没说，给你换了把好椅子。", mood: 4 }] };
}

/** "build0" 是哪一件 */
function careerGreatOf(c: Content, x: string): { name: string } | undefined {
  var k = careerFind(c, x.slice(0, -1));
  return k ? k.greats[Number(x.slice(-1))] : undefined;
}

/** 大活：来问接哪一件；做到一半出个岔子 */
function careerGreatAsk(s: LifeState, role: Role, k: CareerDef, j: CareerJob, lv: number): FreeAskDef | null {
  var g = j.great, boss = k.id === "shop" ? k.people.mate : k.people.boss;
  if (g) {
    var def = k.greats[g.i];
    return def && g.k >= JOB_GREAT.snag && !g.pick ? { id: JOB_ASK + "snag", now: true, who: def.name, text: def.snag, options: [{ label: def.a.label, text: def.a.text, mood: 6 }, { label: def.b.label, text: def.b.text, mood: 6 }] } : null;
  }
  var left = careerGreats(s, role, k), first = left.length === k.greats.length;
  if (!left.length || !j.path || lv < (first ? JOB_GREAT.lv : JOB_GREAT.more) || (j.greatAt !== undefined && j.n - j.greatAt < JOB_GREAT.rest)) return null;
  var open = function (i: number): FreeAskOption { return { label: k.greats[i].name, text: "第二天起了个大早，先把地方腾了出来。", mood: 6 }; };
  return first ? { id: JOB_ASK + "great", now: true, who: boss, text: "有两件大活，都得慢慢干。你挑哪一件？", options: [open(0), open(1)] }
    : { id: JOB_ASK + "great", now: j.n - (j.greatAt || 0) >= JOB_GREAT.late, who: boss, text: "从前没接的那件大活，还搁在那儿。", options: [open(left[0]), { label: "再歇一阵", text: "那件事又搁回了原处。", xp: 6 }] };
}

var PART_WORK: LifePart = {
  key: "work",

  round: function (x) {
    if (x.def.line !== "work") return;
    careerRank(x.s, x.c, x.role);
    var p = x.s.persons![x.role], j = p.job, k = j && careerFind(x.c, j.id);
    if (!j || !k || x.def.id !== j.id) return;
    if (j.off) return;
    if (x.t.lv && x.t.lv >= 5 && !x.self) {
      var foe = pursuitLevelOf(x.c, j.foe);
      var up = foe >= x.t.lv ? JOB_FOE_UP.ahead : j.r.foe >= 5 ? JOB_FOE_UP.near : JOB_FOE_UP.far;
      careerSay(x.s, x.role, up[x.t.lv % up.length].replace("{人}", k.people.foe));
    }
    if (!x.self && (!j.task || j.task.day !== x.s.free!.day || j.task.turn !== x.s.turn)) careerAssign(x.s, x.c, x.role, j);
  },

  turn: function (s, c) {
    for (var i = 0; i < ROLES.length; i++) {
      var r = ROLES[i], p = s.persons![r], id = p.alive ? careerOf(c, p, lifeAgeAt(s.turn)).id : "", def = pursuitFind(c, id);
      if (!def) continue;
      careerRank(s, c, r);
      if (lifeAgeAt(s.turn) < 60) pursuitGain(s, c, r, def, JOB_DAY_XP, lifeHasFlag(p, "rank2") ? 8 : lifeHasFlag(p, "rank1") ? 5 : 4, { xp: 0, s: {}, money: 0 });
    }
  },

  cant: function (s, c, role, def) {
    if (def.line !== "work") return null;
    var p = s.persons![role], now = careerOf(c, p, lifeAgeAt(s.turn)), shop = p.job && p.job.shop ? careerShop(c, p.job.shop.k) : null;
    if (now.id === def.id || (now.id === "shop" && shop && shop.also === def.id)) return null;
    return now.why === "study" ? "还在念书做学问" : now.why === "none" ? "先找份工作" : "你不干这一行";
  },

  like: function (s, c, role, def) {
    return def.line === "work" ? 0.1 : 0;
  },

  boost: function (s, c, role, def, way) {
    var p = s.persons![role], j = p.job, k = j && careerFind(c, j.id);
    if (!j || !k || def.id !== j.id) return null;
    var kin = careerKin(c, p, k, j.shop && careerShop(c, j.shop.k)), a = 1 + kin.lv * 0.012, b = 1 + j.r.mate * 0.008, w = j.path && k.ways[j.path].indexOf(way.id) >= 0 ? 1.18 : 1, crew = careerCrewX(p, k, j);
    a *= crew;
    if (j.big) return { x: a * b * w * JOB_BIG.x, by: "今天" + k.days[j.big.i].name };
    return { x: a * b * w, by: crew > 1.1 ? "手底下的人顶上来了" : w > 1 ? "走的正是这条路" : a >= b ? kin.name + "的底子" : k.people.mate + "帮着" };
  },

  asks: function (s, c, role) {
    var at = careerAt(s, c, role), shop = careerShopAsks(s, c, role), out: FreeAskDef[] = [];
    if (!at) return shop;
    var j = at.j, k = at.k, lv = pursuitLv(s.persons![role], j.id), late = j.n - j.beat >= JOB_BEAT_LATE;
    // 急的只摆头一件：卖什么、走哪条路、大活、要人，排在来说话的和熟客前头
    var kind = careerKindAsk(s, c, role, k), great = careerGreatAsk(s, role, k, j, lv), away = careerCrewAsk(s, role, k, j);
    if (kind) out.push(kind);
    if (j.off) { // 退下来了，同事、上司、挖人的都不来问了；大活是接班的来问
      if (great) { great.who = j.off.who; out.push(great); }
      return out.concat(shop);
    }
    if (lv >= 6 && !j.path) out.push({ id: JOB_ASK + "fork", now: true, who: k.people.boss, text: k.fork.text, options: [{ label: k.fork.lead.label, text: k.fork.lead.text, mood: 6 }, { label: k.fork.hand.label, text: k.fork.hand.text, mood: 6 }] });
    if (great) out.push(great);
    if (away) out.push(away);
    out = out.concat(shop);
    careerBeats(s, c, role, k, j).forEach(function (x) {
      var b = k.beats[x.i], a: FreeAskDef = { id: JOB_ASK + "b" + x.i, who: k.people[b.who], text: b.text[careerLast(k, j, x.i) === "b" && b.text.length > 1 ? 1 : 0], options: [careerFx(b.a), careerFx(b.b)] };
      if (late) a.now = true;
      out.push(a);
    });
    var offer = careerOffer(s, c, role, j, lv);
    if (offer && !j.great) out.push(offer); // 手上有大活的，不来挖人
    var t = j.task, d = s.free!.who[role]!, def = pursuitFind(c, j.id)!, way = t && pursuitWay(def, t.way);
    if (t && way && t.n < t.need && t.day === s.free!.day && d.way !== t.way && s.free!.min < 1080) {
      out.push({ id: JOB_ASK + "task", who: k.people.boss, text: k.people.boss + "问：" + way.name + "，今天能弄完吗？", options: [{ label: "这就去", text: "手上的先搁下了。" }, { label: "先干完这个", text: "那边等着，这边也快了。", xp: 6 }] });
    }
    return out.map(function (a) { // 跟上司一样大了，改口
      return { id: a.id, now: a.now, who: careerCall(k, lv, a.who || ""), text: careerCall(k, lv, a.text), options: a.options.map(function (o) { var q: any = {}; for (var x in o) q[x] = (o as any)[x]; q.text = careerCall(k, lv, o.text); return q as FreeAskOption; }) };
    });
  },

  picked: function (s, c, role, id, i) {
    var j = s.persons![role].job, k = j && careerFind(c, j.id), what = id.slice(JOB_ASK.length);
    if (!j || !k) return;
    if (what === "fork") {
      j.path = i ? "hand" : "lead";
      lifeAddFlags(s.persons![role], [i ? "wk_hand" : "wk_lead"]);
    } else if (what.indexOf("kind_") === 0) {
      var sign = what.split("_")[i + 1];
      if (sign) careerOpen(s, c, role, sign);
    } else if (what === "task") {
      if (!i && j.task) freeDo(s, c, role, j.id, j.task.way);
    } else if (what === "great") {
      var left = careerGreats(s, role, k), first = left.length === k.greats.length;
      if (!first && i) j.greatAt = j.n;
      else if (left.length) j.great = { i: first ? i : left[0], k: 0, n: 0 };
    } else if (/^let\d$/.test(what)) {
      careerDo(s.persons![role], k.id + (i ? ".s" : ".g") + what.slice(3));
      if (!i) lifeAddFlags(s.persons![role], ["wk_let"]);
    } else if (what === "snag") {
      if (j.great) j.great.pick = i ? "b" : "a";
    } else if (what === "grow") {
      var till = careerTill(s, role), size = till && careerShop(c, till.k)!.grow[till.grow || 0];
      if (!till || !size) return;
      till.asked = till.n;
      if (i) return;
      careerPay(s.persons![role], -size.cost); // 选项里扣过了，还上，让 careerGrow 自己收
      careerGrow(s, c, role);
    } else if (/^r\d_\d$/.test(what)) {
      var mine = careerTill(s, role), reg = mine && careerShop(c, mine.k)!.regulars[Number(what.charAt(1))], beat = reg && reg.beats[Number(what.charAt(3))], got: { [x: string]: string } = {};
      if (!mine || !beat) return;
      for (var y in mine.got || {}) got[y] = mine.got![y];
      got[what.slice(1)] = i ? "b" : "a";
      mine.got = got;
      mine.seen = mine.n;
      var more = (i ? beat.b : beat.a).fx.guests || 0;
      mine.guests += more;
      mine.today = (mine.today || 0) + more;
      if (what.charAt(3) === "2") lifeAddFlags(s.persons![role], ["wk_regular"]);
    } else if (what.indexOf("go_") === 0 || what.indexOf("let_") === 0) {
      var let_ = what.charAt(0) === "l", to = what.slice(let_ ? 4 : 3);
      j.asked = j.n;
      if (i) { careerGot(j, what, "b"); careerNear(j, "boss", 1.5); return; }
      // 店的本钱在选项里扣过了，这儿先还上，让 careerOpen 自己收
      if (let_) s.persons![role].money = Math.round((s.persons![role].money + careerShop(c, to)!.cost) * 10) / 10;
      if (let_ ? careerOpen(s, c, role, to) : careerHire(s, c, role, to)) return;
      var hob = pursuitFind(c, let_ ? "shop" : to)!, at = pursuitLv(s.persons![role], hob.id), can = hob.ways.filter(function (w) { return w.lv <= at && w.who !== "duo"; });
      freeDo(s, c, role, hob.id, can[can.length - 1].id);
    } else {
      var n = Number(what.slice(1)), b = k.beats[n], o = b && (i ? b.b : b.a);
      if (!o) return;
      careerGot(j, String(n), i ? "b" : "a");
      j.beat = j.n;
      careerNear(j, b.who, o.fx.r || 0);
      if (o.fx.perf) j.perf += o.fx.perf;
      if (j.r.mate >= 8) lifeAddFlags(s.persons![role], ["wk_pal"]);
      if (j.r.foe >= 7) lifeAddFlags(s.persons![role], ["wk_rival"]);
    }
  },

  visits: function (s, c, role) {
    var p = s.persons![role], j = careerJob(s, c, role), k = j && careerFind(c, j.id), out: { text: string; mood?: number; spark?: boolean }[] = [], d = s.free!.who[role];
    if (!j || !k) return out;
    if (j.off) {
      if (d && d.id === j.id) JOB_OFF_SAY.forEach(function (t) { out.push({ text: t.replace("{人}", j!.off!.who), mood: 5 }); });
    } else if (d && d.id === j.id) {
      k.small.boss.forEach(function (t) { out.push({ text: careerCall(k!, pursuitLv(p, j!.id), t) }); });
      k.small.mate.forEach(function (t) { out.push({ text: t, mood: 5 }); });
      k.small.foe.forEach(function (t) { out.push({ text: careerCall(k!, pursuitLv(p, j!.id), t), spark: true }); });
    }
    var t = careerTill(s, role), shop = t && careerShop(c, t.k);
    if (shop) shop.guests.forEach(function (g) { out.push({ text: g, mood: 6 }); });
    (j.was || []).forEach(function (id) {
      var old = careerFind(c, id);
      if (old) out.push({ text: "从前的" + old.people.mate + "捎来话，问你好不好", mood: 8 });
    });
    return out;
  },

  hear: function (s, c, role, body) {
    if (!s.persons || s.phase !== "life") return "人生还没开始";
    if (!s.free) { var no = freeCant(s, c, role); if (no) return no; }
    if (typeof body.hire === "string") return careerHire(s, c, role, body.hire);
    if (typeof body.open === "string") return careerOpen(s, c, role, body.open);
    if (body.grow) return careerGrow(s, c, role);
    if (typeof body.teach === "number" || body.both) return careerForkHear(s, c, role, body);
    if (body.join) return careerJoin(s, c, role);
    return "没有这回事";
  },

  view: function (s, c) {
    return s.persons && s.phase === "life" ? { qing: careerSee(s, c, "qing"), mei: careerSee(s, c, "mei") } : {};
  },

  aims: function (s, c, role) {
    var p = s.persons![role], now = careerOf(c, p, lifeAgeAt(s.turn)), def = pursuitFind(c, now.id), out: AimDef[] = [];
    if (!def) return out;
    var lv = pursuitLv(p, now.id), e = pursuitOf(p, now.id), best = def.ways.filter(function (w) { return w.lv <= lv && w.who !== "duo"; }).sort(function (a, b) { return b.lv - a.lv; })[0], go: [string, string] = [def.id, best.id];
    // 刚做成的也留着交一份（满的），盼头那边才认得出是做成了，不是没了
    var put = function (id: string, span: AimDef["span"], name: string, have: number, need: number, done: string, unit?: string): void {
      var a: AimDef = { id: JOB_ASK + id, span: span, name: name, have: Math.min(have, need), need: need, do: go, done: done };
      if (unit) a.unit = unit;
      out.push(a);
    };
    for (var i = Math.max(1, lv); i <= Math.min(10, lv + 1); i++) {
      var xps = c.pursuits!.xp, from = i > 1 ? xps[i - 2] : 0, pace = JOB_AIM_XP * pursuitSteep(c, def, i - 1);
      put("next_" + now.id + i, "now", "升到" + careerTitle(c, p, now.id, i), ((e ? e.xp : 0) - from) / pace, (xps[i - 1] - from) / pace, "升上去了，" + careerTitle(c, p, now.id, i) + "。");
    }
    put("mid_" + now.id, "years", "当上" + careerTitle(c, p, now.id, 8), lv, 8, "干到了" + careerTitle(c, p, now.id, 8) + "。", "级");
    put("top_" + now.id, "life", "做到" + careerTitle(c, p, now.id, 10), lv, 10, "这一行走到头了，" + careerTitle(c, p, now.id, 10) + "。", "级");
    var k = careerFind(c, now.id)!, j = p.job && p.job.id === now.id ? p.job : null, days = (j && j.work) || 0, turn = Math.floor(days / JOB_BIG.every);
    for (var b = Math.max(1, turn); b <= turn + 1 && !(j && j.off); b++) {
      var big_ = k.days[(b - 1) % k.days.length];
      put("day_" + now.id + b, "years", big_.name + "那天", days - (b - 1) * JOB_BIG.every, JOB_BIG.every, big_.in[Math.floor((b - 1) / k.days.length) % 2] + "。", "天班");
    }
    k.greats.forEach(function (g, i) {
      var on = j && j.great && j.great.i === i ? j.great : null, made = (p.greats || []).indexOf(now.id + i) >= 0;
      if (on || made) put("great_" + now.id + i, "years", "做成" + g.name, on ? on.k : JOB_GREAT.steps, JOB_GREAT.steps, g.name + "，做成了。", "步");
    });
    careerAheadAims(p, k, lv, put);
    if (j && j.crew) put("crew_" + now.id, "years", "三个人都带出来", 3 - careerCrewLeft(p, now.id, j.crew).length, 3, "三个人，拎出哪一个都撑得起一摊。", "个");
    if (j && j.hard) put("hard_" + now.id, "years", "别人做不了的四件难题", careerHardDone(p, k), k.hard.length, "四件难题，都从你手上过去了。", "件");
    var t = careerTill(s, role), shop = t && careerShop(c, t.k), dream = shop ? null : careerDream(c, p);
    if (shop) {
      for (var g = Math.max(0, t!.goods - 1); g < Math.min(shop.goods.length, t!.goods + 1); g++) put("goods_" + shop.id + g, "years", "店里添上" + shop.goods[g].title, t!.goods, g + 1, shop.goods[g].text, "样");
      for (var n = Math.max(0, (t!.grow || 0) - 1); n < Math.min(shop.grow.length, (t!.grow || 0) + 1); n++) {
        var big = shop.grow[n], got = n < (t!.grow || 0);
        put("grow_" + shop.id + n, "years", "攒钱添" + big.title, got ? big.cost * MONEY_YEAR : Math.max(0, Math.min(big.cost * MONEY_YEAR - 1, Math.floor(p.money * MONEY_YEAR))), big.cost * MONEY_YEAR, big.text, "块"); // 钱够了也还差办下来那一下
      }
    }
    if (dream) put("shop_" + dream.id, "years", "攒够本钱开" + dream.name, Math.max(0, Math.floor(p.money * MONEY_YEAR)), dream.cost * MONEY_YEAR, "本钱够了，去看门脸。", "块");
    return out;
  },

  repair: function (s, c, notes) {
    for (var i = 0; i < ROLES.length && s.persons; i++) {
      var p = s.persons[ROLES[i]], j = p && p.job;
      if (p && p.greats && p.greats.some(function (x) { return !careerGreatOf(c, x); })) { p.greats = p.greats.filter(function (x) { return !!careerGreatOf(c, x); }); notes.push("persons." + ROLES[i] + " 做成的大活里有已不存在的，摘掉"); }
      if (p && p.did && p.did.some(function (x) { return !careerFind(c, x.split(".")[0]); })) p.did = p.did.filter(function (x) { return !!careerFind(c, x.split(".")[0]); });
      if (p && p.known) for (var o in p.known) if (!careerFind(c, o.slice(0, -1))) { p.known = careerKnownFix(c, p.known); break; }
      if (p) careerAheadFix(c, p);
      if (!j) continue;
      if (!careerFind(c, j.id)) { delete p.job; notes.push("persons." + ROLES[i] + " 的工作 " + j.id + " 已不存在，摘掉"); continue; }
      if (j.shop && !careerShop(c, j.shop.k)) { notes.push("persons." + ROLES[i] + " 的店 " + j.shop.k + " 已不存在，收了"); delete j.shop; }
      if (j.great && !careerFind(c, j.id)!.greats[j.great.i]) delete j.great;
      if (j.task && !pursuitWay(pursuitFind(c, j.id)!, j.task.way)) delete j.task;
      if (j.was && j.was.some(function (x) { return !careerFind(c, x); })) j.was = j.was.filter(function (x) { return !!careerFind(c, x); });
    }
  },
};
