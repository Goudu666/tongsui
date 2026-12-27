// 一直做得下去的那几样，名字和字当场换（docs/PURSUITS.md 3g，字在 content/pursuits/vary.yaml）。
// 填哪个只看这一世的种子、是谁、做过几回，不另存：做到一半写在顶上的名字，和做成那天的是同一个。

interface PursuitMake { /** 名字里有空要填 */ vary?: boolean }
interface PursuitContent { slots: { [slot: string]: string[] } }

/** 换着名字的那几样，轮到的回数比写死的多几倍 */
var VARY_SHARE = 8;
/** 每回往后跳几格：和哪一栏的长短都不凑整，一栏都轮过了才回头 */
var VARY_STEP = 11;

function varyFill(s: LifeState, c: Content, role: Role, make: PursuitMake, nth: number, text: string): string {
  if (!make.vary) return text;
  return text.replace(/\{(\w+)\}/g, function (all, slot) {
    var list = c.pursuits!.slots[slot];
    return list ? list[(aimHash(s.seed + role + make.id + slot) + nth * VARY_STEP) % list.length] : all;
  }).replace(/的的/g, "的"); // 赊给「卖花的」的一碗
}

/** 话里、小岔子里的空，掷骰子当场填：说过就算，不用记 */
function slotFill(s: LifeState, c: Content, text: string): string {
  return text.replace(/\{(\w+)\}/g, function (all, slot) {
    var list = c.pursuits!.slots[slot];
    return list ? list[Math.floor(freeRand(s) * list.length)] : all;
  }).replace(/的的/g, "的"); // 「修鞋的」的事
}

/** 这一样这回叫什么：做过几回了，就是第几个名字 */
function varyTitle(s: LifeState, c: Content, role: Role, make: PursuitMake, e: PursuitEntry | null): string {
  var nth = (e && e.done && e.done[make.id]) || 0;
  return varyFill(s, c, role, make, nth, (make.titles && make.titles[nth]) || make.title);
}
