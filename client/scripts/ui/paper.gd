extends RefCounted
## 纸和笔：界面的全部形状都从这儿出（docs/UI.md「纸和笔」）。
##   slab       一块平涂的色（色条、尺子、格子），四角一点点不齐，像盖上去的
##   sheet      一张纸：底下错开一点的影子或专色 → 纸面 → 一圈手画的墨线
##   stroke     手画的一笔：每隔一小段抖一点点，描两遍，头尾搭过去一截
##   ring       手画的一个圈
##   Headline   大标题：粗宋体，底下一笔荧光笔似的专色，跟着字画过去
## 自绘控件（CanvasItem._draw）传 self.get_canvas_item()，StyleBox 传它拿到的 RID，画出来一模一样。
## 同样大小、同样 seed 的纸每回画得一样，不会一帧一个样。

const P := preload("res://scripts/ui/palette.gd")

const ROUND := 7.0  ## 纸角
const PIECE := 46.0  ## 一笔里每隔多远抖一下


static func _rnd(seed: float, i: int) -> float:
	return fposmod(sin(seed * 12.9898 + i * 78.233) * 43758.5453, 1.0) * 2.0 - 1.0


## 实心多边形，边上补一圈抗锯齿（canvas 的多边形自己没有）
static func fill(ci: RID, pts: PackedVector2Array, color: Color) -> void:
	if color.a <= 0.0 or pts.size() < 3:
		return
	RenderingServer.canvas_item_add_polygon(ci, pts, PackedColorArray([color]))
	if color.a >= 0.99:
		var ring_pts := pts.duplicate()
		ring_pts.append(pts[0])
		RenderingServer.canvas_item_add_polyline(ci, ring_pts, PackedColorArray([color]), 1.2, true)


## 圆角矩形的一圈点，从左上角往右走
static func outline(r: Rect2, radius := ROUND) -> PackedVector2Array:
	var k := clampf(radius, 0.0, minf(r.size.x, r.size.y) * 0.5)
	var pts := PackedVector2Array()
	if k < 0.5:
		return PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	var mids := [Vector2(r.position.x + k, r.position.y + k), Vector2(r.end.x - k, r.position.y + k), r.end - Vector2(k, k), Vector2(r.position.x + k, r.end.y - k)]
	for c in 4:
		for i in 5:
			pts.append(mids[c] + Vector2.from_angle(PI + c * PI / 2.0 + i * PI / 8.0) * k)
	return pts


static func slab(ci: RID, r: Rect2, color: Color, radius := 2.0) -> void:
	if r.size.x > 0.0 and r.size.y > 0.0:
		fill(ci, outline(r, radius if minf(r.size.x, r.size.y) > 6.0 else 0.0), color)


## 沿着一串点画一笔。closed：画回起点，还多搭过去一小截
static func stroke(ci: RID, pts: PackedVector2Array, color: Color, w := 3.0, closed := false, seed := 0.0) -> void:
	if color.a <= 0.0 or w <= 0.0 or pts.size() < 2:
		return
	var path := pts.duplicate()
	if closed:
		path.append(pts[0])
		path.append(pts[0].lerp(pts[1], minf(1.0, 14.0 / maxf(1.0, pts[0].distance_to(pts[1])))))
	for pass_i in 2:
		var s := seed + pass_i * 5.3
		var out := PackedVector2Array([path[0]])
		var n := 0
		for i in range(1, path.size()):
			var a := path[i - 1]
			var b := path[i]
			var d := b - a
			var len := d.length()
			var side := d.orthogonal().normalized()
			var cuts := int(len / PIECE)
			for c in cuts:
				n += 1
				out.append(a + d * ((c + 1.0) / (cuts + 1.0)) + side * _rnd(s, n) * minf(1.1, w * 0.34))
			n += 1
			out.append(b + (side * _rnd(s, n) * 0.5 if len > 12.0 else Vector2.ZERO))
		RenderingServer.canvas_item_add_polyline(ci, out, PackedColorArray([color]), w * (0.78 if pass_i == 0 else 0.52), true)


## 一张纸。under 是底下错开的那一层（影子或专色，透明就没有），w 是墨线粗细
static func sheet(ci: RID, r: Rect2, face: Color, ink: Color, under := Color(0, 0, 0, 0), offset := Vector2(5, 6), w := 3.0, radius := ROUND) -> void:
	if under.a > 0.0 and offset != Vector2.ZERO:
		fill(ci, outline(Rect2(r.position + offset, r.size), radius), under)
	var pts := outline(r, radius)
	fill(ci, pts, face)
	stroke(ci, pts, ink, w, true, r.size.x * 0.013 + r.size.y * 0.029)


static func ring(ci: RID, at: Vector2, radius: float, color: Color, w := 3.0, seed := 1.0) -> void:
	var pts := PackedVector2Array()
	for i in 27:
		var a := -1.9 + TAU * i / 24.0
		pts.append(at + Vector2.from_angle(a) * (radius + _rnd(seed, i) * minf(0.9, radius * 0.03)))
	RenderingServer.canvas_item_add_polyline(ci, pts, PackedColorArray([color]), w, true)


## 荧光笔似的一道：两头不齐，中间实
static func marker(ci: RID, r: Rect2, color: Color, seed := 0.0) -> void:
	if r.size.x < 2.0:
		return
	var h := r.size.y
	fill(ci, PackedVector2Array([
		Vector2(r.position.x - 5.0 - _rnd(seed, 1) * 3.0, r.position.y + h * 0.2), Vector2(r.position.x + 8.0, r.position.y),
		Vector2(r.end.x + 6.0 + _rnd(seed, 2) * 4.0, r.position.y - h * 0.12), Vector2(r.end.x + 1.0, r.position.y + h * 0.5),
		Vector2(r.end.x + 5.0, r.end.y - h * 0.1), Vector2(r.position.x - 2.0, r.end.y)]), color)


## 一截透明胶带，贴在纸的上沿（弹窗）
## base：纸要是歪着画的，把那张纸的变换也给来（自己的变换会盖掉画布上现在的那一个）
static func tape(c: CanvasItem, at: Vector2, w := 150.0, base := Transform2D.IDENTITY) -> void:
	c.draw_set_transform_matrix(base * Transform2D(-0.03, at))
	var pts := PackedVector2Array([Vector2(-w / 2.0, -17), Vector2(w / 2.0, -17), Vector2(w / 2.0 - 4.0, -8), Vector2(w / 2.0, 1), Vector2(w / 2.0 - 4.0, 9),
		Vector2(w / 2.0, 17), Vector2(-w / 2.0, 17), Vector2(-w / 2.0 + 4.0, 9), Vector2(-w / 2.0, 1), Vector2(-w / 2.0 + 4.0, -8)])
	c.draw_colored_polygon(pts, Color(0.93, 0.86, 0.66, 0.78))
	c.draw_line(Vector2(-w / 2.0 + 5.0, -10), Vector2(w / 2.0 - 5.0, -10), Color(1, 1, 1, 0.35), 3.0)
	c.draw_set_transform(Vector2.ZERO)


## 大标题。放不下就缩字号，再放不下折成两行
class Headline extends Control:
	const P := preload("res://scripts/ui/palette.gd")
	const Paper := preload("res://scripts/ui/paper.gd")
	var text := ""
	var fs := 72
	var accent := P.MEI
	var ink := P.INK
	var center := false
	var _t := 0.0
	const DRAW := 0.26  ## 那一笔画多久

	func _init(p_text: String, p_fs := 72, p_accent := P.MEI, p_ink := P.INK) -> void:
		text = p_text
		fs = p_fs
		accent = p_accent
		ink = p_ink
		mouse_filter = Control.MOUSE_FILTER_IGNORE
		size_flags_horizontal = Control.SIZE_EXPAND_FILL
		custom_minimum_size = Vector2(0, fs * 1.36)

	func _ready() -> void:
		resized.connect(_fit)
		_fit()

	func _width(s: String, f: int) -> float:
		return P.serif().get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, f).x

	func _size_fit() -> int:
		var s := fs
		while s > fs * 0.72 and size.x > 0.0 and _width(text, s) > size.x:
			s -= 2
		return s

	func _lines() -> Array:
		if size.x <= 0.0 or _width(text, _size_fit()) <= size.x:
			return [text]
		var half := int(ceil(text.length() / 2.0))
		for d in 4:  # 尽量在标点后头断
			for h in [half + d, half - d]:
				if h > 1 and h < text.length() and text[h - 1] in "，、。！？ ·":
					return [text.left(h).strip_edges(), text.substr(h).strip_edges()]
		return [text.left(half), text.substr(half)]

	func _fit() -> void:
		var want := _size_fit() * 1.36 * _lines().size()
		if absf(custom_minimum_size.y - want) > 1.0:
			custom_minimum_size.y = want
		queue_redraw()

	func _process(delta: float) -> void:
		_t += delta
		queue_redraw()
		if _t > DRAW + 0.2:
			set_process(false)

	func _draw() -> void:
		var f := P.serif()
		var s := _size_fit()
		var lines := _lines()
		var k := clampf((_t - 0.08) / DRAW, 0.0, 1.0)
		k = 1.0 - pow(1.0 - k, 2.5)
		for i in lines.size():
			var w := _width(lines[i], s)
			var x := (size.x - w) / 2.0 if center else 0.0
			var base := s * 1.36 * i + s * 0.68 + (f.get_ascent(s) - f.get_descent(s)) / 2.0
			Paper.marker(get_canvas_item(), Rect2(x, base - s * 0.08, w * k, s * 0.20), accent, i + 1.0)
			draw_string(f, Vector2(x, base), lines[i], HORIZONTAL_ALIGNMENT_LEFT, -1, s, ink)
