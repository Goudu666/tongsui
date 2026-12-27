// 给 tools/shots/free.gd --only=home 用的一份真数据：两个人的家（WORLD.part_home）、作品、钱。
//   node tools/shots/nest_dump.mjs > /tmp/nest.json   （先 cd server && npm run build）
import { G, C, J, NAMES } from "../../server/test/harness.mjs";
const s = G("lifeCreate")(11, C, undefined, "c92");
for (const r of ["qing", "mei"]) G("lifeConfirm")(s, C, r, NAMES);
for (const r of ["qing", "mei"]) s.persons[r].flags.push("p_known");
for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age >= 31) { s.turn = t; break; }
G("worldStartDay")(s, C);
s.works = [["paint", 82, "窗台上的影子"], ["guitar", 60, "头一首会弹的歌"], ["run", 74, "校运会第一"], ["read", 55, "写给楼下那只猫"], ["paint", 58, "河面上的光"]]
  .map(([p, q, title], i) => ({ id: i + 1, p, m: "x", by: "qing", age: 18 + i, turn: 40 + i, title, q, tag: "", at: "" }));
const hear = (r, b) => G("partHear")(s, C, r, { part: "home", ...b });
s.persons.qing.money = s.persons.mei.money = 200;
for (const id of ["guitarold", "chairsoft", "lampfloor", "cat", "rug", "pots", "easel", "globe", "vase", "clock"]) hear("qing", { buy: id });
for (const id of ["shoes", "bear", "lights", "shelfbox"]) hear("mei", { buy: id });
hear("qing", { gift: "record" });
s.persons.qing.money = 13; s.persons.mei.money = 20;
hear("qing", { want: "guitargood" });
hear("mei", { chip: 6 });
hear("mei", { want: "oils" });
G("nestDay")(s, C, false);
const a = J(G("PART_HOME").view(s, C));
s.persons.qing.money = 20;
hear("qing", { want: "" }); hear("qing", { want: "guitargood" });
s.persons.qing.money = 30; G("nestDay")(s, C, false);
const b = J(G("PART_HOME").view(s, C));
hear("mei", { gift: "leaf" });
const c = J(G("PART_HOME").view(s, C));
s.persons.qing.money = 420;
hear("qing", { buy: "housecourt" });
const d = J(G("PART_HOME").view(s, C));
console.log(JSON.stringify({ a, b, c, d, works: s.works, money: 13 }));
