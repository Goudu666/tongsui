extends Control
## 人物册：一本相册。左页一张贴上去的大相片，人站在楼顶上能转；右页选谁、年纪、动作。翻阅不改人生、存档和地图画面设置。
signal closed
const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const RisoBox := preload("res://scripts/ui/riso_box.gd")
const PageBack := preload("res://scripts/ui/page_back.gd")
const Stage := preload("res://scripts/world3d/portrait_stage.gd")
const STAGES := ["childhood", "teen", "young", "middle", "old"]
const AGES := ["童年", "少年", "青年", "中年", "晚年"]
const POSES := ["idle", "walk", "wave", "read", "kite", "sing"]
const ACTIONS := ["站着", "走路", "招手", "看书", "放风筝", "唱歌"]
const PAGE := Vector2(1800, 980)
const PHOTO := Rect2(56, 48, 980, 884)   ## 相片连白边
const PIC := Rect2(80, 72, 932, 740)     ## 相片里的画
const LEFT := 1112.0                     ## 右页的左边
const RIGHT := 1748.0
const ROLE_NAMES := ["青", "梅"]
const HEADS := [[330.0, "年纪"], [506.0, "动作"], [780.0, "镜头"]]

var _turntable := Stage.new()
var _page := Control.new()
var _glass := Control.new()
var _buttons: Array[Button] = []
var _selection := [0, 1, 0, 1]
var _dragging := false
var _roof: Texture2D


func _ready() -> void:
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	if ResourceLoader.exists(PageBack.ART):
		_roof = load(PageBack.ART)
	add_child(_page)
	_page.size = PAGE
	_page.draw.connect(_print)
	_turntable.position = PIC.position
	_turntable.size = PIC.size
	_page.add_child(_turntable)
	_glass.position = PHOTO.position
	_glass.size = PHOTO.size
	_glass.mouse_default_cursor_shape = CURSOR_DRAG
	_glass.draw.connect(_caption)
	_glass.gui_input.connect(_drag)
	_page.add_child(_glass)
	_add_row(0, ROLE_NAMES, 182, 2, 96)
	_add_row(1, AGES, 354, 5, 82)
	_add_row(2, ACTIONS, 530, 3, 82)
	_add_row(3, ["看全身", "拉近看"], 804, 2, 82)
	var back := Button.new()
	back.text = "回标题"
	back.focus_mode = Control.FOCUS_NONE
	Kit.make_quiet(back)
	back.pressed.connect(func(): closed.emit())
	back.position = Vector2(RIGHT - 166, 60)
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


func _add_row(group: int, labels: Array, top: float, columns: int, high: float) -> void:
	var gap := 14.0
	var step := (RIGHT - LEFT + gap) / columns
	for i in labels.size():
		var b := Button.new()
		b.text = labels[i]
		b.position = Vector2(LEFT + (i % columns) * step, top + floori(float(i) / columns) * (high + gap))
		b.focus_mode = Control.FOCUS_NONE
		b.add_theme_font_override("font", P.serif() if group == 0 else P.display())
		b.add_theme_font_size_override("font_size", 52 if group == 0 else P.FS_BODY - (4 if columns == 5 else 0))
		b.set_meta("group", group)
		b.set_meta("option", i)
		b.pressed.connect(_select.bind(group, i))
		_page.add_child(b)
		_buttons.append(b)
		# 按钮先套上项目的主题才知道最小宽度；_show 换成窄边框后再排。
		b.set_meta("slot", Vector2(step - gap, high))


func _select(group: int, i: int) -> void:
	if _selection[group] != i:
		_selection[group] = i
		_show(group)


## 选中的整条是这个人的颜色，没选的是白纸墨线
func _show(changed_group := 0) -> void:
	for b in _buttons:
		var group := int(b.get_meta("group"))
		if changed_group != 0 and changed_group != group:
			continue
		var i := int(b.get_meta("option"))
		var selected: bool = _selection[group] == i
		var tint := P.role_color(_role(i if group == 0 else int(_selection[0])))
		for state in ["normal", "hover", "pressed"]:
			var sb := RisoBox.make(tint if state == "hover" and not selected else P.SHADE, 4.0, 6.0)
			sb.fill = tint if selected else (P.PAPER_HI if state != "pressed" else P.PAPER_DARK)
			sb.shift = Vector2(3, 3) if state == "pressed" else Vector2.ZERO
			b.add_theme_stylebox_override(state, sb)
		for state in ["font_color", "font_pressed_color", "font_hover_color"]:
			b.add_theme_color_override(state, P.PAPER_HI if selected else P.INK)
		b.size = b.get_meta("slot")
	if changed_group == 0:
		_page.queue_redraw()
	_glass.queue_redraw()
	_turntable.show_model(_role(int(_selection[0])), STAGES[_selection[1]], POSES[_selection[2]], _selection[3] == 1)


func _role(i: int) -> String:
	return "qing" if i == 0 else "mei"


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
	var tint := P.role_color(_role(int(_selection[0])))
	# 纸面跟安全区缩放，方格纸向屏幕四边出血
	var edge := _page.position / _page.scale + Vector2.ONE
	var all := Rect2(-edge, PAGE + edge * 2.0)
	c.draw_rect(all, P.PAPER)
	PageBack.grid(c, all)
	# 左页的相片：楼顶的天，人站在它前头（转台盖在上面）
	var ci := c.get_canvas_item()
	Paper.sheet(ci, PHOTO, P.PAPER_HI, P.INK, Color(P.INK, 0.2), Vector2(9, 11), 3.4, 4.0)
	if _roof != null:
		var ts := Vector2(_roof.get_size())
		var h := ts.y
		var w := minf(ts.x, h * PIC.size.x / PIC.size.y)
		c.draw_texture_rect_region(_roof, PIC, Rect2((ts.x - w) * 0.62, 0, w, w * PIC.size.y / PIC.size.x))
	else:
		c.draw_rect(PIC, tint.lerp(P.PAPER, 0.6))
	# 右页
	var fs := 84
	var tw := P.serif().get_string_size("人物册", HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
	Paper.marker(ci, Rect2(LEFT, 116, tw, 20), tint, 2.0)
	c.draw_string(P.serif(), Vector2(LEFT, 128), "人物册", HORIZONTAL_ALIGNMENT_LEFT, -1, fs, P.INK)
	for it in HEADS:
		c.draw_string(P.display(), Vector2(LEFT, it[0]), it[1], HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, P.INK_MID)
		Paper.stroke(ci, PackedVector2Array([Vector2(LEFT + 76, it[0] - 10), Vector2(RIGHT, it[0] - 10)]), Color(P.INK, 0.35), 2.0, false, it[0])


## 相片上的字：印在透明的拖动层，转身时也不会被衣袖遮住
func _caption() -> void:
	var c := _glass
	var ci := c.get_canvas_item()
	var role := int(_selection[0])
	var tint := P.role_color(_role(role))
	var pic := Rect2(PIC.position - PHOTO.position, PIC.size)
	Paper.stroke(ci, Paper.outline(pic, 2.0), P.INK, 2.6, true, 3.0)
	Paper.tape(c, Vector2(PHOTO.size.x * 0.5, 4), 190.0)
	var y := PHOTO.size.y - 34.0
	var f := P.serif()
	c.draw_string(f, Vector2(28, y), ROLE_NAMES[role], HORIZONTAL_ALIGNMENT_LEFT, -1, 64, tint)
	c.draw_string(f, Vector2(110, y), AGES[_selection[1]], HORIZONTAL_ALIGNMENT_LEFT, -1, 44, P.INK)
	# 五格：现在是第几个年纪
	for i in AGES.size():
		var r := Rect2(224 + i * 34, y - 22, 26, 14)
		if i == _selection[1]:
			Paper.slab(ci, r, tint)
		else:
			c.draw_rect(r, Color(P.INK, 0.4), false, 2.0)
	var hint := "左右拖动，转个身"
	var hw := P.font().get_string_size(hint, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL).x
	c.draw_string(P.font(), Vector2(PHOTO.size.x - 28 - hw, y - 4), hint, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, P.INK_SOFT)
