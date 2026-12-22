extends Button
## 标题页上的一条：平时只是压在黑底上的大白字，选中（手指停上去、键盘走到）时底下劈出一片专色、字变大往右冲。
## text 照旧写整句「大字 · 小字」（声音那边认按钮上的字，main_observer.gd），画的时候拆成大小两截。

const P := preload("res://scripts/ui/palette.gd")
const Cut := preload("res://scripts/ui/cut.gd")

var big_fs := 72
var color := P.MEI
var order := 0        ## 第几条：开场时一条条甩进来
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
	custom_minimum_size = Vector2(620, big_fs * 1.42)
	mouse_entered.connect(grab_focus)


func _process(delta: float) -> void:
	_t += minf(delta, 0.05)
	var want := 1.0 if has_focus() or button_pressed else 0.0
	var was := _k
	_k = move_toward(_k, want, delta / 0.12)
	if _k != was or _t < 1.4 or want > 0.0:
		queue_redraw()


func _draw() -> void:
	var come := clampf((_t - 0.25 - order * 0.07) / 0.2, 0.0, 1.0)
	come = 1.0 - pow(1.0 - come, 3.0)
	if come <= 0.0:
		return
	var parts := text.split(" · ", true, 1)
	var big := parts[0]
	var small := parts[1] if parts.size() > 1 else ""
	var e := _k * _k * (3.0 - 2.0 * _k)
	var x := (come - 1.0) * 700.0 + e * 30.0
	var f := P.display()
	var fs := int(big_fs * (1.0 + 0.16 * e))
	var bw := f.get_string_size(big, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var sw := P.font().get_string_size(small, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION + 2).x
	var mid := size.y / 2.0
	var ci := get_canvas_item()
	if e > 0.0:
		var wide := (bw + (sw + 40.0 if small != "" else 0.0) + 100.0) * e
		var h := size.y * (1.0 + 0.05 * sin(_t * 5.0))
		Cut.fill(ci, Cut.quad(Rect2(x - 44.0, mid - h * 0.5 + 9.0, wide + 14.0, h), 20.0, 9.0, 2.0), P.PAPER_HI)
		Cut.fill(ci, Cut.quad(Rect2(x - 40.0, mid - h * 0.5, wide, h), 20.0, 7.0, 5.0), color)
	var ink := Color(P.PAPER_HI, come)
	if button_pressed:
		ink = P.INK
	var base := mid + (f.get_ascent(fs) - f.get_descent(fs)) / 2.0
	draw_string(f, Vector2(x, base), big, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, ink)
	if small != "":
		draw_string(P.font(), Vector2(x + bw + 28.0, base - 4.0), small, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_CAPTION + 2, Color(P.PAPER_HI, lerpf(0.72, 1.0, e) * come))
