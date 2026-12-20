extends RefCounted
## 青和梅的外套。按上身那几圈椭圆裁衣片，胸前的襟、翻领、滚边和徽章共一张网格。
## 局部坐标同 figure3d 的 spine。横着按绕身体的角度排，竖着按躯干长度排。

const GOLD := Color("#d7a966")

var _st := SurfaceTool.new()
var _rows: Array
var _length: float
var _scale: float


func _section(y: float) -> Vector3:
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
	return Vector3(rx, rz, z)


func _point(phi: float, y: float, lift: float) -> Vector3:
	var s := _section(y)
	return Vector3((s.x + _scale * lift) * sin(phi), y * _length, s.z + (s.y + _scale * lift) * cos(phi))


func _tri(a: Vector3, b: Vector3, c: Vector3, col: Color, metal := false, wrap := false) -> void:
	var n := (c - a).cross(b - a).normalized()
	if n.z < 0.0 and not wrap:
		var tmp := a
		a = b
		b = tmp
		n = -n
	for v in [a, b, c]:
		_st.set_normal(n)
		_st.set_color(Color(1, 1, 1, 0) if metal else Color.WHITE)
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


## 所有衣片共用同一张版。x 是肩半宽的倍数，y 是躯干高度的倍数。以胸廓的深度贴合，
## 再把外层的厚度加在朝前的方向。翻领超过肩线的位置保留底托，避免折到背面。
func _front(x: float, y: float, lift: float) -> Vector3:
	var s := _section(y)
	var t := x * _scale / s.x
	return Vector3(x * _scale, y * _length, s.z + s.y * sqrt(maxf(0.33, 1.0 - t * t)) + lift * _scale)


## 横裁衣片。各行依次是高度、起点、终点、离底衣的厚度、横向折量、可选的斜裁量与配色。
## cols 各列是宽度分数和折量分数。
## 滚边、明线和暗衬依次折回，转身时也能看见厚度。
func _drape(sg: float, rows: Array, cols: Array, shades: Array) -> void:
	var last := PackedVector3Array()
	for row in rows:
		var arc := PackedVector3Array()
		var bias := float(row[5]) if row.size() > 5 else 0.0
		var colors: Array = row[6] if row.size() > 6 else shades
		for col in cols:
			var x := sg * lerpf(row[1], row[2], col[0])
			arc.append(_front(x, row[0] + bias * col[0], row[3] + row[4] * col[1]))
		if not last.is_empty():
			for j in shades.size():
				_tri(last[j], arc[j], arc[j + 1], colors[j])
				_tri(last[j], arc[j + 1], last[j + 1], colors[j])
		last = arc


## 一道窄带沿折线贴着胸廓走，左右两端都按椭圆位置重新落点。
func _piping(path: Array, width: float, color: Color, metal := false) -> void:
	var last := PackedVector3Array()
	for i in path.size():
		var p: Vector3 = path[i]
		var d: Vector3 = path[mini(path.size() - 1, i + 1)] - path[maxi(0, i - 1)]
		var ratio := _length / _scale
		var n := Vector2(d.y * ratio, -d.x).normalized() * width * 0.5
		var a := _front(p.x + n.x, p.y + n.y / ratio, p.z)
		var b := _front(p.x - n.x, p.y - n.y / ratio, p.z)
		if not last.is_empty():
			_tri(last[0], a, b, color, metal)
			_tri(last[0], b, last[1], color, metal)
		# 扣环、链条和拉片的侧壁。只画朝前的一张面会在侧身时消失。
			if metal:
				var back := Vector3.FORWARD * _scale * minf(width, 0.047)
				var edge := color.darkened(0.27)
				_tri(last[0], last[0] + back, a, edge, true)
				_tri(a, last[0] + back, a + back, edge, true)
				_tri(last[1], last[1] + back, b, edge, true)
				_tri(b, last[1] + back, b + back, edge, true)
		last = PackedVector3Array([a, b])


## 肩下的翻领收进一粒扣子。外侧的缺口折回去，里面翻出一道反色的里布。
func _lapel(sg: float, coat: Color, inner: Color, width: float, girl: bool) -> void:
	var shade := coat.darkened(0.32)
	var welt := Color("#a47053") if girl else Color("#90a6aa")
	var facing := coat.lightened(0.105 if girl else 0.075)
	var rows := [
		[0.798, 0.237, 0.307, 0.048, 0.037],
		[0.778, 0.246, 0.390, 0.089, 0.055],
		[0.748, 0.242, 0.522, 0.068, 0.070],
		[0.723, 0.226, 0.577, 0.065, 0.088],
		[0.686, 0.207, 0.627, 0.058, 0.10],
		[0.652, 0.205, 0.664, 0.046, 0.11],
		[0.631, 0.214, 0.684, 0.044, 0.11],
		[0.617, 0.222, 0.519, 0.048, 0.096],
		[0.61, 0.228, 0.57, 0.048, 0.098],
		[0.596, 0.232, 0.730, 0.047, 0.102],
		[0.53, 0.25, 0.601, 0.043, 0.08],
		[0.461, 0.27, 0.514, 0.033, 0.066],
		[0.39, 0.287, 0.432, 0.032, 0.048],
		[0.29, 0.307, 0.347, 0.027, 0.027],
		[0.24, 0.304, 0.310, 0.025, 0.016],
	]
	for row in rows:
		row[1] *= width / 0.30
		row[2] = row[1] + (row[2] - row[1]) * (0.94 if girl else 1.0)
		if row[0] < 0.4:
			row[2] += width - 0.30
	_drape(sg, rows,
		[[0.0, -0.40], [0.0, 0.76], [0.14, 1.0], [0.83, 0.53], [0.86, 0.53], [0.99, 0.42], [1.0, -0.42]],
		[inner, coat.lightened(0.17), facing, welt, coat, shade])
	# 领驳接缝。尖头留一截明线，折角下方压暗。
	_piping([Vector3(sg * 0.298, 0.655, 0.171), Vector3(sg * 0.42, 0.633, 0.141),
		Vector3(sg * 0.515, 0.618, 0.119)], 0.009, shade)


## 白衬衫斜翻领，层叠在领带结上方。
func _tie() -> void:
	var navy := Color("#203148")
	var trim := Color("#4c7c80")
	var stripe := [navy, trim.lightened(0.12), trim, navy]
	_drape(1.0, [
		[0.726, -0.058, 0.059, 0.118, 0.028], [0.687, -0.052, 0.049, 0.128, 0.055],
		[0.622, -0.048, 0.044, 0.099, 0.045], [0.53, -0.062, 0.052, 0.091, 0.042],
		[0.42, -0.080, 0.065, 0.073, 0.033], [0.30, -0.084, 0.090, 0.062, 0.029],
		[0.18, -0.092, 0.116, 0.068, 0.015], [0.028, -0.091, 0.136, 0.087, 0.013, 0.047],
		[0.022, -0.091, 0.137, 0.087, 0.013, 0.047, stripe],
		[0.008, -0.091, 0.141, 0.087, 0.013, 0.047],
		[-0.008, -0.09, 0.145, 0.087, 0.013, 0.047, stripe],
		[-0.084, -0.085, 0.16, 0.094, 0.015], [-0.14, 0.05, 0.06, 0.102, 0.015],
	], [[0, -1], [0.035, 0], [0.40, 1], [0.98, 0], [1, -1]], [navy.darkened(0.8), navy.lightened(0.04), navy, navy.darkened(0.36)])
	for sg in [-1.0, 1.0]:
		_drape(sg, [
			[0.808, 0.018, 0.211, 0.013, 0.017], [0.798, 0.034, 0.238, 0.109, 0.053],
			[0.791, 0.041, 0.257, 0.175, 0.041], [0.779, 0.058, 0.268, 0.224, 0.039],
			[0.752, 0.091, 0.274, 0.196, 0.053], [0.707, 0.143, 0.254, 0.174, 0.036],
			[0.668, 0.191, 0.247, 0.175, 0.027], [0.642, 0.223, 0.225, 0.184, 0.019],
		], [[0.0, -1.1], [0.017, 0.40], [0.69, 0.98], [1, 0.46], [1, -1]],
			[Color("#776764"), Color("#fffaf0"), Color("#efe6d4"), Color("#a39893")])
	_drape(1.0, [
		[0.811, -0.018, 0.018, 0.123, 0.018], [0.798, -0.035, 0.035, 0.148, 0.021],
		[0.791, -0.043, 0.043, 0.162, 0.034], [0.779, -0.067, 0.067, 0.184, 0.041],
		[0.767, -0.091, 0.091, 0.191, 0.045],
		[0.718, -0.066, 0.065, 0.168, 0.046], [0.704, -0.051, 0.053, 0.156, 0.023],
	], [[0, -0.7], [0.18, 0.72], [0.62, 1], [1, 0], [1, -0.5]], [navy, trim.darkened(0.22), navy.lightened(0.049), navy.darkened(0.4)])
	_piping([Vector3(-0.095, 0.337, 0.088), Vector3(0.0, 0.34, 0.101), Vector3(0.082, 0.34, 0.089)], 0.023, GOLD, true)


## 梅的丝绒带在两边向后翻卷，剪成不对称的燕尾，收在同一颗翡翠扣。
func _bow() -> void:
	var velvet := Color("#472331")
	var light := Color("#80434b")
	var edge := Color("#d8a576")
	for sg in [-1.0, 1.0]:
		var dy: float = sg * 0.015
		_drape(sg, [
			[0.686, 0.011, 0.088, 0.136, 0.021], [0.610, 0.036, 0.139, 0.159, 0.039],
			[0.542, 0.083, 0.202, 0.138, 0.05], [0.487 + dy, 0.082, 0.217, 0.125, 0.037],
			[0.413 + dy * 2.0, 0.145, 0.272, 0.119, 0.023],
			[0.35 + dy * 2.0, 0.16, 0.165, 0.098, 0.015],
		], [[0.0, 0.34], [0.046, 0.34], [0.43, 1], [0.9, 0.48], [0.95, 0.46], [1, 0.0]],
			[light, velvet, velvet.lightened(0.067), edge, velvet.darkened(0.3)])
		_drape(sg, [
			[0.756 + dy, 0.268, 0.306, 0.168, 0.035], [0.737 + dy, 0.121, 0.357, 0.192, 0.063],
			[0.697 + dy * 0.3, 0.036, 0.364, 0.202, 0.068], [0.68, 0.015, 0.345, 0.195, -0.012],
			[0.645 + dy, 0.117, 0.327, 0.173, 0.053], [0.623 + dy, 0.229, 0.309, 0.171, 0.036],
			[0.62 + dy, 0.259, 0.273, 0.136, 0.033],
		], [[0, -0.64], [0.12, 0.0], [0.78, 1], [0.835, 1], [1.0, 0.22], [1, -1]],
			[velvet.darkened(0.22), velvet, edge, light, velvet.darkened(0.39)])
	var center := _front(0.0, 0.687, 0.219)
	_button(center, _scale * 0.090, GOLD)
	_button(center + Vector3.BACK * _scale * 0.034, _scale * 0.062, Color("#307877"), false)
	_button(center + Vector3(-0.019, 0.024, 0.066) * _scale, _scale * 0.011, Color("#fcf7de"), false)
	_piping([Vector3(0, 0.671, 0.23), Vector3(0, 0.59, 0.184)], 0.013, GOLD, true)
	_button(_front(0.0, 0.59, 0.19), _scale * 0.028, Color("#ffedc5"))


func _button(at: Vector3, r: float, col: Color, metal := true) -> void:
	for i in 12:
		var a := TAU * i / 12.0
		var b := TAU * (i + 1) / 12.0
		var p := Vector3(cos(a), sin(a), 0) * r
		var q := Vector3(cos(b), sin(b), 0) * r
		var lift := Vector3.BACK * r * 0.41
		var bevel := col.lerp(Color("#fff4cf"), maxf(0.0, sin(a)) * 0.72)
		var shadow := col.darkened(0.38)
		var back := Vector3.FORWARD * r
		_tri(at + p, at + p * 0.8 + back, at + q, shadow, metal)
		_tri(at + q, at + p * 0.8 + back, at + q * 0.8 + back, shadow, metal)
		_tri(at + p, at + p * 0.78 + lift, at + q, bevel, metal)
		_tri(at + q, at + p * 0.78 + lift, at + q * 0.78 + lift, shadow, metal)
		_tri(at + lift * 1.24, at + p * 0.78 + lift, at + q * 0.78 + lift, col.lerp(shadow, 0.42 + 0.41 * sin(a)), metal)


## 深色革带把腰线和衣襟收住，男装下半段让裤腰从外套里露出来。
func _waist(width: float, short_coat: bool, pants: Color) -> void:
	var y := -0.026 if short_coat else -0.172
	var strap := Color("#4d2b35") if short_coat else Color("#352935")
	var rows := []
	for row in _rows:
		var h: float = row[0] / _length
		if h >= y:
			break
		var w := width * (1.0 + 0.25 * (1.0 - smoothstep(-0.1, 0.1, row[0])))
		rows.append([h, -w, w, 0.014, 0.019])
	var span := width * (1.0 + 0.25 * (1.0 - smoothstep(-0.1, 0.1, y * _length)))
	var cols := [[0, 0], [0.17, 0.6], [0.36, 1], [0.64, 1], [0.83, 0.6], [1, 0]]
	if not short_coat:
		rows.append([y, -span, span, 0.014, 0.019])
		_drape(1.0, rows, cols, [pants.darkened(0.12), pants, pants, pants, pants.darkened(0.11)])
	var band := [
		[y - 0.030, -span, span, 0.025, 0.018],
		[y - 0.020, -span, span, 0.042, 0.019],
		[y + 0.025, -span, span, 0.042, 0.019],
		[y + 0.028, -span, span, 0.015, 0.018],
	]
	_drape(1.0, band, cols, [strap.darkened(0.33), strap, strap.lightened(0.04), strap, strap.darkened(0.33)])
	var buck := [
		Vector3(-0.102, y - 0.022, 0.077), Vector3(0.102, y - 0.022, 0.077),
		Vector3(0.102, y + 0.024, 0.077), Vector3(-0.102, y + 0.024, 0.077),
		Vector3(-0.102, y - 0.022, 0.077),
	]
	_piping(buck, 0.024, GOLD, true)
	_piping([Vector3(-0.109, y, 0.084), Vector3(0.021, y, 0.083)], 0.018, GOLD, true)
	_piping([Vector3(0.19, y - 0.028, 0.071), Vector3(0.19, y + 0.029, 0.071)], 0.041, strap.lightened(0.14))


## 少年的风筝校徽沿弯曲胸廓铺开，长大后把两面颜色换成铜和珐琅，缩成领针。
func _kite(x: float, y: float, lift: float, r: float, color: Color, edge: Color, pin := false) -> void:
	var pts := [Vector2(0, 1.23), Vector2(1.0, 0.24), Vector2(0.0, -1.46), Vector2(-1.0, 0.24)]
	var mid := _front(x, y, lift + r * 0.24)
	var outer := PackedVector3Array()
	var inner := PackedVector3Array()
	for p in pts:
		var dx: float = p.x * r
		var dy: float = p.y * r * _scale / _length
		outer.append(_front(x + dx, y + dy, lift))
		inner.append(_front(x + dx * 0.81, y + dy * 0.81, lift + r * 0.14))
	for i in 4:
		var j := (i + 1) % 4
		_tri(outer[i], outer[j], inner[j], edge, pin)
		_tri(outer[i], inner[j], inner[i], edge.lightened(0.11), pin)
		var c := edge if i == 1 or i == 3 else color
		_tri(inner[i], inner[j], mid, c.darkened(0.16 if i == 1 or i == 2 else 0.0))


func _chain() -> void:
	# 两道垂链，分别固定在左襟风筝领针和口袋扣上。
	var x := 0.436
	var y := 0.552
	for k in 2:
		var path := []
		for i in 13:
			var t := i / 12.0
			var sag := t * (1.0 - t)
			var high := lerpf(y - 0.012, 0.39, t) - sag * (0.307 + 0.16 * k)
			path.append(Vector3(lerpf(x, 0.632, t), high, lerpf(0.162, 0.054, t) + 0.029 * sag))
		_piping(path, 0.010 if k == 0 else 0.007, GOLD, true)
	_kite(x, y, 0.156, 0.067, Color("#598c87"), GOLD, true)
	_button(_front(0.632, 0.39, 0.047), _scale * 0.024, GOLD)


## 运动服前领沿两侧拉链向外翻，里衬压一根队色明线。
func _tracksuit(sg: float, coat: Color, accent: Color, opening: float) -> void:
	var rows := []
	for y in [0.816, 0.792, 0.778, 0.747, 0.725, 0.682, 0.645, 0.61, 0.565, 0.53, 0.48, 0.42]:
		if y <= opening:
			break
		# 与 toon 的 zip 曲线共用起止点，领子始终压在开口上。
		var inner := 0.041 + (0.049 / _scale) * smoothstep(opening, 0.78, y)
		var t := clampf((y - opening) / (0.78 - opening), 0.0, 1.0)
		var flare := smoothstep(0.04, 0.75, t)
		var edge := 0.092 + 0.238 * sin(PI * t) + 0.070 * flare
		if y >= 0.778:
			inner -= 0.064
			edge = 0.135
		rows.append([y, inner - 0.039, inner + edge, 0.031 + 0.028 * t, 0.024 + 0.084 * flare])
	rows.append([opening, 0.019, 0.053, 0.024, 0.018])
	_drape(sg, rows, [[0, -0.45], [0.016, 0.69], [0.064, 0.90], [0.137, 1.0], [0.73, 0.66], [0.80, 0.68], [0.87, 0.62], [0.98, 0.56], [1, -0.37]],
		[coat.darkened(0.45), Color("#d1ccba"), coat.lightened(0.18), coat.lightened(0.095), accent, coat.lightened(0.48), coat, coat.darkened(0.38)])


func _school_details(coat: Color, accent: Color, opening: float) -> void:
	var pale := Color("#e1ddce")
	var silver := Color("#a3aeac")
	var ink := coat.darkened(0.43)
	# 拉链头，上方咬合的小滑块和下方的带孔拉片。
	_piping([Vector3(0, opening + 0.010, 0.058), Vector3(0, opening - 0.028, 0.068)], 0.09, silver, true)
	_piping([Vector3(0, opening - 0.006, 0.081), Vector3(0.017, opening - 0.079, 0.096)], 0.057, GOLD, true)
	_piping([Vector3(0.012, opening - 0.046, 0.097), Vector3(0.017, opening - 0.068, 0.104)], 0.026, ink)
	# 织章。上端两道彩线，下端内收成盾形。
	var x := 0.48
	var y := 0.312
	_drape(1.0, [
		[y + 0.079, x - 0.134, x + 0.113, 0.018, 0.019],
		[y + 0.02, x - 0.134, x + 0.113, 0.018, 0.019],
		[y - 0.042, x - 0.098, x + 0.085, 0.018, 0.019],
		[y - 0.069, x - 0.013, x + 0.004, 0.018, 0.019],
	], [[0, 0], [0.055, 0], [0.14, 0.74], [0.86, 0.74], [0.95, 0.0], [1, 0]],
		[pale, accent, ink, accent, pale])
	_piping([Vector3(x - 0.136, y + 0.078, 0.036), Vector3(x, y + 0.078, 0.043), Vector3(x + 0.114, y + 0.078, 0.029)], 0.017, pale)
	_kite(x - 0.012, y + 0.012, 0.046, 0.068, accent.lightened(0.17), pale)


## 从一侧翻领顶端折到后颈，露出领座的里衬，再绕回另一侧。肩头两侧和背面使用同一块衣料。
func _neck_wrap(hr: float, coat: Color, trim: Color, school: bool) -> void:
	var w := maxf(hr * 0.55, _scale * 0.374)
	var height := 0.822 if school else 0.806
	var colors := [coat.darkened(0.43), coat.lightened(0.12), trim, coat, coat.darkened(0.19)]
	var rings := [
		[height - 0.01, 0.81], [height, 1.0], [height - 0.012, 1.022],
		[height - 0.018, 1.03], [0.761, 1.18], [0.723, 1.306],
	]
	var last := PackedVector3Array()
	for i in 25:
		var phi := lerpf(0.772, TAU - 0.772, float(i) / 24.0)
		var arc := PackedVector3Array()
		for row in rings:
			var r: float = w * row[1]
			arc.append(Vector3(sin(phi) * r, (row[0] - 0.018 * cos(phi)) * _length, cos(phi) * r * 0.93))
		if not last.is_empty():
			for j in colors.size():
				_tri(last[j], arc[j], arc[j + 1], colors[j], false, true)
				_tri(last[j], arc[j + 1], last[j + 1], colors[j], false, true)
		last = arc


## 后背由中缝收腰，后肩明线、两侧省道都沿着衣片走。
func _back(coat: Color, school: bool) -> void:
	var dark := coat.darkened(0.22)
	var light := coat.lightened(0.065)
	var bottom: float = _rows[0][0] / _length
	for i in _rows.size() - 1:
		var y: float = _rows[i][0] / _length
		var y1: float = _rows[i + 1][0] / _length
		if y1 > 0.75:
			break
		for sg in [-1.0, 1.0]:
			if school:
				if y1 < 0.02 or y > 0.36:
					continue
			else:
				var vent := 0.06 if i == 0 and bottom < -0.2 else 0.011
				var b := _point(PI, y, 0.008)
				var c := _point(PI, y1, 0.008)
				var a := _point(PI + sg * vent, y, 0.008)
				var d := _point(PI + sg * 0.011, y1, 0.008)
				_tri(a, b, c, dark, false, true)
				_tri(a, c, d, dark, false, true)
			var t0 := 0.49 + 0.22 * smoothstep(0.03, 0.62, y)
			var t1 := 0.49 + 0.22 * smoothstep(0.03, 0.62, y1)
			for k in 2:
				var phi0: float = PI + sg * (t0 + k * 0.014)
				var phi1: float = PI + sg * (t1 + k * 0.014)
				var a := _point(phi0, y, 0.008)
				var b := _point(phi1, y1, 0.008)
				var c := _point(phi1 + sg * 0.014, y1, 0.008)
				var d := _point(phi0 + sg * 0.014, y, 0.008)
				var col := light if k == 1 else dark
				if sg < 0.0:
					_tri(a, b, c, col, false, true)
					_tri(a, c, d, col, false, true)
				else:
					_tri(a, c, b, col, false, true)
					_tri(a, d, c, col, false, true)


## 梅的小背带裙，腰头包到后面，前兜留出单独一层，肩带从铜扣一直越过肩头。
func _pinafore(red: Color, pale: Color) -> void:
	var shadow := red.darkened(0.20)
	var edges := [shadow, red, red, red, red.lightened(0.11), shadow]
	var levels := [-0.06, -0.011, 0.04, 0.18, 0.30, 0.42, 0.444]
	for j in edges.size():
		for i in 32:
			var a := TAU * i / 32.0
			var b := TAU * (i + 1) / 32.0
			var p := _point(a, levels[j], 0.023)
			var q := _point(b, levels[j], 0.023)
			var r := _point(b, levels[j + 1], 0.023)
			var s := _point(a, levels[j + 1], 0.023)
			_tri(p, r, q, edges[j], false, true)
			_tri(p, s, r, edges[j], false, true)
	for sg in [-1.0, 1.0]:
		_drape(sg, [
			[0.751, 0.387, 0.556, 0.052, 0.031], [0.728, 0.402, 0.573, 0.046, 0.033],
			[0.665, 0.388, 0.575, 0.045, 0.03], [0.61, 0.364, 0.568, 0.044, 0.032],
			[0.53, 0.338, 0.538, 0.049, 0.031], [0.42, 0.309, 0.50, 0.052, 0.029],
			[0.365, 0.290, 0.48, 0.052, 0.018], [0.351, 0.318, 0.453, 0.039, 0.012],
		], [[0, 0], [0.05, 0.6], [0.12, 0.75], [0.88, 0.78], [0.95, 0.6], [1, 0]],
			[shadow, red.lightened(0.29), red, red.lightened(0.29), shadow])
		_button(_front(sg * 0.393, 0.407, 0.086), _scale * 0.056, GOLD)
		_drape(sg, [
			[0.756, 0.007, 0.413, 0.148, 0.034], [0.724, 0.008, 0.43, 0.141, 0.039],
			[0.667, 0.029, 0.451, 0.105, 0.055], [0.62, 0.086, 0.415, 0.115, 0.034],
			[0.596, 0.155, 0.347, 0.104, 0.033], [0.587, 0.223, 0.266, 0.094, 0.017],
		], [[0, -0.34], [0.022, 0.09], [0.60, 1], [0.98, 0.75], [1, 0.0]],
			[pale.darkened(0.22), pale, pale.lightened(0.12), pale.darkened(0.20)])
		# 肩带后半段跨过肩顶，接在背心上。
		var last := PackedVector3Array()
		var heights := [0.435, 0.53, 0.61, 0.665, 0.73, 0.751, 0.769, 0.766, 0.755, 0.733]
		const SHOULDER := 6
		for i in heights.size():
			var y: float = heights[i]
			var arc := PackedVector3Array()
			for x in [0.389, 0.564]:
				var point := _front(sg * x, y, 0.066)
				if i == SHOULDER:
					point.z = 0.0
				elif i < SHOULDER:
					point.z = 2.0 * _section(y).z - point.z
				arc.append(point)
			if not last.is_empty():
				_tri(last[0], arc[0], arc[1], red)
				_tri(last[0], arc[1], last[1], red)
			last = arc
	_strip(-0.35, 0.35, 0.255, 0.285, shadow, 0.071)
	_strip(-0.33, 0.33, 0.105, 0.259, red.lightened(0.055), 0.082)
	_strip(-0.31, 0.31, 0.128, 0.132, red.lightened(0.26), 0.092)
	_kite(0.0, 0.185, 0.101, 0.068, GOLD, pale)


func cut(rows: Array, spec: Dictionary, role: String, stage: String, look: Dictionary) -> ArrayMesh:
	_rows = rows
	_length = spec.torso
	_scale = spec.sh_half
	_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var coat := Color(look.get("top", "#d6cdb8"))
	var ink := coat.darkened(0.38)
	var pale := Color("#eee9d9")
	var girl := role == "mei"
	var accent := Color("#b24944") if girl else Color("#387877")
	var school := stage == "teen"
	if stage == "childhood":
		if girl:
			_pinafore(Color(look.dress), pale)
		else:
			_strip(0.17, 0.68, 0.26, 0.44, accent.darkened(0.08), 0.051)
			_strip(0.17, 0.68, 0.417, 0.445, pale, 0.068)
			_kite(0.388, 0.348, 0.081, 0.094, GOLD, pale)
	else:
		var bottom: float = rows[0][0] / _length
		_neck_wrap(spec.hr, coat, accent if school else coat.lightened(0.15), school)
		_back(coat, school)
		var opening := 0.39 if not girl else 0.50
		var w := float(look.get("inner_w", 0.14))
		var facing := Color("#62363d") if girl else Color("#1d2736")
		for sg in [-1.0, 1.0]:
			if school:
				_tracksuit(sg, coat, accent, opening)
				for k in 9:
					var y := lerpf(bottom, opening, float(k) / 9.0)
					var end := lerpf(bottom, opening, float(k + 1) / 9.0)
					_strip(sg * 0.015, sg * 0.061, y, end, ink, 0.024)
			else:
				_lapel(sg, coat, facing, w, girl)
				var edge := []
				for row in rows:
					var y: float = row[0] / _length
					if y > 0.5:
						break
					var bias := 0.25 * (1.0 - smoothstep(-0.1, 0.1, row[0]))
					edge.append(Vector3(sg * (w * (1.0 + bias) + 0.008), y, 0.017))
				_piping(edge, 0.025, facing)
				for p in edge.size():
					edge[p].x += 0.039 * sg
				_piping(edge, 0.009, coat.lightened(0.18))
			if bottom < -0.12:
				_strip(sg * 0.62, sg * 1.04, -0.184, -0.126, ink, 0.044, 0.16)
				_strip(sg * 0.62, sg * 1.04, -0.17, -0.127, coat.lightened(0.06), 0.052, 0.16)
		if school:
			_school_details(coat, accent, opening)
		else:
			if stage == "young" or stage == "middle":
				_waist(w, girl, Color(look.bottom))
			if stage == "young":
				if girl:
					_bow()
				else:
					_tie()
					_chain()
			elif girl:
				_kite(0.402, 0.542, 0.13, 0.067, accent, GOLD, true)
			for i in (2 if bottom > -0.2 else 4):
				var y := 0.208 - 0.145 * i
				var x := w * (1.0 + 0.25 * (1.0 - smoothstep(-0.1, 0.1, y * _length))) + 0.095
				_button(_front(x, y, 0.019), _scale * 0.042, GOLD)
				_piping([Vector3(-x - 0.051, y, 0.009), Vector3(-x + 0.036, y, 0.009)], 0.012, ink)
			_strip(0.50, 0.885, 0.341, 0.384, ink, 0.015, 0.023)
			_strip(0.50, 0.885, 0.351, 0.38, coat.lightened(0.08), 0.021, 0.023)
	_st.index()
	return _st.commit()


## 每道褶只从一面挤出，在另一面摊平。斜度和受力点分开调，避免肘膝变成一串圆环。
## 各圈依次是离关节的距离、底半径、斜度、起褶方向、褶深（负数压进布里）。
static func folds(length: float, radius: float, lower: bool, leg: bool, side: float) -> ArrayMesh:
	var pattern := [
		[1.0, 0.85, 0, 0, 0], [0.95, 0.87, 0.05, 0, 0.02],
		[0.90, 0.86, 0.23, 0.4, -0.07], [0.856, 0.90, 0.23, 0.4, 0.13],
		[0.80, 0.92, 0.08, 0.2, 0.03], [0.75, 0.91, -0.14, -0.2, -0.12],
		[0.715, 0.92, -0.20, -0.2, 0.06], [0.61, 0.93, -0.19, -0.8, 0.03],
		[0.52, 0.934, -0.24, -1.4, 0.01], [0.325, 0.98, -0.36, 1.4, 0.032], [0.247, 0.97, -0.43, 0.66, 0.054],
		[0.197, 0.955, -0.40, 0.66, -0.09], [0.14, 0.96, -0.18, 0.9, 0.03],
		[0.092, 0.94, -0.01, 0.2, -0.075], [0.055, 0.96, 0.09, 0.17, 0.06],
		[0.0, 0.94, 0.0, 0.0, 0.0],
	] if lower else [
		[1.0, 0.89, 0.0, 0.0, 0.0], [0.97, 0.89, 0.07, 0.4, -0.07],
		[0.93, 0.90, 0.20, 0.55, 0.12], [0.895, 0.89, 0.21, 0.55, -0.13],
		[0.82, 0.92, -0.07, -0.05, 0.12], [0.785, 0.93, -0.16, -0.05, -0.12],
		[0.71, 0.94, -0.39, -0.75, 0.02], [0.48, 0.98, -0.16, 0.65, 0.06],
		[0.35, 1.01, 0.36, 0.56, 0.046], [0.29, 1.01, 0.41, 0.56, -0.08],
		[0.2, 1.04, 0.28, 0.5, 0.03], [0.0, 1.02, 0.0, 0.0, 0.0],
	]
	# 袖口向里收进另接的罗纹或衬衫袖口。裤脚直垂盖住脚踝。
	if lower and not leg:
		pattern[0] = [0.915, 0.68, 0, 0, 0]
		pattern[1] = [0.888, 0.77, 0, 0, 0]
		pattern[2] = [0.871, 0.86, 0.022, 0.4, -0.035]
		pattern[3] = [0.837, 0.915, 0.1, 0.4, 0.105]
	if leg and not lower:
		# 大腿根收进衣摆。跨大步时上面一段能随胯转动。
		pattern[-1] = [0.0, 0.86, 0, 0, 0]
		pattern.insert(-1, [0.113, 0.97, 0.11, -0.3, 0.012])
	# 肩头往里收，膝盖和胳膊肘保留足够的转动余量。
	var shoulder := not lower and not leg
	var reach := radius / length
	var top: float = pattern.back()[1]
	for i in range(1, 5):
		var a := i * 0.36
		pattern.append([-sin(a) * reach * (0.85 if shoulder else 0.96), cos(a) * top, 0, 0, 0])
	if not lower:
		pattern.push_front([1.0 + reach * 0.48, 0.755, 0, 0, 0])
		pattern.push_front([1.0 + reach * 0.8, 0.4, 0, 0, 0])
		pattern.push_front([1.0 + reach * 0.88, 0.1, 0, 0, 0])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	const SEG := 20
	for k in pattern.size():
		var row: Array = pattern[k]
		var t: float = row[0]
		var cap := smoothstep(0.0, reach, -t) if shoulder else 0.0
		var fold := smoothstep(-0.015, 0.28, t) * (1.0 - smoothstep(0.67, 1.0, t))
		for i in SEG:
			var a := i * TAU / SEG
			var x := sin(a)
			var z := cos(a)
			var phi := atan2(x * side, -z if leg and (not lower or t < 0.5) else z)
			var pinch := float(row[4]) * 0.77 * smoothstep(-0.2, 0.94, cos(phi - float(row[3]) - 0.24 * side))
			var r := float(row[1]) + pinch + fold * (0.027 * cos(phi * 5.0 + 3.1 * t + side) + 0.017 * cos(phi * 8.0 - 4.0 * t))
			var y := -t * length + radius * float(row[2]) * (x * side + z * 0.24) * 0.72
			# 裤线在膝盖前侧，袖笼在腋下留暗部。
			var depth := 1.07 if leg else 1.03
			var front := 0.043 * fold * pow(maxf(0.0, z), 16.0) if leg else 0.0
			var shade := 1.0 + minf(0.0, pinch) * 3.2 - 0.14 * smoothstep(0.6, 1.0, -x * side)
			if lower and not leg:
				shade -= 0.24 * smoothstep(0.84, 0.91, t)
			st.set_color(Color(shade, shade, shade))
			st.set_uv(Vector2(float(i) / SEG, t))
			st.add_vertex(Vector3(radius * (r * x - side * 0.18 * cap), y, radius * (r * z * depth + front)))
	for k in pattern.size() - 1:
		for i in SEG:
			var a := k * SEG + i
			var b := k * SEG + (i + 1) % SEG
			for j in [a, b + SEG, b, a, a + SEG, b + SEG]:
				st.add_index(j)
	for i in range(1, SEG - 1):
		var last := (pattern.size() - 1) * SEG
		for j in [0, i, i + 1, last, last + i + 1, last + i]:
			st.add_index(j)
	st.generate_normals()
	return st.commit()
