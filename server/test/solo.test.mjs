// 一个人过（pal.ts）：安装包里不用配对码，对门由服务器上的电脑陪着。
// 查：开线就投胎、列表认得出、配对码进不来；电脑自己定投胎、过日子、做事，不是影子在替；真人走了房间停着；事件里电脑不被影子抢先。
import assert from "node:assert/strict";
import { G, fakeNakama, room, logger } from "./harness.mjs";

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

console.log(`✓ solo：开线即投胎、电脑定投胎、${ticks} 跳过三天（走路 ${palMoves}、做事 ${palActs}）、没让影子替、人走日子停`);
