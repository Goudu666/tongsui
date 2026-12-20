extends Control
## 人物册：左页转动真人物，右页选年纪、动作。翻阅不改人生、存档和地图画面设置。
signal closed
const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Box := preload("res://scripts/ui/riso_box.gd")
const Stage := preload("res://scripts/world3d/portrait_stage.gd")
const STAGES := ["childhood", "teen", "young", "middle", "old"]
const AGES := ["童年", "少年", "青年", "中年", "晚年"]
const POSES := ["idle", "walk", "wave", "read", "kite", "sing"]
const ACTIONS := ["站着", "走路", "招手", "看书", "放风筝", "唱歌"]
const PAGE := Vector2(1800, 980)
var _turntable := Stage.new()
var _page := Control.new()
var _buttons: Array[Button] = []
var _selection := [0, 1, 0, 1]
var _dragging := false


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	add_child(_page)
	_page.size = PAGE
	_page.draw.connect(_print)
	_turntable.position = Vector2(0, 8)
	_turntable.size = Vector2(1090, 907)
	_page.add_child(_turntable)
	var glass := Control.new()
	glass.position = _turntable.position
	glass.size = _turntable.size
	glass.mouse_default_cursor_shape = CURSOR_DRAG
	glass.gui_input.connect(_drag)
	_page.add_child(glass)
	_add_row(0, ["青", "梅"], 192, 2)
	_add_row(1, AGES, 381, 5)
	_add_row(2, ACTIONS, 564, 3)
	_add_row(3, ["看全身", "拉近看"], 834, 2)
	var back := Button.new()
	back.text = "回标题"
	back.focus_mode = Control.FOCUS_NONE
	Kit.make_quiet(back)
	back.add_theme_color_override("font_color", P.INK_MID)
	back.pressed.connect(func(): closed.emit())
	back.position = Vector2(1590, 35)
	back.size = Vector2(160, 80)
	_page.add_child(back)
	resized.connect(_fit)
	_fit()
	_show()


func _fit() -> void:
	var usable := size.x - 2.0 * Kit.safe_sides(self).x
	_page.scale = Vector2.ONE * minf(usable / PAGE.x, size.y / PAGE.y)
	_page.position = (size - PAGE * _page.scale) * 0.5


func _add_row(group: int, labels: Array, top: float, columns: int) -> void:
	var gap := 14.0
	var step := (580.0 + gap) / columns
	for i in labels.size():
		var b := Button.new()
		b.text = labels[i]
		b.position = Vector2(1160 + (i % columns) * step, top + floori(float(i) / columns) * 96)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", P.FS_H if group == 0 else P.FS_BODY)
		b.set_meta("group", group)
		b.set_meta("option", i)
		b.pressed.connect(_select.bind(group, i))
		_page.add_child(b)
		_buttons.append(b)
		# 按钮先套上项目的主题才知道最小宽度；_show 换成窄边框后再排。
		b.set_meta("slot", Vector2(step - gap, 78))


func _select(group: int, i: int) -> void:
	_selection[group] = i
	_show()


func _show() -> void:
	var accent := P.QING if _selection[0] == 0 else P.MEI
	for b in _buttons:
		var group := int(b.get_meta("group"))
		var i := int(b.get_meta("option"))
		var selected: bool = _selection[group] == i
		var tint := accent if group > 0 else (P.QING if i == 0 else P.MEI)
		for state in ["normal", "hover", "pressed"]:
			var sb := Box.make(tint if selected else P.HAIR, 5.0 if selected else 0.0, 4.0)
			sb.fill = P.INK if selected else P.PAPER_HI
			sb.ink = P.INK if selected else P.INK_MID
			sb.line = P.LINE if selected else P.LINE_HAIR
			sb.overshoot = 2.0
			if state == "hover":
				sb.fill = sb.fill.lerp(tint, 0.14)
			elif state == "pressed":
				sb.shift = Vector2(3.0, 3.0)
			b.add_theme_stylebox_override(state, sb)
		for c in ["font_color", "font_pressed_color", "font_hover_color"]:
			b.add_theme_color_override(c, P.PAPER_HI if selected else P.INK)
		b.size = b.get_meta("slot")
	_page.queue_redraw()
	_turntable.show_model("qing" if _selection[0] == 0 else "mei", STAGES[_selection[1]],
		POSES[_selection[2]], _selection[3] == 1)


func _drag(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		if event.button_index == MOUSE_BUTTON_LEFT:
			_dragging = event.pressed
		elif event.pressed and event.button_index in [MOUSE_BUTTON_WHEEL_UP, MOUSE_BUTTON_WHEEL_DOWN]:
			_select(3, int(event.button_index == MOUSE_BUTTON_WHEEL_UP))
	elif event is InputEventMouseMotion and _dragging:
		_turntable.rotate_by(event.relative.x * TAU / _turntable.size.x)


func _unhandled_key_input(event: InputEvent) -> void:
	if not event is InputEventKey or not event.pressed:
		return
	match event.keycode:
		KEY_LEFT, KEY_RIGHT:
			_turntable.rotate_by(0.15 if event.keycode == KEY_RIGHT else -0.15)
		KEY_UP, KEY_DOWN:
			_select(1, posmod(_selection[1] + (1 if event.keycode == KEY_DOWN else -1), STAGES.size()))
		KEY_SPACE:
			if not event.echo:
				_select(3, 1 - _selection[3])
		_:
			return
	get_viewport().set_input_as_handled()


func _print() -> void:
	var c := _page
	var f := P.font()
	var tint := P.QING if _selection[0] == 0 else P.MEI
	var who := "青" if _selection[0] == 0 else "梅"
	var sheet := Rect2(6, 8, 1078, 907)
	Kit.draw_sheet(c, sheet, tint, 10, P.PAPER_HI)
	# 半透明专色的天和一张横跨海河的钢桥套印在底片背面。
	var center := Vector2(545, 448)
	c.draw_circle(center, 407, Color(tint, 0.105), true, -1, true)
	c.draw_arc(center, 421, 0, TAU, 144, Color(tint, 0.54), 1.6, true)
	for x in range(42, 1050, 18):
		var h := 12 + int(52 * absf(sin(x * 8.13)))
		for y in range(830 - h, 886, 8):
			c.draw_circle(Vector2(x, y), 1.7, Color(tint, 0.23))
	var steel := Color(tint, 0.39)
	for i in 20:
		var left := 45.0 + i * 50.0
		var y1 := 797.0 - 130.0 * sin(i * PI / 20.0)
		var y2 := 797.0 - 130.0 * sin((i + 1) * PI / 20.0)
		var start := Vector2(left, y1)
		var end := Vector2(left + 50.0, y2)
		c.draw_line(start, end, steel, 6, true)
		c.draw_line(start, Vector2(left, 805), steel, 3, true)
		c.draw_line(Vector2(left, 805), end, steel, 2, true)
	c.draw_line(Vector2(43, 805), Vector2(1047, 805), steel, 8, true)
	c.draw_string(f, Vector2(50, 92), "同 岁", HORIZONTAL_ALIGNMENT_LEFT, -1, 44, P.INK)
	var stamp := Vector2(985, 103)
	c.draw_circle(stamp, 56.0, tint, true, -1, true)
	c.draw_arc(stamp, 50, 0, TAU, 80, P.PAPER_HI, 1.7, true)
	c.draw_string(f, stamp + Vector2(-31, 21), who, HORIZONTAL_ALIGNMENT_LEFT, -1, 62, P.PAPER_HI)
	c.draw_string(f, Vector2(44, 966), "左右拖动，转个身", HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, P.INK_MID)
	c.draw_string(f, Vector2(820, 966), "%s　/　%02d" % [AGES[_selection[1]], _selection[1] + 1], HORIZONTAL_ALIGNMENT_RIGHT, 240, P.FS_LABEL, P.INK_MID)
	c.draw_string(f, Vector2(1156, 102), "人物册", HORIZONTAL_ALIGNMENT_LEFT, -1, 72, P.INK)
	c.draw_line(Vector2(1160, 145), Vector2(1740, 145), P.INK, P.LINE)
	for pair in [[353, "年 纪"], [535, "动 作"], [804, "镜 头"]]:
		c.draw_string(f, Vector2(1160, pair[0]), pair[1], HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, P.INK_MID)
		c.draw_line(Vector2(1250, pair[0] - 9), Vector2(1740, pair[0] - 9), P.HAIR, P.LINE_HAIR)
