extends "res://scripts/town3d/town_house.gd"
## 大杂院（平面图 x -68..-46，y 47..69）：正房、东西屋、两间倒座围着十二米见方的天井，当中一棵老槐树，门道朝南。

var P0: Dictionary = {}      ## 总平面图

## 平面图里的一栋：正中在哪、朝哪、多长多深多高
static func lot(one: Dictionary) -> Dictionary:
	var q: Array = one["外框"]
	var a := pt(q[0])
	var b2 := pt(q[1])
	var d := pt(q[3])
	return {"at": (a + pt(q[2])) * 0.5, "yaw": atan2(-(b2 - a).z, (b2 - a).x), "long": a.distance_to(b2), "deep": a.distance_to(d), "h": float(one["檐口高"]), "name": str(one["名"])}


func lot_of(nm: String, nth := 0) -> Dictionary:
	for one: Dictionary in P0["楼"]:
		if str(one["名"]) == nm:
			if nth == 0:
				return lot(one)
			nth -= 1
	return {}


## 没细做的平房：四面都有窗有门，错开
func plain(l: float, d: float, k: int) -> Array:
	var out: Array = []
	for i in 4:
		var w := l if i % 2 == 0 else d
		var it: Array = []
		var n := maxi(1, int(w / 2.7))
		for j in n:
			var x := (float(j) + 0.5 - n * 0.5) * w / n
			match (j * 5 + k * 3 + i * 2) % 7:
				0, 5:
					it.append(["door", x, 1.0, 2.2, [PLUM, GREEN, BLUE][(k + j) % 3]])
					if (k + j) % 2 == 0:
						it.append(["couplet", x, 1.0, 2.2])
				1:
					it.append(["high", x, 2.0, 0.9, 0.55])
					it.append(["pipe", x + 0.9])
				2:
					it.append(["ivy", x, 1.5, 1.15, 1.35, 80])
				3:
					it.append(["blind", x, 1.1, 1.0, 1.2])
					it.append(["flue", x + 0.95, 2.4])
				_:
					it.append(["win", x, 1.1, 1.15, 1.25, FRAMES[(k + j) % 4]])
					if j % 2 == 0:
						it.append(["pots", x, 1.0])
		if w > 12.0:
			it.append(["say", w / n, 1.5, SAID[(k + i) % SAID.size()]])
			it = it.filter(func(q: Array) -> bool: return q[0] == "say" or absf(float(q[1]) - w / n) > 1.9)
		out.append(it)
	return out


# ---------------------------------------------------------------- 零碎

func bucket(p: Vector3, col: Color, water := false) -> void:
	lathe(p, [[0.11, 0.0], [0.155, 0.27], [0.165, 0.27], [0.15, 0.25]], col, 12)
	if water:
		cyl("flat", p + Vector3(0, 0.21, 0), 0.142, 0.142, 0.004, 12, Color("#9fc3cc"))
	rod([p + Vector3(-0.155, 0.26, 0), p + Vector3(-0.1, 0.42, 0), p + Vector3(0.1, 0.42, 0), p + Vector3(0.155, 0.26, 0)], 0.008, IRON, 4)


func hen(p: Vector3, yaw: float, col: Color) -> void:
	at(p, yaw, func() -> void:
		var o := Vector3(0, 0.2, 0)
		ell(o, Vector3(0.16, 0.12, 0.1), col, 10, 7)
		ell(o + Vector3(0.15, 0.14, 0), Vector3(0.055, 0.07, 0.05), col, 8, 6)
		r(o + Vector3(-0.17, 0.09, 0), Vector3(0.12, 0.13, 0.05), 0.0, 0.0, 0.5, col.darkened(0.25))
		b(0.13, 0.19, 0.4, 0.45, -0.012, 0.012, RED)
		b(0.2, 0.25, 0.33, 0.35, -0.012, 0.012, Color("#e0a63e"))
		for s: float in [-0.04, 0.05]:
			rod([o + Vector3(s, -0.1, 0), o + Vector3(s + 0.01, -0.2, 0.02)], 0.009, Color("#e0a63e"), 4))


## 一块湿的、补过的、油渍的地
func stain(p: Vector3, rx: float, rz: float, col: Color, lift := 0.012) -> void:
	var st := _tool("flat")
	var n := 16
	for i in n:
		var a := TAU * i / n
		var e := TAU * (i + 1) / n
		var k0 := 0.86 + 0.14 * sin(a * 3.0 + p.x) + 0.08 * sin(a * 5.0 + p.z)
		var k1 := 0.86 + 0.14 * sin(e * 3.0 + p.x) + 0.08 * sin(e * 5.0 + p.z)
		_face3(st, p + Vector3(0, lift, 0), p + Vector3(cos(a) * rx * k0, lift, sin(a) * rz * k0), p + Vector3(cos(e) * rx * k1, lift, sin(e) * rz * k1), Vector3.UP, col)


## 挂在墙上的字牌
func board(text: String, x: float, y: float, w: float, h: float, z: float, col: Color, ink: Color, px: float, rim := Color("#6b4f3a")) -> void:
	bx("c", x - w * 0.5 - 0.04, x + w * 0.5 + 0.04, y - h * 0.5 - 0.04, y + h * 0.5 + 0.04, z, z + 0.05, rim)
	bx("enamel", x - w * 0.5, x + w * 0.5, y - h * 0.5, y + h * 0.5, z + 0.05, z + 0.065, col)
	words(text, Vector3(x, y, z + 0.075), px, ink)


## 自己接出来的棚子：靠着墙（z = 0 那面是墙），伸出来 deep
func lean_to(x0: float, x1: float, deep: float, h: float, key: String, door: float, roof := Color("#8f9698")) -> void:
	wall(key, x0, x1, 0.0, h, deep, 0.14, [Rect2(door, -0.1, 0.78, 1.96)])
	bx(key, x0, x0 + 0.14, 0.0, h, 0.0, deep - 0.14)
	bx(key, x1 - 0.14, x1, 0.0, h, 0.0, deep - 0.14)
	bx("cellar", x0 + 0.14, x1 - 0.14, 0.0, h, 0.0, deep - 0.5)
	bc("iron", Vector3((x0 + x1) * 0.5, h + 0.20, deep * 0.5 + 0.06), Vector3(x1 - x0 + 0.34, 0.04, deep + 0.5), 0.0, 0.16, roof)
	bx("c", door + 0.03, door + 0.75, 0.04, 1.84, deep - 0.11, deep - 0.07, Color("#5f7a6b"))
	for k in 4:
		bx("flat", door + 0.10 + k * 0.17, door + 0.115 + k * 0.17, 0.06, 1.82, deep - 0.07, deep - 0.064, Color("#3f5348"))
	for x: float in [door - 0.05, door + 0.78]:
		bx("wood", x, x + 0.06, 0.0, 1.92, deep - 0.12, deep + 0.03)
	for k in 5:      # 压顶的砖
		bc("c", Vector3(lerpf(x0 + 0.1, x1 - 0.1, k / 4.0), h + 0.12 - 0.02 * (k % 2), deep + 0.05 - 0.4 * (k % 2)), Vector3(0.24, 0.07, 0.12), k * 0.7, 0.16, Color("#9c5546"))
	solid(x0, x1, 0.0, deep, h)


func bench_at(p: Vector3, yaw: float, long := 1.1, h := 0.42, col := Color("#8a5f3e")) -> void:
	at(p, yaw, func() -> void: bench(-long * 0.5, long * 0.5, 0.0, h, col, 0.12))


## 竹躺椅
func lounger(p: Vector3, yaw: float) -> void:
	at(p, yaw, func() -> void:
		for z: float in [-0.29, 0.29]:
			rod([Vector3(-0.42, 0.0, z), Vector3(0.34, 0.44, z)], 0.018, Color("#b8924e"), 5)
			rod([Vector3(0.40, 0.0, z), Vector3(-0.30, 0.50, z)], 0.018, Color("#b8924e"), 5)
			rod([Vector3(-0.42, 0.60, z), Vector3(0.36, 0.56, z)], 0.020, Color("#a67f3e"), 5)
		r(Vector3(0.14, 0.38, 0), Vector3(0.70, 0.03, 0.54), 0.0, 0.0, 0.10, Color("#d2b374"))
		r(Vector3(-0.42, 0.70, 0), Vector3(0.80, 0.03, 0.54), 0.0, 0.0, -0.95, Color("#c9a864"))
		for k in 6:
			r(Vector3(-0.24 - k * 0.065, 0.50 + k * 0.09, 0), Vector3(0.012, 0.012, 0.55), 0.0, 0.0, -0.95, Color("#94702f")))
	solid(p.x - 0.4, p.x + 0.4, p.z - 0.35, p.z + 0.35, 0.8)


## 一架子藤：四根桩、横杆、叶子、垂下来的瓜。x0..x1、z0..z1，高 h
func trellis(x0: float, x1: float, z0: float, z1: float, h: float) -> void:
	for x: float in [x0, x1]:
		for z: float in [z0, z1]:
			pole(Vector3(x, 0, z), 0.045, h, Color("#8d6f4c"), 0.035, 7)
			solid(x - 0.08, x + 0.08, z - 0.08, z + 0.08, h)
	var n := int((z1 - z0) / 0.55)
	for i in n + 1:
		var z := lerpf(z0 - 0.15, z1 + 0.15, float(i) / n)
		rod([Vector3(x0 - 0.25, h + 0.02, z), Vector3(x1 + 0.15, h + 0.05, z)], 0.020, Color("#a88a5c"), 5)
	for x: float in [x0, (x0 + x1) * 0.5, x1]:
		rod([Vector3(x, h, z0 - 0.3), Vector3(x, h, z1 + 0.3)], 0.028, Color("#97774c"), 5)
	season_only(["spring", "summer", "autumn"], func() -> void:
		for k in 5:
			var x := _deco.randf_range(x0 + 0.3, x1 - 0.3)
			var z := _deco.randf_range(z0 + 0.3, z1 - 0.3)
			var l := _deco.randf_range(0.25, 0.42)
			rod([Vector3(x, h, z), Vector3(x + 0.02, h - 0.14, z), Vector3(x + 0.03, h - 0.14 - l, z)], 0.034, Color("#8fae5a"), 7)
		for k in 9:
			ell(Vector3(_deco.randf_range(x0 - 0.2, x1 + 0.2), h + _deco.randf_range(0.06, 0.2), _deco.randf_range(z0 - 0.2, z1 + 0.2)), Vector3(0.06, 0.035, 0.06), Color("#f0c23e"), 7, 4))
	var st := _leaf_tool()
	for i in int((x1 - x0) * (z1 - z0) * 14.0):
		var p := Vector3(_deco.randf_range(x0 - 0.3, x1 + 0.3), h + _deco.randf_range(0.02, 0.22), _deco.randf_range(z0 - 0.35, z1 + 0.35))
		_card(st, p, Vector3(_deco.randf_range(-0.5, 0.5), 1.0, _deco.randf_range(-0.5, 0.5)).normalized(), _deco.randf_range(0.15, 0.27), _deco.randf() * TAU)
	for i in int((x1 - x0 + z1 - z0) * 14.0):      # 边上垂下来的
		var u := _deco.randf()
		var e := i % 4
		var p := Vector3(lerpf(x0, x1, u), 0, (z0 if e == 0 else z1) + 0.3 * (-1.0 if e == 0 else 1.0)) if e < 2 else Vector3((x0 if e == 2 else x1) + 0.28 * (-1.0 if e == 2 else 1.0), 0, lerpf(z0, z1, u))
		p.y = h + 0.12 - pow(_deco.randf(), 2.0) * 0.75
		var out := Vector3(p.x - (x0 + x1) * 0.5, 0.4, p.z - (z0 + z1) * 0.5).normalized()
		_card(st, p, out, _deco.randf_range(0.13, 0.22), PI + _deco.randf_range(-0.6, 0.6))


# ---------------------------------------------------------------- 院子

const YARD := [-57.0, 57.5]      ## 天井正中（平面图）

func yard() -> void:
	_yard_houses()
	at(pt(YARD), 0.0, _court)
	at(pt([-57, 49]), 0.0, _gate)
	_alley_side()
	tree(pt([-60.5, 61.5]), 4.2, 13.0, 6.0, "huai")


func _yard_houses() -> void:
	var main := lot_of("正房")
	at(main.at, 0.0, func() -> void: house(main.long, main.deep, main.h, {"seed": 11, "rise": 1.35, "stacks": [[-3.4, -0.6], [6.0, -0.6]], "tv": [[2.6, 0.2]], "faces": [
		[["double", 0.0, 1.5, 2.5, PLUM], ["couplet", 0.0, 1.5, 2.5], ["win", -2.35, 1.0, 1.7, 1.35, GREEN], ["win", 2.35, 1.0, 1.7, 1.35, GREEN], ["pots", 2.35, 1.5],
			["door", 4.7, 0.95, 2.2, GREEN], ["win", -4.65, 1.0, 1.2, 1.3, OLDWOOD], ["flue", -3.45, 2.5], ["meter", 3.6, 1.5]],
		[["high", 0.0, 2.0, 0.9, 0.55]], [["high", -8, 2.0, 0.9, 0.55], ["high", -3, 2.0, 0.9, 0.55], ["high", 2, 2.0, 0.9, 0.55], ["high", 7, 2.0, 0.9, 0.55], ["pipe", 10.6], ["ivy", 5.0, 1.6, 2.2, 1.5, 120], ["patch", -5.6, 1.2, 1.6, 1.1, "lime"]],
		[["blind", 0.0, 1.1, 1.0, 1.2]]]}))
	var west := lot_of("西屋")
	at(west.at, PI * 0.5, func() -> void: house(west.deep, west.long, west.h, {"seed": 23, "stacks": [[-2.6, 0.4]], "tv": [[4.6, 0.3]], "faces": [
		[["win", 5.3, 1.05, 1.3, 1.3, BLUE], ["door", 3.65, 1.0, 2.25, BLUE], ["couplet", 3.65, 1.0, 2.25], ["win", 1.9, 1.05, 1.3, 1.3, BLUE], ["pots", 1.9, 1.2], ["pipe", 0.6]],
		[], [["high", -4, 2.0, 0.9, 0.55], ["high", 0, 2.0, 0.9, 0.55], ["high", 4, 2.0, 0.9, 0.55], ["ivy", -2.0, 1.5, 1.8, 1.4, 90]], [["blind", 0.0, 1.1, 1.0, 1.2]]]}))
	var east := lot_of("东屋")
	at(east.at, -PI * 0.5, func() -> void: house(east.deep, east.long, east.h, {"seed": 37, "stacks": [[2.2, 0.4]], "tv": [[-4.0, 0.2]], "faces": [
		[["win", -3.0, 1.05, 1.3, 1.3, OLDWOOD], ["door", -1.2, 1.0, 2.25, PLUM], ["win", 0.55, 1.05, 1.3, 1.3, OLDWOOD], ["door", 3.7, 1.0, 2.25, GREEN], ["couplet", 3.7, 1.0, 2.25], ["win", 5.4, 1.05, 1.2, 1.3, GREEN], ["flue", 1.35, 2.5]],
		[["blind", 0.0, 1.1, 1.0, 1.2]], [["high", -4, 2.0, 0.9, 0.55], ["high", 0, 2.0, 0.9, 0.55], ["high", 4, 2.0, 0.9, 0.55], ["pipe", 5.5]], []]}))
	# 两间倒座：一面朝院里，一面朝胡同，挨着门道的那面山墙挂电表、贴告示
	var out_w := [["high", -3.2, 2.0, 1.0, 0.6], ["high", 1.5, 2.0, 1.0, 0.6], ["patch", -0.6, 1.15, 3.0, 1.2, "lime"], ["pipe", 4.5]]
	var out_e := [["high", -2.6, 2.0, 1.0, 0.6], ["high", 2.4, 2.0, 1.0, 0.6], ["ivy", 3.6, 1.8, 0.9, 1.5, 70], ["flue", 0.4, 2.45]]
	var lw := lot_of("倒座", 0)
	at(lw.at, PI, func() -> void: house(lw.long, lw.deep, lw.h, {"seed": 41, "stacks": [[2.4, 0.2]], "faces": [
		[["win", -1.7, 1.05, 1.3, 1.3, GREEN], ["door", -3.6, 0.95, 2.2, OLDWOOD], ["win", 1.6, 1.05, 1.2, 1.3, GREEN]], [["high", 0, 2.0, 0.9, 0.55]], out_w, []]}))
	var le := lot_of("倒座", 1)
	at(le.at, PI, func() -> void: house(le.long, le.deep, le.h, {"seed": 43, "stacks": [[-1.4, 0.2]], "tv": [[-3.0, 0.2]], "faces": [
		[["door", 3.7, 0.95, 2.2, BLUE], ["win", 1.9, 1.05, 1.3, 1.3, BLUE], ["win", -2.0, 1.05, 1.2, 1.3, BLUE]], [["meter", 0.9, 1.45], ["meter", 0.35, 1.45], ["meter", -0.2, 1.45]], out_e, [["blind", 0.0, 1.1, 1.0, 1.2]]]}))
	# 正房门口的灯、帘子
	at(pt([-57, 64]), 0.0, func() -> void:
		for s: float in [-1.0, 1.0]:
			for k in 6:
				bx("flat", s * 0.72 - 0.0 + (-0.02 if s > 0 else 0.02) * k, s * 0.72 + 0.012 + (-0.02 if s > 0 else 0.02) * k, 0.4, 2.0, -0.02, -0.012, Color("#c9a864"))
		bulb(1.0, 2.42, 2.72, 0.30, Color("#4f6b60"))
		_add_lamp(Vector3(0.6, 2.3, 0.9), Color(1.0, 0.76, 0.46), 6.0, 1.5)
		halo(Vector3(1.0, 2.40, 0.32), 0.6, Color(1.0, 0.74, 0.42), 0.8)
		# 廊下码着的：水缸、咸菜坛子、扫帚、小板凳
		lathe(Vector3(1.25, 0, 0.42), [[0.24, 0.0], [0.36, 0.30], [0.38, 0.55], [0.31, 0.74], [0.34, 0.78], [0.29, 0.77]], Color("#5e4a3e"), 16)
		cyl("c", Vector3(1.25, 0.77, 0.42), 0.35, 0.35, 0.03, 14, Color("#a07a50"))
		lathe(Vector3(1.25, 0.80, 0.42), [[0.05, 0.0], [0.11, 0.09], [0.12, 0.09]], TIN, 10)
		solid(0.9, 1.6, 0.05, 0.8, 0.8)
		for k in 2:
			lathe(Vector3(3.7 + k * 0.36, 0, 0.30), [[0.10, 0.0], [0.17, 0.12], [0.16, 0.26], [0.08, 0.34], [0.10, 0.37], [0.0, 0.40]], [Color("#7a5a3c"), Color("#8c7454")][k], 12)
		rod([Vector3(-1.22, 0.32, 0.10), Vector3(-1.12, 1.35, 0.04)], 0.016, WOOD_L, 5)
		r(Vector3(-1.24, 0.17, 0.12), Vector3(0.26, 0.34, 0.07), 0.0, 0.0, -0.08, Color("#c2a058"))
		prop("pots_row", Vector3(-2.4, 0, 0.34), 0.0, 0.95)
		stool(Vector3(-1.7, 0, 0.75), 0.30, 0.15, Color("#a07a50")))


## 天井：原点在正中，北是 -Z
func _court() -> void:
	bx("yard_ground", -6.0, 6.0, -0.05, 0.004, -6.5, 6.5)
	bx("walk", -1.2, 1.2, -0.05, 0.010, -6.2, 6.5)
	stain(Vector3(4.2, 0, -3.8), 1.5, 1.1, Color("#6d6457"))
	stain(Vector3(2.9, 0, -2.9), 0.7, 0.35, Color("#6d6457"))
	stain(Vector3(-4.4, 0, 4.6), 1.1, 0.8, Color("#6a6058"))
	# 树底下：一圈砖、小方桌、竹躺椅、马扎、鸟笼
	for k in 18:
		var a := TAU * k / 18.0
		bc("redbrick", Vector3(-3.5 + cos(a) * 1.0, 0.07, -4.0 + sin(a) * 1.0), Vector3(0.12, 0.16, 0.30), -a, 0.0)
	cyl("earth", Vector3(-3.5, 0, -4.0), 0.96, 0.96, 0.06, 18)
	solid(-4.1, -2.9, -4.6, -3.4, 4.0)
	at(Vector3(-3.7, 0, -1.55), 0.35, func() -> void:
		b(-0.42, 0.42, 0.50, 0.54, -0.42, 0.42, Color("#9b7048"))
		legs(-0.40, 0.40, -0.40, 0.40, 0.50, 0.025, WOOD)
		lathe(Vector3(-0.15, 0.54, -0.1), [[0.07, 0.0], [0.10, 0.05], [0.09, 0.12], [0.03, 0.15], [0.0, 0.17]], Color("#7a4a34"), 10)
		rod([Vector3(-0.06, 0.60, -0.1), Vector3(0.02, 0.67, -0.1)], 0.014, Color("#7a4a34"), 5)
		for p: Vector3 in [Vector3(0.12, 0.54, 0.12), Vector3(-0.2, 0.54, 0.2)]:
			bowl(p, 0.05, 0.05, Color("#e9e2cf"), Color("#a8763c"))
		b(0.12, 0.36, 0.54, 0.70, -0.30, -0.20, Color("#8c5a3c"))
		bx("flat", 0.14, 0.24, 0.57, 0.68, -0.20, -0.194, Color("#d8c79a")))
	solid(-4.15, -3.25, -2.0, -1.1, 0.6)
	lounger(Vector3(-4.95, 0, -1.7), -0.2)
	stool(Vector3(-2.95, 0, -1.2), 0.30, 0.15, Color("#7c5a3e"))
	stool(Vector3(-3.9, 0, -0.7), 0.30, 0.15, Color("#a07a50"))
	rod([Vector3(-1.75, 3.2, -3.0), Vector3(-1.75, 2.62, -3.0)], 0.008, IRON, 4)
	prop("bird_cage", Vector3(-1.75, 2.12, -3.0))
	prop("cat_sleep", Vector3(-5.35, 0, -3.2), 0.6)
	# 树上那盏灯：一根杆子绑在主杈上，高出树冠，全院、半条胡同都认它
	var top := Vector3(-3.5, 13.0, -4.0)
	pole(Vector3(-3.42, 4.0, -3.95), 0.055, 9.0, Color("#75808a"), 0.04, 7)
	lathe(top + Vector3(0.08, -0.08, 0.05), [[0.0, 0.0], [0.17, 0.05], [0.27, 0.20], [0.27, 0.32], [0.16, 0.46], [0.0, 0.50]], Color("#fff3d6"), 16, "lamp")
	lathe(top + Vector3(0.08, 0.36, 0.05), [[0.34, 0.0], [0.22, 0.12], [0.06, 0.18], [0.0, 0.26]], Color("#3d6f63"), 14)
	halo(top + Vector3(0.08, 0.15, 0.05), 2.6, Color(1.0, 0.76, 0.44), 0.95)
	_add_lamp(Vector3(-2.6, 4.6, -2.4), Color(1.0, 0.76, 0.46), 11.0, 1.7, 0.0, HIGH_LAMP)
	bulb(-2.6, 3.5, 4.4, -2.4, Color("#4f6b60"))
	halo(Vector3(-2.6, 3.48, -2.4), 0.8, Color(1.0, 0.74, 0.42), 0.8)
	# 公用水龙头：水泥池子、裹着草绳的铁管，排队的桶
	at(Vector3(4.75, 0, -4.9), 0.0, func() -> void:
		bx("concrete", -0.65, 0.65, 0.0, 0.42, -0.42, 0.42)
		bx("c", -0.55, 0.55, 0.36, 0.43, -0.33, 0.33, Color("#4f5a5c"))
		pole(Vector3(0, 0, -0.34), 0.05, 1.05, Color("#a38b5c"), 0.05, 8)
		for i in 6:
			cyl("c", Vector3(0, 0.5 + i * 0.09, -0.34), 0.064, 0.064, 0.03, 8, Color("#7c6840"))
		rod([Vector3(0, 1.05, -0.34), Vector3(0, 1.12, -0.25), Vector3(0, 1.1, -0.06), Vector3(0, 0.98, -0.04)], 0.028, BRASS, 7)
		b(-0.08, 0.08, 1.14, 1.17, -0.28, -0.22, RED)
		rod([Vector3(0, 0.98, -0.04), Vector3(0, 0.62, -0.04)], 0.008, Color("#cfe4ea"), 4)
		bucket(Vector3(0, 0.43, -0.04), Color("#7fa3b5"), true)
		solid(-0.65, 0.65, -0.42, 0.42, 0.6))
	for q: Array in [[3.55, -4.75, "#b8483e"], [3.12, -4.5, "#c3c7ca"], [2.75, -4.15, "#5d8f7e"]]:
		bucket(Vector3(q[0], 0, q[1]), Color(str(q[2])), str(q[2]) == "#c3c7ca")
	at(Vector3(4.6, 0, -3.3), 0.3, func() -> void:      # 洗衣裳：大铝盆、搓板、泡沫
		lathe(Vector3.ZERO, [[0.30, 0.0], [0.40, 0.20], [0.43, 0.21], [0.39, 0.19], [0.0, 0.17]], TIN, 16)
		for k in 7:
			ell(Vector3(cos(k * 2.1) * 0.2, 0.20, sin(k * 2.1) * 0.2), Vector3(0.09, 0.05, 0.09), Color("#f2f4f2"), 7, 4)
		r(Vector3(0.22, 0.32, 0.0), Vector3(0.05, 0.62, 0.26), 0.0, 0.0, -0.75, Color("#b98d5a"))
		stool(Vector3(0.1, 0, 0.62), 0.26, 0.15, Color("#7c5a3e"))
		solid(-0.45, 0.45, -0.45, 0.45, 0.4))
	# 晾衣绳：从树上拉到东屋。左半截空着，看得见正房的门
	clothesline(Vector3(-3.2, 2.72, -3.7), Vector3(5.98, 2.70, -1.6), [[5.35, 1.7, 1.35, Color("#e9e2d2"), 3, "sheet"], [6.75, 0.62, 0.75, Color("#4f8f80"), 0, "shirt"], [7.55, 0.6, 0.72, Color("#d9626f"), 2, "shirt"], [8.3, 0.52, 0.95, Color("#51617c"), 0, "pants"]], 0.12)
	clothesline(Vector3(-5.98, 2.62, 0.6), Vector3(-1.9, 2.66, 5.9), [[0.9, 0.46, 0.5, Color("#e3cf9a"), 1, "towel"], [1.5, 0.46, 0.5, Color("#8fb8c4"), 1, "towel"], [2.5, 0.6, 0.7, Color("#f0e8d6"), 0, "shirt"]], 0.12)
	pole(Vector3(-1.9, 0, 5.9), 0.04, 2.7, Color("#a07a50"), 0.03, 6)
	# 西南角：西屋接出来的小厨房、煤、鸡
	at(Vector3(-6.0, 0, 2.6), PI * 0.5, func() -> void:
		lean_to(-1.6, 1.5, 1.7, 2.15, "oldbrick", 0.35)
		bx("glass", -1.1, -0.2, 1.05, 1.75, 1.70, 1.712, Color(0.95, 0.4, 0.3))
		for e: Array in [[-1.15, -0.15, 1.0, 1.05], [-1.15, -0.15, 1.75, 1.8], [-1.15, -1.1, 1.0, 1.8], [-0.2, -0.15, 1.0, 1.8], [-0.68, -0.63, 1.05, 1.75]]:
			bx("c", e[0], e[1], e[2], e[3], 1.70, 1.73, GREEN)
		cyl("c", Vector3(-1.1, 2.2, 0.9), 0.07, 0.07, 1.2, 8, Color("#6d6660"))
		cyl("c", Vector3(-1.1, 3.4, 0.9), 0.13, 0.03, 0.12, 8, Color("#6d6660"))
		vapor(Vector3(-1.1, 3.45, 0.9), 0.9, 1.8, Color(0.93, 0.92, 0.92), 0.55)
		_add_lamp(Vector3(0.0, 1.9, 2.3), Color(1.0, 0.74, 0.42), 4.5, 1.2)
		halo(Vector3(-0.65, 1.4, 1.85), 0.7, Color(1.0, 0.72, 0.38), 0.45))
	at(Vector3(-5.72, 0, 5.2), PI * 0.5, func() -> void:
		briquettes(-0.75, 0.0, 6, 5)
		b(-0.86, 0.22, 0.60, 0.62, -0.12, 0.16, Color("#3c3a3e"))
		for k in 2:
			bc("c", Vector3(-0.6 + k * 0.6, 0.66, 0), Vector3(0.24, 0.07, 0.12), 0.3 * k, 0.0, Color("#9c5546"))
		solid(-0.9, 0.3, -0.15, 0.2, 0.6))
	at(Vector3(-4.4, 0, 6.1), PI, func() -> void:      # 鸡笼
		b(-0.5, 0.5, 0.06, 0.12, -0.32, 0.32, WOOD)
		b(-0.54, 0.54, 0.58, 0.63, -0.36, 0.36, Color("#8b7a5e"))
		for k in 9:
			b(-0.5 + k * 0.122, -0.475 + k * 0.122, 0.0, 0.58, 0.30, 0.32, WOOD_L)
		b(-0.5, 0.5, 0.12, 0.58, -0.32, -0.30, Color("#6f5a44"))
		for s: float in [-0.5, 0.48]:
			b(s, s + 0.02, 0.12, 0.58, -0.32, 0.32, Color("#7b664c"))
		solid(-0.55, 0.55, -0.36, 0.36, 0.6))
	hen(Vector3(-3.1, 0, 4.3), 0.6, Color("#b06a3c"))
	hen(Vector3(-2.3, 0, 3.4), 2.7, Color("#e6dcc6"))
	hen(Vector3(-3.5, 0, 5.2), -1.4, Color("#5b4334"))
	season_only(["winter"], func() -> void:
		prop("cabbage_pile", Vector3(-3.9, 0, 0.5), 0.2)
		prop("snow_heap", Vector3(2.2, 0, 5.7), 0.0, 0.8))
	# 东南角：丝瓜架，底下停车、写作业
	trellis(2.9, 5.7, 1.0, 5.3, 2.45)
	prop("bicycle", Vector3(5.2, 0, 2.5), PI * 0.5)
	prop("trike", Vector3(2.4, 0, 5.75), 0.05, 0.95)
	solid(1.6, 3.2, 5.3, 6.2, 1.0)
	solid(4.9, 5.5, 1.6, 3.4, 1.0)
	at(Vector3(3.9, 0, 3.0), 0.1, func() -> void:
		b(-0.5, 0.5, 0.52, 0.56, -0.34, 0.34, Color("#a47a4e"))
		legs(-0.48, 0.48, -0.32, 0.32, 0.52, 0.025, WOOD)
		b(-0.3, -0.02, 0.56, 0.572, -0.12, 0.10, Color("#f1ead8"))
		b(0.02, 0.30, 0.56, 0.572, -0.12, 0.10, Color("#f6f0e0"))
		b(0.14, 0.38, 0.56, 0.60, -0.28, -0.14, Color("#4f8f80"))
		bowl(Vector3(-0.36, 0.56, -0.2), 0.07, 0.06, Color("#e9e2cf"), Color("#c8432f"))
		stool(Vector3(0.0, 0, 0.55), 0.30, 0.15, Color("#8a5f3e"))
		solid(-0.5, 0.5, -0.34, 0.34, 0.6))
	bulb(4.3, 2.0, 2.45, 3.2, Color("#c9b98a"))
	_add_lamp(Vector3(4.2, 1.9, 3.2), Color(1.0, 0.74, 0.42), 4.8, 1.3)
	halo(Vector3(4.3, 1.98, 3.2), 0.6, Color(1.0, 0.74, 0.42), 0.8)
	small(func() -> void:
		# 地上的：粉笔画的房子、皮球、小板车、落叶
		for k in 7:
			var w := 0.44
			var o := [[0, 0], [0, 1], [-0.5, 2], [0.5, 2], [0, 3], [-0.5, 4], [0.5, 4]][k] as Array
			var c := Vector3(1.9 + float(o[0]) * w, 0, 0.9 - float(o[1]) * w)
			_square(c, w * 0.5, Color("#ece6d8"))
		ell(Vector3(1.15, 0.11, 1.6), Vector3.ONE * 0.11, Color("#d8574a"), 12, 8)
		prop("kid_toys", Vector3(-1.75, 0, 0.6), 0.5)
		for k in 16:
			stain(Vector3(-3.5 + _deco.randf_range(-2.4, 2.6), 0, -3.6 + _deco.randf_range(-1.8, 2.8)), 0.05, 0.035, Color("#8f9a50")))


## 粉笔线框的一格
func _square(c: Vector3, h: float, col: Color) -> void:
	for e: Array in [[-h, h, -h, -h + 0.02], [-h, h, h - 0.02, h], [-h, -h + 0.02, -h, h], [h - 0.02, h, -h, h]]:
		bx("chalk", c.x + float(e[0]), c.x + float(e[1]), 0.0, 0.016, c.z + float(e[2]), c.z + float(e[3]), col)


## 院门：夹在两间倒座当中的门楼，原点在门道正中，+Z 朝胡同
func _gate() -> void:
	bx("walk", -1.4, 1.4, -0.05, 0.010, -2.0, 2.4)
	for s: float in [-1.0, 1.0]:
		bx("oldbrick", minf(s * 0.98, s * 1.40), maxf(s * 0.98, s * 1.40), 0.0, 3.5, 0.55, 1.55)
		bx("wood", minf(s * 0.90, s * 0.98), maxf(s * 0.90, s * 0.98), 0.0, 2.86, 0.92, 1.10)
		# 门扇往里敞着，贴两边墙：旧红漆、门神、门环
		var x := s * 0.93
		bx("enamel", minf(x, x + s * 0.06), maxf(x, x + s * 0.06), 0.10, 2.76, -0.02, 0.90, Color("#9c3f3a"))
		bx("flat", minf(x - s * 0.008, x), maxf(x - s * 0.008, x), 1.05, 1.95, 0.18, 0.72, Color("#e6c06a"))
		bx("flat", minf(x - s * 0.014, x), maxf(x - s * 0.014, x), 1.15, 1.75, 0.28, 0.62, Color("#3f7d74"))
		ell(Vector3(x - s * 0.02, 1.72, 0.45), Vector3(0.03, 0.10, 0.09), Color("#efc9a4"), 8, 6)
		cyl("c", Vector3(x - s * 0.03, 1.28, 0.10), 0.05, 0.05, 0.02, 10, BRASS)
		# 门墩：石鼓
		at(Vector3(s * 1.12, 0, 1.92), PI * 0.5, func() -> void:
			bx("stone", -0.30, 0.30, 0.0, 0.26, -0.15, 0.15)
			prism(arc(0.0, 0.50, 0.24, 0.24, 18, 0.0, TAU - 0.35), -0.11, 0.11, Color("#a39c90"))
			for z: float in [-0.12, 0.12]:
				prism(arc(0.0, 0.50, 0.15, 0.15, 14, 0.0, TAU - 0.4), z - 0.012, z + 0.012, Color("#8d867b")))
		solid(s * 1.12 - 0.15, s * 1.12 + 0.15, 1.6, 2.25, 0.7)
		# 门边的春联
		bx("c", s * 1.19 - 0.12, s * 1.19 + 0.12, 0.95, 2.55, 1.55, 1.562, Color("#c2473c"))
		for k in 5:
			bx("flat", s * 1.19 - 0.06, s * 1.19 + 0.06, 1.05 + k * 0.29, 1.27 + k * 0.29, 1.562, 1.568, Color("#3a2a28"))
	bx("stone", -0.98, 0.98, 0.0, 0.06, 0.90, 1.12)
	bx("wood", -0.98, 0.98, 2.76, 2.92, 0.92, 1.10)
	bx("oldbrick", -1.4, 1.4, 2.92, 3.5, 0.62, 1.50)
	bx("c", -0.62, 0.62, 2.98, 3.32, 1.50, 1.53, Color("#c2473c"))
	words("槐荫院", Vector3(0, 3.15, 1.54), 0.0058, Color("#f3d58c"))
	for k in 4:      # 门簪
		cyl("enamel", Vector3(-0.54 + k * 0.36, 2.80, 1.14), 0.05, 0.05, 0.08, 6, Color("#3f7463"))
	bx("enamel", 1.04, 1.34, 2.60, 2.78, 1.55, 1.575, Color("#2f5f9e"))
	words("7 号", Vector3(1.19, 2.69, 1.582), 0.0024, Color("#f4f1e6"), 30.0)
	at(Vector3(0, 0, 1.0), 0.0, func() -> void:
		pitched(2.7, 1.7, 3.5, 0.85, "oldbrick", 0.45)
		for s: float in [-1.0, 1.0]:
			r(Vector3(s * 1.55, 4.52, 0), Vector3(0.42, 0.09, 0.14), 0.0, 0.0, s * 0.35, Color("#6b6560")))
	bulb(0.0, 2.45, 2.76, 0.4, Color("#4f6b60"))
	_add_lamp(Vector3(0, 2.4, 2.1), Color(1.0, 0.74, 0.44), 6.5, 1.5)
	halo(Vector3(0, 2.42, 0.4), 0.7, Color(1.0, 0.72, 0.40), 0.85)
	prop("bicycle", Vector3(-1.08, 0, -1.0), PI * 0.5 + 0.03)
	solid(-1.4, -0.85, -1.9, -0.1, 1.0)
	for k in 4:      # 东墙上的信报箱
		bx("c", 1.22, 1.38, 1.05 + 0.0 * k, 1.35, -1.75 + k * 0.32, -1.47 + k * 0.32, Color("#4f7a68"))
		bx("flat", 1.214, 1.22, 1.27, 1.29, -1.70 + k * 0.32, -1.52 + k * 0.32, Color("#23302c"))


## 倒座朝胡同的那一面：刷的字、贴的告示、墙根的石头
func _alley_side() -> void:
	at(pt([-63.2, 47]), 0.0, func() -> void:
		_labels["slogan"] = words("讲卫生 树新风", Vector3(0.6, 1.2, 0.02), 0.0088, Color("#b3483c")))
	at(pt([-50.8, 47]), 0.0, func() -> void:
		prop("notice_board", Vector3(-2.6, 1.0, 0.06), 0.0, 0.9)
		for k in 3:
			bc("stone", Vector3(1.6 + k * 0.8, 0.16, 0.22), Vector3(0.62, 0.32, 0.34), 0.06 * k, 0.0)
		prop("cat_sit", Vector3(2.4, 0.32, 0.22), -0.4))
