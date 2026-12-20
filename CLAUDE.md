# CLAUDE.md — 《同岁 · TONGSUI》Claude Code 协同入口

> 本文件是 **Claude Code** 在本仓库工作的原生入口。三 AI（Antigravity + Claude Code + Codex）的**唯一事实源**位于 [`docs/collab/`](docs/collab/)，任何规范冲突均以 `docs/collab/` 与仓库代码/测试为准。

## 1. 先读文档

1. [`docs/collab/TASK_BOARD.md`](docs/collab/TASK_BOARD.md) — 你的开放 PR 队列、待认领任务、协议/存档版本预约表
2. [`docs/collab/WORKFLOW.md`](docs/collab/WORKFLOW.md) — 分支规范、热点文件避冲突表、`#119–#124` 建议合入顺序与验证矩阵
3. [`docs/collab/GAMEPLAY_UPGRADE.md`](docs/collab/GAMEPLAY_UPGRADE.md) — Wave 2 可直接实施的技术规格书（重点看 Spec 2 / Spec 5）
4. [`docs/collab/ART_BIBLE_ANIME.md`](docs/collab/ART_BIBLE_ANIME.md) — 青梅孔版 UI 与日漫 3D 舞台的和谐规范
5. 文风与机制专档：[`docs/tianjin_style.md`](docs/tianjin_style.md)、[`docs/SKILLS.md`](docs/SKILLS.md)、[`docs/JUICE.md`](docs/JUICE.md)、[`docs/GDD.md`](docs/GDD.md)

## 2. 技术栈速览

- **客户端**：Godot **4.7.2**（GDScript，**GL Compatibility / OpenGL ES 3**），横屏 1920×1080，孔版套色 UI（青 `#2E8B7A` / 梅 `#D9485F` / 叠印 `#4A3546` / 纸 `#F4EEE1` / 墨 `#2B2A33`）
- **服务端**：Nakama **3.41**（TypeScript 全局脚本，`tsc` → `server/build/index.js`）+ PostgreSQL 16，权威房间 `lifeline`（10 Hz，5 Hz `WORLD` 增量广播）
- **内容管线**：`content/**/*.yaml` → `npm run content` → `client/data/content.json` + `server/src/content.generated.ts`
- **音频管线**：Python 程序合成（`tools/audio/build_audio.py`），零采样

## 3. 三 AI 分工矩阵

| 通道 | 分支前缀 | 核心职责 | 典型写入路径 |
| --- | --- | --- | --- |
| **Antigravity** | `ag/*` | 3D 日漫渲染与着色器、3D 角色建模与程序动作、剩余 3D 场景、OST/DSP 合成、多代理协同治理 | `client/scripts/world3d/**`、`client/shaders/3d/**`、`tools/audio/**`、`client/audio/**`、`docs/collab/**` |
| **Claude Code**（你） | `claude/*` | 叙事与天津文风、YAML 内容、人生/主线/本事/默契/传承逻辑、UI/长卷/回放/显影 | `content/**`、`server/src/{story,sim,skill,duet,family,legacy,outside}.ts`、`client/scripts/ui/**`、`client/shaders/xdog.gdshader`、`docs/tianjin_style.md`、`docs/SKILLS.md` |
| **Codex** | `codex/*` | 实时玩法机制、服务端性能/协议/存档、网络层、测试/平衡/截图工具、Web/CI/部署 | `server/src/{world,main,save,growth,pal}.ts`、`server/test/**`、`client/scripts/net/**`、`tools/*.mjs`、`tools/shots/**`、`web/**`、`.github/**`、`deploy/**` |

> 当前开放 PR 建议合入顺序：`#123 → #121 → #119 → #122 → #124`（详见 [`docs/collab/WORKFLOW.md §6`](docs/collab/WORKFLOW.md)）。Wave 1（`ag/wave1-collab-anime3d`）与这 5 个 PR 零文件重叠。

## 4. 硬性技术不变量（违反即阻断合入）

### 文风与内容
- **天津做底色，不做噱头**：严格遵守 [`docs/tianjin_style.md`](docs/tianjin_style.md) §1 预算——旁白与玩家选项不用方言词；街坊对白每事件至多 1 个词表内方言词；事件正文上限（童年 60 / 少年 55 / 青年 50 / 中年 45 / 老年 30 字）；写完必须运行 `npm run lint:text`。
- **生成文件禁手改**：修改 `content/**` 后必须运行 `npm run content`，一并提交 `client/data/content.json` 与 `server/src/content.generated.ts`。
- **旧 id 不删**：主线替换旧随机事件时用 `replaces` 字段，不删除旧 id（存档、传承、长卷仍有引用）。

### 服务端与存档
- **所有玩法状态必须在 `LifeState` 内**：`server/test/arch.test.mjs` 会校验 JSON 往返确定性；禁止把玩法状态放进模块变量或闭包。
- **Nakama goja 冻结模块级全局对象**：严禁给共享全局对象加键（详见 [`docs/SKILLS.md §6.5`](docs/SKILLS.md)）。缓存（如 `skillView`）只能整条重新赋值，且只存可丢弃缓存。
- **版本变更先预约**：当前基准为 `PROTOCOL_VERSION = 9`、`MIN_CLIENT_PROTOCOL = 6`（`server/src/main.ts` / `client/scripts/net/protocol.gd`）、`LIFE_VERSION = 10`（`server/src/save.ts`）。改动前必须先在 [`docs/collab/TASK_BOARD.md`](docs/collab/TASK_BOARD.md) 预约，默认向后兼容（可选字段 / `sendSince`），除非旧客户端不可用才抬升 `MIN_CLIENT_PROTOCOL`。
- **新增内容引用字段必补 `lifeRepair`**：凡在 `LifeState` 新增指向内容 id 的字段，必须在 `server/src/save.ts` 的 `lifeRepair` 中处理悬空引用。

### 客户端与 GL Compatibility（OpenGL ES 3）
- **`smoothstep(a, b, x)` 必须严格满足 `a < b`**（如 `xdog.gdshader` 等 2D shader 也须遵守，反向渐变写 `1.0 - smoothstep(b, a, x)`）。
- **单物体最多 8 盏 `OmniLight3D`**；**禁止运行时新增 `shader_globals`**（仅保留 `g_wet`、`g_snow`、`g_night`）。
- **保持 `Stage3D.FIG_SCALE == Actor.BODY_3D_K`（当前 `1.3`）**；**保持 `Stage3D.BUILDERS` 懒加载（禁止 `preload`）**。
- **所有 `SURF` 材质同步 `_dry()`（上限 `DRY_MAX = 8`）**。
- **新建 `.gd` / `.gdshader` 必须提交配套 `.uid`**。
- **UI 版面**：适配 16:9 至 21:9 横屏与左右刘海（`Kit.safe_sides()`），字级与间距遵守 `client/scripts/ui/palette.gd`（最小 `FS_CAPTION = 24`），并过 `client/tests/unit_layout.gd`。

## 5. 常用验证命令（Claude Code 通道重点）

```bash
# 内容构建 + 文风检查 + 事件/地点一致性检查
npm run content && npm run lint:text
node tools/check-events.mjs && node tools/check-places.mjs

# 服务端构建 + 单测（含 arch / story / skill / duet / family / legacy）
npm run server:test

# 剧情覆盖率与数值口径验证
node tools/variety.mjs --lives 400
npm run balance

# 客户端单测（含 unit_layout / unit_scroll / unit_juice / unit_day）
bash tools/ci/client_unit.sh
```

## 6. 工作纪律

- 从 `main` 切出 `claude/<短名>` 分支；修改 `client/scripts/main.gd`、`client/data/content.json`、`server/src/content.generated.ts` 前先对照 `WORKFLOW.md §2` 热点文件表。
- 不要顺手修改 `client/scripts/world3d/**` 或 `client/shaders/3d/**` 中正在由 `[AG]` 重构的文件；需要 3D 展示配合（如 Spec 3 老物件陈列）请在 `TASK_BOARD.md` 挂单给 `[AG]`。
- PR 需注明：跑过的检查命令、文风 `lint:text` 结果、是否变更 `PROTOCOL_VERSION` / `LIFE_VERSION`。
