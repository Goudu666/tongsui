// 攒家的节奏：停下来的日子里一边练一样爱好一边攒，隔多久往屋里搬一样、几时换得起房子（docs/HOME.md 第七节）。
//   node tools/nestbeat.mjs [现实里几分钟=60] [--age=30] [--id=guitar] [--money=10] [--home=yard|building|…]
// 平常快慢，五世取中位。攒法：没在攒的时候挑一样三倍兜里的钱以内最对路的，够着房子了攒房子；一年一年往前过，每年停下来八分之一的时间。
import { G, C, NAMES } from "../server/test/harness.mjs";

const opt = Object.fromEntries(process.argv.slice(2).filter((a) => a.startsWith("--")).map((a) => a.slice(2).split("=")));
const MINUTES = Number(process.argv.slice(2).find((a) => !a.startsWith("--")) ?? 60), AGE = Number(opt.age ?? 30), MONEY = Number(opt.money ?? 10), HOME = opt.home ?? "building";
const TICK = 0.1, SPD = G("FREE_SPEED"), SEEDS = [11, 12, 13, 14, 15];
const mid = (a) => a.length ? [...a].sort((x, y) => x - y)[a.length >> 1] : NaN;
let turn = 0;
while (G("lifeTimeAt")(turn).age < AGE) turn++;

function play(k, seed) {
  const s = G("lifeCreate")(seed, C, undefined, "c92"), hear = (b) => G("partHear")(s, C, "qing", { part: "home", ...b });
  for (const r of ["qing", "mei"]) G("lifeConfirm")(s, C, r, NAMES);
  s.turn = turn;
  s.abode = { qing: HOME, mei: HOME };
  G("worldStartDay")(s, C);
  s.world.fate = { mirror: null, qing: null, mei: null };
  const p = s.persons.qing;
  p.money = MONEY;
  if (G("freeDo")(s, C, "qing", k.id, k.ways.find((w) => w.lv === 0).id)) return null;
  const got = [], price = (d) => G("nestPrice")(s, C, "qing", d);
  let lastK = 0, earned = 0, m = p.money, knock = "";
  const settle = () => { // 该攒什么了
    if (s.nest?.qing.want) return;
    const can = C.nest.items.filter((d) => !G("nestCant")(s, C, "qing", d.id));
    const house = can.filter((d) => d.house).sort((a, b) => price(a) - price(b))[0];
    const small = can.filter((d) => !d.house && d.price <= Math.max(6, got.length * 3)).sort((a, b) => G("nestTaste")(s, C, "qing", b) - G("nestTaste")(s, C, "qing", a))[0];
    const d = house && got.length >= 8 ? house : small ?? house ?? can[0];
    if (d) hear({ want: d.id });
  };
  settle();
  for (let t = 0; t < MINUTES * 60; t += TICK) {
    G("freeTick")(s, C, TICK * SPD, TICK, SPD);
    const f = s.free;
    if (!f) break;
    const d = f.who.qing, lv = p.pursuits?.[k.id]?.lv ?? 0;
    if (p.money > m) earned += p.money - m;
    m = p.money;
    const own = [...(s.nest?.qing.got.map((g) => g.id) ?? []), s.nest?.qing.house].filter(Boolean);
    for (const id of own) if (!got.some((g) => g.id === id)) got.push({ id, t: t / 60 });
    settle();
    m = p.money;
    if (!d || d.k !== lastK) {
      lastK = d?.k ?? 0;
      if (!d || d.last?.open?.length) { // 能挣钱的先做
        const ways = k.ways.filter((w) => w.who !== "duo" && w.lv <= lv).sort((a, b) => (b.money ?? 0) - (a.money ?? 0) || b.lv - a.lv);
        ways.some((w) => !G("freeDo")(s, C, "qing", k.id, w.id));
      }
    }
    if (f.knock && f.knock.id !== knock) { knock = f.knock.id; G("freeAskPick")(s, C, "qing", 0); }
  }
  return { got, earned, left: p.money, rank: s.nest?.qing.rank ?? 0, lv: p.pursuits?.[k.id]?.lv ?? 0 };
}
console.log(`${AGE} 岁，住 ${HOME}，兜里 ${MONEY}，平常快慢 ${MINUTES} 分钟`);
console.log("爱好     挣了 搬进几样 头一样(分) 隔多久(分) 屋里几等 房子(分)");
for (const k of C.pursuits.list) {
  if (opt.id && opt.id !== k.id) continue;
  const all = SEEDS.map((x) => play(k, x)).filter(Boolean), mm = (f) => mid(all.map(f).filter((x) => !Number.isNaN(x)));
  if (!all.length) { console.log(k.name, "这个岁数做不了"); continue; }
  const gaps = all.flatMap((r) => r.got.map((g, i) => g.t - (i ? r.got[i - 1].t : 0)));
  console.log([k.name.padEnd(5, "　"), Math.round(mm((r) => r.earned)), mm((r) => r.got.length), mm((r) => r.got[0]?.t ?? NaN).toFixed(1), mid(gaps).toFixed(1), mm((r) => r.rank), all.map((r) => r.got.filter((g) => g.id.startsWith("house")).map((g) => g.id.slice(5) + "@" + Math.round(g.t)).join("+") || "-").slice(0, 2).join(" ")].join("\t"));
}
