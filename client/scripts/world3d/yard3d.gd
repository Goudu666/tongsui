extends "res://scripts/world3d/place3d.gd"
## 大杂院（content/maps/yard.yaml，宽 32.2 米）：最穷的那一档的家和家门外。
##   0..8.2 青家（一间到底的矮瓦房）、8.2..17.2 院子（公用水龙头、晾衣绳、煤棚）、17.2..24 窄胡同、24..32.2 梅家（青家翻过来）。
## 一眼看出穷：房檐压得低，瓦上压着砖头油毡；墙上糊旧报纸，房梁露着，一个光灯泡，漏雨的地方放着盆。

const W := 32.2
const ROOM := 8.2
const ZB := -2.3
const ZF := 1.0
const EAVE := 2.72


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 612
	look = p_look
	_base_mats()
	extra_mats.merge({
		"news": [6, "#ddd0b0", "#000000", Vector2.ONE, 0.95, 0.3, 0.62, 0.1, 0.0],
		"mud": [6, "#a8977c", "#000000", Vector2.ONE, 0.95, 0.5, 0.7, 0.1, 0.0],
		"dirt": [2, "#8a7a66", "#6b5d4d", Vector2(0.26, 0.13), 0.95, 0.8, 0.5, 0.16, 0.0],
		"yard_ground": [2, "#9a8b76", "#75685a", Vector2(0.3, 0.15), 0.95, 0.8, 0.5, 0.18, 0.0],
		"oldbrick": [1, "#7d7468", "#a89c8a", Vector2(0.24, 0.065), 0.9, 1.0, 0.6, 0.2, 0.0],
		"rooftile": [11, "#5e5a58", "#000000", Vector2(0.2, 0.26), 0.8, 1.2, 0.3, 0.12, 0.0],
	})
	for x in [0.0, W - ROOM]:
		open_dry.append(_dry_lo.size())
		_dry(Vector3(x, -0.05, ZB - 0.3), Vector3(x + ROOM, EAVE + 0.05, ZF + 0.2))
	_begin()
	_ground()
	_court()
	_lane()
	part("yard")
	_begin()
	_far()
	part("far", false)
	for role in ["qing", "mei"]:
		_home(role)
	_lines()
	_lights()
	set_look(look)
	_props_in(["winter"], [["coal_stack", Vector3(15.9, 0, -1.9), 0.0, 0.8], ["snow_heap", Vector3(19.3, 0, -1.5), 0.0, 0.75]], [[9.4, 16.8, 0.5], [22.8, 18.0, 0.7]])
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
	# 墙：下半截泥灰，上半截糊旧报纸；一扇小窗，破的那格糊着塑料布
	wall("news", 0.0, ROOM, 0.0, EAVE, ZB, 0.22, [Rect2(3.75, 1.2, 1.15, 0.95)])
	bx("mud", 0.0, ROOM, 0.0, 0.62, ZB, ZB + 0.02)
	bx(ns("oldbrick"), -0.25, 0.0, 0.0, EAVE + 0.4, ZB - 0.2, ZF)
	bx(ns("news"), 0.0, 0.02, 0.0, EAVE, ZB, ZF)
	bx("dirt", 0.0, ROOM, -0.03, 0.0, ZB, ZF)
	bx("oldbrick", 0.0, ROOM, -1.3, -0.03, ZB, ZF - 0.02)
	# 糊墙的报纸：一张张的边、几块大标题、两张旧年画
	for i in 17:
		var nx := 0.1 + 0.62 * (i % 9) + _rng.randf() * 0.1
		var ny := 0.72 + 0.62 * (i / 9) + _rng.randf() * 0.3
		if nx > 3.2 and nx < 5.0 and ny > 0.75:
			continue
		var pc := PAPER_C.darkened(0.0 + 0.12 * _rng.randf())
		f(nx, nx + 0.44, ny, ny + 0.56, ZB, pc)
		f(nx + 0.04, nx + 0.3, ny + 0.47, ny + 0.51, ZB + 0.004, Color("#5b5348"))
		for k in 5:
			f(nx + 0.04, nx + 0.19, ny + 0.06 + k * 0.075, ny + 0.075 + k * 0.075, ZB + 0.004, Color("#9a8d78"))
			f(nx + 0.23, nx + 0.4, ny + 0.06 + k * 0.075, ny + 0.075 + k * 0.075, ZB + 0.004, Color("#9a8d78"))
	# 窗：木框，一格糊塑料布，一格贴着胶条
	b(3.68, 4.97, 1.13, 1.2, ZB - 0.05, ZB + 0.08, WOOD)
	for x in [3.75, 4.3, 4.86]:
		b(x, x + 0.045, 1.2, 2.15, ZB - 0.08, ZB - 0.02, WOOD)
	for y in [1.2, 1.66, 2.11]:
		b(3.75, 4.9, y, y + 0.045, ZB - 0.08, ZB - 0.02, WOOD)
	bx("glass", 3.78, 4.88, 1.22, 2.13, ZB - 0.12, ZB - 0.1, Color(0.9, 0.2, 0.3))
	f(4.33, 4.87, 1.7, 2.12, ZB - 0.07, Color("#c9cfc4"))
	r(Vector3(4.03, 1.45, ZB - 0.06), Vector3(0.5, 0.03, 0.004), 0.0, 0.0, 0.7, Color("#e4d8b4"), "flat")
	r(Vector3(4.03, 1.45, ZB - 0.055), Vector3(0.44, 0.03, 0.004), 0.0, 0.0, -0.8, Color("#e4d8b4"), "flat")
	# 露着的房梁、椽子
	rod([Vector3(0.0, EAVE - 0.12, -0.7), Vector3(ROOM, EAVE - 0.16, -0.7)], 0.1, WOOD_D, 8)
	for i in 13:
		b(0.3 + i * 0.63, 0.38 + i * 0.63, EAVE - 0.06, EAVE, ZB, ZF - 0.05, WOOD)
	# 漏雨的水印子，底下接着一只盆
	for i in 3:
		f(6.05 + i * 0.05, 6.4 - i * 0.05, EAVE - 0.7 - i * 0.28, EAVE - 0.4, ZB + 0.008, Color("#a08c66"))
	bowl(Vector3(5.98, 0.0, 0.42), 0.19, 0.12, Color("#d9d5c8"))

	# 一张大铺板床，一家子挤着睡；布帘子拉了一半
	b(0.12, 2.35, 0.36, 0.42, -2.2, -0.75, WOOD)
	for x in [0.2, 1.2, 2.25]:
		for i in 5:
			b(x - 0.11, x + 0.11, i * 0.072, i * 0.072 + 0.066, -0.98, -0.8, Color("#8f5b48") if i % 2 == 0 else Color("#9c6a54"))
	b(0.14, 2.33, 0.42, 0.5, -2.18, -0.77, Color("#cdbf9f"))
	b(0.14, 2.33, 0.34, 0.5, -0.77, -0.75, Color("#b7a98a"))
	# 拼布的被子
	var quilt := [acc, Color("#c9a25a"), Color("#6b7c99"), Color("#d8cdb0"), Color("#8c5a52"), Color("#7f9470")]
	for i in 6:
		for j in 3:
			b(0.62 + i * 0.28, 0.9 + i * 0.28, 0.5, 0.565, -1.98 + j * 0.4, -1.58 + j * 0.4, quilt[(i * 2 + j * 3) % 6])
	for i in 6:
		b(0.62 + i * 0.28, 0.9 + i * 0.28, 0.3, 0.565, -0.78, -0.75, quilt[(i * 2 + 7) % 6])
	for i in 3:
		ell(Vector3(0.36, 0.56, -1.95 + i * 0.44), Vector3(0.18, 0.075, 0.2), [Color("#e3d8bf"), Color("#d6b9a4"), acc.lightened(0.45)][i], 12, 6)
	b(1.7, 2.28, 0.5, 0.86, -2.14, -1.7, Color("#7b6f8a"))
	b(1.72, 2.26, 0.6, 0.64, -2.13, -1.69, Color("#a89ab2"))
	rod([Vector3(0.05, 2.12, -0.62), Vector3(2.75, 2.1, -0.62)], 0.008, IRON, 4)
	drape(1.75, 2.72, 0.28, 2.1, -0.62, Color("#a86f5c"), 6, 1.0, 0.0, 0.045)
	for i in 5:
		f(1.8 + i * 0.19, 1.86 + i * 0.19, 1.0 + 0.22 * (i % 3), 1.06 + 0.22 * (i % 3), -0.565, Color("#e6d3a6"))
	# 床头高处一块搁板：箱子、纸盒、一只旧皮箱
	b(0.1, 2.3, 1.98, 2.02, ZB, ZB + 0.42, WOOD)
	b(0.2, 0.92, 2.02, 2.36, ZB + 0.05, ZB + 0.4, Color("#7a4a34"))
	b(0.18, 0.94, 2.18, 2.21, ZB + 0.05, ZB + 0.41, Color("#4d2f22"))
	b(1.02, 1.5, 2.02, 2.28, ZB + 0.05, ZB + 0.38, Color("#b49164"))
	b(1.56, 2.2, 2.02, 2.22, ZB + 0.05, ZB + 0.38, Color("#8796a3"))
	# 床底下：纸箱、一双棉鞋、夜壶
	b(0.42, 0.95, 0.02, 0.28, -1.3, -0.9, Color("#a5855a"))
	b(1.4, 1.95, 0.02, 0.24, -1.35, -0.95, Color("#96784f"))
	for x in [2.5, 2.66]:
		b(x, x + 0.11, 0.0, 0.08, -0.55, -0.28, Color("#4a4d5e"))

	# 书桌：缝纫机板子当桌，一盏旧台灯，墙上钉着书包和奖状
	b(2.95, 3.98, 0.66, 0.71, -2.2, -1.55, Color("#8a5f3e"))
	for x in [3.0, 3.88]:
		b(x, x + 0.05, 0.0, 0.66, -2.15, -2.1, IRON)
		b(x, x + 0.05, 0.0, 0.66, -1.66, -1.6, IRON)
	b(3.02, 3.9, 0.12, 0.15, -1.98, -1.72, IRON)
	prism(arc(3.92, 0.36, 0.2, 0.2, 12, 0.0, TAU - 0.5), -1.62, -1.6, IRON)
	stool(Vector3(3.42, 0.0, -1.32), 0.42, 0.15, Color("#8a5f3e"))
	book_pile(Vector3(3.14, 0.71, -1.98), ["#6b7c99", "#b9824f", "#c8bda2", "#7f9470"], 0.22)
	b(3.34, 3.62, 0.71, 0.722, -1.86, -1.66, Color("#f1ead8"))
	b(3.48, 3.485, 0.722, 0.726, -1.86, -1.66, Color("#8a8070"))
	rod([Vector3(3.8, 0.71, -2.0), Vector3(3.8, 0.98, -2.02), Vector3(3.7, 1.06, -1.94)], 0.012, IRON, 5)
	lathe(Vector3(3.68, 0.95, -1.92), [[0.1, 0.0], [0.03, 0.1]], JADE, 12)
	cyl("c", Vector3(3.92, 0.71, -1.75), 0.035, 0.04, 0.09, 8, TIN)
	# 奖状：糊在报纸上，一张压一张
	for i in 3:
		var ax := 2.62 + i * 0.36
		var ay := 1.5 + 0.12 * ((i * 2) % 3)
		f(ax, ax + 0.4, ay, ay + 0.29, ZB + 0.012 + i * 0.006, Color("#d9493c"))
		f(ax + 0.025, ax + 0.375, ay + 0.025, ay + 0.265, ZB + 0.015 + i * 0.006, Color("#f6ecd0"))
		f(ax + 0.1, ax + 0.3, ay + 0.17, ay + 0.2, ZB + 0.018 + i * 0.006, Color("#d9493c"))
		f(ax + 0.06, ax + 0.34, ay + 0.09, ay + 0.1, ZB + 0.018 + i * 0.006, Color("#7a7064"))

	# 饭桌：小矮桌、窝头咸菜、暖壶、几只大小不一的凳子
	b(4.72, 5.72, 0.56, 0.6, -1.9, -1.2, Color("#9b7048"))
	b(4.78, 5.66, 0.46, 0.56, -1.86, -1.24, WOOD)
	legs(4.74, 5.7, -1.88, -1.22, 0.56, 0.028, WOOD)
	bowl(Vector3(4.98, 0.6, -1.42), 0.085, 0.07, Color("#e9e2cf"), Color("#c8b27a"))
	bowl(Vector3(5.42, 0.6, -1.4), 0.085, 0.07, Color("#e9e2cf"), Color("#c8b27a"))
	bowl(Vector3(5.2, 0.6, -1.62), 0.11, 0.05, Color("#8fa6b8"), Color("#6f8a4e"))
	for i in 4:
		ell(Vector3(5.0 + (i % 2) * 0.11, 0.64 + (i / 2) * 0.07, -1.72), Vector3(0.062, 0.055, 0.06), Color("#d3a648"), 9, 6)
	thermos(Vector3(5.56, 0.6, -1.7), Color("#c4574a"))
	stool(Vector3(4.5, 0.0, -1.5), 0.32, 0.14, Color("#a07a50"))
	stool(Vector3(5.94, 0.0, -1.5), 0.32, 0.15, Color("#7c5a3e"))
	# 墙上：老照片框、日历
	b(5.12, 5.66, 1.42, 1.82, ZB, ZB + 0.025, WOOD_D)
	f(5.16, 5.62, 1.46, 1.78, ZB + 0.026, Color("#e8dfc9"))
	for i in 6:
		f(5.18 + (i % 3) * 0.15, 5.29 + (i % 3) * 0.15, 1.48 + (i / 3) * 0.15, 1.6 + (i / 3) * 0.15, ZB + 0.032, Color("#8b8172") if i % 2 == 0 else Color("#a89c86"))
	f(5.8, 6.0, 1.5, 1.82, ZB + 0.01, Color("#f1ead8"))
	f(5.8, 6.0, 1.75, 1.82, ZB + 0.016, RED)

	# 炉子，烟筒拐个弯从墙上出去；边上码着蜂窝煤
	stove(Vector3(6.42, 0.0, -1.55), Vector3(6.42, 2.3, ZB - 0.1))
	briquettes(6.78, -2.08, 3, 5)
	b(6.14, 6.2, 0.0, 0.5, -1.98, -1.94, IRON)

	# 脸盆架、水缸、案板：洗脸做饭都在这一个角
	for x in [6.98, 7.34]:
		rod([Vector3(x, 0.0, -1.72), Vector3(x, 1.32, -1.72)], 0.016, Color("#8a5f3e"), 5)
	bowl(Vector3(7.16, 0.62, -1.6), 0.2, 0.12, Color("#e8e2d2"), Color("#a9c4c9"))
	b(6.98, 7.34, 0.58, 0.62, -1.75, -1.45, Color("#8a5f3e"))
	b(6.96, 7.36, 1.24, 1.27, -1.74, -1.7, Color("#8a5f3e"))
	b(7.03, 7.28, 0.86, 1.26, -1.71, -1.69, acc.lightened(0.35))
	f(7.03, 7.28, 0.9, 0.94, -1.688, Color("#f0e8d6"))
	b(7.02, 7.3, 1.36, 1.72, ZB, ZB + 0.02, WOOD)
	f(7.05, 7.27, 1.39, 1.69, ZB + 0.021, Color("#b9c9cc"))
	r(Vector3(7.17, 1.54, ZB + 0.03), Vector3(0.008, 0.33, 0.003), 0.0, 0.0, 0.5, Color("#5b6467"), "flat")
	lathe(Vector3(7.72, 0.0, -1.78), [[0.2, 0.0], [0.3, 0.3], [0.32, 0.55], [0.26, 0.74], [0.29, 0.78], [0.25, 0.77]], Color("#5e4a3e"), 16)
	cyl("c", Vector3(7.72, 0.77, -1.78), 0.29, 0.29, 0.03, 14, Color("#a07a50"))
	lathe(Vector3(7.72, 0.8, -1.78), [[0.05, 0.0], [0.11, 0.09], [0.12, 0.09]], TIN, 10)
	# 墙上钩着：蒜辫子、笊篱、菜刀
	for i in 5:
		ell(Vector3(7.5 + 0.05 * (i % 2), 1.98 - i * 0.085, ZB + 0.05), Vector3(0.05, 0.05, 0.045), Color("#ece3d2"), 8, 5)
	for i in 4:
		rod([Vector3(7.78, 1.98, ZB + 0.04), Vector3(7.74 + i * 0.03, 1.62, ZB + 0.05)], 0.018, RED, 5)
	# 门边：房梁落到门框，棉门帘撩着
	b(ROOM - 0.02, ROOM + 0.2, 0.0, EAVE, ZB - 0.2, -1.0, Color("#8a7a66"))
	b(ROOM - 0.03, ROOM + 0.21, 0.0, 2.1, -1.0, -0.88, WOOD_D)
	bx("oldbrick", ROOM, ROOM + 0.2, 2.1, EAVE, -1.0, ZF)
	b(ROOM - 0.03, ROOM + 0.21, 2.02, 2.12, -1.0, ZF, WOOD_D)
	_roof(-0.45, ROOM + 0.4)
	bulb(4.62, 2.02, EAVE - 0.1, -0.95)
	part_in(root, "room")
	# 有这样东西才摆：电视、收音机、书、电脑……都挤在饭桌边一只木箱子上
	_begin()
	b(5.86, 6.12, 0.0, 0.62, -2.2, -1.75, Color("#a5855a"))
	part_in(root, "crate")
	_begin()
	prop("tv_old", Vector3(5.98, 0.62, -1.98), 0.0, 0.72)
	item("tv", role, root)
	_begin()
	b(2.36, 2.74, 1.02, 1.05, ZB, ZB + 0.24, WOOD)
	b(2.4, 2.7, 1.05, 1.25, ZB + 0.05, ZB + 0.18, Color("#8c5a3c"))
	f(2.42, 2.54, 1.08, 1.22, ZB + 0.181, Color("#d8c79a"))
	cyl("flat", Vector3(2.62, 1.15, ZB + 0.181), 0.03, 0.03, 0.01, 8, BRASS)
	item("radio", role, root)
	_begin()
	b(2.86, 3.92, 1.02, 1.05, ZB, ZB + 0.2, WOOD)
	book_row(2.9, 3.6, 1.05, ZB + 0.03, 0.22, ["#6b7c99", "#b9824f", "#c8bda2", "#7f9470", "#a8493f"], 0.13)
	item("books", role, root)
	_begin()
	b(5.9, 6.3, 0.62, 0.95, -2.15, -1.8, Color("#cfc9bb"))
	f(5.94, 6.26, 0.67, 0.92, -1.795, Color("#2a3138"))
	item("pc", role, root)
	_begin()
	prop("fridge_old", Vector3(7.72, 0.0, -0.95), 0.0, 0.8)
	item("fridge", role, root)
	_begin()
	r(Vector3(3.25, 0.735, -1.72), Vector3(0.22, 0.05, 0.13), 0.2, 0.0, 0.0, Color("#3a3d44"))
	item("tape", role, root)
	_begin()
	b(5.2, 5.42, 0.6, 0.63, -1.36, -1.24, Color("#b8483e"))
	item("console", role, root)


## 瓦顶：房檐压在屋子前脸上头，往后抬起来；瓦上压着油毡和砖头，长着草
func _roof(x0: float, x1: float) -> void:
	var y0 := EAVE + 0.06
	var tilt := 0.44
	var len := 2.7
	var c := Vector3((x0 + x1) / 2.0, y0 + sin(tilt) * len / 2.0, ZF + 0.15 - cos(tilt) * len / 2.0)
	bc("rooftile", c, Vector3(x1 - x0, 0.1, len), 0.0, tilt)
	bx("c", x0, x1, EAVE - 0.02, EAVE + 0.09, ZF - 0.02, ZF + 0.1, WOOD_D)
	# 檐口一排瓦头
	var x := x0 + 0.12
	while x < x1:
		cyl("c", Vector3(x, EAVE + 0.06, ZF + 0.12), 0.07, 0.07, 0.07, 8, Color("#4f4b4a"))
		x += 0.24
	var up := Basis(Vector3.RIGHT, tilt)
	var on := func(px: float, t: float, lift: float) -> Vector3:
		return Vector3(px, y0 + sin(tilt) * len * t, ZF + 0.15 - cos(tilt) * len * t) + up * Vector3(0, 0.06 + lift, 0)
	for p in [[x0 + 1.7, 0.42, 1.5, 0.9], [x1 - 2.2, 0.36, 1.9, 0.75]]:
		var at: Vector3 = on.call(p[0], p[1], 0.01)
		bc("c", at, Vector3(p[2], 0.03, p[3]), 0.0, tilt, Color("#3c3a3e"))
		for k in 4:
			var q: Vector3 = on.call(float(p[0]) + (k % 2 - 0.5) * float(p[2]) * 0.8, float(p[1]) + (k / 2 - 0.5) * 0.22, 0.06)
			bc("c", q, Vector3(0.24, 0.08, 0.12), 0.3 * k, tilt, Color("#9c5546"))
	for k in 7:
		var g: Vector3 = on.call(lerpf(x0 + 0.4, x1 - 0.4, _rng.randf()), 0.05 + _rng.randf() * 0.5, 0.0)
		for j in 3:
			rod([g, g + Vector3((j - 1) * 0.07, 0.2 + 0.08 * j, 0.03)], 0.012, Color("#7f8a52"), 4)


# ---------------------------------------------------------------- 院子、胡同

func _ground() -> void:
	bx("yard_ground", ROOM, W - ROOM, -0.06, 0.0, -9.0, ZF)
	kerb_road(ROOM, W - ROOM, ZF)
	# 泼水的地方湿一块；几块垫脚的砖
	for p in [[10.6, -0.4, 0.8, 0.34], [11.5, 0.15, 0.55, 0.22]]:
		cyl("flat", Vector3(p[0], 0.001, p[1]), p[2], p[2], 0.004, 18, Color("#6f6558"))
	for i in 5:
		b(12.0 + i * 0.52, 12.26 + i * 0.52, 0.0, 0.05, 0.3 + 0.12 * (i % 2), 0.44 + 0.12 * (i % 2), Color("#9c5546"))


## 自己接出来的小棚子：砖墙、铁皮顶、一扇木门
func _shed(x0: float, x1: float, h: float, z: float, wall_key: String, door: float, roof: Color) -> void:
	bx(wall_key, x0, x1, 0.0, h, z - 2.0, z)
	bc("iron", Vector3((x0 + x1) / 2.0, h + 0.12, z - 0.75), Vector3(x1 - x0 + 0.4, 0.05, 2.4), 0.0, 0.1, roof)
	b(door, door + 0.82, 0.0, 1.86, z, z + 0.05, Color("#5f7a6b"))
	for k in 4:
		f(door + 0.05 + k * 0.2, door + 0.06 + k * 0.2, 0.05, 1.8, z + 0.05, Color("#3f5348"))
	b(door - 0.06, door, 0.0, 1.94, z, z + 0.07, WOOD_D)
	b(door + 0.82, door + 0.88, 0.0, 1.94, z, z + 0.07, WOOD_D)
	b(door + 0.66, door + 0.74, 0.92, 1.0, z + 0.05, z + 0.09, TIN)


func _court() -> void:
	# 后头一排：接出来的棚子，高高低低
	_shed(8.5, 10.35, 2.25, -2.7, "oldbrick", 8.75, Color("#9aa0a2"))
	_shed(12.35, 14.7, 2.5, -3.0, "brick_dark", 13.5, Color("#a8785c"))
	_shed(14.8, 16.9, 2.1, -2.6, "plaster_grey", 15.1, Color("#8c9498"))
	# 棚子的窗、贴的福字、春联
	bx("glass_far", 9.72, 10.2, 1.1, 1.7, -2.7, -2.67, Color(0.4, 0.3, 0.6))
	b(9.66, 10.26, 1.04, 1.1, -2.7, -2.6, WOOD)
	bx("glass_far", 12.6, 13.25, 1.15, 1.85, -3.0, -2.97, Color(0.2, 0.7, 0.6))
	b(12.54, 13.31, 1.08, 1.15, -3.0, -2.9, WOOD)
	r(Vector3(13.91, 1.35, -2.94), Vector3(0.28, 0.28, 0.006), 0.0, 0.0, PI / 4.0, RED, "flat")
	for x in [15.0, 16.02]:
		f(x, x + 0.1, 0.8, 1.75, -2.52, RED)
	# 公用水龙头：水泥池子，一根裹着草绳的铁管，排着队的水桶
	b(10.75, 11.75, 0.0, 0.42, -2.1, -1.45, Color("#8f8b84"))
	b(10.83, 11.67, 0.36, 0.43, -2.02, -1.53, Color("#4f5a5c"))
	pole(Vector3(11.25, 0.0, -2.05), 0.05, 1.05, Color("#a38b5c"), 0.05, 8)
	for i in 6:
		cyl("c", Vector3(11.25, 0.5 + i * 0.09, -2.05), 0.062, 0.062, 0.03, 8, Color("#7c6840"))
	rod([Vector3(11.25, 1.05, -2.05), Vector3(11.25, 1.12, -1.95), Vector3(11.25, 1.1, -1.78), Vector3(11.25, 0.98, -1.76)], 0.028, BRASS, 7)
	b(11.17, 11.33, 1.14, 1.17, -1.97, -1.92, RED)
	rod([Vector3(11.25, 0.98, -1.76), Vector3(11.25, 0.5, -1.76)], 0.008, Color("#cfe4ea"), 4)
	for p in [[11.22, -1.75, 0.43, "#7fa3b5"], [12.02, -1.4, 0.0, "#b8483e"], [12.4, -1.32, 0.0, "#c3c7ca"], [12.78, -1.42, 0.0, "#5d8f7e"]]:
		var at := Vector3(p[0], p[2], p[1])
		lathe(at, [[0.11, 0.0], [0.155, 0.27], [0.165, 0.27], [0.15, 0.25]], Color(str(p[3])), 12)
		rod([at + Vector3(-0.155, 0.26, 0), at + Vector3(-0.1, 0.42, 0), at + Vector3(0.1, 0.42, 0), at + Vector3(0.155, 0.26, 0)], 0.008, IRON, 4)
	# 小桌、长凳：糊纸盒、写作业
	b(14.1, 15.05, 0.5, 0.54, -1.7, -1.1, Color("#9b7048"))
	legs(14.12, 15.03, -1.68, -1.12, 0.5, 0.025, WOOD)
	bench(14.05, 15.1, -0.78, 0.36, Color("#8a5f3e"), 0.11)
	for i in 5:
		b(14.62 + (i % 2) * 0.03, 14.98 + (i % 2) * 0.03, 0.54 + i * 0.07, 0.605 + i * 0.07, -1.6, -1.32, Color("#c9ad7c"))
	b(14.2, 14.46, 0.54, 0.55, -1.5, -1.3, Color("#f1ead8"))
	bowl(Vector3(14.5, 0.54, -1.24), 0.05, 0.05, Color("#8fa6b8"))
	for i in 6:
		b(15.35 + (i % 3) * 0.33, 15.66 + (i % 3) * 0.33, 0.0 + (i / 3) * 0.22, 0.21 + (i / 3) * 0.22, -1.85, -1.6, Color("#c9ad7c").darkened(0.06 * (i % 2)))
	# 破三轮、鸡笼、花盆是破脸盆改的
	prop("trike", Vector3(9.55, 0.0, -1.85), PI)
	b(16.25, 16.98, 0.0, 0.5, -1.75, -1.3, Color("#a5855a"))
	for i in 6:
		b(16.28 + i * 0.12, 16.33 + i * 0.12, 0.08, 0.46, -1.3, -1.28, Color("#4a3a2c"))
	_hen(Vector3(15.9, 0.0, -0.72), 1.0, Color("#b06a3c"))
	_hen(Vector3(13.55, 0.0, -0.5), -1.0, Color("#e6dcc6"))
	for p in [[10.45, -2.35, "#e8e2d2"], [13.2, -2.72, "#8fa6b8"]]:
		bowl(Vector3(p[0], 0.0, p[1]), 0.2, 0.16, Color(str(p[2])), Color("#5a4636"))
		prop("bloom_gold" if p[0] < 12.0 else "bloom_pink", Vector3(p[0], 0.12, p[1]), 0.0, 0.8)
	# 院里一棵老槐树，树身拴着绳子
	_tree(Vector3(12.0, 0.0, -4.4), 1.5, "huai")
	# 电线杆、乱线
	pole(Vector3(17.0, 0.0, -2.2), 0.09, 5.2, Color("#7a6a56"), 0.07, 8)
	for i in 5:
		_wire(Vector3(17.0, 4.0 - i * 0.12, -2.2), Vector3(8.4 + i * 0.7, 2.7 + 0.12 * i, -2.6), 0.22)
	for i in 3:
		_wire(Vector3(17.0, 4.1 - i * 0.12, -2.2), Vector3(24.4, 3.1 + 0.2 * i, -1.8), 0.25)


func _hen(at: Vector3, dir: float, col: Color) -> void:
	var o := at + Vector3(0, 0.2, 0)
	ell(o, Vector3(0.16, 0.12, 0.1), col, 10, 7)
	ell(o + Vector3(dir * 0.15, 0.14, 0), Vector3(0.055, 0.07, 0.05), col, 8, 6)
	r(o + Vector3(-dir * 0.17, 0.09, 0), Vector3(0.12, 0.13, 0.05), 0.0, 0.0, dir * 0.5, col.darkened(0.25))
	b(o.x + dir * 0.13, o.x + dir * 0.19, o.y + 0.2, o.y + 0.25, at.z - 0.012, at.z + 0.012, RED)
	b(o.x + dir * 0.2, o.x + dir * 0.25, o.y + 0.13, o.y + 0.15, at.z - 0.012, at.z + 0.012, Color("#e0a63e"))
	for s in [-0.04, 0.05]:
		rod([o + Vector3(s, -0.1, 0), o + Vector3(s + dir * 0.01, -0.2, 0.02)], 0.009, Color("#e0a63e"), 4)


func _lane() -> void:
	# 窄胡同：两边高墙夹着一条道，往里收，尽头一盏灯
	var x0 := 19.75
	var x1 := 21.45
	bx("oldbrick", 17.25, x0, 0.0, 3.3, -12.0, -2.4)
	bx("oldbrick", x1, 24.0, 0.0, 3.0, -12.0, -2.4)
	bx("c", 17.2, x0 + 0.06, 3.3, 3.42, -12.0, -2.32, Color("#55504e"))
	bx("c", x1 - 0.06, 24.05, 3.0, 3.12, -12.0, -2.32, Color("#55504e"))
	bx("oldbrick", x0, x1, 0.0, 2.6, -12.2, -12.0)
	# 墙皮掉了的灰面、刷的标语剩下半拉、小广告、公厕的牌子
	bx("plaster_grey", 17.4, 19.3, 0.9, 2.5, -2.4, -2.385)
	bx("plaster_grey", 22.2, 23.8, 0.6, 2.2, -2.4, -2.385)
	for i in 5:
		f(22.35 + (i % 3) * 0.3, 22.54 + (i % 3) * 0.3, 1.1 + (i / 3) * 0.34, 1.36 + (i / 3) * 0.34, -2.385, [Color("#efe6d2"), Color("#d6c26a"), Color("#a9c0cc")][i % 3])
	_labels.slogan = _label("讲卫生", Vector3(18.32, 1.8, -2.36), 0.0125, Color("#a8483c"))
	b(23.2, 23.75, 2.3, 2.62, -2.4, -2.33, Color("#e9e4d6"))
	_label("公厕", Vector3(23.47, 2.46, -2.31), 0.0046, Color("#2f4f8a"))
	# 门楼：院门歪着，门墩磨圆了
	for x in [17.32, 18.02]:
		b(x - 0.09, x + 0.09, 0.0, 0.42, -2.36, -2.0, Color("#8f8b84"))
	# 煤堆：靠墙一大堆，边上插着铁锹
	prism([Vector2(18.15, 0), Vector2(19.55, 0), Vector2(19.3, 0.34), Vector2(18.95, 0.62), Vector2(18.62, 0.55), Vector2(18.3, 0.24)], -2.38, -1.85, Color("#2a282c"))
	prism([Vector2(18.3, 0), Vector2(19.35, 0), Vector2(19.05, 0.3), Vector2(18.7, 0.4), Vector2(18.45, 0.2)], -1.85, -1.55, Color("#343136"))
	for i in 9:
		ell(Vector3(18.2 + _rng.randf() * 1.3, 0.05, -1.42 - _rng.randf() * 0.2), Vector3(0.07, 0.05, 0.06), Color("#2a282c"), 6, 4)
	rod([Vector3(18.85, 0.45, -1.6), Vector3(18.62, 1.3, -1.95)], 0.02, WOOD_L, 5)
	briquettes(22.0, -2.2, 6, 4)
	b(21.9, 23.05, 0.5, 0.53, -2.38, -2.02, Color("#3c3a3e"))
	# 靠墙一辆旧自行车、一只破藤椅、垃圾桶
	prop("bicycle", Vector3(23.1, 0.0, -1.6), 0.05)
	prop("cat_sit", Vector3(21.72, 0.0, -2.05), -0.3)
	# 胡同里头两扇门、一扇小窗亮着
	for p in [[x0, -5.0], [x0, -8.4]]:
		b(p[0], float(p[0]) + 0.05, 0.0, 1.9, float(p[1]) - 0.45, float(p[1]) + 0.45, Color("#7a4438"))
	b(x1 - 0.05, x1, 1.1, 1.8, -6.4, -5.7, WOOD)
	bx("glow", x1 - 0.06, x1 - 0.05, 1.16, 1.74, -6.34, -5.76, Color("#ffcf86"))
	# 胡同口的路灯：木杆子挑一个铁皮灯罩
	pole(Vector3(19.62, 0.0, -2.15), 0.07, 4.0, Color("#6e5c48"), 0.055, 8)
	rod([Vector3(19.62, 3.75, -2.15), Vector3(20.1, 3.95, -1.6)], 0.02, IRON, 5)
	lathe(Vector3(20.1, 3.76, -1.6), [[0.22, 0.0], [0.06, 0.12], [0.03, 0.17]], Color("#4f6b60"), 12)
	ell(Vector3(20.1, 3.74, -1.6), Vector3(0.06, 0.07, 0.06), Color("#ffe2a4"), 8, 6, "glow")


## 远处：别的矮瓦房、两根厂里的大烟囱、几栋楼
func _far() -> void:
	bx("dirt", -8.0, W + 8.0, -0.4, -0.08, -60.0, -9.0)
	for i in 9:
		var x := -4.0 + i * 4.7
		var z := -14.0 - 3.0 * (i % 3)
		var h := 2.5 + 0.4 * (i % 2)
		bx("oldbrick", x, x + 4.0, 0.0, h, z - 4.0, z)
		bc("rooftile", Vector3(x + 2.0, h + 0.7, z - 0.9), Vector3(4.6, 0.12, 2.6), 0.0, 0.6)
		bx("glass_far", x + 0.8, x + 1.5, 1.1, 1.9, z, z + 0.03, Color(_rng.randf(), _rng.randf(), _rng.randf()))
	for p in [[5.0, 15.0], [8.2, 12.0]]:
		cyl("brick_dark", Vector3(p[0], 0.0, -38.0), 1.1, 0.75, p[1], 14)
		for k in 2:
			cyl("c", Vector3(p[0], float(p[1]) - 1.2 - k * 1.6, -38.0), 0.86, 0.84, 0.5, 14, Color("#d6c8ab"))
		puff(Vector3(p[0], float(p[1]) + 0.3, -38.0), 6, 6.0, 1.7, Color("#b7aeb4"), 0.5, 9.0)
	for p in [[14.0, 7.0, 14.0], [22.5, 9.0, 17.0], [33.0, 8.0, 11.0]]:
		bx("plaster_far", p[0], float(p[0]) + float(p[1]), 0.0, p[2], -52.0, -44.0)
		for i in int(p[1]) - 1:
			for j in int(float(p[2]) / 2.8):
				bx("glass_far", float(p[0]) + 0.5 + i * 1.0, float(p[0]) + 1.1 + i * 1.0, 1.0 + j * 2.8, 2.2 + j * 2.8, -44.0, -43.95, Color(_rng.randf(), _rng.randf(), _rng.randf()))


func _lines() -> void:
	# 晾衣绳两道：床单、补过的裤子、小孩的褂子
	_begin()
	_wire(Vector3(8.5, 2.5, -1.15), Vector3(17.0, 2.55, -1.6), 0.1)
	pole(Vector3(12.75, 0.0, -1.38), 0.03, 2.38, Color("#a07a50"), 0.025, 6)
	part("rope")
	var things := [[8.95, "shirt", "#c9d3cf"], [9.8, "pants", "#5b6b82"], [10.45, "towel", "#e3cf9a"], [13.45, "sheet", "#b9c6cc"], [14.75, "shirt", "#c98f6a"], [15.45, "sock", "#d8d2c2"], [15.7, "sock", "#a8493f"], [16.25, "pants", "#6f6a58"]]
	for t in things:
		var u := (float(t[0]) - 8.5) / 8.5
		laundry(Vector3(t[0], lerpf(2.5, 2.55, u) - 0.4 * u * (1.0 - u), lerpf(-1.15, -1.6, u)), t[1], Color(str(t[2])), Color("#dcd2ba") if t[1] != "pants" else Color("#8c5a52"))
	# 冬天窗根下码着白菜，过年挂灯笼；夏天院里支张竹床
	_begin()
	for i in 10:
		ell(Vector3(15.15 + (i % 5) * 0.27, 0.56 + (i / 5) * 0.2, -2.0), Vector3(0.12, 0.11, 0.17), Color("#dfe6c0") if i % 3 else Color("#b9cc8c"), 9, 6)
	_season_nodes.append([part("cabbage"), ["winter"]])
	_begin()
	b(12.55, 13.95, 0.36, 0.41, -0.95, -0.42, Color("#c7a56d"))
	legs(12.57, 13.93, -0.93, -0.44, 0.36, 0.022, Color("#9a7d4f"))
	r(Vector3(13.3, 0.43, -0.7), Vector3(0.26, 0.012, 0.22), 0.4, 0.0, 0.0, Color("#d9c48e"))
	_season_nodes.append([part("bamboo_bed"), ["summer"]])
	# 房顶上趴着一只猫
	puff(Vector3(6.42, 0.98, -1.5), 4, 0.8, 0.1)
	puff(Vector3(W - 6.42, 0.98, -1.5), 4, 0.8, 0.1)


## 墙上刷的字：小时候是「讲卫生」，长大以后画了圈的「拆」，老了墙重刷过
func set_look(p_look: String) -> void:
	super.set_look(p_look)
	if _labels.has("slogan"):
		(_labels.slogan as Label3D).text = "讲卫生" if p_look in ["childhood", "teen"] else ("拆" if p_look != "old" else "老院子")


func _lights() -> void:
	for x in [4.62, W - 4.62]:
		_flood(Vector3(x, 1.98, -0.2), Color(1.0, 0.76, 0.46), 4.6, 1.3)
	for x in [3.68, W - 3.68]:
		_add_lamp(Vector3(x, 1.05, -1.6), Color(1.0, 0.8, 0.5), 2.2, 1.1)
	for x in [6.42, W - 6.42]:
		_add_lamp(Vector3(x, 0.4, -1.0), Color(1.0, 0.48, 0.24), 1.7, 0.9)
	for x in [ROOM + 1.2, W - ROOM - 1.2]:  # 门口那一步别黑着脸
		_flood(Vector3(x, 2.5, 0.1), Color(1.0, 0.76, 0.46), 4.4, 1.1)
	_flood(Vector3(20.1, 3.55, 0.3), Color(1.0, 0.76, 0.46), 8.1, 1.5)
	_add_lamp(Vector3(20.6, 2.6, -8.0), Color(1.0, 0.72, 0.42), 4.5, 1.2)
	_flood(Vector3(13.6, 2.6, -0.4), Color(1.0, 0.78, 0.5), 6.1, 1.2)
	(_mat("glass_far") as ShaderMaterial).set_shader_parameter("lit_chance", 0.7)
