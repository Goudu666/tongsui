// 选完以后多出来的那几句（docs/DRAMA.md）。
// 钉住：关掉它一辈子逐字节不变 / 从前选了什么、老了照着说 / 自己写过字的不念兜底的信 / 每一句都有人说得出来、长短合适 /
// 弹卡之前什么也不演 / 长卷和存档里不留话 / 房间里两个人各收各的。
import assert from "node:assert/strict";
import { G, C, NAMES, J, fakeNakama, room } from "./harness.mjs";

const ROLES = ["qing", "mei"];
const OP = G("OP");
const D = C.drama;
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age >= age) return t; return -1; };

function lifeAt(age, seed = 11) {
  const s = G("lifeCreate")(seed, C, undefined, "c92");
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  s.turn = turnAtAge(age);
  G("worldStartDay")(s, C);
  return s;
}
/** 往长卷里添一条从前的事 */
function did(s, id, qing, mei, turn = 1) {
  const e = { turn, age: 3, label: "", kind: "mirror", events: { qing: qing ? id : null, mei: mei ? id : null }, choices: { qing, mei }, shadow: [], text: "" };
  s.log.push(e);
  return e;
}
const after = (s, id, qing, mei) => { const e = did(s, id, qing, mei, s.turn); const v = G("dramaAfter")(s, C, e) || {}; s.log.pop(); return J(Object.fromEntries(Object.entries(v).map(([r, l]) => [r, l.map((x) => x.t)]))); };
const has = (lines, bit) => (lines || []).some((t) => t.includes(bit));

/** 影子过一辈子，返回末了的局面；hook 看每一步 */
function live(seed, met, content = C, hook = () => {}) {
  const s = G("lifeCreate")(seed, content, undefined, undefined, met);
  for (const r of ROLES) G("lifeConfirm")(s, content, r, NAMES);
  let guard = 0;
  while (s.phase !== "ended" && guard++ < 1e6) {
    const r = G("worldAdvance")(s, content, 0.1, { qing: false, mei: false });
    hook(s, r);
    if (r.started) for (const role of r.started.roles) if (s.world.event) G("worldChoose")(s, content, role, G("lifeShadowChoose")(s, content, role, r.started.eventId), true);
  }
  return s;
}

// ---------- 1. 只管话，不管规矩：把话全拿掉，一辈子逐字节不变；长卷里不留 ----------
{
  const mute = { ...C, drama: { recall: {}, list: {} } };
  const a = live(7919, false, C, (s, r) => { G("dramaEntries")(s, C, r.entries); });
  const b = live(7919, false, mute);
  assert.equal(JSON.stringify(a), JSON.stringify(b), "演不演，一辈子一模一样");
  assert.ok(!JSON.stringify(a.log).includes('"drama"'), "长卷里不留话");
  console.log("✓ 重场戏：只管话，不动一辈子的走法");
}

// ---------- 2. 三岁做的那件，八岁写进信里，六十五岁念出来 ----------
{
  const s = lifeAt(65);
  did(s, "s1_door", "candy", "knock");
  did(s, "s2_capsule", "letter", "letter");
  let v = after(s, "s7_dig", "open", "open");
  assert.ok(has(v.mei, "三岁给你的那块糖是最后一块"), "阿蘅看见小满的信：那块糖");
  assert.ok(has(v.qing, "往后我还敲三下，你听见了，就回我三下"), "小满看见阿蘅的信：敲三下");
  assert.ok(has(v.qing, "你在铁皮盖上敲了三下。"), "听见了，就回三下");
  assert.ok(has(v.mei, "你说：「我早知道是最后一块。你那天嘴里是空的。」"), "阿蘅早就知道");
  const raw = G("dramaAfter")(s, C, { ...did(s, "s7_dig", "open", "open", s.turn) });
  s.log.pop();
  assert.equal(raw.mei.find((l) => l.t.includes("那块糖")).v, "qing", "信是谁写的，用谁的颜色");
  assert.ok(raw.qing.some((l) => l.c === "knock"), "敲三下真的响");
  assert.deepEqual(after(s, "s7_dig", "rebury", "rebury").qing, ["「老了再挖。」", "「都这么老了。」"], "都说埋回去，就不念信");
  assert.ok(has(after(s, "s7_dig", "rebury", "open").qing, "你想埋回去。"), "一个要埋、一个撬开了");

  assert.ok(G("dramaAfter")(s, C, did(s, "s7_dig", "open", "open", s.turn)).qing.some((l) => l.v === "mei" && l.n === "小时候的" + s.persons.mei.name), "落款看得出是小时候写的");
  // 两个人三岁都敲了门：两封信一样，第二封不重念
  const same = lifeAt(65);
  did(same, "s1_door", "knock", "knock");
  did(same, "s2_capsule", "letter", "letter");
  const both = after(same, "s7_dig", "open", "open").qing;
  assert.equal(both.filter((l) => l.includes("三岁那回是我敲的")).length, 1, both.join("\n"));
  assert.ok(both.includes("你写的也是这几个字，一个不差。"));

  // 两个真人小时候自己写了字：兜底的信两封都不念，接着拆真的那两张（sealed.ts）
  s.persons.qing.flags.push("p_sl_box");
  v = after(s, "s7_dig", "open", "open");
  assert.ok(!has(v.mei, "那块糖"), "小满自己写过，兜底的那封不念");
  assert.ok(!has(v.qing, "三岁那回是我敲的"), "阿蘅没写：接着拆开的是一张白纸，前头不能先念一封她的信");
  s.persons.qing.flags.pop();

  // 没埋过盒子的（中途才认识的老存档）：翻不出来的句子整句不说，不留空
  const t = lifeAt(65);
  for (const l of Object.values(after(t, "s7_dig", "open", "open")).flat()) assert.ok(!/[{}]|undefined|null/.test(l) && !l.includes("：。"), `没有空洞：${l}`);

  console.log("✓ 重场戏：小时候埋下的，老了照着念");
}

// ---------- 2 之二. 一个人知道、另一个不知道的：两块屏幕上各说各的；各自的事，TA 那头只看见一句 ----------
{
  const s = lifeAt(27);
  s.persons.qing.flags.push("rx_quota_hid", "rx_quota_took");
  s.persons.mei.flags.push("rx_quota_knew", "rx_quota_paper");
  const v = after(s, "y_fight_quota", "why", "why");
  assert.ok(v.qing.some((l) => l.includes(`${NAMES.mei}掏出一张红纸`)), "掏出来，才看见");

  const solo = (id, pick) => G("dramaAfter")(s, C, { turn: s.turn, kind: "solo", events: { qing: id, mei: null }, choices: { qing: pick, mei: null } });
  assert.equal(solo("dq_name", "hide").mei, undefined, "瞒着的事，那头什么也看不见");
  // 瞒着的事登记过的，发给 TA 的那份连这几句也一块儿遮了
  const e = { turn: s.turn, age: 27, label: "", minute: 0, kind: "solo", events: { qing: "dq_paper", mei: null }, choices: { qing: "skip", mei: null }, shadow: [], text: "" };
  const sent = G("secretMask")(s, C, "mei", G("dramaEntries")(s, C, [e])[0]);
  assert.equal(sent.kind, "hush");
  assert.equal(sent.drama, undefined);
  console.log("✓ 重场戏：各看各的，谁知道什么就说什么");
}

// ---------- 2 之三. 关口上的话：自己当年说的，孩子过关、自己退休的时候又说起来 ----------
{
  const s = lifeAt(48);
  did(s, "s2_road", "hand", "race");
  did(s, "s1_breakfast", "line", "half");
  // 走同一条路的（joins）算一样，和结果卡一个口径：都上重点，就没有「那我六点也醒」
  assert.ok(!has(after(s, "m_senior", "far", "nod").qing, "六点也醒"), "都过桥，不说这一句");
  assert.deepEqual(after(s, "m_senior", "paid", "near").mei, [`${NAMES.qing}说：「七点打铃，六点就得过桥。」`, "你说：「那我六点也醒。」"], "一个过桥，一个不用");
  did(s, "m_senior", "far", "near");
  const gk = after(s, "m_gaokao", "away", "work");
  assert.ok(has(gk.qing, "你说：「一天一夜。坐着坐着就到了。」") && has(gk.mei, `${NAMES.qing}说：「一天一夜。坐着坐着就到了。」`), "十八岁说的，两边都听见");
  assert.ok(has(gk.mei, "你问：「那边有煎饼果子吗？」"), "留下的那个问的");
  did(s, "m_gaokao", "away", "work");

  for (const r of ROLES) s.persons[r].flags.push("p_married");
  const go = after(s, "mk_gaokao", "away", "away");
  assert.deepEqual([go.qing, go.mei], [["孩子说：「坐着坐着就到了。」", "那年这话是你说的。"], ["孩子说：「坐着坐着就到了。」", `那年这话是${NAMES.qing}说的。`]]);
  assert.ok(!has(after(s, "mk_gaokao", "away", "uni").qing, "孩子说"), "两个人说的不是一个地方，孩子自己写，不替他说");
  assert.ok(has(after(s, "mk_senior", "key", "key").mei, "这话你十五岁那年说过"), "孩子中考，六点又说一回");
  assert.ok(has(after(s, "mk_school", "near", "key").mei, "一巴掌拍上了铁栏杆"), "孩子头一天上学，走的是爹妈那年的样子");

  // 退休第二天早上：在一处的碰得上，一个在外地的不说
  const out = after(s, "m_retire", "rest", "mentor");
  assert.ok(has(out.mei, "你说：「六点就醒。上学那会儿落下的。」") && has(out.qing, `${NAMES.mei}把一套掰成两半`), out.qing.join("\n"));
  s.persons.qing.flags.push("p_estranged");
  assert.deepEqual(after(s, "m_retire", "rest", "rest").qing, [`第二天早上六点，早点铺排着队。${NAMES.mei}也在，隔着三个人。`], "断了来往的，就这一句");
  s.persons.qing.flags.push("p_reunited");
  assert.ok(has(after(s, "m_retire", "rest", "rest").qing, "谁也没提当中那些年。"), "和好了的");
  s.persons.mei.alive = false;
  assert.equal(after(s, "m_retire", "rest", null).qing, undefined, "TA 不在了，不说两个人");
  console.log("✓ 重场戏：年轻时候说的，孩子过关、自己退休的时候又说起来");
}

// ---------- 2 之四. 外号：和好那天又喊上了 ----------
{
  const s = lifeAt(70, 10);
  s.nick = { qing: { n: "大个儿", st: "ok", at: 6, asked: 6 }, mei: { n: "门牙", st: "ok", at: 6, asked: 6 } };
  for (const [id, yes, no] of [["rf_queue", "tug", "back"], ["rf_door", "knock", "back"], ["rf_last", "half", "back"]]) {
    assert.equal(after(s, id, yes, yes).qing.at(-1), "你又喊上「门牙」了。");
    assert.equal(after(s, id, yes, yes).mei.at(-1), `${NAMES.qing}又喊你「门牙」了。`);
    assert.ok(!has(after(s, id, yes, no).qing, "又喊"), id);
  }
  for (const d of Object.values(D.list)) assert.deepEqual(Object.keys(d).filter((k) => k !== "after" && k !== "other"), [], "弹卡之前什么也不演");
  console.log("✓ 重场戏：外号和好那天又喊上了；弹卡之前不演");
}

// ---------- 3. 内容里的每一句：两个人把每种选法都走一遍，都说得出来，没有空洞，长短合适 ----------
{
  const said = new Set();
  const mark = (view) => { for (const l of Object.values(view || {}).flat()) { said.add(l.t); assert.ok([...l.t].length <= (l.v ? 56 : 44), `太长：${l.t}`); assert.ok(!/[{}]|undefined|null/.test(l.t), l.t); } };
  const opts = (id) => (G("lifeFindEvent")(C, id) || { options: [] }).options.map((o) => o.id);
  // 从前的事：同一件里挑两样（两个人各一样），i 往前走，几件事的搭配错开着轮
  const past = (name) => D.recall[name].from.flatMap((id) => opts(id).map((o, k, l) => [id, o, l[(k + 1) % l.length]]));
  const PAST = [past("letter"), past("gate"), past("six_far"), past("bf")];
  const boxes = past("box_in");
  const quiet = [];
  for (const id of Object.keys(D.list)) {
    const ev = G("lifeFindEvent")(C, id);
    let lines = 0;
    for (let i = 0; i < 60; i++) {
      const s = lifeAt(70, 5);
      for (const l of PAST) did(s, ...l[i % l.length]);
      did(s, ...(i % 3 ? [boxes[0][0], "letter", "letter"] : boxes[(i / 3) % boxes.length]));
      s.persons.qing.flags.push("p_promise");
      // 猜了一辈子拳：谁赢得多、爱出什么，轮着来
      G("talkBook")(s, (a) => { const w = i % 2 ? "qing" : "mei"; a.fists = 9; a.win = { qing: 2, mei: 2, [w]: 7 }; a.hist = { qing: Array(8).fill("rock"), mei: Array(8).fill("wrap") }; });
      if (i % 2) s.nick = { qing: { n: "大个儿", st: "ok", at: 6, asked: 6 }, mei: { n: "门牙", st: "ok", at: 6, asked: 6 } }; // 一半起过外号：有几件只有起过的才有话
      if (ev.kind === "solo" && i % 2) s.persons.mei.alive = false; // 一半是走了的在旁边看着，一半是 TA 在另一头
      // 只有一个人知道的那几句：标记这回在这边，下回在那边
      const known = [...new Set((D.list[id].after || []).flatMap((x) => (x.meHas || []).concat(x.taHas || [])))];
      known.forEach((f, k) => s.persons[ROLES[(i + k) % 2]].flags.push(f));
      // 成了家的才说的那几句（孩子的关口）：一半的时候成了家
      if (i % 4 > 1 && id.startsWith("mk_")) for (const r of ROLES) s.persons[r].flags.push("p_married");
      for (const p of opts(id)) for (const q of ev.kind === "solo" ? [null] : opts(id)) {
        const view = G("dramaAfter")(s, C, { turn: s.turn, kind: ev.kind, events: { qing: id, mei: q ? id : null }, choices: { qing: p, mei: q } });
        mark(view);
        lines += view ? 1 : 0;
      }
    }
    if (!lines) quiet.push(id);
  }
  assert.deepEqual(quiet, [], "每件重场戏都有话说");
  // recall 里的每一句也都有人说得出来（_ 是没经过那件事的兜底，另说）
  const all = [...said].join("\n");
  const never = Object.entries(D.recall).flatMap(([name, rc]) => Object.entries(rc.as).filter(([k, t]) => k !== "_" && t.length > 2 && !all.includes(t.split(/\{[^}]*\}/).sort((a, b) => b.length - a.length)[0])).map(([k]) => `${name}.${k}`));
  assert.deepEqual(never, [], "没有写了却翻不出来的话");
  console.log(`✓ 重场戏：${Object.keys(D.list).length} 件，拼出来 ${said.size} 句不一样的`);
}

// ---------- 伤人的那几样：选了，两块屏幕上都看得见是谁做了什么 ----------
{
  // 随机的小事里，两个人的那些全算（docs/DRAMA.md 第七节）
  const SMALL = C.events.filter((e) => e.kind === "mirror");
  let n = 0;
  for (const ev of C.events.filter((e) => e.cue).concat(SMALL)) for (const o of ev.options) {
    if (!((o.effects.bond || {}).close < 0)) continue;
    n++;
    const solo = ev.kind === "solo", s = lifeAt(40);
    for (const p of solo ? [null] : ev.options.filter((x) => x.id !== o.id)) {
      const v = G("dramaAfter")(s, C, { turn: s.turn, kind: ev.kind, events: { qing: ev.id, mei: p && ev.id }, choices: { qing: o.id, mei: p && p.id } });
      assert.ok(v && v.mei && v.mei.length, `${ev.id}.${o.id}：TA 那边没看见`);
      assert.ok(v.qing && v.qing.length, `${ev.id}.${o.id}：自己这边没话`);
    }
    if (!solo) assert.ok(ev.resonance && ev.resonance[o.id] || (o.requires && o.requires.flags), `${ev.id}.${o.id}：两个人都这么选，得有同路的那一段`);
  }
  // 一块儿把门摔上的，补也只补到「还是远了一点」：客户端看这个数认出是吵翻了，不写「共鸣」、不放圆满的那句（outcome.gd）
  for (const ev of C.events.filter((e) => e.cue).concat(C.events)) for (const [k, r] of Object.entries(ev.resonance || {})) if ((r.flags || []).includes("p_estranged")) assert.ok((r.bond || {}).close < 0, `${ev.id}.${k}：吵翻了，不能算共鸣`);
  assert.ok(n >= 140, `会伤到人的选项有 ${n} 个`);
  console.log(`✓ 重场戏：小事里 ${n} 个选项会伤到人，两块屏幕上都看得见`);
}

// ---------- 4. 房间：LOG 带着，存档里没有 ----------
{
  const env = fakeNakama();
  const qa = { userId: "u-qing", sessionId: "s-qing" }, ma = { userId: "u-mei", sessionId: "s-mei" };
  const made = env.rpc("rpcLifelineCreate", qa.userId, { name: "小满" });
  env.rpc("rpcLifelineJoin", ma.userId, { code: made.code, name: "阿蘅" });
  const R = room(env.nk, env.rpc("rpcLifelineOpen", qa.userId, { lifelineId: made.lifelineId }).matchId);
  R.join([qa, ma]);
  R.loop([R.msg(qa, OP.ROLL, { confirm: true }), R.msg(ma, OP.ROLL, { confirm: true })]);
  // 人走到那儿、够条件，事自己就来；EVENT 不带话，选完 LOG 才带
  const s = R.life();
  s.turn = turnAtAge(14);
  G("worldStartDay")(s, C);
  const mid = C.map.zones.find((z) => z.id === (!G("birthNextDoor")(s) ? "middle_class" : "hallway")), sc = C.map.scenes.find((x) => x.id === mid.scene);
  s.world.slot = !G("birthNextDoor")(s) ? 2 : 4;
  s.world.minute = G("SLOTS")[s.world.slot][0];
  s.world.fate = { mirror: null, qing: null, mei: null };
  s.world.done = C.events.filter((e) => e.cue && !e.id.startsWith("s3_note")).map((e) => e.id); // 教室里还有别的由头，这儿只看纸条那件
  for (const r of ROLES) Object.assign(s.world.actors[r], { x: mid.span[0] + 20, y: sc.floors[mid.floor], asleep: false, action: null });
  R.sent.length = 0;
  R.loop();
  const ev = (R.sent.find((m) => m.op === OP.EVENT) || {}).data;
  assert.ok(ev && ev.event.eventId.startsWith("s3_note"), `两个人都在那儿，钟点也对：${ev && ev.event.eventId}`);
  assert.equal(ev.drama, undefined, "弹卡之前不演");
  R.sent.length = 0;
  R.loop([R.msg(qa, OP.CHOOSE, { optionId: "read" }), R.msg(ma, OP.CHOOSE, { optionId: "keep" })]);
  const log = R.sent.filter((m) => m.op === OP.LOG).flatMap((m) => m.data.entries).find((e) => e.kind === "mirror");
  assert.ok(log && log.drama, "LOG 带着选完的几句");
  assert.ok(log.drama.qing.some((l) => l.t.includes("又拿钢笔涂掉了")) && log.drama.mei.some((l) => l.t.includes("你没拆")), "两个人各看各的");
  assert.ok(!JSON.stringify(R.life()).includes('"drama"'), "存档里没有");
  console.log("✓ 重场戏：房间里两个人各收各的，存档里不留");
}
