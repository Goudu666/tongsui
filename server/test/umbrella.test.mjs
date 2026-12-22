// 借伞。两人少年时做了不一样的事，长大在同一家早点铺，手里那张单子也不一样。
import assert from "node:assert/strict";
import { C, G, J, NAMES } from "./harness.mjs";

const roles = ["qing", "mei"];
const both = { qing: true, mei: true };
const s = G("lifeCreate")(24, C);
s.rolls.qing.familyId = "su"; // 裁缝家的孩子和不是裁缝家的，手里的单子不一样
s.rolls.mei.familyId = C.families.find((f) => f.wealth === 1 && !f.traits.includes("fam_tailor")).id;
for (const role of roles) G("lifeConfirm")(s, C, role, NAMES);
const event = (id) => C.events.find((e) => e.id === "um_" + id);
const open = (id, role, option) => !G("lifeOptionLock")(event(id), event(id).options.find((o) => o.id === option), s.persons[role], 0, s.bond);
function play(life, turn, id, choices, slot = 0) {
  life.turn = turn;
  G("worldStartDay")(life, C);
  const ev = event(id), players = Object.keys(choices);
  const flags = players.flatMap((r) => life.persons[r].flags);
  const seen = G("lifeSeenIds")(life, players.length === 1 ? players[0] : undefined);
  assert.ok(G("lifeEligible")(ev, G("lifeTimeAt")(turn), flags, seen, { alone: false, bond: life.bond }), ev.id);
  if (ev.kind === "mirror") {
    const w = life.world;
    w.fate = { mirror: ev.id, qing: null, mei: null };
    w.slot = slot;
    w.minute = G("SLOTS")[slot][0];
    const [x, y] = C.map.spots.find((sp) => sp.zone === ev.where).at;
    Object.assign(w.actors.qing, { x, y });
    assert.ok(!G("worldFate")(life, C, both, {}, false));
    Object.assign(w.actors.mei, { x, y });
    assert.ok(G("worldFate")(life, C, both, {}, false));
    assert.equal(w.event.eventId, ev.id);
    for (const r of players) assert.equal(G("worldChoose")(life, C, r, choices[r], false).error, null);
    assert.equal(w.event, null);
  } else {
    G("lifeResolveEvent")(life, C, { eventId: ev.id, kind: ev.kind, roles: players, choices, shadow: [] });
  }
}

assert.ok(open("school", "qing", "patch") && !open("school", "mei", "patch"));
play(s, 17, "school", { qing: "patch", mei: "relay" }, 4);
assert.equal(s.persons.mei.learn.run, 1);
assert.ok(!open("round", "mei", "race"));
s.persons.mei.flags.push("sk_run");
assert.ok(open("round", "mei", "race"));
play(s, 38, "patch", { qing: "fold" });
play(s, 38, "round", { mei: "race" });
s.persons.qing.flags.push("sk_brush");
for (const id of ["sign", "seam"]) assert.ok(open("shop", "qing", id) && !open("shop", "mei", id));
assert.ok(!open("shop", "qing", "gather") && open("shop", "mei", "gather"));
play(s, 52, "shop", { qing: "seam", mei: "gather" });
play(s, 61, "fetch", { mei: "stoop" });
for (const [route, choice] of [["low", "take"], ["stool", "sit"]]) {
  const later = J(s);
  play(later, 61, "nail", { qing: route });
  play(later, 71, route, { qing: choice });
}
console.log("✓ 借伞：两次见面、裁缝家和长跑、书法的选择、分头补伞送伞、两条老年回响");
