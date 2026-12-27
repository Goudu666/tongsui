# 协同任务看板与版本预约表（TASK_BOARD）

> **集成基准** `codex/hepanli`，含 #119、#128 和 #129。分支实际合入状态以 GitHub 为准。
> **维护规则**：认领、提 PR、合入、跨通道挂单均在本表更新（流程见 [`WORKFLOW.md §3–§4`](WORKFLOW.md)）。

状态图例：`TODO` 待认领 · `IN_PROGRESS` 进行中 · `PR_OPEN` 已有开放 PR · `BLOCKED` 等待前置 · `DONE` 已合入 `main`

负责人标记：`[AG]` Antigravity · `[CLAUDE]` Claude Code · `[CODEX]` Codex · `[HUMAN]` 制作人人工确认

---

## 1. 协议与存档版本预约表（核心锁）

### 1.1 当前代码基准

| 常量 | 当前值 | 所在文件 | 备注 |
| --- | :---: | --- | --- |
| `PROTOCOL_VERSION` | **`11`** | `server/src/main.ts` | 打招呼使用 `OP.EMOTE = 33`，一二三占用 `OP.TANDEM = 32`、`TANDEM_SINCE_PROTOCOL = 10` |
| `MIN_CLIENT_PROTOCOL` | **`6`** | `server/src/main.ts` | 主线事件上线门槛 |
| `protocol.gd` `VERSION` | **`11`** | `client/scripts/net/protocol.gd` | 与 `PROTOCOL_VERSION` 强制相等（`arch.test.mjs`） |
| `protocol.gd` `MIN_SERVER` | **`6`** | `client/scripts/net/protocol.gd` | 与服务端兼容下限对应 |
| `LIFE_VERSION` | **`12`** | `server/src/save.ts` | v11→v12 补 `abode`（两个人各生在哪张图上，`birth.ts`） |
| `OP` 已占用编号 | `1–13`, `22–24`, `30–51` | `main.ts` / `protocol.gd` | `32 = TANDEM, 33 = EMOTE, 34 = PROMISE, 35 = HABIT, 36 = PHOTO, 37 = KNOCK, 38 = SEALED, 39 = DUO, 40 = FOCUS, 41 = GATE, 42 = ASIDE, 43 = KEEP, 44 = WALK, 45 = NATURE, 46 = TALK, 47 = NICK, 48 = BACK, 49 = TELL, 50 = SIDE, 51 = PURSUIT`（34、35、40 只有 c→s，`WORLD.promise` / `WORLD.habits` / `WORLD.photo` / `WORLD.focus` 在才发，37 看 `WORLD.knock`，38 看快照里有没有 `life.sealed`，39 看事件里有没有 `duo`，43 看快照里有没有 `life.keep`，44 看 `WORLD.walk`，45 看 `life.said`，46 看 `WORLD.talk`，47、48 看收没收到过 `view`，都没有抬协议）；`sendSince` 保障旧客户端兼容 |
| `shader_globals` | `g_wet`, `g_snow`, `g_night` | `client/project.godot` | 禁止日常 PR 运行时新增 |

> **历史速查（防误读）**：`LIFE_VERSION` 独立于 `PROTOCOL_VERSION` 演进——`v2→v3`（`contentVersion`）、`v3→v4`（`growth` 字段）、`v4→v5`（`rest`/`dutyDone`/关口）、`v5→v6`（传承 `legacy`）、`v6→v7`（痕迹/记住的事）、`v7→v8`（一天五段）、`v8→v9`（出生年代与大事）、`v9→v10`（孩子 `kids: []`）、`v10→v11`（拉钩 `promises: []`）、`v11→v12`（住处 `abode`）。

### 1.2 版本与 OP 号预约队列

| 预约项 | 预约值 | 用途（对应 Spec） | 预约通道 | 占用/状态 | 兼容性策略 |
| --- | :---: | --- | :---: | :---: | --- |
| `PROTOCOL_VERSION` / `protocol.gd VERSION` | **`11`** | 街景双人快捷互动与挥手/呼唤 Ping（[`GAMEPLAY_UPGRADE.md` Spec 1](GAMEPLAY_UPGRADE.md)） | `[CODEX]` | `PR_OPEN` | **不抬 `MIN_CLIENT_PROTOCOL`**（仍为 6）；通过 `sendSince(..., 11, ...)` 只发给协议 ≥ 11 客户端，零存档变更 |
| `OP.EMOTE` | **`33`** | 同上（c→s `{kind}` / s→c `{role, kind, map, x, tick}`） | `[CODEX]` | `PR_OPEN` | 需同步写入 `main.ts`（`OP` + `CLIENT_OPS` + `EMOTE_SINCE_PROTOCOL = 11`）与 `protocol.gd`（`EMOTE := 33` + `EMOTE_SINCE := 11`） |
| `OP.PROMISE` | **`34`** | 拉钩约定（[`PROMISE.md`](../PROMISE.md)，c→s `{id}`） | `[CLAUDE]` | `DONE` | 不抬 `PROTOCOL_VERSION`：摆着的钩在 `WORLD.promise`（可选字段），旧服务器不发，新客户端就不发 34 |
| `OP.HABIT` | **`35`** | 挑习惯（[`HABIT.md`](../HABIT.md)，c→s `{id}`） | `[CLAUDE]` | `DONE` | 不抬 `PROTOCOL_VERSION`、不抬 `LIFE_VERSION`：`WORLD.habits`、`Person.habits` 都是可选字段 |
| `OP.PHOTO` | **`36`** | 合影（`photo.ts`，[`UI.md`](../UI.md)「拍照模式」）：叫一声、点头才摆，按了快门把「底片」（镜头、钟点、姿势几个数）发给对方，两台机器各洗一张；记在房间上，不进存档 | `[CLAUDE]` | `DONE` | 不抬 `PROTOCOL_VERSION`、不抬 `LIFE_VERSION`：照 `HABIT` 的办法，WORLD 带着才发 |
| `OP.KNOCK` | **`37`** | 敲三下（[`KNOCK.md`](../KNOCK.md)，c→s `{i, o}` / `{ready}`，s→c `{role, i, o}` / `{role, done, what, gaps}`） | `[CLAUDE]` | `DONE` | 不抬 `PROTOCOL_VERSION`、不抬 `LIFE_VERSION`：`WORLD.knock`、`LifeState.knock`、`PastLife.knock` 都是可选字段 |
| `OP.SEALED` | **`38`** | 封着的一行字（[`SEALED.md`](../SEALED.md)，双向） | `[CLAUDE]` | `DONE` | 不抬 `PROTOCOL_VERSION`、不抬 `LIFE_VERSION`：`LifeState.sealed` 是可选字段；快照里没有这一栏，客户端就不发 38 |
| `OP.FOCUS` | **`40`** | 定心思、日子自己过（[`FOCUS.md`](../FOCUS.md)，c→s `{id｜on｜mine｜join｜hold}`） | `[CLAUDE]` | `DONE` | 不抬 `PROTOCOL_VERSION`、不抬 `LIFE_VERSION`：`WORLD.focus`、`Person.focus / focused` 都是可选字段 |
| `OP.DUO` | **`39`** | 双人戏（[`DUET.md`](../DUET.md) 第七节，双向） | `[CLAUDE]` | `DONE` | 不抬 `PROTOCOL_VERSION`、不抬 `LIFE_VERSION`：事件里带着可选的 `duo` 才用 |
| `OP.GATE` | **`41`** | 投胎推门：按着、松手转给对门（不进存档，没有抬协议） | `[CLAUDE]` | `DONE` | `server/src/room.ts` |
| `OP.KEEP` | **`43`** | 留一天（[`KEEP.md`](../KEEP.md)，c→s `{ch, turn}`，s→c `{list}`） | `[CLAUDE]` | `DONE` | 不抬 `PROTOCOL_VERSION`、不抬 `LIFE_VERSION`：`LifeState.keep` 是可选字段，快照里有才发 |
| `OP.ASIDE` | **`42`** | 插一手（[`DUET.md`](../DUET.md) 第八节，双向） | `[CLAUDE]` | `DONE` | 不抬 `PROTOCOL_VERSION`、不抬 `LIFE_VERSION`：事件里带着可选的 `aside` 才用；要新号从 46 起，先登记 |
| `OP.WALK` | **`44`** | 两个人一起走（[`DUET.md`](../DUET.md) 第九节，双向） | `[CLAUDE]` | `DONE` | 不抬 `PROTOCOL_VERSION`、不进存档：`WORLD.walk` 在才用 |
| `OP.NATURE` | **`45`** | 性子：互相说说对方是个什么样的人（[`NATURE.md`](../NATURE.md)，双向） | `[CLAUDE]` | `DONE` | 不抬 `PROTOCOL_VERSION`、不抬 `LIFE_VERSION`：`Person.nature`、`LifeState.said` 都是可选字段 |
| `OP.TALK` | **`46`** | 商量着来、一人半句、猜拳（[`DUET.md`](../DUET.md) 第十节，双向） | `[CLAUDE]` | `DONE` | 不抬 `PROTOCOL_VERSION`、不抬 `LIFE_VERSION`：`WORLD.talk` 在才发 `ready`，两边都 `ready` 才开；`PendingEvent.talk`、`WorldState.fate.side`、`DuetState.talk`、`LogEntry.talk` 都是可选字段 |
| `OP.NICK` | **`47`** | 互相起外号（[`PRANK.md`](../PRANK.md)，双向） | `[CLAUDE]` | `DONE` | 不抬 `PROTOCOL_VERSION`、不抬 `LIFE_VERSION`：`LifeState.nick`、`PastLife.nick` 都是可选字段 |
| `OP.BACK` | **`48`** | 背后贴条（[`PRANK.md`](../PRANK.md)，双向；纸只告诉贴的人） | `[CLAUDE]` | `DONE` | 不抬 `PROTOCOL_VERSION`、不抬 `LIFE_VERSION`：`LifeState.back` 是可选字段，发给背着纸的那边之前摘掉 |
| `OP.TELL` | **`49`** | 亲口告诉 TA（[`TELL.md`](../TELL.md)，双向） | `[CLAUDE]` | `DONE` | 不抬 `PROTOCOL_VERSION`、不抬 `LIFE_VERSION`：`LifeState.tell`、`LogEntry.told` 都是可选字段；快照里有 `life.tell` 这一栏才发，两边都说过 `hi` 才压着不揭晓 |
| `OP.PURSUIT` | **`51`** | 爱好：点一下就一直做下去，岁数停着（[`PURSUITS.md`](../PURSUITS.md)，双向） | `[CLAUDE]` | `ACTIVE` | 不抬 `PROTOCOL_VERSION`、不抬 `LIFE_VERSION`：`WORLD.free` 在才发。52 到 56 原来约给自由日子、对打、音乐、读书、画画，12-27 改成不做亲手操作的玩法以后都退回来了 |
| `OP.SIDE` | **`50`** | 两台手机拼一片天（样机，`docs/SIDE.md`，双向）：指尖在缝上碰一下、对时、流星、连线。只转给对门，记在房间上，不进存档 | `[CLAUDE]` | `DONE` | 不抬 `PROTOCOL_VERSION`、不抬 `LIFE_VERSION`：服务器回了 `hi` 才算认得，旧服务器不回，点开四秒没回音就换成一台机器上看两半的样子。46 到 49 留给「商量着来」「起外号」「背后贴条」「亲口告诉 TA」（建议号，动手的线自己来登记） |
| `LIFE_VERSION` | **`12`** | 投胎定家境和住处（[`BIRTH.md`](../BIRTH.md)） | `[CLAUDE]` | `DONE` | `LifeState.abode: {qing, mei}`；`v11→v12` 两人都补成 `building`，`lifeRepair` 补 `p_door` 等标记。协议不动，新字段都是可选的 |
| `LIFE_VERSION` | **`11`** | 阶段「拉钩约定」（[`GAMEPLAY_UPGRADE.md` Spec 2](GAMEPLAY_UPGRADE.md)） | `[CLAUDE]` | `DONE` | `LifeState.promises: PromiseEntry[]`；`lifeUpgrade` 补 `v10→v11` 空数组，`lifeRepair` 处理指空的钩；影子和机器人不拉钩，同种子人生一步不差 |

---

## 2. 渲染与着色器（`T-VIS-*`）

| 任务 ID | 任务名称 | 负责 | 精确文件范围 | 依赖 | 状态 | 备注 |
| --- | --- | :---: | --- | --- | :---: | --- |
| `T-VIS-01` | 清理 `face_anime.gdshader` / `face.gdshader` 中倒置的 `smoothstep(a, b, x)`（`a > b`） | `[AG]` | `client/shaders/3d/face_anime.gdshader`, `client/shaders/3d/face.gdshader` | 无 | `DONE` | Wave 1 已修清 `face_anime.gdshader` 与 `hair_anime`/`toon` 全部倒置项（`#127` 已合入）；Wave 2 收尾旧原型 `face.gdshader` |
| `T-VIS-02` | 全仓 GLSL `smoothstep` 静态巡检脚本/校验 | `[AG]` | `tools/check-shaders.mjs`, `client/shaders/**` | `T-VIS-01` | `DONE` | Wave 2 新增 `tools/check-shaders.mjs`，覆盖 3D 与 2D shader（含 `xdog.gdshader`）确保 `a < b` 防回归 |
| `T-VIS-03` | 对齐时段 × 四季日漫色彩键与冷紫/靛蓝阴影色相规则 | `[AG]` | `client/scripts/world3d/stage3d.gd`, `client/shaders/3d/{surface,foliage,post3d,toon}.gdshader` | `ART_BIBLE_ANIME.md` | `DONE` | 已随 PR **`#127`** 合入 `main`（`14c388b`） |
| `T-VIS-04` | 天空/水体/远景氛围透视与云层日漫化调优 | `[AG]` | `client/shaders/3d/{anime_sky,river_water}.gdshader`, `client/scripts/world3d/stage3d.gd` | `T-VIS-03` | `DONE` | 已随 PR **`#127`** 合入 `main`（`14c388b`） |
| `T-VIS-05` | `post3d.gdshader` 1/4 模糊与灯晕性能优化（无 mipmap） | `[AG]` | `client/shaders/3d/{blur_down,post3d}.gdshader` | `T-VIS-03` | `TODO` | 守住 Android GLES3 帧时间预算（≤ 33ms 目标） |
| `T-VIS-06` | 显影管线 | `[CLAUDE]` | 独立新文件（三遍可分离 XDoG + 青梅挂网套印） | 无 | `DONE` | #122 已合入，#128 使用于街景留影 |
| `T-VIS-07` | 将 `#122` 显影管线接入游戏回忆卡/长卷界面 | `[CLAUDE]` | `client/scripts/main.gd`, `client/scripts/ui/**`, `client/shaders/xdog.gdshader` | `#122`, `#124` | `TODO` | 已接入街景留影，长卷回忆卡待接 |
| `T-VIS-08` | 剧情镜头：约定、和好、分开、重场戏、头一回到一个地方切成真正的镜头，切在音乐的小节头上 | `[CLAUDE]` | `client/scripts/world3d/{shots3d,director3d,cine_plan}.gd`, `client/scripts/ui/{cine_ui,drama_ui}.gd`, `tools/shots/cine.gd` | 无 | `DONE` | 见 [`CINEMA.md`](../CINEMA.md)。不动协议、不动存档 |
| `T-VIS-09` | 平常走路也看得清脸：头占画面从 6.7% 到 10.4%，镜头往前走、两个人都框住、歇久了退开看风景 | `[CLAUDE]` | `client/scripts/world/world_view.gd`（`PUSH_*`）, `client/scripts/world3d/stage3d.gd`（`usual_eye`）, `tools/shots/walkcam.gd` | `T-VIS-08` | `DONE` | 规矩在 `docs/STAGE3D.md`「平常就看得清脸」 |
| `T-VIS-36` | **给 Pt.2 的单子**：体育的动作。现在借的是现成的：乒乓球借体校训练，篮球借踢球，游泳借下河学游泳。想要：乒乓球挥拍（正手、反手、弯腰捡球）、篮球（拍球、投篮）、跑步按等级三副样子（喘、匀、轻）、水里的蛙泳和自由泳；手生和手熟两副样子（看 `WORLD.pursuit` 的级数）；手里的家什：球拍、篮球、足球、泳镜 | `[CLAUDE]` Pt.2 | `client/scripts/world3d/motion3d.gd`, `content/map.yaml`（各练法的 `like`） | `T-GP-36` | `OPEN` | 做好一样，把 `content/pursuits/sport.yaml` 里那几种练法的 `like` 换过去就行 |

---

## 3. 3D 角色建模与表现（`T-MOD-*`）

| 任务 ID | 任务名称 | 负责 | 精确文件范围 | 依赖 | 状态 | 备注 |
| --- | --- | :---: | --- | --- | :---: | --- |
| `T-MOD-01` | 五阶段日漫比例、3D 鼻梁与下颌线、发丝高光（`hair_anime.gdshader`）与眼神层次打磨 | `[AG]` | `client/scripts/world3d/{kit3d,figure3d}.gd`, `client/shaders/3d/{hair_anime,face_anime,toon}.gdshader` | `T-VIS-01` | `DONE` | 已随 PR **`#127`** 合入 `main`（`14c388b`）；待有 Godot 环境重拍 `title`/`ch1`/`ch3`/`ch5`/`ch7` 复核 |
| `T-MOD-02` | 挥手/呼唤/拉钩约定/追赶（`did.j`）3D 动作与表情姿态扩展 | `[AG]` | `client/scripts/world3d/figure3d.gd`, `client/scripts/world/actor.gd` | Spec 1/2 定稿 | `PR_OPEN` | #128 挥手和呼唤已接入；拉钩动作见 T-MOD-10 |
| `T-MOD-03` | 雨天共伞 3D 道具与双人靠近撑伞视觉 | `[AG]` | `client/scripts/world3d/{figure3d,stage3d}.gd` | Spec 1 | `PR_OPEN` | #128、#129 单人打伞与双人共伞一起验证 |
| `T-MOD-04` | 四季换装：两位主角夏装、冬装、孩子的春秋装，冬天进屋脱大衣 | `[CC]` | `tools/art/figures/seasons.py`、`client/scripts/world3d/{figure3d,stage3d}.gd`、`client/art3d/humans/*_{summer,autumn,winter}_*` | `T-MOD-01` | `DONE` | 主角十四身、街坊八身、远处人群三张，做法见 `CHARACTERS_HAIR_CLOTH.md` 第 6 节 |
| `T-MOD-14` | 家境穿在身上：两位主角富贵、清贫各一套，五个岁数都有 | `[CC]` | `tools/art/figures/{wealth,wealth_kids,wealth_teen,wealth_elder}.py`、`client/scripts/world3d/means3d.gd`、`client/art3d/humans/*_{rich,poor}*` | `T-MOD-04` | `DONE` | 只读快照里已有的家境和钱，协议和存档不变；做法见 `CHARACTERS_HAIR_CLOTH.md` 第 7 节 |
| `T-MOD-05` | 主角头部雕塑、发片、衣装与四肢重建 | `[CODEX]` | `client/scripts/world3d/{kit3d,figure3d,wardrobe,portrait_stage,hairdressing}.gd`、角色着色器及角色测试 | `T-MOD-01` | `DONE` | `codex/character-sculpt`，十套年龄造型和材质，转台、握持与侧颜回归测试，协议和存档不变 |
| `T-MOD-06` | 青梅面部、发型与人物册美术升级 | `[CODEX]` | `client/scripts/world3d/{kit3d,figure3d,portrait_stage,hairdressing}.gd`、面部与头发着色器、`client/scripts/ui/portrait_book.gd`、角色测试 | `T-MOD-05` | `DONE` | `codex/face-art-direction`，按年龄重绘眉眼与鼻唇、调整头部曲面和头发投影、更新人物册构图，协议和存档不变 |
| `T-MOD-07` | 人物整套重做：Blender 管线捏模、脸和眼睛、头发、日常衣服、新着色器 | `[CC]` | `tools/art/figures/**`、`client/art3d/figures/**`、`client/scripts/world3d/{figure3d,portrait_stage}.gd`、`client/shaders/3d/{figure*,ink}.*` | `T-MOD-06` | `PR_OPEN` | 取代 T-MOD-01、05、06 的建模和着色器（`hairdressing.gd`、`wardrobe.gd`、`face_anime`、`hair_anime`、`toon` 已删）。做法见 [`CHARACTERS.md`](../CHARACTERS.md)。`.glb` 由脚本生成，别手改，几条分支别同时提交 |
| `T-MOD-08` | 第二套人物：半写实的人体底模、软皮肤、发片头发、布料模拟的衣服，主角五个岁数都有了 | `[CC]` | `tools/art/human/**`、`client/art3d/humans/**`、`client/shaders/3d/{human_*,hair_card*,cloth,hem}.*`、`client/scripts/world3d/{figure3d,muscles3d,hem3d,hair3d}.gd` | `T-MOD-07` | `DONE` | 身子、骨架、衣服料子给 T-MOD-09 用，脸已换成日漫的。做法见 [`HUMANS.md`](../HUMANS.md) |
| `T-MOD-09` | 第三套人物：日漫脸的美少年、美少女接在第二套的身子上，成束的头发，讲究细节的衣服，表情和性格动作 | `[CC]` | `tools/art/anime/**`、`client/art3d/humans/**`、`client/shaders/3d/{anime_*,hair_card*,cloth,hem,figure_line}.*`、`client/scripts/world3d/{figure3d,muscles3d,motion3d,acting3d}.gd` | `T-MOD-08` | `DONE` | 12-23 起游戏里默认用这套，安装包和网页版都带；`-- --figures=old` 切回旧的。手机上卡了先降一档再退 2D，真机帧率还没量。做法见 [`CHARACTERS_ANIME.md`](../CHARACTERS_ANIME.md) |
| `T-MOD-10` | 动作：跑步和起停、待机小动作、双人对手戏（含拉钩）、各处的日常 | `[CC]` | `client/scripts/world3d/{motion3d,fidgets3d,duo3d,daily3d,acting3d,stage3d}.gd`、`client/tests/unit_moves.gd` | `T-MOD-09` | `DONE` | 协议和存档不变。做法见 [`MOTION.md`](../MOTION.md) |
| `T-MOD-11` | 动作第二批：关键时刻的表演、心情写在身上、收手和脚滑，走跑三挡、三十种站法、转身和并肩 | `[CC]` | `client/scripts/world3d/{drama3d,motion3d,fidgets3d,acting3d,portrait_stage,walks3d,stands3d}.gd`、`client/scripts/world/actor.gd` 的 `PACE`、`server/src/pal.ts` 的 `palPace`、`client/tests/{unit_acts,unit_walk}.gd` | `T-MOD-10` | `DONE` | 协议和存档不变。做法见 [`MOTION.md`](../MOTION.md) |
| `T-MOD-12` | 人物第二、三轮打磨：街坊九个人各有各的脸、头发、体型；眉眼透过刘海；头放大一成；夜里脸光；头发三档明暗 | `[CC]` | `tools/art/{anime,figures,human}/**`、`client/art3d/{humans,crowd}/**`、`client/shaders/3d/{anime_*,hair_card*,cloth}.*`、`client/scripts/world3d/{figure3d,stage3d}.gd` | `T-MOD-09` | `PR_OPEN` | 诊断见 12-24 的人物读书笔记。第三轮：头发高光连成一圈，裤腿收窄，侧脸轮廓，两位主角中年、老年换发型，小满的呆毛；少年小满校服敞着穿、裤脚收口，青年小满狼尾。第四轮（打分复测挑出来的）：眉眼真的透过刘海、逆光头发不再像白盔、冷得抱着自己时两条胳膊不对穿 |
| `T-MOD-15` | 动作第三批：十个人的动势线、涂黑重合 0.80 降到 0.63，随身的书包、公文包、挎包、布兜，站着的时候更像活人 | `[CC]` | `client/scripts/world3d/{carry3d,acting*3d,fidgets3d,stands3d}.gd`、`tools/shots/silhouette.gd`、`client/tests/unit_carry.gd` | `T-MOD-11` | `PR_OPEN` | 协议和存档不变。做法见 [`MOTION.md`](../MOTION.md)「涂黑了也认得出」 |
| `T-MOD-16` | 随身的东西第二批：书包、水壶、画筒、吉他、布袋、马扎贴着每一身衣服背，剪影最像的一对 0.64 | `[CC]` | `client/scripts/world3d/{bags3d,carry3d}.gd`、`tools/art/bags.gd`、`client/art3d/props/bags.res`、`client/tests/{unit_bags,unit_carry,unit_walk}.gd` | `T-MOD-15` | `DONE` | 协议和存档不变。改了衣服要重跑 `tools/art/bags.gd`，做法见 [`MOTION.md`](../MOTION.md)「涂黑了也认得出」 |
| `T-MOD-17` | 六款发型的轮廓拉开：青年两位、少年两位、中年和老年小满、老年阿蘅；帽子、簪子、发卡跟着调 | `[CC]` | `tools/art/figures/{rehair,groom,looks,wardrobe}.py`、`client/art3d/humans/{mei_teen,mei_young,mei_old,qing_teen,qing_young,qing_middle,qing_old}*_wear.glb` | `T-MOD-16` | `DONE` | 协议和存档不变。做法见 [`CHARACTERS_ANIME.md`](../CHARACTERS_ANIME.md) 第 1、2 节 |
| `T-MOD-18` | 第三次打分挑出来的三处：白头发在树荫里不再发蓝；画筒插画纸、放下时横躺；马扎不再从脖子后头戳出来 | `[CC]` | `client/shaders/3d/hair_card.gdshaderinc`、`client/scripts/world3d/bags3d.gd`、`tools/art/bags.gd`、`client/art3d/props/bags.res` | `T-MOD-17` | `DONE` | 协议和存档不变 |
| `T-MOD-19` | 衣服逆光的亮边不再碎成白点子，抬胳膊时胳肢窝不再翻出一块白；白天太阳底下的脸有血色 | `[CC]` | `client/shaders/3d/{cloth,anime_skin}.gdshader` | `T-MOD-18` | `DONE` | 协议和存档不变。做法见 [`CHARACTERS_ANIME.md`](../CHARACTERS_ANIME.md) |
| `T-MOD-20` | 中年两位三身衣服重裁袖窿，抬胳膊不再扯出一片布 | `[CC]` | `client/art3d/humans/{qing_middle,mei_middle,qing_middle_winter}_{wear.glb,cloth.webp}`、`tools/art/figures/{wardrobe,seasons}.py` | `T-MOD-19` | `DONE` | 协议和存档不变。做法见 [`CHARACTERS_HAIR_CLOTH.md`](../CHARACTERS_HAIR_CLOTH.md) |
| `T-MOD-21` | 少年、中年阿蘅和老年小满换轮廓：膝盖长的百褶裙、束腰 A 字大衣、前进帽 | `[CC]` | `client/art3d/humans/{mei_teen,mei_middle,qing_old}_{wear.glb,cloth.webp}`、`client/art3d/humans/wear.json`、`client/art3d/props/bags.res`、`tools/art/figures/{wardrobe,looks}.py` | `T-MOD-20` | `DONE` | 协议和存档都没动 |
| `T-MOD-22` | 眼睛有神、头发亮块化开、每张图的脸都有血色；几个岁数的体型拉开 | `[CC]` | `client/scripts/world3d/{build3d,figure3d,look3d,stage3d,portrait_stage,title3d}.gd`、`client/shaders/3d/{anime_eye.gdshaderinc,anime_skin.gdshader,hair_card.gdshaderinc}`、`tools/art/bags.gd`、`client/tests/unit_world3d.gd` | `T-MOD-21` | `DONE` | 协议和存档都没动 |
| `T-MOD-23` | 童年两个人的衣服一深一浅，不再化进墙里 | `[CC]` | `client/art3d/humans/wear.json`、`tools/art/figures/looks.py` | `T-MOD-22` | `DONE` | 只改色号，模型没动 |
| `T-MOD-24` | 少年小满的双肩包重做，中老年的眼睛压深 | `[CC]` | `client/scripts/world3d/{carry3d,figure3d}.gd`、`client/shaders/3d/anime_eye.gdshaderinc` | `T-MOD-23` | `DONE` | 协议和存档都没动 |
| `T-MOD-25` | 歪头时头发不盖脸，抬胳膊时腋下的亮边不碎 | `[CC]` | `client/shaders/3d/{hair_card.gdshaderinc,cloth.gdshader}` | `T-MOD-24` | `DONE` | 只动着色器 |
| `T-MOD-26` | 少年两个人一浅一深，童年小满的条纹衫反过来印 | `[CC]` | `client/art3d/humans/wear.json`、`tools/art/figures/looks.py` | `T-MOD-25` | `PR_OPEN` | 只换色号，模型没重做 |
| `T-MOD-27` | 一直做一件事：看书、弹吉他、弹琴、画画、跑圈、颠球、拍篮球，能盯着看，生手和老手不一样；背带绕过肩头；中老年重心坐到一条腿上 | `[CC]` | `client/scripts/world3d/{pursuit3d,gear3d,daily3d,motion3d,stage3d,acting3d,muscles3d,contacts3d}.gd`、`client/shaders/3d/sketch.gdshader`、`tools/art/bags.gd`、`client/tests/unit_pursuit.gd` | `T-MOD-26` | `DONE` | 协议和存档不变。爱好线要接动作，看 [`MOTION.md`](../MOTION.md)「一直做一件事」：在 `WAYS` 里添一行；乒乓球先别借 `laps` |
| `T-MOD-28` | 拿真人动作捕捉当尺子和素材：站着、忙着、走路更像活人；乒乓球能两个人对打；跳舞用真人的舞步；站着唱、带合唱、写歌、拉二胡，生手和老手不一样 | `[CC]` | `client/scripts/world3d/{life3d,steps3d,music3d,pursuit3d,motion3d,acting3d,daily3d,gear3d,stage3d,walks3d}.gd`、`client/art3d/humans/{life,steps}.json`、`tools/art/life/**`、`tools/shots/joints.gd`、`docs/MOTION.md` | `T-MOD-27` | `PR_OPEN` | 协议和存档都没动。做掉了 `T-GP-32` 要的唱歌、写歌、带合唱、二胡生熟（挂单 `T-MOD-30`）。`choir`、`perform` 两件行动也换成新的唱法。素材出处和许可在 `tools/art/life/README.md` |
| `T-MOD-30` | 练琴的动作：两个人一个写词一个谱曲的时候，挨着坐 | Tongsui Pt.2 | `client/scripts/world3d/**` | `T-GP-32` | `TODO` | 吉他、弹琴在 `T-MOD-27`，唱歌、写歌、带合唱、拉二胡在 `T-MOD-28`，都接上了，按级数分生熟。只剩两个人凑一首歌（`with`）这一样还是各站各的 |
| `T-UI-01` | 界面重做：老楼里的纸、手画墨线、宋体标题、弹窗站人、翻纸转场（长卷和一生回放随后） | `[CLAUDE]` | `client/scripts/ui/**`、`client/scripts/action_dock.gd`、`client/scripts/main.gd`、`client/shaders/print_in.gdshader`、`tools/shots/face.gd`、`tools/{fetch_addons.sh,subset_font.py}` | `docs/ART_DIRECTION.md` | `IN_PROGRESS` | #166 已合入（整套画法、长卷、回放、人物册）；#176 已合入（投胎头一屏「落在哪家」、长卷卷首和一生小结写两家出身、揭晓和默契的卡站人）；第三批：一天一张相片、相册贴回长卷、「怎么玩」换成相册。12-22 晚上这些文件请先别动 |
| `T-UI-02` | 网页单机版从投胎通关到结局和再来一世，看不懂的、断掉的、难看的当场修：离世那一页、自己先走以后看着 TA 过、只剩一条路的关口、单机能当梅、长卡的按钮钉在下沿 | `[CLAUDE]` | `client/scripts/ui/{after_me,event_cards,reveal,lobby_pages,near,guide,fx}.gd`、`client/scripts/{main,action_dock}.gd`、`client/scripts/world/world_view.gd`、`server/src/{room,rpc,pal,sim,wish,world}.ts` | 无 | `PR_OPEN` | 协议、存档版本都不动：讣告条目多一个可选的 `gone`，`lifeline_create` 多一个可选的 `role`。规矩在 `docs/UI.md`「只剩一条路的关口、离世那一页」和 `docs/PAL.md` 第七节 |

---

## 4. 3D 场景与环境叙事（`T-SCN-*`）

| 任务 ID | 任务名称 | 负责 | 精确文件范围 | 依赖 | 状态 | 备注 |
| --- | --- | :---: | --- | --- | :---: | --- |
| `T-SCN-00` | 存量 7 张 3D 场景基座（`street`, `building`, `river`, `primary`, `middle`, `across`, `market`） | `[AG]` | `client/scripts/world3d/{street,building,river,primary,middle,across,market}3d.gd` | — | `DONE` | 已在 `origin/main@14c388b` |
| `T-SCN-01` | 楼里、小学、中学合批并进 `set3d` | `[CLAUDE]` | `client/scripts/main.gd`, `client/scripts/world3d/{set3d,building3d,middle3d,primary3d}.gd` | 无 | `DONE` | 已随 PR **`#121`** 合入 `main`（`3f09066`） |
| `T-SCN-08` | **Wave 1** 新增 `park`（公园）实时 3D 场景 | `[AG]` | `client/scripts/world3d/park3d.gd`, `stage3d.gd`（懒加载注册）, `unit_world3d.gd`, `unit_flat_idle.gd` | 无 | `DONE` | 已随 PR **`#127`** 合入 `main`（`14c388b`） |
| `T-SCN-09` | **Wave 1** 新增 `seaside`（海边）实时 3D 场景 | `[AG]` | `client/scripts/world3d/seaside3d.gd`, `stage3d.gd`, `unit_world3d.gd`, `unit_flat_idle.gd` | 无 | `DONE` | 已随 PR **`#127`** 合入 `main`（`14c388b`） |
| `T-SCN-10` | **Wave 1** 新增 `village`（乡下）实时 3D 场景 | `[AG]` | `client/scripts/world3d/village3d.gd`, `stage3d.gd`, `unit_world3d.gd` | 无 | `DONE` | 已随 PR **`#127`** 合入 `main`（`14c388b`） |
| `T-SCN-11` | **Wave 2** 新增 `newhome`（新家）实时 3D 场景 | `[AG]` | `client/scripts/world3d/newhome3d.gd` + `.uid`, `stage3d.gd` | Wave 1 + Spec 3 | `DONE` | 达成 14/14 全 3D；屋里/电梯间/花园/阳台望河，埋老厂红砖伏笔 |
| `T-SCN-12` | **Wave 2** 新增 `hospital`（医院）实时 3D 场景 | `[AG]` | `client/scripts/world3d/hospital3d.gd` + `.uid`, `stage3d.gd` | Wave 1 | `DONE` | 达成 14/14 全 3D；挂号大厅、走廊开水房（白气）、病房三床与折叠椅；全室内 `_dry()` |
| `T-SCN-13` | **Wave 2** 新增 `away`（外地）实时 3D 场景 | `[AG]` | `client/scripts/world3d/away3d.gd` + `.uid`, `stage3d.gd` | Wave 1 | `DONE` | 达成 14/14 全 3D；车站/学校/夜市/上班地/邮局绿信筒；气质与河畔里反着画 |
| `T-SCN-14` | **Wave 2** 新增 `rental`（出租屋）实时 3D 场景 | `[AG]` | `client/scripts/world3d/rental3d.gd` + `.uid`, `stage3d.gd` | Wave 1 | `DONE` | 达成 14/14 全 3D；十平小屋+四灶眼公用厨房；全室内 `_dry()` |
| `T-SCN-15` | 3D 家居记忆/本事/老物件陈列（Spec 3） | `[AG]` | `client/scripts/world3d/{building3d,newhome3d}.gd` | `#121`, `T-SCN-11` | `DONE` | `#121` 已合入；只读 `homes`/`skills`/`legacy`/`flags`，**零服务端改动** |
| `T-SCN-16` | 四季 3D 街景/海河奇观（Spec 4：风筝、冰棍车、楼顶西瓜、大白菜板车、海河冰车、过年红灯笼） | `[AG]` | `client/scripts/world3d/{street3d,river3d,roof3d,set3d}.gd` | `T-SCN-01` | `DONE` | `#121` 已合入；客户端按季节/回合驱动，控灯数 ≤ 8、遵守 `tianjin_style.md` |
| `T-SCN-17` | 14 张图、标题页、道具库按新画法重做（两块颜色的硬边光影、Blender 道具库、雨天水洼、麻雀蝴蝶热气、傍晚先亮灯） | `[CLAUDE]` | `client/scripts/world3d/{set3d,stage3d,critters3d,title3d,roof3d}.gd` 与各图 `*3d.gd`、`client/shaders/3d/{surface,foliage,ink_sky,set_light}*`、`client/art3d/props/**`、`docs/STAGE3D.md` | `ART_DIRECTION.md` | `DONE` | #165、#167、#168、#171、#173 已合入，第六到第八批 #175、第九批 #184 已合入，第十批 #187、第十一和十二批 #190 已合入，第十三批 #194（冬天的远山、夜里补灯、灯塔）已合入，雪地里收花 #199 已合入，门口和楼顶两盆花随后补上；做法写在 `docs/STAGE3D.md`，协议和存档不变 |
| `T-SCN-21` | 重做最平庸的五张图（公交车、3 号楼门口、购物中心、外地、夜里的电影院）；地方记得他们：两个人一起做过的事在原地留痕迹 | `[CLAUDE]` | `client/scripts/world3d/{bus3d,cinema3d,across3d,away3d,street3d,glow3d,traces3d}.gd`, `client/shaders/3d/glow_card.gdshader`, `server/src/world.ts`（`worldTrace`） | `T-SCN-20` | `PR_OPEN` | 做法在 `docs/STAGE3D.md`「夜里的光斑」「地方记得他们」；`LifeState.traces`、`LogEntry.act` 都是可选字段，协议和存档版本不动 |
| `T-SCN-20` | 贫富两头的家：`yard`（大杂院）、`villa`（小洋楼），街上添进出口；新地图的共用底子 `place3d.gd` | `[CLAUDE]` | `client/scripts/world3d/{place3d,yard3d,villa3d}.gd`, `content/maps/{yard,villa,street}.yaml`, `tools/art/folks.py` | `T-ART` 道具库（#167） | `DONE` | 随登记这一行的 PR 合入。谁住哪儿、进不进得去归投胎那条线（`home: true` 由引擎判） |
| `T-SCN-21` | 两人碰得着的公共地方：`fair`（庙会夜市）、`cinema`（电影院和旱冰场）、`library`、`station`、`funfair` | `[CLAUDE]` | `client/scripts/world3d/*3d.gd`（新）, `content/maps/*.yaml`（新）, `street.yaml`、`across.yaml` 的出口 | `T-SCN-20` | `DONE` | 随登记这一行的 PR 合入。地点 id 和故事那条线对好了，写在各张 yaml 里；`funfair` 接在电影院右头，`across.yaml` 没动 |
| `T-SCN-22` | 中间两档的家：`tongzi`（筒子楼）、`compound`（单位大院） | `[CLAUDE]` | `client/scripts/world3d/{tongzi,compound}3d.gd`, `content/maps/{tongzi,compound}.yaml` | `T-SCN-20` | `DONE` | 随登记这一行的 PR 合入。连同 `yard`、`villa` 和五张公共图的 2D 底图一起补齐（`tools/art/bake2d.py`） |
| `T-SCN-23` | 再添两处碰面的地方：`zoo`（动物园，接在游乐场右头）、`store`（百货大楼，电影院对过） | `[CLAUDE]` | `client/scripts/world3d/{zoo,store}3d.gd`, `content/maps/{zoo,store}.yaml`，`cinema.yaml`、`funfair.yaml` 的出口 | `T-SCN-21` | `DONE` | 随登记这一行的 PR 合入。看都不要钱：猴山、大象、熊猫、橱窗里的小火车；要钱的是胡萝卜、玩具、糖、冰激凌 |
| `T-SCN-24` | 第三批碰面的地方：`lane`（老街：照相馆、理发馆、澡堂，接在百货大楼右头）、`hotel`（河口饭店：门口、前厅、后厨，接老街和火车站） | `[CLAUDE]` | `client/scripts/world3d/{lane,hotel}3d.gd`, `content/maps/{lane,hotel}.yaml`，`store.yaml`、`station.yaml` 的出口 | `T-SCN-23` | `DONE` | 随登记这一行的 PR 合入。饭店前厅办喜事、后厨洗碗，隔一道弹簧门：一个来吃席，一个来挣钱，能在同一张图上碰见 |
| `T-SCN-25` | `bus`（8 路公交车：两节车厢、折棚圆盘，窗外的街一直往后走，到站停、开门），火车站和动物园之间坐这趟 | `[CLAUDE]` | `client/scripts/world3d/bus3d.gd`, `content/maps/bus.yaml`，`station.yaml`、`zoo.yaml` 的出口 | `T-SCN-24` | `DONE` | 随登记这一行的 PR 合入。窗外流动的那层只用没花纹的料：花纹按世界坐标贴，一动就爬 |
| `T-SCN-26` | `arcade`（游戏厅：街机、抓娃娃机、跳舞机，里头连着网吧），从旱冰场边上进来 | `[CLAUDE]` | `client/scripts/world3d/arcade3d.gd`, `content/maps/arcade.yaml`，`cinema.yaml` 的出口 | `T-SCN-25` | `DONE` | 随登记这一行的 PR 合入。屏幕里的方块是活的（`_sprites`），站后头看不要钱；上网要满 18 |
| `T-SCN-27` | 29 张图做到配得上新人物：八层细纹、落地的影、热气、人群图（没有脸的纸片路人全换掉）、路沿和剖面、招牌检查 | `[CLAUDE]` | `client/shaders/3d/{surface,indoor,foliage,vapor,contact,crowd}.gdshader`, `client/scripts/world3d/{set3d,place3d}.gd` 与各图, `tools/art/build_grain.py`, `tools/shots/{crowd_atlas,sign_check}.gd` | `T-SCN-17` | `DONE` | 随登记这一行的 PR 合入。做法见 [`docs/STAGE3D.md`](../STAGE3D.md)「细纹」「远处的人」「招牌」 |
| `T-SCN-28` | 小院 `nook`：三十岁租房、两家合住的人住的地方。两间屋门对着门，中间水龙头、灶和一根晾衣绳；谁进得来由 `lodge` 判 | `[CLAUDE]` | `client/scripts/world3d/nook3d.gd`, `content/maps/{nook,street}.yaml`, `server/src/world.ts` | `T-SCN-27` | `DONE` | 规则见 `docs/BIRTH.md` 第七节末尾；`away.test` 断言醒在哪张床 |
| `T-SCN-29` | 家里看得见人：和别人成了家的那位爱人、孩子，早上和傍晚以后在家里站着，走近了说一句 | `[CLAUDE]` | `content/kin.yaml`, `client/scripts/world/{kin,folks}.gd`, `server/src/family.ts` | `T-SCN-28` | `DONE` | 只是画面，不进结算；`WORLD.actors[role].mate` 是可选字段，协议版本不动。规则见 `docs/FAMILY.md` 第二节 |
| `T-SCN-30` | 拍照的镜头：真透视、能绕着人转、换焦段、真景深；借钟点和天气；观景点；照片进相册 | `[CLAUDE]` | `client/scripts/world3d/photo_rig3d.gd`, `client/shaders/3d/photo_*.gdshader`, `client/scripts/ui/{photo_studio,album_page,day_album}.gd`, `stage3d.gd`（`lens`、`borrow_air`、`air` 三个口子）, `tools/shots/photo3d.gd` | `T-SCN-27` | `DONE` | 别的线要接管镜头，也走 `stage3d.lens`（有 `aim(cam)` 就行） |
| `T-SCN-31` | 专门跑去看的风景：山上的长城（云海日出）、河灯、雪乡、花堤 | `[CLAUDE]` | `client/scripts/world3d/*3d.gd`（新）, `content/maps/*.yaml`（新） | `T-SCN-30` | `IN_PROGRESS` | 一张图一条 PR。长城 `greatwall` 做完了（底子 `vista3d.gd`、`tools/art/build_vista.gd`）；放灯的河湾 `lantern`（底子 `shore3d.gd`）、雪乡 `snowtown`、花堤 `blossom` 和每张图两三个取景点（`vistas.gd`）做完了 |
| `T-SCN-32` | 镜头和光重做一遍：镜头放低拉近、太阳会走、每张图一个光比、轮廓光、成片调色、光柱、剧情镜头；街上改成平房瓦顶加一条拱门深胡同；主角站住时街坊让开 | `[CLAUDE]` | `client/scripts/world3d/{look3d,cine3d,stage3d,set3d,street3d,building3d}.gd`, `client/scripts/world/folks.gd`, `client/shaders/3d/{post3d,glow_far,beam,surface,backlight}*` 与人物着色器的 `light()` | `T-SCN-27` | `IN_PROGRESS` | 协议和存档不变。做法见 [`docs/STAGE3D.md`](../STAGE3D.md)「光」「镜头」。第一批 #244 已合；第二批：颜色跟着歌走（`mood3d.gd`，和 `ui/song_book.gd` 同一个判断）、夜里一盏主灯、前景的枝子和树影、青年夜街的霓虹，#250 已合；第三批：旱冰场换《灯管》的颜色、光往人身上收（`Look.pool_for`）、逆光的亮边收窄、挡人的杆子椅子让开、新人物重拍标题页和章节图，#268 已合；第四批：人背后垫薄气（`veil.gdshader`）、镜头留视线余量（`world_view.ahead_of`）、量轮廓的工具（`tools/shots/edges.py`），#271 已合；第五批：地面、瓦顶、树冠静下来（留白），描边越往后越淡，站定慢慢推近、墙缝推到画面边上（`world_view` 的 `push_for`、`seam_shift`），公交圆盘补灯，#285 已合；第六批：夜里两边勾边（`rim_b`），游戏厅一粉一青，身后的薄气夜里浓一点 |
| `T-SCN-33` | 场景画面这一轮：天换成画好的云图、水照出真的天；料子换实拍扫描的细纹；花纹随远近收、灯圈网点收窄；十九件实拍模型减面的年代物件；截图打分工具（[`SCENE_CRAFT.md`](../SCENE_CRAFT.md)、[`ASSETS.md`](../ASSETS.md)） | `[CLAUDE]` | `client/shaders/3d/**`, `client/scripts/world3d/**`, `tools/art/build_{clouds,grain,scans}.py`, `tools/shots/score.py` | 无 | `DONE` | 136 张平均 8.69 → 8.81。还欠：庙会最弱，地缝、桌椅、摊上的货得一张张图归置 |

---

## 5. 音频与空间声景（`T-AUD-*`）

| 任务 ID | 任务名称 | 负责 | 精确文件范围 | 依赖 | 状态 | 备注 |
| --- | --- | :---: | --- | --- | :---: | --- |
| `T-AUD-01` | 电影级 OST 编曲与 DSP 质感提升（保持 D 宫五声主题与青拨梅吟结构） | `[AG]` | `tools/audio/tongsui_audio/{music,inst,dsp}.py` | 无 | `DONE` | 已随 PR **`#127`** 合入 `main`（`14c388b`）；待有 `numpy`/`scipy`/`ffmpeg` 环境重烘 `client/audio/music/*.ogg` 并跑 `analyze.py` |
| `T-AUD-02` | Wave 1 新增 3 图空间声景补齐（`park`, `seaside`, `village`） | `[AG]` | `tools/audio/tongsui_audio/amb.py`, `client/audio/{amb,soundscape.json}` | `T-SCN-08..10` | `DONE` | 3 张场景已合入（`#127`）；湖水/写水字、海浪/鸥鸣、玉米地蝉鸣与夏夜蛙虫。随 `T-AUD-08` 一起做了 |
| `T-AUD-03` | Wave 2 新增 4 图空间声景补齐（`newhome`, `hospital`, `away`, `rental`） | `[AG]` | `tools/audio/tongsui_audio/amb.py`, `client/audio/{amb,soundscape.json}` | `T-SCN-11..14` | `DONE` | 电梯/空调、开水房/大厅回声、异乡夜市/车站、公用灶台。随 `T-AUD-08` 一起做了 |
| `T-AUD-04` | Wave 2 新玩法 SFX 合成（挥手呼唤、拉钩约定、`did.j`「TA 来了」） | `[AG]` | `tools/audio/tongsui_audio/sfx.py`, `client/audio/sfx/**`, `client/scripts/audio/audio_director.gd` | Spec 1/2/5 | `TODO` | 遵守纸/木头/印泥材料语言，无廉价电子音 |
| `T-AUD-05` | 配合 `#124` 结局长卷一生回放的音频过渡打磨 | `[AG]` / `[CLAUDE]` | `client/scripts/audio/**` | `#124` | `TODO` | 前置 `#124` 已合入，可随时认领评审混音曲线 |
| `T-AUD-06` | 真人戴耳机试听与分轨响度精调 | `[HUMAN]` + `[AG]` | `client/scripts/audio/mix_table.gd`, `client/audio/soundscape.json`, `docs/AUDIO.md §9` | `T-AUD-01..04` | `TODO` | 弥补程序合成无耳缺陷，Wave 3 发行前必做 |
| `T-AUD-07` | 配乐换成真乐器（谱子不动），加听音模型 `ear.py` | `[CLAUDE]` | `tools/audio/**`, `client/audio/music/**`, `docs/AUDIO.md` | 无 | `DONE` | 随登记这一行的 PR 合入。音色库 MIT，见 `client/audio/LICENSE.md`；没有人耳听过，等 `T-AUD-06` |
| `T-AUD-08` | 29 张图的声景重做：现场音乐、左右远近、各处的回声（含 `T-AUD-02`、`T-AUD-03`） | `[CLAUDE]` | `tools/audio/tongsui_audio/**`, `client/audio/{amb,soundscape.json}`, `client/scripts/audio/**` | `T-AUD-07` | `DONE` | 随登记这一行的 PR 合入。没有人耳听过，等 `T-AUD-06` |
| `T-AUD-09` | 动作拟音和分地面的脚步，脚步对上人物步态 | `[CLAUDE]` | `tools/audio/tongsui_audio/**`, `client/audio/sfx/**`, `client/scripts/audio/**` | `T-AUD-08` | `DONE` | 和上一条同一个 PR。只读 `motion3d.gd` 的步态相位，不改它 |
| `T-AUD-10` | 现代流行的新配乐：十四首歌加四十五段短的，菜单里能换回老的 | `[CLAUDE]` | `client/audio/songs/**`, `client/scripts/audio/**`, `client/scripts/ui/{life_replay_timeline,life_replay,system_menu}.gd`, `tools/audio/{pack_songs.py,songs/**}` | `T-AUD-07` | `DONE` | 做法见 `docs/AUDIO.md` 第 7 节「两套配乐」。没有人耳听过，等 `T-AUD-06`；Goudu 选定以后再定老的那套要不要从安装包里拿掉 |
| `T-AUD-30` | 练琴的声音：同一支曲子，生手和十级听着不一样 | Tongsui Pt.2 | `client/audio/sfx/**`, `client/scripts/audio/**` | `T-GP-32` | `TODO` | 要的东西：①吉他（现在没有）、钢琴、哼唱、二胡各四到六句短的，每句三版：手生（磕绊、错音、停一下）、过得去、手熟，按 `WORLD.pursuit` 里的级数挑（0 到 2、3 到 6、7 到 10）；②写成一首歌的那一下一小段收尾；③上台那几种做法底下的人声和掌声。规则这边只管 `like` 借的是哪件行动，声音好了把新行动名写回 `content/pursuits/music.yaml` |

---

## 6. 玩法机制与 UI（`T-GP-*`）

| 任务 ID | 任务名称 | 负责 | 精确文件范围 | 依赖 | 状态 | 备注 |
| --- | --- | :---: | --- | --- | :---: | --- |
| `T-GP-01` | 街景双人快捷互动与挥手/呼唤 Ping（Spec 1） | `[CODEX]` | `server/src/main.ts`, `client/scripts/net/protocol.gd`, `client/scripts/net/lifeline_client.gd`, `client/scripts/ui/**` | `PROTOCOL_VERSION=11` / `OP.EMOTE=33` | `PR_OPEN` | #128 已实现六种手势、跨图提示和单机回礼 |
| `T-GP-02` | 阶段「拉钩约定」核心规则与存档升级（Spec 2） | `[CLAUDE]` | `server/src/{promise,save,sim,world,pal,room,room_view}.ts`, `client/scripts/ui/{promise_ui,promise_card,life_scroll}.gd`, `client/scripts/net/**` | `LIFE_VERSION=11` / `OP.PROMISE=34` | `DONE` | 十二个钩、对门电脑会接也会先伸手、长卷上一根线一枚印。设计见 [`PROMISE.md`](../PROMISE.md) |
| `T-GP-03` | 结局长卷一生回放 | `[CLAUDE]` | 音频、`client/scripts/main.gd`, `client/scripts/ui/life_scroll.gd`, 回放 UI | 无 | `DONE` | 已随 PR **`#124`** 合入 `main`（`17b4db2`） |
| `T-GP-04` | `did.j`「TA 来了」独立爽感印章与反馈（Spec 5） | `[CLAUDE]` | `client/scripts/ui/juice.gd`, `docs/JUICE.md` | `#124` | `PR_OPEN` | 对门赶到时单独盖印，见 #132、#128 |
| `T-GP-05` | 关口纸带本事「提前预告」（18 岁起提前露一回，Spec 5） | `[CLAUDE]` | `client/scripts/ui/goal_panel.gd`, `client/scripts/main.gd`（接线） | `#119` | `DONE` | 点开纸带的「往后用得着」和收工页的「往后」一行；只动客户端，用的是服务器已有的 `skills.use`，没加 `soon` 字段。见 `docs/SKILLS.md` 第五节 |
| `T-GP-06` | 成年期节奏优化评估与调参（45 岁前空日子过稀，Spec 5） | `[CODEX]` + `[CLAUDE]` | `content/rules.yaml` 或 `server/src/story.ts` + `tools/sprint.mjs` | `T-ENG-03` | `TODO` | 需先稳定 `sprint.mjs` 随机复现性再做 A/B。12-20 `[CLAUDE]` 先落了一小步，没动时间表：`daily.earlyBed`（22 岁起，累狠了但晚上八点前睡下的第二天精力 82，不是 65），见 `docs/GDD.md`；12-23 `[CLAUDE]` 补上了上班日没得选的那一半：照常 / 加班 / 请半天假（`content/shifts.yaml`、`server/src/shift.ts`，见 [`CAREER.md`](../CAREER.md) 第八节），时间表没动。剩下的是空日子过稀这一半 |
| `T-GP-07` | 需求圆表满格轻闪与整段 `worldFinish` 学成飘字 | `[CLAUDE]` | `client/scripts/ui/{hud,juice}.gd`, `server/src/world.ts` | `#119` | `DONE` | 补满的那格亮一下（`hud.gd` 的 `_need_lit`）；学成飘字 `worldFinish` 早先已接上。见 `docs/JUICE.md` 与 `docs/SKILLS.md §八` |
| `T-GP-08` | 一二三：两个人同时动手的默契事（`OP.TANDEM = 32`） | `[CLAUDE]` | `server/src/{tandem,duet,main,pal,sim,world,content.generated}.ts`, `client/scripts/net/protocol.gd`, 客户端 UI | 无 | `DONE` | 已随 PR **`#125`** 合入 `main`（`911c77f`）；占 `PROTOCOL_VERSION = 10` / `OP.TANDEM = 32` / `TANDEM_SINCE = 10` |
| `T-GP-10` | 投胎定家境：五等人家各住各的，在公共地方碰面 | `[CLAUDE]` | `content/{birth,families}.yaml`, `server/src/{birth,sim,world,story,outside,home,promise,pal,save,room_view}.ts`, `client/scripts/ui/near.gd`, `server/test/birth.test.mjs` | 无 | `DONE` | 设计见 [`BIRTH.md`](../BIRTH.md)。会动 `worldStartDay` / `worldSceneLock` / `worldHomeBed`（和 `[CODEX]` 共管），12-22 晚上认领 |
| `T-GP-11` | 习惯：属性过 60 / 75 / 88 三道坎各挑一个，养十年、三十年长一档 | `[CLAUDE]` | `content/habits.yaml`, `server/src/{habit,world,growth,sim,skill,circle,pull,pal,save,room,room_view}.ts`, `client/scripts/ui/{habit_ui,habit_card,stat_strip,juice}.gd`, `tools/habits.mjs` | `OP.HABIT=35` | `DONE` | 设计见 [`HABIT.md`](../HABIT.md)。`worldEfficiency` / `worldBoost` / `worldPayFee` 的签名多了 `c` |
| `T-GP-13` | 敲三下：两个人自己编的一段暗号，产房、定暗号、平时、主线里 21 处、最后一回；开头四张说明卡换成产房 | `[CLAUDE]` | `server/src/{knock,room_knock,room,room_view,growth,legacy,sim,types,main}.ts`, `client/scripts/duet/knock_*.gd`, `client/scripts/ui/{birth_ward,roll_page,event_cards,life_scroll,guide,system_menu}.gd`, `client/scripts/audio/**`, `tools/art/{ward,knock}.gd` | `OP.KNOCK=37` | `DONE` | 设计见 [`KNOCK.md`](../KNOCK.md)。两台真手机还没试过 |
| `T-GP-17` | 性子：选项的 `tags` 翻到脸上来，十岁、二十四岁、五十岁互相说说 | `[CLAUDE]` | `content/nature.yaml`, `server/src/{nature,room_nature,sim,room,room_view,main}.ts`, `client/scripts/duet/nature_*.gd`, `client/scripts/ui/{after_card,event_cards,life_scroll}.gd` | `OP.NATURE=45` | `DONE` | 设计见 [`NATURE.md`](../NATURE.md) |
| `T-GP-18` | 童年减负：没有要紧事的日子剪着过，换场、地点牌、相片摞 | `[CLAUDE]` | `server/src/{skim,room,room_view,pal}.ts`, `content/focus.yaml`, `client/scripts/ui/{skim_ui,focus_ui,day_snap}.gd`, `client/scripts/{main,world/world_view}.gd`, `tools/shots/skim*` | 可选字段 `WORLD.skim` | `DONE` | 见 [`FOCUS.md`](../FOCUS.md) 第 7 节 |
| `T-GP-21` | 开头十分钟：推门就见面、当场定心思、牌子逐步露出 | `[CLAUDE]` | `server/src/{world,focus,skim,aside}.ts`, `client/scripts/ui/{unveil,focus_ui,guide,near,drama_ui,juice,hud}.gd`, `client/scripts/world/{world_view,folks}.gd`, `client/scripts/world3d/birth_doors3d.gd`, `client/scripts/main.gd` | 无 | `DONE` | 见 [`FOCUS.md`](../FOCUS.md) 第 8 节 |
| `T-GP-22` | 两个人一起做的同一样事，越做越不一样（`content/together.yaml`） | `[CLAUDE]` | `content/together.yaml`, `server/src/{world,keep,types}.ts`, `tools/{build-content,text-lint,playthrough}.mjs` | 无 | `DONE` | 见 [`FOCUS.md`](../FOCUS.md) 第 8 节 |
| `T-GP-23` | 自动过日子会腻（隔几天换换花样）；吵翻以后敲三下没人应 | `[CLAUDE]` | `server/src/{pal,knock,room_knock}.ts`, `client/scripts/duet/knock_ui.gd` | 无 | `DONE` | 见 [`FOCUS.md`](../FOCUS.md)、[`KNOCK.md`](../KNOCK.md) |
| `T-GP-24` | 老年节奏：替 TA 了一桩心愿，挤的那几天让一让 | `[CLAUDE]` | `server/src/{wish,world,pal}.ts`, `client/scripts/ui/wish_card.gd` | 无 | `DONE` | 见 [`WISH.md`](../WISH.md)「替 TA 了一桩」 |
| `T-GP-29` | 节奏：两张牌之间歇口气，满的日子少塞没有下文的小事；没到钟点的上班上学灰着摆 | `[CLAUDE]` | `server/src/{breath,world}.ts`, `client/scripts/{action_dock.gd,world/world_view.gd,ui/action_text.gd}`, `tools/playthrough.mjs` | 无 | `DONE` | PR 341；见 [`PACE.md`](../PACE.md)；协议、存档版本都没动 |
| `T-GP-26` | 背后贴条、互相起外号：纸挂在 3D 人背上只有贴的人看得见，街坊憋着笑；外号进牌子、招呼、重场戏、长卷 | `[CLAUDE]` | `content/{prank,drama}.yaml`, `server/src/{back,nick,room_prank,room,room_view,sim,save,legacy,drama,main}.ts`, `client/scripts/duet/{back_*,nick_ui}.gd`, `client/scripts/world3d/{note3d,stage3d}.gd`, `client/scripts/ui/{ink_line,life_scroll}.gd`, `client/scripts/{main,world/folks}.gd` | `OP.NICK=47` / `OP.BACK=48` | `DONE` | 设计见 [`PRANK.md`](../PRANK.md)。两台真手机还没试过 |
| `T-GP-28` | 外号在要紧的时候喊得出来：主线六处（12、18、40、50、65、70 岁）一个喊一个听，闹翻那夜改喊大名，和好那天再回来，规矩见 `docs/PRANK.md` 第三节 | `[CLAUDE]` | `content/drama.yaml`, `server/src/drama.ts`, `tools/{build-content,drama,playthrough}.mjs`, `client/scripts/world3d/cine_plan.gd` | — | `DONE` | 机器人量过，一世听见 5 到 7 回。不动协议和存档版本 |
| `T-GP-12` | 养成不用一直点：过一道关定一回心思，日子自己过，碰上事才停 | `[CLAUDE]` | `content/focus.yaml`, `server/src/{focus,pal,room,room_view,world,sim,save,main}.ts`, `client/scripts/ui/{focus_ui,focus_card,focus_sheet,guide,event_cards}.gd`, `client/scripts/{main,action_dock}.gd`, `client/scripts/world/{actor,world_view}.gd`, `tools/{taps,focus,playthrough}.mjs` | `OP.FOCUS=40` | `DONE` | 设计和前后对比见 [`FOCUS.md`](../FOCUS.md) |
| `T-GP-14` | 封着的一行字：八岁埋盒子、十四岁写纸条，两个真人各写一行，老了才拆 | `[CLAUDE]` | `content/sealed.yaml`, `server/src/{sealed,world,save,sim,legacy,main,room,room_view,pal}.ts`, `client/scripts/ui/{sealed_ui,sealed_paper,sealed_desk,life_scroll,ending_pages,after_me}.gd`, `docs/SEALED.md` | 无 | `DONE` | 规则见 [`SEALED.md`](../SEALED.md)；没拆的字不出服务器 |
| `T-GP-15` | 留一天：一章过完两个人各留一天，只告诉是不是同一天，走到最后两排相片一张张翻开 | `[CLAUDE]` | `server/src/{keep,room_keep,room,room_view,sim,main}.ts`, `client/scripts/duet/keep_*.gd`, `client/scripts/ui/{ending_pages,day_album,album_page,life_scroll}.gd`, `client/scripts/main.gd` | `OP.KEEP=43` | `DONE` | 设计见 [`KEEP.md`](../KEEP.md)。`main._close_modal` 后半截拆成了 `_next_up`；相册正过着的一章先都留着 |
| `T-GP-16` | 两个人一起走：按住 TA 牵上，一块儿过门、一块儿做事；去找 TA 直接到；镜头推近成双人景 | `[CLAUDE]` | `server/src/{room_walk,room,room_view,pal,main}.ts`, `content/duet.yaml`, `client/scripts/duet/walk_ui.gd`, `client/scripts/world/{world_view,actor,folks}.gd`, `client/scripts/world3d/{stage3d,motion3d}.gd`, `docs/DUET.md` | `OP.WALK=44` | `DONE` | 规则见 [`DUET.md`](../DUET.md) 第九节；不进存档 |
| `T-GP-09` | 打磨核心玩法：选了要有下文、钱要像钱、后半生的心愿、对门的电脑像个人 | `[CLAUDE]` | `content/**`, `client/data/content.json`, `server/src/{content.generated,main}.ts`, `client/scripts/{main,ui/**}.gd` 等（98 文件） | 无 | `DONE` | 随 #126 合入 |
| `T-GP-20` | 双人戏：八场各用一次的动手（中间六场：传纸条、头一回牵手、自行车后座、停电手电、共一把伞、病房走廊；老年一场下楼），之后是「插一手」 | `[CLAUDE]` | `server/src/duo*.ts`, `client/scripts/duet/{duo_*,note_*}.gd`, `content/duo.yaml`, `tools/duo-content.mjs` | 无 | `IN_PROGRESS` | 一场一条 PR，底子和传纸条先到（[`DUET.md`](../DUET.md) 第七节）；头尾两场「敲三下」归核心玩法那条线 |
| `T-GP-30` | 爱好：学业、读书、音乐、画画、体育，点一下就一直做，熟练度、等级、能力值跟着涨；岁数停在喜欢的那一年，想往前了自己按。主循环、公共约定、界面 | `[CLAUDE]` | `server/src/{pursuit,free,room_free}.ts`, `content/pursuits/common.yaml`, `client/scripts/pursuit/**`, `docs/PURSUITS.md` | 无 | `ACTIVE` | 五条线的内容各有各的文件（`content/pursuits/{study,read,music,paint,sport}.yaml`、`server/src/pursuit_<线>.ts`），各由一条线管，别互相改 |
| `T-GP-32` | 音乐这条路：吉他、钢琴、唱歌、二胡各十级，写得出 46 首歌，那首歌往后几十年怎么回来，拿琴吃饭，八种一生；事情叫得出作品的名字（五条线都能用） | `[CLAUDE]` | `content/pursuits/music.yaml`, `content/events/music.yaml`, `content/after/music.yaml`, `server/src/{pursuit_music,pursuit_work}.ts`, `client/scripts/ui/work_words.gd`, `docs/MUSIC.md` | `T-GP-30` | `DONE` | 协议、存档版本都不动。设计见 [`MUSIC.md`](../MUSIC.md) |
| `T-GP-31` | 读书和画画两条路：十级各开什么、做得出的一百二十来样东西、画成的画从 3D 舞台上真画出来、往后几十年碰上的 38 件事、五种一生和一个两人的结局 | `[CLAUDE]` | `content/pursuits/{read,paint}.yaml`, `content/events/{read,paint}.yaml`, `content/after/pursuits.yaml`, `client/scripts/pursuit/paint_*.gd`, `client/shaders/paint_*.gdshader`, `docs/READ_PAINT.md` | 无 | `ACTIVE` | 不动协议和存档版本。**给 Pt.2 的请求**：看书、写字、支画架三样还是借现成的动作，想要三段专门的（翻页、伏案写、站着画）；画架、摊开的书、装订好的薄书三件小道具；三张画画材的收尾着色器在 `client/shaders/paint_finish.gdshader`，颜色想怎么调直接改 |
| `T-GP-36` | 体育这条路：乒乓球、跑步、篮球、足球、游泳，六十种练法；比赛照本事当场算，四十四个记得上回的对手；会伤会好会落下老伤；两个人一辈子互相赢几回；选拔到退下来的事二十一件，十种结局；每样运动三个徒弟，从头教到赢了你 | `[CLAUDE]` | `content/pursuits/sport.yaml`, `content/sport.yaml`, `content/events/sport.yaml`, `server/src/{sport,pursuit_sport}.ts`, `docs/SPORT.md` | `T-GP-30` | `DONE` | 不占消息号，不动协议和存档版本。规则见 [`SPORT.md`](../SPORT.md) |
| `T-GP-27` | 串供：大人把两个人分开问，三个问题，口供得对上。一辈子五场（七岁、十三、二十五、五十四、七十二），隔着花玻璃咳嗽报信 | `[CLAUDE]` | `server/src/duo_alibi.ts`, `content/duo.yaml`, `client/scripts/duet/{duo_alibi,alibi_set,alibi_room}.gd`, `client/shaders/3d/frosted.gdshader`, `docs/DUET.md` | 无 | `DONE` | 用现成的 `OP.DUO = 39`，不占新消息号，不动协议和存档版本 |
| `T-GP-25` | 两台手机拼一片天（样机）：两台手机挨着放，两块屏接成一整片夜空，流星飞过缝到 TA 那台，一只风筝一人连一半。单独一个场景，从菜单里「试做」进，不进主线 | `[CLAUDE]` | `server/src/room_side.ts`（新）、`server/src/{main,room}.ts` 各一处、`client/scripts/duet/side_*.gd`（新）、`client/scripts/ui/system_menu.gd` 一颗钮、`client/scripts/main.gd` 接线几行、`tools/shots/side.gd`（新）、`tools/net_side.sh`（新） | 无 | `DONE` | 协议和存档不变。真手机没试过，合进去以后要两台真手机答三个问题：毫米准不准、流星看着是不是一颗、两个人会不会自己把手机挪到一起 |

---

## 7. 叙事内容与文档（`T-CNT-*`）

| 任务 ID | 任务名称 | 负责 | 精确文件范围 | 依赖 | 状态 | 备注 |
| --- | --- | :---: | --- | --- | :---: | --- |
| `T-CNT-01` | 文档对齐现状（README / TECH / `docs` 索引 / CONTRIBUTING / 6 ADR / `protocol.gd` 注释） | `[CLAUDE]` | `README.md`, `docs/TECH.md`, `CONTRIBUTING.md`, `docs/adr/**`, `client/scripts/net/protocol.gd`（注释） | 无 | `DONE` | 随 #123 合入 |
| `T-CNT-02` | 小时候学的四样本事：字、琴、算盘、长跑 | `[CLAUDE]` | `content/**`, `server/src/**`, `client/scripts/**`, `docs/SKILLS.md` | `#121` | `PR_OPEN` | #128 已接入 #119 的四项本事并补齐下文 |
| `T-CNT-03` | Wave 1 新 3D 地图专属事件扩充（`park`, `seaside`, `village`） | `[CLAUDE]` | `content/events/places/{park,seaside,village}.yaml`, 生成产物 | `#119` | `PR_OPEN` | 公园、海边和乡下增加 14 件事，含两次成年返程。见 #132、#128 |
| `T-CNT-04` | Wave 2 新 3D 地图专属事件扩充（`newhome`, `hospital`, `away`, `rental`） | `[CLAUDE]` | `content/events/places/{newhome,hospital,away,rental}.yaml`, `content/after/**`, 生成产物 | `T-CNT-03` | `PR_OPEN` | 四张图各 6 件共 24 件（22 件各自的事、2 件默契事），66 条下文；分支 `claude/project-thread-u54mvi` |
| `T-CNT-05` | 老事件与 `remembered.yaml` 接入本事（`sk_*`）与一生小结补齐 | `[CLAUDE]` | `content/events/**`, `content/remembered.yaml`, `content/endings.yaml` | `#119` | `DONE` | 六样本事各添一条一生小结，街坊记住的事添「两家一桌菜」和认拉钩的「说话算话」（`x_promises_kept`）。老事件里认本事的路 12-09 已有五件，没再加 |
| `T-CNT-06` | `promises`（拉钩约定）文本池编写与文风校验 | `[CLAUDE]` | `content/promises.yaml`（新）或 `content/duet.yaml` | `T-GP-02` | `DONE` | `content/promises.yaml` 十二个钩，随 `T-GP-02` 一起合入；`npm run content` 查字数和称呼 |
| `T-CNT-07` | 不同家境的人生和相遇：不住一处的主线、在外头碰上、四种住处各自的一辈子；旧事件里默认门挨门的话改掉 | `[CLAUDE]` | `content/story.yaml`, `content/events/{meet,born}.yaml`, `content/events/**`, `content/after/**`, `docs/MEET.md` | `T-GP-10` | `DONE` | 要 `p_apart` / `born_*` / `gap`（T-GP-10）；前四批随 #179 合入；拆迁后成对门、百货大楼、动物园、老街、河口饭店、公交车、游戏厅、成了一家以后、按出身来的心愿随 #183 |
| `T-CNT-08` | 年代错位排查：写死的钱数、物件、说法按五个出生年代对一遍，写成检查 | `[CLAUDE]` | `content/period.yaml`, `tools/period.mjs`, `server/test/period.test.mjs`, `content/events/**`, `client/scripts/world3d/{set3d,store3d,funfair3d,fair3d,lane3d,arcade3d,bus3d}.gd`（只动价目牌） | 无 | `DONE` | 只改字，不动数值，见 [`MONEY.md`](../MONEY.md) 第四节。没做：2D 底图是照小时候烘的，牌子上还是那时候的价 |
| `T-CNT-09` | 重写主线里最重的几场戏（相遇、埋盒子、纸条、送别、成家、挖盒子、长椅），加上先走的那个人的最后一个傍晚和第一个早上；弹卡之前、选完以后一句一句演 | `[CLAUDE]` | `content/{drama,story}.yaml`, `content/events/last.yaml`, `server/src/{drama,last}.ts`, `client/scripts/ui/{drama_ui,cutin,event_cards,after_me}.gd`, `client/scripts/main.gd`, `tools/drama.mjs`, `tools/shots/drama*` | 无 | `DONE` | 写法在 `docs/DRAMA.md`。旧事件 id、选项 id 都没换，协议、存档、数值没动 |
| `T-CNT-11` | 两个人之间欠着的几笔账：名额、押题卷、礼拜六上午、专家号，三种吵翻的由头和各自的和好，说了没接 / 各自成了家的两版铁桥；主线挂上「搭上了」 | `[CLAUDE]` | `content/events/debts.yaml`, `content/{drama,duet,secrets}.yaml`, `content/after/*.yaml`, `server/src/drama.ts`, `tools/{build-content,check-events,text-lint}.mjs`, `tools/shots/drama_dump.mjs` | `T-CNT-09` | `DONE` | 写法在 `docs/DRAMA.md` 第六节。协议、存档没动 |
| `T-CNT-12` | 两头都疼的：课桌上的名字（老师问谁起的头）、后天的票（TA 家老人让救护车拉走）、喊错的那一声（八十岁打盹醒来喊了声妈），各自后来的账 | `[CLAUDE]` | `content/events/holds.yaml`, `content/{drama,duet,secrets}.yaml`, `content/after/*.yaml` | `T-CNT-11` | `DONE` | 写法在 `docs/DRAMA.md` 第六节。协议、存档没动 |
| `T-CNT-14` | 推开的那一下：主线里 52 个选项选了会伤人（原来一个也没有），两块屏幕上都看得见是谁做了什么；同一间病房多一条「托人换个单间」；课桌当中那道线、没寄的那封信老了说起来 | `[CLAUDE]` | `content/{story,drama}.yaml`, `server/test/drama.test.mjs`, `docs/DRAMA.md` | `T-CNT-12` | `DONE` | 写法在 `docs/DRAMA.md` 第七节。协议、存档没动 |
| `T-CNT-15` | 小事里推开的那一下：柜台、弹簧门、剩菜、末班车、两张化验单等 14 件，各多一样省事、有面子、把人撇下的；没给看的化验单走了以后翻出来 | `[CLAUDE]` | `content/events/{meet,old}.yaml`, `content/events/places/*.yaml`, `content/{drama,story}.yaml` | `T-CNT-14` | `DONE` | 写法在 `docs/DRAMA.md` 第七节。协议、存档没动 |
| `T-CNT-16` | 关口上的话：中考、高考、退休、孩子的四道关，年轻时候说的那句，孩子过关和退休第二天又说起来；补上 40 来条两个人选完以后空着的结果，构建时查 | `[CLAUDE]` | `content/drama.yaml`, `content/events/{kid_gates,milestones,career}.yaml` 等, `server/src/drama.ts`, `tools/build-content.mjs`, `docs/DRAMA.md` | `T-CNT-15` | `DONE` | 写法在 `docs/DRAMA.md` 第八节。协议、存档没动 |
| `T-CNT-17` | 关口几场的分镜（退休第二天站回五岁买早点的机位）；一整天没说上话、亲近淡下去的那天，收工页两边各说一句是怎么错过的 | `[CLAUDE]` | `client/scripts/world3d/cine_plan.gd`, `client/scripts/ui/day_card.gd`, `content/drama.yaml`, `server/src/{missed,growth,sim}.ts`, `tools/shots/drama_dump.mjs` | `T-CNT-16` | `DONE` | 写法在 `docs/DRAMA.md` 第九节。协议、存档、数值没动 |
| `T-CNT-18` | TA 走后头一个早上：选完照旧等 TA 选，等不来；走了的那个人屏幕上写着「还在等你选」。去海那边干活的结局和老了住哪儿对上 | `[CLAUDE]` | `client/scripts/ui/{event_cards,after_me}.gd`, `content/{drama,endings,atlas}.yaml`, `tools/{build-content,text-lint}.mjs`, `tools/shots/drama.gd` | `T-CNT-17` | `DONE` | 写法在 `docs/DRAMA.md` 的 `wait`。协议、存档、数值没动 |
| `T-CNT-19` | 真闹翻一回，再和好：年三十当天夜里翻旧账（两个人自己真做过的事，一直翻到三岁），有一个人把实话说了就断；隔三个日子在早点铺的队里、或者停电的楼道里又碰上；没和好的中年再有一回 | `[CLAUDE]` | `content/events/{rift,debts,young}.yaml`, `content/drama.yaml`, `server/src/{rift,sim,world,drama,last}.ts`, `client/scripts/world3d/cine_plan.gd`, `client/scripts/ui/{cine_ui,drama_ui}.gd`, `tools/{build-content,text-lint}.mjs`, `server/test/rift.test.mjs` | `T-CNT-18` | `DONE` | 写法在 `docs/DRAMA.md` 第十节。协议、存档没动；和好了的（`p_reunited`）往后照没断过算 |
| `T-CNT-20` | 让疏远是自己选出来的：有一个在外地的那几十年，添四场电话、七场回来一趟；两个人的小事里添六十来处把人撇下的；末班车没说完的半句、没接的电话，老了收回来；影子不替人撇下对门 | `[CLAUDE]` | `content/events/**`, `content/drama.yaml`, `server/src/{farther,growth,missed,sim,world}.ts`, `client/scripts/world3d/cine_plan.gd`, `client/scripts/ui/drama_ui.gd`, `tools/build-content.mjs`, `server/test/{farther,drama}.test.mjs` | `T-CNT-19` | `DONE` | 写法在 `docs/DRAMA.md` 第七、十一节 |
| `T-CNT-21` | 老了以后的不耐烦，和手绢包里的东西：小事里再添五十来处会伤人的（全库 5.3%），「讲过八百遍了」「你太慢」在一个人的早上收回来；手绢包里多一样长大以后的，二十样东西画出来 | `[CLAUDE]` | `content/events/**`, `content/drama.yaml`, `client/scripts/ui/{drama_ui,keepsake}.gd`, `client/scripts/world3d/cine_plan.gd`, `client/tests/unit_drama.gd`, `server/test/drama.test.mjs` | `T-CNT-20` | `DONE` | 写法在 `docs/DRAMA.md` 第三、七节 |
| `T-CNT-23` | 小事也得有后来：猜拳、一人半句和几件常碰上的小事改了十六处结尾；猜了一辈子拳，老了说破谁爱出什么；剩一个人的时候那三样各来一回 | `[CLAUDE]` | `content/events/{fist,half,old}.yaml`, `content/drama.yaml`, `server/src/{talk,tandem,drama}.ts`, `client/scripts/world3d/cine_plan.gd`, `server/test/{talk,drama}.test.mjs` | `T-CNT-21` | `DONE` | 写法在 `docs/DRAMA.md` 第三、七节 |
| `T-CNT-22` | 亲口告诉 TA：小升初、中考、高考、复读、找事由、站住脚，结果先只有自己看得见；四种说法、每种四样接法，接了纸才在 TA 那儿打开 | `[CLAUDE]` | `content/tell.yaml`, `server/src/{tell,room_tell}.ts`, `client/scripts/duet/{tell_ui,tell_paper}.gd`, `docs/TELL.md` | 无 | `DONE` | 消息 49，不抬协议、不抬存档版本；一世 5.5 回，量法见 [`TELL.md`](../TELL.md) 第七节 |
| `T-CNT-24` | 常碰上的事，末了都拐个弯：照三十六世里出现的次数从上往下读，改了四十处结尾，只动词，不动选项和数值 | `[CLAUDE]` | `content/story.yaml`, `content/events/**` | `T-CNT-23` | `DONE` | 写法和怎么挑在 `docs/DRAMA.md` 第二节 |
| `T-CNT-25` | 第二世不重样：上一世谁先拿家什这一世换人，双人戏每场多一处头一世没有的（描上辈子的画、桥上的坎、要灭的灯、领路的猫、漏的旧伞、换过来守、换我扶你），串供抽没问过的题，见过的老事少来，没让 TA 看着的画带过去 | `[CLAUDE]` | `server/src/{again,duo*,talk,back,legacy,world}.ts`, `client/scripts/duet/**`, `content/{duo,prank}.yaml`, `tools/twice.mjs`, `docs/DUET.md` | 无 | `DONE` | 写法和数字在 `docs/DUET.md` 第十一节。协议、存档版本没动 |
| `T-CNT-26` | 过大关的当天夜里：成家、落脚、升迁、孩子上学那天，在外地的那个打不打这个电话，回来的那个这顿饭怎么吃，九场；平常回来一趟再添五场；两句伤人的老了收回来 | `[CLAUDE]` | `content/events/far.yaml`, `content/drama.yaml`, `server/src/farther.ts`, `client/scripts/world3d/cine_plan.gd`, `server/test/farther.test.mjs` | `T-CNT-24` | `DONE` | 规矩和数字在 `docs/DRAMA.md` 第十一节；一天淡多少的规则没动，不动协议和存档版本 |
| `T-CNT-27` | 「一二三」从七件添到十八件，连着两世不碰上同一件：拔河、抬水、摇大绳、推三轮、挂横幅、抬垫子、拧被罩、推车、挪树杈、抬圆桌面、坐矮了互相拉；一个年纪排满了的留给下一世 | `[CLAUDE]` | `content/events/tandem.yaml`, `server/src/{talk,world}.ts`, `client/scripts/duet/{tandem_things,tandem_stage}.gd` | 无 | `DONE` | 单子在 `docs/DUET.md` 第六节，数字在第十一节。协议、存档版本没动 |
| `T-CNT-28` | 选了一样的，也得变点什么：在外地那二十六场里五十四处选到一块儿、各说各的结尾，加上别处常碰上的十三处，只动词 | `[CLAUDE]` | `content/events/**`, `content/story.yaml` | `T-CNT-26` | `DONE` | 写法在 `docs/DRAMA.md` 第二节；选项和数值没动 |
| `T-CNT-29` | 从前埋下的，别让满的日子挤掉：收从前那一笔的小事一定留，平常日子先轮到它；没有下文的再少留一点，一世不变长 | `[CLAUDE]` | `server/src/{breath,world}.ts`, `server/test/breath.test.mjs`, `docs/PACE.md` | `T-GP-29` | `REVIEW` | 一世收回的伏笔 7.8 到 10.9 条，量法在 `docs/PACE.md` 第三节 |
| `T-CNT-30` | 好好学习这条人生路：考研、读博、答辩、留校或进研究所、评教授；三十件念书人的事、十三种结局；学习十级，考试排名次、投稿会退；没赶上大学的能自考、三四十岁再考 | `[CLAUDE]` | `content/pursuits/study.yaml`, `content/events/{study,study_gates,milestones,career}.yaml`, `content/{tracks,shifts,endings,atlas}.yaml`, `server/src/pursuit_study.ts`, `docs/STUDY.md` | 爱好公共层（PR 351） | `REVIEW` | 协议、存档不变。要 Pt.2 帮忙的：写作业以外的念书动作（站着背书、黑板前讲题、实验台前记数）、大学教室和研究所里头的样子，现在借的是写作业的动作和大学门口 |
| `T-CNT-10` | 五种出身各想要一样、怕一样，和别人成家的那位爱人是个人；隔着两个人的秘密，走完了一起看 | `[CLAUDE]` | `content/events/{wants,mate}.yaml`, `content/after/{wants,mate}.yaml`, `content/secrets.yaml`, `server/src/{arc,secret}.ts`, `client/scripts/ui/secret_card.gd`, `docs/WANTS.md` | 无 | `DONE` | 引擎先合（#233），内容跟着；不动协议和存档版本 |

---

## 8. 工程、治理与质量基建（`T-ENG-*`）

| 任务 ID | 任务名称 | 负责 | 精确文件范围 | 依赖 | 状态 | 备注 |
| --- | --- | :---: | --- | --- | :---: | --- |
| `T-ENG-01` | Wave 1 三 AI 协同治理体系与总升级设计文档 | `[AG]` | `AGENTS.md`, `CLAUDE.md`, `docs/collab/{WORKFLOW,MASTER_PLAN,TASK_BOARD,ART_BIBLE_ANIME,GAMEPLAY_UPGRADE}.md` | 无 | `DONE` | 已随 PR **`#127`** 合入 `main`（`14c388b`）；Wave 2 已升级自治协同新规与 `14c388b` 基准 |
| `T-ENG-02` | 排查与巩固 goja 冻结全局对象静态护栏（防模块对象加键） | `[CODEX]` | `server/test/arch.test.mjs` | 无 | `TODO` | 覆盖 `skill.ts` / `promise.ts` 等新模块 |
| `T-ENG-03` | 修复 `sprint.mjs` / `playthrough.mjs` 同种子结果漂移 | `[CODEX]` | `tools/sprint.mjs`, `tools/playthrough.mjs` | 无 | `DONE` | 随 #126 合入 |
| `T-ENG-04` | Android GLES3 真机性能/显存/回退阈值（`SLOW_MS=45`）实测 | `[CODEX]` + `[AG]` | `tools/shots/perf3d.gd`, `client/scripts/world3d/stage3d.gd` | 14/14 3D 完成 | `TODO` | 测 20:9 长屏、发热降频与自动退 2D 体验 |
| `T-ENG-05` | `npm run lint:text` 接入 CI PR 提醒或门禁 | `[CODEX]` | `.github/workflows/build.yml` | 无 | `DONE` | 随 #130 合入，新改文字执行硬规则检查 |
| `T-ENG-06` | `build.yml` 与 `web.yml` 适配 14 张 3D 场景包体与加载耗时巡检 | `[CODEX]` | `.github/workflows/{build,web}.yml`, `web/build.sh` | Wave 2 完成 | `TODO` | 确认 APK / Web 分块上限未越界 |
| `T-ENG-07` | 工程整理第 3–6 步：断网重连的 Godot 端到端进 CI、CI 加固（`npm ci`、事件校验每次跑、文风只查 PR 改过的字、dependabot）、静态检查（ESLint、`unit_parse.gd`）、架构护栏（`boundary.test.mjs`：谁能碰 Nakama、目录之间谁能引用谁） | `[CLAUDE]` | `.github/**`, `tools/ci/**`, `server/test/boundary.test.mjs`, `eslint.config.mjs`, `client/tests/{net_e2e,unit_parse}.gd`, `CONTRIBUTING.md` | `T-CNT-01` | `DONE` | 随 #130 合入；dependabot 的 #133、#136 已合 |
| `T-ENG-08` | 提交署名门禁：PR 上逐条查作者、提交者和 AI 尾巴 | `[CLAUDE]` + `[CODEX]` | `tools/ci/{commit_identity,agent_identity}.sh`, `.github/workflows/build.yml` | 无 | `DONE` | 随 #137 合入；推之前跑 `bash tools/ci/commit_identity.sh origin/main HEAD` |
| `T-ENG-09` | 拆 `server/src/main.ts`：常量和协议留在 `main.ts`，存取 `store.ts`、RPC `rpc.ts`、快照和 WORLD 视图 `room_view.ts`、房间循环 `room.ts` | `[CLAUDE]` | `server/src/{main,store,rpc,room_view,room}.ts`, `server/test/boundary.test.mjs`, `docs/TECH.md` | 无 | `DONE` | 随 #138 合入；只搬家，`build/index.js` 排序后只差注释 |
| `T-ENG-10` | 拆 `client/scripts/main.gd`（3319 行 → 1560 行）：整页的界面搬成 `ui/` 下的帮手（`XxxPages.new(self)`，回头碰 `main` 写 `m.xxx`） | `[CLAUDE]` | `client/scripts/main.gd`, `client/scripts/ui/{lobby_pages,roll_page,ending_pages,action_text,event_cards,info_cards}.gd`, `client/scripts/action_dock.gd`, `client/tests/unit_main_refs.gd`, `docs/TECH.md` | 无 | `DONE` | 分七块，随 #142、#145、#148、#150 和登记这一行的 PR 合入。只搬家，每块新旧逐行对比加行为回放。`unit_main_refs.gd` 守着帮手里的 `m.xxx`。留在 `main.gd` 的是搭界面、HUD 刷新、流程、联机回调、弹窗开合和日志分派 |
| `T-ENG-11` | 手机流畅与稳定：人物网格打包、2D 贴图有损、牌子一次画完；稳帧（先锁帧再降画质、看发热）、断线重连、人物后台读、安卓模拟器走一圈 | `[CLAUDE]` | `client/import/**`, `client/scripts/world3d/{person_pack,figure3d,stage3d}.gd`, `client/scripts/ui/paper.gd`, `client/art/**/*.import`, `tools/shots/budget3d.gd`, `docs/STAGE3D.md` | 无 | `DONE` | 新添人物 `.glb` 的导入设置要带 `res://import/person.gd`，见 `docs/STAGE3D.md`「手机上」；真手机的帧率还没量过 |
| `T-ENG-12` | 两个人联机从投胎走到结局：两个真客户端连真 Nakama 走完一辈子并对账；等多久、日子停不停、「你不在的时候」、分在两地时的两个人的事 | `[CLAUDE]` | `server/src/{wait,room,room_view,main,world}.ts`, `server/test/{wait,away,life}.test.mjs`, `client/scripts/duet/wait_ui.gd`, `client/scripts/{main,action_dock}.gd`, `client/scripts/ui/{guide,after_me}.gd`, `client/tests/{two_lives,unit_wait}.gd`, `tools/two_lives*` | 无 | `DONE` | 规矩和怎么走一遍在 `docs/TECH.md`「两个人过一辈子」；只加了可选字段（`WORLD.hold` / `still`、`SNAPSHOT.away`、存档的 `left`），协议 11、存档 12 都没动。两台真手机还没试过 |
| `T-ENG-13` | 合在一起的版本从头走到结局第二轮：单机四局、联机一对，富贵清贫都有；修三处卡死、一处九十秒干站、弹窗互相顶、歌放不到二十秒就断；安装包少 32 MB，手机显存少一半 | `[CLAUDE]` | `server/src/{duo,duo_note,room,room_walk}.ts`, `client/scripts/ui/{event_cards,habit_ui,song_book}.gd`, `client/scripts/duet/duo_ui.gd`, `client/import/pack_person.gd`, `client/scripts/world3d/person_pack.gd`, `client/tests/{two_lives,clash_probe}.gd`, `tools/playthrough.mjs` | 无 | `DONE` | 走法和数字在 PR 275 和后一个 PR 里 |
| `T-ENG-14` | 性能第二轮：去掉藏着的深度预画，零散小件自动焊成一件，网页版边玩边下（开门 256 → 约 50 MB），人物模型小 9 MB，天黑亮灯不现编着色器 | `[CLAUDE]` | `client/scripts/world3d/{weld3d,stage3d,muscles3d,person_pack}.gd`, `client/import/{thin_hair,pack_person}.gd`, `client/web/shell.html`, `web/{stream,trace}.mjs` | 无 | `DONE` | #304、#309、#315、#319，动作弹簧换定长数组另一条；最重一张图的三角形 66.9 万 → 32.4 万；真机帧率还没量 |
| `T-ENG-16` | 两个人联机从投胎走到结局第二轮：商量、猜拳、贴条、外号、亲口说、串供合在一起走，专挑正玩着的时候掉线；修三处：重连停住、商量着来两边对等、亲口说到一半房间散了没下文 | `[CLAUDE]` | `client/tests/two_lives.gd`, `client/addons/com.heroiclabs.nakama/socket/NakamaSocketAdapter.gd`, `server/src/{talk,tell,room_talk,room_tell,room_view,room,save}.ts`, `client/scripts/duet/{talk_ui,wait_ui}.gd`, `docs/TELL.md` | 无 | `DONE` | #327；协议、存档都没动；真手机没试 |
| `T-ENG-17` | 安装包减肥，画面不变：人物网格换压法（54 → 32 MB，点和面一个数都不差），贴图无损重压，重复的虹膜只留一份，包里的引擎换正式版 | `[CLAUDE]` | `client/scripts/world3d/person_pack.gd`, `client/import/pack_person.gd`, `tools/ci/{build_apk.sh,squeeze_textures.gd}`, `web/build.sh` | 无 | `DONE` | 278.5 MB 起；到 200 MB 还差的写在 `docs/STAGE3D.md`「手机上」 |
| `T-ENG-18` | 手机玩着少发热：没人碰的时候画 30 帧，手机浏览器认得出是手机，整页盖住街景就停 3D，菜单里看得见电池几度、一小时掉多少 | `[CLAUDE]` | `client/scripts/world3d/{rest3d,pace3d,heat3d,stage3d}.gd`, `client/scripts/ui/system_menu.gd`, `client/web/shell.html` | 无 | `DONE` | 起因是 Goudu 说两台高端机都明显发热；真机省多少要看菜单里那句 |
| `T-ENG-19` | 人多的地方少费显卡：手机上街坊只算画得到的那一截点，嘴没张开不算口腔，早市从 10.6 万压到 7 万上下 | `[CLAUDE]` | `client/import/pack_person.gd`, `client/scripts/world3d/{person_pack,figure3d,muscles3d}.gd` | T-ENG-18 | `DONE` | 主角的样子没动；动了导入脚本，拉下来要把人物模型重新导入一遍 |
