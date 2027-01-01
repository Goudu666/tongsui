// 给 tools/shots/deeds.gd 备一份一个人过的存档：翻到几岁、几点、能力值多少。
//   npm run server:build && node tools/shots/deeds-save.mjs 出到哪儿.json 岁数 [几点=10] [能力值=3] [住哪儿=yard]
import { writeFileSync } from "node:fs";
import { G, C, J, fakeNakama, room } from "../../server/test/harness.mjs";

const [out, age = "20", hour = "10", stat = "3", home = "yard"] = process.argv.slice(2);
const me = { userId: "u-me-0000000000", sessionId: "s", username: "me" }, OP = G("OP");
let nk, rpc, made, r;
do { // 家境是投胎定的：投到住这儿的为止
  ({ nk, rpc } = fakeNakama());
  made = rpc("rpcLifelineCreate", me.userId, { name: "小满", solo: true });
  r = room(nk, rpc("rpcLifelineOpen", me.userId, { lifelineId: made.lifelineId }).matchId);
  r.join([me]);
  r.loop([r.msg(me, OP.ROLL, { confirm: true })]);
  for (let i = 0; i < 400 && r.life().phase !== "life"; i++) r.loop([]);
} while (G("worldHomeBed")(r.life(), C, "qing").scene !== home);
const s = r.life();
while (G("lifeAgeAt")(s.turn) < Number(age)) s.turn++;
G("folkSync")(s, C);
G("worldStartDay")(s, C);
s.world.fate = { mirror: null, qing: null, mei: null };
s.world.event = null;
for (const who of ["qing", "mei"]) for (const k of ["body", "mind", "charm"]) s.persons[who].stats[k] = Number(stat);
G("cityMove")(s, "qing", [-57, 58, 0, 0]);
for (let i = 0; i < 20; i++) r.loop([]);
const life = r.life();
life.world.minute = Number(hour) * 60;
const items = J(Object.fromEntries(nk.store));
for (const k in items) if (k.startsWith("lifelines/")) items[k].value.life = J(life);
writeFileSync(out, JSON.stringify({ "tongsui.local.v1": JSON.stringify({ ver: 99, clock: 9999, items }) }));
console.log(made.lifelineId, `${hour} 点`, life.persons.qing.stats);
