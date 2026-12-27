extends "res://scripts/world3d/set3d.gd"
## 楼下这条街（content/maps/street.yaml，宽 40 米）的实时 3D：照着 2D 那张图的布局一样一样搭真的东西。
## 从左到右：去小学的街口、早点铺（红白条雨棚、蒸笼、煎饼鏊子、折叠桌）、小卖部（橱窗里一格格货、冰柜、邮筒）、
## 胡同口（往里走是早市）、3 号楼（红砖三层、单元门、告示栏、石头棋桌、大槐树）、去公园的口子、
## 修车铺（铁皮棚、挂着的车胎、倒扣着修的二八车）、河畔茶社（木格窗、红灯笼、小戏台）、街尾去海河边。
## 前头是马路，后头是一排排的居民楼（远了有雾）。电线杆一根根，电线垂着。
##
## 搭法：大部分是盒子和圆柱，按材质并成一张网格（几十个 draw call）；材质全在 surface.gdshader 里现算（砖缝、方砖缝、木纹）。
## 窗户是墙上真挖的洞：玻璃缩进去、窗台凸出来，太阳一斜就有影子。
## 坐标：米。X = 2D 的 x / 100，地面 Y = 0，人走的那条线 Z = 0，店面在 FZ（人身后一米多），马路在前头。
## 年代：set_look 换店招（小卖部→便利店）、加防盗窗（少年起）、空调外机（青年起）。


const FZ := -1.25     ## 店面那堵墙的前脸
const CURB := 1.45    ## 马路牙子
const WIDTH := 40.0
const DOOR_X := 16.9     ## 3 号楼单元门的正中
const Glow := preload("res://scripts/world3d/glow3d.gd")

var _season_nodes: Array = []   ## [节点, 哪几个季节有]

var _gate := Vector3.ZERO  ## 拱门：x、起拱多高、半径


func build(sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 20251112
	look = p_look
	_begin()
	_ground()
	_corner(-6.0, 2.1)
	_breakfast(2.1, 8.3)
	_shop(8.3, 13.2)
	_alley(13.2, 24.3)
	_bikeshop(24.3, 30.6)
	_teahouse(30.6, 38.2)
	_street_end(38.2, 48.0)
	_poles()
	_background()
	chimney(Vector3(-9.0, 0, -62.0), 21.0)
	chimney(Vector3(-4.5, 0, -66.0), 18.0)
	vapor(Vector3(-9.0, 21.0, -62.0), 7.0, 7.0, Color(0.93, 0.91, 0.90), 0.55, 0.5)
	for k in 9:
		prop("poplar", Vector3(-3.0 + k * 6.1 + 1.7 * sin(k * 2.1), 0, -15.2 - 1.2 * (k % 3)), k * 1.3, 0.8 + 0.12 * (k % 4))
	_props()
	_commit(self)
	_neon_signs()
	_era_bits()
	_seasonal()
	set_look(look)
	_props_in(["spring", "summer", "autumn"], [["pots_row", Vector3(15.0, 0, -1.0), 0.0, 0.9]])
	_props_in(["winter"], [["pots_winter", Vector3(15.0, 0, -1.0), 0.0, 0.9], ["snow_heap", Vector3(22.7, 0, -0.95), 0.0, 0.85], ["snow_bank", Vector3(12.9, 0, -0.95), 0.0, 0.8], ["coal_stack", Vector3(29.9, 0, -0.95), 0.0, 0.95], ["snowman", Vector3(-1.2, 0, -0.9), -0.1, 0.9]], [[2.0, 12.4, 0.95], [30.0, 19.0, 1.05]])
	set_season(season)


# ======================================================================
# 地面：人行道方砖、马路牙子、柏油马路、车道线、井盖
# ======================================================================

## Blender 做的街上小件（set3d.prop）
func _props() -> void:
	prop("bicycle", Vector3(-1.6, 0, -0.75))
	prop("cat_sit", Vector3(9.0, 0, -0.7), 0.3)
	prop("crates", Vector3(12.6, 0, -0.85), 0.0, 0.9)
	prop("scooter", Vector3(39.2, 0, -0.8), 3.14)
	prop("trash_bins", Vector3(31.0, 0, -0.8), 0.0, 0.95)
	prop("bird_cage", Vector3(33.0, 2.35, -0.7))
	prop("chess_table", Vector3(36.9, 0, -0.55))
	prop("tyre", Vector3(27.6, 0, -0.95), 0.2)
	prop("trike", Vector3(42.0, 0, -0.8))
	prop("bicycle", Vector3(44.4, 0, -0.8))
	# 会动的小东西（critters3d.gd）
	steam(Vector3(4.82, 1.72, -0.65), 1.0)
	steam(Vector3(5.8, 1.0, -0.65), 0.7, 4)
	sparrows(Vector3(11.4, 0.0, 0.6), 4)
	sparrows(Vector3(24.6, 0.0, 0.55), 5, 1.0)
	sparrows(Vector3(35.0, 0.0, 0.6), 3, 0.6)


func _ground() -> void:
	bx("pavers", -12.0, 52.0, -0.2, 0.0, FZ - 0.4, CURB)
	bx("curb", -12.0, 52.0, -0.2, 0.0, CURB, CURB + 0.28)
	bx("asphalt", -12.0, 52.0, -0.4, -0.16, CURB + 0.28, 26.0)
	# 车道线：一段一段的虚线
	var x := -11.0
	while x < 52.0:
		bx("paint", x, x + 2.2, -0.16, -0.155, 6.6, 6.75)
		x += 4.5
	# 路边一条白实线
	bx("paint", -12.0, 52.0, -0.16, -0.155, CURB + 0.5, CURB + 0.6)
	# 井盖、雨水箅子
	for wx in [5.5, 19.0, 33.5]:
		cyl("metal", Vector3(wx, -0.163, 3.6), 0.33, 0.33, 0.012, 22)
		cyl("rubber", Vector3(wx, -0.151, 3.6), 0.296, 0.296, 0.004, 22)
		cyl("metal", Vector3(wx, -0.147, 3.6), 0.276, 0.276, 0.005, 22)
		for i in range(-2, 3):
			var half := 0.24 - absi(i) * 0.032
			bx("concrete", wx - half, wx + half, -0.142, -0.136, 3.59 + i * 0.085, 3.608 + i * 0.085, Color("#988e7f"))
	for wx in [9.4, 26.8]:
		bx("metal", wx, wx + 0.8, -0.165, -0.15, CURB + 0.3, CURB + 0.65)
		for i in 10:
			bx("rubber", wx + 0.03 + i * 0.076, wx + 0.08 + i * 0.076, -0.15, -0.14, CURB + 0.32, CURB + 0.63)


# ======================================================================
# 一段一段的街
# ======================================================================

## 街口：往小学去的一条小路，路边矮墙、冬青、路牌
func _corner(x0: float, x1: float) -> void:
	# 侧街：柏油往后延伸
	bx("asphalt", x0, x1 - 0.3, -0.2, -0.01, -40.0, FZ - 0.4)
	bx("curb", x1 - 0.3, x1, -0.2, 0.06, -40.0, FZ - 0.4)
	# 左边一栋楼的山墙（远一点）
	upper_floors("brick_grey", x0 - 6.0, x0 + 1.5, 0.0, 3, FZ - 2.0, FZ - 12.0)
	# 矮墙 + 冬青（学校那边）
	bx("brick_grey", x0 + 1.6, x0 + 4.4, 0.0, 0.85, -6.0, -5.7)
	_hedge(Vector3(x0 + 3.0, 0.85, -5.9), 2.6, 0.5)
	# 路牌：蓝底白字，指向小学
	cyl("metal", Vector3(1.4, 0, -0.2), 0.035, 0.035, 2.6, 8)
	bx("sign_green", 0.12, 1.4, 2.2, 2.5, -0.23, -0.19)
	_label("育红小学 ←", Vector3(0.76, 2.35, -0.185), 0.0048, Color("#f4eee1"))
	_tree(Vector3(-1.0, 0, -1.6), 1.0, "huai")


## 临街的平房：檐口一溜木椽头，瓦顶，屋顶上一根烟筒
func _low_house(x0: float, x1: float) -> void:
	bx("brick_grey", x0, x1, 2.7, FLOOR_H, FZ - 4.6, FZ - 0.3)
	tile_roof(x0 - 0.12, x1 + 0.12, FLOOR_H + 0.02, FZ + 0.34, FZ - 4.8, 1.15)
	bx("wood", x0 - 0.12, x1 + 0.12, FLOOR_H - 0.06, FLOOR_H + 0.03, FZ + 0.22, FZ + 0.32)
	var x := x0 + 0.1
	while x < x1:
		bx("wood", x, x + 0.07, FLOOR_H - 0.13, FLOOR_H - 0.05, FZ, FZ + 0.30)
		x += 0.34
	var cx := x1 - 1.1
	bx("brick_grey", cx, cx + 0.42, FLOOR_H + 0.4, FLOOR_H + 1.75, FZ - 1.5, FZ - 1.1)
	bx("concrete", cx - 0.05, cx + 0.47, FLOOR_H + 1.75, FLOOR_H + 1.83, FZ - 1.55, FZ - 1.05)


func _breakfast(x0: float, x1: float) -> void:
	var z := FZ
	# 平房：抹灰刷绿墙裙，两面坡的瓦顶。压得低，后头的树、楼、天都露得出来
	_low_house(x0, x1)
	# 一层：整面敞开的铺面，里头是后厨
	var open0 := x0 + 0.35
	var open1 := x1 - 0.35
	wall("plaster", x0, x1, 0.0, FLOOR_H, z, 0.3, [Rect2(open0, 0.0, open1 - open0, 2.55)])
	bx("plaster_green", x0, open0, 0.0, 1.0, z, z + 0.02)
	bx("plaster_green", open1, x1, 0.0, 1.0, z, z + 0.02)
	_room(open0, open1, 0.0, 2.55, z, 3.2, "plaster", "concrete")
	# 店里：后墙一排架子、灶台冒着热气的大锅、案板
	bx("wood", open0 + 0.2, open1 - 0.2, 0.0, 0.9, z - 3.0, z - 2.5)
	bx("chrome", open0 + 0.17, open1 - 0.17, 0.85, 0.9, z - 3.06, z - 2.46)
	for i in [0, 1, 3]:
		var sx: float = open0 + 0.6 + i * 0.85
		cyl("metal_white", Vector3(sx, 0.9, z - 2.75), 0.24, 0.26, 0.28, 14)
		cyl("metal", Vector3(sx, 1.18, z - 2.75), 0.27, 0.26, 0.02, 14)
		cyl("chrome", Vector3(sx, 1.2, z - 2.75), 0.26, 0.07, 0.055, 14)
		bc("wood", Vector3(sx, 1.27, z - 2.75), Vector3(0.1, 0.035, 0.045))
		for side in [-0.28, 0.28]:
			bc("metal", Vector3(sx + side, 1.11, z - 2.75), Vector3(0.1, 0.045, 0.095))
	for i in [2, 4, 5]:
		var sx: float = open0 + 0.6 + i * 0.85
		for j in i + 1:
			cyl("metal_white", Vector3(sx - 0.115, 0.9 + j * 0.046, z - 2.75), 0.07, 0.099, 0.078, 10)
			cyl("shopglass", Vector3(sx - 0.115, 0.978 + j * 0.046, z - 2.75), 0.1, 0.1, 0.012, 10)
		cyl("wood_red", Vector3(sx + 0.12, 0.9, z - 2.75), 0.067, 0.067, 0.18, 10)
		for j in 4:
			cyl("wood_light", Vector3(sx + 0.09 + j * 0.024, 1.08, z - 2.75), 0.01, 0.01, 0.12 + (j % 3) * 0.03, 5)
	bx("plaster_green", open0, open1, 0.9, 1.4, z - 3.2, z - 3.16)
	bx("wood_red", open0 + 0.96, open0 + 3.04, 1.46, 2.24, z - 3.2, z - 3.11)
	bx("paper", open0 + 1.0, open0 + 3.0, 1.5, 2.2, z - 3.11, z - 3.1)
	for sx in [open0 + 0.6, open1 - 0.6]:
		bx("metal", sx - 0.42, sx + 0.42, 2.16, 2.24, z - 1.5, z - 1.36)
		bx("lamp", sx - 0.38, sx + 0.38, 2.13, 2.16, z - 1.49, z - 1.37)
		for side in [-0.32, 0.32]:
			cyl("metal", Vector3(sx + side, 2.24, z - 1.43), 0.009, 0.009, 0.31, 4)
	_label("煎饼果子  豆浆\n油条  馄饨  锅巴菜", Vector3(open0 + 2.0, 1.85, z - 3.08), 0.0042, Color("#2b2a33"))
	# 门口的摊：不锈钢台子上一摞蒸笼、一口煎饼鏊子
	var sx0 := 4.35
	bx("metal_white", sx0, sx0 + 2.0, 0.0, 0.88, -0.95, -0.35)
	bx("chrome", sx0 - 0.02, sx0 + 2.02, 0.88, 0.92, -0.97, -0.33)
	for i in 2:
		var gx := sx0 + i * 1.0
		bx("metal", gx + 0.025, gx + 0.975, 0.08, 0.81, -0.35, -0.338)
		bx("metal_white", gx + 0.038, gx + 0.962, 0.096, 0.794, -0.338, -0.33)
		for j in 4:
			bx("metal", gx + 0.2, gx + 0.8, 0.215 + j * 0.057, 0.235 + j * 0.057, -0.33, -0.32)
		bx("chrome", gx + 0.4, gx + 0.6, 0.65, 0.7, -0.33, -0.29)
	for k in 5:
		cyl("wood", Vector3(sx0 + 0.45, 1.04 + k * 0.13, -0.65), 0.272, 0.272, 0.012, 18)
		cyl("bamboo", Vector3(sx0 + 0.45, 0.92 + k * 0.13, -0.65), 0.27, 0.27, 0.12, 18)
	cyl("bamboo", Vector3(sx0 + 0.45, 0.92 + 5 * 0.13, -0.65), 0.27, 0.06, 0.12, 18)
	cyl("metal", Vector3(sx0 + 1.45, 0.92, -0.65), 0.32, 0.32, 0.05, 20)
	cyl("chrome", Vector3(sx0 + 1.45, 0.97, -0.65), 0.3, 0.3, 0.01, 20)
	# 门前两张折叠桌、小马扎
	for tx in [6.85, 7.75]:
		_folding_table(Vector3(tx, 0, -0.75))
		for shift in [-0.18, 0.18]:
			cyl("metal_white", Vector3(tx + shift, 0.71, -0.72), 0.047, 0.09, 0.072, 12)
			cyl("shopglass", Vector3(tx + shift, 0.78, -0.72), 0.091, 0.091, 0.012, 12)
			cyl("wood_light", Vector3(tx + shift, 0.791, -0.72), 0.078, 0.078, 0.005, 12)
			for dz in [-0.04, -0.022]:
				bc("wood", Vector3(tx + shift + 0.03, 0.801, -0.72 + dz), Vector3(0.23, 0.01, 0.01), 0.22)
		cyl("wood_red", Vector3(tx, 0.71, -0.94), 0.034, 0.034, 0.14, 10)
		cyl("metal", Vector3(tx, 0.85, -0.94), 0.027, 0.021, 0.035, 10)
	# 红白条的雨棚：从墙上斜着伸出来
	var aw := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(16.0)), Vector3((x0 + x1) / 2.0, 2.68, z + 0.75))
	Kit.box_into(_tool("awning"), Vector3(x1 - x0 - 0.2, 0.03, 1.6), aw)
	bx("awning", x0 + 0.1, x1 - 0.1, 2.28, 2.5, z + 1.53, z + 1.56)
	# 招牌：红底白字
	bx("sign_red", x0 + 1.8, x0 + 4.4, 3.16, 3.76, z + 0.36, z + 0.42)
	for px: float in [x0 + 2.2, x0 + 4.0]:
		bx("metal", px - 0.02, px + 0.02, 3.1, 3.6, z + 0.30, z + 0.36)
	_label("早点", Vector3(x0 + 3.1, 3.46, z + 0.425), 0.0105, Color("#f8f1e2"))
	# 汽车站牌（坐车去外地）：路边一根杆、一块牌
	cyl("metal", Vector3(3.3, 0, -1.02), 0.04, 0.04, 2.5, 8)
	bx("metal_white", 3.0, 3.6, 1.9, 2.5, -1.06, -0.98)
	_label("长途\n汽车站", Vector3(3.3, 2.2, -0.975), 0.0048, Color("#2c6b56"))
	_shop_light(Vector3((x0 + x1) / 2.0, 2.2, z - 1.0), 1.0)


func _shop(x0: float, x1: float) -> void:
	var z := FZ
	_low_house(x0, x1)
	# 一层：两边大橱窗、中间门
	var door0 := 9.9
	var door1 := 10.95
	var win_l := Rect2(x0 + 0.35, 0.55, door0 - x0 - 0.55, 1.95)
	var win_r := Rect2(door1 + 0.2, 0.55, x1 - door1 - 0.55, 1.95)
	wall("plaster_grey", x0, x1, 0.0, FLOOR_H, z, 0.3, [win_l, Rect2(door0, 0.0, door1 - door0, 2.35), win_r])
	_room(x0 + 0.3, x1 - 0.3, 0.0, 2.6, z, 3.4, "plaster", "pavers")
	# 店里：一排排货架，一格格五颜六色的货
	var goods := [Color("#c9473c"), Color("#e2b33c"), Color("#3f7d68"), Color("#e9e1cf"), Color("#4a6aa0"), Color("#d77a3a"), Color("#8b3c6b"), Color("#f0d070")]
	for row in [[z - 0.5, x0 + 0.5, door0 - 0.15], [z - 0.5, door1 + 0.25, x1 - 0.5], [z - 3.0, x0 + 0.5, x1 - 0.5]]:
		var rz: float = row[0]
		bx("wood", row[1], row[2], 0.0, 0.05, rz - 0.4, rz)
		for shelf in 4:
			var sy := 0.35 + shelf * 0.5
			bx("wood", row[1], row[2], sy, sy + 0.03, rz - 0.4, rz)
			var gx: float = row[1] + 0.04
			while gx < float(row[2]) - 0.08:
				var gw := _rng.randf_range(0.07, 0.18)
				var gh := _rng.randf_range(0.12, 0.32)
				bx(ns("goods"), gx, gx + gw, sy + 0.03, sy + 0.03 + gh, rz - 0.32, rz - 0.06, goods[_rng.randi() % goods.size()])
				if rz > z - 1.0:
					bx("paper", gx + 0.01, gx + gw - 0.01, sy + 0.03 + gh * 0.45, sy + 0.03 + gh * 0.69, rz - 0.06, rz - 0.054)
				gx += gw + 0.015
	# 橱窗玻璃（亮面）和门：绿漆木门、上半截玻璃
	for r in [win_l, win_r]:
		var rr: Rect2 = r
		# 高窗映着街对面，视线齐平处留给陈列的货架。
		bx("glass", rr.position.x, rr.end.x, 2.16, rr.end.y, z - 0.2, z - 0.19)
		for edge in [rr.position.x + 0.025, rr.get_center().x, rr.end.x - 0.025]:
			bx("wood_green", edge - 0.025, edge + 0.025, rr.position.y, rr.end.y, z - 0.23, z - 0.14)
		for edge in [rr.position.y, 2.12, rr.end.y - 0.05]:
			bx("wood_green", rr.position.x, rr.end.x, edge, edge + 0.05, z - 0.24, z - 0.13)
		bx("wood_green", rr.position.x - 0.05, rr.end.x + 0.05, rr.position.y - 0.08, rr.position.y, z - 0.25, z + 0.04)
	bx("wood_green", door0 + 0.05, door1 - 0.05, 0.0, 2.3, z - 0.2, z - 0.15)
	bx("glass", door0 + 0.15, door1 - 0.15, 1.1, 2.15, z - 0.155, z - 0.14)
	bx("wood_green", door0 + 0.15, door1 - 0.15, 0.2, 0.88, z - 0.15, z - 0.135, Color("#c4cbd8"))
	bx("metal", door1 - 0.2, door1 - 0.12, 0.9, 1.08, z - 0.15, z - 0.11)
	bx("chrome", door1 - 0.29, door1 - 0.15, 1.0, 1.04, z - 0.11, z - 0.06)
	# 招牌：绿底白字
	bx("sign_green", x0 + 0.6, x1 - 0.6, 2.62, 3.05, z + 0.01, z + 0.09)
	_labels["shop"] = _label("小卖部", Vector3((x0 + x1) / 2.0, 2.84, z + 0.095), 0.0082, Color("#f4eee1"))
	for sy in [2.65, 3.015]:
		bx("paper", x0 + 0.64, x1 - 0.64, sy, sy + 0.011, z + 0.09, z + 0.096)
	# 门口：冰柜（白的，印个「冰」）、邮筒（绿）
	bx("metal_white", 11.2, 12.15, 0.0, 0.85, -0.95, -0.35)
	bx("chrome", 11.2, 12.15, 0.85, 0.88, -0.95, -0.35)
	bx("shopglass", 11.2, 12.15, 0.14, 0.18, -0.35, -0.34)
	bx("shopglass", 11.2, 12.15, 0.74, 0.77, -0.35, -0.34)
	for i in 8:
		bx("metal", 11.93, 12.11, 0.24 + i * 0.035, 0.254 + i * 0.035, -0.35, -0.34)
	for i in 2:
		bx("shopglass", 11.23 + i * 0.46, 11.666 + i * 0.46, 0.88, 0.89, -0.91, -0.4)
		bx("metal", 11.35 + i * 0.46, 11.54 + i * 0.46, 0.89, 0.92, -0.44, -0.405)
	_label("冰 糕", Vector3(11.675, 0.5, -0.345), 0.006, Color("#3b7ea8"))
	cyl("metal_green", Vector3(12.55, 0, -0.55), 0.24, 0.24, 1.12, 16)
	cyl("metal_green", Vector3(12.55, 1.12, -0.55), 0.27, 0.1, 0.16, 16)
	bx("metal", 12.38, 12.72, 0.92, 0.95, -0.32, -0.3)
	_label("邮", Vector3(12.55, 0.65, -0.305), 0.007, Color("#f4eee1"))
	_shop_light(Vector3((x0 + x1) / 2.0, 2.2, z - 1.5), 0.9)
	tube_lamp(Color("#ff5c9a"))


func _alley(x0: float, x1: float) -> void:
	var z := FZ
	var lane0 := 13.45
	var lane1 := 14.65
	var b0 := lane1
	var b1 := 20.0
	# 胡同口左边那一小段（接小卖部）
	upper_floors("brick_dark", x0, lane0, 0.0, 2, z, z - 9.0, 0.0, 9.0)
	# 胡同：两边是墙，地上铺砖，往里走一盏灯
	bx("pavers", lane0, lane1, -0.2, 0.0, -24.0, FZ - 0.4)
	bx("brick_dark", lane0 - 0.25, lane0, 0.0, 6.0, -24.0, z - 0.3)
	bx("brick", lane1, lane1 + 0.25, 0.0, 9.6, -24.0, z - 0.3)
	# 过街楼：胡同口上头还是楼，下面一个门洞
	bx("brick_dark", lane0, lane1, 2.6, 6.75, z - 0.3, z)
	bx("concrete", lane0 - 0.05, lane1 + 0.05, 2.5, 2.62, z - 0.35, z + 0.05)
	bx("wood_light", lane0 + 0.2, lane1 - 0.2, 2.9, 3.2, z + 0.0, z + 0.06)
	_label("早市", Vector3((lane0 + lane1) / 2.0, 3.05, z + 0.065), 0.0055, Color("#2b2a33"))
	_lamp_wall(Vector3((lane0 + lane1) / 2.0, 2.4, -9.0))
	# 胡同深处：尽头一面墙、晾着的衣服
	bx("plaster", lane0, lane1, 0.0, 4.0, -24.2, -24.0)
	tube("metal", PackedVector3Array([Vector3(lane0, 2.3, -14.0), Vector3(lane1, 2.25, -14.0)]), 0.008, 4)
	for k in 3:
		bx("goods", lane0 + 0.2 + k * 0.35, lane0 + 0.45 + k * 0.35, 1.7, 2.25, -14.02, -13.98, [Color("#d9485f"), Color("#e8e2d4"), Color("#4a6aa0")][k])
	# 3 号楼：上头两层红砖；底下一层单搭，门洞是真通的
	upper_floors("brick", b0, b1, FLOOR_H, 2, z, z - 11.0, 1.15, 1.85, 0.55, FLOOR_H)
	_entrance(b0, b1)
	_lane(b1, 22.9)
	# 石头棋桌、两个石墩
	var cx := 20.1
	cyl("stone", Vector3(cx, 0, -0.65), 0.16, 0.2, 0.66, 12)
	cyl("stone", Vector3(cx, 0.66, -0.65), 0.42, 0.42, 0.06, 20)
	bx("paper", cx - 0.2, cx + 0.2, 0.721, 0.723, -0.85, -0.45)
	Kit.chess_into(_tool("goods"), _tool("goods"), _tool("goods"), Vector3(cx, 0.723, -0.65), 0.4)
	for sx in [cx - 0.7, cx + 0.7]:
		cyl("stone", Vector3(sx, 0, -0.65), 0.17, 0.15, 0.4, 12)
	# 夜市的小摊（灯下一张桌子、一筐水果）
	_folding_table(Vector3(24.0, 0, -0.85), false)
	cyl("bamboo", Vector3(24.0, 0.72, -0.85), 0.22, 0.26, 0.16, 12)
	for k in 7:
		var fx := 23.87 + (k % 4) * 0.08
		Kit.box_into(_tool("goods"), Vector3(0.07, 0.07, 0.07), Transform3D(Basis(), Vector3(fx, 0.9, -0.9 + (k / 4) * 0.08)), Color("#e07a2f"))
	_lamp_post(Vector3(24.24, 0, -0.95), 2.0, 0.8)
	# 门前的大槐树
	_tree(Vector3(18.65, 0, -0.95), 0.95, "huai")
	# 去公园的口子：里弄边上一道矮门，后头一片绿
	var g0 := 23.2
	bx("pavers", g0, x1, -0.2, 0.0, -18.0, FZ - 0.4)
	for px: float in [g0 + 0.02, x1 - 0.22]:
		bx("brick_grey", px, px + 0.2, 0.0, 1.9, -1.4, -1.2)
	bx("metal_green", g0 + 0.2, x1 - 0.2, 1.65, 1.92, -1.36, -1.26)
	_label("公园", Vector3((g0 + x1) / 2.0, 1.785, -1.255), 0.0040, Color("#f4eee1"))
	for k in 4:
		_tree(Vector3(g0 + 0.5 + k * 0.5, 0, -6.0 - k * 2.7), 0.8 + _rng.randf() * 0.4, "huai")
	_hedge(Vector3((g0 + x1) / 2.0, 0.0, -3.0), x1 - g0 - 0.2, 0.6)


## 3 号楼门口，两个人从小站到老的地方。门开着，看得见里头：刷了半截绿漆的楼道、信箱、往上拐的楼梯、一只灯泡，
## 夜里那一块黄光从门里铺到人行道上。墙根是水刷石的墙裙，爬山虎从门头爬到二楼，边上一块黑板报
func _entrance(b0: float, b1: float) -> void:
	extra_mats["dado"] = [6, "#a59c8c", "#000000", Vector2.ONE, 0.92, 0.8, 0.5, 0.08, 0.0]
	extra_mats["hall_up"] = [0, "#ead9b2", "#000000", Vector2.ONE, 0.92, 0.2, 0.25, 0.0, 0.0]
	extra_mats["hall_low"] = [0, "#5f8f74", "#000000", Vector2.ONE, 0.7, 0.2, 0.25, 0.0, 0.0]
	extra_mats["hall_step"] = [0, "#b9a88a", "#000000", Vector2.ONE, 0.9, 0.3, 0.2, 0.0, 0.0]
	extra_mats["chalkboard"] = [0, "#2a463c", "#000000", Vector2.ONE, 0.9, 0.2, 0.3, 0.0, 0.0]
	extra_mats["enamel"] = [0, "#2f5f9e", "#000000", Vector2.ONE, 0.5, 0.0, 0.15, 0.0, 0.0]
	extra_mats["chalk"] = [0, "#ffffff", "#000000", Vector2.ONE, 0.95, 0.0, 0.0, 0.0, 0.0]
	extra_glow["hall_up"] = [0.44, "#d8883e"]
	extra_glow["hall_low"] = [0.30, "#7a7a34"]
	extra_glow["hall_step"] = [0.34, "#a8662e"]
	var z := FZ
	var dx := DOOR_X
	var h0 := dx - 0.70
	var h1 := dx + 0.70
	var top := 2.42
	var wx := 18.25
	wall("brick", b0, b1, 0.0, FLOOR_H, z, 0.3, [Rect2(h0, -0.1, h1 - h0, top + 0.1), Rect2(wx, 1.15, 1.15, 1.4)])
	window(wx, 1.15, 1.15, 1.4, z)
	bx("brick", b0, h0 - 0.35, 0.0, FLOOR_H, z - 11.0, z - 0.3)
	bx("brick", h1 + 0.35, b1, 0.0, FLOOR_H, z - 11.0, z - 0.3)
	bx("brick", h0 - 0.35, h1 + 0.35, 0.0, FLOOR_H, z - 11.0, z - 3.9)
	for seg: Array in [[b0, h0 - 0.26], [h1 + 0.26, b1]]:   # 墙裙
		bx("dado", seg[0], seg[1], 0.0, 1.0, z, z + 0.05)
		bx("concrete", seg[0], seg[1], 1.0, 1.06, z, z + 0.08)
	# 门套、雨搭、台阶
	for sx: float in [-1.0, 1.0]:
		var e := dx + sx * 0.70
		bx("concrete", minf(e, e + sx * 0.26), maxf(e, e + sx * 0.26), 0.0, top + 0.2, z - 0.02, z + 0.12)
	bx("concrete", h0 - 0.26, h1 + 0.26, top, top + 0.26, z - 0.02, z + 0.12)
	bx("concrete", h0 - 0.45, h1 + 0.45, top + 0.26, top + 0.38, z, z + 0.85)
	bx("dado", h0 - 0.40, h1 + 0.40, 0.0, 0.13, z - 0.2, z + 0.42)
	# 两扇绿漆的门往里敞着，贴着两边墙；门上的福字倒着
	for sx: float in [-1.0, 1.0]:
		var e := dx + sx * 0.66
		bx("metal_green", minf(e, e + sx * 0.05), maxf(e, e + sx * 0.05), 0.13, 2.36, z - 0.98, z - 0.28)
		bx("glass", minf(e - sx * 0.01, e), maxf(e - sx * 0.01, e), 1.25, 2.15, z - 0.88, z - 0.38, Color(0.9, 0.2, 0))
	# 楼道：半截绿漆半截白灰，一层台阶一层台阶往里、往上
	var back := z - 3.7
	_dry(Vector3(h0 - 0.35, -0.05, back), Vector3(h1 + 0.35, 2.9, z - 0.05))
	bx("hall_step", h0 - 0.35, h1 + 0.35, -0.02, 0.13, back, z - 0.2)
	for w: Array in [[h0 - 0.35, h0 - 0.25, back, z - 0.3], [h1 + 0.25, h1 + 0.35, back, z - 0.3], [h0 - 0.35, h1 + 0.35, back - 0.1, back]]:
		bx("hall_low", w[0], w[1], 0.0, 1.32, w[2], w[3])
		bx("hall_up", w[0], w[1], 1.32, 3.0, w[2], w[3])
	bx("hall_up", h0 - 0.3, h1 + 0.3, 2.95, 3.05, back, z - 0.3)
	for k in 10:
		bx("hall_step", dx - 0.10, h1 + 0.25, 0.13, 0.13 + 0.165 * (k + 1), z - 1.35 - 0.235 * (k + 1), z - 1.35 - 0.235 * k)
	for k in 6:   # 栏杆
		var hz := z - 1.45 - 0.42 * k
		bx("metal_green", dx - 0.12, dx - 0.09, 0.2 + 0.295 * k, 1.05 + 0.295 * k, hz - 0.015, hz + 0.015)
	tube("wood", PackedVector3Array([Vector3(dx - 0.105, 1.02, z - 1.35), Vector3(dx - 0.105, 2.72, z - 3.7)]), 0.032, 6)
	for k in 6:   # 墙上一排信箱
		var bxk := h0 - 0.20 + (k % 3) * 0.24
		var byk := 1.42 + (k / 3) * 0.26
		bx("metal_green", bxk, bxk + 0.21, byk, byk + 0.22, back, back + 0.12)
		bx("sign_ink", bxk + 0.04, bxk + 0.17, byk + 0.13, byk + 0.15, back + 0.12, back + 0.125)
	bx("sign_red", h1 + 0.02, h1 + 0.22, 1.5, 1.9, back + 0.01, back + 0.03)
	tube("metal", PackedVector3Array([Vector3(dx - 0.25, 2.95, z - 1.5), Vector3(dx - 0.25, 2.38, z - 1.5)]), 0.008, 4)
	cyl("lamp", Vector3(dx - 0.25, 2.28, z - 1.5), 0.05, 0.03, 0.1, 10)
	# 门牌：蓝底白字的搪瓷牌
	bx("enamel", h1 + 0.36, h1 + 0.88, 1.86, 2.16, z, z + 0.03)
	_label("3 号楼", Vector3(h1 + 0.62, 2.01, z + 0.036), 0.0036, Color("#f4f1e6"))
	# 门头一盏搪瓷罩的灯
	tube("metal", PackedVector3Array([Vector3(dx, top + 0.62, z), Vector3(dx, top + 0.80, z + 0.3), Vector3(dx, top + 0.72, z + 0.52)]), 0.016, 6)
	cyl("metal_green", Vector3(dx, top + 0.56, z + 0.52), 0.19, 0.05, 0.15, 14)
	cyl("lamp", Vector3(dx, top + 0.50, z + 0.52), 0.055, 0.055, 0.07, 10)
	_add_lamp(Vector3(dx - 0.1, 2.2, z + 0.9), Color(1.0, 0.76, 0.46), 4.4, 1.6)
	_blackboard(14.98)
	_ivy([[Vector3(14.95, 4.3, z + 0.08), Vector3(0.55, 1.5, 0.13), 46], [Vector3(15.35, 5.6, z + 0.08), Vector3(0.9, 0.8, 0.13), 40],
		[Vector3(15.6, 3.05, z + 0.10), Vector3(1.0, 0.34, 0.14), 40], [Vector3(17.35, 3.12, z + 0.12), Vector3(0.85, 0.28, 0.16), 34], [Vector3(19.7, 3.4, z + 0.08), Vector3(0.42, 1.9, 0.13), 40]])
	# 光：楼道里白天也亮着一点；夜里从门里铺出来，一直铺到马路牙子
	var g := Glow.new()
	g.panel(h0 - 0.25, h1 + 0.25, 0.13, 2.95, back + 0.02, Color(1.0, 0.68, 0.34), 0.36)
	g.panel(h0, h1, 0.13, top, z - 0.9, Color(1.0, 0.66, 0.34), 0.14)
	g.soft(Vector3(dx - 0.25, 2.3, z - 1.4), 0.7, Color(1.0, 0.74, 0.40), 0.8)
	add_child(g.mesh(0.45))
	var n := Glow.new()
	n.pool(Vector3(dx, 0.014, 0), 0.85, z + 0.4, CURB - 0.05, Color(1.0, 0.66, 0.32), 0.55)
	n.soft(Vector3(dx, top + 0.5, z + 0.58), 0.6, Color(1.0, 0.72, 0.38), 0.6)
	add_child(n.mesh())


## 黑板报：木头框、一条小檐，彩粉笔画的题头和花，底下一行行的字（是道道，不是真字）
func _blackboard(cx: float) -> void:
	var z := FZ + 0.09
	bx("wood", cx - 0.80, cx + 0.80, 1.12, 2.24, z, z + 0.05)
	bx("chalkboard", cx - 0.74, cx + 0.74, 1.18, 2.18, z + 0.05, z + 0.06)
	bx("wood", cx - 0.86, cx + 0.86, 2.24, 2.30, z, z + 0.20)
	bx("wood", cx - 0.80, cx + 0.80, 1.08, 1.12, z, z + 0.12)
	for k in 3:   # 粉笔头
		bx("chalk", cx + 0.3 + k * 0.1, cx + 0.36 + k * 0.1, 1.12, 1.135, z + 0.07, z + 0.085, [Color("#f4f1e8"), Color("#f2b8b0"), Color("#f3dc8c")][k])
	_label("黑 板 报", Vector3(cx, 2.05, z + 0.068), 0.0042, Color("#f6e6a6"))
	var f := z + 0.062
	for k in 16:   # 题头底下的花边
		var u := cx - 0.66 + k * 0.088
		bx("chalk", u, u + 0.055, 1.93 + 0.012 * (k % 2), 1.942 + 0.012 * (k % 2), f - 0.002, f, [Color("#f2a7a0"), Color("#a9d8c0")][k % 2])
	for col in 2:
		for line in 9:
			var x := cx - 0.66 + col * 0.52
			var y := 1.84 - line * 0.066
			bx("chalk", x, x + 0.44 - 0.09 * float((line * 5 + col * 2) % 4), y, y + 0.014, f - 0.002, f, Color("#d9ddd2"))
	# 右下角一朵向日葵
	var c := Vector3(cx + 0.55, 1.62, f)
	for k in 10:
		var a := TAU * k / 10.0
		bc("chalk", c + Vector3(cos(a), sin(a), 0) * 0.095, Vector3(0.07, 0.030, 0.003), 0.0, 0.0, Color("#f2cf5e"))
	bc("chalk", c, Vector3(0.10, 0.10, 0.004), 0.0, 0.0, Color("#c98a4e"))
	bx("chalk", c.x - 0.007, c.x + 0.007, 1.22, 1.52, f - 0.002, f, Color("#a9d8c0"))
	bx("chalk", c.x, c.x + 0.10, 1.34, 1.37, f - 0.002, f, Color("#a9d8c0"))


## 爬山虎：一片片贴着墙（按季节换色、冬天落光，和树走同一套）
func _ivy(patches: Array) -> void:
	var mat := ShaderMaterial.new()
	mat.shader = FOLIAGE
	mat.set_shader_parameter("sway", 0.12)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Array in patches:
		_crown(st, p[0], p[1], p[2], 0.40)
	var mi := MeshInstance3D.new()
	mi.name = "ivy"
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)
	_foliage.append([mi, mat, "huai"])


## 河畔里：从楼边上往里去的一条里弄，这条街的主画面。口上一道青砖拱门，门里两边的平房一间间往远处缩，
## 电线、晾的衣裳横在头顶，尽头没有墙，是天，傍晚太阳正好落在那儿（镜头的灭点总在人身后，走到门前就对上了）
func _lane(x0: float, x1: float) -> void:
	var z := FZ
	var cx := (x0 + x1) / 2.0
	bx("pavers", x0, x1, -0.2, 0.0, -46.0, FZ - 0.4)
	bx("stone", cx - 0.16, cx + 0.16, 0.0, 0.012, -46.0, FZ - 0.4)      # 当中一溜长条石
	# 拱门：两边门垛、一圈立砖、门额上刻着地名、瓦顶
	var half := 1.12
	var spring := 1.75
	_gate = Vector3(cx, spring, half + 0.29)
	for sx: float in [-1.0, 1.0]:
		var e := cx + sx * half
		var far := x0 if sx < 0.0 else x1
		bx("brick_grey", minf(e, far), maxf(e, far), 0.0, spring, z - 0.42, z + 0.02)
		bx("stone", minf(e, e + sx * 0.36), maxf(e, e + sx * 0.36), 0.0, 0.42, z - 0.46, z + 0.06)
	var n := 13
	for i in n:   # 拱：一块块立着的砖，外头填满到门额
		var a := PI * (float(i) + 0.5) / n
		var d := Vector3(cos(a), sin(a), 0.0)
		Kit.box_into(_tool("brick"), Vector3(0.26, half * PI / n * 1.12, 0.50), Transform3D(Basis(Vector3.BACK, a), Vector3(cx, spring, z - 0.20) + d * (half + 0.12)))
	var m := 14
	for i in m:   # 拱肩：一条条竖着填
		var u0 := -half - 0.38 + (half * 2.0 + 0.76) * i / m
		var u1 := -half - 0.38 + (half * 2.0 + 0.76) * (i + 1) / m
		var um := minf(absf(u0), absf(u1))
		var y := spring + sqrt(maxf(0.0, pow(half + 0.20, 2.0) - um * um))
		bx("brick_grey", maxf(cx + u0, x0), minf(cx + u1, x1), y - 0.02, 3.62, z - 0.40, z)
	bx("paint", cx - 0.86, cx + 0.86, 3.08, 3.50, z, z + 0.05)
	bx("concrete", cx - 0.92, cx + 0.92, 3.50, 3.55, z, z + 0.08)
	bx("concrete", cx - 0.92, cx + 0.92, 3.03, 3.08, z, z + 0.08)
	_label("河 畔 里", Vector3(cx, 3.29, z + 0.055), 0.0085, Color("#b3261e"))
	bx("concrete", x0, x1 + 0.1, 3.62, 3.74, z - 0.50, z + 0.12)
	tile_roof(x0, x1 + 0.12, 3.74, z + 0.30, z - 0.72, 0.42)
	bx("brick_grey", x1, x1 + 0.3, 0.0, 3.62, z - 0.42, z + 0.02)
	# 两边：一间间平房，进深、高矮错开；朝里弄开着门窗
	var doors := [Color("#8a3a30"), Color("#3f6c5b"), Color("#5b4a7a"), Color("#8a3a30"), Color("#46606a")]
	for sx: float in [-1.0, 1.0]:
		var face := x0 if sx < 0.0 else x1
		var za := -12.4 if sx < 0.0 else -2.0
		var k := 0
		while za > -44.0:
			var len := 5.2 + fmod(k * 2.7 + (1.3 if sx > 0.0 else 0.0), 2.6)
			var zb := za - len
			var set_in := 0.10 * float((k * 7) % 4)
			var f := face + sx * set_in
			var h := 2.45 + 0.28 * float((k * 5 + (1 if sx > 0.0 else 0)) % 3)
			var key: String = ["brick_grey", "plaster", "brick", "brick_grey"][(k + (2 if sx > 0.0 else 0)) % 4]
			bx(key, minf(f, f + sx * 3.5), maxf(f, f + sx * 3.5), 0.0, h, zb, za - 0.02)
			# 坡顶朝着里弄，檐子伸出来一截
			gable_roof(minf(f - sx * 0.32, f + sx * 3.7), maxf(f - sx * 0.32, f + sx * 3.7), h, za, zb, 1.05, key)
			var dz := za - 1.5
			var dc: Color = doors[(k * 3 + (1 if sx > 0.0 else 0)) % doors.size()]
			var o := f - sx * 0.03
			bx("goods", minf(o, f), maxf(o, f), 0.12, 2.05, dz - 0.46, dz + 0.46, dc)
			bx("stone", minf(f - sx * 0.3, f), maxf(f - sx * 0.3, f), 0.0, 0.13, dz - 0.6, dz + 0.6)
			for q: float in [-0.62, 0.62]:   # 春联
				bx("sign_red", minf(o, f), maxf(o, f), 0.7, 1.95, dz + q - 0.09, dz + q + 0.09)
			var wz := zb + 1.5
			bx("glass", minf(o, f), maxf(o, f), 1.0, 2.0, wz - 0.55, wz + 0.55, Color(0.9 if k % 3 != 2 else 0.2, fmod(k * 0.37, 1.0), 0.3))
			bx("paint", minf(o - sx * 0.03, f), maxf(o - sx * 0.03, f), 0.92, 1.0, wz - 0.62, wz + 0.62)
			za = zb
			k += 1
	# 墙根的零碎：自行车、花盆、煤球、水缸
	prop("bicycle", Vector3(x0 + 0.42, 0, -5.4), PI * 0.5)
	prop("pots_row", Vector3(x1 - 0.34, 0, -4.4), -PI * 0.5, 0.9)
	prop("stool", Vector3(x1 - 0.5, 0, -7.6), 0.4)
	prop("crates", Vector3(x0 + 0.42, 0, -9.0), PI * 0.5, 0.8)
	prop("cat_sleep", Vector3(x1 - 0.55, 0.0, -3.1), 0.5)
	# 头顶：晾的衣裳、横着的电线
	var cloth := [Color("#d9485f"), Color("#efe7d6"), Color("#4a6aa0"), Color("#e3b04b"), Color("#efe7d6"), Color("#2f8f80")]
	for row: Array in [[-6.4, 3.62, 5], [-19.0, 3.75, 5]]:
		var wz: float = row[0]
		var y: float = row[1]
		_wire(Vector3(x0, y, wz), Vector3(x1, y - 0.1, wz), 0.10)
		for k in int(row[2]):
			if k == 2:   # 当中空着，露出胡同尽头的天
				continue
			var hx := x0 + 0.35 + k * 0.46
			var drop := 0.34 + 0.16 * float((k * 3 + int(-wz)) % 3)
			bx("goods", hx, hx + 0.36, y - 0.16 - drop, y - 0.12, wz - 0.012, wz + 0.012, cloth[(k + int(-wz)) % cloth.size()])
	for k in 6:
		var wz := -4.0 - k * 6.0
		_wire(Vector3(x0 - 0.1, 4.7 - 0.12 * k, wz), Vector3(x1 + 0.6, 4.2, wz - 1.8), 0.22)
	for wz: float in [-4.6, -13.5, -24.0]:
		_lamp_wall(Vector3(x0 + 0.12, 2.75, wz))
	# 尽头：横着的一条矮墙，后头就是天。傍晚落日从那头照进来，一道光顺着地铺到门口
	bx("brick_grey", x0 - 3.0, x1 + 3.0, 0.0, 1.0, -47.4, -47.0)
	glow_spot(Vector3(cx, 2.3, -46.0), 9.0, "dusk", 1.5)
	glow_spot(Vector3(cx, 2.0, -20.0), 2.6, "dusk", 0.8)
	beam(Vector3(cx, 3.6, -26.0), Vector3(cx, 0.0, -8.0), 2.9, "dusk", 1.3)
	beam(Vector3(cx + 0.1, 2.9, -10.0), Vector3(cx - 0.2, 0.0, -1.9), 2.2, "dusk", 0.9)
	glow_spot(Vector3(x0 + 0.3, 2.55, -4.5), 0.9, "lamp", 0.9)
	glow_spot(Vector3(x0 + 0.3, 2.55, -13.4), 0.9, "lamp", 0.7)


func _bikeshop(x0: float, x1: float) -> void:
	var z := FZ
	# 后面一栋两层的楼（往后退一点），前面是铁皮棚
	bx("plaster", x0 + 2.4, x1, 0.0, 2.9, z - 9.0, z - 3.4)
	tile_roof(x0 + 2.2, x1 + 0.2, 2.9, z - 3.0, z - 9.4, 1.5)
	# 去中学的路口：棚子左边一条窄路
	bx("asphalt", x0, x0 + 1.9, -0.2, -0.01, -30.0, FZ - 0.4)
	var s0 := x0 + 1.9
	# 棚：三根铁柱、斜的波纹铁皮顶、后墙是砖、水泥地
	bx("concrete", s0, x1, -0.2, -0.004, z - 2.8, z - 0.38)
	bx("brick_grey", s0, x1, 0.0, 2.6, z - 3.0, z - 2.75)
	bx("brick_grey", s0, s0 + 0.24, 0.0, 2.75, z - 3.0, z)
	bx("brick_grey", x1 - 0.24, x1, 0.0, 2.75, z - 3.0, z)
	var roof := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(10.0)), Vector3((s0 + x1) / 2.0, 2.85, z - 1.2))
	Kit.box_into(_tool("iron"), Vector3(x1 - s0 + 0.3, 0.025, 3.9), roof)
	for px in [s0 + 0.1, (s0 + x1) / 2.0, x1 - 0.1]:
		cyl("metal", Vector3(px, 0, z + 0.55), 0.04, 0.04, 2.55, 8)
	bx("metal", s0, x1, 2.5, 2.58, z + 0.5, z + 0.6)
	# 招牌「修车」：黑底白字，挂在棚檐上
	bx("sign_ink", s0 + 0.6, s0 + 2.3, 2.6, 3.05, z + 0.62, z + 0.68)
	_label("修车", Vector3(s0 + 1.45, 2.825, z + 0.685), 0.0095, Color("#f4eee1"))
	# 后墙上挂着一圈圈车胎、工具板
	for k in 5:
		var tx := s0 + 0.7 + k * 0.62
		_ring("rubber", Vector3(tx, 1.75 + (k % 2) * 0.12, z - 2.7), 0.33, 0.028)
	bx("wood_light", x1 - 1.8, x1 - 0.5, 1.0, 2.0, z - 2.74, z - 2.7)
	for k in 6:
		bx("metal", x1 - 1.7 + k * 0.2, x1 - 1.66 + k * 0.2, 1.2, 1.75, z - 2.7, z - 2.66)
	# 长条凳、工具箱、打气筒
	bx("wood", 27.6, 28.6, 0.42, 0.47, -0.8, -0.5)
	for lx in [27.7, 28.5]:
		bx("wood", lx - 0.03, lx + 0.03, 0.0, 0.42, -0.78, -0.52)
	bx("sign_red", 28.75, 29.2, 0.0, 0.28, -0.85, -0.55)
	cyl("metal", Vector3(26.3, 0, -0.75), 0.03, 0.03, 0.62, 8)
	# 倒扣着修的那辆二八车（车把车座着地）和停着的几辆
	_bike(Vector3(27.1, 0, -0.55), 0.0, true, "metal")
	_bike(Vector3(29.25, 0, -0.95), 0.12, false, "metal_green")
	_bike(Vector3(29.95, 0, -1.05), -0.08, false, "metal")
	_bike(Vector3(25.0, 0, -1.6), 0.0, false, "sign_red")
	_shop_light(Vector3((s0 + x1) / 2.0, 2.3, z - 1.2), 0.8)
	tube_lamp(Color("#38d6cf"))


func _teahouse(x0: float, x1: float) -> void:
	var z := FZ
	extra_mats["tea_wall"] = [6, "#e6d8b8", "#000000", Vector2.ONE, 0.92, 0.4, 0.3, 0.06, 0.0]
	extra_mats["ink_wash"] = [0, "#6f8488", "#000000", Vector2.ONE, 0.95, 0.0, 0.0, 0.0, 0.0]
	extra_mats["bulb_tea"] = [0, "#e7c56a", "#000000", Vector2.ONE, 0.5, 0.0, 0.0, 0.0, 0.0]
	# 两层木楼：一层敞开（戏台、茶座），二层木格窗，坡瓦檐
	_room(x0 + 0.3, x1 - 0.3, 0.0, 2.75, z, 4.0, "wood", "wood_light")
	bx("wood_red", x0, x0 + 0.3, 0.0, 6.2, z - 0.3, z + 0.05)
	bx("wood_red", x1 - 0.3, x1, 0.0, 6.2, z - 0.3, z + 0.05)
	for px in [x0 + 2.6, x0 + 5.1]:
		cyl("wood_red", Vector3(px, 0, z - 0.1), 0.11, 0.11, 2.75, 10)
		bx("stone", px - 0.16, px + 0.16, 0.0, 0.15, z - 0.26, z + 0.06)
	bx("wood", x0, x1, 2.75, 3.15, z - 0.3, z + 0.05)
	# 二层：一排木格窗
	var holes: Array = []
	var n := 4
	for i in n:
		var wx := x0 + 0.6 + i * (x1 - x0 - 1.2) / n + 0.15
		var ww := (x1 - x0 - 1.2) / n - 0.3
		holes.append(Rect2(wx, 3.7, ww, 1.6))
		bx("glass", wx, wx + ww, 3.7, 5.3, z - 0.22, z - 0.2, Color(_rng.randf(), _rng.randf(), 0.0))
		# 木格子
		var k := 0.0
		while k <= ww + 0.001:
			bx("wood_red", wx + k - 0.015, wx + k + 0.015, 3.7, 5.3, z - 0.2, z - 0.16)
			k += ww / 6.0
		for gy in [3.7, 4.23, 4.77, 5.28]:
			bx("wood_red", wx, wx + ww, gy, gy + 0.03, z - 0.2, z - 0.16)
	wall("wood", x0 + 0.3, x1 - 0.3, 3.15, 6.2, z, 0.3, holes)
	bx("wood", x0, x1, 2.75, 6.2, z - 9.0, z - 0.3)
	# 坡瓦檐：一层顶上、二层顶上各一道
	for ey in [3.25, 6.3]:
		var eave := Transform3D(Basis(Vector3.RIGHT, deg_to_rad(28.0)), Vector3((x0 + x1) / 2.0, ey, z + 0.35))
		Kit.box_into(_tool("tiles"), Vector3(x1 - x0 + 0.6, 0.06, 1.25), eave)
	bx("tiles", x0 - 0.3, x1 + 0.3, 6.55, 7.3, z - 9.0, z - 0.25)
	# 招牌：黑底金字的横匾
	bx("sign_ink", x0 + 1.9, x1 - 1.9, 3.35, 3.65, z + 0.06, z + 0.12)
	_label("河 畔 茶 社", Vector3((x0 + x1) / 2.0, 3.5, z + 0.125), 0.0058, Color("#e7c56a"))
	# 一串红灯笼
	for lx in [x0 + 1.0, x0 + 3.85, x1 - 1.0]:
		tube("metal", PackedVector3Array([Vector3(lx, 3.0, z + 0.55), Vector3(lx, 2.75, z + 0.55)]), 0.006, 4)
		_lantern(Vector3(lx, 2.55, z + 0.55))
	# 戏台：一层里头抬高一截、红幕
	var st0 := 32.5
	bx("wood_light", st0, st0 + 1.6, 0.0, 0.32, z - 3.6, z - 0.4)
	bx("lantern", st0 + 0.05, st0 + 1.55, 0.32, 2.6, z - 3.7, z - 3.62)
	for cx in [st0 + 0.05, st0 + 1.5]:
		bx("lantern", cx, cx + 0.06, 0.32, 2.6, z - 3.6, z - 0.6)
	# 幕前：说大鼓书的一面鼓、一把三弦；幕顶一条流苏
	prop("drum_set", Vector3(st0 + 0.62, 0.32, z - 1.6), 0.0, 1.05)
	for k in 9:
		bx("bulb_tea" if k % 2 else "sign_red", st0 + 0.05 + k * 0.166, st0 + 0.2 + k * 0.166, 2.36 - 0.05 * (k % 2), 2.6, z - 0.62, z - 0.6)
	# 里头：墙裙往上刷白，茶叶柜，字画，格窗透进来的光，再摆两张方桌
	bx("tea_wall", x0 + 0.3, x1 - 0.3, 0.95, 2.75, z - 4.0, z - 3.97)
	prop("tea_cabinet", Vector3(36.55, 0.0, z - 3.7), 0.0, 1.05)
	for w: Array in [[31.15, 0.62], [34.45, 0.5], [35.1, 0.36]]:
		var wx := float(w[0])
		var ww := float(w[1])
		bx("wood_red", wx - 0.03, wx + ww + 0.03, 2.42, 2.46, z - 3.97, z - 3.92)
		bx("paper", wx, wx + ww, 1.15, 2.42, z - 3.97, z - 3.95, Color("#f3ead4"))
		bx("wood_red", wx - 0.03, wx + ww + 0.03, 1.11, 1.15, z - 3.97, z - 3.92)
	_label("清\n茶", Vector3(35.28, 1.85, z - 3.94), 0.0075, Color("#2b2a33"))
	_label("说\n书", Vector3(31.46, 1.85, z - 3.94), 0.0085, Color("#2b2a33"))
	for m: Array in [[34.56, 1.3, 0.2, 0.34], [34.7, 1.3, 0.2, 0.52], [34.84, 1.3, 0.12, 0.26]]:  # 一轴水墨山
		cyl("ink_wash", Vector3(float(m[0]), float(m[1]), z - 3.945), float(m[2]) * 0.5, 0.012, float(m[3]), 3)
	for tx: float in [34.75, 37.35]:
		bx("wood", tx - 0.45, tx + 0.45, 0.72, 0.77, z - 2.5, z - 1.8)
		for lx: float in [tx - 0.4, tx + 0.4]:
			bx("wood", lx - 0.03, lx + 0.03, 0.0, 0.72, z - 1.88, z - 1.82)
		bx("wood", tx - 0.55, tx + 0.55, 0.42, 0.46, z - 1.6, z - 1.4)
		for lx: float in [tx - 0.45, tx + 0.45]:
			bx("wood", lx - 0.025, lx + 0.025, 0.0, 0.42, z - 1.53, z - 1.47)
		for k in 3:
			cyl("metal_white", Vector3(tx - 0.25 + k * 0.25, 0.77, z - 2.1), 0.045, 0.06, 0.06, 10)
	# 茶座：方桌、长凳、盖碗
	for tx in [35.8, 37.55]:
		bx("wood", tx - 0.42, tx + 0.42, 0.74, 0.79, -1.1, -0.45)
		for lx in [tx - 0.38, tx + 0.38]:
			for lz in [-1.06, -0.49]:
				bx("wood", lx - 0.03, lx + 0.03, 0.0, 0.74, lz - 0.03, lz + 0.03)
		bx("wood", tx - 0.5, tx + 0.5, 0.42, 0.46, -1.4, -1.2)
		for k in 2:
			cyl("metal_white", Vector3(tx - 0.15 + k * 0.3, 0.79, -0.75), 0.05, 0.065, 0.06, 10)
	# 公交站（坐车去医院）
	cyl("metal", Vector3(31.5, 0, -1.02), 0.04, 0.04, 2.5, 8)
	bx("metal_white", 31.08, 31.92, 1.92, 2.48, -1.06, -0.98)
	_label("公交\n医院方向", Vector3(31.5, 2.2, -0.975), 0.0041, Color("#b53a30"))
	_shop_light(Vector3(x0 + 2.0, 2.3, z - 1.5), 1.0)
	_shop_light(Vector3(x1 - 2.0, 2.3, z - 1.5), 0.9)
	tube_lamp(Color("#ff5c9a"))


## 街尾：护栏、台阶下去是海河边，几棵柳树
func _street_end(x0: float, x1: float) -> void:
	bx("concrete", x0, x1, -0.2, 0.0, -20.0, FZ - 0.4)
	bx("stone", x0 + 0.6, x1, 0.0, 0.5, -4.2, -4.0)
	for k in 12:
		var px := x0 + 0.8 + k * 0.85
		cyl("metal", Vector3(px, 0.5, -4.1), 0.025, 0.025, 0.65, 6)
	tube("metal", PackedVector3Array([Vector3(x0 + 0.8, 1.15, -4.1), Vector3(x1, 1.15, -4.1)]), 0.025, 6)
	bx("water", x0 - 2.0, x1 + 10.0, -1.5, -1.4, -60.0, -4.3)
	for k in 3:
		_tree(Vector3(x0 + 1.2 + k * 2.8, 0, -3.2), 1.0, "willow")
	bx("sign_green", 39.0, 39.8, 2.2, 2.5, -0.2, -0.16)
	cyl("metal", Vector3(39.4, 0, -0.18), 0.035, 0.035, 2.2, 8)
	_label("海河 →", Vector3(39.4, 2.35, -0.155), 0.0055, Color("#f4eee1"))


## 电线杆 + 垂着的电线、路灯
func _poles() -> void:
	# 电线杆退到玩家身后，不遮挡过路人和交互提示。
	var pole_z := -0.4
	var xs := [-3.0, 8.38, 23.05, 33.2, 45.0]
	for px in xs:
		cyl("concrete", Vector3(px, 0, pole_z), 0.11, 0.075, 7.6, 10)
		for y in [0.16, 0.44, 1.81, 3.53]:
			cyl("metal", Vector3(px, y, pole_z), 0.116, 0.116, 0.038, 10)
		bx("paper", px - 0.065, px + 0.065, 1.27, 1.45, pole_z + 0.096, pole_z + 0.11)
		for y in [1.31, 1.34, 1.37, 1.41]:
			bx("sign_ink", px - 0.051, px + 0.051, y, y + 0.012, pole_z + 0.11, pole_z + 0.12)
		bx("metal", px - 0.75, px + 0.75, 7.0, 7.08, pole_z - 0.04, pole_z + 0.04)
		for k in 3:
			cyl("metal_white", Vector3(px - 0.6 + k * 0.6, 7.08, pole_z), 0.03, 0.03, 0.08, 6)
		bx("metal", px - 0.2, px + 0.2, 5.6, 6.0, pole_z - 0.15, pole_z + 0.14)
	for i in xs.size() - 1:
		for k in 3:
			var a := Vector3(float(xs[i]) - 0.6 + k * 0.6, 7.15, pole_z)
			var b := Vector3(float(xs[i + 1]) - 0.6 + k * 0.6, 7.15, pole_z)
			_wire(a, b, 0.55 + k * 0.08)
		_wire(Vector3(float(xs[i]), 5.8, pole_z), Vector3(float(xs[i + 1]), 5.8, pole_z), 0.4)
	# 从杆子上往楼里拉的入户线
	_wire(Vector3(8.38, 5.8, pole_z), Vector3(9.9, 3.9, FZ - 1.4), 0.15)
	_wire(Vector3(23.05, 5.8, pole_z), Vector3(19.9, 5.4, FZ), 0.25)
	# 路灯：弯臂伸到人行道上头
	for lx in [2.06, 14.58, 28.2, 37.0]:
		_street_lamp(Vector3(lx, 0, pole_z))


# 年代、季节
# ======================================================================

## 年代上的小东西：防盗窗（少年起家家装）、空调外机（青年起）。各自一批，整批开关
func _era_bits() -> void:
	var z := FZ
	_begin()
	tv_tower(Vector3(27.0, 0, -92.0), 33.0)   # 1991 年才有：小时候天上是空的
	var tower := Node3D.new()
	add_child(tower)
	_commit(tower, false)
	_era_nodes.append([tower, 1, 4])
	_begin()
	for wx in [15.89, 17.74]:
		var y := FLOOR_H + 0.9
		var w := 1.25
		var d := 0.42
		for k in 7:
			bx("metal", wx - 0.07 + k * (w / 6.0), wx - 0.05 + k * (w / 6.0), y - 0.05, y + 1.5, z + d - 0.02, z + d)
		for gy in [y - 0.05, y + 0.7, y + 1.5]:
			bx("metal", wx - 0.07, wx + w - 0.05, gy, gy + 0.025, z, z + d)
		bx("metal", wx - 0.07, wx + w - 0.05, y + 1.5, y + 1.53, z, z + d)
	var cages := Node3D.new()
	add_child(cages)
	_commit(cages)
	_era_nodes.append([cages, 1, 4])
	_begin()
	for p in [[19.1, FLOOR_H + 0.45], [17.0, FLOOR_H + 0.1], [16.9, FLOOR_H * 2.0 + 0.4]]:
		var ax: float = p[0]
		var ay: float = p[1]
		prop("aircon_out", Vector3(ax + 0.4, ay, z + 0.02))
	var acs := Node3D.new()
	add_child(acs)
	_commit(acs)
	_era_nodes.append([acs, 2, 4])


## 青年那几年的夜里，街上亮起霓虹（《压马路》）：小卖部的牌子描一圈桃红、房顶立着「冷饮」、修车铺一圈青、茶社檐下两道
func _neon_signs() -> void:
	var pink := Color("#ff4f94")
	var cyan := Color("#2fd8d8")
	var amber := Color("#ffb03c")
	var z := FZ + 0.12
	tube_light(PackedVector3Array([Vector3(8.8, 2.58, z), Vector3(12.7, 2.58, z), Vector3(12.7, 3.09, z), Vector3(8.8, 3.09, z), Vector3(8.8, 2.58, z)]), pink)
	tube_glow(Vector3(10.75, 2.85, z + 0.1), 2.6, pink, 0.55)
	# 房顶上的灯箱架子，字立着
	for x: float in [9.75, 11.25]:
		tube_light(PackedVector3Array([Vector3(x, 3.75, FZ - 0.9), Vector3(x, 5.15, FZ - 0.9)]), cyan)
	for y: float in [4.02, 5.12]:
		tube_light(PackedVector3Array([Vector3(9.4, y, FZ - 0.9), Vector3(11.6, y, FZ - 0.9)]), cyan)
	tube_text("冷 饮", Vector3(10.5, 4.57, FZ - 0.86), 0.019, pink)
	tube_glow(Vector3(10.5, 4.57, FZ - 0.8), 2.0, cyan, 0.6)
	var s := FZ + 0.72
	tube_light(PackedVector3Array([Vector3(26.74, 2.56, s), Vector3(28.56, 2.56, s), Vector3(28.56, 3.09, s), Vector3(26.74, 3.09, s), Vector3(26.74, 2.56, s)]), cyan)
	tube_glow(Vector3(27.65, 2.83, s + 0.05), 1.7, cyan, 0.6)
	tube_light(PackedVector3Array([Vector3(30.5, 2.96, FZ + 0.98), Vector3(38.3, 2.96, FZ + 0.98)]), pink)
	tube_light(PackedVector3Array([Vector3(30.5, 6.02, FZ + 0.98), Vector3(38.3, 6.02, FZ + 0.98)]), amber)
	tube_glow(Vector3(34.4, 3.1, FZ + 1.0), 3.4, pink, 0.5)
	# 拱门上沿一道细的
	var arc := PackedVector3Array()
	for i in 13:
		var a := PI * float(i) / 12.0
		arc.append(Vector3(_gate.x - cos(a) * _gate.z, _gate.y + sin(a) * _gate.z, FZ + 0.2))
	tube_light(arc, amber, 0.7)


func set_look(p_look: String) -> void:
	super.set_look(p_look)
	var i := maxi(0, LOOKS.find(look))
	if _labels.has("shop"):
		(_labels.shop as Label3D).text = "便利店" if i >= 3 else "小卖部"  # 和内容、2D 一致：一直是小卖部，到中年才换便利店


func set_season(season: String) -> void:
	super.set_season(season)
	for s: Array in _season_nodes:
		(s[0] as Node3D).visible = (s[1] as Array).has(season)


# ======================================================================
# 四季街景奇观（Spec 4）：全部按季节整批显隐，不新增 OmniLight3D
# ======================================================================

func _oval(key: String, c: Vector3, r: Vector3, color := Color.WHITE, seg := 10, rings := 6) -> void:
	var st := _tool(key)
	for j: int in rings:
		var t0 := PI * float(j) / float(rings)
		var t1 := PI * float(j + 1) / float(rings)
		for i: int in seg:
			var p0 := TAU * float(i) / float(seg)
			var p1 := TAU * float(i + 1) / float(seg)
			var q: Array[Vector3] = [
				Vector3(sin(t0) * cos(p0), cos(t0), sin(t0) * sin(p0)),
				Vector3(sin(t0) * cos(p1), cos(t0), sin(t0) * sin(p1)),
				Vector3(sin(t1) * cos(p1), cos(t1), sin(t1) * sin(p1)),
				Vector3(sin(t1) * cos(p0), cos(t1), sin(t1) * sin(p0)),
			]
			for idx: int in [0, 1, 2, 0, 2, 3]:
				var u: Vector3 = q[idx]
				st.set_color(color)
				st.set_normal(Vector3(u.x / maxf(r.x, 0.001), u.y / maxf(r.y, 0.001), u.z / maxf(r.z, 0.001)).normalized())
				st.set_uv(Vector2.ZERO)
				st.add_vertex(c + u * r)


func _seasonal() -> void:
	# 春天：修车铺旁斜靠的彩色菱形风筝 + 街角与茶社门口几盆嫩绿粉花盆栽
	var sp := Node3D.new()
	sp.name = "season_spring"
	add_child(sp)
	_begin()
	var flower_pots: Array[Vector3] = [
		Vector3(1.86, 0.0, -0.82),
		Vector3(2.18, 0.0, -0.94),
		Vector3(31.02, 0.0, -0.72),
		Vector3(37.90, 0.0, -0.34),
	]
	for p: Vector3 in flower_pots:
		_draw_flower_pot(p)
	_commit(sp, true)
	var kn := Node3D.new()
	kn.position = Vector3(26.08, 0.0, -0.64)
	kn.rotation = Vector3(-0.08, 0.22, -0.22)
	sp.add_child(kn)
	_begin()
	_draw_spring_kite()
	_commit(kn, false)
	_season_nodes.append([sp, ["spring"]])
	# 夏天：3 号楼门口白漆冰棍箱车（覆白棉被、小红牌）+ 槐树荫下两把竹躺椅
	var su := Node3D.new()
	su.name = "season_summer"
	add_child(su)
	var cart := Node3D.new()
	cart.position = Vector3(17.86, 0.0, -0.62)
	cart.rotation = Vector3(0.0, 0.08, 0.0)
	su.add_child(cart)
	_begin()
	_draw_popsicle_cart()
	_commit(cart, true)
	var ice_lbl := _label("冰棍", Vector3(0.0, 0.71, 0.242), 0.0028, Color("#f8f1e2"))
	ice_lbl.reparent(cart, false)
	# 躺椅摆在人后头、棋摊两边：不挡下棋的人
	var chair_specs: Array = [
		[Vector3(18.72, 0.0, -0.42), -0.2],
		[Vector3(22.5, 0.0, -0.6), -0.4],
	]
	for cs: Array in chair_specs:
		var ch := Node3D.new()
		ch.position = cs[0]
		ch.rotation = Vector3(0.0, float(cs[1]), 0.0)
		su.add_child(ch)
		_begin()
		_draw_bamboo_lounger()
		_commit(ch, true)
	_season_nodes.append([su, ["summer"]])
	# 秋天：3 号楼门口停一辆堆满冬储大白菜的木板车
	var au := Node3D.new()
	au.name = "season_autumn"
	add_child(au)
	var bc_nd := Node3D.new()
	bc_nd.position = Vector3(18.35, 0.0, -0.62)
	bc_nd.rotation = Vector3(0.0, -0.10, 0.0)
	au.add_child(bc_nd)
	_begin()
	_draw_cabbage_cart()
	_commit(bc_nd, true)
	_begin()
	for k: int in 14:
		var lx: float = 17.55 + _rng.randf() * 1.95
		var lz: float = 0.28 + _rng.randf() * 0.85
		bc("goods", Vector3(lx, 0.008 + float(k % 3) * 0.002, lz), Vector3(0.07 + _rng.randf() * 0.04, 0.006, 0.045 + _rng.randf() * 0.025), _rng.randf() * TAU, 0.0, Color("#d4a43f").lerp(Color("#b8752c"), _rng.randf()))
	_commit(au, false)
	_season_nodes.append([au, ["autumn"]])
	# 冬天：3 号楼单元门两侧与茶社檐下的过年红灯笼（自发光 lantern 材质，不新增 OmniLight3D）
	var wt := Node3D.new()
	wt.name = "season_winter"
	add_child(wt)
	_begin()
	for lx: float in [16.36, 17.64]:
		_add_season_lantern(Vector3(lx, 2.18, -0.56), 2.46)
	for lx2: float in [33.02, 35.82]:
		_add_season_lantern(Vector3(lx2, 2.55, FZ + 0.55), 3.00)
	for lx3: float in [31.18, 37.62]:
		_add_season_lantern(Vector3(lx3, 5.62, -0.44), 6.02)
	_commit(wt, false)
	_season_nodes.append([wt, ["winter"]])


func _draw_spring_kite() -> void:
	var c := Vector3(0.0, 0.62, 0.0)
	var rot := Transform3D(Basis(Vector3.BACK, PI / 4.0), c)
	Kit.box_into(_tool("goods"), Vector3(0.56, 0.56, 0.016), rot, Color("#d64b3e"))
	Kit.box_into(_tool("goods"), Vector3(0.36, 0.36, 0.020), rot, Color("#f2ebd8"))
	Kit.box_into(_tool("goods"), Vector3(0.18, 0.18, 0.024), rot, Color("#4b9aa6"))
	# 十字竹骨（下端落地，斜靠修车铺砖柱）
	bx("bamboo", -0.01, 0.01, 0.0, 1.06, -0.008, 0.016)
	bx("bamboo", -0.42, 0.42, 0.61, 0.63, -0.008, 0.016)
	# 垂下来的彩布尾巴
	var tail := PackedVector3Array()
	for i: int in 7:
		tail.append(Vector3(sin(float(i) * 0.8) * 0.05, 0.22 - float(i) * 0.08, 0.02))
	Kit.tube_into(_tool("goods"), tail, 0.012, 4, -1.0, Color("#e4b448"))


func _draw_flower_pot(at: Vector3) -> void:
	cyl("wood_red", at, 0.10, 0.135, 0.22, 10)
	cyl("goods", at + Vector3(0.0, 0.22, 0.0), 0.138, 0.138, 0.025, 10, Color("#8a3d32"))
	_oval("goods", at + Vector3(0.0, 0.34, 0.0), Vector3(0.18, 0.14, 0.16), Color("#5d8c46"), 10, 5)
	for k: int in 5:
		var a := TAU * float(k) / 5.0 + 0.2
		var off := Vector3(cos(a) * 0.10, 0.40 + (0.04 if k % 2 == 0 else 0.0), sin(a) * 0.09)
		_oval("goods", at + off, Vector3(0.055, 0.045, 0.055), Color("#ee98aa") if k % 2 == 0 else Color("#f4bac6"), 8, 4)


func _draw_popsicle_cart() -> void:
	# 车轮（沿车身两侧 XY 面朝外，侧看圆润清楚）+ 前支撑木腿
	for sz: float in [-0.25, 0.25]:
		_ring_b("rubber", Vector3(-0.08, 0.24, sz), 0.24, 0.022, Basis())
		_ring_b("metal", Vector3(-0.08, 0.24, sz), 0.20, 0.008, Basis())
	tube("metal", PackedVector3Array([Vector3(-0.08, 0.24, -0.26), Vector3(-0.08, 0.24, 0.26)]), 0.016, 5)
	for sz2: float in [-0.18, 0.18]:
		bx("wood", 0.24, 0.28, 0.0, 0.42, sz2 - 0.02, sz2 + 0.02)
	# 白漆冰棍木箱
	bx("metal_white", -0.34, 0.34, 0.40, 0.90, -0.22, 0.22)
	bx("goods", -0.35, 0.35, 0.90, 0.95, -0.23, 0.23, Color("#f2eee4"))
	# 覆着的厚白棉被（蓬松褶感，垂在左侧不挡前脸小红牌）
	_oval("goods", Vector3(-0.04, 1.00, 0.0), Vector3(0.36, 0.095, 0.24), Color("#ebe4d5"), 12, 6)
	bx("goods", -0.39, -0.22, 0.72, 1.00, -0.23, 0.24, Color("#e4dccb"))
	# 小红木牌（「冰棍」字贴在前脸）
	bx("sign_red", -0.18, 0.18, 0.62, 0.80, 0.218, 0.238)
	# 推车扶手
	for sz3: float in [-0.18, 0.18]:
		tube("metal", PackedVector3Array([Vector3(0.34, 0.72, sz3), Vector3(0.56, 0.88, sz3)]), 0.014, 5)
	tube("wood_light", PackedVector3Array([Vector3(0.56, 0.88, -0.20), Vector3(0.56, 0.88, 0.20)]), 0.018, 5)


func _draw_bamboo_lounger() -> void:
	# 交叉竹腿 + 扶手 + 微斜竹编座面与靠背
	for sz: float in [-0.26, 0.26]:
		tube("bamboo", PackedVector3Array([Vector3(-0.34, 0.0, sz), Vector3(0.28, 0.46, sz)]), 0.018, 5)
		tube("bamboo", PackedVector3Array([Vector3(0.32, 0.0, sz), Vector3(-0.24, 0.50, sz)]), 0.018, 5)
		tube("bamboo", PackedVector3Array([Vector3(-0.28, 0.52, sz), Vector3(0.26, 0.50, sz)]), 0.016, 5)
	Kit.box_into(_tool("goods"), Vector3(0.62, 0.03, 0.48), Transform3D(Basis(Vector3.BACK, -0.10), Vector3(0.05, 0.36, 0.0)), Color("#cfb072"))
	Kit.box_into(_tool("goods"), Vector3(0.56, 0.03, 0.48), Transform3D(Basis(Vector3.BACK, -0.9), Vector3(-0.30, 0.62, 0.0)), Color("#c5a464"))
	for k: int in 4:
		var ry: float = 0.46 + float(k) * 0.11
		var rx: float = -0.18 - float(k) * 0.08
		bx("bamboo", rx - 0.015, rx + 0.015, ry, ry + 0.02, -0.25, 0.25)


func _draw_cabbage_cart() -> void:
	# 两个大木铁车轮、车轴、前撑腿、拉车辕
	for sz: float in [-0.42, 0.42]:
		_ring_b("rubber", Vector3(0.0, 0.32, sz), 0.32, 0.028, Basis())
		_ring_b("wood", Vector3(0.0, 0.32, sz), 0.27, 0.018, Basis())
		for sp_i: int in 6:
			var a := TAU * float(sp_i) / 6.0
			tube("wood", PackedVector3Array([Vector3(0.0, 0.32, sz), Vector3(cos(a) * 0.27, 0.32 + sin(a) * 0.27, sz)]), 0.010, 4)
	tube("metal", PackedVector3Array([Vector3(0.0, 0.32, -0.44), Vector3(0.0, 0.32, 0.44)]), 0.022, 6)
	# 木板车厢
	bx("wood", -0.64, 0.64, 0.40, 0.45, -0.38, 0.38)
	for sz2: float in [-0.36, 0.36]:
		bx("wood_light", -0.64, 0.64, 0.45, 0.62, sz2 - 0.02, sz2 + 0.02)
	bx("wood_light", -0.64, -0.60, 0.45, 0.62, -0.38, 0.38)
	for sz3: float in [-0.34, 0.34]:
		tube("wood", PackedVector3Array([Vector3(0.64, 0.43, sz3), Vector3(1.18, 0.56, sz3)]), 0.024, 5)
		bx("wood", 0.56, 0.61, 0.0, 0.42, sz3 - 0.02, sz3 + 0.02)
	# 堆成小山的冬储大白菜（白帮 + 嫩绿菜叶）
	var rows: Array = [
		[0.54, 4, 3, 0.36],
		[0.72, 3, 2, 0.28],
		[0.88, 2, 1, 0.18],
	]
	for rw: Array in rows:
		var ry: float = float(rw[0])
		var nx: int = int(rw[1])
		var nz: int = int(rw[2])
		var xspan: float = float(rw[3])
		for ix: int in nx:
			for iz: int in nz:
				var cx: float = -xspan + (float(ix) / maxf(1.0, float(nx - 1)) * xspan * 2.0 if nx > 1 else 0.0)
				var cz: float = -0.18 + (float(iz) / maxf(1.0, float(nz - 1)) * 0.36 if nz > 1 else 0.0)
				var col := Color("#b8cf88").lerp(Color("#94b562"), float((ix + iz) % 3) * 0.35)
				_oval("goods", Vector3(cx, ry, cz), Vector3(0.145, 0.105, 0.115), col, 9, 5)
				_oval("goods", Vector3(cx - 0.09, ry - 0.01, cz), Vector3(0.085, 0.075, 0.085), Color("#e5ecd0"), 8, 4)


func _add_season_lantern(at: Vector3, top_y: float) -> void:
	tube("metal", PackedVector3Array([Vector3(at.x, top_y, at.z), Vector3(at.x, at.y + 0.18, at.z)]), 0.008, 4)
	_oval("lantern", at, Vector3(0.15, 0.18, 0.15), Color.WHITE, 12, 8)
	bx("sign_ink", at.x - 0.075, at.x + 0.075, at.y + 0.16, at.y + 0.20, at.z - 0.075, at.z + 0.075)
	bx("sign_ink", at.x - 0.075, at.x + 0.075, at.y - 0.20, at.y - 0.16, at.z - 0.075, at.z + 0.075)
	cyl("goods", Vector3(at.x, at.y - 0.34, at.z), 0.02, 0.009, 0.15, 6, Color("#b82b24"))
