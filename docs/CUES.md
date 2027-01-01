# 由头：一件事什么时候能碰上

2027-01-01 起。Goudu 的原话：「不要限制那么死」「那种固定剧情都可以砍掉，比如说你留一个什么能力值才能触发什么的这种东西还 ok」。

从这一版起没有「到了第几天必演」的戏。每件事是一条由头：在哪儿、什么条件下碰得上、碰上了能干什么。条件对上就在那儿等着，不去也没人催，什么都不扣。

判条件的函数只有一份，在 `server/src/cue.ts`；做过几回、去过几回、口袋里有什么的账在 `server/src/part_city.ts`（`LifeState.city`，全是可选字段，不抬存档版本）；写没写错由 `tools/cue-check.mjs` 在构建的时候查。横版怎么把它落到日子里，在 `server/src/cue_day.ts`（第四节）。横版、走路版、街上一直能做的事都用这一套，不另写。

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

## 四、怎么落到日子里（`server/src/cue_day.ts`）

- **不排日子，不掷骰子。** 人走到那个地点、钟点对、手上空着、条件够，就碰上。条件一直对着就一直在那儿，一辈子没走过去也就没碰上。
- **一世只有头一天那一件是定好的**：两个三岁的孩子头一回碰上（`first: true`，按住得近不近挑一种写法）。
- **一天的份量**：两个人一起的一天一件（中年、老年一个日子是三五年，两件），各自的一天一件。别的明天还在。一个人一天连别的事一共最多四件（[PACE.md](PACE.md) 第 2 节），由头让着当天排好的，满了就明天再来。
- **有下文的先出，再是细的**：同一个地方几件都对得上，选了会留下标记的先来（埋盒子、起外号，往后几十年认它），再是条件写得细的；一样细的照文件里的先后。两个人的先看，各自的后看。
- **一辈子一回**，要再来写 `again`：`{rest: 3}` 歇三天，`{age: true}` 一个岁数一回，`{always: true}` 随时。`group` 一样的是同一件事的几种写法，碰上过一种，别的就不来了。
- **今天地图上露几件**（`cueHints`）：够条件的最多三件，差一点的最多一件。有下文的在前，别的天天换着露，不然排在后头的一辈子不露面。差的那件钉子是灰的，写着差什么（「体魄 45」「要两个人」），走到跟前说一句 `lack`。出口的门牌底下照旧挂着「哪儿有动静」。
- **选项也能上锁**：选项上写 `need`（写法同上）或 `cost`，差了灰着写明差什么。一件至少一项谁都选得了。
- 电脑扮的那一位没人约、手上没事的时候，会自己往有由头的地方走。日子自己过着的人（照着心思过），今天清闲也会先去看看：小时候一天不到两件就去，长大以后一件都没有才去。
- 当天还有别的：关口、心愿、双人戏、串供、随机池里抽到的那件，都照旧，由头不和它们抢那一格。

## 五、写一件

放在 `content/events/` 随便哪个文件里，带着 `act` 的就是由头。早年留下来的四十九件在 `deeds.yaml`，要点本事才碰得上的在 `cues.yaml`（`cu_` 开头，七到十岁那几年的最多：三个月一个日子，日子多，随机的事少）。

```yaml
- id: cu_veg_haggle
  kind: solo                 # solo 各自的，mirror 两个人一起的
  where: veg_row             # 一处或几处 [a, b]，哪处碰上都算
  when: [390, 720]
  requires: { minAge: 30 }   # 藏着的：对不上就根本没有这件事
  # 亮着的锁，至少两条路
  need: { any: [ { skill: { cook: 3 } }, { stats: { charm: 5.5 } }, { skill: { visit: 2 } } ] }
  lack: 卖菜的看出来了，你不常买菜。   # 30 字以内
  act: 讲讲价               # 按钮，8 字以内
  look: { hear: 有人在为两毛钱吵 }   # 没走到跟前露的马脚，18 字以内；看见的写 see
  title: 搭两根葱           # 7 字以内
  text: 黄瓜三块，你说两块五，他说三块搭葱。你说葱要两根，他说那你给三块二。
  again: { rest: 10 }
  options:
    - { id: walk, text: 扭头就走, tags: [competitive], after: 走出去五步，他喊：「两块五！葱你也拿走！」, effects: { self: { mood: 6, charm: 0.2 } } }
    - { id: pay, text: 给三块二, tags: [gentle], after: 他愣了一下，给你装了一把葱。, effects: { self: { mood: 5 }, xp: { visit: 8 } } }
```

各自的事，选完那句直接写在选项的 `after`（30 字以内）；两个人的写 `resonance` 和 `dissonance`。

写之前问一句：**不看它，会不会少一样能玩的东西？** 不会就不写。`need` 里至少有一条路靠能力值、钱、家境或者 TA：光认手艺的，不练那一样的人一辈子碰不上，`story.test` 也会红。往轻里写、往好笑里写，两个人互相使坏很欢迎。

## 六、拿掉一件

从 `content/events` 里删掉，把 id 和名字添进 `content/retired.yaml`。老存档的长卷、回忆、铁皮盒子还叫得出它的名字；正开着它的老存档进来会自己收掉，不扣什么。构建时查：拿掉的 id 不能再被别处当成还在的事来引用。

## 七、怎么验

```bash
npm run content && npm run server:build
node tools/check-events.mjs content/events/cues.yaml   # 字数、有没有得选
npm run lint:text
node server/test/run.mjs cue cue_day story             # 判条件；落到日子里；一千五百世里每件都有人碰得上
node tools/playthrough.mjs 1                           # 机器人过一世，报告里有碰上了哪些由头
```
