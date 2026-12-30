// content/careers.yaml、content/shops.yaml 的校验（build-content.mjs 调）。规矩见 docs/WORK.md，字段说明写在两份 yaml 的头上。
const FX = { r: [-3, 5], mood: [-10, 12], money: [-10, 10], xp: [0, 25], perf: [-20, 20], spark: null };
const TILL = { mood: FX.mood, money: FX.money, xp: FX.xp, guests: [10, 150], spark: null };
const WHO = ["boss", "mate", "foe"];
/** 规则代码（server/src/career.ts）打的标记 */
const GIVES = ["wk_lead", "wk_hand", "wk_star", "wk_star3", "wk_pal", "wk_rival", "wk_moved", "wk_open", "wk_two", "wk_goods", "wk_taught", "wk_big", "wk_regular", "wk_great", "wk_great2", "wk_crew", "wk_let", "wk_hard", "wk_off", "wk_ahead"];

/** 句尾没标点的补一个句号（清单里写着省事） */
const dot = (t) => (typeof t === "string" && !/[。？！…]$/.test(t) ? t + "。" : t);

export function readWork({ careers, shops, pupils, greats, forks, known, ahead, slots, pursuits, produced, errors, checkKeys }) {
  const jobs = pursuits.filter((p) => p.line === "work"), wayOf = new Map(jobs.map((p) => [p.id, new Set(p.ways.map((w) => w.id))])), ids = new Set(pursuits.map((p) => p.id));
  const word = (at, t, max) => {
    if (typeof t !== "string" || !t.trim() || [...t].length > max) errors.push(`${at}: 1 ~ ${max} 个字（${t}）`);
    else if (/[她]|(?<!吉)他/.test(t)) errors.push(`${at}: 不写他 / 她（${t}）`);
  };
  const need = (at, n = {}) => {
    checkKeys(at, n, ["any", "say", "money"]);
    word(`${at}.say`, n.say, 20);
    if (n.any !== undefined && !(Array.isArray(n.any) && n.any.length)) errors.push(`${at}.any: 标记的列表，不要就不写`);
    if (n.money !== undefined && !(n.money > 0 && n.money <= 100)) errors.push(`${at}.money: 0 ~ 100`);
    return { any: n.any ?? [], say: n.say, ...(n.money ? { money: n.money } : {}) };
  };
  const side = (at, o, FX_ = FX) => {
    if (!Array.isArray(o) || o.length !== 3) { errors.push(`${at}: [按钮, 回话, { … }]`); return null; }
    word(`${at}[0]`, o[0], 8);
    word(`${at}[1]`, o[1], 28);
    checkKeys(`${at}[2]`, o[2], Object.keys(FX_));
    for (const [k, v] of Object.entries(o[2] ?? {})) if (FX_[k] ? !(typeof v === "number" && v >= FX_[k][0] && v <= FX_[k][1]) : v !== true) errors.push(`${at}[2].${k}: ${FX_[k] ? FX_[k].join(" ~ ") : "只能写 true"}`);
    return { label: o[0], text: dot(o[1]), fx: o[2] ?? {} };
  };
  // 大活：一行两件，数着步子（greats.yaml）
  const titles = new Set();
  const greatsOf = (id) => {
    const list = greats[id] ?? [];
    if (list.length !== 2) errors.push(`greats.yaml#${id}: 两件`);
    return list.map((g, i) => {
      const at = `greats.yaml#${id}[${i}]`;
      checkKeys(at, g, ["name", "steps", "snag", "end"]);
      word(`${at}.name`, g.name, 8);
      if (titles.has(g.name)) errors.push(`${at}.name: 重名（${g.name}）`);
      titles.add(g.name);
      if (g.steps?.length !== 4) errors.push(`${at}.steps: 四步`);
      for (const x of g.steps ?? []) word(`${at}.steps`, x, 24);
      if (g.snag?.length !== 3) errors.push(`${at}.snag: [怎么回事, [按钮, 回话], [按钮, 回话]]`);
      word(`${at}.snag`, g.snag?.[0], 30);
      const pick = [1, 2].map((n) => { word(`${at}.snag[${n}]`, g.snag?.[n]?.[0], 8); word(`${at}.snag[${n}]`, g.snag?.[n]?.[1], 28); return { label: g.snag?.[n]?.[0], text: dot(g.snag?.[n]?.[1]) }; });
      if (g.end?.length !== 2) errors.push(`${at}.end: 两句`);
      for (const x of g.end ?? []) word(`${at}.end`, x, 40);
      return { name: g.name, steps: (g.steps ?? []).map(dot), snag: g.snag?.[0], a: pick[0], b: pick[1], end: (g.end ?? []).map(dot) };
    });
  };
  // 两条路：带人的三个人，磨手艺的四件难题（forks.yaml）
  const names = new Set();
  const forkOf = (id) => {
    const f = forks[id] ?? {}, at = `forks.yaml#${id}`;
    checkKeys(at, f, ["crew", "hard", "off"]);
    if (f.off?.length !== 5) errors.push(`${at}.off: 五句`);
    for (const t of f.off ?? []) word(`${at}.off`, t, 30);
    const rows = (what, n, lens) => {
      if (f[what]?.length !== n) errors.push(`${at}.${what}: ${n} 条`);
      return (f[what] ?? []).map((x, i) => {
        if (x.length !== 4) errors.push(`${at}.${what}[${i}]: 四样`);
        x.forEach((t, j) => word(`${at}.${what}[${i}][${j}]`, t, lens[j]));
        if (names.has(x[0])) errors.push(`${at}.${what}[${i}]: 重名（${x[0]}）`);
        names.add(x[0]);
        return x.map((t, j) => (j ? dot(t) : t));
      });
    };
    return { crew: rows("crew", 3, [2, 30, 40, 40]), hard: rows("hard", 4, [8, 30, 30, 40]), off: (f.off ?? []).map(dot) };
  };
  // 干活碰上的老熟人：一行两位，一人五回（known.yaml）
  const knownOf = (id) => {
    const list = known[id] ?? [];
    if (list.length !== 2) errors.push(`known.yaml#${id}: 两位`);
    return list.map((x, i) => {
      const at = `known.yaml#${id}[${i}]`;
      checkKeys(at, x, ["who", "says"]);
      word(`${at}.who`, x.who, 6);
      if (x.says?.length !== 5) errors.push(`${at}.says: 五回`);
      return { who: x.who, says: (x.says ?? []).map((t, j) => (word(`${at}.says[${j}]`, t, 40), dot(t))) };
    });
  };
  // 前头的人：一行五位，各三句；后头的人各行共用（ahead.yaml）
  const front = new Set();
  const aheadOf = (id) => {
    const a = ahead.careers?.[id] ?? {}, at = `ahead.yaml#${id}`;
    checkKeys(at, a, ["crown", "list"]);
    word(`${at}.crown`, a.crown, 9);
    if (a.list?.length !== 5) errors.push(`${at}.list: 五位`);
    return { crown: a.crown, ahead: (a.list ?? []).map((x, i) => {
      if (x.length !== 4) errors.push(`${at}.list[${i}]: [叫什么, 听说, 走到一半, 赶上那天]`);
      x.forEach((t, j) => word(`${at}.list[${i}][${j}]`, t, j ? 40 : 6));
      if (front.has(x[0])) errors.push(`${at}.list[${i}]: 重名（${x[0]}）`);
      front.add(x[0]);
      return x.map((t, j) => (j ? dot(t) : t));
    }) };
  };
  checkKeys("ahead.yaml", ahead, ["behind", "careers"]);
  if (!(ahead.behind?.length >= 10)) errors.push("ahead.yaml#behind: 至少十句");
  const long = (t) => (t ?? "").replace(/\{(\w+)\}/g, (all, k) => (slots?.[k] ?? [all]).reduce((a, b) => ([...b].length > [...a].length ? b : a)));
  for (const [i, t] of (ahead.behind ?? []).entries()) word(`ahead.yaml#behind[${i}]`, long(t), 46);
  for (const id of Object.keys(ahead.careers ?? {})) if (!wayOf.has(id)) errors.push(`ahead.yaml: 没有这一行 "${id}"`);
  for (const id of Object.keys(known)) if (!wayOf.has(id)) errors.push(`known.yaml: 没有这一行 "${id}"`);
  for (const id of Object.keys(forks)) if (!wayOf.has(id)) errors.push(`forks.yaml: 没有这一行 "${id}"`);
  for (const id of Object.keys(greats)) if (!wayOf.has(id)) errors.push(`greats.yaml: 没有这一行 "${id}"`);
  const seen = new Set();
  const outCareers = careers.map((k) => {
    const at = `careers.yaml#${k.id}`;
    checkKeys(at, k, ["id", "flags", "all", "need", "kin", "in", "out", "people", "review", "seat", "fork", "ways", "small", "days", "beats"]);
    if (!wayOf.has(k.id) || seen.has(k.id)) errors.push(`${at}: 要在 pursuits/work.yaml 里有同名的一行，不许重`);
    seen.add(k.id);
    if (!(Array.isArray(k.flags) && k.flags.every((f) => /^(job|mu)_[a-z]+$/.test(f)))) errors.push(`${at}.flags: 主线认这一行的 job_ 标记`);
    for (const f of k.flags ?? []) produced.add(f);
    for (const h of k.kin ?? []) if (!ids.has(h)) errors.push(`${at}.kin: 没有爱好 "${h}"`);
    word(`${at}.in`, k.in, 40);
    word(`${at}.out`, k.out, 40);
    checkKeys(`${at}.people`, k.people, [...WHO, "old"]);
    if (k.people?.old !== undefined) { if (!(k.people.old[0] >= 7 && k.people.old[0] <= 10)) errors.push(`${at}.people.old: [几级起改口（7 ~ 10）, 改叫什么]`); word(`${at}.people.old`, k.people.old[1], 4); }
    for (const w of WHO) word(`${at}.people.${w}`, k.people?.[w], 4);
    checkKeys(`${at}.review`, k.review, ["name", "good", "fair", "poor"]);
    word(`${at}.review.name`, k.review?.name, 5);
    for (const g of ["good", "fair", "poor"]) word(`${at}.review.${g}`, k.review?.[g], 40);
    if (!Array.isArray(k.seat) || k.seat.length !== 4) errors.push(`${at}.seat: [叫什么, 先到八级的那句, 让对头先到的那句, 十级又空出来的那句]`);
    for (const [i, x] of (k.seat ?? []).entries()) word(`${at}.seat[${i}]`, x, i ? 40 : 8);
    checkKeys(`${at}.fork`, k.fork, ["text", "lead", "hand"]);
    word(`${at}.fork.text`, k.fork?.text, 30);
    const fork = { text: k.fork?.text };
    for (const w of ["lead", "hand"]) {
      const f = k.fork?.[w];
      if (!Array.isArray(f) || f.length !== 3 || f[2]?.length !== 3) { errors.push(`${at}.fork.${w}: [按钮, 回话, [八级, 九级, 十级的叫法]]`); continue; }
      word(`${at}.fork.${w}[0]`, f[0], 8);
      word(`${at}.fork.${w}[1]`, f[1], 28);
      for (const r of f[2]) word(`${at}.fork.${w}[2]`, r, 9);
      fork[w] = { label: f[0], text: dot(f[1]), ranks: f[2] };
      for (const y of k.ways?.[w] ?? []) if (!wayOf.get(k.id)?.has(y)) errors.push(`${at}.ways.${w}: work.yaml 里没有这种干法 "${y}"`);
      if (!(k.ways?.[w]?.length >= 3)) errors.push(`${at}.ways.${w}: 至少三种`);
    }
    for (const w of WHO) {
      if (!(k.small?.[w]?.length >= 3)) errors.push(`${at}.small.${w}: 至少三句`);
      for (const t of k.small?.[w] ?? []) word(`${at}.small.${w}`, t, 24);
    }
    if (!(k.days?.length >= 3)) errors.push(`${at}.days: 大日子至少三个`);
    const days = (k.days ?? []).map((d, i) => {
      if (d.length !== 6) errors.push(`${at}.days[${i}]: [叫什么, 早上那句, 办得漂亮, 办得凑合, 下一年早上那句, 下一年办得漂亮]`);
      word(`${at}.days[${i}]`, d[0], 7);
      word(`${at}.days[${i}].in`, d[1], 24);
      word(`${at}.days[${i}].in`, d[4], 24);
      for (const j of [2, 3, 5]) word(`${at}.days[${i}]`, d[j], 40);
      return { name: d[0], in: [d[1], d[4]], good: [dot(d[2]), dot(d[5])], fair: dot(d[3]) };
    });
    const count = { boss: 0, mate: 0, foe: 0 };
    let last = 0;
    const beats = (k.beats ?? []).map((b, i) => {
      const z = `${at}.beats[${i}]`;
      checkKeys(z, b, ["who", "lv", "text", "a", "b"]);
      if (!WHO.includes(b.who)) errors.push(`${z}.who: ${WHO.join(" / ")}`);
      if (!(Number.isInteger(b.lv) && b.lv >= last && b.lv <= 9)) errors.push(`${z}.lv: 0 ~ 9，不比前一件低`);
      last = b.lv;
      const text = Array.isArray(b.text) ? b.text : [b.text];
      if (text.length > 2 || (text.length === 2 && !count[b.who])) errors.push(`${z}.text: 一句，或者两句（这个人前头来过才能写两句）`);
      for (const t of text) word(`${z}.text`, t, 30);
      count[b.who]++;
      return { who: b.who, lv: b.lv, text: text.map(dot), a: side(`${z}.a`, b.a), b: side(`${z}.b`, b.b) };
    });
    if (count.mate < 2 || count.foe < 2 || count.boss < 2) errors.push(`${at}.beats: 三个人各至少来两回`);
    return { id: k.id, flags: k.flags, ...(k.all ? { all: true } : {}), need: need(`${at}.need`, k.need), kin: k.kin ?? [], in: k.in, out: k.out, people: k.people, review: { name: k.review?.name, good: dot(k.review?.good), fair: dot(k.review?.fair), poor: dot(k.review?.poor) }, seat: (k.seat ?? []).map((x, i) => (i ? dot(x) : x)), fork, ways: k.ways, small: k.small, days, beats, greats: greatsOf(k.id), ...forkOf(k.id), known: knownOf(k.id), ...aheadOf(k.id) };
  });
  for (const p of jobs) if (!seen.has(p.id)) errors.push(`careers.yaml: 少了 "${p.id}"（pursuits/work.yaml 里有这一行）`);
  const kinds = new Set();
  const outShops = shops.map((k) => {
    const at = `shops.yaml#${k.id}`;
    checkKeys(at, k, ["id", "name", "sign", "need", "cost", "also", "goods", "guests", "show", "grow", "regulars"]);
    if (k.show) {
      checkKeys(`${at}.show`, k.show, ["line", "p", "tags", "say"]);
      const from = pursuits.filter((p) => (k.show.p ? p.id === k.show.p : p.line === k.show.line)), tags = new Set(from.flatMap((p) => p.ways.flatMap((w) => (w.makes ?? []).map((m) => m.tag))));
      for (const x of k.show.tags ?? []) if (!tags.has(x)) errors.push(`${at}.show.tags: ${k.show.p ?? k.show.line} 没有 "${x}" 这一类作品`);
      if (k.show.say?.length !== 3) errors.push(`${at}.show.say: 三句`);
      for (const x of k.show.say ?? []) { word(`${at}.show.say`, x, 28); if (!x.includes("{作品}")) errors.push(`${at}.show.say: 带上 {作品}`); }
    }
    if (!/^[a-z]+$/.test(k.id ?? "") || kinds.has(k.id)) errors.push(`${at}: id 小写字母，不许重`);
    kinds.add(k.id);
    word(`${at}.name`, k.name, 5);
    if (!k.sign?.includes("{字}") || [...k.sign].length > 10) errors.push(`${at}.sign: 带 {字}，十个字以内`);
    if (!(k.cost > 0 && k.cost <= 100)) errors.push(`${at}.cost: 0 ~ 100`);
    if (k.also !== undefined && !seen.has(k.also)) errors.push(`${at}.also: 没有这一行 "${k.also}"`);
    if (k.goods?.length !== 5) errors.push(`${at}.goods: 五样`);
    for (const g of k.goods ?? []) { word(`${at}.goods`, g[0], 8); word(`${at}.goods`, g[1], 40); }
    if (!(k.guests?.length >= 4)) errors.push(`${at}.guests: 至少四位`);
    for (const g of k.guests ?? []) word(`${at}.guests`, g, 24);
    if (k.grow?.length !== 3) errors.push(`${at}.grow: 三步，每步 [名字, 一句, 价]`);
    for (const [i, g] of (k.grow ?? []).entries()) { word(`${at}.grow`, g[0], 8); word(`${at}.grow`, g[1], 40); if (!(g[2] > (k.grow[i - 1]?.[2] ?? 0) && g[2] <= 100)) errors.push(`${at}.grow[${i}]: 价一步比一步高，100 以内`); }
    if (k.regulars?.length !== 2) errors.push(`${at}.regulars: 两位`);
    const regulars = (k.regulars ?? []).map((r) => {
      checkKeys(`${at}.regulars`, r, ["who", "beats"]);
      word(`${at}.regulars.who`, r.who, 6);
      if (r.beats?.length !== 3) errors.push(`${at}.regulars#${r.who}: 来三回`);
      return { who: r.who, beats: (r.beats ?? []).map((b, i) => {
        const z = `${at}.regulars#${r.who}[${i}]`, text = Array.isArray(b.text) ? b.text : [b.text];
        checkKeys(z, b, ["text", "a", "b"]);
        if (text.length !== (i ? 2 : 1)) errors.push(`${z}.text: 头一回一句，往后两句（看上回挑了哪样）`);
        for (const t of text) word(`${z}.text`, t, 30);
        return { text: text.map(dot), a: side(`${z}.a`, b.a, TILL), b: side(`${z}.b`, b.b, TILL) };
      }) };
    });
    return { id: k.id, name: k.name, sign: k.sign, need: need(`${at}.need`, k.need), cost: k.cost, ...(k.also ? { also: k.also } : {}), goods: (k.goods ?? []).map((g) => ({ title: g[0], text: g[1] })), guests: k.guests, ...(k.show ? { show: k.show } : {}), grow: (k.grow ?? []).map((g) => ({ title: g[0], text: dot(g[1]), cost: g[2] })), regulars };
  });
  for (const x of [...outCareers, ...outShops]) for (const f of x.need.any) {
    const m = /^pu_([a-z]+)_(\d+)$/.exec(f);
    if (m ? !ids.has(m[1]) || +m[2] < 1 || +m[2] > 10 : !produced.has(f) && !/^(sk|pl|maj)_/.test(f)) errors.push(`${x.id}.need.any: 没人给的标记 "${f}"`);
  }
  for (const f of [...GIVES, "own_shop"]) produced.add(f);
  const named = new Set();
  const outPupils = pupils.map((k) => {
    const at = `pupils.yaml#${k.id}`;
    checkKeys(at, k, ["id", "name", "in", "steps", "out", "back"]);
    if (!/^[a-z]+$/.test(k.id ?? "") || named.has(k.id)) errors.push(`${at}: id 用小写字母，不许重`);
    named.add(k.id);
    word(`${at}.name`, k.name, 3);
    if (k.steps?.length !== 4) errors.push(`${at}.steps: 四步`);
    for (const [i, x] of [k.in, ...(k.steps ?? []), k.out].entries()) word(`${at}[${i}]`, x, 40);
    word(`${at}.back`, k.back, 24);
    return { name: k.name, in: dot(k.in), steps: (k.steps ?? []).map(dot), out: dot(k.out), back: k.back };
  });
  if (pupils.length < 6) errors.push("pupils.yaml: 至少六个，不然教着教着就重了");
  return { careers: outCareers, shops: outShops, pupils: outPupils, behind: ahead.behind ?? [], gives: GIVES };
}
