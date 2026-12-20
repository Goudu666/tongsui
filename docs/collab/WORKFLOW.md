# 三 AI 协同工作流（WORKFLOW）

> 适用对象：**Antigravity**（`ag/*`）、**Claude Code**（`claude/*`）、**Codex**（`codex/*`）。
> 目标：三条通道并行推进视觉、内容、玩法与工程，做到**零覆盖、可回溯、版本可控、随时可发包**。

---

## 1. 分支与提交规范

- **主干保护**：`main` 始终保持可构建、CI 全绿。禁止直接 push 或强推 `main`。
- **分支前缀**：按通道强制区分，命名格式 `<通道>/<波次或短主题>`（小写字母、数字、连字符）：
  - `ag/<topic>`：Antigravity（例：`ag/wave1-collab-anime3d`、`ag/scn-newhome3d`、`ag/mod-hair-physics`）
  - `claude/<topic>`：Claude Code（例：`claude/skills-childhood`、`claude/scroll-replay`、`claude/events-wave2-maps`）
  - `codex/<topic>`：Codex（例：`codex/op-emote-ping`、`codex/promise-state`、`codex/sprint-rng-seed`）
- **基线同步**：开新分支前从最新 `origin/main` 切出；若PR存活超过一个波次，优先用 `git merge origin/main`（而非强推改写他人已评历史）同步基线。
- **单 PR 边界**：一个 PR 尽量只对应 `TASK_BOARD.md` 中的 1 个任务（或紧耦合的小组）；不要把文档重构、渲染升级和内容改写混进同一个 PR。
- **`.uid` 与生成产物**：
  - 新建 `.gd` / `.gdshader` 必须在同一 PR 提交对应的 `.uid` 文件。
  - 改动 `content/**` 必须在同一 PR 运行 `npm run content` 并提交 `client/data/content.json` 与 `server/src/content.generated.ts`。
  - 改动 `tools/audio/**` 并重新生成音轨时，在同一 PR 提交对应 `client/audio/**`（含 `manifest.json` / `soundscape.json` 若有变更）。

---

## 2. 热点文件避冲突表

下列文件被多通道共同依赖，并行编辑极易产生语义冲突。修改前必须查看 [`TASK_BOARD.md`](TASK_BOARD.md) 中是否已有 `IN_PROGRESS` / `PR_OPEN` 任务占用：

| 热点文件 | 默认主责通道 | 冲突风险 | 避冲突规则 |
| --- | --- | --- | --- |
| `client/data/content.json` | Claude | **极高**（自动生成，1.9MB 级 diff） | **严禁手改**；仅通过 `npm run content` 生成。同一时间仅允许 1 个内容 PR 进入待合并队列，后合入者 rebase/merge 后重跑 `npm run content` |
| `server/src/content.generated.ts` | Claude | **极高**（自动生成，约 1.9MB） | 同上，与 `content.json` 绑定生成与提交 |
| `client/scripts/main.gd` | Claude / Codex 共有 | **高**（流程胶水总控） | 新增功能优先拆成独立 `ui/*.gd` 或协调类，在 `main.gd` 只留最小挂载调用；动前在任务板标明改动函数名 |
| `server/src/main.ts` | Codex | **高**（RPC / 房间循环 / `OP` / `PROTOCOL_VERSION`） | 涉及 `OP` 或 `PROTOCOL_VERSION` 先在 `TASK_BOARD.md` 预约；新逻辑拆进独立模块（如 `emote.ts`、`promise.ts`） |
| `client/scripts/net/protocol.gd` | Codex | **高**（与 `server/src/main.ts` 逐项比对） | `arch.test.mjs` 会校验两边 `OP` 一致；必须与 `server/src/main.ts` 在同一 PR 中同步修改 |
| `server/src/save.ts` | Codex | **高**（`LIFE_VERSION` 迁移与 `lifeRepair`） | 严禁两个并行 PR 同时占用同一 `LIFE_VERSION` 编号；先预约，合入时按顺序递增 |
| `client/scripts/world3d/stage3d.gd` | Antigravity | **中-高**（`BUILDERS` 注册、`FIG_SCALE`、相机与灯光） | 新场景只追加 `BUILDERS` 键值对（保持懒加载字符串路径），避免顺手重构 `tick`/灯光管线 |
| `client/scripts/world3d/set3d.gd` | Antigravity | **高**（全部 `*3d.gd` 基类、`MATS`、`_dry`） | 不改 `MATS` 老条目（场景自有材质写 `extra_mats`/`extra_glow`）；涉及批量重构（如 `#121`）时冻结其他场景基类改动 |
| `client/audio/soundscape.json` | Antigravity | **中**（所有地图环境音与触发点） | 按地图 `zones` 分段追加，不重排无关条目；改完跑 `unit_audio.gd` |
| `client/scripts/world/actor.gd` | Antigravity / Codex | **中**（`BODY_3D_K`、`ACT_LOOP`、`EMOTE_CELL`） | 改 `BODY_3D_K` 必须同步 `Stage3D.FIG_SCALE`；新动作名与 `figure3d.gd` 同步登记 |
| `client/project.godot` | 冻结 | **中**（渲染器、`shader_globals`） | 严禁运行时/日常 PR 新增 `shader_globals`；修改须在 `TASK_BOARD.md` 单独提案 |
| `server/src/types.ts` | Codex / Claude | **中**（全局类型声明） | 推荐模块内用 TS 同名 `interface` 合并扩展（如 `skill.ts`、`duet.ts`、`post.ts` 的做法），减少直接改 `types.ts` |

---

## 3. 任务认领、交接与释放流程

1. **认领前检查**：阅读 `TASK_BOARD.md` 和开放 PR 列表，确认前置依赖已满足、热点文件未被他人占用、若涉及协议/存档版本已在「版本预约表」登记。
2. **认领（Claim）**：在 `TASK_BOARD.md` 对应行填写：状态改为 `IN_PROGRESS`、负责人（`[AG]`/`[CLAUDE]`/`[CODEX]`）、分支名、以及预计触及的文件范围。
3. **开发期间发现跨通道依赖**：不要越界硬改他人主责文件。例如：
   - Claude 写好新地图事件需要 3D 物件 → 在 `TASK_BOARD.md` 新增 `T-SCN-*` 或 `T-MOD-*` 条目并写清 `id` 与挂点。
   - Antigravity 需要服务端暴露只读数据 → 优先读取 `WORLD`/`LifeState` 既有字段；若确需新字段，在 `GAMEPLAY_UPGRADE.md` 补 Spec 并挂单 `[CODEX]`。
4. **提 PR（Handoff）**：状态改为 `PR_OPEN`，附 PR 编号与验证输出摘要；PR 标题建议带任务号（如 `[T-GP-01] 街景双人挥手呼唤 Ping`）。
5. **合入后释放（Release）**：合入 `main` 后将任务标为 `DONE`、释放热点文件锁；若修改了 `PROTOCOL_VERSION` / `LIFE_VERSION`，同步更新 `TASK_BOARD.md` 的「当前基准」。

---

## 4. PR 评审与合并礼仪

- **自检先行**：开 PR 前本地跑完第 5 节对应通道的必跑命令；`build.yml` 全部必要 Job（`server`、`e2e`、`client-unit`、`deploy`、`android`）必须为绿。
- **跨通道影响须标注**：只要触及以下任一项，必须在 PR 描述顶部加醒目说明：
  - `PROTOCOL_VERSION` / `MIN_CLIENT_PROTOCOL` / `OP`
  - `LIFE_VERSION` / `LifeState` 字段
  - `CONTENT.version`（`content/**` 变更）
  - 渲染器参数 / `shader_globals` / Android 性能热点
  - 音频文件增删或响度表变更
- **不代管他人 PR**：未经协调者明确指令，不得关闭、强改或替其他通道合入正在进行的 PR；评审意见仅做建议与风险定位。
- **视觉类 PR 必附截图**：修改 `world3d/`、`shaders/`、`ui/` 时附上截图（可由 `tools/shots/*.gd` 在 1920×1080 与 2400×1080 产出），标注时段/季节/风格（`qingtou`/`qingchun`/`huiben`）。
- **合并后清理**：冲突解决时只保留双方语义，禁止使用 `git checkout --ours/--theirs` 盲吞生成文件或他人修改；`content.json` / `content.generated.ts` 冲突一律切回 YAML 冲突解决后重跑 `npm run content`。

---

## 5. 各通道验证命令矩阵

| 验证项 | 命令 | Antigravity | Claude | Codex | CI 覆盖 |
| --- | --- | :---: | :---: | :---: | :---: |
| 内容构建与同步 | `npm run content && git diff --exit-code -- client/data server/src/content.generated.ts` | 改内容时 | **必跑** | 改内容时 | `build.yml` (`server`) |
| 服务端编译+单测+冒烟 | `npm run server:test` | 按需 | **必跑**（改 TS 时） | **必跑** | `build.yml` (`server`) |
| 真实 Nakama E2E | `npm --prefix server run e2e` | — | — | **改协议/房间必跑** | `build.yml` (`server`) |
| 客户端无头单测 | `bash tools/ci/client_unit.sh` | **必跑**（含 `unit_world3d`/`unit_title3d`） | **必跑**（改 UI/脚本） | **必跑**（改 net/测试） | `build.yml` (`client-unit`) |
| 两个真 Godot 联机 E2E | `bash tools/ci/e2e_online.sh` | — | — | 改协议/同步时 | `build.yml` (`e2e`) |
| 文风合规检查 | `npm run lint:text`（全库体检）；`node tools/text-lint.mjs --base origin/main`（只看这个分支改过的字） | 改文案时 | **必跑** | 改提示文案时 | `build.yml` (`server`)，只在 PR 上、只拦硬规则 |
| 事件自检 | `node tools/check-events.mjs --all` | 改地图挂点时 | **必跑** | 改 world/map 时 | `build.yml` (`server`) |
| 静态检查 | `npm run lint`（ESLint，只查多半是笔误的） | 改 `tools/` 时 | 改 `server/src`、`tools/`、`web/` 时 | **必跑** | `build.yml` (`server`) |
| 数值平衡/冲刺/覆盖率 | `npm run balance`、`node tools/sprint.mjs 14 --seed=5`、`node tools/variety.mjs --lives 400` | — | 改事件/本事时 | **改数值/规则必跑** | 推荐 |
| 3D 截图/性能探针 | `godot --path client --rendering-driver opengl3 --resolution 1920x1080 --script res://../tools/shots/<脚本>.gd -- --out=<目录>` | **必跑**（场景/角色/光影） | 改 UI 时用 `shots.gd`/`day.gd` | 按需 | 人工审图 |
| 音频合成与分析 | `python3 tools/audio/build_audio.py ...` + `python3 tools/audio/analyze.py` | **必跑**（改音频时） | — | — | 人工+`unit_audio.gd` |
| 网页单机包 | `npm run web` | — | — | 改 `web/` 或发版时 | `web.yml` |
| Android APK 打包 | `docker run --rm -v "$PWD":/w -w /w barichello/godot-ci:4.7.2 bash tools/ci/build_apk.sh` | 改 shader/大资产时 | — | 发版/CI 时 | `build.yml` (`android`) |

---

## 6. 当前开放 PR 合入队列（Claude 通道 5 个待合入 PR）

> 基准：`main@39c7983`；当前协同分支：`ag/wave1-collab-anime3d`。以下 5 个 PR 由协调者按顺序推进合入，**本阶段各 AI 不得擅自合并/关闭/评论这些 PR**。

**建议合入顺序**：`#123 → #121 → #119 → #122 → #124`

| 序号 | PR | 摘要 | 主要涉及范围 | 风险与冲突提示 |
| :---: | :---: | --- | --- | --- |
| 1 | **#123** | 文档对齐现状（README / TECH / `protocol.gd` 注释） | `README.md`、`docs/TECH.md`、`client/scripts/net/protocol.gd` 注释 | 纯文档/注释，零运行风险，先入作为后续基准 |
| 2 | **#121** | 楼里、小学、中学合批并进 `set3d` | `client/scripts/main.gd`、`set3d.gd`、`building3d.gd`、`middle3d.gd`、`primary3d.gd` | 触及 `set3d.gd` 与 `main.gd`；须在任何其他 `building3d`/`primary3d`/`middle3d` 或 `set3d` 重构之前合入。合入后 `[AG]` 的 Wave 2 家居陈列（Spec 3）基于其新结构开发 |
| 3 | **#119** | 小时候学的四样本事：字、琴、算盘、长跑 | `content/**`、`server/src/**`、`client/scripts/**`、`docs/SKILLS.md` | 触及 `content.json` / `content.generated.ts`；注意合入后重跑 `npm run content` 与 `npm run server:test`（含 `skill.test.mjs`）与 `LEARN=1 MENU=1 node tools/sprint.mjs 14 --seed=5` |
| 4 | **#122** | 显影管线（纯新管线，尚未接入游戏） | 新增显影管线文件（独立未接线） | 无现有入口冲突；后续接入 `main.gd` 与长卷 UI 时另立任务（`T-VIS-07`） |
| 5 | **#124** | 结局长卷一生回放 | 音频、`client/scripts/main.gd`、`life_scroll.gd`、回放 UI | 与 `#121` 共享 `main.gd`、与 `#119` 可能共享 `life_scroll`/长卷文案，放最后合入并重点复核 `main.gd` 与 `unit_scroll.gd` / `unit_audio.gd` |

### 与 Wave 1 分支（`ag/wave1-collab-anime3d`）的重叠关系
- **零文件重叠**：本分支 Wave 1 包含：
  1. 协同治理与设计文档（`AGENTS.md`、`CLAUDE.md`、`docs/collab/*`）
  2. 新增 3 张独立 3D 场景（`park`、`seaside`、`village`）
  3. 角色/日漫着色器/音频增量
- 上述内容与 `#123` / `#121` / `#119` / `#122` / `#124` 的修改范围原则上解耦；唯一需留意的是 `#121` 合入后若 `set3d.gd` 合批接口有变动，`park3d` / `seaside3d` / `village3d` 需在合入后做一次回归截图验证（不改 `#121` 本身）。
