// 架构层面的保证（不测玩法数值，测「东西坏了以后会怎样」和「两边对不对得上」）：
// 1) 版本握手与内容下发  2) 消息校验  3) 存档往返不变  4) 剧情改了以后旧存档还能打开
// 5) 规则出错时回滚到上一次存档  6) 一条人生线只有一个房间能写存档  7) 客户端和服务端手抄的常量没有走样
// 8) 内容的索引和从头扫一遍是同一个结果，Nakama 把全局对象冻住以后也建得起来
// 9) WORLD 的增量：新安装包并出来的和旧安装包收的整份一模一样
// 10) 2D 的图都带着导入设置，按有损 WebP 存（漏交的会悄悄按无损进安装包），也不 preload（那样一直占着显存）
import assert from "node:assert/strict";
import { createHash } from "node:crypto";
import { existsSync, readFileSync, readdirSync } from "node:fs";
import vm from "node:vm";
import { G, C, J, NAMES, SYSTEM_USER, fakeNakama, room, logger } from "./harness.mjs";

const repo = (p) => readFileSync(new URL("../../" + p, import.meta.url), "utf8");
const OP = G("OP");
const pa = { userId: "user-a", sessionId: "sa" };
const pb = { userId: "user-b", sessionId: "sb" };

/** 配对、进房、确认投胎，得到一个正在过日子的房间 */
function startedRoom() {
  const env = fakeNakama();
  const a = env.rpc("rpcLifelineCreate", "user-a", { name: "小青" });
  env.rpc("rpcLifelineJoin", "user-b", { code: a.code, name: "小梅" });
  const open = env.rpc("rpcLifelineOpen", "user-a", { lifelineId: a.lifelineId });
  const R = room(env.nk, open.matchId);
  R.join([pa, pb]);
  R.loop([R.msg(pa, OP.ROLL, { confirm: true }), R.msg(pb, OP.ROLL, { confirm: true })]);
  assert.equal(R.life().phase, "life");
  return { ...env, R, id: a.lifelineId, matchId: open.matchId };
}

/** 模拟服务器重启：房间全没了，存档里的 matchId 是陈旧的 */
function restart(env, id) {
  env.nk.matches.clear();
  env.record(id).matchClaimedAt = Date.now() - 60000;
}

// ---------- 1. 版本握手与内容下发 ----------
{
  const env = fakeNakama();
  const a = env.rpc("rpcLifelineCreate", "user-a", { name: "小青" });
  // 旧安装包（不带协议版本 = 0）：在门口就被拦下，拿到一句人话
  assert.throws(() => env.rpc("rpcLifelineOpen", "user-a", { lifelineId: a.lifelineId, protocol: 0 }), /太旧[\s\S]*CLIENT_TOO_OLD/);
  const waiting = env.rpc("rpcLifelineOpen", "user-a", { lifelineId: a.lifelineId });
  assert.equal(waiting.protocol, G("PROTOCOL_VERSION"), "等配对时也要报版本");
  assert.equal(waiting.content, C.version);
  env.rpc("rpcLifelineJoin", "user-b", { code: a.code, name: "小梅" });
  const open = env.rpc("rpcLifelineOpen", "user-b", { lifelineId: a.lifelineId });
  assert.ok(open.matchId && open.protocol === G("PROTOCOL_VERSION") && open.content === C.version);
  assert.ok(G("MIN_CLIENT_PROTOCOL") <= G("PROTOCOL_VERSION"));

  const info = env.rpc("rpcServerInfo", "user-a", {});
  assert.deepEqual(info, { protocol: G("PROTOCOL_VERSION"), minClientProtocol: G("MIN_CLIENT_PROTOCOL"), content: C.version, lifeVersion: G("LIFE_VERSION"), events: C.events.length });

  // 内容指纹就是内容本身的哈希：内容一样指纹就一样，改一个字就变
  const { version, ...body } = J(C);
  assert.equal(version, createHash("sha256").update(JSON.stringify(body)).digest("hex").slice(0, 12));
  const bundled = JSON.parse(repo("client/data/content.json"));
  assert.equal(bundled.version, C.version, "client/data/content.json 和服务端内容不是同一版，运行 npm run content");

  // 分块下载：拼起来就是服务器手里那一份
  let text = "", offset = 0, calls = 0;
  for (;;) {
    const part = env.rpc("rpcContentGet", "user-a", { offset });
    assert.equal(part.offset, offset);
    assert.equal(part.version, C.version);
    assert.ok(part.chunk.length > 0 && part.chunk.length <= G("CONTENT_CHUNK"));
    const last = part.chunk.charCodeAt(part.chunk.length - 1);
    assert.ok(!(last >= 0xd800 && last <= 0xdbff), "不能把一个字拆成两半");
    text += part.chunk;
    offset += part.chunk.length;
    assert.ok(++calls < 100); // 内容约 260 万字符；客户端最多取 200 块
    if (part.done) { assert.equal(text.length, part.total); break; }
  }
  assert.deepEqual(JSON.parse(text), bundled, "下载到的内容要和安装包里带的那份一模一样");
  assert.equal(env.rpc("rpcContentGet", "user-a", { offset: 1e9 }).chunk, "", "越界的 offset 回空块，不报错");
  console.log(`✓ 版本握手：旧安装包被拦下并提示 / 回复带协议版本和内容指纹 / 内容指纹 = 内容哈希 / 内容分 ${calls} 块下载后与安装包一致`);
}

// ---------- 2. 消息校验：坏消息只换来一个 ERROR，房间不能倒 ----------
{
  const { R } = startedRoom();
  const raw = (p, op, text) => ({ sender: p, opCode: op, data: new TextEncoder().encode(text) });
  const bad = [
    raw(pa, OP.PING, "null"), raw(pa, OP.PING, "5"), raw(pa, OP.MOVE, "[1,2]"), raw(pa, OP.CHOOSE, '"x"'),
    raw(pa, OP.ACT, "{oops"), raw(pa, 99, "{}"), raw(pa, OP.SNAPSHOT, "{}"),
  ];
  const before = R.to(pa, OP.ERROR).length;
  for (const m of bad) assert.equal(R.loop([m]), true, "坏消息不能让房间关掉");
  assert.equal(R.to(pa, OP.ERROR).length - before, bad.length, "每条坏消息都回一个 ERROR");
  assert.ok(R.sent.filter((m) => m.op === OP.ERROR).every((m) => m.to && m.to[0] === "sa"), "ERROR 只回给发的人");
  // 字段类型不对（不是崩，是被规则拒绝）
  R.loop([R.msg(pa, OP.MOVE, { x: "abc", y: null, seq: {} }), R.msg(pa, OP.ACT, { spot: 123 }), R.msg(pa, OP.CHOOSE, {})]);
  assert.equal(R.loop(), true);
  assert.equal(R.loop([R.msg(pa, OP.PING, { t: 7 })]), true);
  assert.equal(R.to(pa, OP.PONG).at(-1).data.t, 7, "正常消息照常处理");
  console.log("✓ 消息校验：null / 数字 / 数组 / 字符串 / 坏 JSON / 未知消息号 / 服务端专用消息号 都只回 ERROR，房间照常");
}

// ---------- 3. 存档往返不变：存档就是全部状态 ----------
// 同一个种子的人生，中途随时「存档 → 读档」（JSON 往返），结果必须和一口气跑完的一模一样。
// 哪天有人把状态放到 LifeState 外面（模块级变量、闭包、没进存档的字段），这里会第一时间挂掉。
{
  const pick = (s, role, eventId) => {
    const ev = G("lifeFindEvent")(C, eventId);
    const h = createHash("md5").update(`${eventId}/${role}/${s.turn}`).digest();
    // 关口上够不着的路选不了，只在走得通的里面挑
    const swing = (s.world.event.swing && s.world.event.swing[role]) || 0;
    const open = G("lifeGated")(ev) ? ev.options.filter((o) => !G("lifeOptionLock")(ev, o, s.persons[role], swing, G("lifePairBond")(s, role))) : ev.options;
    return open[h[0] % open.length].id;
  };
  const live = (seed, reloadEvery) => {
    let s = G("lifeCreate")(seed, C);
    G("lifeConfirm")(s, C, "qing", NAMES);
    G("lifeConfirm")(s, C, "mei", NAMES);
    for (let tick = 1; s.phase !== "ended"; tick++) {
      G("worldAdvance")(s, C, 0.1, { qing: false, mei: false });
      if (s.world && s.world.event) {
        const pe = s.world.event;
        for (const r of pe.roles) {
          if (s.world.event !== pe) break;
          if (!pe.choices[r]) assert.equal(G("worldChoose")(s, C, r, pick(s, r, pe.eventId), false).error, null);
        }
      }
      if (reloadEvery && tick % reloadEvery === 0) s = J(s);
      assert.ok(tick < 400000, "人生没有结束");
    }
    return s;
  };
  let reloads = 0;
  for (const seed of [3, 11, 20261110]) {
    const straight = live(seed, 0);
    for (const every of [7, 997]) {
      const reloaded = live(seed, every);
      assert.deepEqual(J(reloaded), J(straight), `种子 ${seed}：每 ${every} 跳读一次档，人生走样了`);
      reloads++;
    }
    assert.deepEqual(J(live(seed, 0)), J(straight), `种子 ${seed}：同一个种子跑两遍结果不同`);
  }
  console.log(`✓ 存档往返：3 条人生 × ${reloads / 3} 种读档节奏，和一口气跑完逐字段一致；同种子可复现`);
}

// ---------- 4. 剧情改了以后，旧存档还能打开 ----------
{
  // 4a. 纯函数：人生过到一半，把存档正指着的事件、行动从内容里删掉，修复后还能过完一生
  let fixedTotal = 0;
  for (let seed = 1; seed <= 12; seed++) {
    const s = G("lifeCreate")(seed, C);
    G("lifeConfirm")(s, C, "qing", NAMES);
    G("lifeConfirm")(s, C, "mei", NAMES);
    const stopAt = 5 + seed * 5; // 在不同的年纪动手
    let gone = null, C2 = C;
    for (let tick = 0; s.phase !== "ended"; tick++) {
      G("worldAdvance")(s, C2, 0.1, { qing: false, mei: false });
      // 等到「有事件卡着」的一跳再删内容，这样悬空引用最多：卡着的事件、今天剩下的命运、做到一半的行动
      if (!gone && s.turn >= stopAt && s.world && s.world.event) {
        const w = s.world;
        const ENGINE = ["eat", "eat_out", "sleep", "duty", "wash", "knock", "play_roof"]; // 引擎点名要用的行动，内容构建不许删（tools/build-content.mjs 的 ENGINE_ACTIONS）
        gone = new Set([w.fate.mirror, w.fate.qing, w.fate.mei, w.event.eventId].filter(Boolean));
        const busy = ["qing", "mei"].map((r) => w.actors[r] && w.actors[r].action).filter((x) => x && !ENGINE.includes(x));
        C2 = { ...C, version: "rewritten", events: C.events.filter((e) => !gone.has(e.id)), story: { ...C.story, events: C.story.events.filter((e) => !gone.has(e.id)) } };
        if (busy.length) {
          // 和内容构建保证的一样：点位上不留指向不存在行动的引用，一个行动都不剩的点位整个拿掉
          const spots = C.map.spots.map((sp) => ({ ...sp, actions: sp.actions.filter((x) => !busy.includes(x)) })).filter((sp) => sp.actions.length).map((sp) => ({ ...sp, action: sp.actions[0] }));
          C2.map = { ...C.map, actions: C.map.actions.filter((x) => !busy.includes(x.id)), spots };
        }
        assert.throws(() => { const t = J(s); G("worldChoose")(t, C2, t.world.event.roles[0], "x", true); }, /not found/, "不修复的话，规则代码一查这个事件就抛错");
        const notes = G("lifeRepair")(s, C2);
        assert.ok(notes.length >= 1, "应该报告摘掉了什么");
        assert.equal(s.world.event, null);
        assert.equal(s.contentVersion, "rewritten");
        assert.equal(G("lifeRepair")(s, C2).length, 0, "修过一次就干净了");
        fixedTotal += notes.length;
      }
      if (s.world && s.world.event) {
        const pe = s.world.event;
        for (const r of pe.roles) G("worldChoose")(s, C2, r, G("lifeShadowChoose")(s, C2, r, pe.eventId), true);
      }
      assert.ok(tick < 400000);
    }
    assert.ok(gone, `种子 ${seed}：没等到可以动手的时机`);
    assert.equal(s.log.at(-1).kind, "end");
  }

  // 4b. 抽卡阶段：抽到的人家被删了，替他重抽，不扣次数
  {
    const s = G("lifeCreate")(5, C);
    const lost = s.rolls.qing.familyId, left = s.rolls.qing.rerollsLeft;
    s.rolls.qing.confirmed = true;
    const C2 = { ...C, version: "x", families: C.families.filter((f) => f.id !== lost) };
    assert.ok(G("lifeRepair")(s, C2).some((n) => n.includes(lost)));
    assert.ok(C2.families.some((f) => f.id === s.rolls.qing.familyId) && s.rolls.qing.familyId !== s.rolls.mei.familyId);
    assert.equal(s.rolls.qing.rerollsLeft, left);
    assert.equal(s.rolls.qing.confirmed, false, "换了人家要重新确认");
  }

  // 4c. 走真实路径：存档里留着悬空引用，服务器重启后 lifeline_open 照样能拉起房间
  {
    const env = startedRoom();
    env.R.leave([pb]); // 存档
    restart(env, env.id);
    const saved = env.record(env.id).life;
    saved.version = 2; // 旧结构
    delete saved.contentVersion;
    saved.world.fate = { mirror: "ghost_mirror", qing: "ghost_solo", mei: null };
    saved.world.event = { eventId: "ghost_event", kind: "solo", roles: ["qing"], choices: {}, shadow: [] };
    Object.assign(saved.world.actors.mei, { action: "ghost_action", spot: "ghost_spot", until: 600, x: 99999, y: -5 });
    saved.persons.qing.familyId = "ghost_family";
    logger.lines.length = 0;
    const open = env.rpc("rpcLifelineOpen", "user-a", { lifelineId: env.id });
    const R2 = room(env.nk, open.matchId);
    R2.join([{ userId: "user-a", sessionId: "sa2" }]);
    const life = R2.life();
    assert.equal(life.version, G("LIFE_VERSION"));
    assert.equal(life.contentVersion, C.version);
    assert.deepEqual(J(life.world.fate), { mirror: null, qing: null, mei: null, milestone: null });
    assert.equal(life.world.event, null);
    assert.equal(life.world.actors.mei.action, null);
    assert.ok(life.world.actors.mei.x <= C.map.size[0] && life.world.actors.mei.y >= 0);
    assert.ok(logger.lines.some(([lv, t]) => lv === "info" && t.includes("ghost_event")), "修了什么要写进服务器日志");
    // 去吃饭：结算时要查家境，查不到的人家按普通家境算，不能崩
    const table = C.map.spots.find((sp) => sp.action === "eat" && C.map.zones.find((z) => z.id === sp.zone).owner === "qing");
    Object.assign(life.world.actors.qing, { x: table.at[0], y: table.at[1] });
    life.persons.qing.needs.hunger = 10;
    R2.loop([R2.msg({ userId: "user-a", sessionId: "sa2" }, OP.ACT, { spot: table.id })]);
    assert.ok(R2.life().persons.qing.needs.hunger > 10, "饭吃上了（顺手的事当场吃完）"); // 房间每一跳换一份普通对象（roomPlain），拿新的看
    for (let i = 0; i < 3000; i++) assert.equal(R2.loop(), true, "修复后的房间要能一直跑下去");
    assert.equal(env.record(env.id).life.version, G("LIFE_VERSION"), "升级后的结构写回了存档");

    // 存档比服务器还新（服务器被回滚了）：不硬读，把原因说清楚
    R2.leave([{ userId: "user-a", sessionId: "sa2" }]);
    restart(env, env.id);
    env.record(env.id).life.version = 99;
    assert.throws(() => env.rpc("rpcLifelineOpen", "user-a", { lifelineId: env.id }), /暂时打不开[\s\S]*存档版本 99/);
    assert.equal(env.record(env.id).life.version, 99, "打不开的存档不能被改写");
  }

  // 4d. 欠着的话里有空位（11-28 真机：旧服务器在 Goja 宿主对象上 splice 回过的话，存档里留下 owed.qing = [null]，
  // 下一个快照崩、房间出错，lifeline_open 每回都在 duetRepair 上抛，这条线再也打不开）：照样拉得起来、空位放下、过得下去
  {
    const env = startedRoom();
    env.R.leave([pa, pb]);
    restart(env, env.id);
    const saved = env.record(env.id).life;
    const real = { turn: saved.turn, age: 3, label: "3 岁 · 立春", eventId: "s1_door", shadow: "knock", partner: "candy", guess: null, outcome: "miss" };
    saved.duet = { know: { qing: [0, 0], mei: [0, 0] }, like: { qing: [0, 1], mei: [0, 0] }, owed: { qing: [null, real], mei: [null] }, epitaph: [] };
    logger.lines.length = 0;
    const open = env.rpc("rpcLifelineOpen", "user-a", { lifelineId: env.id });
    const R3 = room(env.nk, open.matchId);
    const sa3 = { userId: "user-a", sessionId: "sa3" };
    R3.join([sa3]);
    assert.deepEqual(J(R3.life().duet.owed), { qing: [real], mei: [] }, "空位放下，真的那句还欠着");
    assert.ok(logger.lines.some(([lv, t]) => lv === "info" && t.includes("空的")), "放下空位要写进服务器日志");
    const snap = R3.to(sa3, OP.SNAPSHOT).at(-1).data;
    assert.equal(snap.life.duet.owed.qing.length, 1, "快照里照样有那句欠着的话");
    R3.loop([R3.msg(sa3, OP.ECHO, { turn: real.turn, optionId: "candy" })]);
    assert.deepEqual(J(R3.life().duet.owed.qing), [], "回完话拿掉，不留空位");
    for (let i = 0; i < 2000; i++) assert.equal(R3.loop(), true, "回完话的房间要能一直跑下去");
  }
  // 真 Nakama 上局面是 goja 宿主对象（Go 的 map / slice）：同一跳里整条赋进去的数组读回来是值拷贝，push 丢、splice 留空位
  // （11-28：投胎 14 个标记剩 5 个、每世第一封信丢、owed=[null] 房间崩）。Node 里测不出来，所以规矩改成「进门先换成普通对象」：
  // 每个房间回调第一句 state = roomPlain(state)，读存档 loadLifelineVersioned 整份拷（meta 的只看 matchId/版本号）。
  // 长卷 life.log 留着宿主数组（太大，每跳拷不起）：只许往后 push，不许整条换、不许原地缩短。真 goja 对照整局见 tools/goja/
  {
    const main = ["main", "store", "rpc", "room_view", "room"].map((f) => repo(`server/src/${f}.ts`)).join("\n"); // 碰 Nakama 的五个壳文件
    const handlers = [...main.matchAll(/var (match\w+): nkruntime\.Match\w+Function<LifelineMatch> = function \(([^)]*)\) \{\n([^\n]*)/g)];
    assert.ok(handlers.length >= 6, `找得到房间回调（${handlers.map((h) => h[1])}）`);
    for (const h of handlers) {
      if (!/\bstate\b/.test(h[2])) continue; // matchInit 没有交进来的局面
      assert.match(h[3], /^\s*state = roomPlain\(state\);/, `${h[1]} 第一句要把宿主对象换成普通对象：state = roomPlain(state)`);
    }
    const metas = [...main.matchAll(/loadLifelineVersioned\([^)]*, true\)/g)].length;
    assert.equal(metas, 2, "只有存档冲突和记一笔出错（只看 matchId、版本号、改几个数）可以不拷存档");
    const bad = [];
    for (const f of readdirSync(new URL("../src/", import.meta.url))) {
      if (!f.endsWith(".ts") || f.endsWith(".generated.ts")) continue;
      const src = repo("server/src/" + f);
      for (const m of src.matchAll(/\.log(\s*=[^=]|\.(splice|shift|pop|unshift)\(|\.length\s*[-+]?=[^=])/g)) {
        const line = src.slice(src.lastIndexOf("\n", m.index) + 1, src.indexOf("\n", m.index));
        if (/\bview\.log\s*=/.test(line)) continue; // 快照里拼给客户端的那份
        bad.push(`${f}: ${line.trim()}`);
      }
    }
    assert.deepEqual(bad, [], "长卷 life.log 是宿主数组：只许往后 push，别整条换、别原地缩短");
    // roomPlain 拷出来的东西除了长卷，和交进来的那份不共用任何对象
    const st = { record: { life: { log: [{ a: [1] }], persons: { qing: { flags: ["x"] } } }, members: { qing: "u" } }, pals: { mei: { todo: [1] } }, presences: {} };
    const out = G("roomPlain")(st);
    assert.equal(out.record.life.log, st.record.life.log, "长卷原样留着");
    const seen = new Set();
    (function walk(x) { if (x && typeof x === "object" && x !== st.record.life.log) { seen.add(x); for (const k in x) walk(x[k]); } })(st);
    (function walk(x) { if (x && typeof x === "object" && x !== out.record.life.log) { assert.ok(!seen.has(x), "拷出来的局面不和宿主那份共用对象"); for (const k in x) walk(x[k]); } })(out);
    assert.deepEqual(J(out), J(st), "拷出来的和原来的一样");
  }
  console.log(`✓ 内容变更：12 条人生中途删掉正在用的事件/行动（共摘掉 ${fixedTotal} 处悬空引用）仍过完一生 / 抽卡阶段重抽 / v2 存档升级 / 悬空引用经 lifeline_open 自动修复并记日志 / 未来版本存档拒绝打开`);
}

// ---------- 5. 规则出错：回滚到上一次存档，而不是带着改了一半的状态继续 ----------
{
  const env = startedRoom();
  const { R } = env;
  for (let i = 0; i < 20; i++) R.loop();
  R.leave([pb]); // 存档点
  R.join([pb]);
  const savedMinute = env.record(env.id).life.world.minute;
  // 钟只在两个人都定了以后走：两个人这一段都歇着
  R.life().world.fate = { mirror: null, qing: null, mei: null, milestone: null };
  R.life().world.event = null;
  R.loop([R.msg(pa, OP.PASS, {}), R.msg(pb, OP.PASS, {})]);
  for (let i = 0; i < 5; i++) R.loop();
  assert.ok(R.life().world.minute > savedMinute);
  // 模拟一个规则 bug：内存里的状态坏了（存档里是好的）
  R.life().world.fate.qing = "ghost_event_from_a_bug";
  logger.lines.length = 0;
  assert.equal(R.loop(), false, "出错的房间要关掉");
  const rec = env.record(env.id);
  assert.equal(rec.matchId, null, "清掉 matchId，重连时马上能拉起新房间");
  assert.equal(rec.faults, 1);
  assert.match(rec.lastFault, /ghost_event_from_a_bug/);
  assert.equal(rec.life.world.minute, savedMinute, "存档停在出错前的存档点");
  assert.ok(!JSON.stringify(rec.life).includes("ghost_event_from_a_bug"), "坏状态不能进存档");
  const told = R.sent.filter((m) => m.op === OP.ERROR && m.data.fault).at(-1);
  assert.ok(told && told.to === null, "两个人都要被告知");
  assert.ok(logger.lines.some(([lv, t]) => lv === "error" && t.includes("room fault") && t.includes(env.id)), "日志里要有人生线 id 和现场");
  // 客户端自动重连：从存档重新拉起，接着过
  const again = env.rpc("rpcLifelineOpen", "user-a", { lifelineId: env.id });
  assert.notEqual(again.matchId, env.matchId);
  const R2 = room(env.nk, again.matchId);
  R2.join([pa, pb]);
  R2.life().world.fate = { mirror: null, qing: null, mei: null, milestone: null };
  R2.life().world.event = null;
  assert.equal(R2.loop([R2.msg(pa, OP.PASS, {}), R2.msg(pb, OP.PASS, {})]), true);
  for (let i = 0; i < 100; i++) assert.equal(R2.loop(), true);
  assert.ok(R2.life().world.minute > savedMinute || R2.life().turn > 0);
  console.log("✓ 出错回滚：房间关闭 / 存档停在上一个存档点且不含坏状态 / 记下次数和原因 / 通知两人 / 日志带现场 / 重连后从存档接着过");
}

// ---------- 6. 一条人生线只有一个房间能写存档 ----------
{
  const env = startedRoom();
  const { R, nk } = env;
  const key = { collection: "lifelines", key: env.id, userId: SYSTEM_USER };
  // 6a. 存档被动过但还是这个房间的（比如在 Nakama 控制台里手动保存）：以房间里的为准
  nk.storageWrite([{ ...key, value: J(env.record(env.id)) }]);
  for (let i = 0; i < 10; i++) R.loop();
  R.leave([pb]);
  assert.equal(R.state.superseded, false);
  assert.equal(env.record(env.id).life.world.minute, R.life().world.minute, "还是自己的房间：照常存上");
  R.join([pb]);
  // 6b. 另一个房间接管了这条人生线，而且已经往前过了
  const theirs = J(env.record(env.id));
  theirs.matchId = "another-room.node";
  theirs.life.turn = 41;
  nk.storageWrite([{ ...key, value: theirs }]);
  R.leave([pb]); // 这个房间想存档
  assert.equal(R.state.superseded, true);
  assert.equal(env.record(env.id).matchId, "another-room.node");
  assert.equal(env.record(env.id).life.turn, 41, "不能把对方的进度盖回去");
  assert.equal(R.loop(), false, "被接管的房间下一跳就退场");
  assert.equal(env.record(env.id).life.turn, 41, "退场时也不写");
  assert.equal(env.record(env.id).matchId, "another-room.node");
  console.log("✓ 单写者：存档带版本号条件写入 / 手动改过的存档以房间为准 / 被别的房间接管后不再写、自动退场");
}

// ---------- 7. 契约：客户端和服务端各抄了一份的东西没有走样 ----------
{
  // 消息号、通知码、协议版本
  const gd = repo("client/scripts/net/protocol.gd");
  const consts = Object.fromEntries([...gd.matchAll(/^const (\w+) := (-?\d+)/gm)].map((m) => [m[1], Number(m[2])]));
  for (const [name, code] of Object.entries(J(OP))) assert.equal(consts[name], code, `protocol.gd 的 ${name} 应为 ${code}（main.ts 的 OP）`);
  const extra = Object.keys(consts).filter((k) => !(k in OP) && !["NOTIFY_PARTNER_JOINED", "NOTIFY_PARTNER_ONLINE", "VERSION", "MIN_SERVER", "LEGACY_SINCE", "MENU_SINCE", "WORLD_DELTA_SINCE", "TANDEM_SINCE", "EMOTE_SINCE"].includes(k));
  assert.deepEqual(extra, [], "protocol.gd 里有服务端没有的消息号");
  assert.equal(consts.NOTIFY_PARTNER_JOINED, G("NOTIFY_PARTNER_JOINED"));
  assert.equal(consts.NOTIFY_PARTNER_ONLINE, G("NOTIFY_PARTNER_ONLINE"));
  assert.equal(consts.VERSION, G("PROTOCOL_VERSION"), "protocol.gd 的 VERSION 要和 main.ts 的 PROTOCOL_VERSION 一起改");
  assert.ok(consts.MIN_SERVER <= G("PROTOCOL_VERSION"), "仓库里的客户端连不上仓库里的服务端");
  assert.ok(G("MIN_CLIENT_PROTOCOL") <= consts.VERSION, "仓库里的服务端不让仓库里的客户端进");
  assert.ok(consts.LEGACY_SINCE <= G("PROTOCOL_VERSION"), "传承是协议 3 加的：比它旧的服务器和安装包都不懂「再来一世」");
  assert.equal(consts.MENU_SINCE, G("MENU_SINCE_PROTOCOL"), "protocol.gd 的 MENU_SINCE 要和 main.ts 的 MENU_SINCE_PROTOCOL 是同一个数");
  assert.equal(consts.EMOTE_SINCE, G("EMOTE_SINCE_PROTOCOL"), "打招呼的协议门槛要一致");
  assert.equal(consts.TANDEM_SINCE, G("TANDEM_SINCE_PROTOCOL"), "protocol.gd 的 TANDEM_SINCE 要和 main.ts 的 TANDEM_SINCE_PROTOCOL 是同一个数");
  assert.equal(consts.LEGACY_SINCE, G("LEGACY_SINCE_PROTOCOL"), "protocol.gd 的 LEGACY_SINCE 要和 main.ts 的 LEGACY_SINCE_PROTOCOL 是同一个数");
  assert.equal(consts.WORLD_DELTA_SINCE, G("WORLD_DELTA_SINCE_PROTOCOL"), "protocol.gd 的 WORLD_DELTA_SINCE 要和 main.ts 的 WORLD_DELTA_SINCE_PROTOCOL 是同一个数");
  // 测试机器人用的消息号
  const bot = repo("server/test/e2e.mjs").match(/const OP = (\{[^}]+\})/);
  assert.deepEqual(new Function(`return ${bot[1]}`)(), J(OP), "server/test/e2e.mjs 的 OP 和 main.ts 不一致");
  assert.equal(Number(repo("server/test/e2e.mjs").match(/const PROTOCOL = (\d+)/)[1]), G("PROTOCOL_VERSION"), "server/test/e2e.mjs 的 PROTOCOL 和 main.ts 不一致");

  // 回合 → 年龄阶段（客户端只用来显示和换角色外观）
  const lt = repo("client/scripts/ui/life_time.gd");
  const stages = [...lt.matchAll(/\{"stage": "(\w+)", "from_age": (\d+), "tpy": ([\d. /]+), "years": (\d+)\}/g)]
    .map((m) => ({ stage: m[1], fromAge: Number(m[2]), turnsPerYear: new Function(`return ${m[3]}`)(), years: Number(m[4]) }));
  assert.deepEqual(stages, J(G("STAGE_TABLE")), "life_time.gd 的 STAGES 和 sim.ts 的 STAGE_TABLE 不一致");

  // 走动：客户端必须比服务器的限速慢一点、够得着的范围小一点，否则会被服务器拽回去 / 点了没反应
  const num = (file, name) => {
    const m = repo(file).match(new RegExp(`^const ${name} := ([\\d.]+)`, "m"));
    assert.ok(m, `${file} 里找不到 const ${name}（改名了的话，把这条契约也改过来）`);
    return Number(m[1]);
  };
  assert.ok(num("client/scripts/world/actor.gd", "WALK_SPEED") < G("WALK_SPEED"), "客户端走得比服务器限速还快");
  assert.ok(num("client/scripts/world/world_view.gd", "SPOT_RADIUS") < G("SPOT_RADIUS"), "客户端的互动范围比服务器的大");
  assert.equal(num("client/scripts/world/world_view.gd", "TICK_RATE"), G("TICK_RATE"), "客户端按错误的 tick 频率插值");
  // 一天五段：客户端拿它判断钟点开不开、日历牌上写哪一段
  const slots = repo("client/scripts/world/world_view.gd").match(/^const SLOTS := (\[.+\])$/m);
  assert.ok(slots, "world_view.gd 里找不到 const SLOTS");
  assert.deepEqual(JSON.parse(slots[1]), J(G("SLOTS")), "world_view.gd 的 SLOTS 和 world.ts 的 SLOTS 不一致");
  console.log(`✓ 契约：${Object.keys(OP).length} 个消息号 / 通知码 / 协议版本 / 测试机器人消息号 / 年龄阶段表 / 走动限速与互动范围 / tick 频率 / 一天五段 两边一致`);
}

// ---------- 8. 内容的索引：和从头扫一遍是同一个结果；全局对象冻住以后也建得起来 ----------
// 索引（sim.ts 的 lifeIndex、world.ts 的 worldGatedActions）只记内容，不记局面：局面还是全在存档里（第 3 节）。
{
  const scan = (c, id) => c.events.find((e) => e.id === id) || c.story.events.find((e) => e.id === id) || null;
  const ids = [...new Set([...C.events, ...C.story.events].map((e) => e.id))];
  for (const id of ids) {
    assert.equal(G("lifeFindEvent")(C, id), scan(C, id), `lifeFindEvent ${id}`);
    assert.equal(G("lifeHasEvent")(C, id), true);
    assert.equal(G("lifeFindEventOrNull")(C, id), C.events.find((e) => e.id === id) || null, `lifeFindEventOrNull ${id}`);
    assert.equal(G("storyFindEvent")(C, id), C.story.events.find((e) => e.id === id) || null, `storyFindEvent ${id}`);
  }
  for (const id of ["no_such_event", "constructor", "__proto__", "toString"]) {
    assert.throws(() => G("lifeFindEvent")(C, id), /not found/);
    assert.equal(G("lifeHasEvent")(C, id), false);
    assert.equal(G("lifeFindEventOrNull")(C, id), null);
    assert.equal(G("storyFindEvent")(C, id), null);
  }
  assert.equal(G("lifeHasEvent")(C, null), false);
  const ix = G("lifeIndex")(C);
  assert.deepEqual(ix.milestones.map((e) => e.id), C.events.filter((e) => e.kind === "milestone").map((e) => e.id), "关口单子的顺序和 events 里一样");
  assert.deepEqual(ix.kidGates.map((e) => e.id), C.events.filter((e) => G("kidIsGate")(e)).map((e) => e.id));
  for (let age = 0; age <= 80; age++) assert.equal(G("lifeMilestoneAt")(C, age), C.events.find((e) => e.kind === "milestone" && e.age === age) || null, `lifeMilestoneAt ${age}`);
  assert.deepEqual(G("worldGatedActions")(C).map((a) => a.id), C.map.actions.filter((a) => a.requires && (a.requires.flags || a.requires.notFlags)).map((a) => a.id));

  // 换了一份内容（单测、调试服务器热换）：照新的那份来，换回去还是原来的
  const gate = C.events.find((e) => e.kind === "milestone" && typeof e.age === "number");
  const c2 = J(C);
  c2.events = c2.events.filter((e) => e.id !== gate.id);
  c2.story.events = c2.story.events.slice(1);
  c2.map.actions = c2.map.actions.filter((a) => !(a.requires && a.requires.flags));
  assert.equal(G("lifeHasEvent")(c2, gate.id), false);
  assert.equal(G("lifeMilestoneAt")(c2, gate.age), c2.events.find((e) => e.kind === "milestone" && e.age === gate.age) || null);
  assert.equal(G("storyFindEvent")(c2, C.story.events[0].id), null);
  assert.equal(G("lifeFindEvent")(c2, c2.events[0].id), c2.events[0], "找到的是新那份里的那一件");
  assert.ok(G("worldGatedActions")(c2).length < G("worldGatedActions")(C).length);
  assert.equal(G("lifeFindEvent")(C, gate.id), gate);
  assert.equal(G("lifeMilestoneAt")(C, gate.age), C.events.find((e) => e.kind === "milestone" && e.age === gate.age));
  // 同一条数组往后添了一件：长短变了就重建
  c2.events.push({ ...J(gate), id: "gate_added_later", age: 99 });
  assert.equal(G("lifeFindEvent")(c2, "gate_added_later"), c2.events[c2.events.length - 1]);
  assert.equal(G("lifeMilestoneAt")(c2, 99), c2.events[c2.events.length - 1]);

  // 真 Nakama 每个虚拟机起来以后把全局变量拿着的对象、数组都冻住（runtime_javascript.go 的 freezeGlobalObject，抄在下面），代码又是严格模式：
  // 往那些对象上加属性、往那些数组里 push 会抛 TypeError（变量本身重新赋值不抛）。索引记在闭包里，冻住以后头一回用才建，也得建得起来；过几天日子不许抛错。
  const ctx = vm.createContext({});
  vm.runInContext("var console = { log: function () {}, warn: function () {}, error: function () {} };", ctx);
  vm.runInContext(readFileSync(new URL("../build/index.js", import.meta.url), "utf8"), ctx);
  vm.runInContext(`
for (const k of Reflect.ownKeys(globalThis)) {
    const v = globalThis[k];
    if (v && v !== globalThis) { // Node 的 vm 不让冻全局对象本身，这里只冻它上面挂的每一样（goja 里连它一起冻）
        Object.freeze(v);
        v.prototype && Object.freeze(v.prototype);
        v.__proto__ && Object.freeze(v.__proto__);
    }
}`, ctx);
  const F = (name) => vm.runInContext(name, ctx);
  const FC = F("CONTENT");
  assert.ok(Object.isFrozen(FC) && Object.isFrozen(F("lifeIndex")), "全局对象没冻上，这一条白测");
  const s = F("lifeCreate")(7, FC);
  for (const r of ["qing", "mei"]) F("lifeConfirm")(s, FC, r, NAMES);
  for (let tick = 1; s.turn < 3; tick++) {
    F("worldAdvance")(s, FC, 0.1, { qing: false, mei: false });
    if (s.world && s.world.event) {
      const pe = s.world.event;
      for (const r of pe.roles) {
        if (s.world.event !== pe) break;
        if (pe.choices[r]) continue;
        const ev = F("lifeFindEvent")(FC, pe.eventId);
        const swing = (pe.swing && pe.swing[r]) || 0;
        const open = F("lifeGated")(ev) ? ev.options.filter((o) => !F("lifeOptionLock")(ev, o, s.persons[r], swing, F("lifePairBond")(s, r))) : ev.options;
        assert.equal(F("worldChoose")(s, FC, r, open[0].id, false).error, null);
      }
    }
    if (tick % 50 === 0) for (const r of ["qing", "mei"]) F("lifeGoal")(s, FC, r);
    assert.ok(tick < 100000, "冻住全局对象以后三天没过完");
  }
  assert.equal(F("lifeFindEvent")(FC, gate.id).id, gate.id);
  assert.equal(F("kidGateToday")(s, FC), null);
  assert.ok(F("worldGatedActions")(FC).length > 0);
  console.log(`✓ 内容的索引：${ids.length} 件事按 id 找 / ${ix.milestones.length} 道关口 / ${G("worldGatedActions")(C).length} 件带门槛的行动和从头扫一样；换内容跟着换；全局对象冻住也建得起来`);
}

// ---------- 9. WORLD 的增量：认增量的安装包并出来的，和旧安装包回回收的整份一模一样 ----------
{
  const env = fakeNakama();
  const a = env.rpc("rpcLifelineCreate", "user-a", { name: "小青" });
  env.rpc("rpcLifelineJoin", "user-b", { code: a.code, name: "小梅" });
  const open = env.rpc("rpcLifelineOpen", "user-a", { lifelineId: a.lifelineId });
  const R = room(env.nk, open.matchId);
  const SINCE = G("WORLD_DELTA_SINCE_PROTOCOL"), EVERY = G("WORLD_KEYFRAME_EVERY");
  const NEW = { protocol: String(SINCE) }, OLD = { protocol: String(SINCE - 1) };
  const enter = (p, meta) => { assert.equal(R.attempt(p, meta).accept, true); R.join([p]); };
  enter(pa, NEW);
  enter(pb, OLD);
  R.loop([R.msg(pa, OP.ROLL, { confirm: true }), R.msg(pb, OP.ROLL, { confirm: true })]);
  assert.equal(R.life().phase, "life");
  let seq = 0;
  const run = (n) => {
    for (let i = 0; i < n; i++) {
      const me = R.life().world.actors.qing;
      R.loop(i % 9 === 0 ? [R.msg(pa, OP.MOVE, { x: me.x + 12, y: me.y, seq: ++seq })] : []);
    }
  };
  const worlds = (sid) => R.sent.filter((x) => x.op === OP.WORLD && x.to && x.to.includes(sid));
  /** 像安装包那样并：带 dl 的并到手里那份上，不带的换掉 */
  const merge = (list) => {
    let cur = null;
    return list.map((x) => {
      if (x.data.dl) { assert.ok(cur, "头一条就是增量"); cur = { ...cur, ...x.data }; delete cur.dl; } else cur = x.data;
      return cur;
    });
  };
  run(600);
  assert.equal(R.sent.filter((x) => x.op === OP.WORLD && x.to === null).length, 0, "一新一旧：各发各的，没有不分人的 WORLD");
  const toA = worlds(pa.sessionId), toB = worlds(pb.sessionId);
  assert.ok(toA.length === toB.length && toA.length >= 290, `两边收到的 WORLD 一样多：${toA.length} / ${toB.length}`);
  assert.ok(toB.every((x) => !("dl" in x.data)), "旧安装包回回整份，不带 dl");
  assert.ok(!toA[0].data.dl, "新安装包头一条是整份");
  assert.deepEqual(merge(toA), toB.map((x) => x.data), "增量并出来的和整份不一样");
  const deltas = toA.filter((x) => x.data.dl);
  assert.ok(deltas.every((x) => typeof x.data.tick === "number"), "增量回回带 tick（客户端拿它对钟）");
  const gaps = toA.map((x, i) => (x.data.dl ? -1 : i)).filter((i) => i >= 0);
  assert.ok(gaps.every((v, i) => i === 0 || v - gaps[i - 1] === EVERY), `每 ${EVERY} 条一回整份：${gaps.slice(0, 6)}`);
  const bytes = (list) => list.reduce((n, x) => n + Buffer.byteLength(JSON.stringify(x.data)), 0);
  const ratio = bytes(toA) / bytes(toB);
  assert.ok(ratio < 0.4, `增量该省下一大半流量，现在是整份的 ${(ratio * 100).toFixed(0)}%`);
  // 青换了连接（切网络重连）：新连接头一条是整份
  const pa2 = { userId: "user-a", sessionId: "sa-again" };
  const before = R.sent.length;
  enter(pa2, NEW);
  run(12);
  const again = R.sent.slice(before).filter((x) => x.op === OP.WORLD && x.to && x.to.includes(pa2.sessionId));
  assert.ok(again.length >= 5 && !again[0].data.dl && again[1].data.dl, "重连以后头一条整份，接着又是增量");
  // 梅也换成新安装包：两个人收同一条增量，头一条整份
  const pb2 = { userId: "user-b", sessionId: "sb-again" };
  const mark = R.sent.length;
  enter(pb2, NEW);
  run(12);
  const both = R.sent.slice(mark).filter((x) => x.op === OP.WORLD);
  assert.ok(both.every((x) => x.to && x.to.length === 2) && !both[0].data.dl && both[1].data.dl, "两个新安装包：同一条发给两个人，有人进门后头一条整份");
  // 同一个连接出去又马上进来（两回广播之间）：光看连接认不出换过人，靠进门那一下记着发整份
  R.leave([pb2]);
  const back = R.sent.length;
  enter(pb2, NEW);
  run(6);
  const after = R.sent.slice(back).filter((x) => x.op === OP.WORLD);
  assert.ok(after.length >= 2 && !after[0].data.dl && after[1].data.dl, "同一个连接出去又进来：头一条还是整份");
  // 两个都是旧安装包：和原来一样，一条不分人的整份
  const env2 = fakeNakama();
  const a2 = env2.rpc("rpcLifelineCreate", "user-a", { name: "小青" });
  env2.rpc("rpcLifelineJoin", "user-b", { code: a2.code, name: "小梅" });
  const R2 = room(env2.nk, env2.rpc("rpcLifelineOpen", "user-a", { lifelineId: a2.lifelineId }).matchId);
  R2.join([pa, pb]);
  R2.loop([R2.msg(pa, OP.ROLL, { confirm: true }), R2.msg(pb, OP.ROLL, { confirm: true })]);
  for (let i = 0; i < 40; i++) R2.loop();
  const plain = R2.sent.filter((x) => x.op === OP.WORLD);
  assert.ok(plain.length >= 15 && plain.every((x) => x.to === null && !("dl" in x.data)), "旧安装包的房间：WORLD 照旧不分人、回回整份");
  console.log(`✓ WORLD 增量：${toA.length} 条里 ${deltas.length} 条只带变了的几栏，并出来和整份逐条一样；流量是整份的 ${(ratio * 100).toFixed(0)}%；重连、换新包头一条整份；旧包的房间照旧`);
}

// ---------- 10) 2D 的图带着导入设置 ----------
{
  const art = new URL("../../client/art/", import.meta.url);
  const pics = readdirSync(art, { recursive: true }).map(String).filter((f) => /\.(png|jpe?g|webp)$/.test(f));
  const bad = pics.filter((f) => {
    const at = new URL(f + ".import", art);
    return !existsSync(at) || !/^compress\/mode=1$/m.test(readFileSync(at, "utf8"));
  });
  assert.ok(pics.length > 200, "client/art 里的图应该找得到");
  assert.deepEqual(bad, [], "这些图没带 .import，或者没写 compress/mode=1（见 docs/STAGE3D.md「贴图」）");
  // 整屏的图写成 preload，脚本一读进来就占着显存，到关游戏才还（产房、门板六张占过近五十兆）
  const gd = new URL("../../client/scripts/", import.meta.url);
  const held = readdirSync(gd, { recursive: true }).map(String).filter((f) => f.endsWith(".gd") && /preload\("res:\/\/art\//.test(readFileSync(new URL(f, gd), "utf8")));
  assert.deepEqual(held, [], "这些脚本把 client/art 里的图写成了 preload：用到再 load");
  // 一模一样的图存两份，安装包就白大一份（主角五个岁数的虹膜这么存过五份）
  const home = new URL("../../client/", import.meta.url);
  const seen = new Map();
  for (const dir of ["art/", "art3d/humans/", "art3d/crowd/"]) {
    for (const f of readdirSync(new URL(dir, home), { recursive: true }).map(String).filter((f) => /\.(png|jpe?g|webp|glb)$/.test(f))) {
      const sum = createHash("sha1").update(readFileSync(new URL(dir + f, home))).digest("hex");
      seen.set(sum, [...(seen.get(sum) ?? []), dir + f]);
    }
  }
  assert.deepEqual([...seen.values()].filter((v) => v.length > 1), [], "这几份一模一样，留一份（虹膜叫 mei_iris、qing_iris、folk_iris，figure3d.gd 自己会找）");
  console.log(`✓ 2D 的 ${pics.length} 张图都带着导入设置，按有损 WebP 存；没有哪张图、哪个模型存了两份`);
}
