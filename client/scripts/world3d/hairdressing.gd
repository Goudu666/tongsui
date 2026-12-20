extends RefCounted
## 青与梅的发型。以头部半径为单位，用三次贝塞尔曲线勾出外轮廓、发旋、分缝和刘海。
## 发片截面从根部舒展开，发尾分出轻薄的细梢，与发壳、辫子共用一套光照。
const Kit := preload("res://scripts/world3d/kit3d.gd")

# 投影只烘一次，随十个角色预设的网格一起复用。材质和关节由 Figure 单独保存。
const MASK_SIZE := 1024
static var cache := {}
var _cast: Image
var _st: SurfaceTool
var _r: Vector3
var _grown := false
var _shorten := 0.0


func cut(st: SurfaceTool, r: Vector3, kind: String, crop: float) -> Texture2D:
	_cast = Image.create(MASK_SIZE, MASK_SIZE, false, Image.FORMAT_R8)
	_st = st
	_r = r
	_grown = kind in ["boy_short", "boy_old", "bun", "bun_grey"]
	_shorten = crop
	if kind.begins_with("boy"):
		_qing(kind)
	else:
		_mei(kind)
	for sg: float in [-1.0, 1.0]:
		if kind == "long":
			_mantle(sg)
		if kind in ["bun", "bun_grey", "ponytail"]:
			_tied(sg, kind)
	_cast.resize(MASK_SIZE / 2, MASK_SIZE / 2, Image.INTERPOLATE_BILINEAR)
	_cast.resize(MASK_SIZE / 4, MASK_SIZE / 4, Image.INTERPOLATE_BILINEAR)
	_cast.generate_mipmaps()
	return ImageTexture.create_from_image(_cast)


static func _taper(t: float) -> float:
	return (0.42 + 0.58 * smoothstep(0.0, 0.34, t)) * pow(maxf(0.0, 1.0 - pow(t, 2.6)), 1.2)


## 一绺的宽度从发根到发梢先放后收，内侧较平，外侧有弧度，沿发梢逐渐扭转。
## 横截面用两面拼成扁叶，顶点色带方向和沿发距离，UV.x 记录同组发片的手绘深浅。
func _brush(a: Vector3, b: Vector3, c: Vector3, d: Vector3, width: float, tone: float,
		cast := false, twist := 0.0) -> void:
	var n := 20 if width >= 0.085 else 16
	# 中老年把整条弧线向上收，短发仍贴合额头，避免只抬高末端形成回钩。
	var crop := _shorten if _grown and d.z > 0.55 and d.y > -0.03 else 0.0
	var pts := PackedVector3Array()
	var normals := PackedVector3Array()
	for i in n + 1:
		var t := float(i) / n
		var p := a.bezier_interpolate(b, c, d, t)
		if crop > 0.0:
			p.y += crop * (smoothstep(0.12, 1.0, t) - t * t * t)
			p.z -= crop * t * (0.11 + 0.36 * maxf(p.y, 0.0))
		var r := p.length()
		var clearance := 0.94 + (0.127 + tone * 0.057) * smoothstep(0.0, 0.24, t)
		clearance *= 1.0 - smoothstep(0.38, 0.82, -p.y) * 0.48
		if r < clearance:
			p = p.normalized() * clearance
		pts.append(p * _r)
		normals.append(Vector3(p.x, p.y * 0.86, p.z).normalized())
	if cast and width > 0.035:
		_project(pts, width)
	var previous := PackedVector3Array()
	var tangent := Vector3.ZERO
	var across := Vector3.ZERO
	var slim := width < 0.08
	var u := [1.0, 0.22, -1.0, -0.16] if slim else [1.0, 0.68, 0.14, -0.53, -1.0, -0.56, 0.45]
	var v := [0.0, 0.32, 0.0, -0.18] if slim else [0.0, 0.16, 0.23, 0.18, 0.0, -0.13, -0.10]
	for i in n + 1:
		var t := float(i) / n
		var tg := (pts[mini(i + 1, n)] - pts[maxi(i - 1, 0)]).normalized()
		var side := tg.cross(normals[i]).normalized()
		if i > 0:
			var kept := (across - tg * tg.dot(across)).normalized()
			if side.dot(kept) < 0.0:
				side = -side
			side = kept.lerp(side, 0.27).normalized()
		across = side
		side = side.rotated(tg, twist * t * t)
		var out := side.cross(tg).normalized()
		var w := width * _r.x * _taper(t)
		var ring := PackedVector3Array()
		for j in u.size():
			ring.append(pts[i] + (side * float(u[j]) + out * float(v[j])) * w)
		if i > 0:
			var last := float(i - 1) / n
			for j in u.size():
				var k := (j + 1) % u.size()
				Kit._hair_v(_st, previous[k], tangent, last, tone + 2.0, u[k])
				Kit._hair_v(_st, ring[j], tg, t, tone + 2.0, u[j])
				Kit._hair_v(_st, previous[j], tangent, last, tone + 2.0, u[j])
				if i < n:
					Kit._hair_v(_st, previous[k], tangent, last, tone + 2.0, u[k])
					Kit._hair_v(_st, ring[k], tg, t, tone + 2.0, u[k])
					Kit._hair_v(_st, ring[j], tg, t, tone + 2.0, u[j])
		tangent = tg
		previous = ring


## 左偏分。前额内层压低，两束从眉心往右扫，额角和鬓边留出三处不等宽的小缺口。
func _qing(kind: String) -> void:
	var teen := kind == "boy_long"
	var lift := _shorten - (0.046 if teen else 0.0)
	var root := Vector3(-0.30 if not teen else -0.12, 0.78, 0.36)
	var temple := Vector3(-0.51, 0.65, 0.32)
	var top := Vector3(-0.15, 0.91, 0.08)
	var k := 0.34 if _grown else 1.0
	var h := Vector3(0.0, lift, 0.0)
	var offset := Vector3(-0.09, 0.03, 0.025) if teen else Vector3.ZERO
	# 冠顶留出一绺斜横的主发，收梢在太阳穴。靠近耳朵的一侧较短。
	_brush(top, Vector3(-0.21, 1.24, 0.64), Vector3(-0.68, 0.70, 1.05), Vector3(-0.34, 0.29, 1.04) + h, 0.31, 0.37, true)
	_brush(top, Vector3(-0.73, 1.35, 0.39), Vector3(-1.04, 0.57, 0.66), Vector3(-1.03, -0.21, 0.50) + h, 0.39, 0.48, true)
	_brush(top, Vector3(-0.56, 1.46, 0.40), Vector3(-1.09, 0.54, 0.73), Vector3(-1.26, 0.36, 0.34) + h * 0.45, 0.19, 0.77, true, 0.35)
	_brush(top, Vector3(-0.36, 1.50, 0.53), Vector3(-1.02, 0.71, 0.70), Vector3(-1.22, 0.41, 0.57) + h * 0.45, 0.041, 0.83, false, 0.41)
	_brush(top, Vector3(0.52, 1.42, 0.74), Vector3(0.01, 0.62, 1.12), Vector3(0.59, 0.22, 0.90) + h, 0.38, 0.46, true)
	# 内层贴着额头，两侧往眼角外落。
	_brush(temple, Vector3(-0.77, 0.67, 0.76), Vector3(-0.75, 0.28, 0.86), Vector3(-0.67, -0.13, 0.87) + h, 0.25, 0.14, true)
	_brush(root, Vector3(-0.35, 0.84, 0.77), Vector3(-0.21, 0.35, 1.08), Vector3(-0.24, 0.16, 1.03) + h, 0.20, 0.22, true)
	_brush(root, Vector3(0.12, 1.11, 0.67), Vector3(0.35, 0.50, 1.03), Vector3(0.60, 0.10, 0.92) + h, 0.31, 0.17, true)
	_brush(top, Vector3(0.72, 1.02, 0.58), Vector3(0.83, 0.37, 0.72), Vector3(0.68, -0.14, 0.84) + h, 0.32, 0.25, true)
	# 偏分的短侧从眉梢挑开。
	_brush(root, Vector3(-0.59, 1.06, 0.92), Vector3(-0.69, 0.34, 1.07), Vector3(-0.82, -0.26, 0.81) + h * 0.8, 0.29, 0.70, true, -0.44)
	_brush(root, Vector3(-0.41, 1.04, 0.94), Vector3(-0.44, 0.48, 1.20), Vector3(-0.86, 0.035, 0.88) + h, 0.125, 0.80, true, -0.28)
	_brush(root, Vector3(-0.33, 0.97, 1.03), Vector3(-0.47, 0.19, 1.18), Vector3(-0.63, -0.11, 0.96) + h, 0.033, 0.84, true)
	# 一道有厚度的弯钩，发尾下方再分出两笔。
	_brush(root, Vector3(-0.44, 0.87, 1.08), Vector3(-0.31, 0.10, 1.24), Vector3(0.12, -0.11, 1.07) + h, 0.16, 0.52, true, 0.42)
	_brush(root, Vector3(-0.22, 1.03, 1.26), Vector3(-0.34, 0.21, 1.41), Vector3(-0.085, -0.115, 1.125) + h, 0.034, 0.62, true)
	_brush(root, Vector3(0.05, 1.13, 1.07), Vector3(-0.19, 0.18, 1.27), Vector3(0.22, -0.185, 1.03) + h + offset, 0.21, 0.58, true, -0.34)
	_brush(root, Vector3(-0.03, 1.09, 1.24), Vector3(-0.07, 0.09, 1.31), Vector3(0.15, -0.265, 1.10) + h + offset, 0.042, 0.69, true)
	_brush(root, Vector3(0.15, 1.38, 0.99), Vector3(-0.05, 0.25, 1.35), Vector3(0.80, 0.044, 0.88) + h, 0.27, 0.79, true, -0.23)
	_brush(root, Vector3(0.27, 1.28, 1.12), Vector3(0.04, 0.28, 1.36), Vector3(0.57, -0.061, 1.03) + h, 0.032, 0.85, true)
	_brush(top, Vector3(0.58, 1.39, 0.71), Vector3(0.45, 0.23, 1.21), Vector3(0.93, -0.23, 0.74) + h * 0.7, 0.33, 0.71, true, 0.31)
	_brush(top, Vector3(0.58, 1.67, 0.71), Vector3(0.65, 0.25, 1.18), Vector3(1.27, 0.25, 0.61) + h * 0.7, 0.21, 0.83, true, 0.55)
	_brush(top, Vector3(0.59, 1.52, 0.84), Vector3(0.57, 0.19, 1.14), Vector3(1.21, 0.15, 0.69) + h, 0.055, 0.88, true)
	for sg: float in [-1.0, 1.0]:
		_short(sg, k, teen)
		_tuck(sg, 0.029)
	# 发旋处揭开一角，侧面有空气感。
	if not _grown:
		_brush(top, Vector3(0.41, 1.46, -0.32), Vector3(0.61, 0.92, -0.43), Vector3(0.94, 0.98, -0.21), 0.126, 0.74, false, 0.24)
		_brush(top, Vector3(0.33, 1.56, -0.23), Vector3(0.67, 0.94, -0.33), Vector3(0.88, 1.06, -0.16), 0.034, 0.85)
		_brush(top, Vector3(-0.48, 1.36, 0.01), Vector3(-0.69, 1.22, 0.13), Vector3(-1.08, 0.72, 0.21), 0.053, 0.64)


## 短发从额角、耳后向外翻，再向后颈收束。两边轮廓高低不齐。
func _short(sg: float, k: float, teen: bool) -> void:
	var scale := Vector3(sg, 1.0, 1.0)
	var long := (0.09 if teen else 0.0) - (_shorten * 0.4)
	var top := Vector3(-0.14, 0.92, 0.03)
	var temple := Vector3(0.52, 0.57, 0.45) * scale
	var side := Vector3(0.71, 0.46, -0.12) * scale
	var a := sg * 0.055
	_brush(temple, Vector3(1.08, 0.54, 0.55) * scale, Vector3(0.96, -0.28, 0.64) * scale, Vector3(0.76, -0.48 - long, 0.58) * scale, 0.19, 0.16, true)
	_brush(temple, Vector3(1.17, 0.73, 0.57) * scale, Vector3(0.81, -0.15, 0.59) * scale, Vector3(1.16, -0.30 - long, 0.38) * scale, 0.125, 0.46, true)
	_brush(temple, Vector3(1.00, 0.73, 0.77) * scale, Vector3(1.01, -0.38, 0.52) * scale, Vector3(0.78, -0.53 - long, 0.55) * scale, 0.042, 0.49)
	# 顶发从前向后翻出高低不同的发梢。
	for i in 5:
		var phi := 0.14 + 0.35 * i
		var f := Vector3(sg * cos(phi), 0, -sin(phi))
		var off := Vector3(sg * sin(phi), 0, cos(phi))
		var y := 0.42 + a + 0.16 * sin(2.82 * i + sg)
		var end := f * (1.06 + 0.19 * k + 0.11 * sin(2.27 * i + sg)) + Vector3.UP * y - off * 0.16
		var b := f * 0.60 + Vector3.UP * (1.33 + 0.15 * k) + off * 0.28
		var c := f * 1.02 + Vector3.UP * (y - 0.04) + off * 0.22
		_brush(top, b, c, end, 0.37, 0.59 + 0.12 * sin(i * 4.67), false, 0.41 * sg)
		if not _grown and i % 2 == 1:
			_brush(top, b + Vector3.UP * 0.052, c + off * 0.07, end + off * 0.09 + Vector3.UP * 0.11, 0.047, 0.78)
	# 侧面一绺横扫到耳后，耳边留一撮反卷的短发。
	_brush(top, Vector3(1.04, 1.31, 0.39) * scale, Vector3(1.17, 0.24, 0.45) * scale, Vector3(1.15, -0.12 + a, 0.012) * scale, 0.35, 0.45)
	_brush(top, Vector3(1.07, 1.26 + a, 0.28) * scale, Vector3(0.98, 0.22 + a, 0.54) * scale, Vector3(1.15 + 0.21 * k, 0.04 + a, 0.12) * scale, 0.204, 0.72, false, 0.51)
	if not _grown:
		_brush(temple, Vector3(1.19, 0.56, 0.62) * scale, Vector3(1.09, -0.06, 0.28) * scale, Vector3(1.26, -0.16 + a, 0.14) * scale, 0.058, 0.59)
		_brush(temple, Vector3(1.16, 0.58, 0.71) * scale, Vector3(1.04, 0.02, 0.27) * scale, Vector3(1.26, -0.08 + a, 0.32) * scale, 0.026, 0.56)
	_brush(side, Vector3(1.43, 0.10, -0.49) * scale, Vector3(0.91, -0.34, -0.49) * scale, Vector3(1.04, -0.50, -0.50) * scale, 0.23, 0.41)
	_brush(side, Vector3(1.21, 0.28, -0.20) * scale, Vector3(1.08, -0.20, -0.39) * scale, Vector3(1.11 + 0.17 * k, -0.23 + a, -0.54) * scale, 0.14, 0.44)
	_brush(side, Vector3(1.21, 0.28, -0.18) * scale, Vector3(1.09, -0.20, -0.36) * scale, Vector3(1.11 + 0.13 * k, -0.39, -0.46) * scale, 0.043, 0.62)
	for i in 5:
		var phi := 0.37 + 0.29 * i
		var f := Vector3(sg * cos(phi), 0, -sin(phi))
		var off := Vector3(sg * sin(phi), 0, cos(phi))
		# 后脑勾勒出错层的短尾，前两层朝耳后翻。
		var b := f * 1.41 + Vector3.UP * 0.74
		var cusp := f * (1.10 + 0.12 * k) - off * 0.32 - Vector3.UP * (0.06 + 0.17 * sin(i * 2.23 + sg))
		_brush(top, f * 0.99 + Vector3.UP * 1.36 + off * 0.17, f * 1.12 + Vector3.UP * 0.16 + off * 0.1, cusp, 0.34, 0.52 + 0.12 * sin(1.6 * i + sg), false, -0.38 * sg)
		var end := f * (0.87 + 0.11 * k) - off * 0.21 + Vector3.DOWN * (0.55 + long + 0.056 * i + 0.07 * sin(i * 2.81))
		_brush(top, b, f * 0.98 + Vector3.DOWN * 0.39, end, 0.25, 0.24 + 0.14 * sin(3.8 * i))
		if i > 0:
			var neck := f * 0.71 + Vector3.DOWN * (0.72 + 0.052 * i + long)
			_brush(f * 0.73, b - Vector3.UP * 0.68, f * 0.63 + Vector3.DOWN * 0.68, neck + off * 0.08, 0.154, 0.15)


## 梅右分，刘海在眼尾上方拐弯。一绺从中间掠过，其余向两边打开。
func _mei(kind: String) -> void:
	var teen := kind == "ponytail"
	var h := Vector3.UP * (_shorten - (0.037 if teen else 0.0))
	var root := Vector3(0.28 if not teen else 0.10, 0.80, 0.37)
	var top := Vector3(0.24, 0.89, -0.07)
	# 根部从头顶向发卡铺开，外面的亮发分成一长一短两层。
	_brush(top, Vector3(-0.51, 1.19, 0.54), Vector3(-0.18, 0.55, 1.12), Vector3(-0.62, 0.14, 0.90) + h, 0.40, 0.43, true)
	_brush(top, Vector3(-0.49, 1.44, 0.46), Vector3(-0.71, 0.56, 0.82), Vector3(-0.88, -0.21, 0.65) + h, 0.375, 0.47, true)
	_brush(top, Vector3(0.72, 1.17, 0.53), Vector3(0.84, 0.33, 0.76), Vector3(0.73, -0.16, 0.81) + h, 0.38, 0.46, true)
	_brush(top, Vector3(0.22, 1.09, 0.71), Vector3(0.53, 0.48, 1.05), Vector3(0.26, 0.18, 1.08) + h, 0.13, 0.31, true)
	_brush(top, Vector3(0.82, 1.29, 0.41), Vector3(1.04, 0.37, 0.79), Vector3(1.19, 0.18, 0.42) + h * 0.6, 0.163, 0.73, true, 0.37)
	_brush(top, Vector3(0.88, 1.22, 0.45), Vector3(1.01, 0.29, 0.78), Vector3(1.18, 0.04, 0.52) + h * 0.6, 0.033, 0.81)
	_brush(root, Vector3(0.03, 1.02, 0.64), Vector3(-0.21, 0.39, 1.02), Vector3(-0.16, 0.20, 1.03) + h, 0.26, 0.24, true)
	_brush(top, Vector3(-0.68, 1.07, 0.56), Vector3(-0.78, 0.26, 0.81), Vector3(-0.67, -0.025, 0.85) + h, 0.34, 0.22, true)
	_brush(root, Vector3(0.66, 0.84, 0.73), Vector3(0.54, 0.31, 1.00), Vector3(0.75, 0.02, 0.80) + h, 0.30, 0.21, true)
	_brush(root, Vector3(0.42, 0.92, 1.01), Vector3(0.35, 0.20, 1.22), Vector3(-0.13, -0.182, 1.068) + h, 0.134, 0.77, true, 0.39)
	_brush(root, Vector3(0.47, 0.87, 1.08), Vector3(0.43, 0.26, 1.25), Vector3(0.01, -0.143, 1.081) + h, 0.026, 0.84, true)
	_brush(root, Vector3(0.10, 0.95, 1.09), Vector3(0.08, 0.21, 1.21), Vector3(-0.54, 0.103, 0.98) + h, 0.165, 0.56, true)
	_brush(root, Vector3(0.03, 1.04, 1.13), Vector3(0.10, 0.34, 1.26), Vector3(-0.43, 0.031, 1.08) + h, 0.030, 0.61, true)
	_brush(root, Vector3(-0.10, 1.06, 1.16), Vector3(-0.41, 0.37, 1.23), Vector3(-0.95, -0.017, 0.77) + h, 0.245, 0.83, true, -0.13)
	_brush(root, Vector3(-0.18, 1.16, 1.12), Vector3(-0.42, 0.34, 1.21), Vector3(-0.74, -0.19, 0.84) + h, 0.056, 0.72, true)
	_brush(top, Vector3(-0.66, 1.19, 0.63), Vector3(-0.83, 0.47, 0.96), Vector3(-0.93, 0.015, 0.63) + h, 0.25, 0.62, true)
	_brush(root, Vector3(0.72, 1.11, 0.88), Vector3(0.64, 0.17, 0.96), Vector3(0.98, -0.024, 0.61) + h, 0.26, 0.76, true)
	_brush(root, Vector3(0.69, 1.13, 1.01), Vector3(0.45, 0.32, 1.15), Vector3(0.67, -0.145, 0.92) + h, 0.092, 0.84, true)
	_brush(top, Vector3(0.97, 1.16, 0.16), Vector3(1.12, 0.36, 0.42), Vector3(1.0, -0.40, 0.44) + h, 0.285, 0.59, true)
	_brush(top, Vector3(-0.79, 1.40, 0.42), Vector3(-1.13, 0.42, 0.43), Vector3(-0.94, -0.32, 0.48) + h, 0.27, 0.59, true)
	if not _grown:
		_brush(top, Vector3(-0.69, 1.44, 0.25), Vector3(-0.88, 0.92, 0.71), Vector3(-1.04, 0.17, 0.65), 0.160, 0.84)
		_brush(top, Vector3(-0.60, 1.57, 0.25), Vector3(-0.96, 0.88, 0.66), Vector3(-1.14, 0.38, 0.49), 0.023, 0.84)
	for sg: float in [-1.0, 1.0]:
		_tuck(sg, 0.032 if sg > 0.0 else 0.077)
		if kind in ["long", "ponytail"]:
			var scale := Vector3(sg, 1.0, 1.0)
			_brush(top, Vector3(1.21, 1.43, 0.25) * scale, Vector3(0.99, 0.18, 0.39) * scale, Vector3(1.05, -0.30, 0.43) * scale, 0.22, 0.57)
			_brush(top, Vector3(1.10, 1.22, 0.56) * scale, Vector3(1.0, 0.07, 0.78) * scale, Vector3(0.91, -0.43, 0.65) * scale, 0.088, 0.74)
			if kind == "long":
				_brush(top, Vector3(1.19, 1.27, 0.27) * scale, Vector3(1.35, 0.12, 0.17) * scale, Vector3(1.02, -0.12, -0.41) * scale, 0.202, 0.53)
				_brush(top, Vector3(1.14, 1.37, 0.34) * scale, Vector3(1.24, 0.06, -0.06) * scale, Vector3(1.14, -0.10, -0.39) * scale, 0.032, 0.61)
				_brush(top, Vector3(1.35, 1.35, -0.21) * scale, Vector3(1.16, 0.10, -0.33) * scale, Vector3(1.17, -0.85, -0.59) * scale, 0.20, 0.54)
				_brush(top, Vector3(1.27, 1.34, -0.36) * scale, Vector3(1.28, 0.10, -0.21) * scale, Vector3(1.28, -1.49, -1.16) * scale, 0.046, 0.66)
			_curl(sg, kind == "long")
		else:
			_comb(0.47 * sg, 0.84 * sg, 0.99 * sg, 1.99 - _shorten * 0.4, 0.16, 0.12)
			_comb(0.39 * sg, 0.93 * sg, 0.90 * sg, 2.08 - _shorten * 0.3, 0.032, 0.14)


## 一束贴耳的暗发，发际线从颞角斜着拢至耳后。沿着耳轮留一笔断开的细发。
func _tuck(sg: float, height: float) -> void:
	var direction := Vector3(sg, 1.0, 1.0)
	var start := Vector3(0.66, 0.34, 0.25) * direction
	var b := Vector3(1.19, 0.15, 0.36) * direction
	var c := Vector3(1.23, -height, -0.14) * direction
	var end := Vector3(0.95, -height * 1.4, -0.48) * direction
	_brush(start, b, c, end, 0.16, 0.26)
	_brush(start, b, c + Vector3.DOWN * 0.071, end + Vector3(0.09 * sg, 0.02, 0.11), 0.029, 0.36)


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


## 两绺鬓发从耳前贴过颧骨，末端一里一外，转侧面也能看见弧线。
func _curl(sg: float, long_hair: bool) -> void:
	for k in 4:
		var pts := PackedVector3Array()
		var outs := PackedVector3Array()
		var offset: float = [0.0, -0.074, 0.14, 0.22][k]
		var phi := 0.89 + offset
		for i in 13:
			var t := i / 12.0
			var a := lerpf(0.27, phi, t) + 0.21 * sin(PI * t)
			var u := Kit._sph(0.12 + 1.49 * t, sg * a, Vector3.ONE)
			pts.append(_r * u * (1.015 + (0.16 + 0.043 * sin(k * 4.0)) * sin(PI * t * 0.71)))
			outs.append(u)
		var p0 := pts[-1] / _r
		var h := (1.84 + 0.18 * sg if long_hair else 0.87) * (1.0 + 0.14 * sin(k * 3.9))
		var curl := Vector3(sg * (0.68 + offset), -h * 0.34, 0.80 - offset)
		var sweep := Vector3(sg * (1.51 + offset), -h * 0.73, 1.11 if long_hair else 0.52)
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
		var w: float = [0.12, 0.013, 0.064, 0.014][k]
		_project(pts, w, 0.52)
		Kit.lock_into(_st, pts, outs, _r.x * w, _r.x * w * 0.25, 8, 0.0, 2.49 + 0.054 * k, 0.52)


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
		var p2 := Vector3(p0.x * (1.68 + 0.23 * sin(3.64 * k)), -h * 0.72, minf(p0.z, -0.97) * (1.74 + 0.24 * cos(2.9 * k)))
		var p3 := Vector3(p0.x * (1.14 + 0.17 * sin(2.42 * k + sg)) + 0.25 * sin(phi * 5.0), -h, minf(p0.z, -0.97) * (1.28 + 0.33 * sin(k * 3.47)))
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
		Kit.lock_into(_st, pts, outs, _r.x * width, _r.x * 0.075, 8, 0.0, 2.45 + 0.19 * cos(k * 3.78), 0.67)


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
## _brush 用自己的发梢轮廓，Kit.lock_into 用相同的 wide 参数计算宽度。
func _project(pts: PackedVector3Array, half_width: float, wide := 0.0) -> void:
	var last := Vector3.ZERO
	for i in pts.size():
		var t := float(i) / (pts.size() - 1)
		var u := pts[i] / _r.y
		var w := half_width * _r.x / _r.y
		if wide == 0.0:
			w *= _taper(t)
		elif t > wide:
			w *= pow((1.0 - t) / (1.0 - wide), 0.85)
		var p := Vector3(1.0 + u.x * 0.96 + 0.013, 1.067 - u.y, w) * (MASK_SIZE * 0.5)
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
	var lift := 1.205 if mature or kind == "pigtails" else 1.225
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
		var h := 2.32 + 0.33 * sin(4.82 * k)
		var kink := Vector3(0.06, -0.23, -0.90)
		for i in 13:
			var t := i / 12.0
			axis.append(Vector3.ZERO.bezier_interpolate(Vector3(0.0, 0.39, -0.54), kink + Vector3(0, 0.52, 0.02), kink, t))
		for i in range(1, 17):
			var t := i / 16.0
			var end := Vector3(0.22 * sin(a * 4.0), -h, -1.24 + 0.32 * sin(a))
			axis.append(kink.bezier_interpolate(kink - Vector3(0, 0.74, 0.03), end + Vector3(0.09, 0.49, 0.73), end, t))
		for i in axis.size():
			var t := i / float(axis.size() - 1)
			var tangent := axis[mini(i + 1, axis.size() - 1)] - axis[maxi(0, i - 1)]
			var side := Vector3.RIGHT.cross(tangent).normalized()
			var d := Vector3.RIGHT * cos(a + t * 0.54) + side * sin(a + t * 0.54)
			var rad := 0.085 + 0.17 * sin(PI * t) + 0.041 * cos(a * 4.0)
			pts.append((axis[i] + d * rad) * r)
			outs.append(d)
		Kit.lock_into(st, pts, outs, r.x * 0.188, r.x * 0.082, 8, 0.0, 2.54 + 0.16 * cos(2.0 * a), 0.55)
		# 三缕从母束上松开，根部扎在一起，梢头略微分叉。
		if k in [1, 4, 7]:
			for i in pts.size():
				var t := i / float(pts.size() - 1)
				pts[i] += outs[i] * r * (0.17 * sin(0.92 * PI * t))
				pts[i].z -= 0.23 * t * t * r.z
				pts[i].y += 0.16 * t * t * r.y
			Kit.lock_into(st, pts, outs, r.x * 0.043, r.x * 0.014, 6, 0.0, 2.72, 0.37)
	st.index()
	st.generate_normals()
	return st.commit()
