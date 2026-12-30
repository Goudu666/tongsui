#!/usr/bin/env node
/**
 * 比赛打多了，输赢的话重不重：一个人一样运动一直打下去（岁数跟着往上走），数每一场赛后那句话是第几回听见、隔了几场又听见。
 * 照内容里的原句认（填了人名、地方也算同一句），所以「换个人名再说一遍」骗不过它。
 *
 *   npm run server:build
 *   node tools/matches.mjs [场数=200] [--age=22] [--stay] [--id=只量这一样] [--list] [--duo]
 *     --stay 岁数停着不走（停下来过的日子一直打）；不写是一场长一点，走到六十岁
 *     --list 列出听得最多的几句
 *     --duo  两个人一直练同一样，数他们自己比的那些回
 */
import { C, G, NAMES } from "../server/test/harness.mjs";

const args = process.argv.slice(2), opt = (k) => args.find((a) => a.startsWith(`--${k}=`))?.slice(k.length + 3);
const duo = args.includes("--duo"), want = +(args.find((a) => /^\d/.test(a)) ?? 200), from = +(opt("age") ?? 22), stay = args.includes("--stay");
const med = (a) => [...a].sort((x, y) => x - y)[a.length >> 1] ?? 0;
const turnAt = (age) => { let t = 0; while (G("lifeTimeAt")(t).age < age) t++; return t; };
const esc = (x) => x.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");

/** 内容里每一句的样子：空当成「随便什么」 */
const lines = [];
(function walk(x) { if (typeof x === "string") lines.push(x); else if (x && typeof x === "object") Object.values(x).forEach(walk); })(C.sport);
const shapes = [...new Set(lines)].filter((x) => x.length >= 8).map((x) => [x, x.includes("{") ? new RegExp("^" + x.split(/\{\w+\}/).map(esc).join(".{1,12}") + "$") : null]);
const plain = new Set(shapes.filter((x) => !x[1]).map((x) => x[0])), open = shapes.filter((x) => x[1]);
const shapeOf = (t) => plain.has(t) ? t : open.find((x) => x[1].test(t))?.[0] ?? t.replace(/\d+/g, "#");

for (const d of C.pursuits.list.filter((k) => C.sport.risk[k.id] || G("SPORT_MIND").includes(k.id))) {
  if (opt("id") && opt("id") !== d.id) continue;
  const all = { heard: [], gap: [], kinds: [], most: [], soon: [] }, tally = {};
  for (const seed of [5, 6, 7]) {
    const s = G("lifeCreate")(seed, C, undefined, "c92");
    for (const r of ["qing", "mei"]) G("lifeConfirm")(s, C, r, NAMES);
    s.turn = turnAt(from); G("worldStartDay")(s, C); G("freeStart")(s);
    const p = s.persons.qing, last = new Map(), n = new Map(), gaps = [];
    for (const r of ["qing", "mei"]) s.persons[r].pursuits = { [d.id]: { xp: 1500, n: 400, lv: 8, from: 8 } };
    let k = 0, soon = 0;
    for (let i = 0; k < want && i < want * 40; i++) {
      if (!stay) s.turn = turnAt(from + Math.floor((60 - from) * k / want));
      const age = G("lifeAgeAt")(s.turn), ways = d.ways.filter((w) => (duo ? !C.sport.matches[w.id] && !w.who : C.sport.matches[w.id] && !C.sport.matches[w.id].pair) && age >= (w.requires.minAge ?? 0) && age <= (w.requires.maxAge ?? 120));
      p.needs.energy = 80; G("sportWell")(C, p);
      const w = ways[Math.floor(i / 12) % ways.length], ask = (role) => G("sportRound")({ s, c: C, role, id: d.id, way: w, lv: 8, age, duo, nth: 0, own: {} }), r = ask("qing");
      if (duo) ask("mei");
      if (!r?.made || r.made.won === undefined || (duo && !r.made.title.startsWith("跟 TA"))) continue;
      const key = shapeOf(r.made.text);
      if (last.has(key)) { gaps.push(k - last.get(key)); if (k - last.get(key) <= 20) soon++; }
      last.set(key, k++); n.set(key, (n.get(key) ?? 0) + 1); tally[key] = (tally[key] ?? 0) + 1;
    }
    all.kinds.push(n.size); all.most.push(Math.max(...n.values())); all.gap.push(med(gaps)); all.soon.push(soon);
  }
  console.log(`${d.name}：${want} 场里不一样的话 ${med(all.kinds)} 句；听得最多的一句 ${med(all.most)} 回；再听见隔 ${med(all.gap)} 场；二十场以内又听见的 ${med(all.soon)} 回`);
  if (args.includes("--list")) for (const [t, x] of Object.entries(tally).sort((a, b) => b[1] - a[1]).slice(0, 12)) console.log(`   ${x} 回  ${t}`);
}
