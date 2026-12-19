# 协同任务看板与版本预约表（TASK_BOARD）

> **快照基准**：分支 `ag/wave1-collab-anime3d`（基于 `main@39c7983`）· 更新日期：`2026-12-19`
> **维护规则**：认领、提 PR、合入、跨通道挂单均在本表更新（流程见 [`WORKFLOW.md §3`](WORKFLOW.md)）。

状态图例：`TODO` 待认领 · `IN_PROGRESS` 进行中 · `PR_OPEN` 已有开放 PR · `BLOCKED` 等待前置 · `DONE` 已合入 `main`

负责人标记：`[AG]` Antigravity · `[CLAUDE]` Claude Code · `[CODEX]` Codex · `[HUMAN]` 制作人人工确认

---

## 1. 协议与存档版本预约表（核心锁）

### 1.1 当前线上/主干基准（`main@39c7983` 实测）

| 常量 | 当前值 | 所在文件 | 备注 |
| --- | :---: | --- | --- |
| `PROTOCOL_VERSION` | **`9`** | `server/src/main.ts` | WORLD 增量广播（`dl: 1`） |
| `MIN_CLIENT_PROTOCOL` | **`6`** | `server/src/main.ts` | 主线事件上线门槛 |
| `protocol.gd` `VERSION` | **`9`** | `client/scripts/net/protocol.gd` | 与 `PROTOCOL_VERSION` 强制相等（`arch.test.mjs`） |
| `protocol.gd` `MIN_SERVER` | **`6`** | `client/scripts/net/protocol.gd` | 与服务端兼容下限对应 |
| `LIFE_VERSION` | **`10`** | `server/src/save.ts` | **注意：当前是 10（不是 9）！** v9→v10 已补 `kids: []` |
| `OP` 已占用编号 | `1–13`, `22–24`, `30–31` | `main.ts` / `protocol.gd` | `sendSince` 保障旧客户端兼容 |
| `shader_globals` | `g_wet`, `g_snow`, `g_night` | `client/project.godot` | 禁止日常 PR 运行时新增 |

> **历史速查（防误读）**：`LIFE_VERSION` 独立于 `PROTOCOL_VERSION` 演进——`v2→v3`（`contentVersion`）、`v3→v4`（`growth` 字段）、`v4→v5`（`rest`/`dutyDone`/关口）、`v5→v6`（传承 `legacy`）、`v6→v7`（痕迹/记住的事）、`v7→v8`（一天五段）、`v8→v9`（出生年代与大事）、`v9→v10`（孩子 `kids: []`）。

### 1.2 版本与 OP 号预约队列

| 预约项 | 预约值 | 用途（对应 Spec） | 预约通道 | 占用/状态 | 兼容性策略 |
| --- | :---: | --- | :---: | :---: | --- |
| `PROTOCOL_VERSION` / `protocol.gd VERSION` | **`10`** | 街景双人快捷互动与挥手/呼唤 Ping（[`GAMEPLAY_UPGRADE.md` Spec 1](GAMEPLAY_UPGRADE.md)） | `[CODEX]` | `RESERVED`（未开始编码） | **不抬 `MIN_CLIENT_PROTOCOL`**（仍为 6）；通过 `sendSince(..., 10, ...)` 只发给协议 ≥ 10 客户端，零存档变更 |
| `OP.EMOTE` | **`32`** | 同上（c→s `{kind, target?}` / s→c `{role, kind, tick}`） | `[CODEX]` | `RESERVED` | 需同步写入 `main.ts`（`OP` + `CLIENT_OPS`）与 `protocol.gd`（`EMOTE_SINCE := 10`） |
| `OP` 预留段 | `33–39` | 后续实时社交/轻互动预留 | 公共 | `FREE` | 申请前登记 |
| `LIFE_VERSION` | **`11`** | 阶段「拉钩约定」（[`GAMEPLAY_UPGRADE.md` Spec 2](GAMEPLAY_UPGRADE.md)） | `[CODEX]` + `[CLAUDE]` | `RESERVED`（未开始编码） | `LifeState.promises?: PromiseEntry[]` 为可选字段；`lifeUpgrade` 补 `v10→v11` 空数组兜底，不破坏旧机器人校准 |

---

## 2. 渲染与着色器（`T-VIS-*`）

| 任务 ID | 任务名称 | 负责 | 精确文件范围 | 依赖 | 状态 | 备注 |
| --- | --- | :---: | --- | --- | :---: | --- |
| `T-VIS-01` | 清理 `face_anime.gdshader` / `face.gdshader` 中倒置的 `smoothstep(a, b, x)`（`a > b`） | `[AG]` | `client/shaders/3d/face_anime.gdshader`, `client/shaders/3d/face.gdshader` | 无 | `IN_PROGRESS` | Wave 1 已修清 `face_anime.gdshader` 与 `hair_anime`/`toon` 全部倒置项；仅剩旧原型 `face.gdshader` 待收尾 |
| `T-VIS-02` | 全仓 GLSL `smoothstep` 静态巡检脚本/校验 | `[AG]` / `[CODEX]` | `tools/ci/` 或检查脚本 + `client/shaders/**` | `T-VIS-01` | `TODO` | 防后续回归；确认 `xdog.gdshader` 等 2D shader 也满足 `a < b` |
| `T-VIS-03` | 对齐时段 × 四季日漫色彩键与冷紫/靛蓝阴影色相规则 | `[AG]` | `client/scripts/world3d/stage3d.gd`, `client/shaders/3d/{surface,foliage,post3d,toon}.gdshader` | `ART_BIBLE_ANIME.md` | `PR_OPEN` | PR **`#127`**：手绘光照、三阶树冠、暖桃金 halation 与分时段色表（`qingtou`/`qingchun`/`huiben`） |
| `T-VIS-04` | 天空/水体/远景氛围透视与云层日漫化调优 | `[AG]` | `client/shaders/3d/{anime_sky,river_water}.gdshader`, `client/scripts/world3d/stage3d.gd` | `T-VIS-03` | `PR_OPEN` | PR **`#127`**：新建 `anime_sky.gdshader`（程序化积雨云+星月）并升级 `river_water.gdshader`（去锯齿+星芒高光）；保留 `stage.sky: ProceduralSkyMaterial` 兼容 `river3d.gd` |
| `T-VIS-05` | `post3d.gdshader` 1/4 模糊与灯晕性能优化（无 mipmap） | `[AG]` | `client/shaders/3d/{blur_down,post3d}.gdshader` | `T-VIS-03` | `TODO` | 守住 Android GLES3 帧时间预算（≤ 33ms 目标） |
| `T-VIS-06` | 显影管线（纯新管线，尚未接入游戏） | `[CLAUDE]` | PR `#122`（独立新文件） | 无 | `PR_OPEN` | 队列第 4 位；未接入主流程，零冲突 |
| `T-VIS-07` | 将 `#122` 显影管线接入游戏回忆卡/长卷界面 | `[CLAUDE]` | `client/scripts/main.gd`, `client/scripts/ui/**`, `client/shaders/xdog.gdshader` | `#122`, `#124` | `BLOCKED` | 等待 `#122` 与 `#124` 合入后启动 |

---

## 3. 3D 角色建模与表现（`T-MOD-*`）

| 任务 ID | 任务名称 | 负责 | 精确文件范围 | 依赖 | 状态 | 备注 |
| --- | --- | :---: | --- | --- | :---: | --- |
| `T-MOD-01` | 五阶段日漫比例、3D 鼻梁与下颌线、发丝高光（`hair_anime.gdshader`）与眼神层次打磨 | `[AG]` | `client/scripts/world3d/{kit3d,figure3d}.gd`, `client/shaders/3d/{hair_anime,face_anime,toon}.gdshader` | `T-VIS-01` | `PR_OPEN` | PR **`#127`**：重做小梅双马尾与老年银发、去塑料高光、柔化手肘与纤手；严守 `FIG_SCALE == BODY_3D_K == 1.3` |
| `T-MOD-02` | 挥手/呼唤/拉钩约定/追赶（`did.j`）3D 动作与表情姿态扩展 | `[AG]` | `client/scripts/world3d/figure3d.gd`, `client/scripts/world/actor.gd` | Spec 1/2 定稿 | `TODO` | 同步 `ACT_LOOP` 与 `EMOTE_CELL` |
| `T-MOD-03` | 雨天共伞 3D 道具与双人靠近撑伞视觉 | `[AG]` | `client/scripts/world3d/{figure3d,stage3d}.gd` | Spec 1 | `TODO` | 纯客户端视觉，依据 `weather == "rain"` 与双人距离触发 |
| `T-MOD-04` | 四季日常服饰微变（冬棉袄/围巾、夏短袖/草帽） | `[AG]` | `client/scripts/world3d/figure3d.gd` | `T-MOD-01` | `TODO` | 仅换色与轻量挂件，控制顶点数 |

---

## 4. 3D 场景与环境叙事（`T-SCN-*`）

| 任务 ID | 任务名称 | 负责 | 精确文件范围 | 依赖 | 状态 | 备注 |
| --- | --- | :---: | --- | --- | :---: | --- |
| `T-SCN-00` | 存量 7 张 3D 场景基座（`street`, `building`, `river`, `primary`, `middle`, `across`, `market`） | `[AG]` | `client/scripts/world3d/{street,building,river,primary,middle,across,market}3d.gd` | — | `DONE` | 已在 `main@39c7983` |
| `T-SCN-01` | 楼里、小学、中学合批并进 `set3d` | `[CLAUDE]` | `client/scripts/main.gd`, `client/scripts/world3d/{set3d,building3d,middle3d,primary3d}.gd` | `#123` | `PR_OPEN` | PR **`#121`**（队列第 2 位） |
| `T-SCN-08` | **Wave 1** 新增 `park`（公园）实时 3D 场景 | `[AG]` | `client/scripts/world3d/park3d.gd`, `stage3d.gd`（懒加载注册）, `unit_world3d.gd`, `unit_flat_idle.gd` | 无 | `PR_OPEN` | PR **`#127`**（待 Godot 导入补 `.uid`）；拱门、湖岸木船、静波亭、广场器材 |
| `T-SCN-09` | **Wave 1** 新增 `seaside`（海边）实时 3D 场景 | `[AG]` | `client/scripts/world3d/seaside3d.gd`, `stage3d.gd`, `unit_world3d.gd`, `unit_flat_idle.gd` | 无 | `PR_OPEN` | PR **`#127`**（待 Godot 导入补 `.uid`）；海堤摊、沙滩伞、礁石洼、栈桥、招待所 |
| `T-SCN-10` | **Wave 1** 新增 `village`（乡下）实时 3D 场景 | `[AG]` | `client/scripts/world3d/village3d.gd`, `stage3d.gd`, `unit_world3d.gd` | 无 | `PR_OPEN` | PR **`#127`**（待 Godot 导入补 `.uid`）；村口、姥姥院与土炕、玉米地、河沟、晒场 |
| `T-SCN-11` | **Wave 2** 新增 `newhome`（新家）实时 3D 场景 | `[AG]` | `client/scripts/world3d/newhome3d.gd` + `.uid`, `stage3d.gd` | Wave 1 + Spec 3 | `TODO` | 屋里/电梯间/花园/阳台望河，埋老厂红砖伏笔 |
| `T-SCN-12` | **Wave 2** 新增 `hospital`（医院）实时 3D 场景 | `[AG]` | `client/scripts/world3d/hospital3d.gd` + `.uid`, `stage3d.gd` | Wave 1 | `TODO` | 挂号大厅、走廊开水房（白气）、病房三床与折叠椅；全室内 `_dry()` |
| `T-SCN-13` | **Wave 2** 新增 `away`（外地）实时 3D 场景 | `[AG]` | `client/scripts/world3d/away3d.gd` + `.uid`, `stage3d.gd` | Wave 1 | `TODO` | 车站/学校/夜市/上班地/邮局绿信筒；气质与河畔里反着画 |
| `T-SCN-14` | **Wave 2** 新增 `rental`（出租屋）实时 3D 场景 | `[AG]` | `client/scripts/world3d/rental3d.gd` + `.uid`, `stage3d.gd` | Wave 1 | `TODO` | 十平小屋+四灶眼公用厨房；全室内 `_dry()` |
| `T-SCN-15` | 3D 家居记忆/本事/老物件陈列（Spec 3） | `[AG]` | `client/scripts/world3d/{building3d,newhome3d}.gd` | `#121`, `T-SCN-11` | `TODO` | 只读 `homes`/`skills`/`legacy`/`flags`，**零服务端改动** |
| `T-SCN-16` | 四季 3D 街景奇观（Spec 4：风筝、冰棍车、楼顶西瓜、大白菜板车、海河冰车、过年红灯笼） | `[AG]` | `client/scripts/world3d/{street3d,river3d,roof3d,set3d}.gd` | `T-SCN-01` | `TODO` | 客户端按季节/回合驱动，控灯数 ≤ 8、遵守 `tianjin_style.md` |

---

## 5. 音频与空间声景（`T-AUD-*`）

| 任务 ID | 任务名称 | 负责 | 精确文件范围 | 依赖 | 状态 | 备注 |
| --- | --- | :---: | --- | --- | :---: | --- |
| `T-AUD-01` | 电影级 OST 编曲与 DSP 质感提升（保持 D 宫五声主题与青拨梅吟结构） | `[AG]` | `tools/audio/tongsui_audio/{music,inst,dsp}.py` | 无 | `PR_OPEN` | PR **`#127`**：`hall_reverb`/`warmth`/`humanize`/`windchime` + 钢琴/弦乐/木吉他精修；待有 `numpy`/`scipy`/`ffmpeg` 环境重烘 `client/audio/music/*.ogg` 并跑 `analyze.py` |
| `T-AUD-02` | Wave 1 新增 3 图空间声景补齐（`park`, `seaside`, `village`） | `[AG]` | `tools/audio/tongsui_audio/amb.py`, `client/audio/{amb,soundscape.json}` | `T-SCN-08..10` | `TODO` | 湖水/写水字、海浪/鸥鸣、玉米地蝉鸣与夏夜蛙虫 |
| `T-AUD-03` | Wave 2 新增 4 图空间声景补齐（`newhome`, `hospital`, `away`, `rental`） | `[AG]` | `tools/audio/tongsui_audio/amb.py`, `client/audio/{amb,soundscape.json}` | `T-SCN-11..14` | `TODO` | 电梯/空调、开水房/大厅回声、异乡夜市/车站、公用灶台 |
| `T-AUD-04` | Wave 2 新玩法 SFX 合成（挥手呼唤、拉钩约定、`did.j`「TA 来了」） | `[AG]` | `tools/audio/tongsui_audio/sfx.py`, `client/audio/sfx/**`, `client/scripts/audio/audio_director.gd` | Spec 1/2/5 | `TODO` | 遵守纸/木头/印泥材料语言，无廉价电子音 |
| `T-AUD-05` | 配合 `#124` 结局长卷一生回放的音频过渡打磨 | `[AG]` / `[CLAUDE]` | `client/scripts/audio/**` | `#124` | `BLOCKED` | 等待 `#124` 合入后评审混音曲线 |
| `T-AUD-06` | 真人戴耳机试听与分轨响度精调 | `[HUMAN]` + `[AG]` | `client/scripts/audio/mix_table.gd`, `client/audio/soundscape.json`, `docs/AUDIO.md §9` | `T-AUD-01..04` | `TODO` | 弥补程序合成无耳缺陷，Wave 3 发行前必做 |

---

## 6. 玩法机制与 UI（`T-GP-*`）

| 任务 ID | 任务名称 | 负责 | 精确文件范围 | 依赖 | 状态 | 备注 |
| --- | --- | :---: | --- | --- | :---: | --- |
| `T-GP-01` | 街景双人快捷互动与挥手/呼唤 Ping（Spec 1） | `[CODEX]` | `server/src/main.ts`, `client/scripts/net/protocol.gd`, `client/scripts/net/lifeline_client.gd`, `client/scripts/ui/**` | 预约 `PROTOCOL_VERSION=10` / `OP.EMOTE=32` | `TODO` | 含冷却限流、屏外脉冲提醒、零存档变更；可配合 `T-MOD-02/03` |
| `T-GP-02` | 阶段「拉钩约定」核心规则与存档升级（Spec 2） | `[CODEX]` + `[CLAUDE]` | `server/src/promise.ts`（新）, `server/src/save.ts`, `server/src/sim.ts`, `client/scripts/ui/{life_scroll,day_card}.gd` | 预约 `LIFE_VERSION=11` | `TODO` | 可选字段 `LifeState.promises`，零破坏旧机器人校准，长卷盖印 |
| `T-GP-03` | 结局长卷一生回放 | `[CLAUDE]` | 音频、`client/scripts/main.gd`, `client/scripts/ui/life_scroll.gd`, 回放 UI | `#121`, `#119` | `PR_OPEN` | PR **`#124`**（队列第 5 位） |
| `T-GP-04` | `did.j`「TA 来了」独立爽感印章与反馈（Spec 5） | `[CLAUDE]` | `client/scripts/ui/juice.gd`, `docs/JUICE.md` | `#124` | `TODO` | 源头见 `docs/JUICE.md §以后` |
| `T-GP-05` | 关口纸带本事「提前预告」（18 岁起提前露一回，Spec 5） | `[CLAUDE]` / `[CODEX]` | `server/src/skill.ts`, `client/scripts/ui/goal_panel.gd` | `#119` | `TODO` | 源头见 `docs/SKILLS.md §八` |
| `T-GP-06` | 成年期节奏优化评估与调参（45 岁前空日子过稀，Spec 5） | `[CODEX]` + `[CLAUDE]` | `content/rules.yaml` 或 `server/src/story.ts` + `tools/sprint.mjs` | `T-ENG-03` | `TODO` | 需先稳定 `sprint.mjs` 随机复现性再做 A/B |
| `T-GP-07` | 需求圆表满格轻闪与整段 `worldFinish` 学成飘字 | `[CLAUDE]` | `client/scripts/ui/{hud,juice}.gd`, `server/src/world.ts` | `#119` | `TODO` | 见 `docs/JUICE.md §以后` 与 `docs/SKILLS.md §八` |

---

## 7. 叙事内容与文档（`T-CNT-*`）

| 任务 ID | 任务名称 | 负责 | 精确文件范围 | 依赖 | 状态 | 备注 |
| --- | --- | :---: | --- | --- | :---: | --- |
| `T-CNT-01` | 文档对齐现状（README / TECH / `protocol.gd` 注释） | `[CLAUDE]` | `README.md`, `docs/TECH.md`, `client/scripts/net/protocol.gd`（注释） | 无 | `PR_OPEN` | PR **`#123`**（队列第 1 位） |
| `T-CNT-02` | 小时候学的四样本事：字、琴、算盘、长跑 | `[CLAUDE]` | `content/**`, `server/src/**`, `client/scripts/**`, `docs/SKILLS.md` | `#121` | `PR_OPEN` | PR **`#119`**（队列第 3 位） |
| `T-CNT-03` | Wave 1 新 3D 地图专属事件扩充（`park`, `seaside`, `village`） | `[CLAUDE]` | `content/events/places/{park,seaside,village}.yaml`, 生成产物 | `#119` | `TODO` | 按 Spec 5 规范，必过 `npm run lint:text` 与 `variety.mjs` |
| `T-CNT-04` | Wave 2 新 3D 地图专属事件扩充（`newhome`, `hospital`, `away`, `rental`） | `[CLAUDE]` | `content/events/places/{newhome,hospital,away,rental}.yaml`, 生成产物 | `T-CNT-03` | `TODO` | 按 Spec 5 规范，注意 `old` 阶段正文 ≤ 30 字上限 |
| `T-CNT-05` | 老事件与 `remembered.yaml` 接入本事（`sk_*`）与一生小结补齐 | `[CLAUDE]` | `content/events/**`, `content/remembered.yaml`, `content/endings.yaml` | `#119` | `TODO` | 见 `docs/SKILLS.md §八`（外语/电脑/会计证/等级证/太极） |
| `T-CNT-06` | `promises`（拉钩约定）文本池编写与文风校验 | `[CLAUDE]` | `content/promises.yaml`（新）或 `content/duet.yaml` | `T-GP-02` | `TODO` | 严守克制白描，不抒情、不用烂梗 |

---

## 8. 工程、治理与质量基建（`T-ENG-*`）

| 任务 ID | 任务名称 | 负责 | 精确文件范围 | 依赖 | 状态 | 备注 |
| --- | --- | :---: | --- | --- | :---: | --- |
| `T-ENG-01` | Wave 1 三 AI 协同治理体系与总升级设计文档 | `[AG]` | `AGENTS.md`, `CLAUDE.md`, `docs/collab/{WORKFLOW,MASTER_PLAN,TASK_BOARD,ART_BIBLE_ANIME,GAMEPLAY_UPGRADE}.md` | 无 | `PR_OPEN` | PR **`#127`**，零文件重叠于 `#119–#124` |
| `T-ENG-02` | 排查与巩固 goja 冻结全局对象静态护栏（防模块对象加键） | `[CODEX]` | `server/test/arch.test.mjs` | 无 | `TODO` | 覆盖 `skill.ts` / `promise.ts` 等新模块 |
| `T-ENG-03` | 修复 `sprint.mjs` / `playthrough.mjs` 同种子结果漂移 | `[CODEX]` | `tools/sprint.mjs`, `tools/playthrough.mjs` | 无 | `TODO` | 源头见 `docs/SKILLS.md §八`，为 `T-GP-06` 前置 |
| `T-ENG-04` | Android GLES3 真机性能/显存/回退阈值（`SLOW_MS=45`）实测 | `[CODEX]` + `[AG]` | `tools/shots/perf3d.gd`, `client/scripts/world3d/stage3d.gd` | 14/14 3D 完成 | `TODO` | 测 20:9 长屏、发热降频与自动退 2D 体验 |
| `T-ENG-05` | `npm run lint:text` 接入 CI PR 提醒或门禁 | `[CODEX]` | `.github/workflows/build.yml` | 无 | `TODO` | 先作为 warn 或针对改到 `content/**` 的 PR 执行 |
| `T-ENG-06` | `build.yml` 与 `web.yml` 适配 14 张 3D 场景包体与加载耗时巡检 | `[CODEX]` | `.github/workflows/{build,web}.yml`, `web/build.sh` | Wave 2 完成 | `TODO` | 确认 APK / Web 分块上限未越界 |
