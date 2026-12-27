extends RefCounted
## 爱好界面上的几样小部件，只画，字和数都是 free_text.gd 理好的（docs/PURSUITS.md、docs/UI.md）：
##   Strip      顶上那条：在做什么、几级、熟练度往前爬、离下一级还差多少
##   Making     底下那张小签：手上在做的那样东西，做到几成
##   Tab        一排大签：「和 TA」那一页的几栏
##   Pick       小签：翻页、换一栏
##   WayTicket  一种做法一张票，没开的灰着写几级开
##   Key        右下角的按钮：大字加一行小字
##   Speeds     快慢三档
##   LevelUp    升级那一下：几级、怎么叫、开了什么
##   Kept       攒下的一样东西（「攒下的」那一页）
##   Print      头一回去一个地方，自动留的那张相片
##   Away       关了游戏回来：你不在的时候，手上那样练到哪儿、做成了什么
##   Bye        接着往前过那一下：停了几天、各样练到哪儿、还惦记着什么
##   Made       做成了一样东西：从左边递进来的一张小卡

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const Icons := preload("res://scripts/ui/icons.gd")
const Seals := preload("res://scripts/ui/habit_sheet.gd")
const T := preload("res://scripts/pursuit/free_text.gd")
const Ink := preload("res://scripts/pursuit/free_ink.gd")


class Strip extends Control:
	var color := P.QING
	var head := ""       ## 吉他
	var doing := ""      ## 楼下弹给人听
	var lv := 0
	var rank := ""
	var sub := ""        ## 离 4 级还差 45%
	var k := 0.0         ## 条画到哪（0~1）
	var hot := 0.0       ## 刚长的那一下
	var tag := ""        ## 灵感来了 / 脚踝伤着，再养 6 轮
	var tag_bad := false ## 是伤：那块牌用梅色
	var tail := ""       ## 右头：第几天，或者和 TA 几比几
	var idle := false    ## 停着手：岁数还停着
	var t := 0.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	## 条在屏幕上的位置：飘字「熟练度 +10」往这儿飞
	func bar_rect() -> Rect2:
		return Rect2(112.0, size.y - 42.0, maxf(80.0, size.x - 112.0 - 24.0), 20.0)

	func _draw() -> void:
		var r := Rect2(Vector2.ZERO, size)
		Paper.sheet(get_canvas_item(), r, P.PAPER_HI, P.INK, color, Vector2(4, 6), 3.2)
		Ink.draw_level(self, Vector2(58.0, size.y / 2.0), 40.0, lv, color if not idle else P.INK_MID)
		var x := 112.0
		var base := 46.0
		x += Kit.text(self, Vector2(x, base), head, P.FS_H, P.INK, false, -1.0, P.serif()) + 16.0
		var tw := Ink.width(P.display(), tail, P.FS_CAPTION)
		var edge := size.x - 24.0
		Kit.text(self, Vector2(edge, base - 4.0), tail, P.FS_CAPTION, P.INK_MID, true, -1.0, P.display())
		edge -= tw + 20.0
		if tag != "":
			var sw := Ink.width(P.display(), tag, P.FS_CAPTION) + 24.0
			if edge - sw > x + 120.0:
				var glow := 0.75 + 0.25 * sin(t * 5.0)
				draw_rect(Rect2(edge - sw, 17.0, sw, 34.0), Color(P.LAMP, glow) if not tag_bad else P.MEI)
				Kit.text(self, Vector2(edge - 12.0, base - 4.0), tag, P.FS_CAPTION, P.INK if not tag_bad else P.PAPER_HI, true, -1.0, P.display())
				edge -= sw + 16.0
		if doing != "" and edge - x > 80.0:
			x += Kit.text(self, Vector2(x, base - 3.0), doing, P.FS_LABEL, P.INK, false, edge - x) + 16.0
		if rank != "" and edge - x > Ink.width(P.font(), rank, P.FS_CAPTION):
			Kit.text(self, Vector2(x, base - 4.0), rank, P.FS_CAPTION, P.INK_MID)
		var b := bar_rect()
		var sw2 := Ink.width(P.display(), sub, P.FS_CAPTION)
		b.size.x -= sw2 + 20.0
		Ink.draw_bar(self, b, k, color if not idle else P.INK_MID, hot)
		Kit.text(self, Vector2(size.x - 24.0, b.end.y - 1.0), sub, P.FS_CAPTION, P.INK, true, -1.0, P.display())


class Making extends Control:
	const H := 44.0
	var color := P.QING
	var title := ""
	var pct := 0         ## -1 是不画条
	var step := ""       ## 刚走到的那一步：「写了四句，划了三句」

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func want_w(room: float) -> float:
		var w := Ink.width(P.display(), title, P.FS_CAPTION) + (250.0 if pct >= 0 else 30.0)
		if step != "":
			w += Ink.width(P.font(), step, P.FS_CAPTION) + 18.0
		return minf(w, room)

	func _draw() -> void:
		Paper.sheet(get_canvas_item(), Rect2(Vector2.ZERO, size), P.PAPER_HI, P.INK, P.SHADE, Vector2(3, 4), 2.6)
		var x := 14.0
		x += Kit.text(self, Vector2(x, 31.0), title, P.FS_CAPTION, P.INK, false, -1.0, P.display()) + 14.0
		if pct >= 0:
			Ink.draw_bar(self, Rect2(x, 16.0, 120.0, 13.0), pct / 100.0, color)
			x += 132.0
			x += Kit.text(self, Vector2(x, 31.0), "%d%%" % pct, P.FS_CAPTION, P.INK_MID, false, -1.0, P.num()) + 18.0
		if step != "" and size.x - x > 60.0:
			Kit.text(self, Vector2(x, 31.0), step, P.FS_CAPTION, P.INK, false, size.x - x - 12.0)


class Tab extends BaseButton:
	var mark := ""
	var title := ""
	var sub := ""
	var color := P.QING
	var on := false

	func _init(m: String, s: String, small: String, c: Color, picked: bool) -> void:
		mark = m
		title = s
		sub = small
		color = c
		on = picked
		custom_minimum_size = Vector2(0, 92)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_NONE
		accessibility_name = "%s，%s" % [s, small]
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var r := Rect2(Vector2(2, 4), size - Vector2(10, 14))
		Paper.sheet(get_canvas_item(), r, color if on else P.PAPER_HI, P.INK, P.SHADE if on or not is_hovered() else color, Vector2(4, 5), 3.0)
		var ink := P.PAPER_HI if on else P.INK
		var tight := r.size.x < 180.0  # 八条线一排的时候：圆印收小，底下那行放不下就只留后半截（「吉他 4 级」留「4 级」）
		var x := r.position.x + (46.0 if tight else 80.0)
		var room := r.end.x - x - (4.0 if tight else 12.0)
		var small := sub
		while tight and " " in small and Ink.width(P.face(P.FS_CAPTION), small, P.FS_CAPTION) > room and small.get_slice_count(" ") > 2:
			small = small.substr(small.find(" ") + 1)
		Seals.draw_seal(self, Vector2(r.position.x + (25.0 if tight else 42.0), r.get_center().y), 17.0 if tight else 25.0, mark, P.INK if on else color)
		Kit.text(self, Vector2(x, r.position.y + 38.0), title, P.FS_BODY, ink, false, -1.0, P.serif())
		Kit.text(self, Vector2(x, r.position.y + 66.0), small, P.FS_CAPTION, Color(ink, 0.8) if on else P.INK_MID, false, room)


class Pick extends BaseButton:
	var title := ""
	var lv := 0
	var color := P.QING
	var on := false

	func _init(s: String, level: int, c: Color, picked: bool) -> void:
		title = s
		lv = level
		color = c
		on = picked
		custom_minimum_size = Vector2(Ink.width(P.display(), s, P.FS_LABEL) + (98.0 if level > 0 else 48.0), 62)
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_NONE
		accessibility_name = "%s，%d 级" % [s, level]

	func _draw() -> void:
		var r := Rect2(Vector2(2, 4), size - Vector2(8, 12))
		Paper.sheet(get_canvas_item(), r, P.INK if on else P.PAPER_HI, P.INK, color if on else P.SHADE, Vector2(3, 4), 2.6)
		var x := r.position.x + (18.0 if lv > 0 else (r.size.x - Ink.width(P.display(), title, P.FS_LABEL)) / 2.0)
		x += Kit.text(self, Vector2(x, r.get_center().y + 11.0), title, P.FS_LABEL, P.PAPER_HI if on else P.INK, false, -1.0, P.display()) + 12.0
		if lv > 0:
			Ink.draw_level(self, Vector2(x + 16.0, r.get_center().y), 17.0, lv, color, 0.0)


class WayTicket extends BaseButton:
	const H := 212.0
	var title := ""
	var where := ""
	var gain := ""
	var making := ""
	var lock := ""     ## 没开：「3 级」或者内容写的由头
	var color := P.QING
	var now := false   ## 正做着
	var duo := false   ## 得两个人
	var lead := false  ## 排头那张：影子带颜色

	func _init(w: Dictionary, why: String, place: String, make: String, c: Color, doing: bool) -> void:
		title = str(w.get("name", ""))
		gain = T.gains(w)
		where = place
		making = make
		lock = why
		color = c
		now = doing
		duo = str(w.get("who", "")) == "duo"
		disabled = why != ""
		custom_minimum_size = Vector2(0, H)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND if why == "" else Control.CURSOR_ARROW
		focus_mode = Control.FOCUS_NONE
		accessibility_name = title + ("，%s才开" % why if why != "" else "，" + gain)
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var hot := is_hovered() and not disabled
		var lift := 6.0 if hot and not button_pressed else 0.0
		var r := Rect2(Vector2(3, 9.0 - lift), size - Vector2(12, 20))
		Paper.sheet(get_canvas_item(), r, P.PAPER_HI if not disabled else P.PAPER_DARK, P.INK if not disabled else P.INK_SOFT, color if hot or now or lead else P.SHADE, Vector2(6, 7), 3.0)
		var x := r.position.x + 20.0
		var y := r.position.y
		var w := r.size.x - 40.0
		var ink := P.INK if not disabled else P.INK_MID
		var fs := 38
		while fs > P.FS_CAPTION and Ink.width(P.serif(), title, fs) > w - (96.0 if now else 0.0):
			fs -= 2
		Kit.text(self, Vector2(x, y + 54.0), title, fs, ink, false, w, P.serif())
		if now:
			Kit.text(self, Vector2(r.end.x - 18.0, y + 50.0), "正做着", P.FS_CAPTION, color, true, -1.0, P.display())
		if where != "":
			Kit.text(self, Vector2(x, y + 92.0), where, P.FS_CAPTION, P.INK_MID, false, w)
		Kit.text(self, Vector2(x, y + 126.0), gain, P.FS_CAPTION, color.darkened(0.12) if not disabled else P.INK_MID, false, w, P.display())
		Kit.hair(self, Vector2(x, y + 142.0), Vector2(r.end.x - 20.0, y + 142.0))
		if disabled:
			Icons.draw(self, "lock", Vector2(x + 12.0, y + 164.0), 13.0, Color(0, 0, 0, 0), P.INK_MID)
			Kit.text(self, Vector2(x + 36.0, y + 173.0), lock + ("开" if lock.ends_with("级") else ""), P.FS_CAPTION, P.INK_MID, false, w - 36.0, P.display())
		elif making != "":
			Kit.text(self, Vector2(x, y + 173.0), making, P.FS_CAPTION, P.INK, false, w)
		elif duo:
			Kit.text(self, Vector2(x, y + 173.0), "得两个人一起", P.FS_CAPTION, P.INK, false, w)


class Key extends BaseButton:
	var title := ""
	var sub := ""
	var look := "paper"   ## primary 自己的颜色 / paper 白纸
	var color := P.QING

	func _init(l: String, on_press: Callable) -> void:
		look = l
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_NONE
		pressed.connect(on_press)
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)
		button_down.connect(queue_redraw)
		button_up.connect(queue_redraw)

	func put(t: String, s: String, c: Color, l := look) -> void:
		if t == title and s == sub and c == color and l == look:
			return
		title = t
		sub = s
		color = c
		look = l
		accessibility_name = t + ("，" + s if s != "" else "")
		queue_redraw()

	func _draw() -> void:
		var down := button_pressed
		var r := Rect2(Vector2(2, 4 if down else 1), size - Vector2(9, 10))
		var big := look == "primary"
		Paper.sheet(get_canvas_item(), r, P.INK if big else P.PAPER_HI, P.INK, color if big or is_hovered() else P.SHADE, Vector2(2, 2) if down else Vector2(5, 7), 3.2)
		var ink := P.PAPER_HI if big else P.INK
		var fs := P.FS_H if big else P.FS_BODY
		while fs > P.FS_CAPTION and Ink.width(P.display(), title, fs) > r.size.x - 32.0:
			fs -= 1
		var x := r.position.x + (r.size.x - Ink.width(P.display(), title, fs)) / 2.0
		var mid := r.get_center().y
		Kit.text(self, Vector2(x, mid + (fs * 0.36 if sub == "" else 0.0)), title, fs, ink, false, -1.0, P.display())
		if sub != "":
			var sw := minf(Ink.width(P.font(), sub, P.FS_CAPTION), r.size.x - 24.0)
			Kit.text(self, Vector2(r.position.x + (r.size.x - sw) / 2.0, mid + 33.0), sub, P.FS_CAPTION, Color(ink, 0.8) if big else P.INK_MID, false, r.size.x - 24.0)


class Speeds extends Control:
	signal picked(spd: int)
	const GO := [[1, "慢慢过"], [3, "平常"], [7, "快些"]]
	const CELL := Vector2(112, 60)
	var now := 3
	var color := P.QING

	func _init() -> void:
		size = Vector2(CELL.x * GO.size(), CELL.y)
		custom_minimum_size = size
		mouse_filter = Control.MOUSE_FILTER_STOP
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		accessibility_name = "快慢"

	func _gui_input(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
			accept_event()
			picked.emit(int(GO[clampi(int(e.position.x / CELL.x), 0, GO.size() - 1)][0]))

	func _draw() -> void:
		Paper.sheet(get_canvas_item(), Rect2(Vector2.ZERO, size - Vector2(4, 8)), P.PAPER_HI, P.INK, P.SHADE, Vector2(3, 5), 2.6)
		for i in GO.size():
			var on := int(GO[i][0]) == now
			var cell := Rect2(CELL.x * i, 0, CELL.x, size.y - 8.0)
			if on:
				draw_rect(cell.grow(-6.0), color)
			var s := str(GO[i][1])
			var w := Ink.width(P.display(), s, P.FS_CAPTION)
			Kit.text(self, Vector2(cell.position.x + (CELL.x - w) / 2.0, cell.get_center().y + 9.0), s, P.FS_CAPTION, P.PAPER_HI if on else P.INK, false, -1.0, P.display())


## 升级：一张横幅从底下升上来，盖一颗印；开了新做法的，点一下就换过去
class LevelUp extends BaseButton:
	const W := 760.0   ## 至少这么宽
	const LEFT := 184.0  ## 印右边，字从这儿起
	const H := 178.0
	var color := P.QING
	var lv := 0
	var head := ""
	var rank := ""
	var open: Array = []
	var over := ""     ## 卡了一回才升的：怎么过去的
	var trying := ""   ## 轮着来的，自己已经去试的那种
	var ring := 0      ## 十级往上：功夫第几层
	var stamp := 0.0   ## 印盖下来走到哪（0~1）

	func _init(c: Color, name: String, level: int, called: String, ways: Array, passed := "", layer := 0) -> void:
		color = c
		head = name
		lv = level
		rank = called
		open = ways
		over = passed
		ring = layer
		# 名字长、叫法也长的（好好学习 10 级、场上场下都看得懂）纸条跟着放宽，字不裁
		size = Vector2(maxf(W, rank_x() + Ink.width(P.display(), rank, P.FS_BODY) + 36.0), H if not ways.is_empty() else H - 44.0)
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		pivot_offset = size / 2.0
		accessibility_name = "%s功夫第 %d 层" % [name, layer] if layer > 0 else "%s %d 级，%s" % [name, level, called]

	func title() -> String:
		return "%s · 功夫第 %d 层" % [head, ring] if ring > 0 else "%s %d 级" % [head, lv]

	## 「怎么叫」从哪儿写起：跟在标题后头
	func rank_x() -> float:
		return LEFT + Ink.width(P.serif(), title(), P.FS_TITLE) + 20.0

	func _draw() -> void:
		Paper.sheet(get_canvas_item(), Rect2(Vector2.ZERO, size), P.PAPER_HI, P.INK, color, Vector2(7, 9), 4.0)
		draw_rect(Rect2(4, 4, size.x - 8.0, 10), P.LAMP)
		var s := lerpf(2.6, 1.0, clampf(stamp, 0.0, 1.0))
		if stamp > 0.0:
			Ink.draw_level(self, Vector2(96.0, size.y / 2.0 + 5.0), 58.0 * s, lv, Color(color, minf(1.0, stamp * 1.4)), -0.12)
			if stamp < 1.0:
				draw_arc(Vector2(96.0, size.y / 2.0 + 5.0), 62.0 + 60.0 * stamp, 0.0, TAU, 48, Color(P.LAMP, 1.0 - stamp), 6.0, true)
		var x := LEFT
		Kit.text(self, Vector2(x, 74.0), title(), P.FS_TITLE, P.INK, false, -1.0, P.serif())
		Kit.text(self, Vector2(rank_x(), 70.0), rank, P.FS_BODY, color, false, -1.0, P.display())
		if open.is_empty():
			Kit.text(self, Vector2(x, 114.0), "本事又长了一点，做出来的东西也更好了" if ring > 0 else (over if over != "" else "手上越来越有数了"), P.FS_CAPTION, P.INK_MID)
			return
		Kit.text(self, Vector2(x, 114.0), "会了：" + "、".join(PackedStringArray(open)), P.FS_LABEL, P.INK, false, size.x - x - 24.0)
		Kit.text(self, Vector2(x, 152.0), (over + "。" if over != "" else "") + ("这就去试试%s" % trying if trying != "" else "点一下，换成%s" % str(open[0])), P.FS_CAPTION, P.INK_MID, false, size.x - x - 24.0)


class Bye extends BaseButton:
	const W := 760.0
	var color := P.QING
	var days := 1
	var rows: Array = []   ## [叫什么, 练到哪儿]
	var aim := ""

	func _init(c: Color, n: int, r: Array, left: String) -> void:
		color = c
		days = n
		rows = r
		aim = left
		size = Vector2(W, 96.0 + rows.size() * 44.0 + (46.0 if aim != "" else 0.0))
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		accessibility_name = "停了 %d 天" % days
		pressed.connect(queue_free)

	func _draw() -> void:
		Paper.sheet(get_canvas_item(), Rect2(Vector2.ZERO, size), P.PAPER_HI, P.INK, color, Vector2(7, 9), 4.0)
		Paper.tape(self, Vector2(size.x / 2.0, 0.0), 150.0)
		Kit.text(self, Vector2(32.0, 60.0), "停了 %d 天" % days, P.FS_H, P.INK, false, -1.0, P.serif())
		Kit.text(self, Vector2(W - 32.0, 58.0), "岁数接着走", P.FS_CAPTION, P.INK_MID, true)
		var y := 108.0
		for r in rows:
			Kit.text(self, Vector2(32.0, y), str(r[0]), P.FS_LABEL, P.INK, false, -1.0, P.display())
			Kit.text(self, Vector2(W - 32.0, y), str(r[1]), P.FS_LABEL, color, true, -1.0, P.display())
			y += 44.0
		if aim != "":
			Kit.hair(self, Vector2(32.0, y - 24.0), Vector2(W - 32.0, y - 24.0))
			Kit.text(self, Vector2(32.0, y + 12.0), "还惦记着 " + aim, P.FS_CAPTION, P.INK_MID, false, W - 64.0)


## 头一回带着手上的活去一个地方，自动留的那张（roam_photo.gd）。点一下收起来
class Print extends BaseButton:
	const PIC := Vector2(512, 288)
	const RIM := 16.0
	var color := P.QING
	var tex: Texture2D
	var place := ""

	func _init(c: Color, img: Image, name: String) -> void:
		color = c
		var small: Image = img.duplicate()
		small.resize(int(PIC.x), int(PIC.y), Image.INTERPOLATE_LANCZOS)
		tex = ImageTexture.create_from_image(small)
		place = name
		size = Vector2(PIC.x + RIM * 2.0, PIC.y + RIM + 66.0)
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		accessibility_name = "头一回来%s，照片进相册了" % place
		pressed.connect(queue_free)

	func _draw() -> void:
		Paper.sheet(get_canvas_item(), Rect2(Vector2.ZERO, size), P.PAPER_HI, P.INK, color, Vector2(7, 9), 4.0)
		draw_texture_rect(tex, Rect2(Vector2(RIM, RIM), PIC), false)
		Kit.text(self, Vector2(RIM + 6.0, size.y - 24.0), "头一回来" + place, P.FS_BODY, P.INK, false, 340.0, P.serif())
		Kit.text(self, Vector2(size.x - RIM - 6.0, size.y - 24.0), "进相册了", P.FS_CAPTION, P.INK_MID, true)


## 关了游戏又回来：手上的活没搁下，练到哪儿、做成了什么（server/src/free_away.ts）。点一下收起来
class Away extends BaseButton:
	const W := 760.0
	const ROW := 42.0
	var color := P.QING
	var hours := 1
	var row: Array = []    ## [叫什么, 练到哪儿]
	var made: Array = []   ## 做成的那几样叫什么
	var more := 0

	func _init(c: Color, h: int, r: Array, names: Array, left: int) -> void:
		color = c
		hours = h
		row = r
		made = names
		more = left
		size = Vector2(W, 184.0 + made.size() * ROW)
		focus_mode = Control.FOCUS_NONE
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		accessibility_name = "你不在的时候，%s，%s" % [str(r[0]), str(r[1])]
		pressed.connect(queue_free)

	func _draw() -> void:
		Paper.sheet(get_canvas_item(), Rect2(Vector2.ZERO, size), P.PAPER_HI, P.INK, color, Vector2(7, 9), 4.0)
		Paper.tape(self, Vector2(size.x / 2.0, 0.0), 150.0)
		Kit.text(self, Vector2(32.0, 60.0), "你不在的时候", P.FS_H, P.INK, false, -1.0, P.serif())
		Kit.text(self, Vector2(W - 32.0, 58.0), "走开 %d 个钟头" % hours if hours > 0 else "走开一会儿", P.FS_CAPTION, P.INK_MID, true)
		Kit.text(self, Vector2(32.0, 112.0), str(row[0]), P.FS_LABEL, P.INK, false, -1.0, P.display())
		Kit.text(self, Vector2(W - 32.0, 112.0), str(row[1]), P.FS_LABEL, color, true, -1.0, P.display())
		var y := 154.0
		for i in made.size():
			Ink.draw_star(self, Vector2(44.0, y - 8.0), 10.0, true)
			Kit.text(self, Vector2(66.0, y), str(made[i]), P.FS_BODY, P.INK, false, W - 300.0, P.serif())
			if i == 0:
				Kit.text(self, Vector2(W - 32.0, y), "做成 %d 样" % (made.size() + more), P.FS_CAPTION, P.INK_MID, true)
			y += ROW
		Kit.text(self, Vector2(32.0, size.y - 26.0), "手上的活一直没搁下，岁数还停在这儿", P.FS_CAPTION, P.INK_MID, false, W - 64.0)


## 攒下的一样：票面朝上摆着，看看，点不动
class Kept extends Control:
	const H := 146.0
	var color := P.QING
	var title := ""
	var sub := ""
	var stars := 0
	var best := false

	func _init(c: Color, name: String, line: String, n: int, top: bool) -> void:
		color = c
		title = name
		sub = line
		stars = n
		best = top
		custom_minimum_size = Vector2(0, H)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		accessibility_name = "%s，%s，%d 颗星" % [name, line, n]

	func _draw() -> void:
		var r := Rect2(Vector2(3, 6), size - Vector2(12, 16))
		Paper.sheet(get_canvas_item(), r, P.PAPER_HI, P.INK, color, Vector2(5, 6), 3.0)
		var w := r.size.x - 36.0
		var fs := P.FS_BODY
		while fs > P.FS_CAPTION and Ink.width(P.serif(), title, fs) > w:
			fs -= 1
		Kit.text(self, Vector2(r.position.x + 18.0, r.position.y + 42.0), title, fs, P.INK, false, w, P.serif())
		Kit.text(self, Vector2(r.position.x + 18.0, r.position.y + 74.0), sub, P.FS_CAPTION, P.INK_MID, false, w)
		for i in 5:
			Ink.draw_star(self, Vector2(r.position.x + 30.0 + i * 27.0, r.position.y + 100.0), 11.0, i < stars)
		if best:
			Kit.text(self, Vector2(r.end.x - 16.0, r.position.y + 109.0), "最好的一件", P.FS_CAPTION, color, true, -1.0, P.display())


## 做成了一样东西
class Made extends Control:
	const W := 470.0
	var color := P.QING
	var title := ""
	var text := ""
	var stars := 0
	var won: Variant = null
	var head := ""       ## 那行小字：做成了 / 赢了 / 季度考评。服务器给了就用它的
	var with := ""
	var next := ""       ## 接着做哪一样，已经起了几成头
	var wide := W        ## 从前和如今两张并排的，放宽一点
	var art_h := 0.0     ## 画画的那张：上头留这么高给画

	func _init(c: Color, m: Dictionary, partner: String, art := 0.0, across := W) -> void:
		wide = across
		color = c
		title = str(m.get("title", ""))
		text = str(m.get("text", ""))
		stars = T.stars(int(m.get("q", 60)))
		won = m.get("won")
		head = str(m.get("head", ""))
		if head != "":
			stars = int(m.get("rate", 0))
		else:
			head = "没赢" if won == false else ("赢了" if won == true else "做成了")
		with = "和%s一起" % partner if bool(m.get("with", false)) else ""
		art_h = art
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		var lines := P.font().get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, wide - 48.0, P.FS_CAPTION).y
		var then: Variant = m.get("next")
		if then is Array and then.size() == 2:
			next = "接着做 %s" % str(then[0]) + ("  %d%%" % int(then[1]) if int(then[1]) > 0 else "")
		size = Vector2(wide, art_h + 122.0 + lines + (44.0 if next != "" else 0.0))

	func _draw() -> void:
		Paper.sheet(get_canvas_item(), Rect2(Vector2.ZERO, size), P.PAPER_HI, P.INK, color, Vector2(5, 7), 3.4)
		Paper.tape(self, Vector2(size.x / 2.0, 2.0), 130.0)
		var y := art_h + 28.0
		Kit.text(self, Vector2(24.0, y + 18.0), head + (" · " + with if with != "" else ""), P.FS_CAPTION, color, false, -1.0, P.display())
		if won != false and stars > 0:
			for i in 5:
				Ink.draw_star(self, Vector2(size.x - 32.0 - (4 - i) * 28.0, y + 9.0), 11.0, i < stars)
		var fs := P.FS_H
		while fs > P.FS_LABEL and Ink.width(P.serif(), title, fs) > size.x - 48.0:
			fs -= 2
		Kit.text(self, Vector2(24.0, y + 66.0), title, fs, P.INK, false, size.x - 48.0, P.serif())
		draw_multiline_string(P.font(), Vector2(24.0, y + 82.0 + P.font().get_ascent(P.FS_CAPTION)), text, HORIZONTAL_ALIGNMENT_LEFT, size.x - 48.0, P.FS_CAPTION, -1, P.INK_MID)
		if next != "":
			Kit.hair(self, Vector2(24.0, size.y - 52.0), Vector2(size.x - 24.0, size.y - 52.0))
			Kit.text(self, Vector2(24.0, size.y - 20.0), next, P.FS_CAPTION, color.darkened(0.12), false, size.x - 48.0, P.display())
