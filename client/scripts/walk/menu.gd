extends Control
## 菜单：换谁、几岁、什么时辰、多快、多少帧、街坊几个，两台手机连一起，把这台手机跑出来的数抄走。
## 每一行是「名字 + 几个挨着的选项」，点了马上生效，不用确定。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")

signal picked(key: String, i: int)
signal shut

var now := {}                     ## 每一行这会儿选着哪个
var _opts := {}
var _note: Label
var _ip: LineEdit
var _ip_row: HBoxContainer

const ROWS := [
	["role", "我是", ["小满", "阿蘅"]], ["stage", "几岁", ["六岁", "二十岁", "七十五岁"]], ["light", "时辰", ["下午", "傍晚", "夜里"]],
	["pace", "跑起来", ["快", "慢一档"]], ["cam", "镜头跟得", ["不跟", "慢", "快"]], ["away", "镜头", ["近", "平常", "远"]],
	["fps", "画多快", ["30 帧", "60 帧"]], ["look", "街景", ["画好的", "只留方块", "方块，没铺的也开着"]], ["folk", "过路的", ["没有", "三个", "七个"]],
	["mate", "一个人时", ["TA 陪着走", "就我自己"]],
]


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dim := ColorRect.new()
	dim.color = Color(P.INK, 0.35)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.gui_input.connect(func(e: InputEvent) -> void:
		if e is InputEventMouseButton and e.pressed:
			close())
	add_child(dim)
	var card := PanelContainer.new()
	card.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.add_theme_stylebox_override("panel", _box(P.PAPER, 28, 36))
	add_child(card)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 16)
	card.add_child(col)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 48)
	grid.add_theme_constant_override("v_separation", 14)
	col.add_child(grid)
	for r: Array in ROWS:
		grid.add_child(_row(r[0], r[1], r[2]))
	var line := HBoxContainer.new()
	line.add_theme_constant_override("separation", 16)
	col.add_child(line)
	for q: Array in [["link", "两个人一起", P.QING], ["rail", "去看栏杆", P.PAPER_HI], ["home", "回家门口", P.PAPER_HI], ["copy", "抄下这次的数", P.PAPER_HI], ["shut", "接着走", P.LAMP]]:
		var b := _button(q[1], q[2])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.pressed.connect(func() -> void:
			if q[0] == "shut":
				close()
			else:
				picked.emit(q[0], 0))
		line.add_child(b)
	_ip_row = HBoxContainer.new()
	_ip_row.add_theme_constant_override("separation", 16)
	_ip_row.visible = false
	col.add_child(_ip_row)
	_ip = LineEdit.new()
	_ip.placeholder_text = "TA 那串数的最后一截"
	_ip.virtual_keyboard_type = LineEdit.KEYBOARD_TYPE_NUMBER_DECIMAL
	_ip.custom_minimum_size = Vector2(420, 68)
	_ip.add_theme_font_override("font", P.font())
	_ip.add_theme_font_size_override("font_size", P.FS_LABEL)
	_ip.add_theme_color_override("font_color", P.INK)
	_ip.add_theme_color_override("font_placeholder_color", P.INK_SOFT)
	_ip.add_theme_stylebox_override("normal", _box(P.PAPER_HI, 14, 16))
	_ip_row.add_child(_ip)
	var go := _button("直接找 TA", P.PAPER_HI)
	go.pressed.connect(func() -> void: picked.emit("aim", 0))
	_ip_row.add_child(go)
	_note = Label.new()
	_note.add_theme_font_override("font", P.font())
	_note.add_theme_font_size_override("font_size", P.FS_CAPTION)
	_note.add_theme_color_override("font_color", P.INK_MID)
	_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_note.custom_minimum_size = Vector2(1200, 68)
	col.add_child(_note)
	visible = false


static func _box(c: Color, r: int, pad: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(r)
	s.set_content_margin_all(pad)
	s.content_margin_top = pad * 0.7
	s.content_margin_bottom = pad * 0.7
	return s


func _button(text: String, bg: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 68)
	b.add_theme_font_override("font", P.font())
	b.add_theme_font_size_override("font_size", P.FS_LABEL)
	_paint(b, bg)
	return b


func _paint(b: Button, bg: Color) -> void:
	var fg := P.PAPER_HI if bg.get_luminance() < 0.5 else P.INK
	for k: String in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(k, fg)
	for k: String in ["normal", "hover", "hover_pressed"]:
		b.add_theme_stylebox_override(k, _box(bg, 14, 18))
	b.add_theme_stylebox_override("pressed", _box(bg.darkened(0.12), 14, 18))


func _row(key: String, title: String, names: Array) -> Control:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 10)
	var l := Label.new()
	l.text = title
	l.custom_minimum_size = Vector2(140, 0)
	l.add_theme_font_override("font", P.font())
	l.add_theme_font_size_override("font_size", P.FS_LABEL)
	l.add_theme_color_override("font_color", P.INK_MID)
	h.add_child(l)
	_opts[key] = []
	for i in names.size():
		var b := _button(names[i], P.PAPER_HI)
		b.pressed.connect(func() -> void:
			now[key] = i
			_mark(key)
			picked.emit(key, i))
		h.add_child(b)
		_opts[key].append(b)
	return h


func _mark(key: String) -> void:
	for i in _opts[key].size():
		_paint(_opts[key][i], P.INK if i == int(now.get(key, 0)) else P.PAPER_HI)


func open(state: Dictionary) -> void:
	now = state.duplicate()
	for key: String in _opts:
		_mark(key)
	visible = true


func close() -> void:
	if visible:
		visible = false
		shut.emit()


func note(text: String, manual := false) -> void:
	if _note.text != text:
		_note.text = text
	_ip_row.visible = manual


func typed() -> String:
	return _ip.text
