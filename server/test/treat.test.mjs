// 家里安排的：头等人家给两个人备下的高兴事（src/treat.ts，docs/BIRTH.md 第十节）。
import assert from "node:assert/strict";
import { G, C, J, NAMES } from "./harness.mjs";

const ROLES = ["qing", "mei"];
const TREATS = C.events.filter((e) => e.treat);
const tierOf = (fid) => C.families.find((f) => f.id === fid).tier;
function seek(a, b, from = 1) {
  for (let seed = from; seed < from + 4000; seed++) {
    const s = G("lifeCreate")(seed, C, undefined, "c92", true);
    if (tierOf(s.rolls.qing.familyId) !== a || tierOf(s.rolls.mei.familyId) !== b) continue;
    for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
    G("birthMeet")(s, {}); // 认识了，进得了对方家的门
    return s;
  }
  throw new Error(`找不到 ${a}/${b}`);
}
/** 长到几岁，那天早上重排一遍 */
function morning(s, age) {
  while (G("lifeAgeAt")(s.turn) < age) s.turn++;
  s.world.event = null; s.world.done = []; s.world.lift = undefined;
  G("worldStartDay")(s, C);
  return s;
}
const at = (s, r) => G("worldSceneAt")(C, s.world.actors[r].y).id;
const sceneOf = (id) => C.map.zones.find((z) => z.id === C.events.find((e) => e.id === id).where).scene;
const both = { qing: true, mei: true };
/** 只留家里安排的这一件，从第几段看起 */
function evening(s, slot) {
  s.world.fate = { mirror: null, qing: null, mei: null, treat: s.world.fate.treat };
  s.world.slot = slot; s.world.playing = false; s.world.ready = {};
  for (const r of ROLES) { s.world.actors[r].action = null; s.world.actors[r].asleep = false; }
  return s;
}
/** 从 seed 往后找一个 age 那天排上了的 */
function due(a, b, age) {
  for (let from = 1, k = 0; k < 40; k++) {
    const s = morning(seek(a, b, from), age);
    if (s.world.fate.treat) return s;
    from = s.seed + 1;
  }
  throw new Error(`${age} 岁一回也没排上`);
}

// ---------- 1. 内容：每个年纪都有得排，比排的多，两世不重样 ----------
{
  for (const [stage, n] of Object.entries(J(G("TREAT_QUOTA")))) assert.ok(TREATS.filter((e) => e.stage === stage).length > n, `${stage} 备的件数要比排的多`);
  for (const e of TREATS) assert.ok(e.requires.flags.includes("born_villa") && e.kind === "mirror", `${e.id} 是头等人家两个人的事`);
}

// ---------- 2. 只有头等人家有，而且不吃随机数 ----------
{
  for (const [a, b] of [[0, 2], [2, 1], [3, 1]]) for (const age of [9, 15, 25, 45, 65]) assert.equal(morning(seek(a, b), age).world.fate.treat, undefined, `${a}/${b} ${age} 岁没有这一格`);
  const s = morning(seek(4, 0), 10), before = s.rng;
  G("treatToday")(s, C, G("lifeTimeAt")(s.turn), {}, () => true, () => true);
  assert.equal(s.rng, before, "排这一格不动随机数");
}

// ---------- 3. 傍晚车来，两个人一块儿到 ----------
{
  const s = due(4, 0, 10), id = s.world.fate.treat;
  assert.notEqual(at(s, "mei"), sceneOf(id), "早上各在各家");
  assert.equal(G("treatNow")(evening(s, 1), C, both), null, "上午不来，等傍晚");
  s.world.slot = 3;
  s.world.actors.mei.action = "study"; s.world.actors.mei.from = 2;
  assert.equal(G("treatNow")(s, C, both), null, "有一个还在忙，等着");
  s.world.actors.mei.action = null;
  const pe = G("treatNow")(s, C, both);
  assert.equal(pe.eventId, id);
  assert.equal(pe.ride, true);
  for (const r of ROLES) assert.equal(at(s, r), sceneOf(id), "两个人都送到了");
  s.world.done.push(id);
  assert.equal(G("treatNow")(s, C, both), null, "一件只来一回");
}
{
  const s = evening(due(4, 0, 10), 3), id = s.world.fate.treat;
  const spot = C.map.spots.find((x) => x.zone === C.events.find((e) => e.id === id).where);
  for (const r of ROLES) { s.world.actors[r].x = spot.at[0]; s.world.actors[r].y = spot.at[1]; }
  assert.equal(G("treatNow")(s, C, both).ride, undefined, "本来就都在那儿的，车不用来");
}

// ---------- 4. 主线先过；错过了的不等 ----------
{
  const s = evening(due(4, 0, 10), 3);
  const st = C.story.events.find((e) => G("storySlotIndex")(e) === 3);
  s.world.fate.mirror = st.id;
  assert.equal(G("treatNow")(s, C, both), null, "这一段有主线等着，先让它");
  s.world.done.push(st.id);
  assert.ok(G("treatNow")(s, C, both), "主线过完了就来");
}

// ---------- 5. 谁摆得起：成家以前看家里，三十岁起看自己，败了的没有 ----------
{
  const s = seek(4, 0);
  s.persons.qing.flags.push("fam_cut");
  for (const age of [21, 25, 29]) assert.equal(morning(s, age).world.fate.treat, undefined, `断了的 ${age} 岁没有`);
  const T = (age) => { while (G("lifeAgeAt")(s.turn) < age) s.turn++; return G("lifeTimeAt")(s.turn); };
  const boat = C.events.find((e) => e.id === "rj_vl_boat"), driver = C.events.find((e) => e.id === "rj_vl_driver");
  s.persons.qing.money = 10;
  assert.ok(!G("treatPaid")(s, C, T(40), boat), "断了又没挣下的，包不起船");
  assert.ok(G("treatPaid")(s, C, T(40), driver), "老司机歇班来的那一趟不花钱");
  s.persons.qing.money = C.birth.tiers[2].worth;
  assert.ok(G("treatPaid")(s, C, T(40), boat), "断了的，三十岁起花自己的");
  s.persons.qing.flags.push("fam_fallen");
  assert.ok(!G("treatPaid")(s, C, T(40), boat), "败了的没有");
  // TA 跟自己家里闹翻了，不该连我的也没了
  const t = seek(4, 3);
  t.persons.mei.flags.push("fam_cut", "fam_fallen");
  assert.ok(G("treatPaid")(t, C, G("lifeTimeAt")(t.turn), boat), "看的是头等人家那一个自己的标记");
  const old = due(4, 0, 65);
  old.persons.qing.flags.push("fam_fallen", "fam_cut");
  delete old.world.fate.treat;
  assert.ok([undefined, "rj_vl_ride_old"].includes(morning(old, 65).world.fate.treat), "老了只剩老司机儿子的那辆车");
}

// ---------- 5b. 成年以后：住外地的接得来，远的去得了，下一段送回自己的床边 ----------
{
  const bed = (s, r) => G("worldSceneOf")(C, G("worldHomeBed")(s, C, r)).id;
  /** 四十岁，阿梅在外地上班，今天排的是 id */
  const grown = (id, away = true) => {
    const s = seek(4, 0);
    if (away) s.persons.mei.flags.push("left_city", "job_desk");
    morning(s, 42);
    s.world.fate.treat = id;
    s.world.back = undefined; // 那天主线要是把她叫回来了，当没这回事
    for (const r of ROLES) { const b = G("worldHomeBed")(s, C, r); s.world.actors[r].x = b.at[0]; s.world.actors[r].y = b.at[1]; }
    return evening(s, 3);
  };
  const s = grown("rj_vl_boat");
  assert.equal(bed(s, "mei"), "rental", "阿梅住在外地");
  assert.equal(G("worldFarAt")(C, s.world.actors.mei), true);
  assert.equal(G("treatNow")(s, C, both).ride, true, "四个钟头的路也接来了");
  for (const r of ROLES) assert.equal(at(s, r), "river");
  assert.equal(s.world.ferry.mei, "river");
  assert.equal(s.world.ferry.qing, undefined, "住得近的自己回家");
  G("treatHome")(s, C);
  assert.equal(at(s, "mei"), "rental", "下一段送回出租屋");
  assert.equal(at(s, "qing"), "river");
  assert.equal(s.world.ferry, undefined);

  const b = grown("rj_vl_wall");
  b.world.back = true;
  G("treatNow")(b, C, both);
  G("treatHome")(b, C);
  assert.equal(at(b, "mei"), "yard", "主线叫回来的那天，送回家里：夜里可能还有一件");

  const w = grown("rj_vl_wall", false);
  G("treatNow")(w, C, both);
  for (const r of ROLES) assert.equal(at(w, r), "greatwall");
  w.world.actors.mei.asleep = true;
  G("treatHome")(w, C);
  assert.equal(at(w, "qing"), bed(w, "qing"), "长城上回来，站在自己床边");
  assert.equal(at(w, "mei"), "greatwall", "睡下了的不动");

  const sea = grown("rj_vl_sea");
  G("treatNow")(sea, C, both);
  for (const r of ROLES) {
    assert.equal(at(sea, r), "seaside");
    assert.ok(sea.persons[r].flags.includes("saw_sea"), "看过海了");
    assert.equal(G("worldSceneLock")(sea, C, C.map.scenes.find((x) => x.id === "seaside"), r), null, "今天海边开着");
  }
  G("treatHome")(sea, C);
  assert.equal(at(sea, "mei"), "rental");
  assert.equal(at(sea, "qing"), bed(sea, "qing"));

  // 小时候、出了国、在部队里：接不来
  const k = seek(4, 0);
  while (G("lifeAgeAt")(k.turn) < 19) k.turn++;
  const at19 = G("lifeTimeAt")(k.turn);
  k.persons.mei.flags.push("uni_away");
  assert.ok(G("treatReach")(k, C, at19, "mei"), "外地念书的接得来");
  assert.ok(G("treatAbroad")(k, C, at19, C.map.scenes.find((x) => x.id === "away")), "也能开过去");
  k.persons.mei.flags.push("uni_abroad");
  assert.ok(!G("treatReach")(k, C, at19, "mei"), "出了国的接不来");
  assert.ok(!G("treatAbroad")(seek(4, 0), C, at19, C.map.scenes.find((x) => x.id === "away")), "没人住在外地，车不往那儿开");
}

// ---------- 6. 存档：指着一件没有了的事，作废 ----------
{
  const s = due(4, 0, 10);
  s.world.fate.treat = "rj_gone";
  const notes = G("lifeRepair")(s, C);
  assert.equal(s.world.fate.treat, undefined);
  s.world.ferry = { qing: "moon", mei: "river" };
  G("lifeRepair")(s, C);
  assert.deepEqual(J(s.world.ferry), { mei: "river" }, "送回来的那张图没了，作废");
  assert.ok(J(notes).some((n) => n.includes("rj_gone")));
}
console.log(`✓ 家里安排的：${TREATS.length} 件，只有头等人家有，傍晚车来接两个人，主线先过`);
