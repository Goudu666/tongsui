// 钱怎么写给人看（docs/MONEY.md，server/src/money.ts）。
// 钉住这几件事：十八岁起按年算 / 写法（块、万、不进位）/ 规则里的数一个没动、只有给人看的那句话变了 /
// 服务器和客户端是同一套（两个常数、同一组例子）/ 关口上锁着的路、学费、垫钱那句话都走这里。
import assert from "node:assert/strict";
import { readFileSync } from "node:fs";
import { G, C, NAMES } from "./harness.mjs";

const ROLES = ["qing", "mei"];
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age === age) return t; return -1; };
const text = G("moneyText");
const ms = (id) => C.events.find((e) => e.id === id);

function lifeAt(seed, age) {
  const s = G("lifeCreate")(seed, C);
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  s.turn = turnAtAge(age);
  G("worldStartDay")(s, C);
  return s;
}

// ---------- 1. 岁数定写法 ----------
{
  assert.equal(G("MONEY_YEAR"), 300);
  assert.equal(G("MONEY_ADULT_AGE"), 18);
  assert.equal(G("moneyGrown")(lifeAt(1, 17)), false, "十七岁还论块");
  assert.equal(G("moneyGrown")(lifeAt(1, 18)), true, "十八岁起按年算");
  assert.equal(G("lifeTimeAt")(turnAtAge(18)).stage, "young", "按年算和「一个日子顶一年」是同一天开始的");
  console.log("✓ 十八岁起按年算，和青年阶段同一天开始");
}

// ---------- 2. 写法：和客户端 ui/money.gd、client/tests/unit_money.gd 是同一组例子 ----------
const CASES = [
  [3, false, "3 块"], [23.4, false, "23 块"],
  [1, true, "300 块"], [24, true, "7200 块"], [33, true, "9900 块"], [34, true, "1.02 万"],
  [200, true, "6 万"], [230, true, "6.9 万"], [175, true, "5.25 万"], [199, true, "5.97 万"],
  [1000, true, "30 万"], [4000, true, "120 万"], [-2, true, "600 块"],
];
{
  for (const [u, grown, want] of CASES) assert.equal(text(u, grown), want, `moneyText(${u}, ${grown})`);
  // 规则里的整数乘三百都是整百：写成万两位小数正好写得尽，差一块的两个数写出来一定不一样
  for (let u = 34; u < 2000; u++) assert.notEqual(text(u, true), text(u + 1, true), `${u} 和 ${u + 1} 写出来不能一样`);
  console.log(`✓ 写法：小时候论块 / 成年以后乘三百 / 上万写万、两位小数不进位（${CASES.length} 个例子，34~2000 挨着的数写出来都不一样）`);
}

// ---------- 3. 客户端是同一套 ----------
{
  const gd = readFileSync(new URL("../../client/scripts/ui/money.gd", import.meta.url), "utf8");
  assert.equal(Number(/const YEAR := (\d+)/.exec(gd)[1]), G("MONEY_YEAR"), "client/scripts/ui/money.gd 的 YEAR");
  assert.equal(Number(/const ADULT_AGE := (\d+)/.exec(gd)[1]), G("MONEY_ADULT_AGE"), "client/scripts/ui/money.gd 的 ADULT_AGE");
  const unit = readFileSync(new URL("../../client/tests/unit_money.gd", import.meta.url), "utf8");
  for (const [u, grown, want] of CASES) {
    if (u < 0 || !Number.isInteger(u)) continue;
    assert.ok(unit.includes(`Money.text(${u}, ${grown}), "${want}"`), `client/tests/unit_money.gd 也钉着 Money.text(${u}, ${grown}) == "${want}"`);
  }
  console.log("✓ 客户端 ui/money.gd 两个常数对得上，单测钉的是同一组例子");
}

// ---------- 4. 规则没动：同一个人同一条路，走不走得了不看 grown，只有那句话不一样 ----------
{
  const settle = ms("m_settle");
  const buy = settle.options.find((o) => (G("lifeOptionWeights")(settle, o).money || 0) > 0 && G("lifeOptionMin")(o, { flags: [] }) > 0);
  assert.ok(buy, "安家那一关有一条看积蓄的路");
  const s = lifeAt(2, 30);
  const p = s.persons.qing;
  p.flags = p.flags.filter((f) => !(buy.requires?.notFlags || []).includes(f)).concat(buy.requires?.flags || []);
  const line = G("lifeOptionMin")(buy, p);
  p.money = line - 1;
  const kid = G("lifeOptionLock")(settle, buy, p, 0, undefined, false);
  const grown = G("lifeOptionLock")(settle, buy, p, 0, undefined, true);
  assert.equal(kid, `积蓄 ${line - 1} 块，要 ${line} 块`, "不按年：原样");
  assert.equal(grown, `积蓄 ${text(line - 1, true)}，要 ${text(line, true)}`, "按年：两个数都乘三百");
  assert.match(grown, /积蓄 [\d.]+ 万，要 [\d.]+ 万/, `三十岁安家是几万的事：${grown}`);
  p.money = line;
  assert.equal(G("lifeOptionLock")(settle, buy, p, 0, undefined, true), null, "够了就不锁，和写法无关");
  assert.equal(G("lifeOptionLock")(settle, buy, p, 0, undefined, false), null);
  console.log(`✓ 规则没动：差一块的照旧锁着，只是那句话从「${kid}」变成「${grown}」`);
}

// ---------- 5. 真的关口上：三十岁的锁写的是按年的数，十二岁的照旧 ----------
{
  const s = lifeAt(3, 30);
  for (const r of ROLES) s.persons[r].money = 0;
  s.world.event = { eventId: "m_settle", kind: "milestone", roles: ROLES.slice(), choices: {}, shadow: [] };
  const locks = G("lifeMilestoneLocks")(s, C) || {};
  const said = Object.values(locks.qing || {}).filter((t) => /积蓄/.test(t));
  assert.ok(said.length > 0, "积蓄是零，安家那一关至少有一条因为钱锁着");
  for (const t of said) assert.match(t, /^积蓄 0 块，要 [\d.]+ (万|块)$/, t);
  assert.ok(said.some((t) => /万$/.test(t)), `至少一条是上万的：${said.join(" / ")}`);
  console.log(`✓ 三十岁安家：${said[0]}`);
}

// ---------- 6. 学费 ----------
{
  const sk = C.skills.list.find((x) => x.fee > 0);
  assert.ok(sk, "有要交学费的本事");
  const src = readFileSync(new URL("../src/skill.ts", import.meta.url), "utf8");
  assert.ok(src.includes('"学费 " + moneyText(sk.fee, moneyGrown(s))'), "学费不够那句走 moneyText");
  const pull = readFileSync(new URL("../src/pull.ts", import.meta.url), "utf8");
  assert.ok(pull.includes("moneyText(off.gap, moneyGrown(s))"), "关口上垫了多少那句走 moneyText");
  assert.ok(!/\{x\}\s*块/.test(C.duet.gate.money), "duet.yaml 的 gate.money 里 {x} 自己带单位，后面不能再写「块」");
  console.log("✓ 学费不够、对门垫钱那两句也是按年的数");
}

// ---------- 7. 收工那一页：这一天兜里净多了多少（sim.ts → lifeEndDay 的 money） ----------
// 实机 12-20：坐办公室的人上了一天班，收工页只有一句「这一天没长什么」，这一年挣的 7200 块一个字没提
{
  const day = (age, change) => {
    const s = lifeAt(5, age);
    s.world.fate = { mirror: null, qing: null, mei: null };
    assert.equal(s.persons.qing.dayMoney, s.persons.qing.money, "早上记下兜里多少");
    change(s);
    const size = s.log.length;
    const out = G("lifeEndDay")(s, C).find((e) => e.kind === "day");
    return { out, kept: s.log[size] };
  };
  const wage = day(25, (s) => { s.persons.qing.money += 24; });
  assert.equal(wage.out.money.qing, 24, "挣了一天工钱：净多 24（给人看是这一年 7200 块）");
  assert.equal(wage.out.money.mei, undefined, "没动钱的人不写");
  assert.equal(wage.kept.kind, "day");
  assert.equal(wage.kept.money, undefined, "只发给客户端，长卷里不带");
  const net = day(25, (s) => { s.persons.qing.money += 24 - 2.5; s.persons.mei.money -= 3; });
  assert.equal(net.out.money.qing, 21.5, "工钱减去花销：净数");
  assert.equal(net.out.money.mei, -3, "只花没挣：负的");
  const none = day(25, () => {});
  assert.equal(none.out.money, undefined, "两个人都没动钱：整项不写");
  const old = day(25, (s) => { delete s.persons.qing.dayMoney; s.persons.qing.money += 24; });
  assert.equal(old.out.money, undefined, "老存档（早上没记）：这一天不提钱");
  const kid = day(9, (s) => { s.persons.qing.money -= 2; });
  assert.equal(kid.out.money.qing, -2, "小时候买了根冰棍也算");
  // 第二天早上重新记，存档里带着
  const s = lifeAt(5, 25);
  s.world.fate = { mirror: null, qing: null, mei: null };
  s.persons.qing.money += 24;
  G("lifeEndDay")(s, C);
  assert.equal(s.persons.qing.dayMoney, s.persons.qing.money, "第二天早上重新记");
  assert.equal(JSON.parse(JSON.stringify(s)).persons.qing.dayMoney, s.persons.qing.money, "存档里带着");
  console.log("✓ 收工页的进账：净数（工钱减花销）/ 没动的不写 / 只发给客户端 / 老存档不提 / 第二天早上重新记");
}

// ---------- 8. 关口上要花的钱：路票上写得出、揭晓时说得清（sim.ts → lifeMilestoneCosts、results 的 paid / left） ----------
// 实机 12-20：三十岁「在附近租一间」，存折从 4.35 万掉到 1.71 万，选之前和揭晓时一个字没提
{
  const s = lifeAt(5, 30);
  for (const r of ROLES) s.persons[r].money = 150;
  assert.equal(G("lifeMilestoneCosts")(s, C), null, "不在关口里：没有");
  s.world.event = { eventId: "m_settle", kind: "milestone", roles: ["qing"], choices: {}, shadow: [] };
  const costs = G("lifeMilestoneCosts")(s, C);
  const settle = ms("m_settle");
  const rent = settle.options.find((o) => o.id === "rent");
  const want = G("lifeOptionCost")(settle, rent, s.persons.qing);
  assert.ok(want > 0 && costs.qing.rent === want, `租房那条路写着要掏多少：${costs.qing.rent}（年代挪过的数 ${want}，规则里是 ${rent.cost}）`);
  assert.equal(costs.qing.stay, undefined, "还住老屋不花钱：不写");
  assert.equal(costs.qing.share, undefined, "合住不花钱：不写");
  assert.ok(costs.qing.buy > 150, "锁着的路也写（客户端只在走得了的路上摆）");
  assert.equal(costs.mei, undefined, "不过这一关的人没有");
  const r = G("worldChoose")(s, C, "qing", "rent", false);
  assert.equal(r.error, null);
  const res = r.entry.results.qing;
  assert.equal(res.paid, want, "揭晓：掏了多少");
  assert.equal(res.left, Math.floor(s.persons.qing.money), "揭晓：掏完还剩多少");
  assert.ok(Math.abs(150 - want - s.persons.qing.money) < 1e-6, `钱照规则扣的，没多没少：${s.persons.qing.money}`);
  // 不花钱的路：不写这两项
  const t = lifeAt(5, 30);
  t.world.event = { eventId: "m_settle", kind: "milestone", roles: ["qing"], choices: {}, shadow: [] };
  const stay = G("worldChoose")(t, C, "qing", "stay", false);
  assert.equal(stay.error, null);
  assert.ok(!("paid" in stay.entry.results.qing) && !("left" in stay.entry.results.qing), "没花钱：成绩单上没有 paid / left");
  // 不要钱的关：整张单子是 null（不往每条 EVENT 上白挂一个空对象）
  const u = lifeAt(5, 28);
  u.world.event = { eventId: "m_wed", kind: "milestone", roles: ROLES.slice(), choices: {}, shadow: [] };
  assert.equal(G("lifeMilestoneCosts")(u, C), null, "成家那一关没有要花钱的路");
  // 家里替出的（homePays）：不算在自己头上
  const job = ms("m_job");
  const desk = job.options.find((o) => o.id === "desk");
  if (desk && desk.cost && desk.homePays) {
    const v = lifeAt(5, 22);
    v.world.event = { eventId: "m_job", kind: "milestone", roles: ["qing"], choices: {}, shadow: [] };
    v.persons.qing.flags = v.persons.qing.flags.filter((f) => f !== "fam_cut" && !desk.homePays.includes(f));
    assert.ok((G("lifeMilestoneCosts")(v, C).qing.desk || 0) > 0, "坐办公室头一年要垫一笔");
    v.persons.qing.flags.push(desk.homePays[0]);
    assert.equal((G("lifeMilestoneCosts")(v, C) || { qing: {} }).qing.desk, undefined, "家里替出的不写");
  }
  console.log(`✓ 关口上要花的钱：路票上的数和扣的是同一个（租房 ${text(want, true)}）/ 不花钱的不写 / 家里替出的不写 / 揭晓带 paid 和 left`);
}
