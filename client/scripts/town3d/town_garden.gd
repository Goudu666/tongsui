extends "res://scripts/town3d/town_villa.gd"
## 「小洋楼」那一块的花园、河沿和小码头、背街和墙洞、对岸，和这一块的墙（docs/TOWN3D.md）。
## 花园从铁门到正房是一条直线：门、甬道、喷水池、门廊。两边不一样：西边秋千和大树，东边花池子、玫瑰拱门、喝茶的桌子。

const CAP := Color("#d8cdb6")


func yangfang() -> void:
	_villa_ground()
	villas()
	_garden_gate()
	_garden()
	_fountain()
	_bank()
	_jetty()
	_back_lane()
	_forecourt()
	_over_river()


# ---------------------------------------------------------------- 地、墙

func _poly(key: String, list: Array, y: float) -> void:
	var q := PackedVector2Array()
	for p: Array in list:
		q.append(Vector2(p[0], p[1]))
	slab(key, q, y)


func _villa_ground() -> void:
	at(Vector3.ZERO, 0.0, func() -> void:
		_poly("lawn", [[-61.9, -47.1], [-31.5, -47.1], [-31.5, -72.7], [-61.9, -72.7]], 0.0)
		_poly("lawn", [[-62.0, -41.6], [-46.7, -42.9], [-46.7, -46.9], [-62.0, -46.9]], 0.0)
		_poly("lawn", [[-43.3, -42.6], [-31.6, -42.3], [-31.6, -46.9], [-43.3, -46.9]], 0.0)
		_poly("earth", [[-62.9, -23.2], [-24.2, -25.4], [-23.6, -31.6], [-34.0, -33.2], [-42.3, -34.9], [-51.7, -34.7], [-62.9, -33.5]], -0.004)
		for r_: Dictionary in P0["路"]:      # 背街、夹道是小方石铺的
			if str(r_["名"]) in ["背街", "洋房夹道", "拐下来的坡"]:
				var a: Array = P0["点"][r_["从"]]
				var c: Array = P0["点"][r_["到"]]
				var va := Vector2(a[0], a[1])
				var vc := Vector2(c[0], c[1])
				var ext := (vc - va).normalized() * 0.4
				slab("setts", road_poly(va - ext, vc + ext, r_["宽"]), 0.0105)
		# 甬道、水池边的圆场、往墙洞去的小路、正房前头一道
		_poly("flagstone", [[-46.5, -42.3], [-43.5, -42.3], [-43.5, -61.9], [-46.5, -61.9]], 0.014)
		_poly("flagstone", [[-61.9, -55.7], [-46.0, -55.9], [-46.0, -57.9], [-61.9, -58.0]], 0.013)
		_poly("flagstone", [[-53.0, -60.5], [-37.0, -60.5], [-37.0, -62.0], [-53.0, -62.0]], 0.012)
		var ring: Array = []
		for k in 28:
			ring.append([-45.0 + cos(TAU * k / 28.0) * 3.5, -55.4 + sin(TAU * k / 28.0) * 3.5])
		_poly("flagstone", ring, 0.018)
		# 洗过的白石边
		for k in 28:
			var a := TAU * (k + 0.5) / 28.0
			if absf(cos(a)) < 0.42 or (cos(a) < -0.5 and absf(sin(a) + 0.42) < 0.32):
				continue
			bc("c", pt([-45.0 + cos(a) * 3.56, -55.4 + sin(a) * 3.56], 0.05), Vector3(0.13, 0.11, 0.76), a, 0.0, CAP)
		for s: float in [-1.0, 1.0]:
			for q: Array in [[-47.3, -52.0], [-58.9, -60.4]]:
				bx("c", -45.0 + s * 1.56 - 0.06, -45.0 + s * 1.56 + 0.06, 0.0, 0.10, -float(q[0]), -float(q[1]), CAP))


## 这一块的墙：矮的是石头座子上一道铁栏杆，花园的是奶黄灰泥带砖垛，背街的两边不是一种砖
func hang_wall(w: Dictionary, k: int) -> bool:
	if area != "yangfang" or float(w["从"][0]) > -17.0 or float(w["从"][1]) > 0.0:
		return super.hang_wall(w, k)
	villa_wall(w, k)
	return true

func villa_wall(w: Dictionary, k: int) -> void:
	var a := pt(w["从"])
	var c := pt(w["到"])
	var h: float = w["高"]
	var run := a.distance_to(c)
	if run < 0.05:
		return
	var mid := (a + c) * 0.5
	at(mid, atan2(-(c - a).z, (c - a).x), func() -> void:
		var half := run * 0.5
		if h < 1.9:
			bx("liugang", -half - 0.1, half + 0.1, 0.0, 0.42, -0.14, 0.14)
			bx("c", -half - 0.12, half + 0.12, 0.42, 0.50, -0.18, 0.18, CAP)
			if run > 0.9:
				railing(Vector3(-half, 0.5, 0), Vector3(half, 0.5, 0), h - 0.45, GATE_IRON, 0.17, true)
			for s: float in ([-1.0, 1.0] if run > 1.6 else []):      # 拐角上的零碎短墙不再各立两个垛子
				bx("liugang", s * half - 0.17, s * half + 0.17, 0.0, h + 0.20, -0.17, 0.17)
				bx("c", s * half - 0.22, s * half + 0.22, h + 0.20, h + 0.30, -0.22, 0.22, CAP)      # 比栏杆尖高，尖不从帽子里戳出来
			return
		var inside := mid.x > -62.3 and mid.x < -31.0 and mid.z > 46.5 and mid.z < 73.2      # 花园那一圈
		var key := "cream" if inside else ("liugang" if mid.x < -65.0 else ("redbrick" if k % 3 == 1 and mid.x > -50.0 else "chalkwall"))
		bx(key, -half - 0.1, half + 0.1, 0.0, h - 0.1, -0.12, 0.12)
		bx("stone", -half - 0.1, half + 0.1, 0.0, 0.42, -0.16, 0.16)
		bx("c", -half - 0.14, half + 0.14, h - 0.1, h, -0.20, 0.20, CAP)
		if run < 1.5:
			return
		if inside:
			var n := maxi(1, int(run / 3.4))
			for i in n + 1:
				var x := lerpf(-half, half, float(i) / n)
				if (frame * Vector3(x, 0, 0)).distance_to(pt([-62.0, -56.85])) < 0.9:      # 墙洞边上不立垛子：那是狗钻出来的
					continue
				bx("liugang", x - 0.22, x + 0.22, 0.0, h + 0.06, -0.20, 0.20)
				bx("c", x - 0.28, x + 0.28, h + 0.06, h + 0.16, -0.26, 0.26, CAP)
				if i < n and run > 6.0:
					var m := x + run / n * 0.5
					bx("c", m - run / n * 0.5 + 0.45, m + run / n * 0.5 - 0.45, h - 0.62, h - 0.54, -0.15, 0.15, CAP)
			_vines(run, h, k, 0.42)
		else:
			_vines(run, h, k, 0.58))


## 墙两面挂的藤：从墙头翻过来，一蓬一蓬，中间留着墙
func _vines(run: float, h: float, k: int, much: float) -> void:
	for i in 2:
		at(Vector3.ZERO, PI * i, func() -> void:
			var x := -run * 0.5 + 0.8 + 0.7 * ((k + i) % 3)
			var t := k + i * 2
			while x < run * 0.5 - 0.6:
				if t % 3 != 2:
					var wide := 0.9 + 0.5 * (t % 2)
					_ivy_wall(x, h - 0.42, wide, 0.55, int(74.0 * much))
					_ivy_wall(x + 0.2, h + 0.08, wide * 0.9, 0.14, int(30.0 * much))
					if t % 2 == 0:
						_ivy_wall(x - 0.3, h * 0.5, 0.5, h * 0.42, int(70.0 * much))
				x += 2.6 + 0.5 * (t % 2)
				t += 1)


# ---------------------------------------------------------------- 铁门

func _garden_gate() -> void:
	stand(-45.0, -47.0, 0.0, 1.0, func() -> void:      # +Z 朝马路
		for s: float in [-1.0, 1.0]:
			var x := s * 1.86
			bx("cream", x - 0.34, x + 0.34, 0.0, 3.0, -0.34, 0.34)
			bx("stone", x - 0.40, x + 0.40, 0.0, 0.5, -0.40, 0.40)
			for y: float in [0.9, 1.7, 2.5]:
				bx("c", x - 0.37, x + 0.37, y, y + 0.06, -0.37, 0.37, CAP)
			bx("c", x - 0.44, x + 0.44, 3.0, 3.14, -0.44, 0.44, TRIM)
			lathe(Vector3(x, 3.14, 0), [[0.17, 0.0], [0.17, 0.05], [0.09, 0.08], [0.09, 0.14], [0.13, 0.16]], GATE_IRON, 14)
			lathe(Vector3(x, 3.14, 0), [[0.10, 0.16], [0.19, 0.21], [0.245, 0.31], [0.25, 0.41], [0.21, 0.52], [0.12, 0.59], [0.0, 0.61]], Color("#fff1cf"), 18, "glow")
			at(Vector3(x, 0, 0), 0.0, func() -> void: Sheet.ring(self, "garland", 0.69, 0.69, 2.58, 0.36, Color("#efe6d2")))
			_add_lamp(Vector3(x, 3.0, 0.9), Color(1.0, 0.80, 0.52), 6.5, 1.2)
			solid(x - 0.4, x + 0.4, -0.4, 0.4, 3.0)
			# 两扇铁门往里敞着，当中一个圆花
			at(Vector3(s * 1.50, 0, -0.1), -s * 1.35, func() -> void:
				var x0 := 0.0 if s < 0.0 else -1.42
				_gate_leaf(x0, x0 + 1.42, s))
		# 门头上一道弯的铁花，正中一个字
		var bow := PackedVector3Array()
		for k in 13:
			var u := k / 12.0
			bow.append(Vector3(lerpf(-1.6, 1.6, u), 3.0 + 0.62 * sin(PI * u), 0))
		rod(Array(bow), 0.035, GATE_IRON, 5)
		rod([Vector3(-1.6, 2.86, 0), Vector3(1.6, 2.86, 0)], 0.03, GATE_IRON, 5)
		for k in range(1, 12):
			rod([Vector3(bow[k].x, 2.86, 0), bow[k]], 0.014, GATE_IRON, 3)
		prism(arc(0.0, 3.26, 0.26, 0.26, 16, 0.0, TAU - 0.3), -0.03, 0.03, Color("#2E8B7A"))
		for s: float in [-1.0, 1.0]:
			at(Vector3(0, 3.26, s * 0.04), 0.0 if s > 0.0 else PI, func() -> void: words("七", Vector3.ZERO, 0.0066, Color("#f4e6c4"), 40.0))
		# 西边门垛上的铜门铃、门牌
		bx("c", -1.98, -1.74, 1.28, 1.60, 0.34, 0.38, Color("#c9a24a"))
		ell(Vector3(-1.86, 1.47, 0.39), Vector3(0.04, 0.04, 0.03), Color("#f7f1e2"), 7, 4)
		bx("enamel", 1.62, 2.10, 1.78, 2.02, 0.34, 0.37, Color("#2f4f8a"))
		words("梧桐路七号", Vector3(1.86, 1.90, 0.376), 0.0020, Color("#f7f1e2"), 22.0)
		at(Vector3(1.86, 0, 0), 0.0, func() -> void: plaque(0.0, 1.38, 0.34)))


func _gate_leaf(x0: float, x1: float, s: float) -> void:
	for e: float in [x0, x1]:
		rod([Vector3(e, 0.06, 0), Vector3(e, 2.66, 0)], 0.035, GATE_IRON, 5)
	for y: float in [0.10, 0.74, 1.90]:
		rod([Vector3(x0, y, 0), Vector3(x1, y, 0)], 0.026, GATE_IRON, 4)
	var n := 8
	for i in range(1, n):
		var u := float(i) / n
		var x := lerpf(x0, x1, u)
		var top := 2.66 + 0.16 * (u if s < 0.0 else 1.0 - u)
		rod([Vector3(x, 0.10, 0), Vector3(x, top, 0)], 0.014, GATE_IRON, 3)
		ell(Vector3(x, top + 0.05, 0), Vector3(0.026, 0.07, 0.026), Color("#b9934a"), 4, 3, "flat")
	var c := Vector2((x0 + x1) * 0.5, 1.32)
	rod(arc(c.x, c.y, 0.38, 0.38, 16, 0.0, TAU).map(func(v: Vector2) -> Vector3: return Vector3(v.x, v.y, 0)), 0.026, GATE_IRON, 4)
	ell(Vector3(c.x, c.y, 0), Vector3(0.055, 0.055, 0.035), Color("#d2ac5c"), 8, 4, "flat")
	for k in 8:      # 一朵八瓣的铁花，瓣是弯的细条
		var a := TAU * k / 8.0
		var d := Vector3(cos(a), sin(a), 0)
		var e := Vector3(-sin(a), cos(a), 0)
		var o := Vector3(c.x, c.y, 0)
		rod([o + d * 0.06, o + d * 0.20 + e * 0.065, o + d * 0.33, o + d * 0.20 - e * 0.065, o + d * 0.06], 0.012, Color("#b9934a"), 3)


# ---------------------------------------------------------------- 花园

func _garden() -> void:
	# 甬道两边的矮树篱，喷水池前头让开
	for s: float in [-1.0, 1.0]:
		at(Vector3.ZERO, 0.0, func() -> void: box_hedge(pt([-45.0 + s * 2.15, -47.9]), pt([-45.0 + s * 2.15, -51.3]), 0.75))
		# 树篱外头一溜花
		at(Vector3.ZERO, 0.0, func() -> void:
			small(func() -> void:
				at(pt([-45.0 + s * 2.85, -49.6]), PI * 0.5, func() -> void: _bloom_patch(-1.7, 1.7, -0.25, 0.25, 0.0, 0.42, [Color("#d9485f"), Color("#f2e6d8"), Color("#e7a0ae"), Color("#e2b33c")], 7.0))))
	_swing_corner()
	_flower_corner()
	_tea_corner()
	_hole_corner()
	# 沿墙一圈：树、灌木，把墙角都填上
	tree(pt([-58.6, -50.2]), 2.8, 9.4, 3.3, "huai", 0.65)
	_solid_trunk(-58.6, -50.2)
	tree(pt([-34.2, -49.6]), 2.6, 7.6, 2.7, "haitang", 0.8)
	_solid_trunk(-34.2, -49.6)
	tree(pt([-38.6, -50.0]), 2.3, 6.4, 2.2, "haitang", 0.8)
	_solid_trunk(-38.6, -50.0)
	tree(pt([-34.0, -66.5]), 3.0, 11.0, 3.2, "ginkgo", 0.6)
	tree(pt([-57.6, -67.5]), 3.0, 11.5, 3.6, "ginkgo", 0.6)
	tree(pt([-33.6, -59.8]), 2.4, 6.8, 2.1, "pine", 0.8)
	_solid_trunk(-33.6, -59.8)
	at(Vector3.ZERO, 0.0, func() -> void:
		for q: Array in [[-60.9, -48.2, 0.7], [-56.2, -48.0, 0.6], [-52.3, -47.9, 0.75], [-49.6, -48.0, 0.55], [-40.9, -48.0, 0.6], [-36.4, -47.9, 0.65], [-32.4, -48.0, 0.7], [-32.3, -52.6, 0.6], [-32.3, -56.4, 0.7], [-60.9, -52.2, 0.6],
				[-60.6, -60.6, 0.8], [-58.6, -61.6, 0.65], [-55.4, -63.0, 0.8], [-60.2, -66.0, 0.9], [-35.4, -63.2, 0.8], [-33.0, -62.6, 0.7]]:
			bush(pt([q[0], q[1]]), q[2])
			if float(q[1]) > -62.0:
				at(pt([q[0], q[1]]), 0.0, func() -> void: solid(-float(q[2]) * 0.7, float(q[2]) * 0.7, -float(q[2]) * 0.7, float(q[2]) * 0.7, 0.9)))
	# 两扇落地窗底下各一垄绣球
	small(func() -> void:
		for s: float in [-1.0, 1.0]:
			_hydrangea(-45.0 + s * 4.2 - 0.9, -45.0 + s * 4.2 + 0.9, 61.55)
			_hydrangea(-45.0 + s * 5.9 - 0.6, -45.0 + s * 5.9 + 0.6, 61.55))
	# 草
	small(func() -> void:
		for q: Array in [[-61.0, -48.0, 48.0, 55.0, 130], [-42.0, -32.0, 48.5, 60.0, 130], [-60.5, -47.5, 58.6, 61.5, 60]]:
			_tufts(q[0], q[1], q[2], q[3], q[4], 0.15, 0.0))
	# 矮灯：甬道边两盏
	for q: Array in [[-48.4, -52.9], [-41.6, -52.9]]:
		iron_lamp(pt(q), 2.9)
	season_only(["spring"], func() -> void:      # 海棠落了一地
		for i in 120:
			var c := Vector2(-34.2, -49.6) if i % 2 else Vector2(-38.6, -50.0)
			var a := _deco.randf() * TAU
			var u := sqrt(_deco.randf()) * 2.8
			_fallen(pt([c.x + cos(a) * u, c.y + sin(a) * u]) - Vector3(0, 0.02, 0), 0.05, [Color("#f2c3cd"), Color("#f7dfe3"), Color("#e59aab")]))
	season_only(["autumn"], func() -> void:
		for i in 130:
			_fallen(pt([_deco.randf_range(-60.5, -32.5), _deco.randf_range(-61.0, -48.0)]) - Vector3(0, 0.02, 0), _deco.randf_range(0.08, 0.15)))


func _solid_trunk(x: float, y: float) -> void:
	at(pt([x, y]), 0.0, func() -> void: solid(-0.28, 0.28, -0.28, 0.28, 3.0))


func _hydrangea(x0: float, x1: float, z: float) -> void:
	var st := _leaf_tool()
	var n := int((x1 - x0) / 0.34)
	var heads: Array = []
	for i in n + 1:
		var c := Vector3(lerpf(x0, x1, float(i) / n), 0.34, z + 0.10 * (i % 2))
		for k in 4:
			var a := TAU * k / 4.0 + i
			_card(st, c + Vector3(cos(a) * 0.14, -0.05, sin(a) * 0.10), Vector3(cos(a), 0.7, sin(a)).normalized(), 0.20, a)
		heads.append(c + Vector3(0, 0.20, -0.06))
	season_only(["spring", "summer", "autumn"], func() -> void:
		for i in heads.size():
			Sheet.ball(self, "bloom_hydrangea", heads[i], 0.17, [Color.WHITE, Color(1.25, 0.95, 1.0), Color(1.45, 0.95, 0.86)][i % 3], i * 0.7))


## 西边：大树上吊着的秋千
func _swing_corner() -> void:
	tree(pt([-53.4, -53.4]), 3.4, 10.2, 3.9, "huai", 0.75)
	_solid_trunk(-53.4, -53.4)
	stand(-50.6, -55.3, 1.0, 0.0, func() -> void:      # 木头架子，坐的人脸朝水池
		var wood_ := Color("#8a5f3e")
		for s: float in [-1.0, 1.0]:
			for e: float in [-0.75, 0.75]:
				rod([Vector3(s * 1.15, 0, e), Vector3(s * 1.0, 2.75, 0)], 0.055, wood_, 6)
			rod([Vector3(s * 1.12, 0.85, -0.52), Vector3(s * 1.12, 0.85, 0.52)], 0.035, wood_, 5)
			solid(s * 1.1 - 0.12, s * 1.1 + 0.12, -0.8, 0.8, 1.6)
			rod([Vector3(s * 0.34, 2.72, 0), Vector3(s * 0.32, 0.55, 0.03)], 0.014, Color("#c8b68c"), 4)
		rod([Vector3(-1.2, 2.75, 0), Vector3(1.2, 2.75, 0)], 0.065, wood_, 7)
		bx("c", -0.42, 0.42, 0.50, 0.55, -0.15, 0.19, Color("#d9485f"))
		_ivy_wall(-1.0, 1.9, 0.3, 0.9, 34))
	for q: Array in [[-55.6, -56.0], [-53.3, -51.3]]:      # 草里踏脚的石头
		at(pt(q), 0.0, func() -> void:
			for k in 3:
				cyl("stone", Vector3(0.7 * k, -0.02, 0.35 * (k % 2)), 0.30, 0.28, 0.05, 8))


## 东边：花池子，四格，当中一只石花瓶；玫瑰拱门
func _flower_corner() -> void:
	at(pt([-38.4, -56.6]), 0.0, func() -> void:
		var cols := [[Color("#d9485f"), Color("#e7808f")], [Color("#f2c84e"), Color("#f2e6b0")], [Color("#8f7cc0"), Color("#c0a8dc")], [Color("#f4ece0"), Color("#f0bcc8")]]
		for i in 4:
			var sx := -1.0 if i % 2 else 1.0
			var sz := -1.0 if i < 2 else 1.0
			at(Vector3(sx * 1.25, 0, sz * 1.1), 0.0, func() -> void:
				bx("earth", -0.95, 0.95, 0.0, 0.14, -0.8, 0.8)
				for e: Array in [[-1.0, 1.0, -0.86, -0.78], [-1.0, 1.0, 0.78, 0.86], [-1.0, -0.92, -0.8, 0.8], [0.92, 1.0, -0.8, 0.8]]:
					bx("c", e[0], e[1], 0.0, 0.20, e[2], e[3], CAP)
				small(func() -> void:
					var st := _leaf_tool()
					for k in 16:
						_card(st, Vector3(_deco.randf_range(-0.85, 0.85), 0.26, _deco.randf_range(-0.7, 0.7)), Vector3(_deco.randf_range(-0.6, 0.6), 0.8, _deco.randf_range(-0.6, 0.6)).normalized(), 0.28, _deco.randf() * TAU)
					season_only(["spring", "summer", "autumn"], func() -> void:      # 四格四样花，竖三垄横三垄，绕着看都是满的
						var key: String = ["bed_rose", "bed_mix", "bed_lavender", "bed_tulip"][i]
						for z: float in [-0.58, 0.0, 0.58]:
							Sheet.row(self, key, Vector3(-0.90, 0.10, z), Vector3(0.90, 0.10, z), 0.50 + 0.03 * i)
						for x: float in [-0.66, 0.0, 0.66]:
							Sheet.row(self, key, Vector3(x, 0.10, 0.74), Vector3(x, 0.10, -0.74), 0.46 + 0.03 * i)))
				solid(-1.0, 1.0, -0.86, 0.86, 0.5))
		lathe(Vector3.ZERO, [[0.34, 0.0], [0.34, 0.14], [0.20, 0.22], [0.16, 0.62], [0.34, 0.90], [0.42, 1.16], [0.46, 1.20], [0.36, 1.18]], TRIM, 14)
		small(func() -> void: _bloom_patch(-0.3, 0.3, -0.25, 0.25, 1.14, 0.40, [Color("#d9485f"), Color("#f2e6d8")], 14.0))
		solid(-0.3, 0.3, -0.3, 0.3, 1.2))
	# 花匠的家伙：剪下来的枝子、水壶、手推车
	stand(-41.0, -58.7, 0.3, 1.0, func() -> void:
		prop("watering_can", Vector3(0.6, 0, 0.2), 0.7, 1.2)
		small(func() -> void:
			prop("bucket_wood", Vector3(-0.1, 0, 0.1), 0.0, 0.9)
			_bloom_patch(-0.25, 0.05, 0.0, 0.2, 0.45, 0.30, [Color("#d9485f"), Color("#f2e6d8")], 14.0)))
	_rose_arch(pt([-41.3, -54.9]), PI * 0.5)


func _rose_arch(p: Vector3, yaw: float) -> void:
	at(p, yaw, func() -> void:
		for z: float in [-0.35, 0.35]:
			var bow: Array = [Vector3(-0.95, 0, z)]
			for k in 9:
				var a := PI - PI * k / 8.0
				bow.append(Vector3(cos(a) * 0.95, 1.85 + sin(a) * 0.85, z))
			bow.append(Vector3(0.95, 0, z))
			rod(bow, 0.028, TRIM, 5)
		for k in 9:
			var a := PI - PI * k / 8.0
			rod([Vector3(cos(a) * 0.95, 1.85 + sin(a) * 0.85, -0.35), Vector3(cos(a) * 0.95, 1.85 + sin(a) * 0.85, 0.35)], 0.016, TRIM, 4)
		for s: float in [-1.0, 1.0]:
			solid(s * 0.95 - 0.15, s * 0.95 + 0.15, -0.45, 0.45, 1.8)
		var st := _leaf_tool()
		var heads: Array = []
		for i in 120:
			var u := _deco.randf()
			var c: Vector3
			if u < 0.5:
				c = Vector3((-0.95 if i % 2 else 0.95), _deco.randf_range(0.1, 1.9), 0)
			else:
				var a := PI * _deco.randf()
				c = Vector3(cos(a) * 0.98, 1.85 + sin(a) * 0.90, 0)
			c += Vector3(_deco.randf_range(-0.10, 0.10), _deco.randf_range(-0.08, 0.08), _deco.randf_range(-0.45, 0.45))
			_card(st, c, Vector3(c.x * 0.6, 0.5, c.z * 2.0).normalized(), _deco.randf_range(0.13, 0.20), _deco.randf() * TAU)
			if i % 3 == 0:
				heads.append(c + Vector3(c.x * 0.10, 0.06, signf(c.z) * 0.08))
		season_only(["spring", "summer", "autumn"], func() -> void:
			for i in heads.size():
				var o := Vector3(heads[i].x * 0.5, 0.35, signf(heads[i].z)).normalized()
				Sheet.bloom(self, heads[i], _deco.randf_range(0.085, 0.12), [Color("#d9485f"), Color("#e7808f"), Color("#f6dfe0")][i % 3], o)
				Sheet.bloom(self, heads[i] + Vector3(0.03, 0.10, -0.03) * (1.0 if i % 2 else -1.0), 0.075, Color("#e7808f"), o)))


## 喝茶的桌子：白铁桌椅、阳伞、一只还冒着热气的壶
func _tea_corner() -> void:
	stand(-36.0, -52.6, -0.5, 1.0, func() -> void:
		_poly_here(1.9)
		cyl("c", Vector3(0, 0.90, 0), 0.60, 0.60, 0.04, 18, TRIM)
		lathe(Vector3.ZERO, [[0.30, 0.0], [0.06, 0.06], [0.05, 0.85], [0.14, 0.90]], TRIM, 10)
		_umbrella(Vector3(0, 0, 0), 3.0, 1.55, [Color("#2E8B7A"), Color("#f2e9d6")])
		for k in 3:
			var a := TAU * k / 3.0 + 0.6
			_iron_chair(Vector3(cos(a) * 1.05, 0, sin(a) * 1.05), PI * 0.5 - a + PI)
		small(func() -> void:
			lathe(Vector3(0.10, 0.94, 0.26), [[0.05, 0.0], [0.10, 0.05], [0.10, 0.13], [0.04, 0.18], [0.0, 0.20]], Color("#f7f3ea"), 10)
			rod([Vector3(0.19, 1.00, 0.26), Vector3(0.27, 1.05, 0.26), Vector3(0.30, 1.11, 0.26)], 0.016, Color("#f7f3ea"), 5)
			for q: Array in [[-0.30, 0.10], [0.05, -0.34], [0.34, -0.08]]:
				cyl("c", Vector3(q[0], 0.94, q[1]), 0.075, 0.075, 0.012, 10, Color("#f7f3ea"))
				cyl("c", Vector3(q[0], 0.95, q[1]), 0.03, 0.045, 0.055, 8, [Color("#d9485f"), Color("#2E8B7A"), Color("#e2b33c")][int(absf(float(q[0])) * 10.0) % 3])
			cyl("c", Vector3(-0.12, 0.94, -0.10), 0.14, 0.14, 0.012, 12, Color("#8fb8c4"))
			for k in 5:
				ell(Vector3(-0.12 + 0.07 * cos(k * 1.3), 0.975, -0.10 + 0.07 * sin(k * 1.3)), Vector3(0.035, 0.022, 0.035), Color("#d9a860"), 6, 4))
		steam(Vector3(0.30, 1.14, 0.26), 0.4, 3)
		solid(-0.65, 0.65, -0.65, 0.65, 1.0))


func _poly_here(r_: float) -> void:
	var st := _tool("flagstone")
	for k in 18:
		var a := TAU * k / 18.0
		var e := TAU * (k + 1) / 18.0
		_face3(st, Vector3(0, 0.014, 0), Vector3(cos(a) * r_, 0.014, sin(a) * r_), Vector3(cos(e) * r_, 0.014, sin(e) * r_), Vector3.UP, Color.WHITE)


func _iron_chair(p: Vector3, yaw: float) -> void:
	at(p, yaw, func() -> void:      # 脸朝 +Z
		cyl("c", Vector3(0, 0.56, 0), 0.27, 0.27, 0.035, 14, TRIM)
		for k in 4:
			var a := TAU * k / 4.0 + 0.78
			rod([Vector3(cos(a) * 0.2, 0.56, sin(a) * 0.2), Vector3(cos(a) * 0.30, 0.0, sin(a) * 0.30)], 0.018, TRIM, 4)
		rod([Vector3(-0.24, 0.58, -0.14), Vector3(-0.25, 1.06, -0.26), Vector3(-0.12, 1.24, -0.30), Vector3(0.12, 1.24, -0.30), Vector3(0.25, 1.06, -0.26), Vector3(0.24, 0.58, -0.14)], 0.020, TRIM, 5)
		for k in 3:
			rod([Vector3((k - 1) * 0.11, 0.58, -0.20), Vector3((k - 1) * 0.10, 1.22, -0.30)], 0.012, TRIM, 4)
		solid(-0.28, 0.28, -0.3, 0.28, 0.9))


## 西墙根：墙洞、狗窝、水管子
func _hole_corner() -> void:
	# 墙上那个洞：上头的墙照样有，洞边是啃过似的碎砖。两边都看得见
	at(pt([-62.0, -56.85]), PI * 0.5, func() -> void:
		bx("cream", -0.50, 0.50, 1.02, 1.90, -0.12, 0.12)
		bx("c", -0.60, 0.60, 1.90, 2.0, -0.20, 0.20, CAP)
		for s: float in [-1.0, 1.0]:
			for q: Array in [[0.40, 0.0, 0.16], [0.36, 0.17, 0.13], [0.42, 0.33, 0.16], [0.34, 0.50, 0.14], [0.40, 0.66, 0.16], [0.30, 0.83, 0.17]]:
				bx("c", s * float(q[0]), s * 0.56, q[1], float(q[1]) + float(q[2]), -0.15, 0.15, [Color("#9a5a48"), Color("#8a4c3e"), Color("#b0705a")][int(float(q[1]) * 10.0) % 3])
		for k in 4:
			bx("c", -0.34 + k * 0.17, -0.18 + k * 0.17, 0.94 + 0.02 * (k % 2), 1.06, -0.15, 0.15, [Color("#9a5a48"), Color("#8a4c3e")][k % 2])
		for s: float in [-1.0, 1.0]:
			for q: Array in [[0.5, 0.14], [0.72, 0.10], [-0.62, 0.12]]:
				bc("c", Vector3(q[0], 0.05, s * (0.26 + float(q[1]))), Vector3(0.20, 0.09, 0.11), float(q[0]) * 2.0, 0.0, Color("#9a5a48")))
	stand(-60.5, -54.3, 1.0, -0.4, func() -> void:      # 狗窝
		bx("wood", -0.48, 0.48, 0.0, 0.72, -1.05, -0.05)
		prism([Vector2(-0.48, 0.72), Vector2(0.48, 0.72), Vector2(0.0, 1.10)], -1.05, -0.05, Color("#8a5f3e"))
		prism(arch(0.0, 0.46, 0.04, 0.42), -0.05, -0.04, Color("#2c2228"), Transform3D.IDENTITY, "flat")
		for s: float in [-1.0, 1.0]:
			quad("c", Vector3(s * 0.62, 0.64, 0.06), Vector3(s * 0.62, 0.64, -1.14), Vector3(0, 1.16, -1.14), Vector3(0, 1.16, 0.06), Vector3(s * 0.5, 0.86, 0).normalized(), Color("#a63f4e"))
		words("大黄", Vector3(0, 0.84, -0.03), 0.0040, Color("#f4e6c4"), 18.0)
		cyl("enamel", Vector3(0.66, 0, 0.3), 0.13, 0.16, 0.08, 10, Color("#6f9aa8"))
		solid(-0.5, 0.5, -1.1, 0.0, 1.0))
	stand(-61.4, -59.9, 1.0, 0.0, func() -> void:      # 水龙头、盘着的皮管子、雨靴
		rod([Vector3(0, 0, -0.35), Vector3(0, 0.85, -0.35), Vector3(0, 0.85, -0.18)], 0.03, Color("#7d8186"), 6)
		for k in 4:
			_ring("rubber", Vector3(0.55, 0.55 + 0.012 * k, -0.38 + 0.03 * k), 0.24 - 0.02 * k, 0.022)
		bucket(Vector3(-0.1, 0, 0.05), Color("#7f9aa2"), true)
		solid(-0.3, 0.8, -0.5, 0.25, 0.8))


# ---------------------------------------------------------------- 喷水池

var _pool_jet: Node3D

func _fountain() -> void:
	at(pt([-45.0, -55.4]), 0.0, func() -> void:
		var rim := 1.28
		lathe(Vector3.ZERO, [[rim, 0.0], [rim, 0.40], [rim + 0.09, 0.44], [rim + 0.09, 0.54], [rim - 0.12, 0.54], [rim - 0.12, 0.30]], TRIM, 28)
		lathe(Vector3.ZERO, [[0.30, 0.2], [0.18, 0.42], [0.15, 1.00], [0.30, 1.12], [0.66, 1.26], [0.70, 1.33], [0.58, 1.31], [0.12, 1.24], [0.09, 1.66], [0.20, 1.74], [0.34, 1.84], [0.30, 1.87], [0.0, 1.84]], TRIM, 18)
		ell(Vector3(0, 1.98, 0), Vector3(0.11, 0.15, 0.11), TRIM, 9, 6)
		for k in 4:      # 四只石头青蛙，蹲在池沿上往当中吐水
			var a := TAU * k / 4.0 + PI * 0.25
			at(Vector3(cos(a), 0, sin(a)) * (rim - 0.03) + Vector3(0, 0.54, 0), -a - PI * 0.5, func() -> void:
				var g := Color("#8fa088")
				ell(Vector3(0, 0.09, 0), Vector3(0.12, 0.09, 0.14), g, 9, 6)
				ell(Vector3(0, 0.17, 0.08), Vector3(0.095, 0.065, 0.085), g, 8, 5)
				for s: float in [-1.0, 1.0]:
					ell(Vector3(s * 0.055, 0.235, 0.07), Vector3.ONE * 0.032, g.lightened(0.15), 6, 4)
					ell(Vector3(s * 0.12, 0.05, -0.03), Vector3(0.05, 0.05, 0.10), g.darkened(0.1), 6, 4))
		solid(-rim, rim, -rim * 0.5, rim * 0.5, 0.6)
		solid(-rim * 0.5, rim * 0.5, -rim, rim, 0.6)
		solid(-rim * 0.8, rim * 0.8, -rim * 0.8, rim * 0.8, 0.6))
	var wet := StandardMaterial3D.new()
	wet.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	wet.albedo_color = Color("#6fb4c4")
	for q: Array in [[1.17, 0.44], [0.60, 1.315]]:
		var mi := MeshInstance3D.new()
		var disc := CylinderMesh.new()
		disc.top_radius = q[0]
		disc.bottom_radius = q[0]
		disc.height = 0.01
		disc.radial_segments = 24
		disc.rings = 0
		mi.mesh = disc
		mi.material_override = wet
		mi.position = pt([-45.0, -55.4], q[1])
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)
	var jet := StandardMaterial3D.new()
	jet.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	jet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	jet.albedo_color = Color(0.90, 0.97, 0.98, 0.72)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 10:      # 顶上散开的一圈
		var a := TAU * i / 10.0
		var d := Vector3(cos(a), 0, sin(a))
		var pts := PackedVector3Array()
		for k in 7:
			var u := k / 6.0
			pts.append(d * (0.06 + 0.52 * u) + Vector3(0, 2.05 + 0.95 * u - 1.68 * u * u, 0))
		Kit.tube_into(st, pts, 0.012, 4)
	for k in 4:      # 青蛙嘴里那四股
		var a := TAU * k / 4.0 + PI * 0.25
		var d := Vector3(cos(a), 0, sin(a))
		var pts := PackedVector3Array()
		for j in 7:
			var u := j / 6.0
			pts.append(d * lerpf(1.10, 0.42, u) + Vector3(0, 0.72 + 0.72 * u - 1.0 * u * u, 0))
		Kit.tube_into(st, pts, 0.014, 4)
	var mj := MeshInstance3D.new()
	mj.mesh = st.commit()
	mj.material_override = jet
	mj.position = pt([-45.0, -55.4])
	mj.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mj)
	_by_season.append([mj, ["spring", "summer", "autumn"]])


# ---------------------------------------------------------------- 大门外头两边的前院、马路北边那截花园

func _forecourt() -> void:
	at(Vector3.ZERO, 0.0, func() -> void:
		box_hedge(pt([-47.6, -43.9]), pt([-51.6, -43.4]), 0.9)
		box_hedge(pt([-41.8, -43.6]), pt([-40.0, -43.3]), 0.9)
		for q: Array in [[-60.6, -45.6, 0.9], [-57.2, -45.8, 0.8], [-53.6, -45.7, 0.95], [-49.6, -45.9, 0.7], [-41.6, -45.8, 0.8], [-37.5, -46.3, 0.5], [-44.0, -33.6, 0.7]]:
			bush(pt([q[0], q[1]]), q[2])
		small(func() -> void:
			for s: float in [-1.0, 1.0]:
				at(pt([-45.0 + s * 2.3, -44.9]), PI * 0.5, func() -> void: _bloom_patch(-1.3, 1.3, -0.3, 0.3, 0.0, 0.42, [Color("#8fa6d8"), Color("#f2e6d8"), Color("#e7a0ae")], 7.0))))
	tree(pt([-58.8, -44.6]), 2.6, 8.6, 2.9, "huai", 0.65)
	_back_yard()


## 两道矮墙当中的后院：从河沿翻进来，再翻一道就到梧桐路。种着两垄菜，晾着衣裳，当中踩出来一条道
func _back_yard() -> void:
	tree(pt([-44.3, -29.0]), 2.4, 7.4, 2.5, "haitang", 0.9)
	_solid_trunk(-44.3, -29.0)
	at(Vector3.ZERO, 0.0, func() -> void:
		for k in 9:      # 踩出来的道，几块垫脚的石板
			bc("flagstone", pt([-48.25 + 0.10 * sin(k * 2.1), -25.4 - k * 1.02], 0.01), Vector3(0.95, 0.05, 0.62), 0.12 * sin(k * 1.7))
		box_hedge(pt([-52.0, -27.3]), pt([-51.9, -30.2]), 1.5, 0.7)
		box_hedge(pt([-42.9, -27.2]), pt([-42.5, -31.1]), 1.5, 0.7))
	stand(-50.5, -29.0, 1.0, 0.0, func() -> void:
		for z: float in [-0.35, 0.65]:
			bx("earth", -2.6, 2.2, 0.0, 0.12, z - 0.30, z + 0.30)
			for i in 12:
				var x := -2.4 + i * 0.39
				bush_small(Vector3(x, 0.12, z), 0.16 + 0.03 * (i % 3))
		solid(-2.6, 2.2, -0.7, 0.95, 0.3))
	stand(-45.4, -31.6, 0.0, 1.0, func() -> void:
		for s: float in [-1.5, 1.5]:
			pole(Vector3(s, 0, 0), 0.035, 2.1, Color("#8a7a5a"), 0.03, 5)
			solid(s - 0.1, s + 0.1, -0.1, 0.1, 2.0)
		clothesline(Vector3(-1.5, 2.02, 0), Vector3(1.5, 2.02, 0), [[0.7, 0.8, 1.0, Color("#8fb8c4"), 0], [1.7, 0.7, 0.9, Color("#f4efe2"), 1], [2.5, 0.5, 0.8, Color("#e7b9b0"), 2]]))


## 一棵小白菜
func bush_small(p: Vector3, r_: float) -> void:
	var st := _leaf_tool()
	for k in 5:
		var a := TAU * k / 5.0
		_card(st, p + Vector3(cos(a) * r_ * 0.6, r_ * 0.7, sin(a) * r_ * 0.6), Vector3(cos(a), 0.8, sin(a)).normalized(), r_, 0.0)


# ---------------------------------------------------------------- 河沿

func _bank() -> void:
	_sign_painter()
	_river_kitchen()
	# 柳树、灯、长椅，一溜排在栏杆边上
	for q: Array in [[-10.4, -19.5], [-27.6, -20.7], [-36.4, -20.1], [-45.4, -19.5], [-54.6, -18.9]]:
		willow(pt(q), 1.3, Vector3(0.3, 0, -0.9), 2.5)
		_solid_trunk(q[0], q[1])
	for q: Array in [[-14.0, -20.1], [-32.0, -20.5], [-50.0, -19.3]]:
		iron_lamp(pt(q))
	for q: Array in [[-16.6, -21.0, 0.16, 1.0], [-41.0, -19.95, -0.07, 1.0]]:
		stand(q[0], q[1], q[2], q[3], func() -> void:
			prop("bench_park", Vector3.ZERO, 0.0, 1.4)
			solid(-0.85, 0.85, -0.3, 0.3, 0.9))
	stand(-43.15, -19.60, 0.0, 1.0, func() -> void:      # 钓鱼的老爷爷坐的凳子、装鱼的桶
		prop("stool", Vector3.ZERO, 0.1)
		bucket(Vector3(-0.5, 0, 0.3), Color("#4c7391"), true)
		solid(-0.7, 0.25, -0.2, 0.5, 0.5))
	# 写生的人留下的画架：画的就是对岸那座桥
	stand(-23.4, -20.3, -0.25, -1.0, func() -> void:
		var w_ := Color("#a9875f")
		rod([Vector3(-0.42, 0, 0.22), Vector3(-0.06, 1.95, 0)], 0.028, w_, 5)
		rod([Vector3(0.42, 0, 0.22), Vector3(0.06, 1.95, 0)], 0.028, w_, 5)
		rod([Vector3(0, 0, -0.48), Vector3(0, 1.85, 0)], 0.028, w_, 5)
		bx("c", -0.48, 0.48, 0.82, 0.88, 0.05, 0.20, w_)
		bc("c", Vector3(0, 1.28, 0.10), Vector3(0.95, 0.74, 0.03), 0.0, -0.12, Color("#f4eee0"))
		bc("flat", Vector3(0, 1.40, 0.108), Vector3(0.86, 0.40, 0.012), 0.0, -0.12, Color("#9fd0dc"))
		bc("flat", Vector3(0, 1.10, 0.144), Vector3(0.86, 0.22, 0.012), 0.0, -0.12, Color("#5f9aa8"))
		bc("flat", Vector3(0, 1.26, 0.132), Vector3(0.66, 0.035, 0.012), 0.0, -0.12, Color("#55726c"))
		for k in 5:
			r(Vector3(-0.26 + k * 0.13, 1.33, 0.126), Vector3(0.022, 0.17, 0.01), 0.0, -0.12, 0.6 if k % 2 else -0.6, Color("#55726c"), "flat")
		small(func() -> void:
			bx("c", 0.55, 0.95, 0.0, 0.14, 0.5, 0.8, Color("#7c4a34"))
			for k in 6:
				bx("flat", 0.58 + k * 0.058, 0.62 + k * 0.058, 0.14, 0.15, 0.54, 0.76, GOODS[k]))
		solid(-0.5, 0.5, -0.5, 0.3, 1.6))


## 画招牌的铺子：门口立着刚画一半的电影招牌
func _sign_painter() -> void:
	var o := villa_lot("河沿铺子", 0)
	at(o.at, o.yaw, func() -> void:
		var h: float = o.h
		var z: float = float(o.deep) * 0.5
		house(o.long, o.deep, h, {"key": "oldbrick", "seed": 41, "deep": 1.5, "rise": 0.9, "stacks": [[3.2, -0.5]], "faces": [pick({"old": [["gap", -3.9, 0.0, 3.6, 2.6], ["win", 1.2, 1.0, 1.3, 1.5, BLUE], ["door", 3.1, 1.1, 2.4, BLUE]], "now": [["gap", -3.9, 0.0, 3.6, 2.6], ["gap", 0.35, 0.45, 1.95, 2.15], ["door", 3.1, 1.1, 2.4, Color("#4a5158")]]}), [["high", 0.0, 2.0, 0.9, 0.6]], plain(o.long, o.deep, 3)[2], [["ivy", 0.2, 1.7, 0.8, 1.6, 90]]]})
		_inside(-3.85, -0.35, z, 1.45, 2.6, Color("#7f9aa0"))
		for k in 12:      # 墙上试颜色的道道
			bx("flat", -3.7 + (k % 6) * 0.5, -3.38 + (k % 6) * 0.5, 1.25 + 0.5 * int(k / 6.0), 1.6 + 0.5 * int(k / 6.0), z - 1.43, z - 1.425, GOODS[k % GOODS.size()])
		_tube_light(-2.1, 2.42, z - 0.7, 5.5, 1.2, 0.5)
		era_only(["mil"], func() -> void: _light_box("红旗美术社", -1.95, 2.96, 3.9, 0.48, z + 0.06, Color("#2f6fa0"), Color("#f6e6b0"), 0.0084))
		era_only(["old"], func() -> void:
			bx("wood", -3.9, 0.0, 2.72, 3.20, z + 0.05, z + 0.12)
			words("红旗美术社", Vector3(-1.95, 2.96, z + 0.13), 0.0088, Color("#f2d26a"), 50.0))
		era_only(["now"], func() -> void:      # 门头和隔壁一样高，窗一面到底
			_fascia("红旗美术社", 0.0, 2.95, 7.9, 0.56, z + 0.10, Color("#5b3b2b"), Color("#f2d26a"), 0.0092)
			big_pane(-3.9, -0.3, 0.06, 2.6, z - 0.06, 4)
			_inside(0.35, 2.3, z, 1.2, 2.6, Color("#cfd6d4"))
			big_pane(0.35, 2.3, 0.45, 2.6, z - 0.06, 2)
			for k in 3:
				bx("flat", 0.55 + k * 0.56, 0.99 + k * 0.56, 1.25, 1.85, z - 1.16, z - 1.15, [Color("#2E8B7A"), Color("#D9485F"), Color("#e9a63c")][k]))
		# 大画板：一男一女，远处一座桥
		at(Vector3(-2.1, 0, z + 0.35), 0.0, func() -> void:
			bc("wood", Vector3(0, 1.20, -0.06), Vector3(2.5, 1.9, 0.05), 0.0, -0.13)
			bc("flat", Vector3(0, 1.20, -0.03), Vector3(2.36, 1.76, 0.012), 0.0, -0.13, Color("#f0b25a"))
			at(Vector3(0, 0, 0.0), 0.0, func() -> void:
				var xf := Transform3D(Basis(Vector3.RIGHT, -0.13), Vector3(0, 1.2, -0.015))
				var d := func(x: float, y: float, rx: float, ry: float, col: Color, lift: float) -> void:
					prism(arc(x, y, rx, ry, 14, 0.0, TAU - 0.4), lift, lift + 0.003, col, xf, "flat")
				prism([Vector2(-1.18, -0.88), Vector2(1.18, -0.88), Vector2(1.18, -0.30), Vector2(-1.18, -0.16)], 0.0, 0.003, Color("#3f7d8a"), xf, "flat")
				for s: float in [-1.0, 1.0]:
					var x := s * 0.42 - 0.1
					prism([Vector2(x - 0.42, -0.88), Vector2(x + 0.42, -0.88), Vector2(x + 0.26, -0.28), Vector2(x - 0.26, -0.28)], 0.006, 0.009, Color("#2E8B7A") if s < 0.0 else Color("#D9485F"), xf, "flat")
					d.call(x, 0.12 if s < 0.0 else 0.06, 0.26 if s < 0.0 else 0.31, 0.25 if s < 0.0 else 0.37, Color("#3a2a28"), 0.010)
					d.call(x + s * -0.03, 0.0, 0.22, 0.27, Color("#f2cda6"), 0.014)
					prism(arc(x - s * 0.03, 0.06, 0.24, 0.23, 10, 0.25, PI - 0.25), 0.016, 0.019, Color("#3a2a28"), xf, "flat")      # 刘海
					prism(arc(x - s * 0.03, -0.11, 0.05, 0.035, 8, PI, TAU), 0.018, 0.020, Color("#a63f4e"), xf, "flat")
					for e: float in [-0.13, 0.13]:
						d.call(x + e - s * 0.03, -0.07, 0.034, 0.020, Color("#eaa08c"), 0.017)
					for e: float in [-0.08, 0.08]:
						d.call(x + e - s * 0.03, 0.03, 0.026, 0.030, Color("#2b2a33"), 0.018)
				prism([Vector2(0.62, -0.6), Vector2(1.14, -0.6), Vector2(1.14, 0.72), Vector2(0.62, 0.72)], 0.0, 0.004, Color("#efe6d2"), xf, "flat"))      # 还没上色的一条
			words("海河之恋", Vector3(-0.3, 1.88, 0.13), 0.0064, Color("#a63f4e"), 40.0)
			solid(-1.25, 1.25, -0.25, 0.30, 2.0))
		at(Vector3(-0.3, 0, z + 0.55), 0.0, func() -> void:
			small(func() -> void:
				for k in 5:
					cyl("enamel", Vector3(-0.1 + 0.24 * (k % 3), 0, 0.22 * (k / 3)), 0.09, 0.09, 0.17, 9, GOODS[k])
				rod([Vector3(0.0, 0.1, 0.0), Vector3(0.16, 0.42, 0.04)], 0.012, Color("#a9875f"), 4)))
		# 靠着墙的梯子
		for s: float in [-0.2, 0.2]:
			rod([Vector3(0.35 + s, 0, z + 0.62), Vector3(0.35 + s, 2.9, z + 0.10)], 0.026, Color("#a9875f"), 5)
		for k in 8:
			rod([Vector3(0.15, 0.35 + k * 0.33, z + 0.56 - k * 0.059), Vector3(0.55, 0.35 + k * 0.33, z + 0.56 - k * 0.059)], 0.018, Color("#a9875f"), 4))


## 河沿饭铺：灶在窗里头，蒸笼冒着气，门口两张矮桌
func _river_kitchen() -> void:
	var o := villa_lot("河沿铺子", 1)
	at(o.at, o.yaw, func() -> void:
		var h: float = o.h
		var z: float = float(o.deep) * 0.5
		house(o.long, o.deep, h, {"key": "lime", "seed": 43, "deep": 1.5, "rise": 0.9, "stacks": [[-2.6, -0.3]], "faces": [pick({"old": [["gap", -3.6, 0.95, 3.4, 1.65], ["double", 1.3, 1.5, 2.4, PLUM], ["win", 3.1, 1.0, 1.2, 1.5, PLUM], ["couplet", 1.3, 1.5, 2.4]], "now": [["gap", -3.6, 0.95, 3.4, 1.65], ["gap", 0.45, 0.0, 1.7, 2.45], ["gap", 2.50, 0.45, 1.3, 2.0]]}), [["ivy", 0.0, 1.8, 0.9, 1.5, 90]], plain(o.long, o.deep, 5)[2], [["high", 0.0, 2.0, 0.9, 0.6], ["flue", 0.7, 2.3]]]})
		_inside(-3.55, -0.25, z, 1.45, 2.6, Color("#c8a06a"))
		_shelf(-3.4, -0.5, 1.5, 2.5, z - 1.42, 0.5)
		bx("stone", -3.55, -0.25, 0.85, 0.98, z - 0.75, z + 0.18)
		for k in 2:      # 灶、蒸笼
			cyl("c", Vector3(-3.0 + k * 0.75, 0.98, z - 0.28), 0.27, 0.27, 0.10, 14, Color("#3a3a40"))
			for j in 3 - k:
				cyl("c", Vector3(-3.0 + k * 0.75, 1.08 + j * 0.13, z - 0.28), 0.25, 0.25, 0.12, 14, Color("#c79c5e"))
		steam(Vector3(-3.0, 1.55, z - 0.2), 1.0, 5)
		bx("wood", -1.5, -0.7, 0.98, 1.03, z - 0.45, z - 0.05)      # 案板、刀、葱
		bx("metal", -1.2, -0.95, 1.035, 1.045, z - 0.35, z - 0.20)
		for k in 5:
			rod([Vector3(-1.45 + k * 0.03, 1.05, z - 0.40), Vector3(-1.30 + k * 0.03, 1.06, z - 0.10)], 0.012, Color("#7fae62"), 4)
		_tube_light(-1.9, 2.42, z - 0.6, 5.5, 1.3, 0.6)
		era_only(["old", "mil"], func() -> void: awning(-3.8, 0.0, 2.62, z + 0.05, z + 1.0, 0.28, ["#D9485F", "#f2e9d6"]))
		era_only(["mil"], func() -> void: _light_box("河沿饭铺", 1.45, 2.96, 2.9, 0.48, z + 0.06, Color("#a63f4e"), Color("#f5e7c8"), 0.0084))
		era_only(["old"], func() -> void:
			bx("enamel", 0.2, 2.5, 2.72, 3.20, z + 0.05, z + 0.11, Color("#a63f4e"))
			words("河沿饭铺", Vector3(1.35, 2.96, z + 0.12), 0.0088, Color("#f5e7c8"), 50.0))
		era_only(["now"], func() -> void:
			_fascia("河沿饭铺", 0.0, 2.95, 7.9, 0.56, z + 0.10, Color("#a63f4e"), Color("#f5e7c8"), 0.0092)
			big_pane(-3.6, -0.2, 0.98, 2.6, z - 0.06, 4)
			_inside(0.45, 3.8, z, 1.2, 2.5, Color("#d8b98a"))
			big_pane(0.45, 2.15, 0.04, 2.45, z - 0.06, 2)
			big_pane(2.50, 3.80, 0.45, 2.45, z - 0.06, 1)
			scan(Vector3(2.35, 0.66, z + 0.10), 0.22))
		board("今天有\n带鱼 贴饽饽\n虾皮白菜", 2.35, 1.30, 0.62, 0.86, z + 0.05, Color("#2a463c"), Color("#f4efe2"), 0.0034)
		for x: float in [-3.9, 0.35]:
			lantern(Vector3(x, 2.35, z + 0.75), 0.9))
	for q: Array in [[-37.6, -23.1, 0.3], [-41.3, -22.85, -0.2]]:
		at(pt([q[0], q[1]]), q[2], func() -> void: _table(Vector3.ZERO, 0.0))


# ---------------------------------------------------------------- 船工房、小码头

func _hull_shape(long: float, wide: float, deep: float, col: Color, rim: Color, inner := Color("#a5825f")) -> void:
	# 一条木船：船头朝 +X，口朝上
	var st := _tool("c")
	var n := 10
	var outer: Array = []
	for i in n + 1:
		var u := float(i) / n
		var x := (u - 0.5) * long
		var w := wide * 0.5 * (0.62 if i == 0 else pow(sin(PI * clampf(u * 0.82 + 0.13, 0.0, 1.0)), 0.55)) * (0.05 if i == n else 1.0)
		var lift := 0.16 * pow(absf(u * 2.0 - 1.0), 2.4) * deep * 2.0
		outer.append([Vector3(x, deep + lift, w), Vector3(x, deep * 0.32 + lift * 0.8, w * 0.82), Vector3(x, lift * 0.7, 0.0), Vector3(x, deep * 0.32 + lift * 0.8, -w * 0.82), Vector3(x, deep + lift, -w)])
	for i in n:
		for k in 4:
			var a: Vector3 = outer[i][k]
			var c: Vector3 = outer[i + 1][k]
			var e: Vector3 = outer[i + 1][k + 1]
			var g: Vector3 = outer[i][k + 1]
			var nn := (c - a).cross(g - a).normalized()
			var away := Vector3(0, -0.6, signf((a.z + g.z)))
			if nn.dot(away) < 0.0:
				nn = -nn
			var tone := col if k in [0, 3] else col.darkened(0.18)
			_face3(st, a, c, e, nn, tone)
			_face3(st, a, e, g, nn, tone)
			_face3(st, a, c, e, -nn, inner)
			_face3(st, a, e, g, -nn, inner)
	for s in [0, 4]:
		var line_: Array = outer.map(func(row: Array) -> Vector3: return row[s])
		rod(line_, 0.035, rim, 5)
	rod([outer[0][0], outer[0][4]], 0.035, rim, 5)
	for u: float in [0.25, 0.55]:
		var x := (u - 0.5) * long
		bx("c", x - 0.14, x + 0.14, deep * 0.72, deep * 0.80, -wide * 0.44, wide * 0.44, rim.lightened(0.1))


func _jetty() -> void:
	var o := villa_lot("船工房")
	at(o.at, o.yaw, func() -> void:
		var h: float = o.h
		var z: float = float(o.deep) * 0.5
		house(o.long, o.deep, h, {"key": "oldbrick", "seed": 47, "deep": 2.2, "rise": 1.3, "tv": [[2.6, 0.2]], "faces": [[["gap", -3.7, 0.0, 4.4, 2.7], ["door", 2.0, 1.1, 2.4, GREEN], ["win", 3.3, 1.1, 1.1, 1.3, GREEN]], [["win", 0.0, 1.1, 1.2, 1.3, GREEN], ["ivy", -1.2, 1.5, 0.5, 1.3, 60]], plain(o.long, o.deep, 6)[2], [["win", 0.0, 1.1, 1.2, 1.3, GREEN], ["pipe", 1.5]]]})
		_inside(-3.65, 0.65, z, 2.15, 2.7, Color("#6a7f78"))
		# 里头墙上：桨、绳子、救生圈
		for k in 4:
			rod([Vector3(-3.3 + k * 0.28, 0.1, z - 1.98), Vector3(-3.2 + k * 0.28, 2.3, z - 2.08)], 0.024, Color("#b98a55"), 5)
			bx("c", -3.30 + k * 0.28, -3.12 + k * 0.28, 1.75, 2.4, z - 2.09, z - 2.06, [Color("#D9485F"), Color("#f2e9d6")][k % 2])
		for k in 3:
			for j in 3:
				_ring("c", Vector3(-1.6 + k * 0.62, 1.7, z - 2.10 + j * 0.05), 0.24 - j * 0.03, 0.035)
		prop("lifebuoy", Vector3(0.2, 1.35, z - 2.0), 0.0, 1.0)
		_shelf(-1.9, 0.5, 0.5, 1.3, z - 2.12, 0.4)
		_tube_light(-1.5, 2.5, z - 1.0, 6.0, 1.3, 0.5)
		bx("wood", -3.7, 0.7, 2.78, 3.24, z + 0.05, z + 0.12)
		words("船 工 房", Vector3(-1.5, 3.01, z + 0.13), 0.0094, Color("#f4e6c4"), 50.0))
	# 门口扣在架子上的船：刷了一半的漆
	stand(-55.5, -22.15, 0.07, 1.0, func() -> void:
		for x: float in [-1.0, 1.0]:
			for s: float in [-1.0, 1.0]:
				rod([Vector3(x + s * 0.24, 0, 0.0), Vector3(x, 0.62, 0.0)], 0.035, Color("#8a5f3e"), 5)
			rod([Vector3(x, 0.60, -0.55), Vector3(x, 0.60, 0.55)], 0.045, Color("#8a5f3e"), 5)
		at(Vector3(0, 1.22, 0), 0.0, func() -> void:
			var keep := frame
			frame = frame * Transform3D(Basis(Vector3.RIGHT, PI), Vector3.ZERO)
			_hull_shape(3.4, 1.15, 0.52, Color("#3f8a80"), Color("#f2e9d6"))
			_commit(self)
			frame = keep)
		small(func() -> void:
			cyl("enamel", Vector3(1.95, 0, 0.35), 0.14, 0.14, 0.24, 10, Color("#3f8a80"))
			cyl("enamel", Vector3(2.2, 0, 0.05), 0.12, 0.12, 0.2, 10, Color("#2b2a33"))
			rod([Vector3(1.95, 0.2, 0.35), Vector3(2.15, 0.55, 0.45)], 0.014, Color("#a9875f"), 4))
		solid(-1.75, 1.75, -0.62, 0.62, 1.2))
	stand(-58.9, -21.9, 0.07, 1.0, func() -> void:      # 一盘粗缆绳、木桶
		small(func() -> void:
			for k in 4:
				cyl("c", Vector3(0, k * 0.09, 0), 0.34 - 0.03 * (k % 2), 0.34 - 0.03 * (k % 2), 0.085, 12, Color("#c8b68c") if k % 2 else Color("#b39f74")))
		lathe(Vector3(-0.85, 0, -0.1), [[0.24, 0.0], [0.30, 0.34], [0.30, 0.44], [0.24, 0.78], [0.22, 0.78]], Color("#a5713f"), 12)
		for y: float in [0.16, 0.60]:
			lathe(Vector3(-0.85, 0, -0.1), [[0.275, y], [0.285, y + 0.06]], Color("#3a3a40"), 12)
		solid(-1.2, 0.35, -0.4, 0.3, 0.7))
	# 售票亭：绿木头小亭子，一口铜钟
	stand(-59.9, -20.6, 0.5, -0.6, func() -> void:
		bx("wood_green", -0.72, 0.72, 0.0, 0.98, -0.72, 0.52)
		bx("c", -0.84, 0.84, 0.98, 1.05, -0.72, 0.72, TRIM)
		for q: Array in [[-0.70, -0.70], [0.70, -0.70], [-0.70, 0.50], [0.70, 0.50]]:
			bx("enamel", float(q[0]) - 0.05, float(q[0]) + 0.05, 1.0, 2.35, float(q[1]) - 0.05, float(q[1]) + 0.05, GREEN)
		bx("cellar", -0.64, 0.64, 1.0, 2.3, -0.66, -0.30)
		for i in 4:
			side(1.4, 1.2, i, func(w: float) -> void: bx("glass", -w * 0.5 + 0.05, w * 0.5 - 0.05, 1.45 if i == 0 else 1.05, 2.3, -0.09, -0.08, Color(0.4, 0.5, 0.6)))
		bx("c", -0.84, 0.84, 2.35, 2.45, -0.84, 0.66, TRIM)
		for s: float in [-1.0, 1.0]:
			quad("c", Vector3(-0.98, 2.43, s * 0.92 - 0.1), Vector3(0.98, 2.43, s * 0.92 - 0.1), Vector3(0.0, 3.02, -0.1), Vector3(0.0, 3.02, -0.1), Vector3(0, 0.84, s * 0.54), Color("#a4553f"))
			tri("c", Vector3(s * 0.98, 2.43, -1.02), Vector3(s * 0.98, 2.43, 0.82), Vector3(0, 3.02, -0.1), Vector3(s * 0.52, 0.85, 0), Color("#b8654c"))
		bx("enamel", -0.55, 0.55, 2.08, 2.34, 0.53, 0.58, Color("#f2ecdd"))
		words("渡船 二分", Vector3(0, 2.21, 0.59), 0.0052, Color("#a63f4e"), 35.0)
		rod([Vector3(0.84, 2.3, 0.3), Vector3(1.15, 2.3, 0.3)], 0.022, GATE_IRON, 4)
		lathe(Vector3(1.10, 1.98, 0.3), [[0.13, 0.0], [0.10, 0.08], [0.08, 0.20], [0.03, 0.26]], Color("#c9a24a"), 10)
		rod([Vector3(1.10, 1.98, 0.3), Vector3(1.10, 1.62, 0.3)], 0.008, Color("#c8b68c"), 3)
		_add_lamp(Vector3(0, 2.0, 1.0), Color(1.0, 0.82, 0.54), 5.5, 1.2, 0.0)
		bx("lamp", -0.12, 0.12, 2.27, 2.30, 0.1, 0.3)
		solid(-0.84, 0.84, -0.84, 0.70, 2.4))
	# 栈桥伸到水上：木板、缆桩、挂着的轮胎
	at(pt([-62.3, -17.3]), -0.07, func() -> void:
		var wood_ := [Color("#a5825f"), Color("#98764f"), Color("#b08f6a")]
		for k in 15:
			var x := -2.1 + k * 0.30
			bx("c", x, x + 0.27, -0.10, -0.02, -4.4, 0.1, wood_[k % 3])
		for x: float in [-2.1, 0.0, 2.25]:
			for z: float in [-4.3, -2.2]:
				cyl("c", Vector3(x, -2.4, z), 0.12, 0.12, 2.9 if z < -4.0 else 2.3, 8, Color("#6b5340"))
		for x: float in [-2.1, 2.25]:
			cyl("c", Vector3(x, 0.50, -4.3), 0.15, 0.13, 0.08, 8, TRIM)
			rod([Vector3(x, 0.42, -4.3), Vector3(x * 0.95, 0.30, -2.2), Vector3(x, 0.62, 0.0)], 0.02, Color("#c8b68c"), 4)
		for x: float in [-1.2, 0.9]:
			_ring("rubber", Vector3(x, -0.45, -4.48), 0.26, 0.09))
	# 栏杆那儿的口子：铁链子挂着，船来了才放
	# 拴着的小船、渡船
	at(pt([-64.6, -13.4], -1.52), 0.35, func() -> void:
		_hull_shape(3.6, 1.25, 0.62, Color("#a63f4e"), Color("#f2e9d6"))
		rod([Vector3(-0.2, 0.62, 0.75), Vector3(0.9, 0.42, -0.5)], 0.022, Color("#b98a55"), 4))
	at(pt([-59.7, -12.2], -1.5), -0.10, func() -> void: ferry_boat("津渡 3"))


## 渡船：矮篷、一排条凳、烟囱。船头朝 +X
func ferry_boat(name_: String) -> void:
	_hull_shape(7.4, 2.6, 1.0, Color("#f2e9d6"), Color("#2E8B7A"))
	for q: Array in [[-2.1, -1.0], [-2.1, 1.0], [1.5, -1.0], [1.5, 1.0]]:
		pole(Vector3(q[0], 0.8, q[1]), 0.035, 1.9, TRIM, 0.035, 6)
	bx("c", -2.5, 1.9, 2.70, 2.80, -1.25, 1.25, Color("#2E8B7A"))
	bx("c", -2.6, 2.0, 2.66, 2.71, -1.32, 1.32, TRIM)
	for s: float in [-1.0, 1.0]:
		bx("wood", -1.9, 1.3, 1.02, 1.08, s * 0.95 - 0.2, s * 0.95 + 0.12)
	lathe(Vector3(-2.9, 0.9, 0), [[0.16, 0.0], [0.16, 1.5], [0.20, 1.55], [0.20, 1.7]], Color("#3a3a40"), 10)
	prop("lifebuoy", Vector3(0.0, 1.7, 1.24), 0.0, 0.8)
	words(name_, Vector3(1.5, 1.05, 1.12), 0.0060, Color("#2E8B7A"), 40.0)


# ---------------------------------------------------------------- 背街

func _back_lane() -> void:
	var a := [-66.0, -37.0]
	var c := [-64.0, -57.0]
	at(Vector3.ZERO, 0.0, func() -> void:
		# 墙上的爬山虎：整整一片，底下露着块蓝门牌
		var wall_at := func(y: float) -> float: return lerpf(-63.95, -62.51, (y + 40.92) / -14.42)
		for q: Array in [[-49.5, 2.9, 1.35, 430], [-46.0, 1.4, 1.2, 130], [-52.6, 1.3, 1.25, 130]]:
			at(pt([float(wall_at.call(q[0])) - 0.02, q[0]]), -PI * 0.5 + 0.10, func() -> void: _ivy_wall(0.0, 1.55, q[1], q[2], q[3]))
		at(pt([float(wall_at.call(-49.9)) - 0.02, -49.9]), -PI * 0.5 + 0.10, func() -> void:
			bx("enamel", -0.16, 0.16, 1.55, 1.75, 0.20, 0.22, Color("#2f4f8a"))
			words("背街 九号", Vector3(0, 1.65, 0.226), 0.0026, Color("#f7f1e2"), 16.0))
		# 一扇后门、一扇小角门，门口台阶
		for q: Array in [[-43.2, Color("#4d6a5c")], [-53.9, Color("#7d3a34")]]:
			at(pt([float(wall_at.call(q[0])), q[0]]), -PI * 0.5 + 0.10, func() -> void:
				bx("c", -0.66, 0.66, 0.0, 2.5, 0.10, 0.16, CAP)
				bx("enamel", -0.52, 0.52, 0.08, 2.32, 0.14, 0.20, q[1])
				for y: float in [0.28, 1.24]:
					bx("enamel", -0.40, 0.40, y, y + 0.80, 0.20, 0.212, (q[1] as Color).darkened(0.16))
				ell(Vector3(0.38, 1.10, 0.24), Vector3.ONE * 0.04, Color("#c9a24a"), 6, 4)
				bx("stone", -0.75, 0.75, 0.0, 0.10, 0.10, 0.50)
				bx("c", -0.85, 0.85, 2.50, 2.60, 0.0, 0.55, Color("#8a4a38")))
		# 西墙：粉笔写的猫名字、跑道似的数字、一个篮圈
		var west := func(y: float) -> float: return lerpf(-67.28, -65.49, (y + 40.75) / -17.91)
		at(pt([float(west.call(-44.0)), -44.0]), PI * 0.5 + 0.10, func() -> void:
			bx("c", -0.62, 0.62, 2.55, 3.35, 0.12, 0.18, Color("#f2e9d6"))
			bx("flat", -0.24, 0.24, 2.68, 3.0, 0.18, 0.186, Color("#a63f4e"))
			bx("flat", -0.19, 0.19, 2.72, 2.96, 0.186, 0.19, Color("#f2e9d6"))
			var hoop: Array = []
			for k in 15:
				hoop.append(Vector3(cos(TAU * k / 14.0) * 0.25, 2.66, 0.46 + sin(TAU * k / 14.0) * 0.25))
			rod(hoop, 0.018, Color("#d9653f"), 4)
			for k in 8:
				var g := TAU * k / 8.0
				rod([Vector3(cos(g) * 0.25, 2.65, 0.46 + sin(g) * 0.25), Vector3(cos(g + 0.3) * 0.14, 2.28, 0.46 + sin(g + 0.3) * 0.14)], 0.006, Color("#f2e9d6"), 3))
		at(pt([float(west.call(-55.2)), -55.2]), PI * 0.5 + 0.10, func() -> void:
			words("煤球\n小花  阿黄\n煤球二号", Vector3(0.0, 1.05, 0.135), 0.0036, Color("#f4f1e6"), 16.0)
			small(func() -> void:
				cyl("enamel", Vector3(0.0, 0, 0.45), 0.12, 0.15, 0.07, 12, Color("#dfe5df"))
				cyl("c", Vector3(0.0, 0.05, 0.45), 0.12, 0.12, 0.015, 12, Color("#8fc4d0"))
				cyl("enamel", Vector3(0.36, 0, 0.42), 0.10, 0.13, 0.06, 12, Color("#D9485F"))
				ell(Vector3(0.36, 0.07, 0.42), Vector3(0.07, 0.02, 0.03), Color("#c8c4b8"), 6, 4))
			prop("cat_sit", Vector3(-0.55, 0, 0.5), 0.5, 1.2)
			prop("cat_sleep", Vector3(0.9, 2.82, 0.0), 0.2, 1.2))
		at(pt([float(west.call(-49.0)), -49.0]), PI * 0.5 + 0.10, func() -> void:      # 垃圾箱、破筐，靠着墙
			prop("trash_bins", Vector3(0, 0, 0.42), 0.0, 1.0)
			solid(-0.7, 0.7, 0.12, 0.72, 1.0))
		for q: Array in [[-41.6, 0.0], [-52.2, 0.0]]:
			at(pt([float(west.call(q[0])), q[0]]), PI * 0.5 + 0.10, func() -> void:
				rod([Vector3(0, 2.3, 0.1), Vector3(0, 2.42, 0.5), Vector3(0, 2.36, 0.62)], 0.02, GATE_IRON, 4)
				lathe(Vector3(0, 2.20, 0.62), [[0.20, 0.0], [0.15, 0.07], [0.05, 0.14]], Color("#4d7a68"), 10, "enamel")
				cyl("lamp", Vector3(0, 2.13, 0.62), 0.045, 0.06, 0.1, 7)
				_add_lamp(Vector3(0, 2.1, 0.75), Color(1.0, 0.76, 0.46), 7.5, 1.4, 0.0, HIGH_LAMP)))
	# 背街北头：往河沿去的那一截
	by([-62.85, -28.67], [-61.81, -22.76], 3.0, [-64.0, -25.0], func() -> void:
		_ivy_wall(0.0, 2.1, 1.6, 0.8, 130)
		prop("bicycle", Vector3(0.2, 0, 0.36), 0.0, 1.2)
		solid(-0.9, 1.3, 0.12, 0.60, 1.0))
	by([-67.02, -33.27], [-65.15, -22.68], 4.6, [-64.0, -25.0], func() -> void:
		_say(0.0, "天天向上", Color("#3f7463"))
		_ivy_wall(2.6, 2.2, 1.0, 0.6, 80))
	by([-67.02, -33.27], [-65.15, -22.68], 8.6, [-64.0, -25.0], func() -> void:
		prop("pots_row", Vector3(0, 0, 0.36), 0.0, 1.0)
		solid(-0.6, 0.6, 0.12, 0.6, 0.6))


# ---------------------------------------------------------------- 对岸

## 对岸的树和一溜路灯；楼、栏杆底子里有
func _over_river() -> void:
	for x in range(-84, 24, 12):
		var p := pt([x + 2.0 * sin(float(x)), 11.6 + 0.6 * cos(float(x) * 0.7)])
		if absf(p.x - 3.0) > 5.0:
			tree(p, 2.3, 6.2 + 1.2 * (absi(x) % 3) * 0.6, 2.2, "willow" if absi(x) % 2 else "huai", 0.3)
	at(Vector3.ZERO, 0.0, func() -> void:
		for q: float in [-70.0, -52.0, -34.0, -16.0]:      # 一溜路灯，夜里是一串黄点
			cyl("c", Vector3(q, 0, -10.2), 0.06, 0.04, 4.4, 5, GATE_IRON)
			ell(Vector3(q, 4.5, -10.2), Vector3.ONE * 0.2, Color("#fff1cf"), 7, 5, "glow")
			halo(Vector3(q, 4.5, -10.2), 1.3, Color(1.0, 0.74, 0.42), 0.8))

func _tint_leaves() -> void:
	super._tint_leaves()
	var tones: Dictionary = {
		"haitang": {"spring": [Color("#c9788c"), Color("#f7cfd6")]},
		"ginkgo": {"autumn": [Color("#c48a1e"), Color("#ffd548")], "summer": [Color("#3d6b3f"), Color("#92b455")]},
		"ivy": {"autumn": [Color("#8c2a2c"), Color("#dc5f3a")], "summer": [Color("#2c5a42"), Color("#7ba350")]},
		"plane": {"autumn": [Color("#9a5a2c"), Color("#e2a642")], "summer": [Color("#356049"), Color("#93b257")], "spring": [Color("#55804c"), Color("#b7cf6e")]},
	}
	for f: Array in _foliage:
		var t: Dictionary = tones.get(str(f[2]), {})
		if area == "yangfang" and t.has(_season_now):
			(f[1] as ShaderMaterial).set_shader_parameter("leaf", t[_season_now][0])
			(f[1] as ShaderMaterial).set_shader_parameter("leaf2", t[_season_now][1])
