extends Node3D
## 泳镜：换了泳衣就有，照每个人自己的眼睛和头发裁（镜片罩住眼睛，带子勒在头发上），不用另存模型。
## 平常推在额头上，要埋脸游的时候拉下来（swim3d.gd 写 lift：1 在额头上，0 在眼睛上）。
## 戴在眼睛上、推在额头上（压在刘海外头）各裁一副，手盖着的时候换过去；每副两块网格：框、胶圈、带子一块，镜片一块。挂在头那根骨头上，坐标和头发一样（头的关节是原点）。
const RIM := 28              ## 镜框一圈几个点
const BAND := 40             ## 带子绕头几段
const TILT := 0.74           ## 推上去绕着耳朵那根轴转多少弧度

static var _cut := {}        ## 哪身 → [戴着的 [框, 镜片], 推上去的 [框, 镜片], 轴在哪]，同一个人裁一回

var lift := 1.0
var _axis := Vector3.ZERO


## who 哪一身；white、head、hair 三块网格；at 头的关节在模型里的位置（前两块是整个人的坐标）
func fit(who: String, white: Mesh, head: Mesh, hair: Mesh, at: Vector3, frame: Material) -> void:
	if not _cut.has(who):
		_cut[who] = _tailor(_verts(white), _verts(head), _verts(hair), at)
	var got: Array = _cut[who]
	_axis = got[2]
	var lens := _glass()
	for k in 2:
		for i in 2:
			var one := MeshInstance3D.new()
			one.mesh = got[k][i]
			one.material_override = frame if i == 0 else lens
			one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(one)
	place(1.0)


static func _verts(m: Mesh) -> PackedVector3Array:
	return m.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]


## 戴在哪：0 眼睛上，1 额头上。当中是拉着走的那几帧
func place(k: float) -> void:
	lift = k
	var up := k >= 0.5
	var turn := Basis(Vector3.RIGHT, TILT * (1.0 - k) if up else -TILT * k)
	var on := Transform3D(turn, _axis - turn * _axis)
	for i in get_child_count():
		var c: MeshInstance3D = get_child(i)
		c.visible = (i >= 2) == up
		c.transform = on


## 镜片：半透明，颜色在顶点上（上头深下头浅，斜着一道亮）
static func _glass() -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.render_priority = 8        # 盖在从刘海里透出来的眼睛上头（figure3d.gd 的 over 是 6）
	return m


static func _tailor(white: PackedVector3Array, head: PackedVector3Array, hair: PackedVector3Array, at: Vector3) -> Array:
	# ---- 左眼（+X）的正中和大小
	var lo := Vector3.INF
	var hi := -Vector3.INF
	for v: Vector3 in white:
		if v.x > 0.0:
			lo = lo.min(v - at)
			hi = hi.max(v - at)
	var eye := (lo + hi) * 0.5
	var rx := (hi.x - lo.x) * 0.5 + 0.0095
	var ry := maxf((hi.y - lo.y) * 0.5 + 0.0085, rx * 0.72)
	eye.x = maxf(eye.x, rx + 0.0075)
	var face := PackedVector3Array()          # 眼睛那一圈的脸
	var side := 0.0
	var mid := 0.0
	for v: Vector3 in head:
		var q := v - at
		if q.z > eye.z - 0.075 and absf(q.y - eye.y) < 0.045:
			face.append(q)
		if absf(q.y - eye.y) < 0.03:
			side = maxf(side, absf(q.x))
			mid = minf(mid, q.z)
	var axis := Vector3(0.0, eye.y + 0.010, (eye.z + mid) * 0.5)
	var front := hi.z + 0.011
	# ---- 推上去：绕着耳朵转上去，再往外让到刘海外头
	var tip := Basis(Vector3.RIGHT, -TILT)
	var way := tip * Vector3(0, 0, 1)
	var bangs := PackedFloat32Array()
	for v: Vector3 in hair:
		var q := v - axis
		if absf(absf(v.x) - eye.x) < rx and q.dot(way) > 0.0 and absf((tip.inverse() * q).y + 0.010) < ry * 0.8:
			bangs.append(q.dot(way))
	bangs.sort()
	var push := 0.0 if bangs.size() < 8 else maxf(bangs[int(bangs.size() * 0.90)] - (front - rx * 0.30 - 0.010 - axis.z), 0.0)
	var up := Transform3D(tip, axis - tip * axis + way * push)
	var shape := [eye, rx, ry, front, side, mid, axis]
	return [_make(shape, face, hair, Transform3D.IDENTITY, 0.55, 0.020), _make(shape, face, hair, up, 0.85, 0.030), axis]


## 裁一副：on 镜片从眼睛上挪到哪，tight 带子勒在头发的第几成上，rear 脑后比耳朵高多少
static func _make(shape: Array, face: PackedVector3Array, hair: PackedVector3Array, on: Transform3D, tight: float, rear: float) -> Array:
	var eye: Vector3 = shape[0]
	var rx: float = shape[1]
	var ry: float = shape[2]
	var front: float = shape[3]
	var side: float = shape[4]
	var mid: float = shape[5]
	var axis: Vector3 = shape[6]
	# ---- 镜框：贴着脸的一圈胶、往前收的筒、镜片外头的一圈边
	var ink := _Soup.new()
	var glass := _Soup.new()
	ink.on = on
	glass.on = on
	for sg: float in [1.0, -1.0]:
		var rings: Array = []
		for r: Array in [[1.16, 0.0, 0.0], [1.12, 0.35, 0.0015], [1.02, 1.0, 0.0], [1.00, 1.0, 0.0028], [0.90, 1.0, 0.0028], [0.88, 1.0, 0.0]]:
			var ring := PackedVector3Array()
			for i in RIM:
				var a := TAU * i / RIM
				var c := cos(a)
				var s := sin(a)
				# 圆角的长方，外眼角略高一点
				var x := signf(c) * pow(absf(c), 0.72) * rx * float(r[0])
				var y := signf(s) * pow(absf(s), 0.72) * ry * float(r[0]) + x * 0.10
				var p := Vector3(eye.x + x, eye.y + y, 0.0)
				var near := front - x * 0.42 - x * x * 3.0        # 镜片跟着脸往两边弯过去
				var skin := minf(_depth(face, p) + 0.0005, near - 0.003)
				p.z = lerpf(skin, near, float(r[1])) + float(r[2])
				ring.append(Vector3(p.x * sg, p.y, p.z))
			rings.append(ring)
		ink.tube(rings.slice(0, 3), 2, sg < 0.0)            # 软胶
		ink.tube(rings.slice(2), 0, sg < 0.0)               # 硬边
		# 镜片：正中鼓一点
		var rim: PackedVector3Array = rings[5]
		var c0 := Vector3.ZERO
		for v: Vector3 in rim:
			c0 += v / RIM
		c0.z += 0.0035
		var last := PackedVector3Array(rim)
		for step in 4:
			var k := 1.0 - (step + 1) / 4.0
			var ring := PackedVector3Array()
			for v: Vector3 in rim:
				var q := c0.lerp(v, k)
				q.z += 0.0025 * (1.0 - k * k)
				ring.append(q)
			for i in RIM:
				var j := (i + 1) % RIM
				glass.quad(last[i], last[j], ring[j], ring[i], func(v: Vector3) -> Color:
					var h := clampf((v.y - eye.y) / ry, -1.0, 1.0)
					var streak := smoothstep(0.0, 0.10, 0.17 - absf((v.x * sg - eye.x) / rx * 0.62 - h * 0.62 + 0.42))
					return Color(0.10, 0.34, 0.46, 0.50 + 0.16 * h).lerp(Color(0.92, 1.0, 1.0, 0.72), streak))
			last = ring
	# ---- 鼻梁
	var nose: Array = []
	for i in 7:
		var u := i / 6.0 * 2.0 - 1.0
		var c := Vector3(u * (eye.x - rx * 0.95), eye.y + 0.003, front + 0.006 - 0.006 * u * u)
		nose.append(_ring(c, Vector3(0, 0.0032, 0), Vector3(0, 0, 0.0020), 6))
	ink.tube(nose, 0, true)
	# ---- 带子：从外眼角绕到脑后，勒在头发上。一个方向上头发多半有多远，就勒到多远：再往外翘的几绺盖在带子上
	ink.on = Transform3D.IDENTITY
	var from := on * Vector3(eye.x + rx * 1.02, eye.y + rx * 0.10, front - rx * 0.42 - rx * rx * 3.0 - 0.002)
	var a0 := atan2(from.x, from.z - axis.z)
	var end := Vector3(0.0, axis.y + rear, axis.z - 0.10)
	var fall := (end.y - from.y) / (from.z - end.z)              # 带子在一个斜面上，前头接镜框、后头到脑后
	var bins: Array = []
	for i in BAND + 1:
		bins.append(PackedFloat32Array())
	for v: Vector3 in hair:
		if absf(v.y - from.y - fall * (from.z - v.z)) < 0.012:
			var a := fposmod(atan2(v.x, v.z - axis.z), TAU)
			var k := (a - a0) / (TAU - 2.0 * a0) * BAND
			if k >= 0.0 and k <= BAND:
				bins[int(roundf(k))].append(Vector2(v.x, v.z - axis.z).length())
	var far := PackedFloat32Array()
	var bare := Vector2(side + 0.003, absf(mid - axis.z) + 0.003)
	for i in BAND + 1:
		var a := a0 + (TAU - 2.0 * a0) * i / BAND
		var skull := bare.x * bare.y / Vector2(bare.y * sin(a), bare.x * cos(a)).length()
		var b: PackedFloat32Array = bins[i]
		b.sort()
		far.append(clampf(b[int(b.size() * tight)] if b.size() > 6 else 0.0, skull, skull + 0.024))      # 马尾不算
	for round_ in 6:                 # 勒紧的带子是绷直的，不跟着头发一坑一洼
		var was := far.duplicate()
		for i in range(1, BAND):
			far[i] = maxf((was[i - 1] + was[i] * 2.0 + was[i + 1]) * 0.25, was[i] * 0.985)
	var strap: Array = []
	for i in BAND + 1:
		var a := a0 + (TAU - 2.0 * a0) * i / BAND
		var u := minf(i, BAND - i) / 5.0
		var r := lerpf(Vector2(from.x, from.z - axis.z).length(), far[i], smoothstep(0.0, 1.0, u))
		var out := Vector3(sin(a), 0.0, cos(a))
		var c := out * r + Vector3(0, 0, axis.z)
		c.y = from.y + fall * (from.z - c.z)
		strap.append(_ring(c, Vector3(0, 0.0058, 0), out * 0.0012, 6))
	ink.tube(strap, 1, false)
	return [ink.mesh(true), glass.mesh(false)]


## 脸在这一点往前多远
static func _depth(face: PackedVector3Array, p: Vector3) -> float:
	var best := INF
	var z := 0.0
	for v: Vector3 in face:
		var d := Vector2(v.x - p.x, v.y - p.y).length_squared()
		if d < best:
			best = d
			z = v.z
	return z


static func _ring(c: Vector3, up: Vector3, out: Vector3, n: int) -> PackedVector3Array:
	var ring := PackedVector3Array()
	for i in n:
		var a := TAU * i / n
		ring.append(c + up * cos(a) + out * sin(a))
	return ring


## 攒三角形
class _Soup:
	var on := Transform3D.IDENTITY       ## 加进来的点先挪一挪
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var uv2 := PackedVector2Array()
	var col := PackedColorArray()

	## 一圈一圈接成筒；slot 用哪个颜色（figure3d.gd 的 _toon）
	func tube(rings: Array, slot: int, flip: bool) -> void:
		for k in rings.size() - 1:
			var a: PackedVector3Array = rings[k]
			var b: PackedVector3Array = rings[k + 1]
			for i in a.size():
				var j := (i + 1) % a.size()
				var q: Array = [on * a[i], on * a[j], on * b[j], on * b[i]]
				if flip:
					q.reverse()
				var up: Vector3 = ((q[2] as Vector3) - q[0]).cross((q[3] as Vector3) - q[1]).normalized() * -1.0
				for m: int in [0, 1, 2, 0, 2, 3]:
					v.append(q[m])
					n.append(up)
					uv.append(Vector2((slot + 0.5) / 16.0, 0.0))
					uv2.append(Vector2(1.0, 0.0))

	func quad(a: Vector3, b: Vector3, c: Vector3, d: Vector3, tone: Callable) -> void:
		for q: Vector3 in [a, b, c, a, c, d]:
			v.append(on * q)
			n.append(Vector3(0, 0, 1))
			col.append(tone.call(q))

	func mesh(solid: bool) -> ArrayMesh:
		var a := []
		a.resize(Mesh.ARRAY_MAX)
		a[Mesh.ARRAY_VERTEX] = v
		a[Mesh.ARRAY_NORMAL] = n
		if solid:
			a[Mesh.ARRAY_TEX_UV] = uv
			a[Mesh.ARRAY_TEX_UV2] = uv2
		else:
			a[Mesh.ARRAY_COLOR] = col
		var m := ArrayMesh.new()
		m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		return m
