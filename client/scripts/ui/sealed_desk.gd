extends Control
## 写字、拆信那会儿纸底下的桌面，从正上方往下看（docs/SEALED.md）。画一回就不动了，要动的（落叶）在 sealed_ui.gd。
##   box   院里的木条凳：铁皮饼干盒、盒盖、玻璃球、洋画片、糖纸。老了那天还是这几样，锈了、褪了，多一副老花镜
##   note  两个人合用的课桌，当中刻着一道三八线：数学书、三角尺、钢笔
## 盒子、盒盖、数学书要挪来挪去（装纸、盖盖、挖出来），另开一个画：kind 写 tin / lid / book。
## 东西都靠着四个角摆，当中让给纸；上头那一行标题、底下那排钮后面不放亮的。

const P := preload("res://scripts/ui/palette.gd")

var kind := "box"
var old := 0.0        ## 0 小时候，1 老了那天
var _glow_tex: GradientTexture2D
var _rust := Color("#8A4A22")


func _init(p_kind := "box", p_old := 0.0) -> void:
	kind = p_kind
	old = p_old
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	if kind in ["tin", "lid", "book"]:
		return  # 单拿出来的一样东西：会挪动的，画在自己的原点上
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	resized.connect(queue_redraw)


static func _rnd(a: int, b: int) -> float:
	var v := sin(float(a) * 12.9898 + float(b) * 78.233) * 43758.5453
	return (v - floorf(v)) * 2.0 - 1.0


## 褪色：老了那天颜色往灰黄里走
func _aged(c: Color, k := 0.5) -> Color:
	return c.lerp(Color("#8C7A5C"), old * k)


func _at(p: Vector2, turn := 0.0, k := 1.0) -> void:
	draw_set_transform(p, turn, Vector2(k, k))


func _shade() -> Vector2:
	return Vector2(12, 16).lerp(Vector2(26, 15), old)


static func _round(r: Rect2, rad: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	var cs := [r.position + Vector2(rad, rad), Vector2(r.end.x - rad, r.position.y + rad), r.end - Vector2(rad, rad), Vector2(r.position.x + rad, r.end.y - rad)]
	for i in 4:
		for j in 9:
			pts.append(cs[i] + Vector2.from_angle(PI + i * PI / 2.0 + j * PI / 16.0) * rad)
	return pts


func _moved(pts: PackedVector2Array, by: Vector2) -> PackedVector2Array:
	var out := PackedVector2Array()
	for p in pts:
		out.append(p + by)
	return out


## 一块平放的东西：影子、面、墨线
func _slab(pts: PackedVector2Array, face: Color, line := 3.0, lift := 1.0) -> void:
	draw_colored_polygon(_moved(pts, _shade() * lift), Color(0.05, 0.03, 0.05, 0.42))
	draw_colored_polygon(pts, face)
	_outline(pts, line)


func _outline(pts: PackedVector2Array, line := 3.0, c := P.INK) -> void:
	var ring := pts.duplicate()
	ring.append(pts[0])
	draw_polyline(ring, c, line, true)


func _draw() -> void:
	match kind:
		"tin":
			_tin()
			return
		"lid":
			_lid()
			return
		"book":
			_book()
			return
	var w := size.x
	var h := size.y
	_wood(w, h)
	if kind == "box":
		_at(Vector2(118, 150), -0.24)
		_picture_card(0)
		_at(Vector2(236, 212), 0.13)
		_picture_card(1)
		for m in [[Vector2(w - 196, h - 168), P.QING, 30.0], [Vector2(w - 116, h - 204), P.MEI, 30.0], [Vector2(w - 92, h - 122), Color("#C9B98F"), 24.0]]:
			_at(m[0])
			_marble(m[1], m[2])
		if old < 0.5:
			_at(Vector2(486, h - 64), -0.1)
			_pencil(360.0)
			_at(Vector2(w - 330, h - 74), 0.35)
			_wrapper()
		else:
			_at(Vector2(w - 410, h - 66), 0.12)
			_glasses()
	else:
		_at(Vector2(w - 170, 150), 0.42)
		_triangle()
		_at(Vector2(w - 330, h - 84), -0.2)
		_pen()
		_at(Vector2(150, 150), 0.3)
		_eraser()
		if old >= 0.5:
			_at(Vector2(520, h - 70), 0.1)
			_glasses()
	_at(Vector2.ZERO)
	_light(w, h)


# ---------------------------------------------------------------- 木头 ----

func _wood(w: float, h: float) -> void:
	var base := Color("#7A4E34") if kind == "box" else Color("#86603A")
	base = base.lerp(Color("#6B5E50"), old * 0.62)
	draw_rect(Rect2(0, 0, w, h), base)
	var rows := 6 if kind == "box" else 4
	var each := h / rows
	for i in rows:
		var y := i * each
		draw_rect(Rect2(0, y, w, each), Color(base.lightened(0.05) if i % 2 else base.darkened(0.05), 0.8))
		# 木纹：顺着板子走的长道子，绕着节疤让一让
		var knot := Vector2(w * (0.18 + 0.64 * absf(_rnd(i, 3))), y + each * (0.35 + 0.3 * absf(_rnd(i, 4))))
		for k in 15:
			var pts := PackedVector2Array()
			var y0 := y + each * (k + 0.5) / 15.0
			for s in 49:
				var x := w * s / 48.0
				var d := (x - knot.x) / 130.0
				var push := (1.0 if y0 > knot.y else -1.0) * 20.0 * exp(-d * d) * exp(-absf(y0 - knot.y) / 40.0)
				pts.append(Vector2(x, clampf(y0 + sin(x * 0.0042 + i * 2.1 + k * 0.31) * 4.0 + push, y + 2.0, y + each - 2.0)))
			draw_polyline(pts, Color(base.darkened(0.42), 0.20 + 0.16 * absf(_rnd(i, k + 9))), 1.4 + absf(_rnd(k, i)) * 1.8, true)
		for r in 3:
			draw_set_transform(knot, 0.0, Vector2(1.7, 1.0))
			draw_arc(Vector2.ZERO, 5.0 + r * 5.0, 0, TAU, 28, Color(base.darkened(0.5), 0.5), 2.0, true)
		draw_set_transform(Vector2.ZERO)
		if i > 0:
			draw_line(Vector2(0, y), Vector2(w, y), Color(0.08, 0.05, 0.06, 0.85), 5.0 if kind == "box" else 3.0)
			draw_line(Vector2(0, y + 4), Vector2(w, y + 4), Color(1, 0.9, 0.7, 0.09), 2.0)
	if kind == "box":
		for i in rows:
			for x in [w * 0.035, w * 0.965]:
				var c := Vector2(x, (i + 0.5) * each)
				draw_circle(c + Vector2(2, 3), 8.0, Color(0, 0, 0, 0.4), true, -1.0, true)
				draw_circle(c, 7.0, Color("#4A4348").lerp(_rust, old * 0.7), true, -1.0, true)
				draw_line(c + Vector2(-4, -2), c + Vector2(4, 2), Color(0, 0, 0, 0.5), 2.0, true)
	else:
		# 三八线：小刀刻的，来回划过好几遍
		for k in 4:
			var pts := PackedVector2Array()
			for s in 25:
				pts.append(Vector2(w / 2.0 + _rnd(k, s) * 3.0 + (k - 1.5) * 2.0, h * s / 24.0))
			draw_polyline(pts, Color(0.10, 0.06, 0.05, 0.5), 2.6, true)
		draw_line(Vector2(w / 2.0 + 6, 0), Vector2(w / 2.0 + 6, h), Color(1, 0.9, 0.7, 0.13), 2.0)


## 一团灯（傍晚的光）落在当中，四边暗下去；老了那天光偏黄、偏右
func _light(w: float, h: float) -> void:
	draw_texture_rect(_glow(), Rect2(0, 0, w, h), false)


func _glow() -> GradientTexture2D:
	if _glow_tex == null:
		var g := Gradient.new()
		g.interpolation_mode = Gradient.GRADIENT_INTERPOLATE_CUBIC
		g.offsets = PackedFloat32Array([0.0, 0.34, 0.62, 1.0])
		var warm := Color("#FFE2A6").lerp(Color("#FFB648"), old)
		g.colors = PackedColorArray([Color(warm, 0.20), Color(warm, 0.10), Color(0.07, 0.04, 0.10, 0.24), Color(0.05, 0.03, 0.09, 0.62)])
		_glow_tex = GradientTexture2D.new()
		_glow_tex.gradient = g
		_glow_tex.width = 480
		_glow_tex.height = 270
		_glow_tex.fill = GradientTexture2D.FILL_RADIAL
		_glow_tex.fill_from = Vector2(lerpf(0.5, 0.56, old), 0.46)
		_glow_tex.fill_to = Vector2(lerpf(1.08, 1.14, old), 0.46)
	return _glow_tex


# ---------------------------------------------------------------- 盒子里那几样 ----

func _speckle(r: Rect2, n: int, seed_: int, big := 9.0) -> void:
	if old <= 0.0:
		return
	for i in n:
		var c := r.get_center() + Vector2(_rnd(i, seed_) * r.size.x, _rnd(seed_, i) * r.size.y) * 0.49
		_blot(c, 1.6 + absf(_rnd(i + 5, seed_)) ** 4.0 * big, i + seed_, 0.62)


## 一块锈：边上一圈浅的洇开，当中深
func _blot(c: Vector2, s: float, seed_: int, deep: float) -> void:
	for ring in [1.45, 1.0, 0.55]:
		var pts := PackedVector2Array()
		for j in 26:
			var a := TAU * j / 26.0
			var swell := 0.9 + 0.2 * sin(a * 2.0 + seed_) + 0.13 * sin(a * 3.0 + seed_ * 1.7) + 0.07 * sin(a * 7.0 + seed_ * 0.6)
			pts.append(c + Vector2(cos(a) * 1.25, sin(a)) * s * ring * swell)
		draw_colored_polygon(pts, Color(_rust.darkened(0.42 * (1.45 - ring)), deep * old * (0.34 if ring > 1.2 else 0.62)))


func _tin() -> void:
	var r := Rect2(-310, -215, 620, 430)
	var steel := _aged(Color("#C9C2B2"), 0.35)
	_slab(_round(r, 46), steel, 4.0, 1.7)
	_speckle(r, 90, 11)
	var inside := r.grow(-20)
	draw_colored_polygon(_round(inside, 32), Color("#3A3238").lerp(Color("#3B2A20"), old))
	# 盒壁的影子：光从左上来，左、上两边深
	for i in 6:
		draw_colored_polygon(_round(Rect2(inside.position + Vector2(8, 8) * i * 1.6, inside.size - Vector2(8, 8) * i * 1.6), 30), Color(1, 0.86, 0.66, 0.022))
	_outline(_round(inside, 32), 2.6)
	# 盒里还剩几张画片
	for i in 3:
		var c := Vector2(-40 + i * 74, -96 + i * 22)
		var q := PackedVector2Array()
		for p in [Vector2(-56, -40), Vector2(56, -40), Vector2(56, 40), Vector2(-56, 40)]:
			q.append(c + p.rotated(-0.2 + i * 0.23))
		draw_colored_polygon(_moved(q, Vector2(7, 9)), Color(0, 0, 0, 0.4))
		draw_colored_polygon(q, _aged(Color("#E9DDC0"), 0.5).darkened(0.12))
		_outline(q, 2.0)


## 盒盖：什锦饼干，印的花边
func _lid() -> void:
	var r := Rect2(-330, -228, 660, 456)
	_slab(_round(r, 50), _aged(Color("#E3D2A4"), 0.42), 4.0, 1.5)
	_outline(_round(r.grow(-18), 36), 3.0, Color("#6E5130"))
	_outline(_round(r.grow(-28), 30), 1.6, Color("#6E5130"))
	var gold := _aged(Color("#B58A3A"), 0.5)
	for i in 18:
		var a := TAU * i / 18.0
		var c := Vector2(cos(a) * 214.0, sin(a) * 132.0 + 6.0)
		draw_circle(c, 13.0, gold, true, -1.0, true)
		draw_circle(c, 5.0, Color("#6E5130"), true, -1.0, true)
	var f := P.serif()
	var s := "什锦饼干"
	var fw := f.get_string_size(s, HORIZONTAL_ALIGNMENT_LEFT, -1, 72).x
	draw_string(f, Vector2(-fw / 2.0, 30), s, HORIZONTAL_ALIGNMENT_LEFT, -1, 72, Color("#5A3B24"))
	_speckle(r.grow(-8), 130, 23, 15.0)
	if old > 0.0:
		for i in 5:
			var c := Vector2(_rnd(i, 41) * 280.0, _rnd(41, i) * 180.0)
			_blot(c, 20.0 + absf(_rnd(i, 7)) * 22.0, i * 13 + 5, 0.75)
		for i in 16:  # 边上、四个角锈得最厉害
			var a := TAU * i / 16.0 + _rnd(i, 71) * 0.2
			var e := Vector2(cos(a), sin(a))
			_blot(e * minf(318.0 / maxf(absf(e.x), 0.01), 216.0 / maxf(absf(e.y), 0.01)) * 0.955, 6.0 + absf(_rnd(i, 73)) * 13.0, i * 7 + 3, 0.7)


## 洋画片：一张山和太阳，一张船
func _picture_card(which: int) -> void:
	var r := Rect2(-78, -54, 156, 108)
	var q := PackedVector2Array([r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)])
	_slab(q, _aged(Color("#F2E8CF"), 0.45), 2.6, 0.7)
	var sky := _aged(Color("#E2B75C") if which == 0 else Color("#9FB4AE"), 0.45)
	draw_rect(r.grow(-9), sky)
	if which == 0:
		draw_circle(Vector2(26, -12), 17.0, _aged(Color("#F7F0DC"), 0.4), true, -1.0, true)
		draw_colored_polygon(PackedVector2Array([Vector2(-69, 45), Vector2(-30, -10), Vector2(-4, 22), Vector2(20, 2), Vector2(69, 45)]), _aged(Color("#5C5148"), 0.3))
	else:
		draw_rect(Rect2(-69, 18, 138, 27), _aged(Color("#4F6460"), 0.4))
		draw_colored_polygon(PackedVector2Array([Vector2(-34, 12), Vector2(38, 12), Vector2(26, 27), Vector2(-24, 27)]), _aged(Color("#5A3B24"), 0.3))
		draw_colored_polygon(PackedVector2Array([Vector2(0, -36), Vector2(0, 8), Vector2(30, 8)]), _aged(Color("#F7F0DC"), 0.4))
	draw_rect(r.grow(-9), Color(P.INK, 0.7), false, 1.8)


## 玻璃球：里头拧着一缕颜色
func _marble(c: Color, rad: float) -> void:
	var tone := _aged(c, 0.22)
	draw_circle(_shade() * 0.9, rad, Color(0.05, 0.03, 0.05, 0.42), true, -1.0, true)
	draw_circle(Vector2.ZERO, rad, Color("#CFD8D2").lerp(Color("#A8A48F"), old), true, -1.0, true)
	for k in 3:
		var pts := PackedVector2Array()
		for i in 15:
			var u := i / 14.0 * 2.0 - 1.0
			pts.append(Vector2(u * rad * 0.82, sin(u * PI + k * 0.5) * rad * 0.34 * sqrt(maxf(0.0, 1.0 - u * u)) + (k - 1) * rad * 0.16))
		draw_polyline(pts, Color(tone, 0.92 - k * 0.2), rad * 0.26, true)
	draw_arc(Vector2.ZERO, rad * 0.8, 0.3, 1.9, 18, Color(1, 1, 1, 0.45), rad * 0.13, true)
	draw_circle(Vector2(-rad * 0.36, -rad * 0.4), rad * 0.18, Color(1, 1, 1, 0.92), true, -1.0, true)
	draw_arc(Vector2.ZERO, rad, 0, TAU, 40, P.INK, 2.6, true)


## 一张剥下来的糖纸，两头还拧着
func _wrapper() -> void:
	var c := _aged(Color("#EFE3BE"), 0.4)
	var body := PackedVector2Array([Vector2(-52, -24), Vector2(52, -24), Vector2(60, 0), Vector2(52, 24), Vector2(-52, 24), Vector2(-60, 0)])
	for side in [-1.0, 1.0]:
		_slab(PackedVector2Array([Vector2(56 * side, -5), Vector2(98 * side, -32), Vector2(90 * side, -8), Vector2(104 * side, 4), Vector2(92 * side, 28), Vector2(56 * side, 5)]), c.darkened(0.08), 2.2, 0.5)
	_slab(body, c, 2.6, 0.6)
	for i in 4:
		draw_line(Vector2(-34 + i * 22, -23), Vector2(-40 + i * 22, 23), Color(_aged(Color("#B58A3A"), 0.4), 0.9), 6.0, true)


func _pencil(long: float) -> void:
	var y := 13.0
	draw_colored_polygon(_moved(PackedVector2Array([Vector2(-long / 2.0, -y), Vector2(long / 2.0 - 44, -y), Vector2(long / 2.0, 0), Vector2(long / 2.0 - 44, y), Vector2(-long / 2.0, y)]), _shade() * 0.8), Color(0.05, 0.03, 0.05, 0.42))
	draw_rect(Rect2(-long / 2.0, -y, long - 44, y * 2.0), Color("#D9A93C"))
	draw_rect(Rect2(-long / 2.0, -y / 3.0, long - 44, y * 0.66), Color("#EFC867"))
	draw_rect(Rect2(-long / 2.0, -y, 26, y * 2.0), Color("#C9C2B2"))
	var tip := PackedVector2Array([Vector2(long / 2.0 - 44, -y), Vector2(long / 2.0, 0), Vector2(long / 2.0 - 44, y)])
	draw_colored_polygon(tip, Color("#EBD3A4"))
	draw_colored_polygon(PackedVector2Array([Vector2(long / 2.0 - 14, -4.2), Vector2(long / 2.0, 0), Vector2(long / 2.0 - 14, 4.2)]), P.INK)
	_outline(PackedVector2Array([Vector2(-long / 2.0, -y), Vector2(long / 2.0 - 44, -y), Vector2(long / 2.0, 0), Vector2(long / 2.0 - 44, y), Vector2(-long / 2.0, y)]), 2.6)


## 老花镜：摘下来擦过，又搁那儿了
func _glasses() -> void:
	var frame := Color("#3A2A22")
	for shadow in [true, false]:
		var by := _shade() * 0.7 if shadow else Vector2.ZERO
		var c := Color(0.05, 0.03, 0.05, 0.36) if shadow else frame
		for side in [-1.0, 1.0]:
			var lens := _round(Rect2(66 * side - 54 + by.x, -40 + by.y, 108, 80), 32)
			if not shadow:
				draw_colored_polygon(lens, Color(1, 0.97, 0.88, 0.17))
				draw_line(Vector2(66 * side - 26, 16), Vector2(66 * side + 4, -22), Color(1, 1, 1, 0.42), 7.0, true)
				draw_line(Vector2(66 * side - 8, 20), Vector2(66 * side + 14, -8), Color(1, 1, 1, 0.26), 4.0, true)
			_outline(lens, 7.0, c)
			draw_polyline(PackedVector2Array([Vector2(118 * side, -20) + by, Vector2(136 * side, -44) + by, Vector2(110 * side, -96) + by, Vector2(30 * side, -108) + by]), c, 6.0, true)
		draw_arc(Vector2(0, -2) + by, 15.0, PI + 0.25, TAU - 0.25, 14, c, 6.0, true)


# ---------------------------------------------------------------- 课桌上那几样 ----

func _book() -> void:
	var r := Rect2(-230, -300, 460, 600)
	_slab(_round(r.grow(5), 8), _aged(Color("#EFE6CE"), 0.5), 2.6, 1.5)
	_slab(_round(r, 8), _aged(Color("#5F7181"), 0.55), 3.6, 0.3)
	draw_rect(Rect2(r.position, Vector2(34, r.size.y)), Color(0, 0, 0, 0.2))
	var f := P.serif()
	draw_string(f, Vector2(-120, -186), "数 学", HORIZONTAL_ALIGNMENT_LEFT, -1, 84, _aged(Color("#F2E8CF"), 0.35))
	draw_string(P.font(), Vector2(-116, -140), "初中　第三册", HORIZONTAL_ALIGNMENT_LEFT, -1, 28, _aged(Color("#F2E8CF"), 0.35))
	for i in 3:
		draw_arc(Vector2(24, 40), 60.0 + i * 38.0, 0, TAU, 56, Color(0.95, 0.91, 0.81, 0.4), 3.0, true)
	draw_line(Vector2(-120, 40), Vector2(170, 40), Color(0.95, 0.91, 0.81, 0.4), 3.0, true)


func _triangle() -> void:
	var a := PackedVector2Array([Vector2(-270, 120), Vector2(230, 120), Vector2(230, -170)])
	var b := PackedVector2Array([Vector2(-60, 76), Vector2(184, 76), Vector2(184, -66)])
	draw_colored_polygon(_moved(a, _shade() * 0.6), Color(0.05, 0.03, 0.05, 0.22))
	var glass := Color(_aged(Color("#E8DDB4"), 0.4), 0.42)
	draw_colored_polygon(a, glass)
	draw_colored_polygon(b, Color(0.2, 0.12, 0.08, 0.22))
	_outline(a, 3.0)
	_outline(b, 2.4)
	for i in 23:
		var x := 214.0 - i * 19.0
		draw_line(Vector2(x, 119), Vector2(x, 119 - (20.0 if i % 5 == 0 else 11.0)), Color(P.INK, 0.75), 2.0, true)


func _pen() -> void:
	var body := _round(Rect2(-190, -17, 250, 34), 16)
	var cap := _aged(Color("#C9C2B2"), 0.3)
	_slab(body, Color("#2B3140").lerp(Color("#3A3634"), old), 2.8, 0.8)
	draw_line(Vector2(-170, -7), Vector2(40, -7), Color(1, 1, 1, 0.3), 4.0, true)
	draw_rect(Rect2(-72, -18, 14, 36), cap)
	draw_colored_polygon(PackedVector2Array([Vector2(58, -13), Vector2(92, -9), Vector2(92, 9), Vector2(58, 13)]), Color("#1E222C"))
	var nib := PackedVector2Array([Vector2(90, -10), Vector2(142, 0), Vector2(90, 10)])
	draw_colored_polygon(nib, _aged(Color("#D9B45A"), 0.3))
	_outline(nib, 2.0)
	draw_line(Vector2(104, 0), Vector2(142, 0), P.INK, 1.8, true)


func _eraser() -> void:
	var r := _round(Rect2(-58, -34, 116, 68), 12)
	_slab(r, _aged(Color("#F2EDE0"), 0.55), 2.6, 0.9)
	draw_rect(Rect2(-24, -33, 58, 66), _aged(Color("#7E8B92"), 0.5))
	draw_line(Vector2(-24, -33), Vector2(-24, 33), P.INK, 2.0)
	draw_line(Vector2(34, -33), Vector2(34, 33), P.INK, 2.0)
