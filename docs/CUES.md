# 由头：一件事什么时候能碰上

2027-01-01 起。Goudu 的原话：「不要限制那么死」「那种固定剧情都可以砍掉，比如说你留一个什么能力值才能触发什么的这种东西还 ok」。

从这一版起没有「到了第几天必演」的戏。每件事是一条由头：在哪儿、什么条件下碰得上、碰上了能干什么。条件对上就在那儿等着，不去也没人催，什么都不扣。

判条件的函数只有一份，在 `server/src/cue.ts`；做过几回、去过几回、口袋里有什么的账在 `server/src/part_city.ts`（`LifeState.city`，全是可选字段，不抬存档版本）；写没写错由 `tools/cue-check.mjs` 在构建的时候查。横版、走路版、街上一直能做的事都用这三份，不另写。

## 一、规矩

1. 不进屏幕中间。没走到跟前，不弹东西。
2. 不挡路，不夺镜头。走开就算不做了，没有惩罚。
3. 不替玩家难过。字里不写「眼眶一热」，只写发生了什么。
4. 锁要看得见。差能力值、差等级、差钱的，东西照样在那儿，写「吉他 3 级」，头一回还有人搭一句话。
5. 一样东西至少两条路。靠能力值进得去的，另有一条靠钱、靠人、靠等天黑、靠 TA 帮忙。
6. 没做成也有事。检定没过，出的是另一件小事。

## 二、条件

`requires` 是藏着的条件，对不上就根本没有这件事；`need` 是亮着的锁，对不上时看得见、按不了。两块写法一样，一块里写几样就得样样都对。

| 写法 | 意思 |
| --- | --- |
| `minAge` `maxAge` `minClose` `maxClose` `flags` `notFlags` `tier` `gap` `alone` `kidAge` `who` `work` `local` `near` | 照旧（[EVENTS.md](EVENTS.md)）。`near` 是「两个人都住在河畔里」，在不在跟前写 `with` |
| `stats: { body: 4.5 }` | 能力值到了就行，0 到 10，屏幕上乘十 |
| `skill: { guitar: 3, chef: 5 }` | 哪样爱好或哪一行几级，id 用 `content/pursuits` 的 |
| `money: 20` | 身上有这么多。真花掉写选项的 `cost` |
| `talent: [koi]` `has: [h_key]` | 有其中一个天赋；口袋里有这样东西 |
| `did: { cu_x: 1, "cu_y.play": 3 }` | 两个人合起来做过几回，点后头写选项。长卷里的旧事件、一起做的行动（`traces`）也认 |
| `didSelf: { cu_x: 1 }` | 只数自己的 |
| `since: { cu_x: 20 }` | 上回做它是二十年以前。没做过不算 |
| `been: { bridge: 6 }` | 两个人合起来去过这地方几回 |
| `with: near` | `near` 在跟前，`hand` 牵着手，`apart` TA 在别处，`alone` 跟前没有 TA |
| `folk: { tian: 3 }` | 和哪位街坊处到第几层 |
| `sky: [rain]` `eras: [80, 90]` | `clear` `rain` `snow`；`80` `90` `0` `10` `20` `30` |
| `ta: {…}` `either: {…}` `both: {…}` | 看 TA、有一个人对得上、两个人都得对得上。里头认 `stats` `skill` `money` `tier` `talent` `flags` `notFlags` `has` |
| `any: [ {…}, {…} ]` `not: {…}` | 有一块对上就行；对上了就不行 |

两个人一起碰上的事（`mirror`）问的是两个人：能力、本事、钱、东西有一个人够就行，标记看两个人合起来的。

## 三、函数

- `cueFits(s, c, role, q)` 对不对得上。两个人一起碰上的，`role` 传 `null`。
- `cueLack(s, c, role, q)` 差哪一样的短字：「吉他 3 级」「体魄 45」「要两个人」「要 20 块」，没差返回空字。`any` 说离得最近的那条路。
- `cueFine(q)` 写得多细，一样一分。同一个地方几件都对得上，细的先出。
- `cityDid(s, role, id, pick)` 记一回，`cityCount(s, id, role)` 数几回，不写 `role` 就数两个人合起来的。`cityVisit` `cityBeen` 去过几回，`cityTake` `cityLose` `cityHas` 口袋，`cityOpen` `cityIsOpen` 门，`cityMark` 留在地方上的东西，`cityTellOnce` 一辈子只说一回的那句。
- `checkNeed(在哪儿, 条件, {…})`（`tools/cue-check.mjs`）查写错。

人在哪个地点由 `cuePlace` 说了算，现在是旧图上的 zone。走路版报上来的米数写在 `actors[谁].c = [x, y]`，有它的时候「在跟前」按十二米算。
