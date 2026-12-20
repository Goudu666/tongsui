// 存档的读写：一条人生线一个存储对象（lifelines/<id>），走完的一世挪到 lifeline_past。
// 碰 Nakama 的壳文件之一（main / store / rpc / room_view / room），规则文件不许调这里。
// 单写者的规矩见 docs/adr/0004；roomPlain / hostPlain 为什么要有，见 arch.test.mjs 第 4 节（goja 宿主对象）。

function loadLifeline(nk: nkruntime.Nakama, id: string): LifelineRecord | null {
  var r = loadLifelineVersioned(nk, id);
  return r ? r.rec : null;
}

/** meta：只看 matchId、版本号、改几个数（存档冲突、记一笔出错），不整份拷——存档每天整份重写，长卷占了大半 */
function loadLifelineVersioned(nk: nkruntime.Nakama, id: string, meta?: boolean): { rec: LifelineRecord; version: string } | null {
  if (!id) return null;
  var r = nk.storageRead([{ collection: COL_LIFELINES, key: id, userId: SYSTEM_USER }]);
  if (!r.length) return null;
  return { rec: (meta ? r[0].value : hostPlain(r[0].value)) as LifelineRecord, version: r[0].version };
}

/**
 * goja 宿主对象 → 普通 JS 对象。
 * 真 Nakama 上，storageRead 读出来的、房间每一跳交进来的局面都是 Go 的 map / slice 包出来的宿主对象（不是 JS 对象）：
 * 同一跳里刚整条赋进去的数组（x.f = [...]、x.f = x.f.filter(...)、x.f || (x.f = [])、带着数组的新对象）读回来是一份值拷贝，
 * 往上 push 的东西静悄悄丢了，splice/shift 在尾巴留个空位（11-28：投胎时 14 个标记剩 5 个、每世第一封信丢、owed=[null] 房间崩）。
 * Node 单测里没有宿主对象，测不出来。所以局面进门先换成普通 JS 对象，规则代码里怎么改都和 Node 里一样；
 * 回去的时候 Nakama 照常把它导出成 Go 的值，下一跳再交进来。tools/goja/ 用真 goja 对照纯 JS 跑整局，查这一类。
 */
function hostPlain<T>(x: T): T {
  return x === undefined || x === null ? x : JSON.parse(JSON.stringify(x));
}

/**
 * 房间的局面进门换成普通对象（见 hostPlain）。长卷 life.log 原样留着宿主数组：它占了存档大半、每一跳整份拷太贵
 * （真 goja 上 50 万字的存档整份拷一跳 30~90 ms，留着长卷拷其余的约 1 ms），而它是上一跳交进来的（Go 那边是指针），
 * 原地 push 是对的。规矩：往 s.log 里 push 的那一条，push 完就别再改（要改先改好再 push，或者改完 s.log[i] = 它 再写回去）
 */
function roomPlain(state: LifelineMatch): LifelineMatch {
  var out: any = {};
  for (var k in state) {
    var v = (state as any)[k];
    if (k !== "record" || !v) { out[k] = hostPlain(v); continue; }
    var rec: any = {};
    for (var rk in v) {
      var rv = v[rk];
      if (rk !== "life" || !rv) { rec[rk] = hostPlain(rv); continue; }
      var life: any = {};
      for (var lk in rv) life[lk] = lk === "log" ? rv.log : hostPlain(rv[lk]);
      rec.life = life;
    }
    out.record = rec;
  }
  return out as LifelineMatch;
}

/** 房间还活着吗（Nakama 重启、房间超时关闭后，存档里的 matchId 会失效） */
function matchAlive(nk: nkruntime.Nakama, matchId: string | null): boolean {
  if (!matchId) return false;
  try {
    return !!nk.matchGet(matchId);
  } catch (e) {
    return false;
  }
}

/** 存档里记的房间能不能用：查得到，或者是刚刚拉起、还没登记完的 */
function roomUsable(nk: nkruntime.Nakama, rec: LifelineRecord): boolean {
  if (!rec.matchId) return false;
  if (rec.matchClaimedAt && Date.now() - rec.matchClaimedAt < MATCH_CLAIM_GRACE_MS) return true;
  return matchAlive(nk, rec.matchId);
}

/** 写存档，返回新的版本号。给了 version 就是条件写入：存档已经被别人改过时抛错 */
function saveLifeline(nk: nkruntime.Nakama, rec: LifelineRecord, version?: string): string {
  var w: nkruntime.StorageWriteRequest = { collection: COL_LIFELINES, key: rec.id, userId: SYSTEM_USER, value: rec as any, permissionRead: 0, permissionWrite: 0 };
  if (version) w.version = version;
  var acks = nk.storageWrite([w]);
  return acks && acks.length ? acks[0].version : "";
}

/**
 * 换世之前把走完的这一世挪到单独的存储对象里：长卷占了存档的绝大部分，而存档每天整份重写，不能跟着世数涨。
 * 键由人生线和世数定，内容由存档定，所以重跑一遍写下的是同一份（先归档、再换存档，中途断了下次接着来）。
 */
function archiveLife(nk: nkruntime.Nakama, rec: LifelineRecord) {
  var life = rec.life!;
  var past: { [k: string]: any } = {};
  for (var k in life) if (k !== "legacy" && k !== "again" && k !== "rng" && k !== "seed") past[k] = (life as any)[k];
  nk.storageWrite([{
    collection: COL_PAST, key: rec.id + "." + (life.life || 1), userId: SYSTEM_USER,
    value: { lifelineId: rec.id, life: life.life || 1, names: rec.names, past: past }, permissionRead: 0, permissionWrite: 0,
  }]);
}

function roleOf(rec: LifelineRecord, userId: string): Role | null {
  if (rec.members.qing === userId) return "qing";
  if (rec.members.mei === userId) return "mei";
  return null;
}
