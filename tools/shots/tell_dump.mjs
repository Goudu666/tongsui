#!/usr/bin/env node
// 给 tools/shots/tell.gd 准备「亲口告诉 TA」（docs/TELL.md）：真的房间走一遍，把两边各自收到的消息原样记下来。
// 用法：npm run content && npm run server:build && node tools/shots/tell_dump.mjs <输出.json>
import { writeFileSync } from "node:fs";
import { G, C, J, fakeNakama, room } from "../../server/test/harness.mjs";

const OP = G("OP"), ROLES = ["qing", "mei"], NAMES = { qing: "小满", mei: "阿蘅" };
// 名字：岁数、哪道关、脑子、标记、两个人先后怎么说怎么接
const PLAYS = {
  senior: { age: 15, gate: "m_senior", mind: { qing: 5, mei: 9.4 }, lines: [["qing", "plain", "beside"], ["mei", "run", "hug"]] },
  gaokao: { age: 18, gate: "m_gaokao", mind: { qing: 9.4, mei: 9.6 }, lines: [["mei", "straight", "stare"], ["qing", "guess", "grab"]] },
  junior: { age: 12, gate: "m_junior", mind: { qing: 9, mei: 3 }, lines: [["mei", "guess", "food"], ["qing", "run", "jump"]] },
  far: { age: 19, gate: "m_retake", mind: { qing: 9.4, mei: 5 }, flags: { qing: ["retake"], mei: ["uni_away"] }, lines: [["qing", "straight", "eat"]] },
};
const out = {};
for (const [name, x] of Object.entries(PLAYS)) {
  const env = fakeNakama(), P = { qing: { userId: "u-qing", sessionId: "a" }, mei: { userId: "u-mei", sessionId: "b" } };
  const made = env.rpc("rpcLifelineCreate", "u-qing", { name: NAMES.qing });
  env.rpc("rpcLifelineJoin", "u-mei", { code: made.code, name: NAMES.mei });
  const R = room(env.nk, env.rpc("rpcLifelineOpen", "u-qing", { lifelineId: made.lifelineId }).matchId);
  R.join([P.qing, P.mei]);
  R.loop(ROLES.map((r) => R.msg(P[r], OP.ROLL, { confirm: true })));
  for (let i = 0; i < 300 && R.life().phase !== "life"; i++) R.loop();
  R.loop(ROLES.map((r) => R.msg(P[r], OP.TELL, { hi: true })));
  const s = R.life();
  s.log = [];
  for (const r of ROLES) {
    s.persons[r].stats.luck = 5;
    s.persons[r].stats.mind = x.mind[r];
    for (const f of ["p_known", ...((x.flags || {})[r] || [])]) if (!s.persons[r].flags.includes(f)) s.persons[r].flags.push(f);
  }
  while (G("lifeAgeAt")(s.turn) < x.age) s.turn++;
  G("worldStartDay")(s, C);
  Object.assign(s.world.fate, { qing: null, mei: null, mirror: null, milestone: x.gate });
  const snap = J(Object.fromEntries(ROLES.map((r) => [r, G("snapshot")(R.state, r)])));
  const world = J(G("worldView")(R.state));
  const from = R.sent.length, mark = [];
  for (let i = 0; i < 900 && !R.life().world.event && !R.life().tell; i++) R.loop();
  const pe = R.life().world.event, ev = C.events.find((e) => e.id === x.gate);
  if (pe) for (const r of pe.roles) {
    if (!R.life().world.event || R.life().world.event.choices[r]) continue;
    const locks = (G("lifeMilestoneLocks")(R.life(), C) || {})[r] || {}, fl = R.life().persons[r].flags;
    const can = ev.options.filter((o) => !locks[o.id] && G("lifeHasAll")(fl, (o.requires || {}).flags) && G("lifeHasNone")(fl, (o.requires || {}).notFlags));
    R.loop([R.msg(P[r], OP.CHOOSE, { optionId: can.sort((a, b) => (b.min || 0) - (a.min || 0))[0].id })]);
  }
  if (!R.life().tell) throw new Error(name + "：没压下来");
  R.loop();
  mark.push(["own", R.sent.length]);
  // 两个人都先看完自己的、想好怎么说，再一个一个来
  for (const [who, how] of x.lines) { R.loop([R.msg(P[who], OP.TELL, { how })]); mark.push([`${who}_${how}`, R.sent.length]); }
  for (const [who, , take] of x.lines) {
    R.loop([R.msg(P[G("lifeOther")(who)], OP.TELL, { take })]); mark.push([`${who}_${take}`, R.sent.length]);
  }
  for (const r of ROLES) {
    let a = from;
    const steps = mark.map(([tag, b]) => { const got = R.sent.slice(a, b).filter((m) => (m.to === null || m.to.includes(P[r].sessionId)) && [OP.EVENT, OP.LOG, OP.TELL].includes(m.op)).map((m) => ({ op: m.op, data: m.data })); a = b; return { tag, got }; });
    out[`${name}_${r}`] = { me: r, snapshot: snap[r], world, steps, lines: x.lines };
  }
}
writeFileSync(process.argv[2], JSON.stringify(out));
console.log(Object.keys(out).join(" "));
