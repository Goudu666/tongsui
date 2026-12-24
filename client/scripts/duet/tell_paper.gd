extends Control
## 亲口告诉 TA 的那张纸（docs/TELL.md）：叠成小方块递过来，折一下一下打开，分数数上去，再露出走的是哪条路。
## 只管摆和动；什么时候打开、谁的，在 tell_ui.gd。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Reveal := preload("res://scripts/ui/reveal.gd")

const WIDE := 700.0
const HIGH := 330.0
const FOLD := 0.24               ## 一折打开要多久

signal counted                   ## 分数完了，走的哪条路也露出来了

var ink := P.INK                 ## 纸主人的颜色
var side := 1.0                  ## 从哪边递过来
var _t := 0.0
var _body: VBoxContainer
var _late: Array = []
var _done := false


## res 是这一关的结果（服务器 results 里 TA 的那一份），path 是走的哪条路
func _init(who: String, color: Color, res: Dictionary, path: String, has_line: bool, sound := Callable()) -> void:
	ink = color
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(WIDE, HIGH)
	size = custom_minimum_size
	pivot_offset = size * 0.5
	_body = VBoxContainer.new()
	_body.add_theme_constant_override("separation", 14)
	_body.alignment = BoxContainer.ALIGNMENT_CENTER
	_body.position = Vector2(48, 28)
	_body.size = Vector2(WIDE - 96, HIGH - 56)
	_body.modulate.a = 0.0
	_body.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_body)
	if has_line and bool(res.get("scored", true)):
		var rv := Reveal.new()
		rv.who = who
		rv.color = color
		rv.score = int(res.get("score", 0))
		rv.unit = str(res.get("unit", "分"))
		rv.line = int(res.line) if res.get("line") != null else -1
		rv.luck = int(res.get("luck", 0))
		rv.steady = int(res.get("steady", 0))
		rv.grade = str(res.grade) if res.get("grade") != null else ""
		rv.delay = FOLD * 2.0 + 0.25
		rv.sound = sound
		rv.custom_minimum_size.x = WIDE - 96.0
		_body.add_child(rv)
		rv.mouse_filter = Control.MOUSE_FILTER_IGNORE
		rv.finished.connect(func(_ok: bool) -> void: _show_rest())
	else:
		var row := Kit.chip(_body, who, color, P.FS_LABEL)
		row.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	var road := Kit.label(_body, "→ " + path, P.FS_H, P.INK)
	road.mouse_filter = Control.MOUSE_FILTER_IGNORE
	if _body.get_child(0) is Reveal:
		road.modulate.a = 0.0
		_late.append(road)


func _show_rest() -> void:
	if _done:
		return
	_done = true
	var tw := create_tween()
	tw.tween_interval(0.2)
	for c: CanvasItem in _late:
		tw.tween_property(c, "modulate:a", 1.0, 0.22)
	tw.tween_callback(func() -> void: counted.emit())


func _process(delta: float) -> void:
	_t += delta
	_body.modulate.a = smoothstep(FOLD * 1.7, FOLD * 2.4, _t)
	if _late.is_empty() and not _done and _t > FOLD * 2.4 + 0.3:
		_show_rest()
	if _t < 3.0:
		queue_redraw()


## 三折：先是一个小方块，横着翻开一半，再竖着翻开
func _draw() -> void:
	var come := 1.0 - pow(1.0 - clampf(_t / 0.22, 0.0, 1.0), 3.0)
	var a := smoothstep(0.0, 1.0, clampf((_t - 0.12) / FOLD, 0.0, 1.0))
	var b := smoothstep(0.0, 1.0, clampf((_t - 0.12 - FOLD) / FOLD, 0.0, 1.0))
	var w := WIDE * lerpf(0.5, 1.0, a)
	var h := HIGH * lerpf(0.5, 1.0, b)
	var mid := size * 0.5 + Vector2(side * 160.0 * (1.0 - come), 60.0 * (1.0 - come))
	draw_set_transform(mid, deg_to_rad(lerpf(-9.0 * side, -1.1 * side, b)), Vector2.ONE)
	var r := Rect2(-w * 0.5, -h * 0.5, w, h)
	draw_rect(Rect2(r.position + Vector2(9, 13), r.size), Color(0, 0, 0, 0.34 * come))
	draw_rect(r, Color(P.PAPER_HI, come))
	# 正翻着的那一半暗一点
	if a > 0.0 and a < 1.0:
		draw_rect(Rect2(0.0, r.position.y, r.end.x, h), Color(P.INK, 0.16 * (1.0 - a)))
	if b > 0.0 and b < 1.0:
		draw_rect(Rect2(r.position.x, 0.0, w, r.end.y), Color(P.INK, 0.16 * (1.0 - b)))
	draw_rect(Rect2(r.position, Vector2(w, 10.0)), Color(ink, 0.9 * come))
	# 折过的印子
	draw_line(Vector2(0, r.position.y + 10.0), Vector2(0, r.end.y), Color(P.INK, 0.08), 2.0)
	draw_line(Vector2(r.position.x, 0), Vector2(r.end.x, 0), Color(P.INK, 0.08), 2.0)
	draw_set_transform(Vector2.ZERO)
