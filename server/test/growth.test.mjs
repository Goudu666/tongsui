// 成长规则的测试（server/src/growth.ts + content/rules.yaml，设计说明见 docs/GROWTH.md）。
// 这里只测「规则的形状」：谁该比谁多、什么不该发生。具体的数在 rules.yaml 里随便调，
// 调完用 `npm run balance` 看分布；这里的断言不应该因为调数而挂。
import assert from "node:assert/strict";
import { G, C, J } from "./harness.mjs";

const R = C.rules;
const NAMES = { qing: "青", mei: "梅" };
const lifeTimeAt = G("lifeTimeAt"), growthApply = G("growthApply"), growthCtx = G("growthCtx");
const growthLimit = G("growthLimit"), growthCheckChance = G("growthCheckChance");

function newLife(seed = 7) {
  const s = G("lifeCreate")(seed, C);
  G("lifeConfirm")(s, C, "qing", NAMES);
  G("lifeConfirm")(s, C, "mei", NAMES);
  return s;
}
/** 第一个到了这个岁数的日子 */
function turnAtAge(age) {
  for (let t = 0; t < 400; t++) if (lifeTimeAt(t).age >= age) return t;
  throw new Error("没有这个岁数");
}
const sum = (st) => st.body + st.mind + st.charm + st.luck;

// ---------- 1. 投胎：人人一样多，只是长的地方不一样 ----------
{
  const totals = new Map();
  const combos = new Set();
  const check = (r) => {
    const fam = C.families.find((f) => f.id === r.familyId);
    const tal = C.talents.find((t) => t.id === r.talentId);
    for (const v of Object.values(r.stats)) assert.ok(v >= 0 && v <= 10 && Number.isInteger(v), "先天属性是 0~10 的整数");
    // 加成再大（底子 7 再 +2 +2）、再是负的（犟脾气 魅力 −1），也不会被夹掉一部分：合计严格等于预算
    assert.equal(sum(r.stats), R.roll.budget + R.roll.wealthAdjust[fam.wealth], `${fam.name}+${tal.name} 的合计不对：${JSON.stringify(r.stats)}`);
    for (const k of Object.keys(r.stats)) {
      const bonus = (fam.bonus[k] ?? 0) + (tal.bonus[k] ?? 0);
      assert.ok(r.stats[k] - bonus >= Math.min(R.roll.statMin, r.stats[k]) && r.stats[k] - bonus <= R.roll.statMax, `${fam.name}+${tal.name} 的 ${k} 底子出了 ${R.roll.statMin}~${R.roll.statMax}`);
    }
    totals.set(fam.wealth, sum(r.stats));
    combos.add(fam.id + "+" + tal.id);
  };
  for (let i = 0; i < 20000; i++) check(G("lifeRollOnce")({ rng: i * 7919 + 1 }, C, null));
  // 随机抽不一定撞得上最极端的组合，所以每种人家 × 天赋再各抽 200 次
  for (const fam of C.families) for (const tal of C.talents) {
    const only = { ...C, families: [fam], talents: [tal] };
    for (let i = 0; i < 200; i++) check(G("lifeRollOnce")({ rng: i * 104729 + 3 }, only, null));
  }
  assert.equal(combos.size, C.families.length * C.talents.length);
  assert.equal(new Set(totals.values()).size, 1, "能力值和家境是两回事：哪一等人家的孩子，先天合计都一样");
  const s = newLife();
  for (const r of ["qing", "mei"]) {
    assert.deepEqual(J(s.persons[r].born), J(s.persons[r].stats), "出生时的属性记作底子");
    assert.ok(s.persons[r].lifespan >= R.lifespan.base - R.lifespan.spread && s.persons[r].lifespan <= R.lifespan.base + R.lifespan.spread);
  }
  console.log(`✓ 投胎：两万次随机 + ${combos.size} 种人家×天赋各 200 次，四项合计人人是 ${R.roll.budget}（清贫 +${R.roll.wealthAdjust[0]}、殷实 ${R.roll.wealthAdjust[2]}）/ 出生属性记作底子 / 命数在 ${R.lifespan.base}±${R.lifespan.spread}`);
}

// ---------- 2. 成长：经历 × 年纪 × 底子 ----------
{
  const person = (stats, flags = []) => ({ stats: { ...stats }, born: { ...stats }, flags, active: { body: false, mind: false } });
  const base = { body: 4, mind: 4, charm: 4, luck: 4 };
  const at = (stage, source = "event") => ({ c: C, stage, scale: source === "event" ? R.growth.eventScale : R.growth.actionScale });

  // 底子：同样的经历，长过的人长得慢，而且永远长不过 10
  const fresh = person(base);
  const first = growthApply(fresh, "mind", 1, at("childhood"));
  const grown = person(base); grown.stats.mind = base.mind + (typeof R.growth.room === "number" ? R.growth.room : R.growth.room.childhood) * 0.8;
  const late = growthApply(grown, "mind", 1, at("childhood"));
  assert.ok(first > 0 && late > 0 && late < first * 0.5, `离底子越远长得越慢：${first} → ${late}`);
  const maxed = person(base); maxed.stats.mind = base.mind + (typeof R.growth.room === "number" ? R.growth.room : R.growth.room.childhood) + 0.5;
  // 越到顶越难长（growth.top）：过了 from 再乘一个从 1 往 floor 走的数。和 room 的 floor 是两回事，两个连乘
  const topOf = (now) => { const t = R.growth.top; if (!t || now <= t.from) return 1; const left = 1 - Math.min(1, (now - t.from) / (10 - t.from)); return t.floor + (1 - t.floor) * Math.pow(left, t.pow === undefined ? 1 : t.pow); };
  assert.ok(Math.abs(growthApply(maxed, "mind", 1, at("childhood")) - R.growth.eventScale * R.growth.floor * topOf(maxed.stats.mind)) < 1e-3, "超出 room 以后只剩 floor（再乘上快到顶的那一截）");
  if (R.growth.top) {
    const T = R.growth.top;
    assert.ok(T.from >= 8, "从 80 分以上才收：童年、少年那几道关的冲刺不动");
    const grow = (mind, stage = "young") => { const p = person({ ...base, mind: 5 }); p.stats.mind = mind; return growthApply(p, "mind", 1, at(stage)); };
    const room = (mind, stage = "young") => Math.max(R.growth.floor, 1 - (mind - (R.roll.budget / 4 + (5 - R.roll.budget / 4) * R.growth.bornWeight)) / R.growth.room[stage]);
    // 把 room 那一份除掉，剩下的就是 top 那一份
    const share = (mind) => grow(mind) / (R.growth.eventScale * R.growth.plasticity.young.mind * room(mind));
    assert.ok(Math.abs(share(T.from - 0.5) - 1) < 0.02 && Math.abs(share(T.from) - 1) < 0.02, "from 以下一点不收");
    const mid = (T.from + 10) / 2;
    assert.ok(share(mid) < 0.6 && share(mid) > T.floor, `过了 from 越长越慢：半路上只剩 ${share(mid).toFixed(2)}`);
    assert.ok(share(9.5) < share(mid) && share(9.9) < share(9.5), "一路往下，不回头");
    assert.ok(Math.abs(share(9.999) - T.floor) < 0.02, "到顶正好是 floor：还蹭得动一点");
    assert.ok(grow(9.9) > 0, "不是封死");
    // 往下掉不看这个
    const down = person({ ...base, mind: 9.8 });
    assert.ok(Math.abs(growthApply(down, "mind", -1, at("young")) + R.growth.eventScale) < 1e-9, "掉的时候不打折");
    // 老内容没写 top：照原来算
    const saved = R.growth.top;
    R.growth.top = undefined;
    const p0 = person({ ...base, mind: 5 }); p0.stats.mind = 9.5;
    const free = growthApply(p0, "mind", 1, at("young"));
    R.growth.top = saved;
    assert.ok(free > grow(9.5) * 2, "没写 top 的老内容不收");
  }
  const top = person({ ...base, mind: 10 });
  growthApply(top, "mind", 5, at("teen"));
  assert.equal(top.stats.mind, 10);

  // 出身只算一部分底子：出身好的人起步高，但上头的空间小；出身一般的人追得上来
  if (R.growth.bornWeight < 1) {
    const mid = R.roll.budget / 4;
    const gifted = person({ ...base, mind: mid + 3 }), plainKid = person({ ...base, mind: mid - 2 });
    const g1 = growthApply(gifted, "mind", 1, at("childhood")), g2 = growthApply(plainKid, "mind", 1, at("childhood"));
    assert.ok(g1 < g2, `出身好的人在自己的起点上应该长得慢一些：${g1} / ${g2}`);
    // 可出身的差别不会被抹平：站在同一个水平上，出身好的那个还是长得快一点
    const a = person({ ...base, mind: mid + 3 }), b = person({ ...base, mind: mid - 2 });
    a.stats.mind = b.stats.mind = mid + 3;
    if (R.growth.bornWeight > 0) assert.ok(growthApply(a, "mind", 1, at("childhood")) > growthApply(b, "mind", 1, at("childhood")));
  }

  // 年纪：少年长身体最快，老了最慢
  const gain = (stage, k) => growthApply(person(base), k, 1, at(stage));
  assert.ok(gain("teen", "body") > gain("young", "body") && gain("young", "body") > gain("middle", "body") && gain("middle", "body") > gain("old", "body"));
  assert.ok(gain("old", "mind") > gain("old", "body"), "老了脑子比身子耐用");

  // 事件和日常不是一个量级；掉属性不打折
  assert.ok(growthApply(person(base), "body", 1, at("childhood", "action")) < gain("childhood", "body"));
  const hurt = person(base); hurt.stats.body = 9;
  assert.ok(Math.abs(growthApply(hurt, "body", -1, at("old")) + R.growth.eventScale) < 1e-9, "往下掉不看年纪和底子");

  // 普通的孩子什么都长得快一点
  const plain = growthApply(person(base, ["tal_plain"]), "charm", 1, at("teen"));
  assert.ok(Math.abs(plain / gain("teen", "charm") - R.growth.plainBonus) < 0.02);

  // 长了体魄 / 心智的那天算「动过」
  const moved = person(base);
  growthApply(moved, "body", 1, at("teen"));
  assert.deepEqual(moved.active, { body: true, mind: false });

  // 接进规则里：行动走 actionScale，事件走 eventScale
  const s = newLife();
  const p = s.persons.qing;
  const before = p.stats.mind;
  s.world.actors.qing.action = "study";
  G("worldFinish")(s, C, "qing");
  const study = C.map.actions.find((a) => a.id === "study").stats.mind * (p.flags.includes("tal_memory") ? 2 : 1);
  assert.ok(p.stats.mind > before && p.stats.mind - before <= study * R.growth.actionScale * 1.3 * R.growth.plainBonus + 1e-9, "写一次作业只长一点点");
  assert.equal(growthCtx(s, C, "event").scale, R.growth.eventScale);
  console.log("✓ 成长：离底子越远越慢 / 出身只算一部分底子 / 少年长得最快、老了最慢 / 事件比日常长得多 / 掉属性不打折 / 普通的孩子长得匀 / 到不了 10 以上");
}

// ---------- 3. 岁数不饶人 ----------
{
  const run = (active) => {
    const s = newLife(11);
    s.turn = turnAtAge(76);
    for (const r of ["qing", "mei"]) { s.persons[r].stats.body = 7; s.persons[r].stats.mind = 7; s.persons[r].active = { body: active, mind: active }; }
    s.world.warm = true;
    G("growthDayEnd")(s, C);
    return s.persons.qing;
  };
  const idle = run(false), busy = run(true);
  assert.ok(idle.stats.body < 7 && idle.stats.mind < 7, "七十六岁，一年不如一年");
  assert.ok(busy.stats.body > idle.stats.body && busy.stats.mind > idle.stats.mind, "天天活动的掉得慢");
  assert.ok(Math.abs((7 - busy.stats.body) / (7 - idle.stats.body) - R.aging.activeFactor) < 0.05);
  assert.deepEqual(J(idle.active), { body: false, mind: false }, "每天重新算");
  const young = newLife(11);
  young.turn = turnAtAge(25);
  young.persons.qing.stats.body = 7;
  G("growthDayEnd")(young, C);
  assert.equal(young.persons.qing.stats.body, 7, "年轻时不掉");
  console.log(`✓ 衰老：体魄从 ${R.aging.body[0][0]} 岁、心智从 ${R.aging.mind[0][0]} 岁往下走 / 当天动过的只掉 ${R.aging.activeFactor * 100}% / 年轻时不掉`);
}

// ---------- 4. 检定 ----------
{
  assert.ok(C.checks.length > 0);
  const ck = { stat: "body", dc: 5 };
  const me = (body, luck = 5) => ({ stats: { body, mind: 5, charm: 5, luck }, flags: [] });
  const p = (...a) => growthCheckChance(C, ck, ...a).p;
  assert.ok(Math.abs(p(me(5), null, false) - R.check.base) < 1e-9, "属性刚好够难度，就是 base");
  assert.ok(p(me(7), null, false) > p(me(5), null, false) && p(me(5), null, false) > p(me(3), null, false));
  assert.ok(p(me(5, 9), null, false) > p(me(5, 1), null, false), "运气帮一点忙");
  assert.equal(p(me(0, 0), null, false), R.check.min);
  assert.equal(p(me(10, 10), null, false), R.check.max);
  // 搭把手：两个人选了同一项，按本事大的算，再多一点把握；各选各的就只能靠自己
  const weak = me(2), strong = me(8);
  const alone = growthCheckChance(C, ck, weak, strong, false), helped = growthCheckChance(C, ck, weak, strong, true);
  assert.ok(!alone.help && helped.help);
  assert.equal(alone.p, p(weak, null, false));
  assert.ok(helped.p > p(strong, null, false) - 1e-9 && helped.p > alone.p + 0.3, "弱的那个被带起来了");

  // 接进事件：成了拿原来的效果；没成就不长属性，标记按检定表里写的来
  const byId = new Map(C.events.map((e) => [e.id, e]));
  let pass = 0, fail = 0;
  for (const c of C.checks) {
    const ev = byId.get(c.event);
    const o = ev.options.find((x) => x.id === c.option);
    for (let seed = 1; seed <= 40; seed++) {
      const s = newLife(seed * 31);
      const before = J(s.persons.qing.stats);
      const flagsBefore = new Set(s.persons.qing.flags);
      const pe = ev.kind === "mirror"
        ? { eventId: ev.id, kind: "mirror", roles: ["qing", "mei"], choices: { qing: o.id, mei: o.id }, shadow: [] }
        : { eventId: ev.id, kind: "solo", roles: ["qing"], choices: { qing: o.id }, shadow: [] };
      const entry = G("lifeResolveEvent")(s, C, pe);
      const res = entry.checks.qing;
      assert.equal(res.stat, c.stat);
      assert.equal(res.text, res.ok ? c.pass : c.fail.text);
      if (ev.kind === "solo") assert.equal(entry.text, res.text, "各自的事：日志里写的就是检定的结果");
      if (ev.kind === "mirror") assert.equal(res.help, res.ok, "默契事件里两人选了同一项，成了就是搭把手");
      const got = s.persons.qing.flags.filter((f) => !flagsBefore.has(f));
      if (res.ok) {
        pass++;
        for (const f of o.effects.flags) assert.ok(s.persons.qing.flags.includes(f));
      } else {
        fail++;
        // 自己这一项没成就不长属性（默契事件的共鸣、对方给的另算，所以只查各自的事）
        if (ev.kind === "solo" && !c.fail.self) for (const k of ["body", "mind", "charm", "luck"]) assert.ok(s.persons.qing.stats[k] <= before[k] + 1e-9, `${c.event}.${c.option} 没成却长了 ${k}`);
        if (c.fail.flags) for (const f of got) assert.ok(c.fail.flags.includes(f) || ev.kind === "mirror", `${c.event}.${c.option} 没成却得到了 ${f}`);
      }
    }
  }
  assert.ok(pass > 0 && fail > 0);
  console.log(`✓ 检定：${C.checks.length} 处 / 成功率跟着属性和运气走，夹在 ${R.check.min}~${R.check.max} / 搭把手按本事大的算 / 没成不长属性、标记按检定表（成 ${pass} 次、没成 ${fail} 次）`);
}

// ---------- 5. 寿命 ----------
{
  const s = newLife(5);
  const set = (role, o) => Object.assign(s.persons[role], o);
  for (const r of ["qing", "mei"]) set(r, { lifespan: 76, moodSum: R.lifespan.moodMid * 10, moodDays: 10 });
  s.persons.qing.stats.body = 5; s.persons.mei.stats.body = 5;
  s.bond.close = 0;
  const base = growthLimit(s, C, "qing");
  assert.equal(base, 76, "体魄 5、心气平平、没人惦记：就是命数");
  s.persons.qing.stats.body = 8;
  assert.equal(growthLimit(s, C, "qing"), 76 + 3 * R.lifespan.body, "体魄好多活几年");
  s.persons.qing.stats.body = 5;
  s.persons.qing.moodSum = 100 * 10;
  assert.equal(growthLimit(s, C, "qing"), 76 + R.lifespan.moodMax, "一辈子开心多活几年，有上限");
  s.persons.qing.moodSum = 0;
  assert.equal(growthLimit(s, C, "qing"), 76 + R.lifespan.moodMin, "一辈子憋屈少活几年，有下限");
  s.persons.qing.moodSum = R.lifespan.moodMid * 10;
  s.bond.close = R.lifespan.bondClose;
  assert.equal(growthLimit(s, C, "qing"), 76 + R.lifespan.bond, "有人惦记");
  s.persons.mei.alive = false;
  assert.equal(growthLimit(s, C, "qing"), 76 + R.lifespan.bond, "人走了，惦记还在");
  s.bond.close = R.lifespan.widowClose;
  assert.equal(growthLimit(s, C, "qing"), 76 + R.lifespan.bond - R.lifespan.widow, "太亲的两个人，后走的那个撑不了太久");
  s.persons.qing.lifespan = 200;
  assert.equal(growthLimit(s, C, "qing"), R.lifespan.max);
  s.persons.qing.lifespan = 0;
  assert.equal(growthLimit(s, C, "qing"), R.lifespan.min);

  // 走的那一年：落在刚过完的日子和下一个日子之间，不会倒着走
  const live = (seed, tweak) => {
    const t = newLife(seed);
    tweak(t);
    let guard = 0;
    while (t.phase !== "ended") {
      for (const r of ["qing", "mei"]) if (t.persons[r].alive) { t.world.actors[r].asleep = true; t.persons[r].needs.mood = 90; }
      t.world.warm = true;
      const prev = lifeTimeAt(t.turn).age;
      const out = G("lifeEndDay")(t, C);
      for (const e of out) if (e.kind === "death") assert.ok(e.gone && e.text.startsWith(t.persons[e.gone].name + "在 "), "讣告写明走的是谁、名字后头不空格：" + e.text);
      for (const e of out) if (e.kind === "death") assert.ok(e.age >= prev && e.age <= lifeTimeAt(t.turn).age, `走的岁数 ${e.age} 不在 ${prev}~${lifeTimeAt(t.turn).age}`);
      assert.ok(++guard < 200);
    }
    return t;
  };
  const ages = new Set();
  for (let seed = 1; seed <= 150; seed++) {
    const t = live(seed, () => {});
    for (const r of ["qing", "mei"]) ages.add(t.persons[r].diedAtAge);
  }
  assert.ok(ages.size >= 20, `寿命要有很多种，不是五年一档：只有 ${ages.size} 种`);
  // 长寿和硬朗这两条一生小结走得到（剧情测试不模拟过日子，所以放在这里测）
  const old = live(3, (t) => { t.persons.qing.lifespan = 99; t.persons.mei.lifespan = 60; });
  assert.ok(old.persons.qing.diedAtAge >= 95);
  assert.ok(old.persons.mei.diedAtAge < old.persons.qing.diedAtAge);
  const long = C.endings.lives.find((e) => e.id === "l_long");
  if (long) assert.ok(G("lifeLifeEndingOk")(old.persons.qing, long), "活过九十五 → 长寿");
  // 内容和规则要对得上：一生小结里凡是「活到多少岁还要体魄多少」的，天天活动的人得做得到
  for (const e of C.endings.lives) {
    const rq = e.requires;
    if (!rq.stats || rq.stats.body === undefined || rq.minDiedAge === undefined) continue;
    let body = 10;
    for (let age = 0; age < rq.minDiedAge; age++) body -= G("growthAgingRate")(R.aging.body, age) * R.aging.activeFactor;
    assert.ok(body >= rq.stats.body, `${e.title}：要 ${rq.minDiedAge} 岁时体魄 ${rq.stats.body}，可天天活动的人到那时最多只剩 ${body.toFixed(2)}（改 endings.yaml 或 rules.yaml 的 aging）`);
  }
  console.log(`✓ 寿命：命数 + 体魄 + 一辈子的心气 + 有人惦记 − 撑不过那个冬天，夹在 ${R.lifespan.min}~${R.lifespan.max} / 走的岁数落在两个日子之间 / 150 条人生里有 ${ages.size} 种岁数`);
}

// ---------- 6. 亲近：越亲越难涨，不走动就淡 ----------
{
  const s = newLife(9);
  const add = (close, d) => { s.bond.close = close; s.bond.sync = close; G("lifeApplyBond")(s, C, d); return { close: s.bond.close - close, sync: s.bond.sync - close }; };
  const low = add(10, { close: 2, sync: 2 }), high = add(90, { close: 2, sync: 2 });
  assert.ok(low.close > high.close * 3 && high.close > 0, `越亲越难再涨：${low.close} / ${high.close}`);
  assert.ok(low.sync > high.sync && high.sync > 0);
  assert.equal(add(90, { close: -3 }).close, -3, "往下掉不打折");
  s.bond.close = 99.9; G("lifeApplyBond")(s, C, { close: 50 });
  assert.ok(s.bond.close <= 100);

  const day = (stage, warm, distance = 0, close = 50) => {
    const t = newLife(9);
    t.turn = turnAtAge({ childhood: 6, teen: 14, young: 22, middle: 40, old: 66 }[stage]);
    t.bond.close = close; t.bond.distance = distance; t.world.warm = warm;
    G("growthDayEnd")(t, C);
    return close - t.bond.close;
  };
  assert.equal(day("young", true), 0, "这天见过面，就不淡");
  assert.ok(day("young", false) > 0, "没走动就淡一点");
  assert.ok(day("middle", false) > day("childhood", false), "中年的日子隔得久，淡得快");
  assert.ok(day("young", false, 4) > day("young", false, 0), "离得远淡得更快");
  assert.equal(day("middle", false, 5, R.bond.driftFloor), 0, "住过对门，总归认识");
  // 同框和共鸣都算见过面
  const t = newLife(9);
  assert.equal(t.world.warm, false);
  const mirror = C.events.find((e) => e.kind === "mirror" && Object.keys(e.resonance).length > 0);
  const oid = Object.keys(mirror.resonance)[0];
  G("lifeResolveEvent")(t, C, { eventId: mirror.id, kind: "mirror", roles: ["qing", "mei"], choices: { qing: oid, mei: oid }, shadow: [] });
  assert.equal(t.world.warm, true);
  console.log("✓ 亲近：越亲越难再涨、往下掉不打折 / 这天同框或共鸣过就不淡 / 中年和离得远淡得快 / 淡到底也还认识");
}

// ---------- 7. 属性在日子里的用处 ----------
{
  const drain = (body) => {
    const s = newLife(13);
    s.persons.qing.stats.body = body;
    const before = s.persons.qing.needs.energy;
    G("worldDecay")(C, s.persons.qing, s.world.actors.qing, 600, 120);
    return before - s.persons.qing.needs.energy;
  };
  assert.ok(drain(9) < drain(5) && drain(5) < drain(1), "体魄好的人不容易累");
  console.log("✓ 用处：体魄好不容易累（魅力让同框更开心、运气多带来默契事件，见 world.ts；寿命和检定见上）");
}

// ---------- 8. 老存档 ----------
{
  const s = J(newLife(21));
  s.version = 3;
  s.persons.qing.stats.mind = 8.5;
  for (const r of ["qing", "mei"]) { delete s.persons[r].born; delete s.persons[r].moodSum; delete s.persons[r].moodDays; delete s.persons[r].active; }
  // 老存档里「普通的孩子」没有标记
  s.persons.qing.talentId = "none"; s.persons.qing.flags = s.persons.qing.flags.filter((f) => !f.startsWith("tal_"));
  s.persons.mei.talentId = "memory"; s.persons.mei.flags = s.persons.mei.flags.filter((f) => !f.startsWith("tal_")).concat("tal_memory");
  delete s.world.warm;
  const notes = G("lifeUpgrade")(s);
  assert.ok(notes.includes("v3→v4"));
  assert.equal(s.version, G("LIFE_VERSION"));
  assert.equal(s.persons.qing.born.mind, 8.5, "没记过出生属性的老存档，拿现在的当底子");
  assert.deepEqual(J(s.persons.mei.active), { body: false, mind: false });
  assert.equal(s.world.warm, false);
  assert.ok(s.persons.qing.flags.includes("tal_plain") && !s.persons.mei.flags.includes("tal_plain"), "普通的孩子补上标记，别人不补");
  G("lifeUpgrade")(Object.assign(s, { version: 3 }));
  assert.equal(s.persons.qing.flags.filter((f) => f === "tal_plain").length, 1, "升两次也只补一个");
  // 升级完能接着过
  for (const r of ["qing", "mei"]) s.world.actors[r].asleep = true;
  G("lifeEndDay")(s, C);
  assert.equal(s.persons.qing.moodDays, 1);
  console.log("✓ 老存档：v3 升 v4 补上底子、心气、当天活动、见没见过面、普通的孩子的标记，升完接着过");
}

// ---------- 自己挑的事在九到十一岁算得更重（growth.chosenWeight，11-18 反思玩法） ----------
// 上学那份日程、事件都不乘，所以不上心的人长得和原来一样；只有放了学自己挑的事（写作业、练球、小组、陪对门做的那件）多长
{
  const s = newLife(11);
  const cw = R.growth.chosenWeight || [];
  assert.ok(cw.length > 0, "rules.yaml 里写了 growth.chosenWeight");
  const band = cw[0];
  const at = (age) => { s.turn = turnAtAge(age); return { duty: growthCtx(s, C, "action", false).scale, chosen: growthCtx(s, C, "action", true).scale, old: growthCtx(s, C, "action").scale, event: growthCtx(s, C, "event").scale }; };
  for (const age of [band.from - 1, band.to + 1]) {
    const g = at(age);
    assert.equal(g.chosen, g.duty, `${age} 岁不在那几岁里，自己挑的事和日程一样算`);
  }
  for (let age = band.from; age <= band.to; age++) {
    const g = at(age);
    assert.ok(Math.abs(g.chosen - g.duty * band.x) < 1e-9, `${age} 岁自己挑的事乘 ${band.x}`);
    assert.equal(g.old, g.duty, `${age} 岁不说是不是自己挑的，按日程算（老的调用不变）`);
    assert.equal(g.event, R.growth.eventScale, `${age} 岁事件不乘`);
  }
  // 真房间里（world.ts）：歇着的一天傍晚坐到书桌前写一回作业（一回一回按的，和整段押上的），十岁比八岁多乘 x；
  // 同一天两个人都在上学的那一份日程不乘
  const SLOTS = G("SLOTS"), ON = { qing: true, mei: true };
  const spotAt = (id) => C.map.spots.find((sp) => sp.id === id).at;
  const room = (age, rest) => {
    const t = G("lifeCreate")(5, C);
    for (const r of ["qing", "mei"]) G("lifeConfirm")(t, C, r, NAMES);
    t.turn = turnAtAge(age);
    G("worldStartDay")(t, C);
    const w = t.world;
    w.fate = { mirror: null, qing: null, mei: null };
    w.rest = rest;
    for (const r of ["qing", "mei"]) {
      const p = t.persons[r];
      p.stats = { body: 5, mind: 5, charm: 5, luck: 5 };
      p.born = { body: 5, mind: 5, charm: 5, luck: 5 };
      p.needs = { hunger: 80, energy: 80, mood: 80, clean: 80 };
      p.flags = p.flags.filter((f) => !f.startsWith("tal_"));
    }
    return t;
  };
  const deskOnce = (age, whole) => {
    const t = room(age, true);
    t.world.slot = 3;
    t.world.minute = SLOTS[3][0];
    const a = t.world.actors.qing;
    [a.x, a.y] = spotAt("desk_qing");
    const m0 = t.persons.qing.stats.mind;
    assert.equal(G("worldAct")(t, C, "qing", "desk_qing", !whole).error, null);
    if (whole) { G("worldPass")(t, C, "mei"); for (let i = 0; i < 4000 && t.world.slot === 3; i++) G("worldAdvance")(t, C, 0.5, ON); }
    return t.persons.qing.stats.mind - m0;
  };
  const off = () => { const keep = R.growth.chosenWeight; R.growth.chosenWeight = undefined; return () => { R.growth.chosenWeight = keep; }; };
  for (const whole of [false, true]) {
    const on10 = deskOnce(10, whole);
    const back = off(); const off10 = deskOnce(10, whole); back();
    const on8 = deskOnce(8, whole);
    const back2 = off(); const off8 = deskOnce(8, whole); back2();
    assert.ok(Math.abs(on10 / off10 - band.x) < 0.02, `十岁${whole ? "整段" : "一回"}写作业 ${on10.toFixed(3)}，不乘是 ${off10.toFixed(3)}`);
    assert.ok(Math.abs(on8 - off8) < 1e-9, `八岁${whole ? "整段" : "一回"}写作业不乘`);
  }
  // 该上学的那几段逃了学去写作业不乘（world.ts → worldChosen）：上学前、放了学、歇着的日子才算自己的时间
  const skipOnce = (age) => {
    const t = room(age, false);
    const ds = G("worldDutySlots")(G("worldDuty")(t, C, "qing"));
    t.world.slot = ds[0];
    t.world.minute = SLOTS[ds[0]][0];
    t.world.dutyDone.qing = true; // 不去报到了
    const a = t.world.actors.qing;
    [a.x, a.y] = spotAt("desk_qing");
    const m0 = t.persons.qing.stats.mind;
    assert.equal(G("worldAct")(t, C, "qing", "desk_qing", true).error, null);
    return t.persons.qing.stats.mind - m0;
  };
  {
    const on = skipOnce(10);
    const back = off(); const offv = skipOnce(10); back();
    assert.ok(on > 0 && Math.abs(on - offv) < 1e-9, `十岁逃了学写作业不乘：${on.toFixed(3)} / ${offv.toFixed(3)}`);
  }
  // 逃学（rules.yaml → growth.truant，world.ts → worldTruant / worldTruantDay）：该上学的那几段做别的长的乘 x，
  // 一整天逃学在家写作业比去上一天学长得少（main 0433914 上十岁是 0.196 对 0.029，逃学稳赚）；
  // 一整天没去报到的收工时心情掉、那一页写着「逃了一天学」。歇着的日子、放了一天的、辍学的、去报到了的都不算
  {
    const tr = R.growth.truant;
    assert.ok(tr && tr.x > 0 && tr.x < 0.5 && tr.mood < 0, `规则表里写着逃学：${JSON.stringify(tr)}`);
    const on = skipOnce(10);
    R.growth.truant = undefined; const raw = skipOnce(10); R.growth.truant = tr;
    assert.ok(Math.abs(on / raw - tr.x) < 0.02, `十岁逃了学写一回作业长的乘 ${tr.x}：${on.toFixed(3)} / ${raw.toFixed(3)}`);
    const wholeDay = (age, skip) => {
      const t = room(age, false);
      const d = G("worldDuty")(t, C, "qing");
      const ds = G("worldDutySlots")(d);
      const sum = () => t.persons.qing.stats.mind + t.persons.qing.stats.body + t.persons.qing.stats.charm;
      const m0 = sum();
      for (let slot = ds[0]; slot <= ds[1]; slot++) {
        t.world.slot = slot; t.world.minute = SLOTS[slot][0]; t.world.ready = {};
        const a = t.world.actors.qing;
        if (!skip && slot === ds[0]) { [a.x, a.y] = spotAt(d.spot); assert.equal(G("worldAct")(t, C, "qing", d.spot).error, null); }
        if (skip) { [a.x, a.y] = spotAt("desk_qing"); t.persons.qing.needs.energy = 90; assert.equal(G("worldAct")(t, C, "qing", "desk_qing").error, null); }
        G("worldPass")(t, C, "mei");
        for (let i = 0; i < 4000 && t.world.slot === slot; i++) G("worldAdvance")(t, C, 0.5, ON);
      }
      return sum() - m0;
    };
    // 三项加起来比（十六岁走的路看人家抽到什么：上中专的那份日程长的是体魄魅力，不光是心智）
    for (const age of [8, 10, 13, 16]) {
      const school = wholeDay(age, false), skip = wholeDay(age, true);
      assert.ok(school > 0 && skip < school, `${age} 岁逃了一整天学写作业（${skip.toFixed(3)}）不如去上学（${school.toFixed(3)}）`);
    }
    const truantDay = (age, rest, tweak) => { const t = room(age, rest); if (tweak) tweak(t); return G("worldTruantDay")(t, C, "qing"); };
    assert.equal(truantDay(10, false), tr.mood, "该上学的日子没去报到：心情掉");
    assert.equal(truantDay(10, false, (t) => { t.world.dutyDone.qing = true; }), 0, "去报到了不算");
    assert.equal(truantDay(10, true), 0, "歇着的日子不算");
    assert.equal(truantDay(10, false, (t) => { t.world.off = { qing: true }; }), 0, "放了一天的（跟家里出门、碰上主线）不算");
    assert.equal(truantDay(13, false, (t) => { t.persons.qing.flags.push("dropout"); }), 0, "辍学打零工的不算");
    assert.equal(truantDay(tr.ages[1] + 1, false), 0, "过了上学的岁数不归它管");
    // 歇着的日子在上学的钟点写作业照样是自己的时间，不打折
    {
      const t = room(10, true);
      t.world.slot = 1; t.world.minute = SLOTS[1][0];
      const a = t.world.actors.qing;
      [a.x, a.y] = spotAt("desk_qing");
      const m0 = t.persons.qing.stats.mind;
      assert.equal(G("worldAct")(t, C, "qing", "desk_qing", true).error, null);
      const restGain = t.persons.qing.stats.mind - m0;
      assert.ok(restGain > raw * 1.5, `歇着的日子上午写一回作业不打折（还乘 chosenWeight）：${restGain.toFixed(3)} / 逃学不打折时 ${raw.toFixed(3)}`);
    }
    // 收工那一页：逃学的写着，心情比去了的低
    {
      const t = room(10, false);
      t.world.dutyDone.mei = true;
      const day = G("lifeEndDay")(t, C).find((e) => e.kind === "day");
      assert.ok(day.text.includes(t.persons.qing.name + "逃了一天学") && !day.text.includes(t.persons.mei.name + "逃了"), `收工那一页写着谁逃了学：${day.text}`);
      assert.ok(t.persons.qing.needs.mood < t.persons.mei.needs.mood, "逃了学的心情低一截");
    }
    console.log(`✓ 逃学：该上学的那几段做别的长的乘 ${tr.x}，一整天逃学写作业不如去上学 / 没去报到心情 ${tr.mood}、收工那一页写着 / 歇着的日子、放了一天的、辍学的、去报到了的不算`);
  }
  // 爸妈报的班（primary_class_* 上到 1110，比 primary 多占了傍晚那段）：多出来的那份是放了学的时间，照样乘（world.ts → worldDutyAfter），
  // 不然报了班反倒不如回家写作业；就上到 930 的普通上学、歇着的日子、那几岁以外都不拆
  {
    const STRIP = /^(fam_|exp_|class_quit|lead_|club_|aid|send_home)/;
    const kid = (age, rest, flags) => {
      const t = room(age, rest);
      for (const r of ["qing", "mei"]) t.persons[r].flags = t.persons[r].flags.filter((f) => !STRIP.test(f)).concat(flags);
      return [t, G("worldDuty")(t, C, "qing")];
    };
    const [t10, d10] = kid(10, false, ["fam_rich", "exp_book"]);
    const after = G("worldDutyAfter")(t10, C, "qing", d10);
    assert.ok(after && after.mind > 0.5 && !after.charm, `十岁上奥数班，放了学那份算自己挑的：${JSON.stringify(after)}`);
    const back = off(); assert.equal(G("worldDutyAfter")(t10, C, "qing", d10), null, "不乘的时候不拆"); back();
    const [t8, d8] = kid(8, false, ["fam_rich", "exp_book"]);
    assert.equal(G("worldDutyAfter")(t8, C, "qing", d8), null, "八岁不在那几岁里，不拆");
    const [tp, dp] = kid(10, false, []);
    assert.equal(G("worldDutyAfter")(tp, C, "qing", dp), null, "普通上学上到 930，没有放了学那份");
  }
  console.log(`✓ 自己挑的事：${band.from}~${band.to} 岁乘 ${band.x}，前后一岁不乘 / 上学上班的日程、事件、老的调用都不乘 / 房间里一回回按、整段押上的写作业都乘上了，逃了学去写的不乘 / 爸妈报的班放了学那份照样乘`);
}

// ---------- 影子挑练哪项：顶到 10 的那项不练（11-28 关口冲刺调数） ----------
// 原来只看线的权重：心智顶到 10 的人冲「心智魅力各半」的线，天天去念书，一分不挪
{
  const s = newLife(7);
  s.turn = turnAtAge(39);
  G("worldStartDay")(s, C);
  const p = s.persons.qing;
  p.money = 0;
  p.stats = { body: 6, mind: 10, charm: 7, luck: 5 };
  const g = G("lifeGoal")(s, C, "qing");
  assert.equal(g.id, "m_midlife", `三十九岁纸带上是四十五那道关（${g.id}）`);
  const post = g.lines.find((l) => l.id === "post");
  assert.ok(post && !post.ok && post.by.includes("心智") && post.by.includes("魅力"), "争位子看心智魅力，还没够着");
  assert.equal(G("worldShadowNeed")(s, C, "qing"), "charm", "心智满了去练魅力");
  p.stats = { body: 6, mind: 7, charm: 10, luck: 5 };
  assert.equal(G("worldShadowNeed")(s, C, "qing"), "mind", "魅力满了去练心智");
  p.stats = { body: 6, mind: 9.5, charm: 7, luck: 5 };
  assert.equal(G("worldShadowNeed")(s, C, "qing"), "mind", "都没顶满：照旧（一样重挑前头那项）");
  console.log("✓ 影子挑练哪项：顶到 10 的不练，剩下的照旧挑权重最重的");
}
