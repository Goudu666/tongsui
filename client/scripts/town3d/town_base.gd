extends "res://scripts/town3d/town_things.gd"
## 一块场景的底子（docs/TOWN3D.md）：照总平面图 data/walk/plan.json 把地、路、墙、河、天边、高地标、没轮到细搭的楼铺出来，灯、挡视线的盒子、镜头能退多远也在这里。
## 一次只搭一块（area）。每块各写一份脚本，town3d.gd 按 area 挑：哪几栋自己搭、哪几堵墙自己搭、搭什么。

const PLAN := "res://data/walk/plan.json"
const SEEN := 24.0            ## 口子外头还铺这么远的路和墙：街看着还往前走，人走不进去
const BEYOND := 46.0          ## 框外头这么远以内，别的块的楼画成大块；更远的不画，归天边那几圈

var P0: Dictionary = {}      ## 总平面图

## 平面图里的一栋：正中在哪、朝哪、多长多深多高
static func lot(one: Dictionary) -> Dictionary:
	var q: Array = one["外框"]
	var a := pt(q[0])
	var b2 := pt(q[1])
	var d := pt(q[3])
	return {"at": (a + pt(q[2])) * 0.5, "yaw": atan2(-(b2 - a).z, (b2 - a).x), "long": a.distance_to(b2), "deep": a.distance_to(d), "h": float(one["檐口高"]), "name": str(one["名"])}


func lot_of(nm: String, nth := 0) -> Dictionary:
	for one: Dictionary in P0["楼"]:
		if str(one["名"]) == nm:
			if nth == 0:
				return lot(one)
			nth -= 1
	return {}


## 只在自己这块里找：重名的洋房各块都有
func own_lot(nm: String) -> Dictionary:
	for one: Dictionary in P0["楼"]:
		if str(one["名"]) == nm and not one["旁"]:
			return lot(one)
	return {}


## 没细做的平房：四面都有窗有门，错开
func plain(l: float, d: float, k: int) -> Array:
	var out: Array = []
	for i in 4:
		var w := l if i % 2 == 0 else d
		var it: Array = []
		var n := maxi(1, int(w / 2.7))
		for j in n:
			var x := (float(j) + 0.5 - n * 0.5) * w / n
			match (j * 5 + k * 3 + i * 2) % 7:
				0, 5:
					it.append(["door", x, 1.0, 2.2, [PLUM, GREEN, BLUE][(k + j) % 3]])
					if (k + j) % 2 == 0:
						it.append(["couplet", x, 1.0, 2.2])
				1:
					it.append(["high", x, 2.0, 0.9, 0.55])
					it.append(["pipe", x + 0.9])
				2:
					it.append(["ivy", x, 1.5, 1.15, 1.35, 80])
				3:
					it.append(["blind", x, 1.1, 1.0, 1.2])
					it.append(["flue", x + 0.95, 2.4])
				_:
					it.append(["win", x, 1.1, 1.15, 1.25, FRAMES[(k + j) % 4]])
					if j % 2 == 0:
						it.append(["pots", x, 1.0])
		if w > 12.0:
			it.append(["say", w / n, 1.5, SAID[(k + i) % SAID.size()]])
			it = it.filter(func(q: Array) -> bool: return q[0] == "say" or absf(float(q[1]) - w / n) > 1.9)
		out.append(it)
	return out


# ---------------------------------------------------------------- 每块自己答的（town3d.gd 里按 area 挑）

## 自己细搭的楼
func mine() -> Array:
	return []

## 里头掏空了、看得进去的铺面 -> 铺面朝哪（1 是外框头一条边那面，-1 是背面）：挡视线的盒子只占后半截
func hollow() -> Dictionary:
	return {}

## 自己细搭的墙，不走 _wall_life
func own_wall(_w: Dictionary) -> bool:
	return false

## 连墙身子也自己搭的：搭了就答 true，底子那道砖墙不再砌。k 是第几堵
func hang_wall(_w: Dictionary, _k: int) -> bool:
	return false

## 这栋连大块也不要（别处已经搭了）
func skip(_one: Dictionary) -> bool:
	return false

## 地上挖掉的一大块（湖），平面图坐标
func dug() -> PackedVector2Array:
	return PackedVector2Array()


## 河边的栏杆自己搭的答 true
func hang_rail(_r: Dictionary) -> bool:
	return false

## 细搭
func dress() -> void:
	pass

## 铁桥：哪块都看得见，走得上去的那块搭得细（town_bank.gd）
func _iron_bridge(_rich: bool) -> void:
	pass


# ---------------------------------------------------------------- 搭

var _water: ShaderMaterial
var _halo_mat: ShaderMaterial
var area := "hepan"                  ## 搭哪一块（plan.json「场景」的 id），在 build_town() 以前给
var bounds := Rect2(-68, -19, 94, 88)   ## 这块的框（平面图坐标）

static func of_area(one: Dictionary, id: String) -> bool:
	var who: Variant = one["块"]
	return id in who if who is Array else str(who) == id


## 总平面图里只留一块：自己的楼、墙、路，连同每个口子外头 SEEN 米的。再远到 BEYOND 的楼也留着，记一笔「旁」，只画个样子
static func plan(id := "hepan") -> Dictionary:
	var all: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(PLAN))
	var f: Array = (all["场景"] as Array).filter(func(s: Dictionary) -> bool: return s["id"] == id)[0]["框"]
	var own := Rect2(f[0], f[1], f[2] - f[0], f[3] - f[1])
	all["框"] = own
	var mouths: Array = (all["出口"] as Array).filter(func(e: Dictionary) -> bool: return e["两头"].has(id)).map(func(e: Dictionary) -> Vector2: return Vector2(e["线"][0][0], e["线"][0][1]))
	var near := func(p: Vector2) -> bool: return own.grow(3.0).has_point(p) or mouths.any(func(m: Vector2) -> bool: return m.distance_to(p) < SEEN)
	var mid := func(a: Array, b: Array) -> Vector2: return Vector2(a[0] + b[0], a[1] + b[1]) * 0.5
	all["楼"] = (all["楼"] as Array).filter(func(b: Dictionary) -> bool:
		b["旁"] = not of_area(b, id)
		return not b["旁"] or own.grow(BEYOND).has_point(mid.call(b["外框"][0], b["外框"][2])))
	all["墙"] = (all["墙"] as Array).filter(func(w: Dictionary) -> bool: return near.call(mid.call(w["从"], w["到"])))
	all["栏杆"] = (all["栏杆"] as Array).filter(func(w: Dictionary) -> bool: return own.grow(BEYOND).has_point(mid.call(w["从"], w["到"])))
	all["路"] = (all["路"] as Array).filter(func(r: Dictionary) -> bool: return of_area(r, id) or [r["从"], r["到"]].any(func(k: String) -> bool: return near.call(Vector2(all["点"][k][0], all["点"][k][1]))))
	all["空场"] = (all["空场"] as Array).filter(func(w: Dictionary) -> bool: return of_area(w, id))
	return all


func build_town(season := "summer") -> void:
	P0 = plan(area)
	bounds = P0["框"]
	_rng.seed = 90
	_deco.seed = 7
	look = "teen"
	_house_mats()
	extra_mats["water"] = [0, "#5f7f86", "#000000", Vector2.ONE, 0.9, 0.0, 0.0, 0.0, 0.0]
	_begin()
	_ground()
	_walls()
	_blocks()
	_beside(true)
	_landmarks()
	_river()
	_commit(self)
	away = true
	_beside(false)
	_far()
	_commit(self)
	away = false
	dress()
	flush()
	for mi: MeshInstance3D in find_children("@MeshInstance3D*", "MeshInstance3D", true, false):      # 单个摆的小东西，远了不画
		if mi.visibility_range_end == 0.0 and mi.mesh != null and mi.get_aabb().size.length() < 5.0:
			mi.visibility_range_end = 46.0
	_occluders()
	flush_leaves()
	flush_halos()
	set_season(season)


## 这块里还没轮到细搭的楼：大块
func _blocks() -> void:
	var k := 0
	for one: Dictionary in P0["楼"]:
		k += 1
		if str(one["名"]) in mine() or str(one["名"]) == "钟楼" or one["旁"] or skip(one):
			continue
		_block(one, k)


func _block(one: Dictionary, k: int) -> void:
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


## 别的块的楼。口子跟前的走到那儿看得真切，照大块搭；再远的只有轮廓、屋顶和几格窗
func _beside(close: bool) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 51
	for one: Dictionary in P0["楼"]:
		if not one["旁"] or str(one["名"]) == "钟楼" or skip(one) or gone(one):
			continue
		var s := lot(one)
		if close != (P0["出口"] as Array).any(func(e: Dictionary) -> bool: return e["两头"].has(area) and pt(e["线"][0]).distance_to(s.at) < 17.0):
			continue
		if close:
			_block(one, int(absf(float(one["外框"][0][0]))) % 7 + 7)
		else:
			at(s.at, s.yaw, func() -> void: _mass(s.long, s.deep, s.h, rng, str(one["屋顶"]) == "洋"))


func _mass(w: float, d: float, h: float, rng: RandomNumberGenerator, west := false) -> void:
	var key: String = "yang" if west else ["far_wall", "redbrick", "far_wall", "oldbrick"][rng.randi() % 4]
	var fl := maxi(1, int(h / 2.9))
	bx(key, -w * 0.5, w * 0.5, 0.0, h, -d * 0.5, d * 0.5)
	for s in 4:
		side(w, d, s, func(ww: float) -> void:
			var n := int(ww / 2.6)
			for f in fl:
				for j in n:
					var x := (float(j) + 0.5 - n * 0.5) * ww / n
					quad("glass_far", Vector3(x - 0.6, f * 3.0 + 1.0, 0.03), Vector3(x + 0.6, f * 3.0 + 1.0, 0.03), Vector3(x + 0.6, minf(f * 3.0 + 2.4, h - 0.3), 0.03), Vector3(x - 0.6, minf(f * 3.0 + 2.4, h - 0.3), 0.03), Vector3.BACK, Color(rng.randf(), rng.randf(), rng.randf())))
	if west:
		hipped(w, d, h, 2.4)
	elif fl <= 2:
		pitched(w, d, h, 1.7, key, 0.4, "rooftile", false)
	else:
		bx("felt", -w * 0.5, w * 0.5, h, h + 0.5, -d * 0.5, d * 0.5)
		bx(key, w * 0.1, w * 0.1 + 2.4, h, h + 2.0, -1.2, 1.2)
		for k in 2:
			pole(Vector3(-w * 0.3 + k * 3.0, h, 0), 0.04, 2.6, Color("#77736c"), 0.03, 4)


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


## 这堵墙上要开的口子：顺着墙从几米到几米（地铁口嵌在墙里）。只是不画，挡人的照图上的
func wall_gap(_w: Dictionary) -> Array:
	return []


func _walls() -> void:
	var k := 0
	for w: Dictionary in P0["墙"]:
		k += 1
		if hang_wall(w, k):
			continue
		var gap := wall_gap(w)
		if not gap.is_empty():
			var u := Vector2(w["从"][0], w["从"][1])
			var v := Vector2(w["到"][0], w["到"][1])
			for e: Array in [[u, u.move_toward(v, gap[0])], [u.move_toward(v, gap[1]), v]]:
				fence([e[0].x, e[0].y], [e[1].x, e[1].y], w["高"], ["oldbrick", "oldbrick", "lime"][k % 3], "tile", Callable())
			continue
		var a: Array = w["从"]
		if a[1] > 14.0:      # 河北边这片是青砖瓦帽，河南边是疙瘩墙
			fence(a, w["到"], w["高"], ["oldbrick", "oldbrick", "lime"][k % 3], "tile" if float(w["高"]) > 1.9 else "flat", _wall_life.bind(float(w["高"]), k) if not own_wall(w) else Callable())
		else:
			fence(a, w["到"], w["高"], "yang", "flat", _wall_life.bind(float(w["高"]), k) if not own_wall(w) else Callable())
	for r_: Dictionary in P0["栏杆"]:
		if absf(r_["从"][0] - r_["到"][0]) < 0.01 and absf(absf(r_["从"][0] - 3.0) - 2.5) < 0.01:
			continue            # 桥两侧的扶手在 _river() 里跟着桥架子做了
		if hang_rail(r_):
			continue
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
	var mid := _river_line()
	for s: float in [1.0, -1.0]:      # 河两边各一大张
		var edge := PackedVector2Array()
		for p: Vector2 in mid:
			edge.append(p + Vector2(0, s * 12.58))
		edge.append(Vector2(230.0, s * 190.0))
		edge.append(Vector2(-230.0, s * 190.0))
		var cut: PackedVector2Array = dug()
		if cut.is_empty() or signf(cut[0].y) != s:
			slab("earth", edge, -0.03)
			continue
		var mx := 0.0      # 挖了一个湖：从湖当中竖着切成两半，各自抠掉半个，就都是没洞的
		for p: Vector2 in cut:
			mx += p.x / cut.size()
		for half: Array in [[-231.0, mx], [mx, 231.0]]:
			var box := PackedVector2Array([Vector2(half[0], -200), Vector2(half[1], -200), Vector2(half[1], 200), Vector2(half[0], 200)])
			for part: PackedVector2Array in Geometry2D.intersect_polygons(edge, box):
				for left: PackedVector2Array in Geometry2D.clip_polygons(part, cut):
					slab("earth", left, -0.03)
	var pts: Dictionary = P0["点"]
	var kinds := {}
	for r_: Dictionary in P0["路"]:
		var n := str(r_["名"])
		var key := "lane_ground" if n in ["胡同", "死胡同", "院门道", "早点铺边上", "楼东夹道"] else ("walk" if n in ["门前空地", "花园", "北河沿", "南河沿"] else "tarmac")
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
	var y := {"lane_ground": 0.0, "walk": 0.004, "tarmac": 0.008}
	for key: String in ["lane_ground", "walk", "tarmac"]:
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
		if era == "old":      # 厂子还开着才冒烟
			puff(Vector3(0, float(c["顶高"]) - 1.0, 0), 1, 16.0, 2.2, Color(0.90, 0.88, 0.88), 0.34, 9.0)
		if area == "laochang":      # 走到跟前了，车间自己细搭（town_factory.gd）
			return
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


# ---------------------------------------------------------------- 河、桥

## 河的中线（平面图坐标）
func _river_line() -> PackedVector2Array:
	var out := PackedVector2Array()
	for p: Array in P0["河"]["中线"]:
		out.append(Vector2(p[0], p[1]))
	out[0].x = -230.0
	out[-1].x = 230.0
	return out


func _river() -> void:
	# 石头驳岸：顺着中线，一段一段的
	var mid := _river_line()
	for i in mid.size() - 1:
		for s: float in [1.0, -1.0]:
			var a := pt([mid[i].x, mid[i].y + s * 12.55])
			var c := pt([mid[i + 1].x, mid[i + 1].y + s * 12.55])
			at(a, atan2(-(c - a).z, (c - a).x), func() -> void:
				bx("stone", 0.0, a.distance_to(c), -2.2, -0.02, -0.25, 0.25))
	var water := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(300.0, 52.0)
	water.mesh = plane
	water.position = Vector3(0, -1.55, 8.0)
	water.name = "water"
	_water = ShaderMaterial.new()
	_water.shader = preload("res://shaders/3d/town_water.gdshader")
	water.material_override = _water
	water.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(water)
	_iron_bridge(area == "hepan")


# ---------------------------------------------------------------- 天边

## 天边那几圈绕着哪儿转
func hub() -> Vector3:
	return pt([bounds.get_center().x, bounds.get_center().y])


func _busy(p: Vector3, off_river: float) -> bool:
	var q := Vector2(p.x, -p.z)
	if bounds.grow(8.0).has_point(q):
		return true
	var mid := _river_line()
	for i in mid.size() - 1:
		if Geometry2D.get_closest_point_to_segment(q, mid[i], mid[i + 1]).distance_to(q) < off_river:
			return true
	return (P0["楼"] as Array).any(func(one: Dictionary) -> bool: return one["旁"] and (lot(one).at as Vector3).distance_to(p) < 15.0)


## 这一套街景里还没盖起来的楼（town_year.gd）：图上占着地，别的块望过来也不画
func gone(_one: Dictionary) -> bool:
	return false


## 天边的一栋按年代换成别的（town_year.gd）。换了就答 true
func _far_one(_far_out: float, _i: int, _w: float, _d: float, _rng: RandomNumberGenerator) -> bool:
	return false


## 平面图外头的城：一圈低矮的瓦顶，再远是六层的楼。只管轮廓和几格窗，离得远，一栋两百来面
func _far() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 33
	var skyline := RandomNumberGenerator.new()
	skyline.seed = 34
	for ring: Array in [[84.0, 1, 1, 26], [104.0, 1, 2, 24], [134.0, 3, 6, 26]]:
		for i in int(ring[3]):
			var a := TAU * (i + rng.randf_range(-0.2, 0.2)) / int(ring[3])
			var p := hub() + Vector3(cos(a) * float(ring[0]) * 1.12, 0, sin(a) * float(ring[0]))
			if _busy(p, 17.0):      # 河道、自己这块、已经有楼的地方留着
				continue
			var fl := rng.randi_range(ring[1], ring[2])
			var w := rng.randf_range(10.0, 20.0)
			var d := rng.randf_range(8.0, 11.0)
			var h := fl * 3.0 + 0.3
			at(p, snappedf(-a + PI * 0.5, PI / 12.0), func() -> void:
				if _far_one(float(ring[0]), i, w, d, skyline):
					return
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
		var p := hub() + Vector3(cos(a) * 92.0, 0, sin(a) * 78.0)
		if _busy(p, 15.0):
			continue
		tree(p, 2.6, rng.randf_range(6.5, 9.5), rng.randf_range(2.6, 3.8), "poplar_far", 0.45)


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
		if gone(one):
			continue
		var s := lot(one)
		var h: float = s.h - 0.15
		if str(one["屋顶"]) == "棚" and str(one["名"]) in mine():      # 四面敞着的大棚，挡不住什么
			continue
		if str(one["名"]) == "茶社":      # 当中开着门洞
			for q: PackedVector2Array in _round_arch():
				var c := (q[0] + q[2]) * 0.5
				box.call(Vector3(c.x, 0, c.y), 0.0, Vector3(absf(q[2].x - q[0].x) - 0.5, h, absf(q[2].y - q[0].y) - 0.5))
			continue
		if one["旁"] and float(s.h) < 5.0:
			continue
		var inside := int(hollow().get(str(one["名"]), 0))
		if absi(inside) == 2:      # 掏空的在长短边那头：2 朝自己的 +X，-2 朝 -X
			var half := float(s.long) * 0.5
			box.call((s.at as Vector3) - Vector3(cos(float(s.yaw)), 0, -sin(float(s.yaw))) * signf(inside) * (half * 0.5 + 0.1), s.yaw, Vector3(half - 0.6, h, s.deep - 0.6))
		elif inside != 0:      # 铺面掏空了，盒子只占后半截
			var deep: float = float(s.deep) * 0.5 - 0.9
			var back := Vector3(sin(float(s.yaw)), 0, cos(float(s.yaw))) * -float(hollow()[str(one["名"])])
			box.call((s.at as Vector3) + back * (float(s.deep) * 0.5 - 0.3 - deep * 0.5), s.yaw, Vector3(s.long - 0.5, h, deep))
		else:
			box.call(s.at, s.yaw, Vector3(s.long - 0.6, h, s.deep - (0.6 if str(one["名"]) != "三号楼" else 7.6)))
	for w: Dictionary in P0["墙"]:
		var a := pt(w["从"])
		var c := pt(w["到"])
		if float(w["高"]) > 2.0 and a.distance_to(c) > 2.5 and wall_gap(w).is_empty():
			box.call((a + c) * 0.5, atan2(-(c - a).z, (c - a).x), Vector3(a.distance_to(c), float(w["高"]) - 0.2, 0.1))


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

## 茶社让门洞分成南北两半（引擎的 x、z）
func _round_arch() -> Array:
	var gate: Dictionary = P0["茶社门洞"]
	var half := float(gate["净宽"]) * 0.5
	var f: Array = []
	for one: Dictionary in P0["楼"]:
		if str(one["名"]) == "茶社":
			f = one["外框"]
	var out: Array = []
	for y: Array in [[f[0][1], float(gate["从"][1]) - half], [float(gate["从"][1]) + half, f[2][1]]]:
		out.append(PackedVector2Array([Vector2(f[0][0], -y[0]), Vector2(f[1][0], -y[0]), Vector2(f[1][0], -y[1]), Vector2(f[0][0], -y[1])]))
	return out


func _gather() -> void:
	for one: Dictionary in P0["楼"]:
		if str(one["名"]) == "茶社":
			for half: PackedVector2Array in _round_arch():
				_blocks2d.append([half, float(one["檐口高"])])
			continue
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
