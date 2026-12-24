// 地方记得他们（world.ts 的 worldTrace）：哪件事、几岁那年一起做过。墙上的身高、座椅背上的「正」字照它摆。
// 钉住：搭伴才记、自己做的不记 / 一年一笔 / 记满了头几回和最近的都在 / 行动没了痕迹跟着没。
import assert from "node:assert/strict";
import { G, C, J, NAMES } from "./harness.mjs";

const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age === age) return t; return -1; };
const spot = C.map.spots.find((s) => s.id === "alley_rope");

function day(s, age) {
  s.turn = turnAtAge(age);
  G("worldStartDay")(s, C);
  Object.assign(s.world, { fate: { mirror: null, qing: null, mei: null }, rest: true, slot: 3, minute: G("SLOTS")[3][0] });
  for (const r of ["qing", "mei"]) {
    s.persons[r].needs = { hunger: 80, energy: 80, mood: 80, clean: 80 };
    Object.assign(s.world.actors[r], { x: spot.at[0], y: spot.at[1] });
  }
}
const jump = (s, r) => assert.equal(G("worldAct")(s, C, r, "alley_rope", true, "play_alley").error, null);

const s = G("lifeCreate")(5, C);
for (const r of ["qing", "mei"]) G("lifeConfirm")(s, C, r, NAMES);

day(s, 8);
jump(s, "qing");
assert.equal(s.traces?.play_alley, undefined, "一个人跳的不留");
jump(s, "mei");
assert.deepEqual(J(s.traces.play_alley), [8], "一起跳了，记下八岁");
assert.equal(s.log.at(-1).act, "play_alley", "搭伴那一条写着是哪件事，客户端当场就能添上一道");

G("worldTrace")(s, "play_alley", 8);
G("worldTrace")(s, "play_alley", 9);
assert.deepEqual(J(s.traces.play_alley), [8, 9], "一年只留一笔");

for (let a = 10; a < 60; a++) G("worldTrace")(s, "play_alley", a);
const kept = J(s.traces.play_alley);
assert.equal(kept.length, G("TRACE_MAX"));
assert.deepEqual([kept[0], kept.at(-1)], [8, 59], "记满了丢中间的，头一回和最近一回都在");

s.traces.gone_action = [5];
G("lifeRepair")(s, C);
assert.equal(s.traces.gone_action, undefined, "行动没了，那处痕迹也抹掉");
assert.deepEqual(J(s.traces.play_alley), kept);

console.log("✓ 地方记得他们：搭伴才留痕、一年一笔、记满丢中间、悬空的抹掉");
