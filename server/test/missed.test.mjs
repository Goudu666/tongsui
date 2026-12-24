// 没碰上的那天（server/src/missed.ts）：亲近淡下去的那天，两块屏幕各说一句是怎么错过的。
// 钉住：只管话，不动一辈子的走法 / 淡了才说、见过面的不说 / 一个回来得晚的，两边说的是同一回事 / 在外地、断了来往各有各的话 /
// 每一条都说得出来、没有空洞 / 不进长卷和存档 / 不翻来覆去就那一句。
import assert from "node:assert/strict";
import { G, C, NAMES, J } from "./harness.mjs";

const ROLES = ["qing", "mei"];
const turnAtAge = (age) => { for (let t = 0; t < 400; t++) if (G("lifeTimeAt")(t).age >= age) return t; return -1; };
function at(age, turn = 0, flags = []) {
  const s = G("lifeCreate")(11, C, undefined, "c92");
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  for (const r of ROLES) s.persons[r].flags.push(...flags);
  s.turn = turnAtAge(age);
  G("worldStartDay")(s, C);
  s.turn += turn;
  s.world.warm = false;
  s.world.segs = { qing: [{ a: "x", l: "加班", f: 700, t: 1290 }], mei: [{ a: "y", l: "吃饭", f: 1000, t: 1080 }] };
  return s;
}
const view = (s, drop = 2.4) => { const v = G("missedView")(s, C, drop); return v && J(v); };

{
  const s = at(30);
  const v = view(s);
  const pair = C.drama.missed.filter((l) => l.when === "late").find((l) => v.qing.t === l.late.replaceAll("{ta}", NAMES.mei));
  assert.ok(pair, `晚回来的那个：${v.qing.t}`);
  assert.equal(v.mei.t, pair.wait.replaceAll("{ta}", NAMES.qing), "在等的那个说的是同一回事");
  assert.equal(v.qing.v, 2.4);
  assert.equal(view(s, 0.4), null, "淡得看不出来的不提");
  s.world.warm = true;
  assert.equal(view(s), null, "见过面的那天不说没碰上");
  s.world.warm = false;
  s.world.segs = {};
  const same = C.drama.missed.filter((l) => l.when === "same").map((l) => l.both);
  assert.ok(same.some((t) => view(s).qing.t === t.replaceAll("{ta}", NAMES.mei)), "都在家，就是没说上话");
  const shut = at(40, 0, ["p_estranged"]);
  assert.ok(C.drama.missed.some((l) => l.when === "shut" && l.both.replaceAll("{ta}", NAMES.mei) === view(shut).qing.t), "断了来往的");
  console.log("✓ 没碰上：两边说的是同一回事 / 淡得少、见过面的不提 / 断了来往的另有话");
}

{
  // 每一条都有轮到的时候，没有空洞
  const seen = new Set();
  for (const age of [15, 24, 33, 45, 66]) for (const flags of [[], ["p_apart"], ["p_married"], ["p_estranged"]]) for (const segs of [true, false]) for (let k = 0; k < 40; k++) {
    const s = at(age, 0, flags);
    s.turn += k % 3;
    if (!segs) s.world.segs = {};
    const v = view(s);
    if (v) for (const r of ROLES) { assert.ok(v[r].t && !/[{}]|undefined|null/.test(v[r].t), v[r].t); seen.add(v[r].t); }
  }
  assert.ok(seen.size >= 30, `说得出来 ${seen.size} 句`);
}

{
  // 影子过几辈子：话不进长卷；关掉它一辈子一模一样；说了的每一天亲近都真的往下掉了
  const mute = { ...C, drama: { ...C.drama, missed: [] } };
  const live = (seed, content) => {
    const s = G("lifeCreate")(seed, content);
    for (const r of ROLES) G("lifeConfirm")(s, content, r, NAMES);
    const said = [];
    let guard = 0, days = 0, last = "", twice = 0;
    while (s.phase !== "ended" && guard++ < 1e6) {
      const r = G("worldAdvance")(s, content, 0.1, { qing: false, mei: false });
      for (const e of r.entries) if (e.kind === "day") {
        days++;
        if (!e.missed) continue;
        const t = (e.missed.qing || e.missed.mei).t;
        assert.ok((e.missed.qing || e.missed.mei).v > 0);
        if (t === last) twice++;
        last = t;
        said.push(t);
      }
      if (r.started) for (const role of r.started.roles) if (s.world.event) G("worldChoose")(s, content, role, G("lifeShadowChoose")(s, content, role, r.started.eventId), true);
    }
    return { s, said, days, twice };
  };
  let n = 0, kinds = 0, twice = 0;
  // 三辈子只说得出三四十句，碰巧重两回就过了 5%（12-24 日子里多排了两个人的事，随机数一挪就是）。二十辈子才量得准，平常不到 1%
  for (const seed of Array.from({ length: 20 }, (_, i) => 7919 * (i + 1))) {
    const a = live(seed, C), b = live(seed, mute);
    assert.equal(JSON.stringify(a.s), JSON.stringify(b.s), "说不说，一辈子一模一样");
    assert.ok(a.s.log.every((e) => !("missed" in e)), "长卷里不留"); // 认字段，不搜字：心愿单里有一桩的 id 就叫 missed
    assert.equal(b.said.length, 0);
    twice += a.twice;
    n += a.said.length; kinds += new Set(a.said).size;
  }
  assert.ok(twice <= n * 0.05, `连着两回说同一句：${n} 回里 ${twice} 回`);
  assert.ok(n > 0 && kinds / n >= 0.6, `${n} 回里有 ${kinds} 句不一样的`);
  console.log(`✓ 没碰上：二十世里说了 ${n} 回，${kinds} 句不重样；不动走法，不进长卷`);
}
