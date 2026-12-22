extends "res://scripts/world3d/place3d.gd"
## 图书馆（content/maps/library.yaml，宽 30 米）：不要钱，谁都坐得下。
##   0..11 门口（石柱门廊，廊底下的台阶躲得了雨）、11..30 阅览室（一张长桌两边对坐，绿罩台灯，借书卡抽屉柜，二层跑马廊）。

const W := 30.0
const ZF := 1.0
const IN_L := 11.0
const ZB := -4.4
const CEIL := 5.4
const LOFT := 2.72
const STONE := Color("#cfc6b2")
const OAK := Color("#7a5236")
const OAK_D := Color("#4c3222")
const GOLD := Color("#c79a48")
const LAMP_G := Color("#2f8a68")
const BOOKS := ["#8c3f3a", "#2f6b62", "#b98a45", "#3c4f73", "#6a4a5e", "#d8cba8", "#5f7a5a", "#a8623e", "#46404a"]


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 451
	look = p_look
	_base_mats()
	extra_mats.merge({
		"ashlar": [2, "#b8ae9a", "#8f8674", Vector2(0.9, 0.42), 0.9, 0.7, 0.4, 0.1, 0.0],
		"parquet": [10, "#9a6a42", "#74502f", Vector2(0.16, 1.0), 0.5, 0.5, 0.05, 0.14, 0.0],
		"cream": [6, "#e6dfc6", "#000000", Vector2.ONE, 0.9, 0.2, 0.15, 0.04, 0.0],
		"lawn": [6, "#7d9b5c", "#000000", Vector2.ONE, 0.95, 0.8, 0.0, 0.1, 0.0],
	})
	open_dry.append(_dry_lo.size())
	_dry(Vector3(IN_L, -0.05, ZB - 0.5), Vector3(W, CEIL, ZF + 0.2))
	open_dry.append(_dry_lo.size())
	_dry(Vector3(3.4, -0.05, -3.4), Vector3(9.6, 3.6, -0.75))
	_begin()
	_outside()
	part("outside")
	_begin()
	_shell()
	part("shell")
	_begin()
	_shelves()
	part("shelves")
	_begin()
	_table()
	_desk()
	_corner()
	part("room")
	_begin()
	_far()
	part("far", false)
	_season()
	_lights()
	set_look(look)
	set_season(season)


# ---------------------------------------------------------------- 门口

func _outside() -> void:
	bx("pavers", -6.0, IN_L, -0.06, 0.0, -1.2, ZF)
	bx("lawn", -6.0, IN_L, -0.08, -0.01, -9.0, -1.2)
	bx("brick_grey", -6.0, IN_L, -1.3, -0.06, -2.0, ZF - 0.02)
	var z := -3.3
	# 石头门脸：方窗、拱窗、檐口一道齿
	wall("ashlar", 0.6, IN_L + 0.2, 0.0, 6.2, z, 0.4, [Rect2(5.55, 0.4, 1.9, 2.5), Rect2(1.5, 1.2, 1.2, 1.7), Rect2(9.75, 1.2, 0.95, 1.7)])
	b(0.4, IN_L + 0.2, 0.0, 0.42, z, z + 0.12, STONE.darkened(0.12))
	for p in [[2.1, 1.2], [10.22, 0.95]]:
		b(p[0] - p[1] * 0.5 - 0.1, p[0] + p[1] * 0.5 + 0.1, 1.08, 1.2, z, z + 0.16, STONE)
		b(p[0] - p[1] * 0.5 - 0.1, p[0] + p[1] * 0.5 + 0.1, 2.9, 3.05, z, z + 0.12, STONE)
		bx("glow", p[0] - p[1] * 0.5, p[0] + p[1] * 0.5, 1.2, 2.9, z - 0.3, z - 0.28, Color("#f2d9a0"))
		b(p[0] - 0.025, p[0] + 0.025, 1.2, 2.9, z - 0.14, z - 0.08, OAK_D)
		for y in [1.75, 2.3]:
			b(p[0] - p[1] * 0.5, p[0] + p[1] * 0.5, y, y + 0.04, z - 0.14, z - 0.08, OAK_D)
	# 门：两扇橡木大门，一扇开着，里头亮
	bx("glow", 5.55, 7.45, 0.4, 2.9, z - 0.38, z - 0.36, Color("#f0cf90"))
	b(5.55, 6.5, 0.4, 2.62, z - 0.12, z - 0.04, OAK)
	for y in [0.6, 1.65]:
		f(5.68, 6.37, y, y + 0.85, z - 0.04, OAK_D)
		f(5.72, 6.33, y + 0.04, y + 0.81, z - 0.033, OAK.lightened(0.08))
	bc("c", Vector3(7.36, 1.51, z + 0.36), Vector3(0.08, 2.22, 0.86), 0.12, 0.0, OAK)
	ell(Vector3(6.4, 1.5, z), Vector3(0.035, 0.035, 0.035), GOLD, 8, 6)
	b(5.4, 5.55, 0.4, 2.95, z, z + 0.1, STONE)
	b(7.45, 7.6, 0.4, 2.95, z, z + 0.1, STONE)
	b(5.3, 7.7, 2.9, 3.05, z, z + 0.14, STONE)
	# 门廊：四根石柱托着三角山花，往外挑出来，底下四级台阶
	for i in 4:
		b(3.3 - i * 0.12, 9.7 + i * 0.12, 0.0, 0.4 - i * 0.1, z, z + 1.45 + i * 0.3, STONE.darkened(0.03 * i))
	for x in [3.85, 5.15, 7.85, 9.15]:
		b(x - 0.26, x + 0.26, 0.4, 0.52, z + 0.95, z + 1.45, STONE)
		lathe(Vector3(x, 0.52, z + 1.2), [[0.22, 0.0], [0.2, 0.06], [0.175, 0.12], [0.155, 2.75], [0.2, 2.82], [0.24, 2.95]], STONE, 14)
		for k in 5:
			f(x - 0.12 + k * 0.055, x - 0.1 + k * 0.055, 0.75, 3.2, z + 1.36 + 0.02 * (2 - absf(k - 2)), STONE.darkened(0.18))
		b(x - 0.27, x + 0.27, 3.47, 3.58, z + 0.92, z + 1.48, STONE)
	b(3.4, 9.6, 3.58, 4.08, z, z + 1.52, STONE)
	b(3.3, 9.7, 4.08, 4.18, z, z + 1.62, STONE)
	for i in 21:
		b(3.42 + i * 0.3, 3.56 + i * 0.3, 3.96, 4.08, z + 1.52, z + 1.58, STONE.darkened(0.06))
	prism([Vector2(3.3, 4.18), Vector2(9.7, 4.18), Vector2(6.5, 5.45)], z, z + 1.62, STONE)
	prism([Vector2(4.0, 4.28), Vector2(9.0, 4.28), Vector2(6.5, 5.26)], z + 1.62, z + 1.63, STONE.darkened(0.16), Transform3D.IDENTITY, "flat")
	_label("河 口 图 书 馆", Vector3(6.5, 3.83, z + 1.54), 0.0092, Color("#5a4a30"))
	# 廊底下：一把靠着的旧伞、一只垫着报纸的地方、留言牌
	rod([Vector3(4.55, 0.42, -2.9), Vector3(4.4, 1.25, -3.1)], 0.035, Color("#3a4a6a"), 6)
	rod([Vector3(4.4, 1.25, -3.1), Vector3(4.38, 1.4, -3.12), Vector3(4.3, 1.42, -3.1)], 0.014, OAK, 5)
	bc("flat", Vector3(4.6, 0.305, -1.72), Vector3(0.42, 0.006, 0.26), 0.2, 0.0, PAPER_C)
	bc("flat", Vector3(5.05, 0.305, -1.75), Vector3(0.4, 0.006, 0.26), -0.15, 0.0, PAPER_C.darkened(0.07))
	b(8.1, 9.05, 1.05, 1.75, z, z + 0.05, OAK)
	f(8.15, 9.0, 1.1, 1.7, z + 0.05, Color("#46685a"))
	for i in 5:
		f(8.2 + (i % 3) * 0.27, 8.42 + (i % 3) * 0.27, 1.14 + (i / 3) * 0.28, 1.36 + (i / 3) * 0.28, z + 0.058, [PAPER_C, Color("#e6c96a"), Color("#c9d9d4")][i % 3])
	_label("开馆 八点", Vector3(8.58, 1.9, z + 0.03), 0.0042, Color("#5a4a30"))
	# 墙上爬着藤；两只石花盆，旧自行车
	for i in 70:
		var x := 0.7 + 1.9 * pow(_rng.randf(), 1.6)
		var y := 3.1 + _rng.randf_range(-0.2, 1.7) - 0.4 * x
		ell(Vector3(x, y, z + 0.05), Vector3(0.13, 0.11, 0.05), Color("#4f7a4c") if i % 3 else Color("#6f9455"), 6, 4)
	for x in [2.75, 10.25]:
		lathe(Vector3(x, 0.0, -1.75), [[0.24, 0.0], [0.24, 0.1], [0.14, 0.18], [0.3, 0.55], [0.36, 0.6], [0.3, 0.6]], STONE, 14)
		prop("snake_plant", Vector3(x, 0.52, -1.75), 0.3, 0.85)
	prop("bicycle", Vector3(1.55, 0.0, -1.7), 0.08)
	_tree(Vector3(-0.3, 0.0, -2.6), 1.45, "huai")


# ---------------------------------------------------------------- 阅览室

func _shell() -> void:
	bx("parquet", IN_L, W, -0.05, 0.0, ZB, ZF)
	bx("brick_grey", IN_L, W + 6.0, -1.3, -0.05, -2.0, ZF - 0.02)
	bx(ns("ashlar"), IN_L, IN_L + 0.2, 0.0, CEIL, -3.4, ZF)
	bx(ns("cream"), IN_L + 0.2, IN_L + 0.22, 0.0, CEIL, ZB, ZF)
	bx(ns("cream"), W - 0.02, W, 0.0, CEIL, ZB, ZF)
	bx(ns("ashlar"), W, W + 0.3, -0.05, CEIL + 0.6, ZB - 0.3, ZF)
	var holes: Array = []
	for x in [15.2, 20.6, 26.0]:
		holes.append(Rect2(x - 0.75, 0.95, 1.5, 3.6))
	wall("cream", IN_L, W, 0.0, CEIL, ZB, 0.35, holes)
	# 高窗：上头圆拱，细格子，窗台上摆着花
	for x in [15.2, 20.6, 26.0]:
		var za := ZB - 0.1
		prism([Vector2(x - 0.76, 3.75), Vector2(x - 0.76, 4.6), Vector2(x + 0.76, 4.6), Vector2(x + 0.76, 3.75)] + arc(x, 3.75, 0.75, 0.78, 12), ZB - 0.3, ZB - 0.02, Color("#e6dfc6"))
		for k in 4:
			b(x - 0.75 + k * 0.5 - 0.022, x - 0.75 + k * 0.5 + 0.022, 0.95, 4.4, za - 0.05, za, OAK)
		for k in 6:
			b(x - 0.75, x + 0.75, 0.95 + k * 0.56 - 0.018, 0.95 + k * 0.56 + 0.018, za - 0.05, za, OAK)
		b(x - 0.88, x + 0.88, 0.86, 0.95, ZB, ZB + 0.24, OAK)
	prop("pot_flower", Vector3(15.5, 0.95, ZB + 0.1), 0.0, 0.9)
	prop("cat_sleep", Vector3(20.55, 0.95, ZB + 0.12), 0.0, 0.8)
	# 天花：深木梁
	for i in 7:
		b(12.2 + i * 2.8, 12.42 + i * 2.8, CEIL - 0.28, CEIL, ZB, -1.2, OAK_D)
	b(IN_L, W, CEIL - 0.12, CEIL, ZB, ZB + 0.3, OAK_D)
	# 钟
	prism(arc(23.3, 4.72, 0.36, 0.36, 18, 0.0, TAU - 0.35), ZB, ZB + 0.08, OAK_D)
	prism(arc(23.3, 4.72, 0.3, 0.3, 18, 0.0, TAU - 0.35), ZB + 0.08, ZB + 0.09, Color("#f7f1e2"), Transform3D.IDENTITY, "flat")
	r(Vector3(23.3, 4.8, ZB + 0.1), Vector3(0.025, 0.17, 0.004), 0.0, 0.0, 0.0, OAK_D, "flat")
	r(Vector3(23.38, 4.7, ZB + 0.1), Vector3(0.16, 0.022, 0.004), 0.0, 0.0, -0.25, OAK_D, "flat")


## 一架书：x0..x1，y0 起，n 层
func _case(x0: float, x1: float, y0: float, n: int, z: float, step := 0.42) -> void:
	var top := y0 + n * step + 0.1
	b(x0, x1, y0, top, z, z + 0.04, OAK_D)
	for x in [x0, x1 - 0.06]:
		b(x, x + 0.06, y0, top, z, z + 0.36, OAK)
	b(x0 - 0.05, x1 + 0.05, top, top + 0.09, z, z + 0.42, OAK)
	b(x0, x1, y0, y0 + 0.08, z, z + 0.37, OAK)
	for j in n:
		var y := y0 + 0.08 + j * step
		b(x0 + 0.06, x1 - 0.06, y + step - 0.045, y + step - 0.015, z + 0.02, z + 0.35, OAK)
		var x := x0 + 0.09
		while x < x1 - 0.3:
			var w := minf(0.42 + 0.5 * _rng.randf(), x1 - 0.1 - x)
			book_row(x, x + w, y, z + 0.1, step - 0.1, BOOKS, 0.2)
			x += w + (0.12 if _rng.randf() < 0.3 else 0.0)


func _shelves() -> void:
	# 楼下：窗与窗之间顶到廊子底下的书架
	for p in [[11.5, 14.2], [16.2, 19.6], [21.6, 25.0], [27.0, 29.8]]:
		_case(p[0], p[1], 0.0, 6, ZB)
		# 跑马廊上再来一层
		_case(p[0], p[1], LOFT + 0.14, 5, ZB)
	# 跑马廊：窄窄一条，铁花栏杆
	b(IN_L + 0.2, W, LOFT, LOFT + 0.12, ZB, ZB + 1.05, OAK)
	b(IN_L + 0.2, W, LOFT - 0.1, LOFT + 0.14, ZB + 1.03, ZB + 1.09, OAK_D)
	b(IN_L + 0.2, 27.6, LOFT + 0.86, LOFT + 0.92, ZB + 1.02, ZB + 1.1, OAK)
	var i := 0
	var x := IN_L + 0.35
	while x < 27.6:
		rod([Vector3(x, LOFT + 0.12, ZB + 1.06), Vector3(x, LOFT + 0.88, ZB + 1.06)], 0.013, IRON, 5)
		if i % 2 == 0:
			_ring_v(Vector3(x + 0.16, LOFT + 0.5, ZB + 1.06), 0.11, IRON)
		x += 0.32
		i += 1
	for px in [14.35, 16.05, 19.75, 21.45, 25.15, 26.85]:
		pole(Vector3(px, 0.0, ZB + 1.0), 0.05, LOFT, OAK_D, 0.05, 8)
	# 梯子靠在书架上
	for s in [-0.2, 0.2]:
		rod([Vector3(17.6 + s, 0.0, ZB + 0.98), Vector3(17.6 + s, 2.6, ZB + 0.44)], 0.022, WOOD_L, 5)
	for k in 7:
		var t := (k + 0.5) / 7.0
		rod([Vector3(17.4, 2.6 * t, lerpf(ZB + 0.98, ZB + 0.44, t)), Vector3(17.8, 2.6 * t, lerpf(ZB + 0.98, ZB + 0.44, t))], 0.017, WOOD_L, 5)
	# 转角铁楼梯，通廊子
	pole(Vector3(28.6, 0.0, -2.6), 0.06, 3.7, IRON, 0.06, 8)
	for k in 12:
		var a := -0.4 + k * 0.42
		var y := 0.22 * (k + 1)
		var d := Vector3(cos(a), 0, sin(a))
		var e := Vector3(-sin(a), 0, cos(a))
		var p0 := Vector3(28.6, y, -2.6)
		bc("c", p0 + d * 0.45, Vector3(0.85, 0.035, 0.26), -a, 0.0, Color("#3d4a48"))
		rod([p0 + d * 0.86 + e * 0.05, p0 + d * 0.86 + e * 0.05 + Vector3(0, 0.8, 0)], 0.012, IRON, 4)
	var hand: Array = []
	for k in 25:
		var a := -0.4 + k * 0.21
		hand.append(Vector3(28.6 + cos(a) * 0.87, 1.02 + 0.11 * k, -2.6 + sin(a) * 0.87))
	rod(hand, 0.022, OAK, 6)
	# 书架上的牌子
	for p in [[12.85, "文学"], [17.9, "历史"], [23.3, "科学"], [28.4, "少儿"]]:
		b(p[0] - 0.3, p[0] + 0.3, 2.5, 2.7, ZB + 0.4, ZB + 0.44, Color("#efe6d2"))
		_label(p[1], Vector3(p[0], 2.6, ZB + 0.455), 0.0042, OAK_D)


func _ring_v(c: Vector3, rad: float, col: Color) -> void:
	var pts: Array = []
	for i in 13:
		var a := TAU * i / 12.0
		pts.append(c + Vector3(cos(a) * rad, sin(a) * rad, 0))
	rod(pts, 0.009, col, 4)


func _chair(x: float, z: float, back: float) -> void:
	b(x - 0.2, x + 0.2, 0.42, 0.46, z - 0.19, z + 0.19, OAK)
	legs(x - 0.2, x + 0.2, z - 0.19, z + 0.19, 0.42, 0.018, OAK_D)
	var zb := z + back * 0.18
	for s in [-0.17, 0.17]:
		b(x + s - 0.018, x + s + 0.018, 0.46, 0.94, zb - 0.018, zb + 0.018, OAK_D)
	b(x - 0.2, x + 0.2, 0.84, 0.94, zb - 0.016, zb + 0.016, OAK)
	b(x - 0.2, x + 0.2, 0.62, 0.68, zb - 0.014, zb + 0.014, OAK)


func _table() -> void:
	# 长桌：两边对坐，一溜绿罩台灯，中间一道矮隔板
	var x0 := 17.0
	var x1 := 24.6
	b(x0, x1, 0.74, 0.8, -2.15, -0.98, OAK)
	b(x0 + 0.05, x1 - 0.05, 0.62, 0.74, -2.08, -1.05, OAK_D)
	f3(x0 + 0.12, x1 - 0.12, -2.07, -1.06, Color("#3f6a56"))
	for x in [x0 + 0.35, 20.8, x1 - 0.35]:
		lathe(Vector3(x, 0.0, -1.25), [[0.09, 0.0], [0.05, 0.08], [0.06, 0.35], [0.045, 0.45], [0.08, 0.62]], OAK_D, 9)
		lathe(Vector3(x, 0.0, -1.9), [[0.09, 0.0], [0.05, 0.08], [0.06, 0.35], [0.045, 0.45], [0.08, 0.62]], OAK_D, 9)
	for i in 6:
		_chair(17.65 + i * 1.26, -2.42, -1.0)
	for i in 5:
		if i != 2:
			_chair(18.2 + i * 1.3, -0.72, 1.0)
	for i in 4:
		_green_lamp(Vector3(17.95 + i * 1.9, 0.8, -1.56))
	# 桌上摊着的书、一摞、铅笔盒、两副眼镜
	for p in [[18.5, -1.25, 0.1], [20.55, -1.85, 3.2], [21.5, -1.22, -0.15], [23.1, -1.82, 3.05], [24.0, -1.25, 0.2]]:
		for s in [-1.0, 1.0]:
			bc("c", Vector3(p[0] + s * 0.105, 0.822, p[1]), Vector3(0.2, 0.022, 0.27), p[2] * 0.3, 0.0, Color("#f3ecd9"))
		for k in 5:
			f3(p[0] - 0.17, p[0] - 0.04, p[1] - 0.09 + k * 0.045, p[1] - 0.075 + k * 0.045, Color("#9a9080"), 0.835)
	book_pile(Vector3(19.35, 0.8, -1.8), ["#8c3f3a", "#2f6b62", "#b98a45", "#3c4f73"], 0.26, 0.19)
	book_pile(Vector3(22.45, 0.8, -1.3), ["#5f7a5a", "#d8cba8", "#6a4a5e"], 0.24, 0.18)
	b(18.95, 19.12, 0.8, 0.83, -1.2, -1.13, Color("#d9485f"))
	# 坐着的老人和学生，低着头
	_reader(Vector3(23.95, 0.0, -2.42), Color("#7d8060"), Color("#d8d3cc"))
	_reader(Vector3(17.65, 0.0, -2.42), Color("#46576e"), Color("#2c2629"))


func f3(x0: float, x1: float, z0: float, z1: float, col: Color, y := 0.8) -> void:
	bx("flat", x0, x1, y, y + 0.004, z0, z1, col)


## 坐在长桌那头看书的人：只露上半身
func _reader(at: Vector3, top: Color, hair: Color) -> void:
	lathe(at + Vector3(0, 0.46, 0), [[0.19, 0.0], [0.2, 0.25], [0.22, 0.5], [0.12, 0.62], [0.05, 0.66]], top, 10)
	for s in [-1.0, 1.0]:
		rod([at + Vector3(s * 0.2, 1.0, 0), at + Vector3(s * 0.27, 0.86, 0.22), at + Vector3(s * 0.12, 0.84, 0.48)], 0.055, top.darkened(0.08), 6)
	ell(at + Vector3(0, 1.24, 0.08), Vector3(0.105, 0.125, 0.105), Color("#e0b496"), 10, 7)
	ell(at + Vector3(0, 1.29, 0.045), Vector3(0.122, 0.12, 0.12), hair, 10, 7)


func _green_lamp(at: Vector3) -> void:
	cyl("c", at, 0.09, 0.08, 0.025, 12, GOLD)
	pole(at + Vector3(0, 0.025, 0), 0.012, 0.32, GOLD, 0.012, 6)
	# 罩子横着，两头收圆
	for k in 5:
		var w := 0.2 - 0.012 * k * k
		b(at.x - w, at.x + w, at.y + 0.33 + k * 0.022, at.y + 0.354 + k * 0.022, at.z - 0.085 + k * 0.014, at.z + 0.085 - k * 0.014, LAMP_G.lightened(0.05 * k))
	bx("glow", at.x - 0.17, at.x + 0.17, at.y + 0.318, at.y + 0.33, at.z - 0.06, at.z + 0.06, Color("#ffeec0"))
	rod([at + Vector3(0.06, 0.32, 0.02), at + Vector3(0.06, 0.2, 0.02)], 0.004, GOLD, 3)


func _desk() -> void:
	# 借书卡抽屉柜：一格一格，黄铜拉手，有一只拉开着
	b(11.65, 13.65, 0.0, 0.42, -3.1, -2.55, OAK_D)
	b(11.6, 13.7, 0.42, 1.5, -3.12, -2.52, OAK)
	b(11.55, 13.75, 1.5, 1.56, -3.16, -2.48, OAK_D)
	for j in 5:
		for i in 8:
			var x := 11.68 + i * 0.247
			var y := 0.48 + j * 0.2
			if i == 5 and j == 3:
				b(x, x + 0.22, y, y + 0.17, -2.52, -2.14, OAK.lightened(0.06))
				b(x + 0.02, x + 0.2, y + 0.06, y + 0.19, -2.5, -2.18, Color("#efe6d2"))
				continue
			f(x, x + 0.22, y, y + 0.17, -2.52, OAK.lightened(0.07))
			f(x + 0.06, x + 0.16, y + 0.09, y + 0.14, -2.514, Color("#efe6d2"))
			ell(Vector3(x + 0.11, y + 0.045, -2.5), Vector3(0.02, 0.014, 0.018), GOLD, 6, 4)
	prop("pothos", Vector3(11.95, 1.56, -2.8), 0.0, 0.9)
	book_pile(Vector3(13.2, 1.56, -2.8), ["#a8623e", "#3c4f73", "#d8cba8"], 0.26, 0.19)
	# 借还台：高台子、台灯、盖章、铃铛、「安静」
	b(14.05, 16.1, 0.0, 1.0, -2.0, -1.35, OAK)
	b(13.98, 16.17, 1.0, 1.07, -2.08, -1.28, OAK_D)
	for i in 4:
		f(14.13 + i * 0.49, 14.55 + i * 0.49, 0.14, 0.88, -1.35, OAK_D)
		f(14.17 + i * 0.49, 14.51 + i * 0.49, 0.18, 0.84, -1.344, OAK.lightened(0.07))
	_green_lamp(Vector3(15.75, 1.07, -1.75))
	book_pile(Vector3(14.35, 1.07, -1.7), ["#2f6b62", "#8c3f3a", "#b98a45", "#46404a", "#d8cba8"], 0.27, 0.2)
	b(14.75, 15.05, 1.07, 1.085, -1.62, -1.42, Color("#f3ecd9"))
	lathe(Vector3(15.2, 1.07, -1.5), [[0.03, 0.0], [0.03, 0.03], [0.012, 0.05], [0.02, 0.1]], RED, 8)
	lathe(Vector3(15.4, 1.07, -1.5), [[0.06, 0.0], [0.055, 0.03], [0.02, 0.055], [0.0, 0.065]], GOLD, 10)
	b(14.6, 15.4, 2.02, 2.32, -1.72, -1.68, Color("#efe6d2"))
	rod([Vector3(14.7, 2.32, -1.7), Vector3(14.7, 3.6, -1.7)], 0.006, IRON, 4)
	rod([Vector3(15.3, 2.32, -1.7), Vector3(15.3, 3.6, -1.7)], 0.006, IRON, 4)
	_label("安 静", Vector3(15.0, 2.17, -1.67), 0.0066, OAK_D)


func _corner() -> void:
	# 报架：一根根木夹子夹着报纸
	for x in [25.25, 26.75]:
		rod([Vector3(x, 0.0, -1.5), Vector3(x, 1.3, -1.75)], 0.022, OAK_D, 5)
		rod([Vector3(x, 0.0, -2.0), Vector3(x, 1.3, -1.75)], 0.022, OAK_D, 5)
	for k in 3:
		var y := 0.5 + k * 0.36
		var z := -1.6 - 0.07 * k
		rod([Vector3(25.2, y + 0.02, z), Vector3(26.8, y + 0.02, z)], 0.015, OAK, 5)
		for i in 3:
			b(25.3 + i * 0.5, 25.72 + i * 0.5, y - 0.36, y, z + 0.01, z + 0.02, PAPER_C.darkened(0.04 * ((i + k) % 3)))
			f(25.34 + i * 0.5, 25.6 + i * 0.5, y - 0.07, y - 0.04, z + 0.021, Color("#6a6054"))
			for q in 4:
				f(25.34 + i * 0.5, 25.68 + i * 0.5, y - 0.13 - q * 0.05, y - 0.12 - q * 0.05, z + 0.021, Color("#a89c88"))
	# 窗根下一把旧皮沙发、落地灯、地球仪
	prop("sofa_old", Vector3(26.4, 0.0, -3.0), 0.0, 0.85)
	pole(Vector3(24.9, 0.0, -2.75), 0.02, 1.0, OAK, 0.02, 6)
	ell(Vector3(24.9, 1.18, -2.75), Vector3(0.22, 0.22, 0.22), Color("#6f9fb0"), 14, 10)
	for i in 5:
		ell(Vector3(24.9 + 0.12 * sin(i * 2.1), 1.18 + 0.12 * cos(i * 1.7), -2.75 + 0.15), Vector3(0.08, 0.06, 0.05), Color("#c9b06a"), 7, 5, "flat")
	_ring_v(Vector3(24.9, 1.18, -2.75), 0.27, GOLD)
	# 小孩的一角：矮书架、小板凳、地垫
	bx("flat", 27.3, 29.7, 0.0, 0.012, -1.5, 0.35, Color("#d98a6a"))
	bx("flat", 27.42, 29.58, 0.012, 0.016, -1.38, 0.23, Color("#e9c98a"))
	stool(Vector3(27.9, 0.0, -0.75), 0.28, 0.15, Color("#2e8b7a"))
	stool(Vector3(28.75, 0.0, -0.6), 0.28, 0.15, Color("#d9485f"))
	b(29.45, 29.9, 0.0, 0.85, -2.0, -0.5, WOOD_L)
	for i in 5:
		b(29.4, 29.46, 0.45, 0.78, -1.92 + i * 0.28, -1.7 + i * 0.28, Color([ "#d9485f", "#e6b84a", "#5a86b8", "#2e8b7a", "#e98a5c"][i]))
		b(29.4, 29.46, 0.06, 0.38, -1.92 + i * 0.28, -1.7 + i * 0.28, Color(["#5a86b8", "#e98a5c", "#d9485f", "#e6b84a", "#2e8b7a"][i]))
	for i in 3:
		bc("c", Vector3(28.2 + i * 0.42, 0.03, 0.0 - 0.12 * (i % 2)), Vector3(0.26, 0.02, 0.19), 0.4 * i, 0.0, [Color("#e6b84a"), Color("#5a86b8"), Color("#d9485f")][i])
	# 垂下来的吊灯：奶白的玻璃罩
	for x in [13.6, 18.6, 22.9, 27.4]:
		rod([Vector3(x, CEIL - 0.1, -1.9), Vector3(x, 3.55, -1.9)], 0.01, IRON, 4)
		lathe(Vector3(x, 3.25, -1.9), [[0.0, 0.0], [0.16, 0.05], [0.22, 0.16], [0.16, 0.27], [0.05, 0.32]], Color("#fff1cf"), 14, "glow")


func _far() -> void:
	for i in 8:
		var x := -8.0 + i * 5.6
		var h := 5.0 + 2.2 * ((i * 5) % 3)
		bx("plaster_far", x, x + 4.6, 0.0, h, -34.0, -28.0)
		for j in 4:
			for k in int(h / 2.4):
				bx("glass_far", x + 0.4 + j * 1.05, x + 1.0 + j * 1.05, 0.9 + k * 2.4, 2.1 + k * 2.4, -28.0, -27.95, Color(_rng.randf(), _rng.randf(), _rng.randf()))
	bx("lawn", -10.0, W + 10.0, -0.3, -0.1, -40.0, -9.0)
	for i in 14:
		_hedge(Vector3(-6.0 + i * 1.3, 0.5, -8.5), 1.4, 0.8)


func _season() -> void:
	# 秋天一地银杏叶；冬天廊柱边堆着扫开的雪
	_begin()
	for i in 80:
		bc("flat", Vector3(_rng.randf_range(-1.0, 10.6), 0.008, _rng.randf_range(-1.15, 0.85)), Vector3(0.1, 0.006, 0.09), _rng.randf() * TAU, 0.0, Color("#e6b63e") if i % 3 else Color("#d69a34"))
	_season_nodes.append([part("leaves", false), ["autumn"]])
	_begin()
	for p in [[2.4, 0.5], [10.4, 0.4]]:
		ell(Vector3(p[0], 0.0, -1.0), Vector3(p[1] * 1.4, p[1] * 0.6, 0.4), Color("#eef2f6"), 12, 6)
	_season_nodes.append([part("snow"), ["winter"]])


func _lights() -> void:
	_add_lamp(Vector3(6.5, 2.9, -2.2), Color(1.0, 0.84, 0.58), 4.0, 1.4)
	_add_lamp(Vector3(1.6, 2.6, -1.4), Color(1.0, 0.82, 0.56), 3.0, 0.9)
	_add_lamp(Vector3(13.0, 3.0, -1.7), Color(1.0, 0.86, 0.62), 4.4, 1.4, 0.3)
	for i in 4:
		_add_lamp(Vector3(17.95 + i * 1.9, 1.35, -1.2), Color(0.95, 0.9, 0.62), 2.3, 1.2, 0.3)
	_add_lamp(Vector3(18.6, 3.1, -2.2), Color(1.0, 0.86, 0.62), 4.8, 1.4, 0.3)
	_add_lamp(Vector3(22.9, 3.1, -2.2), Color(1.0, 0.86, 0.62), 4.8, 1.4, 0.3)
	_add_lamp(Vector3(27.6, 3.0, -1.8), Color(1.0, 0.86, 0.62), 4.6, 1.4, 0.3)
	(_mat("glass_far") as ShaderMaterial).set_shader_parameter("lit_chance", 0.6)
