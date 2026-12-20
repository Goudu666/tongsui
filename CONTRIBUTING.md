# 怎么给《同岁》提改动

文档地图在 [docs/README.md](docs/README.md)，技术方案在 [docs/TECH.md](docs/TECH.md)。这一份只讲流程和「改这类东西要动哪几处」。
三个 AI（Antigravity、Claude Code、Codex）谁管哪块、哪些文件容易撞、协议和存档版本怎么预约，在 [docs/collab/WORKFLOW.md](docs/collab/WORKFLOW.md) 和 [docs/collab/TASK_BOARD.md](docs/collab/TASK_BOARD.md)；两边说法不一样时以 `docs/collab/` 为准，然后把这一份改过来。

## 流程

1. **从最新的 main 开分支。** 一个分支只做一件事。
2. **PR 要小。** 一个 PR 能用一句话说清做了什么。重构和改行为分开提：搬家的 PR 不改逻辑，改逻辑的 PR 不搬家。
3. **CI 全绿才合。** `build` 和 `web` 两条流水线都要过。红了先修，不跳过、不注释掉测试。
   自己的 PR 绿了自己合，不用等 Goudu 点（2026-12-20 定的）；跨分支一起解决冲突时照 [协作流程第 6 节](docs/collab/WORKFLOW.md#6-三条分支怎样合进主线) 指定集成分支。和 main 冲突了，由开这个 PR 的那条线自己解。
4. **改了规则、协议、存档、CI，在同一个 PR 里改文档。** 哪份文档对应哪块代码见 [docs/README.md](docs/README.md)。
5. **几条线同时在改时**，动手前先看开着的 PR 碰了哪些文件。`client/scripts/main.gd`、`server/src/room.ts`、`server/src/world.ts` 最容易撞。

## 提交信息

- 作者和邮箱填 `Goudu666 <18920576017@163.com>`（项目规则，2026-12-20 起）。代理提交前运行 `bash tools/ci/agent_identity.sh` 设置并核对当前仓库的署名。
- 用中文，第一行说「做了什么、为什么」，像这个仓库里已有的提交那样写。例：`3D 图的搭法脚本用到再读：启动时少解析两百多毫秒`。
- 正文写清楚读代码看不出来的东西：量出来的数、试过不走的路、留下的尾巴。
- 不写「修复 bug」「更新代码」这种看不出内容的话。

## 推之前在本地跑什么

```bash
npm run content          # 改了 content/ 必跑：校验，并重新生成两端数据（生成的文件要一起提交）
npm run server:test      # 改了 server/ 或 content/ 必跑：编译 + 全部服务端测试 + 一条通关
npm run lint             # 改了 server/src、tools、web 必跑：静态检查，只查写出来多半是笔误的
GODOT=godot bash tools/ci/client_unit.sh     # 改了 client/ 必跑：客户端单测
node server/test/run.mjs arch story          # 只跑某几个测试文件
```

测试没过时，修的过程中只重跑没过的那几个；全过了再整套跑一遍。

## 改这类东西，要动哪几处

### 加或改一个事件

1. 写在 `content/events/` 下对应的文件里，格式见 [docs/TECH.md](docs/TECH.md)「内容格式」，文风见 [docs/tianjin_style.md](docs/tianjin_style.md)。
2. `node tools/check-events.mjs <改过的文件>`：字数、方言预算、有没有得选。
3. `npm run content`，把 `client/data/content.json` 和 `server/src/content.generated.ts` 一起提交。
4. `npm run server:test`。`story.test.mjs` 会查每个事件、每个结局都走得到。
5. 事件的 id 不要改、不要删：存档、长卷、传承都按 id 引用。被主线取代的旧随机事件，用主线事件的 `replaces` 把它挤出随机池（见 TECH.md「主线」）。

### 加一张图

1. `content/maps/<图>.yaml`：宽、楼层、解锁条件、地点、出口、互动点。落脚点 200 像素内要有回头的出口，同层两个出口至少隔 220，构建时会查。
2. 这张图上的支线事件放 `content/events/places/<图>.yaml`。
3. 2D 底图由 `tools/art/scenes.py` 印（见 [tools/art/README.md](tools/art/README.md)）。
4. 要实时 3D：写一个 `client/scripts/world3d/<图>3d.gd`，从 `set3d.gd` 派生，登记进 `stage3d.gd` 的 `BUILDERS`。不写也能玩，走 2D。

### 改数值

数都在 `content/rules.yaml`、`content/tracks.yaml`、`content/events/milestones.yaml`。测试只钉规则的形状（谁高谁低），不钉具体的数。改完跑：

```bash
npm run balance                 # 1200 条人生的成长曲线、寿命、结局分布
node tools/paths.mjs            # 十二种活法各有多少人够得着每条线
node tools/eras.mjs --check     # 改了年代内容时
```

### 加一条服务端规则

1. 规则写成纯函数，放 `server/src/` 下自己的文件，文件头写清管什么、被谁在哪儿调用。**只有五个壳文件（`main.ts`、`store.ts`、`rpc.ts`、`room_view.ts`、`room.ts`）可以碰 `nkruntime`。** 新消息在 `room.ts` 的 `roomHandle` 里收，新 RPC 写在 `rpc.ts`、在 `main.ts` 的 `InitModule` 里注册。
2. 状态只能放在 `LifeState` 里，不能放模块级变量或闭包。`arch.test.mjs` 的「存档往返」会查。
3. 随机数只用 `LifeState` 里的那个（同种子可复现），不用 `Math.random`，不读系统时间。
4. 测试放 `server/test/<名字>.test.mjs`，`run.mjs` 会自动跑到。
5. 在 [docs/TECH.md](docs/TECH.md) 的服务端模块表里加一行；玩法有设计说明的，写进 `docs/`。

### 改存档结构（`LifeState`）

1. `server/src/save.ts`：`LIFE_VERSION` 加一，在 `lifeUpgrade` 里补一段从上一版升上来的代码。
2. 新字段如果存的是内容里的 id（事件、行动、点位），在 `lifeRepair` 里加一条：内容改了以后把悬空的引用摘掉。
3. 可选字段、用到才建、旧存档没有也不出错的，可以不升版本，但要在类型注释里写明。
4. 给升级写测试（参照 `growth.test.mjs`、`legacy.test.mjs` 里的存档升级）。

### 改房间协议

1. 两边一起改：`server/src/main.ts` 的 `OP` 和 `client/scripts/net/protocol.gd`。`arch.test.mjs` 逐项比对，只改一边会挂。
2. 改了消息的含义，或加了客户端必须懂的东西：`PROTOCOL_VERSION`（服务器）和 `VERSION`（客户端）一起加一，在 `main.ts` 那段版本注释里记一行这一版变了什么。
3. 新消息只发给认识它的安装包：用 `sendSince`。旧安装包确实不能用了，才提高 `MIN_CLIENT_PROTOCOL`。
4. 更新 [docs/TECH.md](docs/TECH.md) 的「房间协议」表。

### 加客户端界面

1. 写成 `client/scripts/ui/` 下独立的脚本，由 `main.gd` 调用。`main.gd` 已经太大，不要再往里加整页的界面。要回头用 `main` 的部件和状态的，照 `ui/lobby_pages.gd` 的写法：`extends RefCounted`，拿着 `var m: Node`，`main.gd` 的 `_ready` 里 `new(self)`。`m.xxx` 写错了编译器不报，`client/tests/unit_main_refs.gd` 会报。
2. 客户端不做结算。要显示的数由服务器在 WORLD、SNAPSHOT、LOG 里给。
3. `client/scripts/net/` 不引用界面和世界的脚本。目录之间谁能引用谁见 `server/test/boundary.test.mjs` 的 `ALLOWED`，要加新的引用先改那张表。
4. 版面守 [docs/UI.md](docs/UI.md) 和 TECH.md「横屏版面」：不写死 1920，贴边的东西让开刘海。
5. 单测按 `client/tests/unit_<名字>.gd` 命名，`extends SceneTree`，失败时 `quit(1)`，CI 会自动跑到。日志里出现 `SCRIPT ERROR` 或 `SHADER ERROR` 也算没过：着色器写错了 Godot 不会停，只是用它的东西变成白模。

### 改 CI 或部署

- 流水线在 `.github/workflows/`，脚本在 `tools/ci/` 和 `deploy/`。脚本要能在本地照样跑，不把逻辑写死在 YAML 里。
- 改了 `deploy/` 下的脚本，`bash deploy/ci-smoke.sh --module server/build/index.js` 会把安装、备份、恢复、更新全流程跑一遍。

## 不要做的

- 不手改生成的文件：`client/data/*.json`、`server/src/content.generated.ts`。
- 不提交密钥：`deploy/.env`、正式签名的 keystore。仓库里唯一的 keystore 是公开的调试签名。
- 不为了让 CI 变绿去跳过、删掉或放宽一个测试。测试和现实对不上时，先弄清是谁错了。
