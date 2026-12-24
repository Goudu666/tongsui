extends "res://scripts/world3d/set3d.gd"
## 乡下（content/maps/village.yaml，宽 36 米）的实时 3D：吉卜力田园风姥姥家。
## 严格对齐 village.yaml 的区域、出口、点位横坐标（100 世界像素 = 1 米，人走线 Z = 0，地面 Y = 0）：
##   - village_gate (0..6.0)：土路、进城路牌（to_home 1.0）、大槐树（gate_old 3.0）、挂大喇叭的木电线杆（props.loudspeaker 4.2）
##   - grandma_yard (6.0..15.0)：红砖矮院墙与院门、青瓦泥墙农舍剖面敞厅（暖土炕 yard_bed 8.0、老木桌 yard_table 10.5，登记 _dry 与 open_dry）、
##     屋檐蒜辫子与玉米、竹架丝瓜藤、压水井（props.pump_well 11.8）、晾衣绳白床单、鸡舍与啄食小鸡（yard_chicken 13.2，登记 _dry 与 open_dry）
##   - cornfield (15.0..24.0)：一人多高的玉米地与向日葵花带（留出 corn_row 19.5 与表哥 21.0 的小道）
##   - creek (24.0..30.0)：浅水小河沟（river_water.gdshader）、石板小桥与水边踏石（creek_bank 27.0）
##   - threshing (30.0..36.0)：黄土晒场、麦秸垛、露天电影白布（threshing_ground 33.0）、远处层层青山。

const Glow := preload("res://scripts/world3d/glow3d.gd")
const WATER := preload("res://shaders/3d/river_water.gdshader")

const W := 36.0
const CREEK_Y := -0.35
const MAX_LAMPS := 8

var _water_mat: ShaderMaterial
var _clothes: Node3D
var _chick_head: Node3D
var _corn_tall: Node3D
var _corn_stubble: Node3D
var _season_nodes: Array = []   ## [Node3D, 适用季节数组]
var _t := 0.0


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 20261221
	look = p_look
	_materials()
	_begin()
	_ground()
	_village_gate(0.0, 6.0)
	_grandma_yard(6.0, 15.0)
	_creek(24.0, 30.0)
	_threshing(30.0, 36.5)
	_hills_bg()
	_country_road()
	_props()
	_commit(self)
	_far_village()
	_trees()
	_crops_and_sunflowers()
	_wild_flowers()
	_dynamic_props()
	_era_props()
	_winter_lanterns()
	_creek_water()
	set_look(look)
	_props_in(["spring", "summer", "autumn"], [["pots_row", Vector3(13.4, 0, -1.1), 0.0, 1.1]])
	_props_in(["winter"], [["pots_winter", Vector3(13.4, 0, -1.1), 0.0, 1.1], ["snowman", Vector3(16.5, 0, -1.15), 0.15], ["snowman", Vector3(23.1, 0, -1.9), -0.2, 1.3], ["snow_heap", Vector3(7.0, 0, -1.25), 0.0, 0.9], ["snow_bank", Vector3(28.4, 0, -1.3)], ["coal_stack", Vector3(14.9, 0, -1.2)]], [[1.0, 15.6, 0.95], [23.0, 17.2, 1.25], [30.0, 37.0, 1.1]])
	set_season(season)


## Blender 做的街上小件（set3d.prop）
func _props() -> void:
	prop("bicycle", Vector3(4.6, 0, -1.2))
	prop("trike", Vector3(31.6, 0, -1.3))
	prop("cat_sleep", Vector3(9.4, 0, -0.8), 0.2)
	prop("stool", Vector3(8.4, 0, -0.8))
	prop("bucket_mop", Vector3(12.4, 0, -1.2))
	prop("crates", Vector3(34.4, 0, -1.2))
	# 会动的小东西（critters3d.gd）
	sparrows(Vector3(15.6, 0.0, 0.55), 5, 1.0)
	fireworks(Vector3(18.0, 5.9, -34.0), 2, 14.0).scale = Vector3.ONE * 0.75
	dragonflies(Vector3(26.4, 0.1, -1.8), 4, 1.5)
	sand_kite(Vector3(19.0, 5.0, -10.0), 0, Vector3(16.6, 1.2, -5.0))
	butterflies(Vector3(19.0, 0.6, -0.9), 3, 1.4)
	fireflies(Vector3(17.6, 0.3, -1.0), 12, 2.4)
	fireflies(Vector3(22.4, 0.3, -1.0), 12, 2.4)
	fireflies(Vector3(28.0, 0.2, -1.2), 8, 1.8)
	_pole_bulb(Vector3(18.5, 0, -0.85), 2.9, -1.0, HIGH_LAMP)


func _materials() -> void:
	extra_mats = {
		"dirt": [6, "#c29b68", "#000000", Vector2.ONE, 0.96, 0.85, 0.15, 0.16, 0.0],
		"dirt_light": [6, "#d4b483", "#000000", Vector2.ONE, 0.95, 0.7, 0.1, 0.12, 0.0],
		"mud_wall": [6, "#e1d3b4", "#000000", Vector2.ONE, 0.94, 0.75, 0.25, 0.12, 0.0],
		"tile_grey": [11, "#505458", "#000000", Vector2(0.2, 0.24), 0.78, 1.15, 0.28, 0.12, 0.0],
		"grass": [6, "#5c8c42", "#000000", Vector2.ONE, 0.98, 1.0, 0.0, 0.24, 0.0],
		"hill_a": [6, "#668f60", "#000000", Vector2.ONE, 1.0, 0.3, 0.0, 0.1, 0.0],
		"hill_b": [6, "#6f8d94", "#000000", Vector2.ONE, 1.0, 0.2, 0.0, 0.08, 0.0],
		"straw": [4, "#d6b25e", "#a88339", Vector2(0.08, 0.5), 0.95, 0.8, 0.15, 0.18, 0.0],
		"quilt_red": [7, "#c94c48", "#f3d8d2", Vector2(0.28, 1.0), 0.92, 0.25, 0.0, 0.0, 0.0],
		"slab_stone": [2, "#a9a396", "#787268", Vector2(0.65, 0.45), 0.88, 1.0, 0.32, 0.12, 0.0],
		"corn_col": [0, "#ffffff", "#000000", Vector2.ONE, 0.78, 0.0, 0.0, 0.0, 0.0],
		"cloth": [0, "#f8f4ea", "#000000", Vector2.ONE, 0.92, 0.0, 0.0, 0.0, 0.0],
		"screen_cloth": [0, "#f2eee4", "#000000", Vector2.ONE, 0.95, 0.0, 0.0, 0.0, 0.0],
		"bulb_v": [0, "#fff0c4", "#000000", Vector2.ONE, 0.35, 0.0, 0.0, 0.0, 0.0],
		"pump_green": [0, "#2f6c52", "#000000", Vector2.ONE, 0.48, 0.15, 0.0, 0.0, 0.42],
		"reed": [0, "#8c9c56", "#000000", Vector2.ONE, 0.9, 0.0, 0.0, 0.0, 0.0],
		"prop_v": [0, "#ffffff", "#000000", Vector2.ONE, 0.65, 0.0, 0.0, 0.0, 0.0],
		"rope": [0, "#b89f72", "#000000", Vector2.ONE, 0.9, 0.0, 0.0, 0.0, 0.0],
	}
	extra_glow = {
		"bulb_v": [4.8, "#ffd080"],
		"screen_cloth": [0.32, "#e8f0ff"],
	}


# ======================================================================
# 地面土路与田埂
# ======================================================================

func _ground() -> void:
	# 乡间黄土路贯穿（小河沟 24.4..29.6 处下凹给水留位）
	bx("dirt", -12.0, 24.6, -0.35, 0.0, -2.1, 2.0)
	bx("dirt", 29.4, 46.0, -0.35, 0.0, -2.1, 2.0)
	# 后景与前景田野草坡
	bx("grass", -12.0, 24.6, -0.38, -0.02, -32.0, -2.1)
	bx("grass", 29.4, 46.0, -0.38, -0.02, -32.0, -2.1)
	bx("grass", -12.0, 24.6, -0.38, -0.02, 2.0, 14.0)
	bx("grass", 29.4, 46.0, -0.38, -0.02, 2.0, 14.0)


## 土路不是一块平板：两道车辙、几个土坑、碎石子，路边的草往路上长，近处一片高草里开着野花
func _country_road() -> void:
	_deco.seed = 7
	var rut := Color("#a47d4c")
	var dust := Color("#d3b07c")
	for seg in [[-11.0, 24.2], [29.8, 45.0]]:
		var a := float(seg[0])
		var b := float(seg[1])
		for lane in [-0.72, 0.62, 1.05]:
			var pts := PackedVector3Array()
			var n := int((b - a) / 0.6)
			for i in n + 1:
				var x := lerpf(a, b, float(i) / n)
				pts.append(Vector3(x, 0.004, float(lane) + 0.09 * sin(x * 0.7 + float(lane) * 3.0) + 0.04 * sin(x * 1.9)))
			_ribbon(pts, 0.15 if lane < 1.0 else 0.07, rut)
		var x2 := a + 0.5
		while x2 < b - 0.5:
			_patch(Vector3(x2, 0.003, _deco.randf_range(-1.5, 1.6)), _deco.randf_range(0.25, 0.7), _deco.randf_range(0.08, 0.2), dust if _deco.randf() < 0.6 else rut)
			x2 += _deco.randf_range(0.9, 2.0)
		# 草从路两边往上长：草色的不规则边盖住那条直线
		var x3 := a
		while x3 < b:
			for z in [-2.12, 2.02]:
				if z < 0.0 and ((x3 > 5.6 and x3 < 15.4) or (x3 > 29.6 and x3 < 37.0)):  # 院子、打谷场自己有地面
					continue
				_patch(Vector3(x3, 0.006, float(z)), _deco.randf_range(0.4, 0.9), _deco.randf_range(0.12, 0.3), Color(0.8, 0.84, 0.8), 12, 0.3, "tuft")
			x3 += 0.75
		_tufts(a, b, 1.8, 2.15, int((b - a) * 3.0), 0.15)
		_tufts(a, b, 2.15, 4.2, int((b - a) * 9.0), 0.24)
		for i in int((b - a) * 0.7):
			var r := _deco.randf_range(0.035, 0.085)
			_boulder(Vector3(_deco.randf_range(a, b), 0.0, _deco.randf_range(-1.8, 1.9)), Vector3(r * 1.3, r * 0.8, r), Color("#9a9182"), Color("#c6bca8"), Color("#7d7362"), 6)

	for g in [[-11.0, 5.7], [15.3, 24.2], [37.2, 45.0]]:
		var w := float(g[1]) - float(g[0])
		_tufts(g[0], g[1], -2.35, -1.95, int(w * 3.0), 0.17)
		_tufts(g[0], g[1], -8.0, -2.3, int(w * 9.0), 0.2)


## 路边的野花：冬天没有
func _wild_flowers() -> void:
	var nd := Node3D.new()
	add_child(nd)
	_begin()
	for f in [[1.6, "bloom_white"], [3.4, "bloom_gold"], [6.8, "bloom_violet"], [9.6, "bloom_white"], [12.2, "bloom_gold"], [14.6, "bloom_pink"],
			[17.4, "bloom_white"], [20.6, "bloom_gold"], [22.9, "bloom_violet"], [31.0, "bloom_gold"], [33.6, "bloom_white"], [35.8, "bloom_violet"]]:
		for k in 3:  # 三三两两一片，不排队
			prop(str(f[1]), Vector3(float(f[0]) + _deco.randf_range(-0.5, 0.5), -0.03, _deco.randf_range(2.3, 3.0)), _deco.randf_range(-0.3, 0.3), _deco.randf_range(0.6, 0.95))
	_commit(nd, false)
	_season_nodes.append([nd, ["spring", "summer", "autumn"]])


# ======================================================================
# 村口（0..6.0）：进城牌、大槐树石凳、挂大喇叭的木电线杆
# ======================================================================

func _village_gate(x0: float, x1: float) -> void:
	# 坐车回家路牌（to_home = 1.0）
	cyl("wood", Vector3(1.0, 0.0, -1.85), 0.045, 0.04, 2.35, 8)
	bx("sign_green", 0.5, 1.5, 1.95, 2.26, -1.9, -1.83)
	_label("← 进城", Vector3(1.0, 2.1, -1.82), 0.0056, Color("#f4eee1"))
	# 老槐树底下围着一圈歇脚矮石凳（gate_old = 3.0）
	for a_idx in 4:
		var a := float(a_idx) * PI * 0.5 + 0.4
		bc("slab_stone", Vector3(2.9 + cos(a) * 0.85, 0.22, -2.85 + sin(a) * 0.55), Vector3(0.55, 0.44, 0.34), -a)
	# 木电线杆与大喇叭（props.loudspeaker = 4.2）
	cyl("wood", Vector3(4.2, -0.02, -2.45), 0.13, 0.095, 5.4, 10)
	bx("wood", 3.65, 4.75, 4.75, 4.88, -2.52, -2.38)
	cyl("metal_white", Vector3(3.82, 4.88, -2.45), 0.04, 0.04, 0.12, 6)
	cyl("metal_white", Vector3(4.58, 4.88, -2.45), 0.04, 0.04, 0.12, 6)
	# 经典农村高音圆锥铁喇叭
	bc("metal_white", Vector3(4.36, 4.18, -2.28), Vector3(0.18, 0.18, 0.22))
	cyl("metal_white", Vector3(4.52, 4.02, -2.18), 0.08, 0.26, 0.34, 12)
	# 村口电线杆挂着的暖黄小灯泡
	tube("metal", PackedVector3Array([Vector3(4.2, 2.9, -2.45), Vector3(4.2, 3.08, -2.1), Vector3(4.2, 2.96, -1.92)]), 0.014, 4)
	cyl("bulb_v", Vector3(4.2, 2.84, -1.92), 0.048, 0.052, 0.12, 8)
	_add_lamp(Vector3(4.2, 2.7, -1.7), Color(1.0, 0.8, 0.46), 9.5, 1.55, 0.0)
	# 电线从村口拉到姥姥家屋檐
	_wire(Vector3(4.2, 4.85, -2.45), Vector3(6.5, 3.2, -2.45), 0.32)
	# 左远端一间农舍小轮廓
	bx("mud_wall", -4.2, -1.2, 0.0, 2.5, -6.2, -3.6)
	bc("tile_grey", Vector3(-2.7, 3.02, -4.25), Vector3(3.5, 0.1, 1.85), 0.0, deg_to_rad(28.0))
	bc("tile_grey", Vector3(-2.7, 3.02, -5.55), Vector3(3.5, 0.1, 1.85), 0.0, deg_to_rad(-28.0))


# ======================================================================
# 姥姥家的院（6.0..15.0）：红砖院墙、青瓦泥墙剖面农舍（土炕/木桌）、竹藤架、压水井、鸡舍
# ======================================================================

func _grandma_yard(x0: float, x1: float) -> void:
	# 院内地坪
	bx("dirt_light", x0, x1, -0.02, 0.02, -5.8, -0.5)
	# 红砖矮院墙（两侧围拢，正面敞开左右只留矮门垛，绝不遮挡人物）
	# 右边那头收在 z = -2.2：再往前，门垛就立在两个人当中，像一根烟囱
	bx("brick", x0 - 0.15, x0 + 0.15, 0.0, 1.55, -5.8, -0.75)
	bx("brick", x1 - 0.15, x1 + 0.15, 0.0, 1.25, -5.8, -2.4)
	bx("brick", x0, x1, 0.0, 1.65, -5.95, -5.65)
	bx("brick_dark", x0 - 0.2, x0 + 0.25, 0.0, 1.95, -0.95, -0.55)
	bx("brick_dark", x1 - 0.2, x1 + 0.2, 0.0, 1.45, -2.6, -2.2)
	bx("tile_grey", x0 - 0.26, x0 + 0.3, 1.95, 2.1, -1.0, -0.5)
	bx("tile_grey", x1 - 0.26, x1 + 0.26, 1.45, 1.57, -2.66, -2.14)
	# 院门暖灯泡
	cyl("bulb_v", Vector3(x0 + 0.02, 2.14, -0.75), 0.045, 0.045, 0.1, 8)
	_add_lamp(Vector3(x0 + 0.05, 2.0, -0.5), Color(1.0, 0.78, 0.45), 7.5, 1.35, 0.0)
	# 青瓦泥墙农舍剖面屋（6.3..11.4，敞口朝 +Z）
	var hx0 := 6.3
	var hx1 := 11.4
	var hz_b := -5.45
	var hz_f := -2.25
	var hh := 2.95
	bx("mud_wall", hx0, hx1, 0.0, hh, hz_b - 0.2, hz_b)
	bx("brick", hx0, hx1, 0.0, 0.72, hz_b, hz_b + 0.04)
	bx("mud_wall", hx0 - 0.18, hx0, 0.0, hh, hz_b, hz_f)
	bx("mud_wall", hx1, hx1 + 0.18, 0.0, hh, hz_b, hz_f)
	bx("wood", hx0 - 0.1, hx1 + 0.1, hh - 0.14, hh, hz_f - 0.1, hz_f + 0.16)
	# 坡顶青瓦与小砖烟囱
	bc("tile_grey", Vector3((hx0 + hx1) * 0.5, hh + 0.68, hz_f - 0.75), Vector3(hx1 - hx0 + 0.9, 0.12, 2.25), 0.0, deg_to_rad(28.0))
	bc("tile_grey", Vector3((hx0 + hx1) * 0.5, hh + 0.68, hz_b + 0.75), Vector3(hx1 - hx0 + 0.9, 0.12, 2.25), 0.0, deg_to_rad(-28.0))
	bx("concrete", hx0 - 0.42, hx1 + 0.42, hh + 1.15, hh + 1.32, (hz_b + hz_f) * 0.5 - 0.12, (hz_b + hz_f) * 0.5 + 0.12)
	bx("brick_dark", hx0 + 0.6, hx0 + 1.05, hh + 0.85, hh + 1.85, hz_b + 0.35, hz_b + 0.8)
	# 农舍剖面内部登记为敞开防雨雪盒子
	open_dry.append(_dry_lo.size())
	_dry(Vector3(hx0 + 0.06, -0.05, hz_b + 0.06), Vector3(hx1 - 0.06, hh - 0.1, hz_f - 0.05))
	# 木格纸窗（夜里透暖光）
	bx("glass", 7.3, 8.7, 1.35, 2.2, hz_b + 0.01, hz_b + 0.04, Color(0.2, 0.35, 0.7))
	for kx in 3:
		bx("wood", 7.3 + kx * 0.46, 7.35 + kx * 0.46, 1.35, 2.2, hz_b + 0.03, hz_b + 0.07)
	bx("wood", 7.3, 8.7, 1.75, 1.8, hz_b + 0.03, hz_b + 0.07)
	# 暖烘烘的土炕与红花被卷（yard_bed = 8.0）
	bx("brick", 6.55, 9.15, 0.02, 0.58, -5.25, -3.7)
	bx("straw", 6.58, 9.12, 0.58, 0.63, -5.22, -3.74)
	# 被卷 + 小炕桌
	cyl("quilt_red", Vector3(7.0, 0.76, -4.65), 0.16, 0.16, 0.68, 10)
	bc("quilt_red", Vector3(7.9, 0.67, -4.45), Vector3(1.15, 0.08, 0.92))
	bx("wood", 8.5, 9.0, 0.63, 0.88, -4.4, -3.95)
	# 老木桌与小板凳（yard_table = 10.5）
	bx("wood_light", 9.85, 11.05, 0.7, 0.76, -3.85, -2.95)
	for lx in [9.95, 10.95]:
		for lz in [-3.75, -3.05]:
			bx("wood", float(lx) - 0.03, float(lx) + 0.03, 0.02, 0.7, float(lz) - 0.03, float(lz) + 0.03)
	for sx in [9.55, 11.22]:
		bx("wood_light", float(sx) - 0.14, float(sx) + 0.14, 0.36, 0.4, -3.55, -3.22)
		bx("wood", float(sx) - 0.1, float(sx) + 0.1, 0.02, 0.36, -3.5, -3.28)
	# 屋里一盏暖黄白炽灯
	cyl("bulb_v", Vector3(8.8, 2.38, -3.5), 0.045, 0.05, 0.11, 8)
	_add_lamp(Vector3(8.8, 2.2, -3.3), Color(1.0, 0.78, 0.44), 7.5, 1.55, 0.25)
	# 屋檐下挂着蒜辫子与金黄老玉米
	for gx in [6.8, 7.15, 9.6, 9.95]:
		cyl("cloth", Vector3(float(gx), 2.15, hz_f + 0.12), 0.04, 0.06, 0.45, 6)
	for cx_e in [10.45, 10.7, 10.95]:
		cyl("straw", Vector3(float(cx_e), 2.18, hz_f + 0.12), 0.045, 0.03, 0.38, 6)
	# 院前檐下青藤丝瓜竹架（斑驳遮阴，柱子避开农舍室内）
	for bx_p in [9.45, 12.25]:
		for bz_p in [-2.18, -0.92]:
			cyl("bamboo", Vector3(float(bx_p), 0.02, float(bz_p)), 0.035, 0.03, 2.48, 6)
	for ry in range(4):
		var rz := -2.18 + float(ry) * 0.42
		tube("bamboo", PackedVector3Array([Vector3(9.35, 2.48, rz), Vector3(12.35, 2.48, rz)]), 0.022, 4)
	for rx in range(5):
		var rpx := 9.45 + float(rx) * 0.7
		tube("bamboo", PackedVector3Array([Vector3(rpx, 2.5, -2.24), Vector3(rpx, 2.5, -0.86)]), 0.02, 4)
	# 悬挂的青绿丝瓜
	for lx_g in [10.0, 10.95, 11.75]:
		cyl("prop_v", Vector3(float(lx_g), 1.85, -1.55), 0.038, 0.028, 0.55, 6, Color("#5a9642"))
	# 压水井（props.pump_well = 11.8）
	cyl("slab_stone", Vector3(11.8, 0.02, -2.35), 0.58, 0.56, 0.08, 12)
	cyl("pump_green", Vector3(11.8, 0.1, -2.35), 0.095, 0.075, 0.92, 10)
	cyl("pump_green", Vector3(11.8, 0.96, -2.35), 0.11, 0.11, 0.16, 10)
	tube("pump_green", PackedVector3Array([Vector3(11.8, 0.88, -2.35), Vector3(12.28, 1.05, -2.35)]), 0.022, 5)
	tube("pump_green", PackedVector3Array([Vector3(11.8, 0.68, -2.35), Vector3(11.55, 0.62, -2.18)]), 0.03, 5)
	cyl("wood", Vector3(11.48, 0.1, -2.02), 0.14, 0.16, 0.28, 10)
	# 晒玉米的竹匾
	cyl("straw", Vector3(12.55, 0.02, -1.65), 0.55, 0.58, 0.05, 14)
	for k in 8:
		var a := float(k) * TAU / 8.0
		cyl("prop_v", Vector3(12.55 + cos(a) * 0.28, 0.07, -1.65 + sin(a) * 0.28), 0.05, 0.03, 0.14, 6, Color("#ecc348"))
	# 简易鸡舍（yard_chicken = 13.2，登记 _dry 与 open_dry）
	bx("mud_wall", 12.6, 14.3, 0.02, 1.05, -4.3, -4.12)
	bx("mud_wall", 12.52, 12.68, 0.02, 1.05, -4.3, -3.2)
	bx("mud_wall", 14.22, 14.38, 0.02, 1.05, -4.3, -3.2)
	bc("straw", Vector3(13.45, 1.18, -3.65), Vector3(2.15, 0.1, 1.45), 0.0, deg_to_rad(14.0))
	open_dry.append(_dry_lo.size())
	_dry(Vector3(12.65, -0.05, -4.15), Vector3(14.25, 1.05, -3.2))


# ======================================================================
# 河沟与石板桥（24.0..30.0，creek_bank = 27.0）
# ======================================================================

func _creek(x0: float, x1: float) -> void:
	# 河沟两岸土坡
	bx("dirt", x0 - 0.1, x0 + 0.65, -0.45, -0.02, -18.0, 12.0)
	bx("dirt", x1 - 0.65, x1 + 0.1, -0.45, -0.02, -18.0, 12.0)
	# 石板桥跨在人行线上（X = 24.4..29.6）
	bx("slab_stone", 24.3, 29.7, -0.06, 0.04, -1.3, 1.35)
	for px in [25.6, 27.0, 28.4]:
		bx("slab_stone", float(px) - 0.22, float(px) + 0.22, CREEK_Y - 0.25, -0.06, -1.2, 1.25)
	# 河岸水边踏石（creek_bank = 27.0）
	bx("slab_stone", 26.4, 27.6, -0.18, -0.06, -1.9, -1.3)
	bx("slab_stone", 26.55, 27.45, -0.32, -0.18, -2.4, -1.85)
	# 河滩边芦苇丛
	for rx in [24.8, 25.2, 28.7, 29.1]:
		for k in 4:
			var bx_r := float(rx) + _rng.randf_range(-0.22, 0.22)
			var bz_r := _rng.randf_range(-4.5, -2.4)
			tube("reed", PackedVector3Array([Vector3(bx_r, -0.25, bz_r), Vector3(bx_r + 0.05, 0.72, bz_r)]), 0.015, 4, 0.005)


# ======================================================================
# 晒场（30.0..36.5）：黄土坪、麦秸垛、露天电影白布
# ======================================================================

func _threshing(x0: float, x1: float) -> void:
	bx("dirt_light", x0, x1 + 2.5, -0.02, 0.02, -7.8, 0.2)
	# 两个圆润可爱的麦秸垛
	var stacks := [[30.9, -5.6, 1.3], [35.9, -5.2, 1.45]]
	for st in stacks:
		var sx := float(st[0])
		var sz := float(st[1])
		var r := float(st[2])
		cyl("straw", Vector3(sx, 0.02, sz), r, r * 0.92, 1.15, 14)
		cyl("straw", Vector3(sx, 1.17, sz), r * 0.94, 0.14, 1.25, 14)
	# 露天电影白布（threshing_ground = 33.0）
	for px in [31.9, 34.7]:
		cyl("bamboo", Vector3(float(px), 0.02, -3.85), 0.055, 0.042, 3.65, 8)
		tube("rope", PackedVector3Array([Vector3(float(px), 3.35, -3.85), Vector3(float(px) + (-0.8 if px < 33.0 else 0.8), 0.02, -4.65)]), 0.009, 3)
	bx("screen_cloth", 31.98, 34.62, 1.5, 3.3, -3.87, -3.82)
	# 前面两条低矮木条长凳占座
	for bx_d in [32.3, 33.8]:
		bx("wood_light", float(bx_d) - 0.65, float(bx_d) + 0.65, 0.36, 0.42, -2.35, -2.05)
		bx("wood", float(bx_d) - 0.52, float(bx_d) - 0.42, 0.02, 0.36, -2.3, -2.1)
		bx("wood", float(bx_d) + 0.42, float(bx_d) + 0.52, 0.02, 0.36, -2.3, -2.1)
	# 晒场边缘暖黄小木杆灯
	cyl("wood", Vector3(30.35, 0.02, -2.5), 0.08, 0.065, 3.35, 8)
	cyl("bulb_v", Vector3(30.35, 3.22, -2.32), 0.048, 0.048, 0.11, 8)
	_add_lamp(Vector3(30.35, 3.0, -2.1), Color(1.0, 0.82, 0.52), 9.0, 1.4, 0.0)


# ======================================================================
# 远处层层吉卜力青山
# ======================================================================

func _hills_bg() -> void:
	var near_hills := [[-10.0, -32.0, 22.0, 6.8], [14.0, -36.0, 26.0, 8.2], [38.0, -34.0, 24.0, 7.6]]
	for h in near_hills:
		var rise := Kit.ellipsoid(Vector3(float(h[2]) * 0.74, float(h[3]) * 0.45, 8.0), 14, 6)
		_tool("hill_a").append_from(rise, 0, Transform3D(Basis.IDENTITY, Vector3(h[0], -0.6, h[1])))
	var far_hills := [[-16.0, -54.0, 32.0, 12.5], [16.0, -58.0, 36.0, 14.8], [48.0, -56.0, 32.0, 13.0]]
	for h2 in far_hills:
		var rise := Kit.ellipsoid(Vector3(float(h2[2]) * 0.7, float(h2[3]) * 0.48, 10.0), 14, 6)
		_tool("hill_b").append_from(rise, 0, Transform3D(Basis.IDENTITY, Vector3(h2[0], -1.2, h2[1])))


## 地那头还有人家：几座青瓦房、田埂上一排排钻天杨（夏天绿、秋天黄、冬天光着，杈上有喜鹊窝）
func _far_village() -> void:
	var houses := [["far_house", Vector3(-4.0, -0.1, -19.0), 0.12, 0.9], ["far_house", Vector3(18.6, -0.1, -22.0), -0.1, 0.95], ["far_house", Vector3(24.2, -0.1, -23.5), 0.05, 0.85], ["far_house", Vector3(36.0, -0.1, -20.0), -0.14, 0.95]]
	_props_in(["spring", "summer", "autumn", "winter"], houses)
	var rows: Array = []
	for i in 26:
		if i % 7 == 6:  # 排里缺一棵，才像真的
			continue
		rows.append([Vector3(-10.0 + i * 2.1 + _deco.randf_range(-0.3, 0.3), -0.1, -25.0 - (i % 9) * 0.35), _deco.randf_range(-0.4, 0.4), _deco.randf_range(0.8, 1.1)])
	for g: Array in [["poplar", ["spring", "summer"]], ["poplar_gold", ["autumn"]], ["poplar_bare", ["winter"]]]:
		var items: Array = []
		for r: Array in rows:
			items.append(["poplar_nest" if g[0] == "poplar_bare" and items.size() % 6 == 2 else g[0], r[0], r[1], r[2]])
		_props_in(g[1], items)


# ======================================================================
# 大槐树、垂柳、丝瓜藤棚顶
# ======================================================================

func _trees() -> void:
	_begin()
	_tree(Vector3(2.9, 0.0, -2.85), 1.38, "park")
	_tree(Vector3(-2.4, 0.0, -5.0), 1.15, "park")
	_tree(Vector3(20.7, 0.0, -5.9), 1.12, "park")
	_tree(Vector3(28.5, 0.0, -4.6), 1.08, "willow")
	_tree(Vector3(23.9, 0.0, -6.4), 1.05, "park")
	_tree(Vector3(37.2, 0.0, -6.0), 1.25, "park")
	_commit(self)
	# 丝瓜架子：跟着柳树一样秋天发黄、冬天落光，只剩干藤
	for h: Array in [[-1.8, 3.1, 0.24], [-1.25, 2.9, 0.22]]:
		_hedge(Vector3(10.85, 2.55, float(h[0])), float(h[1]), float(h[2]))
		_foliage[-1][2] = "willow"
	var dry := Node3D.new()
	add_child(dry)
	_begin()
	for k in 9:
		var vx := 9.5 + k * 0.34
		tube("trunk", PackedVector3Array([Vector3(vx, 2.56, -1.95), Vector3(vx + 0.12, 2.63, -1.6), Vector3(vx - 0.06, 2.57, -1.15), Vector3(vx + 0.05, 2.2 - (k % 3) * 0.16, -1.08)]), 0.011, 4)
	_commit(dry, false)
	_by_season.append([dry, ["winter"]])


# ======================================================================
# 玉米地（15.0..24.0，留出 corn_row = 19.5 与 cousin = 21.0 小路）与向日葵
# ======================================================================

func _crops_and_sunflowers() -> void:
	# 春夏秋高玉米
	_corn_tall = Node3D.new()
	add_child(_corn_tall)
	_begin()
	for row_z in [-1.85, -2.75, -3.75, -4.9, -6.2]:
		var cx := 15.3
		while cx < 23.8:
			# 留出 corn_row (19.5) 的进田小径
			if absf(cx - 19.5) < 0.72 and row_z > -3.5:
				cx += 0.65
				continue
			var h := _rng.randf_range(1.9, 2.35)
			cyl("corn_col", Vector3(cx, 0.0, float(row_z)), 0.032, 0.018, h, 5, Color("#568f3c"))
			# 长叶从茎两边交错伸展，叶尖向下弯。
			for j in 5:
				var side := -1.0 if j % 2 == 0 else 1.0
				var base := Vector3(cx, h * (0.28 + j * 0.14), float(row_z))
				var arc := PackedVector3Array([base, base + Vector3(side * 0.125, 0.17, 0), base + Vector3(side * 0.27, 0.23, -0.02), base + Vector3(side * 0.41, 0.13, -0.06)])
				Kit.tube_into(_tool("corn_col"), arc, 0.069, 4, 0.004, Color("#6da345") if j % 2 else Color("#598543"))
			cyl("corn_col", Vector3(cx, h, float(row_z)), 0.025, 0.008, 0.22, 4, Color("#d4b64c"))
			cx += 0.62
	# 向日葵花带（村口路边与玉米田边）
	var sf_xs := [5.0, 5.45, 15.6, 16.25, 17.0, 22.4, 23.1]
	for sx in sf_xs:
		var h2 := _rng.randf_range(1.35, 1.75)
		cyl("corn_col", Vector3(float(sx), 0.0, -1.45), 0.028, 0.02, h2, 5, Color("#4b8036"))
		var center := Vector3(sx, h2, -1.4)
		var face := Vector3(0.13 * sin(sx), 0.32, 0.94).normalized()
		for j in 13:
			var a := j * TAU / 13.0
			var petal := Vector3(cos(a), sin(a), -0.33 * sin(a))
			Kit.tube_into(_tool("corn_col"), PackedVector3Array([center + petal * 0.095, center + petal * 0.22]), 0.054, 5, 0.012, Color("#f6bd24"))
		Kit.tube_into(_tool("corn_col"), PackedVector3Array([center + face * 0.05, center]), 0.001, 12, 0.13, Color("#5a3b20"))
	_commit(_corn_tall)
	_season_nodes.append([_corn_tall, ["spring", "summer", "autumn"]])

	# 冬天：收割后的矮玉米茬
	_corn_stubble = Node3D.new()
	add_child(_corn_stubble)
	_begin()
	for row_z in [-1.85, -2.75, -3.75]:
		var cx2 := 15.4
		while cx2 < 23.6:
			cyl("straw", Vector3(cx2, 0.0, float(row_z)), 0.03, 0.02, 0.28, 4)
			cx2 += 0.8
	_commit(_corn_stubble, false)
	_season_nodes.append([_corn_stubble, ["winter"]])


# ======================================================================
# 院里动态小景：晾衣绳晃动的白床单、几只小鸡（其中一只低头啄食）
# ======================================================================

## 冬天河沟边上扯一溜红灯笼：雪地里什么都是灰蓝的，得有一样东西是红的、亮的，画面才有主角
func _winter_lanterns() -> void:
	var fete := Node3D.new()
	add_child(fete)
	_begin()
	var a := Vector3(20.9, 3.75, -2.9)
	var b := Vector3(30.2, 3.75, -3.1)
	for p: Vector3 in [a, b]:
		cyl("trunk", Vector3(p.x, -0.05, p.z), 0.075, 0.05, 3.9, 7)
	_wire(a, b, 0.55)
	var g := Glow.new()
	for i in 8:
		var t := (i + 0.5) / 8.0
		var at := a.lerp(b, t) + Vector3(0.0, -0.55 * 4.0 * t * (1.0 - t) - 0.42, 0.0)
		var big := 1.0 + 0.18 * (i % 2)
		tube("lantern", PackedVector3Array([at + Vector3(0, 0.24, 0) * big, at + Vector3(0, 0.12, 0) * big]), 0.12 * big, 12, 0.29 * big)
		tube("lantern", PackedVector3Array([at + Vector3(0, 0.12, 0) * big, at + Vector3(0, -0.12, 0) * big]), 0.29 * big, 12, 0.29 * big)
		tube("lantern", PackedVector3Array([at + Vector3(0, -0.12, 0) * big, at + Vector3(0, -0.24, 0) * big]), 0.29 * big, 12, 0.12 * big)
		for y: float in [0.24, -0.28]:
			cyl("straw", at + Vector3(0, y, 0) * big, 0.12 * big, 0.12 * big, 0.05, 10)
		tube("lantern", PackedVector3Array([at + Vector3(0, -0.28, 0) * big, at + Vector3(0, -0.56, 0) * big]), 0.025, 5, 0.045)
		g.soft(at + Vector3(0, 0, 0.32), 0.62, Color(1.0, 0.22, 0.10), 0.38)
	fete.add_child(g.mesh())
	_commit(fete)
	_season_nodes.append([fete, ["winter"]])


func _dynamic_props() -> void:
	# 晾衣绳与白床单/蓝衬衣
	_begin()
	cyl("bamboo", Vector3(14.0, 0.02, -2.35), 0.038, 0.032, 2.25, 6)
	_wire(Vector3(11.35, 2.15, -2.35), Vector3(14.0, 2.15, -2.35), 0.12)
	_commit(self)

	_clothes = Node3D.new()
	_clothes.position = Vector3(12.65, 2.08, -2.35)
	add_child(_clothes)
	_begin()
	bx("cloth", -0.82, -0.02, -1.12, 0.0, -0.015, 0.015)
	bx("prop_v", 0.22, 0.78, -0.78, 0.0, -0.02, 0.02, Color("#6295bc"))
	_commit(_clothes, false)

	# 几只胖乎乎的散养鸡（yard_chicken = 13.2）
	_begin()
	var hens := [[12.95, -2.4, Color("#f2ece0")], [13.55, -2.55, Color("#b86b3a")], [13.85, -2.05, Color("#e8d3b2")]]
	for h in hens:
		var hx := float(h[0])
		var hz := float(h[1])
		var hc: Color = h[2]
		bc("prop_v", Vector3(hx, 0.2, hz), Vector3(0.24, 0.18, 0.16), 0.3, 0.0, hc)
		cyl("prop_v", Vector3(hx + 0.09, 0.25, hz), 0.055, 0.045, 0.12, 6, hc)
		bx("sign_red", hx + 0.08, hx + 0.13, 0.37, 0.42, hz - 0.02, hz + 0.02)
	_commit(self, false)

	# 一只低头啄米的小白鸡（动态）
	_chick_head = Node3D.new()
	_chick_head.position = Vector3(13.28, 0.18, -2.08)
	add_child(_chick_head)
	_begin()
	bc("prop_v", Vector3(0.0, 0.02, 0.0), Vector3(0.23, 0.17, 0.15), 0.0, 0.0, Color("#f5efe2"))
	cyl("prop_v", Vector3(0.11, 0.06, 0.0), 0.05, 0.042, 0.11, 6, Color("#f5efe2"))
	bx("sign_red", 0.1, 0.14, 0.16, 0.21, -0.02, 0.02)
	_commit(_chick_head, false)


# ======================================================================
# 年代变化（早年大陶水缸 → 后来农舍太阳能热水器）
# ======================================================================

func _era_props() -> void:
	var old := Node3D.new()
	add_child(old)
	_begin()
	cyl("brick_dark", Vector3(6.65, 0.02, -1.7), 0.3, 0.36, 0.68, 12)
	_commit(old)
	_era_nodes.append([old, 0, 1])

	var neo := Node3D.new()
	add_child(neo)
	_begin()
	bc("glass", Vector3(8.9, 4.15, -3.15), Vector3(1.65, 0.06, 1.05), 0.0, deg_to_rad(28.0))
	cyl("metal_white", Vector3(8.9, 4.45, -3.65), 0.24, 0.24, 1.4, 10)
	_commit(neo)
	_era_nodes.append([neo, 2, 4])


# ======================================================================
# 清澈浅水小河沟（river_water.gdshader）
# ======================================================================

func _creek_water() -> void:
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = WATER
	_water_mat.set_shader_parameter("deep", Color("#1e6268"))
	_water_mat.set_shader_parameter("murk", Color("#3c8c7c"))
	_water_mat.set_shader_parameter("bank_col", Color("#2e4d30"))
	_water_mat.set_shader_parameter("far_z", -22.0)
	_water_mat.set_shader_parameter("refl", 0.78)
	var pm := PlaneMesh.new()
	pm.size = Vector2(5.6, 30.0)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = _water_mat
	mi.position = Vector3(27.0, CREEK_Y, -3.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "creek_water"
	add_child(mi)


# ======================================================================
# 四季与每帧更新
# ======================================================================

func set_season(season: String) -> void:
	super.set_season(season)
	for s in _season_nodes:
		(s[0] as Node3D).visible = (s[1] as Array).has(season)
	var g := {"spring": "#6b994a", "summer": "#4d823b", "autumn": "#9f8742", "winter": "#8a826c"}
	(_mat("grass") as ShaderMaterial).set_shader_parameter("col_a", Color(str(g.get(season, "#5c8c42"))))
	var hill := {"spring": "#7fa566", "summer": "#668f60", "autumn": "#a58d55", "winter": "#bcc4c6"}
	(_mat("hill_a") as ShaderMaterial).set_shader_parameter("col_a", Color(str(hill.get(season, "#668f60"))))
	if _corn_tall != null:
		var c_tint := {
			"spring": Color("#d8f0ad"),
			"summer": Color("#ffffff"),
			"autumn": Color("#e0b25a"),
		}
		var cm := _mat("corn_col") as ShaderMaterial
		cm.set_shader_parameter("col_a", c_tint.get(season, Color.WHITE))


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
	# 晾衣绳白床单轻摆
	if _clothes != null:
		_clothes.rotation.x = 0.07 + sin(_t * 1.65) * 0.09
		_clothes.rotation.z = sin(_t * 0.95) * 0.025
	# 小鸡点头啄食
	if _chick_head != null:
		var peck := maxf(0.0, sin(_t * 2.2))
		_chick_head.rotation.z = -peck * peck * 0.42
	# 同步小河沟天色（空安全）
	if stage != null and _water_mat != null and stage.sky != null:
		var sk: ShaderMaterial = stage.sky
		_water_mat.set_shader_parameter("sky_hor", sk.get_shader_parameter("horizon"))
		_water_mat.set_shader_parameter("sky_top", sk.get_shader_parameter("zenith"))
		_water_mat.set_shader_parameter("sun_dir", sk.get_shader_parameter("sun_dir"))
