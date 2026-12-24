// 重场戏（docs/DRAMA.md）：弹卡之前、选完以后一句一句演的话，和先走的那个人的最后一个傍晚、剩下的人的第一个早上。
// 钉住：关掉它一辈子逐字节不变 / 从前选了什么、老了照着说 / 自己写过字的不念兜底的信 / 每一句都有人说得出来、长短合适 /
// 傍晚和早上什么时候来、来的是哪一件、只来一回 / 不进随机池 / 长卷和存档里不留话 / 房间里两个人各收各的。
import assert from "node:assert/strict";
import { G, C, NAMES, J, fakeNakama, room } from "./harness.mjs";

const ROLES = ["qing", "mei"];
const OP = G("OP");
const D = C.drama;
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age >= age) return t; return -1; };
const other = (r) => (r === "qing" ? "mei" : "qing");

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
  const a = live(7919, false, C, (s, r) => { G("dramaEntries")(s, C, r.entries); if (r.started) G("dramaBefore")(s, C, r.started); });
  const b = live(7919, false, mute);
  assert.equal(JSON.stringify(a), JSON.stringify(b), "演不演，一辈子一模一样");
  assert.ok(!JSON.stringify(a.log).includes('"drama"'), "长卷里不留话");
  console.log("✓ 重场戏：只管话，不动一辈子的走法");
}

// ---------- 2. 三岁做的那件，八岁写进信里，六十五岁念出来，八十岁包在手绢里 ----------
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

  const m = lifeAt(80);
  did(m, "s1_door", "candy", "knock");
  did(m, "s3_note", "keep", "read");
  m.persons.qing.alive = false;
  const e = { turn: m.turn, age: 80, label: "", kind: "solo", events: { qing: null, mei: "ls_morning" }, choices: { qing: null, mei: "open" }, shadow: [], text: "" };
  const w = G("dramaAfter")(m, C, e);
  assert.ok(w.mei.some((l) => l.t.includes("绿漆掉了大半")), "手绢里是阿蘅自己三岁敲过的那扇门");
  assert.ok(w.mei.some((l) => l.t.includes("一直没拆")), "小满一直没拆那张纸条");
  assert.deepEqual(J(w.qing.map((l) => l.t)), [`${NAMES.mei}选完了，还在等你选。`, `${NAMES.mei}把那个手绢包打开了。看了很久。`], "走了的那个在旁边看见");
  for (const [id, d] of Object.entries(D.list)) if (d.wait) assert.equal(C.events.find((x) => x.id === id).requires.alone, true, `${id}：只有 TA 不在了才等得空`);
  const dead = G("dramaAfter")(m, C, { turn: m.turn, age: 80, label: "", kind: "death", gone: "qing", events: { qing: null, mei: null }, choices: { qing: null, mei: null }, shadow: [], text: "" });
  assert.deepEqual(J(dead.qing), J(dead.mei), "讣告上那一句，两个人看的一样");
  assert.ok(dead.mei[0].t.startsWith("三岁那年，从门缝底下推过去一块糖"), dead.mei[0].t);
  console.log("✓ 重场戏：小时候埋下的，老了照着念");
}

// ---------- 2 之二. 一个人知道、另一个不知道的：两块屏幕上各说各的；各自的事，TA 那头只看见一句 ----------
{
  const s = lifeAt(27);
  s.persons.qing.flags.push("rx_quota_hid", "rx_quota_took");
  s.persons.mei.flags.push("rx_quota_knew", "rx_quota_paper");
  const pre = G("dramaBefore")(s, C, { eventId: "y_fight_quota", kind: "mirror", roles: ROLES, choices: {}, shadow: [] });
  const text = (v) => v.map((l) => l.t).join("\n");
  assert.ok(/名单，折了四折，就在你兜里/.test(text(pre.mei)), "揣着名单的那个，自己知道兜里有什么");
  assert.ok(!/名单|兜里/.test(text(pre.qing)), `瞒着的那个还不知道 TA 看见过：${text(pre.qing)}`);
  const v = after(s, "y_fight_quota", "why", "why");
  assert.ok(v.qing.some((l) => l.includes(`${NAMES.mei}掏出一张红纸`)), "掏出来，才看见");

  const solo = (id, pick) => G("dramaAfter")(s, C, { turn: s.turn, kind: "solo", events: { qing: id, mei: null }, choices: { qing: pick, mei: null } });
  assert.deepEqual(J(solo("dq_saturday", "exam").mei.map((l) => l.t)), ["八个人抬，来了七个。临时喊了楼下修车的。"], "没去抬的，那头看见的是少一个人");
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

  const before = (id, roles) => J(Object.fromEntries(Object.entries(G("dramaBefore")(s, C, { eventId: id, kind: "milestone", roles, choices: {}, shadow: [] }) || {}).map(([r, l]) => [r, l.map((x) => x.t)])));
  // 没成一家的：各家孩子各家的关，不提 TA
  const alone = before("mk_gaokao", ["mei"]).mei;
  assert.deepEqual(alone, ["孩子问：「你那年填的哪儿？」", "你说：「垫桌子腿了。」", "孩子弯腰往桌子底下看了一眼。桌子早换过两张了。"]);
  for (const r of ROLES) s.persons[r].flags.push("p_married");
  const kid = before("mk_gaokao", ROLES);
  assert.ok(has(kid.qing, `${NAMES.mei}说：「垫桌子腿了。」`) && has(kid.qing, "桌子早换过两张了"), "两口子：两个人都照实答");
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

// ---------- 2 之四. 外号：主线里走得到的地方，一个人喊、另一个人听，不靠选中哪一项 ----------
{
  const NICK = { qing: { n: "大个儿", st: "ok", at: 6, asked: 6 }, mei: { n: "门牙", st: "ok", at: 6, asked: 6 } };
  const before = (s, id) => J(G("dramaBefore")(s, C, { eventId: id, kind: "mirror", roles: ROLES, choices: {}, shadow: [] }) || {});
  const named = (seed) => { const s = lifeAt(70, seed); s.nick = NICK; return s; };
  const s = named(10), t = named(11);
  // 喊的那块屏上是「你喊了 TA」，听的那块屏上是「TA 喊了你」；换一世，换一个人先喊
  for (const [life, caller, hearer] of [[s, "qing", "mei"], [t, "mei", "qing"]]) {
    const v = before(life, "s3_bridge");
    assert.ok(v[caller][0].t.includes(`你喊了一声「${NICK[hearer].n}」`), v[caller][0].t);
    assert.ok(v[hearer][0].t.includes(`${NAMES[caller]}喊了一声「${NICK[hearer].n}」`), v[hearer][0].t);
    const b = after(life, "s7_bench", "sit", "count"); // 长椅轮到另一个人喊
    assert.deepEqual(b[hearer].slice(-3), [`你喊了一声：「${NICK[caller].n}。」`, `「哎。」${NAMES[caller]}说。`, "「没事，就叫叫你。」"]);
    assert.deepEqual(b[caller].slice(-3), [`${NAMES[hearer]}喊了一声：「${NICK[caller].n}。」`, "「哎。」你说。", "「没事，就叫叫你。」"]);
  }
  // 说了「别走」的那回不喊；没寄的信要说出来的那夜不喊；起身就走的不喊
  assert.ok(has(after(s, "s4_leave", "wave", "give").qing, "拐弯了"));
  assert.ok(!has(after(s, "s4_leave", "stay", "give").qing, "拐弯了"));
  assert.ok(before(s, "s6_ward").qing[0].t.includes("你眯一会儿"));
  const letter = named(10);
  did(letter, "s4_letter_away", "unsent", null);
  assert.deepEqual(before(letter, "s6_ward"), {});
  assert.ok(!has(after(s, "s7_bench_shut", "leave", "sit").mei, "隔着一条长椅"));
  // 闹翻那一夜改喊大名，和好那天外号回来；扭头走了的不喊
  const night = after(s, "rf_night", "sharp", "swallow");
  assert.equal(night.qing[0], `你头一回没喊「门牙」，喊的是「${NAMES.mei}」。`);
  assert.equal(night.mei[1], `${NAMES.qing}头一回没喊「门牙」，喊的是「${NAMES.mei}」。`);
  for (const [id, yes, no] of [["rf_queue", "tug", "back"], ["rf_door", "knock", "back"], ["rf_last", "half", "back"]]) {
    assert.equal(after(s, id, yes, yes).qing.at(-1), "你又喊上「门牙」了。");
    assert.equal(after(s, id, yes, yes).mei.at(-1), `${NAMES.qing}又喊你「门牙」了。`);
    assert.ok(!has(after(s, id, yes, no).qing, "又喊"), id);
  }
  // TA 不在了，还是喊了一声；走了的那个在旁边听见的是自己的外号
  const gone = named(10);
  gone.persons.mei.alive = false;
  const alone = after(gone, "s7_bench_willow_alone", "sit", null);
  assert.ok(alone.qing[0].includes("你喊了一声「门牙」") && alone.mei[0].includes("喊了一声「门牙」") && !alone.mei[0].startsWith("你"), JSON.stringify(alone));
  // 没起过的，一个字不多；只有一个人有外号的，喊没有的那个就不出声
  const bare = lifeAt(70, 10);
  assert.deepEqual([before(bare, "s3_bridge"), before(bare, "s7_dig").qing.map((l) => l.t)], [{}, ["「还挖得动吗？」", "「你说呢。」"]]);
  assert.ok(!has(after(bare, "s7_bench", "sit", "sit").qing, "哎"));
  bare.nick = { qing: NICK.qing };
  assert.deepEqual(before(bare, "s3_bridge"), {});
  // 头一个早上、讣告上，不许出现外号
  for (const id of Object.keys(D.list).filter((x) => x === "death" || x.startsWith("ls_morning"))) assert.ok(!JSON.stringify(D.list[id]).includes(".nick"), id);
  console.log("✓ 重场戏：外号在要紧的时候喊得出来，两块屏幕一个喊、一个听");
}

// ---------- 3. 内容里的每一句：两个人把每种选法都走一遍，都说得出来，没有空洞，长短合适 ----------
{
  const said = new Set();
  const mark = (view) => { for (const l of Object.values(view || {}).flat()) { said.add(l.t); assert.ok([...l.t].length <= (l.v ? 56 : 44), `太长：${l.t}`); assert.ok(!/[{}]|undefined|null/.test(l.t), l.t); } };
  const opts = (id) => (G("lifeFindEvent")(C, id) || { options: [] }).options.map((o) => o.id);
  // 从前的事：同一件里挑两样（两个人各一样），i 往前走，几件事的搭配错开着轮
  const past = (name) => D.recall[name].from.flatMap((id) => opts(id).map((o, k, l) => [id, o, l[(k + 1) % l.length]]));
  const PAST = [past("told"), past("note"), past("note_dim"), past("eve"), past("stay"), past("line"), past("unsent"), past("slip"), past("gate"), past("six_far"), past("form"), past("bf")];
  const boxes = past("box_in");
  const quiet = [];
  for (const id of Object.keys(D.list)) {
    const ev = id === "death" ? null : G("lifeFindEvent")(C, id);
    let lines = 0;
    for (let i = 0; i < 60; i++) {
      const s = lifeAt(70, 5);
      for (const l of PAST) did(s, ...l[i % l.length]);
      did(s, ...(i % 3 ? [boxes[0][0], "letter", "letter"] : boxes[(i / 3) % boxes.length]));
      s.persons.qing.flags.push("p_promise");
      // 猜了一辈子拳：谁赢得多、爱出什么，轮着来
      G("talkBook")(s, (a) => { const w = i % 2 ? "qing" : "mei"; a.fists = 9; a.win = { qing: 2, mei: 2, [w]: 7 }; a.hist = { qing: Array(8).fill("rock"), mei: Array(8).fill("wrap") }; });
      if (i % 2) s.nick = { qing: { n: "大个儿", st: "ok", at: 6, asked: 6 }, mei: { n: "门牙", st: "ok", at: 6, asked: 6 } }; // 一半起过外号：有几件只有起过的才有话
      if (id === "death") { mark(G("dramaAfter")(s, C, { turn: s.turn, kind: "death", gone: i % 2 ? "qing" : "mei", events: {}, choices: {} })); lines++; continue; }
      const roles = ev.kind === "solo" ? ["qing"] : ROLES;
      if (ev.kind === "solo" && i % 2) s.persons.mei.alive = false; // 一半是走了的在旁边看着，一半是 TA 在另一头
      // 只有一个人知道的那几句：标记这回在这边，下回在那边
      const known = [...new Set((D.list[id].before || []).concat(D.list[id].after || []).flatMap((x) => (x.meHas || []).concat(x.taHas || [])))];
      known.forEach((f, k) => s.persons[ROLES[(i + k) % 2]].flags.push(f));
      // 成了家的才说的那几句（孩子的关口）：一半的时候成了家
      if (i % 4 > 1 && id.startsWith("mk_")) for (const r of ROLES) s.persons[r].flags.push("p_married");
      const pre = G("dramaBefore")(s, C, { eventId: id, kind: ev.kind, roles, choices: {}, shadow: [] });
      mark(pre);
      lines += pre ? 1 : 0;
      for (const p of opts(id)) for (const q of ev.kind === "solo" ? [null] : opts(id)) {
        const view = G("dramaAfter")(s, C, { turn: s.turn, kind: ev.kind, events: { qing: id, mei: q ? id : null }, choices: { qing: p, mei: q } });
        mark(view);
        lines += view ? 1 : 0;
      }
    }
    if (!lines) quiet.push(id);
  }
  // 年三十夜里翻的旧账（rf_night）只说头一笔翻得出来的：一笔一笔单拿出来看；和好那天说「不算」的，得先有那一夜
  const night = (s) => mark(G("dramaBefore")(s, C, { eventId: "rf_night", kind: "mirror", roles: ROLES, choices: {}, shadow: [] }));
  for (const name of Object.keys(D.recall).filter((n) => n.startsWith("sore_"))) for (const l of past(name)) { const s = lifeAt(24, 5); did(s, ...l); night(s); }
  const mended = lifeAt(27, 5);
  did(mended, "rf_night", "sharp", "sharp");
  mark(G("dramaAfter")(mended, C, { turn: mended.turn, kind: "mirror", events: { qing: "rf_door", mei: "rf_door" }, choices: { qing: "knock", mei: "open" } }));
  // 在外地那些年撇下的，老了才说出来（一样一样单拿）：半句话在长椅上，没接的电话在一个人的早上
  for (const [name, id] of [["half", "s7_bench"], ...["heard", "slow", "night", "call", "key", "day"].map((x) => [`unasked_${x}`, "ls_morning"]), ...["give", "bag", "letter", "phone", "owed", "red"].map((x) => [`left_${x}`, "ls_morning"])]) for (const l of past(name)) {
    const s = lifeAt(72, 5); did(s, ...l);
    mark(id === "s7_bench" ? G("dramaAfter")(s, C, { turn: s.turn, kind: "mirror", events: { qing: id, mei: id }, choices: { qing: "note", mei: "note" } }) : G("dramaBefore")(s, C, { eventId: id, kind: "solo", roles: ["qing"], choices: {}, shadow: [] }));
    if (id === "ls_morning") mark(G("dramaAfter")(s, C, { turn: s.turn, kind: "solo", events: { qing: id, mei: null }, choices: { qing: "open", mei: null } }));
  }
  assert.deepEqual(quiet, [], "每件重场戏都有话说");
  // 最后一晚敲没敲（knock.ts 的 rx_kn_last），第二天早上照实说；谁都没敲就不提
  for (const [mine, theirs, line] of [[true, true, "你回了三下。"], [false, true, "你想着，明天再回。"], [true, false, "那边没应。"], [false, false, ""]]) {
    const s = lifeAt(80);
    s.persons.mei.alive = false;
    if (mine) s.persons.qing.flags.push("rx_kn_last");
    if (theirs) s.persons.mei.flags.push("rx_kn_last");
    for (const id of ["ls_morning_wed", "ls_morning", "ls_morning_shut"]) {
      const said = G("dramaBefore")(s, C, { eventId: id, kind: "solo", roles: ["qing"], choices: {}, shadow: [] }).qing.map((l) => l.t).filter((t) => t.startsWith("昨天夜里"));
      assert.equal(said.length, line ? 1 : 0, `${id}：${said.join(" / ")}`);
      if (line) assert.ok(said[0].endsWith(line), said[0]);
    }
  }
  // recall 里的每一句也都有人说得出来（_ 是没经过那件事的兜底，另说）
  const all = [...said].join("\n");
  const never = Object.entries(D.recall).flatMap(([name, rc]) => Object.entries(rc.as).filter(([k, t]) => k !== "_" && t.length > 2 && !all.includes(t.split(/\{[^}]*\}/).sort((a, b) => b.length - a.length)[0])).map(([k]) => `${name}.${k}`));
  assert.deepEqual(never, [], "没有写了却翻不出来的话");
  console.log(`✓ 重场戏：${Object.keys(D.list).length} 件，拼出来 ${said.size} 句不一样的`);
}

// ---------- 主线里伤人的那几样：选了，两块屏幕上都看得见是谁做了什么 ----------
{
  // 随机的小事里，两个人的那些全算（docs/DRAMA.md 第七节）
  const SMALL = C.events.filter((e) => e.kind === "mirror");
  let n = 0;
  for (const ev of C.story.events.concat(SMALL)) for (const o of ev.options) {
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
  for (const ev of C.story.events.concat(C.events)) for (const [k, r] of Object.entries(ev.resonance || {})) if ((r.flags || []).includes("p_estranged")) assert.ok((r.bond || {}).close < 0, `${ev.id}.${k}：吵翻了，不能算共鸣`);
  assert.ok(n >= 175, `会伤到人的选项有 ${n} 个`);
  console.log(`✓ 重场戏：主线和小事里 ${n} 个选项会伤到人，两块屏幕上都看得见`);
}

// ---------- 4. 最后一个傍晚、第一个早上：什么时候来，来的是哪一件 ----------
{
  const FIXED = C.events.filter((e) => e.fixed);
  assert.ok(FIXED.length >= 6);
  for (const e of FIXED) assert.equal(G("lifeEligible")(e, G("lifeTimeAt")(turnAtAge(80)), ["p_married", "p_estranged"], {}), false, `${e.id} 不进随机池`);
  assert.equal(G("lifeEligible")({ ...FIXED.find((e) => e.id === "ls_evening"), fixed: false }, G("lifeTimeAt")(turnAtAge(80)), [], {}), true, "拦住它的正是 fixed 这一条");

  const morning = (flags, known = true) => {
    const s = lifeAt(80);
    for (const r of ROLES) { s.persons[r].flags = s.persons[r].flags.filter((f) => f !== "p_married").concat(flags); }
    if (!known) { s.abode = { qing: "villa", mei: "yard" }; for (const r of ROLES) s.persons[r].flags = s.persons[r].flags.filter((f) => f !== "p_known"); }
    s.persons.mei.alive = false;
    s.world.actors.mei = null;
    s.log.push({ turn: s.turn, age: 80, label: "", kind: "death", gone: "mei", events: { qing: null, mei: null }, choices: { qing: null, mei: null }, shadow: [], text: "" });
    const out = { entries: [], started: null };
    return [s, G("lastBegin")(s, C, out), out];
  };
  for (const [flags, id] of [[["p_married"], "ls_morning_wed"], [["p_estranged"], "ls_morning_shut"], [["p_estranged", "p_reunited"], "ls_morning"], [[], "ls_morning"]]) {
    const [s, ok, out] = morning(flags);
    assert.ok(ok && out.started.eventId === id, `${flags.join("+") || "平常"} 的早上是 ${id}，不是 ${out.started && out.started.eventId}`);
    assert.deepEqual(J(out.started.roles), ["qing"]);
    G("worldChoose")(s, C, "qing", "open", false);
    assert.equal(s.world.event, null);
    assert.equal(G("lastBegin")(s, C, { entries: [], started: null }), false, "只有这一个早上");
  }
  assert.equal(morning([], false)[1], false, "一辈子没碰上过的，没人递手绢包");

  // 傍晚：身子过不到下一个日子的那天才来；到了傍晚才来
  const evening = (slot, limit, flags = []) => {
    const s = lifeAt(80);
    for (const r of ROLES) { s.persons[r].flags = s.persons[r].flags.filter((f) => f !== "p_married").concat(flags); s.persons[r].stats.body = limit ? 0.5 : 10; s.persons[r].needs = { hunger: 90, energy: 90, mood: 90, clean: 90 }; }
    const tight = ROLES.some((r) => G("growthLimit")(s, C, r) <= G("lifeAgeAt")(s.turn + 1));
    s.world.slot = slot;
    s.world.minute = G("SLOTS")[slot][0];
    const out = { entries: [], started: null };
    return [tight, G("lastBegin")(s, C, out), out.started && out.started.eventId];
  };
  assert.deepEqual(evening(1, true).slice(1), [false, null], "还没到傍晚");
  for (const [flags, id] of [[["p_married"], "ls_evening_wed"], [["p_estranged"], "ls_evening_shut"], [[], "ls_evening"]]) {
    const [tight, ok, got] = evening(3, true, flags);
    assert.ok(tight && ok && got === id, `${flags} → ${got}`);
  }
  const well = evening(3, false);
  assert.equal(well[1], well[0], "身子还行的，不来");

  // 一辈子一辈子地过：先走的那个走了，第二天一早必有这一件；傍晚说的那句，早上用得着
  let mornings = 0, evenings = 0, quoted = 0, deaths = 0;
  for (let i = 1; i <= 6; i++) {
    let dead = 0;
    live(i * 7919, i % 2 === 0, C, (s, r) => {
      if (r.entries.some((e) => e.kind === "death") && G("worldAliveRoles")(s).length === 1) { deaths++; dead = s.turn; }
      if (!r.started) return;
      const id = r.started.eventId;
      if (id.startsWith("ls_evening")) evenings++;
      if (!id.startsWith("ls_morning")) return;
      mornings++;
      assert.equal(s.turn, dead, "就在第二天一早");
      const me = r.started.roles[0];
      const v = G("dramaBefore")(s, C, r.started);
      const last = s.log.filter((e) => String(e.events[me]).startsWith("ls_evening")).pop();
      const eve = last && D.recall.eve.as[last.choices[other(me)]];
      if (eve && v[me].some((l) => l.t.includes(eve.split("{me}").sort((x, y) => y.length - x.length)[0]))) quoted++;
    });
  }
  assert.ok(mornings >= deaths - 1 && mornings > 0, `走了 ${deaths} 个，早上 ${mornings} 回`);
  assert.ok(evenings > 0 && quoted > 0, `傍晚 ${evenings} 回，早上翻出来 ${quoted} 回`);
  console.log(`✓ 重场戏：六世里先走的 ${deaths} 个，第二天的早上 ${mornings} 回，头天傍晚 ${evenings} 回，早上翻得出来的 ${quoted} 回`);
}

// ---------- 5. 房间：EVENT 和 LOG 各带各的，存档里没有 ----------
{
  const env = fakeNakama();
  const qa = { userId: "u-qing", sessionId: "s-qing" }, ma = { userId: "u-mei", sessionId: "s-mei" };
  const made = env.rpc("rpcLifelineCreate", qa.userId, { name: "小满" });
  env.rpc("rpcLifelineJoin", ma.userId, { code: made.code, name: "阿蘅" });
  const R = room(env.nk, env.rpc("rpcLifelineOpen", qa.userId, { lifelineId: made.lifelineId }).matchId);
  R.join([qa, ma]);
  R.loop([R.msg(qa, OP.ROLL, { confirm: true }), R.msg(ma, OP.ROLL, { confirm: true })]);
  // 八十岁、身子不行了的那天傍晚
  const s = R.life();
  s.turn = turnAtAge(80);
  G("worldStartDay")(s, C);
  for (const r of ROLES) { s.persons[r].stats.body = 0.5; s.persons[r].needs = { hunger: 90, energy: 90, mood: 90, clean: 90 }; s.persons[r].flags.push("p_married", "p_known"); }
  s.world.slot = 3;
  s.world.minute = G("SLOTS")[3][0];
  s.world.event = null;
  R.sent.length = 0;
  R.loop();
  const ev = (R.sent.find((m) => m.op === OP.EVENT) || {}).data;
  assert.equal(ev && ev.event.eventId, "ls_evening_wed", "房间里傍晚也会来");
  assert.ok(ev.drama && ev.drama.qing.length && ev.drama.mei.length, "EVENT 带着选之前的几句，两个人各一份");
  R.sent.length = 0;
  R.loop([R.msg(qa, OP.CHOOSE, { optionId: "kettle" }), R.msg(ma, OP.CHOOSE, { optionId: "radio" })]);
  const log = R.sent.filter((m) => m.op === OP.LOG).flatMap((m) => m.data.entries).find((e) => e.kind === "mirror");
  assert.ok(log && log.drama, "LOG 带着选完的几句");
  assert.deepEqual(log.drama.qing.map((l) => l.t), ["你把暖壶灌满了，塞子按了两回。", "阿蘅开着收音机，坐在那儿打盹。"]);
  assert.deepEqual(log.drama.mei.map((l) => l.t), ["你把收音机拧小了一点。", "小满把明早的暖壶灌上了。"]);
  assert.ok(!JSON.stringify(R.life()).includes('"drama"'), "存档里没有");
  console.log("✓ 重场戏：房间里两个人各收各的，存档里不留");
}
