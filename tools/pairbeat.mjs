// 停下来过日子的两个人，TA 的事多久落到我这边一回（docs/PAIR.md「怎么量」）。
//   node tools/pairbeat.mjs [现实里几分钟=30] [--age=25] [--solo] [--a=guitar] [--b=read] [--folk] [--log]
// 平常快慢，十世取中位。不写 --solo 是两个真人（机器人演的：问什么都答，想一阵再答），--solo 是对门由电脑陪着。--folk 让街坊都说得上话，看问话里街坊、上班的占几回。--log 把头一世一句一句打出来。
import { G, C, NAMES } from "../server/test/harness.mjs";

const args = process.argv.slice(2), opt = Object.fromEntries(args.filter((a) => a.startsWith("--")).map((a) => a.slice(2).split("=")));
const MIN = Number(args.find((a) => !a.startsWith("--")) ?? 30), AGE = Number(opt.age ?? 25), SOLO = "solo" in opt, LOG = "log" in opt;
const TICK = 0.1, SPD = G("FREE_SPEED"), SEEDS = LOG ? [11] : [11, 12, 13, 14, 15, 16, 17, 18, 19, 20];
const mid = (a) => (a.length ? [...a].sort((x, y) => x - y)[a.length >> 1] : 0);
let turn = 0;
while (G("lifeTimeAt")(turn).age < AGE) turn++;

function play(seed) {
  const s = G("lifeCreate")(seed, C, undefined, "c92");
  for (const r of ["qing", "mei"]) G("lifeConfirm")(s, C, r, NAMES);
  s.turn = turn;
  G("worldStartDay")(s, C);
  s.world.fate = { mirror: null, qing: null, mei: null };
  for (const r of ["qing", "mei"]) s.persons[r].money = 60;
  if ("folk" in opt) { G("folkSync")(s, C); for (const id in s.folk.who) for (const r of ["qing", "mei"]) G("folkTie")(s.folk, r, id).c = 40; }
  let dice = seed * 7919;
  const rnd = () => ((dice = (Math.imul(dice, 1664525) + 1013904223) >>> 0) / 4294967296);
  const start = (r, id) => { const d = C.pursuits.list.find((k) => k.id === id); return G("freeDo")(s, C, r, id, d.ways.find((w) => w.lv === 0).id); };
  start("qing", opt.a ?? "guitar");
  if (SOLO) G("freePick")(s, C, "mei", null); else start("mei", opt.b ?? "read");
  const seen = { qing: 0, mei: 0 }, kinds = {}, got = { qing: 0, mei: 0 }, asked = {}, from = {}, said = [], asks = { qing: 0, mei: 0 }, wait = {}, last = {};
  let idle = 0, gap = 0, worst = 0;
  for (let t = 0; t < MIN * 60 && s.free; t += TICK) {
    G("freeTick")(s, C, TICK * SPD, TICK, SPD);
    if (SOLO && !s.free.who.mei) G("freePick")(s, C, "mei", null); // 跟 room_free.ts 一样：陪着的那个闲下来自己再挑一样
    gap += TICK;
    const P = s.pair;
    if (!P) continue;
    for (const n of P.news) {
      if (n.n <= seen.qing) continue;
      seen.qing = n.n;
      kinds[n.k] = (kinds[n.k] ?? 0) + 1;
      for (const r of ["qing", "mei"]) if (!n.to || n.to === r) got[r]++;
      if (!n.to || n.to === "qing") { worst = Math.max(worst, gap); gap = 0; }
      if (LOG) said.push(`${Math.floor(t / 60)}:${String(Math.floor(t % 60)).padStart(2, "0")} ${n.to === "qing" ? "→青" : n.to === "mei" ? "→梅" : "　　"} [${n.k}] ${n.t}`);
    }
    // 机器人答：公共层排给谁哪一件，就想几秒再答
    for (const r of SOLO ? ["qing"] : ["qing", "mei"]) {
      if (!s.free.who[r]) { if (!s.pair.owe) start(r, r === "qing" ? opt.a ?? "guitar" : opt.b ?? "read"); idle += TICK; continue; }
      if (rnd() < TICK / 240) { const w = G("pairWishes")(s, C, r); if (w.length) G("pairHear")(s, C, r, { want: w[Math.floor(rnd() * w.length)] }); } // 四分钟上下想起来点一样
      const k = s.free.knock && s.free.knock.role === r ? s.free.knock : null;
      if (!k) { delete wait[r]; continue; }
      if (last[r] !== k.id + k.n) { last[r] = k.id + k.n; wait[r] = 3 + rnd() * 9; asks[r]++; const p = k.from ? "let" : k.part ?? "ak"; from[p] = (from[p] ?? 0) + 1; asked[k.id.replace(/\d+$/, "")] = (asked[k.id.replace(/\d+$/, "")] ?? 0) + 1; if (LOG) said.push(`${Math.floor(t / 60)}:${String(Math.floor(t % 60)).padStart(2, "0")} 问${r === "qing" ? "青" : "梅"}  ${G("freeAskView")(s, C).text}  [${G("freeAskView")(s, C).options.join(" / ")}]`); }
      wait[r] -= TICK;
      if (wait[r] <= 0) { const v = G("freeAskView")(s, C); G("freeAskPick")(s, C, r, Math.floor(rnd() * v.options.length * 0.7)); }
    }
  }
  if (LOG) console.log(said.join("\n"));
  const P = s.pair;
  return { got: got.qing, asks: asks.qing, worst: Math.max(worst, gap), done: P.done.length, names: P.done.map((d) => d.title), serve: P.serve.qing + P.serve.mei, bets: P.win.qing + P.win.mei, gifts: P.kept.length, from, kinds, idle, close: s.bond.close, lv: Math.max(...Object.values(s.persons.qing.pursuits).map((e) => e.lv)) };
}
const all = SEEDS.map(play), m = (f) => mid(all.map(f)), hour = 60 / MIN;
console.log(`${AGE} 岁，${SOLO ? "对门由电脑陪着" : "两个真人（机器人演）"}，平常快慢 ${MIN} 分钟，${SEEDS.length} 世取中位，折成一个钟头：`);
console.log(`落到我这边的事 ${Math.round(m((x) => x.got) * hour)} 回，最长空了 ${Math.round(m((x) => x.worst))} 秒；问我 ${Math.round(m((x) => x.asks) * hour)} 回`);
console.log(`合着做成 ${(m((x) => x.done) * hour).toFixed(1)} 件，搭把手 ${Math.round(m((x) => x.serve) * hour)} 回，赌出输赢 ${(m((x) => x.bets) * hour).toFixed(1)} 回，拆了 ${(m((x) => x.gifts) * hour).toFixed(1)} 样；手空着 ${Math.round(m((x) => x.idle))} 秒；这一场练到 ${m((x) => x.lv)} 级`);
const FROM = { pair: "两个人", folk: "街坊", work: "上班", home: "家里", master: "徒弟", ak: "平常", let: "替 TA 拿主意" };
console.log("问话从哪儿来（两个人合着，平均）：" + Object.keys(FROM).map((k) => `${FROM[k]} ${(all.reduce((n, x) => n + (x.from[k] ?? 0), 0) / all.length * hour).toFixed(1)}`).join("，"));
console.log("名字：" + all.flatMap((x) => x.names).slice(0, 12).map((x) => `《${x}》`).join(""));
