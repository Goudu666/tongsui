// 一个人过（pal.ts）：安装包里不用配对码，对门由服务器上的电脑陪着。
// 查：开线就投胎、列表认得出、配对码进不来；电脑自己定投胎、过日子、做事，不是影子在替；真人走了房间停着；事件里电脑不被影子抢先。
import assert from "node:assert/strict";
import { G, C, fakeNakama, room, logger } from "./harness.mjs";

const OP = G("OP");
const TICK = G("TICK_RATE");
const { nk, rpc, record } = fakeNakama();
const ME = "user-solo-me";

// 1. 开一条：马上有一世（投胎），没有配对码；梅是电脑，名字默认阿蘅
const made = rpc("rpcLifelineCreate", ME, { name: "小满", solo: true });
assert.equal(made.solo, true);
assert.equal(made.code, "");
const rec = record(made.lifelineId);
assert.equal(rec.solo, "mei");
assert.equal(rec.names.mei, "阿蘅");
assert.equal(rec.names.qing, "小满");
assert.ok(rec.life && rec.life.phase === "roll", "开线就投胎");
assert.ok(G("palIsUser")(rec.members.mei), "梅的座位记的是电脑");
assert.equal(rec.pilot, undefined, "没开调试的服务器不认自动驾驶");

// 对门的名字可以自己起
const named = rpc("rpcLifelineCreate", ME, { name: "小满", solo: true, partner: "二丫", pilot: true });
assert.equal(record(named.lifelineId).names.mei, "二丫");
assert.equal(record(named.lifelineId).pilot, undefined, "线上服务器（没有 TONGSUI_DEBUG）不认 pilot");

// 2. 列表：认得出是一个人过的
const list = rpc("rpcLifelineList", ME, {}).lifelines;
const item = list.find((x) => x.lifelineId === made.lifelineId);
assert.equal(item.solo, true);
assert.equal(item.paired, true);
assert.equal(item.phase, "roll");

// 3. 别人拿空配对码进不来
assert.throws(() => rpc("rpcLifelineJoin", "user-other", { code: "" }), /配对码不存在/);

// 4. 进房：快照里对门在线、懂新协议；梅的电脑几秒后自己定下投胎
const opened = rpc("rpcLifelineOpen", ME, { lifelineId: made.lifelineId });
assert.ok(opened.matchId);
const r = room(nk, opened.matchId);
const me = { userId: ME, sessionId: "s-me", username: "me", node: "n" };
assert.ok(r.attempt(me, { protocol: String(G("PROTOCOL_VERSION")) }).accept);
r.join([me]);
const snap0 = r.to(me, OP.SNAPSHOT).at(-1).data;
assert.equal(snap0.online.mei, true, "电脑对门算在线：界面不说「TA 下线了」");
assert.equal(snap0.protocols.mei, G("PROTOCOL_VERSION"), "电脑对门懂再来一世这些新东西");
assert.equal(nk.notifications.length, 0, "不给电脑发通知");
for (let i = 0; i < 12 * TICK; i++) r.loop();
assert.equal(r.life().rolls.mei.confirmed, true, "电脑十秒内定下投胎");
assert.equal(r.life().phase, "roll", "我还没定，人生不开始");
r.loop([r.msg(me, OP.ROLL, { confirm: true })]);
assert.equal(r.life().phase, "life", "两边都定了就出生");

// 5. 过几个日子：我只管选事件、按「就这么过」；电脑自己走路、做事，梅身上从来不是影子在做
const turn0 = r.life().turn;
let palActs = 0, palMoves = 0, shadowed = 0, ticks = 0, palChose = 0;
const seenDid = new Set();
while (r.life().turn < turn0 + 3 && ticks < 40 * 60 * TICK) {
  const life = r.life();
  const w = life.world;
  const msgs = [];
  if (w && w.event && w.event.roles.includes("qing") && !w.event.choices.qing) {
    const ev = G("lifeFindEvent")(G("CONTENT"), w.event.eventId);
    const locks = (G("lifeMilestoneLocks")(life, G("CONTENT")) || {}).qing || {};
    const ok = ev.options.filter((o) => !locks[o.id] && !(o.requires && o.requires.flags) && !o.cost);
    msgs.push(r.msg(me, OP.CHOOSE, { optionId: (ok[0] || ev.options.at(-1)).id }));
  } else if (w && !w.event && !w.playing && !G("worldReady")(life, "qing") && ticks % (3 * TICK) === 0) {
    msgs.push(r.msg(me, OP.PASS, {}));
  }
  const before = r.life().world && r.life().world.actors.mei ? { ...r.life().world.actors.mei } : null;
  r.loop(msgs);
  ticks++;
  const a = r.life().world && r.life().world.actors.mei;
  if (a && a.shadow) shadowed++;
  if (a && before && (a.x !== before.x || a.y !== before.y)) palMoves++;
  if (a && a.did && !seenDid.has(a.did.n)) { seenDid.add(a.did.n); palActs++; }
  if (a && a.action && before && !before.action) palActs++;
  const pe = r.life().world && r.life().world.event;
  if (pe && pe.choices.mei && !(pe.shadow || []).includes("mei")) palChose++;
}
assert.ok(r.life().turn >= turn0 + 3, `三个日子过得去（跑了 ${ticks} 跳，停在第 ${r.life().turn} 天）`);
assert.ok(palMoves > 20, `电脑自己走路（${palMoves}）`);
assert.ok(palActs > 3, `电脑自己做事（${palActs}）`);
assert.equal(shadowed, 0, "梅身上从来不是影子在替");
const shadowLogs = r.life().log.filter((e) => (e.shadow || []).includes("mei"));
assert.equal(shadowLogs.length, 0, "事件里电脑自己选，影子没抢先");

// 6. 我走了：房间停着，电脑也不动（不替我把日子过了）
r.leave([me]);
const frozen = JSON.stringify([r.life().turn, r.life().world.minute, r.life().world.actors.mei]);
for (let i = 0; i < 30 * TICK; i++) r.loop();
assert.equal(JSON.stringify([r.life().turn, r.life().world.minute, r.life().world.actors.mei]), frozen, "人不在，日子不走");
assert.equal(logger.lines.filter((l) => l[0] === "warn" && /pal/.test(l[1])).length, 0, "电脑没报错");

// 7. 我用「做一回」做正经事（现在的客户端都这么发，不写 a.action，只在这一段的 runs 里记一条）：电脑看得见，多半过来一起，搭得上伴。
// 房间的种子每回不一样，段数少了偶尔会不到六成（12 段里 7 段），所以多过几天，量够三十来段
{
  const ME2 = "user-solo-once";
  const made2 = rpc("rpcLifelineCreate", ME2, { name: "小满", solo: true });
  const r2 = room(nk, rpc("rpcLifelineOpen", ME2, { lifelineId: made2.lifelineId }).matchId);
  const me2 = { userId: ME2, sessionId: "s-once", username: "me2", node: "n" };
  r2.attempt(me2, { protocol: String(G("PROTOCOL_VERSION")) });
  r2.join([me2]);
  for (let i = 0; i < 12 * TICK; i++) r2.loop();
  r2.loop([r2.msg(me2, OP.ROLL, { confirm: true })]);
  const t0 = r2.life().turn;
  let n = 0, slots = 0, joined = 0, together = 0, key = "", mine = null, same = false;
  const close = () => { if (mine) { slots++; if (same) joined++; } };
  while (r2.life().turn < t0 + 9 && n < 120 * 60 * TICK) {
    const life = r2.life();
    const w = life.world;
    const msgs = [];
    if (w && life.turn + ":" + w.slot !== key) { close(); key = life.turn + ":" + w.slot; mine = null; same = false; }
    if (w && w.event && w.event.roles.includes("qing") && !w.event.choices.qing) {
      const ev = G("lifeFindEvent")(C, w.event.eventId);
      const locks = (G("lifeMilestoneLocks")(life, C) || {}).qing || {};
      const ok = ev.options.filter((o) => !locks[o.id] && !(o.requires && o.requires.flags) && !o.cost);
      msgs.push(r2.msg(me2, OP.CHOOSE, { optionId: (ok[0] || ev.options.at(-1)).id }));
    } else if (w && !w.event && !w.playing && !G("worldReady")(life, "qing") && n % TICK === 0) {
      const a = w.actors.qing;
      const duty = G("worldDutyOpen")(life, C, "qing");
      // 不住一处（这一世投的家境随机）：在自己家那张图上玩，TA 没认识之前进不来，到街上玩才看得出跟不跟
      const at = (G("palSceneAt")(C, a.y) || {}).id;
      const here = !G("birthNextDoor")(life) && (C.map.scenes.find((x) => x.id === at) || {}).home ? "street" : at;
      const opts = duty && w.slot >= G("worldDutySlots")(duty)[0] || w.slot === 4 ? [] : G("palSpots")(life, C, "qing", (act, sp) => {
        const z = C.map.zones.find((x) => x.id === sp.zone);
        return !act.duty && !act.sleep && !act.quick && !(z && z.owner) && act.money >= 0 && sp.scene === here;
      });
      if (!opts.length) msgs.push(r2.msg(me2, OP.PASS, {}));
      else {
        const o = mine ? opts.find((x) => x.spot.id === mine.sp) || opts[0] : opts[0];
        mine = { a: o.act.id, sp: o.spot.id };
        a.x = o.spot.at[0]; a.y = o.spot.at[1]; // 直接站到点位上（省掉走路）
        msgs.push(r2.msg(me2, OP.ACT, { spot: o.spot.id, once: true }));
      }
    }
    r2.loop(msgs);
    n++;
    const w2 = r2.life().world;
    // 电脑自己做事走的是「做到点」（写 a.action），也可能是一回一回的 runs
    if (w2 && mine && ((w2.actors.mei && w2.actors.mei.action === mine.a) || ((w2.runs && w2.runs.mei) || []).some((x) => x.a === mine.a))) same = true;
  }
  close();
  together = r2.life().log.filter((e) => e.kind === "together").length;
  // 搭上了的那一笔要发给我（电脑整段做、补上我先做的几回：原来只进长卷，没发 OP.LOG，同框提示、车铃都没有）
  const sent = r2.to(me2, OP.LOG).flatMap((m) => [].concat(m.data.entries || m.data || [])).filter((e) => e && e.kind === "together").length;
  assert.ok(together === 0 || sent >= together, `长卷里的搭伴都发给了我（长卷 ${together}，发了 ${sent}）`);
  assert.ok(slots >= 4, `做一回的段数够看（${slots}）`);
  assert.ok(joined >= Math.ceil(slots * 0.6), `电脑看得见「做一回」，多半过来做同一件事（${joined}/${slots}）`);
  console.log(`✓ solo：我「做一回」的 ${slots} 段里电脑过来一起 ${joined} 段（长卷里搭伴 ${together} 条）`);
}

// 8. 我连着但五分钟一下没点（菜单开着、手机放一边）：日子停着等我，影子不替我定这一段、不替我选事件（电脑那边早定了也一样）
{
  const ME3 = "user-solo-idle";
  const made3 = rpc("rpcLifelineCreate", ME3, { name: "小满", solo: true });
  const r3 = room(nk, rpc("rpcLifelineOpen", ME3, { lifelineId: made3.lifelineId }).matchId);
  const me3 = { userId: ME3, sessionId: "s-idle", username: "me3", node: "n" };
  r3.attempt(me3, { protocol: String(G("PROTOCOL_VERSION")) });
  r3.join([me3]);
  for (let i = 0; i < 12 * TICK; i++) r3.loop();
  r3.loop([r3.msg(me3, OP.ROLL, { confirm: true })]);
  const t3 = r3.life().turn;
  let shadowed3 = 0;
  for (let i = 0; i < 5 * 60 * TICK; i++) {
    r3.loop();
    const w = r3.life().world;
    if (w && w.actors.qing && w.actors.qing.shadow) shadowed3++;
  }
  assert.equal(shadowed3, 0, "人在、只是没点：影子不替我定这一段");
  assert.equal(r3.life().turn, t3, "日子停着等我");
  assert.equal(r3.life().log.filter((e) => (e.shadow || []).includes("qing")).length, 0, "影子也不替我选事件");
}

console.log(`✓ solo：开线即投胎、电脑定投胎、${ticks} 跳过三天（走路 ${palMoves}、做事 ${palActs}）、没让影子替、人走日子停`);

// 9. 一个人过也能当梅：座位、名字、列表、电脑坐哪边都跟着换
{
  const MEI = "user-solo-mei";
  const made4 = rpc("rpcLifelineCreate", MEI, { name: "阿蘅", solo: true, role: "mei" });
  assert.equal(made4.role, "mei");
  const rec4 = record(made4.lifelineId);
  assert.equal(rec4.solo, "qing", "电脑坐青");
  assert.equal(rec4.members.mei, MEI);
  assert.ok(G("palIsUser")(rec4.members.qing));
  assert.deepEqual([rec4.names.qing, rec4.names.mei], ["小满", "阿蘅"]);
  assert.equal(rpc("rpcLifelineList", MEI, {}).lifelines[0].role, "mei");
  const r4 = room(nk, rpc("rpcLifelineOpen", MEI, { lifelineId: made4.lifelineId }).matchId);
  const me4 = { userId: MEI, sessionId: "s-mei", username: "me4", node: "n" };
  r4.attempt(me4, { protocol: String(G("PROTOCOL_VERSION")) });
  r4.join([me4]);
  assert.equal(r4.to(me4, OP.SNAPSHOT).at(-1).data.you, "mei");
  for (let i = 0; i < 12 * TICK; i++) r4.loop();
  assert.equal(r4.life().rolls.qing.confirmed, true, "电脑定下青的投胎");
  r4.loop([r4.msg(me4, OP.ROLL, { confirm: true })]);
  assert.equal(r4.life().phase, "life");

  // 10. 我先走了：剩下电脑一个人的日子放得快；电脑先走、两个都在、真人联机都不快
  const st = (solo, qing, mei) => ({ speed: 1, record: { solo, life: null } , life: { phase: "life", persons: { qing: { alive: qing }, mei: { alive: mei } } } });
  const speed = (x) => G("roomSpeed")(x, x.life);
  assert.equal(speed(st("mei", true, true)), 1);
  assert.equal(speed(st("mei", true, false)), 1, "电脑先走，我照常过");
  assert.equal(speed(st("mei", false, true)), G("GONE_SPEED"));
  assert.equal(speed(st("qing", true, false)), G("GONE_SPEED"));
  assert.equal(speed(st(undefined, false, true)), 1, "两个真人：还在的那个人在好好过");

  // 走了十年往后，TA 的日子几秒翻过一天，一直翻到结局；停不住、也不会卡在事件上
  const l4 = r4.life();
  const turn95 = Array.from({ length: 400 }, (_, i) => i).find((i) => G("lifeAgeAt")(i) >= 80);
  l4.turn = turn95;
  l4.persons.mei.alive = false;
  l4.persons.mei.diedAtAge = 66;
  l4.persons.qing.lifespan = 99;
  G("worldStartDay")(l4, C);
  let n4 = 0;
  while (r4.life().phase !== "ended" && n4 < 120 * TICK) { r4.loop(); n4++; }
  assert.equal(r4.life().phase, "ended", "两分钟里翻到结局");
  assert.ok(r4.life().persons.qing.diedAtAge > 80);
}
console.log("✓ solo：当梅也行；我先走了，剩下的日子放得快");
