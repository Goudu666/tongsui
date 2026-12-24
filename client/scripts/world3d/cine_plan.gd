extends RefCounted
## 重场戏的分镜：content/drama.yaml 里的每一句，对着谁、用哪个镜头。话一个字不改，只管怎么拍。
## 一出戏（PLAYS 里的一条，按事件 id 的开头认）：
##   set     在哪儿拍：{scene, x（米）, minute, gap（米）, loop（坐着、挖着）, light（stage3d.gd 的 moment，和 minute 一块儿写）}。scene 写 "home" 是自己家，"" 是人现在站的地方
##   stand   两个人平时什么神气 {me, ta}：drama3d.gd 的那几出，"" 是平常站着不带笑
##   before / after  从上往下找头一条对得上的：[认什么, 镜头, 对着谁, 临时改几个数, 换什么神气]
##       认什么："#0" 第几句，"#-1" 末一句，"me" / "ta" 说的是谁，"v:me" / "v:ta" 谁写的信，"knock" 敲三下，"*" 都行，别的就是句子里有这几个字
##       镜头写 "" 是不切，接着上一个拍。神气是 {me: …, ta: …}
##   hide_ta 说到这几个字 TA 才露面；gone_ta 说到这几个字 TA 走开了
##   both    这件事只问我一个人，可是 TA 就在跟前：两个人都请上来
##   up      选完以后站起来了，不再挖
##   tail    演完了再留一个镜头：[镜头, 几小节, 对着谁, 临时改几个数]
## 没写的照 USUAL。为什么这么切，见 docs/CINEMA.md

const HOME := "home"
## 平时怎么切：先交代两个人站在哪，说到谁就看谁；念信停在听的人脸上，写信的人只给肩膀；敲三下，镜头别动，让声音响完
const USUAL := {
	"before": [["knock", ""], ["#0", "two"], ["v:me", "read", "ta"], ["v:ta", "read", "me"], ["me", "close", "me"], ["ta", "close", "ta"], ["*", "two_far"]],
	"after": [["knock", ""], ["v:me", "read", "ta"], ["v:ta", "read", "me"], ["me", "close", "me"], ["ta", "close", "ta"], ["#0", "two"], ["*", "tight"]],
}
## 第三棵柳树底下：埋盒子、挖盒子是同一个机位，隔了五十年一格不差
const WILLOW := {"scene": "river", "x": 15.35, "gap": 1.0, "minute": 620.0, "loop": "dig"}
const DIG := [["knock", ""], ["v:me", "read", "ta", {}, {"ta": "warm"}], ["v:ta", "read", "me", {}, {"me": "warm"}],
	["翻过来", ""], ["放的那样", "tight", "", {}, {"me": "hear", "ta": "hear"}], ["老了再挖", "willow"], ["都这么老了", ""], ["me", "close", "me"], ["ta", "close", "ta"], ["*", "two"]]
## 手绢包：东西画在空着的那一边（ui/keepsake.gd），镜头停在看东西的这张脸上，不切
const PARCEL := [["knock", ""], ["v:me", "read", "me", {}, {"me": "grief"}], ["手绢", "read", "me", {}, {"me": "so"}], ["才打开", "read", "me"], ["三岁那年", "read", "me"], ["老相片", "read", "me"], ["一小块", "read", "me"], ["铁皮青蛙", "read", "me"], ["纸青蛙", "read", "me"], ["底下", ""], ["箭头", ""], ["不知道", "empty", "me"], ["还有一", ""], ["#-1", "empty", "me"], ["*", "empty", "me"]]

## 蹲着、低着头的人：镜头放到脸底下往上看，不然只拍得到头顶
const LOOK_UP := {"pitch": -9.0}
## 停电点着蜡：灯灭了，光从底下照上来
const CANDLE := {"lamp": 0.14, "rim": [Vector3(-0.35, 0.75, -0.55), Color(1.0, 0.62, 0.28), 1.6]}

const PLAYS := {
	# 三岁，隔着两扇门。全程在孩子眼睛那么高，屋子大，人小
	"s1_door": {"set": {"scene": HOME, "minute": 560.0}, "alone": true, "stand": {"me": ""},
		"before": [["#0", "kid_room", "me"], ["#1", ""], ["#2", "kid_far", "me", {}, {"me": "worry"}]],
		"after": [["me", "face", "me", {}, {"me": "hear"}], ["ta", "kid_room", "me", {}, {"me": "hear"}], ["*", "close", "me", {}, {"me": "good"}]]},
	# 三岁，排队买早点。先看一个攥着衣角缩着的；「攥错人了」那一句，头一回两个人都在画面里
	"s1_meet": {"set": {"scene": "street", "x": 5.4, "minute": 530.0, "gap": 0.62}, "folks": true, "stand": {"me": "clutch", "ta": ""},
		"before": [["#0", "wide", "", {"head": 56, "put": [-0.10, -0.30]}], ["#1", "close", "me", {}, {"me": "clutch", "ta": "clutch"}], ["#2", "tight", "", {}, {"me": "miss", "ta": "clutch"}]],
		"after": [["me", "close", "me"], ["ta", "close", "ta", {}, {"me": "glad", "ta": "glad"}], ["老板娘", "low", "", {}, {"me": "good", "ta": "good"}], ["*", "tight"]]},
	"s2_capsule": {"set": WILLOW, "stand": {},
		# 头一眼是那个五十年后还要再来的机位；说到「头发都白了」就凑到跟前，从底下看两张低着的脸
		"before": [["#0", "willow"], ["#1", "two", "", LOOK_UP], ["*", "tight", "", LOOK_UP]],
		"after": [["写的什么", "tight", "", LOOK_UP], ["老了你就", "willow"], ["me", "close", "me", {}, {"me": "hear"}], ["ta", "close", "ta", {}, {"ta": "hear"}]]},
	# 十二岁，站在桥当中。风大，喊的那一声要连桥一块儿看见
	"s3_bridge": {"set": {"scene": "river", "x": 30.6, "minute": 1130.0, "gap": 0.8}, "stand": {"me": "", "ta": ""},
		"before": [["*", "two_far", "", {}, {"me": "good", "ta": "good"}]]},
	"s3_note": {"set": {"scene": ""}, "stand": {"me": "", "ta": ""}, "hide_ta": ["碰上"],
		"after": [["碰上", "two", "", {}, {"ta": "worry"}], ["#0", "close", "me", {}, {"me": "hear"}], ["又怕", ""], ["*", "empty", "me"]]},
	# 送别：谁说了「别走」，就看着谁等回话。最后车开了，人不动
	"s4_leave_apart": {"set": {"scene": "station", "x": 23.3, "minute": 1050.0, "gap": 0.95}, "stand": {"me": "", "ta": ""},
		"before": [["#0", "wide"], ["*", "two"]], "after": "s4_leave", "tail": ["leave", 1.5]},
	"s4_leave": {"set": {"scene": "street", "x": 21.4, "minute": 500.0, "gap": 0.95}, "stand": {"me": "", "ta": ""},
		"before": [["#0", "wide"], ["*", "leave", "", {"push": -0.03}]],
		"after": [["拐弯了", "leave", "", {"push": -0.03}], ["「别走。」", "face", "me", {}, {"me": "so"}], ["你说什么", "over", "me"], ["路上慢点", "over", "ta"], ["me", "over", "me"], ["ta", "over", "ta"]],
		"tail": ["leave", 1.5]},
	"m_wed": {"set": {"scene": ""}, "stand": {"me": "", "ta": ""},
		"before": [["#0", "close", "me", {}, {"me": "hear"}], ["*", ""]],
		"after": [["me", "over", "me"], ["ta", "over", "ta"], ["*", "two"]], "tail": ["two_far", 1.0]},
	"y_wedding": {"set": {"scene": ""}, "stand": {"me": "glad", "ta": "glad"}, "before": [["#0", "wide", "", {"head": 60}], ["*", "tight"]], "after": [["凑过来", "tight", "", {}, {"ta": "warm"}], ["我说的是", "face", "me", {}, {"me": "warm"}]], "tail": ["low", 1.5]},
	"mt_wedding": "y_wedding",
	# 关口：一辈子就那几回。中考、高考在街口碰上；孩子的在自己家饭桌边；退休第二天回到五岁头一回买早点的那个地方，同一个机位
	"m_senior": {"set": {"scene": "street", "x": 21.4, "minute": 440.0, "gap": 0.75}, "stand": {"me": "", "ta": ""},
		"before": [["#0", "two"], ["*", "tight", "", {}, {"me": "hear", "ta": "hear"}]],
		"after": [["六点也醒", "over", "ta", {}, {"me": "good", "ta": "good"}], ["me", "over", "me"], ["ta", "over", "ta"]], "tail": ["two_far", 1.0]},
	"m_gaokao": {"set": {"scene": "street", "x": 21.4, "minute": 1060.0, "gap": 0.9}, "stand": {"me": "", "ta": ""},
		"before": [["#0", "two"], ["#1", ""], ["*", "tight"]],
		"after": [["煎饼果子", "leave", "", {}, {"me": "so", "ta": "so"}], ["me", "close", "me", {}, {"me": "hear"}], ["ta", "close", "ta", {}, {"ta": "hear"}]], "tail": ["leave", 1.5]},
	# 放榜那天亲口告诉 TA（duet/tell_ui.gd）：楼门口，天快黑了。一句一个镜头由那边叫，这里只定在哪儿、站多近
	"tell": {"set": {"scene": "street", "x": 21.4, "minute": 1040.0, "gap": 0.72}, "stand": {"me": "", "ta": ""}},
	"tell_far": {"set": {"scene": HOME, "minute": 1230.0}, "alone": true, "stand": {"me": ""}},
	# 老师拿尺子问是谁：站在黑板跟前，谁站起来了、谁低着头，看脸
	"dk_who": {"set": {"scene": "primary", "x": 10.9, "minute": 620.0, "gap": 0.85}, "both": true, "stand": {"me": "worry", "ta": "worry"},
		"before": [["#0", "two"], ["*", "tight"]],
		"after": [["是我", "face", "me"], ["me", "over", "me"], ["ta", "over", "ta"], ["一节课", "two"], ["*", "tight"]], "tail": ["two", 1.0]},
	"mk_school": {"set": {"scene": "primary", "x": 5.6, "minute": 450.0, "gap": 0.9}, "stand": {"me": "", "ta": ""},
		"before": [["*", "wide", "", {"head": 60}]], "after": [["#0", "two"], ["*", "tight", "", {}, {"me": "good", "ta": "good"}]]},
	"mk_": {"set": {"scene": HOME, "minute": 1150.0, "gap": 0.75}, "stand": {"me": "", "ta": ""},
		"before": [["#0", "two"], ["me", "close", "me"], ["ta", "close", "ta"], ["桌子底下", "tight", "", {}, {"me": "good", "ta": "good"}]],
		"after": [["那年这话是你", "face", "me", {}, {"me": "hear"}], ["那年这话是", "face", "ta", {}, {"ta": "hear"}], ["十五岁那年", "tight", "", {}, {"me": "warm", "ta": "warm"}], ["水倒了三杯", "two_far"], ["#0", "two"], ["*", "tight"]]},
	"m_retire": {"set": {"scene": "street", "x": 5.4, "minute": 400.0, "gap": 0.8}, "folks": true, "stand": {"me": "", "ta": ""},
		"after": [["隔着三个人", "two_far"], ["#0", "wide", "", {"head": 56, "put": [-0.10, -0.30]}], ["不是不用", "two"], ["当中那些年", "two_far"], ["谁也不赶点", "tight", "", {}, {"me": "warm", "ta": "warm"}], ["你说", "close", "me", {}, {"me": "good"}], ["*", "close", "ta", {}, {"ta": "good", "me": "glad"}]], "tail": ["low", 1.5]},
	# 酒桌上那一问：谁开了口，就看着听的那个人怎么接。酒洒了、纸摊开了，镜头不躲
	"y_fight_quota": {"set": {"scene": "", "gap": 0.8}, "stand": {"me": "", "ta": ""},
		"before": [["#0", "two_far"], ["兜里", "close", "me", {}, {"me": "worry"}], ["今晚话少", "close", "ta", {}, {"ta": "so"}], ["风筝", "over", "ta"]],
		"after": [["洒在桌上", "tight"], ["没喝", "tight"], ["me", "over", "ta", {}, {"ta": "so"}], ["ta", "over", "me", {}, {"me": "so"}], ["磨白了", "close", "me", {}, {"me": "hear"}]], "tail": ["two_far", 1.0]},
	# 年三十夜里翻旧账：谁挨了说就看着谁。翻到三岁那句退开，两个人在满地红纸当中站着；那句实话出了口，看听的那个人
	"rf_night": {"set": {"scene": "", "gap": 0.8, "minute": 1335.0}, "stand": {"me": "", "ta": ""},
		"before": [["#0", "two_far"], ["三岁那天", "two_far"], ["ta", "over", "me", {}, {"me": "hear", "ta": "so"}], ["me", "over", "ta", {}, {"ta": "hear", "me": "so"}]],
		"after": [["放炮", "two_far"], ["咽回去", "close", "me", {}, {"me": "worry"}], ["闭上了", "close", "ta", {}, {"ta": "worry"}], ["掉头走了", "two_far"], ["me", "face", "ta", {}, {"ta": "bad"}], ["ta", "face", "me", {}, {"me": "bad"}]], "tail": ["two_far", 1.5]},
	# 又是那条队：起手和三岁那天是同一个机位
	"rf_queue": {"set": {"scene": "street", "x": 5.4, "minute": 470.0, "gap": 0.8}, "folks": true, "stand": {"me": "", "ta": ""},
		"before": [["#0", "two_far"], ["#1", "wide", "", {"head": 56, "put": [-0.10, -0.30]}]],
		"after": [["没攥错", "tight", "", {}, {"me": "warm", "ta": "warm"}], ["不算", "face", "ta", {}, {"me": "good", "ta": "good"}], ["me", "close", "me"], ["ta", "close", "ta"]], "tail": ["low", 1.5]},
	# 停电：跟三岁那天一样，镜头只在自己这一边
	"rf_door": {"set": {"scene": HOME, "minute": 1290.0, "light": CANDLE}, "alone": true, "stand": {"me": ""},
		"before": [["#0", "plain", "me"], ["#1", "close", "me", {}, {"me": "hear"}]],
		"after": [["knock", ""], ["灭了", "empty", "me"], ["不算", "face", "me", {}, {"me": "good"}], ["me", "close", "me"], ["*", "face", "me", {}, {"me": "hear"}]], "tail": ["plain", 1.0, "me"]},
	"rf_last": {"set": {"scene": "street", "x": 11.5, "minute": 1040.0, "gap": 0.75}, "stand": {"me": "", "ta": ""},
		"before": [["#0", "two", "", {}, {"me": "worry", "ta": "worry"}], ["#1", "close", "me", {}, {"me": "hear", "ta": "worry"}]],
		"after": [["不算", "face", "ta", {}, {"me": "good", "ta": "good"}], ["me", "close", "me"], ["ta", "close", "ta"]], "tail": ["two_far", 1.0]},
	# 押题卷：TA 站在门口等着，两个人都看得见
	"dq_paper": {"set": {"scene": HOME, "minute": 1170.0, "gap": 1.1}, "both": true, "stand": {"me": "", "ta": ""},
		"before": [["#0", "two", "", {}, {"ta": "hear"}], ["#1", "over", "ta"]],
		"after": [["看三遍", "close", "me", {}, {"me": "good"}], ["没做完", "over", "ta", {}, {"ta": "hear"}], ["*", "close", "me", {}, {"me": "so"}]]},
	"dq_paper_done": {"set": {"scene": "", "gap": 0.8}, "both": true, "stand": {"me": "", "ta": ""},
		"after": [["吃了", "close", "ta", {}, {"ta": "hear"}], ["静了", "tight", "", {}, {"me": "so", "ta": "so"}], ["也笑", "close", "ta", {}, {"ta": "good"}], ["*", "two"]]},
	# 专家号就一个：医院走廊，天刚亮。攥着号的先看见的是自己的手，再抬头才看见 TA
	"dq_number": {"set": {"scene": "hospital", "x": 12.6, "minute": 470.0, "gap": 1.0}, "both": true, "stand": {"me": "", "ta": ""},
		"before": [["#0", "close", "me", {}, {"me": "worry"}], ["先看见", "close", "ta", {}, {"ta": "hear"}], ["*", "two"]],
		"after": [["没回头", "close", "me", {}, {"me": "so"}], ["扣子", "close", "ta", {}, {"ta": "so"}], ["排着玩", "over", "me"], ["攥得", "close", "ta", {}, {"ta": "hear"}], ["*", "two_far"]]},
	"dq_number_back": {"set": {"scene": "hospital", "x": 12.6, "minute": 430.0, "gap": 0.8}, "both": true, "stand": {"me": "", "ta": ""},
		"after": [["低头看", "close", "ta", {}, {"ta": "hear"}], ["玩的？", "over", "ta"], ["玩的", "face", "me", {}, {"me": "good"}], ["没说破", "close", "ta", {}, {"ta": "warm"}], ["*", "tight", "", {}, {"me": "warm", "ta": "warm"}]]},
	"dq_number_mine": {"set": {"scene": "hospital", "x": 12.6, "minute": 430.0, "gap": 0.8}, "both": true, "stand": {"me": "", "ta": ""},
		"after": [["还早呢", "two"], ["我没事", "close", "ta", {}, {"ta": "good"}], ["睡着了", "tight", "", {}, {"me": "warm"}], ["*", "close", "me", {}, {"me": "hear"}]]},
	# 有一个在外地。打电话的几场：一头一个人，镜头不离开自己这边；对方说的话，看听的人的脸
	"fr_wind": {"set": {"scene": "", "minute": 1260.0}, "alone": true, "stand": {"me": ""},
		"before": [["#0", "plain", "me"], ["*", "close", "me", {}, {"me": "hear"}]],
		"after": [["你说", "close", "me", {}, {"me": "so"}], ["*", "face", "me", {}, {"me": "miss"}]], "tail": ["empty", 1.0, "me"]},
	"fr_eight": "fr_wind",
	"fr_topic": "fr_wind",
	"fr_number": "fr_wind",
	# 过大关的当天夜里：一样是一头一个人，或者在楼底下碰上
	"fg_wed": "fr_wind",
	"fg_key": "fr_wind",
	"fg_night": {"set": {"scene": "", "minute": 1410.0}, "alone": true, "stand": {"me": ""},
		"before": [["#0", "plain", "me"], ["*", "close", "me", {}, {"me": "hear"}]],
		"after": [["你说。躺下", "close", "me", {}, {"me": "tired"}], ["*", "face", "me", {}, {"me": "miss"}]], "tail": ["empty", 1.5, "me"]},
	"fg_busy": "fr_wind",
	"fg_rise": {"set": {"scene": "street", "x": 21.4, "minute": 1230.0, "gap": 0.9}, "stand": {"me": "", "ta": ""},
		"before": [["#0", "two"], ["*", "tight"]],
		"after": [["me", "over", "me", {}, {"ta": "so"}], ["ta", "over", "ta", {}, {"me": "so"}]], "tail": ["leave", 1.5]},
	"fg_far": "fr_wind",
	"fg_home": "fr_bag",
	"fg_kid": "fg_rise",
	"fg_bag": "fg_rise",
	# 回来一趟的几场：明早又要走。先交代两个人站在哪，再贴近；谁把话撂下了，看没说完的那个
	"fr_bag": {"set": {"scene": HOME, "minute": 1290.0, "gap": 0.75}, "stand": {"me": "", "ta": ""},
		"before": [["#0", "two"], ["*", "tight"]],
		"after": [["me", "face", "ta", {}, {"ta": "so"}], ["ta", "face", "me", {}, {"me": "so"}]], "tail": ["two_far", 1.0]},
	"fr_photo": "fr_bag",
	"fr_accent": "fr_bag",
	"fr_sleep": "fr_bag",
	"fr_table": "fr_bag",
	"fr_look": "fg_rise",
	"fr_envelope": "fr_two",
	"fr_lock": "fr_two",
	"fr_home": {"set": {"scene": HOME, "minute": 1290.0, "gap": 0.75}, "stand": {"me": "", "ta": ""}, "gone_ta": ["睡着了"],
		"before": [["#0", "two"], ["*", "tight"]],
		"after": [["*", "close", "me", {}, {"me": "so"}]], "tail": ["empty", 1.5, "me"]},
	"fr_see": {"set": {"scene": "river", "x": 9.8, "minute": 1230.0, "gap": 0.8}, "stand": {"me": "", "ta": ""},
		"before": [["#0", "two_far"], ["*", "tight"]],
		"after": [["me", "over", "me", {}, {"ta": "so"}], ["ta", "over", "ta", {}, {"me": "so"}]], "tail": ["two_far", 1.0]},
	"fr_two": {"set": {"scene": "street", "x": 21.4, "minute": 1050.0, "gap": 0.9}, "stand": {"me": "", "ta": ""},
		"before": [["#0", "two"], ["*", "tight"]],
		"after": [["me", "over", "me", {}, {"ta": "so"}], ["ta", "over", "ta", {}, {"me": "so"}]], "tail": ["leave", 1.5]},
	# 末班车：和当年送别那天是同一个站台、同一个机位
	"fr_last": {"set": {"scene": "station", "x": 23.3, "minute": 1290.0, "gap": 0.95}, "stand": {"me": "", "ta": ""},
		"before": [["#0", "wide"], ["*", "two"]],
		"after": [["me", "over", "me", {}, {"ta": "miss"}], ["ta", "over", "ta", {}, {"me": "miss"}]], "tail": ["leave", 1.5]},
	# TA 睡醒喊妈：贴着脸拍，别拉开。TA 去洗手了，镜头留在等着的人这边
	"ww_mom": {"set": {"scene": HOME, "minute": 960.0, "gap": 0.7}, "stand": {"me": "", "ta": ""}, "gone_ta": ["水龙头"],
		"before": [["#0", "tight"], ["睁开眼睛", "face", "ta"]],
		"after": [["哎", "face", "ta", {}, {"ta": "good"}], ["把手洗了", ""], ["水龙头", "empty", "me"], ["又看了一会儿", "face", "ta"], ["你啊", ""], ["没松开", "close", "me"], ["又睡着了", "tight"], ["你的手麻了", "close", "me"], ["妈", "face", "me", {}, {"me": "good"}]]},
	# 守夜：两张床当间，背后是窗外的河
	"s6_ward": {"set": {"scene": "hospital", "x": 23.6, "minute": 1300.0, "gap": 0.8}, "stand": {"me": "", "ta": ""},
		"before": [["*", "tight", "", {}, {"me": "warm", "ta": "warm"}]]},
	"s6_ward_apart_gap": {"set": {"scene": "hospital", "x": 12.6, "minute": 1300.0, "gap": 0.8}, "stand": {"me": "", "ta": ""},
		"before": [["*", "tight", "", {}, {"me": "warm", "ta": "warm"}]]},
	"s7_dig_alone": {"set": WILLOW, "up": true, "alone": true, "stand": {},
		"before": [["*", "willow"]],
		"after": [["knock", ""], ["v:ta", "read", "me", {}, {"me": "grief"}], ["翻过来", ""], ["耳朵", ""], ["放的那样", "hold_it", "me"], ["#0", "willow"], ["*", "empty", "me"]], "tail": ["willow", 1.0]},
	"s7_dig": {"set": WILLOW, "up": true, "stand": {}, "before": [["#0", "willow"], ["*", ""]], "after": DIG},
	"s7_bench_note_alone": {"set": {"scene": "river", "x": 5.6, "minute": 1115.0, "loop": "gaze"}, "alone": true, "stand": {},
		"before": [["*", "empty", "me"]], "after": [["v:ta", "read", "me", {}, {"me": "grief"}], ["空的那一半", "empty", "me"], ["*", "hold_it", "me"]], "tail": ["empty", 1.5, "me"]},
	# TA 不在了，还是喊了一声。喊完镜头停在空着的那一边
	"s7_bench_alone": {"set": {"scene": "river", "x": 5.6, "minute": 1115.0, "loop": "gaze"}, "alone": true, "stand": {},
		"after": [["*", "empty", "me"]], "tail": ["empty", 1.5, "me"]},
	"s7_bench_knock_alone": "s7_bench_alone",
	"s7_bench_willow_alone": "s7_bench_alone",
	"s7_bench_apart_knock_alone": "s7_bench_alone",
	"s7_bench": {"set": {"scene": "river", "x": 5.6, "minute": 1115.0, "gap": 0.76, "loop": "gaze"}, "stand": {},
		"after": [["v:me", "read", "ta"], ["v:ta", "read", "me"], ["就叫叫你", "tight", "", {}, {"me": "warm", "ta": "warm"}], ["#0", "two"], ["*", "tight"]], "tail": ["plain", 1.5]},
	# 最后一个傍晚：一个平平常常的全景，不推、不切。玩的人不该察觉这是最后一回
	"ls_evening_wed": {"set": {"scene": HOME, "minute": 1170.0, "gap": 0.7}, "stand": {}, "before": [["*", "plain"]], "after": [["#0", "plain"], ["*", ""]]},
	"ls_evening": {"set": {"scene": "river", "x": 9.8, "minute": 1100.0, "gap": 0.7}, "stand": {}, "before": [["*", "plain"]], "after": [["#0", "plain"], ["*", ""]]},
	# 猜了一辈子拳，老了那一把：说破了，镜头留在没接话的那张脸上
	"fs_seat": {"set": {"scene": ""}, "stand": {},
		"after": [["#0", "two"], ["知道你还", "tight"], ["me", "face", "me", {}, {"me": "so"}], ["ta", "face", "ta", {}, {"ta": "so"}], ["*", "tight"]], "tail": ["two_far", 1.0]},
	"fs_stool": "fs_seat",
	"fs_paper": "fs_seat",
	# 第一个早上：头几句还是昨天那种镜头。「不是 TA」那句看开门的人，不看门口
	"ls_morning_wed": {"set": {"scene": HOME, "minute": 400.0}, "alone": true, "stand": {"me": ""},
		"before": [["#0", "plain", "me"], ["#1", ""], ["才想起来", "close", "me"], ["#-1", "empty", "me"], ["*", ""]], "after": PARCEL, "tail": ["empty", 1.5, "me"]},
	"ls_morning_shut": {"set": {"scene": "street", "x": 21.4, "minute": 430.0}, "alone": true, "stand": {"me": ""},
		"before": [["#0", "plain", "me"], ["#1", "close", "me", {}, {"me": "grief"}], ["*", ""]], "after": PARCEL, "tail": ["empty", 1.5, "me"]},
	"ls_morning": {"set": {"scene": HOME, "minute": 400.0}, "alone": true, "stand": {"me": ""},
		"before": [["#0", "plain", "me"], ["#1", ""], ["门开了", "close", "me"], ["*", ""]], "after": PARCEL, "tail": ["empty", 1.5, "me"]},
}


## 这件事怎么拍；没有专门写的，照 USUAL 就地拍
static func play_of(id: String) -> Dictionary:
	var best := ""
	for k: String in PLAYS:
		if id.begins_with(k) and k.length() > best.length():
			best = k
	if best == "":
		return {"set": {"scene": ""}, "stand": {"me": "", "ta": ""}}
	var p: Variant = PLAYS[best]
	if p is String:
		p = PLAYS[p]
	return p


## 这一句用哪个镜头：[镜头, 对着谁, 临时改几个数, 换什么神气]。镜头是 "" 就是不切
static func pick(play: Dictionary, part: String, i: int, n: int, line: Dictionary, who: String) -> Array:
	var rows: Variant = play.get(part, [])
	if rows is String:
		rows = PLAYS[rows][part]
	for row: Array in (rows as Array) + (USUAL[part] as Array):
		if _hit(str(row[0]), i, n, line, who):
			return [row[1], row[2] if row.size() > 2 else "", row[3] if row.size() > 3 else {}, row[4] if row.size() > 4 else {}]
	return ["two", "", {}, {}]


static func _hit(rule: String, i: int, n: int, line: Dictionary, who: String) -> bool:
	if rule == "*":
		return true
	if rule.begins_with("#"):
		var k := int(rule.substr(1))
		return i == (k if k >= 0 else n + k)
	if rule == "knock":
		return str(line.get("c", "")) == "knock" and i > 0
	if rule.begins_with("v:"):
		return line.has("v") and who == rule.substr(2)
	if rule in ["me", "ta"]:
		return not line.has("v") and who == rule
	return str(line.get("t", "")).contains(rule)
