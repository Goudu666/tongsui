extends "res://scripts/world3d/vista3d.gd"
## 雪乡（content/maps/snowtown.yaml，宽 32 米）：坐一夜火车进山，谷底一个小村子。冬天屋顶上的雪有半米厚，像蘑菇；夜里家家窗户都亮。
##   0..11 头一户，门口卖冻梨和糖葫芦的；11..18.4 场院，当中一堆火，后头望得见整个村子和山口；
##   18.4..25 第二户，柴火垛、苞米；25..32 停爬犁的地方，一棵挂着灯的松树。
## 远处的山和松林烘在 art3d/vista/snowtown.res；谷底从 z = -11 往里抬（build_vista.gd 的 valley，和 _lie 是一个数）。

const FIRE := Vector3(14.7, 0.0, -2.55)
const FLAME := preload("res://shaders/3d/flame.gdshader")
const LOG := Color("#7a5236")
const LOG_D := Color("#5a3a28")
const LOG_END := Color("#c89a66")
const SNOW := Color("#f3f6fb")

const PINES := [[Vector3(11.3, 0, -8.4), 1.15, 5.4], [Vector3(30.6, 0, -4.4), 1.5, 6.4], [Vector3(1.0, 0, -6.4), 1.3, 6.0], [Vector3(18.7, 0, -9.6), 1.1, 5.2]]

var _fire: Array = []        ## 火堆的灯：[灯, 本来多亮]
var _burn := 0.0


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 1947
	look = p_look
	_base_mats()
	extra_mats.merge({
		"road": [6, "#a98c68", "#000000", Vector2.ONE, 0.96, 0.85, 0.15, 0.16, 0.0],
		"fstone": [1, "#8b8078", "#aba197", Vector2(0.58, 0.27), 0.9, 1.0, 0.45, 0.14, 0.0],
		"field": [6, "#6f9048", "#000000", Vector2.ONE, 0.98, 1.0, 0.0, 0.24, 0.0],
		"shingle": [4, "#6a5442", "#3f3128", Vector2(0.16, 0.5), 0.92, 0.9, 0.3, 0.14, 0.0],
		"boards": [4, "#8f6b48", "#5f4430", Vector2(0.18, 1.6), 0.9, 0.9, 0.3, 0.12, 0.0],
		"snowcap": [0, "#f3f6fb", "#000000", Vector2.ONE, 0.9, 0.0, 0.0, 0.0, 0.0],
	})
	hills("snowtown")
	_begin()
	_ground()
	part("ground")
	_begin()
	_cabin(3.6, 9.9, -3.7, -7.6, 2.45, 1.35, [4.7, 8.8], 6.8, Color("#2f6a5c"))
	_cabin(19.6, 25.4, -3.5, -7.2, 2.35, 1.30, [20.6, 24.4], 22.5, Color("#a8382f"))
	_dry(Vector3(3.4, 0.0, -7.6), Vector3(10.1, 2.4, -3.3))
	_dry(Vector3(19.4, 0.0, -7.2), Vector3(25.6, 2.3, -3.1))
	part("cabins")
	_begin()
	_stand()
	_hearth()
	_woodpile(19.35, 1.9, -2.75)
	_corn()
	_fence(-9.0, 1.2, -2.5)
	_fence(26.0, 40.0, -2.6)
	_sled(Vector3(28.6, 0, -1.75))
	_sign()
	part("things")
	_begin()
	for t: Array in PINES:
		_big_pine(t[0], t[1], t[2], "c")
	part("pines")
	var far := Node3D.new()
	far.name = "far"
	add_child(far)
	_begin()
	_village()
	part_in(far, "homes")
	_winter()
	_wild()
	_lights()
	set_look(look)
	_props_in(["winter"], [["snowman", Vector3(17.2, 0, -2.0), -0.15, 1.05]], [[1.0, 13.0, 0.5], [30.6, 16.4, 0.35], [2.0, 30.0, 0.9]])
	set_season(season)


## 谷底在 z 那儿多高
static func _lie(z: float) -> float:
	return maxf(-11.0 - z, 0.0) * 0.12


func _ground() -> void:
	bx("road", -14.0, 46.0, -0.14, 0.0, -2.2, 1.5)
	bx("fstone", -14.0, 46.0, -4.0, -0.14, -2.2, 1.46)     # 毛石砌的坎
	b(-14.0, 46.0, -0.16, -0.01, 1.38, 1.54, LOG_D)
	bx("field", -40.0, 72.0, -0.30, -0.015, -11.6, -2.2)
	bx("road", 11.2, 18.4, -0.10, -0.004, -5.0, -2.2)
	_tufts(-1.0, 11.0, -2.45, -2.15, 22, 0.17)
	_tufts(18.4, 33.0, -2.45, -2.15, 26, 0.17)
	_tufts(-1.0, 33.0, 1.3, 1.5, 24, 0.12)


# ---------------------------------------------------------------- 木刻楞

## 一户：x0..x1，前脸 z1、后墙 z0，墙高 h，屋脊再高 up；wins 两扇窗在哪，door 门在哪
func _cabin(x0: float, x1: float, z1: float, z0: float, h: float, up: float, wins: Array, door: float, paint: Color) -> void:
	var n := int(h / 0.235)
	var rad := h / n * 0.5
	for i in n:   # 一根根圆木摞上去，墙角交叉着出头
		var y := rad + i * rad * 2.0
		var tone := LOG.lerp(LOG_D, _rng.randf() * 0.55)
		rod([Vector3(x0 - 0.30, y, z1), Vector3(x1 + 0.30, y, z1)], rad * 1.03, tone, 7)
		for x: float in [x0, x1]:
			rod([Vector3(x, y - rad * 0.4, z0), Vector3(x, y - rad * 0.4, z1 + 0.30)], rad, tone.darkened(0.08), 7)
			ell(Vector3(x, y - rad * 0.4, z1 + 0.30), Vector3(rad * 0.86, rad * 0.86, 0.02), LOG_END, 9, 5, "flat")
	bx("boards", x0, x1, 0.0, h, z0, z0 + 0.1)
	var zm := (z0 + z1) * 0.5
	for x: float in [x0 - 0.05, x1 - 0.05]:   # 山墙
		prism([Vector2(z1 + 0.1, h), Vector2(zm, h + up), Vector2(z0 - 0.1, h)], -x - 0.1, -x, LOG_D, Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3.ZERO))
	_roof(x0 - 0.5, x1 + 0.5, z1 + 0.62, z0 - 0.4, h, up)
	for x: float in wins:
		_window(x, 1.42, z1 + rad + 0.02, 1.12, 1.0, paint)
	# 门：厚木板，贴着红春联
	var zf := z1 + rad + 0.02
	bx("boards", door - 0.46, door + 0.46, 0.06, 2.0, zf - 0.06, zf + 0.05)
	for s: float in [-1.0, 1.0]:
		b(door + s * 0.52 - 0.07, door + s * 0.52 + 0.07, 0.0, 2.1, zf - 0.06, zf + 0.09, paint)
		f(door + s * 0.74 - 0.075, door + s * 0.74 + 0.075, 0.62, 1.86, zf + 0.10, RED)
		for k in 5:
			f(door + s * 0.74 - 0.03, door + s * 0.74 + 0.03, 0.72 + k * 0.22, 0.80 + k * 0.22, zf + 0.107, Color("#2a1a14"))
	b(door - 0.6, door + 0.6, 2.04, 2.18, zf - 0.06, zf + 0.1, paint)
	f(door - 0.5, door + 0.5, 2.21, 2.40, zf + 0.12, RED)
	r(Vector3(door, 1.3, zf + 0.06), Vector3(0.34, 0.34, 0.01), 0.0, 0.0, PI / 4.0, RED, "flat")
	_label("福", Vector3(door, 1.3, zf + 0.075), 0.0042, Color("#2a1a14"))
	b(door + 0.32, door + 0.36, 0.95, 1.12, zf + 0.05, zf + 0.09, IRON)
	b(door - 0.7, door + 0.7, 0.0, 0.1, zf, zf + 0.5, LOG_D)
	# 烟囱
	bx("brick", x1 - 1.3, x1 - 0.82, h + 0.5, h + up + 0.75, zm - 0.24, zm + 0.24)
	steam(Vector3(x1 - 1.06, h + up + 0.78, zm), 2.6, 5)


func _roof(x0: float, x1: float, z1: float, z0: float, h: float, up: float) -> void:
	var zm := (z0 + z1) * 0.5
	var run := (z1 - z0) * 0.5
	var pitch := atan2(up + 0.1, run)
	var ln := sqrt(run * run + (up + 0.1) * (up + 0.1))
	for s: float in [1.0, -1.0]:
		bc("shingle", Vector3((x0 + x1) * 0.5, h + up * 0.5 + 0.06, zm + s * run * 0.5), Vector3(x1 - x0, 0.09, ln), 0.0, s * pitch)


func _window(x: float, y: float, z: float, w: float, h: float, paint: Color) -> void:
	bx("glow", x - w * 0.5, x + w * 0.5, y - h * 0.5, y + h * 0.5, z - 0.05, z + 0.02, Color("#e3bd83"))
	for s: float in [-1.0, 1.0]:
		b(x + s * w * 0.5 - 0.06, x + s * w * 0.5 + 0.06, y - h * 0.5 - 0.06, y + h * 0.5 + 0.06, z - 0.05, z + 0.08, paint)
		b(x - w * 0.5 - 0.1, x + w * 0.5 + 0.1, y + s * h * 0.5 - 0.055, y + s * h * 0.5 + 0.055, z - 0.05, z + 0.10, paint)
		b(x + s * w * 0.17 - 0.02, x + s * w * 0.17 + 0.02, y - h * 0.5, y + h * 0.5, z, z + 0.05, paint)
	b(x - w * 0.5, x + w * 0.5, y + 0.14, y + 0.18, z, z + 0.05, paint)
	# 窗花：一团红纸剪的六瓣
	for k in 6:
		var a := TAU * k / 6.0
		ell(Vector3(x + cos(a) * 0.11, y - 0.14 + sin(a) * 0.11, z + 0.03), Vector3(0.065, 0.065, 0.004), RED, 8, 4, "flat")
	ell(Vector3(x, y - 0.14, z + 0.032), Vector3(0.05, 0.05, 0.004), Color("#e8b04a"), 8, 4, "flat")


# ---------------------------------------------------------------- 厚雪

## 盖在屋顶上的一整块雪：边是圆的、往外探、往下坠一点，面上一起一伏。lay(u, v) 给屋面上那点在哪，u、v 从 -1 到 1
func _cap(lay: Callable, thick: float, nu := 16, nv := 14) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ph := _rng.randf() * 9.0
	var top := func(u: float, v: float) -> Vector3:
		var e := pow(maxf(1.0 - pow(absf(u), 5.0), 0.0), 0.5) * pow(maxf(1.0 - pow(absf(v), 5.0), 0.0), 0.5)
		var p: Vector3 = lay.call(u, v)
		var roll := 1.0 + 0.16 * sin(p.x * 1.7 + ph) + 0.12 * sin(p.x * 3.1 - p.z * 1.3 + ph * 2.0)
		return p + Vector3(0, (thick * roll) * e - 0.10 * (1.0 - e), 0)
	var ease_v := func(t: float) -> float:   # 边上的格子密一点，圆得过来
		var q := t * 2.0 - 1.0
		return signf(q) * (1.0 - pow(1.0 - absf(q), 1.7))
	for j in nv + 1:
		for i in nu + 1:
			st.set_color(Color.WHITE)
			st.set_uv(Vector2.ZERO)
			st.add_vertex(top.call(ease_v.call(float(i) / nu), ease_v.call(float(j) / nv)))
	for j in nv:
		for i in nu:
			var k := j * (nu + 1) + i
			for t in [k, k + 1, k + nu + 1, k + 1, k + nu + 2, k + nu + 1]:
				st.add_index(t)
	st.generate_normals()
	st.deindex()   # 和别的面片同一批：那些没有索引，混着就只画得出带索引的
	var mesh := st.commit()
	_tool("snowcap").append_from(mesh, 0, Transform3D.IDENTITY)


func _roof_cap(x0: float, x1: float, z1: float, z0: float, h: float, up: float, thick: float) -> void:
	var zm := (z0 + z1) * 0.5
	var run := (z1 - z0) * 0.5
	_cap(func(u: float, v: float) -> Vector3:
		# v 从 -1（后檐）到 1（前檐）；屋脊那儿抹圆
		var k := sqrt(v * v + 0.03) - 0.17
		return Vector3(lerpf(x0, x1, u * 0.5 + 0.5), h + (up + 0.1) * (1.0 - k) + 0.05, zm + v * run), thick)


## 地上、东西上的一垛雪
func _drift(c: Vector3, rx: float, h: float, rz: float) -> void:
	_cap(func(u: float, v: float) -> Vector3:
		var q := Vector2(u * sqrt(1.0 - v * v * 0.5), v * sqrt(1.0 - u * u * 0.5))
		return c + Vector3(q.x * rx, 0.06, q.y * rz), h, 9, 8)


## 冬天才有的：屋顶、柴垛、篱笆桩、石头上的厚雪，檐下的冰溜子
func _winter() -> void:
	var nd := Node3D.new()
	nd.name = "deep_snow"
	add_child(nd)
	_begin()
	_roof_cap(2.9, 10.6, -2.86, -8.2, 2.45, 1.35, 0.52)
	_roof_cap(18.9, 26.1, -2.66, -7.8, 2.35, 1.30, 0.56)
	for h: Array in _homes():
		var w: float = h[2] * 0.5 + 0.5
		_roof_cap(h[0] - w, h[0] + w, h[1] + 1.9 * h[3], h[1] - 1.9 * h[3], _lie(h[1]) + 1.9 * h[3], 1.2 * h[3], 0.55)
	# 场院外头的雪地：一层盖住草，几道雪埂
	bx("snowcap", -40.0, 11.2, -0.01, 0.05, -11.8, -2.12)
	bx("snowcap", 18.4, 72.0, -0.01, 0.05, -11.8, -2.12)
	bx("snowcap", 11.2, 18.4, -0.01, 0.05, -11.8, -4.4)
	bx("snowcap", 11.2, 18.4, -0.02, 0.006, -4.4, -2.1)
	bx("snowcap", -14.0, 46.0, -0.02, 0.008, -2.2, 1.5)
	_cap(func(u: float, v: float) -> Vector3: return Vector3(16.0 + u * 30.0, 0.0, 1.46 + v * 0.15), 0.09, 60, 7)
	for t: Array in PINES:
		_big_pine(t[0] + Vector3(0, 0.055, 0.02), t[1] * 0.93, t[2], "snowcap")
	for lane: float in [-0.95, -0.32]:   # 爬犁压的两道印
		var pts := PackedVector3Array()
		for i in 60:
			var x := lerpf(1.0, 31.5, i / 59.0)
			pts.append(Vector3(x, 0.013, lane + 0.12 * sin(x * 0.35) + 0.05 * sin(x * 0.9)))
		_ribbon(pts, 0.075, Color("#a9bcd8"))
	for d: Array in [[1.9, -3.4, 2.2, 0.34, 0.8], [11.5, -3.6, 0.9, 0.42, 0.9], [13.6, -7.4, 3.4, 0.5, 1.6], [16.4, -5.6, 1.7, 0.36, 0.9], [18.0, -3.5, 0.8, 0.5, 0.7], [26.2, -4.6, 1.6, 0.5, 1.2], [33.0, -4.8, 3.4, 0.5, 1.4],
			[-3.0, -4.4, 3.2, 0.5, 1.4], [22.0, -9.6, 6.0, 0.6, 1.5], [6.0, -9.8, 6.0, 0.6, 1.5], [4.0, -3.0, 0.8, 0.24, 0.4], [24.9, -2.9, 0.7, 0.26, 0.4]]:
		_drift(Vector3(d[0], 0.0, d[1]), d[2], d[3], d[4])
	_drift(Vector3(20.3, 1.22, -2.75), 1.05, 0.26, 0.34)      # 柴垛上
	for x: float in _posts(-9.0, 1.2) + _posts(26.0, 40.0):
		_drift(Vector3(x, 0.96, -2.5 if x < 5.0 else -2.6), 0.13, 0.17, 0.13)
	_drift(Vector3(1.5, 2.06, -2.0), 0.62, 0.14, 0.13)      # 站牌上
	_drift(Vector3(3.15, 2.36, -2.35), 1.22, 0.26, 0.62)      # 摊子棚上
	for s: float in [-1.0, 1.0]:
		_drift(FIRE + Vector3(s * 1.95, 0.0, -0.75), 0.6, 0.22, 0.4)
	_part_season(nd, ["winter"])
	# 冰溜子：细，透着天色
	_begin()
	for e: Array in [[3.0, 10.5, 2.30, -2.93], [19.0, 26.0, 2.20, -2.73]]:
		var x: float = e[0]
		while x < e[1]:
			var ln := 0.10 + pow(_rng.randf(), 2.2) * 0.42
			lathe(Vector3(x, e[2] - ln, e[3]), [[0.002, 0.0], [0.012, ln * 0.5], [0.026, ln]], Color("#d4e6f2"), 5)
			x += _rng.randf_range(0.12, 0.42)
	_part_season(nd, [])


func _part_season(nd: Node3D, seasons: Array) -> void:
	_commit(nd)
	if not seasons.is_empty():
		_season_nodes.append([nd, seasons])


## 别的季节：坡上的野花
func _wild() -> void:
	var nd := Node3D.new()
	add_child(nd)
	_begin()
	for i in 34:
		var x := _rng.randf_range(-2.0, 34.0)
		var z := _rng.randf_range(-9.5, -2.7)
		if (x > 3.0 and x < 11.0) or (x > 18.2 and x < 25.6) or (x > 12.6 and x < 17.0 and z > -5.0):
			continue
		prop(["bloom_white", "bloom_gold", "bloom_violet", "bloom_pink"][i % 4], Vector3(x, -0.03, z), _rng.randf_range(-0.4, 0.4), _rng.randf_range(0.7, 1.1))
	_commit(nd, false)
	_season_nodes.append([nd, ["spring", "summer"]])


# ---------------------------------------------------------------- 场院

## 当中一堆火：几根架起来的木头，石头围一圈，两边各一根剖开的圆木当凳子
func _hearth() -> void:
	for i in 11:
		var a := TAU * i / 11.0
		ell(FIRE + Vector3(cos(a) * 0.56, 0.06, sin(a) * 0.36), Vector3(0.13, 0.10, 0.11), Color("#7b7873").darkened(_rng.randf() * 0.2), 8, 6)
	for i in 6:
		var a := TAU * i / 6.0 + 0.3
		rod([FIRE + Vector3(cos(a) * 0.40, 0.05, sin(a) * 0.26), FIRE + Vector3(-cos(a) * 0.05, 0.62, -sin(a) * 0.04)], 0.055, Color("#4a2f22"), 6)
	for s: float in [-1.0, 1.0]:
		var c := FIRE + Vector3(s * 1.55, 0, 0.35)
		rod([c + Vector3(-0.46, 0.22, 0), c + Vector3(0.46, 0.22, 0)], 0.20, LOG, 10)
		for e: float in [-1.0, 1.0]:
			ell(c + Vector3(e * 0.46, 0.22, 0), Vector3(0.012, 0.19, 0.19), LOG_END, 5, 10, "flat")
		b(c.x - 0.45, c.x + 0.45, 0.40, 0.44, c.z - 0.15, c.z + 0.15, LOG_END.darkened(0.12))
	# 吊着的大茶壶
	rod([FIRE + Vector3(-0.75, 0.0, -0.1), FIRE + Vector3(0.0, 1.5, 0), FIRE + Vector3(0.75, 0.0, -0.1)], 0.03, WOOD_D, 5)
	rod([FIRE + Vector3(0, 1.48, 0), FIRE + Vector3(0, 1.12, 0)], 0.01, IRON, 4)
	lathe(FIRE + Vector3(0, 0.84, 0), [[0.09, 0.0], [0.15, 0.05], [0.14, 0.17], [0.06, 0.24], [0.02, 0.28]], Color("#4b4d52"), 12)


func _flames() -> void:
	for f_at: Array in [[Vector3(-0.17, 0.05, 0.05), 0.46, 0.66], [Vector3(0.18, 0.05, 0.02), 0.44, 0.58], [Vector3(0.0, 0.03, 0.10), 0.62, 0.84]]:
		var q := QuadMesh.new()
		q.center_offset = Vector3(0, 0.5, 0)
		var m := ShaderMaterial.new()
		m.shader = FLAME
		m.set_shader_parameter("at", float(f_at[1]) * 3.7)
		var mi := MeshInstance3D.new()
		mi.name = "flame"
		mi.mesh = q
		mi.material_override = m
		mi.position = FIRE + f_at[0]
		mi.scale = Vector3(f_at[1], f_at[2], 1.0)
		mi.custom_aabb = AABB(Vector3(-1, 0, -1), Vector3(2, 1, 2))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


## 卖冻梨、糖葫芦的摊子
func _stand() -> void:
	for x: float in [2.1, 4.2]:
		for z: float in [-2.8, -1.95]:
			pole(Vector3(x, 0, z), 0.035, 2.25, WOOD_D, 0.03, 6)
	bc("boards", Vector3(3.15, 2.32, -2.35), Vector3(2.5, 0.05, 1.3), 0.0, 0.14)
	bx("boards", 2.05, 4.25, 0.0, 0.80, -2.2, -2.12)
	b(2.0, 4.3, 0.80, 0.86, -2.85, -2.06, WOOD_L)
	f(2.25, 4.05, 0.30, 0.66, -2.115, Color("#f0e6d0"))
	_label("冻梨 冻柿子 糖葫芦", Vector3(3.15, 0.48, -2.10), 0.0033, Color("#a8302a"))
	for k in 3:   # 三个柳条筐：黑冻梨、红柿子、山里红
		var c := Vector3(2.4 + k * 0.55, 0.86, -2.35)
		lathe(c, [[0.17, 0.0], [0.23, 0.14]], Color("#b48a54"), 12)
		for i in 11:
			var a := i * 2.4
			var rr := 0.05 * sqrt(float(i))
			ell(c + Vector3(cos(a) * rr, 0.16 + 0.05 * (1.0 - rr / 0.17), sin(a) * rr), Vector3.ONE * 0.052, [Color("#3a2a26"), Color("#e0662a"), Color("#c02a2a")][k], 7, 5)
	prop("tanghulu_pole", Vector3(4.02, 0.0, -1.7), 0.1, 1.0)


## 劈好的柴：一头一头朝外码着
func _woodpile(x0: float, wide: float, z: float) -> void:
	for j in 7:
		for i in int(wide / 0.172):
			var c := Vector3(x0 + 0.09 + i * 0.172 + (0.086 if j % 2 else 0.0), 0.09 + j * 0.158, z)
			var rad := 0.082 * _rng.randf_range(0.86, 1.04)
			rod([c + Vector3(0, 0, -0.3), c + Vector3(0, 0, 0.3)], rad, LOG_D.lightened(_rng.randf() * 0.12), 6)
			ell(c + Vector3(0, 0, 0.302), Vector3(rad * 0.88, rad * 0.88, 0.006), LOG_END.darkened(_rng.randf() * 0.22), 7, 4, "flat")


## 檐下挂的苞米、辣椒
func _corn() -> void:
	for k: Array in [[5.75, -3.12, 0], [7.85, -3.12, 1], [21.55, -2.98, 1], [23.45, -2.98, 0]]:
		var at := Vector3(k[0], 2.18, k[1])
		rod([at + Vector3(0, 0.2, 0), at], 0.012, WOOD_D, 4)
		for i in 22:
			var a := i * 2.4
			var y := -0.045 * i
			if k[2] == 0:
				r(at + Vector3(cos(a) * 0.075, y, sin(a) * 0.05), Vector3(0.055, 0.17, 0.055), 0.0, 0.0, cos(a) * 0.5, Color("#e8b238").darkened(_rng.randf() * 0.15))
			else:
				r(at + Vector3(cos(a) * 0.05, y * 0.85, sin(a) * 0.04), Vector3(0.026, 0.13, 0.026), 0.0, 0.0, cos(a) * 0.8, Color("#c22c22").darkened(_rng.randf() * 0.2))


func _posts(x0: float, x1: float) -> Array:
	var out: Array = []
	var x := x0
	while x <= x1:
		out.append(x)
		x += 0.92
	return out


func _fence(x0: float, x1: float, z: float) -> void:
	for x: float in _posts(x0, x1):
		pole(Vector3(x, -0.05, z), 0.065, 1.02, LOG_D.lightened(_rng.randf() * 0.1), 0.055, 7)
	for y: float in [0.36, 0.72]:
		rod([Vector3(x0 - 0.3, y, z + 0.05), Vector3(x1 + 0.3, y + 0.03, z + 0.05)], 0.038, LOG, 6)


## 爬犁：两根翘头的木橇，上头铺着草垫和红毯
func _sled(at: Vector3) -> void:
	for s: float in [-0.34, 0.34]:
		rod([at + Vector3(-1.25, 0.05, s), at + Vector3(0.85, 0.05, s), at + Vector3(1.22, 0.16, s), at + Vector3(1.42, 0.42, s)], 0.036, LOG_D, 6)
		for x: float in [-1.0, -0.2, 0.6]:
			rod([at + Vector3(x, 0.06, s), at + Vector3(x, 0.40, s)], 0.028, LOG_D, 5)
	bx("boards", at.x - 1.2, at.x + 0.85, 0.40, 0.46, at.z - 0.42, at.z + 0.42)
	b(at.x - 1.1, at.x + 0.6, 0.46, 0.56, at.z - 0.38, at.z + 0.38, Color("#c9a45c"))
	b(at.x - 1.0, at.x + 0.45, 0.555, 0.60, at.z - 0.44, at.z + 0.44, Color("#b5342e"))
	for k in 5:
		b(at.x - 0.92 + k * 0.3, at.x - 0.84 + k * 0.3, 0.598, 0.604, at.z - 0.44, at.z + 0.445, Color("#eec25a"))
	b(at.x - 1.16, at.x - 1.08, 0.5, 0.98, at.z - 0.40, at.z + 0.40, LOG)


func _sign() -> void:
	for x: float in [1.0, 2.0]:
		pole(Vector3(x, 0, -2.0), 0.05, 2.1, WOOD_D, 0.045, 7)
	bx("boards", 0.86, 2.14, 1.44, 2.0, -2.0, -1.94)
	_label("雪乡", Vector3(1.5, 1.80, -1.925), 0.0056, Color("#f6efdf"))
	_label("← 火车站", Vector3(1.5, 1.55, -1.925), 0.0030, Color("#f6efdf"))


## 近处的大松树：一层层往下耷拉的枝，冬天每层上都托着雪
func _big_pine(at: Vector3, rad: float, tall: float, key: String) -> void:
	if key == "c":
		pole(at, 0.16 * rad, tall * 0.5, Color("#4a352a"), 0.09, 8)
	var n := 7
	for k in n:
		var t := float(k) / n
		var y := tall * lerpf(0.16, 0.86, t)
		var w := rad * lerpf(1.0, 0.24, t) * 1.12
		_skirt(at + Vector3(0, y, 0), w, tall * 0.21 * lerpf(1.0, 0.8, t), Color.WHITE if key == "snowcap" else Color("#2f5a45").lerp(Color("#447552"), fmod(k * 0.37, 1.0)), key, k * 0.7)


func _skirt(c: Vector3, w: float, h: float, col: Color, key: String, turn: float) -> void:
	var st := _tool(key)
	var n := 14
	var rim: Array = []
	for i in n:
		var a := turn + TAU * i / n
		var k := 1.0 if i % 2 == 0 else 0.72
		rim.append(c + Vector3(cos(a) * w * k, -0.12 * w if i % 2 == 0 else 0.05 * w, sin(a) * w * k))
	var tip := c + Vector3(0, h, 0)
	var under := c + Vector3(0, 0.05, 0)
	for i in n:
		var a: Vector3 = rim[i]
		var d: Vector3 = rim[(i + 1) % n]
		var nor := (tip - a).cross(d - a).normalized()
		if nor.y < 0.0:
			nor = -nor
		if key == "snowcap":
			nor = (nor + Vector3.UP * 1.1).normalized()
		_tri(st, a, tip, d, nor, col if i % 2 else col.lightened(0.05))
		if key == "c":
			_tri(st, a, d, under, Vector3.DOWN, col.darkened(0.45))


# ---------------------------------------------------------------- 远处的人家

func _homes() -> Array:   ## [x, z, 宽, 多大]
	return [[8.6, -15.5, 4.6, 1.0], [15.6, -17.5, 4.2, 1.0], [22.4, -15.8, 4.8, 1.0], [2.4, -20.0, 4.4, 1.0], [11.6, -23.5, 4.6, 1.05], [19.2, -24.5, 4.4, 1.05], [27.8, -21.0, 5.0, 1.05], [33.6, -26.0, 4.4, 1.0],
		[6.0, -30.0, 4.6, 1.1], [14.8, -31.5, 4.2, 1.1], [23.4, -32.5, 4.8, 1.1], [-4.0, -27.0, 4.6, 1.0], [10.4, -39.0, 4.4, 1.15], [18.6, -40.5, 4.6, 1.15], [28.6, -39.5, 4.4, 1.15]]


func _village() -> void:
	for h: Array in _homes():
		var x: float = h[0]
		var z: float = h[1]
		var w: float = h[2] * 0.5
		var k: float = h[3]
		var y := _lie(z)
		var tone := LOG.lerp(LOG_D, _rng.randf() * 0.7)
		b(x - w, x + w, y - 0.8, y + 1.9 * k, z - 1.4, z + 1.4, tone)
		for i in 4:   # 圆木的缝
			f(x - w, x + w, y + (0.38 + i * 0.4) * k, y + (0.42 + i * 0.4) * k, z + 1.41, tone.darkened(0.35))
		for s: float in [-1.0, 1.0]:
			prism([Vector2(z + 1.4, y + 1.9 * k), Vector2(z, y + 3.0 * k), Vector2(z - 1.4, y + 1.9 * k)], -x - s * w - 0.05, -x - s * w + 0.05, tone.darkened(0.2), Transform3D(Basis(Vector3.UP, -PI / 2.0), Vector3.ZERO))
		_roof(x - w - 0.35, x + w + 0.35, z + 1.85 * k, z - 1.85 * k, y + 1.85 * k, 1.15 * k)
		for wx: float in [-0.55, 0.55]:
			if _rng.randf() < 0.9:
				bx("glow", x + wx * w - 0.36, x + wx * w + 0.36, y + 0.75 * k, y + 1.45 * k, z + 1.42, z + 1.46, Color("#d9ae76"))
				b(x + wx * w - 0.025, x + wx * w + 0.025, y + 0.75 * k, y + 1.45 * k, z + 1.46, z + 1.48, LOG_D)
		b(x - 0.3, x + 0.3, y, y + 1.5 * k, z + 1.40, z + 1.45, tone.darkened(0.3))
		b(x + w * 0.5, x + w * 0.5 + 0.4, y + 2.4 * k, y + 3.7 * k, z - 0.2, z + 0.2, Color("#8a5a48"))
		if _rng.randf() < 0.55:
			ell(Vector3(x + 0.62, y + 1.62 * k, z + 1.62), Vector3(0.14, 0.17, 0.14), Color("#d83a2c"), 8, 6, "ember")
	for k: Array in [[8.6 + 1.35, -15.5], [22.4 + 1.4, -15.8], [11.6 + 1.35, -23.5], [27.8 + 1.45, -21.0], [14.8 + 1.25, -31.5]]:
		steam(Vector3(k[0], _lie(k[1]) + 3.75, k[1]), 3.6, 4)


# ---------------------------------------------------------------- 灯

func _lights() -> void:
	for x: float in [5.95, 7.65, 21.65, 23.35]:
		lantern(Vector3(x, 2.22, -3.15 if x < 12.0 else -2.95), 1.05, Color("#c8302a"))
	_begin()
	light_string(Vector3(11.0, 2.9, -3.0), Vector3(18.4, 2.9, -2.9), 0.55, 20, ["#ffd9a0", "#ff8a5a", "#ffe6b0"])
	# 松树上绕的灯
	for t: Array in [[Vector3(30.6, 0, -4.4), 1.5, 6.4, 46]]:
		for i in int(t[3]):
			var v := float(i) / float(t[3])
			var a := v * TAU * 6.0
			var w: float = t[1] * lerpf(1.02, 0.12, v)
			ell(t[0] + Vector3(cos(a) * w, t[2] * lerpf(0.17, 0.96, v), sin(a) * w), Vector3.ONE * 0.052, Color(["#ffd9a0", "#ff7a5a", "#8ad0e0", "#ffe9b8"][i % 4]), 7, 5, "glow")
	part("strings", false)
	_flames()
	steam(FIRE + Vector3(0.1, 0.95, -0.1), 2.0, 3)
	# 火照人：一盏低的、一盏托着脸的
	_add_lamp(FIRE + Vector3(0, 0.55, 0.9), Color(1.0, 0.56, 0.26), 5.2, 1.5, 0.12)
	_fire.append([lamps[-1][0], 1.5])
	_flood(FIRE + Vector3(0, 1.9, 2.6), Color(1.0, 0.66, 0.38), 6.5, 1.15)
	_fire.append([lamps[-1][0], 1.15])
	for k: Array in [[3.2, 2.2, 1.2], [6.8, 2.6, 1.45], [22.5, 2.6, 1.45], [28.8, 2.7, 1.3]]:
		_flood(Vector3(k[0], k[1], 0.45), Color(1.0, 0.72, 0.44), 6.6, k[2])
	for x: float in [6.8, 22.5]:     # 窗户里漏在雪地上的光
		_add_lamp(Vector3(x, 1.5, -2.5), Color(1.0, 0.70, 0.36), 4.6, 1.1)
	# 谷底的雪叫灯火照着，远处才有人气
	_add_lamp(Vector3(15.0, 4.6, -15.0), Color(1.0, 0.66, 0.40), 15.0, 0.8)
	(lamps[-1][0] as OmniLight3D).omni_attenuation = 0.6


func tick(delta: float, cam_x: float) -> void:
	super.tick(delta, cam_x)
	_burn += delta
	var k := 0.92 + 0.10 * sin(_burn * 9.0) * sin(_burn * 3.7 + 1.0) + 0.05 * sin(_burn * 23.0)
	for l: Array in _fire:
		(l[0] as Node3D).set_meta("energy", float(l[1]) * k)


## 山里的雪积得住：不下的日子，冬天的山也是白的
func set_season(season: String) -> void:
	super.set_season(season)
	_land.set_shader_parameter("snow_min", 0.85 if season == "winter" else 0.0)
