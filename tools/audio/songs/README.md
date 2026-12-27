# 新写的歌

现代流行的那套配乐。每首歌是一个 Python 文件，谱子、配器、混音都在里面，跑一遍就出成品。
一段旋律贯穿全部：青说「3 5 6 — 2' 1'」，梅把它倒过来接「2' 1' 6 — 3 5」，第三句够到 3'，最后两个人一起落在 1' 上。
它从老主题「小皮球」（3 5 6）长出来。小时候和老了唱得方方正正，中间几十年切分。青是弹拨的，梅是唱的（只有「啊」「哦」，没有词）。

## 曲目

| 文件 | 歌名 | 曲风 | 拍速 | 在哪儿放 |
| --- | --- | --- | --- | --- |
| `title` | 同岁 | 未来贝斯味的流行 | 80 | 标题、大厅，循环 |
| `roll` / `rich` | 等开奖 / 投了个好胎 | 管弦陷阱说唱 | 140 | 投胎；抽到上两等人家。`luck` 是连在一起的小样，`rich` 从里面切 |
| `child` | 小皮球 | 玩具流行 | 116 | 3~11 岁 |
| `teen` | 车棚后面 | 两步车库 | 132 | 12~17 岁 |
| `young` | 压马路 | 城市流行、新迪斯科 | 108 | 18~29 岁 |
| `middle` | 阳台灯 | 新灵魂乐 | 84 | 30~54 岁 |
| `old` | 慢慢走 | 钢琴和大提琴 | 66 | 55 岁以后 |
| `ending` | 一生 | 五个年纪各四小节 | 96 | 一生回放 |
| `seaside_day` | 海边那班车 | 晴天的城市流行 | 118 | 海边、公园 |
| `neon` | 灯管 | 合成器浪潮，B 小调 | 104 | 旱冰场、街机厅 |
| `lobby` | 旋转门 | 法式浩室 | 122 | 百货、饭店 |
| `platform` | 站台 | 液态鼓打贝斯，B 小调 | 172 | 火车站 |
| `courtyard` | 葡萄架 | 波萨诺瓦 | 132 | 洋房、小院（不是大杂院） |
| `tenement` | 一间屋 | lo-fi | 76 | 出租屋、大杂院 |
| `child2` | 跳房子 | 儿童斯卡：尤克里里、铜管、木鱼 | 144 | 3~11 岁的第二首 |
| `teen2` | 下课铃 | 独立摇滚：两把失真吉他、真鼓 | 164 | 12~17 岁的第二首 |
| `young2` | 末班车 | 灵魂慢歌，八六拍：管风琴、萨克斯 | 64 | 18~29 岁的第二首 |
| `middle2` | 周末买菜 | 民谣：钢弦吉他、曼陀林、口琴 | 96 | 30~54 岁的第二首 |
| `old2` | 下盘棋 | 爵士华尔兹，三拍子：鼓刷、单簧管 | 144 | 55 岁以后的第二首 |
| `young3` | 夜宵 | 非洲流行（afrobeats）：鼓边、尼龙吉他、马林巴 | 104 | 18~29 岁的第三首 |
| `middle3` | 晾衣绳 | 雷鬼（lovers rock）：反拍吉他、管风琴、铜管 | 76 | 30~54 岁的第三首 |
| `old3` | 老电台 | 老上海伦巴：单簧管、小提琴、簧风琴、低音提琴 | 100 | 55 岁以后的第三首 |
| `campus` | 银杏道 | 卧室流行：两把过合唱的清音电吉他、干鼓 | 92 | 大学校园 |
| `market` | 赶集 | 放克：勾弦贝斯、哇音、铜管、康加 | 106 | 菜市场、庙会、异乡夜市 |
| `lantern` | 放灯 | 后摇：一层一层叠上去，副歌才掀开 | 76 | 河灯、雪乡 |
| `village` | 二八大杠 | 蓝草：班卓、提琴、木吉他 | 116 | 乡下、动物园 |
| `shorts` | 44 段短的 | 跟各自年纪的歌 | | 揭晓、长大、乐句 |

副歌从第几小节进写在每首歌末尾的 `SECTIONS` 里，画面切镜头也照它。标题第 24 秒那一掀有画面对着，别挪。

## 运行

```bash
pip install -r tools/audio/songs/requirements.txt
sudo apt install libfluidsynth3 sonic-pi-samples      # 没有 apt 就把那包采样解开，TONGSUI_SHOTS 指过去
sudo apt install hydrogen-drumkits lilv-utils guitarix-lv2   # 真鼓和电吉他的箱头（band.py）

cd tools/audio
python3 -m songs.build young            # 试听：/tmp/songs/young/demo.wav，一首一分钟左右
python3 -m songs.check young            # 量各频段、主旋律比伴奏高多少、段落落差
python3 -m songs.clash                  # 只对谱子：长音有没有和和弦差半音，十秒以内
python3 -m songs.deliver young title    # 交货：无损分轨 + song.json，写到 TONGSUI_DELIVER
python3 -m songs.shorts young           # 那个年纪的八段短的和长大
python3 pack_songs.py /tmp/songs/deliver young   # 压进 client/audio/songs/
```

一次最多四首并着跑，再多内存紧。

## 结构

| 文件 | 内容 |
| --- | --- |
| `engine.py` | 合成器（锯齿、FM、人声共振峰）、鼓、混响、压缩、限幅、音色库播放、`Song`（时间线和混音） |
| `live.py` | 真乐器：照谱子弹 SFZ 采样库，逐键补偏音和响度；没装库就返回空，`engine.font` 自己退回音色库 |
| `voice.py` | 真人的嗓子唱谱子（WORLD 声码器），`engine.vox_line` 有它就用它；要 `pip install pyworld` |
| `practice.py` | 一直练琴、唱歌的时候听见的：吉他、钢琴、二胡、男声女声、合唱，各分手生、会了、手熟 |
| `theme.py` | 共用的旋律、和弦指法 |
| `real.py` | 按真乐器发声的道理现算的拨弦（尼龙吉他、爵士吉他、低音提琴）、电钢、长笛、真鼓单发 |
| `band.py` | 真乐队的录音棚：分层的真鼓、过箱头箱体的电吉他、钢弦吉他、贝斯、管风琴和会转的喇叭、扫弦和指弹的谱子 |
| `palette.py` | 五个年纪各自的主奏乐器，贝斯、电钢这些大家都用的伴奏 |
| `layers.py` | 后加的一层：副旋律、远处的长音、滚着走的分解和弦、句尾小过门；写成给和弦和主旋律就能用的函数 |
| `build.py`、`deliver.py`、`shorts.py` | 试听、交货、短的 |
| `check.py`、`clash.py` | 没有耳朵时的两种检查 |

混音按响度写：`s.put("base", "bass", x, -19)` 的意思是这条响着的时候 −19 LUFS。

## 踩过的坑

- 接歌的播放器在过线那段剩 1.5 秒、长大那段剩 0.2 秒时让副歌进来（`music_player.gd` 的 `HL_RELEASE`、`GROW_TAIL`）。`shorts.py` 的长短照这两个数算，改了要重出。
- 音色库里的合唱、弦乐有几件偏音十几到三十音分，`engine._tune` 会自动校。
- 慢歌里音色库一听就像电子琴，因为同一个键每次都是同一段录音。`real.py` 的弦和电钢每个音都现算，再和音色库叠：贝斯、尼龙吉他、长笛两层都要，爵士吉他和电钢以算的为主。改一件先单独量再放回去，单独好听的放进歌里不一定好。
- 手机外放没有低音：贝斯一定要有 250~1500 Hz 的失真层（`palette.bass`）。
- 副歌光变响不够，还要变宽变亮：`Song.bloom`。
- 全用合成器和单发鼓，不管写的是什么曲风，听音模型都说是电子乐。换上真鼓、真的箱头才认得出摇滚、爵士、乡村。
- 分轨收尾都过一道 `Song.warm`：三千赫兹收、两百赫兹上下垫。不收就吵，不垫就薄。
- 第二首、第三首（`teen2`、`young3` 这些）不交 `night` 分轨，只在白天放，省体积。

## 来源

- MuseScore_General 音色库，MIT，<https://packages.ubuntu.com/noble/musescore-general-soundfont>
- 单发采样（底鼓、镲、响指、木鱼等），CC0，<https://github.com/sonic-pi-net/sonic-pi/tree/dev/etc/samples>
- 真乐器和人声：见 `client/audio/LICENSE.md`，怎么装见 `docs/AUDIO_STUDY.md` 第 5 节。没装的时候鼓退回 Colombo Acoustic Drumkit（GPL，附带「写进曲子里不受 GPL 约束」的例外），别的退回上面的音色库
- 其余都是这里的代码合成的。旋律、和声、编曲原创，没有照着哪首歌写。

到 2026-12-24 为止，做歌的过程里没有人耳听着调，只量过数。
