# 《同岁 · TONGSUI》总升级路线图（MASTER_PLAN）

> **愿景**：把《同岁》从「能跑通一生的孔版/微缩双人模拟」，升级为**日漫电影质感 × 14 张实时 3D 天津老城全覆盖 × 电影级呼吸感 OST × 温厚耐玩双人叙事**的精品独立游戏，同时守住**Android GLES3 流畅运行**与**克制的天津白描文风**两条底线。

基准提交：`origin/main@14c388b` · 规划波次：Wave 1（已完成）→ Wave 2（当前推进中）→ Wave 3（打磨发布）。

---

## 1. 五大核心支柱

### 支柱一：日漫 3D 渲染引擎（Visual & Shaders）
- **12-22 起**：场景的光、料、天空换成墨纸画风（`#165`），`anime_sky.gdshader` 由 `ink_sky.gdshader` 接替，移轴虚化和调色都撤了，现在的做法见 [STAGE3D.md](../STAGE3D.md)。下面这条是换之前的记录。
- **现状**：已合入 `#127`（Wave 1），落地 GL Compatibility（OpenGL ES 3）实时 3D 舞台（`stage3d.gd` + `post3d.gdshader` 移轴虚化/暖桃金 halation/调色/暗角 + `surface.gdshader` 日漫手绘光照 + `anime_sky.gdshader`/`river_water.gdshader`/`river_glint.gdshader`），并建立三档日漫风格参数（`qingtou` 清透 / `qingchun` 青春 / `huiben` 绘本，见 `figure3d.gd` `STYLES`）。显影管线（PR `#122`）已合入 `main`，待接线。
- **风险与缺口**：
  - 旧原型 `client/shaders/3d/face.gdshader` 中仍留有 `smoothstep(a, b, x)` 参数倒置（`a > b`），Wave 2 正在收尾（`T-VIS-01`）并新增全仓巡检脚本 `tools/check-shaders.mjs`（`T-VIS-02`）。
  - 天空、云层、远景氛围透视与时段色键需继续随新场景验收精调。
  - 显影管线（`#122`）已合入 `main`，尚未接入游戏内回忆/拍照流程（`T-VIS-07`）。
- **升级目标**：
  - 统一维持**时段 × 四季日漫色彩键**与**冷紫/靛蓝阴影色相规则**（见 [`ART_BIBLE_ANIME.md`](ART_BIBLE_ANIME.md)）。
  - 全量清理 3D 与 2D shader 的 `smoothstep` 倒置与无用分支，落地 `tools/check-shaders.mjs` 防回归。
  - 打通 `post3d.gdshader` 与青梅孔版 UI 的明度/色温衔接（雨天湿润反射、雪天静谧泛蓝、傍晚暖橙逆光）。
  - Wave 2 完成 `#122` 显影管线接入，形成「现实照片 → XDoG 线稿 → 双色套印回忆卡」闭环。

### 支柱二：日漫角色建模与表现（Characters & Acting）
- **现状**：`figure3d.gd` 已随 `#127` 完成 Wave 1 建模精修（3D 小鼻梁、小梅双马尾、老年银灰发髻、去塑料高光、柔化手肘与纤手），保留无外部模型依赖的程序化关节人偶（五阶段身高与头身比、21 套专属循环动作 + 5 种情绪动作、`face_anime.gdshader` 与 `hair_anime.gdshader`），并与 `actor.gd` 同步 `FIG_SCALE = BODY_3D_K = 1.3`。
- **升级目标**：
  - 有 Godot 环境后重拍 `title`/`ch1`/`ch3`/`ch5`/`ch7` 复核五阶段头身比、刘海发丝与老年眼神细节。
  - 补强双人互动表现：**挥手/呼唤 Ping 姿态**、**雨天共伞动画与道具**（Wave 2 `T-MOD-03` `IN_PROGRESS`）、**拉钩约定瞬间定格动作**、以及 `did.j`「TA 来了」追赶感动作衔接。
  - 补齐四季日常服饰变化（冬棉袄围巾、夏短袖草帽、雨天透明伞/油布伞）。

### 支柱三：14/14 3D 全场景覆盖（World Coverage）
全游戏共 **14 张地图**（定义于 `content/maps/*.yaml`），目标实现 100% 实时 3D 覆盖并保持 `Stage3D.BUILDERS` 懒加载与 `KEEP_SETS = 3` 内存上限：

| 波次 | 数量 | 地图列表（`id` / 名称 / 特点） | 当前状态 |
| --- | :---: | --- | --- |
| **存量基座** | **7** | `street`（楼下）、`building`（楼里，三层剖面+楼顶）、`river`（海河边+铁桥）、`primary`（小学）、`middle`（中学）、`across`（河对岸）、`market`（早市） | **`DONE`**（`building`/`primary`/`middle` 合批已随 `#121` 合入 `main`） |
| **Wave 1** | **3** | `park`（公园：椭圆湖、亭子、写水字空地）、`seaside`（海边：海街、沙滩、礁石、栈桥、招待所）、`village`（乡下：村口、姥姥院、玉米地、河沟、晒场） | **`DONE`**（已随 `#127` 合入 `main`） |
| **Wave 2** | **4** | `newhome`（新家：屋里、电梯间、小区花园+阳台望河）、`hospital`（医院：挂号大厅、走廊开水房、病房折叠椅）、`away`（外地：车站、学校、夜市、上班地、邮局）、`rental`（出租屋：十平米小屋+公用厨房） | **`IN_PROGRESS`**（`T-SCN-11..14`，本批冲刺 14/14 全 3D） |

- **环境叙事增厚**：
  - Wave 2 Spec 3（`T-SCN-15`，`IN_PROGRESS`）：在 `building3d` 与 `newhome3d` 中**只读展示** `homes`（`hm_*`）、`skills`（`sk_*`）、`legacy`（`heirlooms`/`traces`/`remembered`）与 `flags` 对应老物件陈列。
  - Wave 2 Spec 4（`T-SCN-16`，`IN_PROGRESS`）：在室外场景注入**四季 3D 街景/海河奇观**（春风筝、夏冰棍车/楼顶西瓜、秋大白菜板车、冬海河冰车与过年红灯笼）。

### 支柱四：日漫电影级 OST 与空间音效（Audio & Soundscape）
- **现状**：全部声音由 `tools/audio/` 程序合成（零采样），已随 `#127` 合入电影级配乐引擎与 DSP 升级（`hall_reverb`/`warmth`/`humanize`/`windchime` + 钢琴/弦乐/木吉他精修，待有 `numpy`/`scipy`/`ffmpeg` 环境重烘 `client/audio/music/*.ogg`）。保留 D 宫五声「青拨梅吟」16 小节主题、5 阶段乐器演变、8 分轨同步播放（`AudioStreamSynchronized`）、R&B 七九和弦色彩、侧链呼吸与 `soundscape.json` 空间环境音。局限：**合成者无耳**，音量与音色急需真人戴耳机审听调优。
- **升级目标**：
  - 保留「一个主题用一辈子」「青梅一逗一捧」「童年密、老年稀」核心基因，重烘并验收电影级空间混响、乐器起音瞬态与情绪段落衔接。
  - 在 `client/audio/soundscape.json` 补齐全部 14 张图（尤其 Wave 1/2 新增的 `park`/`seaside`/`village`/`newhome`/`hospital`/`away`/`rental`）的专属空间环境床与单发声。
  - 为 Wave 2 新玩法合成专用 SFX：挥手/呼唤轻哨/响铃、拉钩约定双音泛音印章、`did.j`「TA 来了」双拍和弦点睛、结局长卷一生回放混音过渡（`#124` 已合入，待 `T-AUD-05` 细调）。
  - 建立 **真人试听微调轮（`T-AUD-06`）**：基于录屏混音表逐项标定刺耳频段与相对 dB。

### 支柱五：更深游戏性与内容厚度（Gameplay & Content）
- **现状**：已具备投胎、一天五段、主线七章、人生关口、传承（老物件与住户本）、年代大事、家里的东西（`home.ts`）、孩子（`family.ts`）、门路（`circle.ts`）、本事（`skill.ts`）、写信（`post.ts`）、爽感飘字（`JUICE.md`）、结局长卷一生回放（`#124` 已合入）、双人同时动手默契事「一二三」（`#125` 已合入，`PROTOCOL_VERSION = 10` / `OP.TANDEM = 32`）。核心玩法打磨 PR **`#126`**（选了要有下文、钱要像钱、后半生心愿、对门电脑）与童年四样本事 PR **`#119`** 仍在开放队列中。
- **核心痛点**（来自 `docs/SKILLS.md §八` 与 `docs/JUICE.md §以后`）：
  - 成年期日子过稀（四十五岁前有时只剩 1 个日子），本事往往等到眼前那道关出现才提示，为时已晚。
  - 街景同框缺少轻量的即时社交反馈（只能走过去做同一件事，不能主动招呼/共伞）。
  - `did.j`（TA 后赶上补搭伴）和普通搭伴共用同一方印，情绪峰值被浪费。
  - 新增 3D 化的 7 张图（`park`/`seaside`/`village`/`newhome`/`hospital`/`away`/`rental`）缺乏足量专属白描事件来撑起探索欲望。
  - `sprint.mjs` / `playthrough.mjs` 同种子运行偶发结果漂移，削弱数值对比可信度。
- **升级目标**（详规见 [`GAMEPLAY_UPGRADE.md`](GAMEPLAY_UPGRADE.md)）：
  - Spec 1：街景双人快捷互动与挥手/呼唤 Ping（预约 `PROTOCOL_VERSION=11` / `OP.EMOTE=33`，零存档变更，含雨天共伞）。
  - Spec 2：阶段「拉钩约定」（可选 `LifeState.promises`，`LIFE_VERSION: 10 → 11`，不破坏旧机器人校准，印上长卷）。
  - Spec 3：3D 家居记忆/本事/老物件陈列（零服务端改动，`T-SCN-15` `IN_PROGRESS`）。
  - Spec 4：四季 3D 街景/海河奇观（客户端季节驱动，`T-SCN-16` `IN_PROGRESS`）。
  - Spec 5：成年期节奏优化、关口纸带本事提前预告、`did.j`「TA 来了」独立爽感印章，以及 7 张新 3D 地图配套剧情事件。

---

## 2. 分波次推进表与里程碑闸门

| 波次 | 重点目标 | 关键交付 | 退出闸门（Exit Gate） |
| --- | --- | --- | --- |
| **Wave 1**（已完成） | 搭治理底座 + 10/14 场景 3D 化 + 日漫美术定调 | `#121`、`#122`、`#124`、`#125`、`#127` 已全部合入 `main@14c388b`；协同规范 + 日漫渲染/角色 + `park`/`seaside`/`village` 3D + 电影级配乐引擎 | 已达成（`main@14c388b`） |
| **Wave 2**（当前） | 14/14 场景收官 + 5 份玩法/表现 Spec 落地 + 音效扩容 + 自治协同升级 | `newhome`/`hospital`/`away`/`rental` 3D（`IN_PROGRESS`）；`T-SCN-15/16`、`T-VIS-01/02`、`T-MOD-03`（`IN_PROGRESS`）；收口开放 PR `#126`/`#123`/`#119`；推进 Spec 1–5 与 `#122` 显影管线接入 | 14/14 图全 3D；`PROTOCOL_VERSION=11`、`LIFE_VERSION=11` 平滑升级通过 `arch.test.mjs` + `e2e`；新增事件 100% 通过 `npm run lint:text` 与 `variety.mjs`；全仓通过 `tools/check-shaders.mjs` |
| **Wave 3**（打磨发布） | 真机性能/听感校准 + 平衡收口 + 发行包 | Android GLES3 真机帧率与内存验收；真人试听音频精调；`sprint.mjs` 随机数稳定性修复；20:9 刘海与 Web 端全回归 | 低中端安卓机稳定 ≥ 30 FPS（自动回退 2D 阈值实测）；`build.yml` + `web.yml` 全绿；无已知 P0/P1 阻断问题 |

---

## 3. 核心风险登记册

| 风险 | 影响 | 缓解策略 | 负责 |
| --- | --- | --- | --- |
| **Android GLES3 `smoothstep` 倒置 / 多光源掉帧** | 真机脸部/高光异常、帧率低于 22 FPS 触发回退 2D | 全面静态扫描 `a < b`；单物 ≤ 8 盏 `OmniLight3D`；保留 `Stage3D.auto_off` 兜底；Wave 3 实机测温降频 | `[AG]` |
| **Nakama goja 冻结全局对象 / 宿主数组 `splice`** | 线上房间崩溃（Node 单测漏检） | 写死在 `AGENTS.md`/`CLAUDE.md`；涉及缓存/数组改造必经 goja 模拟测试与 `arch.test.mjs` | `[CODEX]`/`[CLAUDE]` |
| **前后端版本错开（APK vs 服务器）** | 老玩家进房卡死或丢数据 | `PROTOCOL_VERSION` / `LIFE_VERSION` 预约制；新 op 走 `sendSince`；可选字段向后兼容 | `[CODEX]` |
| **三 AI 并行修改热点文件冲突** | `content.json` / `main.gd` / `set3d.gd` 合并出错 | `WORKFLOW.md §2` 避冲突表 + 单生成产物队列合入 | 全体 |
| **程序合成音频缺乏人耳审听** | 个别音色刺耳、室内外混音失衡 | 保留 `analyze.py` 响度基准，Wave 3 安排真人耳机过表（`T-AUD-06`） | `[AG]` + 人类制作人 |
| **剧情扩写偏离天津克制文风** | 方言堆砌、说书腔、字数超限 | 强制 `npm run lint:text` + 人工对照 `docs/tianjin_style.md §1.4` 三个测试 | `[CLAUDE]` |
| **量表随机数不稳定** | 数值改动能否改善难以定量证实 | 设立 `T-ENG-03` 固定 `sprint.mjs` / `playthrough.mjs` 种子复现性 | `[CODEX]` |
