// 学业这条线自己的口子（docs/PURSUITS.md 第 3 节「round 口子」）。每过一轮先问它，它不管（没写、返回 null）就照 content/pursuits/study.yaml 的 makes 走。
// 纯函数：掷骰子用 freeRand(x.s)，自己要记的东西写在 x.own 里。

var PURSUIT_STUDY: PursuitHooks = {};
