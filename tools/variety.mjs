#!/usr/bin/env node
// 一局一局有多不一样：随机事件池的「重复率」、家境差别、伏笔回收、没得选的事。
// 用 tools/balance.mjs 的机器人真实过完很多条人生（几个进程分头跑），再看每个人各自碰上了哪些事。
//
//   npm run build && node tools/variety.mjs            # 默认 400 条人生（800 个人），四个进程，约两分钟
//   node tools/variety.mjs --lives 800 --jobs 4
//   node tools/variety.mjs --raw out.json              # 用现成的 balance --raw 结果，不重跑
//   node tools/variety.mjs --json report.json          # 把数写出来（对照 main 用）
//   node tools/variety.mjs --static                    # 只做静态检查（不跑人生）：没得选的事、近似重复、埋了不收的伏笔
//
// 看什么：
//   一世几件     每个人一辈子碰上几件随机事（主线、关口不算）
//   再来一世重复  第二世碰上的随机事里，上一世也碰上过的占几成（同一个位置的人，接着的两条人生）——越低越像「换了一辈子」
//   常客         一半以上的人一辈子都会碰上的事（每局都一样的那几件）
//   没人碰上     池子里放着、这么多世一回也没出来的事
//   家境专属     这个人碰上的事里，只有这一档人家才碰得上的占几成（按出现的人里八成以上是这一档算）
//   伏笔回收     碰上的事里，要的是早先某件随机事打下的标记的（前面埋、后面收）
import { readFileSync, writeFileSync, mkdtempSync, readdirSync } from "node:fs";
import { spawn } from "node:child_process";
import { tmpdir } from "node:os";
import { join } from "node:path";
import vm from "node:vm";

const args = process.argv.slice(2);
const arg = (name, dflt) => { const i = args.indexOf("--" + name); return i >= 0 ? args[i + 1] : dflt; };
const LIVES = Number(arg("lives", 400));
const JOBS = Math.max(1, Number(arg("jobs", 4)));
const RAW = arg("raw", null);
const JSON_OUT = arg("json", null);
const STATIC_ONLY = args.includes("--static");
const BUILD = arg("build", null);
const LIST = Number(arg("list", 12));

const buildPath = BUILD ?? new URL("../server/build/index.js", import.meta.url).pathname;
const ctx = vm.createContext({ console, JSON, Math, Date });
vm.runInContext(readFileSync(buildPath, "utf8"), ctx);
const C = vm.runInContext("CONTENT", ctx);

const STAGES = ["childhood", "teen", "young", "middle", "old"];
const STAGE_CN = { childhood: "童年", teen: "少年", young: "青年", middle: "中年", old: "老年" };
const WEALTH_CN = ["清贫", "小康", "殷实"];
const pool = C.events.filter((e) => e.kind === "mirror" || e.kind === "solo");
const poolOf = new Map(pool.map((e) => [e.id, e]));
const pct = (n, d) => (d ? Math.round((n / d) * 1000) / 10 : 0);
const mean = (a) => (a.length ? a.reduce((x, y) => x + y, 0) / a.length : 0);
const f1 = (x) => (Math.round(x * 10) / 10).toFixed(1);
const out = { lives: 0 };

// ---------- 静态：标记从哪来、到哪去 ----------
// 谁读这个标记（requires / either / unlock / flagsIf 的条件 / expect / lockBy / homePays），出了随机事件池也算
const readers = new Map(); // flag -> Set(读它的地方)
function addReader(f, where) { if (!readers.has(f)) readers.set(f, new Set()); readers.get(f).add(where); }
function walk(node, where, inReq) {
  if (Array.isArray(node)) { for (const x of node) walk(x, where, inReq); return; }
  if (!node || typeof node !== "object") return;
  for (const [k, v] of Object.entries(node)) {
    // 记在哪件事 / 哪条结局名下：选项（带 effects 的）记到它那件事上
    const w = node.id && typeof node.id === "string" && !("effects" in node) ? node.id : where;
    if (inReq && (k === "flags" || k === "notFlags") && Array.isArray(v)) { for (const f of v) if (typeof f === "string") addReader(f, w); continue; }
    if (k === "requires" || k === "either" || k === "unlock" || k === "any") { walk(v, w, true); continue; }
    if (k === "flagsIf" && Array.isArray(v)) { for (const x of v) { for (const f of [...(x.flags || []), ...(x.notFlags || [])]) addReader(f, w); } continue; }
    if ((k === "expect" || k === "lockBy") && v && typeof v === "object" && !Array.isArray(v)) { for (const f of Object.keys(v)) addReader(f, w); continue; }
    if (k === "homePays" && Array.isArray(v)) { for (const f of v) addReader(f, w); continue; }
    walk(v, w, inReq);
  }
}
walk(C, "content", false);
// 引擎按名字读的标记（family.ts、legacy.ts 等）：在规则代码里出现就当有人读（编进去的内容 content.generated.ts 不算）
const srcDir = new URL("../server/src/", import.meta.url);
const code = readdirSync(srcDir).filter((f) => f.endsWith(".ts") && f !== "content.generated.ts").map((f) => readFileSync(new URL(f, srcDir), "utf8")).join("\n");

// 随机事件打下的标记 -> 打它的事件
const setBy = new Map();
for (const e of pool) for (const o of e.options) {
  const fl = [...(o.effects.flags || []), ...((o.effects.flagsIf || []).flatMap((x) => x.add))];
  for (const f of fl) { if (!setBy.has(f)) setBy.set(f, new Set()); setBy.get(f).add(e.id); }
  for (const r of Object.values(e.resonance || {})) for (const f of r.flags || []) { if (!setBy.has(f)) setBy.set(f, new Set()); setBy.get(f).add(e.id); }
  for (const f of (e.dissonance && e.dissonance.flags) || []) { if (!setBy.has(f)) setBy.set(f, new Set()); setBy.get(f).add(e.id); }
}
// 一件事是「回收」：它要的标记里有一个是别的随机事件打的
const callbackOf = new Map();
for (const e of pool) {
  const need = [...(e.requires.flags || []), ...((e.requires.either && e.requires.either.flags) || [])];
  const from = need.filter((f) => setBy.has(f) && [...setBy.get(f)].some((id) => id !== e.id));
  if (from.length) callbackOf.set(e.id, from);
}
const dangling = [];
for (const [f, ids] of setBy) {
  const rd = readers.get(f);
  const usedElsewhere = rd && [...rd].some((w) => !ids.has(w));
  if (!usedElsewhere && !new RegExp(`["']${f}["']`).test(code)) dangling.push([f, [...ids]]);
}

// 没得选：选项之间的效果一模一样（只差文字），或者每个选项都只动心情、精力
const sig = (o) => JSON.stringify([o.effects.self, o.effects.other, o.effects.bond, [...(o.effects.flags || [])].sort(), o.effects.money || 0, o.cost || 0, o.effects.goto || "", o.effects.drop || [], o.requires || {}]);
const flat = [];
const thin = [];
for (const e of pool) {
  const sigs = new Set(e.options.map(sig));
  if (sigs.size === 1) flat.push(e.id);
  const real = e.options.some((o) => Object.keys(o.effects.self).some((k) => !["mood", "energy", "hunger"].includes(k)) || (o.effects.flags || []).length || Object.keys(o.effects.bond).length || o.effects.money || o.cost || o.effects.goto || Object.keys(o.effects.other).length);
  const res = e.kind === "mirror" && Object.keys(e.resonance || {}).length;
  if (!real && !res) thin.push(e.id);
}
// 近似重复：同名，或者正文的二字组重合一半以上
const bigrams = (t) => { const s = new Set(); const x = String(t).replace(/[，。、！？「」：；…\s]/g, ""); for (let i = 0; i < x.length - 1; i++) s.add(x.slice(i, i + 2)); return s; };
const jac = (a, b) => { let n = 0; for (const x of a) if (b.has(x)) n++; return n / Math.max(1, a.size + b.size - n); };
const near = [];
for (let i = 0; i < pool.length; i++) for (let j = i + 1; j < pool.length; j++) {
  const a = pool[i], b = pool[j];
  if (a.stage !== b.stage) continue;
  const sim = jac(bigrams(a.text), bigrams(b.text));
  if (a.title === b.title || sim >= 0.35) near.push([a.id, b.id, a.title === b.title ? "同名" : f1(sim * 100) + "%"]);
}

out.static = {
  pool: pool.length, byStage: Object.fromEntries(STAGES.map((st) => [st, { solo: pool.filter((e) => e.stage === st && e.kind === "solo").length, mirror: pool.filter((e) => e.stage === st && e.kind === "mirror").length }])),
  callbacks: callbackOf.size, dangling: dangling.length, flat: flat.length, thin: thin.length, near: near.length,
};
console.log(`\n══ 随机事件池：${pool.length} 件（主线 ${C.story.events.length} 件、关口 ${C.events.length - pool.length} 件另算） ══`);
console.log("  " + STAGES.map((st) => `${STAGE_CN[st]} solo ${out.static.byStage[st].solo} / mirror ${out.static.byStage[st].mirror}`).join("｜"));
console.log(`  回收早先随机事的事 ${callbackOf.size} 件｜埋了没人收的标记 ${dangling.length} 个｜选项效果一模一样 ${flat.length} 件｜选了也没后果 ${thin.length} 件｜近似重复 ${near.length} 对`);
if (args.includes("--detail") || STATIC_ONLY) {
  console.log("  埋了没人收：" + dangling.map(([f, ids]) => `${f}(${ids.join("/")})`).join(" "));
  console.log("  选项一模一样：" + flat.join(" "));
  console.log("  没后果：" + thin.join(" "));
  console.log("  近似重复：" + near.map((x) => x.join("~")).join("  "));
}
if (STATIC_ONLY) process.exit(0);

// ---------- 跑人生 ----------
async function runBalance() {
  const dir = mkdtempSync(join(tmpdir(), "variety-"));
  const per = Math.ceil(LIVES / JOBS);
  const jobs = [];
  for (let k = 0; k < JOBS; k++) {
    const n = Math.min(per, LIVES - k * per);
    if (n <= 0) break;
    const file = join(dir, `raw${k}.json`);
    const bargs = [new URL("./balance.mjs", import.meta.url).pathname, "--lives", String(n), "--from", String(k * per), "--raw", file, "--quiet"];
    if (BUILD) bargs.push("--build", BUILD);
    jobs.push(new Promise((res, rej) => {
      const p = spawn(process.execPath, bargs, { stdio: ["ignore", "ignore", "inherit"] });
      p.on("exit", (c) => (c === 0 ? res(file) : rej(new Error("balance 退出码 " + c))));
    }));
  }
  const files = await Promise.all(jobs);
  const all = { pairs: [], people: [] };
  for (const f of files) { const j = JSON.parse(readFileSync(f, "utf8")); all.pairs.push(...j.pairs); all.people.push(...j.people); }
  return all;
}
const t0 = Date.now();
const raw = RAW ? JSON.parse(readFileSync(RAW, "utf8")) : await runBalance();
out.lives = raw.pairs.length;
const stageAt = (age) => (age < 12 ? "childhood" : age < 18 ? "teen" : age < 30 ? "young" : age < 60 ? "middle" : "old");
// 一个人一行：碰上的随机事（只算池子里的）
const persons = [];
raw.pairs.forEach((pr, i) => {
  for (const r of ["qing", "mei"]) {
    const pp = raw.people.find((x) => x.seed === pr.seed && x.role === r);
    const list = (pr.seenBy?.[r] || []).filter(([id]) => poolOf.has(id));
    persons.push({ i, role: r, wealth: pp.wealth, family: pp.family, flags: new Set(pp.flags || []), ev: list.map(([id]) => id), at: list.map(([, a]) => a) });
  }
});
const N = persons.length;
console.log(`\n══ ${out.lives} 条人生、${N} 个人（用时 ${((Date.now() - t0) / 1000).toFixed(0)} 秒） ══`);

// 一世几件
const perStage = Object.fromEntries(STAGES.map((st) => [st, mean(persons.map((p) => p.ev.filter((id) => poolOf.get(id).stage === st).length))]));
out.perLife = mean(persons.map((p) => p.ev.length));
out.perStage = perStage;
console.log(`  一世几件随机事：${f1(out.perLife)}（${STAGES.map((st) => `${STAGE_CN[st]} ${f1(perStage[st])}`).join("、")}）`);

// 出现率
const hits = new Map();
for (const p of persons) for (const id of new Set(p.ev)) hits.set(id, (hits.get(id) || 0) + 1);
const rate = (id) => (hits.get(id) || 0) / N;
const dead = pool.filter((e) => !hits.get(e.id));
const staples = pool.filter((e) => rate(e.id) >= 0.5).sort((a, b) => rate(b.id) - rate(a.id));
const common = pool.filter((e) => rate(e.id) >= 0.3);
out.dead = dead.length; out.staples = staples.length; out.common30 = common.length;
console.log(`  池子里出来过的：${pool.length - dead.length} / ${pool.length}（${pct(pool.length - dead.length, pool.length)}%）｜没人碰上 ${dead.length} 件｜常客（一半以上的人都碰上）${staples.length} 件｜三成以上 ${common.length} 件`);
for (const st of STAGES) {
  const ps = pool.filter((e) => e.stage === st);
  const d = ps.filter((e) => !hits.get(e.id)).length;
  console.log(`    ${STAGE_CN[st]}：${ps.length} 件，没人碰上 ${d}，常客 ${ps.filter((e) => rate(e.id) >= 0.5).length}，前五 ${ps.sort((a, b) => rate(b.id) - rate(a.id)).slice(0, 5).map((e) => `${e.id} ${Math.round(rate(e.id) * 100)}%`).join("、")}`);
}
if (args.includes("--detail")) console.log("  没人碰上：" + dead.map((e) => e.id).join(" "));

// 再来一世重复：同一个位置的人，接着的两条人生
const overlap = (a, b) => { const A = new Set(a); const B = [...new Set(b)]; return B.length ? B.filter((x) => A.has(x)).length / B.length : 0; };
const rep = { all: [], same: [], cross: [] };
const repStage = Object.fromEntries(STAGES.map((st) => [st, []]));
for (const p of persons) {
  const q = persons.find((x) => x.i === p.i + 1 && x.role === p.role);
  if (!q) continue;
  const o = overlap(p.ev, q.ev);
  rep.all.push(o);
  (p.wealth === q.wealth ? rep.same : rep.cross).push(o);
  for (const st of STAGES) {
    const a = p.ev.filter((id) => poolOf.get(id).stage === st), b = q.ev.filter((id) => poolOf.get(id).stage === st);
    if (b.length) repStage[st].push(overlap(a, b));
  }
}
out.repeat = { all: mean(rep.all), sameWealth: mean(rep.same), crossWealth: mean(rep.cross), byStage: Object.fromEntries(STAGES.map((st) => [st, mean(repStage[st])])) };
console.log(`  再来一世重复：${pct(out.repeat.all, 1)}%（同一档人家 ${pct(out.repeat.sameWealth, 1)}%、换了一档 ${pct(out.repeat.crossWealth, 1)}%）｜${STAGES.map((st) => `${STAGE_CN[st]} ${pct(out.repeat.byStage[st], 1)}%`).join("、")}`);

// 家境专属
const byW = [0, 1, 2].map((w) => persons.filter((p) => p.wealth === w).length);
const tierOf = new Map();
for (const e of pool) {
  const n = [0, 0, 0];
  for (const p of persons) if (p.ev.includes(e.id)) n[p.wealth]++;
  const norm = n.map((x, w) => (byW[w] ? x / byW[w] : 0));
  const tot = norm.reduce((a, b) => a + b, 0);
  if (!tot) continue;
  const w = norm.indexOf(Math.max(...norm));
  if (norm[w] / tot >= 0.8 && n.reduce((a, b) => a + b, 0) >= 3) tierOf.set(e.id, w);
}
out.tier = {};
const tierLine = [];
for (const w of [0, 1, 2]) {
  const ps = persons.filter((p) => p.wealth === w);
  const share = mean(ps.map((p) => (p.ev.length ? p.ev.filter((id) => tierOf.get(id) === w).length / p.ev.length : 0)));
  const cnt = mean(ps.map((p) => p.ev.filter((id) => tierOf.get(id) === w).length));
  out.tier[w] = { people: ps.length, share, count: cnt, events: [...tierOf].filter(([, x]) => x === w).length };
  tierLine.push(`${WEALTH_CN[w]} ${pct(share, 1)}%（一世 ${f1(cnt)} 件，池里 ${out.tier[w].events} 件）`);
}
console.log(`  家境专属：${tierLine.join("｜")}`);

// 伏笔回收
const cb = persons.map((p) => p.ev.filter((id) => callbackOf.has(id)).length);
out.callbacksPerLife = mean(cb);
out.callbackAny = pct(cb.filter((x) => x > 0).length, N);
console.log(`  伏笔回收：一世 ${f1(out.callbacksPerLife)} 件，${out.callbackAny}% 的人至少碰上一件`);
console.log(`  常客：${staples.slice(0, LIST).map((e) => `${e.id} ${Math.round(rate(e.id) * 100)}%`).join("、")}`);
out.rates = Object.fromEntries(pool.map((e) => [e.id, Math.round(rate(e.id) * 1000) / 1000]));
// 要标记的事：一辈子攒齐了那几个标记的人里，有几成真碰上了（伏笔埋下以后收不收得回来）
out.given = {};
for (const e of pool) {
  const need = e.requires.flags || [];
  if (!need.length) continue;
  const had = persons.filter((p) => p.ev.includes(e.id) || need.every((f) => p.flags.has(f)));
  if (had.length) out.given[e.id] = { had: had.length, saw: had.filter((p) => p.ev.includes(e.id)).length };
}
if (JSON_OUT) { writeFileSync(JSON_OUT, JSON.stringify(out, null, 1)); console.log(`\n写到了 ${JSON_OUT}`); }
