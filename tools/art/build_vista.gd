extends SceneTree
## 远山：算好一整片山、山上的树、盘在山脊上的城墙，竖着切成一条条存起来（client/art3d/vista/<名字>.res，一个 MeshLibrary），游戏里直接读，手机上不用现算。
##   godot --headless --path client -s ../tools/art/build_vista.gd [-- --only=greatwall]
## 每片山写成几道山脊（一串 [x, z, 高]，米；镜头在 z = 10 朝 -z 看），中间是谷，谷底交给云海。
## 顶点颜色是给着色器的数（vista_land.gdshader）：r 树有多密，g 岩石几成，b 沟里暗几成，a 是山 1 / 城墙 0.5 / 树 0。

const PLACES := {
	"greatwall": {
		"x": [-150.0, 190.0], "z": [-3.2, -225.0], "cols": 150, "rows": 84, "floor": -17.0, "slope": 0.62, "rough": 1.0,
		"ridges": [
			# 左边那道带着城墙，从墙根下头钻出来，绕一个大弯往天边走；右边一道隔着云对着它
			[[-46, -20, -1.5], [-34, -34, 1.6], [-14, -44, 0.2], [-2, -58, 2.6], [-12, -76, 4.4], [-30, -90, 7.6], [-22, -110, 8.6], [2, -126, 9.4], [10, -146, 13.6], [-8, -166, 17.5]],
			[[92, -24, 2.0], [74, -40, 4.6], [56, -52, 3.0], [47, -68, 5.6], [55, -86, 8.8], [72, -102, 10.0], [66, -124, 13.4], [46, -142, 15.0], [54, -166, 19.5]],
			[[-90, -44, 6.0], [-108, -78, 11.0], [-96, -120, 13.0], [-126, -160, 19.0]],
			[[116, -60, 9.0], [136, -100, 14.0], [120, -150, 18.0]],
			[[26, -186, 17.0], [58, -204, 24.0], [96, -212, 20.0], [150, -216, 25.0]],
			[[-140, -196, 22.0], [-84, -206, 25.0], [-36, -210, 21.0], [12, -218, 24.0]],
			# 云里露个尖的小山头
			[[17, -72, -2.4], [23, -84, -1.0], [20, -98, -0.6]],
			[[29, -112, 1.2], [34, -130, 3.4]],
			[[12, -40, -6.6], [22, -52, -5.6]],
		],
		"walls": [0, 1], "wall_k": 0.62, "trees": 1100,
	},
	# 雪乡：村子躺在谷底，谷底往里慢慢抬（valley：从 z 多远开始抬、一米抬多少），两边的山往后收成一个口子
	"snowtown": {
		"x": [-130.0, 165.0], "z": [-11.0, -215.0], "cols": 140, "rows": 80, "floor": -3.0, "slope": 0.46, "rough": 0.62,
		"valley": [-11.0, 0.12],
		"ridges": [
			[[-34, -26, 5.5], [-26, -44, 9.0], [-14, -66, 11.5], [-20, -92, 15.0], [-4, -120, 16.0], [-14, -160, 23.0]],
			[[62, -24, 6.0], [52, -46, 9.5], [44, -68, 11.0], [54, -96, 16.0], [40, -126, 17.0], [56, -166, 25.0]],
			[[-80, -50, 13.0], [-92, -90, 20.0], [-80, -150, 26.0]], [[104, -56, 14.0], [112, -100, 21.0], [96, -156, 27.0]],
			[[-60, -200, 30.0], [-10, -206, 26.0], [22, -210, 32.0], [60, -206, 27.0], [110, -206, 33.0]],
		],
		"walls": [], "trees": 1500, "tree": "pine", "bare": [[-2.0, -46.0, 36.0]],
	},
	# 花堤：平平的一片，远处几道矮坡，坡上一团团的树跟着季节开花、变黄
	"blossom": {
		"x": [-150.0, 180.0], "z": [-13.0, -190.0], "cols": 110, "rows": 60, "floor": -3.0, "slope": 0.17, "round": 0.12, "rough": 0.22,
		"valley": [-26.0, 0.035],
		"ridges": [
			[[-120, -80, 7.0], [-60, -92, 9.5], [-14, -86, 5.0]], [[20, -92, 5.6], [70, -84, 9.0], [140, -96, 11.0]],
			[[-140, -140, 15.0], [-50, -150, 13.0], [10, -146, 17.0], [80, -152, 13.5], [170, -140, 18.0]],
		],
		"walls": [], "trees": 620, "bare": [[-10.0, -58.0, 60.0]],
	},
}
const TILE := 47.0      ## 一条多宽（米）：整片山是一件的话，镜头外的那大半也得交给显卡算
var fbm := FastNoiseLite.new()
var only := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="): only = a.trim_prefix("--only=")
	fbm.seed = 1368
	fbm.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	fbm.frequency = 0.028
	fbm.fractal_octaves = 5
	for id: String in PLACES:
		if only == "" or only == id:
			_bake(id, PLACES[id])
	quit()


## 离最近那道山脊多远，脊上那点多高
func _height(p: Dictionary, x: float, z: float) -> float:
	var best := -1e9
	var at := Vector2(x, z)
	for r: Array in p.ridges:
		for i in r.size() - 1:
			var a := Vector2(r[i][0], r[i][1])
			var b := Vector2(r[i + 1][0], r[i + 1][1])
			var t := clampf((at - a).dot(b - a) / (b - a).length_squared(), 0.0, 1.0)
			var d := at.distance_to(a.lerp(b, t))
			var top := lerpf(r[i][2], r[i + 1][2], t)
			# 近脊陡、远了缓：山是尖的，谷是圆的
			var e := minf(d, 60.0)
			best = maxf(best, top - p.slope * d * (1.0 + 4.0 / (d + 6.0)) + 0.0048 * float(p.get("round", 1.0)) * e * e)
	var far := clampf(-z / 160.0, 0.0, 1.0)
	var rib := 1.0 - absf(fbm.get_noise_2d(x * 1.6 + 40.0, z * 1.6))   # 一道道的山筋
	var h := maxf(best, p.floor)
	var off := clampf((_ridge_gap(p, at) - 1.6) / 6.0, 0.0, 1.0)            # 脊上留平：城墙要站得住
	var up := 0.0
	if p.has("valley"):   # 谷底：平着往里抬；山脚和它接圆
		up = maxf(p.valley[0] - z, 0.0) * float(p.valley[1])
		var k := clampf((h - up) / 5.0 + 0.5, 0.0, 1.0)
		h = lerpf(up, h, k) + 5.0 * k * (1.0 - k) * 0.5
		off *= k
	h += (fbm.get_noise_2d(x, z) * lerpf(3.4, 7.0, far) + (rib * rib - 0.55) * lerpf(2.6, 6.0, far)) * off * p.rough
	if p.has("valley"):
		h += fbm.get_noise_2d(x * 2.0, z * 2.0) * 0.5 * clampf((p.valley[0] - z) / 10.0, 0.0, 1.0)
	return maxf(h, p.floor)


func _ridge_gap(p: Dictionary, at: Vector2) -> float:
	var best := 1e9
	for r: Array in p.ridges:
		for i in r.size() - 1:
			best = minf(best, at.distance_to(Geometry2D.get_closest_point_to_segment(at, Vector2(r[i][0], r[i][1]), Vector2(r[i + 1][0], r[i + 1][1]))))
	return best


func _bake(id: String, p: Dictionary) -> void:
	var mesh := ArrayMesh.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = 7
	# 山：近处格子密、远处稀
	var pos := PackedVector3Array()
	var rows: int = p.rows
	var cols: int = p.cols
	for j in rows + 1:
		var v := float(j) / rows
		var z := lerpf(p.z[0], p.z[1], pow(v, 1.7))
		for i in cols + 1:
			var u := float(i) / cols * 2.0 - 1.0
			var x: float = lerpf(p.x[0], p.x[1], 0.5) + signf(u) * pow(absf(u), 1.35) * (p.x[1] - p.x[0]) * 0.5
			pos.append(Vector3(x, _height(p, x, z), z))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(0)
	for j in rows + 1:
		for i in cols + 1:
			var k := j * (cols + 1) + i
			var q := pos[k]
			var l := pos[k - 1] if i > 0 else q
			var r := pos[k + 1] if i < cols else q
			var n := pos[k - cols - 1] if j > 0 else q
			var f := pos[k + cols + 1] if j < rows else q
			var nor := (r - l).cross(n - f).normalized() if j > 0 or i > 0 else Vector3.UP
			if nor.y < 0.0:
				nor = -nor
			var dip := clampf(((l.y + r.y + n.y + f.y) * 0.25 - q.y) * 0.9, 0.0, 1.0)
			var steep := 1.0 - nor.y
			st.set_normal(nor)
			st.set_color(Color(clampf(1.15 - steep * 1.6, 0.0, 1.0), smoothstep(0.34, 0.58, steep), dip, 1.0))
			st.add_vertex(q)
	for j in rows:
		for i in cols:
			var k := j * (cols + 1) + i
			for t in [k, k + cols + 1, k + 1, k + 1, k + cols + 1, k + cols + 2]:
				st.add_index(t)
	mesh = st.commit(mesh)
	mesh.surface_set_name(0, "land")
	# 近处山坡上的树：一团团的冠，越近越大
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var made := 0
	var tries := 0
	while made < int(p.trees) and tries < 20000:
		tries += 1
		var z := -14.0 - pow(rng.randf(), 1.3) * 84.0
		var half := 20.0 - z * 0.75
		var x := rng.randf_range(15.0 - half, 15.0 + half)
		if _ridge_gap(p, Vector2(x, z)) < 1.9:
			continue
		var y := _height(p, x, z)
		if y < -6.5:
			continue
		var held := false
		for q: Array in p.get("bare", []):   # 村子、场院那块不长树：[左, 远, 右]
			held = held or (x > q[0] and x < q[2] and z > q[1])
		if held:
			continue
		var s := rng.randf_range(0.8, 1.6) * lerpf(1.0, 1.35, clampf(-z / 70.0, 0.0, 1.0))
		if str(p.get("tree", "")) == "pine":
			_pine(st, Vector3(x, y - 0.1, z), s * 0.85, rng)
		else:
			_blob(st, Vector3(x, y + s * 0.55, z), Vector3(s, s * rng.randf_range(0.9, 1.35), s), rng, rng.randf())
		made += 1
	st.commit(mesh)
	mesh.surface_set_name(1, "trees")
	if not (p.walls as Array).is_empty():
		st = SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for w: int in p.walls:
			_wall(st, p, p.ridges[w], p.wall_k)
		st.generate_normals()
		st.commit(mesh)
		mesh.surface_set_name(2, "wall")
	var path := "res://art3d/vista/%s.res" % id
	DirAccess.make_dir_recursive_absolute("res://art3d/vista")
	ResourceSaver.save(_tiles(mesh), path, ResourceSaver.FLAG_COMPRESS)
	var tris := 0
	for i in mesh.get_surface_count():
		tris += mesh.surface_get_array_index_len(i) / 3 if mesh.surface_get_array_index_len(i) > 0 else mesh.surface_get_array_len(i) / 3
	print("✓ %s：%d 面，%d 棵树，%d KB" % [id, tris, made, FileAccess.get_file_as_bytes(path).size() / 1024])


## 一团树冠：低面数的疙瘩球，法线往外撇，亮暗自己成团
func _blob(st: SurfaceTool, c: Vector3, r: Vector3, rng: RandomNumberGenerator, tone: float) -> void:
	var seg := 7
	var rings := [0.95, 0.35, -0.45]
	var tip := c + Vector3(0, r.y, 0)
	var pts: Array = []
	var turn := rng.randf() * TAU
	for h: float in rings:
		var row: Array = []
		var w := sqrt(maxf(1.0 - h * h * 0.8, 0.05))
		for i in seg:
			var a := turn + TAU * i / seg + h
			var k := w * rng.randf_range(0.82, 1.12)
			row.append(c + Vector3(cos(a) * r.x * k, h * r.y * 0.8, sin(a) * r.z * k))
		pts.append(row)
	var put := func(v: Vector3) -> void:
		st.set_normal(((v - c) / r + Vector3(0, 0.25, 0)).normalized())
		st.set_color(Color(tone, 0.0, clampf(0.55 - (v.y - c.y) / r.y * 0.6, 0.0, 1.0), 0.0))
		st.add_vertex(v)
	for i in seg:
		var n := (i + 1) % seg
		for v: Vector3 in [tip, pts[0][i], pts[0][n]]:
			put.call(v)
		for k in 2:
			for v: Vector3 in [pts[k][i], pts[k + 1][i], pts[k][n], pts[k][n], pts[k + 1][i], pts[k + 1][n]]:
				put.call(v)


## 一棵松：三层裙摆，一层比一层小，边上参差；朝上的面落得住雪
func _pine(st: SurfaceTool, at: Vector3, r: float, rng: RandomNumberGenerator) -> void:
	var tone := rng.randf()
	var tall := r * rng.randf_range(3.0, 4.2)
	for k in 3:
		var y0: float = tall * [0.10, 0.36, 0.62][k]
		var y1: float = tall * [0.56, 0.80, 1.0][k]
		var w: float = r * [1.0, 0.76, 0.5][k]
		var turn := rng.randf() * TAU
		var rim: Array = []
		for i in 8:
			var a := turn + TAU * i / 8.0
			rim.append(at + Vector3(cos(a) * w * (1.0 if i % 2 == 0 else 0.74), y0 + (0.0 if i % 2 == 0 else 0.10 * r), sin(a) * w * (1.0 if i % 2 == 0 else 0.74)))
		var tip := at + Vector3(0, y1, 0)
		for i in 8:
			var a: Vector3 = rim[i]
			var c: Vector3 = rim[(i + 1) % 8]
			for v: Vector3 in [tip, a, c]:
				var out := Vector3(v.x - at.x, 0, v.z - at.z).normalized() if v != tip else ((a + c) * 0.5 - at) * Vector3(1, 0, 1)
				st.set_normal((out.normalized() * 0.75 + Vector3.UP * 0.66).normalized())
				st.set_color(Color(tone, 0.0, 0.05 if v == tip else 0.5, 0.0))
				st.add_vertex(v)


## 盘在山脊上的城墙：一小段一小段的墙身，两边一个个垛子，拐弯和高处一座敌楼
func _wall(st: SurfaceTool, p: Dictionary, ridge: Array, g: float) -> void:
	var curve := Curve3D.new()
	for i in ridge.size():
		var a := Vector3(ridge[i][0], ridge[i][2], ridge[i][1])
		var prev: Array = ridge[maxi(i - 1, 0)]
		var next: Array = ridge[mini(i + 1, ridge.size() - 1)]
		var t := (Vector3(next[0], next[2], next[1]) - Vector3(prev[0], prev[2], prev[1])) / 6.0
		curve.add_point(a, -t, t)
	var len := curve.get_baked_length()
	var at := 0.0
	var wide := 1.7 * g
	var last := Vector3.INF
	while at < len:
		var q := curve.sample_baked(at)
		q.y = maxf(_height(p, q.x, q.z), q.y - 0.5) + 0.2
		var far := clampf(-q.z / 150.0, 0.0, 1.0)
		var step := lerpf(1.2, 2.6, far)
		if last.is_finite():
			var d := q - last
			var flat := Vector3(d.x, 0, d.z)
			var b := Basis(Vector3.UP, atan2(-d.z, d.x))
			var run := flat.length()
			var mid := (last + q) * 0.5
			var skew := d.y
			_box(st, mid + Vector3(0, -0.9, 0) * g, Vector3(run + 0.12, 3.4 * g, wide * 2.0), b, skew, 0.0)
			for s: float in [-1.0, 1.0]:
				_box(st, mid + b.z * s * (wide - 0.15 * g) + Vector3(0, 0.98, 0) * g, Vector3(run + 0.1, 0.45 * g, 0.32 * g), b, skew, 0.15)
				_box(st, mid + b.z * s * (wide - 0.15 * g) + Vector3(0, 1.45, 0) * g, Vector3(run * 0.52, 0.55 * g, 0.32 * g), b, skew * 0.52, 0.25)
		last = q
		at += step
	# 敌楼
	for i in range(1, ridge.size()):
		if i % 2 == 0 and i < ridge.size() - 1:   # 隔一个弯一座
			continue
		var c := curve.get_closest_point(Vector3(ridge[i][0], ridge[i][2], ridge[i][1]))
		c.y = maxf(_height(p, c.x, c.z), c.y - 0.4)
		var o := curve.get_closest_offset(c)
		var dir := curve.sample_baked(minf(o + 1.0, len)) - curve.sample_baked(maxf(o - 1.0, 0.0))
		var b := Basis(Vector3.UP, atan2(-dir.z, dir.x))
		var k := g * lerpf(1.0, 1.35, clampf(-c.z / 120.0, 0.0, 1.0))
		_box(st, c + Vector3(0, 1.0 * k, 0), Vector3(5.4, 6.4, 5.0) * k, b, 0.0, 0.05)
		_box(st, c + Vector3(0, 4.35 * k, 0), Vector3(5.8, 0.3, 5.4) * k, b, 0.0, 0.35)
		for x in 3:
			for s: float in [-1.0, 1.0]:
				_box(st, c + b * (Vector3((x - 1) * 1.5, 2.6, s * 2.5) * k), Vector3(0.62, 1.1, 0.12) * k, b, 0.0, 1.0)
		for x in 5:
			for s: float in [-1.0, 1.0]:
				_box(st, c + b * (Vector3((x - 2) * 1.25, 4.95, s * 2.5) * k), Vector3(0.7, 0.9, 0.32) * k, b, 0.0, 0.2)
				if x in [1, 2, 3]:
					_box(st, c + b * (Vector3(s * 2.72, 4.95, (x - 2) * 1.35) * k), Vector3(0.32, 0.9, 0.7) * k, b, 0.0, 0.2)


## 一个盒子；skew 是右头比左头高多少（顺着坡走）；tone 记进颜色：砖的深浅，1 是黑洞洞的箭窗
func _box(st: SurfaceTool, c: Vector3, size: Vector3, b: Basis, skew: float, tone: float) -> void:
	var h := size * 0.5
	var v: Array = []
	for i in 8:
		var sx := 1.0 if i & 1 else -1.0
		var q := Vector3(sx * h.x, (1.0 if i & 2 else -1.0) * h.y, (1.0 if i & 4 else -1.0) * h.z)
		v.append(c + b * q + Vector3(0, sx * skew * 0.5, 0))
	st.set_color(Color(tone, 0.0, 0.0, 0.5))
	st.set_smooth_group(-1)
	for f: Array in [[4, 6, 7, 5], [1, 3, 2, 0], [5, 7, 3, 1], [0, 2, 6, 4], [6, 2, 3, 7]]:
		for k: int in [f[0], f[1], f[2], f[0], f[2], f[3]]:
			st.add_vertex(v[k])


## 竖着切：一个三角归它中心所在的那一条。山、树、城墙是同一种料，一条里并成一件，重合的点并掉
static func _tiles(mesh: ArrayMesh) -> MeshLibrary:
	var cut := {}
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var n: PackedVector3Array = a[Mesh.ARRAY_NORMAL]
		var c: PackedColorArray = a[Mesh.ARRAY_COLOR]
		var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		for t in range(0, idx.size(), 3):
			var k := floori((v[idx[t]].x + v[idx[t + 1]].x + v[idx[t + 2]].x) / 3.0 / TILE)
			if not cut.has(k):
				var st := SurfaceTool.new()
				st.begin(Mesh.PRIMITIVE_TRIANGLES)
				cut[k] = st
			for i in 3:
				cut[k].set_normal(n[idx[t + i]])
				cut[k].set_color(c[idx[t + i]])
				cut[k].add_vertex(v[idx[t + i]])
	var lib := MeshLibrary.new()
	var keys := cut.keys()
	keys.sort()
	for k: int in keys:
		(cut[k] as SurfaceTool).index()
		lib.create_item(lib.get_item_list().size())
		lib.set_item_mesh(lib.get_item_list().size() - 1, (cut[k] as SurfaceTool).commit())
	return lib
