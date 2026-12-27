# 音乐和声音的功课

做歌之前读了什么、听了什么、手上有什么材料，都记在这儿。做法和文件在 [AUDIO.md](AUDIO.md)，这一份只管三件事：**行话是什么意思、好不好按什么判、材料从哪儿来能不能用。**

12-27 起每一轮都照这个顺序：读一块 → 找参考和材料 → 改 → 按第 3 节打分 → 再改。没有人耳听过之前，分数只说明「不比参考差」，不说明「好听」。

---

## 1. 行话

### 混音

混音分两层想：先定谁在前谁在后、哪一段松哪一段紧（macromixing），再去拧一件件的旋钮（micromixing）。手里一共五样东西：时间、频率、响度、左右、远近。

| 词 | 说的是 | 我们怎么用 |
| --- | --- | --- |
| subby | 60 Hz 以下，只在大音箱里觉得到 | 手机放不出来，占着地方白耗响度，收着 |
| body（身子） | 200–600 Hz，乐器的厚度 | 老歌暖、年轻的歌薄，`Song.warm` 的第三个数 |
| cloudiness / muddy（浑） | 200–500 Hz 堆多了 | 伴奏在 350 Hz 上让一刀给主旋律 |
| honky（鼻音） | 400–1000 Hz 冒尖 | 木箱子味儿的吉他要削 |
| presence（贴脸） | 2–6 kHz，人声和主奏「往前站」 | 主旋律在 2.6–3.2 kHz 抬一点 |
| harshness（扎） | 2.5–5 kHz 太多 | 失真吉他过箱体，箱体在 5 kHz 就是断崖 |
| lift / air（亮、透气） | 10–16 kHz，12 kHz 以上叫 air | 见第 3 节：我们原来整体偏暗 |
| glue（粘） | 各件像在一间屋里录的 | 鼓共用一支房间话筒，总线轻轻压一道 |
| punch / bloom | 打上去那一下 / 打完以后鼓皮和屋子涨起来那一下 | 并一条压狠的鼓 |
| transient smearing | 起音糊了，鼓不脆 | 压缩起音别快过 5 毫秒 |
| masking（盖住） | 两件乐器抢同一段频率，轻的那件没了 | 一件一个窝，抢的那件让 2–3 dB |

远近靠四样：早期反射的比例、混响前的空当、混响里高音剩多少、干声的亮度。

| 站在哪儿 | 空当 | 早期反射占 | 混响高切 | 混响低切 |
| --- | --- | --- | --- | --- |
| 近 | 0 ms | 75% | 10 kHz | 100 Hz |
| 中 | 25 ms | 50% | 5 kHz | 160 Hz |
| 远 | 50 ms | 25% | 3 kHz | 220 Hz |

### 编曲

- **同时最多五样东西在动**：鼓、贝斯、一件铺和弦的、一件点缀的、主旋律。要加第六样，先撤一样。
- **主旋律的音区没人站**。伴奏要么在它底下，要么在它上头，要么等它换气时再说话（fill，补空子）。
- **第二遍一定要变**：换配器、加一条副旋律、抽掉鼓、鼓换一个花样，都行。同一段一模一样放两遍，人就走神了。
- **先藏着**：主歌里不把东西亮完，副歌才有得给。副歌前空一拍，比多加一个镲更有劲。
- **弦乐**：主歌低、副歌高，最高的那个音拉长；和旋律反着走。**铜管**：三个人左右，上面三个音挤在一起，喊之前先歇着，长音短音搭着来，尾巴往下掉（fall）。
- **放克的伴奏**是几件乐器各敲各的格子，拼起来才是一条完整的十六分，谁也不重谁；贝斯和底鼓咬在一起。

### 律动

- 切分不多不少最让人想动：太齐了木，太碎了跟不上（倒 U 形）。
- 军鼓靠后几毫秒是懒，靠前是赶。超过十几毫秒就不是味道，是打歪了。
- 鼓手只有四条胳膊腿：滚通鼓的时候踩镲得停。每八小节一个过门，左手的小碎音别每小节一样。
- 真鼓手一下重一下轻。力度不同，录音就得不同，不能拿一段录音调音量。

---

## 2. 听了什么

两组参考，**只学写法和量数字，不搬旋律，不搬录音，也不放进仓库**：

- 107 首 CC0 的游戏配乐。
- 97 首独立音乐人的歌（MTG-Jamendo 数据集），民谣、流行、斯卡、灵魂乐、爵士、独立摇滚各 14 首，后摇 13 首。

量出来各家的底子（中位数；频段是那一段占整首的分贝数）：

| 风格 | 60–120 Hz | 250–500 | 2–4 kHz | 4–8 kHz | 起伏 LU | 一秒几个音头 |
| --- | --- | --- | --- | --- | --- | --- |
| 民谣 | −11.8 | −7.1 | −17.5 | −19.4 | 3.9 | 3.6 |
| 独立摇滚 | −4.8 | −9.9 | −14.2 | −16.3 | 2.2 | 3.6 |
| 爵士 | −5.8 | −7.3 | −15.2 | −18.8 | 2.8 | 4.0 |
| 流行 | −5.8 | −7.9 | −14.3 | −19.1 | 3.1 | 3.4 |
| 后摇 | −5.8 | −6.8 | −14.3 | −21.6 | 2.0 | 3.2 |
| 斯卡 | −7.1 | −8.0 | −16.9 | −18.9 | 4.1 | 3.9 |
| 灵魂乐 | −5.0 | −9.3 | −15.1 | −17.1 | 2.5 | 4.4 |
| **我们（12-27 改之前）** | −4.7 | −8.4 | **−17.6** | **−21.2** | 3.3 | 4.0 |

**差在哪儿**：2 kHz 往上比人家暗 2–3 dB；听音模型的「层次」一项排在参考里的后四分之一（5.58 比 6.06），「录音质量」反倒排在前三成。
也就是说不缺干净，缺的是**高频里那些真东西**（琴弦擦过、镲片的毛边、气口）和**同时在说话的声部**。这就是换真录音、给第二遍加声部的由头。

## 3. 好不好按什么判

**模型打的分**（Meta Audiobox-Aesthetics，1–10 分，只当第二意见；论文里和真人整体评分的相关系数写在括号里）：

| 项 | 问的是 | 及格线（97 首的中位数） | 好（前四分之一） |
| --- | --- | --- | --- |
| CE 爱听（.85） | 你乐不乐意听 | 7.5 | 7.8 |
| CU 能用（.80） | 能不能拿去配片子、当素材 | 7.7 | 7.9 |
| PQ 录音质量（.78） | 干净、有细节、不闷不破 | 7.8 | 8.1 |
| PC 层次（.49） | 里头有多少东西在动。越高不等于越好，民谣和钢琴就该低 | 6.1 | 6.7 |

**量得准的**：

| 项 | 要求 | 从哪儿来 |
| --- | --- | --- |
| 响度 | 手机游戏整体 −16 LUFS 上下 2；真峰值不过 −1 dBTP | IESD 游戏响度建议 |
| 单声道 | 左右一合，主旋律、贝斯不掉过 3 dB | 手机竖着拿就是单声道 |
| 小喇叭 | 切掉 200 Hz 以下，还听得出贝斯在走哪个音 | 贝斯留一条中频 |
| 主旋律 | 在 1–4 kHz 里比伴奏的缝高，旁边的八度没人抢 | `clash.py`、`check.py` |
| 频段 | 每段在同类参考的 15%–85% 里头 | 第 2 节的表 |
| 副歌几秒到 | 流行平均 39 秒，前奏 9 秒。我们歌短，27 秒以内要到 | 2017 年前十名的统计 |
| 副歌比主歌 | 响 1.5–4 dB，宽，亮 | 参考曲 |
| 打架 | 同一刻差半音的两个声部为零 | `clash.py` |
| 起伏 | 平常场景的歌 2–6 LU；再大，小声的地方就被环境音盖了 | 参考曲 |

**游戏里多一条：听一百遍不烦。** 高音区的主旋律别太抓人；留白；每遍不一样（换着放两首、白天傍晚夜里三个样子）；动静跟着场景走，人物说话时让开。

**环境声**：底下一条两三分钟的平淡的底，不能有一听就记住的东西；上头撒一次性的小声音，时间、远近、音高都随机；350 Hz–2 kHz 少占，那是说话和旋律的地方。宁少勿多。
**动作声**：脚步贴着录，衣服窸窣单独一层，镜头远了声音跟着远，屋子的底噪一直在。

## 4. 读了什么

- 混音：Izhaki《Mixing Audio》；SOS [十项检查](https://www.soundonsound.com/sound-advice/10-essential-mix-checks)、[远近](https://www.soundonsound.com/techniques/how-create-depth-field-your-mixes)、[混响怎么调](https://www.soundonsound.com/techniques/how-optimise-your-reverb-treatments)；iZotope 的混音词表
- 编曲：SOS [流行乐编曲](https://www.soundonsound.com/techniques/arranging-pop)、[编曲救混音](https://www.soundonsound.com/techniques/mix-rescue-strong-arrangements)、《Making Arrangements》二三篇、《Top Brass》；Hit Songs Deconstructed 2017 年结构统计
- 鼓和律动：SOS《Programming Realistic Drum Parts》；Witek 等 2014，[切分和想动的关系](https://www.ncbi.nlm.nih.gov/pmc/articles/PMC3989225/)；Jakubowski 等 2016，什么样的旋律钻耳朵
- 游戏：IESD 响度建议；Wwise 的环境声做法；《黑色洛城》《旗帜传说》《动物森友会》《女神异闻录 5》的访谈
- 评分模型：[Audiobox-Aesthetics](https://arxiv.org/abs/2502.05139)

## 5. 材料

原始录音都**不进仓库**，进来的只有弹好、混好的成品。没有这些库也能出歌：`live.py` 找不到就退回音色库那一版。

| 库 | 是什么 | 许可 | 用在哪儿 |
| --- | --- | --- | --- |
| [VSCO 2 CE](https://github.com/sgossner/VSCO-2-CE)（`SFZ` 分支） | 管弦乐：弦乐组、独奏小提琴、铜管、木管、竖琴 | CC0 | 弦乐、铜管、木管 |
| [Virtuosity Drums](https://github.com/sfzinstruments/virtuosity_drums) | 爵士鼓，近的远的六路话筒 | CC0 | 所有真鼓 |
| [Swirly Drums](https://github.com/sfzinstruments/karoryfer.swirly-drums) | 独立摇滚的鼓，刷子、小打击乐 | CC0 | 备用 |
| [Black And Blue Basses](https://github.com/sfzinstruments/karoryfer.black-and-blue-basses)、[Growlybass](https://github.com/sfzinstruments/karoryfer.growlybass)、[Meatbass](https://github.com/sfzinstruments/karoryfer.meatbass) | 电贝斯两把，低音提琴一把 | CC0 | 贝斯 |
| [Emilyguitar](https://github.com/sfzinstruments/karoryfer.emilyguitar)、[Shinyguitar](https://github.com/sfzinstruments/karoryfer.shinyguitar) | 电吉他干声，空心爵士吉他 | CC0 | 清音和失真吉他、爵士吉他 |
| [Weresax](https://github.com/sfzinstruments/karoryfer.weresax) | 中音萨克斯 | CC0 | 萨克斯 |
| [Splendid Grand Piano](https://github.com/sfzinstruments/SplendidGrandPiano) | 斯坦威 | 公有领域 | 钢琴 |
| [jRhodes3d](https://github.com/sfzinstruments/jlearman.jRhodes3d) | 1977 年的 Rhodes 电钢 | 录音 CC BY 4.0，拿来做音乐 CC0 | 电钢 |
| [FSD50K](https://huggingface.co/datasets/Fhrozen/FSD50k) 里标 CC0 的一万九千多条 | freesound 上的真实声音 | 逐条 CC0，用到的记在 `client/audio/LICENSE.md` | 动作声、环境声 |

播放程序是 [sfizz](https://github.com/sfztools/sfizz)（BSD）的 `sfizz_render`，自己编译。环境变量：`TONGSUI_SFZ` 库放在哪个目录，`TONGSUI_SFIZZ` 播放程序在哪儿，`TONGSUI_GM=1` 全退回音色库。
管弦那套库一个键一个毛病（偏音最多三十分、忽大忽小、起得慢），`python3 -m songs.live` 逐键量一遍，存成 `live_cal.json`，弹的时候一个音一个音补回来。
