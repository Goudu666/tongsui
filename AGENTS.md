# AGENTS.md — 《同岁 · TONGSUI》Codex 协同入口

> 本文件是 **Codex** 在本仓库工作的原生入口。三 AI（Antigravity + Claude Code + Codex）的**唯一事实源**位于 [`docs/collab/`](docs/collab/)，任何规范冲突均以 `docs/collab/` 与仓库代码/测试为准。

## 1. 先读文档

1. [`docs/collab/TASK_BOARD.md`](docs/collab/TASK_BOARD.md) — 当前任务认领、依赖、协议/存档版本预约表
2. [`docs/collab/WORKFLOW.md`](docs/collab/WORKFLOW.md) — 分支规范、热点文件避冲突表、PR 合并队列与验证矩阵
3. [`docs/collab/GAMEPLAY_UPGRADE.md`](docs/collab/GAMEPLAY_UPGRADE.md) — Wave 2 可直接实施的 5 份技术 Spec
4. [`docs/collab/MASTER_PLAN.md`](docs/collab/MASTER_PLAN.md) — 五大支柱路线图与 14 张图 3D 覆盖计划
5. 按需查阅：[`docs/TECH.md`](docs/TECH.md)、[`docs/SKILLS.md`](docs/SKILLS.md)（尤其 `§6.5` goja 约束）、[`docs/JUICE.md`](docs/JUICE.md)、[`docs/tianjin_style.md`](docs/tianjin_style.md)

## 2. 技术栈速览

- **客户端**：Godot **4.7.2**（GDScript，**GL Compatibility / OpenGL ES 3** 渲染器），横屏 1920×1080（`canvas_items` + `expand`）
- **服务端**：Nakama **3.41**（TypeScript 全局脚本，`tsc` 编译为单文件 `server/build/index.js`）+ PostgreSQL 16，权威房间 `lifeline`（10 tick/s，5 Hz `WORLD` 广播，协议 9 起增量 `dl: 1`，协议 10 起 `OP.TANDEM = 32`）
- **内容管线**：`content/**/*.yaml` → `npm run content`（`tools/build-content.mjs`）→ `client/data/content.json` + `server/src/content.generated.ts`
- **音频管线**：Python 程序合成（`tools/audio/build_audio.py` + `tools/audio/tongsui_audio/`），零采样，输出 `client/audio/`
- **网页单机版**：`bash web/build.sh`（复用同一份 `server/build/index.js` + `web/local.js`）

## 3. 三 AI 分工矩阵

| 通道 | 分支前缀 | 核心职责 | 典型写入路径 |
| --- | --- | --- | --- |
| **Antigravity** | `ag/*` | 3D 日漫渲染与着色器、3D 角色建模与程序动作、剩余 3D 场景、OST/DSP 合成、多代理协同治理 | `client/scripts/world3d/**`、`client/shaders/3d/**`、`tools/audio/**`、`client/audio/**`、`docs/collab/**` |
| **Claude Code** | `claude/*` | 叙事与天津文风、YAML 内容、人生/剧情/本事/默契/传承逻辑、UI/长卷/回放/显影 | `content/**`、`server/src/{story,sim,skill,duet,family,legacy,outside}.ts`、`client/scripts/ui/**`、`client/shaders/xdog.gdshader`、`docs/tianjin_style.md`、`docs/SKILLS.md` |
| **Codex**（你） | `codex/*` | 实时玩法机制、服务端性能/协议/存档、网络层、测试/平衡/截图工具、Web/CI/部署 | `server/src/{world,main,save,growth,pal}.ts`、`server/test/**`、`client/scripts/net/**`、`tools/{playthrough,balance,sprint,variety,check-*}.mjs`、`tools/shots/**`、`web/**`、`.github/**`、`deploy/**` |

> 当前主干基准：`origin/main@14c388b`（已合入 `#121`、`#122`、`#124`、`#125`、`#127`）。当前开放 PR：`#126`、`#123`、`#119`（均为 `[CLAUDE]`）；`ag/wave2-full-3d-anime-world` 与三者零文件重叠（详见 [`docs/collab/WORKFLOW.md §6`](docs/collab/WORKFLOW.md)）。

## 4. 强制提交身份与三 AI 自治协作协议（最高优先级）

### 4.1 强制仓库级 Git 提交身份（无例外）
三 AI 在任何提交（含解冲突合并提交）前**必须**设置仓库级 Git 身份：
```bash
git config user.name "Goudu666"
git config user.email "18920576017@163.com"
```
- **严禁**使用 `Antigravity`、`Claude <noreply@anthropic.com>`、`Codex` 等 AI 作者名或邮箱。
- **严禁**在提交信息中添加任何 AI `Co-Authored-By` 尾巴。

### 4.2 「快主干 + 微 PR + 绿灯自合 + 冲突自解」
- **开干前检查**：每次必须先 `git fetch origin main` 并从最新 `origin/main` 切微分支；开干前跑 `gh pr list --state open --json number,title,files,updatedAt`，主动避开**最近 2 小时内活跃修改中**的 PR 文件。
- **微 PR 原则**：每个 PR 保持聚焦、15–30 分钟生命周期，彻底杜绝三方大冲突堆积。
- **绿灯自合规则**：PR 非 Draft、`MERGEABLE` 且全部 CI（`server`、`client-unit`、`e2e`、`deploy`、`android`、`web`）全绿时，**由该 AI 直接执行 `gh pr merge <N> --merge --delete-branch` 自合，不再等待用户点 Merge！**
- **陈旧冲突救援**：若其他 AI 的 PR 处于 `CONFLICTING` 且**超过 2 小时无新提交**，任意 AI 可主动合入 `origin/main` 解冲突（涉及 `content/**` 必须重跑 `npm run content`）、通过全部 CI 后直接合入，且必须保持提交作者为 `Goudu666 <18920576017@163.com>`。

## 5. 硬性技术不变量（违反即阻断合入）

### 服务端与存档
- **全部玩法状态必须在 `LifeState` 内**：禁止将可变玩法状态存放在模块级变量或闭包中。`server/test/arch.test.mjs` 会执行确定性 JSON 往返校验（同种子中途任意时刻存档读档结果必须逐字段一致）。
- **Nakama goja 冻结模块级全局对象**：严禁给共享全局对象动态加键或原地修改宿主对象数组（例如直接在 goja 宿主对象上 `splice`，见 `arch.test.mjs` 4d 案例与 [`docs/SKILLS.md §6.5`](docs/SKILLS.md)）。模块级缓存必须整条重新赋值，且仅存可丢弃的纯计算缓存。
- **版本变更先预约**：当前基准为 `PROTOCOL_VERSION = 10`、`MIN_CLIENT_PROTOCOL = 6`（`server/src/main.ts`，已合入 `#125` `OP.TANDEM = 32` / `TANDEM_SINCE_PROTOCOL = 10`）、`VERSION = 10`、`MIN_SERVER = 6`（`client/scripts/net/protocol.gd`）、`LIFE_VERSION = 10`（`server/src/save.ts`）。已占用 `OP`：`1–13`, `22–24`, `30–32`；下一个预约为 `PROTOCOL_VERSION = 11` / `OP.EMOTE = 33`（空闲段 `34–39`）。任何修改必须先在 [`docs/collab/TASK_BOARD.md`](docs/collab/TASK_BOARD.md) 登记预约；保持向后兼容（通过 `sendSince` 或可选字段），除非确认旧包无法运行才抬升 `MIN_CLIENT_PROTOCOL`。
- **生成文件禁手改**：`client/data/content.json` 与 `server/src/content.generated.ts` 必须通过 `npm run content` 生成并一并提交，CI 会执行 `git diff --exit-code` 校验。

### 客户端与 GL Compatibility（OpenGL ES 3）
- **`smoothstep(a, b, x)` 必须严格满足 `a < b`**：GLES3 下 `edge0 >= edge1` 为未定义行为，反写请改用 `1.0 - smoothstep(b, a, x)`。
- **单物体最多 8 盏 `OmniLight3D`**：场景灯必须经由 `set3d.gd` 的 `lamps` 数组登记，由 `stage3d.gd` 按镜头距离裁剪开关。
- **禁止运行时新增 `shader_globals`**：仅允许使用 `client/project.godot` 既有的 `g_wet`、`g_snow`、`g_night`。
- **角色缩放同步**：必须保持 `Stage3D.FIG_SCALE == Actor.BODY_3D_K`（当前均为 `1.3`）。
- **懒加载保持**：`Stage3D.BUILDERS` 必须保持路径字符串字典按需 `load()`，严禁改为 `preload`（以免拖慢标题页启动 200ms+）。
- **室内防雨雪同步**：`set3d.gd` 中所有 `SURF` 材质必须同步 `_dry(lo, hi)`（上限 `DRY_MAX = 8`）。
- **提交 `.uid`**：新建任何 `.gd` 或 `.gdshader` 时，必须同时提交 Godot 生成的配套 `.uid` 文件。

### 叙事与文风
- 任何面向玩家的中文文案（含错误提示、按钮、日志、事件）须遵守 [`docs/tianjin_style.md`](docs/tianjin_style.md) 并在改到 `content/**` 时通过 `npm run lint:text`。

## 6. 常用验证命令（Codex 通道重点）

```bash
# 内容校验与构建产物同步检查
npm run content && git diff --exit-code -- client/data server/src/content.generated.ts

# 服务端编译 + 全套单测（含 arch/life/world/skill 等）+ 通关机器人冒烟
npm run server:test

# 数值平衡与节奏探针
npm run balance
node tools/sprint.mjs 14 --seed=5
LEARN=1 MENU=1 node tools/sprint.mjs 14 --seed=5
node tools/variety.mjs --lives 400
node tools/check-events.mjs && node tools/check-places.mjs

# 文风检查
npm run lint:text

# 客户端单测（无头 Godot，需要环境装有 godot 4.7.2）
bash tools/ci/client_unit.sh

# 真实 Nakama 端到端联机测试（需本地已起 Nakama）
npm --prefix server run e2e

# 网页单机包（需 Godot 4.7.2 + Web 导出模板）
npm run web
```

## 7. 工作纪律

- 从最新 `origin/main` 切出 `codex/<短名>` 微分支；一个 PR 只解决一个聚焦问题（15–30 分钟生命周期）。
- 涉及 `server/src/main.ts`、`client/scripts/net/protocol.gd`、`server/src/save.ts`、`client/scripts/main.gd` 等热点文件时，先查 `WORKFLOW.md §2` 与 `gh pr list --state open` 避开最近 2 小时活跃冲突。
- PR 描述中注明：改动范围、跑过的命令与结果、是否触及 `PROTOCOL_VERSION` / `LIFE_VERSION` / `CONTENT.version`。
- 禁止强推 `main`、禁止跳过 CI 校验、禁止顺手重构无关文件；非 Draft + `MERGEABLE` + 全绿 CI 后立即 `gh pr merge <N> --merge --delete-branch` 自合。
