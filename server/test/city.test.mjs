// 走着玩的报城图上的位置（src/city.ts）：收好数、挡坏数，横版的 x、y 不动，存档走一遍还在。
import assert from "node:assert/strict";
import { G, C } from "./harness.mjs";

const s = G("lifeCreate")(5, C);
for (const r of ["qing", "mei"]) G("lifeConfirm")(s, C, r, { qing: "青", mei: "梅" });
const a = s.world.actors.qing, x = a.x, y = a.y;
assert.equal(G("cityGap")(s), null, "没报过就不知道隔多远");
assert.ok(G("cityMove")(s, "qing", [-57.123, 58, 0, 1.5]));
assert.deepEqual(JSON.parse(JSON.stringify(a.c)), [-57.12, 58, 0, 1.5]);
assert.ok(a.x === x && a.y === y, "横版的位置不动");
for (const bad of [null, "1,2,3,4", [1, 2, 3], [1, 2, 3, NaN], [1, 2, 3, "4"], [1e9, 0, 0, 0], [1, 2, 3, 4, 5]]) assert.ok(!G("cityMove")(s, "qing", bad), `坏数不收：${JSON.stringify(bad)}`);
assert.ok(G("cityMove")(s, "mei", [-57.12, 61, 0, 0]));
assert.ok(Math.abs(G("cityGap")(JSON.parse(JSON.stringify(s))) - 3) < 1e-9);
// 挨着哪一处，老规则就当他在哪一处；那一处的点位不用再凑到跟前
const at = (c) => { G("cityMove")(s, "qing", c); G("cityStand")(s, C, "qing"); return G("worldZoneAt")(C, a.x, a.y); };
assert.equal(at([-25, 24, 0, 0]), "breakfast");
assert.equal(at([2, 27, 0, 0]), "alley", "楼底下走过不算上了房顶");
assert.equal(at([2, 30, 9.3, 0]), "roof");
assert.equal(at([500, 23, 0, 0]), "roof", "哪儿都不挨着，还算上一处");
assert.equal(at([-35, 46, 3.1, 0]), "roof", "新添的平房顶老地图里没有，也算上一处");
s.free = { who: { qing: { id: "x" } } };
assert.equal(at([-25, 24, 0, 0]), "roof", "岁数停着、手上有事，不挪");
delete s.free;
assert.equal(at([2, 27, 0, 0]), "alley");
const spot = C.map.spots.filter((x) => x.zone === "alley").pop();
a.x = 0;
assert.notEqual(G("worldCanAct")(s, C, "qing", spot.id), "走近一点");
delete a.c;
assert.equal(G("worldCanAct")(s, C, "qing", spot.id), "走近一点", "横版照旧要走到跟前");
// 在地铁站里：那九个数原样给对面，坏的不收，回到街上就没有了
{
  const b = {}, u = [1, 2, 3, 0.5, 1, 2, -1, 12.345, 1];
  G("cityUnder")(b, u);
  assert.deepEqual([...b.u], [1, 2, 3, 0.5, 1, 2, -1, 12.35, 1]);
  for (const bad of [u.slice(1), "x", u.map(() => NaN), [1e9, ...u.slice(1)], undefined]) { G("cityUnder")(b, u); G("cityUnder")(b, bad); assert.ok(!("u" in b), `坏数不收：${JSON.stringify(bad)}`); }
}
// 街还没铺到的地方：不拿它派事，也不露由头（上班上学的地方人总归去了）；横版的哪儿都算
{
  const laid = new Set(C.town.places.filter((p) => p.laid).map((p) => p.id)), sceneOf = (z) => C.map.zones.find((q) => q.id === z).scene;
  const far = { city: 0, flat: 0 };
  let fates = 0, hints = 0;
  for (const kind of ["city", "flat"]) for (let seed = 1; seed <= 12; seed++) {
    const d = G("lifeCreate")(seed, C);
    for (const r of ["qing", "mei"]) G("lifeConfirm")(d, C, r, { qing: "青", mei: "梅" });
    for (let turn = 1; turn < 60; turn += 6) {
      d.turn = turn;
      if (kind === "city") G("cityMove")(d, "qing", [0, 24, 0, 0], "hepan");
      G("worldStartDay")(d, C);
      if (kind === "city") G("cityMove")(d, "qing", [0, 24, 0, 0], "hepan");
      for (const k of ["mirror", "qing", "mei"]) {
        const e = d.world.fate[k] && G("lifeFindEvent")(C, d.world.fate[k]);
        if (!e || !e.where || e.cue || e.duo || e.treat || e.folk || e.arc) continue;
        const ok = ["qing", "mei"].some((r) => { const u = G("lifeTrack")(C, d.persons[r], G("lifeTimeAt")(turn).age).duty; return u && C.map.spots.find((q) => q.id === u.spot).scene === sceneOf(e.where); });
        fates++;
        if (!laid.has(e.where) && !ok) { far[kind]++; if (kind === "city") console.log("去不了：", e.id, e.where); }
      }
      for (const h of G("cueHints")(d, C)) { hints++; if (!laid.has(h.zone.id)) { far[kind]++; if (kind === "city") console.log("由头去不了：", h.ev.id, h.zone.id); } }
    }
  }
  assert.equal(far.city, 0);
  assert.ok(far.flat > 10 && fates > 50 && hints > 50, `样本太少：${far.flat} ${fates} ${hints}`);
}

// 日子照着心思自己过、人在街上接着逛（o）：碰事认脚底下的，替他过日子的那个走到哪儿不算；看见什么想做，这一段过到一半也停得下来；日子放慢
{
  const d = G("lifeCreate")(7, C);
  for (const r of ["qing", "mei"]) G("lifeConfirm")(d, C, r, { qing: "青", mei: "梅" });
  const me = d.world.actors.qing;
  G("cityMove")(d, "qing", [-25, 24, 0, 0]);
  const flat = G("worldZoneAt")(C, me.x, me.y);
  assert.notEqual(flat, "breakfast");
  assert.equal(G("cityZone")(C, me), flat, "自己动手过的时候照旧");
  me.o = true;
  assert.equal(G("cityZone")(C, me), "breakfast");
  const yard = C.town.places.find((q) => !C.map.zones.some((z) => z.id === q.id) && q.at === "out" && G("townAt")(C, q.x, q.y, 0) === q.id);
  G("cityMove")(d, "qing", [yard.x, yard.y, 0, 0]);
  assert.equal(G("cityZone")(C, me), null, "老地图里没有的地方不拿去查，查了房间会坏");
  assert.ok(!G("cityIn")(C, me, flat));
  G("cityMove")(d, "qing", [-25, 24, 0, 0]);
  assert.ok(G("cityIn")(C, me, "breakfast") && !G("cityIn")(C, me, flat));
  me.action = C.map.actions.find((x) => !x.duty && !x.sleep).id;
  assert.ok(G("cityLoose")(me), "替他做着的事放得下");
  me.action = C.map.actions.find((x) => x.duty).id;
  assert.ok(!G("cityLoose")(me), "上学上班不算");
  me.action = null;
  d.turn = 3;
  d.world.playing = true;
  assert.equal(G("freeCant")(d, C, "qing"), null, "逛着看见什么想做，停得下来");
  delete me.o;
  assert.equal(G("freeCant")(d, C, "qing"), "这一段正在过");
  // 两个人的由头：你站到跟前了，电脑陪着的 TA 过来
  d.world.playing = false;
  d.turn = 6;
  G("worldStartDay")(d, C);
  assert.deepEqual([...d.world.actors.qing.c], [...me.c], "翻过一天，人还站在原地");
  d.world.fate = { mirror: null, qing: null, mei: null };
  const now = (h) => !h.ev.when || G("worldOverlaps")(h.ev.when, d.world.slot), stand = (h) => C.town.places.find((q) => q.id === h.zone.id && q.at !== "in" && G("townAt")(C, q.x, q.y, q.at === "top" ? 9.3 : 0) === q.id);
  const hint = G("cueHints")(d, C).find((h) => !h.lack && !h.role && now(h) && stand(h));
  assert.ok(hint, "这一天有两个人的由头");
  const at2 = stand(hint);
  G("cityMove")(d, "qing", [at2.x, at2.y, at2.at === "top" ? 9.3 : 0, 0]);
  d.world.actors.qing.o = true;
  for (let i = 0; i < 20; i++) assert.equal(G("palDecide")(G("palNew")("mei", 10), d, C).why, "hint", "你到了，TA 回回都来，不看运气");
}
console.log("✓ 城图上的位置：收得下、挡得住坏数、存得住");
