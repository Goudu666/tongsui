// 钱怎么写给人看（docs/MONEY.md）。
//
// 规则里的钱只有一个刻度：一顿早点 1、坐办公室一天 24、三十岁安家要攒 200 上下。小时候这是零花钱，论块，像钱；
// 成年以后一个日子顶一年（lifeTimeAt），可折子上还是一天一天的数，于是「首付 200 块」。
// 这里不动规则，只改写法：成年以后（MONEY_ADULT_AGE 起）给人看的钱一律乘 MONEY_YEAR，当成这一年的数。
// 一天富余一块，折子上一年多三百；首付 200 就是 6 万，坐办公室一年攒下 7200。
//
// 客户端 client/scripts/ui/money.gd 是同一套（两个常数和写法 money.test.mjs 钉着）。
// 服务器只有几句带数的话走这里：关口和选项为什么走不了、学费不够、关口上对门垫了多少。别的数都是原样发，客户端自己写。

var MONEY_YEAR = 300;
var MONEY_ADULT_AGE = 18;

/** 这一局现在是不是按年算钱（两个人同岁，一局一个答案） */
function moneyGrown(s: LifeState): boolean {
  return lifeTimeAt(s.turn).age >= MONEY_ADULT_AGE;
}

/**
 * 「3 块」「9600 块」「6.4 万」「5.97 万」。u 是规则里的数，grown 是不是按年算。
 * 上万写「万」，留两位小数、往下截不进位：规则里的整数乘 300 都是整百，两位小数正好写得尽，
 * 「积蓄 5.97 万，要 6 万」不会被四舍五入成「6 万，要 6 万」。
 */
function moneyText(u: number, grown: boolean): string {
  var y = Math.abs(grown ? u * MONEY_YEAR : u);
  if (y >= 9999.5) {
    var t = (Math.floor(y / 100 + 1e-6) / 100).toFixed(2).replace(/\.?0+$/, "");
    return t + " 万";
  }
  return Math.round(y) + " 块";
}
