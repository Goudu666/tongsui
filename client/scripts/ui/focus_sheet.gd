extends RefCounted
## 心思在界面上的几样小部件，只画，字和数都是 focus_card.gd 理好的：
##   Ticket  定心思时摆开的一张：章、名字、会怎么过、长什么亏什么、照这样过下一道关够不够得着
##   Bar     自己翻页的那条线：走到头就翻，碰一下就停

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const Card := preload("res://scripts/ui/focus_card.gd")
const Seals := preload("res://scripts/ui/habit_sheet.gd")


class Ticket extends BaseButton:
	const H := 300.0
	var focus: Dictionary = {}
	var title := ""
	var color := P.QING
	var aim: Dictionary = {}
	var kept := false    ## 上一段就是它：接着来，劲头不断
	var theirs := ""     ## TA 定的也是这一样：TA 的名字
	var their_color := P.MEI

	func _init(f: Dictionary, stage: String, c: Color, a: Dictionary, keep: bool, their_name: String, their_c: Color) -> void:
		focus = f
		title = Card.name_of(f, stage)
		color = c
		aim = a
		kept = keep
		theirs = their_name
		their_color = their_c
		custom_minimum_size = Vector2(0, H)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_NONE
		accessibility_name = "%s：%s。%s" % [title, str(f.get("do", "")), str(f.get("cost", ""))]
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	static func _w(f: Font, text: String) -> float:
		return f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION).x

	## 两个人定了同一样：名字长、票窄就不写名字
	func _same(room: float) -> String:
		var full := "%s也定了这个，劲头快一倍" % theirs
		return full if _w(P.display(), full) <= room else "两人一样，劲头快一倍"

	func _fit(at: Vector2, text: String, fs: int, c: Color, room: float, f: Font) -> void:
		while fs > P.FS_CAPTION and f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > room:
			fs -= 1
		draw_string(f, at, text, HORIZONTAL_ALIGNMENT_LEFT, room, fs, c)

	func _draw() -> void:
		var ci := get_canvas_item()
		var hot := is_hovered() or button_pressed
		var r := Rect2(Vector2(3, 9 - (6 if hot and not button_pressed else 0)), size - Vector2(12, 20))
		Paper.sheet(ci, r, P.PAPER_HI, P.INK, color if hot or kept else P.SHADE, Vector2(6, 7), 3.0)
		var x := r.position.x + 20.0
		var y := r.position.y
		var w := r.size.x - 40.0
		Seals.draw_seal(self, Vector2(x + 28.0, y + 48.0), 30.0, Card.mark(focus), color, true, deg_to_rad(float(str(focus.id).hash() % 13) - 6.0))
		_fit(Vector2(x + 72.0, y + 61.0), title, 38, P.INK, w - 72.0, P.serif())
		var tw := P.font()
		var said := str(focus.get("do", ""))
		draw_multiline_string(tw, Vector2(x, y + 92.0 + tw.get_ascent(P.FS_CAPTION)), said, HORIZONTAL_ALIGNMENT_LEFT, w, P.FS_CAPTION, 2, P.INK)
		# 长什么、亏什么：没有白给的
		var ly := y + 192.0
		var up := "长 " + Card.marks(focus, "up")
		var up_w := _w(P.display(), up)
		_fit(Vector2(x, ly), up, P.FS_CAPTION, color.darkened(0.12), w, P.display())
		_fit(Vector2(x + up_w + 16.0, ly), "亏 " + Card.marks(focus, "down"), P.FS_CAPTION, P.INK_MID, w - up_w - 16.0, P.display())
		Kit.hair(self, Vector2(x, y + 209.0), Vector2(r.end.x - 20.0, y + 209.0))
		var note := Card.aim_text(aim)
		if theirs != "":
			_fit(Vector2(x, y + 245.0), _same(w), P.FS_CAPTION, their_color, w, P.display())
		elif kept:
			_fit(Vector2(x, y + 245.0), "接着来，劲头不断", P.FS_CAPTION, P.INK, w, P.display())
		elif note != "":
			if bool(aim.hit):
				draw_circle(Vector2(x + 7.0, y + 237.0), 7.0, P.LAMP, true, -1.0, true)
				draw_arc(Vector2(x + 7.0, y + 237.0), 7.0, 0.0, TAU, 24, P.INK, 2.0, true)
			_fit(Vector2(x + (22.0 if bool(aim.hit) else 0.0), y + 245.0), note, P.FS_CAPTION, P.INK if bool(aim.hit) else P.INK_MID, w - 22.0, P.font())
		else:
			_fit(Vector2(x, y + 245.0), str(focus.get("cost", "")), P.FS_CAPTION, P.INK_MID, w, P.font())


class Bar extends Control:
	var k := 0.0
	var lift := 0.0  ## 画高多少：和钉在底下的按钮叠在一个格子里时，抬到按钮上头
	var color := P.QING

	func _init(c: Color) -> void:
		color = c
		custom_minimum_size = Vector2(0, 8)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		draw_rect(Rect2(0, 2 - lift, size.x, 4), P.HAIR)
		draw_rect(Rect2(0, 1 - lift, size.x * clampf(k, 0.0, 1.0), 6), color)
