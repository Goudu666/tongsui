// 剧情测试：不走地图，只模拟「命运」——每个日子把命运准备好的事件直接结算（两个人都到场），
// 用随机选择探索所有分支，检查：
//   0) 各自的事按人算：两个人都会高考、都会面对要不要去外地
//   1) 每个事件都有机会被遇到（没有因为条件写错而永远触发不了的剧情）
//   2) 跨阶段的故事线索真的能连起来（标记被打上、被后面的事件读到）
//   3) 新的条件：亲近 / 默契 / 距离 / 对方离开以后、共鸣与错位的共同标记
//   4) 多结局：每种结局和一生小结的条件都有人能走到；结局按顺序匹配
//   5) 隔世的事：人生三世一串地连着过（带着上一世的传承投胎），上一世留下的痕迹这一世真的撞得见
import { readFileSync } from "node:fs";
import { loadEngine } from "../../tools/engine.mjs";
import assert from "node:assert/strict";
import { allHomes } from "./homes.mjs";
import { pursuitOnly } from "./pursuit_only.mjs";

const code = readFileSync(new URL("../build/index.js", import.meta.url), "utf8");
const G = loadEngine(code, { console, JSON, Math });
const C = allHomes(G("CONTENT"));
const lifeCreate = G("lifeCreate"), lifeConfirm = G("lifeConfirm"), lifeReroll = G("lifeReroll");
const lifeResolveEvent = G("lifeResolveEvent"), lifeEndDay = G("lifeEndDay"), lifeRand = G("lifeRand");
const lifeApplyBond = G("lifeApplyBond"), lifeApplySelf = G("lifeApplySelf"), growthCtx = G("growthCtx");
const DAILY = C.map.actions.filter((a) => Object.keys(a.stats).length > 0);
const lifeEligible = G("lifeEligible"), lifeTimeAt = G("lifeTimeAt"), lifeEnding = G("lifeEnding");
const lifeMilestoneFor = G("lifeMilestoneFor"), lifeSeenIds = G("lifeSeenIds"), lifeOptionLock = G("lifeOptionLock"), lifeTrack = G("lifeTrack");

const CHAIN_PICK = ["h_photo_two", "h_nested_box", "h_noted_books", "h_photo", "h_tin_box", "h_books"];
const byId = new Map(C.events.map((e) => [e.id, e]));

/**
 * 模拟一生。choose(s, role, ev) 返回选项 id。
 * near：这一天两个人碰上、一起做点什么的概率。这里不走地图，就用一次同框的亲近来代替
 *（亲近是走动出来的：一天既没同框也没共鸣就会淡，见 growth.ts）。
 * legacy：上一世留下的传承（不传就是头一世）。
 */
// 不往那儿走的人（自由度高，碰不碰得上都行）：一部分人生里，碰得上的由头有 skip 成没去。
// 用种子和事件 id 算，不动 lifeRand 的随机数顺序
const skipHash = (seed, id) => { let h = seed >>> 0; for (const ch of id) h = (Math.imul(h ^ ch.charCodeAt(0), 2654435761) >>> 0); return (h % 100) / 100; };
// born：真投胎（docs/BIRTH.md），两个人各住各的；不写就是都住老楼。别处人家的图还没进内容时，真投胎也都落在老楼
const APART = C.map.scenes.filter((x) => x.home).length > 1;
function story(seed, choose, rerolls = 0, near = 0.5, legacy = undefined, skip = 0, born = false) {
  const s = lifeCreate(seed, C, legacy, G("eraPickCohort")(C, seed), born); // 五个出生年代都抽（只在某个年代才有的事也要出得来）
  for (let i = 0; i < rerolls; i++) { lifeReroll(s, C, "qing"); lifeReroll(s, C, "mei"); }
  // 老物件会变（atlas.ts）：面前摆着会变的那几件，就带上（先挑变过一回的），链尾那几个藏着的结局才走得到
  for (const r of ["qing", "mei"]) {
    const pick = CHAIN_PICK.find((id) => (s.rolls[r].offer || []).includes(id));
    if (pick) G("legacyPick")(s, r, pick);
  }
  lifeConfirm(s, C, "qing", { qing: "青", mei: "梅" });
  lifeConfirm(s, C, "mei", { qing: "青", mei: "梅" });
  // 这里不走地图，没人写作业也没人踢球，属性不会自己长。按种子把属性铺开，
  // 好让每条分数线都有人够得着、有人够不着（考上的和没考上的剧情都要有人走到）
  for (const r of ["qing", "mei"]) for (const k of ["body", "mind", "charm"]) s.persons[r].stats[k] = 3 + Math.floor(lifeRand(s) * 71) / 10;
  // 这里也没人停下来练爱好（server/src/free.ts）。奔着「练出来才碰得上」的事走的时候，把练出来的标记先给上（toward 挑的，见下）
  for (const r of ["qing", "mei"]) G("lifeAddFlags")(s.persons[r], choose.trained);
  const seen = [];
  let guard = 0;
  while (s.phase !== "ended") {
    const w = s.world;
    const fate = w.fate;
    const alive = ["qing", "mei"].filter((r) => s.persons[r].alive);
    if (fate.milestone) {
      // 关口：轮得到的人从够得着的路里选
      const ev = byId.get(fate.milestone);
      const due = alive.filter((r) => lifeMilestoneFor(ev, s.persons[r]) && !lifeSeenIds(s, r)[ev.id]);
      if (due.length > 0) {
        const choices = {};
        for (const r of due) {
          const open = ev.options.filter((o) => !lifeOptionLock(ev, o, s.persons[r], 0, G("lifePairBond")(s, r)));
          assert.ok(open.length >= 1, `${ev.id}: ${r} 没有任何一条路可走`);
          choices[r] = choose(s, r, { ...ev, options: open });
          assert.ok(open.some((o) => o.id === choices[r]), `${ev.id}: 选了一条走不了的路 ${choices[r]}`);
        }
        const entry = lifeResolveEvent(s, C, { eventId: ev.id, kind: "milestone", roles: due, choices, shadow: [], swing: {} });
        for (const r of due) { seen.push(r + ":" + ev.id); assert.ok(entry.results[r].track, "关口之后每个人都要落在一条路上"); }
      }
    }
    // 出门（server/src/outside.ts）：这里不走 worldChoose，结算完照它的样子记一笔、再交给 outsideAfterEvent——选了 goto 的人真被送到海边、乡下、早市，
    // 命运给他换上那张图上的事（下面各自的事接着就过）。海边、乡下的小事只有这样排得进来（早上排事的时候人还在床上，trip 的图去不了），
    // 所以是真把人送过去，而不是在 sceneHeld 里把 trip 的图当成「等着」放过
    const settle = (pe) => { lifeResolveEvent(s, C, pe); w.done.push(pe.eventId); G("outsideAfterEvent")(s, C, pe); };
    // 两个人一块儿被送到海边、乡下：outsideAfterEvent 再给两个人排一件那儿的 mirror（招待所的夜里、露天电影），接着过
    const skipToday = (id) => skip > 0 && skipHash(seed, id) < skip;
    // 由头（cue_day.ts）：这一天从早到晚，够条件的都走过去碰一碰；skip 的那几件当作没往那儿走
    const slot = w.slot;
    for (let sl = 0; s.turn > 0 && sl < G("SLOTS").length; sl++) {
      w.slot = sl;
      for (const h of G("cueHints")(s, C)) {
        const roles = h.role ? [h.role] : ["qing", "mei"];
        if (h.lack || !G("worldOverlaps")(h.ev.when, sl) || w.done.includes(h.ev.id) || skipToday(h.ev.id) || !G("cueRoom")(s, C, h.role ?? null)) continue;
        settle({ eventId: h.ev.id, kind: h.ev.kind, roles, choices: Object.fromEntries(roles.map((r) => [r, choose(s, r, h.ev)])), shadow: [] });
        seen.push((h.role ?? "pair") + ":" + h.ev.id);
      }
    }
    w.slot = slot;
    for (let k = 0; k < 2 && fate.mirror && alive.length === 2 && !w.done.includes(fate.mirror); k++) {
      const ev = byId.get(fate.mirror);
      const choices = { qing: choose(s, "qing", ev), mei: choose(s, "mei", ev) };
      settle({ eventId: ev.id, kind: "mirror", roles: ["qing", "mei"], choices, shadow: [] });
      seen.push("pair:" + ev.id);
    }
    for (const r of alive) {
      if (!fate[r] || w.done.includes(fate[r])) continue;
      const ev = byId.get(fate[r]);
      settle({ eventId: ev.id, kind: "solo", roles: [r], choices: { [r]: choose(s, r, ev) }, shadow: [] });
      seen.push(r + ":" + ev.id);
    }
    // 多出来的那一件：一人半句、猜拳定（talk.ts）
    if (fate.side && alive.length === 2 && !w.done.includes(fate.side)) {
      const ev = byId.get(fate.side);
      settle({ eventId: ev.id, kind: "mirror", roles: ["qing", "mei"], choices: { qing: choose(s, "qing", ev), mei: choose(s, "mei", ev) }, shadow: [] });
      seen.push("pair:" + ev.id);
    }
    // 头等人家安排的（treat.ts）：主线过完了，车把两个人接过去
    if (fate.treat && alive.length === 2 && !w.done.includes(fate.treat)) {
      const ev = byId.get(fate.treat);
      settle({ eventId: ev.id, kind: "mirror", roles: ["qing", "mei"], choices: { qing: choose(s, "qing", ev), mei: choose(s, "mei", ev) }, shadow: [] });
      seen.push("pair:" + ev.id);
    }
    // 一辈子的线（arc.ts）：照 worldFate 的样子排在当天那几件后头；早上排好了、对方今天先走了一步的，这一版不来
    for (const r of alive) {
      const id = fate.arc && fate.arc[r];
      if (!id || w.done.includes(id) || !G("arcStill")(s, r, byId.get(id))) continue;
      settle({ eventId: id, kind: "solo", roles: [r], choices: { [r]: choose(s, r, byId.get(id)) }, shadow: [] });
      seen.push(r + ":" + id);
    }
    // 日子不只是事件：每人每天还会上学、写作业、玩、干活里挑两样（长属性，也让岁数大了不至于荒废）
    for (const r of alive) for (let i = 0; i < 2; i++) lifeApplySelf(s.persons[r], DAILY[Math.floor(lifeRand(s) * DAILY.length)].stats, growthCtx(s, C, "action"));
    if (alive.length === 2 && lifeRand(s) < near) {
      // 形影不离的一天里不止一起做一件事
      lifeApplyBond(s, C, { close: near > 0.9 ? 3 : 1 });
      w.warm = true;
    }
    for (const r of alive) w.actors[r].asleep = true;
    lifeEndDay(s, C);
    assert.ok(++guard < 200, "一生不该超过 200 个日子");
  }
  return { s, seen };
}

// 两种玩家：随手乱选的，和性格前后一致的（按自己攒下的性格标签选，和影子一样）
// 由头的选项有家底门槛（requires / cost），乱选也只在自己选得了的里面挑
const randomChoice = (s, role, ev) => {
  const open = !ev.cue ? ev.options : ev.options.filter((o) => !G("lifeOptionLock")(ev, o, s.persons[role], 0));
  return open[Math.floor(lifeRand(s) * open.length)].id;
};
const steadyChoice = (s, role, ev) => G("lifeShadowChoose")(s, C, role, ev.id);

// ---------- 1. 内容规模 ----------
{
  const count = (stage, kind) => C.events.filter((e) => e.stage === stage && (!kind || e.kind === kind)).length;
  const want = { childhood: 36, teen: 24, young: 24, middle: 16, old: 9 };
  for (const [stage, n] of Object.entries(want)) assert.ok(count(stage) >= n, `${stage} 事件太少：${count(stage)} < ${n}`);
  for (const season of ["spring", "summer", "autumn", "winter"]) {
    const m = C.events.filter((e) => e.stage === "childhood" && e.kind === "mirror" && (e.seasons.length === 0 || e.seasons.includes(season))).length;
    assert.ok(m >= 6, `童年${season}可抽的默契事件太少：${m}`);
  }
  const zones = new Set(C.events.filter((e) => e.kind === "mirror").map((e) => e.where));
  for (const z of ["roof", "hallway", "breakfast", "river", "alley", "school", "bikeshop"]) assert.ok(zones.has(z), `没有发生在 ${z} 的默契事件`);
  for (const f of C.families) {
    const own = C.events.filter((e) => f.traits.some((t) => (e.requires.flags ?? []).includes(t)));
    assert.ok(own.length >= 3, `${f.name} 的专属剧情不足 3 个`);
  }
  for (const t of C.talents.filter((t) => t.flags.length > 0)) {
    const own = C.events.filter((e) => t.flags.some((f) => (e.requires.flags ?? []).includes(f)));
    assert.ok(own.length >= 1, `${t.name} 没有专属剧情`);
  }
  for (const ev of C.events) {
    // 关口里只有一条路的（上小学、退休）不用选，也就不用标性格；要两个人同时动手的事（tandem、duo）不是选出来的，on / off 是引擎折的；对答案的、猜拳定的（talk）也看不出性子
    for (const o of ev.options) assert.ok(o.tags.length > 0 || (ev.kind === "milestone" && ev.options.length === 1) || ev.tandem || ev.duo || ev.talk === "half" || ev.talk === "fist", `${ev.id}.${o.id} 没有性格标签，影子不会学`);
    if (ev.kind === "mirror" && !ev.duo) assert.ok(Object.keys(ev.resonance).length >= 1, `${ev.id} 没有任何共鸣`);
  }
  console.log(`✓ 规模：${C.events.length} 个事件 / 每季都有默契事件 / 七个地点都有 / ${C.families.length} 户人家各有专属线 / ${C.talents.length - 1} 种天赋各有专属剧情`);
}

// ---------- 2. 新条件 ----------
{
  const t = lifeTimeAt(0);
  const bond = { sync: 20, close: 40, distance: 2 };
  const ev = (rq) => ({ id: "x", stage: "childhood", seasons: [], requires: rq });
  const ok = (rq, c = { bond, alone: false }) => lifeEligible(ev(rq), t, [], {}, c);
  assert.ok(ok({ minClose: 40, maxClose: 40 }));
  assert.ok(!ok({ minClose: 41 }));
  assert.ok(!ok({ maxSync: 19 }));
  assert.ok(ok({ minDistance: 2 }) && !ok({ maxDistance: 1 }));
  assert.ok(!ok({ alone: true }) && ok({ alone: false }));
  assert.ok(ok({ alone: true }, { bond, alone: true }) && !ok({ alone: false }, { bond, alone: true }));
  assert.ok(!lifeEligible(ev({ alone: true }), t, [], {}), "没有上下文时不出现 alone 事件");

  // 共鸣的共同标记两个人都拿到；错位的共同标记也是
  const withRes = C.events.find((e) => e.kind === "mirror" && Object.values(e.resonance).some((r) => r.flags.length > 0));
  assert.ok(withRes, "应该有带共同标记的共鸣");
  const [oid, res] = Object.entries(withRes.resonance).find(([, r]) => r.flags.length > 0);
  const { s } = { s: lifeCreate(3, C) };
  lifeConfirm(s, C, "qing", { qing: "青", mei: "梅" });
  lifeConfirm(s, C, "mei", { qing: "青", mei: "梅" });
  lifeResolveEvent(s, C, { eventId: withRes.id, kind: "mirror", roles: ["qing", "mei"], choices: { qing: oid, mei: oid }, shadow: [] });
  for (const f of res.flags) for (const r of ["qing", "mei"]) assert.ok(s.persons[r].flags.includes(f), `${r} 应得到 ${f}`);
  const withDis = C.events.find((e) => e.kind === "mirror" && e.dissonance.flags.length > 0);
  assert.ok(withDis, "应该有带共同标记的错位");
  lifeResolveEvent(s, C, { eventId: withDis.id, kind: "mirror", roles: ["qing", "mei"], choices: { qing: withDis.options[0].id, mei: withDis.options[1].id }, shadow: [] });
  for (const f of withDis.dissonance.flags) for (const r of ["qing", "mei"]) assert.ok(s.persons[r].flags.includes(f));
  console.log(`✓ 条件：亲近/默契/距离范围 / 对方离开以后 / 共鸣「${res.memory ?? oid}」和错位都给两人打上共同标记`);
}

// 补几条完整人生，走辍学领工钱、教书、码头、出书和开铺子的路。只改选项偏好。窗口窄的事
// 在 1500 世里各只出现零到几回，日常行动表、事件池一变就落空。单独验证，不把它们算进分布。
const focusedChoice = (s, role, ev) => {
  const prefer = {
    m_junior: "key", fw_write_post: "send", fw_write_reject: "door", fw_write_book: "print",
    lv_sea: "go", lv_sea_back: "go", t_family_trouble: "quit",
    m_job: role === "qing" ? "teach" : "labor", m_rise: role === "qing" ? "up_teach" : "up_labor",
  }[ev.id];
  return prefer && ev.options.some((o) => o.id === prefer) ? prefer : randomChoice(s, role, ev);
};
const focused = [5, 26, 94, 113, 339].map((seed) => story(seed, focusedChoice));
// 多了长大以后回海边、乡下的事，开铺赔本、童年养鸽到老年重逢、隔世喜报在抽样里都可能落到零。
// 用真实选项重走。上一世两人给孩子报本市大学，下一世沿用实际留下的痕迹，不直接塞标记。
// 定向回放不钉死种子：内容一动（多几件事、多几样行动），同一个种子走的就不是原来那条路了，
// 钉死的种子会在别人的 PR 合进来以后无缘无故变红。从原来那个种子起往后找头一条走得到的，找 TRIES 条还没有才算挂。
const TRIES = 1500;
const saw = (run, id) => run.seen.some((key) => key.endsWith(":" + id));
const seek = (what, from, run, ok) => {
  for (let seed = from; seed < from + TRIES; seed++) { const r = run(seed); if (ok(r)) return r; }
  assert.fail(`定向回放从第 ${from} 条起找了 ${TRIES} 条，没有走到 ${what}`);
};
// 成了一家、有孩子、孩子高考想到一起，三道坎连着过：随手选的一千条里才一条（主线上也是），这三处照着选，别的照旧
const uniChoice = (s, role, ev) => {
  const prefer = { m_wed: "us", y_kid: "yes", mk_gaokao: "uni" }[ev.id];
  return prefer && ev.options.some((o) => o.id === prefer) ? prefer : focusedChoice(s, role, ev);
};
const shop = seek("lv_shop_month", 191, (seed) => story(seed, focusedChoice), (r) => saw(r, "lv_shop_month"));
// 灰鸽子要小时候两人一起养过小灰（c_xiaohui 选到一处）、又都活到老，照这个选
const pigeonChoice = (s, role, ev) => ev.id === "c_xiaohui" ? "raise" : focusedChoice(s, role, ev);
const pigeon = seek("o_pigeon_roof", 370, (seed) => story(seed, pigeonChoice), (r) => saw(r, "o_pigeon_roof"));
const parents = seek("两人替孩子报了同一个志愿（p_kid_uni）", 422, (seed) => story(seed, uniChoice, 0, 0.95), (r) => r.s.legacy.traces.includes("p_kid_uni"));
const notice = seek("l_old_notice", 1, (seed) => story(seed, focusedChoice, 0, 0.5, JSON.parse(JSON.stringify(parents.s.legacy))), (r) => saw(r, "l_old_notice"));
// 「又一张」（e_album）：带着变过一回的合影投胎（上一世留下 h_photo_two），这一世两个人又成了一家。抽样 1500 条里 0 到 2 回（main 上 2 回），
// 别处改一件事的条件挪了随机数就落到 0（「成了家才问要不要孩子」那一笔就是）。照样用真实选项重走：二十八岁两个人都选跟对门过，形影不离
const wedChoice = (s, role, ev) => ev.id === "m_wed" && ev.options.some((o) => o.id === "us") ? "us" : focusedChoice(s, role, ev);
const albumLegacy = () => { const l = JSON.parse(JSON.stringify(parents.s.legacy)); if (!l.heirlooms.includes("h_photo_two")) l.heirlooms.unshift("h_photo_two"); return l; };
const album = seek("e_album", 1, (seed) => story(seed, wedChoice, 0, 0.95, albumLegacy()), (r) => r.s.ending.pair === "e_album");
// 两家孩子同岁、三到五岁那几年在楼道里塞画片（kd_door）：窗口就一两个日子，1500 条里 0 到 1 回。两个人各成各的家、同一年要孩子
const kidChoice = (s, role, ev) => {
  const prefer = { m_wed: "other", y_kid: "yes" }[ev.id];
  return prefer && ev.options.some((o) => o.id === prefer) ? prefer : focusedChoice(s, role, ev);
};
const cards = seek("kd_door", 1, (seed) => story(seed, kidChoice, 0, 0.95), (r) => saw(r, "kd_door"));
focused.push(shop, pigeon, parents, notice, album, cards);
// 门不当户不对、成了一家（e_garlic）：要不住一处、一个殷实以上一个清贫以下
if (APART) focused.push(seek("e_garlic", 1, (seed) => story(seed, wedChoice, 0, 0.95, undefined, 0, true), (r) => r.s.ending.pair === "e_garlic"));
// 成了一家、有了孩子以后的事（mt_mr_*），和新家小区里的事（pl_nh_*）：不住一处的两个人先得成家，随手乱选的里头少，
// 窗口窄的（上哪个小学、写谁的、一垄葱）4500 条里也可能是 0。照成家、要孩子的选法一条一条往下走，走到每件都碰上过
const homeChoice = (s, role, ev) => ev.id === "y_kid" && ev.options.some((o) => o.id === "yes") ? "yes" : wedChoice(s, role, ev);
if (APART) {
  const left = new Set(C.events.filter((e) => /^(mt_mr_|pl_nh_)/.test(e.id) && !(e.requires?.flags ?? []).includes("home_own")).map((e) => e.id));
  for (let seed = 1; left.size > 0 && seed <= TRIES; seed++) {
    const run = story(seed, homeChoice, 0, 0.95, undefined, 0, true);
    const got = run.seen.map((k) => k.split(":")[1]).filter((id) => left.has(id));
    if (got.length > 0) focused.push(run);
    for (const id of got) left.delete(id);
  }
  assert.deepEqual([...left], [], "成了一家以后的事，照成家的选法走也走不到");
}
// 两家孩子同岁、上中学那几年在早点铺排队（kd_queue）：和 kd_door 一样，各成各的家、同一年要孩子
focused.push(seek("kd_queue", 1, (seed) => story(seed, kidChoice, 0, 0.95), (r) => saw(r, "kd_queue")));
// 大院的和小洋楼的老了以后一块儿捐书（pl_lb_donate）：得一个生在大院、一个生在小洋楼，又都活过七十五，一千来条里才一回，抽样也会是 0。
// 先只投胎看住处（不用过完一辈子），对得上的才往下走：六十来条碰上一回，给到 600 条
if (APART) {
  const homes = (seed) => { const s = lifeCreate(seed, C, undefined, G("eraPickCohort")(C, seed), true); return ["qing", "mei"].map((r) => G("birthHomeOf")(s, r)).sort().join(); };
  let run = null, tried = 0;
  for (let seed = 1; !run && tried < 600; seed++) {
    if (homes(seed) !== "compound,villa") continue;
    tried++;
    const r = story(seed, randomChoice, 0, 0.95, undefined, 0, true);
    if (saw(r, "pl_lb_donate")) run = r;
  }
  assert.ok(run, `大院配小洋楼的走了 ${tried} 条，没有一条老了一块儿捐书`);
  focused.push(run);
}
// 「十点的灯」（e_night_school）：排队时撞上夜大招生、报了名、又念了下来，才有这一盏灯。随机选的一千来条里三到七回，抽样会是 0。照着报名、念完去找
const nightChoice = (s, role, ev) => ({ fh_road_quota: "try", fh_quota_night: "keep" })[ev.id] ?? focusedChoice(s, role, ev);
focused.push(seek("e_night_school", 1, (seed) => story(seed, nightChoice), (r) => r.s.ending.pair === "e_night_school"));
const focusedEvents = new Set(focused.flatMap(({ seen }) => seen.map((key) => key.split(":")[1])));
const focusedPairs = new Set(focused.map(({ s }) => s.ending.pair));

// ---------- 3. 探索：一半随机、一半性格一致，跑很多条人生 ----------
const LIVES = 1500;
// 停下来练爱好的人才碰得上的（pursuit_only.mjs）：这儿没人停下来练，由 pursuit_events.test 钉着
const practised = pursuitOnly(C);
// 形影不离的、常碰上的、偶尔碰上的、各过各的
const NEAR = [0.95, 0.7, 0.4, 0.1];
const hit = new Map(C.events.map((e) => [e.id, 0]));
const pairEnd = new Map(C.endings.pair.map((e) => [e.id, 0]));
const lifeEnd = new Map(C.endings.lives.map((e) => [e.id, 0]));
// 一世的结局 = 两人的结局 × 各自的一生小结（两人不分先后）
const combos = new Set();
const flagsSeen = new Map();
let luckyLives = 0; // 走的时候运气还在 9 以上的人
const trackSeen = new Set(); // 40 岁时走在哪条路上
let turns = 0, evs = 0, mems = 0;
// 三世一串：第二、三世带着上一世的传承投胎，隔世的事才遇得到。
// 藏着的天赋要先出过事才抽得到，光靠三世撞不够，所以每隔一串当作「三件事都出过」的人生线
const CHAIN = 3;
const noted = new Map(C.remembered.map((a) => [a.id, 0]));
const talentSeen = new Map();
let legacy;
// 过一世：三世一串，第二、三世带着上一世的传承投胎（下面的补抽也走这里，规矩一样）
function oneLife(seed) {
  const nth = (seed - 1) % CHAIN;
  if (nth === 0) legacy = undefined;
  if (nth === 1 && Math.floor(seed / CHAIN) % 2 === 0) legacy.marks = [...C.legacy.marks];
  // 老物件链要连着三世才走到头，三世一串撞不够：每隔一串当作链已经变过一回（面前摆着变过的那几件）。
  // 原来是每隔两串：「又一张」那个结局 1500 条里只走到 1 回，内容一动（多几件行动、几件小事）就抽成 0
  if (nth === 2 && Math.floor(seed / CHAIN) % 2 === 0) for (const id of ["h_photo_two", "h_nested_box", "h_noted_books"]) if (!legacy.heirlooms.includes(id)) legacy.heirlooms.unshift(id);
  // 「两家孩子同岁、一块儿长大」的痕迹（p_kids_tongsui）要上一世两家都有孩子、又在孩子的事上同路，1500 条里只有个位数的人带着投胎，
  // 读它的「暖气片后头」（l_door_marks）跟着内容一动就抽成 0（三扇门那一轮就是，docs/MEANS.md 第八节）：每四串当作有一串上一世留下了这个痕迹
  if (nth === 1 && Math.floor(seed / CHAIN) % 4 === 1 && !(legacy.traces || []).includes("p_kids_tongsui")) legacy.traces = [...(legacy.traces || []), "p_kids_tongsui"];
  // 每五世里有一世不怎么逛：碰得上的由头六成没去
  const { s, seen } = story(seed * 2654435761, seed % 2 ? randomChoice : steadyChoice, seed % 4, NEAR[Math.floor(seed / 4) % NEAR.length], legacy, seed % 5 === 3 ? 0.6 : 0, Math.floor(seed / CHAIN) % 2 === 1); // 一半的人家真投胎：不住一处的那些事也要有人碰上
  legacy = JSON.parse(JSON.stringify(s.legacy));
  return { s, seen, nth };
}
for (let seed = 1; seed <= LIVES; seed++) {
  const { s, seen, nth } = oneLife(seed);
  assert.equal(s.life, nth + 1);
  for (const id of s.noted) noted.set(id, noted.get(id) + 1);
  for (const r of ["qing", "mei"]) talentSeen.set(s.persons[r].talentId, (talentSeen.get(s.persons[r].talentId) ?? 0) + 1);
  if (nth === 0) for (const r of ["qing", "mei"]) assert.ok(!s.persons[r].flags.some((f) => f.startsWith("leg_")), "头一世不带上一世的痕迹");
  for (const k of seen) { const id = k.split(":")[1]; if (hit.has(id)) hit.set(id, hit.get(id) + 1); }
  const once = seen.filter((k) => !byId.get(k.split(":")[1])?.cue?.again); // 写了 again 的由头（讲价、理发）过几天还能来
  assert.equal(new Set(once).size, once.length, "默契事件一生只出现一次，各自的事和关口每人一生只遇一次");
  for (const r of ["qing", "mei"]) trackSeen.add(lifeTrack(C, s.persons[r], 40).id);
  assert.ok(s.ending, "人生结束时要有结局");
  pairEnd.set(s.ending.pair, pairEnd.get(s.ending.pair) + 1);
  combos.add([s.ending.pair, ...[...s.ending.lives ? Object.values(s.ending.lives) : []].sort()].join("|"));
  for (const r of ["qing", "mei"]) {
    lifeEnd.set(s.ending.lives[r], lifeEnd.get(s.ending.lives[r]) + 1);
    for (const f of s.persons[r].flags) flagsSeen.set(f, (flagsSeen.get(f) ?? 0) + 1);
    for (const v of Object.values(s.persons[r].stats)) assert.ok(v >= 0 && v <= 10);
    if (s.persons[r].stats.luck >= 9) luckyLives++;
  }
  const end = s.log.at(-1);
  assert.equal(end.kind, "end");
  assert.ok(end.text.includes("「") && end.text.includes("青") && end.text.includes("梅") && !end.text.includes("{name}"), "长卷末尾要写出结局和两人的一生");
  turns += s.turn; evs += seen.length; mems += s.memories.length;
}
{
  // 等别的线程发的标记（tools/build-content.mjs 的 PENDING_FLAGS）：发标记的合进来以前，要它的事件出不来
  const PENDING = ["fam_factory", "uni_abroad", "school_paid", "job_pull", "job_succeed", "home_unit",
    // 十八岁的助学贷款：这里的机器人高考不怎么走清贫背贷款那条，还清了那两件事抽不到
    "loan",
    // 成家和下一代：孩子关口 kid_* 走地图那边（world.ts 按孩子岁数排的关口），这里不走地图，读它们的事件出不来
    "kid_prim_key", "kid_prim_near", "kid_mid_key", "kid_mid_near", "kid_high_key", "kid_high", "kid_trade", "kid_uni_top", "kid_uni", "kid_away", "kid_work",
    // 人际圈子（docs/CIRCLE.md）：托亲戚、托人买房要的门路是地图上走动攒的（菜单上的事），这里不走地图，欠不下这两笔人情
    "owe_kin", "kin_cold", "owe_house"];
  // 这里不走地图，也就不攒钱：三十岁买不起房（m_settle 的 buy 要 200 块），要 home_own 的事件在这儿出不来，由 paths.test 那种过日子的模拟兜着
  // rich_saved 同理：只有 mn_rich_fall 里「把积蓄都拿出来」（花 60）发得出，这里攒不下 60 块，读它的 mn_rich_saved_old 只靠零星几个人碰运气
  // （12-01 岔路事件一加，随机数一挪就落到 0）。钱够不够得着由 paths.test / means.test 那种过日子的模拟兜着
  const NO_MONEY = ["home_own", "rich_saved"];
  // 本事（sk_，docs/SKILLS.md）也一样：要在地图上点开菜单去上课才学得到手，这里不走地图。学不学得到手由 skill.test 兜着
  // 拉钩（docs/PROMISE.md）也一样：要两个人伸手才拉得上，这里的机器人不伸手。兑上两回才有的 x_promises_kept 由 promise.test 兜着
  // 班上得多了、假请得多了（sh_，content/shifts.yaml）也一样：要在地图上上班才攒得出来，由 shift.test 兜着
  // 爱好练到几级（pu_）、做成的东西（pm_）、好好学习那条线走到几级（pl_，content/pursuits）也一样：要点一下、一回一回做下去才有，这里不做。
  // 做不做得到由 pursuit.test 兜着，读这些标记的事和结局走不走得到由 read_paint.test 这样各条线自己的测试兜着
  const NO_PROMISE = ["x_promises_kept"];
  // 往下接着的标记（学习五级才考得了研，考了研才有 grad、ms、scholar）由 pursuit_only.mjs 往下推
  const held = (flags) => (flags ?? []).some((f) => PENDING.includes(f) || NO_MONEY.includes(f) || NO_PROMISE.includes(f) || /^(sk|sh|pu|pm|pl)_/.test(f) || practised.flags.has(f));
  // 事情出在哪张图上，那张图得去得了：新房小区要先买上房（scene 的 unlock），这里也走不到
  const sceneHeld = (where) => {
    if (!where) return false;
    const u = C.map.scenes.find((x) => x.id === C.map.zones.find((z) => z.id === where).scene).unlock;
    return !!u && (held(u.flags) || (u.any?.length > 0 && u.any.every((q) => held(q.flags))));
  };
  const waits = (id) => held(byId.get(id).requires?.flags) || held(byId.get(id).requires?.either?.flags) || sceneHeld(byId.get(id).where);
  // 读「两家孩子同岁、一块儿长大」（p_kids_tongsui）的事：这一世两家都有孩子、孩子的事又同路才有这个标记，1500 条里个位数的人，
  // 跟着随机数顺序在 0 和几回之间跳（12-01 岔路事件一加，老年的池子宽了，kd_old_new_year 就落到 0）。
  // 不靠抽样：钉住标记发得出来（kids.yaml 的共鸣），读它的事只要这一个稀有标记卡着（下面的一生小结、街坊记住的事同理）
  const kidsRare = (flags) => (flags ?? []).includes("p_kids_tongsui");
  assert.ok(C.events.some((e) => Object.values(e.resonance ?? {}).some((r) => (r.flags ?? []).includes("p_kids_tongsui"))), "p_kids_tongsui 有共鸣发得出来");
  // 离了的那条（fork_heart.yaml）：要先在「一句吃了」里不说话、再在「两个碗」里去办手续，离婚本来就该少见。
  // 读 rx_fh_split 的老年那件（早市上的老来伴）1500 条里 0 到几回，跟着随机数跳。钉住标记发得出，不靠抽样
  // 同一条链上的另外两个标记也一样少：分着过的（rx_fh_apart）、离了以后又往下走的（rx_fh_split_on）。
  // 12-08 加了 14 件「用得上」（content/events/skills.yaml），中年、老年的池子又宽了一点，fh_apart_sunday / fh_split_drawer 跟着落到 0
  const FH_RARE = ["rx_fh_split", "rx_fh_split_on", "rx_fh_apart"];
  const fhMade = (f) => C.events.some((e) => e.id.startsWith("fh_") && e.options.some((o) => (o.effects?.flags ?? []).includes(f)));
  for (const f of FH_RARE) assert.ok(fhMade(f), `${f} 有选项发得出来`);
  const splitRare = (flags) => (flags ?? []).some((f) => FH_RARE.includes(f));
  // 12-20 长大以后回去（events/outside.yaml 的 out_sea_back / out_village_back）：海边、乡下是出门才到得了的图，
  // 上头青年、中年的事只有被那两件送过去才碰得上，两个人的事还得一个叫、一个跟。回乡下又要有人小时候去过，1500 条里个位数。
  // 不靠抽样：钉住送得过去（下面），到了排得上、碰得着由 outside.test 第 8c 节兜着
  const tripScene = (where) => !!where && !!C.map.scenes.find((x) => x.id === C.map.zones.find((z) => z.id === where).scene).trip;
  const tripBack = (id) => tripScene(byId.get(id).where) && byId.get(id).stage !== "childhood";
  for (const [id, to] of [["out_sea_back", "seaside"], ["out_village_back", "village"]]) {
    assert.ok(byId.get(id).options.some((o) => o.effects?.goto === to), `${id} 送得到 ${to}`);
  }
  // 离了、分开住以后从别处听说那位爱人（mate.yaml 的 mt8_*_gone）：三位里碰上哪一位再乘上离婚，同样不靠抽样，钉住那位认得出来
  const mateGone = (id) => /^mt8_\w+_gone$/.test(id) && C.events.some((e) => e.arc === "mate.1" && e.options.every((o) => byId.get(id).requires.flags.every((f) => o.effects.flags.includes(f))));
  // 饭店翻修前最后一天（pl_ht_last）：年轻时在那道弹簧门跟前碰上过的，一百世里三四个，老了两个人的事又少，
  // 主线上 1000 世、这边 2500 世里 0 到 1 回（分量加了也是）。钉住那个标记有人带着走完过一世，不靠抽样
  // 街坊的事里要处成说得上话的（folk.lv）：得自己挑着常走动，这里没人挑。folk.test 钉着，挑了就碰得上
  const folkDeep = (id) => (byId.get(id).folk?.lv ?? 0) > 0;
  const doorRare = (id) => id === "pl_ht_last" && byId.get(id).requires.flags.every((f) => (flagsSeen.get(f) ?? 0) > 0);
  // fixed 的（events/last.yaml）不进池子，什么时候来由 last.ts 定，drama.test 钉着
  let never = [...hit].filter(([id, n]) => n === 0 && !byId.get(id).fixed && !focusedEvents.has(id) && !waits(id) && !tripBack(id) && !kidsRare(byId.get(id).requires?.flags) && !splitRare(byId.get(id).requires?.flags) && !mateGone(id) && !doorRare(id) && !folkDeep(id) && !practised.events.has(id)).map(([id]) => id);
  // 补抽：1500 条里落空的事件，接着往下过（种子接着往后排，三世一串的规矩照旧），只看它们出没出现，别的数不动。
  // 内容一加池子就宽一点，本来 1500 条里只有两三回的事跟着随机数落到 0：各自的 PR 都绿，合到一起就红
  // （12-20 一天里三回：#119 合进来 kd_dark、t_gate_dropout 落空，加四张图的事件 kd_queue、cr_away_note 落空）。
  // 补到 MORE 条还出不来的，下面奔着它走。
  const MORE = 1500;
  const late = [];
  for (let seed = LIVES + 1; never.length > 0 && seed <= LIVES + MORE; seed++) {
    const ids = new Set(oneLife(seed).seen.map((k) => k.split(":")[1]));
    for (const id of never.filter((x) => ids.has(x))) late.push(`${id}（第 ${seed} 条）`);
    never = never.filter((x) => !ids.has(x));
  }
  if (late.length) console.log(`  补抽：${late.join("、")}`);
  // 再出不来的，奔着它走：它要的标记哪一件、哪一项给，就在那儿选那一项（那一件自己要的标记也一样往回找），选的都是真选项。
  // 几千世里一两回的事有几十件，光抽总有几件轮空，跟着谁改了一句内容就变红；走得到就是走得到，走不到的才是真坏了
  const gives = new Map();
  for (const e of C.events) for (const o of e.options) for (const f of o.effects.flags) gives.set(f, [...(gives.get(f) ?? []), [e, o.id]]);
  for (const e of C.events) for (const [o, r] of Object.entries(e.resonance ?? {})) for (const f of r.flags ?? []) gives.set(f, [...(gives.get(f) ?? []), [e, o]]); // 两个人选到一块儿才给的（楼顶拉钩）
  for (const x of C.checks) for (const f of x.fail?.flags ?? []) if (byId.has(x.event)) gives.set(f, [...(gives.get(f) ?? []), [byId.get(x.event), x.option]]); // 没检定过才给的（试训没留下）
  const TRAINED = /^(pu|pl|pm|sp)_/; // 爱好主循环和各条线的口子打的标记（docs/PURSUITS.md 第 4 节），没有哪个选项给
  const toward = (id, rq = byId.get(id).requires) => {
    const want = new Set([...(rq.flags ?? []), ...(rq.either?.flags ?? [])]), picks = {}, not = new Set(rq.notFlags ?? []);
    for (const f of want) for (const [e, o] of gives.get(f) ?? []) { (picks[e.id] ??= new Set()).add(o); for (const g of e.requires.flags ?? []) want.add(g); }
    const base = want.has("has_kid") || want.has("wed") ? kidChoice : focusedChoice;
    const go = (s, role, ev) => {
      const o = ev.options.find((x) => picks[ev.id]?.has(x.id)) ?? null;
      if (o) return o.id;
      const near = rq.maxDistance === undefined ? null : ev.options.filter((x) => !((x.effects.bond?.distance ?? 0) > 0)); // 要住得近的，不挑搬远的
      const back0 = base(s, role, ev), back = near?.length && !near.some((x) => x.id === back0) ? near[0].id : back0;
      return ev.options.find((x) => x.id === back).effects.flags.some((f) => not.has(f)) ? (ev.options.find((x) => !x.effects.flags.some((f) => not.has(f))) ?? { id: back }).id : back;
    };
    go.trained = [...want].filter((f) => TRAINED.test(f) && !gives.has(f));
    return go;
  };
  const aimed = [];
  for (const id of never) for (let seed = 1; seed <= TRIES; seed++) {
    // 不住一处才有的事，回回都让两个人各住各的；形影不离和各住各的要能凑到一块儿（原来都看 seed 的单双，凑不到，「两根拐棍」一千五百回也走不到）
    const born = (byId.get(id).requires.flags ?? []).includes("p_apart") || seed % 2 === 1;
    if (!saw(story(seed, toward(id), seed % 4, NEAR[Math.floor(seed / 2) % NEAR.length], legacy, 0, born), id)) continue;
    aimed.push(`${id}（第 ${seed} 条）`);
    break;
  }
  never = never.filter((id) => !aimed.some((x) => x.startsWith(id + "（")));
  if (aimed.length) console.log(`  奔着走到的：${aimed.join("、")}`);
  assert.deepEqual(never, [], `${never.length} 个事件在 ${LIVES + MORE} 条人生和定向回放里一次也没出现：${never.join(", ")}`);
  // 「又是对门」（藏着的，要上一世拉过钩 leg_p_promise）千里挑一，改之前 1500 世里 2 回，碰没碰上看随机数顺序：
  // 三扇门那次加的事挪了随机数，它落到 0 回。只放过这一个，而且它要的每个标记都得有人带着走完过一世
  const legRare = (id) => {
    if (id !== "e_again") return false;
    const e = C.endings.pair.find((x) => x.id === id), fl = e.requires.flags ?? [];
    return C.atlas.hidden.includes(id) && fl.every((f) => (flagsSeen.get(f) ?? 0) > 0);
  };
  // 「同岁」（e_same_year）要成了一家、小时候在楼顶拉过钩、亲近 65 以上、默契事五成合拍：1500 条里 0 到 1 回（main 上 1 回），
  // 别处改一件事的条件挪了随机数就落到 0。这里不靠抽样：它要的每个标记都得有人带着走完过一世，凑齐了的那一世排在最前头的就是它
  const sameYear = (id) => {
    if (id !== "e_same_year") return false;
    const e = C.endings.pair[0], fl = e.requires.flags ?? [];
    const both = { persons: { qing: { flags: fl }, mei: { flags: fl } }, bond: { close: 80, sync: 50, distance: 0 }, memories: [] };
    return e.id === id && fl.every((f) => (flagsSeen.get(f) ?? 0) > 0) && G("lifePairEndingOk")(both, e, { rate: 60, together: 0 });
  };
  // 楼顶影戏班只能在地图上点到。puppet.test.mjs 通过真实行动走到 e_puppet 和三张个人小结。
  let deadPair = [...pairEnd].filter(([id, n]) => n === 0 && !practised.ends.has(id) && !focusedPairs.has(id) && !legRare(id) && !sameYear(id) && id !== "e_puppet" && (APART || id !== "e_garlic") && !held(C.endings.pair.find((e) => e.id === id).requires.flags)).map(([id]) => id);
  // 和上面的事件一样补抽：「坐一晚上」「桥两头」这样的结局一千世里两三回，1500 条里本来就会偶尔落到 0
  const latePair = [];
  for (let seed = LIVES + 1; deadPair.length > 0 && seed <= LIVES + MORE; seed++) {
    const got = oneLife(seed).s.ending.pair;
    if (deadPair.includes(got)) latePair.push(`${got}（第 ${seed} 条）`);
    deadPair = deadPair.filter((id) => id !== got);
  }
  if (latePair.length) console.log(`  补抽结局：${latePair.join("、")}`);
  assert.deepEqual(deadPair, [], `走不到的结局：${deadPair.join(", ")}`);
  // 高寿的小结（长寿、冬泳的老人）靠的是一辈子吃好睡好心情好，这里不模拟过日子，放在 growth.test.mjs 里测
  const needsLongLife = new Set(C.endings.lives.filter((e) => (e.requires.minDiedAge ?? 0) >= 85).map((e) => e.id));
  // 「两家的孩子」（l_kids_tongsui）要这一世两家都有孩子、孩子的事又同路（p_kids_tongsui），1500 条里个位数，跟着随机数顺序在 0 和几回之间跳。
  // 走不走得到由 legacy.test「一生小结：两家的孩子」按标记直接钉着，这里不靠抽样
  const sampledRare = new Set(C.endings.lives.filter((e) => (e.requires.flags ?? []).includes("p_kids_tongsui")).map((e) => e.id));
  // 「接下家里的营生」那几张（l_heir_*）都要生在某一户、那一户的事一路过完、最后选接下来。二十六户人家分五等，
  // 一户轮到的回数少，1500 条里 0 到几回，跟着随机数跳。不靠抽样，按链条钉着：带着这一户的标记，
  // 接下家的那件事要的标记一件一件发得出来，而且真有这一户的人，过完了一生小结就是它
  {
    const heirs = C.endings.lives.filter((e) => (e.requires.flags ?? []).includes("took_over") && e.requires.flags.some((f) => f.startsWith("fam_")));
    assert.ok(heirs.length >= 5, "接下家里营生的小结还在");
    for (const e of heirs) {
      const fam = e.requires.flags.filter((f) => f.startsWith("fam_"));
      const house = C.families.find((x) => fam.every((f) => x.traits.includes(f)));
      assert.ok(house, `${e.id}：有人家带着 ${fam.join("、")}`);
      // 只走这一户自己的事（要的标记里有本家的），从本家的标记出发，一轮一轮往外发
      const own = new Set(house.traits);
      const chain = C.events.filter((x) => (x.requires.flags ?? []).some((f) => fam.includes(f)));
      for (let grew = true; grew;) {
        grew = false;
        for (const x of chain.filter((v) => v.requires.flags.every((f) => own.has(f))))
          for (const f of x.options.flatMap((o) => o.effects?.flags ?? [])) if (!own.has(f)) { own.add(f); grew = true; }
      }
      assert.ok(own.has("took_over"), `${e.id}：${house.name}的事一路过下来接得下家`);
      const p = { flags: [...house.traits, "took_over"], stats: { body: 5, mind: 5, charm: 5, luck: 5 }, diedAtAge: 75 };
      assert.equal(C.endings.lives.find((x) => G("lifeLifeEndingOk")(p, x)).id, e.id, `${house.name}接下家的人，一生小结是「${e.title}」`);
      sampledRare.add(e.id);
    }
  }
  // 「两副碗筷」（l_fh_split_kid）：和别人成了家 → 中年「一句吃了」没说话 → 「两个碗」去办了手续 → 有孩子。离婚这条本来就该少见，
  // 1500 条里 0 到几回，跟着随机数跳。按链条钉着：每一步要的标记上一步发得出，带着这几样标记的人一生小结就是它
  {
    const [quiet, bowl] = ["fh_split_quiet", "fh_split_bowl"].map((id) => C.events.find((e) => e.id === id));
    assert.ok(quiet && bowl, "离了那条的两件事都在");
    const sets = (e, f) => e.options.some((o) => (o.effects?.flags ?? []).includes(f));
    assert.ok((bowl.requires.flags ?? []).filter((f) => f !== "married_other").every((f) => sets(quiet, f)), "两个碗要的标记「一句吃了」发得出");
    assert.ok(sets(bowl, "rx_fh_split"), "两个碗能去办手续");
    const p = { flags: ["married_other", "rx_fh_cold", "rx_fh_split", "rx_fh_split_on", "has_kid"], stats: { body: 5, mind: 5, charm: 5, luck: 5 }, diedAtAge: 75 };
    assert.equal(C.endings.lives.find((e) => G("lifeLifeEndingOk")(p, e)).id, "l_fh_split_kid", "离了、孩子跟着自己的人，一生小结是「两副碗筷」");
    sampledRare.add("l_fh_split_kid");
  }
  // 「礼拜天的饭」（l_fh_apart）：同一条链上分开住的那一支，「两个碗」里搬出去住（rx_fh_apart）→「礼拜天的饭」（rx_fh_apart_sun）。
  // 12-08 加了 14 件「用得上」，中年的池子宽了一点，这一支 1500 条里落到 0。照上面的办法按链条钉着
  {
    const [bowl, sunday] = ["fh_split_bowl", "fh_apart_sunday"].map((id) => C.events.find((e) => e.id === id));
    assert.ok(bowl && sunday, "分开住那一支的两件事都在");
    const sets = (e, f) => e.options.some((o) => (o.effects?.flags ?? []).includes(f));
    assert.ok(sets(bowl, "rx_fh_apart") && (sunday.requires.flags ?? []).includes("rx_fh_apart"), "两个碗能搬出去住，礼拜天的饭读它");
    assert.ok(sunday.options.every((o) => (o.effects?.flags ?? []).includes("rx_fh_apart_sun")), "礼拜天的饭怎么选都落脚");
    const p = { flags: ["married_other", "rx_fh_cold", "rx_fh_apart", "rx_fh_apart_sun"], stats: { body: 5, mind: 5, charm: 5, luck: 5 }, diedAtAge: 75 };
    assert.equal(C.endings.lives.find((e) => G("lifeLifeEndingOk")(p, e)).id, "l_fh_apart", "分开住、礼拜天回去吃饭的人，一生小结是「礼拜天的饭」");
    sampledRare.add("l_fh_apart");
  }
  // 「借来的泳裤」（l_took_sea）、「看过一上午摊」（l_took_market）：小时候叫对门家带去过一回，一辈子只有千分之几的人（content/endings.yaml 里也写着）。
  // 12-24 多了双人戏和重场戏，随机数往后一挪，前一张落到 0。照上面的办法按链条钉着：标记有人发得出，被带去的那一个一生小结就是它
  for (const [id, flag] of [["l_took_sea", "p_took_sea"], ["l_took_market", "p_took_market"]]) {
    assert.ok(C.events.some((e) => (e.catches ?? []).some((x) => (x.flags ?? []).includes(flag))), `${flag} 有一件「搭上了」发得出（content/duet.yaml）`);
    const p = { flags: [flag], stats: { body: 5, mind: 5, charm: 5, luck: 5 }, diedAtAge: 75 };
    assert.equal(C.endings.lives.find((e) => G("lifeLifeEndingOk")(p, e)).id, id, `带着 ${flag} 的人，一生小结是它`);
    sampledRare.add(id);
  }
  // 「姥姥家的晒场」（l_threshing）、「天不亮的早市」（l_dawn_market）：小时候坐车去过一回的兜底小结，后头别的什么都没轮上才归它。
  // 去过的人一百个里不到两个，成了家、本事、想要的那样东西又都排在前头：960 世里 41 个人去过，归它的只有 1 个。
  // 双人戏、富贵、写信、爱人四条合到一起，1500 条里落到 0。不靠抽样：标记真有人带着走完过一世，只带着它的人一生小结就是它
  for (const [id, flag] of [["l_threshing", "saw_village"], ["l_dawn_market", "saw_market"]]) {
    assert.ok((flagsSeen.get(flag) ?? 0) > 0, `${flag} 有人带着走完过一世`);
    const p = { flags: [flag], stats: { body: 5, mind: 5, charm: 5, luck: 5 }, diedAtAge: 75 };
    assert.equal(C.endings.lives.find((e) => G("lifeLifeEndingOk")(p, e)).id, id, `只带着 ${flag} 的人，一生小结是它`);
    sampledRare.add(id);
  }
  // 「好运气」（l_koi）：运气 9 以上的兜底小结，成家、本事、剧情里的线全排在前头。剧情第二、三批和四处新地方合到一起，1500 条里落到 0。
  // 照上面的办法：真有人把运气带到最后，别的什么都没轮上的人一生小结就是它
  {
    assert.ok(luckyLives > 0, "有人走的时候运气还在 9 以上");
    const p = { flags: [], stats: { body: 5, mind: 5, charm: 5, luck: 9 }, diedAtAge: 75 };
    assert.equal(C.endings.lives.find((e) => G("lifeLifeEndingOk")(p, e)).id, "l_koi", "只剩好运气的人，一生小结是「好运气」");
    sampledRare.add("l_koi");
    console.log(`  好运气：${luckyLives} 个人把运气带到最后`);
  }
  // 「又走了一步」（l_fh_split_again）：离了那一支的半路「fh_split_after」里再成家。12-09 又加了五件「用得上」，这一支也落到 0，照样按链条钉着
  {
    const after = C.events.find((e) => e.id === "fh_split_after");
    assert.ok(after && (after.requires.flags ?? []).includes("rx_fh_split"), "离了以后的半路读 rx_fh_split");
    assert.ok(after.options.some((o) => (o.effects?.flags ?? []).includes("rx_fh_split_again")), "半路上能再成家");
    const p = { flags: ["married_other", "rx_fh_cold", "rx_fh_split", "rx_fh_split_again", "rx_fh_split_on"], stats: { body: 5, mind: 5, charm: 5, luck: 5 }, diedAtAge: 75 };
    assert.equal(C.endings.lives.find((e) => G("lifeLifeEndingOk")(p, e)).id, "l_fh_split_again", "离过一回又成家的人，一生小结是「又走了一步」");
    sampledRare.add("l_fh_split_again");
  }
  // 生在哪一处的兜底小结（l_bd_yard / tongzi / compound / villa）：什么都没轮上的人才归它。各处「想要的那样东西」（content/events/wants.yaml）
  // 走到头有自己的小结（l_wt_*），剩给兜底的就少了：生在小洋楼的两千六百多人里 6 个，1500 条里会是 0。
  // 按标记钉着：只带着出身、线没走完的人是兜底那张；走完了的是 l_wt_ 那张
  for (const place of ["yard", "tongzi", "compound", "villa"]) {
    const of = (flags) => C.endings.lives.find((e) => G("lifeLifeEndingOk")({ flags, stats: { body: 5, mind: 5, charm: 5, luck: 5 }, diedAtAge: 75 }, e)).id;
    const done = C.endings.lives.find((e) => e.id === `l_wt_${place}`).requires.flags;
    assert.equal(of([`born_${place}`]), `l_bd_${place}`, "只带着出身的人，一生小结看生在哪一处");
    assert.equal(of([`born_${place}`, ...done]), `l_wt_${place}`, "想要的那条线走完了的人，一生小结是那条线的");
    sampledRare.add(`l_bd_${place}`);
  }
  const theatre = new Set(["l_puppet_paid", "l_puppet_teacher", "l_puppet_late"]);
  // 练出来的小结（l_sp_* 这些）：要的标记得练到那个级、赢过那一场，抽样的人不练。先把练出来的给上，剩下的一步一步真走，走到那张小结为止
  // 要跟一个对手真打过、隔几十年又碰上才有的（requires.who），光给标记走不到，由 sport_back.test 真练一辈子钉着
  const byWho = (f) => { const from = practised.from.get(f) ?? []; return from.length > 0 && from.every(({ e }) => e.requires.who); };
  const drilled = C.endings.lives.filter((e) => (e.requires.flags ?? []).some((f) => TRAINED.test(f) || f.startsWith("rx_sp_")) && !(e.requires.flags ?? []).some(byWho));
  const landed = [];
  for (const e of drilled) for (let seed = 1; seed <= TRIES; seed++) {
    const run = story(seed, toward(e.id, e.requires), seed % 4, NEAR[seed % NEAR.length], legacy, 0, seed % 2 === 1);
    if (!["qing", "mei"].some((r) => run.s.ending.lives[r] === e.id)) continue;
    landed.push(`${e.id}（第 ${seed} 条）`);
    sampledRare.add(e.id);
    break;
  }
  if (drilled.length) console.log(`  练出来的小结：${landed.join("、")}`);
  const deadLife = [...lifeEnd].filter(([id, n]) => n === 0 && !practised.ends.has(id) && !theatre.has(id) && !needsLongLife.has(id) && !sampledRare.has(id) && !held(C.endings.lives.find((e) => e.id === id).requires.flags)).map(([id]) => id);
  assert.deepEqual(deadLife, [], `走不到的一生小结：${deadLife.join(", ")}`);
  // 结局不能一边倒：最常见的结局不超过一半
  const top = Math.max(...pairEnd.values());
  assert.ok(top / LIVES < 0.5, `结局太集中：${[...pairEnd].sort((a, b) => b[1] - a[1])[0].join(" ")}`);
  const pct = (n, d) => ((n / d) * 100).toFixed(1) + "%";
  // 用户要的是「至少数百种可能的结局」：1500 世里实际走出来的组合数
  assert.ok(combos.size >= 300, `1500 世只走出 ${combos.size} 种结局组合`);
  console.log(`  ${LIVES} 世走出 ${combos.size} 种不同的结局（${C.endings.pair.length} 种两人结局 × 各自 ${C.endings.lives.length} 种一生小结）`);
  console.log(`✓ ${LIVES} 条人生（一半乱选、一半性格一致）：平均 ${(turns / LIVES).toFixed(1)} 天 / 遇到 ${(evs / LIVES).toFixed(1)} 个事件 / ${(mems / LIVES).toFixed(1)} 段共同回忆 / 另有 ${focused.length} 条定向回放`);
  console.log("  结局分布：" + [...pairEnd].sort((a, b) => b[1] - a[1]).map(([id, n]) => `${C.endings.pair.find((e) => e.id === id).title} ${pct(n, LIVES)}`).join("  "));
  console.log("  一生分布：" + [...lifeEnd].sort((a, b) => b[1] - a[1]).map(([id, n]) => `${C.endings.lives.find((e) => e.id === id).title} ${pct(n, LIVES * 2)}`).join("  "));
  const rare = [...hit].sort((a, b) => a[1] - b[1]).slice(0, 8).map(([id, n]) => `${id}×${n}`);
  console.log("  最难遇到的事件：" + rare.join("  "));
  // 每一种行当都有人干上了
  // 升了级的路（content/tracks.yaml 的 <行当>_r1 / _r2，docs/CAREER.md）和原来那条算一个行当：干上了这一行、升没升到哪一级都算
  const career = (id) => id.replace(/_r[12]$/, "");
  const careerSeen = new Set([...trackSeen].map(career));
  // 后厨、报馆这几行要先有本事才收（docs/WORK.md），抽样的人碰不上几回：去报到、走上哪条路、升两级换哪条，由 work.test 一行一行钉着
  const ways = C.events.find((e) => e.id === "m_job").options, given = (hide) => ways.filter((o) => !!o.hide === hide).flatMap((o) => o.effects.flags ?? []);
  const hired = new Set(given(true).filter((f) => !given(false).includes(f)));
  for (const t of C.tracks.filter((x) => x.duty && !practised.tracks.has(x.id) && !hired.has(career(x.id)) && (x.requires.minAge ?? 0) <= 40 && (x.requires.maxAge ?? 99) >= 40)) assert.ok(careerSeen.has(career(t.id)), `没有人走上「${t.label}」这条路`);
  for (const f of ["p_wall_names", "p_capsule", "p_pigeon", "p_promise", "p_seaside", "p_lovers", "p_married", "p_partners", "p_reunited", "took_over"]) {
    assert.ok((flagsSeen.get(f) ?? 0) > 0, `故事线索 ${f} 从来没被打上`);
  }
  // 隔世：每一种痕迹都有人带着出生过；藏着的天赋出过事以后抽得到；街坊记住的事每条都有人被记住过
  // 孩子考大学想到一起的（leg_p_kid_uni）1500 世里一两回，挪一下就是 0。定向回放里那一对（parents → notice）上一世真考上了、
  // 这一世带着它出生：回放里有人带着的也算
  const carried = (f) => focused.some(({ s }) => ["qing", "mei"].some((r) => s.persons[r].flags.includes(f)));
  for (const f of ["leg_any", "leg_house", ...C.legacy.traces.map((t) => "leg_" + t)].filter((f) => !held([f]))) assert.ok((flagsSeen.get(f) ?? 0) > 0 || carried(f), `痕迹 ${f} 从来没人带着出生`);
  for (const t of C.talents.filter((t) => t.unlock)) assert.ok((talentSeen.get(t.id) ?? 0) > 0, `藏着的天赋 ${t.name} 出过事以后也没人抽到`);
  // 活过九十要一辈子吃好睡好，这里不模拟过日子（同上面高寿的小结）
  const slow = new Set(C.remembered.filter((a) => (a.requires.minDiedAge ?? 0) >= 85).map((a) => a.id));
  let deadNote = [...noted].filter(([id, n]) => n === 0 && !slow.has(id) && !held(C.remembered.find((a) => a.id === id).requires.flags) && !kidsRare(C.remembered.find((a) => a.id === id).requires.flags)).map(([id]) => id);
  // 和上面的事件一样补抽：「两块招牌」要两个人都接下家里的营生，1500 世里就一两回，多几件行动随机数一挪就落到 0
  const lateNote = [];
  for (let seed = LIVES + 1; deadNote.length > 0 && seed <= LIVES + MORE; seed++) {
    const got = oneLife(seed).s.noted;
    for (const id of deadNote.filter((x) => got.includes(x))) lateNote.push(`${id}（第 ${seed} 条）`);
    deadNote = deadNote.filter((x) => !got.includes(x));
  }
  if (lateNote.length) console.log(`  补抽：${lateNote.join("、")}`);
  assert.deepEqual(deadNote, [], `街坊从来没记住过的事：${deadNote.join(", ")}`);
  console.log("  街坊记住的事（每 100 世）：" + [...noted].sort((a, b) => b[1] - a[1]).map(([id, n]) => `${C.remembered.find((a) => a.id === id).title} ${((n / LIVES) * 100).toFixed(1)}`).join("  "));
}

// ---------- 4. 结局按顺序匹配 ----------
{
  const s = lifeCreate(11, C);
  lifeConfirm(s, C, "qing", { qing: "青", mei: "梅" });
  lifeConfirm(s, C, "mei", { qing: "青", mei: "梅" });
  for (const r of ["qing", "mei"]) { s.persons[r].alive = false; s.persons[r].diedAtAge = 80; }
  // 什么都没发生的一生 → 落到兜底之前、条件最宽的那条，至少不报错
  const e0 = lifeEnding(s, C);
  assert.ok(C.endings.pair.some((e) => e.id === e0.pair));
  // 结婚 + 很亲 → 第一条要求 p_married 的结局
  s.persons.qing.flags.push("p_married", "p_lovers");
  s.persons.mei.flags.push("p_married", "p_lovers");
  s.bond.close = 90; s.bond.sync = 60;
  const married = lifeEnding(s, C);
  const marriedEnd = C.endings.pair.find((e) => e.id === married.pair);
  assert.ok((marriedEnd.requires.flags ?? []).includes("p_married"), "结婚又很亲应该走到婚姻结局");
  // 再守住小时候的约定、又足够默契 → 排在最前面的「同岁」
  s.persons.qing.flags.push("p_promise");
  for (let i = 0; i < 10; i++) s.log.push({ kind: "mirror", resonance: true, events: { qing: null, mei: null } });
  const best = lifeEnding(s, C);
  assert.equal(best.pair, C.endings.pair[0].id, "条件全满足时取排在最前的结局");
  const firstMarried = marriedEnd;
  // 兜底：最后一条没有条件
  assert.equal(Object.keys(C.endings.pair.at(-1).requires).length, 0);
  assert.equal(Object.keys(C.endings.lives.at(-1).requires).length, 0);
  console.log(`✓ 结局：按顺序匹配 / 结婚又亲近 →「${firstMarried.title}」/ 再加上拉过的钩和默契 →「${C.endings.pair[0].title}」/ 两张表都有兜底`);
}
