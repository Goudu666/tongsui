extends "res://scripts/world3d/set3d.gd"
## 外地（content/maps/away.yaml，宽 40 米）的实时 3D：一座和河畔里反着画的陌生现代城。
## 严格对齐 away.yaml 的区域、出口、点位横坐标（100 世界像素 = 1 米，人走线 Z = 0，地面 Y = 0）：
##   - station (0..6.3)：现代长途车站钢构雨棚（to_home 2.0）、车次灯牌、驾校报名亭（away_drive 4.5）
##   - campus (6.3..16.0)：现代高大宿舍楼（夜间格子窗逐格亮起）、篮球场与球架（away_field 8.2）、
##     校门拱廊（away_gate 10.4）、社团宣传栏（away_club 12.5）、自习长椅与方顶灯柱（away_desk 14.7）
##   - market (16.0..25.7)：霓虹夜市一条街（to_rental 20.8、market_stall 21.5、market_bench 24.2）——
##     悬空暖色串灯、彩色摊棚、认不全的现代灯牌、缓缓升起的油烟白气
##   - worksite (25.7..34.0)：玻璃幕墙写字楼（整齐发光格子窗、away_work 29.9）、门厅雨棚、地铁柱
##   - post (34.0..40.0)：简洁邮局立面 + 暖灯照亮的经典绿色大信筒（post_box 36.8，全城最暖的一点）
## 没有任何河面；新楼、冷灰铺装、盲道、陌生霓虹，与老街红砖海河形成鲜明反差。

const W := 40.0
const Glow := preload("res://scripts/world3d/glow3d.gd")
const MAX_LAMPS := 8    ## 兼容渲染器单物体最多吃 8 盏灯

var _beacons: Array = []        ## [MeshInstance3D, 相位]（高楼顶与塔吊尖微弱红点）
var _neon_mats: Array = []      ## [ShaderMaterial, 基准强度, 相位]
var _season_nodes: Array = []   ## [Node3D, 适用季节数组]
var _cur_season := "spring"
var _train: Node3D
var _train_win_mats: Array = [] ## [StandardMaterial3D]（车厢暖窗，仅自发光无点光源）
var _train_head_mat: StandardMaterial3D
var _train_tail_mat: StandardMaterial3D
var _crane_pivot: Node3D
var _petals: Array = []         ## [MeshInstance3D, 基准位置, 相位, 下落速度, 水平风速]
var _ginkgos: Array = []        ## [MeshInstance3D, 基准位置, 相位, 下落速度, 水平风速]
var _fireflies: Array = []      ## [MeshInstance3D, 基准位置, 相位, 漂移幅度]
var _firefly_mats: Array = []   ## [StandardMaterial3D]（共用萤火虫材质）
var _winter_light_mats: Array = [] ## [StandardMaterial3D]（冬季串灯交替微闪）
var _traffic: Array = []        ## [Node3D, 每秒几米（正的往右）, 隔多远重一遍]：高架上的车流
var _avenue: Array = []         ## [Node3D, 每秒几米（正的朝镜头）, 隔多远重一遍]：大马路上的车流
var _screens: Array = []        ## 楼上大屏的两层颜色，轮着亮
var _t := 0.0


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 20261220
	look = p_look
	# 镜头放低、挪近：人还是一样大，后头的楼看上去高出一大截（stage3d.gd 认这个）
	eye = {"lift": -0.45, "dist": -1.1}
	_materials()
	_begin()
	_ground()
	_station(0.0, 6.3)
	_campus(6.3, 16.0)
	_market(16.0, 25.7)
	_worksite(25.7, 34.0)
	_post(34.0, 40.0)
	_skyline()
	_expressway()
	_trees_and_planters()
	_street_lamps()
	_props()
	_commit(self)
	_era_layers()
	_viaduct_and_train()
	_cars()
	_city_glow()
	_tower_crane()
	_market_steam()
	_season_props()
	set_look(look)
	_props_in(["winter"], [["snow_heap", Vector3(12.6, 0, -0.95), 0.0, 0.8], ["snow_bank", Vector3(33.0, 0, -0.95), 0.0, 0.85]])
	set_season(season)


## Blender 做的街上小件（set3d.prop）
func _props() -> void:
	prop("suitcase_old", Vector3(4.2, 0, -1.0), 0.2)
	prop("suitcase_tan", Vector3(4.95, 0, -1.15), -0.15, 0.85)
	prop("trash_bins", Vector3(6.5, 0, -1.3))
	prop("bicycle", Vector3(13.0, 0, -1.0), 0.05)
	prop("bicycle", Vector3(13.8, 0, -1.2), -0.05)
	prop("crates", Vector3(18.05, 0, -1.9))
	prop("scooter", Vector3(20.7, 0, -1.6), 2.6)
	prop("vending", Vector3(26.95, 0, -1.9))
	prop("trash_bins", Vector3(25.5, 0, -1.3))
	prop("boxes", Vector3(33.4, 0, -1.2))
	prop("hand_truck", Vector3(34.35, 0, -1.15), -0.35)
	prop("trike", Vector3(36.6, 0, -1.1))
	# 会动的小东西（critters3d.gd）
	sparrows(Vector3(11.2, 0.0, 0.5), 4)
	sparrows(Vector3(32.0, 0.0, 0.5), 4)


func _materials() -> void:
	extra_mats = {
		"mod_tile": [2, "#c6cad0", "#959ca6", Vector2(0.6, 0.6), 0.78, 0.75, 0.22, 0.08, 0.0],
		"mod_tile_dark": [2, "#626a74", "#444b54", Vector2(0.45, 0.45), 0.72, 0.8, 0.28, 0.1, 0.0],
		"wet_tile": [2, "#515862", "#3a4048", Vector2(0.4, 0.4), 0.28, 0.6, 0.35, 0.12, 0.0],
		"tactile": [0, "#d4b043", "#000000", Vector2.ONE, 0.68, 0.4, 0.1, 0.0, 0.0],
		"court_blue": [6, "#3a698c", "#000000", Vector2.ONE, 0.86, 0.35, 0.1, 0.05, 0.0],
		"court_red": [6, "#9e4d42", "#000000", Vector2.ONE, 0.86, 0.35, 0.1, 0.05, 0.0],
		"steel_pale": [0, "#c8cfd8", "#000000", Vector2.ONE, 0.32, 0.1, 0.0, 0.0, 0.68],
		"steel_dark": [0, "#2c3440", "#000000", Vector2.ONE, 0.38, 0.1, 0.0, 0.0, 0.62],
		"dorm_wall": [6, "#dfd8cb", "#000000", Vector2.ONE, 0.88, 0.4, 0.22, 0.07, 0.0],
		"dorm_band": [6, "#6f8194", "#000000", Vector2.ONE, 0.84, 0.3, 0.2, 0.05, 0.0],
		"dorm_glass": [8, "#263140", "#000000", Vector2(0.95, 1.3), 0.08, 0.0, 0.0, 0.0, 0.0],
		"office_wall": [6, "#4f6275", "#000000", Vector2.ONE, 0.42, 0.2, 0.1, 0.04, 0.35],
		"office_glass": [8, "#22384e", "#000000", Vector2(1.0, 1.85), 0.06, 0.0, 0.0, 0.0, 0.0],
		"far_tower_a": [6, "#7a8899", "#000000", Vector2.ONE, 0.9, 0.2, 0.15, 0.06, 0.0],
		"far_tower_b": [6, "#5c6a7a", "#000000", Vector2.ONE, 0.92, 0.2, 0.15, 0.06, 0.0],
		# 远近三层楼：近的深、远的淡
		"city_near": [8, "#2f4a66", "#000000", Vector2(1.0, 1.7), 0.06, 0.0, 0.0, 0.0, 0.0],
		"city_near_rib": [0, "#7d8ea4", "#000000", Vector2.ONE, 0.8, 0.1, 0.0, 0.0, 0.0],
		"city_mid": [8, "#4a6c8c", "#000000", Vector2(1.3, 2.2), 0.06, 0.0, 0.0, 0.0, 0.0],
		"city_mid_rib": [0, "#93a6bb", "#000000", Vector2.ONE, 0.8, 0.1, 0.0, 0.0, 0.0],
		"city_far": [8, "#7c9ab6", "#000000", Vector2(2.0, 3.4), 0.06, 0.0, 0.0, 0.0, 0.0],
		"city_far_rib": [0, "#b3c4d4", "#000000", Vector2.ONE, 0.8, 0.1, 0.0, 0.0, 0.0],
		"clock": [0, "#f6ead0", "#000000", Vector2.ONE, 0.6, 0.0, 0.0, 0.0, 0.0],
		"campus_brick": [1, "#9a5648", "#c0ab98", Vector2(0.24, 0.065), 0.88, 0.8, 0.3, 0.12, 0.0],
		"roller": [5, "#9aa3ad", "#000000", Vector2(0.09, 0.09), 0.6, 0.6, 0.35, 0.05, 0.2],
		"lobby_wall": [0, "#e9e1d2", "#000000", Vector2.ONE, 0.6, 0.0, 0.0, 0.0, 0.0],
		"tarp": [0, "#ffffff", "#000000", Vector2.ONE, 0.92, 0.35, 0.25, 0.08, 0.0],
		"poster": [0, "#ffffff", "#000000", Vector2.ONE, 0.65, 0.0, 0.0, 0.0, 0.0],
		"bus_blue": [0, "#2f6aa6", "#000000", Vector2.ONE, 0.34, 0.0, 0.0, 0.0, 0.28],
		"post_wall": [6, "#ece6d6", "#000000", Vector2.ONE, 0.85, 0.3, 0.18, 0.06, 0.0],
		"post_green": [0, "#1d6f49", "#000000", Vector2.ONE, 0.36, 0.0, 0.0, 0.0, 0.22],
		"post_win": [0, "#ffd896", "#000000", Vector2.ONE, 0.15, 0.0, 0.0, 0.0, 0.0],
		"brass": [0, "#d4a84a", "#000000", Vector2.ONE, 0.32, 0.1, 0.0, 0.0, 0.78],
		"bench_wood": [10, "#9d6c45", "#6d482a", Vector2(0.08, 1.0), 0.68, 0.7, 0.15, 0.1, 0.0],
		"bulb_warm": [0, "#fff0c8", "#000000", Vector2.ONE, 0.3, 0.0, 0.0, 0.0, 0.0],
		"neon_cyan": [0, "#7bf0ff", "#000000", Vector2.ONE, 0.25, 0.0, 0.0, 0.0, 0.0],
		"neon_pink": [0, "#ff7aa8", "#000000", Vector2.ONE, 0.25, 0.0, 0.0, 0.0, 0.0],
		"neon_amber": [0, "#ffc266", "#000000", Vector2.ONE, 0.25, 0.0, 0.0, 0.0, 0.0],
		"neon_mint": [0, "#6ef0b8", "#000000", Vector2.ONE, 0.25, 0.0, 0.0, 0.0, 0.0],
		"flower_dot": [0, "#ffffff", "#000000", Vector2.ONE, 0.75, 0.0, 0.0, 0.0, 0.0],
		"beacon_red": [0, "#ff4a44", "#000000", Vector2.ONE, 0.3, 0.0, 0.0, 0.0, 0.0],
	}
	extra_glow = {
		"bulb_warm": [4.6, "#ffd08a"],
		"neon_cyan": [3.2, "#45e6ff"],
		"neon_pink": [3.0, "#ff5c93"],
		"neon_amber": [3.4, "#ffaf45"],
		"neon_mint": [2.8, "#45e6a4"],
		"post_win": [2.1, "#ffca78"],
		"clock": [0.9, "#ffd890"],
		"lobby_wall": [0.42, "#c98a54"],
		"beacon_red": [3.8, "#ff3b30"],
	}
	# 宿舍暖光逐格亮，写字楼整齐冷白微暖灯带
	var dg: ShaderMaterial = _mat("dorm_glass")
	dg.set_shader_parameter("lit_chance", 0.56)
	dg.set_shader_parameter("lit_col", Color("#ffd598"))
	var og: ShaderMaterial = _mat("office_glass")
	og.set_shader_parameter("lit_chance", 0.72)
	og.set_shader_parameter("lit_col", Color("#d2e8ff"))
	for c: Array in [["city_near", 0.46, "#ffd9a0"], ["city_mid", 0.5, "#e6dcc4"], ["city_far", 0.42, "#bcd4ee"]]:
		(_mat(c[0]) as ShaderMaterial).set_shader_parameter("lit_chance", c[1])
		(_mat(c[0]) as ShaderMaterial).set_shader_parameter("lit_col", Color(str(c[2])))
	for k: String in ["neon_cyan", "neon_pink", "neon_amber"]:
		var nm: ShaderMaterial = _mat(k)
		_neon_mats.append([nm, float(extra_glow[k][0]), float(_neon_mats.size()) * 1.7])


# ======================================================================
# 地面：现代水泥方砖人行道、黄色盲道、柏油宽大道（无河）
# ======================================================================

func _ground() -> void:
	bx("mod_tile", -12.0, 52.0, -0.25, 0.0, -14.0, 1.55)
	bx("mod_tile_dark", -12.0, 52.0, -0.25, 0.005, 1.32, 1.55)
	# 黄色盲道（现代外地大城细节）
	bx("tactile", -8.0, 48.0, 0.0, 0.009, 0.92, 1.16)
	bx("curb", -12.0, 52.0, -0.22, 0.06, 1.55, 1.82)
	bx("asphalt", -12.0, 52.0, -0.32, -0.14, 1.82, 26.0)
	bx("asphalt", -60.0, 100.0, -0.4, -0.06, -110.0, -14.0)
	# 现代白虚线与前景防撞短柱
	var lx := -8.0
	while lx < 48.0:
		bx("paint", lx, lx + 1.8, -0.14, -0.132, 4.6, 4.74)
		lx += 4.0
	var bx_p := 1.0
	while bx_p < 39.2:
		if absf(bx_p - 2.0) > 1.0 and absf(bx_p - 10.4) > 1.5 and absf(bx_p - 20.8) > 1.4 and absf(bx_p - 29.9) > 1.8:
			cyl("steel_pale", Vector3(bx_p, 0.0, 1.66), 0.045, 0.045, 0.62, 8)
			cyl("neon_amber", Vector3(bx_p, 0.56, 1.66), 0.048, 0.048, 0.04, 8)
		bx_p += 3.8


# ======================================================================
# 车站（0.0..6.3）：现代长途客运雨棚、车次灯牌、驾校报名亭
# ======================================================================

func _station(x0: float, x1: float) -> void:
	# 车站雨棚下防雨雪登记（敞着前脸）
	open_dry.append(_dry_lo.size())
	_dry(Vector3(x0 + 0.15, -0.05, -4.15), Vector3(x0 + 4.05, 3.65, -0.35))
	# 候车厅背墙与大块玻璃
	bx("mod_tile_dark", x0 - 4.0, x1 - 0.1, -0.1, 0.008, -4.2, -0.35)
	bx("steel_dark", x0 - 3.6, x0 + 0.3, 0.0, 3.95, -5.0, -4.15)
	bx("steel_dark", x0 + 0.3, x0 + 3.9, 2.9, 3.95, -4.3, -4.15)
	bx("steel_dark", x0 + 3.7, x0 + 3.9, 0.0, 2.9, -4.3, -4.15)
	# 候车厅后墙是一面玻璃，看得见停车场上那辆大巴
	bx("vitrine", x0 + 0.3, x0 + 3.7, 0.0, 2.9, -4.2, -4.18)
	for k in 5:
		bx("steel_dark", x0 + 0.28 + k * 0.85, x0 + 0.33 + k * 0.85, 0.0, 2.9, -4.24, -4.14)
	bx("steel_dark", x0 + 0.3, x0 + 3.7, 0.92, 0.97, -4.24, -4.14)
	bx("concrete", x0 - 4.0, 6.2, -0.1, 0.0, -14.0, -4.2)
	prop("coach_bus", Vector3(1.5, 0.0, -7.0))
	for k in 4:  # 停车位的白线
		bx("poster", -2.4 + k * 2.6, -2.3 + k * 2.6, 0.0, 0.006, -9.0, -4.6, Color("#e9e6de"))
	# 现代钢构悬挑雨棚
	for px: float in [0.45, 2.05, 3.65]:
		cyl("steel_pale", Vector3(px, 0.0, -0.62), 0.075, 0.07, 3.35, 10)
		cyl("steel_pale", Vector3(px, 0.0, -3.65), 0.09, 0.085, 3.6, 10)
	bc("steel_pale", Vector3(2.05, 3.55, -2.1), Vector3(4.1, 0.16, 3.95), 0.0, deg_to_rad(-3.5))
	bx("steel_dark", 0.0, 4.1, 3.42, 3.62, -0.26, -0.14)
	# 发光车次灯牌（to_home = 2.0）
	bx("sign_ink", 0.85, 3.2, 2.9, 3.38, -0.3, -0.22)
	bx("neon_cyan", 0.88, 3.17, 3.34, 3.38, -0.23, -0.2)
	_label("长途客运  ← 返程", Vector3(2.02, 3.14, -0.2), 0.0052, Color("#dff8ff"))
	# 候车玻璃护栏与车次立牌
	bx("sign_ink", 0.75, 1.55, 0.85, 2.05, -2.6, -2.52)
	bx("neon_amber", 0.81, 1.49, 1.82, 1.98, -2.52, -2.5)
	_label("发车时刻", Vector3(1.15, 1.9, -2.49), 0.0032, Color("#20242c"))
	for i in 5:
		bx("paper", 0.84, 1.46, 1.02 + i * 0.14, 1.09 + i * 0.14, -2.52, -2.5)
	_modern_bench(Vector3(2.75, 0.0, -1.65))
	# 驾校报名亭（away_drive = 4.5）
	bx("steel_pale", 4.12, 5.68, 0.0, 2.45, -2.8, -2.72)
	for wx: float in [4.12, 5.6]:
		bx("steel_pale", wx, wx + 0.08, 0.0, 2.45, -2.75, -1.25)
	bx("bus_blue", 4.12, 5.68, 0.0, 0.92, -1.3, -1.2)
	bx("steel_pale", 4.08, 5.72, 0.92, 0.97, -1.42, -1.1)
	bx("vitrine", 4.2, 5.6, 0.97, 2.38, -1.25, -1.24)
	# 亭子里：几块路牌的挂图、一只台扇、一摞报名表
	bx("poster", 4.3, 5.5, 1.1, 2.2, -2.72, -2.7, Color("#f4efe0"))
	for k in 6:
		var c := Vector3(4.5 + (k % 3) * 0.4, 1.92 - (k / 3) * 0.46, -2.69)
		_ring_b("poster" if k % 2 else "sign_red", c, 0.12, 0.022, Basis())
		bx("bus_blue" if k % 2 else "sign_ink", c.x - 0.05, c.x + 0.05, c.y - 0.018, c.y + 0.018, -2.69, -2.68)
	bx("poster", 4.4, 4.72, 0.97, 1.03, -1.42, -1.2, Color("#f7f2e4"))
	bx("sign_red", 5.1, 5.3, 0.97, 1.1, -1.38, -1.26)
	bx("bus_blue", 4.04, 5.76, 2.38, 2.76, -2.82, -1.16)
	_label("驾校报名", Vector3(4.9, 2.57, -1.15), 0.0046, Color("#f2f7ff"))
	# 路边小橘红锥桶
	cyl("poster", Vector3(4.02, 0.0, -0.78), 0.13, 0.03, 0.42, 8, Color("#ef6a35"))
	_add_lamp(Vector3(2.0, 3.25, -1.6), Color(0.78, 0.84, 0.98), 6.6, 1.55, 0.18)
	_add_lamp(Vector3(4.85, 2.35, -1.1), Color(0.76, 0.92, 1.0), 5.0, 1.2)


# ======================================================================
# 学校（6.3..16.0）：高大宿舍楼（逐格亮窗）、篮球场、现代校门、社团栏、自习长椅
# ======================================================================

func _campus(x0: float, x1: float) -> void:
	# 校园地面略抬清爽浅石砖
	bx("mod_tile", x0, x1, -0.1, 0.006, -12.0, -0.4)
	# 两翼的宿舍楼让到两边，当中一条直道通到图书馆：从校门里头望进去是有深处的
	_dorm(1.8, 6.9, -13.0, 3)
	_dorm(13.9, 18.9, -13.0, 3)
	_library(10.4, -12.4)
	bx("mod_tile_dark", 9.2, 11.6, 0.006, 0.012, -12.2, -2.2)
	for hz: float in [-4.4, -7.0]:
		for hx: float in [8.75, 12.05]:
			_hedge(Vector3(hx, 0.05, hz), 0.9, 0.5)
	# 球场篮球架（away_field = 8.2）
	bx("court_blue", 6.55, 9.15, 0.008, 0.016, -4.6, -1.05)
	bx("court_red", 7.15, 8.55, 0.012, 0.02, -4.1, -1.55)
	bx("paint", 6.58, 9.12, 0.018, 0.022, -1.1, -1.06)
	bx("paint", 6.58, 6.62, 0.018, 0.022, -4.55, -1.06)
	bx("paint", 9.08, 9.12, 0.018, 0.022, -4.55, -1.06)
	# 篮球柱 + 透明篮板 + 橙框
	cyl("steel_dark", Vector3(7.9, 0.0, -4.2), 0.075, 0.068, 3.35, 8)
	bx("steel_dark", 7.84, 7.96, 3.05, 3.16, -4.2, -3.55)
	bx("shopglass", 7.15, 8.65, 2.75, 3.68, -3.58, -3.52)
	bx("paint", 7.15, 8.65, 2.75, 2.8, -3.53, -3.5)
	bx("paint", 7.15, 8.65, 3.63, 3.68, -3.53, -3.5)
	bx("paint", 7.68, 8.12, 2.95, 3.3, -3.53, -3.5)
	_ring_b("poster", Vector3(7.9, 2.92, -3.28), 0.22, 0.018, Basis(Vector3.RIGHT, PI * 0.5))
	# 现代校门拱廊（away_gate = 10.4）
	for sx: float in [9.25, 11.55]:
		bx("dorm_wall", sx - 0.34, sx + 0.34, 0.0, 4.35, -2.15, -1.55)
		bx("steel_dark", sx - 0.38, sx + 0.38, 0.0, 0.38, -2.19, -1.51)
	bx("steel_pale", 8.85, 11.95, 4.15, 4.65, -2.28, -1.42)
	bx("dorm_band", 9.0, 11.8, 4.24, 4.56, -1.42, -1.36)
	_label("新南大学", Vector3(10.4, 4.4, -1.34), 0.0062, Color("#eef6ff"))
	bx("neon_amber", 9.15, 11.65, 4.1, 4.15, -1.52, -1.48)
	# 门卫玻璃小屋
	bx("steel_dark", 11.92, 12.15, 0.0, 2.25, -2.35, -1.65)
	# 社团宣传栏（away_club = 12.5）
	for sx: float in [12.05, 13.45]:
		cyl("steel_dark", Vector3(sx, 0.0, -1.78), 0.04, 0.04, 2.18, 6)
	bx("steel_pale", 11.98, 13.52, 0.88, 2.08, -1.85, -1.71)
	bx("paper", 12.06, 13.44, 0.96, 2.0, -1.71, -1.68)
	var poster_cols := [Color("#6eb8e8"), Color("#f08a92"), Color("#f2c96b"), Color("#78c9a5"), Color("#b398e6")]
	for i in 5:
		var px: float = 12.14 + float(i % 3) * 0.42
		var py: float = 1.48 if i < 3 else 1.04
		bx("poster", px, px + 0.34, py, py + 0.42, -1.68, -1.66, poster_cols[i])
	bx("neon_cyan", 12.04, 13.46, 2.02, 2.07, -1.69, -1.66)
	# 校外低矮铁栏延续
	bx("dorm_band", 13.65, 15.85, 0.0, 0.45, -2.02, -1.8)
	var fx := 13.8
	while fx < 15.8:
		bx("steel_dark", fx, fx + 0.025, 0.45, 1.55, -1.92, -1.89)
		fx += 0.22
	# 自习长椅与方顶灯柱（away_desk = 14.7）
	_modern_bench(Vector3(14.7, 0.0, -1.15))
	bx("steel_dark", 15.42, 15.54, 0.0, 2.9, -1.35, -1.23)
	bx("bulb_warm", 15.36, 15.6, 2.75, 2.92, -1.41, -1.17)
	bx("steel_dark", 15.32, 15.64, 2.92, 2.98, -1.45, -1.13)
	# 长椅旁小摞课本
	bx("poster", 14.18, 14.42, 0.46, 0.54, -1.24, -1.04, Color("#4a7ab0"))
	bx("poster", 14.2, 14.4, 0.54, 0.6, -1.22, -1.06, Color("#e8d9be"))
	_add_lamp(Vector3(8.2, 3.6, -1.8), Color(0.95, 0.96, 1.0), 6.5, 1.25)
	_add_lamp(Vector3(10.4, 4.0, -1.3), Color(1.0, 0.88, 0.7), 6.5, 1.35)
	_add_lamp(Vector3(12.75, 2.3, -1.45), Color(0.84, 0.95, 1.0), 4.5, 1.05)
	_add_lamp(Vector3(15.48, 2.7, -1.1), Color(1.0, 0.86, 0.62), 6.0, 1.4)


# ======================================================================
# 夜市（16.0..25.7）：霓虹灯牌、彩色摊棚、悬空串灯、油烟白气、长凳
# ======================================================================

func _market(x0: float, x1: float) -> void:
	# 夜市摊棚防雨雪登记（敞着前脸）
	open_dry.append(_dry_lo.size())
	_dry(Vector3(x0 + 0.15, -0.05, -2.95), Vector3(x1 - 0.15, 3.0, -0.35))
	# 微潮深色夜市区地砖
	bx("wet_tile", x0, x1, -0.08, 0.008, -4.6, -0.50)
	bx("steel_dark", x0, x1, -0.08, 0.012, -0.50, -0.40)     # 一溜排水的铁篦子：走道从这头到那头是一种砖，不在当中断成一明一暗两块
	# 摊子后头只有一溜一层的小门脸，矮矮的一条；城在它们后头直着拔上去
	for seg: Array in [[16.0, 20.0], [21.6, 25.7]]:
		bx("far_tower_b", float(seg[0]), float(seg[1]), 0.0, 3.0, -7.4, -4.4)
		bx("steel_dark", float(seg[0]) - 0.05, float(seg[1]) + 0.05, 3.0, 3.12, -7.45, -4.3)
		for k in 3:
			var tx := float(seg[0]) + 0.6 + k * 1.35
			cyl("steel_pale", Vector3(tx, 3.12, -5.6), 0.26, 0.26, 0.5, 10)
	# 巷口门额（to_rental = 20.8）
	bx("steel_dark", 20.05, 21.55, 2.75, 3.18, -3.5, -3.32)
	bx("neon_pink", 20.1, 21.5, 2.72, 2.76, -3.34, -3.3)
	_label("↑ 住处巷口", Vector3(20.8, 2.97, -3.3), 0.0044, Color("#ffe6ef"))
	# 巷子深处一点微弱暖灯影（从 z=-4.6 起，避免和夜市 wet_tile 同高重叠闪面）
	bx("mod_tile_dark", 20.0, 21.6, -0.08, 0.008, -11.0, -4.6)
	# 彩色夜市摊棚（避开 20.0..21.6 的巷口）
	_stall_canopy(16.2, 18.1, Color("#e05e56"))
	_stall_canopy(18.15, 20.0, Color("#3a9ab2"))
	_stall_canopy(21.6, 23.5, Color("#e6a23c"))
	_stall_canopy(23.55, 25.45, Color("#49a882"))
	# 四辆摊车，一家一个样；棚子前沿底下挂灯箱招牌
	for c: Array in [[17.15, "cart_skewers", "烤 串", "neon_amber"], [19.05, "cart_fruit", "切水果", "neon_mint"], [22.55, "cart_noodles", "炒粉 炒面", "neon_amber"], [24.5, "cart_tea", "奶 茶", "neon_pink"]]:
		var cx := float(c[0])
		prop(str(c[1]), Vector3(cx, 0.0, -1.65))
		bx("steel_dark", cx - 0.62, cx + 0.62, 1.86, 2.2, -0.66, -0.58)
		bx(str(c[3]), cx - 0.58, cx + 0.58, 1.9, 2.16, -0.58, -0.57)
		_label(str(c[2]), Vector3(cx, 2.03, -0.565), 0.0052, Color("#2a1c20"))
	prop("gas_bottle", Vector3(23.5, 0.0, -1.95))
	for sx: float in [21.9, 22.7, 18.75, 19.35]:  # 塑料矮凳，坐面 0.37 米（contacts3d.gd 按这个坐人）
		prop("stool", Vector3(sx, 0.0, -0.83), 0.0, 0.822)
	_shop_backs()
	# 认不全的现代竖向霓虹灯牌（几何抽象块 + 陌生单字感，呼应「招牌认不全」）
	_neon_sign(Vector3(16.6, 4.1, -4.25), Vector3(0.62, 1.9, 0.14), "neon_cyan", "南\n港", Color("#a8f4ff"))
	_neon_sign(Vector3(18.5, 3.75, -4.25), Vector3(0.56, 1.2, 0.14), "neon_pink", "夜\n宵", Color("#ffb4cc"))
	_neon_sign(Vector3(23.9, 3.75, -4.25), Vector3(0.56, 1.2, 0.14), "neon_mint", "卤\n坊", Color("#b8ffdc"))
	_neon_sign(Vector3(25.2, 4.2, -4.25), Vector3(0.66, 2.1, 0.14), "neon_amber", "新\n亭", Color("#ffdf9e"))
	# 悬空暖色串灯（两道轻弧电线挂满灯泡）
	for z_line: float in [-0.78, -2.05]:
		var a := Vector3(16.1, 3.65 if z_line > -1.2 else 3.85, z_line)
		var b := Vector3(25.5, 3.65 if z_line > -1.2 else 3.85, z_line)
		_wire(a, b, 0.38)
		for i in 11:
			var u: float = (float(i) + 0.5) / 11.0
			var p := a.lerp(b, u)
			p.y -= 0.38 * 4.0 * u * (1.0 - u) + 0.06
			cyl("bulb_warm", p, 0.055, 0.045, 0.08, 8)
	# 夜市尽头歇脚长凳（market_bench = 24.2）
	_modern_bench(Vector3(24.2, 0.0, -1.12))
	_add_lamp(Vector3(18.0, 2.9, -1.35), Color(1.0, 0.72, 0.44), 6.2, 1.45, 0.15)
	_add_lamp(Vector3(20.8, 2.75, -2.6), Color(1.0, 0.56, 0.74), 5.5, 1.15)
	_add_lamp(Vector3(22.1, 2.75, -1.2), Color(1.0, 0.76, 0.46), 6.5, 1.65, 0.2)
	_add_lamp(Vector3(24.4, 2.85, -1.25), Color(0.7, 0.96, 0.9), 5.8, 1.2)


## 摊子后头那两栋楼的底层：拉下来的卷帘门、还亮着的小门脸、墙上的外机和小广告
func _shop_backs() -> void:
	var z := -4.4
	for seg: Array in [[16.15, "shut"], [17.45, "open"], [18.75, "shut"], [21.75, "open"], [23.05, "shut"], [24.35, "open"]]:
		var x := float(seg[0])
		bx("steel_dark", x, x + 1.2, 0.0, 2.75, z, z + 0.05)
		if seg[1] == "shut":
			bx("roller", x + 0.06, x + 1.14, 0.0, 2.3, z + 0.05, z + 0.08)
			for k in 3:
				bx("poster", x + 0.2 + k * 0.28, x + 0.4 + k * 0.28, 0.9 + 0.16 * (k % 2), 1.18 + 0.16 * (k % 2), z + 0.085, z + 0.09, [Color("#f1e6c4"), Color("#f3b8b0"), Color("#cfe3e8")][k])
		else:
			bx("post_win", x + 0.08, x + 1.12, 0.5, 2.3, z + 0.05, z + 0.06)
			bx("bench_wood", x + 0.06, x + 1.14, 0.0, 0.5, z + 0.05, z + 0.1)
			for sh in 3:
				bx("steel_dark", x + 0.08, x + 1.12, 0.92 + sh * 0.42, 0.95 + sh * 0.42, z + 0.06, z + 0.16)
				for b in 7:
					var h := _deco.randf_range(0.14, 0.26)
					bx("poster", x + 0.13 + b * 0.14, x + 0.22 + b * 0.14, 0.95 + sh * 0.42, 0.95 + sh * 0.42 + h, z + 0.07, z + 0.14, [Color("#c94c48"), Color("#3a8a7c"), Color("#e0a52a"), Color("#4c6fa0"), Color("#efe6d2")][(b + sh * 2) % 5])
		bx("poster", x + 0.04, x + 1.16, 2.36, 2.7, z + 0.05, z + 0.08, [Color("#3a6f86"), Color("#b8483e"), Color("#4a7a55")][int(x) % 3])
	prop("aircon_out", Vector3(20.0, 2.9, z + 0.02), 0.0, 0.9)
	prop("aircon_out", Vector3(23.2, 2.9, z + 0.02), 0.0, 0.9)


func _stall_canopy(x0: float, x1: float, col: Color) -> void:
	for sx: float in [x0 + 0.06, x1 - 0.06]:
		cyl("steel_dark", Vector3(sx, 0.0, -0.58), 0.028, 0.028, 2.38, 6)
		cyl("steel_dark", Vector3(sx, 0.0, -2.7), 0.028, 0.028, 2.72, 6)
	bc("tarp", Vector3((x0 + x1) * 0.5, 2.58, -1.64), Vector3(x1 - x0, 0.05, 2.35), 0.0, deg_to_rad(9.0), col)
	bx("tarp", x0, x1, 2.24, 2.42, -0.52, -0.49, col.darkened(0.18))


func _neon_sign(at: Vector3, size: Vector3, glow_key: String, txt: String, col: Color) -> void:
	# 黑底的牌子，一圈细灯管，字自己亮
	bx("steel_dark", at.x - size.x * 0.5, at.x + size.x * 0.5, at.y - size.y * 0.5, at.y + size.y * 0.5, at.z - size.z * 0.5, at.z + size.z * 0.5)
	var z := at.z + size.z * 0.5
	for e: float in [-0.44, 0.44]:
		bx(glow_key, at.x + size.x * e - 0.016, at.x + size.x * e + 0.016, at.y - size.y * 0.46, at.y + size.y * 0.46, z, z + 0.03)
		bx(glow_key, at.x - size.x * 0.44, at.x + size.x * 0.44, at.y + size.y * 0.46 * signf(e) - 0.016, at.y + size.y * 0.46 * signf(e) + 0.016, z, z + 0.03)
	cyl("steel_dark", Vector3(at.x, at.y - size.y * 0.5 - 0.6, at.z), 0.04, 0.04, 0.6, 6)
	_label(txt, Vector3(at.x, at.y, z + 0.035), 0.0072, col)


# ======================================================================
# 上班的地方（25.7..34.0）：玻璃幕墙写字楼（一排一样的窗）、门厅雨棚、地铁柱
# ======================================================================

func _worksite(x0: float, x1: float) -> void:
	# 写字楼门厅雨棚下防雨雪登记
	open_dry.append(_dry_lo.size())
	_dry(Vector3(27.4, -0.05, -3.65), Vector3(32.4, 3.35, -0.45))
	bx("mod_tile", x0, x1, -0.08, 0.008, -10.0, -0.35)
	# 底下一层大堂，上头是退到后头去的一栋塔：站在门口，楼在背后直着上去
	var ox0 := 26.25
	var ox1 := 33.55
	var oz := -3.6
	bx("office_wall", ox0, ox1, 3.2, 3.95, oz - 6.6, oz)
	bx("office_wall", ox0, ox0 + 0.45, 0.0, 3.2, oz - 6.6, oz)
	bx("office_wall", ox1 - 0.45, ox1, 0.0, 3.2, oz - 6.6, oz)
	bx("steel_dark", ox0 - 0.06, ox1 + 0.06, 3.95, 4.08, oz - 6.65, oz + 0.1)
	_lobby(ox0 + 0.45, ox1 - 0.45, oz)
	_tower(27.5, 32.3, 34.0, -8.6, "city_mid", 0.8, "neon_cyan")
	# 门厅玻璃大门与悬挑雨棚（away_work = 29.9）
	bx("steel_dark", 27.4, 32.4, 3.16, 3.38, oz, -0.45)
	bx("shopglass", 27.55, 32.25, 3.12, 3.16, oz, -0.52)
	for sx: float in [27.85, 31.95]:
		cyl("steel_pale", Vector3(sx, 0.0, -0.78), 0.075, 0.075, 3.16, 10)
	_label("12  写字楼", Vector3(29.9, 3.27, -0.42), 0.0046, Color("#eaf3ff"))
	# 地铁口指示立柱
	bx("steel_dark", 26.05, 26.48, 0.0, 3.25, -1.68, -1.25)
	bx("neon_cyan", 26.08, 26.45, 2.55, 2.75, -1.25, -1.22)
	_label("M", Vector3(26.26, 2.65, -1.2), 0.0048, Color("#0f2230"))
	_add_lamp(Vector3(29.9, 3.05, -1.4), Color(1.0, 0.86, 0.64), 7.5, 1.45, 0.16)   # 雨棚的灯跟着大堂走暖的，外头那片夜色才显得蓝


# ======================================================================
# 邮局（34.0..40.0）：整座外地城最暖的一点——暖灯照亮的经典绿色大信筒
# ======================================================================

## 写字楼的大堂：隔着玻璃看得见里头——前台、公司名牌的墙、电梯、刷卡的闸机、两盆绿植
func _lobby(x0: float, x1: float, z: float) -> void:
	_dry(Vector3(x0, -0.05, z - 3.2), Vector3(x1, 3.2, z))
	bx("mod_tile", x0, x1, -0.02, 0.02, z - 3.2, z)
	bx("lobby_wall", x0, x1, 0.0, 3.2, z - 3.3, z - 3.2)
	bx("bench_wood", 28.7, 31.1, 0.0, 2.7, z - 3.2, z - 3.12)
	for k in 8:  # 名牌：一行行小铜条
		bx("brass", 29.0 + (k % 2) * 0.95, 29.0 + (k % 2) * 0.95 + (0.62 if k % 3 else 0.78), 1.6 + (k / 2) * 0.22, 1.67 + (k / 2) * 0.22, z - 3.12, z - 3.1)
	# 前台
	bx("lobby_wall", 29.0, 30.8, 0.0, 1.02, z - 2.5, z - 2.0)
	bx("steel_dark", 28.92, 30.88, 1.02, 1.08, z - 2.56, z - 1.94)
	bx("bulb_warm", 29.05, 30.75, 0.1, 0.14, z - 2.0, z - 1.98)
	bx("steel_dark", 29.3, 29.75, 1.12, 1.42, z - 2.3, z - 2.27)
	prop("flowers_table", Vector3(28.45, 0.0, z - 2.7), 0.0, 0.9)
	prop("monstera", Vector3(27.2, 0.0, z - 1.3), 0.0, 1.15)
	prop("monstera", Vector3(32.6, 0.0, z - 1.3), 0.5, 1.15)
	# 电梯两扇
	for ex: float in [27.1, 31.6]:
		bx("steel_pale", ex, ex + 1.1, 0.0, 2.25, z - 3.2, z - 3.13)
		bx("steel_dark", ex + 0.54, ex + 0.56, 0.0, 2.2, z - 3.13, z - 3.12)
		bx("neon_amber", ex + 0.42, ex + 0.68, 2.34, 2.44, z - 3.18, z - 3.12)
	# 闸机
	for k in 4:
		var gx := 28.6 + k * 0.85
		bx("steel_pale", gx, gx + 0.2, 0.0, 0.95, z - 1.35, z - 0.6)
		bx("neon_mint", gx + 0.05, gx + 0.15, 0.95, 0.965, z - 0.85, z - 0.68)
	# 玻璃和框
	bx("vitrine", x0, x1, 0.0, 3.16, z - 0.02, z)
	for k in 5:
		var fx := x0 + (x1 - x0) * k / 4.0
		bx("steel_dark", fx - 0.03, fx + 0.03, 0.0, 3.2, z - 0.03, z + 0.05)
	bx("steel_dark", x0, x1, 2.5, 2.56, z - 0.03, z + 0.05)
	_shop_light(Vector3(29.9, 2.8, z - 1.6), 1.0)


func _post(x0: float, x1: float) -> void:
	bx("mod_tile", x0, x1 + 6.0, -0.08, 0.008, -10.0, -0.35)
	# 简洁奶油绿邮局立面
	bx("post_wall", 34.4, 41.2, 2.75, 3.5, -7.8, -3.45)
	bx("post_green", 34.3, 41.3, 3.5, 3.62, -7.9, -3.0)
	wall("post_wall", 34.4, 41.2, 0.0, 3.5, -3.2, 0.25, [Rect2(34.95, 0.85, 1.6, 1.8), Rect2(37.85, 0.85, 1.6, 1.8)])
	# 屋里：柜台、包裹架、墙上的地图
	_dry(Vector3(34.4, -0.05, -6.2), Vector3(41.2, 2.75, -3.2))
	bx("post_win", 34.4, 41.2, 0.0, 2.75, -6.2, -6.1)
	bx("bench_wood", 34.4, 41.2, -0.02, 0.01, -6.1, -3.45)
	bx("post_green", 34.6, 41.0, 0.0, 1.02, -4.9, -4.5)
	bx("bench_wood", 34.5, 41.1, 1.02, 1.08, -5.0, -4.42)
	prop("parcel_shelf", Vector3(35.75, 0.0, -5.75))
	prop("parcel_shelf", Vector3(38.65, 0.0, -5.75), 0.0, 1.02)
	for sx: float in [35.1, 38.1, 39.1]:
		bx("sign_ink", sx, sx + 0.24, 1.08, 1.3, -4.7, -4.62)
	bx("post_green", 34.3, 41.3, 2.84, 3.36, -3.22, -3.02)
	bx("post_green", 34.3, 41.3, 0.0, 0.52, -3.22, -3.08)
	_label("邮 政  POST", Vector3(37.4, 3.1, -2.99), 0.0052, Color("#f7f4e8"))
	# 暖黄玻璃窗与门
	for wx: float in [34.95, 37.85]:
		bx("vitrine", wx, wx + 1.6, 0.85, 2.65, -3.3, -3.29)
		for f: Array in [[0.0, 0.05, 0.0, 1.8], [0.775, 0.825, 0.0, 1.8], [1.55, 1.6, 0.0, 1.8], [0.0, 1.6, 1.28, 1.32], [0.0, 1.6, 1.75, 1.8]]:
			bx("post_green", wx + f[0], wx + f[1], 0.85 + f[2], 0.85 + f[3], -3.3, -3.2)
	bx("post_green", 36.85, 37.55, 0.0, 2.38, -3.22, -3.1)
	bx("steel_pale", 34.9, 36.6, 0.8, 0.86, -3.2, -3.12)
	bx("steel_pale", 37.8, 39.5, 0.8, 0.86, -3.2, -3.12)
	# 经典绿色大信筒（post_box = 36.8）——全城最暖的落脚点
	var bx_x := 36.8
	var bx_z := -0.95
	cyl("concrete", Vector3(bx_x, 0.0, bx_z), 0.34, 0.32, 0.14, 14)
	cyl("post_green", Vector3(bx_x, 0.14, bx_z), 0.27, 0.27, 1.18, 16)
	cyl("post_green", Vector3(bx_x, 1.32, bx_z), 0.3, 0.28, 0.12, 16)
	cyl("post_green", Vector3(bx_x, 1.44, bx_z), 0.28, 0.12, 0.14, 16)
	# 投信口遮沿与黄铜铭牌
	bx("steel_dark", bx_x - 0.17, bx_x + 0.17, 1.04, 1.13, bx_z + 0.23, bx_z + 0.32)
	bx("sign_ink", bx_x - 0.14, bx_x + 0.14, 1.05, 1.09, bx_z + 0.26, bx_z + 0.33)
	bx("brass", bx_x - 0.1, bx_x + 0.1, 0.72, 0.86, bx_z + 0.25, bx_z + 0.29)
	# 紧贴信筒的暖金老式灯柱
	cyl("steel_dark", Vector3(36.15, 0.0, -1.15), 0.05, 0.04, 3.05, 8)
	tube("steel_dark", PackedVector3Array([Vector3(36.15, 3.05, -1.15), Vector3(36.35, 3.25, -1.08), Vector3(36.75, 3.18, -0.95)]), 0.025, 6)
	cyl("bulb_warm", Vector3(36.75, 2.98, -0.95), 0.13, 0.09, 0.18, 12)
	bx("steel_dark", 36.6, 36.9, 3.16, 3.22, -1.1, -0.8)
	# 邮局旁小长椅
	_modern_bench(Vector3(38.45, 0.0, -1.18))
	_add_lamp(Vector3(36.78, 2.8, -0.72), Color(0.98, 0.72, 0.44), 6.4, 1.8, 0.25)
	_add_lamp(Vector3(38.7, 2.4, -1.6), Color(0.86, 0.60, 0.36), 3.6, 1.0, 0.18)


func _modern_bench(at: Vector3) -> void:
	for sx: float in [-0.62, 0.62]:
		bx("steel_dark", at.x + sx - 0.03, at.x + sx + 0.03, 0.0, 0.43, at.z - 0.22, at.z + 0.22)
		bx("steel_dark", at.x + sx - 0.025, at.x + sx + 0.025, 0.43, 0.78, at.z - 0.24, at.z - 0.18)
	for i in 3:
		bx("bench_wood", at.x - 0.72, at.x + 0.72, 0.43, 0.47, at.z - 0.16 + float(i) * 0.125, at.z - 0.07 + float(i) * 0.125)
	bx("bench_wood", at.x - 0.72, at.x + 0.72, 0.62, 0.74, at.z - 0.21, at.z - 0.17)


# ======================================================================
# 远景城市天际线（新楼密集，没有河）
# ======================================================================

## 一栋楼：玻璃的身子、竖着的棱、顶上收一圈。近的深、远的淡（颜色见 city_*）
func _tower(x0: float, x1: float, h: float, z: float, key: String, fin: float, crown := "") -> void:
	var d := minf(x1 - x0, 8.0)
	bx(key, x0, x1, 0.0, h, z - d, z)
	var n := maxi(2, roundi((x1 - x0) / fin))
	for i in n + 1:
		var fx := lerpf(x0, x1, float(i) / n)
		bx(key + "_rib", fx - 0.05 * fin, fx + 0.05 * fin, 0.0, h + 0.4, z, z + 0.16 * fin)
	var y := 3.4 * fin
	while y < h:
		bx(key + "_rib", x0, x1, y - 0.05 * fin, y + 0.06 * fin, z, z + 0.08 * fin)
		y += 3.4 * fin
	bx(key + "_rib", x0 - 0.1, x1 + 0.1, h, h + 0.6 * fin, z - d - 0.1, z + 0.2 * fin)
	if crown != "":
		bx(crown, x0, x1, h - 0.5 * fin, h - 0.25 * fin, z + 0.18 * fin, z + 0.24 * fin)


func _beacon(at: Vector3, r: float) -> void:
	var b := MeshInstance3D.new()
	b.mesh = Kit.ellipsoid(Vector3.ONE * r, 8, 6)
	b.material_override = _mat("beacon_red")
	b.position = at
	add_child(b)
	_beacons.append([b, _rng.randf() * TAU])


## 城：三层。近的一层矮、一栋一栋隔得开，中间漏出后头；第二层是正经的高楼；最远的几栋顶到画面上头去。
## 夜市的巷口正对着一条大马路（x 20.8），两边的楼往当中收，一直收到看不见
func _skyline() -> void:
	# 近：六七层的居民楼、办公楼
	for b: Array in [[-14.0, -7.0, 9.0], [-4.5, 0.5, 12.5], [2.6, 6.6, 7.5], [13.4, 17.2, 11.0], [24.6, 27.2, 13.5], [33.6, 37.0, 9.5], [39.2, 44.6, 13.0], [47.0, 54.0, 10.0]]:
		_tower(b[0], b[1], b[2], -31.0, "city_near", 1.0)
	# 中：两行夹着大马路往远处去
	for k in 4:
		var z := -40.0 - k * 13.0
		var h := 17.0 + 6.0 * float((k * 3) % 4)
		_tower(12.6 - k * 0.5, 18.0 - k * 0.1, h, z, "city_mid", 1.3, ["neon_cyan", "", "neon_amber", ""][k])
		_tower(23.6 + k * 0.1, 29.4 + k * 0.6, h + 5.0 - 3.0 * k, z - 4.0, "city_mid", 1.3, ["", "neon_pink", "", "neon_cyan"][k])
	for b: Array in [[-24.0, -15.0, 20.0, ""], [-10.0, -3.0, 27.0, "neon_amber"], [1.0, 6.4, 19.0, ""], [33.0, 39.0, 24.0, ""], [43.5, 50.0, 30.0, "neon_cyan"], [56.0, 64.0, 21.0, ""]]:
		_tower(b[0], b[1], b[2], -52.0, "city_mid", 1.3, b[3])
	# 远：两栋一样的，和一栋最高的，尖上一根针
	_tower(-6.0, 1.0, 42.0, -92.0, "city_far", 2.0, "neon_cyan")
	_tower(4.0, 11.0, 42.0, -92.0, "city_far", 2.0, "neon_cyan")
	_beacon(Vector3(-2.5, 43.6, -91.0), 0.4)
	_beacon(Vector3(7.5, 43.6, -91.0), 0.4)
	for k in 4:   # 一节比一节细
		_tower(36.0 + k * 1.1, 47.0 - k * 1.1, 26.0 + k * 9.0, -94.0 - k * 1.0, "city_far", 2.0, "neon_amber" if k % 2 else "")
	cyl("city_far_rib", Vector3(41.5, 53.0, -98.0), 0.7, 0.1, 14.0, 8)
	_beacon(Vector3(41.5, 60.0, -96.0), 0.45)
	_tower(58.0, 68.0, 36.0, -92.0, "city_far", 2.0)
	_tower(-34.0, -20.0, 30.0, -92.0, "city_far", 2.0)


## 横过半空的高架快速路：整张图从左到右一道，车一直不断
func _expressway() -> void:
	const Y := 7.3
	bx("concrete", -40.0, 80.0, Y - 0.55, Y, -18.6, -15.4)
	bx("mod_tile", -40.0, 80.0, Y, Y + 0.42, -15.5, -15.36)
	bx("steel_pale", -40.0, 80.0, Y + 0.56, Y + 0.6, -15.45, -15.41)
	var px := -34.0
	while px < 80.0:
		bx("concrete", px - 0.5, px + 0.5, -0.1, Y - 1.1, -17.6, -16.4)
		bx("concrete", px - 1.5, px + 1.5, Y - 1.1, Y - 0.5, -18.3, -15.7)
		px += 12.4
	px = -36.0
	while px < 80.0:   # 高架上的灯杆
		cyl("steel_dark", Vector3(px, Y + 0.4, -15.42), 0.05, 0.035, 2.6, 6)
		bx("steel_dark", px - 0.03, px + 0.9, Y + 2.96, Y + 3.0, -15.45, -15.39)
		bx("bulb_warm", px + 0.45, px + 0.9, Y + 2.92, Y + 2.96, -15.47, -15.37)
		px += 7.75


func _dorm(x0: float, x1: float, z: float, floors: int) -> void:
	var fh := 2.65
	var top := floors * fh
	bx("dorm_wall", x0, x1, 0.0, top, z - 5.0, z)
	for f in floors:
		var fy := f * fh
		bx("dorm_band", x0 - 0.04, x1 + 0.04, fy, fy + 0.24, z, z + 0.14)
		var n := int((x1 - x0 - 0.3) / 1.25)
		var a := (x0 + x1 - n * 1.25) * 0.5 + 0.2
		for i in n:
			var wx := a + i * 1.25
			bx("dorm_glass", wx, wx + 0.86, fy + 0.62, fy + 1.98, z, z + 0.05, Color(_rng.randf(), _rng.randf(), _rng.randf()))
			bx("steel_pale", wx - 0.03, wx + 0.89, fy + 0.56, fy + 0.62, z, z + 0.09)
	bx("steel_dark", x0 - 0.08, x1 + 0.08, top, top + 0.4, z - 5.05, z + 0.12)


## 图书馆：正对校门。三级台阶、六根柱子、当中一座钟楼，窗里的灯一直亮到半夜
func _library(cx: float, z: float) -> void:
	for k in 3:
		bx("dorm_wall", cx - 3.2 + k * 0.12, cx + 3.2 - k * 0.12, 0.0, 0.16 * (k + 1), z, z + 1.7 - k * 0.3)
	bx("campus_brick", cx - 3.3, cx + 3.3, 0.0, 5.0, z - 4.0, z)
	for i in 5:
		var wx := cx - 2.72 + i * 1.18
		bx("post_win", wx, wx + 0.72, 0.9, 3.9, z, z + 0.04)
		bx("campus_brick", wx + 0.33, wx + 0.39, 0.9, 3.9, z + 0.04, z + 0.07)
		bx("campus_brick", wx, wx + 0.72, 2.3, 2.38, z + 0.04, z + 0.07)
	for i in 6:
		cyl("dorm_wall", Vector3(cx - 2.95 + i * 1.18, 0.48, z + 0.8), 0.15, 0.13, 3.7, 12)
	bx("dorm_wall", cx - 3.4, cx + 3.4, 4.15, 4.7, z - 0.1, z + 1.1)
	bx("dorm_wall", cx - 3.4, cx + 3.4, 5.0, 5.2, z - 4.1, z + 0.1)
	bx("campus_brick", cx - 0.95, cx + 0.95, 4.7, 7.6, z - 1.6, z + 0.3)
	bx("dorm_wall", cx - 1.08, cx + 1.08, 7.6, 7.85, z - 1.75, z + 0.43)
	bx("campus_brick", cx - 0.7, cx + 0.7, 7.85, 8.6, z - 1.4, z + 0.05)
	var face := Transform3D(Basis(), Vector3(cx, 6.35, z + 0.3))
	for d: Array in [[0.76, 0.05, "dorm_wall"], [0.64, 0.09, "clock"]]:
		var mi := MeshInstance3D.new()
		mi.mesh = Kit.ellipsoid(Vector3(d[0], d[0], d[1]), 28, 10)
		mi.material_override = _mat(d[2])
		mi.position = face.origin
		add_child(mi)
	bc("steel_dark", face.origin + Vector3(0.0, 0.2, 0.11), Vector3(0.06, 0.44, 0.02))
	bc("steel_dark", face.origin + Vector3(0.13, 0.0, 0.11), Vector3(0.3, 0.06, 0.02))


## 高架上、大马路上的车：搭一段、隔一段重一遍，挪着走就是一条不断的车流
func _cars() -> void:
	var paint := [Color("#d8dde2"), Color("#30363f"), Color("#a83a34"), Color("#3a628e"), Color("#d6a43a"), Color("#eceae4")]
	for way: Array in [[-16.1, 7.5, 24.0], [-17.7, -9.0, 27.0]]:
		var n := Node3D.new()
		add_child(n)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var g := Glow.new()
		var face := signf(way[1])
		for lap in 6:
			for c: Array in [[0.0, 1.0], [5.2, 1.0], [8.9, 1.5], [14.0, 1.0], [19.4, 1.15]]:
				var x: float = -48.0 + lap * float(way[2]) + float(c[0])
				var tall: float = c[1]
				st.set_color(paint[int(c[0] * 1.7 + (3 if face > 0 else 0)) % 6])
				Kit.box_into(st, Vector3(1.9 * tall, 0.42 * tall, 0.8), Transform3D(Basis(), Vector3(x, 7.62, way[0])))
				Kit.box_into(st, Vector3(1.1 * tall, 0.36 * tall, 0.7), Transform3D(Basis(), Vector3(x - 0.1 * face, 7.62 + 0.38 * tall, way[0])))
				var front := x + face * 0.95 * tall
				g.soft(Vector3(front + 0.1 * face, 7.86, way[0] + 0.5), 0.55, Color(1.0, 0.92, 0.72), 0.9)
				g.soft(Vector3(x - face * 0.95 * tall, 7.86, way[0] + 0.5), 0.34, Color(1.0, 0.22, 0.14), 0.9)
		st.generate_normals()
		var m := StandardMaterial3D.new()
		m.vertex_color_use_as_albedo = true
		m.vertex_color_is_srgb = true
		m.roughness = 0.6
		_add_mesh(n, st.commit(), m, Vector3.ZERO)
		n.add_child(g.mesh())
		_traffic.append([n, way[1], way[2]])
	# 巷口望出去那条大马路：过来的一溜白灯，过去的一溜红灯
	for way: Array in [[19.4, 6.0, Color(1.0, 0.90, 0.66)], [22.2, -7.0, Color(1.0, 0.20, 0.12)]]:
		var n := Node3D.new()
		add_child(n)
		var g := Glow.new()
		for k in 11:
			for lane in 2:
				var at := Vector3(float(way[0]) + (lane - 0.5) * 1.5, 0.75, -26.0 - k * 8.0 - lane * 3.4)
				for e: float in [-0.42, 0.42]:
					g.soft(at + Vector3(e, 0, 0), 0.42, way[2], 1.0)
		n.add_child(g.mesh())
		_avenue.append([n, way[1], 8.0])


## 夜里这座城的光：摊子的颜色铺在潮地上，信筒边上一小团暖的，楼上一块大屏，远处的灯虚成一个个圆
func _city_glow() -> void:
	var g := Glow.new()
	for c: Array in [[17.15, Color(1.0, 0.58, 0.24)], [19.05, Color(0.30, 0.86, 0.62)], [22.55, Color(1.0, 0.62, 0.26)], [24.5, Color(1.0, 0.36, 0.56)]]:
		g.pool(Vector3(c[0], 0.013, 0), 0.8, -0.5, 1.28, c[1], 0.50)
		g.soft(Vector3(c[0], 2.03, -0.5), 1.0, c[1], 0.28)
	for i in 11:
		var u := (i + 0.5) / 11.0
		g.soft(Vector3(lerpf(16.1, 25.5, u), 3.65 - 0.38 * 4.0 * u * (1.0 - u) - 0.03, -0.74), 0.34, Color(1.0, 0.78, 0.44), 0.55)
	for sgn: Array in [[16.6, 4.1, Color(0.2, 0.75, 0.9)], [18.5, 3.75, Color(1.0, 0.3, 0.5)], [23.9, 3.75, Color(0.25, 0.85, 0.6)], [25.2, 4.2, Color(1.0, 0.65, 0.25)]]:
		g.soft(Vector3(sgn[0], sgn[1], -4.1), 1.3, sgn[2], 0.30)
	# 邮局：全城最暖的一点
	g.soft(Vector3(36.75, 2.98, -0.8), 1.0, Color(1.0, 0.66, 0.36), 0.36)
	g.pool(Vector3(36.8, 0.013, 0), 1.3, -0.7, 1.28, Color(1.0, 0.64, 0.28), 0.5)
	# 大堂、校门
	g.pool(Vector3(29.9, 0.013, 0), 2.4, -3.4, 1.28, Color(1.0, 0.76, 0.46), 0.40)
	g.pool(Vector3(10.4, 0.014, 0), 1.3, -10.5, 1.28, Color(1.0, 0.70, 0.38), 0.42)
	g.soft(Vector3(10.4, 6.35, -11.9), 2.2, Color(1.0, 0.72, 0.38), 0.4)
	g.pool(Vector3(2.0, 0.013, 0), 1.9, -3.6, 1.28, Color(0.55, 0.80, 1.0), 0.34)
	# 大马路两边的路灯，一对一对往远处收
	for k in 9:
		for x: float in [17.9, 23.7]:
			g.soft(Vector3(x, 5.2, -24.0 - k * 9.0), 0.7 + 0.05 * k, Color(1.0, 0.70, 0.36), 0.8)
	# 高架上那一溜灯
	var px := -36.0
	while px < 80.0:
		g.soft(Vector3(px + 0.68, 10.2, -15.3), 0.9, Color(1.0, 0.70, 0.36), 0.6)
		px += 7.75
	# 远处的灯火虚成圆
	for i in 70:
		var z := _deco.randf_range(-66.0, -26.0)
		g.disc(Vector3(_deco.randf_range(-22.0, 62.0), _deco.randf_range(0.6, 5.5), z), _deco.randf_range(0.18, 0.5), [Color(1.0, 0.68, 0.34), Color(1.0, 0.42, 0.30), Color(0.46, 0.78, 1.0), Color(1.0, 0.86, 0.6)][i % 4], _deco.randf_range(0.25, 0.6))
	add_child(g.mesh())
	# 大堂和邮局里头白天也开着灯：门脸在阴里，屋里是亮的
	var d := Glow.new()
	d.panel(26.75, 33.05, 0.05, 3.1, -6.7, Color(1.0, 0.72, 0.42), 0.5)
	d.panel(26.75, 33.05, 0.0, 3.1, -4.1, Color(1.0, 0.76, 0.50), 0.16)
	d.panel(34.6, 41.0, 0.1, 2.7, -5.9, Color(1.0, 0.66, 0.34), 0.42)
	d.panel(34.95, 39.45, 0.85, 2.65, -3.5, Color(1.0, 0.70, 0.40), 0.14)
	add_child(d.mesh(0.8))
	# 楼上的大屏：两层颜色轮着亮
	for c: Array in [[Color(0.16, 0.62, 0.95), Color(0.75, 0.25, 0.72)], [Color(1.0, 0.45, 0.30), Color(0.95, 0.72, 0.30)]]:
		var s := Glow.new()
		for at: Array in [[24.9, 26.9, 6.4, 11.4, -30.7], [39.7, 44.1, 7.6, 11.6, -30.7], [-3.9, -0.1, 7.6, 11.4, -30.7]]:
			for k in 4:
				var y0: float = lerpf(at[2], at[3], k / 4.0)
				var y1: float = lerpf(at[2], at[3], (k + 1) / 4.0)
				s.panel(at[0], at[1], y0, y1, at[4], (c[0] as Color).lerp(c[1], k / 3.0), 0.9)
		var mi := s.mesh(0.25)
		add_child(mi)
		_screens.append(mi.material_override)


# ======================================================================
# 年代变化（早年楼略矮、无空调外机；后来高楼与霓虹灯带加密）
# ======================================================================

func _era_layers() -> void:
	# 早期简洁楼顶横牌（0..1）
	var early := Node3D.new()
	add_child(early)
	_begin()
	bx("mod_tile_dark", 27.6, 32.2, 34.0, 35.2, -10.0, -8.8)
	_commit(early, false)
	_era_nodes.append([early, 0, 1])

	# 成年以后新增的摩天楼顶与宿舍空调外机（2..4）
	var modern := Node3D.new()
	add_child(modern)
	_begin()
	# 后来又起来的两栋，比原先的都高
	_tower(8.6, 13.0, 34.0, -66.0, "city_mid", 1.3, "neon_cyan")
	_tower(30.2, 34.6, 31.0, -44.0, "city_mid", 1.3, "neon_amber")
	# 宿舍楼外机逐层加密
	for f in 3:
		var fy: float = float(f) * 2.65 + 0.3
		for ax: float in [3.2, 5.7, 15.3, 17.8]:
			bx("metal_white", ax, ax + 0.45, fy, fy + 0.32, -13.0, -12.78)
	_commit(modern, false)
	_era_nodes.append([modern, 2, 4])


# ======================================================================
# 树木、花箱与夜市油烟白气
# ======================================================================

func _trees_and_planters() -> void:
	for tx: float in [6.1, 15.95, 40.4]:
		_tree(Vector3(tx, 0.0, -1.65), _rng.randf_range(0.62, 0.74), "cherry" if absf(tx - 16.0) < 0.01 else "tree")
	for hx: float in [6.3, 13.7, 33.4, 39.0]:
		_hedge(Vector3(hx, 0.32, -1.2), 1.15, 0.36)


func _market_steam() -> void:
	vapor(Vector3(22.05, 1.15, -1.6), 1.0, 1.7, Color(0.96, 0.95, 0.92), 0.8, 0.42)
	vapor(Vector3(17.25, 1.15, -1.6), 0.7, 1.3, Color(0.96, 0.95, 0.92), 0.7, 0.36)


func _street_lamps() -> void:
	for lx: float in [3.2, 13.6, 25.9, 33.9]:
		_street_lamp(Vector3(lx, 0.0, -0.42))  # 退到人身后，别挡在镜头前


func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _viaduct_and_train() -> void:
	# 新海诚式高架桥与 4 节银蓝通勤电车（Z = -24.0，轨面 Y = 5.90，桥墩稳扎地面，无点光源）
	const VZ := -24.0
	const VY := 5.90
	var via_root := Node3D.new()
	add_child(via_root)

	var concrete_mat := Kit.mat(Color("#a4a8b0"), 0.88)
	var parapet_mat := Kit.mat(Color("#c0c6ce"), 0.82)
	var steel_mat := Kit.mat(Color("#485260"), 0.55, 0.45)

	# 连续高架梁体与双侧隔音护栏
	_add_mesh(via_root, Kit.box(Vector3(92.0, 0.54, 2.05)), concrete_mat, Vector3(20.0, VY - 0.27, VZ))
	_add_mesh(via_root, Kit.box(Vector3(92.0, 0.48, 0.16)), parapet_mat, Vector3(20.0, VY + 0.24, VZ + 0.94))
	_add_mesh(via_root, Kit.box(Vector3(92.0, 0.48, 0.16)), parapet_mat, Vector3(20.0, VY + 0.24, VZ - 0.94))
	_add_mesh(via_root, Kit.box(Vector3(92.0, 0.06, 0.08)), steel_mat, Vector3(20.0, VY + 2.15, VZ))

	# 稳稳落在地面以下的桥墩与接触网立柱
	for px: float in [-20.0, -9.0, 2.0, 13.0, 24.0, 35.0, 46.0, 57.0]:
		_add_mesh(via_root, Kit.box(Vector3(1.10, VY - 0.24, 1.38)), concrete_mat, Vector3(px, (VY - 0.84) * 0.5, VZ))
		_add_mesh(via_root, Kit.box(Vector3(1.45, 0.34, 1.72)), parapet_mat, Vector3(px, VY - 0.70, VZ))
		_add_mesh(via_root, Kit.box(Vector3(0.11, 2.38, 0.11)), steel_mat, Vector3(px, VY + 1.19, VZ - 0.90))
		_add_mesh(via_root, Kit.box(Vector3(0.10, 0.08, 1.10)), steel_mat, Vector3(px, VY + 2.22, VZ - 0.40))

	# 4 节流线型银蓝通勤电车（每 20 秒从西向东缓缓滑过天际线）
	_train = Node3D.new()
	_train.position = Vector3(6.0, VY, VZ)
	add_child(_train)

	var body_mat := Kit.mat(Color("#dce6f2"), 0.30, 0.25)
	var stripe_blue := Kit.mat(Color("#327cd6"), 0.32, 0.15)
	var stripe_sky := Kit.mat(Color("#72ccf7"), 0.28, 0.10)
	var roof_mat := Kit.mat(Color("#667688"), 0.52, 0.22)
	var bogie_mat := Kit.mat(Color("#2a323c"), 0.65, 0.35)
	var cab_glass := Kit.mat(Color("#233348"), 0.12, 0.25)

	var win_mat := StandardMaterial3D.new()
	win_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	win_mat.albedo_color = Color(0.95, 0.88, 0.72)
	_train_win_mats.append(win_mat)

	_train_head_mat = StandardMaterial3D.new()
	_train_head_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_train_head_mat.albedo_color = Color(1.25, 1.18, 0.92)

	_train_tail_mat = StandardMaterial3D.new()
	_train_tail_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_train_tail_mat.albedo_color = Color(1.18, 0.28, 0.24)

	const CAR_LEN := 6.9
	const CAR_GAP := 0.38
	const STRIDE := CAR_LEN + CAR_GAP
	for ci: int in 4:
		var cx: float = -CAR_LEN * 0.5 - float(ci) * STRIDE
		# 底盘与转向架
		_add_mesh(_train, Kit.box(Vector3(CAR_LEN - 0.18, 0.34, 1.18)), bogie_mat, Vector3(cx, 0.17, 0.0))
		# 车厢主体与圆润车顶
		_add_mesh(_train, Kit.box(Vector3(CAR_LEN, 1.48, 1.34)), body_mat, Vector3(cx, 1.06, 0.0))
		_add_mesh(_train, Kit.box(Vector3(CAR_LEN - 0.12, 0.18, 1.20)), roof_mat, Vector3(cx, 1.88, 0.0))
		# 新海诚式经典天蓝腰线
		_add_mesh(_train, Kit.box(Vector3(CAR_LEN + 0.02, 0.22, 1.38)), stripe_blue, Vector3(cx, 0.76, 0.0))
		_add_mesh(_train, Kit.box(Vector3(CAR_LEN + 0.02, 0.07, 1.39)), stripe_sky, Vector3(cx, 0.92, 0.0))
		# 车顶空调包
		_add_mesh(_train, Kit.box(Vector3(1.55, 0.16, 0.82)), body_mat, Vector3(cx - 1.5, 2.02, 0.0))
		_add_mesh(_train, Kit.box(Vector3(1.55, 0.16, 0.82)), body_mat, Vector3(cx + 1.5, 2.02, 0.0))
		# 受电弓（第 2、3 节）
		if ci == 1 or ci == 2:
			_add_mesh(_train, Kit.box(Vector3(0.75, 0.05, 0.62)), steel_mat, Vector3(cx, 2.18, 0.0))
			_add_mesh(_train, Kit.box(Vector3(0.06, 0.26, 0.06)), steel_mat, Vector3(cx - 0.16, 2.06, 0.0), Vector3(0.0, 0.0, -0.55))
			_add_mesh(_train, Kit.box(Vector3(0.06, 0.26, 0.06)), steel_mat, Vector3(cx + 0.16, 2.06, 0.0), Vector3(0.0, 0.0, 0.55))
		# 柔和暖光车窗带（朝镜头一侧与背侧）
		for wi: int in 6:
			var wx: float = cx - 2.60 + float(wi) * 1.04
			_add_mesh(_train, Kit.box(Vector3(0.78, 0.44, 0.04)), win_mat, Vector3(wx, 1.32, 0.68))
			_add_mesh(_train, Kit.box(Vector3(0.78, 0.44, 0.04)), win_mat, Vector3(wx, 1.32, -0.68))
		# 车厢连接风挡
		if ci < 3:
			_add_mesh(_train, Kit.box(Vector3(CAR_GAP + 0.08, 1.30, 1.04)), bogie_mat, Vector3(cx - CAR_LEN * 0.5 - CAR_GAP * 0.5, 1.06, 0.0))
		# 车头斜倾前脸与头灯
		if ci == 0:
			var nose_x: float = cx + CAR_LEN * 0.5
			_add_mesh(_train, Kit.box(Vector3(0.45, 1.32, 1.24)), body_mat, Vector3(nose_x + 0.14, 1.02, 0.0), Vector3(0.0, 0.0, 0.18))
			_add_mesh(_train, Kit.box(Vector3(0.18, 0.56, 1.12)), cab_glass, Vector3(nose_x + 0.28, 1.32, 0.0), Vector3(0.0, 0.0, 0.22))
			_add_mesh(_train, Kit.ellipsoid(Vector3(0.08, 0.08, 0.08), 8, 6), _train_head_mat, Vector3(nose_x + 0.40, 0.72, 0.42))
			_add_mesh(_train, Kit.ellipsoid(Vector3(0.08, 0.08, 0.08), 8, 6), _train_head_mat, Vector3(nose_x + 0.40, 0.72, -0.42))
		# 车尾红尾灯
		if ci == 3:
			var tail_x: float = cx - CAR_LEN * 0.5
			_add_mesh(_train, Kit.box(Vector3(0.24, 0.56, 1.12)), cab_glass, Vector3(tail_x - 0.05, 1.32, 0.0))
			_add_mesh(_train, Kit.ellipsoid(Vector3(0.075, 0.075, 0.075), 8, 6), _train_tail_mat, Vector3(tail_x - 0.10, 0.76, 0.42))
			_add_mesh(_train, Kit.ellipsoid(Vector3(0.075, 0.075, 0.075), 8, 6), _train_tail_mat, Vector3(tail_x - 0.10, 0.76, -0.42))


func _tower_crane() -> void:
	# 写字楼后侧的黄色桁架塔吊（X = 34.6, Z = -21，在高架和轻轨当中），慢速左右摆臂，完全避开写字楼与高架桥
	var crane_base := Vector3(34.6, 0.0, -21.0)
	var mast_h := 14.0
	var yellow_mat := Kit.mat(Color("#e0aa2e"), 0.55, 0.25)
	var dark_mat := Kit.mat(Color("#363d46"), 0.5, 0.45)
	var concrete_mat := Kit.mat(Color("#969a9f"), 0.88)
	var cab_glass := Kit.mat(Color("#ffd996"), 0.2, 0.0)
	var hook_mat := Kit.mat(Color("#e06834"), 0.55, 0.2)

	var mast_st := SurfaceTool.new()
	mast_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for cx: float in [-0.32, 0.32]:
		for cz: float in [-0.32, 0.32]:
			Kit.box_into(mast_st, Vector3(0.10, mast_h, 0.10), Transform3D(Basis(), crane_base + Vector3(cx, mast_h * 0.5, cz)))
	var bay_h := 1.4
	for bi: int in 10:
		var y0: float = float(bi) * bay_h
		var y1: float = y0 + bay_h
		Kit.box_into(mast_st, Vector3(0.68, 0.07, 0.07), Transform3D(Basis(), crane_base + Vector3(0.0, y1, 0.32)))
		Kit.box_into(mast_st, Vector3(0.68, 0.07, 0.07), Transform3D(Basis(), crane_base + Vector3(0.0, y1, -0.32)))
		Kit.box_into(mast_st, Vector3(0.07, 0.07, 0.68), Transform3D(Basis(), crane_base + Vector3(0.32, y1, 0.0)))
		Kit.box_into(mast_st, Vector3(0.07, 0.07, 0.68), Transform3D(Basis(), crane_base + Vector3(-0.32, y1, 0.0)))
		Kit.tube_into(mast_st, PackedVector3Array([crane_base + Vector3(-0.32, y0, 0.32), crane_base + Vector3(0.32, y1, 0.32)]), 0.032, 4)
		Kit.tube_into(mast_st, PackedVector3Array([crane_base + Vector3(0.32, y0, -0.32), crane_base + Vector3(-0.32, y1, -0.32)]), 0.032, 4)
	mast_st.generate_normals()
	_add_mesh(self, mast_st.commit(), yellow_mat, Vector3.ZERO)

	# 旋转臂架枢轴
	_crane_pivot = Node3D.new()
	_crane_pivot.position = crane_base + Vector3(0.0, mast_h, 0.0)
	_crane_pivot.rotation.y = -0.14
	add_child(_crane_pivot)

	var boom_st := SurfaceTool.new()
	boom_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 长吊臂（+X 方向 8.6m）与平衡臂（-X 方向 3.0m）
	Kit.box_into(boom_st, Vector3(11.6, 0.14, 0.10), Transform3D(Basis(), Vector3(2.8, 0.0, 0.28)))
	Kit.box_into(boom_st, Vector3(11.6, 0.14, 0.10), Transform3D(Basis(), Vector3(2.8, 0.0, -0.28)))
	Kit.box_into(boom_st, Vector3(11.6, 0.12, 0.10), Transform3D(Basis(), Vector3(2.8, 0.56, 0.0)))
	for si: int in 9:
		var sx: float = -2.9 + float(si) * 1.26
		Kit.tube_into(boom_st, PackedVector3Array([Vector3(sx, 0.0, 0.28), Vector3(sx + 0.63, 0.56, 0.0), Vector3(sx + 1.26, 0.0, 0.28)]), 0.028, 4)
		Kit.tube_into(boom_st, PackedVector3Array([Vector3(sx, 0.0, -0.28), Vector3(sx + 0.63, 0.56, 0.0), Vector3(sx + 1.26, 0.0, -0.28)]), 0.028, 4)
	# 塔顶尖峰
	Kit.tube_into(boom_st, PackedVector3Array([Vector3(-0.32, 0.0, 0.28), Vector3(0.0, 2.2, 0.0), Vector3(0.32, 0.0, 0.28)]), 0.055, 5)
	Kit.tube_into(boom_st, PackedVector3Array([Vector3(-0.32, 0.0, -0.28), Vector3(0.0, 2.2, 0.0), Vector3(0.32, 0.0, -0.28)]), 0.055, 5)
	boom_st.generate_normals()
	_add_mesh(_crane_pivot, boom_st.commit(), yellow_mat, Vector3.ZERO)

	# 拉索、配重块、驾驶室、变幅小车与吊钩
	var cable_st := SurfaceTool.new()
	cable_st.begin(Mesh.PRIMITIVE_TRIANGLES)
	Kit.tube_into(cable_st, PackedVector3Array([Vector3(0.0, 2.15, 0.0), Vector3(6.2, 0.56, 0.0)]), 0.022, 4)
	Kit.tube_into(cable_st, PackedVector3Array([Vector3(0.0, 2.15, 0.0), Vector3(-2.6, 0.56, 0.0)]), 0.022, 4)
	Kit.tube_into(cable_st, PackedVector3Array([Vector3(5.6, -0.1, 0.0), Vector3(5.6, -2.5, 0.0)]), 0.018, 4)
	cable_st.generate_normals()
	_add_mesh(_crane_pivot, cable_st.commit(), dark_mat, Vector3.ZERO)

	_add_mesh(_crane_pivot, Kit.box(Vector3(1.15, 0.68, 0.88)), concrete_mat, Vector3(-2.45, 0.22, 0.0))
	_add_mesh(_crane_pivot, Kit.box(Vector3(0.86, 0.82, 0.78)), yellow_mat, Vector3(0.35, -0.45, 0.42))
	_add_mesh(_crane_pivot, Kit.box(Vector3(0.56, 0.42, 0.04)), cab_glass, Vector3(0.35, -0.38, 0.82))
	_add_mesh(_crane_pivot, Kit.box(Vector3(0.46, 0.20, 0.58)), dark_mat, Vector3(5.6, -0.06, 0.0))
	_add_mesh(_crane_pivot, Kit.box(Vector3(0.28, 0.34, 0.22)), hook_mat, Vector3(5.6, -2.65, 0.0))

	# 塔尖航空警示红点（接入现有 _beacons 闪烁）
	var tip_beacon := _add_mesh(_crane_pivot, Kit.ellipsoid(Vector3(0.14, 0.14, 0.14), 8, 6), _mat("beacon_red"), Vector3(0.0, 2.34, 0.0))
	_beacons.append([tip_beacon, 0.8])


func _season_props() -> void:
	# 保留原有花坛小花（春/夏/秋）
	var fl := Node3D.new()
	add_child(fl)
	_begin()
	for hx: float in [6.3, 13.7, 26.8, 33.4, 39.0]:
		var fc: Color = [Color("#f2a2b6"), Color("#f8d778"), Color("#fff0df")][_rng.randi() % 3]
		for k: int in 4:
			cyl("flower_dot", Vector3(hx - 0.35 + float(k) * 0.24, 0.42, -1.16), 0.075, 0.035, 0.14, 6, fc)
	_commit(fl, false)
	_season_nodes.append([fl, ["spring", "summer", "autumn"]])

	# 春：飘过车站与校园树旁的樱花花瓣
	var spr := Node3D.new()
	add_child(spr)
	var petal_a := StandardMaterial3D.new()
	petal_a.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	petal_a.cull_mode = BaseMaterial3D.CULL_DISABLED
	petal_a.albedo_color = Color("#ffb8cc")
	var petal_b := StandardMaterial3D.new()
	petal_b.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	petal_b.cull_mode = BaseMaterial3D.CULL_DISABLED
	petal_b.albedo_color = Color("#ffe4ee")
	var petal_mesh := Kit.ellipsoid(Vector3(0.075, 0.015, 0.048), 6, 4)
	for pi: int in 24:
		var base_p := Vector3(
			_rng.randf_range(2.8, 18.8),
			_rng.randf_range(0.95, 5.4),
			_rng.randf_range(-3.6, -0.58)
		)
		var pmi := _add_mesh(spr, petal_mesh, petal_a if pi % 2 == 0 else petal_b, base_p)
		_petals.append([pmi, base_p, _rng.randf() * TAU, _rng.randf_range(0.38, 0.72), _rng.randf_range(0.35, 0.75)])
	_season_nodes.append([spr, ["spring"]])

	# 夏：黄昏夜里校园树梢附近浮动的暖光萤火虫（仅自发光无点光源）
	var sum := Node3D.new()
	add_child(sum)
	for fi_m: int in 3:
		var fm := StandardMaterial3D.new()
		fm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		fm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		fm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		fm.albedo_color = Color(1.25, 1.38, 0.56, 0.0) if fi_m % 2 == 0 else Color(1.38, 1.15, 0.45, 0.0)
		_firefly_mats.append(fm)
	var ff_mesh := Kit.ellipsoid(Vector3(0.045, 0.045, 0.045), 6, 4)
	for fi: int in 16:
		var base_f := Vector3(
			_rng.randf_range(6.0, 16.5),
			_rng.randf_range(0.75, 3.25),
			_rng.randf_range(-3.5, -0.68)
		)
		var fmi := _add_mesh(sum, ff_mesh, _firefly_mats[fi % 3], base_f)
		_fireflies.append([fmi, base_f, _rng.randf() * TAU, _rng.randf_range(0.22, 0.48)])
	_season_nodes.append([sum, ["summer"]])

	# 秋：飘过整条大道的金黄银杏落叶
	var aut := Node3D.new()
	add_child(aut)
	var g_cols: Array = [Color("#f2ba36"), Color("#e89226"), Color("#f6d96a")]
	var g_mats: Array = []
	for gc: Color in g_cols:
		var gm := StandardMaterial3D.new()
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.cull_mode = BaseMaterial3D.CULL_DISABLED
		gm.albedo_color = gc
		g_mats.append(gm)
	var ginkgo_mesh := Kit.box(Vector3(0.11, 0.014, 0.11))
	for gi: int in 24:
		var base_g := Vector3(
			_rng.randf_range(1.8, 38.2),
			_rng.randf_range(0.9, 5.2),
			_rng.randf_range(-3.6, -0.58)
		)
		var gmi := _add_mesh(aut, ginkgo_mesh, g_mats[gi % 3], base_g, Vector3(0.2, 0.785, 0.1))
		_ginkgos.append([gmi, base_g, _rng.randf() * TAU, _rng.randf_range(0.45, 0.85), _rng.randf_range(0.55, 1.05)])
	_season_nodes.append([aut, ["autumn"]])

	# 冬：雨棚/校门/邮局暖色串灯与冰蓝霜边装饰（仅自发光无点光源）
	var win := Node3D.new()
	add_child(win)
	for wm_i: int in 2:
		var wm := StandardMaterial3D.new()
		wm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		wm.albedo_color = Color(1.38, 1.12, 0.64) if wm_i == 0 else Color(1.28, 0.92, 0.50)
		_winter_light_mats.append(wm)
	var bulb_mesh := Kit.ellipsoid(Vector3(0.052, 0.052, 0.052), 6, 5)
	var string_runs: Array = [
		[Vector3(0.15, 3.38, -0.18), Vector3(3.95, 3.38, -0.18), 10],
		[Vector3(9.05, 4.08, -1.36), Vector3(11.75, 4.08, -1.36), 8],
		[Vector3(27.55, 3.12, -0.44), Vector3(32.25, 3.12, -0.44), 12],
		[Vector3(34.50, 3.46, -2.97), Vector3(40.90, 3.46, -2.97), 14],
	]
	for run: Array in string_runs:
		var pa: Vector3 = run[0] as Vector3
		var pb: Vector3 = run[1] as Vector3
		var cnt: int = int(run[2])
		for bi: int in cnt:
			var u: float = float(bi) / float(maxi(1, cnt - 1))
			var pos: Vector3 = pa.lerp(pb, u) - Vector3(0.0, sin(u * PI) * 0.06, 0.0)
			_add_mesh(win, bulb_mesh, _winter_light_mats[bi % 2], pos)

	var frost_mat := StandardMaterial3D.new()
	frost_mat.albedo_color = Color(0.84, 0.93, 1.0, 0.60)
	frost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	frost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	frost_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	# 车站雨棚、巷口门额、写字楼雨棚与邮局窗台薄霜边
	_add_mesh(win, Kit.box(Vector3(4.12, 0.09, 0.14)), frost_mat, Vector3(2.05, 3.63, -0.20))
	_add_mesh(win, Kit.box(Vector3(1.52, 0.08, 0.16)), frost_mat, Vector3(20.80, 3.19, -3.40))
	_add_mesh(win, Kit.box(Vector3(5.02, 0.09, 0.16)), frost_mat, Vector3(29.90, 3.39, -0.50))
	_add_mesh(win, Kit.box(Vector3(1.72, 0.08, 0.14)), frost_mat, Vector3(35.75, 0.88, -3.14))
	_add_mesh(win, Kit.box(Vector3(1.72, 0.08, 0.14)), frost_mat, Vector3(38.65, 0.88, -3.14))
	_season_nodes.append([win, ["winter"]])


# ======================================================================
# 四季与每帧动画（电车滑行、塔吊慢摆、油烟轻飘、红点轻闪、最近 8 盏灯裁剪）
# ======================================================================

func set_season(season: String) -> void:
	super.set_season(season)
	_cur_season = season
	for f in _foliage:
		var mat: ShaderMaterial = f[1]
		var kind: String = str(f[2])
		if kind == "cherry" and season == "spring":
			mat.set_shader_parameter("leaf", Color("#e69db2"))
			mat.set_shader_parameter("leaf2", Color("#ffdce7"))
		elif kind == "cherry" and season == "summer":
			mat.set_shader_parameter("leaf", Color("#3b6e34"))
			mat.set_shader_parameter("leaf2", Color("#6a9445"))
		elif kind == "cherry" and season == "autumn":
			mat.set_shader_parameter("leaf", Color("#c26a32"))
			mat.set_shader_parameter("leaf2", Color("#e69f4c"))
	for s in _season_nodes:
		(s[0] as Node3D).visible = (s[1] as Array).has(season)


func tick(delta: float, cam_x: float) -> void:
	super.tick(delta, cam_x)
	_t += delta
	# 兼容渲染器单物体最多吃 8 盏灯：按距离只留最近 8 盏
	var near: Array = []
	for l in lamps:
		if float(l[1]) > 0.0:
			near.append(l)
	if near.size() > MAX_LAMPS:
		near.sort_custom(func(a: Array, b: Array) -> bool:
			return absf((a[0] as Node3D).position.x - cam_x) < absf((b[0] as Node3D).position.x - cam_x))
		for i in range(MAX_LAMPS, near.size()):
			near[i][1] = 0.0
	var lamp_on := 0.0
	if stage != null:
		var lo_v: Variant = stage.get("_lamp_on")
		if lo_v is float or lo_v is int:
			lamp_on = clampf(float(lo_v), 0.0, 1.0)
	# 高架通勤电车每 20 秒平稳滑过天际线（黄昏夜里暖窗渐亮）
	if _train != null:
		var train_x: float = fposmod(42.0 + _t * 4.4, 88.0) - 36.0
		_train.position.x = train_x
		if not _train_win_mats.is_empty():
			var wk: float = lerpf(0.86, 1.32, lamp_on)
			(_train_win_mats[0] as StandardMaterial3D).albedo_color = Color(1.0 * wk, 0.87 * wk, 0.60 * wk)
		if _train_head_mat != null:
			var hk: float = lerpf(0.95, 1.42, lamp_on)
			_train_head_mat.albedo_color = Color(1.0 * hk, 0.96 * hk, 0.78 * hk)
	for c: Array in _traffic:
		(c[0] as Node3D).position.x = fposmod(_t * float(c[1]), float(c[2]))
	for c: Array in _avenue:
		(c[0] as Node3D).position.z = fposmod(_t * float(c[1]), float(c[2]))
	for i in _screens.size():
		(_screens[i] as ShaderMaterial).set_shader_parameter("gain", 0.5 + 0.5 * sin(_t * 0.5 + i * PI))
	# 写字楼后侧塔吊臂架慢速摆动
	if _crane_pivot != null:
		_crane_pivot.rotation.y = -0.14 + sin(_t * 0.22) * 0.28
	# 高楼与塔吊航空警示灯轻微明暗
	for b in _beacons:
		var bn: MeshInstance3D = b[0]
		var bph: float = float(b[1])
		bn.visible = sin(_t * 2.2 + bph) > -0.25
	# 霓虹灯牌轻微呼吸
	for nm in _neon_mats:
		var m: ShaderMaterial = nm[0]
		var base_e: float = float(nm[1])
		var nph: float = float(nm[2])
		m.set_shader_parameter("emit", base_e * (0.9 + 0.12 * sin(_t * 3.1 + nph)))
	# 四季动态氛围
	if _cur_season == "spring":
		for pt in _petals:
			var pmi: MeshInstance3D = pt[0]
			var pb: Vector3 = pt[1]
			var pph: float = float(pt[2])
			var fall_v: float = float(pt[3])
			var wind_v: float = float(pt[4])
			var py: float = fposmod(pb.y - 0.85 - _t * fall_v, 4.6) + 0.85
			var px: float = fposmod(pb.x - 2.6 + _t * wind_v + sin(_t * 1.1 + pph) * 0.35, 16.2) + 2.6
			pmi.position = Vector3(px, py, pb.z + cos(_t * 0.9 + pph) * 0.18)
			pmi.rotation = Vector3(_t * 1.8 + pph, _t * 1.3 + pph, sin(_t * 2.2 + pph) * 0.9)
	elif _cur_season == "summer":
		for fm_i: int in _firefly_mats.size():
			var fm: StandardMaterial3D = _firefly_mats[fm_i]
			var pulse: float = maxf(0.0, sin(_t * 1.9 + float(fm_i) * 2.1) * 0.55 + 0.45)
			var base_c: Color = Color(1.25, 1.38, 0.56) if fm_i % 2 == 0 else Color(1.38, 1.15, 0.45)
			fm.albedo_color = Color(base_c.r, base_c.g, base_c.b, lamp_on * pulse * 0.92)
		for ff in _fireflies:
			var fmi: MeshInstance3D = ff[0]
			var fb: Vector3 = ff[1]
			var fph: float = float(ff[2])
			var famp: float = float(ff[3])
			fmi.position = fb + Vector3(sin(_t * 0.72 + fph) * famp, sin(_t * 1.18 + fph * 1.7) * (famp * 0.58), cos(_t * 0.64 + fph) * (famp * 0.45))
	elif _cur_season == "autumn":
		for gk in _ginkgos:
			var gmi: MeshInstance3D = gk[0]
			var gb: Vector3 = gk[1]
			var gph: float = float(gk[2])
			var gfall: float = float(gk[3])
			var gwind: float = float(gk[4])
			var gy: float = fposmod(gb.y - 0.75 - _t * gfall, 4.5) + 0.75
			var gx: float = fposmod(gb.x - 1.6 + _t * gwind + sin(_t * 0.95 + gph) * 0.42, 36.8) + 1.6
			gmi.position = Vector3(gx, gy, gb.z + cos(_t * 0.85 + gph) * 0.22)
			gmi.rotation = Vector3(_t * 2.1 + gph, _t * 1.5 + gph * 0.7, sin(_t * 2.4 + gph) * 1.1)
	elif _cur_season == "winter":
		for wi: int in _winter_light_mats.size():
			var wm: StandardMaterial3D = _winter_light_mats[wi]
			var wk_tw: float = 0.86 + 0.24 * sin(_t * 2.4 + float(wi) * PI)
			if wi == 0:
				wm.albedo_color = Color(1.36 * wk_tw, 1.10 * wk_tw, 0.64 * wk_tw)
			else:
				wm.albedo_color = Color(1.26 * wk_tw, 0.90 * wk_tw, 0.48 * wk_tw)
