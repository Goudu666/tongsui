# 3D 场景：光、料、道具，新图怎么接

画风总纲在 [ART_DIRECTION.md](ART_DIRECTION.md)；这里写场景这一侧怎么做、为什么这么做。改之前先出图看，改完再出图看：`#127` 合进主线时检查全绿，画面却是一片白。

## 光

GL Compatibility **不转线性**。实测 `ALBEDO = vec3(0.5)` 出来就是 `#808080`，`source_color` 原样通过。所以颜色一律按 sRGB 原值相加，不要自己 `pow(2.2)`。

场景和人物守同一条约定，人站进屋里才不像贴上去的：

- 环境光 = 这个时段的**影色**；太阳 `LIGHT_COLOR / PI` = **主光色 − 影色**。
- 暗面 = 底色 × 影色；亮面 = 底色 × 主光色。两块之间是硬边，影子边上一条网点。
- 色调映射 LINEAR，引擎自带的雾、辉光、调色都不开：天色化远处在 `haze_at`，透光和调色在成片那一遍（下面「成片」）。
- 路灯、台灯是一圈一圈的亮块（`set_light.gdshaderinc` 的 `lamp_lit`）。几盏叠在一起取最亮的，不相加，不然中间全白。
- 灯挂得高过 4 米，`_add_lamp` 的末一个参数给 `HIGH_LAMP`。默认的衰减到 4 米就掉到 0.30 的硬边以下，地上只剩一圈网点，等于没开灯（12-22 以前街上和河对岸的路灯都是这样）。
- 路灯杆立在人身后（z -0.4 左右，灯臂伸到前头），别立在马路牙子上：杆子离镜头近，又粗又黑，正好挡在人脸上。
- 早晚灯和天光一起亮：傍晚 17:20 到 18:20 店里、家里、窗户陆续亮到四五成，天黑再开足；早上 7:00 到 7:50 陆续关（`stage3d._early`）。太阳和灯是两遍画、加在一起的，所以早上那阵太阳收一半、傍晚收两成，不然窗光照到的墙会冲成柠檬黄。
- 透明的玻璃（橱窗）料名要进 `NO_HULL`：描边的外壳是实心的墨色，隔着玻璃看进去会整块发黑。

各时段的颜色在 `stage3d.gd` 的 `DAY`、`NIGHT`、`OVERCAST`，由 `palette_at()` 插值。每张图的影子往哪个颜色偏，在 `SET_TINT` 里写一个。

有屋子的图太阳放低，光才够得到后墙：

| 表 | 用在 | 光 |
| --- | --- | --- |
| `SLANT_SETS` | 大半是屋里 | 很低，过一遍窗棂，照满大半面后墙；下午换到右边 |
| `CLASS_SETS` | 一半院子一半教室 | 低一点，外头的影子也长一点 |
| 都不写 | 街、公园、海边 | 随钟点升降 |

屋里要登记 `_dry(盒子)`：不下雨雪，窗棂的影子也只画在这种盒子里。剖面**两头的山墙用 `ns("料名")`**，这份料不投影子，不然头一间屋整个泡在墙影里。屋里的灯 `omni_range` 用 3.5 到 5，再大夜里就是一片平光。

### 太阳往哪走、亮暗差几倍（`look3d.gd`）

- `sun_dir`：早上从左、傍晚从右，低低地贴着墙扫；`OPEN` 里的图（河边、海边、公园、乡下）傍晚从人身后来。屋里的窗光下午换到另一边，但一直从前墙进来，不然窗棂的影子落不到后墙。
- `RATIO`：主次光比（key ratio，亮面比暗面亮几倍）。影色由它倒推，不再统一提亮。加一张图就加一行，没写的按街上算。
- `rim`：轮廓光，只照人，从太阳那一侧的背后来。人物着色器用 `backlight.gdshaderinc` 认背后的光：正脸不跟着亮，只在边上留一道。加人物着色器时，凡是写了 `light()` 的都要接它，不然脸会发黄。
- `rim_b`：夜里从另一边再勾一道，一冷一暖；游戏厅、天黑后的旱冰场是一粉一青（`Mood` 的 `duo`）。深色头发、裤子贴着黑墙，只勾一边还是糊的。取景、剧情镜头里两道都封顶，凑近了太亮黑头发会变白。
- 逆光和夜里有一盏很弱的补光（`fill`）只照人，保证脸看得清。

### 一张图、一个时刻自己的光

- 一张图：搭图时写 `heroes`（夜里主灯在哪，别的灯压到三成）、`sun_to`（自己的太阳方向）、`eye`（镜头高低远近差多少）。
- 一个时刻（剧情镜头）：`stage3d.moment` 写 `key / sun / rim / lamp / ratio`，叫一声 `_apply_time()`，演完清空再叫一声。

### 跟着歌走（`mood3d.gd`）

画面和配乐是一体的：五个年纪、六种有自己的歌的地方，各一套颜色。名字和歌单（`ui/song_book.gd`）一样，放哪首歌就用哪一套，先看地方（`PLACES`），再看年纪（`AGES`）。两边对不上 `unit_mood` 会红。
一张图里只有一段有自己的歌的（旱冰场放《灯管》），写在 `ZONES`：人走进那一段，歌换、颜色也换（`stage3d._walk_zone`）。

- 一套里写：白天、傍晚、夜里的主光和影、天的五个颜色、树叶、水、浓淡、光比、夜里远处的灯剩几成（`lone`）、霓虹亮不亮（`neon`）。
- 钟点还在：只把 `palette_at` 的颜色往这边偏（白天八成、傍晚六成、夜里七成半），亮度不动。河水、树叶、成片的冷暖跟着一起偏，少带一样就像贴了滤镜。
- 换图当场换；长大走五秒（`FADE`）。拍图工具开着 `Cine.steady`，当场换。
- 夜里一个画面一盏主灯：离镜头三米以内的灯照旧，七米半以外的剩 `lone` 那么多。中年的家、租的屋子（`pool` 不到 1）只留最近的一盏，圈也小一点。
- 霓虹（`set3d.tube_light / tube_text / tube_glow / tube_lamp`）只给青年那几年入夜的街，和游戏厅。`tube_lamp` 是把已有的那盏灯换个颜色，不另外加灯。
- 前景（`set3d.bough`，哪张图放在哪写在 `BOUGHS`）：画面顶上探进来一枝暗的，头顶外头还有一棵只投影子的。别的脚本接管镜头时自动收起，树影留着。
- 副歌进来（`stage3d.swell`，`audio/main_observer.gd` 每帧写）：人的边光、灯晕、霓虹亮一点，踩着头一拍起，半小节涨满，出了副歌一小节落回去。只听歌单里写好的段落，不看音量。
- 新写一首地方的歌：歌单里写 `place`，这里 `PLACES` 加一行、`TONES` 配一套。

### 成片（`post3d.gdshader` + `look3d.gd`）

一天每个时段一套数：冷暖对着来（split toning）、透光（bloom，`glow_far.gdshader` 从十六分之一的小图漫出来）、太阳那一角染一层（light wash）、反差、四角压暗。改颜色先改 `DAY / NIGHT / RAIN` 三张表，别去动着色器。

还有一层收光（pool）：以两个人当中为心，近处亮一点、暖一点，越远越暗、越冷。白天的屋子窗光把一面墙照得一样亮，不收就没有主角。收几成在 `Look.pool_for`（白天的屋里最多，傍晚和夜里自己有明暗就少收，屋外只有两成），心的位置每帧由 `stage3d._between` 给。

### 人和背景分得开

人背后半米垫着一层薄气（空气透视，`veil.gdshader`，`stage3d._sync_veil`）：只提后头的明度，不碰人，深色的头发、校服站在深色的墙跟前也认得出边。颜色是当时的天光，宽到看不出边；一浓就成了打在身后的一盏灯，别过三成。童年的衣服本来就亮，减半。拍照、剧情镜头绕开正面时不画。

量法：`scene3d.gd --film=1 --masks` 拍，`tools/shots/edges.py 改前 改后` 比。12-24 拿 16 张随机截图量，轮廓糊在背景里的从 25% 降到 21%，线是 15%，还没到。

### 视线余量

一个人走，往哪边走哪边就多留一截；对门在三米多以内，镜头对着两个人当中（`world_view.ahead_of`）。新方向走满半秒才换，左右挪两步镜头不晃。

### 站定了推近，走起来退开

平时镜头多近只由 `world_view._push` 一个数管（1 是整幅）。走着是整幅，看得见路；两个人挨着站定 2.2 秒，慢慢推到 1.36 倍；一个人站着只推到 1.16 倍，还得看得见往哪儿去；牵着走是 1.24 倍。一走就退回去，退比推快。推近时脚底下那截收得更快（`PUSH_FOOT`），路沿让出来，头顶多一点天。进了取景模式从整幅算起。规则在 `push_for`，改数只改那几个 `PUSH_*`。

### 墙缝不摆在当中

剖开的图上，两间屋当中立着一道墙的切面。点到墙上的，人停在旁边（`off_seam`）；站定以后镜头再往他在的那间屋里挪（`seam_shift`），把切面推到画面边上。走着穿墙的时候不挪，免得来回甩。新添剖开的图，要把名字写进 `SEAMED`。

### 画面要有歇眼的地方

画面分成 9 × 16 格，几乎没有线条的格子占几成，叫留白，及格是两成。最占线的是脚底下那三分之一：方砖缝、路沿、砖基。所以：

- 大片的地、瓦顶、砖墙只留淡淡的影子，东一块西一块才看得出一格一格（`surface.gdshader`、`indoor.gdshader` 里的 `show`）。
- 人前头朝着镜头的面（路沿、楼板断面、墙基）只要一块颜色（`sill`）。
- 树冠靠大块的亮暗说话，一片片叶子的花收着点（`foliage.gdshader`）。
- 描边分轻重（`hull.gdshader`）：人这一层是浓墨，往后退到两米多就只剩两成。背景和人勾得一样重，人就埋进去了。
- 棚顶底下的锈、墙上掉的皮压着反差（`surface.gdshader`），看得出是老地方就行。

随手抽一批站位来拍，加 `--as-played`：照玩的时候的样子，停在墙缝旁边、镜头像站定了一会儿那样推近。

### 天边别断

取景时镜头会转到边上，看过了搭的景。城里的图，天边有一排远楼接着，夜里零星几扇窗亮着（`ink_sky.gdshader` 的 `town`）；海边、乡下、公园这些写在 `stage3d.gd` 的 `WILD` 里，天边是空的。新图天边不该有楼，就把名字加进去。云底在地平线以下的不画，不然被齐齐切成一条横线。

### 别挡着人

- 镜头这一侧的东西（公交车近处的杆子、椅背）人走过时从前头扫过去是对的，站定了还挡着就让开：`bus3d._clear_view`。新图要在近处放东西，照它做，单独成一件，别并进大网格。
- 街坊给站定的人让出 1.5 米（`folks.gd`）；一进图人已经站在那儿，街坊一开始就在让好的位置。
- 柱子、桁架别压着招牌上的字，也别立在行动点正后头。

### 光柱

`set3d.beam(从哪, 到哪, 宽, 什么时候)` 一道斜光，`glow_spot` 一团光。时候有四种：`day` 窗光、`dusk` 落日、`lamp` 夜里的灯，`neon` 霓虹。叠加的一片板，不吃灯、不投影，一张图三五道就够。

### 夜里的光斑、灯箱、湿地上的倒影（`glow3d.gd`）

`Glow` 把一堆朝镜头的板并成一个网格，加在画面上，一批只画一次，不占那八盏灯的名额：`soft` 灯边上散开的一团，`disc` 远处虚成圆的灯，`beam` 往下的一束，`panel` 整块自己亮的（橱窗、灯箱、屋里的后墙），`pool` 从门口拖到马路牙子的一道。`mesh(day)` 说白天留几成。

- 要一间屋子看着是亮的，别加大灯的能量（墙会冲白，影子也没了）：后墙前头铺一层 `panel`，屋子当中再隔一两层淡的，像屋里的空气是暖的。购物中心的大厅、写字楼的大堂、3 号楼的楼道都这么做，白天留四到八成。
- 夜里要灯箱亮，先让墙暗下去。用 `VisualInstance3D.layers` 加灯的 `light_cull_mask` 把墙从近处那几盏灯里摘出去（`cinema3d` 的 `DIM_LAYER`）。
- 发光的牌子别用高 `emit` 顶，字会糊成一片白：底板 0.5 上下，字自己亮，边上一圈 `soft`。
- 远处的城：三层楼，近的矮而深、远的高而淡，栋和栋之间留缝；人跟前的房子压到三米五以下，城才拔得起来。样子看 `away3d._skyline`。
- 会走的车流：搭一段，隔 `period` 米重一遍，`position.x = fposmod(t * 速度, period)`，两个节点就是一条不断的街。

## 地方记得他们（`traces3d.gd`）

两个人一起做过的事，在那个地方留一点痕迹，几十年都在。账在服务端：搭伴做成一件事，`world.ts` 的 `worldTrace` 往 `LifeState.traces[行动 id]` 里记一笔当时的年纪，一年一笔、最多十六笔（满了丢中间的）；那条长卷带着 `act`，客户端当场就添上，不等下一份快照。

| 在哪 | 什么事 | 留下什么 |
| --- | --- | --- |
| 街上 3 号楼门框 | `play_alley`、`chess`（十八岁以前） | 一年一道身高线，左边青的是他，右边梅的是她 |
| 8 路车后窗底下 | `bus_round` | 刻的「正」字，一年一笔 |
| 8 路车后窗（冬天） | 有人去过外地（`left_city`、`uni_away`） | 雾气里按的一只手 |
| 电影院售票处边上 | `film` | 成对的票根 |
| 旱冰场栏杆 | `skate` | 两双鞋，鞋带系在一起 |
| 商场门口的柱子 | `window_shop` | 大头贴 |

添一处：`put` 里给那张图加一行，写一个用 `bx / bc / _label` 搭的函数，不加灯、不投影。只画东西，不写句子。看样子用 `scene3d.gd` 的镜头清单写 `"life": {"traces": {"film": [19, 20]}}`。

## 镜头

- 移轴镜头：`LIFT` 0.5、`DIST` 6.5。镜头低、近，天和远处才露得出来（原来 1.55 和 10，满屏是墙和地）。高、远、左右偏随便变，人走的那条线和 2D 的字始终对得上。
- 搭景时记住：深度 z 处，画面顶边在离地约 2.05 + 0.34 ×（6.5 − z）米。街面房子不过四米，天就露得出来；要高楼就让它退到后头去。
- 视线都往画面正中远处收。人身后留一条看得到头的路（胡同、桥、走廊），尽头亮一点，画面就有深度。`street3d._lane` 是样子。
- `cine3d.gd` 让这台镜头自己会动：头一回进图滑进来、走路时让一点、主线和关口弹卡时身后的背景慢慢压过来（`cine.beat()`）。出图的工具要把 `Cine.steady` 打开。
- 要真换角度，用 `stage3d.lens`（拍照的 `photo_rig3d.gd`，剧情镜头的 `director3d.gd`，见 [CINEMA.md](CINEMA.md)）。

## 料和描边

`bx / bc / cyl / tube("料名", …)` 往批次里加东西，`_commit(self)` 收成一种料一个网格。描边是把东西胀大一圈只画背面，同一批自动带上；墙、地（贴地的平板也算）、玻璃、4.2 米以外的不描。透明的料要写进 `NO_HULL`，不然描边那层会从后头把它糊黑。

### 细纹

12-23 起每一块颜色里头都是真料子：砖有缝有缺角，灰墙有抹痕、裂纹、掉皮，木头有木纹，漆面有划痕，边角磨亮，墙根返潮。光还是照到和没照到两块、硬边，细纹只在每一块里头出深浅，不加第三档灰。

- 全部细纹是一张八层的贴图 `client/art3d/grain/grain.png`（砖、抹灰、石、柏油、木、漆、脏、帆布，每层 512），`python3 tools/art/build_grain.py` 生成。它是 `surface`、`indoor`、`vapor` 三份着色器的**默认贴图**，一共 11 MB，不加面、不加材质。取法在 `grain.gdshaderinc` 的 `grain_at(面上的米数, 一格多少米, 哪层)`。
- 派生的图写了 `_init()` 就要先 `super()`，默认贴图是在 `set3d.gd` 的 `_init()` 里挂的，漏了整张图发白。
- `bx` 出来的盒子，每个面的 UV 是 4 到 5，着色器拿它算离边多远，画倒角的亮边。自己写网格时 UV 别落进这个范围。
- 大块的印子（锈、掉皮）用脏那层 17 米一格的一档压一压，不然每隔四米同一块印子又来一次。
- 远处的墙和树往天色里化（`set_light.gdshaderinc` 的 `haze_at`，z = -9 起，-44 到头），前后才拉得开。

### 落地的影

东西挨着地的那一圈发暗（`contact.gdshader`）是搭图时自己出的：`bx`、`cyl`、`prop` 都会登记脚印，`_commit` 收成一张网格。高出地面 6 厘米以上的不算；要手动加一处就往 `_touch` 里推一行。

### 路沿和剖面

露天的图，走道前头用 `kerb_road(x0, x1, ZF)` 铺路沿石和柏油路；剖开的屋子底下用 `slab_cut(x0, x1, ZF)`，一层楼板，再往下是暗的。两样挨着放不会漏天。

## 远处的人

`place3d.gd` 的 `person(哪种人, 脚底, 身高, 衣服颜色, 从多高往上露, 朝哪边)`、`bystander()`、`crowd()` 都是贴片，图是 `client/art3d/crowd/crowd.png`（夏天、冬天另有 `crowd_summer.png`、`crowd_winter.png`，换季时换）：九个街坊的新模型拍的 32 格，站着、背影、坐着吃饭看书、侧着坐车。一个人两个三角形，吃场景的光，也投影子。街坊的模型或衣服改了就重拍：`tools/shots/crowd_atlas.gd`，命令在文件开头。别再拿盒子和球搭没有脸的人。

## 招牌

写完字跑一遍 `godot --headless --path client -s res://../tools/shots/sign_check.gd`（十几秒，查全部 29 张图），字比板子宽、比板子高、飘在空里都会报。楼顶的单个大字、玻璃上贴的字没有板子，报出来不用管。

## 地上的零碎

平地上什么都没有就是一块色板。`set3d.gd` 里有四样，都用自己的随机数 `_deco`（先给它一个种子），加一处不会把别处摆好的东西挪了：

| 函数 | 画什么 |
| --- | --- |
| `_tufts(x0, x1, z0, z1, n)` | 草丛，颜色跟着季节，和脚下的草地吃一样的光 |
| `_patch(at, rx, rz, 颜色)` | 贴地的一块不规则的色：土坑、水洼、脚印、长到路上的草 |
| `_ribbon(点, 宽, 颜色)` | 贴地的一条，两头收尖：车辙、沙纹、水线 |
| `_boulder(at, 半径, 侧面, 顶面, 贴地一圈)` | 有棱有面的石头，自带描边 |

贴地的高出地面 2 到 6 毫米就够，两层叠着再错开 4 毫米。写法看 `village3d.gd` 的 `_country_road()`、`seaside3d.gd` 的 `_beach()`。

只有某几季才有的道具走 `_props_in(季节, [[名字, 位置, 朝向, 大小], …], 脚印)`，在 `set_season` 之前调。花盆、开着的花、长着叶子的都要分季，不然雪地里开着花。

## 道具

家具和小件在 Blender 里用脚本做，一件一个函数，不手工摆弄模型文件：

```bash
pip install bpy                                             # 和系统 Python 同一个大版本
python3 tools/art/build_props.py                            # 写 tools/art/out/props.json
godot --headless --path client -s ../tools/art/pack_props.gd   # 装成 client/art3d/props/props.res；另一个库加 -- --in=… --out=res://…
xvfb-run -a godot --path client --rendering-driver opengl3 --resolution 1920x1080 \
  -s ../tools/shots/props3d.gd -- --out=/tmp/props          # 全部道具的样张
```

摆的时候在 `_begin()` 和 `_commit()` 之间写：

```gdscript
prop("sofa", Vector3(3.2, 0.0, -2.2))            # 名字、落地的正中
prop("bicycle", Vector3(8.0, 0.0, -1.1), 0.05)   # 再给绕 Y 转多少弧度
prop("aircon", Vector3(2.7, 2.9, ZB))            # 挂墙上的：给贴墙那面的正中
prop("stool", at, 0.0, 0.9)                      # 最后一个是放大几倍
```

一批里摆多少件都只多画两次。正面朝镜头（+Z）。人走的线是 Z = 0，道具放在 −0.7 以后，别挡人。

| 类 | 名字 |
| --- | --- |
| 客厅 | `sofa` `sofa_old` `coffee_table` `tv_stand` `tv_old` `floor_lamp` `rug` `bookshelf` `shoe_rack` `coat_hooks`* `wall_frames`* `wall_clock`* `aircon`* `curtain_l`* `curtain_warm`* `curtain_mint`* `kid_toys` |
| 植物 | `monstera` `snake_plant` `pothos` `pots_row` `pot_flower` `bloom_pink` `bloom_gold` `bloom_white` `bloom_violet` |
| 夜市 | `cart_skewers`（烤串） `cart_noodles`（炒粉） `cart_fruit`（切水果） `cart_tea`（奶茶）：宽 1.7 米的摊车，招牌的字在场景里写 |
| 菜摊 | `tray_tomato` `tray_cucumber` `tray_corn` `tray_eggplant` `tray_orange` `tray_greens` `tray_pepper` `tray_potato`（一屉宽 0.62 米，往镜头斜） `basket_apple` `basket_scallion` `cabbage_table` `cabbage_pile` |
| 小摊和铺面 | `jianbing_top` `skewer_top` `tanghulu_pole`（摆在大学门口的推车上） `drum_set` `tea_cabinet`（茶社） `parcel_shelf`（邮局） `coach_bus`（长途大巴，长 6.4 米） |
| 医院 | `jinqi`（竖锦旗） `jinqi_wide`（横的，字在场景里写） `health_posters`（三张一排） |
| 门口和车 | `planter_long`（长花槽） `miandi`（黄面的，长 3.2 米，八九十年代用） |
| 冬天 | `snowman` `snow_heap`（插着铁锨） `snow_bank`（靠着扫帚） `coal_stack`（蜂窝煤） `pots_winter` `ice_sled` |
| 远处 | `poplar` `poplar_gold` `poplar_bare` `poplar_nest` `far_house`：面数压得低，只摆在 z -15 以外 |
| 厨房、洗衣 | `fridge` `fridge_old` `washer` `rack_dishes` `wall_kitchen`* `stockpot` `gas_bottle` `laundry_rack` `bucket_mop` `water_heater`* |
| 出租屋 | `clothes_rack` `suitcase` `boxes` `guitar` `noodle_boxes` `poster_a`* `poster_b`* `fairy_lights`* `fan_stand` `desk_stuff` |
| 医院 | `hospital_bed` `iv_stand` `wheelchair` `vending` `water_cooler` `med_cart` `notice_board`* `ward_monitor`* `flowers_table` |
| 街上、楼道 | `bicycle` `scooter` `trike` `crates` `cat_sit` `cat_sleep` `stool` `chess_table` `bird_cage`† `trash_bins` `aircon_out` |
| 顶上 | `pendant`† `fan_ceiling`† |

\* 挂墙上，原点在贴墙那面。† 原点在顶上，往下挂。

加一件：在 `build_props.py` 写一个 `@prop` 函数，跑上面三条，把 `props.res` 一起提交。要动样子也改脚本，别改 `.res`。几条线同时加道具，就各写各的脚本、各装各的 `.res`，在 `set3d.gd` 的 `PROP_LIBS` 里加一行路径。

## 新开一张图

1. 新文件 `client/scripts/world3d/<id>3d.gd`，`extends "res://scripts/world3d/set3d.gd"`，照 `newhome3d.gd` 的 `build()` 写。
2. `stage3d.gd`：`BUILDERS` 加一行（路径字符串，懒加载）；`SET_TINT` 加主色；有屋子的写进 `SLANT_SETS` 或 `CLASS_SETS`。
3. 一个物体最多吃 8 盏灯；`_dry` 的盒子最多 8 个。
4. 道具按 x 每 9 米合成一个网格（`PROP_SPAN`），镜头外的整段不画。一件道具跨两段也没关系，跟着落脚点走。地里的花（`bloom_*`）冬天自己收起来，不用分季摆。小叶子、小花的段数在 `props_kit.leaf` 和 `_petals` 里按大小定，新做的植物用这两个，别自己写密的。
5. 早上、傍晚、夜里各出一张：`tools/shots/scene3d.gd -- --scene=<id> --out=/tmp/x`。夜里那张沿着整条街走一遍，人站到哪儿都得看得见脸：两盏灯之间黑成一团的，补一根 `_pole_bulb(…, HIGH_LAMP)` 或 `_street_lamp`。
6. 改了着色器，推之前跑 `node tools/check-shaders.mjs`（`smoothstep` 的两头不许写反）和 `bash tools/ci/shader_check.sh`。

### 远处是真山的图

墙外、窗外要看得很远的图（长城 `greatwall3d.gd`、雪乡 `snowtown3d.gd`），底子是 `vista3d.gd`：

- `hills("<名字>")` 读一片烘好的山。山脊、城墙、树写在 `tools/art/build_vista.gd` 的 `PLACES`，改了重烘：`godot --headless --path client -s ../tools/art/build_vista.gd -- --only=<名字>`，一片山六七万面、一兆，画一次。村子躺在谷底的加 `valley`，不长树的地方写 `bare`，松林写 `"tree": "pine"`。平时的镜头抬头只看得到地平线上头 0.12 的坡，所以山不用高，要往远了铺。
- `cloud_sea(高, 左, 右, 近, 远, 列, 行)` 铺一层云海：顶点照噪声鼓成一团团，按深度化进山里。
- 山和云不吃灯、不收影子，颜色在 `air()` 里从天上抄：换钟点、换天气、拍照借天光都跟着变。四季的山色在 `HILLS`。
- 厚雪（`snowtown3d.gd` 的 `_cap`）：一整块往外探、边上抹圆的雪，盖屋顶、柴垛、篱笆桩都是它，只在冬天挂出来。火堆是 `flame.gdshader`，三片朝着镜头的方片。

### 照得出倒影的水

临水的风景（放灯的河湾 `lantern3d.gd`、花堤 `blossom3d.gd`），底子是 `shore3d.gd`（接在 `vista3d.gd` 上）：

- 倒影是真搭出来的：`reflect(节点)` 把岸上的东西在水面底下翻过来再摆一份，`still_water()` 那层水把屏幕上的这一份揉皱、压暗，再加月光的碎亮。要照影子的东西先归进一个节点再 `reflect`，料是共用的，只多几次绘制。
- `float_lamps(多少盏, 左, 右, 近, 远, 大小)` 一河的灯：三个 MultiMesh（灯、倒影、水面上那圈光），在着色器里漂和晃，脚本不动。天没黑不出来。
- `willow(位置, 大小, 往哪歪)` 垂柳，四季换叶色，冬天剩枝子。
- 花堤的树、花、落花都是 MultiMesh：`_tree_kit` 出一棵树的四件（枝干、春花、夏秋的叶、冬梅），`_grove` 摆一丛，换季只开关哪一件；一垄垄的花是一株一张方片（`flower_field.gdshader`），颜色和种类在 `SEASONS`。
- 拍底图时（`parked`）对岸、倒影、灯都收起来，水换成一层平色，不然一片一片对不上。

## 标题页、雨天、剖开的屋子

- 标题页（`title3d.gd` + `roof3d.gd`）和游戏里是同一份光：颜色取 `Stage3D.palette_at(分钟, 夜, 阴)`，天是 `ink_sky`，水是 `river_water`。落日画在人背后，照人的光从左前方来。对岸的城用平涂的 `far0`、`far1`、`far2`（楼身）、`fars*`（背光那面）、`farw*`（亮着的窗），一排比一排贴近天边色，由 `set_sky` 按天色上色。天色跟着《同岁》走：开头是天没亮，第 24 秒掀开的那一下太阳出来（`RISE_AT`、`hear`）。改了标题页要重拍静帧：`keyart3d.gd --only=title`，再跑 `python3 tools/art/keyart.py <目录>`（拍了哪几张就只换哪几张）。换了人物、发型、随身的东西，标题页和七章小画都要重拍；每张里两个人是什么脸写在 `SHOTS` 的 `face`，不写是浅笑。
- 雨天的水洼在 `surface.gdshader`：只长在露天、朝上的平地，映 `sky_tint`。夜里灯在湿地上拖一条断断续续的倒影（`set_shade.gdshaderinc`，走 `SPECULAR_LIGHT`，不乘底色）。阴天的七个颜色在 `Stage3D.OVERCAST`。阴天、下雨下雪的白天，屋里（`SLANT_SETS`）早早开了灯：灯暖、窗外冷，光比也留到 2.5，不然一屋子一个灰。
- 两间剖开的屋子中间有一道墙的切面：点到那儿，人停在旁边（`world_view.off_seam`）。
- 剖开一面的屋子（教室、广播站），楼板、二层外墙、左山墙要用 `ns()` 的料，不然太阳全挡在外头，屋里一天到晚是影子。

## 手机上

一屏最重的是人：一个新人物八万面，街上站着四五个。下面的数都是在软件渲染器上数出来的（哪台机器上数都一样），帧率要到真手机上才知道，还没量过。

| 手机档，早上十点 | 街景 | 早市 | 老楼 |
| --- | --- | --- | --- |
| 一屏三角形 | 39 万 → 30 万 | 44 万 → 35 万 | 33 万 → 24 万 |
| 一屏绘制次数 | 705 → 250 | 419 → 307 | 617 → 374 |
| 显卡每帧蒙皮的点 | 31 万 → 8.5 万 | 39 万 → 12 万 | 30 万 → 8.5 万 |
| 贴图显存 | 140 → 110 MB | 149 → 127 MB | 167 → 133 MB |
| 网格显存 | 99 → 63 MB | 116 → 76 MB | 124 → 77 MB |

箭头左边是 12-23 重新打包以前。改动人物、场景以后跑一遍 `tools/shots/budget3d.gd`，有一项过了预算退出码就是 1：

```bash
xvfb-run -a godot --path client --audio-driver Dummy --rendering-driver opengl3 --resolution 1920x1080 \
  -s ../tools/shots/budget3d.gd -- --phone --scene=street,market   # 不写 --scene 就 29 张全量
```

- **蒙皮和表情键按整张网格算钱。** GL Compatibility 在显卡上先把骨头和表情键算进一份新顶点（transform feedback），每一帧、每个人、整份顶点都算，画省面的那一级也一样；每个不为零的表情键再加一整遍。所以光靠自动减面省不下来，顶点得真少。
- **人物网格导入时打包**（`client/import/person.gd` → `pack_person.gd`，摊开在 `person_pack.gd`）：一份台上用的（只留远看要的顶点），一份近看的（主角才有，头在屏幕上高过一百像素才摊开，`figure3d.gd` 的 `sharpen`）。点先排好队，台上那份正好是近看那份的开头一截，近看的只存剩下的，一个点不丢（12-24 起，九十套衣服省下十几 MB）。没用上的表情键、切线去掉，整块压成 zstd。十九个人在安装包里从 100 MB 变成 31 MB。zstd 压到 19 级（`project.godot` 的 `compression/formats/zstd/compression_level`，12-24 起）：只慢在导入那一回，解开一样快，比默认的 3 级再小一成八。改这个数以后要删掉 `.godot/imported` 里的人物重新导入。
- **新添的人物 `.glb` 要在 `.glb.import` 里写 `import_script/path="res://import/person.gd"`**，照抄旁边那几个就行。漏了也能跑，只是又大又慢。
- **嘴里那张网格**（口腔、牙，十几个表情键）离得远、嘴又闭着的时候不画。
- **自动减面**：导入时每张网格都带几级省面的，`Stage3D.lod_px()` 管什么时候换：轮廓最多挪几个像素（电脑 2，手机 6；相机从 10 米挪到 6.5 米以后，手机上原来的 4 省得不够，早市回到了 47 万面）。放大了比，人和景都看不出来。脸上的零件另加 `lod_bias`，不跟着省。
- **稳帧**（`pace3d.gd`，只算不碰引擎，单测 `unit_pace`）：3D 开着就三秒一段一直量。
  1. 掉帧超过四分之一，先锁到慢的那一挡（60 Hz 的屏是 60 / 30，90 是 45 / 30，120 是 60 / 40，都能整除刷新率）。稳稳的 30 帧比 38 到 60 之间乱跳看着顺，画质一点不掉。
  2. 锁了还撑不住，画质一级一级降（`Stage3D.RUNGS`，先少画像素，再放宽减面、影子）。
  3. 降到底平均一帧还要 70 毫秒，才退回 2D。装了新版本或菜单里重选一次就重试。
  4. 稳了一分钟往回试一级，不成就退回去、下回等的时间翻倍，不来回跳。
- **人物模型在后台读**：手机上进一张图先把那儿的街坊排进队（`Figure3D.warm`，名单从 `folks.gd` 的 `who_at` 来），一条自己的线程一个一个读，读好一个露一个，主线程不等；标题页同样先读好再搭。带上季节就连那一季的衣服一起读。最近用过的人留九个（`KEEP_FOLK`），再多就放掉。读模型的那段（`figure3d.gd` 的 `_read`）跑在后台，里头不许写静态变量。
  - 别改回 `WorkerThreadPool`：在池子里再 `load()` 会占着位子等池子，几个人一起读就互相等死，退出游戏时还会崩（12-23 撞过）。主线程要等后台，一律走 `_land`：后台问网格要数据得靠主线程清渲染命令，干等也会死。
  - 网页版没有线程：`Thread.start()` 起不来，`is_alive()` 却一直是真，`_land` 会原地转圈（12-23 起网页版点「一个人过」就卡死，隔了大半天才发现）。所以 `warm` 先看 `OS.has_feature("threads")`，没有就当场读完。往后哪儿要开线程都得留这条路，`web/smoke.mjs` 在 CI 里真开浏览器点进去看着。
- **街坊的衣服早一级省面**（`look.thrift`，只在手机上）。主角晚一级省（`lod_bias` 1.5），再早大衣扣子就没了。最挤的早市五个人同框 41 万面，是眼下最重的一屏。
- **影子也算面**：一样东西投影就要多画一遍。一筐一筐堆着的（`set3d.gd` 的 `LUMPS`）拿一只方盒子替它投，树冠用粗一档的芯替，z 在 -7 以外的不投，柜台、货架里的小件用 `ns()` 不投。
- **安卓模拟器走一圈**（`.github/workflows/android_device.yml`，碰了 3D 着色器或这几个文件的 PR 会跑，平时手动点）：真装安装包，走六张图，切后台二十秒再回来，中途换系统主题色、开粗体字、调大字号，看游戏还在不在、有没有脚本和着色器报错、屏上是不是真有画面、内存最高多少。截图也打进日志一份，`python3 tools/ci/tour_shots.py 日志 输出目录` 取出来看。模拟器没有真显卡，那里的帧率不作数。
- **发热和省电**（`heat3d.gd`）：每 11 秒问一次安卓的热余量（`PowerManager.getThermalHeadroom`，安卓 11 起），烫了锁慢挡，很烫隔半分钟降一级画质，凉下来才往回试。系统开了省电也锁慢挡。
- 定下来的挡位记在 `user://video.cfg`，下回开机接着用；改了分级把 `Stage3D.TUNE` 加一，老记录作废重量。只有手机锁帧，电脑和网页不锁。
- **界面的纸和牌子一次画完**：`paper.gd` 把一张纸的影子、纸面、墨线合成一个网格（`Cut`），一样大小的只算一回。引擎的 `draw_polygon`、`draw_polyline` 是一条命令一次绘制，原来一张纸六次。自己画东西尽量走 `Paper`。镜头外头的点位和门牌不画（`world_view.gd` 的 `seen_rect`）。
- **贴图**：人物的衣服、皮肤、明暗、眼线用 Basis Universal 存（导入设置 `compress/mode=4`）：包里只放一份小的，到机器上再转成显卡认得的格式（电脑 BPTC，手机 ASTC）。直接存显存格式的话安装包里压不动，光这几样就要 150 MB。虹膜最大 512。2D 的图用有损 WebP（`compress/mode=1`，质量 0.8），放大两倍对着看不出差别；新图第一次导入 Godot 默认写成无损，要改成这两个数再连 `.import` 一起交，`server/test/arch.test.mjs` 第 10 条会查。一张图的场景自己控制在 40 万面、60 MB 贴图以内。
- `res://art/` 里整屏的图不许 `const X := preload(...)`：脚本一载入就占着显存，整局不放。产房和门板那六张就这么白占了近五十兆（12-24 改成进场才 `load`，`arch.test.mjs` 看着）。
- 数哪些贴图最大：`tools/shots/scene3d.gd -- --scene=street --lod=4 --tex`。

## 会动的小东西

`critters3d.gd`，搭图的时候用这几个函数摆，不用自己写 `tick`：

- `sparrows(位置, 几只, 散多开)`：在地上蹦、啄，人走近一米就飞，走开一阵再落回来。夜里和下雨不出来。
- `butterflies(位置, 几只, 飞多宽)`：春夏的白天才有，摆在花边上。
- `fireflies(位置, 几只, 飞多宽)`：夏天夜里、不下雨才亮，一群只画一次。
- `steam(位置, 飘多高, 多浓)`、`vapor(位置, 宽, 高, 颜色, 多浓, 一秒升几米)`：锅、蒸笼上的热气，锅炉的白烟。一处一片板，丝在 `vapor.gdshader` 里自己往上飘，不用写 `tick`。

- `pigeons(圈心, 几只, 半径)`、`gulls(…)`：天上盘着的鸽群、海鸥，白天、不下雨才有。放在 z = -13 往后，那么深的地方看得见的天大概在 y 4 到 5.5（老楼楼顶另加 4.6）。
- `dragonflies(位置, 几只, 飞多宽)`：夏天白天，摆在水边。
- `sand_kite(位置, 花色, 线牵到哪儿)`：春天白天的沙燕风筝。线的那头要落在栏杆、长椅这类看得见的东西上，不要停在半空。
- `traffic(路面当中, 几辆, 路的半截长, 是不是老式的)`：远处路上的车，夜里有车灯和亮着的车窗。对岸缩着做的，车也跟着缩（新家缩一半）。
- `fireworks(炸开的高处, 几个炮位, 左右散多开)`：冬天夜里远处的烟花，一批只画一次。远近用节点的 `scale` 调。
- `beacon(灯的位置, 光有多长)`：灯塔夜里转着的光。

镜头十米以外的不动（天上的、远处的除外，见 `FAR_KINDS`）。行为的单测是 `client/tests/unit_critters.gd`。
