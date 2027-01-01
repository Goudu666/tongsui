// 能走的城里能做的事（src/town.ts、content/town.yaml）。
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { G, C, J, NAMES, fakeNakama, room } from "./harness.mjs";

// —— 地点：每个圈的圆心认得出自己（站在楼顶上的认楼顶），圈外头哪儿也不是 ——
const at = G("townAt"), zones = new Set(C.map.zones.map((z) => z.id));
const placeOf = new Map(C.town.places.map((p) => [p.id, p]));
for (const p of C.town.places) {
  const got = at(C, p.x, p.y, p.at === "top" ? 12 : 0);
  assert.ok(got === p.id || (p.at === "in" && placeOf.get(got)?.at === "in"), `${p.id} 的圆心认成了 ${got}`); // 一栋楼里几间屋子的圈叠着，换场以后各是各的
}
const gifts = new Set(C.talents.map((t) => t.id));
JSON.stringify(C.town, (k, v) => { if (k === "talent") v.forEach((x) => assert.ok(gifts.has(x), `没有这样天赋 ${x}`)); return v; });
for (const t of C.town.things) assert.equal(placeOf.get(t.place).at === "in", false, `${t.id} 在屋里：屋里还进不去，先写在门口`);
assert.equal(at(C, 900, 900), null);
assert.notEqual(at(C, -999, 0, 12), "roof");
assert.ok(C.town.places.filter((p) => zones.has(p.id)).length >= 15, "老地方沿用老名字");
console.log(`✓ ${C.town.places.length} 个地点认得出来`);

// —— 一世里走着做 ——
const thing = (id) => C.town.things.find((t) => t.id === id);
/** 开一条线，翻到 age 岁（只拨钟，不走剧情），青站到 at 跟前，梅归电脑 */
function life(age, seed = 7, solo = true) {
  const s = G("lifeCreate")(seed, C);
  for (const r of ["qing", "mei"]) G("lifeConfirm")(s, C, r, NAMES);
  while (G("lifeAgeAt")(s.turn) < age) s.turn++;
  s.world.event = null; delete s.tell; s.world.playing = null;
  G("folkSync")(s, C);
  G("townOf")(s).here = solo ? ["qing"] : ["qing", "mei"];
  return s;
}
const stand = (s, id, r = "qing") => { const t = thing(id); G("cityMove")(s, r, [t.at[0] + 1, t.at[1], t.h, 0]); };
const hear = (s, body, r = "qing") => G("partHear")(s, C, r, { part: "town", ...body });
const look = (s, id, r = "qing") => J(G("partReply")(s, C, r, { part: "town", look: id })).look[id];
/** 过 sec 秒 */
const run = (s, sec, pace = 1) => { const logs = []; for (let i = 0; i < sec * 10; i++) logs.push(...G("freeTick")(s, C, pace / 10, 0.1, pace).logs); return logs; };

{
  const s = life(8);
  assert.ok(!G("townOn")(s, C), "没报过位置，还是横版");
  assert.match(hear(s, { at: "tw_goal", k: "deed", id: "tn_x" }), /.+/);
  stand(s, "tw_goal");
  const o = look(s, "tw_goal");
  assert.ok(o.length >= 3, "球门跟前至少三样");
  const d = o.find((x) => x.k === "deed" && !x.lack);
  assert.equal(hear(s, { at: "tw_tap", k: "deed", id: thing("tw_tap").deeds[0].id }), "走近一点");
  assert.equal(hear(s, { at: "tw_goal", k: "deed", id: d.id }), null);
  assert.ok(s.free && s.town.who.qing, "一动手，岁数就停下");
  run(s, 10);
  const l = s.town.last.qing;
  assert.ok(l && l.id === d.id && l.text, "做完有一句");
  assert.equal(G("cityCount")(s, d.id, "qing"), 1);
  assert.ok(!s.town.who.qing);
  // 一天里做多了只剩一点高兴：能力值不再涨
  const th = thing("tw_goal").deeds.find((x) => x.id === d.id), b0 = J(s.persons.qing.stats);
  for (let i = 0; i < 6; i++) { if (hear(s, { at: "tw_goal", k: "deed", id: d.id })) break; run(s, th.sec + 1); }
  const grow = ["body", "mind", "charm"].reduce((n, k) => n + s.persons.qing.stats[k] - b0[k], 0);
  assert.ok(grow < 0.3, `多做几回不该一直涨（${grow}）`);
  // 走开了就停手
  hear(s, { at: "tw_goal", k: "deed", id: o.filter((x) => x.k === "deed" && !x.lack).at(-1).id });
  G("cityMove")(s, "qing", [0, 0, 0, 0]); run(s, 1);
  assert.ok(!s.town.who.qing);
}
{ // 爱好在跟前做，饿了困了照旧；走路不传送
  const s = life(16);
  stand(s, "tw_chess");
  const o = look(s, "tw_chess").find((x) => x.k === "do" && x.id === "chess");
  assert.ok(o, "棋桌跟前能下棋");
  assert.equal(G("freeDo")(s, C, "qing", "chess", o.way, false, "tw_chess"), null);
  assert.equal(s.free.who.qing.town, "tw_chess");
  const xy = J(s.world.actors.qing.c);
  run(s, 30, 3);
  assert.equal(s.free.who.qing.st, "do");
  assert.deepEqual(J(s.world.actors.qing.c), xy);
  run(s, 60, 3);
  assert.ok(s.persons.qing.pursuits.chess.xp > 0, "熟练度涨了");
  // 过了 22:00 不硬睡；一夜没睡日子照翻，手上的接着
  const day = s.free.day; s.free.min = 1315; run(s, 20, 3);
  assert.ok(s.free.night === 0 && s.free.min > 1320, "没人催着睡");
  assert.equal(G("freeView")(s, C).min < 1440, true);
  s.free.min = 1829; run(s, 2, 1);
  assert.equal(s.free.day, day + 1); assert.ok(s.free.min < 400);
  assert.ok(s.free.who.qing && s.free.who.qing.id === "chess");
  // 推了摇杆走远了，手上的自己停
  G("cityMove")(s, "qing", [-30, 30, 0, 0]); run(s, 1);
  assert.ok(!s.free.who.qing);
  const back = J(s); G("lifeRepair") && G("partRepair")(back, C, []);
  assert.ok(back.town.day >= 2);
}
{ // 回自己家睡觉：一个人过，躺下就到天亮；别人家门口没有这一样
  const s = life(20), scene = G("worldHomeBed")(s, C, "qing").scene, home = C.town.things.find((t) => t.home?.includes(scene));
  assert.ok(home, `${scene} 在城里有门`);
  stand(s, home.id);
  assert.ok(look(s, home.id).some((o) => o.k === "sleep"));
  const other = C.town.things.find((t) => t.home && !t.home.includes(scene)); stand(s, other.id);
  assert.ok(!look(s, other.id).some((o) => o.k === "sleep" || o.k === "do"), "别人家进不去");
  stand(s, home.id);
  const d = thing("tw_cat"); void d;
  assert.equal(hear(s, { at: home.id, k: "sleep", id: "sleep" }), null);
  s.free.min = 1400; const day = s.free.day; run(s, 6);
  assert.equal(s.free.day, day + 1); assert.ok(s.persons.qing.needs.energy > 99);
}
{ // 两个人挨着做同一件：多一句，亲近涨
  const s = life(10, 9, false), th = C.town.things.find((t) => t.id === "tw_hop"), d = th.deeds.find((x) => x.two && !x.need) ?? null;
  const pick = d ? [th, d] : C.town.things.flatMap((t) => t.deeds.map((x) => [t, x])).find(([t, x]) => x.two && !x.need && !x.requires && !x.when && !t.home);
  stand(s, pick[0].id); stand(s, pick[0].id, "mei");
  const was = s.bond.close;
  assert.equal(hear(s, { at: pick[0].id, k: "deed", id: pick[1].id }), null);
  assert.ok(look(s, pick[0].id, "mei").find((o) => o.id === pick[1].id).ta, "看得见 TA 正做着");
  assert.equal(hear(s, { at: pick[0].id, k: "deed", id: pick[1].id }, "mei"), null);
  run(s, 9);
  assert.ok(s.town.last.qing.ta && s.town.last.mei.ta); assert.ok(s.bond.close > was);
}
{ // 街坊按钟点站在街上，说一句话，熟一点
  let met = 0;
  for (const age of [8, 15, 25, 40, 65]) {
    const s = life(age); G("cityMove")(s, "qing", [0, 0, 0, 0]); G("freeStart")(s);
    for (const m of [450, 600, 900, 1140]) { s.free.min = m; met += Object.keys(G("townFolk")(s, C)).length; }
    s.free.min = 900;
    const [who, at] = Object.entries(G("townFolk")(s, C))[0] ?? [];
    if (!who) continue;
    stand(s, at);
    const was = s.folk.tie.qing[who]?.c ?? 0;
    assert.equal(hear(s, { at, k: "folk", id: who }), null); run(s, 6);
    assert.ok(s.town.last.qing.text.length > 3); assert.ok(s.folk.tie.qing[who].c >= was);
  }
  assert.ok(met >= 20, `五个岁数、四个钟点，街上碰得上 ${met} 人次`);
}
{ // 每件小事都做得完、说得出话：条件硬给够，挨个做一遍
  let n = 0; const texts = new Set();
  for (const t of C.town.things) for (const d of t.deeds) {
    const s = life(Math.max(d.requires?.minAge ?? 8, Math.min(d.requires?.maxAge ?? 30, 12)));
    stand(s, t.id); G("freeStart")(s); G("townOf")(s);
    const a = { th: t.id, k: "deed", id: d.id, label: d.act, like: d.like, sec: d.sec, left: 0 };
    s.town.who = { qing: a };
    G("townDone")(s, C, "qing", a); n++;
    const l = s.town.last.qing;
    assert.ok(l.text && !/undefined|NaN/.test(JSON.stringify(l)), `${d.id}：${JSON.stringify(l)}`); texts.add(l.text);
    assert.ok(Number.isFinite(s.persons.qing.money) && s.persons.qing.money >= 0);
  }
  console.log(`✓ ${n} 件小事都做得完，${texts.size} 句不同的话`);
}
{ // 电脑陪着的：你走开 TA 跟上来，你忙着 TA 也在跟前找事做
  const s = life(9); stand(s, "tw_tap"); G("freeStart")(s); run(s, 1);
  assert.ok(G("cityGap")(s) < 3, "手空着就在旁边");
  let did = 0;
  s.town.who = { qing: { th: "tw_tap", k: "sleep", id: "sleep", label: "", like: "sleep", sec: 999, left: 999 } };
  for (let i = 0; i < 20; i++) if (G("townSpare")(s, C, "mei") && s.town.who.mei) { did++; run(s, 9); }
  assert.ok(did >= 3, `二十回里做了 ${did} 件`);
}
console.log("✓ 城里：走近才做得了、爱好不传送、不硬睡、回家睡、两个人一起、街坊说话、陪着的那个");

// —— 真房间里，一个人过：报位置、问跟前、做一件、做爱好、TA 跟着找事做、接着往前过 ——
{
  const OP = G("OP"), { nk, rpc } = fakeNakama(), me = { userId: "u-town", sessionId: "s-town", username: "town" };
  const made = rpc("rpcLifelineCreate", me.userId, { name: "小满", solo: true }), r = room(nk, rpc("rpcLifelineOpen", me.userId, { lifelineId: made.lifelineId }).matchId);
  r.join([me]);
  r.loop([r.msg(me, OP.ROLL, { confirm: true })]);
  for (let i = 0; i < 400 && r.life().phase !== "life"; i++) r.loop([]);
  const s = r.life();
  while (G("lifeAgeAt")(s.turn) < 9) s.turn++;
  G("worldStartDay")(s, C);
  s.world.fate = { mirror: null, qing: null, mei: null }; s.world.event = null;
  const t = thing("tw_tree"), at = [t.at[0] + 1, t.at[1], 0, 0], say = (op, b) => r.loop([r.msg(me, op, b)]), last = () => r.to(me, OP.PURSUIT).map((x) => x.data).filter((x) => x.part === "town").at(-1);
  say(OP.MOVE, { x: s.world.actors.qing.x, y: s.world.actors.qing.y, seq: 1, c: at });
  say(OP.PURSUIT, { part: "town", look: ["tw_tree", "tw_table"] });
  const got = J(last().reply.look);
  assert.ok(got.tw_tree.length >= 3 && got.tw_table.length >= 2);
  const d = got.tw_tree.find((x) => x.k === "deed" && !x.lack);
  say(OP.PURSUIT, { part: "town", at: "tw_tree", k: "deed", id: d.id });
  for (let i = 0; i < 100; i++) r.loop([]);
  assert.equal(r.life().town.last.qing.id, d.id);
  const w = G("worldView")(r.state);
  assert.ok(w.part_town.folk && w.part_town.last.qing, "WORLD 里带着城里的那一份");
  const m0 = r.life().free.min; for (let i = 0; i < 100; i++) r.loop([]);
  assert.ok(r.life().free.min > m0, "手空着，城里的钟也走");
  const h = got.tw_tree.find((x) => x.k === "do" && !x.lack);
  say(OP.PURSUIT, { do: h.id, way: "mix", at: "tw_tree" });
  for (let i = 0; i < 100; i++) r.loop([]);
  assert.equal(r.life().free.who.qing.town, "tw_tree"); assert.equal(r.life().free.who.qing.st, "do");
  let pal = 0; for (let i = 0; i < 1200; i++) { r.loop([]); if (r.life().town.who.mei || r.life().free.who.mei) pal++; }
  assert.ok(pal > 300, `陪着的那个两分钟里忙了 ${pal / 10} 秒`);
  say(OP.PURSUIT, { stop: true });
  assert.ok(!r.life().free.who.qing);
  const was = Math.floor(r.life().free.min), turn = r.life().turn, slot0 = r.life().world.slot;
  assert.ok(was > G("SLOTS")[slot0][1], "街上耽搁过了这一段");
  say(OP.PURSUIT, { go: true });
  assert.ok(!r.life().free); assert.deepEqual(J(r.life().world.actors.qing.c).slice(0, 2), [Math.round(at[0] * 100) / 100, at[1]]);
  // 接着过：钟不往回走；街上已经过去的那几段不用再定，几秒就到钟点上的这一段
  const SL = G("SLOTS"), shown = () => G("worldView")(r.state).minute;
  // 半道碰上事就真的选一个（光抹掉它，街上的由头会一遍遍再来）；看字的工夫不算在等里
  const meet = () => {
    for (let i = 0; i < 900 && r.life().world.event; i++) {
      const pe = r.life().world.event, ev = C.events.find((e) => e.id === pe.eventId) || C.milestones.find((e) => e.id === pe.eventId);
      if (pe.roles.includes("qing") && !pe.choices.qing) say(OP.CHOOSE, { optionId: ev.options[i % ev.options.length].id }); else r.loop([]);
    }
    assert.ok(!r.life().world.event, "碰上的事过得去");
  };
  let low = was, n = 0;
  for (; n < 400 && SL[r.life().world.slot][1] <= was; n++) { r.loop([]); meet(); if (r.life().turn === turn) { assert.ok(shown() >= low, `钟从 ${low} 回到了 ${shown()}`); low = shown(); } }
  assert.ok(n < 200, `过到钟点上的这一段用了 ${n / 10} 秒`);
  assert.equal(r.life().turn, turn);
  assert.ok(!r.life().world.ready.qing, "到了这一段，轮到自己拿主意");
  // 再动手：从钟点上接着，不回到这一段的开头
  const c0 = shown(), d2 = J(G("partReply")(r.life(), C, "qing", { part: "town", look: ["tw_tree"] })).look.tw_tree.find((x) => x.k === "deed" && !x.lack);
  say(OP.PURSUIT, { part: "town", at: "tw_tree", k: "deed", id: d2.id });
  assert.ok(r.life().free && r.life().free.min >= c0);
  // 过了夜的是多出来的日子：回到停下来的那一刻
  r.life().free.day = 2; r.life().free.min = 800; say(OP.PURSUIT, { go: true });
  assert.equal(r.life().town.clk, undefined);
  console.log("✓ 真房间里走着做一圈，钟不往回走");
}
execFileSync(process.execPath, [new URL("../../tools/town.mjs", import.meta.url).pathname, "--check"], { stdio: ["ignore", "ignore", "inherit"] });
console.log("✓ 六岁到七十五岁，走得到的地点都有事做，每样爱好、每一行都有地方");
