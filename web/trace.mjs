#!/usr/bin/env node
// 录一录网页版开门要用哪些文件，写进 web/first.txt（stream.mjs 照它排队）。
//   bash web/build.sh build/web && node web/trace.mjs build/web
// 真开一个浏览器，等标题页出来，再点「一个人过」走到投胎那一屏，看引擎从包里读了哪几段，对回文件名。
// 标题页、投胎那几屏换了东西以后重录一遍；不录也能玩，只是头几步会顿。
import { writeFileSync } from "node:fs";
import { openPage } from "./browser.mjs";
import { plain, readPck, wholePck } from "./stream.mjs";

const dir = process.argv[2] || "build/web";
const page = await openPage(dir, "?trace");
try {
  await page.goto();
  await page.settle(60);
  await page.press("Enter", 13);
  await page.settle(40);
  const reads = JSON.parse(await page.eval("JSON.stringify(TongsuiPack.reads)"));
  if (!reads.length) throw new Error("一段都没读到：外壳没接上手？");
  const seen = [];
  const files = readPck(wholePck(dir)).files.sort((a, b) => a.from - b.from);
  for (const at of reads) {      // 只认从哪儿读起：系统一回多读一截，会带上后头那个没人要的文件
    const f = files.find((f) => at >= f.from && at < f.from + f.size);
    if (f && !f.hit) { f.hit = true; seen.push(f); }
  }
  const mb = seen.reduce((n, f) => n + f.size, 0) / 1048576;
  writeFileSync(new URL("./first.txt", import.meta.url), `# 开门要用的文件，照用到的先后。node web/trace.mjs 录的，别手改\n${seen.map((f) => plain(f.path)).join("\n")}\n`);
  console.log(`✓ web/first.txt：${seen.length} 个文件，${mb.toFixed(1)} MB`);
} finally {
  page.close();
}
