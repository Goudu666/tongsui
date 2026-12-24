#!/usr/bin/env node
// 给 tools/shots/skim.gd 录一段真房间：两个座位都照着心思过，从 --age 岁那年的头一天起，录 --days 个日子发给小满这边的每一条消息。
// 用法：npm run server:build && node tools/shots/skim_dump.mjs <输出.json> [--age=7] [--days=4] [--seed=5]
import { writeFileSync } from "node:fs";
import { G, C, fakeNakama, room } from "../../server/test/harness.mjs";

const OP = G("OP");
const arg = (k, d) => Number((process.argv.find((a) => a.startsWith(`--${k}=`)) || "").split("=")[1] ?? d);
const out = process.argv[2];
let dice = arg("seed", 5);
Math.random = () => { dice = (Math.imul(dice, 1664525) + 1013904223) >>> 0; return dice / 4294967296; };
const env = fakeNakama();
const qa = { userId: "u-qing", sessionId: "s-qing" };
const ma = { userId: "u-mei", sessionId: "s-mei" };
const made = env.rpc("rpcLifelineCreate", qa.userId, { name: "小满" });
env.rpc("rpcLifelineJoin", ma.userId, { code: made.code, name: "阿蘅" });
const R = room(env.nk, env.rpc("rpcLifelineOpen", qa.userId, { lifelineId: made.lifelineId }).matchId);
for (const p of [qa, ma]) R.attempt(p, { protocol: String(G("PROTOCOL_VERSION")) });
R.join([qa, ma]);
R.loop([R.msg(qa, OP.ROLL, { confirm: true }), R.msg(ma, OP.ROLL, { confirm: true })]);
const s = R.life();
while (G("lifeTimeAt")(s.turn).age < arg("age", 7)) s.turn++;
G("worldStartDay")(s, C);
s.world.fate = { mirror: null, qing: null, mei: null };
for (const r of ["qing", "mei"]) G("focusPick")(s, C, r, r === "qing" ? "body" : "you");
const from = s.turn;
R.sent.length = 0;
const log = [];
const snapshot = JSON.parse(JSON.stringify(G("snapshot")(R.state, "qing")));
for (let i = 0; i < 6000 && R.life().turn < from + arg("days", 4); i++) {
  const w = R.life().world, pe = w && w.event;
  const say = [];
  // 摆着事：看四秒，选头一个选得了的
  if (pe) {
    R.look = (R.look || 0) + 1;
    if (R.look % 40 === 0) for (const [p, r] of [[qa, "qing"], [ma, "mei"]]) if (pe.roles.includes(r) && !pe.choices[r]) {
      const ev = C.events.find((e) => e.id === pe.eventId) || C.story.events?.find((e) => e.id === pe.eventId);
      say.push(R.msg(p, OP.CHOOSE, { optionId: ev?.options?.[0]?.id }));
    }
  } else R.look = 0;
  R.loop(say);
  for (const x of R.sent) if (x.to === null || x.to.includes(qa.sessionId)) log.push({ at: i / 10, op: x.op, data: x.data });
  R.sent.length = 0;
}
writeFileSync(out, JSON.stringify({ snapshot, log }));
const cnt = {};
for (const x of log) cnt[x.op] = (cnt[x.op] || 0) + 1;
console.log(`${log.length} 条，${log.at(-1).at.toFixed(0)} 秒，到第 ${R.life().turn} 天`, JSON.stringify(cnt));
