// 年代错位：写死的钱数、当时才有（或早没了）的东西，五个出生年代各算一遍都要对得上（tools/period.mjs，表在 content/period.yaml）。
import assert from "node:assert/strict";
import { G, C } from "./harness.mjs";
import { STAGE_AGES, periodAmount, periodCheck, periodSpans, periodTable } from "../../tools/period.mjs";

// ---------- 岁数和引擎的阶段表对得上 ----------
{
  const table = G("STAGE_TABLE");
  for (const [i, row] of table.entries()) {
    assert.equal(STAGE_AGES[row.stage][0], row.fromAge, `${row.stage} 从几岁起`);
    if (table[i + 1]) assert.equal(STAGE_AGES[row.stage][1], table[i + 1].fromAge - 1, `${row.stage} 到几岁`);
  }
}

// ---------- 算年份 ----------
{
  const spans = Object.fromEntries(periodSpans(C, { stage: "young", requires: { minAge: 23, maxAge: 29 } }).map(([id, a, b]) => [id, [a, b]]));
  assert.deepEqual(spans.c65, [1988, 1994]);
  assert.deepEqual(spans.c02, [2025, 2031]);
  const net = periodSpans(C, { stage: "teen", requires: { flags: ["era_wangba"] } });
  assert.ok(net.every(([, a]) => a >= 2000) && !net.some(([id]) => id === "c65"), "带 era_ 标记的事只算那几年，赶不上的年代不列");
  assert.deepEqual(["五", "十", "二十五", "三十", "一百五", "12"].map(periodAmount), [5, 10, 25, 30, 100, 12]);
}

// ---------- 该拦的拦，不该拦的放 ----------
{
  const T = { ...periodTable(), keep: {} };
  const why = (stage, text, requires = {}) => periodCheck({ ...C, events: [{ id: "x", stage, requires, text, options: [] }], story: { events: [] } }, T).findings.length;
  const bad = [
    ["young", "厂里说谁先交十块归谁。"], ["old", "门票十块。"], ["middle", "一张挣五块。"], ["young", "多找了你一毛。"], ["old", "一块钱一张。"], ["middle", "一个月二百块。"],
    ["teen", "一人交三十块，明天截止。"], ["childhood", "五块钱一只。"], ["childhood", "五分钱一张站台票。"], ["teen", "三毛一分钟。"],
    ["teen", "掏出手机看了一眼。"], ["young", "网吧里坐满了人。"], ["middle", "出门用公用电话打回去。"],
  ];
  for (const [st, t] of bad) assert.ok(why(st, t) > 0, `该拦没拦：${st}「${t}」`);
  const good = [
    ["middle", "墙上那一块颜色比别处深。"], ["old", "两个人一块儿往河边走。"], ["young", "十块砖码在门口。"], ["old", "修了一辈子，没收过一分钱。"], ["middle", "期末六十一分。"],
    ["childhood", "你攥着五毛钱去打酱油。"], ["childhood", "碗底下压着两块钱。"], ["old", "柜底那本存折还在。"], ["old", "掏出手机看了一眼。"], ["teen", "满手机油。"], ["young", "鸡毛掸子搁在门后。"],
  ];
  for (const [st, t] of good) assert.equal(why(st, t), 0, `不该拦：${st}「${t}」`);
  assert.equal(why("teen", "网吧门口挂着棉门帘。", { flags: ["era_wangba"] }), 0, "挂了年代标记的不算错位");
}

// ---------- 全库 ----------
{
  const { findings, keepUnused } = periodCheck(C);
  assert.deepEqual(findings.map((f) => `${f.id}.${f.field}：${f.why}`), [], "年代对不上的字，改法见 docs/MONEY.md 第四节");
  assert.deepEqual(keepUnused, [], "content/period.yaml 的 keep 里有用不着的");
  console.log(`✓ 年代错位：${C.events.length + C.events.filter((e) => e.cue).length} 件事按 ${C.eras.cohorts.length} 个出生年代各算一遍，钱数、物件、说法都对得上`);
}
