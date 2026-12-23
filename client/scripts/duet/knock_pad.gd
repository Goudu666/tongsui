extends Control
## 主线里「敲三下」那一项选下去以后，卡片换成的这一块：自己动手敲完，才算选了（docs/KNOCK.md 第四节）。
## 按选项的那一下就是头一下，还差两下。敲到一半不动了也不催，过几秒照样算数。

const P := preload("res://scripts/ui/palette.gd")

signal struck
signal finished

const PATIENCE := 6.0   ## 停了这么久就当敲完了
const SETTLE := 0.55    ## 第三下的余音

var role := "qing"
var n := 0
var _t := 0.0
var _at := -9.0


func _init(p_role: String) -> void:
	role = p_role
	custom_minimum_size = Vector2(0, 300)
	size_flags_horizontal = Control.SIZE_EXPAND_FILL
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	accessibility_name = "敲三下"


## 敲到第几下了（1 到 3）
func beat(count: int) -> void:
	n = count
	_at = _t


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if n < 3:
			struck.emit()


func _process(delta: float) -> void:
	_t += delta
	if _t - maxf(_at, 0.0) > (SETTLE if n >= 3 else PATIENCE):
		set_process(false)
		finished.emit()
	queue_redraw()


func _draw() -> void:
	var mid := size / 2.0
	var col := P.role_color(role)
	for i in 3:
		var c := mid + Vector2((i - 1) * 190.0, -10)
		draw_circle(c, 52.0, col if i < n else P.PAPER_DARK, true, -1.0, true)
		draw_arc(c, 52.0, 0, TAU, 64, P.INK, 4.0, true)
	if n > 0:
		var k := (_t - _at) / 0.5
		if k < 1.0:
			draw_arc(mid + Vector2((n - 2) * 190.0, -10), 52.0 + 70.0 * k, 0, TAU, 64, Color(col, 1.0 - k), 7.0, true)
	var left := ["敲三下。快慢随你。", "还差两下。", "还差一下。", ""]
	draw_string(P.font(), Vector2(0, size.y - 22), left[clampi(n, 0, 3)], HORIZONTAL_ALIGNMENT_CENTER, size.x, P.FS_LABEL, P.INK_MID)
