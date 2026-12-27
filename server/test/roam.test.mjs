// 换个地方（src/free_roam.ts）：天亮了带着手上的活出门；三天里一天在家；去不了的、季节不对的不去；两个人一块儿去；头一回有灵感
import assert from "node:assert/strict";
import { G, C, J, NAMES } from "./harness.mjs";

const P = C.pursuits, R = P.roam, place = (sp) => R.places.find((x) => x.sp === sp), spot = (id) => C.map.spots.find((x) => x.id === id);
const way = (id, w) => { const k = P.list.find((x) => x.id === id); return [k, k.ways.find((x) => x.id === w)]; };
function life(age, seed, who) {
  const s = G("lifeCreate")(seed, C, undefined, "c92");
  for (const r of ["qing", "mei"]) G("lifeConfirm")(s, C, r, NAMES);
  while (G("lifeTimeAt")(s.turn).age < age) s.turn++;
  G("worldStartDay")(s, C);
  s.world.fate = { mirror: null, qing: null, mei: null };
  for (const [r, id, w] of who) assert.equal(G("freeDo")(s, C, r, id, w), null);
  return s;
}
/** 过 n 天，每天天亮以后看一眼 */
function days(s, n, look) { for (let i = 0; i < n; i++) { G("freeDusk")(s, C); s.free.night = 0; G("freeDawn")(s, C); s.free.min = 600; look(s, s.free.day); } }

{
  const s = life(25, 5, [["qing", "guitar", "mu_gt_chord"], ["mei", "paint", "pt_crayon"]]);
  assert.equal(s.free.roam, undefined, "头一天在点的时候说好的地方");
  const been = new Set(); let out = 0;
  days(s, 30, (s, day) => {
    const f = s.free, p = place(f.roam);
    assert.equal(f.who.qing.id + f.who.qing.way + f.who.mei.id + f.who.mei.way, "guitarmu_gt_chordpaintpt_crayon", "点的还是那一样");
    assert.equal(!!f.first, !!p && !been.has(p.sp), "头一回来才拍照");
    assert.equal(!!G("freeView")(s, C).first, !!f.first);
    if (day % 3 === 0) { assert.equal(f.roam, undefined, "逢三在家"); return; }
    out++;
    assert.ok(p, "出门的日子有地方去");
    for (const r of ["qing", "mei"]) assert.ok(f.who[r].to[1] === spot(p.sp).at[1] && Math.abs(f.who[r].to[0] - spot(p.sp).at[0]) <= 75, "两个人一块儿");
    if (!been.has(p.sp)) assert.ok(f.who.qing.spark >= P.spark.rounds && f.visit.text.includes("头一回来") && f.visit.text.length <= 24, f.visit.text);
    been.add(p.sp);
    assert.ok(G("roamSee")(s, C, "qing").length >= 2);
    assert.deepEqual(J(JSON.parse(JSON.stringify(s))), J(s));
  });
  assert.equal(out, 20);
  assert.ok(been.size >= 6, `三十天里去过 ${been.size} 处`);
  assert.deepEqual(J([...been].sort()), J([...s.roamed].sort()));
  assert.ok(!been.has("lib_seat"), "图书馆里不弹琴");
}
// 小的去不了长城，雪乡要冬天；冲着 TA 的、挑场地的不挪
{
  const kid = life(6, 5, [["qing", "sing", "mu_sg_hum"]]);
  days(kid, 20, (s) => assert.ok(!["wall_scope", "snow_fire", "lake_bench"].includes(s.free.roam), s.free.roam));
  const at = (turn) => { const s = life(25, 5, [["qing", "guitar", "mu_gt_chord"]]); s.turn += (turn - s.turn % 4 + 4) % 4; return s; };
  for (const [q, ok] of [[1, false], [3, true]]) assert.equal(G("roamOpen")(at(q), C, "qing", "guitar", place("snow_fire")), ok);
  for (const [id, w, ok] of [["guitar", "mu_gt_ask", false], ["guitar", "mu_gt_stage", false], ["guitar", "mu_gt_write", true], ["run", "sp_rn_slow", true], ["run", "sp_rn_city", false], ["cook", P.list.find((x) => x.id === "cook").ways[0].id, false]]) assert.equal(G("roamCan")(C, ...way(id, w)), ok, w);
}
// 内容里拿掉的地方
{
  const s = life(25, 5, [["qing", "guitar", "mu_gt_chord"]]), notes = [];
  s.roamed = ["没有的", "bay_steps"]; s.free.roam = "没有的"; s.free.went = ["没有的"];
  G("roamRepair")(s, C, notes);
  assert.deepEqual(J([s.roamed, s.free.roam, s.free.went]), [["bay_steps"], undefined, []].map((x) => x === undefined ? null : x));
  assert.equal(notes.length, 2);
}
console.log("✓ 换个地方：带着手上的活出门，三天里一天在家，两个人一块儿去，去不了的不去，头一回有灵感");
