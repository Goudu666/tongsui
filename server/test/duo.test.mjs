// 双人戏的测试（src/duo.ts 的底子、src/duo_note.ts 传纸条）。设计见 docs/DUET.md 第七节。
import assert from "node:assert/strict";
import { G, C, J, fakeNakama, room } from "./harness.mjs";

const ON = { qing: true, mei: true };
const NAMES = { qing: "小满", mei: "阿宁" };
const alone = C.events.filter((e) => e.duo);
const other = (r) => (r === "qing" ? "mei" : "qing");
const near = (a, b, m) => assert.deepEqual(a === undefined ? a : J(a), b === undefined ? b : J(b), m);

function life(seed = 23) {
  const s = G("lifeCreate")(seed, C);
  G("lifeConfirm")(s, C, "qing", NAMES);
  G("lifeConfirm")(s, C, "mei", NAMES);
  s.world.fate = { mirror: null, qing: null, mei: null };
  return s;
}
const put = (s, eventId) => {
  s.world.event = { eventId, kind: "mirror", roles: ["qing", "mei"], choices: {}, shadow: [] };
  return s.world.event;
};
const send = (s, role, body) => G("duoInput")(s, C, role, body);
/** 往前走 sec 秒；until 为真就停。返回转出去的话和结算 */
function run(s, sec, { online = ON, unhurried = null, until = () => false } = {}) {
  const msgs = [], entries = [];
  for (let i = 0; i < Math.round(sec * 10) && s.world.event && !until(); i++) {
    const t = G("worldAdvance")(s, C, 0.1, online, unhurried);
    msgs.push(...(t.duo ?? []));
    entries.push(...t.entries);
  }
  return { msgs, entries };
}
const b36 = (v) => v.toString(36).padStart(2, "0");
const line = (pts) => pts.map(([x, y]) => b36(x) + b36(y)).join("");

// ---------- 内容 ----------
{
  assert.ok(alone.length >= 1, "有整件事就是一场戏的");
  for (const e of alone) {
    assert.ok(G("duoScene")(e.duo.scene), `${e.id} 的那一场服务器会演`);
    assert.ok(C.duo[e.duo.scene], `${e.id} 有文案`);
  }
}

// ---------- 传纸条：两个真人 ----------
{
  const s = life();
  const pe = put(s, "u_note");
  const v = G("duoView")(s, C, pe);
  assert.equal(v.scene, "note");
  assert.equal(v.over, null);
  const a = v.lead, b = other(a);
  const full = send(s, a, { hi: true }).msgs[0];
  run(s, 5);
  assert.equal(pe.duo.clock, 0, "另一个人还在看开场的字：钟不走");
  near(full.to, [a]);
  assert.equal(full.body.full.picks.length, 3, "画的人看见三个词");
  assert.ok(full.body.full.picks.includes(NAMES[b]), "头一张里总有一个是画 TA");
  const theirs = send(s, b, { hi: true }).msgs.find((m) => m.body.full).body.full;
  near(theirs.picks, [], "猜的人看不见那三个词");
  send(s, b, { pick: 0 });
  assert.equal(pe.duo.note.phase, "pick", "猜的人挑不了词");
  const picked = send(s, a, { pick: 1 }).msgs;
  assert.equal(picked.length, 2, "换幕：一人一份");
  const forB = picked.find((m) => m.to[0] === b).body.full, forA = picked.find((m) => m.to[0] === a).body.full;
  assert.equal(forB.word, "", "画的是什么不告诉猜的人");
  assert.ok(forA.word && forB.tiles.includes(forA.word) && forB.tiles.length === 8);
  assert.ok(forB.tiles.includes(NAMES.qing) && forB.tiles.includes(NAMES.mei));
  // 一笔一笔：只转给对面；猜的人也能往上添
  const ink = send(s, a, { ink: line([[100, 100], [200, 200]]), n: 1 }).msgs;
  near(ink, [{ to: [b], body: { ink: line([[100, 100], [200, 200]]), r: a, n: 1 } }]);
  send(s, a, { ink: line([[300, 300]]) });
  send(s, b, { ink: line([[900, 100]]), n: 1 });
  send(s, a, { ink: line([[400, 300]]) });
  near(pe.duo.note.ink, [a[0] + line([[100, 100], [200, 200], [300, 300], [400, 300]]), b[0] + line([[900, 100]])], "两个人的笔各是各的，不串");
  send(s, a, { ink: "~~~~zzzz", n: 1 });
  assert.ok(pe.duo.note.ink.every((x) => /^[qm]([0-9a-z]{4})+$/.test(x)), "乱发的点不进纸");
  // 猜错一张、猜对
  const right = forB.tiles.indexOf(forA.word), wrong = right === 0 ? 1 : 0;
  near(send(s, b, { guess: wrong }).msgs, [{ to: ["qing", "mei"], body: { wrong } }]);
  assert.equal(send(s, a, { guess: right }).msgs.length, 0, "画的人不能自己猜");
  const got = send(s, b, { guess: right }).msgs;
  assert.equal(got.find((m) => m.to[0] === b).body.full.word, forA.word, "猜着了，亮出来");
  // 换手
  const next = run(s, 4).msgs.filter((m) => m.body.full);
  assert.ok(next.some((m) => m.to[0] === b && m.body.full.picks.length === 3), "换另一个人画");
  assert.equal(pe.duo.note.turn, 1);
  send(s, b, { pick: 0 });
  send(s, b, { ink: line([[100, 100], [200, 200]]), n: 1 });
  send(s, a, { guess: pe.duo.note.tiles.indexOf(pe.duo.note.word) });
  const end = run(s, 5);
  assert.equal(end.entries.length, 1, "演完就结");
  const e = end.entries[0];
  assert.equal(s.world.event, null);
  assert.equal(e.duo.out, "wrong", "猜岔过一回");
  assert.equal(e.resonance, true);
  assert.equal(e.duo.keep.sheets.length, 2);
  assert.equal(e.duo.keep.sheets[0].wrong[0], forB.tiles[wrong]);
  assert.ok(e.text.includes(forA.word) && !/[{}]/.test(e.text), e.text);
  assert.ok(end.msgs.some((m) => m.body.over === "wrong"));
  near(s.log.at(-1), e, "长卷里存着");
  near(J(s), s, "过得了存档");
  assert.ok(s.memories.some((m) => m.eventId === "u_note"));
}

// ---------- 老师回头：笔还在走就叫他看见 ----------
{
  const s = life(5);
  const pe = put(s, "u_note");
  const a = G("duoView")(s, C, pe).lead, b = other(a);
  send(s, a, { hi: true }); send(s, b, { hi: true });
  send(s, a, { pick: 0 });
  send(s, a, { ink: line([[100, 100]]), n: 1 });
  const looks = run(s, 30, { until: () => pe.duo.note.look === 2 }).msgs.map((m) => m.body.look).filter((x) => x !== undefined);
  near(looks, [1, 2], "先停粉笔，再转身");
  send(s, a, { ink: line([[110, 100]]) });
  assert.equal(pe.duo.note.caught, 0, "刚转过来那一下不算");
  run(s, 1);
  const hit = send(s, b, { ink: line([[500, 100]]), n: 1 }).msgs;
  assert.ok(hit.some((m) => m.body.caught === b), "猜的人在添笔画也算");
  assert.equal(pe.duo.note.who, b);
  for (let i = 0; i < 2; i++) {
    const n = pe.duo.note, by = i === 0 ? a : b;
    if (n.phase === "pick") send(s, by, { pick: 0 });
    send(s, by, { ink: line([[10, 10]]), n: 1 });
    send(s, other(by), { guess: n.tiles.indexOf(n.word) });
    var end = run(s, 4);
  }
  assert.equal(end.entries[0].duo.out, "caught");
  assert.ok(end.entries[0].text.includes(NAMES[b]));
}

// ---------- 一个人过：电脑对门照样子画、真看着你画的猜 ----------
{
  let knew = 0, tried = 0, blind = 0;
  for (let seed = 1; seed <= 24; seed++) {
    const s = life(seed);
    const pe = put(s, "u_note");
    const a = G("duoView")(s, C, pe).lead, b = other(a); // a 是真人
    send(s, a, { hi: true });
    G("duoHandOver")(pe, b, false);
    send(s, a, { pick: seed % 3 });
    const n = pe.duo.note;
    const word = C.duo.note.words.find((w) => w.id === (n.word[0] === "@" ? "@" : n.word));
    // 照样子画，歪一点、小一点
    for (const st of word.ink) {
      const pts = [];
      for (let i = 1; i < st.length; i += 4) pts.push([Math.round(120 + parseInt(st.substr(i, 2), 36) * 0.6 + ((i * 7 + seed * 13) % 23) - 11), Math.round(60 + parseInt(st.substr(i + 2, 2), 36) * 0.65 + ((i * 5 + seed * 3) % 23) - 11)]);
      for (let i = 0; i < pts.length; i += 40) send(s, a, { ink: line(pts.slice(i, i + 40)), n: i ? 0 : 1 });
      send(s, a, { up: 1 });
    }
    n.next = 1e9; // 老师先别回头
    run(s, 60, { unhurried: a, until: () => n.phase !== "draw" });
    assert.equal(n.phase, "show", "电脑对门总会猜出来");
    tried++;
    if (!n.wrong.length) knew++;
    blind += 1 / 8;
    // 换 TA 画：一笔一笔来，画得完
    run(s, 60, { unhurried: a, until: () => n.turn === 1 && n.phase === "draw" && n.auto.stroke >= C.duo.note.words.find((w) => w.id === (n.word[0] === "@" ? "@" : n.word)).ink.length });
    assert.ok(n.points > 20 && n.points <= 700, `TA 画了 ${n.points} 个点`);
    send(s, a, { guess: n.tiles.indexOf(n.word) });
    const end = run(s, 6, { unhurried: a });
    assert.equal(end.entries.length, 1);
    near(end.entries[0].shadow, [], "电脑对门不是影子");
  }
  assert.ok(knew / tried > 0.75, `画得像，TA 多半一眼猜着（${knew}/${tried}，蒙的话是 ${blind.toFixed(0)}）`);
}

// ---------- 一个人过：一直画不停手，电脑也会猜，不会把日子停在这儿 ----------
{
  const s = life(5);
  const pe = put(s, "u_note");
  const a = G("duoView")(s, C, pe).lead;
  send(s, a, { hi: true });
  G("duoHandOver")(pe, other(a), false);
  send(s, a, { pick: 0 });
  const n = pe.duo.note;
  n.next = 1e9;
  for (let i = 0; i < 160 && n.phase === "draw"; i++) { // 一秒两笔，乱涂
    send(s, a, { ink: line([[100 + (i * 37) % 800, 100 + (i * 53) % 400], [130 + (i * 37) % 800, 160 + (i * 53) % 400]]), n: 1 });
    run(s, 0.5, { unhurried: a });
  }
  assert.equal(n.phase, "show", "涂了八十秒，TA 总得猜出个结果");
}

// ---------- 不在场、不动、旧安装包 ----------
{
  // 都不在：掷一回就过去
  const s = life(9);
  put(s, "u_note");
  const e = run(s, 1, { online: { qing: false, mei: false } }).entries[0];
  assert.equal(e.duo.keep.sheets.length, 2);
  near([...e.shadow].sort(), ["mei", "qing"]);
  // 一个不在：影子陪着演；他回来了座位还给他
  const s2 = life(9);
  const pe = put(s2, "u_note");
  send(s2, "qing", { hi: true });
  run(s2, 1, { online: { qing: true, mei: false } });
  near(pe.shadow, ["mei"]);
  send(s2, "mei", { hi: true });
  near(pe.shadow, []);
  assert.ok(!pe.duo.auto.mei);
  // 旧安装包：看见的是普通的卡，选了就把手交出去；两个都是旧的，当场结
  const s3 = life(9);
  put(s3, "u_note");
  assert.equal(G("worldChoose")(s3, C, "qing", "on", false).entry, null);
  assert.ok(s3.world.event.duo.auto.qing);
  const r3 = G("worldChoose")(s3, C, "mei", "on", false);
  assert.equal(r3.entry.kind, "mirror");
  assert.equal(r3.entry.shadow.length, 0);
  // 在线却半天没动静：先替他动着；一个人过的那个真人不催
  const s4 = life(9);
  const pe4 = put(s4, "u_note");
  send(s4, "qing", { hi: true });
  run(s4, 32, { unhurried: "qing" });
  assert.ok(pe4.duo.auto.mei && !pe4.duo.auto.qing);
  // 手交给服务器的那个人没说过 hi：得告诉先到的那边 TA 好了，不然那边一直写着「等 TA 看完」，点什么都不算
  const s5 = life(9);
  put(s5, "u_note");
  const first = send(s5, "qing", { hi: true }).msgs[0].body.full;
  assert.ok(!first.ready.mei, "你手快，TA 还没好");
  const told = run(s5, 32).msgs.filter((m) => m.body.hi);
  near(told, [{ to: ["qing"], body: { hi: "mei" } }], "说一回就够");
}

// ---------- 命运排得上、一辈子一回 ----------
{
  let placed = 0;
  const ages = new Set();
  for (let seed = 1; seed <= 12; seed++) {
    const s = life(seed);
    for (let t = 0; t < 48 && s.phase === "life"; t++) {
      const f = s.world.fate;
      if (f.mirror === "u_note") {
        placed++;
        ages.add(s.turn);
        put(s, "u_note");
        run(s, 1, { online: { qing: false, mei: false } });
      } else if (f.mirror || f.milestone) { // 主线、别的事照样过掉，不然天天让给它
        const ev = G("lifeFindEvent")(C, f.mirror || f.milestone);
        s.world.event = { eventId: ev.id, kind: ev.kind, roles: ["qing", "mei"], choices: {}, shadow: [] };
        for (const r of ["qing", "mei"]) G("worldChoose")(s, C, r, G("lifeShadowChoose")(s, C, r, ev.id), true);
      }
      G("lifeEndDay")(s, C);
    }
  }
  assert.equal(placed, 12, "每一世都排得上，而且只排一回");
  assert.ok(ages.size > 1, "不是每一世都在同一天");
}

// ---------- 电脑对门：一上来就把手交给服务器，不替这场戏选选项 ----------
{
  const s = life();
  const pe = put(s, "u_note");
  const ops = G("palThink")(G("palNew")("mei", 10), s, C, 10);
  near(ops, [{ op: G("OP").DUO, body: { auto: true } }]);
  G("duoInput")(s, C, "mei", ops[0].body, true);
  near(pe.duo.auto, { mei: true });
  near(pe.shadow, [], "它不是影子");
  near(pe.choices, {});
  assert.equal(G("palThink")(G("palNew")("mei", 10), s, C, 10).length, 0, "交过了就不再说");
}

// ---------- 真房间：两个连接，各看各的 ----------
{
  const OP = G("OP"), NEW = { protocol: String(G("PROTOCOL_VERSION")) };
  const { nk, rpc } = fakeNakama();
  const line0 = rpc("rpcLifelineCreate", "user-a", { name: "小满" });
  rpc("rpcLifelineJoin", "user-b", { code: line0.code, name: "阿宁" });
  const R = room(nk, rpc("rpcLifelineOpen", "user-a", { lifelineId: line0.lifelineId }).matchId);
  const pa = { userId: "user-a", sessionId: "sa" }, pb = { userId: "user-b", sessionId: "sb" };
  R.attempt(pa, NEW); R.join([pa]);
  R.attempt(pb, NEW); R.join([pb]);
  R.loop([R.msg(pa, OP.ROLL, { confirm: true }), R.msg(pb, OP.ROLL, { confirm: true })]);
  R.life().world.fate = { mirror: null, qing: null, mei: null };
  put(R.life(), "u_note");
  R.loop([R.msg(pa, OP.DUO, { hi: true })]);
  assert.equal(R.to(pa, OP.DUO).length, 1);
  assert.equal(R.to(pb, OP.DUO).length, 0, "没说过 hi 的不发");
  R.loop([R.msg(pb, OP.DUO, { hi: true })]);
  const lead = R.life().world.event.duo.lead, [pl, po] = lead === "qing" ? [pa, pb] : [pb, pa];
  assert.equal(R.to(pl, OP.DUO).filter((m) => m.data.full).at(-1).data.full.picks.length, 3);
  assert.equal(R.to(po, OP.DUO).filter((m) => m.data.full).at(-1).data.full.picks.length, 0);
  R.loop([R.msg(pl, OP.DUO, { pick: 0 })]);
  R.loop([R.msg(pl, OP.DUO, { ink: line([[100, 100], [140, 120]]), n: 1 })]);
  near(R.to(po, OP.DUO).at(-1).data, { ink: line([[100, 100], [140, 120]]), r: lead, n: 1 });
  // 重连：快照里说有一场什么戏，再 hi 一回拿到纸上已经画了的。画的是什么不从 WORLD、快照里漏
  R.join([po]);
  const snap = R.to(po, OP.SNAPSHOT).at(-1).data.life.world.event;
  near(snap.duo, { scene: "note", alone: true, lead, over: null });
  R.loop([R.msg(po, OP.DUO, { hi: true })]);
  const again = R.to(po, OP.DUO).filter((m) => m.data.full).at(-1).data.full;
  assert.equal(again.ink.length, 1);
  assert.equal(again.word, "");
  for (let i = 0; i < 3; i++) R.loop();
  const world = [...R.to(po, OP.WORLD)].reverse().find((m) => m.data.event).data.event;
  near(world.duo, snap.duo);
  // 乱发一通不出事
  for (const junk of [{}, { pick: "x" }, { guess: 99 }, { guess: null }, { ink: {} }, { ink: "é".repeat(9999), n: 1 }, { up: 1, tell: 0 }]) assert.ok(R.loop([R.msg(pa, OP.DUO, junk), R.msg(pb, OP.DUO, junk)]));
  // auto 只有电脑陪着的座位能说：安装包发来的不认
  R.loop([R.msg(pa, OP.DUO, { auto: true })]);
  near(R.life().world.event.duo.auto, {});
  R.life().world.event = null;
  assert.ok(R.loop([R.msg(pa, OP.DUO, { hi: true })]), "戏演完了才到的一下不算错");
}

// ---------- 头一回牵手 ----------
{
  const begin = (seed = 23) => {
    const s = life(seed);
    const pe = put(s, "u_hands");
    send(s, "qing", { hi: true });
    const v = send(s, "mei", { hi: true }).msgs.find((m) => m.body.full).body.full;
    assert.equal(v.phase, "walk");
    assert.ok(v.next > 0, "前头那盏灯还有几秒，屏幕上看得见");
    return [s, pe, pe.duo.hands];
  };
  const both = (s, p) => { send(s, "qing", { p }); return send(s, "mei", { p }); };
  // 手伸到哪儿马上转给对面，乱填的不认，再远也只到那儿
  {
    const [s, , h] = begin();
    near(send(s, "qing", { p: 40 }).msgs, [{ to: ["mei"], body: { r: "qing", p: 40, down: true } }]);
    send(s, "qing", { p: 9999 });
    assert.equal(h.at.qing, 1.6);
    for (const p of ["x", null, NaN, {}]) send(s, "mei", { p });
    assert.ok(h.at.mei >= 0 && h.at.mei <= 1.6);
    near(send(s, "qing", { down: false }).msgs, [{ to: ["mei"], body: { r: "qing", down: false } }]);
    run(s, 1);
    assert.ok(h.at.qing < 1.3, "松开以后手自己收回去");
  }
  // 亮的底下手还伸着：缩回来，记一回；收好了的不算
  {
    const [s, , h] = begin();
    const m = run(s, 20, { until: () => h.lit }).msgs;
    near(m.at(-1).body, { lit: 1, next: 2.6 });
    send(s, "qing", { p: 80 });
    send(s, "mei", { p: 30 });
    const shy = run(s, 1.2).msgs.filter((x) => x.body.shy);
    near(shy.map((x) => x.body), [{ shy: "qing" }]);
    near(h.shy, { qing: 1, mei: 0 });
    send(s, "qing", { p: 90 });
    assert.equal(h.at.qing, 0, "刚缩回来，这一会儿不听使唤");
  }
  // 头一回只蹭一下，紧跟着就走到亮处；下一段黑的再挨住、都不动才牵上。牵到楼门口、走过了头
  const hold = (seed) => {
    const [s, pe, h] = begin(seed);
    both(s, 100);
    const m = run(s, 0.2).msgs;
    assert.ok(m.some((x) => x.body.touch) && h.touched && h.phase === "walk");
    run(s, 3, { until: () => h.lit });
    assert.ok(h.lit, "刚蹭着就走到了亮的底下");
    run(s, 6, { until: () => !h.lit });
    both(s, 100);
    run(s, 1);
    assert.equal(h.phase, "walk", "没挨够");
    const full = run(s, 1).msgs.filter((x) => x.body.full);
    assert.equal(full.length, 2);
    assert.equal(h.phase, "hold");
    return [s, pe, h];
  };
  {
    const [s, pe, h] = hold();
    near(send(s, "mei", { down: true, squeeze: 1 }).msgs.map((m) => m.body), [{ squeeze: "mei" }]);
    near(send(s, "mei", { down: true, squeeze: 1 }).msgs, [], "捏不了那么快");
    send(s, "qing", { down: false });
    run(s, 0.8);
    send(s, "qing", { down: true });
    const r = run(s, 60);
    assert.ok(r.msgs.some((m) => m.body.door), "走到楼门口说一声");
    const e = r.entries[0];
    assert.equal(e.duo.out, "past", "手滑一下按回来不算松；谁都不松就走过了头");
    assert.equal(e.duo.keep.squeeze.mei, 1);
    assert.ok(e.resonance && s.memories.some((x) => x.title === "走过了头"));
    assert.ok(h.held > 20 && !s.world.event && pe.duo.over === "past");
  }
  for (const [sec, out] of [[4, "short"], [15, "door"]]) {
    const [s] = hold(29);
    run(s, sec);
    send(s, "mei", { down: false });
    const e = run(s, 5).entries[0];
    assert.equal(e.duo.out, out);
    assert.ok(e.text.includes(NAMES.mei), "先松手的是谁写明白");
    assert.ok(!/[{}]/.test(e.text));
  }
  // 电脑对门：从头走得完，你捏它一下它捏回来；两边都没人在，掷一回
  {
    const s = life(31), pe = put(s, "u_hands");
    G("duoInput")(s, C, "mei", { auto: true }, true);
    send(s, "qing", { hi: true });
    const h = pe.duo.hands;
    let e = null;
    for (let i = 0; i < 900 && !e; i++) {
      if (h.phase === "walk" && !h.lit && pe.duo.clock >= h.stun.qing && h.at.qing + h.at.mei < 1.9) send(s, "qing", { p: Math.min(120, h.at.qing * 100 + 5) });
      if (h.phase === "walk" && h.lit) send(s, "qing", { down: false });
      if (h.phase === "hold" && h.held > 3 && !h.squeeze.qing) send(s, "qing", { down: true, squeeze: 1 });
      e = run(s, 0.1).entries[0];
    }
    assert.equal(e.duo.out, "past", "电脑对门不先松手");
    near(e.duo.keep.squeeze, { qing: 1, mei: 1 });
    const outs = new Set();
    for (let seed = 1; seed <= 30; seed++) {
      const x = life(seed);
      put(x, "u_hands");
      const d = run(x, 5, { online: { qing: false, mei: false } }).entries[0];
      assert.ok(d && !/[{}]/.test(d.text));
      outs.add(d.duo.out);
    }
    assert.ok(outs.size >= 3, [...outs].join());
  }
}

// ---------- 骑车过桥（挂在主线上） ----------
{
  const SCENES3 = ["s3_bridge", "s3_bridge_apart", "s3_bridge_villa"];
  for (const id of SCENES3) near(G("lifeFindEvent")(C, id).duo, { scene: "bike", alone: false }, `${id} 前头有一场`);
  assert.ok(C.duo.bike.intro.title);
  const begin = (seed = 23, auto = []) => {
    const s = life(seed), pe = put(s, "s3_bridge");
    for (const r of ["qing", "mei"]) auto.includes(r) ? G("duoInput")(s, C, r, { auto: true }, true) : send(s, r, { hi: true });
    return [s, pe, pe.duo.bike, pe.duo.lead];
  };
  // 左右换着踩就走，同一只脚连踩是踩空；坐后座的踩不了
  {
    const [s, , b, a] = begin();
    near(send(s, a, { foot: 0 }).msgs.map((m) => m.body), [{ r: a, foot: 0 }]);
    const v = b.v;
    send(s, a, { foot: 1 });
    assert.ok(b.v > v);
    near(send(s, a, { foot: 1 }).msgs[0].body, { r: a, foot: 1, slip: 1 });
    assert.ok(b.slips === 1 && b.tilt !== 0);
    near(send(s, other(a), { foot: 0 }).msgs, []);
    for (const junk of [{ foot: 7 }, { foot: "0" }, { lean: "x" }, { lean: null }, { push: 1 }, { brake: true }, { yell: true }]) { send(s, a, junk); send(s, other(a), junk); }
    assert.ok(Number.isFinite(b.lean) && !b.brake && !b.yell.qing && !b.yell.mei, "上坡没有闸可捏、还没到喊的时候");
    near(send(s, other(a), { lean: -500 }).msgs[0].body, { r: other(a), lean: -100 });
  }
  // 两个人照着做：骑得过去；后座上不管，就歪、脚点地
  const go = (seed, { seat = true, brake = false, push = false, yell = false, limit = 150 } = {}) => {
    const [s, pe, b, a] = begin(seed), z = other(a);
    let foot = 0, t = 0;
    const msgs = [];
    while (!pe.duo.over && t < limit) {
      const n = Math.round(t * 10), up = b.phase === "up";
      if (up && n % 3 === 0) { send(s, a, { foot }); foot = 1 - foot; }
      if (push && up && !b.off && b.pos > 2) msgs.push(...send(s, z, { off: true }).msgs);
      if (b.off && n % 4 === 0) send(s, z, { push: 1 });
      const back = up ? z : a;
      if (seat && b.phase !== "swap") send(s, back, { lean: Math.round(Math.max(-1, Math.min(1, -b.tilt * 2)) * 100) });
      if (brake && b.phase === "down" && !b.brake) send(s, z, { brake: true });
      if (yell && b.phase === "down" && !b.yell[a]) send(s, a, { yell: true });
      msgs.push(...run(s, 0.1).msgs);
      t += 0.1;
    }
    return { s, pe, b, a, z, t, msgs, how: pe.duo.over };
  };
  {
    const fly = go(23, { yell: true });
    assert.equal(fly.how, "fly");
    assert.ok(fly.t > 18 && fly.t < 50, `一场 ${fly.t.toFixed(0)} 秒`);
    assert.ok(fly.msgs.some((m) => m.body.full?.phase === "swap") && fly.msgs.some((m) => m.body.full?.phase === "down"));
    assert.equal(fly.msgs.filter((m) => m.body.full?.phase === "down")[0].body.full.rider, fly.z, "过了桥当中换人蹬");
    assert.ok(fly.pe.duo.keep.yell[fly.a] > 3);
    // 演完接着选原来那几个选项，结算卡上多一句
    assert.ok(fly.s.world.event, "还没结：下头还有选项");
    const pick = G("lifeFindEvent")(C, "s3_bridge").options[0].id;
    for (const r of ["qing", "mei"]) G("worldChoose")(fly.s, C, r, pick);
    const e = fly.s.log.at(-1);
    assert.equal(e.duo.out, "fly");
    assert.ok(e.duo.line && !/[{}]/.test(e.duo.line));
    assert.ok(fly.s.memories.some((m) => m.title === "没捏闸的下坡"));
    assert.equal(go(23, { brake: true }).how, "brake");
    assert.equal(go(23, { push: true }).how, "push");
    const lazy = go(23, { seat: false });
    assert.ok(["dab", "crash"].includes(lazy.how) && lazy.msgs.some((m) => m.body.dab || m.body.crash), "后座上的不管，就歪");
  }
  // 电脑坐后座、电脑蹬车都到得了对岸；两边都没人在，掷一回
  for (const seed of [31, 32, 33, 34, 35, 36]) {
    const [s, pe, b, a] = begin(seed, ["mei"]);
    let foot = 0, t = 0;
    for (; t < 120 && !pe.duo.over; t += 0.1) {
      if (a === "qing" && b.phase === "up" && Math.round(t * 10) % 4 === 0) { send(s, "qing", { foot }); foot = 1 - foot; }
      if (b.phase !== "swap" && (a === "qing") === (b.phase === "down")) send(s, "qing", { lean: Math.round(Math.max(-1, Math.min(1, -b.tilt * 2)) * 100) });
      run(s, 0.1);
    }
    assert.ok(pe.duo.over && t < 70, `种子 ${seed}：${t.toFixed(0)} 秒 ${pe.duo.over}`);
  }
  const outs = new Set();
  for (let seed = 1; seed <= 60; seed++) {
    const x = life(seed), pe = put(x, "s3_bridge");
    run(x, 0.3, { online: { qing: false, mei: false } });
    outs.add(pe.duo.over);
  }
  assert.equal(outs.size, 5, [...outs].join());
}

// ---------- 认座位 ----------
{
  const begin = (seed = 41, auto = []) => {
    const s = life(seed), pe = put(s, "u_torch");
    for (const r of ["qing", "mei"]) auto.includes(r) ? G("duoInput")(s, C, r, { auto: true }, true) : send(s, r, { hi: true });
    return [s, pe, pe.duo.torch, pe.duo.lead];
  };
  const spot = (i) => [(i % 4) * 100, Math.floor(i / 4) * 100];
  // 号是蛇形排的：挨着的两号，桌子也挨着；十二张没有重的
  {
    const order = Array.from({ length: 12 }, (_, i) => G("torchOrder")(i));
    assert.equal(new Set(order).size, 12);
    const at = order.map((n, i) => [n, i % 4, Math.floor(i / 4)]).sort((a, b) => a[0] - b[0]);
    for (let n = 1; n < 12; n++) assert.equal(Math.abs(at[n][1] - at[n - 1][1]) + Math.abs(at[n][2] - at[n - 1][2]), 1);
    assert.equal(order[8], 0, "头一号在靠讲台那排的最左边");
  }
  // 各看各的：准考证只有找座位的看得见，桌角的号只有打手电的看得见
  {
    const [s, , t, a] = begin(), z = other(a);
    const view = (r) => G("DUO_TORCH").full(s, C, s.world.event.duo, r);
    assert.equal(view(a).card, "");
    assert.equal(Object.keys(view(a).nos).length, 12);
    assert.equal(view(z).card, G("torchNo")(t, t.want[z]));
    near(view(z).nos, {});
    near(send(s, a, { read: 3 }).msgs, [], "没照着的念不出来");
    near(send(s, a, { beam: spot(3) }).msgs, [{ to: [z], body: { beam: [300, 0], on: true } }]);
    const m = send(s, a, { read: 3 }).msgs;
    near(m.map((x) => [x.to.length, x.body]), [[2, { read: 3, no: G("torchNo")(t, 3) }]]);
    near(Object.keys(view(z).nos), ["3"]);
    near(send(s, z, { beam: spot(1), read: 1, face: 1 }).msgs, [], "找座位的没有手电");
    near(send(s, a, { go: 1 }).msgs, [], "打手电的不走");
    for (const junk of [{ beam: "x" }, { beam: [1] }, { beam: [null, {}] }, { beam: [9e9, -9e9] }, { read: 99 }, { read: 1.5 }, { read: "1" }, { go: 99 }, { go: -1 }, { go: "1" }]) { send(s, a, junk); send(s, z, junk); }
    assert.ok(t.beam.every((x) => Number.isFinite(x) && Math.abs(x) < 5) && t.to === -1);
  }
  // 往脸上晃；摸黑走撞椅子，照着走不撞；走错了听得见是几号；找着了坐下、换手
  {
    const [s, pe, t, a] = begin(), z = other(a);
    t.cat = -1;
    near(send(s, a, { face: 1 }).msgs, [], "手电还没亮");
    send(s, a, { beam: spot(0) });
    near(send(s, a, { face: 1 }).msgs[0].body, { face: z });
    near(send(s, a, { face: 1 }).msgs, [], "晃不了那么快");
    const wrong = [0, 1, 2, 3].find((i) => i !== t.want[z] && i !== 0);
    const go = send(s, z, { go: wrong }).msgs[0].body;
    assert.ok(go.bump && t.bumps[z] === 1);
    near(send(s, z, { go: 0 }).msgs, [], "半道不改主意");
    near(run(s, go.secs + 0.2).msgs.at(-1).body, { at: wrong, no: G("torchNo")(t, wrong) });
    send(s, a, { beam: spot(t.want[z]) });
    const lit = send(s, z, { go: t.want[z] }).msgs[0].body;
    assert.ok(!lit.bump && t.bumps[z] === 1);
    assert.ok(run(s, lit.secs + 0.2).msgs.some((x) => x.body.full?.phase === "sit"));
    assert.ok(run(s, 3).msgs.some((x) => x.body.full?.turn === 1 && x.body.full.holder === z), "换过来打手电");
    send(s, z, { beam: spot(t.want[a]) });
    send(s, a, { go: t.want[a] });
    const e = run(s, 12).entries[0];
    assert.equal(e.duo.out, "read");
    near(e.duo.keep, { bumps: 1, dazzle: { [a]: 1, [z]: 0 }, cat: false, no: { qing: G("torchNo")(t, t.want.qing), mei: G("torchNo")(t, t.want.mei) } });
    assert.ok(e.resonance && s.memories.some((x) => x.title === "一支手电") && pe.duo.over);
  }
  // 猫：光扫着它才有
  {
    const [s, , t, a] = begin();
    t.cat = 6;
    assert.ok(send(s, a, { beam: spot(6) }).msgs.some((m) => m.body.cat === 6 && m.to.length === 2));
    assert.ok(t.met && !send(s, a, { beam: spot(6) }).msgs.some((m) => "cat" in m.body), "只吓一回");
  }
  // 电脑对门打手电、找座位都成；真人什么都不干，影子接着也走得完；两边都没人在，掷一回
  for (const seed of [41, 42, 43, 44, 45, 46]) {
    const [s, pe, t, a] = begin(seed, ["mei"]);
    let sec = 0;
    for (; sec < 120 && !pe.duo.over; sec += 0.1) {
      const mine = (t.turn === 0 ? a : other(a)) === "qing";
      if (t.phase === "find" && t.to < 0) {
        if (!mine && t.said.length >= 2 && G("torchFar")(t, t.want.qing) < 0.75) send(s, "qing", { go: t.want.qing });
        if (mine) { const i = t.said.length < 2 ? [1, 6, 11].find((x) => !t.said.includes(x) && x !== t.want.mei) : t.want.mei; send(s, "qing", t.said.length < 2 ? { beam: spot(i), read: i } : { beam: spot(i) }); }
      }
      run(s, 0.1);
    }
    assert.ok(pe.duo.over && sec > 10 && sec < 60, `种子 ${seed}：${sec.toFixed(0)} 秒 ${pe.duo.over}`);
    assert.equal(t.bumps.mei, 0, "有人念、有人照，电脑不瞎走");
  }
  {
    const s = life(47), pe = put(s, "u_torch");
    for (const r of ["qing", "mei"]) send(s, r, { hi: true });
    run(s, 240, { until: () => pe.duo.over });
    assert.ok(pe.duo.over, "两个人都放着不动，也走得完");
    const outs = new Set();
    for (let seed = 1; seed <= 40; seed++) {
      const x = life(seed);
      put(x, "u_torch");
      const d = run(x, 5, { online: { qing: false, mei: false } }).entries[0];
      assert.ok(d && !/[{}]/.test(d.text), d && d.text);
      outs.add(d.duo.out);
    }
    assert.equal(outs.size, 4, [...outs].join());
  }
}

// ---------- 共一把伞 ----------
{
  const begin = (seed = 61, auto = []) => {
    const s = life(seed), pe = put(s, "u_rain");
    for (const r of ["qing", "mei"]) auto.includes(r) ? G("duoInput")(s, C, r, { auto: true }, true) : send(s, r, { hi: true });
    return [s, pe, pe.duo.rain, pe.duo.lead];
  };
  const calm = (r) => { r.gustAt = 1e9; r.way = []; };
  // 伞往谁那边偏，另一个就湿得快；正着打，两个人湿得一样
  {
    const [s, , r, a] = begin(), z = other(a), side = G("rainSide");
    calm(r);
    run(s, 2);
    assert.ok(r.wet.qing > 0 && Math.abs(r.wet.qing - r.wet.mei) < 1e-9);
    near(send(s, a, { tilt: 100 * side(z) }).msgs, [{ to: [z], body: { tilt: 100 * side(z) } }]);
    near(send(s, z, { tilt: 5 }).msgs, [], "看路的手上没有伞");
    const was = { ...r.wet };
    run(s, 3);
    assert.ok(r.wet[z] - was[z] < 1e-9 && r.wet[a] - was[a] > 0.09, "全给了对方，自己这边全湿");
    // 推回去：偏得少了；连着推不动
    near(send(s, z, { nudge: 1 }).msgs[0].body, { r: z, nudge: 1 });
    assert.ok(Math.abs(G("rainLean")(r)) < 0.5);
    near(send(s, z, { nudge: 1 }).msgs, []);
    near(send(s, a, { nudge: 1, step: 1 }).msgs, [], "举伞的不管看路");
    for (const junk of [{ tilt: "x" }, { tilt: null }, { tilt: 9e9 }, { tilt: NaN }, { step: 5 }, { step: "1" }, { run: 1 }, { run: "x" }]) { send(s, a, junk); send(s, z, junk); }
    assert.ok(Math.abs(r.tilt) <= 1 && [0, 1, 2].includes(r.lane) && !r.run.qing && !r.run.mei);
  }
  // 路上只知道自己湿了多少，到檐下才看见对方
  {
    const [s, pe, r] = begin();
    calm(r);
    run(s, 3);
    const view = (x) => G("DUO_RAIN").full(s, C, pe.duo, x);
    assert.equal(view("qing").wet, null);
    r.wet.mei = 0.9;
    assert.ok(view("qing").s[2] < 50 && view("mei").s[2] === 90);
    run(s, 60, { until: () => r.phase === "door" });
    assert.ok(view("qing").wet.mei >= 90);
  }
  // 水坑：躲开了不湿，踩着了两个人都湿；来车：往马路那边挡住了溅不着，走在铺子跟前也溅不着
  {
    const [s, , r, a] = begin(), z = other(a);
    calm(r);
    r.way = [{ x: 1, at: [1] }, { x: 3, at: [1] }, { x: 5, car: true }, { x: 7, car: true }, { x: 9, car: true }];
    near(send(s, z, { step: 1 }).msgs[0].body, { lane: 2 });
    near(send(s, z, { step: 1 }).msgs, [], "一步一步来");
    const got = [];
    const go = (sec) => got.push(...run(s, sec).msgs.filter((m) => "puddle" in m.body || "car" in m.body).map((m) => m.body));
    go(1.6);
    near(got, [], "躲开了");
    send(s, z, { step: -1 });
    go(2.4);
    near(got, [{ puddle: 1 }]);
    go(2.4);
    send(s, a, { tilt: -60 });
    go(2.4);
    send(s, a, { tilt: 0 });
    send(s, z, { step: -1 });
    go(2.6);
    near(got.slice(1), [{ car: 2, hit: true }, { car: 3, hit: false }, { car: 4, hit: false }]);
    assert.equal(r.splash, 2);
  }
  // 走到半道换手，走完到檐下；一直偏给对方，对方是干的
  {
    const [s, pe, r, a] = begin(), z = other(a), side = G("rainSide");
    calm(r);
    r.way = [];
    send(s, a, { tilt: 100 * side(z) });
    assert.ok(run(s, 25, { until: () => r.turn === 1 }).msgs.some((m) => m.body.full?.phase === "swap"));
    assert.equal(G("rainHolder")(pe.duo), z);
    send(s, z, { tilt: 100 * side(z) });
    const e = run(s, 40).entries[0];
    assert.equal(e.duo.out, "tilt");
    assert.ok(e.duo.keep.wet[z] < 15 && e.duo.keep.wet[a] > 60 && e.text.includes(s.persons[a].name));
    assert.ok(e.resonance && s.memories.some((x) => x.title === "湿了的半边"));
  }
  // 不打了：得两个人都点头，点了还能反悔；头几步不让说
  {
    const [s, , r] = begin();
    near(send(s, "qing", { run: true }).msgs, []);
    run(s, 5.5);
    near(send(s, "qing", { run: true }).msgs.at(-1).body, { r: "qing", run: true });
    send(s, "qing", { run: false });
    send(s, "mei", { run: true });
    assert.equal(r.phase, "walk");
    send(s, "qing", { run: true });
    assert.equal(r.phase, "run");
    const e = run(s, 12).entries[0];
    assert.equal(e.duo.out, "run");
    near(e.duo.keep.wet, { qing: 100, mei: 100 });
  }
  // 电脑对门：替着举替着看都走得完，自己说跑它也跟；两个人放着不动也走得完；没人在掷一回，四样都有
  for (const seed of [61, 62, 63, 64, 65, 66]) {
    const [s, pe, r] = begin(seed, ["mei"]);
    let t = 0;
    for (; t < 90 && !pe.duo.over; t += 0.1) run(s, 0.1);
    assert.ok(pe.duo.over && t > 30 && t < 55, `种子 ${seed}：${t.toFixed(0)} 秒 ${pe.duo.over}`);
    assert.ok(r.wet.qing < 1);
  }
  {
    const [s, pe] = begin(67, ["mei"]);
    run(s, 7);
    send(s, "qing", { run: true });
    run(s, 12);
    assert.equal(pe.duo.over, "run");
    const x = life(68), px = put(x, "u_rain");
    for (const who of ["qing", "mei"]) send(x, who, { hi: true });
    run(x, 240, { until: () => px.duo.over });
    assert.ok(px.duo.over);
    const outs = new Set();
    for (let seed = 1; seed <= 40; seed++) {
      const y = life(seed);
      put(y, "u_rain");
      const d = run(y, 5, { online: { qing: false, mei: false } }).entries[0];
      assert.ok(d && !/[{}]/.test(d.text), d && d.text);
      outs.add(d.duo.out);
    }
    assert.equal(outs.size, 4, [...outs].join());
  }
}

// ---------- 后半夜 ----------
{
  const begin = (seed = 71, auto = []) => {
    const s = life(seed), pe = put(s, "s6_ward");
    for (const r of ["qing", "mei"]) auto.includes(r) ? G("duoInput")(s, C, r, { auto: true }, true) : send(s, r, { hi: true });
    pe.duo.ward.nurse = 25;
    return [s, pe, pe.duo.ward];
  };
  const msgs = (r, k) => r.msgs.filter((m) => k in m.body).map((m) => m.body);
  // 松手就睡，刚睡着叫不醒，过一会儿按下去就醒；睡着了缓过来
  {
    const [s, , w] = begin();
    for (const r of ["qing", "mei"]) send(s, r, { on: true });
    run(s, 4);
    send(s, "mei", { on: false });
    near(msgs(run(s, 1), "asleep"), [{ r: "mei", asleep: true }]);
    near(send(s, "mei", { on: true }).msgs, [], "刚睡着，叫不醒");
    const was = w.mei.tired;
    run(s, 1.5);
    assert.ok(w.mei.asleep && w.mei.tired < was);
    near(send(s, "mei", { on: true }).msgs[0].body, { r: "mei", asleep: false });
    assert.equal(w.mei.naps.length, 1);
    // 手一滑，马上按回来，不算
    send(s, "mei", { on: false });
    run(s, 0.4);
    send(s, "mei", { on: true });
    run(s, 1);
    assert.ok(!w.mei.asleep);
  }
  // 递水：解的是对方的困，不能连着递；睡着的是盖衣服，只盖一回；自己睡着了伸不了手
  {
    const [s, , w] = begin();
    run(s, 5);
    const was = [w.qing.tired, w.mei.tired];
    near(send(s, "qing", { give: 1 }).msgs[0].body, { r: "qing", cup: 1 });
    assert.ok(w.mei.tired < was[1] - 0.3 && w.qing.tired === was[0]);
    near(send(s, "qing", { give: 1 }).msgs, []);
    send(s, "mei", { on: false });
    run(s, 1);
    near(send(s, "mei", { give: 1 }).msgs, []);
    near(send(s, "qing", { give: 1 }).msgs[0].body, { r: "qing", coat: "mei" });
    near(send(s, "qing", { give: 1 }).msgs, []);
    for (const junk of [{ on: "x" }, { on: 1 }, { give: 0 }, { give: null }]) send(s, "qing", junk);
    assert.ok(!w.qing.asleep && w.qing.cups === 1);
  }
  // 护士说的话，睡着的那个听不见；一个睡一个守
  {
    const [s, pe, w] = begin();
    run(s, 5);
    send(s, "mei", { on: false });
    const got = [];
    while (!pe.duo.over && pe.duo.clock < 60) {
      got.push(...run(s, 0.5).msgs);
      if (w.qing.tired > 0.8 && w.phase === "night") w.qing.tired = 0.1;
      if (w.mei.tired < 0.05) w.mei.tired = 0.5;
    }
    near(got.filter((m) => "nurse" in m.body || "hush" in m.body).map((m) => [m.to, m.body]), [[["qing"], { nurse: 1 }], [["mei"], { hush: 1 }]]);
    const dawn = got.filter((m) => m.body.full?.phase === "dawn");
    assert.ok(dawn.length === 2 && dawn.every((m) => m.body.full.naps.mei.length === 1 && m.body.full.naps.mei[0][1] === 420));
    assert.equal(pe.duo.over, "lean");
    near(pe.duo.keep.heard, ["qing"]);
    send(s, "qing", { choice: "watch" });
    assert.ok(s.world.event && !s.world.event.duo?.ward?.naps, "演完了接着是原来那几个选项");
  }
  // 谁都没人递水，撑不住都睡过去；毯子多出来一条
  {
    const [s, pe, w] = begin();
    run(s, 60, { until: () => pe.duo.over });
    assert.equal(pe.duo.over, "blanket");
    assert.ok(w.blanket && w.heard.length === 0);
  }
  // 互相递着水，能撑一宿
  {
    const [s, pe] = begin();
    for (const r of ["qing", "mei"]) send(s, r, { on: true });
    for (let i = 0; i < 12 && !pe.duo.over; i++) { run(s, 4.1); for (const r of ["qing", "mei"]) send(s, r, { give: 1 }); }
    run(s, 10, { until: () => pe.duo.over });
    assert.equal(pe.duo.over, "both");
  }
  // 电脑对门：都走得完；没人在掷一回，四样都有
  for (const seed of [71, 72, 73, 74]) {
    const [s, pe] = begin(seed, ["mei"]);
    send(s, "qing", { on: true });
    run(s, 60, { until: () => pe.duo.over });
    assert.ok(pe.duo.over && pe.duo.keep.cups.mei > 0, "电脑看你困了会递水");
  }
  {
    const outs = new Set();
    for (let seed = 1; seed <= 40; seed++) {
      const y = life(seed), pe = put(y, "s6_ward");
      run(y, 0.3, { online: { qing: false, mei: false } });
      outs.add(pe.duo.over);
    }
    assert.equal(outs.size, 4, [...outs].join());
  }
}

// ---------- 下楼 ----------
{
  const begin = (seed = 81, auto = [], body = { qing: 40, mei: 20 }) => {
    const s = life(seed);
    for (const r of ["qing", "mei"]) s.persons[r].stats.body = body[r];
    s.memories.push({ title: "一只纸船", eventId: "x", turn: 1, age: 8.5, vivid: 3 }, { title: "老了的事", eventId: "x", turn: 99, age: 72, vivid: 3 });
    const pe = put(s, "s7_park");
    for (const r of ["qing", "mei"]) auto.includes(r) ? G("duoInput")(s, C, r, { auto: true }, true) : send(s, r, { hi: true });
    return [s, pe, pe.duo.stairs];
  };
  const down = (s, a, b) => { send(s, a, { step: 1 }); run(s, 0.6); send(s, b, { step: 1 }); run(s, 0.6); };
  // 腿脚好的那个扶，不看种子
  for (const seed of [1, 2, 3, 4]) {
    assert.equal(begin(seed)[2].arm, "qing");
    const [, pe, w] = begin(seed, [], { qing: 10, mei: 30 });
    assert.ok(w.arm === "mei" && pe.duo.lead === "mei");
  }
  // 扶着的先下，靠着的跟；底下没人不往下迈；没站稳不能连着下；胳膊搭上了膝盖少疼一半
  {
    const [s, , w] = begin();
    near(send(s, "mei", { step: 1 }).msgs, [], "下头没人");
    near(send(s, "qing", { on: true }).msgs, [{ to: ["mei"], body: { r: "qing", on: true } }]);
    send(s, "mei", { on: true });
    near(send(s, "qing", { step: 1 }).msgs[0].body, { r: "qing", n: 1, jerk: false });
    near(send(s, "qing", { step: 1 }).msgs, [], "没站稳");
    let was = w.knee;
    near(send(s, "mei", { step: 1 }).msgs[0].body, { r: "mei", n: 1, wall: false });
    const held = w.knee - was;
    run(s, 0.6);
    send(s, "mei", { on: false });
    send(s, "qing", { step: 1 });
    was = w.knee;
    near(send(s, "mei", { step: 1 }).msgs[0].body, { r: "mei", n: 2, wall: true });
    assert.ok(w.knee - was > held * 1.7 && w.walls === 1);
    for (const junk of [{ on: "x" }, { step: 0 }, { tap: null }, { rest: 0 }]) send(s, "qing", junk);
    assert.ok(w.on.qing && w.n.qing === 2);
  }
  // 走快了：差出两级就拽一下，再快也只差两级
  {
    const [s, , w] = begin();
    send(s, "qing", { step: 1 }); run(s, 0.6);
    assert.equal(send(s, "qing", { step: 1 }).msgs[0].body.jerk, true);
    run(s, 0.6);
    near(send(s, "qing", { step: 1 }).msgs, []);
    assert.equal(w.jerks, 1);
  }
  // 灯灭了往下迈，拽一下；靠着的拍一下手，灯亮；扶着的拍不了
  {
    const [s, pe, w] = begin();
    run(s, 9.5);
    assert.ok(pe.duo.clock > w.light);
    near(send(s, "qing", { tap: 1 }).msgs, []);
    near(send(s, "mei", { tap: 1 }).msgs.map((m) => m.body)[0], { clap: 1 });
    assert.equal(send(s, "qing", { step: 1 }).msgs[0].body.jerk, false);
    run(s, 9.5);
    send(s, "mei", { step: 1 });
    assert.equal(send(s, "qing", { step: 1 }).msgs[0].body.jerk, true);
  }
  // 膝盖疼只有自己知道：对方那边只有皱没皱眉头三档
  {
    const [s, , w] = begin();
    w.knee = 0.72;
    const got = run(s, 0.3).msgs.filter((m) => m.body.s);
    assert.ok(got.find((m) => m.to[0] === "mei").body.s[1] > 65 && got.find((m) => m.to[0] === "qing").body.s[1] === 100);
    w.knee = 1;
    send(s, "qing", { step: 1 });
    near(send(s, "mei", { step: 1 }).msgs, [{ to: ["mei"], body: { sore: 1 } }], "疼得迈不动，只告诉自己");
  }
  // 缓台上歇一会儿：说起真有的一件事；捶腿；起身听靠着的；一个缓台坐一回
  {
    const [s, pe, w] = begin();
    for (const r of ["qing", "mei"]) send(s, r, { on: true });
    near(send(s, "qing", { rest: 1 }).msgs, [], "还没到缓台");
    for (let i = 0; i < 6; i++) down(s, "qing", "mei");
    assert.deepEqual(J(w.n), { qing: 6, mei: 6 });
    const m = send(s, "qing", { rest: 1 }).msgs[0].body;
    assert.ok(m.by === "qing" && m.rest.at === 6 && s.memories.some((x) => x.title === m.rest.title && x.age < 60), JSON.stringify(m));
    const was = w.knee;
    send(s, "qing", { tap: 1 });
    assert.ok(w.knee < was && w.rubs === 1);
    near(send(s, "qing", { step: 1 }).msgs, [], "坐着呢");
    near(send(s, "mei", { step: 1 }).msgs[0].body, { up: 1 });
    near(send(s, "mei", { rest: 1 }).msgs, [], "一个缓台坐一回");
    run(s, 0.6);
    while (!pe.duo.over && pe.duo.clock < 200) { send(s, "mei", { tap: 1 }); if (w.knee > 0.8) run(s, 4); down(s, "qing", "mei"); }
    assert.equal(pe.duo.over, "rest");
    near(pe.duo.keep.rests.length, 1);
    // 演完接着选公园那几个选项，结算卡上多一句
    const pick = G("lifeFindEvent")(C, "s7_park").options[0].id;
    for (const r of ["qing", "mei"]) G("worldChoose")(s, C, r, pick);
    const e = s.log[s.log.length - 1];
    assert.ok(e.duo.scene === "stairs" && e.duo.line.includes("歇了一回") && e.duo.line.includes(NAMES.mei + "说起"), e.duo.line);
  }
  // 扶着墙下的、走快了的
  {
    const [s, pe, w] = begin();
    while (!pe.duo.over && pe.duo.clock < 300) { send(s, "mei", { tap: 1 }); if (w.knee > 0.7) run(s, 12); down(s, "qing", "mei"); }
    assert.equal(pe.duo.over, "wall");
  }
  // 电脑对门：扶人、靠人都走得完，歇着的时候给捶腿；谁都不动，等一等就替上；没人在掷一回，四样都有
  for (const [pal, me] of [["mei", "qing"], ["qing", "mei"]]) for (const seed of [81, 82, 83]) {
    const [s, pe, w] = begin(seed, [pal]);
    send(s, me, { on: true });
    for (let i = 0; i < 900 && !pe.duo.over; i++) {
      if (me === w.arm ? w.n.qing === w.n.mei && !w.sit && pe.duo.clock < w.light : w.n.qing > w.n.mei) send(s, me, { step: 1 });
      if (me !== w.arm && pe.duo.clock > w.light) send(s, me, { tap: 1 });
      if (me !== w.arm && w.sit && w.knee < 0.05) send(s, me, { step: 1 });
      run(s, 0.3);
    }
    assert.ok(["one", "rest"].includes(pe.duo.over), pal + " " + pe.duo.over);
    assert.ok(pe.duo.clock > 20 && pe.duo.clock < 110, "一场半分钟到一分多钟：" + pe.duo.clock);
    if (pal === w.arm && w.rests.length) assert.ok(w.rubs > 0);
  }
  {
    const outs = new Set();
    for (let seed = 1; seed <= 60; seed++) {
      const y = life(seed), pe = put(y, "s7_park");
      run(y, 0.3, { online: { qing: false, mei: false } });
      outs.add(pe.duo.over);
    }
    assert.equal(outs.size, 4, [...outs].join());
  }
}

// ---------- 串供：一辈子五场，两个人分开问 ----------
{
  const cases = C.duo.alibi.cases, ids = Object.keys(cases);
  assert.equal(ids.length, 5);
  /** 摆好一场，两边都看完了开场的字。pals 是电脑替着动的 */
  const begin = (id, seed = 91, pals = [], prep = () => {}) => {
    const s = life(seed);
    prep(s);
    const pe = put(s, id);
    G("duoView")(s, C, pe);
    for (const r of pals) G("duoHandOver")(pe, r, false);
    for (const r of ["qing", "mei"]) if (!pals.includes(r)) send(s, r, { hi: true });
    return [s, pe, pe.duo.alibi];
  };
  const inside = (s) => { for (const r of ["qing", "mei"]) send(s, r, { go: 1 }); };
  /** 两个人照 picks（三对）答完，再一句一句翻完 */
  const play = (s, pe, picks) => {
    const w = pe.duo.alibi, msgs = [];
    inside(s);
    for (const [q, m] of picks) { send(s, "qing", { say: q }); send(s, "mei", { say: m }); msgs.push(...run(s, 1.8).msgs); }
    assert.equal(w.phase, "match");
    let entries = [];
    for (let k = 0; k < 3; k++) { for (const r of ["qing", "mei"]) msgs.push(...send(s, r, { flip: 1 }).msgs); const t = run(s, 3.6); msgs.push(...t.msgs); }
    entries = run(s, 5).entries;
    return { msgs, entry: entries.find((e) => e.duo) };
  };

  // 对词儿：各听见一道，不是同一道；对方听见的、第三道，都不发给我
  for (const id of ids) {
    const [s, pe, w] = begin(id);
    const seen = {};
    for (const r of ["qing", "mei"]) seen[r] = send(s, r, { hi: true }).msgs[0].body.full;
    assert.equal(seen.qing.heard, w.asks[w.heard.qing].q);
    assert.notEqual(w.heard.qing, w.heard.mei);
    for (const r of ["qing", "mei"]) for (let n = 0; n < 3; n++) if (n !== w.heard[r]) assert.ok(!JSON.stringify(seen[r]).includes(w.asks[n].q), `${id}：${r} 不该看见第 ${n + 1} 道`);
    assert.equal(seen.qing.plan, undefined, "两个真人：说法自己开口商量，屏幕上不摆");
    assert.equal(seen.qing.who.qing, cases[id].who.qing);
    run(s, 60);
    assert.equal(w.phase, "huddle", "商量多久都不催");
    send(s, "qing", { go: 1 });
    assert.equal(w.phase, "huddle", "一个人说走不算");
    send(s, "mei", { go: 1 });
    assert.equal(w.phase, "ask");
    assert.ok(!pe.duo.over);
  }

  // 分开问：两边同一道、纸片先后一样；答了什么不漏；说出去收不回来
  {
    const [s, pe, w] = begin("u_alibi_ball");
    inside(s);
    const kick = w.asks.findIndex((a) => a.id === "kick");
    assert.ok(kick >= 0, "「最后一脚谁踢的」非问不可");
    const view = (r) => send(s, r, { hi: true }).msgs[0].body.full;
    for (let n = 0; n < 3; n++) {
      const q = view("qing"), m = view("mei");
      assert.equal(q.q, m.q);
      if (n === kick) {
        const at = w.asks[n].slips.findIndex((x) => x.of === "qing");
        assert.equal(q.slips[at], "我踢的");
        assert.equal(m.slips[at], NAMES.qing + "踢的", "同一张纸片，两个人嘴里的说法");
      }
      const said = send(s, "qing", { say: 2 }).msgs;
      near(said, [{ to: ["qing", "mei"], body: { ans: "qing" } }], "只说答了，不说答的什么");
      near(send(s, "qing", { say: 0 }).msgs, [], "说出去的话收不回来");
      assert.equal(w.ans.qing[n], 2);
      const peek = view("mei");
      assert.ok(peek.done.qing && peek.mine === -1 && !JSON.stringify(peek).includes('"ans"'));
      near(send(s, "mei", { say: 7 }).msgs, [], "没有这张");
      send(s, "mei", { say: 1 });
      run(s, 1.8);
    }
    // 对口供：没翻开的看不见
    const m = view("mei");
    assert.equal(m.phase, "match");
    near(m.rows.map((x) => x.a), [{}, {}, {}]);
    const one = send(s, "qing", { flip: 1 }).msgs[0].body;
    near(Object.keys(one.now.a), ["qing"]);
    assert.equal(one.now.same, undefined);
    const two = send(s, "mei", { flip: 1 }).msgs[0].body;
    assert.equal(two.now.same, false);
    assert.ok(two.now.line);
    assert.ok(!pe.duo.over);
  }

  // 咳嗽：一下一声，数着来；隔一阵算另一回；第二回大人起疑，第三回端水，从此咳不成了；换一道题重新数
  {
    const [s, , w] = begin("u_alibi_class");
    near(send(s, "mei", { cough: 1 }).msgs.map((m) => m.body), [{ cough: 1, r: "mei" }], "楼道里也咳得，那是在对暗号");
    run(s, 3);
    inside(s);
    assert.equal(w.cough.mei.used, 0, "楼道里咳的不算");
    const hack = (r) => { const t = send(s, r, { cough: 1 }).msgs.map((m) => m.body); run(s, 0.5); return t; };
    near([hack("qing"), hack("qing")].flat(), [{ cough: 1, r: "qing" }, { cough: 2, r: "qing" }]);
    run(s, 2);
    const again = hack("qing");
    assert.equal(again[0].sus, 1);
    assert.equal(again[1].cough, 1, "另一阵，从一数起");
    run(s, 2);
    near(hack("qing").map((x) => x.sus), [2], "水端来了，这一声咽回去了");
    near(hack("qing"), []);
    assert.equal(send(s, "qing", { hi: true }).msgs[0].body.full.wet, true);
    assert.equal(hack("mei")[0].cough, 1, "TA 还咳得");
    for (let i = 0; i < 9; i++) hack("mei");
    assert.equal(w.cough.mei.n, 6, "一阵最多六声");
  }

  // 四种收场都到得了；一句没对上的亲近给得最多；长卷里留着两份口供
  {
    const close = {};
    for (const [out, picks] of [["all", [[0, 0], [1, 1], [2, 2]]], ["two", [[0, 0], [1, 1], [2, 0]]], ["one", [[0, 0], [1, 2], [2, 0]]], ["none", [[0, 1], [1, 2], [2, 0]]]]) for (const id of ids) {
      const [s, pe] = begin(id);
      const { entry, msgs } = play(s, pe, picks);
      assert.equal(entry.duo.out, out, id);
      assert.equal(entry.text, cases[id].outs[out].text);
      assert.equal(entry.duo.keep.rows.length, 3);
      assert.equal(entry.duo.keep.event, id);
const words = [entry.text, ...entry.duo.keep.rows.flatMap((x) => [x.q, x.a.qing, x.a.mei]), ...msgs.filter((m) => m.body.now?.line).map((m) => m.body.now.line)];
      for (const t of words) assert.ok(t && !/[{}]|undefined|null|NaN/.test(t), `${id}：${t}`);
      close[out] = (cases[id].outs[out].bond || {}).close || 0;
      const lines = msgs.filter((m) => m.body.now && m.body.now.same).map((m) => m.body.now.line);
      assert.equal(new Set(lines).size, lines.length, "对上了几句，大人几句话不重样");
      assert.ok(close.none === undefined || close.none >= close.all);
    }
  }

  // 都抢着认、都往对方身上推：大人各有各的话
  {
    const row = (q, m) => {
      const [s, pe, w] = begin("u_alibi_ball");
      inside(s);
      const k = w.asks.findIndex((a) => a.id === "kick"), at = (r) => w.asks[k].slips.findIndex((x) => x.of === r);
      for (let n = 0; n < 3; n++) { send(s, "qing", { say: n === k ? at(q) : 2 }); send(s, "mei", { say: n === k ? at(m) : 2 }); run(s, 1.8); }
      for (let n = 0; n < k; n++) { for (const r of ["qing", "mei"]) send(s, r, { flip: 1 }); run(s, 3.6); }
      send(s, "qing", { flip: 1 });
      return [send(s, "mei", { flip: 1 }).msgs[0].body.now, w.asks[k]];
    };
    const [both, a] = row("qing", "mei"), [blame, b] = row("mei", "qing");
    assert.equal(both.line, a.mine);
    near(both.a, { qing: "我踢的", mei: "我踢的" }, "字一样，说的不是一个人");
    assert.equal(both.same, false);
    assert.equal(blame.line, b.blame);
  }

  // 老了那场：问的是这一世真演过的；最后一道是七岁那道原题，当年各说的什么摆在旁边
  {
    const past = (s) => {
      const add = (scene, id, keep) => s.log.push({ turn: 3, age: 7, label: "", kind: "mirror", text: "", events: { qing: id, mei: id }, choices: {}, resonance: true, duo: { scene, out: "x", keep } });
      add("alibi", "u_alibi_ball", { rows: [{ id: "kick", q: "", a: { qing: "我踢的", mei: "我踢的" }, same: false }] });
      for (const x of ["bike", "torch", "rain"]) add(x, "u_" + x);
    };
    const [s, pe, w] = begin("u_alibi_memory", 92, [], past);
    assert.equal(w.asks[2].id, "kick");
    near(w.asks[2].then, { qing: "我踢的", mei: "我踢的" });
    const { entry, msgs } = play(s, pe, [[0, 0], [1, 1], [0, 0]]);
    assert.equal(entry.duo.out, "all");
    near(entry.duo.keep.rows[2].then, { qing: "我踢的", mei: "我踢的" });
    near(msgs.filter((m) => m.body.now && m.body.row === 2).at(-1).body.now.then, { qing: "我踢的", mei: "我踢的" });
    // 长卷是空的（老存档）：照样凑得出三道
    const [, , bare] = begin("u_alibi_memory", 93, [], (x) => { x.log.length = 0; });
    assert.equal(new Set(bare.asks.map((x) => x.q)).size, 3);
    for (const x of bare.asks) assert.equal(new Set(x.slips.map((y) => JSON.stringify(y))).size, 3);
  }

  // 电脑对门：自己听见的那道点给它看，它也说一声；说好的多半照着说；你咳几声它跟第几张；它咳的你数得出来
  {
    let kept = 0, followed = 0, asked = 0, led = 0, n = 0;
    for (let seed = 1; seed <= 40; seed++) for (const [me, pal] of [["qing", "mei"], ["mei", "qing"]]) {
      const [s, pe, w] = begin(ids[seed % 4], seed, [pal]);
      const f = send(s, me, { hi: true }).msgs[0].body.full;
      assert.equal(f.plan.length, 3);
      send(s, me, { tell: 2 });
      assert.ok(run(s, 3).msgs.some((m) => m.body.says && m.to[0] === me && m.body.says.slip));
      send(s, me, { go: 1 });
      run(s, 1.2);
      assert.equal(w.phase, "ask");
      for (let k = 0; k < 3; k++) {
        const told = w.heard[me] === k ? w.told[me] : w.heard[pal] === k ? w.told[pal] : undefined;
        if (told === undefined) { for (let i = 0; i < 2; i++) { send(s, me, { cough: 1 }); run(s, 0.4); } asked++; }
        const t = run(s, 6, { until: () => w.ans[pal].length > k });
        if (told === undefined) { if (w.ans[pal][k] === 1) followed++; } else { n++; if (w.ans[pal][k] === told) kept++; }
        led += t.msgs.filter((m) => m.body.cough && m.body.r === pal).length;
        send(s, me, { say: told ?? 1 });
        run(s, 2);
      }
      const end = run(s, 50);
      assert.ok(end.entries.some((e) => e.duo), "对面替着翻，自己不翻也走得完");
      assert.equal(s.world.event, null);
    }
    assert.ok(kept / n > 0.8 && kept < n, `说好的它照着说 ${kept}/${n}，偶尔说秃噜`);
    assert.ok(followed / asked > 0.9, `听得懂咳嗽 ${followed}/${asked}`);
    let told = 0, right = 0;
    for (let seed = 1; seed <= 60; seed++) {
      const [s, , w] = begin("u_alibi_class", seed, ["mei"]);
      send(s, "qing", { go: 1 });
      run(s, 1.2);
      while (w.phase === "ask") {
        const k = w.n;
        let c = 0;
        if (w.heard.qing !== k && w.heard.mei !== k) for (const m of run(s, 14, { until: () => w.ans.mei.length > k }).msgs) if (m.body.cough) c = m.body.cough;
        if (c && w.ans.mei.length > k) { told++; if (w.ans.mei[k] === c - 1) right++; }
        send(s, "qing", { say: c ? c - 1 : 0 });
        run(s, 6, { until: () => w.n !== k || w.phase !== "ask" });
      }
    }
    assert.ok(told > 8 && right === told, `它咳几声就是第几张：${right}/${told}`);
  }

  // 一个人不动：钟等着；掉线了替上；两边都不在，掷一回，四样都有
  {
    const [s, pe, w] = begin("u_alibi_ball");
    inside(s);
    send(s, "qing", { say: 0 });
    run(s, 20);
    assert.equal(w.ans.mei.length, 0, "对面还在想，不替他答");
    const t = run(s, 120, { online: { qing: true, mei: false } });
    assert.ok(t.entries.length || s.world.event === null || pe.duo.over || w.ans.mei.length > 0, "掉线了，有人替他说下去");
    const outs = new Set();
    for (let seed = 1; seed <= 80; seed++) {
      const y = life(seed), p = put(y, ids[seed % 5]);
      run(y, 0.3, { online: { qing: false, mei: false } });
      outs.add(p.duo.over);
    }
    assert.equal(outs.size, 4, [...outs].join());
  }
  // 中途存盘再读回来，接着演的是同一场
  {
    const [s] = begin("u_alibi_teacher");
    inside(s);
    const y = J(s);
    for (const x of [s, y]) { G("duoInput")(x, C, "qing", { say: 1 }); G("duoInput")(x, C, "mei", { say: 1 }); run(x, 2); }
    assert.equal(JSON.stringify(s), JSON.stringify(y));
  }
}

console.log("✓ 双人戏：串供（各听见一道、答了什么不漏、咳嗽、四种收场、老了那道原题、电脑对门听得懂咳嗽）");
console.log("✓ 双人戏：下楼（谁扶谁看腿脚、一前一后、拽了一下、灯、膝盖、歇着说起从前、捶腿、电脑对门）");
console.log("✓ 双人戏：后半夜（松手就睡、递水、盖衣服、护士的话各听各的、多出来的毯子、电脑对门）");
console.log("✓ 双人戏：共一把伞（偏给谁谁不淋、推回去、水坑、来车、换手、檐下才看见、收了伞跑、电脑对门）");
console.log("✓ 双人戏：认座位（各看各的、念号、照着走、摸黑撞椅子、晃脸、猫、换手、电脑对门）");
console.log("✓ 双人戏：骑车过桥（换着踩、踩空、管平衡、下来推、换人、捏闸、喊、摔了、接着选、电脑对门）");
console.log("✓ 双人戏：头一回牵手（灯照见缩手、蹭一下、牵上、捏一下、楼门口、走过了头、电脑对门）");
console.log("✓ 双人戏：传纸条（两个人、影子、电脑对门、旧安装包、老师回头、排日子）");
