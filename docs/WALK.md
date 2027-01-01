# 走着玩的城（`client/scripts/walk/`）

全 3D、能自由走动的《同岁》。「同岁·试走」这个安装包（`com.goudu.tongsui.walk`）打开就是正式的主界面：投胎、长大、做事、攒能力值、两个人过一辈子，都在这座城里，规则和存档全在手机里，不连服务器。正式的《同岁》（`com.goudu.tongsui`）还是横版，两个能同时装。

画好的街见 [TOWN3D.md](TOWN3D.md)，街上做什么见 [TOWN_DEEDS.md](TOWN_DEEDS.md)。`scenes/walk.tscn` 是只有城、没有规则的那一份，调手感和量帧率用，菜单「街景」能换回一开始的方块。

![试走：门前街、胡同、大杂院和夜里](img/walk.jpg)

## 怎么跑

- 整个游戏：`bash native/build.sh linux && npm run server:build && node web/build.mjs --box`，再 `godot --path client -- --city`。
- 只有城：`godot --path client res://scenes/walk.tscn`。WASD 走，鼠标拖右半边转镜头，点地走过去。
- 一台电脑开两份：一份加 `-- --walk-role=qing --walk-port=47123 --walk-peer=127.0.0.1:47124`，另一份 `-- --walk-role=mei --walk-port=47124 --walk-peer=127.0.0.1:47123`。`--walk-net=100,80,10` 装成弱网（慢多少毫秒、抖多少毫秒、丢百分之几）。
- 出安装包：`PRESET=AndroidWalk bash tools/ci/build_apk.sh`。合进 main 以后 `.github/workflows/walk.yml` 自动换到固定链接 `releases/download/walk/tongsui-walk.apk`，不碰 `latest`。

## 谁管什么

| 文件 | 管什么 |
| --- | --- |
| `data/walk/plan.json` | 全城总平面：十二块（场景、出口、车站）、路、楼、墙、栏杆、河、空场、145 处地点、高地标，和 `town3d/` 共用一份。设计那边那份的原样抄本，别在这儿改 |
| `street.gd` | 把画好的街接进来：能上去走的房顶做平，添上梯子、天桥、栏杆那一处和河南边的零碎；街上的灶台、桌子、树、街坊告诉 `city.gd` 去挡人 |
| `map.gd` | 读城图；眼下装着哪一块（`area`）、哪几块铺好了（`LAID`）、口子（`MOUTHS`）；城图没写的（能翻的矮墙、梯子）写在这里 |
| `city.gd` | 碰撞和寻路的格子，不管画哪种街都用它；还搭一套方块楼，平常收着。矮过 1.05 米的东西挡人不挡镜头 |
| `walker.gd`、`free_figure.gd` | 一个人怎么走、翻墙、爬梯子、被牵着；把 `world3d/` 的人物放进能转一圈的世界 |
| `follow_cam.gd` | 跟在身后的镜头：手一松慢慢转回背后，贴墙就抬高从墙头上看 |
| `pilot.gd`、`mate.gd`、`folk.gd` | 点地走过去；TA 没连上时陪着走的那个；街坊 |
| `link.gd` | 同一个 Wi‑Fi 里两台手机直连（UDP 47123，每秒 15 个 46 字节的包）；谁牵着谁、岁数、时辰是两边共用的，后改的算 |
| `city_view.gd` | 把城接到正式的主界面上，顶替横版的 `world_view.gd`，见下面「接在主界面上」 |
| `below.gd` | 地铁站接在城上 |
| `city_map.gd` | 整张城的地图：去过的块、车站、线路 |
| `walk.ears`（`audio/town_sound.gd`） | 街上的声音、歌、脚步。换一块叫 `ears.enter(块名)`，进站、进屋写 `ears.inside`，见 [AUDIO.md](AUDIO.md) 第 7 节 |
| `hud.gd`、`menu.gd`、`meter.gd` | 摇杆和按钮、菜单、帧率和温度和耗电读数 |

## 城切成十二块，一次只装一块

`plan.json` 的「场景」把城切成十二块（怎么切、为什么，见设计那边的「全城怎么铺」）。一块里头处处走得到；走过口子上那条线，黑一下，人就在隔壁那块接着往里走。坐标全城一套，换块不换算，规则和存档不用知道这回事。

- `Map.area` 是眼下装着哪一块，`walk.gd` 的 `travel(哪一块, 落在哪, 脸朝哪)` 换块，换好了发 `arrived(哪一块)`。坐车、地图上点过去也走它。刚离开的那一块留着不拆，往回走不用等。
- 哪几块铺好了写在 `map.gd` 的 `LAID`（块的 id）。两头都在里头的口子才开，别的口子横着一道砖墙。**Pt.2 铺完一块，把 id 加进去就行**；那几样「画好了就不再放灰盒子零碎」的框在 `DRESSED`。
- `town3d.gd` 的 `area` 定搭哪一块，`plan(块)` 给出那一块的楼、墙、路，连同每个口子外头 24 米的（搭成大块，口子外头才有街）。细搭的院子、门前街、胡同只在 `hepan` 里搭；新的块在 `build_town()` 里认自己的 id。
- TA：牵着手、或者陪着走的就在跟前，一块儿过；陪着走的落得远，过几秒自己从口子走进来；真人各过各的，屏上说一句「TA 去了小洋楼」，「牵手」那个按钮变成「跟过去」。
- 菜单「街景」选「方块，没铺的也开着」：十二块都进得去，只有方块。代码里是 `Map.whole = true`，要在 `city.build()` 以前定。
- 换城图：抄一份新的 `plan.json`，跑 `unit_roam.gd`（每块每处走不走得到、口子两头对不对得上、铺好的几块堵没堵严）和 `unit_town.gd`。
- 还没做：离口子十五米先悄悄搭下一块（现在过去才搭，云端不到一秒半，真手机没量）。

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

## 接在主界面上

`main.gd` 的 `in_city()`（安装包有 `walk` 这个特性，电脑上加 `--city`）成立时，`world` 用 `city_view.gd`，它继承 `world_view.gd`，同样的名字同样的信号，别的界面不知道换了。

- 规则里的「地方」「点位」照旧按名字认，`city_view.gd` 把它们对到城图的点上：人走到哪儿就算到了哪个地方，不弹传送。
- 自由日子里（卡片、要紧的日子以外）想去哪儿去哪儿，电脑陪着的 TA 自己跟过来；要紧的日子才有人领着走。
- 每秒报几回 `MOVE {c, b, sky}`：在哪儿、哪一块、在不在房顶上。服务端记在 `LifeState.city`（去过哪几块）和 `world.actors`，由头（[CUES.md](CUES.md)）拿它判条件。两个人不在同一块就不算近。
- 拍照、相册、每天那张小画也拍城里。

## 地图和坐车

右上角的小地图点开就是整张城。去过的块点一下就到，没去过的头一回要走过去、坐车，或者跟着 TA。走到站牌三米内，按钮变成「坐公交」「坐地铁」「坐渡船」，挑一站，没去过的也到得了。一号线 1985 年开，2001 秋到 2006 夏停了重修，二号线 2012 年开；哪一站哪个年代有，写在城图的「车站」里。

## 坐地铁

走到地铁口按「坐地铁」，真的下到站里：通道、闸机、站台，等车开门，走进车厢，坐一站 24 秒，再从写着地名的出口上来。站归 `metro3d/`（[METRO3D.md](METRO3D.md)），`walk/below.gd` 把它接进城：

- 在站里时 `walk.below` 不是空的，`city`、`street` 都换成它（`route`、`near`、`walk_to` 同名），点地走、陪着走的那个照旧用。
- 站里的坐标和城图没关系。规则、地图、认地方都问 `walk.me_at()`，答的是这一站在街上的那个点，所以服务端不用知道有个地下。
- 只停街铺好了的站（`LAID`）；只通了一站就没有车。两条线都停的站（百货大楼）右下角有「换二号线」。
- TA 在跟前就跟着下来、跟着上车。两台真手机牵着手的还是黑一下就到：两边的车没对过钟点。
- 在站里碰上要紧的事，或者在地图上点了别处，直接回街上。
- 报站、进站声、车厢里的动静走 `audio/metro_sound.gd`，`below.open` 接上，`below.shut` 出站时收掉。

## 两台手机一起过

不用服务器，同一个 Wi‑Fi（或者一台开热点）：标题「两个人过」，一台按「我来开城」，另一台会看见那座城，点一下进来。`net/rules_lan.gd`：找人用 UDP，规则那边走 TCP，开城的那台跑规则、存存档，另一台当自己连着服务器。一个人走开了，日子停着等；下回还是开城的那台接着开。

## 定下来的数

- 人比真人大三成。镜头：六岁离地 1 米、跟 3.4 米；二十岁 1.75 米、4.4 米。人往左让 0.38 米，不挡远处的地标。
- 上限：一屏 42 万面、700 次绘制，影子那一遍另算。二十岁、两个人并肩，十五个站位各转八个方向量的最多：院心朝东南 42 万面 591 次，傍晚朝南 681 次；三号楼门口 40 万 676 次，小卖部 39 万 623 次，楼东口 39 万 599 次，早点铺 36 万 615 次，胡同东口 36 万 586 次。影子另画 9 万到 24 万面。
- 省下来的：街坊镜头前头最多画四位、28 米外不画、12 米外不投影子；小东西的远近照 `town_kit.gd` 打 0.78 折；影子画到 30 米；人的网格许挪四个像素。
- 胡同 2.8 米宽够用：26 个点各转 24 个方向，镜头一次都没丢过人，最挤时拉近到平常的四成。晾着的布离镜头两米四以内自己变透（`town_cloth.gdshader`），不糊镜头。

## 改了跑什么

`tests/unit_roam.gd`：十二块里每个点、每处地点、每个车站、每个口子都走得到，过了口子落对了块、脸朝对了方向，铺好的灌水灌不出去、每处翻墙来回翻得过、远处看得见地标、两边同时改不打架、弱网里追得上。`tests/unit_citymap.gd`：地图和车站。`tests/unit_below.gd`：坐一回地铁。`tests/unit_box.gd`：规则在本机跑、第二台手机进来。`tests/two_lives.tscn -- --solo=qing --city --fast=6`：机器人在城里过一辈子。`tools/ci/walk_smoke.gd` 从打好的包里跑一遍，漏了文件在这里报。`tests/roam_tour.gd` 是安卓模拟器里走的那一圈：投胎、进城、换块、地图，帧率不作数。
