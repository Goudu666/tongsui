extends "res://scripts/world3d/set3d.gd"
## 新家（content/maps/newhome.yaml，宽 28 米）的实时 3D：河对岸新楼小区的明亮现代剖面。
## 严格对齐 newhome.yaml 的区域、出口、点位横坐标（100 世界像素 = 1 米，人走线 Z = 0，地面 Y = 0）：
##   - flat (0..12.4)：现代白墙浅木地板剖面屋——床（new_bed 1.6）、低调「老物件架子」（检测到传承/老物件时轻巧展示木盒旧摆件）、
##     餐桌（new_table 5.1）、书桌（new_desk 7.3）、孩子小书桌（kid_new_desk 9.0）、玻璃阳台与花盆（new_balcony 10.6）；
##     阳台外望海河（river_water.gdshader）与对岸河畔里老楼顶（随年代切换：红砖老楼顶 → 拆迁工地与塔吊 → 现代高楼）。
##   - landing (12.4..16.8)：整洁电梯间、不锈钢电梯门与红色楼层数显、两扇对着的防盗门（无春联、无字，反衬老楼 301/302）。
##   - garden (16.8..28.0)：整齐小区方砖花园、新栽细树干小树、园路灯与长椅（garden_path 21.9, kid_garden 24.5）、
##     小区铁艺大门（to_across 27.4）；路砖底下悄悄嵌着一块暗红老厂红砖（不点破，画出来就行）。

const Glow := preload("res://scripts/world3d/glow3d.gd")
const WATER := preload("res://shaders/3d/river_water.gdshader")

const W := 28.0
const ZB := -2.7       ## 剖面后墙内皮
const ZF := 1.0        ## 正面剖切线（楼板前沿）
const CEIL := 4.0      ## 屋顶板底面
const ROOF := 4.24     ## 屋顶板顶面
const WY := -3.8       ## 阳台外海河水面高度（高层俯瞰，正穿过玻璃栏杆看见河面与对岸楼顶）
const MAX_LAMPS := 8   ## 兼容渲染器单物体最多吃 8 盏灯

const MERGE := {
	"furn_white": "matte",
	"sage_cloth": "matte",
	"linen_warm": "matte",
	"pot_terra": "matte",
	"pot_white": "matte",
	"leaf_indoor": "matte",
	"wood_box": "matte",
	"book_a": "matte",
	"book_b": "matte",
	"book_c": "matte",
	"sky_blue": "matte",
	"door_steel": "matte",
	"crane_y": "matte",
	"const_net": "matte",
	"const_blue": "matte",
	"brick_old": "matte",
	"elev_steel": "shiny",
	"rail_steel": "shiny",
	"brass_old": "shiny",
	"iron_dark": "shiny",
}

var _water_mat: ShaderMaterial
var _curtains: Array = []       ## [MeshInstance3D, 基准旋转 Z, 相位]
var _legacy_box: Node3D = null  ## 「老物件架子」上的传承木盒/旧摆件
var _legacy_t := 0.0
var _t := 0.0


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 20261221
	look = p_look
	_materials()
	# 屋里（flat + landing）登记为室内防雨雪敞口剖面（open_dry 索引先 append 再调 _dry）
	open_dry.append(_dry_lo.size())
	_dry(Vector3(-0.2, -0.05, ZB - 0.35), Vector3(12.45, CEIL + 0.05, ZF + 0.25))
	open_dry.append(_dry_lo.size())
	_dry(Vector3(12.4, -0.05, ZB - 0.35), Vector3(16.95, CEIL + 0.05, ZF + 0.25))
	_begin()
	_shell()
	_flat_room()
	_landing_hall()
	_garden_area()
	_merge_batches(MERGE)
	_commit(self)
	_legacy_shelf_items()
	_balcony_curtain()
	_garden_trees()
	_river_view()
	_opposite_bank_eras()
	_add_lamps()
	_night_glow()
	_quiet_shadows(self)
	_update_legacy_vis()
	set_look(look)
	_props_in(["spring", "summer", "autumn"], [["pots_row", Vector3(11.1, 0.03, -2.42), 0.0, 0.9]])
	_props_in(["winter"], [["pots_winter", Vector3(11.1, 0.03, -2.42), 0.0, 0.9]])
	set_season(season)


func _materials() -> void:
	extra_mats = {
		"wall_pure": [6, "#f4f1ea", "#000000", Vector2.ONE, 0.92, 0.25, 0.08, 0.03, 0.0],
		"wall_bed": [6, "#8db4ae", "#000000", Vector2.ONE, 0.92, 0.25, 0.08, 0.03, 0.0],
		"wall_dine": [6, "#f3dcab", "#000000", Vector2.ONE, 0.92, 0.25, 0.08, 0.03, 0.0],
		"wall_study": [6, "#e6b08c", "#000000", Vector2.ONE, 0.92, 0.25, 0.08, 0.03, 0.0],
		"wall_kid": [6, "#a9d3e2", "#000000", Vector2.ONE, 0.92, 0.25, 0.08, 0.03, 0.0],
		"wall_stone": [2, "#a9805f", "#7d5a42", Vector2(0.9, 0.52), 0.5, 0.4, 0.06, 0.1, 0.0],
		"wall_lobby": [6, "#ecdcbd", "#000000", Vector2.ONE, 0.88, 0.3, 0.12, 0.04, 0.0],
		"facade_new": [2, "#dfd9cc", "#bbb4a6", Vector2(0.8, 0.45), 0.78, 0.6, 0.14, 0.05, 0.0],
		"oak_floor": [10, "#d8c19d", "#bfa37b", Vector2(0.16, 1.4), 0.46, 0.45, 0.05, 0.08, 0.0],
		"balcony_tile": [2, "#ddd8ce", "#b7b0a4", Vector2(0.35, 0.35), 0.55, 0.45, 0.1, 0.05, 0.0],
		"terrazzo_new": [2, "#d8d5cf", "#b4afa7", Vector2(0.6, 0.6), 0.36, 0.35, 0.08, 0.06, 0.0],
		"garden_paver": [2, "#cac4b8", "#9e988c", Vector2(0.5, 0.5), 0.82, 0.75, 0.18, 0.08, 0.0],
		"garden_grass": [6, "#699856", "#000000", Vector2.ONE, 0.96, 0.9, 0.0, 0.18, 0.0],
		"slab_trim": [0, "#b8b2a7", "#000000", Vector2.ONE, 0.76, 0.15, 0.1, 0.04, 0.0],
		"wall_tile_w": [2, "#f0efe9", "#d2cfc6", Vector2(0.28, 0.18), 0.28, 0.4, 0.04, 0.03, 0.0],
		"glass_tower": [8, "#4b6276", "#000000", Vector2(1.0, 1.0), 0.1, 0.0, 0.0, 0.0, 0.15],
		"led_panel": [0, "#fff8e8", "#000000", Vector2.ONE, 0.25, 0.0, 0.0, 0.0, 0.0],
		"led_red": [0, "#ff4a3d", "#000000", Vector2.ONE, 0.2, 0.0, 0.0, 0.0, 0.0],
		"bulb_new": [0, "#fff0cc", "#000000", Vector2.ONE, 0.3, 0.0, 0.0, 0.0, 0.0],
		"screen_new": [0, "#242c33", "#000000", Vector2.ONE, 0.14, 0.0, 0.0, 0.0, 0.0],
		# 待合批实色（pattern == 0）
		"furn_white": [0, "#f2eee6", "#000000", Vector2.ONE, 0.52, 0.0, 0.0, 0.0, 0.0],
		"sage_cloth": [0, "#8fa893", "#000000", Vector2.ONE, 0.92, 0.0, 0.0, 0.0, 0.0],
		"linen_warm": [0, "#e6dfd2", "#000000", Vector2.ONE, 0.94, 0.0, 0.0, 0.0, 0.0],
		"pot_terra": [0, "#b86b4b", "#000000", Vector2.ONE, 0.85, 0.0, 0.0, 0.0, 0.0],
		"pot_white": [0, "#ece9e1", "#000000", Vector2.ONE, 0.36, 0.0, 0.0, 0.0, 0.0],
		"leaf_indoor": [0, "#4c7f48", "#000000", Vector2.ONE, 0.78, 0.0, 0.0, 0.0, 0.0],
		"wood_box": [0, "#6d452c", "#000000", Vector2.ONE, 0.58, 0.0, 0.0, 0.0, 0.0],
		"book_a": [0, "#50789e", "#000000", Vector2.ONE, 0.8, 0.0, 0.0, 0.0, 0.0],
		"book_b": [0, "#c86c52", "#000000", Vector2.ONE, 0.8, 0.0, 0.0, 0.0, 0.0],
		"book_c": [0, "#d8b45c", "#000000", Vector2.ONE, 0.8, 0.0, 0.0, 0.0, 0.0],
		"sky_blue": [0, "#8eb6cc", "#000000", Vector2.ONE, 0.55, 0.0, 0.0, 0.0, 0.0],
		"door_steel": [0, "#4f4a45", "#000000", Vector2.ONE, 0.48, 0.0, 0.0, 0.0, 0.35],
		"elev_steel": [0, "#cfd4d8", "#000000", Vector2.ONE, 0.24, 0.0, 0.0, 0.0, 0.88],
		"rail_steel": [0, "#bfc6cc", "#000000", Vector2.ONE, 0.22, 0.0, 0.0, 0.0, 0.85],
		"brass_old": [0, "#c89b44", "#000000", Vector2.ONE, 0.3, 0.0, 0.0, 0.0, 0.82],
		"iron_dark": [0, "#343b3e", "#000000", Vector2.ONE, 0.45, 0.0, 0.0, 0.0, 0.65],
		"crane_y": [0, "#e2a92c", "#000000", Vector2.ONE, 0.48, 0.0, 0.0, 0.0, 0.35],
		"const_net": [0, "#49825c", "#000000", Vector2.ONE, 0.9, 0.0, 0.0, 0.0, 0.0],
		"const_blue": [0, "#3b6fa2", "#000000", Vector2.ONE, 0.6, 0.0, 0.0, 0.0, 0.2],
		"brick_old": [0, "#833026", "#000000", Vector2.ONE, 0.92, 0.0, 0.0, 0.0, 0.0],
		# 合批目标白底材质
		"matte": [0, "#ffffff", "#000000", Vector2.ONE, 0.82, 0.0, 0.0, 0.0, 0.0],
		"shiny": [0, "#ffffff", "#000000", Vector2.ONE, 0.28, 0.0, 0.0, 0.0, 0.78],
	}
	extra_glow = {
		"led_panel": [2.2, "#fff2da"],
		"led_red": [3.5, "#ff4838"],
		"bulb_new": [3.6, "#ffd89a"],
	}


# ======================================================================
# 建筑外壳与楼板剖面
# ======================================================================

func _shell() -> void:
	# 剖面下方浅灰混凝土楼板与底层外墙饰面（新小区整齐感）
	bx("slab_trim", -0.25, 16.95, -0.28, 0.0, ZB - 0.28, ZF)
	bx("facade_new", -0.2, 16.92, -1.65, -0.28, ZB - 0.22, ZF - 0.06)
	bx("slab_trim", -0.25, 16.95, -0.02, 0.06, ZF - 0.04, ZF + 0.04)
	# 屋顶楼板剖面 + 女儿墙压顶
	bx("wall_pure", -0.22, 16.95, CEIL, ROOF, ZB - 0.28, ZF)
	bx("slab_trim", -0.25, 16.98, ROOF, ROOF + 0.08, ZB - 0.3, ZF + 0.05)
	bx("facade_new", -0.22, 16.95, ROOF + 0.08, ROOF + 0.42, ZB - 0.28, ZB - 0.08)
	# 屋顶角落一台空调外机与小排气帽
	bx("metal_white", 1.8, 2.65, ROOF + 0.08, ROOF + 0.68, -2.2, -1.78)
	cyl("iron_dark", Vector3(2.12, ROOF + 0.38, -1.78), 0.18, 0.18, 0.04, 10)
	cyl("metal_white", Vector3(13.2, ROOF + 0.08, -2.0), 0.14, 0.14, 0.48, 8)
	# 外侧山墙与内隔墙（flat | landing）
	bx(ns("wall_pure"), -0.22, 0.0, 0.0, CEIL, ZB - 0.25, ZF - 0.05)
	# 通小区花园的单元门：墙只到人身后，留一个门洞，人从前头走出去；门头挑一块雨棚
	bx("facade_new", 16.76, 17.0, 0.0, ROOF + 0.08, ZB - 0.25, -1.75)
	bx("facade_new", 16.76, 17.0, 2.62, ROOF + 0.08, -1.75, -0.7)
	bx("rail_steel", 16.73, 17.03, 0.0, 2.62, -1.8, -1.7)
	bx("rail_steel", 16.73, 17.03, 2.56, 2.64, -1.75, -0.68)
	bx("slab_trim", 17.0, 17.95, 2.78, 2.9, -2.3, -0.68)
	bx("rail_steel", 17.93, 17.97, 2.76, 2.92, -2.3, -0.66)
	# 分隔墙做成窄后垛 + 顶梁，既交代分区又不挡角色从屋里走去电梯间
	bx("wall_pure", 12.26, 12.46, 0.0, CEIL, ZB - 0.22, -1.75)
	bx("wall_pure", 12.26, 12.46, 2.55, CEIL, -1.75, ZF - 0.05)
	bx("wood_light", 12.24, 12.48, 0.0, 2.55, -1.8, -1.7)
	# 屋里吊顶灯带槽
	bx("led_panel", 1.3, 2.6, CEIL - 0.03, CEIL, -1.45, -1.18)
	bx("led_panel", 6.6, 8.2, CEIL - 0.03, CEIL, -1.55, -1.28)
	bx("led_panel", 13.7, 15.5, CEIL - 0.03, CEIL, -1.55, -1.25)


# ======================================================================
# flat (0..12.4)：明亮新家 + 老物件架子 + 望海河玻璃阳台
# ======================================================================

func _flat_room() -> void:
	# 浅木地板（卧室与客厅通铺）与阳台浅砖地
	bx("oak_floor", 0.0, 9.75, -0.02, 0.008, ZB, ZF)
	bx("balcony_tile", 9.75, 12.26, -0.02, 0.032, ZB, ZF)
	bx("slab_trim", 9.7, 9.8, 0.0, 0.055, ZB, ZF)
	# 后墙（0..9.75 全白墙 + 轻巧木踢脚线；9.75..12.26 为望海河敞开阳台！）
	bx("wall_pure", 0.0, 9.75, 0.0, CEIL, ZB - 0.22, ZB)
	bx("wood_light", 0.0, 9.75, 0.0, 0.12, ZB, ZB + 0.025)
	bx("wall_pure", 0.0, 9.75, CEIL - 0.08, CEIL, ZB, ZB + 0.05)
	# 一家人各占一块颜色：卧室灰绿、餐厨奶黄、书桌杏红、孩子那角天蓝，墙上贴着山和太阳
	for c: Array in [["wall_bed", 0.0, 3.5], ["wall_dine", 3.5, 6.36], ["wall_study", 6.36, 8.3], ["wall_kid", 8.3, 9.75]]:
		bx(c[0], c[1], c[2], 0.12, CEIL - 0.08, ZB, ZB + 0.006)
	_mural()
	# 卧室与客厅之间的浅木格栅隔断（透气不遮人）
	bx("wood_light", 3.45, 3.55, 0.0, 0.06, ZB, -1.15)
	bx("wood_light", 3.45, 3.55, CEIL - 0.12, CEIL, ZB, -1.15)
	for i: int in 6:
		var gz: float = ZB + 0.15 + float(i) * 0.23
		bx("wood_light", 3.47, 3.53, 0.06, CEIL - 0.12, gz - 0.02, gz + 0.02)

	# --- new_bed (1.6) ---
	prop("rug", Vector3(1.75, 0.008, -0.42), 0.0, 0.95)
	bx("wood_light", 0.72, 2.52, 0.0, 0.28, -2.55, -0.78)     # 床架
	bx("linen_warm", 0.76, 2.48, 0.28, 0.48, -2.52, -0.82)    # 床垫
	bx("sage_cloth", 0.75, 2.49, 0.47, 0.54, -1.78, -0.80)    # 鼠尾草绿薄被
	bx("furn_white", 0.72, 2.52, 0.28, 1.05, -2.62, -2.5)     # 软包床头
	bx("linen_warm", 0.88, 1.56, 0.48, 0.62, -2.42, -2.02)    # 左枕
	bx("linen_warm", 1.68, 2.36, 0.48, 0.62, -2.42, -2.02)    # 右枕
	# 床头柜 + 暖黄球灯 + 墙上简约挂画
	bx("furn_white", 2.66, 3.16, 0.0, 0.5, -2.55, -2.1)
	bx("wood_light", 2.72, 3.1, 0.34, 0.46, -2.12, -2.09)
	cyl("brass_old", Vector3(2.91, 0.5, -2.32), 0.06, 0.03, 0.14, 8)
	cyl("bulb_new", Vector3(2.91, 0.64, -2.32), 0.09, 0.075, 0.16, 10)
	prop("wall_frames", Vector3(1.55, 1.95, ZB))
	prop("aircon", Vector3(2.75, 2.9, ZB))
	prop("curtain_l", Vector3(0.32, 2.72, ZB + 0.16))
	prop("floor_lamp", Vector3(0.34, 0.0, -2.2))
	prop("cat_sleep", Vector3(2.08, 0.54, -1.15), -0.3)

	# --- 低调「老物件架子」（墙边 x = 3.92，架子常驻，木盒与旧摆件按传承状态显现）---
	bx("wood_light", 3.68, 4.56, 1.62, 1.67, ZB, ZB + 0.3)
	bx("wood_light", 3.74, 3.8, 1.48, 1.62, ZB, ZB + 0.24)
	bx("wood_light", 4.44, 4.5, 1.48, 1.62, ZB, ZB + 0.24)
	bx("linen_warm", 3.8, 4.44, 1.67, 1.682, ZB + 0.05, ZB + 0.26)
	# 架子旁一幅素淡小框画（不显张扬）
	bx("furn_white", 3.92, 4.32, 1.98, 2.42, ZB, ZB + 0.03)
	bx("linen_warm", 3.97, 4.27, 2.03, 2.37, ZB + 0.028, ZB + 0.038)

	# --- 餐厨墙面背景与 new_table (5.1) ---
	bx("furn_white", 3.9, 5.6, 0.0, 0.84, ZB, -2.18)
	for dx: float in [3.9, 4.47, 5.03]:
		bx("linen_warm", dx + 0.03, dx + 0.54, 0.06, 0.8, -2.18, -2.165)
		bx("iron_dark", dx + 0.2, dx + 0.37, 0.7, 0.72, -2.165, -2.145)
	bx("wall_tile_w", 3.9, 6.28, 0.84, 1.56, ZB, ZB + 0.03)
	bx("slab_trim", 3.88, 5.62, 0.84, 0.88, ZB, -2.14)
	cyl("rail_steel", Vector3(4.5, 0.88, -2.46), 0.02, 0.015, 0.24, 6)
	bx("furn_white", 4.72, 5.6, 2.05, 2.75, ZB, -2.3)
	bx("iron_dark", 5.15, 5.17, 2.1, 2.7, -2.3, -2.295)
	prop("fridge", Vector3(6.0, 0.0, -2.36))
	prop("wall_kitchen", Vector3(5.0, 1.46, ZB + 0.03), 0.0, 0.78)
	prop("rack_dishes", Vector3(5.12, 0.88, -2.42), 0.0, 0.95)
	prop("stockpot", Vector3(4.16, 0.88, -2.4), 0.3, 0.9)
	# 餐桌
	bx("oak_floor", 4.32, 5.88, 0.72, 0.76, -1.78, -0.92)
	for lx: float in [4.44, 5.76]:
		for lz: float in [-1.66, -1.04]:
			bx("wood_light", lx - 0.028, lx + 0.028, 0.0, 0.72, lz - 0.028, lz + 0.028)
	# 三把简约餐椅
	for cx: float in [4.62, 5.58]:
		bx("wood_light", cx - 0.2, cx + 0.2, 0.43, 0.46, -2.02, -1.72)
		bx("wood_light", cx - 0.19, cx + 0.19, 0.46, 0.84, -2.04, -1.99)
		for dx: float in [-0.16, 0.16]:
			bx("wood_light", cx + dx - 0.018, cx + dx + 0.018, 0.0, 0.43, -2.0, -1.76)
	# 桌上瓷碗与花瓶
	cyl("pot_white", Vector3(4.85, 0.76, -1.32), 0.08, 0.11, 0.075, 10)
	cyl("pot_white", Vector3(5.32, 0.76, -1.35), 0.055, 0.04, 0.18, 10)
	cyl("book_c", Vector3(5.32, 0.96, -1.35), 0.07, 0.04, 0.09, 8)
	# 餐桌暖吊灯
	cyl("iron_dark", Vector3(5.1, 2.38, -1.35), 0.01, 0.01, CEIL - 2.38, 6)
	cyl("furn_white", Vector3(5.1, 2.22, -1.35), 0.26, 0.08, 0.2, 12)
	cyl("bulb_new", Vector3(5.1, 2.18, -1.35), 0.06, 0.06, 0.08, 8)

	# --- new_desk (7.3) ---
	bx("wood_light", 6.55, 8.05, 0.72, 0.76, -2.42, -1.68)
	for lx2: float in [6.64, 7.96]:
		bx("furn_white", lx2 - 0.03, lx2 + 0.03, 0.0, 0.72, -2.38, -1.72)
	bx("rail_steel", 7.12, 7.26, 0.76, 0.785, -2.28, -2.14)
	bx("rail_steel", 7.17, 7.21, 0.785, 0.94, -2.24, -2.2)
	bx("screen_new", 6.9, 7.48, 0.94, 1.32, -2.24, -2.21)
	bx("brass_old", 7.72, 7.82, 0.76, 0.79, -2.26, -2.16)
	cyl("brass_old", Vector3(7.77, 0.79, -2.21), 0.015, 0.012, 0.36, 6)
	cyl("bulb_new", Vector3(7.72, 1.12, -2.15), 0.075, 0.04, 0.1, 8)
	# 书椅与上方悬空书架
	bx("sage_cloth", 7.05, 7.52, 0.44, 0.49, -1.62, -1.24)
	bx("sage_cloth", 7.05, 7.52, 0.49, 0.92, -1.28, -1.22)
	cyl("iron_dark", Vector3(7.28, 0.0, -1.43), 0.03, 0.03, 0.44, 6)
	bx("wood_light", 6.58, 8.02, 1.72, 1.76, ZB, -2.34)
	bx("wood_light", 6.58, 8.02, 2.28, 2.32, ZB, -2.34)
	for bi: int in 9:
		var bx0: float = 6.66 + float(bi) * 0.14
		var bkey: String = ["book_a", "book_b", "book_c", "sage_cloth"][bi % 4]
		var bh: float = 0.24 + float(bi % 3) * 0.045
		bx(bkey, bx0, bx0 + 0.085, 1.76, 1.76 + bh, -2.56, -2.38)
	for bi2: int in 5:
		var bx1: float = 6.72 + float(bi2) * 0.2
		var bkey2: String = ["book_b", "book_c", "book_a"][bi2 % 3]
		bx(bkey2, bx1, bx1 + 0.11, 2.32, 2.6, -2.56, -2.38)

	prop("pothos", Vector3(7.86, 2.32, -2.52), 0.0, 0.8)
	prop("wall_clock", Vector3(6.1, 2.42, ZB))

	# --- kid_new_desk (9.0) ---
	bx("furn_white", 8.46, 9.52, 0.64, 0.68, -2.4, -1.78)
	for kx: float in [8.54, 9.44]:
		bx("sky_blue", kx - 0.025, kx + 0.025, 0.0, 0.64, -2.36, -1.82)
	bx("sky_blue", 8.8, 9.18, 0.36, 0.4, -1.68, -1.36)
	bx("sky_blue", 8.8, 9.18, 0.4, 0.72, -1.4, -1.35)
	cyl("iron_dark", Vector3(8.99, 0.0, -1.52), 0.025, 0.025, 0.36, 6)
	prop("kid_toys", Vector3(8.95, 0.008, -0.88), 0.0, 0.95)
	# 孩子桌上的绘本与笔筒 + 软木便签板
	bx("book_c", 8.62, 8.88, 0.68, 0.74, -2.26, -2.02)
	cyl("sky_blue", Vector3(9.3, 0.68, -2.22), 0.04, 0.045, 0.11, 8)
	bx("wood_light", 8.58, 9.4, 1.38, 1.94, ZB, ZB + 0.035)
	bx("linen_warm", 8.65, 9.33, 1.44, 1.88, ZB + 0.03, ZB + 0.042)
	bx("book_b", 8.74, 8.92, 1.62, 1.8, ZB + 0.042, ZB + 0.048)
	bx("book_c", 9.02, 9.22, 1.54, 1.72, ZB + 0.042, ZB + 0.048)

	# --- new_balcony (10.6，通透玻璃阳台 + 花盆 + 推拉门框) ---
	# 推拉门左侧框（敞开大半，让风和河光照进来）
	bx("rail_steel", 9.72, 9.8, 0.03, 2.58, ZB - 0.12, -1.05)
	bx("rail_steel", 9.72, 9.8, 2.52, 2.6, ZB - 0.12, ZF - 0.05)
	bx("wall_pure", 9.7, 9.82, 2.6, CEIL, ZB - 0.22, ZF - 0.05)
	bx("wall_pure", 9.7, 9.82, 0.0, 2.6, -2.72, -2.42)
	# 玻璃栏杆（透明材质在 _balcony_curtain 中添加）+ 不锈钢扶手
	bx("balcony_tile", 9.75, 12.26, 0.03, 0.18, ZB - 0.12, ZB + 0.05)
	bx("rail_steel", 9.78, 12.26, 1.04, 1.1, ZB - 0.08, ZB + 0.04)
	for rx: float in [10.4, 11.0, 11.6]:
		bx("rail_steel", rx - 0.02, rx + 0.02, 0.18, 1.04, ZB - 0.06, ZB + 0.02)
	# 花盆与阳台常青盆栽（10.6 附近摆得生机盎然）
	prop("monstera", Vector3(10.3, 0.03, -2.3))
	prop("snake_plant", Vector3(11.95, 0.03, -2.3))
	prop("laundry_rack", Vector3(11.12, 0.03, -1.75), 0.0, 0.95)
	# 小绿水壶
	cyl("sage_cloth", Vector3(11.02, 0.03, -2.18), 0.085, 0.07, 0.18, 8)
	tube("sage_cloth", PackedVector3Array([Vector3(11.09, 0.1, -2.18), Vector3(11.22, 0.22, -2.18)]), 0.014, 5)


## 孩子那角的墙贴：两层山、一个太阳、两朵云
func _mural() -> void:
	var z := ZB + 0.008
	_sticker(Vector3(9.36, 2.62, z), 0.25, 0.25, Color("#f7c65b"))
	_sticker(Vector3(8.95, 0.12, z + 0.002), 0.64, 1.18, Color("#7fb59a"), PI)
	_sticker(Vector3(9.36, 0.12, z + 0.004), 0.38, 0.86, Color("#5a9a86"), PI)
	_sticker(Vector3(8.62, 0.12, z + 0.006), 0.31, 0.70, Color("#e08a6c"), PI)
	for c: Array in [[8.72, 2.94, 1.0], [9.12, 2.28, 0.72]]:
		for b: Array in [[-0.14, 0.0, 0.11], [0.0, 0.05, 0.15], [0.15, 0.0, 0.12]]:
			_sticker(Vector3(float(c[0]) + float(b[0]) * float(c[2]), float(c[1]) + float(b[1]) * float(c[2]), z + 0.004), float(b[2]) * float(c[2]), float(b[2]) * float(c[2]), Color("#f8f4ea"))


## 贴在后墙上的一块色：整圆，或者 sweep = PI 的半圆（平边在下）
func _sticker(c: Vector3, rx: float, ry: float, col: Color, sweep := TAU) -> void:
	var st := _tool("mark")
	var n := 28
	for i in n:
		var a := sweep * i / n
		var b := sweep * (i + 1) / n
		_tri(st, c, c + Vector3(cos(b) * rx, sin(b) * ry, 0.0), c + Vector3(cos(a) * rx, sin(a) * ry, 0.0), Vector3.BACK, col)


func _legacy_shelf_items() -> void:
	# 低调的老物件木盒 + 黄铜搭扣 + 一只旧瓷小罐，仅在检测到传承/老物件时显示
	_legacy_box = Node3D.new()
	_legacy_box.name = "LegacyKeepsake"
	add_child(_legacy_box)
	_begin()
	bx("wood_box", 3.84, 4.18, 1.682, 1.84, ZB + 0.09, ZB + 0.25)
	bx("wood_box", 3.83, 4.19, 1.84, 1.875, ZB + 0.085, ZB + 0.255)
	bx("brass_old", 3.98, 4.04, 1.79, 1.85, ZB + 0.25, ZB + 0.264)
	bx("brass_old", 3.83, 3.86, 1.82, 1.87, ZB + 0.245, ZB + 0.258)
	bx("brass_old", 4.16, 4.19, 1.82, 1.87, ZB + 0.245, ZB + 0.258)
	# 旁侧一只从老楼搬来的素白旧瓷小瓶
	cyl("pot_white", Vector3(4.32, 1.682, ZB + 0.17), 0.048, 0.062, 0.11, 10)
	cyl("pot_white", Vector3(4.32, 1.792, ZB + 0.17), 0.062, 0.032, 0.055, 10)
	cyl("brass_old", Vector3(4.32, 1.847, ZB + 0.17), 0.036, 0.036, 0.014, 10)
	_merge_batches(MERGE)
	_commit(_legacy_box, false)


func _balcony_curtain() -> void:
	# 真正半透明的钢化玻璃栏杆（能透过栏杆看到楼下海河波光）
	var gm := StandardMaterial3D.new()
	gm.albedo_color = Color(0.78, 0.88, 0.93, 0.24)
	gm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	gm.roughness = 0.06
	gm.metallic_specular = 0.9
	gm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var gmi := MeshInstance3D.new()
	var gbm := BoxMesh.new()
	gbm.size = Vector3(2.42, 0.86, 0.025)
	gmi.mesh = gbm
	gmi.material_override = gm
	gmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	gmi.position = Vector3(11.03, 0.61, ZB - 0.025)
	add_child(gmi)
	# 白纱帘
	var cm := StandardMaterial3D.new()
	cm.albedo_color = Color(0.88, 0.87, 0.82, 0.66)
	cm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_HASH   # 网点透，算不透明的料：普通的透明排在浅景深后头画，虚墙上会亮一条硬边
	cm.roughness = 0.9
	cm.cull_mode = BaseMaterial3D.CULL_DISABLED
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = Vector3(0.46, 2.52, 0.035)
	mi.mesh = bm
	mi.material_override = cm
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.position = Vector3(9.96, 1.32, -2.35)
	add_child(mi)
	_curtains.append([mi, 0.03, 0.4])


# ======================================================================
# landing (12.4..16.8)：整洁电梯间 + 两扇无字无春联的防盗门
# ======================================================================

func _landing_hall() -> void:
	bx("terrazzo_new", 12.45, 16.8, -0.02, 0.008, ZB, ZF)
	bx("wall_lobby", 12.46, 16.78, 0.0, CEIL, ZB - 0.22, ZB)
	bx("wall_stone", 12.46, 16.78, 0.14, 1.32, ZB, ZB + 0.012)
	bx("wood_light", 12.46, 16.78, 1.32, 1.37, ZB, ZB + 0.03)
	bx("slab_trim", 12.46, 16.78, 0.0, 0.14, ZB, ZB + 0.03)
	# 中央不锈钢电梯门（14.6）与红数显「12」
	bx("slab_trim", 13.86, 15.34, 0.0, 2.48, ZB, ZB + 0.06)
	bx("elev_steel", 13.98, 14.59, 0.0, 2.34, ZB + 0.05, ZB + 0.09)
	bx("elev_steel", 14.61, 15.22, 0.0, 2.34, ZB + 0.05, ZB + 0.09)
	bx("iron_dark", 14.59, 14.61, 0.0, 2.34, ZB + 0.05, ZB + 0.095)
	# 上方楼层显示器
	bx("iron_dark", 14.34, 14.86, 2.58, 2.86, ZB + 0.02, ZB + 0.07)
	bx("led_red", 14.52, 14.68, 2.66, 2.78, ZB + 0.07, ZB + 0.08)
	_label("12", Vector3(14.6, 2.72, ZB + 0.09), 0.0052, Color("#ff6852"))
	# 呼梯按钮盒
	bx("elev_steel", 15.42, 15.54, 1.05, 1.32, ZB + 0.02, ZB + 0.05)
	bx("led_red", 15.465, 15.495, 1.22, 1.25, ZB + 0.05, ZB + 0.06)

	# 两扇对着的防盗门（干干净净：无春联、无福字、无门贴！）
	for dx: float in [13.22, 16.06]:
		bx("iron_dark", dx - 0.5, dx + 0.5, 0.0, 2.24, ZB, ZB + 0.05)
		bx("door_steel", dx - 0.44, dx + 0.44, 0.02, 2.18, ZB + 0.04, ZB + 0.08)
		# 简约压线凹槽与把手、猫眼（毫无字样）
		bx("iron_dark", dx - 0.34, dx + 0.34, 1.48, 1.51, ZB + 0.08, ZB + 0.09)
		bx("iron_dark", dx - 0.34, dx + 0.34, 0.58, 0.61, ZB + 0.08, ZB + 0.09)
		var hx: float = dx + 0.32 if dx < 14.6 else dx - 0.32
		bx("rail_steel", hx - 0.045, hx + 0.045, 1.02, 1.05, ZB + 0.08, ZB + 0.13)
		cyl("rail_steel", Vector3(dx, 1.58, ZB + 0.08), 0.018, 0.018, 0.018, 6)
	# 走廊尽角一盆虎皮兰，门边两只还没拆的箱子
	prop("snake_plant", Vector3(15.52, 0.008, -2.35), 0.0, 0.8)
	prop("boxes", Vector3(12.86, 0.008, -1.95), 0.0, 0.62)


# ======================================================================
# garden (16.8..28.0)：方砖花园、新栽细树、园灯、铁艺大门、暗红老厂红砖
# ======================================================================

func _garden_area() -> void:
	# 整齐方砖步道 + 前后草坪 + 花坛路缘石
	bx("garden_paver", 16.8, 36.0, -0.25, 0.0, -2.0, 1.78)
	bx("slab_trim", 16.8, 36.0, -0.25, 0.08, 1.78, 1.98)
	bx("garden_grass", 16.8, 36.0, -0.28, -0.02, 1.98, 16.0)
	bx("garden_grass", 16.8, 36.0, -0.28, -0.02, -5.8, -2.0)
	_deco.seed = 6
	_tufts(17.0, 35.8, 2.05, 4.4, 200, 0.17)
	_tufts(17.0, 35.8, -4.5, -2.1, 130, 0.17)
	bx("slab_trim", 16.8, 36.0, -0.02, 0.12, -2.14, -1.98)
	# 悄悄嵌在路砖底下的一块暗红老厂红砖（不点破、不写字，画出来就行）
	bc("brick_old", Vector3(20.62, 0.006, 0.72), Vector3(0.24, 0.022, 0.12), 0.09)
	bx("slab_trim", 20.46, 20.78, -0.01, 0.003, 0.62, 0.82)

	# 园路灯三盏（20.1, 23.0, 25.8）
	for lx: float in [20.1, 23.0, 25.8]:
		cyl("iron_dark", Vector3(lx, 0.0, -1.62), 0.045, 0.032, 2.38, 8)
		cyl("bulb_new", Vector3(lx, 2.38, -1.62), 0.11, 0.11, 0.16, 10)
		cyl("iron_dark", Vector3(lx, 2.54, -1.62), 0.15, 0.03, 0.07, 8)
	# 小区木条长椅（贴近 garden_path = 21.9）
	var bx0 := 21.25
	var bx1 := 22.55
	for sx: float in [bx0 + 0.15, bx1 - 0.15]:
		bx("iron_dark", sx - 0.03, sx + 0.03, 0.0, 0.44, -1.58, -1.2)
		bx("iron_dark", sx - 0.03, sx + 0.03, 0.44, 0.84, -1.6, -1.54)
	for sy: int in 3:
		var sz: float = -1.52 + float(sy) * 0.13
		bx("wood_light", bx0, bx1, 0.43, 0.47, sz - 0.04, sz + 0.04)
	bx("wood_light", bx0, bx1, 0.64, 0.8, -1.56, -1.52)
	prop("bicycle", Vector3(18.0, 0.0, -1.55), 0.06)
	prop("chess_table", Vector3(19.5, 0.0, -1.0))
	prop("cat_sit", Vector3(22.8, 0.0, -1.25), -0.4)
	prop("scooter", Vector3(25.6, 0.0, -1.5), PI - 0.08)
	# kid_garden (24.5) 旁低矮跳石圆砖
	for si: int in 3:
		cyl("slab_trim", Vector3(24.0 + float(si) * 0.55, 0.0, -1.25 - float(si % 2) * 0.16), 0.22, 0.22, 0.024, 10)

	# 后沿低铁艺围栏 + 河岸玻璃/石矮墙
	for fx: float in [17.0, 26.6]:
		bx("facade_new", fx - 0.14, fx + 0.14, 0.0, 1.68, -4.68, -4.32)
	bx("facade_new", 16.95, 26.8, -0.05, 0.56, -4.65, -4.35)
	bx("slab_trim", 16.92, 26.82, 0.56, 0.66, -4.7, -4.3)
	var px := 17.3
	while px < 26.5:
		bx("iron_dark", px - 0.018, px + 0.018, 0.66, 1.56, -4.52, -4.48)
		px += 0.24
	bx("iron_dark", 16.95, 26.8, 1.54, 1.6, -4.54, -4.46)
	bx("iron_dark", 16.95, 26.8, 0.82, 0.86, -4.54, -4.46)

	# 小区铁艺大门（to_across = 27.4）
	for gx: float in [26.82, 28.08]:
		bx("facade_new", gx - 0.28, gx + 0.28, 0.0, 2.52, -2.18, -1.62)
		bx("slab_trim", gx - 0.34, gx + 0.34, 2.52, 2.66, -2.24, -1.56)
	bx("iron_dark", 27.1, 27.8, 2.15, 2.24, -1.94, -1.86)
	for gi: int in 6:
		var gpx: float = 27.16 + float(gi) * 0.11
		bx("iron_dark", gpx - 0.015, gpx + 0.015, 0.0, 2.18, -1.92, -1.88)
	cyl("bulb_new", Vector3(26.82, 2.66, -1.9), 0.11, 0.11, 0.16, 8)
	bx("sign_green", 26.94, 27.96, 2.34, 2.62, -1.86, -1.8)
	_label("出小区 →", Vector3(27.45, 2.48, -1.78), 0.0052, Color("#f4efe1"))


func _garden_trees() -> void:
	# 新栽的细树干小树（scale 明显比河畔里的老槐树细一大圈；树干合批提交）
	_begin()
	for tx: float in [18.3, 21.1, 23.9, 25.9]:
		_tree(Vector3(tx, -0.02, -3.25), _rng.randf_range(0.58, 0.72), "new_sapling")
	_commit(self)
	_hedge(Vector3(19.2, 0.22, 2.22), 3.6, 0.36)
	_hedge(Vector3(24.6, 0.22, 2.22), 3.2, 0.34)


# ======================================================================
# 阳台外远景：海河（river_water.gdshader）+ 对岸河畔里三阶段年代切换
# ======================================================================

func _river_view() -> void:
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = WATER
	_water_mat.set_shader_parameter("deep", Color(0.11, 0.20, 0.26))
	_water_mat.set_shader_parameter("murk", Color(0.20, 0.30, 0.32))
	_water_mat.set_shader_parameter("bank_col", Color(0.18, 0.22, 0.24))
	_water_mat.set_shader_parameter("far_z", -33.0)
	_water_mat.set_shader_parameter("refl", 1.25)
	_water_mat.set_shader_parameter("sparkle_k", 1.1)
	var pm := PlaneMesh.new()
	pm.size = Vector2(72.0, 29.0)
	var mi := MeshInstance3D.new()
	mi.mesh = pm
	mi.material_override = _water_mat
	mi.position = Vector3(16.0, WY, -21.0)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	# 远岸堤线
	_begin()
	bx("concrete", -20.0, 52.0, WY - 0.6, WY + 0.7, -35.8, -33.6)
	bx("slab_trim", -20.0, 52.0, WY + 0.7, WY + 0.85, -35.85, -33.55)
	# 再往后一层淡淡的城：高高低低的楼影，三个年代都在
	var sx := -26.0
	while sx < 60.0:
		var sw := _rng.randf_range(4.0, 8.5)
		var sh := _rng.randf_range(5.0, 11.5)
		bx("plaster_far", sx, sx + sw, WY, WY + sh, -66.0, -60.0)
		if _rng.randf() < 0.4:
			bx("plaster_far", sx + sw * 0.3, sx + sw * 0.55, WY + sh, WY + sh + 1.3, -65.0, -62.0)
		for f in int((sh - 2.0) / 1.5):
			bx("glass_far", sx + 0.5, sx + sw - 0.5, WY + 2.0 + f * 1.5, WY + 2.7 + f * 1.5, -59.98, -59.94, Color(_rng.randf(), _rng.randf(), _rng.randf()))
		sx += sw + _rng.randf_range(0.2, 2.4)
	_commit(self, false)
	traffic(Vector3(16.0, WY + 0.86, -34.1), 12, 64.0, false).scale = Vector3.ONE * 0.5  # 滨河路上的车；对岸的楼是缩着做的，车也缩一半
	fireworks(Vector3(16.0, 6.0, -70.0), 3, 14.0)
	# 对岸河堤上一排杨树
	for g: Array in [["poplar", ["spring", "summer"]], ["poplar_gold", ["autumn"]], ["poplar_bare", ["winter"]]]:
		var items: Array = []
		for k in 15:
			if k % 5 != 3:
				items.append([g[0], Vector3(-6.0 + k * 3.1 + 0.5 * sin(k * 2.3), WY + 0.8, -35.9), k * 0.7, 0.42 + 0.06 * (k % 3)])
		_props_in(g[1], items)


func _opposite_bank_eras() -> void:
	# 0..2：对岸河畔里红砖老楼顶（高度适配 12 楼阳台俯瞰视锥）
	var old_grp := Node3D.new()
	old_grp.name = "AcrossOldBank"
	add_child(old_grp)
	_begin()
	var ox := -6.0
	while ox < 40.0:
		var ow := _rng.randf_range(7.0, 10.5)
		var floors: int = _rng.randi_range(3, 4)
		var oh: float = WY + 0.85 + float(floors) * 1.18
		var key: String = "brick" if _rng.randf() < 0.7 else "brick_dark"
		bx(key, ox, ox + ow, WY + 0.85, oh, -43.5, -36.5)
		bx("concrete", ox - 0.08, ox + ow + 0.08, oh, oh + 0.3, -43.6, -36.4)
		for f: int in floors:
			var wx := ox + 0.7
			while wx < ox + ow - 1.1:
				bx("glass_far", wx, wx + 0.9, WY + 1.1 + float(f) * 1.18, WY + 1.88 + float(f) * 1.18, -36.48, -36.44, Color(_rng.randf(), _rng.randf(), _rng.randf()))
				wx += 1.65
		if _rng.randf() < 0.55:
			bx("concrete", ox + ow * 0.35, ox + ow * 0.58, oh + 0.3, oh + 0.95, -41.0, -39.0)
		ox += ow + _rng.randf_range(1.2, 3.0)
	_commit(old_grp, false)
	_era_nodes.append([old_grp, 0, 2])

	# 3：拆迁以后——工地围挡、防尘绿网与高耸黄色塔吊
	var site_grp := Node3D.new()
	site_grp.name = "AcrossConstruction"
	add_child(site_grp)
	_begin()
	bx("const_blue", -4.0, 38.0, WY + 0.85, WY + 1.75, -37.2, -36.6)
	bx("slab_trim", -4.0, 38.0, WY + 1.75, WY + 1.85, -37.25, -36.55)
	for k in 14:
		bx("slab_trim", -3.0 + k * 3.0, -2.9 + k * 3.0, WY + 0.85, WY + 1.75, -36.6, -36.56)
	# 两栋盖了一半的楼：一层层楼板、柱子，外头挂着防尘网，顶上露着钢筋
	for b: Array in [[4.5, 13.5, 5, 3], [19.0, 29.0, 6, 4]]:
		var x0: float = b[0]
		var x1: float = b[1]
		bx("concrete", x0 + 2.4, x1 - 2.4, WY + 0.85, WY + 0.85 + int(b[2]) * 0.98, -43.6, -42.0)
		for f in int(b[2]):
			var fy := WY + 0.85 + f * 0.98
			bx("concrete", x0, x1, fy + 0.84, fy + 0.98, -44.0, -38.6)
			for c in 6:
				var px := x0 + 0.1 + c * (x1 - x0 - 0.4) / 5.0
				bx("concrete", px, px + 0.22, fy, fy + 0.84, -38.95, -38.7)
			if f < int(b[3]):
				bx("const_net", x0 - 0.1, x0 + (x1 - x0) * (1.0 if f < int(b[3]) - 1 else 0.55), fy + 0.08, fy + 0.96, -38.45, -38.35)
		for c in 14:
			var rx := x0 + 0.2 + c * (x1 - x0 - 0.4) / 13.0
			bx("metal", rx, rx + 0.035, WY + 0.85 + int(b[2]) * 0.98, WY + 1.3 + int(b[2]) * 0.98 + 0.12 * (c % 3), -38.9, -38.86)
	# 两座塔吊：格子的塔身、斜拉的吊臂、配重、司机室，吊臂横过阳台的天际线
	for cx: float in [11.2, 24.5]:
		var ch: float = WY + 7.4 if cx < 15.0 else WY + 8.3
		for side: float in [-0.22, 0.22]:
			bx("crane_y", cx + side - 0.04, cx + side + 0.04, WY + 0.85, ch, -40.8, -40.7)
		var my := WY + 0.9
		var flip := 1.0
		while my < ch - 0.3:
			tube("crane_y", PackedVector3Array([Vector3(cx - 0.22 * flip, my, -40.7), Vector3(cx + 0.22 * flip, my + 0.42, -40.7)]), 0.028, 4)
			my += 0.42
			flip = -flip
		tube("crane_y", PackedVector3Array([Vector3(cx, ch, -40.75), Vector3(cx, ch + 1.25, -40.75)]), 0.06, 4)
		bx("crane_y", cx - 3.2, cx + 7.2, ch, ch + 0.07, -40.8, -40.7)
		bx("crane_y", cx, cx + 6.9, ch + 0.38, ch + 0.43, -40.8, -40.7)
		for k in 16:
			var zx := cx + 0.1 + k * 0.43
			tube("crane_y", PackedVector3Array([Vector3(zx, ch + (0.05 if k % 2 else 0.4), -40.72), Vector3(zx + 0.43, ch + (0.4 if k % 2 else 0.05), -40.72)]), 0.022, 3)
		tube("metal", PackedVector3Array([Vector3(cx, ch + 1.22, -40.75), Vector3(cx + 5.2, ch + 0.42, -40.75)]), 0.018, 3)
		tube("metal", PackedVector3Array([Vector3(cx, ch + 1.22, -40.75), Vector3(cx - 2.9, ch + 0.06, -40.75)]), 0.018, 3)
		bx("concrete", cx - 3.2, cx - 2.3, ch - 0.5, ch + 0.02, -40.95, -40.55)
		bx("slab_trim", cx + 0.28, cx + 0.72, ch - 0.55, ch - 0.02, -40.95, -40.5)
		tube("metal", PackedVector3Array([Vector3(cx + 4.4, ch, -40.7), Vector3(cx + 4.4, ch - 2.1, -40.7)]), 0.014, 3)
		bx("concrete", cx + 3.7, cx + 5.1, ch - 2.3, ch - 2.12, -40.9, -40.5)
	_merge_batches(MERGE)
	_commit(site_grp, false)
	_era_nodes.append([site_grp, 3, 3])

	# 4：更往后——对岸换成整齐现代玻璃高楼群
	var mod_grp := Node3D.new()
	mod_grp.name = "AcrossModernTowers"
	add_child(mod_grp)
	_begin()
	var mx := -4.0
	var mh_list: Array = [7.6, 9.2, 6.8, 10.4, 8.2]
	var mi := 0
	while mx < 38.0:
		var mw := _rng.randf_range(6.8, 8.8)
		var mh: float = WY + float(mh_list[mi % mh_list.size()])
		bx("plaster_far", mx, mx + mw, WY + 0.85, mh, -45.5, -38.2)
		bx("slab_trim", mx - 0.1, mx + mw + 0.1, mh, mh + 0.42, -45.6, -38.1)
		# 一层层的窗，一格一个随机数：夜里有的亮有的黑。阳台一排排凸出来
		var fy := WY + 1.35
		while fy < mh - 0.6:
			var wx := mx + 0.4
			while wx < mx + mw - 1.0:
				bx("glass_far", wx, wx + 0.82, fy, fy + 0.62, -38.18, -38.14, Color(_rng.randf(), _rng.randf(), _rng.randf()))
				wx += 1.02
			bx("slab_trim", mx - 0.05, mx + mw + 0.05, fy - 0.2, fy - 0.1, -38.2, -37.9)
			fy += 0.95
		bx("slab_trim", mx + mw * 0.36, mx + mw * 0.62, mh + 0.42, mh + 1.2, -43.0, -40.0)
		mx += mw + _rng.randf_range(2.2, 4.0)
		mi += 1
	_commit(mod_grp, false)
	_era_nodes.append([mod_grp, 4, 4])


## 夜里一间屋一处主光：餐桌的吊灯、书桌的台灯；床头那盏、阳台那盏让着，压到三成（set3d.lamp_share）。
## 灯真亮：灯下暖、屏幕和窗外冷。对岸天黑了有一排虚掉的灯，水里拖着倒影
func _night_glow() -> void:
	heroes = [Vector3(5.2, 2.4, -0.5), Vector3(8.2, 2.4, -0.5), Vector3(14.6, 2.6, -0.4), Vector3(20.1, 2.38, -1.25), Vector3(23.0, 2.38, -1.25), Vector3(26.82, 2.65, -1.3)]
	var amber := Color(1.0, 0.70, 0.36)
	var cold := Color(0.34, 0.50, 0.92)
	var g := Glow.new()
	g.soft(Vector3(2.91, 0.72, -2.2), 0.5, amber, 0.8)            # 床头灯
	g.wash(Vector3(2.7, 1.2, -2.5), 1.6, amber, 0.32)
	g.beam(Vector3(5.1, 2.2, -1.3), 0.24, 1.45, 0.95, amber, 0.42)   # 餐桌吊灯
	g.soft(Vector3(5.1, 2.18, -1.25), 0.5, amber, 0.8)
	g.wash(Vector3(5.1, 1.5, -2.4), 1.7, amber, 0.26)
	g.soft(Vector3(7.72, 1.14, -2.05), 0.4, amber, 0.95)          # 台灯
	g.wash(Vector3(7.6, 1.35, -2.5), 1.6, amber, 0.40)
	g.panel(6.92, 7.46, 0.96, 1.30, -2.20, Color(0.42, 0.66, 1.0), 0.55)   # 屏幕没关
	g.panel(6.6, 8.0, 1.60, 1.72, ZB + 0.02, amber, 0.55)         # 书架底下一条灯带
	g.panel(6.6, 8.0, 2.18, 2.28, ZB + 0.02, amber, 0.45)
	g.pool(Vector3(11.0, 0.045, 0.0), 1.0, ZB + 0.1, 0.2, cold, 0.36)   # 阳台地上的夜色
	g.wash(Vector3(14.6, 3.7, ZB + 0.25), 1.7, Color(1.0, 0.74, 0.42), 0.15)   # 电梯间：顶上的灯带洗着墙，楼层灯一小团红，电梯门映在地上
	g.soft(Vector3(14.6, 2.72, ZB + 0.14), 0.34, Color(1.0, 0.30, 0.20), 0.30)
	g.pool(Vector3(14.6, 0.014, 0.0), 0.75, ZB + 0.15, 0.1, Color(1.0, 0.80, 0.54), 0.30)
	for i in 26:   # 对岸的灯
		var x := -9.0 + i * 1.75 + sin(i * 2.3) * 0.6
		var y := WY + 1.5 + absf(sin(i * 1.7)) * 1.9
		var col: Color = [amber, Color(1.0, 0.86, 0.60), Color(1.0, 0.46, 0.34), Color(0.52, 0.78, 1.0)][(i * 7) % 4]
		g.disc(Vector3(x, y, -36.0), 0.30 + 0.16 * absf(sin(i * 3.1)), col, 0.62)
		g.beam(Vector3(x, WY + 0.55, -35.5), 0.16, 2.6, 0.24, col, 0.30)
	add_child(g.mesh())


func _add_lamps() -> void:
	# 刚好 8 盏灯，兼容渲染器零超限
	_add_lamp(Vector3(2.0, 2.5, -0.5), Color(1.0, 0.87, 0.68), 7.0, 1.35, 0.25)
	_add_lamp(Vector3(5.2, 2.4, -0.5), Color(1.0, 0.86, 0.64), 6.5, 1.55, 0.35)
	_add_lamp(Vector3(8.2, 2.4, -0.5), Color(1.0, 0.86, 0.64), 6.0, 1.45, 0.30)
	_add_lamp(Vector3(11.0, 2.6, -0.7), Color(0.97, 0.93, 0.84), 4.8, 1.05, 0.15)
	_add_lamp(Vector3(14.6, 2.6, -0.4), Color(1.0, 0.88, 0.68), 7.0, 1.20, 0.45)
	_add_lamp(Vector3(20.1, 2.38, -1.25), Color(1.0, 0.78, 0.48), 5.0, 1.55, 0.0)
	_add_lamp(Vector3(23.0, 2.38, -1.25), Color(1.0, 0.78, 0.48), 5.0, 1.55, 0.0)
	_add_lamp(Vector3(26.82, 2.65, -1.3), Color(1.0, 0.80, 0.52), 4.6, 1.45, 0.0)


func _quiet_shadows(n: Node) -> void:
	for mi in n.find_children("*", "MeshInstance3D", true, false):
		if str(mi.name) in ["glass_far", "glass_tower", "led_panel", "led_red", "bulb_new", "oak_floor", "balcony_tile", "terrazzo_new", "garden_paver", "garden_grass"]:
			(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF


func _has_legacy_item() -> bool:
	if stage == null or not is_instance_valid(stage):
		return false
	var w: Variant = stage.get("world")
	if w == null or not (w is Node) or not is_instance_valid(w as Node):
		return false
	var life_v: Variant = (w as Node).get("life")
	if not (life_v is Dictionary):
		var par: Node = (w as Node).get_parent()
		if par != null and is_instance_valid(par):
			life_v = par.get("life")
	if not (life_v is Dictionary):
		return false
	var life: Dictionary = life_v as Dictionary
	var lg: Variant = life.get("legacy")
	if lg is Dictionary:
		var past: Variant = (lg as Dictionary).get("past")
		if past is Array and not (past as Array).is_empty():
			return true
		var kept: Variant = (lg as Dictionary).get("heirlooms")
		if kept is Array and not (kept as Array).is_empty():
			return true
	for key: String in ["rolls", "persons"]:
		var grp: Variant = life.get(key)
		if grp is Dictionary:
			for role_k: Variant in (grp as Dictionary).keys():
				var entry: Variant = (grp as Dictionary)[role_k]
				if entry is Dictionary:
					var hid: Variant = (entry as Dictionary).get("heirloomId")
					if hid != null and str(hid) != "":
						return true
	return false


func _update_legacy_vis() -> void:
	if _legacy_box != null and is_instance_valid(_legacy_box):
		_legacy_box.visible = _has_legacy_item()


func set_season(season: String) -> void:
	super.set_season(season)
	var g := {"spring": "#699856", "summer": "#4f8444", "autumn": "#9d8848", "winter": "#8a8572"}
	(_mat("garden_grass") as ShaderMaterial).set_shader_parameter("col_a", Color(str(g.get(season, "#699856"))))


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
	# 阳台白纱帘随风轻晃
	for c in _curtains:
		var mi: MeshInstance3D = c[0]
		var base_r: float = float(c[1])
		var ph: float = float(c[2])
		mi.rotation.z = base_r + sin(_t * 1.1 + ph) * 0.04
	# 定期安全检查传承/老物件状态
	_legacy_t += delta
	if _legacy_t >= 0.5:
		_legacy_t = 0.0
		_update_legacy_vis()
	# 阳台外的水面和海河共用同一片天空。
	if stage != null and _water_mat != null and stage.sky != null:
		var sk: ShaderMaterial = stage.sky
		Sky3D.pour(_water_mat, sk)
