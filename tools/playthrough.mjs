#!/usr/bin/env node
// 通关机器人：两个「人」从配对、投胎一直玩到这一世走完，走的是真房间（room.ts 的 matchLoop，一秒十跳），
// 发的是客户端会发的消息（MOVE 一跳一步地走过去、EXIT 换图、ACT、PASS、CHOOSE），所以量出来的是「真人大概要玩多久」。
// 用来找：卡死（一段过不去）、空转（一段又一段没事可做）、主线断档（很久碰不上一件主线）、报错（服务器回 ERROR）。
//
// 用法：npm run server:build && node tools/playthrough.mjs [几世，默认 3] [--seed=1] [--json=out.json] [--life=life.json] [--quiet]
//   PERSONA=careful|casual  careful：照着纸带上的「下一件事」走、能搭伴就搭伴；casual：一半时候随便逛、常常「就这么过」
//   AWAY=20:26              梅在第 20~26 个日子掉线（影子替她过），回来接着玩
//   TAPS=1                  数按了多少下（tools/taps.mjs 用）：每个日子、每个人，按类别记在 --json 的 days[].taps 里
//   AUTO=1|2                定了心思就让日子自己走（docs/FOCUS.md），碰上事才动手；2 是一天里头自己插手一段。
//                           （写成参数是 --auto，等于 AUTO=1）
//   FOCUS=study             AUTO 时两个人的心思：写 id 是一辈子都定这一样（到时候摆不出来就挑别的），写 study:body 是青、梅各定各的；不写就看着下一道关和自己的兴致挑
//   --check                 当测试用（server 的 npm test 最后跑一世）：卡住、服务器回 ERROR、房间报错、主线少于 21 件、再来一世进不了投胎都算失败
//   --seed=N                 第一世的种子（往后每世加一）。同一个种子两回跑出来是同一辈子：机器人掷的、这一世的 life.rng、
//                           还有服务器里直接掷 Math.random 的（出生那颗种子）都按它来，红了可以照着重放
//
// 「人」的手速（真人看字、想、点）按 THINK 表算进现实时间，走路按服务器的步速一跳一跳地走。
// 打出来的报告：每章用了多少现实分钟、每天几段是空转的、主线每件在哪一天、是走过去碰上的还是章末躲不过的，
// 第一个钟头里过到了几岁、遇到了几件事。
import assert from "node:assert/strict";
import { readFileSync, writeFileSync } from "node:fs";
import { G, C, J, fakeNakama, room, logger } from "../server/test/harness.mjs";

const args = process.argv.slice(2);
const LIVES = Number(args.find((a) => /^\d+$/.test(a)) || 3);
const SEED0 = Number((args.find((a) => a.startsWith("--seed=")) || "--seed=1").slice(7));
const LIFE_OUT = (args.find((a) => a.startsWith("--life=")) || "").slice(7); // 走到结局的那份 life，给 tools/shots/scroll.gd 画长卷
const FROM = (args.find((a) => a.startsWith("--from=")) || "").slice(7); // 接着上一世投胎：--life 存下来的那一份（tools/twice.mjs 用它连着走两世）
const JSON_OUT = (args.find((a) => a.startsWith("--json=")) || "").slice(7);
const QUIET = args.includes("--quiet");
const CHECK = args.includes("--check"); // 当测试用：卡住、服务器回错、房间出错、主线没走完、再来一世进不了投胎，就退出码 1
const PERSONA = process.env.PERSONA || "careful";
// 成家和下一代的校准（tools/sprint.mjs --kids）：KIDS=push 二十八岁两个人各有一个孩子、认真的人孩子那道关最近时押孩子；
// KIDS=none 一样有孩子，但从不带孩子（纸带上孩子那道关最近时也顾自己）
const KIDS = process.env.KIDS || "";
const AWAY = (process.env.AWAY || "").split(":").map(Number);
// ONCE=1：正经事一回一回地按（新安装包的默认按法，world.ts 的 worldActOnce），做完一回再按，偶尔换一件；不设就是「做到点」，整段押上
const ONCE = !!process.env.ONCE;
// MENU=1：点位菜单上的每一件都看（协议 8，ACT 带 action）；不设就是只看菜单头一件，和影子、旧安装包一样
const MENU = !!process.env.MENU;
// SNAP=1：每个日子收工时记下两个人纸带上的线（lifeGoal），tools/sprint.mjs 拿它量关口冲刺有没有得拼
const SNAP = !!process.env.SNAP;
const TAPS = !!process.env.TAPS;
const AUTO = Number(process.env.AUTO || (args.includes("--auto") ? 1 : 0));
const HOLD = Number(process.env.HOLD || 0.5); // 挨着、手上没事的时候，一段里伸手去牵 TA 的机会（自己上手玩的时候；docs/DUET.md 第九节）
const TEASE = Number(process.env.TEASE || 0.35); // 挨着、使得了坏的一天里，真去贴一张的机会（docs/PRANK.md）。是假设，不是真人数据
const FOCUS = (process.env.FOCUS || "").split(":");
// LEARN=1：认真的人照着纸带上的提示去学本事（content/skills.yaml）。要点菜单才看得见课，所以和 MENU=1 一起用
const LEARN = !!process.env.LEARN;
function snapGoals(s) {
  return Object.fromEntries(["qing", "mei"].map((r) => {
    const g = s.persons[r].alive ? G("lifeGoal")(s, C, r) : null;
    return [r, { goal: g && { t: g.title, turns: g.turns, lines: g.lines.map((l) => ({ id: l.id, have: l.have, need: l.need })) } }];
  }));
}

const OP = G("OP");
const TICK = 10; // 一秒十跳（main.ts TICK_RATE）
const WALK = 360 * 0.95; // 一秒走多少（world.ts WALK_SPEED，略慢一点，别撞限速）
const SLOTS = ["morning", "am", "pm", "evening", "night"];
const SLOT_ZH = ["早上", "上午", "下午", "傍晚", "晚上"];
/** 真人手速（秒）：定一段干什么、读一件事、读关口、看一天的结算 */
const THINK = { slot: 3, quick: 1.2, event: 4, perChar: 1 / 9, milestone: 12, dayEnd: 3, roll: 8, once: 2, duo: 40,
  // 亲口告诉 TA（docs/TELL.md）：看完自己的分再挑怎么说、走过去、挑怎么接、看纸打开
  tellHow: 9, tellWalk: 3, tellTake: 5, tellRead: 6 };

const actionOf = new Map(C.map.actions.map((a) => [a.id, a]));
const sceneOf = new Map(C.map.scenes.map((s) => [s.id, s]));
const zoneOf = new Map(C.map.zones.map((z) => [z.id, z]));
const evOf = (id) => G("lifeFindEvent")(C, id);
const storyOf = (id) => G("storyFindEvent")(C, id);
// 同一件主线可能在两个人身上各走一遍。日志保留两次，统计进度和通关校验都按章、节去重。
const storyBeatsSeen = (story) => new Set(story.map((x) => x.chapter + "-" + x.beat));
const storyTotal = C.story.chapters.reduce((n, _, i) => n + G("storyBeats")(C, i + 1).length, 0);

let rngState = SEED0 * 7919 + 13;
const rand = () => { rngState = (rngState * 1103515245 + 12345) % 2147483648; return rngState / 2147483648; };
const pick = (list) => list[Math.floor(rand() * list.length)];

// ---------- 走路：出口连成的图上找最近的路（每层地面是一个点，走出口不花时间） ----------

function sceneAt(y) { return C.map.scenes.find((s) => s.index === Math.floor(y / C.map.stride)); }

/** 从 (x, y) 走到 (tx, ty) 的下一步：同一层就直接走；不同层就先走到路上第一个出口。返回 { x, exit } */
function route(s, role, x, y, tx, ty) {
  if (y === ty) return { x: tx, exit: null };
  // Dijkstra：节点是「站在某层地面的某个横坐标」，边是走到出口（横向距离）再瞬移到出口那头
  const dist = new Map([[`${x},${y}`, 0]]);
  const first = new Map([[`${x},${y}`, null]]);
  const todo = [[x, y]];
  const done = new Set();
  let best = null;
  while (todo.length) {
    todo.sort((a, b) => dist.get(`${a[0]},${a[1]}`) - dist.get(`${b[0]},${b[1]}`));
    const [cx, cy] = todo.shift();
    const key = `${cx},${cy}`;
    if (done.has(key)) continue;
    done.add(key);
    const d0 = dist.get(key);
    if (cy === ty) {
      const total = d0 + Math.abs(cx - tx);
      if (!best || total < best.total) best = { total, exit: first.get(key) };
      continue;
    }
    for (const ex of C.map.exits) {
      if (ex.at[1] !== cy) continue;
      if (G("worldSceneLock")(s, C, sceneOf.get(ex.to), role)) continue;
      const nk = `${ex.arrive[0]},${ex.arrive[1]}`;
      // 过桥、坐车要花掉这一段的时间（world.ts 的 worldExit）：按一分钟 40 像素算进路程，能走过去就不绕桥
      const nd = d0 + Math.abs(cx - ex.at[0]) + 40 + (ex.ride || 0) * 40;
      if (!dist.has(nk) || nd < dist.get(nk)) {
        dist.set(nk, nd);
        first.set(nk, first.get(key) || ex);
        todo.push([ex.arrive[0], ex.arrive[1]]);
      }
    }
  }
  if (!best) return null;
  return { x: best.exit.at[0], exit: best.exit };
}

// ---------- 一个「人」 ----------

function makePlayer(role, presence) {
  return {
    role, presence, online: true,
    wait: 0, // 还要「想」多少跳
    plan: null, // { spot, act, why } | { scene, why } | { pass, why }
    planKey: "",
    errors: [],
    tried: new Set(), // 这一天去看过的提示
    moveSeq: 0,
  };
}

/** 该定心思了：定哪样（FOCUS 写死的那样摆得出来就是它；不然六成冲着下一道关最缺的那项，四成看兴致） */
function pickFocus(s, role) {
  const can = G("focusCan")(s, C, role), want = FOCUS[role === "mei" ? FOCUS.length - 1 : 0];
  const fixed = can.find((f) => f.id === want);
  if (fixed) return fixed.id;
  const need = G("worldShadowNeed")(s, C, role), fit = can.find((f) => f.stat === need || (String(need).startsWith("kid_") && f.kind === "kid"));
  return fit && rand() < 0.6 ? fit.id : pick(can).id;
}

/** 这个人现在在哪个点位旁边能做这件事 */
function spotsFor(s, role, test) {
  const out = [];
  for (const sp of C.map.spots) {
    const z = zoneOf.get(sp.zone);
    if (G("birthZoneShut")(s, z, role)) continue;
    if (G("worldSceneLock")(s, C, sceneOf.get(sp.scene), role)) continue;
    if (MENU) {
      // 点位菜单：每一件都看一眼（真人看得见那排小牌子）
      for (const id of sp.actions) {
        const act = G("worldPickAction")(s, C, role, sp, id).act;
        if (!act || act.id !== id || G("worldCanAct")(s, C, role, sp.id, true, id)) continue;
        if (test(act, sp)) out.push({ spot: sp, act });
      }
      continue;
    }
    const act = G("worldPickAction")(s, C, role, sp).act;
    if (!act || G("worldCanAct")(s, C, role, sp.id, true)) continue;
    if (test(act, sp)) out.push({ spot: sp, act });
  }
  return out;
}

/** 离得最近的那个。far 是 pal.ts 的 palReach：过门、坐车都折成路（原来别的图上的只比横坐标，隔三张图也当近的） */
function nearest(list, far) {
  return list.length ? list.reduce((b, o) => (far(...o.spot.at) < far(...b.spot.at) ? o : b)) : null;
}

/** 这一段打算干什么。careful 的人是一个认真玩、照着纸带走的人；casual 的人随便过 */
function decide(s, P, partnerPlan) {
  const role = P.role, w = s.world, p = s.persons[role], a = w.actors[role];
  let reach = null;
  const far = (x, y) => (reach ||= G("palReach")(s, C, role, a))(x, y); // 用到了才量
  const age = G("lifeTimeAt")(s.turn).age;
  // 1. 纸带上的下一件事：在这一段就去那张图
  const ids = [w.fate.mirror, w.fate[role]].filter(Boolean);
  for (const id of ids) {
    const st = storyOf(id);
    if (!st || w.done.includes(id)) continue;
    if (SLOTS.indexOf(st.slot) === w.slot && (PERSONA === "careful" || rand() < 0.6)) {
      if (sceneAt(a.y).id === st.scene) return { pass: true, why: "story-wait", scene: st.scene };
      const sc = sceneOf.get(st.scene);
      const tgt = C.map.spots.find((sp) => sp.scene === st.scene && !zoneOf.get(sp.zone).owner) || { at: [sc.width / 2, sc.floors[sc.floors.length - 1]] };
      return { walkTo: tgt.at, why: "story", scene: st.scene };
    }
  }
  // 2. 日程
  const d = G("worldDutyOpen")(s, C, role);
  if (d && w.slot >= G("worldDutySlots")(d)[0]) {
    const sp = C.map.spots.find((x) => x.id === d.spot);
    return { spot: sp, act: { id: "duty", label: d.label }, why: "duty" };
  }
  // 2.5 地图上飘着的提示（命运今天准备的事，走近了才知道是什么）：认真的人会过去看看，一段只去一回
  if (PERSONA === "careful" || rand() < 0.3) {
    for (const id of [w.fate.mirror, w.fate[role]]) {
      if (!id || w.done.includes(id) || storyOf(id)) continue;
      const fe = evOf(id);
      if (!fe.where || !fe.hint || P.tried.has(id + ":" + w.slot)) continue;
      const z = zoneOf.get(fe.where);
      if (G("birthZoneShut")(s, z, role)) continue;
      if (G("worldSceneLock")(s, C, sceneOf.get(z.scene), role)) continue;
      if (fe.when && !(fe.when[0] < G("SLOTS")[w.slot][1] && fe.when[1] > G("SLOTS")[w.slot][0])) continue;
      P.tried.add(id + ":" + w.slot);
      const sc = sceneOf.get(z.scene);
      return { walkTo: [z.span[0] + (z.span[1] - z.span[0]) / 2, sc.floors[z.floor]], why: "hint", scene: z.id, linger: true };
    }
  }
  // 3. 过日子
  const quick = (id) => nearest(spotsFor(s, role, (act) => act.id === id), far);
  if (p.needs.hunger < 45) { const o = quick("eat") || quick("eat_out"); if (o) return { ...o, why: "eat", quick: true }; }
  // 本事（LEARN=1，要和 MENU=1 一起用，docs/SKILLS.md）：纸带上哪条还没够着的线写着「有驾照的低 4 分」，认真的人就去学。
  // 上到一半的先上完（哪怕眼前这道关用不上它了）；都没上的挑离得最近的那条线上挪得最多的那样。
  // 夜班的课在晚上那一段：排在「晚上就睡」前头，真人也是下了班去上课、回来再睡
  if (LEARN && PERSONA === "careful" && p.needs.energy >= 15) {
    const gl0 = G("lifeGoal")(s, C, role);
    const hints = [];
    for (const id in p.learn || {}) if (p.learn[id] > 0) hints.push({ id, n: p.learn[id], gap: 0, d: 0 });
    for (const l of (gl0 && gl0.lines) || []) if (!l.ok) for (const h of l.sk || []) if (!hints.some((x) => x.id === h.id)) hints.push({ ...h, gap: (l.need - l.have) / Math.max(1, l.need) });
    hints.sort((x, y) => (y.n > 0) - (x.n > 0) || x.gap - y.gap || x.d - y.d);
    // 眼前这道关没什么可学的：照课的按钮上写的往后看（skills.use），挑后头挪得最多的那样先学着
    const use = G("skillView")(s, C, role).use || {};
    for (const id of Object.keys(use).sort((x, y) => use[x][1] - use[y][1])) if (!hints.some((x) => x.id === id)) hints.push({ id, n: 0, d: use[id][1], gap: 1 });
    if (process.env.DEBUG_LEARN && age >= 18) console.error(role, age, w.slot, gl0 && gl0.id, hints.map((h) => h.id + (h.d || "") + " " + h.n).join(","), "|", spotsFor(s, role, (act) => !!act.learns).map((o) => o.act.id).join(","), "$" + Math.round(p.money));
    for (const h of hints) {
      const cls = spotsFor(s, role, (act) => act.learns === h.id);
      if (cls.length && rand() < 0.85) return { ...nearest(cls, far), why: "learn:" + h.id };
    }
  }
  // 纸带上写着今天傍晚、夜里还有一件主线：认真的人省着点劲，别白天把自己累趴下，也别睡到半道睡过去
  const later = PERSONA === "careful" ? Math.max(-1, ...ids.map((id) => (storyOf(id) && !w.done.includes(id) ? SLOTS.indexOf(storyOf(id).slot) : -1))) - w.slot : 0;
  if (later <= 0 && (w.slot === 4 || (p.needs.energy < 15 && !process.env.NIGHT_ONLY))) {
    const o = nearest(spotsFor(s, role, (act) => act.sleep), far);
    if (o) return { ...o, why: "sleep" };
  }
  // 4. 空下来的时间
  const spare = later > 0 ? (p.needs.energy - 20) / later : Infinity;
  const free = spotsFor(s, role, (act) => !act.duty && !act.sleep && !act.quick && act.money >= -Math.max(0, p.money) && -(act.needs.energy || 0) <= spare);
  if (!free.length) return { pass: true, why: "nothing" };
  if (PERSONA === "casual" && rand() < 0.35) return { pass: true, why: "lazy" };
  // 对门定了的事，能一起就一起（真人会看对门的牌子）
  if (partnerPlan && partnerPlan.spot && !partnerPlan.quick) {
    const same = free.find((o) => o.act.id === partnerPlan.act.id && (o.spot.id === partnerPlan.spot.id || !zoneOf.get(o.spot.zone).owner));
    if (same && (PERSONA === "careful" ? rand() < 0.8 : rand() < 0.4)) return { ...same, why: "together" };
  }
  if (PERSONA === "casual") return { ...pick(free), why: "random" };
  // 纸带上还没够着的最低那条线看亲近（退休、七十）：认真的人去找对门一块儿做事（真人会约）
  const gl = G("lifeGoal")(s, C, role);
  const low = gl && gl.lines.filter((l) => !l.ok).sort((x, y) => (x.need - x.have) / Math.max(1, x.need) - (y.need - y.have) / Math.max(1, y.need))[0]; // 和纸带一个算法（goal_panel.target_line）：差得最少的那条
  if (low && low.by === "亲近") {
    const tog = free.filter((o) => o.act.together && !w.done.includes("together:" + o.act.id)); // 同一件事搭伴一天只算一回，换着做
    if (tog.length && rand() < 0.75) return { ...(partnerPlan && tog.find((o) => o.act.id === partnerPlan.act?.id)) || nearest(tog, far), why: "together" };
  }
  // 看积蓄的线（安家、四十五、退休、七十）：挑挣钱最多的活儿
  if (low && low.by === "积蓄") {
    const earn = free.filter((o) => o.act.money > 0).sort((x, y) => y.act.money - x.act.money);
    if (earn.length && rand() < 0.75) return { ...earn[0], why: "earn" };
  }
  // 认真的人：心情差了先玩，不然朝下一个关口使劲（心智/体魄/魅力里最弱的那项），偶尔换换花样
  if (p.needs.mood < 40) {
    const fun = free.filter((o) => (o.act.needs.mood || 0) >= 8);
    if (fun.length) return { ...nearest(fun, far), why: "fun" };
  }
  // 盯着纸带上那条线练（和影子一个算法：还没够着的线里最低的那条，都够着了就最高的那条）。
  // 原来读的 goal.stat 在 GoalView 上不存在，「认真的人」其实是三项轮着练（11-11 玩法总把关查出来的）
  let want = G("worldShadowNeed")(s, C, role) || ["mind", "body", "charm"][s.turn % 3];
  if (KIDS === "none" && want.startsWith("kid_")) want = ["mind", "charm"][s.turn % 2]; // 不押孩子：顾自己的四十五（心智和魅力）
  // 孩子的关口是纸带上最近的那道（kid_mind 这样的键）：认真的人带孩子去长那一项（docs/FAMILY.md）
  const by = (act) => (want.startsWith("kid_") ? (act.kid && act.kid[want.slice(4)]) || 0 : act.stats[want] || 0);
  const grow = free.filter((o) => by(o.act) > 0).sort((x, y) => by(y.act) - by(x.act) || far(...x.spot.at) - far(...y.spot.at));
  if (grow.length && rand() < 0.75) return { ...grow[0], why: "grow:" + want };
  // 换换花样：十回有九回在近处换（人不会为了解闷每回都横穿半个城），和电脑扮的 TA 一个算法
  return { ...pick(rand() < G("PAL_ROAM") ? free : G("palClose")(free, far)), why: "variety" };
}

// ---------- 一世 ----------

/** 自己支配的工夫都花在哪几样事上 */
function countActs(into, ch, segs) {
  for (const r of ["qing", "mei"]) for (const g of segs[r] || []) {
    const act = C.map.actions.find((a) => a.id === g.a);
    if (!act || act.duty || act.sleep || act.quick) continue;
    const of = ((into[ch] = into[ch] || { qing: {}, mei: {} })[r]);
    of[g.l] = (of[g.l] || 0) + g.t - g.f;
  }
}

/** 花样：做得最多的那一样占几成（高了就是天天干同一件事） */
function actsLine(by) {
  if (!by) return "";
  return "；最常做的 " + ["qing", "mei"].map((r) => {
    const list = Object.entries(by[r]).sort((a, b) => b[1] - a[1]), sum = list.reduce((n, x) => n + x[1], 0);
    return sum ? `${list[0][0]} ${Math.round((list[0][1] / sum) * 100)}%（共 ${list.length} 样）` : "—";
  }).join("，");
}

function playLife(seed) {
  rngState = seed * 7919 + 13;
  // 服务器里还有几处直接掷 Math.random（生在哪个年代、哪户人家的那颗种子，rpc.ts rpcLifelineJoin）：
  // 一并按这一世的种子来，不然同一个 --seed 两回跑出来不是同一辈子，红了也没法照着重放
  let birth = (seed * 2654435761 + 97) >>> 0 || 1;
  Math.random = () => { birth = (Math.imul(birth, 1664525) + 1013904223) >>> 0; return birth / 4294967296; };
  const env = fakeNakama();
  const qa = { userId: "u-qing", sessionId: "s-qing", username: "qing" };
  const ma = { userId: "u-mei", sessionId: "s-mei", username: "mei" };
  const made = env.rpc("rpcLifelineCreate", qa.userId, { name: "小青" });
  env.rpc("rpcLifelineJoin", ma.userId, { code: made.code, name: "小梅" });
  const open = env.rpc("rpcLifelineOpen", qa.userId, { lifelineId: made.lifelineId });
  const R = room(env.nk, open.matchId);
  R.join([qa, ma]);
  if (FROM) R.state.record.life = G("legacyRebirth")(JSON.parse(readFileSync(FROM, "utf8")), C);
  R.state.record.life.rng = seed >>> 0 || 1; // 每一世不同的种子，可复现
  const players = { qing: makePlayer("qing", qa), mei: makePlayer("mei", ma) };

  const rep = {
    seed, persona: PERSONA, ticks: 0, stroll: { t: 0, same: 0, near: 0, solo: 0, duo: 0 }, pull: { offered: 0 }, pullSeen: [], days: [], story: [], noWay: new Set(), errors: {}, stalls: [], stuck: [], events: { story: 0, milestone: 0, mirror: 0, solo: 0, check: 0 },
    firstHour: null, beats: [], tells: [], gapMax: { sec: 0 }, gaps: [], hintMismatch: [], chapters: {}, together: 0, forced: 0, end: null, families: {},
  };
  const seconds = () => rep.ticks / TICK;
  rep.kids = {};
  rep.marks = {};
  rep.acts = {}; // 花样：{ 章: { qing: { 事: 分钟 }, mei } }，不算上学上班、睡觉
  rep.time = {};
  // 手上按了几下。消息是客户端一下一下按出来的，照着消息数；关卡片、翻收工页不发消息，单记
  const newTaps = () => ({ qing: {}, mei: {} });
  let taps = newTaps(), lastAct = {}, lastWalk = {};
  const tap = (role, kind) => { taps[role][kind] = (taps[role][kind] || 0) + 1; };
  const countTaps = (msgs, L) => {
    const w = L && L.world;
    for (const m of msgs) {
      const role = m.sender.userId === qa.userId ? "qing" : "mei";
      const body = JSON.parse(Buffer.from(m.data).toString());
      if (m.opCode === OP.MOVE) {
        // 摇杆推一回、地上点一下算一下：站住了再走、换了图再走是新的一下
        if (!lastWalk[role] || rep.ticks - lastWalk[role] > 5) tap(role, "walk");
        lastWalk[role] = rep.ticks;
      } else if (m.opCode === OP.WALK) { if (!body.ready) tap(role, body.go ? "exit" : "hold"); lastWalk[role] = 0;
      } else if (m.opCode === OP.EXIT) { tap(role, "exit"); lastWalk[role] = 0; }
      else if (m.opCode === OP.PASS) tap(role, "pass");
      // 日子自己走的时候，平常事的结果卡和收工页看够了自己翻，不用按；关口揭晓还是自己合上
      else if (m.opCode === OP.CHOOSE) { tap(role, w.event.kind === "milestone" ? "gate" : "event"); if (!AUTO || w.event.kind === "milestone") tap(role, "close"); }
      else if (m.opCode === OP.ACT) {
        const sp = C.map.spots.find((x) => x.id === body.spot);
        const act = G("worldPickAction")(L, C, role, sp, body.action).act;
        const key = L.turn + ":" + w.slot + ":" + body.spot + ":" + (act && act.id);
        tap(role, !act ? "do" : act.duty ? "duty" : act.sleep ? "sleep" : act.quick ? "quick" : lastAct[role] === key ? "again" : "do");
        lastAct[role] = key;
      } else if (m.opCode === (OP.HABIT || -1) || m.opCode === (OP.PROMISE || -1) || (m.opCode === OP.FOCUS && body.id)) tap(role, "pick");
      else if (m.opCode === OP.FOCUS && body.mine) tap(role, "mine");
      else if (m.opCode === OP.FOCUS && body.join) tap(role, "join");
    }
  };
  // 使坏（server/src/room_prank.ts）：外号起一个、认一个；挨着的时候贴一张；街坊说了半句，一半时候摸摸后背。
  // 掷的是自己的数，不搅乱上面那一串；画一张的工夫没算进时间里
  let luck = (seed * 48271) % 2147483647 || 1;
  const dice = () => (luck = (luck * 48271) % 2147483647) / 2147483647;
  const mood = { qing: {}, mei: {} };
  rep.prank = { can: { qing: [], mei: [] }, heard: 0, called: [] };
  const pranks = (L) => {
    const out = [];
    if (!C.prank || !L || L.phase !== "life" || !L.world || rep.ticks % 5) return out;
    for (const P of Object.values(players)) {
      const r = P.role, st = mood[r], day = L.turn;
      if (!P.online || !L.persons[r].alive) continue;
      const v = G("nickView")(L, C, r), todo = v && (v.answer ? "answer" : v.ask);
      if (!todo) st.nick = null;
      else if (st.nick === undefined || st.nick === null) st.nick = rep.ticks + 60;
      else if (rep.ticks >= st.nick) { st.nick = null; out.push(R.msg(P.presence, OP.NICK, v.answer ? { yes: v.theirs.last || dice() < 0.7 } : { n: todo === "still" ? null : v.list.filter((x) => !v.mine || x !== v.mine.n)[Math.floor(dice() * 5)] })); }
      const free = !G("backRefuse")(L, C, r) && !!(L.back && L.back.free && L.back.free[r]);
      if (!G("backRefuse")(L, C, r)) {
        if (rep.prank.can[r].at(-1) !== day) rep.prank.can[r].push(day);
        if (st.day !== day) { st.day = day; if (dice() < (free ? 0.8 : TEASE)) out.push(R.msg(P.presence, OP.BACK, { ink: C.prank.back.draws[0].ink })); }
      }
      if (st.feel) { st.feel = false; if (!L.world.event && dice() < 0.5) out.push(R.msg(P.presence, OP.BACK, { feel: true })); }
    }
    return out;
  };
  const prankHear = (m) => {
    if (m.op === OP.BACK && m.data.say !== undefined && m.to) { const P = Object.values(players).find((x) => m.to.includes(x.presence.sessionId)); if (P && P.role === m.data.who) { mood[P.role].feel = true; rep.prank.heard++; } }
    const L = R.life();
    // 重场戏里喊外号：一件事记一回（两块屏幕各听各的，只记一句），哪件事、几岁
    if (L && L.nick && (m.op === OP.EVENT || m.op === OP.LOG)) for (const e of m.op === OP.EVENT ? [m.data] : m.data.entries || []) {
      const l = ["qing", "mei"].flatMap((r) => (e.drama && e.drama[r]) || []).find((x) => ["qing", "mei"].some((r) => G("nickName")(L, r) && x.t.includes(G("nickName")(L, r))));
      const id = l && (m.op === OP.EVENT ? L.world.event && L.world.event.eventId : e.events.qing || e.events.mei);
      if (l && !rep.prank.called.some((x) => x.id === id && x.turn === L.turn)) rep.prank.called.push({ id, turn: L.turn, age: G("lifeAgeAt")(L.turn), t: l.t });
    }
  };
  const step = (msgs = []) => {
    const L = R.state.record.life;
    msgs = msgs.concat(pranks(L));
    if (TAPS && msgs.length && L && L.phase === "life") countTaps(msgs, L);
    if (KIDS && L && L.phase === "life" && G("lifeTimeAt")(L.turn).age >= 28 && !L.persons.qing.flags.includes("has_kid")) {
      for (const r of ["qing", "mei"]) G("lifeAddFlags")(L.persons[r], ["has_kid"]);
      G("kidSync")(L, C);
    }
    // 四十五「去争那个位子」、孩子高考那条高线：关口一开就记下够不够得着（不算发挥）
    const pe = L && L.world && L.world.event;
    if (KIDS && pe && (pe.eventId === "m_midlife" || pe.eventId === "mk_gaokao") && !rep.kids[pe.eventId]) {
      const ev = evOf(pe.eventId), line = ev.options.find((o) => o.id === (pe.eventId === "m_midlife" ? "post" : "top"));
      G("lifeKidBind")(L);
      rep.kids[pe.eventId] = {};
      for (const r of pe.roles) rep.kids[pe.eventId][r] = !G("lifeOptionLock")(ev, line, L.persons[r], 0, G("lifePairBond")(L, r));
    }
    R.sent.length = 0;
    if (L && L.phase === "life") {
      // 现实时间花在哪儿：看着一段过去、眼前摆着事、看结果和收工页、走路和站着
      const k = L.world.event ? "event" : L.world.playing ? "play" : Object.values(players).some((P) => P.held) ? "card" : "free";
      rep.time[k] = (rep.time[k] || 0) + 1 / TICK;
    }
    const ok = R.loop(msgs);
    rep.ticks++;
    // 日子自己过的时候，一个定了、另一个在线却半天定不下来：两个人干站着（两边都是自己在过才算；自己走着去的，路远是会让 TA 等）
    const LL = R.life();
    if (AUTO === 1 && LL && LL.phase === "life" && LL.world.wait > 45 && G("roomAutoOn")(R.state, "qing") && G("roomAutoOn")(R.state, "mei")) {
      const k = LL.turn * 5 + LL.world.slot;
      if (!rep.stuck.some((x) => x.k === k)) rep.stuck.push(J({ k, turn: LL.turn, slot: LL.world.slot, walk: R.state.walk, plans: ["qing", "mei"].map((r) => (R.state.autos && R.state.autos[r] && R.state.autos[r].pal.plan) || null) }));
    }
    paces();
    for (const m of R.sent) {
      if (m.op === OP.ERROR) {
        const who = m.to ? Object.values(players).find((P) => m.to.includes(P.presence.sessionId)) : null;
        const key = `${who ? who.role : "all"}: ${m.data.message}`;
        rep.errors[key] = (rep.errors[key] || 0) + 1;
      }
      prankHear(m);
      if (m.op === OP.LOG) for (const e of m.data.entries || []) if (e.type === "together" || e.kind === "together") rep.together++;
    }
    return ok;
  };

  // 两个人离得多近、谁在走路（together.mjs 的下半张表）：只数两个人都活着、日子在过的时候
  const was = { qing: null, mei: null };
  function paces() {
    const L = R.life(), w = L && L.phase === "life" && L.world, st = rep.stroll;
    if (!w || !w.actors.qing || !w.actors.mei || !L.persons.qing.alive || !L.persons.mei.alive) return;
    const p = {};
    for (const r of ["qing", "mei"]) {
      const a = w.actors[r], b = was[r];
      if (b && (a.x !== b.x || a.y !== b.y) && !a.action) b.at = rep.ticks;
      p[r] = { x: a.x, y: a.y, at: b ? b.at : -99 };
      was[r] = p[r];
    }
    const same = Math.floor(p.qing.y / C.map.stride) === Math.floor(p.mei.y / C.map.stride);
    const near = p.qing.y === p.mei.y && Math.abs(p.qing.x - p.mei.x) <= 260;
    const go = ["qing", "mei"].map((r) => rep.ticks - p[r].at < 5); // 走一步停一步的也算在走
    st.t++;
    if (same) st.same++;
    if (near) st.near++;
    if (near && go[0] && go[1]) st.duo++;
    else st.solo += (go[0] + go[1]) / 2;
  }

  const dayTaps = () => {
    if (!TAPS) return {};
    const done = taps;
    for (const r of ["qing", "mei"]) if (!AUTO && Object.keys(done[r]).length) done[r].day = 1; // 收工那一页翻过去
    taps = newTaps();
    return { taps: done };
  };

  // 投胎：两个人各看八秒，梅重抽一次
  for (let i = 0; i < THINK.roll * TICK; i++) step();
  step([R.msg(ma, OP.ROLL, { reroll: true })]);
  for (let i = 0; i < 3 * TICK; i++) step();
  step([R.msg(qa, OP.ROLL, { confirm: true }), R.msg(ma, OP.ROLL, { confirm: true })]);
  const life0 = R.life();
  assert.equal(life0.phase, "life", "两个人都定了应该开始过日子");
  for (const r of ["qing", "mei"]) rep.families[r] = life0.persons[r].familyId + "/" + life0.persons[r].talentId;

  /**
   * 商量着来的一下（server/src/talk.ts）。两个人坐在一块儿：读完卡指一项，说不拢的说两句，一半让、一半猜拳；半句话念给 TA 听，九成对得上。
   * 每一步的工夫是估的：开口商量三到六秒，攥个拳头一到两秒半
   */
  function talkBot(s, pe, P, msgs, beat) {
    const t = pe.talk, r = P.role, you = r === "qing" ? "mei" : "qing", ev = evOf(pe.eventId), f = t.fist;
    const say = (body) => { msgs.push(R.msg(P.presence, OP.TALK, body)); };
    beat.talk = t.kind;
    if (f) { beat.play = true; beat.rounds = f.round; }
    const step = f ? "f" + f.phase + f.round : (t.point[you] || "") + ">" + (t.point[r] || "");
    if (!P.talk || P.talk.step !== step) {
      const first = P.talk && P.talk.step === "" ? P.talk.wait : 0;
      P.talk = { step, wait: first + Math.round((f ? 1 + rand() * 1.5 : t.kind === "half" ? 3 + rand() * 3 : first ? 0 : 3 + rand() * 3) * TICK) };
    }
    P.card = 2 * TICK;
    if (P.talk.wait-- > 0) return;
    P.talk.wait = 5 * TICK;
    if (f) {
      if (f.phase === "hold" && !f.hands[r]) say({ hold: pick(["rock", "cut", "wrap"]), sly: rand() < 0.15 });
      else if (f.phase === "sly" && f.sly === r) say({ hold: ["rock", "cut", "wrap"].find((h) => G("fistBeats")(h, f.hands[you]) > 0) });
      else if (f.phase === "sly" && rand() < 0.5) say({ cry: true });
      return;
    }
    if (t.kind === "half") { if (!t.point[r]) say({ point: rand() < 0.95 ? ev.ways[t.way].key : pick(ev.options).id }); return; }
    if (!t.point[r]) {
      const ok = ev.options.filter((o) => G("talkMay")(s, ev, o.id));
      say({ point: t.point[you] && rand() < 0.4 ? t.point[you] : pick(ok).id });
    } else if (t.point[you] && t.point[you] !== t.point[r]) say(rand() < 0.5 ? { give: true } : { fist: true });
  }

  let lastTurn = -1, dayStart = 0, daySlots = [], lastSlot = -1, slotStart = 0, lastEventAt = 0;
  let curEvent = null, eventSince = 0, dayStory = [], prevEnergy = 0;
  let lastSegs = {}; // 这一天各自做过的事（world.ts 的 segs，翻日子就清）
  let aside = null; // 没轮到的那个人打算说的一句
  if (OP.TELL) step(["qing", "mei"].map((r) => R.msg(players[r].presence, OP.TELL, { hi: true })));
  let tell = null; // 正在说的这一道关：{ row, due }
  let tellRng = seed * 31 + 7; // 自己一串随机数：别挪了别处的
  const tellPick = (list) => { tellRng = (tellRng * 1103515245 + 12345) % 2147483648; return list[Math.floor((tellRng / 2147483648) * list.length)]; };
  const MAX_TICKS = 6 * 3600 * TICK; // 六个钟头还没完就算卡住了
  while (rep.ticks < MAX_TICKS) {
    const s = R.life();
    if (s.phase === "ended") break;
    const w = s.world;
    const t = G("lifeTimeAt")(s.turn);
    if (s.turn === lastTurn && w.segs) lastSegs = w.segs;
    // 新的一天
    if (s.turn !== lastTurn) {
      if (lastTurn >= 0 && lastSlot >= 0) daySlots.push(curSlotRec());
      if (lastTurn >= 0) rep.days.push({ ...(SNAP ? { snap: snapGoals(s) } : {}), ...dayTaps(), turn: lastTurn, endEnergy: prevEnergy, sec: seconds() - dayStart, slots: daySlots, storyMiss: dayStory.filter((id) => !rep.story.some((x) => x.id === id && x.turn === lastTurn)) });
      dayStory = [w.fate.mirror, w.fate.qing, w.fate.mei].filter((id) => id && storyOf(id));
      // 不住一处的人够不着的主线（docs/BIRTH.md 第四节：没有合适的变体，这一件就跳过去），通关检查不算它错过
      const chap = s.persons && G("storyChapterAt")(C, t.age);
      if (chap) G("storyBeatsOf")(s, C, chap).forEach((vs, k) => { if (!vs.length) rep.noWay.add(chap + "-" + (k + 1)); });
      // 过了几个年纪各长成什么样（比较活法用，tools/focus.mjs）
      if ([36, 48, 60, 70].includes(s.turn)) rep.marks[s.turn] = Object.fromEntries(["qing", "mei"].filter((r) => s.persons[r].alive).map((r) => {
        const p = s.persons[r];
        return [r, { mind: p.stats.mind, body: p.stats.body, charm: p.stats.charm, money: p.money, close: s.bond.close, mood: p.needs.mood, energy: p.needs.energy, skills: p.flags.filter((f) => f.startsWith("sk_")).length }];
      }));
      if (lastTurn >= 0) countActs(rep.acts, G("storyChapterAt")(C, G("lifeTimeAt")(lastTurn).age), lastSegs);
      lastSegs = {};
      lastTurn = s.turn; dayStart = seconds(); daySlots = []; lastSlot = -1;
      for (const P of Object.values(players)) { P.wait = THINK.dayEnd * TICK; P.plan = null; P.tried.clear(); P.card = THINK.dayEnd * TICK; P.steer = AUTO === 2 ? Math.floor(rand() * 5) : -1; }
      const ch = G("storyChapterAt")(C, t.age);
      rep.chapters[ch] = rep.chapters[ch] || { sec: 0, days: 0, from: t.age };
      rep.chapters[ch].days++;
      // 掉线：影子替梅过几天
      if (AWAY.length === 2) {
        if (s.turn === AWAY[0] && players.mei.online) { R.leave([ma]); players.mei.online = false; }
        if (s.turn === AWAY[1] && !players.mei.online) { R.join([ma]); players.mei.online = true; }
      }
    }
    if (s.persons.qing.alive) { const aq = w.actors.qing; if (aq && !aq.asleep) prevEnergy = s.persons.qing.needs.energy; }
    if (w.slot !== lastSlot) {
      if (lastSlot >= 0) daySlots.push(curSlotRec());
      lastSlot = w.slot; slotStart = seconds();
      for (const P of Object.values(players)) { P.plan = null; P.wait = Math.max(P.wait, THINK.slot * TICK); }
    }
    function curSlotRec() {
      const ss = R.life();
      return { slot: lastSlot, sec: seconds() - slotStart, did: Object.fromEntries(Object.values(players).map((P) => [P.role, (P.did || "?") + (process.env.DEBUG ? "(" + ["hunger", "energy", "mood", "clean"].map((k) => Math.round(ss.persons[P.role].needs[k])).join("/") + ")" : "")])) };
    }
    // 卡死：一段五分钟还没过去
    if (seconds() - slotStart > 300 && !rep.stalls.some((x) => x.turn === s.turn && x.slot === w.slot)) {
      rep.stalls.push({ turn: s.turn, age: t.age, slot: w.slot, ready: G("worldReadyView")(s), event: w.event && w.event.eventId, actors: JSON.parse(JSON.stringify(w.actors)), plans: Object.fromEntries(Object.values(players).map((P) => [P.role, P.plan && P.plan.why])) });
    }

    const msgs = [];
    // 商量着来（server/src/talk.ts）：认得的安装包进门先说一声
    if (OP.TALK) for (const P of Object.values(players)) { if (!P.online) P.talks = false; else if (!P.talks) { P.talks = true; msgs.push(R.msg(P.presence, OP.TALK, { ready: true })); } }
    // 放榜了：结果压着，各自去说（server/src/tell.ts）
    if (s.tell) {
      const x = s.tell, now = G("tellNow")(x);
      if (!tell) { tell = { row: { id: x.event, turn: s.turn, age: t.age, roles: [...x.roles], far: x.place === "far", ok: { ...x.ok }, line: [], sec: 0 }, due: THINK.tellHow * TICK }; rep.tells.push(tell.row); }
      tell.row.sec += 1 / TICK;
      if (tell.due-- <= 0) {
        for (const r of x.roles) if (!G("tellPicked")(x, r) && players[r].online) msgs.push(R.msg(players[r].presence, OP.TELL, { how: tellPick(G("tellHows")(C, x, r)).id }));
        if (now && !msgs.length) {
          const h = G("tellHowOf")(C, G("tellPicked")(x, now)), to = now === "qing" ? "mei" : "qing", take = tellPick(G("tellTakes")(x, h));
          if (players[to].online) msgs.push(R.msg(players[to].presence, OP.TELL, { take }));
          tell.row.line.push([now, h.id, take]);
          tell.due = (THINK.tellRead + THINK.tellTake) * TICK;
        } else tell.due = (THINK.tellWalk + THINK.tellTake) * TICK;
      }
      step(msgs);
      if (!R.life().tell) { for (const P of Object.values(players)) P.wait = Math.max(P.wait, THINK.tellRead * TICK); tell = null; }
      continue;
    }
    // 事件
    if (w.event) {
      const pe = w.event;
      // 认事件用键不用对象：房间每一跳交回来的是新的一份（store.ts roomPlain）
      const peKey = pe.eventId + "@" + s.turn + ":" + w.slot + ":" + pe.roles.join(",");
      if (curEvent !== peKey) {
        curEvent = peKey; eventSince = seconds();
        // 两个人一起经历的事占几成，照着这张单子数（tools/together.mjs）
        rep.beats.push({ id: pe.eventId, kind: pe.kind, story: !!storyOf(pe.eventId), roles: [...pe.roles], alive: ["qing", "mei"].filter((r) => s.persons[r].alive).length, turn: s.turn, age: t.age, at: Math.round(seconds()), sec: 0 });
        const ev = evOf(pe.eventId);
        const st = storyOf(pe.eventId);
        const kind = pe.kind === "milestone" ? "milestone" : st ? "story" : pe.kind;
        rep.events[kind] = (rep.events[kind] || 0) + 1;
        const gap = seconds() - lastEventAt;
        if (gap > rep.gapMax.sec) rep.gapMax = { sec: Math.round(gap), turn: s.turn, age: t.age };
        if (gap > 180) rep.gaps.push({ sec: Math.round(gap), age: t.age });
        lastEventAt = seconds();
        if (st) {
          const forced = !!pe.forced; // 硬塞的：被叫醒、撤下手上的事、被挪过去（人本来就在那儿的躲不过的不算）
          if (forced) rep.forced++;
          rep.story.push({ id: pe.eventId, chapter: st.chapter, beat: st.beat, turn: s.turn, age: t.age, slot: SLOT_ZH[w.slot], want: SLOT_ZH[SLOTS.indexOf(st.slot)], forced, atSec: Math.round(seconds()) });
        }
        const len = (ev.text || "").length + (ev.options || []).reduce((n, o) => n + (o.text || "").length, 0);
        for (const r of pe.roles) players[r].wait = Math.round((pe.kind === "milestone" ? THINK.milestone : THINK.event + len * THINK.perChar) * TICK);
        // 两个人动手的（一二三、双人戏）：机器人不会画也不会数，照真人演一场的工夫等着，再把手交给服务器
        if (ev.duo) for (const r of pe.roles) players[r].wait += THINK.duo * TICK;
        rep.beats[rep.beats.length - 1].play = !!(ev.duo || ev.tandem || ev.talk === "fist");
        if (pe.talk) for (const r of pe.roles) players[r].talk = { step: "", wait: players[r].wait };
        // 插一手（server/src/aside.ts）：没轮到的那个人读得和本人一样快，多半想得出一句；比本人慢了就没说上。认真的人八成开口，随便的四成
        const by = G("asideWho")(s, C, pe);
        aside = by && players[by].online && rand() < (PERSONA === "careful" ? 0.8 : 0.4) ? { by, wait: Math.round((THINK.event / 2 + len * THINK.perChar + rand() * 4) * TICK) } : null;
      }
      if (aside && aside.wait-- <= 0) {
        const can = evOf(pe.eventId).options.filter((o) => !o.requires && !o.cost);
        const grab = rand() < 0.1 && G("asideMayGrab")(s, aside.by);
        if (can.length) {
          msgs.push(R.msg(players[aside.by].presence, OP.ASIDE, { [grab ? "grab" : "say"]: pick(can).id }));
          rep.beats[rep.beats.length - 1].hand = true;
          players[pe.roles[0]].wait += TICK; // 看见了，愣一下
        }
        aside = null;
      }
      if (pe.talk) for (const r of pe.roles) if (players[r].online) talkBot(s, pe, players[r], msgs, rep.beats[rep.beats.length - 1]);
      for (const r of pe.roles) {
        const P = players[r];
        if (!P.online || pe.choices[r] || pe.talk) continue;
        if (P.wait > 0) { P.wait--; continue; }
        const ev = evOf(pe.eventId);
        const locks = (G("lifeMilestoneLocks")(s, C) || {})[r] || {};
        const my = s.persons[r];
        const ok = ev.options.filter((o) => {
          if (locks[o.id]) return false;
          const rq = o.requires || {};
          if (rq.flags && !rq.flags.every((f) => my.flags.includes(f))) return false;
          if (rq.notFlags && rq.notFlags.some((f) => my.flags.includes(f))) return false;
          if (o.cost && my.money < (ev.kind === "milestone" ? G("lifeOptionCost")(ev, o, my) : o.cost)) return false; // 年代挪了积蓄线，要掏的钱跟着挪
          return true;
        });
        // 关口上拉一把（server/src/pull.ts）：认真的两个人商量着选——差几分的那个走要人拉的路，拉得动的那个陪着走
        const pulls = pe.kind === "milestone" ? G("lifeMilestonePulls")(s, C) : null;
        const mine = pulls && pulls[r] ? Object.keys(pulls[r]) : [];
        const theirs = pulls && pulls[r === "qing" ? "mei" : "qing"] ? Object.keys(pulls[r === "qing" ? "mei" : "qing"]) : [];
        if (pulls && !rep.pullSeen.includes(s.turn)) { rep.pullSeen.push(s.turn); rep.pull.offered++; }
        let o = null;
        if (PERSONA === "careful" && mine.length) o = ev.options.find((x) => x.id === mine[0]);
        else if (PERSONA === "careful" && theirs.length) o = ev.options.find((x) => x.id === theirs[0]);
        if (pe.aside && rand() < 0.5) o = ok.find((x) => x.id === pe.aside.id) || null; // TA 指了一项：一半时候听
        // 默契事件：认真的两个人六成选到一块儿（先选第一个能选的）
        if (!o) o = PERSONA === "careful" && rand() < 0.6 ? ok[0] : pick(ok.length ? ok : ev.options);
        msgs.push(R.msg(P.presence, OP.CHOOSE, { optionId: o.id }));
        P.wait = 2 * TICK; // 看结算
        P.card = P.wait;
      }
      if (seconds() - eventSince > 120 && !rep.stalls.some((x) => x.event === pe.eventId && x.turn === s.turn)) {
        rep.stalls.push({ turn: s.turn, age: t.age, slot: w.slot, event: pe.eventId, roles: pe.roles, choices: { ...pe.choices }, why: "event stuck" });
      }
      rep.beats[rep.beats.length - 1].sec += 1 / TICK;
      step(msgs);
      continue;
    }
    curEvent = null;
    if (w.playing) { if (AUTO) for (const P of Object.values(players)) if (w.actors[P.role] && w.actors[P.role].action) P.did = w.actors[P.role].action; step(); continue; }

    for (const P of Object.values(players)) {
      const r = P.role, a = w.actors[r];
      if (!P.online || !a || !s.persons[r].alive) continue;
      if (AUTO) {
        // 正看着结果、收工页：日子先别走
        if (P.card > 0) { if (!P.held) msgs.push(R.msg(P.presence, OP.FOCUS, { hold: true })); P.held = true; P.card--; continue; }
        if (P.held) { msgs.push(R.msg(P.presence, OP.FOCUS, { hold: false })); P.held = false; continue; }
        if (G("focusDue")(s, C, r)) {
          P.look = P.look === undefined ? THINK.milestone * TICK : P.look - 1; // 几张卡摆着，看一会儿
          if (P.look > 0) continue;
          delete P.look;
          msgs.push(R.msg(P.presence, OP.FOCUS, { id: pickFocus(s, r) }));
          continue;
        }
        if (G("roomAutoOn")(R.state, r)) {
          P.did = a.action || "auto";
          // 岔口：TA 在做别的，过不过去？一半时候过去
          const ask = G("roomAsk")(R.state, r);
          if (ask && P.asked !== ask.n && ask.left <= 3) { P.asked = ask.n; if (rand() < 0.5) msgs.push(R.msg(P.presence, OP.FOCUS, { join: true })); }
          if (w.slot !== P.steer) continue;
          msgs.push(R.msg(P.presence, OP.FOCUS, { mine: true }));
          P.steer = -1; P.plan = null; P.wait = THINK.slot * TICK;
          continue;
        }
      }
      if (G("worldReady")(s, r)) continue;
      // 一起走（room_walk.ts）：牵着的时候跟着的那个不用推；挨着、手上又没事，一段里有 HOLD 这么大的机会伸手去牵
      if (OP.WALK) {
        const wk = G("walkView")(R.state);
        if (!P.walks) { P.walks = true; msgs.push(R.msg(P.presence, OP.WALK, { ready: true })); }
        if (wk.led === r) { P.plan = null; P.did = "牵着走"; continue; }
        const key = s.turn + ":" + w.slot;
        if (!wk.lead && P.held1 !== key && !msgs.length && !G("walkRefuse")(R.state)) { // msgs 空着：TA 这一拍没动，别伸手扑个空
          P.held1 = key; if (rand() < HOLD) { msgs.push(R.msg(P.presence, OP.WALK, { hold: true })); P.wait = 3; continue; } }
      }
      if (P.wait > 0) { P.wait--; continue; }
      if (!P.plan) {
        const other = players[r === "qing" ? "mei" : "qing"];
        P.plan = decide(s, P, other.plan);
        P.did = P.plan.why;
      }
      const plan = P.plan;
      // 先走到地方
      const target = plan.spot ? plan.spot.at : plan.walkTo;
      if (target) {
        const rt = route(s, r, a.x, a.y, target[0], target[1]);
        // 一个人赶路：TA 跟前（点牌子）、该去的地方（班上、主线、提示、床）在界面上点得到，点一下就到；自己溜达着找事做的照样走着去
        if (OP.WALK && rt && rt.exit && !plan.went && !G("walkView")(R.state).lead && ["duty", "story", "hint", "sleep", "together"].includes(plan.why)) {
          // 点 TA 的牌子：认识了、TA 那儿进得去才点（TA 在自己家里，我没钥匙的进不去），不然直接去要做事的地方
          const b = w.actors[r === "qing" ? "mei" : "qing"];
          const reach = plan.why === "together" && s.persons[r].flags.includes("p_known") && b && route(s, r, a.x, a.y, b.x, b.y);
          const zone = reach ? "mate" : plan.walkTo && plan.linger ? "zone:" + plan.scene : plan.walkTo ? "scene:" + plan.scene : plan.spot.id;
          plan.went = true;
          msgs.push(R.msg(P.presence, OP.WALK, { go: zone, seq: P.moveSeq }));
          P.wait = 3;
          continue;
        }
        if (!rt) { if (process.env.DEBUG) console.log("no-route", r, t.age, w.slot, plan.why, plan.spot ? plan.spot.id : plan.scene); P.plan = { pass: true, why: "no-route:" + (plan.spot ? plan.spot.id : plan.scene) }; P.did = P.plan.why; continue; }
        if (Math.abs(a.x - rt.x) > 4) {
          const nx = a.x + Math.sign(rt.x - a.x) * Math.min(WALK / TICK, Math.abs(rt.x - a.x));
          msgs.push(R.msg(P.presence, OP.MOVE, { x: nx, y: a.y, seq: ++P.moveSeq }));
          continue;
        }
        if (rt.exit) { msgs.push(R.msg(P.presence, OP.EXIT, { exit: rt.exit.id, seq: P.moveSeq })); P.wait = 3; continue; }
        // 走到了
        if (plan.walkTo && plan.linger) { P.plan = null; P.wait = 3 * TICK; continue; } // 站一会儿，没事就接着干别的
        if (plan.walkTo) { P.plan = { pass: true, why: plan.why + "-arrived" }; P.wait = 5; continue; }
        // 客户端在按钮上写着做不了的原因（比如过了两趟桥，「路上把这一段花掉了」），真人不会再按：这一段歇着
        // 按过一回、还想接着按的也先看一眼：点位默认换成了顺手的那件（买早点），做完就是灰的
        if ((!plan.sent || !ONCE) && G("worldCanAct")(s, C, r, plan.spot.id, false, MENU && plan.act ? plan.act.id : undefined)) { P.plan = { pass: true, why: plan.why + "-greyed" }; P.did = P.plan.why; continue; }
        if (ONCE && plan.sent && !plan.quick) {
          // 一回做完了（did 的序号变了）：看一眼结果、钟拨过去，再按一回；三成的时候换一件事
          if (((a.did && a.did.n) || 0) > plan.didN) { P.plan = rand() < 0.3 ? null : { ...plan, sent: false }; P.wait = Math.round(THINK.once * TICK); continue; }
          P.plan = { pass: true, why: plan.why + "-failed" }; P.did = P.plan.why; continue;
        }
        const body = ONCE ? { spot: plan.spot.id, once: true } : { spot: plan.spot.id };
        if (MENU && plan.act) body.action = plan.act.id;
        msgs.push(R.msg(P.presence, OP.ACT, body));
        if (plan.quick) { P.plan = null; P.wait = THINK.quick * TICK; } else { P.wait = 5; P.plan = { ...plan, sent: true, didN: (a.did && a.did.n) || 0 }; }
        if (plan.sent && !ONCE) { P.plan = { pass: true, why: plan.why + "-failed" }; } // 做不了：歇着
        continue;
      }
      if (plan.pass) { msgs.push(R.msg(P.presence, OP.PASS, {})); P.wait = 5; }
    }
    if (!step(msgs)) { rep.end = { error: "room closed", log: logger.lines.slice(-5) }; break; }
    // 第一个钟头
    if (!rep.firstHour && seconds() >= 3600) {
      const st = R.life();
      rep.firstHour = { age: G("lifeTimeAt")(st.turn).label, turn: st.turn, story: storyBeatsSeen(rep.story).size, events: { ...rep.events } };
    }
  }
  const s = R.life();
  if (lastTurn >= 0) rep.days.push({ ...(SNAP ? { snap: snapGoals(s) } : {}), ...dayTaps(), turn: lastTurn, sec: seconds() - dayStart, slots: daySlots });
  rep.skills = s.persons ? Object.fromEntries(["qing", "mei"].map((r) => [r, s.persons[r].flags.filter((f) => f.startsWith("sk_"))])) : {};
  if (LIFE_OUT) writeFileSync(LIFE_OUT, JSON.stringify(s));
  rep.end = rep.end || { phase: s.phase, died: s.persons && Object.fromEntries(["qing", "mei"].map((r) => [r, s.persons[r].diedAtAge])), ending: s.ending && s.ending.pair, turns: s.turn };
  // 节奏（docs/PACE.md）：同一天里上一张牌放下几秒又弹一张、一口气连着几张、满的日子和空的日子
  rep.pace = { tight: 0, runs: 0, full: 0, empty: 0 };
  {
    let run = 1;
    const perDay = {};
    rep.beats.forEach((b, k) => {
      perDay[b.turn] = (perDay[b.turn] || 0) + 1;
      const was = rep.beats[k - 1];
      const gap = was && was.turn === b.turn ? b.at - was.at - was.sec : Infinity;
      if (gap < 4) rep.pace.tight++;
      run = gap < 8 ? run + 1 : 1;
      if (run === 3) rep.pace.runs++;
    });
    for (const d of rep.days) { const n = perDay[d.turn] || 0; if (!n) rep.pace.empty++; if (n >= 5) rep.pace.full++; }
  }
  // 章耗时
  for (const d of rep.days) {
    const ch = G("storyChapterAt")(C, G("lifeTimeAt")(d.turn).age);
    rep.chapters[ch].sec += d.sec;
  }
  rep.misses = rep.days.filter((d) => d.storyMiss && d.storyMiss.length).map((d) => ({ turn: d.turn, age: G("lifeTimeAt")(d.turn).label, miss: d.storyMiss.map((id) => id + "@" + storyOf(id).slot + "/" + storyOf(id).scene + "/" + storyOf(id).kind), slots: d.slots.map((x) => SLOT_ZH[x.slot] + ":" + x.did.qing + "|" + x.did.mei).join("  ") }));
  rep.faults = logger.lines.filter((l) => l[0] === "error").map((l) => l[1]).slice(0, 10);
  // 两个人的随机事出在哪张图上（主线不算）：看写好的相遇有没有人碰得上
  rep.meets = {};
  for (const e of s.log || []) {
    if (e.kind !== "mirror" || storyOf(e.events.qing)) continue;
    const where = evOf(e.events.qing).where;
    const at = where ? sceneOf.get(zoneOf.get(where).scene).name : "不挑地方";
    rep.meets[at] = (rep.meets[at] || 0) + 1;
  }
  // 每道关两个人的分（比较按法、调数时看成长总量有没有跑偏）
  const pts = (x) => (x && (!x.unit || x.unit === "分") ? x.score : null); // 安家那种按钱算的关不混进分里
  rep.gates = (s.log || []).filter((e) => e.kind === "milestone" && e.results).map((e) => ({ age: e.age, qing: pts(e.results.qing), mei: pts(e.results.mei), gate: e.gate || null }));
  rep.pull.pulled = rep.gates.filter((g) => g.gate && (g.gate.pull || g.gate.pay)).length;
  rep.pull.missed = rep.gates.filter((g) => g.gate && g.gate.miss).length;
  rep.pull.reunion = rep.gates.filter((g) => g.gate && g.gate.reunion).length;
  rep.log = (s.log || []).map((e) => ({ kind: e.kind, act: e.act, text: e.kind === "together" ? e.text : undefined, turn: e.turn, age: e.age, events: e.events, resonance: e.resonance, shadow: e.shadow, tandem: e.tandem, waited: e.waited, wish: e.wish, back: e.back && { by: e.back.by, how: e.back.how, place: e.back.place, rev: e.back.rev }, nick: e.nick }));
  rep.pull.pairGates = (s.log || []).filter((e) => e.kind === "milestone" && e.results && e.results.qing && e.results.mei).length;
  delete rep.pullSeen;
  // 「再来一世」：两个人都点，换成新的一世的投胎
  if (s.phase === "ended") {
    step([R.msg(qa, OP.AGAIN, { yes: true }), R.msg(ma, OP.AGAIN, { yes: true })]);
    step();
    rep.again = R.life().phase;
  }
  return rep;
}

// ---------- 报告 ----------

const fmt = (sec) => `${Math.floor(sec / 60)}′${String(Math.round(sec % 60)).padStart(2, "0")}″`;
const all = [];
for (let i = 0; i < LIVES; i++) {
  const t0 = Date.now();
  const rep = playLife(SEED0 + i);
  rep.wall = (Date.now() - t0) / 1000;
  all.push(rep);
  if (QUIET) continue;
  const total = rep.ticks / TICK;
  console.log(`\n=== 第 ${i + 1} 世（seed ${rep.seed}，${rep.persona}）：现实 ${fmt(total)}，${rep.days.length} 个日子，结局 ${JSON.stringify(rep.end)}，再来一世 → ${rep.again}`);
  console.log(`  人家：青 ${rep.families.qing}  梅 ${rep.families.mei}`);
  if (LEARN) console.log(`  本事：青 ${(rep.skills.qing || []).join(" ") || "—"}  梅 ${(rep.skills.mei || []).join(" ") || "—"}`);
  console.log(`  事件：${JSON.stringify(rep.events)}  搭伴 ${rep.together} 回  主线 ${storyBeatsSeen(rep.story).size}/${storyTotal} 件（章末硬塞的 ${rep.forced} 件${rep.noWay.size ? `，住处够不着的 ${[...rep.noWay].join("、")}` : ""}）`);
  console.log(`  随机碰上的：${Object.entries(rep.meets || {}).sort((a, b) => b[1] - a[1]).map(([k, n]) => `${k} ${n}`).join("、")}`);
  if (rep.firstHour) console.log(`  第一个钟头：过到 ${rep.firstHour.age}（第 ${rep.firstHour.turn} 个日子），主线 ${rep.firstHour.story} 件，事件 ${JSON.stringify(rep.firstHour.events)}`);
  for (const [ch, v] of Object.entries(rep.chapters)) console.log(`  第 ${ch} 章：${v.days} 个日子，${fmt(v.sec)}（一天 ${fmt(v.sec / v.days)}）${actsLine(rep.acts[ch])}`);
  const idle = rep.days.flatMap((d) => d.slots.flatMap((x) => Object.values(x.did))).reduce((m, k) => { const kk = String(k).split(":")[0]; m[kk] = (m[kk] || 0) + 1; return m; }, {});
  console.log(`  两件事之间最久 ${fmt(rep.gapMax.sec)}（${rep.gapMax.age} 岁）；超过三分钟没事的 ${rep.gaps.length} 回 ${rep.gaps.slice(0, 8).map((g) => g.age + "岁" + fmt(g.sec)).join(" ")}`);
  console.log(`  节奏：不到四秒又弹一张 ${rep.pace.tight} 回，连着三张以上 ${rep.pace.runs} 回；一天五张以上的 ${rep.pace.full} 天，一张没有的 ${rep.pace.empty} 天`);
  const lens = rep.days.map((d) => d.slots.length);
  const hist = [1, 2, 3, 4, 5].map((n) => lens.filter((x) => x === n).length);
  const byStage = {};
  rep.days.forEach((d, i) => { const st = G("lifeTimeAt")(d.turn).stage; (byStage[st] = byStage[st] || []).push(lens[i]); });
  console.log(`  各阶段平均一天几段：${Object.entries(byStage).map(([k, v]) => k + " " + (v.reduce((a, b) => a + b, 0) / v.length).toFixed(1)).join("  ")}`);
  console.log(`  一天过了几段（1~5 段的日子数）：${hist.join(" / ")}；睡前的精力平均 ${Math.round(rep.days.reduce((n, d) => n + (d.endEnergy ?? 0), 0) / rep.days.length)}`);
  console.log(`  每段干了什么：${JSON.stringify(idle)}`);
  for (const st of rep.story) console.log(`    ${st.chapter}-${st.beat} ${st.id.padEnd(18)} ${String(st.age).padStart(2)} 岁 ${st.slot}${st.slot !== st.want ? `（写的是${st.want}）` : ""}${st.forced ? " · 章末硬塞" : ""}  @${fmt(st.atSec)}`);
  if (process.env.DEBUG) for (const m of rep.misses) console.log("  排上了没碰上", m.age, m.miss.join(","), "\n      ", m.slots);
  if (Object.keys(rep.errors).length) console.log(`  服务器回的错：${JSON.stringify(rep.errors)}`);
  if (rep.stalls.length) console.log(`  卡住：${JSON.stringify(rep.stalls).slice(0, 1500)}`);
  if (rep.faults.length) console.log(`  房间报错：${rep.faults.join(" | ")}`);
  console.log(`  （跑了 ${rep.wall.toFixed(1)} 秒）`);
}
if (JSON_OUT) writeFileSync(JSON_OUT, JSON.stringify(all, null, 1));
const avg = all.reduce((n, r) => n + r.ticks / TICK, 0) / all.length;
console.log(`\n${all.length} 世，平均现实 ${fmt(avg)}；卡住 ${all.reduce((n, r) => n + r.stalls.length, 0)} 回，干站着 ${all.reduce((n, r) => n + r.stuck.length, 0)} 回；主线平均 ${(all.reduce((n, r) => n + storyBeatsSeen(r.story).size, 0) / all.length).toFixed(1)}/${storyTotal}`);
if (CHECK) {
  const bad = [];
  for (const r of all) {
    if (r.stalls.length) bad.push(`seed ${r.seed} 卡住 ${r.stalls.length} 回：${JSON.stringify(r.stalls[0]).slice(0, 300)}`);
    if (r.stuck.length) bad.push(`seed ${r.seed} 日子自己过着，两个人干站了 ${r.stuck.length} 回：${JSON.stringify(r.stuck[0]).slice(0, 400)}`);
    if (Object.keys(r.errors).length) bad.push(`seed ${r.seed} 服务器回错：${JSON.stringify(r.errors)}`);
    if (r.faults.length) bad.push(`seed ${r.seed} 房间报错：${r.faults[0]}`);
    if (r.end.phase !== "ended") bad.push(`seed ${r.seed} 没走完：${JSON.stringify(r.end)}`);
    const beats = storyBeatsSeen(r.story);
    // 人走得早，排在那之后的主线（第七章 70 岁傍晚的长椅）本来就过不到：只数两个人里后走的那个还活着时排得上的
    const lastAge = r.end.died ? Math.max(...Object.values(r.end.died)) : 999;
    // 前三章躲不过（must）必须一件不少；成年以后的主线能错过（用户 12-01：不必按主线走），可这个通关玩家奔着主线去，最多错过 1 件（日子自己过的时候 2 件）
    let want = 0, wantMust = 0, gotMust = 0;
    C.story.chapters.forEach((ch, i) => {
      const n = G("storyBeats")(C, i + 1).length;
      for (let k = 0; k < n; k++) if (G("lifeTimeAt")(G("storyOpenTurn")(C, ch, k, n)).age <= lastAge) {
        if (r.noWay.has(i + 1 + "-" + (k + 1)) && !beats.has(i + 1 + "-" + (k + 1))) continue;
        want++;
        if (ch.must) { wantMust++; if (beats.has(i + 1 + "-" + (k + 1))) gotMust++; }
      }
    });
    if (gotMust < wantMust) bad.push(`seed ${r.seed} 躲不过的主线只走了 ${gotMust}/${wantMust} 件`);
    if (beats.size < want - (AUTO ? 2 : 1)) bad.push(`seed ${r.seed} 主线只走了 ${beats.size}/${want} 件（后走的那个活到 ${lastAge}），错过太多`);
    if (AUTO && r.ticks / TICK > 115 * 60) bad.push(`seed ${r.seed} 一世 ${fmt(r.ticks / TICK)}，太长（docs/PACE.md）`);
    if (AUTO && r.pace.tight > 10) bad.push(`seed ${r.seed} 牌子挨着弹了 ${r.pace.tight} 回（docs/PACE.md）`);
    if (r.again !== "roll") bad.push(`seed ${r.seed} 再来一世没进投胎：${r.again}`);
  }
  if (bad.length) { console.error("✗ 通关：\n  " + bad.join("\n  ")); process.exit(1); }
  console.log(`✓ 通关：${all.length} 世从配对玩到结局再到下一世投胎，没卡住、没报错，前三章主线一件不少、成年以后最多错过 ${AUTO ? 2 : 1} 件`);
}
