#!/usr/bin/env node
// 把重场戏读出来：几对影子各过一辈子，碰上重场戏就照玩的人看见的顺序打出来（选之前的几句、卡、选了什么、选完的几句）。
// 改 content/drama.yaml 以后先读一遍：一句一句单看都对，连起来不一定顺（docs/DRAMA.md）。
//
// 用法：npm run content && npm run server:build && node tools/drama.mjs [几世，默认 2] [--seed=1] [--as=qing|mei|both] [--only=ls_morning] [--stat] [--nick]
//   --only   只打 id 以它开头的事（逗号隔开几样）
//   --nick   两个人一出生就有外号（影子自己不起），读主线里喊外号的那几处
//   --stat   不打字，只数每件重场戏出现了几回、平均几句，和一句都没说出来过的内容
import { readFileSync } from "node:fs";
import { loadEngine } from "./engine.mjs";

const args = process.argv.slice(2);
const opt = (k, d) => { const a = args.find((x) => x.startsWith(`--${k}=`)); return a ? a.slice(k.length + 3) : d; };
const LIVES = Number(args.find((a) => /^\d+$/.test(a)) || 2);
const SEED = Number(opt("seed", 1));
const AS = opt("as", "qing") === "both" ? ["qing", "mei"] : [opt("as", "qing")];
const ONLY = opt("only", "").split(",").filter(Boolean);
const STAT = args.includes("--stat");
const NICK = args.includes("--nick");

const G = loadEngine(readFileSync(new URL("../server/build/index.js", import.meta.url), "utf8"), { console, JSON, Math });
const C = G("CONTENT");
const OFF = { qing: false, mei: false };
const seen = {};

const wanted = (id) => !ONLY.length || ONLY.some((o) => id.startsWith(o));
const show = (lines) => { for (const l of lines || []) console.log(`    ${l.v ? "✎" : " "} ${l.t}${l.c ? `\u3000♪${l.c}` : ""}`); };
const count = (id, part, view) => {
  const s = (seen[id] = seen[id] || { n: 0, before: 0, after: 0 });
  if (part === "after") s.n++;
  s[part] += view ? Math.max(...Object.values(view).map((x) => x.length)) : 0;
};

for (let i = 0; i < LIVES; i++) {
  const s = G("lifeCreate")((SEED + i) * 7919, C, undefined, undefined, i % 2 === 1); // 单数的几世照投胎来（多半不住对门）
  for (const r of ["qing", "mei"]) G("lifeConfirm")(s, C, r, { qing: "阿蘅", mei: "小满" });
  if (NICK) s.nick = { qing: { n: "大个儿", st: "ok", at: 6, asked: 26 }, mei: { n: "门牙", st: "ok", at: 6, asked: 26 } };
  if (!STAT) console.log(`\n════════ 种子 ${SEED + i}：${s.abode ? `${s.abode.qing} / ${s.abode.mei}` : "对门"} ════════`);
  let guard = 0;
  while (s.phase !== "ended" && guard++ < 1e6) {
    const r = G("worldAdvance")(s, C, 0.1, OFF);
    const pe = r.started;
    if (pe) {
      const v = G("dramaBefore")(s, C, pe);
      const has = C.drama.list[pe.eventId];
      if (has) count(pe.eventId, "before", v);
      if (has && !STAT && wanted(pe.eventId)) {
        const ev = G("lifeFindEvent")(C, pe.eventId);
        for (const role of AS) if (pe.roles.includes(role)) {
          console.log(`\n── ${G("lifeAgeAt")(s.turn)} 岁 · ${pe.eventId} · ${s.persons[role].name}看`);
          show(v && v[role]);
          console.log(`    【${ev.title}】${ev.text}`);
        }
      }
      for (const role of pe.roles) if (s.world.event) {
        const c = G("worldChoose")(s, C, role, G("lifeShadowChoose")(s, C, role, pe.eventId), true);
        if (c.entry) r.entries.push(c.entry);
      }
    }
    for (const e of G("dramaEntries")(s, C, r.entries)) {
      const id = e.kind === "death" ? "death" : e.events.qing || e.events.mei;
      if (!C.drama.list[id]) continue;
      count(id, "after", e.drama);
      if (STAT || !wanted(id)) continue;
      if (e.kind === "death") console.log(`\n── 讣告：${e.text}`);
      else {
        const ev = G("lifeFindEvent")(C, id);
        console.log(`    → ${["qing", "mei"].filter((r) => e.choices[r]).map((r) => `${s.persons[r].name}：${(ev.options.find((o) => o.id === e.choices[r]) || {}).text}`).join("\u3000")}`);
      }
      for (const role of AS) if (e.drama && e.drama[role]) { if (!e.events[role] && e.kind !== "death") console.log(`    （${s.persons[role].name}在旁边看着）`); show(e.drama[role]); }
      if (e.kind !== "death" && e.text) console.log(`    = ${e.text}`);
    }
  }
}

if (STAT) {
  console.log("重场戏".padEnd(24) + "回数  选之前几句  选完几句");
  for (const id of Object.keys(C.drama.list)) {
    const x = seen[id] || { n: 0, before: 0, after: 0 };
    console.log(id.padEnd(26) + String(x.n).padStart(4) + (x.n ? (x.before / x.n).toFixed(1) : "—").padStart(10) + (x.n ? (x.after / x.n).toFixed(1) : "—").padStart(10));
  }
}
