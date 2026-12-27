// 体育这条线自己的口子（docs/PURSUITS.md 第 3 节「round 口子」）。每过一轮先问它：比赛、受伤、两个人比一回、破自己的纪录，都在 sport.ts 里当场算；
// 它返回 null 就照 content/pursuits/sport.yaml 的 makes 走。

var PURSUIT_SPORT: PursuitHooks = { round: sportRound };
