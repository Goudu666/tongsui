#!/usr/bin/env node
// node web/portable.test.mjs。拿真正的 shell 加小样打包，模拟 Godot 取两份资源，不用装导出模板。
import assert from "node:assert/strict";
import { execFileSync } from "node:child_process";
import { randomBytes } from "node:crypto";
import { mkdirSync, mkdtempSync, readFileSync, rmSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { fileURLToPath } from "node:url";
import vm from "node:vm";

const root = fileURLToPath(new URL("../build", import.meta.url));
mkdirSync(root, { recursive: true });
const src = mkdtempSync(join(root, "portable-test-"));
const write = (name, data) => writeFileSync(join(src, name), data);
try {
  const shell = readFileSync(new URL("../client/web/shell.html", import.meta.url), "utf8");
  write("index.html", shell.replace("$GODOT_URL", "index.js").replace("$GODOT_HEAD_INCLUDE", '<link href="index.icon.png">'));
  write("index.icon.png", "icon");
  write("tongsui-local.js", 'window.title = "同岁</ScRiPt>$&";');
  write("index.js", 'window.read = fetch; window.audio = [`${loadPath}.audio.worklet.js`, `${loadPath}.audio.position.worklet.js`];');
  write("index.audio.worklet.js", "audio");
  write("index.audio.position.worklet.js", "position");
  const wasm = randomBytes(64);
  const pack = randomBytes(1024 * 1024); // 压完还跨块
  write("index.wasm", wasm);
  write("index.pck", pack);
  const out = join(src, "同岁.html");
  execFileSync(process.execPath, [fileURLToPath(new URL("portable.mjs", import.meta.url)), src, out]);
  const html = readFileSync(out, "utf8");
  assert(!html.includes('<script src="') && html.includes('href="data:image/png;base64,aWNvbg=="'));
  const window = {};
  const document = {
    querySelectorAll(selector) {
      const chunks = html.matchAll(/<script type="application\/octet-stream" data-file="([^"]+)">([^<]+)<\/script>/g);
      return Array.from(chunks).filter(([, name]) => selector === `script[data-file="${name}"]`)
        .map(([, , textContent]) => ({ textContent, remove() {} }));
    },
  };
  const ctx = { window, document, Response, ReadableStream, DecompressionStream, Uint8Array, atob };
  for (const [, code] of html.matchAll(/<script>([\s\S]*?)<\/script>/gi)) {
    if (code.includes("window.title =") || code.includes("window.read =")) vm.runInNewContext(code, ctx);
  }
  assert.equal(window.title, "同岁</ScRiPt>$&");
  assert.deepEqual(Array.from(window.audio, (url) => Buffer.from(url.split(",")[1], "base64").toString()), ["audio", "position"]);
  for (const [name, expected, type] of [["index.wasm", wasm, "application/wasm"], ["index.pck", pack, "application/octet-stream"]]) {
    const response = await window.read(name);
    assert.equal(response.headers.get("Content-Type"), type);
    assert(Buffer.from(await response.arrayBuffer()).equals(expected), name + " 解包后和原件不一样");
  }
  console.log("✓ 单文件：图标、服务器、两个音频模块、Wasm 和跨块资源包");
} finally {
  rmSync(src, { recursive: true, force: true });
}
