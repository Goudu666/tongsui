// 停下来练一样爱好，隔多久有一点动静、同一句话说几遍（docs/PURSUITS.md「节奏怎么量」）。
//   node tools/freebeat.mjs [现实里几分钟=45] [--age=25] [--id=guitar] [--idle]
// 平常快慢，十世取中位。--idle 是点了一下再也不碰的人；不写就是开了新做法就换上、有人来问就答的人。
import { G, C, NAMES } from "../server/test/harness.mjs";

const opt = Object.fromEntries(process.argv.slice(2).filter((a) => a.startsWith("--")).map((a) => a.slice(2).split("=")));
const MINUTES = Number(process.argv.slice(2).find((a) => !a.startsWith("--")) ?? 45), AGE = Number(opt.age ?? 25), IDLE = "idle" in opt;
const TICK = 0.1, SPD = G("FREE_SPEED"), SEEDS = [11, 12, 13, 14, 15, 16, 17, 18, 19, 20];
const mid = (a) => a.length ? [...a].sort((x, y) => x - y)[a.length >> 1] : 0;
let turn = 0;
while (G("lifeTimeAt")(turn).age < AGE) turn++;

function play(k, seed) {
  const s = G("lifeCreate")(seed, C, undefined, "c92");
  for (const r of ["qing", "mei"]) G("lifeConfirm")(s, C, r, NAMES);
  s.turn = turn;
  G("worldStartDay")(s, C);
  s.world.fate = { mirror: null, qing: null, mei: null };
  s.persons.qing.money = 60;
  // 工作：先真去报到，够不着的门槛给上（一行只收干这行的人，career.ts）
  const job = C.work.careers.find((x) => x.id === k.id);
  if (job) { s.persons.qing.flags = s.persons.qing.flags.filter((x) => !G("JOB_DROPS").includes(x)).concat(job.need.any.slice(0, 1)); G("careerHire")(s, C, "qing", k.id); }
  if (G("freeDo")(s, C, "qing", k.id, k.ways.find((w) => w.lv === 0).id)) return null;
  const beats = [], says = {}, lvAt = {};
  let lastK = 0, visit = 0, knock = "", wall = 0, stops = 0, low = 0;
  for (let t = 0; t < MINUTES * 60; t += TICK) {
    G("freeTick")(s, C, TICK * SPD, TICK, SPD);
    const f = s.free, d = f.who.qing, e = s.persons.qing.pursuits?.[k.id];
    if (s.persons.qing.needs.mood < 20) low += TICK;
    const beat = (what) => beats.push([t, what]);
    if (!d) { // 做到头停了手：真人会再点一下
      stops++;
      const ways = k.ways.filter((w) => w.who !== "duo" && w.lv <= (e?.lv ?? 0)).reverse();
      if (!ways.some((w) => !G("freeDo")(s, C, "qing", k.id, w.id))) break;
      continue;
    }
    if (d.k !== lastK) {
      lastK = d.k;
      const l = d.last;
      if (!l) continue; // 停过手再点，轮数从头数
      if (l.say) says[l.say] = (says[l.say] ?? 0) + 1;
      if (l.lv) { beat("升级"); lvAt[l.lv] = t; }
      if (l.made) beat("做成");
      if (l.step) beat("进展");
      if (!IDLE && l.open?.length) for (const w of k.ways.filter((x) => x.lv === l.lv && x.who !== "duo")) if (!G("freeDo")(s, C, "qing", k.id, w.id)) break;
    }
    if (f.visit && f.visit.n !== visit) { visit = f.visit.n; beat("岔子"); }
    if (f.knock && f.knock.id !== knock) { knock = f.knock.id; beat("来问"); if (!IDLE) G("freeAskPick")(s, C, "qing", 0); }
    if (e?.wall && e.wall.lv !== wall) { wall = e.wall.lv; beat("卡住"); }
  }
  const gaps = beats.map((b, i) => b[0] - (i ? beats[i - 1][0] : 0));
  const said = Object.values(says).sort((a, b) => b - a), n = said.reduce((a, b) => a + b, 0);
  return { gap: mid(gaps), worst: Math.max(...gaps), per10: beats.length / MINUTES * 10, lv: s.persons.qing.pursuits?.[k.id]?.lv ?? 0, l1: lvAt[1] ?? 0, rounds: lastK, kinds: Object.keys(says).length, top: said[0] ?? 0, n, stops, low: low / MINUTES / 0.6, made: beats.filter((b) => b[1] === "做成").length, lvAt };
}
console.log(`${AGE} 岁起，平常快慢 ${MINUTES} 分钟，${IDLE ? "点了就不管" : "开了新的就换"}`);
console.log("爱好     头一级(秒) 末了几级 动静/十分钟 隔多久(秒) 最长空档(秒) 做成几件 说过几句/几样 最多重复 停手 心情见底(%)");
for (const k of C.pursuits.list) {
  if (opt.id && opt.id !== k.id) continue;
  const all = SEEDS.map((x) => play(k, x)).filter(Boolean);
  if (!all.length) { console.log(k.name, "这个岁数做不了"); continue; }
  const m = (f) => mid(all.map(f));
  console.log([k.name.padEnd(5, "　"), Math.round(m((x) => x.l1)), m((x) => x.lv), m((x) => x.per10).toFixed(1), Math.round(m((x) => x.gap)), Math.round(m((x) => x.worst)), m((x) => x.made), `${m((x) => x.n)}/${m((x) => x.kinds)}`, m((x) => x.top), m((x) => x.stops), Math.round(m((x) => x.low))].join("\t"));
}
