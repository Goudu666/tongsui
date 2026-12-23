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
    let foot = 0, t = 0, over = false;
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

console.log("✓ 双人戏：骑车过桥（换着踩、踩空、管平衡、下来推、换人、捏闸、喊、摔了、接着选、电脑对门）");
console.log("✓ 双人戏：头一回牵手（灯照见缩手、蹭一下、牵上、捏一下、楼门口、走过了头、电脑对门）");
console.log("✓ 双人戏：传纸条（两个人、影子、电脑对门、旧安装包、老师回头、排日子）");
