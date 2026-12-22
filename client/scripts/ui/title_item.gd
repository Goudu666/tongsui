extends Button
## 标题页上的一条：纸上一行大宋体字、后头一行小字。选中（手指停上去、键盘走到）时底下划一道专色，前头点一个圆点。
## text 照旧写整句「大字 · 小字」（声音那边认按钮上的字，main_observer.gd），画的时候拆成大小两截。

const P := preload("res://scripts/ui/palette.gd")
const Paper := preload("res://scripts/ui/paper.gd")

var big_fs := 60
var color := P.MEI
var order := 0        ## 第几条：开场时一条条出来
var _k := 0.0         ## 选中几成
var _t := 0.0


func _init(p_text: String, p_fs: int, p_color: Color, p_order: int) -> void:
	text = p_text
	big_fs = p_fs
	color = p_color
	order = p_order
	for st in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		add_theme_stylebox_override(st, StyleBoxEmpty.new())
	for c in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		add_theme_color_override(c, Color(0, 0, 0, 0))
	add_theme_font_size_override("font_size", 8)
	custom_minimum_size = Vector2(620, big_fs * 1.55)
	mouse_entered.connect(grab_focus)


func _process(delta: float) -> void:
	_t += minf(delta, 0.05)
	var want := 1.0 if has_focus() or button_pressed else 0.0
	var was := _k
	_k = move_toward(_k, want, delta / 0.14)
	if _k != was or _t < 1.4:
		queue_redraw()


func _draw() -> void:
	var come := clampf((_t - 0.25 - order * 0.06) / 0.2, 0.0, 1.0)
	come = 1.0 - pow(1.0 - come, 3.0)
	if come <= 0.0:
		return
	var parts := text.split(" · ", true, 1)
	var big := parts[0]
	var small := parts[1] if parts.size() > 1 else ""
	var e := _k * _k * (3.0 - 2.0 * _k)
	var x := (come - 1.0) * 60.0 + 44.0 + e * 6.0
	var f := P.serif()
	var bw := f.get_string_size(big, HORIZONTAL_ALIGNMENT_LEFT, -1, big_fs).x
	var base := size.y / 2.0 + (f.get_ascent(big_fs) - f.get_descent(big_fs)) / 2.0
	var ci := get_canvas_item()
	if e > 0.0:
		Paper.marker(ci, Rect2(x, base - big_fs * 0.10, bw * e, big_fs * 0.24), color, order + 1.0)
		draw_circle(Vector2(x - 28.0, size.y / 2.0 + 3.0), 9.0 * e, color, true, -1.0, true)
	draw_string(f, Vector2(x, base + (2.0 if button_pressed else 0.0)), big, HORIZONTAL_ALIGNMENT_LEFT, -1, big_fs, Color(P.INK, come))
	if small != "":
		draw_string(P.font(), Vector2(x + bw + 24.0, base - 3.0), small, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION + 2, Color(P.INK_MID, come))
