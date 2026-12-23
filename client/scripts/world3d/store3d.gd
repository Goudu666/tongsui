extends "res://scripts/world3d/place3d.gd"
## 百货大楼（content/maps/store.yaml，宽 34 米）。
##   0..12 橱窗外头（一溜大玻璃橱窗，里头小火车转着圈跑；看不要钱）、12..26 一楼柜台（布匹、玩具、散装糖，大理石柱子和吊灯）、26..34 冷饮部。

const W := 34.0
const ZF := 1.0
const IN_L := 12.0
const ZB := -5.6
const CEIL := 5.0
const FRONT := -2.2   ## 橱窗的玻璃在哪
const MARBLE := Color("#ebe3d0")
const MARBLE_D := Color("#b9ab8e")
const GREEN := Color("#2f6b5c")
const WINE := Color("#8a2f3c")
const GOLD := Color("#d3a24a")
const CREAM := Color("#f6eedb")

var _trt := 0.0
var _train: Array = []   ## 橱窗里的小火车，一节一节


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 1928
	look = p_look
	_base_mats()
	extra_mats.merge({
		"ashlar": [2, "#c3b799", "#96896c", Vector2(1.1, 0.5), 0.9, 0.7, 0.3, 0.1, 0.0],
		"marble": [2, "#e3d9c0", "#b7a888", Vector2(0.9, 0.9), 0.35, 0.3, 0.1, 0.08, 0.0],
		"checker": [2, "#d9cdb0", "#7d6a56", Vector2(0.55, 0.55), 0.4, 0.3, 0.1, 0.16, 0.0],
		"cream": [6, "#efe6cc", "#000000", Vector2.ONE, 0.9, 0.2, 0.1, 0.03, 0.0],
	})
	open_dry.append(_dry_lo.size())
	_dry(Vector3(IN_L, -0.05, ZB - 0.5), Vector3(W, CEIL, ZF + 0.2))
	open_dry.append(_dry_lo.size())
	_dry(Vector3(0.6, -0.05, -5.0), Vector3(IN_L, 3.6, -1.2))
	_begin()
	_facade()
	part("facade")
	_begin()
	_windows()
	part("windows")
	_toy_train()
	_begin()
	_shell()
	part("shell")
	_begin()
	_counters()
	part("counters")
	_begin()
	_icecream()
	part("icecream")
	_begin()
	crowd(16.0, 17.6, -3.0, 2, 0.3)
	crowd(22.6, 24.6, -3.0, 3, 0.4)
	part("crowd", false)
	_lights()
	set_look(look)
	set_season(season)


# ---------------------------------------------------------------- 门脸和橱窗

func _facade() -> void:
	bx("pavers", -6.0, IN_L, -0.06, 0.0, -6.4, ZF)
	kerb_road(-6.0, IN_L, ZF)
	var z := FRONT
	# 橱窗上头：石头墙，二楼一排拱窗，当中竖着霓虹招牌
	bx("ashlar", 0.4, IN_L + 0.3, 3.3, 8.6, z - 3.4, z - 0.1)
	b(0.2, IN_L + 0.4, 3.25, 3.42, z - 0.12, z + 0.2, MARBLE)
	bx("ashlar", -6.0, 0.4, 0.0, 7.2, z - 4.2, z - 1.8)
	for i in 4:
		var x := -5.4 + i * 1.5
		bx("glass_far", x, x + 0.9, 1.1, 2.7, z - 1.8, z - 1.77, Color(_rng.randf(), _rng.randf(), _rng.randf()))
	for x in [1.7, 4.0, 8.8, 11.0]:
		bx("glass", x - 0.55, x + 0.55, 4.2, 5.6, z - 0.1, z - 0.07, Color(_rng.randf(), 0.5, 0.4))
		prism(arc(x, 5.6, 0.55, 0.5, 12), z - 0.1, z - 0.07, Color("#6f8f96"), Transform3D.IDENTITY, "flat")
		b(x - 0.65, x + 0.65, 4.08, 4.2, z - 0.1, z + 0.08, MARBLE)
		b(x - 0.02, x + 0.02, 4.2, 6.05, z - 0.07, z - 0.03, MARBLE_D)
	# 石柱子把橱窗隔开
	for x in [0.62, 4.42, 8.22, 11.98]:
		b(x - 0.24, x + 0.24, 0.0, 3.3, z - 0.3, z + 0.12, MARBLE)
		b(x - 0.3, x + 0.3, 0.0, 0.4, z - 0.34, z + 0.18, MARBLE_D)
		b(x - 0.3, x + 0.3, 3.0, 3.26, z - 0.34, z + 0.18, GOLD)
	# 雨篷和大字：百货大楼
	b(4.2, 8.4, 3.42, 3.6, z - 0.1, z + 1.1, GREEN)
	b(4.15, 8.45, 3.36, 3.44, z - 0.1, z + 1.15, GOLD)
	for i in 22:
		ell(Vector3(4.26 + i * 0.196, 3.39, z + 1.17), Vector3.ONE * 0.034, Color("#fff0c4"), 6, 4, "glow")
	for i in 4:
		_label("百货大楼"[i], Vector3(4.95 + i * 0.9, 4.0, z + 0.45), 0.0135, Color("#c8302a"))
	for x in [4.6, 5.5, 6.4, 7.3, 8.05]:
		rod([Vector3(x, 3.6, z + 0.42), Vector3(x, 4.4, z + 0.3)], 0.015, IRON, 4)
	# 旋转门：当中一间
	for k in 3:
		var a := 0.5 + TAU * k / 3.0
		bc("glass", Vector3(6.32 + cos(a) * 0.45, 1.3, z - 0.55 + sin(a) * 0.45), Vector3(0.9, 2.3, 0.03), -a, 0.0, Color(0.3, 0.5, 0.6))
		rod([Vector3(6.32 + cos(a) * 0.9, 0.1, z - 0.55 + sin(a) * 0.9), Vector3(6.32 + cos(a) * 0.9, 2.45, z - 0.55 + sin(a) * 0.9)], 0.03, GOLD, 6)
	cyl("c", Vector3(6.32, 0.0, z - 0.55), 1.15, 1.15, 0.05, 22, MARBLE_D)
	cyl("c", Vector3(6.32, 2.5, z - 0.55), 1.15, 1.15, 0.22, 22, GOLD)
	pole(Vector3(6.32, 0.0, z - 0.55), 0.05, 2.5, GOLD, 0.05, 8)
	for p in [[4.66, 5.1], [7.54, 7.98]]:
		b(p[0], p[1], 0.0, 3.0, z - 0.6, z - 0.2, GREEN)
		f(float(p[0]) + 0.06, float(p[1]) - 0.06, 0.4, 2.7, z - 0.2, GREEN.lightened(0.1))
	b(4.66, 7.98, 2.72, 3.25, z - 0.6, z - 0.3, GREEN)
	bx("glow", 4.66, 7.98, 0.0, 2.7, z - 1.9, z - 1.88, Color("#f3d59a"))
	# 门口：两盆万年青
	for x in [4.95, 7.7]:
		lathe(Vector3(x, 0.0, z + 0.55), [[0.2, 0.0], [0.26, 0.4], [0.29, 0.44], [0.0, 0.42]], WINE, 12)
		for k in 7:
			var a := TAU * k / 7.0
			rod([Vector3(x, 0.42, z + 0.55), Vector3(x + cos(a) * 0.16, 0.85, z + 0.55 + sin(a) * 0.1), Vector3(x + cos(a) * 0.36, 0.98, z + 0.55 + sin(a) * 0.2)], 0.028, Color("#4f8a52"), 5)
	globe_lamp(Vector3(0.0, 0.0, -1.4), 3.2)


func _windows() -> void:
	var z := FRONT
	# 三个橱窗：左边小火车，右边人台和大衣，最右一格堆成山的礼盒
	for w in [[0.86, 4.18], [8.46, 11.74]]:
		b(w[0], w[1], 0.0, 0.62, z - 0.24, z, GREEN)
		b(w[0], w[1], 0.62, 0.7, z - 0.3, z + 0.08, GOLD)
		b(w[0], w[1], 2.92, 3.25, z - 0.24, z, GREEN)
		b(w[0], w[1], 0.55, 0.64, z - 2.3, z - 0.24, CREAM)
		b(w[0], w[1], 0.6, 3.0, z - 2.4, z - 2.3, Color("#c8566a") if w[0] < 4.0 else Color("#3f7f78"))
		b(w[0], w[1], 2.94, 3.0, z - 2.3, z - 0.2, CREAM)
		for i in 9:
			ell(Vector3(lerpf(float(w[0]) + 0.15, float(w[1]) - 0.15, i / 8.0), 2.88, z - 0.12), Vector3.ONE * 0.035, Color("#fff0c4"), 6, 4, "glow")
	# 左：雪山、隧道、小房子、一棵圣诞树似的松树、泰迪熊
	for e in [[1.5, 1.05, -1.85, 0.55, "#7fa39a"], [2.3, 1.35, -2.0, 0.6, "#5f8a86"], [3.3, 1.0, -1.9, 0.5, "#7fa39a"]]:
		lathe(Vector3(e[0], 0.64, z + float(e[2])), [[float(e[3]) * 1.3, 0.0], [float(e[3]) * 0.5, float(e[1]) * 0.7], [0.0, float(e[1])]], Color(str(e[4])), 9)
		lathe(Vector3(e[0], 0.64 + float(e[1]) * 0.68, z + float(e[2])), [[float(e[3]) * 0.53, 0.0], [0.0, float(e[1]) * 0.34]], CREAM, 9)
	for e in [[1.25, -1.2, "#d9485f"], [3.75, -1.3, "#e6b84a"], [2.75, -1.45, "#5a86b8"]]:
		b(float(e[0]) - 0.13, float(e[0]) + 0.13, 0.64, 0.88, z + float(e[1]) - 0.1, z + float(e[1]) + 0.1, CREAM)
		prism([Vector2(float(e[0]) - 0.17, 0.88), Vector2(float(e[0]) + 0.17, 0.88), Vector2(e[0], 1.06)], z + float(e[1]) - 0.13, z + float(e[1]) + 0.13, Color(str(e[2])))
	var track: Array = []
	for i in 33:
		var a := TAU * i / 32.0
		track.append(Vector3(2.5 + cos(a) * 1.22, 0.655, z - 1.05 + sin(a) * 0.5))
	rod(track, 0.022, IRON, 4)
	_teddy(Vector3(3.8, 0.64, z - 0.62), Color("#b07a48"), 1.0)
	_teddy(Vector3(1.12, 0.64, z - 0.6), Color("#e6cfa4"), 0.7)
	for i in 3:
		rod([Vector3(1.6 + i * 0.85, 2.94, z - 0.9), Vector3(1.6 + i * 0.85, 2.35 - 0.1 * (i % 2), z - 0.9)], 0.005, IRON, 3)
		_plane(Vector3(1.6 + i * 0.85, 2.3 - 0.1 * (i % 2), z - 0.9), [Color("#d9485f"), Color("#e6b84a"), Color("#3f8a7a")][i])
	# 右：两个人台，一件大衣一条裙子；礼盒
	for e in [[9.05, "#c24a3e", true], [10.0, "#3c4f73", false]]:
		var x: float = e[0]
		pole(Vector3(x, 0.64, z - 1.2), 0.025, 0.75, GOLD, 0.025, 6)
		lathe(Vector3(x, 0.64, z - 1.2), [[0.2, 0.0], [0.18, 0.04], [0.02, 0.06]], GOLD, 12)
		if e[2]:
			lathe(Vector3(x, 1.2, z - 1.2), [[0.36, 0.0], [0.2, 0.55], [0.25, 0.85], [0.2, 1.05], [0.07, 1.12], [0.06, 1.2]], Color(str(e[1])), 14)
			b(x - 0.21, x + 0.21, 1.72, 1.78, z - 1.42, z - 0.98, GOLD)
		else:
			lathe(Vector3(x, 1.1, z - 1.2), [[0.27, 0.0], [0.25, 0.7], [0.27, 0.95], [0.2, 1.15], [0.07, 1.22], [0.06, 1.3]], Color(str(e[1])), 14)
			for k in 4:
				ell(Vector3(x, 1.35 + k * 0.2, z - 0.93), Vector3(0.022, 0.022, 0.014), GOLD, 7, 4)
			b(x + 0.1, x + 0.36, 1.15, 1.42, z - 1.05, z - 0.92, WINE)
	for e in [[10.75, 0.0, 0.5, "#d9485f"], [11.3, 0.0, 0.42, "#e6b84a"], [10.95, 0.5, 0.4, "#3f8a7a"], [11.35, 0.42, 0.3, "#efe6d2"], [11.05, 0.9, 0.28, "#c8566a"]]:
		var c := Vector3(e[0], 0.64 + float(e[1]) + float(e[2]) * 0.5, z - 1.0)
		bc("c", c, Vector3(e[2], e[2], e[2]), 0.2, 0.0, Color(str(e[3])))
		bc("c", c, Vector3(float(e[2]) * 0.16, float(e[2]) * 1.02, float(e[2]) * 1.02), 0.2, 0.0, CREAM)
	for i in 2:
		b(8.75 + i * 0.4, 9.0 + i * 0.4, 0.64, 0.75, z - 0.6, z - 0.36, [WINE, IRON][i])
	# 玻璃上贴的字，和玻璃上两小片手印（谁贴着看的）
	_label("新 到 玩 具", Vector3(2.5, 2.6, z + 0.02), 0.0052, Color("#fff3d6"))
	_label("冬 装 上 市", Vector3(9.6, 2.6, z + 0.02), 0.0052, Color("#fff3d6"))
	for x in [2.2, 2.42]:
		ell(Vector3(x, 1.12, z + 0.02), Vector3(0.05, 0.06, 0.002), Color("#e9f0ee"), 9, 4, "flat")
	bystander(Vector3(3.55, 0.0, z + 0.5), 1.02, Color("#5a86b8"), Color("#4a4650"))


func _teddy(at: Vector3, c: Color, s: float) -> void:
	ell(at + Vector3(0, 0.17, 0) * s, Vector3(0.16, 0.18, 0.13) * s, c, 11, 7)
	ell(at + Vector3(0, 0.44, 0.01) * s, Vector3(0.14, 0.13, 0.12) * s, c, 11, 7)
	ell(at + Vector3(0, 0.41, 0.11) * s, Vector3(0.055, 0.042, 0.03) * s, CREAM, 8, 5)
	for q in [-1.0, 1.0]:
		ell(at + Vector3(q * 0.105, 0.56, 0) * s, Vector3(0.05, 0.05, 0.03) * s, c.darkened(0.1), 7, 5)
		ell(at + Vector3(q * 0.05, 0.47, 0.115) * s, Vector3(0.014, 0.016, 0.01) * s, IRON, 6, 4, "flat")
		ell(at + Vector3(q * 0.17, 0.22, 0.06) * s, Vector3(0.055, 0.1, 0.055) * s, c.darkened(0.06), 7, 5)
		ell(at + Vector3(q * 0.1, 0.05, 0.14) * s, Vector3(0.065, 0.065, 0.09) * s, c.darkened(0.06), 7, 5)


func _plane(at: Vector3, c: Color) -> void:
	ell(at, Vector3(0.24, 0.055, 0.055), c, 10, 6)
	b(at.x - 0.02, at.x + 0.12, at.y + 0.03, at.y + 0.05, at.z - 0.24, at.z + 0.24, CREAM)
	b(at.x - 0.24, at.x - 0.17, at.y + 0.02, at.y + 0.14, at.z - 0.01, at.z + 0.01, CREAM)
	bc("c", at + Vector3(0.25, 0, 0), Vector3(0.012, 0.2, 0.025), 0.0, 0.0, IRON)


func _toy_train() -> void:
	for i in 4:
		_begin()
		var c: Color = [Color("#c8302a"), Color("#e6b84a"), Color("#3f8a7a"), Color("#5a86b8")][i]
		b(-0.15, 0.15, 0.05, 0.1, -0.075, 0.075, IRON)
		if i == 0:
			rod([Vector3(-0.02, 0.17, 0), Vector3(0.16, 0.17, 0)], 0.068, c, 9)
			b(-0.15, -0.02, 0.1, 0.32, -0.075, 0.075, c.darkened(0.12))
			b(-0.17, 0.0, 0.32, 0.345, -0.09, 0.09, IRON)
			lathe(Vector3(0.1, 0.22, 0), [[0.022, 0.0], [0.022, 0.08], [0.036, 0.12]], IRON, 7)
		else:
			b(-0.14, 0.14, 0.1, 0.25, -0.07, 0.07, c)
			b(-0.15, 0.15, 0.25, 0.27, -0.08, 0.08, CREAM)
			for q in [-0.07, 0.07]:
				bx("glow", q - 0.03, q + 0.03, 0.15, 0.22, 0.07, 0.075, Color("#ffe6a8"))
		for q in [-0.09, 0.09]:
			for zz in [-0.075, 0.075]:
				ell(Vector3(q, 0.045, zz), Vector3(0.042, 0.042, 0.012), GOLD, 9, 5)
		var n := Node3D.new()
		add_child(n)
		_commit(n, false)
		_train.append(n)


func tick(delta: float, cam_x: float) -> void:
	super.tick(delta, cam_x)
	_trt += delta
	for i in _train.size():
		var a := -_trt * 0.7 + i * 0.3
		var n: Node3D = _train[i]
		n.position = Vector3(2.5 + cos(a) * 1.22, 0.67, FRONT - 1.05 + sin(a) * 0.5)
		n.rotation.y = atan2(-cos(a) * 0.5, -sin(a) * 1.22) + PI


# ---------------------------------------------------------------- 一楼

func _shell() -> void:
	bx("checker", IN_L, W, -0.05, 0.0, ZB, ZF)
	slab_cut(IN_L, W + 0.3, ZF)
	bx("cream", IN_L, W, 0.0, CEIL, ZB - 0.3, ZB)
	bx(ns("cream"), IN_L, IN_L + 0.3, 2.6, CEIL + 0.4, ZB, ZF)
	bx(ns("cream"), IN_L, IN_L + 0.3, 0.0, CEIL, ZB, -1.6)
	bx(ns("ashlar"), W, W + 0.35, -0.3, CEIL + 0.5, ZB - 0.3, ZF)
	bx(ns("c"), IN_L, W + 0.35, CEIL, CEIL + 0.3, ZB, ZF, CREAM.darkened(0.1))
	b(IN_L, W, 0.0, 1.0, ZB, ZB + 0.03, GREEN)
	b(IN_L, W, 1.0, 1.07, ZB, ZB + 0.06, GOLD)
	b(IN_L, W, CEIL - 0.34, CEIL, ZB, ZB + 0.12, CREAM)
	b(IN_L, W, CEIL - 0.4, CEIL - 0.34, ZB, ZB + 0.16, GOLD)
	# 大理石柱子
	for x in [15.2, 21.4, 26.2]:
		pole(Vector3(x, 0.3, -3.6), 0.27, CEIL - 0.75, MARBLE, 0.24, 16)
		b(x - 0.36, x + 0.36, 0.0, 0.3, -3.96, -3.24, MARBLE_D)
		lathe(Vector3(x, CEIL - 0.5, -3.6), [[0.26, 0.0], [0.4, 0.22], [0.42, 0.4]], GOLD, 16)
	# 吊灯两盏：一层一层的玻璃环
	for x in [16.4, 22.2]:
		rod([Vector3(x, CEIL, -2.2), Vector3(x, 4.1, -2.2)], 0.014, GOLD, 5)
		for k in 3:
			lathe(Vector3(x, 3.62 + k * 0.17, -2.2), [[0.62 - k * 0.17, 0.0], [0.64 - k * 0.17, 0.05], [0.6 - k * 0.17, 0.09]], GOLD, 16)
			for i in 14 - k * 3:
				var a := TAU * i / (14.0 - k * 3)
				ell(Vector3(x + cos(a) * (0.62 - k * 0.17), 3.58 + k * 0.17, -2.2 + sin(a) * (0.62 - k * 0.17)), Vector3(0.036, 0.06, 0.036), Color("#fff1cf"), 6, 4, "glow")


func _counter(x0: float, x1: float, z: float, glass := true) -> void:
	b(x0, x1, 0.0, 0.42 if glass else 0.95, z - 0.55, z, OAKY)
	b(x0 - 0.03, x1 + 0.03, 0.0, 0.1, z - 0.58, z + 0.03, WOOD_D)
	if glass:
		b(x0 + 0.03, x1 - 0.03, 0.42, 0.45, z - 0.52, z - 0.03, CREAM)
		b(x0 + 0.02, x1 - 0.02, 0.45, 0.94, z - 0.54, z - 0.5, Color("#8fa6a2"))
		for x in [x0, x1 - 0.04]:
			b(x, x + 0.04, 0.42, 0.95, z - 0.04, z, GOLD)
	b(x0 - 0.04, x1 + 0.04, 0.95, 1.0, z - 0.58, z + 0.04, GOLD if glass else WOOD_L)


const OAKY := Color("#8a5a3a")


func _counters() -> void:
	# 布匹柜：后头一墙的布卷，柜上一把木尺，扯着半匹花布
	_counter(12.9, 15.6, -3.0, false)
	b(12.6, 15.0, 1.1, 1.16, ZB, ZB + 0.55, OAKY)
	for j in 4:
		b(12.6, 15.0, 1.1 + j * 0.62, 1.15 + j * 0.62, ZB, ZB + 0.55, OAKY)
		if j < 3:
			for i in 9:
				var col := Color(["#c8566a", "#e6b84a", "#3f8a7a", "#5a86b8", "#efe6d2", "#8a5f86", "#d98a5c"][(i * 3 + j * 2) % 7])
				rod([Vector3(12.76 + i * 0.26, 1.27 + j * 0.62, ZB + 0.08), Vector3(12.76 + i * 0.26, 1.27 + j * 0.62, ZB + 0.6)], 0.115, col, 9)
				ell(Vector3(12.76 + i * 0.26, 1.27 + j * 0.62, ZB + 0.61), Vector3(0.035, 0.035, 0.01), CREAM, 7, 4)
	rod([Vector3(13.2, 1.1, -3.3), Vector3(13.95, 1.1, -3.3)], 0.1, Color("#c8566a"), 10)
	drape(13.25, 13.9, 0.45, 1.02, -2.98, Color("#c8566a"), 4, 1.0, 0.0, 0.02)
	b(14.2, 15.2, 1.0, 1.015, -3.2, -3.14, Color("#e6cf8f"))
	bystander(Vector3(14.6, 0.05, -4.1), 1.7, Color("#4a6a8a"), IRON)
	_sign(14.2, "布 匹")
	# 玩具柜：玻璃柜里铁皮青蛙、积木、洋娃娃
	_counter(16.6, 20.6, -3.0)
	for i in 8:
		var x := 16.85 + i * 0.5
		match i % 4:
			0:
				ell(Vector3(x, 0.55, -3.2), Vector3(0.11, 0.08, 0.1), Color("#5f9a4e"), 9, 6)
				for q in [-0.05, 0.05]:
					ell(Vector3(x + q, 0.63, -3.14), Vector3(0.03, 0.035, 0.03), CREAM, 7, 5)
			1:
				for k in 5:
					bc("c", Vector3(x + (k % 3) * 0.09 - 0.09, 0.5 + (k / 3) * 0.09, -3.2), Vector3.ONE * 0.085, 0.1 * k, 0.0, [RED, GOLD, Color("#5a86b8"), GREEN, CREAM][k])
			2:
				lathe(Vector3(x, 0.45, -3.2), [[0.11, 0.0], [0.05, 0.18], [0.03, 0.2]], Color("#e88fa4"), 10)
				ell(Vector3(x, 0.72, -3.2), Vector3(0.06, 0.065, 0.06), Color("#f0c8a8"), 9, 6)
				ell(Vector3(x, 0.755, -3.215), Vector3(0.068, 0.05, 0.062), Color("#8a4a2c"), 9, 6)
			3:
				b(x - 0.12, x + 0.12, 0.5, 0.58, -3.27, -3.15, RED)
				b(x - 0.05, x + 0.07, 0.58, 0.65, -3.25, -3.17, Color("#a9cdd6"))
				for q in [-0.07, 0.07]:
					ell(Vector3(x + q, 0.5, -3.14), Vector3(0.032, 0.032, 0.012), IRON, 8, 4)
	b(16.5, 20.7, 1.1, 1.16, ZB, ZB + 0.5, OAKY)
	for j in 3:
		b(16.5, 20.7, 1.1 + j * 0.86, 1.16 + j * 0.86, ZB, ZB + 0.5, OAKY)
	for i in 6:
		_teddy(Vector3(16.85 + i * 0.68, 1.16, ZB + 0.26), [Color("#b07a48"), CREAM.darkened(0.08), Color("#8a5a3a")][i % 3], 1.05)
	for i in 7:
		var x := 16.85 + i * 0.58
		if i % 2 == 0:
			b(x - 0.2, x + 0.2, 2.02, 2.42, ZB + 0.1, ZB + 0.45, [Color("#d9485f"), Color("#3f8a7a"), Color("#e6b84a"), Color("#5a86b8")][i / 2])
			f(x - 0.13, x + 0.13, 2.1, 2.34, ZB + 0.451, CREAM)
		else:
			ell(Vector3(x, 2.2, ZB + 0.28), Vector3.ONE * 0.18, [RED, Color("#5a86b8"), GOLD][i / 2], 12, 8)
			b(x - 0.17, x + 0.17, 2.18, 2.22, ZB + 0.43, ZB + 0.47, CREAM)
	for i in 3:
		_plane(Vector3(17.4 + i * 1.3, 3.15, ZB + 0.4), [GOLD, Color("#5a86b8"), RED][i])
	bystander(Vector3(18.0, 0.05, -4.1), 1.64, Color("#e6dcc4"), WINE)
	_sign(18.6, "玩 具")
	# 散装糖：一排斜着的玻璃缸，秤
	_counter(21.9, 25.4, -3.0, false)
	for i in 8:
		var x := 22.1 + i * 0.36
		lathe(Vector3(x, 1.0, -3.2), [[0.14, 0.0], [0.165, 0.05], [0.165, 0.28], [0.12, 0.34]], Color(["#e88fa4", "#f2c14e", "#7fb88a", "#e8762c", "#efe6d2", "#c8302a", "#8fb8d4", "#b98ab8"][i]), 12)
		lathe(Vector3(x, 1.34, -3.2), [[0.13, 0.0], [0.13, 0.03], [0.03, 0.06], [0.03, 0.1]], GOLD, 10)
	b(25.0, 25.3, 1.0, 1.08, -3.4, -3.05, GREEN)
	rod([Vector3(25.15, 1.08, -3.22), Vector3(25.15, 1.3, -3.22)], 0.02, IRON, 5)
	prism(arc(25.15, 1.4, 0.15, 0.15, 16, 0.0, TAU - 0.4), -3.24, -3.18, CREAM)
	lathe(Vector3(25.15, 1.08, -3.1), [[0.03, 0.0], [0.16, 0.03]], GOLD, 12)
	b(21.8, 25.5, 1.1, 1.16, ZB, ZB + 0.45, OAKY)
	for j in 3:
		b(21.8, 25.5, 1.1 + j * 0.7, 1.16 + j * 0.7, ZB, ZB + 0.45, OAKY)
		for i in 12:
			var x := 22.0 + i * 0.29
			b(x - 0.11, x + 0.11, 1.16 + j * 0.7, 1.4 + j * 0.7 + 0.08 * ((i + j) % 3), ZB + 0.12, ZB + 0.38, Color(["#d9485f", "#e6b84a", "#efe6d2", "#3f8a7a", "#8a5f86"][(i * 2 + j) % 5]))
	bystander(Vector3(23.6, 0.05, -4.1), 1.6, Color("#efe6d2"), Color("#3f5a7a"))
	_sign(23.6, "糖 果")
	# 门里头：一张长条的木头长椅，等大人扯布的孩子坐
	for i in 4:
		b(20.7, 22.3, 0.4, 0.43, -1.9 + i * 0.09, -1.84 + i * 0.09, OAKY)
	for x in [20.8, 22.2]:
		b(x - 0.03, x + 0.03, 0.0, 0.4, -1.88, -1.6, GOLD)


func _sign(x: float, t: String) -> void:
	for q in [-0.55, 0.55]:
		rod([Vector3(x + q, CEIL - 0.4, -3.1), Vector3(x + q, 3.75, -3.1)], 0.008, GOLD, 3)
	b(x - 0.72, x + 0.72, 3.35, 3.76, -3.13, -3.07, WINE)
	b(x - 0.76, x + 0.76, 3.31, 3.36, -3.15, -3.05, GOLD)
	_label(t, Vector3(x, 3.555, -3.06), 0.0088, Color("#ffe6b0"))


func _icecream() -> void:
	# 冷饮部：一道弯吧台、四只高凳，后头一排水龙头和镜子，墙上写着口味
	b(26.8, 31.6, 0.0, 1.05, -3.3, -2.85, Color("#8fc4bc"))
	for i in 12:
		f(26.9 + i * 0.4, 27.1 + i * 0.4, 0.12, 0.95, -2.85, CREAM)
	b(26.7, 31.7, 1.05, 1.12, -3.36, -2.75, MARBLE)
	b(26.7, 31.7, 1.02, 1.05, -3.36, -2.74, GOLD)
	for i in 5:
		var x := 27.35 + i * 0.95
		pole(Vector3(x, 0.04, -2.3), 0.035, 0.66, TIN, 0.035, 8)
		lathe(Vector3(x, 0.0, -2.3), [[0.19, 0.0], [0.17, 0.03], [0.04, 0.06]], TIN, 12)
		lathe(Vector3(x, 0.7, -2.3), [[0.18, 0.0], [0.2, 0.04], [0.19, 0.11], [0.0, 0.13]], Color("#d9485f"), 14)
	# 吧台上：三只高脚杯冰激凌、汽水机、一罐吸管
	for e in [[27.4, "#f6b8c6"], [28.4, "#f3e3b8"], [30.2, "#b98a5c"]]:
		lathe(Vector3(e[0], 1.12, -2.98), [[0.07, 0.0], [0.015, 0.03], [0.015, 0.1], [0.085, 0.22]], Color("#d6e6e6"), 12)
		for k in 3:
			ell(Vector3(float(e[0]) + (k - 1) * 0.05, 1.38 + (0.06 if k == 1 else 0.0), -2.98), Vector3.ONE * 0.065, Color(str(e[1])), 9, 6)
		ell(Vector3(e[0], 1.52, -2.98), Vector3.ONE * 0.026, RED, 7, 5)
	b(29.1, 29.75, 1.12, 1.62, -3.3, -3.0, Color("#c8302a"))
	for q in 3:
		rod([Vector3(29.22 + q * 0.2, 1.5, -3.0), Vector3(29.22 + q * 0.2, 1.48, -2.9), Vector3(29.22 + q * 0.2, 1.38, -2.9)], 0.018, TIN, 5)
	lathe(Vector3(31.2, 1.12, -3.0), [[0.06, 0.0], [0.06, 0.16]], Color("#d6e6e6"), 10)
	for k in 6:
		rod([Vector3(31.2, 1.14, -3.0), Vector3(31.2 + cos(k * 1.05) * 0.06, 1.42, -3.0 + sin(k * 1.05) * 0.05)], 0.008, [RED, CREAM, GREEN][k % 3], 4)
	bystander(Vector3(30.6, 0.05, -4.0), 1.62, CREAM, Color("#8fc4bc"))
	# 后墙：镜子、价目
	b(26.9, 29.6, 1.35, 2.9, ZB, ZB + 0.03, GOLD)
	f(26.98, 29.52, 1.43, 2.82, ZB + 0.03, Color("#b9d2d2"))
	for q in 3:
		r(Vector3(27.5 + q * 0.75, 2.1, ZB + 0.035), Vector3(0.1, 1.2, 0.003), 0.0, 0.0, -0.4, Color("#dcebea"), "flat")
	b(26.9, 29.6, 1.2, 1.26, ZB, ZB + 0.35, OAKY)
	for i in 9:
		lathe(Vector3(27.1 + i * 0.28, 1.26, ZB + 0.2), [[0.05, 0.0], [0.055, 0.2], [0.02, 0.28], [0.024, 0.33]], Color(["#e8762c", "#c8302a", "#7fb88a"][i % 3]), 8)
	b(30.1, 33.0, 1.35, 3.0, ZB, ZB + 0.05, Color("#27424c"))
	var rows := [
		["奶油冰激凌", ["两块", "三块", "八块", "十五", ""]],
		["橘子汽水", ["五毛", "一块", "三块", "五块", ""]],
		["红豆冰棍", ["一毛", "五毛", "两块", "三块", ""]],
		["凉白开", ["不要钱", "不要钱", "不要钱", "不要钱", "不要钱"]],
	]
	for i in 4:
		_label(rows[i][0], Vector3(31.05, 2.76 - i * 0.36, ZB + 0.06), 0.0058, CREAM)
		_tag(rows[i][1], Vector3(32.45, 2.76 - i * 0.36, ZB + 0.06), 0.0058, Color("#ffd98a"))
	b(27.6, 31.0, 3.4, 3.95, ZB + 0.02, ZB + 0.1, WINE)
	_label("冷 饮 部", Vector3(29.3, 3.675, ZB + 0.12), 0.0105, Color("#ffe6b0"))
	neon([Vector3(27.5, 3.32, ZB + 0.12), Vector3(31.1, 3.32, ZB + 0.12)], "neon_a", Color("#ff9ab0"), 0.024)
	neon([Vector3(27.5, 4.03, ZB + 0.12), Vector3(31.1, 4.03, ZB + 0.12)], "neon_a", Color("#ff9ab0"), 0.024)
	# 靠右一张小圆桌，一杯汽水插两根吸管
	for x in [32.6]:
		pole(Vector3(x, 0.0, -1.9), 0.04, 0.72, TIN, 0.04, 8)
		cyl("c", Vector3(x, 0.72, -1.9), 0.42, 0.42, 0.04, 18, MARBLE)
		cyl("c", Vector3(x, 0.71, -1.9), 0.435, 0.435, 0.03, 18, GOLD)
		for q in [-0.62, 0.62]:
			stool(Vector3(x + q, 0.0, -1.75), 0.45, 0.16, Color("#d9485f"))
		lathe(Vector3(x, 0.76, -1.9), [[0.05, 0.0], [0.015, 0.03], [0.015, 0.09], [0.075, 0.2]], Color("#d6e6e6"), 12)
		for zz in [-0.04, 0.05]:
			rod([Vector3(x + zz, 0.9, -1.9), Vector3(x + zz * 3.0, 1.14, -1.88)], 0.008, RED if zz < 0.0 else Color("#3f8a7a"), 4)


func _lights() -> void:
	_add_lamp(Vector3(2.5, 2.7, FRONT - 0.7), Color(1.0, 0.86, 0.6), 3.4, 1.7, 0.7)
	_add_lamp(Vector3(10.1, 2.7, FRONT - 0.7), Color(1.0, 0.86, 0.6), 3.4, 1.7, 0.7)
	_flood(Vector3(6.3, 3.0, -1.0), Color(1.0, 0.84, 0.56), 6.4, 1.6)
	_add_lamp(Vector3(2.5, 2.2, -1.2), Color(1.0, 0.84, 0.56), 3.0, 1.1)
	for x in [14.2, 18.4, 23.6]:
		_add_lamp(Vector3(x, 3.4, -2.6), Color(1.0, 0.87, 0.64), 5.4, 1.5, 0.6)
	_add_lamp(Vector3(29.2, 3.2, -3.2), Color(1.0, 0.86, 0.7), 5.0, 1.5, 0.6)
	_add_lamp(Vector3(32.4, 2.8, -1.6), Color(1.0, 0.86, 0.66), 3.6, 1.2, 0.5)
	(_mat("glass_far") as ShaderMaterial).set_shader_parameter("lit_chance", 0.6)
