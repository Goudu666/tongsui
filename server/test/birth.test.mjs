// 投胎：五等人家、各住各的（src/birth.ts，docs/BIRTH.md）。
// 四张家的图没画完以前也测得了：内容里没有的那几张照老楼的样子现搭一张（fake）。
import assert from "node:assert/strict";
import { G, C as REAL, J, NAMES, fakeNakama, room } from "./harness.mjs";

const ROLES = ["qing", "mei"];


/** 五处住处都在的内容：缺的那几张从老楼抄一张（点位、出口换个名字） */
function fake() {
  const c = J(REAL);
  const base = c.map.scenes.find((s) => s.id === "building");
  let top = Math.max(...c.map.scenes.map((s) => s.index));
  for (const t of c.birth.tiers) {
    if (c.map.scenes.some((s) => s.id === t.home)) continue;
    top += 1;
    const dy = top * c.map.stride - base.top;
    c.map.scenes.push({ ...J(base), id: t.home, name: t.place, index: top, top: base.top + dy, floors: base.floors.map((y) => y + dy), home: true });
    for (const z of REAL.map.zones.filter((x) => x.scene === "building")) c.map.zones.push({ ...J(z), id: `${t.home}_${z.id}`, scene: t.home, rect: [z.rect[0], z.rect[1] + dy, z.rect[2], z.rect[3]] });
    for (const sp of REAL.map.spots.filter((x) => x.scene === "building")) c.map.spots.push({ ...J(sp), id: `${t.home}_${sp.id}`, zone: `${t.home}_${sp.zone}`, scene: t.home, at: [sp.at[0], sp.at[1] + dy] });
    const down = REAL.map.exits.find((e) => e.scene === "building" && e.to === "street");
    c.map.exits.push({ ...J(down), id: `${t.home}.to_street`, scene: t.home, at: [down.at[0], down.at[1] + dy] });
    const up = REAL.map.exits.find((e) => e.scene === "street" && e.to === "building");
    c.map.exits.push({ ...J(up), id: `street.to_${t.home}`, to: t.home, arrive: [up.arrive[0], up.arrive[1] + dy] });
  }
  return c;
}
const C = fake();
const T = C.birth.tiers;
const tierOf = (c, fid) => c.families.find((f) => f.id === fid).tier;
const sceneOf = (s, r) => G("worldSceneAt")(C, s.world.actors[r].y).id;
const begin = (s) => { for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES); return s; };
const born = (seed) => G("lifeCreate")(seed, C, undefined, "c92", true);
/** 投到指定的两等：往后找种子 */
function seek(a, b, from = 1) {
  for (let seed = from; seed < from + 4000; seed++) {
    const s = born(seed);
    if (tierOf(C, s.rolls.qing.familyId) === a && tierOf(C, s.rolls.mei.familyId) === b) return s;
  }
  throw new Error(`找不到 ${a}/${b} 的种子`);
}

// ---------- 1. 五等人家的底子 ----------
{
  assert.deepEqual(T.map((t) => t.tier), [0, 1, 2, 3, 4]);
  assert.equal(new Set(T.map((t) => t.home)).size, 5, "一等一个住处");
  for (const t of T) assert.ok(C.families.filter((f) => f.tier === t.tier).length >= 3, `${t.name}：至少三户人家`);
  const money = T.map((t) => { const fs = C.families.filter((f) => f.tier === t.tier); return fs.reduce((a, f) => a + f.money * f.weight, 0) / fs.reduce((a, f) => a + f.weight, 0); });
  for (let i = 1; i < 5; i++) assert.ok(money[i] > money[i - 1] * 1.8, `起手的钱一等比一等明显多：${money.map((m) => m.toFixed(1))}`);
  console.log(`✓ 五等人家：${T.map((t, i) => `${t.name} ${t.place} ${money[i].toFixed(0)} 块`).join("、")}`);
}

// ---------- 2. 投胎：各定各的，住得开，重抽不换人家 ----------
{
  const n = 4000, seen = T.map(() => 0);
  let door = 0, cross = 0;
  for (let seed = 1; seed <= n; seed++) {
    const s = born(seed * 7919);
    const [a, b] = ROLES.map((r) => tierOf(C, s.rolls[r].familyId));
    seen[a]++; seen[b]++;
    assert.equal(s.abode.qing, T[a].home);
    assert.equal(s.abode.mei, T[b].home);
    if (a === b) { assert.equal(a, 2, "除了老楼，两个人不投到同一处"); door++; }
    if (Math.abs(a - b) >= 3) cross++;
    assert.notEqual(s.rolls.qing.familyId, s.rolls.mei.familyId);
  }
  const share = seen.map((x) => x / (2 * n));
  share.forEach((x, i) => assert.ok(Math.abs(x - T[i].weight / 100) < 0.06, `${T[i].name} 的几率 ${x.toFixed(3)} 和写的 ${T[i].weight} 差太远`));
  assert.ok(door / n > 0.05 && door / n < 0.2, `真对门 ${door / n}`);
  assert.ok(cross / n > 0.12, `悬殊的两个人不少见 ${cross / n}`);
  const s = born(5), fam = s.rolls.qing.familyId, stats = new Set([JSON.stringify(s.rolls.qing.stats)]);
  for (let i = 0; i < 3; i++) { assert.equal(G("lifeReroll")(s, C, "qing"), null); assert.equal(s.rolls.qing.familyId, fam, "重抽不换人家"); stats.add(JSON.stringify(s.rolls.qing.stats)); }
  assert.ok(stats.size >= 3, "重抽换的是能力值");
  const sum = (x) => x.body + x.mind + x.charm + x.luck;
  for (let seed = 1; seed < 300; seed++) for (const r of ROLES) assert.equal(sum(born(seed).rolls[r].stats), C.rules.roll.budget, "能力值的合计人人一样，不看家境");
  console.log(`✓ 投胎：${share.map((x, i) => `${T[i].name} ${(x * 100).toFixed(0)}%`).join(" ")}；真对门 ${(door / n * 100).toFixed(0)}%，差三等以上 ${(cross / n * 100).toFixed(0)}%；重抽只换能力值`);
}

// ---------- 3. 各在各家醒来，各有各的标记 ----------
{
  const s = begin(seek(0, 4));
  assert.deepEqual(ROLES.map((r) => sceneOf(s, r)), ["yard", "villa"]);
  const [q, m] = ROLES.map((r) => s.persons[r].flags);
  for (const f of ["tier0", "born_yard", "fam_poor", "gap_4", "p_apart"]) assert.ok(q.includes(f), f);
  for (const f of ["tier4", "born_villa", "fam_rich", "gap_4", "p_apart"]) assert.ok(m.includes(f), f);
  assert.ok(!q.includes("p_known") && !q.includes("p_door"));
  assert.ok(s.persons.qing.needs.hunger < s.persons.mei.needs.hunger, "大杂院的孩子早上饿着醒");
  const d = begin(seek(2, 2));
  assert.deepEqual(ROLES.map((r) => sceneOf(d, r)), ["building", "building"]);
  for (const r of ROLES) for (const f of ["p_door", "p_known", "gap_0"]) assert.ok(d.persons[r].flags.includes(f), f);
  console.log("✓ 各在各家醒来：大杂院和小洋楼；都投在老楼的是真对门");
}

// ---------- 4. 上门：认识了才进得去，床只睡自己家的 ----------
{
  const s = begin(seek(1, 3));
  const lock = (r, id) => G("worldSceneLock")(s, C, C.map.scenes.find((x) => x.id === id), r);
  assert.equal(lock("qing", "tongzi"), null);
  assert.match(lock("qing", "compound"), /不认识/);
  assert.match(lock("qing", "villa"), /没有认识的人/);
  assert.match(lock("qing", "building"), /没有认识的人/);
  assert.equal(lock("qing", "street"), null, "楼下那条街谁都去得了");
  // 走出家门，到同一条街上
  for (const r of ROLES) {
    const ex = C.map.exits.find((e) => e.scene === s.abode[r] && e.to === "street");
    s.world.actors[r].x = ex.at[0]; s.world.actors[r].y = ex.at[1];
    assert.equal(G("worldExit")(s, C, r, ex.id), null);
    assert.equal(sceneOf(s, r), "street");
  }
  const note = {};
  assert.equal(s.bond.close, 0, "还不认识，没有亲近");
  G("birthMeet")(s, note);
  assert.equal(note.meet, true);
  assert.equal(lock("qing", "compound"), null, "认识了就能上门");
  assert.match(lock("qing", "villa"), /没有认识的人/);
  // 对门家的床睡不得；自己那一侧没人投到的屋也不能用
  const theirs = C.map.spots.find((x) => x.scene === "compound" && x.action === "sleep" && C.map.zones.find((z) => z.id === x.zone).owner === "mei");
  const empty = C.map.spots.find((x) => x.scene === "compound" && x.action === "sleep" && C.map.zones.find((z) => z.id === x.zone).owner === "qing");
  assert.match(G("worldCanAct")(s, C, "qing", theirs.id, true), /不是你的家/);
  assert.match(G("worldCanAct")(s, C, "qing", empty.id, true), /别人家/);
  console.log("✓ 上门：没认识进不去，认识了能串门，床只睡自己家的");
}

// ---------- 5. 事件：谁家的事给谁 ----------
{
  const s = begin(seek(0, 4));
  const zone = (scene) => C.map.zones.find((z) => z.scene === scene && !z.owner).id;
  const here = (ev, roles) => G("birthEventHere")(s, C, ev, roles);
  assert.equal(here({ where: zone("yard"), requires: {} }, ["qing"]), true);
  assert.equal(here({ where: zone("yard"), requires: {} }, ["mei"]), false);
  assert.equal(here({ where: zone("yard"), requires: {} }, ROLES), false);
  assert.equal(here({ where: zone("yard"), requires: { flags: ["p_apart"] } }, ROLES), false, "还不认识，上不了门");
  const note = {};
  assert.equal(s.bond.close, 0, "还不认识，没有亲近");
  G("birthMeet")(s, note);
  assert.equal(note.meet, true);
  assert.equal(here({ where: zone("yard"), requires: { flags: ["p_apart"] } }, ROLES), true);
  assert.equal(here({ where: zone("building"), requires: {} }, ROLES), false, "楼道里的事只给住老楼的");
  assert.equal(here({ where: zone("street"), requires: {} }, ROLES), true);
  const rq = G("birthRequires"), f = s.persons.qing.flags;
  assert.ok(rq({ gap: [3, 4] }, f) && !rq({ gap: [0, 2] }, f) && rq({ tier: [0, 1] }, f) && !rq({ tier: [2, 4] }, f));
  assert.equal(G("outsideLocal")(s, C, { requires: { local: true } }, false, "qing"), false, "local 只指老楼");
  console.log("✓ 事件：落在谁家给谁，上门要先认识，按几等、差几等挑");
}

// ---------- 6. 家里的零花和早饭只管到成年 ----------
{
  const day = (tiers, turn) => {
    const s = begin(seek(...tiers));
    s.turn = turn;
    const m0 = s.persons.mei.money, h0 = s.persons.qing.needs.hunger;
    G("birthMorning")(s, C, "mei"); G("birthMorning")(s, C, "qing");
    return { gave: +(s.persons.mei.money - m0).toFixed(1), hungry: h0 - s.persons.qing.needs.hunger };
  };
  const kid = day([0, 4], 4), grown = day([0, 4], 60);
  assert.equal(kid.gave, T[4].allowance.childhood);
  assert.equal(kid.hungry, -T[0].wake.hunger);
  assert.deepEqual(grown, { gave: 0, hungry: 0 }, "成了年日子是自己的");
  console.log(`✓ 日子上的差别：小洋楼一天给 ${kid.gave} 块零花，大杂院早上饿 ${kid.hungry}，成年以后都没有`);
}

// ---------- 7. 整条人生过得完，不卡死 ----------
{
  const met = [], ch = [];
  for (let i = 0; i < 24; i++) {
    const s = begin(born(1000 + i * 37));
    const apart = s.persons.qing.flags.includes("p_apart");
    let ticks = 0;
    while (s.phase !== "ended") {
      G("worldAdvance")(s, C, 0.1, { qing: false, mei: false });
      const pe = s.world && s.world.event;
      if (pe) {
        const ev = G("lifeFindEvent")(C, pe.eventId);
        if (apart && pe.kind === "mirror") {
          assert.ok(!(ev.requires.flags || []).includes("p_door"), `${ev.id}：真对门才有的事出在了不住一处的人身上`);
          assert.ok(G("birthEventHere")(s, C, ev, ROLES) , `${ev.id} 出在了别人家的图上`);
        }
        for (const r of pe.roles) if (!pe.choices[r]) G("worldChoose")(s, C, r, G("lifeShadowChoose")(s, C, r, pe.eventId), true);
      }
      assert.ok(++ticks < 400000, "人生没有结束");
    }
    if (!apart) continue;
    const first = s.log.find((e) => e.kind === "mirror" || e.kind === "together");
    met.push(first ? first.age : 99);
    ch.push(s.log.filter((e) => e.kind === "mirror").length);
    assert.ok(s.persons.qing.flags.includes("p_known"), "一辈子总会认识");
    assert.equal(s.log.filter((e) => e.meet).length, 1, "只认识一回");
  }
  met.sort((a, b) => a - b);
  assert.ok(met[met.length >> 1] <= 9, `小时候就该碰上了：头一回在 ${met} 岁`);
  console.log(`✓ 不住一处的 ${met.length} 条影子人生过得完：头一回碰上在 ${met[0]}~${met[met.length - 1]} 岁（中位 ${met[met.length >> 1]}），一辈子一起碰上 ${(ch.reduce((a, b) => a + b, 0) / ch.length).toFixed(1)} 件事`);
}

// ---------- 8. 旧存档：两个人都还住老楼，照旧过 ----------
{
  const s = J(begin(G("lifeCreate")(77, C)));
  s.version = 11;
  delete s.abode;
  for (const r of ROLES) s.persons[r].flags = s.persons[r].flags.filter((f) => !/^(tier\d|born_|gap_|p_door|p_known)/.test(f));
  const at = J(s.world.actors);
  G("lifeUpgrade")(s); G("lifeRepair")(s, C);
  assert.equal(s.version, G("LIFE_VERSION"));
  assert.deepEqual(J(s.abode), { qing: "building", mei: "building" });
  assert.deepEqual(J(s.world.actors), at, "人还站在原来的地方");
  for (const r of ROLES) for (const f of ["p_door", "p_known", "born_building"]) assert.ok(s.persons[r].flags.includes(f), f);
  const before = J(s.persons);
  G("lifeRepair")(s, C);
  assert.deepEqual(J(s.persons), before, "补两遍和补一遍一样");
  // 投胎页上存下的旧存档：人家不换
  const roll = J(G("lifeCreate")(78, C)); roll.version = 11; delete roll.abode;
  const fams = ROLES.map((r) => roll.rolls[r].familyId);
  G("lifeUpgrade")(roll); G("lifeRepair")(roll, C);
  assert.deepEqual(ROLES.map((r) => roll.rolls[r].familyId), fams);
  console.log("✓ 旧存档：都住老楼，标记补上，人站在原来的地方");
}

// ---------- 9. 真房间：投胎页拿得到几等人家、住哪儿 ----------
{
  const { nk, rpc } = fakeNakama();
  const made = rpc("rpcLifelineCreate", "u1", { name: "小满", solo: true });
  const id = rpc("rpcLifelineOpen", "u1", { lifelineId: made.lifelineId }).matchId;
  {
    const R = room(nk, id);
    const me = { userId: "u1", sessionId: "s1", username: "u1", node: "n" };
    R.attempt(me, { protocol: String(G("PROTOCOL_VERSION")) });
    R.join([me]);
    const snap = R.to(me, G("OP").SNAPSHOT).at(-1).data;
    for (const r of ROLES) {
      const h = snap.life.rolls[r].home, t = REAL.birth.tiers[tierOf(REAL, snap.life.rolls[r].familyId)];
      const at = REAL.birth.tiers.find((x) => x.home === h.map); // 那一等的图还没画的，住处写真住的那儿
      assert.deepEqual([h.tier, h.rank, h.name, h.place, h.line], [t.tier, t.rank, t.name, at.place, at.line]);
      assert.ok(snap.life.abode[r]);
    }
    assert.equal(R.life().rolls.qing.home, undefined, "只在发出去的那份里有，不进存档");
    console.log("✓ 投胎页：两个人各是几等人家、住哪儿，快照里都有");
  }
}

// ---------- 走到了哪一等 ----------
{
  const s = begin(born(5));
  const at = (money, flags, died) => G("birthLater")(C, { money, flags, diedAtAge: died });
  assert.equal(at(0, [], 80), 0);
  assert.equal(at(C.birth.tiers[3].worth, [], 80), 3, "正好够着就算");
  assert.equal(at(C.birth.tiers[4].worth - C.birth.later.assets.home_own, ["home_own"], 80), 4, "房子也是家底");
  assert.equal(at(9999, [], C.birth.later.minAge - 1), null, "走得早的不论");
  assert.equal(at(9999, [], null), null, "还在的不论");
  const from = G("birthView")(s, C, "qing");
  for (const t of C.birth.tiers) {
    const line = G("birthLaterText")(s, C, "qing", t.tier);
    assert.ok(line.includes(from.place) && line.includes(t.name) && !line.includes("{"), line);
  }
  // 整个一世走完，结局里带着
  for (const r of ROLES) Object.assign(s.persons[r], { alive: false, diedAtAge: 80, money: 0 });
  assert.deepEqual({ ...G("lifeEnding")(s, C).later }, { qing: 0, mei: 0 });
  const two = C.endings.pair.find((e) => e.apart && e.apart.text), told = (life) => G("lifeEndingText")(life, C, { pair: two.id, lives: G("lifeEnding")(s, C).lives });
  let apart = null; for (let k = 1; !apart; k++) { const x = begin(born(k)); if (!G("birthNextDoor")(x)) apart = x; }
  assert.ok(told(apart).includes(two.apart.text) && !told(apart).includes(two.text), "不住一处的结局用另一份字");
  assert.ok(told(begin(G("lifeCreate")(5, C))).includes(two.text), "真对门的照旧");
  console.log("✓ 走到了哪一等：钱加房子，够得着哪等是哪等；走得早的不论；结局里有那一句");
}

// ---------- 大杂院拆了：搬家 ----------
{
  const move = C.eras.events.filter((e) => e.hits.some((h) => h.move));
  assert.equal(move.length, 3, "三片平房分三回拆");
  for (const co of C.eras.cohorts) assert.ok(move.some((e) => e.year > co.born + 3 && e.year < co.born + 30), `${co.name}：住大杂院的在安家以前赶得上一回`);
  /** 一个住大杂院、另一个住 home 的一世，过到拆那天 */
  const upto = (home, cohort) => {
    for (let k = 1; ; k++) {
      const s = G("lifeCreate")(k, C, undefined, cohort, true);
      if (s.abode.qing !== "yard" || s.abode.mei !== home) continue;
      begin(s);
      const day = C.eras.cohorts.find((x) => x.id === cohort).born, year = move.map((e) => e.year).find((y) => y > day + 3);
      while (G("lifeTimeAt")(s.turn).age < year - day) G("lifeEndDay")(s, C);
      return s;
    }
  };
  const far = upto("villa", "c92");
  assert.deepEqual(J(far.abode), { qing: "building", mei: "villa" }, "搬进老楼");
  assert.ok(far.persons.qing.flags.includes("yard_gone") && far.persons.qing.flags.includes("born_yard") && far.persons.qing.flags.includes("p_apart"), "生在大杂院这件事不变，还是不住一处");
  assert.equal(G("birthSceneLock")(far, C.map.scenes.find((x) => x.id === "yard"), "qing") !== null, true, "拆了的院子没有认识的人了");
  assert.equal(G("worldBedAt")(far, C, "qing").scene, "building", "在新家的床上醒来");
  const near = upto("building", "c92"), log = near.log.filter((e) => e.era && e.era.id === "era_pingfang2")[0];
  assert.deepEqual(J(near.abode), { qing: "building", mei: "building" });
  for (const r of ROLES) {
    assert.ok(near.persons[r].flags.includes("p_door") && near.persons[r].flags.includes("p_moved_door") && !near.persons[r].flags.includes("p_apart"), "搬成了真对门");
    assert.ok(near.persons[r].flags.includes("p_known"), "对门还能不认识");
  }
  assert.ok(log.era.hits.qing.includes(NAMES.mei) && log.era.hits.mei.includes(NAMES.qing), "两边各看见自己那一句");
  assert.ok(G("birthLaterText")(near, C, "qing", 3).includes("大杂院"), "结局写的还是生的那一处");
  const flags = J(near.persons.qing.flags);
  G("lifeRepair")(near, C);
  assert.deepEqual(J(near.persons.qing.flags), flags, "存了再读，标记不多不少");
  console.log("✓ 大杂院拆了：搬进老楼；TA 正好住老楼的，从此门对门");
}
