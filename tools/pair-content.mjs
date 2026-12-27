// 两个人互相之间的事（content/pursuits/pair.yaml）：校验。tools/build-content.mjs 在爱好都读完以后调它。
// 规则见 server/src/part_pair.ts，说明见 docs/PAIR.md。

const NUMBERS = { total: [0.5, 1], serve: [30, 900], nudge: [60, 1800], close: [0, 3], sec: [1, 15], offer: [10, 90], lead: [10, 900], again: [10, 1800], gift: [0, 20], big: [0, 1], bigTop: [1, 6] };
const KINDS = ["xp", "made", "stay", "hungry"], STAKES = ["lead", "serve", "sign"], NEEDS = ["hungry", "tired", "low", "wall"], KEEPS = ["out", "lock", "use"];
const len = (s) => [...String(s ?? "")].length;

/** X 是 pair.yaml，list 是全部爱好（build-content 拼好的），lines 是有哪几条线 */
export function checkPair(X, list, lines, errors) {
  const at = "pursuits/pair.yaml";
  const err = (w, t) => errors.push(`${at}${w}: ${t}`);
  const keys = (w, o, ok) => { for (const k of Object.keys(o ?? {})) if (!ok.includes(k)) err(w, `没有 ${k} 这一栏`); };
  const word = (w, t, max, holes = ["{a}", "{b}"]) => {
    if (typeof t !== "string" || !t.trim() || len(t) > max) return err(w, `1 ~ ${max} 个字（${t}）`);
    if (/[她]|(?<!吉)他/.test(t)) err(w, "不写他 / 她");
    for (const h of t.match(/\{\w+\}/g) ?? []) if (!holes.includes(h)) err(w, `不认得 ${h}`);
  };
  const ages = (w, a) => { if (!(Array.isArray(a) && a.length === 2 && a[0] >= 3 && a[1] > a[0])) err(w, "ages: [几岁起, 到几岁]"); };
  const known = new Set([...lines, ...list.map((k) => k.id)]);
  const by = (w, b, any) => { if (!Array.isArray(b) || !b.length) err(w, "by: 至少一样"); for (const x of b ?? []) if (!known.has(x) && !(any && x === "any")) err(w, `by: 没有这条线、也没有这样爱好（${x}）`); };
  keys("", X, ["numbers", "joints", "bets", "serve", "gifts", "keep", "cheer", "chat", "orders", "again", "learn", "instead", "bond"]);
  for (const [k, [lo, hi]] of Object.entries(NUMBERS)) if (!(X.numbers?.[k] >= lo && X.numbers[k] <= hi)) err(`.numbers.${k}`, `${lo} ~ ${hi}`);
  const seen = new Set();
  for (const j of X.joints ?? []) {
    const w = `#${j.id}`;
    keys(w, j, ["id", "name", "ages", "parts", "text", "later", "money", "heads", "tails"]);
    if (!/^[a-z][a-z0-9]*$/.test(j.id ?? "") || seen.has(j.id)) err(w, "id 用小写字母，不许重");
    seen.add(j.id);
    word(`${w}.name`, j.name, 12); word(`${w}.text`, j.text, 30); word(`${w}.later`, j.later, 40, ["{t}"]); if (!j.later?.includes("{t}")) err(`${w}.later`, "要写上 {t}：起的那个名字"); ages(w, j.ages);
    if (j.money !== undefined && !(j.money >= 0 && j.money <= 20)) err(`${w}.money`, "0 ~ 20");
    if (!(j.parts?.length >= 1 && j.parts.length <= 3)) err(`${w}.parts`, "一到三样活");
    for (const x of j.parts ?? []) {
      keys(`${w}.${x.name}`, x, ["name", "by", "need", "steps"]);
      word(`${w}.parts`, x.name, 7); by(`${w}.${x.name}`, x.by);
      if (!(x.need >= 3 && x.need <= 40)) err(`${w}.${x.name}`, "need 3 ~ 40 轮");
      if (!(x.steps?.length >= 1 && x.steps.length <= x.need)) err(`${w}.${x.name}`, "steps 至少一句，不能比轮数多");
      for (const t of x.steps ?? []) word(`${w}.${x.name}.steps`, t, 30);
    }
    for (const [k, max] of [["heads", 7], ["tails", 6]]) {
      if (!(j[k]?.length >= 5) || new Set(j[k]).size !== j[k]?.length) err(`${w}.${k}`, "至少五个，不许重");
      for (const t of j[k] ?? []) { word(`${w}.${k}`, t, max, []); if ((k === "heads") !== /的$/.test(t)) err(`${w}.${k}`, k === "heads" ? `前半个以「的」收尾（${t}）` : `后半个不以「的」收尾（${t}）`); }
    }
  }
  // 五岁起，哪个岁数都有得挑
  for (let age = 6; age <= 88; age++) if ((X.joints ?? []).filter((j) => age >= j.ages?.[0] && age <= j.ages?.[1]).length < 3) { err(".joints", `${age} 岁能挑的不到三件`); break; }
  const B = X.bets ?? {};
  if (JSON.stringify((B.kinds ?? []).map((k) => k.id)) !== JSON.stringify(KINDS)) err(".bets.kinds", `四种，照 ${KINDS.join("、")} 写`);
  if (JSON.stringify((B.stakes ?? []).map((k) => k.id)) !== JSON.stringify(STAKES)) err(".bets.stakes", `三样，照 ${STAKES.join("、")} 写`);
  for (const k of B.kinds ?? []) { word(`.bets.${k.id}`, k.name, 12); for (const w of ["win", "late"]) word(`.bets.${k.id}.${w}`, k[w], 24); if (!(k.days >= 1 && k.days <= 9)) err(`.bets.${k.id}`, "days 1 ~ 9"); if (["xp", "made"].includes(k.id) && !(k.goal > 0)) err(`.bets.${k.id}`, "要写 goal"); }
  for (const k of B.stakes ?? []) word(`.bets.${k.id}`, k.name, 12);
  for (const k of ["tie", "sly", "paid"]) word(`.bets.${k}`, B[k], 24);
  if (!(B.signs?.length >= 4)) err(".bets.signs", "至少四块牌子");
  for (const t of B.signs ?? []) word(".bets.signs", t, 6, []);
  for (const n of NEEDS) {
    const S = X.serve?.[n];
    if (!S) { err(`.serve.${n}`, "没写"); continue; }
    word(`.serve.${n}.ask`, S.ask, 26, ["{a}", "{b}", "{stuck}"]); word(`.serve.${n}.yes`, S.yes, 8, []);
    const plain = (S.does ?? []).filter((d) => !d.ages && !d.season);
    if (plain.length < 3) err(`.serve.${n}.does`, "哪个岁数、哪个季节都用得上的至少三样");
    for (const d of S.does ?? []) { keys(`.serve.${n}`, d, ["t", "ages", "season"]); word(`.serve.${n}.does`, d.t, 26); if (d.ages) ages(`.serve.${n}`, d.ages); if (d.season && !["spring", "summer", "autumn", "winter"].includes(d.season)) err(`.serve.${n}`, `没有这个季节（${d.season}）`); }
  }
  word(".serve.no", X.serve?.no, 8, []);
  if (!(X.serve?.thanks?.length >= 3)) err(".serve.thanks", "至少三句");
  for (const t of X.serve?.thanks ?? []) word(".serve.thanks", t, 24);
  const gs = new Set();
  for (const g of X.gifts ?? []) {
    const w = `#${g.id}`;
    keys(w, g, ["id", "name", "by", "ages", "need", "peek", "open"]);
    if (!/^[a-z][a-z0-9]*$/.test(g.id ?? "") || gs.has(g.id)) err(w, "id 用小写字母，不许重");
    gs.add(g.id);
    word(`${w}.name`, g.name, 14, []); word(`${w}.open`, g.open, 36, []); by(w, g.by, true);
    if (g.ages) ages(w, g.ages);
    if (!(g.need >= 3 && g.need <= 20)) err(w, "need 3 ~ 20 轮");
    if (g.peek?.length !== 2) err(`${w}.peek`, "两句，头一回、第二回瞄见的");
    for (const t of g.peek ?? []) word(`${w}.peek`, t, 24);
  }
  if ((X.gifts ?? []).filter((g) => g.by?.includes("any") && (g.ages?.[0] ?? 3) <= 9 && (g.ages?.[1] ?? 120) >= 90).length < 3) err(".gifts", "做什么都行、哪个岁数都行的至少三样");
  if (JSON.stringify((X.keep ?? []).map((k) => k.id)) !== JSON.stringify(KEEPS)) err(".keep", `三样，照 ${KEEPS.join("、")} 写`);
  for (const k of X.keep ?? []) { word(`.keep.${k.id}`, k.label, 10, []); word(`.keep.${k.id}.back`, k.back, 26); }
  for (const k of ["up", "made", "did"]) { if (!(X.cheer?.[k]?.length >= 7)) err(`.cheer.${k}`, "至少七句"); for (const t of X.cheer?.[k] ?? []) { const h = k === "up" ? ["{p}", "{n}"] : ["{w}"]; word(`.cheer.${k}`, t, 16, h); if (!t.includes(h[0])) err(`.cheer.${k}`, `夸的是哪一样，写上 ${h[0]}（${t}）`); } }
  const WHEN = ["childhood", "teen", "young", "middle", "old", "spring", "summer", "autumn", "winter", "morning", "night"];
  const O = X.bond ?? {}, G = ["add", "done", "serve", "bet", "gift", "hand", "give"];
  keys(".bond", O, ["gain", "levels", "talks", "hands"]); keys(".bond.gain", O.gain, G);
  for (const k of G) if (!(O.gain?.[k] > 0 && O.gain[k] <= 30)) err(`.bond.gain.${k}`, "0 ~ 30");
  if (O.levels?.length !== 10) err(".bond.levels", "十级，和 part_pair.ts 的 PAIR_PERKS 先后对上");
  (O.levels ?? []).forEach((l, i) => {
    keys(`.bond.levels.${i + 1}`, l, ["need", "name", "perk"]);
    word(`.bond.levels.${i + 1}`, l.name, 6, []); word(`.bond.levels.${i + 1}`, l.perk, 20, []);
    if (i ? !(l.need > O.levels[i - 1].need) : l.need !== 0) err(`.bond.levels.${i + 1}`, "need 从 0 起，一级比一级高");
  });
  for (const [k, least] of [["talks", 16], ["hands", 6]]) {
    if (!(O[k]?.length >= least)) err(`.bond.${k}`, `至少 ${least} 对`);
    for (const p of O[k] ?? []) {
      if (p?.length !== 2 && !(k === "talks" && p?.length === 3)) err(`.bond.${k}`, `一对两句（${p}）`);
      if (p?.[2] && !WHEN.includes(p[2])) err(`.bond.${k}`, `什么时候说：${WHEN.join("、")}（${p[2]}）`);
      for (const t of (p ?? []).slice(0, 2)) word(`.bond.${k}`, t, 17, k === "talks" ? ["{t}", "{w}", "{n}"] : []);
      if (/\{[tw]\}/.test(p?.[1] ?? "")) err(`.bond.${k}`, `名字写在头半句里（${p}）`);
    }
  }
  for (const l of ["music", "paint"]) {
    if (!(X.again?.[l]?.length >= 3)) err(`.again.${l}`, "至少三句");
    for (const t of X.again?.[l] ?? []) { word(`.again.${l}`, t, 46, ["{a}", "{b}", "{w}"]); if (!t.includes("{w}")) err(`.again.${l}`, `写上 {w}（${t}）`); }
  }
  for (const k of ["learn", "instead"]) {
    if (!(X[k]?.length >= 3)) err(`.${k}`, "至少三句");
    for (const t of X[k] ?? []) { word(`.${k}`, t, 46, ["{a}", "{b}", "{w}"]); if (!t.includes("{w}")) err(`.${k}`, `写上 {w}（${t}）`); }
  }
  for (const l of new Set([...lines, ...Object.keys(X.orders ?? {})])) {
    if (!lines.includes(l)) err(`.orders.${l}`, "没有这条线");
    if (!(X.orders?.[l]?.length >= 3)) err(`.orders.${l}`, "跟 TA 点的，每条线至少三样");
    for (const o of X.orders?.[l] ?? []) { word(`.orders.${l}`, o?.[0], 9, []); word(`.orders.${l}`, o?.[1], 46, ["{a}", "{b}", "{w}"]); if (!o?.[1]?.includes("{w}")) err(`.orders.${l}`, `送到那句写上 {w}（${o?.[1]}）`); }
  }
  for (const l of lines) if (!(X.chat?.[l]?.length >= 5) && list.some((k) => k.line === l)) err(`.chat.${l}`, "挨着做的时候说的，每条线至少五句");
  for (const l of Object.keys(X.chat ?? {})) { if (!lines.includes(l) && !list.some((k) => k.id === l)) err(`.chat.${l}`, "既不是一条线，也不是一样爱好"); for (const t of X.chat[l]) word(`.chat.${l}`, t, 12, []); }
}
