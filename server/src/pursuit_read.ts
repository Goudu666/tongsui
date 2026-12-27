// 读书这条线自己的口子（docs/PURSUITS.md 第 3 节「round 口子」，docs/READ_PAINT.md）。每过一轮先问它，它不管就照 content/pursuits/read.yaml 的 makes 走。
// 两样事：
//   枕边书    升得快的人一开新做法就换，前头那些书一本没翻就过去了。手上写着、讲着的时候，睡前也翻几页：隔一阵看完一本，算看过，往后用得上、找得回来
//   想起一句  读过的、写过的，偶尔提一句是哪一本
// 纯函数：掷骰子用 freeRand(x.s)，自己要记的东西写在 x.own 里。

/** 枕边补哪几类；几轮看完一本（一轮二十秒） */
var READ_SIDE = ["book", "copybook", "essay", "poem"];
var READ_GAP = 8;
/** 几轮里有一轮提起一本 */
var READ_BACK = 0.12;
var READ_SAYS = {
  read: ["《#》里也有这么一句", "又翻出《#》来了", "《#》那一页还折着", "这话《#》里说过"],
  wrote: ["有人问起《#》", "《#》有个字想改", "这句要是搁进《#》", "从前写《#》也这样"],
  ta: ["TA 念了一句《#》", "《#》，TA 写的"],
};

var PURSUIT_READ: PursuitHooks = {
  round: function (x) {
    var side = pursuitSide(x, READ_SIDE, READ_GAP);
    if (x.way.near) return side && !side.left ? { made: pursuitSideMade(side.m) } : null; // 冲着 TA 说话的时候不插嘴
    if (side && !side.left) return { made: pursuitSideMade(side.m), say: side.m.tag === "book" ? "枕边那本，看完了" : side.m.tag === "copybook" ? "睡前抄的，抄满了" : "夜里爬起来写的" };
    if (side && side.m.tag === "book" && side.left === READ_GAP >> 1) return { say: "枕边搁着《" + side.m.title + "》" };
    return workSay(x, READ_BACK, ["book", "poem", "picturebook", "mybook"], function (w) { return w.by !== x.role && !w.with ? READ_SAYS.ta : w.tag === "book" ? READ_SAYS.read : READ_SAYS.wrote; });
  },
};
