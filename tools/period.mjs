#!/usr/bin/env node
// 年代错位检查：两个人可能生在五个年代里的任何一个，同一件事会落在相差三四十年的日子里。
// 写死的钱数、当时才有（或早就没了）的东西，换个年代就不对。表在 content/period.yaml，规矩见 docs/MONEY.md 第四节。
//
//   npm run content && node tools/period.mjs      有错位的列出来，退出码 1
//
// server/test/period.test.mjs 用的是同一个 periodCheck，所以 CI 里也会拦。
import { readFileSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath, pathToFileURL } from "node:url";
import { parse } from "yaml";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");

// 五个阶段各是几岁到几岁（server/src/life.ts 的 lifeStageOf；period.test.mjs 对着引擎核一遍）
export const STAGE_AGES = { childhood: [3, 11], teen: [12, 17], young: [18, 29], middle: [30, 59], old: [60, 85] };

const NUM = "[一二两三四五六七八九十百千几半\\d]";
// 钱数。「一块砖」「一块儿」「六十一分」不是钱，所以块和分都要看前后的字
const MONEY = [
  new RegExp(`(${NUM}+)(?:来|多)?块钱`, "u"),
  new RegExp(`([二两三四五六七八九]?十${NUM}?|${NUM}*百${NUM}*)块(?!儿|砖|糖|布|石|玻璃|木)`, "u"),
  new RegExp(`(?:收|挣|差|给了|花了?|要|剩|涨到了?|门票|包夜|便宜|多了|一天|一晚上?|一个月|一年)(${NUM}+)块(?=[，。！？；：」、一二两三四五六七八九]|$)`, "u"),
  new RegExp(`(${NUM}+)块(?:一[只个张斤串辆双回本]|的(?:票子|，|。|：|$))`, "u"),
  new RegExp(`(${NUM}+)元(?!件|旦|宵|气)`, "u"),
];
const MAO = new RegExp(`(?<!鸡|羽|眉|皮|猫|汗|棉|睫|绒)[一二两三四五六七八九几]毛(?!衣|巾|线|笔|票|病|驴|茸|边|刺|孩|豆)`, "u");
const FEN = /[一二两三四五六七八九几]分钱|挣[一二两三五]分|赔[一二两三五八]分/u;
const IDIOM = /(没|不|别)[^，。]{0,6}一分钱|一分钱(也|都)?[没不]/u; // 「没收过一分钱」是俗话，不是价钱

const DIGIT = { 一: 1, 二: 2, 两: 2, 三: 3, 四: 4, 五: 5, 六: 6, 七: 7, 八: 8, 九: 9, 几: 1, 半: 0.5 };
/** 「二十五」→ 25。只用来和 kid_max 比大小，过百的一律算大 */
export function periodAmount(s) {
  if (/^\d+$/.test(s)) return Number(s);
  if (/[百千]/.test(s)) return 100;
  const i = s.indexOf("十");
  if (i < 0) return DIGIT[s[0]] ?? 0;
  return (i > 0 ? DIGIT[s[0]] ?? 1 : 1) * 10 + (DIGIT[s[i + 1]] ?? 0);
}

/** 这件事在每个出生年代里最早、最晚落在哪一年：[[年代 id, 从, 到]…]，这个年代碰不上的不列 */
export function periodSpans(C, ev) {
  const rq = ev.requires ?? {};
  const [a, b] = STAGE_AGES[ev.stage] ?? [3, 85];
  let lo = -Infinity, hi = Infinity;
  for (const e of C.eras.events) for (const f of e.flags) {
    // era_ 标记：有它的只在那几年，notFlags 写了它的只在那之前或之后（之后的不好算，不收窄）
    if ((rq.flags ?? []).includes(f)) { lo = Math.max(lo, e.year); hi = Math.min(hi, e.until ?? Infinity); }
    if ((rq.notFlags ?? []).includes(f) && e.until == null) hi = Math.min(hi, e.year);
  }
  return C.eras.cohorts
    .map((c) => [c.id, Math.max(lo, c.born + Math.max(a, rq.minAge ?? 0)), Math.min(hi, c.born + Math.min(b, rq.maxAge ?? 99))])
    .filter(([, x, y]) => x <= y);
}

function fieldsOf(ev) {
  const out = [];
  for (const k of ["hint", "title", "text", "next"]) if (ev[k]) out.push([k, ev[k]]);
  for (const o of ev.options ?? []) {
    out.push([`options.${o.id}`, o.text]);
    if (o.after) out.push([`options.${o.id}.after`, o.after]);
    if (o.lock) out.push([`options.${o.id}.lock`, o.lock]);
  }
  for (const [id, r] of Object.entries(ev.resonance ?? {})) out.push([`resonance.${id}`, `${r.text ?? ""}\n${r.memory ?? ""}`]);
  if (ev.dissonance?.text) out.push(["dissonance", ev.dissonance.text]);
  for (const [i, c] of (ev.catches ?? []).entries()) out.push([`catches[${i}]`, `${c.text ?? ""}\n${c.memory ?? ""}`]);
  return out;
}

export function periodTable() { return parse(readFileSync(join(root, "content/period.yaml"), "utf8")); }

/** 全库查一遍。返回 { findings: [{ id, field, text, why }], keepUnused: [没用上的 keep] } */
export function periodCheck(C, T = periodTable()) {
  const words = T.words.map((w) => ({ ...w, re: new RegExp(w.re, "u"), from: w.from ?? -Infinity, to: w.to ?? Infinity }));
  const raw = [];
  const outside = (spans, from, to) => spans.filter(([, x, y]) => y < from || x > to).map(([id]) => id);
  for (const ev of [...C.events, ...C.story.events]) {
    const spans = periodSpans(C, ev);
    const kid = ev.stage === "childhood" || ev.stage === "teen";
    for (const [field, t] of fieldsOf(ev)) {
      const push = (why) => raw.push({ id: ev.id, field, text: t.trim(), why });
      const yuan = MONEY.map((re) => re.exec(t)).find(Boolean);
      const mao = MAO.exec(t), fen = IDIOM.test(t) ? null : FEN.exec(t);
      if (!kid) {
        const m = yuan ?? mao ?? fen;
        if (m) push(`成年以后的事写死了钱数「${m[0]}」`);
      } else {
        if (yuan && periodAmount(yuan[1]) >= T.prices.kid_max) push(`小时候的钱数太大「${yuan[0]}」，五个年代对不齐`);
        const late = (m, to) => { const bad = m ? outside(spans, -Infinity, to) : []; if (bad.length) push(`「${m[0]}」：${bad.join("、")} 过到这儿已经是 ${to} 年以后`); };
        late(mao, T.prices.mao_to);
        late(fen, T.prices.fen_to);
      }
      for (const w of words) {
        const m = w.re.exec(t);
        const bad = m ? outside(spans, w.from, w.to) : [];
        if (bad.length) push(`「${m[0]}」只在 ${w.from === -Infinity ? "" : w.from}–${w.to === Infinity ? "" : w.to} 有，${bad.join("、")} 碰上这件事时不在这几年里`);
      }
    }
  }
  const keep = T.keep ?? {};
  const used = new Set(raw.filter((f) => keep[f.id]).map((f) => f.id));
  return { findings: raw.filter((f) => !keep[f.id]), keepUnused: Object.keys(keep).filter((id) => !used.has(id)) };
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  const C = JSON.parse(readFileSync(join(root, "client/data/content.json"), "utf8"));
  const { findings, keepUnused } = periodCheck(C);
  for (const f of findings) console.log(`✗ ${f.id}.${f.field}：${f.why}\n    ${f.text.replace(/\n/g, " / ")}`);
  for (const id of keepUnused) console.log(`✗ period.yaml keep.${id}：已经用不着了，删掉`);
  if (findings.length || keepUnused.length) process.exit(1);
  console.log(`✓ 年代错位：${C.events.length + C.story.events.length} 件事按 ${C.eras.cohorts.length} 个出生年代各算一遍，钱数、物件、说法都对得上`);
}
