extends RefCounted
## 习惯在界面上的几样小部件，只画，数都是 habit_card.gd 理好的：
##   Seal    一枚圆章，刻着这个习惯的那个字
##   Ticket  挑习惯时并排的三张纸：名字、管什么用、养成 / 十年 / 三十年各到多少的一段台阶
##   Slot    「这个人」那一页上的一格：养成了的 / 等着挑的 / 还没到的坎
##   Rung    那一页上一项属性的尺子，三道坎插着小旗

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const Card := preload("res://scripts/ui/habit_card.gd")
const Sheet := preload("res://scripts/ui/habit_sheet.gd")
const STEP_NAME := ["养成", "十年", "三十年"]


## 画一枚章：r 是半径，实心的是养成了的
static func draw_seal(c: CanvasItem, at: Vector2, r: float, text: String, color: Color, solid := true, tilt := 0.0) -> void:
	c.draw_set_transform(at, tilt)
	if solid:
		c.draw_circle(Vector2.ZERO, r, color, true, -1.0, true)
		c.draw_arc(Vector2.ZERO, r * 0.84, 0.0, TAU, 56, P.PAPER_HI, maxf(1.6, r * 0.045), true)
	else:
		for i in 20:
			var a := TAU * i / 20.0
			c.draw_arc(Vector2.ZERO, r * 0.94, a, a + TAU / 34.0, 5, Color(P.INK, 0.42), 2.4, true)
	var f := P.serif()
	var fs := int(r * 1.08)
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	c.draw_string(f, Vector2(-w / 2.0, (f.get_ascent(fs) - f.get_descent(fs)) / 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, P.PAPER_HI if solid else Color(P.INK, 0.42))
	c.draw_set_transform(Vector2.ZERO)


## 居中、放不下就折行的一段字，返回占了多高
static func para(c: CanvasItem, y: float, x: float, w: float, text: String, fs: int, color: Color, f: Font) -> float:
	var h := f.get_multiline_string_size(text, HORIZONTAL_ALIGNMENT_CENTER, w, fs).y
	c.draw_multiline_string(f, Vector2(x, y + f.get_ascent(fs)), text, HORIZONTAL_ALIGNMENT_CENTER, w, fs, -1, color)
	return h


class Seal extends Control:
	var text := ""
	var color := P.QING
	var r := 60.0

	func _init(h: Dictionary, c: Color, radius := 60.0) -> void:
		text = Card.mark(h)
		color = c
		r = radius
		custom_minimum_size = Vector2(r, r) * 2.0 + Vector2(8, 8)
		size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		Sheet.draw_seal(self, size / 2.0, r, text, color, true, -0.08)


class Ticket extends BaseButton:
	const H := 520.0
	var habit: Dictionary = {}
	var color := P.QING
	var theirs := ""  ## TA 已经有这一个了：TA 的名字

	func _init(h: Dictionary, c: Color, their_name: String) -> void:
		habit = h
		color = c
		theirs = their_name
		custom_minimum_size = Vector2(0, H)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_NONE
		accessibility_name = "%s：%s" % [str(h.get("name", "")), str(Card._list(h.get("does"))[0])]
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var ci := get_canvas_item()
		var hot := is_hovered() or button_pressed
		var lift := Vector2(0, -6) if hot and not button_pressed else Vector2.ZERO
		var r := Rect2(Vector2(3, 9) + lift, size - Vector2(14, 20))
		Paper.sheet(ci, r, P.PAPER_HI, P.INK, color if hot else P.SHADE, Vector2(7, 8), 3.2)
		var cx := r.get_center().x
		var y := r.position.y
		Sheet.draw_seal(self, Vector2(cx, y + 76.0), 52.0, Card.mark(habit), color, true, deg_to_rad(float(str(habit.id).hash() % 13) - 6.0))
		Kit.text(self, Vector2(cx - P.serif().get_string_size(str(habit.name), HORIZONTAL_ALIGNMENT_LEFT, -1, 46).x / 2.0, y + 186.0), str(habit.name), 46, P.INK, false, -1.0, P.serif())
		var does := Card._list(habit.get("does"))
		var fs := P.FS_LABEL
		while fs > P.FS_CAPTION and P.display().get_string_size(str(does[0]), HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > r.size.x - 40.0:
			fs -= 1  # 差一两个字的缩一缩，别把最后一个字单独落到下一行
		Sheet.para(self, y + 212.0, r.position.x + 18.0, r.size.x - 36.0, str(does[0]), fs, P.INK, P.display())
		_steps(ci, Rect2(r.position.x + 40.0, y + 304.0, r.size.x - 80.0, 118.0), does)
		var said := str(habit.get("on", ""))
		var sh := P.font().get_multiline_string_size(said, HORIZONTAL_ALIGNMENT_CENTER, r.size.x - 24.0, P.FS_CAPTION).y
		var y2 := r.end.y - 48.0 if theirs != "" else r.end.y - 14.0 - sh  # 话长的折成两行，往上长，别掉到卡外头
		if theirs != "":
			Sheet.para(self, y2, r.position.x + 16.0, r.size.x - 32.0, "%s也有这个" % theirs, P.FS_CAPTION, P.INK_MID, P.font())
		else:
			Sheet.para(self, y2, r.position.x + 12.0, r.size.x - 24.0, said, P.FS_CAPTION, P.INK_SOFT, P.font())

	## 三级台阶：养得越久越灵
	func _steps(ci: RID, box: Rect2, does: Array) -> void:
		var w := box.size.x / 3.0
		for i in 3:
			var h := 26.0 + i * 24.0
			var bar := Rect2(box.position.x + w * i, box.end.y - h - 26.0, w - 6.0, h)
			Paper.slab(ci, bar, Color(color, [1.0, 0.5, 0.26][i]), 3.0)
			var n := Card.amount(str(does[i]))
			var fw := P.num().get_string_size(n, HORIZONTAL_ALIGNMENT_LEFT, -1, 30).x
			draw_string(P.num(), Vector2(bar.get_center().x - fw / 2.0, bar.position.y - 7.0), n, HORIZONTAL_ALIGNMENT_LEFT, -1, 30, P.INK if i == 0 else P.INK_MID)
			var lw := P.font().get_string_size(STEP_NAME[i], HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION).x
			draw_string(P.font(), Vector2(bar.get_center().x - lw / 2.0, box.end.y), STEP_NAME[i], HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION, P.INK_MID)


## 「这个人」那一页上一项属性的尺子：长到几分、三道坎插在哪
class Rung extends Control:
	var stat := "body"
	var value := 0.0
	var color := P.QING
	var marks: Array = []  ## slots() 里这一项的三格

	func _init(k: String, v: float, c: Color, m: Array) -> void:
		stat = k
		value = v
		color = c
		marks = m
		custom_minimum_size = Vector2(0, 50)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var ci := get_canvas_item()
		var y := 31.0
		Kit.text(self, Vector2(0, y + 10.0), P.STAT_NAME[stat], P.FS_BODY, P.INK, false, -1.0, P.display())
		Kit.text(self, Vector2(136, y + 13.0), str(int(floor(value + 0.001))), 40, color.darkened(0.1), true, -1.0, P.num())
		var bar := Rect2(160, y - 10.0, size.x - 164.0, 20.0)
		Kit.trough(self, bar)
		Paper.slab(ci, Rect2(bar.position, Vector2(bar.size.x * clampf(value / 100.0, 0.0, 1.0), bar.size.y)), color, 3.0)
		Kit.trough_edge(self, bar)
		for s in marks:
			var x := bar.position.x + bar.size.x * float(s.need) / 100.0
			draw_line(Vector2(x, y - 24.0), Vector2(x, y + 12.0), P.INK, 2.4, true)
			var on := str(s.state) != "far"
			var flag := PackedVector2Array([Vector2(x, y - 24.0), Vector2(x + 20.0, y - 18.0), Vector2(x, y - 12.0)])
			draw_colored_polygon(flag, color if on else P.PAPER_DARK)


class Slot extends BaseButton:
	const H := 132.0
	var slot: Dictionary = {}
	var names: Array = []   ## 还没到的坎：到了摆哪三个
	var note := ""
	var color := P.QING

	func _init(s: Dictionary, three: Array, age: int, c: Color) -> void:
		slot = s
		names = three
		note = Card.slot_note(s, age)
		color = c
		disabled = str(s.state) != "due"
		custom_minimum_size = Vector2(0, H)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		focus_mode = Control.FOCUS_NONE
		mouse_filter = Control.MOUSE_FILTER_IGNORE if disabled else Control.MOUSE_FILTER_STOP
		if not disabled:
			mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND

	func _fit(at: Vector2, text: String, fs: int, c: Color, room: float, f: Font) -> void:
		while fs > 20 and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
			fs -= 1
		draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, room, fs, c)

	func _draw() -> void:
		var ci := get_canvas_item()
		var r := Rect2(2, 2, size.x - 8.0, size.y - 8.0)
		var st := str(slot.state)
		var at := Vector2(r.position.x + 58.0, r.get_center().y)
		var tx := r.position.x + 114.0
		var room := r.end.x - tx - 12.0
		match st:
			"got":
				var h: Dictionary = slot.habit
				Paper.sheet(ci, r, P.PAPER_HI, P.INK, color, Vector2(4, 5), 2.8)
				Sheet.draw_seal(self, at, 42.0, Card.mark(h), color, true, deg_to_rad(float(str(h.id).hash() % 13) - 6.0))
				_fit(Vector2(tx, 44), str(h.name), P.FS_BODY - 2, P.INK, room - 60.0, P.display())
				for i in 3:  # 养到第几档：三个点
					draw_circle(Vector2(r.end.x - 56.0 + i * 18.0, 34.0), 6.0, color if i <= int(slot.lv) else P.PAPER_DARK, true, -1.0, true)
				_fit(Vector2(tx, 78), str(Card._list(h.get("does"))[int(slot.lv)]), P.FS_CAPTION, P.INK_MID, room, P.font())
				_fit(Vector2(tx, 110), note, P.FS_CAPTION, P.INK_SOFT, room, P.font())
			"due":
				Paper.sheet(ci, r, P.LAMP if not is_hovered() else P.LAMP.lightened(0.25), P.INK, P.SHADE, Vector2(4, 5), 2.8)
				Sheet.draw_seal(self, at, 42.0, "挑", P.INK)
				_fit(Vector2(tx, 60), str(slot.name) + "了", P.FS_BODY, P.INK, room, P.display())
				_fit(Vector2(tx, 98), note, P.FS_CAPTION, P.INK, room, P.font())
			_:
				var edge := Paper.outline(r, 7.0)
				edge.append(edge[0])
				for i in edge.size() - 1:
					draw_dashed_line(edge[i], edge[i + 1], Color(P.INK, 0.32), 2.0, 9.0)
				Sheet.draw_seal(self, at, 42.0, str(int(slot.need)), P.INK, false)
				_fit(Vector2(tx, 44), str(slot.name), P.FS_LABEL, P.INK_MID, room, P.display())
				_fit(Vector2(tx, 78), note, P.FS_CAPTION, P.INK_MID, room, P.font())
				_fit(Vector2(tx, 110), " / ".join(names), P.FS_CAPTION, P.INK_SOFT, room, P.font())
