extends RefCounted
## 揭下来的那张卡（docs/PRANK.md）：左边是背着纸的那个人，先是正脸，什么都不知道，慢慢转过身来，背上贴着；右边是那张画。
## 贴在兜里、饭盒底下、药盒底下的没有人像，只摆那张纸。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const Ink := preload("res://scripts/ui/ink_line.gd")
const Portrait := preload("res://scripts/world3d/portrait_stage.gd")
const Note3D := preload("res://scripts/world3d/note3d.gd")


## x 是长卷上那一条的 back；by 是贴的人叫什么；look 是 {stage, season}，空的就是没有人像
static func build(parent: Container, x: Dictionary, title: String, by: String, text: String, look: Dictionary) -> void:
	Kit.title(parent, title, P.FS_TITLE, P.role_color(str(x.by)))
	var row := HBoxContainer.new()
	row.name = "BackRow"
	row.add_theme_constant_override("separation", 44)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	parent.add_child(row)
	if not look.is_empty():
		var who := Turn.new()
		who.custom_minimum_size = Vector2(400, 540)
		row.add_child(who)
		who.turn(str(x.who), str(look.stage), str(look.season), x.ink)
	var col := VBoxContainer.new()
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	col.add_theme_constant_override("separation", 20)
	row.add_child(col)
	col.add_child(Big.new(x, by))
	Kit.label(col, text, P.FS_BODY, P.INK)


## 那张纸，大的
class Big extends Control:
	var ink: Array
	var foot := ""
	var who := "qing"

	func _init(x: Dictionary, by: String) -> void:
		ink = Ink.lines(x.ink)
		who = str(x.by)
		foot = "%s贴的，%d 岁" % [by, int(x.age)]
		custom_minimum_size = Vector2(560, 428)
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var w := minf(size.x - 24.0, 560.0)
		var r := Rect2(Vector2((size.x - w) / 2.0, 20.0), Vector2(w, w * Ink.PAGE.y / Ink.PAGE.x))
		draw_set_transform(r.get_center(), -0.022, Vector2.ONE)
		r.position = -r.size / 2.0
		Paper.sheet(get_canvas_item(), r, P.PAPER_HI, P.INK, P.role_color(who), Vector2(8, 10), 3.4)
		for i in range(1, 8):
			var y := r.position.y + i * r.size.y / 8.0
			draw_line(Vector2(r.position.x + 5, y), Vector2(r.end.x - 5, y), Color(P.QING, 0.16), 1.5)
		Ink.draw_ink(self, ink, r, 13.0)
		Paper.tape(self, Vector2(0, r.position.y + 2.0), 130.0, Transform2D(-0.022, Vector2(size.x / 2.0, 20.0 + r.size.y / 2.0)))
		draw_set_transform(Vector2.ZERO)
		draw_string(P.hand(), Vector2(0, 58.0 + r.size.y), foot, HORIZONTAL_ALIGNMENT_RIGHT, (size.x + w) / 2.0 - 10.0, P.FS_LABEL, P.role_color(who))


## 转过身来的那个人
class Turn extends Portrait:
	const WAIT := 0.55     ## 正脸停多久
	const SPIN := 0.9      ## 转过去要多久
	const BACK := 2.86     ## 转到哪儿：差一点点到正背后，看得见半边脸
	var _ago := 0.0
	var _start := 0.0

	func turn(role: String, stage: String, season: String, ink: Array) -> void:
		show_model(role, stage, "still", false, season)
		_person.air = {"season": "", "weather": "", "night": false, "inside": false}
		_start = 0.0
		_angle = _start
		Note3D.sync(_person, ink)

	func _process(delta: float) -> void:
		_ago += minf(delta, 0.05)
		var k := clampf((_ago - WAIT) / SPIN, 0.0, 1.0)
		_angle = lerpf(_start, BACK, k * k * (3.0 - 2.0 * k))
		super._process(delta)
