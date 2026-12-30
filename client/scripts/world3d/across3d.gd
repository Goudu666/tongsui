extends "res://scripts/world3d/set3d.gd"
## 河对岸（content/maps/across.yaml，宽 56 米）的实时 3D。过了铁桥是另一副样子：楼高、路宽、车多，街面干净，也冷一点。
## 从左到右：桥头车站（铁桥的桁架、公交站棚）、老厂（换三回脸：红砖厂房 + 高烟囱 + 职工浴池 → 蓝铁皮围着的工地、
## 塔吊、浇了一半的楼 → 新楼小区的大门、门卫亭、后头一排高层）、少年宫（带廊子的老楼、一排琴房的窗、游泳馆）、
## 市重点（大门、门卫室、伸缩门、校名牌）、商场（橱窗、玻璃门、里头的滚梯；店招跟着年代换）、
## 大书店（整面落地窗、里头一排排书架）、大学（石头门柱、校名、门口一溜小吃摊）、写字楼（老的是白瓷砖外贸楼，青年起换玻璃大楼）。
## 前头是宽马路（双向四车道、中间黄线、隔离栏），后头一排排更高的楼。
## 坐标同 street3d：X = 2D 的 x / 100，地面 Y = 0，人走的线 Z = 0，店面前脸在 FZ，马路在前头。
## 年代：_era_nodes 整批开关（老厂三段、写字楼两段、商场左角的竖屏）；set_look 换店招。

const STALLS := [41.9, 43.1, 47.2]   ## 大学门口三辆小吃车
const FZ := -1.6      ## 店面前脸（比河畔里的街退后一点：人行道宽）
const CURB := 1.6
const Glow := preload("res://scripts/world3d/glow3d.gd")

var _season := "autumn"
var _t := 0.0
var _season_nodes: Dictionary = {}
var _clock_hr: Node3D
var _clock_min: Node3D
var _banners: Array = []            ## [Node3D, phase, amp]
var _screen_mat: ShaderMaterial
var _mall_screen_node: Node3D
var _screen_bands: Array = []       ## [MeshInstance3D, base_y, phase]
var _drift_spring: Array = []       ## [MeshInstance3D, base_pos, phase, speed]


## 玻璃里头点着灯的墙、地、水：不吃外头的光影，白天隔着玻璃也是亮堂堂的一间（平涂，比打灯省）
const LIT := {
	"lit_tile": "#7fc6cf", "lit_grout": "#62aebd", "lit_pool": "#2795ba", "lit_glint": "#c8eeee", "lit_sky": "#eefaf0",
	"lit_mural": "#dcd6cc",
	"lit_lobby": "#d9a566", "lit_lobby2": "#c08a50", "lit_floor": "#a87848", "lit_wood": "#8a4e2a", "lit_wood2": "#ad6f3c", "lit_ceiling": "#ecc88e",
}


func _mat(key: String) -> Material:
	if LIT.has(key) and not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(str(LIT[key]))
		m.vertex_color_use_as_albedo = key == "lit_mural"
		m.vertex_color_is_srgb = true
		_mats[key] = m
	return super._mat(key)


func build(sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 20261201
	look = p_look
	extra_mats = {
		# 白瓷砖外墙（八九十年代的公家楼）：小方砖缝
		"tile_white": [2, "#dcd8cc", "#a8a49a", Vector2(0.24, 0.12), 0.6, 0.6, 0.35, 0.06, 0.0],
		# 玻璃幕墙：偏蓝、亮面，夜里一格格亮（花纹 8 和窗玻璃一样）
		"curtain": [8, "#3a5468", "#000000", Vector2(1.5, 1.0), 0.06, 0.0, 0.0, 0.0, 0.0],
		# 工地围挡：蓝色波纹铁皮
		"fence_blue": [5, "#2f62a0", "#000000", Vector2(0.12, 1.0), 0.6, 1.0, 0.45, 0.08, 0.3],
		"metal_yellow": [0, "#d9a531", "#000000", Vector2.ONE, 0.5, 0.2, 0.3, 0.0, 0.3],
		"granite": [6, "#8e8a86", "#000000", Vector2.ONE, 0.7, 0.4, 0.2, 0.08, 0.0],
		"plaster_cream": [6, "#e3d6b8", "#000000", Vector2.ONE, 0.9, 0.6, 0.5, 0.1, 0.0],
		"mall_stone": [2, "#e3d3b4", "#bfae90", Vector2(1.2, 0.62), 0.8, 0.35, 0.12, 0.05, 0.0],
		"mall_in": [0, "#ecd9b4", "#000000", Vector2.ONE, 0.9, 0.1, 0.0, 0.0, 0.0],
		"mall_floor": [2, "#dcc9a6", "#b39d78", Vector2(0.9, 0.9), 0.8, 0.2, 0.05, 0.05, 0.0],
		"mall_wall": [0, "#e8cfa6", "#000000", Vector2.ONE, 0.9, 0.1, 0.0, 0.0, 0.0],
		"mall_brass": [0, "#c99a4c", "#000000", Vector2.ONE, 0.5, 0.1, 0.0, 0.0, 0.4],
		"mall_wine": [0, "#7a2230", "#000000", Vector2.ONE, 0.6, 0.1, 0.0, 0.0, 0.0],
		"mall_green": [0, "#2f5a4c", "#000000", Vector2.ONE, 0.6, 0.2, 0.05, 0.0, 0.0],
		"mall_lamp": [0, "#fff0cf", "#000000", Vector2.ONE, 0.9, 0.0, 0.0, 0.0, 0.0],
		"palace": [6, "#f0c878", "#000000", Vector2.ONE, 0.9, 0.5, 0.3, 0.06, 0.0],
		"palace_trim": [0, "#fff6e2", "#000000", Vector2.ONE, 0.85, 0.15, 0.0, 0.0, 0.0],
		"aqua_tile": [2, "#9fd6dc", "#d8f0f0", Vector2(0.24, 0.12), 0.5, 0.3, 0.1, 0.02, 0.0],
		"mural": [0, "#ffffff", "#000000", Vector2.ONE, 0.8, 0.0, 0.0, 0.0, 0.0],
		"pool_sign": [0, "#1f6f94", "#000000", Vector2.ONE, 0.7, 0.1, 0.0, 0.0, 0.0],
		"swim_skin": [0, "#f0c3a0", "#000000", Vector2.ONE, 0.8, 0.0, 0.0, 0.0, 0.0],
		"cap_yellow": [0, "#f2b53a", "#000000", Vector2.ONE, 0.7, 0.0, 0.0, 0.0, 0.0],
	}
	extra_glow = {"screen": [0.7, "#5f8fd0"], "mall_lamp": [0.8, "#ffd9a0"], "mall_wall": [0.46, "#e08a48"], "mall_in": [0.36, "#c8783c"], "mall_floor": [0.30, "#b86a34"]}
	extra_mats["screen"] = [0, "#283c55", "#000000", Vector2.ONE, 0.3, 0.0, 0.0, 0.0, 0.0]
	_begin()
	_ground()
	_bridgehead(-8.0, 5.1)
	_youth_palace(12.4, 19.7)
	_key_school(19.7, 26.3)
	_mall(26.3, 36.5)
	_bookstore(36.5, 41.6)
	_university(41.6, 48.1)
	_poles()
	_background_tall()
	_props()
	_commit(self)
	_factory_eras(5.1, 12.4)
	_office_eras(48.1, 56.0)
	_palace_eras()
	_mall_screen()
	_dynamic_parts()
	for mi in find_children("vitrine", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_look(look)
	_props_in(["spring", "summer", "autumn"], [["pots_row", Vector3(19.4, 0, -1.2), 0.0, 1.2]])
	_props_in(["winter"], [["pots_winter", Vector3(19.4, 0, -1.2), 0.0, 1.2], ["snow_heap", Vector3(12.4, 0, -0.95)], ["snow_bank", Vector3(25.2, 0, -0.95)], ["snow_heap", Vector3(41.9, 0, -0.95), 0.0, 0.8]], [[13.0, 24.0, 1.0]])
	set_season(season)


# ======================================================================
# 地面：宽人行道、马路牙子、双向四车道、中间黄线和隔离栏
# ======================================================================

## Blender 做的街上小件（set3d.prop）
func _props() -> void:
	prop("trash_bins", Vector3(10.6, 0, -1.2))
	prop("scooter", Vector3(13.6, 0, -1.15))
	prop("bicycle", Vector3(22.6, 0, -1.1), -0.06)
	prop("bicycle", Vector3(23.5, 0, -1.25), 0.1)
	prop("scooter", Vector3(37.4, 0, -1.0), 3.2)
	prop("trash_bins", Vector3(36.2, 0, -1.2))
	prop("boxes", Vector3(38.6, 0, -1.2))
	prop("bicycle", Vector3(48.2, 0, -1.1))
	prop("cat_sit", Vector3(14.75, 0, -0.95), 0.3)
	# 会动的小东西（critters3d.gd）
	sparrows(Vector3(13.6, 0.0, 0.5), 4)
	sparrows(Vector3(26.5, 0.0, 0.5), 4)


func _ground() -> void:
	bx("pavers", -14.0, 68.0, -0.2, 0.0, FZ - 0.4, CURB)
	# 人行道后头整片补一块略低的地：隔着栏杆、门洞、廊子底下看过去不是黑窟窿
	bx("concrete", -14.0, 68.0, -0.25, -0.01, -40.0, FZ - 0.4)
	bx("curb", -14.0, 68.0, -0.2, 0.0, CURB, CURB + 0.28)
	bx("asphalt", -14.0, 68.0, -0.4, -0.16, CURB + 0.28, 30.0)
	var x := -13.0
	while x < 68.0:
		bx("paint", x, x + 2.4, -0.16, -0.155, 5.3, 5.42)
		bx("paint", x + 1.2, x + 3.6, -0.16, -0.155, 12.6, 12.72)
		x += 5.0
	# 中间双黄线、隔离栏
	bx("metal_yellow", -14.0, 68.0, -0.16, -0.154, 8.85, 8.95)
	bx("metal_yellow", -14.0, 68.0, -0.16, -0.154, 9.05, 9.15)
	var px := -13.0
	while px < 68.0:
		bx("metal_white", px - 0.03, px + 0.03, -0.16, 0.75, 8.97, 9.03)
		px += 2.0
	bx("metal_white", -14.0, 68.0, 0.62, 0.68, 8.97, 9.03)
	bx("metal_white", -14.0, 68.0, 0.3, 0.34, 8.97, 9.03)
	bx("paint", -14.0, 68.0, -0.16, -0.155, CURB + 0.5, CURB + 0.6)
	# 人行道上的盲道（黄的一条）、树池
	bx("metal_yellow", -14.0, 68.0, 0.0, 0.006, 0.55, 0.85)
	for wx in [6.0, 22.0, 38.5, 54.0]:
		cyl("metal", Vector3(wx, -0.163, 3.8), 0.33, 0.33, 0.012, 16)


# ======================================================================
# 一段一段
# ======================================================================

## 桥头车站：左边是过河的铁桥（钢桁架往后斜着走），桥头一个公交站棚，站牌
func _bridgehead(x0: float, x1: float) -> void:
	# 桥面：从左后方斜着过来，落到路口
	var bz := -6.0
	bx("concrete", x0, x1 - 2.0, -0.2, 0.0, bz - 6.0, FZ - 0.4)
	bx("concrete", x0 - 6.0, x0 + 4.0, 0.35, 0.75, bz - 7.0, bz + 1.0)
	# 钢桁架：上下弦、斜腹杆（铆钉铁，刷灰绿）
	for side in [bz - 6.6, bz + 0.6]:
		var sz: float = side
		tube("metal_green", PackedVector3Array([Vector3(x0 - 6.0, 0.75, sz), Vector3(x0 + 3.6, 0.75, sz)]), 0.08, 6)
		tube("metal_green", PackedVector3Array([Vector3(x0 - 6.0, 5.2, sz), Vector3(x0 + 2.4, 5.2, sz)]), 0.09, 6)
		var k := 0
		var tx := x0 - 6.0
		while tx < x0 + 2.4:
			tube("metal_green", PackedVector3Array([Vector3(tx, 0.75, sz), Vector3(tx, 5.2, sz)]), 0.06, 6)
			var nx := tx + 1.6
			var a := Vector3(tx, 0.75 if k % 2 == 0 else 5.2, sz)
			var b := Vector3(nx, 5.2 if k % 2 == 0 else 0.75, sz)
			tube("metal_green", PackedVector3Array([a, b]), 0.05, 6)
			tx = nx
			k += 1
		tube("metal_green", PackedVector3Array([Vector3(x0 + 2.4, 5.2, sz), Vector3(x0 + 3.6, 0.75, sz)]), 0.08, 6)
	# 上头的横撑
	var cx := x0 - 5.2
	while cx < x0 + 2.4:
		tube("metal_green", PackedVector3Array([Vector3(cx, 5.2, bz - 6.6), Vector3(cx, 5.2, bz + 0.6)]), 0.04, 5)
		cx += 1.6
	# 桥头石墩
	bx("granite", x0 + 3.4, x0 + 4.2, 0.0, 1.6, bz - 7.2, bz - 6.0)
	bx("granite", x0 + 3.4, x0 + 4.2, 0.0, 1.6, bz + 0.2, bz + 1.4)
	# 公交站棚：两根柱、一块顶、背板是广告灯箱
	var s0 := 0.6
	var s1 := 3.6
	for lx in [s0 + 0.1, s1 - 0.1]:
		cyl("chrome", Vector3(lx, 0, -0.9), 0.04, 0.04, 2.6, 8)
	bx("metal_white", s0 - 0.15, s1 + 0.15, 2.6, 2.7, -1.35, 0.15)
	bx("vitrine", s0 + 0.1, s1 - 0.1, 0.35, 2.5, -1.0, -0.99)
	for ry in [0.33, 1.42, 2.5]:
		bx("chrome", s0 + 0.1, s1 - 0.1, ry, ry + 0.035, -1.02, -0.97)
	bx("chrome", s0 + 1.62, s0 + 1.66, 0.33, 2.5, -1.02, -0.97)
	# 右边一块广告灯箱：汽水；左边一张线路图
	bx("metal", s1 - 1.28, s1 - 0.2, 0.5, 2.3, -1.0, -0.9)
	bx("paint", s1 - 1.22, s1 - 0.26, 0.56, 2.24, -0.9, -0.89, Color("#e8593c"))
	bx("paint", s1 - 1.22, s1 - 0.26, 0.56, 1.0, -0.89, -0.885, Color("#f6c445"))
	cyl("paint", Vector3(s1 - 0.74, 0.74, -0.86), 0.13, 0.13, 0.62, 12, Color("#f3efe4"))
	cyl("paint", Vector3(s1 - 0.74, 1.36, -0.86), 0.13, 0.05, 0.22, 12, Color("#2f7d8c"))
	cyl("paint", Vector3(s1 - 0.74, 1.58, -0.86), 0.05, 0.05, 0.12, 12, Color("#2f7d8c"))
	_label("桔子汽水", Vector3(s1 - 0.74, 2.0, -0.87), 0.0042, Color("#fff4dc"))
	bx("metal_white", s0 + 0.35, s0 + 1.4, 1.5, 2.1, -0.98, -0.95)
	bx("sign_green", s0 + 0.35, s0 + 1.4, 1.98, 2.1, -0.95, -0.94)
	for r in 2:
		var ly := 1.8 - r * 0.17
		bx("sign_red" if r else "metal_green", s0 + 0.44, s0 + 1.31, ly, ly + 0.018, -0.95, -0.94)
		for q in 7:
			bx("metal", s0 + 0.44 + q * 0.14, s0 + 0.47 + q * 0.14, ly - 0.012, ly + 0.03, -0.94, -0.932)
	bx("metal", s0 + 0.3, s1 - 1.5, 0.42, 0.46, -0.9, -0.6)
	bx("sign_green", s0 + 0.2, s0 + 1.6, 2.72, 2.98, -0.6, -0.56)
	_label("桥头站", Vector3(s0 + 0.9, 2.85, -0.555), 0.006, Color("#f4eee1"))
	cyl("metal", Vector3(4.4, 0, -0.45), 0.04, 0.04, 2.6, 8)
	bx("metal_white", 4.1, 4.7, 1.9, 2.6, -0.49, -0.41)
	_label("6路\n13路\n过河", Vector3(4.4, 2.25, -0.405), 0.0042, Color("#2c6b56"))
	_shop_light(Vector3((s0 + s1) / 2.0, 2.4, -0.5), 0.7)
	_tree(Vector3(-2.2, 0, -1.2), 0.95, "huai")


## 少年宫：一栋三层老楼，一层是带拱的廊子，二三层一排琴房的窗；右头一间游泳馆（大玻璃窗，里头一池蓝水）
func _youth_palace(x0: float, x1: float) -> void:
	var z := FZ - 1.2
	var pool0 := x1 - 2.4
	# 主楼：奶黄抹灰，二三层窗
	upper_floors("palace", x0, pool0, FLOOR_H, 2, z, z - 10.0, 1.0, 1.55, 0.55, FLOOR_H)
	# 一层：廊子。柱子只留四根，后墙露得出来：一头开门，剩下一整面马赛克壁画，这一段就看它
	bx("palace", x0, pool0, 0.0, FLOOR_H, z - 3.0, z - 2.7)
	bx("palace", x0, pool0, FLOOR_H - 0.35, FLOOR_H, z - 2.7, z)
	bx("granite", x0, pool0, -0.02, 0.18, z - 2.7, z + 0.1)
	# 三根柱子：两根夹着门，一根在右头，中间三米敞着，壁画整幅看得见
	var cols := [x0 + 0.2, x0 + 1.62, pool0 - 0.2]
	for i in cols.size():
		var px: float = cols[i]
		bx("palace_trim", px - 0.16, px + 0.16, 0.18, FLOOR_H - 0.35, z - 0.25, z + 0.05)
		bx("granite", px - 0.22, px + 0.22, 0.18, 0.4, z - 0.3, z + 0.1)
		# 柱子上一班一块牌子
		bx("mural", px - 0.12, px + 0.12, 1.35, 2.2, z + 0.05, z + 0.08, Color(["#d9485f", "#2e8b7a", "#e39a2d"][i]))
		_label(["音\n乐", "美\n术", "舞\n蹈"][i], Vector3(px, 1.775, z + 0.085), 0.0048, Color("#fff6e2"))
	_dry(Vector3(x0, -0.05, z - 2.9), Vector3(pool0, FLOOR_H - 0.36, z + 0.1))
	for wx: float in [x0 + 0.5, x0 + 1.02]:
		bx("wood_red", wx, wx + 0.49, 0.18, 2.3, z - 2.72, z - 2.66)
	_mural(x0 + 1.95, pool0 - 0.5, 0.3, FLOOR_H - 0.42, z - 2.69)
	# 长椅（等孩子下课的大人坐的）
	for bxp in [x0 + 1.2, x0 + 3.6]:
		bx("wood", bxp, bxp + 1.3, 0.62, 0.66, z - 2.55, z - 2.25)
		for lx in [bxp + 0.08, bxp + 1.22]:
			bx("metal", lx - 0.02, lx + 0.02, 0.18, 0.62, z - 2.5, z - 2.3)
	# 楼顶正中一块山花、红五星
	var mid := (x0 + pool0) / 2.0
	bx("palace", mid - 1.6, mid + 1.6, FLOOR_H * 3.0 + 0.55, FLOOR_H * 3.0 + 1.5, z - 0.3, z + 0.02)
	bx("sign_red", mid - 0.25, mid + 0.25, FLOOR_H * 3.0 + 0.8, FLOOR_H * 3.0 + 1.3, z + 0.02, z + 0.06)
	bx("sign_red", mid - 2.2, mid + 2.2, FLOOR_H - 0.3, FLOOR_H + 0.12, z + 0.06, z + 0.12)
	_label("少 年 宫", Vector3(mid, FLOOR_H - 0.09, z + 0.125), 0.0085, Color("#f3d98a"))
	# 游泳馆：矮一点，整面大玻璃，里头一池水
	bx("palace_trim", pool0, x1, 0.0, 0.5, z, z + 0.05)
	wall("palace_trim", pool0, x1, 0.0, 4.6, z, 0.3, [Rect2(pool0 + 0.25, 0.5, x1 - pool0 - 0.5, 3.4)])
	bx("vitrine", pool0 + 0.25, x1 - 0.25, 0.5, 3.9, z - 0.2, z - 0.19)
	_room(pool0 + 0.3, x1 - 0.3, 0.0, 4.2, z, 6.0, "lit_tile", "lit_tile")
	_pool_hall(pool0 + 0.3, x1 - 0.3, z)
	bx("palace_trim", pool0, x1, 4.6, 5.0, z - 6.2, z + 0.05)
	# 玻璃分格；池子里两道浮标、墙上一条蓝腰线、救生圈、扶梯
	bx("metal_white", (pool0 + x1) / 2.0 - 0.025, (pool0 + x1) / 2.0 + 0.025, 0.5, 3.9, z - 0.22, z - 0.16)
	bx("metal_white", pool0 + 0.25, x1 - 0.25, 2.55, 2.6, z - 0.22, z - 0.16)
	# 门头：一块蓝底白字的牌子，底下一道浪
	bx("pool_sign", pool0 + 0.3, x1 - 0.3, 4.0, 4.5, z + 0.05, z + 0.1)
	_wave("palace_trim", pool0 + 0.36, x1 - 0.36, 4.07, 0.035, z + 0.105)
	_label("游 泳 馆", Vector3((pool0 + x1) / 2.0, 4.29, z + 0.11), 0.0062, Color("#fff6e2"))
	_add_lamp(Vector3((pool0 + x1) / 2.0, 3.0, z - 2.6), Color(0.86, 0.95, 1.0), 7.0, 2.2, 0.35)
	_lamp_wall(Vector3(mid, FLOOR_H - 0.45, z - 1.4))
	# 树往老厂那头让：原来的影子整片盖在少年宫的招牌和壁画上，白天一直是灰的
	_tree(Vector3(x0 - 0.95, 0, -0.9), 1.05, "huai")


## 一道浪：细细一条起伏的带子，立着贴在墙上
func _wave(key: String, x0: float, x1: float, y: float, amp: float, z: float, thick := 0.03) -> void:
	var n := maxi(8, int((x1 - x0) / 0.11))
	var pts := PackedVector3Array()
	for i in n + 1:
		var u := float(i) / n
		pts.append(Vector3(lerpf(x0, x1, u), y + sin(u * (x1 - x0) * 7.0) * amp, z))
	tube(key, pts, thick * 0.5, 4)


## 游泳馆里头：水面抬到窗台那么高，站在街上就看得见一池蓝水、浮标、三个戴泳帽的孩子；
## 后墙上一排高窗透亮，墙上画着浪，挂着救生圈和「水深」牌子
func _pool_hall(x0: float, x1: float, z: float) -> void:
	var back := z - 6.0
	var top := 0.46
	# 池沿和水
	bx("palace_trim", x0, x1, 0.0, top + 0.05, z - 0.95, z - 0.6)
	bx("lit_pool", x0, x1, 0.0, top, back + 0.5, z - 0.95)
	bx("palace_trim", x0, x1, 0.0, top + 0.12, back, back + 0.5)
	# 水面上的光：长短不一的亮条，近的宽、远的窄
	for i in 16:
		var lz := z - 1.15 - i * 0.27
		var cx := x0 + 0.2 + fmod(i * 0.77, 1.0) * (x1 - x0 - 0.7)
		var w := 0.16 + fmod(i * 0.41, 0.3)
		bx("lit_glint", cx, minf(cx + w, x1 - 0.05), top, top + 0.004, lz, lz + 0.035)
	# 两道浮标
	for li in 2:
		var lx := x0 + (x1 - x0) * (0.34 + li * 0.34)
		var bz := back + 0.6
		var k := 0
		while bz < z - 1.05:
			bx("sign_red" if k % 2 == 0 else "metal_white", lx, lx + 0.06, top, top + 0.05, bz, bz + 0.2)
			bz += 0.22
			k += 1
	# 三个学游泳的：泳帽露在水面上，前头推着打水板
	for one: Array in [[0.17, -2.0, "sign_red"], [0.52, -3.1, "cap_yellow"], [0.83, -2.4, "sign_red"]]:
		var at := Vector3(x0 + (x1 - x0) * float(one[0]), top, z + float(one[1]))
		cyl("swim_skin", at, 0.085, 0.09, 0.09, 8)
		cyl(one[2], at + Vector3(0, 0.09, 0), 0.098, 0.05, 0.09, 8)
		bc("palace_trim", at + Vector3(0.0, 0.03, 0.3), Vector3(0.24, 0.03, 0.3))
		for dx in [-0.1, 0.1]:
			bc("swim_skin", at + Vector3(dx, 0.045, 0.16), Vector3(0.045, 0.045, 0.24))
	# 两边的墙暗一档，看得出是个往里去的厅
	for sx in [x0, x1 - 0.01]:
		bx("lit_grout", sx, sx + 0.01, 0.0, 4.18, back, z - 0.32)
	# 后墙：砖缝、高窗、蓝腰线、浪、救生圈
	for i in 9:
		bx("lit_grout", x0, x1, 0.75 + i * 0.4, 0.765 + i * 0.4, back, back + 0.008)
	for i in 6:
		var gx := x0 + (i + 0.5) * (x1 - x0) / 6.0
		bx("lit_grout", gx, gx + 0.015, 0.6, 4.2, back, back + 0.008)
	for i in 3:
		var wx := x0 + 0.1 + i * (x1 - x0 - 0.1) / 3.0
		bx("lit_sky", wx, wx + (x1 - x0 - 0.1) / 3.0 - 0.1, 2.5, 3.7, back + 0.01, back + 0.03)
	bx("pool_sign", x0, x1, 1.05, 1.5, back + 0.01, back + 0.03)
	_wave("palace_trim", x0, x1, 1.33, 0.05, back + 0.05, 0.05)
	_wave("lit_glint", x0, x1, 1.19, 0.04, back + 0.05, 0.04)
	var ring := PackedVector3Array()
	for i in 13:
		ring.append(Vector3((x0 + x1) / 2.0 + cos(TAU * i / 12.0) * 0.2, 2.02 + sin(TAU * i / 12.0) * 0.2, back + 0.08))
	tube("sign_red", ring, 0.05, 6)
	# 池边的扶梯
	for rx in [x1 - 0.55, x1 - 0.2]:
		tube("chrome", PackedVector3Array([Vector3(rx, top, z - 1.2), Vector3(rx, top + 0.62, z - 1.15), Vector3(rx, top + 0.66, z - 0.88), Vector3(rx, top, z - 0.78)]), 0.022, 6)


## 少年宫门前跟着年代换的：小时候是一块招生的宣传栏，后来才有自动售货机
func _palace_eras() -> void:
	var z := FZ
	var kid := Node3D.new()
	add_child(kid)
	_begin()
	var x := 19.85
	for px in [x, x + 1.25]:
		bx("metal_green", px - 0.035, px + 0.035, 0.0, 2.0, z + 0.32, z + 0.39)
	bx("metal_green", x - 0.12, x + 1.37, 1.98, 2.08, z + 0.2, z + 0.5)
	bx("paper", x + 0.03, x + 1.22, 0.75, 1.95, z + 0.33, z + 0.36, Color("#f2efe6"))
	bx("sign_red", x + 0.03, x + 1.22, 1.68, 1.95, z + 0.36, z + 0.37)
	_label_in(kid, "暑期班招生", Vector3(x + 0.625, 1.815, z + 0.375), 0.0033, Color("#f3d98a"))
	# 四张小画：太阳、鱼、房子、花（隔着两米只认得出颜色和大形）
	var cols := ["#f2b13c", "#4aa9c8", "#d9485f", "#2e8b7a"]
	for i in 4:
		var cx := x + 0.2 + i * 0.285
		bx("mural", cx - 0.12, cx + 0.12, 1.3, 1.6, z + 0.36, z + 0.366, Color(cols[i]))
		bx("mural", cx - 0.07, cx + 0.07, 1.38, 1.5, z + 0.366, z + 0.37, Color(cols[(i + 2) % 4]))
		for k in 3:
			bx("mural", cx - 0.11, cx + 0.11 - k * 0.03, 0.9 + k * 0.1, 0.925 + k * 0.1, z + 0.36, z + 0.366, Color("#6d6470"))
	_commit(kid)
	_era_nodes.append([kid, 0, 1])
	var late := Node3D.new()
	add_child(late)
	_begin()
	prop("vending", Vector3(20.6, 0, -1.2))
	_commit(late)
	_era_nodes.append([late, 2, 4])


## 少年宫廊子里的壁画：天上一轮大太阳、一枚火箭、两只鸽子，底下几道山和河
func _mural(x0: float, x1: float, y0: float, y1: float, z: float) -> void:
	var w := x1 - x0
	var h := y1 - y0
	bx("palace_trim", x0 - 0.08, x1 + 0.08, y0 - 0.08, y1 + 0.08, z, z + 0.03)
	bx("lit_mural", x0, x1, y0, y1, z + 0.03, z + 0.05, Color("#3d9ccb"))
	bx("lit_mural", x0, x1, y0, y0 + h * 0.62, z + 0.05, z + 0.055, Color("#6dbfdf"))
	var st := _tool("lit_mural")
	var disc := func(cx: float, cy: float, rx: float, ry: float, dz: float, col: Color, a0 := 0.0, a1 := TAU) -> void:
		var c := Vector3(x0 + w * cx, y0 + h * cy, z + dz)
		for i in 28:
			var p := lerpf(a0, a1, i / 28.0)
			var q := lerpf(a0, a1, (i + 1) / 28.0)
			_tri(st, c, c + Vector3(cos(q) * rx, sin(q) * ry, 0), c + Vector3(cos(p) * rx, sin(p) * ry, 0), Vector3.BACK, col)
	disc.call(0.40, 0.60, h * 0.36, h * 0.36, 0.060, Color("#ffd878"))
	disc.call(0.40, 0.60, h * 0.27, h * 0.27, 0.064, Color("#f58a3c"))
	disc.call(0.16, 0.0, w * 0.30, h * 0.40, 0.068, Color("#4f9e6a"), 0.0, PI)
	disc.call(0.78, 0.0, w * 0.22, h * 0.34, 0.070, Color("#2f7f6c"), 0.0, PI)
	disc.call(0.48, 0.0, w * 0.26, h * 0.20, 0.074, Color("#f2c14e"), 0.0, PI)
	# 火箭：红头、白身，斜着往上去
	var r := func(pts: Array, col: Color) -> void:
		for i in range(1, pts.size() - 1):
			_tri(st, pts[0], pts[i + 1], pts[i], Vector3.BACK, col)
	var at := func(u: float, v: float) -> Vector3:
		var q := Vector2(u, v).rotated(-0.42) * h
		return Vector3(x0 + w * 0.80 + q.x, y0 + h * 0.66 + q.y, z + 0.078)
	r.call([at.call(-0.07, -0.20), at.call(0.07, -0.20), at.call(0.07, 0.12), at.call(-0.07, 0.12)], Color("#fff8ea"))
	r.call([at.call(-0.07, 0.12), at.call(0.07, 0.12), at.call(0.0, 0.29)], Color("#d9483f"))
	r.call([at.call(-0.07, -0.20), at.call(-0.07, -0.04), at.call(-0.15, -0.24)], Color("#d9483f"))
	r.call([at.call(0.07, -0.20), at.call(0.15, -0.24), at.call(0.07, -0.04)], Color("#d9483f"))
	r.call([at.call(-0.05, -0.21), at.call(0.0, -0.38), at.call(0.05, -0.21)], Color("#ffb03c"))
	for d: Array in [[0.12, 0.80, 1.0], [0.24, 0.90, 0.7]]:   # 鸽子
		var c := Vector3(x0 + w * d[0], y0 + h * d[1], z + 0.078)
		var k: float = d[2] * h * 0.10
		r.call([c + Vector3(-1.2, 0.0, 0) * k, c + Vector3(-0.1, -0.35, 0) * k, c + Vector3(1.1, 0.1, 0) * k], Color("#ffffff"))
		r.call([c + Vector3(-0.3, -0.1, 0) * k, c + Vector3(0.4, -0.1, 0) * k, c + Vector3(-0.2, 1.1, 0) * k], Color("#ffffff"))


## 市重点：大门（两根方柱、伸缩门、门卫室），往后是教学楼（白瓷砖、一排排窗），门柱上竖的校名牌
func _key_school(x0: float, x1: float) -> void:
	var z := FZ
	var g0 := 21.7
	var g1 := 24.4
	# 院墙：矮砖墙 + 铁栏杆
	for seg in [[x0, g0 - 0.35], [g1 + 0.35, x1]]:
		var a: float = seg[0]
		var b: float = seg[1]
		bx("brick_grey", a, b, 0.0, 0.7, z - 0.25, z)
		bx("concrete", a - 0.03, b + 0.03, 0.7, 0.78, z - 0.28, z + 0.03)
		var k := a + 0.12
		while k < b:
			bx("metal", k - 0.012, k + 0.012, 0.78, 1.9, z - 0.14, z - 0.11)
			k += 0.16
		bx("metal", a, b, 1.82, 1.86, z - 0.15, z - 0.1)
	# 门柱
	for gx in [g0 - 0.35, g1]:
		bx("granite", gx, gx + 0.35, 0.0, 2.6, z - 0.35, z + 0.05)
		bx("granite", gx - 0.04, gx + 0.39, 2.6, 2.72, z - 0.39, z + 0.09)
	bx("paper", g0 - 0.3, g0 - 0.05, 0.6, 2.4, z + 0.05, z + 0.07, Color("#f2efe6"))
	_label("第\n一\n中\n学", Vector3(g0 - 0.175, 1.5, z + 0.075), 0.0058, Color("#2b2a33"))
	# 伸缩门：半拉开，一节节交叉的铁条
	var k2 := g0
	while k2 < g0 + 1.4:
		tube("chrome", PackedVector3Array([Vector3(k2, 0.15, z - 0.15), Vector3(k2 + 0.18, 1.3, z - 0.15)]), 0.012, 4)
		tube("chrome", PackedVector3Array([Vector3(k2, 1.3, z - 0.15), Vector3(k2 + 0.18, 0.15, z - 0.15)]), 0.012, 4)
		k2 += 0.18
	bx("chrome", g0, g0 + 1.44, 1.26, 1.32, z - 0.2, z - 0.1)
	bx("metal", g0 + 1.4, g0 + 1.6, 0.0, 1.4, z - 0.25, z - 0.05)
	# 门里：水泥地、旗杆、门卫室
	bx("concrete", g0, g1, -0.2, 0.002, -14.0, z)
	cyl("chrome", Vector3((g0 + g1) / 2.0, 0, -9.0), 0.05, 0.035, 9.0, 8)
	bx("lantern", (g0 + g1) / 2.0 + 0.04, (g0 + g1) / 2.0 + 1.1, 8.1, 8.8, -9.01, -8.99)
	bx("plaster", x0 + 0.3, g0 - 0.6, 0.0, 2.5, z - 2.9, z - 0.6)
	bx("concrete", x0 + 0.2, g0 - 0.5, 2.5, 2.62, z - 3.0, z - 0.5)
	window(x0 + 0.6, 1.0, 0.9, 1.0, z - 0.6)
	# 教学楼：五层白瓷砖，退在操场后头
	upper_floors("tile_white", x0 - 0.5, x1 + 0.5, 0.0, 5, -12.0, -22.0, 1.4, 1.9)
	bx("sign_red", x0 + 1.5, x1 - 1.5, 15.7, 16.3, -11.98, -11.93)
	_label("好好学习  天天向上", Vector3((x0 + x1) / 2.0, 16.0, -11.92), 0.0105, Color("#f3d98a"))
	_lamp_post(Vector3(g1 + 0.18, 2.72, z - 0.15), 0.35, 0.7)
	_tree(Vector3(x1 - 1.0, 0, -3.0), 1.1, "huai")
	_tree(Vector3(x0 + 2.9, 0, -4.5), 0.95, "huai")


## 商场：四层，一层整排橱窗、中间转门；里头看得见滚梯；楼上是窗带。店招按年代换（set_look）
func _mall(x0: float, x1: float) -> void:
	var z := FZ
	var e1 := 33.2            # 商场到这儿，右头一截是西餐馆
	var d0 := 30.0
	var d1 := 32.4
	upper_floors("mall_stone", x0, x1, FLOOR_H + 1.55, 2, z, z - 14.0, 2.0, 2.4, 0.55, FLOOR_H + 1.4)
	# 门脸：奶油色的石头柱子，柱子当中一整面玻璃，看得进里头两层高的大厅
	var piers := [x0, 28.05, d0 - 0.32, d1 + 0.1, e1]
	for k in piers.size():
		var px: float = piers[k]
		var w := 0.34 if k > 0 else 0.62
		bx("mall_stone", px, px + w, 0.0, 3.62, z - 0.4, z + 0.10)
		bx("granite", px - 0.03, px + w + 0.03, 0.0, 0.34, z - 0.4, z + 0.14)
		bx("mall_brass", px + 0.05, px + w - 0.05, 3.42, 3.47, z + 0.10, z + 0.12)
	bx("mall_stone", x0, x1, 3.62, FLOOR_H + 1.55, z - 0.4, z + 0.10)
	bx("mall_brass", x0, x1, 3.60, 3.66, z + 0.10, z + 0.14)
	for r: Array in [[x0 + 0.62, 28.05], [28.39, d0 - 0.32], [d1 + 0.44, e1]]:
		var a: float = r[0]
		var c: float = r[1]
		bx("mall_stone", a, c, 0.0, 0.42, z - 0.4, z)
		bx("vitrine", a, c, 0.42, 3.62, z - 0.25, z - 0.24)
		bx("mall_brass", a, c, 0.42, 0.47, z - 0.27, z - 0.2)
		bx("mall_brass", a, c, 2.86, 2.90, z - 0.27, z - 0.2)
		bx("wood_light", a, c, 0.0, 0.45, z - 1.1, z - 0.4)
		var mx := a + 0.42
		while mx < c - 0.3:
			_mannequin(Vector3(mx, 0.45, z - 0.72), [Color("#c9473c"), Color("#efe6d2"), Color("#3f5f8a"), Color("#d9a531"), Color("#7a4a6b")][int(mx * 7.0) % 5], int(mx * 10.0) % 2 == 0)
			mx += 0.86
	# 大厅
	var back := z - 8.6
	_dry(Vector3(x0 + 0.3, -0.05, back), Vector3(x1 - 0.3, 5.2, z))
	bx("mall_floor", x0 + 0.3, x1 - 0.3, -0.02, 0.006, back, z)
	bx("mall_wall", x0 + 0.3, x1 - 0.3, 0.0, 5.4, back - 0.1, back)
	bx("mall_wall", x0 + 0.2, x0 + 0.3, 0.0, 5.4, back, z - 0.4)
	bx("mall_wall", e1 + 0.1, e1 + 0.2, 0.0, 5.4, back, z - 0.4)
	bx("mall_wall", x0 + 0.3, x1 - 0.3, 5.2, 5.3, back, z - 0.4)
	# 二层的回廊：一道楼板、玻璃栏板、铜扶手，后头还是铺子
	bx("mall_in", x0 + 0.3, e1 + 0.1, 2.72, 3.0, back, z - 6.2)
	bx("mall_brass", x0 + 0.3, e1 + 0.1, 2.70, 2.75, z - 6.2, z - 6.16)
	bx("mall_brass", x0 + 0.3, e1 + 0.1, 3.86, 3.92, z - 6.24, z - 6.16)
	bx("vitrine", x0 + 0.3, e1 + 0.1, 3.0, 3.86, z - 6.21, z - 6.2)
	# 一层三家铺子、二层三家：门框、货架上一格格的货
	for f in 2:
		var y := 3.0 * f
		for k in 3:
			var bx0 := x0 + 0.55 + k * 2.12
			bx("mall_brass", bx0 - 0.04, bx0 + 1.94, y + 2.18, y + 2.24, back + 0.01, back + 0.1)
			for e: float in [bx0 - 0.04, bx0 + 1.88]:
				bx("mall_brass", e, e + 0.06, y, y + 2.2, back + 0.01, back + 0.1)
			for sh in 4:
				bx("wood_light", bx0, bx0 + 1.86, y + 0.45 + sh * 0.44, y + 0.48 + sh * 0.44, back + 0.02, back + 0.22)
				for g in 7:
					if (g * 3 + sh * 5 + k) % 6 == 0:
						continue
					var gh := 0.14 + 0.05 * float((g + sh * 2 + k) % 4)
					bx("goods", bx0 + 0.08 + g * 0.255, bx0 + 0.26 + g * 0.255, y + 0.48 + sh * 0.44, y + 0.48 + sh * 0.44 + gh, back + 0.04, back + 0.2,
						[Color("#c9473c"), Color("#efe6d2"), Color("#d9a531"), Color("#3f7f78"), Color("#8a5a7a"), Color("#e6a18a")][(g + sh + k * 2) % 6])
	# 两根圆柱、扶梯斜着上二楼
	for cxp: float in [28.4, 32.6]:
		cyl("mall_in", Vector3(cxp, 0.0, z - 5.6), 0.24, 0.24, 5.2, 18)
		cyl("mall_brass", Vector3(cxp, 0.0, z - 5.6), 0.3, 0.3, 0.14, 18)
	for side: float in [z - 3.1, z - 4.2]:
		var run := Transform3D(Basis(Vector3.BACK, 0.60), Vector3(30.55, 1.72, side))
		Kit.box_into(_tool("mall_in"), Vector3(4.6, 0.5, 0.06), run)
		Kit.box_into(_tool("vitrine"), Vector3(4.6, 0.5, 0.03), run.translated_local(Vector3(0, 0.5, 0)))
		Kit.box_into(_tool("rubber"), Vector3(4.7, 0.07, 0.09), run.translated_local(Vector3(0, 0.78, 0)))
	for i in 13:
		bx("chrome", 28.75 + i * 0.285, 29.05 + i * 0.285, 0.18 + i * 0.196, 0.24 + i * 0.196, z - 4.2, z - 3.1)
	# 挂着的一串圆灯，高高低低
	for i in 9:
		var at := Vector3(27.6 + i * 0.62, 3.45 + 0.42 * float((i * 4) % 5) / 4.0, z - 2.2 - 0.9 * float((i * 7) % 4) / 3.0)
		tube("mall_brass", PackedVector3Array([at, Vector3(at.x, 5.2, at.z)]), 0.008, 4)
		var b := MeshInstance3D.new()
		b.mesh = Kit.ellipsoid(Vector3.ONE * (0.12 + 0.03 * (i % 3)), 12, 8)
		b.material_override = _mat("mall_lamp")
		b.position = at
		b.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(b)
	prop("monstera", Vector3(d0 + 0.3, 0, z - 1.0), 0.0, 1.1)
	prop("monstera", Vector3(d1 - 0.25, 0, z - 1.0), 1.2, 1.1)
	# 门：两扇玻璃门开着一扇，门头一片铜边的雨搭，底下一排小灯
	bx("mall_brass", d0 + 0.02, d0 + 0.07, 0.0, 2.9, z - 0.3, z - 0.22)
	bx("mall_brass", d1 + 0.05, d1 + 0.1, 0.0, 2.9, z - 0.3, z - 0.22)
	bx("vitrine", d0 + 0.07, d0 + 0.8, 0.0, 2.86, z - 0.3, z - 0.28)
	bx("vitrine", d1 - 0.68, d1 + 0.05, 0.0, 2.86, z - 0.3, z - 0.28)
	bx("vitrine", d0 + 0.05, d1 + 0.05, 2.95, 3.62, z - 0.3, z - 0.28)
	bx("granite", d0 - 0.4, d1 + 0.5, 0.0, 0.1, z, z + 0.9)
	bx("mall_brass", d0 - 0.7, d1 + 0.8, 2.92, 3.02, z, z + 1.35)
	for i in 6:
		bx("mall_lamp", d0 - 0.4 + i * 0.58, d0 - 0.24 + i * 0.58, 2.905, 2.92, z + 0.75, z + 0.95)
	# 招牌：酒红的一块，金边金字；两头露着石头墙，不再满墙通红
	var s0 := 27.9
	var s1 := 32.6
	bx("mall_wine", s0, s1, 3.80, 4.56, z + 0.10, z + 0.22)
	for e: Array in [[s0, s1, 3.80, 3.84], [s0, s1, 4.52, 4.56], [s0, s0 + 0.04, 3.80, 4.56], [s1 - 0.04, s1, 3.80, 4.56]]:
		bx("mall_brass", e[0], e[1], e[2], e[3], z + 0.22, z + 0.25)
	_labels["mall"] = _label("百 货 大 楼", Vector3((s0 + s1) / 2.0, 4.18, z + 0.235), 0.0135, Color("#ffdf9a"))
	_restaurant(e1 + 0.34, x1)
	_mall_night(x0, e1, d0, d1)


## 西餐馆：墨绿的木头门脸、条纹雨棚，窗里一张张铺白桌布的小桌，一桌一盏小灯
func _restaurant(x0: float, x1: float) -> void:
	var z := FZ
	bx("mall_green", x0, x1, 0.0, 0.62, z - 0.3, z + 0.12)
	bx("mall_green", x0, x1, 2.62, 3.60, z - 0.3, z + 0.12)
	for px: float in [x0, x0 + 1.02, x1 - 0.16]:
		bx("mall_green", px, px + 0.14, 0.0, 2.7, z - 0.3, z + 0.14)
	bx("vitrine", x0 + 0.1, x1 - 0.1, 0.0, 2.62, z - 0.2, z - 0.19)
	bx("mall_wall", x0, x1, 0.0, 3.4, z - 3.3, z - 3.2)
	bx("wood", x0, x1, 0.0, 1.0, z - 3.2, z - 3.14)
	for k in 2:   # 墙上两幅小画
		var px := x0 + 0.55 + k * 1.25
		bx("mall_brass", px, px + 0.66, 1.45, 2.05, z - 3.2, z - 3.16)
		bx("goods", px + 0.06, px + 0.60, 1.51, 1.99, z - 3.16, z - 3.15, [Color("#7d9a8c"), Color("#c98a5e")][k])
	for k in 2:
		var tx := x0 + 1.55 + k * 0.95
		cyl("paint", Vector3(tx, 0.0, z - 1.1 - 0.9 * k), 0.36, 0.33, 0.76, 14)
		cyl("mall_brass", Vector3(tx, 0.76, z - 1.1 - 0.9 * k), 0.05, 0.02, 0.2, 8)
		cyl("mall_lamp", Vector3(tx, 0.95, z - 1.1 - 0.9 * k), 0.1, 0.05, 0.12, 10)
	# 条纹雨棚
	var n := 9
	for i in n:
		var w := (x1 - x0) / n
		bc("goods", Vector3(x0 + (i + 0.5) * w, 2.72, z + 0.52), Vector3(w, 0.03, 0.98), 0.0, 0.42, Color("#8f2f38") if i % 2 == 0 else Color("#f1e7d2"))
		bx("goods", x0 + i * w, x0 + (i + 1) * w, 2.36, 2.52, z + 0.95, z + 0.97, Color("#8f2f38") if i % 2 == 0 else Color("#f1e7d2"))
	_labels["west"] = _label("西餐", Vector3((x0 + x1) / 2.0, 3.32, z + 0.135), 0.0082, Color("#f0d084"))
	# 门口一对小铜盆，种着修圆的树
	for tx: float in [x0 + 0.12, x1 - 0.12]:
		cyl("mall_brass", Vector3(tx, 0, z + 0.42), 0.16, 0.2, 0.36, 12)
		_hedge(Vector3(tx, 0.36, z + 0.42), 0.36, 0.5)


## 大厅白天也开着灯：一层暖的铺在里头，人站在门口，背后是亮的。夜里整面玻璃亮出来，拖到湿地砖上
func _mall_night(x0: float, e1: float, d0: float, d1: float) -> void:
	var z := FZ
	var warm := Color(1.0, 0.74, 0.44)
	var g := Glow.new()
	g.panel(x0 + 0.35, e1 + 0.05, 0.02, 2.66, z - 8.5, warm, 0.5)
	g.panel(x0 + 0.35, e1 + 0.05, 3.02, 5.15, z - 8.5, Color(1.0, 0.70, 0.50), 0.42)
	for k in 3:
		g.panel(x0 + 0.55 + k * 2.12, x0 + 2.41 + k * 2.12, 0.05, 2.15, z - 8.36, [Color(1.0, 0.62, 0.40), Color(0.98, 0.78, 0.48), Color(0.72, 0.80, 0.62)][k], 0.36)
	# 屋里的空气也是暖的：从玻璃到后墙隔两层，近处的淡、远处的浓
	g.panel(x0 + 0.35, e1 + 0.05, 0.0, 5.15, z - 4.6, warm, 0.20)
	g.panel(x0 + 0.35, e1 + 0.05, 0.0, 5.15, z - 1.3, warm, 0.13)
	for i in 9:
		g.soft(Vector3(27.6 + i * 0.62, 3.45 + 0.42 * float((i * 4) % 5) / 4.0, z - 2.1 - 0.9 * float((i * 7) % 4) / 3.0), 0.85, warm, 0.40)
	g.pool(Vector3((x0 + e1) * 0.5, 0.012, 0), 3.0, z - 8.0, z - 0.4, warm, 0.40)
	g.panel(e1 + 0.44, 36.4, 0.0, 2.6, z - 3.1, Color(1.0, 0.60, 0.30), 0.42)
	g.panel(e1 + 0.44, 36.4, 0.0, 2.6, z - 0.5, Color(1.0, 0.60, 0.30), 0.14)
	g.soft(Vector3(35.0, 1.5, z - 1.4), 1.3, Color(1.0, 0.66, 0.34), 0.45)
	add_child(g.mesh(0.72))
	var n := Glow.new()
	n.pool(Vector3((d0 + d1) * 0.5, 0.012, 0), 2.6, z + 0.1, CURB - 0.05, warm, 0.42)
	n.pool(Vector3(28.4, 0.012, 0), 1.3, z + 0.1, CURB - 0.05, warm, 0.30)
	n.pool(Vector3(35.0, 0.012, 0), 1.2, z + 0.1, CURB - 0.05, Color(1.0, 0.58, 0.28), 0.42)
	n.panel(27.94, 32.56, 3.84, 4.52, z + 0.226, Color(0.62, 0.14, 0.16), 0.12)
	n.soft(Vector3(30.25, 4.18, z + 0.3), 3.6, Color(1.0, 0.50, 0.30), 0.12)
	add_child(n.mesh())
	_add_lamp(Vector3(d0 + 1.2, 2.75, 0.9), Color(1.0, 0.82, 0.56), 5.4, 1.7, 0.0, HIGH_LAMP)
	_add_lamp(Vector3(35.0, 2.3, 0.5), Color(1.0, 0.76, 0.46), 4.0, 1.4)


## 橱窗里的模特：有腰有肩，一半穿裙子一半穿裤子
func _mannequin(at: Vector3, c: Color, skirt: bool) -> void:
	var skin := Color("#d8cbb8")
	cyl("goods", at, 0.15, 0.14, 0.03, 10, Color("#4a4650"))
	if skirt:
		cyl("goods", at + Vector3(0, 0.05, 0), 0.02, 0.02, 0.4, 6, skin)
		cyl("goods", at + Vector3(0, 0.38, 0), 0.21, 0.1, 0.42, 10, c)
	else:
		for sx in [-0.06, 0.06]:
			cyl("goods", at + Vector3(sx, 0.05, 0), 0.05, 0.07, 0.75, 8, c.darkened(0.45))
	cyl("goods", at + Vector3(0, 0.78, 0), 0.1, 0.17, 0.38, 10, c.lightened(0.12))
	cyl("goods", at + Vector3(0, 1.16, 0), 0.17, 0.05, 0.07, 10, c.lightened(0.12))
	for sx in [-1.0, 1.0]:
		tube("goods", PackedVector3Array([at + Vector3(sx * 0.17, 1.15, 0), at + Vector3(sx * 0.23, 0.9, 0.02), at + Vector3(sx * 0.19, 0.68, 0.08)]), 0.038, 6)
	cyl("goods", at + Vector3(0, 1.22, 0), 0.035, 0.035, 0.08, 6, skin)
	cyl("goods", at + Vector3(0, 1.28, 0), 0.06, 0.085, 0.12, 8, skin)
	cyl("goods", at + Vector3(0, 1.40, 0), 0.085, 0.03, 0.08, 8, skin)


## 大书店：两层，一层整面落地窗，里头一排排书架；地上总坐着人（人是 2D 那边的街坊，不在这儿搭）
func _bookstore(x0: float, x1: float) -> void:
	var z := FZ
	upper_floors("brick_grey", x0, x1, FLOOR_H + 0.3, 2, z, z - 12.0, 1.3, 1.7, 0.55, FLOOR_H + 0.2)
	wall("brick_grey", x0, x1, 0.0, FLOOR_H + 0.3, z, 0.3, [Rect2(x0 + 0.35, 0.3, x1 - x0 - 0.7, 2.6)])
	_room(x0 + 0.35, x1 - 0.35, 0.0, FLOOR_H + 0.2, z, 6.0, "plaster", "wood_light")
	bx("vitrine", x0 + 0.35, x1 - 0.35, 0.3, 2.9, z - 0.22, z - 0.21)
	var mx := x0 + 1.3
	while mx < x1 - 0.5:
		bx("chrome", mx - 0.02, mx + 0.02, 0.3, 2.9, z - 0.23, z - 0.19)
		mx += 1.0
	# 书架：后墙一面到顶、中间两排矮的，一格格书脊
	var spines := [Color("#7d2f28"), Color("#2f4f6f"), Color("#d8cfb8"), Color("#3f6b4f"), Color("#b0803a"), Color("#4a3a5a"), Color("#e2dccb")]
	for row in [[z - 5.6, 2.8, x0 + 0.6, x1 - 0.6], [z - 3.6, 1.5, x0 + 0.9, x1 - 0.9], [z - 2.2, 1.2, x0 + 1.2, x1 - 1.2]]:
		var rz: float = row[0]
		var rh: float = row[1]
		bx("wood", row[2], row[3], 0.0, rh, rz - 0.35, rz - 0.3)
		var sy := 0.08
		while sy < rh - 0.2:
			bx("wood", row[2], row[3], sy, sy + 0.025, rz - 0.35, rz)
			var gx: float = float(row[2]) + 0.03
			while gx < float(row[3]) - 0.05:
				var gw := _rng.randf_range(0.025, 0.06)
				bx("goods", gx, gx + gw, sy + 0.025, sy + 0.025 + _rng.randf_range(0.2, 0.3), rz - 0.3, rz - 0.06, spines[_rng.randi() % spines.size()])
				gx += gw + 0.004
			sy += 0.38
	bx("sign_green", x0 + 0.6, x1 - 0.6, FLOOR_H - 0.2, FLOOR_H + 0.25, z + 0.02, z + 0.1)
	_labels["book"] = _label("书  店", Vector3((x0 + x1) / 2.0, FLOOR_H + 0.03, z + 0.105), 0.0115, Color("#f4eee1"))
	_shop_light(Vector3((x0 + x1) / 2.0, 2.8, z - 2.5), 1.1)
	_tree(Vector3(x1 - 0.2, 0, -1.0), 1.0, "huai")


## 大学：两根石头门柱、一道横梁上校名；门里一条林荫道、后头红砖老楼；门口一溜小吃摊
func _university(x0: float, x1: float) -> void:
	var z := FZ
	var g0 := 43.4
	var g1 := 46.6
	bx("pavers", g0, g1, -0.2, 0.001, -20.0, z)
	for gx in [g0 - 0.6, g1]:
		bx("granite", gx, gx + 0.6, 0.0, 3.6, z - 0.5, z + 0.1)
		bx("granite", gx - 0.06, gx + 0.66, 3.6, 3.75, z - 0.56, z + 0.16)
	bx("granite", g0 - 0.6, g1 + 0.6, 3.75, 4.25, z - 0.45, z + 0.05)
	_label("滨 河 大 学", Vector3((g0 + g1) / 2.0, 4.0, z + 0.06), 0.011, Color("#8a2a20"))
	# 院墙
	for seg in [[x0, g0 - 0.6], [g1 + 0.6, x1]]:
		bx("brick", seg[0], seg[1], 0.0, 2.2, z - 0.3, z)
		bx("tiles", float(seg[0]) - 0.05, float(seg[1]) + 0.05, 2.2, 2.4, z - 0.38, z + 0.08)
	# 林荫道两边的树、尽头的老楼
	for k in 4:
		_tree(Vector3(g0 + 0.3, 0, -4.0 - k * 3.2), 1.0 + _rng.randf() * 0.2, "huai")
		_tree(Vector3(g1 - 0.3, 0, -5.4 - k * 3.2), 1.0 + _rng.randf() * 0.2, "huai")
	upper_floors("brick", x0 - 1.0, x1 + 1.0, 0.0, 4, -18.0, -28.0, 1.2, 2.0)
	# 门口的小吃摊：两三辆三轮车、带个灯泡。靠着两边的门柱，门洞里那条林荫道露出来
	var stalls := [[STALLS[0], "煎饼"], [STALLS[1], "烤串"], [STALLS[2], "冰糖葫芦"]]
	for st in stalls:
		var sx: float = st[0]
		bx("metal_white", sx - 0.5, sx + 0.5, 0.55, 1.0, -0.95, -0.45)
		bx("chrome", sx - 0.52, sx + 0.52, 1.0, 1.03, -0.97, -0.43)
		_ring_b("rubber", Vector3(sx - 0.35, 0.25, -0.4), 0.25, 0.02, Basis())
		_ring_b("rubber", Vector3(sx + 0.35, 0.25, -0.4), 0.25, 0.02, Basis())
		bx("metal", sx - 0.5, sx + 0.5, 0.5, 0.55, -0.97, -0.43)
		cyl("metal", Vector3(sx + 0.45, 1.0, -0.7), 0.012, 0.012, 0.9, 5)
		bx("awning", sx - 0.55, sx + 0.55, 1.9, 1.93, -1.05, -0.35)
		bx("paper", sx - 0.35, sx + 0.35, 0.65, 0.92, -0.44, -0.43, Color("#f4e2c4"))
		_label(str(st[1]), Vector3(sx, 0.78, -0.425), 0.0042, Color("#b53a30"))
		match str(st[1]):
			"煎饼": prop("jianbing_top", Vector3(sx, 1.03, -0.7), 0.0, 0.85)
			"烤串": prop("skewer_top", Vector3(sx - 0.04, 1.03, -0.7), 0.0, 0.85)
			_: prop("tanghulu_pole", Vector3(sx - 0.1, 0.22, -0.7), 0.4)
		if st[1] == "烤串":  # 中间这辆借两边的光，只挂个灯泡（灯数省一盏）
			cyl("metal", Vector3(sx + 0.45, 1.0, -0.7), 0.025, 0.02, 0.85, 6)
			bx("lamp", sx + 0.37, sx + 0.53, 1.73, 1.85, -0.78, -0.62)
		else:
			_lamp_post(Vector3(sx + 0.45, 1.0, -0.7), 0.85, 0.55)


## 电线杆没有了，换成高杆路灯（过了桥，街上干净）；行道树
func _poles() -> void:
	for lx in [-4.0, 11.0, 20.0, 26.9, 36.9, 48.5]:  # 躲开站人的地方（澡堂 8、商场门口、大学门口 44.5）
		var at := Vector3(lx, 0, -0.45)  # 立在人身后，别挡在镜头前
		cyl("metal", at, 0.06, 0.042, 5.2, 8)
		cyl("metal", at, 0.14, 0.13, 0.1, 10)
		cyl("metal", at + Vector3(0, 0.1, 0), 0.105, 0.066, 0.42, 10)
		var top := at + Vector3(0, 5.2, 0)
		tube("metal", PackedVector3Array([top, top + Vector3(0, 0.2, 0.4), top + Vector3(0, 0.25, 1.6)]), 0.035, 6)
		var head := top + Vector3(0, 0.15, 1.7)
		bx("metal", head.x - 0.22, head.x + 0.22, head.y, head.y + 0.1, head.z - 0.32, head.z + 0.32)
		bx("lamp", head.x - 0.18, head.x + 0.18, head.y - 0.03, head.y, head.z - 0.28, head.z + 0.28)
		_add_lamp(head + Vector3(0, -0.4, -0.2), Color(1.0, 0.82, 0.58), 11.0, 2.3, 0.0, HIGH_LAMP)


## 后头的楼比河畔里高（八到十几层），远了被雾吃掉
func _background_tall() -> void:
	var rows := [[-24.0, 0.0], [-40.0, 5.0], [-58.0, 2.0]]
	for row in rows:
		var bz: float = row[0]
		var x := -26.0 + float(row[1])
		while x < 78.0:
			var w := _rng.randf_range(9.0, 16.0)
			var floors := _rng.randi_range(6, 12) + (3 if bz < -30.0 else 0)
			var h := floors * 3.0
			var key: String = ["plaster_far", "tile_white", "plaster_far", "brick_grey"][_rng.randi() % 4]
			bx(key, x, x + w, 0.0, h, bz - 10.0, bz)
			bx("concrete", x - 0.05, x + w + 0.05, h, h + 0.4, bz - 10.0, bz + 0.05)
			for f in floors:
				var wx := x + 0.6
				while wx < x + w - 1.3:
					bx("glass_far", wx, wx + 1.0, f * 3.0 + 0.9, f * 3.0 + 2.2, bz, bz + 0.03, Color(_rng.randf(), _rng.randf(), _rng.randf()))
					wx += 1.6
			if _rng.randf() < 0.5:
				bx("concrete", x + w * 0.3, x + w * 0.3 + 2.4, h + 0.4, h + 2.2, bz - 6.0, bz - 3.6)
			x += w + _rng.randf_range(1.0, 5.0)


# ======================================================================
# 年代
# ======================================================================

## 职工浴池的门脸：白瓷砖墙裙，挂着棉门帘的门，两扇哈着气的小窗，票价牌，门口条凳上搁着脸盆和毛巾
func _bath_front(fac: Node3D, b0: float, b1: float, z: float) -> void:
	bx("paint", b0 + 0.04, b1 - 0.04, 0.0, 1.05, z, z + 0.03, Color("#dfe6e0"))
	for k in 5:
		bx("concrete", b0 + 0.04, b1 - 0.04, k * 0.21, k * 0.21 + 0.008, z + 0.03, z + 0.034)
	bx("metal_green", b0 + 0.04, b1 - 0.04, 1.05, 1.1, z, z + 0.04)
	var d0 := b0 + 0.78
	var d1 := d0 + 0.98
	bx("tar", d0, d1, 0.0, 2.1, z + 0.035, z + 0.045)
	for e in [[d0 - 0.09, d0, 0.0, 2.2], [d1, d1 + 0.09, 0.0, 2.2], [d0 - 0.09, d1 + 0.09, 2.1, 2.22]]:
		bx("wood", e[0], e[1], e[2], e[3], z, z + 0.1)
	# 棉门帘：两扇，一边掀起来一角，上头红字
	for s in 2:
		var x := d0 + 0.02 + s * 0.48
		bx("paint", x, x + 0.46, 0.14 + s * 0.05, 2.08, z + 0.06, z + 0.09, Color("#e9e2d0"))
		for q in 3:
			bx("paint", x + 0.02, x + 0.44, 0.5 + q * 0.5, 0.515 + q * 0.5, z + 0.09, z + 0.094, Color("#b8ad95"))
		bx("sign_red", x, x + 0.46, 0.14 + s * 0.05, 0.24 + s * 0.05, z + 0.088, z + 0.096)
	_label_in(fac, "浴", Vector3((d0 + d1) / 2.0, 1.62, z + 0.1), 0.0085, Color("#b53a30"))
	# 小高窗：毛玻璃，亮着里头的灯
	for x in [b0 + 0.14, b1 - 0.62]:
		bx("paint", x, x + 0.48, 1.42, 2.02, z + 0.0, z + 0.03, Color("#f1e6c4"))
		for e in [[x - 0.04, x + 0.52, 1.38, 1.43], [x - 0.04, x + 0.52, 2.0, 2.05], [x - 0.04, x + 0.01, 1.38, 2.05], [x + 0.47, x + 0.52, 1.38, 2.05], [x + 0.22, x + 0.26, 1.42, 2.02]]:
			bx("metal_green", e[0], e[1], e[2], e[3], z, z + 0.06)
	# 票价牌
	bx("sign_ink", d1 + 0.16, d1 + 0.5, 1.12, 1.34, z + 0.03, z + 0.06)
	_label_in(fac, "男左女右", Vector3(d1 + 0.33, 1.23, z + 0.065), 0.0019, Color("#f4eee1"))



## 老厂换三回脸：童年少年是厂（红砖厂房、锯齿屋顶、高烟囱、厂门、职工浴池）；青年拆成工地；中年以后是新楼小区的大门
func _factory_eras(x0: float, x1: float) -> void:
	var z := FZ
	var gate0 := 8.2
	var gate1 := 9.6
	# ---- 厂 ----
	var fac := Node3D.new()
	add_child(fac)
	_begin()
	# 厂墙（红砖）+ 厂门
	bx("brick", x0, x0 + 0.4, 0.0, 2.6, z - 0.3, z)
	bx("brick", gate0 - 0.6, gate0, 0.0, 2.6, z - 0.3, z)
	bx("brick", gate1, x1, 0.0, 2.6, z - 0.3, z)
	for gx in [gate0 - 0.3, gate1]:
		bx("brick", gx, gx + 0.3, 0.0, 3.2, z - 0.35, z + 0.05)
	bx("metal_green", gate0, gate0 + 0.7, 0.0, 2.2, z - 0.2, z - 0.15)
	for ry in [0.3, 1.1, 1.9]:
		bx("iron", gate0 + 0.04, gate0 + 0.66, ry, ry + 0.05, z - 0.15, z - 0.13)
	# 墙头刷着一行白字
	bx("plaster_grey", gate1 + 0.42, x1 - 0.1, 1.62, 2.3, z, z + 0.012)
	_label_in(fac, "安全生产", Vector3((gate1 + 0.42 + x1 - 0.1) / 2.0, 1.96, z + 0.02), 0.0078, Color("#b53a30"))
	bx("concrete", gate0 - 0.3, gate1 + 0.3, 3.2, 3.6, z - 0.35, z + 0.05)
	_label_in(fac, "红星机械厂", Vector3((gate0 + gate1) / 2.0, 3.4, z + 0.06), 0.0062, Color("#b53a30"))
	bx("concrete", gate0, gate1, -0.2, 0.002, -14.0, z)
	# 厂房：锯齿屋顶
	bx("brick", x0 - 0.5, x1 + 0.5, 0.0, 5.0, -16.0, -5.0)
	var sx := x0 - 0.5
	while sx < x1 + 0.4:
		Kit.box_into(_tool("iron"), Vector3(1.8, 0.05, 1.6), Transform3D(Basis(Vector3.FORWARD, deg_to_rad(30.0)), Vector3(sx + 0.8, 5.5, -10.5)))
		bx("glass", sx + 1.55, sx + 1.65, 5.0, 6.0, -16.0, -5.0, Color(_rng.randf(), 0.0, 0.0))
		sx += 1.8
	# 烟囱
	cyl("brick", Vector3(x1 - 1.5, 0, -18.0), 0.9, 0.55, 24.0, 16)
	for ry in [6.0, 12.0, 18.0]:
		cyl("concrete", Vector3(x1 - 1.5, ry, -18.0), 0.9 - ry * 0.0145, 0.9 - ry * 0.0145, 0.3, 16)
	# 职工浴池：门脸开在厂墙上（临街），门帘、招牌，房顶一根冒汽的管子
	var b0 := x0 + 0.4
	var b1 := gate0 - 0.6
	bx("plaster_grey", b0, b1, 0.0, 3.4, z - 3.6, z)
	bx("concrete", b0 - 0.1, b1 + 0.1, 3.4, 3.55, z - 3.7, z + 0.1)
	_bath_front(fac, b0, b1, z)
	bx("sign_ink", b0 + 0.3, b1 - 0.3, 2.4, 2.85, z + 0.02, z + 0.08)
	_label_in(fac, "职工浴池", Vector3((b0 + b1) / 2.0, 2.625, z + 0.085), 0.0062, Color("#f4eee1"))
	cyl("metal", Vector3(b1 - 0.4, 3.55, z - 2.0), 0.08, 0.08, 1.6, 8)
	_commit(fac)
	var l1 := _lamp_head(Vector3((gate0 + gate1) / 2.0, 3.0, z + 0.3))
	l1.reparent(fac, false)
	_era_nodes.append([fac, 0, 1])
	# ---- 工地 ----
	var site := Node3D.new()
	add_child(site)
	_begin()
	bx("fence_blue", x0, x1, 0.0, 2.3, z - 0.1, z)
	bx("metal_white", x0, x1, 2.3, 2.38, z - 0.12, z + 0.02)
	bx("paper", x0 + 1.2, x0 + 4.0, 0.9, 1.8, z + 0.0, z + 0.01, Color("#f2efe6"))
	_label_in(site, "安全生产  文明施工", Vector3(x0 + 2.6, 1.35, z + 0.015), 0.0042, Color("#b53a30"))
	# 浇了一半的楼：柱子、楼板，往上露钢筋
	for f in 4:
		var fy := f * 3.0
		bx("concrete", x0 + 0.5, x1 - 0.5, fy + 2.8, fy + 3.0, -14.0, -6.0)
		for cxp in [x0 + 0.6, x0 + 3.0, x0 + 5.4, x1 - 0.8]:
			for czp in [-13.8, -6.3]:
				bx("concrete", cxp, cxp + 0.3, fy, fy + 2.8, czp, czp + 0.3)
	for cxp in [x0 + 0.6, x0 + 3.0, x0 + 5.4, x1 - 0.8]:
		for k in 3:
			cyl("rubber", Vector3(cxp + 0.08 + k * 0.07, 12.0, -6.2), 0.01, 0.01, 1.2, 4)
	# 塔吊
	var tcx := x1 - 1.6
	var tcz := -16.0
	var mast := 0.0
	while mast < 26.0:
		for cc in [[-0.5, -0.5], [0.5, -0.5], [-0.5, 0.5], [0.5, 0.5]]:
			bx("metal_yellow", tcx + cc[0] - 0.05, tcx + cc[0] + 0.05, mast, mast + 2.0, tcz + cc[1] - 0.05, tcz + cc[1] + 0.05)
		tube("metal_yellow", PackedVector3Array([Vector3(tcx - 0.5, mast, tcz + 0.5), Vector3(tcx + 0.5, mast + 2.0, tcz + 0.5)]), 0.03, 4)
		mast += 2.0
	bx("metal_yellow", tcx - 16.0, tcx + 6.0, 26.0, 26.8, tcz - 0.4, tcz + 0.4)
	bx("concrete", tcx + 3.5, tcx + 5.8, 25.0, 26.0, tcz - 0.6, tcz + 0.6)
	bx("metal_white", tcx - 0.7, tcx + 0.7, 24.5, 26.0, tcz - 0.7, tcz + 0.7)
	tube("metal", PackedVector3Array([Vector3(tcx - 9.0, 26.0, tcz), Vector3(tcx - 9.0, 16.0, tcz)]), 0.01, 4)
	_commit(site)
	_era_nodes.append([site, 2, 2])
	# ---- 小区大门 ----
	var gate := Node3D.new()
	add_child(gate)
	_begin()
	bx("granite", x0, gate0 - 0.6, 0.0, 0.6, z - 0.3, z)
	bx("granite", gate1 + 0.6, x1, 0.0, 0.6, z - 0.3, z)
	var k3 := x0 + 0.1
	while k3 < x1:
		if k3 < gate0 - 0.6 or k3 > gate1 + 0.6:
			bx("metal", k3 - 0.015, k3 + 0.015, 0.6, 2.1, z - 0.16, z - 0.13)
		k3 += 0.18
	for gx in [gate0 - 0.6, gate1]:
		bx("granite", gx, gx + 0.6, 0.0, 3.4, z - 0.5, z + 0.1)
	bx("granite", gate0 - 0.7, gate1 + 0.7, 3.4, 4.0, z - 0.55, z + 0.15)
	bx("chrome", gate0 - 0.5, gate1 + 0.5, 3.55, 3.85, z + 0.15, z + 0.17)
	_label_in(gate, "滨河新城", Vector3((gate0 + gate1) / 2.0, 3.7, z + 0.175), 0.0085, Color("#b53a30"))
	bx("concrete", gate0, gate1, -0.2, 0.002, -12.0, z)
	# 道闸、门卫亭
	bx("metal_white", gate0 + 0.05, gate0 + 0.35, 0.0, 1.0, z - 0.4, z - 0.1)
	bx("sign_red", gate0 + 0.35, gate1 - 0.1, 0.92, 0.98, z - 0.28, z - 0.22)
	bx("plaster_cream", gate1 + 0.9, gate1 + 2.4, 0.0, 2.5, z - 2.2, z - 0.7)
	bx("concrete", gate1 + 0.8, gate1 + 2.5, 2.5, 2.62, z - 2.3, z - 0.6)
	window(gate1 + 1.1, 1.0, 1.1, 1.0, z - 0.7)
	# 后头一排高层（米黄、白），窗一格格
	for t in 3:
		var tx := x0 - 1.0 + t * 3.0
		var fl := 16 + t * 2
		bx("plaster_cream" if t % 2 == 0 else "tile_white", tx, tx + 2.6, 0.0, fl * 3.0, -26.0 - t * 4.0, -18.0 - t * 4.0)
		for f in fl:
			bx("glass_far", tx + 0.3, tx + 1.2, f * 3.0 + 1.0, f * 3.0 + 2.2, -18.0 - t * 4.0, -17.97 - t * 4.0, Color(_rng.randf(), _rng.randf(), _rng.randf()))
			bx("glass_far", tx + 1.4, tx + 2.3, f * 3.0 + 1.0, f * 3.0 + 2.2, -18.0 - t * 4.0, -17.97 - t * 4.0, Color(_rng.randf(), _rng.randf(), _rng.randf()))
	_commit(gate)
	_hedge_into(gate, Vector3(x0 + 1.6, 0.6, z - 0.6), 2.4, 0.45)
	var l2 := _lamp_head(Vector3((gate0 + gate1) / 2.0, 3.3, z + 0.4))
	l2.reparent(gate, false)
	_era_nodes.append([gate, 3, 4])


## 写字楼：童年少年是一栋七层白瓷砖的外贸楼；青年起换成玻璃大楼（夜里一层层亮着）
func _office_eras(x0: float, x1: float) -> void:
	var z := FZ
	var old := Node3D.new()
	add_child(old)
	_begin()
	upper_floors("tile_white", x0, x1, 0.0, 7, z - 0.5, z - 12.0, 1.3, 1.8)
	bx("granite", x0 + 2.0, x0 + 5.0, 0.0, 0.15, z - 0.5, z + 0.6)
	bx("sign_red", x0 + 1.5, x0 + 5.5, FLOOR_H - 0.4, FLOOR_H - 0.05, z - 0.45, z - 0.4)
	_label_in(old, "外贸大楼", Vector3(x0 + 3.5, FLOOR_H - 0.225, z - 0.395), 0.0075, Color("#f3d98a"))
	# 台阶上去是两扇玻璃门（盖住后头那扇窗）
	bx("granite", x0 + 2.4, x0 + 4.6, 0.15, 2.55, z - 0.49, z - 0.44)
	bx("glass", x0 + 2.55, x0 + 3.47, 0.15, 2.4, z - 0.44, z - 0.42, Color(0.9, 0.0, 0.0))
	bx("glass", x0 + 3.53, x0 + 4.45, 0.15, 2.4, z - 0.44, z - 0.42, Color(0.9, 0.0, 0.0))
	prop("miandi", Vector3(x0 + 6.1, 0, -1.3))
	_label_in(old, "出租", Vector3(x0 + 6.41, 1.81, -1.17), 0.0028, Color("#f7f2e4"))
	prop("planter_long", Vector3(x0 + 1.1, 0, -1.45))
	_commit(old)
	_era_nodes.append([old, 0, 1])
	var glass := Node3D.new()
	add_child(glass)
	_begin()
	var h := 16 * 3.6
	# 一层大堂：石材柱子隔开整面玻璃，里头石材地、前台，夜里亮着
	for i in 5:
		var pcx := x0 + 0.35 + i * (x1 - x0 - 0.7) / 4.0
		bx("granite", pcx - 0.35, pcx + 0.35, 0.0, 4.2, z - 1.0, z - 0.5)
	bx("vitrine", x0, x1, 0.15, 3.9, z - 0.86, z - 0.84)
	bx("granite", x0, x1, 3.9, 4.2, z - 1.0, z - 0.5)
	bx("granite", x0, x1, 0.0, 0.15, z - 1.0, z - 0.5)
	_room(x0 + 0.1, x1 - 0.1, 0.0, 3.9, z - 0.86, 8.0, "lit_lobby", "lit_floor")
	# 顶是亮的，后墙一格一格的石材缝
	bx("lit_ceiling", x0 + 0.1, x1 - 0.1, 3.86, 3.89, z - 8.8, z - 1.2)
	for sx in [x0 + 0.1, x1 - 0.11]:
		bx("lit_lobby2", sx, sx + 0.01, 0.0, 3.86, z - 8.8, z - 1.2)
	for k in 5:
		bx("lit_lobby2", x0 + 0.1, x1 - 0.1, 0.7 + k * 0.7, 0.72 + k * 0.7, z - 8.85, z - 8.84)
	for k in 6:
		bx("lit_lobby2", x0 + 0.6 + k * 1.3, x0 + 0.62 + k * 1.3, 0.0, 3.86, z - 8.85, z - 8.84)
	bx("granite", x0, x1, 0.0, 4.2, z - 14.0, z - 8.96)
	bx("lit_wood", x0 + 4.6, x0 + 7.0, 0.0, 1.1, z - 6.5, z - 5.8)
	bx("chrome", x0 + 4.6, x0 + 7.0, 1.1, 1.14, z - 6.55, z - 5.75)
	# 大堂里：前台后头一面木格墙、四根长灯、闸机、等人的沙发、绿植、楼层牌
	bx("lit_wood", x0 + 3.9, x0 + 7.6, 0.0, 3.2, z - 8.7, z - 8.6)
	for k in 12:
		bx("lit_wood2", x0 + 4.0 + k * 0.3, x0 + 4.12 + k * 0.3, 0.0, 3.2, z - 8.6, z - 8.54)
	for k in 4:
		bx("lit_sky", x0 + 0.9 + k * 1.8, x0 + 1.9 + k * 1.8, 3.72, 3.78, z - 4.4, z - 4.2)
	for k in 4:
		var tx := x0 + 0.9 + k * 0.62
		bx("chrome", tx, tx + 0.16, 0.0, 0.95, z - 5.4, z - 4.4)
		bx("screen", tx + 0.02, tx + 0.14, 0.95, 0.97, z - 4.7, z - 4.45)
		if k < 3:
			bx("sign_red", tx + 0.16, tx + 0.5, 0.62, 0.9, z - 4.95, z - 4.92)
	prop("sofa", Vector3(x0 + 5.6, 0, z - 2.7))
	prop("monstera", Vector3(x0 + 4.3, 0, z - 2.4), 0.6, 1.15)
	prop("monstera", Vector3(x1 - 0.7, 0, z - 2.2), 0.0, 1.15)
	prop("snake_plant", Vector3(x0 + 0.7, 0, z - 2.0))
	bx("granite", x0 + 1.6, x0 + 6.4, 3.8, 4.2, z - 0.6, z + 1.8)
	# 雨搭底下一排筒灯，门两边的柱子上一边一块铜牌
	for k in 5:
		cyl("lamp", Vector3(x0 + 2.2 + k * 0.9, 3.785, z + 1.0), 0.1, 0.1, 0.02, 10)
	for i: int in [1, 3]:
		var bcx := x0 + 0.35 + i * (x1 - x0 - 0.7) / 4.0
		bx("mall_brass", bcx - 0.22, bcx + 0.22, 1.3, 2.1, z - 0.5, z - 0.47)
		for k in 5:
			bx("sign_ink", bcx - 0.16, bcx + 0.16 - (k % 3) * 0.05, 1.42 + k * 0.12, 1.455 + k * 0.12, z - 0.47, z - 0.465)
	# 上头玻璃幕墙：一层一圈横梁，一格一格的玻璃（每格自己一个随机数，夜里亮不亮）
	bx("granite", x0, x1, 4.2, h, z - 14.0, z - 1.0)
	for f in 15:
		var fy := 4.2 + f * 3.6
		bx("chrome", x0 - 0.02, x1 + 0.02, fy, fy + 0.25, z - 1.0, z - 0.85)
		var gx := x0 + 0.1
		while gx < x1 - 0.2:
			bx("curtain", gx, gx + 1.45, fy + 0.25, fy + 3.6, z - 0.98, z - 0.9, Color(_rng.randf(), _rng.randf(), _rng.randf()))
			bx("chrome", gx + 1.45, gx + 1.5, fy + 0.25, fy + 3.6, z - 0.98, z - 0.86)
			gx += 1.5
	bx("chrome", x0, x1, h, h + 1.2, z - 14.0, z - 0.85)
	# 门前：两条花槽夹着门、一溜自行车
	prop("planter_long", Vector3(x0 + 1.35, 0, -1.4))
	prop("planter_long", Vector3(x0 + 6.75, 0, -1.4))
	bx("chrome", x0 + 3.1, x0 + 4.9, 0.0, 0.02, z + 0.1, z + 1.0)
	# 招牌立在雨搭前沿上（画面上沿大约五米，再高就拍不到了）
	bx("sign_ink", x0 + 1.8, x0 + 6.2, 4.2, 4.65, z + 1.7, z + 1.8)
	_label_in(glass, "国际金融中心", Vector3(x0 + 4.0, 4.425, z + 1.805), 0.0072, Color("#e7c56a"))
	_commit(glass)
	# 大堂里一盏（够照满八米深的厅；兼容渲染器一个物件最多吃八盏灯，这一段路灯、小推车已经占了几盏）
	_add_lamp(Vector3((x0 + x1) / 2.0, 2.6, z - 4.2), Color(1.0, 0.90, 0.74), 12.0, 2.8, 0.45)
	(lamps[-1][0] as Node3D).reparent(glass, false)
	_era_nodes.append([glass, 2, 4])
	# 夜里写字楼的窗多亮一些
	(_mat("curtain") as ShaderMaterial).set_shader_parameter("lit_chance", 0.42)


## 商场左角的竖屏：青年起挂上（夜里发蓝光）
func _mall_screen() -> void:
	var n := Node3D.new()
	add_child(n)
	_mall_screen_node = n
	_begin()
	# 竖着挑出来的一块亮屏，挂在商场左角（画面上沿大约五米，挂高了拍不到）
	bx("metal", 26.5, 26.62, 1.0, 4.7, FZ, FZ + 1.0)
	bx("metal", 26.38, 26.74, 0.95, 1.05, FZ + 0.05, FZ + 0.95)
	bx("metal", 26.38, 26.74, 4.65, 4.75, FZ + 0.05, FZ + 0.95)
	bx("screen", 26.36, 26.76, 1.05, 4.65, FZ + 0.1, FZ + 0.9)
	_commit(n, false)
	_era_nodes.append([n, 2, 4])


## 门头一盏灯（返回灯的节点，好挂到年代的那一批下面跟着开关）
func _lamp_head(at: Vector3) -> OmniLight3D:
	_add_lamp(at, Color(1.0, 0.82, 0.58), 6.0, 1.2)
	return lamps[-1][0]


## 年代那一批里的字：跟着那一批开关
func _label_in(parent: Node3D, text: String, at: Vector3, px: float, col: Color) -> Label3D:
	var l := _label(text, at, px, col)
	l.reparent(parent, false)
	return l


func _hedge_into(parent: Node3D, at: Vector3, w: float, hh: float) -> void:
	_hedge(at, w, hh)
	var mi: Node3D = _foliage[-1][0]
	mi.reparent(parent, false)


func set_look(p_look: String) -> void:
	super.set_look(p_look)
	var i := maxi(0, LOOKS.find(look))
	if _labels.has("mall"):
		(_labels.mall as Label3D).text = "百 货 大 楼" if i <= 1 else "购 物 中 心"
	if _labels.has("west"):
		(_labels.west as Label3D).text = "西餐" if i <= 2 else "牛排 · 咖啡"
	if _labels.has("book"):
		(_labels.book as Label3D).text = "书  店" if i <= 2 else "书  城"


func _mi(mesh: Mesh, mat: Material, pos: Vector3, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _pennant_mesh(w: float, h: float) -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_normal(Vector3.BACK)
	st.add_vertex(Vector3(-w * 0.5, 0.0, 0.0))
	st.set_normal(Vector3.BACK)
	st.add_vertex(Vector3(w * 0.5, 0.0, 0.0))
	st.set_normal(Vector3.BACK)
	st.add_vertex(Vector3(0.0, -h, 0.0))
	return st.commit()


func _dynamic_parts() -> void:
	# 1. 少年宫欧式外立面圆钟（位于「少 年 宫」红牌上方、二层两窗之间中柱，高度 3.60m 清晰入画）
	var clock_root := Node3D.new()
	clock_root.position = Vector3(14.85, 3.60, FZ - 1.02)
	add_child(clock_root)
	var rim_mat := Kit.mat(Color("#7a5c32"), 0.35, 0.72)
	var face_mat := Kit.mat(Color("#f4eedc"), 0.65)
	var hand_mat := Kit.mat(Color("#1f1e24"), 0.45, 0.4)
	var rim_m := CylinderMesh.new()
	rim_m.top_radius = 0.35
	rim_m.bottom_radius = 0.35
	rim_m.height = 0.07
	rim_m.radial_segments = 24
	var rim_mi := _mi(rim_m, rim_mat, Vector3.ZERO, clock_root)
	rim_mi.rotation.x = PI * 0.5
	var face_m := CylinderMesh.new()
	face_m.top_radius = 0.305
	face_m.bottom_radius = 0.305
	face_m.height = 0.02
	face_m.radial_segments = 24
	var face_mi := _mi(face_m, face_mat, Vector3(0.0, 0.0, 0.032), clock_root)
	face_mi.rotation.x = PI * 0.5
	var tick_m := BoxMesh.new()
	tick_m.size = Vector3(0.016, 0.048, 0.010)
	for h_i: int in 12:
		var ang: float = float(h_i) * TAU / 12.0
		var tk := _mi(tick_m, rim_mat, Vector3(sin(ang) * 0.255, cos(ang) * 0.255, 0.046), clock_root)
		tk.rotation.z = -ang
		if h_i % 3 == 0:
			tk.scale = Vector3(1.4, 1.3, 1.0)
	_clock_hr = Node3D.new()
	_clock_hr.position = Vector3(0.0, 0.0, 0.052)
	clock_root.add_child(_clock_hr)
	var hr_m := BoxMesh.new()
	hr_m.size = Vector3(0.026, 0.16, 0.010)
	_mi(hr_m, hand_mat, Vector3(0.0, 0.068, 0.0), _clock_hr)
	_clock_min = Node3D.new()
	_clock_min.position = Vector3(0.0, 0.0, 0.062)
	clock_root.add_child(_clock_min)
	var min_m := BoxMesh.new()
	min_m.size = Vector3(0.018, 0.23, 0.010)
	_mi(min_m, hand_mat, Vector3(0.0, 0.10, 0.0), _clock_min)
	_mi(Kit.ellipsoid(Vector3(0.028, 0.028, 0.018), 10, 6), rim_mat, Vector3(0.0, 0.0, 0.068), clock_root)

	# 2. 商场西餐馆门口布幌子 + 大学门口小吃摊雨棚小彩旗
	var rod_m := CylinderMesh.new()
	rod_m.top_radius = 0.012
	rod_m.bottom_radius = 0.012
	rod_m.height = 0.42
	rod_m.radial_segments = 6
	var flag_m := BoxMesh.new()
	flag_m.size = Vector3(0.32, 0.62, 0.014)
	var cafe_cols: Array = [Color("#2b5642"), Color("#8d322c")]
	var c_xs: Array = [33.72, 35.12]
	for idx: int in c_xs.size():
		var bx_c: float = float(c_xs[idx])
		var rd := _mi(rod_m, rim_mat, Vector3(bx_c, 2.86, FZ + 0.22), self)
		rd.rotation.x = PI * 0.5
		var pv := Node3D.new()
		pv.position = Vector3(bx_c, 2.86, FZ + 0.28)
		add_child(pv)
		_mi(flag_m, Kit.mat(cafe_cols[idx] as Color, 0.85), Vector3(0.0, -0.32, 0.0), pv)
		var trim_m := BoxMesh.new()
		trim_m.size = Vector3(0.28, 0.04, 0.018)
		_mi(trim_m, face_mat, Vector3(0.0, -0.56, 0.0), pv)
		_banners.append([pv, float(idx) * 1.4, 0.09])

	var pen_m := _pennant_mesh(0.18, 0.22)
	var pen_cols: Array = [Color("#d94136"), Color("#f0c43c"), Color("#3e7ec4"), Color("#4ea05e")]
	var pen_mats: Array = []
	for cv in pen_cols:
		var pm := Kit.mat(cv as Color, 0.85)
		pm.cull_mode = BaseMaterial3D.CULL_DISABLED
		pen_mats.append(pm)
	for s_x: float in STALLS:
		for k: int in 4:
			var px: float = s_x - 0.36 + float(k) * 0.24
			var pv := Node3D.new()
			pv.position = Vector3(px, 1.90, -0.35)
			add_child(pv)
			_mi(pen_m, pen_mats[(k + int(s_x)) % pen_mats.size()] as Material, Vector3.ZERO, pv)
			_banners.append([pv, px * 0.8, 0.16])

	# 3. 商场大竖屏微闪光带（挂在 _mall_screen_node 下，仅青年及以上年代可见）
	var raw_sm: Material = _mat("screen")
	if raw_sm is ShaderMaterial:
		_screen_mat = raw_sm as ShaderMaterial
	if _mall_screen_node != null:
		for i: int in 2:
			var bm := StandardMaterial3D.new()
			bm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
			bm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			bm.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
			bm.albedo_color = Color(0.82, 0.94, 1.0, 0.20)
			var band_m := BoxMesh.new()
			band_m.size = Vector3(0.425, 0.26 + float(i) * 0.14, 0.825)
			var b_mi := _mi(band_m, bm, Vector3(26.56, 2.0 + float(i) * 1.4, FZ + 0.5), _mall_screen_node)
			_screen_bands.append([b_mi, 1.2 + float(i) * 1.75, float(i) * 2.1])

	# 4. 四季大道风物节点
	for s_key: String in ["spring", "summer", "autumn", "winter"]:
		var grp := Node3D.new()
		grp.name = "season_" + s_key
		add_child(grp)
		_season_nodes[s_key] = grp

	_build_spring(_season_nodes["spring"] as Node3D)
	_build_summer(_season_nodes["summer"] as Node3D)
	_build_autumn(_season_nodes["autumn"] as Node3D)
	_build_winter(_season_nodes["winter"] as Node3D)


func _build_spring(parent: Node3D) -> void:
	# 铸铁高杆路灯悬挂春日淡彩花篮（跟着灯杆立在 z -0.45）
	var iron_mat := Kit.mat(Color("#2d3236"), 0.5, 0.65)
	var coco_mat := Kit.mat(Color("#7a5534"), 0.92)
	var leaf_mat := Kit.mat(Color("#4c8244"), 0.82)
	var f_mats: Array = [
		Kit.mat(Color("#f4b6c8"), 0.78),
		Kit.mat(Color("#c9b0e8"), 0.78),
		Kit.mat(Color("#faf2dc"), 0.78),
		Kit.mat(Color("#f4d08c"), 0.78),
	]
	var bracket_m := BoxMesh.new()
	bracket_m.size = Vector3(0.68, 0.028, 0.028)
	var basket_m := CylinderMesh.new()
	basket_m.top_radius = 0.17
	basket_m.bottom_radius = 0.09
	basket_m.height = 0.14
	basket_m.radial_segments = 10
	var chain_m := CylinderMesh.new()
	chain_m.top_radius = 0.006
	chain_m.bottom_radius = 0.006
	chain_m.height = 0.24
	chain_m.radial_segments = 4
	var fl_m := Kit.ellipsoid(Vector3(0.068, 0.055, 0.068), 8, 6)
	var pz := -0.45
	for lx: float in [-4.0, 11.0, 20.0, 28.0, 37.6, 48.5]:
		_mi(bracket_m, iron_mat, Vector3(lx, 3.30, pz), parent)
		for side: float in [-1.0, 1.0]:
			var bx_b: float = lx + side * 0.28
			_mi(chain_m, iron_mat, Vector3(bx_b, 3.17, pz), parent)
			_mi(basket_m, coco_mat, Vector3(bx_b, 3.01, pz), parent)
			_mi(Kit.ellipsoid(Vector3(0.18, 0.09, 0.18), 9, 6), leaf_mat, Vector3(bx_b, 3.09, pz), parent)
			for fi: int in 6:
				var fa: float = TAU * float(fi) / 6.0
				_mi(fl_m, f_mats[(fi + int(absf(lx))) % f_mats.size()] as Material, Vector3(bx_b + cos(fa) * 0.11, 3.14 + float(fi % 2) * 0.04, pz + sin(fa) * 0.11), parent)

	# 沿街飘落的春花花瓣
	var petal_m := BoxMesh.new()
	petal_m.size = Vector3(0.050, 0.008, 0.034)
	for i: int in 24:
		var bx_p: float = _rng.randf_range(-1.0, 50.0)
		var by_p: float = _rng.randf_range(1.0, 4.4)
		var bz_p: float = _rng.randf_range(-2.2, -0.6) if i % 2 == 0 else _rng.randf_range(1.05, 2.2)
		var pm := _mi(petal_m, f_mats[i % 2] as Material, Vector3(bx_p, by_p, bz_p), parent)
		_drift_spring.append([pm, Vector3(bx_p, by_p, bz_p), _rng.randf() * TAU, _rng.randf_range(0.32, 0.56)])


func _build_summer(parent: Node3D) -> void:
	# 商场西餐馆 / 书店外露天遮阳伞小桌与两杯冰茶（Z=-0.98 远离走道 Z=0）
	var cx := 34.4
	var cz := -0.98
	var pole_mat := Kit.mat(Color("#c6b89e"), 0.45, 0.5)
	var red_stripe := Kit.mat(Color("#c94136"), 0.85)
	var cream_stripe := Kit.mat(Color("#f4ecda"), 0.85)
	var table_mat := Kit.mat(Color("#e8e0cf"), 0.55)
	var metal_dark := Kit.mat(Color("#2f3338"), 0.5, 0.7)
	var tea_mat := StandardMaterial3D.new()
	tea_mat.albedo_color = Color(0.84, 0.48, 0.14, 0.78)
	tea_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	tea_mat.roughness = 0.08
	var glass_mat := StandardMaterial3D.new()
	glass_mat.albedo_color = Color(0.92, 0.96, 1.0, 0.42)
	glass_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	glass_mat.roughness = 0.05
	var lemon_mat := Kit.mat(Color("#f2d044"), 0.65)
	var straw_mat := Kit.mat(Color("#d94442"), 0.7)

	# 铁艺圆桌与两张圆凳
	_mi(CylinderMesh.new(), metal_dark, Vector3(cx, 0.02, cz), parent).scale = Vector3(0.24, 0.04, 0.24)
	var leg_m := CylinderMesh.new()
	leg_m.top_radius = 0.026
	leg_m.bottom_radius = 0.028
	leg_m.height = 0.71
	leg_m.radial_segments = 8
	_mi(leg_m, metal_dark, Vector3(cx, 0.355, cz), parent)
	var top_m := CylinderMesh.new()
	top_m.top_radius = 0.36
	top_m.bottom_radius = 0.36
	top_m.height = 0.032
	top_m.radial_segments = 16
	_mi(top_m, table_mat, Vector3(cx, 0.72, cz), parent)
	var stool_top := CylinderMesh.new()
	stool_top.top_radius = 0.16
	stool_top.bottom_radius = 0.16
	stool_top.height = 0.035
	stool_top.radial_segments = 12
	var stool_leg := CylinderMesh.new()
	stool_leg.top_radius = 0.015
	stool_leg.bottom_radius = 0.015
	stool_leg.height = 0.45
	stool_leg.radial_segments = 6
	for sx_off: float in [-0.54, 0.54]:
		_mi(stool_top, Kit.mat(Color("#8c5e3a"), 0.78), Vector3(cx + sx_off, 0.46, cz), parent)
		_mi(stool_leg, metal_dark, Vector3(cx + sx_off, 0.225, cz), parent)

	# 条纹遮阳伞（高 2.15..2.52m，不挡人物与招牌）
	var u_pole := CylinderMesh.new()
	u_pole.top_radius = 0.022
	u_pole.bottom_radius = 0.024
	u_pole.height = 1.78
	u_pole.radial_segments = 8
	_mi(u_pole, pole_mat, Vector3(cx, 1.60, cz), parent)
	var panel_m := BoxMesh.new()
	panel_m.size = Vector3(0.58, 0.022, 0.88)
	var canopy := Node3D.new()
	canopy.position = Vector3(cx, 2.34, cz)
	parent.add_child(canopy)
	for i: int in 8:
		var ang: float = float(i) * TAU / 8.0
		var arm := Node3D.new()
		arm.rotation.y = ang
		canopy.add_child(arm)
		var pn := _mi(panel_m, red_stripe if i % 2 == 0 else cream_stripe, Vector3(0.0, 0.0, 0.42), arm)
		pn.rotation.x = 0.34
	_mi(Kit.ellipsoid(Vector3(0.055, 0.045, 0.055), 8, 6), pole_mat, Vector3(0.0, 0.16, 0.0), canopy)

	# 桌上两杯冰茶（柠檬片 + 吸管）
	var g_m := CylinderMesh.new()
	g_m.top_radius = 0.036
	g_m.bottom_radius = 0.028
	g_m.height = 0.12
	g_m.radial_segments = 10
	var t_m := CylinderMesh.new()
	t_m.top_radius = 0.031
	t_m.bottom_radius = 0.025
	t_m.height = 0.092
	t_m.radial_segments = 10
	var st_m := CylinderMesh.new()
	st_m.top_radius = 0.004
	st_m.bottom_radius = 0.004
	st_m.height = 0.16
	st_m.radial_segments = 5
	for gx_off: float in [-0.12, 0.12]:
		var gp := Vector3(cx + gx_off, 0.736, cz + 0.06)
		_mi(t_m, tea_mat, gp + Vector3(0.0, 0.048, 0.0), parent)
		_mi(g_m, glass_mat, gp + Vector3(0.0, 0.060, 0.0), parent)
		_mi(Kit.ellipsoid(Vector3(0.026, 0.008, 0.026), 8, 5), lemon_mat, gp + Vector3(0.015, 0.115, 0.0), parent)
		var stw := _mi(st_m, straw_mat, gp + Vector3(-0.01, 0.10, 0.0), parent)
		stw.rotation.z = 0.22


func _build_autumn(parent: Node3D) -> void:
	# 桥头「糖炒栗子」暖炉小推车（-0.55, 0.0, -0.95，避开公交站棚 0.6..3.6 与树 -2.2）
	var cart := Node3D.new()
	cart.position = Vector3(-0.55, 0.0, -0.95)
	parent.add_child(cart)
	var wood_mat := Kit.mat(Color("#7a4d2c"), 0.82)
	var iron_mat := Kit.mat(Color("#2d2c30"), 0.62, 0.65)
	var brass_mat := Kit.mat(Color("#c99c4a"), 0.4, 0.65)
	var chest_mat := Kit.mat(Color("#4f2818"), 0.42)
	var bag_mat := Kit.mat(Color("#c9a56e"), 0.92)
	var red_mat := Kit.mat(Color("#b52d26"), 0.82)
	var ember_mat := StandardMaterial3D.new()
	ember_mat.albedo_color = Color("#ff5b1c")
	ember_mat.emission_enabled = true
	ember_mat.emission = Color("#ff4c12")
	ember_mat.emission_energy_multiplier = 1.8

	var body_m := BoxMesh.new()
	body_m.size = Vector3(1.16, 0.56, 0.56)
	_mi(body_m, wood_mat, Vector3(0.0, 0.58, 0.0), cart)
	var top_m := BoxMesh.new()
	top_m.size = Vector3(1.22, 0.05, 0.62)
	_mi(top_m, iron_mat, Vector3(0.0, 0.885, 0.0), cart)
	# 铁皮炒栗子大锅与微红炭口
	var pot_m := CylinderMesh.new()
	pot_m.top_radius = 0.25
	pot_m.bottom_radius = 0.22
	pot_m.height = 0.20
	pot_m.radial_segments = 14
	_mi(pot_m, iron_mat, Vector3(-0.18, 1.01, 0.0), cart)
	var slot_m := BoxMesh.new()
	slot_m.size = Vector3(0.24, 0.08, 0.02)
	_mi(slot_m, ember_mat, Vector3(-0.18, 0.72, 0.285), cart)
	# 栗子小山
	_mi(Kit.ellipsoid(Vector3(0.21, 0.09, 0.21), 10, 6), chest_mat, Vector3(-0.18, 1.10, 0.0), cart)
	# 牛皮纸袋叠在另一头
	var bg_m := BoxMesh.new()
	bg_m.size = Vector3(0.18, 0.14, 0.12)
	_mi(bg_m, bag_mat, Vector3(0.32, 0.98, 0.02), cart)
	_mi(bg_m, bag_mat, Vector3(0.36, 1.05, -0.06), cart)
	# 车轮与立柱招牌
	var w_m := CylinderMesh.new()
	w_m.top_radius = 0.22
	w_m.bottom_radius = 0.22
	w_m.height = 0.05
	w_m.radial_segments = 14
	for wx: float in [-0.46, 0.46]:
		var wl := _mi(w_m, iron_mat, Vector3(wx, 0.22, 0.28), cart)
		wl.rotation.x = PI * 0.5
		var wr := _mi(w_m, iron_mat, Vector3(wx, 0.22, -0.28), cart)
		wr.rotation.x = PI * 0.5
	var sp_m := CylinderMesh.new()
	sp_m.top_radius = 0.018
	sp_m.bottom_radius = 0.018
	sp_m.height = 1.05
	sp_m.radial_segments = 6
	_mi(sp_m, brass_mat, Vector3(0.52, 1.42, -0.18), cart)
	var sign_m := BoxMesh.new()
	sign_m.size = Vector3(0.24, 0.66, 0.03)
	_mi(sign_m, red_mat, Vector3(0.52, 1.62, -0.18), cart)
	var lbl := Label3D.new()
	lbl.text = "糖\n炒\n栗\n子"
	lbl.font = P.font()
	lbl.font_size = 64
	lbl.pixel_size = 0.0020
	lbl.modulate = Color("#f6d97e")
	lbl.outline_size = 0
	lbl.position = Vector3(0.52, 1.62, -0.16)
	lbl.shaded = true
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lbl.line_spacing = -8.0
	lbl.alpha_cut = Label3D.ALPHA_CUT_DISCARD   # 在人身后，跟着虚（set3d._label）
	cart.add_child(lbl)

	# 栗子锅的热气
	vapor(Vector3(-0.73, 1.14, -0.9), 0.75, 1.15, Color(0.95, 0.94, 0.92), 0.8, 0.34, parent)

	# 沿街金黄落叶（路缘与树池，远离走道）
	var leaf_mats: Array = [
		Kit.mat(Color("#dba22e"), 0.88),
		Kit.mat(Color("#c97328"), 0.88),
		Kit.mat(Color("#e8c456"), 0.88),
	]
	var lf_m := BoxMesh.new()
	lf_m.size = Vector3(0.095, 0.008, 0.06)
	for i: int in 64:
		var lx: float = _rng.randf_range(-4.0, 54.0)
		var lz: float = _rng.randf_range(1.02, 1.50) if i % 3 != 0 else _rng.randf_range(-1.45, -0.58)
		var lf := _mi(lf_m, leaf_mats[i % leaf_mats.size()] as Material, Vector3(lx, 0.010, lz), parent)
		lf.rotation.y = _rng.randf() * TAU
		var sc: float = _rng.randf_range(0.75, 1.45)
		lf.scale = Vector3(sc, 1.0, sc)


func _build_winter(parent: Node3D) -> void:
	# 商场立面暖黄串灯 + 圣诞冬青花环 + 门前积雪盆栽针叶树（全自发光网格，零 OmniLight3D）
	var z := FZ
	var bulb_mat := StandardMaterial3D.new()
	bulb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bulb_mat.albedo_color = Color("#ffe5a6")
	bulb_mat.emission_enabled = true
	bulb_mat.emission = Color("#ffc864")
	bulb_mat.emission_energy_multiplier = 2.0
	var wire_mat := Kit.mat(Color("#2a2c30"), 0.85)
	var pine_mat := Kit.mat(Color("#264d36"), 0.90)
	var snow_mat := Kit.mat(Color("#eef4fa"), 0.90)
	var red_bow := Kit.mat(Color("#c42d28"), 0.72)
	var gold_b := Kit.mat(Color("#e8c04a"), 0.3, 0.75)
	var pot_mat := Kit.mat(Color("#7c6e62"), 0.85)

	var bulb_m := Kit.ellipsoid(Vector3(0.036, 0.042, 0.036), 8, 6)
	var swags: Array = [
		[Vector3(29.3, 3.00, z + 1.62), Vector3(33.1, 3.00, z + 1.62), 0.24, 11],
		[Vector3(26.6, 3.48, z + 0.08), Vector3(31.2, 3.48, z + 0.08), 0.30, 12],
		[Vector3(31.2, 3.48, z + 0.08), Vector3(36.2, 3.48, z + 0.08), 0.30, 12],
	]
	for sw_var in swags:
		var sw: Array = sw_var as Array
		var a: Vector3 = sw[0] as Vector3
		var b: Vector3 = sw[1] as Vector3
		var sag: float = float(sw[2])
		var cnt: int = int(sw[3])
		var pts := PackedVector3Array()
		for i: int in cnt:
			var t: float = float(i) / float(cnt - 1)
			var p: Vector3 = a.lerp(b, t)
			p.y -= sag * 4.0 * t * (1.0 - t)
			pts.append(p)
			if i > 0 and i < cnt - 1:
				_mi(bulb_m, bulb_mat, p + Vector3(0.0, -0.045, 0.0), parent)
		_mi(Kit.tube(pts, 0.007, 4), wire_mat, Vector3.ZERO, parent)

	# 3 个冬青花环（红蝴蝶结 + 金球）
	for wc in [Vector3(28.1, 3.35, z + 0.09), Vector3(31.2, 3.25, z + 1.63), Vector3(34.4, 3.35, z + 0.09)]:
		var c: Vector3 = wc as Vector3
		var wr_pts := PackedVector3Array()
		for k: int in 17:
			var a: float = TAU * float(k) / 16.0
			wr_pts.append(c + Vector3(cos(a) * 0.24, sin(a) * 0.24, 0.0))
		_mi(Kit.tube(wr_pts, 0.055, 6), pine_mat, Vector3.ZERO, parent)
		var bow := BoxMesh.new()
		bow.size = Vector3(0.18, 0.09, 0.045)
		_mi(bow, red_bow, c + Vector3(0.0, 0.24, 0.04), parent)
		var orn_m := Kit.ellipsoid(Vector3(0.032, 0.032, 0.032), 7, 5)
		for oi: int in 4:
			var oa: float = float(oi) * PI * 0.5 + 0.6
			_mi(orn_m, gold_b, c + Vector3(cos(oa) * 0.24, sin(oa) * 0.24, 0.05), parent)

	# 积雪盆栽针叶树（商场门两侧与书店外）
	var pot_m := CylinderMesh.new()
	pot_m.top_radius = 0.24
	pot_m.bottom_radius = 0.19
	pot_m.height = 0.44
	pot_m.radial_segments = 10
	for tp_var in [Vector3(29.4, 0.0, -0.88), Vector3(33.0, 0.0, -0.88), Vector3(36.85, 0.0, -0.95)]:
		var tp: Vector3 = tp_var as Vector3
		_mi(pot_m, pot_mat, tp + Vector3(0.0, 0.22, 0.0), parent)
		for tier: int in 3:
			var r_b: float = 0.40 - float(tier) * 0.09
			var cone_m := CylinderMesh.new()
			cone_m.top_radius = 0.04
			cone_m.bottom_radius = r_b
			cone_m.height = 0.52 - float(tier) * 0.06
			cone_m.radial_segments = 10
			var ty: float = 0.68 + float(tier) * 0.34
			_mi(cone_m, pine_mat, tp + Vector3(0.0, ty, 0.0), parent)
			var sn_m := CylinderMesh.new()
			sn_m.top_radius = 0.038
			sn_m.bottom_radius = r_b * 0.78
			sn_m.height = 0.22
			sn_m.radial_segments = 10
			_mi(sn_m, snow_mat, tp + Vector3(0.0, ty + 0.16, 0.0), parent)


func set_season(season: String) -> void:
	_season = season
	super.set_season(season)
	for k: String in _season_nodes:
		(_season_nodes[k] as Node3D).visible = (k == season)


## 年代那几批里挂的灯：所在的那批藏起来了就别开
## 灯：这张图灯多（路灯、商场、书店、小吃摊、写字楼大堂），兼容渲染器一个物件最多吃八盏，
## 整条并起来的人行道、马路会被丢掉几盏、镜头一动光就跳。所以只开照得进画面的（离镜头中心减去照多远 < 10.5 米），
## 再按远近留最近的八盏；藏起来那个年代的灯不算
const MAX_LAMPS := 8
var _last_cam := INF


func tick(delta: float, cam_x: float) -> void:
	var cand: Array = []
	var want := {}
	for l in lamps:
		var light: OmniLight3D = l[0]
		var p := light.get_parent() as Node3D
		if p != null and p != self and not p.visible:
			l[1] = 0.0
			continue
		var dx := absf(light.position.x - cam_x)
		if dx - light.omni_range < 10.5:
			cand.append([dx, light])
	cand.sort_custom(func(a, b): return a[0] < b[0])
	for i in mini(cand.size(), MAX_LAMPS):
		want[cand[i][1]] = true
	# 换进换出的那盏（第八、第九名换位）半秒里慢慢亮、慢慢灭，不一下跳；
	# 刚进图、镜头一下跳远（头一回 tick、换图回来）直接到位，不然头半秒十几盏灯一起开着再退
	var snap := absf(cam_x - _last_cam) > 3.0
	_last_cam = cam_x
	for l in lamps:
		var t := 1.0 if want.has(l[0]) else 0.0
		l[1] = t if snap else move_toward(float(l[1]), t, delta * 2.0)
	_t += delta
	# 少年宫圆钟指针（同步 stage.minute，无则以 _t 演示走针）
	var m: float = fposmod(_t * 4.0 + 540.0, 1440.0)
	if stage != null and "minute" in stage:
		m = float(stage.minute)
	if _clock_hr != null:
		_clock_hr.rotation.z = -fposmod(m / 720.0, 1.0) * TAU
	if _clock_min != null:
		_clock_min.rotation.z = -fposmod(m / 60.0, 1.0) * TAU
	# 幌子与摊棚小彩旗轻摆
	for bn in _banners:
		var pv: Node3D = bn[0]
		var ph: float = float(bn[1])
		var amp: float = float(bn[2])
		pv.rotation.x = sin(_t * 2.0 + ph) * amp
		pv.rotation.z = sin(_t * 1.4 + ph * 1.2) * amp * 0.4
	# 商场大竖屏流光微闪
	if _screen_mat != null:
		var shimmer: float = 0.5 + 0.5 * sin(_t * 1.7)
		var sparkle: float = 0.5 + 0.5 * sin(_t * 4.1)
		_screen_mat.set_shader_parameter("emit", 0.62 + 0.14 * shimmer + 0.05 * sparkle)
		_screen_mat.set_shader_parameter("emit_col", Color("#4a7fd0").lerp(Color("#d0609a"), shimmer))
	for sb in _screen_bands:
		var mi: MeshInstance3D = sb[0]
		var ph: float = float(sb[2])
		var u: float = fposmod(_t * 0.22 + ph * 0.27, 1.0)
		mi.position.y = lerpf(4.45, 1.25, u)
	# 春日花瓣飘落
	if _season == "spring":
		for pd in _drift_spring:
			var mi: MeshInstance3D = pd[0]
			var bp: Vector3 = pd[1]
			var ph: float = float(pd[2])
			var spd: float = float(pd[3])
			var py: float = 0.30 + fposmod(bp.y - _t * spd * 0.85, 4.1)
			mi.position = Vector3(bp.x + sin(_t * 1.1 + ph) * 0.55, py, bp.z + cos(_t * 0.85 + ph) * 0.24)
			mi.rotation = Vector3(_t * 1.3 + ph, _t * 0.9 + ph, sin(_t * 2.0 + ph) * 0.7)
