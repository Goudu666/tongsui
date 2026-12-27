// Nakama 入口：配对 RPC + 权威实时房间「lifeline」
//
// 碰 Nakama 的只有五个壳文件（server/test/boundary.test.mjs 守着），规则都在别的文件里：
//   main.ts       这一份：常量、协议版本、消息号、存档和房间的形状、注册（InitModule）
//   store.ts      存档读写（单写者、条件写入、把宿主对象换成普通对象）
//   rpc.ts        配对和大厅的 RPC
//   room_view.ts  房间往外发的：快照、WORLD 和增量、谁在线
//   room.ts       七个房间回调、收消息、每一跳、存档、出错回滚
//
// 一条 lifeline = 两个人的一生。存档在 storage(lifelines/<id>)，房间只是它在线时的载体：
// 两人都下线后房间会关闭，下次 lifeline_open 时从存档重新拉起。
// 房间流程：抽卡（roll）→ 人生（life：河畔里实时走动、行动、事件）→ 结束（ended）→ 两人都点了「再来一世」→ 抽卡……
// 再来一世还是同一条 lifeline、同一份存档：上一世攒下的东西在 life.legacy 里跟着走（legacy.ts）。

var SYSTEM_USER = "00000000-0000-0000-0000-000000000000";
var COL_LIFELINES = "lifelines";
var COL_CODES = "pair_codes";
var COL_MINE = "my_lifelines";
var COL_PAST = "lifeline_past"; // 走完的一世（长卷在这儿）：键是 人生线 id + "." + 第几世，换世时从存档里挪过来
var MATCH_NAME = "lifeline";
var TICK_RATE = 10; // 走动需要实时，一秒十跳
var WORLD_BROADCAST_EVERY = 2; // 每 2 跳（5Hz）广播一次世界状态，客户端插值
var SAVE_EVERY_SECONDS = 30;
var EMPTY_CLOSE_SECONDS = 120; // 房间空了多久后关闭
var MOVE_MAX_DT = 1.0; // 两次 MOVE 之间最多按 1 秒算限速，防止站久了一步瞬移
var NOTIFY_PARTNER_JOINED = 101; // 通知码：TA 输入了配对码
var NOTIFY_PARTNER_ONLINE = 102; // 通知码：TA 进了人生线（你不在房间里时）
var DUP_MATCH = "DUP_MATCH:"; // matchInit 发现已有房间时抛出的错误前缀
var MATCH_CLAIM_GRACE_MS = 15000; // 刚写进存档的 matchId 在这段时间内一律当作活着
var SHADOW_GRACE_SECONDS = 10; // 掉线这么久之内不交给影子：切网络、进电梯的几秒钟，人还是自己的

/**
 * 协议版本。服务器和安装包是分开更新的（服务器 ship.sh 一下就换了，手机要重装 APK），所以进房间前先对一下：
 * - 改了消息的含义、加了客户端必须懂的东西：PROTOCOL_VERSION + 1，client/scripts/net/protocol.gd 的 VERSION 跟着改
 * - 旧客户端没法再用了：把 MIN_CLIENT_PROTOCOL 提到能用的最低版本，旧包会看到「请装新版」，而不是卡在看不懂的界面里
 * 剧情内容不走这个：内容有自己的指纹 CONTENT.version，客户端发现不一样会自己下载（content_get）。
 */
var PROTOCOL_VERSION = 11; // 2：关口（上锁的选项）、日程、目标、属性进了 WORLD；schoolDay 没了  3：传承（老物件、再来一世），旧包可以忽略
// 4：一天五段（WORLD 多了 slot / ready / playing，新消息 PASS / CANCEL）；放风筝小游戏（20 / 21）拿掉。旧包不会按「就这么过」，一段都过不去
// 5：一张张横着的图（世界坐标按图分条，人只左右走，新消息 EXIT 走出口）。旧包画的还是原来那张大地图，对不上
// 6：主线（EVENT 会是 content.story 里的事、带上了锁的选项；WORLD 多了 story 纸带）。旧包找不到主线事件，弹出来是空的
// 7：一件一件做（ACT 可以带 once，WORLD 的 actors 多了 pm / sp / did）。旧包不带 once，还是整段做到点，照样能玩
// 8：点位是一张菜单（ACT 可以带 action，点的是菜单上哪一件）。旧包不带，做的是菜单头一件，和原来一样
// 9：WORLD 只发变了的那几栏（带 dl，见 worldDelta）。只发给报了 9 的安装包，旧包照旧回回收整份
// 10：要两个人同时动手的事（新消息 TANDEM，WORLD 的 event 多了 tandem、多了 early）。旧包不认：它那个座位由服务器跟着数，照样过得去
// 11：街上打招呼（33 EMOTE），旧包不收。不进存档、不影响日子怎么过。
var MIN_CLIENT_PROTOCOL = 6;
/** 从这个协议版本起，安装包才认识传承的消息（31 AGAIN）。和 protocol.gd 的 LEGACY_SINCE 是同一个数 */
var LEGACY_SINCE_PROTOCOL = 3;
/** 从这个协议版本起，ACT 认 action（点位菜单）。和 protocol.gd 的 MENU_SINCE 是同一个数 */
var MENU_SINCE_PROTOCOL = 8;
/** 从这个协议版本起，安装包认 WORLD 的增量（dl）。和 protocol.gd 的 WORLD_DELTA_SINCE 是同一个数 */
var WORLD_DELTA_SINCE_PROTOCOL = 9;
/** 从这个协议版本起，安装包认要两个人同时动手的事（32 TANDEM）。和 protocol.gd 的 TANDEM_SINCE 是同一个数 */
var TANDEM_SINCE_PROTOCOL = 10;
var EMOTE_SINCE_PROTOCOL = 11;
/** 认增量的安装包每隔这么多回 WORLD 收一回整份（5 秒）：万一哪一回没并上，最多错这么久 */
var WORLD_KEYFRAME_EVERY = 25;
var CONTENT_CHUNK = 48000; // content_get 一次回多少个字符：整份内容两百多万字符，分几十次取，不撞单条消息的大小上限（客户端最多取 200 次）

/** 客户端 ↔ 服务端消息号，client/scripts/net/protocol.gd 里保持一致 */
var OP = {
  SNAPSHOT: 1, // s→c 完整状态 { lifelineId, names, life, you, online, protocols }  protocols：两人安装包的协议版本，不在线是 0
  ROLL: 2, // c→s { reroll: true } | { confirm: true } | { heirloom: 老物件 id | null } 挑一件老物件带上 / 放下
  ROLL_STATE: 3, // s→c { rolls }  每人带着 house（家业传了几代）、offer（摆在面前的老物件）、heirloomId（挑中的）
  MOVE: 4, // c→s { x, y }
  ACT: 5, // c→s { spot, once?, action? }
  CHOOSE: 6, // c→s { optionId }（旧客户端带的 guess 不认了：猜 TA 砍了）
  WORLD: 7, // s→c 精简世界状态（5Hz）
  EVENT: 8, // s→c { event } 有事件开始了
  ERROR: 9, // s→c { message }
  LOG: 10, // s→c { entries } 事件结算、同框、一天结束、死亡
  PRESENCE: 11, // s→c { online }
  PING: 12, // c→s { t } 心跳，客户端用来测延迟、发现死连接
  PONG: 13, // s→c { t, tick } 原样带回 t，附上服务器 tick
  PASS: 22, // c→s {} 这一段歇着（不做正经事，等这一段过去）
  CANCEL: 23, // c→s {} 改主意：撤回这一段定下的事（还没开始过的）
  EXIT: 24, // c→s {exit, seq} 走出口（门、楼梯、街口）。seq 是走之前最后一条 MOVE，比它旧的 MOVE 不再算
  ECHO: 30, // c→s { turn, optionId } 回话：补答影子替我选过的默契事件；optionId 为 null 是「不提了」
  AGAIN: 31, // c→s { yes } 一世走完以后：再来一世（false 是收回）  s→c { again: { qing, mei } } 谁点了；两人都点了改发 SNAPSHOT
  TANDEM: 32, // c→s { grip: 0 | 1 | null } 攥住一头 / 松手，或 { tap: true, t } 点一下（t 是安装包估的房间时刻，秒）  s→c { role, grip } | { role, tap, round } | { miss, round } | { bump, grip } 马上转给两边（tandem.ts）
  EMOTE: 33, // c→s { kind }，s→c { role, kind, map, x, tick } 街上打招呼（room.ts 的 emoteSend）
  PROMISE: 34, // c→s { id } 伸手拉钩（promise.ts）：id 是伸哪一个，null 是把手收回去。拉上了走 LOG；摆着的钩和各伸了哪个在 WORLD 的 promise 里。旧服务器的 WORLD 没有这一栏，安装包就不发
  KNOCK: 37, // c→s { i: 0|1|2, o } 敲一下（i 第几下，o 离头一下多少毫秒）或 { ready: true } 蹲下来等着定暗号；s→c { role, i, o } 那一下马上转给对门，{ role, done: true, what, gaps, … } 三下敲完了算什么（knock.ts 的 KnockOut）。没有抬协议：快照的 life.knock 有才发，旧安装包不认这个号，听不见而已
  PURSUIT: 51, // c→s { do, way, duo? } 开始一直做 | { stop } | { go } 接着往前过 | { stay } 再待三天 | { spd }；s→c { ask: "duo", by, id, way }（room_free.ts，docs/PURSUITS.md）。没有抬协议：WORLD 里有 free 这一栏的服务器才认
  SEALED: 38, // c→s { k, text } 写上封死 | { k, n, read: true } 拆对方那张 | { hold: 有纸摊在眼前没有 }；s→c { list, pen } 几张纸各到哪一步、谁正对着纸（sealed.ts）。没有抬协议：快照里带 life.sealed 的服务器才认，旧安装包收到不认识的消息号不理
  HABIT: 35, // c→s { id } 挑一个习惯（habit.ts）：WORLD 的 habits[role].offer 摆着的时候才收。挑好了走 LOG（kind "habit"）。没有抬协议：旧服务器的 WORLD 没有这一栏，安装包就不发
  PHOTO: 36, // c→s { ask: 姿势 } 叫 TA 一起拍、换姿势 | { yes } 点头 / 摇头、不拍了 | { film } 按了快门，底片给对门  s→c { by, film } 照着洗一张（photo.ts）。叫没叫、应没应在 WORLD 的 photo 里；旧服务器没有这一栏，安装包就不发
  FOCUS: 40, // c→s { id } 定心思 | { on } 日子自己过 / 自己来 | { mine } 这一段归我 / 接着照过 | { join: true } 岔口上点了过去 | { hold } 正看着一张卡，先别走（focus.ts、room.ts 的 roomFocus）。都在 WORLD 的 focus 里；旧服务器没有这一栏，安装包就不发
  KEEP: 43, // c→s { ch, turn } 这一章留这天，留下不改；s→c { list } 各人看得见的那一份（keep.ts 的 KeepView，TA 留的哪天走完了才有），谁留了就重发一回。没有抬协议：快照的 life.keep 有才发，旧安装包不认这个号，看不见而已
  ASIDE: 42, // 插一手（aside.ts）。c→s { look } 正看着 TA 那张卡 / 收起来了 | { say: 选项 id } 指一项 | { grab: 选项 id } 替 TA 说了。s→c { event, by, kind: look|say|grab, id, on }，两边都收。没有抬协议：事件里带着 aside 的服务器才认，不认识 42 的安装包当没看见
  NATURE: 45, // c→s { at, word } 说对门是个什么样的人；s→c { list } 各人看得见的那一份（nature.ts 的 NatureView，都说了才翻开）。没有抬协议：快照的 life.said 是可选字段，旧安装包不认这个号，看不见而已
  NICK: 47, // 互相起外号（nick.ts，docs/PRANK.md）。c→s { n: 外号 | null } 起一个 / 先不起、还这么叫 | { yes } 行吧 / 不许叫；s→c { view } 各人看得见的那一份，变了就重发。没有抬协议：收到过 47 的安装包才发，旧安装包不认这个号，看不见而已
  BACK: 48, // 背后贴条（back.ts，docs/PRANK.md）。c→s { ink: [笔画] } 贴上去 | { feel: true } 摸摸后背；s→c { view } 只说自己贴的那张 | { no: 为什么 } 没贴上 | { none, again } 什么也没摸着 | { say, who } 街坊说了半句。背着纸的那一位什么都收不到。没有抬协议：同上
  WALK: 44, // 两个人一起走（room_walk.ts）。c→s { ready } 我这台会牵手 | { hold } 按住 TA | { take } 换我领着 | { off } 松手 | { go: "mate"|点位|"zone:<地方>"|"scene:<图>", seq } 一个人赶路，直接到；s→c { kind: hold|drift|pull|off, by, act, why } 只发给说过 ready 的。没有抬协议：WORLD 里有 walk 的服务器才认
  TELL: 49, // 亲口告诉 TA（tell.ts）。c→s { hi: true } 这台懂 | { how } 我挑这么说 | { take } 我这么接；s→c { tell } 各人看得见的那一份（TellView） | { tell: null, done } 都说完了，长卷上那一条的全文。没有抬协议：快照里带 life.tell 这一栏的服务器才认，两边都说过 hi 才压着不揭晓
  DUO: 39, // 双人戏（duo.ts）。c→s { hi: true } 台子摆好了，回一整份；其余一场一个样（传纸条：{ pick } | { ink, n } | { up } | { guess } | { tell }）。s→c { full } 换幕时的整份 | { over, keep } 演完了 | 对方的每一下。没有抬协议：事件里带着 duo 的服务器才认，说过 hi 的安装包才收
  TALK: 46, // 商量着来（talk.ts、room_talk.ts）。c→s { ready } 我这台会商量 | { point: 选项 id } 指一项 | { give } 听 TA 的 | { fist } 不服，猜拳 | { say } 把我那半句念给 TA | { hold: rock|cut|wrap|null, sly? } 攥个什么 | { cry } 喊「赖皮」；s→c 各人看得见的那一份（talkView），变了就发。没有抬协议：WORLD 里有 talk 的服务器才认，说过 ready 的才收，两边都 ready 才开
  SIDE: 50, // 拼一片天，样机（room_side.ts，docs/SIDE.md）。c→s { hi } 点开了 | { bye } 走了 | 别的一律原样转给对门（指尖、流星、连线，都带发的那一刻 t）；s→c 对门的原话，或服务器自己的 { srv: wait|none|busy|call|off }。没有抬协议：安装包点开了才发，旧服务器回 bad message，旧安装包不认这个号
  GATE: 41, // c→s { on } 投胎「推门」（ui/birth_page.gd）：我按着门 / 松手了；s→c { role, on } 只转给另一个人。不进存档，推多久都不改家境。没有抬协议：旧服务器的 home 没有 gate，安装包就不发
};
/** c→s 的消息号：只有这些会被处理，其余的回一个 ERROR */
var CLIENT_OPS = [OP.ROLL, OP.MOVE, OP.ACT, OP.CHOOSE, OP.PING, OP.PASS, OP.CANCEL, OP.EXIT, OP.ECHO, OP.AGAIN, OP.TANDEM, OP.EMOTE, OP.PROMISE, OP.HABIT, OP.PHOTO, OP.KNOCK, OP.SEALED, OP.FOCUS, OP.DUO, OP.GATE, OP.ASIDE, OP.KEEP, OP.WALK, OP.NATURE, OP.TALK, OP.NICK, OP.BACK, OP.TELL, OP.SIDE, OP.PURSUIT];

interface LifelineRecord {
  id: string;
  code: string;
  members: { qing: string; mei: string | null };
  names: { qing: string; mei: string };
  matchId: string | null;
  /** matchId 写进存档的时间（ms）。刚拉起的房间要等 matchInit 返回后才能被 matchGet 查到，这段时间也算「活着」 */
  matchClaimedAt?: number;
  life: LifeState | null;
  /** 一个人过（pal.ts）：这个座位由电脑陪着过，members 里记的是 palUserId。没有的是两个人的人生线 */
  solo?: Role;
  /** 调试自动驾驶（只有服务器开了 TONGSUI_DEBUG 才认）：真人那个座位也由电脑走路做事，事件留给界面 */
  pilot?: boolean;
  /** 房间因为规则代码出错而回滚过几次、最近一次的原因（排查用，见 faultClose） */
  faults?: number;
  lastFault?: string;
  /** 各自上回离开的时候（matchLeave 记，回来就清）：走到第几世第几天、长卷写到第几条、几点（ms）。回来时据此说「你不在的时候」 */
  left?: { [R in Role]?: LeftMark };
}

interface LeftMark { life: number; turn: number; log: number; at: number }

interface LifelineMatch {
  lifelineId: string;
  /** 这个房间自己的 id（存档里的 matchId 可能被别的房间改掉，拿这个来对） */
  matchId: string | null;
  record: LifelineRecord;
  /** 存档当前的版本号。房间是存档唯一的写入者，每次带着它做条件写入 */
  version: string;
  /** 存档已经被另一个房间接管：这个房间不再写存档，下一跳关闭 */
  superseded: boolean;
  presences: { [R in Role]?: nkruntime.Presence };
  /** 上一次收到各自 MOVE 的 tick，用来限速 */
  lastMoveTick: { [R in Role]?: number };
  /** 已处理的各自最后一条 MOVE 序号，随 WORLD 回给客户端做位置校正 */
  moveSeq: { [R in Role]?: number };
  /** 眼前这件事正在等谁（wait.ts）：key 换了就从头数；since 是开始数的 tick */
  hold: { key: string; since: number } | null;
  /** 眼前这件事摆出来以后，谁在过场（切出去商量的人多等一会儿） */
  seen: { key: string; roles: { [R in Role]?: boolean } } | null;
  lastSaveTick: number;
  emptyTicks: number;
  /** 当前 tick，快照和 WORLD 都带上，客户端按它插值 */
  tick: number;
  /** 各自掉线时的 tick（重连宽限期用） */
  leftAt: { [R in Role]?: number };
  /** 各自这次连接的安装包协议版本（join 时报的；没报的是 3 以前的旧包）。连接状态，不进存档 */
  protocols: { [R in Role]?: number };
  /** 电脑陪着的座位（一个人过、调试自动驾驶）：这一跳要想的事。连接状态，不进存档；房间重拉 TA 从头想 */
  pals?: { [R in Role]?: PalState };
  /** 谁正对着一张纸（写字、拆信），从哪一跳起。日子停着等他，最多 SEALED_HOLD 秒。连接状态，不进存档 */
  pen?: { [R in Role]?: number };
  /** 上一回发出去的 SEALED，变了才再发 */
  sealedSent?: string;
  /** 调试快进（TONGSUI_DEBUG + TONGSUI_SPEED）：日子过得快几倍。1 = 正常 */
  speed?: number;
}

// ---------- 注册 ----------

var InitModule: nkruntime.InitModule = function (ctx, logger, nk, initializer) {
  initializer.registerRpc("lifeline_create", rpcLifelineCreate);
  initializer.registerRpc("lifeline_join", rpcLifelineJoin);
  initializer.registerRpc("lifeline_open", rpcLifelineOpen);
  initializer.registerRpc("lifeline_list", rpcLifelineList);
  initializer.registerRpc("lifeline_past", rpcLifelinePast);
  initializer.registerRpc("content_get", rpcContentGet);
  initializer.registerRpc("server_info", rpcServerInfo);
  initializer.registerMatch<LifelineMatch>(MATCH_NAME, {
    matchInit: matchInit,
    matchJoinAttempt: matchJoinAttempt,
    matchJoin: matchJoin,
    matchLeave: matchLeave,
    matchLoop: matchLoop,
    matchTerminate: matchTerminate,
    matchSignal: matchSignal,
  });
  logger.info("同岁 server module loaded: %d events, %d families, content %s, protocol %d", CONTENT.events.length, CONTENT.families.length, CONTENT.version, PROTOCOL_VERSION);
};

// 防止 InitModule 被当作未使用代码删掉（Nakama 官方 TS 模板的写法）
// @ts-ignore
!InitModule && InitModule.bind(null);
