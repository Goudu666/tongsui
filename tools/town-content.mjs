// content/town.yaml、content/town.places.json 的校验（build-content.mjs 调）。写法见 town.yaml 头上和 docs/TOWN_DEEDS.md
import { checkNeed } from "./cue-check.mjs";

const THING = ["id", "name", "place", "at", "h", "seat", "spots", "does", "ways", "work", "hires", "acts", "home", "deeds"];
const DEED = ["id", "act", "like", "sec", "whose", "when", "seasons", "requires", "need", "lack", "again", "says", "gives", "best", "nth", "two", "mark", "seat"];
const GIVES = { body: [0, 0.3], mind: [0, 0.3], charm: [0, 0.3], mood: [-5, 20], hunger: [-10, 30], energy: [-10, 15], money: [-3, 3], close: [0, 3], xp: null, flags: null };
const len = (t) => [...String(t ?? "")].length;

export function readTown({ raw, places, map, pursuits, folk, produced, consume, errors, checkKeys }) {
  const err = (at, t) => errors.push(`town.yaml#${at}: ${t}`);
  const spots = new Set(map.spots.map((s) => s.id)), acts = new Set(map.actions.map((a) => a.id)), jobs = new Set(pursuits.filter((p) => p.line === "work").map((p) => p.id)), hobbies = new Set(pursuits.map((p) => p.id)), wayIds = new Set(pursuits.flatMap((p) => p.ways.map((w) => w.id)));
  const scenes = new Set(map.scenes.map((s) => s.id)), where = new Map(places.地点.map((p) => [p.id, p]));
  const ids = new Set(), deedIds = new Set((raw.things ?? []).flatMap((t) => (t.deeds ?? []).map((d) => d.id)));
  const known = { err: (t) => errors.push(t), flag: (at, f) => consume(f, at), places: new Set(where.keys()), ids: deedIds, picks: new Set(), skills: hobbies, folks: new Set(folk.map((f) => f.id)) };
  const all = (at, k, list, set) => (list ?? []).forEach((x) => set.has(x) || err(at, `${k} 里没有这样东西 ${x}`));
  const say = (at, t, max) => {
    if (typeof t !== "string" || !t.trim() || len(t) > max) err(at, `1 ~ ${max} 个字（${len(t)}：${t}）`);
    else if (/[她]|(?<!吉|其)他/.test(t)) err(at, `不写他 / 她（${t}）`);
  };
  const gives = (at, g = {}) => {
    checkKeys(`town.yaml#${at}.gives`, g, Object.keys(GIVES));
    for (const [k, v] of Object.entries(g)) if (GIVES[k] && !(typeof v === "number" && v >= GIVES[k][0] && v <= GIVES[k][1])) err(at, `gives.${k} 要在 ${GIVES[k].join(" ~ ")}`);
    for (const [k, v] of Object.entries(g.xp ?? {})) if (!hobbies.has(k) || !(v > 0 && v <= 15)) err(at, `gives.xp.${k}：没有这样本事，或者不在 0 ~ 15`);
    (g.flags ?? []).forEach((f) => { if (!/^tn_/.test(f)) err(at, `标记 ${f} 要 tn_ 开头`); produced.add(f); });
    return g;
  };
  const clock = (at, w) => { if (w && !(w.length === 2 && w[0] < w[1] && w[0] >= 390 && w[1] <= 1830)) err(at, "when 写 [390, 1830] 里的两个数，过了半夜接着往上加"); };
  for (const t of raw.things ?? []) for (const d of t.deeds ?? []) { (d.gives?.flags ?? []).forEach((f) => produced.add(f)); Object.values(d.nth ?? {}).forEach((n) => (n.gives?.flags ?? []).forEach((f) => produced.add(f))); }
  const things = (raw.things ?? []).map((t) => {
    const at = t.id ?? "?";
    checkKeys(`town.yaml#${at}`, t, THING);
    if (!/^tw_[a-z0-9_]+$/.test(at) || ids.has(at)) err(at, "id 要 tw_ 开头，不重");
    ids.add(at);
    say(`${at}.name`, t.name, 10);
    if (!where.has(t.place)) err(at, `没有这个地点 ${t.place}`);
    if (!(Array.isArray(t.at) && t.at.length === 2)) err(at, "at 写 [x, y]");
    all(at, "spots", t.spots, spots); all(at, "does", t.does, hobbies); all(at, "ways", t.ways, wayIds); all(at, "work", t.work, jobs); all(at, "hires", t.hires, jobs); all(at, "acts", t.acts, acts); all(at, "home", t.home, scenes);
    const deeds = (t.deeds ?? []).map((d) => {
      const on = d.id ?? `${at}.?`;
      checkKeys(`town.yaml#${on}`, d, DEED);
      if (!/^tn_[a-z0-9_]+$/.test(on)) err(on, "id 要 tn_ 开头");
      say(`${on}.act`, d.act, 8);
      if (!(d.sec >= 2 && d.sec <= 8)) err(on, "sec 2 ~ 8");
      if (!acts.has(d.like) && !["ink", "paint", "piano", "chess", "huqin", "dance", "guitar", "cook"].includes(d.like)) err(on, `like 不认得 ${d.like}`);
      if (d.whose && !["mine", "theirs"].includes(d.whose)) err(on, "whose 写 mine 或 theirs");
      if (d.again !== undefined && d.again !== "once" && !(d.again.rest > 0) && d.again.age !== true) err(on, "again 写 once、{ rest: 几天 } 或 { age: true }");
      clock(on, d.when);
      for (const k of ["requires", "need"]) if (d[k]) checkNeed(`town.yaml#${on}.${k}`, d[k], known);
      if (d.lack) say(`${on}.lack`, d.lack, 32);
      if (!d.says?.length) err(on, "says 至少一句");
      (d.says ?? []).forEach((x) => say(`${on}.says`, x, 34));
      const best = (d.best ?? []).map((b) => {
        checkKeys(`town.yaml#${on}.best`, b, ["need", "says", "gives"]);
        checkNeed(`town.yaml#${on}.best`, b.need, known);
        b.says.forEach((x) => say(`${on}.best`, x, 34));
        return { need: b.need, says: b.says, gives: gives(on, b.gives) };
      });
      const nth = Object.entries(d.nth ?? {}).map(([n, x]) => { say(`${on}.nth`, x.says, 34); return { n: Number(n), says: x.says, gives: gives(on, x.gives) }; }).sort((a, b) => a.n - b.n);
      if (d.two) { checkKeys(`town.yaml#${on}.two`, d.two, ["says", "close"]); say(`${on}.two`, d.two.says, 34); }
      if (d.mark) say(`${on}.mark`, d.mark, 20);
      if (d.seat !== undefined && d.seat !== false && !(Array.isArray(d.seat) && d.seat.length === 4 && Math.hypot(d.seat[0] - t.at[0], d.seat[1] - t.at[1]) < 3)) err(`${on}.seat`, "写 [x, y, 坐面高, 朝向]，离这样东西三米以内；站着做的写 false");
      const out = { id: on, act: d.act, like: d.like, sec: d.sec, says: d.says ?? [], gives: gives(on, d.gives) };
      for (const k of ["whose", "when", "seasons", "requires", "need", "lack", "again", "two", "mark", "seat"]) if (d[k] !== undefined) out[k] = d[k];
      if (best.length) out.best = best;
      if (nth.length) out.nth = nth;
      return out;
    });
    const out = { id: at, name: t.name, place: t.place, at: t.at, h: t.h ?? 0, spots: t.spots ?? [], does: t.does ?? [], work: t.work ?? [], hires: t.hires ?? [], acts: t.acts ?? [], deeds };
    if (t.seat) out.seat = t.seat;
    if (t.home) out.home = t.home;
    if (t.ways) out.ways = t.ways;
    return out;
  });
  if (deedIds.size !== things.reduce((n, t) => n + t.deeds.length, 0)) errors.push("town.yaml: 有两件事 id 重了");
  for (const [map_, rows] of Object.entries(raw.folk ?? {})) {
    if (!scenes.has(map_)) err(`folk.${map_}`, "没有这张图");
    rows.forEach(([, id]) => ids.has(id) || err(`folk.${map_}`, `没有这样东西 ${id}`));
  }
  // 屋里的圈不许漏到街上：照屋子净尺寸窄的那边收一收（城图上的圈只管在屋里分哪一头）
  const round = (p) => (p.里外 === "里" && p.屋里 ? Math.min(p.圈, ...p.屋里.split("×").slice(0, 2).map((x) => Number(x) / 2)) : p.圈);
  return { places: places.地点.map((p) => ({ id: p.id, name: p.名, x: p.x, y: p.y, r: round(p), at: { 外: "out", 里: "in", 顶: "top" }[p.里外] ?? "out", b: p.块, laid: !!p.样板 || places.铺到.includes(p.块) })), things, folk: raw.folk ?? {} };
}
