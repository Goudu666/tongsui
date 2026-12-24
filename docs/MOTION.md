# 动作、手和表情

人物怎么站、怎么走、手放哪、脸怎么动。捏模型、材质在 [CHARACTERS.md](CHARACTERS.md)，这里只管「动」。

代码：

| 文件 | 管什么 |
| --- | --- |
| `client/scripts/world3d/motion3d.gd` | 所有姿势和动作：每帧先摆出想要的姿势，再用弹簧追过去 |
| `client/scripts/world3d/muscles3d.gd` | 脸：把「笑几分、皱几分」翻成一块块肌肉的劲，写到形态键上 |
| `client/scripts/world3d/acting3d.gd` | 表演：两位主角青年时的招牌站姿、待机、打招呼、高兴、笑、赌气、难过、害羞、聊天，一张张关键姿势和它们的时间表 |
| `client/scripts/world3d/acting_child3d.gd` | 童年的表演，从少年的改：小满拽着书包带、拿袖子抹鼻子、指天上的东西、两只胳膊一起摇、连蹦两下；阿蘅背着手晃、摸摸两边的小辫子；难过了都是揉着眼睛哭。时间表快一成（`pace`） |
| `client/scripts/world3d/acting_teen3d.gd` | 少年的表演：时间表还用上面那张，关键姿势换成十五六岁的。小满两手插校服兜、挺着肚子站，招手抡圆了胳膊，得意了攥拳头，赌气抱着胳膊；阿蘅两手背在身后、脚尖点地，招手两只手举在脸边，赌气攥着拳头鼓着腮帮子。没换的那几张从青年的姿势上长出来 |
| `client/scripts/world3d/acting_middle3d.gd`、`acting_old3d.gd` | 中年、老年的表演，一层接一层长出来（老年的从中年的改）。时间表走得慢（`pace`，中年 0.86，老年 0.70），高兴了不蹦（`MINE`）。中年小满插兜站着、撑着后腰往后仰、手搭凉棚、拍手，阿蘅搭着胳膊肘、捶腰、叉腰；老年小满背着手、摸下巴、伸指头点着人，阿蘅两手叠在肚子上、抹眼角。手上有活时叫人看见了，中年人躲一半，老两口不躲，都笑 |
| `client/scripts/world3d/fidgets3d.gd` | 站着没事时的小动作，二十六出：伸懒腰、看表、踢石子、看蚂蚁、转圈、捶腰……按岁数、天气、累不累发牌 |
| `client/scripts/world3d/duo3d.gd` | 对手戏，八出：拍手歌、石头剪刀布、咬耳朵、撞肩、理领子、牵手、挽胳膊、拉钩。两个人闲着站在一块儿就演；拉钩只在真拉上钩时演 |
| `client/scripts/world3d/daily3d.gd` | 各处的日常，十二出：晨跑、太极、广场舞、滑冰、挖沙、套圈、喂鸡、喝豆浆、棉花糖、照相、看戏、二胡。`LIVE` 表写着哪个行动 id 演哪一出 |
| `client/scripts/world3d/contacts3d.gd` | 接触点：哪张图的哪张凳子多高、桌面多高、棋盘在哪，人该坐到哪去 |
| `client/scripts/world3d/figure3d.gd` | 手里的东西（碗、鱼竿、扫帚、相机……）长什么样 |
| `tools/art/figures/body.py` | 骨架和权重（旧模型） |

## 毛病、专业叫法、怎么改

看画面时先找毛病，再用专业的词把它说准，最后落到一个能量的数上。

### 身子

| 看着哪儿不对 | 专业叫法 | 怎么改 |
| --- | --- | --- |
| 站得像立正的木桩 | 对立平衡（contrapposto） | `_stand`：重心压一条腿，那边胯高，肩反着斜，头再正回来。松的腿往前外搁、膝盖弯 |
| 看着往后倒、站不住 | 重心线（line of gravity）、支撑面 | 按真人各节的重量算全身重心（`unit_balance.gd`）。原来压在脚踝后头两三厘米，现在在前头两到六厘米 |
| 一身姿势看不出在使劲 | 动态线（line of action） | `_bend`：腰、胸、脖子一起弯成弧，不是在腰上折一下 |
| 涂黑了认不出在做什么 | 剪影可读性（silhouette） | 手和东西摆到身子外头；叉腰留出三角空；吃饭时肘贴肋骨，手停在下巴底下，脸露出来 |
| 五个岁数一个站法 | 体态（carriage） | `_carriage`：小孩挺肚子，少年含胸，青年直，中年往后坐，老人背弯、下巴往前送 |
| 站着不动像照片 | 待机呼吸、换重心 | 胸口和锁骨跟着气起来，肩慢半拍；站久了松一下再压回去 |

### 手

| 看着哪儿不对 | 专业叫法 | 怎么改 |
| --- | --- | --- |
| 手离棋盘、桌面差一截 | 接触点、反向动力学（IK） | 先定东西在哪，手再去够。`--reach` 量手离该落的地方差多少毫米 |
| 换了个肩窄的身子，手又够不着了 | 躯干补偿（trunk compensation） | `_lean_in`：胳膊伸直还差一点，就从腰上往那边探一探。阿蘅洗东西从差 33 毫米到 0 |
| 手腕折成直角 | 关节活动范围 | `WRIST` 限住手腕；手改了朝向，位置重算三遍，先保证碰得到 |
| 一块板子似的手 | 手指分组 | 食指单独，中指、无名指、小指一组；拇指另走 |
| 松着的手几根手指一个弯度 | 手指瀑布（finger cascade） | `CASCADE`：食指到小指一根比一根弯；末节跟着中节弯三分之二 |
| 垂着的手像耙子，小指往外撇 | 手指内收（adduction）、屈曲轴 | 底模是张着手绑的，`CLOSE` 先把手指并拢，再绕并拢以后的轴弯；次序反了越弯越撇。招手、摊开手不并 |
| 捏筷子时拇指和食指够不着 | 对掌、指腹捏（pulp pinch） | 在新手的网格上解出五个角度，拇指肚和食指肚隔 8 到 10 毫米，正好夹一根筷子；捏点跟着改到真碰上的地方 |
| 前臂一拧像糖纸 | 糖纸效应、扭转骨 | 手腕的拧分一半给前臂那根骨头 |
| 胳膊一抬肩膀塌了 | 关节体积损失、修正形态 | 膝、肘、肩各有一根跟着转一半的骨头，往外顶一点 |
| 举手时肩膀钉死 | 肩肱节律 | 胳膊抬三份，锁骨出一份 |

### 走和做事

| 看着哪儿不对 | 专业叫法 | 怎么改 |
| --- | --- | --- |
| 脚在地上滑 | 滑步（foot sliding） | 步长乘相位等于走过的路 |
| 走路像飘 | contact / down / passing / up | 四个关键姿势：脚跟着地、身子最低、腿交错、身子最高 |
| 像坐着走、上身往后仰 | 髋后伸（terminal stance）、蹬离（push-off） | `ahead`：身子走在脚前头，后腿才往后伸得开；脚跟翻得高一点。`unit_gait.gd` 量大腿、膝盖、上下颠 |
| 五个岁数一个走法 | 步态 | 老人步子短、脚跟离地少；小孩胳膊甩得开 |
| 停下来全身一起停 | 重叠动作、跟随 | 每个关节一根弹簧，硬度不同：头、手、辫子比身子晚停 |
| 动作一开始就到位 | 预备动作 | 跳之前先蹲，吆喝之前先吸气往后仰 |
| 街坊两只手在空气里比划 | 没有对象的动作 | 每位街坊一样营生（`stage3d.gd` 的 `FOLK_WORK`），手里有东西 |

### 跑、起步、停步

| 看着哪儿不对 | 专业叫法 | 怎么改 |
| --- | --- | --- |
| 走着走着两条腿倒腾成了轮子 | 步频（cadence）、步长（stride length） | 快跑是 330 像素一秒，合 2.54 米（分三挡见「走法」）。原来步长写死，青年一秒倒腾 2.75 个来回，老人 4.2 个。`_natural_stride` 改成按速度算步长 |
| 该跑的速度还在走 | 弗劳德数（Froude number，v²/gL） | `_gear`：过 0.47 换成跑，低于 0.34 换回走，中间留一段免得来回跳 |
| 跑起来像快走 | 腾空期（flight phase）、触地占比（duty factor） | `RUN`：每个岁数两只脚都离地的时间不一样，少年最长，中年最短；老人不跑，只是走快些 |
| 一按就到全速，一松就钉住 | 起步（gait initiation）、停步、惯性 | `follow`：人追着目标点走，临界阻尼，不过冲。`_momentum` 按加速度让身子前倾、后仰，停稳后再补一小步 |
| 往回转时闪过一张站着的姿势 | 过渡（transition） | 掉头那一下还算在走，不回待机 |
| 穿裙子跑膝盖戳出来 | 穿模、步态限制 | 有裙子时膝盖不往上提，步子贴着地送出去；脚离地最少留腿长的百分之八，不蹭地 |

### 闲着的时候、两个人的时候

| 看着哪儿不对 | 专业叫法 | 怎么改 |
| --- | --- | --- |
| 站久了就那两招来回演 | 待机打断（idle break、fidget） | `fidgets3d.gd`：洗牌再发，最近四出不重样；中间有时只换一次重心 |
| 大冬天和三伏天站得一样 | 情境待机（contextual idle） | `when`：冷了哈气搓手，热了拿手扇，下雨下雪伸手接，累了打哈欠，饿了捂肚子。对得上时候的那几出权重是平常的三四倍 |
| 两个人挨着站，像两张贴纸 | 对手戏（acting and reacting）、接触 | `duo3d.gd`：两个人照同一个钟，先动的先起，另一个慢半拍。手碰手的地方按对方身上那一点现算（`_on_mate`），个子不一样也碰得上 |
| 两个人离得太远，够不着 | 站位（staging、blocking） | `stage3d.gd` 的 `_duet`：先各让一半，走到 `gap` 写的远近再开演 |
| 姿势摆好以后再往下沉，脚就陷进地里 | 逆解（IK）、骨盆高度 | 起伏走 `_dip`：胯低多少，两条腿跟着弯多少。别直接减 `p.y` |
| 一只脚抬着，踩着的那只也跟着飘 | 支撑脚（stance foot） | `_feet`：另一只落稳了，踩着的这只才许挪 |
| 坐着脚悬在地上头六厘米 | 接触 | `_pose_sit`：大腿许往下斜一点，脚踩得着就踩着；高出太多才悬着晃 |
| 朝右写黑板，胳膊把脸挡了 | 剪影、朝镜头让 | 朝右时身子多转一点、手往外够；小孩的手放低 |

### 表演（主角青年）

Goudu 12-22 看了半写实那版：「你得把 p5 那种美少男美少女的风格然后搓很多细节然后融进这种我们做的现实风里」。动作的分法：**姿势和节奏学日本动画，做的事还是过日子的事**。没有亮相、没有耍帅的武打架势，只有插兜、捻头发、别头发、叉腰、挥手。

| 看着哪儿不对 | 专业叫法 | 怎么改 |
| --- | --- | --- |
| 每个动作都是从站姿上长出来的一只手，身子没参加 | 关键姿势、姿势到姿势（key pose、pose to pose） | `acting3d.gd` 先一张张摆好，每张都管到全身：胯、胸、头、两只脚、两条胳膊、脸、眼神。`PLAYS` 只写第几秒到哪一张 |
| 动作平、像在水里 | 间距（spacing）、缓动 | `snap` 一下就到再慢慢停，`back` 冲过头再回来，`in` 越来越快（往下蓄劲）。到一个大姿势只花 0.13 到 0.3 秒，停住的时间比走的时间长 |
| 手一抬就到，没分量 | 预备（anticipation） | 每一出的头一张是反方向的：招手前先缩，蹦之前先蹲，笑之前先往后吸气，0.12 到 0.2 秒 |
| 全身一起到位，像机器人 | 重叠、逐节断开（overlapping action、successive breaking of joints） | `LAG`：眼神早 0.09 秒，头晚 0.03，胸 0.06，肩 0.08，肘 0.11，手腕 0.15 |
| 停住就成了照片 | 停顿里的微动（moving hold） | `CREEP`：到位时只走完九成三，剩下的用一秒多慢慢送完；上头再叠喘气和重心的小晃 |
| 两边一模一样 | 双胞胎姿势（twinning） | 两只手、两只脚从来不摆成一样；胯和肩反着斜，头再斜一道 |
| 没有一条线看得出劲往哪走 | 动态线、反转（line of action、reversal） | 小满站着是反 C：胯往前送，背松着弯；阿蘅是 S：胯顶到一边，头往另一边歪。招手、高兴时整条线反过来 |
| 眼睛老往旁边飘 | 视线有目的（eye direction） | 每张姿势写明看哪：看人、看自己的头发、望街那头、看地上。随机乱瞟只留一成 |
| 原地转身像转盘 | 重心、踏步 | `_turn`：身子先沉，两只脚一前一后倒过去，0.42 秒；挪脚时没压重量的那只先走，踩实了另一只才提 |
| 两个人走路一个样 | 性格步态（personality walk） | `_walk_style`：阿蘅抬下巴、胯摆得开、手腕拖在胳膊后头；小满插兜含胸，肩膀随步子左右晃。另外三个岁数在 `_walk_age`：童年阿蘅翘着两只手、小满揪书包带，中年揣兜，老年收着胳膊慢慢看景 |

要不要整个身子也一拍二（每个姿势停两格，不补中间）：《罪恶装备 Xrd》这么做，动作像一张张画出来的。我们没有照搬：镜头一直在跟着人平移，身子一格一格跳，脚就会在地上抖。只有嘴形用了一拍二。

演出的两条规矩：

- 姿势全按「脸朝右」写，朝左整个镜像。`x` 正数永远是往外。
- 一出戏一秒半上下就要演到位，联机表情只播 1.1 到 1.8 秒。

### 手上有活的时候（主角青年）

`acting3d.gd` 的 `manner`：吃饭、写字、炒菜这些活照旧由 `_pose_loop` 摆手，性格叠在活上。能叠的列在 `MANNERED`。

| 看着哪儿不对 | 专业叫法 | 怎么改 |
| --- | --- | --- |
| 两个人干同一件活一个样 | 性格动作（personality animation）、次要动作（secondary action） | 小满跟着耳机里的拍子点头，肩膀松着；阿蘅哼歌，头和腰轻轻晃，吃到好吃的眯眼。一阵一阵的，七秒有、四秒半歇 |
| 两个人一个节拍抬筷子 | 双胞胎（twinning） | `_beat_t`：各有各的快慢和起头 |
| 低头干活只剩一个头顶 | 朝镜头让（cheating to camera） | `_chin`：从胯到头加起来最多低 0.20 弧度，再低的只留一成半；够不着的交给眼珠和眼皮。抬头也有上限，不露下巴底 |
| 面对面坐着，脸被鬓发挡没了 | 四分之三侧面（three-quarter view） | 身子侧着时头颈往镜头转 0.74 弧度，眼睛还看着对方 |
| 各干各的，像两个不认识的人 | 对手戏、反应（acting and reacting） | `_glance`：十三秒一轮，两边照同一个钟（`duo_t`，由 `stage3d.gd` 喂）。他偷看，她察觉，他别开脸、脸红，她笑；下半轮换她看他。眼睛永远比头早一点 |
| 挤一张桌子胳膊肘捅进对方 | 轮廓（silhouette） | `_tuck_elbows`：挨着人的那边肘往下收；锅、碗往自己这边让 |

### 日漫脸

`meta` 里 `anime` 为真时走 `muscles3d.gd` 的 `_write_flat`，和写实那套分开：真人的脸样样只动一点，这种脸靠几个符号说话，要推到头。

| 看着哪儿不对 | 专业叫法 | 怎么改 |
| --- | --- | --- |
| 眯眼笑像在眨眼 | 笑眼（`eyeHappy`，往上拱的弧） | 高兴过六成就换成弧，和眨眼二选一，不叠 |
| 大笑是「啊」加翘嘴角 | 符号化的口型（mouth chart） | 张嘴笑用 `mouthGrin`；抿嘴赌气和难过用 `mouthHe`；坏笑用 `mouthSmirkLeft` |
| 大笑看着像在哭 | 眉形（AU1 高过 AU2 就是悲）、笑线 | 笑开了整条眉毛一起抬，眉梢不低于眉头。每个人眉毛生得不一样，`figure3d.gd` 按岁数配 `calm`、`bow`、`perk`、`hoist` 四个数；改完拿 `muscles.gd --only=真笑,大笑,笑得弯腰` 五个岁数排在一起看 |
| 说话时嘴像果冻 | 口型一拍二（lip flap on twos） | `FLAP`：嘴形十二分之一秒才换一张，中间停住不滑 |
| 表情正正经经，不俏皮 | 不对称、交叉 | 嘴挑左边，眉就抬右边 |
| 眼珠转到眼角外头 | 平眼（flat iris）的转角上限 | 虹膜是一片，左右最多十一二度，上下七度半 |
| 小满什么都不做也像在生气 | 静止脸（neutral、resting face） | 他的眉毛生得压眼。`calm` 让眉头平白松开一半；真要赌气时（皱眉过半）不松 |
| 低头写字像在瞪人 | 眼皮跟随 | 往下看时上眼皮垂四成，眉头往上松；刘海只露出眉头那一截，差一点都看得出来 |
| 筷子戳在下巴底下 | 脸上的定位点（landmark） | 日漫脸下半截短、脸面平，嘴比真人那张高两厘米多。`Rig.on_head` 的 `flat` 单独算 |
| 害羞一下子变红 | 先后 | 脸红用 0.35 秒慢慢漫上来，散得也慢 |

### 脸

| 看着哪儿不对 | 专业叫法 | 怎么改 |
| --- | --- | --- |
| 表情像换贴纸 | 面部动作单元（FACS） | 不存「笑脸」，只存肌肉使多大劲（`units`），再写到 ARKit 的 52 个形态键 |
| 嘴在笑、眼睛没笑 | 真笑：AU6 加 AU12 | 嘴角过三分，脸颊和下眼皮跟着上来；浅浅一笑不带 |
| 难过时像惊讶 | AU1 加 AU4 加 AU15 | 只抬眉头，不抬眉梢，带一点皱 |
| 往下看时瞪着眼 | 眼皮跟随 | 眼珠往下，上眼皮跟着垂；往上看跟着抬 |
| 眨眼像关灯 | 眨眼的不对称 | 0.075 秒合上，0.24 秒睁开，越睁越慢 |
| 一闭眼，黑眼珠从眼皮里顶出来 | 眨眼时眼球后缩（globe retraction） | 闭眼时眼珠往眼窝里退三毫米（`eye_back`），睁开再回来 |
| 眼珠匀速转 | 扫视（saccade） | 盯一处停一两秒，再一下跳到别处；跳得远会带一次眨眼 |
| 盯着一处时眼珠像玻璃珠 | 微扫视（microsaccade） | 半秒到一秒多小跳一下，一度上下，二十毫秒跳完就停住 |
| 眼神没焦点，像望着很远 | 辐辏（vergence） | `toe`：两只眼往中间收，平视按 1.6 米算，低头看手里的按 0.42 米 |
| 正脸正眼像证件照 | 头眼分离（head–eye offset） | 站着时头偏开七八度，眼睛再看回来 |
| 没表情时脸是死的、嘴角耷拉 | 静息张力（resting tone） | 嘴角一直带一点力（`REST`），左右差三成；眉头隔几秒紧一下；上眼皮随呼吸微动 |
| 左右脸一模一样 | 不对称 | 两边劲儿差一成 |
| 一笑一低头就闭眼 | 眼裂高度（palpebral fissure） | 眼皮按「缝还剩几成」算账：往下看、脸颊顶、眯眼各占几成先扣掉，剩下的才归眨眼；醒着至少留一半。各键占几成每张脸不一样，`tools/art/figures/lids.py` 量好写进模型的 json |
| 嘴角有黑点从脸上戳出来 | 口腔（mouth bag）穿模 | 口腔单独一个着色器 `human_mouth.gdshader`，沿视线往后让一厘米，不打光，越侧越黑 |
| 五官同时到位 | 先后（timing） | 眉眼快，嘴角慢半拍；收比放慢 |
| 高兴起来像坏笑 | 眉头眉梢的次序（AU1、AU2） | 高兴时眉头先抬、眉梢少抬；眼睛靠下眼皮顶上来变弯，上眼皮只落两成 |
| 一笑嘴咧到耳朵根，像小丑 | 嘴角位移（oral commissure excursion） | 成人抿嘴笑到最大，嘴角也只走 9.3 毫米；底模的键推到头是 14 到 18 毫米。`lids.py` 量出每张脸的 `grin`，按放宽两成多的 11.5 毫米打折 |
| 中年、老年的眼睛只剩一条缝 | 眼裂高度随岁数变化 | 二十几岁 9.3 毫米，六七十岁 8.5 毫米，只小一成。捏小了的眼睛，`awake` 让上眼皮平时就提着一点补回来 |

### 站姿

| 看着哪儿不对 | 专业叫法 | 怎么改 |
| --- | --- | --- |
| 侧面看头往前探，像乌龟颈 | 头前伸（forward head posture）、收下巴（chin tuck） | 按绑定姿势量耳朵比肩膀靠前多少（`Rig.fit` 的 `tuck`），脖子往后立，头反着转回来；老人只收一半 |
| 捧着书越弯越低，最后对折 | 反馈回路（feedback loop） | 探身子是照着手够不够得着算的，书又捧在胸前跟着身子走。每帧先把上一帧探出去的收回来（`_upright`），再量胸口在哪 |

### 头发

| 看着哪儿不对 | 专业叫法 | 怎么改 |
| --- | --- | --- |
| 低头时头发跟着脑袋一起歪，像头盔 | 重力、二级运动（secondary motion） | `hair3d.gd` 算头发该往哪垂，离根越远弯得越多；往头和脖子里钻的那一份挡掉大半 |
| 停步、转头时头发和头同时停 | 跟随、重叠动作（follow through、overlapping action） | 近根和发梢各一根阻尼弹簧，发梢软，晚半拍，荡两三下才停 |

### 衣服

| 看着哪儿不对 | 专业叫法 | 怎么改 |
| --- | --- | --- |
| 走路时大衣下摆像铁皮 | 二级运动、下摆（hem）摆动 | `hem3d.gd`：下摆吊在胯上，两只裤脚各吊在自己那条小腿上，一处一组弹簧；布离固定边多远写在顶点色的蓝格里，越远偏得越多；算法在 `hem.gdshaderinc`，布和描边共用，线跟着布走 |
| 坐下来裙子像硬筒，往前支着、悬在腿上头，正面看得见裙子里头 | 垂坠（drape）、碰撞体（collision capsule） | 两条大腿各当一根胶囊，每帧喂给着色器（`hem3d.gd` 的 `drape`，着色器里是 `lap_drape`）。前片贴着大腿面往前铺，绕过膝盖头，像帘子一样垂在膝盖前头；两侧垂到凳子面，多出来的往腿底下收。朝向跟着一起改，不然搭在腿上的布还按站着的朝向受光，发灰。褶子挤在一起会翻面，翻过来的也当正面画，不然是一串黑点。姑娘坐着两膝并拢（`_pose_sit` 的 `knees`）。只认正中间有布的下装，裤子不动 |
| 跪下裙子插进地里，蹲下裙边叠出尖角 | 地面碰撞、垂坠 | `lap_ground`：布碰到地面就往外摊开。蹲和坐分开算（`lap_squat`，姿势里写 `p.squat`）：坐着后片落在凳子面上，蹲着底下是空的，自己往下垂 |
| 皮肤从布里戳出来 | 遮挡剔除（body masking） | `<名字>_hide.json` 列出衣服盖住的三角，加载时去掉（`_cut`） |
| 衣服穿上以后乱成一团 | 蒙皮骨头对不上 | 衣服和身子是两个文件，骨头的次序不保证一样，按名字找（`_skin_by_name`） |

## 关键时刻

考上、落榜、想到一块儿去、错过、送别，旁边那个人原来只是站着。现在十五出戏写在 `drama3d.gd` 的 `SHOW` 里，人像（`portrait_stage.gd`）和街上（`actor.gd` 的 `feel`）演的是同一出。

| 行话 | 在这儿是什么 |
| --- | --- |
| 拍子 beat | 一出不是一个表情摆到底：愣住 → 吸气 → 反应 → 停 → 收住。心里转过弯来身子才动 |
| 停拍 freeze | 开头零点几秒一动不动，眼睛睁大、不眨 |
| 停住还在动 moving hold | 停着的时候还在喘气、眼睛还在挪 |
| 让脸 cheat out | 看着卡片也不把脸全侧过去，往镜头让一点 |
| 推近、拉远 push-in、pull-out | 镜头跟着情绪走：好事推近，落榜慢慢拉远（`portrait_stage.gd` 的 `SHOTS`） |
| 色彩脚本 color script | 每一出有自己的光色（`GLOW`） |
| 含泪笑 | `ache`（眉头提、眉梢压）可以和 `smile` 叠；`tear` 让眼眶先湿，攒够了才淌 |

哪件事演哪一出由 `ui/tone.gd` 定：事情来了看选项给的心情和几个词，揭晓看过没过线、差几分。加一出：`SHOW` 里写时间表，写它用到的 `_姿势()`，要单给一个人写就叫 `_qing_姿势()`。

看图：`tools/shots/acts.gd -- --out=/tmp/d --jobs="win@mei:young;fail@qing:teen" --at=0.6,1.5,3.2,6.0`。

## 心情

认一个人难不难过，先看头低没低，再看肩膀和胳膊甩不甩，最后才轮到脸。论文里（姿态情绪综述 arXiv 2003.11461，转述 Roether 2009、Michalak 等，原论文没读）难过的走法是低头、胳膊甩得小、上下不颠；高兴、生气的动作幅度大。

- `stage3d.gd` 把 `actor.heart()` 喂给 `motion3d.gd` 的 `mood`（-1 到 1）：平日的心情打底，刚看完的结果卡再压上去，半分钟左右淡掉。`felt` 是慢慢变过来的那个数，姿势都照它。
- 站：低过 -0.42 换一副站相（`fidgets3d.gd` 的 `_glum`），叹气、蹭地、望远处；高过 0.45 会踮脚、偷着乐。
- 走：胳膊、肩、胯、起伏在 `_gait()` 里乘。小满乐着的时候把手从兜里抽出来甩着走。
- 看图：`motion3d.gd` 的 job 在岁数后头加一个数，`walk@mei:young:-1`。

## 表情册

脸归三个文件：`muscles3d.gd` 管一块块肌肉怎么使劲，`faces3d.gd` 是册子（四十二张脸、十几段走向），`regard3d.gd` 管两个人怎么互相看着变脸、一个人待着时走什么神。

| 行话 | 是什么 | 我们怎么做 |
| --- | --- | --- |
| 混着的表情 blend | 一张脸上两股劲：想笑又抿着，想哭又撑着 | `press`（抿）、`shake`（抖）和 `smile`、`ache` 一起给。只有一股劲的脸会笑会哭，不会忍 |
| 漏出来 leakage、微表情 | 真心露出来不到半秒，赶紧收回去 | 走向 `mask`、`hold_laugh`：先漏一下，再压住，再漏 |
| 害羞的次序 | 先低眼，再抿住笑，再把头别开，偷偷看回来（Keltner 录像量的） | 走向 `shy`，约五秒 |
| 先看后转 gaze then head | 眼睛先到，头跟过去一截 | `_regard` 里眼睛直接给，头交给弹簧慢半拍 |
| 反应时差 | 对方变了脸，三四百毫秒后我这边才接 | `ANSWER`：0.30 到 0.50 秒，老人乘 1.6 |
| 远处读得出 readability | 头只有六十几像素高，一条细线看不见 | `loud`、`far()`：笑实了嘴张开一点，撇嘴、压眉加大，泪痕画粗 |

- **五个岁数**：`AGE` 是规矩（倍数、换脸多快），`BY_AGE` 是单独换过的脸。小孩藏不住，少年抿着嘴还是红，中年先压住，老人慢、眼睛先湿。
- **两个人**：小满往里收、嘴角挑一边；阿蘅往外放、眼睛先笑（`OWN`）。
- **两个人站着没事**：对视、偷看叫人逮着、憋笑传染；一个难受另一个看着他。谁做了「生气」，接下来最多二十六秒各看各的，忍不住瞟一眼；挥手、笑、害羞都算给台阶下，马上就好。只在自己这台上演，不走服务器，不影响数值。
- **别处的姿势**要哪张脸，写在 `POSE`（按姿势名），身子怎么摆还在原处。两个人配得不一样的写在 `POSE_OWN`：小满乐起来先把眼睛笑弯了，睁大眼乐在他脸上像着急。看事件卡上的样子用 `tools/shots/acts.gd --jobs="glad@qing:teen"`。
- 新加一张脸：`BOOK` 里写一行，`unit_faces` 会查键对不对、五个岁数分不分得开。嘴张大（`mouthGrin`）时嘴角别再往上拽，过了 0.35 嘴角会裂开露一块红。

看图：
```bash
# 整本册子；--only= 写代号
xvfb-run -a godot --path client --rendering-driver opengl3 -s res://../tools/shots/muscles.gd -- --who=mei_young --book --size=200 --cols=7 --out=/tmp/book.png
# 两个人的一出，切成几格；--film=24 --secs=8 存连续帧。也可以写 wave@young 看另一个人怎么接
xvfb-run -a godot --path client --rendering-driver opengl3 -s res://../tools/shots/faces.gd -- --jobs="caught@teen;laugh@childhood" --out=/tmp/fa
```

量过的数（2026-12-24，头 64 像素高，正面，不算歪头）：两两差出百分之五以上像素的脸，青年小满从 5 张到 14 张，青年阿蘅 6 到 17，少年阿蘅 7 到 22；目标 24，没到。老年小满只有 6 张，脸暗、眼睛细，最难认。

## 惯性化过渡

一出演完收回平常站姿，手原来一帧能跳 62 厘米。混合两套姿势会插出半路的怪样子，所以用惯性化（inertialization，《战争机器 4》的办法，只读过摘要）：胳膊立刻照新姿势摆好，再把换的那一刻差的那一截叠回去，照五次曲线还清（`_carry_over`）。

## 走法

原来去哪儿都是一个速度，330 像素一秒，折成人自己的尺寸是 2.54 米：除了老人，谁都是跑着去买冰棍的，各人的走法等于没人看见。现在（`actor.gd` 的 `PACE`、`walks3d.gd`）：

- **三挡。** 几步远走着去，远一点小跑，再远快跑；走着的时候半秒里再点一下，就是催一下，提一挡。跑到离终点 90 像素收步，走着到。对象（或另一位玩家）的角色离得远也会跑着跟（`pal.ts` 的 `palPace`）。最快仍是 330，服务器限速没变。
- **一个人一套走法。** `BASE`：平常走多快 `v`、步子多长 `k`、手怎么放 `carry`（甩着、插兜、背着、揪书包带、翘着手、抱着后脑勺、张着胳膊踩砖缝，一趟换一种；看图加 `--carry=nape`）。
- **往上叠。** `OVER`：高兴、难过、累、冷、雪地、下雨，按几分往上乘。
- 速度和步频照真人；身子的角度放大一点，不然镜头这么远看不出来。

| 行话 | 意思 | 真人 | 现在（`unit_walk -- --say`） |
| --- | --- | --- | --- |
| 步频 cadence | 一分钟几步 | 青年 115，七八岁 131，老人 103 到 112 | 青年 111、112，童年 135、138，老人 108、112 |
| 步幅 stride length | 同一只脚两次着地隔多远 | 约身高的八成 | 身高的 74% 到 80% |
| 头颠 vertical bob | 走一步头上下多少 | 41 毫米，难过 28，开心 38 | 28 到 48 毫米 |
| 步宽 step width | 两脚横着隔多远 | 8 到 10 厘米 | 4 到 10 厘米（中老年小满原来 28 到 30） |
| 摆臂 arm swing | 胳膊前后一共多少度 | 三十多岁 53，五十多岁 42，六十以上 36 | 青年 58，中年 40，老人 32 |
| 腾空 flight | 跑起来身子往下落的加速度 | 9.8，由重力定 | 9.7 到 14.6 米每二次方秒 |

### 站

待机分三层：呼吸和眼睛一直在动；站法隔一阵换一种，重心也换一条腿；小动作偶尔来一出。`stands3d.gd` 里十个人一共三十种站法（抱胳膊、叉腰、背手、绞手、拽袖子、内八、踩着线、手撑后腰……），`fidgets3d.gd` 演完一出就换。跑久了停下来先喘（`pant`）。

### 转身

原地转身的次序是头、胸、胯、外侧脚、另一只脚（`PIVOT`）。原来是整个人像唱片一样转过去。

### 并肩

两个人往一个方向走：快的照慢的步子走；一个往镜头让、一个往里让，不叠成一个人；一阵齐步、一阵各走各的；走着走着看对方一眼（`_walk_with`）。挨着站的时候不同时演同一出小动作。

## 量过的数（2026-12-24，`tests/unit_acts.gd`、`/mnt/project-files/scorecard/tools/moves.gd`）

| 量什么 | 改前 | 改后 |
| --- | --- | --- |
| 1.3 米每秒走，着地的脚滑多少：中年、老年 | 27% 到 40% | 6% 到 14% |
| 同上：童年、少年、青年 | 5% 到 17% | 4% 到 13% |
| 动作结束时手一帧最多跳 | 62 厘米 | 不到 10 厘米 |
| 头高 64 像素时浅笑和不笑差几成像素：小满青年、阿蘅青年 | 0.6%、1.2% | 1.0%、2.1% |

还不够的：浅笑远处仍然不好认；站着不动的时间还偏长；真手机没量过。

## 半写实底模怎么接

底模是 MakeHuman 的人体（CC0），`json` 里写着 `human`。它和旧模型的骨架名字一样，多了眼球和五根手指，但绑定姿势里胳膊、腿是斜着垂的，旧模型是笔直垂的。

- `rig3d.gd` 先把每根骨头掰成笔直（所有动作都按这副骨架写），再给每根骨头记一个「斜了多少」；写回骨架时乘回去，网格就不会被扭。动作不用为新底模改一个字。
- `figure3d.gd` 的 `_assemble_human` 建人，`_human_mats` 给材质。表情键、眼球每帧由 `muscles3d.gd` 喂。
- 换了脸跑一遍 `python3 tools/art/figures/lids.py 目录/mei_young`（眼皮）；换了手再量 `HAND_AT_FIVE`（手上哪一点去够东西，`tools/shots/hands.gd` 会报数）。

表情键不便宜：显卡是一个不为零的键把整张脸算一遍。云端软件渲染里六个人同屏，十八个键多花 73 毫秒一帧；脑袋在屏幕上不到九十个像素高时只留看得见的十来个，降到 33 毫秒。绝对数没意义，看比例；真手机没量过。

还没穿衣服的底模，拍图工具会把身子换成圆柱拼的人台（`tools/shots/mannequin.gd`）。

## 一条命令看动作

```bash
# 连环图：吃饭，青年小满，坐在 0.34 米的凳子上
xvfb-run -a godot --path client --rendering-driver opengl3 -s res://../tools/shots/motion3d.gd -- \
  --out=/tmp/m --cols=6 --step=0.2 --jobs="eat@qing:young" --place=seat:0.34,table:0.72,edge:0.17
# 手离该落的地方差多少毫米：加 --reach；录连续帧：加 --film=24 --secs=4
# 表情近景，十六种一张图：
xvfb-run -a godot --path client --rendering-driver opengl3 -s res://../tools/shots/muscles.gd -- --out=/tmp/f.png --who=mei_young --dir=模型目录
# 进游戏录：
xvfb-run -a godot --path client --rendering-driver opengl3 --resolution 1280x720 -s res://../tools/shots/scene3d.gd -- \
  --scene=street --shots=shots.json --film=15 --out=/tmp/v
```

```bash
# 一出连着的短戏，看动作和动作接得顺不顺（turn 是换个方向）：
xvfb-run -a godot --path client --rendering-driver opengl3 -s res://../tools/shots/motion3d.gd -- --film=24 --secs=9 \
  --out=/tmp/v --jobs="skit@mei:young" --skit="walk:1.4,idle:1.2,turn:1,wave:1.4,idle:0.8,joy:1.5,laugh:1.8"
```

```bash
# 小动作、对手戏、日常各看一出：fid-名字@谁:岁数、duo-名字@岁数（--turn= 换谁先手）、日常直接写名字
xvfb-run -a godot --path client --rendering-driver opengl3 -s res://../tools/shots/motion3d.gd -- \
  --out=/tmp/m --cols=6 --step=0.5 --t0=0.8 --jobs="fid-stretch@qing:young;duo-clap@childhood;taiji@mei:old"
# 站法：st-名字@谁:岁数，例 st-arms@mei:young
# 看跑步：--skit 里写 run、back；--pace=2.54 是游戏里的走速
```

真场景里也能点名：`cues` 里写 `"do": "huqin"`（行动 id）、`"duet": "clap"`、`"fid": "stretch"`；镜头跟着人走就在外层写 `"follow": true`，这时 `dolly` 里的 x 是比两个人中间偏多少。

排一出戏进真场景拍（走位、表情、手上的活、镜头推拉都写在 shots.json 里，写法见 `scene3d.gd` 开头）：两个镜头之间直接切，就写两个紧挨着的秒数。

```json
[{"name": "desk", "x": 486, "gap": 52, "floor": 1, "other_floor": 1, "stage": "young", "minute": 1200, "season": "winter", "secs": 13, "bare": true, "lead": 4.0,
  "cues": [{"t": 0, "who": "qing", "loop": "write"}, {"t": 0, "who": "mei", "loop": "read"}],
  "dolly": [[0, 5.0, 512, 1.36], [4.5, 5.4, 512, 1.38], [4.51, 13, 490, 1.62], [13, 13.4, 490, 1.62]]}]
```

测试：`unit_moves`（小动作、对手戏、日常一出一出演完：脚不陷不飘、手碰得到、左右镜像；跑步的步频、腾空、脚滑不滑、停下来不倒退；`--say` 打出每一出的数和最坏的那一秒，`--stage=young` 只量一个岁数）、`unit_walk`（三挡、步频步宽摆臂、转身次序、三十种站法、两人不撞动作）、`unit_acting`（两个人偷看对方的先后、每一出演得完、脚不陷不飘、手碰得到、停住了还在动、左右镜像、眼睛比头先到）、`unit_contacts`（坐面、桌面、手落得准不准，街坊都有营生）、`unit_balance`（重心）、`unit_gait`（走路的角度）、`unit_muscles`（表情联动）、`unit_hair`（头发怎么垂）、`unit_world3d`。

换过模型文件以后先跑一遍 `godot --headless --path client --import`，不然测试读的是上一次导入的旧骨架，量出来的数是假的。

## 新开一个动作

1. `motion3d.gd` 的 `_pose_loop` 里加一套。先写东西在哪，再用 `_hand` 让手去够；单位是米，乘身高 `H`。
2. 一套动作里要有歇气的空当，不要一个循环转到底。
3. 要坐、要靠、要扶，尺寸写进 `contacts3d.gd` 的 `SPOTS`，`unit_contacts` 会拿真场景核对。
4. `--reach` 看差多少；拍连环图看剪影；进游戏拍一张。

加一出小动作：`fidgets3d.gd` 的 `DECK` 里加一行（谁、哪几个岁数、什么时候、多常见、多长、时间表），写 `_名字` 摆关键姿势，要一直在动的再写 `_do_名字`。对手戏加在 `duo3d.gd` 的 `SHOW`。加完 `unit_moves` 自己会量到它。

## 数从哪来

打开看过、用上的：

- 《罪恶装备 Xrd》不补中间、每格都是关键姿势、手脚放大来夸张透视：[本村的 GDC 讲稿](https://www.ggxrd.com/Motomura_Junya_GuiltyGearXrd.pdf)；停一张画停多久、只动嘴和头发：[讲 Xrd 和《龙珠战士Z》动画的片子](https://amara.org/videos/bDmpkclvfB5I/en/3103527)的字幕。都没给一个姿势停几格。
- 游戏里怎么用十二条动画原则（预备太长手感就钝、姿势要多停一会儿、跟随让人看出分量）：[Game Developer](https://www.gamedeveloper.com/production/the-12-principles-of-animation-in-video-games)。
- 剪影、关节要交替着斜、别摆成双胞胎：[Animator Island](https://www.animatorisland.com/perfect-posing-2-appealing-and-readable/)。
- 女神异闻录 5 总攻击的拆解：几个人错开着起跳，后空翻缺一个往下蹲的预备：[片子](https://amara.org/videos/wIZbgZ3Jyy5D/en/3103539)的字幕。
- 日本动画常见一张画停三格，约一秒八张；动得快的地方停两格或一格：[Anime News Network 词条](https://AnimeNewsNetwork.com/encyclopedia/lexicon.php?id=61)。我们的嘴形取停两格。

- 各节身体的重量和重心：de Leva 1996，经 [BMC 的笔记](https://nbviewer.jupyter.org/github/demotu/BMC/blob/master/notebooks/BodySegmentParameters.ipynb)。
- 站着重心在脚踝前头：[Standing](https://en.wikipedia.org/wiki/Standing)。具体前多少它没给，两到六厘米是我们自己定的。
- 眨眼合得快、睁得慢、三十帧一秒时九帧左右：[Trutoiu 等 2011](https://la.disneyresearch.com/wp-content/uploads/Modeling-and-Animating-Eye-Blinks-Paper.pdf)。
- 动作单元和情绪的对应：[FACS](https://en.wikipedia.org/wiki/Facial_Action_Coding_System)；真笑带眼轮匝肌：[iMotions](https://imotions.com/blog/learning/research-fundamentals/duchenne-smile/)。
- 松着的手：静止时指根弯 29 到 42 度、中节 42 到 50 度、末节 35 到 40 度，手垂着时被重力拉直一些：[Neff 和 Seidel 2006](https://www.cs.ucdavis.edu/~neff/papers/amdo_06_NeffSeidel.pdf)，只量了一个人。
- 嘴角能走多远：328 个健康人的三维照片，十六岁以上女 9.27、男 9.42 毫米（抿嘴笑到最大）：[PMC9911205](https://pmc.ncbi.nlm.nih.gov/articles/PMC9911205)。放宽两成多是我们自己定的。
- 眼裂随岁数：20 到 39 岁 9.29、40 到 59 岁 8.70、60 到 79 岁 8.52 毫米：[PMC10371930](https://pmc.ncbi.nlm.nih.gov/articles/PMC10371930)。
- 走路：五到三十岁的步频步幅 [PMC7388584](https://pmc.ncbi.nlm.nih.gov/articles/PMC7388584)；七十岁以上 [PMC3104090](https://pmc.ncbi.nlm.nih.gov/articles/PMC3104090)；摆臂随岁数 [PMC4549059](https://pmc.ncbi.nlm.nih.gov/articles/PMC4549059)；难过、开心怎么改走路 [Michalak 等 2009](https://scispace.com/pdf/embodiment-of-sadness-and-depression-gait-patterns-11q6y2qsvq.pdf)。
- 站：250 个人、1810 个站姿 [Smith《The Act of Standing》](https://actaorthop.org/actao/article/download/30890/35778/84435)。
- 转身谁先动：[LJMU 的论文](https://researchonline.ljmu.ac.uk/id/eprint/14838/3/The%20Effect%20of%20Different%20Turn%20Speeds%20on%20Whole-Body%20Coordination%20in%20Younger%20and%20Older%20Healthy%20Adults.pdf)。
- 两个人并肩：一千多对人的距离和速度 [arXiv 1703.02672](https://arxiv.org/pdf/1703.02672)；牵手走 [Frontiers 2018](https://www.frontiersin.org/journals/physiology/articles/10.3389/fphys.2018.00179/full)；陪恋人走会慢 [PMC3806777](https://pmc.ncbi.nlm.nih.gov/articles/PMC3806777)。
- 手指分组、手腕不要笔直：[AnimSchool](https://blog.animschool.edu/?p=1069)。
- 走路四个关键姿势：[walk cycle](https://cgg.mff.cuni.cz/~semancik/localcopy/research/walking/walking.htm)。
- 走路的角度：膝盖摆动时弯到 65 度、蹬离前髋往后伸 15 到 30 度，[密苏里大学的讲义](https://www.medicine.missouri.edu/sites/default/files/pm-r/2020_Normal_Gait.pdf)；重心上下约 5 厘米，[俄克拉荷马大学的讲义](https://ouhsc.edu/bserdac/dthompso/web/gait/knmatics/gait.htm)。
- 老人脚踝蹬地少：[PMC9284670](https://pmc.ncbi.nlm.nih.gov/articles/PMC9284670)，样本小。

- 起步先往后、往要抬的那只脚压一下再出去，这一段平常走约半秒、走最快时约 0.3 秒：[PMC8543010](https://pmc.ncbi.nlm.nih.gov/articles/PMC8543010/)。
- 待机：一分钟喘十五到二十口气，胸口动一两厘米，四到八秒换一次重心，小动作叠在上面，两边对称就显假：[MoCap Online](https://mocaponline.com/blogs/mocap-news/idle-animation-game-dev-guide)。
- 两段动作怎么接：断开的地方让速度自己衰减掉，0.2 秒上下：[Dead Blending](https://theorangeduck.com/page/dead-blending)。我们的弹簧做的是同一件事。

我们自己定、没有出处的：换跑和换回走的两道线（0.52、0.36）、每个岁数腾空多久、小动作和对手戏每一下花多久、`LAG` 里每一处晚多少秒、`CREEP` 留几成、每一下花多久、转身 0.42 秒、日漫脸各个形推多少、闭眼时眼珠退三毫米（真人也退，少一些，没找出处）、手指末节跟中节弯三分之二、眼皮跟随垂几成、左右脸差一成、各块肌肉的快慢、手指瀑布每根差多少。看着调的，可以改。
