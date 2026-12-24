// 捎一程：富贵人家叫车、穷人家抄近路、TA 上同一辆（src/lift.ts，docs/BIRTH.md 第十节）。
import assert from "node:assert/strict";
import { G, C, J, NAMES } from "./harness.mjs";

const ROLES = ["qing", "mei"];
const tierOf = (fid) => C.families.find((f) => f.id === fid).tier;
function seek(a, b) {
  for (let seed = 1; seed < 4000; seed++) {
    const s = G("lifeCreate")(seed, C, undefined, "c92", true);
    if (tierOf(s.rolls.qing.familyId) !== a || tierOf(s.rolls.mei.familyId) !== b) continue;
    for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
    return s;
  }
  throw new Error(`找不到 ${a}/${b}`);
}
/** 长到几岁：只挪日子，别的不动 */
function grow(s, age) { while (G("lifeAgeAt")(s.turn) < age) s.turn++; s.world.event = null; return s; }
const at = (s, r) => G("worldSceneAt")(C, s.world.actors[r].y).id;
const go = (s, r, id) => G("worldExit")(s, C, r, id);
const view = (s) => J(G("liftView")(s, C));

// ---------- 1. 谁会哪一种 ----------
{
  const s = seek(4, 0);
  assert.deepEqual(view(s).can, { qing: null, mei: null }, "三岁还不让自己出门");
  grow(s, 7);
  assert.deepEqual(view(s), { can: { qing: "car", mei: "lane" }, on: null });
  const mid = grow(seek(2, 3), 7);
  assert.deepEqual(view(mid).can, { qing: null, mei: null }, "中间几等没有：下楼就是、大院有班车");
  s.persons.qing.flags.push("fam_cut");
  assert.equal(view(s).can.qing, null, "家里不管了，车也没了");
  console.log("✓ 富贵人家叫车，穷人家抄近路，五岁起");
}

// ---------- 2. 叫了车直接到，TA 上同一辆 ----------
{
  const s = grow(seek(4, 0), 8);
  const slot = s.world.slot;
  assert.equal(go(s, "mei", "lift"), "车已经开走了", "没人叫过车");
  assert.equal(go(s, "qing", "car:cinema"), null);
  assert.equal(at(s, "qing"), "cinema");
  assert.equal(s.world.actors.qing.x, C.birth.lift.car.stops.cinema, "停在电影院门口");
  assert.equal(at(s, "mei"), "yard", "谁也不会被别人搬走");
  assert.equal(s.world.slot, slot, "不占这一段的时候");
  assert.deepEqual(view(s).on, { role: "qing", by: "car", to: "cinema", ok: true });
  assert.equal(go(s, "qing", "lift"), "车已经开走了", "自己叫的不用再上一回");
  assert.equal(go(s, "mei", "lift"), null);
  assert.equal(at(s, "mei"), "cinema", "车去大杂院门口接上 TA");
  assert.equal(go(s, "qing", "car:cinema"), "已经在这儿了");
  assert.deepEqual(J(s), JSON.parse(JSON.stringify(s)), "存得下");
  s.world.slot += 1;
  assert.equal(view(s).on, null, "过了这一段车就走了");
  assert.equal(go(s, "mei", "lift"), "车已经开走了");
  console.log("✓ 叫车直接到，TA 上同一辆，不占时候");
}

// ---------- 3. 抄近路只到近的地方；去不了的地方照样去不了 ----------
{
  const s = grow(seek(4, 0), 8);
  assert.equal(go(s, "mei", "car:cinema"), "没有车来接你");
  assert.equal(go(s, "mei", "lane:station"), "那边没有近路");
  assert.equal(go(s, "mei", "lane:market"), null);
  assert.equal(at(s, "mei"), "market");
  assert.equal(view(s).on.ok, false, "早市富家的那个没由头去：界面上不邀他");
  assert.match(go(s, "qing", "lift"), /由头/);
  assert.equal(go(s, "mei", "lane:fair"), null);
  assert.equal(view(s).on.ok, true);
  assert.equal(go(s, "qing", "lift"), null, "富家的那个跟着钻胡同");
  assert.equal(at(s, "qing"), "fair");
  assert.equal(go(s, "qing", "car:seaside"), "那儿司机不去");
  assert.match(go(s, "qing", "car:middle"), /./, "没到上中学的岁数");
  assert.match(go(s, "qing", "car:yard"), /不认识/, "还不认识，司机也不送");
  G("birthMeet")(s, {});
  assert.equal(go(s, "qing", "car:yard"), null, "认识了，车开到大杂院门口");
  s.world.event = { eventId: "x", kind: "solo", roles: ["qing"], chosen: {} };
  assert.ok(go(s, "qing", "car:cinema"), "眼前有事没做完，走不了");
  console.log("✓ 近路只到近处；锁着的地方司机也不送");
}

// ---------- 4. 写在投胎页上的招都是真的 ----------
{
  for (const t of C.birth.tiers) assert.equal(t.perks.length, 3, `${t.name}：三样`);
  const act = (id) => C.map.actions.find((a) => a.id === id);
  const treats = C.map.actions.filter((a) => (a.requires?.flags || []).includes("born_villa"));
  assert.ok(treats.length >= 10, `头等单纯享福的事不少于十件：${treats.length}`);
  for (const a of treats) {
    assert.ok(C.map.spots.some((sp) => sp.actions.includes(a.id)), `${a.id} 有地方做`);
    assert.ok((a.needs.mood || 0) >= 8, `${a.id} 是高兴的事`);
    assert.ok(a.quick || a.bring, `${a.id} 带得上 TA`);
    for (const f of ["fam_cut", "fam_fallen"]) assert.ok(a.requires.notFlags.includes(f), `${a.id}：家里不管了就没有`);
  }
  for (const id of ["pr_sneak", "pr_scrap", "pr_feast"]) assert.deepEqual(J(act(id).requires.flags), ["fam_poor"]);
  // 爽事不碰考试和本事：头等的能力值不比别家涨得快多少
  for (const a of treats) for (const v of Object.values(a.stats || {})) assert.ok(v <= 0.3, `${a.id} 不拿享福换能力值`);
  const s = grow(seek(4, 0), 16), sp = C.map.spots.find((x) => x.actions.includes("vl_film"));
  s.world.slot = 2;
  s.persons.qing.money = 100;
  s.world.actors.qing.x = sp.at[0]; s.world.actors.qing.y = sp.at[1];
  s.world.actors.mei.x = sp.at[0]; s.world.actors.mei.y = sp.at[1];
  assert.equal(G("worldCanAct")(s, C, "qing", sp.id, false, "vl_film"), null, "头等的能包场");
  assert.ok(G("worldCanAct")(s, C, "mei", sp.id, false, "vl_film"), "别人包不了");
  const poor = s.persons.mei.money;
  assert.equal(G("worldAct")(s, C, "qing", sp.id, true, "vl_film").error, null);
  assert.equal(G("worldCanAct")(s, C, "mei", sp.id, false, "vl_film"), null, "头等的开了头，TA 就坐得进来");
  assert.equal(G("worldAct")(s, C, "mei", sp.id, true, "vl_film").error, null);
  assert.equal(s.persons.mei.money, poor, "TA 不掏钱");
  console.log(`✓ 头等 ${treats.length} 件享福的事都做得了，带得上 TA；穷人家有自己的招`);
}
