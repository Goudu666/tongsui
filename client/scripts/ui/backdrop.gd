extends Control
## 弹窗后头：世界还在，只是褪了色，像隔着一层薄纸看（main.gd → _open_modal）。人像直接站在上头，不垫色块。
## 连着弹（结果卡接着选项卡）不重来。

const P := preload("res://scripts/ui/palette.gd")

const IN := 0.16

var _t := 0.0


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func play(again: bool) -> void:
	if again:
		_t = 0.0
		set_process(true)


func _process(delta: float) -> void:
	_t += delta
	queue_redraw()
	if _t > IN:
		set_process(false)


func _draw() -> void:
	var k := clampf(_t / IN, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(P.PAPER, 0.6 * k))
	# 底下淡、人和卡片站得住；顶上再盖厚一点，HUD 退到后头
	var top := Color(P.PAPER, 0.42 * k)
	var none := Color(P.PAPER, 0.0)
	draw_polygon(PackedVector2Array([Vector2.ZERO, Vector2(size.x, 0), Vector2(size.x, 300), Vector2(0, 300)]), PackedColorArray([top, top, none, none]))
