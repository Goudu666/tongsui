# Wave 2 可直接实施技术规格书（GAMEPLAY_UPGRADE）

> 本文件面向 **Claude Code**（`claude/*`）与 **Codex**（`codex/*`），以及配合视觉/音频的 **Antigravity**（`ag/*`）。
> 全部 5 份 Spec 均基于当前仓库 `origin/main@14c388b` 实测接口设计，严守「状态在 `LifeState`、goja 不改全局、版本先预约、克制天津文风」四大底线。

---

## Spec 1：街景双人快捷互动与挥手/呼唤 Ping

- **目标通道**：`[CODEX]`（协议/服务端转发/冷却）+ `[AG]`（3D 招手与雨天共伞视觉）+ `[CLAUDE]`（轻量呼唤 UI 入口与提示文案）
- **关联任务**：`T-GP-01`、`T-MOD-02`、`T-MOD-03`、`T-AUD-04`
- **版本影响**：**`PROTOCOL_VERSION`: 10 → 11**（因 `#125` 一二三已占用 `PROTOCOL_VERSION = 10` / `OP.TANDEM = 32`，`OP.EMOTE` 已改预约至 `TASK_BOARD.md §1.2` 的 `11 / 33`），`MIN_CLIENT_PROTOCOL` **维持 6**，`LIFE_VERSION` **不变（仍为 10，零存档结构变更）**。

### 1.1 Wire Protocol 提案
在 `server/src/main.ts`（`OP`、`CLIENT_OPS`、`EMOTE_SINCE_PROTOCOL = 11`）与 `client/scripts/net/protocol.gd`（`EMOTE := 33`、`EMOTE_SINCE := 11`）同步新增：

- **消息号**：`OP.EMOTE = 33`
- **上行 `c→s`**：
  ```json
  { "kind": "wave" | "joy" | "shy" | "five" | "sad" | "beckon" }
  ```
  - `kind` 严格白名单校验（复用现有 `EMOTE_CELL` 集合 `wave`/`joy`/`shy`/`five`/`sad`，外加 `beckon`「来这边」呼唤）。非法值回 `OP.ERROR`，房间不崩。
- **下行 `s→c`**：仅通过 `sendSince(dispatcher, state, 11, OP.EMOTE, ...)` 发给协议 ≥ 11 的在线连接（旧客户端完全无感）：
  ```json
  { "role": "qing" | "mei", "kind": "wave", "map": "street", "x": 1700, "tick": 1245 }
  ```
  - `map` / `x` 由服务器从权威 `state.record.life.world.actors[role]` 读取，**严禁信任客户端传入坐标**。

### 1.2 服务端冷却与零存档原则
- 冷却状态仅影响**当次在线连接体验**，不影响任何人生数值、随机数或结局，因此**不写入 `LifeState`**（保证 `arch.test.mjs` 存档往返校验不受影响）。
- 冷却记录放在 `LifelineMatch` 连接态字段（例如 `lastEmoteTick?: { [R in Role]?: number }`，与现有的 `lastMoveTick` 同级，房间重开自然清零）：
  - 单角色最短间隔：**`20` tick（2.0 秒）**；超出频率直接丢弃（或回轻量提示，不刷屏）。
  - 仅在 `life.phase === "life"` 且两人均在世时生效；单机模式（`solo`）下可由 `pal.ts` 以低概率自然回一个 `wave`（不触发事件、不改数值）。
- 不写 `LifeState`、不改 `WORLD` 增量 diff 字段、不占 `slot` 分钟、不改 `bond`（避免破坏平衡与旧机器人基准）。

### 1.3 客户端表现与「雨天共伞」视觉
- **同图可见**：双方都在当前地图时，`actor.gd` / `figure3d.gd` 直接播放对应 `emote` 动画（`wave`/`joy`/`shy`/`five`/`sad`）+ 轻量头顶纸片气泡 + `T-AUD-04` 轻铃/哨音 SFX；若发送方在画面视野外，沿现有「屏幕边缘指着 TA 的箭头」叠加一次 1.5 秒脉冲圆环。
- **跨图呼唤**：若发 `beckon` 时双方不在同一张图，收信方在屏幕右上「对门的牌」上轻闪 2.5 秒并显示「TA 在<图名>冲你招手」（不弹模态窗、不打断行动）。
- **雨天共伞视觉（纯客户端，零协议依赖）**：
  - 触发条件：`weather == "rain"`、当前场景非室内（`!_in_dry()`）、两位主角处于同一张图且世界 X 轴距离 `abs(x_qing - x_mei) <= 130`（约 1.3 米）、均未睡觉。
  - 视觉表现：`figure3d.gd` 让其中一人（优先手持已有伞或 `qing`/`mei` 固定主次避免抖动）抬臂撑起透明油纸/日漫透明伞并略向另一侧倾斜，两人间距拉近时伞面覆盖双方头顶；不改变任何服务器坐标或移动速率。

### 1.4 验收标准
- `server/test/arch.test.mjs` 通过（`OP` 两端一致、坏 payload 回 `ERROR`、存档往返逐字段一致）。
- 连续 0.5 秒内连发 5 次 `OP.EMOTE`，服务端仅转发 1 次。
- 旧协议（`protocol = 10`）客户端与新协议（`protocol = 11`）客户端同房，旧包不收 `OP.EMOTE`、不报错、不掉线。
- 截图验证：晴天招手气泡、跨屏边缘脉冲、雨天双人靠近共伞特写（1920×1080 & 2400×1080）。

---

## Spec 2：阶段「拉钩约定」（Promises）

- **目标通道**：`[CODEX]`（数据模型、`server/src/promise.ts`、`save.ts` v10→v11）+ `[CLAUDE]`（文案池、选择卡片 UI、长卷印章）+ `[AG]`（拉钩动作与印章音效可选配合）
- **关联任务**：`T-GP-02`、`T-CNT-06`、`T-MOD-02`、`T-AUD-04`
- **版本影响**：**`LIFE_VERSION`: 10 → 11**（已预约于 `TASK_BOARD.md §1.2`），`PROTOCOL_VERSION` 保持兼容（可选字段挂在 `SNAPSHOT`/`LOG` 即可，旧包忽略不崩）。

### 2.1 数据结构（严格挂在 `LifeState` 内）
```ts
// server/src/promise.ts（以同名 interface 合并扩展 LifeState）
interface PromiseEntry {
  id: string;            // 约定模板 id（如 "pr_college_together"）
  stage: Stage;          // 立约阶段（"childhood" | "teen" | "young" | "middle"）
  madeTurn: number;      // 立约回合
  dueAge: number;        // 兑现核验年纪（如 18 / 30 / 45 / 60）
  title: string;         // 简短约题（≤ 8 字，如「一起考去外地」）
  pick: { [R in Role]?: string }; // 双方各自选的约定项 id；一致则达成「拉钩」
  state: "open" | "kept" | "missed" | "skipped";
  keptTurn?: number;
}

interface LifeState {
  promises?: PromiseEntry[]; // 可选字段：旧存档无此键，LIFE_VERSION 11 起补空数组
}
```
- **存档升级（`server/src/save.ts`）**：
  - `LIFE_VERSION = 11`
  - `v === 10` 分支：`if (!Array.isArray(s.promises)) s.promises = []; v = 11; notes.push("v10→v11");`
- **内容修复（`lifeRepair`）**：若某条 `open` 约定的 `id` 不再存在于新内容中，将该条标为 `"skipped"` 并记入日志，严禁抛错。

### 2.2 触发与兑现机制（零破坏旧机器人校准）
- **什么时候立约**：在每个人生阶段交接后的**第一个空闲傍晚**（不与关口日或 `forced` 主线冲突）或由玩家点击阶段小结卡上的「拉个钩」可选按钮弹出轻量双选（童年→少年、少年→青年、青年→中年、中年→老年，一生最多 4 次）。
- **零破坏旧机器人校准的关键规则**：
  1. **非强制不阻断时钟**：默认玩家若跳过（或机器人/`shadow` 未显式传 `PROMISE` / `OPT_IN`），自动记为无新约定，**不吃 `lifeRand(s)` 随机数、不改原有属性/金钱/关口分/寿命**！
  2. **兑现判定纯只读既有状态**：到 `dueAge` 那年收工时核验目标条件（例如「两人都带了 `sk_swim`」「两人都在 `home_own`」「同框次数 ≥ N」「共同拥有某件标记」），**不改关口判定线**。
  3. **奖励纯情感与传承导向**：兑现时发放 `LogEntry`（`kind: "promise"` 或在 `kind: "day"` 上挂可选 `promise` 字段，确保旧包忽略未知字段不崩），赋予象征性心情 `+8` / 亲近 `+2`（仅当真正立约且兑现时生效，旧机器人路径数值 0 变动）。
- **长卷印章**：
  - `life_scroll.gd` 在对应回合节点加盖一枚**两色叠印「钩」字小方章**（叠印深紫 `#4A3546`）；「差一点/没赶上」则印一枚淡灰虚线空心框并附一句克制短注（例：「那年各自忙着搬家，这事就没再提。」）。

### 2.3 文风与模板约束
- `content/promises.yaml`（由 `tools/build-content.mjs` 校验）：每阶段 2–3 条候选约定，标题 ≤ 8 字，正文 ≤ 30 字，遵守 `docs/tianjin_style.md` §1.2（不解释、不用方言梗、聚焦两个人）。

### 2.4 验收标准
- `server/test/arch.test.mjs` 通过：v10 老存档升级到 v11 干净无错；中途任意 tick 存档读档逐字段一致。
- 对比测试：`node tools/sprint.mjs 14 --seed=5`（不启用主动拉钩）与改动前各项中位数 **完全一致（0 漂移）**。
- 新建 `server/test/promise.test.mjs`：覆盖立约、跳过、兑现、未兑现、悬空 id `lifeRepair` 全部路径。

---

## Spec 3：3D 家居记忆 / 本事 / 老物件陈列

- **目标通道**：`[AG]`（`building3d.gd` / `newhome3d.gd` 3D 小物件摆放）+ `[CLAUDE]`（可选 tooltip 名称清单核对）
- **关联任务**：`T-SCN-11`、`T-SCN-15`（前置 `#121` 已合入 `main@3f09066`）
- **版本影响**：**零服务端改动、零协议改动、零存档改动、零内容生成改动**（100% 只读现有客户端持有的 `LifeState` 快照）。

### 3.1 可读数据来源（均已在 `SNAPSHOT.life` 中实测存在）
- **家里的东西（`home.yaml` / `hm_*` 标记，来自 `person.flags`）**：
  - `hm_radio`（收音机）、`hm_tv`（电视）、`hm_fridge`（冰箱）、`hm_books`（一柜子书）、`hm_milk`（奶瓶/订奶箱）、`hm_phone`（座机）、`hm_console`（游戏机）、`hm_tape`（录音机）、`hm_pc`（台式电脑）
- **本事证书与随身痕迹（`skills.yaml` / `sk_*` 标记，来自 `person.flags`）**：
  - `sk_swim`、`sk_taiji`、`sk_cook`、`sk_english`、`sk_computer`、`sk_diploma`、`sk_ledger`、`sk_grade`、`sk_license`
- **传承与老物件（`life.legacy`）**：
  - `legacy.heirlooms`（前世带进来的老物件 id，或当前人身上 `person.heirloomId`）
  - `legacy.traces`（上一世留在河畔里的共同标记，仅展示 1–2 处克制细节）
  - `legacy.remembered`（街坊记住的事）
- **共同与关键标记**：如 `has_kid`（墙上童画/小鞋架）、`saw_sea`（门后贝壳串）、`saw_village`（窗台小葫芦/干玉米）。

### 3.2 陈列槽位映射表（按房间严格分配，防穿模与杂乱）

| 房间/挂点 | 所属场景 | 映射数据 | 3D 陈列物件（用 `set3d.gd` 批次盒子/圆柱构建） |
| --- | --- | --- | --- |
| **客厅矮柜 / 电视角** | `building3d`（青/梅各自家）、`newhome3d` | `hm_radio` / `hm_tv` / `hm_tape` / `hm_console` | 木壳收音机、老式旋钮电视（或换代平板电视）、双卡录音机、灰白手柄机 |
| **墙角 / 厨房边** | `building3d`、`newhome3d` | `hm_fridge` / `sk_cook` / `hm_milk` | 绿色/乳白单门冰箱、墙挂亮面小汤勺架、门外奶箱 |
| **书桌与墙面书架** | `building3d`、`newhome3d` | `hm_books` / `hm_pc` / `sk_english` / `sk_computer` | 码齐的课本与书脊色块、大头 CRT 显示器、磁带与词典 |
| **荣誉墙 / 门后玄关** | `building3d`、`newhome3d` | `sk_diploma` / `sk_ledger` / `sk_grade` / `sk_license` / `sk_swim` | 小镜框证书（红/青细边）、门后车钥匙挂钩、搭在椅背的泳帽/毛巾 |
| **窗台与阳台角落** | `building3d`、`newhome3d` | `saw_sea` / `saw_village` / `sk_taiji` / `person.heirloomId` | 贝壳风铃串、小葫芦摆件、叠放的太极布鞋、**带印老物件专属微光底座** |
| **童年/新家门厅** | `newhome3d`（含 `has_kid`） | `has_kid`、`legacy.traces` | 小码布鞋、歪歪扭扭蜡笔画、墙角一块老厂红砖记号（呼应 `newhome.yaml`） |

### 3.3 实现铁律
- 只读安全：读取 `stage.world` 快照时做 `Dictionary` 空值保护（标题页、离线逛逛、或刚进房尚未收到 `SNAPSHOT` 时默认隐藏陈列，绝不报空引用）。
- 刷新时机：仅在 `build()`、进出房屋换图、以及收到 `SNAPSHOT` / `LOG`（含 `kind: "home"` 或 `kind: "skill"`）时增量切换 `visible`，**严禁每帧重建网格**。
- 材质与光照：全部走 `set3d.gd` 的 `_begin()`/`_commit()` 批次与已有 `MATS`（或场景局部 `extra_mats`），**不额外增加 `OmniLight3D`**，室内同步 `_dry()`。

### 3.4 验收标准
- 空存档/离线逛逛模式：场景正常渲染、无报错、不显示幽灵物品。
- 注入不同时代/本事组合（用 `tools/shots/` 构造 mock snapshot）：能清晰区分清贫初期空桌、小康凑齐家电、殷实/高技能满墙证书与贝壳串的视觉层次。
- Draw call 增幅 ≤ 4 次（合批处理）。

---

## Spec 4：四季 3D 街景奇观

- **目标通道**：`[AG]`（纯客户端 3D 季节道具与动效，零服务端/存档/协议改动）
- **关联任务**：`T-SCN-16`（前置 `#121` 已合入 `main@3f09066`）
- **驱动源**：仅依赖现有 `LifeTime.season_of(turn)`、`stage.season`、`stage.today`（下雪/下雨）、`stage.night`、`stage.turn`。

### 4.1 四季代表奇观与挂点

| 季节 | 奇观物件 | 出现场景 | 视觉与微动态 | 天津分寸与限制 |
| --- | --- | --- | --- | --- |
| **春** | 天上纸风筝（沙燕/长尾） | `street3d`、`river3d`、`park3d` | 高空缓摆、细线连至堤边/空地老人附近 | 克制低饱和宣纸色，不铺满天空；雨天收起 |
| **夏** | 二八大杠**冰棍车**（白漆木箱+棉被盖） | `street3d`、`primary3d`（下午/傍晚） | 停靠早点铺旁树荫下，微冒冷气颗粒 | 不挂现代品牌商标，只留素木牌；仅白天出摊 |
| **夏** | **楼顶西瓜**（竹凉席/搪瓷盆泡瓜） | `roof3d`、`building3d`（楼顶） | 夕阳下深绿瓜皮高光 + 矮马扎 | 呼应「夏天上楼顶」日常，避免浮夸 |
| **秋** | **大白菜板车**（码成小山的白帮绿叶菜） | `street3d`、`market3d`、`building3d` 楼门旁 | 停在楼道口或胡同边，叠加零星黄叶 | 呼应 `docs/tianjin_style.md §1.2`「冬天搬白菜是过日子」 |
| **冬** | **海河冰车**（木板冰排+铁钎剪影） | `river3d`（仅当 `season == "winter"` 且积雪/封冻） | 河面冰层上几架静止或缓滑的小冰车 | 与 `g_snow` 同步显隐，不在无雪暖冬出现 |
| **冬（年关）** | **过年红灯笼**与门框红纸对联 | `street3d`、`building3d`、`across3d` | 门楣挂成对红灯笼（复用 `MATS["lantern"]` 材质），**不新增超过 2 盏 `OmniLight3D`** | 以固定回合节令周期判断（如冬末/年关回合），日常冬日仍保持素净 |

### 4.2 性能与渲染约束
- 四季奇观分别挂在独立的 `Node3D` 组（`_season_props["spring" | "summer" | "autumn" | "winter"]`），在 `set_season()` 中一键开关 `visible`，不反复创建/销毁节点。
- 灯笼发光优先依赖 `extra_glow` / `MATS["lantern"]` 的 `emit` + `post3d.gdshader` 既有灯晕，避免打破单物体 ≤ 8 盏 `OmniLight3D` 上限。
- 全室外奇观正常接受雨雪（不写进 `_dry()`），冬日大白菜若在楼道门檐内可局部覆盖。

### 4.3 验收标准
- 使用 `tools/shots/` 连续导出春/夏/秋/冬（含雨天/雪天/夜幕）4 组对比截图，肉眼清晰分辨季节更替且无穿模、无浮空。
- `unit_world3d.gd` 与 `perf3d.gd` 通过，各季节切换零内存泄漏、零新增 shader global。

---

## Spec 5：成年期节奏优化、本事预告、`did.j` 爽感印章与新 3D 七图配套事件

- **目标通道**：`[CLAUDE]`（叙事、YAML、`juice.gd`、`goal_panel.gd`）+ `[CODEX]`（`sprint.mjs` 复现性、`skill.ts` 预告计算与成年期节奏 A/B 验证）
- **关联任务**：`T-GP-04`、`T-GP-05`、`T-GP-06`、`T-CNT-03`、`T-CNT-04`、`T-ENG-03`

### 5.1 关口纸带「本事提前预告」（解决 `docs/SKILLS.md §八` 痛点）
- **问题**：目前只有眼前那道关出现在纸带上时才提示某样本事能降线，那时离关口往往只剩 2–3 个日子，已来不及上课。
- **方案**：
  - 复用 `server/src/skill.ts` 已有的 `skillUse`（已带缓存，注意维持 goja 不加全局键规则），在 **18 岁起（或 `stage == "young"` 及以后）** 额外返回一个可选轻量提示字段 `WORLD.skills[role].soon?: [skillId, skillName, gateTitle, dropPts, unit]`——仅当满足：
    1. 这样本事当前岁数可学（`skillTeachable`），且尚未拿到手；
    2. 它降线的关口不是眼前正在逼近的这一道，而是**下一道**（尚未过、仍留有 ≥ 3 个空日子）。
  - 客户端 `goal_panel.gd` 在纸带底部细行以极克制的一句话露出一回（例：「以后『挑大梁』认驾照，这阵子能提前去学」），点击可高亮对应入口提示，不弹窗不打断。
  - **兼容**：旧客户端忽略 `soon` 字段，`PROTOCOL_VERSION` 不升。

### 5.2 `did.j`「TA 来了」独立爽感印章（落地 `docs/JUICE.md §以后`）
- **问题**：`server/src/types.ts` 中 `Did.j` 早已存在（不是自己做的，而是对门后来赶上、给你补上的搭伴那一份），但 `juice.gd` 目前和普通搭伴一样盖「搭伴 ×1.6」，情绪亮点未拉开。
- **方案**：
  - 在 `client/scripts/ui/juice.gd` 中区分 `did.get("j", false)`：
    - 印章文案由「搭伴 ×1.6」升级为双色叠印 **「TA 来了 · ×1.6」**（底框使用 `OVERLAP #4A3546` 叠印色，边框留一点轻微错版感，停留时间比普通印章多 `0.35s`）。
    - 若当时正在播 `gain` 五声音阶，末尾多挂一颗清亮的八音盒高音（复用既有 `pass`/`gain` 音效资产，无需新增音频文件）。
  - **零服务端改动、零协议改动**。

### 5.3 成年期节奏优化（前置 `T-ENG-03`）
- **现状痛点**（`docs/SKILLS.md §八`）：四十五岁前有时只剩 1 个空日子，导致成年期主线与学本事严重挤压，全影子下第五、六章硬塞率高达 25% / 61%（`docs/TECH.md`）。
- **步骤**：
  1. 先由 `[CODEX]` 落地 `T-ENG-03`：排查并钉住 `tools/sprint.mjs` 与 `tools/playthrough.mjs` 中的非确定性因素，确保同 `--seed` 连续跑 3 次输出哈希完全一致。
  2. 基于稳定基线，评估两种温和方案（不破坏童年/老年密度与总时长）：
     - 方案 A：在青年/中年（26–44 岁）关键关口之间各微增 1–2 个「常日」（仅影响 `lifeTimeAt` 映射表或章内排期，需同步检查 `life_time.gd` 与 `save.ts` 兼容——若改变回合→年龄公式，须评估老存档影响！）；
     - 方案 B（推荐低风险优先）：不动 `lifeTimeAt`，将部分非强制中年日常事件/本事学习回报略微集中，并允许**休假日夜晚**在 `skill.ts` 内不额外占用主线槽位。
  3. 必须在 PR 中附 `node tools/sprint.mjs 14 --seed=5` 与 `LEARN=1 MENU=1` 前后对比表。

### 5.4 新 3D 化 7 张图配套剧情事件规范（`content/events/places/*.yaml`）

随着 Wave 1（3 图）与 Wave 2（4 图）全部 3D 化，每张图需补齐**可被自然遇见、紧扣地点气质与两人关系**的白描事件，避免「画面很美、走进去没事发生」：

| 地图（波次） | 文件路径 | 建议新增事件量 | 核心地点支点（源自 `content/maps/*.yaml`） | 典型主题与写作约束 |
| --- | --- | :---: | --- | --- |
| `park`（W1） | `content/events/places/park.yaml` | 3–4（含 1–2 mirror） | 环湖路长椅、亭子合唱、水写字空地、风筝老人 | 退休清晨、重走儿时动作、椅背小铜牌；多为中老年（**正文 ≤ 45/30 字**） |
| `seaside`（W1） | `content/events/places/seaside.yaml` | 3–4（含 1–2 mirror） | 海街贝壳摊、沙滩红旗、礁石水洼、栈桥钓鱼、招待所 | `trip: true`，顾及「被对门带着来」的心理差；写海风盐味不点名地名 |
| `village`（W1） | `content/events/places/village.yaml` | 3–4（含 1–2 mirror） | 村口老树、姥姥院土炕、玉米地、河沟、晒场星空 | `trip: true`，城里孩子晒红脸、帮剥玉米、夜里晒场抬头；注意姥姥不混同楼里何家 |
| `newhome`（W2） | `content/events/places/newhome.yaml` | 3–4（含 1–2 mirror） | 新楼客厅、无春联电梯间、小区花园、阳台望对岸 | 住得宽敞却安静了、阳台看旧楼拆改、埋下地面老厂红砖细节 |
| `hospital`（W2） | `content/events/places/hospital.yaml` | 3–4（含 1 mirror） | 挂号长队、走廊开水房白气、病房折叠椅 | 克制写衰老与轮换（「中年坐它的是你，老年坐它的是别人」），禁煽情直白词 |
| `away`（W2） | `content/events/places/away.yaml` | 3–4（含 solo + 书信联动） | 车站、夜灯宿舍、夜市摊、上班格子窗、绿信筒 | 反衬异乡没有暖气和煎饼规矩；可挂钩 `sk_english`/`sk_computer`/`sk_license` 选项 |
| `rental`（W2） | `content/events/places/rental.yaml` | 2–3（以 solo 为主） | 十平小屋、窗外对面楼、四灶眼公用厨房 | 初离家独自做饭（联动 `sk_cook`）、房东与隔壁门牌的微暖 |

**硬性质量校验（每次提交 `content/events/places/*.yaml` 必过）**：
1. 遵守 [`docs/tianjin_style.md`](../tianjin_style.md)：
   - 字数上限：童年 ≤ 60、少年 ≤ 55、青年 ≤ 50、中年 ≤ 45、老年 ≤ 30；标题 ≤ 7、选项 ≤ 15、提示 ≤ 15。
   - 旁白与选项零方言词；街坊对白每事件 ≤ 1 个词表内方言词；禁用煽情直白词（`text-lint.mjs` `TELLING` 列表）。
2. 运行通过：
   ```bash
   npm run content && npm run lint:text
   node tools/check-events.mjs && node tools/check-places.mjs
   node tools/variety.mjs --lives 400
   ```
   确保新事件单世可达率落在合理区间（避免 0% 死事件或 80%+ 复读机），且不误删旧事件 id。
