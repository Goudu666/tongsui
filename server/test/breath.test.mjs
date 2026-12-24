// 换口气（src/breath.ts，docs/PACE.md）：
//   1) 刚过完一件：两个人的事隔 6 秒，一个人的小事隔 12 秒；一段过完了从头算
//   2) 主线不等；主线就在这一段等着的时候，小事让它
//   3) 满的日子小事少来，有下文的（选了留标记的）、收从前那一笔的，一件不减
import assert from "node:assert/strict";
import { G, C } from "./harness.mjs";

const ON = { qing: true, mei: true };
const ROLES = ["qing", "mei"];
const TURN = (() => { for (let t = 1; t < 90; t++) if (G("lifeTimeAt")(t).age === 8 && !G("lifeMilestoneAt")(C, 8)) return t; return 20; })();

/** 八岁的一个下午，两个人站在一起，手上都没事 */
function noon() {
  const s = G("lifeCreate")(5, C);
  for (const r of ROLES) G("lifeConfirm")(s, C, r, { qing: "青", mei: "梅" });
  s.turn = TURN;
  G("worldStartDay")(s, C);
  const w = s.world;
  w.fate = { mirror: null, qing: null, mei: null };
  w.slot = 2;
  w.minute = G("SLOTS")[2][0];
  w.actors.mei.x = w.actors.qing.x + 40;
  w.actors.mei.y = w.actors.qing.y;
  return s;
}
/** 从刚结完一件起，隔几秒 want 才来；到 max 秒还没来是 null */
function after(s, max = 20) {
  for (let i = 1; i <= max * 10; i++) if (G("worldAdvance")(s, C, 0.1, ON).started) return i / 10;
  return null;
}
const anywhere = (e) => e.kind === "solo" && !e.arc && !e.where && !e.when && !e.chapter && e.stage === "childhood" && e.options.length > 0;
const solo = C.events.find(anywhere).id;
const half = C.events.find((e) => e.talk === "half").id;

{
  const s = noon();
  s.world.fate.qing = solo;
  assert.equal(after(s), 0.1, "没有刚过完的事：人闲着就来");
  G("breathTake")((s.world.event = null, s.world));
  const t = after(s);
  assert.ok(Math.abs(t - 12) < 0.3, `一个人的小事隔 12 秒：${t}`);

  const b = noon();
  b.world.fate.side = half;
  G("breathTake")(b.world);
  const u = after(b);
  assert.ok(Math.abs(u - 6) < 0.3, `两个人的事隔 6 秒：${u}`);

  const n = noon();
  G("breathTake")(n.world);
  G("worldSlotReset")(n.world);
  assert.equal(n.world.breath, undefined, "一段过完了也算歇过");
  assert.deepEqual(Object.keys(JSON.parse(JSON.stringify(n.world))).includes("breath"), false, "歇完了不在存档里留东西");
  console.log(`✓ 歇口气：一个人的小事 ${t} 秒，两个人的事 ${u} 秒，一段过完从头算`);
}

{
  const s = noon();
  const ev = C.story.events.find((e) => e.kind === "mirror" && e.slot === "pm");
  assert.ok(ev, "得有一件排在下午的主线");
  s.world.fate.mirror = ev.id;
  assert.equal(G("breathHold")(s, C, true), true, "主线就在这一段等着：两个人的小事也让它");
  s.world.done.push(ev.id);
  assert.equal(G("breathHold")(s, C, true), false, "主线过完了就不用让");
  s.world.done = [];
  s.world.slot = 4;
  assert.equal(G("breathHold")(s, C, false), false, "不是它的钟点，不用让");
  console.log("✓ 主线先来");
}

{
  const s = noon();
  const none = { mirror: null }, quiet = { mirror: null, qing: null, mei: null }, busy = { mirror: "x", qing: null, mei: null, side: "y", treat: "z" };
  const idle = C.events.find((e) => anywhere(e) && !(e.requires.flags || []).length && !G("breathLeads")(e));
  const back = C.events.find((e) => e.id === "ec_sea_money"); // 从前攒过看海的钱，六十一岁才拿出来花
  const own = C.events.find((e) => anywhere({ ...e, stage: "childhood" }) && (e.requires.flags || []).length && !G("breathLeads")(e) && !G("breathBacks")(C, e));
  const leads = C.events.find((e) => e.id === "y_kid");
  assert.ok(G("breathLeads")(leads), "要不要孩子有下文");
  const share = (fate, ev, ms = false) => { let k = 0; for (let i = 0; i < 400; i++) if (G("breathKeep")(s, C, none, ms, fate, "qing", ev)) k++; return k / 400; };
  const kid = share(quiet, idle);
  assert.ok(kid > 0.2 && kid < 0.4, `小时候日子多，每天都当已经排了一样：${kid}`);
  s.turn = 40; // 十来岁以后
  assert.notEqual(G("lifeTimeAt")(s.turn).stage, "childhood");
  assert.equal(share(quiet, idle), 1, "什么都没排的日子照旧");
  const one = share({ ...quiet, mirror: "x" }, idle);
  assert.ok(one > 0.2 && one < 0.4, `排了一样，三成留下：${one}`);
  const three = share(busy, idle);
  assert.ok(three < 0.2, `排了三样，几乎不再塞：${three}`);
  const his = share(busy, own);
  assert.ok(his > 0.45 && his < 0.65, `只有这样的人才碰得上的（${own.id}）减一半：${his}`);
  assert.equal(share(busy, leads, true), 1, "有下文的再满也留着");
  assert.equal(share(busy, back, true), 1, "收从前那一笔的，再满也留着");
  console.log(`✓ 满的日子：排了一样留 ${Math.round(one * 100)}%，三样留 ${Math.round(three * 100)}%，有下文的一件不减`);
}

{
  // 什么算收从前那一笔：标记是别的随机事里选出来的。成家、上哪儿上班关口也给，有了孩子底下挂着几十件，都不算
  const backs = (e) => G("breathBacks")(C, e);
  const of = (id) => C.events.find((e) => e.id === id);
  assert.ok(backs(of("ec_sea_money")));
  assert.ok(!backs(of("y_kid")), "成了家才来的不算");
  for (const f of ["p_married", "has_kid", "job_teach"]) {
    const only = C.events.filter((e) => (e.requires.flags || []).join() === f && !e.requires.either);
    assert.ok(only.length && !only.some(backs), `${f}：说的是过的什么日子`);
  }
  const n = C.events.filter(backs).length;
  assert.ok(n > 200 && n < C.events.length / 3, `收得回来的有 ${n} 件`);

  // 平常日子抽一件，收得回来的先轮到：同一批日子，身上有那一笔的人碰上它的回数
  const age = 61, turn = (() => { for (let t = 1; t < 200; t++) if (G("lifeTimeAt")(t).age >= age && !G("lifeMilestoneAt")(C, G("lifeTimeAt")(t).age)) return t; })();
  let hit = 0, days = 0;
  const w = G("BREATH_BACK");
  assert.ok(w > 1, "分量得比平常的重");
  for (let seed = 1; seed <= 400; seed++) {
    const s = G("lifeCreate")(seed, C);
    for (const r of ROLES) G("lifeConfirm")(s, C, r, { qing: "青", mei: "梅" });
    for (const r of ROLES) s.persons[r].flags.push("sea_save");
    s.turn = turn;
    G("worldStartDay")(s, C);
    for (const r of ROLES) if (s.world.fate[r]) { days++; if (backs(of(s.world.fate[r]) || { id: "" })) hit++; }
  }
  assert.ok(hit > 0, "埋过的，到了岁数就轮得上");
  console.log(`✓ 收从前那一笔的：${n} 件；埋过一笔的人，六十来岁 ${days} 件小事里 ${hit} 件是它`);
}
