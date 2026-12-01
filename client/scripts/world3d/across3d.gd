extends "res://scripts/world3d/set3d.gd"
## 河对岸（content/maps/across.yaml，宽 56 米）的实时 3D。过了铁桥是另一副样子：楼高、路宽、车多，街面干净，也冷一点。
## 从左到右：桥头车站（铁桥的桁架、公交站棚）、老厂（换三回脸：红砖厂房 + 高烟囱 + 职工浴池 → 蓝铁皮围着的工地、
## 塔吊、浇了一半的楼 → 新楼小区的大门、门卫亭、后头一排高层）、少年宫（带廊子的老楼、一排琴房的窗、游泳馆）、
## 市重点（大门、门卫室、伸缩门、校名牌）、商场（橱窗、玻璃门、里头的滚梯；店招跟着年代换）、
## 大书店（整面落地窗、里头一排排书架）、大学（石头门柱、校名、门口一溜小吃摊）、写字楼（老的是白瓷砖外贸楼，青年起换玻璃大楼）。
## 前头是宽马路（双向四车道、中间黄线、隔离栏），后头一排排更高的楼。
## 坐标同 street3d：X = 2D 的 x / 100，地面 Y = 0，人走的线 Z = 0，店面前脸在 FZ，马路在前头。
## 年代：_era_nodes 整批开关（老厂三段、写字楼两段、商场左角的竖屏）；set_look 换店招。

const FZ := -1.6      ## 店面前脸（比河畔里的街退后一点：人行道宽）
const CURB := 1.6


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
		"pool": [0, "#6fb3c8", "#000000", Vector2.ONE, 0.1, 0.0, 0.0, 0.0, 0.0],
	}
	extra_glow = {"screen": [2.2, "#9fd3ff"]}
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
	_commit(self)
	_factory_eras(5.1, 12.4)
	_office_eras(48.1, 56.0)
	_mall_screen()
	for mi in find_children("vitrine", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	set_look(look)
	set_season(season)


# ======================================================================
# 地面：宽人行道、马路牙子、双向四车道、中间黄线和隔离栏
# ======================================================================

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
	bx("shopglass", s0 + 0.1, s1 - 0.1, 0.2, 2.5, -1.0, -0.97)
	bx("paper", s1 - 1.3, s1 - 0.2, 0.6, 2.2, -1.03, -1.0, Color("#f4e2c4"))
	bx("metal", s0 + 0.3, s1 - 1.5, 0.42, 0.46, -0.9, -0.6)
	bx("sign_green", s0 + 0.2, s0 + 1.6, 2.72, 2.98, -0.6, -0.56)
	_label("桥头站", Vector3(s0 + 0.9, 2.85, -0.555), 0.006, Color("#f4eee1"))
	cyl("metal", Vector3(4.4, 0, CURB - 0.15), 0.04, 0.04, 2.6, 8)
	bx("metal_white", 4.1, 4.7, 1.9, 2.6, CURB - 0.19, CURB - 0.11)
	_label("6路\n13路\n过河", Vector3(4.4, 2.25, CURB - 0.105), 0.0042, Color("#2c6b56"))
	_shop_light(Vector3((s0 + s1) / 2.0, 2.4, -0.5), 0.7)
	_tree(Vector3(-2.2, 0, -1.2), 0.95, "huai")


## 少年宫：一栋三层老楼，一层是带拱的廊子，二三层一排琴房的窗；右头一间游泳馆（大玻璃窗，里头一池蓝水）
func _youth_palace(x0: float, x1: float) -> void:
	var z := FZ - 1.2
	var pool0 := x1 - 2.4
	# 主楼：奶黄抹灰，二三层窗
	upper_floors("plaster_cream", x0, pool0, FLOOR_H, 2, z, z - 10.0, 1.0, 1.55, 0.55, FLOOR_H)
	# 一层：廊子（前头一排柱子，后墙开门窗）
	bx("plaster_cream", x0, pool0, 0.0, FLOOR_H, z - 3.0, z - 2.7)
	bx("plaster_cream", x0, pool0, FLOOR_H - 0.35, FLOOR_H, z - 2.7, z)
	bx("granite", x0, pool0, -0.02, 0.18, z - 2.7, z + 0.1)
	var n := 6
	for i in n + 1:
		var px := x0 + 0.2 + i * (pool0 - x0 - 0.4) / n
		bx("plaster_cream", px - 0.18, px + 0.18, 0.18, FLOOR_H - 0.35, z - 0.25, z + 0.05)
		bx("granite", px - 0.24, px + 0.24, 0.18, 0.4, z - 0.3, z + 0.1)
	_dry(Vector3(x0, -0.05, z - 2.9), Vector3(pool0, FLOOR_H - 0.36, z + 0.1))
	for i in n:
		var wx := x0 + 0.55 + i * (pool0 - x0 - 0.4) / n
		if wx + 1.2 > pool0 - 0.1:
			continue
		bx("wood_red", wx, wx + 0.55, 0.18, 2.3, z - 2.72, z - 2.68)
		window(wx + 0.65, 1.0, 0.55, 1.1, z - 2.7)
	# 长椅（等孩子下课的大人坐的）
	for bxp in [x0 + 1.2, x0 + 3.6]:
		bx("wood", bxp, bxp + 1.3, 0.62, 0.66, z - 2.55, z - 2.25)
		for lx in [bxp + 0.08, bxp + 1.22]:
			bx("metal", lx - 0.02, lx + 0.02, 0.18, 0.62, z - 2.5, z - 2.3)
	# 楼顶正中一块山花、红五星
	var mid := (x0 + pool0) / 2.0
	bx("plaster_cream", mid - 1.6, mid + 1.6, FLOOR_H * 3.0 + 0.55, FLOOR_H * 3.0 + 1.5, z - 0.3, z + 0.02)
	bx("sign_red", mid - 0.25, mid + 0.25, FLOOR_H * 3.0 + 0.8, FLOOR_H * 3.0 + 1.3, z + 0.02, z + 0.06)
	bx("sign_red", mid - 2.2, mid + 2.2, FLOOR_H - 0.3, FLOOR_H + 0.12, z + 0.06, z + 0.12)
	_label("少 年 宫", Vector3(mid, FLOOR_H - 0.09, z + 0.125), 0.0085, Color("#f3d98a"))
	# 游泳馆：矮一点，整面大玻璃，里头一池水
	bx("plaster_grey", pool0, x1, 0.0, 0.5, z, z + 0.05)
	wall("plaster_grey", pool0, x1, 0.0, 4.6, z, 0.3, [Rect2(pool0 + 0.25, 0.5, x1 - pool0 - 0.5, 3.4)])
	bx("vitrine", pool0 + 0.25, x1 - 0.25, 0.5, 3.9, z - 0.2, z - 0.19)
	_room(pool0 + 0.3, x1 - 0.3, 0.0, 4.2, z, 6.0, "tile_white", "tile_white")
	bx("pool", pool0 + 0.4, x1 - 0.4, 0.0, 0.03, z - 5.6, z - 1.0)
	bx("plaster_grey", pool0, x1, 4.6, 5.0, z - 6.2, z + 0.05)
	_label("游泳馆", Vector3((pool0 + x1) / 2.0, 4.25, z + 0.01), 0.0055, Color("#b53a30"))
	_shop_light(Vector3((pool0 + x1) / 2.0, 3.6, z - 3.0), 0.8)
	_lamp_wall(Vector3(mid, FLOOR_H - 0.45, z - 1.4))
	_tree(Vector3(x0 + 0.4, 0, -0.9), 1.05, "huai")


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
	_label("好好学习  天天向上", Vector3((x0 + x1) / 2.0, 16.0, -11.92), 0.012, Color("#f3d98a"))
	_lamp_post(Vector3(g1 + 0.18, 2.72, z - 0.15), 0.35, 0.7)
	_tree(Vector3(x1 - 1.0, 0, -3.0), 1.1, "huai")
	_tree(Vector3(x0 + 1.4, 0, -4.5), 1.0, "huai")


## 商场：四层，一层整排橱窗、中间转门；里头看得见滚梯；楼上是窗带。店招按年代换（set_look）
func _mall(x0: float, x1: float) -> void:
	var z := FZ
	var d0 := 30.0
	var d1 := 32.4
	upper_floors("tile_white", x0, x1, FLOOR_H + 0.6, 3, z, z - 14.0, 2.0, 2.4, 0.55, FLOOR_H + 0.5)
	var holes: Array = []
	var wins: Array = []
	var wx := x0 + 0.4
	while wx < x1 - 0.4:
		var ww := 2.4
		if wx + ww > d0 and wx < d1:
			wx = d1 + 0.2
			continue
		ww = minf(ww, x1 - 0.4 - wx)
		if ww > 0.8:
			wins.append(Rect2(wx, 0.45, ww, 2.6))
		wx += ww + 0.25
	holes.append_array(wins)
	holes.append(Rect2(d0, 0.0, d1 - d0, 3.0))
	wall("granite", x0, x1, 0.0, FLOOR_H + 0.6, z, 0.35, holes)
	_room(x0 + 0.35, x1 - 0.35, 0.0, FLOOR_H + 0.5, z, 6.5, "plaster", "pavers")
	# 橱窗：玻璃、里头的模特和货
	for r in wins:
		var rr: Rect2 = r
		bx("vitrine", rr.position.x, rr.end.x, rr.position.y, rr.end.y, z - 0.25, z - 0.24)
		bx("chrome", rr.position.x - 0.03, rr.end.x + 0.03, rr.position.y - 0.06, rr.position.y, z - 0.3, z + 0.02)
		bx("wood_light", rr.position.x + 0.05, rr.end.x - 0.05, 0.0, 0.45, z - 1.1, z - 0.3)
		var mx := rr.position.x + 0.5
		while mx < rr.end.x - 0.3:
			var c: Color = [Color("#c9473c"), Color("#e9e1cf"), Color("#3f5f8a"), Color("#d9a531"), Color("#6b3c5b")][_rng.randi() % 5]
			cyl("metal_white", Vector3(mx, 0.45, z - 0.7), 0.012, 0.012, 0.5, 5)
			bx("goods", mx - 0.16, mx + 0.16, 0.95, 1.6, z - 0.78, z - 0.62, c)
			bx("goods", mx - 0.1, mx + 0.1, 1.6, 1.85, z - 0.75, z - 0.65, Color("#e4c9a8"))
			mx += 0.8
	# 门：玻璃门、门头雨搭
	bx("vitrine", d0 + 0.1, d1 - 0.1, 0.0, 2.9, z - 0.3, z - 0.28)
	bx("chrome", (d0 + d1) / 2.0 - 0.02, (d0 + d1) / 2.0 + 0.02, 0.0, 2.9, z - 0.29, z - 0.26)
	bx("granite", d0 - 0.4, d1 + 0.4, 0.0, 0.12, z, z + 1.0)
	bx("metal_white", d0 - 0.8, d1 + 0.8, 3.0, 3.12, z, z + 1.6)
	# 里头：一部斜着上去的滚梯、柜台
	var es := Transform3D(Basis(Vector3.FORWARD, -0.55), Vector3(d1 + 1.6, 1.8, z - 4.0))
	Kit.box_into(_tool("chrome"), Vector3(4.2, 0.12, 1.0), es)
	Kit.box_into(_tool("metal"), Vector3(4.2, 0.05, 0.9), es.translated_local(Vector3(0, 0.08, 0)))
	for cxp in [x0 + 1.0, x0 + 3.2, x1 - 3.0]:
		bx("vitrine", cxp, cxp + 1.6, 0.0, 0.95, z - 3.0, z - 2.5)
		bx("wood_light", cxp, cxp + 1.6, 0.95, 1.0, z - 3.02, z - 2.48)
	# 大招牌：红底金字，横在一二层之间
	bx("sign_red", x0 + 1.0, x1 - 1.0, FLOOR_H + 0.62, FLOOR_H + 1.5, z + 0.02, z + 0.12)
	_labels["mall"] = _label("百 货 大 楼", Vector3((x0 + x1) / 2.0, FLOOR_H + 1.06, z + 0.125), 0.016, Color("#f3d98a"))
	# 西餐馆（右头）：小一块招牌、门口一盆树
	bx("sign_ink", x1 - 3.0, x1 - 0.6, 2.9, 3.3, z + 0.02, z + 0.08)
	_labels["west"] = _label("西餐", Vector3(x1 - 1.8, 3.1, z + 0.085), 0.0075, Color("#e7c56a"))
	cyl("plaster_grey", Vector3(x1 - 0.4, 0, -0.9), 0.3, 0.25, 0.55, 12)
	_tree(Vector3(x1 - 0.4, 0.55, -0.9), 0.45, "huai")
	# 两盏就照满（兼容渲染器一个物件最多吃八盏灯，这一段还有路灯、书店、小吃摊）
	_shop_light(Vector3(x0 + 2.6, 2.6, z - 2.5), 1.15)
	_shop_light(Vector3(x1 - 3.4, 2.6, z - 2.5), 1.15)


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
	# 门口的小吃摊：两三辆三轮车、带个灯泡
	var stalls := [[x0 + 0.8, "煎饼"], [x0 + 2.6, "烤串"], [x1 - 1.4, "冰糖葫芦"]]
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
		if st[1] == "烤串":  # 中间这辆借两边的光，只挂个灯泡（灯数省一盏）
			cyl("metal", Vector3(sx + 0.45, 1.0, -0.7), 0.025, 0.02, 0.85, 6)
			bx("lamp", sx + 0.37, sx + 0.53, 1.73, 1.85, -0.78, -0.62)
		else:
			_lamp_post(Vector3(sx + 0.45, 1.0, -0.7), 0.85, 0.55)


## 电线杆没有了，换成高杆路灯（过了桥，街上干净）；行道树
func _poles() -> void:
	for lx in [-4.0, 11.0, 20.0, 28.0, 37.6, 48.5]:  # 躲开站人的地方（澡堂 8、商场门口、大学门口 44.5）
		var at := Vector3(lx, 0, CURB - 0.25)
		cyl("metal", at, 0.09, 0.06, 6.2, 8)
		var top := at + Vector3(0, 6.2, 0)
		tube("metal", PackedVector3Array([top, top + Vector3(0, 0.2, 0.4), top + Vector3(0, 0.25, 1.6)]), 0.035, 6)
		var head := top + Vector3(0, 0.15, 1.7)
		bx("metal", head.x - 0.22, head.x + 0.22, head.y, head.y + 0.1, head.z - 0.32, head.z + 0.32)
		bx("lamp", head.x - 0.18, head.x + 0.18, head.y - 0.03, head.y, head.z - 0.28, head.z + 0.28)
		_add_lamp(head + Vector3(0, -0.4, -0.6), Color(1.0, 0.86, 0.66), 11.0, 1.8)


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
	bx("lantern", b0 + 0.9, b0 + 1.8, 0.0, 2.1, z, z + 0.04, Color("#ffffff"))
	bx("paper", b0 + 0.9, b0 + 1.8, 0.0, 2.1, z + 0.01, z + 0.03, Color("#e6e0cf"))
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
	_room(x0 + 0.1, x1 - 0.1, 0.0, 3.9, z - 0.86, 8.0, "plaster_cream", "tile_white")
	bx("granite", x0, x1, 0.0, 4.2, z - 14.0, z - 8.96)
	bx("wood", x0 + 4.6, x0 + 7.0, 0.0, 1.1, z - 6.5, z - 5.8)
	bx("chrome", x0 + 4.6, x0 + 7.0, 1.1, 1.14, z - 6.55, z - 5.75)
	bx("granite", x0 + 1.6, x0 + 6.4, 3.8, 4.2, z - 0.6, z + 1.8)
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
	# 招牌立在雨搭前沿上（画面上沿大约五米，再高就拍不到了）
	bx("sign_ink", x0 + 1.8, x0 + 6.2, 4.2, 4.65, z + 1.7, z + 1.8)
	_label_in(glass, "国际金融中心", Vector3(x0 + 4.0, 4.425, z + 1.805), 0.0072, Color("#e7c56a"))
	_commit(glass)
	# 大堂里一盏（够照满八米深的厅；兼容渲染器一个物件最多吃八盏灯，这一段路灯、小推车已经占了几盏）
	_add_lamp(Vector3((x0 + x1) / 2.0, 3.0, z - 3.6), Color(1.0, 0.86, 0.66), 8.0, 2.8, 0.45)
	(lamps[-1][0] as Node3D).reparent(glass, false)
	_era_nodes.append([glass, 2, 4])
	# 夜里写字楼的窗多亮一些
	(_mat("curtain") as ShaderMaterial).set_shader_parameter("lit_chance", 0.42)


## 商场左角的竖屏：青年起挂上（夜里发蓝光）
func _mall_screen() -> void:
	var n := Node3D.new()
	add_child(n)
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


## 橱窗玻璃：透明（看得见里头的模特、书架；夜里店里的灯透出来），不投影
func _mat(key: String) -> Material:
	if key == "vitrine" and not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.albedo_color = Color(0.78, 0.87, 0.92, 0.2)
		m.roughness = 0.04
		m.metallic_specular = 0.9
		_mats[key] = m
	return super._mat(key)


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
