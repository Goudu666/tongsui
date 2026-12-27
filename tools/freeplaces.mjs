#!/usr/bin/env node
/**
 * 停下来的日子里，人在哪儿：轮着来练一个钟头，换过几张图、在一处最长待多久。眼睛看腻也是腻。
 *
 *   npm run server:build
 *   node tools/freeplaces.mjs [分钟=60] [--age=25]
 */
import { C, G, NAMES } from "../server/test/harness.mjs";

const args = process.argv.slice(2), age = +(args.find((a) => a.startsWith("--age="))?.slice(6) ?? 25), mins = +(args.find((a) => /^\d/.test(a)) ?? 60);
const DT = 0.2, SPD = 3;
for (const k of C.pursuits.list) {
  if (age < k.ages[0]) continue;
  const s = G("lifeCreate")(11, C);
  for (const r of ["qing", "mei"]) G("lifeConfirm")(s, C, r, NAMES);
  while (G("lifeTimeAt")(s.turn).age < age) s.turn++;
  G("worldStartDay")(s, C);
  for (const r of ["qing", "mei"]) s.persons[r].money = 300;
  const start = () => { const w = G("mixNext")(s, C, "qing", k, []); if (!w || G("freeDo")(s, C, "qing", k.id, w.id)) return false; s.free.who.qing.mix = [w.id]; return true; };
  if (!start()) continue;
  const at = {}; let now = "", since = 0, long = 0, moves = 0;
  for (let t = 0; t < mins * 60; t += DT) {
    if (!s.free.who.qing && !start()) break;
    G("freeTick")(s, C, DT * SPD, DT, SPD);
    if (s.free.knock?.role === "qing") G("freeAskPick")(s, C, "qing", 0);
    if (s.persons.qing.pursuits?.[k.id]?.wall) G("wallChoose")(s, C, "qing", "grind");
    if (s.free.night > 0) { since = t; continue; }
    const sc = G("worldSceneAt")(C, s.world.actors.qing.y)?.id ?? "?";
    at[sc] = (at[sc] ?? 0) + DT;
    if (sc !== now) { if (now) moves++; now = sc; since = t; }
    long = Math.max(long, t - since);
  }
  const top = Object.entries(at).sort((a, b) => b[1] - a[1]);
  console.log(`${k.name.padEnd(5, "　")} ${top.length} 张图，换了 ${moves} 回，一处最长 ${Math.round(long / 60)} 分钟   ${top.slice(0, 6).map(([n, x]) => `${n} ${Math.round(x / 60)}`).join("  ")}`);
}
