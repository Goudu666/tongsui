extends "res://scripts/world3d/shore3d.gd"
## 草原（content/maps/steppe.yaml，宽 34 米）：坐一夜火车再搭一段车。一面缓坡往天边抬上去，一条河拐着弯从坡上下来。
##   0..6 路牌、一辆勒勒车；6..13 蒙古包，门口一张矮桌，奶茶随便喝；15..19.5 火堆，后头望得见整条河；
##   21..27 拴马桩，两匹马；27.5..34 敖包，彩旗从顶上拉到地下。
## 夜里没有城里的灯，银河看得见（ink_sky.gdshader 的 galaxy），两座包从里头透出光来。
## 坡和河道烘在 art3d/vista/steppe.res；坡从 z = -14 往里抬、河心那串点，和 build_vista.gd 里的 valley、river 是一套数。

const BROOK := preload("res://shaders/3d/brook.gdshader")
const FIRE := Vector3(17.2, 0.0, -2.55)
const OVOO := Vector3(30.6, 0.0, -5.4)
const RIVER := [[70, -15.5], [48, -17.0], [32, -17.5], [20, -20.0], [12, -24.5], [12, -30.0], [21, -34.5], [32, -39.0], [34, -45.0], [25, -51.0], [12, -56.5], [5, -64.0], [10, -73.0], [24, -80.0], [32, -90.0], [26, -102.0], [12, -112.0], [8, -124.0]]
const FELT := Color("#f3eee2")
const BLUE := Color("#2f62a8")
const GOLD := Color("#e0a63a")
const LOG := Color("#7a5a40")
const LOG_END := Color("#c8a274")
const FLAGS := [Color("#3f7fd0"), Color("#f6f2ea"), Color("#d8402f"), Color("#3f9a5c"), Color("#f0b93a")]
## 一季一套：坡上三种草色、成片的那种、几成；近处草地；草根、四种草尖；草多高；花（空的不开）
const SEASONS := {
	"spring": {"hill": ["#8fae4e", "#a9c25a", "#6f9446", "#cdd27a", 0.22], "lawn": "#8fac52", "stem": "#6d8f3c", "tips": ["#b9d068", "#a5c258", "#cfd97e", "#97b850"], "tall": 0.24, "bloom": ["#f3e06a", "#ffffff", "#c9a4e6", "#f7d64a"]},
	"summer": {"hill": ["#5c9a3e", "#7fb84a", "#3f7f3c", "#a9cc58", 0.26], "lawn": "#67a040", "stem": "#3f7c34", "tips": ["#93c84e", "#7db644", "#b4d860", "#6aa83e"], "tall": 0.36, "bloom": ["#ff8fb4", "#ffffff", "#f7c63a", "#a584e0"]},
	"autumn": {"hill": ["#d0a23c", "#e6bd52", "#b3822e", "#f0cf70", 0.30], "lawn": "#c69a40", "stem": "#a5762a", "tips": ["#f0c858", "#e0ac3e", "#f7dc86", "#cf9436"], "tall": 0.42, "bloom": []},
	"winter": {"hill": ["#cfc7b4", "#d8d2c2", "#b8ab90", "#e6e2d6", 0.2], "lawn": "#d6cfbf", "stem": "#b39a62", "tips": ["#d9c48c", "#cdb274", "#e6d8ae", "#bfa266"], "tall": 0.30, "bloom": []},
}

var _grass: MultiMeshInstance3D
var _bloom: MultiMeshInstance3D
var _brook: ShaderMaterial


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 1206
	look = p_look
	_base_mats()
	extra_mats.merge({
		"lawn": [6, "#67a040", "#000000", Vector2.ONE, 0.98, 1.0, 0.0, 0.20, 0.0],
		"track": [6, "#b7986c", "#000000", Vector2.ONE, 0.98, 1.0, 0.0, 0.18, 0.0],
		"felt": [0, "#ffffff", "#000000", Vector2.ONE, 0.96, 0.6, 0.12, 0.05, 0.0],
		"wool": [0, "#ffffff", "#000000", Vector2.ONE, 0.96, 0.3, 0.0, 0.05, 0.0],
		"planks": [4, "#93704c", "#604630", Vector2(0.16, 1.4), 0.9, 0.9, 0.3, 0.12, 0.0],
	})
	extra_glow["felt"] = [0.40, "#ff9a4a"]     # 夜里包里点着灯，毡子透出暖的来
	(_mat("felt") as ShaderMaterial).set_shader_parameter("keep", 0.85)
	(_mat("wool") as ShaderMaterial).set_shader_parameter("keep", 0.9)
	hills("steppe")
	_land.set_shader_parameter("turf", 1.0)
	_river()
	_begin()
	_ground()
	part("ground")
	_begin()
	_yurt(Vector3(9.6, 0, -6.6), 2.75)
	_yurt(Vector3(3.0, 0, -10.6), 2.35)
	part("yurts")
	_meadow()
	_begin()
	_table()
	hearth(FIRE, LOG, LOG_END)
	_ox_cart(Vector3(3.6, 0, -2.75))
	_hitch()
	_signpost()
	part("things")
	_begin()
	_ovoo()
	part("ovoo")
	_begin()
	_horse(Vector3(23.2, 0, -3.15), 0.12, Color("#8c4a2c"), Color("#2c1c18"), false, true)
	_horse(Vector3(26.1, 0, -3.7), PI - 0.25, Color("#e9e2d4"), Color("#b9ad98"), true, false)
	part("horses")
	var far := Node3D.new()
	far.name = "far"
	add_child(far)
	_begin()
	_herds()
	part_in(far, "herds")
	_begin()
	_bales()
	part_in(far, "bales")
	_by_season.append([far.get_node("bales"), ["autumn"]])
	_lights()
	butterflies(Vector3(12.8, 0.7, -2.6), 4, 1.8)
	butterflies(Vector3(28.0, 0.7, -2.7), 3, 1.4)
	fireflies(Vector3(21.0, 0.5, -3.0), 12, 2.8)
	_dry(Vector3(6.9, 0.0, -9.3), Vector3(12.3, 2.0, -3.9))
	set_look(look)
	_props_in(["winter"], [["snow_heap", Vector3(6.2, 0, -1.9), 0.0, 0.7], ["snow_bank", Vector3(28.4, 0, -2.0), 0.0, 0.8]], [[1.0, 13.0, 0.5], [30.6, 19.4, 0.35]])
	set_season(season)


## 坡在 z 那儿多高
static func _lie(z: float) -> float:
	return maxf(-14.0 - z, 0.0) * 0.085


# ---------------------------------------------------------------- 地、河、草

func _ground() -> void:
	bx("lawn", -60.0, 100.0, -0.4, -0.02, -14.4, 1.5)
	bx("track", -14.0, 48.0, -0.10, 0.0, -1.55, 0.95)
	# 从大路拐到包门口、敖包跟前的两条踩出来的小道
	bx("track", 9.0, 10.2, -0.10, -0.004, -3.9, -1.5)
	bx("track", 30.0, 31.2, -0.10, -0.004, -3.6, -1.5)
	b(-14.0, 48.0, -0.6, -0.03, 1.44, 1.54, Color("#7a5f42"))
	for k: Array in [[-1.0, 35.0, -1.72, -1.46, 110, 0.13], [-1.0, 35.0, 0.88, 1.10, 80, 0.10], [-1.0, 35.0, 1.2, 1.5, 70, 0.15]]:
		_tufts(k[0], k[1], k[2], k[3], k[4], k[5])


## 河：顺着河心那串点铺一条带子，贴着坡
func _river() -> void:
	var curve := Curve3D.new()
	for i in RIVER.size():
		var prev: Array = RIVER[maxi(i - 1, 0)]
		var next: Array = RIVER[mini(i + 1, RIVER.size() - 1)]
		var t := Vector3(next[0] - prev[0], 0, next[1] - prev[1]) / 6.0
		curve.add_point(Vector3(RIVER[i][0], 0, RIVER[i][1]), -t, t)
	var len := curve.get_baked_length()
	var n := int(len / 1.6)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in n + 1:
		var at := len * i / n
		var c := curve.sample_baked(at)
		var ahead := curve.sample_baked(minf(at + 0.4, len)) - curve.sample_baked(maxf(at - 0.4, 0.0))
		var side := Vector3(-ahead.z, 0, ahead.x).normalized() * (1.9 + 0.35 * sin(at * 0.13))
		for s: float in [-1.0, 1.0]:
			var p := c + side * s
			st.set_uv(Vector2(s * 0.5 + 0.5, at))
			st.add_vertex(Vector3(p.x, _lie(p.z) - 0.16, p.z))
	for i in n:
		for k: int in [0, 1, 2, 1, 3, 2]:
			st.add_index(i * 2 + k)
	_brook = ShaderMaterial.new()
	_brook.shader = BROOK
	var mi := MeshInstance3D.new()
	mi.name = "far_in_water"     # 烘 2D 底图时跟着远山一起收
	mi.mesh = st.commit()
	mi.material_override = _brook
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_clouds.append(_brook)


func air(st: Node) -> void:
	super.air(st)
	_brook.set_shader_parameter("haze_up", (st.sky as ShaderMaterial).get_shader_parameter("mid"))


## 齐膝的草：一丛一张片，一个 MultiMesh。花另一份，只开春夏
func _meadow() -> void:
	var clear := func(x: float, z: float) -> bool:      # 包、小道、火堆、马脚底下不长高草
		return Vector2(x - 9.6, z + 6.6).length() < 3.0 or Vector2(x - 3.0, z + 10.6).length() < 2.6 or (absf(x - 9.6) < 0.8 and z > -4.4) \
			or (absf(x - FIRE.x) < 2.6 and z > -3.7) or (absf(x - 30.6) < 0.8 and z > -4.0) or Vector2(x - OVOO.x, z - OVOO.z).length() < 1.9 \
			or (absf(x - 9.6) < 2.0 and z > -3.1) or (x > 1.9 and x < 5.6 and z > -3.3)
	var spots: Array = []
	var z := -1.95
	while z > -14.0:
		var deep := clampf((-z - 1.9) / 12.0, 0.0, 1.0)
		var gap := lerpf(0.24, 0.62, deep)
		var x := -9.0 - deep * 8.0
		while x < 43.0 + deep * 8.0:
			var p := Vector3(x + _rng.randf_range(-0.12, 0.12), -0.03, z + _rng.randf_range(-0.12, 0.12))
			if not clear.call(p.x, p.z):
				spots.append([p, _rng.randf(), _rng.randf_range(0.7, 1.25)])
			x += gap
		z -= lerpf(0.34, 0.95, deep)
	_grass = spread("grass", spots, Vector2(1.25, 1.0))
	(_grass.material_override as ShaderMaterial).set_shader_parameter("kind", 3)
	var blooms: Array = []
	for i in 620:                 # 花成片：绕着十来个团心撒
		var c := Vector2(-6.0 + (i % 13) * 3.7, -2.6 - float((i * 7) % 13) * 0.62)
		var p := Vector3(c.x + _rng.randfn(0.0, 1.05), 0.0, minf(c.y + _rng.randfn(0.0, 0.7), -1.95))
		if not clear.call(p.x, p.z):
			blooms.append([p, (float((i % 13) % 4) + 0.5) / 4.0 if i % 5 else _rng.randf(), _rng.randf_range(0.8, 1.2)])
	_bloom = spread("blooms", blooms, Vector2.ONE)
	(_bloom.material_override as ShaderMaterial).set_shader_parameter("kind", 2)


# ---------------------------------------------------------------- 蒙古包

## 一座包：毡墙、伞一样的顶、天窗，门朝镜头。at 是地面当中，rad 半径
func _yurt(at: Vector3, rad: float) -> void:
	var n := 30
	var wall := 1.52
	lathe(at, [[rad, 0.0], [rad, wall]], FELT, n, "felt")
	lathe(at, [[rad + 0.02, 0.0], [rad + 0.02, 0.16]], Color("#8a6a48"), n)
	for y: float in [0.52, 0.92]:    # 勒墙的绳
		lathe(at + Vector3(0, y, 0), [[rad + 0.015, 0.0], [rad + 0.03, 0.025], [rad + 0.015, 0.05]], Color("#a88a5e"), n)
	# 檐下一圈蓝边，金的菱花
	lathe(at + Vector3(0, wall - 0.30, 0), [[rad + 0.025, 0.0], [rad + 0.025, 0.30]], BLUE, n)
	for i in 26:
		var a := -PI * 0.62 + PI * 1.24 * i / 25.0
		var p := at + Vector3(sin(a), 0, cos(a)) * (rad + 0.04) + Vector3(0, wall - 0.15, 0)
		r(p, Vector3(0.13, 0.13, 0.012), a, 0.0, PI / 4.0, GOLD, "flat")
	# 顶：先缓后陡再收口
	var roof := [[rad + 0.12, wall - 0.04], [rad * 0.72, wall + 0.50], [rad * 0.44, wall + 0.86], [rad * 0.25, wall + 1.05]]
	lathe(at, roof, FELT, n, "felt")
	lathe(at + Vector3(0, 0.025, 0), [roof[2], roof[3]], BLUE, n)
	lathe(at + Vector3(0, 0.02, 0), [[rad + 0.13, wall - 0.05], [rad + 0.03, wall + 0.03]], BLUE, n)
	for i in 14:                     # 压顶的绳，从天窗拉到檐口
		var a := TAU * i / 14.0
		var d := Vector3(sin(a), 0, cos(a))
		var pts: Array = []
		for k: Array in roof:
			pts.append(at + d * (float(k[0]) + 0.02) + Vector3(0, float(k[1]) + 0.03, 0))
		rod(pts, 0.012, Color("#a88a5e"), 4)
	for i in 9:                      # 顶上朝前那面一朵一朵的云头
		var a := -0.9 + 1.8 * i / 8.0
		var k := 0.60
		var p := at + Vector3(sin(a), 0, cos(a)) * rad * k + Vector3(0, wall + 0.70, 0)
		ell(p, Vector3(0.15, 0.05, 0.10), BLUE if i % 2 else GOLD, 8, 5, "flat")
	# 天窗
	var top := at + Vector3(0, wall + 1.05, 0)
	lathe(top, [[rad * 0.26, -0.02], [rad * 0.26, 0.12], [rad * 0.20, 0.13]], Color("#a8402f"), 20)
	bx("glow", top.x - rad * 0.17, top.x + rad * 0.17, top.y + 0.06, top.y + 0.13, top.z - rad * 0.17, top.z + rad * 0.17, Color("#e9c88e"))
	for a: float in [0.0, PI / 2.0]:
		r(top + Vector3(0, 0.15, 0), Vector3(rad * 0.5, 0.05, 0.05), a, 0.0, 0.0, Color("#a8402f"))
	pole(top + Vector3(rad * 0.12, 0.0, -0.1), 0.05, 0.75, IRON, 0.05, 8)
	steam(top + Vector3(rad * 0.12, 0.8, -0.1), 2.4, 4)
	# 门：红漆木门，门楣上画着花
	var zf := at.z + rad
	b(at.x - 0.62, at.x + 0.62, 0.0, 1.62, zf - 0.30, zf + 0.06, Color("#9c3426"))
	for s: float in [-1.0, 1.0]:
		bx("glow", at.x + s * 0.27 - 0.17, at.x + s * 0.27 + 0.17, 0.92, 1.36, zf + 0.055, zf + 0.075, Color("#d8b07a"))
		b(at.x + s * 0.27 - 0.022, at.x + s * 0.27 + 0.022, 0.92, 1.36, zf + 0.07, zf + 0.09, Color("#9c3426"))
		f(at.x + s * 0.27 - 0.20, at.x + s * 0.27 + 0.20, 0.18, 0.76, zf + 0.062, BLUE)
		r(Vector3(at.x + s * 0.27, 0.47, zf + 0.072), Vector3(0.24, 0.24, 0.01), 0.0, 0.0, PI / 4.0, GOLD, "flat")
		b(at.x + s * 0.60 - 0.06, at.x + s * 0.60 + 0.06, 0.0, 1.72, zf - 0.2, zf + 0.12, GOLD.darkened(0.25))
	b(at.x - 0.72, at.x + 0.72, 1.60, 1.76, zf - 0.25, zf + 0.14, GOLD.darkened(0.1))
	b(at.x - 0.7, at.x + 0.7, 0.0, 0.08, zf, zf + 0.35, Color("#8a6a48"))


## 门口的矮桌：奶茶壶、碗、炒米、一盘奶豆腐；两边两只矮凳
func _table() -> void:
	var c := Vector3(9.6, 0, -2.35)
	b(c.x - 0.62, c.x + 0.62, 0.54, 0.60, c.z - 0.34, c.z + 0.34, Color("#a8402f"))
	f(c.x - 0.56, c.x + 0.56, 0.42, 0.53, c.z + 0.325, GOLD)
	for sx: float in [-0.5, 0.5]:
		for sz: float in [-0.25, 0.25]:
			b(c.x + sx - 0.04, c.x + sx + 0.04, 0.0, 0.54, c.z + sz - 0.04, c.z + sz + 0.04, Color("#7c2f24"))
	lathe(c + Vector3(-0.05, 0.6, -0.10), [[0.09, 0.0], [0.13, 0.05], [0.12, 0.16], [0.06, 0.24], [0.045, 0.30], [0.02, 0.33]], BRASS, 14)
	rod([c + Vector3(0.06, 0.7, -0.10), c + Vector3(0.18, 0.78, -0.10), c + Vector3(0.21, 0.86, -0.10)], 0.016, BRASS, 6)
	rod([c + Vector3(-0.17, 0.82, -0.10), c + Vector3(-0.24, 0.75, -0.10), c + Vector3(-0.17, 0.66, -0.10)], 0.013, BRASS, 6)
	for s: float in [-1.0, 1.0]:
		bowl(c + Vector3(s * 0.38, 0.6, 0.12), 0.08, 0.06, Color("#e9e4d8"), Color("#d9b48a"))
	bowl(c + Vector3(0.30, 0.6, -0.18), 0.10, 0.06, Color("#5f8fb8"), Color("#e2b85c"))
	for i in 6:
		r(c + Vector3(-0.36 + (i % 3) * 0.07, 0.625 + 0.03 * (i / 3), -0.17 + 0.02 * (i % 2)), Vector3(0.06, 0.03, 0.09), 0.3 * i, 0.0, 0.0, Color("#f6efdc"))
	steam(c + Vector3(-0.02, 0.94, -0.10), 0.9, 2)
	for s: float in [-1.0, 1.0]:
		stool(c + Vector3(s * 0.86, 0, 0.05), 0.40, 0.17, Color("#a8402f"))
	prop("bucket_wood", Vector3(7.7, 0, -3.35), 0.5, 1.0)
	prop("basket_flat", Vector3(11.6, 0, -3.1), -0.4, 1.4)
	prop("lantern_wood", Vector3(8.62, 0, -3.62), 0.2, 1.0)


# ---------------------------------------------------------------- 勒勒车、拴马桩、路牌、敖包

func _wheel(c: Vector3, rad: float) -> void:
	var rim: Array = []
	for i in 25:
		var a := TAU * i / 24.0
		rim.append(c + Vector3(cos(a) * rad, sin(a) * rad, 0))
	rod(rim, 0.042, Color("#6b4a33"), 6)
	for i in 12:
		var a := TAU * i / 12.0 + 0.1
		rod([c, c + Vector3(cos(a), sin(a), 0) * (rad - 0.02)], 0.020, Color("#8c6a48"), 5)
	rod([c - Vector3(0, 0, 0.10), c + Vector3(0, 0, 0.12)], 0.085, Color("#5a3d2c"), 9)


## 勒勒车：两只大轮子，辕子拄在地上，车上捆着毡卷
func _ox_cart(at: Vector3) -> void:
	for z: float in [-0.52, 0.42]:
		_wheel(at + Vector3(0, 0.70, z), 0.68)
	rod([at + Vector3(0, 0.70, -0.62), at + Vector3(0, 0.70, 0.55)], 0.05, Color("#5a3d2c"), 7)
	for z: float in [-0.34, 0.26]:
		rod([at + Vector3(-1.05, 0.92, z), at + Vector3(0.3, 0.80, z), at + Vector3(2.15, 0.10, z * 0.8)], 0.04, Color("#7a573c"), 6)
	for i in 8:
		r(at + Vector3(-0.95 + i * 0.20, 0.93 - 0.018 * i, -0.04), Vector3(0.15, 0.035, 0.74), 0.0, 0.0, -0.09, Color("#93704c").darkened(0.06 * (i % 3)))
	for k: Array in [[-0.62, 1.12, 0.19, FELT.darkened(0.05)], [-0.20, 1.09, 0.19, Color("#b8493a")], [-0.41, 1.42, 0.17, Color("#4d78a8")]]:
		var c := at + Vector3(k[0], k[1], -0.04)
		rod([c - Vector3(0, 0, 0.42), c + Vector3(0, 0, 0.40)], k[2], k[3], 12)
		for e: float in [0.18, 0.35]:
			rod([c + Vector3(0, 0, e * 0.6), c + Vector3(0, 0.0, e * 0.6 + 0.03)], float(k[2]) + 0.012, Color("#6b4a33"), 12)


## 拴马桩：两根雕过的木桩，中间一根绳；地上一捆草
func _hitch() -> void:
	for x: float in [22.0, 27.2]:
		pole(Vector3(x, 0, -4.25), 0.075, 1.45, Color("#7a573c"), 0.06, 9)
		ell(Vector3(x, 1.52, -4.25), Vector3(0.10, 0.10, 0.10), Color("#a8402f"), 10, 7)
		lathe(Vector3(x, 1.12, -4.25), [[0.085, 0.0], [0.085, 0.14]], BLUE, 10)
	var pts: Array = []
	for i in 13:
		var t := i / 12.0
		pts.append(Vector3(lerpf(22.0, 27.2, t), 1.22 - 0.85 * t * (1.0 - t), -4.25))
	rod(pts, 0.016, Color("#c9ad7a"), 5)
	for i in 26:
		var a := _rng.randf() * PI
		var c := Vector3(25.0 + _rng.randf_range(-0.30, 0.30), 0.05 + _rng.randf() * 0.14, -2.75 + _rng.randf_range(-0.12, 0.12))
		rod([c - Vector3(cos(a), 0.02, sin(a) * 0.4) * 0.26, c + Vector3(cos(a), 0.03, sin(a) * 0.4) * 0.26], 0.014, Color("#d2ae58").darkened(_rng.randf() * 0.2), 4)
	prop("bucket_wood", Vector3(22.05, 0, -2.5), 0.2, 0.9)


func _signpost() -> void:
	var x := 1.35
	pole(Vector3(x, 0, -2.2), 0.055, 2.35, Color("#7a573c"), 0.05, 8)
	for k: Array in [[2.02, 0.62, 1.0, "海拉尔  82 公里", Color("#e9dcc0")], [1.66, 0.62, -1.0, "河口  1480 公里", Color("#e9dcc0")]]:
		var y: float = k[0]
		var s: float = k[2]
		var pts := [Vector2(-s * 0.55, y - 0.13), Vector2(-s * 0.55, y + 0.13), Vector2(s * 0.62, y + 0.13), Vector2(s * 0.80, y), Vector2(s * 0.62, y - 0.13)]
		prism(pts, -0.02, 0.02, k[4], Transform3D(Basis.IDENTITY, Vector3(x, 0, -2.13)))
		_label(k[3], Vector3(x + s * 0.04, y, -2.10), 0.0024, Color("#4a3546"))


## 敖包：一层层垒起来的石头，顶上插柳条，彩旗从顶上拉到四面地下，石头缝里系着蓝哈达
func _ovoo() -> void:
	var tone := [Color("#a39a8c"), Color("#8d867c"), Color("#b5ab9a"), Color("#7e7a76")]
	for ring in 7:
		var rr := 1.55 - ring * 0.215
		var y := 0.10 + ring * 0.215
		var n := int(rr * 9.0) + 2
		for i in n:
			var a := TAU * (i + 0.5 * (ring % 2)) / n
			var k := _rng.randf_range(0.85, 1.2)
			ell(OVOO + Vector3(cos(a) * rr, y, sin(a) * rr), Vector3(0.24, 0.16, 0.21) * k, tone[_rng.randi() % 4], 7, 5)
	lathe(OVOO, [[1.45, 0.0], [0.16, 1.5]], Color("#6f6a66"), 12)
	var top := OVOO + Vector3(0, 1.55, 0)
	pole(top - Vector3(0, 0.3, 0), 0.05, 2.35, Color("#7a573c"), 0.04, 8)
	lathe(top + Vector3(0, 2.05, 0), [[0.05, 0.0], [0.13, 0.06], [0.05, 0.16], [0.02, 0.42]], BRASS, 10)
	for i in 22:                     # 柳条
		var a := _rng.randf() * TAU
		var s := _rng.randf_range(0.25, 0.62)
		rod([top + Vector3(cos(a) * 0.10, -0.1, sin(a) * 0.10), top + Vector3(cos(a) * s * 0.5, 0.55, sin(a) * s * 0.5), top + Vector3(cos(a) * s, _rng.randf_range(0.85, 1.25), sin(a) * s)], 0.012, Color("#8a6a42"), 4)
	for i in 9:                      # 哈达
		var a := -0.2 + PI * 1.4 * i / 8.0
		var rr := 1.25 - 0.10 * (i % 4)
		var p := OVOO + Vector3(cos(a) * rr, 0.62 + 0.2 * (i % 3), sin(a) * rr + 0.12)
		_scarf(p, [Color("#4f97e0"), Color("#f4f1ea")][i % 2], 0.42 + 0.1 * (i % 3))
	for i in 9:                      # 彩旗
		var a := PI * (0.06 + 0.88 * i / 8.0) if i < 6 else PI * (1.15 + 0.35 * (i - 6))
		var foot := OVOO + Vector3(cos(a) * 3.1, 0.12, sin(a) * 2.6)
		var from := top + Vector3(0, 1.95, 0)
		var line: Array = []
		for k in 11:
			var t := k / 10.0
			line.append(from.lerp(foot, t) - Vector3(0, 0.55 * t * (1.0 - t), 0))
		rod(line, 0.008, Color("#d8cdb4"), 3)
		for k in 10:
			var p: Vector3 = (line[k] as Vector3).lerp(line[k + 1], 0.5)
			var along: Vector3 = ((line[k + 1] as Vector3) - line[k]).normalized() * 0.115
			var blow := Vector3(0.05 * sin(k * 1.9 + i), -0.27, 0.05 * cos(k * 2.3 + i))
			var col: Color = FLAGS[(k + i) % 5]
			for q: Array in [[p - along, p + along, p + along + blow], [p - along, p + along + blow, p - along + blow]]:
				_tri(_tool("flat"), q[0], q[1], q[2], Vector3(0.1, 0.5, 0.85), col)
				_tri(_tool("flat"), q[0], q[2], q[1], Vector3(0.1, 0.5, 0.85), col)


func _scarf(at: Vector3, col: Color, ln: float) -> void:
	for s: float in [-1.0, 1.0]:
		for k in 4:
			var y0 := -ln * k / 4.0
			var y1 := -ln * (k + 1) / 4.0
			var x0 := s * 0.07 + 0.05 * sin(k * 1.4 + at.x * 5.0)
			var x1 := s * 0.07 + 0.05 * sin((k + 1) * 1.4 + at.x * 5.0)
			for q: Array in [[Vector3(x0 - 0.05, y0, 0.0), Vector3(x0 + 0.05, y0, 0.0), Vector3(x1 + 0.05, y1, 0.03)], [Vector3(x0 - 0.05, y0, 0.0), Vector3(x1 + 0.05, y1, 0.03), Vector3(x1 - 0.05, y1, 0.03)]]:
				_tri(_tool("flat"), at + q[0], at + q[1], at + q[2], Vector3(0, 0.5, 0.85), col.darkened(0.06 * (k % 2)))
				_tri(_tool("flat"), at + q[0], at + q[2], at + q[1], Vector3(0, 0.5, 0.85), col.darkened(0.06 * (k % 2)))


# ---------------------------------------------------------------- 牲口

## 一匹蒙古马：个子不高，脖子粗，鬃毛长。头朝 +X，yaw 再转。graze：低头吃草；tack：备着鞍子。s 多大，seg 几边（远处的少画）
func _horse(at: Vector3, yaw: float, coat: Color, hair: Color, graze: bool, tack: bool, s := 1.0, seg := 12) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), at)
	var up := func(k: float) -> Vector3: return Vector3(0, k, 0)
	var wide := func(k: float) -> Vector3: return Vector3(0, 0, k)
	var body: Array = []
	for g: Array in [[-0.70, 1.06, 0.09, 0.08], [-0.63, 1.04, 0.22, 0.18], [-0.44, 1.03, 0.285, 0.235], [-0.12, 0.98, 0.275, 0.245], [0.20, 0.98, 0.285, 0.23], [0.42, 1.02, 0.275, 0.185], [0.56, 1.04, 0.20, 0.13], [0.62, 1.05, 0.09, 0.07]]:
		body.append([Vector3(g[0], g[1], 0), up.call(g[2]), wide.call(g[3])])
	loft(body, coat, xf, seg)
	# 脖子、头：一串圆心，半轴垂直着走向
	var spine: Array = [[0.34, 1.10, 0.27, 0.15], [0.52, 1.04, 0.20, 0.115], [0.72, 0.86, 0.150, 0.092], [0.88, 0.64, 0.118, 0.080], [0.97, 0.47, 0.115, 0.080]] if graze \
		else [[0.34, 1.12, 0.27, 0.15], [0.54, 1.30, 0.205, 0.115], [0.70, 1.47, 0.155, 0.092], [0.83, 1.62, 0.125, 0.082], [0.90, 1.70, 0.105, 0.080]]
	var face: Array = [[0.90, 0.56, 0.06, 0.05], [0.99, 0.43, 0.115, 0.085], [1.06, 0.29, 0.092, 0.068], [1.12, 0.15, 0.066, 0.055], [1.14, 0.07, 0.060, 0.052], [1.145, 0.04, 0.03, 0.03]] if graze \
		else [[0.82, 1.74, 0.05, 0.05], [0.95, 1.66, 0.115, 0.085], [1.07, 1.55, 0.092, 0.068], [1.20, 1.43, 0.066, 0.055], [1.27, 1.37, 0.060, 0.052], [1.30, 1.345, 0.03, 0.03]]
	for chain: Array in [spine, face]:
		var rings: Array = []
		for i in chain.size():
			var a: Array = chain[maxi(i - 1, 0)]
			var c: Array = chain[mini(i + 1, chain.size() - 1)]
			var way := Vector2(c[0] - a[0], c[1] - a[1]).normalized()
			rings.append([Vector3(chain[i][0], chain[i][1], 0), Vector3(-way.y, way.x, 0) * float(chain[i][2]), wide.call(chain[i][3])])
		loft(rings, coat, xf, seg)
	# 鬃毛：贴着脖子上沿的一片，往一边垂；脑门上一绺
	var mane: Array = []
	for i in spine.size():
		var a: Array = spine[maxi(i - 1, 0)]
		var c: Array = spine[mini(i + 1, spine.size() - 1)]
		var way := Vector2(c[0] - a[0], c[1] - a[1]).normalized()
		var out := Vector3(-way.y, way.x, 0)
		mane.append([Vector3(spine[i][0], spine[i][1], 0.035) + out * float(spine[i][2]) * 0.86, out * (0.10 if i > 0 else 0.03), wide.call(0.055 if i > 0 else 0.03)])
	loft(mane, hair, xf, 7)
	var poll: Array = face[1]
	for sz: float in [-1.0, 1.0]:    # 耳朵
		var e := Vector3(float(face[0][0]) + 0.02, float(face[0][1]) + 0.05, sz * 0.055)
		loft([[e, Vector3(0.03, 0, 0), wide.call(0.022)], [e + Vector3(0.01, 0.07, sz * 0.01), Vector3(0.026, 0, 0), wide.call(0.014)], [e + Vector3(0.03, 0.14, sz * 0.015), Vector3(0.004, 0, 0), wide.call(0.004)]], coat.darkened(0.08), xf, 6)
		if seg > 8:
			loft([[Vector3(float(poll[0]) + 0.035, float(poll[1]) + 0.015, sz * 0.070), Vector3(0.018, 0, 0), up.call(0.016)], [Vector3(float(poll[0]) + 0.035, float(poll[1]) + 0.015, sz * 0.090), Vector3(0.013, 0, 0), up.call(0.012)]], Color("#1c1416"), xf, 7)
	loft([[Vector3(-0.66, 1.18, 0), Vector3(0.05, 0, 0), wide.call(0.05)], [Vector3(-0.80, 1.06, 0), Vector3(0.06, 0, 0), wide.call(0.055)], [Vector3(-0.87, 0.78, 0), Vector3(0.085, 0, 0), wide.call(0.065)], [Vector3(-0.86, 0.46, 0), Vector3(0.07, 0, 0), wide.call(0.055)], [Vector3(-0.83, 0.24, 0), Vector3(0.015, 0, 0), wide.call(0.015)]], hair, xf, 8)
	# 腿：前腿直，后腿有飞节；一前一后错开站
	for sz: float in [-1.0, 1.0]:
		var fx := 0.40 + 0.07 * sz
		var hx := -0.50 - 0.08 * sz
		var z := sz * 0.115
		_leg([[fx, 0.98, 0.115, 0.075], [fx + 0.02, 0.72, 0.078, 0.058], [fx + 0.02, 0.50, 0.050, 0.046], [fx + 0.01, 0.42, 0.038, 0.034], [fx + 0.01, 0.17, 0.034, 0.032], [fx + 0.03, 0.09, 0.044, 0.040]], z, coat, hair, xf)
		_leg([[hx + 0.02, 1.02, 0.175, 0.095], [hx + 0.02, 0.78, 0.120, 0.075], [hx - 0.06, 0.58, 0.066, 0.050], [hx - 0.09, 0.48, 0.052, 0.042], [hx - 0.06, 0.19, 0.036, 0.033], [hx - 0.03, 0.09, 0.046, 0.041]], z * 1.05, coat, hair, xf)
	if not tack:
		return
	var rug: Array = []
	for g: Array in [[-0.27, 0.99, 0.292, 0.256], [-0.05, 0.985, 0.292, 0.260], [0.19, 0.985, 0.300, 0.246]]:
		rug.append([Vector3(g[0], g[1], 0), up.call(g[2]), wide.call(g[3])])
	loft(rug, Color("#b8402f"), xf, 14)
	loft([[Vector3(-0.24, 1.29, 0), up.call(0.10), wide.call(0.13)], [Vector3(-0.15, 1.27, 0), up.call(0.045), wide.call(0.17)], [Vector3(0.05, 1.27, 0), up.call(0.045), wide.call(0.15)], [Vector3(0.14, 1.32, 0), up.call(0.11), wide.call(0.09)]], Color("#7a4a2c"), xf, 9)
	loft([[Vector3(-0.255, 1.31, 0), up.call(0.115), wide.call(0.14)], [Vector3(-0.235, 1.31, 0), up.call(0.115), wide.call(0.14)]], GOLD, xf, 9)
	rod([xf * Vector3(-0.02, 1.2, 0.27), xf * Vector3(0.0, 0.80, 0.29)], 0.012, Color("#5a3a28"), 5)
	loft([[Vector3(-0.05, 0.70, 0.29), Vector3(0.012, 0, 0), wide.call(0.06)], [Vector3(0.0, 0.82, 0.29), Vector3(0.05, 0.0, 0), wide.call(0.03)], [Vector3(0.05, 0.70, 0.29), Vector3(0.012, 0, 0), wide.call(0.06)]], BRASS, xf, 6)
	rod([xf * Vector3(1.16, 1.50, 0.06), xf * Vector3(0.9, 1.25, 0.16), xf * Vector3(0.2, 1.33, 0.05)], 0.010, Color("#5a3a28"), 4)


func _leg(prof: Array, z: float, coat: Color, hair: Color, xf: Transform3D) -> void:
	var rings: Array = []
	for g: Array in prof:
		rings.append([Vector3(g[0], g[1], z), Vector3(g[2], 0, 0), Vector3(0, 0, g[3])])
	loft(rings, coat, xf, 8)
	var c: Vector3 = rings[-1][0]
	loft([[c, Vector3(0.046, 0, 0), Vector3(0, 0, 0.043)], [c + Vector3(0.02, -0.09, 0), Vector3(0.066, 0, 0), Vector3(0, 0, 0.055)]], hair.darkened(0.2), xf, 8)


## 坡上的：几座远远的包、一群羊、河弯里喝水的马、秋天的草卷
func _herds() -> void:
	for h: Array in [[26.0, -27.0, 2.3], [31.5, -29.5, 2.0], [-6.0, -31.0, 2.4], [18.5, -44.0, 2.4]]:
		var c := Vector3(h[0], _lie(h[1]) - 0.15, h[1])
		var rr: float = h[2]
		lathe(c, [[rr, 0.0], [rr, 1.6]], FELT, 14, "felt")
		lathe(c, [[rr + 0.12, 1.5], [rr * 0.62, 2.15], [rr * 0.2, 2.65], [0.02, 2.7]], FELT, 14, "felt")
		lathe(c, [[rr + 0.03, 1.28], [rr + 0.03, 1.56]], BLUE, 14)
		b(c.x - 0.5, c.x + 0.5, c.y, c.y + 1.5, c.z + rr - 0.2, c.z + rr + 0.08, Color("#9c3426"))
		steam(c + Vector3(0.2, 2.9, 0), 4.0, 3)
	for flock: Array in [[1.0, -21.5, 17, 3.4], [27.0, -22.5, 14, 3.0], [22.0, -60.0, 16, 6.0]]:
		for i in int(flock[2]):
			var x: float = flock[0] + _rng.randfn(0.0, flock[3])
			var z: float = flock[1] + _rng.randfn(0.0, 1.1)
			var y := _lie(z) - 0.1
			var turn := 1.0 if _rng.randf() < 0.6 else -1.0
			ell(Vector3(x, y + 0.56, z), Vector3(0.50, 0.30, 0.27), Color("#f1ebdd").darkened(_rng.randf() * 0.08), 8, 6, "wool")
			ell(Vector3(x + turn * 0.56, y + 0.52, z + 0.05), Vector3(0.16, 0.13, 0.11), Color("#3a302c") if _rng.randf() < 0.6 else Color("#e6dcc8"), 6, 5)
			for lx: float in [-0.26, 0.26]:
				b(x + lx - 0.04, x + lx + 0.04, y, y + 0.4, z - 0.06, z + 0.06, Color("#5a4a40"))
	for h: Array in [[16.4, -22.6, 0.3, 0, true], [18.8, -23.6, 2.8, 1, false], [14.6, -27.6, 0.0, 2, true], [20.6, -30.4, 3.3, 0, true], [16.8, -29.0, 0.5, 3, false], [6.4, -26.0, 3.0, 1, true]]:
		var coat: Color = [Color("#8c4a2c"), Color("#c79a5e"), Color("#e9e2d4"), Color("#4a342c")][h[3]]
		_horse(Vector3(h[0], _lie(h[1]) - 0.05, h[1]), h[2], coat, coat.darkened(0.55), h[4], false, 1.15, 7)


## 秋天打好的草卷：一个个圆滚滚地躺在坡上，近的比人高半截，远的一串小点，坡有多大一眼就看出来
func _bales() -> void:
	var at: Array = [[14.3, -12.2], [20.6, -9.0], [24.8, -12.6], [5.8, -15.5], [-3.0, -13.4], [35.6, -10.8]]
	for i in 34:
		at.append([-22.0 + (i * 17) % 80 + _rng.randf_range(-1.5, 1.5), -19.0 - (i % 6) * 7.2 - _rng.randf() * 3.0])
	for k: Array in at:
		var turn := _rng.randf_range(-0.7, 0.7)
		var c := Vector3(k[0], _lie(k[1]) + 0.62, k[1])
		var ax := Vector3(cos(turn), 0, sin(turn)) * 0.62
		var near: bool = k[1] > -16.0
		var col := Color("#d9ae52").darkened(_rng.randf() * 0.10)
		var side := Vector3(-ax.z, 0, ax.x).normalized()
		var ring := func(at_k: float, rr: float) -> Array: return [c + ax * at_k, Vector3(0, rr, 0), side * rr]
		loft([ring.call(-1.0, 0.70), ring.call(1.0, 0.70)], col, Transform3D.IDENTITY, 18 if near else 10, "wool")
		if near:
			for e: float in [-0.55, 0.0, 0.55]:      # 捆的绳
				loft([ring.call(e - 0.03, 0.712), ring.call(e + 0.03, 0.712)], col.darkened(0.28), Transform3D.IDENTITY, 18, "wool")
			for rr: float in [0.54, 0.36, 0.18]:      # 断面上一圈圈卷起来的
				for e: float in [-1.0, 1.0]:
					loft([ring.call(e, rr), ring.call(e * (1.04 - rr * 0.05), rr)], col.lightened(0.10) if rr != 0.36 else col.darkened(0.14), Transform3D.IDENTITY, 14, "wool")


func _lights() -> void:
	flames(FIRE)
	for k: Array in [[9.6, 2.5, 1.35], [3.4, 2.4, 1.1], [24.4, 2.6, 1.0], [30.6, 2.6, 1.05]]:
		_flood(Vector3(k[0], k[1], 0.45), Color(1.0, 0.72, 0.46), 6.6, k[2])
	_add_lamp(Vector3(9.6, 1.6, -3.1), Color(1.0, 0.66, 0.34), 5.0, 1.3)


func set_season(season: String) -> void:
	super.set_season(season)
	var s: Dictionary = SEASONS[season]
	for i in 3:
		_land.set_shader_parameter(["leaf_a", "leaf_b", "leaf_c"][i], Color(str(s.hill[i])))
	_land.set_shader_parameter("bloom", Color(str(s.hill[3])))
	_land.set_shader_parameter("bloom_k", float(s.hill[4]))
	_land.set_shader_parameter("snow_min", 0.7 if season == "winter" else 0.0)
	(_mat("lawn") as ShaderMaterial).set_shader_parameter("col_a", Color(str(s.lawn)))
	_brook.set_shader_parameter("ice", 1.0 if season == "winter" else 0.0)
	var g: ShaderMaterial = _grass.material_override
	g.set_shader_parameter("stem", Color(str(s.stem)))
	g.set_shader_parameter("tall", float(s.tall))
	for i in 4:
		g.set_shader_parameter("c%d" % i, Color(str(s.tips[i])))
	var bl: Array = s.bloom
	_bloom.visible = not bl.is_empty()
	if not bl.is_empty():
		var m: ShaderMaterial = _bloom.material_override
		m.set_shader_parameter("stem", Color(str(s.stem)))
		m.set_shader_parameter("tall", 0.40 if season == "summer" else 0.27)
		for i in 4:
			m.set_shader_parameter("c%d" % i, Color(str(bl[i])))
