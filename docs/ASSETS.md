# 外来的画面素材

仓库是公开的，只收 **CC0**（可以改、可以商用、不用署名）的东西，字体例外，收 OFL 的。加一件就在这儿加一行，写清从哪来、什么许可、变成了仓库里的哪个文件。

声音的来源另外记在 [`tools/audio/recordings/README.md`](../tools/audio/recordings/README.md) 和 [`tools/audio/songs/README.md`](../tools/audio/songs/README.md)；人体底模的许可在 [`tools/art/human/LICENSE.md`](../tools/art/human/LICENSE.md)。

## Poly Haven（全部 CC0，<https://polyhaven.com/license>）

原件不进仓库。两个脚本自己去下，放在 `~/.cache/tongsui-scans`。要能连上 `api.polyhaven.com` 和 `dl.polyhaven.org`。

### 材质 → `client/art3d/grain/grain.png`（`tools/art/build_grain.py`）

只取明暗的起伏，颜色还是各张图自己的。

| 哪一层 | 编号 |
| --- | --- |
| 砖 | [red_brick_03](https://polyhaven.com/a/red_brick_03) |
| 抹灰 | [painted_plaster_wall](https://polyhaven.com/a/painted_plaster_wall) |
| 掉皮的豁口（只取形状） | [damaged_plaster](https://polyhaven.com/a/damaged_plaster) |
| 石、水泥 | [concrete_floor_worn_001](https://polyhaven.com/a/concrete_floor_worn_001) |
| 柏油 | [asphalt_04](https://polyhaven.com/a/asphalt_04) |
| 木头 | [wood_table_worn](https://polyhaven.com/a/wood_table_worn) |
| 漆面 | [green_metal_rust](https://polyhaven.com/a/green_metal_rust) |
| 帆布 | [rough_linen](https://polyhaven.com/a/rough_linen) |

第八层（脏）还是算出来的。

### 模型 → `client/art3d/props/scans.res`（`tools/art/build_scans.py`）

减面、收成几块平涂的颜色，不带贴图。

| 道具名 | 编号 |
| --- | --- |
| `car_cover` | [covered_car](https://polyhaven.com/a/covered_car) |
| `payphone` | [korean_public_payphone_01](https://polyhaven.com/a/korean_public_payphone_01) |
| `chair_plastic` | [plastic_monobloc_chair_01](https://polyhaven.com/a/plastic_monobloc_chair_01) |
| `chair_plastic_red` | [plastic_monobloc_chair_01](https://polyhaven.com/a/plastic_monobloc_chair_01) |
| `boombox` | [boombox](https://polyhaven.com/a/boombox) |
| `hand_truck` | [hand_truck](https://polyhaven.com/a/hand_truck) |
| `bench_park` | [painted_wooden_bench](https://polyhaven.com/a/painted_wooden_bench) |
| `cash_register` | [CashRegister_01](https://polyhaven.com/a/CashRegister_01) |
| `barber_chair` | [BarberShopChair_01](https://polyhaven.com/a/BarberShopChair_01) |
| `wet_sign` | [WetFloorSign_01](https://polyhaven.com/a/WetFloorSign_01) |
| `cat_stone` | [concrete_cat_statue](https://polyhaven.com/a/concrete_cat_statue) |
| `watering_can` | [watering_can_metal_01](https://polyhaven.com/a/watering_can_metal_01) |
| `thermos_old` | [modified_thermos](https://polyhaven.com/a/modified_thermos) |
| `bin_metal` | [metal_trash_can](https://polyhaven.com/a/metal_trash_can) |
| `tyre` | [old_tyre](https://polyhaven.com/a/old_tyre) |
| `football_old` | [dirty_football](https://polyhaven.com/a/dirty_football) |
| `tv_color` | [television_02](https://polyhaven.com/a/television_02) |
| `suitcase_old` | [vintage_suitcase](https://polyhaven.com/a/vintage_suitcase) |
| `suitcase_tan` | [vintage_suitcase](https://polyhaven.com/a/vintage_suitcase) |
| `vase_old` | [antique_ceramic_vase_01](https://polyhaven.com/a/antique_ceramic_vase_01) |
| `armchair_old` | [chinese_armchair](https://polyhaven.com/a/chinese_armchair) |
| `drum_stool` | [chinese_stool](https://polyhaven.com/a/chinese_stool) |
| `lifebuoy` | [lifebuoy](https://polyhaven.com/a/lifebuoy) |
| `elephant_stone` | [carved_wooden_elephant](https://polyhaven.com/a/carved_wooden_elephant)（巴掌大的木雕，放大十五倍当石像） |
| `barrel_stove` | [barrel_stove](https://polyhaven.com/a/barrel_stove) |
| `tea_table_old` | [chinese_tea_table](https://polyhaven.com/a/chinese_tea_table) |
| `duck_toy` | [rubber_duck_toy](https://polyhaven.com/a/rubber_duck_toy) |
| `microscope` | [vintage_microscope](https://polyhaven.com/a/vintage_microscope) |
| `bust` | [marble_bust_01](https://polyhaven.com/a/marble_bust_01) |
| `board_stand` | [standing_chalkboard_01](https://polyhaven.com/a/standing_chalkboard_01) |
| `lantern_wood` | [wooden_lantern_01](https://polyhaven.com/a/wooden_lantern_01) |
| `basket_flat` | [wicker_basket_02](https://polyhaven.com/a/wicker_basket_02) |
| `bucket_wood` | [wooden_bucket_01](https://polyhaven.com/a/wooden_bucket_01) |
| `extinguisher` | [korean_fire_extinguisher_01](https://polyhaven.com/a/korean_fire_extinguisher_01) |
| `cctv` | [security_camera_01](https://polyhaven.com/a/security_camera_01) |
| `fire_alarm` | [fire_alarm](https://polyhaven.com/a/fire_alarm) |

### 做饭、养花的家什 → `client/art3d/props/ware.res`（`tools/art/build_ware.py`、`tools/art/pack_ware.gd`）

一样减面、收成平涂的颜色，用人身上那套料打光。菜刀、炒锅、剪子、灶台、花架子是代码搭的（`ware3d.gd`）。

| 道具名 | 编号 |
| --- | --- |
| `can` | [watering_can_metal_01](https://polyhaven.com/a/watering_can_metal_01) |
| `trowel` | [trowel_01](https://polyhaven.com/a/trowel_01) |
| `board` | [wooden_cutting_board](https://polyhaven.com/a/wooden_cutting_board) |
| `spoon` | [wooden_spoon](https://polyhaven.com/a/wooden_spoon) |
| `pot`、`lid` | [pot_enamel_01](https://polyhaven.com/a/pot_enamel_01) |
| `onion` | [yellow_onion](https://polyhaven.com/a/yellow_onion) |
| `clay` | [planter_pot_clay](https://polyhaven.com/a/planter_pot_clay) |
| `leafy` | [calathea_orbifolia_01](https://polyhaven.com/a/calathea_orbifolia_01) |
| `strap` | [anthurium_botany_01](https://polyhaven.com/a/anthurium_botany_01) |

### 干活的家什 → `client/art3d/props/trade.res`（`tools/art/build_ware.py trade`、`tools/art/pack_ware.gd -- trade`）

| 道具名 | 编号 |
| --- | --- |
| `vice` | [bench_vice_01](https://polyhaven.com/a/bench_vice_01) |
| `hammer` | [cross_pein_hammer](https://polyhaven.com/a/cross_pein_hammer) |
| `clip` | [clipboard](https://polyhaven.com/a/clipboard) |
| `bucket` | [wooden_bucket_01](https://polyhaven.com/a/wooden_bucket_01) |
| `oil` | [small_oil_can_01](https://polyhaven.com/a/small_oil_can_01) |

砖墙、柜台、算盘、账本、锉刀、瓦刀、X 光片是代码搭的（`works3d.gd`）。

试过没用的：一匹瓷马、一只酒桶，减面以后碎成一块块的，看不出是什么。一门老炮（`cannon_01`），零件太多，减到五千多面就减不动了，一件顶别的四五件，没要。一套化学器皿（`chemistry_set`）收成平涂以后玻璃全黑了，实验室里的瓶瓶罐罐是手搭的。

### 下棋、照相、暗房的家什 → `client/art3d/props/play.res`（`tools/art/build_ware.py play`、`tools/art/pack_ware.gd -- play`）

| 道具名 | 编号 |
| --- | --- |
| `thermos` | [plastic_thermos](https://polyhaven.com/a/plastic_thermos) |
| `bulb` | [lightbulb_01](https://polyhaven.com/a/lightbulb_01) |
| `jug` | [bleach_bottle](https://polyhaven.com/a/bleach_bottle) |

棋盘棋子、相机、暗房台子和四张黑白照片是代码搭的（`toys3d.gd`）。棋谱是 `tools/art/xiangqi.py` 自己下出来的，没抄现成的谱。

### 高手画板上的油画 → `client/art/paintings/*.jpg`（`tools/art/paintings/make.py`）

拿游戏自己的场景截图（花海、漓江，`tools/shots/scene3d.gd` 拍的）抹成笔触，没用外头的图。

### 天空

没有放进游戏。16 个地方的全景照片拿来定 [SCENE_CRAFT.md](SCENE_CRAFT.md) 里七个数的范围。游戏里的云是 `tools/art/build_clouds.py` 算出来的。

## 毛笔字体（OFL 1.1，可以改、可以商用，要带着许可证）

书法用的三种字，裁到只剩内容里写过的字，由 `tools/art/ink_fonts.py` 生成，许可证在 `client/art/ink/OFL.txt`。

| 文件 | 从哪来 |
| --- | --- |
| `client/art/ink/kai.ttf` | [马善政楷书](https://github.com/googlefonts/mashanzheng) |
| `client/art/ink/xing.ttf` | [志莽行书](https://github.com/googlefonts/zhimangxing) |
| `client/art/ink/cao.ttf` | [刘建毛草](https://github.com/googlefonts/liujianmaocao) |
