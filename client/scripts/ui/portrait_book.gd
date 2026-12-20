extends Control
## 人物册：左页转动真人物，右页选年纪、动作。翻阅不改人生、存档和地图画面设置。
signal closed
const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Stage := preload("res://scripts/world3d/portrait_stage.gd")
const STAGES := ["childhood", "teen", "young", "middle", "old"]
const AGES := ["童年", "少年", "青年", "中年", "晚年"]
const POSES := ["idle", "walk", "wave", "read", "kite", "sing"]
const ACTIONS := ["站着", "走路", "招手", "看书", "放风筝", "唱歌"]
const PAGE := Vector2(1800, 980)
# 画册单独用靛墨和两组专色，纸白、字体及字号沿用地图界面。
const INK := Color("#101731")
const KEY := [Color("#5de8ff"), Color("#ff877e")]
const PRINT := [Color("#2454c8"), Color("#b51c4b")]
const ROLE_NAMES := ["青", "梅"]

var _headline := FontVariation.new()
var _turntable := Stage.new()
var _page := Control.new()
var _glass := Control.new()
var _buttons: Array[Button] = []
var _selection := [0, 1, 0, 1]
var _dragging := false


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_headline.base_font = P.font()
	_headline.variation_embolden = 0.52
	_headline.variation_transform = Transform2D(Vector2.RIGHT, Vector2(0.17, 1.0), Vector2.ZERO)
	add_child(_page)
	_page.size = PAGE
	_page.draw.connect(_print)
	_turntable.size = Vector2(1116, 948)
	_page.add_child(_turntable)
	_glass.size = Vector2(_turntable.size.x, PAGE.y)
	_glass.mouse_default_cursor_shape = CURSOR_DRAG
	_glass.draw.connect(_caption)
	_glass.gui_input.connect(_drag)
	_page.add_child(_glass)
	_add_row(0, ROLE_NAMES, 1190, 179, 2)
	_add_row(1, AGES, 1170, 377, 5)
	_add_row(2, ACTIONS, 1150, 566, 3)
	_add_row(3, ["看全身", "拉近看"], 1120, 851, 2)
	var back := Button.new()
	back.text = "回标题"
	back.focus_mode = Control.FOCUS_NONE
	Kit.make_quiet(back)
	back.add_theme_font_size_override("font_size", P.FS_LABEL)
	back.add_theme_color_override("font_color", P.PAPER_HI)
	back.add_theme_color_override("font_hover_color", KEY[0])
	back.add_theme_color_override("font_pressed_color", P.INK_SOFT)
	back.pressed.connect(func(): closed.emit())
	back.position = Vector2(1576, 37)
	back.size = Vector2(166, 80)
	back.alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_page.add_child(back)
	resized.connect(_fit)
	_fit()
	_show()


func _fit() -> void:
	var usable := size.x - 2.0 * Kit.safe_sides(self).x
	if usable <= 0.0 or size.y <= 0.0:
		return
	_page.scale = Vector2.ONE * minf(usable / PAGE.x, size.y / PAGE.y)
	_page.position = (size - PAGE * _page.scale) * 0.5
	_page.queue_redraw()
	_glass.queue_redraw()


func _add_row(group: int, labels: Array, left: float, top: float, columns: int) -> void:
	var gap := 15.0
	var step := (1750.0 - left + gap) / columns
	for i in labels.size():
		var b := Button.new()
		b.text = labels[i]
		var y := floori(float(i) / columns) * 98
		b.position = Vector2(left + (i % columns) * step - y * 0.10, top + y)
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_size_override("font_size", P.FS_TITLE if group == 0 else P.FS_BODY)
		if group == 0:
			b.add_theme_font_override("font", _headline)
		b.set_meta("group", group)
		b.set_meta("option", i)
		b.pressed.connect(_select.bind(group, i))
		_page.add_child(b)
		_buttons.append(b)
		# 按钮先套上项目的主题才知道最小宽度；_show 换成窄边框后再排。
		b.set_meta("slot", Vector2(step - gap, 96 if group == 0 else 82))


func _select(group: int, i: int) -> void:
	if _selection[group] != i:
		_selection[group] = i
		_show(group)


func _show(changed_group := 0) -> void:
	for b in _buttons:
		var group := int(b.get_meta("group"))
		if changed_group != 0 and changed_group != group:
			continue
		var i := int(b.get_meta("option"))
		var selected: bool = _selection[group] == i
		var tint: Color = KEY[i if group == 0 else _selection[0]]
		for state in ["normal", "hover", "pressed"]:
			var sb := StyleBoxFlat.new()
			sb.bg_color = tint if selected else Color("#273251")
			sb.skew = Vector2(0.13, 0.0)
			if selected:
				sb.shadow_size = 1
				sb.shadow_offset = Vector2(4, 5)
				sb.shadow_color = PRINT[_selection[0]]
			if state == "hover":
				sb.bg_color = sb.bg_color.lerp(P.PAPER_HI if selected else tint, 0.18)
			elif state == "pressed":
				sb.bg_color = sb.bg_color.lerp(P.PAPER_HI, 0.34)
			b.add_theme_stylebox_override(state, sb)
		for state in ["font_color", "font_pressed_color", "font_hover_color"]:
			b.add_theme_color_override(state, INK if selected else P.PAPER_HI)
		b.size = b.get_meta("slot")
	# 只有换人才需要重印整页网点，换年纪只更新题签。
	if changed_group == 0:
		_page.queue_redraw()
	if changed_group <= 1:
		_glass.queue_redraw()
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
	var tint: Color = KEY[_selection[0]]
	var dye: Color = PRINT[_selection[0]]
	# 纸面跟安全区缩放，底色和书脊向屏幕四边出血。
	var edge := _page.position / _page.scale + Vector2.ONE
	var lo := -edge
	var hi := PAGE + edge
	_sky(lo, hi, dye, tint)
	_bridge(lo.x, dye, tint)
	var a := Vector2(1180 + edge.y * 0.15, lo.y)
	var b := Vector2(1033 - edge.y * 0.15, hi.y)
	c.draw_line(a, b, dye, 60.0, true)
	c.draw_line(a, b, P.PAPER_HI, 25.0, true)
	c.draw_colored_polygon([a, Vector2(hi.x, lo.y), hi, b], INK)
	c.draw_line(a, b, INK, 3.0, true)

	# 右页印字，细线只连接同一排的选项。
	c.draw_string(_headline, Vector2(1213, 121), "人物册", HORIZONTAL_ALIGNMENT_LEFT, -1, 88, dye)
	c.draw_string(_headline, Vector2(1208, 116), "人物册", HORIZONTAL_ALIGNMENT_LEFT, -1, 88, P.PAPER_HI)
	c.draw_polyline([Vector2(1613, 63), Vector2(1598, 78), Vector2(1613, 93)], tint, 4, true)
	c.draw_line(Vector2(1598, 78), Vector2(1632, 78), tint, 4, true)
	for pair in [[1178, 344, "年 纪"], [1158, 533, "动 作"], [1128, 818, "镜 头"]]:
		var p := Vector2(pair[0], pair[1])
		c.draw_string(_headline, p, pair[2], HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_BODY, tint)
		c.draw_line(p + Vector2(112, -13), Vector2(1748, p.y - 13), Color(tint, 0.29), 2.0)
		for i in 3:
			var tag := Vector2(1748 - i * 13, p.y - 13)
			c.draw_line(tag - Vector2(3, -8), tag + Vector2(3, -8), tint, 6.0, true)


func _sky(lo: Vector2, hi: Vector2, dye: Color, tint: Color) -> void:
	var c := _page
	c.draw_rect(Rect2(lo, hi - lo), tint.lerp(P.PAPER_HI, 0.12))
	c.draw_colored_polygon([Vector2(lo.x, 399 - lo.x * 0.39), Vector2(1350, -128),
		Vector2(1350, 280), Vector2(lo.x, 807 - lo.x * 0.39)], tint.lerp(P.PAPER_HI, 0.65))
	for i in 14:
		var radius := 4.8 - i * 0.32
		for j in range(0, int(-lo.x) + 1350, 16):
			var x := lo.x + j + (i % 2) * 8
			var y := 350 - x * 0.39 - i * 14
			if y + radius < lo.y:
				break
			c.draw_circle(Vector2(x, y), radius, Color(dye, 0.56), true, -1.0, true)
	for i in 2:
		var y := 408 + 12 * i
		c.draw_line(Vector2(lo.x, y - lo.x * 0.39), Vector2(1300, y - 507), P.PAPER_HI, 7 - i * 5, true)
	for offset in [Vector2(943, 214), Vector2(1012, 125), Vector2(1045, 255)]:
		c.draw_set_transform(offset, -0.27, Vector2.ONE * (1.0 if offset.x == 943 else 0.62))
		c.draw_colored_polygon([Vector2(-48, 1), Vector2(-12, -11), Vector2(2, -2), Vector2(20, -14),
			Vector2(48, -14), Vector2(25, -7), Vector2(2, 11), Vector2(-15, -1)], dye)
	c.draw_set_transform(Vector2.ZERO)


func _bridge(left: float, dye: Color, tint: Color) -> void:
	# 海河的钢桥从左下角穿过人物，钢梁和网点都留在照片背后。
	var c := _page
	var steel := dye.lerp(tint, 0.24)
	# 桥后剪出远处楼群的屋脊，给桥下留出一线纸白。
	var block := tint.lerp(dye, 0.20)
	for i in range(floori(left / 56), 21):
		var x := i * 56.0
		var y := 650 - 144 * absf(sin(27.8 * i))
		c.draw_rect(Rect2(x, y, 56, 750 - y), block)
		if posmod(i, 4) == 1:
			c.draw_colored_polygon([Vector2(x, y), Vector2(x + 28, y - 51), Vector2(x + 56, y)], block)
			c.draw_line(Vector2(x + 28, y - 44), Vector2(x + 28, y - 74), block, 3)
		if i == 1:
			var clock := Vector2(x + 28, y + 29)
			c.draw_circle(clock, 20, P.PAPER_HI, true, -1, true)
			c.draw_polyline([clock + Vector2(-10, -5), clock, clock + Vector2(5, -13)], block, 3, true)
			continue
		for row in 3:
			for col in 3:
				c.draw_rect(Rect2(x + 10 + col * 14, y + 16 + row * 20, 6, 12), Color(tint, 0.75))
	c.draw_rect(Rect2(left, 746, 1130 - left, 9), P.PAPER_HI)
	var prev := Vector2.ZERO
	for i in range(floori(left / 60), 20):
		var p := Vector2(i * 60, 735 - 176 * sin(maxi(i, 0) * PI / 20.0))
		if prev != Vector2.ZERO:
			c.draw_line(prev, p, steel, 14, true)
			c.draw_line(Vector2(prev.x, 757), p, steel, 4, true)
		c.draw_line(p, Vector2(p.x, 757), steel, 5, true)
		prev = p
	c.draw_rect(Rect2(left, 755, 1130 - left, 205), steel)
	for i in 7:
		for j in range(0, 1130 - int(left), 15):
			var p := Vector2(1130 - j - (i % 2) * 7, 778 + i * 14)
			c.draw_circle(p, 4.0 - i * 0.52, Color(tint, 0.74), true, -1.0, true)


func _caption() -> void:
	var c := _glass
	var role := int(_selection[0])
	var edge := _page.position / _page.scale + Vector2.ONE
	var tint: Color = KEY[role]
	c.draw_string(_headline, Vector2(32, 89), "同岁", HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_HERO, INK)
	c.draw_line(Vector2(32, 110), Vector2(150, 110), INK, 7.0, true)
	c.draw_colored_polygon([Vector2(168, 42), Vector2(186, 21), Vector2(200, 44), Vector2(177, 69)], INK)
	c.draw_colored_polygon([Vector2(168, 42), Vector2(186, 21), Vector2(183, 43)], P.PAPER_HI)
	c.draw_colored_polygon([Vector2(200, 44), Vector2(177, 69), Vector2(183, 43)], P.PAPER_HI)
	c.draw_polyline([Vector2(177, 68), Vector2(179, 84), Vector2(163, 109)], INK, 3, true)
	# 姓名和年纪印在透明的拖动层，转身时也不会被衣袖遮住。
	c.draw_colored_polygon([Vector2(-edge.x, 940), Vector2(1064, 918),
		Vector2(1043, PAGE.y + edge.y), Vector2(-edge.x, PAGE.y + edge.y)], INK)
	c.draw_set_transform(Vector2(39, 871), -0.105)
	c.draw_string(_headline, Vector2(8, 7), ROLE_NAMES[role], HORIZONTAL_ALIGNMENT_LEFT, -1, 184, INK)
	c.draw_string(_headline, Vector2.ZERO, ROLE_NAMES[role], HORIZONTAL_ALIGNMENT_LEFT, -1, 184, P.PAPER_HI)
	c.draw_colored_polygon([Vector2(203, -27), Vector2(328, -27), Vector2(312, 34), Vector2(187, 34)], INK)
	c.draw_string(_headline, Vector2(212, 19), AGES[_selection[1]], HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_H, tint)
	c.draw_set_transform(Vector2.ZERO)
	c.draw_string(P.font(), Vector2(761, 963), "左右拖动，转个身", HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, P.PAPER_HI)
	for i in AGES.size():
		var p := Vector2(42 + i * 34, 960)
		var color := tint if i == _selection[1] else Color(P.PAPER_HI, 0.40)
		c.draw_line(p, p + Vector2(22, 0), color, 6, true)
	c.draw_line(Vector2(693, 953), Vector2(740, 953), tint, 3, true)
	for sign_x in [-1, 1]:
		var p := Vector2(717 + sign_x * 23, 953)
		var dir := Vector2(-sign_x * 10, 0)
		c.draw_polyline([p + dir + Vector2.UP * 10, p, p + dir + Vector2.DOWN * 10], tint, 3, true)
