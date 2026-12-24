extends BaseButton
## 「留一天」的一张相片：那天收工时自己按下的快门；这台设备上没有那天的，就印一块那一章的画，字大一点。
## 正反两面：背面朝上的时候只写谁留的（结局那一墙，一张一张翻开）。画在自己的中心上，歪着、浮着都不动版面。

const P := preload("res://scripts/ui/palette.gd")
const Kit := preload("res://scripts/ui/kit.gd")
const Paper := preload("res://scripts/ui/paper.gd")

const EDGE := 14.0

var day: Dictionary = {}       ## { turn, age, title, text, plain }
var tex: Texture2D = null      ## 那天的相片
var art: Texture2D = null      ## 没有相片时垫的那一章的画
var nth := 0                   ## 第几张：垫同一张画的，各取一块
var tilt := 0.0
var ratio := 9.0 / 16.0        ## 相片的高是宽的几成
var both := false              ## 两个人留的都是这张：上沿两道专色
var words := true              ## 底下写不写那句话（结局墙上地方小，只写名字）
var band := Color(0, 0, 0, 0)  ## 谁留的：上沿一道专色
var back := ""                 ## 背面写什么
var turn := 1.0                ## 翻到哪儿了：0 背面，1 正面
var lift := 0.0                ## 拿起来多高
var dim := 0.0                 ## 没拿的那几张暗下去


func _init() -> void:
	focus_mode = Control.FOCUS_NONE
	mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND


func set_day(d: Dictionary, photo: Texture2D, chapter_art: Texture2D, i: int) -> void:
	day = d
	tex = photo
	art = chapter_art
	nth = i
	accessibility_name = "%d 岁，%s。%s" % [int(d.get("age", 0)), str(d.get("title", "")), str(d.get("text", ""))]


func pic() -> Vector2:
	var w := size.x - EDGE * 2.0
	return Vector2(w, w * ratio)


func _process(delta: float) -> void:
	var want := 0.35 if is_hovered() and not disabled else 0.0
	if button_pressed and toggle_mode:
		want = 1.0
	if absf(lift - want) > 0.002:
		lift = lerpf(lift, want, 1.0 - pow(0.001, delta * 2.2))
		queue_redraw()


func _draw() -> void:
	var c := size / 2.0
	var ci := get_canvas_item()
	# 翻面：横着压扁再展开，过了一半换面
	var face := turn >= 0.5
	var squash := maxf(0.02, absf(turn * 2.0 - 1.0))
	draw_set_transform(c - Vector2(0, 22.0 * lift), deg_to_rad(tilt * (1.0 - lift)), Vector2(squash, 1.0) * (1.0 + 0.035 * lift))
	var card := Rect2(-c, size)
	Paper.sheet(ci, card, P.PAPER_HI if face else P.PAPER_DARK, P.INK, Color(P.INK, 0.26), Vector2(8, 10) * (1.0 + 1.4 * lift), 3.0, 3.0)
	if face:
		_front(card)
	else:
		_back(card)
	if dim > 0.0:
		draw_rect(card, Color(P.INK, 0.42 * dim))
	draw_set_transform(Vector2.ZERO)


func _front(card: Rect2) -> void:
	var p := pic()
	var r := Rect2(card.position + Vector2(EDGE, EDGE), p)
	if tex != null:
		var ts := Vector2(tex.get_size())
		var part := Vector2(ts.x, ts.x * p.y / p.x)
		if part.y > ts.y:
			part = Vector2(ts.y * p.x / p.y, ts.y)
		draw_texture_rect_region(tex, r, Rect2((ts - part) / 2.0, part))
	elif art != null:
		var ts := Vector2(art.get_size())
		var w := ts.y * p.x / p.y
		draw_texture_rect_region(art, r, Rect2((ts.x - w) * (float(nth % 4) / 3.0), 0, w, ts.y))
	else:
		draw_rect(r, P.PAPER_DARK)
	draw_rect(r, Color(P.INK, 0.85), false, 2.0)
	if band.a > 0.0:
		var w := card.size.x - 6.0
		draw_rect(Rect2(card.position + Vector2(3, 3), Vector2(w, 9.0)), P.QING if both else band)
		if both:
			draw_rect(Rect2(card.position + Vector2(3.0 + w / 2.0, 3), Vector2(w / 2.0, 9.0)), P.MEI)
	# 岁数压在相片角上
	var small := P.FS_CAPTION
	var age := "%d 岁" % int(day.get("age", 0))
	var aw := P.display().get_string_size(age, HORIZONTAL_ALIGNMENT_LEFT, -1, small).x + 24.0
	draw_rect(Rect2(r.position + Vector2(0, p.y - 38.0), Vector2(aw, 38.0)), P.INK)
	draw_string(P.display(), r.position + Vector2(12.0, p.y - 11.0), age, HORIZONTAL_ALIGNMENT_LEFT, -1, small, P.PAPER_HI)
	var fs := P.FS_BODY if words else P.FS_CAPTION
	var y := r.end.y + fs + (14.0 if words else 10.0)
	var title := str(day.get("title", ""))
	while fs > 20 and P.serif().get_string_size(title, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x > p.x:
		fs -= 1
	draw_string(P.serif(), Vector2(r.position.x + 2.0, y), title, HORIZONTAL_ALIGNMENT_LEFT, p.x, fs, P.INK)
	if words:
		draw_multiline_string(P.font(), Vector2(r.position.x + 2.0, y + 42.0), str(day.get("text", "")), HORIZONTAL_ALIGNMENT_LEFT, p.x - 4.0, P.FS_CAPTION, 5, P.INK_MID)


func _back(card: Rect2) -> void:
	draw_rect(card.grow(-12.0), Color(P.INK, 0.22), false, 1.5)
	if band.a > 0.0:
		draw_circle(Vector2(0, -14), 26.0, band, true, -1.0, true)
	draw_string(P.serif(), Vector2(card.position.x, 48.0), back, HORIZONTAL_ALIGNMENT_CENTER, card.size.x, P.FS_LABEL, P.INK)
