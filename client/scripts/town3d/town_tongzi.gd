extends "res://scripts/town3d/town_factory.gd"
## 第 6 块的中段（docs/TOWN3D.md）：筒子楼、楼北的院子、楼西的夹道、站前路。四层一条走廊，一层八家，窗台上各过各的日子。

const TZ_X := 125.75      ## 楼正中（平面图 x）
const TZ_Y := 42.25
const TZ_F := 4.75        ## 楼半深
const BAYS: Array[float] = [2.35, 5.45, 8.55, 11.75]


func tongzi() -> void:
	_tongzi_block()
	_tongzi_yard()
	_tongzi_lane()
	_station_road()


# ---------------------------------------------------------------- 楼

func _tongzi_block() -> void:
	var o := lot_of("筒子楼")
	var l: float = o.long
	var h: float = o.h
	at(pt([TZ_X, TZ_Y]), PI, func() -> void:      # 这里头 +Z 朝北，是有楼门的那面
		side(l, TZ_F * 2.0, 0, func(w: float) -> void:
			var it: Array = [["gap", -0.9 - 0.25, 0.0, 1.8, 2.8], ["pipe", -7.0], ["pipe", 10.15], ["ivy", -12.6, 2.6, 1.0, 2.6, 130], ["ivy", -12.9, 6.0, 0.6, 1.6, 50]]
			for f in 3:
				it.append(["gap", -0.9, 3.75 + f * 3.1, 1.3, 1.7])
			it += _tongzi_holes()
			face(w, h, "redbrick", it, true, false)
			_tongzi_windows(0)
			for f in 3:      # 楼梯间：花格砖
				var y := 3.75 + f * 3.1
				bx("glow", -0.9, 0.4, y, y + 1.7, -0.30, -0.28, Color("#8a7a62"))
				bx("stone", -1.0, 0.5, y - 0.10, y, -0.05, 0.08)
				for i in 5:
					for j in 6:
						var c := Vector3(-0.77 + i * 0.26, y + 0.14 + j * 0.284, -0.13)
						r(c, Vector3(0.035, 0.34, 0.16), 0.0, 0.0, 0.74, Color("#c9bda4"))
						r(c, Vector3(0.035, 0.34, 0.16), 0.0, 0.0, -0.74, Color("#c9bda4"))
			_tongzi_bands(w, h)
			# 雨搭沿上一颗红五星
			prism([Vector2(-0.25, 3.66), Vector2(-0.16, 3.46), Vector2(0.04, 3.46), Vector2(-0.10, 3.33), Vector2(-0.05, 3.13), Vector2(-0.25, 3.25), Vector2(-0.45, 3.13), Vector2(-0.40, 3.33), Vector2(-0.54, 3.46), Vector2(-0.34, 3.46)], 1.30, 1.38, Color("#d8352c"), Transform3D.IDENTITY, "enamel"))
		at(Vector3(-0.25 - DOOR3, 0, 0), 0.0, func() -> void: _entry(TZ_F, "7 号楼", false))
		side(l, TZ_F * 2.0, 2, func(w: float) -> void:
			var it: Array = [["pipe", -7.0], ["pipe", 7.0], ["pipe", 0.2], ["ivy", 12.4, 2.8, 1.2, 2.8, 150]]
			it += _tongzi_holes()
			face(w, h, "redbrick", it, true, false)
			_tongzi_windows(5)
			_tongzi_bands(w, h))
		for i: int in [1, 3]:
			side(l, TZ_F * 2.0, i, func(w: float) -> void:
				var it: Array = [["ivy", -2.9 if i == 1 else 3.0, 2.6, 1.3, 2.6, 160], ["ivy", -3.2 if i == 1 else 3.3, 6.2, 0.8, 2.0, 80]]
				for f in 4:      # 走廊尽头一扇窗
					it.append(["gap", -0.55, 1.1 + f * 3.1, 1.1, 1.6])
				face(w, h, "redbrick", it, true, false)
				for f in 4:
					_zx_sash(0.0, 1.1 + f * 3.1, 1.1, 1.6, [GREEN, BLUE][f % 2], 2 if f == 1 else 0)
					bx("stone", -0.65, 0.65, 0.99 + f * 3.1, 1.1 + f * 3.1, -0.02, 0.12)
				_tongzi_bands(w, h)
				if i == 1:
					bx("lime", 1.15, 3.75, 4.6, 9.4, 0.0, 0.012)
					for k in 4:
						words("团结友爱"[k], Vector3(2.45, 8.75 - k * 1.16, 0.02), 0.0200, Color("#b3483c"), 90.0))
		var x0 := -l * 0.5 + 0.26
		var x1 := l * 0.5 - 0.26
		bx("cellar", x0, -1.55, 0.0, h - 0.04, -TZ_F + 0.26, TZ_F - 0.31)
		bx("cellar", 1.05, x1, 0.0, h - 0.04, -TZ_F + 0.26, TZ_F - 0.31)
		bx("cellar", -1.55, 1.05, 0.0, h - 0.04, -TZ_F + 0.26, TZ_F - 4.1)
		bx("cellar", -1.55, 1.05, 3.05, h - 0.04, TZ_F - 4.1, TZ_F - 0.32)
		_tongzi_roof(l, h))


func _tongzi_holes() -> Array:
	var out: Array = []
	for f in 4:
		for s: float in [-1.0, 1.0]:
			for x: float in BAYS:
				out.append(["gap", s * x - 0.78, 1.0 + f * 3.1, 1.56, 1.55])
	return out


func _tongzi_bands(w: float, h: float) -> void:
	for k in 3:
		bx("stone", -w * 0.5, w * 0.5, 3.0 + k * 3.1, 3.14 + k * 3.1, 0.0, 0.06)
	bx("concrete", -w * 0.5 - 0.12, w * 0.5 + 0.12, h - 0.26, h, 0.0, 0.30)
	bx("redbrick", -w * 0.5, w * 0.5, h, h + 0.55, -0.24, 0.0)
	bx("stone", -w * 0.5 - 0.04, w * 0.5 + 0.04, h + 0.55, h + 0.63, -0.28, 0.04)


## 三十二扇窗。八样过法轮着来，一扇挨一扇不重样
func _tongzi_windows(shift: int) -> void:
	for f in 4:
		for j in 8:
			var x: float = BAYS[j - 4] if j > 3 else -BAYS[3 - j]
			var y := 1.0 + f * 3.1
			var k := j * 3 + f * 5 + shift
			_zx_sash(x, y, 1.56, 1.55, FRAMES[(j + f * 2) % 4], 2 if k % 5 == 1 else 0)
			bx("stone", x - 0.90, x + 0.90, y - 0.10, y, -0.02, 0.14)
			bx("stone", x - 0.88, x + 0.88, y + 1.55, y + 1.68, -0.02, 0.04)
			match k % 8:
				0:      # 铁架子上一排花
					for s: float in [-0.75, 0.75]:
						rod([Vector3(x + s, y - 0.05, 0.02), Vector3(x + s, y - 0.05, 0.46), Vector3(x + s, y + 0.22, 0.46), Vector3(x + s, y + 0.22, 0.02)], 0.014, Color("#5c7a72"), 4)
					rod([Vector3(x - 0.75, y + 0.22, 0.46), Vector3(x + 0.75, y + 0.22, 0.46)], 0.014, Color("#5c7a72"), 4)
					bx("wood", x - 0.76, x + 0.76, y - 0.07, y - 0.04, 0.02, 0.46)
					if f == 0:
						small(func() -> void: prop("pots_row", Vector3(x, y - 0.04, 0.26), 0.0, 0.85))
					else:      # 楼上的花盆一排三百来面：道具库那排将近九千，抬头看是一个样
						_sill_pots(Vector3(x, y - 0.04, 0.24), k)
				1, 6:      # 一根竹竿挑出来，晾着一家的衣裳
					for s: float in [-0.9, 0.9]:
						rod([Vector3(x + s, y + 1.72, 0.0), Vector3(x + s, y + 1.78, 0.95)], 0.018, IRON, 4)
					var wear: Array = []
					var c0 := k % 5
					for q in 4:
						wear.append([0.28 + q * 0.50, 0.40, 0.62 + 0.14 * ((q + k) % 3), [Color("#e9e2d2"), Color("#4f8f80"), Color("#d9626f"), Color("#51617c"), Color("#e7c96a"), Color("#9fc3cc")][(q + c0) % 6], (q + k) % 3, ["shirt", "towel", "pants", "shirt"][(q + k) % 4]])
					rod([Vector3(x - 1.08, y + 1.80, 0.82), Vector3(x + 1.08, y + 1.80, 0.82)], 0.018, WOOD_L, 5)
					clothesline(Vector3(x - 1.02, y + 1.80, 0.82), Vector3(x + 1.02, y + 1.80, 0.82), wear, 0.0)
				2:      # 炉子烟筒从窗角伸出来
					_flue(x + 0.62, y + 1.15)
				3:      # 窗外钉只碗橱，凉着剩菜
					bx("wood", x - 0.62, x + 0.05, y - 0.02, y + 0.58, 0.02, 0.36)
					bx("flat", x - 0.56, x - 0.01, y + 0.05, y + 0.51, 0.36, 0.365, Color("#8fae9e"))
					bx("wood", x - 0.30, x - 0.27, y + 0.02, y + 0.55, 0.365, 0.375)
				4:      # 两辫子蒜、一串辣椒
					for q in 3:
						for t in 5:
							ell(Vector3(x + 0.90 + q * 0.11, y + 1.35 - t * 0.12, 0.06), Vector3(0.055, 0.065, 0.05), Color("#f0e6d2") if q < 2 else Color("#c9352c"), 6, 4)
				5:      # 遮阳的竹帘放下来半截
					bx("wood", x - 0.80, x + 0.80, y + 0.86, y + 1.60, 0.03, 0.05)
					for q in 6:
						bx("c", x - 0.80, x + 0.80, y + 0.90 + q * 0.12, y + 0.92 + q * 0.12, 0.05, 0.056, Color("#8a6a3c"))
				7:      # 鸟笼、几根葱
					rod([Vector3(x + 0.55, y + 1.72, 0.0), Vector3(x + 0.55, y + 1.75, 0.55)], 0.014, IRON, 4)
					if f < 3:
						prop("bird_cage", Vector3(x + 0.55, y + 1.0, 0.5), 0.0, 0.9)


func _sill_pots(p: Vector3, seed: int) -> void:
	for q in 4:
		var c := p + Vector3(-0.54 + q * 0.36, 0, 0.02 * (q % 2))
		cyl("c", c, 0.075, 0.10, 0.16, 7, [Color("#b5623f"), Color("#a5573a"), Color("#e4ddcb"), Color("#b5623f")][(q + seed) % 4])
		ell(c + Vector3(0, 0.25, 0), Vector3(0.14, 0.13 + 0.03 * (q % 3), 0.13), [Color("#5f9a58"), Color("#4c8a52"), Color("#79ab57")][(q + seed) % 3], 7, 4)
		if (q + seed) % 3 != 1:
			for t in 3:
				ell(c + Vector3(-0.08 + t * 0.08, 0.34 + 0.03 * (t % 2), 0.09), Vector3.ONE * 0.042, [Color("#e2506a"), Color("#f2c14b"), Color("#f4eee1")][(q + seed) % 3], 5, 3)


## 楼顶：水箱、鸽子棚、天线、烟囱，晒着床单
func _tongzi_roof(l: float, h: float) -> void:
	bx("felt", -l * 0.5 + 0.2, l * 0.5 - 0.2, h - 0.03, h + 0.05, -TZ_F + 0.2, TZ_F - 0.2)
	bx("concrete", -2.0, 1.5, h, h + 2.3, -1.6, 2.4)
	bx("concrete", -2.2, 1.7, h + 2.3, h + 2.46, -1.8, 2.6)
	at(Vector3(-0.25, h, 2.4), 0.0, func() -> void:
		bx("enamel", -0.42, 0.42, 0.06, 2.0, 0.0, 0.04, PLUM))
	at(Vector3(7.6, h, -1.0), 0.0, func() -> void:      # 水箱
		for q: Array in [[-0.8, -0.8], [0.8, -0.8], [-0.8, 0.8], [0.8, 0.8]]:
			pole(Vector3(q[0], 0, q[1]), 0.07, 1.1, IRON, 0.07, 6)
		cyl("iron", Vector3(0, 1.1, 0), 1.25, 1.25, 1.5, 16, Color("#7f9a94"))
		cyl("iron", Vector3(0, 2.6, 0), 1.3, 0.2, 0.35, 16, Color("#6f8a84"))
		words("水", Vector3(0, 1.85, 1.27), 0.011, Color("#f4eee1"), 90.0))
	at(Vector3(-8.2, h, 0.6), 0.0, func() -> void:      # 鸽子棚
		bx("wood", -1.3, 1.3, 0.3, 1.7, -0.7, 0.5)
		quad(along("rooftile"), Vector3(-1.5, 1.68, 0.8), Vector3(1.5, 1.68, 0.8), Vector3(1.5, 2.1, -0.85), Vector3(-1.5, 2.1, -0.85), Vector3(0, 0.96, 0.25))
		for i in 4:
			for j in 2:
				bx("flat", -1.10 + i * 0.58, -0.72 + i * 0.58, 0.55 + j * 0.58, 0.92 + j * 0.58, 0.5, 0.505, Color("#3a2f2c"))
				bx("wood", -1.14 + i * 0.58, -0.68 + i * 0.58, 0.50 + j * 0.58, 0.54 + j * 0.58, 0.5, 0.68)
		for k in 7:
			_pigeon(Vector3(-1.2 + k * 0.42, 1.93, 0.1 - 0.06 * (k % 3)), k * 1.3, k % 3 == 0, Color("#9aa4ae") if k % 2 else Color("#e6e2d8")))
	for q: Array in [[-11.8, -2.0], [4.0, -2.6], [11.4, 1.4]]:
		bx("redbrick", float(q[0]) - 0.35, float(q[0]) + 0.35, h, h + 1.5, float(q[1]) - 0.35, float(q[1]) + 0.35)
		bx("stone", float(q[0]) - 0.42, float(q[0]) + 0.42, h + 1.5, h + 1.62, float(q[1]) - 0.42, float(q[1]) + 0.42)
	for q: Array in [[-4.6, 1.8, 3.4], [3.6, 2.2, 2.9], [10.0, -2.6, 3.7], [-12.4, 2.4, 2.8]]:      # 鱼骨天线
		var p := Vector3(q[0], h, q[1])
		rod([p, p + Vector3(0, q[2], 0)], 0.025, IRON, 4)
		rod([p + Vector3(-0.7, float(q[2]) - 0.1, 0), p + Vector3(0.7, float(q[2]) - 0.1, 0)], 0.014, IRON, 3)
		for k in 6:
			rod([p + Vector3(-0.65 + k * 0.26, float(q[2]) - 0.1, -0.34 + 0.03 * k), p + Vector3(-0.65 + k * 0.26, float(q[2]) - 0.1, 0.34 - 0.03 * k)], 0.010, IRON, 3)
	for x: float in [2.6, 6.4]:
		rod([Vector3(x, h, 3.0), Vector3(x, h + 2.2, 3.0)], 0.03, IRON, 4)
	clothesline(Vector3(2.6, h + 2.1, 3.0), Vector3(6.4, h + 2.1, 3.0), [[0.9, 1.3, 1.5, Color("#f0e6d2"), 3], [2.5, 1.3, 1.45, Color("#a9d2dc"), 1]], 0.06)


# ---------------------------------------------------------------- 院子

func _tongzi_yard() -> void:
	slab("walk", PackedVector2Array([Vector2(110.2, -55.6), Vector2(145.8, -55.6), Vector2(145.8, -47.1), Vector2(110.2, -47.1)]), 0.008)
	at(pt([118.5, 51.1]), 0.0, _sink)
	at(pt([133.0, 54.0]), 0.0, _brick_table)
	_quilts()
	# 煤炉：楼门口西边，一把壶、一摞蜂窝煤、一只小马扎
	_kettle_stove(pt([121.4, 47.6]))
	_briquettes(pt([120.5, 47.45]), 0.0, 5, 4)
	small(func() -> void:
		prop("stool", pt([123.05, 47.75]), 0.5))
	_coal_sheds()
	# 两棵老树，树底下砌一圈坐人
	for q: Array in [[128.4, 54.5, 8.2, 2.7], [111.7, 54.4, 7.6, 2.2]]:
		tree(pt([q[0], q[1]]), 3.5, q[2], q[3], "huai", 0.85)
		cyl("redbrick", pt([q[0], q[1]]), 0.85, 0.85, 0.34, 14)
		cyl("stone", pt([q[0], q[1]], 0.34), 0.92, 0.92, 0.07, 14)
		solids.append([pt([q[0], q[1]]), Vector2(0.8, 0.8), 0.0, 0.45])
	street_light(pt([136.2, 47.5]), PI, 4.6)
	drop_wire(pt([TZ_X + 2.0, 47.0], 9.6), pt([128.4, 54.5], 6.0), 0.3)
	# 楼根底下：停着的车、几盆花、一只小三轮
	at(pt([131.6, 47.3]), PI, func() -> void:
		for k in 4:
			_bike_plain(Vector3(-1.2 + k * 0.72, 0, 0.55), PI * 0.5 - 0.22, [Color("#2b2f38"), Color("#4c7391"), Color("#c9473c"), Color("#2f6f66")][k], k % 2 == 0)
		solid(-1.6, 1.4, 0.0, 1.2, 1.0))
	small(func() -> void:
		for q: Array in [[137.4, 47.35], [115.0, 47.4], [112.6, 47.4]]:
			at(pt(q), PI, func() -> void: prop("pots_row", Vector3(0, 0, 0.1), 0.0, 1.0)))
	# 墙上
	by([126.25, 55.8], [146.0, 55.8], 5.4, [133, 51], func() -> void: _say(0.0, "锻炼身体 保卫祖国", WORKS_RED, 4.6))
	by([110.0, 55.8], [117.0, 55.8], 4.9, [113, 51], func() -> void: _tz_board())
	by([110.0, 55.8], [110.0, 46.9], 3.0, [113, 51], func() -> void:
		_climb(Vector3(0.0, 1.6, 0.08), 2.2, 0.8, 130)
		_climb(Vector3(0.1, 2.35, -0.02), 2.4, 0.22, 80))
	by([146.0, 50.61], [146.0, 55.8], 2.6, [142, 51], func() -> void:
		_climb(Vector3(0.0, 1.6, 0.08), 1.7, 0.8, 110)
		_climb(Vector3(0.1, 2.35, -0.02), 1.9, 0.22, 60))


## 水池子：水磨石的长槽，两头砖墩，当中一根横管五个龙头；顶上搭一片石棉瓦，挂一盏灯
func _sink() -> void:
	for s: float in [-1.55, 1.55]:
		bx("redbrick", s - 0.14, s + 0.14, 0.0, 0.62, -0.42, 0.42)
	bx("redbrick", -0.14, 0.14, 0.0, 0.62, -0.42, 0.42)
	var tz := Color("#b9b6a8")
	bx("c", -1.9, 1.9, 0.60, 0.66, -0.50, 0.50, tz)
	for e: Array in [[-1.9, 1.9, -0.50, -0.40], [-1.9, 1.9, 0.40, 0.50], [-1.9, -1.8, -0.5, 0.5], [1.8, 1.9, -0.5, 0.5], [-0.05, 0.05, -0.4, 0.4]]:
		bx("c", e[0], e[1], 0.66, 0.92, e[2], e[3], tz.lightened(0.10))
	small(func() -> void:
		bx("flat", -1.8, 1.8, 0.661, 0.70, -0.40, 0.40, Color("#7fa6a8"))
		for k in 26:      # 水磨石里的石子
			var s := 1.0 if k % 2 else -1.0
			bx("flat", -1.85 + k * 0.142, -1.80 + k * 0.142, 0.69 + 0.035 * (k % 6), 0.72 + 0.035 * (k % 6), 0.498 * s, 0.503 * s, [Color("#6b7f7a"), Color("#a8604e"), Color("#f0ead8")][k % 3]))
	rod([Vector3(-1.6, 0.9, 0), Vector3(-1.6, 1.32, 0), Vector3(1.6, 1.32, 0), Vector3(1.6, 0.9, 0)], 0.030, Color("#8f9698"), 6)
	for k in 5:
		var x := -1.25 + k * 0.625
		var s := 1.0 if k % 2 else -1.0
		rod([Vector3(x, 1.32, 0), Vector3(x, 1.32, s * 0.13), Vector3(x, 1.22, s * 0.16)], 0.020, BRASS, 5)
		bx("c", x - 0.05, x + 0.05, 1.36, 1.38, s * 0.08 - 0.012, s * 0.08 + 0.012, Color("#c9473c"))
	rod([Vector3(0.0, 1.21, -0.16), Vector3(0.0, 0.70, -0.16)], 0.008, Color("#dff0f2"), 4)      # 没拧紧的那个
	# 搭在槽沿上的：盆、搓板、肥皂、白菜
	small(func() -> void:
		_basin(Vector3(-1.35, 0.70, 0.12), 0.24, Color("#f0c65a"))
		_basin(Vector3(1.25, 0.70, -0.08), 0.24, Color("#e9a0a8"))
		at(Vector3(-0.75, 0.66, 0.1), 0.0, func() -> void:
			quad("wood", Vector3(-0.14, 0.03, -0.1), Vector3(0.14, 0.03, -0.1), Vector3(0.14, 0.42, 0.28), Vector3(-0.14, 0.42, 0.28), Vector3(0, 0.7, -0.7))
			quad("wood", Vector3(0.14, 0.03, -0.1), Vector3(-0.14, 0.03, -0.1), Vector3(-0.14, 0.42, 0.28), Vector3(0.14, 0.42, 0.28), Vector3(0, -0.7, 0.7)))
		bx("flat", 0.42, 0.52, 0.92, 0.96, 0.42, 0.48, Color("#e8d08a"))
		for k in 3:
			ell(Vector3(0.55 + k * 0.2, 0.80, 0.1 - 0.1 * (k % 2)), Vector3(0.09, 0.12, 0.09), Color("#a9cf8a"), 7, 5)
		bucket(Vector3(2.15, 0, 0.25), Color("#4c7391"), true)
		bucket(Vector3(-2.15, 0, -0.2), Color("#b3483c"), true))
	# 顶棚
	for q: Array in [[-1.95, -0.62], [1.95, -0.62], [-1.95, 0.62], [1.95, 0.62]]:
		var tall := 2.55 if float(q[1]) > 0.0 else 2.25
		pole(Vector3(q[0], 0, q[1]), 0.045, tall, Color("#7a5a3c"), 0.045, 6)
	quad(along("rooftile"), Vector3(-2.25, 2.22, -0.95), Vector3(2.25, 2.22, -0.95), Vector3(2.25, 2.62, 0.95), Vector3(-2.25, 2.62, 0.95), Vector3(0, 0.98, -0.21))
	quad("wood", Vector3(-2.25, 2.58, 0.95), Vector3(2.25, 2.58, 0.95), Vector3(2.25, 2.18, -0.95), Vector3(-2.25, 2.18, -0.95), Vector3(0, -0.98, 0.21))
	for z: float in [-0.95, 0.95]:
		var y := 2.20 if z < 0.0 else 2.60
		bx("wood", -2.25, 2.25, y - 0.05, y + 0.04, z - 0.03, z + 0.03)
	rod([Vector3(0, 2.4, 0), Vector3(0, 2.08, 0)], 0.008, IRON, 3)
	lathe(Vector3(0, 1.94, 0), [[0.20, 0.0], [0.15, 0.07], [0.04, 0.15]], Color("#4f6b60"), 12, "enamel")
	ell(Vector3(0, 1.95, 0), Vector3.ONE * 0.05, Color("#ffe6b0"), 7, 5, "lamp")
	_add_lamp(Vector3(0, 1.8, 0), Color(1.0, 0.78, 0.48), 6.0, 1.4)
	halo(Vector3(0, 1.95, 0), 0.7, Color(1.0, 0.74, 0.42), 0.8)
	bx("enamel", -0.55, 0.55, 2.16, 2.46, 0.98, 1.0, Color("#f4eee1"))
	words("节约用水", Vector3(0, 2.31, 1.01), 0.0050, WORKS_RED, 26.0)
	solid(-1.95, 1.95, -0.65, 0.65, 2.3)
	small(func() -> void:      # 池子底下一滩水
		prism(arc(0.3, 0, 1.5, 0.9, 18, 0.0, TAU - 0.3), 0.0, 0.003, Color("#5f6f78"), Transform3D(Basis(Vector3.RIGHT, -PI * 0.5), Vector3(0, 0.012, 0.9)), "flat"))


## 砖搭的乒乓球台：两垛砖、一块水泥板，当中摆一溜砖当网
func _brick_table() -> void:
	for s: float in [-0.85, 0.85]:
		bx("redbrick", s - 0.20, s + 0.20, 0.0, 0.68, -0.55, 0.55)
	bx("concrete", -1.37, 1.37, 0.68, 0.77, -0.76, 0.76)
	bx("flat", -1.37, 1.37, 0.770, 0.772, -0.02, 0.02, Color("#f0ead8"))
	for e: Array in [[-1.37, 1.37, -0.76, -0.72], [-1.37, 1.37, 0.72, 0.76], [-1.37, -1.33, -0.76, 0.76], [1.33, 1.37, -0.76, 0.76]]:
		bx("flat", e[0], e[1], 0.770, 0.772, e[2], e[3], Color("#f0ead8"))
	for k in 6:
		r(Vector3(0.0, 0.83, -0.62 + k * 0.25), Vector3(0.11, 0.12, 0.235), 0.03 * (k % 3 - 1), 0.0, 0.0, [Color("#a8553c"), Color("#b5654a"), Color("#9a4a38")][k % 3])
	small(func() -> void:
		for q: Array in [[-0.9, 0.35, 0.6, Color("#c9352c")], [0.8, -0.3, -2.2, Color("#2b2a33")]]:
			at(Vector3(q[0], 0.775, q[1]), q[2], func() -> void:
				cyl("c", Vector3.ZERO, 0.085, 0.085, 0.014, 14, q[3])
				bx("wood", -0.015, 0.015, 0.0, 0.02, 0.07, 0.19))
		ell(Vector3(-0.55, 0.795, 0.2), Vector3.ONE * 0.02, Color("#fbf6ea"), 7, 5))
	solid(-1.4, 1.4, -0.78, 0.78, 0.95)


## 晾的被子：三根绳，大花的、格子的，被窝里晒过太阳
func _quilts() -> void:
	for q: Array in [[49.1, 0], [50.9, 1], [52.7, 2]]:
		var y: float = q[0]
		for x: float in [110.9, 116.1]:
			pole(pt([x, y]), 0.045, 2.35, Color("#8a7a66"), 0.04, 6)
			solids.append([pt([x, y]), Vector2(0.06, 0.06), 0.0, 2.3])
		var wear: Array = [
			[[0.95, 1.5, 1.55, Color("#d9485f"), 3], [2.65, 1.5, 1.6, Color("#f0e2c4"), 1]],
			[[1.9, 1.55, 1.6, Color("#4f9a90"), 3], [4.1, 1.5, 1.5, Color("#f0c65a"), 2]],
			[[0.95, 1.45, 1.6, Color("#a9c9dc"), 2], [3.2, 1.55, 1.6, Color("#e9a0a8"), 3]]][q[1]]
		clothesline(pt([110.9, y], 2.25), pt([116.1, y], 2.25), wear, 0.07)


## 一摞蜂窝煤
func _briquettes(p: Vector3, yaw: float, nx: int, ny: int) -> void:
	at(p, yaw, func() -> void:
		for i in nx:
			for j in ny - (i % 2):
				cyl("c", Vector3(-0.28 + i * 0.145, j * 0.092, 0.02 * ((i + j) % 2)), 0.068, 0.068, 0.085, 10, Color("#35303a") if (i + j) % 3 else Color("#443c44"))
		solid(-0.36, 0.38, -0.1, 0.1, 0.5))


## 靠着北墙一溜小煤屋：一家一间，门上用粉笔写着号
func _coal_sheds() -> void:
	at(pt([140.9, 55.55]), 0.0, func() -> void:
		for k in 5:
			var x := -3.9 + k * 1.95
			var key: String = ["redbrick", "oldbrick", "redbrick", "yang", "redbrick"][k]
			bx(key, x - 0.96, x + 0.96, 0.0, 1.72 + 0.05 * (k % 2), 0.0, 1.35)
			var col: Color = [GREEN, Color("#70503a"), BLUE, PLUM, Color("#8a7a66")][k]
			bx("enamel", x - 0.42, x + 0.42, 0.06, 1.55, 1.35, 1.40, col)
			for j in 4:
				bx("flat", x - 0.42 + j * 0.21, x - 0.41 + j * 0.21, 0.08, 1.53, 1.40, 1.404, col.darkened(0.3))
			words(["101", "102", "103", "205", "206"][k], Vector3(x, 1.18, 1.41), 0.0046, CHALK, 20.0)
			bx("shiny", x + 0.26, x + 0.34, 0.74, 0.86, 1.40, 1.43, BRASS)
			quad(along("rooftile"), Vector3(x - 1.0, 1.70, 1.62), Vector3(x + 1.0, 1.70, 1.62), Vector3(x + 1.0, 2.02, -0.05), Vector3(x - 1.0, 2.02, -0.05), Vector3(0, 0.98, 0.19))
			bx("wood", x - 1.0, x + 1.0, 1.64, 1.70, 1.56, 1.64)
		small(func() -> void:
			_briquettes(Vector3(-2.9, 0, 1.56), 0.0, 4, 5)
			prop("pots_row", Vector3(1.0, 1.95, 0.8), 0.0, 0.9)
			prop("cat_sit", Vector3(-1.2, 1.94, 0.8), 0.4, 1.0)
			bc("c", Vector3(3.0, 0.30, 1.75), Vector3(0.7, 0.45, 0.45), 0.2, 0.0, Color("#8a5f3e")))
		solid(-4.9, 4.9, 0.0, 1.4, 1.95))


## 院里的黑板报：孩子出的，画着两个人荡秋千
func _tz_board() -> void:
	bx("wood", -1.5, 1.5, 0.75, 2.15, 0.0, 0.06)
	bx("chalkboard", -1.42, 1.42, 0.82, 2.08, 0.06, 0.065)
	words("邻 里 好", Vector3(-0.55, 1.86, 0.07), 0.0062, Color("#f0b93a"), 30.0)
	for k in 5:
		bx("chalk", -1.28, -0.28 + 0.16 * ((k * 2) % 3), 1.62 - k * 0.15, 1.65 - k * 0.15, 0.065, 0.068, CHALK)
	for s: float in [0.45, 1.05]:
		rod([Vector3(s - 0.22, 1.0, 0.07), Vector3(0.75, 1.98, 0.07)], 0.010, CHALK, 3)
	for s: float in [-1.0, 1.0]:
		var x := 0.75 + s * 0.20
		_disc("flat", Vector3(x, 1.42, 0.07), 0.07, Color("#f0c9a4"), 12)
		prism([Vector2(x - 0.05, 1.36), Vector2(x + 0.05, 1.36), Vector2(x + 0.10, 1.14), Vector2(x - 0.10, 1.14)], 0.066, 0.069, Color("#7fd0bd") if s < 0.0 else Color("#f08a9a"), Transform3D.IDENTITY, "flat")
	bx("wood", -1.55, 1.55, 2.15, 2.22, 0.0, 0.16)


# ---------------------------------------------------------------- 楼西夹道

func _tongzi_lane() -> void:
	# 地上拿粉笔画的铁轨：一条道画到头，拐弯进了站，旁边还画着小火车
	small(func() -> void:
		var y := 0.014
		for s: float in [-0.34, 0.34]:
			for k in 12:
				var u := 0.03 * sin(k * 1.7 + s)
				bx("chalk", 108.2 + s + u - 0.025, 108.2 + s + u + 0.025, y, y + 0.004, -53.6 + k * 0.62, -53.0 + k * 0.62, CHALK)
		for k in 20:
			bx("chalk", 107.72, 108.68, y, y + 0.004, -53.5 + k * 0.38, -53.45 + k * 0.38, [CHALK, Color("#f0b0b8"), Color("#a9d8cc")][k % 3])
		# 车头
		for q: Array in [[108.95, 109.4, -51.9, -51.0, Color("#7fd0bd")], [108.95, 109.4, -50.85, -50.0, Color("#f08a9a")], [108.95, 109.4, -49.85, -49.0, Color("#f0c65a")]]:
			for e: Array in [[q[0], q[1], q[2], float(q[2]) + 0.04], [q[0], q[1], float(q[3]) - 0.04, q[3]], [q[0], float(q[0]) + 0.04, q[2], q[3]], [float(q[1]) - 0.04, q[1], q[2], q[3]], [float(q[0]) + 0.14, float(q[1]) - 0.14, float(q[2]) + 0.25, float(q[3]) - 0.3]]:
				bx("chalk", e[0], e[1], y, y + 0.004, e[2], e[3], q[4])
		bx("chalk", 107.3, 108.0, y, y + 0.004, -46.0, -45.95, CHALK))
	at(pt([107.15, 49.3], 0.02), 0.0, func() -> void:
		var t := words("开往北京", Vector3.ZERO, 0.0046, CHALK, 14.0)
		t.rotation = Vector3(-PI * 0.5, PI * 0.5, 0))
	small(func() -> void:
		for k in 3:
			at(pt([107.2, 50.6 + k * 0.1], 0.02), k * 1.1, func() -> void: bx("chalk", -0.04, 0.04, 0.0, 0.018, -0.01, 0.01, [CHALK, Color("#f08a9a"), Color("#f0c65a")][k])))
	# 西墙：两扇院门、一片藤、一条标语
	var wa := [106.55, 57.01]
	var wb := [106.55, 36.59]
	by(wa, wb, 2.2, [108.2, 50], func() -> void: _climb(Vector3(0.0, 1.9, 0.08), 1.6, 0.8, 120))
	by(wa, wb, 5.3, [108.2, 50], func() -> void: _yard_door("厂前路 2 号", PLUM))
	by(wa, wb, 9.6, [108.2, 50], func() -> void: _kids_wall(3.4, 0))
	by(wa, wb, 13.2, [108.2, 44], func() -> void: _yard_door("厂前路 4 号", GREEN, false))
	by(wa, wb, 17.2, [108.2, 40], func() -> void:
		_climb(Vector3(0.0, 1.9, 0.08), 2.0, 0.8, 140)
		_climb(Vector3(0.1, 2.75, -0.02), 2.2, 0.24, 90))
	var ea := [109.85, 56.26]
	var eb := [109.85, 37.59]
	by(ea, eb, 2.4, [108.2, 50], func() -> void: _bills_here())
	by(ea, eb, 9.0, [108.2, 50], func() -> void:
		_climb(Vector3(0.0, 2.0, 0.08), 2.4, 0.8, 170)
		_climb(Vector3(0.1, 2.75, -0.02), 2.6, 0.24, 100))
	by(ea, eb, 13.6, [108.2, 43], func() -> void: _say(0.0, "讲 卫 生", Color("#3f7463"), 2.6))
	by(ea, eb, 16.4, [108.2, 43], func() -> void:
		_bike_plain(Vector3(0, 0, 0.30), 0.06, Color("#c9473c"))
		solid(-0.9, 0.9, 0.05, 0.5, 1.0))
	# 楼南头拐过去那条窄道
	var ga := [106.25, 33.8]
	var gb := [122.67, 32.51]
	by(ga, gb, 3.2, [112, 35.4], func() -> void: _yard_door("站前里 1 号", PLUM))
	by(ga, gb, 6.6, [112, 35.4], func() -> void: _kids_wall(3.6, 1))
	by(ga, gb, 10.6, [117, 35.0], func() -> void:
		_climb(Vector3(0.0, 1.9, 0.08), 1.9, 0.8, 130)
		_climb(Vector3(0.1, 2.75, -0.02), 2.1, 0.24, 80))
	by(ga, gb, 13.6, [119, 35.0], func() -> void: _yard_door("站前里 3 号", BLUE, false))
	by([114.77, 37.04], [124.22, 36.3], 4.6, [119, 34.5], func() -> void: _say(0.0, "尊 老 爱 幼", Color("#3f7463"), 3.2))
	_lamp_shade(pt([106.55, 47.2], 2.6), PI * 0.5)
	_lamp_shade(pt([106.55, 39.6], 2.6), PI * 0.5)


## 一片贴过又撕的告示
func _bills_here() -> void:
	for q: Array in [[-0.9, 1.5, 0.5, 0.7, Color("#f0ead8")], [-0.3, 1.62, 0.42, 0.56, Color("#f0c8a0")], [0.3, 1.48, 0.5, 0.66, Color("#a9d2c4")], [0.86, 1.66, 0.38, 0.5, Color("#f0ead8")]]:
		r(Vector3(q[0], q[1], 0.008), Vector3(q[2], q[3], 0.004), 0.0, 0.0, 0.05 * (float(q[0]) * 3.0 - 0.4), q[4], "flat")
	words("修 电 扇\n三楼老周", Vector3(-0.9, 1.55, 0.016), 0.0036, Color("#3a2a28"), 14.0)
	words("寻 猫", Vector3(-0.3, 1.72, 0.016), 0.0046, Color("#b3483c"), 14.0)
	words("舞 会\n周 六", Vector3(0.3, 1.5, 0.016), 0.0048, Color("#3f4a5c"), 14.0)


# ---------------------------------------------------------------- 站前路

func _station_road() -> void:
	# 西边是铁路局的长墙，东边挨着铁道
	var ea := [146.15, 52.5]
	var eb := [146.15, 31.7]
	by(ea, eb, 4.0, [143, 46], func() -> void: _say(0.0, "一站二看三通过", WORKS_RED, 4.4))
	by(ea, eb, 9.0, [143, 46], func() -> void:
		_climb(Vector3(0.0, 1.9, 0.08), 2.2, 0.8, 150)
		_climb(Vector3(0.1, 2.75, -0.02), 2.4, 0.24, 90))
	by(ea, eb, 14.6, [143, 38], func() -> void: _kids_wall(5.0, 1))
	var wa := [140.85, 46.74]
	var wb := [140.85, 36.96]
	by(wa, wb, 2.2, [143, 42], func() -> void: _yard_door("站前路 1 号", BLUE))
	by(wa, wb, 6.2, [143, 42], func() -> void:
		_climb(Vector3(0.0, 1.9, 0.08), 2.4, 0.8, 160)
		_climb(Vector3(0.1, 2.75, -0.02), 2.6, 0.24, 90))
	var na := [140.75, 36.85]
	var nb := [123.5, 36.85]
	by(na, nb, 3.0, [134, 34], func() -> void: prop("notice_board", Vector3(0, 0, 0.30), 0.0, 1.05))
	by(na, nb, 7.4, [134, 34], func() -> void: _say(0.0, "人 民 铁 路 为 人 民", WORKS_RED, 5.2))
	by(na, nb, 13.0, [134, 34], func() -> void:
		_climb(Vector3(0.0, 1.9, 0.08), 2.2, 0.8, 150)
		_climb(Vector3(0.1, 2.75, -0.02), 2.4, 0.24, 90))
	var sa := [142.25, 31.55]
	var sb := [128.0, 31.55]
	by(sa, sb, 3.2, [134, 34], func() -> void:
		_climb(Vector3(0.0, 1.9, 0.08), 2.0, 0.8, 130)
		_climb(Vector3(0.1, 2.75, -0.02), 2.2, 0.24, 80))
	by(sa, sb, 8.0, [134, 34], func() -> void: _stall_papers())
	street_light(pt([145.4, 44.6]), -PI * 0.5, 5.0)
	street_light(pt([133.4, 36.2]), 0.0, 5.0)
	tree(pt([145.0, 33.2]), 3.5, 7.8, 2.2, "huai", 0.7)


## 报摊：一张斜板，报纸夹子一排，玻璃罐里插着冰棍棍儿
func _stall_papers() -> void:
	bx("wood", -1.1, 1.1, 0.0, 0.72, 0.10, 0.85)
	quad("wood", Vector3(-1.15, 0.72, 0.95), Vector3(1.15, 0.72, 0.95), Vector3(1.15, 1.10, 0.10), Vector3(-1.15, 1.10, 0.10), Vector3(0, 0.9, 0.4))
	small(func() -> void:
		for k in 10:
			var x := -0.9 + (k % 5) * 0.45
			var v := 0.25 + 0.5 * float(k / 5)
			r(Vector3(x, 0.74 + 0.38 * v, 0.95 - 0.85 * v), Vector3(0.38, 0.012, 0.34), 0.0, 0.42, 0.0, [Color("#f0ead8"), Color("#e8c07a"), Color("#a9d2dc"), Color("#f0b0b0"), Color("#f4eee1")][k % 5], "flat")
			r(Vector3(x, 0.75 + 0.38 * (v + 0.11), 0.95 - 0.85 * (v + 0.11)), Vector3(0.32, 0.013, 0.05), 0.0, 0.42, 0.0, [Color("#c9352c"), Color("#2b2a33"), Color("#2f5f9e")][k % 3], "flat"))
	_umbrella(Vector3(1.35, 0, 0.75), 2.35, 1.25, [Color("#d9485f"), Color("#f4eee1")])
	bx("enamel", -0.7, 0.7, 1.45, 1.85, 0.0, 0.05, Color("#f0c65a"))
	words("报刊", Vector3(0, 1.65, 0.06), 0.0080, Color("#b3362c"), 40.0)
	solid(-1.15, 1.15, 0.0, 0.95, 1.0)
	prop("stool", Vector3(-1.5, 0, 0.55), 0.3)
