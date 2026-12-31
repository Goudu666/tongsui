extends "res://scripts/town3d/town_yard.gd"
## 门前街（平面图 x -27..21，y 12..34）：北边早点铺、小卖部、三号楼，南边粮店、裁缝铺、修鞋铺，东头自行车铺和茶社收口。
## 北边的店朝南，吃太阳；南边的店朝北，一天到晚背阴，靠里头的灯、晾的布、爬山虎撑着。

const GOODS: Array[Color] = [Color("#c9473c"), Color("#e2b33c"), Color("#3f7d68"), Color("#e9e1cf"), Color("#4a6aa0"), Color("#d77a3a"), Color("#8b3c6b"), Color("#f0d070")]

func street() -> void:
	_breakfast_shop()
	_corner_shop()
	_grain_shop()
	_tailor()
	_cobbler()
	_block3()
	_far_end()
	_road()
	_street_poles()
	# 路边的树：楼跟前一棵、南边墙后头探出来一棵、楼东口一棵
	tree(pt([-9.9, 27.9]), 3.1, 7.4, 2.7, "huai", 0.9)
	tree(pt([-11.2, 18.6]), 3.0, 8.2, 3.0, "huai", 0.9)
	tree(pt([8.6, 19.1]), 2.9, 7.0, 2.5, "huai", 0.9)
	tree(pt([-30.9, 27.2]), 3.0, 8.0, 3.0, "huai", 0.9)
	pigeons(pt([-2.0, 34.0], 17.0), 11, 9.0)


# ---------------------------------------------------------------- 店里头

## 敞着的店面里头：三面墙、天花、地，墙裙颜色 dado。z 是店面那条线，deep 往里多深
func _inside(x0: float, x1: float, z: float, deep: float, h: float, dado: Color) -> void:
	var back := z - deep
	bx("shop_wall", x0, x1, 0.0, h, back - 0.04, back)
	bx("shop_wall", x0 - 0.04, x0, 0.0, h, back, z - 0.28)
	bx("shop_wall", x1, x1 + 0.04, 0.0, h, back, z - 0.28)
	bx("shop_wall", x0, x1, h, h + 0.04, back, z - 0.28)
	bx("c", x0, x1, 0.0, 1.0, back, back + 0.02, dado)
	bx("c", x0, x0 + 0.02, 0.0, 1.0, back, z - 0.28, dado)
	bx("c", x1 - 0.02, x1, 0.0, 1.0, back, z - 0.28, dado)
	bx("concrete", x0, x1, 0.0, 0.03, back, z)


## 一架子货
func _shelf(x0: float, x1: float, y0: float, y1: float, z: float, step := 0.42, deep := 0.26) -> void:
	bx("wood", x0 - 0.03, x0, y0, y1, z, z + deep)
	bx("wood", x1, x1 + 0.03, y0, y1, z, z + deep)
	var y := y0
	while y < y1 - 0.1:
		bx("wood", x0, x1, y, y + 0.025, z, z + deep)
		var x := x0 + 0.03
		while x < x1 - 0.12:
			var w := _rng.randf_range(0.08, 0.17)
			var hh := _rng.randf_range(0.14, step - 0.10)
			var c := GOODS[_rng.randi() % GOODS.size()].lerp(Color("#d8c8a8"), 0.22)
			for k in 1 + _rng.randi() % 3:
				if x < x1 - 0.12:
					bx("flat", x, x + w, y + 0.025, y + 0.025 + hh, z + 0.04, z + deep - 0.03, c)
					bx("flat", x + 0.012, x + w - 0.012, y + 0.025 + hh * 0.45, y + 0.025 + hh * 0.72, z + deep - 0.03, z + deep - 0.026, Color("#f1ead8"))
				x += w + 0.012
		y += step


## 撑招牌的两根铁
func _brackets(cx: float, z: float, half := 0.8) -> void:
	for s: float in [-half, half]:
		rod([Vector3(cx + s, 2.95, z + 0.10), Vector3(cx + s, 3.05, z + 0.42)], 0.016, IRON, 5)


func _tube_light(x: float, y: float, z: float, reach: float, energy := 1.2, day := 0.55, col := Color(1.0, 0.86, 0.64)) -> void:
	bx("c", x - 0.42, x + 0.42, y, y + 0.06, z - 0.05, z + 0.05, Color("#d9d6cb"))
	bx("lamp", x - 0.38, x + 0.38, y - 0.03, y, z - 0.03, z + 0.03)
	_add_lamp(Vector3(x, y - 0.35, z + 0.5), col, reach, energy, day)


# ---------------------------------------------------------------- 北边

func _breakfast_shop() -> void:
	var o := lot_of("早点铺")
	var F: float = o.deep * 0.5
	at(o.at, o.yaw, func() -> void:
		house(o.long, o.deep, o.h, {"seed": 5, "key": "lime", "keys": ["lime", "oldbrick", "oldbrick", "lime"], "deep": 2.6, "stacks": [[2.2, -0.9]], "faces": [
			[["gap", -2.75, 0.0, 5.5, 2.5]], [], [["high", -1.6, 2.0, 0.9, 0.55], ["door", 1.4, 0.95, 2.1, OLDWOOD], ["flue", 0.2, 2.4], ["pipe", -2.8]],
			[["win", 0.9, 1.1, 1.1, 1.2, GREEN], ["ivy", -1.2, 1.7, 0.8, 1.3, 60], ["meter", -0.2, 1.5]]]})
		_inside(-2.75, 2.75, F, 2.6, 2.52, Color("#6fa08a"))
		for s: float in [-1.0, 1.0]:
			bx("c", minf(s * 2.75, s * 3.1), maxf(s * 2.75, s * 3.1), 0.34, 1.05, F, F + 0.012, Color("#6fa08a"))
		# 里头：灶台、锅、碗、价目牌、日历
		bx("c", -2.6, 2.6, 0.03, 0.88, F - 2.58, F - 2.05, Color("#c9c2b2"))
		bx("shiny", -2.62, 2.62, 0.88, 0.92, F - 2.6, F - 2.02, Color("#aeb6b8"))
		for i in 3:
			var x := -2.0 + i * 1.0
			cyl("enamel", Vector3(x, 0.92, F - 2.3), 0.24, 0.26, 0.28, 14, Color("#d9dcda"))
			cyl("shiny", Vector3(x, 1.20, F - 2.3), 0.27, 0.08, 0.07, 14, Color("#c3c7ca"))
		for i in 5:
			for j in 4:
				cyl("enamel", Vector3(1.0 + i * 0.22, 0.92 + j * 0.05, F - 2.3), 0.06, 0.09, 0.07, 9, Color("#e9ebe6"))
		board("煎饼果子  豆浆\n油条  锅巴菜  馄饨", 0.55, 1.85, 2.2, 0.76, F - 2.58, Color("#f0e6cc"), Color("#a8342c"), 0.0044)
		bx("flat", -1.75, -1.35, 1.55, 2.1, F - 2.595, F - 2.585, Color("#f1ead8"))
		bx("flat", -1.75, -1.35, 1.95, 2.1, F - 2.585, F - 2.58, Color("#c2473c"))
		_tube_light(-1.4, 2.42, F - 1.2, 5.6)
		_tube_light(1.4, 2.42, F - 1.2, 4.6, 0.9)
		vapor(Vector3(-1.0, 1.25, F - 2.2), 1.0, 1.2, Color(0.97, 0.95, 0.92), 0.6)
		# 雨棚、招牌
		awning(-3.0, 3.0, 2.34, F + 0.02, F + 1.62, 0.44, ["#c9473c", "#f3ead6"], 0.30)
		for x: float in [-2.9, 2.9]:
			rod([Vector3(x, 1.95, F), Vector3(x, 2.36, F + 1.5)], 0.016, IRON, 5)
		board("早点", 0.0, 3.32, 1.9, 0.62, F + 0.42, Color("#c2473c"), Color("#f8f1e2"), 0.0098, Color("#8a2c28"))
		for x: float in [-0.7, 0.7]:
			rod([Vector3(x, 3.0, F + 0.10), Vector3(x, 3.1, F + 0.42)], 0.016, IRON, 5)
		# 门口的案子：蒸笼、煎饼鏊子、炸油条的锅
		bx("enamel", -2.6, -0.35, 0.10, 0.92, F + 0.12, F + 0.74, Color("#c9cfcf"))
		bx("shiny", -2.64, -0.31, 0.92, 0.96, F + 0.08, F + 0.78, Color("#b8c0c2"))
		for i in 3:
			bx("flat", -2.5 + i * 0.75, -1.86 + i * 0.75, 0.2, 0.82, F + 0.74, F + 0.746, Color("#b4bbbb"))
		for k in 5:
			cyl("c", Vector3(-2.15, 0.96 + k * 0.125, F + 0.43), 0.29, 0.29, 0.11, 16, Color("#d2ac68"))
			cyl("c", Vector3(-2.15, 1.07 + k * 0.125, F + 0.43), 0.295, 0.295, 0.014, 16, Color("#94692f"))
		cyl("c", Vector3(-2.15, 1.585, F + 0.43), 0.29, 0.05, 0.13, 16, Color("#c99f58"))
		vapor(Vector3(-2.15, 1.6, F + 0.45), 0.9, 1.4, Color(0.97, 0.95, 0.92), 0.85)
		cyl("c", Vector3(-1.1, 0.96, F + 0.43), 0.33, 0.33, 0.05, 18, Color("#3a3638"))
		cyl("flat", Vector3(-1.1, 1.012, F + 0.43), 0.25, 0.25, 0.006, 18, Color("#e8c98a"))
		cyl("flat", Vector3(-1.05, 1.02, F + 0.40), 0.11, 0.11, 0.006, 12, Color("#eeb23c"))
		rod([Vector3(-0.72, 0.98, F + 0.62), Vector3(-0.98, 1.05, F + 0.48)], 0.012, WOOD_L, 5)
		at(Vector3(0.45, 0, F + 0.48), 0.0, func() -> void:
			cyl("c", Vector3.ZERO, 0.30, 0.32, 0.72, 14, Color("#6d6660"))
			bx("flat", -0.11, 0.11, 0.12, 0.28, 0.30, 0.325, Color("#1c1719"))
			bx("ember", -0.08, 0.08, 0.13, 0.20, 0.325, 0.33, Color("#e8662e"))
			lathe(Vector3(0, 0.72, 0), [[0.24, 0.0], [0.42, 0.14], [0.45, 0.15], [0.38, 0.10]], Color("#34343a"), 16)
			cyl("flat", Vector3(0, 0.83, 0), 0.37, 0.37, 0.004, 16, Color("#c98a2e"))
			for k in 4:
				r(Vector3(-0.16 + k * 0.11, 0.85, -0.04 + 0.05 * (k % 2)), Vector3(0.05, 0.05, 0.34), 0.3 * k, 0.0, 0.0, Color("#e0a040"))
			solid(-0.45, 0.45, -0.4, 0.4, 0.9))
		at(Vector3(1.15, 0, F + 0.35), 0.0, func() -> void:      # 沥油的铁丝筐
			legs(-0.24, 0.24, -0.18, 0.18, 0.85, 0.015, IRON)
			bx("c", -0.26, 0.26, 0.85, 0.88, -0.2, 0.2, Color("#8c8f94"))
			for k in 7:
				r(Vector3(-0.18 + k * 0.06, 1.02, 0.0), Vector3(0.05, 0.36, 0.05), 0.0, 0.12 * (k % 3 - 1), 0.05 * (k % 2), Color("#d8963a")))
		solid(-2.65, -0.3, F + 0.05, F + 0.8, 1.0)
		solid(-2.5, -1.8, F + 0.1, F + 0.8, 2.4)
		# 桌子、凳子
		for t: Array in [[2.05, F + 1.15, 0.1], [3.45, F + 0.75, -0.2]]:
			_table(Vector3(t[0], 0, t[1]), t[2])
		small(func() -> void:
			prop("basket_scallion", Vector3(2.85, 0, F - 0.55), 0.4, 0.9)
			for k in 3:
				thermos(Vector3(2.1 + k * 0.2, 0.92, F - 2.3), [Color("#c4574a"), Color("#4f8f80"), Color("#4c7391")][k])
			prop("bucket_mop", Vector3(-2.95, 0, F + 0.35), 0.2, 0.9)
			stain(Vector3(0.6, 0, F + 1.3), 0.9, 0.5, Color("#6a625c"))
			stain(Vector3(-2.2, 0, F + 1.6), 1.2, 0.6, Color("#7c736b"))))


func _table(p: Vector3, yaw: float) -> void:
	at(p, yaw, func() -> void:
		b(-0.40, 0.40, 0.68, 0.71, -0.40, 0.40, Color("#b9824f"))
		for s: float in [-1.0, 1.0]:
			rod([Vector3(-0.34, 0.0, s * 0.30), Vector3(0.34, 0.68, s * 0.30)], 0.014, IRON, 5)
			rod([Vector3(0.34, 0.0, s * 0.30), Vector3(-0.34, 0.68, s * 0.30)], 0.014, IRON, 5)
		bowl(Vector3(-0.15, 0.71, 0.1), 0.09, 0.07, Color("#e9ebe6"), Color("#f0e2c4"))
		bowl(Vector3(0.18, 0.71, -0.12), 0.09, 0.07, Color("#e9ebe6"), Color("#b5763a"))
		cyl("c", Vector3(0.0, 0.71, 0.28), 0.035, 0.035, 0.13, 8, Color("#a8493f"))
		for k in 3:
			stool(Vector3(cos(k * 2.1 + 0.6) * 0.72, 0, sin(k * 2.1 + 0.6) * 0.72), 0.40, 0.15, [Color("#a8493f"), Color("#4c7391"), Color("#a07a50")][k])
		solid(-0.42, 0.42, -0.42, 0.42, 0.7))


func _corner_shop() -> void:
	var o := lot_of("小卖部")
	var F: float = o.deep * 0.5
	at(o.at, o.yaw, func() -> void:
		house(o.long, o.deep, o.h, {"seed": 8, "deep": 1.8, "tv": [[1.4, 0.3]], "faces": [
			[["gap", -2.05, 0.95, 1.9, 1.5], ["gap", 0.15, 0.0, 1.0, 2.35], ["gap", 1.35, 0.95, 0.85, 1.5]],
			[["ivy", 0.9, 2.0, 0.9, 1.0, 50]], [["high", -1.2, 2.0, 0.9, 0.55], ["door", 1.2, 0.95, 2.1, BLUE], ["pipe", 2.2]], []]})
		_inside(-2.15, 2.15, F, 1.8, 2.5, Color("#7f9a6a"))
		_shelf(-2.05, 2.05, 0.45, 2.45, F - 1.78)
		# 玻璃柜台：糖、铅笔、烟
		bx("c", -2.05, -0.10, 0.03, 0.55, F - 0.95, F - 0.50, Color("#8b6a48"))
		_shelf(-2.0, -0.12, 0.55, 0.98, F - 0.94, 0.42, 0.40)
		bx("wood", -2.05, -0.08, 0.98, 1.02, F - 0.98, F - 0.46)
		for k in 4:      # 台上的糖罐子
			lathe(Vector3(-1.85 + k * 0.27, 1.02, F - 0.7), [[0.09, 0.0], [0.11, 0.03], [0.11, 0.18], [0.07, 0.22], [0.075, 0.25], [0.0, 0.26]], [Color("#e58a92"), Color("#f0c23e"), Color("#8fc1a4"), Color("#e8e0d2")][k], 10)
		# 窗洞、门：绿漆框，玻璃推上去的
		for e: Array in [[-2.05, -0.15, 0.95, 2.45], [1.35, 2.2, 0.95, 2.45]]:
			for q: Array in [[e[0], e[1], e[2], e[2] + 0.05], [e[0], e[1], e[3] - 0.05, e[3]], [e[0], e[0] + 0.05, e[2], e[3]], [e[1] - 0.05, e[1], e[2], e[3]], [e[0], e[1], 1.98, 2.03]]:
				bx("enamel", q[0], q[1], q[2], q[3], F - 0.22, F - 0.13, GREEN)
			bx("glass", e[0], e[1], 2.03, e[3], F - 0.19, F - 0.18, Color(0.3, 0.6, 0.4))
			bx("wood", e[0] - 0.05, e[1] + 0.05, 0.88, 0.95, F - 0.28, F + 0.16)
		bx("enamel", 1.10, 1.15, 0.0, 2.35, F - 0.24, F + 0.02, GREEN)
		bx("enamel", 0.15, 0.20, 0.0, 2.35, F - 0.24, F + 0.02, GREEN)
		for k in 14:      # 塑料条门帘
			bx("flat", 0.21 + k * 0.064, 0.255 + k * 0.064, 0.25 + 0.05 * (k % 3), 2.30, F - 0.12, F - 0.114, [Color("#d9626f"), Color("#f0e2c4"), Color("#5fae98")][k % 3])
		_tube_light(-0.9, 2.42, F - 0.9, 5.4)
		awning(-2.4, 2.4, 2.42, F + 0.02, F + 1.25, 0.34, ["#3f8573", "#f0e8d6"], 0.27)
		board("小 卖 部", -0.3, 3.24, 2.3, 0.56, F + 0.42, Color("#2e7566"), Color("#f6efdf"), 0.0088, Color("#20483f"))
		for x: float in [-1.2, 0.6]:
			rod([Vector3(x, 2.95, F + 0.10), Vector3(x, 3.05, F + 0.42)], 0.016, IRON, 5)
		board("公用\n电话", 1.78, 2.72, 0.42, 0.40, F + 0.02, Color("#f0c23e"), Color("#2b2a33"), 0.0032, Color("#8a6a20"))
		# 冰柜：盖着棉被、画着雪糕；汽水箱、长凳
		at(Vector3(1.72, 0, F + 0.55), 0.0, func() -> void:
			bx("enamel", -0.50, 0.50, 0.06, 0.84, -0.32, 0.32, Color("#e8ebe8"))
			bx("c", -0.44, 0.44, 0.0, 0.06, -0.28, 0.28, Color("#3a3638"))
			bx("enamel", -0.501, 0.501, 0.30, 0.44, -0.321, 0.321, Color("#4c9ab8"))
			words("冰 糕", Vector3(0, 0.62, 0.33), 0.0050, Color("#2f7f9e"), 30.0)
			for k in 4:
				for j in 2:
					bc("c", Vector3(-0.36 + k * 0.24, 0.885, -0.15 + j * 0.30), Vector3(0.25, 0.08, 0.31), 0.0, 0.0, [Color("#d9626f"), Color("#e9dcc0"), Color("#5d8f9e")][(k + j) % 3])
			bc("c", Vector3(0, 0.74, 0.335), Vector3(0.98, 0.22, 0.03), 0.0, 0.0, Color("#d9626f"))
			solid(-0.52, 0.52, -0.34, 0.36, 0.95))
		for k in 5:
			at(Vector3(-2.05 + (k % 2) * 0.52 + 0.02 * k, 0.29 * (k / 2), F + 0.42), 0.03 * k, func() -> void: _crate([Color("#c9473c"), Color("#3f7d68"), Color("#d99a3a")][k % 3]))
		solid(-2.35, -1.25, F + 0.2, F + 0.62, 0.9)
		bench_at(Vector3(-0.55, 0, F + 0.95), 0.05, 1.3)
		solid(-1.2, 0.1, F + 0.8, F + 1.1, 0.45)
		small(func() -> void:
			prop("cat_sit", Vector3(-0.85, 0.42, F + 0.95), 0.3)
			for k in 5:
				cyl("shiny", Vector3(-0.2 + 0.07 * k, 0.95, F - 0.02), 0.028, 0.028, 0.20, 7, Color("#e08a3a") if k % 2 else Color("#7fae6a"))
			for k in 6:
				bx("flat", -1.95 + k * 0.30, -1.72 + k * 0.30, 0.45, 0.78, F, F + 0.006, [Color("#e6c06a"), Color("#d9626f"), Color("#9fc3cc")][k % 3])))


func _crate(col: Color) -> void:
	b(-0.24, 0.24, 0.0, 0.05, -0.17, 0.17, col.darkened(0.2))
	for y: float in [0.07, 0.20]:
		b(-0.24, 0.24, y, y + 0.07, 0.15, 0.17, col)
		b(-0.24, 0.24, y, y + 0.07, -0.17, -0.15, col)
		b(-0.24, -0.22, y, y + 0.07, -0.17, 0.17, col)
		b(0.22, 0.24, y, y + 0.07, -0.17, 0.17, col)
	for i in 6:
		cyl("shiny", Vector3(-0.17 + (i % 3) * 0.17, 0.05, -0.08 + (i / 3) * 0.16), 0.034, 0.03, 0.20, 7, Color("#e08a3a") if i % 2 else Color("#5f9a6a"))


# ---------------------------------------------------------------- 南边：背阴的一排

func _grain_shop() -> void:
	var o := lot_of("粮店")
	var F: float = o.deep * 0.5
	at(o.at, o.yaw + PI, func() -> void:
		house(o.long, o.deep, o.h, {"seed": 14, "keys": ["oldbrick", "oldbrick", "lime", "oldbrick"], "deep": 1.6, "faces": [
			[["gap", -1.0, 0.0, 2.0, 2.6], ["win", -1.95, 1.1, 1.2, 1.35, GREEN], ["win", 1.95, 1.1, 1.2, 1.35, GREEN]],
			[], [["high", -1.4, 2.0, 0.9, 0.55], ["high", 1.4, 2.0, 0.9, 0.55], ["ivy", 0.0, 1.5, 1.4, 1.4, 70]], [["meter", 0.6, 1.5], ["patch", -0.5, 1.2, 1.4, 1.0, "lime"]]]})
		_inside(-1.05, 1.05, F, 1.6, 2.62, Color("#9a7a52"))
		_tube_light(0.0, 2.5, F - 0.7, 5.6, 1.3, 0.75)
		for k in 6:      # 米袋子
			at(Vector3(-0.72 + (k % 3) * 0.46, 0.03 + 0.24 * (k / 3), F - 1.25), 0.1 * (k % 2), func() -> void:
				ell(Vector3(0, 0.15, 0), Vector3(0.27, 0.16, 0.20), [Color("#e6dcc2"), Color("#d8c8a0"), Color("#efe6d0")][k % 3], 10, 6))
		bx("wood", 0.45, 1.0, 0.03, 0.86, F - 1.5, F - 0.55)
		cyl("shiny", Vector3(0.72, 0.86, F - 0.95), 0.05, 0.05, 0.30, 8, Color("#8c8f94"))
		cyl("shiny", Vector3(0.72, 1.14, F - 0.95), 0.17, 0.17, 0.02, 12, Color("#c3c7ca"))
		for s: float in [-1.0, 1.0]:      # 门板摘下来靠着墙
			bx("enamel", minf(s * 0.90, s * 1.0), maxf(s * 0.90, s * 1.0), 0.0, 2.6, F - 0.26, F + 0.02, Color("#6f3f38"))
			for k in 2:
				r(Vector3(s * (1.12 + 0.05 * k), 1.12, F + 0.10 + 0.05 * k), Vector3(0.30, 2.2, 0.035), 0.0, -0.05, 0.0, Color("#7d4a40"))
		board("粮 店", 0.0, 3.26, 2.5, 0.52, F + 0.42, Color("#ece2c8"), Color("#a8342c"), 0.0082, Color("#7d4a40"))
		prism([Vector2(0, 0.11), Vector2(0.03, 0.035), Vector2(0.11, 0.035), Vector2(0.045, -0.015), Vector2(0.07, -0.10), Vector2(0, -0.045), Vector2(-0.07, -0.10), Vector2(-0.045, -0.015), Vector2(-0.11, 0.035), Vector2(-0.03, 0.035)], 0.0, 0.015, Color("#c9352c"), Transform3D(Basis(), Vector3(-0.92, 3.26, F + 0.49)), "flat")
		_brackets(0.0, F, 0.9)
		prop("hand_truck", Vector3(1.9, 0, F + 0.45), 0.4)
		solid(1.6, 2.2, F + 0.1, F + 0.75, 1.0)
		small(func() -> void:
			board("今日\n富强粉", -2.65, 1.65, 0.36, 0.50, F + 0.01, Color("#2a463c"), Color("#f2efe4"), 0.0022)
			for k in 2:
				ell(Vector3(-1.9 + k * 0.5, 0.16, F + 0.34), Vector3(0.26, 0.17, 0.19), Color("#dccfa8"), 10, 6)
			solid(-2.2, -1.1, F + 0.1, F + 0.55, 0.4)))


func _tailor() -> void:
	var o := lot_of("裁缝铺")
	var F: float = o.deep * 0.5
	at(o.at, o.yaw + PI, func() -> void:
		house(o.long, o.deep, o.h, {"seed": 17, "key": "lime", "keys": ["lime", "oldbrick", "oldbrick", "oldbrick"], "deep": 1.5, "stacks": [[-1.6, 0.2]], "faces": [
			[["gap", -2.15, 0.75, 2.5, 1.75], ["double", 1.5, 1.35, 2.5, PLUM]], [["ivy", 0.4, 1.9, 0.9, 1.2, 60]], [["high", -1.2, 2.0, 0.9, 0.55], ["high", 1.2, 2.0, 0.9, 0.55], ["pipe", 2.3]], []]})
		_inside(-2.2, 0.45, F, 1.5, 2.55, Color("#a5707a"))
		_tube_light(-0.9, 2.45, F - 0.6, 5.4, 1.3, 0.75)
		# 橱窗：一件红呢子大衣、一件青布衫、缝纫机、布卷
		for e: Array in [[-2.15, 0.35, 0.75, 0.81], [-2.15, 0.35, 2.44, 2.50], [-2.15, -2.09, 0.75, 2.50], [0.29, 0.35, 0.75, 2.50], [-0.93, -0.88, 0.75, 2.50]]:
			bx("enamel", e[0], e[1], e[2], e[3], F - 0.20, F - 0.11, Color("#7d3a46"))
		bx("wood", -2.25, 0.45, 0.67, 0.75, F - 0.28, F + 0.14)
		for q: Array in [[-1.75, "#b5404e"], [-1.12, "#3f8573"]]:
			var c := Color(str(q[1]))
			at(Vector3(q[0], 0.75, F - 0.62), 0.0, func() -> void:
				rod([Vector3.ZERO, Vector3(0, 0.5, 0)], 0.02, WOOD_D, 5)
				lathe(Vector3(0, 0.30, 0), [[0.27, 0.0], [0.17, 0.42], [0.21, 0.70], [0.19, 0.84], [0.07, 0.92], [0.06, 1.0]], c, 14)
				for s: float in [-1.0, 1.0]:
					rod([Vector3(s * 0.19, 1.10, 0), Vector3(s * 0.27, 0.80, 0.03), Vector3(s * 0.24, 0.55, 0.06)], 0.055, c.darkened(0.08), 7)
				for k in 4:
					cyl("shiny", Vector3(0.0, 0.62 + k * 0.13, 0.20), 0.016, 0.016, 0.02, 6, BRASS))
		at(Vector3(-0.32, 0.03, F - 0.75), 0.2, func() -> void:
			b(-0.45, 0.45, 0.70, 0.74, -0.22, 0.22, Color("#9b7048"))
			legs(-0.42, 0.42, -0.2, 0.2, 0.70, 0.02, IRON)
			b(-0.24, 0.20, 0.96, 1.05, -0.05, 0.05, Color("#23242a"))
			b(0.12, 0.22, 0.74, 1.0, -0.05, 0.05, Color("#23242a"))
			b(-0.26, -0.18, 0.80, 1.0, -0.05, 0.05, Color("#23242a"))
			cyl("shiny", Vector3(0.26, 0.82, 0.0), 0.02, 0.02, 0.1, 6, BRASS)
			cloth(Vector3(-0.2, 0.75, 0.23), 0.4, 0.5, Color("#5d8fae"), 3, "towel"))
		for k in 7:
			bx("flat", -2.1 + k * 0.33, -1.82 + k * 0.33, 1.30, 2.35, F - 1.48, F - 1.40, [Color("#b5404e"), Color("#e6d3a6"), Color("#4c7391"), Color("#5d8f7e"), Color("#d99a3a"), Color("#8b5a80"), Color("#e9e2d2")][k])
		_brackets(-0.9, F, 0.8)
		board("裁缝铺", -0.9, 3.26, 2.4, 0.54, F + 0.42, Color("#8f3645"), Color("#f3d58c"), 0.0086, Color("#5a222c"))
		# 门外头挑一根竹竿，刚染的布垂下来
		for x: float in [0.55, 2.45]:
			rod([Vector3(x, 2.72, F), Vector3(x, 2.86, F + 1.15)], 0.022, Color("#b8924e"), 6)
		clothesline(Vector3(0.45, 2.86, F + 1.05), Vector3(2.55, 2.86, F + 1.05), [[0.42, 0.44, 0.95, Color("#3f8f84"), 0, "sheet"], [1.05, 0.44, 0.72, Color("#e9e0c8"), 3, "sheet"], [1.68, 0.44, 0.9, Color("#c84f62"), 0, "sheet"]], 0.02)
		bulb(1.5, 2.3, 2.7, F + 0.45, Color("#c9b98a"))
		halo(Vector3(1.5, 2.28, F + 0.45), 0.5, Color(1.0, 0.74, 0.42), 0.8)
		small(func() -> void:
			prop("pots_row", Vector3(-1.3, 0, F + 0.35), 0.0, 0.9)
			board("改裤边\n换拉链", 2.42, 1.75, 0.26, 0.62, F + 0.01, Color("#ece2c8"), Color("#2b2a33"), 0.0019)))


func _cobbler() -> void:
	var o := lot_of("修鞋铺")
	var F: float = o.deep * 0.5
	at(o.at, o.yaw + PI, func() -> void:
		# 从街上看：右手（西）是修鞋的，当中住家，左手爬满了爬山虎
		house(o.long, o.deep, o.h, {"seed": 19, "rise": 1.5, "deep": 1.5, "stacks": [[-1.2, 0.8], [3.4, -0.8]], "tv": [[-3.6, 0.4]], "faces": [
			[["gap", 2.1, 0.0, 2.3, 2.45], ["win", 0.7, 1.05, 1.4, 1.35, BLUE], ["pots", 0.7, 1.3], ["door", -0.95, 1.0, 2.25, PLUM], ["couplet", -0.95, 1.0, 2.25], ["win", -2.5, 1.05, 1.3, 1.35, BLUE],
				["ivy", -4.3, 1.7, 0.85, 1.7, 120], ["ivy", -3.3, 2.75, 1.4, 0.35, 60], ["pipe", 4.85], ["meter", -1.85, 1.5]],
			[["win", -1.8, 1.1, 1.2, 1.3, GREEN], ["blind", 1.6, 1.1, 1.0, 1.2]], [["win", -3.4, 1.1, 1.2, 1.3, GREEN], ["door", -1.4, 1.0, 2.2, OLDWOOD], ["win", 0.8, 1.1, 1.2, 1.3, GREEN], ["high", 3.4, 2.0, 0.9, 0.55]],
			[["ivy", 1.4, 1.6, 1.6, 1.5, 110], ["win", -1.6, 1.1, 1.2, 1.3, BLUE]]]})
		_inside(2.05, 4.45, F, 1.5, 2.5, Color("#6b7f99"))
		_tube_light(3.25, 2.4, F - 0.6, 5.4, 1.3, 0.75)
		_shoes(2.15, 4.35, F - 1.46)
		# 门口：修鞋机、鞋拐子、小马扎、撑开的大伞
		at(Vector3(2.7, 0, F + 0.55), 0.5, func() -> void:
			cyl("c", Vector3.ZERO, 0.20, 0.16, 0.05, 10, IRON)
			rod([Vector3(0, 0.05, 0), Vector3(0, 0.68, 0)], 0.035, IRON, 7)
			b(-0.10, 0.26, 0.68, 0.80, -0.06, 0.06, Color("#2f4a44"))
			cyl("c", Vector3(0.26, 0.60, 0), 0.05, 0.05, 0.24, 8, IRON)
			prism(arc(-0.16, 0.76, 0.15, 0.15, 14, 0.0, TAU - 0.4), -0.09, -0.07, IRON)
			solid(-0.3, 0.3, -0.2, 0.2, 0.8))
		b(3.45, 3.95, 0.0, 0.32, F + 0.42, F + 0.74, Color("#8b6a48"))
		for k in 4:
			at(Vector3(3.55 + 0.11 * k, 0.32, F + 0.58), 0.2 * k, func() -> void: _shoe([Color("#2b2628"), Color("#7a4a34"), Color("#b5404e"), Color("#e6e0d0")][k]))
		solid(3.4, 4.0, F + 0.4, F + 0.76, 0.4)
		stool(Vector3(3.1, 0, F + 1.0), 0.28, 0.15, Color("#7c5a3e"))
		stool(Vector3(2.25, 0, F + 1.05), 0.30, 0.15, Color("#4c7391"))
		_umbrella(Vector3(3.35, 0, F + 0.85), 2.45, 1.35, [Color("#3f8573"), Color("#e9dfc6")])
		_brackets(3.25, F, 0.5)
		board("修 鞋", 3.25, 3.28, 1.8, 0.54, F + 0.42, Color("#33506e"), Color("#f6efdf"), 0.0082, Color("#22364a"))
		# 当中那家门口：灯、破藤椅、盆花
		bulb(-0.95, 2.5, 2.78, F + 0.35, Color("#4f6b60"))
		_add_lamp(Vector3(-0.95, 2.3, F + 0.9), Color(1.0, 0.76, 0.46), 5.2, 1.3)
		halo(Vector3(-0.95, 2.48, F + 0.35), 0.55, Color(1.0, 0.74, 0.42), 0.8)
		bx("stone", -1.7, -0.2, 0.0, 0.14, F, F + 0.45)
		prop("bicycle", Vector3(-2.7, 0, F + 0.42), 0.04)
		solid(-3.6, -1.8, F + 0.1, F + 0.75, 1.0)
		small(func() -> void:
			prop("pots_row", Vector3(0.75, 0, F + 0.36), 0.0, 1.0)
			prop("chair_plastic", Vector3(-4.2, 0, F + 0.55), 0.5)))
	# 屋后头朝河：晾着的床单，走河沿也不是一堵死墙
	at(o.at, o.yaw, func() -> void:
		clothesline(Vector3(-4.6, 2.5, F + 0.42), Vector3(4.6, 2.5, F + 0.42), [[0.8, 1.3, 1.2, Color("#9fc3cc"), 2, "sheet"], [2.0, 0.55, 0.7, Color("#e9e2d2"), 0, "shirt"], [7.4, 1.3, 1.2, Color("#e7c9b0"), 3, "sheet"], [8.5, 0.5, 0.9, Color("#51617c"), 0, "pants"]], 0.08)
		for x: float in [-4.6, 4.6]:
			rod([Vector3(x, 2.5, F), Vector3(x, 2.5, F + 0.45)], 0.02, IRON, 5))


func _shoe(col: Color) -> void:
	ell(Vector3(0, 0.035, 0.05), Vector3(0.045, 0.035, 0.09), col, 8, 5)
	ell(Vector3(0, 0.055, -0.05), Vector3(0.04, 0.05, 0.05), col, 8, 5)
	b(-0.045, 0.045, 0.0, 0.015, -0.10, 0.14, Color("#3a3638"))


func _shoes(x0: float, x1: float, z: float) -> void:
	for j in 4:
		var y := 0.55 + j * 0.44
		bx("wood", x0, x1, y, y + 0.03, z, z + 0.28)
		var x := x0 + 0.10
		while x < x1 - 0.06:
			var c: Color = [Color("#2b2628"), Color("#7a4a34"), Color("#b5404e"), Color("#e6e0d0"), Color("#46586e")][_rng.randi() % 5]
			at(Vector3(x, y + 0.03, z + 0.14), 0.0, _shoe.bind(c))
			x += 0.125


func _umbrella(p: Vector3, h: float, rad: float, cols: Array) -> void:
	pole(p, 0.025, h, Color("#b8924e"), 0.025, 6)
	cyl("concrete", p, 0.22, 0.20, 0.10, 12)
	var n := 8
	for i in n:
		var a := TAU * i / n
		var e := TAU * (i + 1) / n
		var u := p + Vector3(cos(a) * rad, h - 0.42, sin(a) * rad)
		var v := p + Vector3(cos(e) * rad, h - 0.42, sin(e) * rad)
		var t := p + Vector3(0, h, 0)
		var nn := Vector3(cos((a + e) * 0.5) * 0.3, 1.0, sin((a + e) * 0.5) * 0.3).normalized()
		var c: Color = cols[i % cols.size()]
		tri("c", u, v, t, nn, c)
		tri("c", u, v, t, -nn, c.darkened(0.25))
		var m := (u + v) * 0.5 - Vector3(0, 0.14, 0)
		tri("c", u, v, m, Vector3(cos((a + e) * 0.5), 0, sin((a + e) * 0.5)), c.darkened(0.06))


# ---------------------------------------------------------------- 三号楼

## 阳台：预制的小栏板、铁栏杆。what：wash 晾着衣裳、green 一排花、glass 自己封起来的、stuff 堆着东西
func _balcony(cx: float, y: float, w: float, what: String) -> void:
	var x0 := cx - w * 0.5
	var x1 := cx + w * 0.5
	var d := 1.05
	bx("concrete", x0, x1, y - 0.14, y, 0.0, d)
	bx("concrete", x0, x1, y - 0.24, y - 0.14, 0.0, 0.2)
	var col := Color("#c7bda6")
	if what == "glass":
		bx("c", x0, x1, y, y + 0.95, d - 0.06, d, Color("#8fae9e"))
		for s: float in [x0, x1 - 0.06]:
			bx("c", s, s + 0.06, y, y + 0.95, 0.0, d, Color("#8fae9e"))
			bx("glass", s + 0.02, s + 0.04, y + 0.95, y + 2.35, 0.0, d - 0.06, Color(0.4, 0.5, 0.2))
		bx("glass", x0, x1, y + 0.95, y + 2.35, d - 0.05, d - 0.04, Color(0.8, 0.35, 0.6))
		for k in 5:
			var x := lerpf(x0, x1 - 0.05, k / 4.0)
			bx("enamel", x, x + 0.05, y + 0.95, y + 2.35, d - 0.06, d, GREEN)
		for yy: float in [y + 0.95, y + 1.85, y + 2.33]:
			bx("enamel", x0, x1, yy, yy + 0.05, d - 0.06, d + 0.01, GREEN)
		bc("iron", Vector3(cx, y + 2.44, d * 0.5), Vector3(w + 0.2, 0.04, d + 0.25), 0.0, 0.12, Color("#8f9698"))
	else:
		bx("c", x0, x1, y, y + 0.48, d - 0.06, d, col)
		for s: float in [x0, x1 - 0.06]:
			bx("c", s, s + 0.06, y, y + 0.48, 0.0, d, col)
			for yy: float in [0.72, 0.98]:
				rod([Vector3(s + 0.03, y + yy, 0.0), Vector3(s + 0.03, y + yy, d - 0.03)], 0.018, Color("#5c7a72"), 5)
		for yy: float in [0.72, 0.98]:
			rod([Vector3(x0, y + yy, d - 0.03), Vector3(x1, y + yy, d - 0.03)], 0.018 if yy < 0.9 else 0.026, Color("#5c7a72"), 5)
		for k in 7:
			var x := lerpf(x0 + 0.04, x1 - 0.04, k / 6.0)
			rod([Vector3(x, y + 0.48, d - 0.03), Vector3(x, y + 0.98, d - 0.03)], 0.012, Color("#5c7a72"), 4)
		bx("c", x0 + 0.3, x1 - 0.3, y + 0.12, y + 0.36, d, d + 0.012, [Color("#8fb0a0"), Color("#c98f80"), Color("#d8b878")][int(absf(cx * 3.0 + y)) % 3])
	match what:
		"wash":
			for s: float in [x0 + 0.1, x1 - 0.1]:
				rod([Vector3(s, y + 2.2, 0.0), Vector3(s, y + 2.25, d + 0.5)], 0.02, IRON, 5)
			var wear: Array = []
			var x := 0.35
			var kind := int(absf(cx * 7.0 + y))
			while x < w - 0.3:
				var c: Color = [Color("#e9e2d2"), Color("#4f8f80"), Color("#d9626f"), Color("#51617c"), Color("#e7c96a"), Color("#9fc3cc")][kind % 6]
				wear.append([x, 0.46, 0.55 + 0.12 * (kind % 3), c, kind % 4, ["shirt", "towel", "pants", "shirt"][kind % 4]])
				x += 0.56
				kind += 1
			clothesline(Vector3(x0, y + 2.24, d + 0.38), Vector3(x1, y + 2.24, d + 0.38), wear, 0.03)
		"green":
			var st := _leaf_tool()
			for k in int(w / 0.36):
				var c := Vector3(x0 + 0.25 + k * 0.36, y + 1.02, d - 0.02)
				lathe(c - Vector3(0, 0.02, 0), [[0.08, 0.0], [0.11, 0.16], [0.12, 0.16], [0.10, 0.14]], [Color("#a8583f"), Color("#8f9ea0"), Color("#c9a24a")][k % 3], 9)
				for q in 7:
					var a := TAU * q / 7.0
					_card(st, c + Vector3(cos(a) * 0.10, 0.22 + 0.06 * (q % 2), sin(a) * 0.10), Vector3(cos(a), 0.6, sin(a)).normalized(), 0.15, _deco.randf() * TAU)
				if k % 2 == 0:
					for q in 5:
						ell(c + Vector3(cos(q * 1.4) * 0.13, 0.30 + 0.05 * (q % 2), 0.08 + sin(q * 1.4) * 0.10), Vector3.ONE * 0.045, Color("#d9485f") if k % 4 == 0 else Color("#f0b84a"), 6, 4)
			for q in 22:      # 垂下来的
				_card(st, Vector3(_deco.randf_range(x0 + 0.1, x1 - 0.1), y + 0.9 - pow(_deco.randf(), 1.6) * 1.0, d + 0.05), Vector3(_deco.randf_range(-0.4, 0.4), 0.3, 1.0).normalized(), _deco.randf_range(0.11, 0.18), PI + _deco.randf_range(-0.6, 0.6))
		"stuff":
			b(x0 + 0.12, x0 + 0.72, y, y + 0.78, 0.35, 0.9, Color("#b49164"))
			b(x0 + 0.16, x0 + 0.62, y + 0.78, y + 1.12, 0.40, 0.85, Color("#a5855a"))
			rod([Vector3(x1 - 0.4, y, 0.5), Vector3(x1 - 0.3, y + 1.7, 0.3)], 0.018, WOOD_L, 5)
			prop("bird_cage", Vector3(x1 - 0.6, y + 1.55, 0.75), 0.0, 0.9)
			rod([Vector3(x1 - 0.6, y + 2.6, 0.75), Vector3(x1 - 0.6, y + 2.0, 0.75)], 0.008, IRON, 4)


const DOOR3 := 4.8      ## 单元门在正脸的哪儿（自己的坐标）

func _block3() -> void:
	var o := lot_of("三号楼")
	var l: float = o.long
	var d: float = o.deep
	var h: float = o.h
	var F := d * 0.5
	at(o.at, o.yaw, func() -> void:
		# 正脸
		var front: Array = [["gap", DOOR3 - 0.9, 0.0, 1.8, 2.8], ["pipe", -0.7], ["pipe", 8.95]]
		for x: float in [-7.7, 0.9, 7.6]:
			for f in 3:
				front.append(["win", x, 1.05 + f * 3.1, 1.5, 1.5, FRAMES[int(absf(x)) % 4]])
		for x: float in [-5.0, -2.1]:
			front.append(["win", x, 1.05, 1.7, 1.5, FRAMES[int(absf(x)) % 4]])
			for f in 2:
				front.append(["win", x + 0.35, 4.1 + f * 3.1, 1.1, 1.5, GREEN])
		for f in 2:
			front.append(["gap", DOOR3 - 0.65, 3.75 + f * 3.0, 1.3, 1.7])
		side(l, d, 0, func(w: float) -> void:
			face(w, h, "redbrick", front, true, false)
			for x: float in [-5.0, -2.1]:
				for f in 2:
					var y := 3.1 + f * 3.1
					bx("enamel", x - 1.02, x - 0.32, y + 0.02, y + 2.25, 0.0, 0.03, GREEN)
					bx("glass", x - 0.94, x - 0.40, y + 0.95, y + 2.12, 0.03, 0.036, Color(0.7, 0.3 * f, 0.6))
			for f in 2:
				_balcony(-5.0, 3.1 + f * 3.1, 2.5, ["green", "wash"][f])
				_balcony(-2.1, 3.1 + f * 3.1, 2.5, ["wash", "glass"][f])
				_balcony(7.6, 3.1 + f * 3.1, 2.3, ["stuff", "green"][f])
			# 楼梯间：花格砖
			for f in 2:
				var y := 3.75 + f * 3.0
				bx("stone", DOOR3 - 0.75, DOOR3 + 0.75, y - 0.10, y, -0.05, 0.08)
				bx("glow", DOOR3 - 0.65, DOOR3 + 0.65, y, y + 1.7, -0.30, -0.28, Color("#8a7a62"))
				for i in 5:
					for j in 6:
						var c := Vector3(DOOR3 - 0.52 + i * 0.26, y + 0.14 + j * 0.284, -0.13)
						r(c, Vector3(0.035, 0.34, 0.16), 0.0, 0.0, 0.74, Color("#c9bda4"))
						r(c, Vector3(0.035, 0.34, 0.16), 0.0, 0.0, -0.74, Color("#c9bda4"))
			for y: float in [3.0, 6.1]:
				bx("stone", -w * 0.5, w * 0.5, y, y + 0.14, 0.0, 0.06)
			for sg: Array in [[-w * 0.5, DOOR3 - 1.25], [DOOR3 + 1.25, w * 0.5]]:      # 水刷石墙裙
				bx("dado", sg[0], sg[1], 0.34, 0.92, 0.0, 0.045)
				bx("stone", sg[0], sg[1], 0.92, 0.98, 0.0, 0.07)
			_climb(Vector3(3.15, 4.4, 0.07), 0.62, 2.6, 110)
			_climb(Vector3(3.5, 2.95, 0.10), 1.0, 0.34, 44)
			_climb(Vector3(6.05, 3.2, 0.08), 0.42, 1.8, 50))
		_entry(F)
		# 两头山墙：西头冲着街口，刷着大字；东头一溜小窗
		side(l, d, 3, func(w: float) -> void:
			face(w, h, "redbrick", [["win", 3.6, 1.05, 1.0, 1.4, BLUE], ["win", 3.6, 4.15, 1.0, 1.4, BLUE], ["win", 3.6, 7.25, 1.0, 1.4, BLUE], ["pipe", -5.2], ["ivy", -3.8, 2.4, 1.3, 2.4, 150], ["ivy", -4.4, 5.6, 0.7, 1.6, 60]], true, false)
			for y: float in [3.0, 6.1]:
				bx("stone", -w * 0.5, w * 0.5, y, y + 0.14, 0.0, 0.05)
			bx("lime", -2.3, 2.4, 3.55, 5.75, 0.0, 0.012)
			_labels["wall3"] = words("讲文明\n树新风", Vector3(0.05, 4.65, 0.02), 0.0165, Color("#b3483c"), 90.0))
		side(l, d, 1, func(w: float) -> void:
			face(w, h, "redbrick", [["win", -3.4, 1.05, 1.0, 1.4, GREEN], ["win", -3.4, 4.15, 1.0, 1.4, GREEN], ["win", -3.4, 7.25, 1.0, 1.4, GREEN], ["high", 1.2, 4.6, 0.8, 0.8], ["high", 1.2, 7.7, 0.8, 0.8], ["pipe", 5.2], ["ivy", 3.6, 2.2, 1.2, 2.2, 110], ["patch", 0.6, 1.5, 2.2, 1.6, "lime"]], true, false)
			for y: float in [3.0, 6.1]:
				bx("stone", -w * 0.5, w * 0.5, y, y + 0.14, 0.0, 0.05))
		# 后身：一家一扇厨房窗，窗上角伸烟筒
		var back: Array = [["pipe", -4.2], ["pipe", 4.6], ["ivy", 7.6, 2.6, 1.2, 2.6, 130]]
		for f in 3:
			for j in 6:
				var x := -7.6 + j * 3.0
				back.append(["win", x, 1.1 + f * 3.1, 1.05, 1.25, FRAMES[(j + f) % 4]])
				if (j + f) % 2 == 0:
					back.append(["flue", x + 0.85, 2.2 + f * 3.1])
		side(l, d, 2, func(w: float) -> void:
			face(w, h, "redbrick", back, true, false)
			for y: float in [3.0, 6.1]:
				bx("stone", -w * 0.5, w * 0.5, y, y + 0.14, 0.0, 0.05))
		# 肚子：门洞那一条空出来
		var x0 := -l * 0.5 + 0.26
		var x1 := l * 0.5 - 0.26
		bx("cellar", x0, DOOR3 - 1.3, 0.0, h - 0.04, -F + 0.26, F - 0.30)
		bx("cellar", DOOR3 + 1.3, x1, 0.0, h - 0.04, -F + 0.26, F - 0.30)
		bx("cellar", DOOR3 - 1.3, DOOR3 + 1.3, 0.0, h - 0.04, -F + 0.26, F - 4.1)
		bx("cellar", DOOR3 - 1.3, DOOR3 + 1.3, 3.05, h - 0.04, F - 4.1, F - 0.32)
		_roof3(l, d, h))


## 单元门：开着，里头半截绿漆的楼道、信箱、往上拐的楼梯、一只灯泡
func _entry(F: float) -> void:
	at(Vector3(DOOR3, 0, F), 0.0, func() -> void:
		var bk := -3.7
		for w: Array in [[-1.25, -1.15, bk, -0.28], [1.15, 1.25, bk, -0.28], [-1.25, 1.25, bk - 0.1, bk]]:
			bx("hall_low", w[0], w[1], 0.0, 1.32, w[2], w[3])
			bx("hall_up", w[0], w[1], 1.32, 3.0, w[2], w[3])
		bx("hall_up", -1.2, 1.2, 2.95, 3.05, bk, -0.28)
		bx("concrete", -1.2, 1.2, 0.0, 0.10, bk, 0.0)
		for k in 11:
			bx("concrete", -0.02, 1.15, 0.10, 0.10 + 0.17 * (k + 1), -1.2 - 0.225 * (k + 1), -1.2 - 0.225 * k)
		for k in 6:
			var hz := -1.3 - 0.42 * k
			b(-0.05, -0.02, 0.2 + 0.30 * k, 1.05 + 0.30 * k, hz - 0.015, hz + 0.015, Color("#4f7a68"))
		rod([Vector3(-0.035, 1.02, -1.2), Vector3(-0.035, 2.78, -3.68)], 0.034, Color("#7a4a34"), 6)
		for k in 6:
			b(-1.08 + (k % 3) * 0.27, -0.84 + (k % 3) * 0.27, 1.42 + (k / 3) * 0.28, 1.66 + (k / 3) * 0.28, bk, bk + 0.12, Color("#4f7a68"))
			bx("flat", -1.04 + (k % 3) * 0.27, -0.88 + (k % 3) * 0.27, 1.56 + (k / 3) * 0.28, 1.58 + (k / 3) * 0.28, bk + 0.12, bk + 0.126, Color("#23302c"))
		prop("bicycle", Vector3(-0.85, 0.10, -2.1), PI * 0.5 + 0.05, 0.95)
		bulb(-0.3, 2.35, 2.95, -1.4)
		_add_lamp(Vector3(0.0, 2.25, 0.5), Color(1.0, 0.76, 0.46), 7.0, 1.6, 0.2)
		halo(Vector3(-0.3, 2.33, -1.4), 0.7, Color(1.0, 0.74, 0.40), 0.9)
		# 门套、雨搭、台阶、两扇敞着的绿门
		for s: float in [-1.0, 1.0]:
			bx("stone", minf(s * 0.90, s * 1.22), maxf(s * 0.90, s * 1.22), 0.0, 3.0, -0.02, 0.14)
			bx("enamel", minf(s * 0.84, s * 0.90), maxf(s * 0.84, s * 0.90), 0.10, 2.70, -1.10, -0.26, GREEN)
			bx("glass", minf(s * 0.83, s * 0.84), maxf(s * 0.83, s * 0.84), 1.4, 2.45, -0.98, -0.40, Color(0.9, 0.2, 0.0))
		bx("stone", -1.22, 1.22, 2.80, 3.05, -0.02, 0.14)
		bx("concrete", -1.5, 1.5, 3.05, 3.20, 0.0, 1.15)
		bx("c", -1.5, 1.5, 3.02, 3.22, 1.15, 1.18, Color("#b9ad94"))
		bx("stone", -1.35, 1.35, 0.0, 0.10, 0.0, 0.50)
		bx("enamel", 1.32, 1.98, 2.25, 2.60, 0.0, 0.03, Color("#2f5f9e"))
		words("3 号楼", Vector3(1.65, 2.425, 0.04), 0.0044, Color("#f4f1e6"), 45.0)
		rod([Vector3(0, 3.0, 0.5), Vector3(0, 2.86, 0.6)], 0.014, IRON, 5)
		lathe(Vector3(0, 2.72, 0.62), [[0.24, 0.0], [0.10, 0.12], [0.04, 0.17]], Color("#4f7a68"), 14)
		ell(Vector3(0, 2.71, 0.62), Vector3(0.06, 0.07, 0.06), Color("#ffe9b8"), 8, 6, "glow")
		halo(Vector3(0, 2.68, 0.62), 0.8, Color(1.0, 0.72, 0.38), 0.8)
		# 黑板报、石头棋桌、停着的车、藤椅
		_blackboard3(Vector3(-3.95, 0, 0.0))
		prop("chess_table", Vector3(-3.9, 0, 1.5), 0.0, 1.0)
		solid(-4.7, -3.1, 0.9, 2.1, 0.8)
		prop("bicycle", Vector3(2.6, 0, 0.55), 0.05)
		prop("bicycle", Vector3(2.9, 0, 0.95), -0.03)
		solid(1.6, 4.0, 0.2, 1.3, 1.0)
		prop("trash_bins", Vector3(-8.2, 0, 0.6), 0.0, 0.95)
		solid(-8.9, -7.5, 0.2, 1.0, 1.1)
		lounger(Vector3(-1.95, 0, 1.0), PI - 0.5)
		small(func() -> void:
			prop("pots_row", Vector3(-6.3, 0, 0.35), 0.0, 1.0)
			prop("cat_sleep", Vector3(1.1, 0.10, 0.28), 0.3)))


func _blackboard3(p: Vector3) -> void:
	at(p, 0.0, func() -> void:
		bx("wood", -0.90, 0.90, 1.05, 2.30, 0.045, 0.10)
		bx("chalkboard", -0.84, 0.84, 1.11, 2.24, 0.10, 0.112)
		bx("wood", -0.98, 0.98, 2.30, 2.37, 0.045, 0.28)
		words("黑 板 报", Vector3(0, 2.08, 0.12), 0.0046, Color("#f6e6a6"), 30.0)
		small(func() -> void:
			for col in 2:
				for line in 9:
					var x := -0.74 + col * 0.60
					var y := 1.86 - line * 0.072
					bx("chalk", x, x + 0.50 - 0.09 * float((line * 5 + col * 2) % 4), y, y + 0.015, 0.112, 0.114, Color("#d9ddd2"))
			for k in 10:
				var a := TAU * k / 10.0
				bc("chalk", Vector3(0.62 + cos(a) * 0.10, 1.62 + sin(a) * 0.10, 0.114), Vector3(0.07, 0.03, 0.003), 0.0, 0.0, Color("#f2cf5e"))))


## 楼顶：女儿墙、水箱、楼梯间、鸽棚、沙发、三道晾衣绳、一架公用天线
func _roof3(l: float, d: float, h: float) -> void:
	bx("felt", -l * 0.5 + 0.2, l * 0.5 - 0.2, h - 0.04, h + 0.02, -d * 0.5 + 0.2, d * 0.5 - 0.2)
	var o := Vector3(1.8, 0, 34.1)      # 平面图的点进自己的坐标
	for i in 4:
		var top: float = [0.60, 0.95, 0.95, 0.95][i]
		side(l, d, i, func(w: float) -> void:
			bx("redbrick", -w * 0.5, w * 0.5, h - 0.01, h + top, -0.24, 0.0)
			bx("stone", -w * 0.5 - 0.05, w * 0.5 + 0.05, h + top, h + top + 0.09, -0.29, 0.06)
			bx("stone", -w * 0.5 - 0.05, w * 0.5 + 0.05, h - 0.16, h, 0.0, 0.10)
			if i == 0:
				rod([Vector3(-w * 0.5, h + 1.10, -0.12), Vector3(w * 0.5, h + 1.10, -0.12)], 0.022, Color("#6f8a82"), 6)
				for k in 12:
					var x := lerpf(-w * 0.5 + 0.1, w * 0.5 - 0.1, k / 11.0)
					rod([Vector3(x, h + 0.6, -0.12), Vector3(x, h + 1.10, -0.12)], 0.016, Color("#6f8a82"), 5))
	at(Vector3(o.x, h, o.z), 0.0, func() -> void:
		# 水箱、楼梯间
		bx("concrete", -4.0, -1.0, 0.0, 2.2, -39.2, -37.2)
		bx("stone", -4.08, -0.92, 2.2, 2.32, -39.28, -37.12)
		rod([Vector3(-1.3, 0, -37.1), Vector3(-1.3, 2.5, -37.1)], 0.02, IRON, 5)
		rod([Vector3(-1.7, 0, -37.1), Vector3(-1.7, 2.5, -37.1)], 0.02, IRON, 5)
		for k in 7:
			rod([Vector3(-1.7, 0.3 + k * 0.3, -37.1), Vector3(-1.3, 0.3 + k * 0.3, -37.1)], 0.014, IRON, 4)
		bx("lime", 1.2, 5.4, 0.0, 2.6, -39.2, -36.6)
		bx("stone", 1.1, 5.5, 2.6, 2.74, -39.3, -36.5)
		bx("enamel", 2.6, 3.5, 0.02, 2.05, -36.62, -36.57, GREEN)
		# 鸽棚
		bx("wood", -10.3, -7.7, 0.35, 0.42, -31.4, -29.4)
		for x: float in [-10.2, -9.0, -7.8]:
			for z: float in [-31.3, -29.5]:
				b(x - 0.04, x + 0.04, 0.0, 1.7, z - 0.04, z + 0.04, WOOD_L)
		b(-10.3, -7.7, 0.42, 1.65, -31.4, -31.34, Color("#7d9a8c"))
		for x: float in [-10.3, -7.76]:
			b(x, x + 0.06, 0.42, 1.65, -31.4, -29.4, Color("#7d9a8c"))
		for k in 14:
			b(-10.25 + k * 0.19, -10.22 + k * 0.19, 0.42, 1.65, -29.44, -29.41, WOOD_L)
		bc("iron", Vector3(-9.0, 1.78, -30.4), Vector3(3.0, 0.04, 2.4), 0.0, 0.10, Color("#a8785c"))
		# 旧沙发、晾衣绳
		prop("sofa_old", Vector3(4.0, 0, -32.35), PI, 1.0)
		for z: float in [-31.2, -32.9, -34.6]:
			for x: float in [-6.8, 0.6]:
				pole(Vector3(x, 0, z), 0.035, 2.45, Color("#8f8a80"), 0.03, 6)
		clothesline(Vector3(-6.8, 2.4, -31.2), Vector3(0.6, 2.4, -31.2), [[1.4, 2.0, 1.7, Color("#efe8da"), 3, "sheet"], [5.6, 2.0, 1.7, Color("#a9cbd0"), 2, "sheet"]], 0.06)
		clothesline(Vector3(-6.8, 2.4, -32.9), Vector3(0.6, 2.4, -32.9), [[3.4, 2.0, 1.7, Color("#e9b7ae"), 0, "sheet"]], 0.06)
		_wire(Vector3(-6.8, 2.4, -34.6), Vector3(0.6, 2.4, -34.6), 0.06))
	# 公用天线：四根撑杆的铁架子，三层鱼骨，刷着红白漆，老远一眼认得
	var t: Dictionary = P0["高地标"]["三号楼天线"]
	var top := float(t["顶高"])
	at(Vector3(float(t.x) + 1.8, h, 34.1 - float(t.y)), 0.0, func() -> void:
		var hh := top - h
		var red := Color("#c9473c")
		for k in 8:
			rod([Vector3(0, hh * k / 8.0, 0), Vector3(0, hh * (k + 1) / 8.0, 0)], 0.085 - 0.004 * k, red if k % 2 == 0 else Color("#efe8da"), 8)
		for s: Vector2 in [Vector2(-0.75, -0.75), Vector2(0.75, -0.75), Vector2(-0.75, 0.6), Vector2(0.75, 0.6)]:
			rod([Vector3(s.x, 0, s.y), Vector3(0, hh * 0.42, 0)], 0.03, Color("#8f9698"), 5)
		for q: Array in [[hh - 0.1, 1.5, 0.5], [hh - 1.5, 1.25, -0.6], [hh - 2.8, 1.0, 1.4]]:
			at(Vector3(0, q[0], 0), q[2], func() -> void:
				rod([Vector3(-float(q[1]), 0, 0), Vector3(float(q[1]), 0, 0)], 0.045, Color("#b9bcb6"), 6)
				for k in 7:
					var hf := (0.85 - 0.075 * k) * float(q[1]) / 1.5
					var x := lerpf(-float(q[1]), float(q[1]), k / 6.0)
					rod([Vector3(x, 0, -hf), Vector3(x, 0, hf)], 0.032, Color("#d3d3ca"), 5))
		ell(Vector3(0, hh + 0.12, 0), Vector3.ONE * 0.13, Color("#ff5a48"), 8, 6, "ember")
		halo(Vector3(0, hh + 0.12, 0), 1.3, Color(1.0, 0.30, 0.22), 0.7))


# ---------------------------------------------------------------- 街东头、路面、杆子

## 收口：自行车铺、茶社、拐角那间平房
func _far_end() -> void:
	var o := lot_of("自行车铺")
	var F: float = o.deep * 0.5
	at(o.at, o.yaw, func() -> void:
		house(o.long, o.deep, o.h, {"seed": 29, "deep": 1.8, "stacks": [[2.2, -0.4]], "faces": [
			[["gap", -2.6, 0.0, 3.6, 2.5], ["win", 2.1, 1.1, 1.2, 1.3, BLUE]], [], [["high", -1.6, 2.0, 0.9, 0.55], ["high", 1.6, 2.0, 0.9, 0.55]], [["ivy", 0.0, 1.8, 1.2, 1.4, 70]]]})
		_inside(-2.65, 1.05, F, 1.8, 2.52, Color("#6b7f99"))
		_tube_light(-0.8, 2.42, F - 0.8, 5.0, 1.2, 0.6)
		for k in 4:
			_ring_b("rubber", Vector3(-2.1 + k * 0.72, 1.65 + 0.1 * (k % 2), F - 1.70), 0.33, 0.03, Basis())
		_brackets(-0.8, F, 0.6)
		board("修 车", -0.8, 3.26, 1.9, 0.54, F + 0.42, Color("#2b2a33"), Color("#f4eee1"), 0.0084)
		prop("bicycle", Vector3(-1.4, 0, F + 0.6), 0.1)
		prop("bicycle", Vector3(1.9, 0, F + 0.5), -0.06)
		prop("tyre", Vector3(0.6, 0, F + 0.3), 0.3)
		solid(-2.4, -0.4, F + 0.2, F + 1.0, 1.0))
	o = lot_of("茶社")
	at(o.at, -PI * 0.5, func() -> void:      # 脸朝西，正对着整条街
		var l: float = o.deep
		var d: float = o.long
		var h: float = o.h
		var fr: Array = []
		for k in 5:
			var x := -4.6 + k * 2.3
			fr.append(["win", x, 4.0, 1.7, 1.6, Color("#8a4a34")])
			if k != 2:
				fr.append(["win", x, 1.0, 1.7, 1.6, Color("#8a4a34")])
		fr.append(["double", 0.0, 1.7, 2.7, Color("#8a3a30")])
		for i in 4:
			side(l, d, i, func(w: float) -> void:
				var it: Array = fr
				if i != 0:
					it = []
					for k in maxi(1, int(w / 2.6)):
						for f in 2:
							it.append(["win", (float(k) + 0.5 - maxi(1, int(w / 2.6)) * 0.5) * 2.4, 1.0 + f * 3.0, 1.1, 1.4, Color("#8a4a34")])
				face(w, h, "yang", it)
				bx("wood", -w * 0.5, w * 0.5, 3.05, 3.25, 0.0, 0.10)
				if i == 0:      # 底下木板壁、上头一道红漆栏杆、花格
					for e: Array in [[-w * 0.5, -5.5], [-3.7, -3.2], [-1.4, -0.95], [0.95, 1.4], [3.2, 3.7], [5.5, w * 0.5]]:
						bx("wood", e[0], e[1], 0.34, 3.05, 0.0, 0.05)
					for x: float in [-4.6, -2.3, 2.3, 4.6]:
						bx("wood", x - 0.92, x + 0.92, 0.34, 0.98, 0.0, 0.05)
						for q in 5:
							rod([Vector3(x - 0.72 + q * 0.36, 1.0, 0.0), Vector3(x - 0.72 + q * 0.36, 2.6, 0.0)], 0.018, Color("#7a3a2c"), 4)
					for x in 5:
						var cx := -4.6 + x * 2.3
						for q in 5:
							rod([Vector3(cx - 0.72 + q * 0.36, 4.0, 0.0), Vector3(cx - 0.72 + q * 0.36, 5.6, 0.0)], 0.018, Color("#7a3a2c"), 4)
						for q: float in [4.45, 5.15]:
							rod([Vector3(cx - 0.85, q, 0.0), Vector3(cx + 0.85, q, 0.0)], 0.018, Color("#7a3a2c"), 4))
		bx("cellar", -l * 0.5 + 0.26, l * 0.5 - 0.26, 0.0, h - 0.02, -d * 0.5 + 0.26, d * 0.5 - 0.26)
		pitched(l, d, h, 1.5, "lime", 0.7)
		var z := d * 0.5
		at(Vector3(0, 3.35, z), 0.0, func() -> void:      # 腰檐
			quad(along("rooftile"), Vector3(-l * 0.5, -0.28, 0.95), Vector3(l * 0.5, -0.28, 0.95), Vector3(l * 0.5, 0.22, 0.0), Vector3(-l * 0.5, 0.22, 0.0), Vector3(0, 0.88, 0.47))
			bx("wood", -l * 0.5, l * 0.5, -0.36, -0.28, 0.80, 0.95))
		for x: float in [-5.4, -2.7, 2.7, 5.4]:
			pole(Vector3(x, 0, z + 0.85), 0.07, 3.05, Color("#8a4a34"), 0.07, 8)
		board("河 畔 茶 社", 0.0, 3.66, 3.4, 0.66, z + 0.98, Color("#3a2a24"), Color("#e8bf62"), 0.0098, Color("#8a4a34"))
		for x: float in [-4.0, -1.35, 1.35, 4.0]:
			lantern(Vector3(x, 3.02, z + 0.8), 1.15)
			halo(Vector3(x, 2.6, z + 0.8), 0.8, Color(1.0, 0.42, 0.24), 0.7)
		_add_lamp(Vector3(0, 2.6, z + 1.3), Color(1.0, 0.62, 0.36), 8.0, 1.5)
		solid(-l * 0.5, l * 0.5, z + 0.7, z + 0.95, 0.5)
		bx("wood", -5.4, -1.2, 0.42, 0.50, z + 0.72, z + 0.95)
		bx("wood", 1.2, 5.4, 0.42, 0.50, z + 0.72, z + 0.95)
		prop("chess_table", Vector3(-3.2, 0, z + 1.7), 0.2)
		prop("planter_long", Vector3(3.4, 0, z + 1.4), 0.0, 1.0))
	at(pt([9.2, 15.7]), PI, func() -> void:
		house(6.7, 3.6, 3.1, {"seed": 31, "stacks": [[-2.0, 0.2]], "faces": [
			[["win", -1.9, 1.05, 1.3, 1.35, GREEN], ["door", 0.0, 1.0, 2.25, PLUM], ["couplet", 0.0, 1.0, 2.25], ["win", 1.9, 1.05, 1.3, 1.35, GREEN], ["pots", 1.9, 1.2]], [["ivy", 0.0, 1.6, 1.2, 1.4, 70]], [["high", -1.6, 2.0, 0.9, 0.55], ["high", 1.6, 2.0, 0.9, 0.55]], [["blind", 0.0, 1.1, 1.0, 1.2]]]})
		bulb(0.0, 2.5, 2.78, 2.1, Color("#4f6b60")))


## 路面：补过的柏油、井盖、雨水箅子、粉笔画的格子、泼过水的一片
func _road() -> void:
	var on := func(p: Array, yaw_deg: float, f_: Callable) -> void: at(pt(p), deg_to_rad(yaw_deg), f_)
	# 补丁：四四方方，边上一圈沥青
	for q: Array in [[[-19.6, 22.4], 15.0, 2.6, 1.5], [[-6.4, 24.2], 0.0, 1.7, 2.4], [[5.6, 25.4], 4.0, 3.0, 1.2], [[13.4, 21.8], 23.0, 1.6, 1.6], [[-24.6, 20.2], 15.0, 1.3, 1.9]]:
		on.call(q[0], q[1], func() -> void:
			bx("flat", -float(q[2]) * 0.5 - 0.05, float(q[2]) * 0.5 + 0.05, 0.0, 0.012, -float(q[3]) * 0.5 - 0.05, float(q[3]) * 0.5 + 0.05, Color("#4a464e"))
			bx("tarmac", -float(q[2]) * 0.5, float(q[2]) * 0.5, 0.0, 0.016, -float(q[3]) * 0.5, float(q[3]) * 0.5, Color(0.86, 0.85, 0.88)))
	for q: Array in [[-15.0, 23.4], [1.4, 23.8], [14.8, 22.2]]:      # 井盖
		on.call(q, 0.0, func() -> void:
			cyl("c", Vector3.ZERO, 0.38, 0.38, 0.016, 20, Color("#8d8890"))
			cyl("c", Vector3(0, 0.004, 0), 0.32, 0.32, 0.016, 20, Color("#57535a"))
			for i in range(-2, 3):
				var hf := 0.26 - absi(i) * 0.036
				bx("flat", -hf, hf, 0.02, 0.026, i * 0.095 - 0.012, i * 0.095 + 0.012, Color("#8a858c")))
	# 路沿石：北边、南边各一溜，店门口断开（不垫高，走着不绊）
	for e: Array in [[[-27.0, 21.0], [-12.0, 25.0]], [[-12.0, 25.0], [3.0, 25.0]], [[3.0, 25.0], [10.0, 23.0]]]:
		var a := pt(e[0])
		var c := pt(e[1])
		at(a, atan2(-(c - a).z, (c - a).x), func() -> void:
			var run := a.distance_to(c)
			for s: float in [-3.30, 3.30]:
				var x := 0.6
				while x < run - 0.6:
					bx("stone", x, x + 0.92, 0.0, 0.022, s - 0.10, s + 0.10)
					x += 0.98)
	small(func() -> void:
		# 小卖部门口：跳房子、小孩画的太阳和小人
		at(pt([-14.9, 25.6]), deg_to_rad(15.0), func() -> void:
			for k in 8:
				var g := [[0, 0], [1, 0], [2, -0.5], [2, 0.5], [3, 0], [4, -0.5], [4, 0.5], [5, 0]][k] as Array
				_square(Vector3(float(g[0]) * 0.5, 0.0, float(g[1]) * 0.5), 0.24, Color("#f2ecdc"))
			for k in 9:
				var a := TAU * k / 9.0
				bc("chalk", Vector3(-1.2 + cos(a) * 0.42, 0.013, 0.3 + sin(a) * 0.42), Vector3(0.20, 0.004, 0.03), -a, 0.0, Color("#f0c85a"))
			stain(Vector3(-1.2, 0, 0.3), 0.26, 0.26, Color("#f0c85a"), 0.013)
			ell(Vector3(3.3, 0.03, 0.05), Vector3(0.05, 0.03, 0.04), Color("#9c5546"), 6, 4))
		for q: Array in [[-23.0, 23.4], [-17.6, 21.2], [-3.4, 22.2], [7.4, 22.6]]:
			stain(pt(q), 0.8, 0.45, Color("#66616b"))
		for k in 26:      # 树底下的落叶
			var c: Array = [[-9.9, 27.0], [-11.2, 20.6], [8.6, 20.6]][k % 3]
			stain(pt(c) + Vector3(_deco.randf_range(-2.2, 2.2), 0.004, _deco.randf_range(-1.2, 1.4)), 0.055, 0.035, [Color("#a8a050"), Color("#c99a48")][k % 2])
		prop("football_old", pt([-7.6, 23.0]), 0.0, 1.0))


## 电线杆四根、路灯、横过街的电线
func _street_poles() -> void:
	var spots := [[-28.6, 22.9], [-11.7, 21.7], [6.4, 20.6], [13.0, 25.2]]
	var aim := [15.0, 8.0, -8.0, -23.0]
	for i in 4:
		var p := pt(spots[i])
		pylon(p, 7.6, deg_to_rad(float(aim[i]) + 90.0))
		solid(p.x - 0.16, p.x + 0.16, p.z - 0.16, p.z + 0.16, 7.0)
	street_light(pt(spots[0]), deg_to_rad(90.0), 5.0)
	street_light(pt(spots[1]), deg_to_rad(180.0), 5.0)
	street_light(pt(spots[2]), deg_to_rad(180.0), 5.0)
	street_light(pt(spots[3]), deg_to_rad(0.0), 5.0)
	for i in 3:
		wires(pt(spots[i], 7.14), pt(spots[i + 1], 7.14), 4, 0.55)
	# 进户的线
	for q: Array in [[spots[0], [-23.6, 25.7], 3.3], [spots[1], [-17.0, 27.4], 3.5], [spots[1], [-7.6, 28.6], 6.6], [spots[2], [6.0, 28.6], 6.8], [spots[2], [-1.0, 21.4], 3.3], [spots[3], [16.8, 23.9], 3.4], [spots[1], [-14.2, 20.5], 3.3]]:
		for k in 2:
			_wire(pt(q[0], 6.5 - k * 0.12), pt(q[1], float(q[2]) - k * 0.15), 0.35 + 0.1 * k)
