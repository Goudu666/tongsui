// 搭伴那一句（content/together.yaml、world.ts 的 worldTogetherLine）：头一回说老的那句，往后不重样，说完了才重来；
// 小时候和老了说的不一样；旧存档（长卷上没记是哪件事）接着玩不出错；上学路上那句换了花样，「留一天」照样不摆它。
import assert from "node:assert/strict";
import { G, C, NAMES } from "./harness.mjs";

const act = (id) => C.map.actions.find((a) => a.id === id);
const line = G("worldTogetherLine");
const s = G("lifeCreate")(7, C);
for (const r of ["qing", "mei"]) G("lifeConfirm")(s, C, r, NAMES);
const say = (a) => {
  const text = line(s, a);
  s.log.push({ ...G("lifeEntry")(s, "together", text), act: a.id });
  return text;
};

// 三岁：能说的都说一遍才重来，一句不多一句不少
const skip = act("play_alley");
const at3 = [skip.together.text, ...skip.together.more.filter((l) => (l.from ?? 0) <= 3).map((l) => l.text)];
const got = at3.map(() => say(skip));
assert.equal(got[0], skip.together.text, "头一回还是那句老的");
assert.deepEqual([...got].sort(), [...at3].sort(), "说完一圈以前不重样");
assert.ok(at3.includes(say(skip)), "说完了再重来");

// 大了：先说这个岁数新添的
s.turn = 4 * 7;
const age = G("lifeAgeAt")(s.turn);
const fresh = skip.together.more.filter((l) => l.from > 3 && l.from <= age).map((l) => l.text);
assert.ok(fresh.length >= 3 && fresh.includes(say(skip)), `${age} 岁有新的说`);

// 每句都有轮得到的岁数；岁数不到的不说
for (const a of C.map.actions) for (const l of a.together?.more ?? []) assert.ok(l.text && (l.from ?? 0) <= (l.to ?? 999), a.id);
for (let i = 0; i < 40; i++) assert.ok(!skip.together.more.some((l) => l.from > age && l.text === say(skip)), "没到岁数的不说");

// 没写往后几句的，还是那一句；长卷上的旧条目没有 act，不算数、不报错
const plain = C.map.actions.find((a) => a.together?.text && !a.together.more);
s.log.push(G("lifeEntry")(s, "together", skip.together.text));
assert.equal(line(s, plain), plain.together.text);

// 上学路上：换了说法也还是上学，不当成「没什么事的一天」摆出来
const duty = act("duty");
s.log = [...duty.together.more.slice(0, 3).map((l, i) => ({ ...G("lifeEntry")(s, "together", l.text), act: "duty", turn: 14 + i, age: 7 }))];
const chapter = G("keepChapterAt")(C, 7);
assert.equal(G("keepDays")(s, C, chapter).length, 0, "上学不算哪一天");
console.log("together.test ✓");
