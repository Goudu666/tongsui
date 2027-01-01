// 网页单机版：把服务器（server/build/index.js，和 Nakama 上跑的是同一份规则）放进浏览器里跑，
// 对门那个人由电脑陪着过。Godot 网页版通过 JavaScriptBridge 调 window.TongsuiLocal：
//   rpcCall(name, json) → json   和 Nakama 的 RPC 一样（lifeline_create / open / list / past / content_get）
//   joinMatch(matchId, metaJson) 进房间
//   sendMsg(op, json)            房间消息（MOVE / ACT / CHOOSE …）
//   leaveMatch()                 回大厅
//   drain() → json               服务器发给我的消息，[{op, data}]，客户端每帧来取
//   seat(userId)                 另一个人的一份一样的接口：安装包里自带规则时，同一个 Wi‑Fi 里的第二台手机从这儿进来
// 安装包里也跑这一份：web/box.js 先把浏览器的那几样东西备好（client/scripts/net/rules_box.gd）。
// 存档：假 Nakama 的存储整份写进 localStorage（换浏览器、清缓存就没了）。
// 规则一行不改：房间、影子、主线、关口、结局都走 matchLoop，所以这里玩到的就是联机版的规则。
//
// 对门的电脑不在这个文件里：开的是服务器的「一个人过」（lifeline_create 带 solo，server/src/pal.ts），
// 和安装包里一个人过是同一个人、同一份代码。原来这里另有一份照着抄的（2026-12-19 删掉）：两边越改越不一样——
// 这边的不会回信；这边的人算联机的真人，对门定了九十秒你没动，影子就替你把这一段定了（菜单上却写着「日子停着等你」）。
// 老存档（对门记的是 u-pal-…）在 loadStore 里改成一个人过的那种，接着过。
//
// 打包：node web/build.mjs 把 server/build/index.js 包进一个函数作用域（不污染 window、不用 eval），和本文件拼成 tongsui-local.js。
/* global TongsuiServer */
(function () {
  "use strict";
  var S = TongsuiServer; // build.mjs 包出来的：服务器所有顶层函数和常量
  var C = S.CONTENT;
  var OP = S.OP;
  var TICK = S.TICK_RATE || 10;
  var SYSTEM_USER = "00000000-0000-0000-0000-000000000000";
  var STORE_KEY = "tongsui.local.v1";
  var ME = { userId: "u-me-0000000000", username: "me" };
  /** 跑在安装包里：一个人过还是两个人过，由开线的人说；网页上只有一个人过 */
  var BOX = !!window.TONGSUI_BOX;
  /** 2026-12-19 以前的存档里，对门那个座位记的是这个假用户 */
  var OLD_PAL_USER = "u-pal-000000000";

  var logger = {
    info: function () {}, debug: function () {},
    warn: function () { console.warn.apply(console, ["[同岁]"].concat([].slice.call(arguments))); },
    error: function () { console.error.apply(console, ["[同岁]"].concat([].slice.call(arguments))); },
  };

  // ---------------- 假 Nakama：存储进 localStorage ----------------
  var store = new Map();
  var ver = 0, matchSeq = 0, clock = 1000;
  function k(c, key, u) { return c + "/" + u + "/" + key; }
  function loadStore() {
    try {
      var raw = localStorage.getItem(STORE_KEY);
      if (!raw) return;
      var o = JSON.parse(raw);
      ver = o.ver || 0; clock = o.clock || 1000;
      for (var key in o.items) store.set(key, o.items[key]);
      // 上一次开着的房间随页面一起没了：把存档里记的房间清掉，下次打开重新拉一个
      store.forEach(function (v, key) {
        if (key.indexOf("lifelines/" + SYSTEM_USER + "/") !== 0 || !v.value) return;
        v.value.matchId = null; v.value.matchClaimedAt = null;
        adoptOldSave(v.value);
      });
    } catch (e) { console.warn("[同岁] 读存档失败", e); }
  }
  /** 老存档：对门是个假用户、算两个人联机的线 → 改成服务器的「一个人过」（对门的座位交给 pal.ts） */
  function adoptOldSave(rec) {
    if (!rec.members || rec.members.mei !== OLD_PAL_USER) return;
    rec.members.mei = S.palUserId(rec.id);
    rec.solo = "mei";
    rec.code = "";
    var mine = store.get(k("my_lifelines", rec.id, ME.userId));
    if (mine && mine.value) mine.value.solo = true;
    store.delete(k("my_lifelines", rec.id, OLD_PAL_USER));
  }
  var saveTimer = null;
  function writeStore() {
    try {
      var items = {};
      store.forEach(function (v, key) { items[key] = v; });
      localStorage.setItem(STORE_KEY, JSON.stringify({ ver: ver, clock: clock, items: items }));
    } catch (e) { console.warn("[同岁] 存档写不进浏览器", e); }
  }
  function saveStore() {
    if (saveTimer) return;
    saveTimer = setTimeout(function () { saveTimer = null; writeStore(); }, 300);
  }
  var clone = typeof structuredClone === "function" ? structuredClone : function (x) { return JSON.parse(JSON.stringify(x)); };
  var decoder = new TextDecoder(), encoder = new TextEncoder();
  var matches = new Map();
  var nk = {
    uuidv4: function () { return "xxxxxxxx-xxxx-4xxx-yxxx-xxxxxxxxxxxx".replace(/[xy]/g, function (ch) { var r = (Math.random() * 16) | 0; return (ch === "x" ? r : (r & 3) | 8).toString(16); }); },
    storageRead: function (reqs) {
      var out = [];
      reqs.forEach(function (r) {
        var o = store.get(k(r.collection, r.key, r.userId));
        if (o) out.push({ key: r.key, value: clone(o.value), version: o.version, updateTime: o.updateTime });
      });
      return out;
    },
    storageWrite: function (ws) {
      ws.forEach(function (w) {
        var cur = store.get(k(w.collection, w.key, w.userId));
        if (w.version !== undefined) {
          var ok = w.version === "*" ? !cur : cur && cur.version === w.version;
          if (!ok) throw new Error("Storage write rejected - version check failed.");
        }
      });
      var res = ws.map(function (w) {
        var version = "v" + ++ver;
        store.set(k(w.collection, w.key, w.userId), { value: clone(w.value), version: version, updateTime: ++clock });
        return { collection: w.collection, key: w.key, userId: w.userId, version: version };
      });
      saveStore();
      return res;
    },
    storageList: function (u, c) {
      var objects = [];
      store.forEach(function (o, key) {
        if (key.indexOf(c + "/" + u + "/") === 0) objects.push({ key: key.split("/")[2], value: o.value, updateTime: o.updateTime });
      });
      return { objects: objects };
    },
    matchCreate: function (name, params) {
      var id = "local-" + ++matchSeq + ".web";
      var init = S.matchInit({ matchId: id }, logger, nk, params);
      matches.set(id, { id: id, state: init.state, tick: 1, inbox: [], here: {} });
      return id;
    },
    matchGet: function (id) { return matches.has(id) ? { matchId: id } : null; },
    notificationsSend: function () {},
    binaryToString: function (b) { return decoder.decode(b); },
  };

  // ---------------- 房间：一秒十跳 ----------------
  var outbox = {}; // 谁的信放谁那一格
  var room = null;
  var sessionSeq = 0;
  function post(userId, op, data) { (outbox[userId] || (outbox[userId] = [])).push({ op: op, data: data }); }
  function anyone(m) { return Object.keys(m.here).length > 0; }
  var dispatcher = {
    broadcastMessage: function (op, data, to) {
      if (!room) return;
      for (var id in room.here) {
        var p = room.here[id];
        if (!to || to.some(function (q) { return q.sessionId === p.sessionId; })) post(id, op, data);
      }
    },
  };
  function msg(p, op, body) { return { sender: p, opCode: op, data: encoder.encode(JSON.stringify(body)) }; }

  function joinRoom(user, matchId, meta) {
    var m = matches.get(matchId);
    if (!m) return false;
    if (room && room !== m) room = null;
    room = m;
    var p = { userId: user.userId, sessionId: "s-" + user.username + "-" + ++sessionSeq, username: user.username, node: "web" };
    var att = S.matchJoinAttempt({}, logger, nk, dispatcher, m.tick, m.state, p, meta || {});
    if (!att || !att.accept) { post(user.userId, OP.ERROR, JSON.stringify({ message: (att && att.rejectMessage) || "进不了房间" })); return false; }
    m.state = att.state;
    m.here[user.userId] = p;
    m.state = S.matchJoin({}, logger, nk, dispatcher, m.tick, m.state, [p]).state;
    return true;
  }

  function step() {
    if (!room || !anyone(room)) return; // 都回了大厅：房间停着等，不让影子替你过
    var m = room;
    var msgs = m.inbox; m.inbox = [];
    var res = S.matchLoop({}, logger, nk, dispatcher, m.tick++, m.state, msgs);
    if (res === null) {
      matches.delete(m.id);
      for (var id in m.here) post(id, OP.ERROR, JSON.stringify({ message: "房间出了点问题，回大厅再进一次" }));
      room = null;
      return;
    }
    m.state = res.state;
  }

  // 页面在后台时不跑（浏览器本来也会把定时器压到一秒一次）；回来以后接着过，不追赶
  var last = performance.now(), acc = 0, speed = 1;
  setInterval(function () {
    var now = performance.now();
    if (document.hidden) { last = now; acc = 0; return; }
    acc += Math.min(now - last, 500);
    last = now;
    var dt = 1000 / TICK / speed;
    while (acc >= dt) { acc -= dt; step(); }
  }, 1000 / TICK / 2);

  // 关页面、切到后台：房间平时三十秒存一次，这时候马上存一次，关掉再开从刚才那一刻接着过
  function saveNow() {
    if (!room) return;
    try { S.save(nk, logger, room.state, room.tick); } catch (e) { console.warn("[同岁] 存不上", e); }
    if (saveTimer) { clearTimeout(saveTimer); saveTimer = null; }
    writeStore();
  }
  if (typeof addEventListener === "function") {
    addEventListener("pagehide", saveNow);
    addEventListener("visibilitychange", function () { if (document.hidden) saveNow(); });
  }

  // ---------------- 给 Godot 的接口 ----------------
  var RPC = {
    lifeline_create: "rpcLifelineCreate", lifeline_join: "rpcLifelineJoin", lifeline_open: "rpcLifelineOpen",
    lifeline_list: "rpcLifelineList", lifeline_past: "rpcLifelinePast", content_get: "rpcContentGet", server_info: "rpcServerInfo",
  };
  function callRpc(name, payload, user) {
    var fn = S[RPC[name]];
    if (!fn) throw new Error("没有这个接口：" + name);
    return JSON.parse(fn({ userId: user.userId }, logger, nk, JSON.stringify(payload || {})));
  }
  loadStore();
  function seat(user) {
    return {
      rpcCall: function (name, json) {
        try {
          var payload = json ? JSON.parse(json) : {};
          // 网页单机：开的都是「一个人过」的线，对门由服务器里的电脑陪着（pal.ts），不用配对码
          if (!BOX && name === "lifeline_create") payload.solo = true;
          return JSON.stringify(callRpc(name, payload, user));
        } catch (e) {
          return JSON.stringify({ __error: String((e && e.message) || e) });
        }
      },
      joinMatch: function (matchId, metaJson) {
        try { return joinRoom(user, matchId, metaJson ? JSON.parse(metaJson) : {}); } catch (e) { console.error(e); return false; }
      },
      sendMsg: function (op, json) {
        if (!room || !room.here[user.userId]) return;
        room.inbox.push(msg(room.here[user.userId], Number(op), JSON.parse(json)));
      },
      leaveMatch: function () {
        if (!room || !room.here[user.userId]) return;
        var p = room.here[user.userId];
        room.state = S.matchLeave({}, logger, nk, dispatcher, room.tick, room.state, [p]).state;
        delete room.here[user.userId];
      },
      drain: function () {
        var o = outbox[user.userId];
        if (!o || !o.length) return "";
        outbox[user.userId] = [];
        return JSON.stringify(o);
      },
    };
  }
  window.TongsuiLocal = Object.assign(seat(ME), {
    version: 1,
    seat: function (userId) { return seat({ userId: userId, username: userId.slice(0, 20) }); },
    /** 调试用：清掉整份存档 */
    wipe: function () { localStorage.removeItem(STORE_KEY); location.reload(); },
    _debug: function () { return { room: room, S: S, step: step, saveNow: saveNow }; },
    /** 调试用：让电脑替你也过（试玩、截图用），speed 是快进倍数。你那个座位上也坐一个 pal.ts 的人（事件、投胎也替你点） */
    _autopilot: function (on, x) {
      if (x) speed = Math.max(1, Math.min(8, Number(x)));
      if (!room || !room.here[ME.userId]) return;
      var mine = S.roleOf(room.state.record, ME.userId);
      var pals = Object.assign({}, room.state.pals || {});
      if (on) pals[mine] = S.palNew(mine, TICK); else delete pals[mine];
      room.state.pals = pals;
    },
  });
})();
