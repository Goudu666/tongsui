// 爱好、停下来过的日子（server/src/pursuit.ts、free.ts、room_free.ts，docs/PURSUITS.md）。钉住：
// 内容齐整 / 点一样就一直做、熟练度和能力值看着涨、做得出东西 / 能力值一个岁数有顶、手艺没有 / 岁数压着、长大那天跳上去 /
// 主线那一天原样冻着、放回去一个字不差 / 平常日子里练也算 / 换世带得走 / 内容改了摘得掉 /
// 房间：停着的时候日子不走、做不了主线的事；电脑陪着的自己挑一样；叫上 TA；停手不等于往前走；两个人商量着走；存档往返；眼前有事先记着；不泄露。
import assert from "node:assert/strict";
import { G, C, J, NAMES, fakeNakama, room } from "./harness.mjs";

const ROLES = ["qing", "mei"];
const OP = G("OP"), P = C.pursuits;
const qing = { userId: "user-a", sessionId: "sa" }, mei = { userId: "user-b", sessionId: "sb" };
let seed = 41;
Math.random = () => { seed = (Math.imul(seed, 1664525) + 1013904223) >>> 0; return seed / 4294967296; };
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age >= age) return t; return -1; };

function lifeAt(age, sd = 11) {
  const s = G("lifeCreate")(sd, C, undefined, "c92");
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  s.turn = turnAtAge(age);
  G("worldStartDay")(s, C);
  s.world.fate = { mirror: null, qing: null, mei: null };
  return s;
}
/** 过这么多分钟 */
function pass(s, min, each) {
  const logs = [];
  for (let m = 0; m < min && s.free; m += 0.5) { logs.push(...G("freeTick")(s, C, 0.5, 0.2, 3).logs); if (each) each(s); }
  return logs;
}
const first = (id) => P.list.find((k) => k.id === id).ways.find((w) => w.lv === 0);
const anyone = P.list.find((k) => k.ages[0] <= 8 && first(k.id).anywhere && Object.keys(first(k.id).stats).length);

// ---------- 0. 内容 ----------
{
  assert.equal(OP.PURSUIT, 51);
  assert.ok(Array.from(G("CLIENT_OPS")).includes(51));
  const lines = new Set(P.list.map((k) => k.line));
  for (const line of ["music", "paint", "read", "sport", "study", "live", "work", "folk"]) assert.ok(lines.has(line), `${line} 这条线有东西练`);
  for (const line of lines) assert.ok(P.lines.some((l) => l.id === line), `${line} 在按钮页那一排里`);
  const ways = P.list.flatMap((k) => k.ways.map((w) => w.id));
  assert.equal(new Set(ways).size, ways.length, "做法的 id 不重");
  for (const k of P.list) for (const w of k.ways) assert.ok(w.spots.length || w.anywhere, `${w.id}：有地方做`);
}

// ---------- 1. 点一下，一直做下去 ----------
{
  const s = lifeAt(20), id = anyone.id, way = first(id).id, was = J(s.persons.qing.stats);
  assert.equal(G("freeDo")(s, C, "qing", id, way), null);
  assert.equal(s.free.day, 1);
  assert.equal(J(s.world.actors.qing).action, null);
  let ks = [], fed = false, slept = false;
  const logs = pass(s, 3 * 930, (x) => {
    const d = x.free.who.qing;
    if (!ks.includes(d.k)) ks.push(d.k);
    fed ||= d.st === "eat"; slept ||= x.free.night > 0;
  });
  const e = s.persons.qing.pursuits[id];
  assert.ok(ks.length > 25, `没人再点，三天做了 ${ks.length} 轮`);
  assert.ok(fed && slept, "饿了自己吃，天黑了自己睡");
  assert.ok(e.lv >= 3, `三天练到 ${e.lv} 级`);
  assert.ok(Object.keys(was).some((k) => s.persons.qing.stats[k] > was[k] + 0.2), "能力值跟着涨");
  assert.ok(s.persons.qing.flags.includes(`pu_${id}_3`) && s.log.some((l) => l.kind === "pursuit"), "打标记，进长卷");
  assert.ok(logs.length >= 1);
  assert.ok(s.works.length >= 1 && s.works.every((w) => w.at.split("|").length === 5 && w.q >= 5), "做得出东西");
  assert.match(G("freeDo")(s, C, "qing", id, "nope"), /没有这样/);
  const hard = P.list.flatMap((k) => k.ways.map((w) => [k, w])).find(([k, w]) => w.lv >= 4 && k.id !== id);
  if (hard) assert.match(G("freeDo")(s, C, "qing", hard[0].id, hard[1].id), /级才会|太小/);
}

// ---------- 2. 能力值一个岁数有顶，手艺没有；换个岁数又能长 ----------
{
  const s = lifeAt(20), id = anyone.id, stat = Object.keys(first(id).stats)[0], cap = P.grow + P.growLv * 3 + P.levelStat * 10;
  const was = s.persons.qing.stats[stat];
  G("freeDo")(s, C, "qing", id, first(id).id);
  pass(s, 12 * 930);
  const got = s.persons.qing.stats[stat] - was, xp = s.persons.qing.pursuits[id].xp;
  assert.ok(got > P.grow * 0.8 && got <= cap + 1e-6, `长了 ${got}，顶是 ${cap}`);
  pass(s, 930);
  assert.ok(s.persons.qing.pursuits[id].xp > xp + 50, "手艺接着长");
  G("freeEnd")(s, C);
  s.turn += 1;
  const two = s.persons.qing.stats[stat];
  G("freeDo")(s, C, "qing", id, first(id).id);
  pass(s, 930);
  assert.ok(s.persons.qing.stats[stat] > two, "下一岁又能长");
}

// ---------- 3. 岁数压着 ----------
{
  const s = lifeAt(8), id = anyone.id, cap = P.caps[0][1];
  G("freeDo")(s, C, "qing", id, first(id).id);
  pass(s, 12 * 930);
  assert.equal(s.persons.qing.pursuits[id].lv, cap);
  assert.equal(G("pursuitView")(s, C, "qing")[id][2], 1, "看得见是岁数压着");
  assert.ok(s.free.who.qing.last.held);
  G("freeEnd")(s, C);
  s.turn = turnAtAge(12);
  G("freeDo")(s, C, "qing", id, first(id).id);
  pass(s, 100);
  assert.ok(s.persons.qing.pursuits[id].lv > cap, "长大了，一下子跳上去");
  assert.ok(s.persons.qing.flags.includes(`pu_${id}_${cap + 1}`));
}

// ---------- 3b. 坎：四级跟前卡一回，不点也过得去；三样办法 ----------
{
  const W = P.walls, id = anyone.id, lv = W.at[0], text = W.lines[anyone.line];
  /** 停在坎跟前 */
  const at = (money = 500, age = 20) => {
    const s = lifeAt(age);
    s.persons.qing.money = money;
    G("freeDo")(s, C, "qing", id, first(id).id);
    s.persons.qing.pursuits = { [id]: { xp: P.xp[lv - 1] - 15, n: 5, lv: lv - 1, from: 18 } };
    for (let i = 0; i < 400 && !s.persons.qing.pursuits[id].wall; i++) G("freeTick")(s, C, 5, 0.2, 3);
    return s;
  };
  /** 过几轮升上去 */
  const until = (s) => {
    const k = s.free.who.qing.k;
    for (let i = 0; i < 4000 && s.persons.qing.pursuits[id].lv < lv; i++) G("freeTick")(s, C, 5, 0.2, 3);
    assert.equal(s.persons.qing.pursuits[id].lv, lv, "过去了");
    assert.equal(s.persons.qing.pursuits[id].wall, undefined);
    return s.free.who.qing.k - k;
  };
  const view = (s) => G("freeView")(s, C).who.qing.wall;

  const s = at(), xp = s.persons.qing.pursuits[id].xp;
  assert.ok(xp < P.xp[lv - 1] && xp >= P.xp[lv - 2] + (P.xp[lv - 1] - P.xp[lv - 2]) * 0.9, "停在九成");
  assert.equal(view(s).text, text.stuck);
  assert.equal(view(s).fee, W.fee * lv);
  G("freeTick")(s, C, 5, 0.2, 3);
  const rounds = until(s);
  assert.ok(rounds >= W.rounds - 2 && rounds <= W.rounds, `不点也过：${rounds} 轮`);
  assert.equal(s.free.who.qing.last.over.text, text.wait);

  const grind = at();
  assert.equal(G("wallChoose")(grind, C, "qing", "grind"), null);
  assert.ok(until(grind) <= Math.ceil(W.rounds / 2) && grind.free.who.qing.last.over.text === text.grind, "再磨磨快一半");

  const ask = at(), had = ask.persons.qing.money;
  assert.equal(G("wallChoose")(ask, C, "qing", "ask"), null);
  assert.equal(ask.persons.qing.money, had - W.fee * lv, "交学费");
  assert.ok(until(ask) <= 1 && ask.free.who.qing.last.over.text === text.ask);
  assert.match(G("wallChoose")(at(0), C, "qing", "ask"), /学费/);
  assert.equal(view(at(0, 15)).fee, 0, "没成年的问大人，不要钱");
  const ta = at(0);
  ta.persons.mei.pursuits = { [id]: { xp: P.xp[lv - 1], n: 1, lv, from: 10 } };
  assert.ok(view(ta).ta && G("wallChoose")(ta, C, "qing", "ask") === null, "TA 会，就问 TA");

  const leave = at(), other = P.list.find((k) => k.id !== id && k.ages[0] <= 20 && first(k.id).anywhere);
  assert.equal(G("wallChoose")(leave, C, "qing", "leave"), null);
  assert.equal(leave.free.who.qing, undefined, "搁下了");
  G("freeDo")(leave, C, "qing", other.id, first(other.id).id);
  pass(leave, 2 * 930 + 60);
  G("freeDo")(leave, C, "qing", id, first(id).id);
  assert.ok(until(leave) <= 1 && leave.free.who.qing.last.over.text === text.leave, "两天以后回来，头一轮就过");

  const two = J(at());
  assert.deepEqual(J(JSON.parse(JSON.stringify(two))), two);
  assert.equal(G("wallChoose")(at(), C, "qing", "nope"), "没有这个办法");
}

// ---------- 3c. 顶上那两级才开的做法，手也会熟 ----------
{
  const k = P.list.find((x) => x.line !== "sport" && x.ways.some((w) => w.lv >= 9 && w.who !== "duo")), way = k && k.ways.find((w) => w.lv >= 9 && w.who !== "duo");
  if (way) {
    const s = lifeAt(50), said = (nth) => new Set(Array.from({ length: 30 }, () => G("pursuitRound")(s, C, "qing", k, way, { spark: 1, mate: null, nth, at: "" }).t.say).filter(Boolean));
    s.persons.qing.pursuits = { [k.id]: { xp: P.xp[9], n: 5, lv: 10, from: 18 } };
    assert.ok([...said(0)].every((x) => way.says.raw.includes(x)) && [...said(20)].every((x) => way.says.good.includes(x)), "头几轮手生，往后就熟了");
  }
}

// ---------- 3d. TA 比我强两级，坐一块儿就算带我 ----------
{
  const id = anyone.id, way = first(id), xp = (lv) => {
    const s = lifeAt(30);
    s.persons.mei.pursuits = { [id]: { xp: lv ? P.xp[lv - 1] : 0, n: 1, lv, from: 10 } };
    return G("pursuitRound")(s, C, "qing", anyone, way, { spark: 1, mate: { id, way: way.id }, nth: 0, at: "" }).t.xp;
  };
  assert.ok(Math.abs(xp(2) / xp(1) - P.teach / P.duo) < 0.02, "高两级才算带");
}

// ---------- 3e. 做着做着有人来问一句 ----------
{
  const s = lifeAt(30);
  G("freeDo")(s, C, "qing", anyone.id, first(anyone.id).id);
  s.free.who.qing.st = "do";
  s.free.nextKnock = 1;
  const rng = s.rng;
  G("freeAskTick")(s, C, 2);
  const k = s.free.knock, a = k.def || P.asks.find((x) => x.id === k.id); // 口子（家里、街坊）来问的，那件原样带着
  assert.equal(k.role, "qing", "替自己过的那个不问");
  assert.ok(!a.line || a.line === anyone.line);
  assert.deepEqual(J(G("freeAskView")(s, C)).options.length, 2);
  assert.equal(G("freeAskPick")(s, C, "mei", 0), null);
  assert.ok(s.free.knock, "不是问 TA 的，TA 答不了");
  G("freeAskPick")(s, C, "qing", 9);
  assert.ok(s.free.knock, "没有第十样");
  for (const x of P.asks) for (const i of [0, 1]) {
    const t = lifeAt(30), o = x.options[i];
    G("freeDo")(t, C, "qing", anyone.id, first(anyone.id).id);
    t.free.knock = { n: 1, id: x.id, role: "qing", left: 9 };
    t.persons.qing.money = 0;
    const err = G("freeAskPick")(t, C, "qing", i);
    if (o.money < 0) { assert.match(err, /不够/); assert.ok(t.free.knock, "钱不够，还能挑另一样"); continue; }
    assert.equal(err, null);
    assert.ok(!t.free.knock && t.free.visit.text === o.text && t.free.visit.role === "qing");
    if (o.money) assert.equal(t.persons.qing.money, o.money);
    if (o.xp) assert.equal(t.free.who.qing.gift, o.xp, "跟下一轮一起涨");
  }
  G("freeAskTick")(s, C, 9999);
  assert.ok(!s.free.knock, "不答就过去了");
  assert.deepEqual(s.rng, rng, "主线的骰子没动");
  let n = 0;
  for (let i = 0; i < 40; i++) { s.free.nextKnock = 0; G("freeAskTick")(s, C, 1); if (s.free.knock) { n++; assert.ok(!s.free.knocked.slice(0, -1).includes(s.free.knock.id), "近来问过的不再问"); delete s.free.knock; } }
  assert.ok(n > 20);
  s.free.knock = { n: 1, id: "ak_gone", role: "qing", left: 9 };
  G("lifeRepair")(s, C);
  assert.ok(!s.free.knock, "删了的问话撤掉");
}

// ---------- 3h. 十级往上还有功夫可长；一岁里停几回只记一条 ----------
{
  const s = lifeAt(40), id = anyone.id, e = () => s.persons.qing.pursuits[id];
  s.persons.qing.pursuits = { [id]: { xp: P.xp[9] + P.ring - 1, n: 900, lv: 10, from: 8, over: 10 } };
  const was = J(s.persons.qing.stats), t = G("pursuitRound")(s, C, "qing", anyone, first(id), { spark: 1, mate: null, nth: 0, at: "" }).t;
  assert.equal(t.ring, 1);
  assert.equal(e().lv, 10);
  assert.ok(Object.keys(was).some((k) => s.persons.qing.stats[k] > was[k] + P.levelStat * 0.4), "一层长一点本事");
  assert.equal(G("pursuitView")(s, C, "qing")[id][3], 1);
  assert.ok(s.log.some((l) => l.text.includes("功夫第 1 层")));
  const logs = () => s.log.filter((l) => l.free);
  let days = 0;
  for (let i = 0; i < 3; i++) { G("freeDo")(s, C, "qing", id, first(id).id); pass(s, 930); days += s.free.day; G("freeEnd")(s, C); }
  assert.equal(logs().length, 1, "同一岁只留一条");
  assert.equal(logs()[0].free.days, days, "天数加起来");
  s.turn = turnAtAge(43);
  G("worldStartDay")(s, C);
  assert.equal(G("freeDo")(s, C, "qing", id, first(id).id), null);
  pass(s, 930);
  G("freeEnd")(s, C);
  assert.equal(logs().length, 2);
  assert.notEqual(logs()[1].text.slice(4, 8), logs()[0].text.slice(4, 8), "换一种写法");
}

// ---------- 3i. 冲着 TA 的那几种：TA 得在跟前 ----------
{
  const nears = P.list.flatMap((k) => k.ways.filter((w) => w.near).map((w) => [k, w])), top = { xp: P.xp[9], n: 900, lv: 10, from: 8, over: 10 };
  assert.ok(nears.length >= 4);
  const at = (s, r) => s.world.actors[r];
  for (const [k, w] of nears) {
    const s = lifeAt(26);
    s.persons.qing.pursuits = { [k.id]: { ...top } };
    G("freePick")(s, C, "mei", anyone.id);
    s.free.who.mei.self = true;
    assert.equal(G("freeDo")(s, C, "qing", k.id, w.id), null);
    assert.equal(G("freeBring")(s, C, "qing", true), null);
    for (let i = 0; i < 400 && s.free.who.qing.st !== "do" || s.free.who.mei.st === "go"; i++) G("freeTick")(s, C, 0.1, 0.2, 3);
    const m = s.free.who.mei;
    assert.equal(at(s, "qing").y, at(s, "mei").y, w.id);
    assert.ok(Math.abs(at(s, "qing").x - at(s, "mei").x) < 135, `${w.id}：就在旁边`);
    if (w.near !== "hear") { assert.equal(m.id, w.near, "TA 在旁边做自己那样"); continue; }
    assert.equal(m.st, "hear");
    assert.equal(G("freeAct")(s, C, "mei").act, "listen");
    const n = J(s.persons.mei.pursuits ?? {})[k.id]?.n ?? 0;
    pass(s, 1200);
    assert.ok(s.free.day === 2 && s.free.who.mei.hear, "睡一觉起来接着听");
    assert.equal(J(s.persons.mei.pursuits ?? {})[k.id]?.n ?? 0, n, "听的那个不算练");
    G("freeStop")(s, "qing");
    pass(s, 2);
    assert.equal(s.free.who.mei.id, anyone.id, "听完回去做原来的");
    assert.ok(!s.free.who.mei.hear && s.free.who.mei.self);
  }
  // 说到 TA 的那几样，TA 在听才做得成；坐着听的不算一块儿弹；TA 没来也总有一样做得了
  for (const [k, w] of nears.filter(([, w]) => w.near === "hear")) for (const hear of [true, false]) {
    const s = lifeAt(26), said = new Set(), heard = new Set(w.says.mate ?? []);
    s.persons.qing.pursuits = { [k.id]: { ...top } };
    G("freeStart")(s);
    for (let i = 0; i < 80; i++) {
      const t = G("pursuitRound")(s, C, "qing", k, w, { spark: 1, mate: hear ? { id: k.id, way: "hear" } : null, nth: i, at: "", alone: !hear }).t;
      if (t.made) said.add(t.made.title);
      assert.ok(!heard.has(t.say), "一块儿弹的那几句不说");
    }
    for (const m of w.makes) if (m.with) assert.equal(said.has(m.title), hear && m.with.includes("hear"), `${m.title} ${hear}`);
    assert.ok(said.size >= 2, `${w.id} ${hear}`);
  }
  // TA 不在跟前：不冲着空气说话
  const [k, w] = nears[0], say = (alone) => { const s = lifeAt(26); s.persons.qing.pursuits = { [k.id]: { ...top } }; G("freeStart")(s); let n = 0; for (let i = 0; i < 30; i++) if (G("pursuitRound")(s, C, "qing", k, w, { spark: 1, mate: null, nth: i, at: "", alone }).t.say) n++; return n; };
  assert.equal(say(true), 0);
  assert.ok(say(false) > 5);
  // 替自己过的那个不会自己跑来弹给 TA 听
  const s = lifeAt(26);
  s.persons.mei.pursuits = { [k.id]: { ...top } };
  G("freeStart")(s);
  for (let i = 0; i < 40; i++) { G("freePick")(s, C, "mei", null); assert.ok(!nears.some(([, x]) => x.id === s.free.who.mei.way)); }
}

// ---------- 3g. 列表上能点的，就去得了：各种家境、各个岁数都有地方做 ----------
{
  const stuck = new Set();
  for (const age of [3, 4, 5, 6, 7, 9, 11, 13, 16, 18, 19, 22, 27, 35, 50, 68, 80]) for (const sd of [1, 2, 3, 4]) {
    const s = G("lifeCreate")(sd, C);
    for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
    s.turn = turnAtAge(age);
    G("worldStartDay")(s, C);
    for (const r of ROLES) {
      s.persons[r].pursuits = Object.fromEntries(P.list.map((k) => [k.id, { xp: 9999, n: 1, lv: 10, from: 3, over: 10 }])); // 级数不拦，只看地方
      for (const k of P.list) for (const w of k.ways) {
        if (G("pursuitCant")(s, C, r, k, w)) continue; // 列表上本来就是灰的
        const at = G("freePlace")(s, C, r, w), no = G("freeDo")(s, C, r, k.id, w.id);
        if (no) stuck.add(`${w.id}（${age} 岁）：${no}`);
        else if (at && age > 22 && w.spots.length > 1 && w.id.startsWith("mu_pn")) assert.ok(!/^class_|^middle_desk/.test(at.sp ?? ""), "大人不去占小学的琴");
      }
    }
  }
  assert.deepEqual([...stuck], [], "没地方做，给 spots 添一处");
  // 票上写「家里」的就在家做：不在家、这张图上又没有，回今晚睡的那处家，不去外头找更近的
  const s = lifeAt(14), a = s.world.actors.qing, w = P.list.flatMap((k) => k.ways).find((x) => x.id === "mu_gt_ask");
  const river = C.map.spots.find((x) => x.id === "river_rail"), stop = C.map.spots.find((x) => x.id === "class_desk");
  [a.x, a.y] = stop.at;
  assert.match(G("freePlace")(s, C, "qing", w).sp, /corner_qing$/, "放了学回家弹");
  [a.x, a.y] = river.at;
  assert.equal(G("freePlace")(s, C, "qing", w).sp, "river_rail", "人在河边就在河边弹");
}

// ---------- 3g2. 一轮做完伤着了停了手，同一跳又轮到来人：不抛错（真房间里会退回上一次存档） ----------
{
  const s = lifeAt(25), way = first(anyone.id).id;
  G("freeDo")(s, C, "qing", anyone.id, way);
  for (let i = 0; i < 400 && s.free.who.qing.st !== "do"; i++) G("freeTick")(s, C, 0.6, 0.2, 3);
  Object.assign(s.free.who.qing, { id: "没有的", m: 60 }); // 这一步 freeStep 会让他停手
  s.free.nextVisit = 0.01;
  G("freeTick")(s, C, 0.6, 0.2, 3);
  assert.ok(!s.free.who.qing, "停了手，日子照走");
}

// ---------- 3i. 盼头（part_aims.ts）：三样一直挂着、做成一样马上补一样、自己挑的留着；没人管的照脾气过（temper.ts） ----------
{
  const SPANS = ["now", "years", "life"], tick = (s, sec) => { const l = []; for (let t = 0; t < sec; t += 0.2) l.push(...G("freeTick")(s, C, 0.6, 0.2, 3).logs); return l; };
  const top = (s, id) => { const k = P.list.find((x) => x.id === id), w = k.ways.filter((x) => x.who !== "duo" && !x.near && !G("pursuitCant")(s, C, "qing", k, x)).sort((a, b) => b.lv - a.lv)[0]; assert.equal(G("freeDo")(s, C, "qing", id, w.id), null); };
  for (const [age, id] of [[10, "paint"], [25, "guitar"], [66, "read"]]) {
    let got = 0;
    for (const seed of [7, 1, 2]) {
      const s = lifeAt(age, seed);
      top(s, id);
      let all = 0, n = 0, hits = 0, was = 0, lv = 0;
      for (let i = 0; i < 1500; i++) {
        tick(s, 1);
        const v = G("partViews")(s, C, {}).part_aims, row = v.qing;
        n++; if (SPANS.every((k) => row[k])) all++;
        for (const k of SPANS) if (row[k]) { assert.ok(row[k][1].length <= 18 && row[k][2] >= 0 && row[k][2] <= 99, row[k].join()); if (row[k][5]) assert.equal(G("pursuitCant")(s, C, "qing", P.list.find((x) => x.id === row[k][5][0]), P.list.find((x) => x.id === row[k][5][0]).ways.find((w) => w.id === row[k][5][1])), null, "点一下就去的，去得了"); }
        if (row.now && row.years) assert.notEqual(row.now[0], row.years[0]);
        if (row.hit && row.hit[0] !== was) { was = row.hit[0]; hits++; assert.ok(row.hit[4] || row.hit[1] === "now", "成一样，马上有下一样"); }
        const e = s.persons.qing.pursuits?.[id];
        if (e?.lv > lv) { lv = e.lv; top(s, id); }
        if (s.free.who.qing?.id === id && e?.wall && !e.wall.how) G("wallChoose")(s, C, "qing", "grind");
        if (!s.free.who.qing) top(s, id);
      }
      assert.ok(all / n >= 0.95, `${age} 岁 ${id}：三样都在的时候占 ${Math.round((all / n) * 100)}%`);
      got += hits / 3;
      assert.deepEqual(J(JSON.parse(JSON.stringify(s))), J(s));
    }
    assert.ok(got >= 4, `${age} 岁 ${id}：二十五分钟里平均成了 ${got.toFixed(1)} 样`);
  }
  // 要等几年的：一环一环数，日子到了就轮到它；活不到那天的不提
  {
    const s = lifeAt(30, 5), p = s.persons.qing, read = (id) => G("aimRead")(s, C, "qing", id, 0, []);
    const far = read("al_tree");
    assert.ok(far.have === 0 && far.unit === "要过 21 年" && far.do[0] === "grow", JSON.stringify(far));
    p.pursuits = { grow: { lv: 4, xp: P.xp[3], done: { sapling: 1 }, at: { sapling: 28 }, wip: {} } };
    const near = read("al_tree"), bud = read("mk:grow:treeflower");
    assert.ok(near.unit === "要过 19 年" && near.have / near.need > 0.1 && bud.unit === "再过 1 年" && bud.have < bud.need, JSON.stringify([near, bud]));
    assert.ok(G("aimIds")(s, C, "qing", "years", []).includes("mk:grow:treeflower") && !G("aimIds")(s, C, "qing", "years", []).some((x) => /treefruit|treetall/.test(x)), "前一环没成，后一环不提");
    const old = lifeAt(72, 5);
    assert.equal(G("aimRead")(old, C, "qing", "al_rail", 0, []), null, "照不满三十年的不提");
  }
  // 自己挑的：换了事做也留着，做成了进长卷、打标记、不再冒出来
  const s = lifeAt(30, 9), p = () => s.persons.qing;
  top(s, "guitar"); tick(s, 5);
  const pool = G("partReply")(s, C, "qing", { part: "aims", list: true });
  assert.ok(SPANS.every((k) => pool[k].length <= 6) && pool.life.length >= 3);
  assert.equal(G("partHear")(s, C, "qing", { part: "aims", span: "life", id: "al_show" }), null, "点哪样挂哪样");
  assert.ok(G("partHear")(s, C, "qing", { part: "aims", span: "life", id: "没有的" }) && G("partHear")(s, C, "qing", { part: "aims", span: "x" }), "没有的挑不了");
  top(s, "read"); tick(s, 400);
  assert.deepEqual([p().aims.life.id, p().aims.life.mine], ["al_show", true], "自己挑的不会被换掉");
  const need = G("aimMake")(P.list.find((k) => k.id === "paint"), "show"), lv = Math.max(need.way.lv, need.make.lv), xp = { xp: P.xp[lv - 1], n: 9, lv, from: 20, over: lv, wip: {}, done: {} };
  p().pursuits = { ...p().pursuits, paint: xp }; tick(s, 3);
  assert.ok(p().aims.life.have / p().aims.life.need > 0.7, "练到能做就过了一大半");
  p().pursuits = { ...p().pursuits, paint: { ...xp, done: { show: 1 } } };
  const logs = tick(s, 3), hit = logs.find((l) => l.pursuit?.aim);
  assert.ok(hit && hit.text === P.aims.life.find((a) => a.id === "al_show").done && s.log.includes(hit), "做成那天进长卷");
  assert.ok(p().flags.includes("al_show") && p().aims.life.id !== "al_show" && !p().aims.life.mine);
  assert.ok(!G("partReply")(s, C, "qing", { part: "aims" }).life.some((r) => r[0] === "al_show"), "做成过的不再冒出来");
  // 这辈子的事坐一下午做不完：从头做起要一个钟头往上，或者得跨好些个岁数、等好些年
  {
    const x = lifeAt(20);
    for (const a of P.aims.life) { const r = G("aimRead")(x, C, "qing", a.id, 0, []); assert.ok(a.count?.ages ? r.left === undefined && r.unit === `0/${a.count.ages}` : r.need >= 180 || Number(/^要过 (\d+) 年$/.exec(r.unit ?? "")?.[1]) >= 10, `${a.id}：从头做起只要 ${Math.round(r.need)} 轮`); }
    const river = () => G("aimRead")(x, C, "qing", "al_river", 0, []);
    for (const [age, unit] of [[20, "1/8"], [20, "1/8"], [23, "2/8"]]) {
      x.turn = turnAtAge(age); G("worldStartDay")(x, C);
      assert.equal(G("freeDo")(x, C, "qing", "swim", "sp_sw_dip"), null);
      pass(x, 930); G("freeEnd")(x, C);
      assert.equal(river().unit, unit, "一个岁数只算一回");
    }
    x.turn = turnAtAge(75);
    assert.equal(river(), null, "剩下的岁数不够了，不提");
  }
  // 内容改了：悬着的摘掉
  p().aims = { ...p().aims, years: { ...p().aims.years, id: "mk:没有的:x" } };
  const notes = []; G("PART_AIMS").repair(s, C, notes);
  assert.ok(notes.length === 1 && !p().aims.years);

  // 脾气：胆子大的多半在外头跑，爱一个人待着的多半在看书画画；坐久了换一样
  const kinds = (nature) => {
    const got = {}, seen = new Set();
    for (let sd = 1; sd <= 12; sd++) {
      const x = lifeAt(25, sd);
      x.persons.mei.talentId = "none"; x.persons.mei.flags = x.persons.mei.flags.filter((f) => !f.startsWith("tal_"));
      const all = Object.fromEntries(C.nature.list.map((d) => [d.id, 0]));
      x.persons.mei.nature = { n: 40, off: { ...all, [nature]: 20 }, got: { ...all, [nature]: 16 }, exp: { ...all, [nature]: 6 } };
      G("freeStart")(x); G("freePick")(x, C, "mei", null);
      for (let i = 0; i < 300; i++) { for (let k = 0; k < 5; k++) G("freeTick")(x, C, 0.6, 0.2, 3); const d = x.free.who.mei; if (!d) { G("freePick")(x, C, "mei", null); continue; } const l = P.list.find((k) => k.id === d.id).line; got[l] = (got[l] ?? 0) + 1; seen.add(sd + d.id); }
    }
    const n = Object.values(got).reduce((a, b) => a + b, 0);
    return { share: (...ls) => ls.reduce((a, l) => a + (got[l] ?? 0), 0) / n, each: seen.size / 12 };
  };
  const bold = kinds("adventure"), alone = kinds("solitude");
  assert.ok(bold.share("sport") > alone.share("sport") + 0.2, `胆子大的在外头 ${bold.share("sport").toFixed(2)}，爱待着的 ${alone.share("sport").toFixed(2)}`);
  assert.ok(alone.share("read", "paint") > bold.share("read", "paint") + 0.2);
  assert.ok(bold.each >= 1.5, `五分钟里换过 ${bold.each.toFixed(1)} 样`);
}

// ---------- 3h. 口子（parts.ts）：借街坊那个口子接一个假的，走一遍每个钩子 ----------
{
  const part = G("PART_FOLK"), was = { ...part }, seen = { tick: 0, night: 0, round: 0, dawn: 0, picked: [] };
  let hot = null, slow = null;
  Object.assign(part, {
    keep: ["secret"],
    tick: (s, c, sec, min) => { seen.tick++; if (!min) seen.night++; },
    round: () => { seen.round++; },
    dawn: () => { seen.dawn++; return [{ kind: "note", text: "早起，隔壁在扫雪" }]; },
    asks: (s, c, r) => (r === "qing" ? [hot, slow].filter(Boolean) : []),
    picked: (s, c, r, id, i) => seen.picked.push([r, id, i]),
    boost: () => ({ x: 2, by: "新椅子" }),
    rest: (s, c, r, how) => (how === "dawn" ? { mood: 5 } : null),
    cant: (s, c, r, def, way) => (way.id === "zz" ? "人家没收你" : null),
    like: () => 0, view: () => ({ n: 7 }), sight: (s, c, r) => ({ mine: r }),
    hear: (s, c, r, b) => (b.ok ? null : "不行"),
  });
  try {
    const s = lifeAt(25), f = () => s.free, def = anyone, way = first(def.id), wait = (sec) => { for (let t = 0; t < sec; t += 0.2) G("freeTick")(s, C, 0.6, 0.2, 3); };
    assert.equal(G("pursuitCant")(s, C, "qing", def, { ...way, id: "zz" }), "人家没收你", "口子说做不了");
    G("freeDo")(s, C, "qing", def.id, way.id);
    assert.deepEqual(J(G("partBoost")(s, C, "qing", def, way)), { x: 1.3, by: "新椅子" }, "几个口子乘起来有顶");
    wait(25);
    assert.equal(f().who.qing.last.by, "新椅子", "升得快是谁帮的，写出来");
    // 急事马上摆，十分钟里不插第二件；真人叫的不管这条
    hot = { id: "fk_a", now: true, wait: 30, who: "aunt", text: "楼下喊你搭把手", options: [{ label: "去", text: "搬上去了", close: 1 }, { label: "回头", text: "改天" }] };
    wait(5);
    assert.equal(f().knock.id, "fk_a");
    assert.deepEqual(J([G("freeView")(s, C).knock.part, G("freeView")(s, C).knock.who, G("freeView")(s, C).knock.text]), ["folk", "aunt", "楼下喊你搭把手"], "字原样发给客户端");
    assert.ok(f().who.qing.st === "do" && f().knock.left <= 30, "手上的没停");
    assert.equal(G("freeAskPick")(s, C, "qing", 0), null);
    assert.deepEqual(J(seen.picked), [["qing", "fk_a", 0]]);
    wait(90);
    assert.ok(f().knock?.id !== "fk_a", "十分钟里不再插");
    hot = { ...hot, id: "fk_ta", ta: true };
    for (let i = 0; i < 60 && f().knock?.id !== "fk_ta"; i++) wait(2);
    assert.equal(f().knock.id, "fk_ta", "真人叫的随时到");
    // 不急的：跟平常那些问话排一个队。一小时里问话不过十来回
    delete f().knock; hot = { ...hot, id: "fk_b", ta: false }; slow = { ...hot, id: "fk_c", now: false };
    let n = 0, on = null;
    for (let t = 0; t < 3600; t += 1) { wait(1); const k = f().knock?.id ?? null; if (k && k !== on) n++; on = k; }
    assert.ok(n >= 6 && n <= 12, `一小时问了 ${n} 回`);
    assert.ok(seen.night > 0 && seen.dawn > 0 && seen.round > 20 && seen.tick > seen.night, "天黑也数秒，天亮有一声");
    // 走过去弄一下再回来接着做
    delete f().knock; hot = slow = null;
    for (let i = 0; i < 400 && f().who.qing.st !== "do"; i++) wait(1);
    const at = s.world.actors.qing, to = [at.x + 160, at.y];
    assert.equal(G("freeSend")(s, C, "qing", to, "cook", 4), null);
    assert.ok(G("freeSend")(s, C, "qing", to, "cook", 4), "正去着，不能再叫");
    let there = false;
    for (let i = 0; i < 300 && f().who.qing.err; i++) { wait(0.4); there ||= G("freeView")(s, C).who.qing.st === "err"; }
    assert.ok(there && !f().who.qing.err, "到了，弄完了");
    for (let i = 0; i < 60 && f().who.qing.st !== "do"; i++) wait(0.4);
    assert.deepEqual([f().who.qing.id, f().who.qing.st], [def.id, "do"], "回来接着做");
    assert.equal(G("partHear")(s, C, "qing", { part: "folk" }), "不行");
    assert.ok(G("partHear")(s, C, "qing", { part: "没有的" }), "没见过的口子不崩");
    assert.ok(G("partHides")("secret") && !G("partHides")("free"));
    assert.deepEqual(J(G("partViews")(s, C, {})).part_folk, { n: 7 });
    const v = {}; G("partSights")(s, C, "mei", v); assert.equal(v.part_folk.mine, "mei", "各看各的");
    assert.deepEqual(J(JSON.parse(JSON.stringify(s))), J(s), "存得下、读得回");
  } finally { for (const k of Object.keys(part)) delete part[k]; Object.assign(part, was); }
}

// ---------- 3f. 节奏：不闷、不啰嗦、问话八九分钟一回（tools/freebeat.mjs 量全套） ----------
{
  const s = lifeAt(25), SEC = 45 * 60, asks = [], beats = [0], said = {};
  let k = 0, visit = 0, on = "";
  G("freeDo")(s, C, "qing", anyone.id, first(anyone.id).id);
  for (let t = 0; t < SEC; t += 0.2) {
    G("freeTick")(s, C, 0.6, 0.2, 3);
    const d = s.free.who.qing, l = d.last;
    if (d.k !== k) {
      k = d.k;
      if (l.lv || l.made || l.step) beats.push(t);
      if (l.say) { assert.ok(said[l.say] === undefined || k - said[l.say] >= G("FREE_HUSH"), `「${l.say}」刚说过`); said[l.say] = k; }
    }
    if (s.free.visit && s.free.visit.n !== visit) { visit = s.free.visit.n; beats.push(t); }
    if (s.free.knock && s.free.knock.id !== on) { asks.push(t); beats.push(t); }
    on = s.free.knock ? s.free.knock.id : "";
  }
  const gap = (a) => a.slice(1).map((x, i) => x - a[i]);
  assert.ok(Math.max(...gap(beats)) < 180, `最长 ${Math.round(Math.max(...gap(beats)))} 秒没动静`);
  assert.ok(asks[0] > 200 && asks[0] < 400, "头几分钟先不问");
  assert.ok(gap(asks).length >= 3 && gap(asks).every((x) => x > 420 && x < 720), `问话隔 ${gap(asks).map(Math.round)} 秒`);
  // 答了问话正好够升级：升级跟着下一轮来，横幅和新做法不会丢
  const d = s.free.who.qing, e = s.persons.qing.pursuits[anyone.id];
  Object.assign(e, { xp: P.xp[1] - 11, lv: 1 });
  delete e.wall;
  Object.assign(d, { gift: 20, m: 59.9, st: "do" });
  s.persons.qing.needs = { ...s.persons.qing.needs, hunger: 90, energy: 90, mood: 60 };
  s.free.min = 700; s.free.night = 0;
  G("freeTick")(s, C, 0.6, 0.2, 3);
  assert.equal(s.free.who.qing.last.lv, 2);
  assert.equal(s.free.who.qing.gift, undefined, "只给一回");
  // 心情见了底，自己歇一会儿
  s.persons.qing.needs.mood = 5;
  G("freeTick")(s, C, 0.6, 0.2, 3);
  assert.equal(s.free.who.qing.st, "rest");
}

// ---------- 4. 主线那一天原样放回去 ----------
{
  const s = lifeAt(16), before = J(s);
  G("freeDo")(s, C, "qing", anyone.id, first(anyone.id).id);
  G("freePick")(s, C, "mei", anyone.id);
  assert.equal(s.free.who.mei.id, anyone.id, "叫着一起的，跟着做同一样");
  pass(s, 2 * 930);
  assert.ok(s.bond.close > before.bond.close, "一起做，亲近也长");
  const e = G("freeEnd")(s, C), after = J(s);
  assert.match(e.text, /16 岁上停了停，多过了 \d+ 天/);
  for (const k of ["world", "rng", "turn", "phase"]) assert.deepEqual(after[k], before[k], `${k} 一个字不差`);
  for (const r of ROLES) for (const k of ["hunger", "energy"]) assert.equal(after.persons[r].needs[k], before.persons[r].needs[k]);
  assert.equal(after.free, undefined);
  G("freeDo")(s, C, "qing", anyone.id, first(anyone.id).id);
  assert.equal(G("freeEnd")(s, C), null, "点开又关上，长卷上不留");
}

// ---------- 5. 平常日子里练也算；有顶 ----------
{
  const s = lifeAt(20), k = P.list.find((x) => x.counts.length), act = G("worldFindAction")(C, k.counts[0]);
  for (let i = 0; i < 200; i++) G("pursuitCount")(s, C, "qing", act, 1);
  assert.equal(G("pursuitLv")(s.persons.qing, k.id), P.autoTop, "自己过的日子最多练到这儿");
  assert.deepEqual(G("pursuitCount")(s, C, "qing", G("worldFindAction")(C, "eat"), 1).length, 0);
}

// ---------- 6. 换世、修存档、不泄露 ----------
{
  const s = lifeAt(20);
  G("freeDo")(s, C, "qing", anyone.id, first(anyone.id).id);
  pass(s, 3 * 930);
  s.persons.qing.pursuits[anyone.id].own = JSON.stringify({ secret: 1 });
  assert.ok(!JSON.stringify(G("pursuitSight")(s.persons)).includes("secret"));
  assert.ok(JSON.stringify(s.persons).includes("secret"), "只是不发，存档里还在");
  const n = G("legacyRebirth")(s, C);
  assert.ok(n.legacy.works.length >= 1 && n.legacy.works[0].name === "青", "做得最好的几件带着走");
  assert.equal(n.works, undefined);
  s.persons.qing.pursuits.gone = { xp: 5, n: 1, lv: 0, from: 3 };
  s.free.who.mei = { id: "gone", way: "x", st: "do", sp: null, to: [0, 0], m: 0, n: 0, spark: 0, k: 0 };
  const notes = G("lifeRepair")(s, C);
  assert.ok(notes.some((x) => x.includes("gone")));
  assert.ok(!s.persons.qing.pursuits.gone && !s.free.who.mei && s.free.who.qing);
}

// ---------- 7. 房间 ----------
function start(solo) {
  const { rpc, nk, record } = fakeNakama();
  const a = rpc("rpcLifelineCreate", qing.userId, { name: "小青", solo });
  if (!solo) rpc("rpcLifelineJoin", mei.userId, { code: a.code, name: "小梅" });
  const open = () => rpc("rpcLifelineOpen", qing.userId, { lifelineId: a.lifelineId });
  const R = room(nk, open().matchId), who = solo ? [qing] : [qing, mei];
  for (const p of who) assert.ok(R.attempt(p, { protocol: String(G("PROTOCOL_VERSION")) }).accept);
  R.join(who);
  R.loop(who.map((p) => R.msg(p, OP.ROLL, { confirm: true })));
  for (let n = 0; R.life().phase !== "life" && n < 150; n++) assert.ok(R.loop());
  const l = R.life();
  l.turn = turnAtAge(20);
  l.world.event = null;
  l.world.playing = false;
  l.world.fate = { mirror: null, qing: null, mei: null };
  const say = (p, body, op = OP.PURSUIT) => assert.ok(R.loop([R.msg(p, op, body)]));
  const run = (n) => { for (let i = 0; i < n; i++) assert.ok(R.loop()); };
  const world = () => { R.sent.length = 0; run(60); const m = R.sent.filter((x) => x.op === OP.WORLD); return m.map((x) => x.data).reduce((o, d) => Object.assign(o, d), {}); };
  const err = (p) => R.to(p, OP.ERROR).map((m) => m.data.message);
  return { R, say, run, world, err, nk, open, saved: () => record(a.lifelineId) };
}
const go = { do: anyone.id, way: first(anyone.id).id };
{
  const { R, say, run, world, err, saved } = start(true);
  assert.deepEqual(J(world().free), {}, "有这一栏，安装包才知道能点");
  const turn = R.life().turn, minute = R.life().world.minute;
  say(qing, go);
  run(900);
  const w = world();
  assert.equal(w.free.who.qing.id, anyone.id);
  assert.ok(w.free.who.mei.self, "电脑陪着的那个自己挑了一样");
  assert.equal(w.actors.qing.act, first(anyone.id).like, "人身上看得见动作");
  assert.ok(w.pursuit.qing[anyone.id][1] > 0);
  assert.deepEqual([R.life().turn, R.life().world.minute], [turn, minute], "岁数停着");
  say(qing, { spot: "desk_qing", once: true }, OP.ACT);
  assert.match(err(qing).at(-1), /停在这儿/);
  say(qing, { do: anyone.id, way: "mix" });
  assert.deepEqual(J(R.life().free.who.qing.mix), [R.life().free.who.qing.way], "轮着来");
  say(qing, go);
  assert.ok(!R.life().free.who.qing.mix, "点了哪一种就一直做那一种");
  say(qing, { ...go, mix: true });
  assert.equal(R.life().free.who.qing.mix[0], go.way, "从盼头点过来的，做完接着轮");
  say(qing, { stop: true });
  const day = R.life().free.min, k = R.life().persons.qing.pursuits[anyone.id].xp;
  run(300);
  assert.equal(R.life().free.min, day, "停了手，钟也停着，不催");
  assert.equal(R.life().persons.qing.pursuits[anyone.id].xp, k);
  say(qing, { do: anyone.id, way: go.way, duo: true });
  assert.equal(R.life().free.who.mei.id, anyone.id, "叫上 TA，TA 就跟来");
  say(qing, { spd: 7 });
  const m0 = R.life().free.min;
  run(20);
  assert.ok(R.life().free.min - m0 >= 13, "快进");
  R.leave([qing]);
  assert.equal(saved().life.free.day, 1, "走开了也存着");
  assert.ok(!JSON.stringify(R.sent.filter((x) => x.op === OP.SNAPSHOT)).includes('"keep":{"qing"'), "冻着的那一天不发出去");
  R.join([qing]);
  run(5);
  assert.ok(R.life().free.who.qing, "回来接着做");
  say(qing, { go: true });
  assert.equal(R.life().free, undefined);
  run(5);
  assert.equal(R.life().turn, turn);
}
{
  // 两个真人：一个想走，一个还想待
  const { R, say, err } = start(false);
  say(qing, go);
  say(mei, go);
  assert.equal(R.life().free.who.mei.id, anyone.id);
  say(mei, { go: true });
  assert.deepEqual(J(R.life().free.ask), { by: "mei", due: 1 + G("FREE_STAY"), more: 0 }, "TA 手上忙着：商量");
  say(qing, { stay: true });
  say(qing, { stay: true });
  say(qing, { stay: true });
  assert.match(err(qing).at(-1), /说好了/);
  assert.equal(R.life().free.ask.due, 1 + 3 * G("FREE_STAY"));
  say(mei, { spd: 7 });
  say(qing, { spd: 7 });
  let n = 0;
  while (R.life().free && n++ < 40000) R.loop();
  assert.ok(!R.life().free && n > 1000, "到时候就走，不用谁再按");
  say(qing, go);
  say(mei, { go: true });
  assert.ok(R.life().free, "TA 忙着，先问一声");
  say(qing, { go: true });
  assert.equal(R.life().free, undefined, "两个人都点头，这就走");
  say(qing, go);
  say(qing, { stop: true });
  say(mei, { go: true });
  assert.equal(R.life().free, undefined, "手上都没事，一个人点就走");
}
{
  // 弹给 TA 听：电脑陪着的直接坐过来，真人先问一声
  const near = P.list.flatMap((k) => k.ways.map((w) => [k, w])).find(([, w]) => w.near === "hear"), play = { do: near[0].id, way: near[1].id };
  for (const solo of [true, false]) {
    const { R, say, err } = start(solo);
    R.life().persons.qing.pursuits = { [near[0].id]: { xp: P.xp[9], n: 900, lv: 10, from: 8, over: 10 } };
    R.life().turn = turnAtAge(26);
    for (const r of ROLES) if (!R.life().persons[r].flags.includes("p_known")) R.life().persons[r].flags.push("p_known");
    R.sent.length = 0;
    say(qing, play);
    assert.equal(R.life().free.who.qing.way, near[1].id, err(qing).at(-1));
    const asked = R.sent.filter((m) => m.op === OP.PURSUIT && m.data.ask === "near");
    if (!solo) {
      assert.equal(asked.length, 1);
      assert.equal(asked[0].to.join(), mei.sessionId, "只问 TA");
      assert.ok(!R.life().free.who.mei, "没答应就不替 TA 过去");
      say(mei, { near: true });
    } else assert.equal(asked.length, 0);
    assert.ok(R.life().free.who.mei.hear, "坐过来听");
    if (!solo) { say(mei, { stop: true }); assert.ok(!R.life().free.who.mei, "不想听了就走开"); say(qing, { stop: true }); say(mei, { near: true }); assert.ok(!R.life().free.who.mei, "没人在弹，过不去"); }
  }
}
{
  // 这一段正在过的时候点了：记着，过完就去
  const { R, say } = start(true);
  R.life().world.playing = true;
  say(qing, go);
  assert.ok(R.life().free || R.state.freeing.want, "没白点");
  for (let i = 0; i < 400 && !R.life().free; i++) R.loop();
  assert.ok(R.life().free, "腾出空就去了");
}

// ---------- 6b. 名字当场换的那几样（pursuit_vary.ts），做成一样以后下一样起的头 ----------
{
  const s = lifeAt(25), def = P.list.find((k) => k.id === "paint"), way = def.ways.find((w) => w.id === "pt_sketch"), m = way.makes.find((x) => x.vary);
  const names = Array.from({ length: 29 }, (_, n) => G("varyFill")(s, C, "qing", m, n, m.title));
  assert.equal(new Set(names).size, 29, "二十九回一回一个名");
  assert.ok(names.every((x) => !/[{}]/.test(x) && x.length <= 14));
  assert.equal(G("varyFill")(s, C, "qing", m, 3, m.title), names[3], "同一回叫同一个名");
  s.persons.qing.pursuits = { paint: { xp: P.xp[3], n: 90, lv: 4, from: 8, over: 4, done: Object.fromEntries(way.makes.filter((x) => !x.vary).map((x) => [x.id, 9])), wip: {} } };
  G("freeDo")(s, C, "qing", "paint", "pt_sketch");
  let title = "", made = null, next = null;
  pass(s, 1800, () => { const d = s.free.who.qing, v = G("freeView")(s, C).who.qing; if (d.last?.made && !made) { made = d.last.made; next = v.make; } else if (!made) title = v.make[0]; });
  assert.equal(made.title, title, "做着的时候写的名字，就是做成那天的");
  assert.ok(s.works.some((w) => w.title === title && w.tag === "pencil"));
  assert.deepEqual(J(made.next), [next[0], next[1]], "卡上写的下一样，就是手上那样");
  assert.ok(made.next[1] >= 10, `下一样已经起了头：${made.next[1]}%`);
  // 带步子的，头一步不跳过
  for (const k of P.list) for (const w of k.ways) for (const x of w.makes) if (x.steps) { const n = Math.ceil(x.rounds * G("PURSUIT_LEAD")); assert.ok(n < x.rounds || x.rounds === 1); }
}

// ---------- 7. 轮着来（free_mix.ts）：点一下，会的几种自己换；想起自己做过的（pursuit_echo.ts） ----------
{
  const run = (id, age, min, each) => {
    const s = lifeAt(age), def = P.list.find((k) => k.id === id), w = G("mixNext")(s, C, "qing", def, []);
    assert.equal(G("freeDo")(s, C, "qing", id, w.id), null);
    s.free.who.qing.mix = [w.id];
    const used = [], says = [], ups = [];
    let k = -1;
    pass(s, min, () => {
      const d = s.free.who.qing;
      if (used.at(-1) !== d.way) used.push(d.way);
      if (d.last && d.k !== k) { k = d.k; if (d.last.say) says.push(d.last.say); if (d.last.lv) ups.push([d.last.open, G("pursuitWay")(def, d.way).name]); }
      each?.(d);
    });
    return { s, def, used, says, ups };
  };
  const a = run("guitar", 25, 3 * 930, (d) => assert.ok(d.mix[0] === d.way && !d.self, "一直是轮着的，睡醒了也是"));
  assert.ok(new Set(a.used).size >= 5, `三天里换过 ${new Set(a.used).size} 种`);
  const solo = a.ups.filter(([open]) => open.some((n) => { const w = a.def.ways.find((x) => x.name === n); return w.who !== "duo" && !w.near; }));
  assert.ok(solo.length >= 3 && solo.filter(([open, now]) => open.includes(now)).length >= solo.length * 0.7, "开了新的，多半这就去试；升级那一轮没丢");
  assert.ok(G("freeView")(a.s, C).who.qing.mix);
  assert.ok(a.says.some((x) => a.s.works.some((w) => x.includes(`「${w.title.replace(/[《》「」]/g, "")}」`))), "想得起自己做过的");
  assert.ok(a.says.every((x) => !/[{}]/.test(x) && x.length <= 40), "空都填上了");
  for (const k of P.list) for (const age of [8, 25, 66]) {
    if (age < k.ages[0] || age > k.ages[1]) continue;
    const s = lifeAt(age), w = G("mixNext")(s, C, "qing", k, []);
    if (w) assert.equal(G("freeDo")(s, C, "qing", k.id, w.id), null, `${k.name} ${age} 岁轮着来开得了头`);
  }
  // 伤着了不停手，换一种伤着也能干的
  const b = run("pingpong", 25, 930);
  b.s.persons.qing.flags = b.s.persons.qing.flags.concat(["inj_wrist"]);
  b.s.free.who.qing.way = "sp_pp_serve";
  assert.ok(G("mixSave")(b.s, C, "qing", "手腕扭了一下，拍子攥不住。养几天。"));
  assert.equal(G("pursuitCant")(b.s, C, "qing", b.def, G("pursuitWay")(b.def, b.s.free.who.qing.way)), null);
  assert.match(b.s.free.visit.text, /^手腕扭了一下，拍子攥不住，先去/);
  delete b.s.free.who.qing.mix;
  assert.equal(G("mixSave")(b.s, C, "qing", "x"), false, "没在轮着来的照旧停下");
}
console.log(`✓ 爱好：${P.list.length} 样，${P.list.reduce((n, k) => n + k.ways.length, 0)} 种做法；点一下一直做、岁数停着、两个人商量着走`);
