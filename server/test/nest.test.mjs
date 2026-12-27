// 攒家（server/src/nest.ts、part_home.ts，content/nest.yaml，docs/HOME.md 第七节）。钉住：
// 内容齐整，八处家样样有地方摆 / 说一声「攒这个」，钱够了自己搬回来，差一分都不搬 / 换样退钱、换下来的给 TA 或者卖掉 /
// 送进 TA 屋里、往 TA 攒的里添一把、住到一块儿合着用 / 小屋子放不下大件 / 手边的东西帮得上忙，有顶，出了门只剩带得走的 /
// 屋里几分、头一回到那一等 / 墙上挂的 / 电脑陪着的只花停下来挣的 / 没碰过家的人生一步不差 / 存档往返、内容改了摘得掉。
import assert from "node:assert/strict";
import { G, C, J, NAMES } from "./harness.mjs";

const ROLES = ["qing", "mei"], N = C.nest, HOMES = ["yard", "tongzi", "building", "compound", "villa", "nook", "newhome", "rental"];
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age >= age) return t; return -1; };
function lifeAt(age, sd = 11) {
  const s = G("lifeCreate")(sd, C, undefined, "c92");
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  for (const r of ROLES) s.persons[r].flags.push("p_known");
  s.turn = turnAtAge(age);
  G("worldStartDay")(s, C);
  s.world.fate = { mirror: null, qing: null, mei: null };
  return s;
}
const hear = (s, r, body) => G("partHear")(s, C, r, { part: "home", ...body });
const own = (s, r) => J(s.nest[r].got.map((g) => g.id));
const it = (id) => N.items.find((d) => d.id === id);
const near = (a, b) => assert.ok(Math.abs(a - b) < 0.051, `${a} ≈ ${b}`);

// ---------- 0. 内容 ----------
{
  assert.ok(N.items.length >= 70, `${N.items.length} 样`);
  assert.ok(N.items.filter((d) => !d.house && d.minAge >= 28).length >= 16, "三十往后还有得添");
  for (const [slot, all] of Object.entries(Object.groupBy(N.items.filter((d) => !d.house), (d) => d.slot))) {
    const up = all.sort((a, b) => a.price - b.price);
    for (let i = 1; i < up.length; i++) assert.ok(up[i].nice > up[i - 1].nice && Object.entries(up[i - 1].x ?? {}).every(([k, v]) => (up[i].x?.[k] ?? 0) >= v), `${slot}：${up[i].name} 样样不比 ${up[i - 1].name} 差`);
  }
  assert.deepEqual(Object.keys(N.rooms).sort(), [...HOMES].sort(), "八处住处都写了");
  assert.ok(N.items.filter((d) => d.price <= 6).length >= 15 && N.items.filter((d) => d.price >= 40).length >= 5, "小件大件都有");
  const line = (l) => N.items.filter((d) => Object.keys(d.x ?? {}).some((k) => k === l || C.pursuits.list.some((h) => h.id === k && h.line === l))).length;
  for (const l of ["study", "read", "music", "paint", "sport"]) assert.ok(line(l) >= 4, `${l} 有东西帮得上忙`);
}

// ---------- 1. 攒着哪样，到了钱自己搬回来 ----------
{
  const s = lifeAt(24), p = s.persons.qing, d = it("guitargood");
  p.money = d.price - 1;
  assert.equal(hear(s, "qing", { want: d.id }), null);
  assert.deepEqual(own(s, "qing"), [], "差一块不搬");
  const aim = G("nestAims")(s, C, "qing")[0];
  assert.deepEqual([aim.have, aim.need, aim.span], [d.price - 1, d.price, "years"]);
  p.money = d.price + 3;
  const logs = G("nestDay")(s, C, false);
  assert.deepEqual(own(s, "qing"), [d.id]);
  near(p.money, 3);
  assert.ok(p.flags.includes("nb_guitargood") && logs[0].home.nest && s.log.some((l) => l.text === d.text));
  assert.equal(s.nest.qing.want, undefined);
  assert.equal(s.nest.news.at(-1).kind, "buy");
  assert.equal(hear(s, "qing", { want: d.id }), "已经有了");
  assert.equal(hear(s, "qing", { buy: "guitarold" }), "家里那样更好");
  assert.equal(hear(s, "qing", { buy: "record" }), "兜里还不够");
  p.money = 0;
  hear(s, "qing", { want: "oils" });
  assert.equal(hear(s, "qing", { want: "oils" }), null);
  assert.equal(s.nest.qing.want, undefined, "再点一下是不攒了");
}

// ---------- 2. 换下来的：送过去，或者卖掉 ----------
{
  const s = lifeAt(24), p = s.persons.qing;
  p.money = 60;
  hear(s, "qing", { buy: "guitarold" });
  hear(s, "qing", { buy: "guitargood" });
  assert.deepEqual(own(s, "qing"), ["guitargood"], "一个位子一样");
  assert.equal(s.nest.qing.old, "guitarold");
  const ask = G("PART_HOME").asks(s, C, "qing")[0];
  assert.equal(ask.options.length, 2);
  G("PART_HOME").picked(s, C, "qing", ask.id, 0);
  assert.deepEqual(own(s, "mei"), ["guitarold"]);
  assert.equal(s.nest.qing.old, undefined);
  hear(s, "qing", { buy: "easel" });
  hear(s, "qing", { buy: "oils" });
  const was = p.money;
  G("nestDay")(s, C, false);
  near(p.money, was + it("easel").price * G("NEST_RESALE"));
  assert.equal(s.nest.qing.old, undefined, "没人答，第二天卖了");
  assert.equal(hear(s, "qing", { sell: "oils" }), null);
  assert.deepEqual(own(s, "qing"), ["guitargood"]);
}

// ---------- 3. 送 TA、一起凑、退钱 ----------
{
  const s = lifeAt(26), q = s.persons.qing, m = s.persons.mei;
  q.money = 50; m.money = 10;
  const close = s.bond.close;
  assert.equal(hear(s, "qing", { gift: "record" }), null);
  assert.deepEqual(own(s, "mei"), ["record"]);
  near(q.money, 50 - it("record").price);
  assert.ok(s.bond.close > close && q.flags.includes("nest_gift") && m.flags.includes("nest_gifted"));
  assert.ok(s.nest.news.at(-1).text.includes(q.name) && s.nest.news.at(-1).text.includes("唱片机"));
  // 凑
  q.money = 30; m.money = 4;
  hear(s, "mei", { want: "guitargood" });
  assert.equal(hear(s, "qing", { chip: 5 }), null);
  near(q.money, 25);
  assert.equal(s.nest.mei.pot.qing, 5);
  hear(s, "mei", { want: "erhu" });
  near(q.money, 30);
  hear(s, "qing", { chip: 999 });
  assert.deepEqual(own(s, "mei"), ["record", "erhu"], "添够了当场搬");
  near(q.money, 30 - it("erhu").price);
  assert.ok(q.flags.includes("nest_both") && m.flags.includes("nest_both"));
  assert.equal(hear(s, "qing", { chip: 1 }), "TA 这会儿没在攒什么");
  // 不认识的送不了
  const z = lifeAt(12, 9);
  for (const r of ROLES) z.persons[r].flags = z.persons[r].flags.filter((f) => f !== "p_known");
  z.persons.qing.money = 50;
  assert.ok(hear(z, "qing", { gift: "ball" }));
}

// ---------- 4. 年纪、年份、屋子大小 ----------
{
  const s = lifeAt(24), at = G("nestAt")(s, C, "qing"), p = s.persons.qing, small = N.rooms[at].small;
  p.money = 500;
  N.rooms[at].small = true;
  try {
    assert.equal(hear(s, "qing", { buy: "piano" }), "这屋子小，放不下");
    N.rooms[at].small = false;
    assert.equal(hear(s, "qing", { buy: "piano" }), null);
    N.rooms[at].small = true;
    assert.ok(!G("nestHere")(s, C, "qing").some((x) => x.def.id === "piano"), "搬进小屋先存着");
    assert.equal(G("nestBoost")(s, C, "qing", C.pursuits.list.find((k) => k.id === "piano")).x, 1);
  } finally { N.rooms[at].small = small; }
  assert.match(hear(lifeAt(10), "qing", { buy: "sofa" }), /岁再说/);
}

// ---------- 5. 帮得上忙，有顶 ----------
{
  const s = lifeAt(24), p = s.persons.qing, guitar = C.pursuits.list.find((k) => k.id === "guitar"), read = C.pursuits.list.find((k) => k.id === "read");
  p.money = 900;
  const b = (d) => J(G("nestBoost")(s, C, "qing", d));
  assert.equal(b(guitar).x, 1);
  hear(s, "qing", { buy: "guitargood" });
  assert.deepEqual(b(guitar), { x: 1.15, by: "好琴帮的忙" });
  for (const id of ["stand", "metro", "chairgood", "record", "shelfwall", "lampfloor", "globe"]) hear(s, "qing", { buy: id });
  assert.equal(b(guitar).x, 1 + G("NEST_CAP"));
  assert.equal(b(read).x, 1 + G("NEST_CAP"));
  assert.ok(Object.keys(G("nestRest")(s, C, "qing", "sit")).length, "歇着缓得快");
  s.world.actors.qing.y = 99999;
  assert.deepEqual(b(guitar), { x: 1.15, by: "好琴帮的忙" }, "琴背得出门");
  assert.equal(b(read).x, 1);
  assert.deepEqual(J(G("nestRest")(s, C, "qing", "sit")), {});
}

// ---------- 6. 住到一块儿：合着用，合着算 ----------
{
  const s = lifeAt(33);
  for (const r of ROLES) { s.persons[r].flags.push("p_married", "home_own"); s.persons[r].money = 100; }
  assert.equal(G("nestAt")(s, C, "qing"), "newhome");
  assert.equal(G("nestShared")(s, C), true);
  hear(s, "qing", { buy: "guitargood" });
  hear(s, "mei", { buy: "oils" });
  const v = J(G("PART_HOME").view(s, C));
  assert.deepEqual(v.qing.put, v.mei.put);
  assert.ok(v.shared && v.qing.put.includes("guitargood") && v.qing.put.includes("oils"));
  assert.match(hear(s, "mei", { buy: "guitarold" }), /更好/);
  assert.match(hear(s, "mei", { gift: "ship" }), /住在一块儿/);
  assert.equal(G("nestInSlot")(s, C, "qing", "aircon").own, false, "新楼里本来就有空调");
}

// ---------- 7. 几分、几等、墙上挂的 ----------
{
  const s = lifeAt(30), p = s.persons.qing;
  p.money = 900;
  G("nestSettle")(s, C);
  const k0 = s.nest.qing.rank, mood = p.needs.mood;
  assert.ok(!p.flags.some((f) => /^nest_\d/.test(f)), "生来那间屋不算自己攒的");
  for (const d of N.items) hear(s, "qing", { buy: d.id });
  assert.ok(s.nest.qing.rank > k0 && p.flags.includes(`nest_${s.nest.qing.rank}`));
  assert.ok(p.needs.mood >= mood);
  s.works = [["paint", 80], ["paint", 60], ["paint", 90], ["run", 40], ["guitar", 55], ["read", 30]].map(([id, q], i) => ({ id: i + 1, p: id, m: "x", by: i === 5 ? "mei" : "qing", age: 20, turn: 3, title: "甲", q, tag: "", at: "" }));
  const score = G("nestScore")(s, C, "qing");
  G("nestDay")(s, C, false);
  assert.deepEqual(J(s.nest.qing.hang), [3, 1, 5, 4], "挑最好的，一条线两件");
  assert.deepEqual(J(s.nest.mei.hang), [6]);
  assert.ok(G("nestScore")(s, C, "qing") > score);
  assert.equal(hear(s, "qing", { pin: 2 }), null);
  assert.equal(s.nest.qing.hang[0], 2);
}

// ---------- 8. 电脑陪着的：只花停下来挣的，一岁匀一点家用；人定过的不替他花 ----------
{
  const s = lifeAt(26), k = C.pursuits.list.find((d) => d.id === "guitar");
  G("freeStart")(s);
  s.persons.mei.money = 80; s.persons.qing.money = 80;
  let bought = 0;
  for (let i = 0; i < 40; i++) {
    G("PART_HOME").round({ s, c: C, role: "mei", def: k, way: k.ways[0], t: { money: 1 }, self: true });
    s.persons.mei.money += 1;
    const was = s.persons.mei.money;
    G("nestPal")(s, C, "mei");
    bought += was - s.persons.mei.money;
    assert.ok(s.nest.mei.jar >= -0.01);
  }
  assert.ok(own(s, "mei").length >= 3, `自己添了 ${own(s, "mei")}`);
  assert.ok(bought <= 40 + 6.1 + 0.5, `只花挣的那 40 和匀出来的 6，花了 ${bought}`);
  s.nest.qing.jar = 50; s.nest.qing.mine = true;
  G("nestPal")(s, C, "qing");
  assert.equal(s.nest.qing.jar, 50);
}

// ---------- 9. 没碰过家的人生一步不差；存档往返；内容改了摘得掉 ----------
{
  const s = lifeAt(20);
  assert.equal(G("nestDay")(s, C, false).length, 0);
  assert.equal(s.nest, undefined, "主线不起头");
  G("PART_HOME").view(s, C);
  assert.equal(s.nest, undefined, "看一眼不算");
  s.persons.qing.money = 50;
  hear(s, "qing", { buy: "cat" });
  hear(s, "qing", { want: "scope" });
  hear(s, "mei", { chip: 1 });
  assert.deepEqual(J(JSON.parse(JSON.stringify(s.nest))), J(s.nest));
  s.nest.qing.got.push({ id: "nosuch", age: 3, by: "qing" });
  s.nest.mei.want = "nosuch"; s.nest.mei.pot = { qing: 7 };
  const m = s.persons.qing.money, notes = [];
  G("nestRepair")(s, C, notes);
  assert.deepEqual(own(s, "qing"), ["cat"]);
  assert.equal(s.nest.mei.want, undefined);
  near(s.persons.qing.money, m + 7);
  assert.equal(notes.length, 2);
  assert.ok(G("nestWorth")(s, C, "qing") > 0);
  assert.ok(Array.from(G("lifeParts")()).some((x) => x.key === "home" && x.keep.includes("nest")), "快照里不原样发");
}
// ---------- 换房子 ----------
{
  const s = lifeAt(33), p = s.persons.qing, bed = (r) => G("worldHomeBed")(s, C, r).id, homes = Object.fromEntries(C.map.scenes.map((x) => [x.id, x]));
  s.abode = { qing: "yard", mei: "building" };
  assert.equal(bed("qing"), "yard_bed_qing");
  p.money = 119;
  assert.equal(hear(s, "qing", { buy: "piano" }), "这屋子小，放不下");
  assert.equal(hear(s, "qing", { buy: "housefloor" }), "兜里还不够");
  assert.equal(hear(s, "mei", { gift: "housefloor" }), "房子得自己搬，往 TA 攒的那份里添就是");
  assert.equal(hear(s, "qing", { want: "housefloor" }), null);
  s.persons.mei.money = 20;
  assert.equal(hear(s, "mei", { chip: 5 }), null);
  assert.equal(s.nest.qing.at, "building", "TA 添的那几块凑够了，当场就搬");
  near(p.money, 4);
  near(s.persons.mei.money, 15);
  assert.equal(bed("qing"), "bed_qing");
  assert.ok(s.nest.news.at(-1).kind === "move" && s.nest.news.at(-1).text.includes("一开门，对面就是"), "搬到了 TA 对门");
  assert.equal(hear(s, "qing", { want: "housefloor" }), "就住在这儿");
  assert.equal(G("nestPrice")(s, C, "qing", it("houseflat")), 230 - 96, "旧房抵八成");
  p.money = 1000;
  assert.equal(hear(s, "qing", { buy: "piano" }), null, "屋子大了，钢琴进得来");
  assert.equal(hear(s, "qing", { buy: "bike" }), null);
  assert.equal(G("birthSceneLock")(s, homes.villa, "qing"), "这儿没有认识的人");
  assert.equal(hear(s, "qing", { want: "sofa" }), null);
  p.money = 1000;
  assert.equal(hear(s, "qing", { buy: "housevilla" }), null);
  near(p.money, 1000 - (720 - 96));
  assert.equal(bed("qing"), "villa_bed_qing");
  assert.equal(G("birthSceneLock")(s, homes.villa, "qing"), null, "自己家进得去");
  assert.equal(G("birthSceneLock")(s, homes.villa, "mei"), null, "认识的来串门也行");
  assert.equal(G("birthSceneLock")(s, homes.yard, "qing"), null, "爸妈的老屋还回得去");
  const zone = C.map.zones.find((z) => z.scene === "villa" && z.owner === "qing");
  assert.ok(!G("birthZoneShut")(s, zone, "qing") && G("birthZoneShut")(s, zone, "mei"));
  assert.equal(hear(s, "qing", { buy: "housecourt" }), "现在住的更好");
  const put = J(G("nestView")(s, C)).qing;
  assert.ok(put.put.includes("bike"), "东西跟着搬");
  assert.ok(put.base.includes("pianogrand") && !put.put.includes("piano") && put.own.includes("piano"), "洋楼里本来就有更好的琴，自己那台先存着");
  assert.equal(hear(s, "qing", { buy: "pianogrand" }), "家里有了");
  // 成了一家：一块儿搬，两份合着摆
  for (const r of ROLES) s.persons[r].flags.push("p_married");
  assert.equal(bed("mei"), "villa_bed_qing");
  assert.ok(!G("birthZoneShut")(s, zone, "mei"));
  assert.equal(G("nestView")(s, C).shared, true);
  assert.ok(G("nestWorth")(s, C, "qing") >= 520);
  const t = J(s);
  t.nest.qing.house = "gone";
  G("lifeRepair")(t, C);
  assert.equal(t.nest.qing.at, undefined, "内容里没有这处了：搬回去");
  // 三十岁之前不谈房子
  const y = lifeAt(26);
  y.persons.qing.money = 900;
  assert.equal(hear(y, "qing", { buy: "houseflat" }), "30 岁再说");
}

// ---------- 屋里的东西惹出来的事 ----------
{
  const s = lifeAt(33), p = s.persons.qing, asks = () => G("nestAsks")(s, C, "qing").map((a) => a.id), at = (id) => N.asks.find((a) => a.id === id);
  s.abode = { qing: "building", mei: "building" };
  G("worldStartDay")(s, C);
  p.money = 200;
  assert.ok(asks().includes("nt_strayca") && !asks().includes("nt_catfish"), "没猫的时候猫会自己跟进来");
  G("nestPicked")(s, C, "qing", "nt_strayca", 1);
  assert.deepEqual(own(s, "qing").length, 0, "送出去就没有");
  G("nestPicked")(s, C, "qing", "nt_strayca", 0);
  assert.deepEqual(own(s, "qing"), ["cat"], "留下：白得一只");
  near(p.money, 200);
  assert.ok(!asks().includes("nt_strayca"));
  hear(s, "qing", { buy: "fish" });
  hear(s, "qing", { buy: "guitarold" });
  assert.ok(asks().includes("nt_catfish") && asks().includes("nt_guitar"), "猫和鱼碰到了一块儿");
  const was = p.money;
  G("nestPicked")(s, C, "qing", "nt_guitar", 0);
  near(p.money, was + it("guitarold").price);
  assert.ok(!own(s, "qing").includes("guitarold") && !asks().includes("nt_guitar"));
  s.world.actors.qing.y += 5000; // 人不在家：不问
  assert.equal(asks().length, 0);
  assert.ok(N.asks.length >= 24 && at("nt_visitors").rank === 3);
  for (const d of N.asks) for (const id of d.needs ?? []) assert.ok(it(id));
}

// ---------- 上一世留下的那样 ----------
{
  const s = lifeAt(60), p = s.persons.qing;
  p.money = 1000; s.persons.mei.money = 1000;
  for (const id of ["clock", "guitargood", "cat", "sofa"]) hear(s, "qing", { buy: id });
  assert.equal(J(G("nestKeep")(s, C, "qing")).id, "clock", "跟得最久的；猫和沙发传不下去");
  assert.match(G("nestKeepText")(s, C, "qing"), /座钟/);
  assert.equal(G("nestKeepText")(s, C, "mei"), "");
  if (!p.flags.includes("p_known")) for (const r of ROLES) s.persons[r].flags.push("p_known");
  assert.equal(hear(s, "mei", { gift: "vaseblue" }), null);
  assert.deepEqual(J(G("nestKeep")(s, C, "qing")), { id: "vaseblue", who: p.name, n: 1, ta: s.persons.mei.name }, "TA 送的在前");
  // 下一世：七岁以前不提，七岁在屋里翻出来
  const n = lifeAt(5);
  delete n.nest;
  G("nestCarry")(s, C, n);
  assert.deepEqual(Object.keys(n.keepsake), ["qing"]);
  assert.equal(G("nestDay")(n, C, false).length, 0);
  while (G("lifeTimeAt")(n.turn).age < 7) n.turn++;
  const logs = G("nestDay")(n, C, false);
  assert.ok(logs[0].text.includes("青花大瓶") && logs[0].text.includes(p.name) && logs[0].text.includes("送给"), logs[0]?.text);
  assert.ok(n.persons.qing.flags.includes("nest_kept") && !n.keepsake.qing);
  assert.equal(J(G("nestView")(n, C)).qing.past, "vaseblue");
  assert.ok(J(G("nestView")(n, C)).qing.put.includes("vaseblue") && n.nest.news.some((x) => x.kind === "past"));
  assert.equal(hear(n, "qing", { sell: "vaseblue" }), "上辈子留下的，舍不得");
  assert.equal(G("nestDay")(n, C, false).length, 0, "只翻出来一回");
  assert.deepEqual(J(JSON.parse(JSON.stringify(n))), J(n));
  // 再传一世：背面的名字越刻越多
  const k = J(G("nestKeep")(n, C, "qing"));
  assert.ok(k.id === "vaseblue" && k.n === 2 && !k.ta);
  const m = lifeAt(9); delete m.nest;
  G("nestCarry")(n, C, m);
  assert.match(G("nestDay")(m, C, false)[0].text, /一串名字/);
  // 走得早、还没翻出来的，接着往下留；内容里没有了的摘掉
  const q = lifeAt(4); delete q.nest; q.keepsake = { qing: { id: "globe", who: "甲", n: 1 }, mei: { id: "nosuch", who: "乙", n: 1 } };
  const notes = []; G("nestRepair")(q, C, notes);
  assert.ok(notes.length === 1 && !q.keepsake.mei);
  const z = {}; G("nestCarry")(q, C, z);
  assert.equal(z.keepsake.qing.id, "globe");
}

// ---------- 街坊给的：处成老交情自己送上门，买不来、卖不掉 ----------
{
  const gifts = N.items.filter((d) => d.folk);
  assert.deepEqual(gifts.map((d) => d.folk).sort(), C.folk.folks.map((f) => f.id).sort(), "十二位一人一样");
  const s = lifeAt(30), p = s.persons.qing, day = () => G("nestDay")(s, C, false).filter((e) => e.home?.item), box = it("tinbox");
  G("folkSync")(s, C);
  p.money = 900;
  for (const r of ROLES) s.persons[r].flags = s.persons[r].flags.filter((f) => !/^fk_/.test(f)); // 从三岁补到现在，有自己处深了的：从头来
  assert.ok(s.folk.who.tian && !s.folk.who.tian.gone);
  s.folk.who.tian.st = "";
  assert.match(G("nestCant")(s, C, "qing", "tinbox"), /田壮处成老交情/);
  assert.ok(hear(s, "qing", { buy: "tinbox" }) && hear(s, "qing", { want: "tinbox" }), "有钱也买不来");
  assert.equal(p.money, 900);
  assert.equal(day().length, 0, "没处到不送");
  p.flags.push("fk_tian_3");
  s.folk.who.tian.st = ";away";
  assert.equal(day().length, G("folkHere")(s.folk.who.tian) ? 1 : 0, "人在外地，等回来");
  if (!s.nest.qing.got.length) { s.folk.who.tian.st = ""; assert.equal(day()[0].text, box.text); }
  assert.ok(p.flags.includes("nb_tinbox") && p.flags.includes("nest_folk"));
  assert.ok(!s.nest.mei.got.some((g) => g.id === "tinbox"), "谁处的归谁");
  assert.equal(day().length, 0, "只送一回");
  assert.equal(s.nest.news.at(-1).kind, "folk");
  assert.ok(J(G("nestView")(s, C)).qing.put.includes("tinbox"), "摆出来了");
  assert.equal(hear(s, "qing", { sell: "tinbox" }), "人家送的，不卖");
  assert.ok(own(s, "qing").includes("tinbox"));
  // 一天一样；人走了的没赶上，丁大爷那副棋是人走了才留下的
  p.flags.push("fk_fang_3", "fk_yuan_3", "fk_ding_chess");
  s.folk.who.fang.st = ""; s.folk.who.yuan.gone = [29, "died"]; s.folk.who.ding.gone = [28, "died"];
  const got = []; for (let i = 0; i < 5; i++) { const d = day(); assert.ok(d.length <= 1); got.push(...d.map((e) => e.home.item)); }
  assert.deepEqual(J(got).sort(), ["errata", "oldchess"]);
  assert.equal(G("nestWorth")(s, C, "qing"), 0, "不算家底");
  assert.deepEqual(J(JSON.parse(JSON.stringify(s))), J(s));
}

console.log("✓ nest");
