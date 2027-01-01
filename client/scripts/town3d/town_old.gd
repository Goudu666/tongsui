extends "res://scripts/town3d/town_lane.gd"
## 老街和楼东夹道（docs/TOWN3D.md）：理发馆、山货铺、照相馆一溜朝南，吃一天太阳；对过是一道背阴的长墙，里头是二层小楼和三号楼的后院。
## 到老楼后身拐弯往南，左手澡堂、水铺冒着热气，右手三号楼的东山墙，出去就是门前街。

const OLD_WALLS := Rect2(-30.1, 25.5, 43.2, 34.5)       ## 这一块里的高墙自己细搭（平面图坐标）

static func in_old(w: Dictionary) -> bool:
	return float(w["高"]) > 1.9 and OLD_WALLS.has_point(Vector2(w["从"][0], w["从"][1])) and OLD_WALLS.has_point(Vector2(w["到"][0], w["到"][1])) and float(w["从"][1]) > 29.0


func old_street() -> void:
	_barber()
	_sundries()
	_photo()
	_bathhouse()
	_south_wall()
	_shop_back_yard()
	_alley_east()
	_closing()
	_old_road()
	_old_poles()
	tree(pt([-7.9, 61.0]), 3.3, 8.8, 3.1, "huai", 1.0)            # 拐弯那儿，两家铺子当中
	tree(pt([-5.4, 50.3]), 3.3, 7.8, 2.7, "huai", 0.9)            # 后院里，伸过墙来
	tree(pt([-12.3, 50.9]), 3.2, 6.9, 1.9, "huai", 0.8)
	tree(pt([5.2, 45.6]), 3.0, 7.0, 2.3, "huai", 0.6)
	tree(pt([15.2, 30.8]), 3.0, 7.8, 2.6, "huai", 0.6)            # 夹道南口东边墙后头
	tree(pt([10.6, 58.2]), 3.0, 8.4, 2.9, "huai", 0.6)            # 东口墙后头


# ---------------------------------------------------------------- 几家都用的

# ---------------------------------------------------------------- 理发馆

func _barber() -> void:
	var o := lot_of("理发馆")
	var F: float = o.deep * 0.5
	var green := Color("#3f7f6c")
	at(o.at, o.yaw, func() -> void:
		house(o.long, o.deep, o.h, {"seed": 41, "key": "oldbrick", "keys": ["lime", "oldbrick", "oldbrick", "oldbrick"], "deep": 2.0, "stacks": [[-3.9, -0.6]], "tv": [[2.6, 0.4]], "faces": [
			[["win", -4.15, 1.05, 1.15, 1.35, BLUE], ["pots", -4.15, 1.0], ["door", -2.75, 0.95, 2.2, PLUM], ["couplet", -2.75, 0.95, 2.2], ["gap", -1.45, 0.78, 2.5, 1.90], ["gap", 1.2, 0.0, 1.15, 2.68], ["gap", 2.5, 0.78, 2.35, 1.90], ["pipe", 5.08]],
			[["ivy", 0.9, 1.7, 1.1, 1.5, 80]], [["high", -2.4, 2.0, 0.9, 0.55], ["high", 2.0, 2.0, 0.9, 0.55]], [["win", 0.0, 1.1, 1.1, 1.25, GREEN], ["meter", 1.5, 1.5]]]})
		_hood(-2.75, 1.5, 2.72)
		_inside(-1.5, 4.9, F, 2.0, 2.72, Color("#8fb8a8"))
		_shopfront(-1.45, 1.05, 0.78, 2.68, F, green, 2)
		_shopfront(2.5, 4.85, 0.78, 2.68, F, green, 2)
		for e: Array in [[-1.5, 1.12], [2.43, 4.9]]:      # 窗台底下一格一格的绿木板
			bx("enamel", e[0], e[1], 0.10, 0.78, F, F + 0.05, green)
			bx("wood", float(e[0]) - 0.04, float(e[1]) + 0.04, 0.72, 0.79, F - 0.26, F + 0.16)
			for k in 3:
				var x := lerpf(e[0], e[1], (k + 0.5) / 3.0)
				bx("enamel", x - 0.34, x + 0.34, 0.20, 0.64, F + 0.05, F + 0.062, green.darkened(0.22))
		for x: float in [-1.56, 1.16, 2.39, 4.96]:      # 柱子
			bx("enamel", x - 0.07, x + 0.07, 0.0, 2.9, F, F + 0.10, Color("#8a4a3a"))
		bx("stone", 1.05, 2.5, 0.0, 0.10, F - 0.28, F + 0.42)
		at(Vector3(1.25, 0, F - 0.16), -1.15, func() -> void:      # 敞着的玻璃门
			bx("enamel", 0.0, 1.0, 0.10, 2.60, -0.02, 0.02, green)
			bx("glass", 0.12, 0.88, 0.95, 2.45, 0.02, 0.026, Color(0.3, 0.3, 0.1)))
		# 里头：一溜大镜子、台面、三把铁椅子
		for k in 3:
			var x := -0.45 + k * 2.05
			bx("enamel", x - 0.62, x + 0.62, 1.00, 2.28, F - 1.98, F - 1.95, Color("#f2ede0"))
			bx("shiny", x - 0.56, x + 0.56, 1.06, 2.22, F - 1.95, F - 1.945, Color("#b7d0d3"))
			quad("flat", Vector3(x - 0.30, 1.06, F - 1.94), Vector3(x - 0.05, 1.06, F - 1.94), Vector3(x + 0.42, 2.22, F - 1.94), Vector3(x + 0.17, 2.22, F - 1.94), Vector3.BACK, Color("#dcebea"))
			_barber_chair(Vector3(x, 0.03, F - 1.12), 0.3 - 0.3 * k)
		bx("enamel", -1.4, 4.8, 0.84, 0.90, F - 1.98, F - 1.62, Color("#eef0ea"))
		for k in 20:
			cyl("flat", Vector3(-1.25 + k * 0.31, 0.90, F - 1.74 + 0.07 * (k % 2)), 0.035, 0.028, 0.12 + 0.05 * (k % 3), 6, [Color("#5f9a8a"), Color("#d98a3a"), Color("#e9e2d2"), Color("#c9605c")][k % 4])
		words("男女理发  烫发  刮脸", Vector3(1.7, 2.50, F - 1.93), 0.0042, Color("#a8342c"), 24.0)
		_tube_light(0.3, 2.62, F - 0.9, 5.6, 1.3, 0.6)
		_tube_light(3.4, 2.62, F - 0.9, 5.0, 1.0, 0.4)
		# 招牌、两根三色柱
		board("理 发 馆", 1.7, 3.24, 3.6, 0.58, F + 0.42, CREAM, Color("#a8342c"), 0.0098, Color("#8a4a3a"))
		for x: float in [0.3, 3.1]:
			_brackets(x, F, 0.2)
		for x: float in [-1.56, 4.96]:
			_barber_pole(Vector3(x, 1.55, F + 0.26))
		# 门口：晾毛巾的架子、洗头盆、坐着壶的炉子、等座的长凳
		clothesline(Vector3(-1.35, 2.02, F + 0.92), Vector3(1.15, 2.02, F + 0.92), [[0.24, 0.32, 0.62, Color("#f4f1e8"), 3, "towel"], [0.62, 0.32, 0.58, Color("#f4f1e8"), 1, "towel"], [1.00, 0.32, 0.64, Color("#eaf0ee"), 3, "towel"], [1.40, 0.32, 0.60, Color("#f4f1e8"), 1, "towel"], [1.80, 0.32, 0.62, Color("#f6e9e4"), 3, "towel"], [2.20, 0.32, 0.58, Color("#f4f1e8"), 1, "towel"]], 0.03)
		for x: float in [-1.42, 1.2]:
			rod([Vector3(x, 0.0, F + 0.72), Vector3(x, 2.05, F + 0.92), Vector3(x, 0.0, F + 1.12)], 0.018, WOOD_L, 5)
		solid(-1.5, -1.3, F + 0.65, F + 1.15, 1.2)
		solid(1.1, 1.3, F + 0.65, F + 1.15, 1.2)
		at(Vector3(4.45, 0, F + 0.42), 0.0, func() -> void:
			legs(-0.20, 0.20, -0.18, 0.18, 0.74, 0.014, Color("#e6e2d4"))
			rod([Vector3(0, 0.74, -0.2), Vector3(0, 1.32, -0.2)], 0.014, Color("#e6e2d4"), 5)
			_basin(Vector3(0, 0.72, 0), 0.25, Color("#eef1ec"))
			cyl("flat", Vector3(0, 0.79, 0), 0.20, 0.20, 0.004, 12, Color("#a9cbd0"))
			cloth(Vector3(0, 1.30, -0.17), 0.30, 0.44, Color("#e88f9a"), 1, "towel")
			solid(-0.28, 0.28, -0.25, 0.28, 0.9))
		_kettle_stove(Vector3(3.75, 0, F + 0.45))
		bench_at(Vector3(-0.15, 0, F + 0.42), 0.0, 1.5)
		solid(-0.9, 0.6, F + 0.25, F + 0.6, 0.45)
		small(func() -> void:
			bx("flat", 2.72, 3.12, 1.35, 1.95, F - 0.145, F - 0.14, Color("#f1ead8"))      # 贴在玻璃上的发型画
			bx("flat", 3.3, 3.7, 1.35, 1.95, F - 0.145, F - 0.14, Color("#e9c9b0"))
			_head(2.92, 1.62, F - 0.138, 0.13, "bob", Color("#c84f62"))
			_head(3.5, 1.62, F - 0.138, 0.13, "short", Color("#4c7391"))
			prop("pots_row", Vector3(-4.1, 0, F + 0.32), 0.0, 0.9)
			for k in 7:      # 扫到门边的碎头发
				stain(Vector3(1.5 + 0.10 * k, 0, F + 0.55 + 0.05 * (k % 3)), 0.07, 0.04, Color("#3a322f"))))


## 铸铁的理发椅：白瓷身子、红皮子
func _barber_chair(p: Vector3, yaw: float) -> void:
	at(p, PI + yaw, func() -> void:
		cyl("enamel", Vector3.ZERO, 0.28, 0.25, 0.06, 14, Color("#e9ebe6"))
		cyl("shiny", Vector3(0, 0.06, 0), 0.07, 0.07, 0.34, 10, Color("#c3c7ca"))
		b(-0.28, 0.28, 0.40, 0.54, -0.26, 0.28, Color("#9c3038"))
		r(Vector3(0, 0.86, -0.28), Vector3(0.54, 0.66, 0.12), 0.0, -0.14, 0.0, Color("#9c3038"))
		r(Vector3(0, 1.30, -0.36), Vector3(0.28, 0.16, 0.10), 0.0, -0.14, 0.0, Color("#9c3038"))
		for s: float in [-0.33, 0.33]:
			bx("enamel", s - 0.035, s + 0.035, 0.40, 0.74, -0.24, 0.24, Color("#e9ebe6"))
			bx("c", s - 0.045, s + 0.045, 0.74, 0.79, -0.26, 0.26, Color("#9c3038"))
		bx("enamel", -0.20, 0.20, 0.10, 0.16, 0.36, 0.58, Color("#c3c7ca")))


## 红白蓝三色柱：白柱子上缠两道斜条
func _barber_pole(p: Vector3) -> void:
	at(p, 0.0, func() -> void:
		rod([Vector3(0, 0.0, 0), Vector3(0, 0.0, -0.18)], 0.02, IRON, 5)
		rod([Vector3(0, 0.78, 0), Vector3(0, 0.78, -0.18)], 0.02, IRON, 5)
		cyl("lamp", Vector3(0, 0.04, 0), 0.095, 0.095, 0.70, 12, Color("#f6f2e8"))
		for c: Array in [[0.0, "#c9352c"], [PI, "#3a5f9e"]]:
			for turn in 3:
				var pts: Array = []
				for k in 9:
					var u := (turn + k / 8.0) / 3.0
					var a := float(c[0]) + u * TAU * 1.6
					pts.append(Vector3(cos(a) * 0.088, 0.07 + u * 0.63, sin(a) * 0.088))
				rod(pts, 0.026, Color(str(c[1])), 4)
		for y: float in [-0.03, 0.74]:
			cyl("shiny", Vector3(0, y, 0), 0.115, 0.115, 0.07, 12, Color("#d2d5d6"))
		ell(Vector3(0, 0.83, 0), Vector3(0.07, 0.05, 0.07), Color("#d2d5d6"), 8, 5, "shiny"))


# ---------------------------------------------------------------- 山货铺

func _sundries() -> void:
	var o := lot_of("杂货")
	var F: float = o.deep * 0.5
	at(o.at, o.yaw, func() -> void:
		house(o.long, o.deep, o.h, {"seed": 43, "key": "oldbrick", "deep": 2.0, "stacks": [[2.4, -0.8]], "faces": [
			[["gap", -2.75, 0.0, 5.5, 2.62]], [["ivy", 1.0, 1.9, 0.9, 1.2, 50]], [["high", -1.4, 2.0, 0.9, 0.55], ["high", 1.4, 2.0, 0.9, 0.55]], [["blind", 0.4, 1.1, 1.0, 1.2]]]})
		_inside(-2.75, 2.75, F, 2.0, 2.64, Color("#9a7a52"))
		_shelf(-2.65, 2.65, 0.40, 2.55, F - 1.97, 0.48, 0.34)
		_tube_light(-0.9, 2.54, F - 0.9, 5.6, 1.3, 0.65)
		for x: float in [-2.82, 2.82]:      # 门板摘下来，靠两边码着
			for k in 3:
				r(Vector3(x + signf(x) * (0.10 + 0.03 * k), 1.22, F + 0.07 + 0.05 * k), Vector3(0.34, 2.4, 0.035), 0.0, -0.04, 0.0, Color("#4f7f74").darkened(0.08 * k))
		board("山 货 日 杂", 0.0, 3.24, 3.3, 0.56, F + 0.42, Color("#2e7566"), Color("#f3d58c"), 0.0088, Color("#20483f"))
		_brackets(0.0, F, 1.1)
		# 檐下一根长杆，挂满了：鸡毛掸子、笊篱、篮子、壶、草帽
		rod([Vector3(-2.7, 2.44, F + 0.30), Vector3(2.7, 2.44, F + 0.30)], 0.02, Color("#b8924e"), 6)
		for k in 13:
			var x := -2.5 + k * 0.415
			var sway := Vector3(x, 2.44, F + 0.30)
			rod([sway, sway + Vector3(0, -0.12, 0)], 0.006, IRON, 4)
			match k % 5:
				0:      # 鸡毛掸子
					rod([sway + Vector3(0, -0.10, 0), sway + Vector3(0, -0.34, 0)], 0.011, WOOD_L, 5)
					ell(sway + Vector3(0, -0.52, 0), Vector3(0.075, 0.20, 0.075), [Color("#b5404e"), Color("#a8622f")][k % 2], 8, 6)
				1:      # 提篮
					lathe(sway + Vector3(0, -0.48, 0), [[0.11, 0.0], [0.18, 0.16], [0.19, 0.17], [0.16, 0.15]], Color("#c79a52"), 10)
					rod([sway + Vector3(-0.18, -0.32, 0), sway + Vector3(-0.10, -0.12, 0), sway + Vector3(0.10, -0.12, 0), sway + Vector3(0.18, -0.32, 0)], 0.012, Color("#a67a3a"), 5)
				2: _kettle(sway + Vector3(0, -0.42, 0), [Color("#4f8f80"), Color("#c9cfcf"), Color("#c9605c")][k % 3], 0.95)
				3:      # 草帽
					at(sway + Vector3(0, -0.30, 0), 0.0, func() -> void:
						prism(arc(0, 0, 0.22, 0.22, 14, 0.0, TAU - 0.45), 0.0, 0.012, Color("#e2c47e"))
						ell(Vector3(0, 0, 0.02), Vector3(0.11, 0.11, 0.08), Color("#d9b86a"), 9, 5)
						_ring("c", Vector3(0, 0, 0.03), 0.112, 0.012))
				4:      # 笊篱、铲子
					rod([sway + Vector3(0, -0.10, 0), sway + Vector3(0, -0.42, 0)], 0.010, WOOD_L, 5)
					ell(sway + Vector3(0, -0.50, 0), Vector3(0.10, 0.10, 0.04), Color("#aeb4b6"), 9, 5, "shiny")
		# 门口地上：一摞一摞的盆、立着给人看花的盆、缸、坛子、扫帚
		for q: Array in [[-2.15, 0.27, 6, "#eef1ec"], [-1.52, 0.23, 5, "#f0cdd0"]]:
			for k in int(q[2]):
				_basin(Vector3(q[0] + 0.01 * (k % 2), k * 0.055, F + 0.48), float(q[1]), Color(str(q[3])) if k % 2 == 0 else Color("#cfe2dd"))
		for k in 3:
			at(Vector3(-2.3 + k * 0.56, 0.72 + 0.03 * k, F - 0.25), 0.0, _dish.bind(0.24, [Color("#f3f1e8"), Color("#cfe2dd"), Color("#f3d9d6")][k]))
		bx("wood", -2.65, -0.75, 0.40, 0.46, F - 0.42, F - 0.12)
		bx("wood", -2.65, -0.75, 0.0, 0.40, F - 0.40, F - 0.36)
		for q: Array in [[1.25, 0.62, 0.30, "#6a4536"], [1.95, 0.48, 0.24, "#7d5a44"], [2.45, 0.34, 0.19, "#5a3f38"]]:      # 大缸小坛
			var rad := float(q[2])
			var hh := float(q[1])
			lathe(Vector3(q[0], 0, F + 0.45), [[rad * 0.62, 0.0], [rad, hh * 0.55], [rad * 0.92, hh * 0.92], [rad * 0.98, hh], [rad * 0.84, hh], [rad * 0.8, hh * 0.8]], Color(str(q[3])), 14, "enamel")
			cyl("flat", Vector3(q[0], hh * 0.8, F + 0.45), rad * 0.8, rad * 0.8, 0.004, 12, Color("#2b2226"))
		for k in 6:      # 一捆笤帚
			rod([Vector3(0.18 + k * 0.06, 0.55, F + 0.34), Vector3(0.12 + k * 0.08, 1.30, F + 0.12)], 0.013, WOOD_L, 4)
			r(Vector3(0.20 + k * 0.055, 0.30, F + 0.42), Vector3(0.10, 0.54, 0.07), 0.0, -0.3, 0.05 * (k - 3), Color("#c9a050"))
		solid(-2.45, -1.25, F + 0.2, F + 0.78, 0.7)
		solid(0.05, 2.7, F + 0.1, F + 0.78, 0.9)
		small(func() -> void:
			for k in 5:
				thermos(Vector3(-0.55 + k * 0.20, 0.03, F - 0.45), [Color("#c4574a"), Color("#4f8f80"), Color("#e0b04a"), Color("#4c7391"), Color("#b5607a")][k])
			for k in 4:
				bx("flat", -2.62, -2.60, 1.2 + k * 0.001, 1.9, F - 1.5 + k * 0.28, F - 1.28 + k * 0.28, [Color("#e6c06a"), Color("#d9626f"), Color("#9fc3cc"), Color("#f1ead8")][k])
			prop("cat_sleep", Vector3(-0.95, 0.46, F - 0.27), 0.2)))


# ---------------------------------------------------------------- 照相馆

func _photo() -> void:
	var o := lot_of("照相馆")
	var F: float = o.deep * 0.5
	var trim := Color("#8f3645")
	at(o.at, o.yaw, func() -> void:
		house(o.long, o.deep, o.h, {"seed": 47, "key": "lime", "keys": ["lime", "oldbrick", "oldbrick", "oldbrick"], "deep": 2.0, "eave": 0.12, "tv": [[4.4, 0.3]], "faces": [
			[["gap", -4.95, 0.62, 3.1, 2.06], ["gap", -1.55, 0.0, 1.5, 2.68], ["gap", 0.25, 0.62, 2.75, 2.06], ["win", 4.35, 1.05, 1.3, 1.35, GREEN], ["pots", 4.35, 1.1], ["pipe", 5.5]],
			[["ivy", 0.4, 1.8, 1.2, 1.4, 90]], [["high", -3.0, 2.0, 0.9, 0.55], ["high", 0.0, 2.0, 0.9, 0.55], ["high", 3.0, 2.0, 0.9, 0.55]], [["win", 0.6, 1.1, 1.1, 1.25, BLUE]]]})
		# 门脸上砌高的一截：三级台阶、当中一个圆，老远就认得
		for q: Array in [[-5.3, 3.3, 3.05, 3.95], [-3.7, 1.7, 3.95, 4.45], [-2.3, 0.3, 4.45, 4.95]]:
			bx("lime", q[0], q[1], q[2], q[3], F - 0.02, F + 0.20)
			bx("stone", float(q[0]) - 0.06, float(q[1]) + 0.06, q[3], float(q[3]) + 0.09, F - 0.08, F + 0.27)
		for x: float in [-5.2, -1.72, 0.10, 3.2]:      # 壁柱
			bx("lime", x - 0.13, x + 0.13, 0.0, 2.78, F + 0.0, F + 0.26, Color(0.94, 0.92, 0.9))
			bx("stone", x - 0.17, x + 0.17, 0.0, 0.40, F, F + 0.30)
		bx("stone", -5.3, 3.3, 2.78, 2.90, F, F + 0.30)
		_disc("enamel", Vector3(-1.0, 4.42, F + 0.215), 0.40, trim, 22)
		_disc("enamel", Vector3(-1.0, 4.42, F + 0.222), 0.34, CREAM, 22)
		at(Vector3(-1.0, 4.42, F + 0.225), 0.0, func() -> void:      # 圆里头一台相机
			bx("flat", -0.20, 0.20, -0.13, 0.10, 0.0, 0.004, trim)
			bx("flat", -0.09, 0.05, 0.10, 0.16, 0.0, 0.004, trim)
			_disc("flat", Vector3(0, -0.015, 0.006), 0.085, CREAM, 14)
			_disc("flat", Vector3(0, -0.015, 0.008), 0.05, Color("#33292c"), 12))
		for i in 5:      # 立体字
			var ch: String = ["向", "阳", "照", "相", "馆"][i]
			words(ch, Vector3(-3.6 + i * 1.3, 3.36, F + 0.235), 0.0118, Color("#a8342c"), 90.0)
			words(ch, Vector3(-3.57 + i * 1.3, 3.33, F + 0.212), 0.0118, Color("#5a2f2a"), 30.0)
		_inside(-5.0, 3.05, F, 2.0, 2.72, Color("#a5707a"))
		_shopfront(-4.95, -1.85, 0.62, 2.68, F, trim, 2)
		_shopfront(0.25, 3.0, 0.62, 2.68, F, trim, 2)
		for e: Array in [[-5.05, -1.85], [0.24, 3.06]]:
			bx("wood", e[0], e[1], 0.56, 0.63, F - 0.28, F + 0.14)
		bx("stone", -1.6, -0.02, 0.0, 0.10, F - 0.28, F + 0.45)
		# 左边橱窗：一墙样片。最大那张是两个小孩牵着手
		bx("c", -4.95, -1.85, 0.62, 2.70, F - 0.86, F - 0.80, Color("#5d3f4c"))
		_portrait(-3.40, 1.66, 1.02, 1.30, F - 0.79, "pair", Color("#e9d9b8"))
		_portrait(-4.45, 2.05, 0.62, 0.78, F - 0.79, "braids", Color("#d9c0a8"))
		_portrait(-4.45, 1.14, 0.62, 0.72, F - 0.79, "cap", Color("#b9c6c0"))
		_portrait(-2.35, 2.05, 0.62, 0.78, F - 0.79, "couple", Color("#e2c6b6"))
		_portrait(-2.35, 1.14, 0.62, 0.72, F - 0.79, "bob", Color("#c9d2c0"))
		for k in 6:
			_portrait(-4.5 + k * 0.45, 0.80, 0.24, 0.30, F - 0.50, ["bob", "short", "braids", "cap", "short", "bob"][k], [Color("#d8cdb6"), Color("#c3cec8"), Color("#e0c9b2")][k % 3])
		_tube_light(-3.4, 2.60, F - 0.50, 5.6, 1.3, 0.7)
		# 右边：拍照的地方。布景、木头架子的大相机、蒙头布、一把椅子、两盏灯
		bx("c", 0.10, 3.02, 0.03, 2.70, F - 1.98, F - 1.94, Color("#8fc0cc"))
		at(Vector3(1.55, 0, F - 1.935), 0.0, func() -> void:
			var hill := func(x0: float, x1: float, y: float, h: float, col: Color, dz: float) -> void:
				var poly: Array = [Vector2(x0, y)]
				for k in 11:
					poly.append(Vector2(lerpf(x0, x1, k / 10.0), y + h * sin(PI * k / 10.0)))
				poly.append(Vector2(x1, y))
				prism(poly, dz, dz + 0.002, col, Transform3D.IDENTITY, "flat")
			hill.call(-1.4, 0.6, 1.25, 0.55, Color("#7fa99a"), 0.001)
			hill.call(-0.2, 1.4, 1.20, 0.42, Color("#5f9384"), 0.004)
			bx("flat", -1.42, 1.42, 0.60, 1.25, 0.006, 0.008, Color("#a9d2d6"))
			for k in 4:      # 湖边的塔
				bx("flat", 0.56 + k * 0.03, 0.94 - k * 0.03, 1.42 + k * 0.20, 1.58 + k * 0.20, 0.008, 0.010, Color("#d9a06a"))
				bx("flat", 0.48 + k * 0.03, 1.02 - k * 0.03, 1.58 + k * 0.20, 1.62 + k * 0.20, 0.010, 0.012, Color("#8f4a3c"))
			_disc("flat", Vector3(-0.85, 2.25, 0.008), 0.15, Color("#f6e0a8"), 14))
		stool(Vector3(1.9, 0.03, F - 1.45), 0.46, 0.17, Color("#8f3645"))
		at(Vector3(0.85, 0.03, F - 0.72), PI * 0.82, func() -> void:
			for k in 3:
				var a := TAU * k / 3.0
				rod([Vector3(cos(a) * 0.34, 0.0, sin(a) * 0.34), Vector3(0, 1.05, 0)], 0.018, WOOD_L, 5)
			b(-0.17, 0.17, 1.05, 1.40, -0.10, 0.14, Color("#8a5f3e"))
			b(-0.13, 0.13, 1.09, 1.36, 0.14, 0.24, Color("#3a3034"))
			cyl("shiny", Vector3(0, 1.17, 0.24), 0.065, 0.065, 0.12, 10, BRASS)
			r(Vector3(0, 1.24, -0.20), Vector3(0.44, 0.44, 0.26), 0.0, 0.25, 0.0, Color("#b03a44")))
		at(Vector3(2.75, 0.03, F - 0.9), 0.0, func() -> void:
			rod([Vector3(0, 0, 0), Vector3(0, 1.9, 0)], 0.016, IRON, 5)
			lathe(Vector3(-0.05, 1.78, -0.1), [[0.20, 0.0], [0.12, 0.13], [0.04, 0.18]], Color("#c3c7ca"), 12, "shiny"))
		_tube_light(1.6, 2.60, F - 0.9, 5.0, 1.2, 0.55)
		# 门里：柜台、挂钟、红丝绒帘子
		drape(-1.5, -0.05, 0.05, 2.45, F - 1.90, Color("#a8394a"), 9, 1.0, 0.0, 0.05)
		at(Vector3(-1.45, 0, F - 0.16), -1.2, func() -> void:
			bx("enamel", 0.0, 0.72, 0.10, 2.60, -0.02, 0.02, trim)
			bx("glass", 0.10, 0.62, 0.95, 2.45, 0.02, 0.026, Color(0.3, 0.3, 0.1)))
		words("取相片\n请进", Vector3(-2.02, 1.55, F + 0.265), 0.0030, Color("#a8342c"), 20.0)
		halo(Vector3(-1.0, 2.66, F + 0.5), 0.7, Color(1.0, 0.74, 0.42), 0.8)
		bulb(-1.0, 2.62, 2.80, F + 0.42, Color("#8f3645"))
		_hood(4.35, 1.7, 2.62)
		# 门口：给人等着照相的长椅、一盆夹竹桃
		bench_at(Vector3(1.6, 0, F + 0.55), 0.0, 1.7, 0.42, Color("#8f3645"))
		solid(0.75, 2.45, F + 0.35, F + 0.75, 0.45)
		for x: float in [-5.05, 3.3]:
			_oleander(Vector3(x, 0, F + 0.62))
		prop("bicycle", Vector3(4.6, 0, F + 0.45), 0.04)
		solid(3.7, 5.5, F + 0.1, F + 0.75, 1.0))


# ---------------------------------------------------------------- 澡堂、水铺

func _bathhouse() -> void:
	var o := lot_of("澡堂")
	var F: float = o.deep * 0.5
	at(o.at, o.yaw, func() -> void:      # 脸朝西；x 负的那头在北
		house(o.long, o.deep, o.h, {"seed": 53, "key": "oldbrick", "keys": ["lime", "oldbrick", "oldbrick", "lime"], "deep": 1.9, "eave": 0.3, "faces": [
			[["gap", -3.45, 0.0, 1.15, 2.35], ["gap", -0.75, 0.0, 1.15, 2.35], ["gap", 2.05, 0.0, 3.3, 2.5], ["pipe", 5.75]],
			[["patch", -0.6, 1.3, 1.5, 1.1, "redbrick"], ["ivy", 1.2, 1.6, 1.0, 1.3, 70]], [["high", -4.0, 2.0, 0.9, 0.55], ["high", -1.0, 2.0, 0.9, 0.55], ["high", 2.0, 2.0, 0.9, 0.55]], []]})
		# 白瓷砖的墙裙，掉了几块
		for e: Array in [[-5.95, -3.6], [-2.15, -0.9], [0.55, 1.95]]:
			bx("enamel", e[0], e[1], 0.34, 1.32, F, F + 0.03, Color("#dfe7e2"))
			var x := float(e[0]) + 0.24
			while x < float(e[1]):
				bx("flat", x - 0.006, x + 0.006, 0.34, 1.32, F + 0.03, F + 0.033, Color("#b4c2bd"))
				x += 0.24
			for y: float in [0.58, 0.83, 1.07]:
				bx("flat", e[0], e[1], y - 0.006, y + 0.006, F + 0.03, F + 0.033, Color("#b4c2bd"))
			bx("enamel", e[0], e[1], 1.32, 1.40, F, F + 0.04, Color("#3f8573"))
		# 糊着热气的高窗，夜里透黄
		for x: float in [-4.85, -1.28, 1.48]:
			bx("hall_up", x - 0.40, x + 0.40, 1.72, 2.40, F + 0.005, F + 0.02)
			for k in 4:
				var wx := lerpf(x - 0.40, x + 0.40, k / 3.0)
				bx("enamel", wx - 0.022, wx + 0.022, 1.68, 2.44, F + 0.0, F + 0.05, GREEN)
			for y: float in [1.68, 2.05, 2.42]:
				bx("enamel", x - 0.42, x + 0.42, y - 0.022, y + 0.022, F, F + 0.05, GREEN)
		# 两个门：男、女。夏天竹帘，别的时候棉门帘
		for q: Array in [[-2.875, "男", "#33506e"], [-0.175, "女", "#9c3a4a"]]:
			var x := float(q[0])
			bx("cellar", x - 0.56, x + 0.56, 0.0, 2.35, F - 0.60, F - 0.56)
			bx("hall_low", x - 0.56, x + 0.56, 0.05, 2.35, F - 0.56, F - 0.55)
			for s: float in [-1.0, 1.0]:
				bx("enamel", minf(x + s * 0.57, x + s * 0.68), maxf(x + s * 0.57, x + s * 0.68), 0.0, 2.45, F - 0.05, F + 0.07, GREEN)
			bx("enamel", x - 0.68, x + 0.68, 2.34, 2.46, F - 0.05, F + 0.07, GREEN)
			bx("stone", x - 0.75, x + 0.75, 0.0, 0.11, F, F + 0.45)
			_hood(x, 1.7, 2.86, Color("#7d8a86"), 0.8)
			lathe(Vector3(x, 2.50, F + 0.32), [[0.15, 0.0], [0.17, 0.10], [0.15, 0.20], [0.0, 0.22]], Color("#f6ead0"), 12, "lamp")
			bx("enamel", x + 0.78, x + 1.16, 1.86, 2.24, F + 0.0, F + 0.05, Color(str(q[2])))
			words(str(q[1]), Vector3(x + 0.97, 2.05, F + 0.06), 0.0056, Color("#f6f1e2"), 40.0)
			season_only(["summer"], func() -> void:
				for k in 24:
					bx("c", x - 0.54, x + 0.54, 0.40 + k * 0.080, 0.455 + k * 0.080, F - 0.02, F - 0.005, Color("#d8bd78").darkened(0.08 * (k % 3)))
				for s: float in [-0.3, 0.3]:
					bx("flat", x + s - 0.02, x + s + 0.02, 0.34, 2.33, F - 0.005, F + 0.0, Color("#9c4a3e")))
			season_only(["spring", "autumn", "winter"], func() -> void:
				bx("c", x - 0.54, x + 0.54, 0.16, 2.33, F - 0.06, F + 0.01, Color(str(q[2])))
				for k in 4:
					bx("flat", x - 0.54, x + 0.54, 0.55 + k * 0.45, 0.58 + k * 0.45, F + 0.01, F + 0.016, Color(str(q[2])).lightened(0.25)))
			vapor(Vector3(x, 2.1, F + 0.55), 1.3, 1.7, Color(0.97, 0.96, 0.94), 0.95)
			halo(Vector3(x, 2.58, F + 0.34), 0.7, Color(1.0, 0.78, 0.46), 0.85)
		_add_lamp(Vector3(-1.5, 2.3, F + 1.0), Color(1.0, 0.78, 0.48), 7.0, 1.6, 0.1)
		# 大字
		bx("lime", -4.3, 1.1, 2.98, 3.38, F + 0.09, F + 0.10)
		board("清 泉 浴 室", -1.52, 3.62, 3.6, 0.62, F + 0.30, Color("#2f6f8c"), Color("#f6f1e2"), 0.0104, Color("#20485c"))
		for x: float in [-2.9, -0.2]:
			rod([Vector3(x, 3.25, F + 0.05), Vector3(x, 3.5, F + 0.30)], 0.018, IRON, 5)
		at(Vector3(0, 0, F), 0.0, func() -> void: _blade(-5.45, 2.62, "澡\n堂", Color("#a8342c"), Color("#f6e6c0"), 1.05, 0.50))
		# 水铺：大铁皮锅炉、一排龙头、等着灌水的暖壶
		_inside(2.05, 5.35, F, 1.9, 2.52, Color("#7f9a92"))
		_tube_light(3.6, 2.42, F - 0.7, 5.4, 1.3, 0.6)
		cyl("enamel", Vector3(4.45, 0.0, F - 1.15), 0.56, 0.56, 0.34, 16, Color("#8a4f40"))
		cyl("shiny", Vector3(4.45, 0.34, F - 1.15), 0.54, 0.54, 1.50, 18, Color("#aab2b4"))
		lathe(Vector3(4.45, 1.84, F - 1.15), [[0.54, 0.0], [0.30, 0.22], [0.14, 0.27], [0.14, 0.50]], Color("#aab2b4"), 16, "shiny")
		for y: float in [0.62, 1.20, 1.74]:
			cyl("c", Vector3(4.45, y, F - 1.15), 0.553, 0.553, 0.035, 18, Color("#747c80"))
		bx("ember", 4.28, 4.62, 0.08, 0.24, F - 0.60, F - 0.585, Color("#e8662e"))
		bx("c", 2.25, 3.75, 0.30, 0.38, F - 1.30, F - 0.55, Color("#b9b2a2"))
		rod([Vector3(3.95, 1.0, F - 1.0), Vector3(2.3, 1.0, F - 1.0)], 0.035, Color("#9a6a4a"), 7)
		for k in 4:
			var x := 2.45 + k * 0.38
			rod([Vector3(x, 1.0, F - 1.0), Vector3(x, 1.0, F - 0.84), Vector3(x, 0.90, F - 0.82)], 0.018, BRASS, 6)
			thermos(Vector3(x, 0.38, F - 0.82), [Color("#c4574a"), Color("#4f8f80"), Color("#4c7391"), Color("#e0b04a")][k])
		vapor(Vector3(3.2, 1.7, F + 0.25), 2.0, 1.8, Color(0.97, 0.96, 0.94), 0.6)
		board("水 铺", 3.7, 3.02, 1.5, 0.50, F + 0.34, CREAM, Color("#2f6f8c"), 0.0074, Color("#2f6f8c"))
		words("开水 二分一壶", Vector3(3.1, 2.18, F - 1.86), 0.0038, Color("#a8342c"), 24.0)
		bench_at(Vector3(2.75, 0, F + 0.42), 0.0, 1.7, 0.36)
		for k in 7:
			thermos(Vector3(2.08 + k * 0.215, 0.36, F + 0.42), [Color("#c4574a"), Color("#4f8f80"), Color("#d9a441"), Color("#b5607a"), Color("#4c7391"), Color("#dfe3de"), Color("#7fa06a")][k])
		solid(1.85, 3.65, F + 0.2, F + 0.62, 0.8)
		# 煤堆、铁锨、小推车
		at(Vector3(5.0, 0, F + 0.48), 0.0, func() -> void:
			for k in 16:
				ell(Vector3(cos(k * 2.4) * 0.07 * sqrt(k), 0.06 + 0.24 * (1.0 - k / 16.0), sin(k * 2.4) * 0.05 * sqrt(k)), Vector3(0.16, 0.12, 0.14), Color("#2f2c33") if k % 3 else Color("#3f3b44"), 6, 4)
			rod([Vector3(0.28, 0.12, 0.10), Vector3(0.52, 1.20, -0.36)], 0.016, WOOD_L, 5)
			r(Vector3(0.24, 0.08, 0.16), Vector3(0.20, 0.03, 0.26), 0.3, 0.5, 0.0, Color("#6f7478"))
			solid(-0.5, 0.55, -0.35, 0.3, 0.5))
		# 晾着的大毛巾、墙上走的热水管子
		rod([Vector3(-5.9, 1.52, F + 0.10), Vector3(1.9, 1.52, F + 0.10), Vector3(1.9, 2.72, F + 0.10), Vector3(5.6, 2.72, F + 0.10)], 0.045, Color("#9aa09c"), 7)
		for x: float in [-5.0, -1.55, 1.2]:
			cyl("c", Vector3(x, 1.50, F + 0.10), 0.06, 0.06, 0.05, 8, IRON)
		prop("bucket_wood", Vector3(0.85, 0, F + 0.35), 0.0)
		for k in 3:
			_basin(Vector3(1.42, k * 0.05, F + 0.34), 0.22, [Color("#eef1ec"), Color("#cfe2dd"), Color("#f0cdd0")][k])
		solid(0.6, 1.7, F + 0.1, F + 0.6, 0.4)
		# 北头山墙：一个大「浴」字，从老街走过来正对着
		side(o.long, o.deep, 3, func(w: float) -> void:
			bx("lime", -1.15, 1.15, 0.75, 3.05, 0.0, 0.014)
			_disc("flat", Vector3(0, 1.9, 0.016), 1.02, Color("#2f6f8c"), 30)
			_disc("flat", Vector3(0, 1.9, 0.019), 0.92, Color("#f2ead6"), 30)
			words("浴", Vector3(0, 1.9, 0.03), 0.030, Color("#2f6f8c"), 90.0)
			_climb(Vector3(2.2, 1.3, 0.07), 0.6, 1.2, 50))
		# 房顶：通气的小天窗、高高的铁皮烟囱
		for x: float in [-3.6, -0.6]:
			bx("wood", x - 0.45, x + 0.45, 4.15, 4.85, -0.45, 0.45)
			for k in 4:
				bx("flat", x - 0.40, x + 0.40, 4.35 + k * 0.11, 4.39 + k * 0.11, 0.45, 0.46, Color("#3a2f2c"))
			bc("iron", Vector3(x, 4.93, 0), Vector3(1.15, 0.05, 1.15), 0.0, 0.0, Color("#7d8a86"))
			vapor(Vector3(x, 5.0, 0), 1.5, 2.6, Color(0.97, 0.96, 0.94), 0.95)
		at(Vector3(4.45, 3.9, -1.0), 0.0, func() -> void:
			cyl("redbrick", Vector3(0, -0.6, 0), 0.50, 0.42, 1.5, 12)
			cyl("c", Vector3(0, 0.9, 0), 0.26, 0.22, 5.0, 12, Color("#77706c"))
			for y: float in [1.9, 3.4, 4.9]:
				cyl("c", Vector3(0, y, 0), 0.27, 0.27, 0.07, 12, Color("#5a5452"))
			lathe(Vector3(0, 5.98, 0), [[0.34, 0.0], [0.0, 0.22]], Color("#5a5452"), 12)
			for k in 3:
				var a := TAU * k / 3.0
				rod([Vector3(0, 4.9, 0), Vector3(cos(a) * 2.2, 0.3, sin(a) * 1.4)], 0.010, IRON, 3))
		vapor(Vector3(4.45, 10.0, -1.0), 2.0, 3.4, Color(0.95, 0.94, 0.94), 0.85)
		small(func() -> void:      # 门口总是湿的
			for q: Array in [[-2.6, 0.9, 0.9, 0.42], [-0.4, 1.0, 0.7, 0.36], [3.0, 1.0, 1.1, 0.45]]:
				stain(Vector3(q[0], 0, F + float(q[1])), q[2], q[3], Color("#6f6a68"))
			bx("lime", -1.95, -1.15, 0.62, 1.20, F + 0.034, F + 0.040)
			words("毛巾 肥皂\n搓澡 修脚", Vector3(-1.55, 0.91, F + 0.045), 0.0026, Color("#2f6f8c"), 18.0)))


# ---------------------------------------------------------------- 老街南边那道长墙

func _south_wall() -> void:
	var A := [[-25.23, 49.66], [-8.11, 53.27]]
	var B := [[-8.09, 53.3], [7.53, 49.83]]
	by(A[0], A[1], 1.5, [-22, 53], func() -> void:
		_name_plate(0.0, "老 街")
		_climb(Vector3(-0.9, 2.35, 0.08), 0.6, 0.45, 40))
	by(A[0], A[1], 4.0, [-20, 54], func() -> void:
		_yard_door("3 号", GREEN)
		prop("stool", Vector3(1.4, 0, 0.3), 0.2, 0.9))
	by(A[0], A[1], 7.6, [-18, 54], func() -> void: _tap())
	by(A[0], A[1], 9.3, [-16, 54], func() -> void:
		_climb(Vector3(0.0, 2.25, 0.10), 0.9, 0.6, 70)
		_climb(Vector3(0.2, 2.88, -0.02), 1.3, 0.24, 50))
	by(A[0], A[1], 11.2, [-14, 55], func() -> void:
		_say(0.0, "讲究卫生", Color("#3f7463"))
		prop("bicycle", Vector3(0.2, 0, 0.45), 0.03, 0.95)
		solid(-0.8, 1.2, 0.0, 0.7, 1.0))
	by(A[0], A[1], 15.2, [-11, 55.5], func() -> void: _news_board())
	by(B[0], B[1], 2.6, [-5, 55], func() -> void:
		_climb(Vector3(0.0, 2.0, 0.10), 1.5, 0.75, 120)
		_climb(Vector3(0.3, 2.85, -0.02), 1.7, 0.25, 70)
		bench_at(Vector3(0.2, 0, 0.34), 0.0, 1.5)
		solid(-0.6, 1.0, 0.1, 0.55, 0.45))
	by(B[0], B[1], 6.1, [-2, 54], func() -> void:
		_watch_stall()
		_hood(0.0, 2.3, 2.45, Color("#4f7f74"), 0.9))
	by(B[0], B[1], 9.4, [1, 53.5], func() -> void:
		_yard_door("三号楼", PLUM, false)
		_pots(1.7, 1.2))
	by(B[0], B[1], 12.4, [4, 53], func() -> void:
		_say(0.0, "爱护树木", Color("#b3483c"))
		_flower_steps(0.1, 1.5))
	by(B[0], B[1], 15.0, [7, 52.5], func() -> void:
		_climb(Vector3(0.0, 1.8, 0.08), 0.6, 1.0, 70)
		prop("crates", Vector3(-0.2, 0, 0.34), 0.1, 0.9)
		solid(-0.6, 0.3, 0.0, 0.62, 0.8))


## 修表的：一只三面玻璃的小柜子，挂着大大小小的钟
func _watch_stall() -> void:
	bx("enamel", -0.95, 0.95, 0.0, 0.92, 0.30, 0.78, Color("#4f7f74"))
	for k in 3:
		bx("enamel", -0.86 + k * 0.60, -0.34 + k * 0.60, 0.14, 0.80, 0.78, 0.79, Color("#3d665d"))
	bx("wood", -1.0, 1.0, 0.92, 0.97, 0.26, 0.82)
	for e: Array in [[-0.95, -0.91], [0.91, 0.95], [-0.02, 0.02]]:
		bx("enamel", e[0], e[1], 0.97, 1.38, 0.74, 0.78, Color("#4f7f74"))
	bx("enamel", -0.95, 0.95, 1.38, 1.42, 0.40, 0.78, Color("#4f7f74"))
	bx("wood", -1.1, 1.1, 1.10, 2.15, 0.0, 0.05)
	for q: Array in [[-0.80, 1.80, 0.20, "#8a4a34"], [-0.30, 1.88, 0.15, "#3f7463"], [0.14, 1.78, 0.21, "#a8342c"], [0.62, 1.88, 0.16, "#33506e"], [0.90, 1.52, 0.11, "#8a5f3e"], [-0.42, 1.48, 0.12, "#c79a48"]]:
		var rad := float(q[2])
		_disc("enamel", Vector3(q[0], q[1], 0.065), rad, Color(str(q[3])), 16)
		_disc("flat", Vector3(q[0], q[1], 0.070), rad * 0.84, Color("#f6f1e2"), 16)
		var a := float(q[0]) * 5.0
		r(Vector3(float(q[0]) + sin(a) * rad * 0.28, float(q[1]) + cos(a) * rad * 0.28, 0.074), Vector3(0.014, rad * 0.56, 0.004), 0.0, 0.0, -a, Color("#23202a"), "flat")
		r(Vector3(float(q[0]) + sin(a * 2.3) * rad * 0.2, float(q[1]) + cos(a * 2.3) * rad * 0.2, 0.076), Vector3(0.018, rad * 0.4, 0.004), 0.0, 0.0, -a * 2.3, Color("#23202a"), "flat")
	board("修 表", 0.0, 2.62, 1.3, 0.42, 0.06, Color("#33506e"), Color("#f6efdf"), 0.0062, Color("#22364a"))
	bulb(0.55, 1.95, 2.30, 0.55, Color("#4f6b60"))
	_add_lamp(Vector3(0.3, 1.9, 1.0), Color(1.0, 0.78, 0.48), 4.0, 1.1, 0.3)
	stool(Vector3(0.35, 0, 1.36), 0.40, 0.15, Color("#8a5f3e"))
	solid(-1.0, 1.0, 0.0, 0.85, 1.45)


# ---------------------------------------------------------------- 墙后头

## 二层小楼朝老街那面挑出来的竹竿；三号楼后院：从房顶上往下看，也得是个有人过日子的院子
func _shop_back_yard() -> void:
	var o := lot_of("二层小楼（房顶能走）")
	at(o.at, o.yaw, func() -> void:
		side(o.long, o.deep, 2 if absf(float(o.yaw)) < 1.0 else 0, func(w: float) -> void:
			for q: Array in [[-4.4, 3.0, 0], [1.4, 3.2, 2]]:
				var x := float(q[0])
				var run := float(q[1])
				for s: float in [0.0, run]:
					rod([Vector3(x + s, 3.85, 0.0), Vector3(x + s, 3.95, 0.85)], 0.02, IRON, 5)
				var wear: Array = []
				for k in 5:
					wear.append([0.35 + k * 0.57, 0.50, 0.55 + 0.1 * (k % 3), [Color("#e9e2d2"), Color("#d9626f"), Color("#4f8f80"), Color("#9fc3cc"), Color("#e7c96a"), Color("#51617c")][(k + int(q[2])) % 6], (k + int(q[2])) % 4, ["shirt", "towel", "shirt", "pants", "shirt"][k]])
				clothesline(Vector3(x, 3.95, 0.80), Vector3(x + run, 3.95, 0.80), wear, 0.04)
			_climb(Vector3(-6.3, 4.4, 0.08), 0.8, 1.5, 90)))
	at(pt([-3.4, 41.3]), PI, func() -> void: lean_to(-2.0, 2.0, 1.9, 2.1, "oldbrick", 0.4))
	at(pt([3.2, 41.2]), PI, func() -> void: lean_to(-1.6, 1.6, 1.8, 2.0, "redbrick", -1.2, Color("#a8785c")))
	clothesline(pt([-7.2, 47.0], 2.3), pt([2.8, 45.4], 2.3), [[1.2, 1.5, 1.4, Color("#efe8da"), 3, "sheet"], [3.4, 1.5, 1.4, Color("#a9cbd0"), 2, "sheet"], [5.6, 0.6, 0.7, Color("#d9626f"), 0, "shirt"], [6.6, 0.6, 0.8, Color("#51617c"), 0, "pants"]], 0.08)
	for p: Array in [[-7.2, 47.0], [2.8, 45.4]]:
		pole(pt(p), 0.035, 2.4, Color("#8f8a80"), 0.03, 6)


# ---------------------------------------------------------------- 楼东夹道

func _alley_east() -> void:
	var W := [[7.6, 49.75], [7.6, 40.25]]
	by(W[0], W[1], 1.8, [10, 48], func() -> void:
		_climb(Vector3(0.0, 2.0, 0.09), 1.2, 0.8, 90)
		_climb(Vector3(0.2, 2.88, -0.02), 1.3, 0.22, 46))
	by(W[0], W[1], 4.6, [10, 45], func() -> void:
		_yard_door("后院", BLUE, false, true)
		prop("cat_sit", Vector3(1.15, 0, 0.35), 0.4))
	by(W[0], W[1], 7.6, [10, 42], func() -> void:
		_say(0.0, "水火无情", Color("#b3483c"))
		_coal(0.1, 7))
	# 三号楼东山墙根：车棚
	by([7.4, 39.4], [7.4, 28.8], 3.4, [10, 36], func() -> void: _bike_shed(4.6))
	by([7.4, 39.4], [7.4, 28.8], 8.2, [10, 31], func() -> void:
		_flower_steps(0.4, 1.5))
	# 东边墙
	var E := [[12.4, 36.5], [12.4, 25.75]]
	by(E[0], E[1], 1.8, [10, 35], func() -> void:
		_climb(Vector3(0.0, 1.9, 0.09), 1.1, 0.8, 90)
		prop("hand_truck", Vector3(-0.3, 0, 0.45), 0.5)
		solid(-0.7, 0.3, 0.0, 0.75, 1.0))
	by(E[0], E[1], 4.6, [10, 32], func() -> void:
		_yard_door("7 号", PLUM)
		prop("chair_plastic", Vector3(1.45, 0, 0.38), -0.3, 0.9))
	by(E[0], E[1], 8.1, [10, 28], func() -> void:
		_kitchen(0.0, GREEN)
		_climb(Vector3(-1.9, 2.3, 0.08), 0.8, 0.5, 50))
	_across([7.75, 41.2], [12.45, 41.4], 3.9, [[1.0, 1.1, 0.9, Color("#f4f1e8"), 1, "sheet"], [2.3, 1.1, 0.9, Color("#cfe2dd"), 3, "sheet"], [3.5, 0.9, 0.85, Color("#f4f1e8"), 1, "sheet"]])
	_across([7.6, 30.6], [12.3, 30.2], 3.9, [[1.1, 0.62, 0.62, Color("#e3b65a"), 0, "shirt"], [2.0, 0.62, 0.72, Color("#5d86a0"), 0, "pants"], [2.9, 0.62, 0.62, Color("#d9a0a4"), 0, "shirt"]])


# ---------------------------------------------------------------- 两头的收口

func _closing() -> void:
	# 东口北边那堵墙：手画的汽水广告，走到老街头上正对着
	by([5.75, 55.66], [12.83, 54.09], 2.3, [9, 52], func() -> void:
		bx("flat", -2.1, 2.1, 0.62, 2.48, 0.0, 0.012, Color("#dfa24a"))
		bx("flat", -2.02, 2.02, 0.70, 2.40, 0.012, 0.015, Color("#f0dcae"))
		_disc("flat", Vector3(1.15, 1.55, 0.018), 0.72, Color("#d9573f"), 26)
		for k in 14:
			var a := TAU * k / 14.0
			r(Vector3(1.15 + cos(a) * 0.86, 1.55 + sin(a) * 0.86 * 0.92, 0.018), Vector3(0.16, 0.05, 0.003), 0.0, 0.0, a, Color("#d9573f"), "flat")
		prism([Vector2(0.98, 0.95), Vector2(1.32, 0.95), Vector2(1.34, 1.62), Vector2(1.23, 1.86), Vector2(1.22, 2.10), Vector2(1.08, 2.10), Vector2(1.07, 1.86), Vector2(0.96, 1.62)], 0.022, 0.026, Color("#e88a34"), Transform3D.IDENTITY, "flat")
		bx("flat", 0.98, 1.32, 1.18, 1.50, 0.026, 0.029, Color("#f6f1e2"))
		bx("flat", 1.06, 1.24, 2.10, 2.16, 0.022, 0.028, Color("#3f7463"))
		words("河畔汽水", Vector3(-0.85, 1.82, 0.022), 0.0086, Color("#a8342c"), 70.0)
		words("清凉解渴", Vector3(-0.85, 1.20, 0.022), 0.0062, Color("#3f7463"), 50.0)
		prop("trash_bins", Vector3(-1.2, 0, 0.45), 0.0, 0.9)
		solid(-1.8, -0.6, 0.1, 0.8, 1.0))
	_shut([12.6, 49.6], [12.6, 54.6], 2.4, [10, 52], func() -> void:
		_climb(Vector3(0.0, 2.2, 0.08), 1.6, 0.6, 110)
		_climb(Vector3(0.2, 2.9, -0.02), 1.7, 0.22, 56)
		_pots(-0.5, 1.7))
	# 从学校街进来的头一眼：一道铁拱写着街名，右手一墙向日葵
	at(pt([11.5, 52.25]), atan2(-1.0, 0.16) + PI, func() -> void: _lane_arch("河畔老街", 4.5, Color("#2f6f62"), 3.0))
	by([10.08, 54.69], [22.88, 56.66], 3.6, [14, 52], func() -> void: _painted(1))
	by([10.08, 54.69], [22.88, 56.66], 7.6, [18, 53], func() -> void:
		_climb(Vector3(0.0, 2.2, 0.08), 1.3, 0.6, 90)
		_climb(Vector3(0.1, 2.9, -0.02), 1.5, 0.22, 50))
	# 西口、拐弯当中
	_shut([-29.8, 49.8], [-29.8, 54.6], 2.6, [-27, 52], func() -> void:
		_say(0.0, "文明街道", Color("#b3483c"))
		_climb(Vector3(-1.9, 2.3, 0.08), 0.7, 0.5, 40))
	by([-9.2, 58.46], [-6.51, 59.02], 1.35, [-8, 56], func() -> void:
		_climb(Vector3(0.3, 2.3, 0.16), 1.0, 0.5, 60)
		prop("planter_long", Vector3(0.0, 0, 0.55), 0.0, 0.8)
		solid(-0.8, 0.8, 0.25, 0.85, 0.5))


func _old_road() -> void:
	var on := func(p: Array, yaw_deg: float, f_: Callable) -> void: at(pt(p), deg_to_rad(yaw_deg), f_)
	# 当中挖开过又补上的一长条，几块方补丁
	for q: Array in [[[-22.0, 52.7], 12.0, 7.0, 0.8], [[-12.2, 54.4], 12.0, 1.9, 2.3], [[-1.0, 54.9], -12.5, 5.0, 0.8], [[5.6, 53.5], -12.5, 1.6, 1.8]]:
		on.call(q[0], q[1], func() -> void:
			bx("flat", -float(q[2]) * 0.5 - 0.05, float(q[2]) * 0.5 + 0.05, 0.0, 0.012, -float(q[3]) * 0.5 - 0.05, float(q[3]) * 0.5 + 0.05, Color("#4a464e"))
			bx("tarmac", -float(q[2]) * 0.5, float(q[2]) * 0.5, 0.0, 0.016, -float(q[3]) * 0.5, float(q[3]) * 0.5, Color(0.86, 0.85, 0.88)))
	for q: Array in [[-16.8, 54.9], [3.0, 52.6], [9.6, 46.6], [10.6, 33.8]]:
		on.call(q, 0.0, func() -> void:
			cyl("c", Vector3.ZERO, 0.38, 0.38, 0.016, 20, Color("#8d8890"))
			cyl("c", Vector3(0, 0.004, 0), 0.32, 0.32, 0.016, 20, Color("#57535a"))
			for i in range(-2, 3):
				var hf := 0.26 - absi(i) * 0.036
				bx("flat", -hf, hf, 0.02, 0.026, i * 0.095 - 0.012, i * 0.095 + 0.012, Color("#8a858c")))
	for e: Array in [[[-27.0, 52.0], [-8.0, 56.0]], [[-8.0, 56.0], [10.0, 52.0]]]:      # 两溜路沿石
		var a := pt(e[0])
		var c := pt(e[1])
		at(a, atan2(-(c - a).z, (c - a).x), func() -> void:
			var run := a.distance_to(c)
			for s: float in [-2.46, 2.40]:
				var x := 1.0
				while x < run - 1.2:
					bx("stone", x, x + 0.92, 0.0, 0.022, s - 0.10, s + 0.10)
					x += 0.98)
	small(func() -> void:
		at(pt([-3.6, 55.6]), deg_to_rad(-12.0), func() -> void:      # 小孩拿粉笔画的一列火车
			for k in 4:
				var x := k * 0.72
				for e: Array in [[x, x + 0.58, -0.02, 0.0], [x, x + 0.58, 0.36, 0.38], [x, x + 0.02, 0.0, 0.38], [x + 0.56, x + 0.58, 0.0, 0.38]]:
					bx("chalk", e[0], e[1], 0.010, 0.013, e[2], e[3], [Color("#f2ecdc"), Color("#f0c85a"), Color("#e88f9a"), Color("#9fc9d6")][k])
				for s: float in [0.14, 0.44]:
					stain(Vector3(x + s, 0, 0.48), 0.07, 0.07, Color("#f2ecdc"), 0.011))
		for k in 30:
			var c: Array = [[-8.0, 57.0], [-5.0, 53.9], [9.4, 52.6]][k % 3]
			stain(pt(c) + Vector3(_deco.randf_range(-2.4, 2.4), 0.004, _deco.randf_range(-0.9, 1.1)), 0.055, 0.035, [Color("#a8a050"), Color("#c99a48")][k % 2])
		for q: Array in [[-25.0, 53.4], [0.8, 55.4], [9.0, 38.0], [11.0, 28.4]]:
			stain(pt(q), 0.7, 0.4, Color("#66616b")))


func _old_poles() -> void:
	var spots := [[-25.9, 50.0], [-11.6, 53.0], [5.0, 50.9], [7.95, 40.0], [12.1, 26.6]]
	var toward := [[-25.4, 52.3], [-12.1, 55.1], [5.6, 53.0], [10.0, 40.0], [10.0, 26.6]]
	for i in 5:
		var p := pt(spots[i])
		var d := pt(toward[i]) - p
		pylon(p, 7.2, atan2(-d.z, d.x))
		solid(p.x - 0.15, p.x + 0.15, p.z - 0.15, p.z + 0.15, 7.0)
		street_light(p, atan2(d.x, d.z), 4.8)
	for i in 4:
		wires(pt(spots[i], 6.74), pt(spots[i + 1], 6.74), 4, 0.5)
	for q: Array in [[0, [-22.0, 55.9], 3.6], [1, [-13.0, 57.9], 3.6], [1, [-12.0, 49.0], 5.6], [2, [1.0, 56.9], 4.0], [3, [12.6, 42.0], 3.6], [3, [7.4, 37.0], 6.4], [4, [13.9, 25.4], 3.3]]:
		for k in 2:
			drop_wire(pt(spots[q[0]], 6.1 - k * 0.12), pt(q[1], float(q[2]) - k * 0.15), 0.3 + 0.1 * k)
