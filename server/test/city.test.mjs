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
console.log("✓ 城图上的位置：收得下、挡得住坏数、存得住");
