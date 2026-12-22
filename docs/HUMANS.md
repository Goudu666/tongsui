# 半写实的人怎么捏

[`CHARACTERS.md`](CHARACTERS.md) 讲的是头一套人（日漫脸、描边）。这一篇讲第二套：同一条街上的人，照真人的比例和皮肤来做。画风的规矩仍在 [`ART_DIRECTION.md`](ART_DIRECTION.md)。

> 12-22 起脸改走日漫的画法，见 [`CHARACTERS_ANIME.md`](CHARACTERS_ANIME.md)：主角五个岁数和街坊九个人都换掉了，这里讲的身子、骨架仍在用。

头发和衣服在 [`CHARACTERS_HAIR_CLOTH.md`](CHARACTERS_HAIR_CLOTH.md)，表情和动作在 [`MOTION.md`](MOTION.md)。

## 1. 一条命令

```bash
pip install bpy==5.3.1 numpy scipy pillow
python3 tools/art/human/make.py mei_young --out /tmp/hum          # 一个人约 25 秒；不写名字就是全部
xvfb-run -a godot --path client --rendering-driver opengl3 -s res://../tools/shots/human3d.gd -- --dir=/tmp/hum --who=mei_young --yaw=0,35
```

**12-23 起游戏里默认就用这副身子**（脸是日漫的那套），安装包和网页版也带着。模型放在 `client/art3d/humans/`。头一套旧人物留在仓库里，不进包：

```bash
python3 tools/art/human/make.py --wear 头发衣服的目录     # 合好放进 client/art3d/humans/；不写名字是全部，也可以只写几个
godot --path client -- --figures=old                                         # 切回头一套旧人物看
```

主角五个岁数、街坊九个人都有了（没有的会自动用原来的）。要整个退回去：`project.godot` 里加 `tongsui/figures/humans=false`，再把 `export_presets.cfg` 里两个预设的 `art3d/humans` 和 `art3d/figures` 对调（`figures/skin_lut.png` 两套都要）。

`human3d.gd` 常用参数：`--span=0.08`（拍多大一块，米）、`--key=mouthSmileLeft:0.7,jawOpen:0.2`（摆表情）、`--light=evening`、`--nohair`。没穿衣服的身子一律当灰人台，不拍肤色。

| 文件 | 管什么 |
| --- | --- |
| `person.py` | 名单：主角两人五个岁数、九种街坊，每个人的比例、五官、肤色 |
| `body.py` | 底模的形变、细分、骨架和权重；`canon()` 收比例，`Eyes` 开眼裂 |
| `paint.py` | 脸的贴图：色区、修容、眉毛、唇、毛孔、皱纹，都按三维位置画 |
| `make.py` | 眼球、睫毛、牙，算遮蔽和曲率，写 glb 和 json |
| `lut.py` | 皮肤的预积分查找表 |
| `extract.py` | 从 MakeHuman 的原始数据里抽出要用的，存成 `base.npz` |

## 2. 底模和许可

底模是 MakeHuman / MPFB 的核心人体（1.3 万个点，带性别、年龄、胖瘦和五官的形变）。这份数据是 [CC0](https://static.makehumancommunity.org/about/license.html)，可以商用、可以改。MakeHuman 和 MPFB 的程序是 AGPL、GPL，我们没有用，读数据和捏人的代码都是自己写的。

表情的五十来个形变来自 MPFB 的素材包 [Faceunits 01](https://static.makehumancommunity.org/assets/assetpacks/faceunits01.html)，[素材包页面](https://static.makehumancommunity.org/assets/assetpacks.html)写明这一组也是 CC0。

原文见 [`tools/art/human/LICENSE.md`](../tools/art/human/LICENSE.md)。

## 3. 量脸

「好看」先落到数上，调的时候对着数调。单位毫米，写在 `person.py` 的 `canon` 里。

| 词 | 说的是什么 | 青年阿蘅 | 青年小满 |
| --- | --- | --- | --- |
| 颧宽（bizygomatic） | 脸最宽的地方 | 127.5 | 129.5 |
| 口平面宽 ÷ 颧宽 | 下颌收多少 | 0.885 | 0.865 |
| 颏上宽 ÷ 颧宽 | 下巴尖不尖 | 0.775 | 0.755 |
| 睑裂宽（palpebral fissure） | 眼睛多长，真人 30 上下 | 36.5 | 36 |
| 内眦间距 ÷ 睑裂宽 | 三庭五眼的「一眼宽」 | 0.81 | 0.85 |
| 眼到鼻下、口裂、颏 | 中下庭 | 44、60、87.5 | 47.5、65、96 |
| 鼻翼宽 | 真人 34 上下 | 26.5 | 27 |

这组数比真人的眼睛大两成、鼻子嘴巴小一圈，是故意的。照真人的数捏出来像蜡像，卡在恐怖谷里；骨相和皮肤留着真的，五官往理想化退半步，才好看。皮肤上的毛孔、斑驳也收掉七成（`person.py` 的 `clean`）。

身子由 `Figure` 收：肩和胸收窄一成，头放大一成二，约七头身，照清瘦的东亚年轻人，不照模特。

岁数靠比例，不靠贴皱纹：小孩眼到颏只有七十多毫米，老人上唇长、唇薄、腮肉往下走。皱纹是最后一层。眼裂的高度老了也没小多少，二三十岁的人平均 9.3 毫米，八九十岁还有 8.6（[PMC10371930](https://pmc.ncbi.nlm.nih.gov/articles/PMC10371930/)），捏成一条缝就成了苦相。

## 4. 用上的专业做法

| 做法 | 说的是什么 | 在哪 |
| --- | --- | --- |
| **双调和变形**（biharmonic deformation） | 底模的眼裂只有十九毫米，要撑到三十二。硬拉会在眼眶外缘鼓一个包；改成「眼睑定死，四周取弯得最少的那张曲面」，就绷平了 | `body.py` 的 `Eyes` |
| **眼球放大、往后坐** | 眼裂比眼球直径还宽，真眼球撑不住两头。半径放到两厘米，球面够平，眼睛不鼓 | 同上 |
| **预积分次表面散射**（pre-integrated SSS） | 皮肤的明暗交界会渗出一线红。把散射按 N·L 和曲率提前积好，存成一张小图 | `lut.py`、`human_skin.gdshader` |
| **法线按颜色分开**（blended normals） | 红光散得远，看磨平的法线；蓝光散得近，看带毛孔的 | `human_skin.gdshader` 的 `light()` |
| **双层高光** | 皮肤有一层油、一层角质，粗糙度不一样；T 区亮，脸颊哑 | 同上，粗糙度在 `mask` 的 B |
| **遮蔽带颜色** | 鼻翼沟、耳窝不是黑的，是血色的 | 同上 |
| **角膜折射** | 虹膜在角膜后头三毫米，侧看会往里沉 | `human_eye.gdshader` |
| **修容** | 鼻影、颧下、唇峰、颏心，照化妆师的位置压暗和提亮 | `paint.py` 的 `skin()` |
| **眉毛一根根画** | 眉头往上长、眉腰往外倒、眉尾往下压 | `paint.py` 的 `brows()` |
| **牙缝** | 牙的宽窄照真人分，存在 `UV2`，着色器按它画缝 | `make.py` 的 `bite()` |

读过的资料：Penner [预积分皮肤](https://www.slideshare.net/slideshow/penner-preintegrated-skin-rendering-siggraph-2011-advances-in-realtime-rendering-course/13966747)，GPU Gems 3 [第 14 章](https://developer.nvidia.com/gpugems/GPUGems3/gpugems3_ch14.html)（散射用的六个高斯）。

### 站进场景

场景是硬边平涂，人是软皮肤，光靠材质接不上，靠这几样接：

- **描边**：近看几乎没有，远了和墙、柜台的墨线接得上。肤色的线是深褐的，布的线跟着下摆一起晃（`hem.gdshaderinc`）。
- **灯不染脸**：街灯是橙的，照在皮肤上只留两成半的颜色，几盏灯叠上来也不许过曝（`ink.gdshaderinc` 的 `skin_lamp`）。灯的明暗交界抹得比太阳开，不然脸上一块块发脏。
- **舞台妆**：站远了眉眼只剩几个像素，平均下来就没了。着色器按屏幕上的大小把比肤色深的地方再压深。
- **夜里不叠红**：几盏灯各渗一圈次表面的红，叠起来是一张醉脸。灯的散射去掉八成颜色，透光也只留一点。
- **眼神光挂在黑眼珠上**：真按反射算，头一偏就没了，像死鱼眼。

## 5. 数据约定

- 米，脚底在原点，脸朝 +Z，+X 是本人左手。站着垂手，骨头不带转角。
- 网格：`head`（表情键）、`eyes`、`lash`、`mouth`、`teeth`、`skin`（脖子以下），都蒙在同一副骨架上。
- `<名字>_wear.glb`：`hair` 不蒙皮、以头骨为原点；`cloth` 蒙在同名骨架上。颜色和料子在 `wear.json`。进了游戏的贴图是 webp。
- 骨头名字沿用动作层那一套，另加 `eye_l/_r` 和分开的手指。
- 贴图三张：`skin` 颜色，`normal` 法线，`mask`（R 遮蔽，G 曲率，B 粗糙，A 厚薄）。
- `eyes` 的 `NORMAL` 是眼轴、`TANGENT` 是右向，虹膜在着色器里画；大小在 json 的 `iris_r`。
- 形变键存成稀疏的，一个主角约 6 MB，街坊约 3 MB。

## 6. 规矩和坑

- **童年、少年不出身子的皮肤**，只留脖子、手、小臂、小腿，衣服就是身体。大人被衣服盖住的皮肤也删掉。
- **孩子和老人不上妆**：密睫毛、眼线、唇色只给青年和中年女性。
- 光一定要开着影子试。没影子的光走另一条渲染路径，亮度对不上。
- 投影那一趟整个头顺着光往后退一厘米，脸才不给自己投锯齿影。
- 眼睑定位要用细分以后的曲面，控制点和曲面能差三毫米，睫毛会悬空。
- 左右眼要放在一起解，分开解会互相盖掉，一只眼睛会从下睑漏出来。
- glb 里网格和骨头重名（都叫 `head`），引擎会给骨头添个 `_2`，蒙皮就认不到，整颗头掉在地上。`figure3d.gd` 的 `_plain_skin` 管这个。
- 头和身子的接缝，头那边细分过、身子没有，边上的点对不齐，会漏出一串黑点。`make.py` 的 `hem_of` 给头加一圈九毫米的贴边，掖进身子里。
- 眉毛是从正面投上去的，画过了外眦会在太阳穴上拉成一根长线，所以眉尾收在外眦外几毫米。
- 描边着色器里不描的点不能随手扔到画面外：相邻的三角会被扯向画面中间，成一团黑（`figure_line.gdshader`）。
- 小孩不是缩小的大人：头放大一成五（约五头半），脸短、眼睛大，脖子细、肩窄，上身直筒不收腰。改了身子，头发和衣服要跟着重做。
- 没验过：真机帧率。一个主角连衣服头发的三角比旧的多不少，默认打开之前要减面，远处只留一圈描边。
