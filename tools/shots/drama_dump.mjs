#!/usr/bin/env node
// 给 tools/shots/drama.gd 准备重场戏：影子过几辈子，每件重场戏头一回碰上的时候，把当时的局面、EVENT、LOG 原样记下来。
// 用法：npm run content && npm run server:build && node tools/shots/drama_dump.mjs <输出.json> [几世，默认 6] [--only=s7_dig,ls_] [--nick] [--force=y_fight_quota:27:why/why:rx_quota_hid/rx_quota_knew+rx_quota_paper]
//   --force 影子自己走不到一块儿去的（吵翻、和好）：到了这个岁数直接摆上。逗号隔开几件，每件是 事件:岁数:小满选的/阿蘅选的:小满身上的标记/阿蘅身上的:哪张图@第几段（可以不写）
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
  if (process.argv.includes("--nick")) s.nick = { qing: { n: "大个儿", st: "ok", at: 6, asked: 26 }, mei: { n: "门牙", st: "ok", at: 6, asked: 26 } }; // 主线里喊外号的那几处
  R.state.record.life = s;
  let open = null;
  let guard = 0;
  while (s.phase !== "ended" && guard++ < 1e6) {
    const r = G("worldAdvance")(s, C, 0.1, OFF);
    const pe = r.started;
    const id = pe && pe.eventId;
    if (pe && want(id)) {
      open = { id, event: plain({ event: G("eventView")(s, pe), locks: G("lifeMilestoneLocks")(s, C), pulls: {}, costs: {}, hooks: {}, drama: G("dramaBefore")(s, C, pe) || undefined }),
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
for (const f of ((process.argv.find((a) => a.startsWith("--force=")) || "").slice(8).split(",")).filter(Boolean)) {
  const [id, age, picks, flags, place] = f.split(":");
  const s = G("lifeCreate")(7919, C, undefined, undefined, true);
  for (const r of ["qing", "mei"]) G("lifeConfirm")(s, C, r, { qing: "小满", mei: "阿蘅" });
  R.state.record.life = s;
  let guard = 0;
  while (guard++ < 1e6 && (G("lifeAgeAt")(s.turn) < Number(age) || s.world.event)) {
    const pe = G("worldAdvance")(s, C, 0.1, OFF).started;
    if (pe) for (const role of pe.roles) if (s.world.event) G("worldChoose")(s, C, role, G("lifeShadowChoose")(s, C, role, pe.eventId), true);
  }
  const who = ["qing", "mei"], split = (x) => (x || "").split("/");
  who.forEach((r, i) => s.persons[r].flags.push(...(split(flags)[i] || "").split("+").filter(Boolean)));
  const ev = G("lifeFindEvent")(C, id);
  const roles = ev.kind === "solo" ? ["qing"] : who;
  const pe = { eventId: id, kind: ev.kind, roles, choices: {}, shadow: [] };
  if (place) {
    const [scene, slot] = place.split("@");
    who.forEach((r, i) => { const sp = C.map.spots.find((x) => x.scene === scene && (r === "qing" || !x.id.endsWith("_qing"))); Object.assign(s.world.actors[r], { x: sp.at[0] + i * 70, y: sp.at[1], action: null }); });
    s.world.slot = Number(slot); s.world.minute = G("SLOTS")[slot][0];
  }
  s.world.event = pe;
  const shot = { id, event: plain({ event: G("eventView")(s, pe), locks: {}, pulls: {}, costs: {}, hooks: {}, drama: G("dramaBefore")(s, C, pe) || undefined }), snapshot: plain(G("snapshot")(R.state, "qing")), world: plain(G("worldView")(R.state)), me: "qing", age: G("lifeAgeAt")(s.turn) };
  let entry = null;
  roles.forEach((r, i) => { const c = G("worldChoose")(s, C, r, split(picks)[i], true); if (c.entry) entry = c.entry; });
  scenes[id] = { ...shot, entry: plain(G("dramaEntries")(s, C, [entry])[0]) };
}
// 影子不挑「留哪一天」，欠着的那一页会盖在戏上头：拍的是戏，别带
for (const x of Object.values(scenes)) for (const k of ["keep", "nature"]) delete x.snapshot.life[k];
writeFileSync(out, JSON.stringify(scenes));
console.log(`✓ ${out}：${Object.keys(scenes).join(" ")}`);
