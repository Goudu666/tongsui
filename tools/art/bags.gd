extends SceneTree
## 身上挎的东西：东西的样子在这儿搭，带子照每一身衣服的面走一遍，烘成 client/art3d/props/bags.res，游戏里直接挂（bags3d.gd）。
##   godot --headless --path client -s ../tools/art/bags.gd [-- --only=qing_young]
## 带子怎么贴身：拿衣服躯干那几块面搭一张射线网，从外往里照，照到哪儿带子就搭在哪儿，再绷成凸的（带子是拉直的，不会陷进腰窝）。
## 带子每一点的骨头权重抄最近那块布的，弯腰、转身时跟着布走。换了衣服、添了季节要重跑一遍，unit_bags 会拦。

const Figure := preload("res://scripts/world3d/figure3d.gd")
const Bags := preload("res://scripts/world3d/bags3d.gd")
const Build := preload("res://scripts/world3d/build3d.gd")
const OUT := "res://art3d/props/bags.res"
const ROUND := ["bottle", "tube"]      ## 圆筒省面省狠了就成了八棱的，统共才几百面，只留看不出棱的那几级
const ARMS := ["sh_", "sb_", "el_", "eb_", "tw_", "hand_", "thumb", "index", "middle", "ring", "pinky"]

var v := PackedVector3Array()
var nn := PackedVector3Array()
var uv := PackedVector2Array()
var uv2 := PackedVector2Array()
var idx := PackedInt32Array()


func _initialize() -> void:
	Build.plain = true
	var only := ""
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	var got: Dictionary = {"body": {}, "wear": {}}
	if only != "" and ResourceLoader.exists(OUT):
		got = (load(OUT) as Resource).get_meta("bags")
	for who: String in Bags.OF:
		if only != "" and who != only:
			continue
		var kind: String = Bags.OF[who]
		_clear()
		call("_" + kind)
		if kind in ["guitar", "stool"]:      # 背着的时候本地 +Z 冲着后心，正面得转半圈，不然兜和布贴全压在背上
			for i in v.size():
				v[i] *= Vector3(-1, 1, -1)
				nn[i] *= Vector3(-1, 1, -1)
		got.body[kind] = thinner(_mesh(), 0.003 if kind in ROUND else 0.02)
		for season: String in _seasons(who):
			var f: Node3D = Figure.new()
			root.add_child(f)
			f.build(who.get_slice("_", 0), who.get_slice("_", 1), {"season": season})
			f.set_process(false)
			if not f.wearing in Bags.OWN:
				got.wear[f.wearing] = _fit(f, kind)
			f.free()
		print("✓ %s %s：%d 个点，%d 身衣服" % [who, kind, (got.body[kind] as ArrayMesh).surface_get_array_len(0), _seasons(who).size()])
	var r := Resource.new()
	r.set_meta("bags", got)
	ResourceSaver.save(r, OUT, ResourceSaver.FLAG_COMPRESS)
	print("✓ %s %d KB" % [OUT, FileAccess.get_file_as_bytes(OUT).size() / 1024])
	quit()


## 配上省面的几级（琴盒五千多面，台上只有巴掌大）。轮廓挪过 coarse（米）的不要，太粗
static func thinner(m: ArrayMesh, coarse := 0.02) -> ArrayMesh:
	var im := ImporterMesh.from_mesh(m)
	im.generate_lods(60.0, 25.0, [])
	var lods := {}
	for i in im.get_surface_lod_count(0):
		if im.get_surface_lod_size(0, i) < coarse:
			lods[im.get_surface_lod_size(0, i)] = im.get_surface_lod_indices(0, i)
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, m.surface_get_arrays(0), [], lods)
	return out


## 这个人有哪几身衣服
static func _seasons(who: String) -> Array:
	var list := [""]
	for n in DirAccess.get_files_at("res://art3d/humans"):
		if n.begins_with(who + "_") and n.ends_with("_wear.glb.import"):
			list.append(n.trim_prefix(who + "_").trim_suffix("_wear.glb.import"))
	return list


# ======================================================================
# 带子
# ======================================================================

func _fit(f: Node3D, kind: String) -> Dictionary:
	var mi: MeshInstance3D = f._worn.cloth[0]
	var a := mi.mesh.surface_get_arrays(0)
	var pts: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
	var bones: PackedInt32Array = a[Mesh.ARRAY_BONES]
	var ws: PackedFloat32Array = a[Mesh.ARRAY_WEIGHTS]
	var arm := {}
	var leg := {}
	var at := {}
	for i in mi.skin.get_bind_count():
		var n := str(mi.skin.get_bind_name(i))
		at[n] = i
		arm[i] = ARMS.any(func(s: String) -> bool: return n.begins_with(s))
		leg[i] = n.begins_with("kn_") or n.begins_with("an_") or n.begins_with("ft_") or n.begins_with("kb_")
	var torso := PackedByteArray()
	torso.resize(pts.size())
	for i in pts.size():
		var best := i * 4
		for k in 4:
			if ws[i * 4 + k] > ws[best]:
				best = i * 4 + k
		var up := str(mi.skin.get_bind_name(bones[best]))
		# 肩头那一圈布归大臂管，带子却正搭在那儿：靠里的留下，垂着的胳膊不要
		var cap := (up.begins_with("sh_") or up.begins_with("sb_")) and absf(pts[i].x) < float(f._spec.sh_half) * 0.86 and pts[i].y > float(f._spec.shoulder_y) - 0.09
		torso[i] = int(up != "head" and (cap or not arm[bones[best]] and not leg[bones[best]]))      # 帽子归头管：算进去，提手会从草帽顶上绕过去
	var faces := PackedVector3Array()
	var tri: PackedInt32Array = a[Mesh.ARRAY_INDEX]
	for t in range(0, tri.size(), 3):
		if torso[tri[t]] and torso[tri[t + 1]] and torso[tri[t + 2]]:
			faces.append_array([pts[tri[t]], pts[tri[t + 1]], pts[tri[t + 2]]])
	var net := TriangleMesh.new()
	net.create_from_faces(faces)
	var way: Dictionary = Bags.WAY[kind]
	var s: Dictionary = f._spec
	var k: float = float(s.height) * float(way.get("k", 1.0)) / 1.72
	var bone: int = at[way.bone]
	var side: float = way.side
	var xf := Transform3D.IDENTITY
	if way.has("back"):
		# 背在背后：斜着，中心在后心，往后退到哪一处都不压进背里
		var tilt: float = way.back
		var c := Vector3(float(way.x) * side, float(s.shoulder_y) + float(way.y) * k, 0.0)
		var axis := Vector3(sin(tilt) * side, cos(tilt), 0)
		var across := Vector3(axis.y, -axis.x, 0)
		var far := 0.0
		for u in range(-12, 13):
			for w in [-1.0, 0.0, 1.0]:
				var q: Vector3 = c + axis * (u / 12.0) * float(way.half) * k + across * w * float(way.wide) * k
				var hit := net.intersect_ray(Vector3(q.x, q.y, -0.8), Vector3.BACK)
				if not hit.is_empty() and (hit.position as Vector3).z < 0.0:
					far = minf(far, (hit.position as Vector3).z)
		xf = Transform3D(Basis(across, axis, Vector3.BACK).orthonormalized().scaled(Vector3.ONE * k), Vector3(c.x, c.y, far - float(way.thick) * k))
	else:
		# 挎在胯边：贴着身子，正面朝外
		var y: float = float(s.hip_y) + float(way.y) * k
		var az: float = way.az
		var out := Vector3(sin(az) * side, 0, cos(az))
		var far := 0.0
		for dy in [-0.08, -0.03, 0.03, 0.08]:
			for da in [-0.35, 0.0, 0.35]:
				var d := Vector3(sin(az + da) * side, 0, cos(az + da))
				var hit := net.intersect_ray(Vector3(0, y + dy * k, 0) + d * 0.8, -d)
				if not hit.is_empty():
					far = maxf(far, (hit.position as Vector3).dot(out))
		xf = Transform3D(Basis(Vector3.UP.cross(out), Vector3.UP, out).scaled(Vector3.ONE * k), Vector3(0, y, 0) + out * (far + float(way.thick) * k))
	_clear()
	if way.has("handle"):
		_handles(net, s, way, xf, k)
	else:
		_cross(net, s, way, xf, k, 0.017 if "winter" in str(f.wearing) else 0.010)     # 冬天的衣服一棱一棱的，动起来会顶出来
	return {"at": xf, "strap": _skin_mesh(pts, bones, ws, torso, bone, way), "bind": mi.skin.get_bind_pose(bone)}


## 斜挎的带子：一个斜着的平面切过躯干，切出来的一圈绷成凸的
func _cross(net: TriangleMesh, s: Dictionary, way: Dictionary, xf: Transform3D, k: float, lift: float) -> void:
	var over: float = -float(way.side) if not way.has("back") else float(way.side)      # 哪边肩
	var top := Vector3(over * float(s.sh_half) * 0.56, float(s.shoulder_y), 0)
	var low := Vector3(-over * float(s.hip_half) * 1.05, float(s.hip_y) + 0.02 * k, 0)
	var u := (top - low).normalized()
	var n := u.cross(Vector3.BACK).normalized()
	var mid := (top + low) * 0.5
	var rows: Array = []
	var half: float = float(way.get("band", 0.036)) * 0.5 * k
	for e: float in [-1.0, 1.0]:
		var flat := PackedVector2Array()
		for i in 96:
			var t := TAU * i / 96.0
			var d := u * cos(t) + Vector3.BACK * sin(t)
			var hit := net.intersect_ray(mid + n * e * half + d * 1.2, -d)
			if not hit.is_empty():
				var q: Vector3 = (hit.position as Vector3) - mid
				if q.dot(d) > 0.03:
					flat.append(Vector2(q.dot(u), q.z))
		var hull := Geometry2D.convex_hull(flat)
		var grown := Geometry2D.offset_polygon(hull, lift, Geometry2D.JOIN_ROUND)[0]
		rows.append(_even(grown, mid + n * e * half, u, way.has("back")))
	var line: Array = []
	for i in (rows[0] as PackedVector3Array).size():
		line.append([rows[0][i], rows[1][i]])
	if way.has("back"):
		# 前头一道，两头收到背后那件东西上
		var hi: Vector3 = xf * (way.tie[0] as Vector3)
		var lo: Vector3 = xf * (way.tie[1] as Vector3)
		var o := Vector3(top.x * 0.55, float(s.shoulder_y) - 0.13 * k, 0)
		_reach(net, o, line, hi, true, lift)
		_reach(net, Vector3(0, low.y, 0), line, lo, false, lift)
		line = _ease(line)
	_ribbon(line, 3, 0.0025, not way.has("back"))


## 一圈折线匀成等长的点，从肩膀正上头起步，朝身前走；half 只要身前那半圈
static func _even(ring: PackedVector2Array, o: Vector3, u: Vector3, half: bool) -> PackedVector3Array:
	var out := PackedVector3Array()
	var N := 56
	for i in (N / 2 + 1 if half else N):
		var t := TAU * i / N
		var d := Vector2(cos(t), sin(t))
		var best := 0.0
		for k in ring.size():
			var a := ring[k]
			var b := ring[(k + 1) % ring.size()]
			var hit: Variant = Geometry2D.segment_intersects_segment(Vector2.ZERO, d * 3.0, a, b)
			if hit != null:
				best = maxf(best, (hit as Vector2).length())
		out.append(o + u * d.x * best + Vector3.BACK * d.y * best)
	return out


## 三截接起来的带子抻顺：宽窄的朝向一点一点拧过去，不在肩头折出一个尖角。中线只抻一点点，不然又陷进布里
static func _ease(line: Array) -> Array:
	var mid := PackedVector3Array()
	var arm := PackedVector3Array()
	var wide := PackedFloat32Array()
	for q: Array in line:
		mid.append((q[0] + q[1]) * 0.5)
		arm.append(((q[1] - q[0]) as Vector3).normalized())
		wide.append((q[1] - q[0]).length() * 0.5)
	# 先匀成等长的点：接头那儿三五个点挤在一起，走向算出来是乱的
	var at := PackedFloat32Array([0.0])
	for i in range(1, mid.size()):
		at.append(at[-1] + mid[i].distance_to(mid[i - 1]))
	var N := line.size()
	var m2 := PackedVector3Array()
	var a2 := PackedVector3Array()
	var w2 := PackedFloat32Array()
	var j := 0
	for i in N:
		var want := at[-1] * i / float(N - 1)
		while j < N - 2 and at[j + 1] < want:
			j += 1
		var f := clampf((want - at[j]) / maxf(at[j + 1] - at[j], 1e-5), 0.0, 1.0)
		m2.append(mid[j].lerp(mid[j + 1], f))
		a2.append(arm[j].lerp(arm[j + 1], f).normalized())
		w2.append(lerpf(wide[j], wide[j + 1], f))
	for pass_ in 8:
		var was := a2.duplicate()
		var old := m2.duplicate()
		for i in range(1, N - 1):
			a2[i] = (was[i - 1] + was[i] * 1.2 + was[i + 1]).normalized()
			if pass_ < 3:
				m2[i] = old[i].lerp((old[i - 1] + old[i + 1]) * 0.5, 0.5)
	var out: Array = []
	for i in N:
		var go := (m2[mini(i + 1, N - 1)] - m2[maxi(i - 1, 0)]).normalized()
		var s := (a2[i] - go * a2[i].dot(go)).normalized() * w2[i]
		out.append([m2[i] - s, m2[i] + s])
	return out


## 带子的一头收到包上：贴着布绕过去，不从肩膀里穿
static func _reach(net: TriangleMesh, o: Vector3, line: Array, to: Vector3, first: bool, lift: float) -> void:
	var from: Array = line[0] if first else line[-1]
	var c: Vector3 = (from[0] + from[1]) * 0.5
	var w: Vector3 = (from[1] - from[0]) * 0.5
	var wide := w.length()
	const N := 12
	# 拉直的一根绳：先走直线，压进身子里的顶到布外头，再抻两遍匀
	var path := PackedVector3Array()
	for i in N + 1:
		path.append(c.lerp(to, i / float(N)))
	for pass_ in 3:
		for i in range(1, N):
			if pass_ > 0:
				path[i] = path[i].lerp((path[i - 1] + path[i + 1]) * 0.5, 0.6)
			var arm := path[i] - o
			var d := arm.normalized()
			var hit := net.intersect_ray(o + d * 0.7, -d)
			if not hit.is_empty() and ((hit.position as Vector3) - o).dot(d) + lift > arm.length():
				path[i] = (hit.position as Vector3) + d * lift
	for i in range(1, N + 1):
		# 带面贴着身子：宽的方向横着走路，又横着朝外那一面
		var along := (path[mini(i + 1, N)] - path[i - 1]).normalized()
		var out := path[i] - o
		var flat := along.cross(out).normalized()
		if flat.dot(w) < 0.0:
			flat = -flat
		var side := w.normalized().lerp(flat, smoothstep(0.0, 0.35, i / float(N))).normalized() * wide * lerpf(1.0, 0.72, i / float(N))
		var pair := [path[i] - side, path[i] + side]
		if first:
			line.push_front(pair)
		else:
			line.push_back(pair)


## 单肩包的两条提手：并着搭在肩上，前后各垂下来，拢到包口
func _handles(net: TriangleMesh, s: Dictionary, way: Dictionary, xf: Transform3D, k: float) -> void:
	var side: float = way.side
	for h: float in [-1.0, 1.0]:
		var line: Array = []
		var half := 0.011 * k
		var x0: float = side * (float(s.sh_half) * 0.57 + h * 0.015 * k)
		for i in 21:
			var t := lerpf(-1.15, 1.15, i / 20.0)     # 从身前绕过肩头到背后
			var pair := []
			for e: float in [-1.0, 1.0]:
				var o := Vector3(x0 + e * half, float(s.shoulder_y) - 0.10 * k, -0.01)
				var d := Vector3(0, cos(t), -sin(t))
				var hit := net.intersect_ray(o + d * 0.6, -d)
				pair.append((hit.position as Vector3) + d * 0.005 if not hit.is_empty() else Vector3.INF)
			if pair[0] != Vector3.INF and pair[1] != Vector3.INF:
				var c: Vector3 = (pair[0] + pair[1]) * 0.5
				var w: Vector3 = (pair[1] - pair[0]).normalized() * half
				if line.is_empty() or c.distance_to((line[-1][0] + line[-1][1]) * 0.5) < 0.09 * k:
					line.append([c - w, c + w])
		var rim: Array = way.handle
		var o := Vector3(side * float(s.sh_half) * 0.30, float(s.shoulder_y) - 0.16 * k, 0)
		_reach(net, o, line, xf * Vector3(-float(rim[0]) * side, float(rim[1]), h * float(rim[2])), true, 0.008)
		_reach(net, o, line, xf * Vector3(float(rim[0]) * side, float(rim[1]), h * float(rim[2])), false, 0.008)
		_ribbon(line, 3, 0.002, false)


## 一条带子：左右两边的点，中间略鼓
func _ribbon(line: Array, slot: int, bulge: float, ring: bool) -> void:
	var rows: Array = []
	var N := line.size()
	for i in (N + 1 if ring else N):
		var a: Vector3 = line[i % N][0]
		var b: Vector3 = line[i % N][1]
		var before: Array = line[(i - 1 + N) % N] if ring or i > 0 else line[0]
		var after: Array = line[(i + 1) % N] if ring or i < N - 1 else line[N - 1]
		var way: Vector3 = (after[0] + after[1] - before[0] - before[1]) * 0.5
		var up := way.cross(b - a).normalized() * bulge
		var c := (a + b) * 0.5
		if up.dot(c - Vector3(0, c.y, 0)) < 0.0 and absf(up.y) < bulge * 0.7:
			up = -up
		rows.append([a - up, a, c + up, b, b - up])
	_sheet(rows, slot, false)


## 带子的网格蒙上皮：权重抄最近的那块布，快到包的地方慢慢全归挂包的那根骨头
func _skin_mesh(pts: PackedVector3Array, bones: PackedInt32Array, ws: PackedFloat32Array, torso: PackedByteArray, bone: int, way: Dictionary) -> Dictionary:
	var B := PackedInt32Array()
	var W := PackedFloat32Array()
	for q in v:
		var sum := {}
		var best: Array = []
		for i in pts.size():
			if torso[i]:
				var d := pts[i].distance_squared_to(q)
				if best.size() < 6 or d < best[-1][0]:
					best.append([d, i])
					best.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
					if best.size() > 6:
						best.pop_back()
		for e: Array in best:
			var g := 1.0 / (sqrt(float(e[0])) + 0.004)
			for k in 4:
				var bi := bones[int(e[1]) * 4 + k]
				sum[bi] = sum.get(bi, 0.0) + ws[int(e[1]) * 4 + k] * g
		var all := 0.0
		for bi: int in sum:
			all += sum[bi]
		# 悬空的那几截（离布远）归挂包的骨头
		var loose := smoothstep(0.03, 0.09, sqrt(float(best[0][0])))
		for bi: int in sum:
			sum[bi] = sum[bi] / all * (1.0 - loose)
		sum[bone] = sum.get(bone, 0.0) + loose
		var list := sum.keys()
		list.sort_custom(func(a: int, b: int) -> bool: return sum[a] > sum[b])
		var top := 0.0
		for k in mini(4, list.size()):
			top += sum[list[k]]
		for k in 4:
			B.append(list[k] if k < list.size() else 0)
			W.append(sum[list[k]] / top if k < list.size() else 0.0)
	return {"mesh": _mesh(B, W)}


# ======================================================================
# 东西的样子。单位是米（大人的个头），正面朝 +Z，原点在正中
# ======================================================================

## 军绿书包：装了书的扁帆布口袋，大盖子翻到外头，两条扣带，一颗红五星
func _satchel() -> void:
	_pillow(0.140, 0.105, 0.040, 1, Vector3.ZERO, 0.30, 0.04)
	var rows: Array = []
	for i in 15:
		var t := i / 14.0
		var z := lerpf(-0.040, 0.040, smoothstep(0.0, 0.30, t)) + 0.006 * smoothstep(0.25, 0.4, t)
		var y := 0.108 + 0.006 * sin(clampf(t / 0.30, 0, 1) * PI) - 0.150 * maxf(0.0, t - 0.28) / 0.72
		var w := 0.144 - 0.020 * pow(maxf(0.0, t - 0.85) / 0.15, 2.0)
		rows.append(range(11).map(func(c: int) -> Vector3: return Vector3(lerpf(-w, w, c / 10.0), y - 0.006 * pow(absf(c - 5) / 5.0, 3.0), z + 0.007 * (1.0 - pow(absf(c - 5) / 5.0, 4.0)) * smoothstep(0.3, 0.6, t))))
	_sheet(rows, 2, false)
	for x: float in [-0.078, 0.078]:
		_box(Vector3(0.020, 0.115, 0.004), Vector3(x, 0.000, 0.0545), 3)
		_box(Vector3(0.027, 0.020, 0.005), Vector3(x, -0.030, 0.0575), 4)
	_star(0.023, Vector3(0, 0.030, 0.056), 5)


## 小水壶：圆扁的壶身，套着绒布套，白盖子拴着一截绳
func _bottle() -> void:
	_lathe([[-0.098, 0.030], [-0.094, 0.062], [-0.070, 0.082], [-0.020, 0.090], [0.030, 0.084], [0.062, 0.060], [0.074, 0.034], [0.082, 0.027]], 0.62, 1)
	_lathe([[-0.034, 0.0915], [-0.030, 0.0935], [0.004, 0.0930], [0.008, 0.0905]], 0.63, 2)
	_lathe([[0.080, 0.030], [0.082, 0.033], [0.108, 0.033], [0.114, 0.027], [0.115, 0.002]], 0.92, 4)
	for x: float in [-1.0, 1.0]:
		_box(Vector3(0.012, 0.070, 0.026), Vector3(x * 0.088, 0.030, 0), 3)
	_star(0.020, Vector3(0, 0.030, 0.056), 5)


## 画筒：硬纸筒，两头黑盖，中间一道箍
func _tube() -> void:
	_lathe([[-0.40, 0.044], [0.300, 0.044]], 1.0, 1)
	_lathe([[-0.432, 0.002], [-0.430, 0.044], [-0.426, 0.049], [-0.370, 0.049], [-0.368, 0.044]], 1.0, 2)
	_lathe([[0.268, 0.044], [0.270, 0.050], [0.304, 0.050], [0.306, 0.036]], 1.0, 2)
	# 筒口插着一卷画纸：背着时露在肩膀上头的就是这一截，盖着黑盖子远看像把锤子
	_lathe([[0.290, 0.034], [0.425, 0.034], [0.427, 0.029], [0.412, 0.027]], 1.0, 4)
	_lathe([[0.412, 0.028], [0.410, 0.018], [0.412, 0.016]], 1.0, 2)
	_lathe([[0.412, 0.017], [0.440, 0.017], [0.441, 0.002]], 1.0, 4)
	_lathe([[-0.020, 0.0445], [-0.018, 0.0465], [0.018, 0.0465], [0.020, 0.0445]], 1.0, 5)


## 吉他包：下头大肚、收腰、上头小肚、长脖子、琴头；前头一只大口袋，边上滚一道亮边
## 镜头跟在身后以后，青年小满一路上离人最近、占得最大的就是它：正面略鼓，分出大兜、琴颈兜、拉链、腰带扣、布贴，不是一块黑板
func _guitar() -> void:
	var shape := [[-0.485, 0.06], [-0.478, 0.12], [-0.450, 0.168], [-0.400, 0.198], [-0.330, 0.208], [-0.260, 0.192], [-0.195, 0.160], [-0.140, 0.146], [-0.085, 0.152], [-0.030, 0.160], [0.015, 0.150], [0.055, 0.118], [0.090, 0.082], [0.130, 0.062], [0.250, 0.055], [0.360, 0.055], [0.400, 0.062], [0.470, 0.070], [0.520, 0.064], [0.540, 0.040]]
	_slab(shape, 0.060, 1, 0.0, 0.62)
	_rim(shape, 0.058, 5)
	var side: Array = []      # 侧面一圈拉链
	for q: Array in _fine(shape):
		side.append(Vector3(float(q[1]) * 1.004, q[0], 0.0))
	_cord(side, 0.0036, 4)
	_cord(side.map(func(p: Vector3) -> Vector3: return p * Vector3(-1, 1, 1)), 0.0036, 4)
	var pocket := [[-0.452, 0.06], [-0.440, 0.118], [-0.395, 0.158], [-0.330, 0.170], [-0.265, 0.158], [-0.212, 0.132], [-0.196, 0.100], [-0.190, 0.05]]
	_slab(pocket, 0.022, 2, 0.056, 0.55)
	_cord(_hem_of(pocket, 0.98, 0.066), 0.0036, 3)
	var zip := range(13).map(func(k: int) -> Vector3:
		var x := lerpf(-0.118, 0.118, k / 12.0)
		return Vector3(x, -0.226 - 0.9 * x * x, 0.0785))
	_cord(zip, 0.0042, 4)
	_box(Vector3(0.010, 0.034, 0.006), Vector3(0.108, -0.256, 0.082), 4)
	var slim := [[0.165, 0.022], [0.175, 0.040], [0.250, 0.043], [0.360, 0.043], [0.455, 0.050], [0.478, 0.046], [0.486, 0.024]]
	_slab(slim, 0.013, 2, 0.058, 0.55)
	_cord(_hem_of(slim, 0.98, 0.063), 0.0028, 3)
	_cord([Vector3(-0.036, 0.435, 0.0725), Vector3(0.0, 0.438, 0.0735), Vector3(0.036, 0.435, 0.0725)], 0.0032, 4)
	# 腰上勒着一道，中间一个扣
	_sheet([range(9).map(func(k: int) -> Vector3: return _bulge(k, -0.147)), range(9).map(func(k: int) -> Vector3: return _bulge(k, -0.119))], 3, false)
	_box(Vector3(0.046, 0.036, 0.010), Vector3(0.012, -0.133, 0.067), 4)
	_box(Vector3(0.026, 0.018, 0.012), Vector3(0.012, -0.133, 0.069), 3)
	# 布贴：一颗星，底下一条
	_disc(0.036, Vector3(-0.070, -0.040, 0.0605), 5)
	_star(0.026, Vector3(-0.070, -0.040, 0.066), 4)
	_box(Vector3(0.078, 0.026, 0.006), Vector3(0.060, -0.030, 0.0605), 4)
	_box(Vector3(0.062, 0.006, 0.008), Vector3(0.060, -0.030, 0.0610), 1)
	# 顶上的提环
	_cord(range(9).map(func(k: int) -> Vector3: return Vector3(-0.030 * cos(PI * k / 8.0), 0.530 + 0.040 * sin(PI * k / 8.0), 0.0)), 0.0060, 3)


static func _bulge(k: int, y: float) -> Vector3:
	var a := lerpf(-1.25, 1.25, k / 8.0)
	return Vector3(0.150 * signf(a) * pow(absf(sin(a)), 0.62), y, 0.0625 * pow(cos(a), 0.62) + 0.002)


## 一块兜的外沿，走一整圈
func _hem_of(shape: Array, k: float, z: float) -> Array:
	var f := _fine(shape)
	var loop: Array = []
	for i in range(0, f.size(), 2):
		loop.append(Vector3(float(f[i][1]) * k, f[i][0], z))
	for i in range(f.size() - 1, -1, -2):
		loop.append(Vector3(-float(f[i][1]) * k, f[i][0], z))
	loop.append(loop[0])
	return loop


## 沿着一串点走的细棱：拉链、滚边、缝线
func _cord(line: Array, r: float, slot: int) -> void:
	var rows: Array = []
	for i in line.size():
		var t: Vector3 = ((line[mini(i + 1, line.size() - 1)] as Vector3) - (line[maxi(i - 1, 0)] as Vector3)).normalized()
		var o := t.cross(Vector3.BACK).normalized()
		rows.append(range(4).map(func(k: int) -> Vector3: return (line[i] as Vector3) + (o * cos(TAU * k / 4.0) + Vector3.BACK * sin(TAU * k / 4.0)) * r))
	_tube_sheet(rows, slot)


## 一根细管：法线从管心往外，不用猜哪边是外头
func _tube_sheet(rows: Array, slot: int) -> void:
	var base := v.size()
	var n: int = rows[0].size()
	for r: Array in rows:
		var c := Vector3.ZERO
		for p: Vector3 in r:
			c += p / n
		for k in n + 1:
			_put(r[k % n], ((r[k % n] as Vector3) - c).normalized(), slot, 0.1, 0.1)
	for i in rows.size() - 1:
		for k in n:
			var a := base + i * (n + 1) + k
			idx.append_array([a, a + 1, a + n + 1, a + 1, a + n + 2, a + n + 1])


## 帆布大包：软的，口上略敞，肚子坠着；一朵手绣的红花
func _tote() -> void:
	var rows: Array = []
	for i in 12:
		var t := i / 11.0
		var y := lerpf(-0.175, 0.165, t)
		var w := 0.168 + 0.026 * t - 0.030 * pow(1.0 - t, 6.0)
		var d := 0.052 * (0.35 + 0.65 * sin(clampf(0.16 + t * 0.62, 0, 1) * PI)) + 0.004
		if i == 0:
			d = 0.030
		rows.append(_oval(w, d, y, 0.42, 28, 0.010 * t))
	_sheet(rows, 1, true)
	_cap(rows[0], 1, false)
	var lip: Array = [rows[-1], rows[-1].map(func(p: Vector3) -> Vector3: return p * Vector3(0.975, 1, 0.80) + Vector3(0, -0.012, 0)), rows[-3].map(func(p: Vector3) -> Vector3: return p * Vector3(0.95, 1, 0.70))]
	_sheet(lip, 2, true)
	for sg: float in [-1.0, 1.0]:
		for x: float in [-0.095, 0.095]:
			_box(Vector3(0.024, 0.065, 0.004), Vector3(x, 0.130, sg * 0.0435), 3)
	for i in 5:
		var a := TAU * i / 5.0 + 0.3
		_disc(0.024, Vector3(cos(a) * 0.028, -0.015 + sin(a) * 0.028, 0.061), 5)
	_disc(0.014, Vector3(0, -0.015, 0.064), 4)


## 马扎：两副木框叠着合起来，座面的布带耷拉在上头
func _stool() -> void:
	for q: Array in [[0.150, 0.012, 0.0], [0.132, -0.012, 0.010]]:
		var w: float = q[0]
		var z: float = q[1]
		for x: float in [-w, w]:
			_box(Vector3(0.022, 0.370, 0.018), Vector3(x, float(q[2]), z), 1)
		for y: float in [-0.180, 0.180]:
			_box(Vector3(w * 2.0 + 0.040, 0.024, 0.021), Vector3(0, y + float(q[2]), z), 1)
	# 座面是八根布带编的，合起来整片兜在两根横档当中，往下坠成一个弯
	for i in 8:
		var x := lerpf(-0.105, 0.105, i / 7.0)
		var rows: Array = []
		for k in 9:
			var t := k / 8.0
			var y := 0.196 - 0.215 * pow(sin(t * PI), 0.8)
			rows.append([Vector3(x - 0.0125, y, lerpf(0.026, -0.026, t) + 0.016 * sin(t * PI)), Vector3(x + 0.0125, y, lerpf(0.026, -0.026, t) + 0.016 * sin(t * PI))])
		_sheet(rows, 2 if i % 2 == 0 else 5, false)
	for q: Array in [[0.130, 0.0285], [0.075, 0.0315], [0.020, 0.0325]]:      # 横着穿过去的几道
		_box(Vector3(0.222, 0.016, 0.004), Vector3(0.0, q[0], q[1]), 5)
	for x: float in [-0.141, 0.141]:
		_box(Vector3(0.036, 0.012, 0.012), Vector3(x, 0.004, 0), 4)


# ======================================================================
# 搭网格。UV、UV2 照 figure.gdshader 的约定：颜色格、布上的横竖坐标、描边粗细
# ======================================================================

func _clear() -> void:
	v = PackedVector3Array()
	nn = PackedVector3Array()
	uv = PackedVector2Array()
	uv2 = PackedVector2Array()
	idx = PackedInt32Array()


func _mesh(B := PackedInt32Array(), W := PackedFloat32Array()) -> ArrayMesh:
	# 正面是顺时针：每片都照法线对一遍，反着的描边会盖在外头，整件发黑
	for t in range(0, idx.size(), 3):
		var out := nn[idx[t]] + nn[idx[t + 1]] + nn[idx[t + 2]]
		if (v[idx[t + 1]] - v[idx[t]]).cross(v[idx[t + 2]] - v[idx[t]]).dot(out) > 0.0:
			var q := idx[t + 1]
			idx[t + 1] = idx[t + 2]
			idx[t + 2] = q
	var a := []
	a.resize(Mesh.ARRAY_MAX)
	a[Mesh.ARRAY_VERTEX] = v
	a[Mesh.ARRAY_NORMAL] = nn
	a[Mesh.ARRAY_TEX_UV] = uv
	a[Mesh.ARRAY_TEX_UV2] = uv2
	a[Mesh.ARRAY_INDEX] = idx
	if not B.is_empty():
		a[Mesh.ARRAY_BONES] = B
		a[Mesh.ARRAY_WEIGHTS] = W
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
	return m


func _put(p: Vector3, n: Vector3, slot: int, along: float, across: float, cave := 0.0) -> void:
	v.append(p)
	nn.append(n)
	uv.append(Vector2((slot + 0.08 + 0.84 * clampf(along, 0.0, 1.9) * 0.5) / 16.0, cave))
	uv2.append(Vector2(0.7, across))


## 一张面：一排排的点。loop 是每排首尾相接
func _sheet(rows: Array, slot: int, loop: bool) -> void:
	var R := rows.size()
	var C: int = rows[0].size()
	var base := v.size()
	var cols := C + 1 if loop else C
	for r in R:
		var across := 0.0
		for c in cols:
			var p: Vector3 = rows[r][c % C]
			var l: Vector3 = rows[r][(c - 1 + C) % C] if loop or c > 0 else p
			var q: Vector3 = rows[r][(c + 1) % C] if loop or c < C - 1 else p
			var d: Vector3 = rows[maxi(r - 1, 0)][c % C]
			var u: Vector3 = rows[mini(r + 1, R - 1)][c % C]
			if c > 0:
				across += p.distance_to(rows[r][c - 1])
			_put(p, (q - l).cross(u - d).normalized(), slot, (rows[r][0] as Vector3).distance_to(rows[0][0]), across)
	# 朝外：整张面的法线和「离中心往外」对不上就翻过来
	var mid := Vector3.ZERO
	for i in range(base, v.size()):
		mid += v[i]
	mid /= v.size() - base
	var agree := 0.0
	for i in range(base, v.size()):
		agree += nn[i].dot(v[i] - (mid if loop else Vector3(0, v[i].y, 0)))
	var flip := agree < 0.0
	for i in range(base, v.size()):
		if flip:
			nn[i] = -nn[i]
	for r in R - 1:
		for c in cols - 1:
			var a := base + r * cols + c
			var b := a + 1
			var e := a + cols
			var g := e + 1
			idx.append_array([a, e, b, b, e, g] if flip else [a, b, e, b, g, e])


func _cap(ring: Array, slot: int, up: bool) -> void:
	var base := v.size()
	var c := Vector3.ZERO
	for p: Vector3 in ring:
		c += p / ring.size()
	var n := Vector3.UP if up else Vector3.DOWN
	_put(c, n, slot, 0.0, 0.0, 0.3)
	for p: Vector3 in ring:
		_put(p, n, slot, 0.0, 0.0, 0.3)
	for i in ring.size():
		var a := base + 1 + i
		var b := base + 1 + (i + 1) % ring.size()
		idx.append_array([base, b, a] if (v[a] - c).cross(v[b] - c).dot(n) > 0.0 else [base, a, b])


## 方圆之间的一圈（超椭圆），pw 越小越方
static func _oval(w: float, d: float, y: float, pw: float, n := 28, sag := 0.0) -> Array:
	var ring: Array = []
	for i in n:
		var a := TAU * i / n
		var c := cos(a)
		var s := sin(a)
		ring.append(Vector3(signf(s) * pow(absf(s), pw) * w, y - sag * (1.0 - absf(s)), signf(c) * pow(absf(c), pw) * d))
	return ring


## 装了东西的扁口袋：四角圆，底下坠
func _pillow(w: float, h: float, d: float, slot: int, at: Vector3, pw: float, sag: float) -> void:
	var rows: Array = []
	for i in 13:
		var t := i / 12.0
		var y := lerpf(-h, h, t)
		var e := pow(1.0 - pow(absf(t * 2.0 - 1.0), 5.0), 0.5)
		var g := (1.0 + sag * (1.0 - t))
		rows.append(_oval(maxf(w * (0.90 + 0.10 * e) * g, 0.002), maxf(d * (0.35 + 0.65 * e) * g, 0.002), y, pw).map(func(p: Vector3) -> Vector3: return p + at))
	_sheet(rows, slot, true)
	_cap(rows[0], slot, false)
	_cap(rows[-1], slot, true)


## 车出来的：[[高, 半径], …]，flat 是前后压扁几成
func _lathe(prof: Array, flat: float, slot: int) -> void:
	_sheet(prof.map(func(q: Array) -> Array: return _oval(float(q[1]), float(q[1]) * flat, float(q[0]), 1.0, 28)), slot, true)


## 照着轮廓来的一块厚板：[[高, 半宽], …]，正反两面略鼓
func _slab(shape: Array, d: float, slot: int, z: float, pw := 0.36) -> void:
	var rows: Array = []
	for q: Array in _fine(shape):
		rows.append(_oval(float(q[1]), d * smoothstep(0.0, 0.10, float(q[1])) , float(q[0]), pw, 24).map(func(p: Vector3) -> Vector3: return p + Vector3(0, 0, z)))
	_sheet(rows, slot, true)
	_cap(rows[0], slot, false)
	_cap(rows[-1], slot, true)


static func _fine(shape: Array) -> Array:
	var c := Curve2D.new()
	for i in shape.size():
		var p := Vector2(shape[i][0], shape[i][1])
		var t := (Vector2(shape[mini(i + 1, shape.size() - 1)][0], shape[mini(i + 1, shape.size() - 1)][1]) - Vector2(shape[maxi(i - 1, 0)][0], shape[maxi(i - 1, 0)][1])) / 6.0
		c.add_point(p, -t, t)
	var out: Array = []
	for i in 41:
		var p := c.sample_baked(c.get_baked_length() * i / 40.0, true)
		out.append([p.x, p.y])
	return out


## 滚边：沿着厚板的轮廓，前后各一道细管
func _rim(shape: Array, d: float, slot: int) -> void:
	var f := _fine(shape)
	var loop := PackedVector3Array()
	for q: Array in f:
		loop.append(Vector3(q[1], q[0], 0))
	for i in range(f.size() - 1, -1, -1):
		loop.append(Vector3(-f[i][1], f[i][0], 0))
	for sg: float in [-1.0, 1.0]:
		var rows: Array = []
		for i in loop.size() + 1:
			var p := loop[i % loop.size()]
			var t := (loop[(i + 1) % loop.size()] - loop[(i - 1 + loop.size()) % loop.size()]).normalized()
			var o := t.cross(Vector3.BACK).normalized()
			var c := p * Vector3(0.985, 1.0, 1.0) + Vector3(0, 0, sg * d * 0.80 * smoothstep(0.0, 0.10, absf(p.x)))
			rows.append(range(5).map(func(k: int) -> Vector3: return c + (o * cos(TAU * k / 5.0) + Vector3.BACK * sin(TAU * k / 5.0)) * 0.0055))
		_sheet(rows, slot, true)


func _box(size: Vector3, at: Vector3, slot: int) -> void:
	var h := size * 0.5
	for f: Array in [[Vector3.RIGHT, Vector3.UP, Vector3.BACK], [Vector3.LEFT, Vector3.UP, Vector3.FORWARD], [Vector3.UP, Vector3.BACK, Vector3.RIGHT], [Vector3.DOWN, Vector3.FORWARD, Vector3.RIGHT], [Vector3.BACK, Vector3.UP, Vector3.LEFT], [Vector3.FORWARD, Vector3.UP, Vector3.RIGHT]]:
		var n: Vector3 = f[0]
		var base := v.size()
		for c: Array in [[-1, -1], [1, -1], [1, 1], [-1, 1]]:
			_put(at + (n + (f[1] as Vector3) * c[1] + (f[2] as Vector3) * c[0]) * h, n, slot, 0.1 + c[1] * h.y, 0.1 + c[0] * h.x)
		var ccw := (v[base + 1] - v[base]).cross(v[base + 2] - v[base]).dot(n) > 0.0
		idx.append_array([base, base + 2, base + 1, base, base + 3, base + 2] if ccw else [base, base + 1, base + 2, base, base + 2, base + 3])


func _fan(ring: Array, at: Vector3, slot: int, lift: float) -> void:
	var base := v.size()
	_put(at + Vector3(0, 0, lift), Vector3.BACK, slot, 0.1, 0.1)
	for p: Vector3 in ring:
		_put(at + p, (Vector3.BACK * 2.0 + p.normalized()).normalized(), slot, 0.1, 0.1)
	for i in ring.size():
		idx.append_array([base, base + 1 + (i + 1) % ring.size(), base + 1 + i])


func _disc(r: float, at: Vector3, slot: int) -> void:
	_fan(range(14).map(func(i: int) -> Vector3: return Vector3(cos(TAU * i / 14.0), sin(TAU * i / 14.0), 0) * r), at, slot, r * 0.12)


func _star(r: float, at: Vector3, slot: int) -> void:
	_fan(range(10).map(func(i: int) -> Vector3: return Vector3(cos(TAU * i / 10.0 + PI / 2), sin(TAU * i / 10.0 + PI / 2), 0) * r * (1.0 if i % 2 == 0 else 0.40)), at, slot, r * 0.18)
