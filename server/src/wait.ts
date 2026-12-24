// 两个人的日子里谁等谁：一件事摆着、有人还没选时等他多久，影子才替他选；人都不在（或者只剩走了的那个在看）时日子停不停。
// 纯规则，不碰 Nakama：房间（room.ts）把谁在线、谁刚才在场告诉它，它说该等谁、等多久。
//
// 分三种人（docs/TECH.md「两个人过一辈子」）：
//   一直不在的    影子十几秒就替他选，在的那个人不用干等
//   刚才还在的    多半是切出去了（来电话、去微信上商量），等久一点；关口等三分钟，那是一辈子的事
//   在线却不动的  手机放桌上了。对门已经选完在等他，才开始数；没人等他就一直等着他

var HOLD_GONE = 12;            // 一直不在的（原来 30 秒：刚上手的人对着「TA 还在想……」干等半分钟，以为卡了）
var HOLD_STEPPED_OUT = 60;     // 这件事摆出来以后才走开的
var HOLD_STEPPED_OUT_GATE = 180; // 同上，关口
var HOLD_IDLE = 90;            // 在线、不动，和一段日子的 SLOT_PATIENCE 一样长
var HOLD_IDLE_GATE = 240;      // 同上，关口：卡上写着「可以商量」，两个人真会商量几分钟
var HOLD_SURVIVOR_MS = 3 * 24 * 3600 * 1000; // 走了的那个人在看、活着的那个人多久没来，才由影子把剩下的日子过完

/** 正在等谁、等多久。roles：影子要替的那几个人；away：他不在线 */
interface EventHold { key: string; roles: Role[]; secs: number; away: boolean }

/** 发给两边看的（WORLD 的 hold）：等的是谁、还有几秒影子替他定、他在不在线；slot：等的是这一段，不是一件事 */
interface HoldView { role: Role; sec: number; away: boolean; slot: boolean }

/** 一件事的名字：同一天的同一件 */
function waitKey(s: LifeState): string {
  return s.world && s.world.event ? s.turn + "|" + s.world.event.eventId : "";
}

/**
 * 日子走不走。活着的人里有一个在，就走（另一个由影子过）。
 * 谁都不在：停。只有走了的那个人在看：也停，等活着的那个人自己回来过；他三天没来（goneMs），影子替他过完，好让这一世有个头
 */
function waitRuns(s: LifeState, here: { [R in Role]: boolean }, goneMs: number): boolean {
  if (!here.qing && !here.mei) return false;
  var alive = ROLES.filter(function (r) { return !s.persons || s.persons[r].alive; });
  if (alive.length === 0 || alive.some(function (r) { return here[r]; })) return true;
  return goneMs >= HOLD_SURVIVOR_MS;
}

/**
 * 眼前这件事该不该数着等：该的话等谁、等几秒。null 是不数（没有事、没人在等、要两个人动手的事自己有钟）。
 * seen：这件事摆出来以后，这个人在过场。unhurried：不催的那个人（一个人过时的你：对门是电脑，日子停着等你）
 */
function waitEvent(s: LifeState, c: Content, here: { [R in Role]: boolean }, seen: { [R in Role]?: boolean }, unhurried: Role | null): EventHold | null {
  var pe = s.world && s.world.event;
  if (!pe || tandemIs(c, pe) || duoOn(c, pe)) return null;
  var missing = pe.talk ? talkOwes(pe) : pe.roles.filter(function (r) { return !pe!.choices[r]; });
  if (missing.length === 0) return null;
  var gate = pe.kind === "milestone";
  var away = missing.filter(function (r) { return !here[r]; });
  var key = waitKey(s) + "|" + missing.join("+");
  if (away.length === missing.length) {
    var stepped = missing.some(function (r) { return !!seen[r]; });
    return { key: key + "|away", roles: missing, secs: !stepped ? HOLD_GONE : gate ? HOLD_STEPPED_OUT_GATE : HOLD_STEPPED_OUT, away: true };
  }
  if (away.length > 0 || missing.length > 1) return null; // 在的那个人自己也还没选：谁也没在等谁
  var other = lifeOther(missing[0]);
  if (missing[0] === unhurried) return null;
  if (!here[other] || !s.persons || !s.persons[other].alive) return null;
  return { key: key + "|idle", roles: missing, secs: gate ? HOLD_IDLE_GATE : HOLD_IDLE, away: false };
}

/** 一个人这一段定了、另一个还没定，还剩几秒影子替他定 */
function waitSlot(s: LifeState, here: { [R in Role]: boolean }, unhurried: Role | null): HoldView | null {
  var w = s.world;
  if (!w || w.event || w.playing || w.wait <= 0) return null;
  var waiting = worldAliveRoles(s).filter(function (r) { return !worldReady(s, r); });
  if (waiting.length !== 1 || waiting[0] === unhurried) return null;
  return { role: waiting[0], sec: Math.max(0, Math.ceil(SLOT_PATIENCE - w.wait)), away: !here[waiting[0]], slot: true };
}
