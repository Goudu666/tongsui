#!/usr/bin/env node
/**
 * 连玩几个钟头还有多少新鲜的：每二十分钟换一样爱好轮着来，数每个钟头里头一回见的占几成、这一个钟头里已经见过的占几成。
 *
 *   npm run server:build
 *   node tools/freefresh.mjs [钟头=5] [--age=25] [--id=只量这一样] [--mix] [--again]   # --mix 点「轮着来」，不替他换做法； --again 列出一个钟头里重得最多的
 */
import { C, G, NAMES } from "../server/test/harness.mjs";

const args = process.argv.slice(2);
const opt = (k) => args.find((a) => a.startsWith(`--${k}=`))?.slice(k.length + 3);
const hours = +(args.find((a) => /^\d/.test(a)) ?? 5);
const age = +(opt("age") ?? 25);
const every = C.pursuits.list.filter((k) => (!opt("id") || k.id === opt("id")) && age >= k.ages[0]);
const KINDS = { say: "头上冒的话", made: "做成的", step: "做到哪儿", visit: "小岔子", ask: "有人来问", lv: "升级" };
const mix = args.includes("--mix");
const DT = 0.1, SPD = 3, TURN = 1200; // 一跳几秒、平常快慢、多久换一样

const rows = {}, again = {};
for (const seed of [11, 12]) {
  const s = G("lifeCreate")(seed, C);
  for (const r of ["qing", "mei"]) G("lifeConfirm")(s, C, r, NAMES);
  while (G("lifeTimeAt")(s.turn).age < age) s.turn++;
  G("worldStartDay")(s, C);
  for (const r of ["qing", "mei"]) s.persons[r].money = 300;

  const turn = (k) => { const w = G("mixNext")(s, C, "qing", k, []); if (!w || G("freeDo")(s, C, "qing", k.id, w.id)) return false; s.free.who.qing.mix = [w.id]; return true; };
  /** 做得了的里头开得最晚的一种 */
  const start = (k) => mix ? turn(k) : k.ways.filter((w) => w.who !== "duo" && !w.near && !G("pursuitCant")(s, C, "qing", k, w))
    .sort((a, b) => b.lv - a.lv).some((w) => !G("freeDo")(s, C, "qing", k.id, w.id));
  const list = every.filter((k) => start(k)); // 没去报到的行当、够不着的做不了，跳过
  if (!list.length) throw new Error("一样都做不了");
  const seen = new Set(), hour = new Set();
  let key = "", visit = 0, ask = 0;
  for (let i = 0; i < (hours * 3600) / DT; i++) {
    const t = i * DT, k = list[Math.floor(t / TURN) % list.length], out = [];
    if (i % (3600 / DT) === 0) hour.clear();
    if (i % 50 === 0 && s.free?.who.qing?.id !== k.id) { start(k); key = ""; }
    if (!s.free) throw new Error(`${k.name} 开不了头`);
    if (i % 50 === 0 && !s.free.who.mei) G("freePick")(s, C, "mei", null);
    G("freeTick")(s, C, DT * SPD, DT, SPD);
    const f = s.free, d = f.who.qing, last = d?.last;
    if (last && d.way + d.k !== key) {
      key = d.way + d.k;
      if (last.say) out.push(["say", last.say]);
      if (last.step) out.push(["step", JSON.stringify(last.step)]);
      if (last.made) out.push(["made", `${last.made.title}：${last.made.text}`]);
      if (last.lv) { out.push(["lv", k.id + last.lv]); if (!mix) start(k); }
    }
    if (f.visit && f.visit.n !== visit) { visit = f.visit.n; out.push(["visit", f.visit.text]); }
    if (f.knock && f.knock.role === "qing") { out.push(["ask", f.knock.def?.text ?? f.knock.id]); G("freeAskPick")(s, C, "qing", ask++ % 2); }
    if (s.persons.qing.pursuits?.[k.id]?.wall) G("wallChoose")(s, C, "qing", "grind");
    for (const [kind, text] of out) {
      const row = ((rows[Math.floor(t / 3600)] ??= {})[kind] ??= [0, 0, 0]), id = kind + text;
      row[0]++;
      if (!seen.has(id)) row[1]++;
      if (hour.has(id)) { row[2]++; again[text] = (again[text] ?? 1) + 1; }
      seen.add(id);
      hour.add(id);
    }
  }
}

const pct = (a, b) => `${b ? Math.round((100 * a) / b) : 0}%`;
console.log(`${age} 岁起，${every.length} 样里做得了的轮着来，两个种子合着数。每格：几样 / 头一回见的 / 这个钟头里见过的`);
for (const [h, row] of Object.entries(rows)) {
  const all = Object.values(row).reduce((a, b) => a.map((x, i) => x + b[i]), [0, 0, 0]);
  console.log(`第 ${+h + 1} 个钟头  合计 ${all[0]} / ${pct(all[1], all[0])} / ${pct(all[2], all[0])}   ${Object.entries(row).map(([k, x]) => `${KINDS[k]} ${x[0]} / ${pct(x[1], x[0])} / ${pct(x[2], x[0])}`).join("   ")}`);
}
if (args.includes("--again")) console.log(Object.entries(again).sort((a, b) => b[1] - a[1]).slice(0, 20).map(([t, n]) => `×${n} ${t}`).join("\n"));
