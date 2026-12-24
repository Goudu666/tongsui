// 双人戏的一场从头走到尾，把发给一个人的消息连同时刻存下来，给 tools/shots/duo.gd 照着放。
//   node tools/shots/duo_dump.mjs <场：note / hands / bike / torch / rain / ward / stairs / alibi> <输出.json> [--seed=3] [--catch]
//   第二世那一场：--again=mei 是上一世 mei 拿的头一样家什（这一世换 qing 先来），--again=qing 反过来
//   串供有五场：--case=ball / class / moms / teacher / memory
// 真人那一边（青）由这个脚本动手，对门是电脑（服务器替着动），走的是真的规则（server/build）。
import { readFileSync, writeFileSync } from "node:fs";
import { loadEngine } from "../engine.mjs";

const [scene, out] = process.argv.slice(2);
const seed = Number((process.argv.find((a) => a.startsWith("--seed=")) || "--seed=3").slice(7));
const G = loadEngine(readFileSync(new URL("../../server/build/index.js", import.meta.url), "utf8"));
const C = G("CONTENT"), NAMES = { qing: "小满", mei: "阿蘅" }, me = "qing", pal = "mei";
const last = (process.argv.find((a) => a.startsWith("--again=")) || "").slice(8);
const s = G("lifeCreate")(seed, C, last ? secondLife() : undefined);
for (const r of ["qing", "mei"]) G("lifeConfirm")(s, C, r, NAMES);
const which = (process.argv.find((a) => a.startsWith("--case=")) || "--case=ball").slice(7);
const ev = C.events.find((e) => e.duo && e.duo.scene === scene && (scene !== "alibi" || e.id === "u_alibi_" + which)) || C.story.events.find((e) => e.duo && e.duo.scene === scene);
s.turn = 20 + (process.argv.includes("--other") ? 1 : 0); // --other：换另一个人拿头一样家什
if (scene === "stairs") { s.persons.qing.stats.body = process.argv.includes("--lean") ? 10 : 40; s.persons.mei.stats.body = 25; }
if (scene === "alibi" && which === "memory") pastLife();
if (last && scene === "stairs") s.persons.mei.stats.body = s.persons.qing.stats.body; // 差不多的才换着扶
const pe = (s.world.event = { eventId: ev.id, kind: "mirror", roles: ["qing", "mei"], choices: {}, shadow: [] });
const log = [];
let t = 0;
const take = (msgs) => { for (const m of msgs) if (m.to.includes(me)) log.push({ t: +t.toFixed(2), d: JSON.parse(JSON.stringify(m.body)) }); };
const say = (body) => { log.push({ t: +t.toFixed(2), me: body }); take(G("duoInput")(s, C, me, body).msgs); };
const start = JSON.parse(JSON.stringify(G("duoView")(s, C, pe)));
G("duoHandOver")(pe, pal, false);
say({ hi: true });

/** 上一世演过这一场：传纸条画的是对方，串供问过三道 */
function secondLife() {
  const ink = C.duo.note.words.find((w) => w.id === "@").ink.map((x) => (last === "qing" ? "q" : "m") + x.slice(1));
  const asks = scene === "alibi" ? C.duo.alibi.cases["u_alibi_" + (process.argv.find((a) => a.startsWith("--case=")) || "--case=ball").slice(7)].asks.slice(0, 3).map((a) => a.id) : undefined;
  const key = scene === "alibi" ? "u_alibi_" + (process.argv.find((a) => a.startsWith("--case=")) || "--case=ball").slice(7) : scene;
  return { ...JSON.parse(JSON.stringify(G("legacyNew")())), lives: 1, past: [{ life: 1, ending: "e_reunited", names: { qing: "小满", mei: "阿蘅" }, memories: [], duo: { [key]: { lead: last, out: "x", word: "@", ink, kept: last, asks } } }] };
}

/** 「问记性的表」问的是这一辈子演过的：先替他们过上几桩 */
function pastLife() {
  const done = (scene, id, keep) => ({ turn: 3, age: 7, label: "", kind: "mirror", text: "", events: { qing: id, mei: id }, choices: {}, resonance: true, duo: { scene, out: "x", keep } });
  s.log.push(done("alibi", "u_alibi_ball", { rows: [{ id: "kick", q: "", a: { qing: "我踢的", mei: "我踢的" }, same: false }] }), done("bike", "u_bike"), done("torch", "u_torch"), done("rain", "u_rain"));
}

/** 青这一边怎么动：一场一个 */
const HANDS = {
  note() {
    let plan = null, wait = 1.6, guessed = 0;
    return () => {
      const n = pe.duo.note, mine = (n.turn === 0 ? pe.duo.lead : pe.duo.lead === "qing" ? "mei" : "qing") === me;
      if ((wait -= 0.1) > 0) return;
      if (n.phase === "pick" && mine) { say({ pick: n.picks.findIndex((x) => (last ? x === n.old?.word : x[0] !== "@")) }); wait = 1.2; plan = null; return; }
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
      if (h.lit && last) { down = true; p = 60; say({ p }); return; } // 第二世：谁也别缩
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
  /** 青：打手电的一张一张照着念，中间往对门脸上晃一下；找座位的听够两个号就走，--blind 是不等光就走 */
  torch() {
    let wait = 1, k = 0, faced = false;
    const near = (t, i) => Math.hypot(t.beam[0] - (i % 4), t.beam[1] - Math.floor(i / 4)) < 0.75;
    return () => {
      const t = pe.duo.torch, holder = (t.turn === 0 ? pe.duo.lead : pe.duo.lead === "qing" ? "mei" : "qing") === me;
      if (t.phase !== "find" || t.to >= 0 || (wait -= 0.1) > 0) return;
      const want = t.want[holder ? pal : me];
      if (!holder) {
        if (process.argv.includes("--blind") ? k++ < 1 : false) { say({ go: (want + 5) % 12 }); wait = 1; } else if (t.said.length >= 2 && near(t, want)) { say({ go: want }); wait = 1; }
        return;
      }
      const list = last ? [t.guide ? want : t.cat] : [5, 2, want], to = list[Math.min(t.said.length, list.length - 1)];
      if (!faced && t.said.length === 1) { faced = true; say({ face: 1 }); wait = 1.2; return; }
      const dx = (to % 4) - t.beam[0], dy = Math.floor(to / 4) - t.beam[1], far = Math.hypot(dx, dy), go = Math.min(1, 0.25 / Math.max(far, 0.01));
      if (far > 0.05) say({ beam: [Math.round((t.beam[0] + dx * go) * 100), Math.round((t.beam[1] + dy * go) * 100)] });
      else if (!t.said.includes(to)) { say({ read: to }); wait = 0.8; }
    };
  },
  /** 青：举伞的往对门那边偏，车来了挡一下；看路的绕水坑。--run 走一截就不打了，--wade 不绕 */
  rain() {
    let n = 0;
    return () => {
      const r = pe.duo.rain, holder = (r.turn === 0 ? pe.duo.lead : pe.duo.lead === "qing" ? "mei" : "qing") === me;
      if (r.phase !== "walk") return;
      if (process.argv.includes("--run") && r.pos > 9 && !r.run[me]) say({ run: true });
      const next = r.way.find((w) => !w.done), near = next && next.x - r.pos < 1.8 ? next : null;
      if (n++ % 2) return;
      if (holder && r.leak === pal && pe.duo.clock - r.since > 4) { say({ turn: 1 }); return; }
      if (holder) { const want = near && near.car ? -80 : 60, now = r.tilt * 100; if (Math.abs(want - now) > 4) say({ tilt: Math.round(now + Math.max(-16, Math.min(16, want - now))) }); return; }
      if (near && near.at && !process.argv.includes("--wade") && near.at.includes(r.lane)) { const free = [0, 1, 2].filter((l) => !near.at.includes(l)).sort((a, b) => Math.abs(a - r.lane) - Math.abs(b - r.lane))[0]; if (pe.duo.clock - r.stepAt > 0.4) say({ step: free > r.lane ? 1 : -1 }); }
      const lean = Math.max(-1, Math.min(1, r.tilt + r.nudge + r.gust));
      if (lean < -0.45 && n % 120 === 1) say({ nudge: 1 });
    };
  },
  /** 青：按着守着，看对门困了递一杯水，睡着了给盖上；--doze 自己先睡，--both 都睡过去 */
  ward() {
    let on = null, wait = 2;
    const press = (v) => { if (on !== v) { on = v; say({ on: v }); } };
    return () => {
      const w = pe.duo.ward, mine = w[me], ta = w[pal];
      if (w.phase !== "night") return;
      if (process.argv.includes("--both") ? pe.duo.clock > 14 : process.argv.includes("--doze") && pe.duo.clock > 9 && pe.duo.clock < 30) { press(false); return; }
      if (mine.asleep) { if (pe.duo.clock - mine.since > 6) { on = null; press(true); } return; }
      press(true);
      if ((wait -= 0.1) <= 0 && (ta.asleep ? !ta.coat && pe.duo.clock - ta.since > 2 : ta.tired > 0.6)) { say({ give: 1 }); wait = 4; }
    };
  },
  /** 青：扶着的一级一级先下、等着、捶腿；靠着的跟、拍手亮灯、疼了坐下。--lean 青靠着，--fast 走快，--wall 不搭胳膊 */
  stairs() {
    const w = pe.duo.stairs, flag = (f) => process.argv.includes(f);
    let wait = 1.2, on = false;
    s.memories.push({ title: "湿了的半边", eventId: "u_rain", turn: 1, age: 42, vivid: 3 }, { title: "桌角的号", eventId: "u_torch", turn: 1, age: 16, vivid: 3 });
    return () => {
      if (w.phase !== "down" || (wait -= 0.1) > 0) return;
      const mine = w.arm === me, dark = pe.duo.clock > w.light;
      if (!on && !flag("--wall")) { on = true; say({ on: true }); wait = 0.3; return; }
      if (mine) {
        if (w.sit) { say({ tap: 1 }); wait = 0.7; return; }
        if (dark || w.n[me] - w.n[pal] >= (flag("--fast") ? 2 : 1)) return;
        say({ step: 1 }); wait = flag("--fast") ? 0.6 : 1; return;
      }
      if (dark) { say({ tap: 1 }); wait = 0.5; return; }
      if (last && !w.swapped && w.n[me] === 12 && w.n[pal] === 12) { if (!w.sit) { say({ rest: 1 }); wait = 4; } else { say({ swap: 1 }); on = false; wait = 1.5; } return; }
      if (w.sit) { if (w.knee < 0.1) { say({ step: 1 }); wait = 1; } return; }
      if (w.n[me] === w.n[pal] && w.knee > 0.4 && w.n[me] % 6 === 0 && w.n[me] % 18 && !(w.rests.at(-1)?.at === w.n[me])) { say({ rest: 1 }); wait = 2; return; }
      if (w.n[pal] > w.n[me]) { say({ step: 1 }); wait = 0.9; }
    };
  },
};
HANDS.alibi = () => {
  /** 青：说好自己听见的那道，没听见的咳给对门听，第三道跟着它；--mute 一声不咳；--sick 咳个没完 */
  const w = pe.duo.alibi, flag = (f) => process.argv.includes(f);
  let wait = 3.4, told = false, left = -1, n = -1;
  return () => {
    if ((wait -= 0.1) > 0) return;
    if (w.phase === "huddle") {
      if (!told) { told = true; say({ tell: 1 }); wait = 2; } else if (w.go.qing === undefined) say({ go: 1 });
      return;
    }
    if (w.phase === "match") { if (w.flip.qing <= w.n) { say({ flip: 1 }); wait = 0.8; } return; }
    if (w.phase !== "ask" || w.ans.qing.length > w.n) return;
    if (n !== w.n) { n = w.n; left = w.heard.qing === n || flag("--mute") ? 0 : flag("--sick") ? 5 : 2; wait = 1.6; return; }
    if (left > 0) { left--; say({ cough: 1 }); wait = left ? 0.45 : 1.2; if (flag("--sick") && !left && w.cough.qing.used < 3) { left = 2; wait = 2.2; } return; }
    if (w.heard.mei === n && w.ans.mei.length <= n) return;
    say({ say: w.heard.qing === n || flag("--mute") ? w.told.qing ?? 1 : 1 }); wait = 0.6;
  };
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
// 挂在主线上的：演完还要选，两个人都点头一项，才有结算卡
if (s.world.event && pe.duo.over) {
  for (const r of ["qing", "mei"]) G("worldChoose")(s, C, r, ev.options[0].id);
  entry = s.log.at(-1);
}
writeFileSync(out, JSON.stringify({ event: ev.id, duo: start, log, entry, secs: +t.toFixed(1) }));
console.log(`${ev.id}：${t.toFixed(0)} 秒，${log.length} 条，怎么成的：${pe.duo.over}`);
