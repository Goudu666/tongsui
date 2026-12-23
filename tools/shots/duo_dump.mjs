// 双人戏的一场从头走到尾，把发给一个人的消息连同时刻存下来，给 tools/shots/duo.gd 照着放。
//   node tools/shots/duo_dump.mjs <场：note / hands / bike> <输出.json> [--seed=3] [--catch]
// 真人那一边（青）由这个脚本动手，对门是电脑（服务器替着动），走的是真的规则（server/build）。
import { readFileSync, writeFileSync } from "node:fs";
import { loadEngine } from "../engine.mjs";

const [scene, out] = process.argv.slice(2);
const seed = Number((process.argv.find((a) => a.startsWith("--seed=")) || "--seed=3").slice(7));
const G = loadEngine(readFileSync(new URL("../../server/build/index.js", import.meta.url), "utf8"));
const C = G("CONTENT"), NAMES = { qing: "小满", mei: "阿蘅" }, me = "qing", pal = "mei";
const s = G("lifeCreate")(seed, C);
for (const r of ["qing", "mei"]) G("lifeConfirm")(s, C, r, NAMES);
const ev = C.events.find((e) => e.duo && e.duo.scene === scene) || C.story.events.find((e) => e.duo && e.duo.scene === scene);
s.turn = 20 + (process.argv.includes("--other") ? 1 : 0); // --other：换另一个人拿头一样家什
const pe = (s.world.event = { eventId: ev.id, kind: "mirror", roles: ["qing", "mei"], choices: {}, shadow: [] });
const log = [];
let t = 0;
const take = (msgs) => { for (const m of msgs) if (m.to.includes(me)) log.push({ t: +t.toFixed(2), d: JSON.parse(JSON.stringify(m.body)) }); };
const say = (body) => { log.push({ t: +t.toFixed(2), me: body }); take(G("duoInput")(s, C, me, body).msgs); };
const start = JSON.parse(JSON.stringify(G("duoView")(s, C, pe)));
G("duoHandOver")(pe, pal, false);
say({ hi: true });

/** 青这一边怎么动：一场一个 */
const HANDS = {
  note() {
    let plan = null, wait = 1.6, guessed = 0;
    return () => {
      const n = pe.duo.note, mine = (n.turn === 0 ? pe.duo.lead : pe.duo.lead === "qing" ? "mei" : "qing") === me;
      if ((wait -= 0.1) > 0) return;
      if (n.phase === "pick" && mine) { say({ pick: n.picks.findIndex((x) => x[0] !== "@") }); wait = 1.2; plan = null; return; }
      if (n.phase !== "draw") return;
      if (mine) {
        if (n.look > 0 && !process.argv.includes("--catch")) return;
        plan = plan || C.duo.note.words.find((w) => w.id === (n.word[0] === "@" ? "@" : n.word)).ink.map((x) => x.slice(1));
        if (!plan.length) return;
        const st = plan[0], cut = st.slice(0, 16);
        say({ ink: cut, n: st.fresh === undefined && !plan.on ? 1 : 0 });
        plan.on = true;
        plan[0] = st.slice(16);
        if (!plan[0]) { plan.shift(); plan.on = false; say({ up: 1 }); wait = 0.4; }
      } else if (n.points > 40) {
        const right = n.tiles.indexOf(n.word);
        say({ guess: guessed++ ? right : (right + 3) % 8 });
        wait = 3;
      }
    };
  },
  /** 青：趁黑往前伸，亮了收；牵上以后一直按着，--drop 是走几步就松 */
  hands() {
    let p = 0, wait = 1.5, down = false;
    return () => {
      const h = pe.duo.hands;
      if (h.phase === "hold") {
        if (h.held > 3 && h.squeeze.qing < 1 || h.held > 7 && h.squeeze.qing < 2) say({ down: true, squeeze: 1 }); if (process.argv.includes("--drop") && h.held > 5 && down) { down = false; say({ down: false }); } return; }
      if (pe.duo.clock < h.stun[me]) { p = h.at[me] * 100; wait = 0.5; return; }
      if ((wait -= 0.1) > 0) return;
      if (h.lit) { if (!process.argv.includes("--shy") && down) { down = false; p = 0; say({ down: false }); } return; }
      if (h.at.qing + h.at.mei >= 1.9) return;
      p = Math.min(120, p + 5);
      down = true;
      say({ p: Math.round(p) });
    };
  },
  /** 青：蹬车的左右换着踩、下坡一直喊；坐后座的往回正。--slow 踩得慢，--brake 捏着闸 */
  bike() {
    let foot = 0, wait = 0.5, shout = false, braking = false;
    return () => {
      const b = pe.duo.bike, rider = (b.phase === "up" ? pe.duo.lead : pe.duo.lead === "qing" ? "mei" : "qing") === me;
      if (b.phase === "swap" || pe.duo.clock < b.rest) return;
      if (b.phase === "down" && !shout && b.pos > 4) { shout = true; say({ yell: true }); }
      if (b.phase === "down" && rider && process.argv.includes("--brake") && !braking) { braking = true; say({ brake: true }); }
      if ((wait -= 0.1) > 0) return;
      if (rider && b.phase === "up") { say({ foot }); foot = 1 - foot; wait = process.argv.includes("--slow") ? 0.6 : 0.3; }
      if (!rider) { say({ lean: Math.round(Math.max(-1, Math.min(1, -b.tilt * 1.6)) * 100) }); wait = 0.2; }
    };
  },
};
const act = HANDS[scene]();
let entry = null;
while (s.world.event && !pe.duo.over && t < 240) {
  t += 0.1;
  act();
  if (!s.world.event) break;
  const r = G("worldAdvance")(s, C, 0.1, { qing: true, mei: true }, me);
  take(r.duo || []);
  entry = r.entries[0] || entry;
}
writeFileSync(out, JSON.stringify({ event: ev.id, duo: start, log, entry, secs: +t.toFixed(1) }));
console.log(`${ev.id}：${t.toFixed(0)} 秒，${log.length} 条，怎么成的：${pe.duo.over}`);
