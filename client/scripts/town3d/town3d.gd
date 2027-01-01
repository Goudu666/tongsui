extends "res://scripts/town3d/town_garden.gd"
## 全 3D 的那片街（docs/TOWN3D.md）。楼、路、墙的位置一律照 data/walk/plan.json（总平面图），这里只管长什么样。
## 眼下做细的是大杂院、胡同、门前街。别的楼是大块，占着位置、挡着视线，等轮到再做。
##   var town := Town.new(); 父节点.add_child(town); town.build_town("spring")
##   每帧 town.walk_to(delta, 主角脚下)；镜头能退多远 town.room_for(…)；走不过去的东西在 town.solids。天和光归 town_air3d.gd

var _water: ShaderMaterial
var _halo_mat: ShaderMaterial
const PLAN := "res://data/walk/plan.json"

## 城切成十二块，一次只搭一块（plan.json 的「场景」）：搭谁由 area 定，在 build_town() 以前给。离口子 SEEN 米以内的楼和墙也搭成大块，口子外头才有街
## 细搭的院子、门前街、胡同都在 hepan 里；别的块铺好了，在 build_town() 里照样认自己的 id
const SEEN := 24.0

static func plan(id := "hepan") -> Dictionary:
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PLAN))
	var f: Array = (all["场景"] as Array).filter(func(s: Dictionary) -> bool: return s.id == id)[0]["框"]
	var box := Rect2(f[0], f[1], f[2] - f[0], f[3] - f[1]).grow(3.0)
	var mouths: Array = (all["出口"] as Array).filter(func(e: Dictionary) -> bool: return e["两头"].has(id)).map(func(e: Dictionary) -> Vector2: return Vector2(e["线"][0][0], e["线"][0][1]))
	var near := func(p: Vector2) -> bool: return box.has_point(p) or mouths.any(func(m: Vector2) -> bool: return m.distance_to(p) < SEEN)
	var mid := func(a: Array, b: Array) -> Vector2: return Vector2(a[0] + b[0], a[1] + b[1]) * 0.5
	all["楼"] = (all["楼"] as Array).filter(func(b: Dictionary) -> bool: return near.call(mid.call(b["外框"][0], b["外框"][2])))
	for k: String in ["墙", "栏杆"]:
		all[k] = (all[k] as Array).filter(func(w: Dictionary) -> bool: return near.call(mid.call(w["从"], w["到"])))
	all["路"] = (all["路"] as Array).filter(func(r: Dictionary) -> bool: return [r["从"], r["到"]].any(func(k: String) -> bool: return near.call(Vector2(all["点"][k][0], all["点"][k][1]))))
	return all


func build_town(season := "summer") -> void:
	P0 = plan(area)
	_rng.seed = 90
	_deco.seed = 7
	look = "teen"
	_house_mats()
	_villa_mats()
	extra_mats["water"] = [0, "#5f7f86", "#000000", Vector2.ONE, 0.9, 0.0, 0.0, 0.0, 0.0]
	_begin()
	_ground()
	_walls()
	_blocks()
	_landmarks()
	_river()
	_far()
	_commit(self)
	if area == "hepan":
		yard()
		street()
		lane()
	elif area == "yangfang":
		yangfang()
	_mural()
	flush()
	for mi: MeshInstance3D in find_children("@MeshInstance3D*", "MeshInstance3D", true, false):      # 单个摆的小东西，远了不画
		if mi.visibility_range_end == 0.0 and mi.mesh != null and mi.get_aabb().size.length() < 5.0:
			mi.visibility_range_end = 46.0
	_occluders()
	flush_leaves()
	flush_halos()
	set_season(season)


## 那一片楼：大块。名字在 DONE 里的由 yard / street 自己细搭
const DONE := ["正房", "西屋", "东屋", "倒座", "早点铺", "小卖部", "三号楼", "粮店", "裁缝铺", "修鞋铺", "自行车铺", "茶社"]

func _blocks() -> void:
	var k := 0
	for one: Dictionary in P0["楼"]:
		k += 1
		if area == "yangfang" and str(one["块"]) == area:      # 这一块的每栋都在 town_villa.gd、town_garden.gd 里细搭
			continue
		if str(one["名"]) in DONE or str(one["名"]) == "钟楼" or (lot(one).at as Vector3).distance_to(pt([9.2, 15.7])) < 0.5:
			continue
		var s := lot(one)
		at(s.at, s.yaw, func() -> void:
			var kind := str(one["屋顶"])
			if kind == "洋":
				_villa_block(s.long, s.deep, s.h, k)
			elif kind == "楼":
				_two_storey(s.long, s.deep, s.h, k)
			else:
				house(s.long, s.deep, s.h, {"seed": k, "key": ["oldbrick", "oldbrick", "lime", "oldbrick"][k % 4], "faces": plain(s.long, s.deep, k),
					"stacks": [[s.long * 0.28, -0.4]], "tv": [[-s.long * 0.3, 0.3]] if k % 2 else []}))


## 一段墙两面都别空着：长的爬一片藤、刷一块白灰写几个字、贴几张告示、墙根摆东西；太短的不管。u 是墙多长

func _wall_life(run: float, h: float, k: int) -> void:
	if run < 3.0 or h < 1.9:
		return
	var rng := RandomNumberGenerator.new()
	rng.seed = k * 977
	for i in 2:
		at(Vector3.ZERO, PI * i, func() -> void:
			tier = 1
			var z := 0.12
			var x := -run * 0.5 + 1.2
			var turn := k + i
			while x < run * 0.5 - 1.0:
				var room := run * 0.5 - x
				match turn % 5:
					0:      # 墙头翻过来的一大蓬
						_climb(Vector3(x + 0.5, h - 0.35, z + 0.08), 1.3, 0.55, 60)
						_climb(Vector3(x + 0.2, h - 1.0, z + 0.05), 0.7, 0.8, 36)
						_climb(Vector3(x + 0.5, h + 0.12, z - 0.05), 1.2, 0.2, 40)
						x += 3.4
					1:      # 刷的字
						if room > 3.4:
							bx("lime", x, x + 3.0, 1.0, 1.9, z, z + 0.012)
							words(SAID[(k + i * 3) % SAID.size()], Vector3(x + 1.5, 1.45, z + 0.02), 0.0092, [Color("#b3483c"), Color("#3f7463")][k % 2], 45.0)
							x += 4.2
						else:
							x += 0.8
					2:      # 补过的、掉了皮的
						bx("redbrick", x, x + 1.1, 0.5, 1.25, z - 0.01, z + 0.008)
						bx("lime", x + 1.3, x + 2.0, 1.3, 2.1, z - 0.01, z + 0.010)
						for q in 3:
							bx("flat", x + 1.36 + q * 0.2, x + 1.52 + q * 0.2, 1.42 + 0.1 * (q % 2), 1.66 + 0.1 * (q % 2), z + 0.012, z + 0.016, [Color("#efe6d2"), Color("#e6c06a"), Color("#d9847a")][q])
						x += 3.0
					3:      # 墙根
						if h > 2.0:
							var what: String = ["pots_row", "bicycle", "crates", "pots_row"][rng.randi() % 4]
							prop(what, Vector3(x + 0.6, 0, z + (0.42 if what == "bicycle" else 0.30)), 0.05, 0.9)
							solid(x, x + 1.3, z, z + 0.6, 1.0)
						x += 2.8
					4:
						_downpipe(x, h - 0.1)
						_climb(Vector3(x + 1.2, 0.5, z + 0.04), 0.8, 0.5, 46)
						x += 3.0
				turn += 1
			_commit(self)
			tier = 0)


func _walls() -> void:
	var k := 0
	for w: Dictionary in P0["墙"]:
		k += 1
		var a: Array = w["从"]
		if area == "yangfang" and float(a[0]) < -17.0 and float(a[1]) < 0.0:
			villa_wall(w, k)
			continue
		if a[1] > 14.0:      # 河北边这片是青砖瓦帽，河南边是疙瘩墙
			fence(a, w["到"], w["高"], ["oldbrick", "oldbrick", "lime"][k % 3], "tile" if float(w["高"]) > 1.9 else "flat", _wall_life.bind(float(w["高"]), k) if absf(float(a[0]) - 8.66) > 0.01 and not in_lane(w) else Callable())
		else:
			fence(a, w["到"], w["高"], "yang", "flat")
	for r_: Dictionary in P0["栏杆"]:
		if absf(r_["从"][0] - r_["到"][0]) < 0.01 and absf(absf(r_["从"][0] - 3.0) - 2.5) < 0.01:
			continue            # 桥两侧的扶手在 _river() 里跟着桥架子做了
		var a := pt(r_["从"])
		var q := pt(r_["到"])
		var n := maxi(1, int(a.distance_to(q) / 1.6))
		at(a, atan2(-(q - a).z, (q - a).x), func() -> void:
			var run := a.distance_to(q)
			bx("stone", 0.0, run, 0.0, 0.22, -0.16, 0.16)
			for i in n + 1:
				bx("stone", run * i / n - 0.09, run * i / n + 0.09, 0.0, 1.0, -0.09, 0.09)
			for y: float in [0.45, 0.82]:
				rod([Vector3(0, y, 0), Vector3(run, y, 0)], 0.035, Color("#5f7370"), 6))


# ---------------------------------------------------------------- 地

func road_poly(from: Vector2, to: Vector2, wide: float) -> PackedVector2Array:
	return Geometry2D.offset_polyline(PackedVector2Array([from, to]), wide * 0.5, Geometry2D.JOIN_MITER, Geometry2D.END_BUTT)[0]


static func _merge(list: Array) -> Array:
	var out: Array = []
	for p: PackedVector2Array in list:
		var cur := p
		var rest: Array = []
		for q: PackedVector2Array in out:
			var m := Geometry2D.merge_polygons(cur, q)
			var solid := m.filter(func(x: PackedVector2Array) -> bool: return not Geometry2D.is_polygon_clockwise(x))
			if solid.size() == 1:
				cur = solid[0]
			else:
				rest.append(q)
		rest.append(cur)
		out = rest
	return out


func _ground() -> void:
	# 底下一整张土地，上头一层层铺：离得近的几层错开一厘米，不会打架
	bx("earth", -220.0, 220.0, -0.4, -0.03, -150.0, -8.6)
	bx("earth", -220.0, 220.0, -0.4, -0.03, 16.6, 170.0)
	var pts: Dictionary = P0["点"]
	var kinds := {}
	for r_: Dictionary in P0["路"]:
		var n := str(r_["名"])
		var key := "lane_ground" if n in ["胡同", "死胡同", "院门道", "早点铺边上", "楼东夹道"] else ("walk" if n in ["门前空地", "花园", "北河沿", "南河沿"] else "tarmac")
		if area == "yangfang" and n in ["背街", "洋房夹道", "拐下来的坡"]:
			key = "setts"
		if n == "铁桥":
			continue
		var a: Array = pts[r_["从"]]
		var b2: Array = pts[r_["到"]]
		if not kinds.has(key):
			kinds[key] = []
		var va := Vector2(a[0], a[1])
		var vb := Vector2(b2[0], b2[1])
		var ext := (vb - va).normalized() * 0.4
		kinds[key].append(road_poly(va - ext, vb + ext, r_["宽"]))
		if n == "门前街":      # 两边铺到店门口的便道
			if not kinds.has("walk"):
				kinds["walk"] = []
			kinds["walk"].append(road_poly(va - ext * 3.0, vb + ext * 3.0, float(r_["宽"]) + 3.4))
	var y := {"lane_ground": 0.0, "walk": 0.004, "tarmac": 0.008, "setts": 0.002}
	for key: String in ["lane_ground", "setts", "walk", "tarmac"]:
		for p: PackedVector2Array in kinds.get(key, []):
			slab(key, p, y[key])


# ---------------------------------------------------------------- 高的那几样

func _landmarks() -> void:
	var tall: Dictionary = P0["高地标"]
	# 钟楼：红砖身子，四面钟，尖顶
	var c: Dictionary = tall["钟楼"]
	at(pt([c.x, c.y]), 0.0, func() -> void:
		for i in 4:
			side(4.0, 4.0, i, func(w: float) -> void:
				face(w, 24.0, "redbrick", [["win", 0.0, 2.2, 0.8, 1.6, OLDWOOD], ["win", 0.0, 7.0, 0.7, 1.4, OLDWOOD], ["win", 0.0, 11.4, 0.7, 1.4, OLDWOOD], ["win", 0.0, 15.6, 0.7, 1.4, OLDWOOD]], true, false)
				for x: float in [-1.0, 1.0]:
					bx("stone", x * (w * 0.5 - 0.22) - 0.22, x * (w * 0.5 - 0.22) + 0.22, 0.0, 24.0, 0.0, 0.10)
				for yy: float in [5.2, 10.0, 14.4, 18.6, 23.6]:
					bx("stone", -w * 0.5 - 0.12, w * 0.5 + 0.12, yy, yy + 0.28, 0.0, 0.22)
				# 钟面：夜里亮着，离两百米也认得
				_disc("sign_ink", Vector3(0, 21.0, 0.16), 1.55)
				_disc("clock", Vector3(0, 21.0, 0.20), 1.38)
				for k in 12:
					var a := TAU * k / 12.0
					bc("sign_ink", Vector3(sin(a) * 1.14, 21.0 + cos(a) * 1.14, 0.23), Vector3(0.10, 0.26 if k % 3 == 0 else 0.13, 0.02), 0.0, 0.0)
				r(Vector3(0.24, 21.22, 0.25), Vector3(0.12, 0.72, 0.03), 0.0, 0.0, -0.85, Color("#23202a"))
				r(Vector3(-0.10, 21.44, 0.27), Vector3(0.08, 1.02, 0.03), 0.0, 0.0, 0.2, Color("#23202a")))
		bx("cellar", -1.75, 1.75, 0.0, 24.0, -1.75, 1.75)
		for i in 4:
			side(4.0, 4.0, i, func(w: float) -> void:
				var e := w * 0.5 + 0.35
				tri(along("redroof"), Vector3(-e, 24.0, 0.35), Vector3(e, 24.0, 0.35), Vector3(0, 29.4, -2.0), Vector3(0, 0.4, 0.92).normalized()))
		bx("wood", -2.35, 2.35, 23.88, 24.0, -2.35, 2.35)
		cyl("enamel", Vector3(0, 29.0, 0), 0.10, 0.02, 1.0, 8, Color("#c9a24a")))
	# 老厂烟囱
	c = tall["老厂烟囱"]
	at(pt([c.x, c.y]), 0.0, func() -> void:
		chimney(Vector3.ZERO, float(c["顶高"]) - 1.4)
		bx("redbrick", -26.0, 14.0, 0.0, 9.0, -12.0, 8.0)
		for i in 4:
			at(Vector3(-21.0 + i * 10.0, 9.0, -2.0), 0.0, func() -> void:
				quad("felt", Vector3(-5, 0, 10), Vector3(-5, 0, -10), Vector3(4.6, 3.2, -10), Vector3(4.6, 3.2, 10), Vector3(-0.3, 0.95, 0))
				quad("glass_far", Vector3(4.6, 3.2, 10), Vector3(4.6, 3.2, -10), Vector3(5, 0, -10), Vector3(5, 0, 10), Vector3(1, 0, 0), Color(0.3, 0.4, 0.2))
				tri("redbrick", Vector3(-5, 0, 10), Vector3(5, 0, 10), Vector3(4.6, 3.2, 10), Vector3(0, 0, 1))))
	# 水塔：腿撑着的圆罐
	c = tall["水塔"]
	at(pt([c.x, c.y]), 0.0, func() -> void:
		cyl("concrete", Vector3.ZERO, 2.4, 1.7, 17.0, 14)
		cyl("concrete", Vector3(0, 17.0, 0), 1.9, 4.6, 2.4, 18)
		cyl("lime", Vector3(0, 19.4, 0), 4.6, 4.6, 3.8, 18)
		cyl("sign_red", Vector3(0, 20.6, 0), 4.64, 4.64, 0.8, 18)
		cyl("concrete", Vector3(0, 23.2, 0), 4.9, 0.8, 2.0, 18)
		cyl("metal", Vector3(0, 25.0, 0), 0.08, 0.04, 1.0, 6))


## 立着的圆片，脸朝 +Z
func _disc(key: String, c: Vector3, rad: float, col := Color.WHITE, seg := 28) -> void:
	for i in seg:
		var a := TAU * i / seg
		var e := TAU * (i + 1) / seg
		tri(key, c, c + Vector3(cos(a), sin(a), 0) * rad, c + Vector3(cos(e), sin(e), 0) * rad, Vector3.BACK, col)


# ---------------------------------------------------------------- 河、桥

func _river() -> void:
	# 石头驳岸
	bx("stone", -130.0, 130.0, -2.2, -0.02, -9.0, -8.5)
	bx("stone", -130.0, 130.0, -2.2, -0.02, 16.2, 16.8)
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(260.0, 25.4)
	water.mesh = plane
	water.position = Vector3(0, -1.55, 3.7)
	water.name = "water"
	_water = ShaderMaterial.new()
	_water.shader = preload("res://shaders/3d/town_water.gdshader")
	water.material_override = _water
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	# 铁桥：五米宽三十米长，两边桁架二十六米、一格两米六
	var br: Dictionary = P0["高地标"]["铁桥"]
	at(pt([br.x, br.y]), 0.0, func() -> void:
		bx("walk", -2.5, 2.5, -0.35, 0.012, -15.0, 15.0)
		var half := 13.0
		var g := 2.6
		var iron := Color("#55726c")
		for s: float in [-2.65, 2.65]:
			b(s - 0.14, s + 0.14, -0.45, 0.16, -half, half, iron)
			b(s - 0.13, s + 0.13, 6.2, 6.5, -half + g, half - g, iron)
			for i in 9:
				var z := -half + g + i * g
				b(s - 0.10, s + 0.10, 0.0, 6.3, z - 0.10, z + 0.10, iron)
				if i < 8:
					var up_ := i % 2 == 0
					rod([Vector3(s, 0.1 if up_ else 6.3, z), Vector3(s, 6.3 if up_ else 0.1, z + g)], 0.075, iron, 5)
			rod([Vector3(s, 0.1, -half), Vector3(s, 6.3, -half + g)], 0.12, iron, 6)
			rod([Vector3(s, 0.1, half), Vector3(s, 6.3, half - g)], 0.12, iron, 6)
			rod([Vector3(s * 0.94, 1.0, -half), Vector3(s * 0.94, 1.0, half)], 0.04, iron, 6)
		for i in 9:
			var z := -half + g + i * g
			b(-2.65, 2.65, 6.25, 6.45, z - 0.08, z + 0.08, iron)
			if i < 8:
				rod([Vector3(-2.6, 6.35, z), Vector3(2.6, 6.35, z + g)], 0.04, iron, 4))


# ---------------------------------------------------------------- 天边

## 平面图外头的城：一圈低矮的瓦顶，再远是六层的楼。只管轮廓和几格窗，离得远，一栋两百来面
func _far() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	for ring: Array in [[84.0, 1, 1, 26], [104.0, 1, 2, 24], [134.0, 3, 6, 26]]:
		for i in int(ring[3]):
			var a := TAU * (i + rng.randf_range(-0.2, 0.2)) / int(ring[3])
			var p := Vector3(-20.0, 0, 6.0) + Vector3(cos(a) * float(ring[0]) * 1.12, 0, sin(a) * float(ring[0]))
			if absf(p.z - 4.0) < 17.0 or p.x < -60.0 and p.z > -76.0 and p.z < 60.0 and p.x > -76.0:      # 河道留着
				continue
			var fl := rng.randi_range(ring[1], ring[2])
			var w := rng.randf_range(10.0, 20.0)
			var d := rng.randf_range(8.0, 11.0)
			var h := fl * 3.0 + 0.3
			at(p, snappedf(-a + PI * 0.5, PI / 12.0), func() -> void:
				var key: String = ["far_wall", "redbrick", "far_wall", "oldbrick"][rng.randi() % 4]
				bx(key, -w * 0.5, w * 0.5, 0.0, h, -d * 0.5, d * 0.5)
				for s in [0, 2]:
					side(w, d, s, func(ww: float) -> void:
						var n := int(ww / 2.6)
						for f in fl:
							for j in n:
								var x := (float(j) + 0.5 - n * 0.5) * ww / n
								quad("glass_far", Vector3(x - 0.6, f * 3.0 + 1.0, 0.03), Vector3(x + 0.6, f * 3.0 + 1.0, 0.03), Vector3(x + 0.6, f * 3.0 + 2.4, 0.03), Vector3(x - 0.6, f * 3.0 + 2.4, 0.03), Vector3.BACK, Color(rng.randf(), rng.randf(), rng.randf())))
				if fl <= 2:
					pitched(w, d, h, 1.7, key, 0.4, "rooftile", false)
				else:
					bx("felt", -w * 0.5, w * 0.5, h, h + 0.5, -d * 0.5, d * 0.5)
					bx(key, w * 0.1, w * 0.1 + 2.4, h, h + 2.0, -1.2, 1.2)
					for k in 2:
						pole(Vector3(-w * 0.3 + k * 3.0, h, 0), 0.04, 2.6, Color("#77736c"), 0.03, 4))
	# 天边的树：城里不是光秃秃的
	for i in 26:
		var a := TAU * (i + rng.randf_range(-0.3, 0.3)) / 26.0
		var p := Vector3(-20.0, 0, 6.0) + Vector3(cos(a) * 92.0, 0, sin(a) * 78.0)
		if absf(p.z - 4.0) < 15.0:
			continue
		var wide := rng.randf_range(2.6, 3.8)
		tree(p, 2.6, rng.randf_range(6.5, 9.5), wide if area == "hepan" else 2.3 + (wide - 2.6) * 0.5, "poplar_far", 0.45 if area == "hepan" else 0.3)


## 挡视线的盒子：每栋房子一只、高过两米的墙一片。墙后头那一格格的网格、街坊，引擎自己就不画了
func _occluders() -> void:
	var box := func(p: Vector3, yaw: float, size: Vector3) -> void:
		var o := OccluderInstance3D.new()
		var shape := BoxOccluder3D.new()
		shape.size = size
		o.occluder = shape
		o.position = p + Vector3(0, size.y * 0.5, 0)
		o.rotation.y = yaw
		add_child(o)
	for one: Dictionary in P0["楼"]:
		var s := lot(one)
		var h: float = s.h - 0.15
		if str(one["名"]) in ["早点铺", "小卖部", "粮店", "裁缝铺", "修鞋铺", "自行车铺"]:      # 铺面掏空了，盒子只占后半截
			var deep: float = float(s.deep) * 0.5 - 0.9
			var back := Vector3(sin(float(s.yaw)), 0, cos(float(s.yaw))) * (1.0 if str(one["名"]) in ["粮店", "裁缝铺", "修鞋铺"] else -1.0)
			box.call((s.at as Vector3) + back * (float(s.deep) * 0.5 - 0.3 - deep * 0.5), s.yaw, Vector3(s.long - 0.5, h, deep))
		else:
			box.call(s.at, s.yaw, Vector3(s.long - 0.6, h, s.deep - (0.6 if str(one["名"]) != "三号楼" else 7.6)))
	for w: Dictionary in P0["墙"]:
		var a := pt(w["从"])
		var c := pt(w["到"])
		if float(w["高"]) > 2.0 and a.distance_to(c) > 2.5:
			box.call((a + c) * 0.5, atan2(-(c - a).z, (c - a).x), Vector3(a.distance_to(c), float(w["高"]) - 0.2, 0.1))


## 街东头那堵长墙：小学生画的一面画，两个小孩牵着手，一个青一个梅
func _mural() -> void:
	if area != "hepan":
		return
	var a := pt([8.66, 19.87])
	var c := pt([18.54, 15.64])
	at((a + c) * 0.5, atan2(-(c - a).z, (c - a).x) + PI, func() -> void:
		var z := 0.13
		var sky := Color("#a9d2dc")
		bx("lime", -3.6, 3.6, 0.55, 2.35, z - 0.02, z)
		bx("flat", -3.5, 3.5, 0.65, 2.25, z, z + 0.004, sky)
		var hill := func(x0: float, x1: float, h: float, col: Color, lift: float) -> void:
			var poly: Array = [Vector2(x0, 0.65)]
			for k in 13:
				var u := k / 12.0
				poly.append(Vector2(lerpf(x0, x1, u), 0.65 + h * sin(PI * u)))
			poly.append(Vector2(x1, 0.65))
			prism(poly, z + lift, z + lift + 0.003, col, Transform3D.IDENTITY, "flat")
		hill.call(-3.5, 0.9, 0.75, Color("#8fbf8a"), 0.004)
		hill.call(-0.9, 3.5, 0.58, Color("#6fae8c"), 0.007)
		var dot := func(x: float, y: float, rad: float, col: Color, lift: float) -> void:
			prism(arc(x, y, rad, rad, 18, 0.0, TAU - 0.35), z + lift, z + lift + 0.003, col, Transform3D.IDENTITY, "flat")
		dot.call(2.5, 1.80, 0.27, Color("#f2b13e"), 0.006)
		for k in 10:
			var g := TAU * k / 10.0
			r(Vector3(2.5 + cos(g) * 0.40, 1.80 + sin(g) * 0.40, z + 0.008), Vector3(0.15, 0.045, 0.003), 0.0, 0.0, g, Color("#f2b13e"), "flat")
		for q: Array in [[-2.5, 1.95], [-0.4, 2.02], [1.2, 1.88]]:
			for k in 3:
				dot.call(float(q[0]) + (k - 1) * 0.17, float(q[1]) + (0.05 if k == 1 else 0.0), 0.13, Color("#f6f2e6"), 0.006 + 0.001 * k)
		# 房子、树
		bx("flat", -2.95, -2.15, 1.05, 1.50, z + 0.010, z + 0.013, Color("#e8c07a"))
		prism([Vector2(-3.05, 1.50), Vector2(-2.05, 1.50), Vector2(-2.55, 1.88)], z + 0.010, z + 0.013, Color("#c9473c"), Transform3D.IDENTITY, "flat")
		bx("flat", -2.66, -2.44, 1.05, 1.36, z + 0.013, z + 0.016, Color("#7a4a34"))
		bx("flat", 1.52, 1.62, 0.95, 1.35, z + 0.010, z + 0.013, Color("#7a4a34"))
		dot.call(1.57, 1.55, 0.30, Color("#3f8573"), 0.012)
		# 两个小孩
		for s: float in [-1.0, 1.0]:
			var x := -0.15 + s * 0.27
			var col := Color("#2E8B7A") if s < 0.0 else Color("#D9485F")
			prism([Vector2(x - 0.10, 1.38), Vector2(x + 0.10, 1.38), Vector2(x + 0.19, 0.98), Vector2(x - 0.19, 0.98)], z + 0.014, z + 0.017, col, Transform3D.IDENTITY, "flat")
			dot.call(x, 1.49, 0.125, Color("#f0c9a4"), 0.016)
			prism(arc(x, 1.51, 0.135, 0.125, 12, 0.0, PI), z + 0.019, z + 0.022, Color("#3a2a28"), Transform3D.IDENTITY, "flat")
			for e: float in [-0.07, 0.07]:
				bx("flat", x + e - 0.022, x + e + 0.022, 0.76, 0.98, z + 0.014, z + 0.017, Color("#f0c9a4"))
				bx("flat", x + e * 0.6 - 0.010, x + e * 0.6 + 0.010, 1.46, 1.49, z + 0.022, z + 0.024, Color("#2b2a33"))
			r(Vector3(x - s * 0.17, 1.20, z + 0.018), Vector3(0.24, 0.045, 0.003), 0.0, 0.0, s * 0.5, Color("#f0c9a4"), "flat")
			r(Vector3(x + s * 0.20, 1.28, z + 0.018), Vector3(0.22, 0.045, 0.003), 0.0, 0.0, s * 0.6, Color("#f0c9a4"), "flat")
		for k in 11:      # 底下一溜小花
			dot.call(-3.2 + k * 0.62, 0.78 + 0.05 * (k % 3), 0.055, [Color("#d9626f"), Color("#f2c84e"), Color("#f6f2e6")][k % 3], 0.012)
		prop("pots_row", Vector3(3.0, 0, 0.42), 0.0, 1.0)
		prop("stool", Vector3(-2.9, 0, 0.6), 0.3))


# ---------------------------------------------------------------- 灯、天

func flush_halos() -> void:
	if halos.is_empty():
		return
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for h: Array in halos:
		var c: Color = h[2]
		for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_color(Color(c.r, c.g, c.b, h[3]))
			st.set_uv(q)
			st.set_uv2(Vector2(h[1], 0))
			st.add_vertex(h[0])
	_halo_mat = ShaderMaterial.new()
	_halo_mat.shader = preload("res://shaders/3d/town_glow.gdshader")
	var mi := MeshInstance3D.new()
	mi.name = "halos"
	mi.mesh = st.commit()
	mi.material_override = _halo_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.extra_cull_margin = 2.0
	add_child(mi)


var _lit_now := 0.0

func light_up(on: float) -> void:
	_lit_now = on
	if _halo_mat != null:
		_halo_mat.set_shader_parameter("on", on)
	near_lamps(_eye)


func water_sky(sky: ShaderMaterial) -> void:
	for k: Array in [["horizon", "sky_hor"], ["mid", "sky_mid"], ["zenith", "sky_top"], ["disc_col", "disc_col"], ["sun_dir", "sun_dir"]]:
		_water.set_shader_parameter(k[1], sky.get_shader_parameter(k[0]))
	var hor: Color = sky.get_shader_parameter("horizon")
	var low: Color = sky.get_shader_parameter("cloud_shadow")
	_water.set_shader_parameter("bank", low.lerp(hor, 0.15).darkened(0.35))
	_water.set_shader_parameter("deep", Color(0.16, 0.36, 0.40).lerp(low.darkened(0.4), 0.45))


var _eye := Vector3.ZERO

## 一个东西最多吃八盏灯：整片街只点离主角最近的八盏，快轮到的先暗着起来，不是啪地一下
func near_lamps(me: Vector3) -> void:
	_eye = me
	var list: Array = []
	for l: Array in lamps:
		list.append([(l[0] as Node3D).global_position.distance_to(me), l[0]])
	list.sort_custom(func(a: Array, c: Array) -> bool: return a[0] < c[0])
	var edge: float = list[8][0] if list.size() > 8 else 999.0
	for i in list.size():
		var o: OmniLight3D = list[i][1]
		var day := float(o.get_meta("day"))
		var k := maxf(_lit_now, day) * smoothstep(0.0, 3.0, edge - float(list[i][0])) if i < 8 else 0.0
		o.visible = k > 0.02
		o.light_energy = float(o.get_meta("energy")) * k


func tick(delta: float, _x := 0.0) -> void:
	_t += delta


## 每帧喊：主角脚下在哪
func walk_to(delta: float, me: Vector3) -> void:
	tick(delta)
	if me.distance_to(_eye) > 0.25:
		near_lamps(me)


# ---------------------------------------------------------------- 给镜头、走路那边用

var _blocks2d: Array = []      ## [四个角 PackedVector2Array（引擎的 x、z）, 多高]

func _gather() -> void:
	for one: Dictionary in P0["楼"]:
		var q := PackedVector2Array()
		for p: Array in one["外框"]:
			q.append(Vector2(p[0], -p[1]))
		_blocks2d.append([q, float(one["檐口高"])])
	for w: Dictionary in P0["墙"]:
		_blocks2d.append([road_poly(Vector2(w["从"][0], -w["从"][1]), Vector2(w["到"][0], -w["到"][1]), 0.3), float(w["高"])])
	for s: Array in solids:
		var b2 := Basis(Vector3.UP, s[2])
		var q := PackedVector2Array()
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var v: Vector3 = s[0] + b2 * Vector3(c.x * s[1].x, 0, c.y * s[1].y)
			q.append(Vector2(v.x, v.z))
		_blocks2d.append([q, s[3]])


## 镜头从主角身上往 dir 那边最多能退几米（high 是镜头离地多高）：碰着比镜头高的墙、棚子、树身就停下，留一拃
func room_for(me: Vector3, dir: Vector3, back: float, high: float) -> float:
	if _blocks2d.is_empty():
		_gather()
	var way := Vector2(dir.x, dir.z).normalized()
	var best := back + 0.25
	for q: Array in _blocks2d:
		var low := float(q[1]) < high - 0.1
		if low and float(q[1]) < 1.3:      # 桌子、自行车不挡镜头
			continue
		var poly: PackedVector2Array = q[0]
		for i in poly.size():
			for s: float in [0.0, -0.32, 0.32]:      # 镜头有肩宽，光看正中那条线会蹭着墙角
				var a := Vector2(me.x, me.z) + way.orthogonal() * s
				var hit: Variant = Geometry2D.segment_intersects_segment(a, a + way * (back + 0.25), poly[i], poly[(i + 1) % poly.size()])
				if hit == null:
					continue
				var d := a.distance_to(hit)
				if low and float(q[1]) < high * lerpf(0.45, 1.0, d / back):      # 比镜头矮的墙：挡不着从镜头到人腰那条线就不管
					continue
				best = minf(best, d)
	return maxf(best - 0.25, 0.5)
