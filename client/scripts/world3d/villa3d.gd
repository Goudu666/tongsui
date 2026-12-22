extends "res://scripts/world3d/place3d.gd"
## 小洋楼（content/maps/villa.yaml，宽 51 米）：最富的那一档的家和家门外。
##   0..16 青家（高得看不见顶的一层）、16..26.6 花园、26.6..35 梧桐马路、35..51 梅家（青家翻过来）。
## 一眼看出富：层高是大杂院的两倍，拱窗落地，绒布窗帘拖到地上，三角钢琴、水晶吊灯、一整面墙的书；门口停着黑色小汽车。

const W := 51.0
const ROOM := 16.0
const ZB := -3.3
const ZF := 1.0
const CEIL := 4.9
const CREAM := Color("#efe7d6")
const WALNUT := Color("#5a3626")
const WALNUT_D := Color("#3a2219")
const GOLD := Color("#cfa352")
const LEAF := Color("#3f6b4c")
const STONE := Color("#d8d0bf")
const GATE := Color("#26332f")

var _water_mat: StandardMaterial3D
var _blooms: Array = []  ## 花圃里的月季：冬天没有


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 1909
	look = p_look
	_base_mats()
	extra_mats.merge({
		"silk": [0, "#cddcd2", "#000000", Vector2.ONE, 0.9, 0.0, 0.0, 0.0, 0.0],
		"parquet": [10, "#8a5a3a", "#6b4229", Vector2(0.14, 1.0), 0.4, 0.5, 0.05, 0.14, 0.0],
		"stucco": [6, "#ead9b4", "#000000", Vector2.ONE, 0.9, 0.3, 0.2, 0.05, 0.0],
		"redtile": [11, "#a8543c", "#000000", Vector2(0.24, 0.3), 0.8, 1.2, 0.2, 0.12, 0.0],
		"flag": [2, "#c9bfab", "#a0957f", Vector2(0.8, 0.8), 0.8, 0.6, 0.1, 0.1, 0.0],
		"lawn": [6, "#7d9b5c", "#000000", Vector2.ONE, 0.95, 0.8, 0.0, 0.1, 0.0],
		"road": [3, "#5a5960", "#000000", Vector2.ONE, 0.92, 0.6, 0.0, 0.1, 0.0],
	})
	for x in [0.0, W - ROOM]:
		open_dry.append(_dry_lo.size())
		_dry(Vector3(x, -0.05, ZB - 0.6), Vector3(x + ROOM, CEIL + 0.05, ZF + 0.2))
	for role in ["qing", "mei"]:
		_home(role)
	_begin()
	_ground()
	_garden()
	part("garden")
	_begin()
	_road()
	part("road")
	_begin()
	_far()
	part("far", false)
	_water()
	_season()
	_lights()
	set_look(look)
	_props_in(["spring", "summer", "autumn"], _blooms)
	_props_in(["winter"], [["snow_bank", Vector3(30.6, 0, -1.7), 0.0, 0.9], ["snow_heap", Vector3(27.6, 0, -1.4), 0.0, 0.75]], [[34.0, 27.4, 0.6], [17.6, 25.4, 0.7]])
	set_season(season)


# ---------------------------------------------------------------- 屋里

## 墙上一块线脚框（护墙板）
func _panel(x0: float, x1: float, y0: float, y1: float, col: Color, t := 0.035) -> void:
	b(x0, x1, y0, y0 + t, ZB, ZB + 0.03, col)
	b(x0, x1, y1 - t, y1, ZB, ZB + 0.03, col)
	b(x0, x0 + t, y0, y1, ZB, ZB + 0.03, col)
	b(x1 - t, x1, y0, y1, ZB, ZB + 0.03, col)


## 落地拱窗：白框、窗棂、绒布窗帘束在两边，顶上一道帘头
func _window(cx: float, vel: Color) -> void:
	var w := 1.7
	prism(arch(cx, w, 0.12, 2.75), ZB, ZB + 0.012, Color("#a7d0dc"), Transform3D.IDENTITY, "flat")
	# 窗外的树影、天光
	for i in 5:
		ell(Vector3(cx - 0.6 + i * 0.3, 0.75 + 0.28 * (i % 3), ZB + 0.0), Vector3(0.32, 0.42, 0.018), LEAF.lightened(0.08 * (i % 3)), 10, 6, "flat")
	var rim := arch(cx, w + 0.2, 0.0, 2.75)
	var inner := arch(cx, w, 0.12, 2.75)
	for i in rim.size():
		var j := (i + 1) % rim.size()
		if i == 0:
			continue
		prism([rim[i], rim[j], inner[j], inner[i]], ZB, ZB + 0.09, CREAM, Transform3D.IDENTITY, "flat" if i > 1 and i < rim.size() - 1 else "c")
	b(cx - w / 2.0 - 0.1, cx + w / 2.0 + 0.1, 0.0, 0.12, ZB, ZB + 0.12, CREAM)
	b(cx - 0.03, cx + 0.03, 0.12, 3.58, ZB, ZB + 0.05, CREAM)
	for y in [0.95, 1.8, 2.72]:
		b(cx - w / 2.0, cx + w / 2.0, y, y + 0.04, ZB, ZB + 0.045, CREAM)
	for x in [cx - 0.43, cx + 0.43]:
		b(x - 0.015, x + 0.015, 0.12, 2.75, ZB, ZB + 0.04, CREAM)
	# 窗帘
	rod([Vector3(cx - 1.45, 3.92, ZB + 0.24), Vector3(cx + 1.45, 3.92, ZB + 0.24)], 0.035, GOLD, 8)
	for s in [-1.45, 1.45]:
		ell(Vector3(cx + s, 3.92, ZB + 0.24), Vector3.ONE * 0.075, GOLD, 10, 6)
	drape(cx - 1.42, cx - 0.42, 0.01, 3.9, ZB + 0.22, vel, 6, 0.42, -0.85, 0.05)
	drape(cx + 0.42, cx + 1.42, 0.01, 3.9, ZB + 0.22, vel, 6, 0.42, 0.85, 0.05)
	for s in [-1.0, 1.0]:
		b(cx + s * 1.2 - 0.2, cx + s * 1.2 + 0.2, 1.36, 1.44, ZB + 0.16, ZB + 0.3, GOLD)
	for i in 3:
		prism(arc(cx - 0.95 + i * 0.95, 3.92, 0.5, 0.46, 10, PI, TAU), ZB + 0.26, ZB + 0.31, vel.lightened(0.06))
		prism(arc(cx - 0.95 + i * 0.95, 3.92, 0.5, 0.5, 10, PI, TAU), ZB + 0.25, ZB + 0.255, GOLD, Transform3D.IDENTITY, "flat")


func _chair(x: float, z: float, back: bool, col: Color) -> void:
	var s := -1.0 if back else 1.0
	b(x - 0.24, x + 0.24, 0.44, 0.52, z - 0.22, z + 0.22, col)
	legs(x - 0.24, x + 0.24, z - 0.22, z + 0.22, 0.44, 0.022, WALNUT_D)
	var bz := z + s * 0.22
	prism(arch(x, 0.46, 0.5, 1.08, 0.12), bz - 0.03, bz + 0.03, WALNUT_D)
	prism(arch(x, 0.34, 0.58, 1.02, 0.08), bz - 0.036, bz + 0.036, col)


func _carpet(x0: float, x1: float, z0: float, z1: float, col: Color, col2: Color) -> void:
	b(x0, x1, 0.0, 0.012, z0, z1, col)
	for k in 3:
		var t := 0.09 + k * 0.1
		var c := [GOLD, col.darkened(0.25), col2][k] as Color
		bx("flat", x0 + t, x1 - t, 0.012, 0.0135 + k * 0.001, z0 + t * 0.8, z1 - t * 0.8, c)
	bx("flat", x0 + 0.36, x1 - 0.36, 0.012, 0.0165, z0 + 0.3, z1 - 0.3, col)
	var n := int((x1 - x0 - 0.9) / 0.62)
	for i in n:
		var cx := lerpf(x0 + 0.6, x1 - 0.6, (i + 0.5) / n)
		bc("flat", Vector3(cx, 0.017, (z0 + z1) / 2.0), Vector3(0.3, 0.003, 0.3), PI / 4.0, 0.0, GOLD if i % 2 == 0 else col2)
		bc("flat", Vector3(cx, 0.019, (z0 + z1) / 2.0), Vector3(0.16, 0.003, 0.16), PI / 4.0, 0.0, col.darkened(0.25))


## 水晶吊灯：一圈烛台、几串珠子
func _chandelier(x: float, y: float, z: float, s := 1.0) -> void:
	rod([Vector3(x, CEIL, z), Vector3(x, y + 0.5 * s, z)], 0.018, GOLD, 6)
	lathe(Vector3(x, y - 0.12 * s, z), [[0.0, 0.0], [0.07 * s, 0.06 * s], [0.04 * s, 0.16 * s], [0.12 * s, 0.3 * s], [0.03 * s, 0.44 * s], [0.06 * s, 0.6 * s], [0.0, 0.66 * s]], GOLD, 12)
	for i in 8:
		var a := TAU * i / 8.0 + 0.2
		var d := Vector3(cos(a), 0, sin(a) * 0.8)
		var tip := Vector3(x, y + 0.12 * s, z) + d * 0.62 * s
		rod([Vector3(x, y + 0.14 * s, z), Vector3(x, y - 0.02 * s, z) + d * 0.32 * s, tip - Vector3(0, 0.06 * s, 0), tip], 0.016, GOLD, 5)
		cyl("c", tip, 0.05 * s, 0.03 * s, 0.03, 8, GOLD)
		cyl("c", tip + Vector3(0, 0.03, 0), 0.017 * s, 0.017 * s, 0.12 * s, 6, CREAM)
		ell(tip + Vector3(0, 0.2 * s, 0), Vector3(0.028, 0.055, 0.028) * s, Color("#ffeab4"), 7, 5, "glow")
		for k in 3:
			ell(tip - Vector3(0, (0.09 + k * 0.075) * s, 0), Vector3(0.02, 0.034, 0.02) * s, Color("#e6f1f2"), 6, 4, "flat")
		var mid := Vector3(x, y + 0.3 * s, z).lerp(tip, 0.5) - Vector3(0, 0.02, 0)
		for k in 3:
			ell(Vector3(x, y + 0.42 * s, z).lerp(tip, (k + 1) / 4.0) - Vector3(0, 0.05 * s * (1.0 if k == 1 else 0.6), 0), Vector3.ONE * 0.018 * s, Color("#e6f1f2"), 6, 4, "flat")


func _home(role: String) -> void:
	var root := Node3D.new()
	root.name = "home_" + role
	add_child(root)
	if role == "mei":
		root.position.x = W
		root.scale.x = -1.0
	var vel := Color("#2f6f68") if role == "qing" else Color("#8f2f46")
	_begin()
	bx("silk", 0.0, ROOM, 0.0, CEIL, ZB - 0.2, ZB)
	bx(ns("stucco"), -0.3, 0.0, 0.0, CEIL + 0.3, ZB - 0.2, ZF)
	bx(ns("silk"), 0.0, 0.02, 0.0, CEIL, ZB, ZF)
	bx("parquet", 0.0, ROOM, -0.03, 0.0, ZB, ZF)
	bx("flag", 0.0, ROOM, -0.16, -0.03, ZB, ZF + 0.05)
	bx("stucco", 0.0, ROOM, -1.3, -0.16, ZB, ZF - 0.02)
	for i in 8:
		_vent(1.0 + i * 2.0)
	bx("c", -0.3, ROOM, CEIL, CEIL + 0.3, ZB - 0.2, ZF, CREAM)
	# 护墙板、腰线、踢脚、顶角线
	b(0.0, ROOM, 0.0, 0.16, ZB, ZB + 0.05, CREAM)
	b(0.0, ROOM, 0.98, 1.05, ZB, ZB + 0.055, CREAM)
	b(0.0, ROOM, 4.2, 4.28, ZB, ZB + 0.08, CREAM)
	b(0.0, ROOM, 4.28, CEIL, ZB, ZB + 0.04, CREAM)
	bx("flat", 0.0, ROOM, 0.16, 0.98, ZB, ZB + 0.01, CREAM.darkened(0.04))

	# --- 睡觉的地方：四柱床，帐子一层层挂下来
	_carpet(0.35, 3.75, -1.2, 0.35, Color("#3f5f78") if role == "qing" else Color("#7d4460"), Color("#d9cba8"))
	b(0.5, 3.1, 0.0, 0.3, -3.0, -1.0, WALNUT)
	b(0.56, 3.04, 0.3, 0.62, -2.95, -1.02, Color("#f3ede0"))
	b(0.54, 3.06, 0.24, 0.66, -1.04, -0.98, vel.lightened(0.18))
	b(1.3, 3.06, 0.62, 0.7, -2.95, -0.98, vel.lightened(0.18))
	b(1.3, 1.5, 0.63, 0.715, -2.95, -0.975, CREAM)
	for i in 6:
		f(1.62 + i * 0.25, 1.66 + i * 0.25, 0.26, 0.66, -0.98, GOLD)
	for i in 3:
		ell(Vector3(0.86, 0.76, -2.6 + i * 0.6), Vector3(0.28, 0.14, 0.28), [Color("#f7f2e8"), vel.lightened(0.4), Color("#f7f2e8")][i], 12, 7)
	prism(arc(1.8, 1.1, 1.3, 0.75, 14) + [Vector2(0.5, 0.0), Vector2(3.1, 0.0)], -3.12, -3.0, WALNUT)
	prism(arc(1.8, 1.05, 1.12, 0.6, 14) + [Vector2(0.68, 0.7), Vector2(2.92, 0.7)], -3.0, -2.95, vel)
	for x in [0.52, 3.08]:
		for z in [-2.98, -1.02]:
			lathe(Vector3(x, 0.0, z), [[0.06, 0.0], [0.06, 0.3], [0.045, 0.7], [0.065, 0.9], [0.035, 1.1], [0.035, 2.9], [0.06, 3.0], [0.0, 3.08]], WALNUT_D, 9)
	b(0.46, 3.14, 2.9, 2.98, -3.04, -0.96, WALNUT_D)
	drape(0.48, 1.0, 0.1, 2.9, -0.98, Color("#efe6d2"), 4, 0.5, -0.9, 0.04)
	drape(2.6, 3.12, 0.1, 2.9, -0.98, Color("#efe6d2"), 4, 0.5, 0.9, 0.04)
	for i in 6:
		prism(arc(0.7 + i * 0.44, 2.92, 0.22, 0.2, 8, PI, TAU), -0.96, -0.93, vel.lightened(0.1))
	# 床头柜、台灯、娃娃
	_nightstand(3.52, vel)

	# --- 书房那一角：顶天立地的书墙、滑梯子、大书桌、绿罩台灯、地球仪
	for k in 3:
		_bookcase(3.98 + k * 1.05, 1.0)
	b(3.9, 7.2, 3.9, 4.06, ZB, ZB + 0.5, WALNUT_D)
	rod([Vector3(3.95, 3.2, ZB + 0.55), Vector3(7.15, 3.2, ZB + 0.55)], 0.02, GOLD, 6)
	for x in [6.42, 6.82]:
		rod([Vector3(x, 0.0, ZB + 1.12), Vector3(x, 3.3, ZB + 0.56)], 0.028, WALNUT, 6)
	for i in 9:
		rod([Vector3(6.42, 0.3 + i * 0.34, ZB + 1.07 - i * 0.058), Vector3(6.82, 0.3 + i * 0.34, ZB + 1.07 - i * 0.058)], 0.018, WALNUT, 5)
	b(4.55, 6.15, 0.76, 0.82, -2.05, -1.15, WALNUT)
	bx("flat", 4.7, 6.0, 0.82, 0.824, -1.95, -1.25, Color("#2f5a4a"))
	for x in [4.6, 5.68]:
		b(x, x + 0.42, 0.06, 0.76, -2.0, -1.2, WALNUT)
		for k in 3:
			b(x + 0.03, x + 0.39, 0.1 + k * 0.215, 0.29 + k * 0.215, -1.2, -1.18, WALNUT.lightened(0.07))
			b(x + 0.17, x + 0.25, 0.185 + k * 0.215, 0.205 + k * 0.215, -1.18, -1.16, GOLD)
	b(5.02, 5.68, 0.62, 0.76, -1.22, -1.2, WALNUT)
	# 台灯、打开的书、钢笔、地球仪
	lathe(Vector3(5.86, 0.82, -1.7), [[0.09, 0.0], [0.09, 0.02], [0.018, 0.05], [0.018, 0.3]], GOLD, 10)
	prism(arc(5.86, 1.1, 0.2, 0.11, 10), -1.78, -1.6, Color("#3f8a68"))
	b(5.72, 6.0, 1.09, 1.105, -1.76, -1.62, Color("#fff0c8"))
	for s in [-1.0, 1.0]:
		r(Vector3(5.28 + s * 0.12, 0.84, -1.5), Vector3(0.24, 0.02, 0.32), 0.0, 0.0, s * 0.1, Color("#f7f1e2"))
	book_pile(Vector3(4.85, 0.82, -1.8), ["#7a2f36", "#2f4f6a", "#c8a24a", "#3f6b4c"], 0.28, 0.2)
	lathe(Vector3(4.28, 0.0, -1.55), [[0.2, 0.0], [0.18, 0.04], [0.03, 0.1], [0.03, 0.62]], WALNUT_D, 10)
	ell(Vector3(4.28, 0.88, -1.55), Vector3.ONE * 0.24, Color("#6fa3b8"), 16, 10)
	for p in [[-0.08, 0.06, "#d8c48a"], [0.09, -0.03, "#c9b06f"], [0.02, 0.14, "#d8c48a"], [-0.1, -0.1, "#c9b06f"]]:
		ell(Vector3(4.28 + float(p[0]), 0.88 + float(p[1]), -1.33), Vector3(0.075, 0.055, 0.03), Color(str(p[2])), 8, 5, "flat")
	prism(arc(4.28, 0.88, 0.28, 0.28, 14, -1.3, 1.9) + arc(4.28, 0.88, 0.255, 0.255, 14, 1.9, -1.3), -1.57, -1.53, GOLD)
	_armchair(5.35, -0.82, vel)
	# 小孩的书桌：同样的木头，矮一截，一盒彩笔
	b(6.62, 7.38, 0.56, 0.6, -1.7, -1.2, WALNUT.lightened(0.12))
	legs(6.64, 7.36, -1.68, -1.22, 0.56, 0.022, WALNUT)
	b(6.7, 6.95, 0.6, 0.612, -1.55, -1.3, Color("#f7f1e2"))
	for i in 6:
		b(7.06 + i * 0.04, 7.085 + i * 0.04, 0.6, 0.72, -1.5, -1.47, [Color("#c8433c"), Color("#e0a63e"), Color("#4f8f80"), Color("#3f6a9a"), Color("#8a5a8c"), Color("#d98a4a")][i])

	# --- 钢琴那一角：落地窗、三角钢琴、琴凳、一盆大叶子
	_window(8.55, vel)
	_piano(Vector3(8.75, 0.0, -1.75))
	prop("monstera", Vector3(7.5, 0.0, -2.75), 0.0, 1.5)

	# --- 吃饭的地方：长桌、高背椅、水晶灯、油画、壁炉
	_carpet(9.75, 13.0, -2.35, -0.35, Color("#7d2f36"), Color("#d9cba8"))
	for i in 3:
		_chair(10.35 + i * 0.8, -2.15, true, vel)
	b(9.9, 12.75, 0.74, 0.79, -1.95, -1.0, WALNUT)
	b(9.94, 12.71, 0.79, 0.8, -1.92, -1.03, Color("#f7f2e8"))
	b(9.94, 12.71, 0.5, 0.8, -1.03, -1.015, Color("#efe8da"))
	for i in 7:
		prism(arc(10.14 + i * 0.395, 0.52, 0.197, 0.09, 6, PI, TAU), -1.03, -1.012, Color("#efe8da"), Transform3D.IDENTITY, "flat")
	for x in [10.2, 12.45]:
		lathe(Vector3(x, 0.0, -1.48), [[0.22, 0.0], [0.2, 0.06], [0.07, 0.16], [0.1, 0.4], [0.07, 0.6], [0.16, 0.74]], WALNUT_D, 10)
	for i in 3:
		var px := 10.4 + i * 0.92
		cyl("c", Vector3(px, 0.8, -1.2), 0.13, 0.15, 0.015, 14, Color("#fbf8f0"))
		cyl("c", Vector3(px, 0.815, -1.2), 0.09, 0.1, 0.012, 12, [Color("#d98a4a"), Color("#8aa65a"), Color("#c8433c")][i])
		lathe(Vector3(px + 0.22, 0.8, -1.3), [[0.035, 0.0], [0.006, 0.02], [0.006, 0.1], [0.04, 0.13], [0.036, 0.22]], Color("#dcebee"), 8)
	# 烛台、果盘
	for x in [10.85, 11.85]:
		lathe(Vector3(x, 0.8, -1.55), [[0.07, 0.0], [0.02, 0.03], [0.02, 0.22], [0.04, 0.25]], GOLD, 8)
		cyl("c", Vector3(x, 1.05, -1.55), 0.017, 0.017, 0.2, 6, CREAM)
		ell(Vector3(x, 1.29, -1.55), Vector3(0.018, 0.04, 0.018), Color("#ffdf9a"), 6, 4, "glow")
	lathe(Vector3(11.35, 0.8, -1.5), [[0.09, 0.0], [0.02, 0.04], [0.03, 0.1], [0.2, 0.18]], GOLD, 12)
	for i in 6:
		var a := TAU * i / 6.0
		ell(Vector3(11.35 + cos(a) * 0.1, 1.03 + (0.06 if i % 3 == 0 else 0.0), -1.5 + sin(a) * 0.08), Vector3.ONE * 0.06, [Color("#c8433c"), Color("#e0a63e"), Color("#8aa65a")][i % 3], 8, 6)
	_fireplace(11.35, vel)
	_chandelier(11.35, 3.0, -1.5, 1.1)

	# --- 楼梯：铺红毯的，往右上去；底下是洗脸台
	_stairs()
	_washstand(14.92, vel)
	# 通花园的门洞：大理石柱子、过梁
	for z in [-1.55, 0.72]:
		lathe(Vector3(ROOM + 0.12, 0.0, z), [[0.24, 0.0], [0.24, 0.1], [0.17, 0.18], [0.15, 1.6], [0.14, 3.0], [0.2, 3.1], [0.24, 3.16], [0.24, 3.26]], Color("#e9e4d8"), 16)
	bx("stucco", ROOM, ROOM + 0.25, 0.0, CEIL, ZB - 0.2, -1.75)
	bx("stucco", ROOM, ROOM + 0.25, 3.26, CEIL + 0.3, -1.75, ZF)
	part_in(root, "room")

	# 有这样东西才摆
	_begin()
	prop("tv_old", Vector3(13.28, 0.0, -2.75), -0.1, 1.15)
	item("tv", role, root)
	_begin()
	b(3.36, 3.7, 0.62, 0.86, -2.62, -2.42, WALNUT)
	f(3.4, 3.52, 0.66, 0.82, -2.415, Color("#d8c79a"))
	item("radio", role, root)
	_begin()
	b(5.05, 5.5, 0.84, 1.2, -1.95, -1.6, Color("#d8d3c6"))
	f(5.09, 5.46, 0.89, 1.16, -1.595, Color("#2a3138"))
	item("pc", role, root)


func _vent(x: float) -> void:
	b(x - 0.35, x + 0.35, -0.85, -0.5, ZF - 0.02, ZF, Color("#2a2620"))
	for i in 5:
		b(x - 0.3 + i * 0.14, x - 0.26 + i * 0.14, -0.85, -0.5, ZF, ZF + 0.02, GATE)


func _nightstand(x: float, vel: Color) -> void:
	b(x - 0.26, x + 0.26, 0.12, 0.62, -2.85, -2.35, WALNUT)
	legs(x - 0.26, x + 0.26, -2.85, -2.35, 0.14, 0.02, WALNUT_D)
	for k in 2:
		b(x - 0.22, x + 0.22, 0.16 + k * 0.23, 0.36 + k * 0.23, -2.35, -2.33, WALNUT.lightened(0.07))
		ell(Vector3(x, 0.26 + k * 0.23, -2.32), Vector3.ONE * 0.022, GOLD, 6, 4)
	lathe(Vector3(x + 0.05, 0.62, -2.6), [[0.08, 0.0], [0.03, 0.04], [0.07, 0.14], [0.05, 0.24], [0.015, 0.28], [0.015, 0.34]], Color("#7fa0b0"), 10)
	lathe(Vector3(x + 0.05, 0.92, -2.6), [[0.2, 0.0], [0.12, 0.26]], Color("#f6e7c4"), 14)


## 一格书墙：深木框、七层，书脊五颜六色，间或摆个瓷瓶
func _bookcase(x: float, w: float) -> void:
	b(x, x + w, 0.0, 3.9, ZB, ZB + 0.06, WALNUT_D)
	for s in [x, x + w]:
		b(s - 0.035, s + 0.035, 0.0, 3.9, ZB, ZB + 0.45, WALNUT)
	b(x, x + w, 0.0, 0.62, ZB, ZB + 0.45, WALNUT)
	b(x + 0.08, x + w / 2.0 - 0.02, 0.08, 0.56, ZB + 0.45, ZB + 0.47, WALNUT.lightened(0.06))
	b(x + w / 2.0 + 0.02, x + w - 0.08, 0.08, 0.56, ZB + 0.45, ZB + 0.47, WALNUT.lightened(0.06))
	var cols := ["#7a2f36", "#2f4f6a", "#c8a24a", "#3f6b4c", "#8a6a4a", "#d8cbb0", "#5a4668", "#a8583c"]
	for k in 7:
		var y := 0.66 + k * 0.46
		b(x, x + w, y - 0.03, y, ZB, ZB + 0.44, WALNUT)
		if (k + int(x)) % 4 == 2:
			book_row(x + 0.06, x + w * 0.52, y, ZB + 0.14, 0.36, cols, 0.22)
			lathe(Vector3(x + w * 0.76, y, ZB + 0.26), [[0.05, 0.0], [0.09, 0.1], [0.07, 0.2], [0.035, 0.26], [0.05, 0.3]], [Color("#6f9ab0"), Color("#d8cbb0"), Color("#a8453c")][k % 3], 10)
		else:
			book_row(x + 0.06, x + w - 0.06, y, ZB + 0.14, 0.37, cols, 0.22)


func _armchair(x: float, z: float, col: Color) -> void:
	b(x - 0.36, x + 0.36, 0.14, 0.44, z - 0.3, z + 0.28, col)
	ell(Vector3(x, 0.46, z), Vector3(0.3, 0.07, 0.26), col.lightened(0.08), 12, 6)
	for s in [-1.0, 1.0]:
		b(x + s * 0.36 - 0.07, x + s * 0.36 + 0.07, 0.14, 0.62, z - 0.3, z + 0.3, col.darkened(0.08))
		rod([Vector3(x + s * 0.36, 0.63, z - 0.3), Vector3(x + s * 0.36, 0.63, z + 0.31)], 0.08, col.darkened(0.08), 8)
	legs(x - 0.4, x + 0.4, z - 0.28, z + 0.28, 0.14, 0.03, WALNUT_D)


## 三角钢琴：琴键朝左，琴盖支起来
func _piano(at: Vector3) -> void:
	var blk := Color("#1d1b20")
	var plan := [Vector2(-0.85, -0.72), Vector2(-0.85, 0.72), Vector2(0.15, 0.72), Vector2(0.55, 0.55), Vector2(0.8, 0.2), Vector2(1.15, -0.05), Vector2(1.3, -0.35), Vector2(1.2, -0.62), Vector2(0.95, -0.72)]
	# 平面图形放倒：XY → XZ
	var flat_xf := Transform3D(Basis(Vector3.RIGHT, PI / 2.0), at + Vector3(0, 0.98, 0))
	prism(plan, 0.0, 0.3, blk, flat_xf)
	prism(plan, -0.012, 0.0, Color("#c79a48"), Transform3D(Basis(Vector3.RIGHT, PI / 2.0).scaled(Vector3(0.95, 1.0, 0.95)), at + Vector3(0, 0.985, 0)), "flat")
	# 琴盖：沿后沿翻起来
	var lid := Transform3D(Basis(Vector3.RIGHT, PI / 2.0 - 0.72), at + Vector3(0, 0.99, -0.72)) * Transform3D(Basis(), Vector3(0, 0.72, 0))
	prism(plan, -0.03, 0.0, blk.lightened(0.05), lid)
	rod([at + Vector3(0.5, 0.98, 0.45), at + Vector3(0.45, 1.62, 0.12)], 0.014, GOLD, 5)
	# 键盘
	b(at.x - 1.12, at.x - 0.84, 0.68, 0.78, at.z - 0.7, at.z + 0.7, blk)
	b(at.x - 1.1, at.x - 0.86, 0.78, 0.795, at.z - 0.64, at.z + 0.64, Color("#f7f3e8"))
	for i in 14:
		b(at.x - 1.0, at.x - 0.86, 0.795, 0.81, at.z - 0.6 + i * 0.09, at.z - 0.56 + i * 0.09, blk)
	b(at.x - 0.72, at.x - 0.68, 0.98, 1.24, at.z - 0.35, at.z + 0.35, blk)
	b(at.x - 0.76, at.x - 0.73, 1.0, 1.22, at.z - 0.24, at.z + 0.24, Color("#f7f1e2"))
	for p in [[-0.7, 0.55], [-0.7, -0.55], [1.0, -0.4]]:
		lathe(at + Vector3(p[0], 0.0, p[1]), [[0.03, 0.0], [0.05, 0.06], [0.045, 0.3], [0.075, 0.6], [0.08, 0.7]], blk, 8)
	# 琴凳
	b(at.x - 1.75, at.x - 1.3, 0.42, 0.52, at.z - 0.36, at.z + 0.36, Color("#7d2f36"))
	legs(at.x - 1.75, at.x - 1.3, at.z - 0.36, at.z + 0.36, 0.42, 0.028, blk)
	lathe(at + Vector3(0.62, 0.98, -0.3), [[0.05, 0.0], [0.1, 0.1], [0.05, 0.22], [0.07, 0.26]], Color("#e9e4d8"), 10)


## 大理石壁炉，上头一幅油画，两边壁灯
func _fireplace(x: float, _vel: Color) -> void:
	var m := Color("#eee9de")
	b(x - 0.95, x + 0.95, 0.0, 1.2, ZB, ZB + 0.22, m)
	b(x - 1.08, x + 1.08, 1.2, 1.3, ZB, ZB + 0.36, m)
	b(x - 1.02, x + 1.02, 1.12, 1.2, ZB, ZB + 0.3, m.darkened(0.06))
	prism(arch(x, 1.05, 0.0, 0.62, 0.24), ZB + 0.22, ZB + 0.235, Color("#1c1719"))
	for s in [-1.0, 1.0]:
		b(x + s * 0.78 - 0.11, x + s * 0.78 + 0.11, 0.0, 1.12, ZB + 0.22, ZB + 0.3, m)
		for k in 3:
			f(x + s * 0.78 - 0.07 + k * 0.055, x + s * 0.78 - 0.045 + k * 0.055, 0.12, 1.0, ZB + 0.3, m.darkened(0.16))
	for i in 3:
		rod([Vector3(x - 0.3 + i * 0.05, 0.1 + i * 0.05, ZB + 0.28), Vector3(x + 0.3 - i * 0.05, 0.12 + i * 0.04, ZB + 0.28)], 0.045, Color("#4a2f22"), 6)
	for i in 5:
		prism([Vector2(x - 0.26 + i * 0.11, 0.2), Vector2(x - 0.12 + i * 0.11, 0.2), Vector2(x - 0.2 + i * 0.12, 0.42 + 0.1 * (i % 2))], ZB + 0.26, ZB + 0.27, Color("#ff9a3e") if i % 2 == 0 else Color("#ffcf6a"), Transform3D.IDENTITY, "glow")
	picture(x, 2.42, 1.7, 1.3, ZB + 0.01, GOLD, ["#d9c79a", "#b9b48a", "#7f9a82", "#4f6f66"])
	ell(Vector3(x + 0.35, 2.62, ZB + 0.05), Vector3(0.12, 0.12, 0.012), Color("#f3e3b4"), 10, 6, "flat")
	# 座钟、瓷瓶
	prism(arch(x, 0.3, 1.3, 1.5, 0.12), ZB + 0.08, ZB + 0.24, WALNUT_D)
	prism(arc(x, 1.5, 0.095, 0.095, 14, 0.0, TAU - 0.45), ZB + 0.24, ZB + 0.25, Color("#f7f1e2"), Transform3D.IDENTITY, "flat")
	for s in [-0.72, 0.72]:
		lathe(Vector3(x + s, 1.3, ZB + 0.18), [[0.05, 0.0], [0.1, 0.12], [0.05, 0.26], [0.07, 0.3]], Color("#6f9ab0"), 10)
		b(x + s * 1.75 - 0.03, x + s * 1.75 + 0.03, 2.2, 2.5, ZB, ZB + 0.05, GOLD)
		rod([Vector3(x + s * 1.75, 2.28, ZB + 0.04), Vector3(x + s * 1.75, 2.24, ZB + 0.16), Vector3(x + s * 1.75, 2.36, ZB + 0.18)], 0.014, GOLD, 5)
		lathe(Vector3(x + s * 1.75, 2.38, ZB + 0.18), [[0.05, 0.0], [0.085, 0.16]], Color("#ffe9ba"), 10, "glow")


func _stairs() -> void:
	var n := 15
	var red := Color("#9a2f36")
	for i in n:
		var x := 13.0 + i * 0.2
		var y := 0.2 * (i + 1)
		if x + 0.2 > ROOM:
			break
		b(x, ROOM, y - 0.2, y, ZB, ZB + 0.95, CREAM)
		b(x - 0.02, x + 0.2, y - 0.012, y + 0.012, ZB, ZB + 0.97, WALNUT)
		b(x - 0.01, x + 0.2, y + 0.012, y + 0.024, ZB + 0.2, ZB + 0.78, red)
		b(x - 0.012, x, y - 0.19, y + 0.012, ZB + 0.2, ZB + 0.78, red.darkened(0.12))
		lathe(Vector3(x + 0.1, y, ZB + 0.9), [[0.02, 0.0], [0.032, 0.2], [0.018, 0.45], [0.024, 0.82]], CREAM, 6)
	rod([Vector3(12.95, 1.06, ZB + 0.9), Vector3(13.1, 1.06, ZB + 0.9), Vector3(ROOM, 1.06 + (ROOM - 13.1), ZB + 0.9)], 0.045, WALNUT_D, 8)
	lathe(Vector3(12.93, 0.0, ZB + 0.9), [[0.08, 0.0], [0.08, 0.2], [0.05, 0.3], [0.065, 0.7], [0.05, 0.95], [0.09, 1.02], [0.09, 1.1], [0.0, 1.22]], WALNUT_D, 10)
	picture(14.1, 3.05, 0.62, 0.8, ZB + 0.01, GOLD, ["#5a4a3e", "#c9a98a", "#2f3a44"])
	picture(13.3, 2.6, 0.5, 0.62, ZB + 0.01, GOLD, ["#8fa6a0", "#c9b88a"])


func _washstand(x: float, vel: Color) -> void:
	var m := Color("#eee9de")
	b(x - 0.52, x + 0.52, 0.78, 0.86, -2.2, -1.65, m)
	for s in [-1.0, 1.0]:
		lathe(Vector3(x + s * 0.44, 0.0, -1.74), [[0.05, 0.0], [0.03, 0.08], [0.028, 0.6], [0.05, 0.78]], GOLD, 8)
		b(x + s * 0.44 - 0.03, x + s * 0.44 + 0.03, 0.0, 0.78, -2.18, -2.12, GOLD)
	bowl(Vector3(x, 0.84, -1.9), 0.22, 0.1, Color("#fbf8f0"), Color("#a9d0d8"))
	rod([Vector3(x, 0.86, -2.14), Vector3(x, 1.08, -2.14), Vector3(x, 1.1, -2.02), Vector3(x, 1.02, -1.98)], 0.018, GOLD, 6)
	prism(arc(x, 1.75, 0.4, 0.52, 18, 0.0, TAU - 0.34), -2.22, -2.18, GOLD)
	prism(arc(x, 1.75, 0.34, 0.46, 18, 0.0, TAU - 0.34), -2.18, -2.17, Color("#c4d8da"), Transform3D.IDENTITY, "flat")
	r(Vector3(x - 0.05, 1.8, -2.165), Vector3(0.06, 0.6, 0.004), 0.0, 0.0, -0.5, Color("#e9f3f2"), "flat")
	b(x + 0.26, x + 0.48, 0.42, 0.72, -1.66, -1.63, vel.lightened(0.45))
	rod([Vector3(x - 0.44, 0.7, -1.64), Vector3(x + 0.5, 0.7, -1.64)], 0.012, GOLD, 5)
	for i in 3:
		lathe(Vector3(x - 0.42 + i * 0.1, 0.86, -2.05), [[0.03, 0.0], [0.035, 0.1], [0.012, 0.13], [0.016, 0.16]], [Color("#d98a9a"), Color("#8fb8c4"), Color("#e0c27a")][i], 8)


# ---------------------------------------------------------------- 花园

func _ground() -> void:
	bx("lawn", ROOM, 26.6, -0.06, -0.01, -9.0, -1.0)
	bx("flag", ROOM, 26.6, -0.06, 0.0, -1.0, ZF)
	bx("stucco", ROOM, 26.6, -1.3, -0.06, -2.0, ZF - 0.02)
	# 通喷水池、通铁门的石板小径
	bx("flag", 21.0, 22.2, -0.05, 0.0, -2.0, -1.0)
	bx("pavers", 26.6, W - ROOM, -0.06, 0.0, -1.9, ZF)
	bx("curb", 26.6, W - ROOM, -0.2, 0.02, -2.15, -1.9)
	bx("road", 26.6, W - ROOM, -0.3, -0.12, -7.0, -2.15)
	bx("curb", 26.6, W - ROOM, -0.2, 0.0, -7.2, -7.0)
	bx("brick_grey", 26.6, W - ROOM, -1.3, -0.06, -2.0, ZF - 0.02)


func _garden() -> void:
	# 喷水池：两层石盘，水柱
	var fx := 21.6
	lathe(Vector3(fx, 0.0, -3.0), [[1.5, 0.0], [1.5, 0.34], [1.58, 0.36], [1.58, 0.44], [1.36, 0.44], [1.36, 0.3]], STONE, 24)
	lathe(Vector3(fx, 0.0, -3.0), [[0.34, 0.2], [0.2, 0.4], [0.16, 0.95], [0.3, 1.05], [0.78, 1.22], [0.82, 1.28], [0.7, 1.26], [0.12, 1.2], [0.1, 1.7], [0.2, 1.78], [0.4, 1.88], [0.36, 1.9], [0.0, 1.86]], STONE, 20)
	ell(Vector3(fx, 2.02, -3.0), Vector3(0.12, 0.16, 0.12), STONE, 10, 7)
	# 花圃：修成球的黄杨、月季
	for x in [17.0, 18.6, 24.2, 25.6]:
		_hedge(Vector3(x, 0.42, -2.35), 1.5, 0.5)
	for i in 11:
		var x := 16.7 + i * 0.86
		if x > 20.2 and x < 23.0:
			continue
		_blooms.append([["bloom_pink", "bloom_white", "bloom_pink", "bloom_violet"][i % 4], Vector3(x, 0.0, -1.35 - 0.12 * (i % 2)), 0.3 * i])
	for x in [16.62, 26.0]:
		lathe(Vector3(x, 0.0, -1.55), [[0.26, 0.0], [0.26, 0.1], [0.14, 0.18], [0.12, 0.5], [0.3, 0.72], [0.36, 0.98], [0.4, 1.0], [0.3, 0.98]], STONE, 14)
		_blooms.append(["bloom_pink", Vector3(x, 0.95, -1.55), 0.0, 1.15])
	# 白铁的花园椅、小圆桌、阳伞
	for s in [-0.72, 0.72]:
		var cx: float = 19.0 + s
		cyl("c", Vector3(cx, 0.42, -1.75), 0.2, 0.2, 0.03, 12, CREAM)
		for i in 4:
			var a := TAU * i / 4.0 + 0.4
			rod([Vector3(cx + cos(a) * 0.15, 0.42, -1.75 + sin(a) * 0.15), Vector3(cx + cos(a) * 0.22, 0.0, -1.75 + sin(a) * 0.22)], 0.014, CREAM, 5)
		rod([Vector3(cx - 0.18, 0.43, -1.92), Vector3(cx - 0.16, 0.85, -1.96), Vector3(cx, 0.96, -1.97), Vector3(cx + 0.16, 0.85, -1.96), Vector3(cx + 0.18, 0.43, -1.92)], 0.016, CREAM, 5)
		for k in 2:
			rod([Vector3(cx - 0.06 + k * 0.12, 0.43, -1.93), Vector3(cx - 0.06 + k * 0.12, 0.9, -1.965)], 0.01, CREAM, 4)
	cyl("c", Vector3(19.0, 0.7, -1.8), 0.4, 0.4, 0.03, 16, CREAM)
	pole(Vector3(19.0, 0.0, -1.8), 0.03, 2.5, WOOD_L)
	for i in 10:
		var a0 := TAU * i / 10.0
		var a1 := TAU * (i + 1) / 10.0
		var top := Vector3(19.0, 2.6, -1.8)
		var p0 := Vector3(19.0 + cos(a0) * 1.2, 2.12, -1.8 + sin(a0) * 1.0)
		var p1 := Vector3(19.0 + cos(a1) * 1.2, 2.12, -1.8 + sin(a1) * 1.0)
		var st := _tool("c")
		var n := (p0 - top).cross(p1 - top).normalized()
		if n.y < 0.0:
			n = -n
		for tri in [[top, p0, p1], [top, p1, p0]]:
			for v in tri:
				st.set_color(CREAM if i % 2 == 0 else Color("#4f8f80"))
				st.set_normal(n)
				st.set_uv(Vector2.ZERO)
				st.add_vertex(v)
	lathe(Vector3(18.92, 0.73, -1.75), [[0.04, 0.0], [0.07, 0.05], [0.05, 0.1], [0.02, 0.12]], Color("#fbf8f0"), 9)
	cyl("c", Vector3(19.16, 0.73, -1.7), 0.03, 0.035, 0.05, 8, Color("#fbf8f0"))
	# 正房：花园后头那栋洋楼。黄灰泥、白石边、红瓦、二楼一道阳台，楼下的窗亮着
	var z := -6.2
	bx("stucco", 16.4, 26.2, 0.0, 6.4, z - 6.0, z)
	for x in [16.4, 26.2]:
		for k in 11:
			b(x - 0.2, x + 0.2, k * 0.58 + 0.04, k * 0.58 + 0.5, z - 0.1, z + 0.1, STONE)
	b(16.2, 26.4, 3.15, 3.35, z, z + 0.16, STONE)
	b(16.1, 26.5, 6.3, 6.55, z, z + 0.3, STONE)
	bc("redtile", Vector3(21.3, 7.5, z - 1.4), Vector3(11.0, 0.15, 3.8), 0.0, 0.62)
	for i in 5:
		var wx := 17.5 + i * 1.9
		if i == 2:
			continue
		prism(arch(wx, 1.12, 0.75, 2.2), z, z + 0.05, STONE)
		prism(arch(wx, 0.92, 0.85, 2.2), z + 0.05, z + 0.06, Color("#ffd992"), Transform3D.IDENTITY, "glow")
		b(wx - 0.02, wx + 0.02, 0.85, 2.64, z + 0.06, z + 0.08, STONE)
		b(wx - 0.46, wx + 0.46, 1.6, 1.64, z + 0.06, z + 0.08, STONE)
		bx("glass_far", wx - 0.42, wx + 0.42, 4.0, 5.5, z, z + 0.03, Color(0.2 + 0.15 * i, 0.4, 0.5))
		b(wx - 0.5, wx + 0.5, 3.9, 4.0, z, z + 0.12, STONE)
		b(wx - 0.52, wx + 0.52, 5.5, 5.62, z, z + 0.1, STONE)
	# 正门：四根柱子托着阳台
	prism(arch(21.3, 1.3, 0.0, 2.3), z, z + 0.05, WALNUT)
	b(21.28, 21.32, 0.0, 2.9, z + 0.05, z + 0.07, WALNUT_D)
	for x in [19.75, 20.45, 22.15, 22.85]:
		lathe(Vector3(x, 0.0, z + 1.3), [[0.2, 0.0], [0.2, 0.14], [0.14, 0.2], [0.12, 2.8], [0.2, 2.94], [0.2, 3.1]], STONE, 12)
	b(19.4, 23.2, 3.1, 3.34, z, z + 1.6, STONE)
	for i in 15:
		lathe(Vector3(19.52 + i * 0.255, 3.34, z + 1.48), [[0.03, 0.0], [0.06, 0.18], [0.025, 0.4], [0.05, 0.5]], STONE, 7)
	b(19.4, 23.2, 3.84, 3.93, z + 1.38, z + 1.6, STONE)
	bx("flag", 19.6, 23.0, 0.0, 0.1, z, z + 1.7)
	_tree(Vector3(17.1, 0.0, -4.9), 1.3, "huai")
	_tree(Vector3(25.6, 0.0, -5.2), 1.55, "huai")
	# 铁门：石头门垛、铸铁花、门铃、两盏门灯
	for x in [23.55, 26.45]:
		b(x - 0.24, x + 0.24, 0.0, 2.5, -1.95, -1.5, STONE)
		b(x - 0.32, x + 0.32, 2.5, 2.62, -2.03, -1.42, STONE)
		ell(Vector3(x, 2.84, -1.72), Vector3(0.18, 0.2, 0.18), Color("#ffe6b0"), 12, 8, "glow")
		cyl("c", Vector3(x, 2.62, -1.72), 0.12, 0.09, 0.06, 10, GATE)


func _iron(x0: float, x1: float, z: float, h: float, bow := 0.0) -> void:
	var n := int((x1 - x0) / 0.17)
	for i in n + 1:
		var x := lerpf(x0, x1, float(i) / n)
		var hh := h + bow * sin(PI * float(i) / n)
		rod([Vector3(x, 0.08, z), Vector3(x, hh, z)], 0.014, GATE, 5)
		prism([Vector2(x - 0.03, hh), Vector2(x, hh + 0.13), Vector2(x + 0.03, hh)], z - 0.012, z + 0.012, GOLD, Transform3D.IDENTITY, "flat")
	for y in [0.16, 0.5, h - 0.22]:
		b(x0, x1, y, y + 0.035, z - 0.016, z + 0.016, GATE)


func _road() -> void:
	# 铁门在门垛中间，敞开半扇；门铃是一只铜按钮，边上有门牌
	_iron(23.8, 25.0, -1.72, 2.0, 0.3)
	_iron(25.05, 26.2, -1.72, 2.0, 0.3)
	for x in [24.4, 25.6]:
		prism(arc(x, 1.05, 0.13, 0.13, 14, 0.0, TAU - 0.4), -1.715, -1.7, GATE, Transform3D.IDENTITY, "flat")
		prism(arc(x, 1.05, 0.08, 0.08, 12, 0.0, TAU - 0.5), -1.7, -1.692, GOLD, Transform3D.IDENTITY, "flat")
	b(26.36, 26.54, 1.24, 1.48, -1.5, -1.46, GOLD)
	ell(Vector3(26.45, 1.4, -1.45), Vector3(0.03, 0.03, 0.02), Color("#f7f1e2"), 8, 5)
	b(26.3, 26.6, 1.66, 1.84, -1.5, -1.47, Color("#2f4f8a"))
	_label("七号", Vector3(26.45, 1.75, -1.45), 0.0032, Color("#f7f1e2"))
	b(23.42, 23.68, 1.1, 1.36, -1.5, -1.42, Color("#5d8f7e"))
	# 沿马路一道矮墙加铁栏杆，墙后头是别家的花园和洋楼
	bx("stucco", 26.7, 35.0, -0.1, 0.72, -8.0, -7.6)
	b(26.7, 35.0, 0.72, 0.8, -8.05, -7.55, STONE)
	for i in 40:
		rod([Vector3(26.8 + i * 0.21, 0.8, -7.8), Vector3(26.8 + i * 0.21, 1.75, -7.8)], 0.016, GATE, 4)
	b(26.7, 35.0, 1.55, 1.6, -7.82, -7.78, GATE)
	# 梧桐：树皮一块白一块绿，枝子伸过马路
	for x in [27.3, 32.55]:
		_plane_tree(Vector3(x, 0.0, -1.62), 1.25)
	for x in [29.6, 34.0]:
		_plane_tree(Vector3(x, -0.1, -7.35), 1.35)
	sedan(Vector3(30.0, -0.12, -3.2), Color("#26262e"), -1.0)
	globe_lamp(Vector3(29.55, 0.0, -1.7), 3.2)
	# 绿铁邮筒、长椅
	lathe(Vector3(34.55, 0.0, -1.55), [[0.22, 0.0], [0.22, 0.1], [0.19, 0.14], [0.19, 1.05], [0.24, 1.1], [0.2, 1.2], [0.0, 1.28]], Color("#3f7a5c"), 14)
	b(34.43, 34.67, 0.88, 0.92, -1.37, -1.34, Color("#1c2a24"))
	b(34.45, 34.65, 0.55, 0.74, -1.365, -1.345, CREAM)
	for i in 4:
		b(33.15, 34.15, 0.42, 0.45, -1.72 + i * 0.09, -1.66 + i * 0.09, WOOD_L)
		b(33.15, 34.15, 0.55 + i * 0.1, 0.62 + i * 0.1, -1.8, -1.77, WOOD_L)
	for x in [33.23, 34.07]:
		b(x - 0.02, x + 0.02, 0.0, 0.42, -1.75, -1.4, GATE)
		b(x - 0.02, x + 0.02, 0.42, 0.98, -1.79, -1.75, GATE)


func _plane_tree(at: Vector3, s: float) -> void:
	_tree(at, s, "huai")
	# 斑驳的皮：一块块比树身浅一点，高低错开
	for i in 7:
		var y := 0.3 + i * 0.36 * s + 0.1 * sin(i * 3.7)
		ell(at + Vector3(0.07 * sin(i * 2.1), y, 0.115 * s), Vector3(0.05 + 0.03 * (i % 3), 0.1 + 0.07 * (i % 2), 0.05), Color("#857a62") if i % 2 == 0 else Color("#6c6a54"), 7, 5, "flat")
	lathe(at, [[0.5, 0.0], [0.5, 0.05], [0.42, 0.06]], Color("#7d7466"), 14)


## 远处：一栋接一栋的洋楼，尖顶、老虎窗、教堂的绿穹顶
func _far() -> void:
	bx("lawn", -10.0, W + 10.0, -0.5, -0.32, -60.0, -8.0)
	var cols := ["#e3c9a0", "#d9b8a4", "#cdd0bf", "#e6d8b8", "#c9b6a0"]
	for i in 8:
		var x := 6.0 + i * 5.6
		var z := -15.0 - 3.0 * (i % 2)
		var h := 5.6 + 0.9 * (i % 3)
		bx("c", x, x + 4.6, 0.0, h, z - 5.0, z, Color(str(cols[i % 5])))
		prism([Vector2(x - 0.3, h), Vector2(x + 4.9, h), Vector2(x + 2.3, h + 2.5)], z - 5.0, z + 0.2, Color("#9c4f3c") if i % 2 == 0 else Color("#5f6b74"))
		for j in 3:
			for k in 2:
				bx("glass_far", x + 0.6 + j * 1.3, x + 1.3 + j * 1.3, 1.2 + k * 2.4, 2.7 + k * 2.4, z, z + 0.03, Color(_rng.randf(), _rng.randf(), _rng.randf()))
				bx("c", x + 0.5 + j * 1.3, x + 1.4 + j * 1.3, 1.05 + k * 2.4, 1.2 + k * 2.4, z, z + 0.1, CREAM)
		bx("c", x + 3.4, x + 3.9, h + 0.6, h + 2.6, z - 2.0, z - 1.4, Color("#9c4f3c"))
	bx("c", 28.0, 33.0, 0.0, 9.0, -36.0, -30.0, Color("#d8c39a"))
	lathe(Vector3(30.5, 9.0, -33.0), [[2.7, 0.0], [2.75, 0.6], [2.5, 1.8], [1.7, 3.0], [0.5, 3.7], [0.3, 4.4], [0.0, 5.4]], Color("#5f8a78"), 18)
	for i in 14:
		_hedge(Vector3(26.0 + i * 0.75 - 9.0, 0.6, -8.6 - 0.3 * (i % 2)), 1.2, 0.9)


func _water() -> void:
	_water_mat = StandardMaterial3D.new()
	_water_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_water_mat.albedo_color = Color("#7fbfd0")
	for p in [[1.37, 0.36], [0.72, 1.255]]:
		var mi := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = p[0]
		cm.bottom_radius = p[0]
		cm.height = 0.01
		mi.mesh = cm
		mi.material_override = _water_mat
		mi.position = Vector3(21.6, p[1], -3.0)
		add_child(mi)
	var first := get_child_count()
	puff(Vector3(21.6, 2.1, -3.0), 5, 0.45, 0.07, Color("#dff1f4"), 0.85, 1.1)
	for i in range(first, get_child_count()):
		_season_nodes.append([get_child(i), ["spring", "summer", "autumn"]])
	var jet := StandardMaterial3D.new()
	jet.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	jet.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	jet.albedo_color = Color(0.88, 0.96, 0.97, 0.8)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in 10:
		var a := TAU * i / 10.0
		var d := Vector3(cos(a), 0, sin(a))
		var pts := PackedVector3Array()
		for k in 7:
			var t := k / 6.0
			pts.append(d * (0.3 + 0.78 * t) + Vector3(0, 1.9 - 1.5 * t * t + 0.25 * t, 0))
		Kit.tube_into(st, pts, 0.012, 4)
	var mj := MeshInstance3D.new()
	mj.mesh = st.commit()
	mj.material_override = jet
	mj.position = Vector3(21.6, 0, -3.0)
	add_child(mj)
	_season_nodes.append([mj, ["spring", "summer", "autumn"]])
	# 冬天停了水，池子冻实，上头那只盘子沿上挂一圈冰溜子
	_begin()
	for i in 16:
		var a := TAU * i / 16.0
		var drop := 0.2 + 0.09 * (i * 7 % 4)
		cyl("flat", Vector3(21.6 + cos(a) * 0.76, 1.24 - drop, -3.0 + sin(a) * 0.76), 0.005, 0.032, drop, 5, Color("#dcebf0"))
	_season_nodes.append([part("fountain_ice", false), ["winter"]])


func set_season(season: String) -> void:
	super.set_season(season)
	if _water_mat != null:
		_water_mat.albedo_color = Color("#c9dde4") if season == "winter" else Color("#7fbfd0")


func _season() -> void:
	# 秋天一地梧桐叶；冬天铁门上挂花环
	_begin()
	for i in 90:
		var x := lerpf(26.8, 34.8, _rng.randf())
		var z := lerpf(-1.8, 0.8, _rng.randf())
		bc("flat", Vector3(x, 0.008, z), Vector3(0.13, 0.008, 0.1), _rng.randf() * TAU, 0.0, [Color("#d6963f"), Color("#b8683a"), Color("#c9a94a")][i % 3])
	_season_nodes.append([part("leaves", false), ["autumn"]])
	_begin()
	for x in [24.4, 25.6]:
		for i in 12:
			var a := TAU * i / 12.0
			ell(Vector3(x + cos(a) * 0.24, 1.5 + sin(a) * 0.24, -1.66), Vector3(0.09, 0.09, 0.05), Color("#3f6b4c") if i % 3 else RED, 7, 5)
	_season_nodes.append([part("wreath", false), ["winter"]])


func _lights() -> void:
	for side in [0.0, 1.0]:
		var m := func(x: float) -> float:
			return x if side == 0.0 else W - x
		_add_lamp(Vector3(m.call(3.55), 1.2, -1.9), Color(1.0, 0.82, 0.56), 3.0, 1.2)
		_add_lamp(Vector3(m.call(5.86), 1.25, -1.2), Color(1.0, 0.86, 0.6), 3.4, 1.4)
		_add_lamp(Vector3(m.call(8.6), 3.0, -1.0), Color(1.0, 0.85, 0.6), 4.2, 1.2)
		_flood(Vector3(m.call(11.35), 2.85, -0.9), Color(1.0, 0.86, 0.62), 7.2, 1.6)
		_add_lamp(Vector3(m.call(14.6), 2.7, -1.0), Color(1.0, 0.84, 0.58), 3.8, 1.2)
	for x in [23.55, 26.45]:
		_add_lamp(Vector3(x, 2.7, -1.0), Color(1.0, 0.82, 0.56), 3.6, 1.3)
	_flood(Vector3(20.0, 2.2, -4.2), Color(1.0, 0.82, 0.56), 6.4, 1.3)
	for x in [18.9, 23.3]:  # 廊下和门柱上的球灯照过来：人站在喷泉跟前，正脸是亮的
		_flood(Vector3(x, 2.9, 0.5), Color(1.0, 0.84, 0.6), 6.4, 1.1)
	(_mat("glass_far") as ShaderMaterial).set_shader_parameter("lit_chance", 0.6)
