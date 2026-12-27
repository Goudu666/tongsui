// 自由日子里的街坊：各过各的日子，会来敲门（docs/FOLK.md、docs/PURSUITS.md 第 7 节）。规则在 folk.ts，这儿只管停下来的日子。

/** 这会儿能来敲门的几位。冷着的那位先来说和；常走动的多来；问过的隔几岁再来。最多交两件出去，别把别家的话挤没了 */
function folkAsks(s: LifeState, c: Content, role: Role): FreeAskDef[] {
  var f = s.folk, out: { w: number; a: FreeAskDef }[] = [];
  if (!f || !s.free) return [];
  var far = outsideFar(s, c, role), key = role + s.free.day + "." + Math.floor((s.free.knocked || []).length);
  folkDefs(c).forEach(function (def) {
    var life = f!.who[def.id], tie = f!.tie[role][def.id];
    if (!life || life.gone || !tie) return;
    if (tie.cold) {
      if (!far && folkHere(life)) out.push({ w: 9, a: { id: "fa_" + def.id + "_peace", who: def.id, text: c.folk!.peace.text.replace("{who}", def.name), options: c.folk!.peace.options } });
      return;
    }
    def.asks.forEach(function (a) {
      var last = f!.asked[role][a.id];
      if (last !== undefined && f!.age - last < FOLK_ASK_AGAIN) return;
      if (folkLv(c, tie) < (a.lv || 0) || !folkMeets(life, a, f!.age) || (!a.far && (far || folkHas(life, "away")))) return;
      out.push({ w: (tie.keep ? 3 : 1) * (0.2 + folkDice(s, a.id + key)), a: { id: a.id, who: def.id, text: a.text, options: a.options } });
    });
  });
  out.sort(function (x, y) { return y.w - x.w; });
  return out.slice(0, 2).map(function (x) { return x.a; });
}

function folkPicked(s: LifeState, c: Content, role: Role, id: string, i: number): void {
  var f = s.folk, who = id.split("_")[1], def = folkFind(c, who);
  if (!f || !def || !f.who[who]) return;
  if (id === "fa_" + who + "_peace") { folkPeace(s, c, role, who, c.folk!.peace.options[i].fk); return; }
  var a = def.asks.filter(function (x) { return x.id === id; })[0], o = a && a.options[i];
  if (!o) return;
  f.asked[role][id] = f.age;
  folkNear(s, c, role, who, o.fk);
  if (o.mem) folkMem(s, role, who, o.mem);
}

function folkPeace(s: LifeState, c: Content, role: Role, who: string, d: number): void {
  delete folkTie(s.folk!, role, who).cold;
  folkNear(s, c, role, who, d);
}

/** 对门为这位做过、我还没听说过的一件，由这位自己说出来：「阿蘅 10 岁那年，给过我一个鸡蛋。没跟你提过吧？」 */
function folkLeak(s: LifeState, c: Content, role: Role, def: FolkDef): { key: string; text: string } | null {
  var f = s.folk!, you = lifeOther(role), ta = s.persons![you], theirs = f.tie[you][def.id], mine = f.tie[role][def.id];
  if (!mine || !theirs || folkLv(c, mine) < 1) return null;
  var news = theirs.mem.split(";").filter(function (n) { var k = n.split(",")[1]; return !!k && !!def.mems[k] && (mine.told || "").indexOf("," + k + ",") < 0; });
  if (!news.length) return null;
  var p = news[0].split(","), did = def.mems[p[1]].split(def.name).join("我"), ends = ta.alive ? c.folk!.leak.near : c.folk!.leak.gone;
  return { key: p[1], text: (did.indexOf("你") < 0 ? ta.name + " " + p[0] + " 岁那年，" + did : p[0] + " 岁那年，" + did.split("你").join(ta.name)) + "。" + ends[(mine.told || "").split(",").length % ends.length] };
}

/** 听这位说起过了：记下，心里一热 */
function folkTold(s: LifeState, role: Role, id: string, key: string): void {
  var tie = folkTie(s.folk!, role, id);
  tie.told = (tie.told || ",") + key + ",";
  lifeApplySelf(s.persons![role], { mood: 5 });
}

/** 你们俩都跟这位说得上话：随口捎一句对门的 */
function folkBoth(s: LifeState, c: Content, role: Role, def: FolkDef): string[] {
  var you = lifeOther(role), ta = s.persons![you];
  if (!ta.alive || outsideFar(s, c, you) || folkLv(c, s.folk!.tie[role][def.id]) < 2 || folkLv(c, s.folk!.tie[you][def.id]) < 2 || s.folk!.tie[you][def.id].cold) return [];
  return c.folk!.both.map(function (t) { return t.split("{ta}").join(ta.name); });
}

/** 飘过去的一句：两位街坊撞在一起的事；常走动的路过搭句话，先挑记着你做过什么的 */
function folkVisits(s: LifeState, c: Content, role: Role): { text: string; mood?: number; said?: () => void }[] {
  var f = s.folk, out: { text: string; mood?: number; said?: () => void }[] = [];
  if (!f || outsideFar(s, c, role)) return out;
  c.folk!.beats.forEach(function (b) {
    if (f!.age >= b.ages[0] && f!.age <= b.ages[1] && folkWith(f!, b.with) && b.who.every(function (x) { return folkHere(f!.who[x]); })) out.push({ text: b.text, mood: 3 });
  });
  var me = s.free && s.free.who[role], host = me ? me.way.split("_")[1] : "", day = s.free ? s.free.day : 0;
  folkDefs(c).forEach(function (def) {
    var tie = f!.tie[role][def.id];
    if (def.id === host) return; // 正坐在 TA 跟前呢
    if (!tie || !tie.keep || tie.cold || !folkHere(f!.who[def.id])) return;
    def.says.forEach(function (x) {
      if (folkMeets(f!.who[def.id], x, f!.age) && (!x.mem || lifeHasFlag(s.persons![role], "fk_" + def.id + "_" + x.mem))) out.push({ text: def.name + "路过：「" + x.text.replace(/[。]$/, "") + "」", mood: x.mem ? 6 : 4 });
    });
    folkBoth(s, c, role, def).forEach(function (t, i, all) { if (i === (day + 3) % all.length) out.push({ text: def.name + "路过：「" + t.replace(/[。]$/, "") + "」", mood: 4 }); });
    var leak = folkLeak(s, c, role, def);
    if (leak) out.push({ text: def.name + "路过：「" + leak.text.replace(/[。]$/, "") + "」", said: function () { folkTold(s, role, def.id, leak!.key); } });
  });
  return out;
}

/** 旁边坐着的内行：说得上话、没走远、没闹别扭的 */
function folkCoach(s: LifeState, c: Content, role: Role, pursuit: string): FolkDef | null {
  var f = s.folk;
  if (!f || outsideFar(s, c, role)) return null;
  return folkDefs(c).filter(function (def) {
    var tie = f!.tie[role][def.id];
    return !!tie && !tie.cold && folkLv(c, tie) >= 2 && folkHere(f!.who[def.id]) && (def.fond || []).indexOf(pursuit) >= 0;
  })[0] || null;
}

/** 串门：这位这会儿收不收你。返回字是不收的原因（客户端 folk_book.gd 的 call_lock 一样的规矩，两边一起改） */
function folkCallLock(s: LifeState, c: Content, role: Role, way: string): string | null {
  var id = way.split("_")[1], def = folkFind(c, id);
  if (!def) return null; // 整个院子的做法，谁都行
  var f = s.folk, life = f && f.who[id], tie = f && f.tie[role][id];
  if (!f || !life || !tie) return "还不认得";
  if (life.gone) return "人不在了";
  if (!folkHere(life)) return "人在外地";
  if (tie.cold) return "正跟你闹别扭";
  var call = (def.calls || []).filter(function (x) { return x.way === way; })[0];
  if (!call) return null;
  if (!folkMeets(life, call, f.age)) return call.why || "这会儿不行";
  return folkLv(c, tie) < (call.lv || 0) ? "先处成" + c.folk!.names[call.lv || 0] : null;
}

/** 陪着做了一轮：和那位近一点；整个院子的做法，在家的都近一点点 */
function folkCalled(s: LifeState, c: Content, role: Role, way: string): void {
  var id = way.split("_")[1], f = s.folk;
  if (!f) return;
  if (folkFind(c, id)) { folkNearCapped(s, c, role, id, c.folk!.call); return; }
  for (var who in f.tie[role]) if (folkHere(f.who[who])) folkNearCapped(s, c, role, who, c.folk!.call / 5);
}

/** 嘴上说的是街坊家这几年真出的事，一个岁数里一件只说一回。三轮里有一轮。陪着谁的，也提起从前给这位做过的事，听这位说起对门的事 */
function folkGossip(x: PartRound): void {
  var f = x.s.folk, list: [string, string][] = [], host = folkFind(x.c, x.way.id.split("_")[1]);
  if (!f || x.t.step || x.t.made || freeRand(x.s) > 0.35) return;
  var gab = f.gab || (f.gab = {}), mine = gab[x.role];
  if (!mine || mine[0] !== f.age) mine = gab[x.role] = [f.age, ","];
  // 说起对门的，一天一句：连着说就成了念账
  var day = x.s.free ? x.s.free.day : 0, about = "ta" + day, leak = host && folkLeak(x.s, x.c, x.role, host), ta = host && mine[1].indexOf("," + about + ",") < 0;
  if (host && ta && leak && freeRand(x.s) < 0.4) {
    x.t.say = host.name + "说：「" + leak.text + "」";
    folkTold(x.s, x.role, host.id, leak.key);
    mine[1] += about + ",";
    return;
  }
  var add = function (key: string, say: string): void { if (mine![1].indexOf("," + key + ",") < 0) list.push([key, say]); };
  folkDefs(x.c).forEach(function (def) {
    var life = f!.who[def.id];
    life && def !== host && life.news.split(";").forEach(function (n) {
      var p = n.split(","), turn = n && f!.age - Number(p[0]) <= FOLK_FRESH ? def.turns.filter(function (t) { return t.id === p[1]; })[0] : null; // meet 不在 turns 里
      if (turn) add(def.id + "." + turn.id, folkSaid(f!, def, turn));
    });
  });
  if (host) {
    folkTie(f, x.role, host.id).mem.split(";").forEach(function (n) {
      var p = n.split(","), did = n && f!.age - Number(p[0]) > FOLK_FRESH && host!.mems[p[1]];
      if (did) add(host!.id + "!" + p[1], p[0] + " 岁那年，" + did.replace(/你/g, "我") + "。");
    });
    if (ta) folkBoth(x.s, x.c, x.role, host).forEach(function (t, i, all) { if (i === day % all.length) add(about, host!.name + "说：「" + t + "」"); });
  }
  if (!list.length) return;
  var one = list[Math.floor(freeRand(x.s) * list.length)];
  x.t.say = one[1];
  mine[1] += one[0] + ",";
}

/** 几年里的事还算新鲜 */
var FOLK_FRESH = 4;

/** 发给客户端的：两个人同一份。谁身上有什么记号、出过哪些事、和谁处到几分。字在内容里，这儿只有短的代号 */
function folkView(s: LifeState, c: Content): any {
  var f = s.folk;
  if (!f || !c.folk) return null;
  var out: any = { age: f.age, who: {}, qing: {}, mei: {} };
  for (var id in f.who) {
    var life = f.who[id];
    out.who[id] = life.gone ? [life.st, life.news, life.gone, life.end] : [life.st, life.news];
    ROLES.forEach(function (r) {
      var t = f!.tie[r][id];
      if (t) out[r][id] = [Math.floor(t.c), folkLv(c, t), t.keep ? 1 : 0, t.cold ? 1 : 0, t.mem].concat(t.told ? [t.told] : []);
    });
  }
  return out;
}

function folkHear(s: LifeState, c: Content, role: Role, body: any): string | null {
  var f = s.folk;
  if (!f || !s.persons![role].alive) return "还不认得";
  var id = String(body.keep || body.peace), life = f.who[id], def = folkFind(c, id);
  if (!def || !life) return "还不认得";
  if (life.gone) return def.name + "已经不在了";
  var tie = folkTie(f, role, id);
  if (body.peace) {
    if (!tie.cold) return null;
    if (!folkHere(life)) return def.name + "这会儿在外地";
    folkPeace(s, c, role, id, 4);
    return null;
  }
  if (!tie.keep) {
    var names: string[] = [];
    folkDefs(c).forEach(function (d) { var t = f!.tie[role][d.id]; if (t && t.keep) names.push(d.name); });
    if (names.length >= c.folk!.keep) return "常走动的有" + names.join("、") + "了，先放下一位";
  }
  f.hand[role] = true;
  if (tie.keep) delete tie.keep; else tie.keep = true;
  return null;
}

/** 去这位那儿，这会儿做得了的里头最高的一种 */
function folkCallBest(s: LifeState, c: Content, role: Role, def: FolkDef): string | null {
  var p = s.persons![role], visit = c.pursuits!.list.filter(function (k) { return k.id === "visit"; })[0], out: string | null = null;
  var lv = p.pursuits && p.pursuits.visit ? p.pursuits.visit.lv : 0, age = lifeAgeAt(s.turn);
  visit && visit.ways.forEach(function (w) {
    var r = w.requires;
    if (w.id.split("_")[1] === def.id && w.lv <= lv && age >= (r.minAge || 0) && age <= (r.maxAge || 200) && !folkCallLock(s, c, role, w.id)) out = w.id;
  });
  return out;
}

/** 盼头：常走动的那位，处到下一层会怎样 */
function folkAims(s: LifeState, c: Content, role: Role): AimDef[] {
  var f = s.folk, F = c.folk, out: AimDef[] = [];
  if (!f || !F) return out;
  folkDefs(c).forEach(function (def) {
    var tie = f!.tie[role][def.id], lv = folkLv(c, tie), g = def.gives[lv + 1];
    if (!tie || !tie.keep || tie.cold || !folkHere(f!.who[def.id]) || !g || lv < 1) return;
    var aim: AimDef = { id: "folk_" + def.id + "_" + (lv + 1), span: lv + 1 >= 4 ? "life" : "years", name: "和" + def.name + "处成" + F!.names[lv + 1], have: Math.floor(tie.c), need: F!.at[lv + 1], done: g.text };
    var go = folkCallBest(s, c, role, def);
    if (go) aim.do = ["visit", go];
    out.push(aim);
  });
  return out;
}

var PART_FOLK: LifePart = {
  key: "folk",
  keep: ["folk"],
  turn: folkTurn,
  dawn: function (s, c) {
    folkSync(s, c);
    ROLES.forEach(function (role) {
      if (!s.folk || !s.persons![role].alive) return;
      for (var id in s.folk.tie[role]) if (s.folk.tie[role][id].keep && !s.folk.who[id].gone) folkNearCapped(s, c, role, id, c.folk!.dawn);
    });
  },
  round: function (x) {
    if (x.def.line === "folk") {
      if (x.t.open) x.t.open = x.t.open.filter(function (name) { // 升了级报新做法：人不在了、还没处到的先不报
        return x.def.ways.some(function (w) { return w.name === name && !folkCallLock(x.s, x.c, x.role, w.id); });
      });
      if (x.t.open && !x.t.open.length) delete x.t.open;
      folkCalled(x.s, x.c, x.role, x.way.id);
      folkGossip(x);
      return;
    }
    var def = folkCoach(x.s, x.c, x.role, x.def.id);
    if (def) folkNearCapped(x.s, x.c, x.role, def.id, x.c.folk!.round);
  },
  asks: folkAsks,
  picked: folkPicked,
  visits: folkVisits,
  hear: folkHear,
  cant: function (s, c, role, def, way) { return def.line === "folk" ? folkCallLock(s, c, role, way.id) : null; },
  view: folkView,
  sight: function (s, c) { return s.phase === "ended" ? folkView(s, c) : null; }, // 走完了：结局页上「来送的人」
  boost: function (s, c, role, def) { var by = folkCoach(s, c, role, def.id); return by ? { x: c.folk!.coach, by: by.name } : null; },
  like: function (s, c, role, def, way) {
    if (def.line !== "folk") return folkCoach(s, c, role, def.id) ? 0.3 : 0;
    var tie = s.folk && s.folk.tie[role][way.id.split("_")[1]];
    return tie && tie.keep ? 0.5 : 0;
  },
  aims: folkAims,
  repair: folkRepair,
};
