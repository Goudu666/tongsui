# 能自由走的灰盒子（`client/scripts/walk/`）

Goudu 想把横版改成能自由走动的全 3D。这里是第一步：真人物、跟在身后的镜头、两台手机同步，装到真手机上试手感、发热和联机，还不是玩法。大杂院、胡同、门前街已经换成画好的街（[TOWN3D.md](TOWN3D.md)），老街和河南边暂时是那边搭的大块。菜单「街景」能换回一开始的方块，同一处两边对着量帧率。

和正式的《同岁》各是各的：另一个入口（`scenes/walk.tscn`），另一个安装包（`com.goudu.tongsui.walk`，叫「同岁·试走」），不连服务器，不读写存档，不抬协议和存档版本。

![试走：门前街、胡同、大杂院和夜里](img/walk.jpg)

## 怎么跑

- 电脑上：`godot --path client res://scenes/walk.tscn`。WASD 走，鼠标拖右半边转镜头，点地走过去。
- 一台电脑开两份：一份加 `-- --walk-role=qing --walk-port=47123 --walk-peer=127.0.0.1:47124`，另一份 `-- --walk-role=mei --walk-port=47124 --walk-peer=127.0.0.1:47123`。`--walk-net=100,80,10` 装成弱网（慢多少毫秒、抖多少毫秒、丢百分之几）。
- 出安装包：`PRESET=AndroidWalk bash tools/ci/build_apk.sh`。合进 main 以后 `.github/workflows/walk.yml` 自动换到固定链接 `releases/download/walk/tongsui-walk.apk`，不碰 `latest`。

## 谁管什么

| 文件 | 管什么 |
| --- | --- |
| `data/walk/plan.json` | 全城总平面：路 2205 米、楼 94 栋、墙、栏杆、河、空场、145 处地点、高地标，和 `town3d/` 共用一份。设计那边那份的原样抄本，别在这儿改 |
| `street.gd` | 把画好的街接进来：能上去走的房顶做平，添上梯子、天桥、栏杆那一处和河南边的零碎；街上的灶台、桌子、树、街坊告诉 `city.gd` 去挡人 |
| `map.gd` | 读城图；铺到哪儿了（`LAID`）、没铺到的路口砌的墙（`gates()`）；城图没写的（能翻的矮墙、梯子）写在这里 |
| `city.gd` | 碰撞和寻路的格子，不管画哪种街都用它；还搭一套方块楼，平常收着。矮过 1.05 米的东西挡人不挡镜头 |
| `walker.gd`、`free_figure.gd` | 一个人怎么走、翻墙、爬梯子、被牵着；把 `world3d/` 的人物放进能转一圈的世界 |
| `follow_cam.gd` | 跟在身后的镜头：手一松慢慢转回背后，贴墙就抬高从墙头上看 |
| `pilot.gd`、`mate.gd`、`folk.gd` | 点地走过去；TA 没连上时陪着走的那个；街坊 |
| `link.gd` | 同一个 Wi‑Fi 里两台手机直连（UDP 47123，每秒 15 个 46 字节的包）；谁牵着谁、岁数、时辰是两边共用的，后改的算 |
| `walk.ears`（`audio/town_sound.gd`） | 街上的声音、歌、脚步。换一块叫 `ears.enter(块名)`，进站、进屋写 `ears.inside`，见 [AUDIO.md](AUDIO.md) 第 7 节 |
| `hud.gd`、`menu.gd`、`meter.gd` | 摇杆和按钮、菜单、帧率和温度和耗电读数 |

## 街一块块铺，口子一个个开

城图是全城的，街是一批一批铺的。`map.gd` 的 `LAID` 写着铺好了的点名：一条路两头的点都在里头，就走得过去；只有一头在里头的，路口自动砌一道青砖墙，两头顶到跟前的楼和墙。眼下开着的是样板那 489 米。

- Pt.2 铺完一块：把那几个点名和空场的名字加进 `LAID`（学校街是「学校街西、小学门口、学校街东、小学」），在 `DRESSED` 加上那一片，墙自己就没了。茶社底下的门洞也一样，加上「茶社门洞」就通。
- 菜单「街景」选「全城方块」：墙全拆，2205 米都走得到，只有方块。代码里是 `Map.whole = true`，要在 `city.build()` 以前定。
- `town3d.gd` 眼下只搭 `NEAR` 那一片，等它改成按批搭。
- 换城图：抄一份新的 `plan.json`，跑 `unit_roam.gd`（堵没堵严、全城每处走不走得到）和 `unit_town.gd`。

## 规则装在包里

走着玩的城不另写一套规则。投胎、能力值、爱好、工作、存档、两个人，都还是 `server/src/` 那一份，只是换了个地方跑：

- `native/rules/rules.c` 把 QuickJS 包成 Godot 的一个类 `TongsuiRules`（字符串进、字符串出），`native/build.sh linux android` 编。不进 git，CI 的「规则机」那一步出。
- `node web/build.mjs --box` 把 `server/build/index.js`、`web/local.js`（网页单机版那份假 Nakama，同一个文件）和 `web/box.js`（补几样浏览器才有的东西）拼成 `client/data/rules.js.gz`。**改了 `server/src` 或 `content` 要重拼。**
- `client/scripts/net/rules_box.gd` 在自己的线程里跑它，存档写在 `user://rules_save.json`，切后台马上存。`lifeline_client.gd` 看见手边有规则就走它（`local_available`），没有就照旧连服务器。别的界面不知道差别。
- 第二台手机从 `RulesBox.the().seat("那台的号")` 进同一间房，这台当主。
- 量过（云端）：装好 0.6 秒，占 36 MB，一跳平均 1.3 毫秒、最慢 23 毫秒，不在画面那个线程里。真手机没量。

城里这边的口子：

| 谁 | 有什么 |
| --- | --- |
| `walk.rules`（`rules.gd`） | `send(op, body)`、`life`、`world`、`person()`、`actor()`；信号 `snapshot`、`world_changed`、`log_added`。只试走时是 `null` |
| `walk.deeds`（`deeds/deeds.gd`，有这个文件才装） | `setup(walk)`、`tick(delta)`、`tap(屏幕点)` 回「认了」就不当成走路 |
| `walker.gd` | `work(动作, 站哪, 朝哪, 家具)`、`rest()`、信号 `rested`。推摇杆、点地走开、翻墙都会停手 |
| `MOVE.c` → `LifeState.world.actors[谁].c` → `WORLD.actors[谁].c` | 城图上站哪儿：`[往东, 往北, 离地, 朝哪]`，米和弧度（`server/src/city.ts`）。可选，横版没有 |

## 定下来的数

- 人比真人大三成。镜头：六岁离地 1 米、跟 3.4 米；二十岁 1.75 米、4.4 米。人往左让 0.38 米，不挡远处的地标。
- 上限：一屏 42 万面、700 次绘制，影子那一遍另算。二十岁、两个人并肩，十五个站位各转八个方向量的最多：院心朝东南 42 万面 591 次，傍晚朝南 681 次；三号楼门口 40 万 676 次，小卖部 39 万 623 次，楼东口 39 万 599 次，早点铺 36 万 615 次，胡同东口 36 万 586 次。影子另画 9 万到 24 万面。
- 省下来的：街坊镜头前头最多画四位、28 米外不画、12 米外不投影子；小东西的远近照 `town_kit.gd` 打 0.78 折；影子画到 30 米；人的网格许挪四个像素。
- 胡同 2.8 米宽够用：26 个点各转 24 个方向，镜头一次都没丢过人，最挤时拉近到平常的四成。晾着的布离镜头两米四以内自己变透（`town_cloth.gdshader`），不糊镜头。

## 改了跑什么

`tests/unit_roam.gd`：铺到了的每个地方都走得到、没铺到的灌水灌不进去、全城方块里每个点每处地点都走得到、每处翻墙来回翻得过、远处看得见地标、两边同时改不打架、弱网里追得上。`tools/ci/walk_smoke.gd` 从打好的包里跑一遍，漏了文件在这里报。`tests/roam_tour.gd` 是安卓模拟器里走的那一圈，帧率不作数。
