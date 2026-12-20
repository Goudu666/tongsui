extends "res://scripts/world3d/set3d.gd"
## 出租屋（content/maps/rental.yaml，宽 19.2 米）的实时 3D：局促却暖灯常亮的外地合租楼层。
## 严格对齐 rental.yaml 的区域、出口、点位横坐标（100 世界像素 = 1 米，人走线 Z = 0，地面 Y = 0）：
##   - rent_room (0..10.0)：十平温馨小屋——铁架床（rent_bed 2.6）、折叠餐桌（rent_table 4.8）、暖黄台灯书桌与书堆（rent_desk 7.0）、
##     墙面小镜子；窗外紧贴对面另一栋楼的墙与夜里亮起的格子窗。
##   - rent_hall (10.0..19.2)：狭窄合用走廊、洗漱台脸盆架（rent_basin 11.5）、四灶眼公用厨房（rent_stove 15.0，贴四户门牌号小签与冒气小锅）、
##     墙上随年代越来越多的挂钩（_era_nodes）、出门门框（to_away 18.8）。

const W := 19.2
const ZB := -2.65      ## 后墙内皮
const ZF := 1.0        ## 正面剖切线
const CEIL := 3.68     ## 比新家矮一截的屋顶底面（更显局促温热）
const ROOF := 3.92
const MAX_LAMPS := 8

const MERGE := {
	"quilt_plaid": "matte",
	"pillow_soft": "matte",
	"cardboard": "matte",
	"basin_red": "matte",
	"basin_blue": "matte",
	"towel_pale": "matte",
	"hall_wain": "matte",
	"book_r1": "matte",
	"book_r2": "matte",
	"book_r3": "matte",
	"lamp_amber": "matte",
	"pot_green": "matte",
	"sticker_y": "matte",
	"sticker_b": "matte",
	"sticker_w": "matte",
	"door_old": "matte",
	"iron_bed": "shiny",
	"pot_alu": "shiny",
	"hook_metal": "shiny",
}

var _steams: Array = []         ## [MeshInstance3D, StandardMaterial3D, 起点, 相位, 周期]
var _mug_steams: Array = []     ## [MeshInstance3D, StandardMaterial3D, 起点, 相位, 周期]
var _curtains: Array = []       ## [MeshInstance3D, 基准旋转 Z, 相位]
var _laundry: Array = []        ## [Node3D, 基准 X 摆角, 相位, 振幅]
var _opp_glows: Array = []      ## [StandardMaterial3D, 基准色, 相位, 速率]
var _season_nodes: Array = []   ## [Node3D, 适用季节数组]
var _cur_season := "spring"
var _fan_head: Node3D
var _fan_blades: Node3D
var _coil_ember_mat: StandardMaterial3D
var _heater_mats: Array = []    ## [StandardMaterial3D]（电暖器发光管，仅自发光无点光源）
var _t := 0.0


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 20261223
	look = p_look
	_materials()
	# 屋里和走廊全部登记为防雨雪敞口剖面（open_dry 索引先 append 再调 _dry）
	open_dry.append(_dry_lo.size())
	_dry(Vector3(-0.2, -0.05, ZB - 0.35), Vector3(10.0, CEIL + 0.05, ZF + 0.25))
	open_dry.append(_dry_lo.size())
	_dry(Vector3(10.0, -0.05, ZB - 0.35), Vector3(19.4, CEIL + 0.05, ZF + 0.25))
	_begin()
	_shell()
	_rent_room()
	_rent_hall()
	_merge_batches(MERGE)
	_commit(self)
	_hall_hooks_era()
	_opposite_building()
	_opp_glow_breath()
	_balcony_laundry()
	_room_curtain()
	_desk_mug_steam()
	_pot_steam()
	_seasonal_props()
	_add_lamps()
	_quiet_shadows(self)
	set_look(look)
	set_season(season)


func _materials() -> void:
	extra_mats = {
		"rent_wall": [6, "#e8e0cf", "#000000", Vector2.ONE, 0.94, 0.45, 0.38, 0.06, 0.0],
		"hall_wall": [6, "#d4cec0", "#000000", Vector2.ONE, 0.95, 0.52, 0.52, 0.07, 0.0],
		"rent_floor": [10, "#9f7f5a", "#785c3c", Vector2(0.12, 1.1), 0.72, 0.75, 0.28, 0.12, 0.0],
		"hall_floor": [2, "#8f8b83", "#6d6961", Vector2(0.42, 0.42), 0.85, 0.65, 0.45, 0.09, 0.0],
		"kitchen_tile": [2, "#e0dcd0", "#a69e90", Vector2(0.2, 0.2), 0.42, 0.5, 0.42, 0.08, 0.0],
		"opp_wall": [2, "#aaa398", "#888278", Vector2(0.32, 0.18), 0.9, 0.6, 0.5, 0.08, 0.0],
		"mirror_glass": [0, "#b8c6cc", "#000000", Vector2.ONE, 0.06, 0.0, 0.0, 0.0, 0.82],
		"glass_far": [8, "#2b3640", "#000000", Vector2(1.0, 1.0), 0.14, 0.0, 0.0, 0.0, 0.0],
		"bulb_rent": [0, "#ffebba", "#000000", Vector2.ONE, 0.3, 0.0, 0.0, 0.0, 0.0],
		"gas_flame": [0, "#6ab8ff", "#000000", Vector2.ONE, 0.2, 0.0, 0.0, 0.0, 0.0],
		"tube_kit": [0, "#f6f2e2", "#000000", Vector2.ONE, 0.28, 0.0, 0.0, 0.0, 0.0],
		# 待合批实色（pattern == 0）
		"quilt_plaid": [0, "#9e6b58", "#000000", Vector2.ONE, 0.95, 0.0, 0.0, 0.0, 0.0],
		"pillow_soft": [0, "#eae4d6", "#000000", Vector2.ONE, 0.94, 0.0, 0.0, 0.0, 0.0],
		"cardboard": [0, "#b49164", "#000000", Vector2.ONE, 0.9, 0.0, 0.0, 0.0, 0.0],
		"basin_red": [0, "#c84a3e", "#000000", Vector2.ONE, 0.32, 0.0, 0.0, 0.0, 0.0],
		"basin_blue": [0, "#4e84a8", "#000000", Vector2.ONE, 0.32, 0.0, 0.0, 0.0, 0.0],
		"towel_pale": [0, "#dfd9cc", "#000000", Vector2.ONE, 0.95, 0.0, 0.0, 0.0, 0.0],
		"hall_wain": [0, "#75897d", "#000000", Vector2.ONE, 0.56, 0.0, 0.0, 0.0, 0.0],
		"book_r1": [0, "#4e6d8c", "#000000", Vector2.ONE, 0.82, 0.0, 0.0, 0.0, 0.0],
		"book_r2": [0, "#b65a46", "#000000", Vector2.ONE, 0.82, 0.0, 0.0, 0.0, 0.0],
		"book_r3": [0, "#cca84e", "#000000", Vector2.ONE, 0.82, 0.0, 0.0, 0.0, 0.0],
		"lamp_amber": [0, "#d89c4c", "#000000", Vector2.ONE, 0.48, 0.0, 0.0, 0.0, 0.0],
		"pot_green": [0, "#50784c", "#000000", Vector2.ONE, 0.8, 0.0, 0.0, 0.0, 0.0],
		"sticker_y": [0, "#e6c96a", "#000000", Vector2.ONE, 0.8, 0.0, 0.0, 0.0, 0.0],
		"sticker_b": [0, "#9abed4", "#000000", Vector2.ONE, 0.8, 0.0, 0.0, 0.0, 0.0],
		"sticker_w": [0, "#ede7d8", "#000000", Vector2.ONE, 0.8, 0.0, 0.0, 0.0, 0.0],
		"door_old": [0, "#4d6658", "#000000", Vector2.ONE, 0.58, 0.0, 0.0, 0.0, 0.25],
		"iron_bed": [0, "#383b40", "#000000", Vector2.ONE, 0.42, 0.0, 0.0, 0.0, 0.68],
		"pot_alu": [0, "#c8cccf", "#000000", Vector2.ONE, 0.26, 0.0, 0.0, 0.0, 0.86],
		"hook_metal": [0, "#a8acb0", "#000000", Vector2.ONE, 0.35, 0.0, 0.0, 0.0, 0.78],
		# 合批目标白底材质
		"matte": [0, "#ffffff", "#000000", Vector2.ONE, 0.82, 0.0, 0.0, 0.0, 0.0],
		"shiny": [0, "#ffffff", "#000000", Vector2.ONE, 0.28, 0.0, 0.0, 0.0, 0.78],
	}
	extra_glow = {
		"bulb_rent": [4.2, "#ffd186"],
		"gas_flame": [3.0, "#4aa8ff"],
		"tube_kit": [2.2, "#fff0cc"],
	}


# ======================================================================
# 剖面外壳
# ======================================================================

func _shell() -> void:
	bx("concrete", -0.22, W + 0.22, -0.26, 0.0, ZB - 0.28, ZF)
	bx("brick_grey", -0.2, W + 0.2, -1.45, -0.26, ZB - 0.22, ZF - 0.06)
	bx("concrete", -0.22, W + 0.22, -0.02, 0.04, ZF - 0.04, ZF + 0.04)
	# 屋顶剖面
	bx("rent_wall", -0.22, W + 0.22, CEIL, ROOF, ZB - 0.28, ZF)
	bx("concrete", -0.24, W + 0.24, ROOF, ROOF + 0.07, ZB - 0.3, ZF + 0.04)
	# 左右外墙
	bx("rent_wall", -0.22, 0.0, 0.0, CEIL, ZB - 0.25, ZF - 0.05)
	bx("hall_wall", W, W + 0.22, 0.0, CEIL, ZB - 0.25, ZF - 0.05)
	# 隔墙（rent_room | rent_hall）：保留前侧通道敞口，贴「402」小号牌
	bx("rent_wall", 9.88, 10.08, 0.0, CEIL, ZB - 0.25, -1.78)
	bx("rent_wall", 9.88, 10.08, 2.48, CEIL, -1.78, ZF - 0.05)
	bx("wood", 9.86, 10.1, 0.0, 2.48, -1.82, -1.74)
	bx("sticker_w", 10.08, 10.34, 2.02, 2.2, ZB + 0.01, ZB + 0.03)
	_label("402", Vector3(10.21, 2.11, ZB + 0.04), 0.0038, Color("#2f3430"))


# ======================================================================
# rent_room (0..10.0)：十平温馨出租屋 + 对窗老楼
# ======================================================================

func _rent_room() -> void:
	bx("rent_floor", 0.0, 9.9, -0.02, 0.008, ZB, ZF)
	# 后墙挖出正对着对面楼的窗户（3.88..5.78, 1.05..2.46）
	var holes: Array = [Rect2(3.88, 1.05, 1.9, 1.42)]
	wall("rent_wall", 0.0, 9.9, 0.0, CEIL, ZB, 0.22, holes)
	bx("wood", 0.0, 9.9, 0.0, 0.1, ZB, ZB + 0.02)
	# 老式铝合金窗框
	bx("hook_metal", 3.88, 5.78, 1.05, 1.09, ZB - 0.12, ZB - 0.04)
	bx("hook_metal", 3.88, 5.78, 2.43, 2.47, ZB - 0.12, ZB - 0.04)
	bx("hook_metal", 3.88, 3.92, 1.05, 2.47, ZB - 0.12, ZB - 0.04)
	bx("hook_metal", 5.74, 5.78, 1.05, 2.47, ZB - 0.12, ZB - 0.04)
	bx("hook_metal", 4.81, 4.85, 1.05, 2.47, ZB - 0.12, ZB - 0.04)
	bx("concrete", 3.8, 5.86, 0.99, 1.05, ZB - 0.2, ZB + 0.08)

	# 顶部拉线圆灯（简朴租房感）
	cyl("iron_bed", Vector3(4.2, 3.24, -1.1), 0.01, 0.01, CEIL - 3.24, 5)
	cyl("bulb_rent", Vector3(4.2, 3.12, -1.1), 0.09, 0.07, 0.14, 10)
	cyl("metal_white", Vector3(4.2, 3.26, -1.1), 0.22, 0.09, 0.06, 10)

	# 门口一侧简易挂衣架（x = 0.72）
	cyl("iron_bed", Vector3(0.72, 0.0, -2.0), 0.02, 0.016, 1.68, 6)
	bx("iron_bed", 0.56, 0.88, 0.0, 0.03, -2.02, -1.98)
	bx("quilt_plaid", 0.66, 0.8, 1.12, 1.56, -2.06, -1.94)

	# --- rent_bed (2.6)：铁架单人床 + 床底纸箱 ---
	bx("iron_bed", 1.56, 3.58, 0.0, 0.96, -2.56, -2.5)
	for lx: float in [1.58, 3.54]:
		bx("iron_bed", lx - 0.025, lx + 0.025, 0.0, 0.98, -2.56, -2.5)
		bx("iron_bed", lx - 0.025, lx + 0.025, 0.0, 0.72, -1.04, -0.98)
	bx("iron_bed", 1.56, 3.58, 0.62, 0.66, -1.04, -0.98)
	for bi: int in 4:
		var bx_s: float = 1.85 + float(bi) * 0.45
		bx("iron_bed", bx_s - 0.012, bx_s + 0.012, 0.44, 0.92, -2.55, -2.51)
	bx("pillow_soft", 1.62, 3.52, 0.34, 0.49, -2.5, -1.04)
	bx("quilt_plaid", 1.62, 3.52, 0.48, 0.56, -2.05, -1.02)
	bc("pillow_soft", Vector3(2.05, 0.55, -2.28), Vector3(0.54, 0.14, 0.32), 0.0, deg_to_rad(10.0))
	# 床底下塞着两只搬家留下的纸箱
	bx("cardboard", 1.88, 2.52, 0.008, 0.3, -2.2, -1.45)
	bx("cardboard", 2.66, 3.22, 0.008, 0.28, -2.18, -1.52)

	# --- rent_table (4.8)：小型折叠餐桌 ---
	bx("wood_light", 4.26, 5.34, 0.7, 0.735, -1.78, -1.08)
	for side: float in [4.46, 5.14]:
		tube("iron_bed", PackedVector3Array([Vector3(side, 0.0, -1.68), Vector3(side, 0.7, -1.18)]), 0.016, 6)
		tube("iron_bed", PackedVector3Array([Vector3(side, 0.0, -1.18), Vector3(side, 0.7, -1.68)]), 0.016, 6)
	for sx: float in [4.55, 5.05]:
		bx("wood_light", sx - 0.15, sx + 0.15, 0.4, 0.43, -2.02, -1.78)
		bx("iron_bed", sx - 0.12, sx + 0.12, 0.0, 0.4, -1.94, -1.9)
	# 桌上搪瓷碗与筷子筒
	cyl("pillow_soft", Vector3(4.68, 0.735, -1.38), 0.065, 0.095, 0.075, 10)
	cyl("basin_blue", Vector3(4.96, 0.735, -1.46), 0.04, 0.045, 0.1, 8)

	# --- rent_desk (7.0)：旧木书桌 + 书堆 + 暖黄台灯 ---
	bx("wood", 6.26, 7.74, 0.72, 0.76, -2.44, -1.7)
	bx("wood", 6.3, 6.66, 0.0, 0.72, -2.4, -1.74)
	bx("wood", 7.64, 7.7, 0.0, 0.72, -2.4, -1.74)
	# 书椅
	bx("wood_light", 6.76, 7.22, 0.43, 0.46, -1.66, -1.32)
	bx("wood_light", 6.76, 7.22, 0.46, 0.88, -1.36, -1.31)
	for lx2: float in [6.8, 7.18]:
		bx("wood_light", lx2 - 0.02, lx2 + 0.02, 0.0, 0.43, -1.64, -1.34)
	# 略微错落的书堆（深夜灯下读过的旧书）
	var books: Array = [
		[6.42, 0.76, 0.24, 0.055, "book_r1", 0.04],
		[6.43, 0.815, 0.22, 0.05, "book_r2", -0.06],
		[6.44, 0.865, 0.2, 0.048, "book_r3", 0.08],
		[6.42, 0.913, 0.22, 0.042, "book_r1", -0.03],
		[7.36, 0.76, 0.23, 0.05, "book_r3", -0.05],
		[7.38, 0.81, 0.2, 0.045, "book_r2", 0.09],
	]
	for bk: Array in books:
		bc(str(bk[4]), Vector3(float(bk[0]), float(bk[1]) + float(bk[3]) * 0.5, -2.14), Vector3(float(bk[2]), float(bk[3]), 0.17), float(bk[5]))
	# 暖黄台灯（出租屋夜里最暖的那一点光）
	cyl("iron_bed", Vector3(6.95, 0.76, -2.28), 0.08, 0.07, 0.03, 10)
	tube("iron_bed", PackedVector3Array([Vector3(6.95, 0.79, -2.28), Vector3(6.95, 1.18, -2.28), Vector3(6.95, 1.32, -2.1)]), 0.012, 6)
	cyl("lamp_amber", Vector3(6.95, 1.24, -2.06), 0.14, 0.06, 0.14, 10)
	cyl("bulb_rent", Vector3(6.95, 1.19, -2.06), 0.055, 0.055, 0.07, 8)
	# 打开的旧笔记本
	bx("paper", 6.84, 7.18, 0.76, 0.778, -2.04, -1.82)

	# --- 墙面小镜子（8.72）---
	bx("wood", 8.48, 9.0, 1.05, 1.98, ZB, ZB + 0.035)
	bx("mirror_glass", 8.54, 8.94, 1.11, 1.92, ZB + 0.032, ZB + 0.042)
	bx("wood_light", 8.46, 9.02, 0.98, 1.03, ZB, ZB + 0.16)
	cyl("basin_blue", Vector3(8.62, 1.03, ZB + 0.09), 0.032, 0.036, 0.09, 8)
	bx("pillow_soft", 8.8, 8.94, 1.03, 1.06, ZB + 0.06, ZB + 0.13)


func _room_curtain() -> void:
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.95, 0.91, 0.82, 0.76)
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	cm.roughness = 0.92
	cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.38, 1.56, 0.03)
	mi.mesh = bm
	mi.material_override = cm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(4.06, 1.76, -2.48)
	add_child(mi)
	_curtains.append([mi, 0.03, 0.7])


func _opposite_building() -> void:
	# 窗外紧贴的另一栋楼（距离仅 ~3.4 米），夜里亮着一格格暖灯窗
	_begin()
	bx("opp_wall", 0.5, 11.5, -2.5, 8.8, -8.5, -6.1)
	for f: int in 4:
		var wy: float = -1.65 + float(f) * 2.35
		for i: int in 5:
			var wx: float = 1.65 + float(i) * 1.85
			bx("glass_far", wx, wx + 1.08, wy, wy + 1.32, -6.09, -6.05, Color(_rng.randf(), _rng.randf(), _rng.randf()))
			bx("concrete", wx - 0.06, wx + 1.14, wy - 0.08, wy, -6.12, -5.94)
		# 外挂空调机箱
		if f > 0:
			bx("metal_white", 3.45 + float(f % 2) * 3.8, 4.18 + float(f % 2) * 3.8, wy - 0.65, wy - 0.12, -6.1, -5.72)
	_wire(Vector3(1.2, 2.55, -5.8), Vector3(10.8, 2.32, -5.9), 0.25)
	_commit(self, false)
	(_mat("glass_far") as ShaderMaterial).set_shader_parameter("lit_chance", 0.58)


# ======================================================================
# rent_hall (10.0..19.2)：狭窄走廊、脸盆架、四灶眼公用厨房、出门门框
# ======================================================================

func _rent_hall() -> void:
	bx("hall_floor", 10.0, W, -0.02, 0.008, ZB, ZF)
	bx("hall_wall", 10.0, W, 1.18, CEIL, ZB - 0.22, ZB)
	bx("hall_wain", 10.0, W, 0.0, 1.18, ZB - 0.22, ZB + 0.015)
	# 公用厨房后墙贴砖
	bx("kitchen_tile", 13.75, 16.75, 0.8, 2.28, ZB, ZB + 0.025)
	# 走廊顶上明管与吊灯灯罩
	tube("hook_metal", PackedVector3Array([Vector3(10.1, 3.32, -2.56), Vector3(19.0, 3.32, -2.56)]), 0.024, 6)
	cyl("bulb_rent", Vector3(13.4, 3.05, -1.1), 0.075, 0.06, 0.12, 8)
	cyl("bulb_rent", Vector3(18.0, 2.95, -1.1), 0.075, 0.06, 0.12, 8)

	# --- rent_basin (11.5)：洗漱台与脸盆架 ---
	bx("kitchen_tile", 10.82, 12.18, 0.0, 1.48, ZB, ZB + 0.025)
	bx("concrete", 10.86, 12.14, 0.72, 0.84, -2.58, -1.96)
	bx("concrete", 10.86, 10.98, 0.0, 0.72, -2.58, -2.02)
	bx("concrete", 12.02, 12.14, 0.0, 0.72, -2.58, -2.02)
	tube("hook_metal", PackedVector3Array([Vector3(11.35, 1.02, -2.62), Vector3(11.35, 1.02, -2.35), Vector3(11.35, 0.94, -2.35)]), 0.016, 6)
	tube("hook_metal", PackedVector3Array([Vector3(11.75, 1.02, -2.62), Vector3(11.75, 1.02, -2.35), Vector3(11.75, 0.94, -2.35)]), 0.016, 6)
	# 金属脸盆架 + 红蓝搪瓷脸盆 + 毛巾
	cyl("basin_red", Vector3(11.32, 0.34, -2.26), 0.15, 0.21, 0.12, 12)
	cyl("basin_blue", Vector3(11.76, 0.22, -2.22), 0.15, 0.21, 0.12, 12)
	bx("hook_metal", 11.02, 11.98, 0.32, 0.34, -2.28, -2.24)
	bx("towel_pale", 10.42, 10.74, 0.95, 1.48, ZB + 0.04, ZB + 0.075)
	bx("hook_metal", 10.36, 10.78, 1.46, 1.5, ZB + 0.04, ZB + 0.08)

	# --- rent_stove (15.0)：四灶眼公用厨房 + 四户门牌号小签 ---
	bx("concrete", 13.85, 16.65, 0.0, 0.8, -2.58, -1.78)
	bx("kitchen_tile", 13.82, 16.68, 0.8, 0.86, -2.6, -1.74)
	# 顶部油烟机罩与灯管
	bx("iron_bed", 13.85, 16.65, 2.04, 2.26, -2.62, -1.9)
	bx("iron_bed", 14.95, 15.55, 2.26, 2.86, -2.62, -2.24)
	bx("tube_kit", 14.2, 16.3, 2.01, 2.04, -2.35, -2.24)

	var burner_xs: Array = [14.28, 14.92, 15.56, 16.2]
	var room_tags: Array = [["401", "sticker_w"], ["402", "sticker_y"], ["403", "sticker_b"], ["404", "sticker_w"]]
	for i: int in 4:
		var bx_c: float = float(burner_xs[i])
		var tag: Array = room_tags[i]
		# 灶眼铁圈
		cyl("iron_bed", Vector3(bx_c, 0.86, -2.14), 0.16, 0.14, 0.045, 12)
		# 贴在磁砖上的四户门牌号小签
		bx(str(tag[1]), bx_c - 0.15, bx_c + 0.15, 1.38, 1.56, ZB + 0.025, ZB + 0.042)
		_label(str(tag[0]), Vector3(bx_c, 1.47, ZB + 0.055), 0.0036, Color("#2f2c28"))
	# 402 号灶眼上炖着一只热气腾腾的铝小锅（微蓝灶火）
	cyl("gas_flame", Vector3(14.92, 0.905, -2.14), 0.1, 0.1, 0.02, 10)
	cyl("pot_alu", Vector3(14.92, 0.92, -2.14), 0.14, 0.15, 0.15, 12)
	cyl("pot_alu", Vector3(14.92, 1.07, -2.14), 0.155, 0.04, 0.045, 12)
	# 404 号灶眼上一只铁炒锅 + 旁边酱油瓶
	cyl("iron_bed", Vector3(16.2, 0.91, -2.14), 0.08, 0.19, 0.08, 12)
	tube("wood", PackedVector3Array([Vector3(16.36, 0.96, -2.14), Vector3(16.56, 1.04, -2.06)]), 0.014, 5)
	cyl("cardboard", Vector3(14.0, 0.86, -2.42), 0.035, 0.03, 0.18, 8)
	cyl("basin_red", Vector3(15.26, 0.86, -2.44), 0.032, 0.028, 0.15, 8)

	# 走廊尽角：邻居临走留下的那盆小花与一只纸箱
	bx("cardboard", 17.1, 17.58, 0.008, 0.36, -2.42, -1.96)
	cyl("cardboard", Vector3(17.78, 0.008, -2.28), 0.12, 0.14, 0.22, 10)
	cyl("pot_green", Vector3(17.78, 0.228, -2.28), 0.12, 0.18, 0.28, 8)

	# --- 出门门框（to_away = 18.8）---
	bx("iron_bed", 18.18, 19.04, 0.0, 2.38, ZB, ZB + 0.05)
	bx("door_old", 18.24, 18.98, 0.02, 2.3, ZB + 0.04, ZB + 0.08)
	bx("hook_metal", 18.36, 18.42, 1.02, 1.08, ZB + 0.08, ZB + 0.13)
	bx("sign_green", 18.15, 19.06, 2.52, 2.8, ZB + 0.05, ZB + 0.09)
	_label("出门 →", Vector3(18.6, 2.66, ZB + 0.11), 0.0046, Color("#f4f6f0"))


func _hall_hooks_era() -> void:
	# 墙上的挂钩一年比一年多（12.4..13.65）
	var base_grp := Node3D.new()
	add_child(base_grp)
	_begin()
	bx("wood", 12.35, 13.72, 1.56, 1.66, ZB, ZB + 0.03)
	for hx: float in [12.46, 12.66]:
		tube("hook_metal", PackedVector3Array([Vector3(hx, 1.6, ZB + 0.03), Vector3(hx, 1.58, ZB + 0.09), Vector3(hx, 1.63, ZB + 0.09)]), 0.01, 5)
	bx("towel_pale", 12.4, 12.52, 1.24, 1.58, ZB + 0.07, ZB + 0.1)
	_merge_batches(MERGE)
	_commit(base_grp, false)
	_era_nodes.append([base_grp, 0, 4])

	var young_grp := Node3D.new()
	add_child(young_grp)
	_begin()
	for hx: float in [12.84, 13.0, 13.16]:
		tube("hook_metal", PackedVector3Array([Vector3(hx, 1.6, ZB + 0.03), Vector3(hx, 1.58, ZB + 0.09), Vector3(hx, 1.63, ZB + 0.09)]), 0.01, 5)
	bx("basin_blue", 12.78, 12.92, 1.12, 1.56, ZB + 0.07, ZB + 0.11)
	tube("iron_bed", PackedVector3Array([Vector3(13.16, 1.58, ZB + 0.09), Vector3(13.16, 0.96, ZB + 0.1)]), 0.015, 6)
	_merge_batches(MERGE)
	_commit(young_grp, false)
	_era_nodes.append([young_grp, 2, 4])

	var mid_grp := Node3D.new()
	add_child(mid_grp)
	_begin()
	for hx: float in [13.3, 13.42, 13.54, 13.66]:
		tube("hook_metal", PackedVector3Array([Vector3(hx, 1.6, ZB + 0.03), Vector3(hx, 1.58, ZB + 0.09), Vector3(hx, 1.63, ZB + 0.09)]), 0.01, 5)
	bx("sticker_y", 13.24, 13.38, 1.18, 1.57, ZB + 0.07, ZB + 0.11)
	bx("quilt_plaid", 13.46, 13.62, 1.06, 1.56, ZB + 0.07, ZB + 0.12)
	_merge_batches(MERGE)
	_commit(mid_grp, false)
	_era_nodes.append([mid_grp, 3, 4])

	var old_grp := Node3D.new()
	add_child(old_grp)
	_begin()
	bx("wood", 12.35, 13.72, 1.38, 1.46, ZB, ZB + 0.03)
	for hx: float in [12.48, 12.64, 12.82, 13.02, 13.22, 13.44, 13.64]:
		tube("hook_metal", PackedVector3Array([Vector3(hx, 1.42, ZB + 0.03), Vector3(hx, 1.4, ZB + 0.09), Vector3(hx, 1.44, ZB + 0.09)]), 0.009, 5)
	bx("basin_red", 12.56, 12.72, 0.96, 1.38, ZB + 0.08, ZB + 0.12)
	bx("book_r1", 12.96, 13.1, 1.04, 1.38, ZB + 0.08, ZB + 0.12)
	_merge_batches(MERGE)
	_commit(old_grp, false)
	_era_nodes.append([old_grp, 4, 4])


func _pot_steam() -> void:
	for i: int in 6:
		var mat := StandardMaterial3D.new()
		mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		mat.albedo_color = Color(0.97, 0.95, 0.92, 0.34)
		var mi := MeshInstance3D.new()
		mi.mesh = Kit.ellipsoid(Vector3(0.11, 0.1, 0.1), 10, 8)
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var start := Vector3(14.92 + _rng.randf_range(-0.07, 0.07), 1.12, -2.14)
		mi.position = start
		add_child(mi)
		_steams.append([mi, mat, start, float(i) * 0.45, 2.8 + float(i % 2) * 0.5])


func _add_mesh(parent: Node3D, mesh: Mesh, mat: Material, pos: Vector3, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.rotation = rot
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _opp_glow_breath() -> void:
	# 对面老楼四扇可见格子窗的柔暖灯光呼吸（夜里随 _lamp_on 显现，无点光源）
	var wins: Array = [
		[4.04, 1.36, Color(1.0, 0.80, 0.48), 0.2, 0.55],
		[5.89, 1.36, Color(0.98, 0.74, 0.44), 1.8, 0.42],
		[2.19, 1.36, Color(1.0, 0.86, 0.62), 3.1, 0.48],
		[4.04, -0.99, Color(0.96, 0.76, 0.46), 4.4, 0.36],
	]
	var pane_mesh := Kit.box(Vector3(1.04, 1.28, 0.02))
	for w_item: Array in wins:
		var gm := StandardMaterial3D.new()
		gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		gm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		gm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		var col: Color = w_item[2] as Color
		gm.albedo_color = Color(col.r, col.g, col.b, 0.0)
		_add_mesh(self, pane_mesh, gm, Vector3(float(w_item[0]), float(w_item[1]), -6.035))
		_opp_glows.append([gm, col, float(w_item[3]), float(w_item[4])])


func _balcony_laundry() -> void:
	# 窗外窄晾衣绳（Z = -3.48，Y = 2.18）：一件淡青衬衫与一条米色毛巾随风轻摆
	var rod_mat := Kit.mat(Color("#8c949c"), 0.45, 0.65)
	var line_mat := Kit.mat(Color("#c4c0b8"), 0.7, 0.2)
	var pin_mat := Kit.mat(Color("#b08655"), 0.85)
	var shirt_mat := Kit.mat(Color("#cde2ee"), 0.92)
	var collar_mat := Kit.mat(Color("#eef5f8"), 0.92)
	var towel_mat := Kit.mat(Color("#f0e7d6"), 0.95)
	var stripe_mat := Kit.mat(Color("#8baea2"), 0.92)

	for bx_r: float in [3.88, 5.78]:
		_add_mesh(self, Kit.box(Vector3(0.03, 0.03, 0.62)), rod_mat, Vector3(bx_r, 2.18, -3.17))
	_add_mesh(self, Kit.box(Vector3(1.94, 0.014, 0.014)), line_mat, Vector3(4.83, 2.18, -3.48))

	# 衬衫
	var shirt := Node3D.new()
	shirt.position = Vector3(4.52, 2.18, -3.48)
	add_child(shirt)
	_add_mesh(shirt, Kit.box(Vector3(0.38, 0.50, 0.035)), shirt_mat, Vector3(0.0, -0.29, 0.0))
	_add_mesh(shirt, Kit.box(Vector3(0.14, 0.30, 0.03)), shirt_mat, Vector3(-0.24, -0.20, 0.0), Vector3(0.0, 0.0, -0.28))
	_add_mesh(shirt, Kit.box(Vector3(0.14, 0.30, 0.03)), shirt_mat, Vector3(0.24, -0.20, 0.0), Vector3(0.0, 0.0, 0.28))
	_add_mesh(shirt, Kit.box(Vector3(0.16, 0.06, 0.042)), collar_mat, Vector3(0.0, -0.055, 0.0))
	_add_mesh(shirt, Kit.box(Vector3(0.025, 0.065, 0.04)), pin_mat, Vector3(-0.12, 0.005, 0.0))
	_add_mesh(shirt, Kit.box(Vector3(0.025, 0.065, 0.04)), pin_mat, Vector3(0.12, 0.005, 0.0))
	_laundry.append([shirt, 0.04, 0.4, 0.085])

	# 毛巾
	var towel := Node3D.new()
	towel.position = Vector3(5.26, 2.18, -3.48)
	add_child(towel)
	_add_mesh(towel, Kit.box(Vector3(0.32, 0.46, 0.028)), towel_mat, Vector3(0.0, -0.25, 0.0))
	_add_mesh(towel, Kit.box(Vector3(0.325, 0.055, 0.032)), stripe_mat, Vector3(0.0, -0.39, 0.0))
	_add_mesh(towel, Kit.box(Vector3(0.024, 0.06, 0.036)), pin_mat, Vector3(-0.10, 0.005, 0.0))
	_add_mesh(towel, Kit.box(Vector3(0.024, 0.06, 0.036)), pin_mat, Vector3(0.10, 0.005, 0.0))
	_laundry.append([towel, 0.03, 1.9, 0.115])


func _desk_mug_steam() -> void:
	# 书桌上的搪瓷/陶瓷马克杯（避开笔记本与书堆）与缕缕轻薄热气
	var mp := Vector3(6.68, 0.76, -1.88)
	var mug_mat := Kit.mat(Color("#efe8d8"), 0.28, 0.02)
	var rim_mat := Kit.mat(Color("#c97e56"), 0.35, 0.02)
	var tea_mat := Kit.mat(Color("#4c301c"), 0.18, 0.0)
	var st_m := SurfaceTool.new()
	st_m.begin(Mesh.PRIMITIVE_TRIANGLES)
	Kit.cyl_into(st_m, Vector3(0.0, 0.0, 0.0), 0.042, 0.044, 0.105, 12)
	st_m.generate_normals()
	_add_mesh(self, st_m.commit(), mug_mat, mp)
	var st_h := SurfaceTool.new()
	st_h.begin(Mesh.PRIMITIVE_TRIANGLES)
	Kit.tube_into(st_h, PackedVector3Array([
		Vector3(0.040, 0.082, 0.0),
		Vector3(0.068, 0.072, 0.0),
		Vector3(0.068, 0.036, 0.0),
		Vector3(0.040, 0.026, 0.0),
	]), 0.008, 6)
	st_h.generate_normals()
	_add_mesh(self, st_h.commit(), mug_mat, mp)
	var st_r := SurfaceTool.new()
	st_r.begin(Mesh.PRIMITIVE_TRIANGLES)
	Kit.cyl_into(st_r, Vector3(0.0, 0.098, 0.0), 0.045, 0.046, 0.010, 12)
	st_r.generate_normals()
	_add_mesh(self, st_r.commit(), rim_mat, mp)
	var st_t := SurfaceTool.new()
	st_t.begin(Mesh.PRIMITIVE_TRIANGLES)
	Kit.cyl_into(st_t, Vector3(0.0, 0.096, 0.0), 0.038, 0.038, 0.005, 10)
	st_t.generate_normals()
	_add_mesh(self, st_t.commit(), tea_mat, mp)

	var puff_mesh := Kit.ellipsoid(Vector3(0.055, 0.048, 0.050), 8, 6)
	for i: int in 4:
		var sm := StandardMaterial3D.new()
		sm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		sm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		sm.albedo_color = Color(0.98, 0.96, 0.92, 0.22)
		var start := mp + Vector3(_rng.randf_range(-0.015, 0.015), 0.125, _rng.randf_range(-0.015, 0.015))
		var mi := _add_mesh(self, puff_mesh, sm, start)
		_mug_steams.append([mi, sm, start, float(i) * 0.72, 2.8 + float(i % 2) * 0.55])


func _seasonal_props() -> void:
	# 春：窗台绿萝垂藤盆栽（放在右侧窗台，错开左侧白窗帘）
	var spr := Node3D.new()
	add_child(spr)
	var pp := Vector3(5.36, 1.05, -2.66)
	var clay_mat := Kit.mat(Color("#b66c4a"), 0.85)
	var soil_mat := Kit.mat(Color("#443428"), 0.95)
	var leaf_a := Kit.mat(Color("#4c8442"), 0.65)
	var leaf_b := Kit.mat(Color("#6ca34f"), 0.62)
	var st_pot := SurfaceTool.new()
	st_pot.begin(Mesh.PRIMITIVE_TRIANGLES)
	Kit.cyl_into(st_pot, Vector3(0.0, 0.0, 0.0), 0.072, 0.105, 0.15, 12)
	st_pot.generate_normals()
	_add_mesh(spr, st_pot.commit(), clay_mat, pp)
	var st_soil := SurfaceTool.new()
	st_soil.begin(Mesh.PRIMITIVE_TRIANGLES)
	Kit.cyl_into(st_soil, Vector3(0.0, 0.135, 0.0), 0.092, 0.092, 0.02, 10)
	st_soil.generate_normals()
	_add_mesh(spr, st_soil.commit(), soil_mat, pp)
	for c_i: int in 6:
		var ang: float = float(c_i) * TAU / 6.0
		_add_mesh(spr, Kit.ellipsoid(Vector3(0.068, 0.036, 0.056), 8, 6), leaf_a if c_i % 2 == 0 else leaf_b, pp + Vector3(cos(ang) * 0.055, 0.175 + float(c_i % 2) * 0.025, sin(ang) * 0.052))
	# 三条顺着内墙垂下的绿萝藤蔓
	for v_spec: Array in [[-0.06, 0.42], [0.02, 0.50], [0.09, 0.36]]:
		var vx: float = float(v_spec[0])
		var vlen: float = float(v_spec[1])
		var pts := PackedVector3Array([
			pp + Vector3(vx, 0.15, 0.06),
			pp + Vector3(vx + 0.02, 0.02, 0.12),
			pp + Vector3(vx - 0.015, -vlen * 0.5, 0.13),
			pp + Vector3(vx + 0.01, -vlen, 0.12),
		])
		var st_v := SurfaceTool.new()
		st_v.begin(Mesh.PRIMITIVE_TRIANGLES)
		Kit.tube_into(st_v, pts, 0.008, 5)
		st_v.generate_normals()
		_add_mesh(spr, st_v.commit(), leaf_a, Vector3.ZERO)
		for l_i: int in 4:
			var frac: float = float(l_i + 1) / 4.0
			var lpos := pp + Vector3(vx + (0.035 if l_i % 2 == 0 else -0.035), -vlen * frac + 0.05, 0.135)
			_add_mesh(spr, Kit.ellipsoid(Vector3(0.044, 0.016, 0.030), 7, 5), leaf_b if l_i % 2 == 0 else leaf_a, lpos, Vector3(0.25, 0.0, 0.45 if l_i % 2 == 0 else -0.45))
	_season_nodes.append([spr, ["spring"]])

	# 夏：书桌摇头小电风扇 + 餐桌角落绿盘蚊香（仅发光红点，无点光源）
	var sum := Node3D.new()
	add_child(sum)
	var fp := Vector3(7.50, 0.76, -1.84)
	var fan_body := Kit.mat(Color("#d8e6df"), 0.36, 0.08)
	var fan_cage := Kit.mat(Color("#b6c6c0"), 0.38, 0.45)
	var blade_mat := StandardMaterial3D.new()
	blade_mat.albedo_color = Color(0.46, 0.78, 0.74, 0.74)
	blade_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	blade_mat.roughness = 0.25
	var st_fb := SurfaceTool.new()
	st_fb.begin(Mesh.PRIMITIVE_TRIANGLES)
	Kit.cyl_into(st_fb, Vector3(0.0, 0.0, 0.0), 0.095, 0.082, 0.032, 12)
	Kit.cyl_into(st_fb, Vector3(0.0, 0.032, -0.02), 0.024, 0.020, 0.155, 8)
	st_fb.generate_normals()
	_add_mesh(sum, st_fb.commit(), fan_body, fp)
	_fan_head = Node3D.new()
	_fan_head.position = fp + Vector3(0.0, 0.195, 0.0)
	_fan_head.rotation.y = -0.35
	sum.add_child(_fan_head)
	_add_mesh(_fan_head, Kit.box(Vector3(0.075, 0.075, 0.095)), fan_body, Vector3(0.0, 0.0, -0.045))
	# 金属护罩细环
	var st_cg := SurfaceTool.new()
	st_cg.begin(Mesh.PRIMITIVE_TRIANGLES)
	var ring_pts := PackedVector3Array()
	for ri: int in 17:
		var ra: float = TAU * float(ri) / 16.0
		ring_pts.append(Vector3(cos(ra) * 0.125, sin(ra) * 0.125, 0.042))
	Kit.tube_into(st_cg, ring_pts, 0.006, 5)
	st_cg.generate_normals()
	_add_mesh(_fan_head, st_cg.commit(), fan_cage, Vector3.ZERO)
	# 旋转三叶扇片
	_fan_blades = Node3D.new()
	_fan_blades.position = Vector3(0.0, 0.0, 0.032)
	_fan_head.add_child(_fan_blades)
	_add_mesh(_fan_blades, Kit.ellipsoid(Vector3(0.024, 0.024, 0.022), 8, 6), fan_body, Vector3.ZERO)
	for bi: int in 3:
		var ba: float = float(bi) * TAU / 3.0
		var b_node := Node3D.new()
		b_node.rotation.z = ba
		_fan_blades.add_child(b_node)
		_add_mesh(b_node, Kit.ellipsoid(Vector3(0.034, 0.062, 0.008), 8, 5), blade_mat, Vector3(0.0, 0.056, 0.0), Vector3(0.0, 0.35, 0.0))

	# 餐桌角落绿蚊香与暗红火星
	var cp := Vector3(4.44, 0.735, -1.60)
	var st_sc := SurfaceTool.new()
	st_sc.begin(Mesh.PRIMITIVE_TRIANGLES)
	Kit.cyl_into(st_sc, Vector3(0.0, 0.0, 0.0), 0.068, 0.078, 0.014, 12)
	st_sc.generate_normals()
	_add_mesh(sum, st_sc.commit(), Kit.mat(Color("#545b58"), 0.45, 0.35), cp)
	var coil_pts := PackedVector3Array()
	for ci: int in 24:
		var t_c: float = float(ci) / 23.0
		var ang_c: float = t_c * TAU * 2.2
		var rad_c: float = 0.012 + t_c * 0.044
		coil_pts.append(Vector3(cos(ang_c) * rad_c, 0.022, sin(ang_c) * rad_c))
	var st_coil := SurfaceTool.new()
	st_coil.begin(Mesh.PRIMITIVE_TRIANGLES)
	Kit.tube_into(st_coil, coil_pts, 0.0055, 5)
	st_coil.generate_normals()
	_add_mesh(sum, st_coil.commit(), Kit.mat(Color("#366042"), 0.9), cp)
	_coil_ember_mat = StandardMaterial3D.new()
	_coil_ember_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_coil_ember_mat.albedo_color = Color(1.4, 0.45, 0.18)
	var ember_end: Vector3 = coil_pts[coil_pts.size() - 1]
	_add_mesh(sum, Kit.ellipsoid(Vector3(0.009, 0.009, 0.009), 6, 4), _coil_ember_mat, cp + ember_end)
	_season_nodes.append([sum, ["summer"]])

	# 秋：餐桌砂糖橘小竹篮 + 床尾折叠暖格纹薄毯
	var aut := Node3D.new()
	add_child(aut)
	var tp := Vector3(4.46, 0.735, -1.60)
	var basket_mat := Kit.mat(Color("#9e7242"), 0.88)
	var tang_a := Kit.mat(Color("#ea7a20"), 0.46)
	var tang_b := Kit.mat(Color("#f49a2e"), 0.46)
	var st_bk := SurfaceTool.new()
	st_bk.begin(Mesh.PRIMITIVE_TRIANGLES)
	Kit.cyl_into(st_bk, Vector3(0.0, 0.0, 0.0), 0.088, 0.118, 0.056, 12)
	st_bk.generate_normals()
	_add_mesh(aut, st_bk.commit(), basket_mat, tp)
	var t_offsets: Array = [
		Vector3(-0.042, 0.068, -0.025), Vector3(0.038, 0.068, -0.028),
		Vector3(0.0, 0.068, 0.042), Vector3(-0.046, 0.066, 0.026),
		Vector3(0.046, 0.066, 0.024), Vector3(0.0, 0.098, -0.004),
	]
	for ti: int in t_offsets.size():
		var tpos: Vector3 = tp + (t_offsets[ti] as Vector3)
		_add_mesh(aut, Kit.ellipsoid(Vector3(0.034, 0.026, 0.034), 8, 6), tang_a if ti % 2 == 0 else tang_b, tpos)
	# 床尾折叠暖色格纹毯（避开 Z = -0.35 走道）
	var plaid_base := Kit.mat(Color("#b65d42"), 0.94)
	var plaid_cream := Kit.mat(Color("#ecd8ba"), 0.94)
	var plaid_ochre := Kit.mat(Color("#d49642"), 0.94)
	_add_mesh(aut, Kit.box(Vector3(0.50, 0.045, 0.98)), plaid_base, Vector3(3.23, 0.582, -1.52))
	_add_mesh(aut, Kit.box(Vector3(0.505, 0.048, 0.14)), plaid_cream, Vector3(3.23, 0.584, -1.32))
	_add_mesh(aut, Kit.box(Vector3(0.505, 0.048, 0.09)), plaid_ochre, Vector3(3.23, 0.584, -1.72))
	_add_mesh(aut, Kit.box(Vector3(0.08, 0.050, 0.99)), plaid_cream, Vector3(3.16, 0.585, -1.52))
	_add_mesh(aut, Kit.box(Vector3(0.50, 0.24, 0.04)), plaid_base, Vector3(3.23, 0.45, -1.015))
	_add_mesh(aut, Kit.box(Vector3(0.08, 0.24, 0.045)), plaid_cream, Vector3(3.16, 0.45, -1.015))
	_season_nodes.append([aut, ["autumn"]])

	# 冬：复古小电暖器（双橘红发光石英管，无点光源）+ 窗角霜花
	var win := Node3D.new()
	add_child(win)
	var hp := Vector3(5.92, 0.008, -1.52)
	var h_root := Node3D.new()
	h_root.position = hp
	h_root.rotation.y = 0.42
	win.add_child(h_root)
	var h_shell := Kit.mat(Color("#e4dccb"), 0.52, 0.08)
	var h_dark := Kit.mat(Color("#3b3d40"), 0.45, 0.35)
	_add_mesh(h_root, Kit.box(Vector3(0.38, 0.04, 0.22)), h_dark, Vector3(0.0, 0.02, 0.0))
	_add_mesh(h_root, Kit.box(Vector3(0.36, 0.30, 0.16)), h_shell, Vector3(0.0, 0.19, -0.01))
	_add_mesh(h_root, Kit.box(Vector3(0.28, 0.20, 0.04)), h_dark, Vector3(0.0, 0.19, 0.06))
	for gi: int in 2:
		var hm := StandardMaterial3D.new()
		hm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		hm.albedo_color = Color(1.35, 0.52, 0.16)
		_heater_mats.append(hm)
		_add_mesh(h_root, Kit.box(Vector3(0.23, 0.028, 0.024)), hm, Vector3(0.0, 0.145 + float(gi) * 0.09, 0.085))
	for gx: float in [-0.09, -0.03, 0.03, 0.09]:
		_add_mesh(h_root, Kit.box(Vector3(0.008, 0.19, 0.008)), h_dark, Vector3(gx, 0.19, 0.102))

	# 窗玻璃角落冰蓝色薄霜花
	var frost_mat := StandardMaterial3D.new()
	frost_mat.albedo_color = Color(0.84, 0.93, 1.0, 0.48)
	frost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	frost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	frost_mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	var frost_specs: Array = [
		[4.12, 1.18, 0.42, 0.18, 0.25],
		[4.04, 1.32, 0.28, 0.22, 0.65],
		[5.54, 2.34, 0.36, 0.16, -0.35],
		[5.64, 2.20, 0.24, 0.20, -0.82],
	]
	for fs: Array in frost_specs:
		_add_mesh(win, Kit.box(Vector3(float(fs[2]), float(fs[3]), 0.01)), frost_mat, Vector3(float(fs[0]), float(fs[1]), -2.69), Vector3(0.0, 0.0, float(fs[4])))
	_season_nodes.append([win, ["winter"]])


func set_season(season: String) -> void:
	super.set_season(season)
	_cur_season = season
	for s in _season_nodes:
		(s[0] as Node3D).visible = (s[1] as Array).has(season)


func _add_lamps() -> void:
	# 共 7 盏灯（<= 8）
	_add_lamp(Vector3(2.5, 2.35, -1.2), Color(1.0, 0.80, 0.54), 5.6, 1.15, 0.25)
	_add_lamp(Vector3(4.2, 3.0, -1.05), Color(1.0, 0.82, 0.56), 6.2, 1.35, 0.35)
	_add_lamp(Vector3(6.95, 1.48, -1.85), Color(1.0, 0.76, 0.44), 5.5, 1.75, 0.45)
	_add_lamp(Vector3(11.5, 2.45, -1.4), Color(0.96, 0.93, 0.84), 5.5, 1.15, 0.32)
	_add_lamp(Vector3(13.4, 2.95, -1.05), Color(1.0, 0.86, 0.62), 5.2, 1.05, 0.28)
	_add_lamp(Vector3(15.2, 1.98, -1.75), Color(1.0, 0.85, 0.60), 6.2, 1.50, 0.48)
	_add_lamp(Vector3(18.0, 2.85, -1.05), Color(1.0, 0.82, 0.56), 5.2, 1.05, 0.25)


func _quiet_shadows(n: Node) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if str(mi.name) in ["glass_far", "mirror_glass", "bulb_rent", "gas_flame", "tube_kit", "rent_floor", "hall_floor"]:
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
	# 402 号灶眼小锅缓缓冒出热气
	for st in _steams:
		var mi: MeshInstance3D = st[0]
		var mat: StandardMaterial3D = st[1]
		var start: Vector3 = st[2]
		var ph: float = float(st[3])
		var dur: float = float(st[4])
		var u: float = fposmod(_t + ph, dur) / dur
		mi.position = start + Vector3(sin(_t * 1.6 + ph * 2.0) * (0.03 + u * 0.1), u * 0.86, cos(_t * 1.2 + ph) * 0.03)
		var sc: float = 0.58 + u * 1.25
		mi.scale = Vector3(sc, sc * 0.9, sc)
		var alpha: float = sin(u * PI) * 0.34
		mat.albedo_color = Color(0.97, 0.95, 0.92, alpha)
	# 书桌热茶马克杯细小蒸汽
	for ms in _mug_steams:
		var mmi: MeshInstance3D = ms[0]
		var mmat: StandardMaterial3D = ms[1]
		var mstart: Vector3 = ms[2]
		var mph: float = float(ms[3])
		var mdur: float = float(ms[4])
		var mu: float = fposmod(_t + mph, mdur) / mdur
		mmi.position = mstart + Vector3(sin(_t * 1.8 + mph * 2.0) * (0.015 + mu * 0.045), mu * 0.38, cos(_t * 1.3 + mph) * 0.015)
		var msc: float = 0.36 + mu * 0.62
		mmi.scale = Vector3(msc, msc * 0.88, msc)
		mmat.albedo_color = Color(0.98, 0.96, 0.92, sin(mu * PI) * 0.24)
	# 窗帘与窗外晾衣轻摆
	for c in _curtains:
		var cmi: MeshInstance3D = c[0]
		var base_r: float = float(c[1])
		var cph: float = float(c[2])
		cmi.rotation.z = base_r + sin(_t * 1.05 + cph) * 0.032
	for ld in _laundry:
		var lnode: Node3D = ld[0]
		var lbase: float = float(ld[1])
		var lph: float = float(ld[2])
		var lamp: float = float(ld[3])
		lnode.rotation.x = lbase + sin(_t * 1.25 + lph) * lamp + sin(_t * 2.3 + lph * 0.6) * (lamp * 0.25)
		lnode.rotation.z = sin(_t * 0.82 + lph) * 0.035
	# 对面楼格子窗柔和呼吸（黄昏夜里暖亮）
	var win_k: float = clampf(lamp_on, 0.0, 1.0)
	for og in _opp_glows:
		var omat: StandardMaterial3D = og[0]
		var ocol: Color = og[1]
		var oph: float = float(og[2])
		var ospd: float = float(og[3])
		var breath: float = 0.62 + 0.38 * sin(_t * ospd + oph)
		omat.albedo_color = Color(ocol.r, ocol.g, ocol.b, 0.34 * win_k * breath)
	# 夏季电风扇摇头转扇叶 + 蚊香微明火星
	if _cur_season == "summer":
		if _fan_head != null:
			_fan_head.rotation.y = -0.35 + sin(_t * 0.95) * 0.42
		if _fan_blades != null:
			_fan_blades.rotation.z = fposmod(_fan_blades.rotation.z + delta * 15.0, TAU)
		if _coil_ember_mat != null:
			var cpulse: float = 0.88 + 0.26 * sin(_t * 2.6)
			_coil_ember_mat.albedo_color = Color(1.38 * cpulse, 0.40 * cpulse, 0.16 * cpulse)
	# 冬季电暖器橘红石英管轻柔呼吸
	if _cur_season == "winter":
		for hi: int in _heater_mats.size():
			var hmat: StandardMaterial3D = _heater_mats[hi]
			var hpulse: float = 0.88 + 0.18 * sin(_t * 1.9 + float(hi) * 1.1)
			hmat.albedo_color = Color(1.36 * hpulse, 0.50 * hpulse, 0.16 * hpulse)
