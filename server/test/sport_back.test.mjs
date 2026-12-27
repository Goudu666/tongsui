// 体育练过的事，几十年后回来（server/src/sport_back.ts、content/events/sport_back.yaml，docs/SPORT.md 第 8 节）。钉住：
// 六样运动真练一辈子，一世回来十来件，又不天天都是它 / 没练过的一件也碰不上 / 欠着的那场，几十年后还是同一个人 /
// 岁数对不上的、人不在了的不来 / 每件事都走得到，名字都换上了 / 两种结局走得到 / 旧存档没记「头一回几岁」也不坏。
import assert from "node:assert/strict";
import { G, C, J, NAMES } from "./harness.mjs";

const ROLES = ["qing", "mei"], P = C.pursuits, S = C.sport;
const SPORTS = Object.keys(S.risk), hobby = (id) => P.list.find((k) => k.id === id);
const mine = C.events.filter((e) => /^sp_/.test(e.id)), back = mine.filter((e) => /^(sportback|sportpupil)\./.test(e.arc ?? "") && e.id !== "sp_o_pupil");
const ages = Array.from({ length: 400 }, (_, t) => G("lifeTimeAt")(t)).filter((t) => t && t.age !== undefined);
const turnAt = (age) => ages.findIndex((t) => t.age >= age);

function lifeAt(turn, sd) {
  const s = G("lifeCreate")(sd, C, undefined, "c92");
  for (const r of ROLES) G("lifeConfirm")(s, C, r, NAMES);
  s.turn = turn;
  return s;
}
/** 一坐 n 轮：总做做得了的里头最难的（打分那把尺子的过法） */
function sit(s, role, id, n) {
  const def = hobby(id);
  for (let i = 0; i < n; i++) {
    s.persons[role].needs = { hunger: 80, energy: 80, mood: 70, clean: 80 };
    const w = def.ways.filter((x) => x.who !== "duo" && !G("pursuitCant")(s, C, role, def, x)).sort((a, b) => b.lv - a.lv)[0];
    if (!w) return; // 岁数不到，或者伤着了
    G("pursuitRound")(s, C, role, def, w, { spark: 1, mate: null, nth: i, at: "yard|1|autumn|1000|0" });
  }
}
function fateOn(s) { G("worldStartDay")(s, C); return s.world.fate; }
function resolve(s, r, id, pick) {
  const e = C.events.find((x) => x.id === id), pe = { eventId: id, kind: "solo", roles: [r], choices: { [r]: e.options[pick % e.options.length].id }, shadow: [] };
  const view = G("eventView")(s, pe), log = G("lifeResolveEvent")(s, C, pe);
  s.log.push(log);
  return { e, view, log };
}

// ---------- 1. 真练着过一辈子 ----------
const seen = new Set(), ended = new Set();
{
  const per = Object.fromEntries(SPORTS.map((k) => [k, []])), again = [];
  for (let i = 0; i < SPORTS.length; i++) for (let sd = 1; sd <= 6; sd++) {
    const pair = { qing: SPORTS[i], mei: SPORTS[(i + 1) % SPORTS.length] }, s = lifeAt(0, sd * 97 + i), n = { qing: 0, mei: 0 }, owed = {};
    for (let t = 0; t < ages.length && ages[t].age <= 85; t++) {
      s.turn = t;
      G("sportNight")(s, C);
      if (sd % 2 && ages[t].age === 28) { for (const r of ROLES) if (!s.persons[r].flags.includes("has_kid")) s.persons[r].flags.push("has_kid"); G("kidSync")(s, C); } // 一半人有孩子：家长会
      s.free = { rng: sd * 1000 + t };
      if (t % 2 === 0 && ages[t].age >= 8) for (const r of ROLES) sit(s, r, pair[r], 24);
      delete s.free;
      const f = fateOn(s), today = { qing: [f.arc?.qing, f.qing], mei: [f.arc?.mei, f.mei] };
      for (const r of ROLES) for (const ev of today[r]) {
        if (!ev || !/^sp_/.test(ev)) continue;
        n[r]++; seen.add(ev);
        const { e, view, log } = resolve(s, r, ev, sd + t);
        assert.ok(!/\{(who|work)\}/.test(log.text), `${ev}：下文里的名字换上了`);
        if (!e.requires.who) continue;
        assert.ok(view.work && !/^从前/.test(view.work) && log.work[r] === view.work, `${ev}：叫得出是谁`);
        if (!e.requires.who.pupil) assert.ok(view.piece.title === view.work && view.piece.won[0] + view.piece.won[1] > 0, `${ev}：卡上摆着两个人的账`);
        if (/_owe$/.test(ev)) owed[r] = view.work;
        if (/_owe_m$/.test(ev)) { again.push(ev); assert.equal(view.work, owed[r], `${ev}：来的还是当年那一个`); }
        if (e.requires.who.gone) {
          const id = S.foes.find((x) => x.name === view.work && s.persons[r].sport.foes[x.id]).id;
          assert.ok(s.persons[r].sport.foes[id].gone);
          assert.ok(!G("whoFit")(s, C, r, {}).some((x) => x.name === view.work), "人不在了，往后不再提");
        }
      }
    }
    per[pair.qing].push(n.qing); per[pair.mei].push(n.mei);
    for (const r of ROLES) { s.persons[r].diedAtAge = 85; for (const e of C.endings.lives) if (/^l_sp_/.test(e.id) && G("lifeLifeEndingOk")(s.persons[r], e)) ended.add(e.id); }
  }
  const mid = (a) => [...a].sort((x, y) => x - y)[a.length >> 1];
  for (const id of SPORTS) console.log(`  ${hobby(id).name}：一世回来 ${per[id].join("、")} 件`);
  for (const id of SPORTS) assert.ok(mid(per[id]) >= 12 && Math.min(...per[id]) >= 9 && Math.max(...per[id]) <= 24, `${id}：一世十二件往上，又不天天都是它（${per[id]}）`);
  assert.ok(again.length >= 20, `欠着的那场，等得到（${again.length}）`);
  console.log(`✓ 六样运动各过十二世：欠着的那场等来了 ${again.length} 回，来的都是当年那一个`);
}

// ---------- 2. 每一件都走得到，新的三种一生也是 ----------
{
  // 上头那些人都是八岁练起、按岁数轮着选；没孩子的、带徒弟的、队伍的几件，有的一世碰不上，都该在这几十世里露过面
  const never = back.filter((e) => !seen.has(e.id)).map((e) => e.id);
  assert.deepEqual([...never], [], "走不到的事");
  for (const id of ["l_sp_draw", "l_sp_owing", "l_sp_shoe"]) assert.ok(ended.has(id), `${id} 走得到`);
  for (const e of back) assert.ok(e.kind === "solo" && e.arc && e.options.every((o) => o.after), `${e.id}：一定来，选了有下文`);
  // 六样都有自己的一份家什、一场欠着的
  for (const step of ["sportback.1", "sportback.2", "sportback.3", "sportback.5", "sportback.6", "sportback.8", "sportback.10"]) assert.equal(back.filter((e) => e.arc === step).length, SPORTS.length, `${step}：六样运动各一件`);
  console.log(`✓ ${back.length} 件事都走得到，三种一生也是`);
}

// ---------- 3. 没练过的碰不上；认人认得准 ----------
{
  for (let sd = 1; sd <= 200; sd++) { const f = fateOn(lifeAt(ages.length * sd / 201 | 0, sd)); for (const id of [f.qing, f.mei, ...Object.values(f.arc ?? {})]) assert.ok(!back.some((e) => e.id === id), "没练过的，一件也碰不上"); }
  const s = lifeAt(turnAt(60), 5), book = (o) => ({ w: 3, l: 3, age: 40, from: 12, ...o });
  s.persons.qing.sport = { n: {}, cups: {}, best: {}, scars: {}, said: [], told: [], foes: {
    pp_fang: book(), pp_kui: book(), pp_zhuang: book({ from: 50, age: 58 }), pp_twins: book(), fb_lane: book(), rn_balloon: book(), cs_ge: book() } };
  const who = (need) => J(G("whoFit")(s, C, "qing", need).map((x) => x.name)).sort().join("、"), names = (...x) => x.sort().join("、");
  assert.equal(who({}), names("方工", "小葵", "壮壮"), "不写是谁，只挑一个一个的人：双胞胎、一队人、气球、下棋的都不算");
  assert.equal(who({ peer: true }), "小葵");
  assert.equal(who({ years: 30, apart: 10 }), names("方工", "小葵"));
  assert.equal(who({ id: "fb_lane" }), "后街那帮");
  assert.equal(who({ seen: "sp_pp_owe" }), "");
  s.persons.qing.sport.foes.pp_kui.on = ["sp_pp_owe"];
  assert.equal(who({ seen: "sp_pp_owe" }), "小葵");
  s.turn = turnAt(65);
  assert.equal(who({}), names("小葵", "壮壮"), "方工九十一了，不会在路上碰见");
  // 不在了的人，场上也碰不着
  s.persons.qing.sport.foes.pp_kui.gone = true;
  s.turn = turnAt(60);
  s.free = { rng: 3 };
  assert.ok(!who({}).includes("小葵"));
  const m = S.matches.sp_pp_chop;
  for (let i = 0; i < 200; i++) assert.notEqual(G("sportPick")(s, C, s.persons.qing, m, 60, 60)?.id, "pp_kui");
  // 旧存档没记头一回是几岁：照上回算，不坏
  delete s.persons.qing.sport.foes.pp_fang.from;
  assert.equal(who({ years: 21 }), "");
  assert.deepEqual(J(G("whoFit")(s, C, "qing", { p: "pingpong" })), J(G("whoFit")(J(s), C, "qing", { p: "pingpong" })), "存档往返一样");
  console.log("✓ 没练过的碰不上；认人看岁数、看打没打过，不在了的不再来");
}
