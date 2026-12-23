#!/usr/bin/env node
// 随机事件的文风和「有没有得选」校验：给新写、改过的事件文件用（旧事件不专门回头压，见 docs/tianjin_style.md §4.1）。
//
//   node tools/check-events.mjs content/events/kid_poor.yaml content/events/echoes.yaml
//   node tools/check-events.mjs --all          # 全部事件文件都过一遍（旧事件超字数的只算提醒）
//
// 查的（错误会让退出码非零）：
//   字数上限（§9.1 / §4.1）：hint 15、title 7、正文按阶段 60/55/50/45/30、选项 15、共鸣 48、memory 8、错位 47
//   方言（§1.2）：旁白和选项不用；对白一个事件至多一个，只许小词表里的
//   mirror 里不写「你爸」「你妈」「你家」（两位玩家读同一段字，§4.4）
//   不写年份（§12）
//   有得选：至少两个选项；选项之间效果不能一模一样；至少一个选项有心情、精力以外的后果（mirror 有共鸣也算）
//   伏笔：新事件打的 rx_ 标记，要有别的事件、结局读它（埋了要收）
// 提醒（不算错）：总结句（多年以后、才明白……）、主线已经在写的题材（content/story.yaml 那 21 件）
import { readFileSync, readdirSync, existsSync } from "node:fs";
import { join, dirname, relative } from "node:path";
import { fileURLToPath } from "node:url";
import { parse } from "yaml";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const args = process.argv.slice(2);
const ALL = args.includes("--all");
const evDir = join(root, "content", "events");
const allFiles = readdirSync(evDir).filter((f) => f.endsWith(".yaml")).map((f) => join(evDir, f))
  .concat(readdirSync(join(evDir, "places")).filter((f) => f.endsWith(".yaml")).map((f) => join(evDir, "places", f)));
const targets = ALL ? allFiles : args.filter((a) => !a.startsWith("--")).map((a) => (a.startsWith("/") ? a : join(process.cwd(), a)));
if (!targets.length) { console.error("用法：node tools/check-events.mjs <事件文件…> | --all"); process.exit(2); }

const TEXT_MAX = { childhood: 60, teen: 55, young: 50, middle: 45, old: 30 };
const MAX = { hint: 15, title: 7, option: 15, resonance: 48, memory: 8, dissonance: 47 };
const DIALECT_OK = ["嘛", "倍儿", "哏儿", "甭", "您了", "得嘞"];
const DIALECT_NO = ["介", "崴泥", "打镲", "拔创", "褶子了", "好么", "嚯", "话匣子", "园子", "大了"];
// 「介」常出现在「介绍」「中介」里：只在单独成词时算
// 「大了」（管红白事的人）不算「长大了」「大了一号」
const dialectIn = (t, w) => (w === "介" ? /介(?!绍|意|入|于|质|词|子|乎)/.test(t.replace(/中介|简介|媒介/g, ""))
  : w === "大了" ? /(?<![长变更太越放扩又也都还就最挺好真胆块个年岁])大了(?![一两几些点])/.test(t) : t.includes(w));
const SUMMARY = ["多年以后", "多年后你", "才明白", "终于明白", "那一刻", "你才知道", "这就是", "原来这就是"];
// 主线 21 件写的题材（雕琢主线的线程会写，随机事件别再往上加）
const MAINLINE = ["拉钩", "刻名字", "刻的名字", "铁皮盒", "埋盒子", "挖盒子", "纸条", "写信", "送行", "年三十", "拆迁", "红纸", "陪床", "长椅", "过桥"];
const len = (t) => [...String(t ?? "")].length;
const split = (t) => { const said = [...String(t).matchAll(/「([^」]*)」/g)].map((m) => m[1]).join(" "); return { said, told: String(t).replace(/「[^」]*」/g, "") }; };

// 全部内容里读过的标记（结局、街坊记住的、地图解锁……都算）：埋了的 rx_ 要有人收
const readers = new Map();
const addReader = (f, at) => { if (!readers.has(f)) readers.set(f, new Set()); readers.get(f).add(at); };
function walk(node, at, inReq) {
  if (Array.isArray(node)) { for (const x of node) walk(x, at, inReq); return; }
  if (!node || typeof node !== "object") return;
  const here = typeof node.id === "string" && !("effects" in node) ? node.id : at;
  for (const [k, v] of Object.entries(node)) {
    if (inReq && (k === "flags" || k === "notFlags") && Array.isArray(v)) { for (const f of v) addReader(f, here); continue; }
    if (k === "requires" || k === "ta" || k === "either" || k === "unlock" || k === "any") { walk(v, here, true); continue; }
    if (k === "flagsIf" && Array.isArray(v)) { for (const x of v) for (const f of [...(x.flags || []), ...(x.notFlags || [])]) addReader(f, here); continue; }
    walk(v, here, inReq);
  }
}
const readYaml = (p) => { try { return parse(readFileSync(p, "utf8")) ?? []; } catch (e) { return { __error: e.message }; } };
const secrets = readYaml(join(root, "content", "secrets.yaml"));
for (const x of Array.isArray(secrets) ? secrets : []) for (const f of [x.knew, x.told]) if (f) addReader(f, `secrets#${x.id}`); // 说破了没有，也是读
const drama = readYaml(join(root, "content", "drama.yaml")).scenes ?? {};
for (const [id, sc] of Object.entries(drama)) for (const it of [...(sc.before ?? []), ...(sc.after ?? [])]) for (const k of ["flags", "notFlags", "meHas", "taHas"]) for (const f of it[k] ?? []) addReader(f, `drama#${id}`); // 演的时候念出来，也是读
for (const p of new Set([...allFiles, ...targets])) { const y = readYaml(p); if (!y.__error) walk(y, p, false); }
for (const f of ["endings.yaml", "remembered.yaml", "atlas.yaml", "story.yaml", "tracks.yaml", "map.yaml", "heirlooms.yaml", "letters.yaml", "duet.yaml", "secrets.yaml"]) {
  const p = join(root, "content", f);
  if (existsSync(p)) walk(readYaml(p), f, false);
}
for (const f of readdirSync(join(root, "content", "maps"))) walk(readYaml(join(root, "content", "maps", f)), f, false);

const errors = [], warns = [];
let total = 0, withDialect = 0;
for (const p of targets) {
  const rel = relative(root, p);
  const list = readYaml(p);
  if (list.__error) { errors.push(`${rel}: YAML 读不了：${list.__error}`); continue; }
  const strict = !ALL || /\b(kid_|echo|hobby|gap|fate|tier)/.test(rel);
  const push = (msg) => (strict ? errors : warns).push(msg);
  for (const ev of list) {
    if (!ev || ev.kind === "milestone") continue;
    total++;
    const at = `${rel}#${ev.id}`;
    const max = TEXT_MAX[ev.stage] ?? 60;
    const lim = (where, t, n) => { if (len(t) > n) push(`${where}: ${len(t)} 字，超过 ${n}（${t}）`); };
    lim(`${at}.hint`, ev.hint, MAX.hint);
    lim(`${at}.title`, ev.title, MAX.title);
    lim(`${at}.text`, ev.text, max);
    const texts = [ev.text];
    for (const o of ev.options ?? []) {
      lim(`${at}.${o.id}`, o.text, MAX.option);
      for (const w of [...DIALECT_OK, ...DIALECT_NO]) if (dialectIn(o.text ?? "", w)) push(`${at}.${o.id}: 选项里有方言词「${w}」`);
    }
    for (const [oid, r] of Object.entries(ev.resonance ?? {})) { lim(`${at}.resonance.${oid}`, r.text, MAX.resonance); lim(`${at}.resonance.${oid}.memory`, r.memory, MAX.memory); texts.push(r.text); }
    if (ev.dissonance) { lim(`${at}.dissonance`, ev.dissonance.text, MAX.dissonance); texts.push(ev.dissonance.text); }
    // 要两个人动手的事（tandem.yaml）：没有选项，三段结果的字照共鸣 / 错位的长度查
    const td = ev.tandem;
    if (td) {
      for (const k of ["together", "again"]) if (td[k]) { lim(`${at}.tandem.${k}`, td[k].text, MAX.resonance); lim(`${at}.tandem.${k}.memory`, td[k].memory, MAX.memory); texts.push(td[k].text); }
      if (td.apart) { lim(`${at}.tandem.apart`, td.apart.text, MAX.dissonance); texts.push(td.apart.text); }
      if (!td.together || !td.apart) push(`${at}: tandem 要写 together 和 apart`);
    }
    let said = 0;
    for (const t of texts) {
      if (!t) continue;
      const { said: s, told } = split(t);
      for (const w of [...DIALECT_OK, ...DIALECT_NO]) if (dialectIn(told, w)) push(`${at}: 旁白里有方言词「${w}」（${t}）`);
      for (const w of DIALECT_NO) if (dialectIn(s, w)) push(`${at}: 对白里不用「${w}」`);
      for (const w of DIALECT_OK) if (s.includes(w)) said++;
      if (/\d{4}\s*年|[一二三四五六七八九〇零]{4}年|[五六七八九]十年代/.test(t)) push(`${at}: 不写年份（${t}）`);
      for (const w of SUMMARY) if (t.includes(w)) warns.push(`${at}: 像总结句「${w}」（§4.2 留一手）`);
      for (const w of MAINLINE) if (t.includes(w)) warns.push(`${at}: 「${w}」是主线在写的题材`);
    }
    if (said > 1) push(`${at}: 对白里方言词 ${said} 个，至多一个`);
    if (said) withDialect++;
    if (ev.kind === "mirror") for (const t of texts) if (/你爸|你妈|你家|你奶奶|你姥姥|你爷爷/.test(t ?? "")) push(`${at}: mirror 两个人读同一段字，不写「你爸 / 你妈 / 你家」（${t}）`);
    // 有得选
    const opts = ev.options ?? [];
    if (td) continue; // 不选，动手：下面查的都是选项
    if (opts.length < 2) push(`${at}: 至少两个选项`);
    if (ev.fixed) continue; // 先走的那个人的傍晚和早上：后果是那句话往后怎么被念出来（content/drama.yaml），不给数值
    const sig = (o) => JSON.stringify([o.effects ?? {}, o.cost ?? 0, o.requires ?? {}]);
    if (opts.length >= 2 && new Set(opts.map(sig)).size < opts.length) push(`${at}: 有两个选项效果一模一样（换了字，后果没变）`);
    const real = opts.some((o) => {
      const e = o.effects ?? {};
      return Object.keys(e.self ?? {}).some((k) => !["mood", "energy", "hunger"].includes(k)) || (e.flags ?? []).length || (e.drop ?? []).length || Object.keys(e.bond ?? {}).length || Object.keys(e.other ?? {}).length || e.money || o.cost || e.goto || e.flagsIf;
    });
    if (!real && !(ev.kind === "mirror" && Object.keys(ev.resonance ?? {}).length)) push(`${at}: 选什么都只动心情精力，没有后果`);
    // 埋了要收
    const made = new Set();
    for (const o of opts) for (const f of [...(o.effects?.flags ?? []), ...((o.effects?.flagsIf ?? []).flatMap((x) => x.add ?? []))]) made.add(f);
    for (const r of Object.values(ev.resonance ?? {})) for (const f of r.flags ?? []) made.add(f);
    for (const f of made) {
      if (!f.startsWith("rx_")) continue;
      const rd = readers.get(f);
      if (!rd || ![...rd].some((w) => w !== ev.id)) push(`${at}: 打了 ${f}，没有别的事件或结局读它（埋了没收）`);
    }
    for (const f of [...(ev.requires?.flags ?? [])]) if (f.startsWith("rx_") && !readers.has(f)) push(`${at}: 读 ${f}`);
  }
}
if (!ALL && withDialect * 4 > total && total >= 4) errors.push(`方言：${withDialect}/${total} 个事件带方言词，超过四分之一`);
for (const w of warns) console.log("  提醒 " + w);
for (const e of errors) console.log("  ✗ " + e);
console.log(`${errors.length ? "✗" : "✓"} ${targets.length} 个文件 ${total} 件事（带方言 ${withDialect}）  错 ${errors.length}  提醒 ${warns.length}`);
process.exit(errors.length ? 1 : 0);
