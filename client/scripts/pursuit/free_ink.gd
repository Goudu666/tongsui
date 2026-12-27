extends RefCounted
## 爱好界面上好几处都要画的三笔：量字宽、熟练度条、几级的印。单独一个文件，因为里层的类叫不到外层脚本的函数。

const P := preload("res://scripts/ui/palette.gd")
const Paper := preload("res://scripts/ui/paper.gd")


static func width(f: Font, s: String, fs: int) -> float:
	return f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x


## 一根熟练度条：槽、涂到哪、描边。hot 是刚涨的那一下亮不亮（0~1）
static func draw_bar(c: CanvasItem, r: Rect2, k: float, color: Color, hot := 0.0) -> void:
	var ci := c.get_canvas_item()
	Paper.slab(ci, r, P.PAPER_DARK)
	if k > 0.004:
		var fill := Rect2(r.position, Vector2(maxf(4.0, r.size.x * clampf(k, 0.0, 1.0)), r.size.y))
		Paper.slab(ci, fill, color.lerp(P.LAMP, hot))
		c.draw_rect(Rect2(fill.end.x - 5.0, r.position.y, 5.0, r.size.y), Color(P.PAPER_HI, 0.45 + 0.55 * hot))
	Paper.stroke(ci, Paper.outline(r, 3.0), P.INK, 2.2, true, r.size.x)


## 一颗大印：几级
static func draw_level(c: CanvasItem, at: Vector2, r: float, lv: int, color: Color, tilt := -0.06) -> void:
	c.draw_set_transform(at, tilt)
	c.draw_circle(Vector2.ZERO, r, color, true, -1.0, true)
	c.draw_arc(Vector2.ZERO, r * 0.86, 0.0, TAU, 56, P.PAPER_HI, maxf(1.6, r * 0.045), true)
	var f := P.num()
	var fs := int(r * (1.2 if lv < 10 else 0.98))
	var s := str(lv)
	c.draw_string(f, Vector2(-width(f, s, fs) / 2.0, (f.get_ascent(fs) - f.get_descent(fs)) / 2.0), s, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, P.PAPER_HI)
	c.draw_set_transform(Vector2.ZERO)


static func draw_star(c: CanvasItem, at: Vector2, r: float, on: bool) -> void:
	var pts := PackedVector2Array()
	for i in 10:
		pts.append(at + Vector2.from_angle(-PI / 2.0 + TAU * i / 10.0) * (r if i % 2 == 0 else r * 0.45))
	if on:
		c.draw_colored_polygon(pts, P.LAMP)
	pts.append(pts[0])
	c.draw_polyline(pts, P.INK if on else P.INK_SOFT, 1.6, true)
