#!/usr/bin/env node
// bash web/build.sh 后，node web/portable.mjs build/web build/同岁.html
// 桌面浏览器直接打开。沿用网页版的本地服务器、存档和载入画面。
import { createWriteStream, readFileSync } from "node:fs";
import { join, resolve } from "node:path";
import { gzipSync } from "node:zlib";
import { pipeline } from "node:stream/promises";
import { wholePck } from "./stream.mjs";

const [src, out] = process.argv.slice(2);
if (!src || !out || !out.endsWith(".html") || resolve(out) === resolve(src, "index.html")) {
  throw new Error("用法：node web/portable.mjs <网页版目录> <另存为.html>");
}
const read = (name) => readFileSync(join(src, name));
const dataUrl = (name, type) => `data:${type};base64,${read(name).toString("base64")}`;
// 避免剧情字符串里的 </script> 提前闭合标签，也要保留它原来的大小写。
const script = (code) => `<script>${code.replace(/<(?=\/script)/gi, "<\\")}</script>`;
function replace(source, target, value) {
  if (!source.includes(target)) throw new Error(`模板里没有 ${target}，请检查 Godot 版本和 web/shell.html`);
  return source.replace(target, () => value);
}

// 只给 Godot 的加载器传这个 fetch。边读边释放 base64，避免在启动时同时摊开两份完整资源。
// 此函数会逐字嵌入浏览器脚本，window 和 document 由页面提供。
/* global window, document */
async function portableFetch(file, options) {
  if (file !== "index.pck" && file !== "index.wasm") return window.fetch(file, options);
  const parts = document.querySelectorAll(`script[data-file="${file}"]`);
  if (!parts.length) throw new Error("缺少 " + file);
  const type = file.endsWith(".wasm") ? "application/wasm" : "application/octet-stream";
  let index = 0;
  const compressed = new ReadableStream({
    pull(controller) {
      const part = parts[index++];
      const base64 = part.textContent;
      part.textContent = "";
      part.remove();
      if (Uint8Array.fromBase64) {
        controller.enqueue(Uint8Array.fromBase64(base64));
      } else {
        const bytes = atob(base64);
        const buffer = new Uint8Array(bytes.length);
        for (let i = 0; i < bytes.length; i++) buffer[i] = bytes.charCodeAt(i);
        controller.enqueue(buffer);
      }
      if (index === parts.length) controller.close();
    },
  });
  const body = compressed.pipeThrough(new DecompressionStream("gzip"));
  return new Response(body, { headers: { "Content-Type": type } });
}

let html = read("index.html").toString();
html = html.replace(/href="(index[.\w-]+\.png)"/g, (_, name) => `href="${dataUrl(name, "image/png")}"`);
html = replace(html, '<script src="parts.js"></script>', "");
html = replace(html, '<script src="stream.js"></script>', "");      // 一个文件全在里头，不走边玩边下
html = replace(html, '<script src="tongsui-local.js"></script>', script(read("tongsui-local.js").toString()));
let engine = read("index.js").toString();
// AudioWorklet.addModule 自己加载脚本，不经过 fetch。
for (const suffix of [".audio.worklet.js", ".audio.position.worklet.js"]) {
  const url = dataUrl("index" + suffix, "text/javascript");
  engine = replace(engine, "`${loadPath}" + suffix + "`", JSON.stringify(url));
}
const [before, after, extra] = html.split('<script src="index.js"></script>');
if (!after || extra !== undefined) throw new Error("找不到唯一的 index.js 入口");

function* page() {
  yield before;
  for (const file of ["index.wasm", "index.pck"]) {
    const bytes = gzipSync(file === "index.pck" ? wholePck(src) : read(file), { level: 9 });
    const chunk = 768 * 1024;
    for (let i = 0; i < bytes.length; i += chunk) {
      const data = bytes.subarray(i, i + chunk).toString("base64");
      yield `<script type="application/octet-stream" data-file="${file}">${data}</script>\n`;
    }
  }
  yield script(`(function (fetch) {\n${engine}\n})(${portableFetch});`);
  yield after;
}
await pipeline(page(), createWriteStream(out));
console.log(`✓ ${out}`);
