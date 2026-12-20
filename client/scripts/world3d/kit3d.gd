extends RefCounted
## 实时 3D 的网格工具：放样（人身子、胳膊腿、裙子、鞋）、头部截面与五官浮雕、发壳（头发）、管子（电线、树枝）。
## 都在代码里现搭，不带模型文件：改一个数，整个人、整条街一起变（同岁美术一向是程序化的，见 tools/art/README.md）。
## 单位是米；人朝 +Z（对着镜头），+Y 朝上。

const TAU_ := TAU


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


## 两头圆的一截（胳膊、腿）：从 0 往 -Y 长 len，上粗 r0、下细 r1，两头半个球收口。
## bulge 肌肉鼓多少、peak 鼓在哪（0 上头 … 1 下头）：大腿、上臂鼓在上三分之一，小腿肚鼓在上头，往手腕 / 脚踝收细。
## 两头的半球压暗一点（关节的窝）
static func limb(length: float, r0: float, r1: float, seg := 12, flat := 1.0, bulge := 0.06, peak := 0.5, end_shade := 0.86) -> ArrayMesh:
	var rings: Array = []
	var k := 4
	var p_lo := maxf(peak, 0.05)
	var p_hi := maxf(1.0 - peak, 0.05)
	for i in range(k, 0, -1):  # 上头半球：更圆润、柔和的关节暗窝过渡
		var f := float(i) / float(k)
		var a := PI / 2.0 * f
		rings.append([sin(a) * r0, cos(a) * r0, cos(a) * r0 * flat, 0.0, 0.0, lerpf(1.0, end_shade, f * f)])
	var steps := 8
	for i in steps + 1:
		var t := float(i) / float(steps)
		var r := lerpf(r0, r1, t)
		# 光滑肌肉弧度（两头斜率柔和接上半球，避免折管子感）
		var u := t / p_lo if t < peak else 1.0 - (t - peak) / p_hi
		var sb := sin(clampf(u, 0.0, 1.0) * PI * 0.5)
		r *= 1.0 + bulge * sb * sb
		rings.append([-t * length, r, r * flat, 0.0, 0.0, lerpf(1.0, lerpf(1.0, end_shade, 0.25), pow(maxf(0.0, 1.0 - sin(PI * t)), 2.2))])
	for i in range(1, k + 1):  # 下头半球
		var f := float(i) / float(k)
		var a := PI / 2.0 * f
		rings.append([-length - sin(a) * r1, cos(a) * r1, cos(a) * r1 * flat, 0.0, 0.0, lerpf(1.0, end_shade, f * f)])
	rings.reverse()
	return loft(rings, seg, false, false)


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


## 头发壳：贴着头的一层，按发际线收边，表面是光滑的（手办上漆那样），一缕一缕的起伏交给上面的发束。
## r 头的半径（椭球），hairline(phi) 给出每个方位（phi=0 正脸，±PI 后脑）头发往下盖到多远（弧度，从头顶量起）。
## lift 头发离头皮多厚；clump、strands 留着兼容（clump 0 就是光的）。
## 顶点色 = 发丝方向（从头顶往下）+ 从根到梢，UV.x = 方位（头发材质靠它画天使环、根深梢浅）
static func hair_shell(r: Vector3, hairline: Callable, lift := 0.08, clump := 0.0, strands := 9.0, seg := 40, rows := 14) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var grid: Array = []
	var tans: Array = []
	for i in seg + 1:
		var phi := -PI + TAU_ * float(i) / float(seg)
		var tmax: float = hairline.call(phi)
		var col := PackedVector3Array()
		var tcol := PackedVector3Array()
		for j in rows + 1:
			var t := float(j) / float(rows)
			var theta := t * tmax
			var bump := clump * sin(phi * strands + sin(theta * 3.0) * 0.8) * smoothstep(0.1, 0.7, t)
			# 发际线那一圈往里收（贴回头皮），头顶蓬一点、后脑勺鼓一点
			var tuck := 0.6 * smoothstep(0.8, 1.0, t)
			var k := 1.0 + lift * (1.0 - tuck) + bump * (1.0 - tuck)
			k += 0.035 * (1.0 - t) * (1.0 - t)
			k += 0.02 * (1.0 - smoothstep(-0.9, 0.6, cos(phi))) * sin(theta) * (1.0 - tuck)
			col.append(_sph(theta, phi, r * k))
			tcol.append(Vector3(cos(theta) * sin(phi) * r.x, -sin(theta) * r.y, cos(theta) * cos(phi) * r.z).normalized())
		grid.append(col)
		tans.append(tcol)
	for i in seg:
		for j in rows:
			var u0 := float(i) / seg
			var u1 := float(i + 1) / seg
			var v0 := float(j) / rows
			var v1 := float(j + 1) / rows
			var q := [[grid[i][j], tans[i][j], u0, v0], [grid[i + 1][j + 1], tans[i + 1][j + 1], u1, v1], [grid[i][j + 1], tans[i][j + 1], u0, v1],
				[grid[i][j], tans[i][j], u0, v0], [grid[i + 1][j], tans[i + 1][j], u1, v0], [grid[i + 1][j + 1], tans[i + 1][j + 1], u1, v1]]
			for e in q:
				# 法线按椭球解析算：头顶那个点（所有方位挤在一起）也不会出黑点
				var pv: Vector3 = e[0]
				st.set_normal(Vector3(pv.x / (r.x * r.x), pv.y / (r.y * r.y), pv.z / (r.z * r.z)).normalized())
				_hair_v(st, pv, e[1], e[3], e[2])
	st.index()
	return st.commit()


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


## 往一个 SurfaceTool 里加一个盒子（街景大量的方块：墙、窗框、货架、招牌），可带变换
static func box_into(st: SurfaceTool, size: Vector3, xf := Transform3D.IDENTITY, color := Color.WHITE) -> void:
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
		for idx in [0, 2, 1, 0, 3, 2]:
			st.set_color(color)
			st.set_normal(nrm)
			st.set_uv(Vector2(0, 0))
			st.add_vertex(p[idx])


## 往 SurfaceTool 里加一根竖着的圆柱（电线杆、桌腿、蒸笼）：底面中心 base，半径 r0（底）r1（顶）
static func cyl_into(st: SurfaceTool, base: Vector3, r0: float, r1: float, h: float, seg := 10, color := Color.WHITE, caps := true) -> void:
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
	for p in [a, b, c, a, c, d]:
		var v: Vector3 = p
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


## 每个五官的高程都独立于头围，年龄变化和贴在曲面上的五官一起移动。
static func _relief(x: float, y: float, mature: float, male: float, eye_y: float, nose_y: float, lip_y: float) -> float:
	# 鼻根在眼高处略向内，鼻梁用一条渐陡的弧线接到鼻尖。两边的鼻翼到嘴角只留微小高差。
	var bridge := clampf((eye_y + 0.046 - y) / (eye_y + 0.046 - nose_y), 0.0, 1.0)
	var tip := y - nose_y
	var width := 0.093 + 0.037 * (1.0 - bridge) - 0.009 * exp(-tip * tip * 270.0)
	var nose := (0.092 + 0.038 * mature + 0.016 * male) * bridge * bridge * (1.76 - 0.76 * bridge)
	nose *= exp(-x * x / (width * width)) * smoothstep(-0.085, 0.009, tip)
	nose += 0.008 * exp(-pow((x - 0.059) / 0.043, 2.0) - pow((tip + 0.041) / 0.034, 2.0))
	var philtrum := y - lip_y
	var mouth := (0.024 * exp(-pow((philtrum - 0.026) / 0.035, 2.0))
		+ 0.017 * exp(-pow((philtrum + 0.028) / 0.03, 2.0))
		- 0.023 * exp(-pow((philtrum + 0.085) / 0.051, 2.0))) * exp(-x * x * 37.0)
	# 眼眶外缘略后收，角膜位置向外鼓。颧弓撑起下眼睑，侧面能看到脸颊的转折。
	var orbit := exp(-pow((x - 0.35) / 0.24, 2.0))
	var lid := y - eye_y
	var socket := -0.052 * exp(-pow((lid - 0.017) / 0.159, 2.0)) + 0.037 * exp(-pow(lid / 0.102, 2.0))
	var cheek := exp(-pow((x - 0.42) / 0.24, 2.0) - pow((lid + 0.205) / 0.166, 2.0))
	return nose + mouth + socket * orbit + (0.034 - male * 0.016) * cheek


static func anime_head(r: Vector3, mature: float, girl: bool, landmarks: Vector3, detail: bool, senior: bool) -> ArrayMesh:
	var male := 0.0 if girl else mature
	var seg := 88 if detail else 52
	var steps := 3 if detail else 2
	var rings := (PROFILE.size() - 1) * steps
	var verts := PackedVector3Array()
	var nrms := PackedVector3Array()
	var idx := PackedInt32Array()
	for j in rings + 1:
		var k := mini(floori(float(j) / steps), PROFILE.size() - 2)
		var a: Vector4 = PROFILE[k]
		var p := a.cubic_interpolate(PROFILE[k + 1], PROFILE[maxi(0, k - 1)], PROFILE[mini(PROFILE.size() - 1, k + 2)], float(j) / steps - k)
		# 小孩颊肉饱满，青的下颌转角更低，梅的下半脸稍短。
		var jaw := smoothstep(0.07, 0.87, -p.x)
		var y := p.x * (1.0 + jaw * (0.038 * male + 0.014 - 0.086 * (1.0 - mature)))
		var w := p.y * (1.0 + jaw * (0.026 * male - 0.038 + 0.107 * (1.0 - mature)))
		if senior:
			w *= 1.0 + 0.09 * smoothstep(0.37, 0.87, -y)
		var center := (p.z + p.w) * 0.5
		var flat := smoothstep(-0.86, -0.39, y) * (1.0 - smoothstep(0.15, 0.63, y))
		for i in seg:
			# 正中间距更密，鼻梁和唇峰不必跟着后脑的经线分辨率走。
			var t := TAU * float(i) / seg
			var phi := t - 0.58 * sin(t)
			var c := cos(phi)
			var x := w * sin(phi) * r.x / r.y
			var z := center + (p.z - center if c > 0.0 else center - p.w) * c
			if c > 0.0 and j > 0 and j < rings:
				z += (1.0 - c) * c * 0.29 * flat
				z += _relief(absf(x), y, mature, male, landmarks.x, landmarks.y, landmarks.z) * smoothstep(0.1, 0.68, c) * smoothstep(-0.971, -0.81, p.x)
			verts.append(Vector3(x, y, z) * r.y)
	nrms.resize(verts.size())
	for j in rings + 1:
		for i in seg:
			var n := j * seg + i
			var nx := j * seg + (i + 1) % seg
			if j == 0 or j == rings:
				nrms[n] = Vector3.UP if j == 0 else Vector3.DOWN
			else:
				var dy := verts[n + seg] - verts[n - seg]
				var dx := verts[nx] - verts[j * seg + (i + seg - 1) % seg]
				nrms[n] = dy.cross(dx).normalized()
			if j > 0 and j < rings:
				idx.append_array([n, nx, nx + seg])
			if j < rings - 1:
				idx.append_array([n, nx + seg, n + seg])
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = nrms
	arr[Mesh.ARRAY_INDEX] = idx
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return out


## 耳廓按耳轮、耳舟、对耳轮、耳甲腔的顺序内收。两侧共用一张带明暗的网格。
static func ears(r: Vector3) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rings := [
		[0.02,-0.102,0.71], [0.86,-0.064,0.8], [1.0,-0.012,0.91],
		[0.93,0.018,1.0], [0.80,0.024,1.0], [0.68,-0.003,0.68],
		[0.51,0.011,0.87], [0.36,-0.008,0.72], [0.01,-0.026,0.57],
	]
	const SEG := 24
	for side: float in [-1.0, 1.0]:
		var last := PackedVector3Array()
		for j in rings.size():
			var row := PackedVector3Array()
			var level: Array = rings[j]
			for i in SEG:
				var a := side * TAU * i / SEG
				var u: float = sin(a) * level[0] * 0.129 * (1.0 + 0.215 * cos(a))
				var h: float = cos(a) * level[0] * 0.183
				var ridge := exp(-pow((h - 0.023 - 0.3 * u) / 0.038, 2.0)) * smoothstep(-0.09, 0.02, -u)
				var outer: float = r.x / r.y * 0.98 + h * 0.21 + u * 0.52 + level[1] * 0.83 + 0.022 * ridge
				var forward: float = 0.05 - u * 0.92 + level[1] * 0.55 - h * 0.305 + 0.018 * ridge
				row.append(Vector3(side * outer, h - 0.235, forward) * r.y)
			if j > 0:
				for i in SEG:
					var k := (i + 1) % SEG
					for pair in [[last[i], j-1], [row[i], j], [row[k], j], [last[i], j-1], [row[k], j], [last[k], j-1]]:
						var v: float = rings[pair[1]][2]
						st.set_color(Color(v, v, v))
						st.add_vertex(pair[0])
			last = row
	st.index()
	st.generate_normals()
	return st.commit()


## 青的金属半方框。镜腿从铰链绕过鬓发，延伸到耳轮上缘。
static func spectacles(hr: float, eye_y: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		var rim := PackedVector3Array()
		for i in 41:
			var a := TAU * i / 40.0
			var u := signf(sin(a)) * pow(absf(sin(a)), 0.67)
			var v := signf(cos(a)) * pow(absf(cos(a)), 0.73)
			rim.append(Vector3(side * (0.354 + 0.272 * u), eye_y + 0.001 + 0.162 * v + 0.009 * u, 0.914 - 0.062 * u) * hr)
		tube_into(st, rim, 0.0105 * hr, 6)
		tube_into(st, PackedVector3Array([
			Vector3(0.622 * side, eye_y + 0.033, 0.853) * hr,
			Vector3(0.678 * side, eye_y + 0.037, 0.846) * hr,
			Vector3(0.812 * side, -0.089, 0.367) * hr,
			Vector3(0.855 * side, -0.067, 0.023) * hr,
			Vector3(0.85 * side, -0.19, -0.087) * hr]), hr * 0.0145, 6)
	var bridge := PackedVector3Array()
	for i in 13:
		var x := i / 6.0 - 1.0
		bridge.append(Vector3(0.087 * x, eye_y + 0.027 - 0.029 * x * x, 0.989 - 0.015 * x * x) * hr)
	tube_into(st, bridge, hr * 0.011, 6)
	st.index()
	return st.commit()


## 一缕头发：沿 path 走的扁管子。截面上面鼓、底下平（像手办雕出来的一片），宽的一边横着贴头皮，鼓的一边朝 outs（往外）；
## 根上略窄、三分之一处最宽、到发梢收成尖。几缕可以加进同一个 SurfaceTool 并成一张网格。
## 顶点色带发丝方向和根→梢（头发材质画天使环用），UV.x 是这一缕的编号（sid < 0 就按位置随机一个）
static func lock_into(st: SurfaceTool, path: PackedVector3Array, outs: PackedVector3Array, w0: float, t0: float, seg := 8, tip := 0.0, sid := -1.0, wide := 0.3) -> void:
	var n := path.size()
	if sid < 0.0:
		sid = fposmod(sin(path[0].dot(Vector3(12.9898, 78.233, 37.719)) * 91.7) * 43758.5453, 1.0)
	var rings: Array = []
	var tans: Array = []
	var u := PackedFloat32Array()
	for i in seg:
		u.append(cos(TAU_ * float(i) / float(seg)))
	for k in n:
		var tg: Vector3 = (path[mini(k + 1, n - 1)] - path[maxi(k - 1, 0)]).normalized()
		var o: Vector3 = outs[k] - tg * outs[k].dot(tg)
		if o.length() < 1e-5:
			o = Vector3.UP.cross(tg)
		o = o.normalized()
		var side := tg.cross(o).normalized()
		var t := float(k) / float(n - 1)
		# wide：最宽的地方在哪（0.3 = 三分之一处；长发往后挪，宽着垂下来再收尖）
		var f := lerpf(0.72, 1.0, t / wide) if t < wide else pow(maxf(0.0, 1.0 - (t - wide) / (1.0 - wide)), 0.85)
		f = maxf(f, tip * (1.0 - pow(t, 6.0) * 0.3))  # tip > 0：齐的发梢（剪平的刘海）
		var row := PackedVector3Array()
		for i in seg:
			var a := TAU_ * float(i) / float(seg)
			var sa := sin(a)
			var th := sa if sa > 0.0 else sa * 0.45
			row.append(path[k] + side * u[i] * w0 * f + o * th * t0 * maxf(f, 0.0))
		rings.append(row)
		tans.append(tg)
	for k in n - 1:
		var t0k := float(k) / float(n - 1)
		var t1k := float(k + 1) / float(n - 1)
		for i in seg:
			var i2 := (i + 1) % seg
			_hair_v(st, rings[k][i2], tans[k], t0k, sid, u[i2])
			_hair_v(st, rings[k + 1][i], tans[k + 1], t1k, sid, u[i])
			_hair_v(st, rings[k][i], tans[k], t0k, sid, u[i])
			_hair_v(st, rings[k][i2], tans[k], t0k, sid, u[i2])
			_hair_v(st, rings[k + 1][i2], tans[k + 1], t1k, sid, u[i2])
			_hair_v(st, rings[k + 1][i], tans[k + 1], t1k, sid, u[i])


## 头发的一个顶点：顶点色 = 发丝方向（×0.5+0.5）+ 根→梢，UV.x = 哪一缕
static func _hair_v(st: SurfaceTool, p: Vector3, tg: Vector3, t: float, sid: float, across := 0.0) -> void:
	st.set_color(Color(tg.x * 0.5 + 0.5, tg.y * 0.5 + 0.5, tg.z * 0.5 + 0.5, clampf(t, 0.0, 0.995)))
	st.set_uv(Vector2(sid, across))
	st.add_vertex(p)


## 发髻：一团（椭球芯）外面绕几缕，从贴头那圈往外拧到顶上，像盘起来的。
## at 发髻中心，out 往外的方向，rad 半径；加进 st（和别的发束并成一张网格）
static func bun_into(st: SurfaceTool, at: Vector3, out: Vector3, rad: Vector3, n := 7) -> void:
	var d := out.normalized()
	var u := d.cross(Vector3.UP)
	if u.length() < 1e-4:
		u = Vector3.RIGHT
	u = u.normalized()
	var v := d.cross(u).normalized()
	# 芯：一个椭球（方向顺着绕的那圈）
	var R := 10
	var S := 14
	for jj in R:
		for ii in S:
			var q := []
			for e in [[jj, ii], [jj + 1, ii + 1], [jj + 1, ii], [jj, ii], [jj, ii + 1], [jj + 1, ii + 1]]:
				var th := PI * float(e[0]) / float(R)
				var ph := TAU_ * float(e[1]) / float(S)
				var p := at + (u * cos(ph) * sin(th) * rad.x + v * sin(ph) * sin(th) * rad.y + d * cos(th) * rad.z) * 0.92
				var tg := (-u * sin(ph) + v * cos(ph)).normalized()
				q.append([p, tg])
			for e in q:
				_hair_v(st, e[0], e[1], 0.55, 0.37)
	# 外面拧着的几缕
	for k in n:
		var a0 := TAU_ * float(k) / float(n)
		var path := PackedVector3Array()
		var outs := PackedVector3Array()
		for i in 9:
			var t := float(i) / 8.0
			var th := lerpf(PI * 0.62, 0.12, t)
			var ph := a0 + t * 1.6
			var dir := u * cos(ph) * sin(th) + v * sin(ph) * sin(th) + d * cos(th)
			var p := at + Vector3(dir.x * rad.x, dir.y * rad.y, dir.z * rad.z).length() * dir * 1.02
			path.append(p)
			outs.append(dir)
		lock_into(st, path, outs, rad.x * 0.42, rad.x * 0.2, 6, 0.0, fposmod(float(k) * 0.137 + 0.21, 1.0))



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


## 靴带外侧的金属环扣。四段包边与横穿的扣舌在一个批次里。
static func shoe_buckle(width: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for side: float in [-1.0, 1.0]:
		box_into(st, width * Vector3(0.074, 0.064, 0.64), Transform3D(Basis.IDENTITY, Vector3(0, width * side * 0.18, 0)))
		box_into(st, width * Vector3(0.074, 0.32, 0.062), Transform3D(Basis.IDENTITY, Vector3(0, 0, width * side * 0.29)))
	box_into(st, width * Vector3(0.08, 0.052, 0.36), Transform3D(Basis.IDENTITY, width * Vector3(0.02, 0, 0.13)))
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


## 裙子：腰往下撑开，裙摆按 pleats 个褶起伏（越往下褶越深），裙摆里面一圈压暗（裙子里的影）
## push > 0：再带两个 blend shape（0「前」1「后」）：裙子前半边 / 后半边往前 / 往后荡出去 push 米（膝盖往下最多、腰上不动），
## 走路时腿顶到哪、figure3d 就把权重推到哪：只鼓被膝盖、小腿顶着的那一块，不用把整条裙子撑成灯笼
static func skirt(waist_y: float, length: float, waist: Vector2, hem: Vector2, pleats := 14, depth := 0.12, seg := 56, push := 0.0) -> ArrayMesh:
	var rings: Array = []
	var steps := 10
	for i in steps + 1:
		var t := float(i) / float(steps)
		var r := skirt_ring(t, waist, hem)
		rings.append([waist_y - t * length, r.x, r.y, 0.0, 0.0, lerpf(1.0, 0.94, t), depth * smoothstep(0.0, 0.6, t)])
	# 裙摆往里折一点（布有厚度）
	rings.append([waist_y - length - 0.004, hem.x * 0.97, hem.y * 0.97, 0.0, 0.0, 0.75, depth])
	rings.reverse()
	var mesh := loft(rings, seg, false, false, pleats)
	if push <= 0.0:
		return mesh
	var arr := mesh.surface_get_arrays(0)
	var base: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var shapes: Array = []
	for sgn in [1.0, -1.0]:
		var pos := PackedVector3Array()
		pos.resize(base.size())
		for k in base.size():
			var v := base[k]
			var u := clampf((waist_y - v.y) / length, 0.0, 1.0)
			var c := v.z / maxf(Vector2(v.x, v.z).length(), 1e-5)
			pos[k] = v + Vector3(0.0, 0.0, sgn * push * skirt_push(u, sgn * c))
		# 荡出去以后的法线照样按位置平滑。存的是整张网格荡到头的样子（位置、法线都是绝对的）：
		# 相对模式下法线的差值会被当成单位向量压缩，混出来的法线是歪的（裙子上一道道发亮）
		var moved := arr.duplicate()
		moved[Mesh.ARRAY_VERTEX] = pos
		var st := SurfaceTool.new()
		st.create_from_arrays(moved)
		st.generate_normals()
		var bs := []
		bs.resize(Mesh.ARRAY_MAX)
		bs[Mesh.ARRAY_VERTEX] = pos
		bs[Mesh.ARRAY_NORMAL] = st.commit_to_arrays()[Mesh.ARRAY_NORMAL]
		shapes.append(bs)
	var out := ArrayMesh.new()
	out.blend_shape_mode = Mesh.BLEND_SHAPE_MODE_NORMALIZED
	out.add_blend_shape("front")
	out.add_blend_shape("back")
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr, shapes)
	return out


## 裙子在 t（0 腰 … 1 裙摆）那一圈的半径（横、前后）：上头贴腰、过了胯往下撑开
static func skirt_ring(t: float, waist: Vector2, hem: Vector2) -> Vector2:
	return waist.lerp(hem, 1.0 - pow(1.0 - t, 2.2))


## 裙子被腿顶出去多少（push 的几分之几）：u 0 腰 … 1 裙摆：胯以上不动，从胯到膝盖那么高斜着出去，再往下顺着垂（像布搭在膝盖上）；
## c 这一点朝推的方向的 cos（1 正对着 … 0 侧面 … -1 背面）：前半边一大片一起荡，侧面带一点，背面不动
static func skirt_push(u: float, c: float) -> float:
	return smoothstep(0.12, 0.72, u) * smoothstep(-0.3, 1.0, c)
