// 剧情测试：不走地图，只模拟「命运」——每个日子把命运准备好的事件直接结算（两个人都到场），
// 用随机选择探索所有分支，检查：
//   0) 各自的事按人算：两个人都会高考、都会面对要不要去外地
//   1) 每个事件都有机会被遇到（没有因为条件写错而永远触发不了的剧情）
//   2) 跨阶段的故事线索真的能连起来（标记被打上、被后面的事件读到）
//   3) 新的条件：亲近 / 默契 / 距离 / 对方离开以后、共鸣与错位的共同标记
//   4) 多结局：每种结局和一生小结的条件都有人能走到；结局按顺序匹配
//   5) 隔世的事：人生三世一串地连着过（带着上一世的传承投胎），上一世留下的痕迹这一世真的撞得见
import { readFileSync } from "node:fs";
import vm from "node:vm";
import assert from "node:assert/strict";
import { allHomes } from "./homes.mjs";

const code = readFileSync(new URL("../build/index.js", import.meta.url), "utf8");
const ctx = vm.createContext({ console, JSON, Math });
vm.runInContext(code, ctx);
const G = (name) => vm.runInContext(name, ctx);
const C = allHomes(G("CONTENT"));
const lifeCreate = G("lifeCreate"), lifeConfirm = G("lifeConfirm"), lifeReroll = G("lifeReroll");
const lifeResolveEvent = G("lifeResolveEvent"), lifeEndDay = G("lifeEndDay"), lifeRand = G("lifeRand");
const lifeApplyBond = G("lifeApplyBond"), lifeApplySelf = G("lifeApplySelf"), growthCtx = G("growthCtx");
const DAILY = C.map.actions.filter((a) => Object.keys(a.stats).length > 0);
const lifeEligible = G("lifeEligible"), lifeTimeAt = G("lifeTimeAt"), lifeEnding = G("lifeEnding");
const lifeMilestoneFor = G("lifeMilestoneFor"), lifeSeenIds = G("lifeSeenIds"), lifeOptionLock = G("lifeOptionLock"), lifeTrack = G("lifeTrack");

const CHAIN_PICK = ["h_photo_two", "h_nested_box", "h_noted_books", "h_photo", "h_tin_box", "h_books"];
const byId = new Map(C.events.concat(C.story.events).map((e) => [e.id, e]));

/**
 * 模拟一生。choose(s, role, ev) 返回选项 id。
 * near：这一天两个人碰上、一起做点什么的概率。这里不走地图，就用一次同框的亲近来代替
 *（亲近是走动出来的：一天既没同框也没共鸣就会淡，见 growth.ts）。
 * legacy：上一世留下的传承（不传就是头一世）。
 */
// 不按着主线走的人（用户 12-01：自由度高，主线可以错过）：一部分人生里，排上的主线有 skip 成不去。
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
    const skipToday = (id) => skip > 0 && C.story.events.some((e) => e.id === id && !C.story.chapters[e.chapter - 1].must) && skipHash(seed, id) < skip;
    for (let k = 0; k < 2 && fate.mirror && alive.length === 2 && !w.done.includes(fate.mirror) && !skipToday(fate.mirror); k++) {
      const ev = byId.get(fate.mirror);
      const choices = { qing: choose(s, "qing", ev), mei: choose(s, "mei", ev) };
      settle({ eventId: ev.id, kind: "mirror", roles: ["qing", "mei"], choices, shadow: [] });
      seen.push("pair:" + ev.id);
    }
    for (const r of alive) {
      if (!fate[r] || skipToday(fate[r])) continue;
      const ev = byId.get(fate[r]);
      settle({ eventId: ev.id, kind: "solo", roles: [r], choices: { [r]: choose(s, r, ev) }, shadow: [] });
      seen.push(r + ":" + ev.id);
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
// 主线的选项有家底门槛（requires / cost），乱选也只在自己选得了的里面挑
const randomChoice = (s, role, ev) => {
  const open = ev.chapter === undefined ? ev.options : ev.options.filter((o) => !G("lifeOptionLock")(ev, o, s.persons[role], 0));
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
    // 关口里只有一条路的（上小学、退休）不用选，也就不用标性格；要两个人同时动手的事（tandem）不是选出来的，on / off 是引擎折的
    for (const o of ev.options) assert.ok(o.tags.length > 0 || (ev.kind === "milestone" && ev.options.length === 1) || ev.tandem, `${ev.id}.${o.id} 没有性格标签，影子不会学`);
    if (ev.kind === "mirror") assert.ok(Object.keys(ev.resonance).length >= 1, `${ev.id} 没有任何共鸣`);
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
const TRIES=1500; const seek = (what, from, run, ok) => { for (let seed = from; seed < from + TRIES; seed++) { const r = run(seed); if (ok(r)) { console.log(what, "seed", seed); return r; } } console.log("none", what); };
const shopChoice = (s, role, ev) => {
  const keep = ev.options.find((o) => o.effects.flags?.includes("took_over"));
  return keep ? keep.id : focusedChoice(s, role, ev);
};
const signs = seek("r_two_signs", 1, (seed) => story(seed, shopChoice, 0, 0.95), (r) => r.s.noted.includes("r_two_signs"));
