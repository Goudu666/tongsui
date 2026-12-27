// 读书和画画两条路（content/pursuits/read.yaml、paint.yaml，docs/READ_PAINT.md）。钉住：
// 往后碰上的事（events/read.yaml、paint.yaml）一件件真排得上，没练过的一件也碰不上 / 一门心思练的人一辈子碰得上几件 /
// 一个写一个画，真能合着做出那本书，两个人手里各记一半 / 五种一生和那个两人的结局走得到，只练了几天的走不到。
// 抽样的 story.test 不停下来练爱好，读 pu_ / pm_ 的事和结局它都放过去，走不走得到全靠这里。
import assert from "node:assert/strict";
import { G, C, J, NAMES } from "./harness.mjs";

const ROLES = ["qing", "mei"];
const P = C.pursuits, hobby = (id) => P.list.find((k) => k.id === id);
const mine = C.events.filter((e) => /^(rb|pb)_/.test(e.id));
const TURNS = 400;
const ages = Array.from({ length: TURNS }, (_, t) => G("lifeTimeAt")(t)).filter((t) => t && t.age !== undefined);

function lifeAt(turn, sd, flags = {}) {
  const s = G("lifeCreate")(sd, C, undefined, "c92");
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  for (const r of ROLES) s.persons[r].flags.push(...(flags[r] ?? []));
  s.turn = turn;
  return s;
}
/** 这一天命运给他们俩排的事 */
function fateOn(s) { G("worldStartDay")(s, C); return s.world.fate; }

// ---------- 1. 每一件都排得上，没练过的碰不上 ----------
{
  assert.ok(mine.length >= 30, "两条路往后碰上的事");
  const never = [], tries = [];
  for (const e of mine) {
    const need = [...(e.requires.flags ?? []), ...(e.requires.either?.flags ?? [])];
    assert.ok(need.some((f) => /^(pu|pm)_(read|paint)_/.test(f)), `${e.id}：认的是读过、画过的东西`);
    const days = ages.map((t, i) => [t, i]).filter(([t]) => t.stage === e.stage && t.age >= (e.requires.minAge ?? 0) && t.age <= (e.requires.maxAge ?? 999)).map(([, i]) => i);
    assert.ok(days.length, `${e.id}：有这个岁数的日子`);
    let got = 0;
    for (let sd = 1; sd <= 600 && !got; sd++) {
      const s = lifeAt(days[sd % days.length], sd, { qing: need });
      const f = fateOn(s);
      if (f.qing === e.id || f.mirror === e.id) got = sd;
      assert.ok(f.mei !== e.id, `${e.id}：没练过的那一个自己碰不上`);
    }
    if (!got) never.push(e.id); else tries.push(got);
  }
  assert.deepEqual(never, [], `排不上的事：${never.join("、")}`);
  const plain = new Set();
  for (let sd = 1; sd <= 300; sd++) for (const id of Object.values(fateOn(lifeAt(ages.length * sd / 301 | 0, sd)))) if (id) plain.add(id);
  assert.ok(![...plain].some((id) => /^(rb|pb)_/.test(id)), "没练过的，一件也碰不上");
  console.log(`✓ 往后碰上的 ${mine.length} 件事都排得上（平均第 ${(tries.reduce((a, b) => a + b, 0) / tries.length).toFixed(0)} 回）`);
}

// ---------- 2. 一门心思练的人，一辈子碰得上几件 ----------
{
  // 手艺按岁数涨：这一级、这几本是这个岁数大概做得到的（docs/PURSUITS.md 的封顶和升级快慢）
  const grown = (id, age) => {
    const lv = age < 7 ? 2 : age < 12 ? 5 : age < 18 ? 7 : age < 26 ? 8 : age < 34 ? 9 : 10, out = [];
    for (let i = 1; i <= lv; i++) out.push(`pu_${id}_${i}`);
    for (const w of hobby(id).ways) for (const m of w.makes) if (!m.again && !m.with && Math.max(w.lv, m.lv ?? 0) <= lv && age >= (m.requires?.minAge ?? 0)) out.push(`pm_${id}_${m.id}`);
    return out;
  };
  const per = [];
  for (let sd = 1; sd <= 40; sd++) {
    const s = lifeAt(0, sd * 97);
    let n = 0;
    for (let t = 0; t < ages.length && ages[t].age <= 85; t++) {
      s.turn = t;
      for (const [r, id] of [["qing", "read"], ["mei", "paint"]]) for (const f of grown(id, ages[t].age)) if (!s.persons[r].flags.includes(f)) s.persons[r].flags.push(f);
      const f = fateOn(s);
      s.log.push({ turn: t, kind: "solo", events: { qing: f.qing ?? f.mirror ?? "", mei: f.mei ?? f.mirror ?? "" }, text: "" });
      n += Object.values(f).filter((x) => x && /^(rb|pb)_/.test(x)).length;
    }
    per.push(n);
  }
  per.sort((a, b) => a - b);
  console.log(`  一个一直读书、一个一直画画：一世两个人一共排上 ${per[4]}～${per[35]} 件（中间那一世 ${per[20]} 件）`);
  assert.ok(per[4] >= 4, "练了一辈子，日子里看得出来");
  assert.ok(per[35] <= 26, "也不能天天都是这两样");
}

// ---------- 3. 一个写，一个画 ----------
{
  const turn = ages.findIndex((t) => t.age >= 20), s = lifeAt(turn, 7);
  G("worldStartDay")(s, C);
  s.world.fate = { mirror: null, qing: null, mei: null };
  const sixth = () => ({ xp: P.xp[5], n: 60, lv: 6, from: 8, done: {} });
  s.persons.qing.pursuits = { read: sixth() };
  s.persons.mei.pursuits = { paint: sixth() };
  assert.equal(G("freeDo")(s, C, "qing", "read", "rd_pair"), null);
  assert.equal(G("freeDo")(s, C, "mei", "paint", "pt_pair"), null);
  for (let m = 0; m < 3 * 930 && s.free; m += 0.5) G("freeTick")(s, C, 0.5, 0.2, 3);
  assert.ok(s.persons.qing.flags.includes("pm_read_tiger"), "写的那个，做成了《三楼半的老虎》");
  assert.ok(s.persons.mei.flags.includes("pm_paint_tigers"), "画的那个，十二张原画画完了");
  assert.equal(G("lifePairEndingOk")({ persons: J(s.persons), bond: { close: 60, sync: 40, distance: 0 }, memories: [] }, C.endings.pair.find((e) => e.id === "e_two_names_book"), { rate: 40, together: 0 }), true);
  console.log("✓ 一个写一个画，三天里把那本书做成了");
}

// ---------- 4. 走到头是什么样 ----------
{
  const end = (flags) => C.endings.lives.find((e) => G("lifeLifeEndingOk")({ flags, stats: { body: 5, mind: 5, charm: 5, luck: 5 }, diedAtAge: 75 }, e)).id;
  assert.equal(end(["pm_read_floors", "pm_paint_show"]), "l_rp_both");
  assert.equal(end(["pm_read_floors"]), "l_rp_author");
  assert.equal(end(["pm_read_floors", "pm_read_corner"]), "l_rp_corner");
  assert.equal(end(["pm_paint_show"]), "l_rp_show");
  assert.equal(end(["pm_paint_show", "pm_paint_pupil"]), "l_rp_pupil");
  assert.ok(!end(["pu_read_1", "pu_paint_1", "pm_read_lamp", "pm_paint_first"]).startsWith("l_rp_"), "只翻过一本、画过一张的，不算");
  const pair = (close, flags) => C.endings.pair.find((e) => G("lifePairEndingOk")({ persons: { qing: { flags: flags[0] }, mei: { flags: flags[1] } }, bond: { close, sync: 40, distance: 0 }, memories: [] }, e, { rate: 40, together: 0 })).id;
  assert.equal(pair(60, [["pm_read_tiger"], ["pm_paint_tigers"]]), "e_two_names_book");
  assert.notEqual(pair(60, [["pm_read_tiger"], []]), "e_two_names_book", "一个人做不成");
  assert.notEqual(pair(20, [["pm_read_tiger"], ["pm_paint_tigers"]]), "e_two_names_book", "后来不来往了的，也不是它");
  console.log("✓ 五种一生、一个两人的结局都走得到");
}
