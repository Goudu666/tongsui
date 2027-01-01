extends CanvasLayer
## 开局引导和主线的路标（第一个钟头的手感）。不碰服务器，只看 main 手里已经有的东西：
##   1. 章首卡：进了新的一章，整版墨盖下来写「第几章 · 章名」和章首那一句，底下七个点是走到第几章了。
##      和「长大了」那张卡撞在同一天（12、18、30、60 岁）就并成一张（fx.card_hook）。
##   2. 主线路标：纸带上的「下一件事」在别的图上，就在去那儿的第一个出口上套一圈墨色的波纹，
##      出口不在画面里就贴着屏幕边一个「主」字的箭头。到了那张图、还没到那一段，脚下写一句「到了傍晚就在这儿」。
##      该奔的地方（上学、上班，晚上回家睡觉）要走的出口不在画面里，同样贴一个自己颜色、写着「去」的箭头（world.aim_mark），
##      点一下箭头，人自己走到那个出口跟前。
##   3. 小纸条：头一世的头几天，碰到第一次的事（第一次能定、第一次等 TA、第一次搭伴、第一次过完一天……）
##      贴一张小纸条说一句怎么玩。每条只出一次，记在 user://guide.cfg，点一下或者过几秒就收。
##      头一道关口那一句不贴纸条，写在关口卡里头（gate_note）：纸条浮在卡片上面，卡片一高就压住页眉。
##   4. 过完一件主线，提示条写下一件在哪儿。
## main.gd 只挂两处：_build_layers 里 new 一个，_enter_world 里 enter()。

const SafeFile := preload("res://scripts/net/safe_file.gd")
const Near := preload("res://scripts/ui/near.gd")
const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const SAVE := "user://guide.cfg"
const SLOT_IDS := ["morning", "am", "pm", "evening", "night"]
const SLOT_NAME := ["早上", "上午", "下午", "傍晚", "晚上"]
const CHAPTER_NUM := ["", "一", "二", "三", "四", "五", "六", "七"]
## 每一章两个人大概隔多远（章首卡上两个圆的间距，按半径算）：一起长大挨着，第四章各奔东西分得最开，老了又挨上
const CHAPTER_PAIR := [0.9, 0.7, 1.25, 2.5, 1.6, 1.2, 0.5]
const TIP_SECONDS := 9.0
const TIP_GAP := 2.5  ## 两张纸条之间至少隔这么久

## 小纸条：id → [字, 贴在哪儿]。贴在哪儿：walk 地面中间 / act 行动按钮上头 / story 主线小签底下 / partner 对门的牌底下 / top 顶上正中
const TIPS := {
	"walk": ["点哪儿，走到哪儿。走到圆点跟前，右下角写着能做什么。", "walk"],
	"story": ["这张小签写着下一件要紧事在哪儿。套着圈的出口，就是去那儿的路。", "story"],  ## 只有连着还没更新的服务器才用得上
	"cue": ["街上飘着的字，是那儿这会儿有点动静。想去就去，不去也没事。灰的是还差一样。", "top"],
	"slot": ["按一下做一回，当场看得到长了什么。不想做了，按「就这么过」。", "act"],
	"wait": ["等 TA 也定了，这一段才过去。TA 在哪儿，看右上角。", "partner"],
	"together": ["和 TA 做同一件事，长得快一半，两个人也更近。", "act"],
	"need": ["红了：饿了回家吃饭，累了早点睡，闷了出门走走。不管它，做什么都慢。", "top"],
	"night": ["晚上了。回家上床睡下，这一天就到头了。", "act"],
	"knock": ["睡前敲三下，TA 那边听得见。以后隔着一座城，也听得见。", "partner"],
	"day": ["这辈子只过被记住的日子：小时候一年四天，长大了一年一天，老了五年一天。", "top"],
	"goal": ["顶上那条是下一道关口：还有几个日子，差几分。", "goal"],
	## 字按规则表现算（free_text，rules.yaml 的 growth.chosenWeight），这里只是没有那几岁时的兜底
	"free": ["放了学的时间是你自己的。", "goal"],
	"mind": ["顶上亮着的「定个心思」：点开挑一样，日子就照着它自己往下过，你接着逛。", "top"],
	"hobby": ["点这儿，挑一样想做的，人就一直做下去。岁数停着等你。", "hobby"],
	"auto": ["日子自己往下过，碰上事才停下来问你。想自己来，点一下地面。", "act"],
}

## 走着玩的城里，头一张换成这句
const CITY_WALK := "左手拖着走，右手转着看，点一下地就走过去。看见小纸签，走到跟前就能做。"

## 头一道关口卡里带的那句话。头一道关是四岁的六一，选哪条都不改往后的路，所以只讲每道关都作数的两件事：
## 灰的是分不够，和 TA 挑了同一条两条线并在一起。这一关只有自己过的不讲后半句
const GATE_NOTE := "灰的路是平时攒的分还不够，亮着的随你挑。"
const GATE_NOTE_BOTH := "和 TA 挑了同一条，长卷上两条线就并在一起。"

## 头一回投胎前的几张墨卡：这个游戏怎么玩（一辈子只过被记住的日子、一道关一条路、和 TA 一块儿）。
## 这台手机上头一回看到投胎页时放一遍（记在 user://guide.cfg 的 intro），菜单里「怎么玩」随时再看。字号、颜色按 Fx.era_column 的 [字, 字号, 颜色]
const INTRO := [
	[["同一座城，同一年出生", 104], ["投到什么人家，由不得你挑。大杂院、筒子楼、老楼、单位大院、小洋楼，五等人家，五样活法。", 36],
		["还有个孩子和你同一年生，可能就住对门，也可能隔着半座城。三岁那年开春，你们头一回碰上。", 32]],
	[["只过被记住的日子", 104], ["小时候一季一天，上了中学半年一天，长大了一年一天，三十以后三年一天，老了五年一天。", 36],
		["过一道关，定一回心思放在哪儿：念书、疯跑、找 TA。定了，日子就照着它自己过。想自己来，点一下地面。", 32]],
	[["一道关，一条路", 104], ["上小学、中考、高考、找事由、安家……每个阶段走到头，都有一道关。", 36],
		["平时做的事都在攒分。分数够哪条线，才走得了哪条路。顶上那条纸带，写着下一道关还差多少。", 32]],
	[["和 TA 一块儿", 104], ["一起做同一件事，两个人都长得快些，也更近些。", 36],
		["这一辈子会印成一张长卷，你们各是上面的一条线。关口上选了同一条路，两条线就并到一块儿。", 32]],
]

## 每张右边贴的相片（photo_pile.gd）：五等人家、三个岁数、三道关、两个人
const INTRO_PHOTOS := [
	[{"art": "home_yard", "cap": "大杂院", "from": [0.0, 0.0, 1.0]}, {"art": "home_building", "cap": "老楼", "from": [0.0, 0.0, 1.0]},
		{"art": "home_villa", "cap": "小洋楼", "from": [0.0, 0.0, 1.0]}],
	[{"art": "ch1", "cap": "五岁", "from": [0.17, 0.0, 0.68]}, {"art": "ch3", "cap": "十六岁", "from": [0.15, 0.0, 0.68]},
		{"art": "ch7", "cap": "七十岁", "from": [0.15, 0.0, 0.68]}],
	[{"art": "ch2", "cap": "上小学", "from": [0.16, 0.0, 0.68]}, {"art": "ch4", "cap": "出远门", "from": [0.18, 0.0, 0.68]},
		{"art": "ch5", "cap": "安家", "from": [0.16, 0.0, 0.68]}],
	[{"art": "title", "cap": "放了学，楼顶上", "from": [0.49, 0.23, 0.42]}],
]

var main  ## main.gd（单测里是个只带 content 的假的）
var _done: Dictionary = {}
var _first_life := true
var _live := false       ## 进过河畔里了（enter）。没进过的（单测里直接摆一张卡）不讲头一回的话
var _gate_note_for := ""  ## 头一道关口那句话写在了哪一道关的卡上：这张卡重画（对门拉了一把、重连）还写
var _tip: PanelContainer
var _tip_label: Label
var _tip_id := ""
var _tip_t := 0.0
var _since_tip := 99.0
var _seen_chapter := -1
var _card_chapter := -1  ## 章首卡已经和「长大了」并成一张的那一章
var _last_next := ""
var _last_turn := -1
var _marks: Control
var _go_hit: Control        ## 「去」那个箭头上盖的一块看不见的手感区：点一下，人走到该走的出口跟前
var _main_hit: Control      ## 「主」那个圆上的手感区：点一下，人走到主线要走的那个出口跟前
var _main_rect := Rect2()
var _go_rect := Rect2()     ## 这一帧箭头画在哪儿（没画是空的）
var _route_exit: Dictionary = {}  ## 主线路标指着的出口
var _route_key := ""
var _route_cache: Dictionary = {}
var _target: Dictionary = {}      ## 今天主线在哪 { scene, slot, next }
var _t := 0.0


func _ready() -> void:
	layer = 4  # 界面（1）上面、搭伴小游戏（5）和菜单（8，ui/system_menu.gd）下面
	var cfg := ConfigFile.new()
	if cfg.load(SAVE) == OK:
		for k in cfg.get_section_keys("tips") if cfg.has_section("tips") else []:
			_done[k] = true
	# 自己是一层 CanvasLayer，拿不到 main.ui 的主题（字体）：挂一个带主题的根
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.theme = main.ui.theme if main != null and main.ui != null else Kit.theme()
	add_child(root)
	_marks = Control.new()
	_marks.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_marks.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_marks.draw.connect(_draw_marks)
	root.add_child(_marks)
	_go_hit = _hit_area(root, func():
		if not main.walk.go_aim():
			main.world.walk_to_aim())
	_main_hit = _hit_area(root, func():
		if not _route_exit.is_empty() and not main.walk.go("scene:" + str(_target.get("scene", ""))):
			main.world.walk_to_x(float(_route_exit.at[0])))
	_tip = Kit.card(P.INK, 24.0, false, 6.0)
	_tip.mouse_filter = Control.MOUSE_FILTER_STOP
	_tip.modulate.a = 0.0
	_tip.visible = false
	_tip.custom_minimum_size = Vector2(560, 0)
	_tip.gui_input.connect(func(e: InputEvent):
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
			_hide_tip())
	root.add_child(_tip)
	_tip_label = Kit.label(_tip, "", 30, P.INK)
	_tip_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tip_label.custom_minimum_size = Vector2(520, 0)


## 进河畔里（新的一世或者重连）。头一世的第一天才出小纸条；第二世起就不讲了
func enter() -> void:
	var life: Dictionary = main.life
	_live = true
	_first_life = int(life.get("life", 1)) <= 1
	_last_turn = int(life.get("turn", 0))
	_last_next = ""
	var ch := chapter_at(LifeTimeAge.age(_last_turn))
	# 头一天进来：第一章的章首卡。重连回来不再放
	if _last_turn == 0 and _seen_chapter != ch and ch > 0:
		_seen_chapter = ch
		_chapter_card(ch, "")
	else:
		_seen_chapter = ch


## 怎么玩的那几张墨卡。force = 菜单里点的「怎么玩」（看过也再放）；不然这台手机上只放头一回
func intro(force := false) -> void:
	if main == null or main.fx == null:
		return
	if not force:
		if _done.has("intro"):
			return
		_done["intro"] = true
		var cfg := ConfigFile.new()
		cfg.load(SAVE)
		cfg.set_value("tips", "intro", true)
		SafeFile.save(cfg, SAVE)
	main.fx.era_cards(intro_pages())


static func intro_pages() -> Array:
	var pages: Array = []
	for n in INTRO.size():
		var page: Array = INTRO[n]
		var specs: Array = [["@photos", 0, INTRO_PHOTOS[n]]]
		for i in page.size():
			var line: Array = page[i]
			specs.append([line[0], line[1], P.INK if i == 0 else P.INK_MID])
		pages.append(specs)
	return pages


# ---------- 章 ----------

func chapters() -> Array:
	var st: Variant = main.content.get("story")
	return st.get("chapters", []) if st is Dictionary else []


## 章名以内容表为准：不住一处的那一份已经换过字了（ui/near.gd）。表里没有就用服务器给的
func chapter_title(ch: int, told: String) -> String:
	var list := chapters()
	return str(list[ch - 1].get("title", told)) if ch >= 1 and ch <= list.size() else told


## 章首卡上那张画。头一章画的是楼道里两扇对着的门，不住一处的人生改放两家的屋子（_homes_of）
func _art_of(ch: int) -> int:
	return 0 if ch == 1 and not Near.next_door(main.life.get("abode")) else ch


func _homes_of(ch: int) -> Array:
	var abode: Variant = main.life.get("abode")
	if ch != 1 or Near.next_door(abode):
		return []
	var ids: Array = ["qing", "mei"].map(func(r: String) -> String: return Near.home_of(abode, r))
	return ids if ids.all(func(id: String) -> bool: return main.fx.home_art(id) != null) else []


func chapter_at(age: int) -> int:
	var list := chapters()
	for i in list.size():
		var a: Array = list[i].get("ages", [0, 0])
		if age >= int(a[0]) and age <= int(a[1]):
			return i + 1
	return 0


## fx.stage_card 盖下来的时候问一句：这一天是不是也进了新的一章。是的话卡上多两行，就不再单放章首卡了
func card_lines() -> Array:
	if main == null or main.life.is_empty():
		return []
	var ch := chapter_at(LifeTimeAge.age(int(main.life.get("turn", 0))))
	if ch <= 0 or ch == _seen_chapter:
		return []
	_seen_chapter = ch
	_card_chapter = ch
	var c: Dictionary = chapters()[ch - 1]
	var out: Array = [["@art", _art_of(ch), 760.0]] if _art_of(ch) > 0 else []
	out.append_array([["第%s章 · %s" % [CHAPTER_NUM[ch] if ch < CHAPTER_NUM.size() else str(ch), str(c.get("title", ""))], 56, P.INK], [str(c.get("intro", "")), 34, P.INK_MID]])
	var less := chapter_more(ch)
	if less != "":
		out.append([less, 26, P.INK_MID])
	out.append([_dots(ch), 34, P.INK_MID])
	return out


## 章首卡底下那行小字：这一章新开的图、这一章走到哪道关（story.yaml 的 opens / closes）
func chapter_more(ch: int) -> String:
	var c: Dictionary = chapters()[ch - 1]
	var map: Dictionary = main.content.get("map", {})
	var names: Array = []
	for id in c.get("opens", []):
		for sc in map.get("scenes", []):
			if str(sc.id) == Near.own_home(str(id), main.life.get("abode"), main.my_role):
				names.append(str(sc.name))
	var gates: Array = []
	for id in c.get("closes", []):
		for e in main.content.get("events", []):
			if str(e.id) == str(id):
				gates.append("%d 岁%s" % [int(e.get("age", 0)), str(e.get("title", ""))])
	var parts: Array = []
	if not names.is_empty():
		parts.append("新去处　" + "　".join(names))
	if not gates.is_empty():
		parts.append("这一章到　" + "　".join(gates))
	# 一样一行：挤成一行在窄的那一栏（带成绩单）里会从「18 岁」中间折断
	return "\n".join(parts)


func _dots(ch: int) -> String:
	var s := ""
	for i in chapters().size():
		s += ("●" if i < ch else "○") + (" " if i < chapters().size() - 1 else "")
	return s


func _chapter_card(ch: int, small: String) -> void:
	var c: Dictionary = chapters()[ch - 1]
	var num := "第%s章" % (CHAPTER_NUM[ch] if ch < CHAPTER_NUM.size() else str(ch))
	var pair: float = CHAPTER_PAIR[ch - 1] if ch <= CHAPTER_PAIR.size() else -1.0
	if not _homes_of(ch).is_empty():
		pair = 2.4  # 不住一处：两个圆还没挨上
	main.fx.chapter_card(num, str(c.get("title", "")), str(c.get("intro", "")), _dots(ch), small, pair, chapter_more(ch), _art_of(ch), _homes_of(ch))


# ---------- 每帧 ----------

func _process(delta: float) -> void:
	_t += delta
	_since_tip += delta
	if _tip.visible:
		# 弹窗（事件、关口）压上来时纸条先让开、计时停住，弹窗关了再接着显示：不然纸条正好盖在事件的字上
		var covered: bool = main != null and (main.modal.visible or main.after.on or main.knocks.busy() or main.keeps.busy() or main.sealed.mode != "" \
			or main.hobby.on())  # 岁数停着做爱好（pursuit/）：讲的都是往前过日子的事，等接着过了再说
		# 让开的时候也别挡手：纸条这层（4）在弹窗（1）上面，透明了还接着吃点击，正好吞掉底下选项的第一下
		_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE if covered else Control.MOUSE_FILTER_STOP
		if covered:
			_tip.modulate.a = 0.0
		elif _over_speech():
			# 街坊正说着话、话就在纸条底下：先让人把话说完，计时也停着
			_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
			_tip.modulate.a = maxf(0.0, _tip.modulate.a - delta * 5.0)
		else:
			_tip.modulate.a = minf(1.0, _tip.modulate.a + delta * 4.0)
			_tip_t += delta
		if _tip_t > TIP_SECONDS:
			_hide_tip()
		else:
			_place_tip()
	# 「去」的箭头画在哪儿，手感区跟到哪儿（晚一帧，没画就收起来）
	_go_hit.visible = _go_rect.has_area()
	if _go_hit.visible:
		_go_hit.position = _go_rect.position
		_go_hit.size = _go_rect.size
	_main_hit.visible = _main_rect.has_area()
	if _main_hit.visible:
		_main_hit.position = _main_rect.position
		_main_hit.size = _main_rect.size
	var world = main.world if main != null else null
	if world == null or main.offline_preview or main.screen.visible:
		_route_exit = {}
		_target = {}
		_marks.queue_redraw()
		if world == null:
			_hide_tip()
		return
	var w: Dictionary = main.last_world
	var turn := int(main.life.get("turn", 0))
	# 换了一天
	if turn != _last_turn:
		if _last_turn >= 0 and turn == _last_turn + 1:
			want("day")
		_last_turn = turn
	# 进了新的一章（没和「长大了」并成一张的：6 岁、45 岁）
	var ch := chapter_at(LifeTimeAge.age(turn))
	if ch > 0 and ch != _seen_chapter and not main.fx.is_busy() and not main.keeps.busy() and not main.aside.showing():
		_seen_chapter = ch
		_chapter_card(ch, "%d 岁" % LifeTimeAge.age(turn))
	_follow_story(world, w)
	_first_times(world, w)
	_marks.queue_redraw()


## 纸带上的下一件事：在哪张图、哪一段。服务器只给那一句话，按章和那句话在剧本里找回来
func _follow_story(world, w: Dictionary) -> void:
	var st: Dictionary = w.get("story") if w.get("story") is Dictionary else {}
	var next: Variant = (st.get("next", {}) as Dictionary).get(main.my_role) if st.get("next") is Dictionary else null
	var text := Near.say(str(next), main.life.get("abode")) if next is String else ""  # 内容表里的字也换过，要对得上
	if text != _last_next:
		if _last_next != "" and text != "" and not main.modal.visible:
			main._toast("主线 · 下一件事：" + text)
		_last_next = text
	_target = {}
	_route_exit = {}
	if text == "":
		return
	var story: Variant = main.content.get("story")
	for ev in (story.get("events", []) if story is Dictionary else []):
		if int(ev.get("chapter", 0)) == int(st.get("chapter", 0)) and str(ev.get("next", "")) == text:
			_target = {"scene": str(ev.get("scene", "")), "slot": SLOT_IDS.find(str(ev.get("slot", ""))), "next": text}
			break
	if _target.is_empty():
		return
	var me = world.me()
	if me == null or not me.visible:
		return
	var here := str(world.scene.get("id", ""))
	if here != _target.scene:
		# 找路不每帧跑：换了目标、换了一层，或者横着走出去一截才重找
		var key := "%s|%d|%d" % [_target.scene, int(me.position.y), int(me.position.x / 60.0)]
		if key != _route_key:
			_route_key = key
			var shut := {}
			for sc in world.scenes.values():
				if world.too_young(sc, world.age):
					shut[str(sc.id)] = true
			_route_cache = route(main.content.get("map", {}), me.position, _target.scene, shut)
		_route_exit = _route_cache


## 从这儿去那张图要先走哪个出口（出口连成的图上找横着走得最少的路；走出口不算路）。
## shut：照岁数还去不了的图，不从中间穿（12-24：五岁的孩子去海河边，路标指着公园的门，按多少下都是「一个人去不了公园」）；
## 要去的那张图本身不拦，主线那天它开着。绕不过去才照旧指
static func route(map: Dictionary, from: Vector2, scene_id: String, shut := {}) -> Dictionary:
	var way := _route(map, from, scene_id, shut)
	return way if not way.is_empty() or shut.is_empty() else _route(map, from, scene_id, {})


static func _route(map: Dictionary, from: Vector2, scene_id: String, shut: Dictionary) -> Dictionary:
	var exits: Array = map.get("exits", [])
	var best := {}
	var dist := {}
	var first := {}
	var todo: Array = [[from.x, from.y]]
	var key0 := "%d,%d" % [int(from.x), int(from.y)]
	dist[key0] = 0.0
	first[key0] = {}
	var done := {}
	var best_d := INF
	var stride := float(map.get("stride", 2000))
	var scene_index := {}
	for sc in map.get("scenes", []):
		scene_index[int(sc.index)] = str(sc.id)
	while not todo.is_empty():
		var bi := 0
		for i in todo.size():
			if float(dist["%d,%d" % [int(todo[i][0]), int(todo[i][1])]]) < float(dist["%d,%d" % [int(todo[bi][0]), int(todo[bi][1])]]):
				bi = i
		var cur: Array = todo[bi]
		todo.remove_at(bi)
		var key := "%d,%d" % [int(cur[0]), int(cur[1])]
		if done.has(key):
			continue
		done[key] = true
		var d0: float = dist[key]
		if str(scene_index.get(int(floor(float(cur[1]) / stride)), "")) == scene_id:
			if d0 < best_d:
				best_d = d0
				best = first[key]
			continue
		for ex in exits:
			if absf(float(ex.at[1]) - float(cur[1])) > 1.0 or (shut.has(str(ex.to)) and str(ex.to) != scene_id):
				continue
			var nk := "%d,%d" % [int(ex.arrive[0]), int(ex.arrive[1])]
			var nd := d0 + absf(float(cur[0]) - float(ex.at[0])) + 40.0
			if not dist.has(nk) or nd < float(dist[nk]):
				dist[nk] = nd
				first[nk] = first[key] if not (first[key] as Dictionary).is_empty() else ex
				todo.append([float(ex.arrive[0]), float(ex.arrive[1])])
	return best


# ---------- 第一次 ----------

func _first_times(world, w: Dictionary) -> void:
	if not _first_life or main.fx.is_busy() or main.knocks.busy() or main.keeps.busy():
		return
	if main.world.hush:  # 一世头一天牌子还没露全：先别讲
		return
	if main.modal.visible or main.hobby.on():  # 头一道关口那句话在关口卡里头（gate_note）；岁数停着的时候先不讲
		return
	var me = world.me()
	if me == null or not me.visible:
		return
	if main.focus.auto():  # 照着心思过（ui/focus_ui.gd）：怎么走、怎么做一回都用不着讲
		want("auto")
		_want_hobby()
		if _done.has("auto") and main.goal_panel.visible:
			want("goal")
		return
	var state: String = main.dock.slot_state()
	if state == "open":
		want("walk")
		if _done.has("walk") and world.get("free_walk") == true and main.focus.due() and main.focus.tag.visible:
			want("mind")
		var tagged: bool = not main.hud.story.is_empty()
		if tagged and _done.has("walk"):
			want("story")
		if _done.has("story" if tagged else "walk"):
			want("slot")
		if _done.has("walk" if world.get("free_walk") == true else "slot") and (w.get("hints", []) as Array).any(func(h: Variant) -> bool: return h is Dictionary and h.has("cue")):
			want("cue")
		if int(w.get("slot", 0)) == 4:
			want("night")
			if _done.has("night") and main.knocks.handle.visible and not main.knocks.code.is_empty():
				want("knock")
		var needs: Dictionary = (w.get("needs", {}) as Dictionary).get(main.my_role, {}) if w.get("needs") is Dictionary else {}
		for k in ["hunger", "energy", "mood"]:  # 老存档里还带着冻住的 clean，表上已经没有它了
			if float(needs.get(k, 100.0)) < 30.0:
				want("need")
		var sp: Dictionary = world.nearest_spot()
		if not sp.is_empty() and world.partner_doing(sp, world.action_of(sp)):
			want("together")
		if int(main.life.get("turn", 0)) >= 1 and main.goal_panel.visible:
			want("goal")
		_want_hobby()
		# 九到十一岁（rules.yaml 的 growth.chosenWeight）头一回放了学：自己挑的事长得快，小升初看的就是这几年
		# 等到晚上那段：傍晚有的孩子还在上班、帮家里（日程到 18:30），那会儿逃了学写的不算
		if _done.has("goal") and int(w.get("slot", 0)) == 4 and main.goal_panel.visible:
			var band := chosen_band(main.content, LifeTimeAge.age(int(main.life.get("turn", 0))))
			if not band.is_empty():
				want("free")
	elif state == "decided" and not main.dock.ready_of(main._other()):
		want("wait")


## 左下角「想做点什么」摆出来了、还一样都没碰过：指一下。讲过怎么过日子（auto 或者 goal）以后再说
func _want_hobby() -> void:
	if main.hobby.entry.visible and main.hobby.green() and (_done.has("auto") or _done.has("goal")):
		want("hobby")


## 这个岁数落在 growth.chosenWeight 的哪一段（自己挑的事算得更重）；不在就是空的
static func chosen_band(content: Dictionary, age: int) -> Dictionary:
	var g: Dictionary = (content.get("rules", {}) as Dictionary).get("growth", {})
	for b in g.get("chosenWeight", []):
		if b is Dictionary and float(b.get("x", 1.0)) > 1.04 and age >= int(b.get("from", 0)) and age <= int(b.get("to", -1)):
			return b
	return {}


## 「放了学」那张纸条的字：几岁到几岁、快几成，都从规则表里读（age 落在的那一段），调了数字跟着变
static func free_text(content: Dictionary, age: int = -1) -> String:
	var b := {}
	if age >= 0:
		b = chosen_band(content, age)
	else:
		var g: Dictionary = (content.get("rules", {}) as Dictionary).get("growth", {})
		for x in g.get("chosenWeight", []):
			if x is Dictionary and float(x.get("x", 1.0)) > 1.04:
				b = x
				break
	if b.is_empty():
		return str(TIPS["free"][0])
	var more := float(b.get("x", 1.0)) - 1.0
	var fast := "快一倍" if absf(more - 1.0) < 0.05 else ("快%s成" % _cn_digit(roundi(more * 10.0)) if more < 0.95 else "快%.1f倍" % more)
	return "%d 到 %d 岁，放了学的时间归你：写作业、练球、去小组、陪 TA 做的事都比平时%s，上学那份照旧。下一道关就看这几年怎么花。" % [int(b.get("from", 0)), int(b.get("to", 0)), fast]


static func _cn_digit(n: int) -> String:
	var d := ["零", "一", "两", "三", "四", "五", "六", "七", "八", "九"]
	return d[clampi(n, 0, 9)]


## 想出这张纸条：没出过、眼下没有别的纸条、离上一张够久
func want(id: String) -> void:
	if _done.has(id) or _tip.visible or _since_tip < TIP_GAP or not _first_life:
		return
	if not TIPS.has(id) or id == "slot" and _in_city():      # 城里做事点的是东西跟前那颗按钮，不说底下这颗
		return
	_remember(id)
	_tip_id = id
	_tip_label.text = free_text(main.content, LifeTimeAge.age(int(main.life.get("turn", 0)))) if id == "free" else (CITY_WALK if id == "walk" and _in_city() else str(TIPS[id][0]))
	_tip.visible = true
	_tip_t = 0.0
	_tip.modulate.a = 0.0  # _process 里淡入（被弹窗压着时不显示）
	_tip.reset_size()
	_place_tip()


func _remember(id: String) -> void:
	_done[id] = true
	jot("tips", id, true)


## 这台手机上记一笔、查一笔（pursuit/free_first.gd 也记在这儿）
static func jot(section: String, id: String, v: Variant) -> void:
	var cfg := ConfigFile.new()
	cfg.load(SAVE)
	cfg.set_value(section, id, v)
	SafeFile.save(cfg, SAVE)


static func noted(section: String, id: String, fallback: Variant) -> Variant:
	var cfg := ConfigFile.new()
	return cfg.get_value(section, id, fallback) if cfg.load(SAVE) == OK else fallback


## 头一道关口卡上要不要带一句怎么看这张卡（ui/event_cards.gd 摆卡时来问）。头一世、这台手机上没讲过才有；
## 讲过就记下（和小纸条记在一处），同一道关的卡重画时照样给
func gate_note(event_id: String, both: bool) -> String:
	if event_id == "" or not _live:
		return ""
	if event_id != _gate_note_for:
		if not _first_life or _done.has("gate"):
			return ""
		_remember("gate")
		_gate_note_for = event_id
	return GATE_NOTE + "\n" + GATE_NOTE_BOTH if both else GATE_NOTE  # 一句一行：连着写折行会剩半句


func _hide_tip() -> void:
	if not _tip.visible:
		return
	_tip.visible = false
	_tip.modulate.a = 0.0
	_since_tip = 0.0


## 街上正说着的那句话是不是在纸条底下
func _over_speech() -> bool:
	if main.world == null or main.world.street == null:
		return false
	var said: Rect2 = main.world.street.said_rect()
	return said.has_area() and (main.world.get_canvas_transform() * said).intersects(_tip.get_rect().grow(8.0))


## 纸条占着哪一块；没摆出来（或者正让着别人）就是空的
func tip_rect() -> Rect2:
	return Rect2(_tip.position, _tip.size) if _tip.visible and _tip.modulate.a > 0.0 else Rect2()


## 在走着玩的城里吗。一生过完世界先拆，纸条还要再摆一帧，这时候没有世界可问
func _in_city() -> bool:
	return main.world != null and main.world.get("free_walk") == true


func _place_tip() -> void:
	var view: Vector2 = main.ui.size
	# 头一回排版时字还没量宽，卡片会被撑得很高，而且 PanelContainer 不会自己缩回去：每帧按最小尺寸重设
	var sz := _tip.get_combined_minimum_size()
	if _tip.size != sz:
		_tip.size = sz
	var at := Vector2((view.x - sz.x) / 2.0, main.hud.tags_at().y + 44.0 + 22.0)  # 紧贴着顶上那排小签（收着、摊开都跟着走）：摆到半腰就盖住人的脸
	match str(TIPS[_tip_id][1]):
		"act" when _in_city():
			pass      # 右下角是「喊」「牵手」，纸条就摆在顶上正中
		"act":
			var b: Control = main.action_btn
			var top := b.global_position.y
			var chips: Control = main.menu_box
			if chips != null and chips.visible:  # 点位的那排小按钮在大按钮上面：提示让到它们上头，别挡着点
				top = minf(top, chips.global_position.y)
			at = Vector2(view.x - sz.x - 40.0 - main.hud.inset.y, top - sz.y - 30.0)
		"story":
			var r: Rect2 = main.hud.story_rect
			at = Vector2(clampf(r.position.x, 40.0, view.x - sz.x - 40.0), r.end.y + 26.0)
		"partner":
			# TA 的牌底下那一排按钮，纸条让到它下面
			at = Vector2(view.x - sz.x - 40.0 - main.hud.inset.y, main.hud.right_slot_top() + 88.0 + 20.0)
		"hobby":
			var e: Control = main.hobby.entry
			at = Vector2(e.position.x, e.position.y - sz.y - 26.0)
		"goal":
			var g: Rect2 = main.hud.strip_rect()
			at = Vector2(clampf(g.get_center().x - sz.x / 2.0, 40.0, view.x - sz.x - 40.0), main.hud.tags_at().y + 44.0 + 22.0)
	if at.y < main.tandem.early_end() and str(TIPS[_tip_id][1]) != "partner":
		at.y = main.tandem.early_end() + 16.0
	_tip.position = at.round()
	_tip.rotation = -0.01


# ---------- 画：主线的路标 ----------

## 屏幕边上那种圆的手感区：看不见，点一下做一件事
func _hit_area(root: Control, on_tap: Callable) -> Control:
	var hit := Control.new()
	hit.mouse_filter = Control.MOUSE_FILTER_STOP
	hit.visible = false
	hit.gui_input.connect(func(e: InputEvent):
		if (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT) or (e is InputEventScreenTouch and e.pressed):
			if main != null and main.world != null:
				on_tap.call())
	root.add_child(hit)
	return hit


func _draw_marks() -> void:
	_go_rect = Rect2()
	_main_rect = Rect2()
	var world = main.world if main != null else null
	if world == null or main.modal.visible or main.screen.visible or main.offline_preview or main.after.on or main.sealed.mode != "" or main.keeps.busy() or main.knocks.busy() or main.backs.busy():
		return
	if main.hobby.on():  # 停下来做爱好：岁数停着，今天该去哪儿先不指
		return
	var f := P.font()
	var xf: Transform2D = world.get_canvas_transform()
	var view := Rect2(Vector2.ZERO, main.ui.size)
	var k := fmod(_t / 1.4, 1.0)
	# 该奔的地方（上学、上班，晚上回家睡觉）要走的那个出口、或者点位自己不在画面里：屏幕边上一个自己颜色的箭头
	var duty: Dictionary = world.aim_mark()
	if not duty.is_empty():
		var seat := duty_seat(view, xf * (duty.at as Vector2), _edge_taken(view, xf), main.hud.inset)
		if not seat.is_empty() and _in_city():
			seat.at.y = world.clear_mini(seat.at)
			var ta: Vector2 = main.hud.pointer.get("at", Vector2.INF)
			if seat.at.distance_to(ta) < 90.0:      # 让开小地图又撞上 TA 那个圆
				seat.at.y = ta.y + 90.0
		if not seat.is_empty():
			_go_rect = _duty_arrow(f, seat.at, bool(seat.left), str(duty.label)).grow(12.0)
	if _target.is_empty():
		return
	if not _route_exit.is_empty():
		var at: Vector2 = xf * Vector2(float(_route_exit.at[0]), float(_route_exit.at[1]) - 210.0)
		if view.grow(-60.0).has_point(at):
			# 出口牌子上一圈墨色的波纹，牌子上头一张小签「主线 · 往这儿」
			var zoom := xf.get_scale().x
			var box := Rect2(at - Vector2(90, 26) * zoom, Vector2(180, 52) * zoom)
			_marks.draw_rect(box.grow(6.0 + k * 26.0), Color(P.INK, 0.85 * (1.0 - k)), false, 4.0)
			_tag(f, at + Vector2(0, -56.0 * zoom), "主线 · 往这儿")
		else:
			_edge_arrow(f, view, at)
	elif world.slot != int(_target.get("slot", -1)) and int(_target.get("slot", -1)) >= 0:
		# 到了那张图，还没到那一段：头顶上写一句（脚下有名牌，叠在一块儿两行都看不清）
		var me = world.me()
		if me != null and me.visible:
			# 3D 的人比 2D 高（Actor.BODY_3D_K），头上还可能挂着「……中」那行字：都让开，别盖在脸上
			var up: float = me._height() * (me.BODY_3D_K if me.body_3d else 1.0) + (50.0 if me.body_3d else 26.0) + (54.0 if me.action_label != "" else 0.0)
			var at: Vector2 = xf * (me.position - Vector2(0, up))
			_tag(f, at, "到了%s就在这儿" % SLOT_NAME[int(_target.slot)])


func _tag(f: Font, center: Vector2, text: String) -> void:
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24).x
	var r := Rect2(center - Vector2(w / 2.0 + 14.0, 18.0), Vector2(w + 28.0, 38.0))
	_marks.draw_rect(Rect2(r.position + Vector2(4, 4), r.size), Color(P.INK, 0.3))
	_marks.draw_rect(r, P.INK)
	_marks.draw_string(f, r.position + Vector2(14, 28), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 24, P.PAPER)


## 屏幕边上已经贴着的圆（主线的「主」、对门的箭头）圆心在哪：日程的箭头要让开它们
func _edge_taken(view: Rect2, xf: Transform2D) -> Array:
	var out: Array = []
	if not _route_exit.is_empty():
		var at: Vector2 = xf * Vector2(float(_route_exit.at[0]), float(_route_exit.at[1]) - 210.0)
		if not view.grow(-60.0).has_point(at):
			out.append(_edge_center(view, at))
	var pointer: Dictionary = main.hud.pointer
	if not pointer.is_empty():
		out.append(pointer.at)
	return out


## 贴着左右边的圆圆心在哪（主线和日程的箭头一个摆法）：at 是指着的那一点在屏幕上的位置
func _edge_center(view: Rect2, at: Vector2) -> Vector2:
	return edge_center(view, at, main.hud.inset)


static func edge_center(view: Rect2, at: Vector2, inset: Vector2) -> Vector2:
	var left := at.x < view.get_center().x
	return Vector2(110.0 + inset.x if left else view.size.x - 110.0 - inset.y, clampf(at.y, 360.0, view.size.y - 260.0))


## 日程的箭头摆在哪：at 是那一点在屏幕上的位置。还在画面里（左右各留 60）返回 {}，不画。
## 贴着左右边、和主线的箭头一个摆法；那儿已经有别的圆（taken 里的圆心，90 以内算撞）就一格一格往下、往上让。
## inset 是刘海让出来的左右两截（hud.inset）。纯函数，单测 unit_guide.gd
static func duty_seat(view: Rect2, at: Vector2, taken: Array, inset: Vector2) -> Dictionary:
	if at.x >= view.position.x + 60.0 and at.x <= view.end.x - 60.0:
		return {}
	var c := edge_center(view, at, inset)
	for step in [0.0, 90.0, -90.0, 180.0, -180.0]:
		var p := Vector2(c.x, clampf(c.y + float(step), 360.0, view.size.y - 200.0))
		var free := true
		for t in taken:
			if (t as Vector2).distance_to(p) < 90.0:
				free = false
		if free:
			return {"at": p, "left": at.x < view.get_center().x}
	return {"at": c, "left": at.x < view.get_center().x}


## 屏幕边上自己颜色的圆，尖儿朝那边，圆里一个「去」，里侧一小条写去干什么（「过桥上班」）。返回画了多大一块（圆连着那一小条）
func _duty_arrow(f: Font, c: Vector2, left: bool, label: String) -> Rect2:
	var color: Color = P.role_color(str(main.my_role))
	var dir := Vector2(-1, 0) if left else Vector2(1, 0)
	var r := 30.0 + sin(_t * 2.4) * 1.5
	var tip := c + dir * (r + 22.0)
	var side := Vector2(0, 15)
	var base := c + dir * (r - 6.0)
	_marks.draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), color)
	_marks.draw_circle(c, r, color, true, -1.0, true)
	_marks.draw_arc(c, r, 0, TAU, 32, P.INK, 2.5, true)
	var w := f.get_string_size("去", HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	_marks.draw_string(f, c + Vector2(-w / 2.0, 11), "去", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, P.PAPER_HI)
	var area := Rect2(c - Vector2(r + 22.0, r), Vector2(r + 22.0, r) * 2.0)
	if label == "":
		return area
	var lw := f.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION).x
	var box := Rect2(Vector2(c.x + r + 10.0 if left else c.x - r - 10.0 - lw - 20.0, c.y - 19.0), Vector2(lw + 20.0, 38.0))
	_marks.draw_rect(Rect2(box.position + Vector2(3, 3), box.size), P.SHADE)
	_marks.draw_rect(box, color)
	_marks.draw_string(f, box.position + Vector2(10, 28), label, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION, P.PAPER_HI)
	return area.merge(box)


## 出口不在画面里：贴着左右边一个墨色的圆，写个「主」，尖儿朝那边
func _edge_arrow(f: Font, view: Rect2, at: Vector2) -> void:
	var left := at.x < view.get_center().x
	var c := _edge_center(view, at)
	var dir := Vector2(-1, 0) if left else Vector2(1, 0)
	var r := 30.0 + sin(_t * 2.4) * 1.5
	var tip := c + dir * (r + 22.0)
	var side := Vector2(0, 15)
	var base := c + dir * (r - 6.0)
	_main_rect = Rect2(c, Vector2.ZERO).grow(r + 24.0)
	_marks.draw_colored_polygon(PackedVector2Array([tip, base + side, base - side]), P.INK)
	_marks.draw_circle(c, r, P.INK, true, -1.0, true)
	_marks.draw_arc(c, r, 0, TAU, 32, P.PAPER, 2.0, true)
	var w := f.get_string_size("主", HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
	_marks.draw_string(f, c + Vector2(-w / 2.0, 11), "主", HORIZONTAL_ALIGNMENT_LEFT, -1, 30, P.PAPER)


## 第几个日子是几岁（和 LifeTime.at 一样的表，这里只要岁数）
class LifeTimeAge:
	const LT := preload("res://scripts/ui/life_time.gd")

	static func age(turn: int) -> int:
		return int(LT.at(turn).age)
