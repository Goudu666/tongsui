"""谁梳什么头、穿什么、什么颜色（半写实那一版）。发型在 groom.py，裁剪在 wardrobe.py。

shade 是头发着色器的五个颜色；pal 是衣服每一格的颜色；weave 是每一格的料子（figure3d.gd 的 WEAVES 里的名字）。
"""
from functools import partial

import groom as G
import seasons as Y
import wardrobe as W

INK = dict(base="#262329", root="#131118", tip="#37333A", glow="#4A4450", shine="#8C919E")      # 小满：黑里透一点青
BROWN = dict(base="#4A2A24", root="#25151A", tip="#683C2D", glow="#8A4B39", shine="#DDBBA8")    # 阿蘅：深栗，比二十来岁深一档

# 今晚重做的两位（12-22 夜）：发色亮一档，梢头暖，天使环才看得见
INK2 = dict(base="#34333F", root="#191822", tip="#4B4B5E", glow="#5A5C78", shine="#B9C2D6")
CHESTNUT = dict(base="#573129", root="#2C1719", tip="#74432F", glow="#94503C", shine="#EBCDBB", scalp="#C22B45")  # scalp 这格借给发卡

LOOKS = {
    "mei_young": dict(hair=G.girl_lob, fit=.929, wear=W.girl_new, shade=CHESTNUT, side=4096,
                      pal=dict(top="#93304A", trim="#8A2A43", inner="#F1EADB", bottom="#3B3F52", extra="#D8CDB6", extra2="#A8324A", metal="#C9A45C", ink="#1E1A20", shoes="#4A2E26", sole="#1F181A", socks="#26222B", stripe="#D4263C"),
                      weave=dict(top="wool", trim="wool", inner="knit", bottom="check", shoes="leather", metal="leather", stripe="leather")),
    "qing_young": dict(hair=G.boy_tousled, fit=.922, wear=W.boy_new, shade=INK2, side=4096,
                       pal=dict(top="#566E8E", trim="#516885", accent="#6A8A82", inner="#F0EADC", bottom="#574A42", extra="#7A6A60", metal="#B98A56", ink="#26262C", paper="#F1ECE0", stripe="#B8303E", leather="#4A4146", shoes="#EDE8DC", sole="#F1ECE0"),
                       weave=dict(top="denim", trim="denim", accent="knit", bottom="cord", extra="cord", metal="leather", leather="leather", ink="plain")),
    "mei_middle": dict(collar=(1.36, .80, .97), hair=partial(G.low_chignon, seed=5), fit=.910, side=4096, wear=W.girl_middle, shade=dict(base="#402523", root="#201318", tip="#59342B", glow="#784236", shine="#CDAF9E"),
                       pal=dict(stripe="#B8303E", top="#BC9566", trim="#AD875A", leather="#54342A", metal="#C9A45C", accent="#A8324A", bottom="#35313C", shoes="#3A2226", socks="#3A2C30", sole="#1C1719"),
                       weave=dict(stripe="leather", top="wool", trim="wool", leather="leather", metal="leather", accent="knit", shoes="leather")),
    "qing_middle": dict(hair=partial(G.swept_side, seed=7, long=1.45), fit=.908, side=4096, wear=W.boy_middle, shade=dict(base="#303039", root="#17161F", tip="#474754", glow="#5A5B70", shine="#B4BBCA"),
                        pal=dict(top="#5C4030", trim="#543A2C", accent="#5E7C70", inner="#E6E0D2", bottom="#494650", metal="#A89C86", shoes="#2E2220", socks="#3A3840", sole="#191415"),
                        weave=dict(top="leather", trim="leather", accent="knit", bottom="wool", shoes="leather")),
    "mei_old": dict(hair=partial(G.swept_bun, seed=8, low=-.02, size=.54, front=44, soft=True), fit=.927, side=4096, wear=W.girl_old, shade=dict(base="#A9A5A6", root="#716C70", tip="#C6C2C1", glow="#D6D0CC", shine="#F2F0EE"),
                    pal=dict(stripe="#B8303E", top="#9A3145", trim="#2E2730", inner="#EFE8DA", bottom="#38353F", shoes="#232026", sole="#E4DDCE"), weave=dict(top="floral", stripe="leather", shoes="wool")),
    "qing_old": dict(hair=partial(G.swept_side, seed=12, front=45, long=.90, loose=.35), fit=.907, side=4096, wear=W.boy_old, shade=dict(base="#8E8B8E", root="#7A767B", tip="#B4B0B0", glow="#C4BFBC", shine="#ECEAE8"),
                     pal=dict(top="#46506A", trim="#434C65", accent="#4E8A7E", inner="#E9E2D2", bottom="#3B3A42", shoes="#232026", sole="#E4DDCE"),
                     weave=dict(top="wool", trim="wool", accent="knit", bottom="wool", shoes="wool")),
    "mei_teen": dict(hair=G.girl_high, fit=.979, side=4096, wear=W.girl_teen, shade=BROWN, legs=(1.3, 1.2),
                     pal=dict(top="#333A57", inner="#F2EDE0", accent="#B8304A", bottom="#2E3450", shoes="#2A2226", sole="#1C1719", socks="#262A40"), weave=dict(top="knit", bottom="wool", shoes="leather")),
    "qing_teen": dict(hair=partial(G.boy_tousled, seed=9, cut=G.trim(.94, .86, .88), nape=.92, tuft_=.80), fit=.954, side=4096, wear=W.boy_teen, shade=INK2,
                      pal=dict(top="#333A57", trim="#2B314B", inner="#EFE9DC", paper="#EDE7DA", accent="#3E9486", bottom="#333A57", metal="#A8A49A", shoes="#E4DFD2", sole="#EFEBE2"), weave=dict(top="plain", bottom="plain")),
    "mei_childhood": dict(hair=G.girl_pigtails, fit=.943, side=4096, wear=W.girl_childhood, shade=BROWN, legs=(.40, 1.06), child=True,
                          pal=dict(top="#B4324A", bottom="#B4324A", inner="#F2EDE0", accent="#C23A50", shoes="#7E2234", sole="#2A1A20", socks="#EFE9DC"), weave=dict(top="wool", bottom="wool", shoes="leather")),
    "qing_childhood": dict(hair=partial(G.boy_tousled, seed=5, cut=G.trim(.86, .78, .84), nape=.84, tuft_=.90), fit=.922, side=4096, wear=W.boy_childhood, shade=INK2, legs=(.50, 1.2), child=True,
                           pal=dict(top="#EFE9DC", stripe="#3E8E80", accent="#3E8E80", bottom="#39415E", shoes="#E4DFD2", sole="#EFEBE2", socks="#EFE9DC", extra="#69724F", extra2="#7A5A3E", inner="#C24A44", metal="#C9A45C"), weave=dict(bottom="denim")),
    # 换季的：of 是谁的身子，头发也用那个人的，只出衣服。名字是 <人>_<季节>，figure3d.gd 照名字找
    "mei_young_summer": dict(of="mei_young", tex=1280, fit=.929, wear=Y.girl_young_summer, side=4096, legs=(.26, 1.36),
                             pal=dict(top="#F6EEDF", bottom="#F6EEDF", inner="#FDF9F0", accent="#A8324A", extra="#7E9A78", extra2="#B8425A", stripe="#D4263C", metal="#C9A45C", shoes="#8A2A3E", sole="#2A1A20", socks="#F4EEE1"),
                             weave=dict(top="print", bottom="print", shoes="leather", metal="leather", stripe="leather")),
    "qing_young_summer": dict(of="qing_young", tex=1280, fit=.922, wear=Y.boy_young_summer, side=4096,
                              pal=dict(top="#8DB7AD", trim="#6F9C92", extra2="#E6EEE6", inner="#F6F2E8", bottom="#73859E", extra="#B4C0CC", paper="#F1ECE0", metal="#B98A56", ink="#26262C", leather="#4A4146", stripe="#B8303E", shoes="#EDE8DC", sole="#F1ECE0"),
                              weave=dict(top="pin", bottom="denim", extra="denim", metal="leather", leather="leather")),
    "mei_middle_summer": dict(of="mei_middle", tex=1280, fit=.910, wear=Y.girl_middle_summer, side=4096, legs=(.12, 1.00),
                              pal=dict(inner="#F3ECDD", bottom="#46516E", accent="#B03850", leather="#6A4432", metal="#C9A45C", stripe="#B8303E", shoes="#5A3630", sole="#1C1719", socks="#E8C9B4"),
                              weave=dict(leather="leather", metal="leather", stripe="leather", shoes="leather")),
    "qing_middle_summer": dict(of="qing_middle", tex=1280, fit=.908, wear=Y.boy_middle_summer, side=4096,
                               pal=dict(top="#DCE4E2", trim="#DCE4E2", extra2="#7FA39C", inner="#F0EBDF", accent="#2F5E58", bottom="#4B4A55", metal="#C9B27A", paper="#F1ECE0", shoes="#2E2220", socks="#3A3840", sole="#191415"),
                               weave=dict(top="pin", trim="pin", bottom="wool", metal="leather", shoes="leather")),
    "mei_old_summer": dict(of="mei_old", tex=1280, fit=.927, wear=Y.girl_old_summer, side=4096,
                           pal=dict(stripe="#B8303E", top="#E9DED2", trim="#9A3145", inner="#EFE8DA", extra="#8A9A84", extra2="#B0596A", bottom="#5A5662", shoes="#232026", sole="#E4DDCE"), weave=dict(top="print", stripe="leather", shoes="wool")),
    "qing_old_summer": dict(of="qing_old", tex=1280, fit=.907, wear=Y.boy_old_summer, side=4096,
                            pal=dict(top="#D5E0DC", trim="#C6D4CF", accent="#4E8A7E", inner="#F0EBDF", bottom="#77767C", shoes="#232026", sole="#E4DDCE"), weave=dict(bottom="wool", shoes="wool")),
    "mei_young_winter": dict(of="mei_young", tex=1280, fit=.929, wear=Y.girl_young_winter, side=4096,
                             pal=dict(top="#DCCDB2", trim="#CFBE9F", inner="#EFE8DA", accent="#A8283E", leather="#6B4430", metal="#8A5C36", bottom="#3B3F52", extra="#D8CDB6", extra2="#A8324A", ink="#1E1A20", shoes="#4A2E26", sole="#1F181A", socks="#26222B", stripe="#D4263C"),
                             weave=dict(top="wool", trim="wool", inner="knit", accent="knit", bottom="check", shoes="leather", leather="leather", metal="leather", stripe="leather")),
    "qing_young_winter": dict(of="qing_young", tex=1280, fit=.922, wear=Y.boy_young_winter, side=4096,
                              pal=dict(top="#41616A", trim="#2C3F48", inner="#B9B4AA", bottom="#3C4456", extra="#7C8798", metal="#C9C2B0", ink="#26262C", paper="#F1ECE0", stripe="#B8303E", leather="#4A4146", shoes="#EDE8DC", sole="#F1ECE0"),
                              weave=dict(inner="knit", trim="knit", bottom="denim", extra="denim", metal="leather", leather="leather")),
    "mei_middle_winter": dict(of="mei_middle", tex=1280, fit=.910, wear=Y.girl_middle_winter, side=4096,
                              pal=dict(top="#7A2C40", trim="#5E2434", inner="#CFC2AE", accent="#E9DFCB", extra="#B79A78", metal="#C9A45C", stripe="#B8303E", bottom="#35313C", shoes="#3A2226", socks="#3A2C30", sole="#1C1719"),
                              weave=dict(accent="knit", inner="knit", trim="knit", metal="leather", stripe="leather", shoes="leather")),
    "qing_middle_winter": dict(of="qing_middle", tex=1280, fit=.908, wear=Y.boy_middle_winter, side=4096,
                               pal=dict(top="#474852", trim="#3F404A", inner="#C9C2B4", accent="#5E9088", metal="#2A2830", bottom="#38373F", shoes="#2E2220", socks="#3A3840", sole="#191415"),
                               weave=dict(top="wool", trim="wool", accent="knit", inner="knit", bottom="wool", metal="leather", shoes="leather")),
    "mei_childhood_winter": dict(of="mei_childhood", tex=1280, fit=.943, wear=Y.girl_childhood_winter, side=4096, child=True,
                                 pal=dict(top="#B4324A", trim="#8E2238", inner="#F2EDE0", accent="#C23A50", paper="#F4EEE1", extra="#E8DCC2", bottom="#39415E", shoes="#7E2234", sole="#2A1A20", socks="#EFE9DC"),
                                 weave=dict(extra="knit", bottom="cord", shoes="leather")),
    "qing_childhood_winter": dict(of="qing_childhood", tex=1280, fit=.922, wear=Y.boy_childhood_winter, side=4096, child=True,
                                  pal=dict(top="#69724F", trim="#5C6546", leather="#7A5A3E", accent="#3E8E80", inner="#EFE9DC", metal="#B98A46", bottom="#39415E", stripe="#3E8E80", shoes="#E4DFD2", sole="#EFEBE2", socks="#EFE9DC", paper="#F1ECE0"),
                                  weave=dict(top="cord", trim="cord", accent="knit", bottom="cord", metal="leather")),
    "mei_childhood_autumn": dict(of="mei_childhood", tex=1280, fit=.943, wear=Y.girl_childhood_autumn, side=4096, child=True,
                                 pal=dict(top="#E2BE7C", trim="#D6AE68", inner="#F6F0E2", accent="#C23A50", bottom="#8E3246", shoes="#7E2234", sole="#2A1A20", socks="#EFE9DC"),
                                 weave=dict(top="knit", trim="knit", bottom="cord", shoes="leather")),
    "qing_childhood_autumn": dict(of="qing_childhood", tex=1280, fit=.922, wear=Y.boy_childhood_autumn, side=4096, child=True,
                                  pal=dict(top="#5C948A", trim="#39415E", inner="#EFE9DC", metal="#C9C2B0", bottom="#7A6650", stripe="#3E8E80", shoes="#E4DFD2", sole="#EFEBE2", socks="#EFE9DC", paper="#F1ECE0"),
                                  weave=dict(trim="knit", bottom="cord")),
    # 街坊：一人一块认得住的颜色，隔半条街也分得清；大红和青绿是两个主角的记号，街坊不用
    "folk_man": dict(hair=partial(G.boy_tousled, seed=17, cut=G.trim(.80, .66, .74), bend=G.parted(-24, 36, .16), nape=.76, rise=-24, tuft_=0), fit=.887, wear=W.boy_middle, glasses=dict(), shade=INK,
                     pal=dict(top="#52688A", trim="#415372", accent="#B98C48", inner="#EFE8DA", bottom="#56504E", metal="#8C887E", shoes="#2A2428", sole="#1C1719"), weave=dict(top="wool", trim="wool", accent="knit", shoes="leather")),
    "folk_worker": dict(hair=partial(G.buzz, seed=23, capped=True), cap=dict(), fit=.887, wear=partial(W.boy_old, wrap=False), shade=INK,
                        pal=dict(top="#587A9E", trim="#4A6788", inner="#EFE8DA", bottom="#3A4A66", shoes="#66704A", sole="#C9C2B0"), weave=dict(top="denim", trim="denim", bottom="denim")),
    "folk_uncle": dict(hair=partial(G.bald, seed=29), fit=.918, wear=W.boy_middle, shade=dict(base="#6E6B6E", root="#454247", tip="#8E8A8C", glow="#9A9594", shine="#D0CDCC"),
                       pal=dict(top="#7E8468", trim="#6A7056", accent="#F3EEE3", inner="#F3EEE3", bottom="#4A4C58", metal="#8C887E", shoes="#4A3A30", sole="#1C1719"), weave=dict(accent="knit", bottom="wool", shoes="leather")),
    "folk_grandpa": dict(hair=partial(G.bald, seed=8, over=0, beard=.62, thick_=.13), fit=.885, wear=W.cardigan, glasses=dict(slot="metal", square=2.2, tall=.0205, wire=.0011, drop=.006), shade=dict(base="#B8B5B6", root="#7A767A", tip="#D2CFCD", glow="#DAD5D0", shine="#F6F4F2"),
                         pal=dict(top="#A98255", trim="#8A6842", inner="#EFE8DA", bottom="#494A5A", shoes="#232026", sole="#E4DDCE"), weave=dict(top="knit", trim="knit", bottom="wool", shoes="wool")),
    "folk_woman": dict(hair=partial(G.curtain_tail, seed=15), fit=.888, wear=partial(W.girl_childhood, straps=False, bows=False, skirt_="bottom", neck_=.038), shade=dict(base="#33262A", root="#1A1216", tip="#4A3A3C", glow="#5E4A48", shine="#A0989A"), legs=(.22, 1.2),
                       pal=dict(inner="#E2C480", bottom="#4C4A74", shoes="#3A2C2C", sole="#1C1719", socks="#C9B8A6"), weave=dict(inner="check", bottom="wool", shoes="leather")),
    "folk_aunt": dict(hair=partial(G.perm, seed=12), fit=.877, wear=W.aunt, shade=dict(base="#4A2F28", root="#2A1A18", tip="#64423A", glow="#6A4438", shine="#8A6A5C"),
                      pal=dict(top="#9371A0", trim="#7A598A", inner="#EFE8DA", extra="#7C9668", bottom="#3E3B48", shoes="#26222A", sole="#E4DDCE"), weave=dict(top="floral", extra="check", bottom="wool", shoes="wool")),
    "folk_granny": dict(hair=partial(G.swept_bun, seed=14), fit=.897, wear=W.granny, shade=dict(base="#A29EA0", root="#6A666A", tip="#BEBABA", glow="#CCC7C3", shine="#EEECEA"),
                        pal=dict(top="#6F4F70", trim="#2E2232", inner="#9FB6CE", bottom="#34323C", shoes="#232026", sole="#E4DDCE"), weave=dict(inner="floral", shoes="wool")),
    "folk_boy": dict(hair=partial(G.bowl, seed=31), fit=.930, wear=partial(W.boy_childhood, bag=False), shade=INK, legs=(.50, 1.2), child=True,
                     pal=dict(top="#EDBB67", stripe="#9A5E22", accent="#9A5E22", bottom="#4C6A92", shoes="#6A5A50", sole="#E9E2D2", socks="#E9E2D2"), weave=dict(bottom="denim")),
    "folk_girl": dict(hair=partial(G.two_buns, seed=33), fit=.943, wear=W.girl_childhood, shade=dict(base="#33262A", root="#1A1216", tip="#4A3A3C", glow="#5E4A48", shine="#A0989A"), legs=(.40, 1.06), child=True,
                      pal=dict(top="#6E91B8", bottom="#6E91B8", inner="#F3E9D2", accent="#89AACC", shoes="#4A3436", sole="#1C1719", socks="#E9E2D2"), weave=dict(top="wool", bottom="wool", shoes="leather")),
    # 街坊换季：只做平常那身不合时令的。贴图小一号；上衣、裤子的颜色进游戏还要按人换（stage3d.gd 的 FOLK_LOOK）
    "folk_man_summer": dict(of="folk_man", tex=768, fit=.887, wear=Y.boy_middle_summer, glasses=dict(), side=2048,
                            pal=dict(top="#D9DDDC", trim="#D9DDDC", extra2="#8F9AA6", inner="#EDE8DC", accent="#3B4048", bottom="#3B3C46", metal="#8C887E", paper="#E9E3D6", shoes="#2A2428", socks="#3A3840", sole="#1C1719"),
                            weave=dict(top="pin", trim="pin", bottom="wool", metal="leather", shoes="leather")),
    "folk_worker_summer": dict(of="folk_worker", cap=dict(), tex=768, fit=.887, wear=Y.boy_old_summer, side=2048,
                               pal=dict(top="#A9B8C6", trim="#94A5B6", accent="#4A5666", inner="#EDE8DC", bottom="#3C4A60", shoes="#5C6448", sole="#C9C2B0"), weave=dict(bottom="denim")),
    "folk_uncle_summer": dict(of="folk_uncle", tex=768, fit=.918, wear=partial(W.boy_childhood, bag=False, stripes=False, sock_=.30, neck_=.050, arm_=1.5), legs=(.22, 1.2), side=2048,
                              pal=dict(top="#F3EEE3", accent="#F3EEE3", bottom="#617452", shoes="#4A3A30", sole="#D8D0C0", socks="#8C887E"), weave=dict(bottom="wool")),
    "folk_grandpa_summer": dict(of="folk_grandpa", tex=768, fit=.885, wear=Y.boy_old_summer, side=2048, glasses=dict(slot="metal", square=2.2, tall=.0205, wire=.0011, drop=.006),
                                pal=dict(top="#E4DECF", trim="#D5CDBB", accent="#7A6E5A", inner="#F0EBDF", bottom="#5B5C64", shoes="#232026", sole="#E4DDCE"), weave=dict(bottom="wool", shoes="wool")),
    "folk_aunt_summer": dict(of="folk_aunt", tex=768, fit=.877, wear=Y.aunt_summer, side=2048,
                             pal=dict(top="#DDD3DC", trim="#C9BBC9", inner="#EDE8DC", extra="#8A9A84", extra2="#8A6A94", paper="#F1ECE0", bottom="#3E3B48", shoes="#26222A", sole="#E4DDCE"), weave=dict(top="print", trim="print", bottom="wool", shoes="wool")),
    "folk_granny_summer": dict(of="folk_granny", tex=768, fit=.897, wear=Y.granny_summer, side=2048,
                               pal=dict(top="#D3D6D8", trim="#4A5262", inner="#EFE8DA", extra="#7C8A96", extra2="#5E6E86", bottom="#4A4852", shoes="#232026", sole="#E4DDCE"), weave=dict(top="print", shoes="wool")),
    "folk_woman_winter": dict(of="folk_woman", tex=768, fit=.888, wear=partial(Y.girl_middle_winter, stick=False), side=2048,
                              pal=dict(top="#8C7A68", trim="#6E5E50", inner="#CFC2AE", accent="#D8CFC0", extra="#B7A48C", metal="#A89A7C", bottom="#35313C", shoes="#3A2C2C", socks="#3A2C30", sole="#1C1719"),
                              weave=dict(accent="knit", inner="knit", trim="knit", metal="leather", shoes="leather")),
    "folk_boy_winter": dict(of="folk_boy", tex=768, fit=.930, wear=Y.boy_childhood_winter, side=2048, child=True,
                            pal=dict(top="#5E6E84", trim="#50607A", leather="#6E5A44", accent="#B0843E", inner="#EFE9DC", metal="#8C7A54", bottom="#3E424E", stripe="#8E6E38", shoes="#6A5A50", sole="#E9E2D2", socks="#E9E2D2", paper="#E9E2D2"),
                            weave=dict(top="cord", trim="cord", accent="knit", bottom="cord", metal="leather")),
    "folk_girl_winter": dict(of="folk_girl", tex=768, fit=.943, wear=Y.girl_childhood_winter, side=2048, child=True,
                             pal=dict(top="#B98A5E", trim="#8E6844", inner="#F2EDE0", accent="#8496A6", paper="#EFE8DA", extra="#DCD2BC", bottom="#4A4E5E", shoes="#4A3436", sole="#1C1719", socks="#E9E2D2"),
                             weave=dict(extra="knit", bottom="cord", shoes="leather")),
}

# 长裤往裤脚收（膝盖几成、裤脚几成，见 taper.py）。青年两人的裤子自己卷了边、开了阔腿，不收；裙子、短裤会自己跳过
for _n, _l in LOOKS.items():
    if _n.startswith("folk_") and not _l.get("child") or _n.split("_")[1] in ("middle", "old") or _n == "qing_teen":
        _l["taper"] = (.87, .74)

MEN = {"folk_man", "folk_worker", "folk_uncle", "folk_grandpa", "folk_boy"}
