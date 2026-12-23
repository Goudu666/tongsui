#!/usr/bin/env node
// 给 tools/shots/drama.gd 准备重场戏：影子过几辈子，每件重场戏头一回碰上的时候，把当时的局面、EVENT、LOG 原样记下来。
// 用法：npm run content && npm run server:build && node tools/shots/drama_dump.mjs <输出.json> [几世，默认 6] [--only=s7_dig,ls_]
import { writeFileSync } from "node:fs";
import { G, C, fakeNakama, room } from "../../server/test/harness.mjs";

const out = process.argv[2];
const lives = Number(process.argv[3]) || 6;
const only = (process.argv.find((a) => a.startsWith("--only=")) || "").slice(7).split(",").filter(Boolean);
const env = fakeNakama();
const made = env.rpc("rpcLifelineCreate", "u-qing", { name: "小满" });
env.rpc("rpcLifelineJoin", "u-mei", { code: made.code, name: "阿蘅" });
const R = room(env.nk, env.rpc("rpcLifelineOpen", "u-qing", { lifelineId: made.lifelineId }).matchId);
R.join([{ userId: "u-qing", sessionId: "a" }, { userId: "u-mei", sessionId: "b" }]);
const OFF = { qing: false, mei: false };
const scenes = {};
const plain = (x) => JSON.parse(JSON.stringify(x));
const want = (id) => C.drama.list[id] && !scenes[id] && (!only.length || only.some((o) => id.startsWith(o)));

for (let i = 0; i < lives; i++) {
  const s = G("lifeCreate")((i + 1) * 7919, C, undefined, undefined, i % 2 === 1);
  for (const r of ["qing", "mei"]) G("lifeConfirm")(s, C, r, { qing: "小满", mei: "阿蘅" });
  R.state.record.life = s;
  let open = null;
  let guard = 0;
  while (s.phase !== "ended" && guard++ < 1e6) {
    const r = G("worldAdvance")(s, C, 0.1, OFF);
    const pe = r.started;
    const id = pe && pe.eventId;
    if (pe && want(id)) {
      open = { id, event: plain({ event: G("eventView")(pe), locks: G("lifeMilestoneLocks")(s, C), pulls: {}, costs: {}, hooks: {}, drama: G("dramaBefore")(s, C, pe) || undefined }),
        snapshot: plain(G("snapshot")(R.state, pe.roles[0])), world: plain(G("worldView")(R.state)), me: pe.roles[0], age: G("lifeAgeAt")(s.turn) };
    }
    if (pe) for (const role of pe.roles) if (s.world.event) {
      const c = G("worldChoose")(s, C, role, G("lifeShadowChoose")(s, C, role, id), true);
      if (c.entry) r.entries.push(c.entry);
    }
    for (const e of G("dramaEntries")(s, C, r.entries)) {
      const eid = e.kind === "death" ? "death" : e.events.qing || e.events.mei;
      if (open && open.id === eid) { scenes[eid] = { ...open, entry: plain(e) }; open = null; }
      else if (e.kind === "death" && want("death")) scenes.death = { id: "death", entry: plain(e), snapshot: plain(G("snapshot")(R.state, e.gone === "qing" ? "mei" : "qing")), world: plain(G("worldView")(R.state)), me: e.gone === "qing" ? "mei" : "qing", age: G("lifeAgeAt")(s.turn) };
    }
  }
}
writeFileSync(out, JSON.stringify(scenes));
console.log(`✓ ${out}：${Object.keys(scenes).join(" ")}`);
