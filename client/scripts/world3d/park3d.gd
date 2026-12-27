extends "res://scripts/world3d/set3d.gd"
## 公园（content/maps/park.yaml，宽 32 米）的实时 3D：日漫绘景风的河畔老公园。
## 严格对齐 park.yaml 的区域、出口、点位横坐标（100 世界像素 = 1 米，人走线 Z = 0，地面 Y = 0）：
##   - park_gate (0..5.8)：红漆木梁与青灰砖拱门（招牌「河畔公园」）、铁艺栅栏、公告栏、往医院的指路牌
##   - lake_path (5.8..16.7)：临湖花岗岩石栏杆、曲折湖岸与日漫湖面（river_water.gdshader）、码头小木船（lake_walk 10.8）、
##     远岸石拱桥与杨柳/春樱/秋杏、钉着小铜牌的长椅（lake_bench 14.5）
##   - pavilion (16.7..23.3)：六角红柱攒尖顶亭子（静波亭，pavilion_choir 20.0）、翘檐瓦顶、石桌石凳、红灯笼，
##     亭内登记 _dry 与 open_dry（雨雪不往亭内落）
##   - square (23.3..32.0)：几何石砖广场、水写字湿痕与大笔水桶（square_ground 27.5）、健身器材（按年代换木桩/黄蓝器材）、
##     广场舞音箱（square_dance 30.5）、暖黄公园地灯与远山轮廓。

const WATER := preload("res://shaders/3d/river_water.gdshader")

const Vista := preload("res://scripts/world3d/vista3d.gd")
const W := 32.0
const WY := -0.65       ## 湖面高度
const LAKE_Z0 := -1.65  ## 近岸湖水边缘
const LAKE_FAR := -36.0 ## 远岸堤线
const MAX_LAMPS := 8    ## 兼容渲染器单物体最多吃 8 盏灯

var _water_mat: ShaderMaterial
var _hills: Vista   ## 湖对岸的山和塔（art3d/vista/park.res）
var _boats: Array = []          ## [Node3D, 基准 Y, 相位]
var _season_nodes: Array = []   ## [Node3D, 适用季节数组]
var _t := 0.0


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 20261219
	look = p_look
	_materials()
	_begin()
	_ground()
	_park_gate(0.0, 5.8)
	_lake_shore(5.8, 16.7)
	_pavilion(20.0)
	_square(23.3, 32.0)
	_far_park()
	_props()
	_commit(self)
	_trees_and_hedges()
	_gate_lamps_and_props()
	_era_props()
	_lake_water()
	_boats_build()
	_season_props()
	set_look(look)
	_props_in(["winter"], [["snowman", Vector3(17.6, 0, -1.25), -0.2, 1.05], ["snow_heap", Vector3(4.2, 0, -1.2), 0.0, 0.9], ["snow_bank", Vector3(29.0, 0, -1.2)]], [[2.0, 16.6, 1.0], [27.0, 18.6, 0.85]])
	# 冬天水边和广场后头几株红梅，灯杆上挂灯笼：过年了
	Plum.plant(self, [[Vector3(15.6, 0, -2.2), 1.05, 0.2], [Vector3(25.2, 0, -3.3), 1.25, 2.7], [Vector3(28.6, 0, -3.6), 1.15, 0.6], [Vector3(31.6, 0, -4.4), 1.3, 1.9]])
	_year_lanterns()
	set_season(season)


## 过年灯杆上挂的红灯笼，一根杆子两只
func _year_lanterns() -> void:
	var nd := Node3D.new()
	add_child(nd)
	_begin()
	for x: float in [13.7, 16.7, 24.4, 29.5, 32.8]:
		var z := -1.52 if x < 17.5 else -2.35
		bx("iron_fence", x - 0.42, x + 0.42, 2.86, 2.89, z - 0.015, z + 0.015)
		for s: float in [-0.36, 0.36]:
			var c := Vector3(x + s, 2.60, z)
			for y: float in [-0.17, 0.15]:
				cyl("brass", c + Vector3(0, y, 0), 0.07, 0.07, 0.03, 8)
			cyl("brass", c - Vector3(0, 0.36, 0), 0.035, 0.012, 0.18, 6)
			var g := MeshInstance3D.new()
			g.mesh = Kit.ellipsoid(Vector3(0.20, 0.165, 0.20), 14, 9)
			g.material_override = _mat("lantern")
			g.position = c
			g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			nd.add_child(g)
	_commit(nd, false)
	_by_season.append([nd, ["winter"]])


## Blender 做的街上小件（set3d.prop）
func _props() -> void:
	prop("bicycle", Vector3(4.4, 0, -1.3))
	prop("chess_table", Vector3(18.2, 0, -0.9))
	prop("bird_cage", Vector3(20.8, 2.5, -1.0))
	prop("cat_sleep", Vector3(12.6, 0, -0.8))
	prop("kid_toys", Vector3(27.0, 0, -0.8))
	prop("football_old", Vector3(28.1, 0, -0.7))
	prop("boombox", Vector3(23.0, 0, -0.75), 0.15)
	prop("thermos_old", Vector3(23.55, 0, -0.7), -0.3)
	prop("trike", Vector3(30.6, 0, -1.3))
	# 会动的小东西（critters3d.gd）
	sparrows(Vector3(9.4, 0.0, 0.5), 5, 1.0)
	sparrows(Vector3(24.0, 0.0, 0.5), 4)
	dragonflies(Vector3(15.4, 0.2, -2.6), 4, 1.8)
	butterflies(Vector3(12.6, 0.2, -0.9), 3, 1.4)   # 在人身后：镜头近，飞到跟前就成了一只大蛾子
	butterflies(Vector3(20.5, 0.2, -0.9), 2)
	fireflies(Vector3(10.0, 0.0, 1.2), 9, 2.2)
	fireflies(Vector3(23.0, 0.0, 1.2), 9, 2.2)


func _materials() -> void:
	extra_mats = {
		"park_slab": [2, "#cfc6b4", "#988e7f", Vector2(0.55, 0.55), 0.86, 0.9, 0.3, 0.1, 0.0],
		"park_slab_dark": [2, "#9a9284", "#6e675c", Vector2(0.42, 0.42), 0.88, 0.9, 0.32, 0.1, 0.0],
		"granite": [6, "#bcb4a6", "#000000", Vector2.ONE, 0.82, 0.7, 0.35, 0.09, 0.0],
		"grass": [6, "#5d8a4b", "#000000", Vector2.ONE, 0.98, 1.0, 0.0, 0.25, 0.0],
		"grass_far": [6, "#4d7843", "#000000", Vector2.ONE, 1.0, 0.4, 0.0, 0.18, 0.0],
		"soil": [6, "#66503b", "#000000", Vector2.ONE, 1.0, 0.9, 0.0, 0.2, 0.0],
		"tile_roof": [11, "#35434d", "#000000", Vector2(0.2, 0.24), 0.65, 1.15, 0.25, 0.1, 0.08],
		"pav_red": [4, "#a6352c", "#74211b", Vector2(0.14, 1.0), 0.52, 0.6, 0.2, 0.06, 0.0],
		"gold_trim": [0, "#d7a948", "#000000", Vector2.ONE, 0.38, 0.2, 0.0, 0.0, 0.65],
		"brass": [0, "#d2a24a", "#000000", Vector2.ONE, 0.32, 0.1, 0.0, 0.0, 0.78],
		"bench_wood": [10, "#9e6942", "#6d4528", Vector2(0.08, 1.0), 0.68, 0.8, 0.18, 0.1, 0.0],
		"boat_wood": [10, "#7c5234", "#4f321f", Vector2(0.1, 1.0), 0.76, 0.8, 0.28, 0.12, 0.0],
		"iron_fence": [0, "#2c413a", "#000000", Vector2.ONE, 0.5, 0.1, 0.0, 0.0, 0.52],
		"fitness_y": [0, "#e3b232", "#000000", Vector2.ONE, 0.4, 0.1, 0.0, 0.0, 0.25],
		"fitness_b": [0, "#2e73b0", "#000000", Vector2.ONE, 0.4, 0.1, 0.0, 0.0, 0.25],
		"water_chalk": [0, "#8f9a9c", "#000000", Vector2.ONE, 0.18, 0.0, 0.0, 0.0, 0.05],
		"bulb_park": [0, "#fff2cf", "#000000", Vector2.ONE, 0.35, 0.0, 0.0, 0.0, 0.0],
		"flower_dot": [0, "#ffffff", "#000000", Vector2.ONE, 0.75, 0.0, 0.0, 0.0, 0.0],
	}
	extra_glow = {
		"bulb_park": [4.5, "#ffd490"],
	}


# ======================================================================
# 地面与前景草坪
# ======================================================================

func _ground() -> void:
	# 主步道（整条贯穿，人走线 Z = 0）
	bx("park_slab", -10.0, 42.0, -0.25, 0.0, -1.5, 1.65)
	bx("park_slab_dark", -10.0, 42.0, -0.25, 0.006, 1.38, 1.65)
	bx("granite", -10.0, 42.0, -0.25, 0.08, 1.65, 1.88)
	# 前景柔缓草坪与花带（给画面底部添纵深，不遮挡人）
	bx("grass", -10.0, 42.0, -0.28, -0.02, 1.88, 18.0)
	_deco.seed = 5
	_tufts(-8.0, 40.0, 1.95, 2.3, 130, 0.13)
	_tufts(-8.0, 40.0, 2.3, 4.6, 420, 0.22)
	# 低矮花坛边与前景矮石灯
	var bx_pos := 2.4
	while bx_pos < 31.0:
		if absf(bx_pos - 10.8) > 1.2 and absf(bx_pos - 20.0) > 2.2:
			cyl("iron_fence", Vector3(bx_pos, -0.02, 2.05), 0.06, 0.055, 0.38, 8)
			cyl("bulb_park", Vector3(bx_pos, 0.36, 2.05), 0.052, 0.052, 0.09, 8)
			cyl("iron_fence", Vector3(bx_pos, 0.45, 2.05), 0.075, 0.03, 0.05, 8)
		bx_pos += 4.6


# ======================================================================
# 公园门口（0..5.8）：红柱青瓦拱门、铁栅栏、公告栏、往医院路标
# ======================================================================

func _park_gate(x0: float, x1: float) -> void:
	# 门口石板前坪
	bx("park_slab", -6.0, x1 + 0.2, -0.25, 0.0, -6.5, -1.48)
	# 主拱门（对应回街出口 to_street = 0.6，门洞宽大居中）
	var gx := 1.6
	var gz := -3.15
	# 两侧青灰砖垛与红漆立柱
	for side in [-1.55, 1.55]:
		var px: float = gx + float(side)
		bx("brick_grey", px - 0.34, px + 0.34, 0.0, 2.55, gz - 0.38, gz + 0.38)
		bx("granite", px - 0.42, px + 0.42, 0.0, 0.35, gz - 0.44, gz + 0.44)
		bx("granite", px - 0.4, px + 0.4, 2.55, 2.72, gz - 0.44, gz + 0.44)
		cyl("pav_red", Vector3(px, 2.72, gz), 0.14, 0.125, 1.38, 10)
	# 门额横梁与牌匾「河畔公园」
	bx("pav_red", gx - 2.05, gx + 2.05, 3.35, 3.92, gz - 0.24, gz + 0.24)
	bx("gold_trim", gx - 1.48, gx + 1.48, 3.4, 3.86, gz + 0.24, gz + 0.28)
	bx("sign_ink", gx - 1.42, gx + 1.42, 3.44, 3.82, gz + 0.27, gz + 0.31)
	_label("河畔公园", Vector3(gx, 3.63, gz + 0.32), 0.0085, Color("#f7e3a6"))
	# 翘檐灰瓦顶
	bc("tile_roof", Vector3(gx, 4.46, gz + 0.48), Vector3(4.95, 0.09, 1.32), 0.0, deg_to_rad(25.0))
	bc("tile_roof", Vector3(gx, 4.46, gz - 0.48), Vector3(4.95, 0.09, 1.32), 0.0, deg_to_rad(-25.0))
	bx("granite", gx - 2.52, gx + 2.52, 4.74, 4.88, gz - 0.12, gz + 0.12)
	for side in [-2.55, 2.55]:
		bc("gold_trim", Vector3(gx + float(side), 4.94, gz), Vector3(0.26, 0.18, 0.18), 0.0, deg_to_rad(-18.0 if side < 0.0 else 18.0))
	# 门下防雪防雨登记（敞着前脸）
	open_dry.append(_dry_lo.size())
	_dry(Vector3(gx - 1.9, -0.05, gz - 0.6), Vector3(gx + 1.9, 3.55, gz + 0.6))
	# 门口两盏红灯笼
	_lantern(Vector3(gx - 1.25, 3.12, gz + 0.28))
	_lantern(Vector3(gx + 1.25, 3.12, gz + 0.28))
	# 公园老式铁艺栅栏（左延伸 + 右接往医院小口）
	_fence_run(-8.5, gx - 1.9, gz)
	_fence_run(gx + 1.9, 4.45, gz)
	_fence_run(5.65, x1 + 0.1, gz)
	# 公告栏（3.5..4.4，带小瓦顶）
	bx("brick_grey", 3.45, 4.35, 0.0, 0.45, -2.55, -2.35)
	for sx in [3.5, 4.3]:
		cyl("pav_red", Vector3(float(sx), 0.45, -2.45), 0.04, 0.04, 1.85, 6)
	bx("wood_red", 3.44, 4.36, 0.9, 2.08, -2.52, -2.38)
	bx("paper", 3.52, 4.28, 0.98, 2.0, -2.38, -2.35)
	_label("游园须知", Vector3(3.9, 1.78, -2.34), 0.0042, Color("#9a332a"))
	bc("tile_roof", Vector3(3.9, 2.38, -2.45), Vector3(1.18, 0.06, 0.56), 0.0, deg_to_rad(14.0))
	# 往医院的路标（to_hospital = 5.0）
	bx("park_slab", 4.45, 5.65, -0.2, 0.008, -6.5, -1.5)
	cyl("iron_fence", Vector3(4.7, 0.0, -1.9), 0.035, 0.03, 2.38, 8)
	bx("sign_green", 4.22, 5.2, 1.98, 2.28, -1.94, -1.89)
	_label("→ 医院", Vector3(4.71, 2.13, -1.88), 0.0056, Color("#f4eee1"))
	# 往街上的指路牌（to_street = 0.6）
	cyl("iron_fence", Vector3(0.45, 0.0, -1.85), 0.035, 0.03, 2.32, 8)
	bx("sign_green", -0.02, 0.95, 1.94, 2.24, -1.89, -1.84)
	_label("← 河畔里", Vector3(0.46, 2.09, -1.83), 0.0052, Color("#f4eee1"))
	# 门口一条长椅
	_park_bench(Vector3(2.2, 0.0, -1.18))


func _fence_run(a: float, b: float, z: float) -> void:
	if b - a < 0.25:
		return
	bx("brick_grey", a, b, 0.0, 0.62, z - 0.16, z + 0.16)
	bx("granite", a - 0.02, b + 0.02, 0.62, 0.72, z - 0.2, z + 0.2)
	bx("iron_fence", a, b, 1.78, 1.84, z - 0.03, z + 0.03)
	bx("iron_fence", a, b, 0.88, 0.93, z - 0.025, z + 0.025)
	var n := int(maxf(2.0, floorf((b - a) / 0.18)))
	for i in n + 1:
		var fx: float = lerpf(a, b, float(i) / float(n))
		bx("iron_fence", fx - 0.014, fx + 0.014, 0.72, 1.9, z - 0.014, z + 0.014)


# ======================================================================
# 环湖路（5.8..16.7）：石栏杆、游船小码头、钉铜牌的长椅
# ======================================================================

func _lake_shore(x0: float, x1: float) -> void:
	# 护岸石墙（往水底下延伸）
	bx("brick_grey", x0, x1, WY - 0.5, -0.05, -1.68, -1.42)
	bx("granite", x0, x1, -0.05, 0.04, -1.72, -1.35)
	# 石栏杆，在 lake_walk = 10.8 处留出下水登船的小缺口（10.05..11.55）
	var piers := [5.9, 7.9, 9.9, 11.7, 13.7, 15.7, 16.7]
	for i in piers.size():
		var px: float = float(piers[i])
		bx("granite", px - 0.14, px + 0.14, 0.04, 0.94, -1.64, -1.36)
		bx("granite", px - 0.18, px + 0.18, 0.94, 1.02, -1.68, -1.32)
		cyl("granite", Vector3(px, 1.02, -1.5), 0.09, 0.04, 0.1, 8)
		if i == piers.size() - 1:
			break
		var a: float = px + 0.14
		var b: float = float(piers[i + 1]) - 0.14
		if a > 9.95 and b < 11.65:
			continue
		bx("granite", a, b, 0.04, 0.2, -1.59, -1.41)
		bx("granite", a, b, 0.8, 0.89, -1.6, -1.4)
		var m := int(maxf(2.0, floorf((b - a) / 0.40)))
		for k in range(1, m):
			var rx: float = lerpf(a, b, float(k) / float(m))
			bx(ns("granite"), rx - 0.045, rx + 0.045, 0.2, 0.8, -1.54, -1.46)      # 细柱子不投影，地上只落石柱和扶手的大影子
	# 游船小木栈道与台阶（lake_walk = 10.8）
	for s in 3:
		bx("granite", 10.08, 11.52, -0.02 - s * 0.16, 0.04 - s * 0.16, -2.05 - s * 0.34, -1.65 - s * 0.34)
	bx("bench_wood", 10.02, 11.58, WY + 0.16, WY + 0.24, -3.55, -2.5)
	for lx in [10.16, 11.44]:
		for lz in [-3.4, -2.65]:
			cyl("wood", Vector3(float(lx), WY - 0.5, float(lz)), 0.06, 0.06, 0.88, 6)
	# 系船小木桩
	cyl("wood", Vector3(11.48, WY - 0.2, -3.5), 0.075, 0.068, 0.72, 8)
	# 长椅：lake_bench = 14.5，以及 7.5 处再放一条
	_park_bench(Vector3(7.4, 0.0, -1.04))
	_park_bench(Vector3(14.5, 0.0, -1.04))
	# 亭子左接小石台过渡
	bx("park_slab", x1, 17.5, -0.22, 0.0, -2.6, -1.42)


## 公园长椅：铸铁椅脚、暖木条椅面与椅背、椅背上的小铜牌
func _park_bench(at: Vector3) -> void:
	for sx in [-0.62, 0.0, 0.62]:
		bx("iron_fence", at.x + float(sx) - 0.03, at.x + float(sx) + 0.03, 0.0, 0.42, at.z - 0.2, at.z + 0.2)
		if absf(float(sx)) > 0.3:
			bx("iron_fence", at.x + float(sx) - 0.025, at.x + float(sx) + 0.025, 0.42, 0.82, at.z - 0.24, at.z - 0.16)
			bx("iron_fence", at.x + float(sx) - 0.025, at.x + float(sx) + 0.025, 0.56, 0.6, at.z - 0.2, at.z + 0.18)
	for i in 3:
		bx("bench_wood", at.x - 0.72, at.x + 0.72, 0.42, 0.46, at.z - 0.16 + i * 0.125, at.z - 0.07 + i * 0.125)
	for i in 2:
		bc("bench_wood", Vector3(at.x, 0.6 + i * 0.145, at.z - 0.2 - i * 0.02), Vector3(1.44, 0.1, 0.04), 0.0, deg_to_rad(-10.0))
	# 椅背正中钉着一块小铜牌
	bx("brass", at.x - 0.08, at.x + 0.08, 0.7, 0.77, at.z - 0.21, at.z - 0.19)


# ======================================================================
# 六角红柱亭子「静波亭」（居中于 pavilion_choir = 20.0）
# ======================================================================

func _pavilion(cx: float) -> void:
	var cz := -3.45
	var r := 2.35
	var deck_y := 0.24
	# 临湖石台与台阶（正面朝 +Z，敞开方便合唱队与拉胡琴的）
	bx("granite", cx - 2.65, cx + 2.65, WY - 0.5, deck_y, cz - 2.55, -1.42)
	bx("park_slab", cx - 2.5, cx + 2.5, deck_y - 0.02, deck_y + 0.015, cz - 2.4, -1.45)
	bx("granite", cx - 1.35, cx + 1.35, 0.0, 0.12, -1.45, -1.05)
	bx("granite", cx - 1.15, cx + 1.15, 0.12, deck_y, -1.72, -1.35)
	# 六角亭柱（角度从正面偏开，正面两根留出宽门洞）
	var pts: Array = []
	for i in 6:
		var a := deg_to_rad(30.0 + float(i) * 60.0)
		var p := Vector3(cx + sin(a) * r, deck_y, cz + cos(a) * r)
		pts.append(p)
		# 白石鼓柱础 + 红漆圆木柱
		cyl("granite", p, 0.18, 0.16, 0.18, 10)
		cyl("pav_red", p + Vector3(0, 0.18, 0), 0.125, 0.11, 2.75, 10)
	# 亭周美人靠矮栏（正面朝向镜头的一跨敞开不拦）
	for i in 6:
		var j := (i + 1) % 6
		if i == 5:
			continue
		var pa: Vector3 = pts[i]
		var pb: Vector3 = pts[j]
		var mid := (pa + pb) * 0.5
		var seg_len := pa.distance_to(pb)
		var yaw := atan2(pb.x - pa.x, pb.z - pa.z)
		bc("pav_red", mid + Vector3(0, 0.44, 0), Vector3(0.09, 0.09, seg_len), yaw)
		bc("bench_wood", mid + Vector3(0, 0.34, 0), Vector3(0.28, 0.05, seg_len - 0.18), yaw)
		bc("pav_red", mid + Vector3(0, 0.86, 0), Vector3(0.09, 0.08, seg_len), yaw)
	# 檐下额枋与雀替
	for i in 6:
		var j := (i + 1) % 6
		var pa: Vector3 = pts[i]
		var pb: Vector3 = pts[j]
		var mid := (pa + pb) * 0.5
		var seg_len := pa.distance_to(pb)
		var yaw := atan2(pb.x - pa.x, pb.z - pa.z)
		bc("pav_red", mid + Vector3(0, 2.86, 0), Vector3(0.18, 0.24, seg_len + 0.1), yaw)
		bc("gold_trim", mid + Vector3(0, 2.72, 0), Vector3(0.12, 0.06, seg_len), yaw)
	# 匾额「静波亭」（挂在正面横枋上）
	bx("pav_red", cx - 0.72, cx + 0.72, 2.88, 3.24, cz + r * 0.866 + 0.04, cz + r * 0.866 + 0.12)
	bx("sign_ink", cx - 0.65, cx + 0.65, 2.94, 3.18, cz + r * 0.866 + 0.11, cz + r * 0.866 + 0.15)
	_label("静波亭", Vector3(cx, 3.06, cz + r * 0.866 + 0.16), 0.0056, Color("#f7e3a6"))
	# 攒尖重檐六角瓦顶（下檐 + 上檐 + 宝顶）
	for i in 6:
		var a_mid := deg_to_rad(60.0 + float(i) * 60.0)
		var dir := Vector3(sin(a_mid), 0.0, cos(a_mid))
		var yaw := a_mid
		var eave := Vector3(cx, deck_y + 3.45, cz) + dir * 1.72
		bc("tile_roof", eave, Vector3(2.85, 0.09, 2.15), yaw, deg_to_rad(28.0))
		var upper := Vector3(cx, deck_y + 4.35, cz) + dir * 0.92
		bc("tile_roof", upper, Vector3(1.62, 0.09, 1.55), yaw, deg_to_rad(38.0))
		# 脊线翘角
		var ra := deg_to_rad(30.0 + float(i) * 60.0)
		var rdir := Vector3(sin(ra), 0.0, cos(ra))
		tube("granite", PackedVector3Array([
			Vector3(cx, deck_y + 4.88, cz) + rdir * 0.2,
			Vector3(cx, deck_y + 3.75, cz) + rdir * 1.65,
			Vector3(cx, deck_y + 3.08, cz) + rdir * 3.12,
			Vector3(cx, deck_y + 3.24, cz) + rdir * 3.32,
		]), 0.055, 6, 0.03)
	cyl("gold_trim", Vector3(cx, deck_y + 4.82, cz), 0.26, 0.12, 0.34, 12)
	cyl("gold_trim", Vector3(cx, deck_y + 5.16, cz), 0.18, 0.04, 0.42, 10)
	# 亭内石桌石凳
	cyl("granite", Vector3(cx, deck_y, cz), 0.22, 0.19, 0.62, 10)
	cyl("granite", Vector3(cx, deck_y + 0.62, cz), 0.56, 0.56, 0.08, 16)
	for s in 4:
		var sa := deg_to_rad(45.0 + float(s) * 90.0)
		var sp := Vector3(cx + cos(sa) * 0.88, deck_y, cz + sin(sa) * 0.88)
		cyl("granite", sp, 0.17, 0.16, 0.42, 10)
		cyl("granite", sp + Vector3(0, 0.42, 0), 0.19, 0.19, 0.05, 10)
	# 亭顶挂两盏暖灯笼 + 主光源
	_lantern(Vector3(cx - 0.85, deck_y + 2.52, cz + 1.55))
	_lantern(Vector3(cx + 0.85, deck_y + 2.52, cz + 1.55))
	_add_lamp(Vector3(cx, deck_y + 2.25, cz + 0.2), Color(1.0, 0.78, 0.48), 8.5, 1.8, 0.2)
	# 亭子内部登记为敞开防雨雪盒子
	open_dry.append(_dry_lo.size())
	_dry(Vector3(cx - 2.35, -0.05, cz - 2.35), Vector3(cx + 2.35, deck_y + 2.85, cz + 2.1))


# ======================================================================
# 空地广场（23.3..32.0）：石砖地坪、水写字湿痕、健身器材与广场舞音箱
# ======================================================================

func _square(x0: float, x1: float) -> void:
	bx("park_slab", x0, x1 + 4.5, -0.25, 0.0, -7.2, -1.48)
	# 拼花边框
	bx("park_slab_dark", 24.4, 32.8, -0.25, 0.008, -6.2, -5.9)
	bx("park_slab_dark", 24.4, 32.8, -0.25, 0.008, -1.78, -1.52)
	bx("park_slab_dark", 24.4, 24.68, -0.25, 0.008, -6.2, -1.52)
	bx("park_slab_dark", 32.5, 32.8, -0.25, 0.008, -6.2, -1.52)
	# 广场中心暗色石圈
	_flat_ring("park_slab_dark", Vector3(28.5, 0.01, -3.5), 1.65, 0.14)
	# 水写字（square_ground 27.5）：地上几道微反光的湿水笔迹 + 塑料红水桶 + 大号海绵水笔
	var strokes := [
		[Vector3(27.0, 0.012, -0.55), Vector3(27.55, 0.012, -0.5)],
		[Vector3(27.25, 0.012, -0.85), Vector3(27.32, 0.012, -0.22)],
		[Vector3(27.68, 0.012, -0.78), Vector3(28.1, 0.012, -0.3)],
		[Vector3(27.7, 0.012, -0.32), Vector3(28.08, 0.012, -0.76)],
	]
	for st_pts in strokes:
		var a: Vector3 = st_pts[0]
		var b: Vector3 = st_pts[1]
		var mid := (a + b) * 0.5
		var yaw := atan2(b.x - a.x, b.z - a.z)
		bc("water_chalk", mid, Vector3(0.055, 0.005, a.distance_to(b)), yaw)
	cyl("sign_red", Vector3(26.6, 0.0, -1.15), 0.16, 0.19, 0.34, 12)
	cyl("water", Vector3(26.6, 0.28, -1.15), 0.175, 0.175, 0.02, 12)
	tube("wood", PackedVector3Array([Vector3(26.52, 0.12, -1.15), Vector3(26.78, 1.08, -1.12)]), 0.016, 6)
	# 后方矮花墙闭合东侧视野
	bx("brick_grey", x0, x1 + 6.0, 0.0, 0.85, -7.45, -7.12)
	bx("granite", x0, x1 + 6.0, 0.85, 0.96, -7.5, -7.06)
	# 广场边长椅
	_park_bench(Vector3(24.6, 0.0, -2.18))
	_park_bench(Vector3(29.8, 0.0, -6.2))


func _flat_ring(key: String, c: Vector3, r: float, t: float) -> void:
	var pts := PackedVector3Array()
	for i in 25:
		var a := TAU * float(i) / 24.0
		pts.append(c + Vector3(cos(a) * r, 0.0, sin(a) * r))
	tube(key, pts, t * 0.5, 4)


# ======================================================================
# 远岸与石拱桥、柔和远山
# ======================================================================

func _far_park() -> void:
	# 远岸缓坡绿地与石砌驳岸
	bx("brick_grey", -18.0, 48.0, WY - 0.5, 0.35, -36.8, -35.8)
	bx("granite", -18.0, 48.0, 0.35, 0.5, -37.0, -35.7)
	bx("grass_far", -24.0, 56.0, -0.2, 0.45, -56.0, -36.5)
	_hills = Vista.backdrop(self, "park")
	_hills.night_wall = 0.8     # 天黑了塔亮着
	_hills.thick_k = 2.0
	# 湖中石拱桥（X = 11.5..18.5, Z = -20.5，映在湖面上）
	var brx := 14.5
	var brz := -20.5
	bx("granite", brx - 4.6, brx - 2.6, WY - 0.6, 0.35, brz - 1.25, brz + 1.25)
	bx("granite", brx + 2.6, brx + 4.6, WY - 0.6, 0.35, brz - 1.25, brz + 1.25)
	# 沿拱顶的切线铺桥面。两条引堤分别落在桥墩上，桥洞下留给水面。
	for side in [-1.0, 1.0]:
		var end_x: float = brx + side * 3.8
		bx("granite", end_x - 0.82, end_x + 0.82, WY - 0.4, 0.41, -36.5, brz - 1.0)
		bx("park_slab", end_x - 0.71, end_x + 0.71, 0.41, 0.46, -36.5, brz - 1.0)
	var last := Vector3(brx - 3.8, 0.28, brz)
	for i in range(1, 17):
		var u := i / 8.0 - 1.0
		var point := Vector3(brx + u * 3.8, 0.28 + (1.0 - u * u) * 1.36, brz)
		var span := point - last
		var mid := last.lerp(point, 0.5)
		var slope := Basis(Vector3.BACK, atan2(span.y, span.x))
		Kit.box_into(_tool("granite"), Vector3(span.length() + 0.025, 0.42, 2.4), Transform3D(slope, mid))
		for rail_z in [brz + 1.08, brz - 1.08]:
			var at := Vector3(mid.x, mid.y + 0.8, rail_z)
			Kit.box_into(_tool("granite"), Vector3(span.length() + 0.025, 0.11, 0.14), Transform3D(slope, at))
			bc("granite", Vector3(point.x, point.y + 0.54, rail_z), Vector3(0.11, 0.76, 0.11))
		last = point



# ======================================================================
# 树冠与灌木（柳树、樱花、银杏、槐树）
# ======================================================================

func _trees_and_hedges() -> void:
	_begin()
	# 近岸与门口：春樱、垂柳、银杏错落
	_tree(Vector3(4.8, 0.0, -5.2), 1.05, "cherry")
	_tree(Vector3(6.8, 0.0, -1.9), 1.1, "willow")
	_tree(Vector3(12.8, 0.0, -1.85), 1.02, "willow")
	_tree(Vector3(16.1, 0.0, -2.05), 1.15, "cherry")
	_tree(Vector3(24.0, 0.0, -5.6), 1.18, "ginkgo")
	_tree(Vector3(31.8, 0.0, -5.8), 1.12, "cherry")
	_tree(Vector3(34.6, 0.0, -4.4), 1.22, "park")
	# 远岸成排杨柳与樱杏林
	var fx := -8.0
	while fx < 46.0:
		var kinds := ["willow", "cherry", "ginkgo", "park"]
		var kd: String = kinds[int(absf(fx)) % kinds.size()]
		_tree(Vector3(fx, 0.35, _rng.randf_range(-38.5, -36.8)), _rng.randf_range(1.15, 1.55), kd)
		fx += _rng.randf_range(4.2, 6.4)
	# 矮灌木（冬青四季常青）
	_hedge(Vector3(-2.0, 0.32, -2.55), 3.6, 0.55)
	_hedge(Vector3(3.1, 0.32, -2.8), 1.2, 0.45)
	_hedge(Vector3(25.4, 0.32, -6.9), 2.8, 0.52)
	_hedge(Vector3(31.2, 0.32, -6.9), 3.2, 0.55)
	_commit(self)


# ======================================================================
# 公园高杆暖球灯
# ======================================================================

func _gate_lamps_and_props() -> void:
	_begin()
	var lamp_xs := [3.3, 6.2, 9.9, 13.7, 16.7, 24.4, 29.5, 32.8]
	for lx in lamp_xs:
		var lz := -1.52 if float(lx) < 17.5 else -2.35
		if absf(float(lx) - 3.3) < 0.2:
			lz = -2.2
		_park_lamp(Vector3(float(lx), 0.0, lz))
	_commit(self)


func _park_lamp(at: Vector3) -> void:
	cyl("iron_fence", at, 0.11, 0.07, 0.45, 8)
	cyl("iron_fence", at + Vector3(0, 0.45, 0), 0.055, 0.04, 2.75, 8)
	cyl("iron_fence", at + Vector3(0, 3.16, 0), 0.12, 0.06, 0.1, 8)
	var g := MeshInstance3D.new()
	g.mesh = Kit.ellipsoid(Vector3(0.18, 0.2, 0.18), 12, 10)
	g.material_override = _mat("bulb_park")
	g.position = at + Vector3(0, 3.4, 0)
	g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(g)
	_add_lamp(at + Vector3(0, 3.15, 0.2), Color(1.0, 0.82, 0.55), 8.5, 1.5, 0.0)


# ======================================================================
# 年代变化（早期木桩单杠 → 中年以后黄蓝健身器材与广场舞音箱）
# ======================================================================

func _era_props() -> void:
	# 早期（childhood..young）：木头单杠、老石棋台
	var old := Node3D.new()
	add_child(old)
	_begin()
	for px in [25.6, 27.1]:
		cyl("wood", Vector3(float(px), 0.0, -5.2), 0.065, 0.06, 2.15, 8)
	tube("metal", PackedVector3Array([Vector3(25.6, 2.02, -5.2), Vector3(27.1, 2.02, -5.2)]), 0.025, 6)
	# 低木桩平衡墩
	for k in 4:
		cyl("wood", Vector3(28.5 + k * 0.55, 0.0, -5.0), 0.11, 0.1, 0.35 + (k % 2) * 0.12, 8)
	_commit(old)
	_era_nodes.append([old, 0, 2])

	# 中年以后（middle..old）：黄蓝社区健身器材 + 广场舞拉杆音箱
	var neo := Node3D.new()
	add_child(neo)
	_begin()
	# 黄蓝双杆漫步机
	bx("fitness_b", 25.3, 25.44, 0.0, 1.25, -5.28, -5.14)
	bx("fitness_b", 26.8, 26.94, 0.0, 1.25, -5.28, -5.14)
	bx("fitness_y", 25.3, 26.94, 1.2, 1.32, -5.26, -5.16)
	for sx in [25.75, 26.45]:
		tube("fitness_y", PackedVector3Array([Vector3(float(sx), 1.2, -5.2), Vector3(float(sx), 0.25, -5.2)]), 0.028, 6)
		bx("fitness_b", float(sx) - 0.11, float(sx) + 0.11, 0.18, 0.25, -5.42, -5.0)
	# 黄色转腰器
	cyl("fitness_b", Vector3(28.6, 0.0, -5.15), 0.14, 0.08, 1.28, 10)
	cyl("fitness_y", Vector3(28.6, 0.18, -5.15), 0.36, 0.36, 0.06, 12)
	tube("fitness_y", PackedVector3Array([Vector3(28.6, 1.15, -5.15), Vector3(28.25, 1.15, -4.92)]), 0.024, 6)
	tube("fitness_y", PackedVector3Array([Vector3(28.6, 1.15, -5.15), Vector3(28.95, 1.15, -4.92)]), 0.024, 6)
	# 广场舞拉杆音箱（square_dance = 30.5 旁边）
	bx("sign_ink", 30.9, 31.34, 0.0, 0.64, -1.95, -1.62)
	cyl("metal", Vector3(31.12, 0.24, -1.61), 0.14, 0.14, 0.02, 12)
	bx("lantern", 30.96, 31.28, 0.54, 0.59, -1.62, -1.6)
	tube("metal", PackedVector3Array([Vector3(31.02, 0.64, -1.88), Vector3(31.02, 0.96, -1.88)]), 0.014, 4)
	tube("metal", PackedVector3Array([Vector3(31.22, 0.64, -1.88), Vector3(31.22, 0.96, -1.88)]), 0.014, 4)
	tube("metal", PackedVector3Array([Vector3(31.02, 0.96, -1.88), Vector3(31.22, 0.96, -1.88)]), 0.016, 4)
	_commit(neo)
	_era_nodes.append([neo, 3, 4])


# ======================================================================
# 湖面与小木船
# ======================================================================

func _lake_water() -> void:
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = WATER
	_water_mat.set_shader_parameter("deep", Color("#174d59"))
	_water_mat.set_shader_parameter("murk", Color("#2a7073"))
	_water_mat.set_shader_parameter("bank_col", Color("#223b2f"))
	_water_mat.set_shader_parameter("far_z", LAKE_FAR)
	_water_mat.set_shader_parameter("refl", 0.80)
	var pm := PlaneMesh.new()
	pm.size = Vector2(76.0, 38.0)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = _water_mat
	mi.position = Vector3(16.0, WY, (LAKE_Z0 + LAKE_FAR) * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.name = "lake_water"
	add_child(mi)


func _boats_build() -> void:
	var specs := [[10.8, -4.4, 0.14], [17.8, -11.8, -0.35]]
	var idx := 0
	for sp in specs:
		var holder := Node3D.new()
		holder.position = Vector3(float(sp[0]), WY + 0.04, float(sp[1]))
		holder.rotation.y = float(sp[2])
		add_child(holder)
		_begin()
		# 船身（船底、两舷、座板、木桨）
		bx("boat_wood", -0.95, 0.95, 0.0, 0.08, -0.44, 0.44)
		bx("boat_wood", -1.02, 1.02, 0.06, 0.34, 0.4, 0.48)
		bx("boat_wood", -1.02, 1.02, 0.06, 0.34, -0.48, -0.4)
		bc("boat_wood", Vector3(-1.08, 0.22, 0.0), Vector3(0.45, 0.3, 0.62), 0.0, 0.0)
		bc("boat_wood", Vector3(1.08, 0.22, 0.0), Vector3(0.45, 0.3, 0.62), 0.0, 0.0)
		bx("bench_wood", -0.35, -0.15, 0.2, 0.25, -0.42, 0.42)
		bx("bench_wood", 0.25, 0.45, 0.2, 0.25, -0.42, 0.42)
		bx("pav_red", -1.04, 1.04, 0.32, 0.37, 0.41, 0.49)
		bx("pav_red", -1.04, 1.04, 0.32, 0.37, -0.49, -0.41)
		tube("wood_light", PackedVector3Array([Vector3(-0.7, 0.34, 0.34), Vector3(0.45, 0.24, 0.12)]), 0.022, 5)
		_commit(holder, false)
		_boats.append([holder, WY + 0.04, float(idx) * 2.1])
		_season_nodes.append([holder, ["spring", "summer", "autumn"]])
		idx += 1


# ======================================================================
# 四季景物（春花坛与风筝、夏荷花、秋落叶与菊花）
# ======================================================================

func _season_props() -> void:
	# 春天：天上飘着两只沙燕（放风筝的 kite_old = 25.8）
	sand_kite(Vector3(25.6, 4.7, -7.8), 0, Vector3(25.0, 0.86, -1.0))
	sand_kite(Vector3(29.0, 5.4, -11.2), 1, Vector3(31.0, 0.2, -4.0))

	# 夏天：湖岸片片荷叶与粉白荷花
	var lotus := Node3D.new()
	add_child(lotus)
	_begin()
	var patches := [[7.6, -3.2], [8.5, -3.9], [14.2, -3.4], [15.4, -4.1], [16.8, -3.3]]
	for pt in patches:
		for k in 5:
			var lx := float(pt[0]) + _rng.randf_range(-0.65, 0.65)
			var lz := float(pt[1]) + _rng.randf_range(-0.55, 0.55)
			cyl("flower_dot", Vector3(lx, WY + 0.015, lz), 0.24, 0.26, 0.015, 10, Color("#3f7b44"))
			if k < 2:
				cyl("flower_dot", Vector3(lx + 0.05, WY + 0.04, lz), 0.09, 0.03, 0.11, 8, Color("#f7b2c4"))
	_commit(lotus, false)
	_season_nodes.append([lotus, ["summer"]])

	# 前景花丛（春夏秋三季点色）
	var fl := Node3D.new()
	add_child(fl)
	_begin()
	var fx := -2.0
	while fx < 34.0:
		var fc: String = ["bloom_pink", "bloom_gold", "bloom_white", "bloom_violet"][_rng.randi() % 4]
		for k in 3:
			var p := Vector3(fx + _rng.randf_range(-0.4, 0.4), -0.02, _rng.randf_range(2.25, 3.15))
			prop(fc, p, _rng.randf_range(-0.5, 0.5), _rng.randf_range(0.9, 1.35))
		fx += _rng.randf_range(0.9, 1.8)
	_commit(fl, false)
	_season_nodes.append([fl, ["spring", "summer", "autumn"]])


# ======================================================================
# 四季与每帧更新
# ======================================================================

func air(st: Node) -> void:
	_hills.air(st)


func set_season(season: String) -> void:
	super.set_season(season)
	_hills.set_season(season)
	if season == "autumn":     # 满山的红叶太跳，压过了跟前的人：收成赭的，红的只留几片
		for k: Array in [["leaf_a", "#a88443"], ["leaf_b", "#c09c4e"], ["leaf_c", "#76703f"], ["bloom", "#b45a34"]]:
			_hills.land(k[0], Color(str(k[1])))
		_hills.land("bloom_k", 0.30)
	for f in _foliage:
		var mat: ShaderMaterial = f[1]
		var kind: String = str(f[2])
		if kind == "cherry":
			if season == "spring":
				mat.set_shader_parameter("leaf", Color("#e89ab2"))
				mat.set_shader_parameter("leaf2", Color("#ffd8e4"))
			elif season == "summer":
				mat.set_shader_parameter("leaf", Color("#467d3c"))
				mat.set_shader_parameter("leaf2", Color("#79aa4f"))
			elif season == "autumn":
				mat.set_shader_parameter("leaf", Color("#c76335"))
				mat.set_shader_parameter("leaf2", Color("#eb9a4a"))
		elif kind == "ginkgo":
			if season == "autumn":
				mat.set_shader_parameter("leaf", Color("#dca526"))
				mat.set_shader_parameter("leaf2", Color("#f8da58"))
			elif season == "spring":
				mat.set_shader_parameter("leaf", Color("#8ab04b"))
				mat.set_shader_parameter("leaf2", Color("#bfd96f"))
	for s in _season_nodes:
		(s[0] as Node3D).visible = (s[1] as Array).has(season)
	var g := {"spring": "#628f4e", "summer": "#467a3e", "autumn": "#9b8444", "winter": "#85806c"}
	(_mat("grass") as ShaderMaterial).set_shader_parameter("col_a", Color(str(g.get(season, "#5d8a4b"))))


func tick(delta: float, cam_x: float) -> void:
	super.tick(delta, cam_x)
	_t += delta
	# 兼容渲染器单物体最多吃 8 盏灯：再按距离只留最近 8 盏
	var near: Array = []
	for l in lamps:
		if float(l[1]) > 0.0:
			near.append(l)
	if near.size() > MAX_LAMPS:
		near.sort_custom(func(a: Array, b: Array) -> bool:
			return absf((a[0] as Node3D).position.x - cam_x) < absf((b[0] as Node3D).position.x - cam_x))
		for i in range(MAX_LAMPS, near.size()):
			near[i][1] = 0.0
	# 小木船随湖水轻轻起伏摇晃
	for b in _boats:
		var node: Node3D = b[0]
		var base_y: float = float(b[1])
		var ph: float = float(b[2])
		node.position.y = base_y + sin(_t * 1.45 + ph) * 0.032
		node.rotation.z = sin(_t * 1.1 + ph) * 0.035
		node.rotation.x = cos(_t * 0.9 + ph) * 0.018
	# 同步湖水天色（空安全：无 stage 或无 sky 时不报错）
	if stage != null and _water_mat != null and stage.sky != null:
		var sk: ShaderMaterial = stage.sky
		Sky3D.pour(_water_mat, sk)
