// 主线测试（content/story.yaml）：七章、每章三件一定会发生的事。
// 前四段按约定的规则挑变体，查内容本身有没有漏（和 server/src/story.ts 的 storyToday 是同一个挑法）：
//   挑法：同一章同一件的变体按文件里的顺序排。两个人都在时，先找头一个够得着的 mirror（看两个人标记的并集），
//         两个人一起过这件事；找不到，每个人各找头一个够得着的 solo（只看自己，alone = 对门不在了）。
//   1) 不管出身、走没走、成没成家，前四章每件事两个人都有得过；第五章往后对门不在了也有得过
//   2) 选项：每件事谁来都至少有两个能选的；殷实 / 清贫人家的孩子在几件事上真的多出一个自己的选项
//   3) 埋下的线前后接得上：主线发的共同标记后面有人读，读的标记前面有人发
//   4) 主线事件不在随机池里，replaces 的旧事件都还在（引擎从随机池里摘掉它们，旧 id 存档和传承还引用着）
// 第五段是引擎（server/src/story.ts）：
//   5) 全影子的人生里，活着的人每章三件按顺序都过到，每件一次；被顶替的旧事件一次也不出
//   6) 一章三件按岁数摊开；章末还没碰上的一早强制发生；主线所在的图今天给这个人开着；家底门槛在服务器上也拦
import { readFileSync } from "node:fs";
import vm from "node:vm";
import assert from "node:assert/strict";

const code = readFileSync(new URL("../build/index.js", import.meta.url), "utf8");
const ctx = vm.createContext({ console, JSON, Math });
vm.runInContext(code, ctx);
const G = (name) => vm.runInContext(name, ctx);
const C = G("CONTENT");
const lifeEligible = G("lifeEligible");
const S = C.story;

const STAGE_OF = (age) => (age < 12 ? "childhood" : age < 18 ? "teen" : age < 30 ? "young" : age < 60 ? "middle" : "old");
const beatsOf = (n) => {
  const m = new Map();
  for (const e of S.events.filter((e) => e.chapter === n)) {
    if (!m.has(e.beat)) m.set(e.beat, []);
    m.get(e.beat).push(e);
  }
  return [...m.entries()].sort((a, b) => a[0] - b[0]).map(([, v]) => v);
};

/** 按约定挑这一件的变体：{ mirror } 或 { qing, mei }（某人没有就是 null） */
function pick(variants, age, P, bond) {
  const t = { age, stage: STAGE_OF(age), season: null };
  const bothAlive = P.qing.alive && P.mei.alive;
  if (bothAlive) {
    const both = P.qing.flags.concat(P.mei.flags);
    const m = variants.find((e) => e.kind === "mirror" && lifeEligible(e, t, both, {}, { bond, alone: false }));
    if (m) return { mirror: m };
  }
  const out = {};
  for (const r of ["qing", "mei"]) {
    if (!P[r].alive) { out[r] = null; continue; }
    const alone = !P[r === "qing" ? "mei" : "qing"].alive;
    out[r] = variants.find((e) => e.kind === "solo" && lifeEligible(e, t, P[r].flags, {}, { bond, alone })) ?? null;
  }
  return out;
}

// ---------- 0) 结构 ----------
assert.equal(S.chapters.length, 7, "七章");
for (const [i, ch] of S.chapters.entries()) {
  const beats = beatsOf(i + 1);
  assert.equal(beats.length, 3, `第${i + 1}章「${ch.title}」应该三件事`);
}
for (const e of S.events) assert.ok(!C.events.some((x) => x.id === e.id), `${e.id} 不该在随机池里`);
for (const e of S.events) for (const r of e.replaces) assert.ok(C.events.some((x) => x.id === r), `${e.id}.replaces: ${r} 不在随机池`);

// ---------- 1) 变体覆盖 ----------
// 两个人可能的样子：出身 × 走没走 × 成没成家 × 埋没埋盒子、刻没刻名字（这些是前面主线里可能没发生的共鸣）
const FAMS = [["fam_rich"], ["fam_poor"], []];
const ROUTES = [[], ["uni_away"], ["uni_abroad"], ["army"], ["left_city"]];
const PAIR = [[], ["p_married"], ["p_capsule", "p_wall_names", "p_knock", "p_note"], ["p_estranged"]];
let combos = 0;
for (const [ci, ch] of S.chapters.entries()) {
  const n = ci + 1;
  const age = n === 7 ? 70 : ch.ages[1]; // 章里最后一个日子：没去的事这天一早强制发生
  for (const [bi, variants] of beatsOf(n).entries()) {
    for (const fq of FAMS) for (const fm of FAMS) for (const rq of ROUTES) for (const rm of ROUTES) for (const pf of PAIR) {
      const married = n >= 5 && pf.length === 0 && rq.length === 0 ? ["married_other"] : [];
      const bond = { close: 40, sync: 30, distance: rq.length + rm.length > 0 ? 2 : 0 };
      const P = {
        qing: { alive: true, flags: [...fq, ...(n >= 4 ? rq : []), ...pf, ...married] },
        mei: { alive: true, flags: [...fm, ...(n >= 4 ? rm : []), ...pf] },
      };
      const got = pick(variants, age, P, bond);
      combos++;
      assert.ok(got.mirror || (got.qing && got.mei), `第${n}章第${bi + 1}件：${JSON.stringify(P)} 有人没得过（${JSON.stringify(Object.fromEntries(Object.entries(got).map(([k, v]) => [k, v && v.id])))}）`);
      // 两个人都在、又都没走：一定是一起过的
      if (rq.length === 0 && rm.length === 0) assert.ok(got.mirror, `第${n}章第${bi + 1}件：两个人都在河畔里，却没有一起过的那一份`);
      if (n >= 5) {
        const alone = pick(variants, age, { qing: P.qing, mei: { alive: false, flags: P.mei.flags } }, bond);
        assert.ok(alone.qing, `第${n}章第${bi + 1}件：对门不在了，${JSON.stringify(P.qing.flags)} 没得过`);
        assert.equal(alone.qing.requires.alone, true, `第${n}章第${bi + 1}件：对门不在了，挑到的 ${alone.qing.id} 不是写给一个人的`);
      }
    }
  }
}
// 第四章：一个走了一个留下，两边拿到的是各自那一份
{
  const variants = beatsOf(4)[1];
  const got = pick(variants, 19, { qing: { alive: true, flags: ["uni_away"] }, mei: { alive: true, flags: [] } }, { close: 40, sync: 30, distance: 2 });
  assert.equal(got.qing.scene, "away", "走的人在外地写信");
  assert.notEqual(got.mei.scene, "away", "留下的人在河畔里收信");
  for (const [flag, id] of [["uni_abroad", "s4_letter_abroad"], ["army", "s4_letter_army"]]) {
    const got2 = pick(variants, 19, { qing: { alive: true, flags: [flag] }, mei: { alive: true, flags: [] } }, { close: 40, sync: 30, distance: 3 });
    assert.equal(got2.qing.id, id, `${flag} 的人拿到的是自己那一份`);
    assert.equal(got2.mei.id, "s4_letter_home", `对门 ${flag} 了，留下的人收信`);
    const send = pick(beatsOf(4)[0], 18, { qing: { alive: true, flags: [flag] }, mei: { alive: true, flags: [] } }, { close: 40, sync: 30, distance: 3 });
    assert.ok(send.mirror && send.mirror.id.startsWith("s4_leave"), `${flag}：楼门口送行，不是「都没走」`);
  }
}

// ---------- 2) 选项和出身 ----------
const open = (o) => !(o.cost > 0) && !Object.values(o.requires ?? {}).some((v) => (Array.isArray(v) ? v.length > 0 : v != null));
for (const e of S.events) assert.ok(e.options.filter(open).length >= 2, `${e.id}: 谁来都至少两个能选的`);
const onlyFor = (flag) => S.events.filter((e) => e.options.some((o) => (o.requires?.flags ?? []).includes(flag)));
assert.ok(onlyFor("fam_rich").length >= 6, `殷实人家多出来的选项太少（${onlyFor("fam_rich").length} 件）`);
assert.ok(onlyFor("fam_poor").length >= 5, `清贫人家自己的选项太少（${onlyFor("fam_poor").length} 件）`);
// 每一章都有一处出身会让选项不一样
for (const [i] of S.chapters.entries()) {
  const evs = S.events.filter((e) => e.chapter === i + 1);
  assert.ok(evs.some((e) => e.options.some((o) => o.requires?.flags?.some((f) => f === "fam_rich" || f === "fam_poor") || o.requires?.flags?.includes("home_own") || o.requires?.notFlags?.includes("home_own"))) || i === 6,
    `第${i + 1}章没有一处看出身或家底的选项`);
}

// ---------- 3) 线接得上 ----------
const produced = new Set();
for (const e of S.events) for (const r of Object.values(e.resonance ?? {})) for (const f of r.flags) produced.add(f);
const readAnywhere = (f) =>
  S.events.some((e) => (e.requires.flags ?? []).includes(f) || (e.requires.notFlags ?? []).includes(f) || e.options.some((o) => (o.requires?.flags ?? []).includes(f))) ||
  C.endings.pair.some((x) => (x.requires.flags ?? []).includes(f)) || JSON.stringify(C.remembered ?? []).includes(`"${f}"`) || JSON.stringify(C.heirlooms ?? []).includes(`"${f}"`);
// 地图（content/maps/，地点内容那边的 PR）读、还没合进来的标记
const READ_BY_MAPS = ["p_bridge"];
for (const f of produced) assert.ok(readAnywhere(f) || READ_BY_MAPS.includes(f), `主线发了 ${f}，后面没人读`);
for (const f of ["p_knock", "p_promise", "p_wall_names", "p_capsule", "p_note"]) assert.ok(produced.has(f), `主线应该发 ${f}`);
// 第一章敲门 → 第七章长椅；第三章纸条 → 第七章长椅；第二章盒子 → 第七章挖
const bench = S.events.find((e) => e.id === "s7_bench");
assert.ok(bench.options.some((o) => o.requires?.flags?.includes("p_knock")) && bench.options.some((o) => o.requires?.flags?.includes("p_note")));
assert.ok(S.events.some((e) => e.chapter === 7 && (e.requires.flags ?? []).includes("p_capsule")));

// ---------- 3b) 主线认得这两个人：家境差、处淡了、吵翻了、对门不在了，读到的是不一样的那一份 ----------
// 按章里最后一天挑一遍 21 件，跟「小康对小康、处得一般」那一世比，看有几件换了写法
let knows = "";
{
  const run = (Pq, Pm, close, meiAlive = true) => {
    const ids = [];
    for (let n = 1; n <= 7; n++) for (const v of beatsOf(n)) {
      const g = pick(v, n === 7 ? 70 : S.chapters[n - 1].ages[1], { qing: { alive: true, flags: Pq }, mei: { alive: meiAlive, flags: Pm } }, { close, sync: 30, distance: 0 });
      ids.push(g.mirror ? g.mirror : g.qing);
    }
    return ids;
  };
  const changed = (a, b) => a.filter((e, i) => e.id !== b[i].id);
  const base = run([], [], 40);
  // 一个殷实一个清贫：一起过的那一份写的是两家的差别（条件里两个标记都要）
  const gap = changed(run(["fam_rich"], ["fam_poor"], 40), base);
  assert.ok(gap.length >= 6, `殷实对清贫只有 ${gap.length} 件换了写法：${gap.map((e) => e.id).join(" ")}`);
  for (const e of gap) assert.ok(["fam_rich", "fam_poor"].some((f) => (e.requires.flags ?? []).includes(f)), `${e.id}：殷实对清贫换上的变体应该看家境`);
  // 处淡了（亲近 5）：第三章起读到的是淡了的那一份
  const thin = changed(run([], [], 5), base);
  assert.ok(thin.length >= 10, `处淡了只有 ${thin.length} 件换了写法：${thin.map((e) => e.id).join(" ")}`);
  for (const e of thin) assert.ok(e.requires.maxClose != null, `${e.id}：处淡了换上的变体应该有 maxClose`);
  // 吵翻了：从第四章年三十起，大多数件读到的是冷的那一份
  const shut = run(["p_estranged"], ["p_estranged"], 5).slice(11);
  const cold = shut.filter((e) => e.requires.maxClose != null || (e.requires.flags ?? []).includes("p_estranged"));
  assert.ok(cold.length >= 8, `吵翻以后只有 ${cold.length}/${shut.length} 件是冷的：${shut.map((e) => e.id).join(" ")}`);
  assert.ok(shut.some((e) => (e.requires.flags ?? []).includes("p_estranged")), "吵翻了要有专门写给吵翻的变体");
  // 对门不在了：埋过的线（敲门、刻名字、盒子、纸条……）在一个人的那一份里还接得上
  const P_ALL = ["p_knock", "p_capsule", "p_wall_names", "p_note", "p_promise", "p_bridge"];
  const lone = changed(run(P_ALL, [], 40, false).slice(12), run([], [], 40, false).slice(12));
  assert.ok(lone.length >= 4, `对门不在了，埋过的线只在 ${lone.length} 件里接上：${lone.map((e) => e.id).join(" ")}`);
  for (const e of lone) assert.ok(e.requires.alone === true && (e.requires.flags ?? []).some((f) => P_ALL.includes(f)), `${e.id}：应该是写给一个人、读埋线标记的`);
  knows = `殷实对清贫 ${gap.length} 件换写法 / 处淡了 ${thin.length} 件 / 吵翻以后 ${cold.length}/${shut.length} 件是冷的 / 对门不在了 ${lone.length} 件接上埋下的线`;
}

console.log(`✓ 主线：${S.chapters.length} 章 ${S.events.length} 个变体，${combos} 种两人组合都有得过`);
console.log(`✓ 主线认得两个人：${knows}`);

// ---------- 5) 引擎：全影子人生里每章三件按顺序过（第一章躲不过，别的章没去就错过、记 sm_） ----------
{
  const NAMES = { qing: "青", mei: "梅" };
  const OFF = { qing: false, mei: false };
  const byId = new Map(S.events.map((e) => [e.id, e]));
  const replaced = new Set(S.events.flatMap((e) => e.replaces));
  const SLOT_AT = [[390, 480], [480, 720], [720, 930], [930, 1110], [1110, 1320]], SLOT_IDS = ["morning", "am", "pm", "evening", "night"];
  let lives = 0, beats = 0, there = 0, missed = 0;
  const forced = S.chapters.map(() => [0, 0]); // 每章 [硬塞的, 一共]：有人被叫醒、撤下手上的事、被挪过去
  const due = S.chapters.map(() => 0); // 每章躲不过的（fate.force），其中人本来就在那儿的不算硬塞
  for (let seed = 1; seed <= 12; seed++) {
    const s = G("lifeCreate")(seed * 7919, C);
    G("lifeConfirm")(s, C, "qing", NAMES);
    G("lifeConfirm")(s, C, "mei", NAMES);
    for (let t = 0; s.phase !== "ended"; t++) {
      G("worldAdvance")(s, C, 0.1, OFF);
      if (s.world && s.world.event) {
        const pe = s.world.event;
        const sev = byId.get(pe.eventId);
        if (sev && !pe.counted) { pe.counted = true; forced[sev.chapter - 1][1]++; if (pe.forced) forced[sev.chapter - 1][0]++; if ((s.world.fate.force || []).includes(sev.id)) due[sev.chapter - 1]++; }
        for (const r of pe.roles) if (!pe.choices[r] && s.world.event === pe) assert.equal(G("worldChoose")(s, C, r, G("lifeShadowChoose")(s, C, r, pe.eventId), true).error, null, `${pe.eventId}: 影子选了一条走不了的路`);
      }
      assert.ok(t < 900000);
    }
    lives++;
    for (const e of s.log) for (const r of ["qing", "mei"]) assert.ok(!replaced.has(e.events[r]), `${e.events[r]} 让主线顶替了，不该再从随机池里出来`);
    for (const r of ["qing", "mei"]) {
      const got = s.log.filter((e) => byId.has(e.events[r])).map((e) => ({ ev: byId.get(e.events[r]), age: e.age, minute: e.minute, turn: e.turn }));
      const keys = Array.from(got, (g) => g.ev.chapter * 10 + g.ev.beat);
      assert.deepEqual(keys, [...keys].sort((a, b) => a - b), `${seed}/${r}：主线要按章、按件的顺序过（${keys.join(" ")}）`);
      assert.equal(new Set(keys).size, keys.length, `${seed}/${r}：同一件过了两回`);
      const died = s.persons[r].diedAtAge ?? 999;
      for (const [ci, ch] of S.chapters.entries()) {
        const last = Math.min(ch.ages[1], ch.ages[0] + 14);
        if (died <= last) continue; // 这一章没活完：后面的件可能还没排到
        for (let b = 1; b <= 3; b++) {
          const k = (ci + 1) * 10 + b;
          if (keys.includes(k)) continue;
          // 能错过的章：没去就错过了，记一个 sm_<章>_<件>；开场那一章躲不过
          assert.ok(!ch.must, `${seed}/${r}：第${ci + 1}章第${b}件没过到（活到 ${died === 999 ? "最后" : died} 岁），这一章躲不过`);
          if (ci + 1 < S.chapters.length) assert.ok(s.persons[r].flags.includes(`sm_${ci + 1}_${b}`), `${seed}/${r}：错过了第${ci + 1}章第${b}件，没记 sm_${ci + 1}_${b}`);
          missed++;
        }
      }
      for (const f of s.persons[r].flags) { const m = /^sm_(\d+)_(\d+)$/.exec(f); if (m) assert.ok(!keys.includes(Number(m[1]) * 10 + Number(m[2])), `${seed}/${r}：过了的 ${f} 不该记成错过`); }
      for (const g of got) {
        const open = G("storyOpenTurn")(C, S.chapters[g.ev.chapter - 1], g.ev.beat - 1, 3);
        assert.ok(g.turn >= open, `${g.ev.id}：第 ${g.turn} 个日子就发生了，第${g.ev.beat}件要到第 ${open} 个日子才排上`);
        beats++;
        const k = SLOT_IDS.indexOf(g.ev.slot);
        if (g.minute >= SLOT_AT[k][0] && g.minute < SLOT_AT[k][1]) there++;
        // 关口那天让给关口；紧的章（第七章：60 以后五年一天，只有 65 不是关口日）关口那天也排，一天一件
        if (!G("storyTight")(C, S.chapters[g.ev.chapter - 1])) assert.ok(!G("storyMilestoneDay")(C, g.turn), `${g.ev.id}：发生在关口那天（${g.age} 岁）`);
      }
    }
  }
  // 强制的也是到了它自己那一段才发生：写好的晚饭、天黑和时候对得上
  assert.ok(there / beats > 0.97, `只有 ${Math.round((there / beats) * 100)}% 的主线发生在它写的那一段`);
  // 按章看强制的比例。童年到青年日子多，影子多半是自己走到那儿碰上的；第一章楼顶那一件原来写在晚上，三到五岁的孩子回回是被叫起来的，挪到了傍晚。
  // 中年以后一个日子是三五年（第五、六章各四个空日子，第七章连关口日三个），事是找上门来的：这是认下的，但也是在它写的那一段
  const rate = forced.map(([f, n]) => f / Math.max(n, 1));
  for (const i of [0, 1, 2, 3]) assert.ok(rate[i] <= 0.15, `第${i + 1}章强制的有 ${Math.round(rate[i] * 100)}%：日子够多的章，主线该是走到那儿碰上的`);
  console.log(`  各章硬塞的比例：${rate.map((x, i) => `${i + 1} ${Math.round(x * 100)}%`).join(" / ")}（章末躲不过的：${due.map((d, i) => `${i + 1} ${Math.round((d / Math.max(forced[i][1], 1)) * 100)}%`).join(" / ")}，人本来就在那儿的照常发生、不算）`);
  // 影子是跟着纸带走的，错过的该是少数（真人不去才错过）
  assert.ok(missed / (beats + missed) < 0.2, `影子人生错过了 ${missed}/${beats + missed} 件主线`);
  console.log(`✓ 引擎：${lives} 条全影子人生、${beats} 件主线，每章三件按顺序过，错过的 ${missed} 件都记了 sm_，除了第七章没有一件在关口那天，${Math.round((there / beats) * 100)}% 发生在它写的那一段 / 被顶替的旧事件一次没出`);
}

// ---------- 6) 引擎的几条规矩 ----------
{
  const NAMES = { qing: "青", mei: "梅" };
  const J = (x) => JSON.parse(JSON.stringify(x));
  const at = (age, last = false) => {
    // 这一岁的头一天（last：这一章最后一个日子）
    let t = 0;
    while (G("lifeTimeAt")(t).age < age) t++;
    if (last) while (G("lifeTimeAt")(t + 1).age <= age) t++;
    return t;
  };
  const fresh = (seed = 11) => { const s = G("lifeCreate")(seed, C); G("lifeConfirm")(s, C, "qing", NAMES); G("lifeConfirm")(s, C, "mei", NAMES); return s; };
  const today = (s, ms = false) => J(G("storyToday")(s, C, G("lifeTimeAt")(s.turn), ms));
  const OFF = { qing: false, mei: false }, ON = { qing: true, mei: true };
  const sceneOf = (s, r) => G("worldSceneAt")(C, s.world.actors[r].y).id;
  // 摊开：第二章（6~11 岁）第二件到 8 岁才排上（s2_names 自己写的是 7 岁）
  {
    const s = fresh();
    s.log.push({ turn: 0, age: 6, events: { qing: "s2_road", mei: "s2_road" }, choices: {} });
    s.turn = at(7);
    assert.equal(today(s).mirror, null, "7 岁还排不上第二章第二件");
    s.turn = at(8);
    assert.equal(today(s).mirror, "s2_names");
  }
  // 关口那天不排主线：六岁上学那天早上是关口，第二章第一件往后顺一天
  {
    const s = fresh();
    s.turn = at(6);
    G("worldStartDay")(s, C);
    assert.equal(s.world.fate.milestone, "m_school");
    assert.ok(!G("storyFindEvent")(C, s.world.fate.mirror || ""), "关口那天不排主线");
    s.turn = at(6) + 1;
    assert.equal(today(s).mirror, "s2_road");
  }
  // 强制：第一章最后一个日子，一件都没过的人到了它那一段（上午）被叫到楼道里，人在哪儿都一样
  {
    const s = fresh();
    s.turn = at(4);
    assert.deepEqual(today(s).force, [], "离章末还远，不强制");
    s.turn = at(5, true);
    G("worldStartDay")(s, C);
    assert.deepEqual(J(s.world.fate.force), ["s1_door"]);
    s.world.fate.qing = s.world.fate.mei = null; // 只看主线
    const street = C.map.scenes.find((x) => x.id === "street");
    s.world.actors.qing.y = street.floors[0];
    s.world.actors.qing.x = 1700;
    assert.equal(G("worldAdvance")(s, C, 0.1, ON).started, null, "早上还不到它那一段");
    s.world.slot = 1;
    s.world.minute = 480;
    assert.equal(G("worldAdvance")(s, C, 0.1, ON).started, null, "到了上午：这一段先给人自己走过去，不一开头就硬塞");
    for (const r of ["qing", "mei"]) assert.equal(G("worldPass")(s, C, r), null);
    const tick = G("worldAdvance")(s, C, 0.1, ON);
    assert.ok(tick.started && tick.started.eventId === "s1_door", "上午都定了、要开始过了还没碰上：躲不过的那件就发生");
    assert.ok(tick.started.forced, "这是硬塞的");
    assert.equal(sceneOf(s, "qing"), "building", "在楼下的人被放回楼里");
  }
  // 那一段过去了才马上发生；人都睡下了也是
  {
    const s = fresh();
    s.turn = at(5, true);
    G("worldStartDay")(s, C);
    s.world.fate.qing = s.world.fate.mei = null;
    s.world.slot = 3;
    s.world.minute = 930;
    assert.equal(G("worldAdvance")(s, C, 0.1, ON).started?.eventId, "s1_door", "上午已经过去了：马上发生");
  }
  // 第七章紧（60 以后五年一天，60、70 是关口，只有 65 空着）：关口那天也排，一天一件 —— 退休那天去公园、65 挖盒子、70 岁傍晚坐长椅。
  // 原来三件全挤在 65 岁那一天、一件接一件硬塞
  {
    const s = fresh();
    for (const r of ["qing", "mei"]) s.persons[r].lifespan = 99;
    s.turn = at(60);
    assert.ok(G("storyTight")(C, S.chapters[6]), "第七章算紧");
    assert.ok(!G("storyTight")(C, S.chapters[4]) && !G("storyTight")(C, S.chapters[5]), "第五、六章各有四个空日子，不紧");
    G("worldStartDay")(s, C);
    assert.ok(s.world.fate.milestone, "60 岁那天有关口");
    assert.ok(String(s.world.fate.mirror).startsWith("s7_park"), `退休那天也排上第七章第一件：${s.world.fate.mirror}`);
    const SLOT_IDS = ["morning", "am", "pm", "evening", "night"];
    const seen = [];
    for (let k = 0; G("lifeTimeAt")(s.turn).age <= 70 && s.phase === "life" && k < 400000; k++) {
      G("worldAdvance")(s, C, 0.5, OFF);
      const pe = s.world && s.world.event;
      if (pe) {
        const ev = G("lifeFindEvent")(C, pe.eventId);
        if (ev.chapter && !pe.seen7) { pe.seen7 = true; seen.push(`${G("lifeTimeAt")(s.turn).age}岁 ${ev.beat}:${SLOT_IDS[s.world.slot]}=${ev.slot}`); }
        for (const r of pe.roles) if (!pe.choices[r] && s.world.event === pe) G("worldChoose")(s, C, r, G("lifeShadowChoose")(s, C, r, pe.eventId), true);
      }
    }
    assert.deepEqual(seen.map((x) => x.split(":")[0]), ["60岁 1", "65岁 2", "70岁 3"], `第七章一天一件：${seen.join(" ")}`);
    // 关口先过（worldAdvance 每跳先看关口），选完路主线才在它那一段发生；强制的那条路也一样
    // （只剩一条路的关口不弹窗、直接记进长卷，所以按长卷 s.log 的先后查，不按弹出来的事件）
    const logged = s.log.map((e) => `${e.age}:${e.events.qing}`);
    for (const [age, ms, id] of [[60, "m_retire", "s7_park"], [70, "m_evening", "s7_bench"]]) {
      const a = logged.indexOf(`${age}:${ms}`), b = logged.findIndex((x) => x.startsWith(`${age}:${id}`));
      assert.ok(a >= 0 && b > a, `${age} 岁那天关口要在 ${id} 前面：${logged.filter((x) => x.startsWith(age + ":")).join(" ")}`);
    }
    for (const x of seen) { const [, got, want] = x.match(/(\w+)=(\w+)/); assert.equal(got, want, `发生在自己那一段：${seen.join(" ")}`); }
  }
  // 主线带人过桥：12 岁、家里不送去学琴的孩子，平时去不了河对岸；排上「过桥」的那天能去
  {
    const s = fresh();
    for (const r of ["qing", "mei"]) s.persons[r].flags = s.persons[r].flags.filter((f) => !["fam_rich", "fam_factory"].includes(f));
    s.turn = at(12) + 1; // 12 岁头一天是关口（这里当它已经过了）
    const ms12 = G("lifeMilestoneAt")(C, 12).id;
    s.log.push({ turn: at(12), age: 12, events: { qing: ms12, mei: ms12 }, choices: {} });
    G("worldStartDay")(s, C);
    const across = C.map.scenes.find((x) => x.id === "across");
    assert.equal(s.world.fate.mirror, "s3_bridge");
    assert.equal(G("worldSceneLock")(s, C, across, "qing"), null, "排上了过桥那件事，那天河对岸开着");
    s.world.fate.mirror = null;
    assert.match(G("worldSceneLock")(s, C, across, "qing") || "", /去/, "平时 12 岁还去不了河对岸");
  }
  // 家底门槛：不是殷实人家的孩子选不了铁皮青蛙；locks 里写着
  {
    const s = fresh();
    for (const r of ["qing", "mei"]) s.persons[r].flags = s.persons[r].flags.filter((f) => f !== "fam_rich");
    s.world.event = { eventId: "s1_door", kind: "mirror", roles: ["qing", "mei"], choices: {}, shadow: [] };
    assert.ok(J(G("lifeMilestoneLocks")(s, C)).qing.frog, "主线的锁也发给客户端");
    assert.match(G("worldChoose")(s, C, "qing", "frog", false).error || "", /走不了/);
    assert.equal(G("worldChoose")(s, C, "qing", "knock", false).error, null);
  }
  // 能错过（用户 12-01：自由度高，不必按主线走）：第四章第一件排上了没去，到了第二件排得上的日子它就过去了，
  // 两个人都记 sm_4_1，纸带接着排第二件、不硬塞；前三章住对门躲不过（must）
  {
    const s = fresh();
    for (const e of S.events) if (e.chapter < 4) s.log.push({ turn: 0, age: 3, kind: "solo", events: { qing: e.id, mei: e.id }, choices: {} });
    assert.ok(S.chapters.slice(0, 3).every((c) => c.must) && !S.chapters.slice(3).some((c) => c.must), "前三章躲不过，成年以后能错过");
    s.turn = G("storyOpenTurn")(C, S.chapters[3], 1, 3);
    // 第一件没摆出来过（让给了关口、家里的事）：不算过去，接着排第一件、不记 sm_
    const held = today(s), hev = S.events.find((e) => e.id === (held.mirror || held.qing));
    assert.equal(hev.chapter * 10 + hev.beat, 41, `第一件没摆出来过，接着排它（${hev.id}）`);
    assert.ok(!s.persons.qing.flags.includes("sm_4_1"), "没摆出来过的不记错过");
    for (const r of ["qing", "mei"]) s.persons[r].flags.push("ss_4_1"); // 摆出来过了、人没去
    const got = today(s);
    const ev = S.events.find((e) => e.id === (got.mirror || got.qing));
    assert.equal(ev.chapter * 10 + ev.beat, 42, `第一件没去，排上的是第二件（${ev.id}）`);
    for (const r of ["qing", "mei"]) assert.ok(s.persons[r].flags.includes("sm_4_1") && !s.persons[r].flags.includes("sm_4_2"), `${r} 记了错过第四章第一件`);
    // 第四章过完了：摆出来过、没去的都记上；梅的第三件一直没摆出来过（让给了别的事），不算她错过
    for (const r of ["qing", "mei"]) s.persons[r].flags.push("ss_4_2");
    s.persons.qing.flags.push("ss_4_3");
    s.turn = G("storyOpenTurn")(C, S.chapters[4], 0, 3);
    today(s);
    assert.ok(["sm_4_1", "sm_4_2", "sm_4_3"].every((f) => s.persons.qing.flags.includes(f)), "青：第四章三件都错过了");
    assert.ok(s.persons.mei.flags.includes("sm_4_2") && !s.persons.mei.flags.includes("sm_4_3"), "梅：没摆出来过的第三件不记错过");
    s.persons.mei.flags.push("sm_4_3"); // 下面只看「错过 4 件」那条线，两个人从同样的数起
    assert.ok(!s.persons.qing.flags.includes("sm_drift"), "错过 3 件还不算 sm_drift");
    s.persons.qing.flags.push("sm_6_1");
    today(s);
    assert.ok(s.persons.qing.flags.includes("sm_drift") && !s.persons.mei.flags.includes("sm_drift"), "错过 4 件打 sm_drift，只打自己");
  }
  console.log("✓ 引擎规矩：前三章躲不过、成年以后摆出来过没去才算错过、记 sm_ / 一章三件按章里的日子摊开 / 关口那天不排 / 章末躲不过的到了它那一段才发生、人放到那张图上 / 段过去了才马上发生 / 第七章一天一件（退休那天、65、70） / 主线那张图当天开着 / 家底门槛服务器也拦");
}
