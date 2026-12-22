# 人物怎么捏：方法、取舍和坑

画风的规矩在 [`ART_DIRECTION.md`](ART_DIRECTION.md)，这一篇讲头一套人物（日漫脸、描边）具体怎么做出来（12-23 起游戏里默认用第三套，这一套要 `-- --figures=old` 才看得到），第二套半写实的见 [`HUMANS.md`](HUMANS.md)，第三套日漫脸接写实身子的见 [`CHARACTERS_ANIME.md`](CHARACTERS_ANIME.md)；每一条专业做法对到哪个文件。

## 1. 一条命令重捏

```bash
pip install bpy==5.3.1 scipy pillow scikit-image mapbox_earcut mapbox_earcut
python3 tools/art/figures/build.py                 # 19 个人全捏，约 2 分钟；后面跟名字只捏那几个
godot --headless --path client --import
xvfb-run -a godot --path client --rendering-driver opengl3 -s res://../tools/shots/figures3d.gd -- --out=/tmp/fig
```

`figures3d.gd` 常用参数：`--who=qing:young,mei:old`、`--close`（头和肩）、`--yaw=40`、`--pose=walk`、`--dir=目录`（不导入，直接看刚捏的 glb）。

| 文件 | 管什么 |
| --- | --- |
| `sdf.py` | 有向距离场：放样、球、锥、平滑并，转成网格、减面、贴回曲面 |
| `body.py` | 身材、骨架、权重 |
| `fig.py` | 把一件件零件收成一个人；往衣服上贴的片（`panel`）和缝线（`seam`） |
| `wear.py` | 衣服、领子、鞋帽、眼镜 |
| `face.py` | 头型、五官的起伏、耳朵 |
| `head.py` | 孩子和部分街坊的头发 |
| `locks.py` | 主角的头发，贝塞尔发束 |
| `cast.py` | 名单：十个主角造型，九种街坊 |

## 2. 用上的专业做法

| 做法 | 说的是什么 | 我们怎么用 |
| --- | --- | --- |
| **法线传递** | 卡通光照只有亮和暗两块，脸上一点小起伏就会切出碎影。把一个光滑形体的法线抄给脸，影子才是整块 | `face.py` 的 `face()`：法线八成来自没有五官的头骨，两成来自真脸。衣服同理，`sdf.mesh(soft=…)` 从抹平过的场里取法线 |
| **面部阴影单独画（SDF 阴影图的思路）** | 脸的影子不靠真实光照，按光从哪边来查一张画好的图 | 我们的光一直在左上，不需要整张图：`figure_face.gdshader` 的 `light()` 用头里的坐标直接算分界线，鼻子的三角影、刘海影（`*_fringe.png`）另外画 |
| **反壳描边、顶点控线宽** | 网格往外鼓一圈只画背面就是描边，粗细存在顶点里 | `figure_line.gdshader`，粗细在 `UV2.x`；背光侧加粗；正脸的鼻子不描 |
| **暗面门限存进顶点** | 夹住的地方（领下、腋下）更容易进暗面 | `UV.y` 存「窝」，`figure.gdshader` 用它挪门限 |
| **头发先大后小** | 先几大片定剪影，再切中束，最后加碎发；梢头收尖 | `locks.py`：宽 0.3、0.15、0.03 三档，每束带层次 `tone`，里暗外亮 |
| **天使环** | 头发高光是绕头一圈的带子，下沿跟着发束出尖 | `figure_hair.gdshader` 的 `light()`，只在受光那半边 |
| **剪影和重心** | 涂黑也认得出人；站姿有承重腿 | `motion3d.gd` 的 `STANCE`，手用两段 IK 插兜、叉腰、背手（动作另见 [MOTION.md](MOTION.md)） |
| **面部比例按岁数走** | 孩子脸短、眼睛大而低；成年脸长、眼睛小而高。只把孩子的脸放大，大人就显幼 | `face.py` 的 `GROW`：眼睛以下拉长、颧骨以下收窄；`figure3d.gd` 的 `FACES` 管眼睛大小和位置。中庭（眼到鼻底）别跟着拉长，不然显木 |
| **凹眼（虹膜视差）** | 日漫的眼睛做成往里凹，侧着看虹膜还朝着镜头，不会压扁 | `figure_face.gdshader` 的 `eye_dir`：虹膜按视线往镜头这边偏 |
| **眼皮跟着眼珠** | 眼睑是包着眼球的皮，眼珠往下看，上眼皮跟着落 | 同上，`look.y` 带着上眼线走 |
| **表情拆成零件** | 一张脸不存一套套表情，存几个能混的零件（面部动作单元的思路） | `brow_up`、`brow_knit`、`wide`、`squint`、`round`、`flush`、`tear`，都是 0 到 1；试拍用 `figures3d.gd -- --face=brow_up:1,wide:1` |
| **明暗交界线** | 两块颜色的分界要一样利 | 分界宽度按 `fwidth` 取一两个像素，场变得慢的脸侧也不糊 |
| **皮肤暗面偏暖** | 影子不是把皮肤乘灰，是往红里走 | `SKIN_SHADE`，夜里再过一道 `skin_night()`，脸不发青 |
| **人物光独立于场景** | 环境再暗，脸要看得清 | 皮肤自带 0.18 的光（`own`），亮处总量不变；主角外头一圈纸色细边 |

读过的资料：Guilty Gear Xrd 美术（本村·C·纯也）[GDC 讲稿](https://www.ggxrd.com/Motomura_Junya_GuiltyGearXrd.pdf)，Arc System Works [描边讲稿](https://www.docswell.com/s/ASW_Academy/5LVY67-GG-Toonline-Eng)，[面部阴影工作流](https://sydianandrewchen.github.io/projects/3-stylized-facial-shadow-workflow)，[SDF 面部阴影](https://juejin.cn/post/7207631397094948920)，80.lv [日漫角色建模](https://80.lv/articles/creating-a-2d-looking-fantasy-anime-style-character-using-an-n-gon-first-modeling-approach)、[侧面看日漫眼睛](https://80.lv/articles/tutorial-achieve-3d-anime-eye-effect-from-side-view)，CGWORLD [脸的建模](https://cgworld.jp/feature/1511-modeling-3.html)。

## 3. 数据约定

- 单位米，人站在原点，脸朝 +Z。游戏里再乘 `FIG_SCALE`（1.3，和 `Actor.BODY_3D_K` 相等）。
- 身体 `UV` =（颜色格, 窝），`UV2` =（线宽倍数, 花纹坐标）。颜色格的次序在 `figure3d.gd` 的 `SLOTS`，换衣服颜色只改色板。
- 脸 `UV` =（x, y），`UV2` =（z, 是不是耳朵），单位是头半径。五官全在着色器里画，按岁数的参数在 `figure3d.gd` 的 `FACES`。
- 头发 `UV` =（横过发束 −1 到 1，沿发束 0 到 1），`UV2.x` = 层次。
- 描边、影子都要靠外壳，所以零件宁可互相插着，也不要留缝。

## 4. 面数

主角 2.7 万到 4.3 万面（头发占一半），街坊 1.6 万到 2 万（发束减半、不要碎发）。人离开镜头就不画，见 `stage3d.gd` 的 `_folk_cull`。

生成出来的 `client/art3d/figures/*.glb` 是二进制，几条分支同时改没法合。所以平时只提交脚本和着色器，看效果用 `--out` 捏到别处、`--dir` 直接读；合到一起时由一个人统一重捏一次再提交。

## 5. 坑

- **自己给自己投的碎影**：头发、领子的真投影落在脸上全是碎块。投影的时候把整个人顺着光往后推一截（`VERTEX`，在 `IN_SHADOW_PASS` 里改），地上的影子不变，身上就干净了。这一步写 `POSITION` 没用，影子那一遍不认。
- **描边壳别进影子图**，同上。
- **`EMISSION` 会被当 sRGB 再解一遍**，写 0.18 出来只有 0.03。用 `ink.gdshaderinc` 的 `own_glow()`。
- **眉弓、颧骨的鼓包别超过那一行的头宽**，不然正面像长了角。
- **贴到衣服上的片要丢掉没打中曲面的点**，不然会拉出长线。
- 领子和翻领的接头要藏在翻领底下（`ring_collar` 的 `open_` 和 `fade`）。
- **鼻梁和脸之间要垫实**（`face()` 的 `root`）：眼窝一挖，鼻尖后头会漏出一个洞，只有正侧面看得见。
- 着色器改完一定用真渲染器出图。无头模式编译通过不等于画得对。
