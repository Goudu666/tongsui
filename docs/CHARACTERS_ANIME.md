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

主角五个岁数、街坊九个人都在仓库里。街坊先 `--form` 出衣架，再 `dress.py`，再 `--game`，和主角一样走三步；他们从主角那一档岁数的脸捏起，脸型、眼、鼻、眉、体型各走各的（`cast.py` 的 `FOLK`，第 4 节），布料贴图小一档。眼镜是 `looks.py` 里的 `glasses=dict(…)`，前进帽是 `cap=dict()`；季节衣服里也要写上，不然一换季帽子就没了。

只改发型不用重做衣服：

```bash
python3 tools/art/figures/rehair.py mei_old qing_old          # 照 looks.py 重梳，换进现成的 _wear.glb，衣服一个点不动，一个人两秒
python3 tools/art/figures/rehair.py mei_young --press         # 发卡、头绳按回头发上（每一身都过，按过的不再动）
python3 tools/art/figures/taper.py --repin top 头心 头半径 文件...   # 老年阿蘅的簪子跟着髻走；戴帽子的几身用 --hat 放大，别让头发钻出来
```

头发每个人只存一份（平常那身的 `_wear.glb` 里），四季、家境都用它。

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
| **眼透**（目透け） | 刘海盖住眼睛，也照样画得出眉眼：头发画的时候在模板缓冲里记个号（7），皮肤、眼白、衣服画的时候把号盖成 1，所以最后还留着 7 的，就是「挡在最前面的是头发」的地方。眉眼在那里再画一遍，深度往镜头挪六厘米半，眼珠露六成、眼白再淡些。闭眼、笑眯了就收掉（`shut`，由 `muscles3d.gd` 每帧喂），头转过去就淡掉 | `anime_over.gdshaderinc`、`anime_*_over.gdshader`，记号在 `hair_card`、`anime_skin`、`anime_white`、`cloth` 四个 `.gdshader` |
| **角色专用光** | 夜里、屋里给人单独补一盏，脸得比身后的墙亮；头发只吃三成，不然黑发照成灰的 | `stage3d.gd` 的 `fill`、`hair_card.gdshaderinc` 的 `light()` |
| **头身比** | 头在屏幕上只有六七十个像素，大人的头放大一成多（七头二变六头半）。放的是头那根骨头，头发跟着，衣服不用重做 | `figure3d.gd` 的 `HEAD_BIG` |
| **法线传递**（normal transfer） | 头发的明暗、高光照「整颗头当一个球」的法线算，一束束自己的鼓只留四成。各束各算，亮块就碎成一格一格 | `hair_card.gdshaderinc` 的 `round_n` |
| **天使环**（angel ring） | 高光照球上从头顶往下的走向走，绕头连成一圈，上下沿照每根丝错开 | 同上，`round_t` |
| **四分之三侧的外轮廓** | 眉尾鼓、眼窝凹、颧骨再鼓、到腮收，起伏两毫米上下；不捏的话远的那边是一条直线，脸就是个蛋。孩子只用一半（`contour`） | `head.py` |
| **锥形裤**（tapered leg） | 布是照腿往外撑的，小腿多粗裤子就多粗，正面看是两根柱子。落完布再往中线收：膝盖收到 .87，裤脚收到 .74，碰着鞋就停 | `tools/art/figures/taper.py`，`looks.py` 的 `taper` |
| **剪影**（silhouette） | 小满头顶一撮呆毛（`tuft_`，越小越翘，中年起服帖了）；少年的头发短碎、往外支棱（`crest`），青年是狼尾，耳后和后颈留长往外撇（`wolf`），头顶也支棱几束；少年阿蘅马尾先翘过头顶再落到一边；青年阿蘅两侧往下放宽、梢头外翘（`girl_lob` 的 `air`）；中年阿蘅一把侧马尾搭在右肩（`low_chignon(tail=True)`），老年阿蘅头顶高高盘个圆髻、横插红簪子（`top_bun`）；小满中年往后梳、前头拱起一道（`swept_side` 的 `peak`），老年两鬓蓬松（`puff`）。全身最像的一对 0.64，过线；**只看头（头顶往下 14%）最像的一对 0.90，目标 0.75，没到**：脸占了大半，几个人下巴以上还是圆顶。衣服也要分开：少年小满的校服敞着、下摆往外甩（`flung`），裤腿鼓、裤脚有松紧（`gathered`），青年那身短而贴 | `groom.py` 的 `boy_tousled girl_high low_chignon swept_side` |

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

## 4. 街坊：九个人九个样

先定这是个什么人，脸型、眼、鼻、眉、体型、头发一起往那边推；全涂黑了也要认得出。

| 谁 | 脸 | 头发 | 身子 | 颜色 |
| --- | --- | --- | --- | --- |
| 上班族 `man` | 瘦长，单眼皮往下耷，黑框眼镜 | 偏分 | 窄肩 | 藏青夹克，芥末黄毛衣 |
| 师傅 `worker` | 方下巴，浓平眉，蒜头鼻，胡茬 | 推子寸头，前进帽 | 宽肩粗脖子 | 工装蓝 |
| 大叔 `uncle` | 圆，笑得眼睛只剩两道弯，红鼻头 | 谢顶，几缕搭过去 | 肚子 | 白汗衫，绿短裤 |
| 老爷子 `grandpa` | 长脸凹腮，长寿眉，金丝圆眼镜 | 只剩一圈，山羊胡 | 瘦 | 驼色开衫 |
| 年轻女的 `woman` | 小圆脸，下垂眼 | 八字刘海，低马尾 | | 黄格子，蓝裙 |
| 大姨 `aunt` | 满月脸，细挑眉，口红 | 烫头 | 厚实 | 紫碎花 |
| 老太太 `granny` | 眯着笑的两道弯 | 盘髻 | 小 | 紫棉背心，淡蓝袖子 |
| 小胖子 `boy` | 腮帮子鼓着，脸上贴创可贴 | 锅盖头，一根翘着 | 小肚子 | 橙黄条纹 |
| 小丫头 `girl` | 圆脸大眼 | 哪吒头 | | 背带裙 |

- 头发都在 `groom.py` 最后一段：`buzz bald goatee perm swept_bun curtain_tail bowl two_buns`。
- 体型是 `cast.py` 的 `figure`（`belly` 肚子，`shoulder` 负数是加宽）和 `slope`（锁骨往下放几度，底模端着肩）。**动了体型，头发、衣服、季节衣服都要重做**，远处的人群三张也要重拍。
- 大红和青绿是两个主角的记号，街坊不用。

## 5. 坑

- 张大嘴时下牙只剩两头的尖，从嘴角戳出来像獠牙：`anime_mouth.gdshader` 里整排下牙不画。
- 髻心、马尾的根从头皮往外量（`sc.skin(az, el, off)`），别拿一个球去猜：后脑勺往后鼓，照球摆的髻整个埋在头里。换了发型，簪子也要挪：新做衣服看 `wardrobe.py` 的 `STICK`，做好的 `*_wear.glb` 用 `taper.py --repin`，季节衣服每身都有一根。
- 头放大一成以后，中年阿蘅的下巴从高领里戳出来：`taper.py --collar` 把高领前头往下压（`looks.py` 的 `collar`，`dress.py` 新做的会自己压）。领子底下的皮肤是删掉的，前头压到八成就到头了，再低会露出一圈碎边。
- 张大嘴时腔从下唇底下戳出来，像嘴角挂着血：`anime_mouth.gdshader` 的 `vertex()` 顺着视线把嘴里头往后让几毫米，画面上的位置不动。
- 往后梳的头发，束要大、要少、都朝一个方向走（`groom.py` 的 `swept_side`：`lane` 绕着左右那根轴走，`edge` 找发际线）。窄束一多、各朝各的，亮块就碎成一格一格，像贴了一头瓦。
- 高光那一圈照整颗头的法线算，不照每束自己的；横着梳的丝和经线垂直，取正负号会在耳朵后头齐刷刷断一道，要乘夹角。贴头皮的底不吃高光，不然发际线上像箍了一条灰带子。
- 头皮（`draw.py`）：头发贴着的地方涂成发根的颜色，发束之间开了缝也不露肉色。要往里收六毫米，不然额头上描出一道黑边。改了头型或头发，`make.py --wear` 要重出一遍皮肤贴图。
- 立领开口低的（老年阿蘅），歪头时领子里露空：`cast.py` 的 `nape` 多留几圈脖子的皮。
- `taper.py` 直接改做好的 `*_wear.glb`，**同一个文件只跑一次**，跑两次会收两遍；用 `dress.py` 新做的已经收过。
- 敞着穿的外套：落完布两襟会自己合到正中，甚至搭过去，`_suit` 的 `fling=(胸口, 下摆)` 按左右两片裁片各往自己那边推，别按点在左边右边来分。开得太大，揣在兜里的手指头会从里头露出来，下摆二十七度是上限。
- 裤脚有松紧的（`rib`）别走 `hem_on`：那一步是把裤脚搭在鞋面上，箍口会歪成一片舌头。提上去以后脚踝没有皮肤，要补一截袜子（`legsock_`），袜口塞进裤脚里。
- 上了岁数的人，眉头高低、法令纹、眼睑一起往下，凑起来就是苦相：老了也留一个朝上的嘴角，`frown` 归零。

- **眼透别让眼睛去记号**：不透明的东西由近到远画，`render_priority` 在它们之间不管用。头发离镜头近，先画、先写深度，后头的眼白过不了深度，一个号都记不上（第二、三轮就是这么写的，12-24 量出来刘海底下从来没透过）。所以反过来，头发自己记。`project.godot` 里关着深度预画（`rendering/driver/depth_prepass`），别打开。新添一种会挡在头发前面的料子（帽子、手套），着色器里也要写 `stencil_mode write, compare_always, 1;`，不然眼睛会透到它上头。
- **头发的轮廓光只描边**：远看一束头发只有几个像素，顺过的法线整片都算侧面，逆光一打就是一顶白盔。`hair_card.gdshaderinc` 要这一束自己的面也侧过去才亮（`hair_edge`），亮度封顶 0.62，还带着发色。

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
