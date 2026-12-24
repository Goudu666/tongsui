#!/usr/bin/env node
// node web/stream.test.mjs。造一个小包，重新排队以后每个文件一个字节不差；外壳里读文件那一层用真代码跑，跨块、现取都要对。
import assert from "node:assert/strict";
import { randomBytes } from "node:crypto";
import { readFileSync } from "node:fs";
import vm from "node:vm";
import { plain, readPck, repack } from "./stream.mjs";

const HASH = "0123456789abcdef0123456789abcdef";
const names = ["project.binary", `.godot/imported/mei_old_cloth.webp-${HASH}.ctex`, `.godot/imported/qing_childhood.glb-${HASH}.scn`, "scripts/main.gdc", "空.txt"];
const bodies = names.map((_, i) => (i === 4 ? Buffer.alloc(0) : randomBytes(700 * (i + 1) + i)));
/** 照 Godot 的样子写一个：格式 4、偏移从 112 起算、目录在尾巴上 */
function pack() {
  const head = Buffer.alloc(112);
  head.write("GDPC", "latin1");
  [4, 4, 7, 2, 2].forEach((v, i) => head.writeUInt32LE(v, 4 + i * 4));
  head.writeBigUInt64LE(112n, 24);
  const data = [], dir = [];
  let at = 0;
  names.forEach((n, i) => {
    const path = Buffer.from(n + "\0".repeat((4 - (Buffer.byteLength(n) % 4)) % 4));
    const row = Buffer.alloc(4 + path.length + 36);
    row.writeUInt32LE(path.length, 0);
    path.copy(row, 4);
    row.writeBigUInt64LE(BigInt(at), 4 + path.length);
    row.writeBigUInt64LE(BigInt(bodies[i].length), 12 + path.length);
    row.fill(i + 1, 20 + path.length, 36 + path.length);
    dir.push(row);
    const pad = Buffer.alloc((16 - (bodies[i].length % 16)) % 16);
    data.push(bodies[i], pad);
    at += bodies[i].length + pad.length;
  });
  head.writeBigUInt64LE(BigInt(112 + at), 32);
  const count = Buffer.alloc(4);
  count.writeUInt32LE(names.length);
  return Buffer.concat([head, ...data, count, ...dir]);
}

assert.equal(plain(names[1]), ".godot/imported/mei_old_cloth.webp.ctex");
const old = readPck(pack()).files;
const [out, gate] = repack(pack(), ["scripts/main.gdc"]);
const files = readPck(out).files;
assert.deepEqual(files.map((f) => f.path), names);
files.forEach((f, i) => {
  assert(out.subarray(f.from, f.from + f.size).equals(bodies[i]), f.path + " 换了位置以后内容不对");
  assert(f.from % 16 === 0 && f.tail.equals(old[i].tail), f.path + " 没对齐，或者校验码丢了");
});
const [main, child, mother] = [files[3], files[2], files[1]];
assert(main.from + main.size <= gate && gate <= child.from && child.from < mother.from, "先后不对：开门的、小时候的、老了的");

// 外壳：真代码，假浏览器
const chunk = 1000;
const parts = Array.from({ length: Math.ceil(out.length / chunk) }, (_, i) => `pck/${i}.bin`);
const bytes = (p) => out.subarray(parseInt(p.slice(4)) * chunk, (parseInt(p.slice(4)) + 1) * chunk);
const asked = [];
const shell = readFileSync(new URL("../client/web/shell.html", import.meta.url), "utf8");
const code = [...shell.matchAll(/<script>([\s\S]*?)<\/script>/g)].map((m) => m[1]).find((c) => c.includes("TONGSUI_STREAM ||"));
const window = {
  TONGSUI_STREAM: { size: out.length, chunk, open: 2, parts },
  fetch: async (p, o) => { asked.push(p); if (o?.priority === "low") await new Promise(() => {}); return new Response(bytes(p)); },      // 后台的永远不来：逼它现取
};
class XMLHttpRequest {
  open(_, p, wait) { assert.equal(wait, false); this.p = p; }
  overrideMimeType() {}
  send() { this.status = 200; this.responseText = Array.from(bytes(this.p), (b) => String.fromCharCode(b < 128 ? b : 0xf700 + b)).join(""); }
}
vm.runInNewContext(code, { window, location: { search: "" }, XMLHttpRequest, Response, ReadableStream, Uint8Array, setTimeout, console });
const got = Buffer.from(await (await window.fetch("index.pck")).arrayBuffer());
assert(got.equals(out.subarray(0, 2 * chunk)) && asked.length === 2, "开门该只下头两块");
const node = { stream_ops: {} };
assert.equal(window.TongsuiPack.mount({ writeFile() {}, lookupPath: () => ({ node }) }, "/x/别的"), false);
assert.equal(window.TongsuiPack.mount({ writeFile() {}, lookupPath: () => ({ node }) }, "index.pck"), true);
const into = new Uint8Array(out.length + 50);
const n = node.stream_ops.read({}, into, 7, out.length + 40, 0);
assert.equal(n, out.length);
assert(Buffer.from(into.subarray(7, 7 + n)).equals(out), "接手以后读出来的和原来的包不一样");
assert.equal(window.TongsuiPack.late, parts.length - 2);
console.log(`✓ 边玩边下：重新排队一字不差，开门只下头几块，没下来的当场取得到`);
