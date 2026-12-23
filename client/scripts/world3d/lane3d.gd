extends "res://scripts/world3d/place3d.gd"
## 老街（content/maps/lane.yaml，宽 34 米）：谁都得来的三家铺子。
##   0..11.5 照相馆（橱窗里挂着满月、毕业、结婚、全家福；里间一块画出来的湖光山色）、
##   11.5..22 理发馆（转着的三色柱、三把铸铁椅子、一长条镜子）、22..34 澡堂（棉门帘、一排躺椅、冒热气的池子）。

const W := 34.0
const ZF := 1.0
const ZB := -4.2
const CEIL := 3.5
const CREAM := Color("#f1e6cc")
const WINE := Color("#8f2f3a")
const JADEG := Color("#3f7f70")
const BLUE := Color("#5b86a6")
const GOLD := Color("#d2a350")
const OAK := Color("#7a5236")
const OAK_D := Color("#4f3426")
const STEEL := Color("#b3babb")
const WALLS := [[0.6, 11.5], [11.5, 22.0], [22.0, 34.0]]



func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 1956
	look = p_look
	_base_mats()
	extra_mats.merge({
		"greybrick": [1, "#8b8780", "#5f5b56", Vector2(0.24, 0.07), 0.95, 1.0, 0.3, 0.2, 0.0],
		"slate": [2, "#8d8a80", "#6c695f", Vector2(0.7, 0.45), 0.7, 0.8, 0.3, 0.14, 0.0],
		"cream": [6, "#e9dfc4", "#000000", Vector2.ONE, 0.9, 0.4, 0.3, 0.05, 0.0],
		"planks": [10, "#96683f", "#6f4a2c", Vector2(0.16, 1.0), 0.6, 0.6, 0.1, 0.16, 0.0],
		"tile_w": [2, "#dce5e2", "#9fb0ae", Vector2(0.16, 0.16), 0.3, 0.35, 0.15, 0.05, 0.0],
		"tile_f": [2, "#b7b0a2", "#86806f", Vector2(0.3, 0.3), 0.35, 0.5, 0.25, 0.1, 0.0],
		"checker": [2, "#d8cfb8", "#8b8578", Vector2(0.45, 0.45), 0.4, 0.4, 0.15, 0.18, 0.0],
	})
	for w: Array in [[4.6, 11.5], [13.4, 22.0], [24.0, 34.0]]:
		open_dry.append(_dry_lo.size())
		_dry(Vector3(w[0], -0.05, ZB - 0.4), Vector3(w[1], CEIL, -0.5))
	_begin()
	_ground()
	_roofs()
	part("ground")
	_begin()
	_photo_front()
	_photo_room()
	part("photo")
	_begin()
	_barber()
	part("barber")
	_barber_pole(Vector3(12.45, 1.55, -1.25))
	_begin()
	_bath()
	part("bath")
	puff(Vector3(31.2, 0.7, -3.2), 7, 1.6, 0.6)
	puff(Vector3(32.8, 0.7, -3.0), 6, 1.5, 0.55)
	puff(Vector3(23.2, 1.9, -1.2), 4, 1.0, 0.34)
	_begin()
	_far()
	part("far", false)
	_season()
	_lights()
	set_look(look)
	_props_in(["winter"], [["snow_heap", Vector3(12.2, 0, -0.45), 0.0, 0.7], ["snow_heap", Vector3(22.5, 0, -0.45), 0.0, 0.6]], [[2.0, 11.0, 0.7], [31.0, 24.0, 0.75]])
	set_season(season)


func _ground() -> void:
	bx("slate", -6.0, W + 6.0, -0.06, 0.0, -1.0, ZF)
	bx("slate", -6.0, 4.6, -0.06, 0.0, -9.0, -1.0)
	bx("planks", 4.6, 11.4, -0.02, 0.004, ZB, -0.55)
	bx("checker", 13.4, 21.9, -0.02, 0.004, ZB, -0.55)
	bx("slate", 11.4, 13.4, -0.06, 0.0, ZB, -1.0)
	bx("slate", 21.9, 24.0, -0.06, 0.0, ZB, -1.0)
	bx("tile_f", 24.0, W, -0.02, 0.004, ZB, -0.55)
	kerb_road(-6.0, W + 6.0, ZF)
	# 当街一道青石的门槛
	for e in [[4.6, 11.4], [13.4, 21.9], [24.0, W]]:
		b(e[0], e[1], 0.0, 0.07, -0.62, -0.5, Color("#8f8b80"))


## 三家连着的老房子：青砖山墙、瓦檐、二层木窗，各有各的匾
func _roofs() -> void:
	for i in 3:
		var x0: float = WALLS[i][0]
		var x1: float = WALLS[i][1]
		bx("greybrick", x0, x1, CEIL, 6.4 + 0.3 * (i % 2), ZB - 0.3, -0.75)
		# 瓦檐：一垄一垄
		var n := int((x1 - x0) / 0.26)
		b(x0 - 0.05, x1 + 0.05, CEIL - 0.02, CEIL + 0.12, -0.78, -0.2, OAK_D)
		for k in n:
			var x := x0 + (k + 0.5) * (x1 - x0) / n
			rod([Vector3(x, CEIL + 0.5, -0.76), Vector3(x, CEIL + 0.17, -0.14)], 0.075, Color("#5d5a58") if k % 2 else Color("#6a6764"), 6)
		b(x0, x1, CEIL + 0.42, CEIL + 0.56, -0.86, -0.66, Color("#55524f"))
		# 二层的木格窗
		for k in 3:
			var x := lerpf(x0, x1, (k + 0.5) / 3.0)
			bx("glass", x - 0.62, x + 0.62, 4.75, 5.85, -0.74, -0.73, Color(_rng.randf(), 0.5, 0.4))
			b(x - 0.72, x + 0.72, 4.62, 4.75, -0.76, -0.6, OAK)
			b(x - 0.72, x + 0.72, 5.85, 5.97, -0.76, -0.62, OAK)
			for q in 5:
				b(x - 0.64 + q * 0.32 - 0.02, x - 0.64 + q * 0.32 + 0.02, 4.75, 5.85, -0.74, -0.69, OAK)
			b(x - 0.62, x + 0.62, 5.42, 5.46, -0.74, -0.69, OAK)
		bx(ns("greybrick"), x0 - 0.12, x0 + 0.12, 0.0, 6.9, ZB - 0.3, -0.7)
	bx(ns("greybrick"), W - 0.02, W + 0.3, 0.0, 6.9, ZB - 0.3, ZF)
	_labels["photo"] = _sign(8.0, "河 口 照 相 馆", Color("#23423c"), Color("#f0cf86"))
	_labels["barber"] = _sign(17.6, "理 发 馆", Color("#f1e6cc"), Color("#a5342f"))
	_labels["bath"] = _sign(29.0, "大 众 浴 池", Color("#3f6a84"), Color("#fbf3dc"))


func _sign(x: float, t: String, bg: Color, ink: Color) -> Label3D:
	b(x - 1.75, x + 1.75, 2.8, 3.36, -0.34, -0.26, bg)
	for e in [[-1.8, 1.8, 2.76, 2.81], [-1.8, 1.8, 3.35, 3.4]]:
		b(x + float(e[0]), x + float(e[1]), e[2], e[3], -0.36, -0.24, GOLD)
	return _label(t, Vector3(x, 3.08, -0.24), 0.0098, ink)


# ---------------------------------------------------------------- 照相馆

func _photo_front() -> void:
	# 橱窗：红绒底，大大小小的相片，当中一张上了色的新娘
	bx("greybrick", 0.6, 4.6, 0.0, CEIL, -1.35, -1.0)
	b(0.95, 4.3, 0.62, 2.75, -1.02, -0.96, OAK_D)
	f(1.03, 4.22, 0.7, 2.67, -0.955, WINE)
	b(0.9, 4.35, 0.52, 0.62, -1.02, -0.78, OAK)
	b(0.9, 4.35, 2.75, 2.88, -1.02, -0.82, OAK)
	_portrait(2.62, 1.72, 0.86, 1.2, "bride")
	_portrait(1.52, 2.08, 0.62, 0.78, "baby")
	_portrait(1.52, 1.18, 0.62, 0.68, "kid")
	_portrait(3.72, 2.12, 0.66, 0.7, "grad")
	_portrait(3.72, 1.22, 0.78, 0.62, "family")
	for i in 11:
		ell(Vector3(1.15 + i * 0.295, 2.62, -0.9), Vector3.ONE * 0.034, Color("#fff0c4"), 6, 4, "glow")
	b(0.98, 1.72, 0.18, 0.42, -0.99, -0.96, CREAM)
	_tag(["加印 三毛", "加印 六毛", "加印 一块", "翻拍旧照", "翻拍旧照"], Vector3(1.35, 0.3, -0.94), 0.0036, WINE)
	# 门口的木马：等着照相的孩子骑的
	var c := Vector3(4.05, 0.0, -0.42)
	for s in [-0.12, 0.12]:
		var pts: Array = []
		for k in 7:
			var t := k / 6.0
			pts.append(c + Vector3(lerpf(-0.42, 0.42, t), 0.05 + 0.14 * pow(absf(t - 0.5) * 2.0, 2.0), s))
		rod(pts, 0.022, REDW, 5)
	for e in [[-0.2, -0.1], [-0.2, 0.1], [0.2, -0.1], [0.2, 0.1]]:
		rod([c + Vector3(e[0], 0.42, e[1]), c + Vector3(float(e[0]) * 1.3, 0.09, e[1])], 0.028, CREAM, 6)
	ell(c + Vector3(0, 0.5, 0), Vector3(0.3, 0.13, 0.12), CREAM, 12, 7)
	b(c.x - 0.1, c.x + 0.1, 0.6, 0.65, c.z - 0.11, c.z + 0.11, REDW)
	rod([c + Vector3(0.22, 0.55, 0), c + Vector3(0.36, 0.82, 0)], 0.075, CREAM, 8)
	ell(c + Vector3(0.44, 0.84, 0), Vector3(0.15, 0.07, 0.065), CREAM, 9, 6)
	for k in 4:
		ell(c + Vector3(0.22 + k * 0.035, 0.68 + k * 0.07, 0), Vector3(0.045, 0.05, 0.03), OAK_D, 6, 4)
	rod([c + Vector3(-0.28, 0.54, 0), c + Vector3(-0.42, 0.4, 0)], 0.035, OAK_D, 5)


const REDW := Color("#c23a34")


## 橱窗里的一张相片：木框、衬纸，里头几个色块就是一个人
func _portrait(x: float, y: float, w: float, h: float, kind: String) -> void:
	var z := -0.95
	b(x - w * 0.5 - 0.05, x + w * 0.5 + 0.05, y - h * 0.5 - 0.05, y + h * 0.5 + 0.05, z, z + 0.03, GOLD if kind == "bride" else OAK)
	f(x - w * 0.5, x + w * 0.5, y - h * 0.5, y + h * 0.5, z + 0.032, CREAM)
	var tone := Color("#7f9aa0") if kind == "bride" else Color("#a39a8c")
	f(x - w * 0.5 + 0.04, x + w * 0.5 - 0.04, y - h * 0.5 + 0.04, y + h * 0.5 - 0.04, z + 0.036, tone)
	var skin := Color("#eec3a6") if kind == "bride" else Color("#d8d0c4")
	var people: Array = {"bride": [[0.0, 0.0, 1.0, "#fbf6ee", "#2c2629"]], "baby": [[0.0, -0.1, 1.15, "#efe9de", "#5a544e"]], "kid": [[0.0, -0.05, 0.95, "#6b665f", "#38342f"]],
		"grad": [[0.0, -0.02, 1.0, "#38342f", "#26231f"]], "family": [[-0.24, 0.02, 0.62, "#4c4842", "#2f2b27"], [0.0, -0.1, 0.5, "#ddd5c8", "#2f2b27"], [0.24, 0.0, 0.6, "#8a8378", "#2f2b27"]]}[kind]
	for p in people:
		var s: float = h * 0.4 * float(p[2])
		var cx: float = x + float(p[0])
		var cy: float = y + float(p[1]) * h
		var zz := z + 0.04
		prism(arc(cx, cy - s * 0.95, s * 0.52, s * 0.72, 10), zz, zz + 0.004, Color(str(p[3])), Transform3D.IDENTITY, "flat")
		if kind == "bride":
			prism(arc(cx, cy - s * 0.75, s * 0.5, s * 1.3, 12), zz - 0.002, zz + 0.001, Color("#f7eff0"), Transform3D.IDENTITY, "flat")
		ell(Vector3(cx, cy + s * 0.12, zz + 0.003), Vector3(s * 0.25, s * 0.3, 0.004), Color(str(p[4])), 12, 4, "flat")
		ell(Vector3(cx, cy + s * 0.04, zz + 0.007), Vector3(s * 0.2, s * 0.24, 0.004), skin, 12, 4, "flat")
		if kind == "grad":
			b(cx - s * 0.32, cx + s * 0.32, cy + s * 0.32, cy + s * 0.38, zz, zz + 0.012, Color("#26231f"))
		if kind == "bride":
			for k in 3:
				ell(Vector3(cx - 0.07 + k * 0.07, cy - s * 0.7, zz + 0.012), Vector3(0.05, 0.045, 0.006), REDW if k % 2 else Color("#e88fa4"), 8, 4, "flat")


func _photo_room() -> void:
	bx("cream", 4.6, 11.4, 0.0, CEIL, ZB - 0.3, ZB)
	bx(ns("cream"), 11.3, 11.42, 0.0, CEIL, ZB, -1.2)
	b(4.6, 11.3, CEIL - 0.16, CEIL, ZB, -0.75, CREAM.darkened(0.15))
	# 布景：画出来的湖、亭子、柳条，底下卷着没铺平
	b(6.5, 9.9, 2.92, 3.0, ZB + 0.3, ZB + 0.38, OAK_D)
	var zc := ZB + 0.33
	f(6.6, 9.8, 0.05, 2.95, zc, Color("#bcd6d8"))
	f(6.6, 9.8, 0.05, 1.05, zc + 0.004, Color("#86b0b4"))
	prism([Vector2(6.6, 1.05), Vector2(6.6, 1.5), Vector2(7.3, 1.85), Vector2(8.0, 1.4), Vector2(8.7, 1.75), Vector2(9.8, 1.3), Vector2(9.8, 1.05)], zc + 0.006, zc + 0.01, Color("#8aa9a0"), Transform3D.IDENTITY, "flat")
	for e in [[7.35, 0.9], [7.95, 0.9]]:
		f(float(e[0]) - 0.035, float(e[0]) + 0.035, 0.85, 1.5, zc + 0.014, REDW)
	prism([Vector2(7.1, 1.5), Vector2(8.2, 1.5), Vector2(7.85, 1.75), Vector2(7.65, 1.98), Vector2(7.45, 1.75)], zc + 0.014, zc + 0.018, Color("#c98a3e"), Transform3D.IDENTITY, "flat")
	f(7.1, 8.2, 0.78, 0.86, zc + 0.014, CREAM)
	for i in 9:
		rod([Vector3(9.75 - i * 0.12, 2.95, zc + 0.02), Vector3(9.68 - i * 0.13, 2.2 - 0.06 * ((i * 5) % 4), zc + 0.02), Vector3(9.62 - i * 0.13, 1.75 - 0.1 * ((i * 3) % 4), zc + 0.02)], 0.018, Color("#6f9a5e"), 4)
	for i in 4:
		f(6.9 + i * 0.7, 7.3 + i * 0.7, 0.3 + 0.12 * (i % 2), 0.32 + 0.12 * (i % 2), zc + 0.01, Color("#d6e8e6"))
	b(6.6, 9.8, 0.0, 0.02, zc, -2.4, Color("#86b0b4"))
	# 照相的小凳、一盆假花、纸糊的栏杆
	b(7.55, 8.75, 0.4, 0.46, -3.35, -2.95, WINE)
	legs(7.57, 8.73, -3.33, -2.97, 0.4, 0.03, OAK_D)
	prop("pot_flower", Vector3(9.35, 0.0, -3.2), 0.0, 1.5)
	for i in 5:
		lathe(Vector3(6.72 + i * 0.17, 0.0, -3.1), [[0.04, 0.0], [0.06, 0.16], [0.03, 0.34], [0.05, 0.6]], CREAM, 8)
	b(6.62, 7.5, 0.6, 0.67, -3.16, -3.04, CREAM)
	# 大座机：三条腿、红面黑布罩、铜镜头
	var c := Vector3(5.95, 1.28, -1.95)
	for e in [[-0.32, 0.2], [0.3, 0.26], [0.02, -0.36]]:
		rod([c + Vector3(0, -0.12, 0), Vector3(c.x + float(e[0]), 0.0, c.z + float(e[1]))], 0.026, OAK, 6)
	var xf := Transform3D(Basis(Vector3.UP, 0.55), c)
	for k in 5:
		prism([Vector2(-0.2, -0.17), Vector2(0.2, -0.17), Vector2(0.2, 0.2), Vector2(-0.2, 0.2)], -0.26 + k * 0.07, -0.21 + k * 0.07, Color("#7d2f36") if k % 2 else Color("#5f2128"), xf)
	prism([Vector2(-0.24, -0.21), Vector2(0.24, -0.21), Vector2(0.24, 0.24), Vector2(-0.24, 0.24)], 0.09, 0.17, OAK, xf)
	prism([Vector2(-0.24, -0.21), Vector2(0.24, -0.21), Vector2(0.24, 0.24), Vector2(-0.24, 0.24)], -0.32, -0.26, OAK, xf)
	rod([xf * Vector3(0, 0.02, -0.32), xf * Vector3(0, 0.02, -0.46)], 0.075, GOLD, 12)
	ell(xf * Vector3(0.0, 0.1, 0.24), Vector3(0.27, 0.24, 0.17), Color("#2a2529"), 10, 7)
	drape(c.x - 0.18, c.x + 0.34, 0.72, 1.34, c.z + 0.24, Color("#2a2529"), 4, 1.0, 0.0, 0.03)
	# 两盏大灯：铁皮罩子
	for e in [[5.25, 2.25, -2.9, 1.0], [10.55, 2.2, -2.6, -1.0]]:
		pole(Vector3(e[0], 0.0, e[2]), 0.022, e[1], IRON, 0.022, 6)
		lathe(Vector3(e[0], 0.0, e[2]), [[0.24, 0.0], [0.2, 0.04], [0.03, 0.07]], IRON, 12)
		var s: float = e[3]
		var lf := Transform3D(Basis(Vector3.BACK, -s * 1.15), Vector3(e[0], e[1], e[2]))
		for k in 3:
			var r0 := 0.09 + k * 0.08
			rod([lf * Vector3(0, 0.02 + k * 0.09, 0), lf * Vector3(0, 0.1 + k * 0.09, 0)], r0, STEEL, 12)
		ell(lf * Vector3(0, 0.29, 0), Vector3(0.15, 0.2, 0.2), Color("#fff3cf"), 10, 7, "glow")
	# 墙边：衣架上挂着借人穿的西装和纱，一面镜子
	rod([Vector3(10.15, 1.75, -3.7), Vector3(11.2, 1.75, -3.7)], 0.02, STEEL, 5)
	for x in [10.17, 11.18]:
		pole(Vector3(x, 0.0, -3.7), 0.02, 1.75, STEEL, 0.02, 6)
	for i in 4:
		drape(10.25 + i * 0.23, 10.45 + i * 0.23, 0.7 - 0.25 * (i % 2), 1.7, -3.68 + i * 0.02, [Color("#f7f0ee"), Color("#2d3040"), Color("#f2c4cc"), Color("#5a6a4a")][i], 3, 0.8, 0.0, 0.05)
	b(4.75, 5.4, 0.9, 2.1, ZB, ZB + 0.04, GOLD)
	f(4.81, 5.34, 0.96, 2.04, ZB + 0.041, Color("#b7ced0"))
	f(5.9, 6.4, 1.6, 2.2, ZB + 0.01, CREAM)
	_label("别眨眼\n笑一个", Vector3(6.15, 1.9, ZB + 0.03), 0.0046, WINE)


# ---------------------------------------------------------------- 理发馆

func _barber() -> void:
	bx("greybrick", 11.62, 13.4, 0.0, CEIL, -1.55, -1.3)
	b(12.95, 13.3, 0.0, 2.3, -1.32, -1.26, JADEG)
	f(12.98, 13.27, 1.1, 2.2, -1.255, Color("#c6d8d4"))
	bx("cream", 13.4, 21.9, 0.0, CEIL, ZB - 0.3, ZB)
	bx(ns("cream"), 13.4, 13.5, 0.0, CEIL, ZB, -1.3)
	bx(ns("cream"), 21.8, 21.92, 0.0, CEIL, ZB, -1.2)
	b(13.5, 21.8, CEIL - 0.16, CEIL, ZB, -0.75, CREAM.darkened(0.15))
	b(13.5, 21.8, 0.0, 1.0, ZB, ZB + 0.02, JADEG)
	b(13.5, 21.8, 1.0, 1.05, ZB, ZB + 0.04, CREAM)
	# 一长条镜子，底下一溜台面：推子、粉扑、热毛巾、一排瓶子
	b(13.9, 19.6, 1.12, 2.5, ZB, ZB + 0.05, OAK)
	f(14.0, 19.5, 1.2, 2.42, ZB + 0.052, Color("#bdd3d4"))
	for i in 6:
		r(Vector3(14.6 + i * 0.95, 1.82, ZB + 0.056), Vector3(0.09 if i % 2 else 0.2, 1.1, 0.003), 0.0, 0.0, -0.42, Color("#dcebea"), "flat")
	for x in [15.85, 17.75]:
		b(x - 0.03, x + 0.03, 1.12, 2.5, ZB, ZB + 0.07, OAK)
	b(13.9, 19.6, 0.82, 0.88, ZB, ZB + 0.5, CREAM)
	b(13.95, 19.55, 0.1, 0.82, ZB, ZB + 0.42, OAK)
	for i in 18:
		var x := 14.1 + i * 0.31
		if i % 6 == 5:
			b(x - 0.09, x + 0.09, 0.88, 0.94, ZB + 0.18, ZB + 0.38, Color("#f4efe4"))
		elif i % 3 == 2:
			b(x - 0.03, x + 0.03, 0.88, 0.92, ZB + 0.15, ZB + 0.38, STEEL)
		else:
			lathe(Vector3(x, 0.88, ZB + 0.25), [[0.04, 0.0], [0.042, 0.13], [0.015, 0.18], [0.02, 0.22]], [Color("#7fb0a4"), Color("#e6b84a"), Color("#c8566a"), Color("#efe6d2")][i % 4], 8)
	for x in [14.9, 16.8, 18.7]:
		_barber_chair(x, -2.72)
	bystander(Vector3(18.28, 0.0, -3.1), 1.68, Color("#f4efe4"), IRON)
	# 坐着的那位：围着白布，只露个脑袋
	lathe(Vector3(18.7, 0.55, -2.72), [[0.36, 0.0], [0.3, 0.3], [0.22, 0.58], [0.08, 0.68]], Color("#f6f1e6"), 14)
	person("old", Vector3(18.7, -0.2, -2.5), 1.7, Color.WHITE, 1.4, 1)
	# 洗头的池子、墙上的价目、发型画
	b(20.15, 21.2, 0.7, 0.88, ZB, ZB + 0.6, Color("#f4f1e8"))
	lathe(Vector3(20.68, 0.0, ZB + 0.3), [[0.13, 0.0], [0.09, 0.1], [0.12, 0.7]], Color("#f4f1e8"), 10)
	rod([Vector3(20.68, 0.88, ZB + 0.1), Vector3(20.68, 1.22, ZB + 0.1), Vector3(20.68, 1.24, ZB + 0.34)], 0.022, STEEL, 6)
	b(20.05, 21.5, 1.55, 2.65, ZB, ZB + 0.03, WINE)
	for i in 3:
		_tag([
			["剪发  五毛", "剪发  三块", "剪发  十块", "剪发  三十", "剪发"],
			["烫发  三块", "烫发  二十", "烫发  八十", "烫发  两百", "烫发"],
			["小孩  三毛", "小孩  两块", "小孩  八块", "小孩  二十", "小孩"],
		][i], Vector3(20.78, 2.4 - i * 0.3, ZB + 0.05), 0.0056, Color("#ffe6b0"))
	# 等着的长椅，一摞翻毛了边的画报
	b(20.05, 21.5, 0.4, 0.45, -1.75, -1.35, JADEG)
	b(20.05, 21.5, 0.5, 0.92, -1.79, -1.74, JADEG)
	for x in [20.12, 21.43]:
		b(x - 0.03, x + 0.03, 0.0, 0.42, -1.74, -1.36, IRON)
	# 地上的碎头发
	for i in 26:
		var a := _rng.randf() * TAU
		var q := 0.35 + 0.3 * _rng.randf()
		bc("flat", Vector3(18.7 + cos(a) * q, 0.01, -2.5 + sin(a) * q * 0.7), Vector3(0.09, 0.004, 0.02), _rng.randf() * 3.0, 0.0, Color("#2c2629"))
	prop("snake_plant", Vector3(13.85, 0.0, -2.9), 0.0, 1.3)


func _barber_chair(x: float, z: float) -> void:
	lathe(Vector3(x, 0.0, z), [[0.3, 0.0], [0.28, 0.05], [0.08, 0.1], [0.07, 0.4]], CREAM, 16)
	b(x - 0.27, x + 0.27, 0.44, 0.55, z - 0.26, z + 0.26, WINE)
	b(x - 0.28, x + 0.28, 0.4, 0.45, z - 0.27, z + 0.27, CREAM)
	for s in [-0.31, 0.31]:
		b(x + s - 0.045, x + s + 0.045, 0.7, 0.75, z - 0.24, z + 0.26, WINE)
		rod([Vector3(x + s, 0.45, z + 0.1), Vector3(x + s, 0.7, z + 0.1)], 0.022, CREAM, 6)
	b(x - 0.25, x + 0.25, 0.55, 1.12, z - 0.3, z - 0.22, WINE)
	b(x - 0.12, x + 0.12, 1.14, 1.3, z - 0.3, z - 0.22, WINE)
	b(x - 0.2, x + 0.2, 0.14, 0.18, z + 0.36, z + 0.56, CREAM)
	rod([Vector3(x, 0.42, z + 0.24), Vector3(x, 0.16, z + 0.44)], 0.025, CREAM, 6)


## 门口转着的三色柱：斜条一直往上走
func _barber_pole(at: Vector3) -> void:
	_begin()
	pole(at + Vector3(0, -0.02, 0), 0.115, 0.86, CREAM, 0.115, 16)
	lathe(at + Vector3(0, -0.16, 0), [[0.05, 0.0], [0.15, 0.06], [0.15, 0.15]], STEEL, 14)
	lathe(at + Vector3(0, 0.83, 0), [[0.15, 0.0], [0.15, 0.09], [0.05, 0.16], [0.0, 0.2]], STEEL, 14)
	b(at.x - 0.03, at.x + 0.03, at.y + 0.3, at.y + 0.36, at.z - 0.2, at.z, IRON)
	part("pole")
	var n := Node3D.new()
	n.position = at + Vector3(0, 0.41, 0)
	add_child(n)
	_begin()
	for k in 6:
		var pts: Array = []
		for i in 13:
			var t := i / 12.0
			var a := TAU * k / 6.0 + t * PI * 1.4
			pts.append(Vector3(cos(a) * 0.112, lerpf(-0.4, 0.4, t), sin(a) * 0.112))
		rod(pts, 0.022, REDW if k % 2 else Color("#3f6ea0"), 5)
	_commit(n, false)
	_spins.append([n, Vector3.UP, -1.4])


# ---------------------------------------------------------------- 澡堂

func _bath() -> void:
	# 门：厚棉门帘，掀着一个角
	bx("greybrick", 22.12, 24.0, 0.0, CEIL, -1.55, -1.3)
	b(22.6, 23.8, 0.0, 2.3, -1.32, -1.28, OAK_D)
	drape(22.66, 23.74, 0.12, 2.22, -1.22, Color("#5a7a94"), 5, 1.0, 0.0, 0.035)
	f(23.02, 23.4, 1.2, 1.58, -1.17, CREAM)
	_label("浴", Vector3(23.21, 1.39, -1.15), 0.0075, REDW)
	bx("tile_w", 24.0, W, 0.0, CEIL, ZB - 0.3, ZB)
	bx(ns("tile_w"), 24.0, 24.12, 0.0, CEIL, ZB, -1.3)
	b(24.1, W, CEIL - 0.16, CEIL, ZB, -0.75, CREAM.darkened(0.15))
	b(24.1, 29.7, 0.0, 1.1, ZB, ZB + 0.02, BLUE)
	b(24.1, 29.7, 1.1, 1.15, ZB, ZB + 0.04, CREAM)
	# 衣箱：一格一格，挂着号牌
	for i in 7:
		for j in 2:
			var x := 24.4 + i * 0.52
			b(x, x + 0.48, 1.5 + j * 0.6, 2.04 + j * 0.6, ZB, ZB + 0.36, OAK)
			f(x + 0.04, x + 0.44, 1.54 + j * 0.6, 2.0 + j * 0.6, ZB + 0.361, OAK.lightened(0.1))
			ell(Vector3(x + 0.24, 1.88 + j * 0.6, ZB + 0.37), Vector3(0.05, 0.05, 0.006), GOLD, 9, 4, "flat")
	# 躺椅：铺着蓝白条毛巾，当中小几上一壶茶
	for i in 3:
		var x := 24.95 + i * 1.65
		b(x - 0.36, x + 0.36, 0.34, 0.42, -3.6, -2.0, OAK)
		legs(x - 0.36, x + 0.36, -3.58, -2.02, 0.34, 0.035, OAK_D)
		bc("c", Vector3(x, 0.62, -3.5), Vector3(0.7, 0.07, 0.62), 0.0, -0.75, OAK)
		b(x - 0.34, x + 0.34, 0.42, 0.45, -3.3, -1.98, Color("#eef2ee"))
		for k in 5:
			b(x - 0.3 + k * 0.14, x - 0.25 + k * 0.14, 0.45, 0.454, -3.3, -1.98, BLUE)
		b(x - 0.345, x + 0.345, 0.2, 0.45, -1.985, -1.97, Color("#eef2ee"))
	for i in 2:
		var x := 25.78 + i * 1.65
		b(x - 0.2, x + 0.2, 0.5, 0.54, -2.9, -2.5, OAK)
		legs(x - 0.2, x + 0.2, -2.88, -2.52, 0.5, 0.022, OAK_D)
		lathe(Vector3(x - 0.05, 0.54, -2.7), [[0.07, 0.0], [0.1, 0.06], [0.09, 0.13], [0.03, 0.16], [0.02, 0.19]], Color("#7d4a34"), 10)
		lathe(Vector3(x + 0.11, 0.54, -2.62), [[0.03, 0.0], [0.045, 0.06]], CREAM, 9)
	# 一位泡透了的，盖着毛巾打盹
	ell(Vector3(24.95, 0.56, -2.75), Vector3(0.27, 0.15, 0.7), Color("#f4f6f0"), 12, 7)
	ell(Vector3(24.95, 0.8, -3.44), Vector3(0.105, 0.11, 0.12), Color("#e0a88a"), 10, 7)
	ell(Vector3(24.95, 0.87, -3.48), Vector3(0.12, 0.07, 0.12), Color("#f4f6f0"), 10, 5)
	# 池子那头：一道瓷砖的拱，池沿，绿汪汪的水
	b(29.7, 29.95, 0.0, CEIL, ZB, -2.2, Color("#cfdcd9"))
	prism([Vector2(29.95, 2.35), Vector2(29.95, CEIL), Vector2(W, CEIL), Vector2(W, 2.35)] + arc(31.97, 2.35, 2.02, 0.85, 14), -2.35, -2.2, Color("#dbe6e3"))
	b(29.95, W, 0.0, 0.5, -2.5, -2.2, Color("#e6eeeb"))
	b(29.95, W, 0.5, 0.56, -2.56, -2.14, BLUE)
	b(29.95, W, 0.3, 0.36, ZB, -2.5, Color("#8fc3bb"))
	for i in 7:
		bc("flat", Vector3(30.4 + i * 0.52, 0.365, -3.0 - 0.5 * (i % 3)), Vector3(0.34, 0.004, 0.03), 0.1, 0.0, Color("#d6efea"))
	for e in [[31.1, -3.3, "#2c2629"], [32.6, -3.55, "#d8d3cc"]]:
		ell(Vector3(e[0], 0.42, e[1]), Vector3(0.27, 0.14, 0.17), Color("#e0a88a"), 11, 7)
		ell(Vector3(e[0], 0.68, e[1]), Vector3(0.105, 0.125, 0.105), Color("#e0a88a"), 10, 7)
		ell(Vector3(e[0], 0.75, float(e[1]) - 0.02), Vector3(0.115, 0.09, 0.11), Color(str(e[2])), 10, 6)
		b(float(e[0]) - 0.09, float(e[0]) + 0.09, 0.82, 0.86, float(e[1]) - 0.08, float(e[1]) + 0.08, Color("#f4f6f0"))
	f(30.6, 33.4, 2.62, 3.0, -2.19, CREAM)
	_label("水 烫 慢 下", Vector3(32.0, 2.81, -2.17), 0.0062, REDW)
	# 池边：木屐、搓澡巾、肥皂盒、木桶
	for i in 2:
		lathe(Vector3(30.4 + i * 0.44, 0.0, -1.8), [[0.15, 0.0], [0.18, 0.26], [0.17, 0.27]], WOOD_L, 12)
	for i in 4:
		b(31.6 + i * 0.2, 31.7 + i * 0.2, 0.0, 0.05, -1.95, -1.72, OAK)
	# 柜台：卖澡票的、一排暖壶、搓背的牌子
	b(28.55, 29.6, 0.0, 0.98, -1.75, -1.3, OAK)
	b(28.5, 29.65, 0.98, 1.04, -1.8, -1.25, CREAM)
	f(28.65, 29.5, 0.2, 0.8, -1.298, BLUE)
	_tag(["澡票 一块", "澡票 三块", "澡票 二十", "澡票 四十", "澡 票"], Vector3(29.07, 0.5, -1.28), 0.0054, CREAM)
	for i in 3:
		thermos(Vector3(28.75 + i * 0.22, 1.04, -1.6), [REDW, BLUE, JADEG][i])


func _season() -> void:
	_begin()
	for i in 4:
		lathe(Vector3(11.75 + i * 0.3, 0.0, -0.9), [[0.09, 0.0], [0.12, 0.2], [0.13, 0.22]], Color("#9c5546"), 9)
		prop("bloom_pink" if i % 2 else "bloom_gold", Vector3(11.75 + i * 0.3, 0.2, -0.9), i * 0.7, 0.55)
	_season_nodes.append([part("pots"), ["spring", "summer"]])
	# 冬天：澡堂门口晾着冻硬的毛巾，檐下几根冰溜子
	_begin()
	for i in 16:
		var x := 22.4 + i * 0.7
		lathe(Vector3(x, CEIL - 0.26 - 0.08 * (i % 3), -0.2), [[0.0, 0.0], [0.035, 0.26 + 0.08 * (i % 3)]], Color("#dceaf0"), 6)
	_season_nodes.append([part("ice", false), ["winter"]])


func _far() -> void:
	for i in 9:
		var x := -9.0 + i * 5.6
		var h := 8.0 + 2.6 * ((i * 5) % 3)
		bx("plaster_far", x, x + 4.8, 0.0, h, -30.0, -24.0)
		for j in 4:
			for k in int(h / 2.4):
				bx("glass_far", x + 0.4 + j * 1.1, x + 1.0 + j * 1.1, 0.9 + k * 2.4, 2.1 + k * 2.4, -24.0, -23.95, Color(_rng.randf(), _rng.randf(), _rng.randf()))
	# 澡堂的烟囱
	pole(Vector3(33.0, 4.0, -7.0), 0.4, 6.5, Color("#8f5140"), 0.3, 12)
	_tree(Vector3(-0.9, 0.0, -2.6), 1.5, "huai")
	globe_lamp(Vector3(-1.9, 0.0, -0.8), 3.2)
	_wire(Vector3(-4.0, 4.2, -0.6), Vector3(12.0, 4.4, -0.6), 0.3)


func set_look(p_look: String) -> void:
	super.set_look(p_look)
	if _labels.has("photo"):
		(_labels.photo as Label3D).text = {"young": "河 口 影 楼", "middle": "河 口 影 楼", "old": "老 照 相 馆"}.get(p_look, "河 口 照 相 馆")
		(_labels.barber as Label3D).text = {"young": "美 发 厅", "middle": "美 发 厅"}.get(p_look, "理 发 馆")
		(_labels.bath as Label3D).text = {"middle": "洗 浴 中 心"}.get(p_look, "大 众 浴 池")


func _lights() -> void:
	_add_lamp(Vector3(2.6, 2.4, -0.2), Color(1.0, 0.86, 0.6), 3.2, 1.5)
	_add_lamp(Vector3(8.1, 2.7, -2.0), Color(1.0, 0.9, 0.7), 4.8, 1.7, 0.6)
	_flood(Vector3(12.6, 2.5, -0.5), Color(1.0, 0.84, 0.58), 4.5, 1.2)
	_flood(Vector3(23.0, 2.6, -0.4), Color(1.0, 0.84, 0.58), 4.6, 1.2)
	_add_lamp(Vector3(15.8, 2.8, -2.3), Color(1.0, 0.93, 0.8), 4.6, 1.5, 0.6)
	_add_lamp(Vector3(19.8, 2.8, -2.3), Color(1.0, 0.93, 0.8), 4.6, 1.5, 0.6)
	_add_lamp(Vector3(26.4, 2.8, -2.2), Color(1.0, 0.87, 0.64), 5.0, 1.5, 0.6)
	_add_lamp(Vector3(31.8, 2.2, -1.8), Color(1.0, 0.9, 0.72), 4.4, 1.4, 0.6)
	for x in [8.0, 17.6, 29.0]:
		_add_lamp(Vector3(x, 3.2, 0.25), Color(1.0, 0.86, 0.6), 2.4, 1.1)
	(_mat("glass_far") as ShaderMaterial).set_shader_parameter("lit_chance", 0.6)
