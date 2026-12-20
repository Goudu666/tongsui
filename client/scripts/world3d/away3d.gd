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
const MAX_LAMPS := 8    ## 兼容渲染器单物体最多吃 8 盏灯

var _steam: Array = []          ## [Node3D, 基准位置, 相位, 速度]
var _beacons: Array = []        ## [MeshInstance3D, 相位]（高楼顶微弱红点）
var _neon_mats: Array = []      ## [ShaderMaterial, 基准强度, 相位]
var _season_nodes: Array = []   ## [Node3D, 适用季节数组]
var _t := 0.0


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 20261220
	look = p_look
	_materials()
	_begin()
	_ground()
	_station(0.0, 6.3)
	_campus(6.3, 16.0)
	_market(16.0, 25.7)
	_worksite(25.7, 34.0)
	_post(34.0, 40.0)
	_skyline()
	_trees_and_planters()
	_street_lamps()
	_commit(self)
	_era_layers()
	_market_steam()
	_seasonal_props()
	set_look(look)
	set_season(season)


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
		"beacon_red": [3.8, "#ff3b30"],
	}
	# 宿舍暖光逐格亮，写字楼整齐冷白微暖灯带
	var dg: ShaderMaterial = _mat("dorm_glass")
	dg.set_shader_parameter("lit_chance", 0.56)
	dg.set_shader_parameter("lit_col", Color("#ffd598"))
	var og: ShaderMaterial = _mat("office_glass")
	og.set_shader_parameter("lit_chance", 0.72)
	og.set_shader_parameter("lit_col", Color("#d2e8ff"))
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
	bx("steel_dark", x0 - 3.6, x0 + 3.9, 0.0, 3.95, -5.0, -4.15)
	bx("shopglass", x0 + 0.35, x0 + 3.65, 0.2, 2.85, -4.16, -4.1)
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
	# 后方停靠的现代长途大巴剪影
	bx("metal_white", -1.4, 3.4, 0.35, 2.75, -7.2, -5.2)
	bx("bus_blue", -1.4, 3.4, 0.35, 1.35, -5.2, -5.16)
	bx("office_glass", -1.1, 3.1, 1.55, 2.45, -5.2, -5.16)
	for wx: float in [-0.4, 2.3]:
		_ring_b("rubber", Vector3(wx, 0.36, -5.16), 0.28, 0.1, Basis())
		cyl("steel_pale", Vector3(wx, 0.36, -5.22), 0.02, 0.02, 0.02, 6)
	# 远处高架桥横梁（无河，是现代公路高架）
	bx("concrete", -12.0, 14.0, 5.4, 6.25, -18.5, -14.0)
	for gx: float in [-6.0, 3.0, 11.0]:
		bx("concrete", gx - 0.55, gx + 0.55, 0.0, 5.4, -17.0, -15.6)
	# 驾校报名亭（away_drive = 4.5）
	bx("steel_pale", 4.12, 5.68, 0.0, 2.45, -2.75, -1.25)
	bx("bus_blue", 4.12, 5.68, 0.0, 0.92, -1.25, -1.2)
	bx("shopglass", 4.24, 5.56, 0.95, 2.02, -1.25, -1.2)
	bx("bus_blue", 4.04, 5.76, 2.38, 2.76, -2.82, -1.16)
	_label("驾校报名", Vector3(4.9, 2.57, -1.15), 0.0046, Color("#f2f7ff"))
	# 路边小橘红锥桶
	cyl("poster", Vector3(4.02, 0.0, -0.78), 0.13, 0.03, 0.42, 8, Color("#ef6a35"))
	_add_lamp(Vector3(2.0, 3.25, -1.6), Color(0.95, 0.96, 1.0), 7.5, 1.55, 0.18)
	_add_lamp(Vector3(4.85, 2.35, -1.1), Color(0.76, 0.92, 1.0), 5.0, 1.2)


# ======================================================================
# 学校（6.3..16.0）：高大宿舍楼（逐格亮窗）、篮球场、现代校门、社团栏、自习长椅
# ======================================================================

func _campus(x0: float, x1: float) -> void:
	# 校园地面略抬清爽浅石砖
	bx("mod_tile", x0, x1, -0.1, 0.006, -12.0, -0.4)
	# 现代高大宿舍楼（7 层，夜间格子窗逐格亮起）
	var dx0 := 6.6
	var dx1 := 15.8
	var dz := -6.2
	var floors := 7
	var fh := 2.65
	var top_y := floors * fh
	bx("dorm_wall", dx0, dx1, 0.0, top_y, dz - 5.2, dz)
	for f in floors:
		var fy: float = float(f) * fh
		bx("dorm_band", dx0 - 0.04, dx1 + 0.04, fy, fy + 0.28, dz, dz + 0.14)
		var wx := dx0 + 0.45
		while wx < dx1 - 0.85:
			# 每扇窗写随机顶点色，surface.gdshader 逐格亮起暖灯
			bx("dorm_glass", wx, wx + 0.82, fy + 0.62, fy + 1.88, dz, dz + 0.05, Color(_rng.randf(), _rng.randf(), _rng.randf()))
			bx("steel_pale", wx - 0.03, wx + 0.85, fy + 0.56, fy + 0.62, dz, dz + 0.09)
			wx += 1.25
	bx("steel_dark", dx0 - 0.08, dx1 + 0.08, top_y, top_y + 0.48, dz - 5.25, dz + 0.12)
	# 宿舍楼顶水箱
	bx("steel_pale", dx0 + 1.6, dx0 + 3.4, top_y + 0.48, top_y + 1.9, dz - 3.6, dz - 1.8)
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
	bx("wet_tile", x0, x1, -0.08, 0.008, -4.6, 1.32)
	# 后方两栋贴着霓虹广告牌的现代公寓楼（中间在 to_rental = 20.8 留出回出租屋的窄巷口！）
	for seg: Array in [[16.0, 20.0], [21.6, 25.7]]:
		var ax0: float = float(seg[0])
		var ax1: float = float(seg[1])
		bx("far_tower_b", ax0, ax1, 0.0, 12.2, -9.8, -4.4)
		for f in 4:
			var fy: float = 3.2 + float(f) * 2.2
			var wx := ax0 + 0.45
			while wx < ax1 - 0.9:
				bx("dorm_glass", wx, wx + 0.88, fy, fy + 1.25, -4.4, -4.35, Color(_rng.randf(), _rng.randf(), _rng.randf()))
				wx += 1.4
	# 巷口门额（to_rental = 20.8）
	bx("steel_dark", 20.05, 21.55, 2.75, 3.18, -3.5, -3.32)
	bx("neon_pink", 20.1, 21.5, 2.72, 2.76, -3.34, -3.3)
	_label("↑ 住处巷口", Vector3(20.8, 2.97, -3.3), 0.0044, Color("#ffe6ef"))
	# 巷子深处一点微弱暖灯影（从 z=-4.6 起，避免和夜市 wet_tile 同高重叠闪面）
	bx("mod_tile_dark", 20.0, 21.6, -0.08, 0.008, -11.0, -4.6)
	bx("bulb_warm", 20.72, 20.88, 2.65, 2.8, -6.8, -6.65)
	# 彩色夜市摊棚（避开 20.0..21.6 的巷口）
	_stall_canopy(16.2, 18.1, Color("#e05e56"))
	_stall_canopy(18.15, 20.0, Color("#3a9ab2"))
	_stall_canopy(21.6, 23.5, Color("#e6a23c"))
	_stall_canopy(23.55, 25.45, Color("#49a882"))
	# 左侧小吃车
	bx("steel_pale", 16.55, 17.85, 0.0, 0.92, -2.05, -1.25)
	bx("neon_amber", 16.6, 17.8, 0.94, 1.38, -1.78, -1.72)
	# 主角夜市摊位（market_stall = 21.5）
	bx("steel_pale", 21.65, 23.35, 0.0, 0.95, -2.05, -1.22)
	bx("shopglass", 21.72, 23.28, 0.95, 1.48, -1.55, -1.48)
	bx("neon_amber", 21.72, 23.28, 1.46, 1.54, -1.58, -1.48)
	# 竹蒸笼与塑料小矮凳
	cyl("bamboo", Vector3(22.02, 0.95, -1.68), 0.16, 0.16, 0.34, 12)
	cyl("bamboo", Vector3(22.42, 0.95, -1.68), 0.15, 0.15, 0.24, 12)
	for sx: float in [21.9, 22.7]:
		bx("poster", sx - 0.14, sx + 0.14, 0.32, 0.36, -0.95, -0.7, Color("#d94c4c") if sx < 22.2 else Color("#3c78c8"))
		for lx: float in [-0.1, 0.1]:
			bx("steel_pale", sx + lx - 0.014, sx + lx + 0.014, 0.0, 0.32, -0.92, -0.74)
	# 认不全的现代竖向霓虹灯牌（几何抽象块 + 陌生单字感，呼应「招牌认不全」）
	_neon_sign(Vector3(16.9, 4.9, -4.1), Vector3(0.75, 2.3, 0.18), "neon_cyan", "南\n港")
	_neon_sign(Vector3(19.1, 5.4, -4.1), Vector3(0.68, 2.7, 0.18), "neon_pink", "夜\n酒")
	_neon_sign(Vector3(22.3, 5.2, -4.1), Vector3(0.78, 2.5, 0.18), "neon_amber", "新\n亭")
	_neon_sign(Vector3(24.6, 4.6, -4.1), Vector3(0.66, 2.1, 0.18), "neon_mint", "卤\n坊")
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


func _stall_canopy(x0: float, x1: float, col: Color) -> void:
	for sx: float in [x0 + 0.06, x1 - 0.06]:
		cyl("steel_dark", Vector3(sx, 0.0, -0.58), 0.028, 0.028, 2.38, 6)
		cyl("steel_dark", Vector3(sx, 0.0, -2.7), 0.028, 0.028, 2.72, 6)
	bc("tarp", Vector3((x0 + x1) * 0.5, 2.58, -1.64), Vector3(x1 - x0, 0.05, 2.35), 0.0, deg_to_rad(9.0), col)
	bx("tarp", x0, x1, 2.24, 2.42, -0.52, -0.49, col.darkened(0.18))


func _neon_sign(at: Vector3, size: Vector3, glow_key: String, txt: String) -> void:
	bx("steel_dark", at.x - size.x * 0.55, at.x + size.x * 0.55, at.y - size.y * 0.52, at.y + size.y * 0.52, at.z - size.z * 0.5, at.z + size.z * 0.5)
	bx(glow_key, at.x - size.x * 0.46, at.x + size.x * 0.46, at.y - size.y * 0.45, at.y + size.y * 0.45, at.z + size.z * 0.48, at.z + size.z * 0.54)
	_label(txt, at + Vector3(0.0, 0.0, size.z * 0.58), 0.0056, Color("#1a1e28"))


# ======================================================================
# 上班的地方（25.7..34.0）：玻璃幕墙写字楼（一排一样的窗）、门厅雨棚、地铁柱
# ======================================================================

func _worksite(x0: float, x1: float) -> void:
	# 写字楼门厅雨棚下防雨雪登记
	open_dry.append(_dry_lo.size())
	_dry(Vector3(27.4, -0.05, -3.65), Vector3(32.4, 3.35, -0.45))
	bx("mod_tile", x0, x1, -0.08, 0.008, -10.0, -0.35)
	# 整排一样的玻璃幕墙写字楼
	var ox0 := 26.25
	var ox1 := 33.55
	var oz := -3.6
	var oh := 17.5
	bx("office_wall", ox0, ox1, 0.0, oh, oz - 6.6, oz)
	# 整齐竖向银灰窗棂与反光玻璃格子
	var mx := ox0 + 0.35
	while mx < ox1 - 0.3:
		bx("steel_pale", mx - 0.045, mx + 0.045, 3.2, oh, oz, oz + 0.08)
		mx += 1.15
	for f in 6:
		var fy: float = 3.55 + float(f) * 2.25
		bx("steel_pale", ox0, ox1, fy - 0.14, fy, oz, oz + 0.1)
		var gx := ox0 + 0.4
		while gx < ox1 - 1.1:
			bx("office_glass", gx, gx + 1.02, fy, fy + 1.98, oz, oz + 0.04, Color(_rng.randf(), _rng.randf(), _rng.randf()))
			gx += 1.15
	bx("steel_dark", ox0 - 0.06, ox1 + 0.06, oh, oh + 0.55, oz - 6.65, oz + 0.12)
	# 门厅玻璃大门与悬挑雨棚（away_work = 29.9）
	bx("office_glass", 28.15, 31.65, 0.0, 2.85, oz - 0.02, oz + 0.06)
	bx("post_win", 28.75, 31.05, 0.05, 2.65, oz - 0.08, oz - 0.02)
	bx("steel_dark", 27.4, 32.4, 3.16, 3.38, oz, -0.45)
	bx("shopglass", 27.55, 32.25, 3.12, 3.16, oz, -0.52)
	for sx: float in [27.85, 31.95]:
		cyl("steel_pale", Vector3(sx, 0.0, -0.78), 0.075, 0.075, 3.16, 10)
	_label("12  写字楼", Vector3(29.9, 3.27, -0.42), 0.0046, Color("#eaf3ff"))
	# 地铁口指示立柱
	bx("steel_dark", 26.05, 26.48, 0.0, 3.25, -1.68, -1.25)
	bx("neon_cyan", 26.08, 26.45, 2.55, 2.75, -1.25, -1.22)
	_label("M", Vector3(26.26, 2.65, -1.2), 0.0048, Color("#0f2230"))
	_add_lamp(Vector3(29.9, 3.05, -1.4), Color(0.88, 0.94, 1.0), 7.5, 1.45, 0.16)


# ======================================================================
# 邮局（34.0..40.0）：整座外地城最暖的一点——暖灯照亮的经典绿色大信筒
# ======================================================================

func _post(x0: float, x1: float) -> void:
	bx("mod_tile", x0, x1 + 6.0, -0.08, 0.008, -10.0, -0.35)
	# 简洁奶油绿邮局立面
	bx("post_wall", 34.4, 41.2, 0.0, 4.75, -7.8, -3.2)
	bx("post_green", 34.3, 41.3, 3.35, 4.05, -3.22, -3.02)
	bx("post_green", 34.3, 41.3, 0.0, 0.52, -3.22, -3.08)
	_label("邮 政  POST", Vector3(37.4, 3.7, -2.99), 0.006, Color("#f7f4e8"))
	# 暖黄玻璃窗与门
	bx("post_win", 34.95, 36.55, 0.85, 2.65, -3.2, -3.14)
	bx("post_win", 37.85, 39.45, 0.85, 2.65, -3.2, -3.14)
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
	_add_lamp(Vector3(36.78, 2.8, -0.92), Color(1.0, 0.78, 0.44), 8.5, 2.35, 0.25)
	_add_lamp(Vector3(38.5, 2.5, -2.5), Color(1.0, 0.82, 0.52), 6.0, 1.35, 0.18)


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

func _skyline() -> void:
	var rows := [[-18.0, 22.0, 32.0], [-32.0, 28.0, 44.0], [-48.0, 34.0, 56.0]]
	for r_idx in rows.size():
		var row: Array = rows[r_idx]
		var bz: float = float(row[0])
		var x := -16.0 + float(r_idx) * 5.0
		while x < 58.0:
			var w: float = _rng.randf_range(6.5, 11.5)
			var h: float = _rng.randf_range(float(row[1]), float(row[2]))
			var key: String = "far_tower_a" if _rng.randf() < 0.5 else "far_tower_b"
			bx(key, x, x + w, 0.0, h, bz - 7.5, bz)
			bx("steel_dark", x - 0.05, x + w + 0.05, h, h + 0.5, bz - 7.55, bz + 0.05)
			var fy := 2.4
			while fy < h - 2.0:
				var wx := x + 0.65
				while wx < x + w - 1.1:
					bx("office_glass" if r_idx == 1 else "glass_far", wx, wx + 0.85, fy, fy + 1.35, bz, bz + 0.05, Color(_rng.randf(), _rng.randf(), _rng.randf()))
					wx += 1.55
				fy += 2.6
			if _rng.randf() < 0.45:
				var b_mi := MeshInstance3D.new()
				b_mi.mesh = Kit.ellipsoid(Vector3(0.18, 0.18, 0.18), 8, 6)
				b_mi.material_override = _mat("beacon_red")
				b_mi.position = Vector3(x + w * 0.5, h + 0.72, bz - 2.0)
				add_child(b_mi)
				_beacons.append([b_mi, _rng.randf() * TAU])
			x += w + _rng.randf_range(1.2, 4.2)


# ======================================================================
# 年代变化（早年楼略矮、无空调外机；后来高楼与霓虹灯带加密）
# ======================================================================

func _era_layers() -> void:
	# 早期简洁楼顶横牌（0..1）
	var early := Node3D.new()
	add_child(early)
	_begin()
	bx("mod_tile_dark", 27.6, 32.2, 18.0, 19.2, -9.0, -7.8)
	_commit(early, false)
	_era_nodes.append([early, 0, 1])

	# 成年以后新增的摩天楼顶与宿舍空调外机（2..4）
	var modern := Node3D.new()
	add_child(modern)
	_begin()
	bx("office_wall", 14.5, 22.8, 0.0, 42.0, -34.0, -26.0)
	bx("neon_cyan", 14.6, 22.7, 41.3, 41.7, -26.0, -25.85)
	bx("office_wall", 32.0, 40.5, 0.0, 38.0, -29.0, -22.0)
	bx("neon_amber", 32.1, 40.4, 37.3, 37.7, -22.0, -21.85)
	# 宿舍楼外机逐层加密
	for f in 5:
		var fy: float = 2.65 + float(f) * 2.65 + 0.35
		for ax: float in [7.7, 10.2, 12.7, 15.2]:
			bx("metal_white", ax, ax + 0.45, fy, fy + 0.32, -6.2, -5.98)
	_commit(modern, false)
	_era_nodes.append([modern, 2, 4])


# ======================================================================
# 树木、花箱与夜市油烟白气
# ======================================================================

func _trees_and_planters() -> void:
	for tx: float in [5.95, 16.0, 25.65, 34.05, 39.45]:
		_tree(Vector3(tx, 0.0, -1.65), _rng.randf_range(0.75, 0.92), "cherry" if absf(tx - 16.0) < 0.01 else "tree")
	for hx: float in [6.3, 13.7, 26.8, 33.4, 39.0]:
		_hedge(Vector3(hx, 0.32, -1.2), 1.15, 0.36)


func _market_steam() -> void:
	var smat := StandardMaterial3D.new()
	smat.albedo_color = Color(0.96, 0.95, 0.92, 0.22)
	smat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	smat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	smat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	for i in 8:
		var mi := MeshInstance3D.new()
		var r: float = _rng.randf_range(0.14, 0.26)
		mi.mesh = Kit.ellipsoid(Vector3(r, r * 0.72, r), 10, 8)
		mi.material_override = smat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var bx_s: float = 22.02 if i < 5 else 17.2
		var base := Vector3(bx_s + _rng.randf_range(-0.22, 0.28), 1.25, -1.68 + _rng.randf_range(-0.1, 0.1))
		mi.position = base
		add_child(mi)
		_steam.append([mi, base, _rng.randf() * TAU, _rng.randf_range(0.45, 0.75)])


func _street_lamps() -> void:
	for lx: float in [3.2, 13.6, 19.6, 28.0, 34.4]:
		_street_lamp(Vector3(lx, 0.0, 1.48))


func _seasonal_props() -> void:
	var fl := Node3D.new()
	add_child(fl)
	_begin()
	for hx: float in [6.3, 13.7, 26.8, 33.4, 39.0]:
		var fc: Color = [Color("#f2a2b6"), Color("#f8d778"), Color("#fff0df")][_rng.randi() % 3]
		for k in 4:
			cyl("flower_dot", Vector3(hx - 0.35 + float(k) * 0.24, 0.42, -1.16), 0.075, 0.035, 0.14, 6, fc)
	_commit(fl, false)
	_season_nodes.append([fl, ["spring", "summer", "autumn"]])


# ======================================================================
# 四季与每帧动画（油烟轻飘、红点轻闪、最近 8 盏灯裁剪）
# ======================================================================

func set_season(season: String) -> void:
	super.set_season(season)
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
	# 夜市油烟缓缓上升散开
	for s in _steam:
		var node: Node3D = s[0]
		var bp: Vector3 = s[1]
		var ph: float = float(s[2])
		var sp: float = float(s[3])
		var u: float = fmod(_t * sp * 0.42 + ph * 0.16, 1.0)
		node.position = bp + Vector3(sin(_t * 1.1 + ph) * 0.12 + u * 0.18, u * 1.08, cos(_t * 0.8 + ph) * 0.06)
		var sc: float = 0.65 + sin(u * PI) * 0.72
		node.scale = Vector3.ONE * sc
	# 高楼航空警示灯轻微明暗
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
