extends "res://scripts/world3d/place3d.gd"
## 小院（content/maps/nook.yaml，宽 25.6 米）：三十岁租房、两家合住的人住的地方，车铺后头。
##   0..8 左屋、8..17.6 院子（水龙头、院门、公用的灶）、17.6..25.6 右屋（左屋翻过来的）。
## 和大杂院分开：地方一样小，但是是自己挑的、自己收拾的。白墙刷了一圈薄荷绿的墙裙，窗台上有花，
## 两间屋的门脸对脸，一根晾衣绳从这家窗台拴到那家窗台。

const W := 25.6
const ROOM := 8.0
const ZB := -2.4
const ZF := 1.0
const EAVE := 2.86
const GATE := 12.8
const MINT := Color("#86ab97")
const CREAM := Color("#f1e8d5")


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 1230
	look = p_look
	_base_mats()
	extra_mats.merge({
		"white": [6, "#e9dfca", "#000000", Vector2.ONE, 0.92, 0.35, 0.28, 0.06, 0.0],
		"boards": [10, "#a37a50", "#7b5838", Vector2(0.14, 1.0), 0.7, 0.8, 0.2, 0.14, 0.0],
		"redbrick": [1, "#9c6350", "#c3ac96", Vector2(0.24, 0.065), 0.9, 1.0, 0.5, 0.18, 0.0],
		"courtbrick": [2, "#a08f7e", "#6f6257", Vector2(0.24, 0.12), 0.9, 1.0, 0.5, 0.16, 0.0],
		"rooftile": [11, "#66605f", "#000000", Vector2(0.2, 0.26), 0.8, 1.2, 0.3, 0.12, 0.0],
	})
	for x in [0.0, W - ROOM]:
		open_dry.append(_dry_lo.size())
		_dry(Vector3(x, -0.05, ZB - 0.3), Vector3(x + ROOM, EAVE + 0.05, ZF + 0.2))
	_begin()
	bx("courtbrick", ROOM, W - ROOM, -0.06, 0.0, -9.0, ZF)
	kerb_road(ROOM, W - ROOM, ZF)
	_court()
	part("court")
	_begin()
	_far()
	part("far", false)
	for role in ["qing", "mei"]:
		_home(role)
	_lines()
	_lights()
	set_look(look)
	_props_in(["winter"], [["snow_heap", Vector3(11.5, 0, -2.3), 0.0, 0.7], ["coal_stack", Vector3(16.95, 0, -2.0), 0.0, 0.7]], [[9.2, 16.4, 0.5]])
	set_season(season)


# ---------------------------------------------------------------- 屋里

func _home(role: String) -> void:
	var root := Node3D.new()
	root.name = "home_" + role
	add_child(root)
	if role == "mei":
		root.position.x = W
		root.scale.x = -1.0
	var acc := Color("#3f8d7d") if role == "qing" else Color("#c4566c")
	var soft := acc.lerp(CREAM, 0.55)
	_begin()
	wall("white", 0.0, ROOM, 0.0, EAVE, ZB, 0.22, [Rect2(3.1, 1.12, 1.5, 1.2)])
	# 墙裙：薄荷绿，压一道白线；踢脚
	b(0.0, ROOM, 0.0, 0.92, ZB, ZB + 0.018, MINT)
	b(0.0, ROOM, 0.92, 0.955, ZB, ZB + 0.03, CREAM)
	b(0.0, ROOM, 0.0, 0.1, ZB, ZB + 0.035, WOOD)
	bx(ns("redbrick"), -0.25, 0.0, 0.0, EAVE + 0.4, ZB - 0.2, ZF)
	bx(ns("white"), 0.0, 0.02, 0.0, EAVE, ZB, ZF)
	b(0.02, 0.035, 0.0, 0.92, ZB, ZF, MINT)
	bx("boards", 0.0, ROOM, -0.03, 0.0, ZB, ZF)
	bx("redbrick", 0.0, ROOM, -1.3, -0.03, ZB, ZF - 0.02)
	# 房梁、吊顶的边
	for i in 5:
		b(0.7 + i * 1.65, 0.84 + i * 1.65, EAVE - 0.14, EAVE, ZB, ZF - 0.05, WOOD)

	# 窗：窗台上两盆花，窗帘撩在两边
	b(3.02, 4.68, 1.05, 1.12, ZB - 0.05, ZB + 0.18, CREAM)
	for x in [3.1, 3.83, 4.55]:
		b(x, x + 0.05, 1.12, 2.32, ZB - 0.09, ZB - 0.02, CREAM)
	for y in [1.12, 1.82, 2.27]:
		b(3.1, 4.6, y, y + 0.05, ZB - 0.09, ZB - 0.02, CREAM)
	bx("glass", 3.13, 4.57, 1.15, 2.3, ZB - 0.13, ZB - 0.11, Color(0.7, 0.4, 0.3))
	rod([Vector3(2.86, 2.46, ZB + 0.1), Vector3(4.84, 2.46, ZB + 0.1)], 0.014, BRASS, 6)
	drape(2.88, 3.3, 0.98, 2.44, ZB + 0.11, soft, 5, 0.72, -0.5, 0.05)
	drape(4.4, 4.82, 0.98, 2.44, ZB + 0.11, soft, 5, 0.72, 0.5, 0.05)
	prop("pot_flower", Vector3(3.46, 1.12, ZB + 0.08), 0.0, 0.55)
	prop("pothos", Vector3(4.24, 1.12, ZB + 0.08), 0.4, 0.5)

	# 床：一米五的木头床，床头板，格子被
	b(0.14, 0.22, 0.0, 1.08, -2.2, -0.72, WOOD)
	b(0.22, 2.42, 0.2, 0.34, -2.2, -0.74, WOOD)
	b(2.36, 2.44, 0.0, 0.62, -2.2, -0.72, WOOD)
	b(0.24, 2.35, 0.34, 0.5, -2.18, -0.76, CREAM)
	b(0.86, 2.35, 0.5, 0.58, -2.17, -0.73, soft)
	b(0.86, 2.35, 0.24, 0.58, -0.75, -0.725, soft)
	for i in 5:
		b(0.98 + i * 0.29, 1.04 + i * 0.29, 0.24, 0.584, -0.728, -0.72, acc)
		b(0.98 + i * 0.29, 1.04 + i * 0.29, 0.58, 0.584, -2.17, -0.725, acc)
	for i in 3:
		b(0.86, 2.35, 0.58, 0.585, -2.0 + i * 0.45, -1.94 + i * 0.45, acc)
	b(0.86, 1.02, 0.58, 0.61, -2.17, -0.74, CREAM)
	for z in [-1.86, -1.12]:
		ell(Vector3(0.52, 0.57, z), Vector3(0.2, 0.09, 0.29), CREAM if z < -1.5 else soft.lightened(0.3), 14, 7)
	# 床头墙上：两张照片拴在一根绳上、一盏小壁灯
	_wire(Vector3(0.5, 1.98, ZB + 0.03), Vector3(2.3, 1.98, ZB + 0.03), 0.09)
	for i in 5:
		var px := 0.68 + i * 0.33
		var py := 1.93 - 0.09 * (1.0 - pow((px - 1.4) / 0.9, 2.0))
		r(Vector3(px, py - 0.13, ZB + 0.035), Vector3(0.2, 0.25, 0.006), 0.0, 0.0, 0.05 * (i % 3 - 1), CREAM, "flat")
		r(Vector3(px, py - 0.115, ZB + 0.04), Vector3(0.16, 0.16, 0.006), 0.0, 0.0, 0.05 * (i % 3 - 1), [Color("#7fa3b5"), Color("#d9a066"), acc, Color("#8d9b63"), Color("#b58ba0")][i], "flat")
	# 床头柜、台灯、一杯水
	b(2.52, 2.9, 0.0, 0.5, -2.28, -1.9, WOOD_L)
	f(2.56, 2.86, 0.27, 0.45, -1.895, WOOD_L.darkened(0.18))
	cyl("c", Vector3(2.71, 0.36, -1.89), 0.02, 0.02, 0.02, 8, BRASS)
	lathe(Vector3(2.71, 0.5, -2.1), [[0.08, 0.0], [0.02, 0.03], [0.02, 0.24]], BRASS, 10)
	lathe(Vector3(2.71, 0.7, -2.1), [[0.14, 0.0], [0.09, 0.16]], Color("#ffe2b0"), 14, "glow")
	# 地上一块编织毯
	for i in 7:
		b(0.9 + i * 0.24, 1.14 + i * 0.24, 0.0, 0.012, -0.5, 0.25, [acc, CREAM, soft, Color("#c79a48")][i % 4])

	# 书桌：对着窗，台灯、摊开的本子；墙上一块软木板钉着单子
	b(3.2, 4.42, 0.7, 0.74, -2.2, -1.6, WOOD_L)
	legs(3.22, 4.4, -2.18, -1.62, 0.7, 0.03, WOOD_L.darkened(0.25))
	b(4.04, 4.4, 0.42, 0.7, -2.15, -1.64, WOOD_L.darkened(0.1))
	stool(Vector3(3.62, 0.0, -1.34), 0.44, 0.17, WOOD_L)
	b(3.56, 3.9, 0.74, 0.752, -1.92, -1.7, CREAM)
	b(3.725, 3.735, 0.752, 0.756, -1.92, -1.7, Color("#9a8d78"))
	book_pile(Vector3(3.36, 0.74, -2.02), ["#3f8d7d", "#c4566c", "#d9c9a5"], 0.22)
	rod([Vector3(4.24, 0.74, -2.05), Vector3(4.28, 1.0, -2.1), Vector3(4.12, 1.14, -1.98)], 0.014, IRON, 6)
	lathe(Vector3(4.08, 1.02, -1.95), [[0.11, 0.0], [0.035, 0.11]], acc, 14)
	b(4.84, 5.42, 1.3, 1.78, ZB, ZB + 0.02, Color("#b98f5c"))
	for i in 5:
		r(Vector3(4.95 + (i % 3) * 0.17, 1.65 - (i / 3) * 0.2, ZB + 0.026), Vector3(0.13, 0.16, 0.004), 0.0, 0.0, 0.08 * (i % 3 - 1), [CREAM, Color("#e6cf7a"), Color("#a9c4c9"), Color("#e8b9a8"), CREAM][i], "flat")

	# 饭桌：小圆桌铺着格子布，两把椅子，一碗一碟
	cyl("c", Vector3(6.2, 0.7, -1.6), 0.52, 0.52, 0.035, 26, WOOD_L)
	cyl("c", Vector3(6.2, 0.735, -1.6), 0.5, 0.5, 0.008, 26, CREAM)
	for i in 5:
		var half := sqrt(maxf(0.0, 0.245 - pow(-0.36 + i * 0.18, 2.0)))
		b(6.2 - 0.36 + i * 0.18 - 0.02, 6.2 - 0.36 + i * 0.18 + 0.02, 0.743, 0.746, -1.6 - half, -1.6 + half, acc.lightened(0.2))
	pole(Vector3(6.2, 0.0, -1.6), 0.05, 0.7, WOOD, 0.05, 8)
	for i in 3:
		var a := TAU * i / 3.0 + 0.5
		rod([Vector3(6.2, 0.18, -1.6), Vector3(6.2 + cos(a) * 0.36, 0.0, -1.6 + sin(a) * 0.36)], 0.028, WOOD, 6)
	for s in [-1.0, 1.0]:
		var cx: float = 6.2 + s * 0.8
		b(cx - 0.2, cx + 0.2, 0.41, 0.45, -1.8, -1.4, WOOD_L)
		legs(cx - 0.19, cx + 0.19, -1.79, -1.41, 0.41, 0.022, WOOD)
		var bk: float = cx + s * 0.18
		for z in [-1.77, -1.6, -1.43]:
			rod([Vector3(bk, 0.45, z), Vector3(bk + s * 0.05, 0.92, z)], 0.015, WOOD, 6)
		b(bk + s * 0.05 - 0.02, bk + s * 0.05 + 0.02, 0.84, 0.95, -1.8, -1.4, WOOD_L)
	bowl(Vector3(5.98, 0.746, -1.42), 0.08, 0.065, CREAM, Color("#f6efe0"))
	bowl(Vector3(6.42, 0.746, -1.42), 0.08, 0.065, CREAM, Color("#f6efe0"))
	bowl(Vector3(6.2, 0.746, -1.62), 0.125, 0.05, Color("#8fb0bd"), Color("#c9693e"))
	bowl(Vector3(6.38, 0.746, -1.84), 0.1, 0.045, Color("#8fb0bd"), Color("#7f9a4e"))
	lathe(Vector3(5.96, 0.746, -1.84), [[0.04, 0.0], [0.05, 0.08], [0.025, 0.16], [0.03, 0.19]], acc, 12)
	for i in 3:
		rod([Vector3(5.96, 0.92, -1.84), Vector3(5.92 + i * 0.05, 1.12 + 0.03 * (i % 2), -1.86)], 0.007, Color("#5d7a4a"), 4)
		ell(Vector3(5.92 + i * 0.05, 1.14 + 0.03 * (i % 2), -1.86), Vector3(0.035, 0.03, 0.035), [RED, Color("#e8b04a"), CREAM][i], 8, 5)

	# 碗柜和门边：衣架上一件外套、一把伞，门里头一双拖鞋
	b(5.6, 6.8, 1.62, 1.66, ZB, ZB + 0.26, WOOD_L)
	for x in [5.66, 6.7]:
		prism([Vector2(x, 1.62), Vector2(x + 0.04, 1.62), Vector2(x + 0.04, 1.44), Vector2(x, 1.44)], ZB, ZB + 0.18, WOOD)
	for i in 4:
		bowl(Vector3(5.8 + i * 0.2, 1.66, ZB + 0.13), 0.075, 0.06, [CREAM, Color("#8fb0bd"), soft, CREAM][i])
	thermos(Vector3(6.64, 1.66, ZB + 0.13), acc)
	f(7.0, 7.26, 1.36, 1.78, ZB + 0.02, CREAM)
	f(7.0, 7.26, 1.68, 1.78, ZB + 0.024, RED)
	for i in 9:
		f(7.03 + (i % 3) * 0.075, 7.08 + (i % 3) * 0.075, 1.42 + (i / 3) * 0.08, 1.46 + (i / 3) * 0.08, ZB + 0.024, Color("#8a8070"))
	b(7.35, 7.9, 1.72, 1.77, ZB, ZB + 0.03, WOOD)
	for i in 3:
		rod([Vector3(7.43 + i * 0.19, 1.74, ZB + 0.02), Vector3(7.43 + i * 0.19, 1.7, ZB + 0.1)], 0.012, BRASS, 5)
	drape(7.36, 7.66, 0.98, 1.7, ZB + 0.1, acc.darkened(0.12), 4, 0.8, 0.0, 0.05)
	rod([Vector3(7.8, 1.68, ZB + 0.09), Vector3(7.8, 1.62, ZB + 0.12), Vector3(7.8, 0.98, ZB + 0.09)], 0.03, Color("#c79a48"), 6)
	for x in [7.2, 7.38]:
		ell(Vector3(x, 0.03, -0.62), Vector3(0.06, 0.035, 0.13), soft.darkened(0.1), 10, 5)

	# 门框：木门往外开着，门楣上贴一张福
	b(ROOM - 0.02, ROOM + 0.2, 0.0, EAVE, ZB - 0.2, -1.15, CREAM.darkened(0.08))
	b(ROOM - 0.03, ROOM + 0.21, 0.0, 2.2, -1.15, -1.03, WOOD)
	bx("white", ROOM, ROOM + 0.2, 2.2, EAVE, -1.15, -0.7)   # 过梁只到人身后：再往前，剖开的那一头就横在人头顶上
	b(ROOM - 0.03, ROOM + 0.21, 2.12, 2.22, -1.15, -0.68, WOOD)
	bx("redbrick", ROOM + 0.2, ROOM + 0.24, 0.0, EAVE, -3.2, -1.15)
	_roof(-0.45, ROOM + 0.45)
	bulb(5.2, 2.12, EAVE - 0.05, -1.1, acc)
	part_in(root, "room")

	# 家里有这样东西才摆
	_begin()
	b(4.72, 5.3, 0.0, 0.52, -2.3, -1.92, WOOD_L)
	prop("tv_old", Vector3(5.01, 0.52, -2.1), 0.0, 0.66)
	item("tv", role, root)
	_begin()
	b(5.06, 5.4, 1.96, 1.99, ZB, ZB + 0.22, WOOD)
	b(5.09, 5.37, 1.99, 2.17, ZB + 0.05, ZB + 0.17, Color("#8c5a3c"))
	f(5.11, 5.23, 2.02, 2.14, ZB + 0.171, Color("#d8c79a"))
	item("radio", role, root)
	_begin()
	b(1.0, 2.3, 2.2, 2.23, ZB, ZB + 0.22, WOOD_L)
	book_row(1.05, 2.1, 2.23, ZB + 0.03, 0.24, ["#3f8d7d", "#c4566c", "#d9c9a5", "#6b7c99", "#c79a48"], 0.14)
	item("books", role, root)
	_begin()
	prop("fridge_old", Vector3(7.62, 0.0, -2.05), 0.0, 0.62)
	item("fridge", role, root)


## 瓦顶：檐口一排瓦头，瓦缝里冒两棵草
func _roof(x0: float, x1: float) -> void:
	var y0 := EAVE + 0.06
	var tilt := 0.44
	var run := 2.8
	bc("rooftile", Vector3((x0 + x1) / 2.0, y0 + sin(tilt) * run / 2.0, ZF + 0.15 - cos(tilt) * run / 2.0), Vector3(x1 - x0, 0.1, run), 0.0, tilt)
	bx("c", x0, x1, EAVE - 0.02, EAVE + 0.09, ZF - 0.02, ZF + 0.1, WOOD)
	var x := x0 + 0.12
	while x < x1:
		cyl("c", Vector3(x, EAVE + 0.06, ZF + 0.12), 0.07, 0.07, 0.07, 8, Color("#565150"))
		x += 0.24


# ---------------------------------------------------------------- 院子

func _court() -> void:
	var z := -2.9
	# 后院墙：红砖，压一道瓦；正中一座小门楼，两扇绿门敞着，看得见外头车铺的后墙
	for w: Array in [[ROOM + 0.2, GATE - 0.95], [GATE + 0.95, W - ROOM - 0.2]]:
		bx("redbrick", w[0], w[1], 0.0, 2.05, z - 0.24, z)
		bx("c", float(w[0]), w[1], 2.05, 2.15, z - 0.32, z + 0.08, Color("#565150"))
	for s in [-1.0, 1.0]:
		b(GATE + s * 0.83 - 0.12, GATE + s * 0.83 + 0.12, 0.0, 2.5, z - 0.3, z + 0.06, CREAM.darkened(0.12))
		bx("wood_green", GATE + s * 0.71 - 0.03, GATE + s * 0.71 + 0.03, 0.05, 2.25, z - 0.95, z - 0.2)
		f(GATE + s * 0.83 - 0.085, GATE + s * 0.83 + 0.085, 0.75, 2.05, z + 0.065, RED)
		for k in 4:
			f(GATE + s * 0.83 - 0.045, GATE + s * 0.83 + 0.045, 0.88 + k * 0.29, 1.0 + k * 0.29, z + 0.07, Color("#3a2419"))
	b(GATE - 1.0, GATE + 1.0, 2.36, 2.56, z - 0.3, z + 0.08, WOOD)
	bc("rooftile", Vector3(GATE, 2.74, z + 0.12), Vector3(2.5, 0.09, 0.85), 0.0, 0.42)
	bc("rooftile", Vector3(GATE, 2.74, z - 0.56), Vector3(2.5, 0.09, 0.85), 0.0, -0.42)
	b(GATE - 0.72, GATE + 0.72, 0.0, 0.07, z - 0.3, z + 0.06, Color("#8f8b84"))
	# 门外：窄巷、车铺的后墙、靠着一辆自行车、墙上的旧广告
	bx("asphalt", GATE - 2.4, GATE + 2.4, -0.06, -0.005, -9.0, z - 0.3)
	bx("brick_grey", GATE - 3.0, GATE + 3.0, 0.0, 3.1, -6.2, -5.9)
	f(GATE - 0.5, GATE + 0.42, 1.1, 1.72, -5.89, Color("#d8c79a"))
	_label("补胎打气", Vector3(GATE - 0.04, 1.41, -5.87), 0.0056, Color("#2f4f8a"))
	prop("bicycle", Vector3(GATE + 0.1, 0.0, -5.1), 0.05)

	# 水龙头：水泥池子，瓷砖贴面，铜龙头，一只搪瓷盆
	b(9.45, 10.55, 0.0, 0.62, -2.72, -2.08, Color("#b4aea2"))
	for i in 5:
		for j in 3:
			f(9.48 + i * 0.213, 9.675 + i * 0.213, 0.04 + j * 0.19, 0.215 + j * 0.19, -2.075, Color("#dfe8e2") if (i + j) % 2 else Color("#9cc3b6"))
	b(9.53, 10.47, 0.6, 0.632, -2.66, -2.14, Color("#59666a"))
	pole(Vector3(10.0, 0.6, -2.66), 0.032, 0.58, TIN, 0.032, 8)
	rod([Vector3(10.0, 1.14, -2.66), Vector3(10.0, 1.17, -2.52), Vector3(10.0, 1.12, -2.4), Vector3(10.0, 1.03, -2.39)], 0.026, BRASS, 7)
	b(9.94, 10.06, 1.2, 1.23, -2.54, -2.5, RED)
	bowl(Vector3(10.0, 0.632, -2.38), 0.2, 0.1, CREAM, Color("#a9d0da"))
	for p in [[9.12, -2.3, "#c4566c"], [10.86, -2.3, "#3f8d7d"]]:
		lathe(Vector3(p[0], 0.0, p[1]), [[0.12, 0.0], [0.17, 0.28], [0.18, 0.28], [0.165, 0.26]], Color(str(p[2])), 14)
		rod([Vector3(float(p[0]) - 0.17, 0.27, p[1]), Vector3(float(p[0]) - 0.1, 0.44, p[1]), Vector3(float(p[0]) + 0.1, 0.44, p[1]), Vector3(float(p[0]) + 0.17, 0.27, p[1])], 0.008, IRON, 4)
	# 池子上头一面小镜子、两把牙刷两只缸子
	b(9.56, 9.98, 1.42, 1.86, z, z + 0.03, WOOD_L)
	f(9.6, 9.94, 1.46, 1.82, z + 0.031, Color("#bcd3d6"))
	b(10.08, 10.56, 1.36, 1.39, z, z + 0.16, WOOD_L)
	for i in 2:
		var tc := Color("#3f8d7d") if i == 0 else Color("#c4566c")
		cyl("c", Vector3(10.2 + i * 0.22, 1.39, z + 0.09), 0.045, 0.05, 0.1, 12, tc)
		rod([Vector3(10.2 + i * 0.22, 1.42, z + 0.09), Vector3(10.24 + i * 0.22, 1.6, z + 0.08)], 0.008, CREAM, 4)

	# 公用的灶：披一片铁皮小棚，砖灶台、煤气罐、锅碗瓢盆挂一排
	b(14.6, 16.4, 0.0, 0.78, -2.72, -2.02, CREAM.darkened(0.1))
	for i in 8:
		for j in 3:
			f(14.63 + i * 0.219, 14.835 + i * 0.219, 0.06 + j * 0.235, 0.28 + j * 0.235, -2.015, Color("#e9e2d0") if (i + j) % 2 else Color("#d08a5e"))
	b(14.55, 16.45, 0.78, 0.83, -2.76, -1.97, Color("#8f8b84"))
	b(14.95, 15.65, 0.83, 0.9, -2.6, -2.16, IRON)
	for x in [15.12, 15.48]:
		cyl("c", Vector3(x, 0.9, -2.38), 0.1, 0.1, 0.02, 12, Color("#1f2024"))
	lathe(Vector3(15.12, 0.92, -2.38), [[0.09, 0.0], [0.19, 0.07], [0.215, 0.12], [0.2, 0.11]], Color("#2a2b30"), 16)
	rod([Vector3(15.3, 1.03, -2.3), Vector3(15.58, 1.12, -2.1)], 0.016, WOOD_L, 6)
	lathe(Vector3(15.5, 0.92, -2.4), [[0.13, 0.0], [0.14, 0.14], [0.15, 0.15], [0.1, 0.19], [0.02, 0.21], [0.02, 0.24], [0.0, 0.24]], TIN, 14)
	b(15.8, 16.3, 0.83, 0.86, -2.6, -2.2, WOOD_L)
	for i in 3:
		ell(Vector3(15.9 + i * 0.12, 0.895, -2.4 + 0.05 * (i % 2)), Vector3(0.05, 0.04, 0.05), [RED, Color("#7f9a4e"), RED][i], 10, 6)
	prop("gas_bottle", Vector3(16.75, 0.0, -2.45), 0.0, 0.85)
	b(14.6, 16.4, 1.62, 1.65, z, z + 0.05, WOOD)
	for i in 5:
		var hx: float = 14.75 + i * 0.36
		rod([Vector3(hx, 1.63, z + 0.06), Vector3(hx, 1.36, z + 0.07)], 0.011, TIN, 5)
		if i % 2 == 0:
			cyl("c", Vector3(hx, 1.22, z + 0.07), 0.07, 0.09, 0.1, 12, [TIN, BRASS, Color("#8fb0bd")][i / 2])
		else:
			ell(Vector3(hx, 1.31, z + 0.07), Vector3(0.05, 0.07, 0.015), TIN, 10, 6)
	bc("iron", Vector3(15.5, 2.36, -2.25), Vector3(2.4, 0.045, 1.7), 0.0, 0.16, Color("#a7b0ae"))
	for x in [14.42, 16.58]:
		pole(Vector3(x, 0.0, -1.5), 0.035, 2.2, WOOD, 0.035, 7)

	# 院门左右：花盆排了一溜，一把旧藤椅的位置留给房东（她站着）；墙头趴着猫
	for p in [[11.42, -2.62, "bloom_pink", 0.85], [11.76, -2.5, "bloom_gold", 0.7], [13.98, -2.6, "snake_plant", 0.75], [8.72, -2.5, "monstera", 0.72]]:
		prop(str(p[2]), Vector3(p[0], 0.0, p[1]), 0.3 * float(p[0]), p[3])
	prop("cat_sleep", Vector3(14.15, 2.15, z - 0.1), 0.2)
	# 从墙后头伸进来的一棵树
	_tree(Vector3(11.0, 0.0, -4.4), 1.25, "huai")
	# 电线从门楼牵到两间屋
	for s in [-1.0, 1.0]:
		_wire(Vector3(GATE, 3.0, z), Vector3(GATE + s * 4.5, 3.05, -1.4), 0.22)


## 远处：车铺和河沿街的楼，几户人家的灯
func _far() -> void:
	bx("asphalt", -8.0, W + 8.0, -0.4, -0.08, -60.0, -9.0)
	for p: Array in [[-3.0, 7.5, 9.0, "brick_grey"], [5.5, 5.0, 7.0, "plaster_far"], [15.5, 6.5, 8.4, "brick"], [23.0, 8.0, 6.4, "plaster_far"]]:
		var x0: float = p[0]
		bx(str(p[3]), x0, x0 + float(p[1]), 0.0, p[2], -20.0, -13.0)
		bx("c", x0 - 0.1, x0 + float(p[1]) + 0.1, p[2], float(p[2]) + 0.25, -20.0, -12.9, Color("#6d6660"))
		for i in int(float(p[1]) / 1.5):
			for j in int(float(p[2]) / 2.6):
				bx("glass_far", x0 + 0.45 + i * 1.5, x0 + 1.25 + i * 1.5, 1.0 + j * 2.6, 2.1 + j * 2.6, -13.0, -12.95, Color(_rng.randf(), _rng.randf(), _rng.randf()))
	for p: Array in [[1.0, 13.0, 15.0], [18.0, 15.0, 12.5]]:
		bx("plaster_far", p[0], float(p[0]) + float(p[1]), 0.0, p[2], -46.0, -38.0)
		for i in int(p[1]):
			for j in int(float(p[2]) / 2.8):
				bx("glass_far", float(p[0]) + 0.3 + i, float(p[0]) + 0.85 + i, 1.0 + j * 2.8, 2.2 + j * 2.8, -38.0, -37.95, Color(_rng.randf(), _rng.randf(), _rng.randf()))


func _lines() -> void:
	# 晾衣绳：从这家窗台拴到那家窗台，左边青家的、右边梅家的，中间让出院门
	_begin()
	_wire(Vector3(ROOM + 0.2, 2.5, -1.3), Vector3(W - ROOM - 0.2, 2.5, -1.3), 0.16)
	part("rope")
	var things := [[8.62, "shirt", "#3f8d7d"], [9.25, "pants", "#5b6b82"], [10.95, "towel", "#e3cf9a"], [11.45, "sock", "#e9e2d0"], [11.68, "sock", "#e9e2d0"],
		[14.05, "sock", "#c4566c"], [14.5, "towel", "#a9c4c9"], [16.35, "shirt", "#c4566c"], [16.98, "shirt", "#e9e2d0"]]
	for t: Array in things:
		var u := (float(t[0]) - 8.2) / (W - 2.0 * ROOM - 0.4)
		laundry(Vector3(t[0], 2.5 - 0.64 * u * (1.0 - u), -1.3), t[1], Color(str(t[2])), CREAM)
	# 过年院门挂一对灯笼，夏天院里一张竹躺椅、半个西瓜
	_begin()
	for s in [-1.0, 1.0]:
		rod([Vector3(GATE + s * 0.83, 2.36, -2.8), Vector3(GATE + s * 0.83, 2.2, -2.72)], 0.006, IRON, 4)
		ell(Vector3(GATE + s * 0.83, 2.04, -2.68), Vector3(0.17, 0.15, 0.17), Color("#c8302a"), 14, 8, "ember")
	_season_nodes.append([part("lanterns"), ["winter"]])
	_begin()
	b(12.0, 13.3, 0.34, 0.39, -1.9, -1.4, Color("#c7a56d"))
	legs(12.02, 13.28, -1.88, -1.42, 0.34, 0.022, Color("#9a7d4f"))
	ell(Vector3(12.45, 0.45, -1.62), Vector3(0.17, 0.09, 0.17), Color("#4f7a4a"), 14, 7)
	cyl("flat", Vector3(12.45, 0.47, -1.62), 0.15, 0.15, 0.06, 16, Color("#d9493c"))
	_season_nodes.append([part("bamboo_bed"), ["summer"]])
	puff(Vector3(15.12, 1.06, -2.38), 4, 0.9, 0.1)


func _lights() -> void:
	for x in [5.2, W - 5.2]:
		_flood(Vector3(x, 2.05, -0.2), Color(1.0, 0.8, 0.52), 4.8, 1.35)
	for x in [2.71, W - 2.71]:
		_flood(Vector3(x, 1.25, -1.0), Color(1.0, 0.78, 0.5), 3.4, 1.1)
	for x in [ROOM + 1.3, W - ROOM - 1.3]:
		_flood(Vector3(x, 2.5, 0.1), Color(1.0, 0.8, 0.52), 4.4, 1.0)
	_flood(Vector3(GATE, 2.5, -0.6), Color(1.0, 0.78, 0.5), 6.0, 1.2)
	_add_lamp(Vector3(15.5, 2.0, -1.9), Color(1.0, 0.8, 0.55), 2.6, 1.0)
	(_mat("glass_far") as ShaderMaterial).set_shader_parameter("lit_chance", 0.7)
