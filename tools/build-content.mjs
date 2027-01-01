#!/usr/bin/env node
// 把 content/ 下的 YAML 编译成：
//   client/data/content.json         客户端读取（画地图、显示文字）
//   server/src/content.generated.ts  服务端结算（Nakama JS 运行时不方便读文件，直接内联）
// 另有 after/*.yaml：自己那件事选了以后的下文，挂到选项的 after 上（docs/AFTER.md）；
// duet.yaml：两个人之间一抛一接的内容（搭上了 / 回话），挂到事件的 catches 和 content.duet 上；
// duo.yaml：双人戏（一辈子各演一回、四只手都得动的几场），折成默契事件或挂到主线上（tools/duo-content.mjs）；
// letters.yaml：分在两张图上的两个人写的信（content.letters，规则在 server/src/post.ts）
// 包含：events/*.yaml 剧情事件、families.yaml 家庭、talents.yaml 天赋、map.yaml 地图与行动、endings.yaml 结局
// 传承（server/src/legacy.ts）：heirlooms.yaml 老物件、remembered.yaml 街坊记住的事、events/legacy.yaml 隔世的事
//   client/data/street.json          街景（street.yaml：街坊、车，随年代更替；只给客户端，不进结算也不进内容版本）
//   client/data/folks.json           横版每张图上的街坊（maps/*.yaml 的 npcs：在哪、哪个年纪在、几段在、搭腔说什么；
//                                    只给客户端，长相和营生动作在 tools/art/folks.py，不进结算也不进内容版本）
//   client/data/kin.json             家里人（爱人、孩子）走近了说的话（kin.yaml），同上只给客户端
// 同时做基础校验，写剧情时出错能第一时间看到。
import { readFileSync, writeFileSync, readdirSync } from "node:fs";
import { createHash } from "node:crypto";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import { parse } from "yaml";
import { readWork } from "./content-work.mjs";
import { buildDuo, inkOf } from "./duo-content.mjs";
import { checkPair } from "./pair-content.mjs";
import { readTown } from "./town-content.mjs";

const root = join(dirname(fileURLToPath(import.meta.url)), "..");
const dir = join(root, "content", "events");

const STAGES = ["childhood", "teen", "young", "middle", "old"];
const SEASONS = ["spring", "summer", "autumn", "winter"];
const KINDS = ["mirror", "solo", "milestone"];
const STAT_KEYS = ["body", "mind", "charm", "luck"];
const NEED_KEYS = ["hunger", "energy", "mood"]; // 清洁 11-11 砍了：内容里再写 clean 就报错
const SELF_KEYS = [...STAT_KEYS, ...NEED_KEYS];
const BOND_KEYS = ["sync", "close", "distance"];
const TAGS = ["gentle", "adventure", "solitude", "responsible", "competitive", "patient"];
// either（门外的世界，server/src/outside.ts）：{ flags?, notFlags? }，两个人里至少一个人自己满足（mirror 靠它按家境分开；solo 就是这个人自己）
// local（server/src/outside.ts → outsideLocal）：true 只给住在河畔里的人，false 只给住在外地的（在外地念书、上班、当兵）
const REQ_KEYS = ["minAge", "maxAge", "flags", "notFlags", "minClose", "maxClose", "minSync", "maxSync", "minDistance", "maxDistance", "alone", "kidAge", "either", "local", "tier", "gap", "near", "ta", "work", "who"];
const PAIR_REQ_KEYS = ["flags", "notFlags", "minClose", "maxClose", "minSync", "maxSync", "minDistance", "maxDistance", "minMemories", "maxMemories", "minRate", "maxRate", "minTogether"];
const LIFE_REQ_KEYS = ["flags", "notFlags", "stats", "minDiedAge", "maxDiedAge"];
// 老物件的条件比一生小结多两样（server/src/legacy.ts → legacyPersonOk）
// carried：带着那一件出生的（老物件会变，见 server/src/atlas.ts）
const HEIRLOOM_REQ_KEYS = [...LIFE_REQ_KEYS, "anyStat", "minMoney", "carried"];
const HEIRLOOM_KEYS = ["id", "name", "desc", "from", "bonus", "money", "close", "flags", "hint"];
// 老物件不占投胎的点数，所以要小（见 content/heirlooms.yaml 文件头）
const HEIRLOOM_MAX_BONUS = 0.5;
// 开局从上一世带来的钱，老物件和家业加起来的上限。买房那条线很陡（十块钱在线附近差十来个点），钱得是这辈子挣的
const LEGACY_MAX_MONEY = 10;
// 传承的规则（server/src/legacy.ts）按名字读的标记：接了家业、找工作那一关走的路。内容里改了名，家业和小传会悄悄失效
const LEGACY_ENGINE_FLAGS = ["took_over", "job_desk", "job_teach", "job_univ", "job_lab", "job_trade", "job_craft", "job_labor", "job_cook", "job_news", "job_art", "job_coach", "job_med", "job_odd"];
// 人生结束时规则算出来的标记（legacyDerive），结局和街坊记住的事可以读；出生时带上的 leg_any / leg_house（legacyBirth）
const LEGACY_DERIVED_FLAGS = ["x_same_year", "x_opposites", "x_many_mirrors", "x_same_trade", "x_plain_life", "x_promises_kept"];
const LEGACY_BIRTH_FLAGS = ["leg_any", "leg_house"];
// 藏着的天赋的效果按这几个标记给（legacy.ts 末尾那几个函数）
const LEGACY_TALENT_FLAGS = ["tal_late", "tal_linked", "tal_oldsoul"];
// 街坊记住的事：十几条，记的是活法。条件里不许出现属性和钱；标题和那一句话都要短
const REMEMBERED_KEYS = ["id", "title", "desc", "who", "requires"];
const REMEMBERED_PAIR_KEYS = [...PAIR_REQ_KEYS, "minHelps"];
const REMEMBERED_PERSON_KEYS = ["flags", "notFlags", "minDiedAge", "maxDiedAge"];
const REMEMBERED_MAX = 19;

// 每一层允许出现的字段。写错字段名（比如 require / option / effect）以前会被悄悄丢掉，
// 事件就变成「没有条件」「没有效果」；现在直接报错。加新字段时先加到这里，再去 types.ts 和 sim.ts 里用它。
const EVENT_KEYS = ["id", "kind", "stage", "where", "when", "hint", "seasons", "weight", "requires", "title", "text", "options", "resonance", "dissonance", "tandem", "fixed", "anyone", "arc", "treat", "text_ta", "talk", "ways", "memory", "wrong", "fist", "folk"];
// 一人半句、猜拳定（server/src/talk.ts，docs/DUET.md 第十节）。「商量着来」不写在事件上，写在 talk.yaml 里按 id 挂
const FIST_KEYS = ["go", "lose", "tie", "memory"];
// 要两个人同时动手的默契事（server/src/tandem.ts，docs/DUET.md 第六节）：不写 options / resonance / dissonance，写 tandem
const TANDEM_KEYS = ["thing", "ends", "call", "self", "together", "again", "apart"];
// 两个人中间那样东西，客户端按它画（client/scripts/duet/tandem_art.gd 和 tandem_stage.gd）。加新的要两边一起加
const TANDEM_THINGS = ["basket", "sheet", "desk", "bike", "box", "pot", "rope", "bucket", "swing", "cart", "banner", "mat", "twist", "car", "tree", "round", "hands"];
// 关口（kind: milestone）多出来的字段，见 content/events/milestones.yaml 文件头
const MILESTONE_KEYS = [...EVENT_KEYS, "age", "score", "swing", "grades", "kidAge", "withStory", "expect"];
const MILESTONE_OPTION_KEYS = ["id", "text", "tags", "effects", "min", "score", "cost", "requires", "lock", "joins", "hide", "lockBy", "homePays"];
const SCORE_KEYS = ["body", "mind", "charm", "luck", "money", "close", "kid_mind", "kid_body", "kid_charm"];
// 孩子（docs/FAMILY.md）：带孩子的行动只长这三项；关口按 kid_* 读孩子的属性
const KID_STAT_KEYS = ["body", "mind", "charm"];
const KID_SCORE_KEYS = ["kid_mind", "kid_body", "kid_charm"];
const GRADE_KEYS = ["min", "label", "flags"];
const TRACK_KEYS = ["id", "label", "requires", "group", "duty", "restDuty"];
const TRACK_REQ_KEYS = ["minAge", "maxAge", "flags", "notFlags"];
const DUTY_KEYS = ["label", "spot", "arrive", "until", "needs", "stats", "money"];
// 普通事件的选项也可以挂门槛（docs/MEANS.md 第三节）：requires 只看选的人自己的标记（家境、走过的路），cost 是花掉的积蓄。
// 标记不对的人看不见这一项；钱不够的看得见、灰着。挂了门槛的事件至少留两个谁都能选的
const OPTION_KEYS = ["id", "text", "tags", "effects", "requires", "cost", "lock"];
// goto / tagAlong（门外的世界，server/src/outside.ts）：goto 是图的 id，结算后把这个人送过去、这一天的日程免了；
// tagAlong 是同一件 mirror 里带 goto 的选项 id，对门选了其中一项，这个人也被送到同一张图。只给普通事件用（关口、主线不出门）
const EFFECT_KEYS = ["self", "other", "bond", "flags", "drop", "money", "flagsIf", "goto", "tagAlong", "learn", "folk"];
/** 事件里上的课（effects.learn）：[哪儿写的, { 本事 id: 回数 }]，本事读完再查（skills.yaml 在后头） */
const learnRefs = [];
const RESONANCE_KEYS = ["text", "memory", "bond", "flags"];
const DISSONANCE_KEYS = ["text", "bond", "flags"];
const FAMILY_KEYS = ["id", "name", "tier", "wealth", "weight", "money", "desc", "bonus", "traits"];
const TALENT_KEYS = ["id", "name", "weight", "desc", "bonus", "flags", "unlock"];
const ENDING_KEYS = ["id", "title", "text", "requires", "apart"];
const MAP_KEYS = ["actions"];
// content/maps/<图>.yaml：一张图一个文件，横着的一条剖面 / 街景，人只左右走
// lodge：租来的住处（小院），住在里头的人和 TA 的对门进得来，没人住的时候别的图上不挂它的牌子（server/src/world.ts → worldLodged）
// trade：自己开的店（ownshop.yaml），开着店的人和 TA 进得来，谁也没开店的时候别的图上不挂它的牌子（worldSceneLock）
// trip：出门才到得了的图（海边、乡下），别的图的出口不许指进来，只有事件的 goto 送得来；seen：来过的人打上的标记（server/src/outside.ts）
const SCENE_KEYS = ["id", "name", "width", "floors", "unlock", "far", "trip", "seen", "home", "lodge", "trade", "areas", "exits", "spots", "npcs", "props", "art"];
const AREA_KEYS = ["id", "name", "span", "floor", "owner"];
const EXIT_KEYS = ["id", "at", "floor", "to", "arrive", "arriveFloor", "label", "ride"];
const SPOT_KEYS = ["id", "area", "at", "action", "actions", "owner"];
const UNLOCK_KEYS = ["minAge", "maxAge", "flags", "notFlags", "any"];
const UNLOCK_ANY_KEYS = ["minAge", "maxAge", "flags", "notFlags"];
// 地图上先挂着、等别的线程加进 map.yaml 的行动（资源差异线程：琴、补课、帮家里、厂里澡堂）。
// 加进来以前从点位上摘掉，不报错；加进来以后从这里删掉
const PENDING_ACTIONS = [];
// 地图和地点支线先读着、等别的线程发的标记：资源差异（fam_factory、uni_abroad、school_paid、job_pull、job_succeed、home_unit）。发标记的合进来以后从这里删掉
const PENDING_FLAGS = [];
// 每张图在世界坐标里占一条：第 i 张图的 y 从 i × SCENE_STRIDE 起。服务器的距离、地点判定都还是二维的，
// 不同的图隔得远，自然够不着。顺序钉死在这张表里（存档里的坐标靠它），新图往后加，不要插队
const SCENE_ORDER = ["building", "street", "river", "primary", "middle", "across", "away", "rental", "newhome", "park", "hospital", "market", "seaside", "village", "yard", "villa", "tongzi", "compound", "fair", "cinema", "funfair", "library", "station", "zoo", "store", "lane", "hotel", "bus", "arcade", "nook", "greatwall", "lantern", "snowtown", "blossom", "campus", "steppe", "lijiang", "dunes", "ownshop", "beacon", "aquarium"];
const SCENE_STRIDE = 2000;
const DAY_FROM = 390, DAY_TO = 1320; // 一天从 06:30 到 22:00（server/src/world.ts 的 DAY_START / DAY_END）
const AREA_HEIGHT = 400; // 地点在世界坐标里的框：地面往上这么高（判定「人在不在这儿」用，美术不看它）
const ACTION_KEYS = ["id", "label", "minutes", "quick", "sleep", "duty", "requires", "needs", "stats", "money", "together", "bring", "menu", "kid", "buys", "tie", "learns", "learnFree", "puppet"];
const ACTION_REQ_KEYS = ["minAge", "maxAge", "owner", "hours", "flags", "notFlags", "kidAge", "home"];
const TOGETHER_KEYS = ["needs", "bond", "text", "more"];
// 规则代码（server/src/sim.ts、world.ts）里按名字写死的行动和标记：影子靠这些行动过日子，天赋效果靠这些标记生效。
// 在内容里改名或删掉它们，规则会悄悄失效，所以在这里钉住。
const ENGINE_ACTIONS = ["puppet_cut", "puppet_voice", "puppet_show", "puppet_return", "puppet_finish", "eat", "eat_out", "sleep", "duty", "wash", "knock", "play_roof", "letter"];
const ENGINE_FLAGS = ["tal_sunny", "tal_memory", "tal_foodie", "tal_owl", "tal_plain"];
// 成家和下一代（server/src/family.ts）：has_kid 一拿到就生孩子（内容里要有事件发它），kids_same_age 由引擎打；
// wed 也是引擎打的：成过家的人（p_married 或 married_other 有一个就算）
const FAMILY_ENGINE_FLAGS = ["has_kid"];
const FAMILY_DERIVED_FLAGS = ["kids_same_age", "wed"];
/** 引擎自己打上的：最后一个傍晚那天夜里敲过三下（server/src/knock.ts 的 KNOCK_LAST_FLAG） */
const KNOCK_DERIVED_FLAGS = ["rx_kn_last"];
// 错过的主线（server/src/story.ts 的 storyMarkMissed）：sm_<章>_<件> 每件一个，错过 4 件 sm_drift、8 件 sm_far
const STORY_MISSED_FLAGS = ["sm_drift", "sm_far"];

const errors = [];
const events = [];
const gotoRefs = []; // [where, 图 id]：事件选项的 goto，地图读完再查
const seen = new Set();
// 标记的来龙去脉：谁打上的、谁要求的。要求了却没人能打上的标记 = 永远触发不了的剧情（多半是拼错了）
const produced = new Set();
const consumed = []; // [where, flag]

function checkKeys(where, obj, allowed) {
  if (obj == null || typeof obj !== "object" || Array.isArray(obj)) return;
  for (const k of Object.keys(obj)) if (!allowed.includes(k)) errors.push(`${where}: 未知字段 "${k}"（可用：${allowed.join(", ")}）`);
}

const whoNeeds = []; // [在哪儿写的, requires.who]：体育读完了再查有没有这个对手
const workNeeds = []; // [在哪儿写的, requires.work]：爱好读完了再查有没有这种作品
function checkRequires(where, rq, allowed) {
  if (rq == null) return;
  if (typeof rq !== "object" || Array.isArray(rq)) return errors.push(`${where}: requires 应为对象`);
  for (const [k, v] of Object.entries(rq)) {
    if (!allowed.includes(k)) errors.push(`${where}: requires 未知条件 "${k}"（可用：${allowed.join(", ")}）`);
    else if (k === "flags" || k === "notFlags") {
      if (!Array.isArray(v)) errors.push(`${where}.requires.${k}: 必须是列表`);
      else if (k === "flags") for (const f of v) consumed.push([where, f]);
    } else if (k === "alone") {
      if (typeof v !== "boolean") errors.push(`${where}.requires.alone: 必须是 true / false`);
    } else if (k === "near") {
      if (v !== true) errors.push(`${where}.requires.near: 只能写 true`);
    } else if (k === "local") {
      if (typeof v !== "boolean") errors.push(`${where}.requires.local: 必须是 true / false`);
    } else if (k === "kidAge") {
      if (!(Array.isArray(v) && v.length === 2 && v.every((x) => Number.isInteger(x) && x >= 0 && x <= 40) && v[0] <= v[1])) errors.push(`${where}.requires.kidAge: 应为 [从几岁, 到几岁]，0~40 的整数，起不大于止`);
    } else if (k === "tier" || k === "gap") {
      // 几等人家、两个人差几等（server/src/birth.ts）
      if (!(Array.isArray(v) && v.length === 2 && v.every((x) => Number.isInteger(x) && x >= 0 && x <= 4) && v[0] <= v[1])) errors.push(`${where}.requires.${k}: 应为 [最小, 最大]，0~4 的整数，起不大于止`);
    } else if (k === "ta") {
      // 对方身上的标记（各自的事才写）：{ flags?, notFlags? }
      if (v == null || typeof v !== "object" || Array.isArray(v)) { errors.push(`${where}.requires.ta: 应为 { flags?, notFlags? }`); continue; }
      for (const [tk, tv] of Object.entries(v)) {
        if (tk !== "flags" && tk !== "notFlags") errors.push(`${where}.requires.ta: 未知条件 "${tk}"（可用：flags, notFlags）`);
        else if (!(Array.isArray(tv) && tv.length && tv.every((f) => typeof f === "string"))) errors.push(`${where}.requires.ta.${tk}: 必须是标记列表`);
        else if (tk === "flags") for (const f of tv) consumed.push([`${where}.requires.ta`, f]);
      }
      if (!Object.keys(v).length) errors.push(`${where}.requires.ta: 要写 flags 或 notFlags`);
    } else if (k === "work") {
      // 认作品（server/src/pursuit_work.ts）：正文里的 {work} 换成那件的名字
      if (v == null || typeof v !== "object" || Array.isArray(v)) { errors.push(`${where}.requires.work: 应为 { p, m, tag, by, with, old }`); continue; }
      checkKeys(`${where}.requires.work`, v, ["p", "m", "tag", "by", "with", "old", "seen", "past"]);
      if (!v.p && !v.tag) errors.push(`${where}.requires.work: p（哪样爱好）和 tag（哪一类）至少写一个`);
      if (v.m && !v.p) errors.push(`${where}.requires.work.m: 要和 p 一起写`);
      if (v.by !== undefined && !["me", "ta", "any"].includes(v.by)) errors.push(`${where}.requires.work.by: me / ta / any`);
      if (v.past !== undefined && (v.past !== true || v.old !== undefined || !v.tag)) errors.push(`${where}.requires.work.past: 只能写 true，要写 tag（留得下来的那几类，pursuit.ts 的 PURSUIT_LAST），不写 old`);
      if (v.with !== undefined && v.with !== true) errors.push(`${where}.requires.work.with: 只能写 true`);
      if (v.old !== undefined && !(Number.isInteger(v.old) && v.old >= 0 && v.old <= 80)) errors.push(`${where}.requires.work.old: 过了几年，0 ~ 80 的整数`);
      if (v.tag !== undefined && ![].concat(v.tag).every((x) => typeof x === "string" && /^[a-z]+$/.test(x))) errors.push(`${where}.requires.work.tag: 一类，或者几类的列表`);
      workNeeds.push([where, v]);
    } else if (k === "who") {
      // 老对手、徒弟（server/src/sport_back.ts）：正文里的 {who} 换成那个人的名字
      if (v == null || typeof v !== "object" || Array.isArray(v)) { errors.push(`${where}.requires.who: 应为 { p, id, pupil, years, apart, games, seen }`); continue; }
      checkKeys(`${where}.requires.who`, v, ["p", "id", "pupil", "years", "apart", "games", "seen", "peer", "gone"]);
      for (const t of ["pupil", "peer", "gone"]) if (v[t] !== undefined && v[t] !== true) errors.push(`${where}.requires.who.${t}: 只能写 true`);
      if (v.pupil && (v.id || v.years || v.games || v.seen || v.peer || v.gone)) errors.push(`${where}.requires.who: 徒弟只认 p 和 apart`);
      for (const n of ["years", "apart", "games"]) if (v[n] !== undefined && !(Number.isInteger(v[n]) && v[n] >= 1 && v[n] <= 70)) errors.push(`${where}.requires.who.${n}: 1 ~ 70 的整数`);
      whoNeeds.push([where, v]);
    } else if (k === "either") {
      if (v == null || typeof v !== "object" || Array.isArray(v)) { errors.push(`${where}.requires.either: 应为 { flags?, notFlags? }`); continue; }
      for (const ek of Object.keys(v)) if (ek !== "flags" && ek !== "notFlags") errors.push(`${where}.requires.either: 未知条件 "${ek}"（可用：flags, notFlags）`);
      for (const ek of ["flags", "notFlags"]) if (v[ek] !== undefined && !(Array.isArray(v[ek]) && v[ek].every((f) => typeof f === "string"))) errors.push(`${where}.requires.either.${ek}: 必须是标记列表`);
      if (!(v.flags?.length || v.notFlags?.length)) errors.push(`${where}.requires.either: 要写 flags 或 notFlags`);
      for (const f of Array.isArray(v.flags) ? v.flags : []) consumed.push([`${where}.requires.either`, f]);
    } else if (k === "stats") checkDeltas(`${where}.requires.stats`, v, STAT_KEYS);
    else if (k === "carried") {
      if (typeof v !== "string") errors.push(`${where}.requires.carried: 必须是老物件的 id`);
    } else if (typeof v !== "number") errors.push(`${where}.requires.${k}: 必须是数字`);
  }
}

function checkPairFlags(where, flags) {
  if (flags == null) return [];
  if (!Array.isArray(flags)) { errors.push(`${where}.flags: 必须是列表`); return []; }
  for (const f of flags) {
    if (!String(f).startsWith("p_")) errors.push(`${where}.flags: 共同标记 "${f}" 必须以 p_ 开头`);
    produced.add(f);
  }
  return flags;
}

function checkDeltas(where, obj, allowed) {
  if (obj == null) return;
  for (const [k, v] of Object.entries(obj)) {
    if (!allowed.includes(k)) errors.push(`${where}: 未知数值键 "${k}"（可用：${allowed.join(", ")}）`);
    if (typeof v !== "number") errors.push(`${where}.${k}: 必须是数字`);
  }
}

// 事件：events/*.yaml，加上 events/places/<图>.yaml（各个地方的支线，where 用那张图的 areas）
const eventFiles = readdirSync(dir).filter((f) => f.endsWith(".yaml")).sort()
  .concat(readdirSync(join(dir, "places")).filter((f) => f.endsWith(".yaml")).sort().map((f) => `places/${f}`));
for (const file of eventFiles) {
  const list = parse(readFileSync(join(dir, file), "utf8")) ?? [];
  for (let ev of list) {
    const at = `${file}#${ev.id ?? "?"}`;
    if (!ev.id) errors.push(`${at}: 缺少 id`);
    const ms = ev.kind === "milestone";
    checkKeys(at, ev, ms ? MILESTONE_KEYS : EVENT_KEYS);
    // 要动手的事：齐了 / 数了几回才齐 / 没齐 三种结算写在 tandem 里，这儿折成引擎认的两个选项（on / off）和共鸣、错位。
    // 文案里 {a} 是攥着头一头的那个人，{b} 是攥着另一头的
    let tandem = null;
    if (ev.tandem !== undefined) {
      const t = ev.tandem ?? {}, tat = `${at}.tandem`;
      checkKeys(tat, t, TANDEM_KEYS);
      if (ev.kind !== "mirror") errors.push(`${tat}: 只有 mirror 事件能写 tandem`);
      if (ev.options || ev.resonance || ev.dissonance) errors.push(`${tat}: 要动手的事不写 options / resonance / dissonance（写 tandem.together / again / apart）`);
      if (!TANDEM_THINGS.includes(t.thing)) errors.push(`${tat}.thing: 是 ${TANDEM_THINGS.join(" / ")} 里的一样`);
      if (!Array.isArray(t.ends) || t.ends.length !== 2 || t.ends.some((x) => typeof x !== "string" || !x || [...x].length > 4) || t.ends[0] === t.ends[1]) errors.push(`${tat}.ends: 两头的名字，两个不一样的词，各不超过 4 个字`);
      if (typeof t.call !== "string" || !t.call || [...t.call].length > 2) errors.push(`${tat}.call: 第三下喊的那个字（一两个字）`);
      checkDeltas(`${tat}.self`, t.self, SELF_KEYS);
      const tlen2 = (x) => [...String(x ?? "").replace(/\{[ab]\}/g, "某某")].length;
      for (const k of ["together", "again", "apart"]) {
        const r = t[k];
        if (k === "again" && r === undefined) continue;
        if (!r || typeof r.text !== "string" || !r.text) { errors.push(`${tat}.${k}: 缺少 text`); continue; }
        checkKeys(`${tat}.${k}`, r, k === "apart" ? DISSONANCE_KEYS : RESONANCE_KEYS);
        if (tlen2(r.text) > 48) errors.push(`${tat}.${k}.text: 不超过 48 个字（{a} {b} 各按两个字算）`);
        if (/\{(?![ab]\})/.test(r.text)) errors.push(`${tat}.${k}.text: 占位符只有 {a} {b}`);
        if (k !== "apart" && (!r.memory || [...r.memory].length > 8)) errors.push(`${tat}.${k}.memory: 齐了要留下一样握得住的东西（8 个字以内）`);
        if (k !== "apart" && (r.bond?.sync ?? 0) < (r.bond?.close ?? 0)) errors.push(`${tat}.${k}.bond: 数齐了长的是默契，sync 不小于 close`);
      }
      const again = t.again ? { text: t.again.text, memory: t.again.memory ?? null, bond: t.again.bond ?? {}, flags: checkPairFlags(`${tat}.again`, t.again.flags) } : null;
      if (again) checkDeltas(`${tat}.again.bond`, again.bond, BOND_KEYS);
      tandem = { thing: t.thing, ends: t.ends, call: t.call, again };
      ev = { ...ev, options: [{ id: "on", text: `数到三，一块儿${t.call ?? ""}`, effects: { self: t.self ?? {} } }, { id: "off", text: "没数齐" }], resonance: { on: t.together ?? { text: "" } }, dissonance: t.apart };
      delete ev.tandem;
    }
    // 一人半句：两边的半句对得上的只有一项重着，那就是答案。猜拳定：没有选项，输了的去。都折成引擎认的选项和共鸣、错位
    let talk = null;
    if (ev.talk !== undefined) {
      const tat = `${at}.talk`, tlen = (x) => [...String(x ?? "").replace(/\{[ab]\}/g, "某某")].length;
      if (!["half", "fist"].includes(ev.talk)) errors.push(`${tat}: 是 half / fist（「商量着来」写在 talk.yaml 里）`);
      if (ev.kind !== "mirror" || ev.where || ev.when || ev.hint || ev.weight !== undefined || ev.seasons || ev.resonance || tandem) errors.push(`${tat}: 只有 mirror 写得了；不写 where / when / hint / weight / seasons / resonance（两个人碰在一处就来，server/src/talk.ts 排日子）`);
      if (!ev.requires?.minAge) errors.push(`${tat}: 要写 requires.minAge（按岁数摊开）`);
      if (ev.talk === "fist") {
        const f = ev.fist ?? {};
        checkKeys(`${at}.fist`, f, FIST_KEYS);
        if (ev.options || ev.dissonance || ev.ways) errors.push(`${tat}: 猜拳定的事不写 options / dissonance / ways，写 fist`);
        for (const k of ["go", "lose", "tie"]) if (typeof f[k] !== "string" || !f[k]) errors.push(`${at}.fist.${k}: 缺少文字`);
        if (tlen(f.go) > 8) errors.push(`${at}.fist.go: 输了的去干什么，8 个字以内`);
        for (const k of ["lose", "tie"]) if (tlen(f[k]) > 48) errors.push(`${at}.fist.${k}: 不超过 48 个字（{a} {b} 各按两个字算）`);
        if (!/\{b\}/.test(f.lose ?? "")) errors.push(`${at}.fist.lose: {b} 是输了的那个，得写到`);
        if (f.memory && [...f.memory].length > 8) errors.push(`${at}.fist.memory: 不超过 8 个字`);
        ev = { ...ev, options: [{ id: "go", text: f.go, effects: { self: { mood: 1 } } }, { id: "stay", text: "等着", effects: { self: { mood: 3 } } }],
          resonance: { go: { text: f.tie, ...(f.memory ? { memory: f.memory } : {}) }, stay: { text: f.tie, ...(f.memory ? { memory: f.memory } : {}) } }, dissonance: { text: f.lose } };
        talk = { talk: "fist" };
      } else {
        const ids = (ev.options ?? []).map((o) => o.id);
        if (!Array.isArray(ev.ways) || ev.ways.length < 2) errors.push(`${at}.ways: 至少两问（再玩一世不是同一个答案）`);
        const ways = (ev.ways ?? []).map((w, i) => {
          const wat = `${at}.ways[${i}]`, h = w.halves ?? [];
          checkKeys(wat, w, ["halves", "text"]);
          if (h.length !== 2) errors.push(`${wat}.halves: 两个半句`);
          for (const [j, x] of h.entries()) {
            checkKeys(`${wat}.halves[${j}]`, x, ["text", "fits"]);
            if (!x.text || tlen(x.text) > 16) errors.push(`${wat}.halves[${j}].text: 半句话，16 个字以内（要念出口的）`);
            if (!Array.isArray(x.fits) || x.fits.length < 2 || x.fits.some((o) => !ids.includes(o))) errors.push(`${wat}.halves[${j}].fits: 这半句对得上哪几项，至少两项（只对得上一项就不用问 TA 了）`);
          }
          const key = (h[0]?.fits ?? []).filter((o) => (h[1]?.fits ?? []).includes(o));
          if (key.length !== 1) errors.push(`${wat}: 两个半句重着的要正好一项，现在是 ${key.length} 项`);
          if (!w.text || tlen(w.text) > 48) errors.push(`${wat}.text: 对上了的那句，48 个字以内`);
          return { halves: h, key: key[0], text: w.text };
        });
        if (new Set(ways.map((w) => w.key)).size !== ways.length) errors.push(`${at}.ways: 几问的答案要不一样`);
        if (!ev.wrong || tlen(ev.wrong) > 48) errors.push(`${at}.wrong: 两个人想到一块儿、可是错了的那句，48 个字以内`);
        if (!ev.memory || [...ev.memory].length > 8) errors.push(`${at}.memory: 对上了留下的回忆，8 个字以内`);
        ev = { ...ev, options: (ev.options ?? []).map((o) => ({ ...o, effects: { self: { mood: 3 } } })),
          resonance: Object.fromEntries(ids.map((o) => [o, { text: ways.find((w) => w.key === o)?.text ?? ev.wrong, memory: ev.memory }])) };
        talk = { talk: "half", ways, wrong: ev.wrong };
      }
    } else if (ev.ways || ev.memory || ev.wrong || ev.fist) errors.push(`${at}: ways / memory / wrong / fist 要和 talk 一起写`);
    if (seen.has(ev.id)) errors.push(`${at}: id 重复`);
    seen.add(ev.id);
    if (!KINDS.includes(ev.kind)) errors.push(`${at}: kind 必须是 ${KINDS.join(" / ")}`);
    if (!STAGES.includes(ev.stage)) errors.push(`${at}: stage 必须是 ${STAGES.join(" / ")}`);
    for (const s of ev.seasons ?? []) if (!SEASONS.includes(s)) errors.push(`${at}: 未知季节 ${s}`);
    if (!ev.title || !ev.text) errors.push(`${at}: 缺少 title 或 text`);
    if (ev.fixed !== undefined && (ev.fixed !== true || ms || ev.where || ev.when || ev.weight !== undefined)) errors.push(`${at}.fixed: 只能写 true，不写 where / when / weight（什么时候发生由 server/src/last.ts、rift.ts 定）`);
    if (ev.kind === "mirror" && !ev.where && !ev.fixed && !talk) errors.push(`${at}: mirror 事件需要 where（两人同时在这个地点才会触发）`);
    if (ev.when && !(Array.isArray(ev.when) && ev.when.length === 2)) errors.push(`${at}: when 应为 [起始分钟, 结束分钟]`);
    else if (ev.when && !(typeof ev.when[0] === "number" && typeof ev.when[1] === "number" && ev.when[0] < ev.when[1])) errors.push(`${at}: when 的起始分钟要小于结束分钟`);
    if (!Array.isArray(ev.options) || ev.options.length < (ms ? 1 : 2)) errors.push(`${at}: 至少${ms ? "一" : "两"}个选项`);
    if (ms) {
      if (ev.kidAge !== undefined) {
        // 孩子的关口：没有 age，孩子到了 kidAge 岁以后爹妈第一个没有自己关口的日子发生（server/src/family.ts）
        if (!(Number.isInteger(ev.kidAge) && ev.kidAge >= 1 && ev.kidAge <= 30)) errors.push(`${at}.kidAge: 孩子几岁，1~30 的整数`);
        if (ev.age !== undefined) errors.push(`${at}: 孩子的关口写 kidAge，不写 age`);
        if (!(ev.requires?.flags ?? []).includes("has_kid")) errors.push(`${at}: 孩子的关口要写 requires.flags: [has_kid]`);
        if (ev.stage !== "middle") errors.push(`${at}: 孩子的关口落在爹妈的中年，stage 写 middle`);
      } else if (!(Number.isInteger(ev.age) && ev.age >= 3)) errors.push(`${at}: 关口需要 age（到几岁的第一天发生）`);
      if (ev.kidAge === undefined && Object.keys(ev.score ?? {}).some((k) => KID_SCORE_KEYS.includes(k))) errors.push(`${at}.score: kid_* 只能用在孩子的关口（写 kidAge 的）上`);
      if (ev.where || ev.when || ev.hint || ev.seasons) errors.push(`${at}: 关口到了年纪的早上一定发生，不要写 where / when / hint / seasons`);
      checkDeltas(`${at}.score`, ev.score, SCORE_KEYS);
      for (const [gi, g] of (ev.grades ?? []).entries()) {
        checkKeys(`${at}.grades[${gi}]`, g, GRADE_KEYS);
        if (typeof g.min !== "number" || (!g.label && g.min > 0)) errors.push(`${at}.grades[${gi}]: 需要 min 和 label（只有兜底那档 min 0 可以不写字）`);
        g.label = g.label ?? "";
        for (const f of g.flags ?? []) produced.add(f);
        g.flags = g.flags ?? [];
      }
      if (ev.grades?.length && ev.grades.at(-1).min > 0) errors.push(`${at}.grades: 最后一档是兜底，min 必须是 0`);
      if (ev.withStory !== undefined && ev.withStory !== true) errors.push(`${at}.withStory: 只能写 true（这道关那天主线照排）`);
      // expect：爸妈心里那条线（殷实人家的 exp_*）。走的路不在单子上，记一回脸色：打 strain1，有了的打 fam_cut（server/src/sim.ts → lifeFace）
      if (ev.expect !== undefined) {
        if (typeof ev.expect !== "object" || Array.isArray(ev.expect)) errors.push(`${at}.expect: 是 { exp_*: [路的 id] }`);
        else {
          const ids = new Set((ev.options ?? []).filter((o) => !o.joins).map((o) => o.id));
          for (const [f, roads] of Object.entries(ev.expect)) {
            if (!String(f).startsWith("exp_")) errors.push(`${at}.expect.${f}: 只看殷实人家的 exp_* 标记`);
            consumed.push([`${at}.expect`, f]);
            if (!Array.isArray(roads) || !roads.length) errors.push(`${at}.expect.${f}: 要写爸妈认的几条路`);
            else for (const r of roads) if (!ids.has(r)) errors.push(`${at}.expect.${f}: ${r} 不是这道关上一条不带 joins 的路`);
          }
          produced.add("strain1");
          produced.add("fam_cut");
        }
      }
      const open = (ev.options ?? []).filter((o) => !o.min && !o.requires && !o.cost);
      if (open.length === 0) errors.push(`${at}: 关口至少要有一条谁都能走的路（没有 min / cost / requires 的选项）`);
    }
    checkRequires(at, ev.requires, REQ_KEYS);
    if (ev.requires?.alone === true && ev.kind === "mirror") errors.push(`${at}: alone: true 只能用于 solo（mirror 需要两个人都在）`);
    if (ev.requires?.near && ev.kind !== "solo") errors.push(`${at}: requires.near 只能用于 solo（mirror 本来就要两个人到场）`);
    if (ev.requires?.ta && ev.kind !== "solo") errors.push(`${at}: requires.ta 看的是对方的标记，只能用于 solo（mirror 的 flags 本来就是两个人合起来看）`);
    // arc：一辈子的线上的一步（server/src/arc.ts）。不抢随机池，够条件的那天傍晚一定来
    if (ev.arc !== undefined) {
      if (typeof ev.arc !== "string" || !/^[a-z_]+\.\d+$/.test(ev.arc)) errors.push(`${at}.arc: 写 <线>.<第几步>，比如 yard.2`);
      if (ev.kind !== "solo") errors.push(`${at}.arc: 只有各自的事（solo）写得了`);
      if (ev.where || ev.hint) errors.push(`${at}.arc: 不写 where / hint（人在哪儿都来，不用找）`);
    }
    // treat：头等人家安排的（server/src/treat.ts）。不抢随机池，两个人一块儿被接过去
    if (ev.treat !== undefined) {
      if ((ev.treat !== true && ev.treat !== "free") || ev.kind !== "mirror" || !ev.where) errors.push(`${at}.treat: 只能写 true 或 free（不花谁的钱），只有两个人的事（mirror）写得了，要写 where（车开到哪儿）`);
      if (ev.hint || ev.weight !== undefined) errors.push(`${at}.treat: 不写 hint / weight（人不用找，也不抽）`);
      if (!ev.requires?.minAge) errors.push(`${at}.treat: 要写 requires.minAge（按岁数摊开）`);
      const both = [...(ev.requires?.notFlags ?? []), ...(ev.requires?.either?.notFlags ?? [])];
      if (both.some((f) => f === "fam_cut" || f === "fam_fallen")) errors.push(`${at}.treat: 不写 fam_cut / fam_fallen，谁摆得起由 server/src/treat.ts 的 treatPaid 按各人自己的标记判`);
    }
    // folk：和街坊朋友里那一位的事（server/src/folk.ts）。不抢随机池：抽到小事的那天，换成它
    if (ev.folk !== undefined && (ev.kind !== "solo" || ev.where || ev.when || ev.hint || ev.arc)) errors.push(`${at}.folk: 只有各自的事（solo）写得了，不写 where / when / hint / arc`);
    if (ev.text_ta !== undefined && (!ev.treat || typeof ev.text_ta !== "string")) errors.push(`${at}.text_ta: 只有 treat 写得了，是摆给不是头等人家的那一个看的正文`);
    if (ev.seasons?.length && ev.stage !== "childhood") errors.push(`${at}: 只有童年有季节，${ev.stage} 不要写 seasons`);
    const optionIds = new Set();
    for (const o of ev.options ?? []) {
      const oat = `${at}.${o.id}`;
      if (!o.id || !o.text) errors.push(`${oat}: 选项缺少 id 或 text`);
      checkKeys(oat, o, ms ? MILESTONE_OPTION_KEYS : OPTION_KEYS);
      if (!ms) {
        checkRequires(oat, o.requires, ["flags", "notFlags"]);
        if (o.cost !== undefined && !(o.cost > 0 && o.cost <= 60)) errors.push(`${oat}.cost: 是 1~60 的正数（买房那条线才 200）`);
        // lock：标记不对的人看到的那句（「你不会水」，content/events/skills.yaml）。不写就是引擎那句「这条路不是给你留的」
        if (o.lock !== undefined && (typeof o.lock !== "string" || !o.lock || [...o.lock].length > 12 || !(o.requires?.flags?.length || o.requires?.notFlags?.length))) errors.push(`${oat}.lock: 是一句不超过 12 个字的话，只能写在带 requires 的选项上`);
      }
      if (ms) {
        checkDeltas(`${oat}.score`, o.score, SCORE_KEYS);
        checkRequires(oat, o.requires, ["flags", "notFlags"]);
        if (o.min !== undefined && typeof o.min !== "number") errors.push(`${oat}.min: 必须是数字`);
        if (o.min && !o.score && !ev.score) errors.push(`${oat}: 写了 min 却没有 score（选项或关口至少一处要写怎么算分）`);
        if (o.cost !== undefined && !(o.cost > 0)) errors.push(`${oat}.cost: 必须是正数`);
        // lock：标记不对的人看到的那句（「家里拿不出这笔钱」）。只有挂了标记条件的路才用得上
        if (o.lock !== undefined && (typeof o.lock !== "string" || !(o.requires?.flags?.length || o.requires?.notFlags?.length))) errors.push(`${oat}.lock: 是一句话，只能写在带 requires 的选项上`);
        if (o.lock && [...o.lock].length > 12) errors.push(`${oat}.lock: 不超过 12 个字`);
        // hide：标记不对的人看不见这一项（升迁关上别的行当的路，docs/CAREER.md）。没有标记条件的路藏不起来
        if (o.hide !== undefined && (o.hide !== true || !(o.requires?.flags?.length || o.requires?.notFlags?.length))) errors.push(`${oat}.hide: 只能写 true，而且只能写在带 requires 的选项上`);
        // lockBy：带着某个标记的人看到另一句锁（断了供的：「家里已经不管你了」）。homePays：带着某个标记的人走这条路，钱家里出（docs/MEANS.md 第八节）
        if (o.lockBy !== undefined) {
          if (!(o.requires?.flags?.length || o.requires?.notFlags?.length) || typeof o.lockBy !== "object" || Array.isArray(o.lockBy)) errors.push(`${oat}.lockBy: 是 { 标记: 一句话 }，只能写在带 requires 的选项上`);
          else for (const [f, t] of Object.entries(o.lockBy)) {
            consumed.push([`${oat}.lockBy`, f]);
            if (typeof t !== "string" || !t || [...t].length > 12) errors.push(`${oat}.lockBy.${f}: 一句话，不超过 12 个字`);
          }
        }
        if (o.homePays !== undefined) {
          if (!o.cost || !Array.isArray(o.homePays) || !o.homePays.length || o.homePays.some((f) => typeof f !== "string")) errors.push(`${oat}.homePays: 是标记列表，只能写在要花钱（cost）的路上`);
          else for (const f of o.homePays) consumed.push([`${oat}.homePays`, f]);
        }
      }
      checkKeys(`${oat}.effects`, o.effects, EFFECT_KEYS);
      if (optionIds.has(o.id)) errors.push(`${oat}: 选项 id 重复`);
      optionIds.add(o.id);
      for (const tag of o.tags ?? []) if (!TAGS.includes(tag)) errors.push(`${oat}: 未知性格标签 ${tag}（可用：${TAGS.join(", ")}）`);
      const e = o.effects ?? {};
      for (const f of e.flags ?? []) produced.add(f);
      checkDeltas(`${oat}.self`, e.self, SELF_KEYS);
      checkDeltas(`${oat}.other`, e.other, SELF_KEYS);
      checkDeltas(`${oat}.bond`, e.bond, BOND_KEYS);
      o.tags = o.tags ?? [];
      if (e.drop !== undefined && (!Array.isArray(e.drop) || !e.drop.length || e.drop.some((f) => typeof f !== "string"))) errors.push(`${oat}.effects.drop: 是要摘掉的标记列表（先摘再打 flags，两边都写的标记留着）`);
      o.effects = { self: e.self ?? {}, other: e.other ?? {}, bond: e.bond ?? {}, flags: e.flags ?? [] };
      if (e.drop?.length) o.effects.drop = e.drop;
      // flagsIf：看人打的标记（带着 flags、不带 notFlags 的人再打 add），条件按选之前的标记算
      if (e.flagsIf !== undefined) {
        if (!Array.isArray(e.flagsIf) || !e.flagsIf.length) errors.push(`${oat}.effects.flagsIf: 是 [{ flags, notFlags, add }] 的列表`);
        else {
          for (const [wi, w] of e.flagsIf.entries()) {
            checkKeys(`${oat}.effects.flagsIf[${wi}]`, w, ["flags", "notFlags", "add"]);
            checkRequires(`${oat}.effects.flagsIf[${wi}]`, { flags: w.flags, notFlags: w.notFlags }, ["flags", "notFlags"]);
            if (!(w.flags?.length || w.notFlags?.length)) errors.push(`${oat}.effects.flagsIf[${wi}]: 要写 flags 或 notFlags（不看人的标记直接写进 flags）`);
            if (!Array.isArray(w.add) || !w.add.length) errors.push(`${oat}.effects.flagsIf[${wi}].add: 要打上的标记列表`);
            else for (const f of w.add) produced.add(f);
          }
          o.effects.flagsIf = e.flagsIf.map((w) => ({ flags: w.flags ?? [], notFlags: w.notFlags ?? [], add: w.add ?? [] }));
        }
      }
      if (e.money !== undefined) {
        if (typeof e.money !== "number" || e.money <= 0 || e.money > 60) errors.push(`${oat}.effects.money: 拿到的钱写 1~60 的正数（花钱写 cost）`);
        else o.effects.money = e.money;
      }
      if (e.folk && !ms) o.effects.folk = e.folk; // 街坊朋友里谁近几分（server/src/folk.ts），是不是那几位等 folk.yaml 读完再查
      // learn：这件事里上了几回课（暑假班、家里天天一页大字）。算报了名，可不替人学完（server/src/skill.ts → skillGive）
      if (e.learn !== undefined) {
        if (ms) errors.push(`${oat}: 关口不记上课的回数（effects.learn 只给普通事件）`);
        if (!e.learn || typeof e.learn !== "object" || Array.isArray(e.learn) || !Object.keys(e.learn).length) errors.push(`${oat}.effects.learn: 写 { 本事 id: 上了几回 }`);
        else { o.effects.learn = e.learn; learnRefs.push([`${oat}.effects.learn`, e.learn]); }
      }
      // 出门（server/src/outside.ts）：图存不存在等地图读完再查（gotoRefs）
      if (e.goto !== undefined || e.tagAlong !== undefined) {
        if (ms) errors.push(`${oat}: 关口不出门（goto / tagAlong 只给普通事件）`);
        if (e.goto !== undefined && e.tagAlong !== undefined) errors.push(`${oat}: goto 和 tagAlong 只写一个（自己去，或者跟着对门去）`);
        if (e.goto !== undefined) {
          if (typeof e.goto !== "string" || !e.goto) errors.push(`${oat}.effects.goto: 是图的 id`);
          else { o.effects.goto = e.goto; gotoRefs.push([oat, e.goto]); }
        }
        if (e.tagAlong !== undefined) {
          if (ev.kind !== "mirror") errors.push(`${oat}.effects.tagAlong: 只有 mirror 事件里有对门可跟`);
          if (!Array.isArray(e.tagAlong) || !e.tagAlong.length || e.tagAlong.some((x) => typeof x !== "string")) errors.push(`${oat}.effects.tagAlong: 是同一件事里带 goto 的选项 id 列表`);
          else {
            for (const x of e.tagAlong) {
              const t = (ev.options ?? []).find((y) => y.id === x);
              if (!t || x === o.id || typeof t.effects?.goto !== "string") errors.push(`${oat}.effects.tagAlong: ${x} 不是这件事里另一个带 goto 的选项`);
            }
            o.effects.tagAlong = e.tagAlong;
          }
        }
      }
    }
    if (!ms) {
      const gated = (o) => !!o.cost || !!(o.requires?.flags?.length || o.requires?.notFlags?.length);
      if ((ev.options ?? []).some(gated) && (ev.options ?? []).filter((o) => !gated(o)).length < 2) errors.push(`${at}: 有选项挂了门槛，就要留至少两个谁都能选的（不带 requires / cost）`);
    }
    for (const o of ev.options ?? []) {
      if (o.joins !== undefined && (!optionIds.has(o.joins) || o.joins === o.id || ev.options.find((x) => x.id === o.joins)?.joins)) errors.push(`${at}.${o.id}.joins: 要写同一关里另一条不带 joins 的路`);
      if (o.joins && ev.resonance?.[o.id]) errors.push(`${at}.resonance.${o.id}: 这条路 joins ${o.joins}，同路的共鸣写在 ${o.joins} 下面`);
    }
    if (ev.kind === "mirror" || ms) {
      for (const [oid, r] of Object.entries(ev.resonance ?? {})) {
        if (!optionIds.has(oid)) errors.push(`${at}.resonance.${oid}: 没有这个选项`);
        if (!r.text) errors.push(`${at}.resonance.${oid}: 缺少 text`);
        checkKeys(`${at}.resonance.${oid}`, r, RESONANCE_KEYS);
        checkDeltas(`${at}.resonance.${oid}.bond`, r.bond, BOND_KEYS);
        r.bond = r.bond ?? {};
        r.flags = checkPairFlags(`${at}.resonance.${oid}`, r.flags);
      }
      if (!ev.dissonance?.text) errors.push(`${at}: 两个人一块儿过的事需要 dissonance.text（选得不一样，结果卡上写什么）`);
      // 选得一样，结果卡上写什么：漏了的那条，关口是一片空白，别的事只剩一句「你们选了同一个答案。」。
      // 别的事里挂着门槛的选项（哪家的孩子才有的那几样）多半只有一个人选得上，不逼着写；关口的 joins 看它并到的那条路
      if (!tandem) for (const o of ev.options ?? []) {
        if (ev.resonance?.[o.joins ?? o.id]?.text) continue;
        if (ms || !(o.requires?.flags?.length || o.requires?.notFlags?.length)) errors.push(`${at}.${o.id}: 两个人都选这一样，要有 resonance.${o.joins ?? o.id}.text`);
      }
      checkKeys(`${at}.dissonance`, ev.dissonance, DISSONANCE_KEYS);
      checkDeltas(`${at}.dissonance.bond`, ev.dissonance?.bond, BOND_KEYS);
      ev.resonance = ev.resonance ?? {};
      ev.dissonance = {
        text: ev.dissonance?.text ?? "",
        bond: ev.dissonance?.bond ?? {},
        flags: checkPairFlags(`${at}.dissonance`, ev.dissonance?.flags),
      };
      // 有一个人选了就算数的（server/src/rift.ts）
      for (const [oid, r] of Object.entries(ev.anyone ?? {})) {
        if (!optionIds.has(oid)) errors.push(`${at}.anyone.${oid}: 没有这个选项`);
        if (!r.text) errors.push(`${at}.anyone.${oid}: 缺少 text`);
        checkKeys(`${at}.anyone.${oid}`, r, RESONANCE_KEYS);
        checkDeltas(`${at}.anyone.${oid}.bond`, r.bond, BOND_KEYS);
        r.bond = r.bond ?? {};
        r.flags = checkPairFlags(`${at}.anyone.${oid}`, r.flags);
      }
      if (ev.anyone && (ms || tandem || Object.keys(ev.anyone).length >= (ev.options ?? []).length)) errors.push(`${at}.anyone: 只给默契事写，还得留下不算数的选项`);
    } else if (ev.resonance || ev.dissonance || ev.anyone) {
      errors.push(`${at}: solo 事件不需要 resonance / dissonance / anyone`);
    }
    events.push({
      id: ev.id, kind: ev.kind, stage: ev.stage, seasons: ev.seasons ?? [], weight: ev.weight ?? 1,
      where: ev.where ?? null, when: ev.when ?? null, hint: ev.hint ?? null,
      requires: ev.requires ?? {}, title: ev.title, text: ev.text, options: ev.options,
      resonance: ev.resonance ?? null, dissonance: ev.dissonance ?? null,
      ...(tandem ? { tandem } : {}),
      ...(talk ?? {}),
      ...(ev.anyone ? { anyone: ev.anyone } : {}),
      ...(ev.fixed ? { fixed: true } : {}),
      ...(ev.arc ? { arc: ev.arc } : {}),
      ...(ev.folk ? { folk: ev.folk } : {}),
      ...(ev.treat ? { treat: true } : {}), ...(ev.treat === "free" ? { treatFree: true } : {}), ...(ev.text_ta ? { textTa: ev.text_ta } : {}),
      ...(ms ? { ...(ev.kidAge !== undefined ? { kidAge: ev.kidAge } : { age: ev.age }), score: ev.score ?? {}, swing: !!ev.swing, grades: ev.grades ?? [], ...(ev.withStory ? { withStory: true } : {}), ...(ev.expect ? { expect: ev.expect } : {}) } : {}),
    });
  }
}

// ---------- 主线：七章、每章三件一定会发生的事（content/story.yaml） ----------
// 原样带进 content.story，不进随机池（content.events）。怎么排、什么时候发生见 server/src/story.ts；replaces 的旧事件由引擎从随机池里摘掉。
// 字段和写法见 story.yaml 文件头。字数上限按文风手册（docs/tianjin_style.md §4.1、§9.1）。
const STORY_SCENES = SCENE_ORDER;
const STORY_SLOTS = ["morning", "am", "pm", "evening", "night"];
const STORY_CHAPTER_KEYS = ["id", "title", "ages", "opens", "intro", "closes", "must", "apart"];
const STORY_EVENT_KEYS = ["id", "kind", "chapter", "beat", "scene", "slot", "next", "replaces", "requires", "title", "text", "options", "resonance", "dissonance"];
const STORY_OPTION_KEYS = ["id", "text", "tags", "effects", "requires", "cost"];
const STORY_TEXT_MAX = { childhood: 60, teen: 55, young: 50, middle: 45, old: 30 };
const STORY_MAX = { title: 7, next: 15, option: 15, resonance: 48, memory: 8, dissonance: 47, intro: 24 };
// 「让出身体现资源差异」那边在关口上新加、还没合进 main 的路线标记。主线只读它们；那边合了以后从这里删掉
const STORY_PENDING_FLAGS = [];
const storyLen = (s) => [...String(s ?? "")].length;
const story = { chapters: [], events: [] };
{
  const raw = load_story();
  function load_story() {
    try { return parse(readFileSync(join(root, "content", "story.yaml"), "utf8")) ?? {}; }
    catch (e) { errors.push(`story.yaml: 读不了（${e.message}）`); return {}; }
  }
  checkKeys("story", raw, ["chapters", "events"]);
  const tooLong = (at, field, s, max) => { if (storyLen(s) > max) errors.push(`${at}.${field}: ${storyLen(s)} 字，上限 ${max}`); };
  const milestoneIds = new Set(events.filter((e) => e.kind === "milestone").map((e) => e.id));
  const milestoneAge = Object.fromEntries(events.filter((e) => e.kind === "milestone").map((e) => [e.id, e.age]));
  // 年纪落在哪个阶段（和 server/src/sim.ts 的 STAGE_TABLE 一致）
  const stageAt = (age) => (age < 12 ? "childhood" : age < 18 ? "teen" : age < 30 ? "young" : age < 60 ? "middle" : "old");

  const chapters = raw.chapters ?? [];
  if (chapters.length === 0) errors.push("story.yaml: 至少要有一章");
  let expectFrom = 3;
  for (const [ci, ch] of chapters.entries()) {
    const at = `story.chapters[${ci}]#${ch.id ?? "?"}`;
    checkKeys(at, ch, STORY_CHAPTER_KEYS);
    if (!ch.id || !ch.title || !ch.intro) errors.push(`${at}: 需要 id / title / intro`);
    tooLong(at, "title", ch.title, STORY_MAX.title);
    tooLong(at, "intro", ch.intro, STORY_MAX.intro);
    // 两个人不住一处时章首卡上换成的字（客户端 world/near.gd）
    if (ch.apart !== undefined) {
      checkKeys(`${at}.apart`, ch.apart, ["title", "intro"]);
      if (ch.apart?.title) tooLong(`${at}.apart`, "title", ch.apart.title, STORY_MAX.title);
      if (ch.apart?.intro) tooLong(`${at}.apart`, "intro", ch.apart.intro, STORY_MAX.intro);
    }
    if (!(Array.isArray(ch.ages) && ch.ages.length === 2 && Number.isInteger(ch.ages[0]) && Number.isInteger(ch.ages[1]) && ch.ages[0] <= ch.ages[1])) {
      errors.push(`${at}.ages: 应为 [起始岁, 结束岁]`);
      continue;
    }
    if (ch.ages[0] !== expectFrom) errors.push(`${at}.ages: 要从 ${expectFrom} 岁接上一章（章和章之间不能断、不能叠）`);
    if (stageAt(ch.ages[0]) !== stageAt(ch.ages[1]) && ci < chapters.length - 1) errors.push(`${at}.ages: 一章不能跨两个人生阶段（正文字数按阶段算）`);
    expectFrom = ch.ages[1] + 1;
    for (const sc of ch.opens ?? []) if (!STORY_SCENES.includes(sc)) errors.push(`${at}.opens: 未知地图 ${sc}（可用：${STORY_SCENES.join(", ")}）`);
    for (const m of ch.closes ?? []) {
      if (!milestoneIds.has(m)) errors.push(`${at}.closes: 没有关口 ${m}`);
      // 关口落在这一章里，或者正好是下一章的头一天（到了年纪的第一天早上发生）
      else if (milestoneAge[m] <= ch.ages[0] || milestoneAge[m] > ch.ages[1] + 1) errors.push(`${at}.closes: ${m} 在 ${milestoneAge[m]} 岁，不在这一章（${ch.ages[0]}–${ch.ages[1]}，或下一章头一天）`);
    }
    if (!(ch.closes?.length > 0)) errors.push(`${at}: 每章要以一道关收尾（closes）`);
    story.chapters.push({ id: ch.id, title: ch.title, ages: ch.ages, opens: ch.opens ?? [], intro: ch.intro, closes: ch.closes ?? [], ...(ch.must ? { must: true } : {}), ...(ch.apart ? { apart: ch.apart } : {}) });
  }

  const beats = new Map(); // "章.件" → 变体
  for (const ev of raw.events ?? []) {
    const at = `story#${ev.id ?? "?"}`;
    checkKeys(at, ev, STORY_EVENT_KEYS);
    if (!ev.id) errors.push(`${at}: 缺少 id`);
    if (seen.has(ev.id)) errors.push(`${at}: id 和别的事件重复`);
    seen.add(ev.id);
    if (!["mirror", "solo"].includes(ev.kind)) errors.push(`${at}: 主线事件的 kind 只能是 mirror / solo（关口还写在 milestones.yaml）`);
    const ch = story.chapters[ev.chapter - 1];
    if (!Number.isInteger(ev.chapter) || !ch) { errors.push(`${at}: chapter 要是 1~${story.chapters.length}`); continue; }
    if (!Number.isInteger(ev.beat) || ev.beat < 1) errors.push(`${at}: beat 要是从 1 起的整数`);
    if (!STORY_SCENES.includes(ev.scene)) errors.push(`${at}: scene 未知 ${ev.scene}（可用：${STORY_SCENES.join(", ")}）`);
    if (!STORY_SLOTS.includes(ev.slot)) errors.push(`${at}: slot 未知 ${ev.slot}（可用：${STORY_SLOTS.join(", ")}）`);
    if (!ev.next) errors.push(`${at}: 缺少 next（纸带上「下一件事」那一句）`);
    if (!ev.title || !ev.text) errors.push(`${at}: 缺少 title 或 text`);
    const stage = stageAt(ch.ages[0]);
    tooLong(at, "title", ev.title, STORY_MAX.title);
    tooLong(at, "next", ev.next, STORY_MAX.next);
    tooLong(at, "text", ev.text, STORY_TEXT_MAX[stage]);
    for (const r of ev.replaces ?? []) if (!seen.has(r) || !events.some((e) => e.id === r)) errors.push(`${at}.replaces: 随机池里没有事件 ${r}`);
    checkRequires(at, ev.requires, REQ_KEYS);
    const rq = ev.requires ?? {};
    if (rq.alone === true && ev.kind === "mirror") errors.push(`${at}: alone: true 只能用于 solo（mirror 需要两个人都在）`);
    if (rq.minAge !== undefined && rq.minAge > ch.ages[1]) errors.push(`${at}: minAge ${rq.minAge} 超出了这一章（到 ${ch.ages[1]} 岁）`);
    if (!Array.isArray(ev.options) || ev.options.length < 2) errors.push(`${at}: 至少两个选项`);
    const optionIds = new Set();
    for (const o of ev.options ?? []) {
      const oat = `${at}.${o.id}`;
      if (!o.id || !o.text) errors.push(`${oat}: 选项缺少 id 或 text`);
      checkKeys(oat, o, STORY_OPTION_KEYS);
      tooLong(oat, "text", o.text, STORY_MAX.option);
      if ((o.id === "knock") !== /敲三下/.test(o.text ?? "")) errors.push(`${oat}: 主线里 id 叫 knock 的选项就是「敲三下」，选了要玩家自己敲（docs/KNOCK.md），字和 id 得对上`);
      checkRequires(oat, o.requires, ["flags", "notFlags"]);
      if (o.cost !== undefined && !(o.cost > 0)) errors.push(`${oat}.cost: 必须是正数`);
      if (optionIds.has(o.id)) errors.push(`${oat}: 选项 id 重复`);
      optionIds.add(o.id);
      if (!(o.tags?.length > 0)) errors.push(`${oat}: 没有性格标签，影子不会学`);
      for (const tag of o.tags ?? []) if (!TAGS.includes(tag)) errors.push(`${oat}: 未知性格标签 ${tag}`);
      checkKeys(`${oat}.effects`, o.effects, EFFECT_KEYS);
      const e = o.effects ?? {};
      if (e.flags?.length) errors.push(`${oat}: 主线选项不发标记（路线标记由关口发，共同标记写在共鸣里）`);
      if (e.drop !== undefined) errors.push(`${oat}: 主线选项不摘标记（effects.drop 只给关口和日常小事用）`);
      if (e.money !== undefined) errors.push(`${oat}: 主线选项不给钱（effects.money 只给关口和日常小事用）`);
      if (e.goto !== undefined || e.tagAlong !== undefined) errors.push(`${oat}: 主线选项不出门（goto / tagAlong 只给日常小事用）`);
      checkDeltas(`${oat}.self`, e.self, SELF_KEYS);
      checkDeltas(`${oat}.other`, e.other, SELF_KEYS);
      checkDeltas(`${oat}.bond`, e.bond, BOND_KEYS);
      o.tags = o.tags ?? [];
      o.effects = { self: e.self ?? {}, other: e.other ?? {}, bond: e.bond ?? {}, flags: [] };
      o.requires = o.requires ?? {};
    }
    // 不管家底和走过的路，谁来都得有得选
    const open = (ev.options ?? []).filter((o) => !(o.requires && Object.values(o.requires).some((v) => (Array.isArray(v) ? v.length > 0 : v != null))) && !o.cost);
    if (open.length < 2) errors.push(`${at}: 至少两个谁都能选的选项（不带 requires / cost）`);
    if (ev.kind === "mirror") {
      for (const [oid, r] of Object.entries(ev.resonance ?? {})) {
        const rat = `${at}.resonance.${oid}`;
        if (!optionIds.has(oid)) errors.push(`${rat}: 没有这个选项`);
        if (!r.text) errors.push(`${rat}: 缺少 text`);
        checkKeys(rat, r, RESONANCE_KEYS);
        tooLong(rat, "text", r.text, STORY_MAX.resonance);
        tooLong(rat, "memory", r.memory, STORY_MAX.memory);
        checkDeltas(`${rat}.bond`, r.bond, BOND_KEYS);
        r.bond = r.bond ?? {};
        r.flags = checkPairFlags(rat, r.flags);
      }
      if (Object.keys(ev.resonance ?? {}).length === 0) errors.push(`${at}: 没有任何共鸣`);
      if (!ev.dissonance?.text) errors.push(`${at}: mirror 事件需要 dissonance.text`);
      checkKeys(`${at}.dissonance`, ev.dissonance, DISSONANCE_KEYS);
      tooLong(`${at}.dissonance`, "text", ev.dissonance?.text, STORY_MAX.dissonance);
      checkDeltas(`${at}.dissonance.bond`, ev.dissonance?.bond, BOND_KEYS);
      if ((ev.dissonance?.bond?.close ?? 0) > 0) errors.push(`${at}.dissonance: 主线一生必经，错位的亲近变化只能是 0 或负的`);
    } else if (ev.resonance || ev.dissonance) {
      errors.push(`${at}: solo 事件不需要 resonance / dissonance`);
    }
    const key = `${ev.chapter}.${ev.beat}`;
    if (!beats.has(key)) beats.set(key, []);
    beats.get(key).push(ev);
    story.events.push({
      id: ev.id, kind: ev.kind, stage, seasons: [], weight: 1, where: null, when: null, hint: null, chapter: ev.chapter, beat: ev.beat, scene: ev.scene, slot: ev.slot, next: ev.next,
      replaces: ev.replaces ?? [], requires: rq, title: ev.title, text: ev.text, options: ev.options,
      resonance: ev.kind === "mirror" ? ev.resonance ?? {} : null,
      dissonance: ev.kind === "mirror" ? { text: ev.dissonance?.text ?? "", bond: ev.dissonance?.bond ?? {}, flags: checkPairFlags(`${at}.dissonance`, ev.dissonance?.flags) } : null,
    });
  }
  // 每章 1、2、3……连着；第五章往后（中年以后对门可能不在了），每件都要有对门不在时的变体
  for (const [ci, ch] of story.chapters.entries()) {
    const n = ci + 1;
    const nums = [...beats.keys()].filter((k) => k.startsWith(`${n}.`)).map((k) => Number(k.split(".")[1])).sort((a, b) => a - b);
    if (nums.length !== 3) errors.push(`story 第${n}章「${ch.title}」：应该正好三件事，现在 ${nums.length} 件`);
    nums.forEach((b, i) => { if (b !== i + 1) errors.push(`story 第${n}章：件数要从 1 连着往下排，缺了第 ${i + 1} 件`); });
    for (const b of nums) {
      const list = beats.get(`${n}.${b}`);
      // 不住一处的（p_apart）和住对门的是两辈子的事，各自对齐就行
      for (const apart of [false, true]) {
        const mirrors = list.filter((e) => e.kind === "mirror" && (e.requires?.flags ?? []).includes("p_apart") === apart);
        if (new Set(mirrors.map((e) => `${e.scene}/${e.slot}`)).size > 1) errors.push(`story 第${n}章第${b}件：两个人一起的几个变体要在同一个地方、同一段（两个人纸带上写的是同一句）`);
      }
      if (n >= 5 && !list.some((e) => e.requires?.alone === true)) errors.push(`story 第${n}章第${b}件：缺对门不在时的变体（solo，requires.alone: true）`);
    }
  }
  for (const f of STORY_PENDING_FLAGS) {
    if (produced.has(f)) errors.push(`story：${f} 已经有关口会发了，从 STORY_PENDING_FLAGS 里删掉`);
    produced.add(f);
  }
}

// ---------- 重场戏（content/drama.yaml，docs/DRAMA.md）：选之前、选完以后一句一句演的话 ----------
// 话在服务器上拼（server/src/drama.ts）。这里把光写一句的整成 { say }，查选项、recall 名字写没写错
const DRAMA_MAX = { line: 30, letter: 48, lines: 14 };
const DRAMA_ITEM_KEYS = ["say", "any", "me", "ta", "pair", "both", "same", "near", "either", "mine", "flags", "notFlags", "meHas", "taHas", "meNot", "taNot", "if", "voice", "by", "twin", "cue", "none", "unless", "call"];
const drama = { recall: {}, list: {} };
{
  let raw = {};
  try { raw = parse(readFileSync(join(root, "content", "drama.yaml"), "utf8"), { maxAliasCount: 400 }) ?? {}; }
  catch (e) { errors.push(`drama.yaml: 读不了（${e.message}）`); }
  checkKeys("drama.yaml", raw, ["recall", "scenes", "missed"]);
  const all = new Map([...events, ...story.events].map((e) => [e.id, e]));
  const picks = (id) => new Set((all.get(id)?.options ?? []).map((o) => o.id));
  const names = new Set(Object.keys(raw.recall ?? {}));
  if (names.has("nick")) errors.push("drama.recall.nick: 这个名字留给外号（server/src/nick.ts）");
  names.add("nick");
  for (const n of ["fist_fav", "fist_lead"]) { // 一辈子猜拳数出来的（server/src/talk.ts 的 fistRecall）
    if (names.has(n)) errors.push(`drama.recall.${n}: 这个名字留给猜拳`);
    names.add(n);
  }
  const fill = /\{(?:me|ta)(?:\.([a-z_]+))?\}/g;
  // 查一句话：{…} 写得对不对；字数里 {me} 按两个字算，翻出来的另算
  const text = (at, t, max) => {
    if (typeof t !== "string" || !t) return errors.push(`${at}: 缺少文字`);
    for (const m of t.matchAll(fill)) if (m[1] && !names.has(m[1])) errors.push(`${at}: 没有 recall「${m[1]}」`);
    const bare = t.replace(fill, (_, n) => (n === "nick" ? "四个字的" : n === "fist_fav" ? "包袱" : n ? "" : "某某"));
    if (/[{}]/.test(bare)) errors.push(`${at}: 花括号里只能是 me / ta / me.名字 / ta.名字（${t}）`);
    if ([...bare].length > max) errors.push(`${at}: ${[...bare].length} 字，上限 ${max}（${t}）`);
    if (/他|她/.test(bare)) errors.push(`${at}: 不写他 / 她（${t}）`);
  };
  for (const [name, rc] of Object.entries(raw.recall ?? {})) {
    const at = `drama.recall.${name}`;
    checkKeys(at, rc, ["from", "as"]);
    for (const id of rc.from ?? []) if (!all.has(id)) errors.push(`${at}.from: 没有事件 ${id}`);
    if (!rc.from?.length || !Object.keys(rc.as ?? {}).length) errors.push(`${at}: 需要 from 和 as`);
    const as = {};
    for (const [k, v] of Object.entries(rc.as ?? {})) {
      const [id, opt] = k.includes(".") ? k.split(".") : [null, k];
      const from = id ? [id] : rc.from ?? [];
      if (id && !(rc.from ?? []).includes(id)) errors.push(`${at}.as.${k}: ${id} 不在 from 里`);
      if (!["*", "_"].includes(opt) && !from.some((f) => picks(f).has(opt))) errors.push(`${at}.as.${k}: 哪件事都没有选项 ${opt}`);
      text(`${at}.as.${k}`, v, DRAMA_MAX.letter);
      as[k] = v;
    }
    drama.recall[name] = { from: rc.from ?? [], as };
  }
  const item = (at, it, opts) => {
    if (typeof it === "string") it = { say: it };
    if (!it || typeof it !== "object") { errors.push(`${at}: 是一句话，或者 { say / any / me / ta / pair … }`); return {}; }
    checkKeys(at, it, DRAMA_ITEM_KEYS);
    if (["say", "any", "me", "ta", "pair", "call"].filter((k) => it[k] !== undefined).length !== 1) errors.push(`${at}: say / any / me / ta / pair / call 正好写一样`);
    const opt = (o, where) => { if (!opts || !opts.has(o)) errors.push(`${where}: 没有选项 ${o}`); };
    const out = { ...it };
    for (const k of ["both", "same", "near"]) if (it[k] !== undefined && typeof it[k] !== "boolean") errors.push(`${at}.${k}: 只能是 true / false`);
    if (it.say !== undefined) text(`${at}.say`, it.say, DRAMA_MAX.line);
    if (it.by !== undefined) { text(`${at}.by`, it.by, 6); if (!it.voice) errors.push(`${at}.by: 只跟着 voice 写`); }
    if (it.twin !== undefined) { text(`${at}.twin`, it.twin, DRAMA_MAX.line); }
    if (it.if !== undefined) text(`${at}.if`, it.if, DRAMA_MAX.line);
    if (it.any) out.any = it.any.map((x, i) => item(`${at}.any[${i}]`, x, opts));
    for (const k of ["me", "ta", "pair"]) for (const [o, v] of Object.entries(it[k] ?? {})) {
      for (const x of k === "pair" ? o.split("/") : [o]) opt(x, `${at}.${k}`);
      for (const line of [].concat(v)) text(`${at}.${k}.${o}`, line, DRAMA_MAX.line);
    }
    if (it.call !== undefined) {
      const { by, me, ta } = it.call ?? {};
      checkKeys(`${at}.call`, it.call, ["by", "me", "ta"]);
      if (![0, 1].includes(by)) errors.push(`${at}.call.by: 只能是 0 / 1`);
      if (!me || !ta) errors.push(`${at}.call: 喊的（me）和听的（ta）都要写`);
      for (const [k, v] of [["me", me], ["ta", ta]]) for (const line of [].concat(v ?? [])) text(`${at}.call.${k}`, line, DRAMA_MAX.line);
    }
    for (const x of [].concat(it.unless ?? [])) text(`${at}.unless`, x, DRAMA_MAX.line);
    if (it.unless !== undefined && !Array.isArray(it.unless)) errors.push(`${at}.unless: 写成一串`);
    for (const k of ["either", "mine", "none"]) for (const o of it[k] ?? []) opt(o, `${at}.${k}`);
    for (const f of [...(it.flags ?? []), ...(it.notFlags ?? []), ...(it.meHas ?? []), ...(it.taHas ?? []), ...(it.meNot ?? []), ...(it.taNot ?? [])]) consumed.push([at, f]);
    if (it.voice !== undefined && !["me", "ta"].includes(it.voice)) errors.push(`${at}.voice: 只能是 me / ta`);
    return out;
  };
  for (const [id, sc] of Object.entries(raw.scenes ?? {})) {
    const at = `drama.${id}`;
    checkKeys(at, sc, ["before", "wait", "after", "watch", "other"]);
    if (id !== "death" && !all.has(id)) errors.push(`${at}: 没有这件事`);
    // 几个变体共用一份的：选项写在哪个变体上都算数
    const shared = Object.entries(raw.scenes).filter(([, o]) => o === sc || (o.after && o.after === sc.after) || (o.before && o.before === sc.before)).map(([k]) => k);
    const opts = new Set(shared.flatMap((k) => [...picks(k)]));
    const out = {};
    for (const part of ["before", "after"]) {
      if (!sc[part]) continue;
      if (sc[part].length > DRAMA_MAX.lines) errors.push(`${at}.${part}: ${sc[part].length} 条，超过 ${DRAMA_MAX.lines} 条`);
      out[part] = sc[part].map((it, i) => item(`${at}.${part}[${i}]`, it, part === "after" ? opts : null));
    }
    if (sc.watch) { for (const [o, v] of Object.entries(sc.watch)) { if (!opts.has(o)) errors.push(`${at}.watch: 没有选项 ${o}`); for (const line of [].concat(v)) text(`${at}.watch.${o}`, line, DRAMA_MAX.line); } out.watch = sc.watch; }
    if (sc.other) {
      if (all.get(id)?.kind !== "solo") errors.push(`${at}.other: 只有各自的事（solo）才有「TA 那边看见的」`);
      for (const [o, v] of Object.entries(sc.other)) { if (!opts.has(o)) errors.push(`${at}.other: 没有选项 ${o}`); text(`${at}.other.${o}`, v, DRAMA_MAX.line); }
      out.other = sc.other;
    }
    if (sc.wait !== undefined) {
      // 界面等 TA 选、等不来（client/scripts/ui/event_cards.gd）：只有 TA 不在了、自己一个人过的那件事才有
      if (!(all.get(id)?.kind === "solo" && all.get(id)?.requires?.alone === true)) errors.push(`${at}.wait: 只有 TA 不在了（requires.alone: true）的 solo 才等得空`);
      text(`${at}.wait`, sc.wait, DRAMA_MAX.line);
      out.wait = sc.wait;
    }
    drama.list[id] = out;
  }
  // 没碰上的那天，收工那一页说的一句（server/src/missed.ts）
  drama.missed = (raw.missed ?? []).map((l, i) => {
    const at = `drama.missed[${i}]`;
    checkKeys(at, l, ["when", "stage", "flags", "notFlags", "late", "wait", "both"]);
    if (!["shut", "far", "late", "same"].includes(l.when)) errors.push(`${at}.when: shut / far / late / same`);
    for (const s of l.stage ?? []) if (!["childhood", "teen", "young", "middle", "old"].includes(s)) errors.push(`${at}.stage: 没有 ${s}`);
    if (l.when === "late" ? !l.late || !l.wait || l.both : !l.both || l.late || l.wait) errors.push(`${at}: late 写 late 和 wait 两句，别的只写 both`);
    for (const k of ["late", "wait", "both"]) if (l[k] !== undefined) text(`${at}.${k}`, l[k], DRAMA_MAX.line);
    for (const f of [...(l.flags ?? []), ...(l.notFlags ?? [])]) consumed.push([at, f]);
    return l;
  });
}

// ---------- 家庭 / 天赋 ----------
const load = (f) => parse(readFileSync(join(root, "content", f), "utf8"));
// 五等人家（birth.yaml，docs/BIRTH.md）：生在几等、住哪张图，投胎那一刻定
const birth = load("birth.yaml");
checkKeys("birth.yaml", birth, ["tiers", "later", "lift"]);
for (const [k, l] of Object.entries(birth.lift ?? {})) {
  if (!["car", "lane"].includes(k)) errors.push(`birth.lift.${k}: 只有 car / lane`);
  checkKeys(`birth.lift.${k}`, l, ["label", "flags", "notFlags", "minAge", "to", "stops"]);
  if (!l.label || l.label.length > 4) errors.push(`birth.lift.${k}.label: 必填，不过 4 个字`);
  for (const f of [...(l.flags ?? []), ...(l.notFlags ?? [])]) consumed.push([`birth.lift.${k}`, f]);
}
checkKeys("birth.later", birth.later, ["minAge", "assets", "lines"]);
const LATER_LINES = ["far_up", "up", "same", "down", "far_down"];
checkKeys("birth.later.lines", birth.later.lines, LATER_LINES);
for (const k of LATER_LINES) {
  const l = birth.later.lines[k];
  if (!l || !l.includes("{place}") || !l.includes("{now}") || l.length > 40) errors.push(`birth.later.lines.${k}: 必填，写上 {place} 和 {now}，不过 40 个字`);
}
(birth.tiers ?? []).forEach((t, i) => {
  const at = `birth.tiers#${t.tier}`;
  checkKeys(at, t, ["tier", "rank", "name", "home", "place", "line", "shots", "perks", "weight", "worth", "wake", "allowance"]);
  if (!(i === 0 ? t.worth === 0 : t.worth > birth.tiers[i - 1].worth)) errors.push(`${at}.worth: 第一等写 0，往上一等比一等高`);
  checkKeys(`${at}.allowance`, t.allowance, STAGES);
  checkDeltas(`${at}.wake`, t.wake, NEED_KEYS);
  if (t.tier !== i) errors.push(`${at}: tier 从 0 往上一个挨一个写（这儿该是 ${i}）`);
  if (!(t.weight > 0)) errors.push(`${at}.weight: 要是正数`);
  for (const [k, n] of [["rank", 2], ["name", 4], ["place", 8], ["line", 24]]) if (!t[k] || t[k].length > n) errors.push(`${at}.${k}: 必填，不过 ${n} 个字`);
  if ((t.shots ?? []).length !== 3 || t.shots.some((x) => typeof x !== "string" || x.length > 16)) errors.push(`${at}.shots: 推开门看见的三眼，三句，每句不过 16 个字`);
  if ((t.perks ?? []).length !== 3 || t.perks.some((x) => !x.name || x.name.length > 4 || !x.text || x.text.length > 18)) errors.push(`${at}.perks: 这家的三样招，name 不过 4 个字，text 不过 18 个字`);
  produced.add(`tier${t.tier}`); // server/src/birth.ts → birthMark
  produced.add(`born_${t.home}`);
});
for (let i = 0; i < (birth.tiers ?? []).length; i++) produced.add(`gap_${i}`);
for (const f of ["p_door", "p_apart", "p_known", "p_moved_door", "p_code", "p_fist", "p_half", "p_tandem"]) produced.add(f);
const TIER_WEALTH = [0, 0, 1, 2, 2]; // 几等人家对着老的三档家境（docs/MEANS.md）
const families = load("families.yaml").map((f) => {
  if (!birth.tiers.some((t) => t.tier === f.tier)) errors.push(`families#${f.id}: tier 要是 birth.yaml 里的一等`);
  else if (TIER_WEALTH[f.tier] !== f.wealth) errors.push(`families#${f.id}: 第 ${f.tier} 等的 wealth 是 ${TIER_WEALTH[f.tier]}`);
  if (![0, 1, 2].includes(f.wealth)) errors.push(`families#${f.id}: wealth 必须是 0/1/2`);
  // 内容里读家境只认这两个标记（docs/MEANS.md），所以它们必须和 wealth 一一对应
  const tr = f.traits ?? [];
  if ((f.wealth === 2) !== tr.includes("fam_rich")) errors.push(`families#${f.id}: 殷实人家（wealth 2）必须带 fam_rich，别的人家不能带`);
  if ((f.wealth === 0) !== tr.includes("fam_poor")) errors.push(`families#${f.id}: 清贫人家（wealth 0）必须带 fam_poor，别的人家不能带`);
  // 家境的难度（docs/MEANS.md 第八节）：每档一个起手的标记
  if ((f.wealth === 0) !== tr.includes("send_home")) errors.push(`families#${f.id}: 清贫人家带 send_home（工钱寄一截回家），别的人家不带`);
  if ((f.wealth === 1) !== tr.includes("fam_nest")) errors.push(`families#${f.id}: 小康人家带 fam_nest（爸妈攒的那笔钱），别的人家不带`);
  const exps = tr.filter((t) => t.startsWith("exp_"));
  if (f.wealth === 2 ? exps.length !== 1 || !["exp_book", "exp_pull", "exp_abroad", "exp_art"].includes(exps[0]) : exps.length) errors.push(`families#${f.id}: 殷实人家带一个 exp_book / exp_pull / exp_abroad / exp_art（爸妈心里那条路），别的人家不带`);
  checkKeys(`families#${f.id}`, f, FAMILY_KEYS);
  checkDeltas(`families#${f.id}.bonus`, f.bonus, STAT_KEYS);
  return { id: f.id, name: f.name, tier: f.tier, wealth: f.wealth, weight: f.weight ?? 1, money: f.money ?? 0, desc: f.desc ?? "", bonus: f.bonus ?? {}, traits: f.traits ?? [] };
});
const talents = load("talents.yaml").map((t) => {
  checkDeltas(`talents#${t.id}.bonus`, t.bonus, STAT_KEYS);
  checkKeys(`talents#${t.id}`, t, TALENT_KEYS);
  // 藏着的天赋：unlock 是一个标记，这条人生线上有人带过它，往后才抽得到
  if (t.unlock != null) {
    if (typeof t.unlock !== "string") errors.push(`talents#${t.id}.unlock: 必须是一个标记`);
    else consumed.push([`talents#${t.id}.unlock`, t.unlock]);
  }
  return { id: t.id, name: t.name, weight: t.weight ?? 1, desc: t.desc ?? "", bonus: t.bonus ?? {}, flags: t.flags ?? [], unlock: t.unlock ?? null };
});
if (talents.filter((t) => !t.unlock).length === 0) errors.push("talents.yaml: 至少要有一种不用解开的天赋（头一世要抽得到）");
if (families.length < 2) errors.push("families.yaml 至少需要两户人家");
for (const f of families) for (const x of f.traits) produced.add(x);
for (const x of talents) for (const f of x.flags) produced.add(f);

// ---------- 结局 ----------
const endingsRaw = load("endings.yaml");
const endings = { pair: [], lives: [] };
for (const [part, keys] of [["pair", PAIR_REQ_KEYS], ["lives", LIFE_REQ_KEYS]]) {
  const list = endingsRaw?.[part] ?? [];
  const ids = new Set();
  if (list.length === 0) errors.push(`endings.yaml: ${part} 至少要有一条`);
  for (const e of list) {
    const at = `endings.${part}#${e.id ?? "?"}`;
    if (!e.id || !e.title || !e.text) errors.push(`${at}: 需要 id / title / text`);
    checkKeys(at, e, ENDING_KEYS);
    if (ids.has(e.id)) errors.push(`${at}: id 重复`);
    ids.add(e.id);
    checkRequires(at, e.requires, keys);
    // 两个人不住一处时换成的那一份（客户端 world/near.gd）
    if (e.apart !== undefined) {
      if (part !== "pair") errors.push(`${at}.apart: 只有两个人的结局才写`);
      checkKeys(`${at}.apart`, e.apart, ["title", "text"]);
      if (typeof e.apart?.text !== "string") errors.push(`${at}.apart: 至少要有 text`);
    }
    endings[part].push({ id: e.id, title: e.title, text: e.text, requires: e.requires ?? {}, ...(e.apart ? { apart: e.apart } : {}) });
  }
  const last = list.at(-1);
  if (last && Object.keys(last.requires ?? {}).length > 0) errors.push(`endings.${part}: 最后一条是兜底结局，不能有 requires`);
}

// ---------- 数值规则 ----------
const rules = load("rules.yaml");
{
  const need = {
    roll: ["budget", "wealthAdjust", "statMin", "statMax", "rerolls"],
    growth: ["eventScale", "actionScale", "room", "floor", "bornWeight", "plasticity", "plainBonus", "turnWeight"],
    aging: ["body", "mind", "activeFactor"],
    daily: ["bodyEnergy", "charmTogether", "luckFate", "slotUse", "needsUse", "wageFlags", "wageFlagsFrom", "earlyBed"],
    check: ["base", "perPoint", "luck", "min", "max", "help"],
    lifespan: ["base", "spread", "body", "moodMid", "moodStep", "moodMin", "moodMax", "bondClose", "bond", "widowClose", "widow", "min", "max", "flags"],
    bond: ["closeSoft", "closeFloor", "closeScale", "syncSoft", "syncFloor", "syncSteady", "syncSteadyFrom", "syncSteadyFull", "slotTogether", "closeWeight", "drift", "driftDistance", "driftFloor", "pullFrom", "pullFull", "pullMoney", "pullMoneyClose", "reunion"],
    family: ["names", "start", "inherit", "noise", "room", "selfGrow", "sameAge"],
    legacy: ["pastKept", "heirloomOffer", "houseMax", "houseMoney", "lateEarly", "lateAfter", "lateRoom", "linkedDrift", "linkedMood", "oldSoul", "oldSoulCharm"],
  };
  // 可以不写的：bond.pullMoneyBy（塞钱的上限按塞的那个人的家境，docs/MEANS.md 第九节）、locks（锁上那句按标记换）
  // daily.flagDuty：带着某个标记的人日程跟着变（server/src/outside.ts），点位等地图读完再查
  const optional = { bond: ["pullMoneyBy"], daily: ["flagDuty"], growth: ["chosenWeight", "truant", "learnFloor", "top"] };
  checkKeys("rules", rules, [...Object.keys(need), "locks"]);
  for (const [sec, keys] of Object.entries(need)) {
    if (!rules?.[sec]) { errors.push(`rules.yaml: 缺少 ${sec}`); continue; }
    checkKeys(`rules.${sec}`, rules[sec], [...keys, ...(optional[sec] ?? [])]);
    for (const k of keys) if (rules[sec][k] === undefined) errors.push(`rules.yaml: 缺少 ${sec}.${k}`);
  }
  {
    // room、turnWeight 可以是一个数或者按阶段写；按阶段写就五个阶段都要有，漏一个成长会算成 NaN
    const STAGES = ["childhood", "teen", "young", "middle", "old"];
    for (const k of ["room", "turnWeight"]) {
      const v = rules?.growth?.[k];
      if (v === undefined || typeof v === "number") continue;
      if (typeof v !== "object" || STAGES.some((st) => typeof v[st] !== "number" || !(v[st] > 0))) errors.push(`rules.yaml: growth.${k} 要么写一个数，要么五个阶段（${STAGES.join(" / ")}）都写正数`);
    }
  }
  // growth.top：越到顶越难长（server/src/growth.ts → growthTop）。from 在 5~10 之间（再低童年的三道关就跟着变了），floor 在 0~1 之间
  {
    const t = rules?.growth?.top;
    if (t !== undefined && !(t && typeof t.from === "number" && t.from >= 5 && t.from < 10 && typeof t.floor === "number" && t.floor > 0 && t.floor <= 1 && (t.pow === undefined || (typeof t.pow === "number" && t.pow >= 1 && t.pow <= 4)) && Object.keys(t).every((k) => ["from", "floor", "pow"].includes(k)))) errors.push("rules.yaml: growth.top 要写 { from: 5~10, floor: 0~1, pow: 1~4（可以不写） }");
  }
  // growth.chosenWeight：自己挑的事在这几岁再乘 x（server/src/growth.ts → growthChosenWeight）。几段不能叠，x 在 1~3 之间（太大关口就只看谁肯熬）
  {
    const cw = rules?.growth?.chosenWeight;
    if (cw !== undefined) {
      if (!Array.isArray(cw) || cw.some((b) => !b || typeof b.from !== "number" || typeof b.to !== "number" || b.from > b.to || typeof b.x !== "number" || !(b.x >= 1 && b.x <= 3)))
        errors.push("rules.yaml: growth.chosenWeight 是一串 { from, to, x }：from ≤ to 是岁数，x 在 1 到 3 之间");
      else for (let i = 0; i < cw.length; i++) for (let j = i + 1; j < cw.length; j++) if (cw[i].from <= cw[j].to && cw[j].from <= cw[i].to) errors.push(`rules.yaml: growth.chosenWeight 第 ${i + 1} 段和第 ${j + 1} 段的岁数叠上了`);
    }
  }
  // growth.truant：逃了学那几段长的乘 x（0~1：逃了学只会长得少，不倒扣），没去报到的心情掉 mood（≤ 0），ages 是 [从, 到] 岁（server/src/world.ts → worldTruant）
  {
    const tr = rules?.growth?.truant;
    if (tr !== undefined && !(tr && Array.isArray(tr.ages) && tr.ages.length === 2 && tr.ages.every((a) => typeof a === "number") && tr.ages[0] <= tr.ages[1]
      && typeof tr.x === "number" && tr.x >= 0 && tr.x <= 1 && typeof tr.mood === "number" && tr.mood <= 0 && tr.mood >= -30
      && (tr.notFlags === undefined || (Array.isArray(tr.notFlags) && tr.notFlags.every((f) => typeof f === "string")))))
      errors.push("rules.yaml: growth.truant 是 { ages: [从, 到], x: 0~1, mood: -30~0, notFlags: [标记…] }：逃了学那几段长的乘 x，没去报到的心情掉 mood");
  }
  if (rules?.daily && rules.daily.earlyBed !== undefined) {
    const eb = rules.daily.earlyBed;
    if (!(eb && Number.isInteger(eb.from) && eb.from >= 0 && Number.isInteger(eb.before) && eb.before >= 390 && eb.before <= 1320 && typeof eb.energy === "number" && eb.energy >= 65 && eb.energy <= 90)) errors.push("rules.yaml: daily.earlyBed 应为 { from: 几岁起, before: 一天里的第几分钟（390~1320）, energy: 65 到 90 }");
  }
  if (rules?.daily && rules.daily.needsUse !== undefined && !(typeof rules.daily.needsUse === "number" && rules.daily.needsUse >= 0 && rules.daily.needsUse <= 1)) errors.push("rules.yaml: daily.needsUse 是一段里多做的那几遍按几成算需求，要在 0 到 1 之间");
  if (rules?.daily && !(typeof rules.daily.slotUse === "number" && rules.daily.slotUse > 0 && rules.daily.slotUse <= 1)) errors.push("rules.yaml: daily.slotUse 是一段里真花在那件事上的一份，要在 0 到 1 之间");
  if (rules?.bond && (typeof rules.bond.syncSteady !== "number" || rules.bond.syncSteady < 0 || rules.bond.syncSteady > 1)) errors.push("rules.yaml: bond.syncSteady 是默契替考场托住的那一份，要在 0 到 1 之间");
  if (rules?.bond && (rules.bond.syncSteadyFull !== undefined || rules.bond.syncSteadyFrom !== undefined) && !(typeof rules.bond.syncSteadyFull === "number" && typeof rules.bond.syncSteadyFrom === "number" && rules.bond.syncSteadyFull > rules.bond.syncSteadyFrom && rules.bond.syncSteadyFrom >= 0 && rules.bond.syncSteadyFull <= 100)) errors.push("rules.yaml: bond.syncSteadyFrom / syncSteadyFull 是默契从几开始托、到几托满，两个要一起写（只写一个引擎会退回默契 / 100 的老算法），并且 0 ≤ From < Full ≤ 100");
  // 拉一把（server/src/pull.ts）：看分的线最多拉几分（属性口径，0.6 = 6 分）、要钱的线最多塞几块。拉太多关口就不用冲了
  if (rules?.bond && !(typeof rules.bond.pullFrom === "number" && typeof rules.bond.pullFull === "number" && rules.bond.pullFrom >= 0 && rules.bond.pullFrom <= rules.bond.pullFull && rules.bond.pullFull <= 1)) errors.push("rules.yaml: bond.pullFrom / pullFull 是关口上默契最低和最高时能拉对门几分（属性口径），要 0 ≤ pullFrom ≤ pullFull ≤ 1");
  if (rules?.bond && !(typeof rules.bond.pullMoney === "number" && rules.bond.pullMoney >= 0 && rules.bond.pullMoney <= 80 && typeof rules.bond.pullMoneyClose === "number" && rules.bond.pullMoneyClose > 0 && rules.bond.pullMoneyClose <= 100)) errors.push("rules.yaml: bond.pullMoney 是关口上最多替对门垫几块（0~80），pullMoneyClose 是亲近到几垫满（1~100）");
  if (rules?.bond?.pullMoneyBy !== undefined && !(Array.isArray(rules.bond.pullMoneyBy) && rules.bond.pullMoneyBy.length === 3 && rules.bond.pullMoneyBy.every((x) => typeof x === "number" && x >= 0 && x <= 80))) errors.push("rules.yaml: bond.pullMoneyBy 是清贫 / 小康 / 殷实三档人家最多替对门塞几块（三个 0~80 的数）");
  if (rules?.bond) checkDeltas("rules.bond.reunion", rules.bond.reunion, BOND_KEYS);
  // 工钱的倍数：升了级的往上乘（1~2），清贫人家寄回家的、背着助学贷款的往下乘（docs/MEANS.md 第九节），不低于一半
  for (const [f, mul] of Object.entries(rules?.daily?.wageFlags ?? {})) {
    consumed.push(["rules.daily.wageFlags", f]);
    if (typeof mul !== "number" || mul < 0.5 || mul > 2) errors.push(`rules.yaml: daily.wageFlags.${f} 是工钱的倍数，要在 0.5 到 2 之间`);
  }
  const wff = rules?.daily?.wageFlagsFrom;
  if (wff !== undefined && !(Number.isInteger(wff) && wff >= 0 && wff <= 45)) errors.push("rules.yaml: daily.wageFlagsFrom 是几岁起工钱才乘 wageFlags（0~45 的整数）");
  for (const [f, t] of Object.entries(rules?.locks ?? {})) {
    consumed.push(["rules.locks", f]);
    if (typeof t !== "string" || !t || [...t].length > 12) errors.push(`rules.yaml: locks.${f} 是锁上的那句话，不超过 12 个字`);
  }
  // 关口上走的路折成的寿数：标记拼错了要报（没有任何选项打这个标记）
  for (const [f, years] of Object.entries(rules?.lifespan?.flags ?? {})) {
    consumed.push(["rules.lifespan.flags", f]);
    if (typeof years !== "number" || Math.abs(years) > 4) errors.push(`rules.yaml: lifespan.flags.${f} 必须是数字，而且一条路最多折 4 年`);
  }
  for (const st of STAGES) {
    for (const k of STAT_KEYS) if (typeof rules?.growth?.plasticity?.[st]?.[k] !== "number") errors.push(`rules.yaml: growth.plasticity.${st}.${k} 必须是数字`);
    if (typeof rules?.bond?.drift?.[st] !== "number") errors.push(`rules.yaml: bond.drift.${st} 必须是数字`);
    if (rules?.bond?.closeWeight !== undefined && !(rules.bond.closeWeight[st] > 0)) errors.push(`rules.yaml: bond.closeWeight.${st} 必须是正数`);
  }
  {
    // 成家和下一代（server/src/family.ts）
    const fm = rules?.family ?? {};
    if (!(Array.isArray(fm.names) && fm.names.length >= 4 && fm.names.every((n) => typeof n === "string" && [...n].length <= 3))) errors.push("rules.yaml: family.names 至少四个小名，每个不超过三个字");
    for (const sec of ["start", "selfGrow"]) {
      checkDeltas(`rules.family.${sec}`, fm[sec], ["body", "mind", "charm"]);
      for (const k of ["body", "mind", "charm"]) if (typeof fm[sec]?.[k] !== "number" || fm[sec][k] < 0) errors.push(`rules.yaml: family.${sec}.${k} 必须是不小于 0 的数`);
    }
    for (const k of ["inherit", "noise"]) if (typeof fm[k] !== "number" || fm[k] < 0 || fm[k] > 1) errors.push(`rules.yaml: family.${k} 要在 0 到 1 之间`);
    if (!(fm.room > 0)) errors.push("rules.yaml: family.room 必须是正数");
    if (!(Number.isInteger(fm.sameAge) && fm.sameAge >= 1)) errors.push("rules.yaml: family.sameAge 是正整数（差不到几岁算同岁）");
  }
  if (rules?.roll && rules.roll.wealthAdjust?.length !== 3) errors.push("rules.yaml: roll.wealthAdjust 需要三个数（清贫 / 小康 / 殷实）");
  // 投胎的点数要分得下去：每种人家 × 天赋，按单项算。
  // 一项的底子在 [max(statMin, −加成), min(statMax, 10 − 加成)] 里（加完以后还得在 0~10），
  // 四项的下限加起来不能超过预算，上限加起来不能不够预算。和 server/src/sim.ts → lifeRollOnce 是同一套算法
  if (rules?.roll) {
    const { budget, wealthAdjust, statMin, statMax } = rules.roll;
    for (const f of families) for (const t of talents) {
      const target = budget + wealthAdjust[f.wealth];
      let least = 0, most = 0;
      for (const k of STAT_KEYS) {
        const bonus = (f.bonus?.[k] ?? 0) + (t.bonus?.[k] ?? 0);
        const lo = Math.max(statMin, -bonus);
        const hi = Math.min(statMax, 10 - bonus);
        if (hi < lo) errors.push(`rules.yaml: ${f.id} + ${t.id} 的 ${k} 加成 ${bonus} 太大，放不进 0~10`);
        least += lo + bonus;
        most += Math.max(lo, hi) + bonus;
      }
      if (target < least || target > most) errors.push(`rules.yaml: ${f.id} + ${t.id} 的合计应该是 ${target}，但四项加起来只能在 ${least}~${most} 之间，分不下去`);
    }
  }
}

// ---------- 检定 ----------
const CHECK_KEYS = ["event", "option", "stat", "dc", "pass", "fail"];
const checks = [];
{
  const byId = new Map(events.map((e) => [e.id, e]));
  const seenCheck = new Set();
  for (const ck of load("checks.yaml") ?? []) {
    const at = `checks#${ck.event}.${ck.option}`;
    checkKeys(at, ck, CHECK_KEYS);
    checkKeys(`${at}.fail`, ck.fail, ["text", "self", "flags"]);
    const ev = byId.get(ck.event);
    if (!ev) { errors.push(`${at}: 没有这个事件`); continue; }
    if (!ev.options.some((o) => o.id === ck.option)) errors.push(`${at}: 事件没有这个选项`);
    if (seenCheck.has(at)) errors.push(`${at}: 重复登记`);
    seenCheck.add(at);
    if (!STAT_KEYS.includes(ck.stat)) errors.push(`${at}: stat 必须是 ${STAT_KEYS.join(" / ")}`);
    if (typeof ck.dc !== "number") errors.push(`${at}: dc 必须是数字`);
    if (!ck.pass || !ck.fail?.text) errors.push(`${at}: 需要 pass 和 fail.text`);
    checkDeltas(`${at}.fail.self`, ck.fail?.self, SELF_KEYS);
    for (const f of ck.fail?.flags ?? []) produced.add(f);
    checks.push({ event: ck.event, option: ck.option, stat: ck.stat, dc: ck.dc, pass: ck.pass ?? "", fail: { text: ck.fail?.text ?? "", self: ck.fail?.self ?? null, flags: ck.fail?.flags ?? null } });
  }
}

// ---------- 下文（content/after/*.yaml，docs/AFTER.md）----------
// 自己那件事（solo）选了以后发生了什么：{ 事件 id: { 选项 id: 一句话 } }，编进选项的 after，结算时写进日志的 text。
// 和检定表一样单独放：不和写事件的人抢同一份 YAML。挂了检定的选项读检定的 pass / fail，这里不许再写。
const AFTER_MAX = 30;
const afterCover = Object.fromEntries(STAGES.map((st) => [st, { have: 0, need: 0 }]));
{
  const byId = new Map(events.map((e) => [e.id, e]));
  const checked = new Set(checks.map((ck) => `${ck.event}.${ck.option}`));
  const afterDir = join(root, "content", "after");
  const seenAfter = new Set();
  for (const file of readdirSync(afterDir).filter((f) => f.endsWith(".yaml")).sort()) {
    for (const [eid, opts] of Object.entries(parse(readFileSync(join(afterDir, file), "utf8")) ?? {})) {
      const at = `after/${file}#${eid}`;
      const ev = byId.get(eid);
      if (!ev) { errors.push(`${at}: 没有这个事件`); continue; }
      if (ev.kind !== "solo") { errors.push(`${at}: 只有自己那件事（solo）写下文；默契事件写共鸣和错位，关口有揭晓`); continue; }
      if (seenAfter.has(eid)) errors.push(`${at}: 这件事的下文写了两处`);
      seenAfter.add(eid);
      if (!opts || typeof opts !== "object" || Array.isArray(opts)) { errors.push(`${at}: 是 { 选项 id: 一句话 }`); continue; }
      for (const [oid, text] of Object.entries(opts)) {
        const o = ev.options.find((x) => x.id === oid);
        if (!o) { errors.push(`${at}.${oid}: 事件没有这个选项`); continue; }
        if (checked.has(`${eid}.${oid}`)) { errors.push(`${at}.${oid}: 这一项挂了检定，下文在 checks.yaml 的 pass / fail 里`); continue; }
        if (typeof text !== "string" || !text.trim()) { errors.push(`${at}.${oid}: 要一句话`); continue; }
        if ([...text].length > AFTER_MAX) errors.push(`${at}.${oid}: 下文不超过 ${AFTER_MAX} 个字（现在 ${[...text].length}）`);
        if (text.trim() === o.text.trim()) errors.push(`${at}.${oid}: 下文不能照抄选项`);
        o.after = text.trim();
      }
    }
  }
  for (const ev of events) {
    if (ev.kind !== "solo") continue;
    for (const o of ev.options) {
      if (checked.has(`${ev.id}.${o.id}`)) continue;
      afterCover[ev.stage].need++;
      if (o.after) afterCover[ev.stage].have++;
    }
  }
}

// ---------- 没告诉 TA 的事（secrets.yaml，server/src/secret.ts）----------
const secrets = (load("secrets.yaml") ?? []).map((x) => {
  const at = `secrets#${x.id ?? "?"}`;
  checkKeys(at, x, ["id", "events", "options", "line", "knew", "told"]);
  if (!x.id || !Array.isArray(x.events) || !x.events.length || !Array.isArray(x.options) || !x.options.length) errors.push(`${at}: 需要 id / events / options`);
  for (const eid of x.events ?? []) {
    const ev = events.find((e) => e.id === eid);
    if (!ev || ev.kind !== "solo") { errors.push(`${at}: 没有叫「${eid}」的各自的事（solo）`); continue; }
    if (!ev.options.some((y) => x.options?.includes(y.id))) errors.push(`${at}: ${eid} 里没有要瞒的那几项`);
  }
  for (const o of x.options ?? []) if (!events.some((e) => x.events?.includes(e.id) && e.options.some((y) => y.id === o))) errors.push(`${at}: 这几件事都没有选项「${o}」`);
  if (typeof x.line !== "string" || !x.line.includes("{name}") || [...x.line].length > 44) errors.push(`${at}.line: 一句话，写上 {name}（瞒着的那个人），不超过 44 个字`);
  for (const k of ["knew", "told"]) if (x[k] !== undefined) consumed.push([`${at}.${k}`, x[k]]);
  return { id: x.id, events: x.events ?? [], options: x.options ?? [], line: x.line ?? "", ...(x.knew ? { knew: x.knew } : {}), ...(x.told ? { told: x.told } : {}) };
});
if (new Set(secrets.map((x) => x.id)).size !== secrets.length) errors.push("secrets.yaml: id 重复");

// ---------- 传承：老物件 ----------
const heirlooms = (load("heirlooms.yaml") ?? []).map((h) => {
  const at = `heirlooms#${h.id ?? "?"}`;
  checkKeys(at, h, HEIRLOOM_KEYS);
  if (!h.id || !h.name || !h.desc) errors.push(`${at}: 需要 id / name / desc`);
  checkRequires(at, h.from, HEIRLOOM_REQ_KEYS);
  checkDeltas(`${at}.bonus`, h.bonus, STAT_KEYS);
  const sum = Object.values(h.bonus ?? {}).reduce((a, b) => a + b, 0);
  if (sum > HEIRLOOM_MAX_BONUS || Object.values(h.bonus ?? {}).some((v) => v < 0)) errors.push(`${at}: bonus 合计不能超过 ${HEIRLOOM_MAX_BONUS}，也不能是负的`);
  if ((h.money ?? 0) < 0 || (h.money ?? 0) > LEGACY_MAX_MONEY) errors.push(`${at}: money 要在 0~${LEGACY_MAX_MONEY} 之间`);
  for (const f of h.flags ?? []) produced.add(f);
  return { id: h.id, name: h.name, desc: h.desc, from: h.from ?? {}, bonus: h.bonus ?? {}, money: h.money ?? 0, close: h.close ?? 0, flags: h.flags ?? [], hint: h.hint };
});
// 老物件会变：carried 要指着一件真有的；变来的那件要写 hint（住户本里写在上一件底下），不是变来的不写
for (const h of heirlooms) {
  const at = `heirlooms#${h.id}`;
  const from = h.from.carried;
  if (from !== undefined && !heirlooms.some((x) => x.id === from)) errors.push(`${at}.from.carried: 没有老物件 "${from}"`);
  if (from === h.id) errors.push(`${at}.from.carried: 不能是它自己`);
  if ((from !== undefined) !== (h.hint !== undefined)) errors.push(`${at}: from.carried 和 hint 要一起写（变来的那件才有那一句）`);
  if (h.hint !== undefined && [...String(h.hint)].length > 20) errors.push(`${at}.hint: 超过 20 字`);
  if (h.hint !== undefined) h.hint = String(h.hint);
  else delete h.hint;
}
if (heirlooms.length === 0 || Object.keys(heirlooms.at(-1).from).length > 0) errors.push("heirlooms.yaml: 最后一件是兜底，不能有 from 条件（每个人都得留下点什么）");
if (new Set(heirlooms.map((h) => h.id)).size !== heirlooms.length) errors.push("heirlooms.yaml: id 重复");
{
  const lg = rules.legacy ?? {};
  const most = (lg.houseMoney ?? 0) * (lg.houseMax ?? 0) + Math.max(0, ...heirlooms.map((h) => h.money));
  if (most > LEGACY_MAX_MONEY) errors.push(`传承：家业（${lg.houseMoney} × ${lg.houseMax}）加上最值钱的老物件，开局一共能多 ${most} 块，超过了 ${LEGACY_MAX_MONEY} 块`);
}
for (const f of LEGACY_ENGINE_FLAGS) if (!produced.has(f)) errors.push(`传承：没有任何选项会打上标记 "${f}"（规则代码按这个名字读它，见 server/src/legacy.ts）`);
for (const f of LEGACY_TALENT_FLAGS) if (!produced.has(f)) errors.push(`传承：没有任何天赋带标记 "${f}"（藏着的天赋的效果按这个名字给，见 server/src/legacy.ts）`);

// ---------- 传承：街坊记住的事 ----------
const remembered = (load("remembered.yaml") ?? []).map((a) => {
  const at = `remembered#${a.id ?? "?"}`;
  checkKeys(at, a, REMEMBERED_KEYS);
  const who = a.who ?? "pair";
  if (!["pair", "each", "both"].includes(who)) errors.push(`${at}: who 必须是 pair / each / both`);
  checkRequires(at, a.requires, who === "pair" ? REMEMBERED_PAIR_KEYS : REMEMBERED_PERSON_KEYS);
  const count = (t) => [...String(t ?? "")].length;
  if (!a.id || !a.title || !a.desc) errors.push(`${at}: 需要 id / title / desc`);
  if (count(a.title) > 7) errors.push(`${at}.title: ${count(a.title)} 字，超过 7 字`);
  if (count(a.desc) > 32) errors.push(`${at}.desc: ${count(a.desc)} 字，超过 32 字`);
  if (Object.keys(a.requires ?? {}).length === 0) errors.push(`${at}: 需要 requires（白给的不叫记住）`);
  return { id: a.id, title: a.title, desc: a.desc, who, requires: a.requires ?? {} };
});
if (new Set(remembered.map((a) => a.id)).size !== remembered.length) errors.push("remembered.yaml: id 重复");
if (remembered.length > REMEMBERED_MAX) errors.push(`remembered.yaml: ${remembered.length} 条，超过 ${REMEMBERED_MAX} 条（要的是十几条记得住的事，不是一张清单）`);

// ---------- 地图 ----------
for (const f of PENDING_FLAGS) produced.add(f);
for (const f of FAMILY_DERIVED_FLAGS.concat(KNOCK_DERIVED_FLAGS)) produced.add(f);
for (const f of STORY_MISSED_FLAGS) produced.add(f);
for (const ch of story.chapters) if (!ch.must) for (const e of story.events) if (e.chapter === story.chapters.indexOf(ch) + 1) produced.add(`sm_${e.chapter}_${e.beat}`);
// ---------- 家里的东西（home.yaml）：一样东西哪一年进这户人家的门（规则在 server/src/home.ts，说明见 docs/HOME.md） ----------
const home = { items: [] };
{
  let raw = {};
  try { raw = load("home.yaml") ?? {}; } catch (e) { errors.push(`home.yaml: 读不了（${e.message}）`); }
  checkKeys("home.yaml", raw, ["items"]);
  const famIds = new Set(families.map((f) => f.id));
  const seenItem = new Set();
  const year = (y) => Number.isInteger(y) && y >= 1900 && y <= 2100;
  const text = (where, t, max) => {
    if (!t || typeof t !== "string") errors.push(`${where}: 缺少文字`);
    else if ([...t].length > max) errors.push(`${where}: ${[...t].length} 字，超过 ${max} 字（${t}）`);
  };
  for (const [i, it] of (raw.items ?? []).entries()) {
    const at = `home.items#${it.id ?? i}`;
    checkKeys(at, it, ["id", "name", "arrive", "gone", "text", "buy"]);
    if (!/^[a-z]+$/.test(it.id ?? "")) errors.push(`${at}: id 只用小写字母（标记是 hm_<id>）`);
    if (seenItem.has(it.id)) errors.push(`${at}: id 重复`);
    seenItem.add(it.id);
    text(`${at}.name`, it.name, 5);
    text(`${at}.text`, it.text, 30);
    const arrive = it.arrive ?? {};
    for (const [k, y] of Object.entries(arrive)) {
      if (!["rich", "mid", "poor"].includes(k) && !famIds.has(k)) errors.push(`${at}.arrive.${k}: 只能是 rich / mid / poor 或者 families.yaml 里的人家 id`);
      if (!year(y)) errors.push(`${at}.arrive.${k}: 年份要是 1900~2100 的整数`);
    }
    if (!Object.keys(arrive).length && !it.buy) errors.push(`${at}: 哪户人家都不会有（没写 arrive，也买不到）`);
    // 殷实不晚于小康、小康不晚于清贫：年份写反了多半是笔误
    const tierYears = ["rich", "mid", "poor"].map((k) => arrive[k] ?? Infinity);
    if (tierYears[0] > tierYears[1] || tierYears[1] > tierYears[2]) errors.push(`${at}.arrive: 殷实 ≤ 小康 ≤ 清贫（${tierYears.join(" / ")}）`);
    if (it.gone !== undefined && (!year(it.gone) || it.gone <= Math.min(...Object.values(arrive), it.buy?.from ?? Infinity))) errors.push(`${at}.gone: 要比最早进门的那一年晚`);
    if (it.buy !== undefined) {
      checkKeys(`${at}.buy`, it.buy, ["price", "from", "minAge"]);
      if (!(it.buy.price > 0 && it.buy.price <= 100)) errors.push(`${at}.buy.price: 1~100 块`);
      if (!year(it.buy.from)) errors.push(`${at}.buy.from: 年份`);
      if (it.gone !== undefined && it.buy.from >= it.gone) errors.push(`${at}.buy.from: 收起来以前才有卖的`);
      if (it.buy.minAge !== undefined && !(Number.isInteger(it.buy.minAge) && it.buy.minAge >= 3)) errors.push(`${at}.buy.minAge: 三岁以上的整数`);
    }
    produced.add(`hm_${it.id}`);
    home.items.push({
      id: it.id, name: it.name, arrive, gone: it.gone ?? null, text: it.text ?? "",
      ...(it.buy ? { buy: { price: it.buy.price, from: it.buy.from, minAge: it.buy.minAge ?? 3 } } : {}),
    });
  }
}
const homeItem = new Map(home.items.map((it) => [it.id, it]));
// ---------- 攒家（nest.yaml，规则在 server/src/nest.ts，说明见 docs/HOME.md 第七节）：爱好的 id、图的 id 等读完了再对（文件末尾 nestCheck） ----------
const nestRaw = load("nest.yaml") ?? {};
const nest = { items: [], rooms: nestRaw.rooms ?? {}, ranks: nestRaw.ranks ?? [], gift: nestRaw.gift ?? [], chip: nestRaw.chip ?? "", kept: nestRaw.kept ?? {}, asks: nestRaw.asks ?? [] };
{
  const len = (t) => [...String(t ?? "")].length, num = (v, lo, hi) => typeof v === "number" && v >= lo && v <= hi, ids = new Set();
  checkKeys("nest.yaml", nestRaw, ["items", "rooms", "ranks", "gift", "chip", "kept", "asks"]);
  for (const it of nestRaw.items ?? []) {
    const at = `nest.items#${it.id}`;
    checkKeys(at, it, ["id", "shop", "slot", "name", "price", "minAge", "from", "big", "keep", "carry", "nice", "x", "rest", "does", "text", "by", "house", "folk", "flag"]);
    if (!/^[a-z]+$/.test(it.id ?? "")) errors.push(`${at}: id 只用小写字母（标记是 nb_<id>）`);
    if (ids.has(it.id)) errors.push(`${at}: id 重复`);
    ids.add(it.id);
    if (!/^[a-z]+$/.test(it.slot ?? "")) errors.push(`${at}.slot: 小写字母`);
    for (const [k, max, must] of [["name", 6, true], ["does", 16, true], ["text", 30, true], ["by", 12, !!it.x]]) {
      if (!it[k]) { if (must) errors.push(`${at}.${k}: 缺少文字`); }
      else if (len(it[k]) > max) errors.push(`${at}.${k}: ${len(it[k])} 字，超过 ${max} 字（${it[k]}）`);
    }
    if (!["book", "music", "art", "sport", "live", "cozy", "house", "folk"].includes(it.shop)) errors.push(`${at}.shop: book / music / art / sport / live / cozy / house / folk`);
    if ((it.shop === "folk") !== !!it.folk || (it.folk && (it.price !== undefined || it.keep || it.big || it.slot !== `folk${it.folk}` || !new RegExp(`^fk_${it.folk}_`).test(it.flag ?? "")))) errors.push(`${at}: 街坊给的写 shop: folk、folk 是谁、slot: folk<谁>、flag: fk_<谁>_…，不写价`);
    if (it.folk) it.price = 0;
    if ((it.shop === "house") !== !!it.house || (it.house && (it.slot !== "house" || !nestRaw.rooms?.[it.house] || it.minAge < 30))) errors.push(`${at}: 房子要 shop、slot 都写 house，house 写 rooms 里有的图，三十岁起`);
    if (!it.folk && !num(it.price, 1, it.house ? 1000 : 200)) errors.push(`${at}.price: 1~200 块（房子 1000）`);
    if (!Number.isInteger(it.minAge) || it.minAge < 3) errors.push(`${at}.minAge: 三岁以上的整数`);
    if (it.from !== undefined && !(Number.isInteger(it.from) && it.from >= 1900 && it.from <= 2100)) errors.push(`${at}.from: 年份`);
    if (!num(it.nice, 0, 20)) errors.push(`${at}.nice: 0~20`);
    if (!it.x && !it.rest && !it.house) errors.push(`${at}: 一点用没有（x、rest 至少写一样）`);
    for (const [k, v] of Object.entries(it.x ?? {})) if (!num(v, 0.01, 0.2)) errors.push(`${at}.x.${k}: 0.01~0.2`);
    for (const [k, v] of Object.entries(it.rest ?? {})) {
      if (!["eat", "sit", "dawn"].includes(k)) errors.push(`${at}.rest.${k}: 只有 eat / sit / dawn`);
      for (const [n, d] of Object.entries(v)) if (!["hunger", "energy", "mood"].includes(n) || !num(d, 1, 30)) errors.push(`${at}.rest.${k}.${n}: hunger / energy / mood，1~30`);
    }
    if (it.keep && (it.big || it.house)) errors.push(`${at}.keep: 大件和房子传不下去（小屋子摆不开）`);
    produced.add(`nb_${it.id}`);
    nest.items.push(it);
  }
  for (const [sc, r] of Object.entries(nest.rooms)) {
    checkKeys(`nest.rooms.${sc}`, r, ["nice", "small", "base"]);
    for (const id of r.base ?? []) if (!ids.has(id)) errors.push(`nest.rooms.${sc}.base: 没有 "${id}" 这样东西`);
  }
  if (nest.ranks[0]?.at !== 0) errors.push("nest.ranks: 头一等从 0 分起");
  nest.ranks.forEach((r, i) => {
    checkKeys(`nest.ranks[${i}]`, r, ["at", "name", "text"]);
    if (i && !(r.at > nest.ranks[i - 1].at)) errors.push(`nest.ranks[${i}].at: 一等比一等高`);
    if (!r.name || len(r.name) > 6 || (i && (!r.text || len(r.text) > 40))) errors.push(`nest.ranks[${i}]: 名字 6 字、那一句 40 字以内`);
    if (i) produced.add(`nest_${i}`);
  });
  if (nest.gift.length < 2 || nest.gift.some((t) => !t.includes("{ta}") || !t.includes("{a}"))) errors.push("nest.gift: 至少两句，都带 {ta} 和 {a}");
  const askSeen = new Set();
  for (const a of nest.asks) {
    const at = `nest.asks#${a.id}`;
    checkKeys(at, a, ["id", "needs", "lacks", "rank", "ages", "duo", "text", "options"]);
    if (!/^nt_[a-z]+$/.test(a.id ?? "") || askSeen.has(a.id)) errors.push(`${at}: id 要写 nt_ 开头，不许重`);
    askSeen.add(a.id);
    for (const id of [...(a.needs ?? []), ...(a.lacks ? [a.lacks] : []), ...(a.options ?? []).flatMap((o) => [o.gets, o.sells].filter(Boolean))]) if (!ids.has(id)) errors.push(`${at}: 没有 "${id}" 这样东西`);
    if (!a.needs && !a.lacks && !a.rank) errors.push(`${at}: 和屋里的东西没关系（needs、lacks、rank 至少写一样）`);
    if (a.rank !== undefined && !nest.ranks[a.rank]) errors.push(`${at}.rank: 没有这一等`);
    if (!a.text || len(a.text) > 30) errors.push(`${at}.text: 三十字以内`);
    if ((a.options ?? []).length !== 2) errors.push(`${at}.options: 两样`);
    for (const o of a.options ?? []) {
      checkKeys(`${at}.options`, o, ["label", "text", "mood", "money", "spark", "xp", "close", "gets", "sells"]);
      if (!o.label || len(o.label) > 8 || !o.text || len(o.text) > 28) errors.push(`${at}.options「${o.label}」: 按钮八字、那一句二十八字以内`);
      if (!["mood", "money", "spark", "xp", "close", "gets", "sells"].some((k) => o[k])) errors.push(`${at}.options「${o.label}」: 得有点什么`);
      if (o.gets && a.lacks !== o.gets) errors.push(`${at}: gets 的那样要写进 lacks`);
      if (o.sells && !(a.needs ?? []).includes(o.sells)) errors.push(`${at}: sells 的那样要写进 needs`);
    }
  }
  for (const [k, must] of [["own", ["{a}", "{who}"]], ["gift", ["{a}", "{who}", "{ta}"]], ["again", ["{a}", "{who}"]]]) if (!nest.kept[k] || len(nest.kept[k]) > 50 || must.some((x) => !nest.kept[k].includes(x))) errors.push(`nest.kept.${k}: 带 ${must.join("、")}，50 字以内`);
  if (!nest.chip.includes("{ta}")) errors.push("nest.chip: 带 {ta}");
  for (const f of ["nest_gift", "nest_gifted", "nest_both", "nest_house", "nest_moved", "nest_kept", "nest_folk"]) produced.add(f); // server/src/nest.ts 打的
}
// ---------- 本事（skills.yaml，规则在 server/src/skill.ts，说明见 docs/SKILLS.md） ----------
// 学到手是标记 sk_<id>。lines 和年代大事一样编进关口选项的 eraLines（等关口读完，在年代那一节后面编）；
// 这里先把表读进来、查形状，行动的 learns 要认得出本事的 id
const SKILL_KEYS = ["id", "name", "learn", "can", "got", "times", "fee", "from", "exam", "lines"];
const skillsRaw = load("skills.yaml") ?? {};
checkKeys("skills.yaml", skillsRaw, ["many", "skills"]);
const tlen = (t) => [...String(t ?? "")].length;
const skills = {
  many: skillsRaw.many ?? 3,
  list: (skillsRaw.skills ?? []).map((k, i) => {
    const at = `skills#${k.id ?? i}`;
    checkKeys(at, k, SKILL_KEYS);
    if (!/^[a-z]+$/.test(k.id ?? "")) errors.push(`${at}: id 只用小写字母（标记是 sk_<id>）`);
    for (const [key, max] of [["name", 5], ["learn", 4], ["can", 7], ["got", 45]]) {
      if (!k[key] || typeof k[key] !== "string") errors.push(`${at}.${key}: 缺少文字`);
      else if (tlen(k[key]) > max) errors.push(`${at}.${key}: ${tlen(k[key])} 字，超过 ${max} 字（${k[key]}）`);
    }
    if (/\d{4}|[一二三四五六七八九〇零]{4}年/.test(String(k.got))) errors.push(`${at}.got: 不写年份`);
    if (!(Number.isInteger(k.times) && k.times >= 2 && k.times <= 12)) errors.push(`${at}.times: 2~12 的整数（上几回）`);
    if (k.fee !== undefined && !(typeof k.fee === "number" && k.fee >= 0 && k.fee <= 60)) errors.push(`${at}.fee: 0~60 块`);
    if (k.from !== undefined && !(Number.isInteger(k.from) && k.from >= 1900 && k.from <= 2100)) errors.push(`${at}.from: 年份`);
    let exam = null;
    if (k.exam !== undefined) {
      checkKeys(`${at}.exam`, k.exam, ["score", "dc", "fail"]);
      const sc = k.exam?.score ?? {};
      for (const sk of Object.keys(sc)) if (!["body", "mind", "charm"].includes(sk)) errors.push(`${at}.exam.score: 只考 body / mind / charm（不认识 "${sk}"）`);
      const sum = Object.values(sc).reduce((a, b) => a + b, 0);
      if (!Object.keys(sc).length || Math.abs(sum - 1) > 1e-6) errors.push(`${at}.exam.score: 权重加起来要是 1`);
      if (!(typeof k.exam?.dc === "number" && k.exam.dc >= 1 && k.exam.dc <= 10)) errors.push(`${at}.exam.dc: 1~10（和属性一个口径）`);
      if (!k.exam?.fail || tlen(k.exam.fail) > 6) errors.push(`${at}.exam.fail: 必填，不过 6 个字（没考过飘的字）`);
      exam = { score: sc, dc: k.exam?.dc, fail: k.exam?.fail };
    }
    produced.add(`sk_${k.id}`);
    return { id: k.id, name: k.name, learn: k.learn, can: k.can, got: k.got, times: k.times, fee: k.fee ?? 0, from: k.from ?? null, exam, lines: k.lines ?? {} };
  }),
};
if (new Set(skills.list.map((k) => k.id)).size !== skills.list.length) errors.push("skills.yaml: id 重复");
if (!(Number.isInteger(skills.many) && skills.many >= 2)) errors.push("skills.yaml: many 是学到手几样算「技多不压身」（2 以上的整数）");
produced.add("sk_many");
const skillById = new Map(skills.list.map((k) => [k.id, k]));
for (const [at, learn] of learnRefs) for (const [id, n] of Object.entries(learn)) {
  const k = skillById.get(id);
  if (!k) errors.push(`${at}: skills.yaml 里没有 "${id}"`);
  else if (!(Number.isInteger(n) && n >= 1 && n < k.times)) errors.push(`${at}.${id}: 写 1 ~ ${k.times - 1} 的整数（一件事不替人把一样本事学完，最后一回得自己去上）`);
}
const skillTaught = new Set();
// ---------- 人际圈子（circle.yaml，docs/CIRCLE.md）：门路 tie_* 和欠的人情 owe_* ----------
const circleRaw = load("circle.yaml") ?? {};
checkKeys("circle.yaml", circleRaw, ["ties", "owes"]);
const circle = {
  ties: (circleRaw.ties ?? []).map((t) => {
    checkKeys(`circle.ties#${t.id}`, t, ["id", "label", "walk", "fade"]);
    if (!/^tie_[a-z]+$/.test(t.id ?? "")) errors.push(`circle.ties#${t.id}: id 要 tie_ 开头`);
    if (!t.label || t.label.length > 12) errors.push(`circle.ties#${t.id}.label: 必填，不过 12 个字（认下那一刻飘的字）`);
    if (t.walk && t.walk.length > 6) errors.push(`circle.ties#${t.id}.walk: 不过 6 个字`);
    return { id: t.id, label: t.label, walk: t.walk ?? t.label, fade: t.fade ?? [] };
  }),
  owes: circleRaw.owes ?? [],
};
const circleTieIds = new Set(circle.ties.map((t) => t.id));
if (circleTieIds.size !== circle.ties.length) errors.push("circle.yaml: ties 的 id 重复");
for (const o of circle.owes) if (!/^owe_[a-z]+$/.test(o)) errors.push(`circle.owes: "${o}" 要 owe_ 开头`);
const map = load("map.yaml");
const actionIds = new Set(map.actions.map((a) => a.id));
checkKeys("map", map, MAP_KEYS);
for (const id of ENGINE_ACTIONS) if (!actionIds.has(id)) errors.push(`map.actions: 缺少行动 "${id}"（规则代码按这个名字找它，见 server/src/world.ts）`);
for (const f of ENGINE_FLAGS) if (!produced.has(f)) errors.push(`talents: 没有任何天赋带标记 "${f}"（规则代码按这个名字给天赋效果，见 server/src/sim.ts、world.ts）`);
for (const f of FAMILY_ENGINE_FLAGS) if (!produced.has(f)) errors.push(`成家：没有任何选项会打上标记 "${f}"（拿到它服务器就生一个孩子，见 server/src/family.ts）`);
// ---------- 爱好（pursuits/*.yaml，规则在 server/src/pursuit.ts、free.ts，说明见 docs/PURSUITS.md） ----------
// 一条线一个文件，只写内容。点位、行动要等地图读完才查得了，先记在 pursuitSpots 里
const PURSUIT_PARTS = ["aims", "pair", "work", "home", "folk"];
const PURSUIT_KEYS = ["id", "name", "ages", "requires", "counts", "ranks", "ways", "lines", "gives"];
const PURSUIT_WAY_KEYS = ["id", "name", "lv", "spots", "anywhere", "like", "requires", "lock", "who", "near", "stats", "needs", "money", "xp", "says", "makes"];
const PURSUIT_MAKE_KEYS = ["id", "title", "text", "steps", "rounds", "lv", "requires", "with", "money", "feat", "again", "flags", "tag", "keep", "also", "nth", "after", "vary", "titles", "ink"];
const inkChars = new Set(readFileSync(join(root, "client", "art", "ink", "chars.txt"), "utf8"));
const INK_ON = ["trace", "tie", "couplet", "fu", "fan", "scroll", "board", "water"];
const PURSUIT_REQ_KEYS = ["minAge", "maxAge", "flags", "notFlags"];
const PURSUIT_ANCHORS = { "@desk": /(^|_)desk(_|$)/, "@corner": /(^|_)corner(_|$)/, "@stove": /^((compound|tongzi|villa|yard)_)?table_(mei|qing)$|^(nook|rent|tongzi)_stove$|^new_table$/ }; // 各家的书桌、放大件的那个角、做饭的地方
const pursuitRaw = load("pursuits/common.yaml") ?? {};
const PURSUIT_LINES = (pursuitRaw.lines ?? []).map((l) => l.id); // 按钮页照这个先后摆，一条线一个同名的文件
const pursuits = { ...pursuitRaw, asks: load("pursuits/asks.yaml") ?? [], aims: load("pursuits/aims.yaml") ?? {}, pair: load("pursuits/pair.yaml") ?? {}, roam: load("pursuits/roam.yaml") ?? {}, master: load("pursuits/master.yaml") ?? {}, list: [] };
const pursuitSpots = []; // [在哪儿写的, 做法, 点位选择]
const pursuitLines = []; // [在哪儿写的, 爱好 id, { 级: { 关口.选项: -几分 } }]，关口读完再编
{
  const P = pursuitRaw, at = "pursuits/common.yaml", num = (x, lo, hi) => typeof x === "number" && x >= lo && x <= hi;
  const word = (w, t, max) => { if (typeof t !== "string" || !t.trim() || [...t].length > max) errors.push(`${w}: 1 ~ ${max} 个字（${t}）`); else if (/[她]|(?<!吉)他/.test(t)) errors.push(`${w}: 不写他 / 她`); };
  const ages = (w, a) => { if (!(Array.isArray(a) && a.length === 2 && a[0] >= 3 && a[1] > a[0])) errors.push(`${w}: [几岁起, 到几岁]`); };
  checkKeys(at, P, ["lines", "xp", "ring", "round", "caps", "auto", "autoTop", "grow", "growLv", "close", "levelStat", "duo", "teach", "spark", "pay", "works", "visits", "walls", "echoes"]);
  for (const [i, l] of (P.lines ?? []).entries()) {
    checkKeys(`${at}.lines[${i}]`, l, ["id", "name", "mark", "corner", "up", "pay", "over", "steep", "page"]);
    if (!/^[a-z]+$/.test(l.id ?? "") || PURSUIT_LINES.indexOf(l.id) !== i) errors.push(`${at}.lines[${i}].id: 小写字母，不许重`);
    word(`${at}.lines[${i}].name`, l.name, 4);
    word(`${at}.lines[${i}].mark`, l.mark, 1);
    if (l.corner !== undefined) word(`${at}.lines[${i}].corner`, l.corner, 10);
    if (l.page !== undefined && !PURSUIT_PARTS.includes(l.page)) errors.push(`${at}.lines[${i}].page: ${PURSUIT_PARTS.join(" / ")}（server/src/part_<名>.ts）`);
    if (l.up !== undefined) word(`${at}.lines[${i}].up`, l.up, 4);
    if (l.over !== undefined && !(l.pay && num(l.over, 0, 1))) errors.push(`${at}.lines[${i}].over: 0 ~ 1，有自己那张 pay 的线才写`);
    if (l.steep !== undefined && !(Array.isArray(l.steep) && l.steep.length === 2 && num(l.steep[0], 1, 9) && num(l.steep[1], 0.3, 1))) errors.push(`${at}.lines[${i}].steep: [几级起（1 ~ 9）, 打几折（0.3 ~ 1）]`);
    if (l.pay !== undefined && !(Array.isArray(l.pay) && l.pay.length === 11 && l.pay.every((x) => num(x, 0, 200)))) errors.push(`${at}.lines[${i}].pay: 0 到 10 级一级一个，十一个数`);
  }
  if (PURSUIT_LINES.length > 8) errors.push(`${at}.lines: 按钮页一排最多摆八条线`);
  if (!(Array.isArray(P.xp) && P.xp.length === 10 && P.xp.every((x, i) => x > (P.xp[i - 1] ?? 0)))) errors.push(`${at}.xp: 十个数，一个比一个大`);
  if (!(Array.isArray(P.caps) && P.caps.every((x) => Array.isArray(x) && x.length === 2 && num(x[1], 1, 10)))) errors.push(`${at}.caps: [几岁以前, 封在几级] 的列表`);
  if (!(Array.isArray(P.pay) && P.pay.length === 11)) errors.push(`${at}.pay: 0 到 10 级一级一个，十一个数`);
  for (const [k, lo, hi] of [["ring", 50, 5000], ["round", 1, 100], ["auto", 0, 100], ["autoTop", 1, 10], ["grow", 0, 3], ["growLv", 0, 1], ["close", 0, 20], ["levelStat", 0, 1], ["duo", 1, 2], ["teach", 1, 2], ["works", 20, 200]]) if (!num(P[k], lo, hi)) errors.push(`${at}.${k}: ${lo} ~ ${hi}`);
  checkKeys(`${at}.spark`, P.spark, ["chance", "rounds", "x"]);
  if (!(num(P.spark?.chance, 0, 1) && num(P.spark?.rounds, 1, 20) && num(P.spark?.x, 1, 3))) errors.push(`${at}.spark: { chance, rounds, x }`);
  for (const [i, v] of (P.visits ?? []).entries()) {
    const w = `${at}.visits[${i}]`;
    checkKeys(w, v, ["line", "p", "ages", "home", "text", "mood", "spark"]);
    word(`${w}.text`, v.text, 24);
    if (v.line !== undefined && !PURSUIT_LINES.includes(v.line)) errors.push(`${w}.line: ${PURSUIT_LINES.join(" / ")}`);
    if (v.ages) ages(`${w}.ages`, v.ages);
  }
  for (const [i, x] of (P.echoes ?? []).entries()) {
    const w = `${at}.echoes[${i}]`;
    checkKeys(w, x, ["line", "not", "when", "ages", "text"]);
    word(`${w}.text`, x.text, 24);
    for (const l of x.not ?? []) if (!PURSUIT_LINES.includes(l)) errors.push(`${w}.not: ${PURSUIT_LINES.join(" / ")}`);
    if (x.line !== undefined && !PURSUIT_LINES.includes(x.line)) errors.push(`${w}.line: ${PURSUIT_LINES.join(" / ")}`);
    if (x.when && !(num(x.when[0], 6, 22) && num(x.when[1], 6, 22) && x.when[1] > x.when[0])) errors.push(`${w}.when: 6 点到 22 点之间`);
    if (x.ages) ages(`${w}.ages`, x.ages);
    for (const [, k] of (x.text ?? "").matchAll(/\{(\w+)\}/g)) if (!["work", "hours", "ta", "way", "hobby", "lv", "who", "thing", "place", "when"].includes(k)) errors.push(`${w}.text: 不认得 {${k}}`);
  }
  if (!(P.echoes?.length >= 5)) errors.push(`${at}.echoes: 至少五句`);
  if (!(P.visits?.length >= 5)) errors.push(`${at}.visits: 至少五样`);
  checkKeys(`${at}.walls`, P.walls, ["at", "rounds", "fee", "lines", "pursuits"]);
  if (!(Array.isArray(P.walls?.at) && P.walls.at.every((x) => num(x, 2, 10)) && num(P.walls.rounds, 2, 30) && num(P.walls.fee, 0, 20))) errors.push(`${at}.walls: { at: [级], rounds: 2 ~ 30, fee: 0 ~ 20, lines }`);
  for (const line of PURSUIT_LINES) {
    checkKeys(`${at}.walls.lines.${line}`, P.walls?.lines?.[line] ?? {}, ["stuck", "wait", "grind", "ask", "leave"]);
    for (const k of ["stuck", "wait", "grind", "ask", "leave"]) word(`${at}.walls.lines.${line}.${k}`, P.walls?.lines?.[line]?.[k], 22);
  }
  const askIds = new Set(), askSlots = load("pursuits/vary.yaml")?.slots ?? {};
  const askFull = (t) => (t ?? "").replace(/\{(\w+)\}/g, (all, k) => (askSlots[k] ?? (errors.push(`pursuits/asks.yaml: 没有 {${k}} 这一栏（${t}）`), [all])).reduce((x, y) => ([...y].length > [...x].length ? y : x), ""));
  for (const a of pursuits.asks) {
    const w = `pursuits/asks.yaml#${a.id}`;
    checkKeys(w, a, ["id", "line", "p", "ages", "home", "lv", "duo", "text", "options"]);
    if (!/^ak_[a-z_]+$/.test(a.id ?? "") || askIds.has(a.id)) errors.push(`${w}: id 要写 ak_ 开头，不许重`);
    askIds.add(a.id);
    if (a.line !== undefined && !PURSUIT_LINES.includes(a.line)) errors.push(`${w}.line: ${PURSUIT_LINES.join(" / ")}`);
    if (a.ages) ages(`${w}.ages`, a.ages);
    if (a.lv !== undefined && !num(a.lv, 0, 10)) errors.push(`${w}.lv: 0 ~ 10`);
    word(`${w}.text`, askFull(a.text), 34);
    if (a.options?.length !== 2) errors.push(`${w}.options: 两样`);
    for (const [i, o] of (a.options ?? []).entries()) {
      checkKeys(`${w}.options[${i}]`, o, ["label", "text", "mood", "money", "spark", "xp", "close"]);
      word(`${w}.options[${i}].label`, o.label, 8);
      word(`${w}.options[${i}].text`, askFull(o.text), 32);
      if (!(o.mood || o.money > 0 || o.spark || o.xp || o.close)) errors.push(`${w}.options[${i}]: 总得有点什么`);
      for (const [k, lo, hi] of [["mood", 0, 15], ["money", -10, 10], ["xp", 0, 25], ["close", 0, 2]]) if (o[k] !== undefined && !num(o[k], lo, hi)) errors.push(`${w}.options[${i}].${k}: ${lo} ~ ${hi}`);
      if (o.close && !a.duo) errors.push(`${w}.options[${i}]: 写 close 的得写 duo: true`);
    }
  }
  // 名字当场换的那几样（vary.yaml）：接到各种做法的 makes 后头
  const vary = load("pursuits/vary.yaml") ?? {}, slots = vary.slots ?? {}, usedVary = new Set();
  checkKeys("pursuits/vary.yaml", vary, ["slots", "steps", "makes"]);
  for (const [k, list] of Object.entries(slots)) {
    for (const [i, x] of list.entries()) word(`pursuits/vary.yaml#slots.${k}[${i}]`, x, k === "who" ? 6 : 5);
    if (list.length < 12 || list.length % 11 === 0 || new Set(list).size !== list.length) errors.push(`pursuits/vary.yaml#slots.${k}: 至少十二个、不重，个数别是 11 的倍数（隔十一个一跳，轮不全）`);
  }
  const fullest = (t) => (t ?? "").replace(/\{(\w+)\}/g, (all, k) => { if (!slots[k]) { errors.push(`pursuits/vary.yaml: 没有 {${k}} 这一栏（${t}）`); return all; } return slots[k].reduce((a, b) => ([...b].length > [...a].length ? b : a), ""); });
  const varied = (id, way) => (vary.makes?.[id] ?? []).filter((m) => m.way === way).map((m, i) => {
    usedVary.add(m);
    if (!/\{\w+\}/.test(m.title ?? "")) errors.push(`pursuits/vary.yaml#${id}.${way}: title 里至少一个空`);
    return { id: `v_${way}${i || ""}`, title: m.title, text: m.text, rounds: m.rounds, ...(m.tag ? { tag: m.tag } : {}), ...(m.ink ? { ink: m.ink } : {}), ...(m.keep === false ? { keep: false } : {}), again: true, vary: true };
  });
  const byId = new Map(), pairs = [], nears = [], wayIds = new Set();
  for (const line of PURSUIT_LINES) {
    const from = `pursuits/${line}.yaml`;
    for (const k of load(from) ?? []) {
      const w = `${from}#${k.id}`;
      checkKeys(w, k, PURSUIT_KEYS);
      if (!/^[a-z][a-z0-9]*$/.test(k.id ?? "")) { errors.push(`${w}: id 只用小写字母和数字（标记 pu_<id>_<级> 靠它拆）`); continue; }
      if (byId.has(k.id)) { errors.push(`${w}: 和 ${byId.get(k.id)} 的重了`); continue; }
      byId.set(k.id, from);
      word(`${w}.name`, k.name, 5);
      ages(`${w}.ages`, k.ages);
      checkRequires(w, k.requires, ["flags", "notFlags"]);
      for (const c of k.counts ?? []) if (!actionIds.has(c)) errors.push(`${w}.counts: map.yaml 里没有行动 "${c}"`);
      const ranks = [];
      for (let lv = 1; lv <= 10; lv++) { word(`${w}.ranks.${lv}`, k.ranks?.[lv], 9); ranks.push(k.ranks?.[lv] ?? ""); }
      const makeIds = new Set(), waits = [];
      const ways = (k.ways ?? []).map((y) => {
        const v = `${w}.ways#${y.id}`;
        checkKeys(v, y, PURSUIT_WAY_KEYS);
        if (!/^[a-z][a-z0-9_]*$/.test(y.id ?? "") || wayIds.has(y.id)) errors.push(`${v}: id 用小写字母、数字、下划线，各条线放一起也不能重`);
        wayIds.add(y.id);
        word(`${v}.name`, y.name, 7);
        if (!(Number.isInteger(y.lv) && y.lv >= 0 && y.lv <= 10)) errors.push(`${v}.lv: 几级做得了（0 ~ 10）`);
        if (!(y.spots?.length || y.anywhere === true)) errors.push(`${v}: 要写 spots 或者 anywhere: true`);
        if (y.anywhere !== undefined && y.anywhere !== true) errors.push(`${v}.anywhere: 只能写 true`);
        if (!actionIds.has(y.like)) errors.push(`${v}.like: map.yaml 里没有行动 "${y.like}"（借它的动作和声音）`);
        if (y.who !== undefined && !["solo", "duo"].includes(y.who)) errors.push(`${v}.who: solo / duo，都行就不写`);
        if (y.near !== undefined) nears.push([`${v}.near`, y.near]);
        checkRequires(v, y.requires, PURSUIT_REQ_KEYS);
        if (y.lock !== undefined) word(`${v}.lock`, y.lock, 14);
        checkDeltas(`${v}.stats`, y.stats, KID_STAT_KEYS);
        checkDeltas(`${v}.needs`, y.needs, NEED_KEYS);
        for (const x of Object.values(y.stats ?? {})) if (!num(x, 0, 1)) errors.push(`${v}.stats: 一回一项 0 ~ 1（念一回书是 0.3）`);
        if (y.xp !== undefined && !num(y.xp, 0.5, 2)) errors.push(`${v}.xp: 0.5 ~ 2`);
        if (y.money !== undefined && !num(y.money, -20, 20)) errors.push(`${v}.money: -20 ~ 20`);
        checkKeys(`${v}.says`, y.says, ["raw", "good", "mate"]);
        for (const g of ["raw", "good", "mate"]) {
          if (g !== "mate" && !(y.says?.[g]?.length >= 2)) errors.push(`${v}.says.${g}: 至少两句（raw 手生的时候，good 手熟的时候）`);
          for (const [i, t] of (y.says?.[g] ?? []).entries()) word(`${v}.says.${g}[${i}]`, t, 14);
        }
        for (const s of y.spots ?? []) pursuitSpots.push([v, y, s]);
        const makes = [...(y.makes ?? []), ...varied(k.id, y.id)].map((m) => {
          const z = `${v}.makes#${m.id}`;
          checkKeys(z, m, PURSUIT_MAKE_KEYS);
          if (!/^[a-z][a-z0-9_]*$/.test(m.id ?? "") || makeIds.has(m.id)) errors.push(`${z}: id 用小写字母、数字、下划线，一样爱好里不能重`);
          makeIds.add(m.id);
          word(`${z}.title`, m.vary ? fullest(m.title) : m.title, m.vary ? 14 : 12);
          word(`${z}.text`, m.vary ? fullest(m.text) : m.text, m.vary ? 46 : 40);
          if (m.titles !== undefined && !(m.again && m.keep !== false && Array.isArray(m.titles) && m.titles.length && new Set([...m.titles, m.title]).size === m.titles.length + 1)) errors.push(`${z}.titles: 一直能出、进作品单子的（again）才写，不能重`);
          for (const [i, x] of (Array.isArray(m.titles) ? m.titles : []).entries()) word(`${z}.titles[${i}]`, x, 8);
          for (const [i, x] of (m.steps ?? []).entries()) word(`${z}.steps[${i}]`, x, 30);
          const rounds = m.rounds ?? m.steps?.length;
          if (!(Number.isInteger(rounds) && rounds >= Math.max(1, m.steps?.length ?? 1) && rounds <= 60)) errors.push(`${z}.rounds: 几轮做得成（1 ~ 60 的整数，写了 steps 就不能比它少；不写就是一轮一步）`);
          checkRequires(z, m.requires, PURSUIT_REQ_KEYS);
          if (m.lv !== undefined && !(Number.isInteger(m.lv) && m.lv >= 0 && m.lv <= 10)) errors.push(`${z}.lv: 0 ~ 10`);
          if (m.money !== undefined && !num(m.money, -50, 200)) errors.push(`${z}.money: -50 ~ 200`);
          for (const b of ["feat", "again"]) if (m[b] !== undefined && m[b] !== true) errors.push(`${z}.${b}: 只能写 true`);
          for (const x of m.with ?? []) if (x !== "same" && !(x === "hear" && y.near === "hear")) pairs.push([z, x]);
          if (m.with !== undefined && !(Array.isArray(m.with) && m.with.length)) errors.push(`${z}.with: 做法 id、爱好 id、"same" 或者 "hear" 的列表`);
          if (m.keep !== undefined && (m.keep !== false || m.tag)) errors.push(`${z}.keep: 只能写 false（不进作品单子），写了就不写 tag`);
          if (m.tag !== undefined && !/^[a-z]+$/.test(m.tag)) errors.push(`${z}.tag: 小写字母`);
          for (const [i, x] of (m.also ?? []).entries()) word(`${z}.also[${i}]`, x, 40);
          // 书法：纸上真写的那几个字。写成作品的都得有，春联是「上联|下联|横批」
          if (k.id === "ink" ? (m.keep !== false) !== !!m.ink?.length : m.ink !== undefined) errors.push(`${z}.ink: 书法里进作品单子的才写，也一定要写（纸上那几个字，轮着写）`);
          if (m.ink && !INK_ON.includes(m.tag)) errors.push(`${z}.tag: 写在什么上头，${INK_ON.join(" / ")}`);
          for (const [i, x] of (m.ink ?? []).entries()) {
            for (const ch of String(x).replaceAll("|", "")) if (!inkChars.has(ch)) errors.push(`${z}.ink[${i}]: 毛笔字的字体里没裁进「${ch}」，跑一遍 python3 tools/art/ink_fonts.py`);
            const [up, down, top] = String(x).split("|");
            if (m.tag !== "couplet") word(`${z}.ink[${i}]`, x, 16);
            else if (!top || [...up].length !== [...down].length || [...up].length > 7) errors.push(`${z}.ink[${i}]: 上联|下联|横批，上下联一样长，最多七个字`);
          }
          for (const b of ["also", "nth"]) if (m[b] !== undefined && !(m.again && Array.isArray(m[b]) && m[b].length)) errors.push(`${z}.${b}: 一个列表，只有 again 的才写（别的一辈子就一回）`);
          for (const [i, x] of (m.nth ?? []).entries()) {
            checkKeys(`${z}.nth[${i}]`, x, ["at", "title", "text", "flags", "feat"]);
            if (!(Number.isInteger(x.at) && x.at > (m.nth[i - 1]?.at ?? 1))) errors.push(`${z}.nth[${i}].at: 第几回，2 起，一个比一个大`);
            if (x.title !== undefined) word(`${z}.nth[${i}].title`, x.title, 12);
            word(`${z}.nth[${i}].text`, x.text, 40);
            for (const f of x.flags ?? []) produced.add(f);
          }
          if (m.after !== undefined) {
            checkKeys(`${z}.after`, m.after, ["m", "years"]);
            if (!(Number.isInteger(m.after?.years) && m.after.years >= 1 && m.after.years <= 60)) errors.push(`${z}.after: { m: 先做成哪样, years: 再过几年（1 ~ 60） }`);
            waits.push([z, m.after?.m]);
          }
          for (const f of m.flags ?? []) produced.add(f);
          produced.add(`pm_${k.id}_${m.id}`);
          return {
            id: m.id, title: m.title, text: m.text, rounds, lv: m.lv ?? y.lv, requires: m.requires ?? {},
            ...(m.steps ? { steps: m.steps } : {}), ...(m.with ? { with: m.with } : {}), ...(m.money ? { money: m.money } : {}), ...(m.feat ? { feat: true } : {}),
            ...(m.again ? { again: true } : {}), ...(m.vary ? { vary: true } : {}), ...(m.flags ? { flags: m.flags } : {}), ...(m.tag ? { tag: m.tag } : {}), ...(m.keep === false ? { keep: false } : {}), ...(m.titles ? { titles: m.titles } : {}),
            ...(m.ink ? { ink: m.ink } : {}), ...(m.also ? { also: m.also } : {}), ...(m.nth ? { nth: m.nth } : {}), ...(m.after ? { after: m.after } : {}),
          };
        });
        return { id: y.id, name: y.name, lv: y.lv, spots: [], anywhere: !!y.anywhere, like: y.like, requires: y.requires ?? {}, ...(y.lock ? { lock: y.lock } : {}), ...(y.who ? { who: y.who } : {}), ...(y.near ? { near: y.near } : {}), stats: y.stats ?? {}, needs: y.needs ?? {}, money: y.money ?? 0, xp: y.xp ?? 1, says: y.says, makes };
      });
      for (const [z, id] of waits) if (!makeIds.has(id)) errors.push(`${z}.after.m: 这样爱好里没有 "${id}"`);
      if (!ways.some((y) => y.lv === 0)) errors.push(`${w}.ways: 至少一种 lv: 0 的，不然没法开头`);
      const bare = [];
      for (let lv = 1; lv <= 10; lv++) { if (!ways.some((y) => y.lv === lv) && !ways.some((y) => y.makes.some((m) => m.lv === lv))) bare.push(lv); produced.add(`pu_${k.id}_${lv}`); }
      for (const f of k.gives ?? []) { if (!/^[a-z][a-z0-9_]*$/.test(f)) errors.push(`${w}.gives: 标记用小写字母、数字、下划线（${f}）`); produced.add(f); }
      if (k.lines) pursuitLines.push([`${w}.lines`, k.id, k.lines]);
      if (bare.length) console.warn(`! ${w}：升到 ${bare.join("、")} 级什么都没开出来（没有 lv 等于它的做法，也没有东西可做）`);
      pursuits.list.push({ id: k.id, line, name: k.name, ages: k.ages, requires: k.requires ?? {}, counts: k.counts ?? [], ranks, ways, ...(k.gives ? { gives: k.gives } : {}) });
    }
    if (line === "sport") for (const f of ["sp_hurt", "sp_scar", "sp_rival", "sp_beat", "sp_cup", "sp_cup_city", "sp_mara", "sp_vs", "sp_ten", "sp_taught", "inj_wrist", "inj_shoulder", "inj_knee", "inj_ankle"]) produced.add(f); // server/src/sport.ts 打的
    for (const lv of [2, 5, 8]) produced.add(`pl_${line}_${lv}`);
  }
  {
    const A = pursuits.aims, w = "pursuits/aims.yaml", ids = new Set(), natures = (load("nature.yaml")?.list ?? []).map((x) => x.id);
    const lean = (z, o) => { for (const [l, v] of Object.entries(o ?? {})) if (!PURSUIT_LINES.includes(l) || !num(v, 0, 1)) errors.push(`${z}.${l}: 哪条线偏爱几分，0 ~ 1`); };
    checkKeys(w, A, ["life", "tempers", "talents"]);
    for (const a of A.life ?? []) {
      const z = `${w}#${a.id}`;
      checkKeys(z, a, ["id", "name", "done", "make", "count", "lvs"]);
      if (!/^al_[a-z_]+$/.test(a.id ?? "") || ids.has(a.id)) errors.push(`${z}: id 要写 al_ 开头，不许重`);
      ids.add(a.id);
      word(`${z}.name`, a.name, 11);
      word(`${z}.done`, a.done, 40);
      if (["make", "count", "lvs"].filter((x) => a[x]).length !== 1) errors.push(`${z}: make / count / lvs 挑一种写`);
      const made = pursuits.list.find((x) => x.id === a.make?.[0])?.ways.flatMap((y) => y.makes).find((m) => m.id === a.make[1]);
      if (a.make && (!made || made.again || made.with)) errors.push(`${z}.make: [爱好, 做出来的那一样]，要一个人做得成、只做一回的`);
      if (a.count) { checkKeys(`${z}.count`, a.count, ["tag", "p", "line", "with", "n", "ages"]); if (a.count.ages ? a.count.n || !num(a.count.ages, 3, 30) : !num(a.count.n, 2, 160)) errors.push(`${z}.count: n 2 ~ 160，或者 ages 3 ~ 30`); }
      if (a.lvs) { checkKeys(`${z}.lvs`, a.lvs, ["n", "lv"]); if (!num(a.lvs.n, 1, 8) || !num(a.lvs.lv, 1, 10)) errors.push(`${z}.lvs: { n: 几样, lv: 几级 }`); }
    }
    for (const id of natures) if (!num(A.tempers?.[id]?.stay, 2, 40)) errors.push(`${w}.tempers.${id}: 六样性子都要写，stay 2 ~ 40`);
    for (const [id, x] of Object.entries(A.tempers ?? {})) { if (!natures.includes(id)) errors.push(`${w}.tempers: 没有性子 "${id}"`); checkKeys(`${w}.tempers.${id}`, x, ["stay", "lines"]); lean(`${w}.tempers.${id}.lines`, x.lines); }
    for (const [id, x] of Object.entries(A.talents ?? {})) lean(`${w}.talents.${id}`, x);
  }
  pursuits.slots = slots;
  pursuits.steps = vary.steps ?? {};
  for (const [k, list] of Object.entries(pursuits.steps)) {
    if (!PURSUIT_LINES.includes(k) && !byId.has(k)) errors.push(`pursuits/vary.yaml#steps: 没有 "${k}" 这条线、这样爱好`);
    if (list.length < 12 || list.length % 5 === 0) errors.push(`pursuits/vary.yaml#steps.${k}: 至少十二句，个数别是 5 的倍数（隔五个一跳，轮不全）`);
    for (const [i, t] of list.entries()) { word(`pursuits/vary.yaml#steps.${k}[${i}]`, fullest(t), 30); if (!/\{\w+\}/.test(t)) errors.push(`pursuits/vary.yaml#steps.${k}[${i}]: 至少一个空`); }
  }
  for (const [id, list] of Object.entries(vary.makes ?? {})) for (const m of list) { checkKeys(`pursuits/vary.yaml#${id}`, m, ["way", "title", "text", "rounds", "tag", "ink", "keep"]); if (!usedVary.has(m)) errors.push(`pursuits/vary.yaml#${id}: 没有做法 "${m.way}"`); }
  const lineOf = (x) => x.line ?? pursuits.list.find((k) => k.id === x.p)?.line;
  for (const line of PURSUIT_LINES) if (pursuits.list.some((k) => k.line === line) && pursuits.asks.filter((a) => lineOf(a) === line).length < 3) errors.push(`pursuits/asks.yaml: ${line} 至少三件`);
  for (const [w, p] of [...(P.visits ?? []).map((v, i) => [`${at}.visits[${i}]`, v.p]), ...pursuits.asks.map((a) => [`pursuits/asks.yaml#${a.id}`, a.p])]) if (p !== undefined && !byId.has(p)) errors.push(`${w}.p: 没有爱好 "${p}"`);
  for (const [id, t] of Object.entries(P.walls?.pursuits ?? {})) {
    if (!byId.has(id)) errors.push(`${at}.walls.pursuits: 没有爱好 "${id}"`);
    checkKeys(`${at}.walls.pursuits.${id}`, t, ["stuck", "wait", "grind", "ask", "leave"]);
    for (const [k, v] of Object.entries(t)) word(`${at}.walls.pursuits.${id}.${k}`, v, 22);
  }
  for (const [z, id] of pairs) if (!byId.has(id) && !wayIds.has(id)) errors.push(`${z}.with: 没有做法或者爱好 "${id}"`);
  for (const [z, id] of nears) if (id !== "hear" && !byId.has(id)) errors.push(`${z}: 写 hear（TA 坐在旁边听），或者 TA 那会儿该做的那样爱好的 id（"${id}" 没有）`);
  for (const [w, v] of workNeeds) {
    const from = pursuits.list.filter((k) => !v.p || k.id === v.p).flatMap((k) => k.ways.flatMap((y) => y.makes));
    if (v.tag && [].concat(v.tag).every((t) => ["cup", "beat", "pupil"].includes(t)) && (!v.p || byId.get(v.p)?.line === "sport")) continue; // 头名、头一回赢了谁、教出来的徒弟是当场算出来的（server/src/sport.ts）
    if (["great", "hard"].includes(v.tag) && !v.p) continue; // 大活、难题是规则做出来的（content/greats.yaml、forks.yaml）
    if (v.p === "study" && ["exam", "paper"].includes(v.tag)) continue; // 考的名次、登的论文也是（pursuit_study.ts）
    if (!from.some((m) => (!v.m || m.id === v.m) && (!v.tag || [].concat(v.tag).includes(m.tag)))) errors.push(`${w}.requires.work: 没有哪样爱好做得出这种东西（${JSON.stringify(v)}）`);
  }
  for (const e of events) { const from = e.requires?.work?.seen; if (from !== undefined && !events.some((x) => x.id === from && x.requires?.work && !!x.requires.work.past === !!e.requires.work.past)) errors.push(`${e.file ?? "events"}#${e.id}.requires.work.seen: 要写一件认作品的事的 id，上辈子的接上辈子的（"${from}" 不是）`); }
  for (const e of events) { // {who} 往后走作品那条路：一件事只认一样，写成 {work}
    const said = JSON.stringify([e.text, e.options]).includes("{who}"), rq = e.requires ?? {};
    if (JSON.stringify([e.title, e.hint, e.resonance, e.dissonance]).includes("{who}")) errors.push(`${e.file ?? "events"}#${e.id}: {who} 只写在正文、选项和下文里`);
    if (rq.who && (rq.work || e.kind !== "solo")) errors.push(`${e.file ?? "events"}#${e.id}.requires.who: 只有自己那件事能写，不和 work 一起写`);
    if (said && !rq.who) errors.push(`${e.file ?? "events"}#${e.id}: 用了 {who} 就要写 requires.who`);
    if (JSON.stringify(e.text).includes("{work}") && rq.who) errors.push(`${e.file ?? "events"}#${e.id}: 说的是人，写 {who}`);
    if (rq.who) { e.text = e.text.replaceAll("{who}", "{work}"); for (const o of e.options) { o.text = o.text.replaceAll("{who}", "{work}"); if (o.after) o.after = o.after.replaceAll("{who}", "{work}"); } }
    const from = rq.who?.seen;
    if (from !== undefined && !events.some((x) => x.id === from && x.requires?.who)) errors.push(`${e.file ?? "events"}#${e.id}.requires.who.seen: 要写一件认老对手的事的 id（"${from}" 不是）`);
  }
  const holds = (t) => JSON.stringify(t ?? "").includes("{work}");
  for (const e of events) if (!e.requires?.work && !e.requires?.who && holds([e.text, e.options, e.resonance, e.dissonance])) errors.push(`${e.file ?? "events"}#${e.id}: 用了 {work} 就要写 requires.work`);
  for (const e of events) if (holds(e.title) || holds(e.hint)) errors.push(`${e.file ?? "events"}#${e.id}: 标题和提示里不写 {work}`);
  checkPair(pursuits.pair, pursuits.list, PURSUIT_LINES, errors);
  { // 十级往上（master.yaml）：跟着学的、点名来要的、叫法
    const at0 = "pursuits/master.yaml", M = pursuits.master, ids = new Set(), names = new Set();
    checkKeys(at0, M, ["pace", "kids", "styles", "orders"]);
    checkKeys(`${at0}#pace`, M.pace, ["steps", "out", "rest", "no", "order", "again"]);
    for (const k of ["out", "rest", "no", "order", "again"]) if (!num(M.pace?.[k], 1, 200)) errors.push(`${at0}#pace.${k}: 1 ~ 200 轮`);
    const steps = M.pace?.steps ?? [];
    if (steps.length !== 3 || steps.some((x, i) => !(x > (steps[i - 1] ?? 0) && x < M.pace.out - 2))) errors.push(`${at0}#pace.steps: 三个数，一个比一个大，都比 out 小`);
    if ((M.kids ?? []).length < 8) errors.push(`${at0}#kids: 至少八个`);
    for (const k of M.kids ?? []) {
      const w = `${at0}#${k.id}`;
      checkKeys(w, k, ["id", "name", "come", "steps", "show", "kind", "firm", "later"]);
      if (!/^[a-z0-9]+$/.test(k.id ?? "") || ids.has(k.id) || names.has(k.name)) errors.push(`${w}: id 小写字母，id 和名字都不许重`);
      ids.add(k.id); names.add(k.name);
      word(`${w}.name`, k.name, 3);
      for (const f of ["come", "show"]) word(`${w}.${f}`, k[f], 30);
      for (const f of ["kind", "firm"]) word(`${w}.${f}`, k[f], 40);
      if (k.steps?.length !== steps.length - 1) errors.push(`${w}.steps: 比 pace.steps 少一句（末一步是拿头一件来，写 show）`);
      for (const [i, t] of (k.steps ?? []).entries()) word(`${w}.steps[${i}]`, t, 40);
      if (!k.later?.length) errors.push(`${w}.later: 至少一句`);
      for (const [i, t] of (k.later ?? []).entries()) word(`${w}.later[${i}]`, t, 24);
    }
    for (const [key, list] of Object.entries(M.orders ?? {})) {
      if (!PURSUIT_LINES.includes(key) && !byId.has(key)) errors.push(`${at0}#orders: 没有 "${key}" 这条线、这样爱好`);
      if (list.length < 4) errors.push(`${at0}#orders.${key}: 至少四件`);
      for (const [i, o] of list.entries()) {
        const w = `${at0}#orders.${key}[${i}]`;
        checkKeys(w, o, ["ask", "title", "text"]);
        word(`${w}.ask`, fullest(o.ask), 34); word(`${w}.title`, fullest(o.title), 14); word(`${w}.text`, fullest(o.text), 46);
      }
    }
    for (const k of pursuits.list) if ((M.orders?.[k.id] || M.orders?.[k.line]) && !((M.styles?.[k.line] ?? []).length >= 4)) errors.push(`${at0}#styles.${k.line}: 有人点名来要的线，叫法至少四个`);
    for (const [key, list] of Object.entries(M.styles ?? {})) for (const [i, t] of list.entries()) word(`${at0}#styles.${key}[${i}]`, t, 8);
  }
  { // 换个地方（roam.yaml）：带得走的爱好、去哪个点位、看见什么
    const at0 = "pursuits/roam.yaml", R = pursuits.roam, can = new Set(Object.keys(R.with ?? {})), seen = new Set();
    checkKeys(at0, R, ["with", "ways", "places"]);
    for (const [id, t] of Object.entries(R.with ?? {})) { if (!byId.has(id)) errors.push(`${at0}#with: 没有爱好 "${id}"`); word(`${at0}#with.${id}`, t, 8); }
    for (const [id, list] of Object.entries(R.ways ?? {})) for (const w of list) if (!pursuits.list.find((k) => k.id === id)?.ways.some((x) => x.id === w)) errors.push(`${at0}#ways.${id}: 没有做法 "${w}"`);
    for (const p of R.places ?? []) {
      const w = `${at0}#${p.sp}`;
      checkKeys(w, p, ["sp", "name", "only", "not", "seasons", "see"]);
      for (const x of [p, ...(p.see ?? [])]) for (const q of x.seasons ?? []) if (!["spring", "summer", "autumn", "winter"].includes(q)) errors.push(`${w}.seasons: 没有 "${q}" 这一季`);
      if (seen.has(p.sp)) errors.push(`${w}: 写了两回`);
      seen.add(p.sp);
      word(`${w}.name`, p.name, 8);
      for (const id of [...(p.only ?? []), ...(p.not ?? [])]) if (!can.has(id)) errors.push(`${w}: "${id}" 不在 with 里`);
      if ((p.see ?? []).length < 4) errors.push(`${w}.see: 至少四句`);
      for (const [i, v] of (p.see ?? []).entries()) { word(`${w}.see[${i}]`, v.text, 24); if (!num(v.mood, 0, 10)) errors.push(`${w}.see[${i}].mood: 0 ~ 10`); }
    }
  }
  for (const f of ["pair_joint", "pair_gift", ...(pursuits.pair.joints ?? []).map((j) => `pj_${j.id}`)]) produced.add(f); // server/src/part_pair.ts 打的
  const counted = new Map();
  for (const k of pursuits.list) for (const c of k.counts) { if (counted.has(c)) errors.push(`pursuits: 行动 ${c} 同时算在 ${counted.get(c)} 和 ${k.id} 上`); counted.set(c, k.id); }
{ // 攒家（nest.yaml）里写的爱好、线：对得上才算。别的线正在加的先只提醒
  const known = new Set([...PURSUIT_LINES, ...pursuits.list.map((k) => k.id)]);
  for (const it of nest.items) for (const k of Object.keys(it.x ?? {})) if (!known.has(k)) console.warn(`! nest.items#${it.id}.x.${k}：还没有这样爱好，先不起作用`);
}
}
// 工作（careers.yaml、shops.yaml、pupils.yaml、greats.yaml、forks.yaml、known.yaml、ahead.yaml）：校验在 tools/content-work.mjs
const work = readWork({ careers: load("careers.yaml") ?? [], shops: load("shops.yaml") ?? [], pupils: load("pupils.yaml") ?? [], greats: load("greats.yaml") ?? {}, forks: load("forks.yaml") ?? {}, known: load("known.yaml") ?? {}, ahead: load("ahead.yaml") ?? {}, slots: pursuits.slots, pursuits: pursuits.list, produced, errors, checkKeys });
// ---------- 街坊朋友（folk.yaml，规则在 server/src/folk.ts，说明见 docs/FOLK.md） ----------
const folk = load("folk.yaml") ?? {};
for (const it of nest.items) if (it.folk && !(folk.folks ?? []).some((f) => f.id === it.folk && (it.flag === `fk_${f.id}_3` || Object.keys(f.mems ?? {}).some((m) => it.flag === `fk_${f.id}_${m}`)))) errors.push(`nest.items#${it.id}: 没有这个街坊，或者 flag 不是处到第三层、也不是为 TA 做过的事（mems）`);
{
  const at = "folk.yaml", F = folk, num = (x, lo, hi) => typeof x === "number" && x >= lo && x <= hi;
  const text = (w, t, max) => { if (typeof t !== "string" || !t.trim() || [...t].length > max) errors.push(`${w}: 1 ~ ${max} 个字（${t}）`); else if (/她|(?<!吉)他/.test(t)) errors.push(`${w}: 不写他 / 她，直接写名字（${t}）`); };
  const ages = (w, a) => { if (!(Array.isArray(a) && a.length === 2 && a[0] >= 3 && a[1] >= a[0])) errors.push(`${w}: [几岁起, 到几岁]`); };
  checkKeys(at, F, ["at", "names", "keep", "year", "dawn", "call", "round", "cap", "lose", "mark", "due", "coach", "cold", "beats", "spats", "peace", "both", "leak", "folks"]);
  if (!(F.both?.length >= 6)) errors.push(`${at}.both: 至少六句`);
  for (const [w, list] of [["both", F.both], ["leak.near", F.leak?.near], ["leak.gone", F.leak?.gone]]) { if (!list?.length) errors.push(`${at}.${w}: 至少一句`); for (const [i, t] of (list ?? []).entries()) text(`${at}.${w}[${i}]`, t, 20); }
  if (!(F.at?.length === 5 && F.names?.length === 5 && F.at[0] === 0 && F.at.every((x, i) => !i || x > F.at[i - 1]) && F.at[4] <= 100)) errors.push(`${at}: at、names 各五层，at 一层比一层高`);
  for (const [k, lo, hi] of [["keep", 1, 4], ["year", 0, 20], ["dawn", 0, 10], ["call", 0, 5], ["round", 0, 5], ["cap", 0, 60], ["lose", 0, 5], ["mark", 0, 15], ["coach", 1, 1.3], ["cold", 1, 10]]) if (!num(F[k], lo, hi)) errors.push(`${at}.${k}: ${lo} ~ ${hi}`);
  const byId = new Map((F.folks ?? []).map((f) => [f.id, f]));
  const marks = new Map((F.folks ?? []).map((f) => [f.id, new Set([...(f.turns ?? []).flatMap((t) => t.set ?? []), "away"])]));
  const known = (w, who, list) => { for (const m of list ?? []) if (!marks.get(who)?.has(m)) errors.push(`${w}: ${who} 身上不会有记号 "${m}"`); };
  const withs = (w, o) => { for (const [who, list] of Object.entries(o ?? {})) { if (!byId.has(who)) errors.push(`${w}.with: 没有 ${who}`); known(`${w}.with`, who, list); } };
  const sways = [];
  const callWays = new Set(pursuits.list.filter((k) => k.line === "folk").flatMap((k) => k.ways.map((y) => y.id))), called = new Set(); // 串门的做法
  const askIds = new Set();
  const ask = (w, a, mems) => {
    if (a.options?.length !== 2) errors.push(`${w}.options: 两样`);
    for (const [i, o] of (a.options ?? []).entries()) {
      checkKeys(`${w}.options[${i}]`, o, ["label", "text", "mood", "money", "spark", "xp", "fk", "mem"]);
      text(`${w}.options[${i}].label`, o.label, 8);
      text(`${w}.options[${i}].text`, o.text, 28);
      for (const [k, lo, hi] of [["mood", 0, 15], ["money", -10, 10], ["xp", 0, 25], ["fk", 1, 15]]) if (o[k] !== undefined && !num(o[k], lo, hi)) errors.push(`${w}.options[${i}].${k}: ${lo} ~ ${hi}`);
      if (!o.fk) errors.push(`${w}.options[${i}].fk: 街坊来的事，总要近一点`);
      if (o.mem !== undefined && !mems?.[o.mem]) errors.push(`${w}.options[${i}].mem: mems 里没有 "${o.mem}"`);
    }
  };
  for (const f of F.folks ?? []) {
    const w = `${at}#${f.id}`;
    checkKeys(w, f, ["id", "name", "kin", "old", "sex", "born", "since", "npc", "temper", "want", "meets", "top", "fond", "lines", "gives", "mems", "bye", "turns", "calls", "days", "says", "asks"]);
    if (!/^[a-z]+$/.test(f.id ?? "")) errors.push(`${w}: id 只用小写字母（标记 fk_<id>_… 靠它拆）`);
    for (const [k, max] of [["name", 4], ["kin", 10], ["want", 12], ["meets", 40]]) text(`${w}.${k}`, f[k], max);
    if (!["m", "f"].includes(f.sex) || !num(f.born, -60, 70) || !num(f.since, 3, 60)) errors.push(`${w}: sex m / f，born 大几岁，since 几岁认得`);
    if (f.temper?.length !== 3) errors.push(`${w}.temper: 三个词`);
    for (const x of f.fond ?? []) if (!pursuits.list.some((k) => k.id === x)) errors.push(`${w}.fond: 没有这样爱好 "${x}"`);
    for (const [k, t] of Object.entries(f.mems ?? {})) { text(`${w}.mems.${k}`, t, 16); produced.add(`fk_${f.id}_${k}`); if (!/^[a-z]+$/.test(k)) errors.push(`${w}.mems.${k}: 只用小写字母`); }
    checkKeys(`${w}.bye`, f.bye ?? {}, ["near", "far", "gone"]);
    const last = Math.min(...(f.turns ?? []).filter((t) => t.end).map((t) => t.age[1]), 200); // 最晚几岁走：六十五以前一定走的，来送不了
    for (const k of [...(last > 65 ? ["near", "far"] : []), ...((f.turns ?? []).some((t) => t.end) ? ["gone"] : [])]) text(`${w}.bye.${k}`, f.bye?.[k], 22);
    for (const lv of [2, 3, 4]) {
      const g = f.gives?.[lv];
      produced.add(`fk_${f.id}_${lv}`);
      checkKeys(`${w}.gives.${lv}`, g ?? {}, ["text", "mood", "money"]);
      text(`${w}.gives.${lv}`, g?.text, 18);
      for (const [k, hi] of [["mood", 5], ["money", 2]]) if (g?.[k] !== undefined && !num(g[k], 0, hi)) errors.push(`${w}.gives.${lv}.${k}: 0 ~ ${hi}`);
    }
    if (f.lines) for (const lv of Object.keys(f.lines)) if (!["2", "3", "4"].includes(lv)) errors.push(`${w}.lines: 2 ~ 4 层`);
    if (f.lines) pursuitLines.push([`${w}.lines`, null, f.lines, (lv) => `fk_${f.id}_${lv}`]);
    const turnIds = new Set(), forks = new Map();
    for (const t of f.turns ?? []) {
      const v = `${w}.turns#${t.id}`;
      checkKeys(v, t, ["id", "age", "fork", "w", "sway", "st", "no", "with", "set", "drop", "end", "text", "mine", "yours"]);
      if (!/^[a-z_0-9]+$/.test(t.id ?? "") || turnIds.has(t.id)) errors.push(`${v}: id 重了或者写错了`);
      turnIds.add(t.id);
      ages(`${v}.age`, t.age);
      if (t.age?.[0] <= f.since && t.age?.[1] <= f.since) errors.push(`${v}: 那会儿还不认得`);
      text(`${v}.text`, t.text, 34);
      // 街坊家的事，得碰得着我（那一页第二行写的就是它，ui/folk_book.gd 的 touch）：去了外地、回来了、多一种串门的做法，不然就落到我身上一笔
      const moved = new Set([...(t.set ?? []), ...(t.drop ?? [])]);
      if (t.mine) {
        checkKeys(`${v}.mine`, t.mine, ["text", "mood", "money", "mind", "charm"]);
        text(`${v}.mine.text`, t.mine.text, 18);
        for (const [k, lo, hi] of [["mood", -5, 6], ["money", 0, 3], ["mind", 0, 0.3], ["charm", 0, 0.3]]) if (t.mine[k] !== undefined && !num(t.mine[k], lo, hi)) errors.push(`${v}.mine.${k}: ${lo} ~ ${hi}`);
      } else if (!t.end && !moved.has("away") && !(f.calls ?? []).some((x) => (x.st ?? []).some((m) => t.set?.includes(m)))) errors.push(`${v}: 跟我没关系，写一笔 mine`);
      known(`${v}.st`, f.id, t.st); known(`${v}.no`, f.id, t.no); known(`${v}.drop`, f.id, t.drop); withs(v, t.with);
      if (t.end !== undefined && !["died", "left"].includes(t.end)) errors.push(`${v}.end: died / left`);
      for (const k of Object.keys(t.sway ?? {})) sways.push([v, k]);
      // 你做过什么，这件事就换个结果：展开成 [{ flag, text, by }]，by 是那一页上写「有你的缘故」的那半句
      if (t.yours) t.yours = Object.entries(t.yours).map(([k, x]) => {
        const mem = f.mems?.[k], [say, by] = Array.isArray(x) ? x : [x, mem];
        text(`${v}.yours.${k}`, say, 34); text(`${v}.yours.${k} 跟你什么关系`, by, 16);
        if (/你/.test(say)) errors.push(`${v}.yours.${k}: 两个人看见的是同一件事，字里不写「你」`);
        const flag = mem ? `fk_${f.id}_${k}` : k;
        sways.push([v, flag]);
        return { flag, text: say, by };
      });
      if (t.fork) forks.set(t.fork, [...(forks.get(t.fork) ?? []), t]);
    }
    for (const [k, list] of forks) if (list.some((t) => t.age[1] !== list[0].age[1]) && k !== "end") errors.push(`${w}.turns: 岔路 ${k} 的几样，窗口末一年要一样（到那年一定见分晓）`);
    const slots = ["morning", "am", "pm", "evening", "night"], works = new Set();
    for (const [i, x] of (f.calls ?? []).entries()) {
      const v = `${w}.calls[${i}]`;
      checkKeys(v, x, ["way", "lv", "st", "no", "why"]);
      if (!callWays.has(x.way) || String(x.way).split("_")[1] !== f.id) errors.push(`${v}.way: content/pursuits/folk.yaml 里没有 fk_${f.id}_… "${x.way}"`);
      called.add(x.way);
      if (x.lv !== undefined && !num(x.lv, 0, 4)) errors.push(`${v}.lv: 0 ~ 4`);
      known(v, f.id, [...(x.st ?? []), ...(x.no ?? [])]);
      if (x.st || x.no) text(`${v}.why`, x.why, 14);
    }
    for (const [i, d] of (f.days ?? []).entries()) {
      const v = `${w}.days[${i}]`;
      checkKeys(v, d, ["ages", "st", "no", "slots", "map", "at", "work", "do"]);
      if (d.ages) ages(`${v}.ages`, d.ages);
      known(`${v}.st`, f.id, d.st); known(`${v}.no`, f.id, d.no);
      for (const x of d.slots ?? ["?"]) if (!slots.includes(x)) errors.push(`${v}.slots: ${slots.join(" / ")}`);
      text(`${v}.do`, d.do, 14);
      if (!!d.map !== (d.at !== undefined) || !!d.map !== !!d.work) errors.push(`${v}: map、at、work 要么都写要么都不写`);
      if (d.work) works.add(d.work);
    }
    // 一天五段都得说得出在干什么（不看记号的那几条兜底），不然那一页写的是「在忙自己的」
    for (const k of slots) for (let y = f.since; y <= 90; y++) if (!(f.days ?? []).some((d) => d.slots?.includes(k) && !d.st && !d.no && (!d.ages || (y >= d.ages[0] && y <= d.ages[1])))) { errors.push(`${w}.days: ${y} 岁的 ${k} 没写在干什么（不带 st、no 的）`); break; }
    for (const [i, x] of (f.says ?? []).entries()) {
      const v = `${w}.says[${i}]`;
      checkKeys(v, x, ["ages", "st", "no", "mem", "text"]);
      if (x.ages) ages(`${v}.ages`, x.ages);
      known(`${v}.st`, f.id, x.st); known(`${v}.no`, f.id, x.no);
      if (x.mem !== undefined && !f.mems?.[x.mem]) errors.push(`${v}.mem: mems 里没有 "${x.mem}"`);
      text(`${v}.text`, x.text, 20);
    }
    for (const a of f.asks ?? []) {
      const v = `${w}.asks#${a.id}`;
      checkKeys(v, a, ["id", "ages", "st", "no", "lv", "far", "text", "options"]);
      if (!new RegExp(`^fa_${f.id}_[a-z]+$`).test(a.id ?? "") || askIds.has(a.id)) errors.push(`${v}: id 写 fa_${f.id}_…，不许重`);
      askIds.add(a.id);
      if (a.ages) ages(`${v}.ages`, a.ages);
      known(`${v}.st`, f.id, a.st); known(`${v}.no`, f.id, a.no);
      text(`${v}.text`, a.text, 30);
      ask(v, a, f.mems);
    }
  }
  for (const [i, b] of (F.beats ?? []).entries()) {
    const w = `${at}.beats[${i}]`;
    checkKeys(w, b, ["who", "ages", "with", "text"]);
    if (b.who?.length !== 2 || b.who.some((x) => !byId.has(x))) errors.push(`${w}.who: 两位`);
    ages(`${w}.ages`, b.ages); withs(w, b.with); text(`${w}.text`, b.text, 24);
  }
  for (const x of F.spats ?? []) {
    const w = `${at}.spats#${x.id}`, f = byId.get(x.who);
    checkKeys(w, x, ["id", "who", "lv", "ages", "both", "st", "with", "not", "text"]);
    if (!f) { errors.push(`${w}.who: 没有这位`); continue; }
    if (x.both && !byId.has(x.both)) errors.push(`${w}.both: 没有这位`);
    ages(`${w}.ages`, x.ages); known(`${w}.st`, x.who, x.st); withs(w, x.with); text(`${w}.text`, x.text, 34);
    if (x.not && !f.mems?.[x.not]) errors.push(`${w}.not: mems 里没有`);
  }
  text(`${at}.peace.text`, F.peace?.text, 30);
  ask(`${at}.peace`, F.peace ?? {});
  for (const [w, k] of sways) consumed.push([w, k]);
  for (const y of callWays) if (!y.startsWith("fk_all_") && !called.has(y)) errors.push(`pursuits/folk.yaml#${y}: folk.yaml 里没有哪位的 calls 收它（整个院子的做法写 fk_all_ 开头）`);
  for (const e of events) {
    const w = `${e.file ?? "events"}#${e.id}`;
    for (const o of e.options ?? []) for (const [who, d] of Object.entries(o.effects?.folk ?? {})) if (!byId.has(who) || !num(d, -30, 30)) errors.push(`${w}.${o.id}.effects.folk: { 谁: 近几分 }，-30 ~ 30`);
    if (!e.folk) continue;
    checkKeys(`${w}.folk`, e.folk, ["who", "st", "no", "lv", "dead"]);
    if (!byId.has(e.folk.who)) { errors.push(`${w}.folk.who: 没有这位`); continue; }
    known(`${w}.folk.st`, e.folk.who, e.folk.st); known(`${w}.folk.no`, e.folk.who, e.folk.no);
    if (!e.folk.dead && !e.options.some((o) => o.effects?.folk || o.effects?.flags?.length)) errors.push(`${w}: 选什么都不动`);
  }
}
const mapDir = join(root, "content", "maps");
const sceneFiles = readdirSync(mapDir).filter((f) => f.endsWith(".yaml")).sort();
const rawScenes = sceneFiles.map((f) => ({ file: f, ...parse(readFileSync(join(mapDir, f), "utf8")) }));
const orderOf = (id) => { const i = SCENE_ORDER.indexOf(id); return i < 0 ? SCENE_ORDER.length + rawScenes.filter((x) => !SCENE_ORDER.includes(x.id)).map((x) => x.id).sort().indexOf(id) : i; };
const scenes = [], zones = [], spots = [], exits = [];
const isNum = (v) => typeof v === "number" && isFinite(v);
for (const sc of rawScenes) {
  const at = `maps/${sc.file}`;
  const { file, ...body } = sc;
  checkKeys(at, body, SCENE_KEYS);
  if (sc.id + ".yaml" !== file) errors.push(`${at}: id 要和文件名一样（${sc.id}）`);
  if (!isNum(sc.width) || sc.width < 800) errors.push(`${at}: width 应为不小于 800 的数`);
  const floors = sc.floors ?? [760];
  if (!Array.isArray(floors) || !floors.length || !floors.every(isNum)) errors.push(`${at}: floors 应为地面高度的列表`);
  for (let i = 1; i < floors.length; i++) if (!(floors[i] - floors[i - 1] > AREA_HEIGHT + 20)) errors.push(`${at}: floors 要从上往下写，相邻两层至少差 ${AREA_HEIGHT + 20}`);
  if (Math.max(...floors) >= SCENE_STRIDE - 100) errors.push(`${at}: 地面太低了（最多 ${SCENE_STRIDE - 100}）`);
  // unlock：写在顶上的条件都要满足；any 是几条路，满足其中一条就开（河对岸：18 岁，或者 15 岁考上了市重点……）
  checkKeys(`${at}.unlock`, sc.unlock, UNLOCK_KEYS);
  if (sc.unlock?.any !== undefined && !(Array.isArray(sc.unlock.any) && sc.unlock.any.length)) errors.push(`${at}.unlock.any: 应为条件的列表`);
  for (const [w, u] of [[`${at}.unlock`, sc.unlock], ...(sc.unlock?.any ?? []).map((u, i) => [`${at}.unlock.any[${i}]`, u])]) {
    if (!u) continue;
    if (w !== `${at}.unlock`) checkKeys(w, u, UNLOCK_ANY_KEYS);
    for (const k of ["flags", "notFlags"]) if (u[k] && !Array.isArray(u[k])) errors.push(`${w}.${k}: 必须是列表`);
    for (const k of ["minAge", "maxAge"]) if (u[k] !== undefined && !isNum(u[k])) errors.push(`${w}.${k}: 必须是数字`);
    for (const f of u.flags ?? []) consumed.push([w, f]);
  }
  const index = orderOf(sc.id);
  const top = index * SCENE_STRIDE;
  const fy = (f, where) => {
    const n = f ?? 0;
    if (!Number.isInteger(n) || n < 0 || n >= floors.length) { errors.push(`${where}: floor 应为 0~${floors.length - 1}`); return top + floors[0]; }
    return top + floors[n];
  };
  const unlock = sc.unlock && Object.keys(sc.unlock).length ? sc.unlock : null;
  if (sc.lodge !== undefined && sc.lodge !== true) errors.push(`${at}.lodge: 只能写 true`);
  if (sc.trade !== undefined && sc.trade !== true) errors.push(`${at}.trade: 只能写 true`);
  if (sc.trip !== undefined && sc.trip !== true) errors.push(`${at}.trip: 只能写 true`);
  if (sc.home !== undefined && (sc.home !== true || sc.unlock)) errors.push(`${at}.home: 只能写 true，也不写 unlock（谁进得去由 server/src/birth.ts 判）`);
  if (sc.seen !== undefined && !(typeof sc.seen === "string" && /^[a-z][a-z0-9_]*$/.test(sc.seen))) errors.push(`${at}.seen: 是一个标记名（小写字母、数字、下划线）`);
  if (sc.seen) produced.add(sc.seen); // 引擎打：来过这张图（server/src/outside.ts → outsideSeen）
  scenes.push({ id: sc.id, name: sc.name ?? sc.id, index, top, width: sc.width, floors: floors.map((y) => top + y), unlock, far: !!sc.far, ...(sc.trip ? { trip: true } : {}), ...(sc.home ? { home: true } : {}), ...(sc.lodge ? { lodge: true } : {}), ...(sc.trade ? { trade: true } : {}), ...(sc.seen ? { seen: sc.seen } : {}) });
  const mine = [];
  for (const ar of sc.areas ?? []) {
    const w = `${at}.areas#${ar.id}`;
    checkKeys(w, ar, AREA_KEYS);
    if (!(Array.isArray(ar.span) && ar.span.length === 2 && ar.span.every(isNum) && ar.span[0] < ar.span[1] && ar.span[0] >= 0 && ar.span[1] <= sc.width)) errors.push(`${w}: span 应为 [起, 止]，在 0~width 里`);
    if (ar.owner && !["qing", "mei"].includes(ar.owner)) errors.push(`${w}: owner 只能是 qing / mei`);
    const y = fy(ar.floor, w);
    for (const o of mine) if (o.floor === (ar.floor ?? 0) && o.span[0] < ar.span[1] && ar.span[0] < o.span[1]) errors.push(`${w}: 和 ${o.id} 在同一层上重叠`);
    mine.push({ id: ar.id, floor: ar.floor ?? 0, span: ar.span });
    const z = { id: ar.id, name: ar.name ?? ar.id, scene: sc.id, floor: ar.floor ?? 0, span: ar.span, rect: [ar.span[0], y - AREA_HEIGHT, ar.span[1] - ar.span[0], AREA_HEIGHT + 20] };
    if (ar.owner) z.owner = ar.owner;
    zones.push(z);
  }
  for (const ex of sc.exits ?? []) {
    const w = `${at}.exits#${ex.id}`;
    checkKeys(w, ex, EXIT_KEYS);
    if (!isNum(ex.at) || ex.at < 0 || ex.at > sc.width) errors.push(`${w}: at 应在 0~width 里`);
    if (!isNum(ex.arrive)) errors.push(`${w}: 需要 arrive（到了那边站在哪）`);
    if (!ex.label) errors.push(`${w}: 需要 label（按钮上写的字，比如「下楼」）`);
    // ride：坐车、过桥路上花掉的分钟，从这一段里扣（world.ts 的 worldExit）。不写就是走过去，不花时间
    if (ex.ride !== undefined && !(Number.isInteger(ex.ride) && ex.ride > 0 && ex.ride <= 240)) errors.push(`${w}: ride 是路上的分钟数（1~240 的整数）`);
    exits.push({ id: `${sc.id}.${ex.id}`, scene: sc.id, at: [ex.at, fy(ex.floor, w)], to: ex.to, arrive: ex.arrive, arriveFloor: ex.arriveFloor ?? 0, label: ex.label, ride: ex.ride ?? 0 });
  }
  for (const sp of sc.spots ?? []) {
    const w = `${at}.spots#${sp.id}`;
    checkKeys(w, sp, SPOT_KEYS);
    const ar = (sc.areas ?? []).find((a) => a.id === sp.area);
    if (!ar) { errors.push(`${w}: 未知 area ${sp.area}`); continue; }
    if (!isNum(sp.at) || sp.at < ar.span[0] || sp.at > ar.span[1]) errors.push(`${w}: at 应是一个数，落在 ${sp.area} 的 span 里`);
    if (sp.owner !== undefined && sp.owner !== ar.owner) errors.push(`${w}: owner 要和 ${sp.area} 的一样（谁家的东西看它在谁家屋里）`);
    // action: x 是 actions: [x] 的简写。两种写法都输出成 actions（规则用）+ action（= 第一个，给旧代码）
    const acts = (sp.actions ?? (sp.action ? [sp.action] : [])).filter((a) => actionIds.has(a) || !PENDING_ACTIONS.includes(a));
    if (acts.length === 0) {
      if ((sp.actions ?? [sp.action]).some((a) => PENDING_ACTIONS.includes(a))) continue; // 只挂着还没加进来的行动：先不放这个点位
      errors.push(`${w}: 需要 action 或 actions`);
    }
    for (const a of acts) if (!actionIds.has(a)) errors.push(`${w}: 未知 action ${a}`);
    // menu 的事只在菜单上点到才做：不能当点位的头一件（旧安装包、影子、机器人不点菜单，做的是头一件）
    if (acts.length && map.actions.find((x) => x.id === acts[0])?.menu) errors.push(`${w}: 头一件 ${acts[0]} 是 menu 的事，换一件当头`);
    spots.push({ id: sp.id, zone: sp.area, scene: sc.id, at: [sp.at, fy(ar.floor, w)], actions: acts, action: acts[0] });
  }
}
for (const p of pursuits.roam.places ?? []) if (!spots.some((s) => s.id === p.sp)) errors.push(`pursuits/roam.yaml#${p.sp}: 没有这个点位`);
for (const [w, y, sel] of pursuitSpots) {
  const hit = spots.filter((s) => (PURSUIT_ANCHORS[sel] ? PURSUIT_ANCHORS[sel].test(s.id) : s.id === sel)).map((s) => s.id);
  if (!hit.length) errors.push(`${w}.spots: 没有点位 "${sel}"（各家的书桌写 "@desk"，放大件的那个角写 "@corner"，做饭的地方写 "@stove"）`);
  const [, kid] = w.split("#"), way = pursuits.list.find((k) => k.id === kid.split(".")[0])?.ways.find((x) => x.id === y.id);
  if (way) for (const id of hit) if (!way.spots.includes(id)) way.spots.push(id);
}
scenes.sort((a, b) => a.index - b.index);
const sceneById = new Map(scenes.map((sc) => [sc.id, sc]));
for (const k of ["building", "street"]) if (!sceneById.has(k)) errors.push(`maps: 缺少 ${k}.yaml（规则代码按这个名字找家和楼下）`);
for (const [kind, list] of [["地点", zones], ["点位", spots]]) {
  const seen = new Set();
  for (const x of list) { if (seen.has(x.id)) errors.push(`maps: ${kind} id 重复 ${x.id}`); seen.add(x.id); }
}
for (const ex of exits) {
  const to = sceneById.get(ex.to);
  if (!to) { errors.push(`maps/${ex.scene}.yaml: 出口 ${ex.id} 通往未知的图 ${ex.to}`); continue; }
  const local = to.floors.map((y) => y - to.top);
  if (!(ex.arriveFloor >= 0 && ex.arriveFloor < local.length)) { errors.push(`maps/${ex.scene}.yaml: 出口 ${ex.id} 的 arriveFloor 超出 ${ex.to} 的层数`); continue; }
  if (ex.arrive < 0 || ex.arrive > to.width) errors.push(`maps/${ex.scene}.yaml: 出口 ${ex.id} 的 arrive 超出 ${ex.to} 的宽度`);
  ex.arrive = [ex.arrive, to.floors[ex.arriveFloor]];
  delete ex.arriveFloor;
}
// 出门才到得了的图（trip）：别的图的出口不许指进来，只有事件的 goto 送得来
for (const ex of exits) if (sceneById.get(ex.to)?.trip) errors.push(`maps/${ex.scene}.yaml: 出口 ${ex.id} 通往 ${ex.to}，那是出门才到得了的图（trip），只有事件的 goto 送得来`);
for (const [where, id] of gotoRefs) if (!sceneById.has(id)) errors.push(`${where}.effects.goto: 没有这张图 ${id}`);
// 坐车回来、在车站下车的（海边、乡下、医院坐车回家）：落脚点 200 像素内有一个坐车的出口（车站）就行，不用一个通回去的出口
const atStation = (ex) => ex.ride > 0 && exits.some((o) => o.scene === ex.to && o.ride > 0 && o.at[1] === ex.arrive[1] && Math.abs(o.at[0] - ex.arrive[0]) <= 200);
// 每个出口都得有回来的路：到了那边，离落脚点不远就有一个通回这张图的出口
for (const ex of exits) {
  if (!Array.isArray(ex.arrive)) continue;
  if (atStation(ex)) continue;
  const back = exits.find((o) => o.scene === ex.to && o.to === ex.scene && o.at[1] === ex.arrive[1] && Math.abs(o.at[0] - ex.arrive[0]) <= 200);
  if (!back) errors.push(`maps/${ex.scene}.yaml: 出口 ${ex.id} 到了 ${ex.to} 那边，落脚点 200 像素内没有回来的出口`);
}
// 同一张图同一层的两个出口要拉开：出口的半径是 110（world.ts 的 SPOT_RADIUS），站在中间两个都够得着就会迷路
const EXIT_GAP = 220;
for (let i = 0; i < exits.length; i++) {
  for (let j = i + 1; j < exits.length; j++) {
    const a = exits[i], b = exits[j];
    if (a.scene === b.scene && a.at[1] === b.at[1] && Math.abs(a.at[0] - b.at[0]) < EXIT_GAP)
      errors.push(`maps/${a.scene}.yaml: 出口 ${a.id} 和 ${b.id} 只隔 ${Math.abs(a.at[0] - b.at[0])}，至少要 ${EXIT_GAP}（两个都够得着）`);
  }
}
for (const [k, l] of Object.entries(birth.lift ?? {})) {
  for (const id of l.to ?? []) if (!exits.some((e) => e.to === id)) errors.push(`birth.lift.${k}.to: 没有一个出口通到 "${id}"`);
  for (const [id, x] of Object.entries(l.stops ?? {})) if (!(l.to ?? []).includes(id) || !isNum(x)) errors.push(`birth.lift.${k}.stops.${id}: 要是 to 里有的图，配一个横坐标`);
}
for (const t of birth.tiers) {
  const sc = sceneById.get(t.home);
  if (!sc) { console.warn(`! birth.tiers#${t.tier}：还没有 ${t.home} 这张图，投到这一等的先住老楼`); continue; }
  if (!sc.home) { errors.push(`maps/${t.home}.yaml: 有人家住这儿，要写 home: true`); continue; }
  for (const r of ["qing", "mei"]) for (const a of ["sleep", "eat"]) if (!spots.some((sp) => sp.action === a && sp.scene === t.home && zones.find((z) => z.id === sp.zone)?.owner === r)) errors.push(`maps/${t.home}.yaml: ${r} 那一户缺 ${a} 的点位（投到这儿的人在这儿醒、在这儿吃）`);
  if (!exits.some((e) => e.scene === t.home && e.to === "street")) errors.push(`maps/${t.home}.yaml: 要有一个走到 street 的出口（两个人在外头碰得上）`);
}
const bedOf = (role) => spots.find((sp) => sp.action === "sleep" && sp.scene === "building" && zones.find((z) => z.id === sp.zone)?.owner === role);
for (const r of ["qing", "mei"]) if (!bedOf(r)) errors.push(`maps/building.yaml: 没有 ${r} 家的床（每天早上从这儿起）`);
map.scenes = scenes;
map.zones = zones;
map.spots = spots;
map.exits = exits;
map.stride = SCENE_STRIDE;
map.size = [Math.max(...scenes.map((s) => s.width)), (Math.max(...scenes.map((s) => s.index)) + 1) * SCENE_STRIDE];
map.spawn = { qing: bedOf("qing")?.at, mei: bedOf("mei")?.at };
const zoneIds = new Set(zones.map((z) => z.id));
// 搭伴往后几回说的句子（together.yaml）：挂到 action.together.more 上
const togetherMore = load("together.yaml") ?? {};
for (const [id, lines] of Object.entries(togetherMore)) {
  const a = map.actions.find((x) => x.id === id);
  if (!a?.together?.text) { errors.push(`together.yaml: ${id} 在 map.yaml 里没有 together.text`); continue; }
  const seen = new Set([a.together.text]);
  a.together.more = (Array.isArray(lines) ? lines : []).map((l, i) => {
    const o = typeof l === "string" ? { text: l } : l ?? {};
    checkKeys(`together.yaml#${id}[${i}]`, o, ["from", "to", "text"]);
    if (typeof o.text !== "string" || !o.text.trim()) errors.push(`together.yaml#${id}[${i}]: 要有 text`);
    if (seen.has(o.text)) errors.push(`together.yaml#${id}[${i}]: 和前面重了`);
    seen.add(o.text);
    const lo = Math.max(o.from ?? 3, a.requires?.minAge ?? 3), hi = Math.min(o.to ?? 99, a.requires?.maxAge ?? 99);
    if (lo > hi) errors.push(`together.yaml#${id}[${i}]: 这个岁数做不了这件事，说不到`);
    return { text: o.text, ...(o.from !== undefined ? { from: o.from } : {}), ...(o.to !== undefined ? { to: o.to } : {}) };
  });
}
map.actions = map.actions.map((a) => {
  checkKeys(`map.actions#${a.id}`, a, ACTION_KEYS);
  checkKeys(`map.actions#${a.id}.requires`, a.requires, ACTION_REQ_KEYS);
  checkKeys(`map.actions#${a.id}.together`, a.together, TOGETHER_KEYS);
  checkDeltas(`map.actions#${a.id}.needs`, a.needs, NEED_KEYS);
  checkDeltas(`map.actions#${a.id}.stats`, a.stats, STAT_KEYS);
  // 带孩子（server/src/family.ts）：kid 只有体魄 / 心智 / 魅力，长孩子不长自己（stats 不写）；要写 kidAge
  if (a.kid !== undefined) {
    checkDeltas(`map.actions#${a.id}.kid`, a.kid, KID_STAT_KEYS);
    if (!Object.values(a.kid ?? {}).some((v) => v > 0)) errors.push(`map.actions#${a.id}.kid: 至少一项是正数`);
    if (Object.keys(a.stats ?? {}).length) errors.push(`map.actions#${a.id}: 带孩子的事长孩子不长自己，不要写 stats`);
    if (!a.requires?.kidAge) errors.push(`map.actions#${a.id}: 带孩子的事要写 requires.kidAge（孩子几岁到几岁做得了）`);
    if (a.quick || a.sleep || a.duty || a.bring) errors.push(`map.actions#${a.id}: 带孩子的事不能是顺手的事、睡觉、日程、带人`);
  } else if (a.requires?.kidAge) errors.push(`map.actions#${a.id}.requires.kidAge: 只有带孩子（kid）的事写`);
  checkDeltas(`map.actions#${a.id}.together.needs`, a.together?.needs, NEED_KEYS);
  checkDeltas(`map.actions#${a.id}.together.bond`, a.together?.bond, BOND_KEYS);
  if (!a.sleep && !a.duty && !(a.minutes > 0)) errors.push(`map.actions#${a.id}: 需要 minutes（睡觉和日程除外）`);
  if (a.stats?.luck) errors.push(`map.actions#${a.id}: 行动不给运气（运气是天生的）`);
  for (const k of ["flags", "notFlags"]) if (a.requires?.[k] && !Array.isArray(a.requires[k])) errors.push(`map.actions#${a.id}.requires.${k}: 必须是列表`);
  // 客户端和服务器都按 hours[0]、hours[1] 读：形状不对的在这里拦下
  if (a.requires?.hours !== undefined) {
    const h = a.requires.hours;
    if (!(Array.isArray(h) && h.length === 2 && h.every((x) => typeof x === "number" && x >= 0 && x <= 1440) && h[0] < h[1])) errors.push(`map.actions#${a.id}.requires.hours: 应为 [起始分钟, 结束分钟]，0~1440，起小于止`);
  }
  for (const f of a.requires?.flags ?? []) consumed.push([`map.actions#${a.id}`, f]);
  if ((a.requires?.flags || a.requires?.notFlags) && (a.sleep || a.duty)) errors.push(`map.actions#${a.id}: 睡觉和日程不能挂标记条件`);
  // bring：标记够的人正在做，对门跟过去也能做，钱由带的人出（server/src/means.ts）
  if (a.bring !== undefined && (a.bring !== true || !a.requires?.flags?.length)) errors.push(`map.actions#${a.id}.bring: 只能写 true，而且要挂 requires.flags（谁带谁）`);
  // 顺手的事当场做完、不占一段：不能是睡觉和日程，也不长属性（长属性的事要花一段时间）
  if (a.quick && (a.sleep || a.duty)) errors.push(`map.actions#${a.id}: 睡觉和日程不能是顺手的事`);
  if (a.quick && Object.keys(a.stats ?? {}).length > 0) errors.push(`map.actions#${a.id}: 顺手的事不长属性，要长属性就去掉 quick`);
  // menu：只在菜单上点到才做（协议 8）。不点菜单的（旧安装包、影子、机器人）永远轮不到它，校准过的活法数不动
  if (a.menu !== undefined && (a.menu !== true || a.sleep || a.duty)) errors.push(`map.actions#${a.id}.menu: 只能写 true，睡觉和日程不能是`);
  // 家里的东西（server/src/home.ts）：requires.home 看点位那一户有没有；buys 是自己攒钱买，钱数就是 home.yaml 的价
  if (a.requires?.home !== undefined) {
    if (!Array.isArray(a.requires.home) || !a.requires.home.length) errors.push(`map.actions#${a.id}.requires.home: 物件 id 的列表`);
    for (const id of a.requires.home ?? []) if (!homeItem.has(id)) errors.push(`map.actions#${a.id}.requires.home: home.yaml 里没有 "${id}"`);
    if (!a.menu) errors.push(`map.actions#${a.id}: 看家里东西的事要写 menu: true（不点菜单的机器人、影子轮不到它，校准的数不动）`);
    if (a.sleep || a.duty || a.bring) errors.push(`map.actions#${a.id}: 睡觉、日程、带人的事不看家里的东西`);
  }
  if (a.buys !== undefined) {
    const it = homeItem.get(a.buys);
    if (!it) errors.push(`map.actions#${a.id}.buys: home.yaml 里没有 "${a.buys}"`);
    else if (!it.buy) errors.push(`map.actions#${a.id}.buys: ${a.buys} 没写 buy（外头没卖的）`);
    else if (a.money !== -it.buy.price) errors.push(`map.actions#${a.id}.money: 要写 -${it.buy.price}（home.yaml 的价）`);
    if (!a.quick || !a.menu) errors.push(`map.actions#${a.id}: 买东西是顺手的事、要写 menu: true`);
    if (a.requires?.home) errors.push(`map.actions#${a.id}: 买东西不写 requires.home`);
  }
  // tie：做够 times 回认下一个门路（人际圈子，server/src/circle.ts）。只能是菜单上点的事（机器人、影子不走动），门路得在 circle.yaml 里
  if (a.tie !== undefined) {
    checkKeys(`map.actions#${a.id}.tie`, a.tie, ["flag", "times"]);
    if (!circleTieIds.has(a.tie?.flag)) errors.push(`map.actions#${a.id}.tie.flag: circle.yaml 的 ties 里没有 "${a.tie?.flag}"`);
    if (!(Number.isInteger(a.tie?.times) && a.tie.times >= 2 && a.tie.times <= 12)) errors.push(`map.actions#${a.id}.tie.times: 2~12 的整数（做几回认下）`);
    if (!a.menu) errors.push(`map.actions#${a.id}.tie: 攒门路的事要写 menu: true（机器人、影子、旧安装包不走动，校准过的数不动）`);
    if (a.quick || a.sleep || a.duty) errors.push(`map.actions#${a.id}.tie: 顺手的事、睡觉、日程不攒门路`);
    else produced.add(a.tie.flag);
  }
  // 楼顶影戏班：一步只结算一回，做完后换菜单。
  if (a.puppet !== undefined) {
    const at = `map.actions#${a.id}.puppet`;
    const step = a.puppet;
    checkKeys(at, step, ["flag", "share", "hint", "text"]);
    if (!a.menu || a.quick || a.duty || a.sleep || a.learns || a.tie || a.buys || a.kid || a.bring)
      errors.push(`${at}: 排戏是菜单上单独的一回正经事`);
    if (!a.id.startsWith("puppet_") || step?.flag !== a.id) errors.push(`${at}: 个人标记为这个行动的 id（puppet_ 开头）`);
    if (step?.flag) produced.add(step.flag);
    checkPairFlags(at, step?.share);
    for (const [key, max] of [["hint", 14], ["text", 44]]) {
      if (!step?.[key] || typeof step[key] !== "string" || [...step[key]].length > max) errors.push(`${at}.${key}: 要写一段不超过 ${max} 字的话`);
    }
    if (["puppet_show", "puppet_return", "puppet_finish"].includes(a.id) && !a.together?.text)
      errors.push(`${at}: 两人同台要有搭伴的那句话`);
    if (a.id === "puppet_return") produced.add("p_puppet_encore");
  }
  // learns：上一回课记一回，上满了（要考的考过了）学到手一样本事（server/src/skill.ts）。学费写在 skills.yaml，头一回交
  if (a.learnFree !== undefined && (a.learnFree !== true || !a.learns)) errors.push(`map.actions#${a.id}.learnFree: 只能写 true，而且只能写在带 learns 的行动上`);
  if (a.learns !== undefined) {
    if (!skillById.has(a.learns)) errors.push(`map.actions#${a.id}.learns: skills.yaml 里没有 "${a.learns}"`);
    if (a.quick || a.sleep || a.duty || a.kid || a.buys || a.tie) errors.push(`map.actions#${a.id}.learns: 上课不能是顺手的事、睡觉、日程，也不和带孩子、买东西、攒门路写在一件事上`);
    // 带着对门去的课（bring）：被带去的人也跟着学。得是不另收学费的（本事的 fee 是 0，或者这件事写了 learnFree），不然等于替人报了名
    if (a.bring && !a.learnFree && skillById.get(a.learns)?.fee > 0) errors.push(`map.actions#${a.id}.learns: 带着对门去的课不能另收学费（写 learnFree: true）`);
    skillTaught.add(a.learns);
  }
  return {
    id: a.id, label: a.label, minutes: a.minutes ?? 0, quick: !!a.quick, sleep: !!a.sleep, duty: !!a.duty,
    requires: a.requires ?? {}, needs: a.needs ?? {}, stats: a.stats ?? {}, money: a.money ?? 0,
    together: a.together ? { needs: a.together.needs ?? {}, bond: a.together.bond ?? {}, text: a.together.text ?? "", ...(a.together.more ? { more: a.together.more } : {}) } : null,
    bring: !!a.bring, menu: !!a.menu,
    ...(a.kid ? { kid: a.kid } : {}),
    ...(a.buys ? { buys: a.buys } : {}),
    ...(a.tie ? { tie: { flag: a.tie.flag, times: a.tie.times } } : {}),
    ...(a.learns ? { learns: a.learns } : {}),
    ...(a.learnFree ? { learnFree: true } : {}),
    ...(a.puppet ? { puppet: a.puppet } : {}),
  };
});
// ---------- 接话（duet.yaml）：搭上了 / 回话 ----------
// 「搭上了」按事件 id 写在 duet.yaml 里（不改事件文件），这里挂到事件的 catches 上。
const duetRaw = load("duet.yaml") ?? {};
const len = (t) => [...String(t ?? "")].length;
const needText = (where, t, max) => {
  if (!t || typeof t !== "string") errors.push(`${where}: 缺少文字`);
  else if (len(t) > max) errors.push(`${where}: ${len(t)} 字，超过 ${max} 字（${t}）`);
};
checkKeys("duet.yaml", duetRaw, ["aside", "catches", "echo", "epitaph", "gate", "talk", "tandem", "wait", "walk"]);
const eventById = new Map(events.map((e) => [e.id, e]));
for (const ev of events) ev.catches = [];
let catchCount = 0;
for (const [eventId, list] of Object.entries(duetRaw.catches ?? {})) {  // 主线的也能挂
  const ev = eventById.get(eventId) ?? story.events.find((e) => e.id === eventId);
  if (!ev) { errors.push(`duet.catches#${eventId}: 没有这个事件`); continue; }
  if (ev.kind !== "mirror") { errors.push(`duet.catches#${eventId}: 只有 mirror 事件才有「搭上了」`); continue; }
  const optionIds = new Set(ev.options.map((o) => o.id));
  const pairs = new Set();
  for (const [i, c] of (list ?? []).entries()) {
    const at = `duet.catches#${eventId}[${i}]`;
    checkKeys(at, c, ["pair", "text", "memory", "bond", "flags"]);
    if (!Array.isArray(c.pair) || c.pair.length !== 2 || c.pair[0] === c.pair[1]) { errors.push(`${at}: pair 应为两个不同的选项 id`); continue; }
    for (const o of c.pair) if (!optionIds.has(o)) errors.push(`${at}: 事件里没有选项 ${o}`);
    const key = [...c.pair].sort().join("+");
    if (pairs.has(key)) errors.push(`${at}: 这一对写了两遍`);
    pairs.add(key);
    needText(`${at}.text`, c.text, 48);
    if (c.memory != null) needText(`${at}.memory`, c.memory, 8);
    checkDeltas(`${at}.bond`, c.bond, BOND_KEYS);
    (ev.catches ??= []).push({ pair: c.pair, text: c.text, memory: c.memory ?? null, bond: c.bond ?? {}, flags: checkPairFlags(at, c.flags) });
    catchCount++;
  }
}
const duetTexts = (name, keys) => {
  checkKeys(`duet.${name}`, duetRaw[name], keys.concat(name === "epitaph" ? ["last"] : []));
  const out = {};
  for (const k of keys) { needText(`duet.${name}.${k}`, duetRaw[name]?.[k], 40); out[k] = duetRaw[name]?.[k] ?? ""; }
  return out;
};
const duetTexts2 = (at, obj, keys) => {
  checkKeys(`duet.${at}`, obj, keys);
  const out = {};
  for (const k of keys) { needText(`duet.${at}.${k}`, obj?.[k], 40); out[k] = obj?.[k] ?? ""; }
  return out;
};
const duet = {
  echo: duetTexts("echo", ["ask", "res", "catch", "miss", "like", "unlike", "knew", "kept", "told"]),
  epitaph: duetTexts("epitaph", ["know", "shadow"]),
  // 关口上的拉一把 / 没拉上 / 重逢（server/src/pull.ts）。回忆的名字和搭上了一样 8 字以内
  // 一起走的时候街坊说的（client/scripts/world/folks.gd）
  walk: { folks: duetRaw.walk?.folks ?? {} },
  // 插一手（server/src/aside.ts）
  aside: { bond: duetRaw.aside?.bond ?? {}, lines: duetTexts2("aside.lines", duetRaw.aside?.lines, ["heed", "defy", "let", "bar"]), epitaph: duetRaw.aside?.epitaph },
  gate: duetTexts("gate", ["pull", "money", "miss", "reunion", "pullMemory", "moneyMemory", "reunionMemory"]),
};
for (const k of ["pullMemory", "moneyMemory", "reunionMemory"]) needText(`duet.gate.${k}`, duet.gate[k], 8);
// 一二三（server/src/tandem.ts）：数得多齐算齐、最多数几回，和卡上多出来的几句
{
  const t = duetRaw.tandem ?? {};
  checkKeys("duet.tandem", t, ["tight", "ok", "tries", "tightSync", "lines"]);
  if (!(Number.isInteger(t.tight) && Number.isInteger(t.ok) && t.tight > 0 && t.ok > t.tight && t.ok <= 1000)) errors.push("duet.tandem: tight / ok 是毫秒，0 < tight < ok <= 1000");
  if (!(Number.isInteger(t.tries) && t.tries >= 1 && t.tries <= 5)) errors.push("duet.tandem.tries: 最多数几回，1~5");
  if (!(typeof t.tightSync === "number" && t.tightSync >= 0 && t.tightSync <= 3)) errors.push("duet.tandem.tightSync: 0~3");
  duet.tandem = { tight: t.tight, ok: t.ok, tries: t.tries, tightSync: t.tightSync, lines: duetTexts2("tandem.lines", t.lines, ["tight", "again", "shadow"]) };
  // 等：先到的那个人等了多久。三档，一档一句（{a} 是等的那个，{b} 是后到的）
  const w = duetRaw.wait ?? {};
  checkKeys("duet.wait", w, ["secs", "lines", "close", "memory"]);
  if (!(Array.isArray(w.secs) && w.secs.length === 3 && w.secs.every((x, i) => Number.isInteger(x) && x > (i ? w.secs[i - 1] : 0)))) errors.push("duet.wait.secs: 三个从小到大的秒数（先到一步 / 等了一阵 / 等了很久）");
  if (!(Array.isArray(w.lines) && w.lines.length === 3)) errors.push("duet.wait.lines: 三句，和 secs 一一对上");
  else w.lines.forEach((l, i) => needText(`duet.wait.lines[${i}]`, l, 40));
  if (!(typeof w.close === "number" && w.close >= 0 && w.close <= 2)) errors.push("duet.wait.close: 0~2");
  needText("duet.wait.memory", w.memory, 8);
  duet.wait = { secs: w.secs ?? [15, 60, 240], lines: w.lines ?? ["", "", ""], close: w.close ?? 0, memory: w.memory ?? "" };
}
// 商量着来（server/src/talk.ts）：哪些事挂牌子在 talk.yaml，卡上的话和各添多少在 duet.yaml 的 talk
{
  const t = duetRaw.talk ?? {}, many = (k) => {
    const list = t.lines?.[k];
    if (!Array.isArray(list) || list.length < 2) errors.push(`duet.talk.lines.${k}: 至少两句，轮着说`);
    else list.forEach((x, i) => needText(`duet.talk.lines.${k}[${i}]`, x, 30));
    return list ?? [""];
  };
  checkKeys("duet.talk", t, ["bond", "lines", "memory", "epitaph"]);
  checkKeys("duet.talk.bond", t.bond, ["agree", "yield", "fist", "found"]);
  for (const k of ["agree", "yield", "fist", "found"]) checkDeltas(`duet.talk.bond.${k}`, t.bond?.[k], BOND_KEYS);
  checkKeys("duet.talk.lines", t.lines, ["agree", "yield", "fist", "tie", "caught", "wronged", "sly", "soft"]);
  const one = (k) => { needText(`duet.talk.lines.${k}`, t.lines?.[k], 36); return t.lines?.[k] ?? ""; };
  needText("duet.talk.memory", t.memory, 8);
  duet.talk = {
    bond: { agree: t.bond?.agree ?? {}, yield: t.bond?.yield ?? {}, fist: t.bond?.fist ?? {}, found: t.bond?.found ?? {} },
    lines: { agree: many("agree"), yield: many("yield"), fist: many("fist"), tie: many("tie"), caught: one("caught"), wronged: one("wronged"), sly: one("sly"), soft: one("soft") },
    memory: t.memory, epitaph: duetTexts2("talk.epitaph", t.epitaph, ["gave", "fists", "sly"]),
  };
  const raw = load("talk.yaml") ?? {}, listed = new Set();
  checkKeys("talk.yaml", raw, ["agree"]);
  for (const id of Object.values(raw.agree ?? {}).flat(2)) {
    const ev = eventById.get(id) ?? story.events.find((e) => e.id === id), at = `talk.agree#${id}`;
    if (!ev) { errors.push(`${at}: 没有这个事件`); continue; }
    if (listed.has(id)) errors.push(`${at}: 写了两遍`);
    listed.add(id);
    if (ev.kind !== "mirror" || ev.tandem || ev.talk || ev.anyone || ev.duo) { errors.push(`${at}: 只有默契事挂得了；一二三、双人戏、一人半句、猜拳、一个人选了就算数的都不行`); continue; }
    if (ev.catches?.length) errors.push(`${at}: 有「搭上了」的事不挂（商量着来就没有一抛一接了）`);
    for (const o of ev.options) {
      if ((o.effects.bond.close ?? 0) < 0) errors.push(`${at}.${o.id}: 会掉亲近的选项不许商量（那一下的分量在 TA 自己转了身）`);
      if (o.effects.goto || o.effects.tagAlong) errors.push(`${at}.${o.id}: 要出门的不挂（商量完两个人都走了，家里没人）`);
      if (o.id === "knock") errors.push(`${at}.${o.id}: 敲三下的不挂`);
    }
    if (ev.options.filter((o) => !o.cost && !o.requires?.flags?.length && !o.requires?.notFlags?.length).length < 2) errors.push(`${at}: 至少两项是两个人都走得了的`);
    ev.talk = "agree";
  }
}
checkKeys("duet.aside", duetRaw.aside, ["bond", "lines", "epitaph"]);
checkKeys("duet.walk", duetRaw.walk, ["folks"]);
for (const st of STAGES) {
  const list = duet.walk.folks[st];
  if (!Array.isArray(list) || list.length < 3) errors.push(`duet.walk.folks.${st}: 至少 3 句`);
  else list.forEach((t, i) => needText(`duet.walk.folks.${st}[${i}]`, t, 24));
}
needText("duet.aside.epitaph", duet.aside.epitaph, 40);
for (const k of ["heed", "let"]) checkDeltas(`duet.aside.bond.${k}`, duet.aside.bond[k], BOND_KEYS);
duet.epitaph.last = (duetRaw.epitaph?.last ?? []).map((l, i) => {
  needText(`duet.epitaph.last[${i}]`, l.text, 40);
  if (typeof l.minRate !== "number") errors.push(`duet.epitaph.last[${i}]: 需要 minRate`);
  return { minRate: l.minRate ?? 0, text: l.text ?? "" };
});
if (duet.epitaph.last.length === 0 || duet.epitaph.last.at(-1).minRate !== 0) errors.push("duet.epitaph.last: 最后一条的 minRate 必须是 0（兜底）");

// ---------- 写信（letters.yaml）：两个人分在外地和河畔里，靠信 ----------
const lettersRaw = load("letters.yaml") ?? {};
checkKeys("letters.yaml", lettersRaw, ["lines", "ends", "crossed"]);
const letters = { lines: {}, ends: [], crossed: lettersRaw.crossed ?? "" };
needText("letters.crossed", lettersRaw.crossed, 30);
const trackIds = new Set(load("tracks.yaml").map((t) => t.id));
for (const [k, list] of Object.entries(lettersRaw.lines ?? {})) {
  if (k !== "work" && k !== "home" && !trackIds.has(k)) errors.push(`letters.lines.${k}: 不是路线 id，也不是 work / home`);
  if (!Array.isArray(list) || list.length < 4) { errors.push(`letters.lines.${k}: 至少四句（一封信用两句，轮着用）`); continue; }
  list.forEach((t, i) => needText(`letters.lines.${k}[${i}]`, t, 24));
  letters.lines[k] = list;
}
for (const k of ["work", "home"]) if (!letters.lines[k]) errors.push(`letters.lines: 缺少 ${k}（兜底的那一组）`);
letters.ends = (lettersRaw.ends ?? []).map((e, i) => {
  checkKeys(`letters.ends[${i}]`, e, ["text", "in"]);
  needText(`letters.ends[${i}]`, e.text, 14);
  if (e.in !== undefined && e.in !== "away" && e.in !== "home") errors.push(`letters.ends[${i}].in: 只能是 away 或 home`);
  return { text: e.text ?? "", in: e.in ?? null };
});
for (const side of ["away", "home"]) if (!letters.ends.some((e) => e.in === null || e.in === side)) errors.push(`letters.ends: ${side} 那边没有能用的结尾`);

for (const ev of events) if (ev.where && !zoneIds.has(ev.where)) errors.push(`${ev.id}: where 未知地点 ${ev.where}`);
for (const ev of events) if (ev.where && ev.where.startsWith("home_") && ev.kind === "mirror") errors.push(`${ev.id}: mirror 不能放在某一家屋里（${ev.where}）`);

// ---------- 人生路线 ----------
const spotById = new Map(map.spots.map((sp) => [sp.id, sp]));
const tracks = (load("tracks.yaml") ?? []).map((t) => {
  const at = `tracks#${t.id ?? "?"}`;
  checkKeys(at, t, TRACK_KEYS);
  if (!t.id || !t.label) errors.push(`${at}: 需要 id 和 label`);
  checkRequires(at, t.requires, TRACK_REQ_KEYS);
  const checkDuty = (key, d) => {
    checkKeys(`${at}.${key}`, d, DUTY_KEYS);
    const sp = spotById.get(d.spot);
    if (!sp) errors.push(`${at}.${key}: 未知点位 ${d.spot}`);
    else if (!sp.actions.some((a) => map.actions.find((x) => x.id === a)?.duty)) errors.push(`${at}.${key}: 点位 ${d.spot} 上没有日程行动（actions 里要有 duty）`);
    if (!(Array.isArray(d.arrive) && d.arrive.length === 2 && d.arrive[0] < d.arrive[1] && d.arrive[1] < d.until)) errors.push(`${at}.${key}: 需要 arrive: [从, 到] 且早于 until`);
    if (!d.label) errors.push(`${at}.${key}: 需要 label`);
    checkDeltas(`${at}.${key}.needs`, d.needs, NEED_KEYS);
    checkDeltas(`${at}.${key}.stats`, d.stats, STAT_KEYS);
    return { label: d.label, spot: d.spot, arrive: d.arrive, until: d.until, needs: d.needs ?? {}, stats: d.stats ?? {}, money: d.money ?? 0 };
  };
  const d = t.duty;
  // restDuty：歇着的日子也有的那一段（清贫人家的孩子看一上午摊，docs/MEANS.md 第八节）。只能写在有 duty 的路上
  if (t.restDuty && !d) errors.push(`${at}.restDuty: 只能写在有 duty 的路上`);
  return {
    id: t.id, label: t.label, requires: t.requires ?? {}, group: t.group ?? null,
    duty: d ? checkDuty("duty", d) : null,
    ...(t.restDuty ? { restDuty: checkDuty("restDuty", t.restDuty) } : {}),
  };
});
// rules.daily.flagDuty：{ 标记: { minAge?, maxAge?, until?, label?, rest? } }（server/src/outside.ts → outsideFlagDuty）
for (const [f, x] of Object.entries(rules?.daily?.flagDuty ?? {})) {
  const at = `rules.daily.flagDuty.${f}`;
  consumed.push([at, f]);
  if (x == null || typeof x !== "object" || Array.isArray(x)) { errors.push(`${at}: 应为 { minAge?, maxAge?, until?, label?, rest? }`); continue; }
  checkKeys(at, x, ["minAge", "maxAge", "until", "label", "rest"]);
  for (const k of ["minAge", "maxAge"]) if (x[k] !== undefined && !(Number.isInteger(x[k]) && x[k] >= 0)) errors.push(`${at}.${k}: 是岁数`);
  if (x.until !== undefined && !(Number.isInteger(x.until) && x.until > DAY_FROM && x.until <= DAY_TO)) errors.push(`${at}.until: 上学的日子拖到几点，${DAY_FROM}~${DAY_TO} 的分钟数`);
  if (x.label !== undefined && !(typeof x.label === "string" && x.label)) errors.push(`${at}.label: 是一句话`);
  if (x.until === undefined && x.rest === undefined) errors.push(`${at}: until 和 rest 至少写一个（不然什么也不变）`);
  if ((x.until === undefined) !== (x.label === undefined)) errors.push(`${at}: until 和 label 一起写（拖到傍晚，日程上的字也要换）`);
  if (x.rest !== undefined) {
    const d = x.rest;
    checkKeys(`${at}.rest`, d, DUTY_KEYS);
    const sp = spotById.get(d?.spot);
    if (!sp) errors.push(`${at}.rest: 未知点位 ${d?.spot}`);
    else if (!sp.actions.some((a) => map.actions.find((y) => y.id === a)?.duty)) errors.push(`${at}.rest: 点位 ${d.spot} 上没有日程行动（actions 里要有 duty）`);
    if (!(Array.isArray(d?.arrive) && d.arrive.length === 2 && d.arrive[0] < d.arrive[1] && d.arrive[1] < d.until)) errors.push(`${at}.rest: 需要 arrive: [从, 到] 且早于 until`);
    if (!d?.label) errors.push(`${at}.rest: 需要 label`);
    checkDeltas(`${at}.rest.needs`, d?.needs, NEED_KEYS);
    checkDeltas(`${at}.rest.stats`, d?.stats, STAT_KEYS);
    if (d && typeof d === "object") x.rest = { label: d.label, spot: d.spot, arrive: d.arrive, until: d.until, needs: d.needs ?? {}, stats: d.stats ?? {}, money: d.money ?? 0 };
  }
}
if (tracks.length === 0 || Object.keys(tracks.at(-1).requires).length > 0) errors.push("tracks.yaml: 最后一条是兜底的路，不能有 requires");
if (new Set(tracks.map((t) => t.id)).size !== tracks.length) errors.push("tracks.yaml: id 重复");
const milestones = events.filter((e) => e.kind === "milestone");
// 锁上那句按标记换（rules.yaml 的 locks）：关口选项的 notFlags 拦的正是这个人身上的这个标记，锁上写那一句，不写选项自己的 lock。
// 殷实人家的路给别的人家看是「家里没有这层关系」，给家里断了的人看是「家里已经不管你了」。写了 hide 的不挂：断了的人照旧看不见
for (const m of milestones) for (const o of m.options) {
  if (o.hide) continue;
  const fl = Object.entries(rules?.locks ?? {}).filter(([f]) => (o.requires?.notFlags ?? []).includes(f)).map(([flag, text]) => ({ flag, text }));
  if (fl.length) o.flagLocks = fl;
}
const ownMilestones = milestones.filter((e) => e.kidAge === undefined);
if (new Set(ownMilestones.map((e) => e.age)).size !== ownMilestones.length) errors.push("milestones: 同一个年纪只能有一个关口");
const kidGates = milestones.filter((e) => e.kidAge !== undefined);
if (new Set(kidGates.map((e) => e.kidAge)).size !== kidGates.length) errors.push("milestones: 孩子的同一个岁数只能有一道关口");
// 每个关口都要有一条谁都走得了的路：不带线、不要钱、不看标记。没有的话，属性低的人到了这一关无路可走
const hasKeys = (x) => !!x && Object.values(x).some((v) => (Array.isArray(v) ? v.length > 0 : v != null));
for (const ev of milestones) {
  if (!ev.options.some((o) => !o.min && !o.cost && !hasKeys(o.requires))) errors.push(`milestones#${ev.id}: 至少要有一个不带 min / cost / requires 的选项（兜底的路）`);
}

// ---------- 心愿（wishes.yaml，规则在 server/src/wish.ts，说明见 docs/WISH.md） ----------
// 退了休以后心里还搁着的几桩事：从这辈子留下的标记里来，去做某几样事做够几段就了了。了了打标记 wish_<id>。
const WISH_KEYS = ["id", "title", "from", "any", "pair", "acts", "where", "need", "done", "alone", "left", "memory"];
const wishesRaw = load("wishes.yaml") ?? {};
checkKeys("wishes.yaml", wishesRaw, ["fromAge", "first", "most", "specific", "mood", "close", "wishes"]);
const wishes = {
  fromAge: wishesRaw.fromAge ?? 60,
  first: wishesRaw.first ?? 3,
  most: wishesRaw.most ?? 5,
  specific: wishesRaw.specific ?? 2,
  mood: wishesRaw.mood ?? 0,
  close: wishesRaw.close ?? 0,
  list: (wishesRaw.wishes ?? []).map((k, i) => {
    const at = `wishes#${k.id ?? i}`;
    checkKeys(at, k, WISH_KEYS);
    if (!/^[a-z]+$/.test(k.id ?? "")) errors.push(`${at}: id 只用小写字母（标记是 wish_<id>）`);
    const texts = [["title", 12], ["from", 22], ["where", 6], ["done", 30], ["left", 20], ["memory", 8]];
    if (k.pair) texts.push(["alone", 30]);
    for (const [key, max] of texts) {
      if (!k[key] || typeof k[key] !== "string") errors.push(`${at}.${key}: 缺少文字`);
      else if ([...k[key]].length > max) errors.push(`${at}.${key}: ${[...k[key]].length} 字，超过 ${max} 字（${k[key]}）`);
    }
    if (!k.pair && k.alone !== undefined) errors.push(`${at}.alone: 只有 pair 的心愿才写（对门不在了，一个人了了的那一句）`);
    for (const key of ["title", "from", "done", "alone", "left", "memory"]) {
      if (/[他她]/.test(String(k[key] ?? ""))) errors.push(`${at}.${key}: 不写他 / 她（${k[key]}）`);
      if (/\d{4}|[一二三四五六七八九〇零]{4}年/.test(String(k[key] ?? ""))) errors.push(`${at}.${key}: 不写年份`);
    }
    if (!(Number.isInteger(k.need) && k.need >= 2 && k.need <= 4)) errors.push(`${at}.need: 2~4 的整数（要几段）`);
    if (k.pair !== undefined && typeof k.pair !== "boolean") errors.push(`${at}.pair: 写 true / false`);
    if (k.any !== undefined && !(Array.isArray(k.any) && k.any.length)) errors.push(`${at}.any: 写成标记的列表；谁都可能有的就不写`);
    for (const f of k.any ?? []) consumed.push([`${at}.any`, f]);
    const acts = Array.isArray(k.acts) ? k.acts : [];
    if (!acts.length) errors.push(`${at}.acts: 至少写一样要去做的事`);
    let lasting = false;
    for (const id of acts) {
      const a = map.actions.find((x) => x.id === id);
      if (!a) { errors.push(`${at}.acts: map.yaml 里没有行动 "${id}"`); continue; }
      if (a.quick || a.sleep || a.duty) errors.push(`${at}.acts: "${id}" 是顺手的事、睡觉或日程，不能当心愿`);
      const rq = a.requires ?? {};
      if (rq.maxAge !== undefined && rq.maxAge < wishesRaw.fromAge) errors.push(`${at}.acts: "${id}" 到 ${rq.maxAge} 岁就做不了了，退了休的人做不了`);
      if (k.pair && !a.together) errors.push(`${at}.acts: "${id}" 不能搭伴，pair 的心愿做不成`);
      // 这样事老了一直做得了：不带 maxAge；要标记的话得是这桩心愿自己的 any 里的（有这桩心愿的人不一定个个带着，所以 any 只有它一个才算）
      const needsFlag = (rq.flags ?? []).filter((f) => !((k.any ?? []).length === 1 && k.any[0] === f));
      if (rq.maxAge === undefined && !needsFlag.length && !(rq.notFlags ?? []).length && !rq.home) lasting = true;
    }
    if (acts.length && !lasting) errors.push(`${at}.acts: 至少要有一样老了一直做得了的事（不带 maxAge、不另要标记），不然这桩心愿到了八十岁就没法了`);
    produced.add(`wish_${k.id}`);
    return { id: k.id, title: k.title, from: k.from, any: k.any ?? [], pair: !!k.pair, acts, where: k.where, need: k.need, done: k.done, alone: k.alone ?? null, left: k.left, memory: k.memory };
  }),
};
if (new Set(wishes.list.map((k) => k.id)).size !== wishes.list.length) errors.push("wishes.yaml: id 重复");
if (!(Number.isInteger(wishes.fromAge) && wishes.fromAge >= 45)) errors.push("wishes.yaml: fromAge 是从几岁起有心愿（45 以上的整数）");
if (!(Number.isInteger(wishes.first) && wishes.first >= 1 && Number.isInteger(wishes.most) && wishes.most >= wishes.first)) errors.push("wishes.yaml: first 是头一回给几桩，most 是一辈子最多几桩（most ≥ first ≥ 1）");
if (!(Number.isInteger(wishes.specific) && wishes.specific >= 0 && wishes.specific <= wishes.first)) errors.push("wishes.yaml: specific 是头一回里从这辈子留下的事里来的最多几桩（0 ~ first）");
{
  // 谁都可能有的要够凑：一个什么标记都没有、对门也不在了的人，也得凑得齐 most 桩
  const open = wishes.list.filter((k) => !k.any.length);
  if (open.length < wishes.most) errors.push(`wishes.yaml: 谁都可能有的心愿只有 ${open.length} 桩，凑不齐 most（${wishes.most}）`);
  if (!open.some((k) => k.pair)) errors.push("wishes.yaml: 谁都可能有的里面至少要有一桩 pair 的（和对门一块儿做）");
}

// ---------- 拉钩（promises.yaml，规则在 server/src/promise.ts，说明见 docs/PROMISE.md） ----------
// 每个阶段可以和对门拉一回钩；兑不兑得上只读存档里已经有的东西（标记、亲近、远近、搭伴的回数、住在哪）。
const PROMISE_KEYS = ["id", "stage", "title", "text", "how", "due", "when", "keep", "boost", "not", "homes", "kept", "missed", "gone", "memory"];
const PROMISE_KEEP = ["flags", "notFlags", "minClose", "maxDistance", "together", "home", "city"];
const PROMISE_STAGES = ["childhood", "teen", "young", "middle"];
const promisesRaw = load("promises.yaml") ?? {};
checkKeys("promises.yaml", promisesRaw, ["mood", "close", "gone", "stages", "promises"]);
const promises = {
  mood: promisesRaw.mood ?? 0,
  close: promisesRaw.close ?? 0,
  gone: promisesRaw.gone ?? "",
  stages: {},
  list: [],
};
{
  // 一个岁数有没有日子落得上（童年少年青年每岁都有，中年三年一个，老年五年一个）：和 server/src/sim.ts 的 STAGE_TABLE 一个算法
  const PROMISE_TABLE = [["childhood", 3, 9, 1], ["teen", 12, 6, 1], ["young", 18, 12, 1], ["middle", 30, 10, 3], ["old", 60, 60, 5]];
  const stageOfAge = (age) => { for (const [st, from, n, step] of PROMISE_TABLE) if (age >= from && age < from + n * step && (age - from) % step === 0) return st; return null; };
  const text = (at, v, max) => {
    if (!v || typeof v !== "string") return errors.push(`${at}: 缺少文字`);
    if ([...v].length > max) errors.push(`${at}: ${[...v].length} 字，超过 ${max} 字（${v}）`);
    if (/[他她]/.test(v)) errors.push(`${at}: 不写他 / 她（${v}）`);
    if (/\d{4}|[一二三四五六七八九〇零]{4}年/.test(v)) errors.push(`${at}: 不写年份`);
  };
  if (!(isNum(promises.mood) && promises.mood >= 0 && promises.mood <= 15)) errors.push("promises.yaml: mood 是兑上那天的心情（0 ~ 15）");
  if (!(isNum(promises.close) && promises.close >= 0 && promises.close <= 5)) errors.push("promises.yaml: close 是兑上那天的亲近（0 ~ 5；再多就成了刷亲近的门路）");
  text("promises.yaml.gone", promises.gone, 30);
  for (const [st, r] of Object.entries(promisesRaw.stages ?? {})) {
    const at = `promises.yaml.stages.${st}`;
    if (!PROMISE_STAGES.includes(st)) { errors.push(`${at}: 只有 ${PROMISE_STAGES.join(" / ")} 拉钩（老了有心愿）`); continue; }
    checkKeys(at, r, ["from", "turns"]);
    if (!(Number.isInteger(r?.from) && stageOfAge(r.from) === st)) errors.push(`${at}.from: 得是这个阶段里日子落得上的岁数`);
    if (!(Number.isInteger(r?.turns) && r.turns >= 1 && r.turns <= 12)) errors.push(`${at}.turns: 摆几个日子（1 ~ 12 的整数）`);
    promises.stages[st] = { from: r?.from ?? 0, turns: r?.turns ?? 1 };
  }
  for (const [i, k] of (promisesRaw.promises ?? []).entries()) {
    const at = `promises#${k.id ?? i}`;
    checkKeys(at, k, PROMISE_KEYS);
    if (!/^[a-z_]+$/.test(k.id ?? "")) errors.push(`${at}: id 只用小写字母和下划线`);
    if (!promises.stages[k.stage]) errors.push(`${at}.stage: "${k.stage}" 这个阶段不拉钩（promises.yaml 的 stages 里没有）`);
    for (const [key, max] of [["title", 8], ["text", 30], ["how", 18], ["kept", 30], ["memory", 8]]) text(`${at}.${key}`, k[key], max);
    if (k.gone !== undefined) text(`${at}.gone`, k.gone, 30);
    const keep = k.keep ?? {};
    checkKeys(`${at}.keep`, keep, PROMISE_KEEP);
    const bare = !Object.keys(keep).length; // 只看两个人都在
    if (bare) {
      if (k.missed !== undefined) errors.push(`${at}.missed: 这个钩只看两个人都在，没兑上只有「人不齐了」一种，写 gone`);
      if (k.gone === undefined) errors.push(`${at}.gone: 只看两个人都在的钩要写自己的 gone`);
      if (k.when !== "at") errors.push(`${at}.when: 只看两个人都在的钩得是 at（到那个岁数那天看）`);
    } else text(`${at}.missed`, k.missed, 30);
    for (const key of ["flags", "notFlags"]) {
      if (keep[key] === undefined) continue;
      if (!(Array.isArray(keep[key]) && keep[key].length)) errors.push(`${at}.keep.${key}: 写成标记的列表`);
      else for (const f of keep[key]) consumed.push([`${at}.keep.${key}`, f]);
    }
    if (keep.minClose !== undefined && !(isNum(keep.minClose) && keep.minClose > 0 && keep.minClose <= 100)) errors.push(`${at}.keep.minClose: 亲近不低于多少（1 ~ 100）`);
    if (keep.maxDistance !== undefined && !(Number.isInteger(keep.maxDistance) && keep.maxDistance >= 0 && keep.maxDistance <= 4)) errors.push(`${at}.keep.maxDistance: 远近不高于多少（0 ~ 4 的整数）`);
    if (keep.together !== undefined && !(Number.isInteger(keep.together) && keep.together >= 1 && keep.together <= 40)) errors.push(`${at}.keep.together: 拉钩以后再搭伴几回（1 ~ 40 的整数）`);
    if (keep.together !== undefined && k.when !== "by") errors.push(`${at}.keep.together: 数回数的钩得是 by（够了那天就兑上）`);
    if (keep.home !== undefined && keep.home !== true) errors.push(`${at}.keep.home: 只写 true（两个人都还住在楼里自己家）`);
    if (keep.city !== undefined && keep.city !== true) errors.push(`${at}.keep.city: 只写 true（两个人都没去外地）`);
    if (k.when !== "by" && k.when !== "at") errors.push(`${at}.when: 写 by（那个岁数以前够上就算）或者 at（就看那个岁数那天）`);
    const rule = promises.stages[k.stage];
    if (!(Number.isInteger(k.due) && stageOfAge(k.due))) errors.push(`${at}.due: ${k.due} 岁那年没有日子（中年三年一个、老年五年一个），到时候没法看`);
    else if (rule && k.due < rule.from + 2) errors.push(`${at}.due: 拉完钩至少隔两年再看（这个阶段 ${rule.from} 岁起拉）`);
    let boost = null;
    if (k.boost !== undefined) {
      checkKeys(`${at}.boost`, k.boost, ["events", "x"]);
      const ids = Array.isArray(k.boost?.events) ? k.boost.events : [];
      if (!ids.length) errors.push(`${at}.boost.events: 至少写一件事`);
      for (const id of ids) {
        const ev = eventById.get(id);
        if (!ev) errors.push(`${at}.boost.events: 没有事件 "${id}"`);
        else if (ev.kind !== "mirror") errors.push(`${at}.boost.events: "${id}" 不是默契事（两个人一块儿碰上的才算）`);
      }
      if (!(isNum(k.boost?.x) && k.boost.x > 1 && k.boost.x <= 5)) errors.push(`${at}.boost.x: 权重乘几（1 ~ 5，不含 1）`);
      if (k.when !== "by") errors.push(`${at}.boost: 只有 by 的钩才给机会（at 的钩看的是那天的光景，不是做没做过一件事）`);
      boost = { events: ids, x: k.boost?.x ?? 1 };
    }
    if (k.not !== undefined && !(Array.isArray(k.not) && k.not.length)) errors.push(`${at}.not: 写成钩的 id 的列表`);
    if (k.homes !== undefined && k.homes !== "door" && k.homes !== "apart") errors.push(`${at}.homes: 写 door（只给住对门的）或者 apart（只给不住一处的）`);
    if (keep.home === true && k.homes === "apart") errors.push(`${at}.homes: 不住一处的两个人，兑不上 keep.home`);
    promises.list.push({
      id: k.id, stage: k.stage, title: k.title, text: k.text, how: k.how, due: k.due, when: k.when,
      keep: { flags: keep.flags ?? [], notFlags: keep.notFlags ?? [], minClose: keep.minClose ?? null, maxDistance: keep.maxDistance ?? null, together: keep.together ?? null, home: keep.home === true, city: keep.city === true },
      boost, not: k.not ?? [], homes: k.homes ?? (keep.home === true ? "door" : null), kept: k.kept, missed: k.missed ?? null, gone: k.gone ?? null, memory: k.memory,
    });
  }
  const ids = promises.list.map((k) => k.id);
  if (new Set(ids).size !== ids.length) errors.push("promises.yaml: id 重复");
  for (const k of promises.list) for (const n of k.not) if (!ids.includes(n)) errors.push(`promises#${k.id}.not: 没有钩 "${n}"`);
  for (const st of Object.keys(promises.stages)) {
    // 住对门的和不住一处的各摆各的（homes），两头都得是两到三个
    for (const homes of ["door", "apart"]) {
      const n = promises.list.filter((k) => k.stage === st && (!k.homes || k.homes === homes)).length;
      if (n < 2 || n > 3) errors.push(`promises.yaml: ${st} 给${homes === "door" ? "住对门的" : "不住一处的"}摆 ${n} 个钩，要两到三个（少了没得挑，多了卡上摆不下）`);
    }
    // 摆出来的至少得有一个不会被 not 挡掉、也不会一上来就已经够上（at 的钩永远摆得出来）
    if (!promises.list.some((k) => k.stage === st && k.when === "at" && !k.not.length)) errors.push(`promises.yaml: ${st} 至少要有一个 at 的、不带 not 的钩（不然可能一个都摆不出来）`);
  }
}

// ---------- 习惯（habits.yaml，规则在 server/src/habit.ts，说明见 docs/HABIT.md） ----------
// fx 是引擎认的几种；数的上下限写死在这儿：写大了一个数，整条成长曲线就跟着跑了
const HABIT_FX = {
  walk: [0.1, 0.5], wake: [70, 100], free: [0.05, 0.5], dawn: [0.1, 0.8], grit: [0.6, 1], streak: [0.1, 0.6], age: [0.1, 0.7], ride: [0.1, 0.9], stamina: [0.1, 0.5],
  steady: [0.7, 1.2], together: [0.05, 0.3], fresh: [0.1, 0.6], calm: [0.1, 0.8], spill: [0.05, 0.4], learn: [1.1, 2], thrift: [0.05, 0.3], late: [0.1, 0.6], check: [0.03, 0.2],
  forget: [2, 20], tie: [1.1, 2], warm: [0.1, 0.5], keep: [0.1, 0.8], lead: [0.2, 1], wage: [0.02, 0.12], mentor: [0.05, 0.4], easy: [0.1, 0.9], pull: [1, 4],
};
const HABIT_STATS = ["body", "mind", "charm"];
// ---------- 上班日自己拿主意（shifts.yaml，规则在 server/src/shift.ts，说明见 docs/CAREER.md 第八节） ----------
const SLOT_ENDS = [480, 720, 930, 1110, 1320]; // 一天五段各自的结尾（server/src/world.ts 的 SLOTS）
const shifts = load("shifts.yaml") ?? {};
{
  checkKeys("shifts.yaml", shifts, ["ages", "until", "push", "half", "jobs"]);
  if (!(Array.isArray(shifts.ages) && shifts.ages.length === 2 && shifts.ages.every(Number.isInteger) && shifts.ages[0] <= shifts.ages[1])) errors.push("shifts.yaml.ages: [从, 到] 岁");
  if (!SLOT_ENDS.includes(shifts.until)) errors.push(`shifts.yaml.until: 要落在一段的结尾（${SLOT_ENDS.join(" / ")}）`);
  for (const k of ["push", "half"]) {
    const x = shifts[k] ?? {};
    checkKeys(`shifts.yaml.${k}`, x, k === "push" ? ["wage", "stats", "needs", "flag", "after"] : ["needs", "flag", "after"]);
    checkDeltas(`shifts.yaml.${k}.needs`, x.needs, NEED_KEYS);
    if (k === "push") for (const m of ["wage", "stats"]) if (!(isNum(x[m]) && x[m] >= 1 && x[m] <= 2)) errors.push(`shifts.yaml.push.${m}: 乘多少（1 ~ 2）`);
    if (typeof x.flag !== "string" || !x.flag.startsWith("sh_")) errors.push(`shifts.yaml.${k}.flag: sh_ 开头的标记`);
    else produced.add(x.flag);
    if (!(Number.isInteger(x.after) && x.after >= 1 && x.after <= 10)) errors.push(`shifts.yaml.${k}.after: 几回打标记（1 ~ 10）`);
  }
  const groups = new Set(tracks.map((t) => t.group ?? t.id));
  for (const [g, x] of Object.entries(shifts.jobs ?? {})) {
    checkKeys(`shifts.yaml.jobs.${g}`, x, ["push", "half"]);
    if (!groups.has(g)) errors.push(`shifts.yaml.jobs.${g}: 没有这条路（tracks.yaml 的 group，没有 group 的写 id）`);
    for (const k of ["push", "half"]) if (typeof x?.[k] !== "string" || x[k].length < 2 || x[k].length > 6) errors.push(`shifts.yaml.jobs.${g}.${k}: 牌子上的字，2 ~ 6 个`);
  }
}

const habitsRaw = load("habits.yaml") ?? {};
checkKeys("habits.yaml", habitsRaw, ["tiers", "years", "cap", "list"]);
const habits = { tiers: habitsRaw.tiers ?? [], years: habitsRaw.years ?? [], cap: habitsRaw.cap ?? 0, list: [] };
{
  const text = (at, v, max) => {
    if (!v || typeof v !== "string") return errors.push(`${at}: 缺少文字`);
    if ([...v].length > max) errors.push(`${at}: ${[...v].length} 字，超过 ${max} 字（${v}）`);
    if (/[他她]/.test(v)) errors.push(`${at}: 不写他 / 她（${v}）`);
    if (/\d{4}|[一二三四五六七八九〇零]{4}年/.test(v)) errors.push(`${at}: 不写年份`);
  };
  if (habits.tiers.length !== 3) errors.push("habits.yaml.tiers: 正好三道坎（界面上每项画三格）");
  habits.tiers.forEach((t, i) => {
    const at = `habits.yaml.tiers[${i}]`;
    checkKeys(at, t, ["need", "age", "name"]);
    const prev = habits.tiers[i - 1];
    if (!(isNum(t.need) && t.need > (prev?.need ?? 0) && t.need < 10)) errors.push(`${at}.need: 0~10 之间，一道比一道高`);
    if (!(Number.isInteger(t.age) && t.age > (prev?.age ?? 3))) errors.push(`${at}.age: 整数，一道比一道晚（四岁以后）`);
    for (const k of HABIT_STATS) text(`${at}.name.${k}`, t.name?.[k], 3);
  });
  if (!(habits.years.length === 2 && habits.years.every(Number.isInteger) && habits.years[0] > 0 && habits.years[1] > habits.years[0])) errors.push("habits.yaml.years: 两个整数，后一个比前一个大（满几年长一档）");
  if (!(isNum(habits.cap) && habits.cap >= 0.2 && habits.cap <= 1)) errors.push("habits.yaml.cap: 几个习惯叠起来最多多长几成（0.2 ~ 1）");
  const usedFx = new Set();
  for (const [i, h] of (habitsRaw.list ?? []).entries()) {
    const at = `habits#${h.id ?? i}`;
    checkKeys(at, h, ["id", "stat", "tier", "name", "fx", "v", "unit", "do", "on", "ten", "thirty"]);
    if (!/^[a-z]+$/.test(h.id ?? "")) errors.push(`${at}: id 只用小写字母`);
    if (!HABIT_STATS.includes(h.stat)) errors.push(`${at}.stat: 只有 ${HABIT_STATS.join(" / ")}（运气是命，不靠养）`);
    if (![1, 2, 3].includes(h.tier)) errors.push(`${at}.tier: 1 / 2 / 3`);
    const range = HABIT_FX[h.fx];
    if (!range) errors.push(`${at}.fx: 引擎不认识 "${h.fx}"（${Object.keys(HABIT_FX).join(" / ")}）`);
    else if (usedFx.has(h.fx)) errors.push(`${at}.fx: "${h.fx}" 已经有一个习惯在改了（同一条规矩只归一个）`);
    usedFx.add(h.fx);
    const v = Array.isArray(h.v) ? h.v : [];
    if (v.length !== 3 || !v.every(isNum)) errors.push(`${at}.v: 三个数（刚养成、十年、三十年）`);
    else {
      if (!(v[0] < v[1] && v[1] < v[2])) errors.push(`${at}.v: 养得越久越灵，三个数要一个比一个大`);
      if (range && (v[0] < range[0] || v[2] > range[1])) errors.push(`${at}.v: ${h.fx} 只能在 ${range[0]} ~ ${range[1]} 之间`);
    }
    if (h.unit !== "pct" && h.unit !== "num") errors.push(`${at}.unit: 写 pct（0.2 显示成 20%）或者 num（照写）`);
    if (typeof h.do !== "string" || h.do.split("{v}").length !== 2) errors.push(`${at}.do: 要带一个 {v}`);
    const does = v.map((x) => String(h.do).replace("{v}", h.unit === "pct" ? `${Math.round(x * 100)}%` : String(x)));
    for (const d of does) text(`${at}.do`, d, 22);
    text(`${at}.name`, h.name, 6);
    for (const k of ["on", "ten", "thirty"]) text(`${at}.${k}`, h[k], 24);
    produced.add(`hb_${h.id}`);
    habits.list.push({ id: h.id, stat: h.stat, tier: h.tier, name: h.name, fx: h.fx, v, does, on: h.on, ten: h.ten, thirty: h.thirty });
  }
  if (new Set(habits.list.map((h) => h.id)).size !== habits.list.length) errors.push("habits.yaml: id 重复");
  if (new Set(habits.list.map((h) => h.name)).size !== habits.list.length) errors.push("habits.yaml: 名字重复");
  for (const k of HABIT_STATS) for (const t of [1, 2, 3]) {
    const n = habits.list.filter((h) => h.stat === k && h.tier === t).length;
    if (n !== 3) errors.push(`habits.yaml: ${k} 第 ${t} 道坎摆了 ${n} 个，要正好三个（卡上是三张并排）`);
  }
}

// ---------- 封着的一行字（sealed.yaml，规则在 server/src/sealed.ts，说明见 docs/SEALED.md） ----------
const sealedRaw = load("sealed.yaml") ?? {};
checkKeys("sealed.yaml", sealedRaw, ["max", "mood", "moodAlone", "close", "past", "pastStay", "pastBoost", "kinds"]);
const sealed = { max: sealedRaw.max, mood: sealedRaw.mood, moodAlone: sealedRaw.moodAlone, close: sealedRaw.close, past: sealedRaw.past ?? [], pastStay: sealedRaw.pastStay ?? [], pastBoost: sealedRaw.pastBoost, kinds: {} };
{
  const S = "sealed.yaml";
  if (!(Number.isInteger(sealed.max) && sealed.max >= 10 && sealed.max <= 20)) errors.push(`${S}.max: 一行最多几个字（10 ~ 20：信纸上画的是两排田字格，一排十个）`);
  for (const [k, hi] of [["mood", 20], ["moodAlone", 20], ["close", 5]]) if (!(isNum(sealed[k]) && sealed[k] >= 0 && sealed[k] <= hi)) errors.push(`${S}.${k}: 0 ~ ${hi}`);
  if (!(isNum(sealed.pastBoost) && sealed.pastBoost >= 1 && sealed.pastBoost <= 50)) errors.push(`${S}.pastBoost: 权重乘几（1 ~ 50）`);
  for (const id of sealed.past) {
    const ev = events.find((e) => e.id === id);
    if (!ev || ev.kind !== "mirror") errors.push(`${S}.past: "${id}" 要是一件两个人的事`);
    else for (const o of sealed.pastStay) if (!ev.options.some((x) => x.id === o)) errors.push(`${S}.pastStay: ${id} 没有选项 "${o}"`);
  }
  for (const k of ["box", "note"]) if (!sealedRaw.kinds?.[k]) errors.push(`${S}.kinds: 少了 ${k}（客户端给这两种各画了一张纸）`);
  for (const [k, r] of Object.entries(sealedRaw.kinds ?? {})) {
    const at = `${S}.kinds.${k}`;
    checkKeys(at, r, ["flag", "wrote", "from", "until", "dig", "stay", "memory", "mine", "pal"]);
    checkKeys(`${at}.dig`, r.dig ?? {}, ["chapter", "beat", "events"]);
    if (!produced.has(r.flag)) errors.push(`${at}.flag: 没有任何事会打上 "${r.flag}"，这张纸永远摆不出来`);
    if (!/^p_sl_/.test(r.wrote ?? "")) errors.push(`${at}.wrote: 写了字的人身上的标记，p_sl_ 开头`);
    produced.add(r.wrote); // 规则打的（sealed.ts 的 sealedWrite），内容里可以读
    if (!(Number.isInteger(r.from) && Number.isInteger(r.until) && r.from < r.until)) errors.push(`${at}: from、until 是岁数，from 在前`);
    const dig = story.events.filter((e) => e.chapter === r.dig?.chapter && e.beat === r.dig?.beat).map((e) => e.id);
    if (!dig.length) errors.push(`${at}.dig: 主线没有第 ${r.dig?.chapter} 章第 ${r.dig?.beat} 件`);
    for (const p of r.dig?.events ?? []) for (const e of [...story.events, ...events]) if (e.id.startsWith(p) && !dig.includes(e.id)) dig.push(e.id);
    for (const o of r.stay ?? []) if (!story.events.some((e) => dig.includes(e.id) && e.options.some((x) => x.id === o))) errors.push(`${at}.stay: 拆信的那几件里没有选项 "${o}"`);
    const line = (w, t) => {
      if (typeof t !== "string" || !t.trim()) return errors.push(`${w}: 要是一句话`);
      if ([...t].length > sealed.max) errors.push(`${w}: ${[...t].length} 字，超过 ${sealed.max} 字（${t}）`);
      if (/[他她]/.test(t)) errors.push(`${w}: 不写他 / 她（${t}）`);
    };
    if ((r.mine ?? []).length < 6 || r.mine.length % 3) errors.push(`${at}.mine: 现成的句子至少六句，三句一摆，个数是三的倍数`);
    (r.mine ?? []).forEach((t, i) => line(`${at}.mine[${i}]`, t));
    if ((r.pal ?? []).filter((x) => !(x.flags ?? []).length).length < 3) errors.push(`${at}.pal: 不挑人家的至少三句`);
    const pals = (r.pal ?? []).map((x, i) => {
      checkKeys(`${at}.pal[${i}]`, x, ["text", "flags"]);
      line(`${at}.pal[${i}]`, x.text);
      for (const f of x.flags ?? []) consumed.push([`${at}.pal[${i}]`, f]);
      return { text: x.text, flags: x.flags ?? [] };
    });
    if ([...(r.memory ?? "")].length < 2 || [...r.memory].length > 8) errors.push(`${at}.memory: 2 ~ 8 字`);
    sealed.kinds[k] = { flag: r.flag, wrote: r.wrote, from: r.from, until: r.until, dig, stay: r.stay ?? [], memory: r.memory, mine: r.mine ?? [], pal: pals };
  }
}

// ---------- 体育的比赛、对手、伤（sport.yaml，规则在 server/src/sport.ts，说明见 docs/SPORT.md） ----------

const sportRaw = load("sport.yaml") ?? {}, sportSays = load("sport_lines.yaml") ?? {};
checkKeys("sport.yaml", sportRaw, ["matches", "foes", "drills", "hurts", "risk", "talk", "pupils", "bits"]);
checkKeys("sport_lines.yaml", sportSays, ["tale", "foes", "after", "versus", "ledger", "hold", "visit"]);
const sport = { pupils: {}, bits: {}, matches: {}, foes: [], drills: {}, hurts: sportRaw.hurts ?? {}, risk: sportRaw.risk ?? {}, talk: {}, after: sportSays.after ?? {}, versus: sportSays.versus ?? {}, tale: sportSays.tale ?? {}, ledger: sportSays.ledger ?? {}, visit: sportSays.visit ?? [] };
{
  // 赛后的话（sport_lines.yaml）：每一句全篇只有一处（重了等于白写），空填满了四十四个字以内
  const heard = new Set(), WIDEST = { foe: "七个字的那个人", who: "六个字的那位", place: "四个字儿", when: "四个字儿", thing: "四个字儿", d: "12 分 34 秒", n: "12", w: "12", l: "12", all: "120", y: "60", a: "21", b: "19", me: "120", ta: "120" };
  const says = (at, list, least, holes = "") => {
    if (!Array.isArray(list) || list.length < least) return errors.push(`${at}: 至少 ${least} 句`);
    for (const x of list) {
      if (typeof x !== "string") { errors.push(`${at}: 不是一句话`); continue; }
      if (heard.has(x)) errors.push(`${at}: 「${x}」写重了`);
      heard.add(x);
      for (const [all, k] of x.matchAll(/\{(\w+)\}/g)) if (!holes.split(" ").includes(k)) errors.push(`${at}: 这儿填不了 ${all}（${x}）`);
      needText(at, x.replace(/\{(\w+)\}/g, (all, k) => WIDEST[k] ?? all), 44);
    }
  };
  const SLOTS = "who place when thing", TALES = { back: "foe", drop: "foe", streak: "foe n", slump: "foe n", even: "foe w l", lead: "foe w l", trail: "foe w l", round: "foe all", years: "foe y", turn: "foe", fold: "foe", long: "foe a b", shut: "foe", blank: "foe", flood: "foe a", drown: "foe b", edge: "foe", hair: "foe d", near: "d", slow: "foe d", kid: "foe", elder: "foe", tired_win: "foe", tired_lose: "foe", old_win: "foe", old_lose: "foe", last_cup: "foe", first_out: "foe" };
  checkKeys("sport_lines.yaml#tale", sport.tale, Object.keys(TALES));
  for (const [k, holes] of Object.entries(TALES)) says(`sport.tale.${k}`, sport.tale[k], 3, holes);
  checkKeys("sport_lines.yaml#ledger", sport.ledger, ["win", "lose", "tie", "even", "lead", "trail", "round", "far", "behind"]);
  for (const k of ["win", "lose", "tie", "even", "lead", "trail", "round", "far", "behind"]) says(`sport.ledger.${k}`, sport.ledger[k], 3, "me ta all");
  says("sport.visit", sport.visit, 20, SLOTS);
  const MINDS = ["chess"]; // 不是体育，输赢借这儿的规矩（server/src/sport.ts 的 SPORT_MIND）：没有伤
  const SPORTS = new Map([...(load("pursuits/sport.yaml") ?? []), ...(load("pursuits/live.yaml") ?? []).filter((p) => MINDS.includes(p.id))].map((p) => [p.id, new Set((p.ways ?? []).map((w) => w.id))]));
  const PARTS = ["wrist", "shoulder", "knee", "ankle"], foeIds = new Map();
  for (const [i, f] of (sportRaw.foes ?? []).entries()) {
    const at = `sport.foes#${f.id ?? i}`;
    checkKeys(at, f, ["id", "sport", "name", "age", "lv", "when", "team", "young", "pair", "steady", "meet", "win", "lose", "first", "back"]);
    if (!f.id || foeIds.has(f.id)) errors.push(`${at}: id 缺了或者重了`);
    foeIds.set(f.id, f);
    if (!SPORTS.has(f.sport)) errors.push(`${at}.sport: 没有这样运动`);
    if (!f.name || len(f.name) > 7) errors.push(`${at}.name: 1 ~ 7 字`);
    if (!Number.isInteger(f.age) || !(f.lv >= 0 && f.lv <= 10)) errors.push(`${at}: age 是整数，lv 是 0 ~ 10`);
    if (!(Array.isArray(f.when) && f.when.length === 2 && f.when[0] < f.when[1])) errors.push(`${at}.when: [几岁, 几岁]`);
    for (const k of ["meet", "win", "lose", "first", "back"]) needText(`${at}.${k}`, f[k], 40);
    const more = sportSays.foes?.[f.id] ?? {}, spot = `sport_lines.foes.${f.id}`;
    checkKeys(spot, more, ["win", "lose", "grown"]);
    for (const k of ["win", "lose"]) says(`${spot}.${k}`, [f[k], ...(more[k] ?? [])], 3);
    // 小一辈的（小二十岁往上）会长大：十八以后换一套话
    if (f.age <= -20 && !more.grown) errors.push(`${spot}.grown: 小一辈的，长大以后的话也要写`);
    if (more.grown) { checkKeys(`${spot}.grown`, more.grown, ["win", "lose"]); for (const k of ["win", "lose"]) says(`${spot}.grown.${k}`, more.grown[k], 3); }
    sport.foes.push({ ...f, win: [f.win, ...(more.win ?? [])], lose: [f.lose, ...(more.lose ?? [])], ...(more.grown ? { grown: more.grown } : {}), team: !!f.team, young: !!f.young, pair: !!f.pair, steady: !!f.steady });
  }
  for (const id of Object.keys(sportSays.foes ?? {})) if (!foeIds.has(id)) errors.push(`sport_lines.foes.${id}: 没有这个对手`);
  for (const [w, v] of whoNeeds) { // 事件认的老对手（requires.who）
    if (v.p !== undefined && (!SPORTS.has(v.p) || MINDS.includes(v.p))) errors.push(`${w}.requires.who.p: 没有这样运动`);
    for (const id of [].concat(v.id ?? [])) if (!foeIds.has(id) || (v.p && foeIds.get(id).sport !== v.p)) errors.push(`${w}.requires.who.id: 没有对手 "${id}"，或者不是这样运动的`);
  }
  const met = new Set();
  for (const [sp, ms] of Object.entries(sportRaw.matches ?? {})) for (const [way, m] of Object.entries(ms ?? {})) {
    const at = `sport.matches.${sp}.${way}`;
    checkKeys(at, m, ["every", "foes", "pair", "dist", "cup"]);
    if (!SPORTS.get(sp)?.has(way)) errors.push(`${at}: 这样爱好里没有这种练法`);
    if (!Number.isInteger(m.every) || m.every < 1) errors.push(`${at}.every: 几轮打一场`);
    if (!m.foes?.length) errors.push(`${at}.foes: 至少一个`);
    for (const id of m.foes ?? []) { met.add(id); if (foeIds.get(id)?.sport !== sp) errors.push(`${at}.foes: ${id} 没有这个对手，或者不是这样运动的`); }
    if (["run", "swim"].includes(sp) && !(m.dist > 0)) errors.push(`${at}.dist: 跑步游泳要写多少公里`);
    if (m.cup) {
      checkKeys(`${at}.cup`, m.cup, ["name", "rounds", "champ", "money"]);
      needText(`${at}.cup.name`, m.cup.name, 6);
      needText(`${at}.cup.champ`, m.cup.champ, 40);
      if (!(m.cup.rounds >= 1 && m.cup.rounds <= 4)) errors.push(`${at}.cup.rounds: 1 ~ 4`);
    }
    sport.matches[way] = { every: m.every, foes: m.foes ?? [], pair: !!m.pair, dist: m.dist ?? 0, cup: m.cup ? { money: 0, ...m.cup } : null };
  }
  for (const id of foeIds.keys()) if (!met.has(id)) errors.push(`sport.foes#${id}: 哪场比赛都碰不上`);
  for (const [sp, k] of Object.entries(sportRaw.pupils ?? {})) {
    const at = `sport.pupils.${sp}`;
    checkKeys(at, k, ["way", "every", "list"]);
    if (!SPORTS.get(sp)?.has(k.way)) errors.push(`${at}.way: 这样爱好里没有这种练法`);
    if (sport.matches[k.way]) errors.push(`${at}.way: 教人的练法不能又是比赛`);
    if (!Number.isInteger(k.every) || k.every < 1) errors.push(`${at}.every: 几轮一段`);
    if (!(k.list?.length >= 2)) errors.push(`${at}: list 至少两个徒弟`);
    says(`sport.hold.${sp}`, sportSays.hold?.[sp], 5);
    for (const x of k.list ?? []) {
      checkKeys(`${at}#${x.name}`, x, ["name", "meet", "up", "win", "beat", "leave", "back"]);
      needText(`${at}.name`, x.name, 4);
      if (x.up?.length !== 3) errors.push(`${at}#${x.name}.up: 三段`);
      for (const line of [x.meet, ...(x.up ?? []), x.win, x.beat, x.leave, x.back]) needText(`${at}#${x.name}`, line, 40);
    }
    sport.pupils[sp] = { ...k, hold: sportSays.hold?.[sp] ?? [] };
  }
  for (const [way, b] of Object.entries(sportRaw.bits ?? {})) {
    const at = `sport.bits.${way}`;
    checkKeys(at, b, ["every", "list"]);
    if (![...SPORTS.values()].some((w) => w.has(way))) errors.push(`${at}: 这样爱好里没有这种练法`);
    if (!Number.isInteger(b.every) || b.every < 1 || !(b.list?.length >= 6)) errors.push(`${at}: every 是几轮一件，list 至少六件`);
    for (const x of b.list ?? []) { checkKeys(at, x, ["title", "text"]); needText(at, x.title, 8); needText(at, x.text, 40); }
    sport.bits[way] = b;
  }
  for (const [way, d] of Object.entries(sportRaw.drills ?? {})) {
    const at = `sport.drills.${way}`;
    checkKeys(at, d, ["every", "name", "unit", "at", "less", "lines"]);
    if (![...SPORTS.values()].some((w) => w.has(way))) errors.push(`${at}: 这样爱好里没有这种练法`);
    if (sport.matches[way]) errors.push(`${at}: 比赛不用记这个`);
    if (!Number.isInteger(d.every) || d.every < 2) errors.push(`${at}.every: 2 以上的整数`);
    if (!(d.at?.length === 2 && d.at[0] > 0 && d.at[1] > 0 && (d.less ? d.at[0] > d.at[1] : d.at[0] < d.at[1]))) errors.push(`${at}.at: [零级多少, 十级多少]`);
    needText(`${at}.name`, d.name, 7);
    needText(`${at}.unit`, d.unit, 1);
    if (!(d.lines?.length >= 2)) errors.push(`${at}.lines: 至少 2 句`);
    for (const x of d.lines ?? []) needText(`${at}.lines`, x, 40);
    sport.drills[way] = { less: false, ...d };
  }
  for (const k of PARTS) {
    const h = sport.hurts[k], at = `sport.hurts.${k}`;
    checkKeys(at, h, ["name", "mend", "stop", "well"]);
    if (!(h?.mend >= 1)) errors.push(`${at}.mend: 养几轮`);
    needText(`${at}.stop`, h?.stop, 40);
    needText(`${at}.well`, h?.well, 20);
  }
  for (const sp of SPORTS.keys()) {
    const r = sport.risk[sp], t = sportRaw.talk?.[sp] ?? {};
    if (!Object.keys(sportRaw.matches?.[sp] ?? {}).length) errors.push(`sport.matches.${sp}: 这样运动一场比赛也没有`);
    if (!sport.pupils[sp]) errors.push(`sport.pupils.${sp}: 十级没有徒弟可带`);
    if (MINDS.includes(sp)) { if (r) errors.push(`sport.risk.${sp}: 坐着的，不会伤`); }
    else if (!r?.at?.length || !r.at.every((k) => PARTS.includes(k)) || !(r.chance > 0 && r.chance < 0.1)) errors.push(`sport.risk.${sp}: { at: [${PARTS.join(" / ")}], chance: 0 ~ 0.1 }`);
    checkKeys(`sport.talk.${sp}`, t, ["raw", "good", "old", "rival", "near", "vs"]);
    sport.talk[sp] = {};
    for (const [k, least] of [["raw", 6], ["good", 6], ["old", 2], ["rival", 6], ["near", 2], ["vs", 4]]) {
      if (!Array.isArray(t[k]) || t[k].length < least) errors.push(`sport.talk.${sp}.${k}: 至少 ${least} 句`);
      for (const x of t[k] ?? []) needText(`sport.talk.${sp}.${k}`, typeof x === "string" ? x.replace("{foe}", "某某").replace(/\{(me|ta)\}/g, "3") : x, 14);
      sport.talk[sp][k] = t[k] ?? [];
    }
    for (const [part, least, holes] of [["after", { tight: 5, rout: 5, beaten: 5, win: 10, lose: 10, again: 7 }, SLOTS], ["versus", { win: 6, lose: 6, tie: 3 }, ""]]) {
      const list = sport[part][sp] ?? {};
      checkKeys(`sport.${part}.${sp}`, list, Object.keys(least));
      for (const [k, n] of Object.entries(least)) says(`sport.${part}.${sp}.${k}`, list[k], n, holes);
    }
  }
}

// ---------- 性子（nature.yaml，规则在 server/src/nature.ts，说明见 docs/NATURE.md） ----------

const natureRaw = load("nature.yaml") ?? {};
checkKeys("nature.yaml", natureRaw, ["ages", "least", "right", "list"]);
const nature = { ages: natureRaw.ages ?? [], least: natureRaw.least, right: natureRaw.right, list: natureRaw.list ?? [] };
{
  const used = new Set([...events, ...story.events].flatMap((e) => (e.options ?? []).flatMap((o) => o.tags)));
  if (!nature.ages.length || !nature.ages.every((a, i) => Number.isInteger(a) && a > (nature.ages[i - 1] ?? 3))) errors.push("nature.yaml.ages: 整数，一个比一个大");
  if (!(Number.isInteger(nature.least) && nature.least >= 3)) errors.push("nature.yaml.least: 不小于 3 的整数");
  if (!(nature.right && isNum(nature.right.close) && isNum(nature.right.sync))) errors.push("nature.yaml.right: { close, sync }");
  for (const [i, d] of nature.list.entries()) {
    const at = `nature#${d.id ?? i}`;
    checkKeys(at, d, ["id", "name", "line", "could", "did"]);
    if (!used.has(d.id)) errors.push(`${at}: 没有哪个选项写着这样性子`);
    for (const [k, most] of [["name", 6], ["line", 14], ["could", 12], ["did", 7]]) if (!(typeof d[k] === "string" && d[k] && [...d[k]].length <= most)) errors.push(`${at}.${k}: 一句，${most} 字以内`);
  }
  for (const t of used) if (!nature.list.some((d) => d.id === t)) errors.push(`nature.yaml: 选项里写着的性子 ${t} 没有登记`);
}

// ---------- 亲口告诉 TA（tell.yaml，规则在 server/src/tell.ts，说明见 docs/TELL.md） ----------

const tellRaw = load("tell.yaml") ?? {};
checkKeys("tell.yaml", tellRaw, ["gates", "gain", "hows", "takes", "says", "alone"]);
const tell = { gates: tellRaw.gates ?? [], gain: tellRaw.gain, hows: [], takes: tellRaw.takes ?? {}, says: {}, alone: tellRaw.alone };
{
  const line = (at, t, most) => {
    if (!(typeof t === "string" && t)) return errors.push(`${at}: 缺一句`);
    const bare = t.replace(/\{[ab]\}/g, "某某");
    if (/[{}]/.test(bare)) errors.push(`${at}: 只认 {a}（说的人）和 {b}（接的人）`);
    if ([...bare].length > most) errors.push(`${at}: 太长了（${[...bare].length} 字，最多 ${most}）`);
    if (/[他她]/.test(t)) errors.push(`${at}: 不写他 / 她`);
  };
  for (const id of tell.gates) if (!events.some((e) => e.id === id && e.kind === "milestone")) errors.push(`tell.yaml.gates: 没有 ${id} 这道关`);
  const g = tell.gain ?? {};
  if (!(isNum(g.close) && [g.ok, g.bad].every((x) => x && isNum(x.from) && isNum(x.to)))) errors.push("tell.yaml.gain: { close, ok: { from, to }, bad: { from, to } }");
  for (const [id, t] of Object.entries(tell.takes)) line(`tell.takes.${id}`, t, 10);
  line("tell.alone", tell.alone, 48);
  for (const h of tellRaw.hows ?? []) {
    const at = `tell.hows#${h.id}`;
    checkKeys(at, h, ["id", "when", "text", "far", "takes", "farTakes", "see", "again"]);
    if (!["ok", "bad", "any"].includes(h.when)) errors.push(`${at}.when: ok / bad / any`);
    line(`${at}.text`, h.text, 14);
    line(`${at}.far`, h.far, 14);
    for (const p of ["teen", "young", "far"]) line(`${at}.see.${p}`, h.see?.[p], 30);
    if (h.again) for (const k of ["ok", "bad"]) line(`${at}.again.${k}`, h.again[k], 24);
    // 接法按怎么说给，不按结果给：两边是同一张单子，漏不了底
    for (const k of ["takes", "farTakes"]) if (!(Array.isArray(h[k]) && h[k].length === 4 && h[k].every((x) => tell.takes[x]))) errors.push(`${at}.${k}: 四样，都在 takes 里`);
    tell.hows.push({ id: h.id, when: h.when, text: h.text, far: h.far, takes: h.takes ?? [], farTakes: h.farTakes ?? [], see: h.see ?? {}, ...(h.again ? { again: h.again } : {}) });
    const src = (tellRaw.says ?? []).find((x) => x.how === h.id) ?? {};
    checkKeys(`tell.says.${h.id}`, src, ["how", "ok", "bad", "far", "farOk", "farBad"]);
    for (const res of h.when === "any" ? ["ok", "bad"] : [h.when]) {
      const say = (place, take, text, memory) => {
        const key = `${h.id}.${res}.${place}.${take}`;
        line(`tell.says.${key}`, text, 48);
        if (memory !== undefined && !(res === "bad" && [...memory].length >= 2 && [...memory].length <= 8)) errors.push(`tell.says.${key}.memory: 没过的才写，2 ~ 8 字`);
        if (res === "bad" && memory === undefined) errors.push(`tell.says.${key}: 没过线、接住了的那回要留一段回忆（memory）`);
        tell.says[key] = { text, ...(memory ? { memory } : {}) };
      };
      for (const t of h.takes ?? []) for (const place of ["teen", "young"]) say(place, t, src[res]?.[t]?.[place], src[res]?.[t]?.memory);
      const far = src[h.when === "any" ? (res === "ok" ? "farOk" : "farBad") : "far"] ?? {};
      for (const t of h.farTakes ?? []) say("far", t, far[t]?.text ?? far[t], far[t]?.memory);
    }
  }
}

// ---------- 心思（focus.yaml，规则在 server/src/focus.ts，说明见 docs/FOCUS.md） ----------
const FOCUS_KINDS = ["stat", "earn", "craft", "kid", "you", "free"];
const FOCUS_MARKS = ["mind", "body", "charm", "luck", "mood", "energy", "money", "close", "skill", "kid"];
const focusRaw = load("focus.yaml") ?? {};
checkKeys("focus.yaml", focusRaw, ["ages", "grow", "max", "pact", "night", "keep", "seek", "skim", "list"]);
const focus = { ages: focusRaw.ages ?? [], grow: focusRaw.grow, max: focusRaw.max, pact: focusRaw.pact, night: focusRaw.night, keep: focusRaw.keep, seek: focusRaw.seek, skim: focusRaw.skim, list: [] };
{
  const text = (at, v, max) => {
    if (!v || typeof v !== "string") return errors.push(`${at}: 缺少文字`);
    if ([...v].length > max) errors.push(`${at}: ${[...v].length} 字，超过 ${max} 字（${v}）`);
    if (/[他她]/.test(v)) errors.push(`${at}: 不写他 / 她（${v}）`);
  };
  if (!focus.ages.length || !focus.ages.every((a, i) => Number.isInteger(a) && a >= 3 && a > (focus.ages[i - 1] ?? 0))) errors.push("focus.yaml.ages: 整数，一个比一个大");
  if (!(isNum(focus.grow) && focus.grow > 0 && isNum(focus.max) && focus.max >= focus.grow && focus.max <= 0.3)) errors.push("focus.yaml.grow / max: 一天一格，最多三成（再多就只剩一条路可选了）");
  if (!(Number.isInteger(focus.pact) && focus.pact >= 1 && focus.pact <= 3)) errors.push("focus.yaml.pact: 1 ~ 3 的整数");
  if (!(isNum(focus.night) && focus.night >= 15 && focus.night <= 90)) errors.push("focus.yaml.night: 15 ~ 90");
  if (!(Number.isInteger(focus.keep) && focus.keep > 0)) errors.push("focus.yaml.keep: 正整数");
  const sk = focus.seek ?? {};
  if (!(Number.isInteger(sk.perDay) && sk.perDay >= 0 && isNum(sk.chance) && isNum(sk.close) && sk.chance >= 0 && sk.close >= 0 && sk.chance + sk.close <= 1)) errors.push("focus.yaml.seek: perDay 整数，chance + close 不超过 1");
  if (!(Number.isInteger(focus.skim) && focus.skim >= 0 && focus.skim <= 18)) errors.push("focus.yaml.skim: 0 ~ 18 的整数（再大，大半辈子都剪掉了）");
  for (const [i, f] of (focusRaw.list ?? []).entries()) {
    const at = `focus#${f.id ?? i}`;
    checkKeys(at, f, ["id", "kind", "stat", "name", "do", "cost", "up", "down", "low", "way", "age", "flags", "on"]);
    if (!/^[a-z]+$/.test(f.id ?? "")) errors.push(`${at}: id 只用小写字母`);
    if (!FOCUS_KINDS.includes(f.kind)) errors.push(`${at}.kind: 引擎不认识 "${f.kind}"（${FOCUS_KINDS.join(" / ")}）`);
    if ((f.kind === "stat") !== HABIT_STATS.includes(f.stat)) errors.push(`${at}.stat: kind 是 stat 的才写，写 ${HABIT_STATS.join(" / ")}`);
    text(`${at}.name.all`, f.name?.all, 8);
    for (const [k, v] of Object.entries(f.name ?? {})) {
      if (k !== "all" && !STAGES.includes(k)) errors.push(`${at}.name: 不认识的年纪 "${k}"`);
      text(`${at}.name.${k}`, v, 8);
    }
    text(`${at}.do`, f.do, 20);
    text(`${at}.cost`, f.cost, 16);
    text(`${at}.on`, f.on, 24);
    for (const k of ["up", "down"]) if (!Array.isArray(f[k]) || !f[k].length || !f[k].every((x) => FOCUS_MARKS.includes(x))) errors.push(`${at}.${k}: 至少一样，只有 ${FOCUS_MARKS.join(" / ")}（没有白给的）`);
    if (!(isNum(f.low) && f.low >= 0 && f.low < 100)) errors.push(`${at}.low: 0 ~ 100`);
    if (f.way && !(["push", "half"].includes(f.way.kind) && isNum(f.way.chance) && f.way.chance > 0 && f.way.chance <= 1)) errors.push(`${at}.way: { kind: push | half, chance: 0~1 }`);
    if (f.age && !(f.age.length === 2 && f.age.every(Number.isInteger) && f.age[0] <= f.age[1])) errors.push(`${at}.age: [从, 到]`);
    for (const fl of f.flags ?? []) consumed.push([at, fl]);
    produced.add(`fo_${f.id}`);
    produced.add(`fd_${f.id}`);
    focus.list.push(f);
  }
  if (new Set(focus.list.map((f) => f.id)).size !== focus.list.length) errors.push("focus.yaml: id 重复");
  // 哪个岁数都得有得选：至少三样摆得出来（学手艺、陪孩子要看人，不数）
  for (const age of focus.ages) {
    const n = focus.list.filter((f) => !f.flags && f.kind !== "craft" && (!f.age || (age >= f.age[0] && age <= f.age[1]))).length;
    if (n < 3) errors.push(`focus.yaml: ${age} 岁只摆得出 ${n} 样，至少三样`);
  }
}

// ---------- 传承：留给下一世的痕迹、能解开天赋的事 ----------
// 规则自己会打的标记，内容里不能发（发了分不清是谁打的）
for (const f of produced) {
  if (String(f).startsWith("leg_") || String(f).startsWith("x_")) errors.push(`标记 "${f}"：leg_ 和 x_ 开头的由规则打（server/src/legacy.ts），内容里不能发`);
}
for (const f of [...LEGACY_DERIVED_FLAGS, ...LEGACY_BIRTH_FLAGS]) produced.add(f);
// 内容里谁要求了 leg_<共同标记>，那个共同标记就会留给下一世（上一世两个人一起做过，这一世出生就带着 leg_ 标记）
const legacyTraces = [];
for (const [where, f] of consumed) {
  if (!String(f).startsWith("leg_") || LEGACY_BIRTH_FLAGS.includes(f)) continue;
  const from = String(f).slice(4);
  if (!from.startsWith("p_")) errors.push(`${where}: "${f}" 只能接共同标记（leg_p_…），上一世两个人一起做过的事才留得下来`);
  else if (!produced.has(from)) errors.push(`${where}: "${f}" 对应的共同标记 "${from}" 没有任何共鸣会打上`);
  else {
    if (!legacyTraces.includes(from)) legacyTraces.push(from);
    produced.add(f);
  }
}
legacyTraces.sort();
const legacyMarks = [...new Set(talents.filter((t) => t.unlock).map((t) => t.unlock))].sort();

// ---------- 图鉴和差一点（server/src/atlas.ts）----------
const atlas = { hidden: [], sad: [], riddles: {}, says: {} };
{
  const raw = load("atlas.yaml") ?? {};
  checkKeys("atlas", raw, ["hidden", "sad", "riddles", "says"]);
  const endingIds = new Set([...endings.pair, ...endings.lives].map((e) => e.id));
  const rememberedIds = new Set(remembered.map((a) => a.id));
  for (const id of raw.hidden ?? []) {
    if (!endingIds.has(id) && !rememberedIds.has(id)) errors.push(`atlas.hidden: 没有结局或街坊记住的事 "${id}"`);
    else atlas.hidden.push(id);
  }
  for (const id of raw.sad ?? []) {
    if (!endingIds.has(id)) errors.push(`atlas.sad: 没有结局 "${id}"`);
    else atlas.sad.push(id);
  }
  for (const [id, t] of Object.entries(raw.riddles ?? {})) {
    if (!endingIds.has(id)) errors.push(`atlas.riddles: 没有结局 "${id}"`);
    else if (atlas.hidden.includes(id)) errors.push(`atlas.riddles.${id}: 藏着的结局不写谜面（图鉴里只有一个空框）`);
    else if ([...String(t)].length > 16) errors.push(`atlas.riddles.${id}: 超过 16 字`);
    else atlas.riddles[id] = String(t);
  }
  // 接下家里营生的那些一生：按人家自动写
  for (const e of endings.lives) {
    if (atlas.riddles[e.id] || atlas.hidden.includes(e.id)) continue;
    const fl = e.requires.flags ?? [];
    const fam = families.find((f) => fl.length === 2 && fl.includes("took_over") && f.traits.includes(fl.find((x) => x !== "took_over")));
    if (fam) atlas.riddles[e.id] = `生在${String(fam.name).split(" · ")[0]}，接下了家里的营生。`;
  }
  for (const part of ["pair", "lives"]) {
    for (const e of endings[part]) {
      if (!atlas.hidden.includes(e.id) && !atlas.riddles[e.id]) errors.push(`atlas.riddles: 结局 "${e.id}" 没有谜面（没见过的时候，图鉴里那一格写什么）`);
    }
  }
  for (const [f, t] of Object.entries(raw.says ?? {})) {
    if (!produced.has(f)) errors.push(`atlas.says.${f}: 没有任何人家、天赋、选项或规则会打上这个标记`);
    else if ([...String(t)].length > 14) errors.push(`atlas.says.${f}: 超过 14 字`);
    else atlas.says[f] = String(t);
  }
}


// ---------- 年代大事（eras.yaml）：出生年代、日历年、一件件大事（规则在 server/src/era.ts，说明见 docs/ERAS.md） ----------
// 引擎读 era_* 标记：行动、关口选项、事件、路线的 requires 都能读它。lines 编进关口选项的 eraLines（引擎的 lifeOptionMin），
// 单位和给人看的一样：分数线按百分制分，积蓄 / 亲近线按块 / 分。
const ERA_KEYS = ["id", "year", "until", "title", "text", "flags", "clears", "lines", "wages", "hits"];
const ERA_HIT_KEYS = ["requires", "text", "flags", "clears", "money", "savings", "move", "door"];
const ERA_HIT_REQ_KEYS = ["flags", "notFlags", "minAge", "maxAge"];
const eras = { decades: [], cohorts: [], events: [] };
{
  let raw = {};
  try { raw = load("eras.yaml") ?? {}; } catch (e) { errors.push(`eras.yaml: 读不了（${e.message}）`); }
  checkKeys("eras.yaml", raw, ["decades", "cohorts", "events"]);
  for (const [i, d] of (raw.decades ?? []).entries()) {
    const at = `eras.decades[${i}]`;
    checkKeys(at, d, ["from", "name", "look"]);
    if (!Number.isInteger(d.from)) errors.push(`${at}.from: 要是年份`);
    needText(`${at}.name`, d.name, 6);
    if (!STAGES.includes(d.look)) errors.push(`${at}.look: 要是 ${STAGES.join(" / ")} 之一（客户端用哪一套街景）`);
    if (i > 0 && d.from <= raw.decades[i - 1].from) errors.push(`${at}: from 要从早到晚排`);
    eras.decades.push({ from: d.from, name: d.name, look: d.look });
  }
  const cohortIds = new Set();
  for (const [i, co] of (raw.cohorts ?? []).entries()) {
    const at = `eras.cohorts#${co.id ?? i}`;
    checkKeys(at, co, ["id", "name", "born", "weight", "note", "default"]);
    if (!co.id || cohortIds.has(co.id)) errors.push(`${at}: id 缺少或重复`);
    cohortIds.add(co.id);
    needText(`${at}.name`, co.name, 8);
    needText(`${at}.note`, co.note, 30);
    if (!Number.isInteger(co.born)) errors.push(`${at}.born: 要是年份`);
    if (!(co.weight > 0)) errors.push(`${at}.weight: 要大于 0`);
    if (eras.decades.length && co.born < eras.decades[0].from) errors.push(`${at}: 生得比 decades 第一条还早`);
    eras.cohorts.push({ id: co.id, name: co.name, born: co.born, weight: co.weight, note: co.note, ...(co.default ? { default: true } : {}) });
  }
  if (eras.cohorts.length && eras.cohorts.filter((c) => c.default).length !== 1) errors.push("eras.cohorts: 要有且只有一个 default: true（老存档和测试用它）");
  const msById = new Map(milestones.map((m) => [m.id, m]));
  const eraIds = new Set();
  const eraFlagOwner = new Map();
  for (const [i, ev] of (raw.events ?? []).entries()) {
    const at = `eras.events#${ev.id ?? i}`;
    checkKeys(at, ev, ERA_KEYS);
    if (!ev.id || eraIds.has(ev.id)) errors.push(`${at}: id 缺少或重复`);
    eraIds.add(ev.id);
    if (!Number.isInteger(ev.year)) errors.push(`${at}.year: 要是年份`);
    if (ev.until != null && !(Number.isInteger(ev.until) && ev.until > ev.year)) errors.push(`${at}.until: 要是比 year 晚的年份`);
    needText(`${at}.title`, ev.title, 7);
    needText(`${at}.text`, ev.text, 45);
    if (/\d{4}|[一二三四五六七八九〇零]{4}年/.test(String(ev.text) + String(ev.title))) errors.push(`${at}: 不写年份（GDD），用「八十年代末」这种说法`);
    const flags = ev.flags ?? [];
    if (!Array.isArray(flags) || flags.length === 0) errors.push(`${at}.flags: 至少一个 era_ 开头的标记`);
    for (const f of flags) {
      if (!String(f).startsWith("era_")) errors.push(`${at}.flags: "${f}" 要以 era_ 开头`);
      if (eraFlagOwner.has(f)) errors.push(`${at}.flags: "${f}" 已经由 ${eraFlagOwner.get(f)} 发了（一个年代标记只由一件事发，until 才摘得干净）`);
      eraFlagOwner.set(f, ev.id);
      produced.add(f);
    }
    for (const f of ev.clears ?? []) if (!String(f).startsWith("era_")) errors.push(`${at}.clears: 只能摘 era_ 标记`);
    for (const [key, d] of Object.entries(ev.lines ?? {})) {
      const [mid, oid] = key.split(".");
      const ms = msById.get(mid);
      const o = ms?.options.find((x) => x.id === oid);
      if (!o) { errors.push(`${at}.lines.${key}: 没有这个关口选项（<关口id>.<选项id>）`); continue; }
      if (!o.min) { errors.push(`${at}.lines.${key}: 这条路没有线，挪不了`); continue; }
      if (typeof d !== "number" || d === 0) { errors.push(`${at}.lines.${key}: 要是不为 0 的数`); continue; }
      const w = o.score ?? ms.score ?? {};
      const raw = !!(w.money || w.close);
      const dd = raw ? d : d / 10;
      if (o.min + dd <= 0) errors.push(`${at}.lines.${key}: 挪完线 ≤ 0`);
      if (Math.abs(dd) > o.min * 0.6) errors.push(`${at}.lines.${key}: 一次挪了线的六成以上，太猛`);
      (o.eraLines ??= []).push({ flags: [...flags], d: Math.round(dd * 100) / 100 });
    }
    for (const [f, x] of Object.entries(ev.wages ?? {})) {
      if (!(typeof x === "number" && x > 0 && x <= 3)) errors.push(`${at}.wages.${f}: 要是 0~3 之间的乘数`);
      consumed.push([`${at}.wages`, f]);
    }
    const hits = (ev.hits ?? []).map((h, hi) => {
      const hat = `${at}.hits[${hi}]`;
      checkKeys(hat, h, ERA_HIT_KEYS);
      checkKeys(`${hat}.requires`, h.requires ?? {}, ERA_HIT_REQ_KEYS);
      needText(`${hat}.text`, h.text, 30);
      for (const f of h.requires?.flags ?? []) consumed.push([`${hat}.requires`, f]);
      for (const f of h.requires?.notFlags ?? []) consumed.push([`${hat}.requires`, f]);
      for (const f of h.flags ?? []) produced.add(f);
      if (h.money != null && typeof h.money !== "number") errors.push(`${hat}.money: 要是数`);
      if (h.savings != null && !(h.savings > 0 && h.savings <= 2)) errors.push(`${hat}.savings: 要是 0~2 之间的乘数`);
      // 搬家（birth.ts → birthMove）：搬到哪张人家的图；搬成了真对门的，两边各换一句
      if ((h.move == null) !== (h.door == null)) errors.push(`${hat}: move 和 door 要一起写`);
      if (h.move != null) {
        if (!map.scenes.find((x) => x.id === h.move)?.home) errors.push(`${hat}.move: ${h.move} 不是人家的图`);
        checkKeys(`${hat}.door`, h.door ?? {}, ["self", "other"]);
        for (const k of ["self", "other"]) { needText(`${hat}.door.${k}`, h.door?.[k], 30); if (!h.door?.[k]?.includes("{ta}")) errors.push(`${hat}.door.${k}: 写上 {ta}`); }
      }
      return { requires: h.requires ?? {}, text: h.text, flags: h.flags ?? [], clears: h.clears ?? [], money: h.money ?? 0, savings: h.savings ?? 1, ...(h.move ? { move: h.move, door: h.door } : {}) };
    });
    eras.events.push({ id: ev.id, year: ev.year, until: ev.until ?? null, title: ev.title, text: ev.text, flags, clears: ev.clears ?? [], lines: ev.lines ?? {}, wages: ev.wages ?? {}, hits });
  }
  // 每件大事至少要动一样：挪线、乘工钱、落到人头上，或者有内容读它的标记。纯新闻不收
  const read = new Set(consumed.map(([, f]) => f));
  for (const ev of eras.events) {
    const moves = Object.keys(ev.lines).length || Object.keys(ev.wages).length || ev.hits.length || ev.flags.some((f) => read.has(f));
    if (!moves) errors.push(`eras.events#${ev.id}: 什么都不动（没有 lines / wages / hits，也没有内容读 ${ev.flags.join("、")}），纯新闻不收`);
  }
  for (const ev of eras.events) for (const f of ev.clears) if (!eraFlagOwner.has(f)) errors.push(`eras.events#${ev.id}.clears: 没有哪件大事发 "${f}"`);
}

// ---------- 本事挪的线（skills.yaml 的 lines）：和年代大事同一条路，编进关口选项的 eraLines ----------
{
  const msById = new Map(milestones.map((m) => [m.id, m]));
  const read = new Set(consumed.map(([, f]) => f));
  for (const k of skills.list) {
    const at = `skills#${k.id}`;
    if (!skillTaught.has(k.id)) errors.push(`${at}: 没有哪件事教它（map.yaml 里没有 learns: ${k.id} 的行动）`);
    for (const [key, d] of Object.entries(k.lines)) {
      const [mid, oid] = key.split(".");
      const ms = msById.get(mid);
      const o = ms?.options.find((x) => x.id === oid);
      if (!o) { errors.push(`${at}.lines.${key}: 没有这个关口选项（<关口id>.<选项id>）`); continue; }
      if (!o.min) { errors.push(`${at}.lines.${key}: 这条路没有线，挪不了`); continue; }
      if (typeof d !== "number" || !(d < 0)) { errors.push(`${at}.lines.${key}: 本事只把线往下挪，要是负数`); continue; }
      const w = o.score ?? ms.score ?? {};
      const raw = !!(w.money || w.close);
      const dd = raw ? d : d / 10;
      if (Math.abs(dd) > o.min * 0.25) errors.push(`${at}.lines.${key}: 一样本事挪了线的四分之一以上，太猛`);
      (o.eraLines ??= []).push({ flags: [`sk_${k.id}`], d: Math.round(dd * 100) / 100 });
    }
    // 每样本事至少要有一处用：挪线，或者有内容 / 规则读它的标记。学了没用的不收
    if (!Object.keys(k.lines).length && !read.has(`sk_${k.id}`)) errors.push(`${at}: 学到手什么都不动（没有 lines，也没有内容读 sk_${k.id}）`);
  }
  // 爱好练到几级也挪线（pursuits/*.yaml 的 lines）：标记 pu_<爱好>_<级> 一级一个、一直留着，所以写的是「到了这一级再低几分」，一级一级累加
  // 街坊处到第几层挪的线（folk.yaml 的 lines）也走这儿，标记是 fk_<谁>_<层>
  for (const [at, id, lines, flagOf] of pursuitLines) for (const [lv, moves] of Object.entries(lines)) {
    if (!(Number(lv) >= 1 && Number(lv) <= 10)) { errors.push(`${at}.${lv}: 几级（1 ~ 10）`); continue; }
    for (const [key, d] of Object.entries(moves ?? {})) {
      const [mid, oid] = key.split(".");
      const o = msById.get(mid)?.options.find((x) => x.id === oid);
      if (!o?.min) { errors.push(`${at}.${lv}.${key}: 没有这个关口选项，或者这条路没有线`); continue; }
      const w = o.score ?? msById.get(mid).score ?? {};
      if (w.money || w.close) { errors.push(`${at}.${lv}.${key}: 这条线看的是积蓄、亲近，练手艺挪不动`); continue; }
      if (!(typeof d === "number" && d < 0 && d >= -10)) { errors.push(`${at}.${lv}.${key}: 只往下挪，一级最多 10 分`); continue; }
      (o.eraLines ??= []).push({ flags: [flagOf ? flagOf(lv) : `pu_${id}_${lv}`], d: Math.round(d * 10) / 100 });
    }
  }
  // 几样本事加上年代大事一起挪，线不能挪没了
  for (const ms of milestones) for (const o of ms.options) {
    if (!o.min || !o.eraLines || !o.eraLines.some((l) => /^(sk|pu|fk)_/.test(String(l.flags[0])))) continue;
    const down = o.eraLines.filter((l) => l.d < 0).reduce((a, l) => a + l.d, 0);
    if (o.min + down <= o.min * 0.35) errors.push(`events#${ms.id}.${o.id}: 年代和本事加起来把线挪掉了六成半以上（${o.min} → ${Math.round((o.min + down) * 100) / 100}）`);
  }
}

// ---------- 能走的城里能做的事（town.yaml、town.places.json，规则在 server/src/town.ts，说明见 docs/TOWN_DEEDS.md） ----------
const town = readTown({ raw: load("town.yaml") ?? {}, places: load("town.places.json") ?? { 地点: [] }, map, pursuits: pursuits.list, folk: folk.folks ?? [], produced, consume: (f, at) => consumed.push([at, f]), errors, checkKeys });

const orphan = consumed.filter(([, f]) => !produced.has(f));
for (const [where, f] of orphan) errors.push(`${where}: 要求标记 "${f}"，但没有任何人家、天赋、选项或共鸣会打上它（多半是拼错了）`);

// ---------- 街景：街坊、摊子、车，随年代更替（只给客户端，不进服务端） ----------
const street = load("street.yaml");
{
  const spritesPath = join(root, "client", "art", "street", "sprites.json");
  let sprites = null;
  try { sprites = JSON.parse(readFileSync(spritesPath, "utf8")).sprites; } catch { /* 美术还没生成时不查精灵名 */ }
  const checkCommon = (at, o) => {
    if (!o.id) errors.push(`${at}: 缺少 id`);
    if (!o.sprite) errors.push(`${at}: 缺少 sprite`);
    else if (sprites && !sprites[o.sprite]) errors.push(`${at}: 没有精灵 ${o.sprite}（先在 tools/art/street.py 里画，再运行它）`);
    for (const e of o.eras ?? []) if (!STAGES.includes(e)) errors.push(`${at}: eras 里的 ${e} 不是人生阶段（${STAGES.join(" / ")}）`);
    if (o.hours && !(Array.isArray(o.hours) && o.hours.length === 2)) errors.push(`${at}: hours 应为 [起始分钟, 结束分钟]`);
    for (const k of Object.keys(o.lines ?? {})) if (k !== "default" && !STAGES.includes(k)) errors.push(`${at}: lines.${k} 不是人生阶段，也不是 default`);
    if (o.lines && !o.name) errors.push(`${at}: 会说话的要有 name`);
  };
  const ids = new Set();
  for (const st of STAGES) if (!street.eras?.[st]?.name) errors.push(`street.eras.${st}: 缺少 name`);
  for (const [part, list] of [["npcs", street.npcs ?? []], ["props", street.props ?? []]]) {
    for (const o of list) {
      const at = `street.${part}#${o.id ?? "?"}`;
      checkCommon(at, o);
      if (ids.has(o.id)) errors.push(`${at}: id 重复`);
      ids.add(o.id);
      if (!(Array.isArray(o.at) && o.at.length === 2)) errors.push(`${at}: at 应为 [x, y]`);
      if (o.hide_when && !actionIds.has(o.hide_when)) errors.push(`${at}: hide_when 未知行动 ${o.hide_when}`);
    }
  }
  for (const t of street.traffic ?? []) {
    const at = `street.traffic#${t.id ?? "?"}`;
    checkCommon(at, t);
    if (!["pass", "taxi"].includes(t.kind)) errors.push(`${at}: kind 必须是 pass / taxi`);
    if (!(t.speed > 0) || typeof t.lane !== "number") errors.push(`${at}: 需要 lane（y 坐标）和 speed`);
    if (!(Array.isArray(t.gap) && t.gap.length === 2)) errors.push(`${at}: gap 应为 [最短秒, 最长秒]`);
  }
}

// ---------- 双人戏（duo.yaml）：一辈子各演一回的几场（tools/duo-content.mjs） ----------
const duo = buildDuo(load("duo.yaml"), events, story.events, { errors, checkKeys, checkRequires, checkDeltas, checkPairFlags, REQ_KEYS, SELF_KEYS, BOND_KEYS, STAGES });
for (const e of [...events, ...story.events]) if (e.talk && e.duo) errors.push(`talk.agree#${e.id}: 挂了双人戏的事不商量`);

if (errors.length) {
  console.error(`内容校验失败（${errors.length} 处）：\n  - ` + errors.join("\n  - "));
  process.exit(1);
}

// 人际圈子：门路的 fade 是关口 id；每一笔人情（owe_*）有路欠下、有事来讨，来讨的事每个选项都把它了了（docs/CIRCLE.md）
for (const t of circle.ties) for (const id of t.fade) if (!milestones.some((m) => m.id === id)) errors.push(`circle.ties#${t.id}.fade: 没有关口 "${id}"`);
for (const owe of circle.owes) {
  if (!events.some((e) => e.options.some((o) => (o.effects?.flags ?? []).includes(owe)))) errors.push(`circle.owes: 没有哪条路欠下 "${owe}"`);
  const collect = events.filter((e) => (e.requires?.flags ?? []).includes(owe));
  if (!collect.length) errors.push(`circle.owes: 没有事来讨 "${owe}"（events 里 requires.flags 带它）`);
  for (const e of collect) if (!e.options.every((o) => (o.effects?.drop ?? []).includes(owe))) errors.push(`events#${e.id}: 来讨 ${owe} 的事，每个选项都要 drop 它（这笔人情了了）`);
}
for (const e of events) for (const o of e.options) for (const f of o.effects?.flags ?? []) {
  if (String(f).startsWith("owe_") && !circle.owes.includes(f)) errors.push(`events#${e.id}.${o.id}: 人情 "${f}" 不在 circle.yaml 的 owes 里`);
}

// ---------- 一个人过时对门的那个人（pal.yaml，规则在 server/src/pal.ts，说明见 docs/PAL.md） ----------
const PAL_LINES = ["invite", "invite_wish", "invite_yours", "again", "join", "joined", "duty", "half", "sleep", "vow_ask", "vow_yes", "vow_other", "photo_yes"];
const PAL_WITH_ACT = ["invite", "invite_wish", "invite_yours", "again"];
const palRaw = load("pal.yaml") ?? {};
checkKeys("pal.yaml", palRaw, ["invite", "follow", "linger", "vow", "lines"]);
checkKeys("pal.yaml.vow", palRaw.vow, ["ask", "yes"]);
checkKeys("pal.yaml.invite", palRaw.invite, ["perDay", "wishPerDay", "chance", "closeAt", "closeChance", "wish", "yours", "near"]);
checkKeys("pal.yaml.follow", palRaw.follow, ["own", "wish", "invite"]);
checkKeys("pal.yaml.linger", palRaw.linger, ["chance", "seconds"]);
checkKeys("pal.yaml.lines", palRaw.lines, PAL_LINES);
const pal = {
  invite: { perDay: 1, wishPerDay: 2, chance: 0.2, closeAt: 60, closeChance: 0.3, wish: 0.8, yours: 0.6, near: 110, ...(palRaw.invite ?? {}) },
  follow: { own: 0.6, wish: 0.45, invite: 0.5, ...(palRaw.follow ?? {}) },
  linger: { chance: 0, seconds: 0, ...(palRaw.linger ?? {}) },
  vow: { ask: 0, yes: 0, ...(palRaw.vow ?? {}) },
  lines: palRaw.lines ?? {},
};
{
  const chance = (at, v) => { if (!(isNum(v) && v >= 0 && v <= 1)) errors.push(`pal.yaml.${at}: 是个可能（0 ~ 1）`); };
  for (const k of ["chance", "closeChance", "wish", "yours"]) chance(`invite.${k}`, pal.invite[k]);
  for (const k of ["own", "wish", "invite"]) chance(`follow.${k}`, pal.follow[k]);
  chance("linger.chance", pal.linger.chance);
  for (const k of ["ask", "yes"]) chance(`vow.${k}`, pal.vow[k]);
  for (const k of ["perDay", "wishPerDay"]) if (!(Number.isInteger(pal.invite[k]) && pal.invite[k] >= 0 && pal.invite[k] <= 5)) errors.push(`pal.yaml.invite.${k}: 一天最多约几回（0 ~ 5 的整数；一天只有五段）`);
  if (!(isNum(pal.invite.near) && pal.invite.near >= 40 && pal.invite.near <= 400)) errors.push("pal.yaml.invite.near: 走到跟前多近再开口（40 ~ 400 像素）");
  if (!(isNum(pal.invite.closeAt) && pal.invite.closeAt >= 0 && pal.invite.closeAt <= 100)) errors.push("pal.yaml.invite.closeAt: 亲近到多少算走得近（0 ~ 100）");
  if (!(isNum(pal.linger.seconds) && pal.linger.seconds >= 0 && pal.linger.seconds <= 10)) errors.push("pal.yaml.linger.seconds: 多想几秒（0 ~ 10；再长就是让人干等）");
  for (const k of PAL_LINES) {
    const list = pal.lines[k];
    if (!Array.isArray(list) || !list.length) { errors.push(`pal.yaml.lines.${k}: 至少写一句`); continue; }
    list.forEach((t, i) => {
      const at = `pal.yaml.lines.${k}[${i}]`;
      if (typeof t !== "string" || !t.trim()) return errors.push(`${at}: 要是一句话`);
      const bare = t.replace("{act}", "");
      if (bare.includes("{") || bare.includes("}")) errors.push(`${at}: 只认 {act} 这一个空，一句里只能有一处`);
      if (PAL_WITH_ACT.includes(k) !== t.includes("{act}")) errors.push(`${at}: ${PAL_WITH_ACT.includes(k) ? "约人的话要带 {act}（约的是哪件事）" : "这一句不是约人的，不带 {act}"}`);
      if ([...bare].length > 20) errors.push(`${at}: 太长了（${[...bare].length} 字，{act} 不算，最多 20）：要冒在头顶上`);
      if (/[他她]/.test(t)) errors.push(`${at}: 不写他 / 她（docs/AFTER.md 第三节）`);
    });
  }
}

// 内容版本 = 内容本身的指纹。服务器在 lifeline_open 里报出它的版本，客户端发现和自己带的不一样，
// 就用 content_get 把服务器这份下载下来用（改剧情只需要更新服务器，不用两台手机重装 APK）。
// ---------- 使坏：背后贴条、互相起外号（prank.yaml，规则在 server/src/back.ts、nick.ts，说明见 docs/PRANK.md） ----------
const prankRaw = load("prank.yaml") ?? {};
checkKeys("prank.yaml", prankRaw, ["back", "nick"]);
const prank = { back: prankRaw.back ?? {}, nick: prankRaw.nick ?? {} };
{
  const B = prank.back, N = prank.nick, len = (t) => [...String(t ?? "")].length;
  checkKeys("prank.yaml.back", B, ["from", "gap", "reach", "points", "mood", "pal", "places", "gone", "lost", "past", "folks", "draws"]);
  checkKeys("prank.yaml.nick", N, ["ages", "late", "max", "grown", "kid", "adult"]);
  for (const [k, lo, hi] of [["from", 4, 12], ["gap", 1, 20], ["reach", 80, 320], ["points", 100, 700], ["mood", 0, 10]]) if (!(isNum(B[k]) && B[k] >= lo && B[k] <= hi)) errors.push(`prank.yaml.back.${k}: ${lo} ~ ${hi}`);
  if (!(B.pal && isNum(B.pal.gap) && isNum(B.pal.chance))) errors.push("prank.yaml.back.pal: { gap, chance }");
  // 一句话里 {w} {g} 各按两个字算
  const said = (at, t, max, tags) => {
    const bare = String(t ?? "").replace(/\{([a-z]+)\}/g, (all, n) => (tags.includes(n) ? "某某" : all));
    if (!t || /[{}]/.test(bare)) errors.push(`${at}: 花括号里只能是 ${tags.join(" / ") || "（没有）"}`);
    if (len(bare) > max) errors.push(`${at}: ${len(bare)} 字，上限 ${max}`);
    if (/他|她/.test(bare)) errors.push(`${at}: 不写他 / 她`);
  };
  let until = B.from;
  for (const [i, p] of (B.places ?? []).entries()) {
    const at = `prank.yaml.back.places#${p.id ?? i}`;
    checkKeys(at, p, ["id", "until", "put", "noon", "stay", "felt", "day"]);
    if (!(p.until > until)) errors.push(`${at}.until: 一个比一个大`);
    until = p.until;
    if (!p.put || len(p.put) > 9) errors.push(`${at}.put: 1 ~ 9 字`);
    for (const k of ["felt", "day"]) said(`${at}.${k}`, p[k], 40, ["w", "g"]);
  }
  if (!B.places?.length || until < 120) errors.push("prank.yaml.back.places: 最后一样要管到 120 岁往后");
  said("prank.yaml.back.gone", B.gone, 40, ["w", "g"]);
  said("prank.yaml.back.lost", B.lost, 40, ["w", "g", "put"]);
  said("prank.yaml.back.past", B.past, 20, []);
  if (!(B.folks?.length >= 4)) errors.push("prank.yaml.back.folks: 至少四句");
  for (const [i, t] of (B.folks ?? []).entries()) { said(`prank.yaml.back.folks[${i}]`, t, 16, []); if (/背|贴|纸|条/.test(t)) errors.push(`prank.yaml.back.folks[${i}]: 点破了（${t}）`); }
  B.draws = (B.draws ?? []).map((d, i) => {
    const at = `prank.yaml.back.draws#${d.id ?? i}`;
    checkKeys(at, d, ["id", "text", "from", "until", "ink"]);
    const ink = (d.ink ?? []).map((x) => inkOf(x)).map((x) => (x ? `q${x.replace(/^[qm]/, "")}` : null));
    if (!ink.length || ink.includes(null)) errors.push(`${at}.ink: 有一笔看不懂`);
    if (ink.reduce((n, x) => n + ((x?.length ?? 1) - 1) / 4, 0) > B.points) errors.push(`${at}.ink: 点太多，上限 ${B.points}`);
    if (!d.text || len(d.text) > 5) errors.push(`${at}.text: 1 ~ 5 字`);
    return { id: d.id, text: d.text, from: d.from, until: d.until, ink };
  });
  for (let a = B.from; a < 100; a++) if (B.draws.filter((d) => a >= d.from && a < d.until).length < 3) { errors.push(`prank.yaml.back.draws: ${a} 岁不到三样`); break; }
  if (!N.ages?.length || !N.ages.every((a, i) => Number.isInteger(a) && a > (N.ages[i - 1] ?? 3))) errors.push("prank.yaml.nick.ages: 整数，一个比一个大");
  if (!Array.isArray(N.late) || !N.late.every((a, i) => Number.isInteger(a) && a > (N.late[i - 1] ?? N.ages?.[0]) && !N.ages?.includes(a))) errors.push("prank.yaml.nick.late: 整数，一个比一个大，比 ages 头一个大，也别和 ages 重");
  if (!(Number.isInteger(N.max) && N.max >= 2 && N.max <= 5)) errors.push("prank.yaml.nick.max: 2 ~ 5");
  for (const k of ["kid", "adult"]) if (N[k]?.length !== 6 || new Set(N[k]).size !== 6 || N[k].some((t) => len(t) < 1 || len(t) > N.max)) errors.push(`prank.yaml.nick.${k}: 六个不一样的，每个最多 ${N.max} 字`);
}

const body = { drama, events, families, talents, map, tracks, endings, rules, checks, duet, duo, letters, heirlooms, remembered, legacy: { traces: legacyTraces, marks: legacyMarks }, atlas, story, eras, home, nest, circle, skills: { many: skills.many, list: skills.list.map(({ lines, ...k }) => k) }, wishes, promises, habits, sealed, focus, nature, prank, tell, shifts, pal, birth, secrets, pursuits, sport, work, folk: { ...folk, folks: (folk.folks ?? []).map(({ lines, ...f }) => f) }, town };
const version = createHash("sha256").update(JSON.stringify(body)).digest("hex").slice(0, 12);
const content = { version, ...body };
const json = JSON.stringify(content, null, 1);
writeFileSync(join(root, "client", "data", "content.json"), json + "\n");
// 事件过了一千件，写成一整个字面量 tsc 会报 TS2590（类型的并集太大，算不下）。切成几段各自对类型，再接起来，顺序不变
const EVENTS_PER_PART = 300;
const eventParts = [];
for (let i = 0; i < events.length; i += EVENTS_PER_PART) eventParts.push(events.slice(i, i + EVENTS_PER_PART));
const partName = (i) => `CONTENT_EVENTS_${i + 1}`;
const EVENTS_HERE = "@@events@@";
const serverJson = JSON.stringify({ ...content, events: EVENTS_HERE }, null, 1)
  .replace(`"${EVENTS_HERE}"`, () => `${partName(0)}.concat(${eventParts.slice(1).map((_, i) => partName(i + 1)).join(", ")})`);
writeFileSync(
  join(root, "server", "src", "content.generated.ts"),
  `// 由 tools/build-content.mjs 生成，请修改 content/*.yaml 后运行 npm run content\n` +
    eventParts.map((part, i) => `var ${partName(i)}: Content["events"] = ${JSON.stringify(part, null, 1)};\n`).join("") +
    `var CONTENT: Content = ${serverJson};\n`,
);
writeFileSync(join(root, "client", "data", "street.json"), JSON.stringify(street, null, 1) + "\n");
{
  // 横版街坊：按图分好，横坐标照写（图自己的坐标），落在第几层地面按所在 area 的 floor，没有就是最底下一层
  const folks = {};
  const SLOT_IDS = ["morning", "am", "pm", "evening", "night"];
  for (const sc of rawScenes) {
    const list = [];
    for (const n of sc.npcs ?? []) {
      const at = `maps/${sc.file}.npcs.${n.id}`;
      if (!n.id || !isNum(n.at)) { errors.push(`${at}: 要有 id 和横坐标 at`); continue; }
      for (const e of n.eras ?? []) if (!STAGES.includes(e)) errors.push(`${at}.eras: 不认识的年纪 "${e}"`);
      for (const k of n.slots ?? []) if (!SLOT_IDS.includes(k)) errors.push(`${at}.slots: 不认识的时段 "${k}"（${SLOT_IDS.join(" / ")}）`);
      const area = (sc.areas ?? []).find((a) => Array.isArray(a.span) && n.at >= a.span[0] && n.at <= a.span[1]);
      const floor = n.floor ?? area?.floor ?? (sc.floors ?? [760]).length - 1;
      list.push({ id: n.id, name: n.name ?? n.id, at: n.at, floor, eras: n.eras ?? [], slots: n.slots ?? [], lines: n.lines ?? {} });
    }
    if (list.length) folks[sc.id] = list;
  }
  // 家里人（爱人、孩子）说的话：哪几档固定，client/scripts/world/kin.gd 按档取
  const KIN = { mate: ["morning", "evening", "night", "push", "half", "cold", "old", "song", "ji", "shao"], kid: ["small", "child", "teen", "grown"] };
  const kin = load("kin.yaml") ?? {};
  for (const who of Object.keys(kin)) if (!KIN[who]) errors.push(`kin.yaml: 不认识的 "${who}"（${Object.keys(KIN).join(" / ")}）`);
  for (const [who, keys] of Object.entries(KIN)) {
    for (const k of Object.keys(kin[who] ?? {})) if (!keys.includes(k)) errors.push(`kin.yaml.${who}: 不认识的 "${k}"（${keys.join(" / ")}）`);
    for (const k of keys) {
      const list = kin[who]?.[k];
      if (!Array.isArray(list) || !list.length) { errors.push(`kin.yaml.${who}.${k}: 至少写一句`); continue; }
      for (const line of list) if (typeof line !== "string" || [...line].length > 16) errors.push(`kin.yaml.${who}.${k}: 一句 16 字以内："${line}"`);
    }
  }
  if (errors.length) { console.error(errors.join("\n")); process.exit(1); }
  writeFileSync(join(root, "client", "data", "kin.json"), JSON.stringify(kin, null, 1) + "\n");
  writeFileSync(join(root, "client", "data", "folks.json"), JSON.stringify(folks, null, 1) + "\n");
}
const by = (k) => events.filter((e) => e.stage === k).length;
console.log(`✓ ${events.length} 个事件  ` + STAGES.map((s) => `${s}:${by(s)}`).join("  ") +
  `  |  ${families.length} 户人家  ${talents.length} 种天赋  ${map.zones.length} 个地点  ${map.actions.length} 种行动  ${tracks.length} 条路  ${milestones.length} 个关口` +
  `  |  主线 ${story.chapters.length} 章 ${new Set(story.events.map((e) => e.chapter + "." + e.beat)).size} 件（${story.events.length} 个变体）` +
  `  |  结局 ${endings.pair.length} 种 · 一生 ${endings.lives.length} 种  |  检定 ${checks.length} 处  |  搭上了 ${catchCount} 组` +
  `  |  下文 ${STAGES.map((st) => `${st}:${afterCover[st].have}/${afterCover[st].need}`).join(" ")}` +
  `  |  心思 ${focus.list.length} 样  习惯 ${habits.list.length} 个  拉钩 ${promises.list.length} 个  心愿 ${wishes.list.length} 桩（${wishes.list.filter((k) => k.any.length).length} 桩从这辈子里来）  |  老物件 ${heirlooms.length} 件  街坊记住的事 ${remembered.length} 条  痕迹 ${legacyTraces.length} 种  藏着的天赋 ${talents.filter((t) => t.unlock).length} 种  |  版本 ${version}`);
