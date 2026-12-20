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
	_river_outside()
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
	# 同步窗外海河天色（空安全）
	if stage != null and _water_mat != null:
		var sk_v: Variant = stage.get("sky")
		if sk_v is ProceduralSkyMaterial:
			var sk: ProceduralSkyMaterial = sk_v as ProceduralSkyMaterial
			_water_mat.set_shader_parameter("sky_hor", sk.sky_horizon_color)
			_water_mat.set_shader_parameter("sky_top", sk.sky_top_color)
		var sd_v: Variant = stage.get("sun_dir")
		if sd_v is Vector3:
			_water_mat.set_shader_parameter("sun_dir", sd_v as Vector3)
