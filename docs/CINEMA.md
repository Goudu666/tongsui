# 镜头：关键时刻怎么拍

平时的画面是一台平视的移轴镜头，人小、墙大，方便走路。可要紧的那几下（拉钩、和好、送别、挖盒子）也这么拍，就看不见脸。
这一套管的是：**什么时候把镜头切出去，拍哪几个，切在音乐的哪一拍上，什么时候还回来。**

## 三条规矩

1. **不抢操作。** 人一迈步、点一下地，镜头立刻还（`Director.stop`）。只有选完以后那几句是玩家点一下走一句，本来就停着。
2. **不晕。** 一个镜头里只有一种慢慢的动：推、拉、绕，挑一样。没有晃，没有甩，没有穿墙。镜头永远在布景敞着的那一面（z > 0），不越轴（180 度规则），谁在左谁在右一直不变。
3. **不值钱的不拍。** 小事过后 40 秒内不再切第二回（`REST`）。标了 `big` 的是一辈子没几回的事，不受这个管。

只有自己这台机器上的画面变，不走服务器、不进存档。两个人联机，各看各的。菜单里「电影镜头」能整个关掉，存在 `user://video.cfg`。

## 文件

| 文件 | 管什么 |
| --- | --- |
| `client/scripts/world3d/shots3d.gd` | 镜头表。纯算术：脸多大、摆在画面哪儿、从哪边看，倒算出机位 |
| `client/scripts/world3d/director3d.gd` | 导演。什么时候拍、拍哪几个、切在哪一拍、两个人站哪儿、演什么神气、怎么还 |
| `client/scripts/world3d/cine_plan.gd` | 选完以后那几句的分镜：`content/drama.yaml` 里每一句对着谁拍 |
| `client/scripts/ui/cine_ui.gd` | 界面这头：黑边、收按钮；卡片没关就先把镜头欠着，清净了再拍 |
| `client/scripts/world3d/cine3d.gd` | 另一回事：平时那台移轴镜头自己轻轻地动，见 [STAGE3D.md](STAGE3D.md) |

## 镜头表

脸按 1080 高的画面算。说话 120 像素往上，约定、和好、分开、最后一面 220 往上，停够一秒半。三岁一米一，成年一米七，写同一个镜头，脸一样大。

| 镜头 | 行话 | 用在 |
| --- | --- | --- |
| `wide` | 大全景 establishing shot | 头一回到一个地方 |
| `plain` | 固定全景 locked-off | 什么也不强调的时候，不推不绕 |
| `low` `hero` | 低机位仰拍 low angle | 拉钩、和好、考上了 |
| `two` `two_far` `tight` | 双人镜头 two-shot | 说话；`tight` 两张脸都大 |
| `close` `face` | 近景、特写 close-up | 说到谁看谁。脸朝的那边多留空（视线空间 lead room） |
| `over` | 过肩 over-the-shoulder | 和好、道别 |
| `read` | 人靠一边，三分之二空着 | 念信、摊开手绢：纸摆在空着的那边，压不着脸；写信的那个先让出画面 |
| `hands` `thing` | 插入镜头 insert | 小指头、手绢、铁皮盒 |
| `empty` `alone` `leave` `hold_it` | 留白 negative space | 人偏在一边，旁边空着的地方就是要说的话 |
| `kid_room` `kid_far` | 孩子眼睛高的机位 | 三岁那场：屋子大，人小 |
| `willow` | 同机位呼应 match framing | 第三棵柳树。埋和挖隔五十年，机位钉死，一格不差 |

花池、栏杆这种挡在前头的东西，搭景时登记进 `set3d.fences`（两头的 x、z、多高），镜头会从上头看过去。

## 切在拍子上

`music_player.clock()` 说现在一小节几秒、离下一小节头还有几秒，导演只在小节头上切。没放歌就照这一章该有的速度（`Director.BAR`）。镜头长短用小节数写，不用秒，所以换一首歌，剪辑跟着快慢。

## 加一个时刻

- **大事过后来几个镜头**：在 `Director.PLANS` 加一行 `[镜头, 几小节, 对着谁]`，在事情发生的地方叫 `main.cinema.owe("名字")`。
- **选完以后的几句**（[DRAMA.md](DRAMA.md)）：话写在 `content/drama.yaml`，分镜写在 `cine_plan.gd` 的 `PLAYS`。不写也有：先双人，说到谁看谁，念信停在**听的人**脸上，敲三下镜头不动。
  - 只问我一个人、可 TA 就在跟前的事（让号、借卷子），写 `"both": true`，两个人都请上来。
  - 站哪儿看背后：头后头别长出杆子和牌子。两个人都低着的（蹲着挖坑），机位也低下去（`LOOK_UP`）；说话的那几句手里的活会停一停、脸抬起来（`Figure.chat`）。
  - 高兴、惊讶用中景就认得出；难过、担心、憋着不说，切近了拍（脸 220 往上），神气写在 `stand` 里，不写就是平常站着，带一点笑。
  - 演着的时候两个人不会自己闹起来（拍手、勾肩），家里也不下雪。
- **新镜头**：在 `Shots.TABLE` 加一行，`unit_shots.gd` 会拿八十种站法替它试一遍（脸够不够大、出没出画、镜头进没进墙）。

轮廓光平时调得亮，是给远处小小的人勾边的。镜头凑近了要收（`RIM`），不然黑头发会照成一头白发。

## 怎么看

```bash
godot --headless --path client -s res://tests/unit_shots.gd    # 镜头表的算术
godot --headless --path client -s res://tests/unit_cine.gd     # 什么时候切、什么时候还、分镜对不对得上剧本
xvfb-run -a godot --path client --audio-driver Dummy --rendering-driver opengl3 --resolution 960x540 \
  -s ../tools/shots/cine.gd -- --out=/tmp/c --shots=cine.json  # 出图；加 --film --fixed-fps 24 录短片
xvfb-run -a godot … -s ../tools/shots/drama.gd -- --cuts        # 选完以后的几句，一句一张
```

改了镜头要出图看，单测只算得出脸多大，看不出好不好看。
