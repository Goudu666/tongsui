// 双人戏的内容（content/duo.yaml）：校验、把画的样子摊成笔画、把「整件事就是一场戏」的折成引擎认的默契事件。
// tools/build-content.mjs 在事件和主线都读完以后调它。规则见 server/src/duo.ts，玩法见 docs/DUET.md 第七节。

const SCENES = ["note", "hands", "bike", "torch", "rain", "ward", "stairs"]; // 和 server/src/duo.ts 的 duoScene 一样，加一场两边一起加
const SCENE_KEYS = { note: ["words"], hands: [], bike: [], torch: [], rain: [], ward: [], stairs: [] };
const EVENT_KEYS = ["id", "stage", "when", "requires", "title", "text", "self"];
const OUT_KEYS = ["ok", "text", "memory", "bond", "flags"];
/** 每场的 text 里除了 {a} {b} 还能填什么，和长度按几个字算 */
const WORDS = { note: { x: 3, y: 3, z: 3, w: 3, t: 3, c: 2 }, hands: { c: 2, o: 2, n: 2 }, bike: { n: 2 }, torch: { n: 2, c: 2, o: 2 }, rain: { w: 2, d: 2 }, ward: { s: 2, w: 2, n: 2 }, stairs: { n: 1, m: 6 } };
/** 每场怎么成的有哪几种（server/src/duo_*.ts 的返回值） */
const OUTS = { note: ["quick", "wrong", "told", "caught"], hands: ["past", "lamps", "door", "short"], bike: ["fly", "brake", "push", "dab", "crash"], torch: ["read", "bump", "cat", "dazzle"], rain: ["tilt", "half", "splash", "run"], ward: ["both", "lean", "turns", "blanket"], stairs: ["one", "rest", "fast", "wall"] };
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
    h.checkKeys(at, def, ["event", "story", "intro", "outs", ...SCENE_KEYS[scene]]);
    if (!def.event === !def.story) errors.push(`${at}: event 和 story 写一个`);
    const one = { outs: {} };
    if (def.intro) {
      h.checkKeys(`${at}.intro`, def.intro, ["title", "text"]);
      if (!def.story || !def.intro.title || !def.intro.text || len(def.intro.text) > 55) errors.push(`${at}.intro: 挂在主线上的才写；title 和 text 都要，text 55 字以内`);
      one.intro = { title: def.intro.title, text: def.intro.text };
    }
    for (const how of OUTS[scene]) if (!def.outs?.[how]) errors.push(`${at}.outs: 少了 ${how}`);
    for (const [how, o] of Object.entries(def.outs ?? {})) {
      const oat = `${at}.outs.${how}`;
      if (!OUTS[scene].includes(how)) errors.push(`${oat}: 这一场没有这种（可用：${OUTS[scene].join(" / ")}）`);
      h.checkKeys(oat, o, OUT_KEYS);
      const slots = { a: 2, b: 2, ...WORDS[scene] };
      const bare = String(o.text ?? "").replace(/\{(\w+)\}/g, (m, k) => { if (!slots[k]) errors.push(`${oat}.text: 没有占位符 ${m}`); return "某".repeat(slots[k] ?? 0); });
      if (!o.text || len(bare) > 48) errors.push(`${oat}.text: 要写，而且不超过 48 个字（现在 ${len(bare)}）`);
      if (o.memory && len(o.memory) > 8) errors.push(`${oat}.memory: 8 个字以内`);
      h.checkDeltas(`${oat}.bond`, o.bond, h.BOND_KEYS);
      one.outs[how] = { ...(o.ok === false ? { ok: false } : {}), text: o.text ?? "", memory: o.memory ?? null, bond: o.bond ?? {}, flags: h.checkPairFlags(oat, o.flags) };
    }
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
    if (def.event) {
      const e = def.event, eat = `${at}.event`;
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
