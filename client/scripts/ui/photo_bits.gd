extends RefCounted
## 取景框里用的两样小东西：一枚签（挑一个）、一把尺（拨多少）。纸和墨线都从 paper.gd 出，跟别处的按钮是一家。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")


## 一枚签：选中的整条变自己的颜色。swatch 给了颜色，左头印一块（胶卷用）
class Chip extends Button:
	var on := false:
		set(v):
			on = v
			queue_redraw()
	var swatch: Array = []
	var fs := P.FS_LABEL

	func _init(p_text: String, press: Callable, h := 64.0, p_swatch: Array = []) -> void:
		text = p_text
		swatch = p_swatch
		focus_mode = Control.FOCUS_NONE
		for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
			add_theme_stylebox_override(st, StyleBoxEmpty.new())
		for c in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_disabled_color", "font_focus_color"]:
			add_theme_color_override(c, Color(0, 0, 0, 0))
		custom_minimum_size = Vector2(maxf(P.display().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 40.0 + (34.0 if not swatch.is_empty() else 0.0), 84.0), h)
		pressed.connect(press)

	func say(s: String) -> void:
		if s != text:
			text = s
			custom_minimum_size.x = maxf(P.display().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x + 40.0, custom_minimum_size.x)
			queue_redraw()

	func _draw() -> void:
		var hot := on or (is_hovered() and not disabled) or button_pressed
		var r := Rect2(Vector2(2, 2), size - Vector2(8, 8))
		if button_pressed:
			r.position += Vector2(3, 3)
		Paper.sheet(get_canvas_item(), r, Kit.accent if hot else (P.PAPER_DARK if disabled else P.PAPER_HI), P.INK, P.SHADE, Vector2(4, 4), 2.6)
		var f := P.display()
		var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
		var left := 0.0
		if not swatch.is_empty():
			left = 34.0
			var at := Vector2(r.position.x + (r.size.x - w - left) * 0.5, r.get_center().y - 12)
			for i in swatch.size():
				draw_rect(Rect2(at + Vector2(24.0 / swatch.size() * i, 0), Vector2(24.0 / swatch.size(), 24)), swatch[i])
			draw_rect(Rect2(at, Vector2(24, 24)), P.INK, false, 2.0)
		draw_string(f, Vector2(r.position.x + (r.size.x - w + left) * 0.5, r.get_center().y + (f.get_ascent(fs) - f.get_descent(fs)) * 0.5), text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, P.PAPER_HI if hot else (P.INK_SOFT if disabled else P.INK))


## 一把尺：左头是名字，中间拨，右头是读数。band 给一排颜色就把尺子涂成那样（钟点用一天的天色）
class Slide extends Control:
	signal moved(v: float)
	var title := ""
	var lo := 0.0
	var hi := 1.0
	var value := 0.0
	var read: Callable
	var band: PackedColorArray = []
	var zero := NAN          ## 有个「正中」的：拨到跟前自己吸过去
	var _held := false

	func _init(p_title: String, p_lo: float, p_hi: float, p_read: Callable) -> void:
		title = p_title
		lo = p_lo
		hi = p_hi
		read = p_read
		custom_minimum_size = Vector2(380, 64)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL

	func put(v: float) -> void:
		value = clampf(v, lo, hi)
		queue_redraw()

	func _rail() -> Rect2:
		var left := P.display().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL).x + 30.0
		return Rect2(left, size.y * 0.5 - 13.0, maxf(size.x - left - 112.0, 40.0), 26.0)

	func _gui_input(e: InputEvent) -> void:
		var mb := e as InputEventMouseButton
		if mb != null and mb.button_index == MOUSE_BUTTON_LEFT:
			_held = mb.pressed
			if _held:
				_to(mb.position.x)
			accept_event()
		elif e is InputEventMouseMotion and _held:
			_to((e as InputEventMouseMotion).position.x)
			accept_event()

	func _to(x: float) -> void:
		var r := _rail()
		var v := lerpf(lo, hi, clampf((x - r.position.x) / r.size.x, 0.0, 1.0))
		if is_finite(zero) and absf(v - zero) < (hi - lo) * 0.025:
			v = zero
		put(v)
		moved.emit(value)

	func _draw() -> void:
		var ci := get_canvas_item()
		var f := P.display()
		var base := size.y * 0.5 + (f.get_ascent(P.FS_LABEL) - f.get_descent(P.FS_LABEL)) * 0.5
		draw_string(f, Vector2(4, base), title, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, P.INK)
		var r := _rail()
		var u := (value - lo) / maxf(hi - lo, 0.001)
		if band.is_empty():
			Paper.slab(ci, r, P.PAPER_DARK, 4.0)
			var from := clampf((zero - lo) / (hi - lo), 0.0, 1.0) if is_finite(zero) else 0.0
			draw_rect(Rect2(r.position.x + r.size.x * minf(from, u), r.position.y + 2, r.size.x * absf(u - from), r.size.y - 4), Kit.accent)
		else:
			var w := r.size.x / band.size()
			for i in band.size():
				draw_rect(Rect2(r.position.x + w * i, r.position.y, w + 1.0, r.size.y), band[i])
		Paper.stroke(ci, Paper.outline(r, 4.0), P.INK, 2.4, true, r.size.x)
		var at := Vector2(r.position.x + r.size.x * u, r.get_center().y)
		Paper.sheet(ci, Rect2(at - Vector2(13, 24), Vector2(26, 48)), P.PAPER_HI, P.INK, P.SHADE, Vector2(3, 4), 2.6)
		draw_line(at - Vector2(0, 11), at + Vector2(0, 11), P.INK, 2.0)
		draw_string(f, Vector2(size.x - 98.0, base), str(read.call(value)), HORIZONTAL_ALIGNMENT_RIGHT, 94.0, P.FS_LABEL, P.INK_MID)
