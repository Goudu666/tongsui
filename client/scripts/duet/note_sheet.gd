extends Control
## 一张传完的纸条（双人戏「传纸条」，duo_note.gd）：画、谁画的、本来是什么、先猜成了什么。结算卡上用。
## 笔画怎么存、怎么画在 ui/ink_line.gd，台子上和卡上是同一套。

const P := preload("res://scripts/ui/palette.gd")
const Paper := preload("res://scripts/ui/paper.gd")
const Ink := preload("res://scripts/ui/ink_line.gd")
const PAGE := Ink.PAGE
const W := 520.0

var sheet: Dictionary
var said := ""
var taped := false                 ## 叫老师收走、贴在黑板边上的
var _lines: Array = []


func _init(p_sheet: Dictionary, p_name: String, p_taped: bool) -> void:
	sheet = p_sheet
	taped = p_taped
	said = "%s画的%s" % [p_name, str(sheet.get("word", ""))]
	for s in sheet.get("ink", []):
		_lines.append(line_of(str(s)))
	custom_minimum_size = Vector2(W, W * PAGE.y / PAGE.x + 112.0)
	mouse_filter = Control.MOUSE_FILTER_IGNORE


static func encode(p: Vector2) -> String:
	return Ink.encode(p)


static func decode(s: String) -> PackedVector2Array:
	return Ink.decode(s)


## 存着的一笔：头一个字母是谁画的，后头是点
static func line_of(s: String) -> Dictionary:
	return {"r": "qing" if s.begins_with("q") else "mei", "pts": decode(s.substr(1))}


## 透出来的印子：不分谁画的，一个颜色
static func draw_ghost(c: CanvasItem, ink: Array, r: Rect2, color: Color, w := 13.0) -> void:
	var k := r.size / PAGE
	for line: Dictionary in ink:
		var pts := PackedVector2Array()
		for p: Vector2 in line.pts:
			pts.append(r.position + p * k)
		if pts.size() == 1:
			c.draw_circle(pts[0], w * 0.5, color, true, -1.0, true)
		elif pts.size() > 1:
			c.draw_polyline(pts, color, w, true)


static func draw_ink(c: CanvasItem, ink: Array, r: Rect2, w := 9.0) -> void:
	Ink.draw_ink(c, ink, r, w)


func _draw() -> void:
	var r := Rect2(Vector2(6, 14), Vector2(W - 12.0, (W - 12.0) * PAGE.y / PAGE.x))
	Paper.sheet(get_canvas_item(), r, P.PAPER if taped else P.PAPER_HI, P.INK, P.role_color(str(sheet.get("by", "qing"))), Vector2(7, 8), 3.2)
	for i in range(1, 11):
		var y := r.position.y + i * r.size.y / 11.0
		draw_line(Vector2(r.position.x + 4, y), Vector2(r.end.x - 4, y), Color(P.QING, 0.16), 1.5)
	draw_ink(self, _lines, r)
	if taped:
		Paper.tape(self, Vector2(70, 14), 110.0)
		Paper.tape(self, Vector2(W - 70, 14), 110.0)
	var y0 := r.end.y + 52.0
	draw_string(P.display(), Vector2(8, y0), said, HORIZONTAL_ALIGNMENT_LEFT, W - 10.0, 34, P.role_color(str(sheet.get("by", "qing"))))
	var missed: Array = sheet.get("wrong", [])
	var note := "一眼就猜着了" if missed.is_empty() else "先猜成了" + "、".join(missed.map(func(x): return str(x)).slice(0, 3))
	if str(sheet.get("how", "")) == "told":
		note = "猜到最后，是凑过去说的"
	draw_string(P.font(), Vector2(8, y0 + 40.0), note, HORIZONTAL_ALIGNMENT_LEFT, W - 10.0, P.FS_LABEL, P.INK_MID)
