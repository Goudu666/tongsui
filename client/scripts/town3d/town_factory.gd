extends "res://scripts/town3d/town_hotel.gd"
## 第 6 块「老厂和火车站」的北头（docs/TOWN3D.md）：老厂大门、车间、大烟囱、澡堂、办公楼、车棚、厂前路。

const WORKS_GREEN := Color("#3f6f62")
const WORKS_RED := Color("#b3483c")
const RUST := Color("#9a5a3c")
const STEEL := Color("#8d979a")

static func in_works(w: Dictionary) -> bool:
	return Rect2(98.0, 56.2, 49.0, 42.0).has_point(_mid(w))


func works() -> void:
	_workshop()
	_works_office()
	_works_gate()
	_works_chimney()
	_works_pipes()
	_works_yard()
	_works_back()
	_works_walls()


# ---------------------------------------------------------------- 公用

## 厂房的大窗：一格一格的小玻璃，有的换成了铁皮、有的糊着报纸。墙上留好洞
func _works_sash(x: float, y: float, w: float, h: float, nx: int, ny: int, seed_ := 0) -> void:
	bx("glass", x - w * 0.5, x + w * 0.5, y, y + h, -0.17, -0.16, Color(_rng.randf(), _rng.randf(), 0.95 if seed_ % 3 == 1 else _rng.randf()))
	for k in nx + 1:
		var u := x - w * 0.5 + w * k / nx
		var t := 0.045 if k == 0 or k == nx else 0.022
		bx("enamel", u - t, u + t, y, y + h, -0.16, -0.09, WORKS_GREEN)
	for k in ny + 1:
		var v := y + h * k / ny
		var t := 0.045 if k == 0 or k == ny else 0.022
		bx("enamel", x - w * 0.5, x + w * 0.5, v - t, v + t, -0.16, -0.09, WORKS_GREEN)
	for k in 2:
		var i := (seed_ * 5 + k * 7) % nx
		var j := (seed_ * 3 + k * 2) % ny
		var u := x - w * 0.5 + w * i / nx
		var v := y + h * j / ny
		bx("flat", u + 0.03, u + w / nx - 0.03, v + 0.03, v + h / ny - 0.03, -0.155, -0.15, [Color("#c9bfa6"), Color("#7f8f8c"), Color("#a86a48")][(seed_ + k) % 3])
	bx("concrete", x - w * 0.5 - 0.12, x + w * 0.5 + 0.12, y - 0.14, y, -0.02, 0.14)


## 一台车床：床身、床头箱、卡盘、尾座、刀架、一盏弯脖灯。old 是退下来的，漆掉了一半
func _lathe_bed(p: Vector3, yaw: float, old := false) -> void:
	at(p, yaw, func() -> void:
		var col := Color("#6f8a78") if old else Color("#3f7d68")
		for s: float in [-0.95, 0.85]:
			bx("enamel", s - 0.28, s + 0.28, 0.0, 0.72, -0.28, 0.28, col.darkened(0.12))
			bx("flat", s - 0.18, s + 0.18, 0.12, 0.56, 0.28, 0.285, col.darkened(0.3))
		bx("enamel", -1.3, 1.3, 0.72, 0.92, -0.26, 0.26, col)
		for z: float in [-0.16, 0.16]:
			bx("shiny", -0.55, 1.28, 0.92, 0.96, z - 0.04, z + 0.04, STEEL if not old else RUST)
		bx("enamel", -1.32, -0.55, 0.92, 1.42, -0.28, 0.28, col)
		for k in 3:
			at(Vector3(-1.14 + k * 0.20, 1.26, 0.29), 0.0, func() -> void:
				prism(arc(0, 0, 0.055, 0.055, 10, 0.0, TAU - 0.5), 0.0, 0.03, Color("#23202a"))
				rod([Vector3.ZERO, Vector3(0.05, 0.10, 0.05)], 0.010, STEEL, 4))
		at(Vector3(-0.55, 1.18, 0.0), PI * 0.5, func() -> void:
			prism(arc(0, 0, 0.19, 0.19, 16, 0.0, TAU - 0.3), 0.0, 0.14, STEEL if not old else RUST, Transform3D.IDENTITY, "shiny")
			for k in 3:
				r(Vector3(cos(k * 2.09) * 0.11, sin(k * 2.09) * 0.11, 0.17), Vector3(0.10, 0.05, 0.08), 0.0, 0.0, k * 2.09, Color("#4a4f52")))
		rod([Vector3(-0.38, 1.18, 0), Vector3(0.62, 1.18, 0)], 0.045, Color("#c9ced0") if not old else RUST, 8)
		bx("enamel", 0.62, 1.02, 0.96, 1.30, -0.16, 0.16, col)
		ell(Vector3(1.10, 1.18, 0.0), Vector3(0.02, 0.12, 0.12), Color("#23202a"), 10, 6)
		bx("enamel", 0.02, 0.36, 0.96, 1.08, -0.30, 0.34, col.lightened(0.08))
		bx("c", 0.12, 0.26, 1.08, 1.20, -0.06, 0.08, Color("#4a4f52"))
		ell(Vector3(0.19, 0.84, 0.36), Vector3(0.10, 0.10, 0.02), STEEL, 12, 6, "shiny")
		if old:      # 退了休的：红漆写着编号，底下长草，蹲着一只猫
			words("C618", Vector3(-0.94, 1.05, 0.29), 0.0050, Color("#f4eee1"), 20.0)
			small(func() -> void:
				prop("cat_sit", Vector3(0.9, 1.30, 0.0), 0.5, 0.9)
				prop("pot_flower", Vector3(-0.05, 0.96, 0.0), 0.0, 0.9))
		else:
			rod([Vector3(-0.3, 1.42, -0.24), Vector3(-0.25, 1.85, -0.2), Vector3(0.0, 1.95, 0.0)], 0.014, IRON, 4)
			ell(Vector3(0.02, 1.92, 0.02), Vector3(0.09, 0.06, 0.09), Color("#ffe6b0"), 8, 5, "lamp")
		solid(-1.35, 1.35, -0.36, 0.4, 1.3))


## 管子架：两条腿、一道横梁；管子自己另铺。跨在路上头，底下净高 h
func _trestle(p: Vector3, yaw: float, h: float, half := 0.9) -> void:
	at(p, yaw, func() -> void:
		for s: float in [-half, half]:
			bx("concrete", s - 0.22, s + 0.22, 0.0, 0.30, -0.22, 0.22)
			rod([Vector3(s, 0.3, 0), Vector3(s * 0.72, h, 0)], 0.07, WORKS_GREEN, 6)
			solid(s - 0.2, s + 0.2, -0.2, 0.2, 3.0)
		bx("enamel", -half, half, h - 0.07, h + 0.07, -0.08, 0.08, WORKS_GREEN)
		rod([Vector3(-half * 0.92, 1.2, 0), Vector3(half * 0.76, h - 0.3, 0)], 0.03, WORKS_GREEN, 4)
		rod([Vector3(half * 0.92, 1.2, 0), Vector3(-half * 0.76, h - 0.3, 0)], 0.03, WORKS_GREEN, 4))


# ---------------------------------------------------------------- 车间

const SHOP_F := 9.0

## 锯齿屋顶的大车间：一排高窗、一扇推拉大门，门里看得见车床和顶上的天车
func _workshop() -> void:
	var o := lot_of("老厂车间")
	var l: float = o.long
	var h: float = o.h
	at(o.at, 0.0, func() -> void:
		at(Vector3(0, 0, SHOP_F), 0.0, func() -> void: _shop_face(l, h))
		for i: int in [1, 2, 3]:
			side(l, SHOP_F * 2.0, i, func(w: float) -> void:
				var n := int(w / 4.4)
				var it: Array = [["pipe", -w * 0.5 + 0.6], ["pipe", w * 0.5 - 0.6]]
				for k in n:
					it.append(["gap", (k + 0.5 - n * 0.5) * w / n - 1.45, 2.3, 2.9, 3.4])
				if i == 1:
					it.append(["ivy", -w * 0.22, 1.4, 1.5, 1.2, 110])
				face(w, h, "redbrick", it, true, false)
				for k in n:
					_works_sash((k + 0.5 - n * 0.5) * w / n, 2.3, 2.9, 3.4, 6, 5, k + i * 3)
				for k in n + 1:
					var x := clampf((k - n * 0.5) * w / n, -w * 0.5 + 0.25, w * 0.5 - 0.25)
					bx("redbrick", x - 0.25, x + 0.25, 0.0, h - 0.4, 0.0, 0.20)
				bx("concrete", -w * 0.5 - 0.1, w * 0.5 + 0.1, h - 0.42, h, 0.0, 0.26))
		_shop_inside(l, h)
		# 锯齿顶：一齿一齿，玻璃都朝东
		var n := 5
		var t := l / n
		for k in n:
			var x0 := -l * 0.5 + k * t
			quad("felt", Vector3(x0, h, SHOP_F), Vector3(x0 + t * 0.84, h + 2.7, SHOP_F), Vector3(x0 + t * 0.84, h + 2.7, -SHOP_F), Vector3(x0, h, -SHOP_F), Vector3(-2.7, t * 0.84, 0).normalized())
			quad("glass_far", Vector3(x0 + t * 0.84, h + 2.5, SHOP_F - 0.1), Vector3(x0 + t, h + 0.1, SHOP_F - 0.1), Vector3(x0 + t, h + 0.1, -SHOP_F + 0.1), Vector3(x0 + t * 0.84, h + 2.5, -SHOP_F + 0.1), Vector3(1.0, 0.33, 0).normalized(), Color(0.35, 0.5, 0.2 + 0.15 * (k % 3)))
			for s: float in [-1.0, 1.0]:
				var z := s * (SHOP_F - 0.01)
				tri("redbrick", Vector3(x0, h, z), Vector3(x0 + t, h, z), Vector3(x0 + t * 0.84, h + 2.7, z), Vector3(0, 0, s))
				rod([Vector3(x0, h + 0.04, z), Vector3(x0 + t * 0.84, h + 2.76, z), Vector3(x0 + t, h + 0.04, z)], 0.07, Color("#8f8a80"), 5)
			for q in 9:
				var z := -SHOP_F + (q + 0.5) * SHOP_F * 2.0 / 9.0
				rod([Vector3(x0 + t * 0.845, h + 2.5, z), Vector3(x0 + t * 1.003, h + 0.1, z)], 0.03, WORKS_GREEN, 4)
			if k in [1, 3]:      # 屋顶上的风帽
				cyl("iron", Vector3(x0 + t * 0.45, h + 1.2, 2.0), 0.28, 0.28, 1.5, 10, Color("#a9a59c"))
				lathe(Vector3(x0 + t * 0.45, h + 2.7, 2.0), [[0.28, 0.0], [0.52, 0.10], [0.50, 0.42], [0.15, 0.70], [0.0, 0.74]], Color("#a9a59c"), 12))


func _shop_face(l: float, h: float) -> void:
	var holes: Array = [Rect2(-2.0, -0.1, 5.0, 4.9)]
	var bays: Array = [-11.0, -7.4, -3.9, 4.9, 8.3, 11.6]
	for x: float in bays:
		holes.append(Rect2(x - 1.25, 1.5, 2.5, 4.2))
	wall("redbrick", -l * 0.5, l * 0.5, 0.0, h, 0.0, 0.34, holes)
	for k in bays.size():
		_works_sash(bays[k], 1.5, 2.5, 4.2, 5, 6, k + 2)
	for x: float in [-13.2, -9.2, -5.65, -2.35, 3.35, 6.6, 9.95, 13.2]:
		bx("redbrick", x - 0.28, x + 0.28, 0.0, h - 0.4, 0.0, 0.24)
		bx("concrete", x - 0.34, x + 0.34, 0.0, 0.6, 0.0, 0.30)
	bx("concrete", -l * 0.5 - 0.1, l * 0.5 + 0.1, h - 0.42, h, 0.0, 0.30)
	# 门头：一道水泥梁、八个大字
	bx("concrete", -2.5, 3.5, 4.8, 5.1, 0.0, 0.5)
	bx("lime", -2.4, 3.4, 5.3, 6.55, 0.0, 0.05)
	words("安 全 生 产", Vector3(0.5, 6.22, 0.07), 0.0130, WORKS_RED, 90.0)
	words("质 量 第 一", Vector3(0.5, 5.64, 0.07), 0.0130, WORKS_RED, 90.0)
	# 推拉大门：一扇推开了，一扇半掩着，门上开着小门
	bx("enamel", -4.8, 5.8, 4.84, 4.94, 0.30, 0.38, IRON)
	for q: Array in [[-3.9, 0], [3.9, 1]]:
		at(Vector3(q[0], 0, 0.34), 0.0, func() -> void:
			bx("enamel", -1.5, 1.5, 0.12, 4.75, -0.04, 0.04, Color("#4f7a6c"))
			solid(-1.5, 1.5, -0.34, 0.12, 4.75)      # 镜头别挤进门扇和墙当中那道缝
			for e: Array in [[-1.5, 1.5, 0.12, 0.30], [-1.5, 1.5, 4.58, 4.75], [-1.5, 1.5, 2.35, 2.5], [-1.5, -1.34, 0.12, 4.75], [1.34, 1.5, 0.12, 4.75]]:
				bx("enamel", e[0], e[1], e[2], e[3], 0.04, 0.09, WORKS_GREEN)
			rod([Vector3(-1.34, 0.3, 0.07), Vector3(1.34, 2.35, 0.07)], 0.05, WORKS_GREEN, 4)
			rod([Vector3(-1.34, 4.58, 0.07), Vector3(1.34, 2.5, 0.07)], 0.05, WORKS_GREEN, 4)
			bx("flat", -0.95, 0.95, 3.02, 4.02, 0.10, 0.12, Color("#f4eee1"))
			words(["一 号", "车 间"][q[1]], Vector3(0, 3.52, 0.13), 0.0150, WORKS_RED, 60.0)
			for s: float in [-0.9, 0.9]:
				cyl("c", Vector3(s, 4.80, 0), 0.10, 0.10, 0.16, 8, IRON))
	_lamp_shade(Vector3(-2.3, 4.5, 0.25), 0.0)
	_lamp_shade(Vector3(3.3, 4.5, 0.25), 0.0)
	# 门边：灭火的沙桶架、安全帽、一块小黑板写着今天的产量
	at(Vector3(6.55, 0, 0.3), 0.0, func() -> void:
		bx("enamel", -0.75, 0.75, 0.9, 2.1, 0.0, 0.06, Color("#c9352c"))
		for k in 3:
			lathe(Vector3(-0.48 + k * 0.48, 1.05, 0.20), [[0.10, 0.0], [0.15, 0.30], [0.16, 0.31], [0.13, 0.27]], Color("#c9352c"), 10, "enamel")
			bx("flat", -0.60 + k * 0.48, -0.36 + k * 0.48, 1.62, 1.86, 0.06, 0.065, Color("#f4eee1"))
			words("消防沙"[k], Vector3(-0.48 + k * 0.48, 1.74, 0.07), 0.0052, Color("#b3362c"), 24.0))
	at(Vector3(-5.66, 0, 0.3), 0.0, func() -> void:
		bx("wood", -0.62, 0.62, 1.05, 2.15, 0.0, 0.05)
		bx("chalkboard", -0.56, 0.56, 1.11, 2.09, 0.05, 0.055)
		words("今日产量", Vector3(0, 1.94, 0.06), 0.0040, Color("#f4eee1"), 20.0)
		for k in 4:
			bx("chalk", -0.46, -0.40 + 0.20 * ((k * 3) % 4) + 0.1, 1.24 + k * 0.15, 1.28 + k * 0.15, 0.055, 0.058, [Color("#f4eee1"), Color("#f0b93a"), Color("#9fd2c0"), Color("#e9a0a8")][k]))


## 门里头：灰绿的墙裙、一排车床、顶上一道黄天车、挂下来的灯，尽头一扇亮窗
func _shop_inside(l: float, h: float) -> void:
	var z0 := -2.0
	var z1 := SHOP_F - 0.36
	bx("concrete", -l * 0.5 + 0.3, l * 0.5 - 0.3, 0.0, 0.03, z0, z1 + 0.4)
	bx("hall_up", -5.6, 6.6, 1.4, h - 0.2, z0, z0 + 0.06)
	bx("hall_low", -5.6, 6.6, 0.0, 1.4, z0, z0 + 0.08)
	for x: float in [-5.6, 6.6]:
		bx("hall_up", x - 0.03, x + 0.03, 1.4, h - 0.2, z0, z1)
		bx("hall_low", x - 0.05, x + 0.05, 0.0, 1.4, z0, z1)
	bx("cellar", -5.6, 6.6, h - 0.2, h - 0.14, z0, z1)
	bx("cellar", -l * 0.5 + 0.35, l * 0.5 - 0.35, 0.0, h - 0.05, -SHOP_F + 0.3, z0)
	for x: float in [-2.6, 3.6]:      # 尽头的高窗，透着天光
		bx("lamp", x - 1.0, x + 1.0, 2.6, 5.4, z0 + 0.06, z0 + 0.08, Color("#dff0ec"))
		for k in 5:
			bx("enamel", x - 1.0 + k * 0.5 - 0.02, x - 1.0 + k * 0.5 + 0.02, 2.6, 5.4, z0 + 0.08, z0 + 0.10, WORKS_GREEN)
			bx("enamel", x - 1.0, x + 1.0, 2.6 + k * 0.7 - 0.02, 2.6 + k * 0.7 + 0.02, z0 + 0.08, z0 + 0.10, WORKS_GREEN)
	bx("flat", -1.0, 2.0, 3.4, 4.3, z0 + 0.08, z0 + 0.09, Color("#c9352c"))
	words("大干一百天", Vector3(0.5, 3.85, z0 + 0.10), 0.0110, Color("#ffe9a8"), 50.0)
	for k in 3:
		_lathe_bed(Vector3(-3.4, 0.03, 0.4 + k * 2.6), 0.35)
		_lathe_bed(Vector3(4.4, 0.03, 0.4 + k * 2.6), PI - 0.35)
	bx("flat", -1.45, -1.33, 0.03, 0.036, z0 + 0.5, z1 + 0.3, Color("#f0b93a"))
	bx("flat", 2.33, 2.45, 0.03, 0.036, z0 + 0.5, z1 + 0.3, Color("#f0b93a"))
	# 天车
	bx("enamel", -5.5, 6.5, 5.5, 5.95, 2.4, 2.75, Color("#f0b93a"))
	bx("enamel", -5.5, 6.5, 5.5, 5.95, 3.7, 4.05, Color("#f0b93a"))
	bx("enamel", 0.9, 2.1, 5.95, 6.35, 2.3, 4.15, Color("#d9952e"))
	rod([Vector3(1.5, 5.9, 3.2), Vector3(1.5, 3.9, 3.2)], 0.025, IRON, 4)
	rod([Vector3(1.5, 3.9, 3.2), Vector3(1.62, 3.75, 3.2), Vector3(1.5, 3.62, 3.2), Vector3(1.40, 3.72, 3.2)], 0.04, IRON, 5)
	for q: Array in [[-1.6, 1.0], [2.6, 1.0], [-1.6, 5.4], [2.6, 5.4]]:
		rod([Vector3(q[0], h - 0.2, q[1]), Vector3(q[0], 4.7, q[1])], 0.012, IRON, 3)
		lathe(Vector3(q[0], 4.45, q[1]), [[0.34, 0.0], [0.26, 0.12], [0.07, 0.25]], Color("#4f6b60"), 12, "enamel")
		ell(Vector3(q[0], 4.46, q[1]), Vector3(0.20, 0.05, 0.20), Color("#fff0c8"), 8, 5, "lamp")
	_add_lamp(Vector3(0.5, 4.0, 3.5), Color(1.0, 0.86, 0.62), 9.0, 2.0, 0.8)
	_add_lamp(Vector3(0.5, 3.4, 7.6), Color(1.0, 0.82, 0.56), 7.0, 1.4, 0.4)


# ---------------------------------------------------------------- 办公楼、澡堂

const OFFICE_F := 7.0

## 两层的办公楼：奶黄的疙瘩墙，当中一个小门廊。西头伸出来半间是职工澡堂
func _works_office() -> void:
	var o := lot_of("老厂办公楼")
	var h: float = o.h
	at(pt([138.5, 73.0]), 0.0, func() -> void:
		for i in 4:
			side(11.0, 14.0, i, func(w: float) -> void:
				var n := int(w / 2.7)
				var it: Array = [["pipe", w * 0.5 - 0.35]]
				if i == 0:
					it.append(["double", -0.5, 1.7, 2.4, PLUM])
					it += _sash_holes(-5.3, -1.9, 1, 1.0, 1.5, 1.5)
				elif i != 3:
					it += _sash_holes(-w * 0.5, w * 0.5, n, 1.0, 1.3, 1.5)
				it += _sash_holes(-w * 0.5, w * 0.5, n, 3.95, 1.3, 1.5)
				if i == 1:
					it.append(["ivy", -3.0, 2.4, 1.6, 2.0, 150])
				face(w, h, "yang", it, true, false)
				if i == 0:
					_sash_row(-5.3, -1.9, 1, 1.0, 1.5, 1.5, WORKS_GREEN)
				elif i != 3:
					_sash_row(-w * 0.5, w * 0.5, n, 1.0, 1.3, 1.5, WORKS_GREEN)
				_sash_row(-w * 0.5, w * 0.5, n, 3.95, 1.3, 1.5, WORKS_GREEN)
				bx("stone", -w * 0.5, w * 0.5, 3.1, 3.3, 0.0, 0.08)
				bx("stone", -w * 0.5 - 0.12, w * 0.5 + 0.12, h - 0.22, h, 0.0, 0.34))
		bx("cellar", -5.2, 5.2, 0.0, h - 0.05, -6.7, 6.7)
		hipped(11.0, 14.0, h, 2.2)
		at(Vector3(0, 0, OFFICE_F), 0.0, _office_door)
		at(Vector3(-5.5, 0, 0), -PI * 0.5, _bath_house))


func _office_door() -> void:
	# 门廊：两根圆柱顶着一块小平台
	bx("stone", -2.2, 3.4, 0.0, 0.14, 0.0, 1.9)
	bx("stone", -2.5, 3.7, 0.0, 0.07, 0.0, 2.2)
	for x: float in [-1.95, 0.95]:
		lathe(Vector3(x, 0.14, 1.55), [[0.22, 0.0], [0.22, 0.14], [0.15, 0.20], [0.13, 2.45], [0.21, 2.60], [0.21, 2.72]], Color("#e9dcc0"), 14)
		solid(x - 0.2, x + 0.2, 1.35, 1.75, 2.8)
	bx("ivory", -2.3, 1.3, 2.84, 3.12, 0.0, 1.9)
	for k in 9:
		bx("stone", -2.2 + k * 0.42, -2.08 + k * 0.42, 3.12, 3.62, 1.74, 1.84)
	bx("stone", -2.3, 1.3, 3.62, 3.72, 1.68, 1.90)
	bx("enamel", -1.55, 0.55, 2.46, 2.78, 0.02, 0.06, Color("#f4eee1"))
	words("厂 部 办 公 室", Vector3(-0.5, 2.62, 0.07), 0.0058, WORKS_RED, 36.0)
	_add_lamp(Vector3(-0.5, 2.5, 1.0), Color(1.0, 0.78, 0.48), 6.0, 1.3, 0.2)
	ell(Vector3(-0.5, 2.72, 0.95), Vector3(0.14, 0.10, 0.14), Color("#ffe6b0"), 10, 6, "lamp")
	# 整衣镜：上班先照一照。镜框上头描着红字
	at(Vector3(2.35, 0.14, 0.12), 0.0, func() -> void:
		bx("wood", -0.60, 0.60, 0.0, 2.35, 0.0, 0.10)
		bx("glass", -0.48, 0.48, 0.32, 1.86, 0.10, 0.11, Color(0.62, 0.35, 0.3))
		quad("shiny", Vector3(-0.30, 0.40, 0.115), Vector3(-0.12, 0.40, 0.115), Vector3(0.30, 1.80, 0.115), Vector3(0.12, 1.80, 0.115), Vector3.BACK, Color("#dfeeee"))
		quad("shiny", Vector3(-0.02, 0.40, 0.115), Vector3(0.05, 0.40, 0.115), Vector3(0.45, 1.75, 0.115), Vector3(0.38, 1.75, 0.115), Vector3.BACK, Color("#dfeeee"))
		for e: Array in [[-0.52, 0.52, 0.28, 0.34], [-0.52, 0.52, 1.84, 1.90], [-0.52, -0.46, 0.28, 1.9], [0.46, 0.52, 0.28, 1.9]]:
			bx("shiny", e[0], e[1], e[2], e[3], 0.10, 0.125, GOLD)
		words("整 衣 冠", Vector3(0, 2.10, 0.11), 0.0066, Color("#ffe0a0"), 30.0)
		words("全体职工赠  一九七九年", Vector3(0, 0.15, 0.11), 0.0026, Color("#ffe0a0"), 14.0))
	for x: float in [-3.1, 4.3]:
		_sago(Vector3(x, 0, 1.3))


## 一盆铁树：大瓦缸，一圈往外弯的硬叶子
func _sago(p: Vector3) -> void:
	at(p, 0.0, func() -> void:
		lathe(Vector3.ZERO, [[0.30, 0.0], [0.44, 0.34], [0.47, 0.50], [0.52, 0.52], [0.52, 0.60], [0.44, 0.58]], Color("#8a4f3c"), 16, "enamel")
		cyl("earth", Vector3(0, 0.50, 0), 0.43, 0.43, 0.05, 12)
		lathe(Vector3(0, 0.55, 0), [[0.15, 0.0], [0.17, 0.25], [0.11, 0.50]], Color("#6b4f3a"), 9)
		for k in 17:
			var a := k * 2.39996
			var up := 0.55 + 0.42 * float(k) / 17.0
			var out := 0.82 - 0.30 * float(k) / 17.0
			var d := Vector3(cos(a), 0, sin(a))
			var base := Vector3(0, 1.02, 0)
			var mid := base + d * out * 0.5 + Vector3(0, up * 0.75, 0)
			var tip := base + d * out + Vector3(0, up * 0.42, 0)
			var s := Vector3(-d.z, 0, d.x) * 0.095
			for q: float in [1.0, -1.0]:
				quad("c", base - s * 0.3, base + s * 0.3, mid + s, mid - s, Vector3(0, q, 0), Color("#3f7a5c") if k % 2 else Color("#2f6a52"))
				tri("c", mid - s, mid + s, tip, Vector3(0, q, 0), Color("#5b9a6c") if k % 2 else Color("#3f7a5c"))
		solid(-0.5, 0.5, -0.5, 0.5, 1.5))


## 职工澡堂：靠着办公楼西墙伸出来的半间，两扇挂帘子的门，顶上冒着白汽，窗台上搁着一溜脸盆
func _bath_house() -> void:
	at(Vector3(3.0, 0, 0.0), 0.0, func() -> void:
		var z := 1.05
		bx("hall_up", -2.7, 2.7, 1.3, 2.75, 0.0, z)
		bx("hall_low", -2.72, 2.72, 0.0, 1.3, 0.0, z + 0.02)
		quad(along("rooftile"), Vector3(-2.95, 2.72, z + 0.42), Vector3(2.95, 2.72, z + 0.42), Vector3(2.95, 3.30, 0.0), Vector3(-2.95, 3.30, 0.0), Vector3(0, 0.93, 0.36))
		bx("wood", -2.95, 2.95, 2.64, 2.74, z + 0.36, z + 0.44)
		for q: Array in [[-1.15, "男", Color("#4c7391")], [1.15, "女", Color("#c9606e")]]:
			bx("c", float(q[0]) - 0.46, float(q[0]) + 0.46, 0.05, 2.1, z + 0.0, z + 0.03, Color("#3a3440"))
			for k in 2:      # 棉布门帘
				var x := float(q[0]) - 0.23 + k * 0.46
				bx("flat", x - 0.225, x + 0.225, 0.28, 2.06, z + 0.05, z + 0.07, q[2])
				bx("flat", x - 0.225, x + 0.225, 0.28, 0.36, z + 0.07, z + 0.075, Color("#f4eee1"))
			_disc("flat", Vector3(q[0], 1.45, z + 0.08), 0.24, Color("#f4eee1"), 18)
			words(q[1], Vector3(q[0], 1.45, z + 0.09), 0.0085, (q[2] as Color).darkened(0.2), 36.0)
		bx("enamel", -1.5, 1.5, 2.22, 2.60, z + 0.02, z + 0.07, Color("#f4eee1"))
		words("职 工 澡 堂", Vector3(0, 2.41, z + 0.08), 0.0068, WORKS_RED, 40.0)
		for s: float in [-2.3, 2.3]:      # 两头的小高窗，往外冒汽
			bx("lamp", s - 0.28, s + 0.28, 1.75, 2.1, z, z + 0.02, Color("#fff0cc"))
			bx("enamel", s - 0.02, s + 0.02, 1.75, 2.1, z + 0.02, z + 0.04, WORKS_GREEN)
		# 当中一条凳，三只盆，一双木拖
		bench_at(Vector3(0, 0, z + 0.45), 0.0, 1.0)
		small(func() -> void:
			for k in 3:
				_basin(Vector3(-0.30 + k * 0.30, 0.43, z + 0.45), 0.15, [Color("#f4eee1"), Color("#e9a0a8"), Color("#9fc3cc")][k])
			for k in 2:
				bx("wood", 0.62 + k * 0.14, 0.72 + k * 0.14, 0.0, 0.05, z + 0.5, z + 0.74))
		solid(-2.7, 2.7, 0.0, z, 2.6)
		cyl("iron", Vector3(-1.9, 2.9, 0.3), 0.13, 0.13, 1.7, 10, Color("#8f9698"))
		lathe(Vector3(-1.9, 4.6, 0.3), [[0.22, 0.0], [0.0, 0.18]], Color("#8f9698"), 10)
		steam(Vector3(-1.9, 4.7, 0.3), 1.6, 6)
		steam(Vector3(1.9, 2.5, z + 0.4), 0.9, 4)
		_lamp_shade(Vector3(0, 2.95, z + 0.1), 0.0))


# ---------------------------------------------------------------- 大门

## 厂门：两座砖垛、一道铁拱，拱上一个字一块圆牌，两扇铁栅栏推在一边
func _works_gate() -> void:
	at(pt([118.0, 63.45]), 0.0, func() -> void:
		for s: float in [-1.0, 1.0]:
			var x := s * 3.72
			bx("redbrick", x - 0.42, x + 0.42, 0.0, 3.9, -0.42, 0.42)
			bx("stone", x - 0.50, x + 0.50, 0.0, 0.6, -0.50, 0.50)
			bx("stone", x - 0.52, x + 0.52, 3.9, 4.12, -0.52, 0.52)
			ell(Vector3(x, 4.42, 0), Vector3.ONE * 0.30, Color("#fff0cc"), 14, 9, "lamp")
			halo(Vector3(x, 4.42, 0.3), 1.0, Color(1.0, 0.78, 0.48), 0.7)
			solid(x - 0.45, x + 0.45, -0.45, 0.45, 4.0)
			# 竖着的厂牌
			bx("flat", x - 0.24, x + 0.24, 0.95, 3.45, 0.42, 0.46, Color("#f4eee1"))
			var t: String = "高高兴兴上班" if s < 0.0 else "平平安安回家"
			for k in t.length():
				words(t[k], Vector3(x, 3.22 - k * 0.405, 0.475), 0.0076, WORKS_RED, 50.0)
		_add_lamp(Vector3(0, 4.2, 0.6), Color(1.0, 0.80, 0.50), 9.0, 1.5, 0.0)
		# 铁拱
		var top: Array = []
		var low: Array = []
		for k in 15:
			var u := -1.0 + k / 7.0
			top.append(Vector3(u * 3.5, 6.1 - u * u * 1.35, 0))
			low.append(Vector3(u * 3.5, 5.35 - u * u * 1.15, 0))
		rod(top, 0.05, WORKS_GREEN, 6)
		rod(low, 0.05, WORKS_GREEN, 6)
		for k in 14:
			rod([low[k], top[k + 1]] if k % 2 else [top[k], low[k + 1]], 0.022, WORKS_GREEN, 4)
		var t2 := "河口机械厂"
		for k in 5:
			var u := (k - 2) / 2.9
			var c := Vector3(u * 3.5, 5.72 - u * u * 1.25, 0)
			for s: float in [1.0, -1.0]:
				at(c + Vector3(0, 0, s * 0.07), 0.0 if s > 0.0 else PI, func() -> void:
					_disc("enamel", Vector3.ZERO, 0.44, Color("#c9352c"), 20)
					_disc("enamel", Vector3(0, 0, 0.01), 0.38, Color("#f4e3b0"), 20))
			words(t2[k], c + Vector3(0, 0, 0.10), 0.0110, WORKS_RED, 70.0)
		prism([Vector2(0, 6.95), Vector2(0.11, 6.66), Vector2(0.42, 6.66), Vector2(0.17, 6.47), Vector2(0.27, 6.18), Vector2(0, 6.36), Vector2(-0.27, 6.18), Vector2(-0.17, 6.47), Vector2(-0.42, 6.66), Vector2(-0.11, 6.66)], -0.05, 0.05, Color("#d8352c"), Transform3D.IDENTITY, "enamel")
		# 栅栏门往里敞
		for s: float in [-1.0, 1.0]:
			at(Vector3(s * 3.25, 0, -0.1), PI * 0.5 + s * 0.12, func() -> void:
				for e: Array in [[0.15, 0.25], [1.1, 1.18], [2.05, 2.15]]:
					bx("enamel", 0.0, 3.0, e[0], e[1], -0.03, 0.03, WORKS_GREEN)
				for k in 13:
					rod([Vector3(k * 0.25, 0.15, 0), Vector3(k * 0.25, 2.35 + 0.14 * sin(k * PI / 12.0), 0)], 0.018, WORKS_GREEN, 4)
				solid(0.0, 3.0, -0.06, 0.06, 2.2)))
	# 进门地上的一道减速坎、白线
	small(func() -> void:
		bx("flat", 114.9, 121.1, 0.0, 0.03, -62.7, -62.5, Color("#f0b93a")))


# ---------------------------------------------------------------- 烟囱、管子

## 烟囱根：一圈砖台、铁爬梯、一扇掏灰的小铁门。身子底子里搭过了
func _works_chimney() -> void:
	at(pt([111.0, 67.0]), 0.0, func() -> void:
		cyl("concrete", Vector3.ZERO, 3.1, 3.0, 0.5, 20)
		for y: float in [3.0, 9.0, 16.0, 24.0]:
			cyl("enamel", Vector3(0, y, 0), 2.56 - y * 0.0195, 2.56 - y * 0.0195, 0.16, 16, IRON)
		solid(-2.9, 2.9, -2.9, 2.9, 20.0)
		at(Vector3.ZERO, PI, func() -> void:      # 朝北，走得到跟前的那面
			bx("redbrick", -0.75, 0.75, 0.5, 2.25, 2.2, 2.75)
			bx("enamel", -0.48, 0.48, 0.62, 1.95, 2.75, 2.80, Color("#4a4f52"))
			for e: float in [0.85, 1.65]:
				bx("enamel", -0.56, 0.0, e, e + 0.07, 2.80, 2.83, RUST)
			rod([Vector3(0.28, 1.15, 2.85), Vector3(0.28, 1.45, 2.85)], 0.02, STEEL, 5)
			words("严禁攀登", Vector3(0, 2.08, 2.77), 0.0042, Color("#f4eee1"), 20.0))
		at(Vector3.ZERO, PI * 0.72, func() -> void:
			for s: float in [-0.22, 0.22]:
				rod([Vector3(s, 2.4, 2.68), Vector3(s, 30.0, 2.15)], 0.022, IRON, 4)
			for k in 40:
				var y := 2.6 + k * 0.68
				rod([Vector3(-0.22, y, 2.68 - (y - 2.4) * 0.0192), Vector3(0.22, y, 2.68 - (y - 2.4) * 0.0192)], 0.014, IRON, 3))
		_climb(Vector3(0.9, 1.6, 2.75), 1.1, 1.1, 90))


## 顶上架着走的蒸汽管：从烟囱根过来，横在厂院当中，拐进车间；进门抬头就看见它，把门框在底下
func _works_pipes() -> void:
	var y := 6.75
	var z := -71.4
	for x: float in [107.0, 113.4, 121.4, 129.2]:
		_trestle(Vector3(x, 0, z), PI * 0.5, y - 0.3, 0.8)
	for q: Array in [[-0.36, 0.22, Color("#b9bfb8")], [0.10, 0.16, Color("#c9a27a")], [0.42, 0.10, Color("#a8323c")]]:
		var pz: float = z + float(q[0])
		rod([Vector3(104.6, y, pz), Vector3(130.6, y, pz)], q[1], q[2], 8)
		for k in 8:
			rod([Vector3(106.0 + k * 3.3, y, pz), Vector3(106.12 + k * 3.3, y, pz)], float(q[1]) + 0.035, (q[2] as Color).darkened(0.25), 8)
	# 鼓起来的一个弯（管子热了要伸）
	rod([Vector3(124.6, y, z - 0.36), Vector3(124.6, y + 1.3, z - 0.36), Vector3(126.4, y + 1.3, z - 0.36), Vector3(126.4, y, z - 0.36)], 0.22, Color("#b9bfb8"), 8)
	rod([Vector3(104.6, y, z - 0.36), Vector3(104.6, y, -73.9), Vector3(104.6, 0.2, -73.9)], 0.22, Color("#b9bfb8"), 8)
	rod([Vector3(130.6, y, z - 0.36), Vector3(130.6, y, -73.4), Vector3(130.6, 0.2, -73.4)], 0.22, Color("#b9bfb8"), 8)
	rod([Vector3(107.0, y, z + 0.10), Vector3(107.0, y, -68.6), Vector3(108.8, y, -67.6)], 0.16, Color("#c9a27a"), 8)
	steam(Vector3(123.6, y + 0.1, z - 0.3), 1.3, 5)
	steam(Vector3(109.6, y + 0.1, z - 0.3), 1.1, 4)
	at(Vector3(130.6, 1.3, -73.15), 0.0, func() -> void:      # 阀门
		var ring: Array = []
		for k in 13:
			ring.append(Vector3(cos(TAU * k / 12.0) * 0.24, sin(TAU * k / 12.0) * 0.24, 0.16))
		rod(ring, 0.026, Color("#c9352c"), 5)
		rod([Vector3(-0.24, 0, 0.16), Vector3(0.24, 0, 0.16)], 0.016, Color("#c9352c"), 4)
		rod([Vector3(0, 0, -0.2), Vector3(0, 0, 0.18)], 0.03, IRON, 5))


# ---------------------------------------------------------------- 厂院里

func _works_yard() -> void:
	slab("concrete", PackedVector2Array([Vector2(99.2, -73.9), Vector2(132.8, -73.9), Vector2(132.8, -63.7), Vector2(99.2, -63.7)]), 0.010)
	# 地上两条小铁轨，从车间一直到门口，轨上停着一辆平板车
	for s: float in [-0.42, 0.42]:
		bx("shiny", 117.0 + s - 0.035, 117.0 + s + 0.035, 0.0, 0.05, -74.2, -65.6, Color("#6a6f74"))
	small(func() -> void:
		for k in 11:
			bx("flat", 116.35, 117.65, 0.010, 0.016, -74.0 + k * 0.78, -73.82 + k * 0.78, Color("#7a6a5c")))
	at(pt([120.4, 69.2]), 0.12, func() -> void:      # 卸在一边的平板车，码着一摞钢坯
		bx("wood", -0.95, 0.95, 0.34, 0.44, -0.55, 0.55)
		for q: Array in [[-0.6, -0.42], [0.6, -0.42], [-0.6, 0.42], [0.6, 0.42]]:
			at(Vector3(q[0], 0.17, q[1]), 0.0, func() -> void: prism(arc(0, 0, 0.17, 0.17, 12, 0.0, TAU - 0.4), -0.05, 0.05, IRON))
		for j in 3:
			for k in 4 - j:
				rod([Vector3(-0.85, 0.53 + j * 0.15, -0.30 + k * 0.18 + j * 0.09), Vector3(0.85, 0.53 + j * 0.15, -0.30 + k * 0.18 + j * 0.09)], 0.082, [STEEL, Color("#a3836a"), RUST][(j + k) % 3], 8)
		rod([Vector3(0.98, 0.4, 0), Vector3(1.35, 1.05, 0)], 0.025, IRON, 5)
		solid(-1.0, 1.1, -0.6, 0.6, 0.9))
	# 自行车棚：上班的车一辆挨一辆
	at(pt([126.3, 63.68]), PI, func() -> void:
		_bike_shed(6.0)
		for k in 2:
			_bike_plain(Vector3(1.9 + k * 0.62, 0, 0.74), PI * 0.5 - 0.25, [Color("#4c7391"), Color("#2b2f38")][k]))
	# 废铁堆
	at(pt([103.6, 69.2]), 0.0, _scrap)
	# 退下来的老车床，底下垫着枕木，当了花台
	at(pt([127.5, 72.5]), 0.0, func() -> void:
		for s: float in [-0.9, 0.9]:
			bx("wood", s - 0.12, s + 0.12, 0.0, 0.16, -0.5, 0.5)
		_lathe_bed(Vector3(0, 0.16, 0), 0.0, true))
	# 大喇叭
	at(pt([120.55, 61.3]), 0.0, func() -> void:
		pole(Vector3.ZERO, 0.085, 6.2, Color("#8a7a66"), 0.06, 8)
		solid(-0.14, 0.14, -0.14, 0.14, 6.0))
	_horn(pt([120.55, 61.3], 5.5), -0.9)
	_horn(pt([120.55, 61.3], 5.9), 2.2)
	at(pt([111.6, 72.6]), 0.0, func() -> void: pass)
	for q: Array in [[101.2, 66.0, 8.6], [131.0, 66.2, 8.0]]:
		tree(pt([q[0], q[1]]), 3.5, q[2], 2.7, "huai", 0.8)
	street_light(pt([113.9, 64.6]), PI, 5.0)
	street_light(pt([129.9, 72.9]), 0.0, 5.0)


## 一堆废铁：齿轮、弹簧、管子头、铁皮卷、半只轮子，小孩最爱来翻
func _scrap() -> void:
	cyl("earth", Vector3.ZERO, 2.0, 1.1, 0.35, 12, Color("#8a6a52"))
	ell(Vector3(-0.2, 0.3, 0.0), Vector3(1.35, 0.55, 1.05), Color("#7a5a48"), 9, 6)
	var gear := func(p: Vector3, rad: float, yaw: float, tip: float, col: Color) -> void:
		at(p, yaw, func() -> void:
			var xf := Transform3D(Basis(Vector3.RIGHT, tip), Vector3.ZERO)
			prism(arc(0, 0, rad, rad, 18, 0.0, TAU - 0.3), -0.06, 0.06, col, xf)
			for k in 12:
				var a := TAU * k / 12.0
				prism([Vector2(cos(a - 0.1) * rad, sin(a - 0.1) * rad), Vector2(cos(a - 0.07) * (rad + 0.09), sin(a - 0.07) * (rad + 0.09)), Vector2(cos(a + 0.07) * (rad + 0.09), sin(a + 0.07) * (rad + 0.09)), Vector2(cos(a + 0.1) * rad, sin(a + 0.1) * rad)], -0.055, 0.055, col.darkened(0.08), xf)
			prism(arc(0, 0, rad * 0.32, rad * 0.32, 12, 0.0, TAU - 0.4), -0.075, 0.075, Color("#3a3440"), xf))
	gear.call(Vector3(0.95, 0.62, 0.75), 0.52, 0.5, -0.35, STEEL)
	gear.call(Vector3(-0.75, 0.95, 0.35), 0.36, -0.4, -0.7, RUST)
	gear.call(Vector3(0.1, 1.08, -0.3), 0.27, 0.9, -1.2, Color("#b08a5a"))
	for k in 7:
		var a := k * 0.9
		rod([Vector3(cos(a) * 1.5, 0.12, sin(a) * 1.3), Vector3(cos(a + 2.4) * 0.5, 0.95 + 0.1 * (k % 3), sin(a + 2.4) * 0.4)], 0.05 + 0.015 * (k % 3), [RUST, STEEL, Color("#7f8f8c")][k % 3], 6)
	var coil: Array = []
	for k in 40:
		coil.append(Vector3(1.35 + cos(k * 0.9) * 0.16, 0.10 + k * 0.014, -0.55 + sin(k * 0.9) * 0.16))
	rod(coil, 0.024, Color("#a86a48"), 4)
	for k in 2:
		cyl("iron", Vector3(-1.45, 0.0, -0.7 + k * 0.72), 0.29, 0.29, 0.84, 12, [Color("#4c7391"), Color("#a8553c")][k])
	prop("tyre", Vector3(1.5, 0.15, 0.1), 0.6, 1.0)
	small(func() -> void:
		for k in 9:
			var a := k * 2.4
			bc("c", Vector3(cos(a) * 1.25, 0.42 + 0.06 * (k % 3), sin(a) * 1.0), Vector3(0.5, 0.02, 0.3), a, 0.5, [RUST, STEEL, Color("#5f8f86")][k % 3]))
	solid(-1.9, 1.9, -1.5, 1.4, 1.2)


# ---------------------------------------------------------------- 厂后头：球场、晾的工作服

func _works_back() -> void:
	# 办公楼后头的半个篮球场：下了班就在这儿打
	slab("concrete", PackedVector2Array([Vector2(131.4, -96.0), Vector2(145.0, -96.0), Vector2(145.0, -82.0), Vector2(131.4, -82.0)]), 0.012, Color("#c9b9a6"))
	_hoop(pt([138.2, 94.6]), 0.0)
	small(func() -> void:
		for e: Array in [[132.2, 144.2, -95.2, -95.1], [132.2, 132.3, -95.2, -83.0], [144.1, 144.2, -95.2, -83.0], [132.2, 144.2, -83.1, -83.0], [136.4, 136.5, -95.2, -90.2], [139.9, 140.0, -95.2, -90.2], [136.4, 140.0, -90.3, -90.2]]:
			bx("chalk", e[0], e[1], 0.012, 0.018, e[2], e[3], CHALK))
	for k in 2:
		at(pt([144.6 - 0.0, 86.0 + k * 4.0]), -PI * 0.5, func() -> void: _bench_long(Vector3.ZERO, 2.2))
	# 一绳子工作服，蓝的灰的，胸口印着号
	var wear: Array = []
	for k in 6:
		wear.append([0.8 + k * 0.95, 0.72, 0.95 if k % 3 else 1.1, [Color("#4c7391"), Color("#5f7f9a"), Color("#8a9aa2"), Color("#3f5f7f")][k % 4], 0, ["shirt", "shirt", "pants"][k % 3]])
	for x: float in [131.6, 138.0]:
		pole(pt([x, 81.1]), 0.04, 2.5, Color("#8f8a80"), 0.04, 6)
	clothesline(pt([131.6, 81.1], 2.4), pt([138.0, 81.1], 2.4), wear, 0.08)
	# 车间后墙根：一垛木箱、几只油桶、长起来的草
	for q: Array in [[105.0, 92.9], [112.0, 92.9]]:
		at(pt(q), PI, func() -> void:
			for k in 4:
				at(Vector3(-0.8 + (k % 3) * 0.9, 0.8 * float(k / 3), 0.55), 0.06 * k, func() -> void:
					bx("wood", -0.42, 0.42, 0.0, 0.78, -0.42, 0.42)
					words("小心轻放", Vector3(0, 0.4, 0.43), 0.0042, Color("#4a3546"), 18.0))
			solid(-1.3, 1.5, 0.1, 1.0, 1.2))
	for k in 5:
		cyl("iron", pt([118.0 + k * 0.66, 92.6 + 0.3 * (k % 2)]), 0.29, 0.29, 0.86, 12, [Color("#4c7391"), Color("#a8553c"), Color("#3f7d68")][k % 3])
	at(pt([119.3, 92.7]), 0.0, func() -> void: solid(-1.7, 1.8, -0.5, 0.4, 0.9))
	# 东北角一片杨树，沿着墙一直排过去
	for k in 6:
		tree(pt([102.5 + k * 5.2, 95.6]), 3.6, 8.6 + 0.6 * (k % 3), 1.9, "huai", 0.6)
	tree(pt([132.4, 84.4]), 3.2, 7.4, 2.1, "huai", 0.7)


# ---------------------------------------------------------------- 墙

func _works_walls() -> void:
	# 光荣榜：门口西边那段短墙，朝东
	by([114.85, 61.0], [114.85, 63.25], 1.12, [118, 62], _merit)
	# 门口东边短墙：厂报栏
	by([121.15, 60.5], [121.15, 63.25], 1.7, [118, 62], func() -> void: _mailbox(0.55))
	# 厂前路北边：一段大标语、一段藤
	by([114.87, 60.99], [106.09, 60.55], 2.6, [110, 58], func() -> void: _say(0.0, "爱 厂 如 家", WORKS_RED, 3.4))
	by([114.87, 60.99], [106.09, 60.55], 6.6, [110, 58], func() -> void:
		_climb(Vector3(0.0, 1.8, 0.08), 1.9, 0.7, 120)
		_climb(Vector3(0.1, 2.75, -0.02), 2.1, 0.24, 80))
	by([121.22, 60.35], [126.09, 56.02], 1.7, [120, 56], func() -> void: _say(0.0, "安 全 第 一", WORKS_RED, 2.8))
	by([121.22, 60.35], [126.09, 56.02], 4.6, [120, 56], func() -> void:
		_climb(Vector3(0.0, 1.9, 0.08), 1.3, 0.7, 90)
		_climb(Vector3(0.1, 2.75, -0.02), 1.5, 0.24, 60))
	by([115.84, 56.74], [109.82, 56.43], 3.0, [112, 59], func() -> void: _kids_wall(4.6, 1))
	# 厂院里头：南墙、东墙、西墙、北墙
	by([99.0, 63.5], [114.5, 63.5], 4.6, [106, 70], func() -> void: _say(0.0, "勤 俭 办 厂", WORKS_RED, 3.4))
	by([99.0, 63.5], [114.5, 63.5], 9.0, [106, 70], func() -> void: _climb(Vector3(0.0, 1.8, 0.08), 1.6, 0.8, 100))
	by([121.5, 63.5], [146.0, 63.5], 12.4, [134, 70], func() -> void: _news_board())
	by([121.5, 63.5], [146.0, 63.5], 18.0, [138, 70], func() -> void:
		_climb(Vector3(0.0, 1.8, 0.08), 2.4, 0.8, 150)
		_climb(Vector3(0.1, 2.75, -0.02), 2.6, 0.24, 90))
	by([146.0, 63.5], [146.0, 97.0], 9.0, [140, 72], func() -> void:
		_climb(Vector3(0.0, 1.8, 0.08), 3.0, 0.8, 180)
		_climb(Vector3(0.1, 2.75, -0.02), 3.2, 0.24, 110))
	by([146.0, 63.5], [146.0, 97.0], 24.0, [140, 88], func() -> void: _say(0.0, "锻 炼 身 体", Color("#3f7463"), 3.4))
	by([146.0, 97.0], [99.0, 97.0], 24.0, [122, 90], func() -> void: _say(0.0, "文 明 生 产", WORKS_RED, 3.6))
	by([146.0, 97.0], [99.0, 97.0], 36.0, [110, 90], func() -> void:
		_climb(Vector3(0.0, 1.8, 0.08), 3.0, 0.8, 170)
		_climb(Vector3(0.1, 2.75, -0.02), 3.2, 0.24, 110))
	by([99.0, 97.0], [99.0, 63.5], 27.5, [104, 70], func() -> void:
		_climb(Vector3(0.0, 1.8, 0.08), 2.6, 0.8, 150)
		_climb(Vector3(0.1, 2.75, -0.02), 2.8, 0.24, 90))


## 光荣榜：大红底、六张戴大红花的像，顶上一道小瓦檐
func _merit() -> void:
	bx("wood", -1.02, 1.02, 0.70, 2.55, 0.0, 0.07)
	bx("flat", -0.96, 0.96, 0.76, 2.49, 0.07, 0.075, Color("#c9352c"))
	quad(along("rooftile"), Vector3(-1.1, 2.56, 0.44), Vector3(1.1, 2.56, 0.44), Vector3(1.1, 2.76, 0.0), Vector3(-1.1, 2.76, 0.0), Vector3(0, 0.9, 0.4))
	words("光 荣 榜", Vector3(0, 2.32, 0.085), 0.0062, Color("#fbe6a8"), 40.0)
	for k in 6:
		var x := -0.62 + (k % 3) * 0.62
		var y := 1.80 - 0.68 * float(k / 3)
		_portrait(x, y, 0.40, 0.46, 0.08, ["cap", "bob", "short", "braids", "cap", "bob"][k], [Color("#9fc3cc"), Color("#f0c65a"), Color("#a9d2c4"), Color("#e9a0a8"), Color("#f0c65a"), Color("#9fc3cc")][k])
		ell(Vector3(x, y - 0.26, 0.11), Vector3(0.07, 0.06, 0.03), Color("#f2b13e"), 7, 5)
