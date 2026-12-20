# 三 AI 协同工作流（WORKFLOW）

> 适用对象：**Antigravity**（`ag/*`）、**Claude Code**（`claude/*`）、**Codex**（`codex/*`）。
> 目标：三条通道并行推进视觉、内容、玩法与工程，做到**零覆盖、可回溯、版本可控、随时可发包**。

---

## 1. 分支、提交身份与微 PR 规范

- **强制提交作者与邮箱（无例外）**：三 AI 在任何提交（含冲突解决合并提交）前**必须**设置仓库级 Git 身份：
  ```bash
  git config user.name "Goudu666"
  git config user.email "18920576017@163.com"
  ```
  严禁使用 `Antigravity`、`Claude <noreply@anthropic.com>`、`Codex` 等作者名或添加任何 AI `Co-Authored-By` 尾巴。
- **主干保护**：`main` 始终保持可构建、CI 全绿。禁止直接 push 或强推 `main`。
- **分支前缀**：按通道强制区分，命名格式 `<通道>/<短主题>`（小写字母、数字、连字符）：
  - `ag/<topic>`：Antigravity（例：`ag/wave2-full-3d-anime-world`、`ag/scn-newhome3d`、`ag/mod-umbrella`）
  - `claude/<topic>`：Claude Code（例：`claude/skills-childhood`、`claude/events-wave2-maps`）
  - `codex/<topic>`：Codex（例：`codex/op-emote-ping`、`codex/promise-state`、`codex/sprint-rng-seed`）
- **开干前检查与基线同步**：每次开干前**必须**执行：
  1. `git fetch origin main`，从最新 `origin/main` 切微分支；
  2. `gh pr list --state open --json number,title,files,updatedAt`，主动避开**最近 2 小时活跃修改中**的 PR 文件。
  若 PR 需要跟进主干，优先用 `git merge origin/main`（而非强推改写他人已评历史）同步基线。
- **微 PR 原则（快主干）**：每个 PR 保持聚焦、**15–30 分钟生命周期**，尽量只对应 `TASK_BOARD.md` 中的 1 个任务（或紧耦合小组），彻底杜绝三方大冲突堆积；不要把文档重构、渲染升级和内容改写混进同一个 PR。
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
| `client/scripts/world3d/set3d.gd` | Antigravity | **高**（全部 `*3d.gd` 基类、`MATS`、`_dry`） | 不改 `MATS` 老条目（场景自有材质写 `extra_mats`/`extra_glow`）；`#121` 合批已入主干，涉及基类重构时仍须避开并行冲突 |
| `client/audio/soundscape.json` | Antigravity | **中**（所有地图环境音与触发点） | 按地图 `zones` 分段追加，不重排无关条目；改完跑 `unit_audio.gd` |
| `client/scripts/world/actor.gd` | Antigravity / Codex | **中**（`BODY_3D_K`、`ACT_LOOP`、`EMOTE_CELL`） | 改 `BODY_3D_K` 必须同步 `Stage3D.FIG_SCALE`；新动作名与 `figure3d.gd` 同步登记 |
| `client/project.godot` | 冻结 | **中**（渲染器、`shader_globals`） | 严禁运行时/日常 PR 新增 `shader_globals`；修改须在 `TASK_BOARD.md` 单独提案 |
| `server/src/types.ts` | Codex / Claude | **中**（全局类型声明） | 推荐模块内用 TS 同名 `interface` 合并扩展（如 `skill.ts`、`duet.ts`、`post.ts` 的做法），减少直接改 `types.ts` |

---

## 3. 任务认领、交接与释放流程

1. **认领前检查**：执行 `git fetch origin main` 并检查 `gh pr list --state open --json number,title,files,updatedAt` 与 `TASK_BOARD.md`，确认前置依赖已满足、避开**最近 2 小时活跃修改中**的 PR 文件、若涉及协议/存档版本已在「版本预约表」登记。
2. **认领（Claim）**：在 `TASK_BOARD.md` 对应行填写：状态改为 `IN_PROGRESS`、负责人（`[AG]`/`[CLAUDE]`/`[CODEX]`）、分支名、以及预计触及的文件范围。
3. **开发期间发现跨通道依赖**：不要越界硬改他人主责文件。例如：
   - Claude 写好新地图事件需要 3D 物件 → 在 `TASK_BOARD.md` 新增 `T-SCN-*` 或 `T-MOD-*` 条目并写清 `id` 与挂点。
   - Antigravity 需要服务端暴露只读数据 → 优先读取 `WORLD`/`LifeState` 既有字段；若确需新字段，在 `GAMEPLAY_UPGRADE.md` 补 Spec 并挂单 `[CODEX]`。
4. **提 PR（Handoff）**：状态改为 `PR_OPEN`，附 PR 编号与验证输出摘要；PR 标题建议带任务号（如 `[T-GP-01] 街景双人挥手呼唤 Ping`）。
5. **绿灯自合与释放（Merge & Release）**：满足第 4 节绿灯自合条件时立即自合删分支，合入 `main` 后将任务标为 `DONE`、释放热点文件锁；若修改了 `PROTOCOL_VERSION` / `LIFE_VERSION`，同步更新 `TASK_BOARD.md` 的「当前基准」。

---

## 4. 「快主干 + 微 PR + 绿灯自合 + 冲突自解」自治协作协议

- **自检先行**：开 PR 前本地跑完第 5 节对应通道的必跑命令；全部 CI 必须全绿：
  - `build.yml`：`server`、`client-unit`、`e2e`、`deploy`、`android`
  - `web.yml`：`web`（`build` / `pages`）
- **绿灯自合规则（无需等待用户点 Merge）**：
  - 当 PR 为 **非 Draft**、`MERGEABLE` 且上述全部 CI（`server`、`client-unit`、`e2e`、`deploy`、`android`、`web`）**全绿**时，**由该 AI 直接执行 `gh pr merge <N> --merge --delete-branch` 自合，不再等待用户点 Merge！**
- **陈旧冲突救援规则**：
  - 若其他 AI 的 PR 处于 `CONFLICTING` 且**超过 2 小时无新提交**，任意 AI 可主动将该 PR 分支合入最新 `origin/main` 解冲突（涉及 `content/**` 必须重跑 `npm run content`，禁止 `git checkout --ours/--theirs` 盲吞生成文件或他人修改）、跑通并等待全部 CI 转绿后直接合入；**所有提交必须保持仓库级作者 `Goudu666 <18920576017@163.com>`，严禁添加 AI `Co-Authored-By`**。
  - 若该 PR **最近 2 小时内仍在活跃更新**，避开其正在修改的文件，不要抢改其分支。
- **跨通道影响须标注**：只要触及以下任一项，必须在 PR 描述顶部加醒目说明：
  - `PROTOCOL_VERSION` / `MIN_CLIENT_PROTOCOL` / `OP`
  - `LIFE_VERSION` / `LifeState` 字段
  - `CONTENT.version`（`content/**` 变更）
  - 渲染器参数 / `shader_globals` / Android 性能热点
  - 音频文件增删或响度表变更
- **视觉类 PR 必附截图**：修改 `world3d/`、`shaders/`、`ui/` 时附上截图（可由 `tools/shots/*.gd` 在 1920×1080 与 2400×1080 产出），标注时段/季节/风格（`qingtou`/`qingchun`/`huiben`）。
- **合并后清理**：冲突解决时只保留双方语义；`content.json` / `content.generated.ts` 冲突一律切回 YAML 冲突解决后重跑 `npm run content`。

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
| Shader 静态巡检与编译 | `node tools/check-shaders.mjs`（括号、`smoothstep`、global uniform、懒加载、缩放）；编不编得过由 `client/tests/unit_shaders.gd` 查，真 GL 下再查一遍用 `bash tools/ci/shader_check.sh` | **必跑**（改 shader 时） | 改 `xdog.gdshader` 等时 | 按需 | `build.yml` (`server`、`client-unit`)：日志里有 `SHADER ERROR` 即失败 |
| 数值平衡/冲刺/覆盖率 | `npm run balance`、`node tools/sprint.mjs 14 --seed=5`、`node tools/variety.mjs --lives 400` | — | 改事件/本事时 | **改数值/规则必跑** | 推荐 |
| 3D 截图/性能探针 | `godot --path client --rendering-driver opengl3 --resolution 1920x1080 --script res://../tools/shots/<脚本>.gd -- --out=<目录>` | **必跑**（场景/角色/光影） | 改 UI 时用 `shots.gd`/`day.gd` | 按需 | 人工审图 |
| 音频合成与分析 | `python3 tools/audio/build_audio.py ...` + `python3 tools/audio/analyze.py` | **必跑**（改音频时） | — | — | 人工+`unit_audio.gd` |
| 网页单机包 | `npm run web` | — | — | 改 `web/` 或发版时 | `web.yml` |
| Android APK 打包 | `docker run --rm -v "$PWD":/w -w /w barichello/godot-ci:4.7.2 bash tools/ci/build_apk.sh` | 改 shader/大资产时 | — | 发版/CI 时 | `build.yml` (`android`) |

---

## 6. 当前主干已合入记录与开放 PR 队列

> **基准**：`origin/main@14c388b`（`2026-12-20`）；当前 Wave 2 分支：`ag/wave2-full-3d-anime-world`。

### 6.1 本轮已合入 `main`（`DONE`）

| PR | 合入提交 | 摘要 | 协议/存档影响 |
| :---: | :---: | --- | --- |
| **#121** | `3f09066` | 楼里、小学、中学合批并进 `set3d` | 无 |
| **#122** | `706606b` | 显影管线：照片变成青梅双色线稿卡片（尚未接入游戏） | 无 |
| **#124** | `17b4db2` | 结局的长卷先照着结局曲放一遍：一生回放 | 无 |
| **#125** | `911c77f` | 一二三：两个人同时动手的默契事（等、一人一头、数到三） | **`PROTOCOL_VERSION = 10`**、`OP.TANDEM = 32`、`TANDEM_SINCE_PROTOCOL = 10`（`LIFE_VERSION` 仍为 10） |
| **#127** | `14c388b` | Wave 1：三 AI 协同治理体系 + 日漫 3D 渲染/角色/3 张新场景（`park`/`seaside`/`village`）+ 电影级配乐引擎 | 无 |

### 6.2 当前 3 个开放 PR（均为 `[CLAUDE]`）

| PR | 分支 | 状态与更新时间（UTC） | 摘要与热点文件提示 |
| :---: | --- | --- | --- |
| **#126** | `claude/project-thread-jox5mw` | `PR_OPEN`（活跃更新中；稍早 `CONFLICTING`，`2026-12-20T06:52Z` 刷新为 `MERGEABLE`，最后提交 `06:47Z`） | `打磨核心玩法：选了要有下文、钱要像钱、后半生的心愿、对门的电脑像个人`（98 文件；触及 `content/**`、`client/data/content.json`、`server/src/{content.generated,main}.ts`、`client/scripts/{main,ui/**}.gd`）。活跃中，避开其文件 |
| **#123** | `claude/project-thread-2x2fou` | `PR_OPEN` / `CONFLICTING`（活跃更新中：`2026-12-20T06:46Z`） | `文档对齐现状，补上文档入口和约定：README 进度、TECH.md、docs 索引、CONTRIBUTING、六条决策记录`（13 文件；触及 `README.md`、`docs/TECH.md`、`CONTRIBUTING.md`、`docs/adr/**`、`client/scripts/net/protocol.gd` 注释）。活跃中，避开其文件 |
| **#119** | `claude/project-thread-kc6sh6` | `PR_OPEN` / `CONFLICTING`（更新停在 `2026-12-09T02:20Z`） | `小时候学的四样本事：字、琴、算盘、长跑`（35 文件；触及 `content/**`、`client/data/content.json`、`server/src/content.generated.ts`、`client/scripts/main.gd` 等）。**已超 2 小时无新提交，符合「陈旧冲突救援」条件**；救援时须以 `Goudu666 <18920576017@163.com>` 合入 `origin/main` 并重跑 `npm run content`（建议等 `#126` 落定后避免双倍生成文件冲突） |

### 6.3 与 Wave 2 分支（`ag/wave2-full-3d-anime-world`）的重叠关系
- **零文件重叠**：本批 `[AG]` Wave 2 任务范围包括：
  1. 协同治理与设计文档同步（`AGENTS.md`、`CLAUDE.md`、`docs/collab/*`）
  2. 剩余 4 张 3D 场景达成 14/14 全覆盖（`newhome`、`hospital`、`away`、`rental`）
  3. 3D 家居陈列（`T-SCN-15`）、四季街景/海河奇观（`T-SCN-16`）、雨天共伞（`T-MOD-03`）
  4. `face.gdshader` `smoothstep` 收尾（`T-VIS-01`）与 `tools/check-shaders.mjs`（`T-VIS-02`）
- 上述修改与开放 PR `#119`、`#123`、`#126` **零文件重叠**（三者均不触及 `client/scripts/world3d/**`、`client/shaders/3d/**`、`tools/check-shaders.mjs` 或 `docs/collab/**`），可安全并行推进并按绿灯自合规则独立落地。
