// 双人戏的内容（content/duo.yaml）：校验、把画的样子摊成笔画、把「整件事就是一场戏」的折成引擎认的默契事件。
// tools/build-content.mjs 在事件和主线都读完以后调它。规则见 server/src/duo.ts，玩法见 docs/DUET.md 第七节。

const SCENES = ["note", "hands", "bike", "torch", "rain", "ward", "stairs", "alibi"]; // 和 server/src/duo.ts 的 duoScene 一样，加一场两边一起加
const SCENE_KEYS = { note: ["words"], hands: [], bike: [], torch: [], rain: [], ward: [], stairs: [], alibi: ["cases"] };
const EVENT_KEYS = ["id", "stage", "when", "requires", "title", "text", "self"];
const OUT_KEYS = ["ok", "text", "memory", "bond", "flags"];
/** 每场的 text 里除了 {a} {b} 还能填什么，和长度按几个字算 */
const WORDS = { note: { x: 3, y: 3, z: 3, w: 3, t: 3, c: 2 }, hands: { c: 2, o: 2, n: 2 }, bike: { n: 2 }, torch: { n: 2, c: 2, o: 2 }, rain: { w: 2, d: 2 }, ward: { s: 2, w: 2, n: 2 }, stairs: { n: 1, m: 6 }, alibi: {} };
/** 每场怎么成的有哪几种（server/src/duo_*.ts 的返回值） */
const OUTS = { note: ["quick", "wrong", "told", "caught", "same"], hands: ["past", "lamps", "door", "short", "dark"], bike: ["fly", "brake", "push", "dab", "crash", "hop"], torch: ["read", "bump", "cat", "dazzle", "guide"], rain: ["tilt", "half", "splash", "run", "patch"], ward: ["both", "lean", "turns", "blanket", "owed"], stairs: ["one", "rest", "fast", "wall", "swap"], alibi: ["all", "two", "one", "none"] };
/** 串供：老了那场的题从这一世里现取，只认这几样（server/src/duo_alibi.ts 的 alibiRecall） */
const CASE_KEYS = ["event", "who", "room", "hear", "even", "sus", "odd", "asks", "recall", "outs"];
const ROOMS = ["parlor", "office", "kitchen", "ward", "clinic"]; // 和 client/scripts/duet/alibi_room.gd 的 ROOMS 一样
const FOLKS = ["man", "worker", "uncle", "woman", "aunt", "granny", "grandpa"];
const W = 1000, H = 640;

const len = (s) => [...String(s ?? "")].length;
const b36 = (v, max) => Math.max(0, Math.min(max, Math.round(v))).toString(36).padStart(2, "0");

/** 一笔的写法（见 duo.yaml 文件头）摊成一个个点，再存成服务器认的那串字：q 开头，四个字一个点 */
export function inkOf(text) {
  const nums = (t) => t.split(",").map(Number);
  const t = String(text).trim().split(/\s+/);
  let pts = [];
  if (t[0] === "o" || t[0] === "c") {
    const [cx, cy] = nums(t[1]), [rx, ry] = nums(t[2]);
    const [from, to] = t[0] === "o" ? [-90, 278] : nums(t[3]);
    const n = Math.max(6, Math.round((Math.abs(to - from) / 360) * Math.PI * (rx + ry) / 24));
    for (let i = 0; i <= n; i++) {
      const a = ((from + ((to - from) * i) / n) * Math.PI) / 180;
      pts.push([cx + Math.cos(a) * rx, cy + Math.sin(a) * ry]);
    }
  } else {
    const raw = t.map(nums);
    pts = [raw[0]];
    for (let i = 1; i < raw.length; i++) {
      const [x0, y0] = raw[i - 1], [x1, y1] = raw[i], n = Math.max(1, Math.round(Math.hypot(x1 - x0, y1 - y0) / 26));
      for (let k = 1; k <= n; k++) pts.push([x0 + ((x1 - x0) * k) / n, y0 + ((y1 - y0) * k) / n]);
    }
  }
  if (pts.some((p) => p.length !== 2 || p.some((v) => !Number.isFinite(v)))) return null;
  return "q" + pts.map(([x, y]) => b36(x, W) + b36(y, H)).join("");
}

/** 怎么成的那几段 */
function buildOuts(at, scene, outs, h) {
  const made = {}, { errors } = h;
  for (const how of OUTS[scene]) if (!outs?.[how]) errors.push(`${at}.outs: 少了 ${how}`);
  for (const [how, o] of Object.entries(outs ?? {})) {
    const oat = `${at}.outs.${how}`;
    if (!OUTS[scene].includes(how)) errors.push(`${oat}: 这一场没有这种（可用：${OUTS[scene].join(" / ")}）`);
    h.checkKeys(oat, o, OUT_KEYS);
    const slots = { a: 2, b: 2, ...WORDS[scene] };
    const bare = String(o.text ?? "").replace(/\{(\w+)\}/g, (m, k) => { if (!slots[k]) errors.push(`${oat}.text: 没有占位符 ${m}`); return "某".repeat(slots[k] ?? 0); });
    if (!o.text || len(bare) > 48) errors.push(`${oat}.text: 要写，而且不超过 48 个字（现在 ${len(bare)}）`);
    if (o.memory && len(o.memory) > 8) errors.push(`${oat}.memory: 8 个字以内`);
    h.checkDeltas(`${oat}.bond`, o.bond, h.BOND_KEYS);
    made[how] = { ...(o.ok === false ? { ok: false } : {}), text: o.text ?? "", memory: o.memory ?? null, bond: o.bond ?? {}, flags: h.checkPairFlags(oat, o.flags) };
  }
  return made;
}

/** 整件事就是一场戏的：折成引擎认的默契事件，选项是合成的 */
function addEvent(eat, scene, e, events, h) {
  const { errors } = h;
  h.checkKeys(eat, e, EVENT_KEYS);
  h.checkRequires(eat, e.requires, h.REQ_KEYS);
  h.checkDeltas(`${eat}.self`, e.self, h.SELF_KEYS);
  if (!e.id || !e.title || !e.text || !h.STAGES.includes(e.stage)) errors.push(`${eat}: 要写 id / stage / title / text`);
  if (events.some((x) => x.id === e.id)) errors.push(`${eat}: id ${e.id} 重复`);
  if (e.requires?.minAge === undefined || e.requires?.maxAge === undefined) errors.push(`${eat}.requires: 要写 minAge 和 maxAge（一辈子只排一回，得知道排在哪几年）`);
  const opt = (id, text, self) => ({ id, text, tags: [], effects: { self, other: {}, bond: {}, flags: [] } });
  events.push({
    id: e.id, kind: "mirror", stage: e.stage, seasons: [], weight: 1, where: null, when: e.when ?? null, hint: null,
    requires: e.requires ?? {}, title: e.title, text: e.text,
    options: [opt("on", "两个人一块儿", e.self ?? {}), opt("off", "没弄成", {})],
    resonance: {}, dissonance: { text: "", bond: {}, flags: [] },
    duo: { scene, alone: true },
  });
}

/** 三张纸片。{ who: [ 我怎么说, 怎么说 TA ] } 顶两张：头一张说的是青、第二张说的是梅。存成 { me, ta, of } 或者一句话 */
function buildSlips(at, slips, errors) {
  const made = [];
  for (const x of slips ?? []) {
    if (typeof x === "string") made.push(x);
    else if (Array.isArray(x?.who) && x.who.length === 2 && x.who[1].includes("{ta}")) for (const of of ["qing", "mei"]) made.push({ of, me: x.who[0], ta: x.who[1] });
    else errors.push(`${at}: 看不懂 ${JSON.stringify(x)}`);
  }
  if (made.length !== 3) errors.push(`${at}: 要三张纸片（现在 ${made.length}）`);
  const words = made.flatMap((x) => (typeof x === "string" ? [x] : [x.me, x.ta.replace("{ta}", "某某")]));
  for (const w of words) if (len(w) > 7) errors.push(`${at}: 「${w}」超过 7 个字，纸片上摆不下`);
  if (new Set(words).size < made.length) errors.push(`${at}: 有两张一样的`);
  return made;
}

/** 串供里的一件事：谁问、在哪儿问、问什么 */
function buildCase(at, k, h) {
  const { errors } = h;
  h.checkKeys(at, k, CASE_KEYS);
  const line = (where, s, max) => { if (typeof s !== "string" || !s || len(s) > max) errors.push(`${where}: 要写，不超过 ${max} 个字`); return s ?? ""; };
  const who = typeof k.who === "string" ? { qing: k.who, mei: k.who } : k.who ?? {};
  for (const r of ["qing", "mei"]) if (!FOLKS.includes(who[r])) errors.push(`${at}.who: 没有这个长相 ${who[r]}（可用：${FOLKS.join(" / ")}）`);
  if (!ROOMS.includes(k.room)) errors.push(`${at}.room: 可用：${ROOMS.join(" / ")}`);
  if ((k.even ?? []).length !== 3 || (k.sus ?? []).length !== 2) errors.push(`${at}: even 三句，sus 两句`);
  const made = { who, room: k.room, hear: line(`${at}.hear`, k.hear, 20), even: (k.even ?? []).map((x, i) => line(`${at}.even[${i}]`, x, 16)), sus: (k.sus ?? []).map((x, i) => line(`${at}.sus[${i}]`, x, 16)), asks: [], recall: [] };
  if (k.odd) made.odd = line(`${at}.odd`, k.odd, 20);
  if (!k.asks === !k.recall) errors.push(`${at}: asks 和 recall 写一个`);
  for (const [i, a] of (k.asks ?? []).entries()) {
    const aat = `${at}.asks[${i}]`;
    h.checkKeys(aat, a, ["id", "must", "q", "slips", "odd", "mine", "blame"]);
    const slips = buildSlips(`${aat}.slips`, a.slips, errors), both = slips.some((x) => x.of);
    if (!a.id || made.asks.some((x) => x.id === a.id)) errors.push(`${aat}: 要写 id，不能重`);
    if (both !== !!a.mine || both !== !!a.blame) errors.push(`${aat}: 纸片里有 who 的要写 mine 和 blame，没有的不写`);
    made.asks.push({ id: a.id, ...(a.must ? { must: true } : {}), q: line(`${aat}.q`, a.q, 12), slips, odd: line(`${aat}.odd`, a.odd, 20), ...(both ? { mine: line(`${aat}.mine`, a.mine, 20), blame: line(`${aat}.blame`, a.blame, 20) } : {}) });
  }
  if (k.asks && (made.asks.length < 6 || made.asks.filter((x) => x.must).length > 1)) errors.push(`${at}.asks: 不少于 6 道，must 至多一道`);
  for (const [i, a] of (k.recall ?? []).entries()) {
    const aat = `${at}.recall[${i}]`;
    h.checkKeys(aat, a, ["id", "q", "scene", "event", "slips"]);
    if (!["where", "season", "kick"].includes(a.id) && !a.scene) errors.push(`${aat}: 只认 where / season / kick，别的要写 scene`);
    if (a.scene && !SCENES.includes(a.scene)) errors.push(`${aat}.scene: 没有这一场`);
    made.recall.push({ id: a.id, q: line(`${aat}.q`, a.q, 12), ...(a.scene ? { scene: a.scene, slips: buildSlips(`${aat}.slips`, a.slips, errors) } : {}), ...(a.event ? { event: a.event } : {}) });
  }
  if (k.recall && !made.odd) errors.push(`${at}.odd: 题是现取的，对不上时大人说的那句写在这儿`);
  return made;
}

/**
 * raw：duo.yaml 读出来的；events：随机池（往里加）；storyEvents：主线（往上挂）。返回 content.duo。
 * h：build-content 的那几样（errors、checkKeys、checkRequires、checkDeltas、checkPairFlags、keys）
 */
export function buildDuo(raw, events, storyEvents, h) {
  const out = {};
  const { errors } = h;
  for (const [scene, def] of Object.entries(raw ?? {})) {
    const at = `duo.yaml#${scene}`;
    if (!SCENES.includes(scene)) { errors.push(`${at}: 没有这一场（可用：${SCENES.join(" / ")}）`); continue; }
    h.checkKeys(at, def, ["event", "story", "intro", "again", "outs", ...SCENE_KEYS[scene]]);
    if (scene !== "alibi" && !def.event === !def.story) errors.push(`${at}: event 和 story 写一个`);
    const one = { outs: {}, again: def.again };
    if (!def.again || len(def.again) > 30) errors.push(`${at}.again: 上一世演过的，开场多的那一句：要写，30 字以内`);
    if (def.intro) {
      h.checkKeys(`${at}.intro`, def.intro, ["title", "text"]);
      if (!def.story || !def.intro.title || !def.intro.text || len(def.intro.text) > 55) errors.push(`${at}.intro: 挂在主线上的才写；title 和 text 都要，text 55 字以内`);
      one.intro = { title: def.intro.title, text: def.intro.text };
    }
    if (scene === "alibi") { // 一场演好几回：题目、怎么成的、事由，都一件一份
      if (def.event || def.story || def.outs) errors.push(`${at}: 这一场只写 cases`);
      one.cases = {};
      for (const [id, k] of Object.entries(def.cases ?? {})) {
        const kat = `${at}.cases.${id}`;
        one.cases[id] = { ...buildCase(kat, k, h), outs: buildOuts(kat, scene, k.outs, h) };
        addEvent(`${kat}.event`, scene, { ...k.event, id }, events, h);
      }
      out[scene] = one;
      continue;
    }
    one.outs = buildOuts(at, scene, def.outs, h);
    if (scene === "note") {
      one.words = (def.words ?? []).map((w, i) => {
        const wat = `${at}.words[${i}]`;
        h.checkKeys(wat, w, ["id", "text", "ink"]);
        if (!w.id || !w.text || len(w.text) > 4) errors.push(`${wat}: 要写 id 和 text（四个字以内）`);
        const ink = (w.ink ?? []).map((s) => inkOf(s));
        if (!ink.length || ink.includes(null)) errors.push(`${wat}.ink: 有一笔看不懂`);
        return { id: w.id, text: w.text, ink };
      });
      if (new Set(one.words.map((w) => w.id)).size !== one.words.length) errors.push(`${at}.words: id 重复`);
      if (!one.words.some((w) => w.id === "@") || one.words.length < 14) errors.push(`${at}.words: 要有一个 @（画 TA），一共不少于 14 个`);
    }
    if (def.event) addEvent(`${at}.event`, scene, def.event, events, h);
    for (const id of def.story ?? []) {
      const ev = storyEvents.find((x) => x.id === id);
      if (!ev) errors.push(`${at}.story: 主线里没有 ${id}`);
      else if (ev.kind !== "mirror") errors.push(`${at}.story: ${id} 不是两个人的事`);
      else ev.duo = { scene, alone: false };
    }
    out[scene] = one;
  }
  return out;
}
