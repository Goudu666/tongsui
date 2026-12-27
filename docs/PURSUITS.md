# 爱好：点一下，就一直做下去

> Goudu 12-27 定的：**不做要亲手操作的小游戏**。点一样，角色就走过去一直做，熟练度、等级和自己的能力值跟着涨，直到喊停，或者换一样。
> 学业（上学、考试、做学问）、读书（课外看的）、音乐、画画、体育五条线共用这一层。**怎么走、怎么涨、怎么停**归这一层，**有哪些做法、做出什么**归各条线的内容文件。
> 和「本事」（[`SKILLS.md`](SKILLS.md)，驾照、会计证那种学到手就完了的）是两回事：爱好没有学完的那一天。界面上叫「爱好」，代码里叫 `pursuit`。

规则在 [`pursuit.ts`](../server/src/pursuit.ts)（等级、能力值、作品）和 [`free.ts`](../server/src/free.ts)（停下来过的日子、一轮一轮），收发在 [`room_free.ts`](../server/src/room_free.ts)，
内容在 `content/pursuits/`，界面在 [`free_ui.gd`](../client/scripts/pursuit/free_ui.gd)。

---

## 1. 玩起来是什么样

1. 点「爱好」，挑一样，再挑一种做法。没开的灰着，写着几级开。
2. 人走过去就做上了。**岁数停在这儿**，主线、关口、事件都不来，天照样亮了又黑。
3. 一秒过三分钟，一轮一个钟头，二十秒。每过一轮：熟练度往上走一截，能力值跟着涨，手上那样东西（一本书、一张画、一首歌）往前走一步，头上冒一句。
4. 饿了自己去吃，困了自己睡，第二天接着做。快慢三档（1、3、7，平常是 3），两个人都在就照慢的那个。
5. 喊停、换一样，随时都行。不催、不倒数、不扣东西。
6. 「接着往前过」必须是人自己按的。按了，日子从停下来的那一刻接着走：人回到原来站的地方，饱饿也还是原来的样子。

**两个人**：各做各的，或者做同一样（熟练度多两成半，亲近也长）。TA 是电脑陪着的、照着心思过的，会挑自己喜欢的那样，也一直涨。
一个想往前走、另一个还想待着的：TA 手上没事就直接走；正忙着的，最多再待三天，待着的那个可以再要两回三天。想走的这个等的时候照样能做自己的。

## 2. 数

都在 [`content/pursuits/common.yaml`](../content/pursuits/common.yaml)。

- 一轮熟练度 = 10 × 做法的 `xp` × 状态（心情好的 1.2，饿着困着的 0.6）× 灵感（1.4）× 做同一样（1.25）。一直做一样，平常的快慢七十分钟到 10 级；头一级一分钟，往后一级比一级长。
- **岁数压着**：十二岁以前封在 5 级，十八岁以前 8 级。熟练度照攒，长大那天一下子跳上去。压着的时候屏幕上写明白「长大了才上得去」。
- **能力值**走的是和平常做事一样的成长规则。一个岁数里停下来练，每项最多长 6 分（这样爱好到 3、6、9 级，各再抬 1.5 分），越靠近顶长得越慢，二十来分钟才到。到了就明说「这个岁数长够了，再练是练手艺」。下一岁又能长。这是往前走的由头。
- 停下来练着升的级，每升一级，这样爱好最长的那项能力另加一点，不占那几分。平常日子里顺带升的不加：那几件事本来就长能力值。
- 平常日子里做了 `counts` 里的事，也长熟练度，最多长到 6 级。

## 3. 内容怎么写

一条线一个文件：`study.yaml`、`read.yaml`、`music.yaml`、`paint.yaml`、`sport.yaml`。写完 `npm run content`，写错了会一条一条指出来。

```yaml
- id: guitar                 # 小写字母和数字，全仓库不重，定了别改
  name: 吉他                 # 五个字以内
  ages: [6, 120]
  requires: { flags, notFlags }        # 可选：什么人才有这样爱好
  counts: [huqin]            # 可选：map.yaml 里已有的哪些行动平常做了也算练它（一件只能算给一样）
  ranks: { 1: 按得响了, … 10: 一把琴一辈子 }     # 1 到 10 级都要写，九个字以内
  ways:                      # 几种做法。升级就是开新做法，写 6 到 10 种
    - id: mu_gt_busk         # 五条线放一起也不能重，带自己的前缀（st_ rd_ mu_ pt_ sp_）
      name: 楼下弹给人听     # 按钮上的字，七个以内
      lv: 5                  # 几级做得了，0 到 10。至少有一种是 0
      spots: ["@corner"]     # 去哪儿做：点位 id，或者 "@desk"（各家的书桌）"@corner"（各家放大件的那个角）。挑最近的一个
      anywhere: true         # 可选：那几处都去不了的时候，站在哪儿就在哪儿做
      like: huqin            # 借 map.yaml 里哪件行动的动作和声音
      requires: { minAge, maxAge, flags, notFlags }   # 可选
      lock: 先得有把琴       # 可选：requires 不满足时按钮上写的话，不写就不摆出来
      who: duo               # 可选：solo 只能一个人，duo 得两个人都做它。不写都行
      stats: { charm: 0.3 }  # 做一轮长多少，念一回书是 0.3
      needs: { energy: -5, mood: 4 }     # 一轮耗多少
      money: 0.5             # 可选：一轮挣多少（规则里的块）
      xp: 1.1                # 可选：熟练度乘几，0.5 到 2
      says:                  # 头上冒的话，十四个字以内
        raw: [两句以上]      # 手生的时候（比这种做法开出来的级数高不到两级）
        good: [两句以上]     # 手熟了
        mate: [可选]         # 两个人都在做这样的时候
      makes: …               # 做出来的东西，见下
```

### 做出来的东西 `makes`

手上同一时候只有一样东西在做，屏幕上有它自己的进度条。照写的先后一样一样来，做成的不再出；写了 `again` 的可以一直出，别的都出完了就在它们里头轮。停了、换了，做到哪儿留着，回来接着做。

```yaml
      makes:
        - id: zhantai            # 一样爱好里不重
          title: 站台            # 十二个字以内
          steps: [写了四句，划了三句, 第二段想起那趟绿皮车]   # 可选：一步一句，走到了就给人看，三十字以内
          rounds: 6              # 几轮做得成。不写就是一轮一步
          lv: 8                  # 可选：到几级才出，不写就是做法的级数
          requires: { minAge, maxAge, flags, notFlags }        # 可选
          with: [rd_lyric]       # 可选：TA 这会儿正在做这几种做法（或者这几样爱好）之一才往前走；"same" 是和我一样的。做成了算两个人的
          text: 唱给 TA 听，TA 半天没说话。    # 做成那一刻的一句，四十字以内
          money: 3               # 可选
          feat: true             # 可选：进长卷
          again: true            # 可选
          flags: [mu_zhantai]    # 可选：做成了给这个人打上
          tag: song              # 可选：作品单子上的分类
          keep: false            # 可选：只是一段小事（停电那晚、剪指甲），出一句话，不进作品单子
```

### 写在内容里装不下的：`round` 口子

体育的比赛要照本事当场算。每条线的 `server/src/pursuit_<线>.ts` 里有一个空的对象，填上 `round`，每过一轮就先问它；它不管就照 `makes` 走：

```ts
interface PursuitHooks {
  round?(x: PursuitCtx): { made?: { title: string; text: string; won?: boolean; money?: number; feat?: boolean; xp?: number; tag?: string; flags?: string[] };
                           say?: string; stop?: string } | null;
}
interface PursuitCtx { s: LifeState; c: Content; role: Role; id: string; way: PursuitWay; lv: number; age: number; duo: boolean; nth: number; own: any }
```

- `made` 当成这一轮出的东西；`say` 是这会儿头上冒的话；`stop` 把人停住，这句摆给玩家看（「脚崴了」）。
- `own` 是你自己的一格，直接改，公共层存。一人一样，封顶 48 KB，不发给客户端。
- 要掷骰子用 `freeRand(x.s)`，不许用 `lifeRand`（会把主线后头抽到的事换掉）、`Math.random`、`Date`。

## 4. 标记、作品、事件

- 升一级打 `pu_<id>_<级>`，一直留着。一条线里最高的那样到 2 级（会一点了）、5 级、8 级，打 `pl_<线>_2`、`pl_<线>_5`、`pl_<线>_8`。做成一样东西打 `pm_<爱好>_<东西>`（`again` 的不打）。
- 事件、关口、结局的 `requires.flags` 直接认这些。事件写在各自的 `content/events/<线>.yaml`。
- **叫得出作品的名字**：事件写 `requires.work: { tag: song, old: 5 }`，单子上有对得上的才来；正文、选项、下文、共鸣里的 `{work}` 换成那件的名字，书名号自己写（`《{work}》`）。标题和提示里不能写。
  | 条件 | 意思 |
  | --- | --- |
  | `p` `m` | 哪样爱好、做的是哪一样（`makes` 的 id，要和 `p` 一起写） |
  | `tag` | 哪一类。`p` 和 `tag` 至少写一个 |
  | `by` | `me` 自己做的（不写就是它）、`ta` 对门做的、`any` 都行。两个人的事（mirror）一律按 `any` |
  | `with: true` | 两个人一起做的才算 |
  | `old` | 至少过了几年 |

  最好的四件里头按事件挑，一辈子回来的不总是同一件。规则在 [`pursuit_work.ts`](../server/src/pursuit_work.ts)，换字在 [`work_words.gd`](../client/scripts/ui/work_words.gd)。例子看 `content/events/music.yaml` 的 `mu_y_rope`。
- 作品单子 `LifeState.works`，两个人的都在里头，按先后：
  `{ id, p: "paint", m: "water", by: "mei", with: true, age: 14, turn: 41, title: "一张水彩", q: 72, tag: "watercolor", at: "river|1820|autumn|1010|1" }`
  `at` 是在哪张图、横坐标、季节、几点、两个人在不在一块儿。`again` 的一样只留最好的六件，一世最多 160 件，满了先丢分数最低的。换世的时候挑最好的带进 `legacy.works`，一直留着。

## 5. 消息（OP 51 `PURSUIT`）

| 方向 | 样子 | 什么时候 |
| --- | --- | --- |
| c→s | `{ do: 爱好, way: 做法, duo?: true }` | 开始做、换一样。`duo` 是叫上 TA |
| c→s | `{ stop: true }` | 停手。岁数还停着 |
| c→s | `{ go: true }` / `{ go: false }` | 接着往前过 / 算了 |
| c→s | `{ stay: true }` | TA 想走，我再待三天 |
| c→s | `{ spd: 1 \| 3 \| 7 }` | 快慢。两个人都在就照慢的那个 |
| s→c | `{ ask: "duo", by, id, way }` | TA 叫你一起做 |

别的都在 `WORLD` 里：`free`（停着没有、第几天、几点、谁在做什么、这一轮走到哪儿、刚过的那一轮长了什么）和 `pursuit`（各样几级、离下一级几成）。有 `free` 这一栏的服务器才认 51。
协议和存档版本都不抬：`Person.pursuits`、`LifeState.free`、`LifeState.works` 都是可选字段。
