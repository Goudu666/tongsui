extends "res://scripts/town3d/town_square.gd"
## 第 4 块「市中心」的当中（docs/TOWN3D.md）：百货大楼、商场、影院街东头、冰场巷。

static func in_store(w: Dictionary) -> bool:
	var m := _mid(w)
	return Rect2(18.0, -64.0, 46.0, 30.0).has_point(m)


func store() -> void:
	_big_store()
	era_only(["old"], _mall_lot)
	era_only(["mil", "now"], _mall)
	_double_bus()
	_cinema_street()
	_rink_lane()


# ---------------------------------------------------------------- 百货大楼

const BIG_F := 8.1

## 奶油色四层楼，一根根通天的壁柱；转角是圆的，顶上扣着绿铜穹顶，全市中心都看得见。橱窗、大门、地铁口一溜排在底下
func _big_store() -> void:
	var o := lot_of("百货大楼")
	var l: float = o.long
	var h: float = o.h
	at(o.at, float(o.yaw) + PI, func() -> void:
		var F := BIG_F
		for i: int in [1, 2, 3]:
			side(l, F * 2.0, i, func(w: float) -> void:
				var n := int(w / 3.1)
				var it: Array = [["pipe", -w * 0.5 + 0.5], ["pipe", w * 0.5 - 0.5]]
				for f in 3:
					it += _sash_holes(-w * 0.5, w * 0.5, n, 5.1 + f * 2.85, 1.3, 1.6)
				face(w, h, "ivory", it, true, false)
				for f in 3:
					_sash_row(-w * 0.5, w * 0.5, n, 5.1 + f * 2.85, 1.3, 1.6, Color("#4f7a6c"))
				bx("stone", -w * 0.5, w * 0.5, 4.2, 4.5, 0.0, 0.16)
				bx("stone", -w * 0.5 - 0.1, w * 0.5 + 0.1, h - 0.45, h, 0.0, 0.34)
				bx("ivory", -w * 0.5, w * 0.5, h, h + 0.9, -0.3, 0.0))
		bx("cellar", -l * 0.5 + 0.28, l * 0.5 - 0.28, 4.3, h, -F + 0.28, F - 0.5)
		bx("cellar", -l * 0.5 + 0.28, l * 0.5 - 0.28, 0.0, 4.3, -F + 0.28, F - 4.6)
		bx("felt", -l * 0.5, l * 0.5, h - 0.02, h + 0.03, -F, F)
		at(Vector3(0, 0, F), 0.0, func() -> void: _store_front(l, h))
		_store_corner(h, F)
		_store_roof(l, h, F))
	Mouth.build(self, pt([46.0, -46.05]), PI, {"名": "百货大楼", "字": "B", "色": "#D9364F", "深": 4.2})


func _store_front(l: float, h: float) -> void:
	var x0 := -l * 0.5
	var x1 := 9.0
	var holes: Array = [Rect2(-11.45, -0.1, 4.95, 3.85), Rect2(-5.9, 0.5, 3.4, 2.8), Rect2(-2.0, -0.1, 4.0, 3.5), Rect2(2.8, 0.5, 5.8, 2.8)]
	for f in 3:
		for q: Array in _sash_holes(x0 + 0.2, x1 - 0.3, 14, 5.1 + f * 2.85, 1.0, 1.65):
			holes.append(Rect2(q[1], q[2], q[3], q[4]))
	wall("ivory", x0, x1 + 2.0, 0.0, h, 0.0, 0.34, holes)
	for f in 3:
		_sash_row(x0 + 0.2, x1 - 0.3, 14, 5.1 + f * 2.85, 1.0, 1.65, Color("#4f7a6c"), false)
		bx("stone", x0, x1, 4.94 + f * 2.85, 5.08 + f * 2.85, 0.0, 0.14)
		if f < 2:
			for k in 7:      # 窗子当中一块块绿铜花板
				var x := lerpf(x0 + 0.2, x1 - 0.3, (k + 0.5) / 7.0)
				bx("patina", x - 1.05, x + 1.05, 7.02 + f * 2.85, 7.72 + f * 2.85, 0.0, 0.06)
				prism([Vector2(x - 0.3, 7.37 + f * 2.85), Vector2(x, 7.12 + f * 2.85), Vector2(x + 0.3, 7.37 + f * 2.85), Vector2(x, 7.62 + f * 2.85)], 0.06, 0.10, GOLD, Transform3D.IDENTITY, "shiny")
	for k in 8:      # 壁柱
		var x := lerpf(x0 + 0.2, x1 - 0.3, k / 7.0)
		bx("ivory", x - 0.26, x + 0.26, 4.5, h - 0.5, 0.0, 0.30)
		bx("stone", x - 0.34, x + 0.34, h - 0.95, h - 0.45, 0.0, 0.40)
		bit("stone", x - 0.24, x + 0.24, h - 1.38, h - 0.95, 0.0, 0.33, SHELF)
		Trim.card(self, "capital", Vector3(x, h - 1.17, 0.345), 0.76, 0.48, 0.0, Color(1.0, 0.95, 0.86))
		bx("stone", x - 0.34, x + 0.34, 4.5, 4.9, 0.0, 0.38)
	bx("stone", x0, x1 + 1.0, 4.2, 4.5, 0.0, 0.42)
	bx("stone", x0 - 0.1, x1 + 1.0, h - 0.45, h, 0.0, 0.62)
	Trim.strip(self, "cornice", Vector3(x0, h - 0.95, 0.42), Vector3(x1 + 0.4, h - 0.95, 0.42), 0.50, Color(1.0, 0.95, 0.86))      # 檐口一圈石膏花边，底下一溜花环
	bx("ivory", x0, x1 + 1.0, h, h + 0.9, -0.3, 0.0)
	# 底下一层贴石头，绿框
	for e: Array in [[x0, -11.45], [-6.5, -5.9], [-2.5, -2.0], [2.0, 2.8], [8.6, 9.4]]:
		bx("dado", e[0], e[1], 0.0, 3.9, 0.0, 0.08)
		bx("stone", e[0], e[1], 0.0, 0.5, 0.0, 0.14)
	# 橱窗：里头亮得像舞台
	_show_window(-5.9, -2.5, Color("#3f8f86"), Color("#f2d9a0"))
	_show_window(2.8, 8.6, Color("#d9606f"), Color("#f4e3c0"))
	_appliances(-4.2)
	_mannequin(Vector3(3.6, 0.62, -0.85), 0.15, Color("#D9485F"), Color("#f4eee1"), 0, true)
	_mannequin(Vector3(4.9, 0.62, -1.05), -0.10, Color("#3f5f8a"), Color("#2f3a52"), 1, false)
	_mannequin(Vector3(6.3, 0.62, -0.80), 0.12, Color("#2E8B7A"), Color("#2E8B7A"), 2, true)
	_mannequin(Vector3(7.75, 0.62, -1.0), -0.2, Color("#f0b93a"), Color("#8a4a5a"), 1, true)
	small(func() -> void:
		prop("suitcase_tan", Vector3(5.6, 0.62, -0.55), 0.3, 0.9)
		prop("bloom_pink", Vector3(7.05, 0.62, -0.45), 0.0, 1.0)
		for k in 3:
			b(4.2 + k * 0.16, 4.34 + k * 0.16, 0.62, 0.72 + 0.06 * k, -0.5, -0.3, [Color("#c9352c"), Color("#23202a"), Color("#e8c77a")][k]))
	# 大门：雨搭底下三对玻璃门，门里看得见柜台和头顶上跑的夹子
	bx("hall_up", -2.0, 2.0, 0.0, 3.5, -4.0, -3.95)
	for s: float in [-1.0, 1.0]:
		bx("hall_up", s * 2.0 - 0.03, s * 2.0 + 0.03, 0.0, 3.5, -4.0, -0.3)
	bx("lime", -2.0, 2.0, 3.42, 3.5, -4.0, -0.3)
	bx("walk", -2.0, 2.0, 0.0, 0.06, -4.0, 0.1)
	bx("wood", -1.5, 1.5, 0.06, 0.95, -3.0, -2.4)
	bx("lamp", -1.4, 1.4, 0.55, 0.90, -2.40, -2.38, Color("#fff0cc"))
	for row in 3:
		bx("wood", -1.9, 1.9, 1.2 + row * 0.62, 1.25 + row * 0.62, -3.95, -3.65)
		for k in 17:
			bx("flat", -1.85 + k * 0.22, -1.69 + k * 0.22, 1.25 + row * 0.62, 1.55 + row * 0.62 + 0.06 * ((k * 3 + row) % 3), -3.9, -3.7, GOODS[(k * 7 + row * 3) % GOODS.size()])
	for k in 3:      # 收款台拉过来的铁丝，夹子夹着票
		rod([Vector3(-1.9 + k * 0.4, 3.0, -0.6), Vector3(1.5 - k * 0.5, 2.7, -3.8)], 0.008, IRON, 3)
		b(-0.5 + k * 0.45, -0.34 + k * 0.45, 2.66 - 0.02 * k, 2.90 - 0.02 * k, -2.1 + 0.3 * k, -2.08 + 0.3 * k, [Color("#f4eee1"), Color("#f0c65a"), Color("#e9a0a8")][k])
	for x: float in [-1.0, 1.0]:
		ell(Vector3(x, 3.1, -1.9), Vector3(0.32, 0.18, 0.32), Color("#fff0c8"), 10, 6, "lamp")
	_add_lamp(Vector3(0, 2.7, -0.6), Color(1.0, 0.82, 0.55), 8.0, 1.9, 0.9)
	for x: float in [-1.98, -0.68, 0.62, 1.92]:
		bx("enamel", x - 0.02, x + 0.08, 0.06, 2.75, -0.24, -0.12, Color("#3f6f62"))
	bx("enamel", -2.0, 2.0, 2.70, 2.84, -0.24, -0.12, Color("#3f6f62"))
	for k in 3:
		at(Vector3(-1.9 + k * 1.3, 0, -0.18), -0.9, func() -> void:      # 门扇往里敞着
			for e: Array in [[0.0, 0.08, 0.06, 2.7], [1.06, 1.14, 0.06, 2.7], [0.0, 1.14, 0.06, 0.4], [0.0, 1.14, 2.55, 2.7]]:
				bx("enamel", e[0], e[1], e[2], e[3], -0.03, 0.03, Color("#3f6f62"))
			bx("shiny", 0.95, 1.0, 1.0, 1.6, 0.03, 0.08, GOLD))
	season_only(["winter"], func() -> void:      # 棉门帘
		for k in 3:
			bx("flat", -1.85 + k * 1.3, -0.75 + k * 1.3, 0.1, 2.68, -0.10, -0.04, Color("#5f7a5a")))
	# 雨搭：一圈灯泡，上头立着四个金字
	bx("ivory", -3.4, 3.4, 3.72, 4.18, 0.0, 2.5)
	bx("lamp", -3.3, 3.3, 3.80, 4.08, 2.5, 2.53, Color("#fff0cc"))
	words("国 营  ·  顾 客 之 家", Vector3(0, 3.94, 2.55), 0.0062, Color("#a8323c"), 50.0).shaded = false
	for y: float in [3.70, 4.20]:
		_bulbs(Vector3(-3.4, y, 2.54), Vector3(3.4, y, 2.54), 0.30)
		for s: float in [-1.0, 1.0]:
			_bulbs(Vector3(s * 3.42, y, 0.3), Vector3(s * 3.42, y, 2.4), 0.30)
	for z: float in [0.6, 1.3, 2.0]:
		_bulbs(Vector3(-3.0, 3.68, z), Vector3(3.0, 3.68, z), 0.75)
	for s: float in [-1.0, 1.0]:
		rod([Vector3(s * 3.0, 4.18, 2.2), Vector3(s * 3.0, 5.9, 0.1)], 0.03, IRON, 5)
	for k in 4:
		var x := -2.25 + k * 1.5
		words("百货大楼"[k], Vector3(x, 4.92, 2.42), 0.0142, Color("#ffd978"), 120.0).shaded = false
		bx("c", x - 0.03, x + 0.03, 4.18, 4.5, 2.34, 2.40, IRON)
	halo(Vector3(0, 4.7, 2.9), 2.9, Color(1.0, 0.76, 0.46), 0.5)
	_add_lamp(Vector3(0, 3.3, 1.7), Color(1.0, 0.80, 0.52), 8.0, 1.6, 0.6)
	# 两条红条幅，从顶上一直垂到二楼
	for q: Array in [[-6.15, "信誉第一"], [5.75, "顾客至上"]]:
		bx("flat", float(q[0]) - 0.52, float(q[0]) + 0.52, 5.0, 12.2, 0.36, 0.38, Color("#c9352c"))
		for k in 4:
			words(str(q[1])[k], Vector3(q[0], 11.3 - k * 1.7, 0.40), 0.0110, Color("#ffe9a8"), 110.0)
	_lamp_shade(Vector3(-12.4, 3.4, 0.05), 0.0)


## 橱窗：台子、背板、射灯、铜边
func _show_window(x0: float, x1: float, back: Color, floor_: Color) -> void:
	bx("flat", x0, x1, 0.5, 3.3, -1.75, -1.70, back)
	prism(arc((x0 + x1) * 0.5, 1.5, (x1 - x0) * 0.30, 1.35, 22, 0.0, TAU - 0.28), -1.70, -1.66, back.lightened(0.28), Transform3D.IDENTITY, "flat")
	for x: float in [x0, x1]:
		bx("flat", x - 0.02, x + 0.02, 0.5, 3.3, -1.75, -0.2, back.darkened(0.12))
	bx("flat", x0, x1, 0.5, 0.62, -1.75, -0.05, floor_)
	bx("lime", x0, x1, 3.22, 3.3, -1.75, -0.1)
	for k in int((x1 - x0) / 1.1):
		cyl("lamp", Vector3(x0 + 0.6 + k * 1.1, 3.12, -0.5), 0.07, 0.10, 0.10, 8, Color("#fff3d8"))
	for e: Array in [[x0 - 0.08, x1 + 0.08, 0.42, 0.52], [x0 - 0.08, x1 + 0.08, 3.28, 3.40], [x0 - 0.08, x0 + 0.02, 0.42, 3.4], [x1 - 0.02, x1 + 0.08, 0.42, 3.4]]:
		bx("shiny", e[0], e[1], e[2], e[3], -0.05, 0.14, Color("#d9b25a"))
	_add_lamp(Vector3((x0 + x1) * 0.5, 2.6, 0.3), Color(1.0, 0.86, 0.62), 6.0, 1.5, 0.8)
	_awning(x0 - 0.1, x1 + 0.1, 3.78, 0.05, 0.8, Color("#2f6f62"), Color("#f0e2c4"))


## 假人：没有五官。what 0 连衣裙、1 西装长裤、2 旗袍
func _mannequin(p: Vector3, yaw: float, top: Color, low: Color, what: int, woman: bool) -> void:
	at(p, yaw, func() -> void:
		var skin := Color("#eadcc8")
		cyl("shiny", Vector3.ZERO, 0.26, 0.24, 0.04, 14, Color("#8f969a"))
		match what:
			0:
				for s: float in [-1.0, 1.0]:
					lathe(Vector3(s * 0.08, 0.04, 0), [[0.045, 0.0], [0.04, 0.1], [0.062, 0.35], [0.05, 0.5], [0.075, 0.8]], skin, 8, "enamel")
				lathe(Vector3(0, 0.55, 0), [[0.44, 0.0], [0.40, 0.08], [0.15, 0.62]], low, 14, "enamel")
				for k in 7:
					var a := TAU * k / 7.0
					ell(Vector3(sin(a) * 0.37, 0.76, cos(a) * 0.37), Vector3.ONE * 0.04, top, 6, 4, "enamel")
				lathe(Vector3(0, 1.15, 0), [[0.15, 0.0], [0.20, 0.25], [0.19, 0.36], [0.08, 0.46]], top, 12, "enamel")
				bx("shiny", -0.16, 0.16, 1.14, 1.20, -0.16, 0.16, Color("#3a2436"))
			1:
				for s: float in [-1.0, 1.0]:
					lathe(Vector3(s * 0.10, 0.04, 0), [[0.085, 0.0], [0.09, 0.5], [0.12, 1.05]], low, 8, "enamel")
				lathe(Vector3(0, 0.95, 0), [[0.22, 0.0], [0.19, 0.28], [0.24, 0.55], [0.20, 0.66], [0.08, 0.72]], top, 12, "enamel")
				prism([Vector2(-0.07, 1.62), Vector2(0.07, 1.62), Vector2(0, 1.25)], 0.20, 0.235, Color("#f4eee1"), Transform3D.IDENTITY, "flat")
				bx("flat", -0.02, 0.02, 1.28, 1.58, 0.235, 0.245, Color("#c9352c"))
			2:
				lathe(Vector3(0, 0.10, 0), [[0.15, 0.0], [0.17, 0.35], [0.21, 0.80], [0.15, 1.08], [0.20, 1.32], [0.18, 1.42], [0.07, 1.54]], top, 14, "enamel")
				rod([Vector3(0.05, 1.60, 0.10), Vector3(0.16, 1.40, 0.16), Vector3(0.19, 1.1, 0.10)], 0.012, GOLD, 4)
				for k in 4:
					ell(Vector3(-0.06 + 0.04 * (k % 2), 0.55 + k * 0.2, 0.18), Vector3(0.05, 0.05, 0.02), Color("#f4c8ce"), 6, 4, "enamel")
		var sh := 1.55
		for s: float in [-1.0, 1.0]:
			var bend := s > 0.0
			rod([Vector3(s * 0.20, sh, 0), Vector3(s * 0.33, sh - 0.30, 0.02), Vector3(s * (0.16 if bend else 0.36), sh - 0.50, 0.16 if bend else 0.06)], 0.042, top if what == 1 else skin, 7)
		cyl("enamel", Vector3(0, 1.58, 0), 0.05, 0.045, 0.16, 8, skin)
		ell(Vector3(0, 1.84, 0.01), Vector3(0.105, 0.14, 0.12), skin, 12, 9, "enamel")
		if woman:
			ell(Vector3(0, 1.90, -0.04), Vector3(0.13, 0.12, 0.13), Color("#3a2c30"), 10, 7, "enamel")
			if what == 0:
				lathe(Vector3(0, 1.94, -0.02), [[0.27, 0.0], [0.13, 0.03], [0.12, 0.12], [0.02, 0.14]], Color("#f0dfae"), 14, "enamel"))


## 电器那一格：电视摞着电视，冰箱、洗衣机、录音机
func _appliances(x: float) -> void:
	for q: Array in [[-1.05, 0.62], [-0.15, 0.62], [-0.60, 1.30]]:
		at(Vector3(x + float(q[0]), q[1], -0.95), 0.0, func() -> void:
			b(-0.40, 0.40, 0.0, 0.62, -0.30, 0.30, Color("#8a5f3e"))
			bx("lamp", -0.33, 0.17, 0.09, 0.53, 0.30, 0.31, [Color("#8fe0d0"), Color("#ffb8a0"), Color("#bcd8ff")][int(absf(float(q[0]) * 7.0)) % 3])
			for k in 2:
				cyl("shiny", Vector3(0.28, 0.36 - k * 0.16, 0.30), 0.04, 0.04, 0.03, 8, Color("#e8c77a")))
	at(Vector3(x + 1.05, 0.62, -1.0), 0.0, func() -> void:
		bx("enamel", -0.36, 0.36, 0.0, 1.65, -0.32, 0.32, Color("#cfe3dc"))
		bx("enamel", -0.36, 0.36, 1.08, 1.11, 0.32, 0.325, Color("#8fa9a2"))
		bx("shiny", 0.24, 0.29, 0.6, 0.98, 0.32, 0.37, Color("#b9bfc2")))
	small(func() -> void: prop("boombox", Vector3(x + 0.30, 0.62, -0.45), -0.2, 0.9))
	for k in 3:
		bx("flat", x - 1.15 + k * 0.9, x - 0.85 + k * 0.9, 0.64, 0.84, -0.32, -0.315, Color("#fbe6b4"))
		words("¥", Vector3(x - 1.0 + k * 0.9, 0.74, -0.31), 0.0026, Color("#c9352c"), 14.0)


## 圆的转角：底下是弧形橱窗，顶上一圈柱子、一顶绿铜穹顶
func _store_corner(h: float, F: float) -> void:
	at(Vector3(11.1, 0, F - 2.35), 0.0, func() -> void:
		var R := 2.7
		cyl("ivory", Vector3(0, 4.2, 0), R, R, h - 4.2, 28)
		cyl("cellar", Vector3.ZERO, R - 0.7, R - 0.7, 4.2, 20)
		cyl("dado", Vector3.ZERO, R + 0.02, R + 0.02, 0.55, 28)
		for e: Array in [[3.55, 4.2, 0.0], [4.2, 4.5, 0.16], [h - 0.45, h, 0.34]]:
			cyl("stone" if float(e[2]) > 0.0 else "dado", Vector3(0, e[0], 0), R + float(e[2]), R + float(e[2]), float(e[1]) - float(e[0]), 28)
		for k in 7:      # 往外的那大半圈
			var a := -0.95 + k * 0.475
			at(Vector3(sin(a) * R, 0, cos(a) * R), a, func() -> void:
				bx("dado", -0.66, -0.50, 0.5, 3.6, -0.12, 0.06)
				bx("flat", -0.5, 0.66, 0.55, 3.55, -0.55, -0.50, [Color("#e8a85a"), Color("#d9606f"), Color("#3f8f86")][k % 3])
				bx("shiny", -0.52, 0.66, 0.50, 0.58, -0.3, 0.08, GOLD)
				for f in 3:
					_zx_sash(0.0, 5.1 + f * 2.85, 0.86, 1.65, Color("#4f7a6c"), 2 if (k + f) % 3 == 0 else 0)
					for e: Array in [[-0.55, 0.55, -0.10, 0.0], [-0.55, 0.55, 1.65, 1.77], [-0.52, -0.43, 0.0, 1.65], [0.43, 0.52, 0.0, 1.65]]:
						bx("stone", e[0], e[1], 5.1 + f * 2.85 + e[2], 5.1 + f * 2.85 + e[3], -0.1, 0.10)
					bx("glass", -0.43, 0.43, 5.1 + f * 2.85, 6.75 + f * 2.85, 0.02, 0.03, Color(0.15 * k, 0.3, 0.95 if (k + f) % 3 == 0 else 0.3)))
		_mannequin(Vector3(0.2, 0.55, R - 0.38), 0.1, Color("#8a5f9a"), Color("#f0d9e0"), 0, true)
		_mannequin(Vector3(1.5, 0.55, R - 0.95), 0.7, Color("#4f6f5a"), Color("#3a3f4a"), 1, false)
		_add_lamp(Vector3(0.8, 2.9, R + 0.6), Color(1.0, 0.84, 0.58), 7.0, 1.6, 0.7)
		# 塔身
		cyl("ivory", Vector3(0, h, 0), 2.15, 2.15, 3.3, 24)
		cyl("stone", Vector3(0, h, 0), 2.6, 2.6, 0.3, 24)
		for k in 10:
			var a := TAU * k / 10.0
			lathe(Vector3(sin(a) * 2.35, h + 0.3, cos(a) * 2.35), [[0.17, 0.0], [0.15, 0.2], [0.13, 2.5], [0.19, 2.7]], Color("#e6d6b4"), 8, "lime")
			at(Vector3(sin(a + 0.314) * 2.1, 0, cos(a + 0.314) * 2.1), a + 0.314, func() -> void:
				bx("lamp", -0.36, 0.36, h + 0.6, h + 2.3, 0.0, 0.05, Color("#ffdf9a"))
				prism(arc(0, h + 2.3, 0.36, 0.32, 8), 0.0, 0.05, Color("#ffdf9a"), Transform3D.IDENTITY, "lamp")
				bx("enamel", -0.03, 0.03, h + 0.6, h + 2.6, 0.05, 0.09, Color("#4f7a6c"))
				bx("enamel", -0.36, 0.36, h + 1.6, h + 1.66, 0.05, 0.09, Color("#4f7a6c")))
		cyl("stone", Vector3(0, h + 3.0, 0), 2.6, 2.75, 0.4, 24)
		lathe(Vector3(0, h + 3.4, 0), [[2.5, 0.0], [2.45, 0.5], [2.15, 1.25], [1.6, 1.95], [0.9, 2.4], [0.5, 2.55]], Color("#5f9a86"), 24, "patina")
		for k in 12:
			var a := TAU * k / 12.0
			var rib: Array = []
			for q: Array in [[2.52, 0.0], [2.47, 0.5], [2.17, 1.25], [1.62, 1.95], [0.92, 2.4], [0.5, 2.57]]:
				rib.append(Vector3(sin(a) * float(q[0]), h + 3.4 + float(q[1]), cos(a) * float(q[0])))
			rod(rib, 0.05, Color("#7fb8a2"), 4)
		lathe(Vector3(0, h + 5.9, 0), [[0.5, 0.0], [0.42, 0.1], [0.42, 0.75], [0.55, 0.85], [0.1, 1.3], [0.03, 2.4]], Color("#e2b04a"), 12, "shiny")
		halo(Vector3(0, h + 1.5, 0), 3.4, Color(1.0, 0.78, 0.48), 0.5))


func _store_roof(l: float, h: float, F: float) -> void:
	# 楼顶的霓虹大字，架子撑着，两面都看得见
	for k in 4:
		var x := -9.6 + k * 3.1
		for s: float in [-0.9, 0.9]:
			rod([Vector3(x + s, h, F - 0.9), Vector3(x + s, h + 3.3, F - 0.9)], 0.04, IRON, 4)
			rod([Vector3(x + s, h + 2.6, F - 0.9), Vector3(x + s, h, F - 2.4)], 0.03, IRON, 4)
		words("河畔百货"[k], Vector3(x, h + 2.25, F - 0.8), 0.0245, Color("#ff6a5a"), 190.0).shaded = false
		at(Vector3(x, h + 2.25, F - 1.0), PI, func() -> void: words("河畔百货"[k], Vector3.ZERO, 0.0245, Color("#8a4a44"), 120.0))
	for y: float in [0.95, 3.45]:
		rod([Vector3(-11.2, h + y, F - 0.9), Vector3(1.3, h + y, F - 0.9)], 0.035, IRON, 4)
	halo(Vector3(-5.0, h + 2.2, F - 0.2), 5.2, Color(1.0, 0.42, 0.34), 0.45)
	bx("ivory", -6.0, -1.0, h, h + 2.6, -4.5, 0.5)      # 电梯间、水箱
	bx("felt", -6.1, -0.9, h + 2.6, h + 2.7, -4.6, 0.6)
	cyl("metal", Vector3(4.0, h + 0.8, -3.0), 1.2, 1.2, 1.9, 14)
	for x: float in [3.3, 4.7]:
		pole(Vector3(x, h, -3.0), 0.06, 0.8, IRON, 0.06, 4)
	antenna(Vector3(6.6, h, -2.0), 3.6, 1.2)


# ---------------------------------------------------------------- 商场

## 还没盖商场的时候：木板围着的一块荒地。草比人高，里头一棵野椿树、半截水泥管子，树梢上挂着一只断线的风筝；朝街一面立着张画出来的楼，晒褪了色
func _mall_lot() -> void:
	var o := lot_of("商场")
	var l: float = o.long
	var d: float = o.deep
	slab("earth", PackedVector2Array([Vector2(37.0, 25.9), Vector2(59.0, 25.9), Vector2(59.0, 34.5), Vector2(37.0, 34.5)]), 0.006)
	at(o.at, o.yaw, func() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 95
		for i in 4:
			side(l, d, i, func(w: float) -> void:
				var x := -w * 0.5
				while x < w * 0.5 - 0.05:
					var run := minf(rng.randf_range(0.20, 0.30), w * 0.5 - x)
					var h := 2.4 + rng.randf_range(-0.10, 0.10)
					var hole := i == 0 and absf(x - 1.9) < 0.16      # 板上有个洞，正好一只眼睛
					if not (rng.randf() < 0.02 and not hole):
						var c: Color = [Color("#9a7b58"), Color("#86694a"), Color("#a88c68"), Color("#7d6f60")][rng.randi() % 4]
						if hole:
							bx("c", x, x + run - 0.012, 0.05, 1.28, -0.02, 0.02, c)
							bx("c", x, x + run - 0.012, 1.42, h, -0.02, 0.02, c)
						else:
							bx("c", x, x + run - 0.012, 0.04, h, -0.02, 0.02, c)
					x += run
				for y: float in [0.55, 1.95]:      # 里头的横木、立柱
					bx("wood", -w * 0.5, w * 0.5, y, y + 0.09, -0.09, -0.02)
				for k in int(w / 3.6) + 1:
					var px := -w * 0.5 + 0.1 + k * 3.6
					pole(Vector3(px, 0, -0.13), 0.06, 2.7, OLDWOOD, 0.05, 6)
				if i % 2 == 1:
					bx("iron", -1.0, 1.1, 0.15, 2.25, 0.02, 0.05, Color("#a58a7a")))
		side(l, d, 0, func(_w: float) -> void:
			_lot_picture(-6.0)
			# 贴在板上的：办班、寻人、旧戏报，一层压一层
			for k in 9:
				var x := 3.1 + (k % 5) * 0.52 + 0.1 * (k / 5)
				r(Vector3(x, 1.25 + 0.50 * (k / 5), 0.028 + 0.002 * k), Vector3(0.42, 0.56 - 0.1 * (k % 2), 0.003), 0.0, 0.0, 0.05 * sin(k * 2.1), [Color("#f0e0b8"), Color("#e9b0a4"), Color("#f4eee1"), Color("#b8d2c4")][k % 4], "flat")
			words("闲人免进", Vector3(8.4, 1.55, 0.04), 0.0100, Color("#b3483c"), 45.0))
		# 墙里头
		_weeds(-l * 0.5 + 0.6, l * 0.5 - 0.6, d * 0.5 - 1.7, d * 0.5 - 0.5, 190, 2.8, 4.0)
		_weeds(-l * 0.5 + 0.6, l * 0.5 - 0.6, -d * 0.5 + 0.5, d * 0.5 - 1.7, 120, 1.8, 3.4)
		tree(Vector3(4.2, 0, -1.0), 3.0, 7.6, 2.4, "huai", 0.8)
		tree(Vector3(-8.2, 0, -2.0), 2.2, 5.4, 1.8, "huai", 0.7)
		for k in 3:
			at(Vector3(-2.6 + (0.65 if k == 2 else k * 1.3), 0.62 + (1.1 if k == 2 else 0.0), -1.8), 0.0, func() -> void:
				_ring_b("concrete", Vector3.ZERO, 0.60, 0.09, Basis()))
		at(Vector3(5.4, 7.0, 0.9), 0.3, func() -> void:      # 挂在树梢上的风筝
			prism([Vector2(0, 0.7), Vector2(0.5, 0.1), Vector2(0, -0.6), Vector2(-0.5, 0.1)], -0.01, 0.01, Color("#d9485f"), Transform3D(Basis(Vector3.BACK, 0.5), Vector3.ZERO), "flat")
			rod([Vector3(0.28, -0.52, 0), Vector3(0.5, -1.2, 0.05), Vector3(0.3, -1.9, 0.0), Vector3(0.55, -2.5, 0.06)], 0.018, Color("#f0c65a"), 3)))


## 立在荒地跟前的画：将来的楼，白得晃眼，底下一排小人；太阳晒得发蓝，边上卷了
func _lot_picture(x: float) -> void:
	for s: float in [-2.5, 2.5]:
		pole(Vector3(x + s, 0, 0.10), 0.07, 4.4, OLDWOOD, 0.06, 6)
	var z := 0.18
	bx("wood", x - 2.9, x + 2.9, 1.15, 4.25, z - 0.05, z)
	bx("flat", x - 2.8, x + 2.8, 1.25, 4.15, z, z + 0.006, Color("#b9d6d8"))
	bx("flat", x - 2.8, x + 2.8, 1.25, 1.75, z + 0.006, z + 0.009, Color("#d8d2bc"))
	prism([Vector2(x - 2.0, 1.6), Vector2(x + 0.5, 1.42), Vector2(x + 0.5, 3.35), Vector2(x - 2.0, 3.0)], z + 0.009, z + 0.012, Color("#f1efe4"), Transform3D.IDENTITY, "flat")
	prism([Vector2(x + 0.5, 1.42), Vector2(x + 1.9, 1.62), Vector2(x + 1.9, 2.95), Vector2(x + 0.5, 3.35)], z + 0.009, z + 0.012, Color("#c9d3cf"), Transform3D.IDENTITY, "flat")
	prism([Vector2(x - 2.0, 2.95), Vector2(x + 0.5, 3.28), Vector2(x + 0.5, 3.46), Vector2(x - 2.0, 3.10)], z + 0.012, z + 0.014, Color("#5fa8a4"), Transform3D.IDENTITY, "flat")
	for k in 5:
		for f in 2:
			var px := x - 1.8 + k * 0.46
			bx("flat", px, px + 0.30, 2.05 + f * 0.5 + 0.03 * k, 2.35 + f * 0.5 + 0.035 * k, z + 0.012, z + 0.015, Color("#8fbcc4"))
	for k in 9:
		bx("flat", x - 2.5 + k * 0.58, x - 2.43 + k * 0.58, 1.36, 1.56, z + 0.014, z + 0.017, [Color("#c0605c"), Color("#4f8f80"), Color("#d0a050")][k % 3])
	words("河 畔 广 场", Vector3(x - 0.7, 3.78, z + 0.03), 0.0096, Color("#b3584e"), 70.0)
	words("明年动工", Vector3(x + 1.95, 3.78, z + 0.03), 0.0052, Color("#4f6f78"), 50.0)


## 一片野草：细长的叶子往一边弯，冬天枯成草黄
func _weeds(x0: float, x1: float, z0: float, z1: float, n: int, low: float, high: float) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = n
	for q: Array in [[["spring", "summer"], Color("#7f9f4a"), Color("#a9b85c"), 1.0], [["autumn", "winter"], Color("#a88f55"), Color("#cdb478"), 0.9]]:
		season_only(q[0], func() -> void:
			for k in n:
				var p := Vector3(rng.randf_range(x0, x1), 0.0, rng.randf_range(z0, z1))
				var h := rng.randf_range(low, high) * float(q[3])
				var a := rng.randf_range(0.0, PI)
				for j in 3:
					var d := Vector3(cos(a + j * 1.05), 0, sin(a + j * 1.05))
					var bend := d.cross(Vector3.UP) * rng.randf_range(0.15, 0.55) + d * 0.12 * j
					var mid := p + Vector3(0, h * 0.62, 0) + bend * 0.35
					var tip := p + Vector3(0, h * (1.0 - 0.12 * j), 0) + bend
					var c: Color = (q[1] as Color).lerp(q[2], rng.randf())
					quad("tuft", p - d * 0.08, p + d * 0.08, mid + d * 0.075, mid - d * 0.075, Vector3.UP, c.darkened(0.25))
					tri("tuft", mid - d * 0.075, mid + d * 0.075, tip, Vector3.UP, c))


## 新盖的：白铝板、大灯箱、敞亮的门厅里一架扶梯。朝南吃太阳，是这条街最晃眼的一面
func _mall() -> void:
	var o := lot_of("商场")
	var l: float = o.long
	var h: float = o.h
	at(o.at, o.yaw, func() -> void:
		var F: float = o.deep * 0.5
		var white := Color("#eef0ea")
		for i: int in [1, 2, 3]:
			side(l, F * 2.0, i, func(w: float) -> void:
				wall("lime", -w * 0.5, w * 0.5, 0.0, h, 0.0, 0.3, [])
				var n := int(w / 2.2)
				for k in n:
					for f in 3:
						bx("enamel", -w * 0.5 + w * k / n + 0.04, -w * 0.5 + w * (k + 1) / n - 0.04, 0.5 + f * 3.3, 3.72 + f * 3.3, 0.0, 0.05, [white, white.darkened(0.06), Color("#bfe0da")][(k * 2 + f) % 3]))
		bx("cellar", -l * 0.5 + 0.3, l * 0.5 - 0.3, 4.3, h - 0.1, -F + 0.3, F - 0.5)
		bx("cellar", -l * 0.5 + 0.3, l * 0.5 - 0.3, 0.0, 4.3, -F + 0.3, F - 4.3)
		bx("felt", -l * 0.5, l * 0.5, h, h + 0.08, -F, F)
		at(Vector3(0, 0, F), 0.0, func() -> void: _mall_front(l, h)))


func _mall_front(l: float, h: float) -> void:
	_lit_mats()
	var white: Color = pick({"old": Color("#eef0ea"), "now": Color("#46536a")})      # 现在外头换了一层深蓝灰的玻璃板，夜里一道道亮线
	wall("lime", -l * 0.5, l * 0.5, 0.0, h, 0.0, 0.3, [Rect2(-3.6, -0.1, 7.2, 4.0), Rect2(-10.2, 0.4, 5.6, 2.9), Rect2(4.6, 0.4, 5.6, 2.9)])
	# 铝板、灯箱、一条青一条梅
	for k in 10:
		for f in 2:
			bx("enamel", -l * 0.5 + 2.2 * k + 0.03, -l * 0.5 + 2.2 * (k + 1) - 0.03, 4.55 + f * 2.95, 7.44 + f * 2.95, 0.0, 0.06, white.darkened(0.05 * ((k + f) % 2)))
	era_only(["now"], func() -> void:
		_lit_mats()
		for k in 9:
			bx("metro_lit", -l * 0.5 + 2.2 * (k + 1) - 0.03, -l * 0.5 + 2.2 * (k + 1) + 0.03, 4.6, h - 0.4, 0.06, 0.09, Color("#9fe0da") if k % 2 else Color("#f2c4d0")))
	bx("enamel", -l * 0.5, l * 0.5, h - 0.35, h + 0.45, -0.3, 0.22, Color("#3f9a9e"))
	bx("enamel", -l * 0.5, l * 0.5, 4.05, 4.5, 0.0, 0.5, Color("#e0566a"))
	_billboard(-6.6, 7.2, 7.0, 4.4, 0.12, 0)
	_billboard(5.2, 7.2, 5.2, 4.4, 0.12, 1)
	# 竖招牌：白底、青梅两色
	at(Vector3(9.9, 0, 0), 0.0, func() -> void:
		bx("enamel", -0.75, 0.75, 4.5, h + 3.6, 0.0, 0.7, Color("#2E8B7A"))
		bx("lamp", -0.66, 0.66, 4.7, h + 3.4, 0.7, 0.74, Color("#f6fff8"))
		for k in 4:
			words("河畔广场"[k], Vector3(0, h + 2.5 - k * 1.9, 0.76), 0.0130, Color("#D9485F"), 120.0).shaded = false
		for s: float in [-1.0, 1.0]:
			bx("lamp", s * 0.75 - 0.03, s * 0.75 + 0.03, 4.6, h + 3.5, 0.66, 0.78, Color("#ff8fa0")))
	# 门厅：两层挑高，扶梯斜着上去，吊着彩带
	bx("hall_up", -3.6, 3.6, 0.0, 4.0, -4.0, -3.95)
	for s: float in [-1.0, 1.0]:
		bx("hall_up", s * 3.6 - 0.03, s * 3.6 + 0.03, 0.0, 4.0, -4.0, -0.2)
	bx("lime", -3.6, 3.6, 3.95, 4.0, -4.0, -0.2)
	slab_box(-3.6, 3.6, -4.0, 0.3, Color("#e9dfcc"))
	at(Vector3(0.6, 0, -2.9), 0.0, func() -> void:
		for z: float in [-0.55, 0.55]:
			prism([Vector2(-2.6, 0.0), Vector2(-1.9, 0.0), Vector2(2.9, 3.3), Vector2(2.9, 4.0), Vector2(2.2, 4.0), Vector2(-2.6, 0.75)], z - 0.03, z + 0.03, Color("#cfe6e6"), Transform3D.IDENTITY, "enamel")
			rod([Vector3(-2.75, 0.82, z), Vector3(-2.0, 0.95, z), Vector3(2.2, 3.95, z)], 0.045, Color("#23202a"), 6)
		for k in 16:
			bx("metal", -2.2 + k * 0.30, -1.90 + k * 0.30, 0.0 + k * 0.215, 0.20 + k * 0.215, -0.5, 0.5))
	for k in 5:
		rod([Vector3(-3.0 + k * 1.5, 3.95, -1.6), Vector3(-3.0 + k * 1.5, 3.2, -1.6)], 0.01, IRON, 3)
		ell(Vector3(-3.0 + k * 1.5, 3.05, -1.6), Vector3.ONE * 0.17, [Color("#ff8fa0"), Color("#ffe08a"), Color("#8fe0d0")][k % 3], 8, 6, "lamp")
	_add_lamp(Vector3(0, 3.3, -0.8), Color(1.0, 0.92, 0.78), 9.0, 1.7, 0.9)
	# 转门
	at(Vector3(0, 0, -0.4), 0.3, func() -> void:
		cyl("shiny", Vector3(0, 2.7, 0), 1.25, 1.25, 0.3, 20, Color("#c9ced0"))
		cyl("shiny", Vector3.ZERO, 1.25, 1.25, 0.03, 20, Color("#a9aeb2"))
		for k in 4:
			at(Vector3.ZERO, PI * 0.5 * k, func() -> void:
				for e: Array in [[0.0, 0.05, 0.05, 2.7], [1.10, 1.18, 0.05, 2.7], [0.0, 1.18, 0.05, 0.16], [0.0, 1.18, 2.6, 2.7], [0.0, 1.18, 1.05, 1.11]]:
					bx("shiny", e[0], e[1], e[2], e[3], -0.025, 0.025, Color("#d9dee0"))))
	for s: float in [-1.0, 1.0]:
		for x: float in [1.4, 3.55]:
			bx("shiny", s * x - 0.05, s * x + 0.05, 0.0, 4.0, -0.2, -0.1, Color("#c9ced0"))
		bx("shiny", minf(s * 1.4, s * 3.55), maxf(s * 1.4, s * 3.55), 2.7, 2.8, -0.2, -0.1, Color("#c9ced0"))
	solid(-3.5, -1.45, -0.3, 0.05, 3.0)
	solid(1.45, 3.5, -0.3, 0.05, 3.0)
	# 左边一间炸鸡汉堡，右边大头贴
	for q: Array in [[-7.4, Color("#e0483a"), Color("#ffd75a"), "汉 堡 炸 鸡"], [7.4, Color("#8a5fc0"), Color("#ffe3f0"), "大 头 贴"]]:
		var cx: float = q[0]
		bx("hall_up", cx - 2.8, cx + 2.8, 0.4, 3.3, -2.0, -1.95)
		bx("lime", cx - 2.8, cx + 2.8, 3.24, 3.3, -2.0, -0.2)
		bx("flat", cx - 2.8, cx + 2.8, 0.4, 0.46, -2.0, 0.0, Color("#c9b8a0"))
		bx("metro_lit", cx - 2.9, cx + 2.9, 3.30, 4.0, 0.02, 0.10, q[1])
		words(q[3], Vector3(cx, 3.65, 0.12), 0.0096, q[2], 70.0).shaded = false
		for k in 4:
			bx("enamel", cx - 2.84 + k * 1.87, cx - 2.76 + k * 1.87, 0.3, 3.3, -0.12, 0.02, white)
		bx("enamel", cx - 2.84, cx + 2.84, 0.3, 0.45, -0.12, 0.08, white)
		_add_lamp(Vector3(cx, 2.6, 0.3), Color(1.0, 0.90, 0.72), 6.5, 1.4, 0.7)
	for k in 3:      # 汉堡店：桌椅、墙上的灯箱菜单
		_table(Vector3(-9.2 + k * 1.8, 0.46, -1.1), 0.0)
		bx("lamp", -9.6 + k * 1.6, -8.2 + k * 1.6, 2.2, 3.0, -1.94, -1.90, [Color("#ffe08a"), Color("#ffb89a"), Color("#fff0c8")][k])
		at(Vector3(-8.9 + k * 1.6, 2.5, -1.88), 0.0, func() -> void:
			prism(arc(0, 0.02, 0.28, 0.24, 12), 0.0, 0.01, Color("#d98a3a"), Transform3D.IDENTITY, "flat")
			bx("flat", -0.30, 0.30, -0.06, 0.02, 0.0, 0.012, Color("#5fae5a"))
			bx("flat", -0.28, 0.28, -0.14, -0.06, 0.0, 0.012, Color("#7a4030"))
			bx("flat", -0.27, 0.27, -0.26, -0.14, 0.0, 0.012, Color("#d98a3a")))
	for k in 3:      # 大头贴机子：布帘子、满墙小照片
		at(Vector3(5.6 + k * 1.75, 0.46, -1.35), 0.0, func() -> void:
			var c: Color = [Color("#f7a8bf"), Color("#a8d8f0"), Color("#ffe08a")][k]
			bx("enamel", -0.65, 0.65, 0.0, 2.1, -0.45, 0.45, c)
			bx("lamp", -0.58, 0.58, 1.75, 2.05, 0.45, 0.48, Color("#fffbe8"))
			for q in 5:
				bx("flat", -0.60 + q * 0.13, -0.49 + q * 0.13, 0.35, 1.7, 0.45, 0.47 + 0.02 * (q % 2), [Color("#d9485f"), Color("#2E8B7A"), Color("#8a5fc0")][k])
			for q in 9:
				bx("flat", 0.12 + (q % 3) * 0.16, 0.25 + (q % 3) * 0.16, 0.9 + (q / 3) * 0.22, 1.07 + (q / 3) * 0.22, 0.45, 0.46, [Color("#fff6df"), Color("#8fe0d0"), Color("#ffc0cc")][(q + k) % 3]))
	era_only(["mil"], _mall_opening)
	era_only(["now"], _mall_square)


## 现在的商场门口：两根亮着的柱子、两只带座的花池，扫码就走的单车排成一排
func _mall_square() -> void:
	_lit_mats()
	for s: float in [-1.0, 1.0]:
		at(Vector3(s * 3.7, 0, 2.55), 0.0, func() -> void:
			bx("c", -0.34, 0.34, 0.0, 3.5, -0.34, 0.34, Color("#3a4150"))
			for i in 4:
				at(Vector3.ZERO, PI * 0.5 * i, func() -> void:
					bx("metro_lit", -0.28, 0.28, 0.5, 3.3, 0.34, 0.35, Color("#3fae9e") if s < 0.0 else Color("#e06a82"))
					if i % 2 == 0:
						words("青" if s < 0.0 else "梅", Vector3(0, 2.6, 0.37), 0.0072, Color("#fffaf0"), 40.0).shaded = false)
			halo(Vector3(0, 2.0, 0), 1.3, Color(0.5, 0.95, 0.85) if s < 0.0 else Color(1.0, 0.6, 0.7), 0.4)
			solid(-0.5, 0.5, -0.5, 0.5, 3.6))
		at(Vector3(s * 5.6, 0, 0.85), 0.0, func() -> void:
			bx("stone", -1.0, 1.0, 0.0, 0.42, -0.30, 0.30)
			bx("bank_grass", -0.9, 0.9, 0.42, 0.72, -0.22, 0.10)
			for k in 7:
				ell(Vector3(-0.8 + k * 0.27, 0.76, -0.06), Vector3.ONE * 0.09, [Color("#e0566a"), Color("#f4eee1")][k % 2], 6, 4, "enamel")
			solid(-1.0, 1.0, -0.30, 0.30, 0.8))


## 千禧：刚开业，充气拱门、两边的花篮
func _mall_opening() -> void:
	at(Vector3(0, 0, 2.55), 0.0, func() -> void:
		var pts: Array = []
		for k in 17:
			var a := PI * k / 16.0
			pts.append(Vector3(cos(a) * 3.7, 0.5 + sin(a) * 4.0, 0))
		for k in 16:
			rod([pts[k], pts[k + 1]], 0.46, [Color("#d9485f"), Color("#f0b93a"), Color("#2E8B7A"), Color("#4c8fc0")][k % 4], 10)
		for s: float in [-1.0, 1.0]:
			ell(Vector3(s * 3.7, 0.30, 0), Vector3(0.62, 0.36, 0.62), Color("#d9485f"), 12, 8, "enamel")
			solid(s * 3.7 - 0.6, s * 3.7 + 0.6, -0.6, 0.6, 3.6)
		bx("flat", -1.9, 1.9, 4.95, 5.75, 0.40, 0.44, Color("#c9352c"))
		words("开 业 大 吉", Vector3(0, 5.35, 0.46), 0.0092, Color("#ffe9a8"), 80.0))
	for s: float in [-1.0, 1.0]:      # 花篮
		for k in 2:
			at(Vector3(s * (4.9 + k * 1.1), 0, 0.75), 0.0, func() -> void:
				for q: float in [-1.0, 1.0]:
					rod([Vector3(q * 0.30, 0, 0.12), Vector3(0, 1.3, 0)], 0.018, WOOD_L, 4)
				for q in 9:
					var a := TAU * q / 9.0
					ell(Vector3(cos(a) * 0.28, 1.15 + sin(a) * 0.28, 0.06), Vector3.ONE * 0.11, [Color("#e0566a"), Color("#f0b93a"), Color("#f4eee1")][q % 3], 6, 4, "enamel")
				ell(Vector3(0, 1.15, 0.08), Vector3.ONE * 0.16, Color("#d9485f"), 8, 6, "enamel")
				bx("flat", -0.10, 0.10, 0.25, 0.85, 0.10, 0.11, Color("#c9352c"))
				solid(-0.3, 0.3, -0.15, 0.25, 1.2))


## 一块铺在地上的板（薄盒子，不压住街面）
func slab_box(x0: float, x1: float, z0: float, z1: float, col: Color) -> void:
	bx("flat", x0, x1, 0.0, 0.05, z0, z1, col)


## 大灯箱广告。0 青梅汽水、1 随身听
func _billboard(x: float, y: float, w: float, h: float, z: float, which: int) -> void:
	var x0 := x - w * 0.5
	var y0 := y - h * 0.5
	bx("c", x0 - 0.12, x0 + w + 0.12, y0 - 0.12, y0 + h + 0.12, z - 0.06, z + 0.04, Color("#3a3f4a"))
	var screen := now()      # 现在是一块大屏，自己亮
	var sheet: String = "metro_lit" if screen else "flat"
	_lit_mats()
	var layer := func(poly: Array, lift: float, col: Color) -> void:
		prism(poly, z + lift, z + lift + 0.012, col, Transform3D.IDENTITY, sheet)
	match which:
		0:
			bx(sheet, x0, x0 + w, y0, y0 + h, z + 0.04, z + 0.05, Color("#8fd6c0"))
			layer.call([Vector2(x0, y0), Vector2(x0 + w * 0.62, y0), Vector2(x0 + w * 0.40, y0 + h), Vector2(x0, y0 + h)], 0.055, Color("#f6e6b8"))
			for k in 12:
				var px := x0 + w * (0.52 + 0.04 * ((k * 5) % 12))
				layer.call(arc(px, y0 + h * (0.08 + 0.075 * k), 0.07 + 0.03 * (k % 3), 0.07 + 0.03 * (k % 3), 9, 0.0, TAU - 0.6), 0.07, Color("#e8fff6"))
			# 瓶子
			var c := x0 + w * 0.74
			layer.call([Vector2(c - 0.46, y0 + 0.25), Vector2(c + 0.46, y0 + 0.25), Vector2(c + 0.46, y0 + h * 0.56), Vector2(c + 0.18, y0 + h * 0.74), Vector2(c + 0.18, y0 + h * 0.90), Vector2(c - 0.18, y0 + h * 0.90), Vector2(c - 0.18, y0 + h * 0.74), Vector2(c - 0.46, y0 + h * 0.56)], 0.09, Color("#3f9a72"))
			layer.call([Vector2(c - 0.46, y0 + h * 0.20), Vector2(c + 0.46, y0 + h * 0.20), Vector2(c + 0.46, y0 + h * 0.46), Vector2(c - 0.46, y0 + h * 0.46)], 0.11, Color("#fff6df"))
			layer.call(arc(c - 0.13, y0 + h * 0.33, 0.19, 0.19, 14, 0.0, TAU - 0.4), 0.13, Color("#7fc06a"))
			layer.call(arc(c + 0.14, y0 + h * 0.31, 0.19, 0.19, 14, 0.0, TAU - 0.4), 0.15, Color("#d9485f"))
			layer.call([Vector2(c - 0.24, y0 + h * 0.90), Vector2(c + 0.24, y0 + h * 0.90), Vector2(c + 0.24, y0 + h * 0.95), Vector2(c - 0.24, y0 + h * 0.95)], 0.11, Color("#c9ced0"))
			_head(x0 + w * 0.13, y0 + h * 0.34, z + 0.09, h * 0.125, "short", Color("#2E8B7A"), Color("#f0c09a"), 8.0)
			_head(x0 + w * 0.35, y0 + h * 0.30, z + 0.18, h * 0.115, "bob", Color("#D9485F"), Color("#f4cba8"), 8.0)
			words("青梅汽水", Vector3(x0 + w * 0.25, y0 + h * 0.80, z + 0.10), 0.0150, Color("#c9352c"), 110.0)
			words("一口回到小时候", Vector3(x0 + w * 0.25, y0 + h * 0.62, z + 0.10), 0.0060, Color("#2f6f62"), 70.0)
		1:
			bx(sheet, x0, x0 + w, y0, y0 + h, z + 0.04, z + 0.05, Color("#5a4a8a"))
			for k in 6:
				var bar := 0.5 + 1.5 * absf(sin(k * 1.7 + 0.6))
				bx(sheet, x0 + 0.3 + k * 0.42, x0 + 0.60 + k * 0.42, y0 + 0.3, y0 + 0.3 + bar, z + 0.055, z + 0.065, [Color("#f0b93a"), Color("#ff7f9a"), Color("#7fe0d0")][k % 3])
			_head(x0 + w * 0.68, y0 + h * 0.52, z + 0.08, h * 0.19, "bob", Color("#f0b93a"), Color("#f4cba8"), 8.0)
			for s: float in [-1.0, 1.0]:
				layer.call(arc(x0 + w * 0.68 + s * h * 0.20, y0 + h * 0.52, 0.17, 0.26, 12, 0.0, TAU - 0.5), 0.18, Color("#23202a"))
			words("随身听", Vector3(x0 + w * 0.27, y0 + h * 0.80, z + 0.10), 0.0125, Color("#fff3d0"), 100.0)
	if screen:
		halo(Vector3(x, y, z + 0.9), h * 0.72, Color(0.62, 0.90, 0.86) if which == 0 else Color(0.72, 0.62, 1.0), 0.45)
		return
	for k in 3:
		var lx := x0 + w * (k + 0.5) / 3.0
		rod([Vector3(lx, y0 + h + 0.1, z), Vector3(lx, y0 + h + 0.35, z + 0.7)], 0.02, IRON, 4)
		cyl("enamel", Vector3(lx, y0 + h + 0.22, z + 0.72), 0.14, 0.05, 0.14, 8, Color("#3a3f4a"))


# ---------------------------------------------------------------- 影院街

## 红白双层巴士，停在站上
func _double_bus() -> void:
	at(pt([23.4, -38.5]), 0.0, func() -> void:      # 车头朝东，门在南边（+Z）
		var L := 4.3
		var W := 1.2
		bx("enamel", -L, L, 0.42, 2.05, -W, W, Color("#c9352c"))
		bx("enamel", -L, L, 2.05, 2.40, -W - 0.02, W + 0.02, Color("#f2e6cc"))
		bx("enamel", -L + 0.06, L - 0.06, 2.40, 3.05, -W, W, Color("#c9352c"))
		bx("enamel", -L + 0.10, L - 0.10, 3.05, 4.05, -W + 0.03, W - 0.03, Color("#f2e6cc"))
		bx("enamel", -L + 0.2, L - 0.2, 4.05, 4.15, -W + 0.1, W - 0.1, Color("#d9cdb4"))
		for s: float in [-1.0, 1.0]:
			at(Vector3(0, 0, s * W), 0.0 if s > 0.0 else PI, func() -> void:
				for k in 7:
					var x := -3.95 + k * 1.14
					if not (s > 0.0 and k in [5, 2]):
						bx("glass", x, x + 0.96, 1.22, 1.98, 0.0, 0.015, Color(0.13 * k, 0.4, 0.9))
					bx("glass", x, x + 0.96, 3.14, 3.88, -0.03, -0.005, Color(0.11 * k, 0.7, 0.9))
				if s > 0.0:
					for x: float in [1.75, -1.67]:      # 车门：折着，开着，里头亮
						bx("hall_up", x, x + 0.96, 0.46, 2.0, 0.0, 0.012)
						bx("enamel", x - 0.03, x + 0.10, 0.44, 2.02, 0.0, 0.20, Color("#f2e6cc"))
						bx("enamel", x + 0.86, x + 0.99, 0.44, 2.02, 0.0, 0.20, Color("#f2e6cc"))
						bx("metal", x + 0.1, x + 0.86, 0.40, 0.46, 0.0, 0.22)
				bx("flat", -1.0, 1.2, 2.48, 2.98, 0.0, 0.02, Color("#2E8B7A"))
				words("青 梅 汽 水", Vector3(0.1, 2.73, 0.03), 0.0060, Color("#fff3d0"), 45.0)
				for x: float in [-2.75, 2.95]:
					prism(arc(x, 0.46, 0.50, 0.50, 16, 0.0, TAU - 0.38), 0.0, 0.03, Color("#2b2730"), Transform3D.IDENTITY, "enamel")
					prism(arc(x, 0.46, 0.24, 0.24, 12, 0.0, TAU - 0.5), 0.03, 0.06, Color("#c9ced0"), Transform3D.IDENTITY, "shiny"))
		at(Vector3(L, 0, 0), PI * 0.5, func() -> void:      # 车头
			bx("glass", -1.05, 1.05, 1.15, 2.0, 0.0, 0.02, Color(0.4, 0.3, 0.95))
			bx("glass", -1.02, 1.02, 3.10, 3.90, -0.10, -0.08, Color(0.8, 0.6, 0.95))
			bx("lamp", -0.8, 0.8, 2.44, 2.96, -0.06, 0.02, Color("#fff0b8"))
			words("4 路  火车站", Vector3(0, 2.70, 0.04), 0.0052, Color("#33292c"), 45.0).shaded = false
			for s: float in [-1.0, 1.0]:
				cyl("lamp", Vector3(s * 0.82, 0.72, 0.02), 0.13, 0.13, 0.04, 10, Color("#fff6dc"))
			bx("shiny", -1.15, 1.15, 0.38, 0.52, 0.0, 0.08, Color("#c9ced0")))
		at(Vector3(-L, 0, 0), -PI * 0.5, func() -> void:
			bx("glass", -0.8, 0.8, 3.2, 3.85, -0.10, -0.08, Color(0.2, 0.6, 0.9))
			bx("enamel", -0.9, 0.9, 0.9, 1.9, 0.0, 0.02, Color("#a82a24"))
			for s: float in [-1.0, 1.0]:
				bx("lamp", s * 0.95 - 0.1, s * 0.95 + 0.1, 0.7, 0.9, 0.0, 0.03, Color("#ff7a5a")))
		solid(-L - 0.05, L + 0.05, -W - 0.05, W + 0.05, 4.0))


func _cinema_street() -> void:
	var north := [[19.25, -36.85], [33.75, -36.85]]
	by(north[0], north[1], 11.0, [30, -40], func() -> void: _bus_stop("百货大楼", "4 路  双层", "学校街  百货大楼  火车站"))
	by(north[0], north[1], 7.2, [26, -40], func() -> void:
		_climb(Vector3(0.0, 2.3, 0.10), 1.6, 0.6, 110)
		_climb(Vector3(0.2, 2.9, -0.02), 1.9, 0.24, 70))
	by(north[0], north[1], 2.4, [22, -40], func() -> void: _film_posters())
	# 东头的墙：墙头上一块青梅汽水的大广告
	by([54.71, -44.7], [63.25, -46.64], 4.2, [58, -40], func() -> void:
		for s: float in [-2.6, 0.0, 2.6]:
			rod([Vector3(s, 0.0, -0.2), Vector3(s, 6.4, -0.2)], 0.07, IRON, 5)
		at(Vector3.ZERO, 0.0, func() -> void: _billboard(0.0, 4.95, 6.4, 3.1, -0.05, 0)))
	by([50.61, -45.01], [54.61, -44.7], 2.0, [52, -40], func() -> void:
		prop("vending", Vector3(-0.9, 0, 0.45), 0.0, 1.0)
		solid(-1.4, -0.4, 0.0, 0.9, 1.9)
		_climb(Vector3(0.9, 2.3, 0.10), 0.9, 0.5, 60))
	by([54.71, -44.7], [63.25, -46.64], 1.6, [56, -40], func() -> void: _say(0.0, "文明礼貌", Color("#b3483c"), 2.4))
	by([59.21, -36.19], [67.02, -37.96], 2.6, [60, -40], func() -> void:
		_climb(Vector3(0.0, 2.2, 0.10), 1.6, 0.7, 110)
		_climb(Vector3(0.2, 2.9, -0.02), 1.9, 0.24, 70))
	# 路面：斑马线、井盖、两边的马路牙子
	small(func() -> void:
		for k in 8:
			bx("chalk", 34.2 + 0.0, 36.6, 0.0, 0.018, 38.0 + k * 1.0, 38.5 + k * 1.0, CHALK))
	slab("walk", PackedVector2Array([Vector2(23.6, -47.0), Vector2(50.5, -47.0), Vector2(50.5, -45.0), Vector2(23.6, -45.0)]), 0.014)
	slab("walk", PackedVector2Array([Vector2(37.0, -38.4), Vector2(59.0, -38.4), Vector2(59.0, -34.4), Vector2(37.0, -34.4)]), 0.014)
	for q: Array in [[27.4, -45.2], [40.8, -45.2], [52.0, -38.9], [38.0, -38.9]]:
		_pearl_lamp(pt(q))
	_manhole([32.0, -42.0])
	_manhole([55.0, -41.6])
	# 一辆黄面的靠边等活
	at(pt([59.6, -44.0]), 0.12, func() -> void:
		if era == "now":      # 黄面的早没了，车位上是一排扫码的单车
			for k in 6:
				_bike_plain(Vector3(-1.7 + k * 0.68, 0, 0.0), PI * 0.5 - 0.2, SHARED)
		else:
			prop("miandi", Vector3.ZERO, 0.0, 1.0)
		solid(-2.0, 2.0, -0.95, 0.95, 1.8))
	# 横在街上的电线和彩旗
	_bunting(pt([33.4, -36.8], 5.6), pt([33.0, -47.0], 8.4), 0.7)
	_bunting(pt([41.0, -34.5], pick({"old": 4.2, "mil": 8.0})), pt([40.0, -47.0], 8.4), 0.9)
	_bunting(pt([19.4, -36.8], 5.2), pt([24.6, -47.4], 8.4), 0.7)


# ---------------------------------------------------------------- 冰场巷

func _rink_lane() -> void:
	# 东墙是百货的侧面，西墙是影院：一条窄巷，全靠旱冰场那块灯牌
	by([23.15, -54.0], [23.15, -46.25], 2.6, [21, -50], func() -> void: _film_posters())
	by([23.15, -54.0], [23.15, -46.25], 6.0, [21, -50], func() -> void:
		_climb(Vector3(0.0, 2.3, 0.10), 1.2, 0.6, 90)
		_climb(Vector3(0.1, 2.9, -0.02), 1.5, 0.24, 60))
	by([23.15, -63.5], [23.15, -50.0], 8.6, [21, -56], func() -> void:      # 正对着旱冰场：满墙涂画
		bx("lime", -2.4, 2.4, 0.5, 2.6, 0.0, 0.012)
		var z := 0.014
		for q: Array in [[-1.5, 1.5, 0.75, Color("#3f9a9e")], [0.2, 1.7, 0.65, Color("#f0b93a")], [1.5, 1.35, 0.70, Color("#d9485f")]]:
			prism(arc(q[0], q[1], q[2], q[2], 18, 0.0, TAU - 0.35), z, z + 0.004, q[3], Transform3D.IDENTITY, "flat")
		for k in 5:
			rod([Vector3(-2.3, 0.75 + k * 0.10, 0.03), Vector3(-0.6, 0.95 + k * 0.12, 0.03), Vector3(0.8, 0.7 + k * 0.10, 0.03), Vector3(2.3, 1.0 + k * 0.12, 0.03)], 0.022, [Color("#8a5fc0"), Color("#d9485f"), Color("#f0b93a"), Color("#2E8B7A"), Color("#4c8fc0")][k], 4)
		words("飞 起 来", Vector3(0.2, 1.75, 0.045), 0.0145, Color("#fff6df"), 45.0))
	by([23.15, -63.5], [23.15, -50.0], 3.2, [21, -60], func() -> void:
		_lamp_shade(Vector3(0, 2.45, 0), 0.0)
		for k in 3:
			_bike_plain(Vector3(-1.2 + k * 0.9, 0, 0.62), PI * 0.5 - 0.22, [Color("#c9473c"), Color("#2b2f38"), Color("#3f9a9e")][k], k == 1)
		solid(-1.7, 1.2, 0.0, 1.2, 1.0))
	by([18.85, -63.75], [18.85, -58.25], 2.6, [21, -60], func() -> void:
		_climb(Vector3(0.0, 2.2, 0.10), 1.4, 0.7, 100)
		_climb(Vector3(0.1, 2.9, -0.02), 1.6, 0.24, 60)
		small(func() -> void: prop("crates", Vector3(0.9, 0, 0.35), 0.0, 0.9)))
	by([18.85, -51.75], [18.85, -47.75], 2.0, [21, -50], func() -> void:      # 巷口的箭头灯牌，往里指
		bx("c", -1.5, 1.5, 1.25, 2.35, 0.0, 0.08, Color("#2a2733"))
		words("旱冰场", Vector3(0.25, 1.95, 0.10), 0.0078, Color("#bff4ff"), 45.0).shaded = false
		words("滑一场 一块五", Vector3(0.25, 1.5, 0.10), 0.0036, Color("#ffe27a"), 30.0).shaded = false
		for k in 3:
			prism([Vector2(-0.75 - k * 0.22, 1.5), Vector2(-0.95 - k * 0.22, 1.8), Vector2(-0.75 - k * 0.22, 2.1), Vector2(-0.68 - k * 0.22, 2.1), Vector2(-0.88 - k * 0.22, 1.8), Vector2(-0.68 - k * 0.22, 1.5)], 0.08, 0.10, Color("#ff7f9a"), Transform3D.IDENTITY, "lamp")
		_add_lamp(Vector3(0, 2.0, 0.9), Color(0.55, 0.80, 1.0), 5.5, 1.3, 0.4)
		halo(Vector3(0, 1.8, 0.4), 1.4, Color("#5fd0ff"), 0.4))
	_bunting(pt([18.85, -58.0], 3.4), pt([23.15, -54.0], 4.4), 0.4)
