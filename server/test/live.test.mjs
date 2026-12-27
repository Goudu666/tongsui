// 过日子这条线（content/pursuits/live.yaml：做饭、养花、下棋、拍照，docs/LIVE.md）。钉住：
// 同一道菜做到第几回换个样、话轮着说 / 种下去的要过了年才开，日子停着等不来 / 下棋照见识算输赢，伤不着人，标记不和体育混 /
// 跟 TA 的账两边对得上 / 往后碰上的事每样六件以上，一心练一样的人这辈子碰得上 / 九种一生、两个两人的结局走得到。
import assert from "node:assert/strict";
import { G, C, J, NAMES } from "./harness.mjs";

const P = C.pursuits, hobby = (id) => P.list.find((k) => k.id === id), IDS = ["cook", "grow", "chess", "photo"];
const make = (id, m) => hobby(id).ways.flatMap((w) => w.makes).find((x) => x.id === m);
const ages = Array.from({ length: 400 }, (_, t) => G("lifeTimeAt")(t)).filter((t) => t && t.age !== undefined);
function lifeAt(age, sd = 7) {
  const s = G("lifeCreate")(sd, C, undefined, "c92");
  for (const r of ["qing", "mei"]) G("lifeConfirm")(s, C, r, NAMES);
  s.turn = ages.findIndex((t) => t.age >= age);
  G("worldStartDay")(s, C);
  s.world.fate = { mirror: null, qing: null, mei: null };
  return s;
}
const at = (lv, more = {}) => ({ xp: P.xp[lv - 1] ?? 0, n: 40, lv, from: 8, ...more });
const pass = (s, days, each) => { for (let m = 0; m < days * 930 && s.free; m += 0.5) { G("freeTick")(s, C, 0.5, 0.2, 3); if (each) each(); } };

// ---------- 1. 同一样做到第几回，说的、叫的不一样 ----------
{
  const m = { id: "x", title: "面", text: "一", also: ["二", "三"], nth: [{ at: 5, title: "拿手的面", text: "五", flags: ["f"] }, { at: 9, text: "九", feat: true }] };
  const told = [1, 2, 3, 4, 5, 6, 9, 10].map((n) => { const t = J(G("pursuitTold")(m, n)); return [t.title, t.text, t.flags?.[0] ?? "", !!t.feat].join(); });
  assert.deepEqual(told, ["面,一,,false", "面,二,,false", "面,三,,false", "面,一,,false", "拿手的面,五,f,false", "拿手的面,三,,false", "拿手的面,九,,true", "拿手的面,一,,false"]);
  for (const id of IDS) for (const w of hobby(id).ways) for (const x of w.makes) if (x.again) assert.ok(x.also?.length || x.nth?.length || x.vary, `${id}/${x.id}：能一直出的，不许回回一句话`);
  const s = lifeAt(25);
  s.persons.qing.pursuits = { cook: at(3) };
  assert.equal(G("freeDo")(s, C, "qing", "cook", "ck_egg"), null);
  pass(s, 7);
  assert.ok(s.persons.qing.flags.includes("ck_known"), "西红柿炒鸡蛋做够了回数，叫得出是谁家的");
  console.log("✓ 同一道菜，第几回说第几回的话");
}

// ---------- 2. 过了年才开的花 ----------
{
  const s = lifeAt(20), p = s.persons.qing;
  p.pursuits = { grow: at(1) };
  assert.equal(G("freeDo")(s, C, "qing", "grow", "gr_water"), null);
  pass(s, 3);
  assert.equal(p.pursuits.grow.done.jasmine, 1, "茉莉抱回来了");
  assert.equal(p.pursuits.grow.at.jasmine, 20);
  assert.ok(!p.pursuits.grow.done.jasbloom, "日子停着，再浇也不开");
  const wait = J(G("freeView")(s, C)).who.qing.wait;
  assert.equal(wait[1], 1, `手底下写着明年有得等：${wait}`);
  s.turn = ages.findIndex((t) => t.age >= 21);
  pass(s, 2);
  assert.equal(p.pursuits.grow.done.jasbloom, 1, "过了一年，开了");
  assert.equal(G("pursuitWait")(make("grow", "jasold"), p.pursuits.grow, 21), make("grow", "jasold").after.years);
  for (const id of IDS) for (const w of hobby(id).ways) for (const x of w.makes) if (x.after) {
    const from = make(id, x.after.m);
    assert.ok(from && !from.again, `${id}/${x.id}：等的是一辈子只做成一回的那样`);
  }
  // 存进去读出来一样
  assert.deepEqual(J(JSON.parse(JSON.stringify(p.pursuits.grow))), J(p.pursuits.grow));
  console.log("✓ 花过了年才开，手底下看得见还要等多久");
}

// ---------- 3. 下棋 ----------
{
  const s = lifeAt(24), p = s.persons.qing;
  p.pursuits = { chess: at(5) };
  const dull = G("sportPower")({ ...p, stats: { ...p.stats, mind: 3, body: 9 } }, "chess", 5, 24), keen = G("sportPower")({ ...p, stats: { ...p.stats, mind: 9, body: 3 } }, "chess", 5, 24);
  assert.ok(keen > dull, "下棋看见识，不看身子骨");
  let hurt = false;
  assert.equal(G("freeDo")(s, C, "qing", "chess", "ch_table"), null);
  pass(s, 8, () => { hurt ||= !!p.sport?.hurt; });
  const met = Object.keys(p.sport.foes);
  assert.ok(met.length >= 3 && met.every((f) => f.startsWith("cs_")), `碰上的都是下棋的：${met}`);
  assert.ok(!hurt && !p.flags.some((f) => /^(sp_|inj_)/.test(f)), "坐着下棋伤不着，也不算会打球");
  for (const w of hobby("chess").ways) {
    const m = C.sport.matches[w.id];
    if (m) for (let a = Math.max(6, w.requires.minAge ?? 0); a <= 95; a++) assert.ok(m.foes.some((f) => { const x = C.sport.foes.find((k) => k.id === f); return a >= x.when[0] && a <= x.when[1]; }), `${w.name} ${a} 岁碰得上人`);
  }
  // 差得多的赢不了几盘，差得不多有来有回
  const won = (mine) => { let n = 0; for (let i = 0; i < 400; i++) if (G("sportPlay")(s, "chess", { dist: 0, cup: null }, mine, { steady: false }, 60).won) n++; return n / 400; };
  assert.ok(won(30) < 0.2 && won(60) > 0.4 && won(60) < 0.6 && won(90) > 0.8, "棋力差多少，赢面差多少");

  const two = lifeAt(24, 9);
  for (const r of ["qing", "mei"]) { two.persons[r].pursuits = { chess: at(4) }; assert.equal(G("freeDo")(two, C, r, "chess", "ch_ta"), null); }
  pass(two, 4);
  const v = two.versus.chess;
  assert.ok(v.qing + v.mei >= 5, `四天下了 ${v.qing + v.mei} 盘分了输赢的`);
  assert.deepEqual([J(G("freeView")(two, C)).who.qing.vs, J(G("freeView")(two, C)).who.mei.vs], [[v.qing, v.mei], [v.mei, v.qing]], "两边看见的账对得上");
  console.log(`✓ 下棋：见识说了算，伤不着人；跟 TA 四天 ${v.qing} 比 ${v.mei}`);
}

// ---------- 4. 往后的日子回来找他 ----------
{
  const pre = { cook: "ck", grow: "gr", chess: "ch", photo: "ph" }, mine = C.events.filter((e) => /^lv_(ck|gr|ch|ph)_/.test(e.id));
  for (const e of mine) assert.ok(e.arc, `${e.id}：写了 arc，到时候一定来`);
  const tell = [];
  for (const id of IDS) {
    // 一心练这一样：手艺按岁数涨，做得到的都做了，下棋赢出来的也给上；选项都选头一个
    const seen = [];
    for (let sd = 1; sd <= 6; sd++) {
      const s = lifeAt(6, sd * 31), p = s.persons.qing;
      let n = 0;
      for (let t = s.turn; t < ages.length && ages[t].age <= 80; t++) {
        s.turn = t;
        const age = ages[t].age, lv = age < 7 ? 2 : age < 12 ? 5 : age < 18 ? 7 : age < 26 ? 8 : age < 34 ? 9 : 10;
        const give = [];
        for (let i = 1; i <= lv; i++) give.push(`pu_${id}_${i}`);
        s.works = s.works ?? [];
        for (const w of hobby(id).ways) for (const m of w.makes) {
          const from = m.after ? (s.at?.[m.after.m] ?? 99) + m.after.years : 0;
          if (m.lv > lv || age < from || s.at?.[m.id] !== undefined) continue;
          (s.at ??= {})[m.id] = age;
          give.push(...(m.flags ?? []), ...(m.nth ?? []).flatMap((x) => x.flags ?? []));
          if (!m.again) give.push(`pm_${id}_${m.id}`);
          if (m.keep !== false) s.works.push({ id: s.works.length + 1, p: id, m: m.id, by: "qing", with: false, age, turn: t, title: m.title, q: 60, tag: m.tag, at: "" });
        }
        if (id === "chess" && age >= 16) give.push("cs_rival", "cs_beat", "cs_cup", "cs_vs");
        for (const f of give) if (!p.flags.includes(f)) p.flags.push(f);
        G("worldStartDay")(s, C);
        const got = s.world.fate.arc?.qing;
        if (!got) continue;
        s.log.push({ turn: t, kind: "solo", events: { qing: got, mei: "" }, text: "" });
        const e = C.events.find((x) => x.id === got);
        for (const f of e.options[0].effects.flags ?? []) if (!p.flags.includes(f)) p.flags.push(f);
        if (got.startsWith(`lv_${pre[id]}_`)) n++;
      }
      seen.push(n);
    }
    seen.sort((a, b) => a - b);
    tell.push(`${hobby(id).name} ${seen[0]}～${seen[5]}`);
    assert.ok(seen[0] >= 6, `${id}：一心练一样，一世至少六件回来找他（${seen}）`);
  }
  console.log(`✓ 往后碰上的 ${mine.length} 件事，练一辈子碰得上几件：${tell.join("、")}`);
}

// ---------- 5. 走到头是什么样 ----------
{
  const end = (flags) => C.endings.lives.find((e) => G("lifeLifeEndingOk")({ flags, stats: { body: 5, mind: 5, charm: 5, luck: 5 }, diedAtAge: 75 }, e)).id;
  for (const [flags, id] of [[["rx_lv_passed", "pu_chess_10"], "l_lv_seat"], [["ck_heir", "pu_cook_10"], "l_lv_dish"], [["ph_thirty"], "l_lv_thirty"], [["gr_treetall"], "l_lv_tree"], [["pu_cook_10"], "l_lv_cook"], [["pu_grow_10"], "l_lv_grow"], [["pu_chess_10"], "l_lv_chess"], [["pu_photo_10"], "l_lv_photo"], [["pl_live_8"], "l_lv_days"]]) assert.equal(end(flags), id);
  assert.ok(!end(["pu_cook_1", "pm_grow_bean"]).startsWith("l_lv_"), "只煮过一锅饭的不算");
  const pair = (close, flags) => C.endings.pair.find((e) => G("lifePairEndingOk")({ persons: { qing: { flags: flags[0] }, mei: { flags: flags[1] } }, bond: { close, sync: 40, distance: 0 }, memories: [] }, e, { rate: 40, together: 0 })).id;
  assert.equal(pair(60, [["rx_lv_door", "cs_vs"], ["cs_vs"]]), "e_lv_door");
  assert.equal(pair(60, [["rx_lv_later"], ["pu_cook_5"]]), "e_lv_spoon", "一个照相，一个做饭");
  assert.notEqual(pair(20, [["rx_lv_door", "cs_vs"], ["cs_vs"]]), "e_lv_door", "后来不来往了的不是它");
  console.log("✓ 九种一生、两个两人的结局都走得到");
}
