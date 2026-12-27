extends "res://scripts/world3d/place3d.gd"
## 动物园（content/maps/zoo.yaml，宽 38 米）。
##   0..9 门口（石头门垛上一对浮雕、导游图、卖胡萝卜的）、9..23 猴山（矮墙围着一座假山，猴子荡秋千）、23..38 大象和熊猫（象馆的圆顶房子、水池、竹子）。

const W := 38.0
const ZF := 1.0
const Vista := preload("res://scripts/world3d/vista3d.gd")
const CASCADE := preload("res://shaders/3d/cascade.gdshader")
const STONE := Color("#d6cfc3")
const STONE_D := Color("#a49c94")
const CREAM := Color("#f5eedf")
const RAIL := Color("#2e8b7a")
const FUR := Color("#a87848")
const FACE := Color("#e8b99a")
const ELE := Color("#8d8f98")
const BAMBOO := Color("#6f9a4a")
const HILL := Vector3(16.0, 0.0, -7.6)

var _rt := 0.0
var _hills: Vista         ## 墙外头的青山和塔，和公园看见的是同一片（art3d/vista/park.res）
var _movers: Array = []   ## [Node3D, 哪一种, 起手]：秋千上的猴、象鼻子、吃竹子的爪子


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 83
	look = p_look
	_base_mats()
	extra_mats.merge({
		"slab": [2, "#d3c8ba", "#a99d90", Vector2(0.7, 0.7), 0.9, 0.7, 0.3, 0.12, 0.0],
		"rock": [0, "#ffffff", "#000000", Vector2.ONE, 0.95, 1.0, 0.6, 0.16, 0.0],
		"sand": [6, "#dcc9a4", "#000000", Vector2.ONE, 0.95, 0.8, 0.2, 0.1, 0.0],
		"lawn": [6, "#86a862", "#000000", Vector2.ONE, 0.95, 0.8, 0.0, 0.1, 0.0],
	})
	open_dry.append(_dry_lo.size())
	_dry(Vector3(28.0, -0.05, -13.0), Vector3(33.2, 5.0, -8.8))
	_begin()
	_ground()
	_gate()
	part("gate")
	for x in [3.75, 6.25]:
		lantern(Vector3(x, 2.62, -2.2), 1.35)
	_begin()
	_monkey_hill()
	part("hill")
	_monkeys()
	_begin()
	_elephant_house()
	_panda_yard()
	part("yards")
	_elephant()
	_panda()
	_begin()
	_far()
	part("far", false)
	_begin()
	crowd(10.6, 12.8, -2.5, 3, 0.3)
	crowd(18.8, 21.6, -2.5, 4, 0.3)
	crowd(26.0, 27.6, -2.7, 2, 0.2)
	bystander(Vector3(33.6, 0.0, -2.5), 1.68, Color("#6a7f94"), IRON)
	bystander(Vector3(34.15, 0.0, -2.45), 1.05, Color("#d9583e"), Color("#3f5a7a"))
	part("crowd", false)
	_season()
	_lights()
	set_look(look)
	_props_in(["winter"], [["snowman", Vector3(13.6, 0, -1.6), 0.1, 1.0], ["snow_heap", Vector3(24.6, 0, -1.5), 0.0, 0.8]], [[4.0, 13.0, 0.7], [32.0, 25.0, 0.75]])
	set_season(season)


func _ground() -> void:
	bx("slab", -6.0, W + 6.0, -0.06, 0.0, -3.1, ZF)
	kerb_road(-6.0, W + 6.0, ZF)
	bx("lawn", -40.0, W + 40.0, -0.12, -0.02, -60.0, -3.1)
	bx("sand", 22.8, W + 8.0, -0.06, 0.0, -12.0, -3.1)


# ---------------------------------------------------------------- 门口

func _gate() -> void:
	# 两座石头门垛，顶上各蹲一只石狮子崽；横梁是一道弧，嵌着字
	for x in [2.9, 7.1]:
		b(x - 0.55, x + 0.55, 0.0, 2.7, -2.9, -1.9, Color("#d9a45c"))      # 刷了黄漆的门垛：冬天满地灰白，门口得有一块暖的
		b(x - 0.65, x + 0.65, 0.0, 0.3, -3.0, -1.8, STONE_D)
		b(x - 0.65, x + 0.65, 2.7, 2.86, -3.0, -1.8, STONE_D)
		f(x - 0.42, x + 0.42, 0.55, 2.4, -1.9, STONE_D)
		f(x - 0.37, x + 0.37, 0.6, 2.35, -1.895, CREAM)
	_giraffe_relief(2.9)
	_elephant_relief(7.1)
	var top: Array = arc(5.0, 2.55, 1.6, 1.15, 16)
	var low: Array = arc(5.0, 2.55, 1.6, 0.55, 16)
	low.reverse()
	prism(top + low, -2.5, -2.3, RAIL)
	var name_x := [3.98, 4.48, 5.0, 5.52, 6.02]
	for i in 5:
		var q := (float(name_x[i]) - 5.0) / 1.6
		_label("河口动物园"[i], Vector3(name_x[i], 2.55 + 0.85 * sqrt(maxf(0.0, 1.0 - q * q)) - 0.02, -2.285), 0.0084, Color("#ffe9b8"))
	for i in 10:
		var a := PI * (i + 0.5) / 10.0
		ell(Vector3(5.0 + cos(a) * 1.68, 2.55 + sin(a) * 1.22, -2.4), Vector3.ONE * 0.05, Color("#fff0c4"), 6, 4, "glow")
	# 边上的铁栅栏
	for p in [[-6.0, 2.3], [7.7, 9.3]]:
		var n := int((float(p[1]) - float(p[0])) / 0.34)
		for i in n + 1:
			var x := lerpf(p[0], p[1], float(i) / n)
			rod([Vector3(x, 0.1, -2.6), Vector3(x, 1.8, -2.6)], 0.016, RAIL, 5)
		for y in [0.2, 1.66]:
			b(p[0], p[1], y, y + 0.05, -2.62, -2.58, RAIL)
	# 导游图：一块大木牌，画着弯弯的路和一只只小动物
	for x in [0.45, 1.95]:
		pole(Vector3(x, 0.0, -1.95), 0.045, 2.1, WOOD, 0.045, 7)
	b(0.3, 2.1, 0.8, 1.95, -1.98, -1.9, WOOD_D)
	f(0.38, 2.02, 0.88, 1.87, -1.9, Color("#e4dcb4"))
	for e in [[0.75, 1.55, "#8fb07a"], [1.6, 1.6, "#8fb07a"], [1.15, 1.12, "#8fb07a"], [1.72, 1.12, "#7fb0bc"]]:
		ell(Vector3(e[0], e[1], -1.897), Vector3(0.24, 0.17, 0.002), Color(str(e[2])), 12, 4, "flat")
	rod([Vector3(0.45, 1.0, -1.893), Vector3(0.85, 1.3, -1.893), Vector3(1.2, 1.38, -1.893), Vector3(1.5, 1.3, -1.893), Vector3(1.95, 1.4, -1.893)], 0.016, Color("#c9874a"), 4)
	for e in [[0.75, 1.55, "#a87848"], [1.6, 1.6, "#8d8f98"], [1.15, 1.12, "#2b2a33"], [1.72, 1.12, "#e88fa4"]]:
		ell(Vector3(e[0], e[1], -1.89), Vector3(0.07, 0.055, 0.004), Color(str(e[2])), 9, 5, "flat")
		ell(Vector3(float(e[0]) + 0.07, float(e[1]) + 0.05, -1.889), Vector3(0.036, 0.036, 0.004), Color(str(e[2])), 8, 4, "flat")
	b(0.2, 2.2, 1.95, 2.05, -2.05, -1.82, RAIL)
	# 卖胡萝卜的小车
	b(8.0, 9.1, 0.5, 0.86, -1.7, -1.1, Color("#d98a3c"))
	b(7.95, 9.15, 0.86, 0.9, -1.75, -1.05, WOOD_L)
	for x in [8.2, 8.9]:
		prism(arc(x, 0.28, 0.27, 0.27, 16, 0.0, TAU - 0.39), -1.12, -1.06, IRON)
		prism(arc(x, 0.28, 0.2, 0.2, 14, 0.0, TAU - 0.45), -1.06, -1.05, Color("#d9cdb0"), Transform3D.IDENTITY, "flat")
	for i in 9:
		var cx := 8.1 + (i % 5) * 0.2
		var cz := -1.5 + (i / 5) * 0.2
		rod([Vector3(cx, 0.94, cz), Vector3(cx + 0.02, 0.97, cz + 0.22)], 0.034, Color("#e8762c"), 6)
		ell(Vector3(cx, 0.97, cz - 0.05), Vector3(0.06, 0.05, 0.06), BAMBOO, 6, 4)
	pole(Vector3(8.02, 0.9, -1.7), 0.02, 1.35, WOOD, 0.02, 6)
	pole(Vector3(9.08, 0.9, -1.7), 0.02, 1.35, WOOD, 0.02, 6)
	awning(7.85, 9.25, 2.12, -1.95, -0.95, 0.3, [Color("#e8a03c"), CREAM], 0.2)
	b(8.2, 8.9, 1.15, 1.4, -1.09, -1.06, CREAM)
	_label("喂 大 象", Vector3(8.55, 1.275, -1.05), 0.0048, Color("#b8482c"))
	# 进门一头石象，在两根门垛当中看着人
	b(3.9, 6.1, 0.0, 0.7, -4.5, -3.35, STONE)
	b(3.8, 6.2, 0.7, 0.8, -4.6, -3.25, STONE_D)
	prop("elephant_stone", Vector3(5.0, 0.8, -3.95), 0.2, 1.15)
	_tree(Vector3(-0.8, 0.0, -4.6), 1.5, "huai")
	_tree(Vector3(9.9, 0.0, -5.2), 1.4, "huai")


func _giraffe_relief(x: float) -> void:
	var c := Color("#d9a03e")
	prism([Vector2(x - 0.22, 0.65), Vector2(x - 0.12, 0.65), Vector2(x - 0.1, 1.1), Vector2(x + 0.04, 1.1), Vector2(x + 0.06, 0.65), Vector2(x + 0.14, 0.65), Vector2(x + 0.14, 1.3), Vector2(x + 0.22, 1.95), Vector2(x + 0.33, 2.0), Vector2(x + 0.33, 2.1), Vector2(x + 0.16, 2.18), Vector2(x + 0.1, 2.05), Vector2(x - 0.02, 1.42), Vector2(x - 0.2, 1.36)], -1.89, -1.86, c)
	for e in [[-0.12, 1.24], [0.02, 1.2], [0.05, 1.45], [0.1, 1.7], [0.14, 1.92], [-0.16, 0.95]]:
		ell(Vector3(x + float(e[0]), e[1], -1.857), Vector3(0.035, 0.05, 0.003), Color("#9a5c30"), 7, 4, "flat")


func _elephant_relief(x: float) -> void:
	ell(Vector3(x + 0.05, 1.45, -1.885), Vector3(0.3, 0.26, 0.03), ELE, 14, 6)
	for q in [-0.14, 0.2]:
		b(x + q - 0.07, x + q + 0.07, 0.95, 1.4, -1.89, -1.865, ELE)
	ell(Vector3(x - 0.2, 1.62, -1.87), Vector3(0.15, 0.17, 0.03), ELE.lightened(0.06), 12, 6)
	ell(Vector3(x - 0.09, 1.62, -1.85), Vector3(0.1, 0.14, 0.015), ELE.lightened(0.18), 10, 5)
	rod([Vector3(x - 0.3, 1.55, -1.86), Vector3(x - 0.34, 1.25, -1.86), Vector3(x - 0.27, 1.05, -1.86)], 0.04, ELE.lightened(0.06), 6)


# ---------------------------------------------------------------- 猴山

func _monkey_hill() -> void:
	# 一圈矮墙，墙头磨亮了，一格一格画着小动物；里头一汪水，水当中一座假山
	b(10.4, 22.2, 0.0, 0.60, -3.7, -3.4, STONE)
	b(10.3, 22.3, 0.60, 0.70, -3.78, -3.3, CREAM)
	for i in 6:
		_mural(10.9 + i * 1.95, i)
	for x in [10.5, 22.1]:
		b(x - 0.2, x + 0.2, 0.0, 0.86, -3.8, -3.3, STONE_D)
	bx("sand", 10.6, 22.0, -0.1, -0.01, -11.5, -3.7)
	_rocks()
	# 洞、木头架子、秋千的横梁
	ell(HILL + Vector3(-2.3, 0.95, 1.66), Vector3(0.42, 0.55, 0.1), Color("#4a3c30"), 12, 6, "flat")
	ell(HILL + Vector3(2.3, 1.3, 1.55), Vector3(0.3, 0.32, 0.1), Color("#4a3c30"), 10, 6, "flat")
	for x in [11.5, 14.2]:
		pole(Vector3(x, 0.0, -5.4), 0.07, 3.0, WOOD, 0.06, 7)
	rod([Vector3(11.3, 2.95, -5.4), Vector3(14.4, 3.0, -5.4)], 0.06, WOOD, 7)
	pole(Vector3(20.6, 0.0, -5.6), 0.09, 3.1, WOOD, 0.06, 7)
	for e in [[0.9, 2.2, 0.9], [-0.8, 1.7, 0.7], [0.7, 2.9, 0.5]]:
		rod([Vector3(20.6, e[1], -5.6), Vector3(20.6 + float(e[0]), float(e[1]) + 0.35, -5.6)], 0.045, WOOD, 6)
	_wire(Vector3(14.2, 2.9, -5.4), Vector3(20.6, 3.0, -5.6), 0.5)
	# 告示：别扔东西
	b(19.0, 20.5, 0.86, 1.30, -3.62, -3.56, CREAM)
	pole(Vector3(19.75, 0.66, -3.6), 0.03, 0.22, IRON, 0.03, 6)
	_label("别逗它，它记仇", Vector3(19.75, 1.08, -3.55), 0.0042, Color("#b8482c"))
	# 墙边垫脚的砖，个子矮的都站过
	b(13.1, 13.7, 0.0, 0.16, -3.3, -3.0, Color("#9c5546"))
	globe_lamp(Vector3(10.0, 0.0, -2.8), 3.2)
	globe_lamp(Vector3(22.9, 0.0, -2.8), 3.2)
	for i in 4:
		b(14.6, 16.4, 0.42, 0.45, -2.72 + i * 0.09, -2.66 + i * 0.09, WOOD_L)
	for x in [14.7, 16.3]:
		b(x - 0.03, x + 0.03, 0.0, 0.42, -2.7, -2.4, IRON)


## 假山：青灰的石头一层层叠上去，朝天的面长着青苔；山腰跌下一道水，落进前头那一汪
func _rocks() -> void:
	var st := _tool("rock")
	for e in [[-2.4, 0.4, 0.4, 1.9, 1.6, 1.3], [0.0, 0.7, -0.3, 1.9, 2.8, 1.5], [2.1, 0.5, 0.3, 1.7, 1.9, 1.3], [-0.9, 2.0, -0.4, 1.1, 1.9, 1.0], [0.9, 2.6, -0.5, 0.85, 1.6, 0.9], [3.6, 0.2, 0.5, 1.0, 0.9, 0.9], [-3.9, 0.2, 0.5, 0.9, 0.8, 0.8]]:
		var c := Color("#8f8f9c").lerp(Color("#b7aca2"), fposmod(float(e[0]) * 0.37, 1.0))
		_ell_into(st, HILL + Vector3(e[0], e[1], e[2]), Vector3(e[3], e[4], e[5]), c, 7, 5)
	# 叠石：一块块带棱的，插在两座山包中间
	for k: Array in [[-3.2, 0.0, 1.25, 0.8, 0.95], [-1.45, 0.0, 1.45, 0.75, 1.55], [-0.75, 0.0, 1.15, 0.55, 2.35], [1.15, 0.0, 1.35, 0.60, 1.75], [1.55, 0.0, 0.9, 0.62, 2.55], [3.0, 0.0, 1.35, 0.70, 0.95], [4.4, 0.0, 0.7, 0.55, 0.7], [-4.7, 0.0, 0.6, 0.6, 0.65], [0.3, 2.6, 0.2, 0.62, 0.75]]:
		var pts: Array = []
		for i in 7:
			var a := TAU * i / 7.0 + float(k[0])
			pts.append(Vector2(cos(a) * float(k[3]) * _rng.randf_range(0.78, 1.08), sin(a) * float(k[3]) * 0.75 * _rng.randf_range(0.8, 1.05)))
		var at := Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), HILL + Vector3(k[0], 0.0, k[2]))
		prism(pts, k[1], float(k[1]) + float(k[4]), Color("#9a97a2") if int(float(k[0]) * 10.0) % 2 else Color("#ada59e"), at)
		var moss: Array = pts.map(func(q: Vector2) -> Vector2: return q * 0.94)
		prism(moss, float(k[1]) + float(k[4]), float(k[1]) + float(k[4]) + 0.06, Color("#86a75c"), at)
	# 山头和水边的绿：小树两棵、灌木几丛
	_tree(HILL + Vector3(-1.9, 1.7, -0.7), 0.62, "huai")
	_tree(HILL + Vector3(2.9, 1.6, -0.6), 0.55, "maple")
	for h: Array in [[-3.6, 0.75, 1.0, 1.0, 0.34], [-0.2, 3.25, 0.5, 0.7, 0.26], [3.75, 0.9, 1.1, 0.8, 0.30], [1.0, 1.85, 1.5, 0.7, 0.24], [-5.2, 0.4, 0.4, 1.2, 0.50], [5.4, 0.4, 0.3, 1.3, 0.55]]:
		_hedge(HILL + Vector3(h[0], h[1], h[2]), h[3], h[4])
	_water()


func _water() -> void:
	var fall := ShaderMaterial.new()
	fall.shader = CASCADE
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var line := [[0.10, 3.10, 0.95, 0.20], [0.12, 2.95, 1.22, 0.24], [0.16, 2.05, 1.40, 0.27], [0.20, 1.95, 1.70, 0.34], [0.24, 1.15, 1.80, 0.38], [0.26, 1.06, 2.05, 0.46], [0.30, 0.48, 2.12, 0.52]]
	var run := 0.0
	for i in line.size() - 1:
		var p: Array = line[i]
		var q: Array = line[i + 1]
		var a := HILL + Vector3(p[0], p[1], p[2])
		var c := HILL + Vector3(q[0], q[1], q[2])
		var next := run + a.distance_to(c)
		var n := Vector3(0, absf(c.z - a.z), absf(a.y - c.y)).normalized()
		for v: Array in [[a, -1.0, p[3], run], [a, 1.0, p[3], run], [c, 1.0, q[3], next], [a, -1.0, p[3], run], [c, 1.0, q[3], next], [c, -1.0, q[3], next]]:
			st.set_normal(n)
			st.set_uv(Vector2(0.5 + float(v[1]) * 0.5, v[3]))
			st.add_vertex((v[0] as Vector3) + Vector3(float(v[1]) * float(v[2]), 0, 0))
		run = next
	fall.set_shader_parameter("ln", run)
	var pool := ShaderMaterial.new()
	pool.shader = CASCADE
	pool.set_shader_parameter("still", 1.0)
	var flat_ := QuadMesh.new()
	flat_.size = Vector2(11.2, 3.2)
	for w: Array in [["fall", st.commit(), fall, Vector3.ZERO, 0.0], ["pool", flat_, pool, Vector3(16.3, 0.46, -5.3), -PI / 2.0]]:
		var mi := MeshInstance3D.new()
		mi.name = w[0]
		mi.mesh = w[1]
		mi.material_override = w[2]
		mi.position = w[3]
		mi.rotation.x = w[4]
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


## 墙上一格画：底色一格一个，上头一只白的小动物（象、鸭子、鱼、龟、兔子、蜗牛）
func _mural(x: float, i: int) -> void:
	f(x, x + 1.4, 0.08, 0.53, -3.4, [Color("#3f9a94"), Color("#e8a548"), Color("#5a8fc4"), Color("#d9705c"), Color("#7fa85c"), Color("#c98ab0")][i])
	var c := Vector3(x + 0.7, 0.28, -3.394)
	var w := Color("#fbf6ea")
	var shapes: Array = [
		[[0.0, 0.04, 0.17, 0.11], [0.19, 0.08, 0.09, 0.09], [-0.09, -0.09, 0.035, 0.08], [0.08, -0.09, 0.035, 0.08], [0.28, 0.0, 0.025, 0.10]],
		[[0.0, -0.02, 0.17, 0.09], [0.15, 0.10, 0.075, 0.07], [0.24, 0.09, 0.05, 0.02], [-0.18, 0.04, 0.06, 0.04]],
		[[0.02, 0.0, 0.19, 0.09], [-0.21, 0.05, 0.05, 0.07], [-0.21, -0.05, 0.05, 0.07], [0.0, 0.09, 0.06, 0.05]],
		[[0.0, 0.02, 0.17, 0.12], [0.21, 0.0, 0.06, 0.05], [-0.10, -0.10, 0.05, 0.035], [0.10, -0.10, 0.05, 0.035]],
		[[-0.02, -0.04, 0.14, 0.10], [0.12, 0.05, 0.08, 0.07], [0.10, 0.16, 0.025, 0.08], [0.16, 0.15, 0.025, 0.08], [-0.16, -0.02, 0.04, 0.04]],
		[[-0.02, 0.03, 0.13, 0.12], [0.06, -0.10, 0.22, 0.035], [0.24, 0.0, 0.03, 0.10]],
	]
	for e: Array in shapes[i]:
		ell(c + Vector3(e[0], e[1], 0), Vector3(e[2], e[3], 0.003), w, 12, 4, "flat")


## 一只猴，坐着，脸朝镜头。arm 1 = 两只手往上够（吊着）
func _monkey(up := false, s := 1.0) -> void:
	ell(Vector3(0, 0.2, 0) * s, Vector3(0.15, 0.2, 0.13) * s, FUR, 10, 7)
	ell(Vector3(0, 0.2, 0.08) * s, Vector3(0.09, 0.14, 0.07) * s, FUR.lightened(0.25), 9, 6)
	ell(Vector3(0, 0.47, 0.02) * s, Vector3(0.13, 0.125, 0.12) * s, FUR, 11, 7)
	ell(Vector3(0, 0.45, 0.1) * s, Vector3(0.085, 0.085, 0.05) * s, FACE, 10, 6)
	for q in [-1.0, 1.0]:
		ell(Vector3(q * 0.13, 0.49, 0.01) * s, Vector3(0.04, 0.05, 0.02) * s, FACE, 7, 5)
		ell(Vector3(q * 0.032, 0.475, 0.145) * s, Vector3(0.012, 0.015, 0.008) * s, Color("#231d20"), 6, 4, "flat")
		if up:
			rod([Vector3(q * 0.1, 0.32, 0) * s, Vector3(q * 0.17, 0.55, 0) * s, Vector3(q * 0.12, 0.8, 0) * s], 0.032 * s, FUR, 6)
		else:
			rod([Vector3(q * 0.11, 0.3, 0.02) * s, Vector3(q * 0.19, 0.17, 0.09) * s, Vector3(q * 0.08, 0.1, 0.17) * s], 0.032 * s, FUR, 6)
		rod([Vector3(q * 0.08, 0.08, 0.02) * s, Vector3(q * 0.17, 0.14, 0.13) * s, Vector3(q * 0.13, 0.0, 0.17) * s], 0.036 * s, FUR, 6)
	rod([Vector3(0.05, 0.08, -0.1) * s, Vector3(0.24, 0.05, -0.12) * s, Vector3(0.34, 0.2, -0.1) * s, Vector3(0.28, 0.32, -0.1) * s], 0.02 * s, FUR, 5)


func _place(at: Vector3, kind: String, phase: float, build_it: Callable, yaw := 0.0) -> Node3D:
	_begin()
	build_it.call()
	var n := Node3D.new()
	n.position = at
	n.rotation.y = yaw
	add_child(n)
	_commit(n, true)
	if kind != "":
		_movers.append([n, kind, phase])
	return n


func _monkeys() -> void:
	_place(HILL + Vector3(-0.1, 3.75, -0.2), "bob", 0.0, func() -> void: _monkey(false, 1.25))
	_place(HILL + Vector3(-2.4, 1.85, 0.6), "bob", 1.3, func() -> void: _monkey(false, 1.0), 0.4)
	_place(HILL + Vector3(-2.05, 1.8, 0.75), "bob", 2.1, func() -> void: _monkey(false, 0.62), -0.3)
	_place(HILL + Vector3(2.3, 2.2, 0.5), "bob", 3.0, func() -> void: _monkey(false, 1.0), -0.5)
	_place(HILL + Vector3(3.7, 0.95, 1.0), "bob", 4.4, func() -> void: _monkey(false, 0.9), 0.3)
	_place(Vector3(20.6, 3.05, -5.6), "bob", 5.0, func() -> void: _monkey(false, 0.8))
	# 荡秋千的：两根绳吊着一块木板；旁边那只吊在绳子上晃
	var seat := _place(Vector3(12.8, 2.95, -5.4), "swing", 0.0, func() -> void:
		for q in [-0.22, 0.22]:
			rod([Vector3(q, 0, 0), Vector3(q, -1.6, 0)], 0.014, Color("#c9b48a"), 4)
		b(-0.34, 0.34, -1.66, -1.6, -0.12, 0.12, WOOD_L))
	_ride(seat, Vector3(0, -1.6, 0.02), false)
	_ride(_place(Vector3(17.6, 2.55, -5.5), "swing", 1.8, func() -> void: pass), Vector3(0, -0.74, 0), true)


## 把一只猴挂到会晃的节点底下
func _ride(on: Node3D, at: Vector3, up: bool) -> void:
	_begin()
	_monkey(up, 0.95)
	var n := Node3D.new()
	n.position = at
	on.add_child(n)
	_commit(n, true)


# ---------------------------------------------------------------- 大象、熊猫

func _elephant_house() -> void:
	# 象馆：圆顶、拱门，像个外国城堡
	b(28.0, 33.2, 0.0, 3.4, -13.0, -9.0, Color("#d9b98a"))
	b(27.8, 33.4, 3.4, 3.65, -13.2, -8.8, CREAM)
	lathe(Vector3(30.6, 3.65, -11.0), [[2.1, 0.0], [2.05, 0.5], [1.7, 1.2], [1.0, 1.75], [0.3, 2.0], [0.1, 2.3], [0.0, 2.6]], RAIL, 18)
	for x in [28.3, 32.9]:
		b(x - 0.35, x + 0.35, 0.0, 4.2, -9.2, -8.7, CREAM)
		lathe(Vector3(x, 4.2, -8.95), [[0.45, 0.0], [0.38, 0.3], [0.1, 0.7], [0.0, 0.9]], Color("#d9485f"), 12)
	prism(arc(30.6, 1.7, 1.15, 1.15, 16) + [Vector2(29.45, 0.0), Vector2(31.75, 0.0)], -9.0, -8.96, Color("#4a3c38"), Transform3D.IDENTITY, "flat")
	b(29.7, 31.5, 2.98, 3.3, -8.97, -8.9, CREAM)
	_label("象 馆", Vector3(30.6, 3.14, -8.88), 0.0078, Color("#b8482c"))
	# 粗栏杆：三道铁管
	for i in 8:
		pole(Vector3(23.6 + i * 1.42, 0.0, -3.5), 0.07, 1.05, STONE_D, 0.07, 7)
	for y in [0.35, 0.68, 1.0]:
		rod([Vector3(23.4, y, -3.5), Vector3(33.7, y, -3.5)], 0.035, RAIL, 6)
	# 水池、草料堆、木桩子
	cyl("c", Vector3(25.0, -0.02, -6.6), 1.5, 1.5, 0.16, 20, STONE)
	cyl("flat", Vector3(25.0, 0.1, -6.6), 1.32, 1.32, 0.05, 20, Color("#6fa9b5"))
	for i in 6:
		ell(Vector3(32.0 + (i % 3) * 0.4, 0.22 + (i / 3) * 0.25, -6.4 + (i % 2) * 0.3), Vector3(0.42, 0.26, 0.36), Color("#c9ae5c") if i % 2 else Color("#b59a4c"), 9, 6)
	b(24.0, 26.0, 0.98, 1.36, -3.44, -3.38, CREAM)
	_label("大象 · 莎莎  二十三岁", Vector3(25.0, 1.17, -3.37), 0.0046, Color("#3f5a50"))


func _elephant() -> void:
	_place(Vector3(29.0, 0.0, -5.9), "", 0.0, func() -> void:
		ell(Vector3(0.35, 1.75, 0), Vector3(1.32, 0.98, 0.82), ELE, 18, 12)
		for p in [[-0.45, 0.38], [-0.3, -0.38], [1.05, 0.36], [1.15, -0.36]]:
			cyl("c", Vector3(p[0], 0.0, p[1]), 0.27, 0.31, 1.45, 11, ELE)
			for q in 3:
				ell(Vector3(float(p[0]) - 0.16 + q * 0.15, 0.07, float(p[1]) + 0.24), Vector3(0.06, 0.06, 0.03), Color("#d8cdb8"), 7, 4)
		ell(Vector3(-1.05, 2.25, 0), Vector3(0.62, 0.68, 0.52), ELE, 16, 11)
		ell(Vector3(-0.98, 2.62, 0), Vector3(0.42, 0.34, 0.4), ELE, 12, 8)
		ell(Vector3(-1.42, 2.36, 0.4), Vector3(0.035, 0.045, 0.03), Color("#231d20"), 7, 5)
		rod([Vector3(-1.4, 1.95, 0.26), Vector3(-1.75, 1.72, 0.32), Vector3(-1.98, 1.78, 0.34)], 0.05, Color("#f3ead6"), 6)
		rod([Vector3(1.6, 1.95, 0), Vector3(1.82, 1.6, 0), Vector3(1.86, 1.2, 0)], 0.035, ELE.darkened(0.12), 5)
		ell(Vector3(1.87, 1.12, 0), Vector3(0.05, 0.12, 0.05), IRON, 6, 5)
		b(-0.25, 0.95, 2.66, 2.72, -0.46, 0.46, Color("#c23a34")))
	# 耳朵、鼻子单独动
	_place(Vector3(28.32, 2.55, -5.5), "ear", 0.0, func() -> void:
		ell(Vector3(0.22, -0.3, 0.05), Vector3(0.44, 0.58, 0.06), ELE.lightened(0.07), 14, 8)
		ell(Vector3(0.22, -0.32, 0.1), Vector3(0.3, 0.42, 0.03), Color("#c39a98"), 12, 6))
	_place(Vector3(27.5, 2.1, -5.9), "trunk", 0.0, func() -> void:
		# 一节一节收细，末尾往外一卷
		var way := [Vector3(0.05, 0.1, 0), Vector3(-0.2, -0.45, 0.04), Vector3(-0.28, -0.95, 0.08), Vector3(-0.42, -1.3, 0.12), Vector3(-0.66, -1.38, 0.14), Vector3(-0.8, -1.2, 0.14)]
		for k in way.size() - 1:
			for q in 4:
				var u := (k + q / 4.0) / (way.size() - 1.0)
				ell((way[k] as Vector3).lerp(way[k + 1], q / 4.0), Vector3.ONE * lerpf(0.27, 0.085, u), ELE if (k * 4 + q) % 2 else ELE.darkened(0.05), 11, 7))


func _panda_yard() -> void:
	# 熊猫那一院：矮玻璃墙，木头架子，一丛竹子
	b(34.4, W + 4.0, 0.0, 0.5, -3.7, -3.5, CREAM)
	b(34.4, W + 4.0, 1.42, 1.5, -3.66, -3.54, RAIL)
	for i in 5:
		b(34.4 + i * 1.6, 34.5 + i * 1.6, 0.5, 1.5, -3.66, -3.54, RAIL)
	b(33.9, 34.3, 0.0, 2.2, -9.0, -3.4, STONE)
	b(33.8, 34.4, 2.2, 2.34, -9.1, -3.3, CREAM)
	for i in 22:
		var x := 34.7 + fmod(i * 0.77, 4.6)
		var z := -8.2 - fmod(i * 0.53, 1.2)
		var h := 3.0 + fmod(i * 0.71, 1.4)
		rod([Vector3(x, 0.0, z), Vector3(x + 0.12, h * 0.6, z), Vector3(x + 0.35, h, z)], 0.04, BAMBOO if i % 3 else BAMBOO.lightened(0.18), 5)
		for k in 4:
			ell(Vector3(x + 0.2 + 0.12 * k, h - 0.35 * k, z + 0.1), Vector3(0.3, 0.05, 0.1), BAMBOO.darkened(0.12) if k % 2 else BAMBOO, 7, 4)
	for y in [0.5, 1.1]:
		b(36.6, 39.2, y, y + 0.12, -6.9, -5.9, WOOD_L)
	for x in [36.7, 39.0]:
		for z in [-6.8, -6.0]:
			pole(Vector3(x, 0.0, z), 0.06, 1.2, WOOD, 0.06, 6)
	b(35.1, 36.5, 1.56, 1.9, -3.6, -3.54, CREAM)
	_label("熊猫  轻点儿声", Vector3(35.8, 1.73, -3.53), 0.0046, Color("#3f5a50"))


func _panda() -> void:
	var blk := Color("#29262e")
	var wht := Color("#f4efe4")
	_place(Vector3(35.7, 0.0, -5.4), "bob", 0.5, func() -> void:
		ell(Vector3(0, 0.55, 0), Vector3(0.5, 0.56, 0.44), wht, 14, 10)
		ell(Vector3(0, 0.88, 0), Vector3(0.47, 0.2, 0.42), blk, 14, 7)
		ell(Vector3(0, 1.22, 0.06), Vector3(0.36, 0.32, 0.32), wht, 14, 10)
		ell(Vector3(0, 1.13, 0.34), Vector3(0.14, 0.1, 0.08), wht.lightened(0.3), 9, 6)
		ell(Vector3(0, 1.18, 0.42), Vector3(0.045, 0.03, 0.02), blk, 7, 5)
		for q in [-1.0, 1.0]:
			ell(Vector3(q * 0.27, 1.5, 0.0), Vector3(0.11, 0.11, 0.07), blk, 9, 6)
			ell(Vector3(q * 0.14, 1.26, 0.33), Vector3(0.075, 0.095, 0.04), blk, 9, 6)
			ell(Vector3(q * 0.13, 1.27, 0.37), Vector3(0.018, 0.02, 0.01), wht, 6, 4, "flat")
			rod([Vector3(q * 0.3, 0.2, 0.2), Vector3(q * 0.42, 0.16, 0.6)], 0.16, blk, 8)
			ell(Vector3(q * 0.43, 0.2, 0.68), Vector3(0.15, 0.17, 0.06), blk, 9, 6))
	_place(Vector3(35.7, 0.85, -5.05), "munch", 0.0, func() -> void:
		rod([Vector3(-0.42, 0.05, -0.1), Vector3(-0.38, 0.0, 0.2), Vector3(-0.08, 0.16, 0.26)], 0.11, blk, 8)
		rod([Vector3(0.42, 0.05, -0.1), Vector3(0.4, -0.05, 0.2), Vector3(0.14, 0.02, 0.28)], 0.11, blk, 8)
		rod([Vector3(0.34, -0.12, 0.32), Vector3(-0.2, 0.32, 0.32)], 0.022, BAMBOO, 5)
		for k in 3:
			ell(Vector3(-0.2 - 0.07 * k, 0.34 + 0.05 * k, 0.32), Vector3(0.12, 0.03, 0.04), BAMBOO.lightened(0.1), 7, 4))


func tick(delta: float, cam_x: float) -> void:
	super.tick(delta, cam_x)
	_rt += delta
	for m in _movers:
		var n: Node3D = m[0]
		var a: float = _rt + float(m[2])
		match str(m[1]):
			"bob":
				n.rotation.z = 0.05 * sin(a * 1.1)
				n.scale.y = 1.0 + 0.02 * sin(a * 2.3)
			"swing":
				n.rotation.z = 0.36 * sin(a * 1.5)
			"ear":
				n.rotation.y = -0.18 + 0.28 * sin(a * 0.9)
			"trunk":
				n.rotation.z = 0.14 * sin(a * 0.7)
			"munch":
				n.rotation.x = 0.1 * sin(a * 3.4)


func _far() -> void:
	# 墙那头伸过来的两只长颈鹿、林子、墙外头的青山
	for g in [[24.6, -15.1, 1.0], [36.2, -15.1, -1.0]]:
		var o := Vector3(g[0], -2.1, g[1])
		var s: float = g[2]
		var c := Color("#e0ad52")
		rod([o + Vector3(0, 2.2, 0), o + Vector3(s * 0.4, 4.2, 0), o + Vector3(s * 0.75, 6.2, 0)], 0.32, c, 8)
		ell(o + Vector3(s * 1.1, 6.35, 0), Vector3(0.62, 0.3, 0.26), c, 11, 7)
		ell(o + Vector3(s * 1.6, 6.24, 0), Vector3(0.26, 0.19, 0.2), c.lightened(0.25), 9, 6)
		for q in [-0.1, 0.12]:
			rod([o + Vector3(s * 0.8 + q, 6.5, 0), o + Vector3(s * 0.75 + q, 6.95, 0)], 0.045, Color("#7a4a2c"), 5)
		ell(o + Vector3(s * 0.55, 6.6, 0.1), Vector3(0.24, 0.1, 0.05), c.darkened(0.1), 8, 5)
		for k in 9:
			ell(o + Vector3(s * (0.06 + k * 0.08) + (0.12 if k % 2 else -0.1), 2.6 + k * 0.42, 0.3), Vector3(0.13, 0.17, 0.05), Color("#a8622e"), 7, 4)
		ell(o + Vector3(s * 1.2, 6.42, 0.25), Vector3(0.045, 0.05, 0.03), IRON, 6, 4)
	b(-8.0, W + 8.0, 0.0, 1.9, -14.6, -14.3, Color("#b9c0a8"))
	b(-8.0, W + 8.0, 1.9, 2.05, -14.7, -14.2, CREAM)
	for i in 14:
		_hedge(Vector3(-6.0 + i * 3.8, 0.8, -13.0), 3.4, 1.5)
	for x in [2.0, 12.4, 21.6, 40.0]:
		_tree(Vector3(x, 0.0, -13.6), 1.9, "huai")
	_hills = Vista.backdrop(self, "park")
	_hills.night_wall = 0.8
	_hills.thick_k = 1.8


func air(st: Node) -> void:
	_hills.air(st)


func set_season(season: String) -> void:
	super.set_season(season)
	_hills.set_season(season)
	if season == "autumn":
		for k: Array in [["leaf_a", "#a88443"], ["leaf_b", "#c09c4e"], ["leaf_c", "#76703f"], ["bloom", "#b45a34"]]:
			_hills.land(k[0], Color(str(k[1])))
		_hills.land("bloom_k", 0.30)


func _season() -> void:
	# 冬天门口有个铁桶烤红薯，灰白的天里就这一处是热的
	_begin()
	prop("barrel_stove", Vector3(7.35, 0.0, -1.35), 0.3, 1.0)
	for i in 6:
		var a := i * 1.05
		ell(Vector3(7.35 + cos(a) * 0.19, 0.88, -1.35 + sin(a) * 0.19), Vector3(0.09, 0.05, 0.055), Color("#b0563a") if i % 2 else Color("#c56a3e"), 8, 5)
	ell(Vector3(7.35, 0.86, -1.35), Vector3(0.12, 0.03, 0.12), Color("#ff8a3c"), 10, 5, "ember")
	# 炉门开着，里头一膛火
	bx("flat", 7.22, 7.48, 0.18, 0.44, -1.075, -1.045, Color("#ff7a2e"))
	bx("flat", 7.28, 7.42, 0.18, 0.34, -1.045, -1.04, Color("#ffd27a"))
	b(7.0, 7.7, 1.28, 1.56, -1.72, -1.69, Color("#c8463c"))
	rod([Vector3(7.06, 0.0, -1.72), Vector3(7.06, 1.6, -1.72)], 0.018, WOOD, 5)
	rod([Vector3(7.64, 0.0, -1.72), Vector3(7.64, 1.6, -1.72)], 0.018, WOOD, 5)
	var hot := part("sweet_potato")
	var sign_ := _label("烤红薯", Vector3(7.35, 1.42, -1.685), 0.0042, Color("#ffe9b8"))
	sign_.reparent(hot, false)
	vapor(Vector3(7.35, 0.9, -1.3), 0.6, 1.1, Color(0.98, 0.96, 0.93), 0.8, 0.3, hot)
	_add_lamp(Vector3(7.35, 0.7, -0.7), Color(1.0, 0.62, 0.30), 2.2, 0.8, 0.75)
	(lamps[-1][0] as Node3D).reparent(hot, false)
	_season_nodes.append([hot, ["winter"]])
	_begin()
	for i in 12:
		prop("bloom_pink" if i % 2 else "bloom_gold", Vector3(3.6 + i * 0.26, 0.0, -3.2), 0.5 * i, 0.9)
	_season_nodes.append([part("flowers"), ["spring", "summer"]])


func _lights() -> void:
	_flood(Vector3(5.0, 2.7, 0.2), Color(1.0, 0.82, 0.54), 6.7, 1.5)
	_add_lamp(Vector3(8.5, 1.9, -0.8), Color(1.0, 0.84, 0.58), 3.0, 1.2)
	_flood(Vector3(10.0, 2.8, -2.2), Color(1.0, 0.84, 0.58), 7.2, 1.4)
	_add_lamp(Vector3(16.0, 3.0, -4.4), Color(1.0, 0.82, 0.56), 6.0, 1.3)
	_flood(Vector3(22.9, 2.8, -2.2), Color(1.0, 0.84, 0.58), 7.2, 1.4)
	_flood(Vector3(28.4, 3.2, -1.2), Color(1.0, 0.84, 0.6), 8.1, 1.4)
	_flood(Vector3(36.0, 2.6, -3.0), Color(1.0, 0.86, 0.62), 6.7, 1.4)
