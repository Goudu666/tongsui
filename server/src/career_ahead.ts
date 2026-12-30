// 前头的人（docs/WORK.md 第 3e 节，内容在 content/ahead.yaml）。纯函数，掷骰子不用。
// 干到八级，听说这一行前头还有谁：一位听说、碰着、赶上，一共五位，要一直干到十级往后好一阵。都赶上了，前头没人了，后头开始有人跟上来，没有头。
// 不用点，手上干着就算；换了行、退下来了，赶到哪儿还记着。

interface CareerDef { /** 五位都赶上以后，人家管你叫什么 */ crown: string; /** [叫什么, 听说, 走到一半, 赶上那天] */ ahead: string[][] }
interface Person { /** 各行赶到哪儿：[赶上几位, 这一位干了几轮（不到零是刚赶上一位，歇一阵）, 说到哪一步, 后头跟上来几个] */ ahead?: { [career: string]: number[] } }

/** 五位各要几级才听说、听说以后要干几轮；赶上一位歇几轮；前头没人以后，隔几轮后头来一个 */
var JOB_AHEAD = { lv: [8, 9, 10, 10, 10], need: [22, 28, 36, 44, 54], rest: 6, behind: 22 };

function careerAheadOf(p: Person, id: string): number[] {
  return (p.ahead && p.ahead[id]) || [0, 0, 0, 0];
}

function careerAheadPut(p: Person, id: string, a: number[]): void {
  var all: { [career: string]: number[] } = {};
  for (var o in p.ahead || {}) all[o] = p.ahead![o];
  all[id] = a;
  p.ahead = all;
}

/** 过一轮：够难的活算一轮，干得比级数低三级以上的算半轮 */
function careerAhead(s: LifeState, c: Content, role: Role, k: CareerDef, lv: number, way: PursuitWay): PursuitMade | null {
  var p = s.persons![role], a = careerAheadOf(p, k.id).slice(), at = a[0], who = k.ahead[at];
  if (who && lv < JOB_AHEAD.lv[at]) return null;
  a[1] += way.lv >= lv - 3 ? 1 : 0.5;
  var made: PursuitMade | null = null;
  if (!who) {
    if (a[1] >= JOB_AHEAD.behind) {
      var list = c.work!.behind, nth = a[3]++, from = aimHash(s.seed + role + k.id) % list.length;
      a[1] = 0;
      lifeApplySelf(p, { mood: 6 });
      made = { head: "后头的人", title: "第 " + a[3] + " 个", text: varyFill(s, c, role, { id: "behind_" + k.id, vary: true } as PursuitMake, nth, list[(from + nth) % list.length]), keep: false, xp: 1.6, money: 3 };
    }
  } else if (!a[2] && a[1] >= 0) {
    a[1] = 0;
    a[2] = 1;
    made = { head: at ? "前头还有人" : "听说了一位", title: who[0], text: who[1], keep: false };
  } else if (a[2] === 1 && a[1] >= JOB_AHEAD.need[at] / 2) {
    a[2] = 2;
    made = { head: "赶了一半", title: who[0], text: who[2], keep: false, xp: 1.6 };
  } else if (a[2] === 2 && a[1] >= JOB_AHEAD.need[at]) {
    var last = at === k.ahead.length - 1;
    a = [at + 1, last ? 0 : -JOB_AHEAD.rest, 0, a[3]];
    lifeApplySelf(p, { mood: last ? 14 : 10 });
    made = { head: last ? "前头没人了" : "赶上了", rate: 5, title: who[0], text: who[3], feat: true, keep: false, xp: 2.5, money: 6 + at * 2, flags: last ? ["wk_ahead"] : [] };
  }
  careerAheadPut(p, k.id, a);
  return made;
}

/** 给客户端的：[赶上几位, 这一位走了几成, 说到哪一步, 后头几个, 还要几级才听说]。名字和话在内容里 */
function careerAheadSee(p: Person, k: CareerDef, lv: number): number[] | null {
  var a = careerAheadOf(p, k.id), at = a[0], done = at >= k.ahead.length;
  if (lv < JOB_AHEAD.lv[0] && !at) return null;
  return [at, Math.max(0, Math.min(100, Math.round((a[1] / (done ? JOB_AHEAD.behind : JOB_AHEAD.need[at])) * 100))), a[2], a[3], done || lv >= JOB_AHEAD.lv[at] ? 0 : JOB_AHEAD.lv[at]];
}

/** 盼头：正赶着的那位（这几年）、五位都赶上、后头跟上来几个（这辈子）。刚赶上的也留着交一份满的 */
function careerAheadAims(p: Person, k: CareerDef, lv: number, put: (id: string, span: AimDef["span"], name: string, have: number, need: number, done: string, unit?: string) => void): void {
  var a = careerAheadOf(p, k.id), at = a[0], all = k.ahead.length;
  if (lv < JOB_AHEAD.lv[0] && !at) return;
  if (at) put("ahead_" + k.id + (at - 1), "years", "赶上" + k.ahead[at - 1][0], 1, 1, k.ahead[at - 1][3]);
  if (at < all && a[2]) put("ahead_" + k.id + at, "years", "赶上" + k.ahead[at][0], Math.min(a[1], JOB_AHEAD.need[at] - 1), JOB_AHEAD.need[at], k.ahead[at][3], "轮");
  put("front_" + k.id, "life", "前头的五位都赶上", at, all, "前头没人了。人家管你叫，" + k.crown + "。", "位");
  if (at >= all) [5, 15, 40].forEach(function (n, i, list) {
    if (!i || a[3] >= list[i - 1]) put("behind_" + k.id + n, "life", "后头跟上来" + ["五", "十五", "四十"][i] + "个人", a[3], n, ["后头有人喊你，你回头，喊的是五个人。", "十五个人，有几位你叫不上名字，都叫得出你的。", "你数到四十，就不数了。"][i], "个");
  });
}

/** 读旧档：没有了的那行摘掉 */
function careerAheadFix(c: Content, p: Person): void {
  if (!p.ahead) return;
  var out: { [career: string]: number[] } = {};
  for (var o in p.ahead) if (careerFind(c, o)) out[o] = p.ahead[o];
  p.ahead = out;
}
