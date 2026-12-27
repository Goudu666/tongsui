// 一辈子攒下多少：从投胎走到结局，每年停下来过几分钟（一半上班一半爱好），挣了钱往屋里添（docs/HOME.md 第七节）。
//   node tools/nestlife.mjs [每年停几分钟=5] [--tier=0] [--id=guitar] [--job=haul] [--seeds=3] [--off]
// 量五等人家各自：各个岁数添了几样、住哪儿、兜里多少、一样东西都没添的最长几年、走的时候剩多少。--off 什么都不买，看钱本来该剩多少。
// 机器人，不是真人；攒法和 nestbeat 一样：先小后大，八样以后攒房子，手头松就顺手添一样。
import { G, C, NAMES } from "../server/test/harness.mjs";

const opt = Object.fromEntries(process.argv.slice(2).filter((a) => a.startsWith("--")).map((a) => a.slice(2).split("=")));
const MIN = Number(process.argv.slice(2).find((a) => !a.startsWith("--")) ?? 5), HOBBY = opt.id ?? "guitar", JOB = opt.job ?? "haul", SEEDS = Number(opt.seeds ?? 3), OFF = "off" in opt;
const MARKS = [16, 25, 35, 45, 55, 65, 75], SPD = 3;
const mid = (a) => a.length ? [...a].sort((x, y) => x - y)[a.length >> 1] : NaN;
const age = (s) => G("lifeTimeAt")(s.turn).age, tierOf = (s) => +s.persons.qing.flags.find((f) => /^tier\d$/.test(f)).slice(4);

/** 买过几样，换下来的也算；搬家也算一样 */
const bought = (s) => C.nest.items.filter((d) => s.persons.qing.flags.includes("nb_" + d.id)).length;

function free(s, o) {
  const p = s.persons.qing, hear = (b) => G("partHear")(s, C, "qing", { part: "home", ...b }), price = (d) => G("nestPrice")(s, C, "qing", d);
  const list = (id) => C.pursuits.list.find((k) => k.id === id);
  const start = (k) => k && k.ways.filter((w) => w.who !== "duo" && !w.near && !G("pursuitCant")(s, C, "qing", k, w)).sort((a, b) => (b.money ?? 0) - (a.money ?? 0) || b.lv - a.lv).some((w) => !G("freeDo")(s, C, "qing", k.id, w.id));
  if (age(s) >= 20 && !o.job) o.job = !G("partFind")("work").hear(s, C, "qing", { hire: JOB });
  let slot = -1, knock = null;
  const from = bought(s);
  for (let t = 0; t < MIN * 60; t++) {
    const want = Math.floor(t / 150) % 2;
    if (want !== slot || !s.free?.who.qing) { slot = want; if (!start(list(want && o.job ? JOB : HOBBY)) && !start(list(HOBBY)) && !start(list("read"))) return; }
    if (!OFF && t % 10 === 0) {
      const own = s.nest?.qing, n = own?.got.length ?? 0;
      if (own?.old) hear({ old: "sell" });
      const can = C.nest.items.filter((d) => !G("nestCant")(s, C, "qing", d.id) && d.id !== own?.want), taste = (a, b) => G("nestTaste")(s, C, "qing", b) - G("nestTaste")(s, C, "qing", a);
      const house = can.filter((d) => d.house).sort((a, b) => price(a) - price(b))[0], things = can.filter((d) => !d.house).sort(taste);
      const now = things.find((d) => d.price <= p.money * (own?.want ? 0.3 : 1)); // 手头松就顺手添一样，正攒着的照攒
      if (now) hear({ buy: now.id });
      else if (!own?.want) { const d = house && n >= 8 ? house : things.filter((x) => x.price <= Math.max(6, n * 3))[0] ?? house ?? things[0]; if (d) hear({ want: d.id }); }
    }
    G("freeTick")(s, C, SPD, 1, SPD);
    const k = s.free?.knock;
    if (k && k !== knock && k.role === "qing") { knock = k; G("freeAskPick")(s, C, "qing", 0); }
  }
  if (s.free) G("freeEnd")(s, C);
  const now = bought(s);
  o.dry = now > from ? 0 : (o.dry ?? 0) + 1;
  o.max = Math.max(o.max ?? 0, o.dry);
}

function born(seed) {
  const s = G("lifeCreate")(seed, C, undefined, G("eraPickCohort")(C, seed), true);
  for (const r of ["qing", "mei"]) G("lifeConfirm")(s, C, r, NAMES);
  return s;
}

function life(s) {
  const o = { at: {} };
  let done = 7;
  for (let t = 0; s.phase !== "ended" && t < 400000; t++) {
    G("worldAdvance")(s, C, 0.1, { qing: false, mei: false });
    const pe = s.world?.event;
    if (pe) for (const r of pe.roles) if (!pe.choices[r]) G("worldChoose")(s, C, r, G("lifeShadowChoose")(s, C, r, pe.eventId), true);
    const p = s.persons.qing, a = age(s);
    if (s.phase === "life" && p.alive && a > done && !G("freeCant")(s, C, "qing")) { free(s, o); done = a; }
    for (const m of MARKS) if (a >= m && !o.at[m] && p.alive) o.at[m] = { n: s.nest?.qing.got.length ?? 0, money: p.money, home: G("nestAt")(s, C, "qing"), rank: s.nest?.qing.rank ?? 0 };
    if (p.alive) o.end = { age: a, n: s.nest?.qing.got.length ?? 0, money: p.money, home: G("nestAt")(s, C, "qing"), rank: s.nest?.qing.rank ?? 0, ta: s.nest?.mei.got.length ?? 0, saw: C.nest.items.filter((d) => p.flags.includes("nb_" + d.id)).length };
  }
  return o;
}

const by = {};
for (let seed = 1; seed < 400 && Object.values(by).reduce((n, a) => n + Math.min(SEEDS, a.length), 0) < SEEDS * (opt.tier === undefined ? 5 : 1); seed++) {
  const s = born(seed), t = tierOf(s);
  if ((opt.tier !== undefined && t !== +opt.tier) || (by[t]?.length ?? 0) >= SEEDS) continue;
  (by[t] ??= []).push(life(s));
}
console.log(`每年停 ${MIN} 分钟，${HOBBY} + ${JOB}${OFF ? "，什么都不买" : ""}。每格：添了几样 / 兜里 / 屋里几等 / 住处`);
for (const t of Object.keys(by).sort()) {
  const all = by[t], cell = (f) => { const a = all.map(f).filter(Boolean); return a.length ? `${mid(a.map((x) => x.n))} / ${Math.round(mid(a.map((x) => x.money)))} / ${mid(a.map((x) => x.rank))} / ${[...new Set(a.map((x) => x.home))].join("+")}` : "-"; };
  console.log(`${t} 等（${all.length} 世）`);
  for (const m of MARKS) console.log(`  ${m} 岁  ${cell((o) => o.at[m])}`);
  console.log(`  走的时候（${all.map((o) => o.end.age).join("、")}）  ${cell((o) => o.end)}  买过 ${mid(all.map((o) => o.end.saw))} 样，TA ${mid(all.map((o) => o.end.ta))} 样；最长 ${mid(all.map((o) => o.max))} 年一样没添`);
}
