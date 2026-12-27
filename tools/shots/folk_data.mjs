// 给 tools/shots/folk.gd 造数据：真的规则过到几岁，写出 WORLD 里 part_folk 那一份。
//   node tools/shots/folk_data.mjs <输出.json> [种子]
// 先 npm run server:build。青和田壮、方小雨走得近，做过几件事；和秦燕正闹别扭；梅陪田壮看过门脸，青听田壮说起过。
import { writeFileSync } from "node:fs";
import { G, C, NAMES } from "../../server/test/harness.mjs";

const seed = Number(process.argv[3]) || 5, out = {};
const s = G("lifeCreate")(seed, C);
for (const r of ["qing", "mei"]) G("lifeConfirm")(s, C, r, NAMES);
s.folk = { age: 2, who: {}, tie: { qing: {}, mei: {} }, asked: { qing: {}, mei: {} }, hand: {} };
const did = { 9: ["tian", "egg", 14], 12: ["tian", "taught", 10], 14: ["ding", "bag", 12], 24: ["tian", "lent", 14], 27: ["wei", "lent", 14], 30: ["fang", "checked", 9], 36: ["miao", "", 20], 38: ["duan", "table", 13] };
const hers = { 11: ["tian", "egg", 14], 15: ["fang", "desk", 20], 26: ["tian", "look", 26] }; // 对门那位做过的，青后来听田壮说起陪着看门脸那回
for (let age = 3; age <= 78; age++) {
  G("folkAge")(s, C, age);
  const d = did[age];
  if (d) { G("folkNear")(s, C, "qing", d[0], d[2]); if (d[1]) G("folkMem")(s, "qing", d[0], d[1]); }
  const h = hers[age];
  if (h) { G("folkNear")(s, C, "mei", h[0], h[2]); G("folkMem")(s, "mei", h[0], h[1]); }
  if (age === 30) s.folk.tie.qing.tian.told = ",look,";
  if (age === 20) { s.folk.tie.qing.tian.keep = true; s.folk.tie.qing.fang.keep = true; s.folk.hand.qing = true; }
  if ([9, 16, 25, 33, 42, 55, 70].includes(age)) {
    const v = JSON.parse(JSON.stringify(G("folkView")(s, C)));
    if (age === 42) v.qing.qin[3] = 1;
    out[age] = v;
  }
}
writeFileSync(process.argv[2], JSON.stringify(out));
console.log(Object.keys(out).map((k) => `${k} 岁 ${JSON.stringify(out[k]).length} 字节`).join("，"));
