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
console.log("✓ 城图上的位置：收得下、挡得住坏数、存得住");
