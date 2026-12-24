extends Control
## 画一张贴 TA 背上的纸（docs/PRANK.md）：一张纸、一支笔、六张现成的样子。画好了攥在手里，走近了再贴；够得着就当场贴。
## 自己不碰规则，也不发消息：要贴了喊 stick，收起来喊 closed。笔画的写法和传纸条一样（ui/ink_line.gd）。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const Ink := preload("res://scripts/ui/ink_line.gd")
const PAGE := Ink.PAGE
const STEP := 9.0          ## 走开这么远才记一个点
const THUMB := Vector2(196, 126)
const IN := 0.2
const PAST := "past"        ## 样子里头一张要是上辈子画的那张，叫这个

signal stick
signal closed
signal cue(name: String, db: float)

var me := "qing"
var them := "TA"
var put := "贴在 TA 背上"
var free := false           ## 手里这张是还 TA 的
var near := false           ## 够得着：外头每帧喂
var points := 480
var ink: Array = []         ## 收好的笔画：["q" 或 "m" 加上点]，和服务器存的一样
var draws: Array = []       ## 现成的样子：[{id, text, ink}]
var _pen := PackedVector2Array()
var _down := false
var _t := 0.0
var _shake := 0.0
var _go: Button
var _wipe: Button
var _fold: Button
var _thumbs: Array[Button] = []


func _init(p_me: String, p_them: String, p_put: String, p_points: int, p_draws: Array, p_ink: Array, p_free := false) -> void:
	me = p_me
	them = p_them
	put = p_put
	points = p_points
	draws = p_draws
	ink = p_ink.duplicate()
	free = p_free
	theme = Kit.theme()
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	for d: Dictionary in draws:
		var b := Thumb.new(d.ink, me, str(d.get("text", "")) if str(d.get("id", "")) == PAST else "")
		b.pressed.connect(_take.bind(d))
		add_child(b)
		_thumbs.append(b)
	_go = Kit.button(self, "贴上去", _stick)
	Kit.make_primary(_go)
	_wipe = Kit.button(self, "擦掉重画", _clear)
	_fold = Kit.button(self, "收起来", func() -> void: closed.emit())
	for b: Button in [_wipe, _fold]:  # 压在黑底上的两行字
		Kit.make_quiet(b)
		for st in ["font_color", "font_hover_color", "font_pressed_color"]:
			b.add_theme_color_override(st, Color(P.PAPER, 0.82 if st == "font_color" else 1.0))
		b.add_theme_color_override("font_disabled_color", Color(P.PAPER, 0.3))
	for b: Button in [_go, _wipe, _fold]:
		b.autowrap_mode = TextServer.AUTOWRAP_OFF


func _ready() -> void:
	resized.connect(_fit)
	_fit()


## 纸摆在哪：左边留给纸，右边一列是样子和按钮
func sheet_rect() -> Rect2:
	var sides := Kit.safe_sides(self)
	var w := minf(1060.0, size.x - sides.x - sides.y - 620.0)
	var h := w * PAGE.y / PAGE.x
	return Rect2(Vector2(sides.x + (size.x - sides.x - sides.y - w - 470.0) / 2.0, (size.y - h) / 2.0 + 40.0), Vector2(w, h))


func _fit() -> void:
	var r := sheet_rect()
	var x := r.end.x + 50.0
	for i in _thumbs.size():
		_thumbs[i].size = THUMB
		_thumbs[i].position = Vector2(x + (i % 2) * (THUMB.x + 18.0), r.position.y + floorf(i / 2.0) * (THUMB.y + 18.0))
	var y := r.position.y + ceilf(_thumbs.size() / 2.0) * (THUMB.y + 18.0) + 14.0
	for b: Button in [_go, _fold]:
		b.size = Vector2(THUMB.x * 2.0 + 18.0, 88.0)
		b.position = Vector2(x, y)
		y += b.size.y + 14.0
	_wipe.reset_size()
	_wipe.position = Vector2(r.end.x - _wipe.size.x, r.end.y + 40.0)  # 笔还剩多少水的右头底下


func used() -> int:
	var n := _pen.size()
	for s in ink:
		n += (str(s).length() - 1) / 4
	return n


func _letter() -> String:
	return me.substr(0, 1)


func _take(d: Dictionary) -> void:
	ink = (d.ink as Array).map(func(s: Variant) -> String: return _letter() + str(s).substr(1))
	_pen = PackedVector2Array()
	cue.emit("page", -6.0)
	queue_redraw()


func _clear() -> void:
	ink = []
	_pen = PackedVector2Array()
	cue.emit("page", -8.0)
	queue_redraw()


func _stick() -> void:
	_lift()
	if ink.is_empty():
		_shake = 0.3
		cue.emit("miss", -10.0)
		return
	stick.emit()


func _gui_input(event: InputEvent) -> void:
	var r := sheet_rect()
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		accept_event()
		if event.pressed and r.has_point(event.position):
			_down = true
			_dot(event.position, r)
		elif not event.pressed:
			_lift()
	elif event is InputEventMouseMotion and _down:
		accept_event()
		_dot(event.position, r)


func _dot(at: Vector2, r: Rect2) -> void:
	var p := ((at - r.position) / r.size.x * PAGE.x).clamp(Vector2(8, 8), PAGE - Vector2(8, 8)).round()
	if used() >= points or not _pen.is_empty() and _pen[-1].distance_to(p) < STEP:
		return
	_pen.append(p)
	queue_redraw()


func _lift() -> void:
	_down = false
	if _pen.is_empty():
		return
	var s := _letter()
	for p in _pen:
		s += Ink.encode(p)
	ink.append(s)
	_pen = PackedVector2Array()
	queue_redraw()


func _process(delta: float) -> void:
	_t += delta
	_shake = maxf(0.0, _shake - delta)
	_go.disabled = ink.is_empty() and _pen.is_empty()
	_go.text = "贴上去" if near else "攥在手里"
	_wipe.disabled = _go.disabled
	if _t < IN + 0.1 or _shake > 0.0:
		queue_redraw()


func _draw() -> void:
	var on := clampf(_t / IN, 0.0, 1.0)
	draw_rect(Rect2(Vector2.ZERO, size), Color(P.INK, 0.9 * on))
	var r := sheet_rect()
	r.position += Vector2(sin(_shake * 60.0) * 14.0 * _shake / 0.3, (1.0 - on) * 60.0)
	draw_string(P.serif(), Vector2(r.position.x, r.position.y - 66.0), ("还%s一张" if free else "趁%s不留神") % them, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_TITLE, P.PAPER_HI)
	draw_string(P.font(), Vector2(r.position.x, r.position.y - 22.0), "画点什么，%s。TA 那边什么都不会知道。" % put, HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, Color(P.PAPER, 0.85))
	Paper.sheet(get_canvas_item(), r, P.PAPER_HI, P.INK, P.role_color(me), Vector2(10, 12), 3.4)
	for i in range(1, 9):
		var y := r.position.y + i * r.size.y / 9.0
		draw_line(Vector2(r.position.x + 5, y), Vector2(r.end.x - 5, y), Color(P.QING, 0.16), 1.5)
	Paper.tape(self, Vector2(r.get_center().x, r.position.y + 4.0), 170.0)
	var all := Ink.lines(ink)
	if not _pen.is_empty():
		all.append({"r": me, "pts": _pen})
	if all.is_empty():
		draw_string(P.hand(), Vector2(r.position.x, r.get_center().y + 14.0), "在这儿画", HORIZONTAL_ALIGNMENT_CENTER, r.size.x, P.FS_H, Color(P.INK, 0.28))
	Ink.draw_ink(self, all, r, 11.0)
	# 笔还剩多少水
	var left := 1.0 - float(used()) / points
	var bar := Rect2(r.position.x, r.end.y + 26.0, r.size.x, 8.0)
	draw_rect(bar, Color(P.PAPER, 0.2))
	draw_rect(Rect2(bar.position, Vector2(bar.size.x * left, bar.size.y)), P.hot(me))
	if left < 0.02:
		draw_string(P.font(), bar.position + Vector2(0, 46), "笔没水了", HORIZONTAL_ALIGNMENT_LEFT, -1, P.FS_LABEL, Color(P.PAPER, 0.85))


## 一张现成的样子
class Thumb extends Button:
	const P := preload("res://scripts/ui/palette.gd")
	const Kit := preload("res://scripts/ui/kit.gd")
	const Ink := preload("res://scripts/ui/ink_line.gd")
	var _lines: Array = []

	var _note := ""

	func _init(raw: Array, by: String, note := "") -> void:
		_note = note
		flat = true
		focus_mode = Control.FOCUS_NONE
		_lines = raw.map(func(s: Variant) -> Dictionary: return {"r": by, "pts": Ink.decode(str(s).substr(1))})
		for s in ["normal", "hover", "pressed", "focus", "disabled", "hover_pressed"]:
			add_theme_stylebox_override(s, StyleBoxEmpty.new())

	func _draw() -> void:
		var r := Rect2(Vector2(4, 4) if button_pressed else Vector2.ZERO, size)
		Kit.draw_sheet(self, r, Color(0, 0, 0, 0) if button_pressed else P.SHADE, 5.0, Color.WHITE if is_hovered() else P.PAPER)
		Ink.draw_ink(self, _lines, r.grow(-4), 18.0)
		if _note != "":
			draw_rect(Rect2(r.position + Vector2(3, r.size.y - 37.0), Vector2(r.size.x - 6.0, 34.0)), P.OVERLAP)
			draw_string(P.font(), r.position + Vector2(0, r.size.y - 11.0), _note, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, P.FS_CAPTION, P.PAPER_HI)
