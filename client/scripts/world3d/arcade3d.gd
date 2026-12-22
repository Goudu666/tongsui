extends "res://scripts/world3d/place3d.gd"
## 游戏厅（content/maps/arcade.yaml，宽 30 米）：白天也拉着帘子，一屋子都是屏幕的光。
##   0..7.6 门口（霓虹招牌、塑料门帘、歪着一排自行车、告示）、7.6..19.6 街机厅（五台框体、抓娃娃机、跳舞机、换币的柜台）、
##   19.6..30 网吧（一排大脑袋显示器、红沙发椅、墙上一张世界地图似的联机图）。
## 屏幕是活的：_shots 里一屏两三个小方块，按各自的节拍换位置（_beat）。没钱的站后头看，也看得一清二楚。

const W := 30.0
const ZF := 1.0
const IN_L := 7.6
const NET := 19.6
const ZB := -4.6
const CEIL := 4.6
const DARK := Color("#544a74")
const DARK2 := Color("#3c5074")
const CREAM := Color("#efe3c8")
const TEAL := Color("#2f9c8b")
const PINK := Color("#d84f72")
const YEL := Color("#e6b84a")
const BLACK := Color("#24232b")

var _sprites: Array = []   ## [Node3D, 原位, 哪种走法, 相位]
var _pads: Array = []      ## 跳舞机的四块踏板：轮着亮
var _claw: Node3D
var _at := 0.0


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 1994
	look = p_look
	_base_mats()
	extra_mats["scr"] = extra_mats["glow"]     # 屏幕的底：幽幽的蓝
	extra_glow["scr"] = [0.55, "#2f5fae"]
	extra_mats["scr_g"] = extra_mats["glow"]   # 屏幕里的地、草、砖
	extra_glow["scr_g"] = [0.8, "#4fbf74"]
	open_dry.append(_dry_lo.size())
	_dry(Vector3(IN_L, -0.05, ZB - 0.4), Vector3(W, CEIL, ZF + 0.2))
	_begin()
	_front()
	part("front")
	_begin()
	_shell()
	part("shell")
	_begin()
	_cabinets()
	_claw_box()
	_dance()
	_counter()
	part("hall")
	_begin()
	_net()
	part("net")
	_begin()
	_people()
	part("people", false)
	_screens()
	_begin()
	_far()
	part("far", false)
	_lights()
	set_look(look)
	set_season(season)


func _hull_ok(key: String, z_front: float, size: Vector3) -> bool:
	return key not in ["scr", "scr_g"] and super._hull_ok(key, z_front, size)


# ---------------------------------------------------------------- 门口

func _front() -> void:
	bx("pavers", -6.0, IN_L, -0.06, 0.0, -9.0, ZF)
	bx("brick_grey", -6.0, W + 0.35, -1.3, -0.06, -2.0, ZF - 0.02)
	var z := -2.9
	wall("brick", 0.6, IN_L + 0.2, 0.0, 6.6, z, 0.4, [Rect2(4.3, 0.0, 1.9, 2.75)])
	b(0.5, IN_L + 0.3, 6.6, 6.8, z - 0.4, z + 0.12, CREAM)
	for i in 3:
		var x := 1.4 + i * 2.1
		bx("glass", x, x + 1.1, 4.75, 6.0, z - 0.05, z - 0.02, Color(_rng.randf(), 0.5, 0.4))
		b(x - 0.08, x + 1.18, 4.63, 4.75, z, z + 0.14, CREAM)
	# 招牌：黑底，两圈霓虹
	b(1.1, 7.2, 3.1, 4.35, z, z + 0.22, BLACK)
	for e in [[0.0, "neon_b", Color("#ff9ab8")], [0.09, "neon_a", Color("#9df0dc")]]:
		var k: float = e[0]
		neon([Vector3(1.2 + k, 3.2 + k, z + 0.26), Vector3(7.1 - k, 3.2 + k, z + 0.26), Vector3(7.1 - k, 4.25 - k, z + 0.26), Vector3(1.2 + k, 4.25 - k, z + 0.26), Vector3(1.2 + k, 3.2 + k, z + 0.26)], str(e[1]), e[2], 0.022)
	_labels["sign"] = _label("电 子 游 戏 厅", Vector3(4.15, 3.73, z + 0.27), 0.0118, Color("#ffd98a"))
	# 门口：水泥台阶、一条一条的塑料门帘，里头透出颜色来
	b(4.1, 6.4, 0.0, 0.1, z, z + 0.6, Color("#a9a396"))
	bx("scr", 4.3, 6.2, 0.1, 2.75, z - 0.5, z - 0.48, Color("#4a3a78"))
	for i in 13:
		nested(func() -> void:
			b(-0.055, 0.055, -2.55, 0.0, -0.006, 0.006, [Color("#8fc7bd"), Color("#d98a9c"), Color("#d8c27a")][i % 3])
			hang(Vector3(4.42 + i * 0.138, 2.72, z - 0.1 + 0.02 * (i % 2)), i * 0.7, 0.035))
	# 告示、海报
	f(3.05, 3.95, 1.25, 2.35, z + 0.012, CREAM)
	_label("上课时间\n学生免进", Vector3(3.5, 1.86, z + 0.03), 0.0052, Color("#a5342f"))
	f(1.2, 2.5, 0.95, 2.6, z + 0.012, Color("#31548a"))
	prism([Vector2(1.2, 0.95), Vector2(2.5, 0.95), Vector2(2.5, 1.9)], z + 0.012, z + 0.02, PINK, Transform3D.IDENTITY, "flat")
	ell(Vector3(1.75, 1.95, z + 0.02), Vector3(0.36, 0.36, 0.01), YEL, 18, 8, "flat")
	_label("新 到\n街 机", Vector3(1.85, 1.75, z + 0.05), 0.0085, Color("#fff6e0"))
	# 自行车歪成一排，书包挂在把上
	for i in 3:
		_bike(Vector3(1.5 + i * 0.75, 0.0, -1.75 - 0.1 * i), 0.5 + 0.12 * i, false, "iron")
	b(6.75, 7.3, 0.0, 0.42, -2.6, -2.2, Color("#4d7a68"))
	for i in 4:
		ell(Vector3(6.85 + i * 0.12, 0.45, -2.4), Vector3(0.05, 0.05, 0.05), [PINK, TEAL, YEL, CREAM][i], 6, 5)


# ---------------------------------------------------------------- 屋里

func _shell() -> void:
	b(IN_L, W, -0.06, 0.0, ZB, ZF, Color("#5a5366"))
	for i in 38:   # 格子地胶
		for j in 9:
			if (i + j) % 2 == 0:
				bx("flat", IN_L + 0.1 + i * 0.59, IN_L + 0.69 + i * 0.59, 0.0, 0.004, ZB + j * 0.62, ZB + 0.62 + j * 0.62, Color("#6d6478") if IN_L + i * 0.59 < NET else Color("#58667a"))
	b(IN_L, NET, 0.0, CEIL, ZB - 0.3, ZB, DARK)
	b(NET, W, 0.0, CEIL, ZB - 0.3, ZB, DARK2)
	bx(ns("c"), IN_L, IN_L + 0.22, 2.9, CEIL + 0.3, ZB, ZF, DARK.darkened(0.15))
	bx(ns("c"), IN_L, IN_L + 0.22, 0.0, CEIL, ZB, -1.7, DARK.darkened(0.1))
	bx(ns("c"), W, W + 0.35, -0.3, CEIL + 0.4, ZB - 0.3, ZF, DARK2)
	bx(ns("c"), IN_L, W + 0.35, CEIL, CEIL + 0.3, ZB, ZF, BLACK)
	# 当中半截墙，上头一块牌子
	bx(ns("c"), NET - 0.1, NET + 0.1, 0.0, CEIL, ZB, -2.3, DARK)
	bx(ns("c"), NET - 0.1, NET + 0.1, 3.3, CEIL, -2.3, ZF, DARK)
	# 墙上两道漆：青、梅，从头拉到尾
	f(IN_L + 0.2, NET - 0.1, 2.75, 2.87, ZB + 0.01, TEAL)
	f(IN_L + 0.2, NET - 0.1, 2.55, 2.67, ZB + 0.01, PINK)
	# 吊扇、管灯、天花板的管子
	rod([Vector3(IN_L, 4.35, -3.6), Vector3(W, 4.35, -3.6)], 0.07, Color("#6b6876"), 8)
	for x in [10.4, 14.4, 23.0, 27.2]:
		rod([Vector3(x, CEIL, -2.2), Vector3(x, 3.95, -2.2)], 0.03, IRON, 6)
		var n := Node3D.new()
		n.position = Vector3(x, 3.93, -2.2)
		add_child(n)
		nested(func() -> void:
			for k in 3:
				var a := TAU * k / 3.0
				bc("c", Vector3(cos(a) * 0.42, 0, sin(a) * 0.42), Vector3(0.72, 0.02, 0.15), -a, 0.0, Color("#b9b4a6"))
			lathe(Vector3(0, -0.05, 0), [[0.0, 0.0], [0.11, 0.03], [0.11, 0.1], [0.0, 0.12]], Color("#8d897c"), 10)
			_commit(n, false))
		_spins.append([n, Vector3.UP, 2.4])


const CABS := [[8.95, "#b23a4c"], [10.2, "#2f7f8c"], [11.45, "#c98a34"], [12.7, "#5a4a94"], [13.95, "#3f7f56"]]

func _cabinets() -> void:
	for e in CABS:
		_cab(float(e[0]), Color(str(e[1])))
	# 框体前头的圆凳
	for e in CABS:
		for s in ([-0.0] if float(e[0]) != 11.45 else [-0.27, 0.27]):
			stool(Vector3(float(e[0]) + s, 0.0, -3.18), 0.5, 0.17, PINK if int(float(e[0]) * 4.0) % 2 else TEAL)


## 一台框体：侧面是一整块板，斜着的屏、伸出来的台面、顶上一块灯箱
func _cab(x: float, col: Color) -> void:
	var prof := [Vector2(0.0, 0.0), Vector2(0.72, 0.0), Vector2(0.72, 0.86), Vector2(0.95, 0.92), Vector2(0.95, 1.02), Vector2(0.6, 1.1), Vector2(0.44, 1.9), Vector2(0.62, 2.02), Vector2(0.62, 2.36), Vector2(0.0, 2.36)]
	for s in [-0.52, 0.46]:
		prism(prof, 0.0, 0.06, col, Transform3D(Basis(Vector3.UP, -PI * 0.5), Vector3(x + s + 0.06, 0.0, ZB + 0.12)))
	var z := ZB + 0.12
	b(x - 0.46, x + 0.46, 0.0, 0.86, z, z + 0.68, col.darkened(0.25))
	b(x - 0.46, x + 0.46, 0.86, 1.02, z, z + 0.93, BLACK)
	b(x - 0.46, x + 0.46, 1.02, 2.0, z, z + 0.42, BLACK)
	b(x - 0.46, x + 0.46, 2.02, 2.34, z, z + 0.58, BLACK)
	bx("ember" if int(x) % 2 else "neon_a", x - 0.42, x + 0.42, 2.06, 2.3, z + 0.58, z + 0.6, YEL if int(x) % 2 else Color("#9df0dc"))
	f(x - 0.14, x + 0.14, 0.3, 0.62, z + 0.685, BLACK)
	for k in 2:
		b(x - 0.08 + k * 0.1, x - 0.04 + k * 0.1, 0.44, 0.54, z + 0.685, z + 0.7, YEL)
	# 摇杆和按钮，两人份
	for s in [-0.27, 0.13]:
		rod([Vector3(x + s, 1.02, z + 0.8), Vector3(x + s, 1.13, z + 0.81)], 0.012, TIN, 5)
		ell(Vector3(x + s, 1.15, z + 0.81), Vector3.ONE * 0.036, PINK if s < 0.0 else TEAL, 8, 6)
		for k in 3:
			ell(Vector3(x + s + 0.09 + k * 0.055, 1.03, z + 0.82), Vector3(0.02, 0.014, 0.02), [YEL, PINK, CREAM][k], 7, 4)


func _claw_box() -> void:
	var x := 15.75
	var z := -3.6
	b(x - 0.72, x + 0.72, 0.0, 0.95, z - 0.65, z + 0.65, PINK)
	b(x - 0.76, x + 0.76, 0.95, 1.05, z - 0.69, z + 0.69, CREAM)
	b(x - 0.76, x + 0.76, 2.4, 2.8, z - 0.69, z + 0.69, PINK)
	for e in [[-0.72, -0.65], [0.66, -0.65], [-0.72, 0.6], [0.66, 0.6]]:
		b(x + e[0], x + e[0] + 0.06, 1.05, 2.4, z + e[1], z + e[1] + 0.06, CREAM)
	b(x - 0.7, x + 0.7, 1.05, 2.4, z - 0.65, z - 0.62, Color("#7f5aa0"))
	bx("glow", x - 0.6, x + 0.6, 2.36, 2.4, z - 0.4, z + 0.4, Color("#fff0c4"))
	_label("抓 娃 娃", Vector3(x, 2.6, z + 0.71), 0.0082, Color("#fff6e0"))
	b(x + 0.24, x + 0.6, 0.2, 0.62, z + 0.65, z + 0.67, BLACK)
	b(x - 0.6, x + 0.1, 0.72, 0.9, z + 0.65, z + 0.86, BLACK)
	ell(Vector3(x - 0.4, 0.99, z + 0.78), Vector3.ONE * 0.045, YEL, 8, 6)
	# 一堆娃娃：熊、兔子、小鸡，挤着
	var cols := [Color("#d9a06a"), Color("#f2d9dc"), YEL, Color("#8fb8d8"), Color("#e88fa4"), CREAM]
	for i in 15:
		var p := Vector3(x - 0.52 + (i % 5) * 0.26, 1.16 + 0.17 * int(i / 10.0), z - 0.3 + 0.32 * (int(i / 5.0) % 3) * (1.0 if i < 10 else 0.4))
		var c: Color = cols[(i * 5) % 6]
		ell(p, Vector3(0.12, 0.12, 0.1), c, 9, 6)
		ell(p + Vector3(0, 0.15, 0.03), Vector3(0.09, 0.085, 0.08), c, 9, 6)
		for s in [-1.0, 1.0]:
			ell(p + Vector3(s * 0.065, 0.225 + 0.03 * (i % 2), 0.02), Vector3(0.028, 0.03 + 0.045 * (i % 2), 0.02), c.darkened(0.08), 6, 5)
			ell(p + Vector3(s * 0.034, 0.165, 0.108), Vector3(0.011, 0.013, 0.006), BLACK, 5, 4, "flat")
	_claw = Node3D.new()
	_claw.position = Vector3(x, 2.36, z + 0.1)
	add_child(_claw)
	nested(func() -> void:
		rod([Vector3.ZERO, Vector3(0, -0.42, 0)], 0.012, TIN, 5)
		ell(Vector3(0, -0.44, 0), Vector3(0.06, 0.05, 0.06), TIN, 8, 6)
		for k in 3:
			var a := TAU * k / 3.0
			rod([Vector3(0, -0.45, 0), Vector3(cos(a) * 0.12, -0.54, sin(a) * 0.12), Vector3(cos(a) * 0.05, -0.68, sin(a) * 0.05)], 0.014, TIN, 5)
		_commit(_claw, false))


## 跳舞机：一块台子四个箭头，后头一扇大屏、两根灯柱
func _dance() -> void:
	var x := 17.75
	b(x - 0.85, x + 0.85, 0.0, 0.05, -3.3, -1.9, Color("#4a4760"))
	b(x - 0.88, x + 0.88, 0.03, 0.06, -3.33, -1.87, TIN.darkened(0.2))
	b(x - 0.72, x + 0.72, 0.0, 2.7, ZB + 0.1, -3.75, BLACK)
	b(x - 0.8, x + 0.8, 2.7, 3.05, ZB + 0.1, -3.65, PINK)
	_label("跳 舞 机", Vector3(x, 2.875, -3.63), 0.0082, Color("#fff6e0"))
	for s in [-0.86, 0.86]:
		pole(Vector3(x + s, 0.0, -3.7), 0.05, 2.6, TIN, 0.05, 8)
		for k in 4:
			ell(Vector3(x + s, 0.7 + k * 0.5, -3.66), Vector3(0.075, 0.075, 0.04), PINK if k % 2 else TEAL, 10, 6, "neon_b" if k % 2 else "neon_a")
	rod([Vector3(x - 0.7, 0.18, -3.2), Vector3(x - 0.7, 1.1, -3.25), Vector3(x + 0.7, 1.1, -3.25), Vector3(x + 0.7, 0.18, -3.2)], 0.03, TIN, 7)
	for e in [[-0.5, -2.6], [0.5, -2.6], [0.0, -3.02], [0.0, -2.18]]:
		f3(x + e[0] - 0.2, x + e[0] + 0.2, e[1] - 0.18, e[1] + 0.18, Color("#6d6a86"), 0.062)
		var n := Node3D.new()
		n.position = Vector3(x + e[0], 0.068, e[1])
		add_child(n)
		nested(func() -> void:
			bx("neon_b" if absf(e[0]) > 0.1 else "neon_a", -0.17, 0.17, 0.0, 0.006, -0.15, 0.15, PINK if absf(e[0]) > 0.1 else TEAL)
			_commit(n, false))
		_pads.append(n)


func f3(x0: float, x1: float, z0: float, z1: float, col: Color, y: float) -> void:
	bx("flat", x0, x1, y, y + 0.004, z0, z1, col)


## 换币的柜台：一摞一摞的币、汽水、一台小风扇
func _counter() -> void:
	var x := 20.6
	b(x - 0.7, x + 0.75, 0.0, 1.0, -3.4, -2.75, Color("#6b4a5a"))
	b(x - 0.76, x + 0.81, 1.0, 1.07, -3.46, -2.68, CREAM)
	f(x - 0.55, x + 0.6, 0.28, 0.8, -2.748, BLACK)
	_labels["coin"] = _label("一块 四个币", Vector3(x + 0.02, 0.54, -2.73), 0.0054, YEL)
	for i in 5:
		cyl("c", Vector3(x - 0.5 + i * 0.1, 1.07, -2.95), 0.036, 0.036, 0.05 + 0.03 * ((i * 3) % 4), 9, YEL)
	for i in 4:
		lathe(Vector3(x + 0.2 + i * 0.13, 1.07, -3.05), [[0.045, 0.0], [0.05, 0.17], [0.02, 0.26], [0.022, 0.3]], [Color("#e8762c"), Color("#3f8a5c")][i % 2], 8)
	b(x - 0.7, x + 0.7, 1.75, 1.8, ZB, ZB + 0.3, WOOD)
	for i in 8:
		b(x - 0.62 + i * 0.16, x - 0.5 + i * 0.16, 1.8, 2.02, ZB + 0.04, ZB + 0.22, [PINK, YEL, TEAL, CREAM][i % 4])


# ---------------------------------------------------------------- 网吧

const SEATS := [22.35, 23.65, 24.95, 26.25, 27.55, 28.85]

func _net() -> void:
	# 一条长桌靠墙，隔板一格一格，显示器个个大脑袋
	b(21.75, 29.5, 0.78, 0.84, ZB + 0.02, -3.42, Color("#a98a64"))
	for i in 7:
		b(21.72 + i * 1.29, 21.76 + i * 1.29, 0.0, 1.5, ZB + 0.02, -3.6, Color("#6d7f92"))
	for x in SEATS:
		b(x - 0.33, x + 0.33, 0.92, 1.46, -4.3, -3.98, Color("#cfc8b6"))
		b(x - 0.22, x + 0.22, 0.98, 1.4, -4.52, -4.3, Color("#b9b2a0"))
		b(x - 0.14, x + 0.14, 0.84, 0.92, -4.3, -4.05, Color("#b9b2a0"))
		b(x - 0.27, x + 0.27, 0.98, 1.41, -3.985, -3.975, BLACK)
		b(x - 0.27, x + 0.2, 0.84, 0.87, -3.84, -3.66, Color("#d8d2c2"))
		ell(Vector3(x + 0.33, 0.86, -3.74), Vector3(0.04, 0.022, 0.06), Color("#d8d2c2"), 8, 5)
		b(x + 0.36, x + 0.54, 0.0, 0.52, -4.35, -3.8, Color("#cfc8b6"))
		# 红沙发椅，背不高
		b(x - 0.3, x + 0.3, 0.2, 0.46, -3.35, -2.8, Color("#a83a3e"))
		b(x - 0.3, x + 0.3, 0.46, 0.92, -2.88, -2.76, Color("#b5454a"))
		for s in [-0.34, 0.26]:
			b(x + s, x + s + 0.08, 0.2, 0.64, -3.35, -2.8, Color("#8f2f36"))
		legs(x - 0.28, x + 0.28, -3.3, -2.82, 0.2, 0.025, IRON)
	# 墙上：一条线连着一串点，谁都在线上
	b(22.4, 28.6, 2.0, 3.6, ZB, ZB + 0.05, Color("#1f2a40"))
	var pts := []
	for i in 13:
		pts.append(Vector3(22.8 + i * 0.45, 2.45 + 0.75 * absf(sin(i * 1.9)), ZB + 0.08))
	for i in 12:
		neon([pts[i], pts[i + 1]], "neon_a", Color("#7fe0cc"), 0.01)
	for i in 13:
		ell(pts[i], Vector3.ONE * (0.045 + 0.02 * (i % 3)), YEL if i % 4 == 0 else Color("#ff9ab8"), 8, 6, "glow" if i % 4 == 0 else "neon_b")
	_labels["net"] = _label("上 网 两 块 一 小 时", Vector3(25.5, 3.83, ZB + 0.03), 0.0066, Color("#ffd98a"))
	# 泡面、烟灰缸、可乐罐
	for e in [[22.7, "#d9503f"], [25.3, "#3f7fb0"], [27.9, "#d9503f"]]:
		lathe(Vector3(e[0], 0.84, -3.72), [[0.06, 0.0], [0.085, 0.13], [0.09, 0.14], [0.0, 0.135]], Color(str(e[1])), 10)


func _people() -> void:
	# 打游戏的、上网的：都是后脑勺
	for e in [[8.95, -3.18, 0.5, "#54705f"], [13.95, -3.18, 0.5, "#8a5f7a"], [26.25, -3.1, 0.46, "#5f7484"], [27.55, -3.1, 0.46, "#b59d78"]]:
		_back(Vector3(e[0], e[2], e[1]), Color(str(e[3])))
	# 站在后头看的
	bystander(Vector3(8.35, 0.0, -1.95), 1.5, Color("#c8a24e"), Color("#45536a"))
	bystander(Vector3(14.6, 0.0, -1.9), 1.75, Color("#5f7484"), Color("#3a3f4c"))


## 坐着的人的后背
func _back(at: Vector3, top: Color) -> void:
	lathe(at, [[0.18, 0.0], [0.19, 0.25], [0.23, 0.5], [0.13, 0.62], [0.05, 0.66]], top, 10)
	for s in [-1.0, 1.0]:
		rod([at + Vector3(s * 0.21, 0.52, 0), at + Vector3(s * 0.27, 0.32, -0.2), at + Vector3(s * 0.14, 0.4, -0.45)], 0.055, top.darkened(0.08), 6)
		rod([at + Vector3(s * 0.09, 0.06, 0), at + Vector3(s * 0.11, 0.06, -0.4), at + Vector3(s * 0.11, 0.02 - at.y, -0.42)], 0.08, Color("#3a3f4c"), 6)
	ell(at + Vector3(0, 0.8, 0), Vector3(0.11, 0.13, 0.11), Color("#e0b496"), 10, 7)
	ell(at + Vector3(0, 0.84, 0.03), Vector3(0.128, 0.135, 0.125), Color("#2c2629"), 10, 7)


# ---------------------------------------------------------------- 屏幕

func _screens() -> void:
	var i := 0
	for e in CABS:
		_screen(Transform3D(Basis(Vector3.RIGHT, -0.2), Vector3(float(e[0]), 1.52, ZB + 0.66)), 0.78, 0.68, i)
		i += 1
	_screen(Transform3D(Basis.IDENTITY, Vector3(17.75, 1.95, -3.73)), 1.2, 1.05, 5)
	for x in SEATS:
		_screen(Transform3D(Basis.IDENTITY, Vector3(float(x), 1.195, -3.965)), 0.5, 0.39, 6 + (i % 3))
		i += 1


## 一块屏：kind 0 打飞机、1 对打、2 落方块、3 闯关、4 赛车、5 箭头、6.. 聊天框和小地图
func _screen(xf: Transform3D, w: float, h: float, kind: int) -> void:
	var root := Node3D.new()
	root.transform = xf
	add_child(root)
	_begin()
	bx("scr", -w * 0.5, w * 0.5, -h * 0.5, h * 0.5, -0.01, 0.0, [Color("#1f2f5c"), Color("#5a3a6c"), Color("#22304c"), Color("#4a86c8"), Color("#3a5a78"), Color("#3a2a5c")][kind] if kind < 6 else Color("#3f6ea8"))
	match kind:
		0:
			for k in 9:
				_px(-w * 0.45 + w * 0.9 * fposmod(k * 0.37, 1.0), -h * 0.4 + h * 0.8 * fposmod(k * 0.61, 1.0), 0.012, 0.012, CREAM, "glow")
		1:
			_px(0.0, -h * 0.4, w, h * 0.2, Color("#8a5a3c"), "scr_g")
			_px(-w * 0.24, h * 0.4, w * 0.42, h * 0.07, YEL, "glow")
			_px(w * 0.24, h * 0.4, w * 0.42, h * 0.07, YEL, "glow")
		2:
			_px(0.0, 0.0, w * 0.56, h, BLACK, "flat")
			for k in 14:
				_px(-w * 0.24 + (k % 7) * w * 0.08, -h * 0.45 + int(k / 7.0) * h * 0.09, w * 0.07, h * 0.08, [PINK, YEL, TEAL][k % 3], ["neon_b", "glow", "neon_a"][k % 3])
		3:
			_px(0.0, -h * 0.4, w, h * 0.2, Color("#5fae5c"), "scr_g")
			for k in 3:
				_px(-w * 0.2 + k * w * 0.11, h * 0.02, w * 0.1, h * 0.1, Color("#d88a4a"), "glow")
		4:
			prism([Vector2(-w * 0.46, -h * 0.5), Vector2(w * 0.46, -h * 0.5), Vector2(w * 0.07, h * 0.1), Vector2(-w * 0.07, h * 0.1)], 0.001, 0.004, Color("#4a4d58"), Transform3D.IDENTITY, "flat")
			_px(0.0, h * 0.3, w, h * 0.4, Color("#e8a05c"), "glow")
		5:
			for k in 4:
				_px(-w * 0.33 + k * w * 0.22, h * 0.36, w * 0.16, h * 0.14, CREAM, "glow")
		_:
			_px(-w * 0.18, 0.0, w * 0.5, h * 0.78, CREAM, "scr")
			for k in 4:
				_px(-w * 0.2, h * 0.28 - k * h * 0.17, w * (0.4 - 0.09 * (k % 3)), h * 0.05, Color("#56607a"), "flat", 0.004)
			_px(w * 0.27, h * 0.16, w * 0.3, h * 0.42, Color("#5fae5c"), "scr_g")
	_commit(root, false)
	var movers: Array = [
		[[0.0, -h * 0.34, w * 0.13, h * 0.09, CREAM, "glow", 1], [-w * 0.2, h * 0.3, w * 0.12, h * 0.08, PINK, "neon_b", 2], [w * 0.18, h * 0.2, w * 0.12, h * 0.08, PINK, "neon_b", 2]],
		[[-w * 0.16, -h * 0.1, w * 0.14, h * 0.42, TEAL, "neon_a", 3], [w * 0.16, -h * 0.1, w * 0.14, h * 0.42, PINK, "neon_b", 3]],
		[[0.0, h * 0.4, w * 0.16, h * 0.08, TEAL, "neon_a", 4]],
		[[-w * 0.3, -h * 0.22, w * 0.1, h * 0.17, PINK, "neon_b", 5], [w * 0.28, -h * 0.25, w * 0.1, h * 0.1, YEL, "glow", 1]],
		[[0.0, -h * 0.34, w * 0.2, h * 0.15, PINK, "neon_b", 1], [w * 0.04, -h * 0.02, w * 0.08, h * 0.06, YEL, "glow", 1]],
		[[-w * 0.33, 0.0, w * 0.14, h * 0.12, PINK, "neon_b", 4], [w * 0.11, 0.0, w * 0.14, h * 0.12, TEAL, "neon_a", 4], [-w * 0.11, 0.0, w * 0.14, h * 0.12, YEL, "glow", 4]],
	]
	var list: Array = movers[kind] if kind < 6 else [[w * 0.27, h * 0.16, 0.03, 0.03, PINK, "neon_b", 1]]
	for k in list.size():
		var m: Array = list[k]
		var n := Node3D.new()
		n.position = Vector3(m[0], m[1], 0.006)
		root.add_child(n)
		_begin()
		bx(str(m[5]), -m[2] * 0.5, m[2] * 0.5, -m[3] * 0.5, m[3] * 0.5, 0.0, 0.004, m[4])
		_commit(n, false)
		_sprites.append([n, n.position, int(m[6]), kind * 1.3 + k * 0.7, w, h])


func _px(x: float, y: float, w: float, h: float, col: Color, key: String, z := 0.0) -> void:
	bx(key, x - w * 0.5, x + w * 0.5, y - h * 0.5, y + h * 0.5, z, z + 0.003, col)


func tick(delta: float, cam_x: float) -> void:
	super.tick(delta, cam_x)
	_at += delta
	# 老机器一格一格地动：时间按 1/8 秒取整
	var t := floorf(_at * 8.0) / 8.0
	for s in _sprites:
		var p: Vector3 = s[1]
		var u: float = t + float(s[3])
		var w: float = s[4]
		var h: float = s[5]
		match int(s[2]):
			1: p.x += sin(u * 1.7) * w * 0.16
			2: p += Vector3(sin(u * 1.1) * w * 0.18, sin(u * 2.3) * h * 0.06, 0.0)
			3: p += Vector3(sin(u * 2.9) * w * 0.07, absf(sin(u * 2.1)) * h * 0.12, 0.0)
			4: p.y = lerpf(h * 0.42, -h * 0.26, fposmod(u * 0.45, 1.0))
			5: p += Vector3(fposmod(u * 0.16, 0.5) * w, maxf(sin(u * 3.0), 0.0) * h * 0.2, 0.0)
		(s[0] as Node3D).position = p
	for i in _pads.size():
		(_pads[i] as Node3D).visible = (int(_at * 2.4) * 7 + int(_at * 0.6)) % _pads.size() == i
	if _claw != null:
		_claw.position.x = 15.75 + sin(_at * 0.5) * 0.45
		_claw.position.y = 2.36 - 0.28 * maxf(sin(_at * 0.8), 0.0)


func set_look(p_look: String) -> void:
	super.set_look(p_look)
	if _labels.has("sign"):
		(_labels.sign as Label3D).text = {"young": "网 吧 · 街 机", "middle": "网 咖 · 街 机", "old": "怀 旧 街 机 厅"}.get(p_look, "电 子 游 戏 厅")


func _far() -> void:
	for i in 3:
		var x := -9.0 + i * 5.2
		var h := 7.0 + 2.6 * ((i * 5) % 3)
		bx("plaster_far", x, x + 4.6, 0.0, h, -30.0, -24.0)
		for j in 4:
			for k in int(h / 2.4):
				bx("glass_far", x + 0.4 + j * 1.05, x + 1.0 + j * 1.05, 0.9 + k * 2.4, 2.1 + k * 2.4, -24.0, -23.95, Color(_rng.randf(), _rng.randf(), _rng.randf()))
	_tree(Vector3(-1.4, 0.0, -4.6), 1.3, "huai")


func _lights() -> void:
	_add_lamp(Vector3(4.2, 3.2, -1.5), Color(1.0, 0.5, 0.66), 5.0, 1.8)
	for e in [[9.4, Color(0.42, 0.9, 0.86)], [12.4, Color(1.0, 0.52, 0.68)], [15.6, Color(1.0, 0.86, 0.62)], [18.1, Color(0.72, 0.56, 1.0)]]:
		_add_lamp(Vector3(e[0], 2.5, -1.7), e[1], 4.6, 1.8, 1.0)
	_add_lamp(Vector3(20.9, 2.6, -2.0), Color(1.0, 0.86, 0.6), 3.6, 1.5, 1.0)
	for x in [23.6, 27.4]:
		_add_lamp(Vector3(x, 2.6, -1.5), Color(0.56, 0.76, 1.0), 5.2, 1.8, 1.0)
	(_mat("glass_far") as ShaderMaterial).set_shader_parameter("lit_chance", 0.6)
