// 学业这条线自己的口子（docs/STUDY.md 第三节、docs/PURSUITS.md 第 3 节「round 口子」）。每过一轮先问它，它不管（返回 null）就照 content/pursuits/study.yaml 的 makes 走。
// 纯函数：掷骰子用 freeRand(x.s)，自己要记的东西写在 x.own 里。
//
// 管两件事：
//   考试  在学校的岁数里，念满几轮来一场，照这个人的心智、级数、心情当场排名次。头一回进前十、前三、第一才算一样成果，平常只在头上冒一句。
//         前头后头总有个沈舟（content/events/study.yaml 里也是这个人），水平是定的，压过去要靠自己。
//   投稿  「写论文」写满几轮寄出去，隔两轮回信：登了，或者退回来改。退一回，改过的下一回好中一点。

/** 记在 PursuitEntry.own 里的一格 */
interface StudyOwn {
  /** 离下一场考试攒了几轮、考过几场、每一段学校考过的最好名次 */
  n?: number; ex?: number; best?: { [school: string]: number };
  /** 压过沈舟没有 */
  beat?: boolean;
  /** 手上那篇：写了几轮、寄出去还要等几轮（0 是没寄）、退回来改过几回 */
  w?: number; out?: number; rev?: number;
  /** 登过几篇 */
  pubs?: number;
}

/** 一场考试多少人、沈舟在哪个位置（离平均几个标准差）。键是 tracks.yaml 里路的 id 开头那一段 */
var STUDY_SCHOOLS: { id: string; from: string; of: number; shen: number; name: string }[] = [
  { id: "primary", from: "primary", of: 48, shen: 2.2, name: "全班" },
  { id: "junior", from: "junior", of: 320, shen: 2.7, name: "年级" },
  { id: "senior", from: "senior", of: 560, shen: 3, name: "年级" },
  { id: "senior", from: "retake", of: 560, shen: 3, name: "年级" },
];
var STUDY_EXAMS = ["小测", "月考", "期中", "月考", "期末"];
/** 念几轮考一场（掐表做卷子一轮顶两轮） */
var STUDY_EXAM_EVERY = 8;
/** 头一回进到这几名以里，是一样成果 */
var STUDY_TIERS = [1, 3, 10, 30];
var STUDY_TIER_TITLE: { [n: number]: string } = { 1: "头一个第一名", 3: "头一回进前三", 10: "头一回进前十", 30: "头一回进前三十" };

/** 一篇写几轮、寄出去等几轮、退回来改几轮 */
var STUDY_PAPER = { write: 5, wait: 2, fix: 2 };
/** 登出来的题目，照专业 */
var STUDY_PAPERS: { [major: string]: string[] } = {
  maj_math: ["一个反例", "三个引理", "关于一类数的分布", "一个引理的短证明", "二十年前的那一步"],
  maj_star: ["一颗变星的周期", "七年的亮度表", "北天的几颗暗星", "云缝里的一百个晚上", "四年亮一回"],
  maj_bridge: ["老桥墩的沉降", "一根梁的寿命", "风里的桥", "六十年前的铆钉", "过桥的人走多快"],
  maj_med: ["三百份病历", "夜里的心跳", "一种药的剂量", "七个不一样的人", "住在河边的病人"],
  maj_word: ["一个两边是手的字", "竹简上的水", "第七片的缺口", "两个方框", "漏抄的一行"],
};
var STUDY_PAPERS_ANY = ["一个小问题", "再谈那个小问题", "一处旧说法的更正", "一条脚注", "第二稿"];
var STUDY_PAPER_TEXTS = [
  "薄薄一本杂志，你的在后半本。你把那页折了个角。",
  "印错了一个标点。你拿钢笔改过来，又从头看了一遍。",
  "抽印本寄来二十份，送出去三份，剩下的摞在床底下。",
  "审稿的先生末一句写着：早该有人写这个了。",
  "楼下看门的把信封递给你，问里头是不是存折。",
];

/** 升得快的人落下的那几样，捎带着补上（pursuitSide）：老师送的书、抄过的错题、攒下的卷子，往后都要回来。几轮补一样；三十岁往后书包早收起来了 */
var STUDY_SIDE = ["given", "notebook", "sheets"];
var STUDY_SIDE_GAP = 8;

/** 比平均高 z 个标准差的人，前头还有百分之几 */
function studyAhead(z: number): number {
  return 1 / (1 + Math.exp(0.07056 * z * z * z + 1.5976 * z));
}

/** 这个人这会儿在学校里排得上几个标准差：心智为主，级数添一截，心情差了掉一截。同学们也一年比一年会念书 */
function studyStand(p: Person, age: number, lv: number): number {
  var mood = p.needs.mood < 30 ? -0.35 : p.needs.mood > 75 ? 0.15 : 0;
  return (p.stats.mind + lv * 0.25 - (5.6 + 0.2 * (age - 7))) / 1.15 + mood;
}

function studySchool(c: Content, p: Person, age: number): typeof STUDY_SCHOOLS[0] | null {
  var t = lifeTrack(c, p, age).id;
  for (var i = 0; i < STUDY_SCHOOLS.length; i++) if (t.indexOf(STUDY_SCHOOLS[i].from) === 0) return STUDY_SCHOOLS[i];
  return null;
}

function studyRank(z: number, of: number): number {
  return Math.min(of, 1 + Math.floor(studyAhead(z) * of));
}

/** 考一场。说一句名次；头一回进到哪一档、头一回压过沈舟，才算一样成果 */
function studyExam(x: PursuitCtx, own: StudyOwn, sc: typeof STUDY_SCHOOLS[0]): { made?: PursuitMade; say?: string } {
  var me = x.s.persons![x.role], jitter = function () { return (freeRand(x.s) - 0.5) * 0.7; };
  var name = STUDY_EXAMS[(own.ex || 0) % STUDY_EXAMS.length];
  own.ex = (own.ex || 0) + 1;
  var mine = studyStand(me, x.age, x.lv) + jitter(), theirs = sc.shen + jitter();
  var r = studyRank(mine, sc.of), shen = studyRank(theirs, sc.of);
  if (r === shen) { if (mine >= theirs) shen = r + 1; else r = shen + 1; }
  var best = own.best || (own.best = {}), was = best[sc.id] || sc.of + 1;
  if (r < was) best[sc.id] = r;
  var tier = 0;
  for (var i = STUDY_TIERS.length - 1; i >= 0; i--) if (r <= STUDY_TIERS[i] && was > STUDY_TIERS[i] && STUDY_TIERS[i] * 4 < sc.of) tier = STUDY_TIERS[i];
  var over = r < shen && !own.beat && x.lv >= 3;
  if (r < shen && x.lv >= 3) own.beat = true;
  var flags = (r === 1 ? ["st_first"] : []).concat(over ? ["st_beat"] : []);
  if (tier) return { made: {
    title: STUDY_TIER_TITLE[tier], tag: "exam", xp: 1.5, feat: tier === 1, flags: flags,
    text: tier === 1 ? name + "，" + sc.name + "第一。红榜头一行是你，沈舟在你底下。" : name + "，" + sc.name + "第 " + r + " 名。" + (r < shen ? "沈舟在你后头。" : "沈舟第 " + shen + "。"),
  } };
  if (over) return { made: { title: "压过沈舟一回", tag: "exam", xp: 1.5, flags: flags, text: name + "，你第 " + r + "，沈舟第 " + shen + "。沈舟把你的卷子借去看了一晚上。" } };
  // 两个人都在念：说 TA 的名次
  var ta = x.s.persons![lifeOther(x.role)], ts = x.duo && ta.alive ? studySchool(x.c, ta, x.age) : null;
  if (ts && ts.id === sc.id) {
    var tr = studyRank(studyStand(ta, x.age, pursuitLv(ta, x.id)) + jitter(), sc.of);
    if (tr === r) tr++;
    return { say: name + "：你第 " + r + "，TA 第 " + tr };
  }
  return { say: name + "第 " + r + "，沈舟第 " + shen };
}

/** 「写论文」过一轮：写着、等回信、登了或者退回来 */
function studyPaper(x: PursuitCtx, own: StudyOwn): { made?: PursuitMade; say?: string } | null {
  var me = x.s.persons![x.role];
  if (own.out) {
    own.out--;
    if (own.out > 0) return null;
    var odds = lifeClamp(0.02 + x.lv * 0.05 + (me.stats.mind - 8) * 0.05 + (own.rev || 0) * 0.22, 0.15, 0.95);
    if (freeRand(x.s) >= odds) {
      own.rev = (own.rev || 0) + 1;
      own.w = STUDY_PAPER.write - STUDY_PAPER.fix;
      return { say: own.rev === 1 ? "退回来了，让改第三节" : "又退了，这回只改两处" };
    }
    var list = STUDY_PAPERS_ANY, n = own.pubs || 0;
    for (var m in STUDY_PAPERS) if (lifeHasFlag(me, m)) list = STUDY_PAPERS[m];
    var title = "《" + list[n % list.length] + "》" + (n >= list.length ? "之" + "二三四五六七八九"[Math.min(7, Math.floor(n / list.length) - 1)] : "");
    own.pubs = n + 1;
    own.rev = 0;
    own.w = 0;
    return { made: {
      title: title, text: STUDY_PAPER_TEXTS[n % STUDY_PAPER_TEXTS.length], tag: "paper", xp: 2, money: 2, feat: n === 0 || n === 2,
      flags: own.pubs >= 3 ? ["st_pub", "st_pub3"] : ["st_pub"],
    } };
  }
  own.w = (own.w || 0) + 1;
  if (own.w >= STUDY_PAPER.write) { own.out = STUDY_PAPER.wait; return { say: own.rev ? "改好了，又寄出去了" : "稿子寄出去了" }; }
  if (own.pubs && freeRand(x.s) < 0.06) return { say: "有人在文章里提到了你" };
  return null;
}

var PURSUIT_STUDY: PursuitHooks = {
  round: function (x) {
    var own: StudyOwn = x.own, me = x.s.persons![x.role], sc = studySchool(x.c, me, x.age);
    if (sc) {
      own.n = (own.n || 0) + (x.way.id === "st_paper" ? 2 : 1);
      if (own.n >= STUDY_EXAM_EVERY) { own.n = 0; return studyExam(x, own, sc); }
    }
    if (x.way.id === "st_write") return studyPaper(x, own);
    var side = x.age < 30 ? pursuitSide(x, STUDY_SIDE, STUDY_SIDE_GAP) : null;
    if (side && !side.left) return { made: pursuitSideMade(side.m), say: side.m.tag === "given" ? "老师塞过来一本书" : side.m.tag === "sheets" ? "卷子又高了一截" : "错题也顺手抄满了" };
    if (me.needs.mood < 20 && freeRand(x.s) < 0.4) return { say: "看了三遍，没看进去" };
    return null;
  },
};
