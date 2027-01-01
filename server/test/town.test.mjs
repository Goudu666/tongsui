// 能走的城里能做的事（src/town.ts、content/town.yaml）。
import assert from "node:assert/strict";
import { G, C, J, NAMES } from "./harness.mjs";

// —— 地点：每个圈的圆心认得出自己（站在楼顶上的认楼顶），圈外头哪儿也不是 ——
const at = G("townAt"), zones = new Set(C.map.zones.map((z) => z.id));
for (const p of C.town.places) assert.equal(at(C, p.x, p.y, p.at === "top" ? 12 : 0), p.id, `${p.id} 的圆心认成了别处`);
assert.equal(at(C, 900, 900), null);
assert.notEqual(at(C, -999, 0, 12), "roof");
assert.ok(C.town.places.filter((p) => zones.has(p.id)).length >= 15, "老地方沿用老名字");
console.log(`✓ ${C.town.places.length} 个地点认得出来`);
