#!/usr/bin/env node
// 网页版边玩边下：把 index.pck 里的文件照「先用到的排前头」重新排队，切成四兆一块，开头那几块下完就开门，剩下的在后台接着下。
//   node web/stream.mjs <网页版目录>      build.sh 最后一步会叫
// 排队照 web/first.txt（开门要用的，node web/trace.mjs 真开浏览器录的），后头的照 LATER（一辈子先后用到的次序）。
// 玩到的东西还没下来，外壳（client/web/shell.html）里的读文件那一层当场去取，画面会顿一下，不会缺东西；清单旧了也一样能玩。
import { createHash } from "node:crypto";
import { existsSync, mkdirSync, readFileSync, readdirSync, rmSync, writeFileSync } from "node:fs";
import { join } from "node:path";
import { pathToFileURL } from "node:url";

const CHUNK = 4 * 1024 * 1024;
const HEAD = 112;
const ALIGN = 16;

/** 开门以后先下什么：越靠上越先。配的是去掉了哈希的名字 */
export const LATER = [
  /^(?!\.godot\/imported\/)/,                       // 场景脚本、道具、数据：小，又哪儿都用
  /\/(grain|props|hair_cards|skin_lut|crowd)/,
  /(qing|mei)_childhood(?!_(rich|poor))/,
  /folk_/,
  /\.oggvorbisstr$/,
  /(qing|mei)_childhood/,
  /(qing|mei)_teen/,
  /(qing|mei)_young(?!_(rich|poor))/,
  /(qing|mei)_young/,
  /(qing|mei)_middle/,
  /(qing|mei)_old/,
];

/** 导入出来的名字带一截哈希，换个版本就变：grain.png-c629….ctexarray → grain.png.ctexarray */
export const plain = (path) => path.replace(/^(\.godot\/(?:imported|exported\/\d+)\/.+)-[0-9a-f]{32}/, "$1").replace(/^(\.godot\/exported\/)\d+\/export-[0-9a-f]{32}-/, "$1");

/** Godot 4.7 的包（格式 4，没加密，偏移从 file_base 起算，目录在尾巴上） */
export function readPck(buf) {
  if (buf.toString("latin1", 0, 4) !== "GDPC") throw new Error("不是 Godot 的包");
  const format = buf.readUInt32LE(4), flags = buf.readUInt32LE(20);
  if (format !== 4 || flags !== 2) throw new Error(`没见过的包：格式 ${format}、标志 ${flags}。Godot 换版本了？对着 core/io/pck_packer.cpp 改 web/stream.mjs`);
  const base = Number(buf.readBigUInt64LE(24));
  let at = Number(buf.readBigUInt64LE(32));
  const files = [];
  const count = buf.readUInt32LE(at);
  at += 4;
  for (let i = 0; i < count; i++) {
    const long = buf.readUInt32LE(at);
    const name = buf.subarray(at + 4, at + 4 + long);
    at += 4 + long;
    const from = base + Number(buf.readBigUInt64LE(at)), size = Number(buf.readBigUInt64LE(at + 8));
    files.push({ path: name.toString("utf8").replace(/\0+$/, ""), name, from, size, tail: buf.subarray(at + 16, at + 36) });
    at += 36;
  }
  return { head: buf.subarray(0, HEAD), files };
}

/** 照新的次序再装一遍：目录挪到最前头，一开门就读得到。返回 [包, 开门那几样到哪儿为止] */
export function repack(buf, first) {
  const { head, files } = readPck(buf);
  const early = new Map(first.map((p, i) => [p, i]));
  const rank = (f) => {
    const p = plain(f.path);
    if (early.has(p)) return early.get(p) / early.size - 1;
    const k = LATER.findIndex((re) => re.test(p));
    return k < 0 ? LATER.length : k;
  };
  const line = files.map((f) => [rank(f), f]).sort((a, b) => a[0] - b[0] || (a[1].path < b[1].path ? -1 : 1));
  const dirSize = 4 + files.reduce((n, f) => n + 40 + f.name.length, 0);
  const up = (n) => Math.ceil(n / ALIGN) * ALIGN;
  let at = up(HEAD + dirSize);
  let gate = at;
  for (const [r, f] of line) {
    f.to = at;
    at = up(at + f.size);
    if (r < 0) gate = at;
  }
  const out = Buffer.alloc(at);
  head.copy(out);
  out.writeBigUInt64LE(BigInt(HEAD), 24);
  out.writeBigUInt64LE(BigInt(HEAD), 32);
  let d = out.writeUInt32LE(files.length, HEAD);
  for (const f of files) {      // 目录的次序不动：引擎不管它，对起来省事
    d = out.writeUInt32LE(f.name.length, d);
    d += f.name.copy(out, d);
    d = out.writeBigUInt64LE(BigInt(f.to - HEAD), d);
    d = out.writeBigUInt64LE(BigInt(f.size), d);
    d += f.tail.copy(out, d);
    buf.copy(out, f.to, f.from, f.from + f.size);
  }
  return [out, gate];
}

/** 切好的几块再拼回一整个包（split.mjs、portable.mjs 要整个的） */
export function wholePck(dir) {
  if (existsSync(join(dir, "index.pck"))) return readFileSync(join(dir, "index.pck"));
  const s = JSON.parse(readFileSync(join(dir, "stream.js"), "utf8").replace(/^window\.TONGSUI_STREAM = |;\s*$/g, ""));
  return Buffer.concat(s.parts.map((p) => readFileSync(join(dir, p))));
}

function swap(file, from, to) {
  const s = readFileSync(file, "utf8");
  if (s.split(from).length !== 2) throw new Error(`${file} 里该正好有一处「${from}」。Godot 换版本了？`);
  writeFileSync(file, s.replace(from, () => to));
}

function main(dir) {
  const first = readFileSync(new URL("./first.txt", import.meta.url), "utf8").split("\n").filter((l) => l && !l.startsWith("#"));
  const [pck, gate] = repack(readFileSync(join(dir, "index.pck")), first);
  rmSync(join(dir, "pck"), { recursive: true, force: true });
  mkdirSync(join(dir, "pck"));
  const parts = [];
  for (let i = 0; i < pck.length; i += CHUNK) {
    const bit = pck.subarray(i, i + CHUNK);
    // 名字跟着内容走：发了新版，还开着旧页面的人不会拿到半新半旧的包
    const name = `pck/${String(parts.length).padStart(3, "0")}-${createHash("sha1").update(bit).digest("hex").slice(0, 10)}.bin`;
    writeFileSync(join(dir, name), bit);
    parts.push(name);
  }
  const open = Math.ceil(gate / CHUNK);
  writeFileSync(join(dir, "stream.js"), `window.TONGSUI_STREAM = ${JSON.stringify({ size: pck.length, chunk: CHUNK, open, parts })};\n`);
  // 引擎把整个包抄进它的内存盘之前，先问外壳要不要接手
  swap(join(dir, "index.js"), "copy_to_fs:function(path,buffer){", "copy_to_fs:function(path,buffer){if(globalThis.TongsuiPack?.mount(FS,path,buffer))return;");
  rmSync(join(dir, "index.pck"));
  const mb = (n) => (n / 1048576).toFixed(0);
  console.log(`✓ 包切成 ${parts.length} 块（${readdirSync(join(dir, "pck")).length} 个文件，共 ${mb(pck.length)} MB），开门先下 ${open} 块 ${mb(Math.min(open * CHUNK, pck.length))} MB`);
}

if (import.meta.url === pathToFileURL(process.argv[1] || "").href) main(process.argv[2] || "build/web");
