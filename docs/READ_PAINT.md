# 读书和画画：两条能走一辈子的路

> 公共规则（点一下就一直做、等级、能力值、作品）在 [`PURSUITS.md`](PURSUITS.md)。这一页只说这两条路自己的内容、画是怎么画出来的、往后几十年怎么找回来。
> 学业（上学、考试、做学问）是另一条线，这里的「读书」只管课外看书、写东西、出书。

| 什么 | 在哪儿 |
| --- | --- |
| 做法和做得出的东西 | [`content/pursuits/read.yaml`](../content/pursuits/read.yaml)、[`paint.yaml`](../content/pursuits/paint.yaml) |
| 往后碰上的事 | [`content/events/read.yaml`](../content/events/read.yaml)（`rb_`）、[`paint.yaml`](../content/events/paint.yaml)（`pb_`），下文在 [`content/after/pursuits.yaml`](../content/after/pursuits.yaml) |
| 走到头 | [`content/endings.yaml`](../content/endings.yaml) 的 `l_rp_*`、`e_two_names_book` |
| 把画画出来 | [`paint_art.gd`](../client/scripts/pursuit/paint_art.gd)、[`paint_card.gd`](../client/scripts/pursuit/paint_card.gd)、`client/shaders/paint_{flow,stroke,finish}.gdshader` |
| 测试 | [`server/test/read_paint.test.mjs`](../server/test/read_paint.test.mjs)、[`client/tests/unit_paint.gd`](../client/tests/unit_paint.gd) |

## 1. 两条路怎么走

各十二种做法，**每升一级都开一样新的**。前半截是学，后半截是拿出去见人。

- **读书**：翻小人书 → 看过日子的书 → 看小说 → 啃大部头 → 抄句子 → 念给 TA 听、你写 TA 画 → 写读后 → 写诗 → 写自己的书（9 级起写《河对岸》《同岁》）→ 给人讲书 → 领着孩子念书。
- **画画**：拿蜡笔涂 → 照着画册描 → 出去写生 → 上颜色 → 给人画像 → 给 TA 配图、画歌的封面 → 支摊给人画 → 画一面墙 → 画一张大的 → 办一回展 → 带徒弟。

书里的内容都是自己写的，不引真书，也不写作者。一本书读完，单子上留一句读的人记住的话，不是内容提要。

## 2. 两个人一起

- **念给 TA 听**：两个人都做它才做得了。
- **你写，TA 画**（`rd_pair` 和 `pt_pair`）：同时做，写的那个得《三楼半的老虎》，画的那个得十二张原画，各记各的一半。两半都在，到老有一个专门的结局。
- **给 TA 的歌画封面**（`pt_cover`）。
- 没有人陪着的时候，这几样都有一个人也做得成的那一份（留白的画册、没有歌的封面），不会卡住。

## 3. 画真的画出来

画不是一张通用图标。画成的那一刻，从真的 3D 舞台上取景：眼前是哪条街、几点、什么季节、谁在边上，画上就是什么。画人的是把那个人请到画像棚里坐着画。

1. 取一张清楚的画面，算出每一处笔该往哪边走（结构张量）。
2. 顺着这个方向抹成一笔一笔（各向异性 Kuwahara）。**手越生，笔越粗、越歪**；到十级细处才出得来。
3. 按画材收尾：蜡笔、铅笔、水彩、油画、插图、墙画，六种各有各的纸和边。

存在本机 `user://paint/`，只留最近六世，不上传。取不到 3D 画面的设备退回章首画。整套只在画成那一下跑，三遍、三帧，平时不占一点。

取景另开一台相机从同一个地方看，只看一帧，**单单不画自己**（自己在画画）；TA 和街上的人都在。出样子图：`tools/shots/paint.gd`（`--only=look,sit` 排一张大图，`--only=live` 开着真舞台现画）。

## 4. 往后找回来

读过、画过的，隔些年自己回来。认的是标记：`pm_read_<书>`、`pm_paint_<画>`（做成过那一件）和 `pu_read_<级>`、`pu_paint_<级>`。没练过的人碰不上，哪儿也不提。

- **用上了**：书里看来的一句，日子里正好用得着。哪一项都不是「标准答案」，不照着做也有下文。
- **找回来**：自己的画挂在别人家墙上；诗底下多了一行 TA 的字；孩子指着页边问这句谁划的。
- 事件里**不写画上是什么颜色、什么天气**：那张画是照当天画的，写死了会对不上。

量过的数（测试里那四十世，一个一直读书、一个一直画画）：一世两个人一共碰上 16～23 件。真人会换着练，比这少。

## 5. 接着加的时候

- 加一件做得出的东西：写进 `paint.yaml` / `read.yaml`；想让它往后回来，就在 `events/` 里认它的 `pm_`。
- 画上是什么由取景说了算，所以画的名字和那句话**别写死画的是哪样东西**（一个杯子、一双手），写怎么画的、画的时候碰上了什么。画人的在 `paint_art.gd` 的 `SITTER` 里写明是谁坐着；`client/tests/unit_paint.gd` 查画材和坐着的人认不认得。
- 只有 `again: true` 的东西（随手画的、又写一本）不打 `pm_`，别拿来当条件。
- 新事件的 id 用 `rb_` / `pb_` 开头，`read_paint.test` 会自动查它排不排得上。`story.test` 不练爱好，读 `pu_` / `pm_` 的它一律放过去。
