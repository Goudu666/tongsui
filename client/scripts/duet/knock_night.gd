extends Control
## 最后一个傍晚落了幕，关灯以后的那一小会儿（docs/KNOCK.md 第二节）：黑着，只有三个点，敲了，那边也敲三下。
## 不说这是最后一回：玩的人和里头的人一样，第二天早上才知道。不敲也行，自己会睡着。

const P := preload("res://scripts/ui/palette.gd")
const Mark := preload("res://scripts/duet/knock_mark.gd")

signal struck
signal closed

const IN := 1.2
const WAIT := 14.0       ## 谁也没敲：睡着了
const AFTER := 4.5       ## 我敲完了，再等那边这么久
const BOTH := 2.6        ## 两边都敲过了，留一会儿
const OUT := 1.2
const WIDE := 300.0
const LANE := 34.0       ## 我的那行在上，TA 的在下

var me := "qing"
var them := "TA"
var gaps: Array = []
var _t := 0.0
var _quiet := 0.0        ## 上一下过去多久了
var _n := {"qing": 0, "mei": 0}
var _hit := {"qing": -9.0, "mei": -9.0}
var _out := -1.0
var _first := ""         ## 谁先敲的


func _init(p_me: String, p_them: String, p_gaps: Array) -> void:
	me = p_me
	them = p_them
	gaps = p_gaps
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	accessibility_name = "关了灯，敲三下"


func beat(role: String, i: int) -> void:
	if _first == "":
		_first = role
	_n[role] = i + 1
	_hit[role] = _t
	_quiet = 0.0


func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		struck.emit()


## 我那三下敲完了：再点一下就睡
func done() -> bool:
	return int(_n[me]) >= 3


## 睡了：慢慢收掉
func sleep() -> void:
	if _out < 0.0 and _quiet > 0.6:
		_out = 0.0


func _patience() -> float:
	if int(_n[me]) < 3:
		return WAIT
	return BOTH if int(_n[Mark.other(me)]) >= 3 else AFTER


func _process(delta: float) -> void:
	_t += delta
	_quiet += delta
	if _out >= 0.0:
		_out += delta
		if _out > OUT:
			set_process(false)
			closed.emit()
	elif _quiet > _patience():
		sleep()
	queue_redraw()


func words() -> String:
	if int(_n[Mark.other(me)]) >= 3:
		if int(_n[me]) < 3:
			return "%s敲了三下。" % them
		return "你也回了三下。" if _first == Mark.other(me) else "听了一会儿。%s回了三下。" % them
	return "灯关了。敲三下，就算道过晚安了。" if int(_n[me]) == 0 else ""


func _draw() -> void:
	var a := clampf(_t / IN, 0.0, 1.0) * (1.0 - clampf(_out / OUT, 0.0, 1.0))
	draw_rect(Rect2(Vector2.ZERO, size), Color("#05060b", a))
	var mid := size / 2.0 - Vector2(0, 50)
	var xs := Mark.places(gaps)
	for role in [me, Mark.other(me)]:
		var y := mid.y + (-LANE if role == me else LANE)
		var col := P.hot(role)
		for i in 3:
			var c := Vector2(mid.x + (float(xs[i]) - 0.5) * WIDE, y)
			if i < int(_n[role]):
				draw_circle(c, 19.0, Color(col, a), true, -1.0, true)
			elif role == me:
				draw_arc(c, 19.0, 0, TAU, 40, Color(P.PAPER, 0.3 * a), 3.0, true)
		var age: float = _t - float(_hit[role])
		if age < 1.2 and int(_n[role]) > 0:
			draw_arc(Vector2(mid.x + (float(xs[int(_n[role]) - 1]) - 0.5) * WIDE, y), 19.0 + age * 150.0, 0, TAU, 72, Color(col, (1.0 - age / 1.2) * 0.8 * a), 4.0, true)
	draw_string(P.serif(), Vector2(0, mid.y + 190), words(), HORIZONTAL_ALIGNMENT_CENTER, size.x, 42, Color(P.PAPER_HI, 0.92 * a))
