// 画画这条线自己的口子（docs/PURSUITS.md 第 3 节「round 口子」，docs/READ_PAINT.md）。每过一轮先问它，它不管就照 content/pursuits/paint.yaml 的 makes 走。
// 两样事：
//   兜里的本子  升得快的人一开新做法就换，前头的铅笔、水彩、画像一张没画就过去了。做着大的，歇手的工夫也掏本子画两笔：隔一阵画成一张，算画过
//   想起一张    画过的，偶尔提一句是哪一张
// 纯函数：掷骰子用 freeRand(x.s)，自己要记的东西写在 x.own 里。

/** 歇手的时候补哪几类；几轮画成一张（一轮二十秒） */
var PAINT_SIDE = ["crayon", "pencil", "water", "portrait"];
var PAINT_GAP = 9;
var PAINT_BACK = 0.12;
var PAINT_SAYS = {
  mine: ["这一笔，《#》里用过", "比《#》那会儿稳了", "《#》要是现在画", "又想起《#》来了"],
  ta: ["《#》，TA 画的那张", "TA 那张《#》还挂着"],
};

var PURSUIT_PAINT: PursuitHooks = {
  round: function (x) {
    var side = pursuitSide(x, PAINT_SIDE, PAINT_GAP);
    if (side && !side.left) return { made: pursuitSideMade(side.m), say: side.m.tag === "portrait" ? "歇手的工夫，画了个人" : "兜里那本子上画的" };
    if (side && side.left === PAINT_GAP >> 1) return { say: "掏出兜里的本子" };
    return workSay(x, PAINT_BACK, null, function (w) { return w.by !== x.role && !w.with ? PAINT_SAYS.ta : PAINT_SAYS.mine; });
  },
};
