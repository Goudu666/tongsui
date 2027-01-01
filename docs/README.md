# 文档索引

《同岁》的文档分四种。先看清自己要找的是哪一种，再点进去。

| 种类 | 回答什么 | 什么时候改 |
| --- | --- | --- |
| **现状** | 现在的代码是怎么搭的、怎么跑、怎么部署 | 改了代码、协议、存档、CI，在同一个 PR 里改 |
| **设计说明** | 这个玩法为什么这么做、数怎么定、哪些路试过不走 | 改了这块规则或数值，在同一个 PR 里改 |
| **手册** | 写内容、画界面、做声音要守哪几条 | 规矩变了才改 |
| **决策记录** | 一个影响全局的技术决定：当时的情况、选了什么、代价是什么 | 只增不改；决定被推翻时新写一条，把旧的标成「已被取代」 |

## 先读这几份

| 文档 | 种类 | 讲什么 |
| --- | --- | --- |
| [../README.md](../README.md) | 现状 | 游戏是什么、仓库结构、怎么跑起来、进度 |
| [GDD.md](GDD.md) | 设计说明 | 总的游戏设计：定位、核心循环、时间、关口和路线 |
| [TECH.md](TECH.md) | 现状 | 技术方案：两端结构、房间协议、版本、存档、重连、内容格式、测试 |
| [DEPLOY.md](DEPLOY.md) | 现状 | 部署到香港或东京、APK 连哪台服务器、正式签名 |
| [../CONTRIBUTING.md](../CONTRIBUTING.md) | 手册 | 怎么提改动：分支、提交、PR、每类改动要动哪几处 |
| [collab/](collab/WORKFLOW.md) | 手册 | 三个 AI（Antigravity、Claude Code、Codex）怎么分工：[工作流](collab/WORKFLOW.md)、[任务板和版本预约](collab/TASK_BOARD.md)、[总路线](collab/MASTER_PLAN.md)。各自的入口是仓库根的 `CLAUDE.md` 和 `AGENTS.md` |
| [adr/](adr/README.md) | 决策记录 | 为什么是服务器权威、为什么是单文件脚本、为什么生成文件进仓库…… |

## 玩法的设计说明

每一份对应服务端的一个或几个规则文件（`server/src/`）和 `content/` 里的一块内容。

| 文档 | 规则代码 | 讲什么 |
| --- | --- | --- |
| [GROWTH.md](GROWTH.md) | `growth.ts` | 数值层：投胎、成长、衰老、检定、寿命、亲近 |
| [MEANS.md](MEANS.md) | `means.ts` | 家境：三档人家是三种难度，带上对门 |
| [HOME.md](HOME.md) | `home.ts` | 家里的东西：同一年，三户人家不在同一个年代 |
| [OUTSIDE.md](OUTSIDE.md) | `outside.ts` | 门外的世界：三档人家见到的三个地方 |
| [CIRCLE.md](CIRCLE.md) | `circle.ts` | 人际圈子：认识谁，决定能求谁 |
| [CAREER.md](CAREER.md) | `sim.ts`（路线和关口）、`shift.ts` | 职业：入了行以后往上走的两级台阶；上班日怎么上（照常、加班、请半天假） |
| [SKILLS.md](SKILLS.md) | `skill.ts` | 本事：成年以后一样一样学到手的东西 |
| [FAMILY.md](FAMILY.md) | `family.ts` | 成家和下一代 |
| [DUET.md](DUET.md) | `duet.ts`、`pull.ts`、`duo.ts`、`aside.ts`、`room_walk.ts` | 两个人之间：接话、回话、关口上拉一把 |
| [KNOCK.md](KNOCK.md) | `knock.ts`、`room_knock.ts` | 敲三下：两个人自己编的一段暗号，从产房敲到最后 |
| [KEEP.md](KEEP.md) | `keep.ts`、`room_keep.ts` | 留一天：一章过完两个人各留一天，只告诉是不是同一天，走到最后翻开对着看 |
| [PURSUITS.md](PURSUITS.md) | `pursuit.ts` `free.ts` | 爱好：点一下就一直做下去，岁数停在这一年 |
| [PAIR.md](PAIR.md) | `part_pair.ts` | 停下来的日子里两个人互相之间的事：合做一件、打赌、搭把手、偷偷做一样 |
| [FOLK.md](FOLK.md) | `folk.ts` `part_folk.ts` | 街坊朋友：九个人各过各的一辈子，记得你做过什么 |
| [MUSIC.md](MUSIC.md) | `pursuit_music.ts` `pursuit_work.ts` | 音乐这条路：四样乐器各十级，写过的歌后来怎么回来，一辈子怎么跟着变 |
| [STUDY.md](STUDY.md) | `pursuit_study.ts` | 好好学习：从红榜念到教授，考试排名次、投稿、考研读博，没赶上的三四十岁再考 |
| [READ_PAINT.md](READ_PAINT.md) | `pursuits/read.yaml` `paint.yaml` `paint_art.gd` | 读书和画画两条路：十级各开什么、画怎么真画出来、往后几十年怎么找回来 |
| [SPORT.md](SPORT.md) | `sport.ts` | 体育：比赛照本事当场算、记得上回的对手、伤和老伤、两个人一辈子的账 |
| [WALK.md](WALK.md) | `client/scripts/walk/` | 能自由走的灰盒子：单独的安装包，方块街、跟随镜头、两台手机直连 |
| [WORK.md](WORK.md) | `career.ts` | 工作：十三行各干十级、同事记得上回的事、考评、换一行、开店、两个人守一间 |
| [LIVE.md](LIVE.md) | `pursuit_live.ts` `pursuits/live.yaml` | 过日子的六样：做饭、养花、下棋、拍照、书法、跳舞；要等几年的花和酒、记一辈子的棋账、真照出来的照片 |
| [SIDE.md](SIDE.md) | `room_side.ts` | 拼一片天（样机，没进主线）：两台手机挨着放，接成一整片夜空 |
| [BIRTH.md](BIRTH.md) | `birth.ts` | 投胎定家境：五等人家各住各的，在公共地方碰面，认识了才上得了门 |
| [MEET.md](MEET.md) | `content/events/{meet,born}.yaml`、`story.yaml` | 不同家境的人生和相遇：不住一处的两个人头一回怎么碰上、往后在哪儿碰上、四种住处各自的事 |
| [CUES.md](CUES.md) | `cue.ts`、`cue_day.ts`、`part_city.ts`、`tools/cue-check.mjs` | 由头：一件事在哪儿、够什么条件才碰得上，怎么落到日子里，怎么写一件、拿掉一件；做过几回、去过几回的账 |
| [TOWN_DEEDS.md](TOWN_DEEDS.md) | `town.ts`、`content/town.yaml`、`client/scripts/walk/deeds/` | 能走的城里走到哪儿能做什么：清单怎么写，规则怎么算 |
| [DRAMA.md](DRAMA.md) | `drama.ts` | 选完以后两块屏幕上各自多出来的两三句：要不要写、怎么写、结尾怎么拐弯、两个人之间欠着的几笔账 |
| [WANTS.md](WANTS.md) | `arc.ts`、`secret.ts` | 一辈子的线和没告诉 TA 的事：跨几十年、隔着两个人的剧情怎么接上，瞒着的事对方看见多少 |
| [HABIT.md](HABIT.md) | `habit.ts` | 习惯：属性过一道坎挑一个，跟一辈子，养得越久越灵 |
| [PRANK.md](PRANK.md) | `back.ts`、`nick.ts`、`room_prank.ts` | 使坏：把画的纸贴在 TA 背上（TA 那边看不见），六岁起互相起外号，叫一辈子 |
| [NATURE.md](NATURE.md) | `nature.ts` | 性子：每回选什么都算数，十岁、二十四岁、五十岁互相说说对方是个什么样的人，翻开跟真选过的比 |
| [TELL.md](TELL.md) | `tell.ts`、`room_tell.ts` | 亲口告诉 TA：放榜那几道关，结果先只有自己看得见，怎么说由自己、怎么接由 TA |
| [FOCUS.md](FOCUS.md) | `focus.ts` | 心思：过一道关定一回这几年图什么，日子照着它自己过，碰上事才停 |
| [PACE.md](PACE.md) | `breath.ts` | 节奏：两张牌之间歇口气，满的日子少塞小事，一世多长、怎么量 |
| [PROMISE.md](PROMISE.md) | `promise.ts` | 拉钩：每个阶段和对门拉一回钩，到了岁数兑不兑得上都记进长卷 |
| [SEALED.md](SEALED.md) | `sealed.ts` | 封着的一行字：小时候两个人真写的，老了才拆 |
| [ERAS.md](ERAS.md) | `era.ts` | 年代大事：出生年代怎么挪关口线和工钱（也是改 `eras.yaml` 的手册） |
| [LEGACY.md](LEGACY.md) | `legacy.ts`、`atlas.ts` | 传承：老物件、再来一世、住户本、结局图鉴 |
| [EVENTS.md](EVENTS.md) | `sim.ts`（抽事件） | 随机事件：池子怎么分、怎么量「每一世不一样」 |
| [DEVELOP.md](DEVELOP.md) | 客户端 `ui/develop.gd` | 显影：照片印成青梅双色线稿卡片。已经接入游戏内街景留影，手机相册导入待做 |
| [collab/GAMEPLAY_UPGRADE.md](collab/GAMEPLAY_UPGRADE.md) | 还没写 | 下一波玩法的五份规格：挥手呼唤、拉钩约定、家里陈列、四季街景、几处小修 |

## 手册

| 文档 | 给谁看 | 讲什么 |
| --- | --- | --- |
| [tianjin_style.md](tianjin_style.md) | 写剧情的人 | 文风：天津做底色不做噱头，字数上限，方言预算 |
| [UI.md](UI.md) | 画界面的人 | 界面规范：纸、墨、青、梅四色和一种框怎么用 |
| [MENU.md](MENU.md) | 画界面的人 | 系统菜单 |
| [JUICE.md](JUICE.md) | 画界面的人 | 爽感层：分数挪动和揭晓的手感 |
| [AUDIO.md](AUDIO.md) | 做声音的人 | 声音设计、每个声音什么时候响、怎么加新声音 |
| [collab/ART_BIBLE_ANIME.md](collab/ART_BIBLE_ANIME.md) | 做美术的人 | 日漫 3D 舞台和青梅孔版界面怎么放在一起不打架 |
| [ART_DIRECTION.md](ART_DIRECTION.md) | 所有动画面的人 | 画风总纲：墨、纸、青梅两枚专色；影子、线、人、光、界面各怎么画 |
| [CHARACTERS.md](CHARACTERS.md) | 动人物的人 | 人物怎么捏：用上的专业做法、数据约定、一条命令重捏、踩过的坑 |
| [CHARACTERS_ANIME.md](CHARACTERS_ANIME.md) | 动人物的人 | 日漫脸的人怎么捏：脸、眼睛、明暗图、岁数怎么改、坑 |
| [HUMANS.md](HUMANS.md) | 动人物的人 | 半写实的人怎么捏：底模和许可、量脸的标准、皮肤和眼睛的做法 |
| [MOTION.md](MOTION.md) | 动人物动作、表情的人 | 毛病、专业叫法、怎么改；站姿、手、走路、接触点、面部肌肉；怎么拍、怎么量 |
| [STAGE3D.md](STAGE3D.md) | 动 3D 场景的人 | 光和料的约定、Blender 道具怎么做怎么摆、新开一张图要改哪几处 |
| [TOWN3D.md](TOWN3D.md) | 动那片能四面走的街的人 | 怎么接、怎么搭、远近怎么算、给手机省面数、怎么拍怎么量 |
| [METRO3D.md](METRO3D.md) | 动地铁站、要把它接进走路的人 | 怎么接、尺寸、站名出口在哪改、几样做法、手机上多少面 |
| [SCENE_CRAFT.md](SCENE_CRAFT.md) | 改场景画面的人 | 从构图、光影的书里拿来的几条，截图打分的七个数各是什么、多少算好 |
| [ASSETS.md](ASSETS.md) | 要加外来素材的人 | 用了哪些外来的材质和模型，从哪来、什么许可 |
| [CINEMA.md](CINEMA.md) | 动剧情镜头的人 | 什么时候切镜头、镜头表、怎么切在拍子上、加一个时刻要写哪几行 |
| [../tools/art/README.md](../tools/art/README.md) | 做美术的人 | 美术生成器：孔版套色怎么「印」出来 |
| [../tools/audio/README.md](../tools/audio/README.md) | 做声音的人 | 声音怎么合成 |

## 写文档的规矩

- 第一句话说结论。给改代码的人看的，写清文件名和函数名；给写内容的人看的，写清字段名和例子。
- 数要有出处：写明是哪个常量、哪个测试的输出，或者哪天从 `content.json` 里数的。出处变了，数跟着改。
- 文档和代码对不上，以代码为准，然后改文档。看到了就顺手改，不用另开任务。
- 「还没做」的东西单独放一节（README 的「进度」、TECH.md 的「已知待办」），别和「已经是这样」的混着写。
