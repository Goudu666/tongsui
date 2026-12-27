#!/usr/bin/env node
// 结局页的样张：让机器人按某种活法把一辈子过完，存成结局时服务器发给客户端的那份 life（和 room_view.ts 的 snapshot 一个挑法）。
//   npm run build && node tools/shots/ending_dump.mjs [--seed=7] [--way=搭伴念书] [--out=tools/shots/ending_sample.json]
//   --list=40   不存，先把 40 个种子各过一遍，列出结局、岁数、回忆、孩子，挑一个好看的
// 两个人叫「小满」「阿蘅」（和别的截图一样）。截图脚本 tools/shots/ending.gd 读它。
import { writeFileSync } from "node:fs";
import { live, WAYS, climb, G, C } from "../paths.mjs";

const args = Object.fromEntries(process.argv.slice(2).map((a) => a.replace(/^--/, "").split("=")));
const NAMES = { qing: "小满", mei: "阿蘅" };
// live() 里写死了「青」「梅」：换成样张的名字（名字进了日志里的字，事后替换不干净）
G(`var __confirm = lifeConfirm; lifeConfirm = function (s, c, r, n) { return __confirm(s, c, r, ${JSON.stringify(NAMES)}); }; 0`);

function lifeOf(seed, way) {
  const { s } = live(seed * 7919, WAYS[way], 200, climb);
  return s;
}

/** room_view.ts snapshot() 的挑法：不给随机数、世界、原样的 duet；带上年代和完整日志 */
function view(s, role) {
  const out = {};
  for (const k of Object.keys(s)) if (!["rng", "seed", "world", "duet", "eras"].includes(k)) out[k] = s[k];
  out.duet = G("duetView")(s, role);
  out.cohort = G("eraView")(s, C).cohort;
  out.era = null;
  out.log = G("duetLogView")(s, role, s.log);
  out.logTotal = s.log.length;
  out.world = null;
  delete out.folk;
  out.part_folk = G("folkView")(s, C); // 来送的人（ui/folk_farewell.gd）
  return JSON.parse(JSON.stringify(out));
}

const way = args.way || "搭伴念书";
if (args.list) {
  for (let seed = 1; seed <= Number(args.list); seed++) {
    const s = lifeOf(seed, way);
    const p = s.persons;
    console.log(`seed ${seed}: ${s.ending.pair} | ${s.ending.lives.qing}(${p.qing.diedAtAge}) ${s.ending.lives.mei}(${p.mei.diedAtAge}) | 回忆 ${s.memories.length} 亲近 ${Math.round(s.bond.close)} 孩子 ${(s.kids || []).length} 钱 ${Math.round(p.qing.money)}/${Math.round(p.mei.money)}`);
  }
} else {
  const s = lifeOf(Number(args.seed || 7), way);
  const out = args.out || "tools/shots/ending_sample.json";
  writeFileSync(out, JSON.stringify(view(s, "qing")));
  console.log(`✓ ${out}：${s.ending.pair} / ${s.ending.lives.qing} / ${s.ending.lives.mei}`);
}
