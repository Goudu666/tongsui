extends "res://scripts/world3d/place3d.gd"
## 火车站（content/maps/station.yaml，宽 36 米）：谁都得从这儿走，走的车厢不一样。
##   0..18 售票厅（两个窗口、长椅、大钟、车次牌）、18..36 站台（绿皮车停着：左边硬座，右边卧铺，隔着老远）。

const W := 36.0
const ZF := 1.0
const HALL := 18.0
const ZB := -4.2
const CEIL := 5.6
const CREAM := Color("#e9dfc4")
const GREEN := Color("#3f6f5e")
const CAR := Color("#2f6b4c")
const YEL := Color("#e2b23e")
const GOLD := Color("#c79a48")
const TRAIN_Z := -4.6


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 1008
	look = p_look
	_base_mats()
	extra_mats.merge({
		"hallwall": [6, "#e6dcc0", "#000000", Vector2.ONE, 0.9, 0.25, 0.3, 0.05, 0.0],
		"terrazzo": [2, "#c9c0aa", "#a49a84", Vector2(1.0, 1.0), 0.45, 0.4, 0.15, 0.08, 0.0],
		"ballast": [6, "#6d665f", "#000000", Vector2.ONE, 0.95, 1.4, 0.3, 0.25, 0.0],
		"platform": [2, "#a9a396", "#837c70", Vector2(0.6, 0.6), 0.9, 0.8, 0.4, 0.12, 0.0],
	})
	open_dry.append(_dry_lo.size())
	_dry(Vector3(0.0, -0.05, ZB - 0.6), Vector3(HALL, CEIL, ZF + 0.2))
	open_dry.append(_dry_lo.size())
	_dry(Vector3(HALL, -0.05, -3.0), Vector3(W + 1.0, 4.2, -0.2))
	_begin()
	_hall()
	part("hall")
	_begin()
	_benches()
	_bags()
	part("hall_bits")
	_begin()
	_platform()
	part("platform")
	_begin()
	_green_train()
	var green := part("train_green")
	_era_nodes.append([green, 0, 2])
	# 车厢牌：硬座在这头，卧铺在那头（跟着绿皮车一起换掉）
	for p in [[22.2, "硬 座 车"], [33.4, "卧 铺 车"]]:
		_label(p[1], Vector3(p[0], 2.2, TRAIN_Z + 1.3), 0.0056, Color("#2b2a33")).reparent(green, false)
	_begin()
	_white_train()
	_era_nodes.append([part("train_white"), 3, 4])
	_begin()
	_far()
	part("far", false)
	_begin()
	bystander(Vector3(8.75, 0.0, -2.55), 1.9, Color("#5f7484"), Color("#3a3f4c"))
	bystander(Vector3(9.35, 0.0, -2.7), 1.8, Color("#9b4a44"), Color("#4d443c"), Color("#2c2629"), true)
	bystander(Vector3(5.15, 0.0, -2.6), 1.95, Color("#7d8060"), Color("#45536a"))
	crowd(20.2, 23.8, -2.5, 5, 0.4)
	crowd(32.2, 33.6, -2.5, 2, 0.3)
	part("crowd")
	_lights()
	set_look(look)
	set_season(season)


# ---------------------------------------------------------------- 售票厅

func _hall() -> void:
	bx("terrazzo", 0.0, HALL, -0.05, 0.0, ZB, ZF)
	bx("brick_grey", -6.0, HALL, -1.3, -0.05, -2.0, ZF - 0.02)
	bx("platform", -6.0, 0.0, -0.05, 0.0, ZB, ZF)
	var holes: Array = []
	for x in [2.0, 13.0, 16.2]:
		holes.append(Rect2(x - 0.8, 1.3, 1.6, 3.4))
	wall("hallwall", 0.0, HALL, 0.0, CEIL, ZB, 0.35, holes)
	bx(ns("hallwall"), -0.3, 0.0, 2.7, CEIL + 0.4, ZB, ZF)
	bx(ns("hallwall"), -0.3, 0.0, 0.0, 2.7, ZB, -1.3)
	bx(ns("hallwall"), HALL - 0.02, HALL + 0.25, 2.9, CEIL + 0.4, ZB, ZF)
	bx(ns("hallwall"), HALL - 0.02, HALL + 0.25, 0.0, 2.9, ZB, -2.6)
	# 墨绿墙裙，一道白线
	for p in [[0.0, HALL]]:
		b(p[0], p[1], 0.0, 1.15, ZB, ZB + 0.03, GREEN)
		b(p[0], p[1], 1.15, 1.2, ZB, ZB + 0.04, CREAM)
		b(p[0], p[1], 0.0, 0.14, ZB, ZB + 0.05, GREEN.darkened(0.35))
	# 三扇高窗：上头圆拱，直棂
	for x in [2.0, 13.0, 16.2]:
		prism([Vector2(x - 0.82, 3.9), Vector2(x - 0.82, 4.72), Vector2(x + 0.82, 4.72), Vector2(x + 0.82, 3.9)] + arc(x, 3.9, 0.8, 0.78, 12), ZB - 0.3, ZB - 0.02, CREAM)
		for k in 5:
			b(x - 0.8 + k * 0.4 - 0.02, x - 0.8 + k * 0.4 + 0.02, 1.3, 4.6, ZB - 0.16, ZB - 0.1, GREEN)
		for y in [1.3, 2.2, 3.1, 3.88]:
			b(x - 0.8, x + 0.8, y, y + 0.05, ZB - 0.16, ZB - 0.1, GREEN)
		b(x - 0.92, x + 0.92, 1.2, 1.3, ZB, ZB + 0.18, CREAM.darkened(0.1))
	# 壁柱、天花上一道道肋
	for x in [3.6, 11.3, 14.6]:
		b(x - 0.2, x + 0.2, 0.0, CEIL, ZB, ZB + 0.16, CREAM)
		b(x - 0.28, x + 0.28, CEIL - 0.5, CEIL - 0.3, ZB, ZB + 0.26, CREAM.darkened(0.08))
	b(0.0, HALL, CEIL - 0.3, CEIL, ZB, ZB + 0.4, CREAM.darkened(0.06))
	# 两个售票窗口：木框、铜栏杆、半圆的洞，各有各的牌子
	for p in [[5.3, "一号窗口", "硬座 站票"], [8.9, "二号窗口", "卧铺 软席"]]:
		var x: float = p[0]
		b(x - 1.05, x + 1.05, 0.0, 1.05, ZB, ZB + 0.45, Color("#7a5236"))
		b(x - 1.12, x + 1.12, 1.05, 1.12, ZB, ZB + 0.62, Color("#4c3222"))
		b(x - 1.05, x + 1.05, 1.12, 2.55, ZB, ZB + 0.2, Color("#7a5236"))
		prism(arch(x, 1.3, 1.12, 1.7), ZB + 0.2, ZB + 0.21, Color("#f0d59a"), Transform3D.IDENTITY, "glow")
		# 里头的售票员
		ell(Vector3(x, 1.72, ZB + 0.22), Vector3(0.13, 0.15, 0.02), Color("#e0b496"), 12, 6, "flat")
		ell(Vector3(x, 1.8, ZB + 0.222), Vector3(0.15, 0.11, 0.02), Color("#2c2629"), 12, 6, "flat")
		prism([Vector2(x - 0.3, 1.13), Vector2(x + 0.3, 1.13), Vector2(x + 0.2, 1.52), Vector2(x - 0.2, 1.52)], ZB + 0.212, ZB + 0.216, Color("#3f5f8a"), Transform3D.IDENTITY, "flat")
		for i in 6:
			rod([Vector3(x - 0.55 + i * 0.22, 1.36, ZB + 0.26), Vector3(x - 0.55 + i * 0.22, 1.7 + sqrt(maxf(0.0, 0.42 - pow(-0.55 + i * 0.22, 2.0))), ZB + 0.26)], 0.014, GOLD, 5)
		rod([Vector3(x - 0.62, 1.36, ZB + 0.26), Vector3(x + 0.62, 1.36, ZB + 0.26)], 0.016, GOLD, 5)
		b(x - 0.85, x + 0.85, 2.62, 2.95, ZB, ZB + 0.12, GREEN)
		_label(p[1], Vector3(x, 2.79, ZB + 0.135), 0.0068, Color("#fff3d6"))
		b(x - 0.62, x + 0.62, 2.28, 2.5, ZB + 0.2, ZB + 0.23, Color("#efe6d2"))
		_label(p[2], Vector3(x, 2.39, ZB + 0.245), 0.0046, Color("#a83a38"))
		# 排队的铁栏杆
		for s in [-0.75, 0.75]:
			rod([Vector3(x + s, 0.0, ZB + 1.0), Vector3(x + s, 0.95, ZB + 1.0), Vector3(x + s, 0.95, ZB + 2.0), Vector3(x + s, 0.0, ZB + 2.0)], 0.026, Color("#b9bcc0"), 7)
	# 大钟：两个窗口当中，圆的，黑边
	prism(arc(7.1, 4.2, 0.72, 0.72, 26, 0.0, TAU - 0.24), ZB, ZB + 0.14, Color("#2c2b30"))
	prism(arc(7.1, 4.2, 0.62, 0.62, 26, 0.0, TAU - 0.24), ZB + 0.14, ZB + 0.15, Color("#fbf6e6"), Transform3D.IDENTITY, "glow")
	for i in 12:
		var a := TAU * i / 12.0
		r(Vector3(7.1 + sin(a) * 0.52, 4.2 + cos(a) * 0.52, ZB + 0.158), Vector3(0.03, 0.11 if i % 3 == 0 else 0.06, 0.004), 0.0, 0.0, -a, Color("#2c2b30"), "flat")
	r(Vector3(7.1 + 0.11, 4.2 + 0.1, ZB + 0.166), Vector3(0.045, 0.34, 0.004), 0.0, 0.0, -0.85, Color("#2c2b30"), "flat")
	r(Vector3(7.1 - 0.05, 4.2 + 0.2, ZB + 0.17), Vector3(0.03, 0.46, 0.004), 0.0, 0.0, 0.25, Color("#a83a38"), "flat")
	# 车次牌：黑底一行行
	b(11.55, 14.35, 2.25, 4.1, ZB + 0.02, ZB + 0.14, Color("#26302e"))
	b(11.5, 14.4, 4.1, 4.2, ZB + 0.02, ZB + 0.18, GREEN)
	_label("车次      开往      开点", Vector3(12.95, 3.9, ZB + 0.155), 0.0046, YEL)
	var rows := [["117", "北边", "7:20"], ["52", "海边", "9:05"], ["203", "南方", "13:40"], ["88", "乡下", "16:15"], ["361", "很远", "21:50"]]
	for i in rows.size():
		var y := 3.6 - i * 0.28
		f(11.65, 14.25, y - 0.12, y - 0.11, ZB + 0.14, Color("#4a5854"))
		_label(rows[i][0], Vector3(11.98, y, ZB + 0.155), 0.0046, Color("#efe6d2"))
		_label(rows[i][1], Vector3(12.95, y, ZB + 0.155), 0.0046, Color("#efe6d2"))
		_label(rows[i][2], Vector3(13.9, y, ZB + 0.155), 0.0046, Color("#efe6d2"))
	# 吊扇、吊灯
	for x in [3.6, 10.8, 15.4]:
		rod([Vector3(x, CEIL, -1.9), Vector3(x, 4.35, -1.9)], 0.014, IRON, 5)
		lathe(Vector3(x, 4.0, -1.9), [[0.34, 0.0], [0.3, 0.08], [0.1, 0.24], [0.04, 0.36]], GREEN, 16)
		ell(Vector3(x, 4.0, -1.9), Vector3(0.14, 0.1, 0.14), Color("#fff1cf"), 10, 6, "glow")
	# 检票口：铁栅栏门，通站台
	b(16.7, 17.9, 3.0, 3.36, -2.5, -2.42, GREEN)
	_label("检票进站", Vector3(17.3, 3.18, -2.405), 0.0066, Color("#fff3d6"))
	for x in [16.75, 17.85]:
		rod([Vector3(x, 3.36, -2.46), Vector3(x, CEIL, -2.46)], 0.01, IRON, 4)


func _bench(x0: float, x1: float, z: float) -> void:
	# 候车的长椅：木条面、铸铁腿，两面坐
	for i in 4:
		b(x0, x1, 0.42, 0.45, z - 0.2 + i * 0.105, z - 0.12 + i * 0.105, WOOD_L)
	for i in 4:
		b(x0, x1, 0.52 + i * 0.1, 0.595 + i * 0.1, z - 0.25, z - 0.22, WOOD_L)
	var n := int((x1 - x0) / 0.85)
	for i in n + 1:
		var x := lerpf(x0 + 0.05, x1 - 0.05, float(i) / n)
		b(x - 0.022, x + 0.022, 0.0, 0.42, z - 0.2, z + 0.18, GREEN)
		b(x - 0.022, x + 0.022, 0.42, 0.93, z - 0.28, z - 0.24, GREEN)
		rod([Vector3(x, 0.45, z + 0.16), Vector3(x, 0.66, z + 0.14), Vector3(x, 0.68, z - 0.2)], 0.018, GREEN, 5)


func _benches() -> void:
	_bench(1.2, 4.0, -1.35)
	_bench(10.4, 13.2, -1.35)
	_bench(13.7, 16.3, -1.35)
	# 开水炉：一只大铁桶，龙头朝外，冒着热气
	lathe(Vector3(0.75, 0.0, -3.4), [[0.34, 0.0], [0.34, 1.35], [0.24, 1.5], [0.1, 1.55]], TIN, 14)
	f(0.52, 0.98, 0.9, 1.12, -3.07, RED)
	_label("开水", Vector3(0.75, 1.01, -3.055), 0.0052, Color("#fff3d6"))
	for s in [-0.14, 0.14]:
		rod([Vector3(0.75 + s, 0.6, -3.08), Vector3(0.75 + s, 0.6, -2.98), Vector3(0.75 + s, 0.52, -2.96)], 0.018, GOLD, 5)
	puff(Vector3(0.75, 1.6, -3.3), 4, 0.9, 0.13)
	# 小卖车：报纸、方便面、茶叶蛋
	b(14.95, 16.05, 0.3, 0.95, -2.9, -2.35, Color("#a8623e"))
	b(14.9, 16.1, 0.95, 1.0, -2.95, -2.3, WOOD_L)
	for x in [15.2, 15.8]:
		prism(arc(x, 0.17, 0.17, 0.17, 12, 0.0, TAU - 0.5), -2.4, -2.33, IRON)
	for i in 5:
		lathe(Vector3(15.02 + i * 0.13, 1.0, -2.75), [[0.045, 0.0], [0.06, 0.12]], [Color("#d9583e"), Color("#e6b84a"), Color("#3f8a78")][i % 3], 8)
	lathe(Vector3(15.82, 1.0, -2.6), [[0.13, 0.0], [0.15, 0.13], [0.12, 0.13]], TIN, 12)
	for i in 5:
		ell(Vector3(15.75 + (i % 3) * 0.07, 1.14, -2.62 + (i / 3) * 0.06), Vector3(0.035, 0.042, 0.035), Color("#8c5a3a"), 7, 5)
	puff(Vector3(15.82, 1.2, -2.6), 3, 0.5, 0.07)


## 行李：蛇皮袋、捆着绳的箱子、扁担；另一头是带轮子的皮箱
func _bags() -> void:
	for p in [[2.35, -0.72, 0.36, "#c9b9a0", "#b5483e"], [1.75, -0.78, 0.3, "#b9c4cc", "#3f5f8a"]]:
		var at := Vector3(p[0], 0.0, p[1])
		ell(at + Vector3(0, p[2] * 0.72, 0), Vector3(p[2] * 0.85, p[2] * 0.78, 0.2), Color(str(p[3])), 12, 8)
		for k in 3:
			f(at.x - 0.2 + k * 0.16, at.x - 0.16 + k * 0.16, 0.06, p[2] * 1.3, at.z + 0.2 - 0.02 * absf(k - 1), Color(str(p[4])))
		ell(at + Vector3(0, p[2] * 1.5, 0), Vector3(0.08, 0.08, 0.06), Color(str(p[3])).darkened(0.1), 8, 6)
	b(3.0, 3.62, 0.0, 0.42, -0.9, -0.62, Color("#7a4a34"))
	for x in [3.14, 3.46]:
		b(x, x + 0.025, -0.0, 0.43, -0.905, -0.612, Color("#d9cdb0"))
	rod([Vector3(3.0, 0.3, -1.05), Vector3(4.5, 0.85, -1.1)], 0.022, WOOD_L, 6)
	prop("suitcase", Vector3(12.2, 0.0, -0.78), 0.1)
	b(12.72, 13.08, 0.06, 0.62, -0.92, -0.7, Color("#8c2f3a"))
	for x in [12.78, 13.02]:
		ell(Vector3(x, 0.035, -0.8), Vector3(0.02, 0.035, 0.035), IRON, 6, 4)
		rod([Vector3(x, 0.62, -0.88), Vector3(x, 0.98, -0.9)], 0.009, TIN, 4)
	rod([Vector3(12.78, 0.98, -0.9), Vector3(13.02, 0.98, -0.9)], 0.014, IRON, 5)


# ---------------------------------------------------------------- 站台

func _platform() -> void:
	bx("platform", HALL, W + 6.0, -0.05, 0.0, -3.1, ZF)
	bx("brick_grey", HALL, W + 6.0, -1.3, -0.05, -2.0, ZF - 0.02)
	b(HALL, W + 6.0, -0.9, 0.0, -3.22, -3.1, Color("#c9c0aa"))
	b(HALL + 0.3, W + 6.0, 0.0, 0.008, -2.86, -2.74, Color("#efe6d2"))
	bx("ballast", HALL - 1.0, W + 6.0, -1.0, -0.9, -14.0, -3.2)
	for z in [-3.85, -5.35, -8.4, -9.9]:
		b(HALL, W + 6.0, -0.82, -0.7, z - 0.04, z + 0.04, Color("#7d7a78"))
	for i in 34:
		b(HALL + 0.3 + i * 0.7, HALL + 0.52 + i * 0.7, -0.9, -0.82, -10.3, -3.5, Color("#5a4636"))
	# 雨棚：一排铸铁柱子分两杈，波纹铁皮顶
	for i in 5:
		var x := 19.6 + i * 3.9
		lathe(Vector3(x, 0.0, -2.05), [[0.16, 0.0], [0.16, 0.18], [0.09, 0.26], [0.075, 2.9], [0.12, 3.0]], GREEN, 10)
		for s in [-1.0, 1.0]:
			rod([Vector3(x, 2.75, -2.05), Vector3(x, 3.2, -2.05 + s * 0.35), Vector3(x, 3.52, -2.05 + s * 1.15)], 0.04, GREEN, 6)
			_scroll(Vector3(x, 3.1, -2.05 + s * 0.28), 0.12)
		b(x - 0.05, x + 0.05, 3.5, 3.6, -3.3, -0.75, GREEN)
	bc(ns("iron"), Vector3((HALL + W) * 0.5 + 3.0, 3.74, -2.72), Vector3(W - HALL + 6.0, 0.05, 1.45), 0.0, -0.17)
	bc(ns("iron"), Vector3((HALL + W) * 0.5 + 3.0, 3.74, -1.35), Vector3(W - HALL + 6.0, 0.05, 1.45), 0.0, 0.17)
	# 檐口的花边木板
	for i in 78:
		prism([Vector2(HALL + 0.3 + i * 0.3, 3.62), Vector2(HALL + 0.58 + i * 0.3, 3.62), Vector2(HALL + 0.58 + i * 0.3, 3.46), Vector2(HALL + 0.44 + i * 0.3, 3.38), Vector2(HALL + 0.3 + i * 0.3, 3.46)], -0.66, -0.63, CREAM if i % 2 else GREEN, Transform3D.IDENTITY, "flat")
	# 站名牌：白底黑字，底下两头的邻站
	for x in [24.25, 26.75]:
		b(x - 0.05, x + 0.05, 0.0, 2.35, -2.42, -2.34, Color("#c9c0aa"))
	b(24.1, 26.9, 1.35, 2.35, -2.42, -2.34, Color("#f6f1e2"))
	f(24.1, 26.9, 1.58, 1.62, -2.34, RED)
	_label("河 口", Vector3(25.5, 1.98, -2.325), 0.0135, Color("#2b2a33"))
	_label("老厂", Vector3(24.55, 1.47, -2.325), 0.0048, Color("#2b2a33"))
	_label("北边", Vector3(26.45, 1.47, -2.325), 0.0048, Color("#2b2a33"))
	# 站台长椅、垃圾桶、送行的花、推车上摞着行李
	_bench(21.95, 23.95, -1.45)
	_bench(29.4, 31.6, -1.55)
	b(20.55, 21.85, 0.26, 0.32, -1.75, -1.1, WOOD_L)
	for x in [20.75, 21.65]:
		prism(arc(x, 0.14, 0.14, 0.14, 12, 0.0, TAU - 0.5), -1.16, -1.08, IRON)
	rod([Vector3(20.58, 0.3, -1.45), Vector3(20.3, 1.0, -1.45)], 0.02, IRON, 5)
	b(20.7, 21.3, 0.32, 0.72, -1.68, -1.2, Color("#7a4a34"))
	b(21.32, 21.78, 0.32, 0.62, -1.66, -1.22, Color("#5d8f7e"))
	b(20.8, 21.25, 0.72, 1.0, -1.64, -1.24, Color("#b49164"))
	# 站台上的圆钟
	rod([Vector3(27.4, 3.55, -2.05), Vector3(27.4, 3.25, -2.05)], 0.02, GREEN, 5)
	prism(arc(33.6, 2.95, 0.3, 0.3, 18, 0.0, TAU - 0.35), -2.0, -1.88, GREEN)
	prism(arc(33.6, 2.95, 0.25, 0.25, 18, 0.0, TAU - 0.35), -1.88, -1.87, Color("#fbf6e6"), Transform3D.IDENTITY, "glow")
	r(Vector3(33.6, 3.02, -1.86), Vector3(0.022, 0.16, 0.004), 0.0, 0.0, 0.0, IRON, "flat")
	r(Vector3(33.67, 2.95, -1.86), Vector3(0.12, 0.022, 0.004), 0.0, 0.0, 0.2, IRON, "flat")
	rod([Vector3(33.6, 3.25, -1.94), Vector3(33.6, 3.6, -1.94)], 0.018, GREEN, 5)
	prop("trash_bins", Vector3(34.6, 0.0, -2.2), 0.0, 0.85)


func _scroll(at: Vector3, rad: float) -> void:
	var pts: Array = []
	for i in 11:
		var a := TAU * i / 10.0
		pts.append(at + Vector3(0, sin(a) * rad, cos(a) * rad))
	rod(pts, 0.014, GREEN, 4)


## 绿皮车一节：x0..x1；berth = 卧铺（拉着白窗帘，人少），不然是硬座（窗开着，探着头，行李架上塞满）
func _coach(x0: float, x1: float, berth: bool) -> void:
	var zf := TRAIN_Z + 1.25
	var zb := TRAIN_Z - 1.45
	b(x0, x1, -0.35, 2.5, zb, zf, CAR)
	prism([Vector2(x0, 2.5), Vector2(x1, 2.5), Vector2(x1 - 0.1, 2.78), Vector2(x0 + 0.1, 2.78)], zb + 0.25, zf - 0.22, Color("#5a5f60"))
	for y in [0.52, 0.66, 1.95]:
		f(x0, x1, y, y + (0.07 if y < 1.0 else 0.05), zf, YEL)
	b(x0 + 0.1, x1 - 0.1, -0.6, -0.35, zb + 0.4, zf - 0.1, Color("#26282a"))
	for x in [x0 + 1.2, x0 + 2.0, x1 - 2.0, x1 - 1.2]:
		prism(arc(x, -0.45, 0.28, 0.28, 14, 0.0, TAU - 0.45), zf - 0.25, zf - 0.14, Color("#3a3c3e"))
	# 车门在头上，踏板放着
	b(x0 + 0.2, x0 + 0.95, -0.2, 2.1, zf, zf + 0.02, CAR.darkened(0.25))
	b(x0 + 0.38, x0 + 0.78, 1.1, 1.85, zf + 0.02, zf + 0.03, Color("#ffe2a4") if not berth else Color("#f3e0b8"))
	for s in [x0 + 0.16, x0 + 0.98]:
		rod([Vector3(s, 0.1, zf + 0.04), Vector3(s, 1.4, zf + 0.04)], 0.016, YEL, 5)
	b(x0 + 0.2, x0 + 0.95, -0.24, -0.18, zf, zf + 0.3, IRON)
	var n := int((x1 - x0 - 1.6) / 0.98)
	for i in n:
		var x := x0 + 1.4 + i * 0.98
		b(x - 0.04, x + 0.74, 0.95, 1.86, zf, zf + 0.025, CAR.darkened(0.3))
		bx("glow", x, x + 0.7, 0.99, 1.82, zf + 0.025, zf + 0.03, Color("#c9d6c8") if berth else Color("#e9cf96"))
		if berth:
			drape(x, x + 0.24, 1.0, 1.82, zf + 0.05, Color("#f6f1e2"), 3, 0.6, -1.0, 0.012)
			drape(x + 0.46, x + 0.7, 1.0, 1.82, zf + 0.05, Color("#f6f1e2"), 3, 0.6, 1.0, 0.012)
			b(x + 0.26, x + 0.44, 1.0, 1.06, zf + 0.03, zf + 0.06, Color("#efe6d2"))
			lathe(Vector3(x + 0.35, 1.06, zf + 0.06), [[0.025, 0.0], [0.03, 0.08], [0.012, 0.13]], Color("#d9485f") if i % 2 else Color("#7fb0c4"), 7)
		else:
			f(x, x + 0.7, 1.4, 1.43, zf + 0.03, CAR.darkened(0.3))
			for k in 2:
				if (i * 3 + k) % 5 == 0:
					continue
				var hx := x + 0.18 + k * 0.33
				ell(Vector3(hx, 1.22 + 0.03 * k, zf + 0.05), Vector3(0.085, 0.1, 0.05), Color("#d9ab8c"), 9, 6)
				ell(Vector3(hx, 1.27 + 0.03 * k, zf + 0.045), Vector3(0.095, 0.085, 0.05), Color("#2c2629") if (i + k) % 4 else Color("#cfcac2"), 9, 6)
				ell(Vector3(hx, 1.03, zf + 0.04), Vector3(0.13, 0.09, 0.04), [Color("#5f7484"), Color("#9b4a44"), Color("#7d8060"), Color("#c2b194")][(i + k) % 4], 9, 5)
			for k in 2:
				f(x + 0.05 + k * 0.33, x + 0.33 + k * 0.33, 1.62, 1.79, zf + 0.032, [Color("#a8623e"), Color("#b9c4cc"), Color("#7a4a34"), Color("#c9b9a0")][(i * 2 + k) % 4])


func _green_train() -> void:
	_coach(18.5, 25.9, false)
	_coach(26.3, 28.6, false)
	_coach(29.0, 37.6, true)
	for x in [26.1, 28.8]:
		b(x - 0.2, x + 0.2, 0.0, 2.3, TRAIN_Z - 1.1, TRAIN_Z + 0.9, Color("#26282a"))
	for p in [[22.2], [33.4]]:
		b(p[0] - 0.55, p[0] + 0.55, 2.06, 2.34, TRAIN_Z + 1.25, TRAIN_Z + 1.28, Color("#f6f1e2"))


func _white_train() -> void:
	var zf := TRAIN_Z + 1.25
	for p in [[17.0, 27.4], [27.7, 39.0]]:
		prism([Vector2(p[0], -0.4), Vector2(p[1], -0.4), Vector2(p[1], 2.35), Vector2(float(p[1]) - 0.15, 2.7), Vector2(float(p[0]) + 0.15, 2.7), Vector2(p[0], 2.35)], TRAIN_Z - 1.45, zf, Color("#eef0ee"))
		f(p[0], p[1], 0.62, 0.86, zf, Color("#3f7fa8"))
		f(p[0], p[1], 0.5, 0.56, zf, Color("#c9485a"))
		f(float(p[0]) + 1.4, float(p[1]) - 0.4, 1.12, 1.86, zf + 0.002, Color("#2b3640"))
		var n := int((float(p[1]) - float(p[0]) - 2.0) / 1.1)
		for i in n:
			var x: float = float(p[0]) + 1.55 + i * 1.1
			bx("glow", x, x + 0.92, 1.18, 1.8, zf + 0.01, zf + 0.014, Color("#e8dcb6"))
		b(float(p[0]) + 0.3, float(p[0]) + 1.15, -0.1, 2.05, zf, zf + 0.015, Color("#d3d8d8"))
		bx("glow", float(p[0]) + 0.5, float(p[0]) + 0.95, 1.05, 1.75, zf + 0.016, zf + 0.02, Color("#e8dcb6"))


func _far() -> void:
	# 对面站台、信号灯、货场、水塔
	b(HALL - 2.0, W + 10.0, -0.9, 0.0, -13.6, -11.2, Color("#a9a396"))
	for i in 6:
		var x := 18.5 + i * 4.2
		pole(Vector3(x, 0.0, -12.4), 0.08, 3.6, GREEN, 0.08, 7)
	b(HALL - 2.0, W + 10.0, 3.6, 3.75, -13.6, -11.2, Color("#6a5f58"))
	bx("ballast", -10.0, W + 12.0, -1.2, -0.95, -60.0, -13.6)
	for i in 9:
		var x := -6.0 + i * 5.8
		var h := 4.5 + 2.4 * ((i * 5) % 3)
		bx("plaster_far", x, x + 4.8, -1.0, h, -44.0, -38.0)
		for j in 4:
			for k in int(h / 2.4):
				bx("glass_far", x + 0.4 + j * 1.05, x + 1.0 + j * 1.05, 0.9 + k * 2.4, 2.1 + k * 2.4, -38.0, -37.95, Color(_rng.randf(), _rng.randf(), _rng.randf()))
	lathe(Vector3(4.6, 0.0, -30.0), [[0.9, 0.0], [0.8, 7.0], [2.0, 8.0], [2.1, 10.5], [1.2, 11.4], [0.0, 11.8]], Color("#b98a68"), 16)
	pole(Vector3(36.6, -0.9, -7.0), 0.07, 5.0, Color("#c9c0aa"), 0.06, 7)
	b(36.4, 36.8, 3.0, 4.1, -7.05, -6.85, Color("#26282a"))
	ell(Vector3(36.6, 3.8, -6.83), Vector3(0.12, 0.12, 0.03), Color("#e0402e"), 10, 5, "ember")
	ell(Vector3(36.6, 3.35, -6.83), Vector3(0.12, 0.12, 0.03), Color("#2f8a5c"), 10, 5, "flat")
	puff(Vector3(24.0, 3.0, -5.0), 5, 2.4, 0.5, Color("#dfe3e6"), 0.3, 6.0)


func _lights() -> void:
	for x in [3.6, 10.8, 15.4]:
		_add_lamp(Vector3(x, 3.7, -1.9), Color(1.0, 0.86, 0.6), 5.4, 1.5, 0.35)
	for x in [5.3, 8.9]:
		_add_lamp(Vector3(x, 2.0, -3.0), Color(1.0, 0.84, 0.56), 3.0, 1.3, 0.4)
	for i in 5:
		_add_lamp(Vector3(19.6 + i * 3.9, 3.1, -1.5), Color(1.0, 0.86, 0.62), 4.6, 1.4)
	_add_lamp(Vector3(7.1, 3.4, -1.2), Color(1.0, 0.86, 0.6), 4.6, 1.2)
	(_mat("glass_far") as ShaderMaterial).set_shader_parameter("lit_chance", 0.6)
