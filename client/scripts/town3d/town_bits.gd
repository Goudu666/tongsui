extends "res://scripts/town3d/town_year.gd"
## 哪块都用得上的零碎（docs/TOWN3D.md）：店面、招牌、货架、桌凳、小院门、晾衣绳、自行车、阳台、水龙头、报栏。
## 墙上的、墙根的都是墙皮在 z = 0、+Z 朝路：先 by(墙的两头, …) 或 at() 站过去再搭。

const GOODS: Array[Color] = [Color("#c9473c"), Color("#e2b33c"), Color("#3f7d68"), Color("#e9e1cf"), Color("#4a6aa0"), Color("#d77a3a"), Color("#8b3c6b"), Color("#f0d070")]
const CREAM := Color("#ece2c8")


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
	if w >= 1.25 and h >= 0.48 and not stays:      # 店招：千禧是灯箱，现在是一条深色的、字自己亮
		if era == "now":
			return _fascia(text, x, y, w, h, z, col, ink, px)
		if era == "mil":
			return _light_box(text, x, y, w, h, z, col, ink, px)
	var e := 0.05 if h > 0.4 else 0.03
	var x0 := x - w * 0.5
	var x1 := x + w * 0.5
	var y0 := y - h * 0.5
	var y1 := y + h * 0.5
	bit("c", x0 - e, x1 + e, y0 - e, y1 + e, z, z + 0.05, SHELF, rim, true)
	_bevel("c", x0 - e, x1 + e, y0 - e, y1 + e, z + 0.05, 0.022, e * 0.6, rim.lightened(0.10))      # 一圈起线脚的木框，字底子陷在里头
	_bevel("c", x0 - e * 0.4, x1 + e * 0.4, y0 - e * 0.4, y1 + e * 0.4, z + 0.072, -0.012, e * 0.4, rim.darkened(0.15))
	quad("enamel", Vector3(x0, y0, z + 0.060), Vector3(x1, y0, z + 0.060), Vector3(x1, y1, z + 0.060), Vector3(x0, y1, z + 0.060), Vector3.BACK, col)
	words(text, Vector3(x, y, z + 0.075), px, ink)


## 只有四条斜边，当中空着：框子的线脚
func _bevel(key: String, x0: float, x1: float, y0: float, y1: float, z: float, lift: float, rim: float, col := Color.WHITE) -> void:
	var o := [Vector3(x0, y0, z), Vector3(x1, y0, z), Vector3(x1, y1, z), Vector3(x0, y1, z)]
	var i_ := [Vector3(x0 + rim, y0 + rim, z + lift), Vector3(x1 - rim, y0 + rim, z + lift), Vector3(x1 - rim, y1 - rim, z + lift), Vector3(x0 + rim, y1 - rim, z + lift)]
	var k := Vector2(lift, rim).normalized()
	var ns := [Vector3(0, -k.x, k.y), Vector3(k.x, 0, k.y), Vector3(0, k.x, k.y), Vector3(-k.x, 0, k.y)]
	for e in 4:
		quad(key, o[e], o[(e + 1) % 4], i_[(e + 1) % 4], i_[e], ns[e], col)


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


## 粉笔线框的一格
func _square(c: Vector3, h: float, col: Color) -> void:
	for e: Array in [[-h, h, -h, -h + 0.02], [-h, h, h - 0.02, h], [-h, -h + 0.02, -h, h], [h - 0.02, h, -h, h]]:
		bx("chalk", c.x + float(e[0]), c.x + float(e[1]), 0.0, 0.016, c.z + float(e[2]), c.z + float(e[3]), col)


## 敞着的店面里头：三面墙、天花、地，墙裙颜色 dado。z 是店面那条线，deep 往里多深
func _inside(x0: float, x1: float, z: float, deep: float, h: float, dado: Color) -> void:
	var back := z - deep
	bx("shop_wall", x0, x1, 0.0, h, back - 0.04, back)
	bx("shop_wall", x0 - 0.04, x0, 0.0, h, back, z - 0.28)
	bx("shop_wall", x1, x1 + 0.04, 0.0, h, back, z - 0.28)
	bx("shop_wall", x0, x1, h, h + 0.04, back, z - 0.28)
	bx("c", x0, x1, 0.0, 1.0, back, back + 0.02, dado)
	bx("c", x0, x0 + 0.02, 0.0, 1.0, back, z - 0.28, dado)
	bx("c", x1 - 0.02, x1, 0.0, 1.0, back, z - 0.28, dado)
	bx("concrete", x0, x1, 0.0, 0.03, back, z)
	var tiled: String = ["floor_a", "", "floor_b", "floor_c"][int(_dice(int(x0 * 5.0 + deep * 3.0)) * 4.0)]      # 铺子里的水泥花砖
	if tiled != "":
		Trim.lay(self, tiled, x0 + 0.02, x1 - 0.02, back + 0.02, z - 0.02, 0.034, 0.80, Color(0.92, 0.88, 0.84))


## 一架子货
func _shelf(x0: float, x1: float, y0: float, y1: float, z: float, step := 0.42, deep := 0.26) -> void:
	bx("wood", x0 - 0.03, x0, y0, y1, z, z + deep)
	bx("wood", x1, x1 + 0.03, y0, y1, z, z + deep)
	var y := y0
	while y < y1 - 0.1:
		bx("wood", x0, x1, y, y + 0.025, z, z + deep)
		var x := x0 + 0.03
		while x < x1 - 0.12:
			var w := _rng.randf_range(0.08, 0.17)
			var hh := _rng.randf_range(0.14, step - 0.10)
			var c := GOODS[_rng.randi() % GOODS.size()].lerp(Color("#d8c8a8"), 0.22)
			var kind := int(x * 97.0 + y * 31.0) & 15
			for k in 1 + _rng.randi() % 3:
				if x < x1 - 0.12:
					bx("flat", x, x + w, y + 0.025, y + 0.025 + hh, z + 0.04, z + deep - 0.03, c)
					var tall := minf(hh - 0.01, w * 1.25)      # 包装纸：酱油、茶叶、香皂……同样的挨着摆
					Trim.part(self, "label", kind, 16, Vector3(x + w * 0.5, y + 0.03 + tall * 0.5, z + deep - 0.027), w - 0.006, tall)
				x += w + 0.012
		y += step


## 撑招牌的两根铁
func _brackets(cx: float, z: float, half := 0.8) -> void:
	for s: float in [-half, half]:
		rod([Vector3(cx + s, 2.95, z + 0.10), Vector3(cx + s, 3.05, z + 0.42)], 0.016, IRON, 5)


func _tube_light(x: float, y: float, z: float, reach: float, energy := 1.2, day := 0.55, col := Color(1.0, 0.86, 0.64)) -> void:
	if now():      # 铺子里换了白灯
		col = Color(0.98, 0.97, 0.92)
	bx("c", x - 0.42, x + 0.42, y, y + 0.06, z - 0.05, z + 0.05, Color("#d9d6cb"))
	bx("lamp", x - 0.38, x + 0.38, y - 0.03, y, z - 0.03, z + 0.03)
	_add_lamp(Vector3(x, y - 0.35, z + 0.5), col, reach, energy, day)


func _table(p: Vector3, yaw: float) -> void:
	at(p, yaw, func() -> void:
		b(-0.40, 0.40, 0.68, 0.71, -0.40, 0.40, Color("#b9824f"))
		for s: float in [-1.0, 1.0]:
			rod([Vector3(-0.34, 0.0, s * 0.30), Vector3(0.34, 0.68, s * 0.30)], 0.014, IRON, 5)
			rod([Vector3(0.34, 0.0, s * 0.30), Vector3(-0.34, 0.68, s * 0.30)], 0.014, IRON, 5)
		bowl(Vector3(-0.15, 0.71, 0.1), 0.09, 0.07, Color("#e9ebe6"), Color("#f0e2c4"))
		bowl(Vector3(0.18, 0.71, -0.12), 0.09, 0.07, Color("#e9ebe6"), Color("#b5763a"))
		cyl("c", Vector3(0.0, 0.71, 0.28), 0.035, 0.035, 0.13, 8, Color("#a8493f"))
		for k in 3:
			stool(Vector3(cos(k * 2.1 + 0.6) * 0.72, 0, sin(k * 2.1 + 0.6) * 0.72), 0.40, 0.15, [Color("#a8493f"), Color("#4c7391"), Color("#a07a50")][k])
		solid(-0.42, 0.42, -0.42, 0.42, 0.7))


func _crate(col: Color) -> void:
	b(-0.24, 0.24, 0.0, 0.05, -0.17, 0.17, col.darkened(0.2))
	for y: float in [0.07, 0.20]:
		b(-0.24, 0.24, y, y + 0.07, 0.15, 0.17, col)
		b(-0.24, 0.24, y, y + 0.07, -0.17, -0.15, col)
		b(-0.24, -0.22, y, y + 0.07, -0.17, 0.17, col)
		b(0.22, 0.24, y, y + 0.07, -0.17, 0.17, col)
	for i in 6:
		cyl("shiny", Vector3(-0.17 + (i % 3) * 0.17, 0.05, -0.08 + (i / 3) * 0.16), 0.034, 0.03, 0.20, 7, Color("#e08a3a") if i % 2 else Color("#5f9a6a"))


func _umbrella(p: Vector3, h: float, rad: float, cols: Array) -> void:
	pole(p, 0.025, h, Color("#b8924e"), 0.025, 6)
	cyl("concrete", p, 0.22, 0.20, 0.10, 12)
	var n := 8
	for i in n:
		var a := TAU * i / n
		var e := TAU * (i + 1) / n
		var u := p + Vector3(cos(a) * rad, h - 0.42, sin(a) * rad)
		var v := p + Vector3(cos(e) * rad, h - 0.42, sin(e) * rad)
		var t := p + Vector3(0, h, 0)
		var nn := Vector3(cos((a + e) * 0.5) * 0.3, 1.0, sin((a + e) * 0.5) * 0.3).normalized()
		var c: Color = cols[i % cols.size()]
		tri("c", u, v, t, nn, c)
		tri("c", u, v, t, -nn, c.darkened(0.25))
		var m := (u + v) * 0.5 - Vector3(0, 0.14, 0)
		tri("c", u, v, m, Vector3(cos((a + e) * 0.5), 0, sin((a + e) * 0.5)), c.darkened(0.06))


## 阳台：预制的小栏板、铁栏杆。what：wash 晾着衣裳、green 一排花、glass 自己封起来的、stuff 堆着东西
func _balcony(cx: float, y: float, w: float, what: String) -> void:
	var x0 := cx - w * 0.5
	var x1 := cx + w * 0.5
	var d := 1.05
	bx("concrete", x0 - 0.03, x1 + 0.03, y - 0.06, y, 0.0, d + 0.04)      # 板边挑出一线，雨水滴在外头
	bx("concrete", x0, x1, y - 0.15, y - 0.06, 0.0, d)
	for s: float in [x0 + 0.10, x1 - 0.24]:      # 底下两只牛腿，往墙上收
		var q := [Vector3(s, y - 0.15, 0.0), Vector3(s, y - 0.15, d * 0.72), Vector3(s, y - 0.24, d * 0.72), Vector3(s, y - 0.46, 0.0)]
		var w_ := Vector3(0.14, 0, 0)
		quad("concrete", q[0], q[1], q[2], q[3], Vector3.LEFT)
		quad("concrete", q[0] + w_, q[1] + w_, q[2] + w_, q[3] + w_, Vector3.RIGHT)
		quad("concrete", q[1], q[1] + w_, q[2] + w_, q[2], Vector3.BACK)
		quad("concrete", q[2], q[2] + w_, q[3] + w_, q[3], Vector3(0, -0.95, 0.3))
	var col := Color("#c7bda6")
	if what == "glass":
		bx("c", x0, x1, y, y + 0.95, d - 0.06, d, Color("#8fae9e"))
		for k in 3:
			raised("c", lerpf(x0, x1, k / 3.0) + 0.05, lerpf(x0, x1, (k + 1) / 3.0) - 0.05, y + 0.10, y + 0.86, d, 0.018, 0.03, Color("#98b7a7"))
		for s: float in [x0, x1 - 0.06]:
			bx("c", s, s + 0.06, y, y + 0.95, 0.0, d, Color("#8fae9e"))
			bx("glass", s + 0.02, s + 0.04, y + 0.95, y + 2.35, 0.0, d - 0.06, Color(0.4, 0.5, 0.2))
		bx("glass", x0, x1, y + 0.95, y + 2.35, d - 0.05, d - 0.04, Color(0.8, 0.35, 0.6))
		for k in 5:
			var x := lerpf(x0, x1 - 0.05, k / 4.0)
			bx("enamel", x, x + 0.05, y + 0.95, y + 2.35, d - 0.06, d, GREEN)
		for yy: float in [y + 0.95, y + 1.85, y + 2.33]:
			bx("enamel", x0, x1, yy, yy + 0.05, d - 0.06, d + 0.01, GREEN)
		bc("iron", Vector3(cx, y + 2.44, d * 0.5), Vector3(w + 0.2, 0.04, d + 0.25), 0.0, 0.12, Color("#8f9698"))
	else:
		bx("c", x0, x1, y, y + 0.48, d - 0.06, d, col)
		bit("c", x0 - 0.02, x1 + 0.02, y + 0.46, y + 0.51, d - 0.08, d + 0.02, ALL, col.lightened(0.08), true)
		for s: float in [x0, x1 - 0.06]:
			bx("c", s, s + 0.06, y, y + 0.48, 0.0, d, col)
			for yy: float in [0.72, 0.98]:
				bit("c", s + 0.012, s + 0.048, y + yy - 0.018, y + yy + 0.018, 0.0, d - 0.03, RR | LL | UU | DD, Color("#5c7a72"), true)
		for yy: float in [0.72, 0.98]:
			var t := 0.018 if yy < 0.9 else 0.026
			bit("c", x0, x1, y + yy - t, y + yy + t, d - 0.03 - t, d - 0.03 + t, ALL, Color("#5c7a72"), true)
		for k in 9:
			var x := lerpf(x0 + 0.04, x1 - 0.04, k / 8.0)
			bit("c", x - 0.011, x + 0.011, y + 0.51, y + 0.96, d - 0.041, d - 0.019, FF | BB | RR | LL, Color("#5c7a72"))
		raised("c", x0 + 0.22, x1 - 0.22, y + 0.10, y + 0.39, d, 0.022, 0.035, [Color("#8fb0a0"), Color("#c98f80"), Color("#d8b878")][int(absf(cx * 3.0 + y)) % 3])
	match what:
		"wash":
			for s: float in [x0 + 0.1, x1 - 0.1]:
				rod([Vector3(s, y + 2.2, 0.0), Vector3(s, y + 2.25, d + 0.5)], 0.02, IRON, 5)
			var wear: Array = []
			var x := 0.35
			var kind := int(absf(cx * 7.0 + y))
			while x < w - 0.3:
				var c: Color = [Color("#e9e2d2"), Color("#4f8f80"), Color("#d9626f"), Color("#51617c"), Color("#e7c96a"), Color("#9fc3cc")][kind % 6]
				wear.append([x, 0.46, 0.55 + 0.12 * (kind % 3), c, kind % 4, ["shirt", "towel", "pants", "shirt"][kind % 4]])
				x += 0.56
				kind += 1
			clothesline(Vector3(x0, y + 2.24, d + 0.38), Vector3(x1, y + 2.24, d + 0.38), wear, 0.03)
		"green":
			var st := _leaf_tool()
			for k in int(w / 0.36):
				var c := Vector3(x0 + 0.25 + k * 0.36, y + 1.02, d - 0.02)
				lathe(c - Vector3(0, 0.02, 0), [[0.08, 0.0], [0.11, 0.16], [0.12, 0.16], [0.10, 0.14]], [Color("#a8583f"), Color("#8f9ea0"), Color("#c9a24a")][k % 3], 9)
				for q in 7:
					var a := TAU * q / 7.0
					_card(st, c + Vector3(cos(a) * 0.10, 0.22 + 0.06 * (q % 2), sin(a) * 0.10), Vector3(cos(a), 0.6, sin(a)).normalized(), 0.15, _deco.randf() * TAU)
				if k % 2 == 0:
					for q in 5:
						ell(c + Vector3(cos(q * 1.4) * 0.13, 0.30 + 0.05 * (q % 2), 0.08 + sin(q * 1.4) * 0.10), Vector3.ONE * 0.045, Color("#d9485f") if k % 4 == 0 else Color("#f0b84a"), 6, 4)
			for q in 22:      # 垂下来的
				_card(st, Vector3(_deco.randf_range(x0 + 0.1, x1 - 0.1), y + 0.9 - pow(_deco.randf(), 1.6) * 1.0, d + 0.05), Vector3(_deco.randf_range(-0.4, 0.4), 0.3, 1.0).normalized(), _deco.randf_range(0.11, 0.18), PI + _deco.randf_range(-0.6, 0.6))
		"stuff":
			b(x0 + 0.12, x0 + 0.72, y, y + 0.78, 0.35, 0.9, Color("#b49164"))
			b(x0 + 0.16, x0 + 0.62, y + 0.78, y + 1.12, 0.40, 0.85, Color("#a5855a"))
			rod([Vector3(x1 - 0.4, y, 0.5), Vector3(x1 - 0.3, y + 1.7, 0.3)], 0.018, WOOD_L, 5)
			prop("bird_cage", Vector3(x1 - 0.6, y + 1.55, 0.75), 0.0, 0.9)
			rod([Vector3(x1 - 0.6, y + 2.6, 0.75), Vector3(x1 - 0.6, y + 2.0, 0.75)], 0.008, IRON, 4)


## 站到 a、c 那堵墙跟前：离 a 有 u 米，墙皮在 z = 0，+Z 朝着 road 那一点
func by(a: Array, c: Array, u: float, road: Array, build_it: Callable) -> void:
	var d := (pt(c) - pt(a)).normalized()
	var p := pt(a) + d * u
	var n := Vector3(-d.z, 0, d.x)
	if n.dot(pt(road) - p) < 0.0:
		n = -n
	at(p + n * 0.12, atan2(n.x, n.z), build_it)


## 一户人家的小院门：两根砖垛、一顶小瓦檐、两扇漆门、门牌、灯
func _yard_door(no: String, col: Color, red := true, open_ := false) -> void:
	for s: float in [-1.0, 1.0]:
		bx("oldbrick", minf(s * 0.60, s * 0.92), maxf(s * 0.60, s * 0.92), 0.0, 2.72, -0.10, 0.20)
		bx("stone", minf(s * 0.58, s * 0.95), maxf(s * 0.58, s * 0.95), 0.0, 0.42, -0.10, 0.24)
		bx("wood", minf(s * 0.52, s * 0.60), maxf(s * 0.52, s * 0.60), 0.0, 2.26, -0.02, 0.10)
		var x0 := 0.008 if s > 0.0 else -0.52
		var skin := Color(col.r, col.g, col.b)
		if open_ and s > 0.0:      # 开着半扇：里头是影壁和一点绿
			bx("c", 0.0, 0.52, 0.05, 2.20, -0.02, 0.0, Color("#4f4a52"))
			bx("lime", 0.06, 0.52, 0.30, 1.70, 0.0, 0.006)
			bx("flat", 0.16, 0.44, 0.75, 1.30, 0.006, 0.010, Color("#c2473c"))
			bx("enamel", 0.47, 0.52, 0.08, 2.20, 0.0, 0.42, skin)
		else:
			bx("enamel", x0, x0 + 0.512, 0.08, 2.20, 0.02, 0.06, skin)
			for y: float in [0.22, 1.02]:
				bx("enamel", x0 + 0.08, x0 + 0.43, y, y + (0.62 if y < 1.0 else 1.0), 0.06, 0.072, skin.darkened(0.16))
			cyl("c", Vector3(s * 0.09, 1.08, 0.075), 0.035, 0.035, 0.015, 8, BRASS)
		if red:
			bx("c", s * 0.76 - 0.10, s * 0.76 + 0.10, 0.90, 2.18, 0.20, 0.208, Color("#c2473c"))
			for k in 5:
				bx("flat", s * 0.76 - 0.05, s * 0.76 + 0.05, 0.98 + k * 0.235, 1.16 + k * 0.235, 0.208, 0.213, Color("#3a2a28"))
	bx("wood", -0.60, 0.60, 2.20, 2.32, -0.02, 0.12)
	bx("oldbrick", -0.92, 0.92, 2.32, 2.74, -0.10, 0.17)
	bx("stone", -0.60, 0.60, 0.0, 0.08, -0.02, 0.30)
	if red:
		bx("c", -0.34, 0.34, 2.40, 2.62, 0.17, 0.18, Color("#c2473c"))
	for k in 2:
		cyl("enamel", Vector3(-0.2 + k * 0.4, 2.26, 0.13), 0.045, 0.045, 0.05, 6, Color("#3f7463"))
	bx("enamel", 0.62, 0.90, 2.40, 2.56, 0.17, 0.188, Color("#2f5f9e"))
	words(no, Vector3(0.76, 2.48, 0.194), 0.0022, Color("#f4f1e6"), 24.0)
	prism([Vector2(-0.30, 2.70), Vector2(0.30, 2.70), Vector2(0.0, 3.12)], -0.90, 0.90, Color.WHITE, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 0, 0.02)), "oldbrick")      # 山尖填实
	prism([Vector2(-0.40, 2.50), Vector2(0.0, 3.04), Vector2(0.40, 2.50), Vector2(0.47, 2.50), Vector2(0.0, 3.13), Vector2(-0.47, 2.50)], -1.14, 1.14, Color("#5f5048"), Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3(0, 0, 0.02)))      # 瓦底下的望板：从底下看上去不露天
	at(Vector3(0, 0, 0.02), 0.0, func() -> void:
		pitched(2.1, 0.62, 2.74, 0.42, "oldbrick", 0.17))


## 厨房的窗：铁栏杆、窗台上两盆葱、油烟管子往上冒汽
func _kitchen(x: float, col: Color, smoke := true) -> void:
	bx("wood", x - 0.62, x + 0.62, 1.12, 2.10, 0.0, 0.05)
	bx("glass", x - 0.55, x + 0.55, 1.19, 2.03, 0.05, 0.055, Color(0.35, 0.3, 0.1))
	for s: float in [-0.55, 0.0, 0.55]:
		bx("enamel", x + s - 0.03, x + s + 0.03, 1.15, 2.07, 0.05, 0.075, col)
	bx("stone", x - 0.72, x + 0.72, 1.02, 1.12, 0.0, 0.20)
	for k in 7:
		rod([Vector3(x - 0.54 + k * 0.18, 1.12, 0.13), Vector3(x - 0.54 + k * 0.18, 2.10, 0.13)], 0.009, IRON, 4)
	bx("c", x - 0.60, x + 0.60, 1.60, 1.625, 0.12, 0.14, IRON)
	for k in 2:
		var c := Vector3(x - 0.3 + k * 0.52, 1.12, 0.07)
		lathe(c, [[0.05, 0.0], [0.075, 0.11], [0.06, 0.11]], [Color("#a8583f"), Color("#d8d2c0")][k], 8)
		for q in 5:
			rod([c + Vector3(0, 0.1, 0), c + Vector3(0.05 * cos(q * 1.3), 0.30 + 0.03 * (q % 2), 0.05 * sin(q * 1.3))], 0.007, Color("#5f9a55"), 4)
	bx("c", x - 0.74, x + 0.74, 2.14, 2.20, 0.0, 0.30, Color("#8f9698"))
	_flue(x + 0.98, 2.05)
	if smoke:
		steam(Vector3(x + 0.98, 2.5, 0.42), 0.8, 3)


## 花架子：三层木条，摆满盆
func _flower_steps(x: float, w: float) -> void:
	small(func() -> void:
		for k in 3:
			var y := 0.22 + k * 0.30
			bx("wood", x - w * 0.5, x + w * 0.5, y - 0.03, y, 0.34 - k * 0.15, 0.50 - k * 0.15)
			for i in int(w / 0.27):
				var c := Vector3(x - w * 0.5 + 0.14 + i * 0.27, y, 0.42 - k * 0.15)
				lathe(c, [[0.05, 0.0], [0.08, 0.12], [0.07, 0.12]], [Color("#a8583f"), Color("#8f9ea0"), Color("#c8a06a")][(i + k) % 3], 8)
				var st := _leaf_tool()
				for q in 4:
					var a := TAU * q / 4.0 + i
					_card(st, c + Vector3(cos(a) * 0.05, 0.19, sin(a) * 0.05), Vector3(cos(a), 0.8, sin(a)).normalized(), 0.12, a)
				if (i + k) % 2 == 0:
					for q in 3:
						ell(c + Vector3(0.05 * cos(q * 2.1), 0.27, 0.05 * sin(q * 2.1)), Vector3.ONE * 0.03, [Color("#d9556a"), Color("#e7b14a"), Color("#efe6d8")][(i + k * 2) % 3], 6, 4)
		for s: float in [-0.5, 0.5]:
			rod([Vector3(x + s * w, 0.0, 0.50), Vector3(x + s * w, 0.90, 0.04)], 0.02, OLDWOOD, 4))
	solid(x - w * 0.5, x + w * 0.5, 0.0, 0.52, 0.9)


## 煤垛：码齐的蜂窝煤，上头盖块油毡压两块砖
func _coal(x: float, n := 6) -> void:
	briquettes(x - n * 0.085 + 0.085, 0.14, n, 6)
	b(x - n * 0.085 - 0.06, x + n * 0.085 + 0.06, 0.72, 0.745, 0.0, 0.30, Color("#3c3a3e"))
	for k in 2:
		bc("c", Vector3(x - 0.25 + k * 0.5, 0.78, 0.15), Vector3(0.24, 0.07, 0.12), 0.3 * k, 0.0, Color("#9c5546"))
	solid(x - n * 0.09, x + n * 0.09, 0.0, 0.3, 0.75)


## 白灰底子的标语
func _say(x: float, text: String, col := Color("#b3483c"), w := 3.0) -> void:
	if now():
		return _say_now(x, text, col, w)
	bx("lime", x - w * 0.5, x + w * 0.5, 0.95, 1.85, 0.0, 0.012)
	words(text, Vector3(x, 1.40, 0.02), 0.0092, col, 45.0)


## 蓝搪瓷的胡同牌子
func _name_plate(x: float, text := "槐荫胡同") -> void:
	bx("enamel", x - 0.52, x + 0.52, 1.72, 2.02, 0.0, 0.025, Color("#2f5f9e"))
	bx("flat", x - 0.49, x + 0.49, 1.75, 1.99, 0.025, 0.028, Color("#f4f1e6"))
	bx("flat", x - 0.475, x + 0.475, 1.765, 1.975, 0.028, 0.031, Color("#2f5f9e"))
	words(text, Vector3(x, 1.87, 0.036), 0.0038, Color("#f4f1e6"), 45.0)


## 横过胡同的一根晾衣绳：两头的竹竿绑在墙头上
func _across(a: Array, c: Array, h: float, wear: Array) -> void:
	for p: Array in [a, c]:
		rod([pt(p, 2.0), pt(p, h + 0.15)], 0.028, Color("#b89a5c"), 6)
	clothesline(pt(a, h), pt(c, h), wear, 0.10)


## 绿邮筒
func _mailbox(x: float) -> void:
	at(Vector3(x, 0, 0.32), 0.0, func() -> void:
		cyl("enamel", Vector3.ZERO, 0.21, 0.21, 0.12, 14, Color("#2c4a40"))
		cyl("enamel", Vector3(0, 0.12, 0), 0.18, 0.18, 0.95, 14, Color("#2f7a5b"))
		lathe(Vector3(0, 1.07, 0), [[0.22, 0.0], [0.22, 0.05], [0.14, 0.13], [0.0, 0.16]], Color("#2f7a5b"), 14, "enamel")
		bx("flat", -0.09, 0.09, 0.90, 0.93, 0.176, 0.186, Color("#1c2b26"))
		bx("flat", -0.10, 0.10, 0.52, 0.74, 0.178, 0.188, Color("#f0ead8"))
		words("邮政", Vector3(0, 0.63, 0.194), 0.0026, Color("#2f7a5b"), 24.0)
		solid(-0.2, 0.2, -0.2, 0.2, 1.2))


## 墙上伸出来的一盏搪瓷罩子灯
func _lamp_shade(p: Vector3, yaw: float) -> void:
	at(p, yaw, func() -> void:
		rod([Vector3(0, 0, 0), Vector3(0, 0.16, 0.25), Vector3(0, 0.12, 0.45)], 0.016, IRON, 5)
		lathe(Vector3(0, -0.06, 0.45), [[0.205, 0.0], [0.20, 0.022], [0.15, 0.07], [0.055, 0.12], [0.045, 0.20]], Color("#4f6b60"), 12, "enamel")
		_cup(Vector3(0, -0.06, 0.45), 0.20, 0.10)
		ell(Vector3(0, -0.06, 0.45), Vector3.ONE * 0.05, Color("#ffe6b0"), 8, 6, "lamp")
		_add_lamp(Vector3(0, -0.25, 0.55), Color(1.0, 0.74, 0.44), 7.0, 1.4)
		halo(Vector3(0, -0.05, 0.45), 0.6, Color(1.0, 0.72, 0.40), 0.8))


## 门窗上头挑出来的一片铁皮檐，两根斜撑
func _hood(x: float, w: float, y: float, col := Color("#6d7a78"), deep := 0.62) -> void:
	bc("iron", Vector3(x, y, deep * 0.5), Vector3(w, 0.035, deep + 0.06), 0.0, 0.20, col)
	for s: float in [-0.5, 0.5]:
		rod([Vector3(x + s * (w - 0.16), y - 0.42, 0.01), Vector3(x + s * (w - 0.16), y - 0.08, deep * 0.85)], 0.014, IRON, 4)


## 店面的木框子：窗洞一圈，几根竖档，y1 下头三分之一处一道横档
func _shopfront(x0: float, x1: float, y0: float, y1: float, z: float, col: Color, n: int, pane := true) -> void:
	frame_in("enamel", x0, x1, y0, y1, 0.075, z - 0.20, z - 0.085, col)
	frame_in("enamel", x0 + 0.075, x1 - 0.075, y0 + 0.075, y1 - 0.075, 0.022, z - 0.20, z - 0.135, col.darkened(0.16))
	bit("enamel", x0 + 0.07, x1 - 0.07, y1 - 0.53, y1 - 0.46, z - 0.20, z - 0.09, FF | BB | UU | DD, col, true)      # 亮子和大玻璃当中那道横档，上沿一条小檐
	bit("enamel", x0 + 0.07, x1 - 0.07, y1 - 0.475, y1 - 0.45, z - 0.20, z - 0.065, FF | UU | DD, col.lightened(0.08))
	for k in range(1, n):
		var x := lerpf(x0, x1, float(k) / n)
		bit("enamel", x - 0.03, x + 0.03, y0, y1, z - 0.20, z - 0.12, FF | BB | RR | LL, col, true)
		bit("enamel", x - 0.010, x + 0.010, y0 + 0.07, y1 - 0.07, z - 0.12, z - 0.102, FF | RR | LL, col.lightened(0.08))
	if pane:      # 上头那一溜小窗是花玻璃，底下的大玻璃擦得亮，只斜着挂两道反光
		bx("glass", x0, x1, y1 - 0.47, y1, z - 0.16, z - 0.15, Color(0.6, 0.4, 0.3))


## 墙上伸出来的牌子，两面都有字：顺着街老远就看见
func _blade(x: float, y: float, text: String, col: Color, ink: Color, h := 1.1, w := 0.46) -> void:
	rod([Vector3(x, y + h * 0.5 + 0.08, 0), Vector3(x, y + h * 0.5 + 0.08, w + 0.24)], 0.016, IRON, 5)
	for s: float in [1.0, -1.0]:
		at(Vector3(x, y, 0.16 + w * 0.5), PI * 0.5 * s, func() -> void:
			bx("c", -w * 0.5 - 0.03, w * 0.5 + 0.03, -h * 0.5 - 0.03, h * 0.5 + 0.03, 0.0, 0.03, ink.darkened(0.25))
			bx("enamel", -w * 0.5, w * 0.5, -h * 0.5, h * 0.5, 0.03, 0.04, col)
			words(text, Vector3(0, 0, 0.05), 0.0052, ink, 50.0))


## 炉子：白铁皮桶，上头坐一把壶
func _kettle_stove(p: Vector3, lit := true) -> void:
	at(p, 0.0, func() -> void:
		cyl("c", Vector3.ZERO, 0.19, 0.20, 0.50, 12, Color("#8f8a84"))
		for y: float in [0.06, 0.44]:
			cyl("c", Vector3(0, y, 0), 0.207, 0.207, 0.03, 12, Color("#6a655f"))
		bx("flat", -0.07, 0.07, 0.10, 0.22, 0.19, 0.205, Color("#1c1719"))
		if lit:
			bx("ember", -0.05, 0.05, 0.11, 0.16, 0.205, 0.21, Color("#e8662e"))
		_kettle(Vector3(0, 0.50, 0), Color("#b9bfc2"))
		solid(-0.22, 0.22, -0.22, 0.22, 0.8))
	if lit:
		steam(p + Vector3(0.16, 0.86, 0), 0.6, 3)


func _kettle(p: Vector3, col: Color, k := 1.0) -> void:
	lathe(p, [[0.13 * k, 0.0], [0.15 * k, 0.05 * k], [0.14 * k, 0.14 * k], [0.06 * k, 0.20 * k], [0.0, 0.21 * k]], col, 12, "shiny")
	rod([p + Vector3(0.12, 0.09, 0) * k, p + Vector3(0.20, 0.13, 0) * k, p + Vector3(0.23, 0.20, 0) * k], 0.018 * k, col, 5)
	rod([p + Vector3(-0.10, 0.18, 0) * k, p + Vector3(-0.07, 0.30, 0) * k, p + Vector3(0.07, 0.30, 0) * k, p + Vector3(0.10, 0.18, 0) * k], 0.010 * k, IRON, 5)


## 搪瓷盆
func _basin(p: Vector3, rad: float, col: Color) -> void:
	lathe(p, [[rad * 0.62, 0.0], [rad * 0.94, 0.11], [rad * 1.03, 0.115], [rad * 0.90, 0.10], [rad * 0.58, 0.012], [0.0, 0.012]], col, 14, "enamel")


## 立着给人看的盆底：一朵红花
func _dish(rad: float, col: Color) -> void:
	prism(arc(0, 0, rad, rad, 16, 0.0, TAU - 0.39), 0.0, 0.05, Color("#33508a"))
	prism(arc(0, 0, rad * 0.94, rad * 0.94, 16, 0.0, TAU - 0.39), 0.05, 0.056, col, Transform3D.IDENTITY, "enamel")
	prism(arc(0, 0, rad * 0.62, rad * 0.62, 14, 0.0, TAU - 0.45), 0.056, 0.060, col.lightened(0.25), Transform3D.IDENTITY, "enamel")
	for k in 5:
		var a := TAU * k / 5.0
		ell(Vector3(cos(a) * rad * 0.18, sin(a) * rad * 0.18, 0.06), Vector3(rad * 0.15, rad * 0.15, 0.006), Color("#d9485f"), 7, 4, "flat")
	ell(Vector3(0, 0, 0.066), Vector3(rad * 0.09, rad * 0.09, 0.006), Color("#f2c84e"), 6, 4, "flat")


## 一张脸：照相馆的样片、理发馆的发型画、影院的大海报（画大了 lift 也放大，几层才不打架）。face 不画五官，只有脸、头发、衣裳
func _head(x: float, y: float, z: float, k: float, hair: String, top: Color, skin := Color("#eebf9c"), lift := 1.0) -> void:
	var ink := Color("#33292c")
	var disc := func(cx: float, cy: float, rx: float, ry: float, dz: float, col: Color, a0 := 0.0, a1 := TAU - 0.42) -> void:
		prism(arc(cx, cy, rx, ry, 12, a0, a1), z + dz * lift, z + (dz + 0.0015) * lift, col, Transform3D.IDENTITY, "flat")
	disc.call(x, y - k * 2.15, k * 1.55, k * 1.35, 0.001, top, 0.0, PI)      # 肩膀
	bx("flat", x - k * 0.30, x + k * 0.30, y - k * 1.3, y - k * 0.6, z + 0.002 * lift, z + 0.0035 * lift, skin.darkened(0.1))
	match hair:
		"bob": disc.call(x, y + k * 0.05, k * 1.12, k * 1.20, 0.001, ink)
		"braids":
			disc.call(x, y + k * 0.15, k * 0.98, k * 1.05, 0.001, ink)
			for s: float in [-1.0, 1.0]:
				disc.call(x + s * k * 0.98, y - k * 1.0, k * 0.24, k * 0.85, 0.0045, ink)
				disc.call(x + s * k * 0.98, y - k * 1.75, k * 0.26, k * 0.18, 0.006, Color("#d9485f"))
	disc.call(x, y, k * 0.80, k * 0.98, 0.004, skin)
	disc.call(x, y + k * 0.30, k * 0.90, k * 0.82, 0.006, ink, 0.12, PI - 0.12)
	if hair == "cap":
		disc.call(x, y + k * 0.42, k * 1.02, k * 0.66, 0.008, Color("#5f7a5a"), 0.0, PI)
		bx("flat", x - k * 1.02, x + k * 1.02, y + k * 0.32, y + k * 0.48, z + 0.009 * lift, z + 0.0105 * lift, Color("#4a6248"))
	for s: float in [-1.0, 1.0]:
		disc.call(x + s * k * 0.30, y - k * 0.10, k * 0.075, k * 0.10, 0.0075, ink)
		disc.call(x + s * k * 0.46, y - k * 0.36, k * 0.16, k * 0.09, 0.0075, Color("#e88f86"))


## 一张样片：木框、衬纸、底色、人
func _portrait(x: float, y: float, w: float, h: float, z: float, who: String, back: Color) -> void:
	bx("wood", x - w * 0.5, x + w * 0.5, y - h * 0.5, y + h * 0.5, z, z + 0.03)
	bx("flat", x - w * 0.46, x + w * 0.46, y - h * 0.46, y + h * 0.46, z + 0.03, z + 0.032, Color("#f4eee1"))
	bx("flat", x - w * 0.38, x + w * 0.38, y - h * 0.38, y + h * 0.38, z + 0.032, z + 0.034, back)
	var k := w * 0.19
	match who:
		"pair":      # 一个青一个梅，头挨着头
			_head(x - w * 0.17, y + h * 0.03, z + 0.034, k * 0.80, "short", Color("#2E8B7A"))
			_head(x + w * 0.17, y - h * 0.01, z + 0.044, k * 0.78, "braids", Color("#D9485F"))
		"couple":
			_head(x - w * 0.15, y + h * 0.05, z + 0.034, k * 0.78, "short", Color("#4a5a78"))
			_head(x + w * 0.17, y - h * 0.01, z + 0.044, k * 0.74, "bob", Color("#c9605c"))
		_: _head(x, y + h * 0.04, z + 0.034, k, who, {"braids": Color("#d9626f"), "cap": Color("#6f8a62"), "bob": Color("#e7c96a"), "short": Color("#4f6f8c")}[who])
	bx("flat", x - w * 0.46, x + w * 0.46, y - h * 0.46, y - h * 0.38, z + 0.052, z + 0.053, Color("#f4eee1"))      # 肩膀底下让衬纸压住


## 大木桶里的夹竹桃
func _oleander(p: Vector3) -> void:
	at(p, 0.0, func() -> void:
		lathe(Vector3.ZERO, [[0.20, 0.0], [0.25, 0.34], [0.26, 0.34], [0.23, 0.32]], Color("#8a5f3e"), 12)
		for y: float in [0.07, 0.27]:
			cyl("c", Vector3(0, y, 0), 0.215 + y * 0.14, 0.218 + y * 0.14, 0.03, 12, IRON)
		for k in 5:
			rod([Vector3(0, 0.30, 0), Vector3(cos(k * 1.26) * 0.16, 1.0 + 0.1 * (k % 2), sin(k * 1.26) * 0.16)], 0.014, Color("#7d6a4a"), 4)
		var st := _leaf_tool()
		for k in 30:
			var a := k * 2.4
			var y := 0.62 + 0.9 * k / 30.0
			_card(st, Vector3(cos(a) * (0.34 - 0.10 * absf(y - 1.0)), y, sin(a) * (0.34 - 0.10 * absf(y - 1.0))), Vector3(cos(a), 0.7, sin(a)).normalized(), 0.17, a)
		for k in 9:
			ell(Vector3(cos(k * 1.9) * 0.30, 0.95 + 0.08 * (k % 6), sin(k * 1.9) * 0.30), Vector3.ONE * 0.05, Color("#e88fa0") if k % 3 else Color("#f6e6e0"), 6, 4)
		solid(-0.3, 0.3, -0.3, 0.3, 1.2))


## 公用水龙头：水泥池子、铜龙头、排队的桶
func _tap() -> void:
	bx("concrete", -0.75, 0.75, 0.0, 0.46, 0.0, 0.14)
	bx("concrete", -0.75, 0.75, 0.0, 0.30, 0.72, 0.84)
	for s: float in [-0.75, 0.63]:
		bx("concrete", s, s + 0.12, 0.0, 0.34, 0.0, 0.84)
	bx("flat", -0.63, 0.63, 0.0, 0.10, 0.14, 0.72, Color("#7f9fa0"))
	bx("lime", -0.9, 0.9, 0.46, 1.5, 0.0, 0.014)
	rod([Vector3(0, 0.0, 0.10), Vector3(0, 1.02, 0.10), Vector3(0, 1.02, 0.32)], 0.030, Color("#7f8a88"), 7)
	rod([Vector3(0, 1.02, 0.32), Vector3(0, 0.92, 0.36)], 0.026, BRASS, 7)
	rod([Vector3(-0.07, 1.12, 0.26), Vector3(0.07, 1.12, 0.26)], 0.014, BRASS, 5)
	words("节约用水", Vector3(0, 1.32, 0.02), 0.0040, Color("#2f6f8c"), 30.0)
	bucket(Vector3(0.0, 0.10, 0.42), Color("#b9bfc2"), true)
	bucket(Vector3(1.05, 0, 0.45), Color("#5f8f9e"), true)
	bucket(Vector3(1.48, 0, 0.42), Color("#c9605c"))
	solid(-0.8, 0.8, 0.0, 0.88, 0.5)
	solid(0.85, 1.7, 0.2, 0.65, 0.5)
	stain(Vector3(0.3, 0, 1.25), 1.1, 0.45, Color("#6b666c"))


## 阅报栏：带小瓦檐的玻璃橱窗，里头贴着四张报
func _news_board() -> void:
	for x: float in [-1.35, 1.35]:
		bx("enamel", x - 0.06, x + 0.06, 0.0, 2.35, 0.16, 0.28, GREEN)
	bx("enamel", -1.35, 1.35, 0.92, 2.22, 0.12, 0.18, GREEN)
	for e: Array in [[-1.3, 1.3, 0.92, 1.0], [-1.3, 1.3, 2.14, 2.22], [-0.03, 0.03, 0.92, 2.22]]:
		bx("enamel", e[0], e[1], e[2], e[3], 0.18, 0.26, GREEN)
	for k in 4:
		var x := -0.96 + k * 0.64
		bx("flat", x - 0.27, x + 0.27, 1.05, 2.08, 0.18, 0.184, Color("#efe8d6"))
		bx("flat", x - 0.23, x + 0.23, 1.90, 2.02, 0.184, 0.187, Color("#b3483c") if k == 0 else Color("#4a464e"))
		bx("flat", x - 0.23, x + 0.02, 1.55, 1.84, 0.184, 0.187, [Color("#8f9a96"), Color("#a89a86")][k % 2])
	small(func() -> void:
		for k in 4:
			var x := -0.96 + k * 0.64
			for line in 11:
				var short := line < 4
				bx("flat", x + (0.05 if short else -0.23), x + 0.23 - 0.03 * (line % 3), 1.80 - line * 0.065, 1.815 - line * 0.065, 0.184, 0.187, Color("#77727a")))
	bc("iron", Vector3(0, 2.48, 0.28), Vector3(3.0, 0.04, 0.72), 0.0, 0.26, Color("#5f7f74"))
	words("阅 报 栏", Vector3(0, 2.18, 0.275), 0.0034, Color("#f6e6a6"), 30.0)
	_add_lamp(Vector3(0, 2.25, 0.8), Color(1.0, 0.82, 0.54), 3.6, 1.0)
	halo(Vector3(0, 2.30, 0.36), 0.5, Color(1.0, 0.80, 0.50), 0.7)
	solid(-1.45, 1.45, 0.0, 0.34, 2.4)


## 自行车棚：石棉瓦顶，靠墙四根铁管，停满了
func _bike_shed(w: float) -> void:
	for x: float in [-w * 0.5, 0.0, w * 0.5]:
		rod([Vector3(x, 0, 1.35), Vector3(x, 1.95, 1.35)], 0.03, GREEN, 6)
		rod([Vector3(x, 1.95, 1.35), Vector3(x, 2.25, 0.0)], 0.022, GREEN, 5)
	quad("iron", Vector3(-w * 0.5 - 0.2, 1.99, 1.68), Vector3(w * 0.5 + 0.2, 1.99, 1.68), Vector3(w * 0.5 + 0.2, 2.36, 0.0), Vector3(-w * 0.5 - 0.2, 2.36, 0.0), Vector3(0, 0.97, 0.22), Color("#a9a59c"))
	quad("c", Vector3(-w * 0.5 - 0.2, 1.97, 1.68), Vector3(w * 0.5 + 0.2, 1.97, 1.68), Vector3(w * 0.5 + 0.2, 2.34, 0.0), Vector3(-w * 0.5 - 0.2, 2.34, 0.0), Vector3(0, -0.97, -0.22), Color("#7f7a72"))
	bx("c", -w * 0.5 - 0.2, w * 0.5 + 0.2, 1.90, 2.0, 1.66, 1.70, Color("#8d897f"))
	for k in 4:
		_bike_plain(Vector3(-w * 0.5 + 0.62 + k * 1.12, 0, 0.74), PI * 0.5 - 0.25, [Color("#2b2f38"), Color("#2f6f66"), Color("#2b2f38"), Color("#a8384a")][k])
	bx("enamel", -0.55, 0.55, 1.62, 1.90, 1.66, 1.69, Color("#2f5f9e"))
	words("存车处", Vector3(0.0, 1.76, 1.70), 0.0044, Color("#f4f1e6"), 36.0)
	solid(-w * 0.5 - 0.1, w * 0.5 + 0.1, 0.0, 1.45, 2.1)


## 靠在街上的车：现在都是共享单车。修车铺里的、院里的还是自己的（as_was）
func prop(n: String, p: Vector3, yaw := 0.0, s := 1.0) -> void:
	if n == "bicycle" and now():
		_bike_plain(p, yaw, SHARED)
		return
	super.prop(n, p, yaw, s)


## 停成一排的自行车：道具库那辆一辆六七千面，四辆就是一栋楼；这辆三百来面，隔两米看一个样
func _bike_plain(p: Vector3, yaw: float, col: Color, basket := true) -> void:
	if now():
		col = SHARED
	at(p, yaw, func() -> void:
		var hub := [Vector3(-0.56, 0.35, 0), Vector3(0.56, 0.35, 0)]
		for c: Vector3 in hub:
			var tyre := Color("#2a282c")
			var n := 14
			for i in n:
				var a := TAU * i / n
				var e := TAU * (i + 1) / n
				var u := Vector3(cos(a), sin(a), 0)
				var v := Vector3(cos(e), sin(e), 0)
				for s: float in [-0.02, 0.02]:
					quad("c", c + u * 0.35 + Vector3(0, 0, s), c + v * 0.35 + Vector3(0, 0, s), c + v * 0.305 + Vector3(0, 0, s), c + u * 0.305 + Vector3(0, 0, s), Vector3(0, 0, signf(s)), tyre)
				quad("c", c + u * 0.35 - Vector3(0, 0, 0.02), c + v * 0.35 - Vector3(0, 0, 0.02), c + v * 0.35 + Vector3(0, 0, 0.02), c + u * 0.35 + Vector3(0, 0, 0.02), u, tyre)
			for k in 4:
				var d := Vector3(cos(PI * k / 4.0), sin(PI * k / 4.0), 0) * 0.31
				rod([c - d, c + d], 0.006, Color("#a9adb0"), 3)
		var crank := Vector3(-0.08, 0.32, 0)
		var seat := Vector3(-0.24, 0.80, 0)
		var head := Vector3(0.38, 0.82, 0)
		for q: Array in [[hub[0], crank], [hub[0], seat], [seat, crank], [seat, head], [crank, Vector3(0.41, 0.66, 0)], [Vector3(0.36, 0.95, 0), hub[1]]]:
			rod(q, 0.019, col, 5)
		rod([Vector3(0.36, 0.98, -0.25), Vector3(0.42, 1.0, 0), Vector3(0.36, 0.98, 0.25)], 0.014, Color("#b9bfc2"), 5)
		ell(seat + Vector3(-0.02, 0.10, 0), Vector3(0.13, 0.035, 0.085), Color("#3a2a24"), 8, 4)
		b(-0.80, -0.38, 0.70, 0.72, -0.07, 0.07, Color("#8f9698"))
		rod([hub[0], Vector3(-0.72, 0.70, 0)], 0.009, Color("#8f9698"), 3)
		for s: float in [-0.10, 0.10]:
			b(crank.x + s - 0.05, crank.x + s + 0.05, 0.30 + s, 0.325 + s, s - 0.04, s + 0.04, Color("#3a3638"))
		if basket:
			if now():      # 共享单车是一只灰塑料筐，后泥瓦上一块锁
				b(0.46, 0.76, 0.74, 0.94, -0.15, 0.15, Color("#4a5058"))
				b(-0.76, -0.62, 0.56, 0.70, -0.05, 0.05, Color("#2f343a"))
			else:
				lathe(Vector3(0.60, 0.74, 0), [[0.11, 0.0], [0.16, 0.20], [0.15, 0.20], [0.10, 0.02]], Color("#c9a860"), 6))


## 先拿墙堵着的路口：平面图上哪天把这堵墙去了，贴在上头的东西也跟着没
func _shut(a: Array, c: Array, u: float, road: Array, build_it: Callable) -> void:
	if (P0["墙"] as Array).any(func(w: Dictionary) -> bool: return pt(w["从"]).distance_to(pt(a)) + pt(w["到"]).distance_to(pt(c)) < 0.1):
		by(a, c, u, road, build_it)


## 每个口子一个样，走两回就认得：地上横一道条石，两头各一个石墩子，靠边一块蓝牌，写通到哪，箭头朝前
func _mouths() -> void:
	var names := {}
	for q: Dictionary in P0["场景"]:
		names[q["id"]] = str(q["名"])
	for e: Dictionary in P0["出口"]:
		var two: Dictionary = e["两头"]
		if not two.has(area):
			continue
		var to: String = two.keys().filter(func(k: String) -> bool: return k != area)[0]
		var a := pt(e["线"][0])
		var c := pt(e["线"][1])
		var out := Vector3(cos(deg_to_rad(float(two[area]["往外"]))), 0, -sin(deg_to_rad(float(two[area]["往外"]))))
		var half := a.distance_to(c) * 0.5
		at((a + c) * 0.5, atan2(-out.x, -out.z), func() -> void:      # +Z 朝块里头，人从那边走过来
			bx("stone", -half, half, -0.02, 0.022, -0.30, 0.30)
			for k in int(half * 2.0 / 0.9) + 1:
				bx("flat", -half + k * 0.9 - 0.012, -half + k * 0.9 + 0.012, 0.022, 0.025, -0.30, 0.30, Color("#6f6a68"))
			for s: float in [-1.0, 1.0]:
				bx("stone", s * (half - 0.22) - 0.17, s * (half - 0.22) + 0.17, 0.0, 0.62, -0.17, 0.17)
				lathe(Vector3(s * (half - 0.22), 0.62, 0), [[0.15, 0.0], [0.19, 0.07], [0.16, 0.19], [0.06, 0.25], [0.0, 0.26]], Color("#a8a29a"), 12, "stone")
				solid(s * (half - 0.22) - 0.2, s * (half - 0.22) + 0.2, -0.2, 0.2, 0.9)
			at(Vector3(half - 0.22, 0, 0.34), 0.0, func() -> void: _guide(names[to], names[area])))


## 蓝搪瓷的路牌：一根铁管，竖着一条，字从上往下念，底下一个朝前的箭头，顶上一盏小灯。背面写着回头是哪儿。
## 竖着窄：人刚从口子进来，镜头贴着这根杆子过，横着的牌子会把头一眼挡掉一角
func _guide(text: String, back: String) -> void:
	pole(Vector3.ZERO, 0.035, 3.30, Color("#5f6f6c"), 0.035, 8)
	var tall := 0.27 * maxi(text.length(), back.length()) + 0.52
	for s: float in [1.0, -1.0]:
		var say := text if s > 0.0 else back
		at(Vector3(0, 3.16 - tall * 0.5, 0.04 * s), 0.0 if s > 0.0 else PI, func() -> void:
			bx("enamel", -0.21, 0.21, -tall * 0.5, tall * 0.5, 0.0, 0.03, Color("#f4f1e6"))
			bx("enamel", -0.19, 0.19, -tall * 0.5 + 0.02, tall * 0.5 - 0.02, 0.03, 0.036, Color("#2f5f9e"))
			words("\n".join(say.split("")), Vector3(0, 0.20, 0.045), 0.0052, Color("#f4f1e6"), 45.0).line_spacing = -6.0
			var y := -tall * 0.5 + 0.10
			prism([Vector2(-0.13, y + 0.14), Vector2(0.0, y + 0.28), Vector2(0.13, y + 0.14)], 0.036, 0.041, Color("#f4f1e6"), Transform3D.IDENTITY, "flat")
			bx("flat", -0.04, 0.04, y, y + 0.16, 0.036, 0.041, Color("#f4f1e6")))
	_lamp_shade(Vector3(0, 3.24, 0.0), 0.0)


## 垂柳，四面都垂：to 树梢往哪边探（引擎的 x、z，米）。clear 底下留多高不扫脸
func willow(at_: Vector3, s := 1.0, to := Vector3.ZERO, clear := 2.3) -> void:
	var keep := _leaf_kind
	_leaf_kind = "willow"
	at(at_, 0.0, func() -> void:
		var top := Vector3(to.x, 3.5 * s, to.z)
		tube("trunk", PackedVector3Array([Vector3(0, -0.1, 0), Vector3(to.x * 0.05, 1.2 * s, to.z * 0.1), Vector3(to.x * 0.5, 2.5 * s, to.z * 0.5), top]), 0.17 * s, 9, 0.11 * s)
		var st := _leaf_tool()
		var limbs: Array = []
		for k in 8:
			var a := TAU * k / 8.0 + _deco.randf() * 0.4
			var out := Vector3(cos(a), 0, sin(a))
			var tip := top + (out * 1.9 + Vector3(0, _deco.randf_range(0.7, 1.3), 0)) * s
			var mid := top.lerp(tip, 0.5) + Vector3(0, 0.5 * s, 0)
			tube("trunk", PackedVector3Array([top, mid, tip]), 0.07 * s, 5, 0.02)
			limbs.append([PackedVector3Array([top, mid, tip]), 0.07 * s, 0.02])
			for j in 5:
				var t := 0.30 + 0.17 * j
				var q: Vector3 = top.lerp(mid, t * 2.0) if t < 0.5 else mid.lerp(tip, (t - 0.5) * 2.0)
				puffball(st, q + Vector3(0, 0.12, 0), Vector3(0.56, 0.44, 0.56) * s, 12, 0.5 * s)
				for i in 5:
					var p := q + Vector3(_deco.randf_range(-0.5, 0.5), 0.1, _deco.randf_range(-0.5, 0.5)) * s
					_strand(st, p, minf(_deco.randf_range(1.3, 3.2) * s, p.y - clear - _deco.randf_range(0.0, 0.5)), a + _deco.randf_range(-0.7, 0.7))
		season_only(["winter"], func() -> void:      # 叶子掉光了，剩一头细枝子
			for l: Array in limbs:
				var q: PackedVector3Array = l[0]
				for j in 9:
					var t := 0.12 + 0.11 * j
					var a := q[0].lerp(q[1], t * 2.0) if t < 0.5 else q[1].lerp(q[2], (t - 0.5) * 2.0)
					var away_ := Vector3(a.x - top.x, 0, a.z - top.z).rotated(Vector3.UP, _deco.randf_range(-1.2, 1.2)).limit_length(0.35)
					var ln := minf(_deco.randf_range(1.2, 2.6) * s, a.y - clear)
					rod([a, a + away_ + Vector3(0, 0.05, 0), a + away_ * 1.6 + Vector3(0, -ln * 0.45, 0), a + away_ * 1.5 + Vector3(0, -ln, 0)], 0.011, Color("#6b5648"), 3))
		_twig_jobs.append(["willow", at_, limbs, 0.6 * s]))
	_leaf_kind = keep


## 一条柳丝：一小枝一小枝的窄叶接着往下挂，越往下越细；face_ 是它的正脸朝哪
func _strand(st: SurfaceTool, q: Vector3, ln: float, face_: float) -> void:
	if ln < 0.4:
		return
	var n := Vector3(cos(face_), 0.35, sin(face_)).normalized()
	var right := Vector3(-sin(face_), 0, cos(face_))
	var count := maxi(3, int(ln / 0.37))
	var phase := q.x * 13.8 + q.z * 48.2
	var uv := [Vector2(2, 1), Vector2(3, 1), Vector2(3, 0), Vector2(2, 0)]      # 叶尖朝下
	for i in count:
		var t := (float(i) + 0.5) / count
		var c := q + Vector3(cos(face_), 0, sin(face_)) * 0.22 * sin(t * 1.8) + right * 0.05 * sin(t * 5.0 + phase) + Vector3(0, -ln * t, 0)
		var w := right * (0.17 - 0.07 * t)
		var v := Vector3(0, 0.28, 0)
		st.set_color(Color(fposmod(phase * 0.37 + i * 0.31, 1.0), 0, 0))
		st.set_normal(frame.basis * (n + right * (0.5 if i % 2 else -0.5)).normalized())
		for k in [0, 2, 1, 0, 3, 2]:
			st.set_uv(uv[k])
			st.add_vertex(frame * ([c - w - v, c + w - v, c + w + v, c - w + v][k] as Vector3))


## 整面墙的画，四米六乘一米九，贴墙摆：0 河上的铁桥和燕子，1 一片向日葵，2 月亮底下屋顶上的猫，3 纸飞机飞过城，4 一列穿过田野的火车
func _painted(kind: int, k := 1.0) -> void:
	at(Vector3.ZERO, 0.0, func() -> void:
		var flat := func(poly: Array, lift: int, col: Color) -> void:
			prism(poly.map(func(q: Vector2) -> Vector2: return Vector2(q.x * k, 0.42 + (q.y + 0.95) * k)), 0.014 + lift * 0.003, 0.016 + lift * 0.003, col, Transform3D.IDENTITY, "flat")
		var box2 := func(x0: float, x1: float, y0: float, y1: float, lift: int, col: Color) -> void:
			flat.call([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)], lift, col)
		var dot := func(x: float, y: float, rad: float, lift: int, col: Color) -> void:
			flat.call(arc(x, y, rad, rad, 16, 0.0, TAU - 0.38), lift, col)
		var hill := func(x0: float, x1: float, y: float, h: float, lift: int, col: Color) -> void:
			var poly: Array = [Vector2(x0, -0.95)]
			for q in 11:
				poly.append(Vector2(lerpf(x0, x1, q / 10.0), y + h * sin(PI * q / 10.0)))
			poly.append(Vector2(x1, -0.95))
			flat.call(poly, lift, col)
		bx("lime", -2.4 * k, 2.4 * k, 0.32, 0.42 + 2.0 * k, 0.0, 0.012)
		box2.call(-2.3, 2.3, -0.95, 0.95, 0, [Color("#f2c79a"), Color("#a9d2dc"), Color("#33456e"), Color("#bfe0df"), Color("#f0d9a0")][kind])
		match kind:
			0:
				dot.call(-1.2, 0.30, 0.36, 1, Color("#e8643c"))
				for q in 5:
					box2.call(-2.3 + q * 0.95, -1.55 + q * 0.95, -0.22, [0.10, 0.28, 0.02, 0.22, 0.12][q], 1, Color("#c98a78") if q % 2 else Color("#b5766e"))
				box2.call(-2.3, 2.3, -0.95, -0.20, 2, Color("#3f8f9c"))
				for q in 6:
					box2.call(-2.0 + q * 0.72, -1.5 + q * 0.72, -0.72 + 0.14 * (q % 3), -0.69 + 0.14 * (q % 3), 3, Color("#a9d8d8"))
				box2.call(-2.3, 2.3, -0.26, -0.16, 4, Color("#2f5f5a"))
				box2.call(-2.3, 2.3, 0.34, 0.40, 4, Color("#2f5f5a"))
				for q in 8:
					var x := -2.3 + q * 0.575
					flat.call([Vector2(x, -0.2), Vector2(x + 0.06, -0.2), Vector2(x + 0.34, 0.36), Vector2(x + 0.28, 0.36)], 5, Color("#2f5f5a"))
					flat.call([Vector2(x + 0.52, -0.2), Vector2(x + 0.58, -0.2), Vector2(x + 0.34, 0.36), Vector2(x + 0.28, 0.36)], 5, Color("#2f5f5a"))
				for q: Array in [[0.5, 0.66], [1.1, 0.78], [1.6, 0.58]]:
					flat.call([Vector2(q[0] - 0.22, q[1] + 0.10), Vector2(q[0], q[1] - 0.03), Vector2(q[0] + 0.22, q[1] + 0.10), Vector2(q[0], q[1] + 0.05)], 6, Color("#2b2a33"))
			1:
				hill.call(-2.3, 2.3, -0.5, 0.35, 1, Color("#8fbf8a"))
				for q in 9:
					var x := -2.0 + q * 0.5
					var y: float = [0.20, -0.08, 0.34, 0.05, 0.42, -0.02, 0.28, 0.08, 0.36][q]
					box2.call(x - 0.025, x + 0.025, -0.95, y, 2, Color("#4f8a58"))
					flat.call([Vector2(x, y - 0.5), Vector2(x + 0.2, y - 0.38), Vector2(x + 0.02, y - 0.62)], 3, Color("#5fa066"))
					for e in 9:
						var a := TAU * e / 9.0
						dot.call(x + cos(a) * 0.19, y + sin(a) * 0.19, 0.075, 4, Color("#f2b53a") if e % 2 else Color("#f6c95a"))
					dot.call(x, y, 0.135, 5, Color("#7a4a30"))
			2:
				dot.call(1.25, 0.38, 0.40, 1, Color("#f6e2a0"))
				for q in 12:
					dot.call(-2.1 + fmod(q * 1.37, 4.2), 0.15 + fmod(q * 0.53, 0.72), 0.022, 1, Color("#f6efd8"))
				for q in 4:
					var x := -2.3 + q * 1.15
					var y: float = [-0.35, -0.15, -0.42, -0.22][q]
					box2.call(x + 0.1, x + 1.05, -0.95, y, 2 + q % 2, [Color("#5b5480"), Color("#6b5f8a"), Color("#4e5a86"), Color("#64608f")][q])
					flat.call([Vector2(x, y), Vector2(x + 1.15, y), Vector2(x + 0.9, y + 0.26), Vector2(x + 0.25, y + 0.26)], 4, Color("#3a3558"))
					box2.call(x + 0.3, x + 0.5, y - 0.38, y - 0.14, 5, Color("#f2b84a"))
					box2.call(x + 0.66, x + 0.86, y - 0.38, y - 0.14, 5, Color("#f2b84a") if q % 2 else Color("#39406a"))
				var c := Vector2(-0.6, 0.11)
				flat.call(arc(c.x, c.y + 0.16, 0.15, 0.20, 12, 0.0, TAU - 0.5), 6, Color("#23202a"))
				dot.call(c.x, c.y + 0.42, 0.11, 6, Color("#23202a"))
				for s: float in [-1.0, 1.0]:
					flat.call([Vector2(c.x + s * 0.10, c.y + 0.46), Vector2(c.x + s * 0.09, c.y + 0.62), Vector2(c.x + s * 0.01, c.y + 0.51)], 6, Color("#23202a"))
				flat.call([Vector2(c.x + 0.10, c.y), Vector2(c.x + 0.44, c.y - 0.02), Vector2(c.x + 0.46, c.y + 0.10), Vector2(c.x + 0.40, c.y + 0.04), Vector2(c.x + 0.10, c.y + 0.06)], 6, Color("#23202a"))
			3:
				for q in 8:
					var h: float = [0.5, 0.8, 0.35, 0.65, 0.95, 0.45, 0.72, 0.55][q]
					box2.call(-2.3 + q * 0.58, -1.76 + q * 0.58, -0.95, -0.95 + h, 1 + q % 2, [Color("#e7a07a"), Color("#d9776a"), Color("#f0c27a"), Color("#8fb8a0")][q % 4])
					for e in int(h / 0.22):
						box2.call(-2.18 + q * 0.58, -2.04 + q * 0.58, -0.86 + e * 0.22, -0.75 + e * 0.22, 4, Color("#f8f1de"))
				for q: Array in [[-1.5, 0.35, 0.40], [-0.3, 0.62, 0.30], [0.75, 0.38, 0.46], [1.75, 0.66, 0.26]]:
					var x: float = q[0]
					var y: float = q[1]
					var s: float = q[2]
					flat.call([Vector2(x - s, y + s * 0.35), Vector2(x + s, y), Vector2(x - s * 0.55, y + s * 0.02)], 5, Color("#ffffff"))
					flat.call([Vector2(x - s * 0.55, y + s * 0.02), Vector2(x + s, y), Vector2(x - s * 0.5, y - s * 0.34)], 6, Color("#d5e3e6"))
					for e in 3:
						box2.call(x - s - 0.22 - e * 0.16, x - s - 0.12 - e * 0.16, y + s * 0.3, y + s * 0.3 + 0.02, 5, Color("#ffffff"))
			4:
				hill.call(-2.3, 0.6, -0.15, 0.38, 1, Color("#9cc08a"))
				hill.call(-0.6, 2.3, -0.20, 0.30, 2, Color("#7fae86"))
				for q in 5:
					box2.call(-2.3 + q * 0.92, -1.84 + q * 0.92, -0.95, -0.50, 3, Color("#e6b450"))
					box2.call(-1.84 + q * 0.92, -1.38 + q * 0.92, -0.95, -0.50, 3, Color("#cfa043"))
				box2.call(-2.3, 2.3, -0.50, -0.44, 4, Color("#4a464e"))
				for q in 5:
					var x := -2.1 + q * 0.82
					box2.call(x, x + 0.76, -0.38, 0.02, 5, Color("#3f7d5a"))
					box2.call(x, x + 0.76, -0.18, -0.14, 6, Color("#f0c95a"))
					for e in 3:
						box2.call(x + 0.10 + e * 0.22, x + 0.24 + e * 0.22, -0.10, 0.0, 6, Color("#fff3d0"))
					for s: float in [0.16, 0.60]:
						dot.call(x + s, -0.42, 0.06, 6, Color("#2b2a33"))
				dot.call(1.7, 0.55, 0.22, 1, Color("#e8643c"))
		bx("wood", -2.44 * k, 2.44 * k, 0.28, 0.34, 0.0, 0.05))


## 横在巷口的铁拱，一字一个圆牌，当中吊一盏灯。w 两根柱子隔多远
func _lane_arch(text: String, w: float, col: Color, h := 2.9) -> void:
	var half := w * 0.5
	for s: float in [-half, half]:
		pole(Vector3(s, 0, 0), 0.06, h, col, 0.06, 8)
		ell(Vector3(s, h + 0.06, 0), Vector3.ONE * 0.10, col, 8, 6, "enamel")
		solid(s - 0.1, s + 0.1, -0.1, 0.1, h)
	for up: float in [0.0, 0.52]:
		var bow: Array = []
		for k in 13:
			var u := k / 12.0
			bow.append(Vector3(lerpf(-half, half, u), h + up * 0.55 + sin(PI * u) * (0.42 + up * 0.55), 0))
		rod(bow, 0.032, col, 5)
	var n := text.length()
	for k in n:
		var x := (k - (n - 1) * 0.5) * minf(0.62, (w - 0.9) / maxf(1.0, n))
		var y := h + 0.14 + cos(x / half * PI * 0.5) * 0.56
		for face_: float in [0.0, PI]:
			at(Vector3(x if face_ == 0.0 else x, y, 0), face_, func() -> void:
				_disc("flat", Vector3(0, 0, 0.04), 0.235, Color("#f6efdc"), 18)
				_disc("flat", Vector3(0, 0, 0.036), 0.265, col, 18)
				words(text[k] if face_ == 0.0 else text[n - 1 - k], Vector3(0, 0, 0.05), 0.0066, Color("#b3342c"), 50.0))
	rod([Vector3(0, h + 0.42, 0), Vector3(0, h + 0.10, 0)], 0.012, IRON, 4)
	ell(Vector3(0, h, 0), Vector3.ONE * 0.11, Color("#ffe9b8"), 10, 8, "lamp")
	halo(Vector3(0, h, 0.1), 0.9, Color(1.0, 0.78, 0.46), 0.7)
