extends "res://scripts/world3d/place3d.gd"
## 河口饭店（content/maps/hotel.yaml，宽 36 米）。
##   0..10 门口（台阶铺红毯、迎宾花篮、停着的小轿车）、10..25 前厅（红桌布的圆桌、台上一个大喜字、水晶灯）、
##   25..36 后厨（一排灶眼窜着火、案板、水池边摞着比人高的碗；墙角一张小桌，后厨的人在这儿吃饭）。
## 前厅和后厨隔一道弹簧门：一样的一桌菜，有人坐着吃，有人站着洗。

const W := 36.0
const ZF := 1.0
const IN_L := 10.0
const KIT := 25.0
const ZB := -5.4
const CEIL := 4.9
const CREAM := Color("#f3e8d0")
const WINE := Color("#8f2430")
const REDC := Color("#c62f2b")
const GOLD := Color("#d8a94e")
const WALNUT := Color("#5e3928")
const TILE := Color("#e8ece6")
const STEEL := Color("#a9b2b5")

var _flames: Array = []
var _door: Node3D
var _ft := 0.0


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 1987
	look = p_look
	_base_mats()
	extra_mats.merge({
		"granite": [2, "#b6a894", "#8d8070", Vector2(1.2, 0.6), 0.8, 0.6, 0.3, 0.1, 0.0],
		"carpet": [6, "#93303a", "#000000", Vector2.ONE, 0.95, 0.2, 0.0, 0.05, 0.0],
		"cream": [6, "#efe0c0", "#000000", Vector2.ONE, 0.9, 0.2, 0.1, 0.03, 0.0],
		"tile_w": [2, "#dfe5df", "#aab5b0", Vector2(0.2, 0.2), 0.3, 0.35, 0.1, 0.05, 0.0],
		"tile_f": [2, "#a7a096", "#7d776e", Vector2(0.4, 0.4), 0.35, 0.5, 0.2, 0.12, 0.0],
	})
	open_dry.append(_dry_lo.size())
	_dry(Vector3(IN_L, -0.05, ZB - 0.5), Vector3(W, CEIL, ZF + 0.2))
	open_dry.append(_dry_lo.size())
	_dry(Vector3(3.6, -0.05, -3.4), Vector3(IN_L, 3.4, -0.4))
	_begin()
	_front()
	part("front")
	_begin()
	_shell()
	part("shell")
	_begin()
	_stage_wall()
	_tables()
	part("hall")
	_begin()
	_guests()
	part("guests", false)
	_begin()
	_kitchen()
	part("kitchen")
	_fires()
	_swing_door()
	_begin()
	_far()
	part("far", false)
	_lights()
	set_look(look)
	set_season(season)


# ---------------------------------------------------------------- 门口

func _front() -> void:
	bx("pavers", -6.0, IN_L, -0.06, 0.0, -9.0, ZF)
	bx("brick_grey", -6.0, IN_L, -1.3, -0.06, -2.0, ZF - 0.02)
	var z := -3.2
	wall("granite", 2.6, IN_L + 0.2, 0.0, 7.6, z, 0.5, [Rect2(5.2, 0.3, 2.6, 2.7)])
	# 楼上的窗，一间一间客房，有的亮着
	for k in 2:
		for i in 4:
			var x := 3.2 + i * 1.75
			bx("glass", x, x + 1.05, 4.6 + k * 1.75, 5.75 + k * 1.75, z - 0.06, z - 0.03, Color(_rng.randf(), 0.5, 0.4))
			b(x - 0.08, x + 1.13, 4.5 + k * 1.75, 4.6 + k * 1.75, z, z + 0.14, CREAM)
			b(x + 0.5, x + 0.55, 4.6 + k * 1.75, 5.75 + k * 1.75, z - 0.03, z + 0.01, CREAM)
	# 台阶、红毯
	for i in 3:
		b(4.3 - i * 0.14, 8.7 + i * 0.14, 0.0, 0.3 - i * 0.1, z, z + 1.25 + i * 0.34, CREAM.darkened(0.08 + 0.03 * i))
		b(5.6, 7.4, 0.3 - i * 0.1, 0.312 - i * 0.1, z, z + 1.27 + i * 0.34, REDC)
	b(5.6, 7.4, 0.0, 0.014, z + 1.9, ZF - 0.5, REDC)
	for x in [5.66, 7.3]:
		b(x, x + 0.04, 0.0, 0.017, z + 1.9, ZF - 0.5, GOLD)
	# 雨篷：两根铜柱托着，底下一圈小灯，上头立着字
	for x in [4.45, 8.55]:
		pole(Vector3(x, 0.3, z + 1.1), 0.11, 3.0, GOLD, 0.11, 12)
		lathe(Vector3(x, 0.3, z + 1.1), [[0.2, 0.0], [0.2, 0.14], [0.12, 0.22]], WALNUT, 12)
	b(4.1, 8.9, 3.3, 3.62, z, z + 1.45, WINE)
	b(4.05, 8.95, 3.24, 3.31, z, z + 1.5, GOLD)
	b(4.05, 8.95, 3.6, 3.66, z, z + 1.5, GOLD)
	for i in 19:
		ell(Vector3(4.2 + i * 0.256, 3.45, z + 1.47), Vector3.ONE * 0.04, Color("#fff0c4"), 6, 4, "glow")
	_labels["sign"] = _label("河 口 饭 店", Vector3(6.5, 4.02, z + 1.2), 0.0125, REDC)
	# 门：两扇玻璃门，铜把手；门里头亮堂堂
	bx("glow", 5.2, 7.8, 0.3, 3.0, z - 0.46, z - 0.44, Color("#f7d28c"))
	for x in [5.2, 6.52]:
		bx("glass", x + 0.06, x + 1.2, 0.4, 2.62, z - 0.2, z - 0.17, Color(0.3, 0.6, 0.7))
		for e in [[x, x + 0.08], [x + 1.18, x + 1.26]]:
			b(e[0], e[1], 0.3, 2.7, z - 0.24, z - 0.14, GOLD)
		b(x, x + 1.26, 2.62, 2.72, z - 0.24, z - 0.14, GOLD)
	for x in [6.36, 6.66]:
		rod([Vector3(x, 1.0, z - 0.1), Vector3(x, 1.65, z - 0.1)], 0.028, GOLD, 6)
	# 门两边：喜字、花篮、新人的牌子
	for x in [4.8, 8.2]:
		f(x - 0.3, x + 0.3, 1.35, 1.95, z + 0.02, REDC)
		_label("囍", Vector3(x, 1.65, z + 0.05), 0.0105, Color("#ffd98a"))
	for x in [3.35, 9.35]:
		_basket(Vector3(x, 0.0, -1.55))
	b(9.0, 9.05, 0.0, 1.5, -0.92, -0.88, WALNUT)
	b(9.62, 9.67, 0.0, 1.5, -0.92, -0.88, WALNUT)
	b(8.95, 9.72, 0.72, 1.62, -0.9, -0.85, REDC)
	_labels["board"] = _label("一楼前厅\n新婚之喜", Vector3(9.335, 1.18, -0.84), 0.0041, Color("#ffe2a0"))
	(_labels.board as Label3D).line_spacing = 6
	# 停着的小轿车，车头扎着红绸花
	sedan(Vector3(1.0, 0.0, -2.0), Color("#1f2129"))
	ell(Vector3(3.36, 0.86, -2.0), Vector3(0.1, 0.22, 0.24), REDC, 10, 7)
	for s in [-1.0, 1.0]:
		ell(Vector3(3.2, 1.0, -2.0 + s * 0.3), Vector3(0.13, 0.07, 0.17), REDC.lightened(0.08), 9, 6)
	rod([Vector3(3.2, 0.98, -2.0), Vector3(2.0, 1.04, -1.5), Vector3(1.4, 1.02, -1.25)], 0.03, REDC, 5)
	# 地上放过的炮仗皮
	for i in 60:
		var x := _rng.randf_range(2.4, 9.8)
		bc("flat", Vector3(x, 0.006, _rng.randf_range(-1.0, 0.7)), Vector3(0.06, 0.006, 0.03), _rng.randf() * 3.0, 0.0, REDC if i % 4 else GOLD)
	globe_lamp(Vector3(-1.4, 0.0, -1.0), 3.2)


func _basket(at: Vector3) -> void:
	lathe(at, [[0.2, 0.0], [0.13, 0.35], [0.12, 0.6], [0.26, 0.85]], WOOD_L, 12)
	for i in 26:
		var a := i * 2.4
		var q := 0.36 * sqrt(i / 26.0)
		ell(at + Vector3(cos(a) * q, 1.28 - q * 0.9 + 0.1 * (i % 2), sin(a) * q * 0.7 + 0.05), Vector3.ONE * 0.085, [REDC, Color("#f2b8c4"), GOLD, CREAM][i % 4], 7, 5)
	for i in 9:
		var a := TAU * i / 9.0
		ell(at + Vector3(cos(a) * 0.38, 0.92, sin(a) * 0.28), Vector3(0.12, 0.05, 0.07), Color("#4f7f4c"), 7, 4)
	b(at.x - 0.05, at.x + 0.05, 0.3, 0.85, at.z + 0.26, at.z + 0.27, REDC)


# ---------------------------------------------------------------- 前厅

func _shell() -> void:
	bx("carpet", IN_L, KIT, -0.05, 0.0, ZB, ZF)
	bx("tile_f", KIT, W, -0.05, 0.0, ZB, ZF)
	bx("brick_grey", IN_L, W + 0.35, -1.3, -0.05, -2.0, ZF - 0.02)
	bx("cream", IN_L, KIT, 0.0, CEIL, ZB - 0.3, ZB)
	bx("tile_w", KIT, W, 0.0, CEIL, ZB - 0.3, ZB)
	# 门厅那堵墙：上头封着，下头通着
	bx(ns("cream"), IN_L, IN_L + 0.25, 2.9, CEIL + 0.3, ZB, ZF)
	bx(ns("cream"), IN_L, IN_L + 0.25, 0.0, CEIL, ZB, -1.9)
	bx(ns("granite"), W, W + 0.35, -0.3, CEIL + 0.5, ZB - 0.3, ZF)
	bx(ns("c"), IN_L, W + 0.35, CEIL, CEIL + 0.3, ZB, ZF, CREAM.darkened(0.12))
	# 前厅后厨当中那堵墙：前厅这面贴木头，后厨那面贴瓷砖
	bx(ns("c"), KIT - 0.12, KIT, 0.0, CEIL, ZB, -1.7, WALNUT)
	bx(ns("tile_w"), KIT, KIT + 0.12, 0.0, CEIL, ZB, -1.7)
	bx(ns("c"), KIT - 0.12, KIT + 0.12, 2.5, CEIL, -1.7, ZF, WALNUT)
	b(KIT - 0.16, KIT + 0.16, 0.0, 2.5, -1.78, -1.68, GOLD.darkened(0.25))
	# 木墙裙、金线
	b(IN_L, KIT, 0.0, 1.05, ZB, ZB + 0.05, WALNUT)
	b(IN_L, KIT, 1.05, 1.13, ZB, ZB + 0.08, GOLD)
	b(IN_L, KIT, CEIL - 0.42, CEIL - 0.34, ZB, ZB + 0.12, GOLD)
	for i in 13:
		f(IN_L + 0.3 + i * 1.14, IN_L + 1.14 + i * 1.14, 0.16, 0.92, ZB + 0.052, WALNUT.lightened(0.09))
	# 吊灯
	for x in [13.6, 21.6]:
		rod([Vector3(x, CEIL, -2.6), Vector3(x, 4.1, -2.6)], 0.016, GOLD, 5)
		for k in 3:
			lathe(Vector3(x, 3.5 + k * 0.2, -2.6), [[0.8 - k * 0.2, 0.0], [0.83 - k * 0.2, 0.05], [0.78 - k * 0.2, 0.1]], GOLD, 18)
			for i in 18 - k * 4:
				var a := TAU * i / (18.0 - k * 4)
				ell(Vector3(x + cos(a) * (0.8 - k * 0.2), 3.44 + k * 0.2, -2.6 + sin(a) * (0.8 - k * 0.2)), Vector3(0.036, 0.075, 0.036), Color("#fff1cf"), 6, 4, "glow")
	# 拉花：从吊灯扯到四角
	for e in [[10.6, 13.6], [13.6, 17.6], [17.6, 21.6], [21.6, 24.6]]:
		var pts: Array = []
		for k in 9:
			var t := k / 8.0
			pts.append(Vector3(lerpf(e[0], e[1], t), 4.42 - 0.5 * sin(t * PI), -3.4))
		rod(pts, 0.02, REDC, 4)
		for k in range(1, 8):
			ell(pts[k] as Vector3, Vector3(0.09, 0.09, 0.05), [REDC, GOLD, Color("#e88fa4")][k % 3], 8, 5)


func _stage_wall() -> void:
	# 台子：一级高，红绒幕，当中一个大喜字
	b(15.2, 20.2, 0.0, 0.32, ZB, -3.9, WALNUT)
	b(15.15, 20.25, 0.3, 0.36, ZB, -3.86, REDC)
	drape(15.2, 20.2, 0.36, 4.3, ZB + 0.12, WINE, 18, 1.0, 0.0, 0.07)
	for i in 8:
		prism(arc(15.5 + i * 0.62, 4.32, 0.34, 0.36, 8, PI, TAU), ZB + 0.2, ZB + 0.26, WINE.lightened(0.1))
	b(15.1, 20.3, 4.28, 4.42, ZB + 0.1, ZB + 0.3, GOLD)
	prism(arc(17.7, 2.5, 0.98, 0.98, 26, 0.0, TAU - 0.26), ZB + 0.24, ZB + 0.28, GOLD)
	prism(arc(17.7, 2.5, 0.9, 0.9, 26, 0.0, TAU - 0.26), ZB + 0.28, ZB + 0.31, REDC)
	_label("囍", Vector3(17.7, 2.5, ZB + 0.34), 0.031, Color("#ffd98a"))
	# 话筒、两只音箱
	pole(Vector3(18.7, 0.36, -4.2), 0.018, 1.2, STEEL, 0.018, 6)
	lathe(Vector3(18.7, 0.36, -4.2), [[0.16, 0.0], [0.15, 0.03], [0.03, 0.05]], IRON, 12)
	ell(Vector3(18.7, 1.62, -4.17), Vector3(0.045, 0.07, 0.045), IRON, 8, 6)
	for x in [15.55, 19.85]:
		b(x - 0.24, x + 0.24, 0.36, 1.36, -4.7, -4.3, IRON)
		for y in [0.66, 1.08]:
			prism(arc(x, y, 0.16, 0.16, 14, 0.0, TAU - 0.26), -4.3, -4.28, Color("#6b6660"))
	# 墙上：迎客松一幅，礼账桌
	picture(12.6, 2.35, 2.7, 1.3, ZB + 0.06, GOLD, ["#cfd9cf", "#7f9a86", "#e4d8b4"])
	rod([Vector3(12.9, 1.8, ZB + 0.13), Vector3(12.6, 2.2, ZB + 0.13), Vector3(12.9, 2.5, ZB + 0.13)], 0.04, Color("#5a3e2c"), 6)
	for e in [[12.25, 2.4], [12.55, 2.62], [12.95, 2.7], [13.25, 2.45], [12.75, 2.3]]:
		ell(Vector3(e[0], e[1], ZB + 0.14), Vector3(0.3, 0.09, 0.03), Color("#3f6a4c"), 9, 5)
	b(22.2, 24.2, 0.74, 0.8, -4.9, -4.2, WALNUT)
	drape(22.2, 24.2, 0.02, 0.76, -4.19, REDC, 8, 1.0, 0.0, 0.03)
	b(22.6, 23.0, 0.8, 0.82, -4.7, -4.4, CREAM)
	for i in 5:
		b(23.3 + (i % 3) * 0.2, 23.46 + (i % 3) * 0.2, 0.8 + (i / 3) * 0.02, 0.82 + (i / 3) * 0.02, -4.6, -4.35, REDC)


func _tables() -> void:
	for e in [[12.4, -2.2], [16.6, -2.5], [21.4, -2.2]]:
		_round_table(Vector3(e[0], 0.0, e[1]))


func _round_table(at: Vector3) -> void:
	cyl("c", at + Vector3(0, 0.72, 0), 0.92, 0.92, 0.05, 24, REDC)
	lathe(at + Vector3(0, 0.12, 0), [[0.99, 0.0], [0.95, 0.35], [0.93, 0.65]], REDC, 22)
	cyl("c", at + Vector3(0, 0.77, 0), 0.5, 0.5, 0.045, 20, WALNUT)
	# 一桌菜：整鱼、整鸡、四喜丸子、一盆汤、几只碗碟、一瓶汽水
	ell(at + Vector3(0, 0.86, 0.16), Vector3(0.22, 0.035, 0.09), CREAM, 12, 4)
	ell(at + Vector3(0.02, 0.89, 0.16), Vector3(0.17, 0.04, 0.05), Color("#c8743a"), 10, 6)
	prism([Vector2(0.17, 0.0), Vector2(0.27, 0.05), Vector2(0.27, -0.05)], -0.01, 0.01, Color("#b0602c"), Transform3D(Basis(Vector3.RIGHT, 0.4), at + Vector3(0, 0.9, 0.16)))
	bowl(at + Vector3(-0.24, 0.815, -0.1), 0.15, 0.08, CREAM, Color("#c9a45a"))
	bowl(at + Vector3(0.24, 0.815, -0.12), 0.13, 0.05, CREAM, Color("#7f9a4e"))
	for i in 4:
		ell(at + Vector3(0.0 + (i % 2) * 0.1 - 0.05, 0.86 + (i / 3) * 0.05, -0.27 + (i / 2) * 0.08), Vector3.ONE * 0.05, Color("#8a4a2c"), 8, 6)
	for i in 8:
		var a := TAU * i / 8.0 + 0.2
		var p := at + Vector3(cos(a) * 0.73, 0.77, sin(a) * 0.73)
		lathe(p, [[0.09, 0.0], [0.11, 0.015], [0.0, 0.012]], CREAM, 12)
		bowl(p + Vector3(cos(a) * -0.02, 0.014, 0), 0.05, 0.045, CREAM)
	lathe(at + Vector3(0.62, 0.77, 0.25), [[0.04, 0.0], [0.045, 0.16], [0.018, 0.23], [0.02, 0.28]], Color("#e8762c"), 8)
	# 椅子：左右各一把露着，后头三把
	for e in [[-1.12, 0.0], [1.12, 0.0], [-0.72, -1.1], [0.0, -1.3], [0.72, -1.1]]:
		var c := at + Vector3(e[0], 0.0, e[1])
		b(c.x - 0.2, c.x + 0.2, 0.4, 0.46, c.z - 0.2, c.z + 0.2, WINE)
		legs(c.x - 0.2, c.x + 0.2, c.z - 0.2, c.z + 0.2, 0.4, 0.02, GOLD.darkened(0.2))
		if absf(e[1]) < 0.1:
			var s := signf(e[0])
			b(c.x + s * 0.2 - 0.02, c.x + s * 0.2 + 0.02, 0.46, 1.02, c.z - 0.19, c.z + 0.19, WINE)
		else:
			b(c.x - 0.19, c.x + 0.19, 0.46, 1.02, c.z - 0.2, c.z - 0.17, WINE)


func _guests() -> void:
	for e in [[15.88, -3.6, "#5f7484", false], [16.6, -3.8, "#b59d78", false], [17.32, -3.6, "#9b4a44", true], [20.68, -3.3, "#54705f", false], [21.4, -3.5, "#c2b194", true], [22.12, -3.3, "#46576e", false]]:
		_sitter(Vector3(e[0], 0.0, e[1]), Color(str(e[2])), Color("#d8d3cc") if e[3] else Color("#2c2629"))
	# 台上的新人
	bystander(Vector3(17.3, 0.36, -4.5), 1.72, Color("#2d3040"), Color("#2d3040"))
	bystander(Vector3(17.95, 0.36, -4.45), 1.62, REDC, REDC, Color("#2c2629"), true)
	for x in [17.22, 17.98]:
		ell(Vector3(x, 1.62, -4.3), Vector3(0.05, 0.05, 0.03), GOLD if x < 17.5 else Color("#f2b8c4"), 7, 5)


## 坐着的客人：只看得见桌子以上
func _sitter(at: Vector3, top: Color, hair: Color) -> void:
	lathe(at + Vector3(0, 0.46, 0), [[0.19, 0.0], [0.2, 0.25], [0.22, 0.5], [0.12, 0.62], [0.05, 0.66]], top, 10)
	for s in [-1.0, 1.0]:
		rod([at + Vector3(s * 0.2, 1.0, 0), at + Vector3(s * 0.27, 0.84, 0.2), at + Vector3(s * 0.12, 0.82, 0.42)], 0.055, top.darkened(0.08), 6)
	ell(at + Vector3(0, 1.26, 0.05), Vector3(0.105, 0.125, 0.105), Color("#e0b496"), 10, 7)
	ell(at + Vector3(0, 1.31, 0.015), Vector3(0.122, 0.12, 0.12), hair, 10, 7)


# ---------------------------------------------------------------- 后厨

func _kitchen() -> void:
	# 墙上：一道黑黄的油烟、排风扇、挂着的勺子铲子、菜单夹子
	f(KIT + 0.3, 30.2, 2.0, 3.4, ZB + 0.004, Color("#c9c4ae"))
	b(KIT + 0.5, 30.0, 2.75, 3.45, ZB, ZB + 1.25, STEEL.darkened(0.15))
	b(KIT + 0.45, 30.05, 2.68, 2.78, ZB, ZB + 1.3, STEEL)
	b(27.0, 27.7, 3.45, CEIL, ZB + 0.2, ZB + 0.9, STEEL.darkened(0.1))
	# 灶台：四个灶眼，两口大锅
	b(KIT + 0.6, 29.9, 0.0, 0.82, ZB, ZB + 1.05, STEEL.darkened(0.08))
	b(KIT + 0.55, 29.95, 0.82, 0.88, ZB, ZB + 1.1, STEEL.lightened(0.12))
	for i in 4:
		var x := 26.2 + i * 1.05
		f(x - 0.42, x + 0.42, 0.14, 0.7, ZB + 1.052, STEEL.darkened(0.2))
		lathe(Vector3(x, 0.88, ZB + 0.6), [[0.26, 0.0], [0.24, 0.07], [0.17, 0.07]], IRON, 14)
		if i in [0, 2]:
			lathe(Vector3(x, 0.98, ZB + 0.6), [[0.1, 0.0], [0.28, 0.08], [0.38, 0.19], [0.36, 0.19], [0.2, 0.08]], Color("#33343a"), 16)
			rod([Vector3(x + 0.34, 1.15, ZB + 0.75), Vector3(x + 0.78, 1.3, ZB + 0.98)], 0.024, WOOD, 6)
		elif i == 1:
			lathe(Vector3(x, 0.98, ZB + 0.6), [[0.28, 0.0], [0.29, 0.42], [0.31, 0.44], [0.27, 0.44]], STEEL.lightened(0.1), 16)
	for i in 3:
		lathe(Vector3(29.35, 0.96 + i * 0.17, ZB + 0.6), [[0.3, 0.0], [0.31, 0.15], [0.29, 0.16]], WOOD_L, 14)
	for i in 6:
		var x := 26.0 + i * 0.36
		rod([Vector3(x, 2.4, ZB + 0.05), Vector3(x, 1.86, ZB + 0.05)], 0.012, STEEL, 4)
		ell(Vector3(x, 1.8, ZB + 0.06), Vector3(0.075, 0.08, 0.03), STEEL if i % 2 else IRON, 9, 6)
	b(25.8, 28.1, 2.38, 2.42, ZB, ZB + 0.05, STEEL)
	# 案板：半扇排骨、葱、一摞切好的，两把刀
	b(26.4, 29.4, 0.74, 0.8, -2.95, -2.3, WOOD_L)
	legs(26.42, 29.38, -2.93, -2.32, 0.74, 0.04, STEEL)
	b(26.42, 29.38, 0.2, 0.24, -2.9, -2.34, STEEL)
	cyl("c", Vector3(27.1, 0.8, -2.62), 0.27, 0.27, 0.1, 16, WOOD)
	for i in 5:
		ell(Vector3(26.98 + i * 0.06, 0.93, -2.62), Vector3(0.028, 0.04, 0.12), Color("#c8584c"), 7, 5)
	r(Vector3(27.42, 0.84, -2.5), Vector3(0.24, 0.11, 0.012), 0.3, 1.2, 0.0, STEEL.lightened(0.2))
	for i in 7:
		rod([Vector3(27.75 + i * 0.03, 0.83, -2.75), Vector3(28.1 + i * 0.03, 0.83, -2.45)], 0.015, Color("#6f9a4e") if i % 3 else CREAM, 5)
	for i in 3:
		bowl(Vector3(28.45 + i * 0.3, 0.8, -2.6), 0.13, 0.07, CREAM, [Color("#c8743a"), Color("#e6b84a"), Color("#7f9a4e")][i])
	for i in 6:
		ell(Vector3(26.7 + i * 0.36, 0.38, -2.6), Vector3(0.17, 0.15, 0.17), Color("#cfe0b8"), 10, 7)
	# 水池：两眼，旁边碗摞得比人高
	b(30.4, 32.6, 0.3, 0.86, -3.5, -2.75, STEEL.darkened(0.05))
	b(30.36, 32.64, 0.84, 0.9, -3.54, -2.71, STEEL.lightened(0.12))
	for x in [30.5, 31.56]:
		f3(x, x + 0.94, -3.42, -2.84, Color("#dcebea"), 0.905)
		for i in 5:
			ell(Vector3(x + 0.18 + i * 0.15, 0.93, -3.1 + 0.12 * (i % 2)), Vector3(0.1, 0.05, 0.09), Color("#f6faf8"), 8, 5)
	legs(30.44, 32.56, -3.48, -2.78, 0.3, 0.04, STEEL)
	for x in [31.0, 32.05]:
		rod([Vector3(x, 0.9, -3.5), Vector3(x, 1.4, -3.5), Vector3(x, 1.42, -3.2), Vector3(x, 1.28, -3.2)], 0.024, STEEL.lightened(0.15), 6)
	for e in [[32.9, 17], [33.22, 12], [30.05, 9]]:
		for i in int(e[1]):
			lathe(Vector3(float(e[0]) + 0.012 * ((i * 7) % 3), 0.62 + i * 0.062, -3.1), [[0.08, 0.0], [0.15, 0.055], [0.14, 0.06]], CREAM if i % 4 else Color("#dbe3e6"), 12)
	b(32.7, 33.45, 0.56, 0.62, -3.35, -2.85, STEEL)
	legs(32.72, 33.43, -3.33, -2.87, 0.56, 0.03, STEEL)
	b(29.85, 30.25, 0.56, 0.62, -3.3, -2.9, STEEL)
	legs(29.86, 30.24, -3.29, -2.91, 0.56, 0.025, STEEL)
	# 墙上的字：手洗干净；挂钟，停在十一点半
	f(30.6, 32.6, 2.2, 2.75, ZB + 0.01, CREAM)
	_label("碗 轻 拿 轻 放", Vector3(31.6, 2.475, ZB + 0.03), 0.0062, REDC)
	prism(arc(33.4, 2.9, 0.26, 0.26, 20, 0.0, TAU - 0.26), ZB, ZB + 0.05, IRON)
	prism(arc(33.4, 2.9, 0.22, 0.22, 20, 0.0, TAU - 0.26), ZB + 0.05, ZB + 0.056, CREAM, Transform3D.IDENTITY, "flat")
	rod([Vector3(33.4, 2.9, ZB + 0.065), Vector3(33.34, 3.04, ZB + 0.065)], 0.01, IRON, 4)
	rod([Vector3(33.4, 2.9, ZB + 0.065), Vector3(33.4, 2.73, ZB + 0.065)], 0.008, IRON, 4)
	# 墙角：员工吃饭的小桌、两只倒扣的汽水箱当凳子；白菜垛、后门
	b(33.7, 34.6, 0.58, 0.62, -2.1, -1.4, WOOD)
	legs(33.72, 34.58, -2.08, -1.42, 0.58, 0.025, WOOD_D)
	bowl(Vector3(33.95, 0.62, -1.7), 0.09, 0.07, CREAM, Color("#f2ead2"))
	bowl(Vector3(34.36, 0.62, -1.7), 0.09, 0.07, CREAM, Color("#f2ead2"))
	bowl(Vector3(34.15, 0.62, -1.9), 0.13, 0.05, STEEL, Color("#b9824f"))
	for x in [33.48, 34.82]:
		b(x - 0.19, x + 0.19, 0.0, 0.36, -1.94, -1.56, Color("#3f7a5c") if x < 34.0 else Color("#b8483c"))
		for k in 2:
			f(x - 0.15, x + 0.15, 0.06 + k * 0.15, 0.15 + k * 0.15, -1.558, Color("#26302c"))
	for i in 11:
		var row := 0 if i < 5 else (1 if i < 9 else 2)
		var k: int = [i, i - 5, i - 9][row]
		ell(Vector3(34.3 + k * 0.32 + row * 0.16, 0.18 + row * 0.27, -4.7), Vector3(0.17, 0.17, 0.24), Color("#cfe0b8") if (i % 2) else Color("#e6ecd0"), 10, 7)
	b(34.1, 35.7, 0.0, 0.06, -5.0, -4.4, WOOD)


## 平放的薄片：水面、桌布
func f3(x0: float, x1: float, z0: float, z1: float, col: Color, y := 0.8) -> void:
	bx("flat", x0, x1, y, y + 0.004, z0, z1, col)


func _fires() -> void:
	for i in [0, 2, 1]:
		var n := Node3D.new()
		n.position = Vector3(26.2 + i * 1.05, 0.92, ZB + 0.6)
		add_child(n)
		_begin()
		for k in 9:
			var a := TAU * k / 9.0
			ell(Vector3(cos(a) * 0.2, 0.05, sin(a) * 0.2), Vector3(0.035, 0.09, 0.035), Color("#ff9a3c") if k % 2 else Color("#ffd36a"), 6, 5, "glow")
		_commit(n, false)
		_flames.append(n)
	puff(Vector3(26.2, 1.2, ZB + 0.7), 5, 1.4, 0.34)
	puff(Vector3(27.25, 1.45, ZB + 0.7), 6, 1.3, 0.3)
	puff(Vector3(31.4, 1.0, -3.0), 4, 0.8, 0.22)


## 弹簧门：两扇，带圆窗；过一会儿有人端着盘子撞开一回
func _swing_door() -> void:
	_door = Node3D.new()
	_door.position = Vector3(KIT, 0.0, -1.68)
	add_child(_door)
	_begin()
	b(-0.03, 0.03, 0.12, 2.3, 0.0, 1.0, Color("#b98a52"))
	b(-0.035, 0.035, 0.12, 0.5, 0.02, 0.98, STEEL)
	b(-0.036, 0.036, 1.05, 1.18, 0.6, 0.94, STEEL)
	ell(Vector3(0.0, 1.62, 0.5), Vector3(0.036, 0.17, 0.17), Color("#cfe3e6"), 6, 14)
	_commit(_door, true)


func tick(delta: float, cam_x: float) -> void:
	super.tick(delta, cam_x)
	_ft += delta
	for i in _flames.size():
		(_flames[i] as Node3D).scale = Vector3(1.0, 0.85 + 0.4 * absf(sin(_ft * 7.0 + i * 1.7)), 1.0)
	if _door != null:
		var t := fmod(_ft, 9.0)
		_door.rotation.y = 0.0 if t > 3.2 else 1.1 * exp(-t * 0.9) * cos(t * 4.2) * minf(t * 6.0, 1.0)


func set_look(p_look: String) -> void:
	super.set_look(p_look)
	if _labels.has("sign"):
		(_labels.sign as Label3D).text = {"middle": "河 口 大 酒 店", "old": "河 口 老 饭 店"}.get(p_look, "河 口 饭 店")


func _far() -> void:
	for i in 5:
		var x := -9.0 + i * 5.2
		var h := 7.0 + 2.6 * ((i * 5) % 3)
		bx("plaster_far", x, x + 4.6, 0.0, h, -30.0, -24.0)
		for j in 4:
			for k in int(h / 2.4):
				bx("glass_far", x + 0.4 + j * 1.05, x + 1.0 + j * 1.05, 0.9 + k * 2.4, 2.1 + k * 2.4, -24.0, -23.95, Color(_rng.randf(), _rng.randf(), _rng.randf()))
	_tree(Vector3(-2.6, 0.0, -6.0), 1.5, "huai")


func _lights() -> void:
	_add_lamp(Vector3(6.5, 2.9, -1.2), Color(1.0, 0.84, 0.54), 5.4, 1.8, 0.3)
	_add_lamp(Vector3(3.2, 2.4, -1.0), Color(1.0, 0.82, 0.54), 3.4, 1.0)
	for x in [13.6, 21.6]:
		_add_lamp(Vector3(x, 3.2, -1.9), Color(1.0, 0.84, 0.58), 5.6, 1.7, 0.8)
	_add_lamp(Vector3(17.6, 3.0, -3.2), Color(1.0, 0.8, 0.56), 4.6, 1.5, 0.8)
	_add_lamp(Vector3(27.6, 2.5, -3.4), Color(1.0, 0.92, 0.78), 5.0, 1.5, 0.7)
	_add_lamp(Vector3(32.0, 2.8, -1.9), Color(0.94, 0.98, 1.0), 5.4, 1.4, 0.7)
	_add_lamp(Vector3(26.2, 1.4, ZB + 1.4), Color(1.0, 0.6, 0.26), 2.4, 1.6, 0.7)
	(_mat("glass_far") as ShaderMaterial).set_shader_parameter("lit_chance", 0.6)
