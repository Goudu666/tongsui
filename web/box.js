// 安装包里自带的规则：QuickJS 里没有浏览器的那几样东西，这儿备一份最小的，再跑 web/local.js（同一份，一行不另写）。
// node web/build.mjs --box 把本文件、服务器和 local.js 拼成 client/data/rules.js.gz，client/scripts/net/rules_box.gd 装进规则机。
// 给那边用的是四个全局函数，字符串进、字符串出：
//   boxStart(saved)      saved 是上回 boxDisk 给的那一份，头一回是空的
//   boxCall(what, json)  rpc [谁, 名字, 内容] / join [谁, 房间, 进房带的话] / send [谁, 号, 内容] / leave [谁]
//   boxStep(ms)          过了多少毫秒。回 {谁: [{op, data}…]}，没有就是空的
//   boxDisk(now)         存档变过就回整份，没变过是空的；now 不空是马上存（切到后台、关游戏）
/* exported boxCall, boxStep, boxDisk */
/* global boxRun */
var window = globalThis;
var TONGSUI_BOX = true;
var document = { hidden: true }; // local.js 自己的钟不走，这边的 boxStep 推
var boxStore = {}, boxDirty = false, boxLate = [], boxAcc = 0, boxSeats = {}, boxSaid = [];
var localStorage = {
  getItem: function (k) { return k in boxStore ? boxStore[k] : null; },
  setItem: function (k, v) { boxStore[k] = String(v); boxDirty = true; },
  removeItem: function (k) { delete boxStore[k]; boxDirty = true; },
};
function setInterval() { return 0; }
function setTimeout(f) { boxLate.push(f); return boxLate.length; }
function clearTimeout(i) { boxLate[i - 1] = null; }
var performance = { now: function () { return Date.now(); } };
// 房间里的消息本来就是字符串，不用真转
function TextEncoder() {}
TextEncoder.prototype.encode = function (s) { return s; };
function TextDecoder() {}
TextDecoder.prototype.decode = function (s) { return s; };
function boxSay() { if (boxSaid.length < 50) boxSaid.push([].slice.call(arguments).map(String).join(" ")); }
var console = { log: boxSay, warn: boxSay, error: boxSay, info: boxSay };

/** 谁的那份接口。"" 是这台手机的主人 */
function boxSeat(who) { return who ? boxSeats[who] || (boxSeats[who] = window.TongsuiLocal.seat(who)) : window.TongsuiLocal; }

function boxStart(saved) {
  if (saved) boxStore = JSON.parse(saved);
  boxRun();
}

function boxCall(what, json) {
  var a = JSON.parse(json), s = boxSeat(a[0]);
  if (what === "rpc") return s.rpcCall(a[1], a[2]);
  if (what === "join") return s.joinMatch(a[1], a[2]) ? "1" : "";
  if (what === "send") { s.sendMsg(a[1], a[2]); return ""; }
  if (what === "leave") { s.leaveMatch(); return ""; }
  throw new Error("不认得：" + what);
}

function boxStep(ms) {
  // 卡了一下不追赶：一回最多补半秒
  boxAcc += Math.min(Number(ms) || 0, 500);
  var d = window.TongsuiLocal._debug(), dt = 1000 / (d.S.TICK_RATE || 10), out = {}, any = false;
  while (boxAcc >= dt) { boxAcc -= dt; d.step(); }
  [""].concat(Object.keys(boxSeats)).forEach(function (who) {
    var text = boxSeat(who).drain();
    if (text) { out[who] = text; any = true; }
  });
  if (boxSaid.length) { out["!"] = JSON.stringify(boxSaid); boxSaid = []; any = true; }
  return any ? JSON.stringify(out) : "";
}

function boxDisk(now) {
  if (now) window.TongsuiLocal._debug().saveNow();
  var late = boxLate; boxLate = [];
  late.forEach(function (f) { if (f) f(); });
  if (!boxDirty) return "";
  boxDirty = false;
  return JSON.stringify(boxStore);
}
