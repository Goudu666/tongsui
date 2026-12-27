// 真 Nakama 端到端：两个机器人走一遍「两台手机一起玩」，专测联机层。
// 需要一台跑着本模块的 Nakama（docker compose 或 CI 里的容器）：
//   NAKAMA_HOST=127.0.0.1 NAKAMA_PORT=7350 NAKAMA_KEY=defaultkey npm --prefix server run e2e
// 覆盖：配对通知 / 并发打开同一个房间 / 进房快照 / 投胎开局 / 走动同步与序号回执 / 心跳 /
//      断线换连接（旧连接被顶掉、旧连接的消息作废）/ 掉线存档 / 重新打开回到同一个房间 / 人生线列表 /
//      版本握手（旧安装包被拦下）/ 从真服务器分块下载剧情内容，和安装包里那份一致
import { readFileSync } from "node:fs";
import assert from "node:assert/strict";
import WebSocket from "ws";

globalThis.WebSocket = WebSocket;
const { Client } = await import("@heroiclabs/nakama-js");

const HOST = process.env.NAKAMA_HOST || "127.0.0.1";
const PORT = process.env.NAKAMA_PORT || "7350";
const KEY = process.env.NAKAMA_KEY || "defaultkey";
const PROTOCOL = 11; // 和 main.ts 的 PROTOCOL_VERSION 一起改（arch.test.mjs 的契约测试会比对）
const OP = { SNAPSHOT: 1, ROLL: 2, ROLL_STATE: 3, MOVE: 4, ACT: 5, CHOOSE: 6, WORLD: 7, EVENT: 8, ERROR: 9, LOG: 10, PRESENCE: 11, PING: 12, PONG: 13, PASS: 22, CANCEL: 23, EXIT: 24, ECHO: 30, AGAIN: 31, TANDEM: 32, EMOTE: 33, PROMISE: 34, HABIT: 35, PHOTO: 36, KNOCK: 37, SEALED: 38, DUO: 39, FOCUS: 40, GATE: 41, ASIDE: 42, KEEP: 43, WALK: 44, NATURE: 45, TALK: 46, NICK: 47, BACK: 48, TELL: 49, SIDE: 50, PURSUIT: 51 };
const run = Date.now().toString(36);
const bundled = JSON.parse(readFileSync(new URL("../../client/data/content.json", import.meta.url), "utf8"));
const sleep = (ms) => new Promise((r) => setTimeout(r, ms));
const dec = new TextDecoder();

/** 一个「手机」：登录 + socket + 收到的消息 */
async function phone(name) {
  const client = new Client(KEY, HOST, PORT, false, 7000);
  const session = await client.authenticateDevice(`e2e-${name}-${run}`, true);
  const p = { name, client, session, inbox: [], notes: [], socket: null, matchId: null, deltas: 0, wholes: 0, worldBytes: [] };
  p.connect = async () => {
    const socket = client.createSocket(false, false);
    // WORLD 从协议 9 起只带变了的那几栏（dl）：像安装包一样并到这个连接手里那份上，收件箱里放的是并好的整份
    let world = null;
    socket.onmatchdata = (m) => {
      const op = Number(m.op_code);
      let data = JSON.parse(dec.decode(m.data));
      if (op === OP.WORLD && data) {
        p.worldBytes.push(m.data.length);
        if (data.dl) { if (!world) p.bad = `${name}: 这个连接头一条 WORLD 就是增量`; p.deltas++; delete data.dl; data = { ...world, ...data }; }
        else p.wholes++;
        world = data;
      }
      p.inbox.push({ op, data, socket });
    };
    socket.onnotification = (n) => p.notes.push(n);
    await socket.connect(session, true);
    p.socket = socket;
    return socket;
  };
  // 像真客户端一样，打开人生线时报上自己的协议版本
  p.rpc = async (id, body) => (await client.rpc(session, id, id === "lifeline_open" ? { protocol: PROTOCOL, ...body } : body)).payload;
  // 进房时报协议版本（3 版起的安装包会报）。old = true 模拟不报的旧安装包
  p.join = async (matchId, old = false) => { p.matchId = matchId; await p.socket.joinMatch(matchId, undefined, old ? undefined : { protocol: String(PROTOCOL) }); };
  p.send = (op, body, socket = p.socket) => socket.sendMatchState(p.matchId, op, JSON.stringify(body));
  /** 等到收到满足条件的消息 */
  p.wait = async (op, pred = () => true, ms = 5000, socket = null) => {
    const t0 = Date.now();
    while (Date.now() - t0 < ms) {
      const hit = p.inbox.find((m) => m.op === op && (!socket || m.socket === socket) && pred(m.data));
      if (hit) return hit.data;
      await sleep(20);
    }
    throw new Error(`${name}: 等不到 op ${op}`);
  };
  p.clear = () => { p.inbox.length = 0; };
  return p;
}

const qing = await phone("qing");
const mei = await phone("mei");
await qing.connect();
await mei.connect();

// 1. 配对：青开线，梅输码，青收到通知
const created = await qing.rpc("lifeline_create", { name: "小青" });
assert.equal(created.code.length, 6);
assert.equal((await qing.rpc("lifeline_open", { lifelineId: created.lifelineId })).waitingForPartner, true);
const joined = await mei.rpc("lifeline_join", { code: created.code.toLowerCase(), name: "小梅" });
assert.equal(joined.role, "mei");
for (let i = 0; i < 100 && !qing.notes.some((n) => n.subject === "partner_joined"); i++) await sleep(30);
const note = qing.notes.find((n) => n.subject === "partner_joined");
assert.ok(note, "青应收到 partner_joined 通知");
assert.equal(note.content.lifelineId, created.lifelineId);
console.log("✓ 配对：配对码（不分大小写）/ 青实时收到「TA 来了」通知");

// 2. 两人同一瞬间各打开 8 次：必须全部是同一个房间
const opens = await Promise.all(
  Array.from({ length: 16 }, (_, i) => (i % 2 ? qing : mei).rpc("lifeline_open", { lifelineId: created.lifelineId }))
);
const ids = new Set(opens.map((o) => o.matchId));
assert.equal(ids.size, 1, `并发打开应只拉起一个房间，实际 ${[...ids].join(", ")}`);
const matchId = opens[0].matchId;
console.log("✓ 并发：两人同时打开 16 次，只有一个房间");

// 3. 进房 + 投胎
await qing.join(matchId);
await mei.join(matchId, true); // 梅先用旧安装包进来
const snapQ = await qing.wait(OP.SNAPSHOT);
assert.equal(snapQ.you, "qing");
assert.equal(snapQ.life.phase, "roll");
assert.equal(snapQ.life.rng, undefined);
assert.equal(snapQ.life.life, 1, "头一世");
// 房间知道两边安装包的版本：进房时报了的按报的算，没报的按能进来的最旧版本算（传承，docs/LEGACY.md）
const snapM = await mei.wait(OP.SNAPSHOT);
const oldest = (await qing.rpc("server_info", {})).minClientProtocol;
assert.deepEqual(snapM.protocols, { qing: PROTOCOL, mei: oldest }, "快照里两边安装包的版本");
qing.send(OP.ROLL, { confirm: true });
mei.send(OP.ROLL, { confirm: true });
await qing.wait(OP.SNAPSHOT, (d) => d.life.phase === "life");
const lifeM = await mei.wait(OP.SNAPSHOT, (d) => d.life.phase === "life");
assert.ok(lifeM.life.world.actors.qing && lifeM.life.world.actors.mei);
console.log("✓ 进房快照 / 两人确认投胎后同时开局");

// 4. 心跳
const t = Date.now();
qing.send(OP.PING, { t });
const pong = await qing.wait(OP.PONG, (d) => d.t === t);
console.log(`✓ 心跳：往返 ${Date.now() - t} ms，服务器 tick ${pong.tick}`);

// 4.5 一世的开头：推开门就是头一回见面（docs/FOCUS.md 第 8 节）。两个人都选了，人才能走动
{
  const met = await qing.wait(OP.WORLD, (d) => d.event);
  const same = await mei.wait(OP.WORLD, (d) => d.event);
  assert.equal(same.event.eventId, met.event.eventId, "两台手机头一件事是同一回见面");
  const story = bundled.story.events.find((e) => e.id === met.event.eventId);
  assert.ok(story && story.chapter === 1 && story.beat === 1, `头一件事该是主线第一拍，实际 ${met.event.eventId}`);
  for (const p of [qing, mei]) p.send(OP.CHOOSE, { optionId: story.options[0].id });
  const over = await qing.wait(OP.WORLD, (d) => d.tick > met.tick && !d.event);
  await mei.wait(OP.WORLD, (d) => d.tick >= over.tick);
  console.log(`✓ 开头：两台手机一落地就是同一回见面（${story.id}）`);
}

// 5. 青走动，梅在 WORLD 里看到；服务器回执序号
const start = mei.inbox.filter((m) => m.op === OP.WORLD).at(-1).data.actors.qing;
for (let i = 0; i < 5; i++) qing.send(OP.EMOTE, { kind: "wave", role: "mei", map: "fake", x: -1 });
const wave = await qing.wait(OP.EMOTE);
assert.equal(wave.role, "qing");
assert.equal(wave.x, start.x);
assert.ok(wave.map && wave.map !== "fake");
let x = start.x, seq = 0;
for (let i = 0; i < 15; i++) {
  x += 30;
  qing.send(OP.MOVE, { x, y: start.y, seq: ++seq });
  await sleep(100);
}
const seen = await mei.wait(OP.WORLD, (d) => d.actors.qing.seq === seq && d.actors.qing.x === x);
assert.equal(seen.actors.qing.x, x, "梅看到的青的位置要和青上报的一致");
const ticks = mei.inbox.filter((m) => m.op === OP.WORLD).map((m) => m.data.tick);
assert.ok(ticks.every((v, i) => i === 0 || v > ticks[i - 1]), "WORLD 的 tick 单调递增");
// 乱序的旧包作废
qing.send(OP.MOVE, { x: x - 200, y: start.y, seq: seq - 3 });
await sleep(300);
const after = (await mei.wait(OP.WORLD, (d) => d.tick > seen.tick + 2)).actors.qing;
assert.equal(after.x, x, "旧序号的包不能把人拉回去");
const rate = ticks.length / ((ticks.at(-1) - ticks[0]) / 10 || 1);
console.log(`✓ 同框走动：梅实时看到青走了 ${x - start.x}px / 序号回执 / 旧包作废 / 世界广播约 ${rate.toFixed(1)} Hz`);
// WORLD 的增量（协议 9）：报了 9 的青收到的大多是只带变了那几栏的，头一条是整份；没报版本的梅回回整份。并起来两边看到的是一回事
assert.ok(qing.wholes >= 1 && qing.deltas > qing.wholes, `青（新安装包）该大多收增量：整份 ${qing.wholes} 增量 ${qing.deltas}`);
assert.ok(mei.deltas === 0 && mei.wholes > 0, `梅（旧安装包）回回整份：整份 ${mei.wholes} 增量 ${mei.deltas}`);
{
  // 等两边对得上 tick 的 WORLD 攒够 12 条再比（5 Hz，最多等 6 秒），不靠前面几步碰巧花掉的时间
  let whole, both;
  for (const t0 = Date.now(); ; await sleep(100)) {
    whole = new Map(mei.inbox.filter((m) => m.op === OP.WORLD).map((m) => [m.data.tick, m.data]));
    both = qing.inbox.filter((m) => m.op === OP.WORLD && whole.has(m.data.tick));
    if (both.length >= 12) break;
    assert.ok(Date.now() - t0 < 6000, `两边都收到的 WORLD 太少，比不了：${both.length}`);
  }
  const sorted = (v) => JSON.stringify(v, (k, x) => (x && typeof x === "object" && !Array.isArray(x) ? Object.fromEntries(Object.keys(x).sort().map((key) => [key, x[key]])) : x));
  for (const m of both) assert.equal(sorted(m.data), sorted(whole.get(m.data.tick)), `tick ${m.data.tick}：增量并出来的和整份不一样`);
  const avg = (a) => Math.round(a.reduce((s, v) => s + v, 0) / a.length);
  console.log(`✓ WORLD 增量：青收 ${qing.wholes} 条整份 + ${qing.deltas} 条增量，平均 ${avg(qing.worldBytes)} 字节一条；梅（旧包）${mei.wholes} 条整份，平均 ${avg(mei.worldBytes)} 字节；${both.length} 条逐条并出来一样`);
}

assert.equal(qing.inbox.filter((m) => m.op === OP.EMOTE).length, 1, "连发五次只挥一次手");
assert.ok(!mei.inbox.some((m) => m.op === OP.EMOTE), "旧包不收打招呼");

// 6. 梅断线换连接（模拟切 4G/Wi-Fi）：新连接进房，旧连接被顶掉
const oldSocket = mei.socket;
const newSocket = await mei.connect();
mei.clear();
await mei.join(matchId);
const resnap = await mei.wait(OP.SNAPSHOT, () => true, 5000, newSocket);
assert.equal(resnap.you, "mei");
assert.deepEqual(resnap.protocols, { qing: PROTOCOL, mei: PROTOCOL }, "梅换了新安装包重新进来，版本跟着变");
assert.equal(resnap.life.phase, "life");
assert.equal(resnap.life.world.actors.qing.x, x, "重连快照里青的位置是最新的");
mei.send(OP.EMOTE, { kind: "beckon" });
const beckon = await qing.wait(OP.EMOTE, (d) => d.kind === "beckon");
assert.deepEqual(beckon, await mei.wait(OP.EMOTE, (d) => d.kind === "beckon", 5000, newSocket), "两端同一条手势");
assert.equal(beckon.role, "mei");
console.log("✓ 招手限速、服务器确认位置、旧包不收，换新包能跟对门打招呼");
const meiPos = resnap.life.world.actors.mei;
mei.send(OP.MOVE, { x: meiPos.x + 25, y: meiPos.y, seq: 50 }, oldSocket);
await sleep(400);
const w1 = await qing.wait(OP.WORLD, (d) => d.tick > pong.tick && true);
qing.clear();
const w2 = await qing.wait(OP.WORLD);
assert.equal(w2.actors.mei.x, meiPos.x, "旧连接的 MOVE 不算");
oldSocket.disconnect(false);
await sleep(500);
const pres = qing.inbox.filter((m) => m.op === OP.PRESENCE).at(-1);
assert.ok(!pres || pres.data.online.mei === true, "旧连接断开不能把梅踢下线");
mei.send(OP.MOVE, { x: meiPos.x + 25, y: meiPos.y, seq: 1 });
await qing.wait(OP.WORLD, (d) => d.actors.mei.x === meiPos.x + 25);
void w1;
console.log("✓ 断线重连：新连接接管 / 重连快照 / 旧连接的包作废 / 旧连接断开不掉线 / 序号从 1 重来");

// 7. 梅真的掉线：青看到 TA 下线；梅回来打开，还是同一个房间
qing.clear();
newSocket.disconnect(false);
await qing.wait(OP.PRESENCE, (d) => d.online.mei === false);
const reopen = await mei.rpc("lifeline_open", { lifelineId: created.lifelineId });
assert.equal(reopen.matchId, matchId, "房间存档之后再打开，仍然是同一个房间");
await mei.connect();
await mei.join(matchId);
await qing.wait(OP.PRESENCE, (d) => d.online.mei === true);
console.log("✓ 掉线：青收到「TA 下线了」/ 梅重新打开回到同一个房间 / 青收到「TA 上线了」");

// 8. 列表
const list = (await qing.rpc("lifeline_list", {})).lifelines;
const mine = list.find((l) => l.lifelineId === created.lifelineId);
assert.ok(mine && mine.paired && mine.phase === "life" && mine.names.mei === "小梅" && mine.label);
console.log(`✓ 人生线列表：${mine.names.qing} & ${mine.names.mei} · ${mine.label}`);

// 9. 换手机找回：旧手机绑定找回码（custom id），新手机用它登录，回到同一个账号、看到同一条人生线
const rcode = `tongsui-recover-E2E${run}`.slice(0, 40);
await qing.client.linkCustom(qing.session, { id: rcode });
const fresh = new Client(KEY, HOST, PORT, false, 7000);
const newPhone = await fresh.authenticateCustom(rcode, false);
assert.equal(newPhone.user_id, qing.session.user_id, "找回码登回同一个账号");
const list2 = (await fresh.rpc(newPhone, "lifeline_list", {})).payload.lifelines;
assert.ok(list2.some((l) => l.lifelineId === created.lifelineId), "新手机上能看到原来的人生线");
await assert.rejects(fresh.authenticateCustom("tongsui-recover-WRONGCODE0", false), "错的找回码不能新建账号");
console.log("✓ 换手机找回：找回码登回同一个账号，人生线还在 / 错码登不进");

// 10. 版本握手与内容下发
const info = await qing.rpc("server_info", {});
assert.equal(info.protocol, PROTOCOL, "e2e.mjs 的 PROTOCOL 要和服务器的 PROTOCOL_VERSION 一致");
await assert.rejects(qing.rpc("lifeline_open", { lifelineId: created.lifelineId, protocol: 0 }), "不报协议版本的旧安装包不能进房间");
assert.equal(reopen.content, info.content, "lifeline_open 的回复带内容指纹");
let text = "", parts = 0;
for (;;) {
  const part = await mei.rpc("content_get", { offset: text.length });
  assert.equal(part.version, info.content);
  text += part.chunk;
  parts++;
  if (part.done) { assert.equal(text.length, part.total); break; }
  assert.ok(part.chunk.length > 0 && parts < 200);
}
assert.deepEqual(JSON.parse(text), bundled, "从服务器下载的内容要和 client/data/content.json 一模一样");
console.log(`✓ 版本握手：服务器协议 ${info.protocol} / 旧安装包被拦下 / 内容 ${info.content} 分 ${parts} 块下载，${text.length} 字符，与安装包一致`);

assert.equal(qing.bad || mei.bad, undefined);
qing.socket.disconnect(false);
mei.socket.disconnect(false);
process.exit(0);
