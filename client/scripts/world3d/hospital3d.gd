extends "res://scripts/world3d/set3d.gd"
## 医院（content/maps/hospital.yaml，宽 28 米）的实时 3D：安静通透的日漫绘景剖面。
## 严格对齐 hospital.yaml 的区域、出口、点位横坐标（100 世界像素 = 1 米，人走线 Z = 0，地面 Y = 0）：
##   - lobby (0..9.5)：明亮挂号大厅、玻璃挂号窗口（hosp_queue 5.2）、候诊长椅、指示牌与「← 出门」(0.6)、「→ 坐车回家」(3.2)。
##   - ward_hall (9.5..19.0)：浅绿半高墙裙走廊、扶手、长椅、门牌，尽头一间开水房（热水箱 + tick() 缓缓升起的白气）。
##   - ward (19.0..28.0)：安静透亮的河景三床病房、淡蓝隔帘、朝河大窗与微摆白纱帘，
##     重点突出病房里那把陪床折叠椅（ward_chair 23.3）——中年坐它的是你，老年坐它的是别人。

const WATER := preload("res://shaders/3d/river_water.gdshader")

const W := 28.0
const ZB := -2.8       ## 后墙内皮
const ZF := 1.0        ## 正面剖切线
const CEIL := 4.1      ## 吊顶底面
const ROOF := 4.34     ## 楼顶板顶面
const WY := -3.2       ## 病房窗外海河水面高度（配合移轴俯视让河面与对岸刚好落在窗框里）
const MAX_LAMPS := 8   ## 兼容渲染器单物体最多吃 8 盏灯

const MERGE := {
	"hosp_wain": "matte",
	"chair_blue": "matte",
	"escort_canvas": "matte",
	"curtain_blue": "matte",
	"sheet_white": "matte",
	"blanket_pale": "matte",
	"red_cross": "matte",
	"wood_bench": "matte",
	"trolley_top": "matte",
	"fruit_orange": "matte",
	"steel_hosp": "shiny",
	"brass_hosp": "shiny",
	"alu_frame": "shiny",
}

var _water_mat: ShaderMaterial
var _steams: Array = []         ## [MeshInstance3D, StandardMaterial3D, 起点, 相位, 周期]
var _curtains: Array = []       ## [MeshInstance3D, 基准旋转 Z, 相位]
var _dust_motes: Array = []     ## [MeshInstance3D, 基准位置, 相位, 水平振幅, 竖直振幅, 材质索引]
var _dust_mats: Array = []      ## [StandardMaterial3D]（共用材质，按相位与昼夜调节透明度）
var _barge: Node3D
var _barge_lamp_mats: Array = [] ## [StandardMaterial3D]（船舱灯与航标灯，仅自发光不加点光源）
var _barge_wake: MeshInstance3D
var _season_nodes: Array = []   ## [Node3D, 适用季节数组]
var _t := 0.0


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 20261222
	look = p_look
	_materials()
	# 三个室内区全部登记为防雨雪敞口剖面（open_dry 索引先 append 再调 _dry）
	open_dry.append(_dry_lo.size())
	_dry(Vector3(-0.2, -0.05, ZB - 0.35), Vector3(9.5, CEIL + 0.05, ZF + 0.25))
	open_dry.append(_dry_lo.size())
	_dry(Vector3(9.5, -0.05, ZB - 0.35), Vector3(19.0, CEIL + 0.05, ZF + 0.25))
	open_dry.append(_dry_lo.size())
	_dry(Vector3(19.0, -0.05, ZB - 0.35), Vector3(28.2, CEIL + 0.05, ZF + 0.25))
	_begin()
	_shell()
	_lobby()
	_ward_hall()
	_ward()
	_merge_batches(MERGE)
	_commit(self)
	_lobby_era_monitors()
	_boiler_steam()
	_ward_curtains()
	_ward_dust()
	_river_outside()
	_river_barge()
	_seasonal_props()
	_add_lamps()
	_quiet_shadows(self)
	set_look(look)
	set_season(season)


func _materials() -> void:
	extra_mats = {
		"hosp_wall": [6, "#edece4", "#000000", Vector2.ONE, 0.92, 0.28, 0.14, 0.03, 0.0],
		"hosp_wall_warm": [6, "#f3eee3", "#000000", Vector2.ONE, 0.92, 0.25, 0.08, 0.03, 0.0],
		"hosp_floor": [2, "#d8dad4", "#b8beb6", Vector2(0.55, 0.55), 0.38, 0.3, 0.12, 0.05, 0.0],
		"hosp_lino": [2, "#cfc9ba", "#b8b0a0", Vector2(0.7, 0.7), 0.45, 0.25, 0.08, 0.04, 0.0],
		"hosp_tile": [2, "#eef0ec", "#cad0ca", Vector2(0.24, 0.24), 0.28, 0.38, 0.08, 0.03, 0.0],
		"slab_hosp": [0, "#b8beb8", "#000000", Vector2.ONE, 0.75, 0.1, 0.12, 0.03, 0.0],
		"glass_hosp": [0, "#b8d0d8", "#000000", Vector2.ONE, 0.06, 0.0, 0.0, 0.0, 0.1],
		"glass_far": [8, "#3e5260", "#000000", Vector2(1.0, 1.0), 0.15, 0.0, 0.0, 0.0, 0.0],
		"hosp_tube": [0, "#f5faf8", "#000000", Vector2.ONE, 0.25, 0.0, 0.0, 0.0, 0.0],
		"bulb_warm": [0, "#fff0cb", "#000000", Vector2.ONE, 0.3, 0.0, 0.0, 0.0, 0.0],
		"led_red": [0, "#f04538", "#000000", Vector2.ONE, 0.25, 0.0, 0.0, 0.0, 0.0],
		"led_blue": [0, "#3a88d8", "#000000", Vector2.ONE, 0.25, 0.0, 0.0, 0.0, 0.0],
		"screen_hosp": [0, "#243034", "#000000", Vector2.ONE, 0.18, 0.0, 0.0, 0.0, 0.0],
		# 待合批实色（pattern == 0）
		"hosp_wain": [0, "#9ec1b1", "#000000", Vector2.ONE, 0.56, 0.0, 0.0, 0.0, 0.0],
		"chair_blue": [0, "#5c88a2", "#000000", Vector2.ONE, 0.5, 0.0, 0.0, 0.0, 0.0],
		"escort_canvas": [0, "#c89e5a", "#000000", Vector2.ONE, 0.85, 0.0, 0.0, 0.0, 0.0],
		"curtain_blue": [0, "#a9c7d4", "#000000", Vector2.ONE, 0.9, 0.0, 0.0, 0.0, 0.0],
		"sheet_white": [0, "#f5f4f0", "#000000", Vector2.ONE, 0.94, 0.0, 0.0, 0.0, 0.0],
		"blanket_pale": [0, "#a3c0c8", "#000000", Vector2.ONE, 0.94, 0.0, 0.0, 0.0, 0.0],
		"red_cross": [0, "#c84038", "#000000", Vector2.ONE, 0.45, 0.0, 0.0, 0.0, 0.0],
		"wood_bench": [0, "#a6825b", "#000000", Vector2.ONE, 0.65, 0.0, 0.0, 0.0, 0.0],
		"trolley_top": [0, "#e6ecea", "#000000", Vector2.ONE, 0.35, 0.0, 0.0, 0.0, 0.0],
		"fruit_orange": [0, "#e28c38", "#000000", Vector2.ONE, 0.65, 0.0, 0.0, 0.0, 0.0],
		"steel_hosp": [0, "#c6ccd0", "#000000", Vector2.ONE, 0.25, 0.0, 0.0, 0.0, 0.88],
		"brass_hosp": [0, "#c2984a", "#000000", Vector2.ONE, 0.32, 0.0, 0.0, 0.0, 0.8],
		"alu_frame": [0, "#b8c0c4", "#000000", Vector2.ONE, 0.3, 0.0, 0.0, 0.0, 0.72],
		# 合批目标白底材质
		"matte": [0, "#ffffff", "#000000", Vector2.ONE, 0.82, 0.0, 0.0, 0.0, 0.0],
		"shiny": [0, "#ffffff", "#000000", Vector2.ONE, 0.28, 0.0, 0.0, 0.0, 0.78],
	}
	extra_glow = {
		"hosp_tube": [1.8, "#e8f6f2"],
		"bulb_warm": [3.4, "#ffd592"],
		"led_red": [3.2, "#ff4838"],
		"led_blue": [2.8, "#58a8ff"],
	}


# ======================================================================
# 建筑外壳与天花剖面
# ======================================================================

func _shell() -> void:
	bx("slab_hosp", -0.25, W + 0.25, -0.32, 0.0, ZB - 0.3, ZF)
	bx("concrete", -0.22, W + 0.22, -1.55, -0.32, ZB - 0.22, ZF - 0.06)
	bx("slab_hosp", -0.25, W + 0.25, -0.02, 0.05, ZF - 0.04, ZF + 0.04)
	# 屋顶剖面与压顶
	bx("hosp_wall", -0.22, W + 0.22, CEIL, ROOF, ZB - 0.3, ZF)
	bx("slab_hosp", -0.25, W + 0.25, ROOF, ROOF + 0.08, ZB - 0.32, ZF + 0.05)
	bx("slab_hosp", -0.22, W + 0.22, ROOF + 0.08, ROOF + 0.38, ZB - 0.3, ZB - 0.1)
	# 左右外山墙
	bx("hosp_wall", -0.22, 0.0, 0.0, CEIL, ZB - 0.25, ZF - 0.05)
	bx("hosp_wall_warm", W, W + 0.22, 0.0, CEIL, ZB - 0.25, ZF - 0.05)
	# 区域分隔短垛与过梁（保留前侧通透走道，绝不遮挡人物）
	for dx: float in [9.5, 19.0]:
		bx("hosp_wall", dx - 0.11, dx + 0.11, 0.0, CEIL, ZB - 0.25, -1.85)
		bx("hosp_wall", dx - 0.11, dx + 0.11, 2.72, CEIL, -1.85, ZF - 0.05)
		bx("alu_frame", dx - 0.12, dx + 0.12, 0.0, 2.72, -1.88, -1.82)
	# 吊顶荧光灯槽
	for tx: float in [2.2, 6.2, 11.8, 15.1, 21.8, 25.4]:
		bx("hosp_tube", tx - 0.65, tx + 0.65, CEIL - 0.035, CEIL, -1.45, -1.25)


# ======================================================================
# lobby (0..9.5)：明亮挂号大厅、玻璃窗口、候诊长椅与出口路牌
# ======================================================================

func _lobby() -> void:
	bx("hosp_floor", 0.0, 9.5, -0.02, 0.008, ZB, ZF)
	bx("hosp_wall", 0.0, 9.5, 1.28, CEIL, ZB - 0.22, ZB)
	bx("hosp_wain", 0.0, 9.5, 0.0, 1.28, ZB - 0.22, ZB + 0.015)
	bx("slab_hosp", 0.0, 9.5, 0.0, 0.11, ZB, ZB + 0.03)
	bx("wood_bench", 0.0, 9.5, 1.26, 1.32, ZB, ZB + 0.035)

	# ← 出门 (to_park = 0.6) 玻璃大门（透明玻璃片在 _glass_panes 中挂上）
	bx("alu_frame", 0.18, 1.62, 0.0, 2.66, ZB, ZB + 0.06)
	bx("steel_hosp", 0.82, 0.86, 0.95, 1.35, ZB + 0.05, ZB + 0.09)
	bx("steel_hosp", 0.94, 0.98, 0.95, 1.35, ZB + 0.05, ZB + 0.09)
	# 红十字标识 + 「← 出门」挂牌
	bx("paper", 0.66, 1.14, 2.98, 3.46, ZB + 0.01, ZB + 0.04)
	bx("red_cross", 0.84, 0.96, 3.06, 3.38, ZB + 0.04, ZB + 0.055)
	bx("red_cross", 0.74, 1.06, 3.16, 3.28, ZB + 0.04, ZB + 0.055)
	bx("sign_green", 0.28, 1.48, 2.68, 2.94, ZB + 0.08, ZB + 0.12)
	_label("← 出门", Vector3(0.88, 2.81, ZB + 0.14), 0.0046, Color("#f4f6f2"))

	# → 坐车回家 (to_street = 3.2) 指示牌与候诊长椅
	cyl("alu_frame", Vector3(3.2, 0.0, -2.05), 0.032, 0.028, 2.38, 8)
	bx("sign_green", 2.52, 3.88, 2.02, 2.34, -2.08, -2.02)
	_label("→ 坐车回家", Vector3(3.2, 2.18, -2.0), 0.0045, Color("#f4f6f2"))
	_lobby_bench(1.95, 3.65, -1.62)
	# 门诊须知公告牌
	bx("alu_frame", 2.05, 3.25, 1.48, 2.32, ZB, ZB + 0.03)
	bx("paper", 2.11, 3.19, 1.54, 2.26, ZB + 0.025, ZB + 0.038)
	_label("门诊须知", Vector3(2.65, 2.1, ZB + 0.05), 0.0036, Color("#2c6b56"))

	# 玻璃挂号窗口（hosp_queue = 5.2，横跨 4.1..8.15）
	bx("hosp_tile", 4.05, 8.18, 0.0, 1.02, -2.18, -1.92)
	bx("slab_hosp", 3.98, 8.24, 1.02, 1.08, -2.22, -1.8)
	# 窗口上方灯箱门头
	bx("sign_green", 4.02, 8.2, 2.36, 2.74, -2.05, -1.9)
	var win_titles: Array = ["1 挂号", "2 收费", "3 取药"]
	for i: int in 3:
		var wx0: float = 4.12 + float(i) * 1.34
		var wx_mid: float = wx0 + 0.62
		_label(str(win_titles[i]), Vector3(wx_mid, 2.55, -1.88), 0.0044, Color("#f5f7f2"))
		# 窗口铝框与传单口边框（透明玻璃片在 _ward_curtains 中挂上）
		bx("alu_frame", wx0, wx0 + 1.24, 2.28, 2.36, -2.0, -1.96)
		bx("alu_frame", wx0, wx0 + 0.06, 1.08, 2.36, -2.0, -1.96)
		bx("alu_frame", wx0 + 1.18, wx0 + 1.24, 1.08, 2.36, -2.0, -1.96)
		bx("hosp_wall", wx0 + 0.06, wx0 + 0.38, 1.08, 1.34, -2.0, -1.96)
		bx("hosp_wall", wx0 + 0.86, wx0 + 1.18, 1.08, 1.34, -2.0, -1.96)
		# 窗口里头的办公桌与纸堆
		bx("wood_bench", wx0 + 0.1, wx0 + 1.14, 0.72, 0.76, -2.68, -2.22)
		bx("paper", wx0 + 0.22, wx0 + 0.48, 0.76, 0.84, -2.5, -2.3)
	# 排队引导金属栏杆（不堵 Z=0 动线）
	for qx: float in [4.55, 5.85]:
		cyl("steel_hosp", Vector3(qx, 0.0, -1.25), 0.025, 0.022, 0.86, 6)
		cyl("steel_hosp", Vector3(qx, 0.0, -1.25), 0.11, 0.11, 0.02, 8)
	tube("chair_blue", PackedVector3Array([Vector3(4.55, 0.76, -1.25), Vector3(5.85, 0.76, -1.25)]), 0.016, 6)
	# 大厅东侧连排候诊蓝椅
	_wait_chairs(8.35, -1.55)


func _lobby_era_monitors() -> void:
	# 年代细节：早年挂号台里是老式大脑袋 CRT，少年起换成液晶薄屏
	var crt_grp := Node3D.new()
	add_child(crt_grp)
	_begin()
	for i: int in 3:
		var mx: float = 4.74 + float(i) * 1.34
		bx("paper", mx - 0.18, mx + 0.18, 0.76, 1.12, -2.62, -2.3)
		bx("screen_hosp", mx - 0.14, mx + 0.14, 0.82, 1.06, -2.3, -2.29)
	_commit(crt_grp, false)
	_era_nodes.append([crt_grp, 0, 1])

	var lcd_grp := Node3D.new()
	add_child(lcd_grp)
	_begin()
	for i: int in 3:
		var mx: float = 4.74 + float(i) * 1.34
		bx("steel_hosp", mx - 0.04, mx + 0.04, 0.76, 0.9, -2.52, -2.48)
		bx("screen_hosp", mx - 0.22, mx + 0.22, 0.9, 1.18, -2.51, -2.48)
	_merge_batches(MERGE)
	_commit(lcd_grp, false)
	_era_nodes.append([lcd_grp, 2, 4])


func _lobby_bench(x0: float, x1: float, z: float) -> void:
	for sx: float in [x0 + 0.18, x1 - 0.18]:
		bx("steel_hosp", sx - 0.03, sx + 0.03, 0.0, 0.44, z - 0.18, z + 0.18)
		bx("steel_hosp", sx - 0.03, sx + 0.03, 0.44, 0.82, z - 0.2, z - 0.14)
	for sy: int in 3:
		bx("wood_bench", x0, x1, 0.43, 0.47, z - 0.14 + float(sy) * 0.13, z - 0.06 + float(sy) * 0.13)
	bx("wood_bench", x0, x1, 0.62, 0.8, z - 0.18, z - 0.14)


func _wait_chairs(cx: float, z: float) -> void:
	bx("steel_hosp", cx - 0.72, cx + 0.72, 0.34, 0.38, z - 0.03, z + 0.03)
	for lx: float in [cx - 0.64, cx + 0.64]:
		bx("steel_hosp", lx - 0.025, lx + 0.025, 0.0, 0.36, z - 0.2, z + 0.2)
	for i: int in 3:
		var sx: float = cx - 0.48 + float(i) * 0.48
		bx("chair_blue", sx - 0.19, sx + 0.19, 0.38, 0.44, z - 0.18, z + 0.18)
		bx("chair_blue", sx - 0.19, sx + 0.19, 0.44, 0.82, z - 0.2, z - 0.15)


# ======================================================================
# ward_hall (9.5..19.0)：浅绿墙裙走廊、长椅、门牌与尽头开水房
# ======================================================================

func _ward_hall() -> void:
	bx("hosp_floor", 9.5, 19.0, -0.02, 0.008, ZB, ZF)
	bx("hosp_wall", 9.5, 16.5, 1.32, CEIL, ZB - 0.22, ZB)
	bx("hosp_wain", 9.5, 16.5, 0.0, 1.32, ZB - 0.22, ZB + 0.015)
	bx("slab_hosp", 9.5, 19.0, 0.0, 0.11, ZB, ZB + 0.03)
	# 走廊连续防撞扶手
	bx("wood_bench", 9.65, 16.45, 0.88, 0.94, ZB + 0.03, ZB + 0.09)
	bx("steel_hosp", 9.65, 16.45, 1.31, 1.35, ZB + 0.01, ZB + 0.035)
	# 两张走廊长椅（给 nurse = 14.6、porter = 10.9 留足走道）
	_lobby_bench(10.05, 11.4, -1.68)
	_lobby_bench(13.25, 14.55, -1.68)
	# 轻巧不锈钢医用推车（静靠后侧）
	bx("trolley_top", 10.7, 11.35, 0.72, 0.76, -2.38, -1.98)
	bx("trolley_top", 10.7, 11.35, 0.26, 0.3, -2.38, -1.98)
	for lx: float in [10.74, 11.31]:
		for lz: float in [-2.34, -2.02]:
			bx("steel_hosp", lx - 0.018, lx + 0.018, 0.0, 0.76, lz - 0.018, lz + 0.018)
	cyl("sheet_white", Vector3(10.95, 0.76, -2.18), 0.1, 0.11, 0.12, 8)
	# 两扇病房木门与门牌号「301」「302」
	var doors: Array = [[12.15, "301"], [15.62, "302"]]
	for d: Array in doors:
		var dx: float = float(d[0])
		bx("alu_frame", dx - 0.52, dx + 0.52, 0.0, 2.28, ZB, ZB + 0.04)
		bx("hosp_wall_warm", dx - 0.45, dx + 0.45, 0.02, 2.2, ZB + 0.03, ZB + 0.065)
		bx("glass_hosp", dx - 0.14, dx + 0.14, 1.32, 1.88, ZB + 0.06, ZB + 0.072)
		bx("steel_hosp", dx + 0.3, dx + 0.36, 0.98, 1.06, ZB + 0.065, ZB + 0.1)
		bx("sign_green", dx - 0.22, dx + 0.22, 2.38, 2.58, ZB + 0.03, ZB + 0.06)
		_label(str(d[1]), Vector3(dx, 2.48, ZB + 0.075), 0.0044, Color("#f4f6f2"))
	# 消防栓箱与圆挂钟
	bx("red_cross", 13.72, 14.12, 0.96, 1.56, ZB, ZB + 0.08)
	cyl("alu_frame", Vector3(14.6, 2.75, ZB + 0.02), 0.22, 0.22, 0.04, 14)
	cyl("paper", Vector3(14.6, 2.75, ZB + 0.055), 0.19, 0.19, 0.015, 14)

	# --- 开水房（16.5..18.9，白瓷砖壁面 + 不锈钢热水箱 + 白气）---
	bx("hosp_tile", 16.5, 18.9, 0.0, CEIL, ZB - 0.22, ZB)
	bx("hosp_wall", 16.44, 16.58, 0.0, CEIL, ZB, -1.9)
	bx("sign_green", 17.08, 18.28, 2.58, 2.9, ZB + 0.05, ZB + 0.1)
	_label("开水房", Vector3(17.68, 2.74, ZB + 0.12), 0.0052, Color("#f5f7f2"))
	# 热水箱底座与不锈钢箱体
	bx("hosp_tile", 17.28, 18.42, 0.0, 0.84, -2.65, -1.92)
	bx("steel_hosp", 17.34, 18.36, 0.84, 0.92, -2.62, -1.88)
	bx("steel_hosp", 17.46, 18.24, 0.92, 2.02, -2.58, -2.02)
	bx("alu_frame", 17.42, 18.28, 2.02, 2.1, -2.6, -1.98)
	# 双龙头（红开水/蓝温水）与指示灯
	bx("led_red", 17.62, 17.7, 1.72, 1.78, -2.02, -2.0)
	bx("led_blue", 17.78, 17.86, 1.72, 1.78, -2.02, -2.0)
	tube("red_cross", PackedVector3Array([Vector3(17.66, 1.24, -2.02), Vector3(17.66, 1.24, -1.9), Vector3(17.66, 1.15, -1.9)]), 0.02, 6)
	tube("brass_hosp", PackedVector3Array([Vector3(18.02, 1.24, -2.02), Vector3(18.02, 1.24, -1.9), Vector3(18.02, 1.15, -1.9)]), 0.02, 6)
	# 台上两只旧保温瓶
	cyl("chair_blue", Vector3(17.38, 0.92, -2.14), 0.065, 0.055, 0.28, 8)
	cyl("red_cross", Vector3(18.32, 0.92, -2.18), 0.065, 0.055, 0.28, 8)


func _boiler_steam() -> void:
	# 轻量柔和的白气球团：从热水箱上方与龙头口缓缓升起、散开、淡出
	for i: int in 8:
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.96, 0.98, 0.99, 0.36)
		var mi := MeshInstance3D.new()
		mi.mesh = Kit.ellipsoid(Vector3(0.14, 0.12, 0.12), 10, 8)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var start_x: float = 17.66 + (0.28 if i % 2 == 0 else 0.0) + _rng.randf_range(-0.1, 0.1)
		var start := Vector3(start_x, 2.08 if i < 6 else 1.22, -2.26 if i < 6 else -1.9)
		mi.position = start
		add_child(mi)
		_steams.append([mi, mat, start, float(i) * 0.42, 3.2 + float(i % 3) * 0.45])


# ======================================================================
# ward (19.0..28.0)：安静透亮的河景三床病房 + 陪床折叠椅（核心）
# ======================================================================

func _ward() -> void:
	bx("hosp_lino", 19.0, W, -0.02, 0.008, ZB, ZF)
	# 后墙挖出朝河大窗洞（19.8..27.2, 0.95..2.98）
	var win_holes: Array = [Rect2(19.85, 0.95, 7.3, 2.02)]
	wall("hosp_wall_warm", 19.0, W, 0.0, CEIL, ZB, 0.22, win_holes)
	bx("hosp_wain", 19.0, W, 0.0, 0.95, ZB, ZB + 0.015)
	bx("slab_hosp", 19.75, 27.25, 0.9, 0.96, ZB - 0.18, ZB + 0.08)
	# 大窗铝合金边框与竖棂
	bx("alu_frame", 19.85, 27.15, 0.95, 1.0, ZB - 0.12, ZB - 0.04)
	bx("alu_frame", 19.85, 27.15, 2.92, 2.98, ZB - 0.12, ZB - 0.04)
	for mx: float in [19.85, 21.68, 23.5, 25.32, 27.12]:
		bx("alu_frame", mx - 0.03, mx + 0.03, 0.95, 2.98, ZB - 0.12, ZB - 0.04)
	bx("alu_frame", 19.85, 27.15, 2.28, 2.33, ZB - 0.11, ZB - 0.05)

	# 三张安静的病床（headboard 靠后墙，留出 Z=0 宽敞通道）
	var bed_xs: Array = [20.55, 24.18, 26.72]
	for bi: int in 3:
		_hospital_bed(float(bed_xs[bi]))
	# 两道淡蓝隔帘轨道与垂挂隔帘（微收拢不挡人）
	for cx: float in [21.95, 25.45]:
		tube("steel_hosp", PackedVector3Array([Vector3(cx, 2.86, -2.68), Vector3(cx, 2.86, -0.78)]), 0.015, 6)
		bx("curtain_blue", cx - 0.025, cx + 0.025, 0.56, 2.84, -2.66, -1.86)
		bx("curtain_blue", cx - 0.03, cx + 0.03, 0.54, 2.84, -2.68, -2.42)
	# 床头输液架（静立于二床旁）
	cyl("steel_hosp", Vector3(24.92, 0.0, -2.18), 0.02, 0.015, 1.98, 6)
	bx("steel_hosp", 24.78, 25.06, 0.02, 0.05, -2.2, -2.16)
	bx("glass_hosp", 24.84, 24.92, 1.72, 1.88, -2.22, -2.14)

	# 床头小柜与橘子、搪瓷杯
	for lx: float in [21.25, 24.88]:
		bx("trolley_top", lx - 0.22, lx + 0.22, 0.0, 0.68, -2.62, -2.16)
		bx("wood_bench", lx - 0.2, lx + 0.2, 0.44, 0.64, -2.16, -2.14)
	cyl("sheet_white", Vector3(21.2, 0.68, -2.35), 0.045, 0.048, 0.1, 8)
	cyl("fruit_orange", Vector3(24.86, 0.68, -2.32), 0.045, 0.038, 0.068, 8)
	cyl("fruit_orange", Vector3(24.95, 0.68, -2.28), 0.042, 0.036, 0.062, 8)
	# 二床正上方的暖黄小壁灯（柔和照亮陪床折叠椅）
	bx("alu_frame", 23.8, 24.55, 2.02, 2.1, ZB, ZB + 0.08)
	bx("bulb_warm", 23.86, 24.49, 1.99, 2.03, ZB + 0.01, ZB + 0.07)

	# --- 重点突出：陪床折叠椅（ward_chair = 23.3）---
	_escort_folding_chair(23.18, -0.78)


func _hospital_bed(cx: float) -> void:
	# 白色铁管床架与床头/床尾护栏
	bx("steel_hosp", cx - 0.46, cx + 0.46, 0.0, 0.92, -2.62, -2.56)
	bx("steel_hosp", cx - 0.46, cx + 0.46, 0.0, 0.68, -0.94, -0.88)
	bx("alu_frame", cx - 0.44, cx + 0.44, 0.36, 0.44, -2.58, -0.9)
	# 床垫、白床单、淡蓝被子、略垫高的白枕
	bx("sheet_white", cx - 0.42, cx + 0.42, 0.44, 0.62, -2.54, -0.94)
	bx("blanket_pale", cx - 0.43, cx + 0.43, 0.56, 0.66, -1.98, -0.94)
	bc("sheet_white", Vector3(cx, 0.68, -2.28), Vector3(0.56, 0.14, 0.34), 0.0, deg_to_rad(14.0))


func _escort_folding_chair(cx: float, cz: float) -> void:
	# 全图灵魂道具：斜摆向二床的陪床折叠椅，略带旧帆布暖色，在清冷病房里格外温厚
	var yaw := 0.24
	var b := Basis(Vector3.UP, yaw)
	var base := Vector3(cx, 0.0, cz)
	# 交叉 X 型金属折叠管腿
	for side: float in [-0.24, 0.24]:
		tube("steel_hosp", PackedVector3Array([base + b * Vector3(side, 0.02, -0.22), base + b * Vector3(side, 0.44, 0.2)]), 0.017, 6)
		tube("steel_hosp", PackedVector3Array([base + b * Vector3(side, 0.02, 0.2), base + b * Vector3(side, 0.44, -0.22)]), 0.017, 6)
		tube("steel_hosp", PackedVector3Array([base + b * Vector3(side, 0.42, -0.2), base + b * Vector3(side, 0.88, -0.28)]), 0.017, 6)
		# 扶手
		Kit.box_into(_tool("alu_frame"), Vector3(0.04, 0.03, 0.38), Transform3D(b, base + b * Vector3(side, 0.62, -0.02)))
	# 暖黄旧帆布坐垫与靠背（让人一眼就记住这把椅子）
	Kit.box_into(_tool("escort_canvas"), Vector3(0.49, 0.055, 0.42), Transform3D(b, base + b * Vector3(0.0, 0.45, -0.01)))
	Kit.box_into(_tool("escort_canvas"), Vector3(0.49, 0.26, 0.055), Transform3D(b * Basis(Vector3.RIGHT, deg_to_rad(-12.0)), base + b * Vector3(0.0, 0.74, -0.24)))
	# 椅背上搭着一条陪夜折叠的浅色薄毯（无字，安静讲故事）
	Kit.box_into(_tool("blanket_pale"), Vector3(0.28, 0.22, 0.04), Transform3D(b * Basis(Vector3.RIGHT, deg_to_rad(-12.0)), base + b * Vector3(0.11, 0.75, -0.275)))
	Kit.box_into(_tool("blanket_pale"), Vector3(0.28, 0.16, 0.04), Transform3D(b * Basis(Vector3.RIGHT, deg_to_rad(-12.0)), base + b * Vector3(0.11, 0.76, -0.205)))


func _ward_curtains() -> void:
	# 透明玻璃片：挂号大厅大门 + 三个挂号窗口（看得见窗内办公桌与电脑）
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.76, 0.87, 0.91, 0.22)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.roughness = 0.06
	gm.metallic_specular = 0.88
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var panes: Array = [
		[0.57, 1.105, ZB + 0.03, 0.62, 2.09],
		[1.23, 1.105, ZB + 0.03, 0.62, 2.09],
		[0.9, 2.395, ZB + 0.03, 1.28, 0.37],
	]
	for i: int in 3:
		var wx0: float = 4.12 + float(i) * 1.34
		panes.append([wx0 + 0.62, 1.81, -1.98, 1.12, 0.94])
	for pn: Array in panes:
		var pmi := MeshInstance3D.new()
		var pbm := BoxMesh.new()
		pbm.size = Vector3(float(pn[3]), float(pn[4]), 0.02)
		pmi.mesh = pbm
		pmi.material_override = gm
		pmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		pmi.position = Vector3(float(pn[0]), float(pn[1]), float(pn[2]))
		add_child(pmi)
	# 朝河大窗两侧微微随风摆动的白纱帘
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.98, 0.98, 0.96, 0.68)
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.roughness = 0.9
	cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var specs: Array = [[20.08, -2.58, 0.2], [26.92, -2.58, 1.5]]
	for sp: Array in specs:
		var mi := MeshInstance3D.new()
		var bm := BoxMesh.new()
		bm.size = Vector3(0.44, 2.08, 0.03)
		mi.mesh = bm
		mi.material_override = cm
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.position = Vector3(float(sp[0]), 1.94, float(sp[1]))
		add_child(mi)
		_curtains.append([mi, 0.02, float(sp[2])])


func _river_outside() -> void:
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = WATER
	_water_mat.set_shader_parameter("deep", Color(0.10, 0.19, 0.26))
	_water_mat.set_shader_parameter("murk", Color(0.19, 0.29, 0.30))
	_water_mat.set_shader_parameter("bank_col", Color(0.18, 0.22, 0.23))
	_water_mat.set_shader_parameter("far_z", -31.0)
	_water_mat.set_shader_parameter("refl", 1.3)
	var pm := PlaneMesh.new()
	pm.size = Vector2(38.0, 26.0)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = _water_mat
	mi.position = Vector3(23.5, WY, -21.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# 对岸柔和剪影与树影（压在窗框中上部，留下河面与天空）
	_begin()
	bx("concrete", 6.0, 42.0, WY - 0.5, WY + 0.65, -34.0, -32.0)
	var fx := 10.0
	while fx < 36.0:
		var fw := _rng.randf_range(5.5, 8.5)
		var fh: float = WY + _rng.randf_range(3.2, 5.2)
		bx("plaster_far", fx, fx + fw, WY + 0.65, fh, -42.0, -36.5)
		bx("glass_far", fx + 0.6, fx + fw - 0.6, WY + 1.4, fh - 0.55, -36.48, -36.44, Color(_rng.randf(), _rng.randf(), _rng.randf()))
		fx += fw + _rng.randf_range(1.6, 3.2)
	_commit(self, false)


func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _ward_dust() -> void:
	# 病房窗前光束里缓慢浮动的暖金细尘（白天柔和可见，夜里随路灯值渐暗）
	for m_idx: int in 3:
		var dm := StandardMaterial3D.new()
		dm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		dm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		dm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		dm.albedo_color = Color(1.0, 0.93, 0.74, 0.42)
		_dust_mats.append(dm)
	var mote_mesh := Kit.ellipsoid(Vector3(0.022, 0.022, 0.022), 6, 4)
	for i: int in 12:
		var mat_idx: int = i % 3
		var base := Vector3(
			_rng.randf_range(20.6, 26.2),
			_rng.randf_range(1.18, 2.68),
			_rng.randf_range(-2.42, -0.96)
		)
		var mi := _add_mesh(self, mote_mesh, _dust_mats[mat_idx], base)
		var sc: float = _rng.randf_range(0.75, 1.35)
		mi.scale = Vector3.ONE * sc
		_dust_motes.append([mi, base, _rng.randf() * TAU, _rng.randf_range(0.08, 0.18), _rng.randf_range(0.06, 0.14), mat_idx])


func _river_barge() -> void:
	# 病房窗外缓慢滑过的海河货驳/渡轮（Z = -27.5，紧贴水面 WY，仅自发光船灯无点光源）
	_barge = Node3D.new()
	_barge.position = Vector3(21.8, WY, -27.5)
	add_child(_barge)

	var hull_mat := Kit.mat(Color("#364552"), 0.72, 0.15)
	var deck_mat := Kit.mat(Color("#5b6166"), 0.85, 0.08)
	var cabin_mat := Kit.mat(Color("#ece6da"), 0.78, 0.0)
	var trim_mat := Kit.mat(Color("#3d6a88"), 0.65, 0.05)
	var tarp_mat := Kit.mat(Color("#8d7f6a"), 0.88, 0.0)
	var rail_mat := Kit.mat(Color("#cfd5d8"), 0.5, 0.25)

	var lamp_cabin := StandardMaterial3D.new()
	lamp_cabin.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp_cabin.albedo_color = Color("#ffdea0")
	_barge_lamp_mats.append(lamp_cabin)

	var lamp_nav := StandardMaterial3D.new()
	lamp_nav.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	lamp_nav.albedo_color = Color("#ffb866")
	_barge_lamp_mats.append(lamp_nav)

	# 船体与略抬高的船头（朝 +X 方向缓慢行驶）
	_add_mesh(_barge, Kit.box(Vector3(3.2, 0.48, 1.06)), hull_mat, Vector3(-0.1, 0.10, 0.0))
	_add_mesh(_barge, Kit.box(Vector3(0.68, 0.44, 0.86)), hull_mat, Vector3(1.62, 0.14, 0.0), Vector3(0.0, 0.0, 0.12))
	_add_mesh(_barge, Kit.box(Vector3(0.42, 0.36, 0.58)), hull_mat, Vector3(1.98, 0.18, 0.0), Vector3(0.0, 0.0, 0.20))
	_add_mesh(_barge, Kit.box(Vector3(3.3, 0.08, 1.12)), deck_mat, Vector3(-0.08, 0.36, 0.0))
	_add_mesh(_barge, Kit.box(Vector3(3.32, 0.08, 0.05)), trim_mat, Vector3(-0.08, 0.24, 0.54))
	# 货舱帆布盖板
	_add_mesh(_barge, Kit.box(Vector3(1.45, 0.32, 0.78)), tarp_mat, Vector3(0.68, 0.54, 0.0))
	_add_mesh(_barge, Kit.box(Vector3(1.38, 0.08, 0.70)), deck_mat, Vector3(0.68, 0.72, 0.0))
	# 驾驶舱与桅杆
	_add_mesh(_barge, Kit.box(Vector3(1.16, 0.66, 0.82)), cabin_mat, Vector3(-0.85, 0.72, 0.0))
	_add_mesh(_barge, Kit.box(Vector3(1.30, 0.08, 0.94)), trim_mat, Vector3(-0.85, 1.07, 0.0))
	_add_mesh(_barge, Kit.box(Vector3(0.05, 0.62, 0.05)), rail_mat, Vector3(-0.92, 1.40, 0.0))
	# 暖色船舱窗带与船头/桅杆小灯（仅自发光网格）
	_add_mesh(_barge, Kit.box(Vector3(0.86, 0.22, 0.04)), lamp_cabin, Vector3(-0.84, 0.78, 0.42))
	_add_mesh(_barge, Kit.box(Vector3(0.04, 0.22, 0.52)), lamp_cabin, Vector3(-0.26, 0.78, 0.0))
	_add_mesh(_barge, Kit.ellipsoid(Vector3(0.055, 0.055, 0.055), 8, 6), lamp_nav, Vector3(-0.92, 1.72, 0.0))
	_add_mesh(_barge, Kit.ellipsoid(Vector3(0.048, 0.048, 0.048), 8, 6), lamp_nav, Vector3(2.08, 0.42, 0.0))

	# 船尾柔和白色尾波
	var wake_mat := StandardMaterial3D.new()
	wake_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	wake_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wake_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	wake_mat.albedo_color = Color(0.90, 0.95, 0.98, 0.24)
	_barge_wake = _add_mesh(_barge, Kit.box(Vector3(2.2, 0.02, 0.72)), wake_mat, Vector3(-2.72, 0.04, 0.0))


func _seasonal_props() -> void:
	# --- 病房窗台玻璃花瓶（避开 x=21.68 / 23.5 竖棂，坐在 Y=0.96 窗台面上）---
	var vp := Vector3(22.55, 0.96, -2.79)
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.76, 0.90, 0.92, 0.44)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.08
	glass_mat.metallic_specular = 0.85
	var water_in := StandardMaterial3D.new()
	water_in.albedo_color = Color(0.58, 0.82, 0.88, 0.38)
	water_in.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	water_in.roughness = 0.05
	var st_vase := SurfaceTool.new()
	st_vase.begin(Mesh.PRIMITIVE_TRIANGLES)
	Kit.cyl_into(st_vase, Vector3(0.0, 0.0, 0.0), 0.052, 0.072, 0.14, 12)
	Kit.cyl_into(st_vase, Vector3(0.0, 0.14, 0.0), 0.072, 0.036, 0.10, 12)
	Kit.cyl_into(st_vase, Vector3(0.0, 0.24, 0.0), 0.036, 0.048, 0.05, 12)
	st_vase.generate_normals()
	_add_mesh(self, st_vase.commit(), glass_mat, vp)
	var st_w := SurfaceTool.new()
	st_w.begin(Mesh.PRIMITIVE_TRIANGLES)
	Kit.cyl_into(st_w, Vector3(0.0, 0.015, 0.0), 0.044, 0.062, 0.11, 10)
	st_w.generate_normals()
	_add_mesh(self, st_w.commit(), water_in, vp)

	# --- 床头柜二号上的白底蓝边搪瓷果盘（错开原有橘子与输液架）---
	var pp := Vector3(24.88, 0.68, -2.50)
	var enamel_w := Kit.mat(Color("#f4f2ea"), 0.26, 0.05)
	var enamel_rim := Kit.mat(Color("#36648b"), 0.32, 0.1)
	var st_plate := SurfaceTool.new()
	st_plate.begin(Mesh.PRIMITIVE_TRIANGLES)
	Kit.cyl_into(st_plate, Vector3(0.0, 0.0, 0.0), 0.078, 0.098, 0.022, 14)
	st_plate.generate_normals()
	_add_mesh(self, st_plate.commit(), enamel_w, pp)
	var st_rim := SurfaceTool.new()
	st_rim.begin(Mesh.PRIMITIVE_TRIANGLES)
	Kit.cyl_into(st_rim, Vector3(0.0, 0.020, 0.0), 0.098, 0.101, 0.008, 14)
	st_rim.generate_normals()
	_add_mesh(self, st_rim.commit(), enamel_rim, pp)

	# 季节共用材质
	var twig_mat := Kit.mat(Color("#4c382c"), 0.9)
	var stem_mat := Kit.mat(Color("#4b7840"), 0.82)
	var leaf_mat := Kit.mat(Color("#5d8c46"), 0.8)

	# 春：桃花枝 + 草莓/青梅果盘
	var spr := Node3D.new()
	add_child(spr)
	var pk_a := Kit.mat(Color("#f49cb5"), 0.72)
	var pk_b := Kit.mat(Color("#ffdce6"), 0.72)
	for br: Array in [[-0.08, 0.56, 0.02, -0.22], [0.02, 0.62, -0.02, 0.06], [0.10, 0.54, 0.03, 0.28]]:
		var bx_end: float = float(br[0])
		var by_end: float = float(br[1])
		var bz_end: float = float(br[2])
		var st_t := SurfaceTool.new()
		st_t.begin(Mesh.PRIMITIVE_TRIANGLES)
		Kit.tube_into(st_t, PackedVector3Array([vp + Vector3(0.0, 0.12, 0.0), vp + Vector3(bx_end * 0.45, 0.34, bz_end * 0.5), vp + Vector3(bx_end, by_end, bz_end)]), 0.007, 5)
		st_t.generate_normals()
		_add_mesh(spr, st_t.commit(), twig_mat, Vector3.ZERO)
		for k: int in 4:
			var frac: float = 0.42 + float(k) * 0.18
			var bpos := vp + Vector3(bx_end * frac + _rng.randf_range(-0.025, 0.025), 0.22 + (by_end - 0.22) * frac + _rng.randf_range(-0.015, 0.02), bz_end * frac + _rng.randf_range(-0.02, 0.02))
			_add_mesh(spr, Kit.ellipsoid(Vector3(0.026, 0.024, 0.022), 7, 5), pk_a if k % 2 == 0 else pk_b, bpos)
	_add_mesh(spr, Kit.ellipsoid(Vector3(0.036, 0.034, 0.036), 8, 6), Kit.mat(Color("#f2b2a4"), 0.55), pp + Vector3(-0.028, 0.048, -0.01))
	_add_mesh(spr, Kit.ellipsoid(Vector3(0.032, 0.030, 0.032), 8, 6), Kit.mat(Color("#88b868"), 0.48), pp + Vector3(0.030, 0.045, 0.012))
	_add_mesh(spr, Kit.ellipsoid(Vector3(0.028, 0.027, 0.028), 8, 6), Kit.mat(Color("#e86268"), 0.45), pp + Vector3(0.002, 0.044, -0.030))
	_season_nodes.append([spr, ["spring"]])

	# 夏：向日葵 + 西瓜角/樱桃果盘
	var sum := Node3D.new()
	add_child(sum)
	var sun_petal := Kit.mat(Color("#f6c93b"), 0.68)
	var sun_core := Kit.mat(Color("#4c301c"), 0.88)
	for sf: Array in [[-0.08, 0.54, 0.02], [0.06, 0.60, 0.04]]:
		var sx: float = float(sf[0])
		var sy: float = float(sf[1])
		var sz: float = float(sf[2])
		var st_s := SurfaceTool.new()
		st_s.begin(Mesh.PRIMITIVE_TRIANGLES)
		Kit.tube_into(st_s, PackedVector3Array([vp + Vector3(0.0, 0.10, 0.0), vp + Vector3(sx * 0.5, 0.34, sz * 0.5), vp + Vector3(sx, sy, sz)]), 0.010, 5)
		st_s.generate_normals()
		_add_mesh(sum, st_s.commit(), stem_mat, Vector3.ZERO)
		var head := vp + Vector3(sx, sy, sz + 0.015)
		_add_mesh(sum, Kit.ellipsoid(Vector3(0.085, 0.085, 0.024), 10, 6), sun_petal, head, Vector3(-0.18, 0.0, 0.0))
		_add_mesh(sum, Kit.ellipsoid(Vector3(0.046, 0.046, 0.028), 8, 6), sun_core, head + Vector3(0.0, 0.0, 0.012), Vector3(-0.18, 0.0, 0.0))
		_add_mesh(sum, Kit.ellipsoid(Vector3(0.048, 0.020, 0.026), 7, 5), leaf_mat, vp + Vector3(sx * 0.62, 0.38, sz + 0.02), Vector3(0.0, 0.0, -0.5 if sx < 0.0 else 0.5))
	_add_mesh(sum, Kit.box(Vector3(0.085, 0.036, 0.055)), Kit.mat(Color("#ea5250"), 0.55), pp + Vector3(-0.012, 0.042, 0.0), Vector3(0.0, 0.35, 0.0))
	_add_mesh(sum, Kit.box(Vector3(0.088, 0.012, 0.058)), Kit.mat(Color("#4c823d"), 0.6), pp + Vector3(-0.012, 0.024, 0.0), Vector3(0.0, 0.35, 0.0))
	_add_mesh(sum, Kit.ellipsoid(Vector3(0.022, 0.022, 0.022), 7, 5), Kit.mat(Color("#b82430"), 0.32), pp + Vector3(0.042, 0.040, -0.022))
	_add_mesh(sum, Kit.ellipsoid(Vector3(0.020, 0.020, 0.020), 7, 5), Kit.mat(Color("#cc2c36"), 0.32), pp + Vector3(0.034, 0.038, 0.024))
	_season_nodes.append([sum, ["summer"]])

	# 秋：金黄秋菊 + 秋梨/柿子果盘
	var aut := Node3D.new()
	add_child(aut)
	var ch_a := Kit.mat(Color("#e3a22e"), 0.72)
	var ch_b := Kit.mat(Color("#f4cf6a"), 0.72)
	var ch_c := Kit.mat(Color("#f6e7c2"), 0.76)
	for cf: Array in [[-0.09, 0.50, 0.03, 0], [0.0, 0.58, 0.01, 1], [0.09, 0.49, 0.04, 2]]:
		var cx: float = float(cf[0])
		var cy: float = float(cf[1])
		var cz: float = float(cf[2])
		var c_idx: int = int(cf[3])
		var st_c := SurfaceTool.new()
		st_c.begin(Mesh.PRIMITIVE_TRIANGLES)
		Kit.tube_into(st_c, PackedVector3Array([vp + Vector3(0.0, 0.11, 0.0), vp + Vector3(cx, cy, cz)]), 0.008, 5)
		st_c.generate_normals()
		_add_mesh(aut, st_c.commit(), stem_mat, Vector3.ZERO)
		var fmat: Material = ch_a if c_idx == 0 else (ch_b if c_idx == 1 else ch_c)
		_add_mesh(aut, Kit.ellipsoid(Vector3(0.056, 0.048, 0.052), 9, 7), fmat, vp + Vector3(cx, cy + 0.01, cz))
		_add_mesh(aut, Kit.ellipsoid(Vector3(0.032, 0.030, 0.032), 7, 5), ch_a if c_idx != 0 else ch_b, vp + Vector3(cx + 0.025, cy - 0.015, cz + 0.024))
	_add_mesh(aut, Kit.ellipsoid(Vector3(0.036, 0.044, 0.036), 8, 6), Kit.mat(Color("#d8a43b"), 0.46), pp + Vector3(-0.026, 0.054, -0.008))
	_add_mesh(aut, Kit.ellipsoid(Vector3(0.036, 0.028, 0.036), 8, 6), Kit.mat(Color("#e06828"), 0.44), pp + Vector3(0.032, 0.044, 0.012))
	_season_nodes.append([aut, ["autumn"]])

	# 冬：红腊梅枝 + 砂糖橘/红苹果果盘
	var win := Node3D.new()
	add_child(win)
	var plum_a := Kit.mat(Color("#b83230"), 0.62)
	var plum_b := Kit.mat(Color("#dc4c3f"), 0.60)
	var plum_c := Kit.mat(Color("#e6b65a"), 0.55)
	for wb: Array in [[-0.10, 0.56, 0.02], [0.01, 0.64, -0.01], [0.11, 0.52, 0.04]]:
		var wx: float = float(wb[0])
		var wy: float = float(wb[1])
		var wz: float = float(wb[2])
		var st_b := SurfaceTool.new()
		st_b.begin(Mesh.PRIMITIVE_TRIANGLES)
		Kit.tube_into(st_b, PackedVector3Array([vp + Vector3(0.0, 0.11, 0.0), vp + Vector3(wx * 0.4, 0.35, wz * 0.4), vp + Vector3(wx, wy, wz)]), 0.007, 5)
		st_b.generate_normals()
		_add_mesh(win, st_b.commit(), twig_mat, Vector3.ZERO)
		for k: int in 4:
			var frac: float = 0.46 + float(k) * 0.17
			var ppos := vp + Vector3(wx * frac + _rng.randf_range(-0.024, 0.024), 0.24 + (wy - 0.24) * frac + _rng.randf_range(-0.018, 0.022), wz * frac + _rng.randf_range(-0.018, 0.018))
			_add_mesh(win, Kit.ellipsoid(Vector3(0.022, 0.020, 0.020), 7, 5), plum_a if k % 2 == 0 else plum_b, ppos)
			if k == 2:
				_add_mesh(win, Kit.ellipsoid(Vector3(0.011, 0.011, 0.011), 6, 4), plum_c, ppos + Vector3(0.0, 0.0, 0.016))
	_add_mesh(win, Kit.ellipsoid(Vector3(0.036, 0.034, 0.036), 8, 6), Kit.mat(Color("#b83430"), 0.40), pp + Vector3(-0.026, 0.048, -0.008))
	_add_mesh(win, Kit.ellipsoid(Vector3(0.030, 0.026, 0.030), 8, 6), Kit.mat(Color("#eb8c2c"), 0.48), pp + Vector3(0.030, 0.042, 0.014))
	_add_mesh(win, Kit.ellipsoid(Vector3(0.028, 0.024, 0.028), 8, 6), Kit.mat(Color("#f0a238"), 0.48), pp + Vector3(0.014, 0.040, -0.028))
	_season_nodes.append([win, ["winter"]])


func set_season(season: String) -> void:
	super.set_season(season)
	for s in _season_nodes:
		(s[0] as Node3D).visible = (s[1] as Array).has(season)


func _add_lamps() -> void:
	# 严格 8 盏灯
	_add_lamp(Vector3(1.8, 3.1, -1.1), Color(0.95, 0.98, 0.96), 6.8, 1.35, 0.35)
	_add_lamp(Vector3(5.8, 2.8, -1.4), Color(0.98, 0.96, 0.90), 7.5, 1.55, 0.50)
	_add_lamp(Vector3(8.5, 3.1, -1.1), Color(0.94, 0.97, 0.95), 6.0, 1.20, 0.30)
	_add_lamp(Vector3(11.8, 3.1, -1.1), Color(0.93, 0.98, 0.94), 6.8, 1.35, 0.45)
	_add_lamp(Vector3(15.0, 3.1, -1.1), Color(0.93, 0.98, 0.94), 6.8, 1.35, 0.45)
	_add_lamp(Vector3(17.85, 2.55, -1.75), Color(1.0, 0.88, 0.68), 5.8, 1.30, 0.40)
	_add_lamp(Vector3(23.5, 2.05, -1.6), Color(1.0, 0.84, 0.58), 6.5, 1.65, 0.25)
	_add_lamp(Vector3(25.9, 3.1, -1.1), Color(0.94, 0.97, 1.0), 6.8, 1.25, 0.30)


func _quiet_shadows(n: Node) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if str(mi.name) in ["glass_hosp", "glass_far", "hosp_tube", "bulb_warm", "led_red", "led_blue", "hosp_floor", "hosp_lino", "hosp_tile"]:
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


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
	var lamp_on := 0.0
	if stage != null:
		var lo_v: Variant = stage.get("_lamp_on")
		if lo_v is float or lo_v is int:
			lamp_on = clampf(float(lo_v), 0.0, 1.0)
	# 开水房白气缓缓升腾、膨大并淡出
	for st in _steams:
		var mi: MeshInstance3D = st[0]
		var mat: StandardMaterial3D = st[1]
		var start: Vector3 = st[2]
		var ph: float = float(st[3])
		var dur: float = float(st[4])
		var u: float = fposmod(_t + ph, dur) / dur
		mi.position = start + Vector3(sin(_t * 1.4 + ph * 2.0) * (0.04 + u * 0.14), u * 1.15, cos(_t * 1.1 + ph) * 0.04)
		var sc: float = 0.65 + u * 1.45
		mi.scale = Vector3(sc, sc * 0.9, sc)
		var alpha: float = sin(u * PI) * 0.36
		mat.albedo_color = Color(0.96, 0.98, 0.99, alpha)
	# 病房白纱帘微摆
	for c in _curtains:
		var cmi: MeshInstance3D = c[0]
		var base_r: float = float(c[1])
		var cph: float = float(c[2])
		cmi.rotation.z = base_r + sin(_t * 0.95 + cph) * 0.036
	# 病房窗前光束暖尘缓缓浮动（夜里随 _lamp_on 渐暗）
	var mote_day: float = clampf(1.0 - lamp_on * 0.84, 0.10, 1.0)
	for m_idx: int in _dust_mats.size():
		var dm: StandardMaterial3D = _dust_mats[m_idx]
		var tw: float = 0.65 + 0.35 * sin(_t * 1.35 + float(m_idx) * 2.1)
		dm.albedo_color = Color(1.0, 0.93, 0.74, 0.44 * mote_day * tw)
	for m_item in _dust_motes:
		var mmi: MeshInstance3D = m_item[0]
		var mbase: Vector3 = m_item[1]
		var mph: float = float(m_item[2])
		var ampx: float = float(m_item[3])
		var ampy: float = float(m_item[4])
		mmi.position = mbase + Vector3(sin(_t * 0.45 + mph) * ampx, cos(_t * 0.36 + mph * 1.3) * ampy, sin(_t * 0.3 + mph) * 0.05)
	# 窗外海河货驳缓慢航行、随水微晃、黄昏夜里亮起暖黄船舱小灯
	if _barge != null:
		var bx_now: float = fposmod(21.8 - 9.0 + _t * 0.92, 29.0) + 9.0
		_barge.position = Vector3(bx_now, WY + sin(_t * 1.05) * 0.042, -27.5)
		_barge.rotation = Vector3(cos(_t * 0.72) * 0.01, 0.0, sin(_t * 0.88) * 0.014)
		if _barge_wake != null:
			_barge_wake.scale = Vector3(0.92 + 0.12 * sin(_t * 2.4), 1.0, 0.94 + 0.10 * cos(_t * 1.9))
		if _barge_lamp_mats.size() >= 2:
			var glow_k: float = lerpf(0.58, 1.35, lamp_on)
			(_barge_lamp_mats[0] as StandardMaterial3D).albedo_color = Color(1.0 * glow_k, 0.82 * glow_k, 0.46 * glow_k)
			(_barge_lamp_mats[1] as StandardMaterial3D).albedo_color = Color(1.0 * glow_k, 0.68 * glow_k, 0.32 * glow_k)
	# 同步窗外海河天色（兼容 ProceduralSkyMaterial 与 PR #128 ShaderMaterial）
	if stage != null and _water_mat != null:
		var sk_v: Variant = stage.get("sky")
		if sk_v is ProceduralSkyMaterial:
			var sk: ProceduralSkyMaterial = sk_v as ProceduralSkyMaterial
			_water_mat.set_shader_parameter("sky_hor", sk.sky_horizon_color)
			_water_mat.set_shader_parameter("sky_top", sk.sky_top_color)
		elif sk_v is ShaderMaterial:
			var skm: ShaderMaterial = sk_v as ShaderMaterial
			var hor_v: Variant = skm.get_shader_parameter("horizon")
			var top_v: Variant = skm.get_shader_parameter("zenith")
			if hor_v is Color:
				_water_mat.set_shader_parameter("sky_hor", hor_v as Color)
			if top_v is Color:
				_water_mat.set_shader_parameter("sky_top", top_v as Color)
		else:
			var sm_v: Variant = stage.get("sky_mat")
			if sm_v is ShaderMaterial:
				var sm: ShaderMaterial = sm_v as ShaderMaterial
				var hor_v2: Variant = sm.get_shader_parameter("horizon")
				var top_v2: Variant = sm.get_shader_parameter("zenith")
				if hor_v2 is Color:
					_water_mat.set_shader_parameter("sky_hor", hor_v2 as Color)
				if top_v2 is Color:
					_water_mat.set_shader_parameter("sky_top", top_v2 as Color)
		var sd_v: Variant = stage.get("sun_dir")
		if sd_v is Vector3:
			_water_mat.set_shader_parameter("sun_dir", sd_v as Vector3)
