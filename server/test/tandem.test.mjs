// 「一二三」的测试：等 / 一人一头 / 数到三。规则见 src/tandem.ts，设计见 docs/DUET.md 第六节。
import assert from "node:assert/strict";
import { G, C, J, fakeNakama, room } from "./harness.mjs";

const RULES = C.duet.tandem, WAIT = C.duet.wait;
const tandems = C.events.filter((e) => e.tandem);
const ON = { qing: true, mei: true };
/** 房间里的对象是另一个虚拟机里造的：先过一遍 JSON 再比 */
const eq = (a, b, m) => assert.deepEqual(a === undefined ? a : J(a), b === undefined ? b : J(b), m);

/** 开一条人生，命运清空 */
function life(seed = 23, sync = 0) {
  const s = G("lifeCreate")(seed, C);
  G("lifeConfirm")(s, C, "qing", { qing: "小满", mei: "阿宁" });
  G("lifeConfirm")(s, C, "mei", { qing: "小满", mei: "阿宁" });
  s.world.fate = { mirror: null, qing: null, mei: null };
  s.world.done = C.events.filter((e) => e.cue).map((e) => e.id); // 走到哪儿都可能先碰上由头，这儿只看「一二三」
  s.bond.sync = sync;
  return s;
}
const stage = (s, eventId = "t_cabbage") => {
  s.world.event = { eventId, kind: "mirror", roles: ["qing", "mei"], choices: {}, shadow: [] };
  G("tandemStart")(s, C, s.world.event);
  return s.world.event;
};
/** 钟往前走 sec 秒（一跳 0.1 秒），返回这段时间里出的拍子和结算 */
function run(s, sec, online = ON, unhurried = null) {
  const beats = [], entries = [];
  for (let i = 0; i < Math.round(sec * 10); i++) {
    const t = G("worldAdvance")(s, C, 0.1, online, unhurried);
    beats.push(...(t.beats ?? []));
    entries.push(...t.entries);
    if (!s.world.event) break;
  }
  return { beats, entries };
}
const grip = (s, role, end) => G("tandemGrip")(s, C, role, end);
const tap = (s, role, ago = 0) => G("tandemTap")(s, C, role, ago);
/** 两个人各攥一头 */
function gripBoth(s, q = 0, m = 1) {
  grip(s, "qing", q);
  const out = grip(s, "mei", m);
  assert.equal(s.world.event.tandem.phase, "count");
  return out;
}
/** 两个人各数三下：青在 0 / beat / 2beat，梅的每一下晚 lag[i] 秒。返回最后一下的结果 */
function count(s, lag = [0, 0, 0], beat = 0.7) {
  let last = null;
  const t0 = s.world.event.tandem.clock;
  const plan = [];
  for (let i = 0; i < 3; i++) { plan.push({ r: "qing", at: i * beat }); plan.push({ r: "mei", at: i * beat + lag[i] }); }
  plan.sort((a, b) => a.at - b.at);
  for (const p of plan) {
    if (!s.world.event) break;
    const now = s.world.event.tandem.clock - t0;
    if (p.at > now) run(s, p.at - now);
    if (!s.world.event) break;
    // 钟一跳 0.1 秒：差的那一截用 ago 补回去（安装包报的时刻就是干这个的）
    last = tap(s, p.r, Math.max(0, s.world.event.tandem.clock - t0 - p.at));
  }
  return last;
}

// ---------- 0. 内容 ----------
{
  assert.ok(tandems.length >= 5, "至少五件要动手的事");
  const stages = new Set(tandems.map((e) => e.stage));
  for (const st of ["childhood", "teen", "young", "middle", "old"]) assert.ok(stages.has(st), `${st} 至少一件`);
  for (const ev of tandems) {
    assert.equal(ev.kind, "mirror");
    eq(ev.options.map((o) => o.id), ["on", "off"], `${ev.id} 折成 on / off 两项`);
    assert.ok(ev.resonance.on && ev.resonance.on.memory && ev.dissonance.text, `${ev.id} 齐了、没齐都有话`);
    assert.equal(ev.tandem.ends.length, 2);
    assert.equal((ev.catches ?? []).length, 0, `${ev.id} 不接「搭上了」`);
    assert.ok((ev.resonance.on.bond.sync ?? 0) >= (ev.resonance.on.bond.close ?? 0), `${ev.id}：数齐了长的是默契`);
  }
  assert.ok(RULES.tight < RULES.ok && RULES.tries >= 2);
  assert.equal(WAIT.secs.length, 3);
  console.log(`✓ 内容：${tandems.length} 件要动手的事，五个阶段都有；都折成 on / off`);
}

// ---------- 1. 一人一头 ----------
{
  const s = life();
  const pe = stage(s);
  assert.equal(pe.tandem.phase, "grip");
  eq(grip(s, "qing", 0).beats, [{ role: "qing", grip: 0 }]);
  // 梅也去攥头一头：被弹开，那一头还是青的
  const bump = grip(s, "mei", 0);
  eq(bump.beats, [{ bump: "mei", grip: 0 }]);
  assert.equal(pe.tandem.ends.mei, undefined);
  assert.equal(pe.tandem.phase, "grip");
  // 青松手、换到另一头
  grip(s, "qing", null);
  assert.equal(pe.tandem.ends.qing, undefined);
  grip(s, "qing", 1);
  // 没攥齐就点：不算
  tap(s, "qing");
  assert.equal(pe.tandem.taps.qing.length, 0);
  const done = grip(s, "mei", 0);
  assert.equal(pe.tandem.phase, "count");
  eq(done.beats.at(-1), { round: 1 });
  // 数起来以后手不松
  grip(s, "mei", null);
  assert.equal(pe.tandem.ends.mei, 0);
  // 给客户端看的那一层不带钟
  const v = G("tandemView")(C, pe);
  eq(v.ends, { qing: 1, mei: 0 });
  assert.equal(v.clock, undefined);
  assert.equal(v.tries, RULES.tries);
  console.log("✓ 一人一头：先到先得 / 攥到同一头被弹开 / 能松手换头 / 两头都有人才开始数 / 数起来不松手");
}

// ---------- 2. 一二三：齐了、分毫不差、数了几回才齐、没齐 ----------
{
  // 头一回就齐（差 200 毫秒）
  let s = life();
  stage(s); gripBoth(s);
  const sync0 = s.bond.sync, mem0 = s.memories.length, body0 = s.persons.qing.stats.body;
  let out = count(s, [0.4, 0.3, 0.2]);
  let e = out.entry;
  assert.ok(e && s.world.event === null, "数完就结");
  assert.equal(e.kind, "mirror");
  assert.equal(e.resonance, true);
  assert.equal(e.tandem.out, "together");
  assert.equal(e.tandem.round, 1);
  assert.ok(Math.abs(e.tandem.gap - 200) <= 2, `差 ${e.tandem.gap}`);
  eq(e.choices, { qing: "on", mei: "on" });
  assert.equal(e.duet.outcome, "res");
  assert.ok(e.text.startsWith("小满前头，阿宁后头"), e.text);
  assert.ok(!/[{}]/.test(e.text));
  assert.equal(s.memories.length, mem0 + 1);
  assert.equal(s.memories.at(-1).title, "手心的印");
  assert.ok(s.bond.sync > sync0);
  assert.ok(s.persons.qing.stats.body > body0, "数齐了两个人都长");
  assert.equal(s.log.at(-1), e);
  assert.ok(s.world.done.includes("t_cabbage"));
  assert.equal(G("lifeStats")(s).hits, 1, "计入默契率");

  // 攥的头换过来，名字跟着换
  s = life();
  stage(s); gripBoth(s, 1, 0);
  e = count(s, [0.1, 0.1, 0.1]).entry;
  assert.ok(e.text.startsWith("阿宁前头，小满后头"), e.text);
  eq(e.tandem.ends, { qing: 1, mei: 0 });

  // 分毫不差：比齐了多添一点默契、多一句话
  const a = life(), b = life();
  stage(a); gripBoth(a); const ea = count(a, [0.3, 0.2, 0.05]).entry;
  stage(b); gripBoth(b); const eb = count(b, [0.3, 0.2, 0.25]).entry;
  assert.equal(ea.tandem.out, "tight");
  assert.equal(eb.tandem.out, "together");
  eq(ea.tandem.lines, [RULES.lines.tight]);
  eq(eb.tandem.lines, []);
  assert.ok(a.bond.sync > b.bond.sync, "分毫不差多添一点默契");

  // 头一回没齐（差 500 毫秒），第二回齐了
  s = life();
  const pe = stage(s); gripBoth(s);
  out = count(s, [0.2, 0.4, 0.5]);
  assert.equal(out.entry, null);
  assert.equal(pe.tandem.round, 2);
  eq(pe.tandem.taps, { qing: [], mei: [] });
  assert.ok(Math.abs(pe.tandem.gaps[0] - 500) <= 2);
  assert.ok(out.beats.some((x) => x.miss !== undefined && x.round === 2), "没齐的那一回告诉两边");
  e = count(s, [0.2, 0.1, 0.1]).entry;
  assert.equal(e.tandem.out, "again");
  assert.equal(e.tandem.round, 2);
  assert.equal(e.resonance, true);
  assert.ok(e.text.startsWith("头一下筐歪了"), e.text);
  assert.equal(s.memories.at(-1).title, "滚出去的白菜");
  eq(e.tandem.lines, ["数到第二遍才齐。"]);

  // 没写 again 的事：数了几回才齐，用头一回齐了的那句
  s = life();
  stage(s, "t_desk"); gripBoth(s);
  count(s, [0, 0, 0.6]);
  e = count(s, [0, 0, 0.1]).entry;
  assert.equal(e.tandem.out, "again");
  assert.ok(e.text.includes("最后一排"), e.text);

  // 三回都没齐
  s = life();
  stage(s); gripBoth(s);
  const close0 = s.bond.close, mem1 = s.memories.length, body1 = s.persons.qing.stats.body;
  for (let i = 0; i < RULES.tries - 1; i++) assert.equal(count(s, [0, 0, 0.6]).entry, null);
  e = count(s, [0, 0, 0.6]).entry;
  assert.equal(e.tandem.out, "apart");
  assert.equal(e.resonance, false);
  assert.equal(e.duet.outcome, "miss");
  eq(e.choices, { qing: "off", mei: "off" });
  assert.equal(e.tandem.gaps.length, RULES.tries);
  assert.equal(s.memories.length, mem1, "没齐不留回忆");
  assert.equal(s.persons.qing.stats.body, body1, "没齐不长");
  assert.ok(s.bond.close >= close0);
  assert.ok(e.text.includes("白菜滚了一楼道"));
  assert.equal(G("lifeStats")(s).hits, 0);

  // 一个数完了，另一个迟迟不数：这一回算没齐（-1），接着下一回
  s = life();
  const pe2 = stage(s); gripBoth(s);
  tap(s, "qing"); run(s, 0.5); tap(s, "qing"); run(s, 0.5); tap(s, "qing");
  const late = run(s, G("TANDEM_ROUND_MAX") + 0.5);
  assert.equal(pe2.tandem.round, 2);
  eq(pe2.tandem.gaps, [-1]);
  assert.ok(late.beats.some((x) => x.miss === -1));

  // 连点（手抖）不算两下；第四下不算
  s = life();
  const pe3 = stage(s); gripBoth(s);
  tap(s, "qing"); tap(s, "qing");
  assert.equal(pe3.tandem.taps.qing.length, 1);
  run(s, 0.5); tap(s, "qing"); run(s, 0.5); tap(s, "qing"); run(s, 0.5); tap(s, "qing");
  assert.equal(pe3.tandem.taps.qing.length, 3);
  console.log("✓ 一二三：只比第三下 / 齐了、分毫不差、数了几回才齐、几回都没齐各有各的结算 / {a}{b} 按谁攥哪头填 / 计入默契率 / 一个不数这一回作废");
}

// ---------- 3. 时刻按安装包报的算，不被每秒十跳量成一格 ----------
{
  const s = life();
  const pe = stage(s); gripBoth(s);
  run(s, 1);
  tap(s, "qing", 0); tap(s, "mei", 0);
  run(s, 0.7);
  tap(s, "qing", 0); tap(s, "mei", 0);
  run(s, 0.7);
  // 同一跳里到的两下：一个报的是 80 毫秒以前，一个报的是 10 毫秒以前
  tap(s, "qing", 0.08);
  const e = tap(s, "mei", 0.01).entry;
  assert.equal(e.tandem.gap, 70);
  assert.equal(e.tandem.out, "tight");
  // 报得离谱的（往回太久）夹住
  const s2 = life();
  const pe2 = stage(s2); gripBoth(s2);
  run(s2, 3);
  tap(s2, "qing", 99);
  assert.ok(pe2.tandem.taps.qing[0] >= pe2.tandem.clock - G("TANDEM_MAX_AGO") - 1e-9);
  assert.ok(pe.tandem === undefined || true);
  console.log("✓ 时刻：同一跳里到的两下按各自报的时刻比（差 70 毫秒就是 70 毫秒）/ 离谱的夹住");
}

// ---------- 4. 对门不是人在数：服务器跟着数 ----------
{
  // 不在线的那个：影子接手，攥另一头，跟着人的拍子数
  const follow = (sync, seed) => {
    const s = life(seed, sync);
    const pe = stage(s);
    const online = { qing: true, mei: false };
    run(s, 0.2, online);
    assert.equal(pe.tandem.auto.mei, true);
    eq(pe.shadow, ["mei"]);
    grip(s, "qing", 0);
    const g = run(s, 1, online);
    eq(pe.tandem.ends, { qing: 0, mei: 1 }, "人攥了前头，影子攥后头");
    assert.ok(g.beats.some((b) => b.role === "mei" && b.grip === 1));
    assert.equal(pe.tandem.phase, "count");
    // 人数得很稳：一下 0.8 秒
    let entry = null;
    for (let round = 0; round < RULES.tries && !entry; round++) {
      for (let i = 0; i < 3 && !entry; i++) {
        entry = tap(s, "qing").entry;
        if (!entry) entry = run(s, 0.8, online).entries[0] ?? null;
      }
      if (!entry) entry = run(s, 3, online).entries[0] ?? null;
    }
    assert.ok(entry, "跟着数的总会数完");
    return { s, entry };
  };
  let hi = 0, lo = 0, tightHi = 0;
  const N = 60;
  for (let i = 0; i < N; i++) {
    const h = follow(40, 100 + i), l = follow(0, 100 + i);
    if (h.entry.tandem.round === 1 && h.entry.resonance) hi++;
    if (h.entry.tandem.out === "tight") tightHi++;
    if (l.entry.tandem.round === 1 && l.entry.resonance) lo++;
    eq(h.entry.shadow, ["mei"]);
    eq(h.entry.tandem.auto, ["mei"]);
    assert.equal(h.entry.duet.owed, undefined, "数出来的事不欠回话");
    assert.equal(h.s.duet.owed.mei.length, 0);
    assert.ok(h.entry.tandem.lines.includes("阿宁不在，是影子跟着小满的拍子数的。"), h.entry.tandem.lines.join("/"));
  }
  assert.equal(hi, N, `默契到顶，数得稳就一定齐（${hi}/${N}）`);
  assert.ok(lo < N && lo > N * 0.5, `默契低的时候它时不时跟不上（${lo}/${N}）`);
  assert.ok(tightHi > N * 0.5, `默契到顶多半分毫不差（${tightHi}/${N}）`);

  // 人一直不起头：它先数，人去跟它
  {
    const s = life(7, 20);
    const pe = stage(s);
    const online = { qing: true, mei: false };
    run(s, 0.2, online); grip(s, "qing", 1); run(s, 1, online);
    eq(pe.tandem.ends, { qing: 1, mei: 0 });
    const led = run(s, G("TANDEM_AUTO_LEAD") + 0.3, online);
    assert.ok(led.beats.some((b) => b.role === "mei" && b.tap === 1), "它先数了一");
    assert.equal(pe.tandem.lead, "mei");
    // 人跟着它：看它点了二再点二，照它的间隔去够三
    const third = pe.tandem.plan.mei.at(-1);
    tap(s, "qing");
    run(s, pe.tandem.plan.mei[0] - pe.tandem.clock + 0.1, online); tap(s, "qing");
    run(s, third - pe.tandem.clock - 0.1, online);
    const e = tap(s, "qing").entry ?? run(s, 1, online).entries[0];
    assert.ok(e && e.resonance, "跟上它的拍子也算齐");
  }

  // 半天不动的人：影子接手；一个人过的那个真人不催
  {
    const s = life();
    const pe = stage(s);
    grip(s, "qing", 0);
    run(s, G("TANDEM_PATIENCE") + 1);
    assert.equal(pe.tandem.auto.mei, true, "梅半天没攥，影子替她");
    assert.equal(pe.tandem.auto.qing, undefined, "青攥着了，不欠动作");
    // 本人回来点了一下：座位还给她，长卷上不记影子
    run(s, 1);
    assert.equal(pe.tandem.phase, "count");
    tap(s, "mei");
    assert.equal(pe.tandem.auto.mei, undefined);
    eq(pe.shadow, []);

    const s2 = life();
    const pe2 = stage(s2);
    run(s2, G("TANDEM_PATIENCE") * 3, ON, "qing");
    assert.equal(pe2.tandem.auto.qing, undefined, "一个人过的那个真人慢慢来");
  }

  // 不会数的座位发来 CHOOSE（电脑对门、旧安装包）：交给服务器，不记影子；两个座位都这样就掷一回
  {
    const s = life(5, 20);
    const pe = stage(s);
    eq(J(G("worldChoose")(s, C, "mei", "on", false)), { error: null, entry: null });
    assert.equal(pe.tandem.auto.mei, true);
    eq(pe.shadow, []);
    const r = G("worldChoose")(s, C, "qing", "off", false);
    assert.ok(r.entry && s.world.event === null);
    assert.ok(["together", "apart"].includes(r.entry.tandem.out));
    eq(r.entry.tandem.auto, ["qing", "mei"]);
    let ok = 0, okHi = 0;
    for (let i = 0; i < 200; i++) {
      for (const [sync, add] of [[0, () => ok++], [40, () => okHi++]]) {
        const x = life(300 + i, sync);
        stage(x);
        G("worldChoose")(x, C, "qing", "on", true);
        if (G("worldChoose")(x, C, "mei", "on", true).entry.resonance) add();
      }
    }
    assert.ok(ok > 60 && ok < 120 && okHi > 160, `两个影子：默契低四成半、到顶九成（${ok} / ${okHi}）`);
  }
  console.log(`✓ 跟着数：影子攥另一头、照人的拍子够第三下（默契到顶 ${hi}/${N} 头一回齐，默契低 ${lo}/${N}）/ 人不起头它先数 / 半天不动影子接手、本人回来还给他 / CHOOSE 交出座位`);
}

// ---------- 5. 等 ----------
{
  const zone = C.map.zones.find((z) => z.id === "alley");
  const put = (s, role, inside) => {
    const a = s.world.actors[role];
    if (inside) { a.x = zone.rect[0] + zone.rect[2] / 2 + (role === "mei" ? 60 : 0); a.y = zone.rect[1] + zone.rect[3] - 20; } // rect 是 [x, y, 宽, 高]
    else { const home = s.world.actors[role]; home.x = 0; home.y = 0; }
  };
  const set = (sec) => {
    const s = life();
    s.turn = 14; // 六岁多：抬白菜够岁数了
    s.world.fate.mirror = "t_cabbage";
    s.world.slot = 1;
    put(s, "qing", true); put(s, "mei", false);
    assert.ok(G("worldInZone")(C, s.world.actors.qing, "alley"));
    assert.ok(!G("worldInZone")(C, s.world.actors.mei, "alley"));
    for (let i = 0; i < sec * 2; i++) { const t = G("worldAdvance")(s, C, 0.5, ON); assert.equal(t.started, null); }
    return s;
  };
  // 青先到，等着
  let s = set(20);
  assert.equal(s.world.early.role, "qing");
  assert.ok(Math.abs(s.world.early.sec - 20) < 1);
  eq(G("tandemEarlyView")(s, C), { role: "qing", sec: 20, at: zone.name });
  // 梅到了：事开始，等的那一截跟着这件事走
  put(s, "mei", true);
  let t = G("worldAdvance")(s, C, 0.1, ON);
  assert.ok(t.started && t.started.eventId === "t_cabbage");
  assert.equal(s.world.early, undefined);
  eq(J(s.world.event.waited), { role: "qing", sec: 20 });
  assert.equal(G("tandemEarlyView")(s, C), null);
  gripBoth(s);
  let e = count(s, [0.1, 0.1, 0.1]).entry;
  eq(e.waited, { role: "qing", sec: 20, line: "小满先到了一步。" });
  assert.equal(s.log.at(-1).waited.role, "qing", "写进长卷");

  // 等了一阵：亲近多添一点；等了很久：留一段回忆
  const closeAfter = (sec) => {
    const x = set(sec);
    put(x, "mei", true);
    G("worldAdvance")(x, C, 0.1, ON);
    gripBoth(x);
    const en = count(x, [0.1, 0.1, 0.1]).entry;
    return { x, en };
  };
  const short = closeAfter(5), mid = closeAfter(WAIT.secs[1] + 5), long = closeAfter(WAIT.secs[2] + 5);
  assert.equal(short.en.waited, undefined, "前后脚到的不提");
  assert.ok(mid.en.waited.line.includes("等了好一阵"));
  assert.ok(mid.x.bond.close > short.x.bond.close, "等了一阵，亲近多添一点");
  assert.ok(long.en.waited.line.includes("阿宁是跑着来的"));
  assert.ok(long.x.memories.some((m) => m.title === WAIT.memory));
  assert.ok(!mid.x.memories.some((m) => m.title === WAIT.memory));

  // 对门不在线不算等（影子一叫就到）；换了人先到从头算
  s = life();
  s.turn = 14; s.world.fate.mirror = "t_cabbage"; s.world.slot = 1;
  put(s, "qing", true); put(s, "mei", false);
  s.world.actors.mei.asleep = true; // 睡着的影子叫不过来，事不发生
  for (let i = 0; i < 40; i++) G("worldAdvance")(s, C, 0.5, { qing: true, mei: false });
  assert.equal(s.world.early, undefined);
  s = set(20);
  put(s, "qing", false); put(s, "mei", true);
  G("worldAdvance")(s, C, 0.5, ON);
  assert.equal(s.world.early.role, "mei");
  assert.ok(s.world.early.sec <= 0.5 + 1e-9);

  // 不是要动手的默契事也算等
  s = life();
  s.turn = 14; s.world.slot = 1;
  s.world.event = { eventId: "d_kite_tree", kind: "mirror", roles: ["qing", "mei"], choices: {}, shadow: [], waited: { role: "mei", sec: 90 } };
  G("worldChoose")(s, C, "qing", "climb", false);
  e = G("worldChoose")(s, C, "mei", "hold", false).entry;
  assert.equal(e.duet.outcome, "catch");
  assert.equal(e.waited.line, "阿宁先到的，在那儿等了好一阵。");
  console.log("✓ 等：一个人先到了地方就记秒 / 人到齐事才开始，等的那一截写进结算和长卷 / 三档：先到一步、等了一阵（亲近多一点）、等了很久（留回忆）/ 对门不在线不算 / 普通默契事也算");
}

// ---------- 6. 存档往返：数到一半存了再读，接着数，结果一样 ----------
{
  const a = life(9, 20);
  stage(a);
  const online = { qing: true, mei: false };
  run(a, 0.2, online); grip(a, "qing", 0); run(a, 1, online);
  tap(a, "qing"); run(a, 0.8, online); tap(a, "qing"); run(a, 0.3, online);
  const b = J(a);
  const fin = (s) => { run(s, 0.5, online); return tap(s, "qing").entry ?? run(s, 2, online).entries[0]; };
  const ea = fin(a), eb = fin(b);
  assert.ok(ea);
  eq(J(ea), J(eb));
  eq(J(a.bond), J(b.bond));
  assert.equal(a.rng, b.rng);
  console.log("✓ 存档：数到一半存档再读，跟着数的那一位接下来的几下一模一样");
}

// ---------- 7. 联机：TANDEM 消息、拍子马上转给两边、旧安装包的座位由服务器数 ----------
{
  const OP = G("OP");
  const NEW = { protocol: String(G("PROTOCOL_VERSION")) };
  const setup = (metaB = NEW) => {
    const { nk, rpc } = fakeNakama();
    const a = rpc("rpcLifelineCreate", "user-a", { name: "小满" });
    rpc("rpcLifelineJoin", "user-b", { code: a.code, name: "阿宁" });
    const R = room(nk, rpc("rpcLifelineOpen", "user-a", { lifelineId: a.lifelineId }).matchId);
    const pa = { userId: "user-a", sessionId: "sa" }, pb = { userId: "user-b", sessionId: "sb" };
    assert.equal(R.attempt(pa, NEW).accept, true); R.join([pa]);
    assert.equal(R.attempt(pb, metaB).accept, true); R.join([pb]);
    R.loop([R.msg(pa, OP.ROLL, { confirm: true }), R.msg(pb, OP.ROLL, { confirm: true })]);
    R.life().world.fate = { mirror: null, qing: null, mei: null };
    return { R, pa, pb, nk };
  };
  const put = (R) => { const L = R.life(); L.world.event = { eventId: "t_sheet", kind: "mirror", roles: ["qing", "mei"], choices: {}, shadow: [] }; };
  const lastLog = (R) => R.sent.filter((m) => m.op === OP.LOG).at(-1).data.entries.at(-1);
  {
    const { R, pa, pb, nk } = setup();
    put(R);
    R.loop();
    // WORLD 里看得见攥到哪一步
    let wv = R.to(pa, OP.WORLD).at(-1).data;
    R.loop([R.msg(pa, OP.TANDEM, { grip: 0 })]);
    const g = R.to(pb, OP.TANDEM).at(-1);
    eq(g.data, { role: "qing", grip: 0 });
    assert.equal(g.to.length, 2, "两边都收到");
    R.loop([R.msg(pb, OP.TANDEM, { grip: 0 })]);
    eq(R.to(pb, OP.TANDEM).at(-1).data, { bump: "mei", grip: 0 });
    R.loop([R.msg(pb, OP.TANDEM, { grip: 1 })]);
    eq(R.to(pa, OP.TANDEM).at(-1).data, { round: 1 });
    R.join([pa]); // 重连：快照里的事件带着攥到哪一步
    const snap = R.to(pa, OP.SNAPSHOT).at(-1).data;
    assert.equal(snap.life.world.event.tandem.phase, "count");
    eq(snap.life.world.event.tandem.ends, { qing: 0, mei: 1 });
    assert.equal(JSON.stringify(snap).includes('"plan"'), false, "跟着数的打算不出门");
    // 一、二：同一跳到
    for (let i = 0; i < 2; i++) {
      R.loop([R.msg(pa, OP.TANDEM, { tap: true }), R.msg(pb, OP.TANDEM, { tap: true })]);
      for (let k = 0; k < 6; k++) R.loop();
    }
    eq(R.to(pa, OP.TANDEM).at(-1).data, { role: "mei", tap: 2, round: 1 });
    for (let k = 0; k < 4; k++) R.loop();
    wv = [...R.to(pa, OP.WORLD)].reverse().find((m) => m.data.event);
    assert.ok(wv, "WORLD 里带着这件事");
    // 三：青报的时刻比梅早 150 毫秒
    const now = R.state.tick / 10;
    R.loop([R.msg(pa, OP.TANDEM, { tap: true, t: now - 0.2 }), R.msg(pb, OP.TANDEM, { tap: true, t: now - 0.05 })]);
    const e = lastLog(R);
    assert.equal(e.tandem.gap, 150);
    assert.equal(e.tandem.out, "together");
    assert.equal(e.resonance, true);
    assert.equal(R.life().world.event, null);
    assert.equal(R.sent.filter((m) => m.op === OP.LOG).at(-1).to, null, "结算两个人都收到");
    // 没事的时候乱发：只回 ERROR，房间还在
    const errs = R.to(pa, OP.ERROR).length;
    R.loop([R.msg(pa, OP.TANDEM, { tap: true }), R.msg(pa, OP.TANDEM, { grip: "x" }), R.msg(pa, OP.TANDEM, {})]);
    assert.equal(R.to(pa, OP.ERROR).length, errs + 3);
    assert.equal(nk.matches.size, 1);
  }
  {
    // 梅是旧安装包：她的座位由服务器数，TANDEM 不往她那儿送；她照旧点了个选项也不碍事
    const { R, pa, pb } = setup({ protocol: String(G("TANDEM_SINCE_PROTOCOL") - 1) });
    put(R);
    R.loop();
    assert.equal(R.life().world.event.tandem.auto.mei, true);
    eq(R.life().world.event.shadow, [], "人在场，不记影子");
    R.loop([R.msg(pb, OP.CHOOSE, { optionId: "on" })]);
    R.loop([R.msg(pa, OP.TANDEM, { grip: 1 })]);
    for (let k = 0; k < 10; k++) R.loop();
    eq(R.life().world.event.tandem.ends, { qing: 1, mei: 0 });
    assert.equal(R.to(pb, OP.TANDEM).length, 0, "旧包不认识的消息不往它那儿送");
    for (let round = 0; round < RULES.tries && R.life().world.event; round++) {
      for (let i = 0; i < 3 && R.life().world.event; i++) { R.loop([R.msg(pa, OP.TANDEM, { tap: true })]); for (let k = 0; k < 7 && R.life().world.event; k++) R.loop(); }
      for (let k = 0; k < 30 && R.life().world.event; k++) R.loop();
    }
    assert.equal(R.life().world.event, null);
    assert.ok(lastLog(R).tandem);
  }
  {
    // EVENT 消息里的那件事：只带看得见的那一层
    const { R, pa } = setup();
    const L = R.life();
    L.turn = 14;
    L.world.event = null; // 头一天一开头就是「头一回」见面（world.ts 的 worldOpening），这里不看它
    const before = R.to(pa, OP.EVENT).length;
    L.world.fate.mirror = "t_sheet";
    L.world.slot = 1;
    const zone = C.map.zones.find((z) => z.id === "roof");
    for (const r of ["qing", "mei"]) { L.world.actors[r].x = zone.rect[0] + zone.rect[2] / 2; L.world.actors[r].y = zone.rect[1] + zone.rect[3] - 20; }
    for (let k = 0; k < 5 && R.to(pa, OP.EVENT).length === before; k++) R.loop();
    const ev = R.to(pa, OP.EVENT).at(-1).data.event;
    assert.equal(ev.eventId, "t_sheet");
    assert.equal(ev.tandem.phase, "grip");
    assert.equal(ev.tandem.clock, undefined);
  }
  console.log("✓ 联机：攥、弹开、开数都马上转给两边 / 第三下按各自报的时刻比 / 重连快照带着攥到哪一步 / 旧安装包的座位由服务器数、不收 TANDEM / 乱发只回 ERROR");
}

// ---------- 8. 一个人过：电脑对门把手交出去，服务器照人的拍子替 TA 数 ----------
{
  const s = life(31, 30);
  const pe = stage(s);
  const pal = G("palNew")("mei", 10);
  pal.wait = 0;
  const ops = G("palThink")(pal, s, C, 10, 1);
  eq(J(ops), [{ op: G("OP").CHOOSE, body: { optionId: "on" } }]);
  G("worldChoose")(s, C, "mei", "on", false);
  assert.equal(pe.tandem.auto.mei, true);
  eq(J(G("palThink")(pal, s, C, 10, 1)), [], "交出去了就不再发");
  console.log("✓ 一个人过：电脑对门一上来就把手交给服务器");
}

console.log("tandem ok");
