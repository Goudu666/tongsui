# 技术方案

## 总览

```
 ┌──────────── Android 手机 A ────────────┐        ┌──────── 香港 / 东京 VPS ────────┐
 │ Godot 4.7（GDScript）                   │  WSS   │ Caddy  ── 自动 HTTPS             │
 │  ├ 地图 / 角色 / 套色 shader            │◀──────▶│  └ Nakama 3.41                  │
 │  ├ 实时 3D 舞台，上面叠 2D 界面         │  443   │     ├ 设备登录 / 会话           │
 │  └ nakama-godot 客户端                  │        │     ├ RPC：配对码、开房、列表   │
 └─────────────────────────────────────────┘        │     ├ 权威房间 lifeline（10Hz） │
 ┌──────────── Android 手机 B ────────────┐        │     │  ├ sim.ts  投胎/事件/生死  │
 │                                         │        │     │  └ world.ts 时钟/行动/同框 │
 │                同上                     │◀──────▶│     └ Storage：人生存档          │
 └─────────────────────────────────────────┘        │  PostgreSQL 16                   │
                                                     └──────────────────────────────────┘
        content/*.yaml ──(tools/build-content.mjs)──▶ client/data/content.json
                                                          └─▶ server/src/content.generated.ts
```

## 为什么这么选

### 客户端：Godot 4.7.2

| 选项 | 结论 |
| --- | --- |
| **Godot 4** | ✅ 选它。免费开源无分成，导出 APK 约 30 MB，2D UI 和 shader 都顺手，GDScript 上手快，学生一个人能扛 |
| Unity | 生态最大，但包体大、授权条款变动过，2D 叙事游戏用不上它的长处 |
| Cocos Creator | 国内小游戏生态好，TypeScript 能和服务端共用代码；如果以后要上微信小游戏，可以考虑迁移 |
| Flutter / RN | 做 App 可以，做游戏的动画、shader、音效都要自己造轮子 |

使用 **Compatibility 渲染器**（OpenGL ES 3），覆盖面最广，低端安卓机也能跑。

### 横屏版面

游戏锁横屏（`window/handheld/orientation=4`，横着拿，哪边朝上都行）。设计稿 1920×1080，`canvas_items` + `expand`：**高恒为 1080，手机越长越宽**（20:9 是 2400×1080），平板是变高。所以：

- 贴左右边的东西用锚点或 `hud.left()` / `hud.right()` 算，不写死 1920。刘海和圆角在左右两侧，让开的宽度用 `Kit.safe_sides()` 取（电脑上是 0）；真机上左右取两边里大的那个，手机翻 180 度（窗口大小不变，不会重排）刘海换了边也不会被挡。
- 河畔里的 HUD（`ui/hud.gd`）是「对门」构图：顶上一条横带（y 40~196），左边是我的（日历牌、四个圆表、零花钱），右边是对门的（两个圆、对门的牌：TA 在哪、在做什么），中间是常驻的关口纸带（`ui/goal_panel.gd`：我的分在左、尺在中间、对门的分在右）。右下角是行动按钮。对门走出画面时屏幕边上有个箭头指着 TA。
- 菜单页：`_show_screen()` 之后用 `_columns(body)` 拿左右两栏，左边写「这是什么」，右边放「要你做什么」。
- 传承（`legacy_ui.gd`）跟着两栏走：投胎页对门的老物件在右栏，我面前的三件在两栏下面通栏并排（`my_offer(body)`），定下来的按钮跟到它下面；结局页「留给河畔里」在右栏（`left_behind`），「再来一世」在左栏（`again`）。
- 弹窗：`_open_modal(宽度)`；选项用 `_options(box, 个数)` + `_option()` 并排成票（三个以内一行，四个 2×2，五六个三列）；左图右文用 `_columns(modal_body)`。内容比屏幕高时卡片内部滚动。
- 版面的规矩有单测看着：`client/tests/unit_layout.gd`（方向设置、HUD 各块在 16:9 到 21:9 和带刘海时不叠、选项列数）。
- 截图：`bash tools/shots/run.sh <目录>`，`RES=2400x1080` 看长屏，`NOTCH=110` 假装两边有刘海。

### 服务器：Nakama + TypeScript

《同岁》的联机是**慢节奏实时**：两人在地图上走动（5 Hz 位置广播 + 客户端插值就够），共享一个时钟，事件时两人各自选择、服务器结算。不需要帧同步，也不需要 UDP。真正需要的是：

- 账号（设备登录即可，不用注册）
- 两人配对（配对码）
- 一个**权威**的房间：时钟、需求、行动、事件、结算都只在服务器上算（防作弊，也防两边状态不一致）
- 存档（一生要玩好几个晚上）
- 离线时的推送通知（还没做；现在的通知只在 App 开着时收得到）

Nakama 全部自带，开源，Docker 一条命令起；服务端逻辑可以用 TypeScript 写，编译成一个 JS 文件放进去。
相比自己用 Node/Go 写 WebSocket 服务器，省掉的是账号、会话、存储、房间生命周期这些不好玩但必须做对的东西。

备选：Colyseus（Node.js，更轻、更自由，但账号和存储要自己做）。

### 规则只写一份（服务器为准）

`server/src/` 里只有八个壳文件碰 Nakama（`nkruntime`）：`main.ts`、`store.ts`、`rpc.ts`、`room_view.ts`、`room_knock.ts`、`room_walk.ts`、`room_keep.ts`、`room.ts`（2026-12-20 从一千一百多行的 `main.ts` 拆出来，只搬家没改逻辑）。
其余文件都是纯函数规则，不依赖 Nakama，Node 里可以直接单测。Nakama 的 JS 运行时不支持 ES Module，
所以所有文件都是全局脚本，由 `tsc` 按 `outFile` 拼成一个 `build/index.js`（类型都在 `types.ts`）。

| 文件 | 管什么 | 设计说明 |
| --- | --- | --- |
| `main.ts` | 壳：Nakama 入口。常量、协议版本、消息号 `OP`、存档和房间的形状（`LifelineRecord` / `LifelineMatch`）、注册（`InitModule`） | 本文 |
| `store.ts` | 壳：存档读写。条件写入、归档上一世、`roomPlain`（把宿主对象换成普通对象） | 本文「存档」 |
| `rpc.ts` | 壳：配对和大厅的 RPC（`lifeline_create / join / open / list / past`、`content_get`、`server_info`） | 本文 |
| `room_view.ts` | 壳：房间往外发的。`snapshot`、`worldView`、`worldDelta`、谁在线、`sendSince` | 本文「房间协议」 |
| `room.ts` | 壳：七个房间回调、收消息（`roomHandle`）、每一跳（`lifelineLoop`）、街上打招呼（`emoteSend`）、存档、出错回滚（`faultClose`） | 本文 |
| `room_knock.ts` | 壳：敲三下在房间里的那一半，一下一下转给对门、电脑那一位怎么应 | [KNOCK.md](KNOCK.md) |
| `room_walk.ts` | 壳：两个人一起走，谁领着谁、一块儿过门、去找 TA 直接到（不进存档） | [DUET.md](DUET.md) 第九节 |
| `room_keep.ts` | 壳：留一天在房间里的那一半，变了就把各人看得见的那一份发给各人、电脑那一位什么时候留 | [KEEP.md](KEEP.md) |
| `room_prank.ts` | 壳：贴条和外号在房间里的那一半，街坊那半句、电脑那一位怎么使坏 | [PRANK.md](PRANK.md) |
| `room_nature.ts` | 壳：性子在房间里的那一半，电脑那一位怎么说你 | [NATURE.md](NATURE.md) |
| `room_free.ts` | 壳：停下来过的日子，谁点了什么、快慢、两个人商量着往前走 | [PURSUITS.md](PURSUITS.md) |
| `room_side.ts` | 壳：拼一片天（样机），把一边的话原样转给另一边，两个人都在就让日子停着 | [SIDE.md](SIDE.md) |
| `sim.ts` | 人生层：投胎、事件结算、一天结束、生老病死、路线和关口 | [GDD.md](GDD.md) |
| `world.ts` | 一天之内的实时世界：一天五段、走动限速、行动、需求、同框、地点触发事件、影子 | [GDD.md](GDD.md) |
| `birth.ts` | 投胎定家境：几等人家、住哪张图、认识了没有、别人家进不进得去、醒来时的饿和零花 | [BIRTH.md](BIRTH.md) |
| `growth.ts` | 成长、衰老、检定、寿命、亲近的数值规则 | [GROWTH.md](GROWTH.md) |
| `story.ts` | 七章主线：挑变体、排日子、章末躲不过 | 本文「主线」 |
| `era.ts` | 年代大事：出生年代、挪关口线、乘工钱 | [ERAS.md](ERAS.md) |
| `means.ts` `home.ts` `outside.ts` | 家境：带上对门、家里的东西、三档人家见到的不同地方 | [MEANS.md](MEANS.md) [HOME.md](HOME.md) [OUTSIDE.md](OUTSIDE.md) |
| `pursuit.ts` `free.ts` `pursuit_{study,read,music,paint,sport}.ts` | 爱好：一轮长多少、几级、做出什么；岁数停着的那几天怎么过 | [PURSUITS.md](PURSUITS.md) |
| `part_pair.ts` | 停下来的日子里两个人互相之间的事（口子见 PURSUITS.md 第 7 节） | [PAIR.md](PAIR.md) |
| `sport.ts` | 体育自己的规矩：比赛、对手、伤、两个人的账 | [SPORT.md](SPORT.md) |
| `skill.ts` `circle.ts` `family.ts` | 成年以后：本事、人际圈子、成家和孩子 | [SKILLS.md](SKILLS.md) [CIRCLE.md](CIRCLE.md) [FAMILY.md](FAMILY.md) |
| `knock.ts` | 敲三下：定暗号、像不像、平时敲、最后一回 | [KNOCK.md](KNOCK.md) |
| `keep.ts` | 留一天：章末摆哪几天、各留一天、是不是同一天、谁看得见什么 | [KEEP.md](KEEP.md) |
| `duet.ts` `pull.ts` `post.ts` | 两个人之间：接话和回话、关口上拉一把、写信 | [DUET.md](DUET.md) |
| `treat.ts` | 家里安排的：头等人家傍晚派车把两个人接去的高兴事，另排一格，不进随机池 | [BIRTH.md](BIRTH.md) 第十节 |
| `lift.ts` | 捎一程：富贵人家叫车、穷人家抄近路、上 TA 刚叫的那一趟 | [BIRTH.md](BIRTH.md) 第十节 |
| `promise.ts` | 拉钩：每个阶段摆哪几个钩、伸手和拉上、到了岁数兑不兑得上。不吃随机数，对别的规则只读 | [PROMISE.md](PROMISE.md) |
| `sealed.ts` | 封着的一行字：小时候两个人各写一行，老了才拆。摆纸、封、挖、拆、带进下一世，封着的时候发出去的都不带字 | [SEALED.md](SEALED.md) |
| `back.ts`、`nick.ts` | 背后贴条、互相起外号：贴在哪儿、怎么揭、谁看得见什么。房间那一半在 `room_prank.ts` | [PRANK.md](PRANK.md) |
| `nature.ts` | 性子：选项的 `tags` 摆过几回、选了几回，互相说说、翻开作证。房间那一半在 `room_nature.ts` | [NATURE.md](NATURE.md) |
| `skim.ts` | 剪接：小时候没有要紧事的日子剪着过，今天剪不剪。怎么剪在 `room.ts` 的 `roomSkims` / `roomSkip` | [FOCUS.md](FOCUS.md) 第 7 节 |
| `focus.ts` | 心思：过一道关定一回这几年图什么，劲头怎么攒，照这样过下一道关能到几分。空下来挑什么做在 `pal.ts` 的 `palFocus`，替人走路在 `room.ts` 的 `roomAuto` | [FOCUS.md](FOCUS.md) |
| `legacy.ts` `atlas.ts` | 传承：老物件、再来一世、住户本、结局图鉴和「差一点」 | [LEGACY.md](LEGACY.md) |
| `save.ts` | 存档的结构升级（`LIFE_VERSION`）和内容修复 | 本文「存档」 |
| `pal.ts` | 「一个人过」时电脑陪着的对门。走的是和真人一样的消息，不进存档；它是规则文件里唯一用 `Math.random` 的 | 本文 |
| `content.generated.ts` | 由 `content/` 生成，勿手改 | 本文「内容格式」 |

- 客户端不做任何结算，只负责画、走、发指令。自己的角色走动由客户端预测，服务器限速后广播；对方的角色按广播插值。
- 唯一在客户端重复的规则是「回合 → 年龄标签」（`client/scripts/ui/life_time.gd`，只用于显示）。
- 两端各抄一份的常量（消息号、协议版本、年龄阶段表、走动限速）由 `server/test/arch.test.mjs` 逐项比对。
- 边界有测试守着（`server/test/boundary.test.mjs`）：只有七个壳文件出现 `nkruntime`；`Math.random` 和 `Date` 只在 `store.ts`、`rpc.ts`、`room.ts`、`pal.ts`；没有 `import` / `export`；`main.ts` 不超过 250 行。

## 房间协议

一条 **lifeline**（人生线）= 两个人的一生。

| RPC | 谁调用 | 作用 |
| --- | --- | --- |
| `lifeline_create {name}` | 青 | 新建人生线，返回 6 位配对码 |
| `lifeline_join {code, name}` | 梅 | 输入配对码加入，同时为两人各投一次胎 |
| `lifeline_open {lifelineId, protocol}` | 任意一方 | 返回正在运行的房间 id，没有就从存档拉起（两人同时打开也只会有一个房间）。回复里带服务器的 `protocol` 和内容指纹 `content` |
| `lifeline_list` | 任意 | 我参与的人生线：两人名字、是否已配对、阶段、第几世、走到哪一天（大厅的「接着过」） |
| `lifeline_past {lifelineId, life}` | 任意一方 | 住户本：这条人生线上走完的某一世。只给挑过的那几样（结局、两个人的小传、回忆、留下的东西、街坊记住的事），不给长卷和随机数（[LEGACY.md](LEGACY.md) 第十一节） |
| `content_get {offset}` | 任意 | 分块取服务器这一版的剧情内容：`{version, total, offset, chunk, done}` |
| `server_info` | 任意 | `{protocol, minClientProtocol, content, lifeVersion, events}`，部署后自检用 |

梅输入配对码后，服务器给青发一条通知（code 101 `partner_joined`），青的客户端收到就自动进房间开始投胎；
通知万一丢了，青的等待页每 5 秒也会问一次 `lifeline_open`。有人进房而对方不在房间里时发 code 102 `partner_online`。

房间（`lifeline` 权威 match，10 tick/秒）的阶段：`roll`（投胎）→ `life`（河畔里）→ `ended`；两个人都点了「再来一世」，同一条人生线回到 `roll`（[LEGACY.md](LEGACY.md)）。

| op | 方向 | 内容 |
| --- | --- | --- |
| 1 SNAPSHOT | s→c | `{lifelineId, names, life, you, online, protocols, tick}` 进房（含断线重连）、开局、每天结束、换世时发。进门那一份可能带 `away`（你不在的时候过了什么，见「两个人过一辈子」）。`protocols` 是两边安装包的协议版本（不在线是 0）。`life.world` 只带时钟、人物和事件（`event.chosen` 只说谁选了，`event.mine` 是我自己选的），不带 TA 的选项、今天的命运和随机数状态 |
| 2 ROLL | c→s | `{reroll: true}`、`{confirm: true}`，或 `{heirloom: id \| null}` 挑一件老物件带上 / 放下 |
| 3 ROLL_STATE | s→c | `{rolls}` 两人当前抽到的家庭、天赋、属性、剩余次数，以及家业传了几代（`house`）、面前摆着的老物件（`offer`）、挑中的那件（`heirloomId`） |
| 4 MOVE | c→s | `{x, y, seq}` 约 10 Hz，seq 递增；服务器丢掉乱序旧包，限速（360 px/s，间隔最多按 1 秒算）和边界 |
| 5 ACT | c→s | `{spot}` 在某个点开始行动（距离、年龄、时间、家、钱都会校验） |
| 6 CHOOSE | c→s | `{optionId}` 事件里的选择，结算前可以改。「猜 TA」2026-11 砍了，旧安装包带的 `guess` 服务器不再认（见 [DUET.md](DUET.md)）。要两个人动手的事（带 `tandem`）上发 `CHOOSE` 不是选，是把这一头交给服务器替我数（旧安装包、电脑对门走的就是这条） |
| 7 WORLD | s→c | 5 Hz：`{tick, minute, slot, ready, playing, wait, rest, actors{x,y,act,spot,sleep,seq,tg,fr}, needs, money, event, bond, hints, stats, eff, goals, tracks}`；`actors[r].seq` 是服务器处理到的最后一条 MOVE，`tg` 是这次行动在搭伴，`fr` 是这件事从第几段开始（比现在早就撤不回）；`slot` 是一天五段里的第几段，`ready` 是两人这一段定了没有，`playing` 是这一段正在过；`goals[r]` 是下一个关口和每条线离得多远，`tracks[r]` 是现在走的路和今天的日程，带 `bed`（今晚回哪张床的点位 id，客户端晚上照它指回家的路，可选字段），`eff[r]` 是现在做事的效率。协议 9 起，报了 9 的安装包只收和上一回不一样的那几栏（带 `dl: 1`，`tick` 回回都带，并到手里那份上）；进房头一回、收的人换了、每 25 回（5 秒）是不带 `dl` 的整份。`hold: {role, sec, away, slot}` 是这会儿在等谁、还有几秒影子替他定（没在等是 `null`），`still` 是日子停着（只剩走了的那个人在看），都是可选字段。旧安装包照旧回回整份（`room_view.ts` 的 `worldDelta`，`lifeline_client.gd` 的 `_world_whole`） |
| 8 EVENT | s→c | `{event, locks, pulls, costs}` 有事件开始了（只告诉谁参与、是否已选，不告诉选了什么）。关口（`kind: milestone`）带 `locks: {role: {optionId: 原因}}`，够不着的路客户端画成灰的；有要掏钱的路还带 `costs: {role: {optionId: 钱}}`（没有就是 `null`，旧服务器不带），走得了的路票上写「要花 …」（[MONEY.md](MONEY.md) 第一节）。快照里 `world.event` 带同样的三项。重场戏还带 `drama: {role: [{t, v?, c?}]}`，弹卡之前先演的几句（[DRAMA.md](DRAMA.md)）；`LOG` 的条目也可能带一份，是选完以后的几句，只在发出去的那份上，不进长卷 |
| 9 ERROR | s→c | `{message}` |
| 10 LOG | s→c | `{entries}` 事件结算、搭伴、一天结束、死亡、终局。关口的结算带 `results: {role: {score, unit, grade, option, track, was?, paid?, left?}}`（`was` 是过关之前走的路，和 `track` 一样就是这一关没换路；`paid` 是这一关掏出去的钱、`left` 是掏完兜里还剩多少，没花钱就没有），一天结束带 `gains`（每人今天长了多少）、`money`（每人兜里净多了多少，没动的不写，只发客户端不进长卷）；谁走的路和上回记下的不一样，一天结束还带 `track: {role: trackId}`（结局页「一生」的一路按它画，关口以外换的路只有这里记得住）。TA 瞒着的事，发给对方的那条是 `kind: "hush"`，不带是哪件、选了什么（[WANTS.md](WANTS.md) 第三节），快照里的长卷一样；走完了快照带 `secrets: [{role, age, text, knew, knewAge?, told?}]` |
| 11 PRESENCE | s→c | `{online, protocols}` |
| 12 PING | c→s | `{t}` 每 2 秒，测延迟 |
| 13 PONG | s→c | `{t, tick}` 只回给发的人 |
| 22 PASS | c→s | `{}` 这一段就这么过（不做正经事） |
| 23 CANCEL | c→s | `{}` 改主意：撤回这一段定下的事（「就这么过」、行动、睡觉；前几段就开始的上学上班撤不了），进门的钱退回来 |
| 24 EXIT | c→s | `{exit, seq}` 从出口换图或换楼层（`exit` 是 `<图>.<出口>`，比如 `street.to_river`）。服务器查距离、这张图解没解锁、眼前有没有没做完的选择；不花时间。`seq` 让服务器把这次瞬移当成最新的位置。`car:<图>`、`lane:<图>`、`lift` 是叫车、抄近路、上 TA 那一趟（`lift.ts`，docs/BIRTH.md 第十节），不查距离，只在 `WORLD` 带着 `lift` 这一栏时才发 |
| 30 ECHO | c→s | `{turn, optionId}` 回话：补答影子替我选过的默契事件（`turn` 是那天的序号，`optionId` 为 null 是「不提了」）。结算作为一条 LOG 发给两个人 |
| 31 AGAIN | 双向 | c→s `{yes}` 一世走完以后点「再来一世」（`false` 是收回），票记在存档里；s→c `{again: {qing, mei}}` 谁点了，只发给协议 3 以上的连接。两人都点了，服务器把这一世归档、换成新的一世，改发 SNAPSHOT（见 docs/LEGACY.md） |
| 32 TANDEM | 双向 | 要两个人动手的默契事（一二三，`tandem.ts`，设计见 docs/DUET.md 第六节）。c→s `{grip: 0｜1｜null}` 攥住一头 / 松手，`{tap: true, t}` 点一下（`t` 是安装包估的房间钟，秒，服务器按它折成多少秒以前）。s→c 马上转给两个人，只发给协议 10 以上的连接：`{role, grip}`、`{bump: role, grip}`（那头被对门先攥了）、`{round}`（两头都有人了，开始数）、`{role, tap: n}`、`{miss: 毫秒, round}`（这一回没齐，-1 是有人没数完）。结算是一条 LOG，带 `tandem` 和可选的 `waited` |
| 33 EMOTE | 双向 | 街景手势（协议 11 及以上）。上行 `{kind}`，下行 `{role,kind,map,x,tick}`。位置由服务器读取，每个座位间隔两秒。详见 `server/src/room.ts` 的 `emoteSend`。 |
| 34 PROMISE | c→s | `{id}` 伸手拉钩（`promise.ts`，设计见 docs/PROMISE.md）：`id` 是伸哪一个，`null` 是把手收回去。两个人伸了同一个就拉上，结果是一条 LOG（`kind: "promise"`，带 `promise {id, title, state, due, by, made}`）。这会儿摆着哪几个钩、各伸了哪个在 `WORLD.promise` 里；旧服务器不发这一栏，安装包就不发这条消息 |
| 37 KNOCK | 双向 | 敲三下（`knock.ts`，设计见 docs/KNOCK.md）。c→s `{i, o}` 第几下、离头一下多少毫秒，`{ready: true}`；s→c `{role, i, o}` 只给对门，`{role, done: true, what, gaps, …}` 两边都给。没有抬协议：`WORLD.knock` 和快照的 `life.knock` 在才发 |
| 43 KEEP | 双向 | 留一天（`keep.ts`，设计见 docs/KEEP.md）。c→s `{ch, turn}` 这一章留这天，留下不改；s→c `{list}` 各人看得见的那一份（`KeepView`），谁留了就重发一回。快照的 `life.keep` 有才发，没有抬协议 |
| 45 NATURE | 双向 | 性子（`nature.ts`，设计见 docs/NATURE.md）。c→s `{at, word}` 说对门是哪一样；s→c `{list: [{at, age, mine, ta, open}]}` 各人看得见的那一份，两个人都说了 `open` 才有。快照的 `life.said` 是可选字段 |
| 47 NICK | 双向 | 互相起外号（`nick.ts`，设计见 docs/PRANK.md）。c→s `{n}` 起一个，`{n: null}` 先不起或还这么叫，`{yes}` 认不认；s→c `{view}` 各人看得见的那一份（`NickView`），变了才发。收到过 `view` 才发，没有抬协议 |
| 48 BACK | 双向 | 背后贴条（`back.ts`，设计见 docs/PRANK.md）。c→s `{ink}` 贴上去，`{feel: true}` 摸摸后背；s→c `{view}` 只说「我贴的那张」（`BackView`），`{no}` 贴不上，`{none, again}` 没摸着，`{say, who}` 街坊那半句。背着纸的那边从来收不到纸的事 |
| 38 SEALED | 双向 | 封着的一行字（`sealed.ts`，设计见 docs/SEALED.md）。c→s `{hold}` 纸摊开 / 收了，`{k, text}` 封上，`{k, n, read: true}` 拆开；s→c `{list, pen}` 几张纸各到哪一步、谁正对着纸，变了才发。没拆的卡不带字。`SNAPSHOT.life.sealed` 是同一份 `list`；没有这一栏的旧服务器，安装包就不发这条 |
| 40 FOCUS | c→s | 心思（`focus.ts`，设计见 docs/FOCUS.md），一回带一个键：`{id}` 定心思；`{on}` 往后日子自己过 / 都自己来；`{mine}` 这一段归我 / 交回去；`{join}` 岔口上过去找 TA；`{hold}` 正看着卡，先别往下走。定下来是一条 LOG（`kind: "focus"`，带 `focus {role, id, name}`）。摆得出哪几样、是不是正照着过在 `WORLD.focus` 里（可选字段）；旧服务器不发这一栏，安装包就不发这条消息。照着过的时候服务器不认这个座位的 MOVE |
| 39 DUO | 双向 | 双人戏（`duo.ts`，设计见 docs/DUET.md 第七节）。c→s `{hi: true}` 台子摆好了；其余一场一个样，传纸条是 `{pick}` 挑词、`{ink, n}` 一截笔画（n = 1 是新起一笔）、`{up: 1}` 抬笔、`{guess}`、`{tell: 1}`；头一回牵手是 `{p}` 手伸到哪儿（0 到 160，100 是正当中）、`{down}` 按着没有、`{squeeze: 1}` 捏一下；骑车过桥是 `{foot: 0｜1}` 踩哪只脚、`{lean}` 身子往哪边歪（-100 到 100）、`{off}` 下来推 / 坐回去、`{push: 1}`、`{brake}`、`{yell}`；认座位是 `{beam: [列, 行]}` 光照哪儿（乘了 100）、`{read}` 念第几张桌子的号、`{face: 1}` 往对方脸上晃、`{go}` 往第几张走；共一把伞是 `{tilt}` 伞往哪边偏（-100 全给马路那边，100 全给铺子那边）、`{step: ±1}` 往旁边让一步（1 往马路边）、`{nudge: 1}` 把伞推回去、`{run}` 不打了 / 反悔；后半夜是 `{on}` 按着（醒着）/ 松了、`{give: 1}` 递一杯水或者盖衣服。s→c 只发给说过 hi 的连接：`{full}` 换幕时的整份（各看各的，猜的人看不到词）、对方的每一下、`{over, keep}` 演完了。协议不抬：`EVENT`、快照、`WORLD.event` 里带着 `duo` 的服务器才认 |
| 41 GATE | 双向 | 投胎推门。上行 `{on}`（按着门 / 松手），下行 `{role,on}` 只转给另一个人；只在投胎那一段收，不进存档，不改家境。`rolls[role].home.gate` 为真安装包才发，没有抬协议 |
| 42 ASIDE | 双向 | 插一手（`aside.ts`，设计见 docs/DUET.md 第八节）。上行 `{look}`（正看着 TA 那张卡 / 收起来）、`{say: 选项}`（指一项）、`{grab: 选项}`（替 TA 说了），下行 `{event, by, kind: look/say/grab, id/on}` 两边都收。`EVENT` 和快照的 `event` 带着 `aside: {by, grab, kind?, id?}` 才发，没有抬协议 |
| 44 WALK | 双向 | 两个人一起走（`room_walk.ts`，[DUET.md](DUET.md) 第九节）。c→s `{ready}` 我这台会牵手 / `{hold}` 按住 TA / `{take}` 换我领着 / `{off}` 松手 / `{go: "mate" 或点位 id 或 "zone:<地方>" 或 "scene:<图>", seq}` 一个人赶路，直接到；s→c `{kind: hold / drift / pull / off, by, act, why}`，只发给说过 `ready` 的。`WORLD.walk` 是 `{lead, n, led}`，没牵着是空的，有这一栏的服务器才认，没有抬协议 |
| 51 PURSUIT | 双向 | 爱好（`room_free.ts`，[PURSUITS.md](PURSUITS.md) 第 5 节）。c→s `{do, way, duo?}`、`{stop}`、`{go}`、`{stay}`、`{spd}`；s→c `{ask: "duo", …}`。状态在 `WORLD` 的 `free` 和 `pursuit` 里，没有抬协议 |
| 50 SIDE | 双向 | 拼一片天，样机（`room_side.ts`，[SIDE.md](SIDE.md)）。c→s `{hi}` 点开了、`{bye}` 走了，别的原样转给对门；s→c 对门的原话，或服务器自己的 `{srv: wait｜none｜busy｜call｜off}`。不进存档，没有抬协议：旧服务器不认，安装包等四秒就换成一台上看的 |

- 事件进行中时钟暂停；有人没选时等他多久、什么时候由影子代选，见下面「两个人过一辈子」。
- 时钟只在两个人都定下这一段以后才走（`worldPlay`，现实 1 秒 = 90 分钟），过完一段停在下一段的开头。一段里的行动按 `Actor.scale = 段长 × daily.slotUse ÷ 行动分钟数` 一次结算；顺手的事（`quick: true`）当场结算，不占这一段。
- 一个人定了，另一个在线的人 90 秒还不定，影子替他定；不在线的人由影子在在线的人定了以后定。
- 掉线 10 秒之内影子不接手（切网络、进电梯）；超过 10 秒影子替他过日子；本人回来时影子手上的事（睡觉、上学除外）停下，把身体还给他。
- 每天结束、有人掉线、每 30 秒各存一次档。两人都下线后世界停住，2 分钟后房间关闭，存档里的 matchId 清空，下次打开从存档重新拉起。

### 两个人过一辈子（`server/src/wait.ts`、`room.ts`）

两个人很少能一直同时在。规矩是：在的人不干等，不在的人不被替掉要紧的事，回来的人知道错过了什么。

一件事摆着、有人还没选：

| 没选的那个人 | 等多久 | 从哪儿数 |
| --- | --- | --- |
| 这件事摆出来以前就不在 | 12 秒 | 别人都选完了 |
| 看着这张卡走开的（来电话、去微信上商量） | 1 分钟；关口 3 分钟 | 他走开、别人都选完了。回来就从头数 |
| 在线，不动 | 90 秒；关口 4 分钟 | 对门选完了在等他。两个人都没选，谁也没在等谁，不数 |
| 一个人过的你 | 不数 | |

- 两个人都不在：日子停着，这件事也不数。两个人一起切出去商量，回来还是那张卡。
- 一个人先走了、在旁边看着 TA 往后的日子：活着的那个人不在，日子就停着（`WORLD.still`），不由影子替他把剩下的年头过完；他三天没来，影子才接着过，这一世总有个头。
- 还有几秒两边都看得见（`WORLD.hold`）：等的那一边写在「等 TA」的卡和按钮底下，被等的那一边剩一分钟、二十秒时各提一句（`client/scripts/duet/wait_ui.gd`）。
- 回来：存档的 `left[role]` 记着他走的时候是第几天、长卷第几条。进门那一份 `SNAPSHOT` 带 `away: {turn, days, log}`，客户端摆一张「你不在的时候」：影子替你定了哪几件、出了什么事。欠着回话的默契事只说有几件，不说影子选了什么，关了这张再一件件问。断一下就回来的不提，一个人过的也不提。
- 一个人在外地、一个在河畔里，命运又给两个人排了一件事：那天早上两个人就在事情出的那一片醒来，挪过去的歇一天（`world.ts` 的 `visit`，和主线过年回来是一个道理）。考试、报到那天不挪。

**一个人过也能这么走**：`godot --headless --max-fps 30 --path client res://tests/two_lives.tscn -- --solo=qing|mei --name=小满 --auto --trace=…`（`--stage3d` 无头也把剧情镜头的那套逻辑跑起来）。`tests/clash_probe.gd` 跟着记两样东西同时占着屏幕（`clash`）和歌换了没有（`song`）。服务器快进（`TONGSUI_SPEED`）时，眼前摆着事就不快进，双人戏的钟和真手一样快。

**怎么走一遍**：`tools/two_lives.sh` 起两个真客户端（真界面，默认无头）连真 Nakama，只按看得见的按钮，从大厅开线过到结局，两边各写一份记录，`tools/two_lives_check.mjs` 逐条对：长卷、每天的快照、同一跳的街上要一处不差，再把谁等了谁多久、掉在屏幕外头的按钮、报错的提示条列出来。

```bash
nakama … --runtime.env TONGSUI_DEBUG=1 --runtime.env TONGSUI_SPEED=8   # 调试快进，不然一辈子要一个多钟头
bash tools/two_lives.sh --think=0.3 --again                            # 顺着走完，再来一世
MEI="--faults=drop@2,sleep:60@4,lobby:30@6,idle:120@7,quit@9" bash tools/two_lives.sh   # 断线、切后台、回大厅、放着不动、退出再开
QING="--faults=drop@fist,quit@tell" MEI="--faults=sleep:20@agree,drop@alibi" bash tools/two_lives.sh --auto   # 专挑正玩着这一样的时候出岔子
```

两个进程在一台机器上，网络和手都是假的：手机真机上的切后台、发热、两只手的反应，它看不出来。

### 版本：服务器和安装包分开更新

服务器 `ship.sh` 一下就换了，手机要重装 APK，两边版本错开是常态。进房间前先对两样东西：

- **协议版本**（`main.ts` 的 `PROTOCOL_VERSION` / `MIN_CLIENT_PROTOCOL`，`protocol.gd` 的 `VERSION` / `MIN_SERVER`）。
  客户端在 `lifeline_open` 里报自己的版本：低于 `MIN_CLIENT_PROTOCOL` 的直接被拒，界面上显示「安装包太旧」；服务器比客户端要求的还旧则提示更新服务器。
  改了消息的含义就把两边的版本一起加一；旧包确实不能用了才提高 `MIN_CLIENT_PROTOCOL`。
  新旧安装包可以进同一个房间：3 版起客户端进房时在 `join_match` 的 metadata 里报 `protocol`，房间记着每个连接的版本（`LifelineMatch.protocols`，不进存档），
  新消息用 `sendSince` 只发给版本够的连接，快照和 `PRESENCE` 把两边的版本告诉客户端，界面上才说得清「等 TA 更新安装包」。
- **内容指纹**（`CONTENT.version`，`npm run content` 时对内容算的 SHA-256 前 12 位）。
  客户端发现服务器的指纹和手里的不一样，就用 `content_get` 把服务器这一版下载下来（2026-12 约 98 万字符，一块 48000 字符，分 21 块），
  缓存到 `user://content_cache.json`，然后才进房间（`content_store.gd`）。**改剧情只需要更新服务器，手机不用重装**；没联网时用安装包里带的那份。
  地图贴图不在内容里，改了地图美术仍然要出新包。

### 存档

- 一条人生线一个存储对象（`lifelines/<id>`），里面的 `life` 就是全部状态（`LifeState`，含随机数状态）。**规则代码不能把状态放在 `LifeState` 以外**（模块级变量、闭包），`arch.test.mjs` 的「存档往返」会查：同一个种子，中途任意时刻存档再读档，结果必须和一口气跑完一模一样。
- **结构升级**：`save.ts` 的 `LIFE_VERSION` 和 `lifeUpgrade`。改 `LifeState` 的结构时版本加一，在 `lifeUpgrade` 里补一段从上一版升上来的代码。存档比服务器新（服务器被回滚）时拒绝打开。
- **内容修复**：`lifeRepair`。存档里记着事件、行动、点位的 id，剧情改了以后这些 id 可能已经不在了；房间拉起时把悬空的引用摘掉（今天的命运作废、卡着的事件取消、做到一半的行动停下、抽卡阶段抽到的人家没了就重抽），并写进服务器日志。新加「指向内容 id」的存档字段时，在这里加一条。
- **走完的一世单独归档**：两个人都点了「再来一世」，房间先把走完的那份 `LifeState` 写到 `lifeline_past/<id>.<第几世>`，再把存档换成新的一世。
  存档里跨世带着的只有 `LifeState.legacy`（有界），长卷不摞在存档里。票（`LifeState.again`）在存档里，归档完没存就断了的，重新拉起后接着换，结果一样。
- **单写者**：房间是存档唯一的写入者，每次带着上次写入的版本号做条件写入。写不进去而存档里的 matchId 已经是别的房间时，这个房间不再写、下一跳退场，不会把对方的进度盖回去。
- **出错回滚**：`matchLoop` 里规则代码抛错时（`faultClose`），内存里的状态可能只改了一半，不存；存档停在上一个存档点（最多丢 30 秒），记下 `faults` 和 `lastFault`，清掉 matchId 后关房。客户端自动重连，从存档重新拉起。日志里搜 `room fault` 能看到人生线 id、回合、时刻、卡着的事件和调用栈。
- 客户端发来的消息先验形状（必须是 JSON 对象、消息号必须是客户端该发的），不合格只回 `ERROR`。

### 一条人生线只有一个房间

`lifeline_open` 本身不写存档，拉起房间时由 `matchInit` 用**带版本号的条件写入**把自己的 matchId 写进存档：
两个人同一瞬间打开时只有一个能写成功，另一个在 `matchInit` 里抛 `DUP_MATCH:<赢家的 id>`，RPC 把赢家的房间返回给他。
刚写进去的 matchId 在 15 秒内一律当作活着（房间要等 `matchInit` 返回后才能被 `matchGet` 查到）。

### 断线重连（客户端 `lifeline_client.gd`）

- 会话存在 `user://session.cfg`，7 天内重开 App 不用重新登录；快过期时用 refresh token 刷新，刷新不了就重新设备登录。设备 id 在安卓上用 `OS.get_unique_id()`（ANDROID_ID，卸载重装不变）。
- **换手机找回**：大厅里「换手机找回」第一次打开时生成一个 10 位找回码，作为 Nakama custom id（`tongsui-recover-<码>`）绑到当前账号；新手机输入它，用 `authenticate_custom(create=false)` 登回同一个 user_id，人生线都在。之后这台手机一直用找回码这个身份登录。
- 三种情况触发重连：socket `closed`；在房间里 8 秒没收到任何消息（WORLD 是 5 Hz，这是看门狗）；App 从后台回来发现 3 秒以上没消息。
- 进房的请求发出去 8 秒没回音，当这条连接死了，换一条（刚连上又没信号时，回话永远不来；以前会一直停在「正在重连」）。建连接最多等 8 秒。
- 切回前台：睡了 3 秒以上就换连接（手机睡着时单调钟不走，拿墙上的钟算）；正在退避的不接着数，马上试。
- 点了选项、消息断在路上：重连以后快照说我还没选，客户端替他再送一遍同一个（`main.gd` 的 `_resume_event`，单测 `unit_lost_choice`）。服务器只认头一个，重复送没有害处。
- 会话、找回码、设备号都先写旁边再换上去（`safe_file.gd`）：手机随时会把后台的程序杀掉，写到一半不会剩半截。
- 退避 1/2/4/8/10 秒（上下差两成）重试，连上后重新 `lifeline_open`（房间可能已经关了重开）再进房；服务器重发快照，客户端把人放回服务器的位置，如果正卡在事件里就把选择框弹回来。
- 同一个人的新连接进房会顶掉旧连接：旧连接后来的 `leave` 不会把人踢下线，旧连接发来的消息也不算数。
- 重新进房以后、快照到手以前，客户端不上报位置（`_await_snapshot`）。断线的那一会儿人还在本地往前走，那一段服务器没见过；这时报上去会被当成一大步截短，回来的校正差得太远，人往前蹿一截然后站住不走。

### 多张图（侧视横版）

- 一张图是一条横着的剖面或街景，人只左右走。世界坐标里每张图占一条：第 i 张（`SCENE_ORDER`）从 y = i × `stride`（2000）开始，楼层 `floors` 是这条里的几道地面。所以存档、MOVE、插值都不用知道「哪张图」，y 就说明了。
- 出口（EXIT）把人瞬移到另一张图或另一层的落脚点；落脚点 200 像素内必须有回头的出口（构建时检查）。
- 解锁按年纪和标记（`unlock: {minAge, maxAge, flags, notFlags, any}`），自己上学上班的那张图总能去。影子找事、跟着对门、被镜像事件「叫过来」也守这个锁（`worldCanAct` 的 anywhere 分支）。每天早上命运抽事件时也看锁：事情出在哪张图（事件的 `where` → 区域的 `scene`），那张图这个人去不了就不抽它（默契事件两个人都得去得了），免得一天的事白白落空。
- 同一张图同一层的两个出口至少隔 220（出口半径 110 的两倍，构建时检查），站在哪儿都只够得着一个。
- **两片：河畔里和外地**（`Scene.far`：away、rental）。人每天在哪片醒来看他在过的日子（`worldHomeBed`）：上学上班的点位在外地（外地念书、出国、当兵、外地上班），就在出租屋醒来；三十岁以后买了房的在新家；其余在家里。外地只有走了那条路的人去得了（unlock 带 `maxAge`，念完书就关），回来的路一直开着：楼下和外地车站之间坐车。
- **坐车**：出口可以写 `ride`（分钟，1~240）。过桥一个钟头，去外地一整段（240，一段的可用时间）。这一段花在路上的从做事的时间里扣（`worldSlotLeft`），扣光了这一段只能做快的、上学上班和睡觉（「路上把这一段花掉了」）。WORLD 的 actors 带 `rd`（这一段在路上花掉的分钟），客户端照着把行动按钮灰掉。两片之间不能「隔空」被叫过去（`worldCanAct` 的 anywhere：「隔着老远」）。
- **主线在另一片**：早上算命运时，这个人今天排上的主线在另一片的图上，就把他放到那片的床上醒来（回家过年、回去看看），这一天他不上班（`world.off`，只给他一个人放，关口那天除外）。成年人主线那一段正好压在上班的段里，也只给这个人放一天。影子还有排在后面段的主线时不早睡（精力够 8 就撑着）。平常分在两片的人回来一趟（`world.back`）：一起做的事照样加亲近，但挡不住这一年的生分（`growth.ts`）。不然主线差不多占了成年以后一半的日子，回来一趟就把一年的「淡」挡掉，搭伴的人七十岁并一家从四成多涨到七成。
  全影子的人生里各章硬塞的比例（被叫醒、撤下手上的事、被挪过去）：0 / 0 / 0 / 0 / 0 / 25 / 61（%）；章末躲不过的 0 / 0 / 0 / 0 / 0 / 25 / 100，人本来就在那张图上闲着的照常发生，不算硬塞（`PendingEvent.forced`）。五章以后一个日子是好几年，都是设计如此。
- **写信**（`server/src/post.ts`，文字在 `content/letters.yaml`）：两个人在不同的片醒来时，外地邮局的信筒、楼下小卖部门口的邮筒能「写信」。一天一封，两句近况按写信的人在过的日子挑（念书、出国、当兵、上班、在家），一句结尾，按顺序轮着用，不吃随机数。第二天早上到（出国多一天），挂在「这一天过去了」那条日志的 `post` 上：收信的人心情 +6、两个人亲近 +1.5（天天写也只抵掉分在两片的生分的一半多，抵不平）；同一天两个人都写了，信在路上错过去（`crossed`），默契 +2。状态是 `LifeState.post / postSent`，可选、用到才建，不升存档版本；旧安装包不认识 `post` 就不画。
- **孩子**（`server/src/family.ts`，设计见 `docs/FAMILY.md`，数在 `rules.yaml → family`）：事件结算以后、一天过完时 `kidSync`：有 `has_kid` 没孩子的人生一个（两口子共用一个、对门也拿 `has_kid`；只在这时多吃随机数）。带 `kid` 的行动长孩子不长自己，一回回（`worldActOnce`，`Did.k`、`Run.kr`）和整段（`worldFinish`）都接；搭伴倍率按 1.5 长在各自的孩子身上。孩子的关口（milestone 带 `kidAge`、不带 `age`）落在爹妈第一个没有自己关口的日子（`kidGateToday`），主线照排。算分时 `lifeKidBind` 把孩子属性挂在爹妈身上（不可枚举、不进存档），`lifeScore` 读 `kid_*`。纸带 `GoalView` 摆近的那道，另一道挂 `also`，孩子的那道 `kid: true`。WORLD 的 `actors[r].kid`（可选，没孩子不发），协议版本不动。存档 v9 补 `kids: []`。
- **心愿**（`server/src/wish.ts` 和 `client/scripts/ui/wish_card.gd`，设计见 `docs/WISH.md`）：六十岁起每人几桩心愿，记在 `Person.wishes`（可选字段，存档不升版本）。`wishStep` 在做完一件事时记数（`worldActOnce` / `worldFinish` / `worldJoinLate`，所以 `worldFinish` 返回的是一组长卷）。纸带给人看的那一层走 `wishTape`（关口 + 挂着的心愿，或者关口过完以后的心愿），`lifeGoal` 照旧只认关口，影子和机器人不受影响。抽哪几桩不吃随机数。
- **地方记得他们**（`world.ts` 的 `worldTrace`，客户端 `world3d/traces3d.gd`）：搭伴做成一件事，`LifeState.traces[行动 id]` 记一笔年纪，一年一笔、最多十六笔；那条日志带 `act`，客户端当场就画。两个字段都可选、用到才建，不升存档版本；行动删了，`lifeRepair` 把那一处抹掉。不吃随机数。每处画什么见 `docs/STAGE3D.md`。
- **拉钩**（`server/src/promise.ts`，客户端 `client/scripts/ui/promise_ui.gd` 和 `promise_card.gd`，设计见 `docs/PROMISE.md`）：童年、少年、青年、中年各有一段日子摆着两三个钩，两个人伸同一个才拉上，记在 `LifeState.promises`（存档版本 11）。`promiseSync` 在 `lifeEndDay` 里算完谁走了以后调：该兑的兑、到岁数的了结。开着的钩给几件默契事的权重乘数（`promiseBoost`，`world.ts` 抽默契事时用）。不吃随机数；影子和机器人不拉钩，原来每个种子的人生一步不差。
- **一个人过时对门的那个人**（`server/src/pal.ts`，话和数在 `content/pal.yaml`，设计见 `docs/PAL.md`）：电脑坐在对门的座位上，在 `matchLoop` 里每跳想一回，发的是和真人一样的消息（MOVE / ACT / CHOOSE / PASS / CANCEL …）。会约你、定了也还看着你、有自己的心愿；说的话记在 `PalState.say`（不进存档），随 WORLD 的 `actors[role].say` 发出去（可选字段）。网页版（`web/local.js`）开的也是这种线，没有另一份电脑。
- **钱的写法**（`server/src/money.ts` 和 `client/scripts/ui/money.gd` 一对，设计见 `docs/MONEY.md`）：规则里的钱一个刻度不动，十八岁起给人看的数乘 300 按年写（200 → 「6 万」）。服务器照旧发原数、单位照旧 `"块"`，只有成句的那几句（锁着的路为什么走不了、学费不够、对门垫了多少）走 `moneyText`；客户端写钱一律走 `Money`。协议和存档都不动。
- 客户端：`scene_art.gd` 只画眼前这一张（`client/art/scenes/<图>_<k>.png`，`tools/art/scenes.py` 印的），夜版 `print_light.gd` 换图时按 `anchors.json` 重烘灯。镜头竖着装下这一张，横着跟人走。
  - 12-22 起添的十九张图（大杂院、筒子楼、单位大院、小洋楼、庙会、电影院、游乐场、图书馆、火车站、动物园、百货大楼、老街、河口饭店、公交车、游戏厅、长城、放灯的河湾、雪乡、花堤）只写 3D 的搭法，2D 底图从 3D 烘出来：`python3 tools/art/bake2d.py <图>`（镜头和旧底图同一个斜正交，坐标不用改）。改了 `world3d/<图>3d.gd` 的样子要重烘那一张。
- 分层：底图的天是透明的，后面是天空着色器、远景、中景（`client/art/layers/`，按人生阶段换年代，视差 0.1 / 0.32），前面是会晃的树（按季节换）和前景条（视差 1.4）、天气粒子（`weather.gd`）、夜版。夜版用 `<图>_mask.png` 少压天空，远景中景自己管夜色和亮灯。都只是画面，不进结算。
- 光与空气（`world/atmos.gd` + `shaders/grade.gdshader`，z 68，夜版上面、互动点下面）：画印好以后最后罩一层，管「那天的光」——暗部偏冷亮部偏暖的分色调、清早傍晚对面楼投到街这边的斜影（上沿是一排楼的剪影，楼顶还被斜阳照着）、太阳那边的光柱和光里的尘、清早雨天贴地的雾、以「我」为中心的压角、下雨时马路上的倒影（只在 `atmos.ROAD` 里的图）。灯晕是夜版旁边的 `lamp_glow.gdshader`（同一张烘好的灯光图往上加，雨雪天晕大，`print_light.wet`）。前景条在这层上面（z 69），放大 1.8 倍、虚化压暗（`fore_dof.gdshader`），远景中景按 mip 偏移柔焦。屏幕只读一次、不要 mipmap（手机上每帧生成 mipmap 太贵；llvmpipe 上整层多 17% 帧时间，和夜版一张全屏差不多）。`atmos.enabled = false` 整层收起来。只是画面，不进结算。
- 季节和天气：`LifeTime.season_of(回合)` 给出季节，`world_view.set_season(季节, 回合)`；同一季里下不下雨雪按回合撒数（夏天约三成下雨，冬天约六成半下雪），两边客户端看到的一样。楼里、出租屋、医院不下。
- 录屏：`bash tools/shots/tour.sh <目录>`（二十张定点截图），`bash tools/shots/side_reel.sh <输出.mp4>`（三十秒走过几张图、几个年纪和四季）。

### 主线（七章，`server/src/story.ts`）

- 内容在 `content/story.yaml`（构建后是 `CONTENT.story`，不进随机池）。七章按岁数接着，每章三件，每件可以有几个变体（出身、走没走、对门还在不在）。挑法：两个人在同一件上、又找得到够得着的 mirror，就一起过；不然每个人各找自己的 solo。
- **进度不另存**：长卷里出现过某一件的哪个变体，这一件就算过了。存档结构不变，老存档接进来只欠当前这一章的，前几章不补。
- **一章三件按章里的日子摊开**：这一章空着的日子（关口那天不算，章长最多按 15 年算，第七章 60~74）有 D 个，第 k 件从第 ⌊(k−1)(D−1)/3⌋ 个起排得上（`storyOpenTurn`）。**紧的章**（`storyTight`：不算关口那天，空日子比件数少，眼下只有第七章：60、65、70 里只有 65 不是关口日）关口那天也排、一天一件：退休那天早上去公园、65 岁挖盒子、70 岁过完关口傍晚坐长椅。排上的那天占掉命运的那一格（mirror 或这个人的 solo），WORLD 的 `story` 把章名和「下一件事」（`next`）发给客户端，HUD 的小签上写着。走到那张图（`scene`）、那一段（`slot`）就发生；影子会往那张图上走，上学上班不逃。
- **关口那天不排主线**：到了有关口的年纪的第一天，早上是考试、报到，主线往后顺。
- **过完一件，同一天后面的段还能接着排下一件**（`storyAfter`），前提是下一件这天已经排得上。（第七章原来只有 65 岁一个空日子，三件一天里按段接着来、一件接一件硬塞，最后的长椅和「七十」那道关隔开了；现在按紧的章一天一件。）
- **章末躲不过**：这一章剩下的空日子不比剩下的件数多时（`fate.force`），到了它自己那一段，人放到那张图上直接开始，手上的事撤下来（同关口，上学上班的那一段让出来）。人都早早睡下了，钟拨到那一段再叫起来；那一段已经过去了才马上发生。所以写好的晚饭、天黑和时候总对得上。纸带从这一天早上就写明「今天傍晚，河边的长椅 · 到点一定会去」，签头是两色叠印的深紫（两个人的事，梅红是梅自己的颜色）。到了那一段，人本来就在那张图上、闲着，就照常发生，不挪人、不算硬塞；被叫醒、撤下手上的事、被挪过去的才记 `PendingEvent.forced`（mainline.test 和通关机器人按它数）。
  全影子的人生里，第二到四章几乎都是走到那儿碰上的；第一章楼顶那一件原来写在晚上，三到五岁的孩子回回已经睡了、是被叫起来的，挪到了傍晚（天快黑的时候收床单）；中年以后一个日子是三五年（第五、六章各四个空日子，第七章连关口日三个），事多半是找上门来的。往中老年加主线，先加日子，别加件数。
- 主线今天在哪张图，那张图今天给这个人开着（`worldSceneLock`）：十二岁第一次自己过桥看灯就是主线带过去的。
- `replaces` 写的旧随机事件不再进随机池（旧 id 不删，存档、传承、长卷还引用着）。
- 选项可以有 `requires`（只看选的人自己的标记）和 `cost`（花积蓄），服务器和关口一样拦（`lifeOptionLock`），开始事件时 `locks` 一起发；客户端不摆家里给不了的那条，钱不够的灰着。
- 协议 6：旧安装包不认识主线事件（弹出来是空的），所以 `MIN_CLIENT_PROTOCOL` 也是 6。
- 协议 10：`TANDEM`（32）。事件（`EVENT`、快照、`WORLD.event`）多一个可选的 `tandem`（攥到哪一步、谁数了几下），`WORLD` 多一栏可选的 `early {role, sec, at}`（谁先到了今天那件默契事的地方、等了几秒）。旧安装包不收 `TANDEM`，它的座位由服务器替它数，`MIN_CLIENT_PROTOCOL` 不动。
- 协议 11 新增手势 `EMOTE`（33）。低版本不接收这条消息。手势和电脑的延时回礼只在当前房间内存在，换日或断开当前连接会取消回礼。存档版本仍为 10。
- 拉钩（2026-12）没有抬协议：`PROMISE`（34）只在 `WORLD` 带着 `promise` 这一栏时才发，`WORLD.promise {offer, open}` 和 LOG 的 `promise` 都是可选字段。存档版本 10 → 11（`LifeState.promises`）。

### 同框的位置同步

- **自己**：客户端预测（点哪走哪，330 px/s），每 0.1 秒带 seq 上报。WORLD 回来的 `seq` 对应的那条上报位置如果和服务器位置一致，就什么都不做（不会被 200 ms 前的旧位置往回拽）；被限速或边界截过才把差值平滑地补上，差太多（换天回家、被事件叫过去）直接到位。补的时候挪的是人和半路的拐点，终点不挪：手机卡一下被服务器截短了一步，人还是走到点的那个地方（`actor.gd` 的 `nudge`，单测 `unit_reconcile.gd`）。
- **对方**：插值缓冲（`snapshot_buffer.gd`）。按 WORLD 里的 `tick` 估计服务器时钟（`server_clock.gd`），画面落后服务器 0.25 秒播放，两帧之间线性插值，所以是匀速走而不是一顿一顿地追；包来晚了按速度外推最多 0.25 秒；两帧之间跳太远就不插值。

## 客户端结构

`client/scripts/` 按职责分目录。规则都在服务器，客户端只管画、走、发指令。

| 目录 | 管什么 | 入口 |
| --- | --- | --- |
| `main.gd` | 主场景：搭界面的层和部件、页面之间怎么走、HUD 刷新、弹窗的开合和日志的分派、联机回调。整页的界面一块块搬进 `ui/` 下的帮手（见下） | `scenes/main.tscn` |
| `action_dock.gd` | 河畔里底下那排按钮说什么、按下去发什么（行动按钮、点位菜单、「就这么过」「做到点」）。它要读 `world/` 的点位和时段，所以和 `main.gd` 一样在顶层，不在 `ui/` | `main.gd` 的 `dock` |
| `net/` | 联机：设备登录、配对 RPC、进房间、收发消息、掉线重连、内容下载、对方位置的插值。不引用界面和世界的任何脚本 | `lifeline_client.gd` |
| `world/` | 河畔里的 2D 横版图：镜头、底图和分层、夜色、光与空气、天气、街坊、头顶的字和气泡 | `world_view.gd` |
| `world3d/` | 实时 3D 舞台：把一张横版图换成真 3D 场景和 3D 小人，其余照旧是 2D | `stage3d.gd` |
| `town3d/` | 能四面走的街：第一段是大杂院和门前街（[TOWN3D.md](TOWN3D.md)）。只引用 `world3d/` | `town3d.gd`、`town_air3d.gd` |
| `metro3d/` | 能四面逛的地铁站：街口、站厅、站台、车，八个站共用（[METRO3D.md](METRO3D.md)）。引用 `town3d/`、`world3d/` | `metro3d.gd`、`metro_mouth.gd` |
| `ui/` | 界面部件：HUD、关口纸带、长卷、一生、住户本、菜单、引导、爽感层、配色和小部件 | `kit.gd`、`hud.gd` |
| `audio/` | 声音导演、配乐、环境音、混音表；`main_observer.gd` 把「发生了什么」翻译成声音 | `audio_director.gd` |
| `duet/` | 接话和拉一把的界面文字、一二三、双人戏（一场一个 `duo_*.gd`，背后的实景 `duo_set.gd`） | `duet_ui.gd`、`tandem_ui.gd`、`duo_ui.gd` |
| `pursuit/` | 爱好：挑一样就一直做，停下来的日子里顶上那条、右下角的按钮、升级和做成东西的卡（[PURSUITS.md](PURSUITS.md)）。`free_text.gd` 只理字理数，`free_bits.gd` 只画；画成的画从舞台上取景，三遍画出来（`paint_art.gd`，[READ_PAINT.md](READ_PAINT.md)） | `free_ui.gd` |
| `walk/` | 能自由走的试走：画好的街（`town3d/`）上走，另一个安装包，和正式的游戏互不相干（[WALK.md](WALK.md)）。镜头、走路、碰撞、寻路、翻墙、牵手、同一个 Wi‑Fi 里两台手机直连 | `scenes/walk.tscn`、`walk.gd` |

目录之间谁能引用谁是一张表（`server/test/boundary.test.mjs` 的 `ALLOWED`）：`net/` 什么都不引用，`audio/` 只引用 `ui/`，`duet/` 引用 `ui/` 和 `world3d/`（双人戏背后的实景），`pursuit/` 引用 `ui/` 和 `world3d/`（画画取景），`walk/` 引用 `ui/`、`world3d/`、`town3d/` 和 `audio/`（街上的声音），`metro3d/` 引用 `town3d/` 和 `world3d/`，没有脚本回头引用 `main.gd`。要加一条新的引用，先改那张表。

`main.gd` 原来有三千三百多行，正在一页一页往外搬（工程整理第 8 步）。搬法是仓库里早有的「帮手」：`ui/` 下一个 `extends RefCounted` 的脚本，`main.gd` 在 `_ready` 里 `XxxUI.new(self)` 拿着它，帮手用 `var m: Node` 回头碰 `main` 的部件和状态（`m._label(...)`、`m.net`）。已经是帮手的：`legacy_ui.gd`、`duet/duet_ui.gd`、`duet/tandem_ui.gd`、`ledger_ui.gd`，和 2026-12-20 搬出去的 `lobby_pages.gd`（联机大厅、一个人过、配对码、找回、服务器设置）、`roll_page.gd`（投胎页）、`ending_pages.gd`（长卷页、「一生」那一页、存图）、`event_cards.gd`（事件的选择框、关口的选路卡、「等 TA」、结果卡；弹窗的开合 `_open_modal` / `_close_modal` 和「哪条日志弹哪张卡」的 `_on_log_entries` 留在 `main.gd`）、`info_cards.gd`（自己点开看的三张：「下一道关」「成长账」「本事」）。不带状态的算字函数（行动按钮上写花多久、累多少、长什么）单独放在 `action_text.gd`，全是 `static`，单测和别的界面直接调，不经过 `main`。河畔里底下那排按钮的逻辑在顶层的 `action_dock.gd`（同样是帮手的写法；按钮本身还是 `main.gd` 搭的，`main.action_btn` 等不变）。

`m` 是 `Node`，编译器不查 `m.xxx` 在不在，所以有一道单测守着：`client/tests/unit_main_refs.gd` 把每个帮手里的 `m.xxx` / `main.xxx` 对一遍 `main.gd` 的函数、变量、常量（`m.get("xxx")` 这种拿名字去问的也查；`m.dock.time_left()` 这样两截的，第二截对着那个帮手的脚本查）。在 `main.gd` 里改名、搬走函数，漏改的帮手在这儿报，不用等真机点到那一页。

新的界面写成 `ui/` 下独立的脚本，由 `main.gd` 调用，不要再往 `main.gd` 里加页面。

### 实时 3D 舞台（`client/scripts/world3d/`）

2026-11 起，画面从 2D 底图换成实时 3D 的微缩模型，一张图一张图地换。2D 的那套（`world/scene_art.gd`）留着，没有 3D 的图和太卡的手机用它。

- **怎么和 2D 对上**：2D 世界坐标 1 像素 = 1 厘米。3D 里 X = x / 100，人走的那条线是 Z = 0。相机是移轴镜头：抬高 2.6 米、平着朝 -Z 看，再把取景框往下平移，
  于是 Z = 0 这个面和 2D 镜头（`Camera2D`）看到的矩形逐像素重合。互动点、名字牌、气泡、HUD、雨雪照旧是 2D，画在 3D 上面。
- **画面**：`SubViewport` 里实时渲染（阴影、天光、雾、夜里的路灯和亮窗），缩一张四分之一的糊图，最后 `shaders/3d/post3d.gdshader` 合成移轴虚化、灯晕、调色、暗角、颗粒。
  兼容渲染器没有景深，所以虚化是自己做的。
- **哪些图有 3D**：`stage3d.gd` 的 `BUILDERS`，地图表里每张图一条（`unit_world3d.gd` 会数）。每张一个 `<图>3d.gd`，都从 `set3d.gd` 派生，12-22 以后的新图从 `place3d.gd` 派生（多一套按色块搭东西的写法，见文件头），用到时才加载。
  全部地图仍可切回 2D。标题页是 `title3d.gd`（楼顶的傍晚），太卡就换成静帧。
- **场景怎么搭**：`set3d.gd` 是底子。大部分是盒子和圆柱，按材质并成一张网格，一种材质一个 draw call；砖缝、方砖缝、木纹这些在 `surface.gdshader` 里现算。
- **小人**：`figure3d.gd`。关节是一串 `Node3D`，每帧按「在干什么」算角度（程序动画），和 2D 精灵的二十一套动作一一对上。
  青、梅和街坊的模型由 `tools/art/figures/` 捏好存成 `client/art3d/figures/*.glb`，`figure3d.gd` 负责装配、上色和动作。做法见 [`CHARACTERS.md`](CHARACTERS.md)。
- **人物册**由 `ui/portrait_book.gd` 管翻页，`world3d/portrait_stage.gd` 在透明视口里用同一套人和动画，关闭时一并释放。
- **开关和退路**：菜单里选「自动 / 实时 3D / 2D」，存在 `user://video.cfg`。自动模式下，搭好以后跳过头 1.5 秒、量 4 秒，平均一帧超过 45 毫秒就退回 2D 并记下来。
  `Stage3D.enabled = false` 整个关掉，单测和对比截图用。
- **看着它的**：`client/tests/unit_world3d.gd`（小人各岁数和动作、场景搭得起来、3D 相机和 2D 镜头对得上）、`unit_title3d.gd`；
  性能探针和截图在 `tools/shots/`（`perf3d.gd`、`scene3d.gd`、`keyart3d.gd`）。只是画面，不进结算。

## 内容格式

内容都在 `content/` 下，运行 `npm run content` 校验并生成客户端/服务端数据（生成的文件需要提交）。

| 文件 | 内容 |
| --- | --- |
| `events/*.yaml` | 剧情事件 |
| `families.yaml` | 投胎能抽到的人家：家境、零花钱、属性加成、家庭标记 |
| `talents.yaml` | 先天天赋 |
| `map.yaml` | 行动：时长、需求/属性变化、花钱挣钱、搭伴效果、条件、`quick`（顺手的事，不占一段） |
| `maps/<图>.yaml` | 一张侧视横图一个文件：宽、楼层（floors）、解锁条件（unlock）、地点（areas：横着的一段 span）、出口（exits：走到就换图或换楼层，不花时间）、互动点（spots：只写横坐标，一个点可以用 `actions` 挂几个行动，按年纪取第一个合适的）。`far: true` 是外地那一片（和河畔里隔着一趟车）；`trip: true` 是出门才到得了的图（海边、乡下），别的图的出口不许指进来，只有事件的 `goto` 送得来；`seen: <标记>` 是来过这张图的人打上的标记（被送来、走进来、在那儿做过事）。构建时检查出口有回头路（坐车回来、在车站下车的出口除外：落脚点 200 像素内有一个 `ride` 的出口就行）、地点不重叠、互动点在自己的地点里 |
| `events/places/<图>.yaml` | 这张图上的地点支线事件 |
| `events/milestones.yaml` | 人生关口：`kind: milestone` 的事件，按 `age` 到来，选项上的 `min` 是分数线。格式见文件头 |
| `tracks.yaml` | 人生路线：由标记推出来的日程（白天去哪、去多久、长什么、挣多少）。按顺序匹配，最后一条兜底。`restDuty` 是歇着的日子也有的那一段（只写在清贫人家的路上：早市看摊 `veg_stall`） |
| `endings.yaml` | 结局：两个人的结局（pair）和每个人的一生小结（lives），按顺序匹配，最后一条兜底 |
| `rules.yaml` | 数值规则：投胎预算、成长、衰老、检定、寿命、亲近（规则代码在 `server/src/growth.ts`，说明见 [GROWTH.md](GROWTH.md)）。`daily.flagDuty`：`{ 标记: { minAge?, maxAge?, until, label, rest? } }`，带着这个标记的人上学的日子日程拖到 `until`（只往后拖，拖了才换 `label`），歇着的日子换成 `rest`（一段日程，盖过 `restDuty`，点位上要有 `duty` 行动）；规则在 `server/src/outside.ts` |
| `checks.yaml` | 检定：挂在已有事件的选项上，成不成看属性和运气 |
| `wishes.yaml` | 心愿：六十岁以后心里搁着的几桩事。每桩写它从这辈子哪件事来（`any` 标记）、去做哪几样事算数（`acts`）、要几回、了了和没了各一句。见 [WISH.md](WISH.md) |
| `promises.yaml` | 拉钩：每个阶段从几岁起摆几个日子（`stages`）和十二个钩。每个钩写拉钩时说的那句、怎么算兑上（`keep`，只读存档里现成的标记、住处、亲近、搭伴回数）、到几岁看（`due`，`when: by / at`）、兑上和没兑上各一句。见 [PROMISE.md](PROMISE.md) |
| `sealed.yaml` | 封着的一行字：几岁写、哪件事过完拆、现成的几句、电脑对门写的几句。规则在 `server/src/sealed.ts`，说明见 [SEALED.md](SEALED.md) |
| `pal.yaml` | 一个人过时对门那个人说的话（八类，`{act}` 换成行动的名字）和约你、过来找你的几个可能。规则在 `server/src/pal.ts`，说明见 `docs/PAL.md` |
| `after/<阶段>.yaml` | 下文：各自的事（solo）选了以后发生了什么，一句话，按事件 id、选项 id 挂上去，编进选项的 `after`。结算时写进日志的 `text`，和这一下长了掉了什么（`got`）一起发给客户端。见 [AFTER.md](AFTER.md) |
| `duet.yaml` | 接话：「搭上了」（按事件 id 挂上去的互补选项组合）和回话的旁白；`tandem`（一二三的判定线和旁白）、`wait`（等的三档）。格式见文件头和 [DUET.md](DUET.md)。要动手的那几件事写在 `events/tandem.yaml` |

事件格式：

```yaml
- id: c_roof_summer      # 全局唯一
  kind: mirror           # mirror 默契事件（两人都到场）/ solo 各自的事
  stage: childhood       # childhood / teen / young / middle / old
  where: roof            # 地点，见 maps/<图>.yaml 的 areas；solo 不写则早上醒来触发
  when: [1080, 1300]     # 可选，游戏分钟（1080 = 18:00）
  hint: 楼顶好像有人在收凉席。   # 可选，地图上飘着的提示
  seasons: [summer]      # 可选，仅童年有季节
  weight: 3              # 抽取权重
  requires: { minAge: 6, flags: [erhu], notFlags: [] }   # 可选，flags 可以是家庭/天赋/事件打的标记（mirror 看两人的并集）
  # requires 还可以写：minClose/maxClose 亲近、minSync/maxSync 默契、minDistance/maxDistance 距离、
  #   alone: true（只在对方已经离开以后，仅 solo）/ false（只在两人都在世时）、
  #   either: { flags, notFlags }（两个人里至少一个人自己满足，不看并集；mirror 按家境分开用，见 server/src/outside.ts）
  #   ta: { flags, notFlags }（仅 solo：看对方的标记，见 docs/WANTS.md 第二节）、
  #   near: true（仅 solo：两个人这会儿都住在河畔里，抬脚碰得上才来）、
  #   local: true / false（solo：这个人这会儿住在河畔里 / 住在外地才发生，在外地念书、上班、当兵的碰不上楼道里的事。
  #     带 where 的 solo 不用写：那张图和人得在同一片，早上排事时就筛掉了。mirror 不看这一条，见 server/src/outside.ts 的 outsideLocal）
  # arc: yard.2         # 仅 solo：一辈子的线的第几步，不进随机池，够条件的傍晚一定来（docs/WANTS.md 第一节）
  title: 楼顶的夏夜
  text: 夏天晚上，楼顶比屋里凉快……
  options:
    - id: stars
      text: 躺在凉席上数星星
      tags: [gentle]                     # 性格标签，训练影子
      effects:
        self:  { mood: 10, mind: 1 }     # 属性 body/mind/charm/luck（0~10）+ 需求 hunger/energy/mood（0~100；clean 11-11 砍了，再写会报错）
        other: { mood: 5 }               # 对对方的影响
        bond:  { sync: 1, close: 1 }     # sync 默契 / close 亲近 / distance 距离
        flags: [saw_stars]
        # goto: seaside        # 可选，出门：结算后这个人被送到这张图（第一个出口跟前），手上的事撤掉、今天的日程免了，第二天在家醒来
        # tagAlong: [invite]   # 可选，mirror 里跟着去：对门选的是这几项之一（那一项带 goto），这个人也被送过去。goto / tagAlong 不用在关口、主线上
        #                      # 影子替人选时，有别的项可选就不选带 goto / tagAlong 的（影子不出门）
  resonance:                             # mirror 专用：两人选到同一项
    stars: { text: ……, memory: 第四十七颗星, bond: { sync: 3 }, flags: [p_stars] }   # flags：共同标记，两人都得到，必须 p_ 开头
  dissonance: { text: ……, bond: { close: 1 }, flags: [] }   # mirror 专用：选得不一样
  # 选得不一样、但正好一个抛一个接的组合（「搭上了」）不写在这里，写在 content/duet.yaml 的 catches 里
```

`npm run content` 的校验除了格式，还会检查：性格标签只能是 gentle / adventure / solitude / responsible / competitive / patient；
只有童年能写 seasons；mirror 不能放在某一家屋里；要求了某个标记却没有任何地方会打上它时给出警告（多半是拼错了）。

关口和路线是核心玩法的骨架（设计见 [GDD.md](GDD.md) 第 4 节）。规则在 `server/src/sim.ts`（`lifeTrack` 路线、`lifeOptionLock` 上锁、`lifeGoal` 目标）
和 `server/src/world.ts`（`worldPickAction` 点位上现在能做什么、`worldDuty` 日程、`worldFinish` 里的搭伴倍率和状态效率）。
分数线调完要跑 `node tools/paths.mjs`：十二种活法的机器人把人生过完（最后一道关在七十岁），打印每条线有多少人够得着。
`server/test/paths.test.mjs` 把四件事钉成断言：不上心的够不着高线、活法比出身重要、搭伴比一个人强、一个人够不着所有的线。

### 年代大事

两个人同一年生，开局按种子抽一个出生年代（`content/eras.yaml` 的 cohorts，五个），日历年 = 出生年 + 岁数；到了年份的大事打 `era_*` 标记、挪关口线、乘工钱。
规则在 `server/src/era.ts`；判线一律走 `lifeOptionMin` / `lifeOptionCost`，不直接读 `o.min` / `o.cost`。现有数值按九十年代初生（默认年代）校，这一世线上挪动为 0。
改了年代内容跑 `node tools/eras.mjs --check`（五个年代的对比表 + c92 和 `paths.mjs` 逐条一致）。写法、单位、校准口径、文风和客户端显示见 [ERAS.md](ERAS.md)。

结局格式见 `content/endings.yaml` 文件头。服务器在两人都离开后调用 `lifeEnding` 算出结局，存进 `LifeState.ending`（`{ pair, lives: { qing, mei } }`），
并把结局文字写进最后一条 `end` 日志，客户端的长卷直接显示。

### 一生回放（客户端，结局时）

结局的长卷先照着结局曲放一遍（玩法上的样子见 [GDD.md](GDD.md) 6.3.1）。拆成三块，各管一件事，互相只认几个属性：

| 模块 | 管什么 | 不管什么 |
| --- | --- | --- |
| 纸 `ui/life_scroll.gd` | 怎么画。回放时只多认 `pen`（笔尖的 x）、`now`（钟）、`clock`（x → 第几秒）、`tail_at`（卷尾各段第几秒印）、`window`（屏幕上露着哪一段）：笔尖没到的不画，刚到的那一下怎么弹。`pen < 0` 就是平时那张印好的纸，存图走的也是这条路 | 不知道音乐，不知道镜头 |
| 时间表 `ui/life_replay_timeline.gd` | 第几秒笔尖在哪儿。照结局曲的五段（歌单 `ui/song_book.gd` 里写的，换曲子跟着换）和半拍排结点，中间用保单调的三次插值；卷尾的字、镜头拉远各在第几秒。纯计算，不碰节点 | 不画，不放 |
| 放映 `ui/life_replay.gd` | 拿着钟，推镜头，画纸外面黑边上的字和片尾。盖在长卷页上面，放完或点掉发 `closed(at)`，下面那张能拖的长卷停在 `at` | 不知道声音系统 |

- **钟跟着曲子走，不是曲子跟着钟。** `audio/main_observer.gd` 每帧把结局曲放到第几秒写进回放的 `music_pos`（回放要从头放就把 `music_serial` 加一，观察者看见了把曲子从头起）。回放的钟只往 `music_pos` 上靠：差得不多慢慢靠，差远了（切后台回来）直接对上；没有声音（静音、单测、出图）就自己走。两边互相不引用，依赖列在观察者的 `REPLAY_PROPS` 里，`unit_audio.gd` 对着源码查。
- **曲子改了要跟着改的数**：新歌写在歌单 `audio/songs/songs.json` 里（速度、六段各从第几小节起、`hits`、总长），时间表照着排，代码不用动；老的那首在时间表文件头上的 `OLD`，对应 `tools/audio/tongsui_audio/music.py` 的 `ending()`。`unit_replay.gd` 拿曲子的实际长度对这些数，对不上会红。
- **每帧只画露着的那一段。** 两条线的点在头一回画的时候取好（`_traced()`），回放时每帧切一段；屏幕外的站、字不画。镜头拉远以后纸上不再变：整张画一遍，之后只改位置和缩放，不重画。
- **检查手段**：`unit_replay.gd`（时间表、纸的显隐、钟和收尾）；`tools/shots/replay.gd` 走真的结局流程定格截图；`tools/shots/replay_reel.sh` 逐帧录成带音乐的视频，对拍子用（把录下来的声音和 `ending.ogg` 做互相关找到曲子起点，再看第 4、8、12、14、16 小节头上那一帧是不是正好到站）。

## 测试

```bash
npm test                 # 下面两条一起跑
npm run content          # 内容校验（字段名写错、规则代码按名字引用的行动/标记缺失都会报错），生成两端数据
npm run server:test      # 编译 + 投胎规则 + 60 条全影子人生 + 世界规则单点 + 假 Nakama 里的联机流程（配对、并发开房、重连、防泄露、影子宽限）
                         # + 成长规则（growth.test.mjs）：投胎预算 / 成长 / 衰老 / 检定和搭把手 / 寿命 / 亲近 / v3 存档升级，只测规则的形状，不绑具体的数
                         # + 剧情测试：1500 条随机人生，保证每个事件、每个结局都走得到
                         # + 架构测试（arch.test.mjs）：版本握手与内容下载 / 坏消息 / 存档往返 / 剧情改了以后旧存档还能打开 /
                         #   出错回滚 / 单写者 / 两端契约（消息号、协议版本、年龄阶段表、走动限速这些两边各抄一份的东西有没有走样）
                         # + 下文测试（after.test.mjs）：各自的事选了以后日志里带下文和 got / 挂检定的照旧走检定 / 默契事件和关口不带 / 写完的阶段覆盖率不许掉
                         # + 心愿（wish.test.mjs）：六十岁才有、同种子同一批、不吃随机数 / 一段记一回 / 和对门的那桩搭伴才算 / 了了以后再冒一桩 / 纸带、收工页、结局（WISH.md）
                         # + 拉钩（promise.test.mjs）：哪些日子摆着钩 / 两个人伸同一个才拉上 / by 和 at 两种兑法 / 人不齐了 / 不伸手的人生一步不差 / 存档升级和修复 / 房间里的 OP.PROMISE 和电脑对门（PROMISE.md）
                         # + 对门的那个人（pal.test.mjs）：话都在 pal.yaml / 约你（自己那桩、你那桩、随口约一天有数）、走到跟前再开口 / 定了也还看着你、一段只改一回主意 / 自己的心愿自己做
                         # + 钱的写法（money.test.mjs）：十八岁起按年算 / 上万写万不进位 / 规则没动只有那句话变了 / 两端常数和例子对得上（MONEY.md）
npm run balance          # 平衡模拟：机器人按真实规则过 1200 条人生，打印成长曲线、寿命、结局的分布（改了 rules.yaml 以后跑，见 GROWTH.md）
                         # + 接话测试（duet.test.mjs）：搭上了 / 猜 TA / 回话 / 存档修复 / 带猜测和回话的联机流程
                         # + 传承测试（legacy.test.mjs）：留下什么 / 再来一世的票和可复现 / 摆和挑 / 带上以后多了什么 / v5 存档升级 /
                         #   房间里的归档、断在半路接着换、新旧安装包混搭 / 老物件压不过活法
                         #   痕迹只记上一世 / 藏着的天赋要先出过那件事、一头宽一头窄 / 街坊记住的事只记一回不给东西 / v6 存档升级 / 住户本读归档的白名单
npm run lint             # 静态检查（eslint.config.mjs）：服务端 TS、tools / web / server/test 下的 Node 脚本。只查写出来多半是笔误的，不管格式
GODOT=godot bash tools/ci/client_unit.sh      # 客户端单测 client/tests/unit_*.gd，不需要服务器
                                              # 其中 unit_parse.gd 把 scripts/ 和 tests/ 下每个 .gd 都 load 一遍：没人测到的脚本写错了也在这儿报；
                                              # unit_main_refs.gd 查帮手脚本里的 m.xxx 在 main.gd 上都有
                                              # unit_shaders.gd 把每个着色器读进来逼它编译。日志里出现 SCRIPT ERROR / SHADER ERROR，这个单测就算没过（端到端也一样）

# 下面两个要先起一台本地 Nakama（docker compose，见 README）
npm --prefix server run e2e                   # 两个 Node 机器人连真 Nakama：配对通知、16 次并发打开、走动同步、换连接重连、掉线再进、版本握手、内容下载
GODOT=godot bash tools/net_e2e.sh             # 两个无头 Godot 客户端（用游戏里真正的联机代码）配对、投胎、同框走动，其中一个中途硬断网自动重连（CI 里由 tools/ci/e2e_online.sh 的第二段跑）
```

CI（`.github/workflows/build.yml`）：内容校验、静态检查、事件校验、文风检查（只在 PR 上）→ 服务端构建和全部单测 → 真 Nakama 里加载模块并跑机器人端到端 → 两个真 Godot 客户端联机（`tools/ci/e2e_online.sh`）→ 客户端单测 → 部署脚本冒烟 → 导出 APK。
信号不好的一局：`bash tools/weak_net.sh`，中间夹一条会使坏的网线（`tools/flaky_proxy.mjs`：黑洞、握手后没回音、掐断），一种来一遍，再加两种切后台。CI 里是端到端的第三段。

两个真 Godot 客户端联机分两段，共用一台 Nakama：先走一遍配对到投胎，再同框走动、一方硬断 socket 自动重连（`client/tests/net_e2e.gd`）。

## 显影的技术路线

`ui/photo_studio.gd` 把游戏内的取景接入三遍显影，存成一张带题字的明信片。详见 [DEVELOP.md](DEVELOP.md)。

1. **M4.0（做完）**：单 pass 原型。
2. **M4.1（做了一半）**：三遍可分离高斯（`client/scripts/ui/develop.gd` + `shaders/xdog_src / xdog_blur / xdog`），每个像素的采样从 162 次降到 34 次。流场（ETF / FDoG）没做。
3. **M4.2（做了一半）**：`Develop.bake()` 把结果烤成 `Image`。已经能存明信片，贴上长卷和发给搭档还没做。
4. **M4.3（可选，没做）**：端侧人像分割（如 MediaPipe Selfie Segmentation 导出的 TFLite，通过 Godot Android 插件调用），人物用玩家专色，背景用墨色，两人合照时两人各自上自己的颜色。现在用的是左青右梅。

这一块很适合作为计算机视觉方向的个人作品：传统算法（XDoG/FDoG）+ 端侧部署 + 实际产品场景。

## 已知待办

- 导入设备相机或相册的照片。
- 所有地图均已接入实时 3D，仍要在不同档位的安卓手机上实测帧率和回退。
- 外地只有一张街和一间出租屋；危机场景、回忆唤起、蝴蝶事件还没做。主线打断多段的上班时，那天的工钱照全天给。
- 离线推送通知没做。
- 没有 iOS 导出。
- `client/scripts/main.gd` 从三千三百行拆到一千五百多行：大厅那几页已经搬到 `ui/lobby_pages.gd`，投胎页搬到 `ui/roll_page.gd`，长卷和结局页搬到 `ui/ending_pages.gd`，行动按钮搬到 `ui/action_text.gd` 和 `action_dock.gd`，事件和关口的卡搬到 `ui/event_cards.gd`，「下一道关」「成长账」「本事」三张搬到 `ui/info_cards.gd`。剩下的是搭界面（`_build_layers`，两百行）、HUD 刷新、页面之间怎么走、联机回调、弹窗的开合和日志的分派（`_on_log_entries`，一百行），都是主场景自己的事；再拆要先把 `_build_layers` 里的部件按 HUD / 弹窗 / 提示条分开。
- 正式发布需要自己的 release keystore（`tools/make_release_keystore.sh` 生成，配进仓库 Secrets，见 [DEPLOY.md](DEPLOY.md)；不要提交到仓库）。
