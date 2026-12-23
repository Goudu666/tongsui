#!/usr/bin/env node
// 给 tools/shots/menu.gd 准备几帧真服务器的状态，截点位菜单（协议 8）用。
// 用法：npm run server:build && node tools/shots/menu_dump.mjs [输出，默认 tools/shots/menu.json]
import { writeFileSync } from "node:fs";
import { G, C, fakeNakama, room } from "../../server/test/harness.mjs";

const OP = G("OP");
const out = process.argv[2] || new URL("./menu.json", import.meta.url).pathname;
const env = fakeNakama();
const qa = { userId: "u-qing", sessionId: "s-qing" };
const ma = { userId: "u-mei", sessionId: "s-mei" };
const made = env.rpc("rpcLifelineCreate", qa.userId, { name: "小满" });
env.rpc("rpcLifelineJoin", ma.userId, { code: made.code, name: "阿蘅" });
const open = env.rpc("rpcLifelineOpen", qa.userId, { lifelineId: made.lifelineId });
const R = room(env.nk, open.matchId);
R.join([qa, ma]);
R.state.record.life.rng = 7;
R.loop([R.msg(qa, OP.ROLL, { confirm: true }), R.msg(ma, OP.ROLL, { confirm: true })]);
const SLOTS = G("SLOTS");
const spot = (id) => C.map.spots.find((sp) => sp.id === id);
const frames = {};
/** 某个岁数、某一段，两个人站在哪、对门先做了一回什么 */
function scene(name, age, slot, qSpot, mSpot, mAct, prep) {
  const s = R.life();
  let turn = 0;
  while (G("lifeTimeAt")(turn).age < age) turn++;
  s.turn = turn;
  G("worldStartDay")(s, C);
  const w = s.world;
  w.rest = true;
  w.fate = { mirror: null, qing: null, mei: null };
  w.dutyDone = { qing: true, mei: true };
  w.slot = slot;
  w.minute = SLOTS[slot][0];
  const put = (r, id) => { const a = w.actors[r]; a.x = spot(id).at[0]; a.y = spot(id).at[1]; };
  put("qing", qSpot);
  put("mei", mSpot);
  if (prep) prep(s);
  if (mAct) { const e = G("worldAct")(s, C, "mei", mSpot, true, mAct).error; if (e) console.log("!", name, e); }
  w.event = null;
  R.sent.length = 0;
  R.loop();
  frames[name] = { snapshot: G("snapshot")(R.state, "qing"), world: G("worldView")(R.state) };
}
scene("teahouse", 17, 2, "tea_seat", "tea_seat", "tea_runner");
scene("park", 62, 4, "square_ground", "square_ground", null);
// 本事（docs/SKILLS.md）：二十四岁晚上在河对岸夜校，会计班上了一回、驾照还没报名
scene("class", 24, 4, "uni_night", "uni_night", null, (s) => { s.persons.qing.learn = { ledger: 1 }; s.persons.qing.money = 40; });
// 本事开出来的营生：三十岁晚上在小卖部柜台，有会计证的人多一件「给小铺子代账」
scene("sidejob", 30, 4, "shop_counter", "shop_counter", null, (s) => { s.persons.qing.flags.push("sk_ledger", "sk_license"); s.persons.qing.money = 86; });
// 驾校：没驾照的人「开夜班出租」做不了，「去驾校学车」得摆得出来
// 小时候学的：十一岁放了学在茶馆，跟弦师学了两回；手头 3 块（少年宫的器乐班交不起）
scene("kidclass", 11, 3, "tea_seat", "tea_seat", null, (s) => { const p = s.persons.qing; p.flags = p.flags.filter((f) => !f.startsWith("sk_")); p.learn = { music: 2 }; p.money = 3; });
// 十六岁，字练出来了：胡同口支张桌子替人写字
scene("kidjob", 16, 3, "alley_rope", "alley_rope", null, (s) => { const p = s.persons.qing; p.flags = p.flags.filter((f) => !f.startsWith("sk_")); p.flags.push("sk_brush"); p.money = 6; });
// 「本事」那一页：二十四岁，学到手三样、会计班上了一回，手头 40 块
scene("skills", 24, 4, "uni_night", "uni_night", null, (s) => { const p = s.persons.qing; p.flags = p.flags.filter((f) => !f.startsWith("sk_")); p.flags.push("sk_swim", "sk_brush", "sk_cook"); p.learn = { ledger: 1 }; p.money = 40; });
scene("drive", 24, 3, "drive_yard", "drive_yard", null, (s) => { const p = s.persons.qing; p.flags = p.flags.filter((f) => !f.startsWith("sk_")); p.money = 40; });
// 上班日怎么上（docs/CAREER.md 第八节）：办公室的三种过法；早点铺的菜单最长，看一排摆不摆得下
const job = (flag) => (s) => { s.world.rest = false; s.world.off = {}; s.world.dutyDone = {}; for (const r of ["qing", "mei"]) { const p = s.persons[r]; p.flags = p.flags.filter((f) => !f.startsWith("job_")); p.flags.push(flag); for (const k of ["body", "mind", "charm"]) p.stats[k] = Math.min(p.stats[k], 5.6); } };
scene("office", 24, 1, "office_desk", "office_desk", null, job("job_desk"));
scene("stall", 24, 0, "breakfast_stall", "breakfast_stall", null, job("job_trade"));
writeFileSync(out, JSON.stringify(frames));
console.log("✓", out, Object.keys(frames).join(" "));
