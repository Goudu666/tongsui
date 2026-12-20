extends RefCounted
## 青和梅的发片。头顶按椭球的经纬排发流，耳垂以下改用三次曲线，
## 所有发片和鬓角都并到 Figure 的 hair_locks。单位是头的三个半径。
const Kit := preload("res://scripts/world3d/kit3d.gd")

# 发根、弧顶、发梢的经度；往下梳的弧长；半宽；隆起量。
# 青左分，右侧一大束往后掠，下层留下参差的碎发。
const QING := [
	[-1.24, -1.26, -1.11, 1.97, 0.21, 0.07],
	[-1.05, -1.05, -0.83, 1.75, 0.24, 0.09],
	[-0.98, -0.85, -0.65, 1.52, 0.19, 0.08],
	[-0.36, -0.51, -0.57, 1.48, 0.24, 0.05],
	[-0.37, -0.36, -0.11, 1.53, 0.23, 0.07],
	[-0.28, -0.04,  0.07, 1.65, 0.19, 0.08],
	[-0.23,  0.45,  0.34, 1.40, 0.26, 0.09],
	[ 0.45,  0.83,  0.77, 1.78, 0.27, 0.10],
	[ 0.78,  1.34,  1.08, 1.84, 0.25, 0.07],
	[-0.61, -1.22, -0.97, 1.81, 0.18, 0.18],
	[-0.49, -0.75, -0.83, 1.68, 0.19, 0.17],
	[-0.42, -0.45, -0.71, 1.57, 0.058, 0.21],
	[-0.37, -0.52, -0.03, 1.70, 0.18, 0.16],
	[-0.35, -0.43, -0.14, 1.75, 0.034, 0.19],
	[-0.28, -0.45,  0.15, 1.59, 0.19, 0.21],
	[-0.25, -0.31,  0.068, 1.714, 0.058, 0.26],
	[-0.18, -0.20,  0.61, 1.54, 0.25, 0.24],
	[-0.18, -0.09,  0.52, 1.59, 0.037, 0.28],
	[-0.07,  0.48,  0.92, 1.59, 0.28, 0.19],
	[ 0.01,  0.48,  1.12, 1.46, 0.13, 0.25],
	[ 0.29,  1.18,  0.85, 1.81, 0.10, 0.20],
]

# 梅偏右分。眉骨上方的碎发和贴住脸颊、过肩后的鬓发分开。
const MEI := [
	[-1.12, -1.37, -1.11, 1.89, 0.22, 0.09],
	[-0.73, -1.08, -0.80, 1.68, 0.26, 0.08],
	[-0.39, -0.76, -0.60, 1.46, 0.26, 0.07],
	[-0.22, -0.62, -0.66, 1.51, 0.22, 0.06],
	[ 0.06, -0.24, -0.16, 1.45, 0.17, 0.07],
	[ 0.12,  0.22,  0.06, 1.47, 0.17, 0.07],
	[ 0.32,  0.23,  0.53, 1.35, 0.21, 0.06],
	[ 0.47,  0.67,  0.77, 1.62, 0.28, 0.08],
	[ 1.00,  1.15,  1.07, 1.80, 0.27, 0.07],
	[ 0.09, -0.89, -0.80, 1.65, 0.17, 0.15],
	[ 0.13, -0.10, -0.65, 1.52, 0.2, 0.13],
	[ 0.09, -0.18, -0.41, 1.51, 0.043, 0.18],
	[ 0.17,  0.22, -0.19, 1.54, 0.10, 0.14],
	[ 0.15,  0.13, -0.24, 1.59, 0.023, 0.18],
	[ 0.19,  0.34, -0.04, 1.69, 0.11, 0.17],
	[ 0.26,  0.41,  0.08, 1.61, 0.022, 0.20],
	[ 0.32,  0.32,  0.61, 1.47, 0.16, 0.14],
	[ 0.41,  0.60,  0.67, 1.66, 0.075, 0.15],
	[ 0.29,  0.96,  0.88, 1.85, 0.19, 0.15],
]

# 每种发型共用一张小的头部空间投影贴图，转身和眨眼都不需重新绘制。
const MASK_SIZE := 512
static var cache := {}
var _cast: Image
var _st: SurfaceTool
var _r: Vector3


func cut(st: SurfaceTool, r: Vector3, kind: String, crop: float) -> Texture2D:
	_cast = Image.create(MASK_SIZE, MASK_SIZE, false, Image.FORMAT_R8)
	_st = st
	_r = r
	var blue := kind.begins_with("boy")
	var grown := kind in ["boy_short", "boy_old", "bun", "bun_grey"]
	var fringe := QING if blue else MEI
	for row in fringe:
		var end: float = row[2]
		var length: float = row[3] - crop
		if kind == "boy_long":
			end -= 0.08
			length += 0.05
		if kind == "ponytail":
			length += 0.04
		if grown:
			end += 0.22 if end >= 0 else -0.22
		var layer := clampf((row[5] - 0.135) * 0.84, 0.0, 0.106)
		_comb(row[0], row[1], end, length, row[4], row[5] * (0.72 if grown else 1.0), 0.08, layer)
	for sg: float in [-1.0, 1.0]:
		if blue:
			_short(sg, kind, grown)
		elif kind in ["long", "ponytail"]:
			_curl(sg, kind == "long")
		else:
			_comb(0.47 * sg, 0.84 * sg, 0.99 * sg, 1.99 - crop * 0.4, 0.16, 0.12)
			_comb(0.39 * sg, 0.93 * sg, 0.90 * sg, 2.08 - crop * 0.3, 0.032, 0.14)
		if kind == "long":
			_mantle(sg)
		if not grown:
			# 从发旋掀起的碎发，在逆光里留一点空隙。
			_comb(sg * 0.51, sg * 1.07, sg * 1.38, 1.28, 0.015, 0.155, 0.14, 0.094)
			_comb(sg * 0.47, sg * 1.17, sg * 1.14, 1.86, 0.013, 0.155, 0.18, 0.081)
			if blue:
				_comb(sg * 0.83, sg * 1.04, sg * 1.78, 0.91 + sg * 0.10, 0.042, 0.13, 0.10, 0.17)
				_comb(sg * 1.25, sg * 1.28, sg * 2.17, 1.41 + sg * 0.16, 0.13, 0.18, 0.22, 0.33)
		if kind in ["bun", "bun_grey", "ponytail"]:
			_tied(sg, kind)
			if grown:
				_comb(0.82 * sg, 1.32 * sg, 1.14 * sg, 1.84, 0.18, 0.106)
				_comb(0.77 * sg, 1.28 * sg, 1.08 * sg, 1.88, 0.034, 0.132)
	if not grown and blue:
		_comb(-0.55, -0.92, -1.53, 0.76, 0.072, 0.135, 0.075, 0.17)
		_comb(0.16, 0.74, 1.07, 0.84, 0.023, 0.161, 0.045, 0.20)
	elif not grown:
		_comb(0.33, 0.46, 1.08, 1.10, 0.019, 0.146, 0.02, 0.137)
	# 投影按四倍边长绘制，逐级缩小，半影宽度约为两个纹素。
	_cast.resize(MASK_SIZE / 2, MASK_SIZE / 2, Image.INTERPOLATE_BILINEAR)
	_cast.resize(MASK_SIZE / 4, MASK_SIZE / 4, Image.INTERPOLATE_BILINEAR)
	_cast.generate_mipmaps()
	return ImageTexture.create_from_image(_cast)


## 弧高渐变，根埋在发旋里，临近末端才松开。细发片的厚度和宽度一起缩小。
func _comb(root: float, bow: float, end: float, length: float, width: float, loft: float,
		start := 0.09, lift := 0.0) -> void:
	var pts := PackedVector3Array()
	var outs := PackedVector3Array()
	var count := 20 if width > 0.15 else 15
	for i in count + 1:
		var t := float(i) / count
		var phi := lerpf(lerpf(root, bow, t), lerpf(bow, end, t), t)
		var root_inset := 0.045 * (1.0 - smoothstep(0.0, 0.16, t))
		var k := 1.02 + 0.044 * t + loft * sin(PI * t) + lift * t * t * t - root_inset
		var u := Kit._sph(lerpf(start, length, t), phi, Vector3.ONE)
		pts.append(u * _r * k)
		outs.append(u)
	if absf(end) < 1.35:
		_project(pts, width, 0.54)
	Kit.lock_into(_st, pts, outs, width * _r.x, width * _r.x * 0.23,
		6 if width < 0.10 else 8, 0.0, -1.0, 0.54)


func _short(sg: float, kind: String, grown: bool) -> void:
	var fall := (0.08 if kind == "boy_long" else (-0.15 if grown else 0.0)) + 0.065 * sg
	_comb(sg * 0.83, sg * 1.30, sg * 1.04, 1.98 + fall, 0.16, 0.14)
	_comb(sg * 1.01, sg * 1.39, sg * 1.12, 2.07 + fall, 0.043, 0.15)
	# 错开顶发的两层，鬓边向后带，耳垂下面的几绺贴颈。
	for i in 6:
		var a := sg * (1.17 + i * 0.24)
		var b := sg * (1.32 + i * 0.25)
		var h := 1.33 + i * 0.23 + fall + 0.084 * sin(3.8 * i + sg) + 0.05 * sg
		if i == 1 and sg < 0:
			h -= 0.14
		if i == 2 and sg < 0:
			b -= 0.21
		var lift := 0.035 if grown else 0.15 + sin(2.5 * i) * 0.048
		_comb(a, a, b, h, 0.24, 0.11, 0.14, lift)
		_comb(a, a + 0.35 * sg, b + 0.14 * sg, h - 0.29, 0.16, 0.14, 0.15, lift * 1.37)
		if not grown:
			_comb(a, a + 0.28 * sg, b + 0.20 * sg, h - 0.20, 0.035, 0.16, 0.38, lift * 1.5)


## 两绺鬓发从耳前贴过颧骨，末端一里一外，转侧面也能看见弧线。
func _curl(sg: float, long_hair: bool) -> void:
	for k in 4:
		var pts := PackedVector3Array()
		var outs := PackedVector3Array()
		var offset: float = [0.0, -0.074, 0.14, 0.22][k]
		var phi := 0.89 + offset
		for i in 13:
			var t := i / 12.0
			var a := lerpf(0.27, phi, t) + 0.24 * sin(PI * t)
			var u := Kit._sph(0.12 + 1.49 * t, sg * a, Vector3.ONE)
			pts.append(_r * u * (1.015 + (0.16 + 0.043 * sin(k * 4.0)) * sin(PI * t * 0.71)))
			outs.append(u)
		var p0 := pts[-1] / _r
		var h := (1.84 + 0.22 * sg if long_hair else 0.94) * (1.0 + 0.14 * sin(k * 3.9))
		var curl := Vector3(sg * (0.68 + offset), -h * 0.34, 0.80 - offset)
		var sweep := Vector3(sg * (1.60 + offset), -h * 0.73, 1.11 if long_hair else 0.52)
		var tip := Vector3(sg * (0.77 + offset + 0.22 * sin(k * 3.81)), -h, 1.02 if long_hair else 0.55)
		for i in range(1, 18):
			var t := i / 17.0
			var p := p0.bezier_interpolate(curl, sweep, tip, t)
			pts.append(p * _r)
			outs.append(Vector3(sg * (0.58 + 0.33 * cos(1.6 * PI * t)), 0, 0.76))
		# 连接处按中心线作松弛，消掉从头皮过渡到自然下垂的折角。
		for pass_i in 4:
			for j in range(9, 17):
				pts[j] = (pts[j - 1] + 2.0 * pts[j] + pts[j + 1]) * 0.25
				outs[j] = (outs[j - 1] + 2.0 * outs[j] + outs[j + 1]).normalized()
		var w: float = [0.103, 0.019, 0.061, 0.016][k]
		_project(pts, w, 0.52)
		Kit.lock_into(_st, pts, outs, _r.x * w, _r.x * w * 0.25, 8, 0.0, -1.0, 0.52)


## 披发。肩头留一条连续的大色面，外层有几绺飘出轮廓，避免发尾绷成一排。
func _mantle(sg: float) -> void:
	for k in 10:
		var pts := PackedVector3Array()
		var outs := PackedVector3Array()
		var phi := sg * (1.32 + 0.20 * k + (0.30 if sg < 0 else 0.0) * (1.0 - k / 9.0))
		for i in 12:
			var t := i / 11.0
			var u := Kit._sph(0.11 + 1.48 * t, phi - sg * 0.24 * (1.0 - t), Vector3.ONE)
			pts.append(_r * u * (1.018 + (0.13 + 0.04 * cos(k * 2.0)) * sin(PI * t * 0.66)))
			outs.append(u)
		var p0 := pts[-1] / _r
		var width := 0.27 if k != 0 else 0.13
		var h := 2.68 + 0.60 * k / 9.0 + 0.31 * sin(k * 3.93 + sg)
		var p1 := Vector3(p0.x, -1.3, p0.z - 0.17)
		var p2 := Vector3(p0.x * 1.68, -h * 0.72, minf(p0.z, -0.97) * 1.7)
		var p3 := Vector3(p0.x * 1.14 + 0.24 * sin(phi * 5.0), -h, minf(p0.z, -0.97) * 1.24)
		for i in range(1, 18):
			var t := i / 17.0
			var p := p0.bezier_interpolate(p1, p2, p3, t)
			p.x += 0.13 * sin(t * TAU) * sin(phi * 3.2)
			pts.append(p * _r)
			outs.append(Vector3(sin(phi), 0.0, cos(phi) - 0.38 * t))
		for i in 4:
			for j in range(9, 15):
				pts[j] = (pts[j - 1] + 2.0 * pts[j] + pts[j + 1]) * 0.25
				outs[j] = (outs[j - 1] + 2.0 * outs[j] + outs[j + 1]).normalized()
		Kit.lock_into(_st, pts, outs, _r.x * width, _r.x * 0.075, 8, 0.0, -1.0, 0.67)


## 从鬓角与耳后斜斜往扎头处拢。耳后的两笔则顺着脖颈垂落。
func _tied(sg: float, kind: String) -> void:
	var tie := 0.92 if kind == "ponytail" else (2.08 if kind == "bun" else 1.7)
	for k in 8:
		var pts := PackedVector3Array()
		var outs := PackedVector3Array()
		var phi := 0.42 + 0.098 * k
		var theta := 0.22 + 0.18 * k
		for j in 20:
			var t := j / 19.0
			var lon := lerpf(phi, 3.09, t)
			var lat := lerpf(theta, tie, smoothstep(0.12, 1.05, t))
			lat -= sin(PI * t) * 0.02
			var u := Kit._sph(lat, lon * sg, Vector3.ONE)
			pts.append(u * _r * (1.07 + 0.025 * sin(3.0 * k) * sin(PI * t) - 0.09 * (1.0 - smoothstep(0.0, 0.22, t))))
			outs.append(u)
		Kit.lock_into(_st, pts, outs, _r.x * 0.165, _r.x * 0.042, 8, 0.0, -1.0, 0.55)
	for i in 4:
		_comb(sg * 1.81, sg * (2.02 + 0.33 * i), sg * (2.25 + 0.27 * i), 2.33 + 0.07 * i, 0.19, 0.09, 1.32)
	_comb(sg * 1.85, sg * 2.20, sg * 2.23, 2.41, 0.11, 0.09, 1.48)
	_comb(sg * 1.82, sg * 2.13, sg * 2.12, 2.44, 0.024, 0.12, 1.39)


## 从上往下按发片中心线逐行扫出投影。左右收进脸侧，投影比发梢低约 1 厘米。
func _project(pts: PackedVector3Array, half_width: float, wide: float) -> void:
	var last := Vector3.ZERO
	for i in pts.size():
		var t := float(i) / (pts.size() - 1)
		var u := pts[i] / _r.y
		var w := half_width * _r.x / _r.y
		if t > wide:
			w *= pow((1.0 - t) / (1.0 - wide), 0.85)
		var p := Vector3(1.0 + u.x * 0.94 + 0.012, 1.08 - u.y, w) * (MASK_SIZE * 0.5)
		if i > 0 and p.y > last.y:
			for y in range(maxi(ceili(last.y), 0), mini(ceili(p.y), MASK_SIZE)):
				var a := last.lerp(p, (y - last.y) / (p.y - last.y))
				var x := floori(a.x - a.z)
				_cast.fill_rect(Rect2i(x, y, ceili(a.x + a.z) - x, 1), Color.WHITE)
		last = p


## 梅的五瓣头花。两根弧形金簪压入鬓发，花托和珐琅各用一张网格。
static func plum(r: Vector3, kind: String) -> ArrayMesh:
	var metal := SurfaceTool.new()
	var enamel := SurfaceTool.new()
	metal.begin(Mesh.PRIMITIVE_TRIANGLES)
	enamel.begin(Mesh.PRIMITIVE_TRIANGLES)
	var mature := kind.begins_with("bun")
	var theta := 1.25 if mature else 1.37
	var phi := -0.94
	var lift := 1.17 if mature or kind == "pigtails" else 1.225
	var scale := r.x * (0.81 if mature else 1.0)
	var center := Kit._sph(theta, phi, r * lift)
	var basis := Basis(Vector3.UP, phi * 0.86) * Basis(Vector3.RIGHT, theta - PI * 0.5)
	for k in 2:
		var arc := PackedVector3Array()
		for i in 15:
			var t := i / 14.0
			var th := theta + 0.05 * k - 0.18 * t
			var ph := phi + 0.16 - 0.58 * t
			var rad := lift - 0.073 * pow(2.0 * t - 1.0, 4.0)
			arc.append(Kit._sph(th, ph, r * rad))
		Kit.tube_into(metal, arc, scale * 0.014, 7, scale * 0.008, Color.WHITE, false)
	for i in 5:
		var b := basis * Basis(Vector3.BACK, TAU * i / 5 + 0.14)
		var bxf := Transform3D(b.scaled(Vector3.ONE * scale), center)
		Kit.loft_into(metal, [
			[0.0, 0.015, 0.009], [0.069, 0.046, 0.018, 0.0, 0.016],
			[0.099, 0.033, 0.011, 0.0, 0.028], [0.112, 0.008, 0.009, 0.0, 0.033],
		], 10, true, true, bxf)
		Kit.loft_into(enamel, [
			[0.018, 0.01, 0.008, 0.0, 0.021, 0.5],
			[0.068, 0.038, 0.012, 0.0, 0.031],
			[0.096, 0.026, 0.010, 0.0, 0.04],
			[0.105, 0.004, 0.003, 0.0, 0.043],
		], 10, true, true, bxf)
		Kit.loft_into(metal, [
			[0.022, 0.004, 0.004, 0.0, 0.044],
			[0.040, 0.008, 0.006, 0.0, 0.045],
			[0.044, 0.004, 0.004, 0.0, 0.045],
		], 6, true, true, bxf)
	Kit.loft_into(metal, [
		[-0.031, 0.008, 0.010], [-0.016, 0.028, 0.025], [0.0, 0.033, 0.031],
		[0.019, 0.026, 0.024], [0.032, 0.008, 0.010],
	], 10, true, true, Transform3D(basis.scaled(Vector3.ONE * scale), center + basis.z * scale * 0.033))
	for st: SurfaceTool in [metal, enamel]:
		st.index()
		st.generate_normals()
	return enamel.commit(metal.commit())


## 马尾发根沿圆周排开，通过切线构造连续的截面。整束随辫子的惯性转动。
static func ponytail(r: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 10:
		var axis := PackedVector3Array()
		var pts := PackedVector3Array()
		var outs := PackedVector3Array()
		var a := TAU * k / 10.0
		var h := 2.39 + 0.32 * sin(4.82 * k)
		var kink := Vector3(0.04, -0.26, -0.87)
		for i in 13:
			var t := i / 12.0
			axis.append(Vector3.ZERO.bezier_interpolate(Vector3(0.0, 0.39, -0.54), kink + Vector3(0, 0.52, 0.02), kink, t))
		for i in range(1, 17):
			var t := i / 16.0
			var end := Vector3(0.14 * sin(a * 4.0), -h, -1.19 + 0.26 * sin(a))
			axis.append(kink.bezier_interpolate(kink - Vector3(0, 0.74, 0.03), end + Vector3(0.05, 0.47, 0.55), end, t))
		for i in axis.size():
			var t := i / float(axis.size() - 1)
			var tangent := axis[mini(i + 1, axis.size() - 1)] - axis[maxi(0, i - 1)]
			var side := Vector3.RIGHT.cross(tangent).normalized()
			var d := Vector3.RIGHT * cos(a + t * 0.54) + side * sin(a + t * 0.54)
			var rad := 0.085 + 0.17 * sin(PI * t) + 0.041 * cos(a * 4.0)
			pts.append((axis[i] + d * rad) * r)
			outs.append(d)
		Kit.lock_into(st, pts, outs, r.x * 0.188, r.x * 0.086, 8, 0.0, -1.0, 0.55)
	st.index()
	st.generate_normals()
	return st.commit()
