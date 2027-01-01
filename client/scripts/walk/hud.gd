extends Control
## 屏幕上那一层：左手拖出来的摇杆、右手拖镜头、点一下地就走过去，右下角几个圆按钮，左上角一行帧率和温度。
## 几根手指同时按着各管各的，所以不用 Button（它只认头一根手指），自己记哪根手指按在哪。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const STICK := 120.0              ## 摇杆推到头多远
const TAP := 0.24                 ## 按多久以内算点一下
const SLOP := 20.0                ## 手指挪多远以内还算点
const LEFT := 0.45                ## 左边多宽归摇杆

signal tapped(at: Vector2)
signal dragged(by: Vector2)
signal pressed(id: String)

var stick := Vector2.ZERO         ## 摇杆往哪推，长短 0 到 1
var turning := false              ## 有手指正在转镜头
var top_line := ""
var second_line := ""
var act := {}                     ## 这会儿能做的那件事：{say, ok}；空的就不画
var held := 0                     ## 0 没牵，1 我领着，2 TA 领着
var near_ta := false              ## 离得够近，牵得着
var apart := false                ## TA 在另一块：那个按钮改成「跟过去」
var ta_name := ""
var ta_col := P.MEI
var arrow := {}                   ## TA 在喊：{at 屏幕上哪儿, off 在不在画面外, far 多少米, w}
var said := {}                    ## 头顶冒的字：{谁: {at, text, w}}
var black := 0.0                  ## 走楼梯那一下的黑
var shut := false                 ## 菜单开着，手指都不归这儿

var _finger := {}                 ## 哪根手指：{what, from, at, t}
var _toast := ""
var _toast_t := 0.0
var _down := ""                   ## 正按着哪个圆按钮


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


func toast(text: String, secs := 2.6) -> void:
	_toast = text
	_toast_t = secs


## 圆按钮：[名字, 中心, 半径, 字, 颜色, 能不能按]
func buttons() -> Array:
	var safe := Kit.safe_sides(self)
	var r := size.x - safe.y
	var b := size.y
	var out := [["menu", Vector2(r - 74, 74), 46.0, "菜单", P.PAPER_HI, true]]
	out.append(["call", Vector2(r - 120, b - 330), 72.0, "喊", P.PAPER_HI, true])
	var hold_text: String = "跟过去" if apart else ["牵手", "放手", "放手"][held]
	out.append(["hold", Vector2(r - 330, b - 130), 72.0, hold_text, ta_col if held > 0 or apart else P.PAPER_HI, held > 0 or near_ta or apart])
	if held > 0:
		out.append(["swap", Vector2(r - 330, b - 292), 56.0, "TA 领" if held == 1 else "我领", P.PAPER_HI, true])
	if not act.is_empty():
		out.append(["act", Vector2(r - 134, b - 142), 98.0, act.say, P.LAMP, act.ok])
	return out


func _hit(at: Vector2) -> String:
	for q: Array in buttons():
		if at.distance_to(q[1]) < float(q[2]) + 14.0:
			return q[0]
	return ""


func _input(e: InputEvent) -> void:
	if shut:
		if not _finger.is_empty():
			let_go()
		return
	e = make_input_local(e)
	if e is InputEventScreenTouch:
		var at: Vector2 = e.position
		if e.pressed and not e.canceled:
			var id := _hit(at)
			var what := "b:" + id if id != "" else ("stick" if at.x < size.x * LEFT and not _has("stick") else "look")
			_finger[e.index] = {"what": what, "from": at, "at": at, "t": Time.get_ticks_msec(), "far": 0.0}
			if id != "":
				_down = id
				pressed.emit(id)
		elif _finger.has(e.index):
			var f: Dictionary = _finger[e.index]
			_finger.erase(e.index)
			if f.what == "stick":
				stick = Vector2.ZERO
			if not str(f.what).begins_with("b:") and not e.canceled and Time.get_ticks_msec() - int(f.t) < TAP * 1000.0 and float(f.far) < SLOP:
				tapped.emit(at)
			_down = ""
	elif e is InputEventScreenDrag and _finger.has(e.index):
		var f: Dictionary = _finger[e.index]
		var at: Vector2 = e.position
		var by: Vector2 = at - f.at
		f.at = at
		f.far = maxf(float(f.far), at.distance_to(f.from))
		if f.what == "stick":
			var v: Vector2 = at - f.from
			if v.length() > STICK:      # 推过头了，底盘跟着手走，往回一收马上有反应
				f.from = at - v.normalized() * STICK
				v = v.normalized() * STICK
			stick = v / STICK
		elif f.what == "look" and float(f.far) > 6.0:
			dragged.emit(by)
	turning = _has("look") and _finger.values().any(func(f: Dictionary) -> bool: return f.what == "look" and float(f.far) >= SLOP)


func let_go() -> void:
	_finger.clear()
	stick = Vector2.ZERO
	turning = false
	_down = ""


func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT or what == NOTIFICATION_APPLICATION_PAUSED:
		let_go()


func _has(what: String) -> bool:
	return _finger.values().any(func(f: Dictionary) -> bool: return f.what == what)


func _process(delta: float) -> void:
	_toast_t -= delta
	queue_redraw()


func _text(at: Vector2, text: String, fs: int, col: Color, center := true, edge := 0) -> void:
	var f := P.font()
	var w := f.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var o := at - Vector2(w * 0.5 if center else 0.0, -fs * 0.36)
	if edge > 0:
		draw_string_outline(f, o, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, edge, P.PAPER_HI)
	draw_string(f, o, text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)


func _pill(center: Vector2, text: String, fs: int, bg: Color, fg: Color) -> void:
	var w := P.font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	var r := Rect2(center - Vector2(w * 0.5 + 22, fs * 0.82), Vector2(w + 44, fs * 1.64))
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.set_corner_radius_all(int(r.size.y * 0.5))
	draw_style_box(s, r)
	_text(center, text, fs, fg)


func _draw() -> void:
	var safe := Kit.safe_sides(self)
	if black > 0.001:
		draw_rect(Rect2(Vector2.ZERO, size), Color(P.INK, black))
	if shut:
		return
	_text(Vector2(safe.x + 28, 36), top_line, P.FS_CAPTION, P.INK, false, 8)
	if second_line != "":
		_text(Vector2(safe.x + 28, 72), second_line, P.FS_CAPTION, P.INK, false, 8)
	for who: String in said:
		var s: Dictionary = said[who]
		_pill(s.at, s.text, P.FS_H, Color(P.PAPER_HI, 0.94 * s.w), Color(P.role_color(who), s.w))
	if not arrow.is_empty():
		var w: float = arrow.w
		var at: Vector2 = arrow.at
		if arrow.off:
			var mid := size * 0.5
			var out := (at - mid).normalized()
			var ring := 50.0 + 8.0 * sin(Time.get_ticks_msec() * 0.008)
			draw_circle(at, ring, Color(ta_col, 0.92 * w))
			draw_colored_polygon(PackedVector2Array([at + out * (ring + 30), at + out * (ring - 2) + out.orthogonal() * 24, at + out * (ring - 2) - out.orthogonal() * 24]), Color(ta_col, 0.92 * w))
			_text(at + Vector2(0, -10), ta_name, P.FS_LABEL, Color(P.PAPER_HI, w))
			_text(at + Vector2(0, 20), "%d 米" % int(arrow.far), P.FS_CAPTION, Color(P.PAPER_HI, w))
	for f: Dictionary in _finger.values():
		if f.what == "stick":
			draw_circle(f.from, STICK, Color(P.PAPER_HI, 0.22))
			draw_arc(f.from, STICK, 0, TAU, 48, Color(P.INK, 0.35), 3.0, true)
			draw_arc(f.from, STICK * 0.72, 0, TAU, 40, Color(P.INK, 0.14), 2.0, true)
			draw_circle(f.at if (f.at as Vector2).distance_to(f.from) < STICK else f.from + stick * STICK, 50.0, Color(P.PAPER_HI, 0.80))
	for q: Array in buttons():
		var on: bool = q[5]
		var c: Color = q[4]
		var r: float = float(q[2]) * (0.94 if _down == q[0] else 1.0)
		draw_circle(q[1], r, Color(c, 0.90 if on else 0.42))
		draw_arc(q[1], r, 0, TAU, 48, Color(P.INK, 0.55 if on else 0.22), 3.0, true)
		var text: String = q[3]
		var fs := P.FS_H if text.length() <= 2 and r > 60.0 else (P.FS_LABEL if text.length() <= 4 else P.FS_CAPTION)
		if text.length() > 4:
			_text(q[1] - Vector2(0, 16), text.left(3), P.FS_LABEL, Color(P.INK, 1.0 if on else 0.5))
			_text(q[1] + Vector2(0, 18), text.substr(3), P.FS_LABEL, Color(P.INK, 1.0 if on else 0.5))
		else:
			_text(q[1], text, fs, Color(P.PAPER_HI if q[0] == "hold" and held > 0 else P.INK, 1.0 if on else 0.5))
	if _toast_t > 0.0:
		_pill(Vector2(size.x * 0.5, size.y * 0.16), _toast, P.FS_BODY, Color(P.INK, 0.86 * minf(_toast_t * 3.0, 1.0)), Color(P.PAPER_HI, minf(_toast_t * 3.0, 1.0)))
