// 第二世不重样（src/again.ts，docs/DUET.md 第十一节）：换另一个人先来、每场一处头一世没有的小岔、串供抽没问过的题、画带过去、见过的老事让开。
import assert from "node:assert/strict";
import { G, C, J, NAMES } from "./harness.mjs";

const ON = { qing: true, mei: true };
const ROLES = ["qing", "mei"];
const other = (r) => (r === "qing" ? "mei" : "qing");
const INK = ["q7s7s8t8t9u9u", "m1a2b3c4d5e6f"];

/** 一份传承：上一世的小传里带着这几样 */
const LG = (page) => ({ ...J(G("legacyNew")()), lives: 1, past: [{ life: 1, ending: "e_reunited", names: NAMES, memories: [], ...page }] });
function life(seed, legacy) {
  const s = G("lifeCreate")(seed, C, legacy);
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  s.world.fate = { mirror: null, qing: null, mei: null };
  return s;
}
const EVENT = { note: "u_note", hands: "u_hands", bike: "s3_bridge", torch: "u_torch", rain: "u_rain", ward: "s6_ward", stairs: "s7_park", alibi: "u_alibi_ball" };
const key = (scene) => (scene === "alibi" ? EVENT.alibi : scene);
/** 摆好一场。past 是上一世怎么演的（null 就是头一回）；pals 是电脑替着动的 */
function begin(scene, past, { seed = 7, pals = [], prep = () => {} } = {}) {
  const s = life(seed, past ? LG({ duo: { [key(scene)]: past } }) : undefined);
  prep(s);
  const pe = (s.world.event = { eventId: EVENT[scene], kind: "mirror", roles: ["qing", "mei"], choices: {}, shadow: [] });
  G("duoView")(s, C, pe);
  for (const r of pals) G("duoHandOver")(pe, r, false);
  const fulls = {};
  for (const r of ROLES) if (!pals.includes(r)) fulls[r] = send(s, r, { hi: true }).msgs.find((m) => m.body.full && m.to[0] === r)?.body.full;
  for (const r of ROLES) if (!pals.includes(r)) fulls[r] = send(s, r, { hi: true }).msgs.find((m) => m.body.full).body.full;
  return [s, pe, pe.duo[scene], fulls];
}
const send = (s, role, body) => G("duoInput")(s, C, role, body);
function run(s, sec, { online = ON, until = () => false, each = () => {} } = {}) {
  const msgs = [], entries = [];
  for (let i = 0; i < Math.round(sec * 10) && s.world.event && !until(); i++) {
    each();
    const t = G("worldAdvance")(s, C, 0.1, online, null);
    msgs.push(...(t.duo ?? []));
    entries.push(...t.entries);
  }
  return { msgs, entries };
}
const bodies = (msgs, k) => msgs.map((m) => m.body).filter((b) => k in b);

// ---------- 头一世：一样也没有；第二世：换另一个人先来 ----------
for (const scene of Object.keys(EVENT)) {
  const [, first] = begin(scene, null);
  assert.equal(first.duo.again, undefined, `${scene} 头一回`);
  for (const lead of ROLES) for (const seed of [1, 2, 3]) {
    const [s, pe, , f] = begin(scene, { lead, out: "x" }, { seed, prep: (s) => { for (const r of ROLES) s.persons[r].stats.body = 40; } });
    assert.equal(pe.duo.lead, other(lead), `${scene} 上一世是 ${lead} 拿的头一样家什`);
    assert.ok(pe.duo.again && f.qing.again && f.mei.again);
    assert.equal(G("duoView")(s, C, pe).again, true);
  }
  assert.ok(C.duo[scene].again.length <= 30);
}

// ---------- 传纸条：头一张里有上回那张，纸背面透着印子，只有画的人看得见 ----------
{
  const past = { lead: "mei", out: "clear", word: "@", ink: INK };
  const [s, , n, f] = begin("note", past);
  const at = f.qing.mark;
  assert.equal(n.picks[at], "@mei", "上一世画的是对方，这一世画的还是对方：名字换了人");
  assert.equal(f.mei.mark, -1);
  assert.deepEqual(J([f.qing.old, f.mei.old]), [[], []], "还没挑，不透");
  const got = Object.fromEntries(send(s, "qing", { pick: at }).msgs.filter((m) => m.body.full).map((m) => [m.to[0], m.body.full]));
  assert.deepEqual(J(got.qing.old), INK);
  assert.deepEqual(J(got.mei.old), [], "猜的人看不见");
  assert.ok(!JSON.stringify(got.mei).includes(INK[0]));
  send(s, "qing", { ink: "7s7s8t8t", n: 1 });
  const shown = send(s, "mei", { guess: got.mei.tiles.indexOf(NAMES.mei) }).msgs.filter((m) => m.body.full);
  assert.ok(shown.every((m) => JSON.stringify(m.body.full.old) === JSON.stringify(INK)), "亮出来了，两个人都看得见");
  const t = run(s, 90, { online: { qing: false, mei: false } });
  const e = t.entries.find((x) => x.duo);
  assert.equal(e.duo.out, "same");
  // 挑了别的：没有印子，照头一世的收场
  const [y, , m2, g] = begin("note", past);
  const no = send(y, "qing", { pick: (g.qing.mark + 1) % 3 }).msgs.find((m) => m.to[0] === "qing").body.full;
  assert.deepEqual(J(no.old), []);
  assert.notEqual(m2.word, "@mei");
  // 词表里没有了的词，当没有
  assert.equal(begin("note", { lead: "mei", out: "clear", word: "没有这个词", ink: INK })[2].old, undefined);
}

// ---------- 骑车：下桥那道坎，一块儿喊着就飞过去，不然颠一下 ----------
{
  const down = (yells, past = { lead: "mei", out: "fly" }, brake = false) => {
    const [s, pe, b, f] = begin("bike", past);
    Object.assign(b, { phase: "down", pos: 12, v: 2, since: pe.duo.clock });
    for (const r of yells) send(s, r, { yell: true });
    if (brake) for (const r of ROLES) send(s, r, { brake: true });
    b.tilt = 0;
    const t = run(s, 6, { until: () => b.pos >= 15.1, each: () => { b.tilt *= 0.5; } });
    return { b, f, bump: bodies(t.msgs, "bump"), s };
  };
  const both = down(ROLES);
  assert.equal(both.f.qing.bump, 15);
  assert.deepEqual(J(both.bump), [{ bump: 1 }]);
  assert.ok(both.b.hopped && !both.b.bump);
  const one = down(["qing"]);
  assert.deepEqual(J(one.bump), [{ bump: 0 }]);
  assert.ok(Math.abs(one.b.tilt) > Math.abs(both.b.tilt) + 0.2, "没喊齐，歪一下");
  assert.ok(Math.abs(down([], undefined, true).b.tilt) < Math.abs(down([]).b.tilt), "捏着闸过坎，歪得少");
  const first = down(ROLES, null);
  assert.equal(first.f.qing.bump, 0);
  assert.equal(first.bump.length, 0, "头一世没有坎");
}

// ---------- 牵手：灯底下谁也没缩，灯自己灭了；只伸着一只的照样照见 ----------
{
  const walk = (past, hold) => {
    const [s, pe, h] = begin("hands", past);
    h.next = pe.duo.clock;
    const t = run(s, 2, { each: () => { for (const r of hold) if (h.stun[r] <= pe.duo.clock) send(s, r, { p: 60 }); } });
    return { h, t };
  };
  const again = walk({ lead: "mei", out: "door" }, ROLES);
  assert.deepEqual(J(bodies(again.t.msgs, "blown").map((b) => [b.lit, b.blown])), [[0, 1]]);
  assert.equal(again.h.blown, 1);
  assert.equal(bodies(again.t.msgs, "shy").length, 0);
  const one = walk({ lead: "mei", out: "door" }, ["qing"]);
  assert.equal(one.h.blown, undefined);
  assert.ok(bodies(one.t.msgs, "shy").some((b) => b.shy === "qing"), "TA 没伸，你叫灯照见了");
  assert.ok(bodies(walk(null, ROLES).t.msgs, "shy").length >= 1, "头一世：灯底下就得缩");
}

// ---------- 认座位：猫不跑，领着去 ----------
{
  const [s, pe, t] = begin("torch", { lead: "mei", out: "read" });
  assert.ok(t.cat >= 0 && t.cat !== t.want.qing && t.cat !== t.want.mei, "猫一定在，不在该坐的那两张上");
  const from = t.cat;
  const aim = (i) => ({ beam: [(i % 4) * 100, Math.floor(i / 4) * 100] });
  const m = bodies(send(s, "qing", aim(from)).msgs, "cat");
  assert.deepEqual(J(m), [{ cat: from, to: t.want.mei }]);
  assert.equal(bodies(send(s, "qing", aim(t.want.mei)).msgs, "cat").length, 0, "领着呢，再照它也不动");
  assert.equal(send(s, "mei", { hi: true }).msgs[0].body.full.cat, t.want.mei, "断线回来还蹲在那儿");
  send(s, "mei", { go: t.want.mei });
  run(s, 30, { until: () => pe.duo.torch.turn === 1 });
  assert.equal(send(s, "qing", { hi: true }).msgs[0].body.full.cat, -1, "换过手，得再找着它一回");
  assert.deepEqual(J(bodies(send(s, "mei", aim(t.want.qing)).msgs, "cat")), [{ cat: t.want.qing, to: t.want.qing }], "它先到了");
  send(s, "qing", { go: t.want.qing });
  const e = run(s, 40).entries.find((x) => x.duo);
  assert.equal(e.duo.out, "guide");
  assert.equal(e.duo.keep.guided, 2);
}

// ---------- 共一把伞：补丁漏在谁肩上谁湿；举伞的转一转就换到另一边 ----------
{
  const [s, , r, f] = begin("rain", { lead: "mei", out: "half" });
  assert.equal(f.qing.leak, "mei", "起头漏在看路的那边");
  const soak = (sec) => { const a = J(r.wet); run(s, sec); return ROLES.map((x) => r.wet[x] - a[x]); };
  const a = soak(1);
  assert.deepEqual(J(send(s, "mei", { turn: 1 }).msgs), [], "看路的转不了");
  assert.deepEqual(J(send(s, "qing", { turn: 1 }).msgs), [{ to: ROLES, body: { leak: "qing", r: "qing" } }]);
  assert.deepEqual(J(send(s, "qing", { turn: 1 }).msgs), [], "刚转过");
  const b = soak(1);
  assert.ok(a[1] > a[0] && b[0] > b[1], `${a} → ${b}`);
  run(s, 60, { until: () => r.turn === 1 && r.phase === "walk" });
  if (r.leak === "mei") { send(s, "mei", { turn: 1 }); run(s, 1); }
  send(s, "mei", { turn: 1 });
  const e = run(s, 60).entries.find((x) => x.duo);
  assert.equal(e.duo.out, "patch", JSON.stringify(e.duo.keep));
  assert.deepEqual(J(send(begin("rain", null)[0], "qing", { turn: 1 }).msgs), [], "头一世的伞不漏");
  assert.equal(begin("rain", null)[3].qing.leak, "");
}

// ---------- 后半夜：上回守着的先困 ----------
{
  const [, , w, f] = begin("ward", { lead: "qing", out: "lean", kept: "mei" });
  assert.equal(f.qing.owed, "mei", "看的是谁真守了一宿，不是谁先来");
  assert.ok(w.mei.tired > w.qing.tired);
  const [s, , v] = begin("ward", { lead: "qing", out: "lean", kept: "mei" });
  send(s, "qing", { on: true });
  const e = run(s, 70, { each: () => { if (v.mei.asleep) return; send(s, "qing", { on: true }); } });
  const how = [e.entries.find((x) => x.duo)?.duo.out ?? s.world.event.duo.over, v.mei.slept, v.qing.slept];
  assert.ok(v.mei.slept > v.qing.slept, `上回守着的这回睡了：${how}`);
}

// ---------- 下楼：第二个缓台上换过来扶 ----------
{
  const [s, pe, w] = begin("stairs", { lead: "mei", out: "rest" }, { prep: (s) => { s.persons.qing.stats.body = 40; s.persons.mei.stats.body = 37; } });
  assert.equal(w.arm, "qing");
  const step = (a, b) => { send(s, a, { step: 1 }); run(s, 0.6); send(s, b, { step: 1 }); run(s, 0.6); };
  for (const r of ROLES) send(s, r, { on: true });
  while (w.n.mei < 6) { w.knee = 0; step("qing", "mei"); }
  send(s, "qing", { rest: 1 });
  assert.deepEqual(J(send(s, "mei", { swap: 1 }).msgs), [], "头一个缓台上还不行");
  while (w.n.mei < 12) { w.knee = 0; step("qing", "mei"); }
  assert.deepEqual(J(send(s, "mei", { swap: 1 }).msgs), [], "得坐下");
  send(s, "mei", { rest: 1 });
  assert.deepEqual(J(send(s, "qing", { swap: 1 }).msgs), [], "扶着的说了不算");
  const m = send(s, "mei", { swap: 1 }).msgs.filter((x) => x.body.full);
  assert.equal(m.length, 2);
  assert.ok(m.every((x) => x.body.full.arm === "mei" && x.body.full.swapped && !x.body.full.sit));
  for (const r of ROLES) send(s, r, { on: true });
  while (w.n.qing < 18) { w.knee = 0; step("mei", "qing"); }
  run(s, 6);
  assert.equal(pe.duo.over, "swap");
  // 腿脚差得多的，还是好的那个扶
  assert.equal(begin("stairs", { lead: "qing", out: "rest" }, { prep: (s) => { s.persons.qing.stats.body = 40; s.persons.mei.stats.body = 20; } })[2].arm, "qing");
}

// ---------- 串供：先抽没问过的；旧纸条只有先蹲下的那个看得见 ----------
{
  const all = C.duo.alibi.cases.u_alibi_ball.asks.map((a) => a.id);
  for (let seed = 1; seed <= 20; seed++) {
    const [, , w] = begin("alibi", null, { seed });
    const asks = w.asks.map((a) => a.id);
    const [, pe, x, f] = begin("alibi", { lead: "mei", out: "two", asks }, { seed });
    assert.equal(x.asks.filter((a) => asks.includes(a.id)).length, Math.max(0, 6 - all.length), `种子 ${seed}：上一世问过的不问`);
    assert.equal(f[pe.duo.lead].found, x.asks[2].q);
    assert.equal(f[other(pe.duo.lead)].found, undefined, "旧纸条只有一个人捡着");
    assert.ok(!JSON.stringify(f[other(pe.duo.lead)]).includes(x.asks[2].q));
  }
}

// ---------- 两个人都不在，掷一回：第二世才有的那种都走得到；重开房间接着是同一场 ----------
{
  const FORK = { note: "same", bike: "hop", hands: "dark", torch: "guide", rain: "patch", ward: "owed", stairs: "swap" };
  for (const [scene, out] of Object.entries(FORK)) {
    const outs = new Set(), first = new Set();
    for (let seed = 1; seed <= 40; seed++) for (const [past, set] of [[{ lead: "qing", out: "x", word: "@", ink: INK }, outs], [null, first]]) {
      const [s, pe] = begin(scene, past, { seed, pals: ROLES });
      run(s, 0.3, { online: { qing: false, mei: false } });
      set.add(pe.duo.over ?? s.log.at(-1).duo.out);
    }
    assert.ok(outs.has(out), `${scene}：${[...outs]}`);
    assert.ok(outs.size > 1, `${scene} 也不总是它`);
    assert.ok(!first.has(out), `${scene} 头一世走不到 ${out}`);
    assert.ok(C.duo[scene].outs[out].text.length <= 48);
  }
  for (const scene of Object.keys(EVENT)) {
    const [s] = begin(scene, { lead: "qing", out: "x", word: "@", ink: INK }, { pals: ["mei"] });
    run(s, 4);
    const y = J(s);
    run(s, 6); run(y, 6);
    assert.equal(JSON.stringify(s), JSON.stringify(y), scene);
  }
}

// ---------- 走完一世抄下来的那一页 ----------
{
  const s = life(5);
  const duo = (scene, eventId, more) => s.log.push({ turn: 1, age: 9, kind: "mirror", events: { qing: eventId, mei: eventId }, text: "", duo: { scene, lead: "qing", out: "x", auto: [], ...more } });
  duo("note", "u_note", { keep: { sheets: [{ by: "qing", id: "@mei", word: "梅", ink: ["q" + "7s7s".repeat(700)], wrong: [], how: "got" }] } });
  duo("alibi", "u_alibi_ball", { keep: { rows: [{ id: "kick" }, { id: "saw" }] } });
  duo("ward", "s6_ward", { keep: { naps: { qing: [[10, 200]], mei: [] } } });
  const loose = C.events.find((e) => e.kind === "solo" && !e.duo && !e.chapter).id;
  s.log.push({ turn: 2, age: 9, kind: "solo", events: { qing: loose }, text: "" }, { turn: 3, age: 9, kind: "mirror", events: { qing: "s6_ward", mei: "s6_ward" }, text: "" });
  s.log.push({ turn: 4, age: 80, kind: "back", events: {}, text: "", back: { by: "mei", who: "qing", ink: ["m7s7s8t8t"], place: "pill", put: "x", how: "lost", age: 80 } });
  s.log.push({ turn: 5, age: 81, kind: "back", events: {}, text: "", back: { by: "mei", who: "qing", ink: ["m1111"], place: "pill", put: "x", how: "felt", age: 81 } });
  const page = {};
  G("againKeep")(s, C, page);
  assert.equal(page.duo.note.word, "@");
  assert.ok((page.duo.note.ink[0].length - 1) / 4 <= G("AGAIN_POINTS") + 1, "画抽稀了");
  assert.deepEqual(J(page.duo.u_alibi_ball.asks), ["kick", "saw"]);
  assert.equal(page.duo.ward.kept, "mei");
  assert.deepEqual(J(page.did), [loose], "主线和双人戏不记在见过的里头");
  assert.deepEqual(J(page.back), { mei: { ink: ["m7s7s8t8t"], lost: true } }, "没看着的那张优先");
  assert.ok(JSON.stringify(page).length < 3000, `一页 ${JSON.stringify(page).length} 字节`);
  // 再早的一世：画、见过什么不留，谁先来的留着
  const old = G("againFade")(page);
  assert.ok(!old.back && !old.did && !old.duo.note.ink && old.duo.note.word === "@" && old.duo.u_alibi_ball.asks.length === 2);
  assert.ok(page.back && page.duo.note.ink, "不改传进来的那一页");
  // 发给客户端的不带这几样：到最后也没让对方看着的画，不能从快照里漏出去
  const sight = JSON.stringify(G("againSight")(LG({ ...J(page), nick: { qing: "门牙" } })));
  assert.ok(!sight.includes("7s7s") && !sight.includes("u_alibi_ball") && !sight.includes(loose) && sight.includes("门牙"));
  // 内容删了以后
  const y = life(5, LG({ duo: { u_gone: { lead: "qing", out: "x" }, note: { lead: "qing", out: "x" } }, did: [loose, "gone"] }));
  const notes = [];
  G("againRepair")(y, C, notes);
  assert.deepEqual(Object.keys(y.legacy.past[0].duo), ["note"]);
  assert.deepEqual(J(y.legacy.past[0].did), [loose]);
}

// ---------- 见过的老事少来 ----------
{
  const W = G("againWeight");
  assert.equal(W([], "a"), 1);
  assert.equal(W(["a"], "b"), 1);
  assert.ok(W(["a"], "a") > 0 && W(["a"], "a") < 0.2, "少来，不是不来");
}

// ---------- 一二三：排满了剩下的留给下一世，接着那一世先排没演过的，一件不重 ----------
{
  const thing = (stage) => C.events.filter((e) => e.stage === stage && e.tandem), quota = G("TALK_QUOTA");
  for (const stage of ["childhood", "teen", "young", "middle"]) {
    const all = thing(stage), n = quota[stage].tandem, t = G("lifeTimeAt")(0), seen = {};
    assert.ok(all.length >= n * 3, `${stage} 的一二三要备够三世：${all.length} 件，一世排 ${n}`);
    const at = { ...t, stage };
    for (let i = 0; i < n; i++) seen[all[i].id] = true;
    assert.ok(all.every((e) => !G("tandemLoose")(e)), `${stage} 的有保底，随机那一格不抽`);
    assert.equal(G("tandemToday")(life(1), C, { ...at, age: G("TALK_UNTIL")[stage] }, seen, () => true), null, `${stage} 排满了就不再来`);
    // 接着那一世：到了这个年纪的末尾，不管种子，排的都是没演过的
    for (let seed = 1; seed <= 30; seed++) {
      const s = life(seed, LG({ did: all.slice(0, n).map((e) => e.id) })), now = {};
      for (let i = 0; i < n; i++) {
        const id = G("tandemToday")(s, C, { ...at, age: G("TALK_UNTIL")[stage] }, now, () => true);
        assert.ok(id && !seen[id] && !now[id], `${stage} 第 ${i + 1} 件：${id}`);
        now[id] = true;
      }
    }
  }
  assert.ok(thing("old").every((e) => G("tandemLoose")(e)), "老年不保底，照旧随机碰");
}

console.log("✓ 第二世不重样：一二三不重、换手、七处小岔、串供不重题、旧纸条、掷一回也走得到、那一页记了什么、见过的让开");
