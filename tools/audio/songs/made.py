"""玩家写的歌，各有各的曲子。歌名和那句词在 content/pursuits/music.yaml（tag: song），这儿给它们谱上曲，弹出来。

    python3 -m songs.made            # 在 tools/audio 里跑，出 client/audio/sfx/made_<id>.ogg，记进 manifest.json
    python3 -m songs.made --check    # 不出声：小节数够不够、一个字一个音、字的声调和旋律拧不拧（要装 pypinyin）

曲子照那句话写：《敲三下》唱到一下就敲一下，《退潮》每一遍比上一遍少两个音，《五十四级》不多不少五十四个音，《关门声》哐完就再没回到原来的调上。

谱子是一行简谱，一小节一竖。数字是级，' 高八度、, 低八度（点几个就几个八度），# 升半音，0 是歇着；
后头不带记号是一拍，_ 半拍，= 四分之一拍，加 . 是附点，- 一个多一拍。
"""
import re
from pathlib import Path

from . import band, voice
from .band import picking, strum, wood
from .engine import *
from .palette import norm
from .practice import _erhu

band.FRETS.update({"F": "133211", "Fmaj7": "xx3210", "Am": "x02210", "Am7": "x02010", "Dm": "xx0231", "Dm7": "xx0211", "G7": "320001", "D7": "xx0212", "Cmaj7": "x32000", "C6": "x32210", "D7sus": "xx0213"})
MAJOR = (0, 2, 4, 5, 7, 9, 11)
TOK = re.compile(r"(#?)([0-7])([',]*)([_=]?)(\.?)(-*)$")
BASE = {"C": 60, "D": 62, "F": 65, "G": 67}

# id: 调（几品夹变调夹）、一分钟几拍、和弦、旋律、词、伴奏怎么弹 ---------------------------------------------
G = dict
SONGS = {
    # ==== 吉他 ====
    "knock": G(kind="guitar", key="G", bpm=96, ch="G|Em|C|D|G|Em|C D|G", acc="b.3.b.3.", lyric="敲一下是我敲两下还是我敲三下你就开门吧",
               mel="5_ 6_ 5_ 3_ 2 0|5_ 3_ 6_ 5_ 5_ 2_ 0|1'_ 1'_ 6 0-|3_ 5_ 1'_ 6_ 5-|5_ 6_ 5_ 3_ 2 0|5_ 3_ 6_ 5_ 5_ 2_ 0|1'_ 1'_ 6 0-|3_ 5_ 6_ 2'_ 1'-",
               knock=(3, 7, 7.5, 10, 10.5, 11, 19, 23, 23.5, 26, 26.5, 27)),
    "platform": G(kind="guitar", key="D", bpm=92, ch="Bm|G|D|A|Bm|G|G A|Bm", acc="b2323232", step=.25, lyric="车开了你还在窗口底下举着那瓶没递上来的水",
                  mel="6 6 5-|3_ 5_ 5_ 1'_ 6_ 5_ 6|0_ 3_ 2_ 6_ 5_ 5_ 6_ 5_|5_ 5_ 2--|1' 1' 6-|3_ 5_ 6_ 2'_ 1'_ 6_ 1'|0_ 6_ 5_ 1'_ 1'_ 1'_ 2'_ 1'_|6_ 6_ 6,--"),
    "moon": G(kind="guitar", key="C", capo=4, bpm=76, ch="C|Am|F|G|C|Am|F G|C", acc="b.3232..", lyric="月亮倒是同一个就是照不见咱们那条河",
              mel="5_ 3_ 5_ 3_ 5_ 6_ 5|5- 0 5_ 5_|6_ 1'_ 6_ 5_ 5_ 6_ 3|2---|5_ 3_ 5_ 3_ 5_ 1'_ 7|6- 0 5_ 5_|6_ 1'_ 6_ 5_ 3_ 3_ 2|1---", tie=(7, 25)),
    "usual": G(kind="guitar", key="G", bpm=112, swing=.33, ch="G|C|G|D|G|C|D|G", acc="D.DUD.DU", strum=1, lyric="我说来一套老样子老板娘抬头你是哪家的",
               mel="3_ 5_ 5_ 6_ 5 0|3_ 5_ 3 0-|3_ 3_ 5_ 5_ 6 0|2_ 5_ 3_ 6_ 5-|3_ 5_ 5_ 6_ 1' 0|6_ 1'_ 6 0-|3_ 3_ 5_ 5_ 6 5|2_ 5_ 2_ 3_ 1-", tie=(31,)),
    "wide": G(kind="guitar", key="G", bpm=80, ch="Em|C|G|D|Em|C|D|Em", acc="b.3.2.3.", lyric="路就那么窄你靠那边我靠这边中间空出一个人",
              mel="6_ 6_ 5_ 3_ 2-|3_ 5_ 5_ 6_ 0-|3_ 5_ 5_ 1'_ 0-|7_ 7_ 5_ 6_ 5_ 5_ 3|6_ 6_ 5_ 3_ 2-|3_ 5_ 5_ 6_ 0-|3_ 5_ 5_ 7_ 0-|6_ 6_ 5_ 6_ 5_ 3_ 6,"),
    "again": G(kind="guitar", key="D", bpm=100, ch="D|G|Bm|A|G|D|G A|D", acc="b.32b.32", lyric="上回说到你转身走那就从转身接着说",
               mel="5_ 5_ 1'_ 6_ 0-|3_ 3_ 6_ 3_ 0-|6_ 5_ 5_ 3_ 6-|1'_ 7_ 2'--|5_ 5_ 1'_ 6_ 0-|3_ 3_ 1'_ 5_ 0-|6_ 5_ 5_ 3_ 2'-|1'_ 7_ 1'--"),
    "table": G(kind="guitar", key="C", capo=4, bpm=132, beats=3, ch="C|Am|F|G|C|Am|F|G|C|Am|F|G|C|Am|G|C", acc="b.3.2.", lyric="菜咸了你不说两双筷子还是往那盘里伸",
               mel="5 6 5|3 5 6|6--|0 2 5|5 3 5|6 3 6|5 3 6|5--|5 6 5|3 5 1'|1'--|0 2 5|5 3 5|6 3 6|5 2 2|1--", tie=(6, 18, 25, 37)),
    "sleep": G(kind="guitar", key="G", bpm=69, soft=.8, ch="G|Em|C|D|G|Em|C D|G", acc="b.3.2.3.", lyric="睡吧楼下的狗也睡了就剩我一个醒着唱",
               mel="5- 3-|5_ 6_ 5_ 2_ 2_ 5_ 3|0_ 6_ 5_ 3_ 5_ 6_ 3_ 3_|5-- 0|5- 3-|6_ 1'_ 6_ 3_ 3_ 6_ 5|0_ 6_ 5_ 3_ 5_ 5_ 2_ 2_|1---"),
    "sack": G(kind="guitar", key="G", bpm=92, ch="Em|Em|C|D|Em|Em|C D|Em", acc="B.x.B.x.", strum=1, lyric="一袋一百斤肩膀上那块皮比我先认了命",
              mel="6_ 6_ 5_ 3_ 6 0|1'_ 6_ 1'_ 1'_ 6_ 5_ 0|3_ 3_ 6_ 6_ 5_ 5_ 0|6,_ 1_ 2 3-|6_ 6_ 5_ 3_ 1' 0|1'_ 6_ 2'_ 1'_ 6_ 5_ 0|3_ 3_ 6_ 6_ 5_ 5_ 0|6,---", free=(3, 7)),
    "names": G(kind="guitar", key="D", bpm=78, ch="D|G|Bm|A|D|G|G A|D", acc="b.3232..", lyric="名字刻得那么矮如今得蹲下才跟自己碰得上面",
               mel="5_ 5_ 6_ 5_ 5_ 3_ 2|3_ 6_ 3_ 6_ 5-|0_ 5_ 6_ 6_ 3_ 6_ 5_ 6_|5---|5_ 5_ 1'_ 7_ 6_ 5_ 3|5_ 1'_ 6_ 1'_ 6-|0_ 5_ 6_ 6_ 3_ 6_ 5_ 3_|1---"),
    "tin": G(kind="guitar", key="C", capo=4, bpm=108, ch="C|F|Am|G|C|F|Am G|C", acc="b.3.b.2.", lyric="说好了谁也不许先挖我路过九回一回也没说",
             mel="5_ 3_ 3_ 5_ 3_ 5_ 3_ 6_|6- 0-|3_ 6_ 5_ 3_ 5 0|5_ 5_ 2_ 2_ 5-|5_ 3_ 3_ 5_ 3_ 5_ 3_ 1'_|1'- 0-|3_ 6_ 5_ 3_ 5 0|5_ 5_ 2_ 2_ 1-"),
    "pinky": G(kind="guitar", key="G", bpm=92, ch="G|C|Em|D|G|C|D|G", acc="b.32b.3.", lyric="十根手指头数它没力气偏偏是它答应的你",
               mel="3_ 5_ 3_ 2_ 3_ 2_ 5_ 5_|6_ 5 0_ 0-|1'_ 1'_ 6_ 1'_ 1'_ 6_ 5_ 3_|0_ 2_ 3_ 5_ 6-|3_ 5_ 3_ 2_ 3_ 2_ 5_ 6_|1'_ 6 0_ 0-|1'_ 1'_ 6_ 1'_ 7_ 6_ 5_ 2_|1---", free=(3, 7)),
    "paper": G(kind="guitar", key="G", bpm=132, ch="G|D|Em|C|G|D|Em|D G", acc="D.DU.UDU", strum=1, lyric="正面都是别人的题背面写的谁也别要答案",
               mel="5_ 5_ 1'_ 6_ 5_ 5_ 3_ 5_|5- 0-|6_ 6_ 3_ 3_ 0-|5_ 3_ 5_ 6_ 5_ 6_ 0|5_ 5_ 1'_ 6_ 5_ 5_ 3_ 7_|7- 0-|1'_ 1'_ 6_ 6_ 0-|5_ 3_ 5_ 7_ 2'_ 2'_ 1'", tie=(8, 27, 38)),
    "roof": G(kind="guitar", key="D", bpm=88, ch="D|G|Bm|A|G|D|G|A7sus4", acc="b.3.2...", lyric="话说到一半起风了后头半句你没问我没补",
              mel="5_ 1'_ 6_ 5_ 6_ 3_ 6_ 5_|5-- 0|6_ 5_ 6_ 5_ 0-|3_ 5_ 6 0-|3_ 5_ 3 0-|0 5_ 6_ 1'_ 2'_ 3'|3'_ 2'_ 6- 0|2---", tie=(8,), free=(5, 6, 7)),
    "wage": G(kind="guitar", key="G", bpm=112, swing=.2, ch="G|Em|C|D|G|Em|C D|G", acc="b3.3b3.3", lyric="头个月的钱买了双新鞋走回家才想起来没地方去",
              mel="5_ 6_ 5_ 5_ 5_ 2_ 2_ 5_|6_ 5 0_ 0-|3_ 5_ 1'_ 6_ 3_ 2_ 2|5_ 6_ 5_ 5_ 0-|5_ 6_ 5_ 5_ 5_ 2_ 3_ 6_|1'_ 7 0_ 0-|3_ 5_ 1'_ 6_ 3_ 3_ 2|2_ 3_ 1_ 1_ 0-"),
    "umbrella": G(kind="guitar", key="C", capo=4, bpm=100, ch="Cmaj7|Am7|Fmaj7|G|Cmaj7|Am7|Fmaj7 G|C6", acc="p.2p.2p2", lyric="借你的伞晴了三个月你也不还我也不说",
                  mel="6_ 3_ 3_ 2_ 0-|5_ 5_ 1'_ 6_ 5-|3_ 3_ 6_ 5_ 0-|3_ 2_ 5_ 6_ 5-|6_ 3_ 3_ 2_ 0-|5_ 5_ 1'_ 2'_ 1'-|3_ 3_ 6_ 5_ 0-|3_ 2_ 5_ 1'_ 1'-", tie=(17, 35)),
    "lamp": G(kind="guitar", key="D", bpm=80, ch="Dmaj7|Bm7|Gmaj7|A7sus4|Dmaj7|Bm7|Em7 A7|D6/9", acc="p..2.3..", lyric="加班回来窗户亮着上楼一看是早上忘了关",
              mel="6_ 6_ 5_ 5_ 0-|1'_ 6_ 6_ 5_ 0-|5_ 5_ 6_ 5_ 0-|6_ 3_ 3_ 5_ 3_ 6_ 0|6_ 6_ 5_ 5_ 0-|1'_ 6_ 2'_ 1'_ 0-|5_ 5_ 6_ 5_ 0-|5_ 2_ 2_ 3_ 2_ 1_ 0"),
    "stairs": G(kind="guitar", key="G", bpm=72, ch="G|Em|C|D|C|G|C D|G", acc="b.3.2.3.", lyric="慢慢下楼正好把每一家的饭都闻一遍",
                mel="1' 7 6 5|0_ 6_ 3_ 3_ 2_ 5_ 6_ 5_|5- 0-|6_ 5_ 5_ 6_ 5-|6 5 4 3|0_ 6_ 3_ 3_ 2_ 5_ 6_ 5_|5- 0-|3_ 2_ 2_ 1_ 1-", tie=(11, 27)),
    "scrap": G(kind="guitar", key="G", bpm=84, ch="G|Em|C|-", acc="b.3.2.3.", mel="3_ 5_ 6_ 5_ 3-|2_ 3_ 5_ 3_ 2-|3_ 5_ 6_ 1'_ 2'-|1'_ 6_ 5_ 0_ 0-"),
    "half": G(kind="guitar", key="D", bpm=84, ch="D|Bm|G|A|D|Bm|G A|D", acc="b.3232..", lyric="你写了上半句就睡了下半句我压在你枕头边",
              mel="3_ 2_ 2_ 6_ 5_ 5_ 6_ 5_|3-- 0|6'_ 6'_ 5'_ 3'_ 6'_ 5'_ 3'_ 2'_|2'_ 5' 0_ 0-|3_ 2_ 2_ 6_ 5_ 5_ 1'_ 7_|6-- 0|6'_ 6'_ 5'_ 3'_ 1''_ 6'_ 3'_ 2'_|2'_ 1'.--", down=True),
    "beat": G(kind="guitar", key="G", bpm=112, ch="G|C|Em|D|G|C|D|G", acc="b...b...", lyric="你总抢半拍我总慢半拍合到一块儿刚好一拍", echo=(.5, 28), tie=(38,),
              mel="3_ 2_ 2_ 5_ 6 0|0_ 3_ 2_ 6_ 5_ 6_ 0|5_ 6_ 5_ 6_ 5 0|6_ 3_ 5_ 6_ 0-|3_ 2_ 2_ 5_ 6 0|0_ 3_ 2_ 6_ 5_ 1'_ 0|5_ 6_ 5_ 7_ 6 0|6_ 3_ 5_ 1'_ 1'-"),
    "trash": G(kind="guitar", key="C", capo=4, bpm=132, swing=.25, ch="C|A7|Dm|G7|C|A7|Dm G7|C", acc="b2b3b2b3", lyric="你赢了二十年一回楼也没下过", free=(1, 3, 5, 7),
               mel="3_ 5_ 3_ 6_ 5 5|0_ 5_ #5_ 6_ 1' 0|6_ 5_ 5_ 2_ 5_ 6_ 3|0- 5_ 5_ 5|3_ 5_ 3_ 6_ 1' 1'|0_ 5_ #5_ 6_ 3' 0|6_ 5_ 5_ 2_ 5_ 6_ 7|1' 5 1 0"),
    "ahead": G(kind="guitar", key="D", bpm=76, ch="D|Em|Bm|A|G|D|Em A|D", acc="b.3.2.3.", lyric="你先走一步路口等等我别走太快我还得锁门",
               mel="3_ 6_ 3_ 5_ 5-|6_ 3_ 3_ 2_ 2-|5_ 3_ 6_ 6_ 0-|3_ 5_ 3_ 3_ 2-|3_ 1'_ 5_ 6_ 6-|1'_ 5_ 5_ 3_ 3-|5_ 3_ 6_ 6_ 0-|2_ 5_ 3_ 2_ 1-"),
    # ==== 钢琴 ====
    "lover": G(kind="piano", key="D", bpm=80, ch="-|-|-|-|D|Bm|G A|D", acc="roll", canon=(2, 14),
               mel="5 6_ 1'_ 2' 1'|6 5_ 3_ 5-|5 6_ 1'_ 3' 2'|1' 6_ 1'_ 2'-|3' 2'_ 1'_ 6 1'|5 6_ 1'_ 2'-|3'_ 5'_ 3'_ 2'_ 1' 6|1'---"),
    "hush": G(kind="piano", key="G", bpm=76, soft=.42, ch="G|Em|C|D|G|Em|C D|G", acc="tenth",
              mel="3_ 5_ 1' 7-|3_ 5_ 7 6-|6_ 1'_ 3' 2'-|5- 0-|3_ 5_ 1' 7-|3_ 5_ 2' 1'-|6_ 5_ 3_ 2_ 3 2|1---"),
    "tide": G(kind="piano", key="C", bpm=72, ch="Am|F|C|G|Am|F", acc="roll", ebb=.72, soft=.85,
              mel="3'_ 2'_ 1'_ 6_ 5_ 3_ 2_ 1_|3'_ 2'_ 1'_ 6_ 5_ 3_ 0|3'_ 2'_ 1'_ 6_ 0-|3'_ 2'_ 0 0-|3' 0 0-|0---"),
    "pigeon": G(kind="piano", key="G", bpm=150, beats=3, ch="G|Em|C|D|G|Em|C|D|-|G", acc="waltz",
                mel="3'_ 5'_ 6'_ 5'_ 3'_ 2'_|2'_ 3'_ 5'_ 3'_ 2'_ 1'_|3'_ 5'_ 6'_ 5'_ 3'_ 2'_|1'_ 2'_ 3'_ 5'_ 6'_ 5'_|3'_ 5'_ 6'_ 5'_ 3'_ 2'_|2'_ 3'_ 5'_ 6'_ 1''_ 6'_|5'_ 3'_ 2'_ 1'_ 2'_ 3'_|2'--|0--|1,--"),
    "snow": G(kind="piano", key="C", bpm=138, beats=3, ch="-|-|-|-|-|-|-|-|C|Am|F G|C", acc="waltz",
              mel="5' 3' 2'|1'--|3' 2' 6|5--|5 6 1'|2'--|3' 5' 3'|2'--|5' 3' 2'|1' 6 1'|2' 3' 2'|1'--"),
    "lastbus": G(kind="piano", key="C", bpm=112, ch="Am|F|C|G|Am|F|C G|Am", acc="rail",
                 mel="6_ 1'_ 3' 2'_ 1'_ 6|5_ 6_ 1'--|5_ 6_ 1' 2'_ 1'_ 5|2'-- 0|6_ 1'_ 3' 5'_ 3'_ 2'|1'_ 2'_ 1'--|5_ 6_ 1' 2' 3'|2'_ 1'_ 0 0-"),
    "chair": G(kind="piano", key="D", bpm=80, ch="D|Bm|G|A|G|Bm|Em A|D", acc="half", hush=(15, 31),
               mel="3 5 6 5|3- 2-|1 2 3 5|2-- 0|3 5 6 1'|7 6 5-|6 5 3 2|1-- 0"),
    "steps": G(kind="piano", key="C", bpm=132, beats=3, ch="C|F|G|-|C|Am|G|-|C|G|G C", acc="tenth",
               mel="1_ 2_ 3_ 2_ 3_ 4_|3_ 4_ 5_ 4_ 5_ 6_|5_ 6_ 7_ 6_ 7_ 1'_|0--|3_ 4_ 5_ 4_ 5_ 6_|5_ 6_ 7_ 6_ 7_ 1'_|7_ 1'_ 2'_ 1'_ 2'_ 3'_|0--|5_ 6_ 7_ 6_ 7_ 1'_|7_ 1'_ 2'_ 1'_ 2'_ 3'_|2'_ 3'_ 4'_ 5'_ 7'_ 1''_"),
    "sketch": G(kind="piano", key="C", bpm=88, ch="C|Am|F|-", acc="roll", mel="5 3'_ 2'_ 1' 6|5_ 6_ 1' 3-|5 3'_ 2'_ 1' 2'|3' 0 0-"),
    "onion": G(kind="piano", key="C", bpm=120, ch="C|Am|F|G|C|Am|F G|C", acc="stride", lyric="隔着门借根葱还的时候多了两头蒜谁也没提",
               mel="5_ 5_ 5_ 6_ 1'_ 1'_ 0|5_ 5_ 6_ 5_ 6_ 5_ 2_ 3_|6 0 0-|5_ 3_ 5_ 5_ 0-|5_ 5_ 5_ 6_ 1'_ 2'_ 0|5_ 5_ 6_ 5_ 1'_ 6_ 2_ 3_|6 0 0-|3_ 2_ 3_ 1_ 1-", tie=(38,)),
    "dodge": G(kind="piano", key="C", bpm=126, ch="C|Am|F|G|C|Am|F G|C", acc="stride", lyric="楼梯上碰见你往左我也往左让了三回没走成", hush=(12, 13, 14, 15), free=(3, 7),
               mel="5_ 6_ 5_ 5_ 5 0|3_ 2_ 2_ 3_ 2_ 2_ 1_ 0_|6_ 5_ 1'_ 6_ 5_ 3_ 5|0- 5,_ 5_ 0|5_ 1'_ 6_ 6_ 5 0|3'_ 2'_ 2'_ 3'_ 2'_ 2'_ 1'_ 0_|6_ 5_ 1'_ 6_ 5_ 2_ 5|1 0 1' 0"),
    "deaf": G(kind="piano", key="D", bpm=84, ch="D|G|Bm|A|D|G|Em A|D", acc="half", lyric="我说天凉了你说面汤了那就面汤吧趁热",
              mel="3_ 6_ 6_ 5_ 3 0|3_ 6_ 5_ 6_ 5 0|5_ 5_ 5_ 6_ 5 0|6 5--|3_ 1'_ 1'_ 6_ 5 0|3_ 1'_ 6_ 1'_ 6 0|5_ 5_ 5_ 6_ 3 0|2 1--"),
    # ==== 唱 ====
    "whose": G(kind="sing", key="D", bpm=84, mel="5_ 6_ 1' 1'_ 6_ 5|3_ 5_ 6- 0|5_ 6_ 1' 2'_ 3'_ 1'|2'-- 0|3' 2'_ 1'_ 6 5|3_ 5_ 1'- 0|6_ 5_ 3_ 2_ 3 2|1---"),
    # ==== 二胡 ====
    "unload": G(kind="huqin", key="D", bpm=80, slide=-3, mel="3_ 5_ 6 3_ 5_ 6|1'_ 6_ 5 6_ 5_ 3|3_ 5_ 6 3_ 5_ 1'|2'_ 1'_ 6--|3 5 6-|5 3 2-|1 2 3-|6,---"),
    "door": G(kind="huqin", key="D", bpm=80, bang=13, shift=(16, -1),
              mel="3 5_ 6_ 1'-|6_ 5_ 3 5-|6 1'_ 2'_ 3'-|2' 0 0-|6 1'_ 2'_ 1'-|6_ 5_ 3 2-|3_ 5_ 6 5_ 3_ 2|6,---"),
    "wed": G(kind="huqin", key="D", bpm=160, slide=-.6, mel="1'_ 1'_ 6_ 1'_ 5_ 6_ 5_ 3_|2_ 3_ 5_ 6_ 5-|1'_ 1'_ 6_ 1'_ 2'_ 3'_ 2'_ 1'_|6_ 1'_ 5_ 6_ 1'-|3'_ 3'_ 2'_ 3'_ 1'_ 2'_ 1'_ 6_|5_ 6_ 1'_ 2'_ 3'-|2'_ 3'_ 2'_ 1'_ 6_ 5_ 3_ 5_|6_ 5_ 6_ 2'_ 1'-|1'_ 1'_ 1' 1' 0"),
    "kite": G(kind="huqin", key="D", bpm=96, mel="1- 5-|1'---|2'_ 3'_ 2' 5'-|3'-- 0|0--- |1 5 3' 2'|5'---|1'---"),
    "sun": G(kind="huqin", key="D", bpm=88, mel="3- 5-|6-- 5|3 5 2-|5- 6-|5---|0---|5- 3-|2 3 1-"),
    "cabbage": G(kind="huqin", key="D", bpm=112, tumble=True, mel="1_ 1_ 2_ 1_ 2-|2_ 2_ 3_ 2_ 3-|3_ 3_ 5_ 3_ 5-|5_ 5_ 6_ 5_ 6-|6_ 6_ 1'_ 6_ 1'-|1'_ 2'_ 3'_ 2'_ 3'-|0- 5,-"),
    "horn": G(kind="huqin", key="D", bpm=92, ebb=.8, mel="5,---|0- 3 5|6_ 5_ 6_ 5_ 3-|5_ 3_ 5_ 3_ 2-|3_ 2_ 3_ 2_ 1-|2_ 1_ 2_ 1_ 6,-|5,---", horn=True),
    "bit": G(kind="huqin", key="D", bpm=88, mel="6_ 5_ 6 1' 6|5_ 3_ 5- 0|2_ 3_ 5 6_ 5_ 3|2- 0-"),
    "river": G(kind="huqin", key="D", bpm=84, lyric="河水记性好你扔过几块石头它都给你留着",
               mel="3 2_ 5_ 5_ 3 0_|3_ 6_ 5_ 3_ 6_ 5_ 5|1'_ 1'_ 3_ 3_ 5_ 5_ 0|5_ 6_ 5_ 3_ 2-|5 3_ 6_ 6_ 5 0_|3_ 1'_ 6_ 5_ 1'_ 6_ 5|2'_ 1'_ 3_ 2_ 3_ 2_ 0|1---", free=(3, 7)),
    "stone": G(kind="huqin", key="D", bpm=88, slide=-1.5, lyric="磨薄了三把刀磨刀石自己也弯了腰",
               mel="5_ 5_ 3_ 1'_ 3_ 6 0_|5_ 6_ 5_ 6_ 3 0|3_ 6_ 5_ 6_ 0-|6_ 5_ 6_ 5_ 3-|5_ 5_ 3_ 2'_ 5_ 1' 0_|5_ 1'_ 6_ 5_ 3 0|3_ 5_ 3_ 5_ 0-|6,---", free=(3, 7)),
}


def score(name):
    """简谱 → [(拍, 拍数, midi)]，和一共几小节。"""
    o = SONGS[name]
    beats, at, out = o.get("beats", 4), 0.0, []
    base = BASE[o["key"]] + o.get("capo", 0) - (12 if o.get("down") else 0)
    bars = o["mel"].split("|")
    for i, bar in enumerate(bars):
        t = 0.0
        for w in bar.split():
            sh, d, octs, short, dot, more = TOK.match(w).groups()
            du = {"": 1.0, "_": .5, "=": .25}[short] * (1.5 if dot else 1) + len(more)
            if d != "0":
                out.append((i * beats + t, du, base + MAJOR[int(d) - 1] + bool(sh) + 12 * (octs.count("'") - octs.count(","))))
            t += du
        if abs(t - beats) > 1e-6:
            raise ValueError("%s 第 %d 小节是 %g 拍" % (name, i + 1, t))
    return out, len(bars)


# ------------------------------------------------------------ 弹出来 ----

def _chords(o):
    """和弦行 → [(拍, 拍数, 名)]，- 是没人弹。变调夹在弹的时候再加。"""
    beats, out = o.get("beats", 4), []
    for i, bar in enumerate(o["ch"].split("|")):
        w = bar.split()
        out += [(i * beats + j * beats / len(w), beats / len(w), c) for j, c in enumerate(w) if c != "-"]
    return out


def _swing(o, b):
    """后半拍往后拖一点。"""
    return b + o.get("swing", 0) * .5 if abs(b % 1 - .5) < .01 else b


def _mel(o, name):
    m, bars = score(name)
    s = rng("made", name)
    top = max(x[2] for x in m)
    ebb = o.get("ebb", 1.0)
    out = []
    for b, d, n in m:
        v = .74 * (1.0 if b % 1 == 0 else .9) * (1.08 if n == top else 1) * (1 + .05 * s.normal()) * o.get("soft", 1.0) * ebb ** int(b // o.get("beats", 4))
        out.append((_swing(o, b), d, n + (o["shift"][1] if "shift" in o and b >= o["shift"][0] else 0), float(np.clip(v, .1, 1))))
    return out, bars


def _thumps(s, at, key, low=False):
    """指节敲在琴箱上。"""
    out = s.buf()
    for i, b in enumerate(at):
        g = rng("thump", key, i)
        n = n_of(.35)
        t = np.arange(n) / SR
        f = 98 if low else 176
        x = sum(a * np.sin(2 * np.pi * f * k * t) * np.exp(-t * r) for k, a, r in ((1, 1, 26), (2.32, .5, 44), (3.9, .22, 70))) + .35 * lp(g.standard_normal(n), 3200) * np.exp(-t * 180)
        s.add(out, s.t(b), st(x * (.9 + .2 * g.random())))
    return out


def guitar(s, o, name):
    mel, _ = _mel(o, name)
    ch, cap = _chords(o), o.get("capo", 0)
    up = lambda seq: [(_swing(o, b), d, m + cap, v, *r) for b, d, m, v, *r in seq]
    if o.get("strum"):
        a = strum(ch, o["acc"], .5 * o.get("soft", 1), seed=len(name))
    else:
        a = picking(ch, o["acc"], .42 * o.get("soft", 1), o.get("step", .5), ring=2.4)
    x = norm(wood(s, up(a), name + "a")) * (.62 if o.get("strum") else .7) + norm(wood(s, [(*q, 0, False) for q in mel], name + "m"))
    if "echo" in o:                                                          # 另一个人慢半拍跟着，到末一句才合到一块儿
        late, till = o["echo"]
        x = x + pan(norm(wood(s, [(b + (late if b < till else 0), d, m - 12, v * .8, 0, False) for b, d, m, v in mel], name + "e", take=1)), 0) * .5
    if "knock" in o:
        x = x + .9 * _thumps(s, o["knock"], name) / .5
    return x


def _left(o, name, ch):
    """钢琴左手。"""
    out, kind, v = [], o["acc"], .38 * o.get("soft", 1)
    ebb, beats = o.get("ebb", 1.0), o.get("beats", 4)
    for b, du, c in ch:
        fr = [m for _, m in band.fret(c)]
        low = 36 + (fr[0] - 36) % 12
        up = [m if m < 65 else m - 12 for m in fr[-3:]]
        w = v * ebb ** int(b // beats)
        third = next((m for m in sorted(12 + low + (x - low) % 12 for x in fr) if (m - low) % 12 in (3, 4)), low + 19)
        if kind == "roll":
            seq = [low, low + 7, low + 12, third + (0 if third > low + 12 else 12), low + 19, third, low + 12, low + 7]
            n = {1.0: 8, .72: max(1, 8 - 2 * int(b // beats))}.get(ebb, 8)                    # 退潮：左手也一遍比一遍少
            out += [(b + i * .5, 1.8, m, w * (1.15 if i == 0 else .85)) for i, m in enumerate(seq[:min(n, int(du * 2))])]
        elif kind == "tenth":
            out += [(b, du, low, w * 1.1), (b + (1 if du > 1.5 else .5), du - .5, low + 7, w * .8)] + ([(b + 2, du - 2, third, w * .8)] if du > 2 else [])
        elif kind == "waltz":
            out += [(b, min(du, 3), low, w * 1.15)] + [(b + k, .8, m, w * .7) for k in (1, 2) if k < du for m in up]
        elif kind == "rail":                                                                # 咣当咣当，咣当咣当
            out += [(b + k + j, .3 if j else .2, m, w * (1.1 if j else .7)) for k in range(int(du)) for j, m in ((0, low + (12 if k % 2 else 0)), (.25, low + 7))]
        elif kind == "half":
            out += [(b, du, low, w * 1.1)] + [(b + 1 + .02 * i, max(.9, du - 1.1), m, w * .75) for i, m in enumerate(up)]
        else:                                                                               # 左右跳
            out += [(b + k, .45, low if k % 4 == 0 else low - 5 if low > 43 else low + 7, w * 1.1) for k in range(0, int(du), 2)] + [(b + k, .35, m, w * .8) for k in range(1, int(du), 2) for m in up]
    dead = o.get("hush", ())
    return [(b, min([d] + [q - b for q in dead if q > b]), m, v) for b, d, m, v in out if not any(q <= b < q + 1 for q in dead)]


def piano(s, o, name):
    mel, _ = _mel(o, name)
    mel = [(b, d * 1.05, m, v * (.92 if m > 83 else 1)) for b, d, m, v in mel]
    q = mel + _left(o, name, _chords(o))
    if "canon" in o:                                                         # 左手弹一样的，差半小节；末四小节两只手才走到一块儿
        late, till = o["canon"]
        q += [(b + late, d, m - 24 if m > 74 else m - 12, v * .8) for b, d, m, v in mel if b < till]
        q += [(b, d, m - 12, v * .7) for b, d, m, v in mel if b >= till + 2]
    if name == "dodge":                                                       # 又撞上了
        q += [(13, .3, 48, .5), (13, .3, 49, .45)]
    N = [(t, d + .12, m, v) for t, d, m, v, *_ in s.notes(sorted(q), name)]
    return font(N, s.n, 0, 0)


def huqin(s, o, name):
    mel, _ = _mel(o, name)
    sl, seq = o.get("slide", -1.2), []
    for i, (b, d, m, v) in enumerate(mel):
        if d >= 2 and name not in ("horn", "sun", "stone"):
            seq.append((b - .12, .12, m + 2, v * .7, 0.0))
        seq.append((b, d * 1.02, m, v, sl if d > .5 and i % 2 == 0 else -.3))
    if o.get("tumble"):                                                      # 最顶上那棵滚下来：一条滑音到底
        a = next(m for b, d, m, v in mel if b >= 20 and d >= 2)
        z = mel[-1][2]
        k = a - z
        seq += [(24 + 1.9 * (1 - (1 - i / k) ** .7), .16, a - i, .7 * (1 - .4 * i / k), -1.0) for i in range(k)]
        seq.sort()
    if o.get("horn"):                                                        # 汽笛：五度一起拉，慢慢推上去
        b, d, m, v = mel[0]
        seq += [(b + .05, d, m + 7, v * .8, -.5)]
    r = {round(x[0], 3): x[4] for x in seq}
    N = [(a, d, m, v, r.get(round(q[0], 3), 0.0)) for (a, d, m, v, *_), q in zip(s.notes([z[:4] for z in seq], name, leg=1.02), seq)]
    x = _erhu(N, s.n, name, .05)
    if "bang" in o:                                                          # 哐
        n = n_of(1.2)
        t = np.arange(n) / SR
        g = rng("bang", name)
        z = (lp(g.standard_normal(n), 900) * np.exp(-t * 16) * 2.2 + sum(np.sin(2 * np.pi * f * t) * np.exp(-t * k) * a for f, k, a in ((62, 9, 1.4), (118, 14, .9), (247, 22, .5))))
        y = s.buf()
        s.add(y, s.t(o["bang"]), st(z))
        x = norm(x) + 1.3 * norm_peak(y)
    return x


def norm_peak(x):
    return x / (np.abs(x).max() + 1e-9)


def sung(s, o, name, man):
    mel, _ = _mel(o, name)
    N = s.notes([(b, d, m - (12 if man else 0), v) for b, d, m, v in mel], name, leg=.96)
    y = voice.sing(N, s.n, ("u", "u", "a", "o"), ("made", name, man), man, scoop=.8, vib=(5.3, 26, .35), breath=1.1)
    return peak(hp(st(y), 90), 3000, .8, 2)


def render(name):
    man, key = name.endswith("_m"), re.sub("_[fm]$", "", name)
    o = SONGS[key]
    _, bars = score(key)
    s = Song(o["bpm"], bars, tail=3, beats=o.get("beats", 4), name="made_" + name, human=.005)
    x = sung(s, o, key, man) if o["kind"] == "sing" else {"guitar": guitar, "piano": piano, "huqin": huqin}[o["kind"]](s, o, key)
    y = verb(norm(x) if key != "door" else x, *((1.6, .24) if o["kind"] == "huqin" else (.9, .16)))
    end = max(b + d for b, d, _ in score(key)[0])                            # 末一个音响完就收，不留一长截空的
    n = min(len(y), n_of(s.t(end) + 1.6))
    y = y[:n].copy()
    y[-n_of(1.3):] *= np.linspace(1, 0, n_of(1.3))[:, None] ** 1.5
    y = y.mean(1)                                                             # 一个人在那儿弹，单声道就够，摆在哪儿由游戏管
    y = comp(st(y) * db(-20 - loud(y)), -22, 2, .01, .15)
    want = -19 if key not in ("hush", "tide") else -24                       # 别吵醒的那支、退潮的那支，本来就该轻
    return limit(y * db(want - loud(y)), -3)


NAMES = [n for k, o in SONGS.items() for n in ((k + "_f", k + "_m") if o["kind"] == "sing" else (k,))]


# ------------------------------------------------------------ 查谱子 ----

def tones(key):
    """相邻两个字的声调往哪儿走，和旋律拧着的有几成。国语歌一般两成五（Kirby 2023），粤语歌只有半成。"""
    from pypinyin import Style, lazy_pinyin
    o = SONGS[key]
    t = [int(x[-1]) if x[-1].isdigit() else 5 for x in lazy_pinyin(o["lyric"], style=Style.TONE3, neutral_tone_with_five=True, tone_sandhi=True)]
    on, off = {1: 5, 2: 3, 3: 2, 4: 5}, {1: 5, 2: 5, 3: 1, 4: 2}
    lev = []
    for x in t:
        lev.append((lev[-1][1] if lev else 3,) * 2 if x == 5 else (on[x], off[x]))
    m = [n for b, _, n in score(key)[0] if not any(int(b // o.get("beats", 4)) == f for f in o.get("free", ()))]
    for i in sorted(o.get("tie", ()), reverse=True):                          # 一个字拖两个音
        del m[i]
    if len(m) == 2 * len(t):                                                 # 一句词唱两遍
        lev, t = lev * 2, t * 2
    if len(m) != len(t):
        return "%d 个字 %d 个音" % (len(t), len(m)), None
    mid = [(a + b) / 2 for a, b in lev]
    d = [(np.sign(round(y - x)), np.sign(q - p)) for x, y, p, q in zip(mid, mid[1:], m, m[1:])]
    bad = [i for i, (a, b) in enumerate(d) if a * b < 0]
    return "", (len(bad) / len(d), "".join((o["lyric"] * 2)[i:i + 2] + " " for i in bad))


def check():
    worst = 0
    for k, o in SONGS.items():
        m, bars = score(k)
        assert len(o["ch"].split("|")) == bars if "ch" in o else True, k
        for c in _chords(o) if "ch" in o else ():
            band.fret(c[2])
        lo, hi = min(x[2] for x in m), max(x[2] for x in m)
        sec = max(b + d for b, d, _ in m) * 60 / o["bpm"]
        say = ""
        if o.get("lyric"):
            err, r = tones(k)
            say = err or "拧着 %2.0f%%  %s" % (r[0] * 100, r[1])
        print("%-9s %4.1f 秒 %2d 个音 %d~%d %s" % (k, sec, len(m), lo, hi, say))


def save(want, how, pre):
    """一首一个文件，单声道，记进 manifest.json。"""
    import json
    from multiprocessing import Pool

    from tongsui_audio.dsp import lufs, peak_db, write_ogg
    out = Path(__file__).resolve().parents[3] / "client" / "audio"
    with Pool(4) as p:
        got = p.map(how, want, chunksize=1)
    man = json.loads((out / "manifest.json").read_text())
    for nm, y in zip(want, got):
        rel, y = "sfx/%s%s.ogg" % (pre, nm), y.mean(1)
        write_ogg(out / rel, y, 0.0)
        man["files"][rel] = dict(seconds=round(len(y) / SR, 3), lufs=round(lufs(y), 1), peak=round(peak_db(y), 1), loop=False, bytes=(out / rel).stat().st_size)
        print(rel, man["files"][rel])
    man["files"] = dict(sorted(man["files"].items()))
    (out / "manifest.json").write_text(json.dumps(man, ensure_ascii=False, indent=1) + "\n")


if __name__ == "__main__":
    import sys

    if "--check" in sys.argv:
        check()
        sys.exit()
    save([n for n in NAMES if not sys.argv[1:] or n in sys.argv[1:] or n[:-2] in sys.argv[1:]], render, "made_")
