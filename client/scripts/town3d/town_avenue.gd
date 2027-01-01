extends "res://scripts/town3d/town_school.gd"
## 第 2 块「学校街」的南半边（docs/TOWN3D.md）：东大街。街南一溜背阴的铺子，靠自己的灯招人：两间空铺子、游戏厅、网吧、小饭馆、理发店、琴行、旧货店；
## 街北租书铺、烤红薯，走到头是中学：大铁门、篮球场、车棚，三层红砖楼顶上一座钟，是这一块抬头就看见的东西。

const Mouth := preload("res://scripts/town3d/metro_mouth.gd")


static func in_avenue(w: Dictionary) -> bool:
	var m := _mid(w)
	return Rect2(62.5, 27.0, 6.0, 28.0).has_point(m) or Rect2(69.5, 27.0, 37.0, 30.0).has_point(m) or Rect2(43.0, 27.0, 41.5, 3.5).has_point(m)


func avenue() -> void:
	_rent_books()
	_sweet_potato()
	_own_shop("自己的店（左）", Color("#2E8B7A"), 72)
	_own_shop("自己的店（右）", Color("#b8485c"), 73)
	_arcade()
	_net_bar()
	_diner()
	_salon()
	_music_shop()
	_junk_shop()
	_middle()
	_middle_yard()
	_middle_gate()
	_shed()
	_avenue_walls()
	_campus_lane()
	_avenue_road()


# ---------------------------------------------------------------- 街北

func _rent_books() -> void:
	_shop("租书铺", {"seed": 81, "col": Color("#7a5a8a"), "dado": Color("#b9a0c0"), "door": [1.55, 1.0], "bay": [-2.2, 2.15], "deep": 1.5, "rise": 0.5, "sign": "租 书", "paper": Color("#f3e6c0"), "ink": Color("#7a3f6a"), "wide": 2.0, "sign_x": -1.0,
		"back": [], "left": [], "right": [], "awn": [Color("#8a6aa0"), Color("#f4eee1")]}, func(F: float, _o: Dictionary) -> void:
		for row in 4:
			bx("wood", -2.1, 2.05, 0.60 + row * 0.44, 0.63 + row * 0.44, F - 1.48, F - 1.24)
			for k in 26:
				var hh := 0.24 + 0.05 * ((k * 7 + row) % 3)
				bx("flat", -2.06 + k * 0.155, -1.93 + k * 0.155, 0.63 + row * 0.44, 0.63 + row * 0.44 + hh, F - 1.44, F - 1.25, GOODS[(k * 5 + row * 3) % GOODS.size()].lerp(Color("#d8c8a8"), 0.25))
		bx("wood", -2.1, 0.8, 0.0, 0.80, F - 0.75, F - 0.35)
		for k in 7:
			_book_face(Vector3(-2.0 + k * 0.42, 0.82, F - 0.30), 0.30, 0.40, k * 3 + 1)
		_tube_light(-0.5, 2.26, F - 0.7, 5.0, 1.2, 0.55)
		at(Vector3(-1.9, 0, F + 0.75), 0.10, func() -> void:      # 门口的书摊
			b(-0.6, 0.6, 0.55, 0.60, -0.34, 0.34, WOOD_L)
			legs(-0.55, 0.55, -0.3, 0.3, 0.55, 0.018, WOOD_L)
			for k in 8:
				b(-0.54 + (k % 4) * 0.28, -0.30 + (k % 4) * 0.28, 0.60, 0.63 + 0.03 * (k % 3), -0.30 + (k / 4) * 0.32, 0.0 + (k / 4) * 0.32, GOODS[(k * 3) % GOODS.size()].lerp(Color("#f1ead8"), 0.2))
			solid(-0.62, 0.62, -0.36, 0.36, 0.7)))


## 烤红薯的：小棚子，铁皮桶改的炉子冒着热气
func _sweet_potato() -> void:
	_shop("烤红薯的", {"seed": 82, "col": Color("#a8603c"), "dado": Color("#c99a6a"), "door": [0.0, 2.3], "bay": [-1.15, 1.15], "deep": 1.3, "rise": 0.4, "back": [], "left": [], "right": [], "sign": "烤 红 薯", "paper": Color("#c9473c"), "ink": Color("#fbe6b4"), "wide": 2.3, "px": 0.0086}, func(F: float, _o: Dictionary) -> void:
		_shelf(-1.0, 1.0, 1.1, 2.1, F - 1.28, 0.4, 0.22)
		bulb(0.0, 1.95, 2.28, F - 0.3)
		_add_lamp(Vector3(0, 1.8, F + 0.5), Color(1.0, 0.66, 0.34), 7.0, 1.7, 0.4)
		halo(Vector3(0, 1.95, F - 0.3), 0.7, Color(1.0, 0.68, 0.36), 0.9)
		prop("barrel_stove", Vector3(-0.35, 0, F + 0.55), 0.0, 1.0)
		solid(-0.8, 0.1, F + 0.15, F + 0.95, 1.1)
		for k in 6:
			ell(Vector3(-0.60 + (k % 3) * 0.22, 1.02, F + 0.45 + (k / 3) * 0.2), Vector3(0.12, 0.05, 0.055), Color("#a5523c"), 8, 5)
		at(Vector3(0.85, 0, F + 0.45), 0.2, func() -> void:
			b(-0.28, 0.28, 0.0, 0.28, -0.2, 0.2, Color("#a5855a"))
			for k in 8:
				ell(Vector3(-0.18 + (k % 4) * 0.12, 0.31 + 0.04 * (k / 4), -0.08 + (k / 4) * 0.14), Vector3(0.10, 0.05, 0.05), Color("#a84f3c"), 7, 4)
			solid(-0.3, 0.3, -0.22, 0.22, 0.4)))
	var o := lot_of("烤红薯的")
	steam((o.at as Vector3) + Basis(Vector3.UP, o.yaw) * Vector3(-0.35, 1.15, float(o.deep) * 0.5 + 0.55), 0.9, 4)


# ---------------------------------------------------------------- 街南的铺子

## 两个人以后自己开的店：一间青一间梅，眼下空着，门口摆了花，玻璃上贴着「待开张」
func _own_shop(nm: String, col: Color, seed_: int) -> void:
	_shop(nm, {"flip": true, "seed": seed_, "col": col, "dado": col.lerp(Color("#f4eee1"), 0.45), "door": [0.0, 1.2], "bay": [-2.6, 2.6], "front": "lime", "sign": "小 店", "paper": Color("#f4eee1"), "ink": col, "wide": 2.6,
		"awn": [col, Color("#f4eee1")]}, func(F: float, _o: Dictionary) -> void:
		for s: float in [-1.0, 1.0]:
			bx("wood", s * 1.6 - 0.8, s * 1.6 + 0.8, 1.3, 1.34, F - 1.98, F - 1.72)
			bx("wood", s * 1.6 - 0.8, s * 1.6 + 0.8, 1.9, 1.94, F - 1.98, F - 1.72)
			at(Vector3(s * 1.6, 1.34, F - 2.06), 0.0, func() -> void: _pots(0.0, 1.0))
			bx("flat", s * 1.55 - 0.22, s * 1.55 + 0.22, 1.25, 1.75, F - 0.145, F - 0.14, Color("#f6efdc"))
			words("待\n开张", Vector3(s * 1.55, 1.5, F - 0.13), 0.0042, col, 30.0)
			prop("planter_long", Vector3(s * 1.75, 0, F + 0.46), 0.0, 0.95)
			solid(s * 1.75 - 0.7, s * 1.75 + 0.7, F + 0.2, F + 0.75, 0.6)
		prop("boxes", Vector3(0.0, 0.03, F - 1.5), 0.2, 0.8)
		bulb(0.0, 2.2, 2.7, F - 0.9)
		_add_lamp(Vector3(0, 2.2, F + 0.3), Color(1.0, 0.78, 0.50), 6.5, 1.2, 0.5))


## 霓虹字：底板黑，字亮，两边各一道灯管
func _neon(text: String, x: float, y: float, w: float, h: float, z: float, ink: Color, tube_: Color, px: float) -> void:
	if now():      # 灯管拆了，字自己亮
		_fascia(text, x, y, w, h, z, tube_, tube_.lerp(Color("#fffaf0"), 0.35), px)
		halo(Vector3(x, y, z + 0.5), maxf(w, h) * 0.45, tube_, 0.35)
		return
	bx("c", x - w * 0.5, x + w * 0.5, y - h * 0.5, y + h * 0.5, z, z + 0.10, Color("#2a2733"))
	for e: Array in [[x - w * 0.5 + 0.05, x + w * 0.5 - 0.05, y + h * 0.5 - 0.09, y + h * 0.5 - 0.05], [x - w * 0.5 + 0.05, x + w * 0.5 - 0.05, y - h * 0.5 + 0.05, y - h * 0.5 + 0.09], [x - w * 0.5 + 0.05, x - w * 0.5 + 0.09, y - h * 0.5 + 0.05, y + h * 0.5 - 0.05], [x + w * 0.5 - 0.09, x + w * 0.5 - 0.05, y - h * 0.5 + 0.05, y + h * 0.5 - 0.05]]:
		bx("lamp", e[0], e[1], e[2], e[3], z + 0.10, z + 0.13, tube_)
	words(text, Vector3(x, y, z + 0.14), px, ink, 70.0).shaded = false      # 自己亮，夜里不跟着暗
	halo(Vector3(x, y, z + 0.5), maxf(w, h) * 0.55, tube_, 0.55)


## 游戏厅：门脸最宽，里头一排街机亮着屏，门口两张海报、一个摇摇车
func _arcade() -> void:
	_shop("游戏厅", {"flip": true, "seed": 83, "col": Color("#3f4f7a"), "dado": Color("#4f4a72"), "door": [0.0, 1.9], "bay": [-3.9, 3.9], "front": "lime", "key": "redbrick", "deep": 2.6, "rise": 0.9, "pane": false}, func(F: float, o: Dictionary) -> void:
		for k in 6:
			var x := -3.35 + k * 1.34
			if absf(x) > 0.5:
				_cabinet(Vector3(x, 0.03, F - 2.0), 0.0, k)
		for k in 3:
			stool(Vector3(-3.35 + k * 1.34, 0.03, F - 1.25), 0.45, 0.16, Color("#c9473c"))
		_neon("电 子 游 戏", 0.0, 3.62, 5.2, 0.86, F + 0.30, Color("#ffe27a"), Color("#ff5f8a"), 0.0135)
		for s: float in [-1.0, 1.0]:
			_add_lamp(Vector3(s * 2.4, 2.2, F + 0.5), Color(0.75, 0.55, 1.0) if s < 0.0 else Color(0.45, 0.85, 1.0), 7.5, 1.7, 0.55)
			for k in 9:      # 一圈小灯泡
				ell(Vector3(s * (1.05 + k * 0.36), 2.86, F + 0.12), Vector3.ONE * 0.045, [Color("#ffd05a"), Color("#ff7f8a"), Color("#7fe0d0")][k % 3], 6, 4, "lamp")
			bx("flat", s * 4.55 - 0.40, s * 4.55 + 0.40, 1.05, 2.15, 0.0 + F, F + 0.012, [Color("#f0b93a"), Color("#3f9a9e")][0 if s < 0.0 else 1])
			prism(arc(s * 4.55, 1.62, 0.24, 0.24, 12, 0.5, TAU - 0.5), F + 0.012, F + 0.016, Color("#f4eee1"), Transform3D.IDENTITY, "flat")
			bx("flat", s * 4.55 - 0.32, s * 4.55 + 0.32, 1.10, 1.22, F + 0.012, F + 0.016, Color("#c9473c"))
		for k in 9:      # 塑料门帘，当中撩开一道缝
			if k != 4:
				var x := -0.84 + k * 0.21
				r(Vector3(x, 1.50, F - 0.16), Vector3(0.17, 2.1, 0.012), 0.0, 0.0, 0.03 * (4 - k) / 4.0, [Color("#9fd0c8"), Color("#e9b0b8"), Color("#b9c8e6")][k % 3])
		_blade(-5.0, 3.0, "游\n戏\n厅", Color("#3a3560"), Color("#ffd86a"), 1.5, 0.56)
		at(Vector3(4.4, 0, F + 0.75), -0.35, func() -> void:      # 摇摇车
			bx("enamel", -0.42, 0.42, 0.0, 0.26, -0.26, 0.26, Color("#4c7fae"))
			ell(Vector3(0, 0.62, 0), Vector3(0.46, 0.24, 0.22), Color("#e9b23c"), 12, 8, "enamel")
			ell(Vector3(0.40, 0.92, 0), Vector3(0.20, 0.20, 0.18), Color("#e9b23c"), 10, 7, "enamel")
			r(Vector3(0.62, 0.90, 0), Vector3(0.14, 0.06, 0.14), 0.0, 0.0, 0.0, Color("#e0662e"))
			for s: float in [-0.1, 0.1]:
				ell(Vector3(0.53, 0.99, s), Vector3.ONE * 0.03, Color("#2b2a33"), 6, 4)
			rod([Vector3(0.12, 0.80, -0.2), Vector3(0.14, 1.02, 0), Vector3(0.12, 0.80, 0.2)], 0.018, SCHOOL_RED, 5)
			solid(-0.48, 0.70, -0.28, 0.28, 1.0))
		_bike_plain(Vector3(-3.9, 0, F + 0.95), 0.1, Color("#2b2f38"), false)
		_bike_plain(Vector3(-3.5, 0, F + 1.35), -0.06, Color("#c9473c"), false)
		solid(-4.7, -2.7, F + 0.55, F + 1.65, 1.0))


func _cabinet(p: Vector3, yaw: float, k: int) -> void:
	var col: Color = [Color("#c9473c"), Color("#3f6fa0"), Color("#e0a93a"), Color("#2E8B7A"), Color("#7a4f9a"), Color("#d9626f")][k % 6]
	at(p, yaw, func() -> void:
		b(-0.34, 0.34, 0.0, 0.84, -0.34, 0.28, col)
		b(-0.34, 0.34, 0.84, 1.78, -0.34, -0.02, col.darkened(0.15))
		r(Vector3(0, 0.92, 0.18), Vector3(0.68, 0.06, 0.42), 0.0, 0.16, 0.0, Color("#33303c"))
		for s: float in [-0.34, 0.31]:
			b(s, s + 0.03, 0.84, 1.78, -0.02, 0.18, col)
		r(Vector3(0, 1.28, 0.02), Vector3(0.54, 0.42, 0.02), 0.0, -0.18, 0.0, Color("#1f2433"))
		var glow: Color = [Color("#7fd8f0"), Color("#f2a0c0"), Color("#9fe08a"), Color("#f2d06a")][k % 4]
		r(Vector3(0, 1.28, 0.034), Vector3(0.48, 0.36, 0.01), 0.0, -0.18, 0.0, glow, "lamp")
		for q in 4:
			r(Vector3(-0.15 + q * 0.10, 1.20 + 0.05 * ((q + k) % 3), 0.046), Vector3(0.06, 0.05, 0.006), 0.0, -0.18, 0.0, [Color("#2b3a6a"), Color("#c9353c"), Color("#2b3a6a"), Color("#f6f2e6")][(q + k) % 4], "flat")
		bx("lamp", -0.30, 0.30, 1.60, 1.74, 0.16, 0.18, [Color("#ffe6a0"), Color("#ffb0c0"), Color("#b0f0e0")][k % 3])
		b(-0.34, 0.34, 1.57, 1.78, -0.02, 0.16, col.darkened(0.1))
		for s: float in [-0.16, 0.10]:
			rod([Vector3(s, 0.94, 0.2), Vector3(s, 1.04, 0.2)], 0.010, IRON, 4)
			ell(Vector3(s, 1.05, 0.2), Vector3.ONE * 0.026, Color("#d8352c"), 6, 4))


func _net_bar() -> void:
	era_only(["old"], _net_bar_shut)
	era_only(["mil", "now"], _net_bar_open)


## 网吧还没开：空铺面。玻璃上用肥皂画了个大叉，贴着「铺面出租」；里头搭着梯子在刷墙，墙才刷了一半
func _net_bar_shut() -> void:
	_shop("网吧", {"flip": true, "seed": 84, "col": Color("#7d7468"), "dado": Color("#a8a092"), "door": [-1.9, 1.1], "bay": [-2.6, 2.6], "front": "lime"}, func(F: float, _o: Dictionary) -> void:
		var z := F - 0.13
		for s: float in [-1.0, 1.0]:      # 肥皂画的叉
			r(Vector3(0.62, 1.72, z), Vector3(2.0, 0.07, 0.004), 0.0, 0.0, s * 0.72, Color("#f1f0ea"), "flat")
			r(Vector3(0.66, 1.66, z), Vector3(1.8, 0.03, 0.004), 0.0, 0.0, s * 0.75, Color("#f1f0ea"), "flat")
		bx("flat", 1.55, 2.45, 1.18, 2.22, z, z + 0.006, Color("#e9dfc4"))
		words("铺面\n出租", Vector3(2.0, 1.82, z + 0.02), 0.0070, Color("#b3362c"), 45.0)
		for k in 7:      # 底下一排电话，撕走了两条
			if k != 2 and k != 5:
				bx("flat", 1.58 + k * 0.122, 1.68 + k * 0.122, 1.22, 1.44, z + 0.006, z + 0.010, Color("#f6f1e2"))
				bx("flat", 1.615 + k * 0.122, 1.645 + k * 0.122, 1.24, 1.42, z + 0.010, z + 0.012, Color("#6b6560"))
		# 原先的招牌拆了，只剩两只铁架子和一块没晒着的印子
		bx("fresh", -0.9, 2.1, 2.98, 3.36, F + 0.005, F + 0.012)
		for x: float in [-0.5, 1.7]:
			rod([Vector3(x, 3.1, F), Vector3(x, 3.1, F + 0.34), Vector3(x, 3.34, F + 0.34)], 0.018, Color("#8a5a44"), 4)
		# 里头：人字梯、一桶灰、滚子，后墙白了半截
		bx("fresh", -2.3, 0.3, 0.9, 2.6, F - 1.97, F - 1.95)
		at(Vector3(0.4, 0.03, F - 1.25), 0.35, func() -> void:
			for s: float in [-1.0, 1.0]:
				for q: float in [-0.26, 0.26]:
					rod([Vector3(q, 0, s * 0.42), Vector3(q * 0.7, 1.9, 0)], 0.024, WOOD_L, 5)
				for k in 5:
					rod([Vector3(-0.24, 0.3 + k * 0.33, s * (0.35 - k * 0.073)), Vector3(0.24, 0.3 + k * 0.33, s * (0.35 - k * 0.073))], 0.016, WOOD_L, 4))
		cyl("enamel", Vector3(1.5, 0.03, F - 0.9), 0.17, 0.15, 0.30, 12, Color("#8a9aa4"))
		cyl("flat", Vector3(1.5, 0.32, F - 0.9), 0.15, 0.15, 0.01, 12, Color("#efe9da"))
		bulb(0.6, F - 1.2, 2.55, 2.1)
		_bike_plain(Vector3(1.3, 0, F + 0.62), 0.05, Color("#2b2f38"), false)
		solid(0.3, 2.2, F + 0.3, F + 1.0, 1.0))


func _net_bar_open() -> void:
	_shop("网吧", {"flip": true, "seed": 84, "col": Color("#4a6a8a"), "dado": Color("#5f7f9a"), "door": [-1.9, 1.1], "bay": [-2.6, 2.6], "front": "lime"}, func(F: float, _o: Dictionary) -> void:
		for k in 4:
			at(Vector3(-0.75 + k * 0.92, 0.03, F - 1.45), 0.0, func() -> void:
				b(-0.42, 0.42, 0.68, 0.72, -0.34, 0.34, Color("#c9a878"))
				b(-0.40, -0.37, 0.0, 0.68, -0.32, 0.32, Color("#a98a60"))
				b(-0.21, 0.21, 0.80, 1.16, -0.26, 0.06, Color("#d9d4c4"))
				bx("lamp", -0.17, 0.17, 0.84, 1.12, 0.06, 0.066, [Color("#8fd0f0"), Color("#a0e0c0"), Color("#8fb0f0"), Color("#f0c8a0")][k])
				b(-0.18, 0.18, 0.72, 0.745, 0.14, 0.28, Color("#e6e0d0"))
				b(-0.24, 0.24, 0.42, 0.95, 0.62, 0.68, Color("#3f5f8f")))
		_neon("网 吧", 0.6, 3.30, 2.6, 0.66, F + 0.34, Color("#d8f4ff"), Color("#4fb8ff"), 0.0115)
		at(Vector3(-2.3, 0, F - 0.16), 0.55, func() -> void:      # 敞着一半的玻璃门，贴满了字条
			bx("enamel", 0.0, 0.95, 0.10, 2.56, -0.02, 0.02, Color("#4a6a8a"))
			bx("glass", 0.08, 0.87, 0.30, 2.46, 0.02, 0.026, Color(0.3, 0.3, 0.1))
			for k in 8:
				var c: Color = [Color("#f6efdc"), Color("#f2d06a"), Color("#e9a0a8"), Color("#a9d2c4")][k % 4]
				bx("flat", 0.12 + (k % 3) * 0.25, 0.32 + (k % 3) * 0.25, 0.95 + (k / 3) * 0.42, 1.26 + (k / 3) * 0.42 - 0.05 * (k % 2), 0.027, 0.030, c)
				bx("flat", 0.15 + (k % 3) * 0.25, 0.28 + (k % 3) * 0.25, 1.10 + (k / 3) * 0.42, 1.13 + (k / 3) * 0.42, 0.030, 0.032, Color("#3a2a28")))
		_add_lamp(Vector3(0.6, 2.1, F + 0.4), Color(0.50, 0.78, 1.0), 7.0, 1.5, 0.5)
		for k in 3:
			bx("flat", 0.1 + k * 0.72, 0.58 + k * 0.72, 1.55, 2.10, F - 0.145, F - 0.14, [Color("#f2d06a"), Color("#d9626f"), Color("#7fc0b0")][k])
			bx("flat", 0.16 + k * 0.72, 0.52 + k * 0.72, 1.72, 1.94, F - 0.14, F - 0.137, Color("#2b3a5a"))
		_bike_plain(Vector3(1.4, 0, F + 0.62), 0.05, Color("#2f6f66"))
		_bike_plain(Vector3(1.1, 0, F + 1.02), -0.06, Color("#2b2f38"), false)
		solid(0.2, 2.3, F + 0.3, F + 1.3, 1.0))


func _diner() -> void:
	_shop("小饭馆", {"flip": true, "seed": 85, "col": Color("#a8403a"), "dado": Color("#d8a878"), "door": [0.2, 1.2], "bay": [-2.4, 2.4], "front": "lime", "stacks": [[2.1, 1.2]], "sign": "家 常 菜", "paper": Color("#c9362f"), "ink": Color("#fbe6a8"), "wide": 3.6, "px": 0.0108}, func(F: float, _o: Dictionary) -> void:
		for k in 2:
			_table(Vector3(-1.45 + k * 2.9, 0.03, F - 1.0), 0.3 * k)
		bx("flat", -2.2, 2.2, 1.55, 2.35, F - 1.97, F - 1.955, Color("#c9473c"))
		for k in 7:
			bx("flat", -2.05 + k * 0.62, -1.57 + k * 0.62, 1.63, 2.27, F - 1.955, F - 1.95, Color("#f6ecd0"))
			bx("flat", -1.99 + k * 0.62, -1.70 + k * 0.62, 1.95, 2.02, F - 1.95, F - 1.946, Color("#8a2f2a"))
			bx("flat", -1.99 + k * 0.62, -1.76 + k * 0.62, 1.78, 1.84, F - 1.95, F - 1.946, Color("#8a2f2a"))
		_tube_light(0.0, 2.56, F - 0.9, 6.5, 1.5, 0.6, Color(1.0, 0.80, 0.50))
		for s: float in [-1.0, 1.0]:
			lantern(Vector3(s * 2.1, 2.92, F + 0.5), 1.1)
			halo(Vector3(s * 2.1, 2.5, F + 0.5), 0.8, Color(1.0, 0.42, 0.24), 0.7)
		_table(Vector3(-1.6, 0, F + 1.35), 0.2)
		at(Vector3(1.45, 0, F + 0.42), 0.0, func() -> void:      # 鱼缸：铁架子，三条鲤鱼，咕嘟着泡
			legs(-0.48, 0.48, -0.2, 0.2, 0.55, 0.02, IRON)
			bx("flat", -0.48, 0.48, 0.60, 1.02, -0.20, 0.20, Color("#7fc0c8"))
			bx("lamp", -0.46, 0.46, 1.10, 1.13, -0.05, 0.05, Color("#dff4f0"))
			for e: Array in [[-0.5, 0.5, 0.55, 0.60], [-0.5, 0.5, 1.06, 1.10]]:
				bx("enamel", e[0], e[1], e[2], e[3], -0.22, 0.22, Color("#3f5f5a"))
			for k in 3:
				var p := Vector3(-0.26 + k * 0.26, 0.74 + 0.09 * (k % 2), 0.205)
				ell(p, Vector3(0.10, 0.045, 0.012), [Color("#e0662e"), Color("#4a4440"), Color("#f2ede0")][k], 10, 6)
				tri("flat", p + Vector3(-0.08, 0, 0.004), p + Vector3(-0.15, 0.05, 0.004), p + Vector3(-0.15, -0.05, 0.004), Vector3.BACK, [Color("#e0662e"), Color("#4a4440"), Color("#f2ede0")][k])
				ell(Vector3(0.38, 0.72 + k * 0.10, 0.204), Vector3.ONE * 0.018, Color("#f4fbfa"), 5, 3)
			solid(-0.52, 0.52, -0.24, 0.24, 1.1))
		at(Vector3(2.35, 0, F + 0.45), 0.0, func() -> void:
			_crate(Color("#2f7a5b"))
			at(Vector3(0.0, 0.30, 0.0), 0.05, func() -> void: _crate(Color("#c9573c")))
			solid(-0.28, 0.28, -0.2, 0.2, 0.7)))
	var o := lot_of("小饭馆")
	steam((o.at as Vector3) + Basis(Vector3.UP, float(o.yaw) + PI) * Vector3(2.1, 4.4, 1.2), 1.2, 4)


func _salon() -> void:
	_shop("理发店", {"flip": true, "seed": 86, "col": Color("#c0607a"), "dado": Color("#f0c8cc"), "door": [-1.3, 1.05], "bay": [-1.9, 1.95], "front": "lime"}, func(F: float, _o: Dictionary) -> void:
		for k in 2:
			var x := 0.1 + k * 1.3
			bx("enamel", x - 0.46, x + 0.46, 0.98, 2.26, F - 1.98, F - 1.95, Color("#f6f2ec"))
			bx("shiny", x - 0.40, x + 0.40, 1.04, 2.20, F - 1.95, F - 1.945, Color("#c2d8da"))
			_barber_chair(Vector3(x, 0.03, F - 1.15), 0.2 - 0.4 * k)
		for k in 7:
			ell(Vector3(-0.35 + k * 0.33, 2.38, F - 1.94), Vector3.ONE * 0.05, Color("#fff0cc"), 6, 4, "lamp")
		_tube_light(0.4, 2.56, F - 0.9, 6.0, 1.4, 0.6, Color(1.0, 0.86, 0.84))
		_neon("美 发", 0.0, 3.30, 2.4, 0.64, F + 0.34, Color("#ffd8e4"), Color("#ff6f9a"), 0.0112)
		_barber_pole(Vector3(-2.15, 1.45, F + 0.26))
		_barber_pole(Vector3(2.2, 1.45, F + 0.26))
		small(func() -> void:
			for q: Array in [[0.0, "bob"], [0.85, "short"], [1.5, "braids"]]:
				bx("flat", float(q[0]) - 0.24, float(q[0]) + 0.24, 1.5, 2.1, F - 0.145, F - 0.14, Color("#f8e6e2"))
				_head(q[0], 1.80, F - 0.138, 0.14, q[1], Color("#c84f62"))
			prop("pots_row", Vector3(0.9, 0, F + 0.36), 0.0, 0.85)))


## 琴行：橱窗里一架立式钢琴，墙上挂着一排吉他，门口一只音箱
func _music_shop() -> void:
	_shop("琴行", {"flip": true, "seed": 87, "col": Color("#5a4636"), "dado": Color("#a8845c"), "door": [1.75, 1.05], "bay": [-2.4, 2.4], "front": "oldbrick", "sign": "知 音 琴 行", "paper": Color("#3a2a24"), "ink": Color("#e8bf62"), "wide": 3.8,
		"awn": [Color("#8a3a34"), Color("#e9dcc0")]}, func(F: float, _o: Dictionary) -> void:
		for k in 6:
			_guitar(Vector3(-2.05 + k * 0.58, 1.42, F - 1.93), k)
		at(Vector3(-1.2, 0.03, F - 0.95), 0.0, func() -> void:      # 立式钢琴，键盘朝街
			b(-0.75, 0.75, 0.0, 1.24, -0.32, 0.0, Color("#3a2622"))
			b(-0.75, 0.75, 0.62, 0.72, 0.0, 0.28, Color("#3a2622"))
			bx("flat", -0.68, 0.68, 0.72, 0.735, 0.04, 0.26, Color("#f4f0e4"))
			for k in 20:
				if k % 7 not in [2, 6]:
					bx("flat", -0.64 + k * 0.065, -0.605 + k * 0.065, 0.735, 0.75, 0.04, 0.16, Color("#241d20"))
			for s: float in [-0.7, 0.7]:
				b(s - 0.05, s + 0.05, 0.0, 0.62, 0.16, 0.26, Color("#3a2622"))
			bx("flat", -0.26, 0.26, 0.92, 1.18, 0.0, 0.01, Color("#f6efdc")))
		prop("drum_set", Vector3(0.45, 0.03, F - 1.1), 0.0, 0.8)
		_tube_light(-0.6, 2.56, F - 0.8, 6.0, 1.4, 0.55, Color(1.0, 0.80, 0.52))
		for k in 5:      # 玻璃上画的一行音符
			var x := -2.0 + k * 0.62
			ell(Vector3(x, 1.72 + 0.10 * (k % 3), F - 0.14), Vector3(0.06, 0.045, 0.004), Color("#f6e6a6"), 8, 4, "flat")
			bx("flat", x + 0.045, x + 0.06, 1.72 + 0.10 * (k % 3), 2.02 + 0.10 * (k % 3), F - 0.143, F - 0.138, Color("#f6e6a6"))
		at(Vector3(-2.55, 0, F + 0.42), 0.2, func() -> void:
			b(-0.26, 0.26, 0.0, 0.86, -0.2, 0.2, Color("#33292c"))
			_disc("c", Vector3(0, 0.30, 0.205), 0.18, Color("#6f6a72"), 16)
			_disc("c", Vector3(0, 0.66, 0.205), 0.09, Color("#6f6a72"), 12)
			solid(-0.28, 0.28, -0.22, 0.22, 0.9)))


func _guitar(p: Vector3, k: int) -> void:
	var col: Color = [Color("#c98a4a"), Color("#a8402f"), Color("#e0b46a"), Color("#3f5f6f"), Color("#7a3f2c"), Color("#d8c090")][k % 6]
	prism(arc(p.x, p.y, 0.19, 0.17, 14, 0.0, TAU - 0.42), p.z, p.z + 0.07, col)
	prism(arc(p.x, p.y + 0.25, 0.145, 0.14, 14, 0.0, TAU - 0.42), p.z, p.z + 0.07, col)
	_disc("c", Vector3(p.x, p.y + 0.14, p.z + 0.073), 0.055, Color("#2a2024"), 10)
	b(p.x - 0.025, p.x + 0.025, p.y + 0.30, p.y + 0.86, p.z + 0.06, p.z + 0.085, Color("#4a3226"))
	b(p.x - 0.045, p.x + 0.045, p.y + 0.86, p.y + 1.0, p.z + 0.05, p.z + 0.08, col.darkened(0.3))


## 旧货店：货比铺子多，一直摆到街上。旧电视、收音机、挂钟、沙发、冰箱、藤椅
func _junk_shop() -> void:
	_shop("旧货店", {"flip": true, "seed": 88, "col": Color("#7a6a4a"), "dado": Color("#a89468"), "door": [0.0, 3.4], "bay": [-1.7, 1.7], "key": "oldbrick", "front": "mudwall", "sign": "旧 货", "paper": Color("#e9dcb8"), "ink": Color("#5a3a2a"), "wide": 2.6, "px": 0.0108}, func(F: float, _o: Dictionary) -> void:
		_shelf(-1.6, 1.6, 0.6, 2.3, F - 1.96, 0.5, 0.34)
		for k in 3:
			_clock_face(Vector3(-1.1 + k * 1.1, 2.40, F - 1.56), 0.17, 3.0 + k * 2.0, 20.0)
		prop("fridge_old", Vector3(1.25, 0.03, F - 0.9), -0.3, 0.95)
		prop("tv_old", Vector3(-1.0, 0.03, F - 0.7), 0.25, 1.0)
		_tube_light(0.0, 2.56, F - 0.9, 5.6, 1.3, 0.5, Color(1.0, 0.78, 0.50))
		prop("sofa_old", Vector3(-1.75, 0, F + 0.75), 0.12, 0.95)
		solid(-2.7, -0.8, F + 0.3, F + 1.2, 0.8)
		at(Vector3(1.9, 0, F + 0.7), -0.2, func() -> void:
			b(-0.6, 0.6, 0.62, 0.67, -0.35, 0.35, WOOD_L)
			legs(-0.55, 0.55, -0.3, 0.3, 0.62, 0.025, WOOD_L)
			prop("boombox", Vector3(-0.25, 0.67, 0), 0.2, 0.9)
			for k in 3:
				_kettle(Vector3(0.16 + 0.16 * k, 0.67, 0.12 * (k % 2) - 0.05), [Color("#c9a24a"), Color("#5f8a80"), Color("#b9bfc2")][k], 0.6)
			solid(-0.62, 0.62, -0.36, 0.36, 0.9))
		prop("thermos_old", Vector3(0.95, 0, F + 0.45), 0.0, 1.0)
		prop("tyre", Vector3(2.45, 0.02, F + 0.30), 0.0, 0.9))


# ---------------------------------------------------------------- 中学

const M_F := 4.75

## 三层红砖楼，正中的楼梯间往上拔出一截，四面的钟。窗户一扇挨一扇，吃一天太阳
func _middle() -> void:
	var o := lot_of("中学教学楼")
	var l: float = o.long
	var h: float = o.h
	at(Vector3(pt([87.0, 0]).x, 0, (o.at as Vector3).z), 0.0, func() -> void:      # 原点对着大门，楼比大门偏东 0.65 米
		var off := (o.at as Vector3).x - pt([87.0, 0]).x
		at(Vector3(off, 0, 0), 0.0, func() -> void:
			side(l, M_F * 2.0, 0, func(w: float) -> void:
				var it: Array = [["double", -off, 2.2, 2.7, Color("#8a3f34")]]
				for f in 3:
					for k in 10:
						var x := -off + (1.0 if k % 2 else -1.0) * (3.55 + (k / 2) * 2.75)
						if absf(x) < w * 0.5 - 0.9:
							it.append(["win", x, 1.05 + f * 3.3, 1.7, 1.7, Color("#e9e2d0")])
					if f > 0:
						it.append(["win", -off - 0.75, 1.15 + f * 3.3, 1.0, 1.9, Color("#e9e2d0")])
						it.append(["win", -off + 0.75, 1.15 + f * 3.3, 1.0, 1.9, Color("#e9e2d0")])
				for s: float in [-1.0, 1.0]:
					it.append(["pipe", -off + s * 2.2])
				it.append_array([["ivy", -14.9, 2.6, 1.3, 2.6, 150], ["ivy", -15.4, 6.0, 0.8, 1.8, 70], ["ivy", 15.2, 2.2, 1.2, 2.1, 120]])
				face(w, h, pick({"old": "redbrick", "now": "repaint"}), it, true, false)
				for y: float in [3.05, 6.35]:
					bx("lime", -w * 0.5, w * 0.5, y, y + 0.24, 0.0, 0.05)
				bx("dado", -w * 0.5, -off - 1.3, 0.34, 0.86, 0.0, 0.045)
				bx("dado", -off + 1.3, w * 0.5, 0.34, 0.86, 0.0, 0.045)
				for s: float in [-1.0, 1.0]:      # 中间两道壁柱
					bx("lime", -off + s * 1.75 - 0.20, -off + s * 1.75 + 0.20, 0.0, h + 2.9, -0.05, 0.14))
			for i: int in [1, 2, 3]:
				side(l, M_F * 2.0, i, func(w: float) -> void:
					var it: Array = [["pipe", w * 0.5 - 0.6]]
					var m := int(w / 3.2)
					for f in 3:
						for k in m:
							if i == 2 or k == 1:
								it.append(["win", (k + 0.5 - m * 0.5) * 3.1, 1.05 + f * 3.3, 1.5, 1.6, Color("#e9e2d0")])
					if i != 2:
						it.append(["ivy", -w * 0.28, 2.6, 1.3, 2.5, 150])
					face(w, h, pick({"old": "redbrick", "now": "repaint"}), it, true, false)
					for y: float in [3.05, 6.35]:
						bx("lime", -w * 0.5, w * 0.5, y, y + 0.24, 0.0, 0.05))
			bx("cellar", -l * 0.5 + 0.26, l * 0.5 - 0.26, 0.0, h - 0.04, -M_F + 0.26, M_F - 0.30)
			bx("felt", -l * 0.5 + 0.2, l * 0.5 - 0.2, h - 0.04, h + 0.02, -M_F + 0.2, M_F - 0.2)
			for i in 4:
				side(l, M_F * 2.0, i, func(w: float) -> void:
					bx("redbrick", -w * 0.5, w * 0.5, h - 0.01, h + 0.75, -0.24, 0.0)
					bx("lime", -w * 0.5 - 0.06, w * 0.5 + 0.06, h + 0.75, h + 0.88, -0.30, 0.08)
					bx("lime", -w * 0.5, w * 0.5, h - 0.14, h + 0.02, 0.0, 0.07)))
		# 钟楼：四米见方，绿铁皮的尖顶
		at(Vector3(0, h, M_F - 2.0), 0.0, func() -> void:
			bx("redbrick", -1.95, 1.95, 0.0, 3.4, -2.0, 2.0)
			for i in 4:
				side(3.9, 4.0, i, func(w: float) -> void:
					bx("lime", -w * 0.5 - 0.08, w * 0.5 + 0.08, 2.9, 3.12, 0.0, 0.10)
					bx("lime", -w * 0.5 - 0.16, w * 0.5 + 0.16, 3.36, 3.56, -0.2, 0.20)
					_clock_face(Vector3(0, 1.85, 0.04), 0.86, 7.0, 40.0)
					halo(Vector3(0, 1.85, 0.3), 1.5, Color(1.0, 0.84, 0.56), 0.6))
			for i in 4:
				side(4.3, 4.4, i, func(w: float) -> void:
					tri("iron", Vector3(-w * 0.5, 3.56, 0), Vector3(w * 0.5, 3.56, 0), Vector3(0, 5.6, -2.18), Vector3(0, 0.73, 0.68), Color("#4f8a78")))
			rod([Vector3(0, 5.5, 0), Vector3(0, 6.7, 0)], 0.04, IRON, 6)
			ell(Vector3(0, 6.2, 0), Vector3.ONE * 0.12, BRASS, 8, 6, "shiny"))
		at(Vector3(0, 0, M_F), 0.0, func() -> void:
			# 门廊：两根圆柱、台阶、校名
			for s: float in [-1.0, 1.0]:
				cyl("lime", Vector3(s * 1.9, 0.30, 1.5), 0.20, 0.17, 2.75, 14)
				cyl("stone", Vector3(s * 1.9, 0.0, 1.5), 0.28, 0.26, 0.34, 14)
				solid(s * 1.9 - 0.25, s * 1.9 + 0.25, 1.25, 1.75, 3.0)
				at(Vector3(s * 2.9, 0, 0.55), 0.0, func() -> void:
					prop("planter_long", Vector3.ZERO, 0.0, 1.0)
					solid(-0.75, 0.75, -0.3, 0.3, 0.6))
			bx("lime", -2.3, 2.3, 3.05, 3.40, 0.0, 1.85)
			bx("stone", -2.4, 2.4, 3.40, 3.50, 0.0, 1.95)
			for k in 2:
				bx("stone", -2.2 - 0.3 * (1 - k), 2.2 + 0.3 * (1 - k), 0.0, 0.07 * (k + 1), 0.0, 1.9 + 0.3 * (1 - k))
			for k in 4:
				var x := -1.35 + k * 0.9
				bx("enamel", x - 0.34, x + 0.34, 3.56, 4.24, 1.55, 1.60, SCHOOL_RED)
				words("河畔中学"[k], Vector3(x, 3.90, 1.61), 0.0098, Color("#fbeecb"), 80.0)
			_horn(Vector3(-2.75, 4.5, 0.06), 0.0)
			_horn(Vector3(2.75, 4.5, 0.06), 0.0)
			ell(Vector3(0, 2.94, 1.0), Vector3(0.16, 0.09, 0.16), Color("#ffe6b0"), 10, 6, "lamp")
			_add_lamp(Vector3(0, 2.5, 1.6), Color(1.0, 0.78, 0.50), 9.0, 1.4)
			halo(Vector3(0, 2.9, 1.0), 0.9, Color(1.0, 0.76, 0.44), 0.8)))


func _middle_yard() -> void:
	slab("walk", PackedVector2Array([Vector2(84.6, 29.0), Vector2(89.4, 29.0), Vector2(89.4, 44.5), Vector2(84.6, 44.5)]), 0.006)
	slab("yard_ground", PackedVector2Array([Vector2(74.0, 41.6), Vector2(105.0, 41.6), Vector2(105.0, 44.6), Vector2(74.0, 44.6)]), 0.004)
	slab("tarmac", PackedVector2Array([Vector2(91.2, 31.4), Vector2(104.8, 31.4), Vector2(104.8, 40.6), Vector2(91.2, 40.6)]), 0.008)
	slab("tarmac", PackedVector2Array([Vector2(74.0, 41.0), Vector2(104.6, 41.0), Vector2(104.6, 42.5), Vector2(74.0, 42.5)]), 0.010, Color(0.92, 0.72, 0.62))
	_hoop(pt([92.6, 36.0]), PI * 0.5)
	_hoop(pt([103.4, 36.0]), -PI * 0.5)
	small(func() -> void:
		at(pt([98.0, 36.0]), 0.0, func() -> void:      # 球场的白线
			for e: Array in [[-6.3, 6.3, 4.1, 4.17], [-6.3, 6.3, -4.17, -4.1], [-6.3, -6.23, -4.1, 4.1], [6.23, 6.3, -4.1, 4.1], [-0.035, 0.035, -4.1, 4.1], [-5.0, -2.2, -1.2, -1.14], [-5.0, -2.2, 1.14, 1.2], [2.2, 5.0, -1.2, -1.14], [2.2, 5.0, 1.14, 1.2], [-2.26, -2.2, -1.2, 1.2], [2.2, 2.26, -1.2, 1.2]]:
				bx("chalk", e[0], e[1], 0.0, 0.016, e[2], e[3], CHALK)
			for k in 16:
				var a := TAU * k / 16.0
				bc("chalk", Vector3(cos(a) * 1.2, 0.014, sin(a) * 1.2), Vector3(0.40, 0.006, 0.06), -a + PI * 0.5, 0.0, CHALK))
		prop("football_old", pt([95.0, 38.2]), 0.0, 1.1)
		prop("basket_flat", pt([92.0, 42.9]), 0.3, 1.0)
		for k in 4:      # 煤渣跑道：三条道、起跑线、道号
			bx("chalk", 74.0, 104.6, 0.0, 0.018, -42.5 + k * 0.50 - 0.025, -42.5 + k * 0.50 + 0.025, CHALK)
		bx("chalk", 92.97, 93.05, 0.0, 0.018, -42.5, -41.0, CHALK)
		for k in 3:
			for q in k + 1:
				bx("chalk", 92.3 + q * 0.16, 92.36 + q * 0.16, 0.0, 0.018, -42.38 + k * 0.5, -42.12 + k * 0.5, CHALK))
	_flag(pt([81.4, 40.2]), 10.0)
	for q: Array in [[[77.6, 33.2], 0.0], [[80.8, 33.2], 0.0]]:
		_ping_pong(pt(q[0]), q[1])
	at(pt([91.9, 43.2]), 0.0, func() -> void: _bench_long(Vector3.ZERO, 2.0))
	at(pt([97.0, 43.2]), 0.0, func() -> void: _bench_long(Vector3.ZERO, 2.0))
	tree(pt([82.6, 31.6]), 3.5, 9.0, 3.0, "huai", 0.9)
	tree(pt([91.2, 31.0]), 3.4, 8.4, 2.6, "huai", 0.8)
	tree(pt([76.2, 42.2]), 3.3, 8.4, 2.7, "huai", 0.8)
	tree(pt([104.6, 42.6]), 3.3, 8.2, 2.4, "huai", 0.7)


## 中学大门：红砖门柱、伸出来的水泥横匾、半开的推拉门、边上一间传达室的窗
func _middle_gate() -> void:
	at(pt([87.0, 29.9]), 0.0, func() -> void:      # +Z 朝街（南）
		for s: float in [-1.0, 1.0]:
			bx("redbrick", s * 3.3 - 0.36, s * 3.3 + 0.36, 0.0, 3.5, -0.36, 0.36)
			bx("stone", s * 3.3 - 0.42, s * 3.3 + 0.42, 0.0, 0.55, -0.42, 0.42)
			bx("lime", s * 3.3 - 0.44, s * 3.3 + 0.44, 3.5, 3.68, -0.44, 0.44)
			solid(s * 3.3 - 0.4, s * 3.3 + 0.4, -0.4, 0.4, 3.4)
			ell(Vector3(s * 3.3, 3.88, 0), Vector3.ONE * 0.20, Color("#fff0cc"), 12, 8, "lamp")
			halo(Vector3(s * 3.3, 3.88, 0), 0.9, Color(1.0, 0.78, 0.46), 0.8)
		bx("lime", -3.0, 3.0, 3.72, 4.42, -0.14, 0.14)
		bx("stone", -3.1, 3.1, 4.42, 4.54, -0.20, 0.20)
		for s: float in [1.0, -1.0]:
			at(Vector3.ZERO, 0.0 if s > 0.0 else PI, func() -> void:
				words("河 畔 中 学" if s > 0.0 else "好 好 学 习", Vector3(0, 4.07, 0.15), 0.0118, SCHOOL_RED, 80.0))
		era_only(["now"], func() -> void: _led(Vector3(0, 3.44, 0.16), 5.2, 0.46, "欢迎回到学校　今天也要好好吃饭　放学请走斑马线", 0.0072))
		at(Vector3(-2.0, 0, -0.34), 0.0, func() -> void:      # 拉开了的铁门
			for y: float in [0.14, 0.9, 1.9]:
				rod([Vector3(-3.0, y, 0), Vector3(0.0, y, 0)], 0.025, IRON_GREEN, 5)
			for k in 16:
				rod([Vector3(-3.0 + k * 0.2, 0.06, 0), Vector3(-3.0 + k * 0.2, 2.1, 0)], 0.014, IRON_GREEN, 4)
			solid(-3.0, 0.0, -0.06, 0.06, 2.0))
		_add_lamp(Vector3(0, 3.0, 1.2), Color(1.0, 0.76, 0.46), 9.5, 1.3)
		bx("enamel", 2.98, 3.62, 0.9, 3.0, 0.36, 0.39, Color("#f4f1e6"))
		words("河\n畔\n中\n学", Vector3(3.3, 1.95, 0.40), 0.0076, Color("#2b2a33"), 50.0))


## 车棚：石棉瓦顶，一溜自行车头朝里
func _shed() -> void:
	at(pt([70.8, 37.25]), PI * 0.5, func() -> void:      # 墙在西，+Z 朝东
		for k in 5:
			var x := -6.0 + k * 3.0
			rod([Vector3(x, 0, 2.4), Vector3(x, 2.2, 2.4)], 0.04, GREEN, 6)
			rod([Vector3(x, 2.2, 2.4), Vector3(x, 2.55, 0.0)], 0.028, GREEN, 5)
		quad("iron", Vector3(-6.25, 2.22, 2.7), Vector3(6.25, 2.22, 2.7), Vector3(6.25, 2.62, 0.0), Vector3(-6.25, 2.62, 0.0), Vector3(0, 0.98, 0.15), Color("#a9a59c"))
		quad("c", Vector3(-6.25, 2.20, 2.7), Vector3(6.25, 2.20, 2.7), Vector3(6.25, 2.60, 0.0), Vector3(-6.25, 2.60, 0.0), Vector3(0, -0.98, -0.15), Color("#7f7a72"))
		for k in 9:
			_bike_plain(Vector3(-5.4 + k * 1.28 + 0.2 * (k % 2), 0, 1.15), PI * 0.5 - 0.15 + 0.08 * (k % 3), [Color("#2b2f38"), Color("#2f6f66"), Color("#a8384a"), Color("#3f5f8f")][k % 4], k % 3 != 0)
		bx("enamel", -0.75, 0.75, 1.78, 2.12, 2.5, 2.53, Color("#2f5f9e"))
		words("车 棚", Vector3(0, 1.95, 2.54), 0.0056, Color("#f4f1e6"), 40.0)
		_add_lamp(Vector3(0, 2.0, 1.8), Color(1.0, 0.78, 0.50), 7.0, 1.0))


# ---------------------------------------------------------------- 墙、夹道、路面

func _avenue_walls() -> void:
	# 中学临街的墙：市重点的榜、宣传栏。里头那一面吃太阳的是教学楼，墙背阴
	by([67.75, 27.28], [84.23, 28.46], 3.6, [75, 24], func() -> void:
		_climb(Vector3(0.0, 2.2, 0.10), 1.6, 0.7, 120)
		_climb(Vector3(0.2, 2.9, -0.02), 1.8, 0.24, 60))
	by([67.75, 27.28], [84.23, 28.46], 7.6, [75, 24], func() -> void: _say(0.0, "团结 勤奋 求实", SCHOOL_RED, 4.6))
	by([67.75, 27.28], [84.23, 28.46], 12.6, [80, 24], func() -> void:
		prop("notice_board", Vector3(0, 0, 0.30), 0.0, 1.05)
		solid(-0.9, 0.9, 0.0, 0.5, 2.0))
	by([89.79, 28.09], [106.84, 24.05], 1.9, [92, 23], func() -> void: _honour())
	# 东大街的地铁口嵌在墙里：墙在 town3d 的 wall_gap 里让开五米
	Mouth.build(self, pt([96.24, 25.49]), -0.2327, {"名": "东大街", "字": "A", "色": "#D9364F", "深": 3.9})
	by([89.79, 28.09], [106.84, 24.05], 11.6, [100, 21], func() -> void:
		_climb(Vector3(0.0, 2.1, 0.10), 1.4, 0.8, 110)
		_climb(Vector3(0.0, 2.9, -0.02), 1.6, 0.24, 60))
	# 东大街中段那堵长墙
	by([43.63, 28.58], [54.99, 30.08], 2.4, [50, 26], func() -> void:
		_climb(Vector3(0.0, 2.2, 0.10), 1.4, 0.7, 110)
		_climb(Vector3(0.2, 2.9, -0.02), 1.6, 0.24, 60))
	by([43.63, 28.58], [54.99, 30.08], 6.0, [50, 26], func() -> void:
		_film_posters())
	by([49.2, 30.21], [64.43, 27.49], 5.0, [56, 24], func() -> void:      # 一溜停着的车，给逛游戏厅的
		for k in 4:
			_bike_plain(Vector3(-1.5 + k * 0.95, 0, 0.62), PI * 0.5 - 0.22, [Color("#3f5f8f"), Color("#c9473c"), Color("#2b2f38"), Color("#2f6f66")][k], k % 2 == 0)
		solid(-2.0, 1.8, 0.0, 1.25, 1.0)
		_climb(Vector3(0.0, 2.45, 0.10), 1.5, 0.4, 80)
		_climb(Vector3(0.2, 2.9, -0.02), 1.7, 0.24, 60))
	by([49.2, 30.21], [64.43, 27.49], 8.8, [58, 24], func() -> void:
		_say(0.0, "讲究卫生", Color("#3f7463"))
		prop("trash_bins", Vector3(2.4, 0, 0.42), 0.0, 0.95)
		solid(1.7, 3.1, 0.1, 0.8, 1.1))
	by([49.2, 30.21], [64.43, 27.49], 12.6, [60, 24], func() -> void:
		_climb(Vector3(0.0, 1.9, 0.10), 1.1, 0.9, 100)
		_mailbox(1.7))
	# 中学院里那几面
	by([106.0, 30.0], [106.0, 56.5], 6.0, [98, 36], func() -> void:
		_say(0.0, "友谊第一", SCHOOL_RED, 3.2)
		_climb(Vector3(4.2, 1.6, 0.08), 1.5, 0.8, 110))
	by([70.0, 30.0], [84.0, 30.0], 9.4, [78, 36], func() -> void: _big_board())
	by([90.0, 30.0], [106.0, 30.0], 8.0, [98, 36], func() -> void:
		_climb(Vector3(0.0, 1.7, 0.08), 2.2, 0.75, 140)
		_climb(Vector3(0.2, 2.45, -0.02), 2.5, 0.22, 80))


## 市重点的榜：红纸黑字，一列一列的名字，最前头两朵大红花
func _honour() -> void:
	bx("wood", -2.0, 2.0, 0.75, 2.45, 0.0, 0.07)
	bx("flat", -1.92, 1.92, 0.82, 2.38, 0.07, 0.075, Color("#c9352c"))
	quad(along("rooftile"), Vector3(-2.2, 2.44, 0.5), Vector3(2.2, 2.44, 0.5), Vector3(2.2, 2.68, 0.0), Vector3(-2.2, 2.68, 0.0), Vector3(0, 0.9, 0.4))
	words("光 荣 榜", Vector3(0, 2.16, 0.085), 0.0072, Color("#fbe6a8"), 40.0)
	small(func() -> void:
		for k in 14:
			bx("flat", -1.75 + k * 0.26, -1.60 + k * 0.26, 0.95, 1.92 - 0.10 * ((k * 3) % 4), 0.075, 0.078, Color("#f3dca0"))
			for q in 4:
				bx("flat", -1.71 + k * 0.26, -1.64 + k * 0.26, 1.04 + q * 0.19, 1.16 + q * 0.19, 0.078, 0.080, Color("#3a2a28"))
		for s: float in [-1.0, 1.0]:
			for q in 8:
				var a := TAU * q / 8.0
				ell(Vector3(s * 1.45 + cos(a) * 0.09, 2.16 + sin(a) * 0.09, 0.10), Vector3(0.07, 0.07, 0.03), Color("#f2b13e"), 6, 4))


## 墙上一排电影海报：一色一个样，晒得有点卷边
func _film_posters() -> void:
	bx("wood", -2.0, 2.0, 0.78, 2.26, 0.0, 0.05)
	for k in 4:
		var x := -1.44 + k * 0.96
		var c: Color = [Color("#2f5f7a"), Color("#d98a3a"), Color("#8a2f3a"), Color("#3f7a62")][k]
		bx("flat", x - 0.43, x + 0.43, 0.88, 2.16, 0.05, 0.055, c)
		bx("flat", x - 0.36, x + 0.36, 0.94, 1.12, 0.055, 0.058, Color("#f4e9cc"))
		if k % 2 == 0:
			prism(arc(x, 1.66, 0.25, 0.25, 14, 0.0, TAU - 0.4), 0.055, 0.058, c.lightened(0.4), Transform3D.IDENTITY, "flat")
			_head(x - 0.10, 1.62, 0.058, 0.10, "short", Color("#f4e9cc"))
			_head(x + 0.13, 1.58, 0.064, 0.09, "bob", Color("#d9485f"))
		else:
			prism([Vector2(x - 0.40, 1.16), Vector2(x - 0.05, 1.82), Vector2(x + 0.12, 1.50), Vector2(x + 0.22, 1.66), Vector2(x + 0.40, 1.16)], 0.055, 0.058, c.darkened(0.35), Transform3D.IDENTITY, "flat")
			prism(arc(x + 0.2, 1.92, 0.10, 0.10, 10, 0.0, TAU - 0.5), 0.055, 0.058, Color("#f6e6a6"), Transform3D.IDENTITY, "flat")


## 两所学校当中的窄道：两边墙头都探出树来，墙上有粉笔字，当中一盏灯
func _campus_lane() -> void:
	var west := [[64.42, 27.53], [64.65, 40.03]]
	var east := [[67.72, 27.47], [67.98, 41.47]]
	var west2 := [[64.67, 39.77], [62.78, 53.32]]
	var east2 := [[68.14, 38.74], [66.01, 54.02]]
	by(west[0], west[1], 2.2, [66.3, 36], func() -> void: _name_plate(0.0, "校园夹道"))
	by(west[0], west[1], 6.0, [66.3, 36], func() -> void:
		_climb(Vector3(0.0, 2.1, 0.10), 1.7, 0.8, 140)
		_climb(Vector3(0.1, 2.9, -0.02), 1.9, 0.24, 70))
	by(west[0], west[1], 10.4, [66.3, 36], func() -> void:
		_lamp_shade(Vector3(0, 2.45, 0), 0.0)
		small(func() -> void: prop("pots_row", Vector3(0.0, 0, 0.26), 0.0, 0.85)))
	by(east[0], east[1], 4.0, [66.3, 36], func() -> void: _kids_wall(5.0, 1))
	by(east[0], east[1], 12.9, [66.3, 36], func() -> void: _say(0.0, "好好学习", Color("#3f7463"), 2.6))
	by(west2[0], west2[1], 1.4, [65.8, 42], func() -> void:      # 一截红砖的：小孩在上头量个子
		bx("redbrick", -1.3, 1.2, 0.30, 2.55, 0.0, 0.03)
		for k in 12:
			bx("chalk", -0.2, 0.06 if k % 3 else 0.22, 0.70 + k * 0.10, 0.715 + k * 0.10, 0.03, 0.034, CHALK)
		for q: Array in [[0.35, 1.0, Color("#D9485F")], [0.35, 1.3, Color("#2E8B7A")], [0.35, 1.6, Color("#D9485F")]]:
			bx("chalk", 0.24, 0.52, float(q[1]), float(q[1]) + 0.03, 0.03, 0.035, q[2]))
	by(east[0], east[1], 9.6, [66.3, 36], func() -> void:
		_climb(Vector3(0.0, 2.0, 0.10), 1.6, 0.85, 130)
		_climb(Vector3(0.1, 2.9, -0.02), 1.9, 0.24, 70))
	by(west2[0], west2[1], 4.2, [65.5, 46], func() -> void:
		_climb(Vector3(0.0, 2.2, 0.10), 1.5, 0.7, 110)
		_climb(Vector3(0.1, 2.9, -0.02), 1.7, 0.24, 60))
	by(west2[0], west2[1], 9.4, [65.0, 48], func() -> void: _say(0.0, "向雷锋同志学习", SCHOOL_RED, 4.6))
	by(east2[0], east2[1], 5.2, [65.5, 46], func() -> void:
		_say(0.0, "天天向上", Color("#3f7463")))
	by(east2[0], east2[1], 9.4, [65.0, 48], func() -> void:
		_lamp_shade(Vector3(0, 2.45, 0), 0.0)
		_climb(Vector3(1.8, 2.1, 0.10), 1.2, 0.8, 100))
	_across([64.55, 34.6], [67.85, 34.4], 3.05, [[0.5, 0.46, 0.62, Color("#e9e2d2"), 0, "shirt"], [1.2, 0.5, 0.66, Color("#4c7391"), 1, "shirt"], [2.0, 0.46, 0.7, Color("#d9a23c"), 3, "towel"], [2.6, 0.42, 0.62, Color("#D9485F"), 2, "shirt"]])
	tree(pt([62.9, 29.0]), 3.3, 7.6, 2.3, "huai", 0.7)
	tree(pt([69.2, 55.2]), 3.3, 7.8, 2.4, "huai", 0.7)


func _avenue_road() -> void:
	_curb([[[33.0, 23.5], [52.0, 26.0]], [[52.0, 26.0], [66.0, 23.5]], [[66.0, 23.5], [87.0, 25.0]], [[87.0, 25.0], [100.0, 21.9]]], 3.36)
	_road_patch([44.0, 24.2], 0.12, 2.8, 1.5)
	_road_patch([61.5, 25.0], -0.18, 2.2, 2.0)
	_road_patch([79.0, 23.6], 0.07, 2.6, 1.3)
	for q: Array in [[37.6, 24.8], [56.0, 24.2], [73.4, 24.9], [93.0, 23.0]]:
		_manhole(q)
	_poles([[31.6, 26.5], [47.2, 28.5], [64.6, 20.4], [86.0, 21.8], [100.6, 24.9]], [8.0, 0.0, -2.0, -6.0, -13.0], [0.0, 0.0, 180.0, 180.0, 0.0])
	for q: Array in [[[53.9, 20.9], 4.3, [56.4, 28.8]], [[64.2, 19.2], 4.3, [61.2, 28.0]], [[37.0, 20.2], 3.5, [36.6, 27.6]], [[46.4, 21.4], 3.5, [45.8, 28.9]]]:
		_bunting(pt(q[0], q[1]), pt(q[2], 3.1), 0.35)
	at(pt([87.0, 25.0]), 0.0, func() -> void:      # 中学门口的斑马线
		for k in 9:
			bx("flat", -2.0 + k * 0.48, -1.74 + k * 0.48, 0.008, 0.014, -2.9, 2.9, Color("#e6e0d0")))
	small(func() -> void:
		for q: Array in [[41.0, 23.2], [58.2, 25.6], [70.6, 23.0], [90.6, 25.6]]:
			stain(pt(q), 0.9, 0.5, Color("#66616b"))
		for k in 26:
			var c: Array = [[62.9, 26.6], [82.6, 27.4], [91.2, 26.6]][k % 3]
			stain(pt(c) + Vector3(_deco.randf_range(-2.4, 2.4), 0.004, _deco.randf_range(-0.2, 1.6)), 0.055, 0.035, [Color("#a8a050"), Color("#c99a48")][k % 2]))
