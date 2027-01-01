// 模块边界的护栏：把「靠自觉」的几条规矩写成断言。只读源码，不跑规则，不需要先编译。
// 这些边界现在都成立；这里看着的是以后有人顺手破了它（见 docs/adr/0001、0002 和 docs/TECH.md「客户端结构」）。
//
// 服务端（server/src）：
//   1) 只有五个壳文件碰 Nakama（nkruntime）：main（入口、常量、注册）、store（存档读写）、rpc、room_view（往外发的）、room（房间回调）。
//      别的文件都是纯函数规则，Node 里才能直接测、浏览器里才能直接跑
//   2) 规则不自己找随机数和时间：Math.random / Date 只许出现在 store、rpc、room 三个壳文件和 pal.ts（电脑陪着的对门，不进存档）。
//      规则要随机就用 LifeState 里的那个，同一个种子才复现得出来（arch.test.mjs 的「存档往返」靠它）
//   3) 没有 import / export：Nakama 的 JS 运行时不认模块，所有文件是全局脚本，由 tsc 拼成一个文件
// 客户端（client/scripts）：
//   4) 目录之间谁能引用谁，照下面的表。要加一条新的引用，先想清楚再改这张表，并在 PR 里说明为什么
//   5) 没有脚本回头去 preload main.gd：main 把自己递给要用它的界面，界面不反过来把 main 拽进来
import assert from "node:assert/strict";
import { readFileSync, readdirSync, statSync } from "node:fs";
import { join, relative } from "node:path";
import { fileURLToPath } from "node:url";

const root = fileURLToPath(new URL("../../", import.meta.url));
const read = (p) => readFileSync(join(root, p), "utf8");
/** 去掉注释再查：注释里提到 nkruntime、Math.random 不算 */
const stripTs = (s) => s.replace(/\/\*[\s\S]*?\*\//g, "").replace(/(^|[^:"'`\\])\/\/.*$/gm, "$1");
const stripGd = (s) => s.replace(/(^|\s)#.*$/gm, "$1");

// ---------- 服务端 ----------
{
  const files = readdirSync(join(root, "server/src")).filter((f) => f.endsWith(".ts")).sort();
  const RUNTIME = ["main.ts", "store.ts", "rpc.ts", "room_view.ts", "room_knock.ts", "room_walk.ts", "room_keep.ts", "room_nature.ts", "room_talk.ts", "room_prank.ts", "room_side.ts", "room_tell.ts", "room_free.ts", "room.ts"]; // 碰 Nakama 的壳文件
  const IMPURE = ["store.ts", "rpc.ts", "room.ts", "pal.ts"]; // 许用系统随机数和时间的（配对码和种子、房间认领的时刻、电脑对门）
  const rules = files.filter((f) => !RUNTIME.includes(f) && f !== "content.generated.ts" && f !== "types.ts");
  assert.ok(rules.length >= 15, "规则文件应该有十几个，是不是目录挪了");
  const bad = [];
  for (const f of files) {
    if (f === "content.generated.ts") continue; // 生成的数据，十万行，里面只有内容
    const code = stripTs(read(`server/src/${f}`));
    const hit = (re, what) => code.split("\n").forEach((line, i) => { if (re.test(line)) bad.push(`server/src/${f}:${i + 1} ${what}：${line.trim().slice(0, 80)}`); });
    if (!RUNTIME.includes(f)) hit(/\bnkruntime\b/, "规则文件不碰 Nakama（只有壳文件可以：" + RUNTIME.join("、") + "）");
    if (!IMPURE.includes(f)) hit(/\bMath\.random\b|\bDate\.now\b|\bnew Date\b/, "规则不自己找随机数和时间（用 LifeState 里的随机数）");
    hit(/^\s*(import|export)\s/, "没有 import / export（Nakama 的运行时不认模块）");
  }
  assert.deepEqual(bad, [], "服务端的模块边界被破了：\n" + bad.join("\n"));
  // 所有文件拼成一个脚本：两个文件顶层同名的 var，后头那个悄悄盖掉前头的，编译不报错（类型一样的时候）
  const tops = {}, twice = [];
  for (const f of files) {
    if (f === "content.generated.ts") continue;
    for (const m of read(`server/src/${f}`).matchAll(/^(?:var|let|const|function) (\w+)/gm)) {
      if (tops[m[1]] && tops[m[1]] !== f) twice.push(`${m[1]}：${tops[m[1]]}、${f}`);
      tops[m[1]] = f;
    }
  }
  assert.deepEqual(twice, [], "server/src 顶层重名了，改一个：\n" + twice.join("\n"));
  // main.ts 确实是入口：护栏查的是对的那个文件
  assert.match(read("server/src/main.ts"), /\bInitModule\b/, "main.ts 里应该有 InitModule");
  for (const f of RUNTIME) assert.ok(files.includes(f), `壳文件 ${f} 不见了，是不是改了名：这张表要跟着改`);
  // main.ts 只留入口：常量、消息号、两个接口、注册。又长回去了就该再拆
  assert.ok(read("server/src/main.ts").split("\n").length <= 250, "main.ts 只放常量、消息号和注册，别的放进 store / rpc / room_view / room");
  console.log(`✓ 服务端边界：${rules.length} 个规则文件不碰 Nakama / 随机数和时间只在 ${IMPURE.join("、")} / 没有 import、export / 顶层没有重名`);
}

// ---------- 客户端 ----------
{
  /** 目录 → 它可以引用的别的目录。net 是最底下的一层，什么都不引用 */
  const ALLOWED = {
    net: [],
    audio: ["ui"],
    duet: ["ui", "world3d"], // world3d：双人戏背后的实景（duo_set.gd）
    metro3d: ["town3d", "world3d"], // 能四面逛的地铁站：搭法和街上一样，乘客是街坊那一份省面数的人
    pursuit: ["ui", "world3d"], // world3d：画从舞台上取景，画像请人到画像棚里坐着
    town3d: ["world3d"], // 能四面走的街，搭法和人物都从横版的舞台来
    ui: ["duet", "net", "world3d"],
    walk: ["audio", "metro3d", "town3d", "ui", "world", "world3d"], // 能走的城：人物、天、材质用 world3d 的，字和颜色用 ui 的，街上的声音用 audio/town_sound.gd，地铁站由 below.gd 接 metro3d/；world 只有 city_view.gd 接在 world_view.gd 上，换掉横版的街
    world: ["net", "ui", "world3d"],
    world3d: ["ui", "world"],
  };
  const base = "client/scripts";
  const walk = (dir) => readdirSync(join(root, dir)).flatMap((f) => {
    const p = join(dir, f);
    return statSync(join(root, p)).isDirectory() ? walk(p) : f.endsWith(".gd") ? [p] : [];
  });
  const files = walk(base);
  const dirs = [...new Set(files.map((p) => relative(base, p).split("/")).filter((parts) => parts.length > 1).map((parts) => parts[0]))].sort();
  assert.deepEqual(dirs, Object.keys(ALLOWED).sort(), "client/scripts 下多了或少了目录：在 ALLOWED 里给它定好能引用谁，并更新 docs/TECH.md「客户端结构」");
  const bad = [];
  const edges = new Set();
  for (const p of files) {
    const parts = relative(base, p).split("/");
    const from = parts.length > 1 ? parts[0] : "(main)";
    const code = stripGd(read(p));
    for (const m of code.matchAll(/res:\/\/scripts\/([a-z0-9_]+)(\/[a-z0-9_/]+\.gd|\.gd)/g)) {
      const to = m[2].startsWith("/") ? m[1] : "(main)";
      if (to === "(main)" && from !== "(main)") bad.push(`${p} 引用了 main.gd：界面不回头拽主场景，要用的东西让 main 递进来`);
      if (from === "(main)" || to === from || to === "(main)") continue;
      edges.add(`${from} → ${to}`);
      if (!ALLOWED[from].includes(to)) bad.push(`${p} 引用了 ${to}/：${from}/ 只许引用 ${ALLOWED[from].join("、") || "（什么都不引用）"}`);
    }
  }
  assert.deepEqual(bad, [], "客户端的目录边界被破了：\n" + bad.join("\n"));
  // 表里写着、实际已经没有的引用：把表收紧，别留着没人用的口子
  const loose = Object.entries(ALLOWED).flatMap(([from, tos]) => tos.filter((to) => !edges.has(`${from} → ${to}`)).map((to) => `${from} → ${to}`));
  assert.deepEqual(loose, [], "ALLOWED 里这几条引用已经没有了，从表里删掉：" + loose.join("、"));
  console.log(`✓ 客户端边界：${files.length} 个脚本，${edges.size} 条跨目录引用都在表里 / net 什么都不引用 / 没有脚本回头引用 main.gd`);
}
