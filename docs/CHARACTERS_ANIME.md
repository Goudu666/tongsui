# 日漫脸的人怎么捏

第三套人物。Goudu 看过半写实那套（[`HUMANS.md`](HUMANS.md)）之后定的方向：脸要像 P5 那样的美少年、美少女，细节搓够，再融进我们写实的衣服、材质和光里。

所以是两半拼起来的：**脖子以上换成日漫脸，脖子以下还是第二套的身子**，骨架、表情的名字、衣服头发的文件都通用。12-23 起游戏里默认用这套，`-- --figures=old` 切回头一套旧人物；模型的 json 里写了 `anime` 的走这一套着色器。画风总纲仍是 [`ART_DIRECTION.md`](ART_DIRECTION.md)，头发衣服在 [`CHARACTERS_HAIR_CLOTH.md`](CHARACTERS_HAIR_CLOTH.md)，动作表情在 [`MOTION.md`](MOTION.md)。

## 1. 命令

```bash
pip install bpy==5.3.1 numpy scipy pillow
python3 tools/art/anime/make.py mei_young --out /tmp/an --form /tmp/form            # 裸头和手，一个人约 15 秒；--form 是给衣服量体的衣架
python3 tools/art/figures/dress.py mei_young --base /tmp/an --body /tmp/form --out /tmp/wear
python3 tools/art/anime/make.py mei_young --wear /tmp/wear --game                  # 合好放进 client/art3d/humans/
xvfb-run -a godot --path client --rendering-driver opengl3 -s res://../tools/shots/figures3d.gd -- --who=mei:young --id --close --yaw=40
```

主角五个岁数、街坊九个人都在仓库里。街坊先 `--form` 出衣架，再 `dress.py`，再 `--game`，和主角一样走三步；他们的脸是主角那一档岁数的脸换脸型、肤色和眉眼（`cast.py` 的 `FOLK`），眼睛统一深棕，布料贴图小一档。各人有各人的记号：上班族黑框眼镜、爷爷金丝圆眼镜（`wardrobe.py` 的 `glasses()`，在 `looks.py` 里给一个 `glasses=dict(…)` 就戴上），师傅和大叔有胡茬。

| 文件 | 管什么 |
| --- | --- |
| `cast.py` | 名单：脸型、五官、身材、眼线眉毛的笔触、岁数的那几条线 |
| `head.py` | 捏头：把底模的脸型、眼、鼻、嘴、耳改成这个人；表情换成 ARKit 的名字 |
| `draw.py` | 画脸：肤色、唇、鼻影、明暗的偏置、刘海落在脸上的影、脸红、虹膜 |
| `ink.py` | 一笔笔画眼线、双眼皮褶、睫毛、眉毛 |
| `make.py` | 头接到身子上，脖子的影子，蒙皮，写 glb |
| `extract.py` | 从 VRM 里抽出头，存成 `head_*.npz` |

底模是 VRoid Studio 自带的两个样例头，CC0，出处见 [`tools/art/anime/LICENSE.md`](../tools/art/anime/LICENSE.md)。只用头，不用它的身子和贴图。

## 2. 用上的专业做法

| 做法 | 说的是什么 | 在哪 |
| --- | --- | --- |
| **明暗图**（shadow threshold map） | 真鼻子投出来的影子在日漫脸上是脏的。鼻影、远眼底下那块三角亮（伦勃朗光）画在贴图里，光一转只改切在哪 | `draw.py` 的 `bias`，`anime_skin.gdshader` 的 `light()` |
| **一刀明暗加渗色** | 亮和暗之间只有窄窄一道，那一道往红里偏，皮肤才不像塑料 | `anime_skin.gdshader` 的 `seep` |
| **法线借用**（normal transfer） | 脖子的筋会把影子切碎，所以按圆柱借一套法线；下巴的影是一条画好的弧 | `make.py` 的 `tube()`、`shaded()` |
| **分层的眼睛** | 眼白、虹膜、眼线、睫毛、眉各一张网格，虹膜往里陷一点，侧看有视差 | `anime_{white,eye,ink}.gdshader` |
| **焦散**（caustic） | 虹膜下半一弯最亮，是光从对面折进来的；上半压睫毛的影，再加两块高光 | `draw.py` 的 `iris()` |
| **描边避开夹角** | 下巴和脖子的夹角里，描边会从皮肤里戳出来，像一撮胡子。`UV2.y` 标出不描的地方 | `figure_line.gdshader` 的 `cut` |
| **刘海的影** | 从脸上每个点朝光打射线，碰上头发就在影里，算一次存进贴图 | `draw.py` 的 `fringe()` |

读过的资料：[《真·女神转生 V》的角色](https://cgworld.jp/article/unique-characters-and-demons-aimed-at-reproducing-the-original-illustrations-shin-megami-tensei-v.html)（法线修过再烘、头发高光从球面法线来）、[《灵魂骇客 2》的技术站](https://sites.google.com/view/soulhackers2techfeature/home)（明暗图、描边粗细）、[眼形怎么分性格](https://tips.clip-studio.com/zh-tw/articles/6515?org=1)。

| **大人的骨相**（planes of the face） | 太阳穴、颧骨底下、鼻梁两侧各沉一层，颧骨和额头提一层亮。不画这层，街坊的脸一大片平色，站在主角旁边像纸片 | `cast.py` 的 `form`、`draw.py` |
| **胡茬** | 上唇和腮边一层青灰，边是散的，嘴唇上没有 | `cast.py` 的 `stubble`、`beard` |

## 3. 两个人靠什么分得开

| | 阿蘅 | 小满 |
| --- | --- | --- |
| 眼 | 圆，眼尾上挑，双眼皮开扇，睫毛成撮 | 窄长的凤眼，内双，眉压着眼 |
| 记号 | 左眼下一颗泪痣，红发卡 | 左眉断一道，挂着红圈耳机 |
| 脸 | 短圆，收到一个小尖颏 | 长，下颌有角 |
| 颜色 | 梅红的虹膜，棕发 | 青绿的虹膜，蓝黑的发 |

岁数改的是比例，记号都留着。小孩眼大脸短（五头身）；大人眼窄脸长；老人眼尾往下带，只画法令、眼袋、鱼尾、抬头纹几笔（`cast.py` 的 `lines`），不铺皱纹。

## 4. 坑

- **眉头压低就是凶**：街坊的眉借的是小满的，眉头低。`pen(calm=…)` 抬眉头：66 上下还是凶，70 到 75 平和，过了 95 就成了愁眉。
- **看见里子的地方别再翻法线**：引擎对背面已经翻过一次，着色器里再翻一次，里子永远背光；抬胳膊时袖子里层顶出来一点，就是一块黑斑（`cloth.gdshader`）。
- **原地重搭**：长大一岁是同一个节点重搭一遍。旧关节要先摘下来再删，不然名字还占着，新关节被引擎改名，骨头就认不着了（`figure3d.gd` 的 `build()`）。
- **嘴**：底模的嘴闭着也留一条缝。`head.shut()` 把上下唇捏到一条线上；认嘴边的点要先把贴图接缝焊上，不然鼻子底下会多一条竖缝。不张嘴的表情，上下唇的位移也要取一样的，否则一撇嘴就露牙。
- **`_hide.json` 只能用一次**：`make.py --wear` 已经删过皮肤。拍片时那个目录里再留着它，手背和脖子会一片碎口子。
- **眉毛的位置在 `ink.py` 的笔触里改**，挪眉毛的网格没用，贴图是按离眼心多远采样的。
- **屋里的灯**：环境光偏紫，灯这一份多给点红，脸才有血色；头发的灯光压到白天的一半，不然黑发照成灰白。
- **脖子接缝**：底模的下颌底往前铺，短脖子的人那一片正好顶着日漫头的脖子，露出一道深色的缝和几片尖角。`make.py` 的 `throat()` 把它立成一根管子，高过接缝的部分再往里缩八毫米，藏进头的脖子里；接缝那圈描边整层不画（`figure_line` 的 `cut`）。
- **头型换了，头发要重新长**：拿别的头型上长的发片直接套，会露半个光头。`looks.py` 里的 `fit` 跟着头的大小走，同一档岁数按身高比例乘。
- 贴图都要开 mipmap（`.import` 里 `mipmaps/generate=true`），不然人一小就闪。
