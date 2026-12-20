extends RefCounted
## 青和梅的外套。按上身那几圈椭圆裁衣片，胸前的襟、翻领、滚边和徽章共一张网格。
## 局部坐标同 figure3d 的 spine。横着按绕身体的角度排，竖着按躯干长度排。
const Kit := preload("res://scripts/world3d/kit3d.gd")

var _st := SurfaceTool.new()
var _rows: Array
var _length: float
var _scale: float


func _point(phi: float, y: float, lift: float) -> Vector3:
	var h := y * _length
	var k := 0
	while k + 2 < _rows.size() and _rows[k + 1][0] < h:
		k += 1
	var a: Array = _rows[k]
	var b: Array = _rows[k + 1]
	var u := 0.5 if a[0] == b[0] else clampf((h - a[0]) / (b[0] - a[0]), 0, 1)
	var rx := lerpf(a[1], b[1], u)
	var rz := lerpf(a[2], b[2], u)
	var z := lerpf(a[4] if a.size() > 4 else 0.0, b[4] if b.size() > 4 else 0.0, u)
	return Vector3((rx + _scale * lift) * sin(phi), h, z + (rz + _scale * lift) * cos(phi))


func _tri(a: Vector3, b: Vector3, c: Vector3, col: Color) -> void:
	var n := (c - a).cross(b - a).normalized()
	if n.z < 0.0:
		var tmp := a
		a = b
		b = tmp
		n = -n
	for v in [a, b, c]:
		_st.set_normal(n)
		_st.set_color(Color.WHITE)
		_st.set_uv(Vector2(col.r, col.g))
		_st.set_uv2(Vector2(col.b, 1.0))
		_st.add_vertex(v)


## 一道带子。上下各两端的经度可以不同，沿着身子折弯，折起来的边有厚度和暗面。
func _strip(x1: float, x2: float, y1: float, y2: float, col: Color, lift := 0.03, bias := 0.0) -> void:
	var n := maxi(1, ceili(absf(x2 - x1) * 6.0))
	for i in n:
		var xa := lerpf(x1, x2, float(i) / n)
		var xb := lerpf(x1, x2, float(i + 1) / n)
		var ya := bias * i / n
		var yb := bias * (i + 1) / n
		var a := _point(xa, y1 + ya, lift)
		var b := _point(xa, y2 + ya, lift)
		var c := _point(xb, y2 + yb, lift)
		var d := _point(xb, y1 + yb, lift)
		_tri(a, b, c, col)
		_tri(a, c, d, col)


## 领片沿领口、肩斜和胸口各环铺开。里侧起一道折棱，外侧的明线和暗边跟着它转。
func _lapel(sg: float, col: Color, depth: float, school: bool) -> void:
	# 高度、内缘、外缘、折量。校服是立领翻开的三角，外套沿着内衫下垂。
	var rows := [
		[0.775, 0.81, 1.47, 0.046],
		[0.746, 0.51, 1.20, 0.064],
		[0.719, 0.38, 0.88, 0.082],
		[0.691, 0.29, 0.70, 0.10],
		[0.648, 0.255, 0.64, 0.135],
		[0.61, 0.23, 0.62, 0.145],
		[0.568, 0.20, 0.55, 0.11],
		[0.53, 0.172, 0.43, 0.084],
		[depth, 0.042, 0.066, 0.053],
	]
	if not school:
		rows[5] = [0.61, 0.282, 0.655, 0.135]
		rows[6] = [0.568, 0.307, 0.55, 0.106]
		rows[7] = [0.53, 0.322, 0.49, 0.084]
		rows[8] = [0.446, 0.35, 0.371, 0.056]
	elif depth < 0.42:
		rows.insert(8, [0.484, 0.10, 0.305, 0.066])
		rows.insert(9, [0.42, 0.055, 0.121, 0.056])
	var shades := [col.darkened(0.39), col.lightened(0.09), col, col.lightened(0.18), col.darkened(0.10), col.darkened(0.46)]
	var last := []
	for row in rows:
		var arc := []
		for k in [[0.0, 0.015], [0.012, 0.81], [0.18, 1.0], [0.80, 0.72], [0.836, 0.71], [0.992, 0.62], [1.0, 0.017]]:
			var lon := sg * lerpf(row[1], row[2], k[0])
			arc.append(_point(lon, row[0], float(row[3]) * k[1] + 0.028))
		if last:
			for j in shades.size():
				_tri(last[j], arc[j], arc[j + 1], shades[j])
				_tri(last[j], arc[j + 1], last[j + 1], shades[j])
		last = arc


func _button(at: Vector3, r: float, col: Color) -> void:
	for i in 8:
		var a := TAU * i / 8.0
		var b := TAU * (i + 1) / 8.0
		_tri(at + Vector3(0, 0, r * 0.44), at + Vector3(cos(a), sin(a), 0) * r,
			at + Vector3(cos(b), sin(b), 0) * r, col.darkened(0.16 * (1.0 - sin(a))))


## 菱形风筝校徽。一半绣自己的颜色，一半绣米白。
func _kite(x: float, y: float, color: Color, edge: Color) -> void:
	var p := _point(x, y, 0.076)
	var a := p + _scale * Vector3(0, 0.116, 0)
	var b := p + _scale * Vector3(0.1, 0.027, -0.02)
	var c := p + _scale * Vector3(0, -0.13, 0)
	var d := p + _scale * Vector3(-0.1, 0.027, 0.02)
	_tri(a, b, c, edge)
	_tri(a, d, c, color)
	_tri(d, b, p + _scale * Vector3(0.0, 0.0, 0.009), edge.darkened(0.3))


func cut(rows: Array, spec: Dictionary, role: String, stage: String, look: Dictionary) -> ArrayMesh:
	_rows = rows
	_length = spec.torso
	_scale = spec.sh_half
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var coat := Color(look.get("top", "#d6cdb8"))
	var ink := coat.darkened(0.38)
	var pale := Color("#eee9d9")
	var gold := Color("#d5ac66")
	var girl := role == "mei"
	var accent := Color("#b24944") if girl else Color("#387877")
	var school := stage == "teen"
	if stage == "childhood":
		if girl:
			for sg in [-1.0, 1.0]:
				_strip(sg * 0.34, sg * 0.55, 0.42, 0.54, Color("#863739"), 0.048)
				_button(_point(sg * 0.44, 0.48, 0.082), _scale * 0.057, gold)
				_tri(_point(sg * 0.035, 0.7, 0.12), _point(sg * 0.64, 0.74, 0.09),
					_point(sg * 0.38, 0.56, 0.105), pale)
			_strip(-0.34, 0.34, 0.28, 0.315, Color("#8c3738"), 0.053)
			_strip(-0.32, 0.32, 0.16, 0.285, Color("#bd4a41"), 0.058)
		else:
			_strip(0.17, 0.68, 0.26, 0.44, accent.darkened(0.08), 0.051)
			_strip(0.17, 0.68, 0.417, 0.445, pale, 0.068)
			_kite(0.43, 0.348, gold, pale)
	else:
		var lapel := coat.lightened(0.08)
		var bottom: float = rows[0][0] / _length
		var opening := 0.39 if school and not girl else 0.50
		var line := 0.061
		for sg in [-1.0, 1.0]:
			_lapel(sg, coat.lightened(0.115) if school else lapel, opening, school)
			if bottom < -0.12:
				_strip(sg * 0.46, sg * 1.04, -0.176, -0.133, ink, 0.044, 0.208)
				_strip(sg * 0.46, sg * 1.04, -0.14, -0.122, coat.lightened(0.17), 0.052, 0.208)
			if school:
				for k in 9:
					var y := lerpf(bottom, opening, float(k) / 9.0)
					var end := lerpf(bottom, opening, float(k + 1) / 9.0)
					_strip(sg * 0.015, sg * line, y, end, ink, 0.047)
		if school:
			_strip(-0.044, 0.044, opening - 0.094, opening, gold, 0.112)
			_button(_point(0.0, opening - 0.072, 0.15), _scale * 0.023, ink)
			_kite(0.48, 0.352, accent.lightened(0.25), pale)
		else:
			var x := float(look.get("inner_w", 0.14)) * 1.26 + 0.14
			for i in (3 if bottom > -0.2 else 5):
				_button(_point(x, 0.37 - 0.145 * i, 0.054), _scale * 0.046, gold)
			_strip(0.28, 0.8, 0.406, 0.434, ink, 0.05, 0.03)
			_strip(0.28, 0.8, 0.426, 0.446, coat.lightened(0.13), 0.06, 0.03)
	_st.index()
	return _st.commit()


## 袖管、裤管分前后两段。肘窝、手腕和鞋口聚褶，膝盖保留圆头，弯起来能接得上。
static func folds(length: float, radius: float, lower: bool, leg: bool, side: float) -> ArrayMesh:
	# 表里是离关节多远、布料鼓起多少、横向偏移、窝有多暗
	var pattern := [
		[1.0, 0.78, 0.0, 0.8], [0.92, 0.88, 0.0, 0.92], [0.89, 0.92, 0.0, 0.6],
		[0.85, 1.11, 0.12, 1.0], [0.78, 1.05, 0.095, 0.98], [0.74, 0.98, -0.035, 0.72],
		[0.69, 1.08, -0.1, 1.0], [0.48, 1.06, -0.045, 0.94], [0.22, 1.05, 0.0, 1.0],
		[0.14, 1.11, 0.065, 1.0], [0.09, 1.02, 0.0, 0.83], [0.0, 0.96, 0.0, 0.98],
	] if lower else [
		[1.0, 0.96, 0.0, 0.89], [0.95, 1.02, -0.02, 1.0], [0.87, 0.97, 0.0, 0.82],
		[0.8, 1.04, 0.095, 1.0], [0.73, 0.98, 0.0, 0.86], [0.69, 1.02, -0.05, 1.0],
		[0.46, 1.05, 0.0, 1.0], [0.19, 1.09, -0.015, 1.0], [0.0, 1.07, 0.0, 1.0],
	]
	var rows := []
	for t in pattern:
		var r: float = t[1] * radius
		var offset: float = side * t[2] * radius * 0.65
		rows.append([-length * t[0], r, r * (1.05 if leg else 0.97), offset, offset * side, t[3]])
	var upper: float = rows.back()[1]
	for i in range(1, 5):
		var a := i * 0.36
		var r := upper * cos(a)
		rows.append([upper * sin(a) * (0.80 if not lower and not leg else 1.0), r, r, 0, 0, 1.0 - i * 0.045])
	if not lower:
		rows.push_front([-length - radius * 0.54, radius * 0.76, radius * 0.76])
		rows.push_front([-length - radius * 0.9, radius * 0.32, radius * 0.32])
	return Kit.loft(rows, 16)
