# 《同岁 · TONGSUI》总升级路线图（MASTER_PLAN）

> **愿景**：把《同岁》从「能跑通一生的孔版/微缩双人模拟」，升级为**日漫电影质感 × 14 张实时 3D 天津老城全覆盖 × 电影级呼吸感 OST × 温厚耐玩双人叙事**的精品独立游戏，同时守住**Android GLES3 流畅运行**与**克制的天津白描文风**两条底线。

基准提交：`main@39c7983` · 规划波次：Wave 1（进行中）→ Wave 2（核心扩建）→ Wave 3（打磨发布）。

---

## 1. 五大核心支柱

### 支柱一：日漫 3D 渲染引擎（Visual & Shaders）
- **现状**：已落地 GL Compatibility（OpenGL ES 3）实时 3D 舞台（`stage3d.gd` + `post3d.gdshader` 移轴虚化/暖桃金 halation/调色/暗角 + `surface.gdshader` 日漫手绘光照 + `anime_sky.gdshader`/`river_water.gdshader`/`river_glint.gdshader`），并建立三档日漫风格参数（`qingtou` 清透 / `qingchun` 青春 / `huiben` 绘本，见 `figure3d.gd` `STYLES`）。
- **风险与缺口**：
  - 旧原型 `client/shaders/3d/face.gdshader` 中仍留有 `smoothstep(a, b, x)` 参数倒置（`a > b`），在真机 GLES3 驱动上属未定义行为（`face_anime.gdshader` 与 `hair_anime`/`toon` 已于 Wave 1 修清）。
  - 天空、云层、远景氛围透视与时段色键尚未统一对齐日漫美术圣经。
  - 显影管线（PR `#122`）尚未接入游戏内回忆/拍照流程。
- **升级目标**：
  - 建立统一的**时段 × 四季日漫色彩键**与**冷紫/靛蓝阴影色相规则**（见 [`ART_BIBLE_ANIME.md`](ART_BIBLE_ANIME.md)）。
  - 全量清理 3D 与 2D shader 的 `smoothstep` 倒置与无用分支，确保真机 GLES3 画面与桌面完全一致。
  - 打通 `post3d.gdshader` 与青梅孔版 UI 的明度/色温衔接（雨天湿润反射、雪天静谧泛蓝、傍晚暖橙逆光）。
  - Wave 2 完成 `#122` 显影管线接入，形成「现实照片 → XDoG 线稿 → 双色套印回忆卡」闭环。

### 支柱二：日漫角色建模与表现（Characters & Acting）
- **现状**：`figure3d.gd` 已实现无外部模型依赖的程序化关节人偶（五阶段身高与头身比、21 套专属循环动作 + 5 种情绪动作、`face_anime.gdshader` 与 `hair_anime.gdshader`），并与 `actor.gd` 同步 `FIG_SCALE = BODY_3D_K = 1.3`。
- **升级目标**：
  - 打磨五阶段头身比、刘海与发丝层次、双层虹膜高光与随年龄变化的眼神细节（童年红晕 → 老年笑纹），消除远景「脸糊」问题。
  - 补强双人互动表现：**挥手/呼唤 Ping 姿态**、**雨天共伞动画与道具**、**拉钩约定瞬间定格动作**、以及 `did.j`「TA 来了」追赶感动作衔接。
  - 补齐四季日常服饰变化（冬棉袄围巾、夏短袖草帽、雨天透明伞/油布伞）。

### 支柱三：14/14 3D 全场景覆盖（World Coverage）
全游戏共 **14 张地图**（定义于 `content/maps/*.yaml`），目标实现 100% 实时 3D 覆盖并保持 `Stage3D.BUILDERS` 懒加载与 `KEEP_SETS = 3` 内存上限：

| 波次 | 数量 | 地图列表（`id` / 名称 / 特点） | 当前状态 |
| --- | :---: | --- | --- |
| **存量基座** | **7** | `street`（楼下）、`building`（楼里，三层剖面+楼顶）、`river`（海河边+铁桥）、`primary`（小学）、`middle`（中学）、`across`（河对岸）、`market`（早市） | 已有实时 3D；`building`/`primary`/`middle` 合批优化在 PR `#121` |
| **Wave 1** | **3** | `park`（公园：椭圆湖、亭子、写水字空地）、`seaside`（海边：海街、沙滩、礁石、栈桥、招待所）、`village`（乡下：村口、姥姥院、玉米地、河沟、晒场） | 本波次 `[AG]` 新增构建 |
| **Wave 2** | **4** | `newhome`（新家：屋里、电梯间、小区花园+阳台望河）、`hospital`（医院：挂号大厅、走廊开水房、病房折叠椅）、`away`（外地：车站、学校、夜市、上班地、邮局）、`rental`（出租屋：十平米小屋+公用厨房） | 待建，见 `TASK_BOARD.md` `T-SCN-11..14` |

- **环境叙事增厚**：
  - Wave 2 Spec 3：在 `building3d` 与 `newhome3d` 中**只读展示** `homes`（`hm_*`）、`skills`（`sk_*`）、`legacy`（`heirlooms`/`traces`/`remembered`）与 `flags` 对应老物件陈列。
  - Wave 2 Spec 4：在室外场景注入**四季 3D 街景奇观**（春风筝、夏冰棍车/楼顶西瓜、秋大白菜板车、冬海河冰车与过年红灯笼）。

### 支柱四：日漫电影级 OST 与空间音效（Audio & Soundscape）
- **现状**：全部声音由 `tools/audio/` 程序合成（零采样），已具备 D 宫五声「青拨梅吟」16 小节主题、5 阶段乐器演变、8 分轨同步播放（`AudioStreamSynchronized`）、R&B 七九和弦色彩、侧链呼吸与 `soundscape.json` 空间环境音。局限：**合成者无耳**，音量与音色急需真人戴耳机审听调优。
- **升级目标**：
  - 保留「一个主题用一辈子」「青梅一逗一捧」「童年密、老年稀」核心基因，提升电影级空间混响、乐器起音瞬态、动态表情与情绪段落衔接。
  - 在 `client/audio/soundscape.json` 补齐全部 14 张图（尤其 Wave 1/2 新增的 `park`/`seaside`/`village`/`newhome`/`hospital`/`away`/`rental`）的专属空间环境床与单发声（海浪/鸥鸣、蝉鸣鸡叫、湖水二胡/水笔、医院开水房白气与监护低音、异乡夜市与火车站播报底噪）。
  - 为 Wave 2 新玩法合成专用 SFX：挥手/呼唤轻哨/响铃、拉钩约定双音泛音印章、`did.j`「TA 来了」双拍和弦点睛、结局长卷一生回放过渡（配合 `#124`）。
  - 建立 **真人试听微调轮（`T-AUD-06`）**：基于录屏混音表逐项标定刺耳频段与相对 dB。

### 支柱五：更深游戏性与内容厚度（Gameplay & Content）
- **现状**：已具备投胎、一天五段、主线七章、人生关口、传承（老物件与住户本）、年代大事、家里的东西（`home.ts`）、孩子（`family.ts`）、门路（`circle.ts`）、九样本事（`skill.ts`，PR `#119` 扩增童年四样）、写信（`post.ts`）、爽感飘字（`JUICE.md`）。
- **核心痛点**（来自 `docs/SKILLS.md §八` 与 `docs/JUICE.md §以后`）：
  - 成年期日子过稀（四十五岁前有时只剩 1 个日子），本事往往等到眼前那道关出现才提示，为时已晚。
  - 街景同框缺少轻量的即时社交反馈（只能走过去做同一件事，不能主动招呼/共伞）。
  - `did.j`（TA 后赶上补搭伴）和普通搭伴共用同一方印，情绪峰值被浪费。
  - 新增 3D 化的 7 张图（尤其 `park`/`seaside`/`village`/`newhome`/`hospital`/`away`/`rental`）缺乏足量专属白描事件来撑起探索欲望。
  - `sprint.mjs` / `playthrough.mjs` 同种子运行偶发结果漂移，削弱数值对比可信度。
- **升级目标**（详规见 [`GAMEPLAY_UPGRADE.md`](GAMEPLAY_UPGRADE.md)）：
  - Spec 1：街景双人快捷互动与挥手/呼唤 Ping（零存档变更，含雨天共伞）。
  - Spec 2：阶段「拉钩约定」（可选 `LifeState.promises`，不破坏旧机器人校准，印上长卷）。
  - Spec 3：3D 家居记忆/本事/老物件陈列（零服务端改动）。
  - Spec 4：四季 3D 街景奇观（客户端季节驱动）。
  - Spec 5：成年期节奏优化、关口纸带本事提前预告、`did.j`「TA 来了」独立爽感印章，以及 7 张新 3D 地图配套剧情事件。

---

## 2. 分波次推进表与里程碑闸门

| 波次 | 重点目标 | 关键交付 | 退出闸门（Exit Gate） |
| --- | --- | --- | --- |
| **Wave 1**（当前） | 搭治理底座 + 10/14 场景 3D 化 + 日漫美术定调 | `AGENTS.md`/`CLAUDE.md`/`docs/collab/*`；`park`/`seaside`/`village` 3D；合入 `#123 → #121 → #119 → #122 → #124` | 7 份协同文档就绪；新增 3 图无报错且通过 `unit_world3d.gd` + 截图评审；5 个开放 PR 队列清零 |
| **Wave 2**（核心扩建） | 14/14 场景收官 + 5 份玩法/表现 Spec 落地 + 音效扩容 | `newhome`/`hospital`/`away`/`rental` 3D；Spec 1–5 全部实现；`smoothstep` 全面修复；`#122` 显影管线接入 | 14/14 图全 3D；`PROTOCOL_VERSION=10`、`LIFE_VERSION=11` 平滑升级通过 `arch.test.mjs` + `e2e`；新增事件 100% 通过 `npm run lint:text` 与 `variety.mjs` |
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
