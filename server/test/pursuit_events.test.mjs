// 停下来练爱好的人才碰得上的事、才走得到的结局：走得到（pursuit_only.mjs 说明为什么不靠抽样）。钉住：
// 每件事要的标记都有地方来，而且来得及（打标记的那件不比它晚）/ 够了条件的那个岁数真排得上 / 每个选项结得了账 / 结局按标记走得到。
import assert from "node:assert/strict";
import { G, C, NAMES } from "./harness.mjs";
import { pursuitOnly } from "./pursuit_only.mjs";

const only = pursuitOnly(C), byId = new Map([...C.events, ...C.events.filter((e) => e.cue)].map((e) => [e.id, e]));
const turns = Array.from({ length: 400 }, (_, t) => t).filter((t) => G("lifeTimeAt")(t).age <= 100);
const events = [...only.events].map((id) => byId.get(id));
const minAge = (e) => e.requires?.minAge ?? e.age ?? { childhood: 3, teen: 12, young: 18, middle: 30, old: 60 }[e.stage];

/** 走到这件事之前身上会有的标记：它要的，和打那些标记的事自己要的，一路往回 */
function chain(rq, before, seen = new Set()) {
  const out = new Set(rq?.flags ?? []);
  for (const f of rq?.flags ?? []) {
    const src = (only.from.get(f) ?? []).filter(({ e }) => only.events.has(e.id) && !seen.has(e.id));
    if (!src.length || !only.flags.has(f)) continue;
    const ok = src.find(({ e }) => minAge(e) <= before);
    assert.ok(ok, `标记 ${f} 要在 ${before} 岁以前打上，打它的事都在后头：${src.map(({ e }) => e.id).join("、")}`);
    for (const g of chain(ok.e.requires, before, new Set([...seen, ok.e.id]))) out.add(g);
  }
  return out;
}

// 练爱好碰上的「一定来」的事给别的长线（爱人、想要的那样东西，默认 1）让路：排在前头会把它们挤断（docs/WANTS.md）
const pushy = C.events.filter((e) => e.arc && /^(pb|rb|past|mu|lv|sport|job)/.test(e.arc) && e.weight >= 1 && !/^sp_(b_|.*_kit_o$)/.test(e.id)); // 体育末了那几件（老了才有，窗口窄）照原样，走不走得到由 sport_back.test 钉着
assert.equal(pushy.map((e) => e.id).join(" "), "", "爱好的 arc 写 weight: 0.5");

let n = 0;
for (const e of events) {
  if (e.kind === "milestone") continue;
  const last = e.requires.maxAge ?? 100, flags = [...chain(e.requires, last)];
  for (const f of e.requires.notFlags ?? []) assert.ok(!flags.includes(f), `${e.id}：不许带 ${f}，可走到这儿一定带着它`);
  const w = e.requires.work, works = [];
  if (w) {
    const won = [].concat(w.tag ?? []).find((t) => ["cup", "beat"].includes(t)); // 头名、头一回赢了谁：场上当场算出来的（server/src/sport.ts）
    const ruled = w.p === "study" && ["exam", "paper"].includes(w.tag); // 名次、论文是口子里现做的（pursuit_study.ts）
    const k = won ? C.pursuits.list.find((x) => x.id === (w.p ?? "pingpong")) : ruled ? C.pursuits.list.find((x) => x.id === "study") : w.tag === "great" ? C.pursuits.list.find((x) => x.line === "work") : C.pursuits.list.find((x) => (!w.p || x.id === w.p) && x.ways.some((y) => y.makes.some((m) => (!w.m || m.id === w.m) && (!w.tag || [].concat(w.tag).includes(m.tag))))); // 大活是规则做出来的（content/greats.yaml）
    assert.ok(k, `${e.id}：没有哪样爱好做得出它要的作品`);
    const m = won ? { id: "", tag: won } : ruled ? { id: "", tag: w.tag } : w.tag === "great" ? { id: "great", tag: "great" } : k.ways.flatMap((y) => y.makes).find((x) => (!w.m || x.id === w.m) && (!w.tag || [].concat(w.tag).includes(x.tag)));
    works.push({ id: 1, p: k.id, m: m.id, by: w.by === "ta" ? "mei" : "qing", with: !!w.with, age: Math.max(k.ages[0], minAge(e) - (w.old ?? 0)), turn: 1, title: "那一样", q: 60, tag: m.tag, at: "", ...(w.past ? { life: 1 } : {}), ...(w.seen ? { on: [w.seen] } : {}) });
  }
  const bond = { close: Math.max(e.requires.minClose ?? 50, 0), sync: Math.max(e.requires.minSync ?? 50, 0), distance: e.requires.minDistance ?? 0 };
  const ctx = { bond, alone: e.requires.alone === true, ta: e.requires.ta?.flags ?? [], [w?.past ? "past" : "works"]: works, role: e.kind === "mirror" ? undefined : "qing", kidAge: e.requires.kidAge?.[0], kidAges: e.requires.kidAge ? [e.requires.kidAge[0]] : [], who: () => true }; // 老对手（requires.who）真打出来、真认得是同一个，由 sport_back.test 钉着
  const at = turns.filter((t) => G("lifeEligible")(e, G("lifeTimeAt")(t), flags, {}, ctx));
  assert.ok(at.length, `${e.id}：要的都有了，还是一天也排不上（${JSON.stringify(e.requires)}）`);
  for (const o of e.options) {
    const s = G("lifeCreate")(11, C, undefined, "c92");
    for (const r of ["qing", "mei"]) G("lifeConfirm")(s, C, r, NAMES);
    s.turn = at[0];
    s.persons.qing.flags = [...new Set([...s.persons.qing.flags, ...flags])];
    if (w?.past) s.legacy = { ...s.legacy, lives: 1, works }; else s.works = works;
    const log = G("lifeResolveEvent")(s, C, { eventId: e.id, kind: e.kind, roles: e.kind === "mirror" ? ["qing", "mei"] : ["qing"], choices: { qing: o.id, mei: o.id }, shadow: [] });
    assert.ok(log.text && !log.text.includes("{work}"), `${e.id}.${o.id}：有下文，不带窟窿`);
    n++;
  }
}

// 结局：只带着走到它的那条链上的标记，一生小结就是它
const pairs = [];
for (const e of C.endings.lives) if (only.ends.has(e.id)) {
  const flags = [...chain(e.requires, 100)];
  const got = C.endings.lives.find((x) => G("lifeLifeEndingOk")({ flags, stats: { body: 5, mind: 5, charm: 5, luck: 5, ...e.requires.stats }, diedAtAge: Math.max(75, e.requires.minDiedAge ?? 0) }, x)).id;
  if (got !== e.id) pairs.push(`${e.id} 让 ${got} 抢了`);
}
assert.deepEqual(pairs, [], "一生小结走得到");
for (const e of C.endings.pair) if (only.ends.has(e.id)) {
  const flags = [...chain(e.requires, 100)], p = { flags };
  assert.ok(G("lifePairEndingOk")({ persons: { qing: p, mei: p }, bond: { close: 80, sync: 80, distance: e.requires.minDistance ?? 0 }, memories: Array(9).fill({}) }, e, { rate: 70, together: 99 }), `${e.id} 走得到`);
}
console.log(`✓ 练爱好的人才碰得上的：${events.length} 件事、${n} 个选项、${only.ends.size} 种结局，都走得到`);
