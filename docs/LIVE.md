# 过日子：做饭、养花、下棋、拍照

点一下就一直做下去的爱好里，归「过日子」这条线（`live`）的四样。公共的规矩在 [`PURSUITS.md`](PURSUITS.md)，下棋的输赢在 [`SPORT.md`](SPORT.md)。这里写这四样自己的。

| 要改 | 去哪儿 |
| --- | --- |
| 做法、每级开什么、头上冒的话、做得出的东西 | `content/pursuits/live.yaml` |
| 有人来问一句 | `content/pursuits/asks.yaml`（`ak_ck_` `ak_gr_` `ak_ch_` `ak_ph_`） |
| 来串门的、卡住时的话 | `content/pursuits/common.yaml`（`visits`、`walls.pursuits`） |
| 棋友、比赛、赛后的话、徒弟 | `content/sport.yaml`（`cs_` 开头的人） |
| 往后几十年碰上的事 | `content/events/live.yaml`（`lv_`），下文在 `content/after/live.yaml`，结局在 `endings.yaml`（`l_lv_*` `e_lv_*`） |
| 照片怎么拍成照片 | `client/scripts/pursuit/paint_art.gd`、`client/shaders/photo_finish.gdshader` |

## 1. 四样各抓一头

| 爱好 | id | 让人往下做的是什么 |
| --- | --- | --- |
| 做饭 | `cook` | 同一道菜做到第五回、第十五回，味道和话都不一样，做出一道「拿手的」；TA 掐着点来吃 |
| 养花 | `grow` | 种下去要过几年才开、才结果。人往前过，花也往前长 |
| 下棋 | `chess` | 对手有名有姓，输赢照本事算，跟 TA 的账记一辈子 |
| 拍照 | `photo` | 照片是真的：拿按快门那一刻的地方、季节、钟点照出来；同一个地方隔几年再照一张 |

四样的 id 不能改，两个人一起过日子、攒家那两条线认它们。

## 2. 内容里多出来的几种写法

写法本身在 [`PURSUITS.md`](PURSUITS.md) 第 3 节，五条线都能用：

- `nth`：第几回做成换一样东西（拿手菜）。
- `also`：`again` 的东西，话轮着说。
- `after`：先做成那样，再过几年才等得到（十年的酒、头一朵茉莉、隔了五年的那张）。等着的时候，顶上写「再过 7 年：十年的那坛酒」。

## 3. 下棋借体育的规矩

`server/src/sport.ts` 的 `SPORT_MIND` 里的爱好看心智、不看体魄，不受伤，标记用 `cs_` 开头（`cs_rival` `cs_beat` `cs_cup` `cs_cup_city` `cs_ten` `cs_taught` `cs_vs`）。比赛三盘两胜。跟 TA 下，每两轮算一回账。

## 4. 照片怎么来的

标签 `photo`（彩色）、`bw`（黑白）、`studio`（给人照的）走和画画同一条路：先从 3D 舞台上照一张，再过 `photo_finish.gdshader`。

- 手生的时候有毛病，一张挑一种：歪了、抖了、漏光、手指头挡了一角、没对上焦。手熟了就没有。
- 修老照片（`ph_mend`）做出来的带折痕、撕开又对上的印子。
- 「老地方再照一张」那几张（`SAME_SPOT`）取一样的景。隔几年再照，卡上和头一张并排，底下各写几岁：头一张是手生时照的，多半是糊的，不去修它。照片存在这台设备上；换了设备，从前那张会照现在的样子补一张。
- 照出来的框里只留那一刻的景和人，不带界面。

## 5. 动作和声音

现在借的是现成的：炒菜颠勺、下棋落子、端相机、蹲着挖土、摆样子等人照。哪种做法借哪一套写在 `client/scripts/world/actor.gd` 的 `WAY_LOOP` 和 `daily3d.gd` 的 `WAYS`，声音照 `like` 那件行动。专门的动作、道具、声音挂在任务板 `T-VIS-42`、`T-AUD-42`，接上以后改那两张表。

## 6. 量过的数（机器人，没有真人数据）

- 从 25 岁起做一个钟头，四样都到 9 级，最长 84 到 100 秒没有新动静，十分钟内的话不重样。
- 做饭、养花、下棋、拍照各过一世，往后碰上 8、9、8、7 件叫得出从前那样东西的事。钉在 `server/test/live.test.mjs`，少于六件就不过。

量法：`node tools/freebeat.mjs 60 --age=25 --id=cook`。

## 7. 约束

- 没抬协议，没抬存档版本，新字段都可选。
- 掷骰子只用 `freeRand`。
- 花钱的选项写选项上的 `cost`，`effects.money` 只写正数。
