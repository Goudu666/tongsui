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
  G("treatToday")(s, C, G("lifeTimeAt")(s.turn), {}, () => true);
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

// ---------- 5. 家里不管了、败了 ----------
{
  const s = seek(4, 0);
  s.persons.qing.flags.push("fam_cut");
  for (const age of [21, 25, 40, 50]) assert.equal(morning(s, age).world.fate.treat, undefined, `断了的 ${age} 岁没有`);
  const old = due(4, 0, 65);
  old.persons.qing.flags.push("fam_fallen", "fam_cut");
  delete old.world.fate.treat;
  assert.ok([undefined, "rj_vl_ride_old"].includes(morning(old, 65).world.fate.treat), "老了只剩老司机儿子的那辆车");
}

// ---------- 6. 存档：指着一件没有了的事，作废 ----------
{
  const s = due(4, 0, 10);
  s.world.fate.treat = "rj_gone";
  const notes = G("lifeRepair")(s, C);
  assert.equal(s.world.fate.treat, undefined);
  assert.ok(J(notes).some((n) => n.includes("rj_gone")));
}
console.log(`✓ 家里安排的：${TREATS.length} 件，只有头等人家有，傍晚车来接两个人，主线先过`);
