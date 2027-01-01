#!/usr/bin/env node
// 给 tools/shots/opening.gd 准备几帧真服务器发出来的状态（SNAPSHOT / WORLD），截开局引导用。
// 用法：npm run server:build && node tools/shots/opening_dump.mjs [输出，默认 tools/shots/opening.json]
import { writeFileSync } from "node:fs";
import { G, C, fakeNakama, room } from "../../server/test/harness.mjs";

const OP = G("OP");
const out = process.argv[2] || new URL("./opening.json", import.meta.url).pathname;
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

const frames = {};
const grab = (name) => {
  // 截图只看引导：把命运里抽到的那几件拿掉，免得一进来就弹一件随机的事挡住
  const w = R.life().world;
  for (const k of ["mirror", "qing", "mei"]) if (w.fate[k] && !(G("lifeFindEvent")(C, w.fate[k]).cue)) w.fate[k] = null;
  w.event = null;
  R.sent.length = 0;
  R.loop();
  R.loop();
  frames[name] = { snapshot: G("snapshot")(R.state, "qing"), world: G("worldView")(R.state) };
};
const life = () => R.life();
grab("day0_morning");
// 下楼到了街上：头一回碰上（上午，楼道里）在楼里，路标该指回「上楼」
const a = life().world.actors.qing;
const down = C.map.exits.find((e) => e.id === "building.hall_down");
a.x = down.arrive[0] + 300; a.y = down.arrive[1];
grab("day0_street");
// 某一天，换到第 n 个日子的早上（6 岁第二章、12 岁第三章 + 少年）
for (const [name, turn] of [["day12", 12], ["day36", 36]]) {
  const s = life();
  s.turn = turn;
  G("worldStartDay")(s, C);
  grab(name);
}
// 由头（docs/CUES.md）：够条件的一件、差一点的一件，各站到跟前看一眼。往后翻日子，翻到我碰得上的头一件
for (const [name, lock] of [["cue_open", false], ["cue_lock", true]]) {
  for (let turn = 13; turn < 60; turn++) {
    const s = life();
    s.turn = turn;
    G("worldStartDay")(s, C);
    if (s.world.fate.milestone) continue;
    s.world.slot = 2; s.world.minute = G("SLOTS")[2][0];
    const h = G("cueHints")(s, C).find((x) => !!x.lack === lock && x.role !== "mei" && G("worldOverlaps")(x.ev.when, 2));
    if (!h) continue;
    const r = h.zone.rect, me = s.world.actors.qing;
    me.x = r[0] + Math.min(r[2], 500) / 2; me.y = r[1] + r[3] / 2;
    grab(name);
    delete frames[name].world.focus; // 「心思放在哪儿」那张卡会盖住
    frames[name].world.event = null;
    console.log(name, turn, h.ev.id, h.lack);
    break;
  }
}
writeFileSync(out, JSON.stringify(frames));
console.log("✓", out, Object.keys(frames).map((k) => `${k}: ${frames[k].snapshot.life.turn} ${JSON.stringify(frames[k].world.story)}`).join("\n  "));
