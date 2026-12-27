extends "res://scripts/world3d/set3d.gd"
## 海边（content/maps/seaside.yaml，宽 38 米）的实时 3D：新海诚式碧蓝海滨夏景。
## 严格对齐 seaside.yaml 的区域、出口、点位横坐标（100 世界像素 = 1 米，人走线 Z = 0，地面 Y = 0）：
##   - sea_street (0..7.0)：石砌海堤、回程车站牌（to_home 1.2）、贝壳海螺摊子（shell_stall 4.2，登记 _dry 与 open_dry）、贝壳风铃与串灯
##   - sand (7.0..19.0)：金黄沙滩、红白条纹遮阳伞与躺椅（props.umbrellas 9.0）、游泳区红旗（sea_swim 11.5）、沙堡小桶铲子（sand_pile 16.5）
##   - rocks (19.0..26.0)：海边暗色礁石与退潮水洼（tide_pool 22.5）
##   - pier (26.0..32.0)：木桩长栈桥伸入碧蓝大海（pier_end 29.5）、钓鱼木桶钓竿（angler 30.5）、暖色栈桥灯柱
##   - inn (32.0..38.0)：海边两层老式招待所剖面敞厅（餐桌 inn_table 34.0、木床与台灯 inn_bed 36.5，登记 _dry 与 open_dry）、
##     窗边随风轻摆的白纱帘、二楼阳台晒救生圈与毛巾（props.swim_ring 35.0）
## 远景：宽阔碧蓝海水（river_water.gdshader）、远方红白灯塔岬角、缓慢漂移的货轮、高处绕飞的小海鸥。

const WATER := preload("res://shaders/3d/river_water.gdshader")

const Vista := preload("res://scripts/world3d/vista3d.gd")
const FOAM := preload("res://shaders/3d/surf.gdshader")
const W := 38.0
const SEA_Y := -0.38
const SEA_Z0 := -2.65
const SEA_FAR := -95.0
const MAX_LAMPS := 8

var _water_mat: ShaderMaterial
var _hills: Vista           ## 两边的岬角（art3d/vista/seaside.res）
var _surf_mat: ShaderMaterial  ## 沙滩上的浪花
var _curtain: Node3D
var _chimes: Node3D
var _umbrellas: Node3D
var _ship: Node3D
var _ring_float: Node3D
var _season_nodes: Array = []   ## [Node3D, 适用季节数组]
var _t := 0.0


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 20261220
	look = p_look
	_materials()
	_begin()
	_ground()
	_sea_street(0.0, 7.0)
	_beach(7.0, 19.0)
	_rocks(19.0, 26.0)
	_pier(26.0, 32.0)
	_inn(32.0, 38.4)
	_headland_and_lighthouse()
	_string_lights()
	_props()
	_commit(self)
	_ocean()
	_beach_umbrellas()
	_dynamic_details()
	_era_details()
	set_look(look)
	_props_in(["spring", "summer", "autumn"], [["pots_row", Vector3(33.4, 0, -1.0), 0.0, 1.1]])
	_props_in(["winter"], [["pots_winter", Vector3(33.4, 0, -1.0), 0.0, 1.1]])
	set_season(season)


## Blender 做的街上小件（set3d.prop）
func _props() -> void:
	_pole_bulb(Vector3(11.85, 0, -1.4), 3.25, -1.0, HIGH_LAMP)
	_pole_bulb(Vector3(19.7, 0, -1.4), 3.25, -1.0, HIGH_LAMP)
	_pole_bulb(Vector3(26.6, 0, -1.4), 3.25, -1.0, HIGH_LAMP)
	prop("scooter", Vector3(1.6, 0, -1.0))
	prop("crates", Vector3(5.6, 0, -1.1))
	prop("bicycle", Vector3(6.6, 0, -1.2))
	prop("cat_sit", Vector3(28.6, 0, -0.8), 0.3)
	prop("crates", Vector3(30.4, 0, -1.0))
	prop("suitcase_tan", Vector3(36.6, 0, -1.0), 0.2)
	prop("chair_plastic", Vector3(13.2, 0, -1.15), 0.35)
	prop("chair_plastic_red", Vector3(14.3, 0, -1.15), -0.4)
	prop("football_old", Vector3(15.3, 0, -0.75))


func _materials() -> void:
	extra_mats = {
		"sand": [6, "#dcc39a", "#000000", Vector2.ONE, 0.94, 0.55, 0.0, 0.14, 0.0],
		"wet_sand": [6, "#b4976b", "#000000", Vector2.ONE, 0.34, 0.4, 0.0, 0.12, 0.0],
		"seawall": [2, "#aba497", "#736e65", Vector2(0.55, 0.32), 0.86, 0.9, 0.3, 0.1, 0.0],
		"wood_pier": [10, "#8f6f52", "#594331", Vector2(0.14, 1.0), 0.82, 0.85, 0.24, 0.12, 0.0],
		"stripe_red": [7, "#d94a46", "#f8f3e9", Vector2(0.28, 1.0), 0.86, 0.35, 0.05, 0.0, 0.0],
		"stripe_blue": [7, "#2f7da3", "#f4f6f8", Vector2(0.28, 1.0), 0.85, 0.35, 0.05, 0.0, 0.0],
		"inn_wall": [6, "#efe8d8", "#000000", Vector2.ONE, 0.88, 0.55, 0.18, 0.08, 0.0],
		"wall_sea": [4, "#5fa3b8", "#3f7f96", Vector2(0.16, 1.0), 0.7, 0.8, 0.12, 0.05, 0.0],
		"inn_trim": [0, "#3b7fa1", "#000000", Vector2.ONE, 0.5, 0.1, 0.0, 0.0, 0.0],
		"inn_roof": [11, "#9a5042", "#000000", Vector2(0.22, 0.26), 0.72, 1.0, 0.2, 0.1, 0.0],
		"quilt": [7, "#64a7cc", "#f4f7f9", Vector2(0.32, 1.0), 0.9, 0.25, 0.0, 0.0, 0.0],
		"curtain": [0, "#faf8f4", "#000000", Vector2.ONE, 0.9, 0.0, 0.0, 0.0, 0.0],
		"prop_col": [0, "#ffffff", "#000000", Vector2.ONE, 0.55, 0.0, 0.0, 0.0, 0.0],
		"bulb_sea": [0, "#fff2cf", "#000000", Vector2.ONE, 0.35, 0.0, 0.0, 0.0, 0.0],
		"beacon_sea": [0, "#fff3c2", "#000000", Vector2.ONE, 0.3, 0.0, 0.0, 0.0, 0.0],
		"rope": [0, "#b89f72", "#000000", Vector2.ONE, 0.9, 0.0, 0.0, 0.0, 0.0],
		"brass": [0, "#d2a24a", "#000000", Vector2.ONE, 0.32, 0.1, 0.0, 0.0, 0.78],
	}
	extra_glow = {
		"bulb_sea": [4.6, "#ffd490"],
		"beacon_sea": [6.5, "#ffe4a0"],
	}


# ======================================================================
# 海岸地基
# ======================================================================

func _ground() -> void:
	# 左边海边街水泥地与石砌海堤
	bx("concrete", -10.0, 7.2, -0.35, 0.0, -2.55, 10.0)
	bx("seawall", -10.0, 7.2, SEA_Y - 0.5, 0.08, -2.75, -2.35)
	bx("seawall", -10.0, 7.2, -0.35, 0.04, 1.85, 2.1)
	# 下沙滩的三级石阶
	for s in 3:
		bx("seawall", 6.6 + s * 0.25, 7.2 + s * 0.25, -0.05, 0.02 - s * 0.015, -1.8, 1.5)
	# 招待所门口海滨平台
	bx("seawall", 31.8, 48.0, -0.35, 0.0, -5.2, 10.0)
	bx("seawall", 31.4, 48.0, SEA_Y - 0.5, 0.06, -5.45, -5.05)


# ======================================================================
# 海边的街（0..7.0）：车站牌、贝壳海螺摊子（登记 _dry 与 open_dry）
# ======================================================================

func _sea_street(x0: float, x1: float) -> void:
	# 坐车回家车站牌（to_home = 1.2）
	cyl("inn_trim", Vector3(1.15, 0.0, -1.95), 0.035, 0.035, 2.38, 8)
	bx("inn_trim", 0.65, 1.65, 1.96, 2.28, -2.0, -1.93)
	_label("← 车站", Vector3(1.15, 2.12, -1.92), 0.0056, Color("#f6f2ea"))
	# 矮石栏与海边小长椅
	for px in [-2.0, 0.2, 2.4, 6.2]:
		bx("seawall", float(px) - 0.14, float(px) + 0.14, 0.08, 0.88, -2.66, -2.4)
	bx("inn_trim", -2.0, 2.4, 0.72, 0.8, -2.57, -2.49)
	# 贝壳海螺摊子（shell_stall = 4.2，shell_seller = 3.6）
	var sx0 := 3.0
	var sx1 := 5.6
	for px in [sx0 + 0.08, sx1 - 0.08]:
		for pz in [-2.45, -0.95]:
			cyl("wood_pier", Vector3(float(px), 0.0, float(pz)), 0.042, 0.038, 2.25 if pz > -1.5 else 2.52, 8)
	bc("stripe_blue", Vector3((sx0 + sx1) * 0.5, 2.42, -1.7), Vector3(sx1 - sx0 + 0.35, 0.05, 1.95), 0.0, deg_to_rad(8.5))
	bx("stripe_blue", sx0 - 0.12, sx1 + 0.12, 2.08, 2.3, -0.95, -0.9)
	bx("wood_light", sx0 + 0.18, sx1 - 0.18, 0.0, 0.78, -2.25, -1.35)
	# 摊上摆满五彩贝壳与大粉海螺
	var shell_cols := [Color("#f7dfd0"), Color("#f5b6a8"), Color("#e8edf2"), Color("#f0cc8b"), Color("#d2b0dc")]
	for i in 16:
		var sp := Vector3(sx0 + 0.38 + float(i % 8) * 0.27, 0.8, -2.05 + (0.0 if i < 8 else 0.42))
		var sc: Color = shell_cols[i % shell_cols.size()]
		cyl("prop_col", sp, 0.085, 0.035, 0.1, 8, sc)
	# 看板「贝壳 海螺」
	bx("inn_wall", 3.55, 5.05, 2.5, 2.86, -1.04, -0.98)
	_label("贝壳  海螺", Vector3(4.3, 2.68, -0.97), 0.0052, Color("#2c6888"))
	_add_lamp(Vector3(4.3, 2.15, -1.55), Color(1.0, 0.82, 0.56), 6.5, 1.4, 0.2)
	# 贝壳摊子登记敞口防雨雪
	open_dry.append(_dry_lo.size())
	_dry(Vector3(sx0, -0.05, -2.45), Vector3(sx1, 2.28, -0.95))
	# 一边立一个旧木板沙滩入口拱柱
	cyl("wood_pier", Vector3(x1 - 0.15, 0.0, -2.3), 0.08, 0.07, 2.4, 8)
	# 远端一间海滨小报亭剪影增加左景层次
	bx("inn_wall", -3.8, -1.2, 0.0, 2.6, -2.5, -0.8)
	bc("inn_roof", Vector3(-2.5, 2.75, -1.65), Vector3(2.9, 0.1, 2.1), 0.0, deg_to_rad(10.0))
	bx("inn_trim", -3.4, -1.6, 1.0, 2.0, -0.82, -0.76)


# ======================================================================
# 沙滩（7.0..19.0）：金黄沙滩、湿沙浪线、救生员红旗、沙堡
# ======================================================================

func _beach(x0: float, x1: float) -> void:
	# 主金黄沙滩（人走线 Z = 0 在平缓沙滩上）
	bx("sand", x0 - 0.3, x1 + 0.8, -0.35, -0.01, -2.5, 12.0)
	# 靠近海浪的微湿斜坡沙滩
	# 坡要缓，陡了从人眼那儿看不见湿的那一截
	bc("wet_sand", Vector3((x0 + x1) * 0.5, -0.21, -4.15), Vector3(x1 - x0 + 1.4, 0.16, 3.4), 0.0, deg_to_rad(-4.0))
	# 游泳区红旗（sea_swim = 11.5，救生员在 13.0）
	# 旗子升到头顶以上：矮了，站在前头的人像把旗插在帽子上
	cyl("bamboo", Vector3(12.6, -0.02, -2.75), 0.028, 0.022, 3.55, 6)
	bx("sign_red", 12.62, 13.28, 2.98, 3.42, -2.78, -2.73)
	# 沙滩救生圈架（梅版红白点缀）
	cyl("wood_pier", Vector3(13.85, -0.02, -2.35), 0.055, 0.05, 1.45, 8)
	# 四段红布顺着救生圈缠好。外面那圈细绳在两个固定点中间垂下来。
	var center := Vector3(13.85, 1.02, -2.26)
	_ring_b("prop_col", center, 0.3, 0.068, Basis())
	var line := PackedVector3Array()
	for k in 4:
		var arc := PackedVector3Array()
		for j in 9:
			var a := k * PI * 0.5 + j * PI / 16.0
			var axis := Vector3(cos(a), sin(a), 0.0)
			if j > 0 or k == 0:
				line.append(center + axis * (0.36 + 0.05 * sin(j * PI / 8.0)))
			if j <= 2:
				arc.append(center + axis * 0.3)
		tube("sign_red", arc, 0.072, 10)
	tube("rope", line, 0.012, 5)
	# 沙堡与塑料小桶铲子（sand_pile = 16.5）
	var cx := 16.5
	var cz := -1.25
	bx("sand", cx - 0.55, cx + 0.55, -0.02, 0.24, cz - 0.45, cz + 0.45)
	for tx in [cx - 0.42, cx + 0.42]:
		for tz in [cz - 0.34, cz + 0.34]:
			cyl("sand", Vector3(float(tx), 0.22, float(tz)), 0.14, 0.12, 0.32, 10)
			cyl("sand", Vector3(float(tx), 0.54, float(tz)), 0.16, 0.16, 0.07, 10)
	cyl("sand", Vector3(cx, 0.22, cz), 0.2, 0.17, 0.52, 12)
	cyl("sign_red", Vector3(cx, 0.74, cz), 0.015, 0.01, 0.26, 6)
	bx("sign_red", cx + 0.01, cx + 0.18, 0.88, 0.99, cz - 0.01, cz + 0.01)
	cyl("prop_col", Vector3(cx + 0.78, -0.02, cz + 0.12), 0.11, 0.14, 0.22, 10, Color("#2f92c8"))
	tube("prop_col", PackedVector3Array([Vector3(cx - 0.72, 0.02, cz + 0.25), Vector3(cx - 0.52, 0.28, cz + 0.2)]), 0.014, 4)
	# 干沙上：风吹的沙纹，两串并排走过去的脚印，散着的贝壳
	_deco.seed = 11
	for k in 16:
		var c := Vector3(_deco.randf_range(x0 + 0.6, x1 - 0.8), -0.004, _deco.randf_range(-2.4, 3.2))
		var ln := _deco.randf_range(0.7, 1.8)
		var bend := _deco.randf_range(0.04, 0.12)
		for m in 3:
			var pts := PackedVector3Array()
			for i in 9:
				var t := i / 8.0 - 0.5
				pts.append(c + Vector3(t * ln * (1.0 - 0.2 * m), 0.0, 0.11 * m + bend * cos(t * PI)))
			_ribbon(pts, 0.035, Color("#d3b382") if m % 2 == 0 else Color("#f6e4bd"))
	for who in 2:
		var x := x0 + 1.0
		var foot := 0
		while x < x1 - 0.6:
			var z := 0.95 + who * 0.42 + 0.16 * sin(x * 0.55) + (0.07 if foot % 2 else -0.07)
			_patch(Vector3(x, 0.0, z), 0.105 - who * 0.012, 0.042, Color("#c9a873"), 10, 0.08)
			_patch(Vector3(x - 0.02, 0.002, z), 0.07, 0.024, Color("#b8945f"), 8, 0.05)
			x += 0.36 - who * 0.03
			foot += 1
	for i in 26:
		_shell(Vector3(_deco.randf_range(x0 + 0.5, x1 - 0.5), 0.0, _deco.randf_range(-2.3, 2.6)), _deco.randf_range(0.045, 0.085), [Color("#f7ead6"), Color("#e9b9a0"), Color("#cdb091")][i % 3])
	_starfish(Vector3(10.2, 0.0, 1.9), 0.13, Color("#ee6f4e"), 0.4)
	_crab(Vector3(15.1, 0.0, 0.6))


## 扇贝：一面小扇子，几道棱
func _shell(at: Vector3, r: float, col: Color) -> void:
	var st := _tool("prop_col")
	var turn := _deco.randf_range(-0.9, 0.9)
	var hinge := at + Vector3(0, 0.012, 0) + Vector3(sin(turn), 0, cos(turn)) * r * 0.7
	var prev := Vector3.ZERO
	for i in 8:
		var a := turn + PI + (float(i) - 3.5) * 0.3
		var p := at + Vector3(sin(a), 0.0, cos(a)) * r + Vector3(0, 0.02 if i % 2 else 0.035, 0)
		if i > 0:
			_tri(st, hinge, prev, p, Vector3.UP, col * (1.0 if i % 2 else 0.84))
			_tri(st, hinge, p, prev, Vector3.UP, col * (1.0 if i % 2 else 0.84))
		prev = p

# ======================================================================
# 礁石与退潮水洼（19.0..26.0，tide_pool = 22.5）
# ======================================================================

func _rocks(x0: float, x1: float) -> void:
	# 礁石底座沙滩延伸
	bx("wet_sand", x0 - 0.2, x1 + 0.4, -0.35, -0.04, -4.6, 8.0)
	# 礁石：有棱有面的，后头高、前头矮，贴水的一圈泡得发绿（人行线保持畅通）
	_deco.seed = 23
	var dark := Color("#59616b")
	var top := Color("#8d949a")
	var weed := Color("#3d4f45")
	for r in [[19.3, -2.5, 0.95, 0.75, 0.7], [20.5, -3.1, 1.25, 1.15, 0.85], [21.75, -3.75, 1.0, 0.85, 0.7], [23.5, -3.35, 1.3, 1.3, 0.9],
			[24.75, -2.65, 0.95, 0.8, 0.7], [25.75, -3.6, 0.9, 0.95, 0.7], [18.4, -3.3, 0.6, 0.42, 0.5], [22.55, -4.2, 0.8, 0.6, 0.5],
			[20.0, -1.75, 0.5, 0.36, 0.38], [24.15, -1.75, 0.42, 0.3, 0.34], [25.4, -1.9, 0.34, 0.24, 0.28],
			[20.2, 2.55, 0.85, 0.42, 0.55], [21.1, 2.9, 0.5, 0.26, 0.4], [23.7, 2.75, 0.95, 0.46, 0.6], [24.7, 2.5, 0.4, 0.22, 0.3]]:
		_boulder(Vector3(float(r[0]), -0.08, float(r[1])), Vector3(float(r[2]), float(r[3]), float(r[4])), dark, top, weed, 8)
	# 退潮留下的水洼（tide_pool = 22.5）：一圈石头围着，水分深浅两层，里头海星、小螃蟹、一丛海草
	var px := 22.5
	var pz := -1.85
	_patch(Vector3(px, -0.028, pz), 1.34, 0.78, Color("#8d7450"), 18, 0.1)
	_patch(Vector3(px, -0.022, pz), 1.12, 0.6, Color("#3fa3a5"), 18, 0.1)
	_patch(Vector3(px + 0.05, -0.016, pz - 0.08), 0.8, 0.36, Color("#1f6f83"), 16, 0.14)
	for k in 13:
		var a := TAU * k / 13.0 + 0.2
		var rr := _deco.randf_range(0.13, 0.24)
		_boulder(Vector3(px + cos(a) * 1.24, -0.05, pz + sin(a) * 0.7), Vector3(rr * 1.25, rr * 0.8, rr), dark, top, weed, 6)
	for l in [[-0.5, 0.18, 0.5], [0.42, -0.12, 0.36], [-0.1, 0.34, 0.3]]:
		_ribbon(PackedVector3Array([Vector3(px + l[0] - l[2] * 0.5, -0.01, pz + l[1]), Vector3(px + l[0], -0.01, pz + l[1] + 0.02), Vector3(px + l[0] + l[2] * 0.5, -0.01, pz + l[1])]), 0.035, Color("#d8f1ee"))
	_starfish(Vector3(px + 0.36, -0.005, pz + 0.2), 0.12, Color("#ee6f4e"), 0.3)
	_starfish(Vector3(px - 0.34, -0.005, pz - 0.06), 0.09, Color("#f2b04a"), 1.0)
	_starfish(Vector3(21.2, -0.03, 0.75), 0.11, Color("#e2607a"), 0.5)
	_crab(Vector3(23.75, 0.0, -1.0))
	# 湿沙：水退下去留的一道道弯，冲上来的海草，几个亮着天光的小水坑
	for k in 9:
		var y0 := -1.2 + k * 0.42
		var pts := PackedVector3Array()
		for i in 15:
			var x := lerpf(x0 + _deco.randf_range(0.0, 0.3), x1 + 0.2, i / 14.0)
			pts.append(Vector3(x, -0.034, y0 + 0.13 * sin(x * 1.5 + k * 1.3)))
		_ribbon(pts, 0.05, Color("#9a7c52") if k % 2 else Color("#c9ad80"))
	for p in [[20.6, 0.95, 0.42, 0.13], [24.6, 1.5, 0.5, 0.15], [22.2, 1.75, 0.34, 0.1]]:
		_patch(Vector3(p[0], -0.03, p[1]), p[2] * 1.18, p[3] * 1.3, Color("#8d7450"))
		_patch(Vector3(p[0], -0.026, p[1]), p[2], p[3], Color("#7fc3d6"))
		_ribbon(PackedVector3Array([Vector3(p[0] - p[2] * 0.4, -0.02, p[1]), Vector3(p[0], -0.02, p[1] - 0.02), Vector3(p[0] + p[2] * 0.3, -0.02, p[1])]), 0.03, Color("#e8f6f6"))
	for w in [[19.9, 0.7], [23.1, 0.85], [25.3, 0.4], [21.7, 1.35]]:
		_seaweed(Vector3(w[0], -0.02, w[1]), Color("#4a5a35") if _deco.randf() < 0.6 else Color("#6d4a35"))


## 一只五个角的海星
func _starfish(at: Vector3, r: float, col: Color, turn := 0.0) -> void:
	for j in 5:
		var a := TAU * j / 5.0 + turn
		var d := Vector3(cos(a), 0.0, sin(a))
		Kit.tube_into(_tool("prop_col"), PackedVector3Array([at + Vector3(0, 0.012, 0), at + d * r * 0.5 + Vector3(0, 0.012, 0), at + d * r]), r * 0.24, 5, r * 0.05, col)


## 一只小螃蟹：扁壳、两只举着的钳子、几条腿
func _crab(at: Vector3) -> void:
	var c := Color("#d4573a")
	cyl("prop_col", at + Vector3(0, 0.025, 0), 0.055, 0.075, 0.02, 9, c)
	cyl("prop_col", at + Vector3(0, 0.045, 0), 0.075, 0.04, 0.03, 9, c.lightened(0.12))
	for s: float in [-1.0, 1.0]:
		Kit.tube_into(_tool("prop_col"), PackedVector3Array([at + Vector3(s * 0.06, 0.045, 0.02), at + Vector3(s * 0.12, 0.06, 0.05), at + Vector3(s * 0.1, 0.105, 0.06)]), 0.013, 5, 0.022, c)
		for k in 3:
			var z := -0.03 + k * 0.028
			Kit.tube_into(_tool("prop_col"), PackedVector3Array([at + Vector3(s * 0.06, 0.04, z), at + Vector3(s * 0.115, 0.06, z), at + Vector3(s * 0.145, 0.0, z)]), 0.008, 4, 0.004, c)
		cyl("prop_col", at + Vector3(s * 0.025, 0.07, 0.035), 0.006, 0.01, 0.025, 6, Color("#2b2a33"))


## 冲上来的一绺海草
func _seaweed(at: Vector3, col: Color) -> void:
	for k in 5:
		var a := _deco.randf_range(-0.7, 0.7)
		var ln := _deco.randf_range(0.18, 0.42)
		var pts := PackedVector3Array()
		for i in 7:
			var t := i / 6.0
			pts.append(at + Vector3((t - 0.4) * ln * 1.6, 0.004 + k * 0.001, a * 0.1 + 0.05 * sin(t * 6.0 + k)))
		_ribbon(pts, 0.035, col.lightened(0.08 * (k % 3)))

# ======================================================================
# 木桩长栈桥（26.0..32.0，pier_end = 29.5，angler = 30.5）
# ======================================================================

func _pier(x0: float, x1: float) -> void:
	# 衔接石板岸边
	bx("seawall", x0 - 0.4, x1 + 0.2, -0.35, 0.02, -2.55, 10.0)
	# 木栈桥主体（从 Z = -2.2 一直伸向碧蓝大海 Z = -14.8）
	var px0 := 27.6
	var px1 := 31.1
	var pz0 := -14.8
	var pz1 := -0.45
	# 一根根横向栈桥木板（层次分明）
	var z := pz1
	while z >= pz0:
		bx("wood_pier", px0, px1, 0.04, 0.12, z - 0.26, z, Color.WHITE.darkened(_rng.randf() * 0.09))
		z -= 0.31
	# 桥下承重横梁与木桩
	for bx_l in [px0 + 0.28, px1 - 0.28]:
		bx("wood", float(bx_l) - 0.08, float(bx_l) + 0.08, -0.2, 0.05, pz0, pz1)
		var pz := -1.8
		while pz >= pz0:
			cyl("wood", Vector3(float(bx_l), SEA_Y - 1.2, pz), 0.12, 0.105, 2.55, 8)
			pz -= 2.6
	# 栈桥两侧木桩与垂坠麻绳栏杆
	for side_x in [px0 + 0.16, px1 - 0.16]:
		var pz := -1.8
		while pz >= pz0:
			if pz > pz0:
				_rope(Vector3(float(side_x), 0.92, pz), Vector3(float(side_x), 0.92, maxf(pz0, pz - 2.6)), 0.14)
			pz -= 2.6
	# 桥头暖色航标木灯柱
	cyl("wood", Vector3(px0 + 0.22, 0.12, pz0 + 0.3), 0.075, 0.06, 2.55, 8)
	bx("bulb_sea", px0 + 0.12, px0 + 0.32, 2.62, 2.86, pz0 + 0.2, pz0 + 0.4)
	_add_lamp(Vector3(px0 + 0.22, 2.5, pz0 + 0.3), Color(1.0, 0.8, 0.48), 9.0, 1.5, 0.0)
	# 钓鱼的木桶与竹钓竿（angler = 30.5）
	cyl("prop_col", Vector3(30.55, 0.12, -1.65), 0.16, 0.18, 0.34, 10, Color("#4f87ad"))
	tube("bamboo", PackedVector3Array([Vector3(30.55, 0.2, -1.5), Vector3(30.55, 1.45, -3.1), Vector3(30.55, 1.95, -4.4)]), 0.018, 5, 0.006)
	# 桥口木牌
	bx("wood_pier", 27.6, 28.4, 0.12, 0.72, -1.9, -1.78)


func _rope(a: Vector3, b: Vector3, sag: float) -> void:
	var pts := PackedVector3Array()
	for i in 11:
		var t := float(i) / 10.0
		var p := a.lerp(b, t)
		p.y -= sag * 4.0 * t * (1.0 - t)
		pts.append(p)
	tube("rope", pts, 0.022, 5)


# ======================================================================
# 招待所两层剖面（32.0..38.4）：餐桌(34.0)、木床(36.5)、二楼阳台晒救生圈(35.0)
# ======================================================================

func _inn(x0: float, x1: float) -> void:
	var z_front := -0.9
	var z_back := -4.7
	var h1 := 3.05
	var h2 := 6.0
	# 一层敞开剖面屋（登记 _dry 与 open_dry）
	# 后墙开一扇大海窗：屋里坐着就看得见海。墙裙是刷成海蓝的木板
	var sea := Rect2(32.95, 1.02, 2.5, 1.5)
	wall("inn_wall", x0, x1, 0.0, h1, z_back, 0.2, [sea])
	bx("wall_sea", x0, x1, 0.03, 0.94, z_back, z_back + 0.02)
	bx("inn_trim", x0, x1, 0.94, 1.0, z_back, z_back + 0.05)
	bx("wall_sea", x1 - 0.02, x1, 0.03, 0.94, z_back, z_front)
	bx("inn_wall", x0 - 0.18, x0, 0.0, h1, z_back, z_front)
	bx("inn_wall", x1, x1 + 0.18, 0.0, h1, z_back, z_front)
	bx("inn_wall", x0, x1, h1 - 0.08, h1 + 0.08, z_back, z_front)
	bx("concrete", x0, x1, -0.02, 0.03, z_back, z_front + 0.4)
	# 前脸墙垛（只包两端柱子，正中大敞口方便看清屋内）
	bx("inn_wall", x0, x0 + 0.35, 0.0, h1, z_front - 0.18, z_front + 0.04)
	bx("inn_wall", x1 - 0.35, x1, 0.0, h1, z_front - 0.18, z_front + 0.04)
	bx("inn_trim", x0 + 0.35, x1 - 0.35, h1 - 0.18, h1, z_front - 0.12, z_front + 0.05)
	open_dry.append(_dry_lo.size())
	_dry(Vector3(x0 + 0.08, -0.05, z_back + 0.05), Vector3(x1 - 0.08, h1 - 0.1, z_front - 0.05))
	# 海窗的白木框、窗台上一溜捡回来的贝壳
	for fy: float in [sea.position.y, sea.end.y - 0.06]:
		bx("curtain", sea.position.x, sea.end.x, fy, fy + 0.06, z_back - 0.1, z_back + 0.02)
	for k in 4:
		var fx := sea.position.x + (sea.size.x - 0.06) * k / 3.0
		bx("curtain", fx, fx + 0.06, sea.position.y, sea.end.y, z_back - 0.1, z_back + 0.01)
	bx("wood_light", sea.position.x - 0.1, sea.end.x + 0.1, 0.98, 1.03, z_back - 0.02, z_back + 0.2)
	for k in 6:
		cyl("prop_col", Vector3(33.15 + k * 0.4, 1.03, z_back + 0.1), 0.05 + 0.015 * (k % 3), 0.012, 0.07, 8, [Color("#f3d9c0"), Color("#e79a86"), Color("#f8f2e6")][k % 3])
	prop("curtain_warm", Vector3(sea.position.x - 0.12, 2.62, z_back + 0.12), 0.0, 0.72)
	prop("curtain_warm", Vector3(sea.end.x + 0.12, 2.62, z_back + 0.12), 0.0, 0.72)
	# 床头墙上：老照片、一只救生圈；床前一块毯子，桌上头一盏吊灯
	prop("wall_frames", Vector3(36.95, 1.92, z_back + 0.01), 0.0, 0.85)
	_ring_b("sign_red", Vector3(35.98, 2.12, z_back + 0.07), 0.2, 0.05, Basis())
	for k in 4:
		var a := PI * 0.25 + PI * 0.5 * k
		bc("prop_col", Vector3(35.98 + cos(a) * 0.2, 2.12 + sin(a) * 0.2, z_back + 0.07), Vector3(0.12, 0.12, 0.11))
	prop("rug", Vector3(36.3, 0.03, -1.75), 0.0, 0.8)
	prop("wall_clock", Vector3(35.6, 2.74, z_back + 0.01), 0.0, 0.7)
	tube("metal", PackedVector3Array([Vector3(34.02, h1 - 0.1, -2.1), Vector3(34.02, 2.2, -2.1)]), 0.01, 4)
	cyl("inn_trim", Vector3(34.02, 2.04, -2.1), 0.25, 0.06, 0.18, 14)
	cyl("bulb_sea", Vector3(34.02, 2.0, -2.1), 0.07, 0.07, 0.08, 8)
	beam(Vector3(34.2, 2.3, z_back + 0.1), Vector3(34.9, 0.05, -2.2), 1.5, "day", 0.8, 1.9)
	# 餐桌区（inn_table = 34.0）
	bx("wood_light", 33.4, 34.65, 0.72, 0.78, -2.55, -1.7)
	for lx in [33.52, 34.52]:
		for lz in [-2.42, -1.82]:
			bx("wood", float(lx) - 0.03, float(lx) + 0.03, 0.03, 0.72, float(lz) - 0.03, float(lz) + 0.03)
	for sx in [33.15, 34.85]:
		bx("wood_light", float(sx) - 0.18, float(sx) + 0.18, 0.4, 0.45, -2.28, -1.96)
		bx("wood", float(sx) - 0.12, float(sx) + 0.12, 0.03, 0.4, -2.22, -2.02)
	# 桌上暖水瓶与瓷碗
	cyl("prop_col", Vector3(33.78, 0.78, -2.18), 0.065, 0.055, 0.28, 8, Color("#d45349"))
	cyl("metal_white", Vector3(34.25, 0.78, -2.05), 0.085, 0.06, 0.075, 10)
	# 木床与小书桌区（inn_bed = 36.5）
	bx("wood_pier", 35.65, 37.55, 0.03, 0.42, -3.55, -2.4)
	bx("wood_pier", 37.48, 37.6, 0.03, 0.92, -3.55, -2.4)
	bx("quilt", 35.68, 37.12, 0.42, 0.58, -3.5, -2.45)
	bx("curtain", 37.08, 37.44, 0.48, 0.66, -3.3, -2.65)
	# 床边小书桌与暖黄台灯
	bx("wood_light", 35.3, 35.62, 0.52, 0.56, -3.65, -3.2)
	bx("wood", 35.34, 35.58, 0.03, 0.52, -3.6, -3.25)
	cyl("brass", Vector3(35.46, 0.56, -3.42), 0.07, 0.04, 0.16, 8)
	cyl("bulb_sea", Vector3(35.46, 0.72, -3.42), 0.11, 0.06, 0.12, 10)
	# 屋里两盏暖灯
	_add_lamp(Vector3(34.0, 2.55, -2.0), Color(1.0, 0.84, 0.58), 6.5, 1.5, 0.25)
	_add_lamp(Vector3(36.1, 1.25, -2.8), Color(1.0, 0.78, 0.46), 5.0, 1.35, 0.2)
	# 牌匾「海滨招待所」
	bx("inn_trim", 33.7, 36.7, h1 - 0.06, h1 + 0.42, z_front + 0.05, z_front + 0.13)
	_label("海滨招待所", Vector3(35.2, h1 + 0.18, z_front + 0.14), 0.0068, Color("#fff6e4"))
	# 二层楼体与海风阳台（props.swim_ring = 35.0）
	bx("inn_wall", x0, x1, h1 + 0.08, h2, z_back - 0.2, z_front - 0.55)
	for wx in [33.1, 35.4]:
		window(float(wx), h1 + 1.05, 1.15, 1.35, z_front - 0.55)
	# 阳台地板与蓝白栏杆
	bx("concrete", x0 - 0.1, x1 + 0.1, h1 + 0.04, h1 + 0.18, z_front - 0.55, z_front + 0.48)
	bx("inn_trim", x0 - 0.08, x1 + 0.08, h1 + 1.02, h1 + 1.12, z_front + 0.36, z_front + 0.46)
	var rx := x0
	while rx <= x1 + 0.05:
		bx("inn_trim", rx - 0.025, rx + 0.025, h1 + 0.18, h1 + 1.02, z_front + 0.38, z_front + 0.44)
		rx += 0.42
	# 阳台上晒着两个救生圈（一个红白，一个蓝白）与毛巾
	for r: Array in [[34.65, 0.26, "sign_red"], [35.38, 0.24, "inn_trim"]]:
		_ring_b(r[2], Vector3(r[0], h1 + 0.72, z_front + 0.5), r[1], 0.058, Basis())
		for k in 4:
			var ra := PI * 0.25 + PI * 0.5 * k
			bc("prop_col", Vector3(float(r[0]) + cos(ra) * float(r[1]), h1 + 0.72 + sin(ra) * float(r[1]), z_front + 0.5), Vector3(0.13, 0.13, 0.13))
	bx("stripe_red", 36.2, 36.9, h1 + 0.46, h1 + 1.08, z_front + 0.46, z_front + 0.5)
	# 红瓦双坡屋顶
	bc("inn_roof", Vector3((x0 + x1) * 0.5, h2 + 0.62, -2.05), Vector3(x1 - x0 + 0.6, 0.12, 3.0), 0.0, deg_to_rad(24.0))
	bc("inn_roof", Vector3((x0 + x1) * 0.5, h2 + 0.62, -3.75), Vector3(x1 - x0 + 0.6, 0.12, 3.0), 0.0, deg_to_rad(-24.0))
	bx("concrete", x0 - 0.3, x1 + 0.3, h2 + 1.18, h2 + 1.32, -3.0, -2.8)


# ======================================================================
# 远方海角礁石与红白条纹灯塔
# ======================================================================

func _headland_and_lighthouse() -> void:
	_hills = Vista.backdrop(self, "seaside")
	for k: Array in [["turf", 1.0], ["cliff", 1.0], ["rock", Color("#9a8d82")], ["mist_y", -2.5]]:
		_hills.land(k[0], k[1])
	# 红白相间小灯塔
	var lx := 49.0
	var lz := -66.5
	# 做矮一截：真尺寸的塔顶出了画，灯看不见
	cyl("inn_wall", Vector3(lx, 2.6, lz), 1.15, 1.02, 1.5, 12)
	cyl("sign_red", Vector3(lx, 4.1, lz), 1.02, 0.92, 1.05, 12)
	cyl("inn_wall", Vector3(lx, 5.15, lz), 0.92, 0.82, 1.1, 12)
	cyl("sign_red", Vector3(lx, 6.25, lz), 0.82, 0.76, 0.55, 12)
	cyl("sign_red", Vector3(lx, 6.8, lz), 0.95, 0.95, 0.1, 12)
	cyl("beacon_sea", Vector3(lx, 6.9, lz), 0.56, 0.56, 0.62, 12)
	cyl("sign_red", Vector3(lx, 7.52, lz), 0.74, 0.06, 0.62, 12)
	beacon(Vector3(lx, 7.2, lz + 1.0), 40.0)


# ======================================================================
# 海滨串联小暖灯
# ======================================================================

func _string_lights() -> void:
	# 海边街与招待所檐边两段暖色灯串
	var spans := [[0.4, 6.0, 2.45, -1.55], [27.7, 32.0, 2.55, -1.45]]
	for sp in spans:
		var a := Vector3(float(sp[0]), float(sp[2]), float(sp[3]))
		var b := Vector3(float(sp[1]), float(sp[2]), float(sp[3]))
		_wire(a, b, 0.25)
		var n := 6
		for k in range(1, n):
			var t := float(k) / float(n)
			var p := a.lerp(b, t)
			p.y -= 0.25 * 4.0 * t * (1.0 - t)
			tube("metal", PackedVector3Array([p, p - Vector3(0, 0.1, 0)]), 0.005, 3)
			cyl("bulb_sea", p - Vector3(0, 0.2, 0), 0.04, 0.042, 0.1, 8)
	_add_lamp(Vector3(1.8, 2.1, -1.55), Color(1.0, 0.8, 0.5), 7.5, 1.3, 0.15)
	_add_lamp(Vector3(31.8, 2.35, -1.3), Color(1.0, 0.8, 0.5), 7.5, 1.35, 0.15)


# ======================================================================
# 碧蓝大海、红白条纹遮阳伞、动效元素
# ======================================================================

func _ocean() -> void:
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = WATER
	_water_mat.set_shader_parameter("deep", Color("#0b5d7e"))
	_water_mat.set_shader_parameter("murk", Color("#1b91aa"))
	_water_mat.set_shader_parameter("bank_col", Color("#0e4a66"))
	_water_mat.set_shader_parameter("far_z", SEA_FAR)
	_water_mat.set_shader_parameter("refl", 0.73)
	var pm := PlaneMesh.new()
	pm.size = Vector2(140.0, 100.0)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = _water_mat
	mi.position = Vector3(24.0, SEA_Y, (SEA_Z0 + SEA_FAR) * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "ocean_water"
	add_child(mi)


func _beach_umbrellas() -> void:
	_umbrellas = Node3D.new()
	add_child(_umbrellas)
	_begin()
	# 红白条纹遮阳伞与躺椅（umbrellas prop = 9.0，留出 11.5..13.5 游泳入口）
	var us := [[8.3, -1.85], [9.8, -1.65], [14.7, -1.8]]
	for u in us:
		var ux := float(u[0])
		var uz := float(u[1])
		cyl("bamboo", Vector3(ux, -0.02, uz), 0.032, 0.028, 2.25, 6)
		cyl("stripe_red", Vector3(ux, 1.98, uz), 1.18, 0.05, 0.42, 10)
		# 躺椅（木架 + 蓝白/米白条纹帆布）
		bc("wood_light", Vector3(ux + 0.15, 0.2, uz + 0.3), Vector3(0.68, 0.06, 1.48), 0.12)
		bc("stripe_blue", Vector3(ux + 0.15, 0.24, uz + 0.28), Vector3(0.58, 0.03, 1.38), 0.12)
		bc("stripe_blue", Vector3(ux + 0.15, 0.42, uz - 0.38), Vector3(0.58, 0.03, 0.48), 0.12, deg_to_rad(-34.0))
	_commit(_umbrellas)
	_season_nodes.append([_umbrellas, ["spring", "summer", "autumn"]])


func _dynamic_details() -> void:
	_surf(6.4, 19.6)

	# 招待所门口随海风轻摆的白纱帘
	_curtain = Node3D.new()
	_curtain.position = Vector3(32.55, 2.88, -0.88)
	add_child(_curtain)
	_begin()
	bx("curtain", -0.28, 0.28, -2.1, 0.0, -0.02, 0.02)
	_commit(_curtain, false)

	# 贝壳摊子门口晃动的贝壳风铃
	_chimes = Node3D.new()
	_chimes.position = Vector3(3.45, 2.08, -0.92)
	add_child(_chimes)
	_begin()
	for i in 5:
		var ox := -0.18 + float(i) * 0.09
		tube("rope", PackedVector3Array([Vector3(ox, 0.0, 0.0), Vector3(ox, -0.45 - (i % 2) * 0.12, 0.0)]), 0.004, 3)
		cyl("prop_col", Vector3(ox, -0.48 - (i % 2) * 0.12, 0.0), 0.032, 0.015, 0.06, 6, Color("#f7dfd0") if i % 2 == 0 else Color("#f0c69a"))
	_commit(_chimes, false)

	# 海面上飘着的救生圈
	_ring_float = Node3D.new()
	_ring_float.position = Vector3(11.4, SEA_Y + 0.06, -6.2)
	add_child(_ring_float)
	_begin()
	_ring_b("prop_col", Vector3.ZERO, 0.34, 0.08, Basis(Vector3.RIGHT, PI * 0.5))
	_commit(_ring_float, false)
	_season_nodes.append([_ring_float, ["spring", "summer"]])

	# 远处慢悠悠驶过的货轮
	_ship = Node3D.new()
	_ship.position = Vector3(20.0, SEA_Y + 0.2, -62.0)
	add_child(_ship)
	_begin()
	# 船身沿龙骨放样，艏尖上扬、艉宽而低。红色吃水线在浪里时隐时现。
	var hull := Kit.loft([
		[-5.85, 0.22, 0.26, -0.97], [-5.56, 0.68, 1.23, -0.66],
		[-5.1, 1.15, 1.6, -0.26], [-3.5, 1.17, 1.76, -0.21],
		[2.65, 1.17, 1.76, -0.21], [4.45, 1.2, 1.45, -0.26],
		[5.28, 1.06, 0.96, -0.59], [5.88, 0.71, 0.46, -1.11],
		[6.42, 0.12, 0.05, -1.73],
	], 12)
	_tool("sign_ink").append_from(hull, 0, Transform3D(Basis(Vector3.FORWARD, PI * 0.5), Vector3.ZERO))
	bx("prop_col", -5.04, 4.30, -0.24, 0.12, -1.75, 1.75, Color("#ac4b35"))
	bx("prop_col", -5.23, 4.52, 1.13, 1.44, -1.27, 1.27, Color("#324550"))
	tube("metal_white", PackedVector3Array([Vector3(-5.55, 1.24, 0.99), Vector3(-4.68, 1.40, 1.29), Vector3(4.5, 1.40, 1.29), Vector3(6.35, 1.82, 0.0)]), 0.039, 4)
	# 驾驶室、悬挑舷窗、尾部烟囱、前桅和起货臂
	bx("inn_wall", -4.62, -2.64, 1.38, 3.35, -1.02, 1.02)
	bx("metal_white", -4.77, -2.34, 2.80, 2.98, -1.27, 1.27)
	bx("metal_white", -4.92, -2.27, 3.46, 3.6, -1.36, 1.36)
	bx("sign_ink", -4.64, -2.46, 2.98, 3.46, -1.13, 1.13)
	for i in 5:
		bc("metal_white", Vector3(-4.64 + i * 0.55, 3.20, 1.14), Vector3(0.07, 0.5, 0.06))
	for i in 3:
		bc("sign_ink", Vector3(-4.18 + i * 0.52, 2.35, 1.035), Vector3(0.26, 0.29, 0.055))
	cyl("sign_red", Vector3(-4.32, 3.6, 0), 0.37, 0.33, 0.86, 8)
	cyl("sign_ink", Vector3(-4.32, 4.45, 0), 0.34, 0.32, 0.19, 8)
	cyl("metal", Vector3(-2.95, 3.6, 0), 0.056, 0.027, 1.72, 5)
	bc("metal", Vector3(-2.95, 4.87, 0), Vector3(1.12, 0.07, 0.08))
	cyl("metal", Vector3(4.59, 1.37, 0), 0.087, 0.047, 2.56, 5)
	tube("metal", PackedVector3Array([Vector3(4.57, 1.7, 0), Vector3(2.21, 3.46, 0)]), 0.088, 5, 0.061)
	tube("metal", PackedVector3Array([Vector3(-2.95, 5.15, 0), Vector3(1.3, 4.13, 0), Vector3(4.59, 3.85, 0), Vector3(6.04, 1.75, 0)]), 0.022, 4)
	for k in 5:
		var x := -1.81 + float(k) * 1.37
		var color: Color = [Color("#a94938"), Color("#4a7f8b"), Color("#d2a150")][k % 3]
		bc("prop_col", Vector3(x, 1.91, 0.0), Vector3(1.31, 0.94, 2.31), 0.0, 0.0, color)
		for i in 4:
			bc("prop_col", Vector3(x - 0.44 + i * 0.29, 1.91, 1.16), Vector3(0.07, 0.85, 0.04), 0.0, 0.0, color.darkened(0.31))
	_commit(_ship, false)

	# 两拨海鸥：近的一拨看得清翅膀尖，远的一拨在货轮那边
	gulls(Vector3(12.0, 5.0, -13.0), 5, 6.0)
	gulls(Vector3(29.0, 6.0, -20.0), 6, 8.0)


# ======================================================================
# 年代变化（老水箱 → 新式太阳能与空调外机）
# ======================================================================

func _era_details() -> void:
	var old := Node3D.new()
	add_child(old)
	_begin()
	cyl("metal", Vector3(33.2, 7.25, -2.9), 0.55, 0.55, 0.9, 10)
	_commit(old)
	_era_nodes.append([old, 0, 1])

	var neo := Node3D.new()
	add_child(neo)
	_begin()
	bc("glass", Vector3(35.8, 7.22, -2.35), Vector3(1.85, 0.06, 1.15), 0.0, deg_to_rad(28.0))
	bx("metal_white", 37.8, 38.45, 3.4, 3.92, -1.9, -1.6)
	_commit(neo)
	_era_nodes.append([neo, 2, 4])


# ======================================================================
# 四季与每帧更新
# ======================================================================

func air(st: Node) -> void:
	_hills.air(st)
	var shade: Color = st.env.ambient_light_color
	var sun: Color = st.sun.light_color * float(st.sun.light_energy)
	_surf_mat.set_shader_parameter("key", Color(minf(shade.r + sun.r, 1.0), minf(shade.g + sun.g, 1.0), minf(shade.b + sun.b, 1.0)))
	_surf_mat.set_shader_parameter("shade", shade)
	var hor: Color = st.sky.get_shader_parameter("horizon")
	_surf_mat.set_shader_parameter("fill", Color("#58bfcf").lerp(hor, 0.45 if st.minute > 990.0 or st.minute < 450.0 else 0.12))      # 浅水借天边的颜色
	_surf_mat.set_shader_parameter("rough", 1.8 if st.weather in ["rain", "snow", "cloudy"] else 1.15)


## 浪：贴着湿沙的一条浅水，岸线弯弯的；颜色 r 是那儿多深，白边和一道道往上推的浪照着它画（surf.gdshader）
func _surf(x0: float, x1: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var n := int((x1 - x0) / 0.5)
	for i in n + 1:
		var x := x0 + i * 0.5
		var shore := -3.35 + 0.26 * sin(x * 0.7) + 0.16 * sin(x * 1.9 + 1.0) + 0.07 * sin(x * 4.3)
		for j in 9:
			var z := shore - 0.50 * j - 0.06 * j * j
			st.set_color(Color(j / 8.0, 0, 0))
			st.add_vertex(Vector3(x, maxf(-0.09 + (z + 4.15) * 0.07, SEA_Y + 0.05), z))      # 前半截铺在湿沙上，往外落到海面
	for i in n:
		for j in 8:
			var k := i * 9 + j
			for q: int in [k, k + 1, k + 9, k + 9, k + 1, k + 10]:
				st.add_index(q)
	_surf_mat = ShaderMaterial.new()
	_surf_mat.shader = FOAM
	_surf_mat.set_shader_parameter("swash", 0.09)
	var mi := MeshInstance3D.new()
	mi.name = "surf"
	mi.mesh = st.commit()
	mi.material_override = _surf_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


func set_season(season: String) -> void:
	super.set_season(season)
	_hills.set_season(season)
	_hills.land("bloom_k", 0.0)
	for s in _season_nodes:
		(s[0] as Node3D).visible = (s[1] as Array).has(season)
	if _water_mat != null:
		var deep_map := {
			"spring": "#106584",
			"summer": "#0b5d7e",
			"autumn": "#18536a",
			"winter": "#2b4f63",
		}
		_water_mat.set_shader_parameter("deep", Color(str(deep_map.get(season, "#0b5d7e"))))


func tick(delta: float, cam_x: float) -> void:
	super.tick(delta, cam_x)
	_t += delta
	# 兼容渲染器单物体最多吃 8 盏灯
	var near: Array = []
	for l in lamps:
		if float(l[1]) > 0.0:
			near.append(l)
	if near.size() > MAX_LAMPS:
		near.sort_custom(func(a: Array, b: Array) -> bool:
			return absf((a[0] as Node3D).position.x - cam_x) < absf((b[0] as Node3D).position.x - cam_x))
		for i in range(MAX_LAMPS, near.size()):
			near[i][1] = 0.0
	# 白纱帘与贝壳风铃随风轻摆
	if _curtain != null:
		_curtain.rotation.z = sin(_t * 1.7) * 0.075
		_curtain.rotation.x = 0.08 + cos(_t * 1.3) * 0.055
	if _chimes != null:
		_chimes.rotation.z = sin(_t * 2.4) * 0.08
	# 漂浮救生圈轻摇
	if _ring_float != null:
		_ring_float.position.y = SEA_Y + 0.06 + sin(_t * 1.6) * 0.04
	# 远方货轮缓缓航行
	if _ship != null:
		_ship.position.x = fposmod(64.0 + _t * 0.69, 128.0) - 44.0
		_ship.position.y = SEA_Y + 0.2 + sin(_t * 0.7) * 0.06
	# 同步海水天色（空安全）
	if stage != null and _water_mat != null and stage.sky != null:
		var sk: ShaderMaterial = stage.sky
		Sky3D.pour(_water_mat, sk)
