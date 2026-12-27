extends RefCounted
## 实时 3D 的网格工具：放样（人身子、胳膊腿、裙子、鞋）、头部截面与五官浮雕、发壳（头发）、管子（电线、树枝）。
## 都在代码里现搭，不带模型文件：改一个数，整个人、整条街一起变（同岁美术一向是程序化的，见 tools/art/README.md）。
## 单位是米；人朝 +Z（对着镜头），+Y 朝上。

const TAU_ := TAU
## 细长的东西（栏杆、扶手、灯杆、桌腿）：横着量不到这么宽的，顶点色的透明度记成一半，场景的着色器在画阴影图的时候把它收成一个点。
## 太阳一低，细条的影子是一地密密的道道，人脚下全是线（docs/SCENE_CRAFT.md「第三轮」）
const THIN := 0.085


## 放样：沿 Y 轴一圈一圈的椭圆连起来。rings = [[y, 半宽 rx, 半厚 rz, 中心 x 偏, 中心 z 偏, 明暗, 褶], ...]（后面的可省）
## 明暗：1 不变、小于 1 往暗压（顶点色，关节、领口底下、裙褶里的「窝」，toon 用 COLOR.r 压暗）；
## 褶：这一圈按 pleats 个褶往外鼓多少（半径的几分之几：裙摆的百褶）。两头可以封口（收成一个点）。seg = 一圈几段
static func loft(rings: Array, seg := 16, cap_bottom := true, cap_top := true, pleats := 0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	loft_into(st, rings, seg, cap_bottom, cap_top, Transform3D.IDENTITY, pleats)
	st.generate_normals()
	return st.commit()


## 放样加进一个批次（几段并成一张网格：手掌 + 大拇指、鞋），xf 把整段挪 / 转过去
static func loft_into(st: SurfaceTool, rings: Array, seg := 16, cap_bottom := true, cap_top := true, xf := Transform3D.IDENTITY, pleats := 0) -> void:
	var n := rings.size()
	var pts: Array = []
	var shd: Array = []
	for r in rings:
		var row := PackedVector3Array()
		var cx: float = r[3] if r.size() > 3 else 0.0
		var cz: float = r[4] if r.size() > 4 else 0.0
		var pl: float = r[6] if r.size() > 6 else 0.0
		for i in seg:
			var a := TAU_ * float(i) / float(seg)
			var k := 1.0
			if pleats > 0 and pl != 0.0:
				# 褶：圆的一半是鼓出来的面，一半是折进去的窝（不是正弦波，像压过的褶）
				var w := absf(sin(a * float(pleats) * 0.5))
				k += pl * (pow(w, 0.6) - 0.6)
			row.append(xf * Vector3(cx + sin(a) * float(r[1]) * k, float(r[0]), cz + cos(a) * float(r[2]) * k))
		pts.append(row)
		shd.append(float(r[5]) if r.size() > 5 else 1.0)
	for k in n - 1:
		var v0: float = float(k) / float(n - 1)
		var v1: float = float(k + 1) / float(n - 1)
		var c0 := Color(shd[k], shd[k], shd[k])
		var c1 := Color(shd[k + 1], shd[k + 1], shd[k + 1])
		for i in seg:
			var j := (i + 1) % seg
			var u0 := float(i) / float(seg)
			var u1 := float(i + 1) / float(seg)
			var a: Vector3 = pts[k][i]
			var b: Vector3 = pts[k][j]
			var c: Vector3 = pts[k + 1][j]
			var d: Vector3 = pts[k + 1][i]
			for v in [[a, c0, Vector2(u0, v0)], [c, c1, Vector2(u1, v1)], [b, c0, Vector2(u1, v0)], [a, c0, Vector2(u0, v0)], [d, c1, Vector2(u0, v1)], [c, c1, Vector2(u1, v1)]]:
				st.set_color(v[1])
				st.set_uv(v[2])
				st.add_vertex(v[0])
	if cap_bottom:
		var r0: Array = rings[0]
		var c := xf * Vector3(r0[3] if r0.size() > 3 else 0.0, float(r0[0]), r0[4] if r0.size() > 4 else 0.0)
		var cc := Color(shd[0], shd[0], shd[0])
		for i in seg:
			for v in [c, pts[0][i], pts[0][(i + 1) % seg]]:
				st.set_color(cc)
				st.set_uv(Vector2.ZERO)
				st.add_vertex(v)
	if cap_top:
		var r: Array = rings[n - 1]
		var c := xf * Vector3(r[3] if r.size() > 3 else 0.0, float(r[0]), r[4] if r.size() > 4 else 0.0)
		var cc := Color(shd[n - 1], shd[n - 1], shd[n - 1])
		for i in seg:
			for v in [c, pts[n - 1][(i + 1) % seg], pts[n - 1][i]]:
				st.set_color(cc)
				st.set_uv(Vector2.ZERO)
				st.add_vertex(v)


## 椭球（头、手、球）
static func ellipsoid(r: Vector3, seg := 24, rings := 16) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for j in rings:
		var t0 := PI * float(j) / float(rings)
		var t1 := PI * float(j + 1) / float(rings)
		for i in seg:
			var p0 := TAU_ * float(i) / float(seg)
			var p1 := TAU_ * float(i + 1) / float(seg)
			var a := _sph(t0, p0, r)
			var b := _sph(t0, p1, r)
			var c := _sph(t1, p1, r)
			var d := _sph(t1, p0, r)
			_quad_n(st, a, b, c, d, r)
	return st.commit()


static func _sph(theta: float, phi: float, r: Vector3) -> Vector3:
	return Vector3(sin(theta) * sin(phi) * r.x, cos(theta) * r.y, sin(theta) * cos(phi) * r.z)


## 一根管子沿着几个点走（电线、树枝、鱼竿）
static func tube(points: PackedVector3Array, radius: float, seg := 6, r_end := -1.0) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	tube_into(st, points, radius, seg, r_end)
	return st.commit()


## 管子加进一个批次：每个顶点都带颜色、法线、UV（和 box_into、cyl_into 同一种格式，能并在一张网格里）。
## normals = false：并进 loft_into 那种不带法线、最后统一 generate_normals 的批次（一张网格里顶点格式得一样，
## 不然 SurfaceTool 每个顶点报一条错）
static func tube_into(st: SurfaceTool, points: PackedVector3Array, radius: float, seg := 6, r_end := -1.0, color := Color.WHITE, normals := true) -> void:
	if radius < THIN * 0.5:
		color.a *= 0.5
	if r_end < 0.0:
		r_end = radius
	var n := points.size()
	var rings: Array = []
	var norms: Array = []
	for k in n:
		var dir: Vector3
		if k == 0:
			dir = points[1] - points[0]
		elif k == n - 1:
			dir = points[k] - points[k - 1]
		else:
			dir = points[k + 1] - points[k - 1]
		dir = dir.normalized()
		var up := Vector3.UP if absf(dir.dot(Vector3.UP)) < 0.95 else Vector3.RIGHT
		var s := dir.cross(up).normalized()
		var t := s.cross(dir).normalized()
		var r := lerpf(radius, r_end, float(k) / float(max(1, n - 1)))
		var ring := PackedVector3Array()
		var nr := PackedVector3Array()
		for i in seg:
			var a := TAU_ * float(i) / float(seg)
			var d := s * cos(a) + t * sin(a)
			ring.append(points[k] + d * r)
			nr.append(d)
		rings.append(ring)
		norms.append(nr)
	for k in n - 1:
		for i in seg:
			var j := (i + 1) % seg
			# 从外面看：a = 这一圈第 i 个、b = 下一圈第 i 个、c = 下一圈第 j 个、d = 这一圈第 j 个
			var idx := [[k, i], [k + 1, j], [k + 1, i], [k, i], [k, j], [k + 1, j]]
			for q in idx:
				st.set_color(color)
				if normals:
					st.set_normal(norms[q[0]][q[1]])
				st.set_uv(Vector2.ZERO)
				st.add_vertex(rings[q[0]][q[1]])


## 盒子一个面的四个角：UV 加 4，着色器看到大于 3.5 就知道这是盒子的面，算得出离边多远（grain.gdshaderinc 的 rim_dist），边角磨亮靠它
const FACE_UV: Array[Vector2] = [Vector2(4, 4), Vector2(5, 4), Vector2(5, 5), Vector2(4, 5)]

## 往一个 SurfaceTool 里加一个盒子（街景大量的方块：墙、窗框、货架、招牌），可带变换
static func box_into(st: SurfaceTool, size: Vector3, xf := Transform3D.IDENTITY, color := Color.WHITE) -> void:
	if size.x + size.y + size.z - maxf(size.x, maxf(size.y, size.z)) - minf(size.x, minf(size.y, size.z)) < THIN:
		color.a *= 0.5
	var h := size / 2.0
	var c := [
		Vector3(-h.x, -h.y, -h.z), Vector3(h.x, -h.y, -h.z), Vector3(h.x, h.y, -h.z), Vector3(-h.x, h.y, -h.z),
		Vector3(-h.x, -h.y, h.z), Vector3(h.x, -h.y, h.z), Vector3(h.x, h.y, h.z), Vector3(-h.x, h.y, h.z)]
	var faces := [[4, 5, 6, 7, Vector3.BACK], [1, 0, 3, 2, Vector3.FORWARD], [5, 1, 2, 6, Vector3.RIGHT],
		[0, 4, 7, 3, Vector3.LEFT], [7, 6, 2, 3, Vector3.UP], [0, 1, 5, 4, Vector3.DOWN]]
	var b := xf.basis
	for f in faces:
		var nrm: Vector3 = (b * (f[4] as Vector3)).normalized()
		var p := [xf * (c[f[0]] as Vector3), xf * (c[f[1]] as Vector3), xf * (c[f[2]] as Vector3), xf * (c[f[3]] as Vector3)]
		for idx: int in [0, 2, 1, 0, 3, 2]:
			st.set_color(color)
			st.set_normal(nrm)
			st.set_uv(FACE_UV[idx])
			st.add_vertex(p[idx])


## 往 SurfaceTool 里加一根竖着的圆柱（电线杆、桌腿、蒸笼）：底面中心 base，半径 r0（底）r1（顶）
static func cyl_into(st: SurfaceTool, base: Vector3, r0: float, r1: float, h: float, seg := 10, color := Color.WHITE, caps := true) -> void:
	if maxf(r0, r1) < THIN * 0.5 and h > THIN:
		color.a *= 0.5
	for i in seg:
		var a0 := TAU_ * float(i) / float(seg)
		var a1 := TAU_ * float(i + 1) / float(seg)
		var d0 := Vector3(sin(a0), 0, cos(a0))
		var d1 := Vector3(sin(a1), 0, cos(a1))
		var p00 := base + d0 * r0
		var p01 := base + d1 * r0
		var p10 := base + d0 * r1 + Vector3(0, h, 0)
		var p11 := base + d1 * r1 + Vector3(0, h, 0)
		for v in [[p00, d0], [p11, d1], [p01, d1], [p00, d0], [p10, d0], [p11, d1]]:
			st.set_color(color)
			st.set_normal(v[1])
			st.set_uv(Vector2.ZERO)
			st.add_vertex(v[0])
		if caps:
			var top := base + Vector3(0, h, 0)
			for v in [top, p11, p10]:
				st.set_color(color)
				st.set_normal(Vector3.UP)
				st.set_uv(Vector2.ZERO)
				st.add_vertex(v)


## 一盘下到一半的象棋：at 是棋盘面正中，w 棋盘多宽；两边的人坐在 x 两头，中间空着给手落子。
## 线、浅子、深子各进一个 SurfaceTool（同一个也行，颜色写在顶点上）
static func chess_into(line: SurfaceTool, pale: SurfaceTool, dark: SurfaceTool, at: Vector3, w: float) -> void:
	var c := w * 0.92 / 9.0
	var ink := Color("#5a4632")
	for i in 10:
		var x := (float(i) - 4.5) * c
		box_into(line, Vector3(0.0035, 0.0016, c * 8.0), Transform3D(Basis(), at + Vector3(x, 0.0008, 0)), ink)
	for i in 9:
		var z := (float(i) - 4.0) * c
		for sg: float in [-1.0, 1.0]:
			box_into(line, Vector3(c * 4.0, 0.0016, 0.0035), Transform3D(Basis(), at + Vector3(sg * c * 2.5, 0.0008, z)), ink)
	# [离自己底线几格, 横着第几路]
	var men := {-1.0: [[0, 0], [0, 3], [0, 4], [0, 5], [1, 4], [2, 1], [2, 6], [3, 0], [3, 8]], 1.0: [[0, 1], [0, 4], [0, 5], [0, 8], [2, 2], [2, 7], [3, 2], [3, 6], [3, 8]]}
	for sg: float in men:
		for q: Array in men[sg]:
			var p := at + Vector3(sg * (4.5 - float(q[0])) * c, 0.001, (float(q[1]) - 4.0) * c)
			cyl_into(pale if sg < 0.0 else dark, p, c * 0.44, c * 0.40, 0.012, 10, Color("#ecd49c") if sg < 0.0 else Color("#a8452f"))


static func box(size: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	box_into(st, size)
	return st.commit()


## 四边形：从外面看 a 左下、b 右下、c 右上、d 左上（逆时针）。Godot 的正面是顺时针，所以按 a,c,b / a,d,c 出
static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, ua: Vector2, ub: Vector2, uc: Vector2, ud: Vector2) -> void:
	st.set_uv(ua); st.add_vertex(a)
	st.set_uv(uc); st.add_vertex(c)
	st.set_uv(ub); st.add_vertex(b)
	st.set_uv(ua); st.add_vertex(a)
	st.set_uv(ud); st.add_vertex(d)
	st.set_uv(uc); st.add_vertex(c)


## 椭球用：法线按椭球解析算（比 generate_normals 光滑）
static func _quad_n(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, r: Vector3) -> void:
	# 顶上、底下那一圈并成了一点，少一个三角
	var tris := [a, c, d] if a.is_equal_approx(b) else ([a, b, c] if c.is_equal_approx(d) else [a, b, c, a, c, d])
	for v: Vector3 in tris:
		st.set_normal(Vector3(v.x / (r.x * r.x), v.y / (r.y * r.y), v.z / (r.z * r.z)).normalized())
		st.add_vertex(v)


## 一块不受光的软影子（脚底、桌底的接触阴影：没有 SSAO，靠它把东西「放」在地上）
static func blob_shadow(w: float, d: float, strength := 0.45) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(w, d)
	q.orientation = PlaneMesh.FACE_Y
	mi.mesh = q
	var m := ShaderMaterial.new()
	m.shader = preload("res://shaders/3d/blob.gdshader")
	m.set_shader_parameter("strength", strength)
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position.y = 0.004
	return mi


## 常用的实色材质（布、塑料、漆）：粗糙度、要不要一点边缘光（布的绒感）
static func mat(c: Color, rough := 0.75, metal := 0.0, rim := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	if rim > 0.0:
		m.rim_enabled = true
		m.rim = rim
		m.rim_tint = 0.6
	return m


## 头的水平截面，从颅顶到颏下。四列是高度、宽度系数、面部与后脑的纵深。
## 前脸单独走线，侧影从眉弓、鼻根、唇珠到颏唇沟均有真实起伏。
const PROFILE := [
	Vector4(1.0, 0.0, 0.0, 0.0),
	Vector4(0.96, 0.28, 0.27, -0.28),
	Vector4(0.855, 0.51, 0.50, -0.53),
	Vector4(0.685, 0.72, 0.686, -0.73),
	Vector4(0.48, 0.876, 0.798, -0.87),
	Vector4(0.27, 0.964, 0.859, -0.961),
	Vector4(0.10, 0.99, 0.867, -1.0),
	Vector4(-0.03, 0.981, 0.853, -0.994),
	Vector4(-0.14, 0.963, 0.821, -0.963),
	Vector4(-0.26, 0.933, 0.806, -0.903),
	Vector4(-0.38, 0.89, 0.81, -0.833),
	Vector4(-0.46, 0.85, 0.808, -0.731),
	Vector4(-0.52, 0.811, 0.799, -0.633),
	Vector4(-0.57, 0.767, 0.792, -0.534),
	Vector4(-0.616, 0.724, 0.783, -0.442),
	Vector4(-0.655, 0.677, 0.772, -0.334),
	Vector4(-0.693, 0.619, 0.764, -0.244),
	Vector4(-0.738, 0.555, 0.749, -0.118),
	Vector4(-0.80, 0.461, 0.732, 0.047),
	Vector4(-0.875, 0.336, 0.716, 0.225),
	Vector4(-0.945, 0.195, 0.683, 0.366),
	Vector4(-0.986, 0.086, 0.636, 0.465),
	Vector4(-1.0, 0.0, 0.559, 0.559),
]


## 手腕在原点，指尖朝下。掌心朝腿（-side * X）、拇指在前（+Z）。只镜像每圈的圆心，三角形的朝向不变。
static func hand(sz: float, slim := 1.0, side := 1.0, poseable := false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var dims := Vector3(slim, 1.0, lerpf(1.0, slim, 0.55)) * sz
	var scale := Transform3D(Basis.from_scale(dims), Vector3.ZERO)
	# UV2 临时记下手指的序号。四指、拇指、掌根各自形变后仅保留一套索引。
	st.set_uv2(Vector2.ZERO)
	# 腕骨往手背缓缓放平，掌根厚、四指的根部收薄。最下面两圈藏进指缝。
	loft_into(st, [
		[-1.09, 0.072, 0.31, 0.035 * side, 0.052, 0.85],
		[-1.02, 0.124, 0.402, 0.035 * side, 0.025, 0.95],
		[-0.91, 0.17, 0.453, 0.035 * side, 0.0],
		[-0.76, 0.194, 0.456, 0.026 * side, -0.006],
		[-0.49, 0.225, 0.428, 0.0, -0.012],
		[-0.27, 0.243, 0.366, 0.0, -0.012],
		[-0.105, 0.25, 0.32, 0.0, 0.0, 0.95],
		[0.1, 0.235, 0.27, 0.0, 0.0, 0.9],
	], 12, true, true, scale)
	# 从小指到食指：掌指关节的位置、指尖高度、粗细、往掌心弯多少、张开多少。
	# 放松时小指弯得最多，食指最直。靠指根那一节最长，第二、三节之间再往内扣一点。
	var fingers := [
		[-0.316, 0.81, 1.66, 0.085, 0.39, -0.045],
		[-0.117, 0.89, 1.898, 0.097, 0.35, -0.023],
		[0.098, 0.92, 2.005, 0.105, 0.273, 0.009],
		[0.309, 0.88, 1.942, 0.1, 0.173, 0.048],
	]
	for k in fingers.size():
		st.set_uv2(Vector2(k + 1, 0))
		var finger: Array = fingers[k]
		var rings: Array = []
		# 从指腹圆头到指根。关节处稍鼓，指节之间收窄。
		for row in [[1.0, 0.25, 0.87], [0.977, 0.61, 0.94], [0.929, 0.786, 1.0], [0.826, 0.794, 0.95],
				[0.77, 0.865, 1.0], [0.722, 0.82, 0.88], [0.59, 0.85, 0.98], [0.485, 0.947, 1.0],
				[0.443, 0.927, 0.90], [0.389, 0.964, 0.95], [0.19, 1.0, 1.0], [0.109, 1.08, 0.86], [0.0, 0.85, 0.82]]:
			var t: float = row[0]
			var curve := 0.18 * t + 0.96 * maxf(t - 0.41, 0.0) + 1.1 * maxf(t - 0.77, 0.0)
			var x := 0.055 - 0.39 * float(finger[0]) * float(finger[0]) - float(finger[4]) * curve
			var r := float(finger[3]) * float(row[1])
			rings.append([-lerpf(finger[1], finger[2], t), r * 1.105, r, x * side, finger[0] + finger[5] * t, row[2]])
		loft_into(st, rings, 8, true, false, scale)
	st.set_uv2(Vector2(5, 0))
	# 大鱼际连着掌根。拇指向前分开，末节稍向掌心收。
	loft_into(st, [
		[-1.325, 0.042, 0.042, -0.335 * side, 0.552],
		[-1.287, 0.089, 0.087, -0.322 * side, 0.561],
		[-1.22, 0.104, 0.103, -0.305 * side, 0.564],
		[-1.085, 0.098, 0.102, -0.271 * side, 0.572, 0.95],
		[-1.02, 0.112, 0.114, -0.255 * side, 0.57],
		[-0.805, 0.129, 0.146, -0.212 * side, 0.483],
		[-0.69, 0.144, 0.19, -0.185 * side, 0.392],
		[-0.49, 0.154, 0.227, -0.152 * side, 0.258],
		[-0.305, 0.115, 0.179, -0.12 * side, 0.176],
		[-0.2, 0.073, 0.125, -0.07 * side, 0.14],
	], 10, true, false, scale)
	st.generate_normals()
	st.index()
	var arr := st.commit_to_arrays()
	var tags: PackedVector2Array = arr[Mesh.ARRAY_TEX_UV2]
	arr[Mesh.ARRAY_TEX_UV2] = null
	var out := ArrayMesh.new()
	if not poseable:
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
		return out
	out.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	var shapes := []
	for pose in ["grip", "spread"]:
		out.add_blend_shape(pose)
		var pos: PackedVector3Array = arr[Mesh.ARRAY_VERTEX].duplicate()
		for k in pos.size():
			var tag := int(tags[k].x)
			if tag == 0:
				continue
			# 镜像到同一只手，在掌骨的局部坐标下弯曲，再换回模型空间。
			var v := pos[k] / dims
			v.x *= side
			if tag == 5:
				var w := smoothstep(0.46, 1.34, -v.y)
				v += w * (Vector3(-0.26, 0.27, -0.32) if pose == "grip" else Vector3(0.24, 0.19, 0.31))
			else:
				var f: Array = fingers[tag - 1]
				var span := float(f[2]) - float(f[1])
				var t := clampf((-v.y - float(f[1])) / span, 0.0, 1.0)
				# 先还原自然垂手时的指弯。张手靠指根扇开，抓握按三节指骨依次向内扣。
				v.x += float(f[4]) * (0.18 * t + 0.96 * maxf(t - 0.41, 0.0) + 1.1 * maxf(t - 0.77, 0.0))
				if pose == "spread":
					v.z += t * float(f[0]) * 0.77
					v.y += t * absf(float(f[0])) * 0.105
				else:
					var angles := Vector3(0.68, 2.07, 3.25) + Vector3.ONE * (0.13 - 0.052 * tag)
					var portions := Vector3(minf(t, 0.445), clampf(t - 0.445, 0.0, 0.31), maxf(t - 0.755, 0.0))
					var a := lerpf(angles.x, angles.y, smoothstep(0.30, 0.59, t))
					a = lerpf(a, angles.z, smoothstep(0.61, 0.87, t))
					var xy := Vector2(v.x, 0).rotated(-a) - Vector2(0, f[1])
					for i in 3:
						xy += Vector2.DOWN.rotated(-angles[i]) * (-span * portions[i])
					v = Vector3(xy.x, xy.y, v.z - t * float(f[5]))
			v.x *= side
			pos[k] = scale * v
		var moved := arr.duplicate()
		moved[Mesh.ARRAY_VERTEX] = pos
		var bend := SurfaceTool.new()
		bend.create_from_arrays(moved)
		bend.generate_normals()
		var shape := []
		shape.resize(Mesh.ARRAY_MAX)
		shape[Mesh.ARRAY_VERTEX] = pos
		shape[Mesh.ARRAY_NORMAL] = bend.commit_to_arrays()[Mesh.ARRAY_NORMAL]
		shapes.append(shape)
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, shapes)
	return out


## 鞋底着地面 y=0，脚跟和前掌的支点跟 figure3d._foot_track 一致。底色和配色各并成一张网格。
## 每个截面是 [纵向位置（鞋长比例）, 半宽（fw 的倍数）, 鞋面高（fh 的倍数）, 鞋尖上翘量]。
static func shoe(fl: float, fw: float, fh: float, sole := false, boot := false) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.UP)
	var size := Vector3(fw, fh, fl)
	var profile := [
		[-0.30, 0.37, 0.73, 0.0], [-0.274, 0.69, 0.862, 0.0], [-0.192, 0.895, 0.889, 0.0],
		[-0.08, 0.955, 0.867, 0.0], [0.05, 0.937, 0.857, 0.0], [0.147, 0.946, 0.828, 0.0],
		[0.219, 0.968, 0.712, 0.0], [0.288, 1.005, 0.618, 0.0], [0.357, 1.036, 0.555, 0.0],
		[0.45, 1.04, 0.497, 0.0], [0.551, 0.987, 0.456, 0.01], [0.645, 0.827, 0.40, 0.035],
		[0.709, 0.525, 0.344, 0.071], [0.745, 0.18, 0.30, 0.082],
	]
	if boot:
		# 短靴的楦头比球鞋尖。前掌贴地，鞋腰拱起，后跟单独一道实心底。
		for row in profile:
			row[1] *= 1.0 - smoothstep(0.49, 0.76, row[0]) * 0.25
			row[3] += smoothstep(-0.08, 0.12, row[0]) * (1.0 - smoothstep(0.12, 0.42, row[0])) * 0.12
		if sole:
			_shoe_layer(st, size, profile, 0.0, 0.164, 1.04)
			_shoe_layer(st, size, profile, 0.167, 0.204, 1.06)
		else:
			_shoe_layer(st, size, profile, 0.142, -1.0, 1.0)
			loft_into(st, [
				[0.49, 0.92, 0.232, 0, -0.03],
				[0.73, 0.935, 0.23, 0, -0.03],
				[1.12, 0.95, 0.221, 0, -0.018],
				[1.29, 0.82, 0.181, 0, -0.018, 0.73],
			], 18, false, true, Transform3D(Basis.from_scale(size), Vector3.ZERO))
	elif sole:
		# 橡胶底，底边倒角；鞋腰两边的拼片往鞋襻下方收。
		_shoe_layer(st, size, profile, 0.0, 0.099, 1.063)
		_shoe_stripes(st, size, profile, 1.0)
		_shoe_stripes(st, size, profile, -1.0)
	else:
		# 浅色中底、鞋帮和包头。
		_shoe_layer(st, size, profile, 0.085, 0.206, 1.048)
		_shoe_layer(st, size, profile, 0.18, -1.0, 1.0)
	# 后跟滚边和鞋口里衬。
	var scale := Transform3D(Basis.from_scale(size), Vector3.ZERO)
	if sole and not boot:
		loft_into(st, [
			[0.711, 0.802, 0.206, 0, -0.065, 0.77],
			[0.903, 0.876, 0.225, 0, -0.058, 0.93],
			[0.969, 0.797, 0.21, 0, -0.061],
			[0.983, 0.721, 0.189, 0, -0.061],
			[0.944, 0.604, 0.161, 0, -0.061, 0.5],
		], 16, false, true, scale)
		# 鞋头压一道细边，后跟接一小段提环。
		var arc := PackedVector3Array()
		for i in [9, 10, 11, 12, 13, 13, 12, 11, 10, 9]:
			var p: Array = profile[i]
			var h := lerpf(0.18 + float(p[3]), float(p[2]), 0.44)
			arc.append(size * Vector3(p[1] * (0.99 if arc.size() < 5 else -0.99), h, minf(p[0], 0.738)))
		tube_into(st, arc, size.y * 0.012, 5)
		loft_into(st, [
			[0.35, 0.4, 0.025, 0, -0.274, 0.65],
			[0.80, 0.36, 0.032, 0, -0.268],
			[1.076, 0.29, 0.031, 0, -0.256],
			[1.091, 0.29, 0.026, 0, -0.243],
		], 8, false, true, scale)
	if not boot:
		# 鞋舌贴着鞋背走，四道鞋带交叉压在鞋舌上。
		var tongue: Array = []
		for i in range(5, 10):
			var p: Array = profile[i]
			var h := float(p[2]) + (0.051 if i == 5 else 0.016)
			if sole:
				tongue.append([p[0], 0.667 if i < 9 else 0.596, 0.082, 0.0, -h + 0.022, 0.85])
			elif i < 9:
				_shoe_laces(st, size, p, profile[i + 1], h)
		if sole:
			var xf := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3.ZERO)
			loft_into(st, tongue, 12, true, true, scale * xf)
	st.generate_normals()
	st.index()
	return st.commit()


## 交叉处一上一下，端点收到鞋舌里。
static func _shoe_laces(st: SurfaceTool, size: Vector3, p: Array, to: Array, h: float) -> void:
	for sg: float in [-1.0, 1.0]:
		var points := PackedVector3Array()
		for u: float in [-1.0, -0.85, -0.43, 0.0, 0.43, 0.85, 1.0]:
			var t := (u + 1.0) * 0.5
			var y := lerpf(h, float(to[2]) + 0.016, t) + 0.082 - 0.052 * u * u + 0.018 * sg
			if absf(u) == 1.0:
				y = lerpf(p[2], to[2], t) - 0.018
			points.append(size * Vector3(sg * u * 0.552, y, lerpf(p[0], to[0], t)))
		tube_into(st, points, size.y * 0.019, 5)


## 鞋沿 +Z 放样。鞋面拱起，鞋底侧面是带倒角的直边。
static func _shoe_layer(st: SurfaceTool, size: Vector3, profile: Array, y0: float, y1: float, width: float) -> void:
	var section := [
		[-0.92, 0.0], [0.92, 0.0], [1.0, 0.19], [1.0, 0.80], [0.93, 1.0], [-0.93, 1.0], [-1.0, 0.80], [-1.0, 0.19],
	] if y1 > 0.0 else [
		[-0.903, 0.0], [0.903, 0.0], [1.0, 0.24], [0.962, 0.527], [0.789, 0.757], [0.477, 0.93],
		[0.0, 1.0], [-0.477, 0.93], [-0.789, 0.757], [-0.962, 0.527], [-1.0, 0.24],
	]
	var prior := PackedVector3Array()
	for k in profile.size():
		var p: Array = profile[k]
		var row := PackedVector3Array()
		var lo := y0 + float(p[3])
		var hi := y1 + float(p[3]) if y1 > 0.0 else float(p[2])
		for point in section:
			row.append(size * Vector3(float(p[1]) * width * point[0], lerpf(lo, hi, point[1]), p[0]))
		if k > 0:
			for i in row.size():
				var j := (i + 1) % row.size()
				var c := 0.75 if i == 0 else 1.0
				st.set_color(Color(c, c, c))
				var u0 := float(i) / row.size()
				var u1 := float(i + 1) / row.size()
				var v0 := float(k - 1) / (profile.size() - 1)
				var v1 := float(k) / (profile.size() - 1)
				_quad(st, prior[i], prior[j], row[j], row[i], Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1))
		if k == 0 or k == profile.size() - 1:
			st.set_color(Color.WHITE)
			for i in range(1, row.size() - 1):
				st.set_uv(Vector2.ZERO)
				st.add_vertex(row[0])
				st.add_vertex(row[i if k == 0 else i + 1])
				st.add_vertex(row[i + 1 if k == 0 else i])
		prior = row


## 两条斜向拼片贴着鞋面转折。第一列是沿着鞋从后向前的截面序号和小数，一条色带占半个截面间距。
## 后两列和 _shoe_layer 鞋帮各个折角对齐，左右脚面分别沿自己的法线抬一点，走路时不闪。
static func _shoe_stripes(st: SurfaceTool, size: Vector3, profile: Array, side: float) -> void:
	st.set_color(Color.WHITE)
	for start in [3, 4]:
		var prev := PackedVector3Array()
		for corner in [[0.0, 0.92, 0.014], [0.82, 1.0, 0.24], [1.52, 0.962, 0.527], [1.84, 0.789, 0.757], [2.05, 0.475, 0.93]]:
			var pair := PackedVector3Array()
			for edge: float in [-0.257, 0.257]:
				var k := float(start) + float(corner[0]) + edge * side
				var i := floori(k)
				var u := k - float(i)
				var width := lerpf(profile[i][1], profile[i + 1][1], u)
				var h := lerpf(profile[i][2], profile[i + 1][2], u)
				var z := lerpf(profile[i][0], profile[i + 1][0], u)
				pair.append(size * Vector3((width * float(corner[1]) + 0.018) * side, lerpf(0.18, h, corner[2]) + 0.006, z))
			if not prev.is_empty():
				_quad(st, prev[1], prev[0], pair[0], pair[1], Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.DOWN)
			prev = pair


