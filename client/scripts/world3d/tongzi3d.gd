extends "res://scripts/world3d/place3d.gd"
## 筒子楼（content/maps/tongzi.yaml，宽 34 米）：清贫的那一档。一条楼道串着十几户，一家一间。
##   0..8.4 青家（一间十二平：上下铺、折叠桌、绿墙裙）、8.4..25.6 楼道（家家门口一只炉子，当中是水房和楼梯口）、25.6..34 梅家（翻过来）。

const Glow := preload("res://scripts/world3d/glow3d.gd")
const W := 34.0
const ROOM := 8.4
const ZB := -2.5
const ZF := 1.0
const CEIL := 3.05
const DADO := Color("#5f8a72")
const WALL := Color("#ddd6bf")
const CEMENT := Color("#9a968c")
const HALL_B := -2.9    ## 楼道的里墙


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 318
	look = p_look
	_base_mats()
	extra_mats.merge({
		"lime": [6, "#ddd6bf", "#000000", Vector2.ONE, 0.92, 0.4, 0.55, 0.06, 0.0],
		"cement": [6, "#a19c90", "#000000", Vector2.ONE, 0.7, 0.5, 0.5, 0.1, 0.0],
		"redfloor": [6, "#8c4a3c", "#000000", Vector2.ONE, 0.55, 0.3, 0.4, 0.08, 0.0],
		"slabedge": [6, "#8b877d", "#000000", Vector2.ONE, 0.9, 0.8, 0.6, 0.08, 0.0],
	})
	open_dry.append(_dry_lo.size())
	_dry(Vector3(0.0, -0.05, -7.6), Vector3(W, CEIL + 0.1, ZF + 0.2))
	_begin()
	_corridor()
	part("corridor")
	_begin()
	_washroom()
	part("washroom")
	_begin()
	_stoves()
	part("stoves")
	_begin()
	_far()
	part("far", false)
	for role in ["qing", "mei"]:
		_home(role)
	_hangings()
	_lights()
	set_look(look)
	set_season(season)


# ---------------------------------------------------------------- 屋里

func _home(role: String) -> void:
	var root := Node3D.new()
	root.name = "home_" + role
	add_child(root)
	if role == "mei":
		root.position.x = W
		root.scale.x = -1.0
	var acc := Color("#4f8f80") if role == "qing" else Color("#b5566a")
	_begin()
	wall("lime", 0.0, ROOM, 0.0, CEIL, ZB, 0.25, [Rect2(3.1, 1.0, 1.9, 1.35)])
	bx(ns("lime"), 0.0, 0.02, 0.0, CEIL, ZB, ZF)
	bx(ns("slabedge"), -0.25, 0.0, -0.1, CEIL + 0.5, ZB - 0.2, ZF)
	bx("redfloor", 0.0, ROOM, -0.05, 0.0, ZB, ZF)
	bx("slabedge", 0.0, ROOM, -0.32, -0.05, -2.0, ZF - 0.02)
	bx(ns("slabedge"), -0.25, ROOM + 0.2, CEIL, CEIL + 0.26, ZB, ZF)
	# 墙裙：绿的，刷到腰，边上一道细线
	b(0.0, ROOM, 0.0, 0.98, ZB, ZB + 0.015, DADO)
	b(0.0, ROOM, 0.98, 1.0, ZB, ZB + 0.02, DADO.darkened(0.35))
	b(0.02, 0.035, 0.0, 0.98, ZB, ZF, DADO)
	# 窗：两扇，漆成绿的木框；外头看得见对面那栋一样的楼
	b(3.0, 5.1, 0.93, 1.0, ZB, ZB + 0.24, CEMENT)
	for x in [3.1, 4.03, 4.96]:
		b(x, x + 0.05, 1.0, 2.35, ZB - 0.12, ZB - 0.05, DADO.darkened(0.2))
	for y in [1.0, 1.82, 2.3]:
		b(3.1, 5.0, y, y + 0.05, ZB - 0.12, ZB - 0.05, DADO.darkened(0.2))
	rod([Vector3(2.85, 2.52, ZB + 0.08), Vector3(5.25, 2.5, ZB + 0.08)], 0.01, IRON, 5)
	drape(2.9, 3.35, 0.95, 2.5, ZB + 0.08, acc.lightened(0.3), 4, 0.8, -1.0, 0.03)
	drape(4.85, 5.25, 0.95, 2.5, ZB + 0.08, acc.lightened(0.3), 4, 0.8, 1.0, 0.03)
	prop("pot_flower", Vector3(3.55, 1.0, ZB + 0.12), 0.0, 0.8)
	# 上下铺：角铁焊的，上铺堆箱子，下铺睡人，挂着一截布帘
	for x in [0.22, 2.35]:
		for z in [-2.38, -1.42]:
			b(x - 0.025, x + 0.025, 0.0, 2.2, z - 0.025, z + 0.025, Color("#5d7f8c"))
	for y in [0.42, 1.52]:
		b(0.2, 2.37, y, y + 0.05, -2.4, -1.4, Color("#5d7f8c"))
		b(0.24, 2.33, y + 0.05, y + 0.14, -2.37, -1.42, Color("#e6dcc4"))
	b(0.2, 2.37, 1.86, 1.89, -1.42, -1.39, Color("#5d7f8c"))
	for i in 8:
		b(0.7 + i * 0.205, 0.905 + i * 0.205, 0.56, 0.62, -2.35, -1.4, acc if i % 2 == 0 else Color("#efe6d2"))
		b(0.7 + i * 0.205, 0.905 + i * 0.205, 0.36, 0.62, -1.4, -1.38, acc if i % 2 == 0 else Color("#efe6d2"))
	ell(Vector3(0.46, 0.64, -1.9), Vector3(0.2, 0.08, 0.32), Color("#efe6d2"), 12, 6)
	b(0.35, 1.05, 1.66, 2.02, -2.25, -1.7, Color("#7a4a34"))
	b(1.12, 1.7, 1.66, 1.95, -2.25, -1.72, Color("#b49164"))
	b(1.75, 2.25, 1.66, 1.84, -2.2, -1.75, acc.lightened(0.2))
	for i in 5:
		b(2.4, 2.44, 0.5 + i * 0.32, 0.54 + i * 0.32, -1.72, -1.42, Color("#5d7f8c"))
	drape(0.24, 0.8, 0.6, 1.52, -1.36, Color("#d8c79a"), 5, 1.0, 0.0, 0.03)
	b(0.5, 1.1, 0.02, 0.3, -1.75, -1.45, Color("#8796a3"))
	for x in [1.55, 1.72]:
		b(x, x + 0.11, 0.0, 0.07, -1.32, -1.08, acc.darkened(0.2))
	f(0.95, 1.35, 1.0, 1.42, ZB + 0.004, Color("#efe6d2"))
	# 靠窗一张书桌：抽屉、台灯、玻璃板底下压着照片
	b(2.95, 4.35, 0.72, 0.77, -2.42, -1.78, WOOD_L)
	b(3.72, 4.3, 0.1, 0.72, -2.38, -1.84, WOOD_L.darkened(0.1))
	for k in 3:
		f(3.76, 4.26, 0.14 + k * 0.2, 0.31 + k * 0.2, -1.84, WOOD_L)
		b(3.96, 4.06, 0.22 + k * 0.2, 0.24 + k * 0.2, -1.84, -1.82, IRON)
	legs(2.97, 3.2, -2.4, -1.8, 0.72, 0.022, WOOD_L.darkened(0.15))
	bx("flat", 3.05, 3.66, 0.77, 0.776, -2.2, -1.82, Color("#b9d0cc"))
	for i in 4:
		bx("flat", 3.1 + i * 0.13, 3.2 + i * 0.13, 0.776, 0.778, -2.12, -2.0, Color("#6a6460") if i % 2 else Color("#efe6d2"))
	rod([Vector3(4.12, 0.77, -2.2), Vector3(4.12, 1.05, -2.24), Vector3(3.98, 1.13, -2.12)], 0.012, IRON, 5)
	lathe(Vector3(3.95, 1.02, -2.1), [[0.1, 0.0], [0.03, 0.1]], RED, 12)
	book_pile(Vector3(4.2, 0.77, -1.95), ["#6b7c99", "#b9824f", "#7f9470"], 0.2)
	b(3.28, 3.5, 0.778, 0.79, -1.98, -1.84, Color("#f1ead8"))
	stool(Vector3(3.42, 0.0, -1.55), 0.44, 0.15, WOOD_L)
	# 折叠圆桌：吃饭撑开，吃完靠墙；墙上奖状、挂历、一只五斗橱
	cyl("c", Vector3(5.75, 0.7, -1.5), 0.46, 0.46, 0.035, 18, Color("#d9c49a"))
	cyl("c", Vector3(5.75, 0.68, -1.5), 0.475, 0.475, 0.03, 18, TIN)
	for s in [-1.0, 1.0]:
		rod([Vector3(5.75 + s * 0.3, 0.68, -1.4), Vector3(5.75 - s * 0.3, 0.0, -1.4)], 0.016, TIN, 5)
		rod([Vector3(5.75 + s * 0.3, 0.68, -1.6), Vector3(5.75 - s * 0.3, 0.0, -1.6)], 0.016, TIN, 5)
	bowl(Vector3(5.58, 0.735, -1.35), 0.075, 0.065, Color("#efe9da"), Color("#f7f3e8"))
	bowl(Vector3(5.95, 0.735, -1.38), 0.075, 0.065, Color("#efe9da"), Color("#f7f3e8"))
	bowl(Vector3(5.75, 0.735, -1.6), 0.13, 0.05, Color("#8fa6b8"), Color("#c98a4a"))
	bowl(Vector3(5.5, 0.735, -1.65), 0.1, 0.045, Color("#efe9da"), Color("#6f9a4e"))
	stool(Vector3(5.12, 0.0, -1.5), 0.42, 0.14, Color("#5d7f8c"))
	stool(Vector3(6.38, 0.0, -1.5), 0.42, 0.14, Color("#5d7f8c"))
	b(5.25, 6.15, 0.0, 0.92, ZB, ZB + 0.44, Color("#8a5f3e"))
	for i in 2:
		for k in 3:
			f(5.3 + i * 0.42, 5.68 + i * 0.42, 0.08 + k * 0.28, 0.32 + k * 0.28, ZB + 0.44, Color("#9b6f4a"))
			b(5.45 + i * 0.42, 5.53 + i * 0.42, 0.19 + k * 0.28, 0.21 + k * 0.28, ZB + 0.44, ZB + 0.46, BRASS)
	drape(5.22, 6.18, 0.74, 0.94, ZB + 0.45, Color("#efe6d2"), 9, 1.0, 0.0, 0.01)
	thermos(Vector3(5.4, 0.92, ZB + 0.2), acc)
	prism(arc(5.85, 1.1, 0.13, 0.13, 14, 0.0, TAU - 0.45), ZB + 0.14, ZB + 0.2, RED)
	prism(arc(5.85, 1.1, 0.1, 0.1, 14, 0.0, TAU - 0.45), ZB + 0.2, ZB + 0.206, Color("#f7f1e2"), Transform3D.IDENTITY, "flat")
	for i in 5:
		var ax := 5.3 + (i % 3) * 0.44
		var ay := 1.42 + (i / 3) * 0.36
		f(ax, ax + 0.4, ay, ay + 0.29, ZB + 0.006, Color("#d9493c"))
		f(ax + 0.025, ax + 0.375, ay + 0.025, ay + 0.265, ZB + 0.011, Color("#f6ecd0"))
		f(ax + 0.1, ax + 0.3, ay + 0.17, ay + 0.2, ZB + 0.016, Color("#d9493c"))
		f(ax + 0.06, ax + 0.34, ay + 0.08, ay + 0.09, ZB + 0.016, Color("#7a7064"))
	# 大衣柜带穿衣镜，柜顶上摞着箱子
	b(6.45, 7.4, 0.0, 1.95, ZB, ZB + 0.55, Color("#7c5236"))
	f(6.49, 6.92, 0.1, 1.88, ZB + 0.55, Color("#8f6243"))
	f(6.95, 7.36, 0.1, 1.88, ZB + 0.55, Color("#a9bfc2"))
	r(Vector3(7.14, 1.2, ZB + 0.56), Vector3(0.05, 0.7, 0.003), 0.0, 0.0, -0.35, Color("#d9e6e6"), "flat")
	b(6.88, 6.91, 0.95, 1.1, ZB + 0.55, ZB + 0.58, BRASS)
	b(6.5, 7.05, 1.95, 2.28, ZB + 0.05, ZB + 0.5, Color("#7a4a34"))
	b(7.08, 7.38, 1.95, 2.18, ZB + 0.08, ZB + 0.45, Color("#c9ad7c"))
	# 脸盆架：红双喜盆，毛巾，镜子
	for x in [7.6, 7.96]:
		rod([Vector3(x, 0.0, -1.95), Vector3(x, 1.35, -1.95)], 0.014, Color("#d9d5c8"), 5)
	rod([Vector3(7.6, 1.3, -1.95), Vector3(7.96, 1.3, -1.95)], 0.014, Color("#d9d5c8"), 5)
	bowl(Vector3(7.78, 0.66, -1.8), 0.2, 0.12, Color("#f2ede0"), Color("#b3cfd2"))
	bowl(Vector3(7.78, 0.22, -1.8), 0.19, 0.12, acc.lightened(0.25))
	b(7.62, 7.94, 0.9, 1.3, -1.93, -1.91, acc.lightened(0.35))
	f(7.62, 7.94, 0.95, 1.0, -1.91, Color("#efe6d2"))
	# 吊扇是没有的：一根日光灯管
	b(3.6, 5.0, CEIL - 0.16, CEIL - 0.1, -1.3, -1.2, Color("#e9e6dc"))
	bx("glow", 3.65, 4.95, CEIL - 0.2, CEIL - 0.16, -1.28, -1.22, Color("#f3f6ee"))
	# 隔墙：门开在前头，半截花布帘
	bx(ns("lime"), ROOM, ROOM + 0.2, 0.0, CEIL, ZB, -0.95)
	b(ROOM - 0.015, ROOM, 0.0, 0.98, ZB, -0.95, DADO)
	bx(ns("lime"), ROOM, ROOM + 0.2, 2.15, CEIL, -0.95, -0.7)   # 过梁只到人身后，别横在人头顶上
	b(ROOM - 0.03, ROOM + 0.23, 2.08, 2.16, -0.98, -0.68, DADO.darkened(0.2))
	b(ROOM - 0.03, ROOM + 0.23, 0.0, 2.1, -1.0, -0.92, DADO.darkened(0.2))
	part_in(root, "room")
	_begin()
	prop("tv_old", Vector3(5.62, 0.92, ZB + 0.24), 0.0, 0.62)
	item("tv", role, root)
	_begin()
	b(4.45, 4.85, 1.0, 1.2, ZB + 0.02, ZB + 0.16, Color("#8c5a3c"))
	f(4.48, 4.64, 1.03, 1.17, ZB + 0.161, Color("#d8c79a"))
	item("radio", role, root)
	_begin()
	b(1.4, 2.3, 1.32, 1.35, ZB, ZB + 0.2, WOOD)
	book_row(1.44, 2.26, 1.35, ZB + 0.03, 0.2, ["#6b7c99", "#b9824f", "#c8bda2", "#7f9470", "#a8493f"], 0.13)
	item("books", role, root)
	_begin()
	b(3.1, 3.5, 0.77, 1.1, -2.38, -2.1, Color("#cfc9bb"))
	f(3.14, 3.46, 0.82, 1.06, -2.1, Color("#2a3138"))
	item("pc", role, root)
	_begin()
	prop("fridge_old", Vector3(7.75, 0.0, -1.2), 0.0, 0.8)
	item("fridge", role, root)
	_begin()
	r(Vector3(3.3, 0.8, -1.95), Vector3(0.22, 0.05, 0.13), 0.2, 0.0, 0.0, Color("#3a3d44"))
	item("tape", role, root)
	_begin()
	b(5.95, 6.12, 0.92, 0.96, ZB + 0.24, ZB + 0.4, Color("#b8483e"))
	item("console", role, root)


# ---------------------------------------------------------------- 楼道

## 一扇门：上头带亮窗，门上贴着福字或者挂着布帘；lit 有人在家
func _door(x: float, no: String, lit: bool, curtain: Color, z := HALL_B) -> void:
	b(x - 0.5, x + 0.5, 0.0, 2.62, z, z + 0.05, DADO.darkened(0.25))
	b(x - 0.42, x + 0.42, 0.02, 2.02, z + 0.05, z + 0.08, Color("#7d9a86"))
	for y in [0.14, 1.1]:
		f(x - 0.32, x + 0.32, y, y + 0.8, z + 0.08, Color("#6c8a76"))
	bx("glow" if lit else "flat", x - 0.42, x + 0.42, 2.12, 2.54, z + 0.05, z + 0.056, Color("#f0cd8a") if lit else Color("#4a5a5e"))
	b(x - 0.015, x + 0.015, 2.12, 2.54, z + 0.056, z + 0.07, DADO.darkened(0.25))
	ell(Vector3(x + 0.33, 1.02, z + 0.1), Vector3(0.028, 0.028, 0.028), BRASS, 7, 5)
	b(x - 0.1, x + 0.1, 1.86, 1.98, z + 0.08, z + 0.09, Color("#efe6d2"))
	_label(no, Vector3(x, 1.92, z + 0.1), 0.0036, Color("#a83a38"))
	if curtain.a > 0.0:
		drape(x - 0.46, x + 0.46, 0.5, 2.0, z + 0.12, curtain, 6, 1.0, 0.0, 0.03)
		rod([Vector3(x - 0.5, 2.02, z + 0.12), Vector3(x + 0.5, 2.02, z + 0.12)], 0.01, IRON, 4)
	else:
		r(Vector3(x, 1.45, z + 0.09), Vector3(0.26, 0.26, 0.004), 0.0, 0.0, PI / 4.0, RED, "flat")


func _corridor() -> void:
	bx("cement", ROOM, W - ROOM, -0.05, 0.0, -7.5, ZF)
	bx("slabedge", ROOM, W - ROOM, -0.32, -0.05, -2.0, ZF - 0.02)
	bx(ns("slabedge"), ROOM, W - ROOM, CEIL, CEIL + 0.26, -7.5, ZF)
	# 楼板底下是二楼的外墙：青砖、一排排窗
	bx("brick_grey", 0.0, W, -1.6, -0.32, -2.0, ZF - 0.06)
	# 里墙：左右两截，当中让给水房和楼梯口
	for p in [[ROOM + 0.2, 13.9], [20.7, W - ROOM - 0.2]]:
		bx("lime", p[0], p[1], 0.0, CEIL, HALL_B - 0.2, HALL_B)
		b(p[0], p[1], 0.0, 1.1, HALL_B, HALL_B + 0.015, DADO)
		b(p[0], p[1], 1.1, 1.12, HALL_B, HALL_B + 0.02, DADO.darkened(0.35))
	# 熏黑的墙：每只炉子上头一片油烟
	for x in [9.35, 11.75, 13.25, 21.35, 23.9]:
		for k in 3:
			ell(Vector3(x + 0.06 * k, 1.75 + k * 0.3, HALL_B + 0.004 + k * 0.001), Vector3(0.42 - k * 0.09, 0.42, 0.003), Color("#b5ab93").darkened(0.05 * (2 - k)), 12, 5, "flat")
	_door(10.55, "306", true, Color.TRANSPARENT)
	_door(12.55, "307", false, Color("#a8c0c4"))
	_door(22.55, "310", true, Color("#d9b98a"))
	_door(24.75, "311", false, Color.TRANSPARENT)
	# 顶上：水管、电线、一排拉线灯泡
	for y in [CEIL - 0.12, CEIL - 0.24]:
		rod([Vector3(ROOM, y, HALL_B + 0.22), Vector3(W - ROOM, y, HALL_B + 0.22)], 0.04, Color("#8f8b84"), 7)
	for x in [10.9, 14.6, 19.9, 23.4]:
		bulb(x, 2.42, CEIL, -1.35)
		rod([Vector3(x + 0.12, CEIL, -1.35), Vector3(x + 0.13, 1.7, -1.33)], 0.004, Color("#efe6d2"), 3)
	# 墙上：节约用水、电表箱、小孩用粉笔画的人
	b(21.0, 21.75, 1.92, 2.5, HALL_B, HALL_B + 0.14, Color("#7d776c"))
	for i in 3:
		prism(arc(21.14 + i * 0.235, 2.26, 0.085, 0.085, 10, 0.0, TAU - 0.6), HALL_B + 0.14, HALL_B + 0.15, Color("#efe6d2"), Transform3D.IDENTITY, "flat")
	for p in [[13.45, 0.55], [13.68, 0.5]]:
		_ring_v(Vector3(p[0], float(p[1]) + 0.3, HALL_B + 0.03), 0.07, Color("#efe6d2"))
		rod([Vector3(p[0], float(p[1]) + 0.23, HALL_B + 0.03), Vector3(p[0], float(p[1]) + 0.05, HALL_B + 0.03)], 0.007, Color("#efe6d2"), 3)
		rod([Vector3(float(p[0]) - 0.08, float(p[1]) + 0.16, HALL_B + 0.03), Vector3(float(p[0]) + 0.08, float(p[1]) + 0.16, HALL_B + 0.03)], 0.007, Color("#efe6d2"), 3)
		rod([Vector3(float(p[0]) - 0.06, float(p[1]) - 0.08, HALL_B + 0.03), Vector3(p[0], float(p[1]) + 0.05, HALL_B + 0.03), Vector3(float(p[0]) + 0.06, float(p[1]) - 0.08, HALL_B + 0.03)], 0.007, Color("#efe6d2"), 3)


func _ring_v(c: Vector3, rad: float, col: Color) -> void:
	var pts: Array = []
	for i in 13:
		var a := TAU * i / 12.0
		pts.append(c + Vector3(cos(a) * rad, sin(a) * rad, 0))
	rod(pts, 0.007, col, 4)


## 家家门口一只炉子、一个小碗橱、一摞蜂窝煤
func _stoves() -> void:
	for p in [[9.35, 0], [11.75, 1], [21.35, 2], [23.9, 3]]:
		var x: float = p[0]
		var k: int = p[1]
		var z := -2.45
		lathe(Vector3(x, 0.0, z), [[0.19, 0.0], [0.21, 0.03], [0.21, 0.5], [0.24, 0.52], [0.24, 0.57], [0.0, 0.57]], Color("#5a5048"), 14)
		f(x - 0.06, x + 0.06, 0.09, 0.15, z + 0.21, Color("#e8662e"))
		if k % 2 == 0:
			lathe(Vector3(x, 0.57, z), [[0.1, 0.0], [0.24, 0.1], [0.27, 0.11], [0.22, 0.1]], Color("#2f2d31"), 14)
			rod([Vector3(x + 0.24, 0.67, z), Vector3(x + 0.5, 0.75, z + 0.06)], 0.018, WOOD_L, 5)
			for q in 5:
				ell(Vector3(x - 0.08 + q * 0.04, 0.68, z + 0.04 * (q % 2)), Vector3(0.04, 0.025, 0.035), Color("#7fa35a") if q % 2 else Color("#d98a4a"), 6, 4)
		else:
			lathe(Vector3(x, 0.57, z), [[0.17, 0.0], [0.19, 0.03], [0.19, 0.2], [0.2, 0.21]], TIN, 14)
			lathe(Vector3(x, 0.78, z), [[0.2, 0.0], [0.1, 0.05], [0.03, 0.07], [0.03, 0.1], [0.0, 0.1]], TIN.darkened(0.08), 14)
	for p in [[9.95 - 0.1, "#8a5f3e"], [13.35, "#7d9a86"], [21.95 - 0.08, "#9b7048"], [23.35 - 0.05, "#8a5f3e"]]:
		var x: float = p[0]
		var c := Color(str(p[1]))
		b(x - 0.24, x + 0.24, 0.0, 0.8, HALL_B + 0.02, HALL_B + 0.42, c)
		b(x - 0.27, x + 0.27, 0.8, 0.84, HALL_B + 0.02, HALL_B + 0.46, c.darkened(0.2))
		f(x - 0.2, x - 0.01, 0.08, 0.72, HALL_B + 0.42, c.lightened(0.08))
		f(x + 0.01, x + 0.2, 0.08, 0.72, HALL_B + 0.42, c.lightened(0.08))
		for i in 3:
			lathe(Vector3(x - 0.16 + i * 0.13, 0.84, HALL_B + 0.2), [[0.032, 0.0], [0.036, 0.13], [0.015, 0.17], [0.018, 0.2]], [Color("#5a3a2a"), Color("#c9a25a"), Color("#7fa35a")][i], 7)
	briquettes(8.85, -2.72, 2, 5)
	briquettes(24.2, -2.72, 2, 4)
	# 墙根：自行车、煤铲、一双胶鞋、猫
	prop("bicycle", Vector3(20.15, 0.0, -1.9), 0.0)
	prop("cat_sleep", Vector3(23.35, 0.84, HALL_B + 0.22), 0.0, 0.7)
	b(12.2, 12.95, 0.0, 0.02, HALL_B + 0.12, HALL_B + 0.45, Color("#6d8a7a"))


## 当中：左边水房（一溜水泥槽子、六个龙头），右边楼梯口
func _washroom() -> void:
	var zb := -7.0
	bx("lime", 13.9, 20.7, 0.0, CEIL, zb - 0.2, zb)
	bx(ns("lime"), 13.7, 13.9, 0.0, CEIL, zb, HALL_B)
	bx(ns("lime"), 17.5, 17.7, 0.0, CEIL, zb, HALL_B - 0.4)
	bx(ns("lime"), 20.7, 20.9, 0.0, CEIL, zb, HALL_B)
	b(13.9, 17.5, 0.0, 1.45, zb, zb + 0.03, Color("#dfe6e0"))
	for i in 18:
		b(13.9 + i * 0.2, 13.91 + i * 0.2, 0.0, 1.45, zb + 0.03, zb + 0.034, Color("#a9b8b0"))
	for j in 7:
		b(13.9, 17.5, j * 0.2, j * 0.2 + 0.01, zb + 0.03, zb + 0.034, Color("#a9b8b0"))
	# 水槽、龙头、一排脸盆牙缸
	b(14.0, 17.4, 0.3, 0.82, zb + 0.05, zb + 0.75, CEMENT)
	b(14.08, 17.32, 0.72, 0.83, zb + 0.13, zb + 0.67, Color("#5d6a6a"))
	rod([Vector3(13.95, 1.22, zb + 0.1), Vector3(17.45, 1.22, zb + 0.1)], 0.028, Color("#8f8b84"), 6)
	for i in 6:
		var x := 14.35 + i * 0.55
		rod([Vector3(x, 1.22, zb + 0.1), Vector3(x, 1.2, zb + 0.3), Vector3(x, 1.08, zb + 0.32)], 0.02, BRASS, 6)
		b(x - 0.05, x + 0.05, 1.25, 1.27, zb + 0.2, zb + 0.23, BRASS)
	rod([Vector3(15.45, 1.08, zb + 0.32), Vector3(15.45, 0.84, zb + 0.32)], 0.012, Color("#cfe4ea"), 4)
	bowl(Vector3(15.45, 0.74, zb + 0.4), 0.18, 0.11, Color("#d9485f"), Color("#b9d6da"))
	bowl(Vector3(16.6, 0.82, zb + 0.55), 0.17, 0.1, Color("#efe6d2"), Color("#b9d6da"))
	for i in 3:
		lathe(Vector3(14.3 + i * 0.14, 0.83, zb + 0.68), [[0.03, 0.0], [0.035, 0.08]], [Color("#5a86b8"), Color("#efe6d2"), Color("#7fa35a")][i], 7)
	_label("节约用水", Vector3(14.75, 1.98, zb + 0.04), 0.0095, Color("#a83a38"))
	b(16.65, 17.35, 1.75, 2.5, zb, zb + 0.02, Color("#9fc0cc"))
	b(16.6, 17.4, 1.7, 1.75, zb, zb + 0.08, DADO)
	b(16.98, 17.02, 1.75, 2.5, zb + 0.02, zb + 0.05, DADO)
	b(13.95, 17.45, 2.5, 2.8, HALL_B - 0.12, HALL_B - 0.02, DADO.darkened(0.15))
	_label("水 房", Vector3(15.7, 2.65, HALL_B - 0.005), 0.0066, Color("#fff3d6"))
	# 地上湿漉漉、一只拖把靠着
	bx("flat", 14.1, 17.2, 0.0, 0.004, zb + 0.8, HALL_B - 0.3, Color("#87857c"))
	prop("bucket_mop", Vector3(14.2, 0.0, -4.4), 0.2)
	bulb(15.7, 2.4, CEIL, -5.0)
	# 楼梯口：往下一段、往上一段，水泥扶手；墙上写着楼层
	for i in 9:
		b(17.8 + i * 0.3, 20.7, 0.17 * i, 0.17 * (i + 1), -6.9, -5.5, CEMENT.lightened(0.04 * (i % 2)))
	rod([Vector3(17.8, 0.95, -5.45), Vector3(20.6, 0.95 + 0.17 * 9.3, -5.45)], 0.035, DADO.darkened(0.2), 6)
	for i in 9:
		rod([Vector3(17.95 + i * 0.3, 0.17 * i, -5.45), Vector3(17.95 + i * 0.3, 1.0 + 0.17 * i, -5.45)], 0.012, IRON, 4)
	prism(arc(18.6, 3.0, 0.3, 0.3, 20, 0.0, TAU - 0.3), -6.99, -6.98, RED, Transform3D.IDENTITY, "flat")
	_label("3", Vector3(18.6, 3.0, -6.97), 0.0125, Color("#fff3d6"))
	b(19.6, 20.5, 1.95, 2.8, -7.0, -6.98, Color("#9fc0cc"))
	b(20.03, 20.07, 1.95, 2.8, -6.98, -6.95, DADO)


## 楼道里拉着绳：衣裳、尿布、一条腊肉、几辫蒜；小桌上写作业
func _hangings() -> void:
	_begin()
	_wire(Vector3(ROOM + 0.3, 2.78, -0.85), Vector3(14.6, 2.78, -0.85), 0.06)
	_wire(Vector3(19.9, 2.78, -0.85), Vector3(W - ROOM - 0.3, 2.78, -0.85), 0.06)
	# 当中摆一张小方桌、两把小椅子：楼道里亮，孩子都在这儿写作业
	b(18.05, 18.95, 0.5, 0.54, -2.35, -1.7, WOOD_L)
	legs(18.08, 18.92, -2.32, -1.73, 0.5, 0.022, WOOD_L.darkened(0.2))
	b(18.2, 18.45, 0.54, 0.55, -2.1, -1.9, Color("#f1ead8"))
	b(18.55, 18.8, 0.54, 0.55, -2.05, -1.85, Color("#f1ead8"))
	book_pile(Vector3(18.75, 0.54, -2.2), ["#d9485f", "#5a86b8", "#e6b84a"], 0.2, 0.14)
	stool(Vector3(17.84, 0.0, -2.0), 0.3, 0.13, Color("#d9485f"))
	stool(Vector3(19.16, 0.0, -2.0), 0.3, 0.13, Color("#5a86b8"))
	for i in 5:
		ell(Vector3(14.02 + 0.03 * (i % 2), 2.3 - i * 0.07, HALL_B + 0.08), Vector3(0.045, 0.045, 0.04), Color("#ece3d2"), 7, 5)
	b(20.78, 20.86, 1.55, 2.2, HALL_B + 0.06, HALL_B + 0.12, Color("#8c3f3a"))
	part("rope")
	for t in [[9.4, "shirt", "#c9d3cf"], [10.3, "towel", "#e3cf9a"], [10.7, "towel", "#d99aa4"], [11.6, "pants", "#5b6b82"], [12.5, "shirt", "#8fb0a4"], [13.4, "sock", "#efe6d2"], [13.65, "sock", "#efe6d2"], [20.5, "pants", "#4a5a50"], [21.4, "shirt", "#d9b48a"], [22.4, "shirt", "#5f7fa6"], [23.3, "towel", "#efe6d2"], [23.7, "towel", "#a9c9bd"], [24.6, "pants", "#6f6a58"]]:
		laundry(Vector3(t[0], 2.76, -0.85), t[1], Color(str(t[2])), Color("#dcd2ba"))
	for x in [9.35, 11.75, 21.35, 23.9]:
		puff(Vector3(x, 0.85, -2.4), 3, 1.0, 0.13)


## 窗外：对面一模一样的筒子楼，烟囱
func _far() -> void:
	bx("brick_grey", -6.0, W + 6.0, -2.0, 7.5, -19.0, -16.0)
	for j in 3:
		for i in 22:
			var x := -5.0 + i * 2.0
			bx("glass_far", x, x + 1.1, -0.6 + j * 2.7, 0.8 + j * 2.7, -16.0, -15.95, Color(_rng.randf(), _rng.randf(), _rng.randf()))
			if (i * 3 + j) % 4 == 0:
				b(x - 0.1, x + 1.2, 0.9 + j * 2.7 - 1.9, 1.0 + j * 2.7 - 1.9, -16.0, -15.7, CEMENT)
	cyl("brick_dark", Vector3(30.0, -2.0, -30.0), 1.0, 0.7, 16.0, 14)


## 灯真亮：台灯罩底下一团暖光落在桌上，窗外的夜色在窗上、地上铺一道蓝，灯管边上一圈青白
func _night_glow() -> void:
	var amber := Color(1.0, 0.70, 0.36)
	var cold := Color(0.34, 0.50, 0.92)
	var g := Glow.new()
	for flip: bool in [false, true]:
		var at := func(x: float) -> float: return W - x if flip else x
		g.soft(Vector3(at.call(3.95), 1.0, -1.98), 0.36, amber, 0.9)
		g.wash(Vector3(at.call(3.9), 1.25, -2.3), 1.7, amber, 0.36)
		g.pool(Vector3(at.call(3.9), 0.014, 0.0), 1.0, -1.7, -0.1, amber, 0.22)
		g.panel(minf(at.call(3.1), at.call(5.0)), maxf(at.call(3.1), at.call(5.0)), 1.0, 2.35, ZB - 0.04, cold, 0.16)
		g.wash(Vector3(at.call(4.3), CEIL - 0.2, -1.2), 0.9, Color(0.66, 0.86, 1.0), 0.22)
	add_child(g.mesh())


func _lights() -> void:
	# 夜里屋里一盏主灯：书桌上的台灯。日光灯管照旧亮着，青白的，让着它；楼道里的灯都照旧
	for x in [4.0, W - 4.0]:
		_flood(Vector3(x, 2.0, -0.8), Color(1.0, 0.80, 0.54), 7.4, 1.6, 0.3)
		heroes.append(Vector3(x, 2.0, -0.8))
	for x in [1.4, 7.1, W - 1.4, W - 7.1]:
		_flood(Vector3(x, CEIL - 0.6, -0.9), Color(0.74, 0.88, 0.95), 6.6, 1.5, 0.12)
	for x in [10.9, 14.6, 19.9, 23.4]:
		heroes.append(Vector3(x, 2.3, -1.2))
	for x in [12.8, 17.3, 21.7]:
		heroes.append(Vector3(x, 2.7, 0.3))
	heroes.append_array([Vector3(15.7, 2.3, -5.0), Vector3(19.2, 2.4, -4.6)])
	_night_glow()
	for x in [10.9, 14.6, 19.9, 23.4]:
		_add_lamp(Vector3(x, 2.3, -1.2), Color(1.0, 0.78, 0.48), 3.8, 1.4, 0.45)
	for x in [12.8, 17.3, 21.7]:  # 楼道里的声控灯，管两盏灯当中那截黑
		_flood(Vector3(x, 2.7, 0.3), Color(1.0, 0.84, 0.58), 5.0, 1.0, 0.2)
	_add_lamp(Vector3(15.7, 2.3, -5.0), Color(1.0, 0.82, 0.54), 4.2, 1.4, 0.5)
	_add_lamp(Vector3(19.2, 2.4, -4.6), Color(1.0, 0.8, 0.5), 3.8, 1.2, 0.4)
	(_mat("glass_far") as ShaderMaterial).set_shader_parameter("lit_chance", 0.72)
