extends "res://scripts/town3d/town_park.gd"
## 「公园和花堤」的花堤：沿河四十来米，一边栏杆，一边花墙，两溜花的颜色从红一路换到紫（docs/TOWN3D.md）。
## 东头花田和花车，当中月亮门、大柳树、下水的石阶，西头渡船、旧木船、藤萝架下的秋千。

const RUN := [[-63.0, -20.0], [-80.0, -19.3], [-97.0, -18.0], [-118.0, -16.4], [-120.3, -16.2]]
const RAIL := [[-81.14, -16.6], [-99.29, -15.17], [-120.29, -13.57]]
const GAPS := [[-99.4, -96.6], [-106.3, -103.7]]      ## 栏杆让开的两处：石阶、渡船
## 花的颜色，从东到西
const BOW: Array[Color] = [Color("#d8394a"), Color("#e8663c"), Color("#f0973a"), Color("#f4c648"), Color("#f6ecc4"), Color("#f3b6c2"), Color("#dd7fa6"), Color("#a67cc4"), Color("#6f7fcc"), Color("#4f9fc4")]
const MUMS: Array[Color] = [Color("#c9542e"), Color("#e0902e"), Color("#f0c040"), Color("#f4ecd0"), Color("#c87a9a"), Color("#8c4a8a")]


static func on_line(line: Array, x: float) -> float:
	for i in line.size() - 1:
		if x <= float(line[i][0]) and x >= float(line[i + 1][0]):
			return lerpf(line[i][1], line[i + 1][1], (x - float(line[i][0])) / (float(line[i + 1][0]) - float(line[i][0])))
	return float(line[-1][1]) if x < float(line[-1][0]) else float(line[0][1])


func dike() -> void:
	_dike_ground()
	_dike_rail()
	_flower_rows()
	_flower_field()
	_flower_cart()
	_great_willow()
	_water_steps()
	_ferry_stop()
	_old_boat()
	_wisteria_swing()
	_dike_lights()
	_over_river()


func hang_rail(r_: Dictionary) -> bool:
	return area == "gongyuan" and float(r_["从"][1]) > -17.0 and float(r_["到"][0]) < -90.0 or area == "gongyuan" and float(r_["从"][1]) < -20.0


func _dike_ground() -> void:
	at(Vector3.ZERO, 0.0, func() -> void:
		for k: Array in [[2.35, "curb", 0.0125], [2.15, "setts", 0.014], [0.9, "flagstone", 0.0155]]:
			for i in RUN.size() - 1:
				slab(k[1], road_poly(Vector2(RUN[i][0], RUN[i][1]), Vector2(RUN[i + 1][0], RUN[i + 1][1]), k[0]), k[2])
		var edge := PackedVector2Array()      # 两边铺草，垫着花
		for q: Array in RUN:
			edge.append(Vector2(q[0], float(q[1]) + 2.5))
		for i in range(RUN.size() - 1, -1, -1):
			edge.append(Vector2(RUN[i][0], float(RUN[i][1]) - 2.6))
		slab("lawn", edge, 0.0105)
		for g: Array in [[-99.3, -96.5], [-106.5, -103.5]]:
			var m := (float(g[0]) + float(g[1])) * 0.5
			_poly("flagstone", [[g[0], on_line(RUN, m) + 0.5], [g[1], on_line(RUN, m) + 0.5], [g[1], on_line(RAIL, m) + 0.1], [g[0], on_line(RAIL, m) + 0.1]], 0.0165)
		_poly("flagstone", [[-96.9, -17.6], [-94.0, -17.9], [-93.9, -21.4], [-97.3, -21.2]], 0.0162))


## 白石柱子、两道铁栏杆，柱头上隔一根一只小石球
func _dike_rail() -> void:
	at(Vector3.ZERO, 0.0, func() -> void:
		var x := -81.14
		while x > -120.3:
			var x1 := maxf(x - 1.55, -120.3)
			var shut := not GAPS.any(func(g: Array) -> bool: return x1 < float(g[1]) + 0.05 and x > float(g[0]) - 0.05)
			for g: Array in GAPS:      # 贴着口子的那一格改短
				if x > float(g[1]) + 0.05 and x1 < float(g[1]):
					x1 = float(g[1])
					shut = true
				elif x1 < float(g[0]) and x > float(g[0]) + 0.05:
					x1 = float(g[0])
			var a := pt([x, on_line(RAIL, x)])
			var c := pt([x1, on_line(RAIL, x1)])
			bx("c", a.x - 0.10, a.x + 0.10, 0.0, 1.02, a.z - 0.10, a.z + 0.10, PALE_STONE)
			lathe(a + Vector3(0, 1.02, 0), [[0.07, 0.0], [0.11, 0.06], [0.09, 0.17], [0.0, 0.21]], PALE_STONE, 8)
			if shut:
				var yaw := atan2(-(c - a).z, (c - a).x)
				bc("stone", (a + c) * 0.5 + Vector3(0, 0.10, 0), Vector3(a.distance_to(c), 0.20, 0.26), yaw)
				for y: float in [0.42, 0.86]:
					rod([a + Vector3(0, y, 0), c + Vector3(0, y, 0)], 0.032, GATE_IRON, 5)
				var m := (a + c) * 0.5
				for s: float in [-0.25, 0.25]:
					rod([a.lerp(c, 0.5 + s) + Vector3(0, 0.42, 0), a.lerp(c, 0.5 + s) + Vector3(0, 0.86, 0)], 0.016, GATE_IRON, 4)
				at(m + Vector3(0, 0.64, 0), yaw, func() -> void: hoop(Vector3.ZERO, 0.15, 0.013, GATE_IRON))
			x = x1 if x1 < x else x - 1.55)


# ---------------------------------------------------------------- 花

func _hue(u: float, cols: Array) -> Color:
	var k := clampf(u, 0.0, 0.999) * (cols.size() - 1)
	return (cols[int(k)] as Color).lerp(cols[int(k) + 1], smoothstep(0.25, 0.75, k - int(k)))


## 一垄花：a、c 两头（平面图坐标），宽 wide。叶子垫底；花一季一换：春天郁金香、夏天杂花、秋天菊花，冬天盖着草
func flower_row(a: Vector2, c: Vector2, wide: float, h: float, per := 4.2, lift := 0.0) -> void:
	var run := a.distance_to(c)
	var n := maxi(1, int(run * per))
	var spots: Array = []
	var st := _leaf_tool()
	for i in n:
		var q := a.lerp(c, (i + _deco.randf_range(0.2, 0.8)) / n)
		var p := pt([q.x, q.y + _deco.randf_range(-0.5, 0.5) * wide], lift)
		spots.append(p)
		for k in 3:
			var ang := TAU * k / 3.0 + i
			_card(st, p + Vector3(cos(ang) * 0.12, h * 0.34, sin(ang) * 0.12), Vector3(cos(ang) * 0.6, 0.8, sin(ang) * 0.6).normalized(), h * 0.56, ang)
	var col := func(p: Vector3, cols: Array) -> Color: return _hue((-76.0 - p.x) / 43.0, cols)
	season_only(["summer"], func() -> void:
		for i in spots.size():
			for k in 6:
				bloom(spots[i] + Vector3(_deco.randf_range(-0.20, 0.20), h * _deco.randf_range(0.70, 1.12), _deco.randf_range(-0.20, 0.20)), _deco.randf_range(0.052, 0.080), (col.call(spots[i], BOW) as Color).lightened(_deco.randf_range(0.0, 0.20)), Vector3(sin(k * 1.9), 1.5, cos(k * 1.9)).normalized()))
	season_only(["spring"], func() -> void:      # 郁金香，里外两垄，当中隔几步插一片横的
		for s: float in [-0.5, 0.5]:
			Sheet.row(self, "bed_tulip", pt([a.x, a.y + s * wide * 0.8], lift - 0.03), pt([c.x, c.y + s * wide * 0.8], lift - 0.03), h * 1.5)
		for i in spots.size():
			if i % 3 == 0:
				Sheet.card(self, "bed_tulip", (spots[i] as Vector3) + Vector3(0, h * 0.62, 0), h * 1.9, h * 1.3, 1.2))
	season_only(["autumn"], func() -> void:
		for i in spots.size():
			for k in 3:
				bloom((spots[i] as Vector3) + Vector3(_deco.randf_range(-0.16, 0.16), h * _deco.randf_range(0.62, 0.98), _deco.randf_range(-0.16, 0.16)), 0.085, (col.call(spots[i], MUMS) as Color).lightened(0.06 * k), Vector3(sin(k * 2.1), 1.6, cos(k * 2.1)).normalized()))


func _flower_rows() -> void:
	at(Vector3.ZERO, 0.0, func() -> void:
		var keep := _leaf_kind
		_leaf_kind = "hedge"
		# 靠墙：高的在后头，矮的在前头；月亮门口、花车、大柳树、秋千让开
		for q: Array in [[-90.0, -91.0], [-98.4, -113.6]]:
			_along(q[0], q[1], -2.30, 0.30, 0.66)
			_along(q[0], q[1], -1.82, 0.30, 0.42)
		# 靠栏杆
		for q: Array in [[-74.6, -95.9], [-99.9, -103.2], [-106.8, -119.9]]:
			_along(q[0], q[1], 2.02, 0.34, 0.40)
		_leaf_kind = keep)
	at(Vector3.ZERO, 0.0, func() -> void:      # 一尺高的白石牙子拦着花
		for q: Array in [[-98.3, -113.7, -1.55], [-74.5, -96.0, 1.76], [-99.8, -103.3, 1.76], [-106.7, -120.0, 1.76]]:
			var x: float = q[0]
			while x > float(q[1]):
				var x1 := maxf(x - 3.0, q[1])
				var a := pt([x, on_line(RUN, x) + float(q[2])])
				var c := pt([x1, on_line(RUN, x1) + float(q[2])])
				bc("c", (a + c) * 0.5 + Vector3(0, 0.06, 0), Vector3(a.distance_to(c), 0.14, 0.09), atan2(-(c - a).z, (c - a).x), 0.0, CAP)
				at((a + c) * 0.5, atan2(-(c - a).z, (c - a).x), func() -> void:
					var d := 0.9 if float(q[2]) < 0.0 else 0.75
					solid(-a.distance_to(c) * 0.5, a.distance_to(c) * 0.5, -d if float(q[2]) < 0.0 else 0.0, 0.0 if float(q[2]) < 0.0 else d, 0.5))      # 从东往西搭，+z 是河那边：挡的是花，不是路
				x = x1)


func _along(x0: float, x1: float, off: float, wide: float, h: float) -> void:
	var x := x0
	while x > x1 + 0.1:
		var b0 := maxf(x - 6.0, x1)
		flower_row(Vector2(x, on_line(RUN, x) + off), Vector2(b0, on_line(RUN, b0) + off), wide, h)
		x = b0


## 东头的花田：靠墙三级花坛，一级一个颜色，正中拼一只大蝴蝶
func _flower_field() -> void:
	stand(-85.7, -21.25, 0.076, 1.0, func() -> void:
		for j in 3:
			var z0 := -0.30 + (2 - j) * 0.46
			bx("stone", -3.5 + j * 0.25, 3.5 - j * 0.25, 0.0, 0.16 + j * 0.30, z0 - 0.46, z0)
			bx("c", -3.5 + j * 0.25, 3.5 - j * 0.25, 0.16 + j * 0.30, 0.21 + j * 0.30, z0 - 0.05, z0 + 0.02, CAP)
		solid(-3.55, 3.55, -0.9, 0.66, 0.9)
		var keep := _leaf_kind
		_leaf_kind = "hedge"
		for j in 3:
			var z := -0.30 + (2 - j) * 0.46 - 0.24
			var y := 0.16 + j * 0.30
			var half := 3.35 - j * 0.25
			var st := _leaf_tool()
			for i in 24:
				_card(st, Vector3(lerpf(-half, half, (i + 0.5) / 24.0), y + 0.13, z + 0.08 * ((i % 2) * 2 - 1)), Vector3(0.3, 0.8, 0.5).normalized(), 0.19, _deco.randf() * TAU)
			for s: Array in [["spring", "bed_tulip"], ["summer", ["bed_mix", "bed_lavender", "bed_rose"][j]]]:
				season_only([s[0]], func() -> void:
					for q: Array in [[0.13, 0.40], [-0.02, 0.46], [-0.16, 0.50]]:
						Sheet.row(self, s[1], Vector3(-half + 0.05, y, z + float(q[0])), Vector3(half - 0.05, y, z + float(q[0])), q[1]))
			season_only(["autumn"], func() -> void:
				for k in 96:
					bloom(Vector3(lerpf(-half, half, (k + 0.5) / 96.0), y + 0.25 + 0.04 * (k % 2), z + _deco.randf_range(-0.14, 0.14)), 0.092, ([Color("#c9542e"), Color("#f0c040"), Color("#8c4a8a")][j] as Color).lightened(0.07 * (k % 4)), Vector3(0.2 * (k % 4 - 1.5), 1.0, 0.45).normalized()))
		_leaf_kind = keep
		# 蝴蝶：铁丝架子上扎的花
		season_only(["spring", "summer", "autumn"], func() -> void:
			for e: float in [-1.0, 1.0]:
				for q: Array in [[0.46, 1.86, 0.44, 0.40, Color("#f0973a")], [0.36, 1.32, 0.30, 0.28, Color("#d8394a")]]:
					for k in 16:
						var a := TAU * k / 16.0
						bloom(Vector3(e * (float(q[0]) + cos(a) * float(q[2])), float(q[1]) + sin(a) * float(q[3]), -0.55), 0.100, (q[4] as Color).lightened(0.12 * (k % 2)), Vector3.BACK, "c")
					for k in 7:
						var a := TAU * k / 7.0
						bloom(Vector3(e * (float(q[0]) + cos(a) * float(q[2]) * 0.48), float(q[1]) + sin(a) * float(q[3]) * 0.48, -0.53), 0.115, Color("#f6ecc4") if k % 2 else Color("#a67cc4"), Vector3.BACK, "c")
			for k in 6:
				ell(Vector3(0, 1.16 + k * 0.17, -0.52), Vector3(0.07, 0.10, 0.06), Color("#3f6b58"), 6, 4))
		for e: float in [-1.0, 1.0]:
			rod([Vector3(e * 0.03, 2.1, -0.55), Vector3(e * 0.16, 2.42, -0.55), Vector3(e * 0.28, 2.46, -0.55)], 0.014, Color("#3f6b58"), 4)
			rod([Vector3(e * 0.5, 0.7, -0.62), Vector3(e * 0.5, 1.9, -0.60)], 0.02, GATE_IRON, 4))


## 卖花的三轮车：一桶一桶的鲜切花
func _flower_cart() -> void:
	stand(-76.5, -21.0, 0.05, 1.0, func() -> void:
		handcart()
		for i in 7:
			var x := -0.62 + (i % 4) * 0.42 + (0.2 if i > 3 else 0.0)
			var z := 0.24 if i > 3 else -0.20
			lathe(Vector3(x, 0.62, z), [[0.11, 0.0], [0.145, 0.27], [0.155, 0.29], [0.13, 0.26]], [Color("#8fa6ac"), Color("#4c7391"), Color("#c9c2b0")][i % 3], 9)
			_posy(Vector3(x, 0.98, z), 0.19, BOW[(i * 3) % 10])
			_posy(Vector3(x + 0.03, 1.10, z - 0.02), 0.15, BOW[(i * 3 + 1) % 10])
		for s: float in [-0.66, 0.78]:
			pole(Vector3(s, 0.62, -0.44), 0.02, 1.72, WOOD_L, 0.02, 5)
			pole(Vector3(s, 0.62, 0.44), 0.02, 1.58, WOOD_L, 0.02, 5)
		awning(-0.85, 0.97, 2.20, -0.60, 0.66, 0.22, [Color("#8fb89a"), Color("#f6f0e2")], 0.26)
		board(pick({"old": "鲜花 一毛一枝", "mil": "鲜花 一元一枝", "now": "鲜花 五元一枝"}), 0.06, 0.40, 0.92, 0.24, 0.50, Color("#f2ecdd"), Color("#a63f4e"), 0.0032, GREEN)
		era_only(["now"], func() -> void: scan(Vector3(0.72, 0.40, 0.55), 0.20))
		small(func() -> void:      # 地上等着装的几桶
			for i in 3:
				lathe(Vector3(1.35 + 0.05 * i, 0.0, -0.4 + i * 0.36), [[0.12, 0.0], [0.15, 0.30], [0.13, 0.28]], [Color("#4c7391"), Color("#c9c2b0"), Color("#8fa6ac")][i], 9)
				_posy(Vector3(1.35 + 0.05 * i, 0.38, -0.4 + i * 0.36), 0.20, BOW[(i * 4 + 2) % 10]))
		solid(-1.2, 1.55, -0.62, 0.62, TALL))


# ---------------------------------------------------------------- 柳树、水边

func _great_willow() -> void:
	willow(pt([-91.9, -20.25]), 1.85, Vector3(-0.4, 0, -1.6), 2.5)
	at(pt([-91.9, -20.25]), 0.0, func() -> void:
		solid(-0.42, 0.42, -0.42, 0.42, 3.0)
		for k in 9:      # 树根一圈石头当凳子
			var a := TAU * k / 9.0
			if sin(a) > -0.45:
				continue
			_boulder(Vector3(cos(a) * 1.05, -0.02, sin(a) * 1.05), Vector3(0.30, 0.40, 0.26), Color("#9a958a"), Color("#c6bfae"), Color("#6f7a66"), 7))
	stand(-91.9, -19.78, 0.0, 1.0, func() -> void:      # 树皮上刻着的两个名字，旁边一个歪的心
		small(func() -> void:
			words("青", Vector3(-0.09, 1.34, -0.06), 0.0016, Color("#d8c49a"), 8.0)
			words("梅", Vector3(0.10, 1.32, -0.06), 0.0016, Color("#d8c49a"), 8.0)))


## 下水的石阶：八级，两边有墙，底下一级没在水里
func _water_steps() -> void:
	var y := on_line(RAIL, -98.0)
	at(pt([-98.0, y]), -0.077, func() -> void:
		for k in 9:
			bx("stone", -1.25, 1.25, -2.4, -0.02 - k * 0.19, -0.32 * (k + 1), -0.32 * k, Color(1.0, 0.99, 0.95) if k < 7 else Color(0.70, 0.76, 0.66))
		for s: float in [-1.0, 1.0]:
			bx("stone", s * 1.25, s * 1.52, -2.4, 0.0, -1.2, 0.0)
			bx("stone", s * 1.25, s * 1.52, -2.4, -0.85, -2.95, -1.2)
			cyl("c", Vector3(s * 1.38, -0.85, -2.7), 0.10, 0.08, 0.34, 8, IRON)
		_chain(Vector3(-1.38, 0.72, 0.0), Vector3(1.38, 0.72, 0.0))
		solid(-1.5, 1.5, -0.12, 0.12, 0.7)
		small(func() -> void:      # 搁在石阶上的搓板、一只折的纸船漂着
			bc("c", Vector3(0.7, -0.10, -0.75), Vector3(0.26, 0.03, 0.44), 0.2, 0.3, Color("#b98a55"))
			at(Vector3(-0.5, -1.50, -3.2), 0.7, func() -> void:
				for s: float in [1.0, -1.0]:
					quad("c", Vector3(-0.20, 0.10, 0), Vector3(0.20, 0.10, 0), Vector3(0.10, 0.0, s * 0.05), Vector3(-0.10, 0.0, s * 0.05), Vector3(0, -0.3, s).normalized(), Color("#f6f2e6"))
					tri("c", Vector3(-0.09, 0.04, 0), Vector3(0.09, 0.04, 0), Vector3(0, 0.19, 0), Vector3(0, 0, s), Color("#fffdf6")))))


func _chain(a: Vector3, c: Vector3) -> void:
	rod([a, a.lerp(c, 0.25) - Vector3(0, 0.13, 0), a.lerp(c, 0.5) - Vector3(0, 0.18, 0), a.lerp(c, 0.75) - Vector3(0, 0.13, 0), c], 0.016, IRON, 4)


## 渡船：河湾石阶这一站。跳板、浮码头、蓝白的船
func _ferry_stop() -> void:
	var y := on_line(RAIL, -105.0)
	at(pt([-105.0, y]), -0.077, func() -> void:
		var wood_ := [Color("#a5825f"), Color("#98764f"), Color("#b08f6a")]
		for k in 9:      # 跳板往下斜
			var u := k / 9.0
			bc("c", Vector3(0, -0.06 - u * 1.02, -0.20 - u * 2.1), Vector3(1.5, 0.05, 0.22), 0.0, 0.0, wood_[k % 3])
		for s: float in [-1.0, 1.0]:
			rod([Vector3(s * 0.78, 0.86, -0.1), Vector3(s * 0.78, -0.16, -2.2)], 0.022, GATE_IRON, 4)
			rod([Vector3(s * 0.78, -0.16, -2.2), Vector3(s * 0.78, -1.1, -2.2)], 0.022, GATE_IRON, 4)
		for k in 14:
			bx("c", -2.1 + k * 0.30, -1.83 + k * 0.30, -1.22, -1.12, -3.9, -2.2, wood_[(k + 1) % 3])
		for x: float in [-1.6, 0.0, 1.6]:
			cyl("c", Vector3(x, -1.75, -3.0), 0.34, 0.34, 0.5, 10, Color("#4c7391"))
		for x: float in [-1.9, 1.9]:
			cyl("c", Vector3(x, -2.4, -3.8), 0.10, 0.10, 2.3, 7, Color("#6b5340"))
			_ring("rubber", Vector3(x * 0.5, -1.30, -3.94), 0.24, 0.08)
		_chain(Vector3(-1.3, 0.72, 0.0), Vector3(1.3, 0.72, 0.0))
		solid(-1.35, 1.35, -0.12, 0.12, 0.7)
		at(Vector3(0.6, -1.5, -5.5), 0.02, func() -> void: ferry_boat("津渡 5"))
		at(Vector3(1.62, 0, 0.55), 0.0, func() -> void:      # 站牌
			pole(Vector3.ZERO, 0.045, 2.75, Color("#f2e9d6"), 0.04, 7)
			for f: float in [0.0, PI]:
				at(Vector3.ZERO, f, func() -> void:
					bx("enamel", -0.46, 0.46, 2.05, 2.62, 0.045, 0.075, Color("#4c7391"))
					words("渡 船", Vector3(0, 2.46, 0.085), 0.0046, Color("#f7f1e2"), 35.0)
					words("河湾石阶", Vector3(0, 2.20, 0.085), 0.0036, Color("#f7f1e2"), 30.0))
			lathe(Vector3(0.32, 1.66, 0), [[0.12, 0.0], [0.09, 0.08], [0.07, 0.18], [0.03, 0.24]], Color("#c9a24a"), 10)
			rod([Vector3(0, 1.94, 0), Vector3(0.32, 1.94, 0)], 0.018, GATE_IRON, 4)
			rod([Vector3(0.32, 1.66, 0), Vector3(0.32, 1.34, 0)], 0.007, Color("#c8b68c"), 3)
			solid(-0.15, 0.4, -0.15, 0.15, 1.0)))


## 拴着的旧木船：漆掉光了，船肚子里积着雨水和落叶，船头让人种了一丛花
func _old_boat() -> void:
	var y := on_line(RAIL, -101.5)
	at(pt([-101.5, y]), -0.077, func() -> void:
		at(Vector3(0.2, -1.55, -2.0), 0.12, func() -> void:
			_hull_shape(3.8, 1.35, 0.66, Color("#8a7356"), Color("#a89272"), Color("#7a654c"))
			_poly_boat(0.20, Color("#5f7a72"))
			rod([Vector3(-0.5, 0.66, 0.74), Vector3(1.0, 0.50, -0.55)], 0.022, Color("#a5825f"), 4)
			small(func() -> void:
				for i in 8:
					bc("flat", Vector3(_deco.randf_range(-1.0, 0.6), 0.215, _deco.randf_range(-0.3, 0.3)), Vector3(0.10, 0.004, 0.06), _deco.randf() * TAU, 0.0, Color("#c9a94a"))
				_posy(Vector3(1.05, 0.62, 0), 0.24, Color("#f2c84e"))
				_posy(Vector3(0.75, 0.55, 0.1), 0.20, Color("#f6ecc4"))))
		cyl("c", Vector3(0.9, 0.0, 0.34), 0.12, 0.10, 0.36, 9, IRON)
		ell(Vector3(0.9, 0.38, 0.34), Vector3(0.15, 0.05, 0.15), IRON, 9, 5)
		rod([Vector3(0.9, 0.24, 0.34), Vector3(1.2, 0.14, -0.1), Vector3(1.7, -0.5, -1.0), Vector3(1.95, -0.85, -1.75)], 0.022, Color("#c8b68c"), 4)
		solid(0.74, 1.06, 0.18, 0.50, 0.5))


func _poly_boat(y: float, col: Color) -> void:
	var n := 8
	for i in n:
		var x0 := lerpf(-1.45, 1.25, float(i) / n)
		var x1 := lerpf(-1.45, 1.25, float(i + 1) / n)
		var w := func(x: float) -> float: return 0.50 * sqrt(maxf(0.02, 1.0 - pow((x + 0.2) / 1.75, 2.0)))
		quad("flat", Vector3(x0, y, -w.call(x0)), Vector3(x1, y, -w.call(x1)), Vector3(x1, y, w.call(x1)), Vector3(x0, y, w.call(x0)), Vector3.UP, col)


# ---------------------------------------------------------------- 藤萝架下的秋千

func _wisteria_swing() -> void:
	stand(-116.6, -17.95, 0.07, 1.0, func() -> void:
		var wood_ := Color("#8a5f3e")
		for x: float in [-1.75, 1.75]:
			for z: float in [-0.75, 0.75]:
				cyl("c", Vector3(x, 0, z), 0.085, 0.075, 2.95, 8, wood_)
				bx("stone", x - 0.15, x + 0.15, 0.0, 0.16, z - 0.15, z + 0.15)
			solid(x - 0.14, x + 0.14, -0.9, 0.9, 2.6)
		for z: float in [-0.75, 0.75]:
			bx("c", -2.25, 2.25, 2.90, 3.03, z - 0.06, z + 0.06, wood_)
		for k in 9:
			var x := -2.0 + k * 0.5
			bx("c", x - 0.035, x + 0.035, 3.03, 3.12, -1.15, 1.15, wood_.lightened(0.08))
		for s: float in [-1.0, 1.0]:      # 双人座的秋千，一根横梁两根绳
			rod([Vector3(s * 0.62, 2.92, 0.0), Vector3(s * 0.60, 0.52, 0.04)], 0.016, Color("#c8b68c"), 4)
		bx("c", -1.75, 1.75, 2.80, 2.90, -0.05, 0.05, wood_)
		for k in 3:
			bx("c", -0.68, 0.68, 0.49, 0.54, -0.20 + k * 0.14, -0.08 + k * 0.14, Color("#d9485f") if k % 2 else Color("#e2687a"))
		var keep := _leaf_kind
		_leaf_kind = "ivy"
		var st := _leaf_tool()
		for i in 210:      # 架上的叶子
			var p := Vector3(_deco.randf_range(-2.35, 2.35), 3.10 + _deco.randf_range(-0.10, 0.28), _deco.randf_range(-1.25, 1.25))
			_card(st, p, Vector3(_deco.randf_range(-0.5, 0.5), 1.0, _deco.randf_range(-0.5, 0.5)).normalized(), _deco.randf_range(0.15, 0.24), _deco.randf() * TAU)
		for x: float in [-1.75, 1.75]:
			for i in 26:
				var a := _deco.randf() * TAU
				_card(st, Vector3(x + cos(a) * 0.12, _deco.randf_range(0.3, 2.9), -0.75 + sin(a) * 0.12), Vector3(cos(a), 0.4, sin(a)).normalized(), 0.14, _deco.randf() * TAU)
		_leaf_kind = keep
		season_only(["spring", "summer"], func() -> void:      # 一串一串垂下来的藤萝花
			for i in 58:
				var p := Vector3(_deco.randf_range(-2.3, 2.3), 3.06, _deco.randf_range(-1.15, 1.15))
				var ln := _deco.randf_range(0.55, 0.95) * (0.55 if absf(p.x) < 0.9 and absf(p.z) < 0.5 else 1.0)      # 秋千上头的短一截，不打头
				Sheet.cross(self, "wisteria", p, ln * 0.40, ln, _deco.randf() * PI, [Color.WHITE, Color(1.14, 1.10, 1.06), Color(1.1, 0.94, 1.04)][i % 3])))
	# 西头那堵墙前头：一只石鼓、几盆花
	stand(-119.6, -15.3, 1.0, 0.0, func() -> void:
		for k in 3:
			lathe(Vector3(-0.5 + k * 0.5, 0, 0.1 * (k % 2)), [[0.15, 0.0], [0.21, 0.26], [0.22, 0.30], [0.19, 0.28]], Color("#b0623f"), 10)
			_posy(Vector3(-0.5 + k * 0.5, 0.34, 0.1 * (k % 2)), 0.24, [Color("#d9485f"), Color("#f2c84e"), Color("#a67cc4")][k])
		solid(-0.75, 0.75, -0.2, 0.35, 0.6))


func _dike_lights() -> void:
	for x: float in [-76.0, -88.5, -95.9, -110.6, -119.4]:
		iron_lamp(pt([x, on_line(RUN, x) + 2.15]), 3.4)
	for q: Array in [[-89.0, -1.0], [-112.0, 1.0]]:      # 朝河的长椅
		stand(q[0], on_line(RUN, q[0]) + (1.15 if float(q[1]) > 0.0 else 1.15), 0.08, 1.0, func() -> void:
			prop("bench_park", Vector3.ZERO, 0.0, 1.4)
			solid(-0.85, 0.85, -0.3, 0.3, 0.9))
	season_only(["winter"], func() -> void:      # 冬天没花，挂一溜红灯笼
		for k in 11:
			var x := -100.5 - k * 1.75
			_wire(pt([x, on_line(RUN, x) - 1.9], 3.3), pt([x - 1.75, on_line(RUN, x - 1.75) - 1.9], 3.3), 0.12)
			red_lamp(pt([x - 0.87, on_line(RUN, x - 0.87) - 1.9], 3.18), 0.8)
			if k % 3 == 0:
				pole(pt([x, on_line(RUN, x) - 1.9]), 0.035, 3.35, OLDWOOD, 0.03, 5))
	at(Vector3.ZERO, 0.0, func() -> void:      # 花上头飞的蝴蝶：夏天
		season_only(["spring", "summer"], func() -> void:
			for i in 9:
				var x := -84.0 - i * 3.9
				var p := pt([x, on_line(RUN, x) + (1.9 if i % 2 else -1.7)], 0.85 + 0.14 * (i % 3))
				for s: float in [-1.0, 1.0]:
					tri("flat", p, p + Vector3(s * 0.055, 0.03, 0.035), p + Vector3(s * 0.045, 0.02, -0.035), Vector3.UP, [Color("#f6f2e6"), Color("#f2c84e"), Color("#8fc0e0")][i % 3])))


## 对岸：树和一溜路灯，西头这一段底子里没有
func _over_river() -> void:
	if area != "gongyuan":
		super._over_river()
		return
	for x in range(-136, -62, 11):
		var p := pt([x + 2.0 * sin(float(x)), 11.8 + 0.6 * cos(float(x) * 0.7)])
		tree(p, 2.3, 6.2 + 1.2 * (absi(x) % 3) * 0.6, 2.2, "willow" if absi(x) % 2 else "huai", 0.3)
	at(Vector3.ZERO, 0.0, func() -> void:
		for q: float in [-128.0, -110.0, -92.0, -74.0]:
			cyl("c", Vector3(q, 0, -10.6), 0.06, 0.04, 4.4, 5, GATE_IRON)
			ell(Vector3(q, 4.5, -10.6), Vector3.ONE * 0.2, Color("#fff1cf"), 7, 5, "glow")
			halo(Vector3(q, 4.5, -10.6), 1.3, Color(1.0, 0.74, 0.42), 0.8))


## 我们这三块里圆的东西一律多切几刀：灯罩、气球、滑梯、鸭子船，凑近了边上不见棱
func _ours() -> bool:
	return area in ["yangfang", "zaoshi", "gongyuan"]


func ell(c: Vector3, rr: Vector3, col: Color, seg := 12, rings := 8, key := "c") -> void:
	var big := maxf(rr.x, maxf(rr.y, rr.z))
	if _ours() and big > 0.16:
		seg = maxi(seg, 20 if big > 0.45 else 15)
		rings = maxi(rings, 12 if big > 0.45 else 9)
	super.ell(c, rr, col, seg, rings, key)


func lathe(base: Vector3, prof: Array, col: Color, seg := 14, key := "c") -> void:
	if _ours():
		var wide := 0.0
		for q: Array in prof:
			wide = maxf(wide, float(q[0]))
		if wide > 0.06:
			seg = maxi(seg, 20 if wide > 0.40 else (15 if wide > 0.15 else 10))
	super.lathe(base, prof, col, seg, key)


const PACK := [Color("#8c2f24"), Color("#2f5c50"), Color("#5f8f5c"), Color("#d99a34"), Color("#c8503a"), Color("#e6a2ac"), Color("#e0b43e"), Color("#dcebf0"), Color("#a8392c"), Color("#5a92c0"), Color("#ece4d2"), Color("#4f9a84"), Color("#dfb850"), Color("#2b3f6c"), Color("#b0342e"), Color("#e07a34")]


## 一架子货：一样货两三件挨着，脸上是总图画的包装（label），有纸盒、有铁听、有玻璃瓶
func _shelf(x0: float, x1: float, y0: float, y1: float, z: float, step := 0.42, deep := 0.26) -> void:
	if not _ours():
		super._shelf(x0, x1, y0, y1, z, step, deep)
		return
	bx("wood", x0 - 0.03, x0, y0, y1, z, z + deep)
	bx("wood", x1, x1 + 0.03, y0, y1, z, z + deep)
	var y := y0
	var front := z + deep - 0.03
	while y < y1 - 0.1:
		bx("wood", x0, x1, y, y + 0.025, z, z + deep)
		bx("wood", x0, x1, y - 0.01, y + 0.03, z + deep, z + deep + 0.012)
		var x := x0 + 0.03
		while x < x1 - 0.14:
			var kind := _rng.randi() % 16
			var w := _rng.randf_range(0.12, 0.19)
			var hh := minf(w * _rng.randf_range(1.2, 1.5), step - 0.08)
			var round_ := kind in [0, 1, 8, 9, 11, 15]      # 酱油香醋辣酱是瓶，奶粉罐头是听
			for k in 2 + _rng.randi() % 2:
				if x + w < x1 - 0.02:
					var c := x + w * 0.5
					if round_:
						cyl("c", Vector3(c, y + 0.025, front - w * 0.5), w * 0.47, w * 0.47, hh * 0.80, 9, PACK[kind])
						cyl("c", Vector3(c, y + 0.025 + hh * 0.80, front - w * 0.5), w * 0.40, w * 0.20 if kind in [0, 1, 15] else w * 0.44, hh * 0.20, 8, Color("#d9b25a") if kind in [0, 1, 15] else Color("#c9cfd2"))
						Sheet.part(self, "label", kind, 16, Vector3(c, y + 0.025 + hh * 0.42, front + 0.002), w * 0.62, hh * 0.64)
					else:
						bx("c", x + 0.003, x + w - 0.003, y + 0.025, y + 0.025 + hh, z + 0.05, front, PACK[kind])
						Sheet.part(self, "label", kind, 16, Vector3(c, y + 0.025 + hh * 0.5, front + 0.003), w - 0.008, hh - 0.006)
				x += w + 0.008
			x += 0.02
		y += step


## 院门：门上倒过来是个福字，门边贴一张年画
func _yard_door(no: String, col: Color, red := true, open_ := false) -> void:
	super._yard_door(no, col, red, open_)
	if _ours() and red:
		Sheet.card(self, "fu", Vector3(-0.27, 1.62, 0.078), 0.36, 0.36)
		if not open_:
			Sheet.card(self, "fu", Vector3(0.27, 1.62, 0.078), 0.36, 0.36)
