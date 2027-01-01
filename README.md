<div align="center">

# 同岁 · TONGSUI

**同一栋楼，同一年出生，同一生。**

*A two-player life-sim RPG set in an old Tianjin neighborhood.*

</div>

![河畔里的傍晚，青和梅在天台看风筝](docs/media/hepanli/title.jpg)

---

《同岁》是一款**双人联机人生模拟 RPG**。故事发生在天津市区一片虚构的老楼「河畔里」：
两位玩家同年出生，住在一栋红砖楼的三楼对门。

开局各自**投胎**：抽家庭（说相声的顾家、楼下早点铺的周家、跑海运的许家……）、抽天赋、抽属性。
然后两个人**同框**出现在地图上：一起下楼买煎饼果子、去楼顶放鸽子、在海河边放风筝、上学、写作业、回家睡觉。
饿了要吃，困了要睡，零花钱要省着花。有些事只有你们俩**同时走到某个地方**才会发生。

就这样从三岁过到老。游戏结束时，两条人生会被印成一幅**双色人生长卷**：
你的颜色是「青」，TA 的颜色是「梅」，两种颜色叠在一起的地方，是你们共同的回忆。

## 先去河畔里逛逛

标题下方点「人物册」，左右拖动能看见发夹、衣领和校徽。上下键换年纪，空格或滚轮切换近景与全身，Esc 回到标题。想留下别处的景色就进「逛河畔里 · 拍照」，点地图右上角的相机。

| 青 | 梅 |
| --- | --- |
| ![青的校服](docs/media/hepanli/qing.jpg) | ![梅的发夹](docs/media/hepanli/mei.jpg) |

选「一个人过」，或者找个朋友一起住进三号楼。傍晚从两家之间的铁梯上楼顶，往右走到红灯笼下。小时候分头剪纸驴、学唱腔，到了白头还能回这张幕布前再唱一回。

| 小时候的头一场 | 白头再同台 |
| --- | --- |
| ![夜场纸驴](docs/media/hepanli/show.jpg) | ![多年后的戏台](docs/media/hepanli/return.jpg) |

雨天在同一条街上走近些，空着手的那个人会撑开伞。在「打招呼」里选「来这儿」，隔着地图也能叫对门一声。电脑键盘上按 **E** 展开，再按 **1–6** 选手势。网页「一个人过」里，电脑也会回礼。

![海河边的一把伞，夏天傍晚的实时 3D](docs/media/hepanli/rain.jpg)

## 怎么过这一生

| 机制 | 一句话 |
| --- | --- |
| **投胎** | 开局抽家庭、天赋、属性，3 次重抽，看得见对门抽到了什么 |
| **同框** | 两个角色在同一张天津老楼地图上实时走动，一起做同一件事有额外效果 |
| **过日子** | 饱腹、精力、心情；吃饭、上学、写作业、打工、睡觉，共享一个时钟 |
| **默契时刻** | 事件绑在地点上，两人都到场才发生；分别私下选择，选到一起就成了共同回忆 |
| **时间的密度** | 只过"被记住的日子"：童年一个季节一天，老年五年一天 |
| **影子** | 你不在线时，你的角色按需求和习惯自己过日子，还会去找 TA 玩 |
| **[选择的下文](docs/AFTER.md)** | 从童年到老年，选了自己的事能看到一句结果，也能看到属性、钱和关系的变化 |
| **[习惯](docs/HABIT.md)** | 体魄、心智、魅力各有三道坎。过一道，从三个习惯里挑一个跟一辈子：起得早、爱问人、不记仇……养满十年、三十年还会更灵 |
| **[拉钩](docs/PROMISE.md)** | 八岁、十三岁、十九岁、三十三岁各有一段日子能和对门拉一回钩：去看一回海、一直住对门、六十岁一块儿过。到了岁数兑没兑上，长卷上都记一笔 |
| **[一二三](docs/DUET.md)** | 一人攥住一头，各自数三下。第三下能不能落在同一拍，决定了这件事的结果 |
| **[敲三下](docs/KNOCK.md)** | 三岁那年隔着门板定下一段暗号，往后一辈子随时能敲，TA 的手机照着那个节奏响。先走的那个人，还能敲最后一回 |
| **人物册** | 标题页翻开人物册，拖动青和梅看五个年纪的造型。可以放风筝、读书、招手，滚轮或空格切换全身和近景 |
| **河畔里留影** | 在地图上点右上角相机，把当时的画面存成原彩明信片，也可以[印成青梅双色](docs/DEVELOP.md) |
| **[楼顶影戏班](docs/PUPPET.md)** | 小时候两个人凑出一台戏，长大各自选跑堂会或教徒弟，白头再看看能不能唱回这一出 |

完整设计见 [docs/GDD.md](docs/GDD.md)，全部文档的索引在 [docs/README.md](docs/README.md)，想提改动先看 [CONTRIBUTING.md](CONTRIBUTING.md)。文字和场景细节的写法（天津做底色，不做噱头）见 [docs/tianjin_style.md](docs/tianjin_style.md)。

## 技术栈

| 层 | 选型 | 理由 |
| --- | --- | --- |
| 客户端 | **Godot 4.7.2**（GDScript，Compatibility 渲染器） | 免费开源、安卓包和网页版一份工程出（安卓包三百来兆，大头是人物、场景和歌）、2D/UI 强、Shader 好写，一键导出 Android |
| 联机服务器 | **Nakama 3.41**（TypeScript 服务端逻辑）+ PostgreSQL 16 | 自带账号、存储、通知和权威实时房间（10 Hz），两人同框走动、共享时钟都在服务器上算 |
| 内容 | YAML（事件、家庭、天赋、地图）→ 构建脚本 → 客户端 JSON + 服务端 TS | 写剧情、加人家、改地图都不用碰代码 |
| 部署 | Docker Compose + Caddy（自动 HTTPS），香港或东京一台 2C4G | 境外机房无需备案；香港到大陆延迟最低 |
| CI | GitHub Actions：服务端单测 → 两个真 Godot 客户端连真 Nakama 端到端联机 → 导出签名 APK；打 tag 自动发 Release | push 一下，Actions 页面直接下载 APK |

详细架构见 [docs/TECH.md](docs/TECH.md)，部署见 [docs/DEPLOY.md](docs/DEPLOY.md)。

## 仓库结构

```
tongsui/
├── client/                 Godot 4 客户端（横屏 1920×1080，锁横向）
│   ├── scenes/main.tscn    入口场景
│   ├── scripts/            main.gd 页面流程；net/ 联机；ui/ 界面；world/ 横版 2D 图；
│   │                       world3d/ 实时 3D 舞台；audio/ 声音；duet/ 接话
│   ├── shaders/            纸张和套色、夜色、光与空气；3d/ 是实时 3D 的材质和后期；xdog 系列负责明信片显影
│   ├── art/  art3d/        2D 底图和分层、3D 小人
│   ├── audio/              配乐、环境音、音效（由 tools/audio 合成）和声景表
│   ├── tests/              单测 unit_*.gd、冒烟 smoke、两套联机端到端
│   └── data/content.json   由 content/ 生成，勿手改
├── server/                 Nakama TypeScript 服务端模块
│   ├── src/                main / store / rpc / room_view / room 五个壳文件碰 Nakama（入口、存档、RPC、往外发的、房间）；其余都是纯函数规则
│   └── test/               *.test.mjs 在假 Nakama 里跑；e2e.mjs 连真 Nakama
├── content/                剧情事件、家庭、天赋、地图、规则数值（YAML，写内容就改这里）
├── web/                    网页单机版：同一份服务器规则在浏览器里跑，对门由电脑陪着
├── deploy/                 docker-compose、Nakama 配置、Caddyfile、一键安装和备份脚本
├── tools/                  内容构建和校验、平衡模拟；ci/ 是 CI 脚本；shots/ 截图录屏；art/ audio/ 生成美术和声音
└── docs/                   GDD / 技术方案 / 部署 / 各玩法的设计说明 / 天津文风圣经 / 声音设计
```

## 快速开始

```bash
# 1. 改了剧情后重新生成内容（YAML → JSON / TS，生成结果已提交，第一次可跳过）
npm install
npm run content

# 2. 本地起服务器（需要 Docker）
npm run server:build
docker compose -f deploy/docker-compose.yml up -d
# Nakama 控制台：http://127.0.0.1:7351  (默认 admin / password，线上见 deploy/.env)

# 3. 客户端
#    用 Godot 4.7.2 打开 client/project.godot，F5 运行
#    「先逛逛河畔里」不需要服务器，只能走动，用来看地图
#    nakama-godot 插件已经在仓库里；tools/fetch_addons.sh 只用来拉霞鹜文楷字体
#    同一台电脑开两个窗口测试联机：godot --path client -- --device=a / --device=b
#    两台手机在局域网里联调：电脑上起服务器，手机的联机大厅「服务器设置」填电脑的局域网 IP（如 192.168.1.5）
```

下载 APK：<https://github.com/Goudu666/tongsui/releases/download/latest/tongsui.apk>（main 每次 CI 全绿自动更新）；
每次 push 的包也在 Actions → `build` 页面底部 Artifacts 里（`tongsui-*.apk`）；
打 tag（`git tag v0.2.0 && git push --tags`）会自动发 GitHub Release。
本地出包：`docker run --rm -v "$PWD":/w -w /w barichello/godot-ci:4.7.2 bash tools/ci/build_apk.sh`。
APK 连哪台服务器、怎么配正式签名，见 [docs/DEPLOY.md](docs/DEPLOY.md)。

### 网页单机版（不用服务器）

`bash web/build.sh`（要装 Godot 4.7.2 和它的 Web 导出模板）出 `build/web/`：服务器规则（`server/build/index.js`，和 Nakama 上跑的是同一份）
直接在页面里跑（`web/local.js`：假 Nakama + 存档进 localStorage），对门由电脑陪着过（从 `tools/playthrough.mjs` 的机器人改来，会过来和你搭伴、自己去找事做）。
标题页上多一个「一个人过」。本地试：`cd build/web && python3 -m http.server`；任何静态托管都能放（不带线程，不需要跨源隔离头）。
游戏包切成一块块（`web/stream.mjs`）：开门只下头四十来 MB，剩下的在后台边玩边下；玩到的还没下来就当场取，画面顿一下。开门要哪些文件写在 `web/first.txt`，标题页、投胎那几屏换了东西就 `node web/trace.mjs build/web` 重录一遍。
要放到单个文件有大小上限的地方（比如 claude.ai 的 Artifact，单个二进制 15 MB），先 `node web/split.mjs build/web <输出>`：大文件压缩后切块，外壳里的加载器自己拼回去。

想把游戏装进一个网页，运行 `node web/portable.mjs build/web build/同岁.html`。请用支持 WebGL 2 和 DecompressionStream 的近期桌面浏览器打开。浏览器若限制本地文件，请改用上面的静态服务器。存档跟随浏览器及站点地址。

## 进度

内容数量按 `npm run content` 的结果更新。

已经能玩到的：

- [x] **一生可玩**：从三岁过到老，五个人生阶段，890 个事件、144 种行动，到了地方、够了条件才碰得上的事，人生关口和路线
- [x] **投胎**：26 户人家、15 个天赋、5 个出生年代；家境分五等，各住各的，抽完就定
- [x] **河畔里**：14 张横版图（楼下的街、楼里、海河边、小学、中学、河对岸、早市、公园、海边、乡下、外地、出租屋、新家、医院）均有实时 3D，太卡的手机自动退回 2D
- [x] **两个人之间**有[一二三](docs/DUET.md)合拍、默契事件、接话、关口上拉一把、分在两地时写信、影子代过
- [x] **从小到大**有 13 样本事可学。小时候可以练字、学乐器、打算盘、跑长跑，成年有工作路线、人际圈子和家庭
- [x] **结局和传承**：44 种两个人的结局、84 种一个人的小结、双色人生长卷、跟着结局曲的一生回放、再来一世、28 件老物件、住户本和结局图鉴
- [x] **一个人过**：对门会来约你，也有自己的心愿。安装包和网页单机版都有
- [x] **声音**：配乐、环境音、音效，全部程序合成
- [x] **工程**：内容管线、服务端单测、真 Nakama 和真 Godot 客户端的端到端、部署脚本冒烟、自动出 APK 和网页版

还没做的：

- [ ] 用手机相机或相册里的现实照片显影
- [ ] 外地只有一条街和一间出租屋
- [ ] iOS（导出预设只有 Android 和 Web）
- [ ] 参赛：CiGA Game Jam / IndiePlay / 腾讯 GWB 游戏创作大赛

## 致谢与声明

品类灵感来自人生模拟 RPG。《同岁》的名字、角色、世界观、美术、音乐音效与全部剧情均为原创（声音全部程序合成，没有采样，见 docs/AUDIO.md）；
「河畔里」是虚构的地方，城市氛围取自天津市区，不涉及真实店铺与品牌。
站姿的底子和几段舞步抽自 CMU 的动作捕捉库（[出处与许可](tools/art/life/README.md)）：The data used in this project was obtained from mocap.cs.cmu.edu. The database was created with funding from NSF EIA-0196217.
