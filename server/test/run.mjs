// 跑 test/ 下所有的 *.test.mjs，几个文件并着跑（各是各的进程，互不相干），输出按文件名的先后一份一份打出来。
//   node test/run.mjs            全部
//   node test/run.mjs life story 只跑这几个
//   TEST_JOBS=1 node test/run.mjs 串着跑
// 新加的测试文件按 xxx.test.mjs 命名放进 test/ 就会跑到，不用再往 package.json 里添。
import { spawn } from "node:child_process";
import { readdirSync } from "node:fs";
import { availableParallelism } from "node:os";
import { fileURLToPath } from "node:url";

const dir = fileURLToPath(new URL(".", import.meta.url));
const only = process.argv.slice(2);
const all = readdirSync(dir).filter((f) => f.endsWith(".test.mjs")).map((f) => f.slice(0, -".test.mjs".length)).sort();
const missing = only.filter((n) => !all.includes(n));
if (missing.length) { console.error(`没有这个测试：${missing.join("、")}`); process.exit(2); }
const names = only.length ? only : all;
const jobs = Math.max(1, Number(process.env.TEST_JOBS) || Math.min(availableParallelism(), 4));

const run = (name) => new Promise((resolve) => {
  const t0 = Date.now();
  const p = spawn(process.execPath, [`${dir}${name}.test.mjs`], { stdio: ["ignore", "pipe", "pipe"] });
  let out = "";
  p.stdout.on("data", (d) => { out += d; });
  p.stderr.on("data", (d) => { out += d; });
  p.on("close", (code, signal) => resolve({ name, code: code ?? 1, signal, out, s: (Date.now() - t0) / 1000 }));
});

// 长的先跑：最长的那个文件决定总共要多久，别让它排在最后
const LONG = ["legacy", "story", "means", "paths"];
const queue = [...names].sort((a, b) => (LONG.indexOf(b) >= 0) - (LONG.indexOf(a) >= 0) || LONG.indexOf(a) - LONG.indexOf(b));
const results = new Map();
const t0 = Date.now();
await Promise.all(Array.from({ length: Math.min(jobs, queue.length) }, async () => {
  while (queue.length) { const r = await run(queue.shift()); results.set(r.name, r); }
}));

const failed = [];
for (const name of names) {
  const r = results.get(name);
  process.stdout.write(r.out.endsWith("\n") || r.out === "" ? r.out : r.out + "\n");
  if (r.code !== 0) { failed.push(name); console.log(`✗ ${name}.test.mjs 没过（退出码 ${r.code}${r.signal ? "，" + r.signal : ""}）`); }
}
const slow = [...results.values()].sort((a, b) => b.s - a.s).slice(0, 4).map((r) => `${r.name} ${r.s.toFixed(0)}s`).join("、");
console.log(`${failed.length ? "✗" : "✓"} ${names.length} 个测试文件，${jobs} 个并着跑，共 ${((Date.now() - t0) / 1000).toFixed(0)} 秒（最长：${slow}）${failed.length ? "；没过：" + failed.join("、") : ""}`);
process.exit(failed.length ? 1 : 0);
