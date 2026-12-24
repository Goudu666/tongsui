// 剪接（montage）：小时候没有要紧事的日子快快过去。人不走给你看，画面直接切到「已经在做那件事」；碰上事照旧停下来，一件不少、一分不变。
// 设计说明见 docs/FOCUS.md 第 7 节。这里只有「今天剪不剪」这一条规矩（纯函数）；怎么剪在 room.ts 的 roomSkims / roomCut，画面在 client/scripts/ui/skim_ui.gd。
//
// 为什么只剪小时候：三岁到十二岁一个日子只顶三个月，一共三十六个，占一辈子日子的一半；往后一个日子顶半年到好几年，值得一步一步过。

interface FocusContent {
  /** 到这个岁数为止，没有要紧事的日子剪着过；0 是不剪 */
  skim: number;
}

/** 剪着过的日子，电脑掂量、站着、换手的工夫快这么多倍。看事、问「过去吗」不快：那是给人看的 */
var SKIM_SPEED = 3;
/** 剪到离要去的地方这么近（像素）：看得见人走最后一步，坐下来 */
var SKIM_ENTER = 130;

/**
 * 一段（定心思的岁数，focus.yaml 的 ages）的头一天和最后一天慢慢过：头一天看清人长大了、换了什么地方；
 * 最后一天要翻收工页，章末「留一天」（keep.ts）接在它后头问
 */
function skimEdge(s: LifeState, c: Content): boolean {
  var span = function (turn: number) { return focusSpan(c, lifeAgeAt(turn)); };
  if (s.turn < 1) return false; // 一世的头一天，要紧的就是见面那一场；演完了、心思也定了，剩下半天剪过去
  return span(s.turn) !== span(s.turn - 1) || span(s.turn) !== span(s.turn + 1);
}

/**
 * 今天这会儿剪不剪。要紧的不剪：一段的头尾两天、今天的关口、今天的主线（过完了，剩下的半天照剪）、出了门的日子、只剩一个人的日子。
 * 日子是不是自己在过、有没有人想自己来，是房间的事（roomSkims）
 */
function skimDay(s: LifeState, c: Content): boolean {
  if (!c.focus || !c.focus.skim || s.phase !== "life" || !s.world || !s.persons) return false;
  if (lifeAgeAt(s.turn) >= c.focus.skim || skimEdge(s, c) || worldMilestoneDue(s) || worldStoryPending(s, c)) return false;
  var w = s.world, view = storyView(s, c);
  for (var i = 0; i < ROLES.length; i++) {
    var r = ROLES[i];
    if (!s.persons[r].alive || (w.trip && w.trip[r]) || (view && view.next[r])) return false;
  }
  return true;
}
