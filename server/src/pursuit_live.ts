// 过日子这条线的口子（docs/PURSUITS.md「写在内容里装不下的」）：做饭、养花、拍照照 makes 走，下棋的输赢借体育那一套（sport.ts）。

var PURSUIT_LIVE: PursuitHooks = {
  round: function (x) { return x.id === "chess" ? sportRound(x) : null; },
};
