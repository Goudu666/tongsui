// 全局类型（Nakama JS 运行时不支持 ES Module，所有文件都是全局脚本，最后由 tsc 拼成一个 build/index.js）

type Role = "qing" | "mei";
type Stage = "childhood" | "teen" | "young" | "middle" | "old";
type Season = "spring" | "summer" | "autumn" | "winter";
type StatKey = "body" | "mind" | "charm" | "luck";
type NeedKey = "hunger" | "energy" | "mood" | "clean";
type BondKey = "sync" | "close" | "distance";

type Stats = { [K in StatKey]: number };
type Needs = { [K in NeedKey]: number };
type Bond = { [K in BondKey]: number };
type SelfDelta = Partial<Stats> & Partial<Needs>;
type Choices = { [R in Role]?: string };

// ---------- 内容（由 content/*.yaml 生成） ----------

interface OptionEffects {
  self: SelfDelta;
  other: SelfDelta;
  bond: Partial<Bond>;
  flags: string[];
  /** 摘掉的标记（跳槽、转行：原来那一行的标记和升到的那一级不跟着走）。先摘再打，同一个标记两边都写等于留着 */
  drop?: string[];
  /** 拿到的一笔钱（助学金、家里出的钱，docs/MEANS.md 第八节）。在 cost 之后进积蓄；普通事件检定没成就没有 */
  money?: number;
  /** 看人打的标记（docs/MEANS.md 第八节）：这个人带着 flags、不带 notFlags，才再打上 add。条件都按选之前的标记算。
   *  同一条路，清贫人家没拿助学金的上大学要背助学贷款（loan），别人不用 */
  flagsIf?: { flags?: string[]; notFlags?: string[]; add: string[] }[];
  /** 这件事里上了几回课（本事 id → 回数，skill.ts → skillGive）：算报了名，最多记到差一回。普通事件检定没成就没有 */
  learn?: { [id: string]: number };
  /** 出门（server/src/outside.ts）：结算后这个人被送到这张图上，手上的事撤掉，这一天剩下的日程免了 */
  goto?: string;
  /** 跟着去（mirror 用）：对门选的是这里列的某一项、那一项带 goto，这个人也被送到同一张图 */
  tagAlong?: string[];
}

interface EventOption {
  id: string;
  text: string;
  tags: string[];
  effects: OptionEffects;
  /** 只有关口（milestone）用：得分达到 min 才能选；score 不写就用关口自己的算法；cost 是选了以后花掉的积蓄 */
  min?: number;
  score?: ScoreWeights;
  cost?: number;
  requires?: { flags?: string[]; notFlags?: string[] };
  /** 下文：自己那件事（solo）选了这一项以后发生了什么，一句话（content/after/*.yaml，docs/AFTER.md）。挂了检定的选项读检定的 pass / fail */
  after?: string;
  /** 标记不对的人看到的那句话（「家里拿不出这笔钱」）；不写就是「这条路不是给你留的」 */
  lock?: string;
  /** 和哪条路是同一条（花钱进的重点和考进去的同校）：两个人一个走这条、一个走那条，也算同路 */
  joins?: string;
  /** 只有关口用：标记不对的人看不见这一项（升迁关上别的行当的路，docs/CAREER.md）。旧安装包照旧灰着显示 lock */
  hide?: boolean;
  /** 只有关口用：标记不对时，带着这里某个标记的人看到的是这一句，不是 lock（殷实人家断了供的：「家里已经不管你了」）。
   *  和 hide 一起用：理由不是 lock 那句的人照旧灰着看得见 */
  lockBy?: { [flag: string]: string };
  /** 只有关口用：带着这里某个标记的人走这条路，cost 家里出（不从自己的积蓄扣）。走到了 fam_cut 的不算（docs/MEANS.md 第八节） */
  homePays?: string[];
  /** build-content 按 rules.yaml 的 locks 挂的：notFlags 拦住的是这个人身上的 flag，锁上写 text（家里断了的人，docs/MEANS.md 第九节） */
  flagLocks?: { flag: string; text: string }[];
}

/** 关口怎么算分：各项属性乘权重相加；money 表示积蓄 */
type ScoreWeights = Partial<Stats> & { money?: number; close?: number; kid_mind?: number; kid_body?: number; kid_charm?: number };

/** 孩子（docs/FAMILY.md）：拿到 has_kid 那一刻生的。of 是爹妈（两口子两个人都在里头），bornAge 是生的时候爹妈的岁数 */
interface Kid {
  id: string;
  name: string;
  of: Role[];
  bornAge: number;
  stats: Stats;
}

/** 关口的成绩档：从高到低，取第一个够得着的。和「选了哪条路」分开记：成绩是事实，路是选择 */
interface Grade {
  min: number;
  label: string;
  flags: string[];
}

interface LifeEvent {
  id: string;
  /** mirror 默契事件 / solo 各自的事 / milestone 人生关口（到了年纪的那天早上一定发生，选项按属性上锁） */
  kind: "mirror" | "solo" | "milestone";
  stage: Stage;
  seasons: Season[];
  weight: number;
  /** 触发地点（zone id）。mirror 需要两人同时在；solo 没有 where 时早上醒来触发 */
  where: string | null;
  when: [number, number] | null;
  hint: string | null;
  requires: EventRequires;
  title: string;
  text: string;
  options: EventOption[];
  /** flags：共同标记（p_ 开头），共鸣/错位时两个人都会得到 */
  resonance: { [optionId: string]: { text: string; memory?: string; bond: Partial<Bond>; flags: string[] } } | null;
  dissonance: { text: string; bond: Partial<Bond>; flags: string[] } | null;
  /** 一辈子的线上的哪一步（arc.ts）：不进随机池，够条件的那天傍晚一定来；同名的只碰上一件 */
  arc?: string;
  // ---- 以下只有 milestone 有 ----
  /** 到这个年纪的第一天发生 */
  age?: number;
  score?: ScoreWeights;
  /** 考试有发挥：得分会随手气和运气上下浮动一点 */
  swing?: boolean;
  grades?: Grade[];
  /** 孩子的关口：孩子到了这个岁数之后，爹妈第一个没有自己关口的日子早上发生（没有 age） */
  kidAge?: number;
  /** 关口那天主线照排（docs/CAREER.md：36 岁挑大梁占着第五章的一个空日子，不让的话第五章天天强制） */
  withStory?: boolean;
  /** 爸妈心里那条线（殷实人家的 exp_*，docs/MEANS.md 第八节）：带着这个标记、走的路（按 joins 算）不在单子上，记一回脸色
   *  （没有 strain1 的打 strain1，有了的打 fam_cut）。已经 fam_cut 的不再记 */
  expect?: { [flag: string]: string[] };
}

interface EventRequires {
  minAge?: number;
  maxAge?: number;
  flags?: string[];
  notFlags?: string[];
  minClose?: number;
  maxClose?: number;
  minSync?: number;
  maxSync?: number;
  minDistance?: number;
  maxDistance?: number;
  /** true：只在对方已经离开以后；false：只在两人都在世时 */
  alone?: boolean;
  /** 孩子在这个岁数段才发生（没孩子不发生） */
  kidAge?: [number, number];
  /** 两个人里至少有一个人自己满足（不是两人合起来的标记；mirror 靠它按家境分开，server/src/outside.ts） */
  either?: { flags?: string[]; notFlags?: string[] };
  /** true：这个人这会儿住在河畔里才发生（早上在楼里、新家醒来）；在外地念书、上班、当兵的碰不上楼道里的事。
   *  false：住在外地才发生。只管各自的事（solo），两个人的事不看（server/src/outside.ts → outsideLocal） */
  local?: boolean;
  /** true：两个人这会儿都住在河畔里，抬脚就碰得上（谁在外地念书、当兵、上班就不来） */
  near?: boolean;
  /** 对方身上有没有这些标记（只给各自的事用：TA 替你交了钱、TA 接过那个电话）。对方走了也照看 TA 生前的 */
  ta?: { flags?: string[]; notFlags?: string[] };
}

/** 抽事件时除了年龄和标记以外还要看的东西 */
interface EligibleCtx {
  bond: Bond;
  alone: boolean;
  /** 这个人的孩子几岁（没有孩子不写；mirror 抽事件时是两家里任一个孩子在段里就行，见 world.ts） */
  kidAge?: number;
  kidAges?: number[];
  /** 对方的标记（requires.ta 看它）。不给的，写了 ta 的事一律不来 */
  ta?: string[];
}

// ---------- 结局（content/endings.yaml） ----------

/** 两个人一起走到的结局：按顺序取第一个满足条件的 */
interface PairEnding {
  id: string;
  title: string;
  text: string;
  /** 两个人不住一处时整段换成这一份（结局那段字在 sim.ts，图鉴和一生小结在客户端 ui/near.gd） */
  apart?: { title?: string; text: string };
  requires: {
    flags?: string[];
    notFlags?: string[];
    minClose?: number;
    maxClose?: number;
    minSync?: number;
    maxSync?: number;
    minDistance?: number;
    maxDistance?: number;
    minMemories?: number;
    maxMemories?: number;
    /** 默契率（共鸣次数 / 默契事件次数，0~100） */
    minRate?: number;
    maxRate?: number;
    minTogether?: number;
  };
}

/** 每个人自己的一生小结：按顺序取第一个满足条件的。text 里的 {name} 换成名字 */
interface LifeEnding {
  id: string;
  title: string;
  text: string;
  requires: {
    flags?: string[];
    notFlags?: string[];
    /** 属性下限，如 { mind: 8 } */
    stats?: Partial<Stats>;
    minDiedAge?: number;
    maxDiedAge?: number;
  };
}

interface Endings {
  pair: PairEnding[];
  lives: LifeEnding[];
}

interface EndingResult {
  pair: string;
  lives: { [R in Role]: string };
}

interface Family {
  id: string;
  name: string;
  wealth: 0 | 1 | 2;
  weight: number;
  money: number;
  desc: string;
  bonus: Partial<Stats>;
  traits: string[];
}

interface Talent {
  id: string;
  name: string;
  weight: number;
  desc: string;
  bonus: Partial<Stats>;
  flags: string[];
}

// ---------- 数值规则（content/rules.yaml，说明见 docs/GROWTH.md） ----------

/** 成家和下一代的数（rules.yaml → family，docs/FAMILY.md） */
interface FamilyRules {
  /** 孩子的名字（小名），生的时候按种子挑一个 */
  names: string[];
  /** 出生的底：每项 = start + 爹妈这项的平均 × inherit + (随机 − 0.5) × noise */
  start: { body: number; mind: number; charm: number };
  inherit: number;
  noise: number;
  /** 孩子的空间：比 start 高出 room 以后长得越来越慢（软上限） */
  room: number;
  /** 不押也自己长：每过一年长这么多 */
  selfGrow: { body: number; mind: number; charm: number };
  /** 两家孩子差不到几岁算同岁（kids_same_age） */
  sameAge: number;
}

interface Rules {
  family?: FamilyRules;
  roll: { budget: number; wealthAdjust: number[]; statMin: number; statMax: number; rerolls: number };
  growth: {
    eventScale: number;
    actionScale: number;
    /** 一个数，或者按阶段写 */
    room: number | { [S in Stage]: number };
    floor: number;
    /** 上课学一样本事（带 learns 的行动）时，底子那一项最少按这个数算（skill.ts）。不写就和别的事一样按 floor */
    learnFloor?: number;
    /**
     * 越到顶越难长：属性过了 from 以后，长的再乘一个从 1 往 floor 走的数，到 10 正好是 floor（pow 是弯的程度，不写是直线）。
     * 少年以后 room 放宽、日常按阶段加重（turnWeight），没有这一条的话认真的人二十几岁就顶到 100，往后几十年「+心智」全是空的。
     * 老内容没写就不乘
     */
    top?: { from: number; floor: number; pow?: number };
    /** 底子里出身占多少：1 = 完全看出生时的属性，0 = 人人一样 */
    bornWeight: number;
    plasticity: { [S in Stage]: Stats };
    plainBonus: number;
    /** 日常行动的成长按阶段再乘这个数：一个日子代表的时间越长算得越重。老内容没写按 1 */
    turnWeight?: { [S in Stage]: number };
    /** 自己挑的事（不是日程、不是事件）在 from~to 岁再乘 x。老内容没写按 1 */
    chosenWeight?: { from: number; to: number; x: number }[];
    /**
     * 逃学：ages 岁里（带着 notFlags 的不算），不是歇着的日子、该上学的那几段去做了别的，那几段长的乘 x；
     * 一整天没去报到的，收工时心情再掉 mood（班主任找上门来，写在收工那一页上）。老内容没写不管
     */
    truant?: { ages: [number, number]; x: number; mood: number; notFlags?: string[] };
  };
  /** [从几岁起, 每年掉多少] */
  aging: { body: number[][]; mind: number[][]; activeFactor: number };
  daily: { bodyEnergy: number; charmTogether: number; luckFate: number; slotUse: number; needsUse?: number; wageFlags?: { [flag: string]: number }; wageFlagsFrom?: number; flagDuty?: { [flag: string]: FlagDuty };
    /** 早睡缓得过来：from 岁起，累狠了（精力不到 15）但在 before 这个钟点以前就睡下的，第二天精力是 energy，不是 65（sim.ts → lifeEndDay） */
    earlyBed?: { from: number; before: number; energy: number } };
  check: { base: number; perPoint: number; luck: number; min: number; max: number; help: number };
  lifespan: {
    base: number; spread: number; body: number;
    moodMid: number; moodStep: number; moodMin: number; moodMax: number;
    bondClose: number; bond: number; widowClose: number; widow: number;
    min: number; max: number;
    /** 关口上走的路折成的寿数：带着这个标记的人多（或少）活几年 */
    flags?: { [flag: string]: number };
  };
  /** 锁上那句按标记换（build-content 编进关口选项的 flagLocks，引擎不直接读） */
  locks?: { [flag: string]: string };
  bond: {
    closeSoft: number; closeFloor: number; closeScale: number; syncSoft: number; syncFloor: number; syncSteady: number; syncSteadyFrom?: number; syncSteadyFull?: number; slotTogether?: number; closeWeight?: { [S in Stage]: number };
    drift: { [S in Stage]: number }; driftDistance: number; driftFloor: number;
    /** 关口上拉一把、重逢（server/src/pull.ts）。老内容没写就不拉 */
    pullFrom?: number; pullFull?: number; pullMoney?: number; pullMoneyClose?: number; reunion?: Partial<Bond>;
    /** 塞钱的上限按塞的那个人的家境：[清贫, 小康, 殷实]。不写都按 pullMoney */
    pullMoneyBy?: number[];
  };
}

/** 检定：挂在某个事件的某个选项上的一次「成不成」（content/checks.yaml） */
interface Check {
  event: string;
  option: string;
  stat: StatKey;
  dc: number;
  pass: string;
  /** self / flags 为 null 时沿用选项原来的（self 会去掉长属性的部分） */
  fail: { text: string; self: SelfDelta | null; flags: string[] | null };
}

/** 一次检定的结果，写进日志给客户端显示 */
interface CheckResult {
  stat: StatKey;
  ok: boolean;
  /** 搭把手：两个人一起办成的 */
  help: boolean;
  text: string;
}

/** 一张图（content/maps/<id>.yaml）：横着的一条剖面 / 街景。在世界坐标里占 y ∈ [top, top + stride) 这一条 */
interface Scene {
  id: string;
  name: string;
  index: number;
  top: number;
  width: number;
  /** 每层地面的世界 y（从上往下）。人只在地面上左右走，换层走出口 */
  floors: number[];
  /** 什么人能去：年纪、标记（和行动的 requires 一个意思）；any 里满足一条就行 */
  unlock: (SceneUnlock & { any?: SceneUnlock[] }) | null;
  /** 外地：另一个人在别的图上，互相看不见 */
  far: boolean;
  /** 出门才到得了的图（海边、乡下）：没有出口进来，只有事件的 goto 送得来（server/src/outside.ts） */
  trip?: boolean;
  /** 租来的住处（小院）：住在里头的人和 TA 的对门进得来（world.ts → worldLodged） */
  lodge?: boolean;
  /** 自己开的店：开着店的人和 TA 进得来（world.ts → worldSceneLock） */
  trade?: boolean;
  /** 来过这张图的人打上这个标记（一生小结、结局读） */
  seen?: string;
}

/**
 * 带着某个标记的人，日程跟着变（rules.yaml → daily.flagDuty，server/src/outside.ts）：
 * 上学的日子拖到 until（只往后拖），label 换掉；歇着的日子换成 rest（盖过 restDuty）。maxAge 以后不再管
 */
interface FlagDuty {
  minAge?: number;
  maxAge?: number;
  until?: number;
  label?: string;
  rest?: Duty;
}

interface SceneUnlock { minAge?: number; maxAge?: number; flags?: string[]; notFlags?: string[] }

/** 出口：门、楼梯、街口。走到跟前点一下就到 to 那张图的 arrive（不花时间） */
interface Exit {
  id: string;
  scene: string;
  at: [number, number];
  to: string;
  arrive: [number, number];
  label: string;
  /** 路上花掉的分钟（过桥坐车 60、去外地 240），从这一段里扣；0 = 走过去，不花时间 */
  ride: number;
}

interface Zone {
  id: string;
  name: string;
  scene: string;
  floor: number;
  span: [number, number];
  /** 世界坐标里的框（由 span 和那一层地面算出来），判定「人在不在这儿」用 */
  rect: [number, number, number, number];
  owner?: Role;
}

interface Spot {
  id: string;
  zone: string;
  scene: string;
  at: [number, number];
  /** 这个地方能做的事。同一个物件不同年纪做不同的事：取第一个年龄合适的 */
  actions: string[];
  /** = actions[0]，给只认一个行动的旧代码用 */
  action: string;
}

interface Action {
  id: string;
  label: string;
  minutes: number;
  /** 顺手的事：当场做完，不占这一段（吃饭、洗澡、买早点、敲门） */
  quick: boolean;
  sleep: boolean;
  /** 日程：上学、上班。做多久、涨什么、挣多少由这个人走的路（Track.duty）决定 */
  duty: boolean;
  requires: { minAge?: number; maxAge?: number; owner?: boolean; hours?: [number, number]; flags?: string[]; notFlags?: string[]; kidAge?: [number, number]; home?: string[] };
  needs: Partial<Needs>;
  stats: Partial<Stats>;
  /** 带孩子：长的是孩子不是自己（docs/FAMILY.md）。只有 body / mind / charm */
  kid?: Partial<Stats>;
  money: number;
  /** more：往后几回说的句子（content/together.yaml），from / to 是岁数 */
  together: { needs: Partial<Needs>; bond: Partial<Bond>; text: string; more?: { text: string; from?: number; to?: number }[] } | null;
  /** 带上对门：标记够的人正在做，对门走过去也能跟着做，两份钱都由带的人出（means.ts） */
  bring: boolean;
  /** 只在菜单上点到才做（ACT 带 action，协议 8）。不带 action 的永远轮不到它 */
  menu: boolean;
  /** 人际圈子（circle.ts）：做够 times 回认下门路 flag（tie_*）。只有 menu 的事有 */
  tie?: { flag: string; times: number };
}

interface GameMap {
  scenes: Scene[];
  exits: Exit[];
  /** 每张图在世界坐标里占多高 */
  stride: number;
  size: [number, number];
  spawn: { [R in Role]: [number, number] };
  zones: Zone[];
  spots: Spot[];
  actions: Action[];
}

/** 每天被占掉的那一块时间 */
interface Duty {
  label: string;
  spot: string;
  /** 几点到几点之间到 */
  arrive: [number, number];
  /** 几点结束 */
  until: number;
  needs: Partial<Needs>;
  stats: Partial<Stats>;
  money: number;
}

/**
 * 人生路线：这个人现在在过哪一种日子。不存进存档，每次按年龄和标记从上往下取第一条符合的，
 * 所以关口和事件只管打标记（考上了、辍学了、去外地了），日程自己会跟着变。
 */
interface Track {
  id: string;
  label: string;
  requires: { minAge?: number; maxAge?: number; flags?: string[]; notFlags?: string[] };
  /** 同一所学校、同一个行当里的不同位置（学习委员和体育委员还是同班）：group 一样就算同路，日程照样搭伴 */
  group: string | null;
  duty: Duty | null;
  /** 歇着的日子（不上学不上班）也有的那一段：清贫人家的孩子歇着的日子帮家里看一上午摊（docs/MEANS.md 第八节）。不写就是整天都是自己的 */
  restDuty?: Duty | null;
}

/** 上班日的一种过法（content/shifts.yaml，shift.ts） */
interface ShiftRule {
  /** 工钱、长进乘多少；half 不写，按钟头折 */
  wage?: number;
  stats?: number;
  needs: Partial<Needs>;
  /** 攒够 after 回打的标记 */
  flag: string;
  after: number;
}

interface ShiftRules {
  ages: [number, number];
  until: number;
  push: ShiftRule;
  half: ShiftRule;
  jobs: { [group: string]: { push: string; half: string } };
}

interface Content {
  /** 内容指纹（tools/build-content.mjs 算的）。客户端拿它判断要不要从服务器下载新内容 */
  version: string;
  events: LifeEvent[];
  families: Family[];
  talents: Talent[];
  map: GameMap;
  tracks: Track[];
  /** 上班日自己拿主意（shift.ts）。可选：老内容没有，那就天天照常 */
  shifts?: ShiftRules;
  endings: Endings;
  rules: Rules;
  checks: Check[];
}

// ---------- 存档 ----------

/** 开局抽卡 */
interface Roll {
  familyId: string;
  talentId: string;
  stats: Stats;
  rerollsLeft: number;
  confirmed: boolean;
}

interface Person {
  name: string;
  alive: boolean;
  lifespan: number;
  diedAtAge: number | null;
  familyId: string;
  talentId: string;
  stats: Stats;
  /** 出生时的属性：成长的「底子」 */
  born: Stats;
  needs: Needs;
  money: number;
  /** 一辈子的心气：每个日子结束时的心情累加，用来算寿命 */
  moodSum: number;
  moodDays: number;
  /** 今天动没动过 / 用没用过脑子（岁数大了以后掉得慢一点） */
  active: { body: boolean; mind: boolean };
  flags: string[];
  /** 性格标签计数，用来训练「影子」 */
  tags: { [tag: string]: number };
  /** 今天早上的属性，用来算一天的小结 */
  dayStart?: Stats;
  /** 今天早上兜里多少钱：收工那一页拿它算「这一年攒下多少」（sim.ts → lifeEndDay）。老存档没有，那一天就不提钱 */
  dayMoney?: number;
  /** 多干一阵、少干半天各有几回（shift.ts）。可选：没选过的、旧存档没有 */
  shifts?: { push: number; half: number };
  /** 一辈子最高到过的属性（每天收工时更新；老存档没有，结局页就从日志里每天的 gains 加回去） */
  peak?: Stats;
}

interface Memory {
  title: string;
  eventId: string;
  turn: number;
  age: number;
  vivid: number;
}

/** 河畔里的一个人 */
interface Actor {
  x: number;
  y: number;
  /** 正在做的行动 id；null = 空闲可走动 */
  action: string | null;
  spot: string | null;
  /** 行动结束的游戏分钟 */
  until: number | null;
  asleep: boolean;
  /** 这个行动是影子替他开始的（本人回来时可以收回） */
  shadow?: boolean;
  /** 开始时的状态效率（饿、困、心情差时成长打折） */
  eff?: number;
  /** 这次是和 TA 搭伴做的 */
  together?: boolean;
  /** 从第几段开始做的（日程会一直占到下班） */
  from?: number;
  /** 睡下的时候这个人自己的钟（分钟，worldClock）。收工时拿它看是不是早睡（rules.yaml → daily.earlyBed）；旧存档没有，当晚睡 */
  bed?: number;
  /** 这一段里这件事做了几遍：一段的分钟 × slotUse ÷ 行动的分钟。成长、需求、工钱都乘它 */
  scale?: number;
  /** 这件事是对门带着做的（means.ts）：钱记在带的人头上 */
  guest?: boolean;
  /** 这一段（rideSlot）在路上花掉的分钟：过桥、坐车（worldExit）。这一段再做事，只剩下扣掉以后的那些 */
  ride?: number;
  rideSlot?: number;
  /** 这一段（spentSlot）里一件一件做掉的分钟（worldActOnce，当场结算的那种）。这个人自己的钟 = 段头 + ride + spent */
  spent?: number;
  spentSlot?: number;
  /** 「做到点」那种整段的事从这个人自己钟上的哪一分钟开始（之前做掉的、路上的不算在里头） */
  start?: number;
  /** 整段的事被对门一件一件地陪了多少分钟（只有一边是整段的搭伴）：结算时搭伴倍率按这一份给 */
  tgMin?: number;
  /** 整段的事这一段付了多少进门的钱（改主意退这么多） */
  fee?: number;
  /** 刚做完的那一件（客户端看 n 变了，飘结果）。不进长卷 */
  did?: Did;
}

/** 当场结算的一件事 */
interface Did {
  /** 递增序号 */
  n: number;
  /** 行动 id 和名字 */
  a: string;
  l: string;
  /** 这个人自己钟上的从几点到几点（一天里的第几分钟） */
  f: number;
  t: number;
  /** 属性实际涨了多少（成长规则折算后的） */
  s: Partial<Stats>;
  /** 需求变了多少（含这段时间自己掉的） */
  nd: Partial<Needs>;
  /** 钱 */
  m: number;
  /** 搭伴了；b 是这回的倍率（含「带」） */
  tg: boolean;
  b?: number;
  /** 不是自己做的，是对门后来赶上，给你补上的搭伴那一份 */
  j?: boolean;
  /** 只做了一部分（这一段剩的时间不够一整回） */
  part?: number;
  /** 带孩子：孩子长了多少 */
  k?: Partial<Stats>;
}

/** 这一段里一件一件做掉的事（认搭伴用：同一个点、同一件事、两个人各自钟上的时间对得上一半以上） */
interface Run {
  a: string;
  sp: string;
  f: number;
  t: number;
  /** 成长规则折算前的涨幅（状态、天赋已经乘了，搭伴没乘），后到的对门给这个人补搭伴时按它算 */
  raw: SelfDelta;
  tg: boolean;
  /** 带孩子：孩子那份折算前的涨幅（同 raw） */
  kr?: Partial<Stats>;
}

interface PendingEvent {
  eventId: string;
  kind: "mirror" | "solo" | "milestone";
  roles: Role[];
  choices: Choices;
  shadow: Role[];
  /** 关口：每个人这次的发挥（加在得分上） */
  swing?: { [R in Role]?: number };
  /** 关口：默契替这个人托住的分（已经算在 swing 里了，单拿出来是给他看的） */
  steady?: { [R in Role]?: number };
  /** 章末躲不过的主线是硬塞的：有人被叫醒、撤下手上的事、或者被挪过去（world.ts 的 worldStoryForce）。人本来就在那儿就没有 */
  forced?: boolean;
}

interface WorldState {
  /** 当天的游戏分钟，390 = 06:30。定这一段的时候停在这一段的开头，过的时候一路走到结尾 */
  minute: number;
  /** 现在是第几段（world.ts 的 SLOTS：早上 / 上午 / 下午 / 傍晚 / 晚上） */
  slot: number;
  /** 这一段按了「歇着」的人（做事的、睡了的不用按，见 worldReady） */
  ready: { [R in Role]?: boolean };
  /** 两个人都定了，这一段正在过 */
  playing: boolean;
  /** 一个人定了、另一个人还没定，已经等了几秒（到 SLOT_PATIENCE 影子替他定） */
  wait: number;
  /** 这一段做过的顺手的事（"qing:eat"），同一件一段只做一回 */
  quick: string[];
  /** 这一段一件一件做掉的事（worldActOnce）。旧存档没有 */
  runs?: { [R in Role]?: Run[] };
  /** 这一段付过进门钱的（"qing:listen"）：同一件事这一段再来不再付 */
  paid?: string[];
  /** 今天早上每个人下一道关各条线上的分（一天收工时比一比挪了多少）。旧存档没有 */
  goal0?: { [R in Role]?: { id: string; have: { [line: string]: number }; need?: { [line: string]: number } } };
  /** 今天的时间花在了哪（一天收工的小结卡画成一条）。旧存档没有 */
  segs?: { [R in Role]?: DaySeg[] };
  /** 今天歇着：不上学也不上班 */
  rest: boolean;
  /** 只给这一个人放的一天（回来了、主线落在上班的钟点上）。可选：旧存档没有 */
  off?: { [R in Role]?: boolean };
  /** 今天事件的 goto 把这个人送到了哪张图（server/src/outside.ts）：这张图今天对他开着。可选：旧存档没有，新的一天清掉 */
  trip?: { [R in Role]?: string };
  /** 家里安排的那件事把这个人接到了哪张远的图上（treat.ts）：下一段车送回自己的床边。可选：没有的、旧存档没有 */
  ferry?: { [R in Role]?: string };
  /** 有人从另一片回来一趟（主线在这边）：这一天挡不住亲近淡下去（growth.ts）。可选：旧存档没有 */
  back?: boolean;
  /** 今天这个班怎么上（shift.ts）：多干一阵 / 干到中午。照常的没有。可选：旧存档没有，新的一天清掉 */
  shift?: { [R in Role]?: "push" | "half" };
  /** 今天的日程去过了没有 */
  dutyDone: { [R in Role]?: boolean };
  actors: { [R in Role]: Actor | null };
  event: PendingEvent | null;
  /** 今天命运准备好的事件：要走到对的地方才会发生 */
  fate: {
    mirror: string | null; qing: string | null; mei: string | null; milestone?: string | null;
    /** 今天的主线事件（mirror / qing / mei 里是主线的那几件）到了章末还没碰上：一早就发生，不等人走过去（server/src/story.ts） */
    force?: string[];
    /** 今天轮到谁走一辈子的线上的哪一步（arc.ts），是在上面那几件以外多出来的。可选：没有轮到的、旧存档没有 */
    arc?: { [R in Role]?: string };
    /** 头等人家今天给两个人备下的那一件（treat.ts），也是多出来的。可选：没有的、旧存档没有 */
    treat?: string;
    /** 今天多出来的那一件：一人半句、猜拳定（talk.ts）。可选：没有的、旧存档没有 */
    side?: string;
  };
  /** 已经触发过的 fate */
  done: string[];
  /** 今天有没有同框或共鸣过：没有的话，一天结束时亲近会淡一点 */
  warm: boolean;
}

/** 一件事选完，身上变了多少。三项属性按百分制带一位小数（和成长账一个口径），饱、精、心和钱、亲近、默契是原数 */
interface EventGot { body?: number; mind?: number; charm?: number; luck?: number; hunger?: number; energy?: number; mood?: number; money?: number; close?: number; sync?: number }

interface LogEntry {
  turn: number;
  age: number;
  label: string;
  kind: "mirror" | "solo" | "milestone" | "together" | "day" | "death" | "end" | "era" | "home" | "skill" | "puppet" | "wish" | "promise" | "habit" | "sealed" | "focus" | "hush" | "knock" | "nature" | "back" | "nick" | "pursuit";
  minute: number | null;
  events: { [R in Role]: string | null };
  choices: { [R in Role]: string | null };
  shadow: Role[];
  resonance: boolean | null;
  text: string;
  /** 搭伴（together）：一起做的是哪个行动。旧安装包不认也不碍事 */
  act?: string;
  /** 关口：每个人的得分（属性类按百分制，钱类按块）、成绩和走上的路 */
  results?: { [R in Role]?: {
    score: number; scored?: boolean; unit: string; grade: string | null; option: string; track: string;
    /** 过这道关之前走的路（tracks 的 id）：和 track 一样就是这一关没换路。头一道关没有；旧安装包不认也不碍事 */
    was?: string;
    /** 这一关掏出去的钱（年代挪过、家里替出的已经算掉），和掏完兜里还剩多少。没花钱就没有这两项；旧安装包不认也不碍事 */
    paid?: number;
    left?: number;
    /** 以下几项只给揭晓演出用（client/scripts/ui/reveal.gd），旧安装包不认也不碍事。都按 score 的口径（百分制或原数） */
    /** 走的这条路的线（这条路不看分就没有） */
    line?: number;
    /** 这一场的临场发挥（已经算在 score 里），和默契替他托住的那一截（也算在 luck 里了） */
    luck?: number;
    steady?: number;
    /** 差一点：离哪条没走成的路最近（atlas.ts → atlasMilestoneNear；揭晓卡和结局页读同一个数） */
    near?: MilestoneNear | null;
  } };
  /** 一天的小结：每个人今天涨了多少 */
  gains?: { [R in Role]?: Partial<Stats> };
  /** 这件事里做过的检定 */
  checks?: { [R in Role]?: CheckResult };
  /** 不住一处的两个人在这件事上头一回认识（birth.ts）。旧安装包不认也不碍事 */
  meet?: boolean;
  /** 讣告（death）：走的是谁。旧安装包不认也不碍事，它拿名字对 */
  gone?: Role;
  /** 自己那件事（solo）选完以后这个人身上变了什么：结果卡底下那排小签读它（sim.ts → lifeGot）。没变的项不写 */
  got?: { [R in Role]?: EventGot };
  /** 一天的小结：这一天收工时走在哪条路上（tracks 的 id），和上回记下的（关口的 results.track 或前面哪天的 track）不一样才有 */
  track?: { [R in Role]?: string };
  /** 一天的小结：每个人朝下一道关挪了多少（world.ts 的 worldDayGoal） */
  goal?: { [R in Role]?: DayGoal };
  /** 这件事里上了几回课（effects.learn，skill.ts → skillGive）：结了这件事的时候告诉人「练字 3/5」。旧安装包不认也不碍事 */
  learn?: { [R in Role]?: LearnNote[] };
  /** 一天的小结：每个人今天兜里净多了（少了）多少，规则里的数，没变的人不写。和 spent 一样只发给客户端，不进长卷 */
  money?: { [R in Role]?: number };
  /** 一天的小结：每个人今天的时间花在了哪（一回一回做的、做到点的、上学上班），只发给客户端，不进长卷 */
  spent?: { [R in Role]?: DaySeg[] };
}

/** 一件事里上的课（effects.learn）：哪样本事、给人看的前半截（「练字」）、现在上到第几回、一共几回 */
interface LearnNote { id: string; l: string; n: number; t: number }

/** 今天的一截时间：从几点到几点做了什么（a 是行动 id，l 是名字），tg 是搭伴 */
interface DaySeg { a: string; l: string; f: number; t: number; tg?: boolean }

/** 一天收工时，下一道关那条正在够的线：今天早上多少分、现在多少分、照今天这样还要几个日子 */
interface DayGoal {
  title: string;
  /** 从明天起还有几个日子（0 = 明天就是那一天） */
  turns: number;
  line: string;
  unit: string;
  have0: number;
  have: number;
  need: number;
  ok: boolean;
  /** 照今天这样还要几个日子能够上（今天没挪、或者已经够上了就没有） */
  pace?: number;
  /** 今天新够上的线 */
  crossed?: string[];
  /** 早上这条线是多少：今天学到手一样本事，线低了才有（skill.ts） */
  need0?: number;
  /** 哪样还没到手的本事挪得动这条线（GoalLine.sk 原样带过来） */
  sk?: SkillHint[];
  /**
   * 照今天这样来不及（pace 比剩下的日子多）时，纸带上近一点、够得着的那条（world.ts → worldDayAlt）：
   * 没够着的线里照今天挪的速度剩下的日子够得上、差得最少的那条；没有就是已经够着的线里最高的那条（守住它）。
   * 客户端（day_card.gd → pace_text）在「这一回多半够不着了」后面指给人看。旧安装包不认也不碍事
   */
  alt?: { line: string; unit: string; have: number; need: number; ok: boolean };
}

interface LifeState {
  /** 存档结构版本，见 save.ts 的 LIFE_VERSION / lifeUpgrade */
  version: number;
  /** 这份存档上次是在哪一版内容下跑的；和当前内容不一样时 lifeRepair 会检查悬空引用 */
  contentVersion?: string;
  seed: number;
  rng: number;
  phase: "roll" | "life" | "ended";
  turn: number;
  rolls: { [R in Role]: Roll };
  persons: { [R in Role]: Person } | null;
  bond: Bond;
  memories: Memory[];
  log: LogEntry[];
  world: WorldState | null;
  /** 人生结束时算出的结局 */
  ending?: EndingResult;
  /** 孩子（docs/FAMILY.md）。LIFE_VERSION 9 起有 */
  kids?: Kid[];
  /** 哪件事几岁那年一起做过（行动 id → 岁数，从小到大）：各处的痕迹照它摆（world.ts 的 worldTrace）。可选：旧存档没有 */
  traces?: { [actId: string]: number[] };
}

interface TimeInfo {
  age: number;
  stage: Stage;
  season: Season | null;
  label: string;
}
