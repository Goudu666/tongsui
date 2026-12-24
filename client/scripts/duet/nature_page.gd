extends RefCounted
## 「性子」的两张卡（docs/NATURE.md）：六个词里挑一个说 TA；都说了翻开，左边是 TA，右边是我，各带三件选过的事作证。
## 只管摆内容。什么时候摆、点了发给谁在 nature_ui.gd。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")


static func _word(content: Dictionary, id: String) -> Dictionary:
	for d: Dictionary in content.nature.list:
		if str(d.id) == id:
			return d
	return {"id": id, "name": "", "line": "", "could": "", "did": ""}


## 说一句。pick 收到那个词的 id
static func ask(parent: Container, content: Dictionary, me: String, ta: String, ta_said: bool, pick: Callable) -> void:
	var other := "mei" if me == "qing" else "qing"
	Kit.title(parent, "%s是个什么样的人" % ta, 54, P.role_color(other))
	Kit.label(parent, ("%s已经说过你了。你也说一句，就翻开。" if ta_said else "%s也在说你。两个人都说了，翻开跟这些年真选过的比。") % ta, P.FS_LABEL, P.INK_MID)
	var grid := GridContainer.new()
	grid.name = "Words"
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 14)
	grid.add_theme_constant_override("v_separation", 10)
	parent.add_child(grid)
	for d: Dictionary in content.nature.list:
		var s := Slip.new(d, P.role_color(other))
		s.pressed.connect(func() -> void: pick.call(str(d.id)))
		grid.add_child(s)


## 翻开。open 是服务器给的 { me, you }，各有 said / is / off / got / proof
static func truth(parent: Container, content: Dictionary, me: String, my_name: String, ta: String, open: Dictionary) -> void:
	var other := "mei" if me == "qing" else "qing"
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 56)
	parent.add_child(row)
	_half(row, content, open.you, "你说%s" % ta, ta, P.role_color(other), true)
	_half(row, content, open.me, "%s说你" % ta, "你", P.role_color(me), false)
	for half in row.get_children():
		for i in half.get_child_count():
			_drop(half.get_child(i), 0.0 if i == 0 else 0.8 + i * 0.22)


## 先看见说的是什么，停一下，再一样一样翻开
static func _drop(c: Control, wait: float) -> void:
	if wait <= 0.0:
		return
	c.modulate.a = 0.0
	c.create_tween().tween_property(c, "modulate:a", 1.0, 0.22).set_delay(wait)


static func _half(row: Container, content: Dictionary, x: Dictionary, lead: String, who: String, color: Color, mine: bool) -> void:
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 14)
	row.add_child(col)
	var said := _word(content, str(x.said))
	var real := _word(content, str(x.is))
	var right := str(x.said) == str(x.is)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 18)
	col.add_child(head)
	Kit.label(head, "%s：%s" % [lead, str(said.name)], P.FS_H, P.INK)
	var mark := Kit.chip(col, "说准了" if right else ("看走眼了" if mine else "没说准"), color if right else P.INK_SOFT, P.FS_CAPTION)
	Kit.title(col, ("%s就是%s" if right else "%s其实%s") % [who, str(real.name)], P.FS_TITLE, color)
	Kit.label(col, "%s有 %d 回，%s %d 回。" % [str(real.could), int(x.off), str(real.did), int(x.got)], P.FS_BODY, P.INK)
	Kit.rule(col, P.HAIR)
	for p: Dictionary in x.proof:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 16)
		col.add_child(line)
		var when := Kit.label(line, "%d 岁" % int(p.age), P.FS_LABEL, color)
		when.custom_minimum_size.x = 84
		when.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
		var what := VBoxContainer.new()
		what.add_theme_constant_override("separation", 0)
		what.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		line.add_child(what)
		Kit.label(what, str(p.text), P.FS_BODY, P.INK)
		Kit.label(what, str(p.title), P.FS_CAPTION, P.INK_MID)


## 一个词一张纸条
class Slip extends BaseButton:
	var word: Dictionary
	var color: Color

	func _init(d: Dictionary, c: Color) -> void:
		word = d
		color = c
		custom_minimum_size = Vector2(0, 168)
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
		focus_mode = Control.FOCUS_NONE
		accessibility_name = "%s：%s" % [str(d.name), str(d.line)]
		mouse_entered.connect(queue_redraw)
		mouse_exited.connect(queue_redraw)

	func _draw() -> void:
		var hot := is_hovered() or button_pressed
		var r := Rect2(Vector2(3, 9 - (5 if hot and not button_pressed else 0)), size - Vector2(12, 20))
		Paper.sheet(get_canvas_item(), r, P.PAPER_HI, P.INK, color if hot else P.SHADE, Vector2(6, 7), 3.0)
		draw_rect(Rect2(r.position + Vector2(18, 26), Vector2(8, r.size.y - 52)), color)
		var x := r.position.x + 46.0
		draw_string(P.serif(), Vector2(x, r.position.y + 68.0), str(word.name), HORIZONTAL_ALIGNMENT_LEFT, r.end.x - x - 12.0, 44, P.INK)
		draw_string(P.font(), Vector2(x, r.position.y + 114.0), str(word.line), HORIZONTAL_ALIGNMENT_LEFT, r.end.x - x - 12.0, P.FS_LABEL, P.INK_MID)
