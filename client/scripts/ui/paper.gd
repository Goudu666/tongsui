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


## 一张样子（纸、钉子、色条）合成一个网格，一次画完：引擎的多边形和折线是一条命令一次绘制，一张纸原来要六次，
## 街上一屏牌子就是三百多次，手机的处理器大半花在这上头。边上的抗锯齿也自己带，粗细看着和引擎的折线一样。
class Cut extends RefCounted:
	const FEATHER := 1.25  ## 羽化多宽
	var v := PackedVector2Array()
	var c := PackedColorArray()
	var i := PackedInt32Array()

	func fill(pts: PackedVector2Array, color: Color, convex := true) -> void:
		if color.a <= 0.0 or pts.size() < 3:
			return
		var base := v.size()
		var n := pts.size()
		v.append_array(pts)
		var cs := PackedColorArray()
		cs.resize(n)
		cs.fill(color)
		c.append_array(cs)
		if convex:
			for k in range(1, n - 1):
				i.append_array([base, base + k, base + k + 1])
		else:
			for k in Geometry2D.triangulate_polygon(pts):
				i.append(base + k)
		if color.a >= 0.99:
			var edge := pts.duplicate()
			edge.append(pts[0])
			line(edge, color, 1.2)

	## 一条带羽化边的折线：每个点四个顶点（外羽、外沿、内沿、内羽），拐角斜接
	func line(pts: PackedVector2Array, color: Color, w: float) -> void:
		var path := PackedVector2Array([pts[0]])
		for p in pts:
			if p.distance_squared_to(path[path.size() - 1]) > 0.0025:
				path.append(p)
		var n := path.size()
		if n < 2 or color.a <= 0.0:
			return
		var out := w * 0.5 + FEATHER * 0.4  # 羽化压在边线上，里外各一半，看着就是 w 那么宽
		var core := maxf(0.0, w * 0.5 - FEATHER * 0.3)
		var none := Color(color, 0.0)
		var loop := pts[0].is_equal_approx(pts[pts.size() - 1])
		var base := v.size()
		for k in n:
			var from := (path[k] - path[k - 1]).normalized() if k > 0 else ((path[0] - path[n - 2]).normalized() if loop else Vector2.ZERO)
			var to := (path[k + 1] - path[k]).normalized() if k < n - 1 else ((path[1] - path[0]).normalized() if loop else Vector2.ZERO)
			var side := (from + to).normalized().orthogonal()
			if side == Vector2.ZERO:
				side = (from if from != Vector2.ZERO else to).orthogonal()
			var lean := absf(side.dot((from if from != Vector2.ZERO else to).orthogonal()))
			side /= maxf(lean, 0.4)
			v.append_array([path[k] + side * out, path[k] + side * core, path[k] - side * core, path[k] - side * out])
			c.append_array([none, color, color, none])
			if k > 0:
				var q := base + k * 4
				for s in 3:
					i.append_array([q - 4 + s, q - 3 + s, q + s, q - 3 + s, q + 1 + s, q + s])

	func draw(ci: RID, at := Vector2.ZERO) -> void:
		if i.size() > 0:
			RenderingServer.canvas_item_add_triangle_array(ci, i, v if at == Vector2.ZERO else Transform2D(0.0, at) * v, c)


const KEEP_CUTS := 256
static var _cuts := {}  ## 剪好的样子：[哪一种, 大小, 颜色……] -> Cut。一样大小一样颜色的纸只算一回，挪地方只是平移


## 有剪好的就拿来画；没有就给一张空的，叫的人往里剪
static func _cut(key: Array) -> Cut:
	var got: Cut = _cuts.get(key)
	if got == null:
		if _cuts.size() >= KEEP_CUTS:
			_cuts.clear()
		got = Cut.new()
		_cuts[key] = got
	return got


## 实心多边形，边上补一圈抗锯齿（canvas 的多边形自己没有）
static func fill(ci: RID, pts: PackedVector2Array, color: Color) -> void:
	var cut := Cut.new()
	cut.fill(pts, color, false)
	cut.draw(ci)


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
	if r.size.x <= 0.0 or r.size.y <= 0.0 or color.a <= 0.0:
		return
	var cut := _cut([&"slab", r.size, color, radius])
	if cut.i.is_empty():
		cut.fill(outline(Rect2(Vector2.ZERO, r.size), radius if minf(r.size.x, r.size.y) > 6.0 else 0.0), color)
	cut.draw(ci, r.position)


## 沿着一串点画一笔。closed：画回起点，还多搭过去一小截
static func stroke(ci: RID, pts: PackedVector2Array, color: Color, w := 3.0, closed := false, seed := 0.0) -> void:
	var cut := Cut.new()
	_stroke(cut, pts, color, w, closed, seed)
	cut.draw(ci)


static func _stroke(cut: Cut, pts: PackedVector2Array, color: Color, w: float, closed: bool, seed: float) -> void:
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
		cut.line(out, color, w * (0.78 if pass_i == 0 else 0.52))


## 一张纸。under 是底下错开的那一层（影子或专色，透明就没有），w 是墨线粗细
static func sheet(ci: RID, r: Rect2, face: Color, ink: Color, under := Color(0, 0, 0, 0), offset := Vector2(5, 6), w := 3.0, radius := ROUND) -> void:
	var cut := _cut([&"sheet", r.size, face, ink, under, offset, w, radius])
	if cut.i.is_empty():
		if under.a > 0.0 and offset != Vector2.ZERO:
			cut.fill(outline(Rect2(offset, r.size), radius), under)
		var pts := outline(Rect2(Vector2.ZERO, r.size), radius)
		cut.fill(pts, face)
		_stroke(cut, pts, ink, w, true, r.size.x * 0.013 + r.size.y * 0.029)
	cut.draw(ci, r.position)


## 搪瓷门牌的底子：一张纸，离边一点又描一圈细线，左右各一颗钉（Kit.draw_plate）
static func plate(ci: RID, r: Rect2, face: Color, ink: Color) -> void:
	var cut := _cut([&"plate", r.size, face, ink])
	if cut.i.is_empty():
		var at := Rect2(Vector2.ZERO, r.size)
		cut.fill(outline(Rect2(Vector2(3, 5), r.size), 9.0), P.SHADE)
		var pts := outline(at, 9.0)
		cut.fill(pts, face)
		_stroke(cut, pts, P.INK, 3.0, true, r.size.x * 0.013 + r.size.y * 0.029)
		_stroke(cut, outline(at.grow(-6.0), 5.0), Color(ink, 0.75), 1.6, true, r.size.x)
		for x in [13.0, r.size.x - 13.0]:
			cut.fill(_round(Vector2(x, r.size.y * 0.5), 2.6), Color(ink, 0.75))
	cut.draw(ci, r.position)


## 点位的钉子：影子、白底、中间一点颜色、一圈墨线（world_view.gd）
static func pin(ci: RID, at: Vector2, radius: float, color: Color) -> void:
	var cut := _cut([&"pin", radius, color])
	if cut.i.is_empty():
		cut.fill(_round(Vector2(1.5, 3.0), radius), P.SHADE)
		cut.fill(_round(Vector2.ZERO, radius), P.PAPER_HI)
		cut.fill(_round(Vector2.ZERO, radius * 0.55), color)
		cut.line(_ring(Vector2.ZERO, radius, 1.0), P.INK, 2.4)
	cut.draw(ci, at)


static func _round(at: Vector2, radius: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for k in 24:
		pts.append(at + Vector2.from_angle(TAU * k / 24.0) * radius)
	return pts


static func ring(ci: RID, at: Vector2, radius: float, color: Color, w := 3.0, seed := 1.0) -> void:
	var cut := Cut.new()
	cut.line(_ring(at, radius, seed), color, w)
	cut.draw(ci)


static func _ring(at: Vector2, radius: float, seed: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 27:
		var a := -1.9 + TAU * i / 24.0
		pts.append(at + Vector2.from_angle(a) * (radius + _rnd(seed, i) * minf(0.9, radius * 0.03)))
	return pts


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
