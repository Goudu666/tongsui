extends RefCounted
## 与 server/src/main.ts 中的 OP 保持一致（server/test/arch.test.mjs 会逐项比对，改一边忘了另一边测试会挂）

## 协议版本：和 main.ts 的 PROTOCOL_VERSION 一起改。进房间前双方互报版本，对不上就提示更新，而不是进去以后卡住
const VERSION := 11
## 能用的最旧的服务器。连到比这还旧的服务器时提示「服务器需要更新」
## 4：一天五段。旧服务器的钟一直在跑，这个安装包没有那套按钮了
## 5：一张张横着的图，人只左右走。旧服务器还是原来那张大地图
## 11：街面整个重排过。12-30 拿这个包连十一月那版（6）试，人落在图外头，走不了也点不动，一声不吭地停在头一天
const MIN_SERVER := 11

const SNAPSHOT := 1    ## s→c 完整状态 {lifelineId, names, life, you, online, protocols, tick}  protocols：两人安装包的协议版本，不在线是 0
const ROLL := 2        ## c→s {reroll: true} | {confirm: true} | {heirloom: 老物件 id | null}  挑一件老物件带上 / 放下
const ROLL_STATE := 3  ## s→c {rolls}  每人多了 house（家业传了几代）、offer（摆在面前的老物件）、heirloomId（挑中的）
const MOVE := 4        ## c→s {x, y, seq}
const ACT := 5         ## c→s {spot, once?, action?}  once：做一回（7）；action：点位菜单上点的那一件（8），不带就是菜单头一件
const CHOOSE := 6      ## c→s {optionId}（「猜 TA」2026-11 砍了，服务器不再认 guess）
const WORLD := 7       ## s→c {tick, minute, slot, ready{qing,mei}, playing, wait, rest, actors{x,y,act,spot,sleep,seq,tg}, needs, money, event, bond, hints, stats, eff, goals, tracks, skim, story{chapter, title, intro, next{qing,mei}, force}}
const EVENT := 8       ## s→c {event, locks, pulls, costs, hooks}  locks：关口和主线上走不了的选项 {role: {optionId: 原因}}；costs：关口上每条路要掏的钱 {role: {optionId: 钱}}（没有是 null）；hooks：走了会破掉哪个拉过的钩 {role: {optionId: 钩的名字}}
const ERROR := 9       ## s→c {message}
const LOG := 10        ## s→c {entries}
const PRESENCE := 11   ## s→c {online, protocols}
const PING := 12       ## c→s {t}
const PONG := 13       ## s→c {t, tick}
const PASS := 22       ## c→s {}  这一段歇着（不做正经事，等这一段过去）
const CANCEL := 23     ## c→s {}  改主意：撤回这一段定下的事
const EXIT := 24       ## c→s {exit, seq}  走出口（门、楼梯、街口）。seq 是走之前最后一条 MOVE
const ECHO := 30       ## c→s {turn, optionId}  回话：补答影子替我选过的默契事件；optionId 为 null 是「不提了」
const AGAIN := 31      ## c→s {yes}  一世走完以后点「再来一世」（false 是收回）；s→c {again: {qing, mei}} 谁点了。两人都点了改发 SNAPSHOT
const TANDEM := 32     ## c→s {grip: 0|1|null} 攥住一头 / 松手，{tap: true, t} 点一下（t 是估的房间时刻，秒）；s→c {role, grip} | {role, tap, round} | {miss, round} | {bump, grip}（要两个人同时动手的事，duet/tandem_ui.gd）
const EMOTE := 33      ## c→s {kind}，s→c {role, kind, map, x, tick} 街上打招呼
const PROMISE := 34    ## c→s {id}  伸手拉钩：id 是伸哪一个，null 是把手收回去。WORLD 带着 promise 的服务器才认（旧服务器不发那一栏，就不摆钩）
const PHOTO := 36      ## c→s {ask 姿势} | {yes} | {film 底片}，s→c {by, film} 合影：两个人都点头才摆，底片到了各洗一张。WORLD 带着 photo 的服务器才认
const HABIT := 35      ## c→s {id}  过了一道坎，挑一个习惯（只认摆着的那三个）。WORLD 带着 habits 的服务器才认
const KNOCK := 37      ## c→s {i: 0|1|2, o} 敲了第几下、离头一下多少毫秒，{ready: true} 坐到台子跟前了；s→c {role, i, o} 对门敲的那一下，{role, done, what, gaps, …} 三下敲完算什么（敲三下，duet/knock_ui.gd）。WORLD 带着 knock 的服务器才认
const SEALED := 38     ## c→s {k, text} 写上封死 | {k, n, read: true} 拆对方那张 | {hold: 有纸摊在眼前没有}；s→c {list, pen} 几张纸各到哪一步、谁正对着纸（ui/sealed_ui.gd）。快照里带 life.sealed 这一栏的服务器才认
const FOCUS := 40      ## c→s {id} 定心思 | {on} 日子自己过 / 自己来 | {mine} 这一段归我 / 接着照过 | {join} 岔口上过去找 TA | {hold} 正看着卡，先别走。WORLD 带着 focus 的服务器才认
const KEEP := 43       ## c→s {ch, turn} 这一章留这天，留下不改；s→c {list: [{ch, days, mine, ta, same, theirs}]} 章末摆出来的、谁留过了（留一天，duet/keep_ui.gd）。快照的 life.keep 有的服务器才认
const NATURE := 45     ## c→s {at, word} 说 TA 是个什么样的人；s→c {list: [{at, age, mine, ta, open}]}，都说了 open 才有（性子，duet/nature_ui.gd）。快照的 life.said 有的服务器才认
const NICK := 47       ## c→s {n: 外号 | null 先不起、还这么叫} | {yes: 行吧 / 不许叫}；s→c {view: {ask, answer, mine, theirs, list, max, past?}} 各看各的（起外号，duet/nick_ui.gd）。收到过 view 的服务器才认
const BACK := 48       ## c→s {ink: 笔画} 贴到 TA 身上 | {feel: true} 摸摸后背；s→c {view: 我贴的那张、使不使得了坏} | {no: 没贴上的原因} | {none, again} 什么也没摸着 | {say, who} 街坊那半句（背后贴条，duet/back_ui.gd）。被贴的人什么也收不到。收到过 view 的服务器才认
const TELL := 49        ## 亲口告诉 TA（duet/tell_ui.gd）。c→s {hi: true} 我这台懂 | {how} 我这么说 | {take} 我这么接；s→c {tell} 我看得见的那一份 | {tell: null, done} 都说完了，长卷上那一条的全文。快照的 life.tell 有这一栏的服务器才认
const DUO := 39        ## 双人戏（duet/duo_ui.gd）。c→s {hi: true} 台子摆好了；其余一场一个样（传纸条：{pick} | {ink, n} | {up} | {guess} | {tell}）；s→c {full} 换幕时的整份 | {over, keep} 演完了 | 对方的每一下。事件里带着 duo 的服务器才认
const GATE := 41       ## c→s {on}  投胎推门：我按着门、松手了；s→c {role, on} 对门的手。快照的 home 带着 gate 的服务器才认
const ASIDE := 42      ## 插一手（duet/aside_ui.gd）。c→s {look} 正看着 TA 那张卡 | {say: 选项} 指一项 | {grab: 选项} 替 TA 说了；s→c {event, by, kind, id | on} 两边都收。事件里带着 aside 的服务器才认
const PURSUIT := 51    ## 爱好：点一下一直做（pursuit/free_ui.gd，docs/PURSUITS.md）。c→s {do, way, duo?} | {stop} | {go} 接着往前过 | {stay} 再待三天 | {spd}；s→c {ask: "duo", by, id, way}。WORLD 里有 free 这一栏的服务器才认
const SIDE := 50       ## 拼一片天，样机（duet/side_ui.gd，docs/SIDE.md）。c→s {hi} 点开了 | {bye} 走了 | 别的原样转给对门；s→c 对门的原话，或 {srv: wait|none|busy|call|off}
const WALK := 44       ## 两个人一起走（duet/walk_ui.gd）。c→s {ready} 我这台会牵手 | {hold} 按住 TA | {take} 换我领着 | {off} 松手 | {go: "mate"|点位|"zone:…"|"scene:…", seq} 直接到；s→c {kind: hold|drift|pull|off, by, act, why}。WORLD 里有 walk 的服务器才认
const TALK := 46       ## 商量着来、一人半句、猜拳（duet/talk_ui.gd）。c→s {ready} 我这台会商量 | {point: 选项} 指一项 | {give} 听 TA 的 | {fist} 不服，猜拳 | {say} 把我那半句念给 TA | {hold: rock|cut|wrap|null, sly} 攥个什么 | {cry} 喊「赖皮」；s→c 各人看得见的那一份，变了就发。WORLD 里有 talk 的服务器才认
## 从这个协议版本起才有传承（老物件、再来一世）。服务器或对门的安装包比它旧，就不给「再来一世」的按钮
const LEGACY_SINCE := 3
## 从这个协议版本起服务器认 ACT 的 action（点位菜单）。服务器比它旧，就只给菜单头一件，不摆别的选项
const MENU_SINCE := 8
## 从这个协议版本起 WORLD 可以只带变了的那几栏（带 dl: 1，并到上一份上；不带 dl 的是整份）。报了这个版本的安装包服务器才这么发
const WORLD_DELTA_SINCE := 9

## 从这个协议版本起服务器认要两个人同时动手的事（TANDEM）。服务器比它旧就没有这种事；对门的安装包比它旧，TA 那头由服务器跟着数
const TANDEM_SINCE := 10
## 街上打招呼。老服务器没有这个入口；新服务器跟旧安装包同房，只发给认得这一条的人
const EMOTE_SINCE := 11

## 通知码（Nakama notification code），与 main.ts 保持一致
const NOTIFY_PARTNER_JOINED := 101
const NOTIFY_PARTNER_ONLINE := 102
