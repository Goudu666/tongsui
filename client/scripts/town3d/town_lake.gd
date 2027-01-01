extends "res://scripts/town3d/town_market.gd"
## 「公园和花堤」那一块（plan.json 的 gongyuan）的湖：水、倒影、驳岸、柳树、亭子、曲桥、荷塘、小码头（docs/TOWN3D.md）。
## 大门、滑梯、空地在 town_park.gd，花堤在 town_dike.gd。
## 湖是这一块的心：环湖路绕着它走，走到哪儿一抬头都看得见水和对面的亭子。水底下倒着搭了一份粗的岸，隔着薄薄一层水看，就是倒影。

const PARK_MATS := {
	"pebble": [2, "#b9ac93", "#8c7f6a", Vector2(0.22, 0.22), 0.9, 0.8, 0.5, 0.20, 0.0],            # 环湖路：拼花的小石子
	"parkstone": [2, "#c3b79f", "#8f8470", Vector2(0.6, 0.6), 0.9, 0.9, 0.45, 0.14, 0.0],          # 空地、门口的大方砖
	"sand": [6, "#d9c08c", "#000000", Vector2.ONE, 0.96, 0.9, 0.5, 0.14, 0.0],
	"parkwall": [6, "#f1e9d6", "#000000", Vector2.ONE, 0.92, 0.35, 0.16, 0.05, 0.0],                # 公园的白粉墙
}
const WY := -0.32                       ## 湖面多高
const PALE_STONE := Color("#e4dfd0")          ## 桥栏杆的白石头
const LAKE := [[-95.6, -32.7], [-99.4, -33.0], [-103.4, -32.9], [-106.8, -33.1], [-110.0, -35.6], [-112.1, -39.2], [-112.5, -42.2], [-111.2, -45.6], [-109.2, -49.2], [-106.6, -52.0], [-102.8, -53.2], [-98.6, -53.9],
	[-95.4, -54.0], [-92.3, -52.2], [-90.3, -49.9], [-91.2, -48.6], [-94.0, -47.4], [-94.8, -43.5], [-94.3, -40.0], [-93.6, -37.2], [-94.2, -34.4]]
const PAV := Vector2(-106.6, -35.0)     ## 亭子正中
## 架在湖上、走得上去的：亭子的台子、曲桥四段、荷塘木台子、小码头
const DECKS := [Rect2(-109.3, -37.5, 5.4, 5.6), Rect2(-107.5, -41.5, 1.8, 4.2), Rect2(-110.5, -41.5, 4.8, 1.8), Rect2(-110.5, -44.3, 1.8, 4.6), Rect2(-113.6, -44.3, 4.9, 1.8),
	Rect2(-112.4, -50.4, 5.4, 3.6), Rect2(-98.0, -36.6, 2.0, 5.2)]

var _shore := PackedVector2Array()
var _pond: ShaderMaterial
var _mirror_mi: MeshInstance3D
var _glass: ShaderMaterial              ## 倒影那一份
var _mir: SurfaceTool
var _puffs: Array = []                  ## 湖边的树冠：[正中, 半径, 哪种叶子]
var _mark := false                      ## 眼下搭的树要不要进倒影
var _floats: Array = []                 ## 湖上漂着的船：[节点, 在哪, 绕多大, 多快]


func _house_mats() -> void:
	super._house_mats()
	extra_mats.merge(PARK_MATS)


func dug() -> PackedVector2Array:
	return lake_shape() if area == "gongyuan" else super.dug()


## 岸线：几个点当中圆过去
func lake_shape() -> PackedVector2Array:
	if not _shore.is_empty():
		return _shore
	var n := LAKE.size()
	for i in n:
		var q: Array = [-1, 0, 1, 2].map(func(k: int) -> Vector2: return Vector2(LAKE[(i + k + n) % n][0], LAKE[(i + k + n) % n][1]))
		for j in 3:
			_shore.append((q[1] as Vector2).cubic_interpolate(q[2], q[0], q[3], j / 3.0))
	return _shore


func lake() -> void:
	_mir = SurfaceTool.new()
	_mir.begin(Mesh.PRIMITIVE_TRIANGLES)
	_lake_ground()
	_lake_edge()
	_lake_bar()
	_lake_trees()
	_pavilion_on_water()
	_zigzag()
	_lotus_deck()
	_lotus_bed()
	_duck_pier()
	_ice_fun()


# ---------------------------------------------------------------- 地、岸、水

## 抠掉湖再铺
func slab_round(key: String, poly: PackedVector2Array, y: float) -> void:
	var cut := lake_shape()
	for half: Array in [[-231.0, -101.5], [-101.5, 231.0]]:
		var box := PackedVector2Array([Vector2(half[0], -200), Vector2(half[1], -200), Vector2(half[1], 200), Vector2(half[0], 200)])
		for part: PackedVector2Array in Geometry2D.intersect_polygons(poly, box):
			for left: PackedVector2Array in Geometry2D.clip_polygons(part, cut):
				slab(key, left, y)


func _lake_ground() -> void:
	at(Vector3.ZERO, 0.0, func() -> void:
		slab_round("lawn", PackedVector2Array([Vector2(-119.9, -65.9), Vector2(-83.7, -65.9), Vector2(-83.7, -23.6), Vector2(-119.9, -23.6)]), 0.0)
		var ring: Array = []
		for r_: Dictionary in P0["路"]:
			if str(r_["名"]) != "环湖路":
				continue
			var a := Vector2(P0["点"][r_["从"]][0], P0["点"][r_["从"]][1])
			var c := Vector2(P0["点"][r_["到"]][0], P0["点"][r_["到"]][1])
			ring.append([a, c])
		for k: Array in [[3.9, "curb", 0.012], [3.55, "pebble", 0.0145], [1.15, "flagstone", 0.0165]]:      # 石头牙子、小石子、当中一条石板
			for s: Array in ring:
				slab_round(k[1], road_poly(s[0], s[1], k[0]), k[2])
			for s: Array in ring:      # 拐弯的地方圆过去
				var disc := PackedVector2Array()
				for i in 20:
					disc.append((s[0] as Vector2) + Vector2.from_angle(TAU * i / 20.0) * float(k[0]) * 0.5)
				slab_round(k[1], disc, float(k[2]) + 0.0006))


func _lake_edge() -> void:
	var p := lake_shape()
	var n := p.size()
	at(Vector3.ZERO, 0.0, func() -> void:
		for i in n:
			var a := pt([p[i].x, p[i].y])
			var c := pt([p[(i + 1) % n].x, p[(i + 1) % n].y])
			var out := (c - a).cross(Vector3.UP).normalized()      # 朝湖里
			if Geometry2D.is_point_in_polygon(Vector2((a + out * 0.2).x, -(a + out * 0.2).z), p) == false:
				out = -out
			quad("stone", a + Vector3(0, 0.06, 0), c + Vector3(0, 0.06, 0), c + Vector3(0, -0.68, 0), a + Vector3(0, -0.68, 0), out, Color(0.72, 0.72, 0.70))
			var mid := (a + c) * 0.5
			if on_deck(Vector2(mid.x, -mid.z), 0.1):
				continue
			# 压岸的石头：高高低低，一块一块
			var run := a.distance_to(c)
			var yaw := atan2(-(c - a).z, (c - a).x)
			var h := _deco.randf_range(0.14, 0.26)
			var w := _deco.randf_range(0.36, 0.56)
			bc("stone", mid - out * (w * 0.5 - 0.12) + Vector3(0, h * 0.5 - 0.06, 0), Vector3(run * 0.96, h, w), yaw + _deco.randf_range(-0.08, 0.08), 0.0, Color(0.92, 0.91, 0.86).lerp(Color(1.08, 1.05, 0.98), _deco.randf()))
			_mir_box(mid + Vector3(0, h * 0.5 - 0.05, 0), Vector3(run, h + 0.5, w), yaw, Color("#8d877b"))
		for q: Array in [[-94.6, -34.0, 0.5], [-93.3, -38.4, 0.42], [-94.3, -45.2, 0.6], [-91.9, -51.6, 0.5], [-97.0, -53.9, 0.45], [-104.4, -52.9, 0.55], [-112.3, -40.6, 0.5], [-103.0, -33.1, 0.4], [-111.1, -36.9, 0.62], [-93.9, -41.6, 0.45]]:
			for j in 3:      # 三五块石头伸进水里
				var at_ := pt([float(q[0]) + _deco.randf_range(-0.6, 0.6), float(q[1]) + _deco.randf_range(-0.6, 0.6)], -0.30)
				var s := float(q[2]) * _deco.randf_range(0.6, 1.1)
				_boulder(at_, Vector3(s, s * 0.9 + 0.2, s * 0.85), Color("#8f8a80"), Color("#bcb5a4"), Color("#5d6a58"), 7)
				_mir_ell(at_, Vector3(s, s, s), Color("#8a857a"), 0)
		small(func() -> void:      # 岸边的菖蒲
			for q: Array in [[-94.9, -33.6], [-93.9, -42.8], [-94.4, -45.9], [-92.9, -52.3], [-98.2, -53.5], [-103.6, -52.8], [-111.9, -38.3], [-104.6, -33.3], [-100.6, -33.3]]:
				_reeds(pt([q[0], q[1]], WY), 15, 0.95)))
	_water_sheet()


## 一丛菖蒲：剑一样的叶子
func _reeds(p: Vector3, n: int, h: float) -> void:
	season_only(["spring", "summer", "autumn"], func() -> void:
		for i in n:
			var a := _deco.randf() * TAU
			var o := p + Vector3(cos(a), 0, sin(a)) * _deco.randf() * 0.42
			var hh := h * _deco.randf_range(0.6, 1.1)
			var tip := o + Vector3(cos(a) * 0.22, hh, sin(a) * 0.22)
			var w := Vector3(-sin(a + 0.6), 0, cos(a + 0.6)) * 0.030
			var col: Color = [Color("#4f8054"), Color("#6c9a55"), Color("#8cae5e")][i % 3]
			for s: float in [1.0, -1.0]:
				tri("c", o - w, o + w, tip, w.cross(Vector3.UP).normalized() * s, col)
			if i % 6 == 0:
				ell(tip - Vector3(0, 0.02, 0), Vector3(0.045, 0.07, 0.045), Color("#8f7cc0"), 5, 3))


func on_deck(p: Vector2, grow := 0.0) -> bool:
	return DECKS.any(func(r_: Rect2) -> bool: return r_.grow(grow).has_point(p))


## 湖里走不进去：一条一条的矮盒子，亭子、桥、码头让开
func _lake_bar() -> void:
	var p := lake_shape()
	var step := 0.6
	at(Vector3.ZERO, 0.0, func() -> void:
		var y := -54.0
		while y < -32.6:
			var from := NAN
			var x := -113.0
			while x < -89.6:
				var q := Vector2(x, y + step * 0.5)
				var wet := Geometry2D.is_point_in_polygon(q, p) and not on_deck(q, 0.05)
				if wet and is_nan(from):
					from = x
				elif not wet and not is_nan(from):
					solid(from, x, -(y + step), -y, 0.4)
					from = NAN
				x += 0.3
			y += step)


func _water_sheet() -> void:
	var p := lake_shape()
	_pond = ShaderMaterial.new()
	_pond.shader = preload("res://shaders/3d/town_pond.gdshader")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := p.size()
	var put := func(q: Vector2, v: float) -> void:
		st.set_normal(Vector3.UP)
		st.set_uv(Vector2(0, v))
		st.add_vertex(pt([q.x, q.y], WY))
	var inn := PackedVector2Array()      # 离岸一米往里的那一圈：岸边的深浅、碎白顺着它走
	var turn := 1.0 if Geometry2D.is_polygon_clockwise(p) else -1.0
	for i in n:
		var d := (p[(i + 1) % n] - p[(i - 1 + n) % n]).normalized()
		inn.append(p[i] + Vector2(d.y, -d.x) * turn * 1.0)
	for i in n:
		var k := (i + 1) % n
		for v: Array in [[p[i], 0.0], [p[k], 0.0], [inn[k], 1.0], [p[i], 0.0], [inn[k], 1.0], [inn[i], 1.0]]:
			put.call(v[0], v[1])
	for i: int in Geometry2D.triangulate_polygon(inn):
		put.call(inn[i], 1.0)
	var mi := MeshInstance3D.new()
	mi.name = "pond"
	mi.mesh = st.commit()
	_pond.set_shader_parameter("ice", 0.0)
	mi.material_override = _pond
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


# ---------------------------------------------------------------- 倒影

## 一个三角，照水面翻过去。kind：0 照颜色，1 树叶（颜色是第几种），2 天，3 灯
func _mir_tri(a: Vector3, b2: Vector3, c: Vector3, n: Vector3, col: Color, kind := 0.0) -> void:
	for p: Vector3 in [a, b2, c]:
		var w := frame * p
		_mir.set_color(col)
		_mir.set_normal(frame.basis * n)
		_mir.set_uv(Vector2(kind, 0))
		_mir.set_uv2(Vector2.ZERO)
		_mir.add_vertex(Vector3(w.x, 2.0 * WY - w.y, w.z))


func _mir_quad(a: Vector3, b2: Vector3, c: Vector3, d: Vector3, n: Vector3, col: Color, kind := 0.0) -> void:
	_mir_tri(a, b2, c, n, col, kind)
	_mir_tri(a, c, d, n, col, kind)


func _mir_box(c: Vector3, size: Vector3, yaw: float, col: Color) -> void:
	if _mir == null:
		return
	var bs := Basis(Vector3.UP, yaw)
	var h := size * 0.5
	for i in 4:
		var n := bs * Vector3([0, 1, 0, -1][i], 0, [1, 0, -1, 0][i])
		var t := bs * Vector3([1, 0, -1, 0][i], 0, [0, -1, 0, 1][i])
		var o := n * (h.z if i % 2 == 0 else h.x)
		var w := t * (h.x if i % 2 == 0 else h.z)
		var u := Vector3(0, h.y, 0)
		_mir_quad(c + o - w - u, c + o + w - u, c + o + w + u, c + o - w + u, n, col)
	var x := bs * Vector3(h.x, 0, 0)
	var z := bs * Vector3(0, 0, h.z)
	_mir_quad(c - x - z + Vector3(0, -h.y, 0), c + x - z + Vector3(0, -h.y, 0), c + x + z + Vector3(0, -h.y, 0), c - x + z + Vector3(0, -h.y, 0), Vector3.DOWN, col)


func _mir_ell(c: Vector3, rr: Vector3, col: Color, kind: int, seg := 6) -> void:
	var rows := 4
	for j in rows:
		for i in seg:
			var p: Array = [[i, j], [i + 1, j], [i + 1, j + 1], [i, j + 1]].map(func(q: Array) -> Vector3:
				var a := TAU * float(q[0]) / seg
				var e := PI * float(q[1]) / rows
				return Vector3(cos(a) * sin(e), cos(e), sin(a) * sin(e)))
			var n: Vector3 = ((p[0] as Vector3) + p[1] + p[2] + p[3]).normalized()
			if j > 0:
				_mir_tri(c + (p[0] as Vector3) * rr, c + (p[1] as Vector3) * rr, c + (p[2] as Vector3) * rr, n, col, kind)
			if j < rows - 1:
				_mir_tri(c + (p[0] as Vector3) * rr, c + (p[2] as Vector3) * rr, c + (p[3] as Vector3) * rr, n, col, kind)


## 湖边的灯：夜里水里立着的一道光
func mir_lamp(p: Vector3, col := Color("#ffcf86"), wide := 0.17, tall := 1.5) -> void:
	for v: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
		_mir.set_color(col)
		_mir.set_normal(Vector3.UP)
		_mir.set_uv(Vector2(3, v.x))
		_mir.set_uv2(Vector2(v.x * wide, v.y * tall))
		_mir.add_vertex(Vector3(p.x, 2.0 * WY - p.y + tall * 0.27, p.z))


func puffball(st: SurfaceTool, c: Vector3, r_: Vector3, cards: int, size: float, plump := 8) -> void:
	super.puffball(st, c, r_, cards, size, plump)
	if _mark:
		_puffs.append([frame * c, r_, _leaf_kind])


const LEAF_KINDS := ["willow", "huai", "haitang", "ginkgo", "pine", "hedge", "ivy", "plane"]

func flush() -> void:
	if area == "gongyuan":
		_mirror()
	super.flush()


func _mirror() -> void:
	frame = Transform3D.IDENTITY
	for q: Array in _puffs:
		var k := LEAF_KINDS.find(str(q[2]))
		if k < 0:
			k = 1
		_mir_ell(q[0], (q[1] as Vector3) * 1.12, Color(k / 255.0, 0, 0), 1, 6)
	for w: Dictionary in P0["墙"]:      # 远处一圈白墙
		if absf(float(w["高"]) - 1.8) < 0.01:
			var a := pt(w["从"])
			var c := pt(w["到"])
			_mir_box((a + c) * 0.5 + Vector3(0, 0.9, 0), Vector3(a.distance_to(c), 1.8, 0.3), atan2(-(c - a).z, (c - a).x), Color("#d8d0be"))
			_mir_box((a + c) * 0.5 + Vector3(0, 1.85, 0), Vector3(a.distance_to(c), 0.2, 0.6), atan2(-(c - a).z, (c - a).x), Color("#6a6f6e"))
	_mir_box(pt([-91.75, -43.9], 0.6), Vector3(0.24, 1.2, 6.5), 0.0, Color("#9c5546"))
	_mir_box(pt([-89.7, -43.9], 3.4), Vector3(4.6, 0.10, 7.2), 0.0, Color("#3a3f48"))
	# 装天的盒子：水里除了岸，别处都映着天
	var lo := Vector3(-126, 0, 22)
	var hi := Vector3(-76, 0, 72)
	for q: Array in [[lo, Vector3(hi.x, 0, lo.z)], [Vector3(hi.x, 0, lo.z), hi], [hi, Vector3(lo.x, 0, hi.z)], [Vector3(lo.x, 0, hi.z), lo]]:
		var up := Vector3(0, 13, 0)
		_mir_quad(q[0], q[1], (q[1] as Vector3) + up, (q[0] as Vector3) + up, Vector3.UP, Color.WHITE, 2)
	_mir_quad(lo + Vector3(0, 13, 0), Vector3(hi.x, 13, lo.z), hi + Vector3(0, 13, 0), Vector3(lo.x, 13, hi.z), Vector3.UP, Color.WHITE, 2)
	_glass = ShaderMaterial.new()
	_glass.shader = preload("res://shaders/3d/town_mirror.gdshader")
	var mi := MeshInstance3D.new()
	mi.name = "mirror"
	_mirror_mi = mi
	_mir.index()
	mi.mesh = _mir.commit()
	tris += (mi.mesh as ArrayMesh).surface_get_array_index_len(0) / 3
	mi.material_override = _glass
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_mir = null


func water_sky(sky: ShaderMaterial) -> void:
	super.water_sky(sky)
	if _pond == null:
		return
	var low: Color = sky.get_shader_parameter("cloud_shadow")
	for k: Array in [["horizon", "sky_hor"], ["mid", "sky_mid"], ["zenith", "sky_top"], ["disc_col", "disc_col"], ["sun_dir", "sun_dir"]]:
		_glass.set_shader_parameter(k[1], sky.get_shader_parameter(k[0]))
		if k[1] != "sky_top":
			_pond.set_shader_parameter(k[1], sky.get_shader_parameter(k[0]))
	_pond.set_shader_parameter("deep", Color(0.13, 0.33, 0.30).lerp(low.darkened(0.5), 0.35))
	_glass.set_shader_parameter("shade", low)


## 倒影一整份：人在院墙外头、离湖远了就不画
func near_lamps(me: Vector3) -> void:
	super.near_lamps(me)
	if _mirror_mi != null:
		var q := Vector2(me.x, -me.z)
		_mirror_mi.visible = Rect2(-121.0, -66.5, 48.0, 48.0).has_point(q) or absf(q.x + 95.0) < 7.0


func light_up(on: float) -> void:
	super.light_up(on)
	if _glass != null:
		_glass.set_shader_parameter("lamps", on)


func _tint_leaves() -> void:
	super._tint_leaves()
	if area != "gongyuan":
		return
	var tones: Dictionary = {
		"haitang": {"spring": [Color("#cf7f95"), Color("#fbd9df")], "autumn": [Color("#8c4a34"), Color("#d98a48")]},
		"ginkgo": {"autumn": [Color("#c48a1e"), Color("#ffd548")], "summer": [Color("#3d6b3f"), Color("#92b455")]},
		"willow": {"spring": [Color("#6f9a58"), Color("#c3d77e")], "autumn": [Color("#8a7a34"), Color("#d8bd58")]},
		"ivy": {"autumn": [Color("#8c2a2c"), Color("#dc5f3a")], "summer": [Color("#2c5a42"), Color("#7ba350")]},
		"maple": {"autumn": [Color("#9a2c2c"), Color("#e8603c")]},
	}
	var a: Array = []
	var c: Array = []
	a.resize(8)
	c.resize(8)
	a.fill(Color("#274f48"))
	c.fill(Color("#6f9450"))
	for f: Array in _foliage:
		var m := f[1] as ShaderMaterial
		var t: Dictionary = tones.get(str(f[2]), {})
		if t.has(_season_now):
			m.set_shader_parameter("leaf", t[_season_now][0])
			m.set_shader_parameter("leaf2", t[_season_now][1])
		var k := LEAF_KINDS.find(str(f[2]))
		if k >= 0 and m.get_shader_parameter("leaf") != null:
			a[k] = m.get_shader_parameter("leaf")
			c[k] = m.get_shader_parameter("leaf2")
	if _glass != null:
		_glass.set_shader_parameter("leaf_a", PackedColorArray(a))
		_glass.set_shader_parameter("leaf_b", PackedColorArray(c))
		_glass.set_shader_parameter("bare", 1.0 if _season_now == "winter" else 0.0)
		_pond.set_shader_parameter("ice", 1.0 if _season_now == "winter" else 0.0)
	for f: Array in _floats:
		(f[0] as Node3D).visible = _season_now != "winter"


## 河那张水面本来铺到对岸老远，这一块的湖底会露出来：只铺到南岸
func _river() -> void:
	super._river()
	if area != "gongyuan":
		return
	var w := get_node("water") as MeshInstance3D
	(w.mesh as PlaneMesh).size = Vector2(300.0, 39.0)
	w.position.z = 1.5


func tick(delta: float, x := 0.0) -> void:
	super.tick(delta, x)
	for f: Array in _floats:
		var n := f[0] as Node3D
		if not n.visible or n.position.distance_squared_to(_eye) > 2500.0:
			continue
		var o: Vector3 = f[1]
		var u := _t * float(f[3]) + o.x
		n.position = o + Vector3(cos(u) * (f[2] as Vector2).x, 0.02 * sin(_t * 1.3 + o.z), sin(u) * (f[2] as Vector2).y)
		if float(f[3]) > 0.0 and (f[2] as Vector2).x > 0.3:
			n.rotation.y = atan2(sin(u) * (f[2] as Vector2).x, cos(u) * (f[2] as Vector2).y) - PI * 0.5
		n.rotation.z = 0.025 * sin(_t * 1.1 + o.x)


# ---------------------------------------------------------------- 岸上的树

func _lake_trees() -> void:
	_mark = true
	for q: Array in [[-100.8, -32.0, 1.25, 0.9], [-92.0, -35.6, 1.10, 0.9], [-89.5, -51.9, 1.30, -0.9], [-100.9, -54.4, 1.15, -0.8], [-113.2, -39.9, 1.25, 0.4], [-107.6, -53.1, 1.10, -0.7]]:
		var p := Vector2(q[0], q[1])
		var to := (Vector2(-101.6, -43.6) - p).normalized()
		willow(pt(p_(p)), q[2], Vector3(to.x, 0, -to.y) * 0.9, 1.9)
		_solid_trunk(p.x, p.y)
		at(Vector3.ZERO, 0.0, func() -> void: _mir_box(pt(p_(p), 1.7), Vector3(0.36, 3.6, 0.36), 0.4, Color("#5d4c3c")))
	_mark = false


static func p_(v: Vector2) -> Array:
	return [v.x, v.y]


# ---------------------------------------------------------------- 亭子

## 六角攒尖的亭子，绿琉璃、金宝顶，站在水里。北边上岸，南边接曲桥，别的四面是美人靠
func _pavilion_on_water() -> void:
	var rc := 2.40                       # 柱子离正中
	var ap := rc * cos(PI / 6.0)
	at(pt(p_(PAV)), PI, func() -> void:
		for i in 6:      # 台子、水里的石柱
			var a := TAU * i / 6.0
			var e := TAU * (i + 1) / 6.0
			var mid := (a + e) * 0.5
			var p := Vector3(sin(a), 0, cos(a)) * 3.05
			var q := Vector3(sin(e), 0, cos(e)) * 3.05
			tri("parkstone", Vector3(0, 0.022, 0), p + Vector3(0, 0.022, 0), q + Vector3(0, 0.022, 0), Vector3.UP)
			var n := Vector3(sin(mid), 0, cos(mid))
			quad("stone", p + Vector3(0, 0.022, 0), q + Vector3(0, 0.022, 0), q - Vector3(0, 0.22, 0), p - Vector3(0, 0.22, 0), n, Color(1.25, 1.22, 1.14))
			_mir_quad(p, q, q - Vector3(0, 0.22, 0), p - Vector3(0, 0.22, 0), n, Color("#bdb6a6"))
			cyl("stone", p * 0.9 + Vector3(0, -0.95, 0), 0.15, 0.15, 0.80, 7)
		_poly_here2("flagstone", 1.25, 0.026)
		for i in 6:
			var a := TAU * i / 6.0 + PI / 6.0
			var p := Vector3(sin(a), 0, cos(a)) * rc
			lathe(p, [[0.21, 0.0], [0.23, 0.07], [0.17, 0.16], [0.16, 0.18]], PALE_STONE, 10)
			cyl("c", p + Vector3(0, 0.18, 0), 0.115, 0.105, 2.72, 10, PILLAR)
			_mir_box(p + Vector3(0, 1.45, 0), Vector3(0.24, 2.9, 0.24), a, PILLAR)
			solid(p.x - 0.14, p.x + 0.14, p.z - 0.14, p.z + 0.14, 2.5)
		for i in 6:
			at(Vector3.ZERO, TAU * i / 6.0, func() -> void:
				var w := rc * 0.5
				at(Vector3(0, 0, ap), 0.0, func() -> void:
					_fair_painted(-w, w, 2.56, 2.86, 0.0, 0.15, 1.2)
					bx("c", -w - 0.04, w + 0.04, 2.90, 3.00, -0.11, 0.11, EAVE_G)
					_mir_box(Vector3(0, 2.75, 0), Vector3(rc, 0.34, 0.16), 0.0, Color("#3b6f74"))
					# 挂落：枋子底下一道细花格
					var lat := Color("#8f2e2a")
					for y: float in [2.50, 2.24]:
						bx("c", -w + 0.10, w - 0.10, y - 0.018, y + 0.018, -0.02, 0.02, lat)
					for k in 9:
						var x := lerpf(-w + 0.12, w - 0.12, k / 8.0)
						bx("c", x - 0.014, x + 0.014, 2.24 if k % 2 == 0 else 2.36, 2.50, -0.015, 0.015, lat)
						if k < 8:
							var x1 := lerpf(-w + 0.12, w - 0.12, (k + 1) / 8.0)
							bx("c", x, x1, 2.355, 2.38, -0.012, 0.012, lat)
					for s: float in [-1.0, 1.0]:      # 雀替
						prism([Vector2(s * (w - 0.10), 2.22), Vector2(s * (w - 0.10), 1.96), Vector2(s * (w - 0.42), 2.22)], -0.03, 0.03, EAVE_G)
					if i == 0:
						board("静波亭", 0.0, 2.98, 1.02, 0.36, 0.20, BOARD, Color("#f0d690"), 0.0062, FAIR_GOLD)
						return
					if i == 3:
						return
					# 美人靠：坐板，往外探的弯靠背
					bx("c", -w + 0.10, w - 0.10, 0.40, 0.46, -0.34, 0.04, Color("#a5713f"))
					bx("c", -w + 0.10, w - 0.10, 0.04, 0.40, -0.06, 0.0, Color("#8f2e2a"))
					for k in 8:
						var x := lerpf(-w + 0.18, w - 0.18, k / 7.0)
						rod([Vector3(x, 0.44, 0.0), Vector3(x, 0.64, 0.10), Vector3(x, 0.84, 0.16), Vector3(x, 0.94, 0.14)], 0.015, PILLAR, 4)
					bx("c", -w + 0.06, w - 0.06, 0.92, 0.98, 0.10, 0.20, PILLAR)
					_mir_box(Vector3(0, 0.5, 0.06), Vector3(rc - 0.2, 0.9, 0.1), 0.0, Color("#96352d"))
					solid(-w, w, -0.36, 0.18, 0.9))
				_hex_roof(3.55, 3.02, 2.55, 0.55))
		lathe(Vector3(0, 5.50, 0), [[0.26, 0.0], [0.30, 0.08], [0.16, 0.16], [0.24, 0.34], [0.22, 0.52], [0.08, 0.66], [0.05, 0.82], [0.0, 0.90]], FAIR_GOLD, 12)
		_mir_ell(Vector3(0, 5.9, 0), Vector3(0.24, 0.45, 0.24), FAIR_GOLD, 0)
		# 石桌石凳，桌上一盘棋
		lathe(Vector3.ZERO, [[0.24, 0.0], [0.17, 0.10], [0.16, 0.56], [0.50, 0.62], [0.52, 0.70], [0.0, 0.705]], Color("#b9b2a2"), 14)
		small(func() -> void:
			bx("flat", -0.24, 0.24, 0.705, 0.715, -0.24, 0.24, Color("#d8c49a"))
			for k in 9:
				cyl("c", Vector3(-0.18 + 0.12 * (k % 4), 0.715, -0.16 + 0.15 * (k / 4)), 0.032, 0.032, 0.02, 8, [Color("#a8322c"), Color("#2b2a33")][k % 2]))
		for k in 4:
			var a := TAU * k / 4.0 + PI / 4.0
			lathe(Vector3(sin(a) * 0.95, 0, cos(a) * 0.95), [[0.15, 0.0], [0.20, 0.14], [0.20, 0.28], [0.16, 0.42], [0.0, 0.425]], Color("#c4bdad"), 10)
		solid(-0.5, 0.5, -0.5, 0.5, 0.7)
		red_lamp(Vector3(0, 2.42, 0), 1.0)
		_add_lamp(Vector3(0, 2.3, 0), Color(1.0, 0.74, 0.44), 7.5, 1.7, 0.15))
	mir_lamp(pt(p_(PAV), 2.4), Color("#ff9a58"))


func _poly_here2(key: String, rad: float, y: float) -> void:
	for i in 12:
		var a := TAU * i / 12.0
		var e := TAU * (i + 1) / 12.0
		tri(key, Vector3(0, y, 0), Vector3(sin(a) * rad, y, cos(a) * rad), Vector3(sin(e) * rad, y, cos(e) * rad), Vector3.UP)


func _eave_bulb(g: Vector3, k: int) -> void:
	ell(g, Vector3(0.04, 0.055, 0.04), [Color("#ffd98a"), Color("#ffb46a")][k % 2], 6, 4, "glow")
	halo(g, 0.24, Color(1.0, 0.76, 0.42), 0.5)
	mir_lamp(frame * g, Color("#ffc56e"), 0.055, 0.16)


## 六角顶的一面：檐口离正中 out（顺着这一面），檐口高 h，升 rise，两只角翘 lift
func _hex_roof(out: float, h: float, rise: float, lift: float) -> void:
	var t := tan(PI / 6.0)
	var d0 := out * cos(PI / 6.0)
	var p := func(u: float, v: float) -> Vector3:      # u -1..1 横着，v 0 檐口 1 尖上
		var d := d0 * (1.0 - v)
		var e := pow(absf(u), 3.0) * pow(1.0 - v, 2.0)
		return Vector3(u * d * t * (1.0 + 0.05 * e), h + rise * (0.34 * v + 0.66 * v * v) + lift * e, d + 0.24 * e)
	var nv := 5
	var us := [-1.0, -0.72, -0.36, 0.0, 0.36, 0.72, 1.0]
	var tk := along("glazed")
	for j in nv:
		for i in us.size() - 1:
			var a: Vector3 = p.call(us[i], float(j) / nv)
			var b2: Vector3 = p.call(us[i + 1], float(j) / nv)
			var c: Vector3 = p.call(us[i + 1], float(j + 1) / nv)
			var d: Vector3 = p.call(us[i], float(j + 1) / nv)
			var n := (b2 - a).cross(d - a).normalized()
			n = n if n.y > 0.0 else -n
			if j < nv - 1:
				quad(tk, a, b2, c, d, n)
			elif i % 2 == 0 or true:
				tri(tk, a, b2, d, n)
			if i % 2 == 0:
				var b3: Vector3 = p.call(us[i + 2] if i + 2 < us.size() else 1.0, float(j) / nv)
				var c3: Vector3 = p.call(us[i + 2] if i + 2 < us.size() else 1.0, float(j + 1) / nv)
				_mir_quad(a, b3, c3, d, n, Color("#4f8570"))
			if j == 0:      # 檐口的滴水、望板
				var dn := Vector3(0, -0.11, 0)
				quad("c", a, b2, b2 + dn, a + dn, Vector3.BACK, FAIR_GOLD.darkened(0.12))
				var ia := Vector3(a.x * 0.70, h - 0.02, a.z * 0.70)
				var ib := Vector3(b2.x * 0.70, h - 0.02, b2.z * 0.70)
				quad("c", a + dn, b2 + dn, ib, ia, Vector3.DOWN, Color("#7d3a30"))
				if i % 2 == 0:
					var b4: Vector3 = p.call(us[i + 2] if i + 2 < us.size() else 1.0, 0.0)
					_mir_quad(a + dn, b4 + dn, Vector3(b4.x * 0.7, h, b4.z * 0.7), ia, Vector3.DOWN, Color("#7d3a30"))
	for k in 9:      # 瓦垄
		var u0 := -0.92 + 1.84 * k / 8.0
		var x0 := u0 * d0 * t
		var top := clampf(1.0 - absf(u0), 0.06, 0.96)
		var steps := 3 if top > 0.45 else 2
		for j in steps:
			var v0 := top * j / steps
			var v1 := top * (j + 1) / steps
			var a: Vector3 = p.call(clampf(x0 / (d0 * (1.0 - v0) * t), -1, 1), v0)
			var c: Vector3 = p.call(clampf(x0 / maxf(d0 * (1.0 - v1) * t, 0.01), -1, 1), v1)
			var n := Vector3(0, a.z - c.z, c.y - a.y).normalized()
			var w := Vector3(0.05, 0, 0)
			var l := n * 0.06
			quad(tk + "~", a - w, a + l, c + l, c - w, Vector3(-0.7, n.y * 0.7, n.z * 0.7))
			quad(tk + "~", a + w, a + l, c + l, c + w, Vector3(0.7, n.y * 0.7, n.z * 0.7))
	for k in 7:      # 檐口一圈彩灯，晚上水里也有一圈
		var g: Vector3 = (p.call(-0.9 + 0.3 * k, 0.0) as Vector3) + Vector3(0, -0.15, 0.03)
		_eave_bulb(g, k)
	for k in 4:
		_eave_bulb((p.call(1.0, 0.16 + 0.19 * k) as Vector3) + Vector3(0, 0.17, 0), k)
	var ridge: Array = []
	for j in 7:
		ridge.append((p.call(1.0, pow(j / 6.0, 1.3)) as Vector3) + Vector3(0, 0.06, 0))
	var head: Vector3 = ridge[0]
	ridge.push_front(head + Vector3(head.x, 0, head.z).normalized() * 0.16 + Vector3(0, 0.13, 0))
	rod(ridge, 0.065, FAIR_GOLD.darkened(0.08), 6)
	for j in 2:
		ell((ridge[1] as Vector3).lerp(ridge[3], 0.25 + 0.45 * j) + Vector3(0, 0.12, 0), Vector3(0.05, 0.10, 0.05), FAIR_GOLD, 6, 4)


# ---------------------------------------------------------------- 曲桥

## 四段拐直角的石板桥，白石栏杆只到膝盖：走到当中，四面都是荷叶
func _zigzag() -> void:
	at(Vector3.ZERO, 0.0, func() -> void:
		var decks: Array = DECKS.slice(1, 5)
		for r_: Rect2 in decks:
			bx("parkstone", r_.position.x, r_.end.x, -0.20, 0.018, -r_.end.y, -r_.position.y)
			_mir_box(pt(p_(r_.get_center()), -0.10), Vector3(r_.size.x, 0.20, r_.size.y), 0.0, Color("#aba18c"))
		for q: Array in [[-107.3, -39.2], [-105.9, -39.2], [-107.3, -41.2], [-105.9, -41.2], [-109.3, -39.9], [-108.9, -44.0], [-110.3, -42.0], [-110.3, -39.9], [-111.6, -43.9], [-111.6, -42.7]]:
			cyl("stone", pt(q, -1.0), 0.13, 0.13, 0.84, 7)
		# 栏杆顺着桥两边走一圈
		var left: Array = [[-107.5, -37.6], [-107.5, -39.7], [-110.5, -39.7], [-110.5, -42.5], [-112.3, -42.5]]
		var right: Array = [[-105.7, -37.6], [-105.7, -41.5], [-108.7, -41.5], [-108.7, -44.3], [-112.0, -44.3]]
		for line: Array in [left, right]:
			for i in line.size() - 1:
				_low_rail(line[i], line[i + 1]))


func _low_rail(a: Array, c: Array) -> void:
	var p := pt(a)
	var q := pt(c)
	var run := p.distance_to(q)
	at(p, atan2(-(q - p).z, (q - p).x), func() -> void:
		var n := maxi(1, roundi(run / 1.15))
		for i in n + 1:
			var x := run * i / n
			bx("c", x - 0.065, x + 0.065, -0.06, 0.60, -0.065, 0.065, PALE_STONE)
			lathe(Vector3(x, 0.60, 0), [[0.045, 0.0], [0.075, 0.05], [0.06, 0.13], [0.0, 0.17]], PALE_STONE, 7)
		bx("c", 0.0, run, 0.44, 0.52, -0.045, 0.045, PALE_STONE)
		bx("c", 0.0, run, 0.06, 0.34, -0.022, 0.022, PALE_STONE.darkened(0.10))
		_mir_box(Vector3(run * 0.5, 0.28, 0), Vector3(run, 0.5, 0.06), 0.0, PALE_STONE.darkened(0.05))
		solid(0.0, run, -0.06, 0.06, 0.6))


# ---------------------------------------------------------------- 荷塘

func _lotus_deck() -> void:
	at(Vector3.ZERO, 0.0, func() -> void:
		var d: Rect2 = DECKS[5]
		var wood_ := [Color("#a5825f"), Color("#98764f"), Color("#b08f6a")]
		for k in 18:
			var x := d.position.x + k * 0.30
			bx("c", x, x + 0.28, -0.08, 0.020, -d.end.y, -d.position.y, wood_[k % 3])
		for q: Array in [[-111.2, -50.2], [-109.2, -50.2], [-107.2, -50.2], [-107.2, -47.0], [-109.0, -47.0], [-107.2, -48.6]]:
			cyl("c", pt(q, -1.0), 0.09, 0.09, 1.78, 7, Color("#6b5340"))
		for line: Array in [[[-109.0, -47.0], [-107.2, -47.0]], [[-107.2, -47.0], [-107.2, -50.2]], [[-107.2, -50.2], [-111.2, -50.2]]]:
			for y: float in [0.38, 0.68]:
				_rope(pt(line[0], y), pt(line[1], y))
			var a := pt(line[0])
			var c := pt(line[1])
			solid(minf(a.x, c.x) - 0.06, maxf(a.x, c.x) + 0.06, minf(a.z, c.z) - 0.06, maxf(a.z, c.z) + 0.06, 0.7)
		# 画荷花的小马扎、一块讲荷花的木牌
		prop("stool", pt([-108.2, -47.9]), 0.4))
	stand(-112.2, -46.5, 0.9, 0.3, func() -> void:
		for x: float in [-0.4, 0.4]:
			bx("c", x - 0.04, x + 0.04, 0.0, 1.0, -0.04, 0.04, Color("#6b5340"))
		bc("c", Vector3(0, 1.02, 0.02), Vector3(1.05, 0.05, 0.62), 0.0, 0.7, Color("#8a5f3e"))
		at(Vector3(0, 1.055, 0.03), 0.0, func() -> void:
			bc("flat", Vector3.ZERO, Vector3(0.95, 0.012, 0.52), 0.0, 0.7, Color("#f2ecdd"))
			bc("flat", Vector3(-0.25, 0.01, 0.0), Vector3(0.34, 0.012, 0.36), 0.0, 0.7, Color("#8fb89a"))
			bc("flat", Vector3(-0.25, 0.02, 0.0), Vector3(0.16, 0.012, 0.16), 0.5, 0.7, Color("#e59aab"))
			for k in 4:
				bc("flat", Vector3(0.2, 0.09 - k * 0.055, -0.11 + k * 0.068), Vector3(0.38 - 0.05 * (k % 2), 0.008, 0.02), 0.0, 0.7, Color("#6b6a68")))
		solid(-0.5, 0.5, -0.25, 0.25, 1.0))


func _rope(a: Vector3, c: Vector3) -> void:
	rod([a, a.lerp(c, 0.5) - Vector3(0, 0.07, 0), c], 0.022, Color("#c8b68c"), 5)


## 荷叶、荷花。夏天一塘，春天刚冒小圆叶，秋天枯了半塘，冬天冰里插着几根杆
func _lotus_bed() -> void:
	var p := lake_shape()
	var spots: Array = []
	var rng := RandomNumberGenerator.new()
	rng.seed = 41
	for i in 900:
		var q := Vector2(rng.randf_range(-112.3, -100.2), rng.randf_range(-53.2, -37.8))
		# 西南角最密，往湖心散开
		var thick := 1.0 - smoothstep(5.0, 9.5, q.distance_to(Vector2(-108.6, -46.6)))
		if rng.randf() > thick or not Geometry2D.is_point_in_polygon(q, p) or on_deck(q, 0.42):
			continue
		if spots.any(func(s: Vector2) -> bool: return s.distance_to(q) < 0.62):
			continue
		spots.append(q)
	at(Vector3.ZERO, 0.0, func() -> void:
		season_only(["summer"], func() -> void:
			for i in spots.size():
				var s: Vector2 = spots[i]
				if i % 3 == 2:
					_pad(pt(p_(s), WY + 0.018), rng.randf_range(0.26, 0.42), rng.randf() * TAU, i)
				else:
					_lotus_leaf(pt(p_(s), WY), rng.randf_range(0.36, 0.60), rng.randf_range(0.35, 0.95), rng.randf() * TAU, i)
				if i % 4 == 1:
					_lotus_flower(pt([s.x + 0.25, s.y + 0.22], WY), rng.randf_range(0.75, 1.20), rng.randf_range(0.20, 0.28), i))
		season_only(["spring"], func() -> void:
			for i in spots.size():
				if i % 2 == 0:
					_pad(pt(p_(spots[i]), WY + 0.018), rng.randf_range(0.14, 0.28), rng.randf() * TAU, i)
				if i % 5 == 0:      # 小荷才露尖尖角
					var q := pt([(spots[i] as Vector2).x + 0.3, (spots[i] as Vector2).y], WY)
					rod([q, q + Vector3(0.03, 0.34, 0)], 0.012, Color("#7fa05a"), 3)
					ell(q + Vector3(0.03, 0.42, 0), Vector3(0.035, 0.12, 0.035), Color("#8fb35a"), 6, 4))
		season_only(["autumn"], func() -> void:
			for i in spots.size():
				if i % 3 == 0:
					_pad(pt(p_(spots[i]), WY + 0.018), rng.randf_range(0.24, 0.40), rng.randf() * TAU, i, [Color("#a08a4a"), Color("#8a7340")])
				elif i % 3 == 1:
					_dry_leaf(pt(p_(spots[i]), WY), rng.randf_range(0.4, 0.8), rng.randf() * TAU, i))
		season_only(["winter"], func() -> void:
			for i in spots.size():
				if i % 5 == 0:
					_dry_leaf(pt(p_(spots[i]), WY), rng.randf_range(0.3, 0.6), rng.randf() * TAU, i * 2 + 1)))


const LEAF_G: Array[Color] = [Color("#3f8060"), Color("#4f9168"), Color("#68a56a"), Color("#2f6f58")]

## 立在水上的一张荷叶：碗似的，边上有起伏，正面一道一道的筋
func _lotus_leaf(p: Vector3, rad: float, h: float, a0: float, i: int) -> void:
	var c := p + Vector3(0, h, 0)
	var tip := Vector3(sin(a0), 0, cos(a0)) * 0.16
	rod([p - Vector3(tip.x, 0.1, tip.z) * 0.6, c - Vector3(0, 0.02, 0)], 0.014, Color("#6f8f52"), 3)
	var seg := 10
	var base := LEAF_G[i % 4]
	var rim: Array = []
	for k in seg:
		var a := a0 + TAU * k / seg
		var lift := 0.20 + 0.10 * sin(a * 3.0 + i) + tip.dot(Vector3(cos(a), 0, sin(a))) * 1.1
		rim.append(c + Vector3(cos(a) * rad, rad * lift, sin(a) * rad))
	for k in seg:
		var q: Vector3 = rim[k]
		var w: Vector3 = rim[(k + 1) % seg]
		var n := (w - c).cross(q - c).normalized()
		n = n if n.y > 0.0 else -n
		tri("c", c, q, w, n, base.lightened(0.10) if k % 2 else base)
		tri("c", c, q, w, -n, base.lerp(Color("#a9bf7a"), 0.45))


## 贴着水的圆叶，缺一个口
func _pad(p: Vector3, rad: float, a0: float, i: int, cols: Array = []) -> void:
	var col: Color = cols[i % cols.size()] if not cols.is_empty() else LEAF_G[(i + 1) % 4].lightened(0.06)
	for k in 8:
		var a := a0 + 0.25 + (TAU - 0.5) * k / 8.0
		var e := a0 + 0.25 + (TAU - 0.5) * (k + 1) / 8.0
		tri("c", p, p + Vector3(cos(a) * rad, 0, sin(a) * rad), p + Vector3(cos(e) * rad, 0, sin(e) * rad), Vector3.UP, col.lightened(0.07) if k % 2 else col)


func _lotus_flower(p: Vector3, h: float, s: float, i: int) -> void:
	var c := p + Vector3(0, h, 0)
	rod([p - Vector3(0, 0.1, 0), c], 0.012, Color("#6f8f52"), 3)
	var pink: Color = [Color("#f0a3b4"), Color("#f7d3d9"), Color("#e77f98")][i % 3]
	if i % 12 == 1:      # 花苞
		lathe(c - Vector3(0, 0.03, 0), [[0.03, 0.0], [0.085, 0.08], [0.07, 0.18], [0.0, 0.30]], pink.darkened(0.06), 7)
		return
	if i % 12 == 5:      # 莲蓬
		lathe(c - Vector3(0, 0.02, 0), [[0.02, 0.0], [0.09, 0.09], [0.10, 0.11], [0.0, 0.112]], Color("#9ab05a"), 9)
		return
	for ring: Array in [[8, 1.0, 0.22, 0.0], [7, 0.78, 0.62, 0.4]]:
		for k in int(ring[0]):
			var a := TAU * k / int(ring[0]) + float(ring[3]) + i
			var d := Vector3(cos(a), 0, sin(a))
			var t := Vector3(-d.z, 0, d.x)
			var r0 := s * float(ring[1])
			var tip := c + d * r0 * (1.0 - float(ring[2]) * 0.45) + Vector3(0, r0 * (0.35 + float(ring[2])), 0)
			var mid := c + d * r0 * 0.56 + Vector3(0, r0 * (0.10 + float(ring[2]) * 0.45), 0)
			var n := (d * float(ring[2]) * -1.0 + Vector3.UP).normalized()
			for e: float in [1.0, -1.0]:
				var col := pink.lightened(0.28) if e > 0.0 else pink
				tri("c", c, mid + t * r0 * 0.27, mid - t * r0 * 0.27, n * e, col)
				tri("c", mid + t * r0 * 0.27, tip, mid - t * r0 * 0.27, n * e, col.darkened(0.07) if e > 0.0 else pink)
	ell(c + Vector3(0, s * 0.20, 0), Vector3(0.05, 0.05, 0.05), Color("#f0c850"), 6, 4)


## 枯荷：杆子折了，叶子耷拉着
func _dry_leaf(p: Vector3, h: float, a: float, i: int) -> void:
	var d := Vector3(cos(a), 0, sin(a))
	var k := p + Vector3(0, h, 0) + d * 0.08
	var e := k + d * 0.22 - Vector3(0, h * 0.34, 0)
	rod([p - Vector3(0, 0.1, 0), k, e], 0.012, Color("#7a6238"), 3)
	if i % 2 == 0:
		for j in 6:
			var b0 := TAU * j / 6.0
			var b1 := TAU * (j + 1) / 6.0
			var q := e + Vector3(cos(b0) * 0.17, -0.20 - 0.05 * (j % 2), sin(b0) * 0.17)
			var w := e + Vector3(cos(b1) * 0.17, -0.20 - 0.05 * ((j + 1) % 2), sin(b1) * 0.17)
			tri("c", e, q, w, Vector3(cos(b0 + 0.5), 0.4, sin(b0 + 0.5)).normalized(), [Color("#8a6a3a"), Color("#a5834a")][j % 2])


# ---------------------------------------------------------------- 小码头、鸭子船

func _duck_pier() -> void:
	at(Vector3.ZERO, 0.0, func() -> void:
		var d: Rect2 = DECKS[6]
		for k in 15:
			var z := -d.end.y + k * 0.35
			bx("c", d.position.x, d.end.x, -0.08, 0.020, z, z + 0.32, [Color("#a5825f"), Color("#98764f"), Color("#b08f6a")][k % 3])
		for y: float in [-36.4, -34.4, -32.9]:
			for x: float in [-97.9, -96.1]:
				cyl("c", pt([x, y], -1.0), 0.09, 0.09, 1.55, 7, Color("#6b5340"))
				lathe(pt([x, y], 0.55), [[0.12, 0.0], [0.12, 0.05], [0.0, 0.07]], Color("#f2e9d6"), 8)
		_mir_box(pt([-97.0, -34.6], -0.04), Vector3(2.0, 0.12, 3.6), 0.0, Color("#8f7050"))
		for x: float in [-97.9, -96.1]:
			_rope(pt([x, -36.4], 0.48), pt([x, -34.4], 0.48)))
	# 棚子底下的售票台：牌子上写着价钱
	stand(-99.3, -31.7, -0.05, 1.0, func() -> void:
		for s: float in [-1.0, 1.0]:
			pole(Vector3(s * 0.75, 0, -0.35), 0.035, 2.35, Color("#f2e9d6"), 0.035, 6)
			pole(Vector3(s * 0.75, 0, 0.35), 0.035, 2.20, Color("#f2e9d6"), 0.035, 6)
		awning(-0.95, 0.95, 2.18, -0.55, 0.62, 0.30, [Color("#2e8b7a"), Color("#f2e9d6")], 0.24)
		bx("c", -0.70, 0.70, 0.0, 0.86, -0.28, 0.12, Color("#3f8a80"))
		bx("c", -0.76, 0.76, 0.86, 0.91, -0.32, 0.18, Color("#f2e9d6"))
		era_only(["now"], func() -> void: scan(Vector3(0.0, 0.17, 0.125), 0.20))
		board(pick({"old": "鸭子船 半小时五角", "mil": "鸭子船 半小时十元", "now": "鸭子船 半小时三十"}), 0.0, 0.48, 1.20, 0.36, 0.13, Color("#f2e9d6"), Color("#a8342c"), 0.0042, Color("#2e8b7a"))
		small(func() -> void:
			bx("c", -0.50, -0.22, 0.91, 1.00, -0.18, 0.02, Color("#a8342c"))
			prop("thermos_old", Vector3(0.52, 0.91, -0.10), 0.3, 0.8)
			for k in 3:      # 挂着的救生圈
				_ring("c", Vector3(-0.5 + k * 0.5, 1.62, -0.36), 0.20, 0.05))
		solid(-0.85, 0.85, -0.45, 0.45, 2.4))
	for q: Array in [[-95.1, -35.4, 0.35, 0], [-98.95, -35.7, 2.85, 1], [-95.2, -33.9, 0.2, 2]]:      # 拴着的
		duck_boat(Vector3(q[0], WY, -float(q[1])), q[2], q[3], Vector2(0.03, 0.02), 0.5)
	duck_boat(pt([-100.4, -46.2], WY), 0.0, 3, Vector2(3.6, 2.2), 0.085)      # 湖心慢慢转的两只
	duck_boat(pt([-98.6, -41.2], WY), 0.0, 1, Vector2(2.0, 1.5), -0.10)
	for q: Array in [[-103.6, -45.4, 0], [-103.1, -45.9, 1], [-104.0, -46.1, 2]]:      # 一家子真鸭子
		_little_duck(pt([q[0], q[1]], WY), q[2])


## 脚蹬的鸭子船：鸭头朝 +X，里头并排两个座。一只一个节点，漂在 tick 里
func duck_boat(p: Vector3, yaw: float, kind: int, sway_: Vector2, pace: float) -> void:
	var body: Color = [Color("#f5c542"), Color("#f4efe4"), Color("#ef9db0"), Color("#6fb7a8")][kind]
	nested(func() -> void:
		var keep := frame
		frame = Transform3D.IDENTITY
		# 两只浮筒连着的身子
		var prof: Array = [[-1.15, 0.30, 0.34], [-0.95, 0.56, 0.46], [-0.4, 0.66, 0.50], [0.3, 0.66, 0.50], [0.85, 0.52, 0.52], [1.15, 0.22, 0.56]]
		for i in prof.size() - 1:
			var a: Array = prof[i]
			var c: Array = prof[i + 1]
			for s: float in [1.0, -1.0]:
				var p0 := Vector3(a[0], -0.10, s * float(a[1]) * 0.72)
				var p1 := Vector3(c[0], -0.10, s * float(c[1]) * 0.72)
				var m0 := Vector3(a[0], 0.16, s * float(a[1]))
				var m1 := Vector3(c[0], 0.16, s * float(c[1]))
				var t0 := Vector3(a[0], a[2], s * float(a[1]) * 0.86)
				var t1 := Vector3(c[0], c[2], s * float(c[1]) * 0.86)
				quad("enamel", p0, p1, m1, m0, Vector3(0, -0.4, s).normalized(), body.darkened(0.14))
				quad("enamel", m0, m1, t1, t0, Vector3(0, 0.3, s).normalized(), body)
			quad("enamel", Vector3(a[0], a[2], -float(a[1]) * 0.86), Vector3(c[0], c[2], -float(c[1]) * 0.86), Vector3(c[0], c[2], float(c[1]) * 0.86), Vector3(a[0], a[2], float(a[1]) * 0.86), Vector3.UP, body.lightened(0.10))
		quad("enamel", Vector3(-1.15, -0.10, -0.22), Vector3(-1.15, -0.10, 0.22), Vector3(-1.15, 0.34, 0.26), Vector3(-1.15, 0.34, -0.26), Vector3(-1, 0, 0), body)
		tri("enamel", Vector3(-1.10, 0.34, -0.24), Vector3(-1.10, 0.34, 0.24), Vector3(-1.52, 0.66, 0.0), Vector3(-0.5, 0.8, 0), body)      # 翘尾巴
		tri("enamel", Vector3(-1.10, 0.20, -0.22), Vector3(-1.10, 0.20, 0.22), Vector3(-1.52, 0.66, 0.0), Vector3(-0.8, -0.5, 0), body.darkened(0.12))
		for s: float in [-1.0, 1.0]:      # 翅膀
			ell(Vector3(-0.25, 0.36, s * 0.62), Vector3(0.52, 0.17, 0.09), body.lightened(0.16), 9, 5, "enamel")
		lathe(Vector3(0.98, 0.42, 0), [[0.26, 0.0], [0.17, 0.22], [0.15, 0.52], [0.20, 0.66]], body, 10, "enamel")
		ell(Vector3(1.03, 1.18, 0), Vector3(0.29, 0.27, 0.25), body, 11, 8, "enamel")
		ell(Vector3(1.36, 1.12, 0), Vector3(0.20, 0.055, 0.13), Color("#e8763a"), 8, 5, "enamel")
		for s: float in [-1.0, 1.0]:
			ell(Vector3(1.17, 1.26, s * 0.195), Vector3(0.05, 0.065, 0.03), Color("#23202a"), 7, 5, "enamel")
			ell(Vector3(1.19, 1.285, s * 0.22), Vector3.ONE * 0.016, Color.WHITE, 4, 3, "flat")
		bx("c", -0.62, 0.52, 0.50, 0.56, -0.44, 0.44, Color("#8a5f3e"))      # 座
		bx("c", -0.66, -0.56, 0.56, 0.92, -0.44, 0.44, Color("#d9485f") if kind != 2 else Color("#2e8b7a"))
		for q: Array in [[-0.72, -0.50], [-0.72, 0.50], [0.58, -0.50], [0.58, 0.50]]:
			rod([Vector3(q[0], 0.44, q[1]), Vector3(q[0], 1.72, q[1])], 0.02, Color("#f2e9d6"), 5)
		for s: float in [1.0, -1.0]:      # 凉篷
			quad("c", Vector3(-0.86, 1.70, s * 0.62), Vector3(0.72, 1.70, s * 0.62), Vector3(0.72, 1.90, 0), Vector3(-0.86, 1.90, 0), Vector3(0, 0.95, s * 0.3), [Color("#d9485f"), Color("#2e8b7a"), Color("#f4efe4"), Color("#f4efe4")][kind])
			quad("c", Vector3(-0.86, 1.69, s * 0.62), Vector3(0.72, 1.69, s * 0.62), Vector3(0.72, 1.89, 0), Vector3(-0.86, 1.89, 0), Vector3(0, -0.95, -s * 0.3), Color("#b8ae98"))
		rod([Vector3(0.36, 0.5, 0), Vector3(0.28, 0.86, 0)], 0.018, IRON, 4)
		var n := Node3D.new()
		n.name = "duck_boat"
		n.position = p
		n.rotation.y = yaw
		frame = keep
		add_child(n)
		super_commit(n)
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			m.visibility_range_end = 46.0
		_floats.append([n, p, sway_, pace]))
	at(p, yaw, func() -> void:      # 影子在水里
		if sway_.x > 0.3:
			return
		_mir_ell(Vector3(0, 0.25, 0), Vector3(1.1, 0.35, 0.6), body, 0)
		_mir_ell(Vector3(1.05, 1.0, 0), Vector3(0.28, 0.5, 0.25), body, 0)
		_mir_box(Vector3(-0.07, 1.8, 0), Vector3(1.5, 0.12, 1.2), 0.0, Color("#c87a72")))


func _little_duck(p: Vector3, i: int) -> void:
	nested(func() -> void:
		var keep := frame
		frame = Transform3D.IDENTITY
		var s := 1.0 if i == 0 else 0.55
		var c := Color("#8f6f4a") if i == 0 else Color("#e8c95a")
		ell(Vector3(0, 0.05, 0) * s, Vector3(0.20, 0.10, 0.12) * s, c, 8, 5)
		ell(Vector3(0.17, 0.20, 0) * s, Vector3(0.075, 0.07, 0.065) * s, Color("#2f6f58") if i == 0 else c, 7, 5)
		ell(Vector3(0.27, 0.19, 0) * s, Vector3(0.05, 0.015, 0.03) * s, Color("#e8a03a"), 5, 3)
		rod([Vector3(0.10, 0.10, 0) * s, Vector3(0.15, 0.18, 0) * s], 0.035 * s, Color("#f2ecdd"), 5)
		var n := Node3D.new()
		n.name = "duck"
		n.position = p
		frame = keep
		add_child(n)
		super_commit(n)
		for m: MeshInstance3D in n.find_children("*", "MeshInstance3D", true, false):
			m.visibility_range_end = 24.0
			m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_floats.append([n, p, Vector2(1.3, 0.9), 0.16]))


# ---------------------------------------------------------------- 冬天

## 湖冻上了：冰车、插着小旗的一圈绳子，鸭子船都拖上岸扣着
func _ice_fun() -> void:
	var from := get_child_count()
	season_only(["winter"], func() -> void:
		for q: Array in [[-96.2, -38.6, 0.4], [-97.6, -39.6, 1.9], [-99.6, -37.7, -0.7]]:
			at(pt([q[0], q[1]], WY), q[2], func() -> void:      # 冰车：一把小椅子钉在两根铁条上
				for s: float in [-0.18, 0.18]:
					bx("c", -0.34, 0.34, 0.03, 0.08, s - 0.02, s + 0.02, IRON)
				bx("c", -0.30, 0.30, 0.14, 0.18, -0.24, 0.24, Color("#a5713f"))
				bx("c", -0.30, -0.26, 0.18, 0.52, -0.24, 0.24, Color("#d9485f") if float(q[2]) > 0.0 else Color("#2e8b7a"))
				for s: float in [-0.14, 0.14]:
					bx("c", -0.26, 0.26, 0.08, 0.14, s - 0.03, s + 0.03, Color("#8a5f3e"))
				rod([Vector3(0.40, 0.03, 0.30), Vector3(-0.1, 0.05, 0.36)], 0.012, IRON, 4))
		pennants(pt([-95.0, -37.4], 1.1), pt([-103.6, -36.6], 1.1), 0.16, 16)
		for q: Array in [[-95.0, -37.4], [-99.3, -37.0], [-103.6, -36.6]]:
			pole(pt(q, WY), 0.03, 1.5, Color("#d9485f"), 0.025, 6)
		board_ice())
	for i in range(from, get_child_count()):      # 牌子上的字是单独的节点，也只在冬天有
		if get_child(i) is Label3D:
			_by_season.append([get_child(i), ["winter"]])


func board_ice() -> void:
	at(pt([-95.3, -36.0], WY), 2.6, func() -> void:
		pole(Vector3.ZERO, 0.035, 1.5, Color("#8a5f3e"), 0.03, 6)
		era_only(["now"], func() -> void: scan(Vector3(0.0, 0.88, 0.02), 0.22))
		board(pick({"old": "冰车 一角一圈", "mil": "冰车 五元一圈", "now": "冰车 二十一圈"}), 0.0, 1.25, 1.1, 0.34, 0.04, Color("#f2e9d6"), Color("#a8342c"), 0.0046))
