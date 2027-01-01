#!/usr/bin/env node
// 城里处处有没有事做（docs/TOWN_DEEDS.md）：几个岁数、几个钟点，站到每样东西跟前问一遍能做什么，数空着的。
//   node tools/town.mjs          一张表：每个岁数有几样东西空着、每处地点几件
//   node tools/town.mjs --check  有空的地点、有哪儿都做不了的爱好和行当，退出码 1
import { G, C, NAMES } from "../server/test/harness.mjs";

const AGES = [6, 9, 13, 17, 20, 30, 45, 62, 75], HOURS = [480, 660, 900, 1140, 1380], check = process.argv.includes("--check"), bad = [];
function life(age) {
  const s = G("lifeCreate")(11, C);
  for (const r of ["qing", "mei"]) G("lifeConfirm")(s, C, r, NAMES);
  while (G("lifeAgeAt")(s.turn) < age) s.turn++;
  s.world.event = null; s.world.playing = null; delete s.tell;
  G("folkSync")(s, C); G("townOf")(s).here = ["qing"];
  for (const r of ["qing", "mei"]) s.persons[r].money = 20;
  G("cityMove")(s, "qing", [0, 0, 0, 0]); G("freeStart")(s);
  return s;
}
const places = new Map(C.town.places.map((p) => [p.id, p])), rows = new Map(C.town.places.map((p) => [p.id, []]));
console.log(`每处地点几件能做的（${AGES.join("、")} 岁；五个钟点里最少的那个）`);
for (const age of AGES) {
  const s = life(age), empty = [], per = new Map();
  for (const t of C.town.things) {
    let low = Infinity, top = 0;
    for (const m of HOURS) {
      s.free.min = m;
      const n = G("townOffers")(s, C, "qing", t).filter((o) => !o.lack).length;
      low = Math.min(low, n); top = Math.max(top, n);
    }
    if (!top) empty.push(t.name);
    per.set(t.place, (per.get(t.place) ?? 0) + low);
  }
  for (const id of rows.keys()) rows.get(id).push(per.get(id) ?? 0);
  // 走二十五米以内总有一件：拿每样有事做的东西当圆心，量每个地点到最近一件
  s.free.min = 900;
  const open = C.town.things.filter((t) => G("townOffers")(s, C, "qing", t).some((o) => !o.lack));
  const far = C.town.places.map((p) => [p.id, Math.min(...open.map((t) => Math.hypot(t.at[0] - p.x, t.at[1] - p.y)))]).filter(([, d]) => d > 25);
  console.log(`  ${age} 岁：${C.town.things.length - empty.length}/${C.town.things.length} 样有事做${empty.length ? `，一天到晚空着的：${empty.join("、")}` : ""}${far.length ? `；离得远的：${far.map(([id, d]) => `${id} ${Math.round(d)} 米`).join("、")}` : ""}`);
  if (empty.length > 6 || far.length) bad.push(`${age} 岁`);
}
for (const [id, n] of rows) { console.log(`  ${places.get(id).name.padEnd(8, "　")} ${n.join("  ")}`); if (n.every((x) => !x)) bad.push(places.get(id).name); }
// 每样爱好、每一行，城里至少有一处做得了；每种做法也一样
const lost = [];
for (const d of C.pursuits.list) for (const w of d.ways) {
  if (w.near) continue;
  const s = life(30), here = C.town.things.some((t) => d.line === "folk" ? true : w.anywhere ? t.does.includes(d.id) || t.work.includes(d.id) : G("townHosts")(s, C, "qing", t, d, w) || (t.home && t.does.includes(d.id)));
  if (!here) lost.push(`${d.id}/${w.id}`);
}
console.log(lost.length ? `城里没处做的做法 ${lost.length} 种：${lost.join("、")}` : "每种做法在城里都有处做");
if (check && (bad.length || lost.length)) { console.error("空着：" + bad.concat(lost).join("、")); process.exit(1); }
