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

const code = readFileSync(new URL("../build/index.js", import.meta.url), "utf8");
const ctx = vm.createContext({ console, JSON, Math });
vm.runInContext(code, ctx);
const G = (name) => vm.runInContext(name, ctx);
const REAL = G("CONTENT"); const J=(x)=>JSON.parse(JSON.stringify(x));
function fake() {
  const c = J(REAL);
  const base = c.map.scenes.find((s) => s.id === "building");
  let top = Math.max(...c.map.scenes.map((s) => s.index));
  for (const t of c.birth.tiers) {
    if (c.map.scenes.some((s) => s.id === t.home)) continue;
    top += 1;
    const dy = top * c.map.stride - base.top;
    c.map.scenes.push({ ...J(base), id: t.home, name: t.place, index: top, top: base.top + dy, floors: base.floors.map((y) => y + dy), home: true });
    for (const z of REAL.map.zones.filter((x) => x.scene === "building")) c.map.zones.push({ ...J(z), id: `${t.home}_${z.id}`, scene: t.home, rect: [z.rect[0], z.rect[1] + dy, z.rect[2], z.rect[3]] });
    for (const sp of REAL.map.spots.filter((x) => x.scene === "building")) c.map.spots.push({ ...J(sp), id: `${t.home}_${sp.id}`, zone: `${t.home}_${sp.zone}`, scene: t.home, at: [sp.at[0], sp.at[1] + dy] });
    const down = REAL.map.exits.find((e) => e.scene === "building" && e.to === "street");
    c.map.exits.push({ ...J(down), id: `${t.home}.to_street`, scene: t.home, at: [down.at[0], down.at[1] + dy] });
    const up = REAL.map.exits.find((e) => e.scene === "street" && e.to === "building");
    c.map.exits.push({ ...J(up), id: `street.to_${t.home}`, to: t.home, arrive: [up.arrive[0], up.arrive[1] + dy] });
  }
  return c;
}

const C = fake();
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
function story(seed, choose, rerolls = 0, near = 0.5, legacy = undefined, skip = 0) {
  const s = lifeCreate(seed, C, legacy, G("eraPickCohort")(C, seed), true); // 五个出生年代都抽（只在某个年代才有的事也要出得来）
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

const N=+(process.argv[2]||600); const NEAR=[0.95,0.7,0.4,0.1];
const hit={},tier={},beat={},gapn={}; let legacy,evs=0;
for(let i=1;i<=N;i++){ if(i%3===1) legacy=undefined;
 const {s,seen}=story(i*2654435761, i%2?randomChoice:steadyChoice, 0, NEAR[Math.floor(i/4)%4], legacy, i%5===3?0.6:0);
 legacy=J(s.legacy); evs+=seen.length;
 const ap=s.persons.qing.flags.includes("p_apart"); const g=s.persons.qing.flags.find(f=>/^gap_/.test(f)); gapn[g]=(gapn[g]||0)+1;
 for(const k of seen){const [w,id]=k.split(":"); (hit[id]=hit[id]||{door:0,apart:0})[ap?"apart":"door"]++;
  const e=byId.get(id); if(e&&e.chapter){const b=e.chapter+"."+e.beat; const o=(beat[b]=beat[b]||{door:{},apart:{}})[ap?"apart":"door"]; o[id]=(o[id]||0)+1;}}
}
console.log(gapn, "每世", (evs/N).toFixed(1));
for(const b of Object.keys(beat).sort()) console.log(b, "对门", JSON.stringify(beat[b].door), "不住一处", JSON.stringify(beat[b].apart));
const news=C.events.filter(e=>/^(mt_|bd_)/.test(e.id)); 
console.log(news.map(e=>e.id+":"+((hit[e.id]||{}).apart||0)+((hit[e.id]||{}).door?"/"+hit[e.id].door:"")).join("  "));
console.log("不住一处没出来的旧事:", C.events.filter(e=>!(hit[e.id]||{}).apart && (hit[e.id]||{}).door).map(e=>e.id).join(" "));
