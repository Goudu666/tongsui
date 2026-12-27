extends "res://scripts/world3d/shore3d.gd"
## 放灯的河湾（content/maps/lantern.yaml，宽 30 米）：海河下游拐弯的地方，水面静。天一黑，一河的纸灯顺水往下漂，照出对岸的老房子和一座圆拱桥。
##   0..9 卖灯的摊子、大柳树，11..19 下水的石阶（放灯），20..30 泊着的木船、石凳。
## 走道 z -1.9..1.5，水面 -0.62，对岸 z = -32。

const W := 30.0
const EDGE := -1.9
const S0 := 11.0        ## 石阶左右
const S1 := 19.0
const FAR := -32.0
const TILE := Color("#38404e")
const LIME := Color("#f4ecdc")
const GRANITE := Color("#a8a092")
const LAMP_COL := [Color("#f2482e"), Color("#ffb63e"), Color("#ff7f96")]   ## 纸灯笼：红、黄、粉。夜里一种颜色一种料（发光的颜色是整块料的）
const PAPER := [Color("#ff8f6a"), Color("#ffb85c"), Color("#ff7f94"), Color("#ffe6b0")]


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 88
	look = p_look
	_base_mats()
	extra_mats.merge({
		"flag": [2, "#989792", "#686768", Vector2(0.8, 0.5), 0.9, 1.0, 0.45, 0.14, 0.0],
		"quay": [1, "#8e877b", "#b1a999", Vector2(0.72, 0.30), 0.9, 1.0, 0.5, 0.14, 0.0],
		"greybrick": [1, "#777a80", "#a3a4a4", Vector2(0.36, 0.12), 0.9, 1.0, 0.4, 0.10, 0.0],
	})
	for i in LAMP_COL.size():
		extra_mats["paper%d" % i] = extra_mats["glow"]
		extra_glow["paper%d" % i] = [0.95, "#" + (LAMP_COL[i] as Color).lightened(0.10).to_html(false)]
	_begin()
	_ground()
	part("ground")
	var far := Node3D.new()
	far.name = "far"
	add_child(far)
	_begin()
	_far_bank()
	part_in(far, "bank")
	_begin()
	_bridge(21.0, -19.0)
	part_in(far, "bridge")
	_begin()
	_tower(-7.0, -40.0)
	part_in(far, "tower")
	reflect(far)
	_far_trees()
	var boat := Node3D.new()
	boat.name = "boat"
	add_child(boat)
	_begin()
	_boat(Vector3(24.4, level, -3.9))
	part_in(boat, "hull")
	reflect(boat)
	still_water(-90.0, 120.0, EDGE - 0.02, -90.0)
	float_lamps(430, -26.0, 58.0, EDGE - 1.6, -28.0, 0.30)
	_begin()
	_stall()
	_bench(27.6)
	_posts()
	part("things")
	_begin()
	willow(Vector3(8.7, 0.0, -1.5), 1.0, Vector3(0.7, 0, -1.3))
	willow(Vector3(29.6, 0.0, -1.5), 1.05, Vector3(-0.8, 0, -1.2))
	part("willows")
	_strings()
	_paper_lanterns()
	_leaves()
	Plum.plant(self, [[Vector3(0.6, 0, -1.72), 0.95, 0.3], [Vector3(20.6, 0, -1.72), 1.0, 2.9]])
	fireflies(Vector3(9.0, 1.0, -2.6), 12, 2.6)
	fireflies(Vector3(27.0, 0.9, -2.6), 10, 2.6)
	_dry(Vector3(23.4, level, -4.6), Vector3(25.4, 1.1, -3.2))   # 船篷底下不积雪
	set_look(look)
	_props_in(["winter"], [["snow_heap", Vector3(20.2, 0, -1.4), 0.0, 0.7], ["snow_bank", Vector3(1.2, 0, -1.5), 0.0, 0.7]], [[1.0, 10.6, 0.4], [19.4, 29.0, 0.5]])
	set_season(season)


# ---------------------------------------------------------------- 这一岸

func _ground() -> void:
	bx("flag", -14.0, 44.0, -0.12, 0.0, EDGE + 0.34, 1.5)
	bx("quay", -14.0, 44.0, -3.0, -0.12, EDGE + 0.34, 1.5)
	# 压边的条石，下头是砌到水里的护岸；中间豁开一段石阶
	for s in [[-14.0, S0], [S1, 44.0]]:
		bx("stone", s[0], s[1], -0.14, 0.05, EDGE - 0.05, EDGE + 0.36)
		bx("quay", s[0], s[1], -3.0, -0.14, EDGE, EDGE + 0.36)
	for i in 4:
		var y := -0.17 * (i + 1)
		bx("stone", S0, S1, y - 0.17, y + 0.02, EDGE + 0.34 - 0.36 * (i + 1), EDGE + 0.36 - 0.36 * i)
		bx("quay", S0, S1, -3.0, y - 0.15, EDGE + 0.34 - 0.36 * (i + 1), EDGE + 0.36)
	for x in [S0, S1]:     # 石阶两边的垂带
		prism([Vector2(EDGE + 0.36, 0.10), Vector2(EDGE + 0.36, -1.2), Vector2(EDGE - 1.15, -1.2), Vector2(EDGE - 1.15, -0.52)], -0.16, 0.16, GRANITE, Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3(x, 0, 0)))
	_tufts(0.4, 10.6, EDGE + 0.36, EDGE + 0.6, 14, 0.15)
	_tufts(19.4, 29.6, EDGE + 0.36, EDGE + 0.6, 14, 0.15)


## 岸边矮石墩，穿一条铁链：不挡水
func _posts() -> void:
	var xs := [0.6, 2.7, 4.8, 6.9, 10.6, 19.4, 21.5, 23.6, 25.7, 28.9]
	for x: float in xs:
		b(x - 0.13, x + 0.13, 0.0, 0.52, EDGE + 0.02, EDGE + 0.28, GRANITE)
		ell(Vector3(x, 0.60, EDGE + 0.15), Vector3(0.13, 0.13, 0.13), GRANITE.lightened(0.08), 10, 7)
	for i in xs.size() - 1:
		if absf(xs[i + 1] - xs[i]) < 3.5:
			var a := Vector3(xs[i] + 0.13, 0.42, EDGE + 0.15)
			var c := Vector3(xs[i + 1] - 0.13, 0.42, EDGE + 0.15)
			var pts: Array = []
			for k in 7:
				var t := k / 6.0
				pts.append(a.lerp(c, t) - Vector3(0, 0.55 * t * (1.0 - t), 0))
			rod(pts, 0.016, IRON, 5)


## 卖灯的：一架子纸灯，横杆上挂着一溜
func _stall() -> void:
	var x0 := 3.0
	var x1 := 5.6
	b(x0, x1, 0.62, 0.68, -1.45, -0.75, WOOD_L)
	drape(x0, x1, 0.02, 0.64, -0.74, Color("#37506e"), 8, 1.0, 0.0, 0.02)
	for x in [x0 + 0.05, x1 - 0.05]:
		pole(Vector3(x, 0.0, -1.4), 0.028, 2.3, WOOD, 0.028, 7)
	rod([Vector3(x0 - 0.2, 2.22, -1.4), Vector3(x1 + 0.2, 2.22, -1.4)], 0.024, WOOD, 6)
	rod([Vector3(x0 - 0.1, 1.72, -1.42), Vector3(x1 + 0.1, 1.72, -1.42)], 0.018, WOOD, 6)
	for i in 14:      # 桌上摆着的莲花灯，叠两排
		_paper_lotus(Vector3(x0 + 0.22 + (i % 7) * 0.36, 0.68, -1.22 + (i / 7) * 0.28), 0.15, PAPER[(i * 3) % 4])
	for i in 5:       # 下头那根杆子上的兔子灯、方灯
		var c := Vector3(x0 + 0.35 + i * 0.48, 1.46, -1.42)
		b(c.x - 0.12, c.x + 0.12, c.y - 0.15, c.y + 0.15, c.z - 0.12, c.z + 0.12, WOOD_D)
		bx("glow", c.x - 0.10, c.x + 0.10, c.y - 0.12, c.y + 0.12, c.z - 0.13, c.z + 0.13, PAPER[i % 4])
	bx("c", 5.95, 6.75, 0.62, 1.32, -1.34, -1.28, Color("#f2e9d6"))
	_label("河灯\n两块一盏", Vector3(6.35, 0.99, -1.27), 0.0036, Color("#37506e"))
	pole(Vector3(6.1, 0, -1.33), 0.018, 0.65, WOOD, 0.018, 5)
	pole(Vector3(6.6, 0, -1.33), 0.018, 0.65, WOOD, 0.018, 5)
	prop("stool", Vector3(2.3, 0, -1.2))
	prop("bucket_wood", Vector3(2.72, 0, -1.5), 0.4)
	prop("basket_flat", Vector3(5.66, 0, -1.0), 0.3, 1.25)
	prop("lantern_wood", Vector3(19.75, 0.0, -1.66), 0.25)
	prop("lantern_wood", Vector3(10.35, 0.0, -1.66), -0.2)


func _paper_lotus(at: Vector3, s: float, col: Color) -> void:
	for ring in 2:
		for i in 7:
			var a := TAU * (i + ring * 0.5) / 7.0
			var d := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-d.z, 0, d.x)
			var k := 1.0 - ring * 0.35
			var belly := at + (d * 0.75 * k + Vector3(0, 0.2 + ring * 0.1, 0)) * s
			var tip := at + (d * k + Vector3(0, 0.75 + ring * 0.3, 0)) * s
			var n := (d + Vector3(0, 0.6, 0)).normalized()
			_tri(_tool("glow"), belly - side * 0.34 * k * s, tip, belly + side * 0.34 * k * s, n, col)
			_tri(_tool("glow"), belly - side * 0.34 * k * s, belly + side * 0.34 * k * s, at + d * 0.1 * s, n, col.lightened(0.2))
			_tri(_tool("glow"), belly - side * 0.34 * k * s, belly + side * 0.34 * k * s, tip, -n, col)


func _bench(x: float) -> void:
	for s in [-0.62, 0.62]:
		b(x + s - 0.13, x + s + 0.13, 0.0, 0.38, -1.44, -1.04, GRANITE.darkened(0.1))
	b(x - 0.95, x + 0.95, 0.38, 0.47, -1.50, -0.98, GRANITE.lightened(0.1))


## 泊着的木船：两头翘，当中半截篷，篷里挂一盏灯
func _boat(at: Vector3) -> void:
	var prof := [[-2.6, 0.62, 0.10], [-2.0, 0.42, 0.42], [-1.0, 0.30, 0.62], [0.0, 0.28, 0.66], [1.0, 0.30, 0.62], [2.0, 0.42, 0.42], [2.6, 0.66, 0.10]]
	var st := _tool("c")
	var wood := Color("#6b4a34")
	for i in prof.size() - 1:
		var p: Array = prof[i]
		var q: Array = prof[i + 1]
		for s: float in [-1.0, 1.0]:
			var a := at + Vector3(p[0], p[1], s * p[2])
			var c := at + Vector3(q[0], q[1], s * q[2])
			var d := at + Vector3(q[0], -0.16, s * q[2] * 0.55)
			var e := at + Vector3(p[0], -0.16, s * p[2] * 0.55)
			var n := Vector3(0, -0.3, s).normalized()
			var tone := wood if s > 0.0 else wood.darkened(0.25)
			for t: Array in [[a, c, d], [a, d, e]]:
				_tri(st, t[0], t[1], t[2], n, tone)
				_tri(st, t[0], t[2], t[1], -n, tone.darkened(0.3))
			rod([a, c], 0.035, wood.lightened(0.18), 5)
		var y0: float = 0.06
		_tri(st, at + Vector3(p[0], y0, -p[2] * 0.8), at + Vector3(q[0], y0, -q[2] * 0.8), at + Vector3(q[0], y0, q[2] * 0.8), Vector3.UP, wood.lightened(0.08))
		_tri(st, at + Vector3(p[0], y0, -p[2] * 0.8), at + Vector3(q[0], y0, q[2] * 0.8), at + Vector3(p[0], y0, p[2] * 0.8), Vector3.UP, wood.lightened(0.08))
	var hood := Color("#a08a5e")
	for i in 8:
		var a0 := PI * i / 8.0
		var a1 := PI * (i + 1) / 8.0
		var p0 := Vector3(0, 0.34 + sin(a0) * 0.80, cos(a0) * 0.62)
		var p1 := Vector3(0, 0.34 + sin(a1) * 0.80, cos(a1) * 0.62)
		var n2 := (Vector3(0, sin(a0) + sin(a1), cos(a0) + cos(a1))).normalized()
		for k in 5:
			var x0 := -0.95 + k * 0.38
			var col := hood.darkened(0.12 * (k % 2))
			var v := [at + p0 + Vector3(x0, 0, 0), at + p1 + Vector3(x0, 0, 0), at + p1 + Vector3(x0 + 0.38, 0, 0), at + p0 + Vector3(x0 + 0.38, 0, 0)]
			for t: Array in [[0, 1, 2], [0, 2, 3]]:
				_tri(st, v[t[0]], v[t[1]], v[t[2]], n2, col)
				_tri(st, v[t[0]], v[t[2]], v[t[1]], -n2, col.darkened(0.35))
	ell(at + Vector3(1.25, 0.86, 0.0), Vector3(0.15, 0.17, 0.15), Color("#ffb060"), 10, 7, "glow")
	rod([at + Vector3(1.25, 1.02, 0), at + Vector3(0.95, 1.14, 0)], 0.012, IRON, 4)
	rod([at + Vector3(-2.3, 0.6, 0.1), at + Vector3(-3.4, 1.9, 0.35)], 0.022, WOOD_L, 5)


# ---------------------------------------------------------------- 对岸

func _far_bank() -> void:
	bx("quay", -70.0, 100.0, level - 0.4, 0.55, FAR - 0.6, FAR)
	bx("stone", -70.0, 100.0, 0.55, 0.70, FAR - 0.7, FAR + 0.08)
	bx("quay", -70.0, 100.0, 0.3, 0.55, FAR - 14.0, FAR - 0.6)
	var x := -40.0
	var i := 0
	while x < 74.0:
		var w := _rng.randf_range(5.0, 8.5)
		var h := _rng.randf_range(2.7, 3.5) + (2.6 if i % 3 == 1 else 0.0)
		_old_house(x, w, h, FAR - _rng.randf_range(2.2, 3.6))
		x += w + (_rng.randf_range(0.4, 1.0) if i % 4 != 3 else 3.2)
		i += 1
	# 沿河一溜红灯笼、矮路灯
	for k in 23:
		var lx := -38.0 + k * 5.0
		pole(Vector3(lx, 0.7, FAR - 0.9), 0.05, 2.3, IRON, 0.04, 5)
		ell(Vector3(lx, 3.05, FAR - 0.9), Vector3(0.34, 0.38, 0.34), LAMP_COL[0], 8, 6, "paper0")


## 白墙灰瓦的老房子：两坡顶、一排木窗，夜里有的亮有的黑
func _old_house(x: float, w: float, h: float, z: float) -> void:
	var y := 0.55
	var key := "greybrick" if _rng.randf() < 0.4 else "c"
	bx(key, x, x + w, y, y + h, z - 4.0, z, LIME.darkened(_rng.randf() * 0.12) if key == "c" else Color.WHITE)
	prism([Vector2(z + 0.55, y + h - 0.08), Vector2(z - 2.0, y + h + 1.45), Vector2(z - 4.5, y + h - 0.08)], -x - w - 0.3, -x + 0.3, TILE, Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3.ZERO))
	bx("c", x - 0.35, x + w + 0.35, y + h + 1.36, y + h + 1.62, z - 2.15, z - 1.85, TILE.darkened(0.2))
	for f in (2 if h > 4.6 else 1):
		var n := int(w / 1.5)
		for i in n:
			var cx := x + (i + 0.5) * w / n
			var wy := y + 0.95 + f * 2.7
			bx("c", cx - 0.52, cx + 0.52, wy - 0.08, wy + 1.28, z, z + 0.06, Color("#5a3b30"))
			var on := _rng.randf() < 0.62
			bx("glow" if on else "glass_far", cx - 0.44, cx + 0.44, wy, wy + 1.2, z + 0.03, z + 0.08, Color("#b89a78") if on else Color(_rng.randf(), _rng.randf(), 0.2))
			for g in [-0.15, 0.15]:
				bx("c", cx + g - 0.02, cx + g + 0.02, wy, wy + 1.2, z + 0.07, z + 0.10, Color("#5a3b30"))


## 圆拱桥：桥洞半个圆，水里还有半个，合起来是个满月
func _bridge(cx: float, z: float) -> void:
	var hole := 4.0
	var span := 11.5
	var top: Array = []
	for i in 21:
		var u := i / 20.0 * 2.0 - 1.0
		top.append(Vector2(cx + u * span, level + 0.9 + 4.4 * cos(u * PI * 0.5)))
	# 分三段拉：洞左、洞右、洞上，桥身才不会封死
	var poly: Array = top.duplicate()
	poly.append(Vector2(cx + span, level - 0.3))
	poly.append(Vector2(cx + hole, level - 0.3))
	for i in 19:
		var a := PI * i / 18.0
		poly.append(Vector2(cx + cos(a) * hole, level + sin(a) * hole))
	poly.append(Vector2(cx - hole, level - 0.3))
	poly.append(Vector2(cx - span, level - 0.3))
	prism(poly, z - 1.6, z + 1.6, Color("#b5ad9e"))
	for i in 19:    # 拱圈的石头
		var a := PI * (i + 0.5) / 19.0
		r(Vector3(cx + cos(a) * (hole + 0.22), level + sin(a) * (hole + 0.22), z + 1.62), Vector3(0.44, 0.62, 0.08), 0.0, 0.0, a, Color("#cfc7b6") if i % 2 else Color("#bdb4a3"))
	for i in 20:    # 栏板、望柱、柱头上一盏小灯
		var p: Vector2 = top[i]
		var q: Vector2 = top[i + 1]
		var ang := atan2(q.y - p.y, q.x - p.x)
		r(Vector3((p.x + q.x) * 0.5, (p.y + q.y) * 0.5 + 0.34, z + 1.45), Vector3(p.distance_to(q), 0.56, 0.12), 0.0, 0.0, ang, Color("#c9c1b0"))
		b(p.x - 0.12, p.x + 0.12, p.y, p.y + 0.86, z + 1.36, z + 1.60, Color("#d6cebd"))
		if i % 2 == 0:
			ell(Vector3(p.x, p.y + 1.02, z + 1.48), Vector3(0.15, 0.17, 0.15), Color("#ffb868"), 8, 6, "glow")


## 远处一座塔，五层，檐角翘
func _tower(x: float, z: float) -> void:
	var y := 0.5
	var w := 2.5
	b(x - 3.2, x + 3.2, 0.3, 0.9, z - 3.2, z + 3.2, GRANITE)
	for i in 5:
		var h := 1.75 - i * 0.12
		b(x - w, x + w, y + 0.3, y + h, z - w, z + w, Color("#b5523f").lightened(i * 0.03))
		for g in [-0.5, 0.0, 0.5]:
			bx("glow", x + g * w * 1.1 - 0.26, x + g * w * 1.1 + 0.26, y + 0.62, y + h - 0.32, z + w, z + w + 0.05, Color("#ffc06a"))
		var e := w + 1.0
		prism([Vector2(x - e - 0.25, y + h + 0.34), Vector2(x - e + 0.2, y + h), Vector2(x + e - 0.2, y + h), Vector2(x + e + 0.25, y + h + 0.34), Vector2(x + w * 0.8, y + h + 0.62), Vector2(x - w * 0.8, y + h + 0.62)], z - e, z + e, TILE)
		y += h + 0.32
		w *= 0.86
	lathe(Vector3(x, y + 0.2, z), [[0.9, 0.0], [0.5, 0.7], [0.16, 1.1], [0.28, 1.35], [0.12, 1.6], [0.04, 2.6]], Color("#c79a4a"), 10)


## 对岸的树：跟着季节换颜色，水里也有
func _far_trees() -> void:
	var mat := ShaderMaterial.new()
	mat.shader = FOLIAGE
	mat.set_shader_parameter("distant", true)
	mat.set_shader_parameter("haze_k", 0.35)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 桥两头各一丛大的，把桥夹在当中：灰桥、红叶、青水，秋天白天这张图就立住了
	for x: float in [-30.0, -19.0, -13.5, 1.5, 6.6, 9.6, 32.6, 35.2, 38.0, 47.0, 58.0]:
		var s := _rng.randf_range(0.9, 1.3) * (1.35 if x > 6.0 and x < 36.0 else 1.0)
		for k in 4:
			_crown(st, Vector3(x + _rng.randf_range(-1.2, 1.2) * s, 3.4 * s + _rng.randf_range(-0.5, 1.3), FAR - 1.2 + _rng.randf_range(-0.4, 0.4)), Vector3(1.5, 1.15, 1.2) * s, 12, 1.0)
	var root := Node3D.new()
	root.name = "far_trees"
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = mat
	root.add_child(mi)
	add_child(root)
	reflect(root)
	_foliage.append([root, mat, "far_maple"])
	_foliage.append([get_node("far_trees_in_water"), mat, "far_maple"])


# ---------------------------------------------------------------- 灯

## 灯串底下再挂一溜纸灯笼：红的、橘的、鹅黄的，圆的长的都有。夜里是一串亮的，白天是一串颜色
func _paper_lanterns() -> void:
	_begin()
	for k: Array in [[Vector3(5.6, 3.3, -1.5), Vector3(11.0, 3.2, -1.7), 0.35, 4], [Vector3(19.0, 3.2, -1.7), Vector3(29.0, 3.4, -1.6), 0.55, 8]]:
		for i in int(k[3]):
			var t := (i + 0.5) / float(k[3])
			var at: Vector3 = (k[0] as Vector3).lerp(k[1], t) - Vector3(0, float(k[2]) * 4.0 * t * (1.0 - t) + 0.24, 0)
			var tall := i % 3 == 1
			ell(at, Vector3(0.12, 0.20, 0.12) if tall else Vector3(0.17, 0.15, 0.17), LAMP_COL[i % 3], 12, 8, "paper%d" % (i % 3))
			var hh := 0.20 if tall else 0.15
			for y: float in [-hh, hh]:
				cyl("c", at + Vector3(0, y - 0.015, 0), 0.055, 0.055, 0.03, 8, Color("#5a3428"))
			rod([at + Vector3(0, hh, 0), at + Vector3(0, 0.24, 0)], 0.006, IRON, 3)
			rod([at - Vector3(0, hh, 0), at - Vector3(0, hh + 0.13, 0)], 0.010, Color("#c8402c"), 3)
	part("paper_lanterns", false)


## 秋天岸上、石阶上落的红叶
func _leaves() -> void:
	var spots: Array = []
	for i in 260:
		var x := _rng.randf_range(-1.0, 31.0)
		if x > S0 and x < S1 and i % 3:
			continue
		var z := EDGE + 0.42 + pow(_rng.randf(), 1.8) * 2.4
		spots.append(Vector3(x, 0.012, z))
	var fall := litter(spots, [Vector3(-0.5, 0, 0), Vector3(0, 0, -0.32), Vector3(0.5, 0, 0), Vector3(-0.5, 0, 0), Vector3(0.5, 0, 0), Vector3(0, 0, 0.32)], 0.07, 0.13)
	for i in spots.size():
		(fall[1] as MultiMesh).set_instance_color(i, [Color("#e2572c"), Color("#f0a23a"), Color("#c23a28")][i % 3])
	_by_season.append([fall[0], ["autumn"]])


func _strings() -> void:
	# 两棵柳树、摊子之间拉两道灯串；石阶两边各一盏纸灯笼
	_begin()
	light_string(Vector3(5.6, 3.3, -1.5), Vector3(11.0, 3.2, -1.7), 0.35, 12, ["#ffd9a0", "#ffb27a"])
	light_string(Vector3(19.0, 3.2, -1.7), Vector3(29.0, 3.4, -1.6), 0.55, 20, ["#ffd9a0", "#ffb27a"])
	pole(Vector3(5.6, 0, -1.55), 0.035, 3.4, WOOD_D, 0.03, 6)
	for x in [S0, S1]:
		pole(Vector3(x, 0.0, -1.75), 0.05, 3.3, WOOD_D, 0.04, 7)
		rod([Vector3(x, 3.15, -1.75), Vector3(x + (0.7 if x == S0 else -0.7), 3.2, -1.75)], 0.028, WOOD_D, 6)
	part("strings")
	lantern(Vector3(S0 + 0.66, 3.18, -1.75), 1.15, Color("#e8683a"))
	lantern(Vector3(S1 - 0.66, 3.18, -1.75), 1.15, Color("#e8683a"))
	for k: Array in [[4.3, 2.5, 1.45], [S0 + 0.7, 2.6, 1.5], [15.0, 2.2, 1.15], [S1 - 0.7, 2.6, 1.5], [24.6, 2.8, 1.45], [28.6, 2.5, 1.2]]:
		_flood(Vector3(k[0], k[1], 0.45), Color(1.0, 0.74, 0.46), 7.0, k[2])
	# 桥身叫灯照成暖的，水里那半个圆才看得见
	for x in [16.0, 21.0, 26.0]:
		_add_lamp(Vector3(x, 1.6, -14.6), Color(1.0, 0.69, 0.45), 14.0, 1.0)
		(lamps[-1][0] as OmniLight3D).omni_attenuation = 0.5
	# 一河的灯从下往上托着人：石阶跟前一片暖
	for x in [13.0, 17.0]:
		_add_lamp(Vector3(x, -0.1, -2.6), Color(1.0, 0.58, 0.34), 4.5, 0.9)
