# 城里能做的事

能走的城里，走到哪儿、看见什么就能做什么：推磨盘边的自行车、蹲下看象棋、敲敲搪瓷盆、坐下弹琴、去上班。点一下，人走过去做起来，一直做着，能力值跟着涨。没有问号、箭头和小地图，不按顺序，也没人催。

- 清单：`content/town.yaml`（看得见的东西和每样能做的事）、`content/town.places.json`（城图上的地点，城图那边给，只往上添）。写法在 `town.yaml` 头上。
- 查错：`tools/town-content.mjs`（`npm run content` 时跑），条件用 `tools/cue-check.mjs` 的 `checkNeed`；文字进 `npm run lint:text`。
- 规则：`server/src/town.ts`。条件怎么判见 [CUES.md](CUES.md)。
- 人在城图上的米数：`LifeState.world.actors[谁].c`，见 [WALK.md](WALK.md)。

## 地点

`content.json` 的 `town.places`：`{ id, name, x, y, r, at }`，米；`at` 是 `out`（外头）、`in`（屋里）、`top`（楼顶）。`townAt(c, x, y, 离地)` 认人在哪一处：圈套着圈的认小的，楼顶的要站得够高才算。老地图有的地方沿用老 zone 的名字。

## 一样东西

`town.things` 里一条：在哪（`at`、`h`、坐得下的写 `seat`），老地图上对着哪几个点位（`spots`，头一个当代表），能练哪几样爱好（`does`）、上哪几行的班（`work`）、跟谁打听招人（`hires`）、哪些老行动（`acts`），还有自己的小事（`deeds`）。
