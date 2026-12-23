// 配对和大厅的 RPC：开线、输配对码、打开、列表、翻上一世、下载内容、服务器信息。
// 碰 Nakama 的壳文件之一。名字在 main.ts 的 InitModule 里注册。

function randomCode(): string {
  // 去掉容易看错的 0/O/1/I
  var abc = "23456789ABCDEFGHJKLMNPQRSTUVWXYZ";
  var s = "";
  for (var i = 0; i < 6; i++) s += abc.charAt(Math.floor(Math.random() * abc.length));
  return s;
}

function parsePayload(payload: string): { [k: string]: any } {
  if (!payload) return {};
  try {
    return JSON.parse(payload);
  } catch (e) {
    throw new Error("payload 不是合法 JSON");
  }
}

function cleanName(v: any, fallback: string): string {
  var s = typeof v === "string" ? v.replace(/^\s+|\s+$/g, "") : "";
  return s.length > 0 ? s.substring(0, 12) : fallback;
}

/** 服务器开了调试（--runtime.env TONGSUI_DEBUG=1）：认自动驾驶和快进。线上不开 */
function debugOn(ctx: nkruntime.Context): boolean {
  return !!(ctx && ctx.env && ctx.env["TONGSUI_DEBUG"] === "1");
}

/**
 * 一个人过：你挑当青还是当梅（role，不写是青），另一个由电脑陪着（pal.ts）。不用配对码，人生线一开就投胎。
 * pilot（只在调试服务器上认）：你那个座位也由电脑走路做事，界面只管看和点事件（真机自动试玩用）
 */
function lifelineCreateSolo(ctx: nkruntime.Context, logger: nkruntime.Logger, nk: nkruntime.Nakama, p: { [k: string]: any }): string {
  var id = nk.uuidv4();
  var seed = Math.floor(Math.random() * 0x7fffffff);
  var me: Role = p.role === "mei" ? "mei" : "qing";
  var pal = lifeOther(me);
  var rec: LifelineRecord = {
    id: id,
    code: "",
    members: { qing: palUserId(id), mei: palUserId(id) },
    names: { qing: PAL_NAMES.qing, mei: PAL_NAMES.mei },
    matchId: null,
    life: lifeCreate(seed, CONTENT, undefined, eraPickCohort(CONTENT, seed), true),
    solo: pal,
  };
  rec.members[me] = ctx.userId!;
  rec.names[me] = cleanName(p.name, PAL_NAMES[me]);
  rec.names[pal] = cleanName(p.partner, PAL_NAMES[pal]);
  if (p.pilot === true && debugOn(ctx)) rec.pilot = true;
  saveLifeline(nk, rec);
  nk.storageWrite([
    { collection: COL_MINE, key: rec.id, userId: ctx.userId!, value: { role: me, code: "", solo: true }, permissionRead: 1, permissionWrite: 0 },
  ]);
  logger.info("lifeline created %s solo%s", rec.id, rec.pilot ? " (pilot)" : "");
  return JSON.stringify({ lifelineId: rec.id, code: "", role: me, solo: true });
}

/** 青：创建一条人生线，拿到 6 位配对码发给 TA */
var rpcLifelineCreate: nkruntime.RpcFunction = function (ctx, logger, nk, payload) {
  if (!ctx.userId) throw new Error("需要登录");
  var p = parsePayload(payload);
  if (p.solo === true) return lifelineCreateSolo(ctx, logger, nk, p);
  var code = "";
  for (var tries = 0; tries < 8; tries++) {
    code = randomCode();
    if (nk.storageRead([{ collection: COL_CODES, key: code, userId: SYSTEM_USER }]).length === 0) break;
  }
  var rec: LifelineRecord = {
    id: nk.uuidv4(),
    code: code,
    members: { qing: ctx.userId, mei: null },
    names: { qing: cleanName(p.name, "青"), mei: "梅" },
    matchId: null,
    life: null,
  };
  saveLifeline(nk, rec);
  nk.storageWrite([
    { collection: COL_CODES, key: code, userId: SYSTEM_USER, value: { lifelineId: rec.id }, permissionRead: 0, permissionWrite: 0 },
    { collection: COL_MINE, key: rec.id, userId: ctx.userId, value: { role: "qing", code: code }, permissionRead: 1, permissionWrite: 0 },
  ]);
  logger.info("lifeline created %s code=%s", rec.id, code);
  return JSON.stringify({ lifelineId: rec.id, code: code, role: "qing" });
};

/** 梅：输入配对码加入，人生从这一刻开始 */
var rpcLifelineJoin: nkruntime.RpcFunction = function (ctx, logger, nk, payload) {
  if (!ctx.userId) throw new Error("需要登录");
  var p = parsePayload(payload);
  var code = String(p.code || "").toUpperCase();
  var found = nk.storageRead([{ collection: COL_CODES, key: code, userId: SYSTEM_USER }]);
  if (!found.length) throw new Error("配对码不存在");
  var rec = loadLifeline(nk, found[0].value.lifelineId);
  if (!rec) throw new Error("人生线不存在");
  var existing = roleOf(rec, ctx.userId);
  if (existing) return JSON.stringify({ lifelineId: rec.id, role: existing });
  if (rec.members.mei) throw new Error("这条人生线已经有两个人了");

  rec.members.mei = ctx.userId;
  rec.names.mei = cleanName(p.name, "梅");
  var seed = Math.floor(Math.random() * 0x7fffffff);
  rec.life = lifeCreate(seed, CONTENT, undefined, eraPickCohort(CONTENT, seed), true); // 生在哪个年代按种子抽（era.ts）
  saveLifeline(nk, rec);
  nk.storageWrite([
    { collection: COL_MINE, key: rec.id, userId: ctx.userId, value: { role: "mei", code: code }, permissionRead: 1, permissionWrite: 0 },
  ]);
  // 告诉青：TA 来了。青的客户端收到后自动进房间；青不在线的话，下次上线也能在通知里看到
  try {
    nk.notificationsSend([
      { userId: rec.members.qing, subject: "partner_joined", content: { lifelineId: rec.id, name: rec.names.mei }, code: NOTIFY_PARTNER_JOINED, persistent: true },
    ]);
  } catch (e) {
    logger.warn("notify qing failed: %s", String(e));
  }
  logger.info("lifeline %s joined by %s", rec.id, ctx.userId);
  return JSON.stringify({ lifelineId: rec.id, role: "mei" });
};

/**
 * 拉不起房间的原因给玩家看的那一句。Nakama 包的「error creating match: 」、JS 的「TypeError: 」、
 * goja 的调用栈「 at fn (index.js:…)」都去掉；剩下没有中文的就是程序自己的毛病，换一句人话（原文在 logger.error 里）。
 * 有意写给人看的中文原因照原样带出去（比如存档比服务器新：save.ts「存档版本 … 比服务器支持的 … 新」）
 */
function openReason(raw: string): string {
  var out = String(raw || "")
    .replace(/\s+at \S+ \([^)]*\)+/g, "")
    .replace(/^(\s*error creating match:\s*)+/i, "")
    .replace(/^\s*(\w*Error:\s*)+/, "")
    .trim();
  return /[\u4e00-\u9fff]/.test(out) ? out : "服务器出了点小毛病，已经记下了，过一会儿再试";
}

/**
 * 打开人生线：返回正在运行的房间，没有就从存档拉起一个。
 * 两个人可能同一瞬间打开，所以「谁拉起房间」由 matchInit 里带版本号的条件写入决定：
 * 输掉的那个房间在 matchInit 里抛 DUP_MATCH，这里重新读一次存档，返回赢家的房间。
 */
var rpcLifelineOpen: nkruntime.RpcFunction = function (ctx, logger, nk, payload) {
  if (!ctx.userId) throw new Error("需要登录");
  var p = parsePayload(payload);
  // 先对版本：太旧的安装包在这里就拦下，给一句人话，不放进房间里卡住
  var clientProtocol = Number(p.protocol) || 0;
  if (clientProtocol < MIN_CLIENT_PROTOCOL) {
    throw new Error("这个安装包太旧了，和服务器对不上，请装最新版（CLIENT_TOO_OLD " + clientProtocol + " < " + MIN_CLIENT_PROTOCOL + "）");
  }
  var rec = loadLifeline(nk, String(p.lifelineId || ""));
  if (!rec) throw new Error("人生线不存在");
  var role = roleOf(rec, ctx.userId);
  if (!role) throw new Error("这不是你的人生线");
  // 每个回复都带上服务器的协议版本和内容指纹，客户端进房间前据此同步内容
  var reply = function (extra: { [k: string]: any }) {
    var out: { [k: string]: any } = { lifelineId: rec!.id, role: role, protocol: PROTOCOL_VERSION, content: CONTENT.version };
    for (var k in extra) out[k] = extra[k];
    return JSON.stringify(out);
  };
  if (!rec.life) return reply({ matchId: null, waitingForPartner: true, code: rec.code });

  var lastError = "";
  for (var attempt = 0; attempt < 4; attempt++) {
    if (roomUsable(nk, rec)) return reply({ matchId: rec.matchId });
    try {
      return reply({ matchId: nk.matchCreate(MATCH_NAME, { lifelineId: rec.id }) });
    } catch (e) {
      // 另一个人刚好也在拉起房间：DUP_MATCH 里带着赢家的房间；版本冲突就重读存档再来
      lastError = String(e && (e as any).message ? (e as any).message : e);
      var dup = lastError.match(/DUP_MATCH:([^\s"']+)/);
      if (dup) return reply({ matchId: dup[1] });
      logger.info("lifeline_open race on %s: %s", rec.id, lastError);
      rec = loadLifeline(nk, rec.id)!;
    }
  }
  // 四次都没拉起来就不是「撞车」了（比如存档升级失败）：把真正的原因带出去，别只说「正忙」
  logger.error("lifeline_open failed on %s: %s", rec.id, lastError);
  throw new Error("这条人生线暂时打不开：" + openReason(lastError));
};

/**
 * 取服务器这一版的剧情内容（和 client/data/content.json 同一份数据）。
 * 客户端在 lifeline_open 里发现内容指纹和自己带的不一样时调用，分块取完拼起来，缓存在手机上。
 * 这样改剧情只要更新服务器，两台手机不用重装。
 */
var rpcContentGet: nkruntime.RpcFunction = function (ctx, logger, nk, payload) {
  var p = parsePayload(payload);
  var all = JSON.stringify(CONTENT);
  var offset = Math.min(all.length, Math.max(0, Math.floor(Number(p.offset) || 0)));
  var end = Math.min(all.length, offset + CONTENT_CHUNK);
  // 不把一个字拆成两半（UTF-16 代理对）
  var tail = all.charCodeAt(end - 1);
  if (end < all.length && tail >= 0xd800 && tail <= 0xdbff) end -= 1;
  return JSON.stringify({ version: CONTENT.version, total: all.length, offset: offset, chunk: all.substring(offset, end), done: end >= all.length });
};

/** 服务器是哪一版：部署后自检、客户端「服务器设置」里测试连接用 */
var rpcServerInfo: nkruntime.RpcFunction = function () {
  return JSON.stringify({
    protocol: PROTOCOL_VERSION,
    minClientProtocol: MIN_CLIENT_PROTOCOL,
    content: CONTENT.version,
    lifeVersion: LIFE_VERSION,
    events: CONTENT.events.length,
  });
};

/** 列出我的人生线（大厅里的「继续」），带上两人名字和走到了哪一天 */
var rpcLifelineList: nkruntime.RpcFunction = function (ctx, logger, nk) {
  if (!ctx.userId) throw new Error("需要登录");
  // 翻页取全：一页最多 100 条、按键（随机 id）排，只取一页的话「一个人过」开多了会把联机的线挤出列表
  var objs: nkruntime.StorageObject[] = [];
  var cursor: string | undefined = undefined;
  for (var page = 0; page < 20; page++) {
    var list: nkruntime.StorageObjectList = nk.storageList(ctx.userId, COL_MINE, 100, cursor);
    objs = objs.concat(list.objects || []);
    cursor = list.cursor || undefined;
    if (!cursor) break;
  }
  var recs: nkruntime.StorageObject[] = [];
  for (var b = 0; b < objs.length; b += 100) {
    recs = recs.concat(nk.storageRead(objs.slice(b, b + 100).map(function (o) { return { collection: COL_LIFELINES, key: o.key, userId: SYSTEM_USER }; })));
  }
  var byId: { [id: string]: LifelineRecord } = {};
  for (var i = 0; i < recs.length; i++) byId[recs[i].key] = recs[i].value as LifelineRecord;
  var items = objs.map(function (o) {
    var rec = byId[o.key];
    var life = rec ? rec.life : null;
    return {
      lifelineId: o.key,
      role: o.value.role,
      code: o.value.code,
      names: rec ? rec.names : null,
      paired: !!(rec && rec.members.mei),
      /** 一个人过（对门由电脑陪着） */
      solo: !!(rec && rec.solo),
      phase: life ? life.phase : "waiting",
      turn: life ? life.turn : 0,
      /** 第几世 */
      life: life ? life.life || 1 : 1,
      label: life && life.phase !== "roll" ? lifeTimeAt(life.turn).label : null,
      updateTime: o.updateTime,
    };
  });
  items.sort(function (a, b) { return (b.updateTime || 0) - (a.updateTime || 0); });
  return JSON.stringify({ lifelines: items });
};

/**
 * 住户本：翻看这条人生线上走完的某一世。只有这条人生线上的两个人能看；给出去的是 legacyPastView 挑过的那几样。
 * 走完还没换世的这一世从存档里读，换过世的从归档里读。
 */
var rpcLifelinePast: nkruntime.RpcFunction = function (ctx, logger, nk, payload) {
  if (!ctx.userId) throw new Error("需要登录");
  var p = parsePayload(payload);
  var rec = loadLifeline(nk, String(p.lifelineId || ""));
  if (!rec) throw new Error("人生线不存在");
  if (!roleOf(rec, ctx.userId)) throw new Error("这不是你的人生线");
  var n = Math.floor(Number(p.life));
  if (!(n >= 1)) throw new Error("没有这一世");
  var names = rec.names;
  var src: any = null;
  if (rec.life && (rec.life.life || 1) === n) {
    if (rec.life.phase !== "ended") throw new Error("这一世还没走完");
    src = rec.life;
  } else {
    var found = nk.storageRead([{ collection: COL_PAST, key: rec.id + "." + n, userId: SYSTEM_USER }]);
    // 归档坏了（读出来不是一世）和没有这一世一样回话，不把运行时的报错原样给出去
    var kept: any = found.length ? found[0].value : null;
    if (!kept || !kept.past || typeof kept.past !== "object") throw new Error("没有这一世");
    src = kept.past;
    names = kept.names || names;
  }
  return JSON.stringify({ lifelineId: rec.id, names: names, past: legacyPastView(src) });
};
