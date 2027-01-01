# 城里能做的事

能走的城里，走到哪儿、看见什么就能做什么：推磨盘边的自行车、蹲下看象棋、敲敲搪瓷盆、坐下弹琴、去上班。点一下，人走过去做起来，一直做着，能力值跟着涨。没有问号、箭头和小地图，不按顺序，也没人催。

- 清单：`content/town.yaml`（看得见的东西和每样能做的事）、`content/town.places.json`（城图上的地点，城图那边给，只往上添）。写法在 `town.yaml` 头上。
- 查错：`tools/town-content.mjs`（`npm run content` 时跑），条件用 `tools/cue-check.mjs` 的 `checkNeed`；文字进 `npm run lint:text`。
- 规则：`server/src/town.ts`。条件怎么判见 [CUES.md](CUES.md)。
- 人在城图上的米数：`LifeState.world.actors[谁].c`，见 [WALK.md](WALK.md)。

## 地点

`content.json` 的 `town.places`：`{ id, name, x, y, r, at }`，米；`at` 是 `out`（外头）、`in`（屋里）、`top`（楼顶）。`townAt(c, x, y, 离地)` 认人在哪一处：圈套着圈的认小的，楼顶的要站得够高才算。老地图有的地方沿用老 zone 的名字。`b` 是归哪块场景（城切成一块一块，一次只装一块，走到边上换一块）；`laid` 是街景铺到了、走得到（`town.places.json` 的「铺到」写着哪几块，铺好一块就添上它的 id）；`node tools/town.mjs --laid=xuexiao` 先看看那块的事写够了没有，`--props=xuexiao` 列出那块街上要摆哪些东西、摆在哪儿。走路那边在 `walk` 上写 `block`（块的 id），`deeds.gd` 就只认这一块里的东西和街坊；没写就整城都认。屋里的圈照屋子窄的那边收过，不会漏到街上。

十二块里先做的八块，事都写齐了，街铺到哪块哪块就开。住筒子楼、单位大院的人从自家楼门（`tw_tz_home`、`tw_cp_home`）回家，别的人家从河畔里老楼的楼道（`tw_hall`）进。东西只能挂在外头的地点上；挂号大门跟前那两米认成屋里的 `lobby`，只影响 `townAt`，不影响走近了能不能做。

## 一样东西

`town.things` 里一条：在哪（`at`、`h`、坐得下的写 `seat`），老地图上对着哪几个点位（`spots`，头一个当代表），能练哪几样爱好（`does`）、上哪几行的班（`work`）、跟谁打听招人（`hires`）、哪些老行动（`acts`），还有自己的小事（`deeds`）。

`seat` 是 `[x, y, 坐面离地, 朝哪（朝北 0、朝东 90）]`。写在东西上，在那儿做的事都坐着；哪件事不一样就写在那件小事上：`seat: false` 站着做，`seat: [...]` 只有这件坐下。坐着的街坊占了的凳子坐不下人，客户端会改成站在旁边；写之前看一眼 `town3d/town_folk.gd` 的 `WHO`，别和街坊写到一张凳子上。

街有三套样子：2000 年以前、2000 到 2009、2010 以后（`Map.look_of(年份)`，见 [TOWN3D.md](TOWN3D.md)）。东西大多三套都在，只有换了样的那几件事要分年代：在小事上写 `requires: { eras: [80, 90, 0] }`（从前才有，满楼喊人接电话、翻磁带）或 `{ eras: [10, 20, 30] }`（现在才有，扫开一辆单车、代收快递），到了年头它自己换，不用另写一样东西。写完两套街都要拍一遍：存档里的年份决定街是哪一套。

## 规则（server/src/town.ts）

有人报过城图上的位置，这一世就算在城里过（`townOn`）：不传送、钟一直走、十点不硬睡、回家才睡得着。做完再往下过，钟从街上走到的那一刻接着走，不回头（`TownState.clk`，见 [`WALK.md`](WALK.md)「只有一颗「接着过」」）。能不能做全由服务端判：离得多近、几点、几岁、能力值、手艺、钱、TA 在不在跟前。结果按能力值分档，一件事写几条 `says`，条件高的在前。

消息都走 `OP.PURSUIT`（51），没有新的消息号：

| 客户端发 | 是什么 |
| --- | --- |
| `{part:"town", look:[东西…]}` | 跟前这几样（最多 8）我能做什么。回 `{part:"town", reply:{look:{东西:[…]}}}` |
| `{part:"town", at, k, id}` | 做一件：`k` 是 `deed` 小事、`act` 老行动、`folk` 找街坊说话、`sleep` 睡 |
| `{do, way, at}` | 一直做一样爱好、上班，`way:"mix"` 是让 TA 自己换着做法来 |
| `{part:"work", hire}` / `{stop:true}` | 应下一份工 / 停手 |

一样能做的事：`{k, id, way?, label, lack?, lv?, ta?, fresh?}`。`lack` 是差什么（灰着写出来，一样东西最多两条），`ta` 是 TA 正做着这样。WORLD 里的 `part_town`：`folk` 街坊各在哪样东西跟前、`work` 手上忙什么、`who` 两个人各在做哪件、`last` 上一件做完的话和长了什么（`n` 变了才是新的）、`marks` 留在东西上的字。

## 客户端（client/scripts/walk/deeds/）

`walk.gd` 只在三处叫它：`setup`、`tick`、`tap`。没接规则（`walk.rules` 是 null，只试走）的时候什么都不摆。

- `deeds.gd`：每四分之一秒找一遍跟前 15 米、看得见的东西，四秒问一回能做什么；点了就走过去，站到东西半臂外（或者坐下），照 `world3d/act_loops.gd` 那张表演，爱好手上的活用 `world3d/daily3d.gd`；推一下摇杆就停。回自家屋里做的，门口不留人。电脑陪着的 TA 平常跟在边上，自己找到事就走过去做。
- `deeds_ui.gd`：只画。远处最多三张小纸签，手边一个大按钮，「还有几样」摊开是单子，灰的写着差什么。
- `deeds_folk.gd`：有名有姓的街坊按钟点站在街上，走近了转过脸来，头上有名字。

查和看：

```bash
godot --headless --path client -s res://tests/unit_deeds.gd     # 每样东西站得过去，点、做、停、不认、回家
node tools/town.mjs                                             # 哪个岁数、哪段路没事可做
bash native/build.sh linux && npm run server:build && node web/build.mjs --box
node tools/shots/deeds-save.mjs /tmp/a.json 20                  # 翻到二十岁的存档
xvfb-run -a godot --path client -s ../tools/shots/deeds.gd --resolution 1280x720 -- --save=/tmp/a.json --out=/tmp/shots --plan=/tmp/plan.json
```
