// 「由头」的条件写没写对（requires / need，docs/CUES.md）。内容构建用它查 content/events 里的由头，街上一直能做的事（town.yaml）也用这一份。
//   checkNeed(在哪儿, 条件, { err, flag, places, ids, picks, skills, folks })
//     err(句子) 记一处错；flag(在哪儿, 标记) 记一笔「读了这个标记」；
//     places / ids / skills / folks 是 Set，picks 是「事.选项」的 Set。不给的那样就不查
export const WHO_KEYS = ["stats", "skill", "money", "tier", "talent", "flags", "notFlags", "has"];
/** 引擎里早就有的，事件上照旧由 build-content 的 checkRequires 查 */
export const OLD_KEYS = ["minAge", "maxAge", "minClose", "maxClose", "minSync", "maxSync", "minDistance", "maxDistance", "gap", "alone", "kidAge", "local", "near", "work", "who"];
/** 新添的。any / not / ta / both / either 里头也能套 */
export const NEW_KEYS = ["stats", "skill", "money", "talent", "has", "did", "didSelf", "since", "been", "with", "folk", "sky", "eras", "both", "any", "not"];
const STATS = ["body", "mind", "charm", "luck"];
const WITH = ["near", "hand", "apart", "alone"];
const SKY = ["clear", "rain", "snow"];
const ERAS = [80, 90, 0, 10, 20, 30];

export function checkNeed(at, q, x) {
  if (q == null) return;
  if (typeof q !== "object" || Array.isArray(q)) return x.err(`${at}: 应为对象`);
  for (const [k, v] of Object.entries(q)) {
    const here = `${at}.${k}`;
    if (WHO_KEYS.includes(k)) checkWho(here, k, v, x);
    else if (["ta", "both", "either"].includes(k)) {
      if (!v || typeof v !== "object" || !Object.keys(v).length) { x.err(`${here}: 要写上问什么`); continue; }
      for (const [k2, v2] of Object.entries(v)) WHO_KEYS.includes(k2) ? checkWho(`${here}.${k2}`, k2, v2, x) : x.err(`${here}: 里头只认 ${WHO_KEYS.join(" / ")}，不认 ${k2}`);
    } else if (k === "any") {
      if (!Array.isArray(v) || v.length < 2) x.err(`${here}: 是两块以上的列表（有一块对上就行）`);
      else v.forEach((y, i) => checkNeed(`${here}[${i}]`, y, x));
    } else if (k === "not") checkNeed(here, v, x);
    else if (["did", "didSelf", "since", "been", "folk"].includes(k)) counts(here, k, v, x);
    else if (k === "with") { if (!WITH.includes(v)) x.err(`${here}: 是 ${WITH.join(" / ")}`); }
    else if (k === "sky") { if (!Array.isArray(v) || !v.length || v.some((y) => !SKY.includes(y))) x.err(`${here}: 是 ${SKY.join(" / ")} 的列表`); }
    else if (k === "eras") { if (!Array.isArray(v) || !v.length || v.some((y) => !ERAS.includes(y))) x.err(`${here}: 是 ${ERAS.join(" / ")} 的列表`); }
    else if (k === "alone" || k === "local" || k === "near") { if (typeof v !== "boolean") x.err(`${here}: 是 true / false`); }
    else if (k === "gap" || k === "kidAge") { if (!range(v, 0, 40)) x.err(`${here}: 应为 [最小, 最大]`); }
    else if (/^(min|max)(Age|Close|Sync|Distance)$/.test(k)) { if (typeof v !== "number") x.err(`${here}: 必须是数字`); }
    else if (!OLD_KEYS.includes(k)) x.err(`${at}: 条件里不认得 ${k}`);
  }
}

const range = (v, lo, hi) => Array.isArray(v) && v.length === 2 && v.every((y) => Number.isInteger(y) && y >= lo && y <= hi) && v[0] <= v[1];

function checkWho(at, k, v, x) {
  if (k === "stats") for (const [s, n] of entries(at, v, x)) {
    if (!STATS.includes(s)) x.err(`${at}: 能力值只有 ${STATS.join(" / ")}，没有 ${s}`);
    if (!(n > 0 && n <= 10)) x.err(`${at}.${s}: 按 0 到 10 写（屏幕上乘十），不是百分数`);
  } else if (k === "skill") for (const [s, n] of entries(at, v, x)) {
    if (x.skills && !x.skills.has(s)) x.err(`${at}: 没有这样爱好或行当 ${s}`);
    if (!(Number.isInteger(n) && n >= 1 && n <= 10)) x.err(`${at}.${s}: 是 1 到 10 级`);
  } else if (k === "money") { if (!(v > 0)) x.err(`${at}: 是正数`); }
  else if (k === "tier") { if (!range(v, 0, 4)) x.err(`${at}: 应为 [最小, 最大]，0~4`); }
  else if (!Array.isArray(v) || !v.length || v.some((y) => typeof y !== "string")) x.err(`${at}: 是名字的列表`);
  else if (k === "flags" && x.flag) for (const f of v) x.flag(at, f);
}

function counts(at, k, v, x) {
  for (const [id, n] of entries(at, v, x)) {
    if (!(Number.isInteger(n) && n >= 1)) x.err(`${at}.${id}: 是 1 起的整数`);
    if (k === "been") { if (x.places && !x.places.has(id)) x.err(`${at}: 没有这个地点 ${id}`); continue; }
    if (k === "folk") { if (x.folks && !x.folks.has(id)) x.err(`${at}: 没有这位街坊 ${id}`); continue; }
    if (id.includes(".") && k === "since") { x.err(`${at}: since 只认一件事，不认选项（${id}）`); continue; }
    if (x.ids && !(id.includes(".") ? x.picks.has(id) : x.ids.has(id))) x.err(`${at}: 没有这件事 ${id}`);
  }
}

function entries(at, v, x) {
  if (!v || typeof v !== "object" || Array.isArray(v) || !Object.keys(v).length) { x.err(`${at}: 写 { 名字: 数 }`); return []; }
  return Object.entries(v);
}
