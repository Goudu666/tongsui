extends "res://scripts/town3d/town_old.gd"
## 河沿、铁桥、茶社的门洞（docs/TOWN3D.md）：从胡同、街里钻出来，走到这儿一下子敞亮。
## 北河沿一面是晒着太阳的墙，一面是栏杆、柳树、水；铁桥当中能站住看四面；桥那头分两条路，一边小洋楼，一边市中心。

const BANK_WALL := [[-24.75, 13.4], [0.25, 13.4]]
const IRON_GREEN := Color("#55726c")

static func in_bank(w: Dictionary) -> bool:
	var a: Array = w["从"]
	return absf(float(a[0]) + 24.75) < 0.01 or absf(float(a[0]) - 5.65) < 0.1 or absf(float(a[0]) - 3.1) < 0.01


func bank() -> void:
	_teahouse()
	_bank_wall()
	_bank_edge()
	_bank_boats()
	_slope()
	_south_head()
	willow(pt([-26.0, 9.1]), 1.25, Vector3(0.5, 0, 0.9), 2.5)
	willow(pt([-1.7, 9.15]), 1.2, Vector3(-0.4, 0, 1.0), 2.5)
	willow(pt([-13.4, 14.9]), 1.45, Vector3(0.2, 0, 1.3), 2.7)
	willow(pt([-33.5, 9.6]), 1.3, Vector3(0.3, 0, 0.8), 2.5)
	willow(pt([-41.0, 9.8]), 1.15, Vector3(-0.2, 0, 0.8), 2.5)
	willow(pt([9.4, 11.0]), 1.3, Vector3(0.5, 0, 0.8), 1.2)


# ---------------------------------------------------------------- 茶社

## 正脸朝西对着门前街，背面朝东对着东大街，一层当中开着门洞：宽 3、高 2.8，茶座的门在门洞里
func _teahouse() -> void:
	var o := lot_of("茶社")
	var red := Color("#8a4a34")
	at(o.at, -PI * 0.5, func() -> void:
		var l: float = o.deep
		var d: float = o.long
		var h: float = o.h
		var gx := float(P0["茶社门洞"]["从"][1]) - (o.at as Vector3).z * -1.0      # 门洞正中离楼正中多远（往北）
		for i in 4:
			side(l, d, i, func(w: float) -> void:
				if i % 2:
					var it: Array = []
					for f in 2:
						it.append(["win", 0.0, 1.0 + f * 3.0, 1.2, 1.4, red])
					face(w, h, "yang", it)
					bx("wood", -w * 0.5, w * 0.5, 3.05, 3.25, 0.0, 0.10)
				else:
					_tea_front(w, h, -gx if i == 0 else gx, i == 0))
		at(Vector3(-gx, 0, 0), 0.0, func() -> void: _tea_gate(d))
		for q: Array in [[-l * 0.5 + 0.26, -gx - 1.62], [-gx + 1.62, l * 0.5 - 0.26]]:
			bx("cellar", q[0], q[1], 0.0, 3.0, -d * 0.5 + 0.26, d * 0.5 - 0.26)
		bx("cellar", -l * 0.5 + 0.26, l * 0.5 - 0.26, 3.0, h - 0.02, -d * 0.5 + 0.26, d * 0.5 - 0.26)
		pitched(l, d, h, 1.5, "lime", 0.7))


## 一面：底下木板壁、格子窗，当中的门洞；上头一溜格子窗、腰檐、招牌、灯笼。c 门洞正中
func _tea_front(w: float, h: float, c: float, west: bool) -> void:
	var red := Color("#8a4a34")
	var it: Array = [["gap", c - 1.5, 0.0, 3.0, 2.8]]
	for k in 5:
		it.append(["win", -4.6 + k * 2.3, 4.0, 1.7, 1.6, red])
	var low: Array = []
	for x: float in [-4.9, -2.95, 2.55, 4.6]:
		if absf(x - c) > 2.3:
			low.append(x)
			it.append(["win", x, 1.0, 1.5, 1.6, red])
	face(w, h, "yang", it)
	bx("wood", -w * 0.5, w * 0.5, 3.05, 3.25, 0.0, 0.10)
	for x: float in low:
		bx("wood", x - 0.85, x + 0.85, 0.34, 0.98, 0.0, 0.05)
		for s: float in [-0.92, 0.92]:
			bx("wood", x + s - 0.09, x + s + 0.09, 0.34, 3.05, 0.0, 0.05)
		for q in 5:
			rod([Vector3(x - 0.64 + q * 0.32, 1.0, 0.0), Vector3(x - 0.64 + q * 0.32, 2.6, 0.0)], 0.018, Color("#7a3a2c"), 4)
	for k in 5:
		var cx := -4.6 + k * 2.3
		for q in 5:
			rod([Vector3(cx - 0.72 + q * 0.36, 4.0, 0.0), Vector3(cx - 0.72 + q * 0.36, 5.6, 0.0)], 0.018, Color("#7a3a2c"), 4)
		for q: float in [4.45, 5.15]:
			rod([Vector3(cx - 0.85, q, 0.0), Vector3(cx + 0.85, q, 0.0)], 0.018, Color("#7a3a2c"), 4)
	# 门洞一圈：石头门框、木过梁
	for s: float in [-1.0, 1.0]:
		bx("stone", c + s * 1.62 - 0.16, c + s * 1.62 + 0.16, 0.0, 2.84, -0.10, 0.10)
		bx("stone", c + s * 1.62 - 0.24, c + s * 1.62 + 0.24, 0.0, 0.46, -0.10, 0.20)
	bx("wood", c - 1.86, c + 1.86, 2.78, 3.05, -0.10, 0.14)
	at(Vector3(0, 3.35, 0), 0.0, func() -> void:      # 腰檐
		quad(along("rooftile"), Vector3(-w * 0.5, -0.28, 0.95), Vector3(w * 0.5, -0.28, 0.95), Vector3(w * 0.5, 0.22, 0.0), Vector3(-w * 0.5, 0.22, 0.0), Vector3(0, 0.88, 0.47))
		bx("wood", -w * 0.5, w * 0.5, -0.36, -0.28, 0.80, 0.95))
	for x: float in [-5.5, c - 1.95, c + 1.95, 5.5]:
		pole(Vector3(x, 0, 0.85), 0.07, 3.05, red, 0.07, 8)
		solid(x - 0.1, x + 0.1, 0.75, 0.95, 3.0)
	board("河 畔 茶 社", c, 3.66, 3.4, 0.66, 0.98, Color("#3a2a24"), Color("#e8bf62"), 0.0098, red)
	for x: float in [c - 3.3, c - 1.2, c + 1.2, c + 3.3]:
		lantern(Vector3(x, 3.02, 0.8), 1.1)
		halo(Vector3(x, 2.6, 0.8), 0.8, Color(1.0, 0.42, 0.24), 0.7)
	_add_lamp(Vector3(c, 2.5, 1.2), Color(1.0, 0.62, 0.36), 8.0, 1.5)
	_blade(c + (2.6 if west else -2.6), 2.2, "茶", Color("#efe0b8"), Color("#8a3a30"), 0.72, 0.56)
	var far := -1.0 if c > 0.0 else 1.0      # 宽的那半边摆茶座
	bx("wood", minf(c + far * 2.1, far * 5.4), maxf(c + far * 2.1, far * 5.4), 0.42, 0.50, 0.72, 0.95)
	solid(minf(c + far * 2.1, far * 5.4), maxf(c + far * 2.1, far * 5.4), 0.7, 0.95, 0.5)
	if west:
		prop("chess_table", Vector3(far * 3.4, 0, 1.7), 0.2)
		prop("planter_long", Vector3(-far * 4.3, 0, 1.3), 0.0, 1.0)
	else:
		prop("planter_long", Vector3(far * 4.0, 0, 1.4), 0.0, 1.0)


## 门洞里头：两边青砖墙裙、白灰墙、木头顶，南墙上开着茶座的门，透出灯光；北墙挂水牌、贴街坊的告示。原点在门洞正中，+Z 朝西
func _tea_gate(d: float) -> void:
	var z0 := -d * 0.5 + 0.1
	var z1 := d * 0.5 - 0.1
	bx("walk", -1.5, 1.5, -0.02, 0.016, z0 - 0.5, z1 + 0.5)
	for z: float in [-d * 0.5 - 0.25, d * 0.5 + 0.25]:
		bx("stone", -1.5, 1.5, 0.0, 0.03, z - 0.25, z + 0.25)
	bx("wood", -1.5, 1.5, 2.80, 2.86, z0, z1)
	for k in 6:
		var z := lerpf(z0 + 0.2, z1 - 0.2, k / 5.0)
		b(-1.5, 1.5, 2.66, 2.80, z - 0.06, z + 0.06, OLDWOOD)
	# 两面墙：local 的 +X 往南
	for s: float in [-1.0, 1.0]:
		at(Vector3(s * 1.5, 0, 0), -PI * 0.5 * s, func() -> void:      # +Z 朝门洞当中
			var w := z1 - z0
			var holes: Array = [Rect2(-0.5, -0.1, 1.0, 2.3)] if s > 0.0 else []
			wall("hall_up", -w * 0.5, w * 0.5, 0.0, 2.8, 0.0, 0.14, holes)
			for e: Array in ([[-w * 0.5, -0.56], [0.56, w * 0.5]] if s > 0.0 else [[-w * 0.5, w * 0.5]]):
				bx("oldbrick", e[0], e[1], 0.0, 1.0, 0.0, 0.05)
				bx("stone", e[0], e[1], 1.0, 1.06, 0.0, 0.07)
			if s > 0.0:
				_leaf(0.0, 1.0, 2.2, Color("#8a3a30"), false)
				bx("lamp", -0.36, 0.36, 1.42, 1.98, 0.02, 0.03)      # 门上那块玻璃透着茶座里的灯
				for q in 3:
					bx("wood", -0.2 + q * 0.2 - 0.012, -0.2 + q * 0.2 + 0.012, 1.42, 1.98, 0.03, 0.045)
				words("茶座", Vector3(0, 2.42, 0.04), 0.0062, Color("#8a3a30"), 30.0)
				bench_at(Vector3(-1.35, 0, 0.30), 0.0, 1.1)
				solid(-1.9, -0.8, 0.0, 0.5, 0.5)
			else:
				# 水牌：一格一格的木牌，茶名和价钱
				bx("wood", -1.5, 0.1, 1.22, 2.36, 0.0, 0.05)
				for k in 5:
					bx("lime", -1.42 + k * 0.31, -1.17 + k * 0.31, 1.30, 2.28, 0.05, 0.065)
					words(["茉\n莉\n花", "大\n方", "龙\n井", "红\n茶", "高\n末"][k], Vector3(-1.295 + k * 0.31, 1.90, 0.07), 0.0044, Color("#3a2a24"), 18.0)
					words(["二角", "一角", "三角", "二角", "五分"][k], Vector3(-1.295 + k * 0.31, 1.42, 0.07), 0.0026, Color("#b3483c"), 14.0)
				for q: Array in [[0.5, 1.9, 0.34, 0.46, "#f0e3c4"], [0.95, 1.72, 0.30, 0.40, "#e9b7a8"], [1.35, 1.95, 0.36, 0.28, "#cfe0d2"]]:
					bx("flat", float(q[0]) - float(q[2]) * 0.5, float(q[0]) + float(q[2]) * 0.5, float(q[1]) - float(q[3]) * 0.5, float(q[1]) + float(q[3]) * 0.5, 0.0, 0.008, Color(str(q[4])))
					for r_ in 3:
						bx("flat", float(q[0]) - float(q[2]) * 0.36, float(q[0]) + float(q[2]) * (0.36 - 0.1 * r_), float(q[1]) + float(q[3]) * (0.22 - 0.2 * r_) - 0.012, float(q[1]) + float(q[3]) * (0.22 - 0.2 * r_) + 0.012, 0.008, 0.011, Color("#5a4a46")))
	lantern(Vector3(0, 2.72, 0), 0.9, Color("#d8a23a"))
	_add_lamp(Vector3(0, 2.2, 0), Color(1.0, 0.72, 0.42), 5.5, 1.3, 0.55)
	halo(Vector3(0, 2.35, 0), 0.7, Color(1.0, 0.66, 0.34), 0.7)


# ---------------------------------------------------------------- 北河沿

func _on_wall(u: float, build_it: Callable) -> void:
	by(BANK_WALL[0], BANK_WALL[1], u, [-12, 11], build_it)


## 靠街的那道长墙：晒一天太阳。路牌、站牌、标语、后院的小门、茶摊、渔具挑子
func _bank_wall() -> void:
	by([-24.85, 18.0], [-24.85, 13.5], 2.25, [-27, 16], func() -> void: _painted(0, 0.88))      # 从早点铺往河边走：墙上先看见桥，拐出去就是真的
	for k in 6:      # 一段一个砖垛，长墙才有节拍
		_on_wall(0.25 + k * 4.9, func() -> void:
			bx("oldbrick", -0.20, 0.20, 0.0, 2.78, -0.02, 0.14)
			bx("stone", -0.26, 0.26, 2.78, 2.90, -0.24, 0.20)
			bx("stone", -0.24, 0.24, 0.0, 0.42, 0.0, 0.18))
	_on_wall(1.5, func() -> void:
		_name_plate(0.0, "北 河 沿")
		_climb(Vector3(1.5, 2.45, 0.10), 1.1, 0.42, 70)
		_climb(Vector3(1.9, 1.8, 0.08), 0.6, 0.55, 40))
	_on_wall(4.75, func() -> void: _bus_stop("河沿", "八 路", "早市　河沿　学校街　百货大楼"))
	_on_wall(8.0, func() -> void:
		bx("lime", -1.55, 1.55, 0.95, 2.05, 0.0, 0.012)
		words("水深危险　禁止游泳", Vector3(0, 1.68, 0.02), 0.0066, Color("#b3483c"), 50.0)
		words("河沿派出所", Vector3(0.55, 1.20, 0.02), 0.0042, Color("#4a4652"), 30.0)
		for q: Array in [[-1.0, 1.16, "#3f7463"], [-0.86, 1.10, "#3f7463"]]:      # 底下不知谁拿粉笔画了一条鱼
			_disc("flat", Vector3(q[0], q[1], 0.018), 0.05, Color(str(q[2])), 10))
	_on_wall(11.4, func() -> void: _tackle())
	_on_wall(14.9, func() -> void:
		_yard_door("北河沿 2 号", GREEN, false)
		_lamp_shade(Vector3(1.25, 2.3, 0.02), 0.0)
		prop("pots_row", Vector3(1.7, 0, 0.36), 0.0, 0.9))
	_on_wall(18.2, func() -> void:
		_climb(Vector3(0.0, 2.5, 0.10), 1.3, 0.40, 90)
		_climb(Vector3(-0.6, 1.9, 0.08), 0.5, 0.7, 40)
		_bike_plain(Vector3(0.1, 0, 0.42), 0.04, Color("#3a5a72"))
		solid(-0.8, 1.0, 0.1, 0.75, 1.0))
	_on_wall(21.9, func() -> void: _tea_stall())


## 公交站牌：一根杆、一块圆牌、一张站名表、一条长凳、一片小铁皮檐
func _bus_stop(name_: String, line: String, stops: String) -> void:
	if era == "now":
		return _bus_stop_now(name_, line, stops)
	pole(Vector3(-1.5, 0, 0.5), 0.04, 2.9, Color("#4c7391"), 0.04, 8)
	solid(-1.65, -1.35, 0.35, 0.65, 2.8)
	for s: float in [1.0, -1.0]:
		at(Vector3(-1.5, 2.55, 0.5), PI * 0.5 * s, func() -> void:
			_disc("enamel", Vector3(0, 0, 0.045), 0.34, Color("#f4f1e6"), 24)
			_disc("enamel", Vector3(0, 0, 0.050), 0.30, Color("#2f6fae"), 24)
			words("公交", Vector3(0, 0.0, 0.056), 0.0058, Color("#f4f1e6"), 50.0))
	at(Vector3(-1.5, 1.62, 0.54), 0.0, func() -> void:
		bx("enamel", -0.34, 0.34, -0.66, 0.42, 0.0, 0.03, Color("#f4f1e6"))
		_bevel("enamel", -0.37, 0.37, -0.69, 0.45, 0.018, 0.022, 0.03, Color("#4c7391"))
		bx("enamel", -0.34, 0.34, 0.16, 0.42, 0.03, 0.036, Color("#2f6fae"))
		words(name_, Vector3(0, 0.29, 0.04), 0.0054, Color("#f4f1e6"), 30.0)
		words(line, Vector3(0, 0.05, 0.036), 0.0042 if line.length() < 5 else 0.0029, Color("#b3483c"), 26.0)
		words(stops.replace("　", "\n").replace("  ", "\n"), Vector3(0, -0.36, 0.036), 0.0024, Color("#4a4652"), 12.0))
	for x: float in [-0.9, 1.5]:
		rod([Vector3(x, 0, 0.95), Vector3(x, 2.35, 0.95)], 0.03, Color("#4c7391"), 6)
		rod([Vector3(x, 2.35, 0.95), Vector3(x, 2.55, 0.0)], 0.026, Color("#4c7391"), 5)
		solid(x - 0.06, x + 0.06, 0.89, 1.01, 2.3)
	bc("iron", Vector3(0.3, 2.47, 0.52), Vector3(2.7, 0.03, 1.15), 0.0, 0.19, Color("#4f8f86"))
	bench_at(Vector3(0.3, 0, 0.42), 0.0, 1.9, 0.44, Color("#4f7f6e"))
	solid(-0.7, 1.3, 0.2, 0.65, 0.5)
	bx("lime", -0.5, 1.1, 1.25, 1.95, 0.0, 0.012)
	words("先下后上", Vector3(0.3, 1.60, 0.02), 0.0070, Color("#3f7463"), 40.0)


## 现在的公交站：钢架玻璃顶，一头一只亮着的灯箱，长凳还在老地方
func _bus_stop_now(name_: String, line: String, stops: String) -> void:
	_lit_mats()
	var steel := Color("#59636b")
	for x: float in [-0.9, 1.5]:
		bx("c", x - 0.05, x + 0.05, 0.0, 2.5, 0.90, 1.0, steel)
		solid(x - 0.06, x + 0.06, 0.89, 1.01, 2.3)
	bx("c", -1.15, 1.75, 2.48, 2.60, 0.0, 1.15, steel)
	bx("metro_lit", -1.05, 1.65, 2.455, 2.48, 0.35, 0.45, Color("#f4fbff"))
	bx("metro_lit", -1.15, 1.75, 2.62, 2.92, 1.02, 1.06, Color("#2f6fae"))      # 檐口上的站名
	words("%s　%s" % [name_, line.get_slice("　", 0)], Vector3(0.3, 2.77, 1.08), 0.0054, Color("#fffaf0"), 60.0).shaded = false
	bench_at(Vector3(0.3, 0, 0.42), 0.0, 1.9, 0.44, Color("#8a9298"))
	solid(-0.7, 1.3, 0.2, 0.65, 0.5)
	bx("shiny", -0.75, 1.35, 0.95, 2.25, 0.02, 0.06, Color("#b4babd"))      # 背板上的线路图
	bx("metro_lit", -0.70, 1.30, 1.0, 2.20, 0.06, 0.064, Color("#e9ecea"))
	bx("flat", -0.60, 1.20, 1.86, 1.89, 0.064, 0.068, Color("#2E8B7A"))
	words(stops.replace("　", "  ·  "), Vector3(0.3, 2.03, 0.08), 0.0024, Color("#3a3440"), 14.0)
	for k in 7:
		_disc("flat", Vector3(-0.6 + k * 0.3, 1.875, 0.07), 0.035, Color("#D9485F") if k == 3 else Color("#2E8B7A"), 10)
	words("先下后上", Vector3(0.3, 1.40, 0.08), 0.0062, Color("#3f7463"), 40.0)
	at(Vector3(-1.5, 0, 0.5), 0.0, func() -> void:      # 灯箱：青梅汽水
		bx("c", -0.10, 0.10, 0.0, 2.35, -0.42, 0.42, steel)
		for s: float in [-1.0, 1.0]:
			at(Vector3.ZERO, PI * 0.5 * s, func() -> void:
				bx("metro_lit", -0.37, 0.37, 0.45, 2.25, 0.10, 0.105, Color("#8fd6c0"))
				bx("metro_lit", -0.13, 0.13, 0.65, 1.35, 0.105, 0.108, Color("#3f9a72"))
				bx("metro_lit", -0.05, 0.05, 1.35, 1.62, 0.105, 0.108, Color("#3f9a72"))
				bx("metro_lit", -0.13, 0.13, 0.82, 1.10, 0.108, 0.110, Color("#fff6df"))
				words("青梅汽水", Vector3(0, 1.92, 0.12), 0.0040, Color("#c9352c"), 40.0).shaded = false)
		solid(-0.15, 0.15, -0.15, 0.15, 2.8))


## 卖渔具的挑子：靠墙一架竹竿，鱼漂、网抄子、一桶活食，牌子
func _tackle() -> void:
	bx("wood", -1.0, 1.0, 1.55, 1.62, 0.0, 0.10)
	for k in 8:
		rod([Vector3(-0.9 + k * 0.24, 0.02, 0.55 - 0.02 * (k % 3)), Vector3(-0.95 + k * 0.25, 2.5 + 0.12 * (k % 3), 0.12)], 0.013, [Color("#c9a24a"), Color("#a8803a"), Color("#8a6a34")][k % 3], 4)
	small(func() -> void:
		for k in 9:
			ell(Vector3(-0.85 + k * 0.21, 1.42 - 0.05 * (k % 2), 0.13), Vector3(0.022, 0.06, 0.022), [Color("#c9473c"), Color("#e9e1cf"), Color("#3f7d68")][k % 3], 6, 4, "enamel")
		_ring_b("c", Vector3(1.25, 1.2, 0.18), 0.24, 0.014, Basis()))
	rod([Vector3(1.25, 0.05, 0.3), Vector3(1.25, 0.98, 0.18)], 0.014, Color("#a8803a"), 4)
	board("鱼 竿 鱼 食", 0.0, 2.05, 1.5, 0.36, 0.14, Color("#efe0b8"), Color("#2f5f6e"), 0.0062)
	bucket(Vector3(-0.5, 0, 0.9), Color("#6d8f9a"), true)
	bucket(Vector3(-0.05, 0, 0.96), Color("#b3483c"), true)
	prop("stool", Vector3(0.6, 0, 0.95), 0.4)
	solid(-1.1, 1.4, 0.05, 1.1, 1.0)


## 大碗茶：桥头的茶摊，一把大伞、一张铺了蓝布的桌、扣着玻璃片的碗
func _tea_stall() -> void:
	_umbrella(Vector3(0.0, 0, 0.95), 2.35, 1.25, [Color("#e9e1cf"), Color("#3f8f86")])
	bx("wood", -0.75, 0.75, 0.66, 0.72, 0.45, 1.05)
	bx("c", -0.77, 0.77, 0.42, 0.725, 1.03, 1.06, Color("#3f6f9a"))
	bx("c", -0.77, 0.77, 0.72, 0.730, 0.44, 1.06, Color("#4a7aa6"))
	for x: float in [-0.68, 0.68]:
		for z: float in [0.5, 1.0]:
			rod([Vector3(x, 0, z), Vector3(x, 0.66, z)], 0.025, OLDWOOD, 4)
	small(func() -> void:
		for k in 6:
			cyl("enamel", Vector3(-0.55 + 0.22 * k, 0.73, 0.62 + 0.24 * (k % 2)), 0.035, 0.065, 0.055, 10, Color("#f1ece0"))
			cyl("c", Vector3(-0.55 + 0.22 * k, 0.775, 0.62 + 0.24 * (k % 2)), 0.056, 0.056, 0.004, 10, Color("#a8632e")))
	_kettle_stove(Vector3(1.25, 0, 0.55))
	board("大碗茶　二分", 0.0, 1.75, 1.35, 0.34, 0.03, Color("#efe0b8"), Color("#b3483c"), 0.0058)
	prop("stool", Vector3(-1.15, 0, 0.8), 0.3)
	prop("stool", Vector3(-0.6, 0, 1.5), 0.9)
	solid(-1.35, 1.5, 0.2, 1.15, 1.0)


## 水边那一溜：铸铁灯柱、钓竿、救生圈、花盆，下水的石阶
func _bank_edge() -> void:
	for q: Array in [[-28.4, 8.86], [-19.2, 10.2], [-9.2, 10.2], [-0.4, 8.86]]:      # 当中两盏往里站：靠水那一米要留给人从栏杆后头走
		_bank_lamp(pt(q), 0.0)
	for x: float in [-36.5, -45.0]:
		_bank_lamp(pt([x, 9.2]), 0.0)
	for q: Array in [[-27.55, -0.25], [-27.05, 0.05], [-25.2, 0.2]]:      # 三根钓竿架在栏杆上，线垂到水里
		at(pt([q[0], 8.6]), q[1], func() -> void:
			rod([Vector3(0, 0.55, -0.9), Vector3(0, 1.06, 0.0), Vector3(0, 1.75, 1.9), Vector3(0, 1.9, 2.8)], 0.012, Color("#a8803a"), 4)
			rod([Vector3(0, 1.9, 2.8), Vector3(0, -1.5, 3.0)], 0.003, Color("#dfe6e6"), 3)
			ell(Vector3(0, -1.48, 3.0), Vector3(0.03, 0.07, 0.03), Color("#d9473c"), 6, 4, "enamel"))
	at(pt([-26.55, 9.5]), 0.0, func() -> void:
		prop("stool", Vector3.ZERO, 0.1)
		bucket(Vector3(0.55, 0, 0.3), Color("#4c7391"), true)
		solid(-0.25, 0.8, -0.2, 0.5, 0.5))
	for x: float in [-22.9, -6.1]:
		at(pt([x, 8.6]), PI, func() -> void: prop("lifebuoy", Vector3(0, 0.62, 0.16), 0.0, 0.9))
	# 驳岸上的石阶：在栏杆外头，一直下到水里，拴着船
	at(pt([-17.5, 8.45]), 0.0, func() -> void:
		for k in 7:
			bx("stone", -3.0 + k * 0.42, 1.4, -1.9, -0.20 - k * 0.22, 0.0, 1.1)
		for x: float in [-3.1, 1.3]:
			cyl("stone", Vector3(x, -0.1, 0.9), 0.11, 0.09, 0.35, 8))
	# 墙上漏下来的青苔、落水口
	for x: float in [-23.0, -11.0, -4.5, 8.0, 14.0]:
		at(pt([x, 8.3]), 0.0, func() -> void:
			cyl("concrete", Vector3(0, -1.0, 0.0), 0.16, 0.16, 0.1, 10)
			bx("flat", -0.14, 0.14, -1.55, -1.0, 0.01, 0.016, Color("#5f7a5a")))


## 河边的灯：铸铁柱子，上头一个白玻璃圆球
func _bank_lamp(p: Vector3, yaw: float) -> void:
	at(p, yaw, func() -> void:
		var iron := Color("#3f5a55")
		lathe(Vector3.ZERO, [[0.17, 0.0], [0.17, 0.10], [0.12, 0.16], [0.11, 0.42], [0.13, 0.45], [0.13, 0.50], [0.065, 0.60], [0.048, 2.20]], iron, 10, "enamel")
		lathe(Vector3.ZERO, [[0.048, 2.20], [0.075, 2.23], [0.075, 2.28], [0.045, 2.32], [0.045, 2.50], [0.12, 2.62], [0.13, 2.67], [0.10, 2.69]], iron, 10, "enamel")
		for s: float in [-1.0, 1.0]:      # 两边各一只卷草的铁钩，能挂花篮
			rod([Vector3(0, 2.25, 0), Vector3(s * 0.15, 2.30, 0), Vector3(s * 0.23, 2.42, 0), Vector3(s * 0.19, 2.50, 0), Vector3(s * 0.14, 2.45, 0)], 0.013, iron, 4)
		ell(Vector3(0, 2.85, 0), Vector3(0.19, 0.20, 0.19), Color("#fff2d2"), 12, 8, "lamp")
		lathe(Vector3(0, 3.03, 0), [[0.07, 0.0], [0.04, 0.03], [0.02, 0.05], [0.025, 0.08], [0.0, 0.13]], iron, 8, "enamel")
		_add_lamp(Vector3(0, 2.6, -0.6), Color(1.0, 0.80, 0.52), 8.0, 1.5, 0.0, HIGH_LAMP)
		halo(Vector3(0, 2.84, 0), 1.0, Color(1.0, 0.78, 0.46), 0.8)
		solid(-0.17, 0.17, -0.17, 0.17, 2.8))


## 河里的船：两条小划子拴在石阶底下，一条带篷的靠在对岸，一条运沙的泊在上游
func _bank_boats() -> void:
	_boat(Vector3(-16.6, -1.5, -6.2), 0.06, 4.2, Color("#7a5a3e"), false)
	_boat(Vector3(-21.6, -1.5, -5.6), -0.12, 3.8, Color("#4f7f86"), false)
	_boat(Vector3(-31.0, -1.5, 9.5), 0.18, 6.0, Color("#6b4f3a"), true)
	_boat(Vector3(18.0, -1.5, -4.4), 0.10, 5.6, Color("#5f6f52"), true)
	_boat(Vector3(13.0, -1.5, 9.0), -0.25, 4.0, Color("#a85a3e"), false)
	for q: Array in [[-18.6, -6.9, -14.9], [-20.6, -6.9, -6.2]]:
		_wire(Vector3(q[0], -0.1, q[1]), Vector3(float(q[0]) + 0.6, -1.15, float(q[1]) + 0.9), 0.15)
	for q: Array in [[-8.0, 2.0], [-8.8, 2.5], [-7.5, 3.0], [-9.4, 3.4]]:      # 四只鸭子
		at(Vector3(q[0], -1.52, q[1]), -0.6, func() -> void:
			ell(Vector3(0, 0.06, 0), Vector3(0.11, 0.09, 0.19), Color("#f2ecdc"), 8, 6)
			ell(Vector3(0, 0.24, 0.17), Vector3(0.055, 0.06, 0.07), Color("#f2ecdc"), 7, 5)
			cyl("c", Vector3(0, 0.08, 0.15), 0.045, 0.035, 0.14, 6, Color("#f2ecdc"))
			r(Vector3(0, 0.23, 0.26), Vector3(0.05, 0.02, 0.08), 0.0, 0.0, 0.0, Color("#e08a34")))


## 小木船，船头朝 +X
func _boat(p: Vector3, yaw: float, l: float, col: Color, roof: bool) -> void:
	at(p, yaw, func() -> void:
		var wide := l * 0.15
		var rim: Array = []
		for k in 9:
			var u := k / 8.0 * 2.0 - 1.0
			rim.append([u * l * 0.5, wide * pow(1.0 - pow(absf(u), 2.6), 0.6) + 0.10, 0.34 + 0.22 * u * u])
		for s: float in [-1.0, 1.0]:
			for k in 8:
				var a: Array = rim[k]
				var c: Array = rim[k + 1]
				quad("c", Vector3(a[0], a[2], s * a[1]), Vector3(c[0], c[2], s * c[1]), Vector3(float(c[0]) * 0.92, -0.12, s * c[1] * 0.66), Vector3(float(a[0]) * 0.92, -0.12, s * a[1] * 0.66), Vector3(0, -0.2, s).normalized(), col)
				quad("c", Vector3(a[0], a[2], s * a[1]), Vector3(c[0], c[2], s * c[1]), Vector3(c[0], c[2], s * (float(c[1]) - 0.08)), Vector3(a[0], a[2], s * (float(a[1]) - 0.08)), Vector3.UP, col.lightened(0.25))
				quad("c", Vector3(a[0], a[2], s * (float(a[1]) - 0.08)), Vector3(c[0], c[2], s * (float(c[1]) - 0.08)), Vector3(float(c[0]) * 0.92, 0.10, s * c[1] * 0.6), Vector3(float(a[0]) * 0.92, 0.10, s * a[1] * 0.6), Vector3(0, 0.3, -s).normalized(), col.darkened(0.25))
		for s: float in [-1.0, 1.0]:      # 船头船尾封口
			bx("c", s * l * 0.5 - 0.05, s * l * 0.5 + 0.05, 0.0, 0.58, -0.12, 0.12, col.darkened(0.1))
		bx("c", -l * 0.42, l * 0.42, 0.08, 0.11, -wide * 0.58, wide * 0.58, col.darkened(0.2))
		for x: float in [-l * 0.2, l * 0.14]:
			bx("wood", x - 0.10, x + 0.10, 0.28, 0.32, -wide * 0.9, wide * 0.9)
		rod([Vector3(-l * 0.25, 0.42, wide * 0.5), Vector3(l * 0.2, 0.40, -wide * 0.35)], 0.022, Color("#b08655"), 5)
		if roof:      # 竹篾篷
			for k in 6:
				var a := PI * k / 6.0
				var e := PI * (k + 1) / 6.0
				var n := Vector3(0, sin((a + e) * 0.5), cos((a + e) * 0.5))
				quad("c", Vector3(-l * 0.24, 0.42 + sin(a) * 0.75, cos(a) * wide), Vector3(l * 0.16, 0.42 + sin(a) * 0.75, cos(a) * wide), Vector3(l * 0.16, 0.42 + sin(e) * 0.75, cos(e) * wide), Vector3(-l * 0.24, 0.42 + sin(e) * 0.75, cos(e) * wide), n, Color("#8f7a4e"))
				quad("c", Vector3(-l * 0.24, 0.40 + sin(a) * 0.73, cos(a) * wide * 0.97), Vector3(l * 0.16, 0.40 + sin(a) * 0.73, cos(a) * wide * 0.97), Vector3(l * 0.16, 0.40 + sin(e) * 0.73, cos(e) * wide * 0.97), Vector3(-l * 0.24, 0.40 + sin(e) * 0.73, cos(e) * wide * 0.97), -n, Color("#5a4a34")))


# ---------------------------------------------------------------- 下河的坡、桥南头

func _slope() -> void:
	by([5.65, 13.25], [5.65, 8.5], 2.3, [3, 11], func() -> void:      # 坡底下东边那堵墙：画着一条大鲤鱼
		bx("lime", -2.0, 1.9, 0.7, 2.4, 0.0, 0.012)
		bx("flat", -1.95, 1.85, 0.75, 2.35, 0.012, 0.015, Color("#bfe0de"))
		for k in 5:
			prism(arc(-1.55 + k * 0.78, 0.76, 0.46, 0.30, 12, 0.0, PI), 0.015 + 0.001 * k, 0.019 + 0.001 * k, [Color("#3f8f96"), Color("#5aa6a8")][k % 2], Transform3D.IDENTITY, "flat")
		prism(arc(-0.1, 1.62, 0.78, 0.34, 20, 0.0, TAU - 0.2), 0.024, 0.028, Color("#d9573f"), Transform3D.IDENTITY, "flat")
		prism([Vector2(0.55, 1.62), Vector2(1.25, 2.06), Vector2(1.06, 1.62), Vector2(1.25, 1.18)], 0.024, 0.028, Color("#d9573f"), Transform3D.IDENTITY, "flat")
		prism([Vector2(-0.35, 1.90), Vector2(0.35, 1.90), Vector2(0.0, 2.24)], 0.022, 0.026, Color("#b3483c"), Transform3D.IDENTITY, "flat")
		_disc("flat", Vector3(-0.58, 1.70, 0.031), 0.07, Color("#f4f1e6"), 12)
		_disc("flat", Vector3(-0.60, 1.70, 0.033), 0.035, Color("#2b2a33"), 10)
		for q: Array in [[-0.15, 1.72], [0.15, 1.72], [0.0, 1.55], [0.3, 1.55]]:
			_disc("flat", Vector3(q[0], q[1], 0.031), 0.075, Color("#f0b44a"), 10)
		_pots(1.2, 1.0))
	by([5.65, 20.75], [5.65, 18.0], 1.2, [3, 19], func() -> void:
		_name_plate(0.0, "下 河 坡")
		_climb(Vector3(0.9, 2.5, 0.10), 0.7, 0.4, 50)
		prop("pots_row", Vector3(0.2, 0, 0.36), 0.0, 0.9)
		solid(-0.5, 0.9, 0.1, 0.6, 0.5))
	_across([0.1, 17.6], [5.9, 17.4], 4.3, [[1.2, 0.9, 1.1, Color("#f4eee1")], [2.5, 0.8, 0.9, Color("#9fc4c8")], [3.7, 0.7, 0.8, Color("#e9b7a8"), 0, "shirt"]])
	street_light(pt([0.45, 12.3]), PI * 0.5, 4.4, false)
	solid(0.35, 0.55, -12.4, -12.2, 4.0)


## 过了桥迎面那堵墙：一幅手绘的城里地图，两边各是一条路
func _south_head() -> void:
	by([3.1, -21.66], [7.85, -21.94], 0.35, [3, -19], func() -> void:
		at(Vector3(-0.35, 0, 0.0), 0.0, func() -> void:
			bx("wood", -1.5, 1.5, 0.85, 2.45, 0.02, 0.10)
			bx("flat", -1.42, 1.42, 0.93, 2.37, 0.10, 0.105, Color("#efe3c6"))
			prism([Vector2(-1.42, 1.58), Vector2(-0.3, 1.68), Vector2(0.5, 1.60), Vector2(1.42, 1.42), Vector2(1.42, 1.66), Vector2(0.5, 1.84), Vector2(-0.3, 1.90), Vector2(-1.42, 1.80)], 0.105, 0.109, Color("#8cc3c9"), Transform3D.IDENTITY, "flat")
			bx("flat", 0.02, 0.09, 1.50, 2.02, 0.109, 0.113, Color("#55726c"))
			for q: Array in [[-0.9, 2.05, "#c98a5a"], [-0.55, 2.16, "#c98a5a"], [-0.15, 2.10, "#b3483c"], [0.45, 2.10, "#4c7391"], [0.95, 2.02, "#8f8a84"], [-1.0, 1.28, "#d8a23a"], [-0.5, 1.22, "#c9573f"], [0.35, 1.25, "#c9573f"], [0.9, 1.16, "#3f7463"]]:
				bx("flat", float(q[0]) - 0.13, float(q[0]) + 0.13, float(q[1]) - 0.07, float(q[1]) + 0.07, 0.106, 0.112, Color(str(q[2])))
			_disc("flat", Vector3(0.055, 1.44, 0.116), 0.045, Color("#d9263c"), 12)
			words("您在这儿", Vector3(0.055, 1.30, 0.116), 0.0028, Color("#d9263c"), 16.0)
			words("河 畔 城 区 图", Vector3(0, 2.28, 0.112), 0.0042, Color("#3a2a24"), 26.0)
			words("北岸", Vector3(-1.2, 2.14, 0.112), 0.0030, Color("#3a2a24"), 16.0)
			words("南岸", Vector3(-1.2, 1.04, 0.112), 0.0030, Color("#3a2a24"), 16.0)
			bc("iron", Vector3(0, 2.56, 0.16), Vector3(3.2, 0.03, 0.42), 0.0, 0.25, Color("#4f8f86"))))
	by([3.1, -21.66], [7.85, -21.94], 3.4, [3, -19], func() -> void:
		prop("planter_long", Vector3(0, 0, 0.35), 0.0, 1.0)
		solid(-0.8, 0.8, 0.0, 0.65, 0.5)
		_climb(Vector3(0.2, 2.3, 0.10), 1.0, 0.5, 70))


# ---------------------------------------------------------------- 铁桥

## 五米宽三十米长，两边桁架二十六米、一格两米六。走人的当中铺木板，两边是花纹钢板；横梁底下隔一格吊一盏灯。rich 是走得上去的那份
func _iron_bridge(rich: bool) -> void:
	var br: Dictionary = P0["高地标"]["铁桥"]
	at(pt([br.x, br.y]), 0.0, func() -> void:
		var half := 13.0
		var g := 2.6
		var iron := IRON_GREEN
		bx("walk", -2.5, 2.5, -0.35, 0.010, -15.0, 15.0)
		if rich:
			for k in 65:      # 一块一块的厚木板，长短不齐，颜色深浅不一
				var z := -13.0 + k * 0.4
				bx("c", -1.72 - 0.02 * (k % 3), 1.72 + 0.02 * ((k + 1) % 3), 0.0, 0.030, z + 0.012, z + 0.388, [Color("#9a7a58"), Color("#8c6d4e"), Color("#a5845f"), Color("#927457")][(k * 7 + k / 3) % 4])
			for s: float in [-1.0, 1.0]:
				bx("iron", s * 2.13 - 0.38, s * 2.13 + 0.38, 0.0, 0.034, -13.0, 13.0, Color("#6a7a78"))
				bx("c", s * 1.76 - 0.035, s * 1.76 + 0.035, 0.0, 0.055, -13.0, 13.0, Color("#4a5c5a"))
			for z: float in [-13.1, 13.1]:      # 上桥下桥那道缝，踩上去响一声
				bx("iron", -2.5, 2.5, 0.0, 0.04, z - 0.14, z + 0.14, Color("#55605e"))
		for s: float in [-2.65, 2.65]:
			b(s - 0.14, s + 0.14, -0.45, 0.16, -half, half, iron)
			b(s - 0.13, s + 0.13, 6.2, 6.5, -half + g, half - g, iron)
			for i in 9:
				var z := -half + g + i * g
				b(s - 0.10, s + 0.10, 0.0, 6.3, z - 0.10, z + 0.10, iron)
				if i < 8:
					var up_ := i % 2 == 0
					rod([Vector3(s, 0.1 if up_ else 6.3, z), Vector3(s, 6.3 if up_ else 0.1, z + g)], 0.075, iron, 5)
				if rich:      # 节点上的钢板、一圈铆钉
					var inn := -signf(s) * 0.11
					for y: float in [0.34, 5.96]:
						b(s + inn - 0.015, s + inn + 0.015, y - 0.30, y + 0.30, z - 0.34, z + 0.34, iron.darkened(0.08))
						small(func() -> void:
							for k in 8:
								var a := TAU * k / 8.0
								bc("c", Vector3(s + inn * 1.2, y + sin(a) * 0.23, z + cos(a) * 0.27), Vector3(0.03, 0.04, 0.04), 0.0, 0.0, iron.lightened(0.15)))
			rod([Vector3(s, 0.1, -half), Vector3(s, 6.3, -half + g)], 0.12, iron, 6)
			rod([Vector3(s, 0.1, half), Vector3(s, 6.3, half - g)], 0.12, iron, 6)
			for y: float in [1.06, 0.14]:
				rod([Vector3(s * 0.94, y, -half), Vector3(s * 0.94, y, half)], 0.036, iron, 6)
			if rich:
				for k in 66:
					bx("iron", s * 0.94 - 0.011, s * 0.94 + 0.011, 0.14, 1.06, -half + k * 0.4 - 0.011, -half + k * 0.4 + 0.011, iron.darkened(0.12))
			else:
				rod([Vector3(s * 0.94, 0.6, -half), Vector3(s * 0.94, 0.6, half)], 0.03, iron, 4)
		for i in 9:
			var z := -half + g + i * g
			b(-2.65, 2.65, 6.25, 6.45, z - 0.08, z + 0.08, iron)
			if i < 8:
				rod([Vector3(-2.6, 6.35, z), Vector3(2.6, 6.35, z + g)], 0.04, iron, 4)
			if rich and i % 2 == 0:
				_wire(Vector3(0, 6.25, z), Vector3(0, 4.55, z), 0.0)
				lathe(Vector3(0, 4.35, z), [[0.25, 0.0], [0.19, 0.08], [0.06, 0.18], [0.03, 0.24]], Color("#4f6b60"), 12, "enamel")
				ell(Vector3(0, 4.36, z), Vector3.ONE * 0.07, Color("#ffe6b0"), 8, 6, "lamp")
				_add_lamp(Vector3(0, 4.0, z), Color(1.0, 0.76, 0.46), 9.0, 1.7, 0.0, HIGH_LAMP)
				halo(Vector3(0, 4.32, z), 0.8, Color(1.0, 0.74, 0.42), 0.8)
		# 桥墩、水里的木桩
		for z: float in [-12.6, 0.0, 12.6]:
			bx("stone", -3.1, 3.1, -2.6, -0.45, z - 0.8, z + 0.8)
			for s: float in [-1.0, 1.0]:
				bx("stone", s * 3.3 - 0.35, s * 3.3 + 0.35, -2.6, -0.75, z - 0.5, z + 0.5)
		if not rich:
			return
		for s: float in [-1.0, 1.0]:      # 两头的横额：桥名
			at(Vector3(0, 0, s * (half - g) + s * 0.10), 0.0 if s > 0.0 else PI, func() -> void:
				b(-2.65, 2.65, 5.35, 5.45, -0.06, 0.06, iron)
				for k in 9:
					rod([Vector3(-2.4 + k * 0.6, 5.45, 0), Vector3(-2.1 + k * 0.6 if k < 8 else 2.4, 6.25, 0)], 0.025, iron, 4)
				bx("enamel", -1.05, 1.05, 5.28, 5.98, 0.06, 0.10, Color("#f0e3c4"))
				bx("enamel", -0.99, 0.99, 5.34, 5.92, 0.10, 0.11, Color("#2f5a52"))
				words("河 畔 桥", Vector3(0, 5.63, 0.12), 0.0098, Color("#f0e3c4"), 70.0))
		# 桥当中：靠着的自行车、缠在架子上的风筝、系在栏杆上的红绸子、歇着的鸽子
		_bike_plain(Vector3(2.18, 0.03, 2.2), PI * 0.5, Color("#b3483c"))
		solid(1.95, 2.45, 1.3, 3.1, 1.0)
		at(Vector3(-2.35, 4.7, -3.2), 0.5, func() -> void:
			prism([Vector2(0, 0.62), Vector2(0.42, 0.1), Vector2(0, -0.62), Vector2(-0.42, 0.1)], 0.0, 0.01, Color("#d9573f"), Transform3D(Basis(Vector3.BACK, 0.5), Vector3.ZERO), "flat")
			prism([Vector2(0, 0.62), Vector2(0.20, 0.36), Vector2(-0.20, 0.36)], 0.01, 0.014, Color("#f0b44a"), Transform3D(Basis(Vector3.BACK, 0.5), Vector3.ZERO), "flat")
			rod([Vector3(0.28, -0.5, 0), Vector3(0.5, -1.0, 0.1), Vector3(0.35, -1.5, 0.0), Vector3(0.6, -1.9, 0.1)], 0.012, Color("#f0b44a"), 3))
		for q: Array in [[-2.65, -6.1], [-2.65, -5.7], [-2.65, 1.9], [2.65, 5.0], [2.65, 5.5], [2.65, -2.0], [2.65, -2.3]]:
			at(Vector3(q[0], 6.5, q[1]), float(q[1]) * 1.7, func() -> void:
				ell(Vector3(0, 0.11, 0), Vector3(0.07, 0.075, 0.13), Color("#8f97a6"), 7, 5)
				ell(Vector3(0, 0.21, 0.09), Vector3(0.042, 0.045, 0.05), Color("#6f8a8a"), 6, 4)
				bx("c", -0.04, 0.04, 0.09, 0.12, -0.24, -0.08, Color("#6a7080"))))
