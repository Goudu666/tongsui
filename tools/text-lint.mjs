#!/usr/bin/env node
// 文风和重复度检查：把 docs/tianjin_style.md 里数得出来的那几条（字数、方言词预算、刻意的征兆、mirror 的称呼、年份和牌子）
// 一条条数出来，再把「第五遍测试」能量化的部分量出来：全库重名的标题 / 回忆 / 提示，几乎一样的正文，高频套话，
// 开头扎堆，一世里读到的重复，两世之间有多像。
//
// 读的是生成好的 client/data/content.json（先 npm run content）。
//
//   node tools/text-lint.mjs                         全库体检：旧文字只报不拦（手册 §4.1：旧事件不专门回头压）
//   node tools/text-lint.mjs --base origin/main      评审用：只看这个分支新写、改过的文字；硬规则不过退出码 1
//   node tools/text-lint.mjs --seen seen.json        加上「一世里」的量：seen.json 由 node tools/balance.mjs --lives 200 --quiet --seen seen.json 生成
//   --json out.json  把结果写成 JSON     --top N  每类列前 N 条（默认 12）     --all  全列     --strict  全库体检时硬规则不过也退出码 1
//
// 硬规则（error）：字数上限、旁白和选项里的方言词、一个事件两个以上方言词、小词表以外的天津话、mirror 里的「你爸 / 你妈 / 周婶」、
// 年份、真实牌子。提醒（warn）：刻意的征兆、说情和总结、中年以后的具体科技、地标、一件事里两样本地东西、和别的事重名或几乎一样、
// 用了全库已经用烂的套话、开头扎堆。提醒要人看一眼再定，不拦合并。
import { readFileSync, writeFileSync, readdirSync, statSync, existsSync } from "node:fs";
import { execFileSync } from "node:child_process";
import { join, dirname, relative } from "node:path";
import { fileURLToPath } from "node:url";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const argv = process.argv.slice(2);
const opt = (name, dflt = null) => { const i = argv.indexOf(`--${name}`); return i >= 0 && argv[i + 1] && !argv[i + 1].startsWith("--") ? argv[i + 1] : dflt; };
const flag = (name) => argv.includes(`--${name}`);
const BASE = opt("base");
const SEEN = opt("seen");
const JSON_OUT = opt("json");
const TOP = flag("all") ? Infinity : Number(opt("top", 12));
const STRICT = flag("strict");

// ---------- 规则表（出处：docs/tianjin_style.md） ----------
// §4.1、§9.1 字数上限。正文按阶段
const TEXT_MAX = { childhood: 60, teen: 55, young: 50, middle: 45, old: 30 };
const FIELD_MAX = { hint: 15, title: 7, option: 15, resonance: 48, memory: 8, dissonance: 47, next: 15, intro: 24, lock: 12, after: 30 };
// §13 小词表：街坊对白里只能用这几个，一个事件至多一个。「嘛」只算当「什么」讲的（嘛事、为嘛、吃嘛），
// 句末的语气词（是嘛。）和「干嘛」是普通话，不算
const ALLOWED = [["您了", /您了/gu], ["得嘞", /得嘞/gu], ["倍儿", /倍儿/gu], ["哏儿", /哏儿/gu], ["甭", /甭/gu], ["嘛", /为嘛|(?<!干)嘛(?=\p{Script=Han})/gu]];
// §13 末尾「写手可以知道，默认不写进游戏」的那些，和常见的刻意天津话
const BANNED = [
  [/(?<![中简媒])介(?![绍意入于质词面子壳胄怀])/u, "介（这）"], [/崴泥/u, "崴泥"], [/打镲/u, "打镲"], [/拔创/u, "拔创"], [/褶子了/u, "褶子了"], [/话匣子/u, "话匣子"],
  [/嘛玩意/u, "嘛玩意"], [/嘛钱/u, "嘛钱"], [/老鼻子/u, "老鼻子"], [/逗闷子/u, "逗闷子"], [/起腻/u, "起腻"], [/末了儿/u, "末了儿"],
  [/坐地炮/u, "坐地炮"], [/白不呲咧/u, "白不呲咧"], [/卫嘴子/u, "卫嘴子"], [/二他妈妈/u, "二他妈妈"], [/齁(?=[咸甜])/u, "齁咸/齁甜"],
  [/(^|[「，。！？])好么/u, "好么"], [/嚯/u, "嚯"], [/您呐/u, "您呐"], [/姐姐们儿/u, "姐姐们儿"], [/结了(?=[。！」])/u, "结了（完了）"],
];
// §1.3 刻意的征兆
const STAGEY = [
  [/话说|且说|列位|看官|书接上回|下回分解/u, "说书腔"],
  [/外号|绰号|人称/u, "外号"],
  [/绝活/u, "报绝活"],
  [/天津人/u, "「天津人……」下判断"],
  [/包袱|贯口|捧哏|逗哏|砸挂|现挂|垫话|使活|柳活/u, "相声行话"],
  [/老例儿|讲究/u, "讲究和老例儿（手册 §1.2 只留二月二）"],
];
// §4.2 说事不说情；不总结、不升华
const TELLING = /难过|伤心|开心|高兴|感动|心酸|心疼|温暖|暖暖|幸福|孤独|寂寞|怀念|感慨|失落|委屈|欣慰|惆怅|遗憾|愧疚|默默|心里一暖|心头一热|眼眶|热泪|泪水/gu;
const SUMMING = /多年以后|多年后.{0,8}(才|终于)|(才|终于)(明白|懂得|懂了)|原来.{0,10}(就是|才是)|这就是|也许这就是|那一刻|仿佛|似乎|岁月|时光|青春|命运/gu;
// §12 不写年份；§7 中年以后不写具体科技
const YEAR = /(19|20)\d\d\s*年(?!级)|[一二][九〇零][一二三四五六七八九〇零]{2}年|[五六七八九]十年代|\d0\s*年代/u;
const LATE_TECH = /手机|微信|电脑|视频|直播|网购|扫码|二维码|平板|朋友圈|短信|互联网|外卖|智能|APP|App/gu;
// §12 不点名真实店铺、品牌；§10 不做地标打卡
const BRANDS = /狗不理|十八街|耳朵眼|桂发祥|起士林|劝业场|天津之眼|肯德基|麦当劳|可口可乐|百事可乐|大白兔|健力宝|娃哈哈|小霸王|任天堂|诺基亚|摩托罗拉|淘宝|支付宝|QQ|山海关汽水|海河牛奶|飞鸽牌|永久牌|凤凰牌|红双喜/gu;
const LANDMARKS = /古文化街|五大道|意式风情区|瓷房子|鼓楼|狮子林桥|解放桥|天塔|水上公园|滨江道|食品街|大悲院|望海楼|西开教堂|小白楼|和平路/gu;
// §1.2 本地才有的东西：一个事件至多一样（一套煎饼果子连同果子、果篦儿、鸡蛋算一样）
const LOCAL = [
  ["煎饼果子", /煎饼|果篦儿|果箅儿|鏊子/u], ["嘎巴菜", /嘎巴菜|锅巴菜/u], ["糖堆儿", /糖堆儿/u], ["炸糕", /炸糕/u], ["熬鱼", /熬鱼|熬小鱼|贴饽饽/u],
  ["二月二", /二月二|龙抬头/u], ["大麻花", /麻花/u], ["皮皮虾", /皮皮虾/u], ["面茶", /面茶/u], ["茶汤", /茶汤/u], ["相声", /相声/u],
];
// §4.4 mirror 里两个人读同一段字：不写「你爸」「你妈」，有主的街坊只按身份叫
const YOUR_KIN = /你(?![们俩])(爸|妈|家|爷爷|奶奶|姥姥|姥爷|老爹|老妈|哥哥|姐姐)/gu;
const KIN_TITLE = "婶|叔|姨|爷|奶奶|大爷|大妈|大娘|师傅|老师|阿姨|伯";

// ---------- 读内容 ----------
function loadContent(ref) {
  if (!ref) return JSON.parse(readFileSync(join(root, "client/data/content.json"), "utf8"));
  const raw = execFileSync("git", ["show", `${ref}:client/data/content.json`], { cwd: root, maxBuffer: 1 << 29 }).toString();
  return JSON.parse(raw);
}
function staleWarning() {
  const out = join(root, "client/data/content.json");
  if (!existsSync(out)) return "没有 client/data/content.json，先 npm run content";
  const t = statSync(out).mtimeMs;
  const walk = (d) => readdirSync(d, { withFileTypes: true }).flatMap((e) => (e.isDirectory() ? walk(join(d, e.name)) : e.name.endsWith(".yaml") ? [join(d, e.name)] : []));
  const newer = walk(join(root, "content")).filter((f) => statSync(f).mtimeMs > t + 1000);
  return newer.length ? `content/ 里有 ${newer.length} 个文件比 content.json 新（${newer.slice(0, 3).map((f) => relative(root, f)).join("、")}），先 npm run content` : null;
}
// id → content/ 里的 文件:行，方便点过去
function indexSources() {
  const idx = new Map();
  const walk = (d) => readdirSync(d, { withFileTypes: true }).flatMap((e) => (e.isDirectory() ? walk(join(d, e.name)) : e.name.endsWith(".yaml") ? [join(d, e.name)] : []));
  for (const f of walk(join(root, "content")).sort()) {
    const lines = readFileSync(f, "utf8").split("\n");
    lines.forEach((l, i) => { const m = /^\s*-?\s*id:\s*["']?([\w.-]+)/.exec(l); if (m && !idx.has(m[1])) idx.set(m[1], `${relative(root, f)}:${i + 1}`); });
  }
  return idx;
}

// 每个「单元」是一件事（或一条结局、一封信的一行……），带着它所有要给人读的字段
function collect(C) {
  const U = [];
  const add = (src, id, meta, fields) => U.push({ key: `${src}:${id}`, src, id, ...meta, fields: fields.filter((f) => typeof f.text === "string" && f.text.trim()) });
  const evFields = (e) => {
    const fs = [{ f: "hint", role: "hint", text: e.hint }, { f: "title", role: "title", text: e.title }, { f: "text", role: "text", text: e.text }, { f: "text_ta", role: "text", text: e.textTa }];
    if (e.next) fs.push({ f: "next", role: "next", text: e.next });
    for (const o of e.options ?? []) {
      fs.push({ f: `options.${o.id}`, role: "option", text: o.text });
      if (o.after) fs.push({ f: `options.${o.id}.after`, role: "after", text: o.after }); // 下文（content/after/*.yaml）：和旁白一样守说事不说情
      if (o.lock) fs.push({ f: `options.${o.id}.lock`, role: "lock", text: o.lock });
      for (const [fl, t] of Object.entries(o.lockBy ?? {})) fs.push({ f: `options.${o.id}.lockBy.${fl}`, role: "lock", text: t });
    }
    for (const [oid, r] of Object.entries(e.resonance ?? {})) {
      fs.push({ f: `resonance.${oid}`, role: "resonance", text: r.text });
      if (r.memory) fs.push({ f: `resonance.${oid}.memory`, role: "memory", text: r.memory });
    }
    if (e.dissonance?.text) fs.push({ f: "dissonance", role: "dissonance", text: e.dissonance.text });
    for (const [o, r] of Object.entries(e.anyone ?? {})) fs.push({ f: `anyone.${o}`, role: "dissonance", text: r.text });
    for (const [gi, g] of (e.grades ?? []).entries()) if (g.label) fs.push({ f: `grades[${gi}]`, role: "grade", text: g.label });
    return fs;
  };
  for (const e of C.events ?? []) add("event", e.id, { kind: e.kind, stage: e.stage, shared: e.kind === "mirror", milestone: e.kind === "milestone" }, evFields(e));
  for (const e of C.story?.events ?? []) add("story", e.id, { kind: e.kind, stage: e.stage, shared: e.kind === "mirror", beat: `${e.chapter}.${e.beat}`, replaces: e.replaces ?? [] }, evFields(e));
  for (const ch of C.story?.chapters ?? []) add("chapter", ch.id, { kind: "chapter" }, [{ f: "title", role: "title", text: ch.title }, { f: "intro", role: "intro", text: ch.intro }]);
  for (const e of C.eras?.events ?? []) add("era", e.id, { kind: "era", shared: true }, [{ f: "title", role: "title", text: e.title }, { f: "text", role: "prose", text: e.text }]);
  for (const e of C.endings?.pair ?? []) add("ending", e.id, { kind: "ending", shared: true }, [{ f: "title", role: "title", text: e.title }, { f: "text", role: "prose", text: e.text }]);
  for (const e of C.endings?.lives ?? []) add("ending", e.id, { kind: "ending" }, [{ f: "title", role: "title", text: e.title }, { f: "text", role: "prose", text: e.text }]);
  for (const [k, lines] of Object.entries(C.letters?.lines ?? {})) lines.forEach((t, i) => add("letter", `${k}[${i}]`, { kind: "letter" }, [{ f: "line", role: "prose", text: t }]));
  // 重场戏（content/drama.yaml）：一场一个单元。信和纸条是小孩自己写的，按对白看
  const dramaText = (it, f) => {
    if (it.any) return it.any.flatMap((x, i) => dramaText(x, `${f}.any[${i}]`));
    const q = (t) => (it.voice && !t.startsWith("「") ? `「${t}」` : t);
    const vals = [["say", it.say], ...["me", "ta", "pair"].flatMap((k) => Object.entries(it[k] ?? {}).map(([o, t]) => [`${k}.${o}`, t]))];
    return vals.flatMap(([k, t]) => [].concat(t ?? []).map((x) => ({ f: `${f}.${k}`, role: "drama", text: q(x) })));
  };
  for (const [id, d] of Object.entries(C.drama?.list ?? {})) add("drama", id, { kind: "drama" }, [
    ...["before", "after"].flatMap((k) => (d[k] ?? []).flatMap((it, i) => dramaText(it, `${k}[${i}]`))),
    ...["watch", "other"].flatMap((k) => Object.entries(d[k] ?? {}).flatMap(([o, v]) => [].concat(v).map((t) => ({ f: `${k}.${o}`, role: "drama", text: t })))), ...(d.wait ? [{ f: "wait", role: "drama", text: d.wait }] : [])]);
  (C.drama?.missed ?? []).forEach((l, i) => add("missed", String(i), { kind: "drama" }, ["late", "wait", "both"].filter((x) => l[x]).map((x) => ({ f: x, role: "drama", text: l[x] }))));
  for (const [name, r] of Object.entries(C.drama?.recall ?? {})) add("recall", name, { kind: "drama" }, Object.entries(r.as).map(([o, t]) => ({ f: o, role: "drama", text: t })));
  for (const r of C.remembered ?? []) add("remembered", r.id, { kind: "remembered", shared: r.who === "pair" }, [{ f: "title", role: "memory", text: r.title }, { f: "desc", role: "prose", text: r.desc }]);
  for (const h of C.heirlooms ?? []) add("heirloom", h.id, { kind: "heirloom" }, [{ f: "name", role: "name", text: h.name }, { f: "desc", role: "prose", text: h.desc }, { f: "hint", role: "prose", text: h.hint }]);
  for (const h of C.home?.items ?? []) add("home", h.id, { kind: "home" }, [{ f: "name", role: "name", text: h.name }, { f: "text", role: "prose", text: h.text }]);
  for (const f of C.families ?? []) add("family", f.id, { kind: "family" }, [{ f: "desc", role: "prose", text: f.desc }]);
  for (const a of C.map?.actions ?? []) if (a.together?.text) add("together", a.id, { kind: "together", shared: true }, [{ f: "text", role: "prose", text: a.together.text }, ...(a.together.more ?? []).map((l, i) => ({ f: `more[${i}]`, role: "prose", text: l.text }))]);
  for (const t of C.town?.things ?? []) for (const d of t.deeds) add("town", d.id, { kind: "town" }, [{ f: "act", role: "option", text: d.act }, ...[...d.says, ...(d.best ?? []).flatMap((b) => b.says), ...(d.nth ?? []).map((n) => n.says), ...(d.two ? [d.two.says] : [])].map((x, i) => ({ f: `says[${i}]`, role: "prose", text: x }))]);
  for (const t of C.talents ?? []) add("talent", t.id, { kind: "talent" }, [{ f: "desc", role: "prose", text: t.desc }]);
  return U;
}

// ---------- 小工具 ----------
const len = (s) => [...String(s)].length;
const QUOTE = /[「『“]([^」』”]*)[」』”]/gu;
const speech = (s) => [...String(s).matchAll(QUOTE)].map((m) => m[1]);
const narration = (s) => String(s).replace(QUOTE, "　");
const han = (s) => String(s).match(/\p{Script=Han}+/gu) ?? [];
const NARRATIVE = new Set(["text", "resonance", "dissonance", "prose", "hint", "intro", "after", "drama"]);
function grams(s, n) { const out = new Set(); for (const run of han(s)) { const cs = [...run]; for (let i = 0; i + n <= cs.length; i++) out.add(cs.slice(i, i + n).join("")); } return out; }
function jaccard(a, b) { if (!a.size || !b.size) return 0; let x = 0; const [s, l] = a.size < b.size ? [a, b] : [b, a]; for (const g of s) if (l.has(g)) x++; return x / (a.size + b.size - x); }
const dialectIn = (s) => {
  const hits = [];
  for (const [w, re] of ALLOWED) for (const _ of String(s).matchAll(re)) hits.push(w);
  for (const [re, name] of BANNED) if (re.test(s)) hits.push(`✗${name}`);
  return hits;
};

// ---------- 检查一个单元 ----------
function checkUnit(u, ctx) {
  const out = [];
  const push = (level, rule, f, msg) => out.push({ level, rule, key: u.key, id: u.id, field: f?.f ?? null, msg, text: f?.text ?? null });
  const fields = ctx.only ? u.fields.filter((f) => ctx.only.has(f.f)) : u.fields;
  const eventish = u.src === "event" || u.src === "story";
  const dialectHits = [];
  for (const f of u.fields) for (const sp of speech(f.text)) dialectHits.push(...dialectIn(sp));
  const unitDialect = dialectHits.length;
  for (const f of fields) {
    const t = f.text;
    // 字数
    if (eventish || u.src === "chapter") {
      const max = f.role === "text" ? TEXT_MAX[u.stage] : FIELD_MAX[f.role];
      if (max && len(t) > max) push("error", "字数", f, `${len(t)} 字，上限 ${max}${f.role === "text" ? `（${u.stage}）` : ""}`);
    }
    // 方言：旁白和选项一个也不用；对白里只用小词表
    const nar = narration(t);
    const narHits = dialectIn(nar);
    if (narHits.length) push("error", "方言", f, `${f.role === "option" ? "选项" : "旁白"}里有方言词：${narHits.map((w) => w.replace(/^✗/, "")).join("、")}`);
    for (const sp of speech(t)) for (const w of dialectIn(sp).filter((w) => w.startsWith("✗"))) push("error", "方言", f, `对白里用了小词表以外的天津话：${w.slice(1)}`);
    // 刻意的征兆
    for (const [re, name] of STAGEY) if (re.test(t)) push("warn", "刻意", f, name);
    if (/[！!]/u.test(nar) && NARRATIVE.has(f.role)) push("warn", "刻意", f, "旁白里用了感叹号");
    if (/^[「『]?(好么|嚯|哎呦|哎哟|嘿)/u.test(t)) push("warn", "刻意", f, "感叹词开头");
    if (NARRATIVE.has(f.role)) {
      const tell = [...new Set(nar.match(TELLING) ?? [])];
      if (tell.length) push("warn", "说情", f, `说情的词：${tell.join("、")}（手册 §4.2：说事不说情）`);
      const sum = [...new Set(nar.match(SUMMING) ?? [])];
      if (sum.length) push("warn", "总结", f, `总结、升华的口气：${sum.join("、")}（手册 §4.2 第 4 条）`);
    }
    // 年份、科技、牌子、地标
    if (YEAR.test(t)) push("error", "年份", f, `写了年份或年代：${t.match(YEAR)[0]}（手册 §12）`);
    if ((u.stage === "middle" || u.stage === "old") && eventish) {
      const tech = [...new Set(t.match(LATE_TECH) ?? [])];
      if (tech.length) push("warn", "年代", f, `中年以后写了具体科技：${tech.join("、")}（手册 §7 第 2 条）`);
    }
    const brands = [...new Set(t.match(BRANDS) ?? [])];
    if (brands.length) push("error", "牌子", f, `点了真实牌子或字号：${brands.join("、")}（手册 §12）`);
    const marks = [...new Set(t.match(LANDMARKS) ?? [])];
    if (marks.length) push("warn", "地标", f, `地标：${marks.join("、")}（手册 §10：不做地标打卡）`);
    // mirror：两个人读同一段字
    if (u.shared) {
      const kin = [...new Set(t.match(YOUR_KIN) ?? [])];
      if (kin.length) push("error", "称呼", f, `两个人一起读的字里写了 ${kin.join("、")}（手册 §4.4）`);
      const sur = [...new Set(t.match(ctx.surnameTitle) ?? [])];
      if (sur.length) push("error", "称呼", f, `两个人一起读的字里按姓叫了有主的街坊：${sur.join("、")}，改用身份（老板娘、修车爷爷、楼长）`);
    }
    if (f.role === "text" && eventish && (t.match(/[「『]/gu) ?? []).length > 1) push("warn", "对白", f, `正文里 ${(t.match(/[「『]/gu) ?? []).length} 句对白，手册 §9.1 最多一句`);
  }
  if (!ctx.only || fields.length) {
    if (unitDialect > 1 && eventish) push("error", "方言", null, `一个事件里 ${unitDialect} 个方言词（${dialectHits.join("、")}），手册 §1.2 至多一个`);
    const all = u.fields.map((f) => f.text).join("\n");
    const locals = LOCAL.filter(([, re]) => re.test(all)).map(([n]) => n);
    if (locals.length > 1 && eventish) push("warn", "本地", null, `一件事里 ${locals.length} 样本地东西：${locals.join("、")}（手册 §1.2 至多一样）`);
  }
  return out;
}

// ---------- 全库的重复 ----------
function corpusStats(U) {
  const st = {};
  // 重名：标题、回忆、提示（主线同一件的几个变体本来就同名，不算）
  const dup = (role, src) => {
    const m = new Map();
    for (const u of U) if (!src || src.includes(u.src)) for (const f of u.fields) if (f.role === role) {
      const k = f.text.trim();
      if (!m.has(k)) m.set(k, []);
      m.get(k).push(u);
    }
    return [...m].map(([text, us]) => ({ text, units: [...new Map(us.map((u) => [u.beat ? `beat:${u.beat}` : u.key, u])).values()] }))
      .map((x) => ({ ...x, units: x.units.filter((u) => !x.units.some((v) => v !== u && v.replaces?.includes(u.id))) }))
      .filter((x) => x.units.length > 1).sort((a, b) => b.units.length - a.units.length);
  };
  st.dupTitle = dup("title", ["event", "story"]);
  st.dupMemory = dup("memory");
  st.dupHint = dup("hint");
  st.dupOption = dup("option").filter((x) => x.units.length >= 4);
  // 几乎一样的正文（字的三连 Jaccard）
  const near = [];
  for (const role of ["text", "resonance", "dissonance", "prose"]) {
    const items = [];
    for (const u of U) for (const f of u.fields) if (f.role === role) items.push({ u, f, g: grams(f.text, 3) });
    for (let i = 0; i < items.length; i++) for (let j = i + 1; j < items.length; j++) {
      const a = items[i], b = items[j];
      if (a.u === b.u || (a.u.beat && a.u.beat === b.u.beat) || related(a.u, b.u)) continue;
      const s = jaccard(a.g, b.g);
      if (s >= 0.3) near.push({ sim: s, a: { key: a.u.key, id: a.u.id, field: a.f.f, text: a.f.text }, b: { key: b.u.key, id: b.u.id, field: b.f.f, text: b.f.text } });
    }
  }
  st.near = near.sort((x, y) => y.sim - x.sim);
  // 高频套话：旁白里 4~9 个字的片段，被多少件不同的事用过
  st.df = phraseDF(U);
  st.stock = maximalPhrases(st.df, stockMin);
  // 开头扎堆：正文头四个字
  const open = new Map();
  for (const u of U) for (const f of u.fields) if (f.role === "text") {
    const h = (han(f.text)[0] ?? "").slice(0, 3);
    if (len(h) < 3) continue;
    if (!open.has(h)) open.set(h, new Set());
    open.get(h).add(u.beat ? `beat:${u.beat}` : u.key);
  }
  st.openings = [...open].map(([h, s]) => ({ head: h, n: s.size })).filter((x) => x.n >= 6).sort((a, b) => b.n - a.n);
  // 收尾：正文、共鸣停在一句对白上的比例（手册 §1.3「每条结尾都想逗一下」）
  const ends = U.flatMap((u) => u.fields.filter((f) => f.role === "text" || f.role === "resonance"));
  st.quoteEnding = { n: ends.filter((f) => /[」』”][。！？]?\s*$/u.test(f.text)).length, of: ends.length };
  // 方言词的事件占比（手册 §1.2 不超过四分之一）
  const evs = U.filter((u) => u.src === "event" || u.src === "story");
  const withD = evs.filter((u) => u.fields.some((f) => speech(f.text).some((sp) => dialectIn(sp).length)));
  st.dialectShare = { n: withD.length, of: evs.length };
  // 习俗只留一处
  st.customs = U.filter((u) => u.fields.some((f) => /二月二|龙抬头/u.test(f.text))).map((u) => u.key);
  // 煎饼果子的规矩：正面写它的事一生一两回
  st.jianbingRule = U.filter((u) => u.fields.some((f) => /加(根)?肠|夹什么|只夹|上别处/u.test(f.text) && /煎饼|果子|果篦/u.test(u.fields.map((x) => x.text).join("")))).map((u) => u.key);
  return st;
}
// 主线的事顶替了随机池里的那件（replaces），两件本来就该像
const related = (a, b) => !!(a.replaces?.includes(b.id) || b.replaces?.includes(a.id));
// 跨词的碎片（的是同一、了一下午、里有人在）不算套话
const FRAGMENT = /^[的了着地得过是里上下也就都还又]|[的一在了着和跟把被给向]$/u;
// 越长的片段，用过几回就算扎眼：4 字 8 回、5 字 7 回、6 字 6 回、7 字 5 回、8 字以上 4 回
const stockMin = (g) => Math.max(4, 12 - len(g));
// 本来就天天见的地方和东西，用得多不算套话
const STOP = ["煎饼果子", "在楼道里", "车铺门口", "楼顶的鸽子", "对门的门", "叫上对门", "对门一块儿", "一块儿去", "在一块儿", "两个孩子", "传达室的大爷", "修车爷爷", "老板娘"];
function phraseDF(U, minN = 4, maxN = 9) {
  const df = new Map();
  for (const u of U) {
    const seen = new Set();
    for (const f of u.fields) if (NARRATIVE.has(f.role) || f.role === "option") for (let n = minN; n <= maxN; n++) for (const g of grams(narration(f.text), n)) seen.add(g);
    const k = u.beat ? `beat:${u.beat}` : u.key;
    for (const g of seen) { if (!df.has(g)) df.set(g, new Set()); df.get(g).add(k); }
  }
  return df;
}
function maximalPhrases(df, minDF) {
  const need = typeof minDF === "function" ? minDF : () => minDF;
  const cand = [...df].filter(([g, s]) => s.size >= need(g) && !FRAGMENT.test(g) && !STOP.some((w) => w.includes(g))).map(([g, s]) => ({ g, n: s.size })).sort((a, b) => len(b.g) - len(a.g) || b.n - a.n);
  const kept = [];
  for (const c of cand) if (!kept.some((k) => k.g.includes(c.g) && k.n >= c.n * 0.75)) kept.push(c);
  return kept.sort((a, b) => b.n - a.n || len(b.g) - len(a.g));
}

// ---------- 一世里读到的（--seen） ----------
function lifeStats(C, seen) {
  const byId = new Map([...(C.events ?? []), ...(C.story?.events ?? [])].map((e) => [e.id, e]));
  const replaced = new Set((C.story?.events ?? []).flatMap((e) => e.replaces ?? []));
  const pool = new Set((C.events ?? []).filter((e) => e.kind !== "milestone" && !replaced.has(e.id)).map((e) => e.id));
  const persons = [];
  for (const L of seen.lives) for (const [ri, r] of ["qing", "mei"].entries()) {
    const ids = [], texts = [];
    for (const row of L.log) {
      const id = row[1 + ri];
      if (!id) continue;
      ids.push(id);
      const e = byId.get(id);
      const opt = e?.options?.find((o) => o.id === row[3 + ri]);
      texts.push({ id, text: [e?.text, opt?.text, row[5]].filter(Boolean).join("\n") });
    }
    persons.push({ seed: L.seed, role: r, family: L.families?.[r], ids, texts });
  }
  const mean = (a) => (a.length ? a.reduce((x, y) => x + y, 0) / a.length : 0);
  const out = { persons: persons.length };
  // 一世里碰上几件不同的随机事；同一件碰上两回以上的
  const distinct = persons.map((p) => new Set(p.ids.filter((id) => pool.has(id))).size);
  out.poolDistinct = mean(distinct);
  const repeats = new Map();
  for (const p of persons) { const c = new Map(); for (const id of p.ids) c.set(id, (c.get(id) ?? 0) + 1); for (const [id, n] of c) if (n > 1) repeats.set(id, (repeats.get(id) ?? 0) + 1); }
  out.repeatedEvents = [...repeats].map(([id, n]) => ({ id, title: byId.get(id)?.title, lives: n, share: n / persons.length })).sort((a, b) => b.lives - a.lives);
  out.repeatPerLife = mean(persons.map((p) => p.ids.length - new Set(p.ids).size));
  // 两世之间有多像：随机池事件集合的 Jaccard。只拿同一个角色、不同的世比（同一世的青和梅共享 mirror，比了会把数拉高）
  const sims = [], sameFam = [];
  for (const role of ["qing", "mei"]) {
    const ps = persons.filter((p) => p.role === role);
    const sets = ps.map((p) => new Set(p.ids.filter((id) => pool.has(id))));
    for (let i = 0; i < sets.length; i++) for (let j = i + 1; j < sets.length && j < i + 40; j++) {
      if (ps[i].seed === ps[j].seed) continue;
      const s = jaccard(sets[i], sets[j]);
      sims.push(s);
      if (ps[i].family && ps[i].family === ps[j].family) sameFam.push(s);
    }
  }
  out.crossLife = mean(sims);
  out.crossLifeSameFamily = sameFam.length ? mean(sameFam) : null;
  // 覆盖：随机池里多少件在这些人生里一次也没碰上
  const ever = new Set(persons.flatMap((p) => p.ids));
  out.neverSeen = [...pool].filter((id) => !ever.has(id));
  out.poolSize = pool.size;
  // 一世里读到三件以上不同的事都用了的片段（5~9 字）
  const hits = new Map();
  const perLife = [];
  for (const p of persons) {
    const df = new Map();
    for (const { id, text } of p.texts) {
      const gs = new Set();
      for (let n = 5; n <= 9; n++) for (const g of grams(narration(text), n)) gs.add(g);
      for (const g of gs) { if (!df.has(g)) df.set(g, new Set()); df.get(g).add(id); }
    }
    const rep = maximalPhrases(df, 3);
    perLife.push(rep.length);
    for (const r of rep) hits.set(r.g, (hits.get(r.g) ?? 0) + 1);
  }
  out.phrasesPerLife = mean(perLife);
  out.lifePhrases = [...hits].map(([g, n]) => ({ g, lives: n, share: n / persons.length })).sort((a, b) => b.lives - a.lives);
  return out;
}

// ---------- 跑 ----------
const C = loadContent(null);
const U = collect(C);
const src = indexSources();
const families = C.families ?? [];
const surnames = [...new Set(families.map((f) => [...String(f.name)][0]).filter((c) => /\p{Script=Han}/u.test(c)))];
const ctx = { surnameTitle: new RegExp(`(?:${surnames.join("|")})(?:${KIN_TITLE})`, "gu") };
const stale = staleWarning();

let scope = U;
let changedFields = null; // key → Set(field)
let removed = [];
if (BASE) {
  const B = collect(loadContent(BASE));
  const bmap = new Map(B.map((u) => [u.key, u]));
  changedFields = new Map();
  for (const u of U) {
    const b = bmap.get(u.key);
    const bf = new Map((b?.fields ?? []).map((f) => [f.f, f.text]));
    const ch = new Set(u.fields.filter((f) => bf.get(f.f) !== f.text).map((f) => f.f));
    if (ch.size) changedFields.set(u.key, ch);
  }
  const hmap = new Set(U.map((u) => u.key));
  removed = B.filter((u) => !hmap.has(u.key)).map((u) => u.key);
  scope = U.filter((u) => changedFields.has(u.key));
}

const findings = [];
for (const u of scope) findings.push(...checkUnit(u, { ...ctx, only: changedFields?.get(u.key) ?? null }));
const st = corpusStats(U);

// 评审模式：新写的字和全库比——重名、几乎一样、用了全库用烂的套话、开头扎堆
if (BASE) {
  const changedKey = (u) => changedFields.has(u.key);
  for (const d of [["标题", st.dupTitle], ["回忆", st.dupMemory], ["提示", st.dupHint]]) for (const x of d[1]) {
    const mine = x.units.filter(changedKey);
    for (const u of mine) findings.push({ level: "warn", rule: "重名", key: u.key, id: u.id, field: d[0], msg: `${d[0]}「${x.text}」和 ${x.units.filter((v) => v !== u).map((v) => v.id).join("、")} 重了`, text: x.text });
  }
  for (const n of st.near) {
    const ca = changedFields.get(n.a.key)?.has(n.a.field), cb = changedFields.get(n.b.key)?.has(n.b.field);
    if (ca || cb) { const [me, other] = ca ? [n.a, n.b] : [n.b, n.a]; findings.push({ level: "warn", rule: "雷同", key: me.key, id: me.id, field: me.field, msg: `和 ${other.id}.${other.field} 有 ${(n.sim * 100).toFixed(0)}% 一样：「${other.text}」`, text: me.text }); }
  }
  const stockSet = st.stock;
  for (const u of scope) {
    const k = u.beat ? `beat:${u.beat}` : u.key;
    for (const f of u.fields) if (changedFields.get(u.key).has(f.f) && (NARRATIVE.has(f.role) || f.role === "option")) {
      const nar = narration(f.text);
      const used = stockSet.filter((s) => nar.includes(s.g) && (st.df.get(s.g)?.size ?? 0) - (st.df.get(s.g)?.has(k) ? 1 : 0) >= stockMin(s.g));
      if (used.length) findings.push({ level: "warn", rule: "套话", key: u.key, id: u.id, field: f.f, msg: `用了全库已经用了很多回的：${used.map((s) => `「${s.g}」${s.n} 处`).join("、")}`, text: f.text });
      if (f.role === "text") {
        const h = (han(f.text)[0] ?? "").slice(0, 3);
        const o = st.openings.find((x) => x.head === h);
        if (o) findings.push({ level: "warn", rule: "开头", key: u.key, id: u.id, field: f.f, msg: `正文开头「${h}」全库已有 ${o.n} 件这么开头`, text: f.text });
      }
    }
  }
}
const seenStats = SEEN ? lifeStats(C, JSON.parse(readFileSync(SEEN, "utf8"))) : null;

// ---------- 打印 ----------
const where = (f) => { const base = f.id?.replace(/\[\d+\]$/, ""); return src.get(f.id) ?? src.get(base) ?? f.key; };
const errors = findings.filter((f) => f.level === "error");
const warns = findings.filter((f) => f.level === "warn");
const P = (...a) => console.log(...a);
const short = (s, n = 40) => { const cs = [...String(s ?? "").replace(/\s+/g, " ")]; return cs.length > n ? cs.slice(0, n).join("") + "…" : cs.join(""); };
const pct = (a, b) => `${b ? ((a / b) * 100).toFixed(1) : "0"}%`;

P(`\n══ 文风和重复度检查${BASE ? `：和 ${BASE} 比，${scope.length} 件新写或改过的（${[...changedFields.values()].reduce((a, s) => a + s.size, 0)} 处字段）` : `：全库 ${U.length} 件`} ══`);
if (stale) P(`⚠ ${stale}`);
if (BASE && removed.length) P(`删掉的 ${removed.length} 件：${removed.slice(0, 20).join("、")}${removed.length > 20 ? "……" : ""}`);
const groupPrint = (list, title) => {
  if (!list.length) return;
  const by = new Map();
  for (const f of list) { if (!by.has(f.rule)) by.set(f.rule, []); by.get(f.rule).push(f); }
  P(`\n【${title}】${list.length} 条`);
  for (const [rule, fs] of [...by].sort((a, b) => b[1].length - a[1].length)) {
    P(`  ${rule}（${fs.length}）`);
    for (const f of fs.slice(0, TOP)) P(`    ${where(f)}  ${f.id}${f.field ? "." + f.field : ""}：${f.msg}${f.text && f.rule !== "雷同" ? `\n        「${short(f.text, 60)}」` : ""}`);
    if (fs.length > TOP) P(`    ……还有 ${fs.length - TOP} 条（--all 全列）`);
  }
};
groupPrint(errors, BASE ? "硬规则（要改）" : "硬规则（旧文字只报不拦；改到哪条压哪条）");
groupPrint(warns, "提醒（看一眼再定）");

P(`\n【全库】`);
P(`  带方言词的事件 ${st.dialectShare.n}/${st.dialectShare.of}（${pct(st.dialectShare.n, st.dialectShare.of)}，手册上限 25%）`);
P(`  正文、共鸣停在一句对白上的 ${st.quoteEnding.n}/${st.quoteEnding.of}（${pct(st.quoteEnding.n, st.quoteEnding.of)}）`);
P(`  写到二月二的 ${st.customs.length} 处：${st.customs.join("、") || "无"}；正面写煎饼果子规矩的 ${st.jianbingRule.length} 处：${st.jianbingRule.join("、") || "无"}`);
const dupLine = (name, list) => list.length && P(`  重名的${name} ${list.length} 组：${list.slice(0, TOP).map((x) => `「${x.text}」×${x.units.length}`).join("  ")}${list.length > TOP ? " ……" : ""}`);
dupLine("标题", st.dupTitle); dupLine("回忆", st.dupMemory); dupLine("提示", st.dupHint); dupLine("选项（4 处以上）", st.dupOption);
P(`  几乎一样的（三连字 30% 以上）${st.near.length} 对${st.near.length ? "，最像的：" : ""}`);
for (const n of st.near.slice(0, Math.min(TOP, 8))) P(`    ${(n.sim * 100).toFixed(0)}%  ${n.a.id}.${n.a.field}「${short(n.a.text, 28)}」 ⇄ ${n.b.id}.${n.b.field}「${short(n.b.text, 28)}」`);
P(`  高频套话（4 字 8 件、6 字 6 件、8 字以上 4 件的事都用过）：${st.stock.slice(0, TOP * 2).map((s) => `${s.g}×${s.n}`).join("  ")}`);
P(`  开头扎堆（6 件以上）：${st.openings.slice(0, TOP).map((o) => `${o.head}…×${o.n}`).join("  ")}`);

if (seenStats) {
  const s = seenStats;
  P(`\n【一世里读到的】${s.persons} 个人的一世（--seen ${SEEN}）`);
  P(`  一世碰上的随机事（不算主线和关口）：平均 ${s.poolDistinct.toFixed(1)} 件，随机池 ${s.poolSize} 件`);
  P(`  两世之间有多像（随机事集合的 Jaccard）：平均 ${(s.crossLife * 100).toFixed(1)}%${s.crossLifeSameFamily != null ? `，同一户人家投胎的 ${(s.crossLifeSameFamily * 100).toFixed(1)}%` : ""}`);
  P(`  这些人生里一回也没碰上的随机事 ${s.neverSeen.length}/${s.poolSize}${s.neverSeen.length ? `：${s.neverSeen.slice(0, TOP * 2).join("、")}${s.neverSeen.length > TOP * 2 ? "……" : ""}` : ""}`);
  P(`  一世里同一件事碰上两回以上：平均 ${s.repeatPerLife.toFixed(1)} 回；最常见的：${s.repeatedEvents.slice(0, TOP).map((e) => `${e.title ?? e.id}（${pct(e.lives, s.persons)} 的人）`).join("  ") || "无"}`);
  P(`  一世里三件以上不同的事用了同一句话的：平均 ${s.phrasesPerLife.toFixed(1)} 句；最常见的：${s.lifePhrases.slice(0, TOP).map((p) => `「${p.g}」${pct(p.lives, s.persons)}`).join("  ")}`);
}

P(`\n合计：硬规则 ${errors.length} 条，提醒 ${warns.length} 条${BASE ? "" : "（全库体检只报不拦，加 --strict 才拦）"}`);
if (JSON_OUT) {
  writeFileSync(JSON_OUT, JSON.stringify({ base: BASE, scope: scope.length, removed, errors, warns, corpus: { ...st, df: undefined, near: st.near.slice(0, 200) }, life: seenStats }, null, 1));
  P(`写到了 ${JSON_OUT}`);
}
process.exit(errors.length && (BASE || STRICT) ? 1 : 0);
