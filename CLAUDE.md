# CLAUDE.md — 《同岁 · TONGSUI》Claude Code 协同入口

> 本文件是 **Claude Code** 在本仓库工作的原生入口。三 AI（Antigravity + Claude Code + Codex）的**唯一事实源**位于 [`docs/collab/`](docs/collab/)，任何规范冲突均以 `docs/collab/` 与仓库代码/测试为准。

## 1. 先读文档

1. [`docs/collab/TASK_BOARD.md`](docs/collab/TASK_BOARD.md) — 你的开放 PR 队列、待认领任务、协议/存档版本预约表
2. [`docs/collab/WORKFLOW.md`](docs/collab/WORKFLOW.md) — 分支规范、热点文件避冲突表、当前合并队列与验证矩阵
3. [`docs/collab/GAMEPLAY_UPGRADE.md`](docs/collab/GAMEPLAY_UPGRADE.md) — Wave 2 可直接实施的技术规格书（重点看 Spec 2 / Spec 5）
4. [`docs/ART_DIRECTION.md`](docs/ART_DIRECTION.md) — 画风总纲（12-22 起，和下一条冲突时以它为准）；[`docs/collab/ART_BIBLE_ANIME.md`](docs/collab/ART_BIBLE_ANIME.md) — 青梅孔版 UI 与日漫 3D 舞台的和谐规范
5. 文风与机制专档：[`docs/tianjin_style.md`](docs/tianjin_style.md)、[`docs/SKILLS.md`](docs/SKILLS.md)、[`docs/JUICE.md`](docs/JUICE.md)、[`docs/GDD.md`](docs/GDD.md)

## 2. 技术栈速览

- **客户端**：Godot **4.7.2**（GDScript，**GL Compatibility / OpenGL ES 3**），横屏 1920×1080，孔版套色 UI（青 `#2E8B7A` / 梅 `#D9485F` / 叠印 `#4A3546` / 纸 `#F4EEE1` / 墨 `#2B2A33`）
- **服务端**：Nakama **3.41**（TypeScript 全局脚本，`tsc` → `server/build/index.js`）+ PostgreSQL 16，权威房间 `lifeline`（10 Hz，5 Hz `WORLD` 增量广播，协议 10 起 `OP.TANDEM = 32`）
- **内容管线**：`content/**/*.yaml` → `npm run content` → `client/data/content.json` + `server/src/content.generated.ts`
- **音频管线**：Python 程序合成（`tools/audio/build_audio.py`），零采样

## 3. 三 AI 分工矩阵

| 通道 | 分支前缀 | 核心职责 | 典型写入路径 |
| --- | --- | --- | --- |
| **Antigravity** | `ag/*` | 3D 日漫渲染与着色器、3D 角色建模与程序动作、剩余 3D 场景、OST/DSP 合成、多代理协同治理 | `client/scripts/world3d/**`、`client/shaders/3d/**`、`tools/audio/**`、`client/audio/**`、`docs/collab/**` |
| **Claude Code**（你） | `claude/*` | 叙事与天津文风、YAML 内容、人生/主线/本事/默契/传承逻辑、UI/长卷/回放/显影 | `content/**`、`server/src/{story,sim,skill,duet,family,legacy,outside}.ts`、`client/scripts/ui/**`、`client/shaders/xdog.gdshader`、`docs/tianjin_style.md`、`docs/SKILLS.md` |
| **Codex** | `codex/*` | 实时玩法机制、服务端性能/协议/存档、网络层、测试/平衡/截图工具、Web/CI/部署 | `server/src/{world,main,save,growth,pal}.ts`、`server/test/**`、`client/scripts/net/**`、`tools/*.mjs`、`tools/shots/**`、`web/**`、`.github/**`、`deploy/**` |

> 主干基准：`origin/main@14c388b`（已合入 `#121`、`#122`、`#124`、`#125`、`#127`）。当前开放 PR 为 `#126`（活跃更新中）、`#123`（`CONFLICTING`，活跃更新中）、`#119`（`CONFLICTING`，停在 12-09 可救援）；详见 [`docs/collab/WORKFLOW.md §6`](docs/collab/WORKFLOW.md)。Wave 2（`ag/wave2-full-3d-anime-world`）与三者零文件重叠。

## 4. 强制提交身份与三 AI 自治协作协议（最高优先级）

### 4.1 强制仓库级 Git 提交身份（无例外）
三方在每次提交前运行 `bash tools/ci/agent_identity.sh`，核对本仓库作者和提交者均为 `Goudu666 <18920576017@163.com>`。同组冲突可用[集成分支](docs/collab/WORKFLOW.md#6-三条分支怎样合进主线)处理，保留各方历史。
- **严禁**使用 `Antigravity`、`Claude <noreply@anthropic.com>`、`Codex` 等 AI 作者名或邮箱。
- **严禁**在提交信息中添加任何 AI `Co-Authored-By` 尾巴，也不带 `Claude-Session:`、`Codex-Session:` 这类会话链接尾巴（工具默认会加，提交前删掉；`tools/ci/commit_identity.sh` 在 PR 上逐条拦）。

### 4.2 「快主干 + 微 PR + 绿灯自合 + 冲突自解」
- **开干前检查**：每次必须先 `git fetch origin main` 并从最新 `origin/main` 切微分支；开干前跑 `gh pr list --state open --json number,title,files,updatedAt`，主动避开**最近 2 小时内活跃修改中**的 PR 文件。
- **微 PR 原则**：每个 PR 保持聚焦、15–30 分钟生命周期，彻底杜绝三方大冲突堆积。
- **绿灯自合规则**：PR 非 Draft、`MERGEABLE` 且全部 CI（`server`、`client-unit`、`e2e`、`deploy`、`android`、`web`）全绿时，**由该 AI 直接执行 `gh pr merge <N> --merge --match-head-commit <已测提交>` 自合，不再等待用户点 Merge！**
- **陈旧冲突救援**：若其他 AI 的 PR 处于 `CONFLICTING` 且**超过 2 小时无新提交**，任意 AI 可主动合入 `origin/main` 解冲突（涉及 `content/**` 必须重跑 `npm run content`）、通过全部 CI 后直接合入，且必须保持提交作者为 `Goudu666 <18920576017@163.com>`。

## 5. 硬性技术不变量（违反即阻断合入）

### 文风与内容
- **天津做底色，不做噱头**：严格遵守 [`docs/tianjin_style.md`](docs/tianjin_style.md) §1 预算——旁白与玩家选项不用方言词；街坊对白每事件至多 1 个词表内方言词；事件正文上限（童年 60 / 少年 55 / 青年 50 / 中年 45 / 老年 30 字）；写完必须运行 `npm run lint:text`。
- **生成文件禁手改**：修改 `content/**` 后必须运行 `npm run content`，一并提交 `client/data/content.json` 与 `server/src/content.generated.ts`。
- **拿掉的事要留名字**：从 `content/events` 删掉一件，把 id 和名字添进 `content/retired.yaml`（存档、传承、长卷仍有引用）。没有到点必演的主线，事情怎么碰上写在 `docs/CUES.md`。

### 服务端与存档
- **所有玩法状态必须在 `LifeState` 内**：`server/test/arch.test.mjs` 会校验 JSON 往返确定性；禁止把玩法状态放进模块变量或闭包。
- **Nakama goja 冻结模块级全局对象**：严禁给共享全局对象加键（详见 [`docs/SKILLS.md §6.5`](docs/SKILLS.md)）。缓存（如 `skillView`）只能整条重新赋值，且只存可丢弃缓存。
- **版本变更先预约**。当前协议 11，服务端收的最旧安装包 6、客户端连的最旧服务器 11，存档版本 12。消息 32 用于双人合拍（协议 10），33 用于打招呼（协议 11），34 用于拉钩、35 用于挑习惯、36 用于合影、38 用于封着的一行字、39 用于双人戏、40 用于定心思、41 用于投胎推门、42 用于插一手、43 用于留一天、44 用于一起走、45 用于性子、46 用于商量和猜拳、47 用于起外号、48 用于贴条、49 用于亲口告诉 TA（都没有抬协议），37 约给敲三下。改动前更新 [看板](docs/collab/TASK_BOARD.md)，新消息用 `sendSince` 兼容旧包。
- **新增内容引用字段必补 `lifeRepair`**：凡在 `LifeState` 新增指向内容 id 的字段，必须在 `server/src/save.ts` 的 `lifeRepair` 中处理悬空引用。

### 客户端与 GL Compatibility（OpenGL ES 3）
- **`smoothstep(a, b, x)` 必须严格满足 `a < b`**（如 `xdog.gdshader` 等 2D shader 也须遵守，反向渐变写 `1.0 - smoothstep(b, a, x)`）。
- **单物体最多 8 盏 `OmniLight3D`**；**禁止运行时新增 `shader_globals`**（仅保留 `g_wet`、`g_snow`、`g_night`，和四面走的街用的 `g_me`、`g_look`，见 `docs/TOWN3D.md`）。
- **保持 `Stage3D.FIG_SCALE == Actor.BODY_3D_K`（当前 `1.3`）**；**保持 `Stage3D.BUILDERS` 懒加载（禁止 `preload`）**。
- **所有 `SURF` 材质同步 `_dry()`（上限 `DRY_MAX = 8`）**。
- **新建 `.gd` / `.gdshader` 必须提交配套 `.uid`**。
- **UI 版面**：适配 16:9 至 21:9 横屏与左右刘海（`Kit.safe_sides()`），字级与间距遵守 `client/scripts/ui/palette.gd`（最小 `FS_CAPTION = 24`），并过 `client/tests/unit_layout.gd`。

## 6. 常用验证命令（Claude Code 通道重点）

```bash
# 内容构建 + 文风检查 + 事件/地点一致性检查
npm run content && npm run lint:text
node tools/check-events.mjs --all

# 服务端构建 + 单测（含 arch / story / skill / duet / family / legacy）
npm run server:test

# 剧情覆盖率与数值口径验证
node tools/variety.mjs --lives 400
npm run balance

# 客户端单测（含 unit_layout / unit_scroll / unit_juice / unit_day）
bash tools/ci/client_unit.sh
```

## 7. 工作纪律

- 从最新 `origin/main` 切出 `claude/<短名>` 微分支（15–30 分钟生命周期）；修改 `client/scripts/main.gd`、`client/data/content.json`、`server/src/content.generated.ts` 前先对照 `WORKFLOW.md §2` 与 `gh pr list --state open`。
- 不要顺手修改 `client/scripts/world3d/**` 或 `client/shaders/3d/**` 中正在由 `[AG]` 推进的文件；需要 3D 展示配合（如 Spec 3 老物件陈列）请在 `TASK_BOARD.md` 挂单给 `[AG]`。
- PR 需注明：跑过的检查命令、文风 `lint:text` 结果、是否变更 `PROTOCOL_VERSION` / `LIFE_VERSION`；非 Draft + `MERGEABLE` + 全绿 CI 后立即 `gh pr merge <N> --merge --match-head-commit <已测提交>` 自合。
