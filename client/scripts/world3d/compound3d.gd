extends "res://scripts/world3d/place3d.gd"
## 单位大院（content/maps/compound.yaml，宽 46 米）：殷实的那一档。围墙里头什么都有，不用上街。
##   0..12 青家（两室一厅：客厅、书桌、里屋）、12..34 院子（红砖楼、光荣榜、篮球架、大门和传达室）、34..46 梅家（翻过来）。

const Glow := preload("res://scripts/world3d/glow3d.gd")
const W := 46.0
const ROOM := 12.0
const ZB := -2.8
const ZF := 1.0
const CEIL := 3.4
const CREAM := Color("#eee6d0")
const OAK := Color("#a5744a")
const OAK_D := Color("#7a5236")
const PINE := Color("#3f6b52")


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 727
	look = p_look
	_base_mats()
	extra_mats.merge({
		"paperwall": [6, "#e9e2c8", "#000000", Vector2.ONE, 0.92, 0.15, 0.08, 0.03, 0.0],
		"boards": [10, "#b5835a", "#8c6240", Vector2(0.14, 1.0), 0.45, 0.5, 0.05, 0.12, 0.0],
		"redbrick": [1, "#a5503e", "#cbb59a", Vector2(0.24, 0.065), 0.88, 1.0, 0.3, 0.14, 0.0],
		"lawn": [6, "#7d9b5c", "#000000", Vector2.ONE, 0.95, 0.8, 0.0, 0.1, 0.0],
		"court": [6, "#a99c88", "#000000", Vector2.ONE, 0.9, 0.5, 0.2, 0.1, 0.0],
	})
	for x in [0.0, W - ROOM]:
		open_dry.append(_dry_lo.size())
		_dry(Vector3(x, -0.05, ZB - 0.5), Vector3(x + ROOM, CEIL + 0.05, ZF + 0.2))
	for role in ["qing", "mei"]:
		_home(role)
	_begin()
	_yard()
	part("yard")
	_begin()
	_gate()
	part("gate")
	_begin()
	_blocks()
	part("blocks")
	_begin()
	_far()
	part("far", false)
	_season()
	_lights()
	set_look(look)
	_props_in(["winter"], [["snowman", Vector3(25.4, 0, -1.9), -0.15, 1.05], ["snow_bank", Vector3(29.6, 0, -1.6), 0.0, 0.9], ["snow_heap", Vector3(18.9, 0, -1.3), 0.0, 0.8]], [[13.4, 24.6, 0.6], [32.4, 26.4, 0.75]])
	set_season(season)


# ---------------------------------------------------------------- 屋里

func _home(role: String) -> void:
	var root := Node3D.new()
	root.name = "home_" + role
	add_child(root)
	if role == "mei":
		root.position.x = W
		root.scale.x = -1.0
	var acc := Color("#3f8a7a") if role == "qing" else Color("#c25a70")
	_begin()
	wall("paperwall", 0.0, ROOM, 0.0, CEIL, ZB, 0.3, [Rect2(2.75, 1.0, 1.35, 1.6), Rect2(8.0, 0.9, 2.2, 1.75)])
	bx(ns("paperwall"), 0.0, 0.02, 0.0, CEIL, ZB, ZF)
	bx(ns("redbrick"), -0.3, 0.0, -0.3, CEIL + 0.7, ZB - 0.3, ZF)
	bx("boards", 0.0, ROOM, -0.05, 0.0, ZB, ZF)
	bx("redbrick", -0.3, ROOM, -1.4, -0.05, -2.0, ZF - 0.02)
	bx(ns("c"), -0.3, ROOM + 0.3, CEIL, CEIL + 0.24, ZB, ZF, CREAM.darkened(0.12))
	b(0.0, ROOM, 0.0, 0.12, ZB, ZB + 0.03, OAK_D)
	b(0.0, ROOM, CEIL - 0.1, CEIL, ZB, ZB + 0.07, CREAM)
	# 里屋和客厅之间半道隔断：上头是花玻璃
	b(4.5, 4.62, 0.0, CEIL, ZB, -1.5, CREAM)
	b(4.48, 4.64, 2.2, 2.3, ZB, -1.5, OAK)
	b(4.46, 4.66, 0.0, 2.3, -1.56, -1.46, OAK)
	# 里屋：双人床，床头柜，大立柜
	b(0.25, 2.35, 0.24, 0.4, -2.65, -0.95, OAK)
	b(0.14, 0.26, 0.0, 1.05, -2.7, -0.9, OAK_D)
	b(2.34, 2.42, 0.0, 0.6, -2.68, -0.92, OAK_D)
	b(0.28, 2.32, 0.4, 0.58, -2.62, -0.98, Color("#efe8d6"))
	b(0.95, 2.34, 0.56, 0.66, -2.64, -0.96, acc.lightened(0.3))
	b(0.95, 2.34, 0.3, 0.66, -0.96, -0.93, acc.lightened(0.3))
	for i in 5:
		b(1.05 + i * 0.27, 1.12 + i * 0.27, 0.3, 0.664, -2.64, -0.925, acc)
	for z in [-2.2, -1.4]:
		ell(Vector3(0.58, 0.68, z), Vector3(0.22, 0.09, 0.32), Color("#fbf6ea"), 12, 6)
	b(2.62, 3.1, 0.0, 0.55, -2.7, -2.25, OAK)
	f(2.67, 3.05, 0.3, 0.5, -2.25, OAK.lightened(0.1))
	lathe(Vector3(2.86, 0.55, -2.48), [[0.09, 0.0], [0.03, 0.05], [0.03, 0.2]], CREAM, 10)
	lathe(Vector3(2.86, 0.73, -2.48), [[0.17, 0.0], [0.09, 0.2]], Color("#f6dfa8"), 12, "glow")
	b(3.35, 4.4, 0.0, 2.25, ZB + 0.02, ZB + 0.55, OAK)
	for i in 3:
		f(3.4 + i * 0.335, 3.7 + i * 0.335, 0.12, 2.15, ZB + 0.55, OAK.lightened(0.09) if i != 1 else Color("#b3c9c9"))
	for x in [3.68, 4.08]:
		b(x, x + 0.02, 1.0, 1.2, ZB + 0.55, ZB + 0.58, BRASS)
	b(3.4, 3.95, 2.25, 2.55, ZB + 0.06, ZB + 0.5, Color("#7a4a34"))
	picture(1.35, 1.95, 1.0, 0.62, ZB, OAK_D, ["#cfd9cc", "#9fb8ae", "#6f9a8c", "#3f6b5e"])
	# 里屋的窗
	_window(2.75, 4.1, 1.0, 2.6, acc)
	bx("flat", 0.6, 3.6, 0.0, 0.012, -0.9, 0.25, acc.darkened(0.1))
	bx("flat", 0.72, 3.48, 0.012, 0.016, -0.8, 0.15, Color("#e9ddc0"))
	bx("flat", 0.95, 3.25, 0.016, 0.02, -0.6, -0.05, acc.lightened(0.15))
	# 书桌：靠隔断，两排书、地球仪、台灯；墙上一张大地图
	b(4.85, 6.35, 0.72, 0.78, -2.7, -2.0, OAK)
	for p in [[4.88, 5.3], [5.9, 6.32]]:
		b(p[0], p[1], 0.0, 0.72, -2.68, -2.04, OAK.darkened(0.08))
		for k in 3:
			f(float(p[0]) + 0.03, float(p[1]) - 0.03, 0.06 + k * 0.22, 0.25 + k * 0.22, -2.04, OAK.lightened(0.06))
			ell(Vector3((float(p[0]) + float(p[1])) * 0.5, 0.155 + k * 0.22, -2.02), Vector3(0.022, 0.022, 0.022), BRASS, 6, 4)
	b(4.95, 6.25, 1.62, 1.95, ZB + 0.004, ZB + 0.012, Color("#a9cdd6"))
	b(4.95, 6.25, 1.3, 2.3, ZB, ZB + 0.01, Color("#a9cdd6"))
	for p in [[5.25, 1.95, 0.22, 0.16], [5.4, 1.65, 0.12, 0.17], [5.72, 1.92, 0.14, 0.12], [5.75, 1.7, 0.12, 0.16], [6.0, 1.95, 0.2, 0.17], [6.08, 1.52, 0.09, 0.07]]:
		ell(Vector3(p[0], p[1], ZB + 0.014), Vector3(p[2], p[3], 0.003), Color("#d9b46a") if p[0] < 5.6 else Color("#8fb07a"), 9, 4, "flat")
	b(4.9, 6.3, 2.3, 2.34, ZB, ZB + 0.03, OAK_D)
	b(4.9, 6.3, 1.26, 1.3, ZB, ZB + 0.03, OAK_D)
	rod([Vector3(5.1, 0.78, -2.5), Vector3(5.1, 1.14, -2.52), Vector3(5.28, 1.22, -2.38)], 0.013, IRON, 5)
	lathe(Vector3(5.32, 1.1, -2.36), [[0.12, 0.0], [0.04, 0.12]], Color("#3f8a6a"), 12)
	b(5.4, 5.75, 0.78, 0.792, -2.3, -2.08, Color("#fbf6ea"))
	book_pile(Vector3(6.1, 0.78, -2.4), ["#8c3f3a", "#3c4f73", "#d8cba8", "#2f6b62"], 0.26, 0.19)
	_chair(5.6, -1.72, acc)
	# 客厅：一套沙发、茶几、电话、落地灯；墙上一幅字
	prop("sofa", Vector3(7.95, 0.0, -2.1), 0.0, 1.0)
	b(7.35, 8.65, 0.36, 0.4, -1.3, -0.82, Color("#7a5236"))
	b(7.42, 8.58, 0.14, 0.17, -1.26, -0.86, Color("#7a5236"))
	legs(7.37, 8.63, -1.28, -0.84, 0.36, 0.024, OAK_D)
	lathe(Vector3(7.7, 0.4, -1.05), [[0.05, 0.0], [0.08, 0.05], [0.06, 0.1], [0.02, 0.12]], Color("#fbf6ea"), 10)
	for i in 2:
		cyl("c", Vector3(7.95 + i * 0.14, 0.4, -0.98), 0.03, 0.036, 0.05, 8, Color("#fbf6ea"))
	bowl(Vector3(8.35, 0.4, -1.08), 0.13, 0.08, Color("#b9d6da"), Color("#d98a3c"))
	for i in 4:
		ell(Vector3(8.3 + (i % 2) * 0.1, 0.5 + 0.05 * (i / 2), -1.1 + 0.04 * (i % 2)), Vector3.ONE * 0.05, Color("#e0803a") if i % 2 else Color("#c8382e"), 8, 6)
	bx("flat", 6.75, 9.2, 0.0, 0.012, -1.55, 0.3, Color("#a8483c"))
	bx("flat", 6.88, 9.07, 0.012, 0.016, -1.43, 0.18, Color("#d9b98a"))
	bx("flat", 7.1, 8.85, 0.016, 0.02, -1.25, 0.0, Color("#a8483c"))
	b(6.6, 7.1, 1.55, 2.75, ZB, ZB + 0.02, Color("#d9c9a4"))
	f(6.66, 7.04, 1.65, 2.65, ZB + 0.02, Color("#fbf6ea"))
	_label("宁\n静\n致\n远", Vector3(6.85 if role == "qing" else W - 6.85, 2.15, ZB + 0.03), 0.0058, Color("#2b2a33"))  # 不挂在 root 底下：梅家是翻过来的，字会反
	# 客厅的大窗，窗台一溜花
	_window(8.0, 10.2, 0.9, 2.65, acc)
	for i in 3:
		prop(["pothos", "pot_flower", "snake_plant"][i], Vector3(8.35 + i * 0.75, 0.9, ZB + 0.12), 0.0, 0.7)
	# 五斗橱上电话；饭桌、两把椅子；冰箱
	b(9.35, 9.85, 0.0, 0.72, -2.7, -2.3, OAK)
	b(9.32, 9.88, 0.72, 0.75, -2.72, -2.28, OAK_D)
	b(9.45, 9.75, 0.75, 0.83, -2.6, -2.4, RED)
	rod([Vector3(9.42, 0.87, -2.5), Vector3(9.5, 0.91, -2.5), Vector3(9.7, 0.91, -2.5), Vector3(9.78, 0.87, -2.5)], 0.024, RED, 6)
	b(10.0, 11.05, 0.72, 0.77, -2.1, -1.35, OAK)
	legs(10.02, 11.03, -2.08, -1.37, 0.72, 0.03, OAK_D)
	drape(10.0, 11.05, 0.56, 0.775, -1.34, Color("#f6efe0"), 9, 1.0, 0.0, 0.012)
	b(9.99, 11.06, 0.77, 0.776, -2.11, -1.34, Color("#f6efe0"))
	for p in [[10.25, -1.55, "#c98a4a"], [10.8, -1.6, "#6f9a4e"], [10.52, -1.88, "#d9583e"]]:
		bowl(Vector3(p[0], 0.776, p[1]), 0.12, 0.05, Color("#fbf8f0"), Color(str(p[2])))
	lathe(Vector3(10.98, 0.776, -1.95), [[0.04, 0.0], [0.045, 0.14], [0.018, 0.2], [0.02, 0.24]], Color("#5a7a4a"), 8)
	_chair(10.22, -2.32, acc, -1.0)
	_chair(10.83, -2.32, acc, -1.0)
	# 洗手池、热水器：过道口
	b(11.25, 11.85, 0.72, 0.8, -2.72, -2.25, Color("#fbf8f0"))
	lathe(Vector3(11.55, 0.0, -2.45), [[0.1, 0.0], [0.07, 0.1], [0.1, 0.72]], Color("#fbf8f0"), 10)
	bowl(Vector3(11.55, 0.76, -2.45), 0.18, 0.07, Color("#fbf8f0"), Color("#b3d3da"))
	rod([Vector3(11.55, 0.8, -2.66), Vector3(11.55, 0.98, -2.66), Vector3(11.55, 0.98, -2.52)], 0.016, TIN, 6)
	b(11.28, 11.82, 1.25, 1.85, ZB, ZB + 0.02, Color("#b3c9c9"))
	b(11.24, 11.86, 1.21, 1.25, ZB, ZB + 0.1, CREAM)
	b(11.32, 11.78, 2.05, 2.75, ZB, ZB + 0.24, Color("#f3f0e6"))
	f(11.42, 11.68, 2.2, 2.26, ZB + 0.24, RED)
	b(11.24, 11.4, 0.98, 1.2, ZB + 0.02, ZB + 0.05, acc.lightened(0.35))
	# 吊灯（夜里的晕在 _night_glow，挪了两头一起挪）
	rod([Vector3(8.3, CEIL, -1.2), Vector3(8.3, 2.95, -1.2)], 0.01, BRASS, 4)
	for i in 5:
		var a := TAU * i / 5.0
		rod([Vector3(8.3, 2.95, -1.2), Vector3(8.3 + cos(a) * 0.3, 2.9, -1.2 + sin(a) * 0.3)], 0.012, BRASS, 5)
		lathe(Vector3(8.3 + cos(a) * 0.32, 2.72, -1.2 + sin(a) * 0.32), [[0.09, 0.0], [0.04, 0.16]], Color("#fff1cf"), 9, "glow")
	# 门边的墙、门框
	bx(ns("paperwall"), ROOM, ROOM + 0.3, 0.0, CEIL, ZB, -1.0)
	bx(ns("redbrick"), ROOM + 0.02, ROOM + 0.3, 2.3, CEIL + 0.7, -1.0, -0.7)   # 过梁只到人身后，别横在人头顶上
	b(ROOM - 0.04, ROOM + 0.34, 0.0, 2.3, -1.06, -0.94, OAK)
	b(ROOM - 0.04, ROOM + 0.34, 2.24, 2.36, -1.06, -0.68, OAK)
	part_in(root, "room")
	_begin()
	prop("tv_stand", Vector3(6.75, 0.0, -1.15), 0.5, 0.8)
	item("tv", role, root)
	_begin()
	b(9.4, 9.8, 1.35, 1.38, ZB, ZB + 0.24, OAK_D)
	b(9.42, 9.78, 1.38, 1.6, ZB + 0.04, ZB + 0.18, Color("#8c5a3c"))
	f(9.45, 9.6, 1.41, 1.57, ZB + 0.181, Color("#d8c79a"))
	item("radio", role, root)
	_begin()
	for k in 2:
		b(4.9, 6.3, 2.5 + k * 0.4, 2.53 + k * 0.4, ZB, ZB + 0.24, OAK_D)
		book_row(4.95, 6.25, 2.53 + k * 0.4, ZB + 0.03, 0.28, ["#8c3f3a", "#2f6b62", "#b98a45", "#3c4f73", "#d8cba8", "#5f7a5a"], 0.16)
	item("books", role, root)
	_begin()
	b(5.66, 6.0, 0.78, 1.08, -2.62, -2.35, Color("#d8d4c8"))
	f(5.69, 5.97, 0.82, 1.05, -2.35, Color("#2a3138"))
	b(5.62, 6.02, 0.78, 0.8, -2.28, -2.12, Color("#d8d4c8"))
	item("pc", role, root)
	_begin()
	prop("fridge", Vector3(11.5, 0.0, -1.75), 0.0, 0.85)
	item("fridge", role, root)
	_begin()
	_upright(Vector3(3.95, 0.0, -1.45))
	item("piano", role, root)
	_begin()
	r(Vector3(5.0, 0.81, -2.15), Vector3(0.24, 0.06, 0.14), 0.2, 0.0, 0.0, Color("#3a3d44"))
	item("tape", role, root)
	_begin()
	b(8.0, 8.22, 0.4, 0.44, -1.24, -1.1, Color("#b8483e"))
	item("console", role, root)


## 立式钢琴，侧着靠隔断
func _upright(at: Vector3) -> void:
	var blk := Color("#4a2a20")
	b(at.x - 0.5, at.x + 0.5, 0.0, 1.15, at.z - 0.24, at.z + 0.1, blk)
	b(at.x - 0.52, at.x + 0.52, 1.15, 1.2, at.z - 0.26, at.z + 0.13, blk.lightened(0.08))
	b(at.x - 0.5, at.x + 0.5, 0.62, 0.7, at.z + 0.1, at.z + 0.36, blk)
	b(at.x - 0.46, at.x + 0.46, 0.7, 0.72, at.z + 0.14, at.z + 0.34, Color("#f7f3e8"))
	for i in 10:
		b(at.x - 0.42 + i * 0.088, at.x - 0.39 + i * 0.088, 0.72, 0.735, at.z + 0.14, at.z + 0.24, Color("#1d1b20"))


func _chair(x: float, z: float, acc: Color, back := 1.0) -> void:
	b(x - 0.2, x + 0.2, 0.42, 0.47, z - 0.2, z + 0.2, acc)
	legs(x - 0.2, x + 0.2, z - 0.2, z + 0.2, 0.42, 0.02, OAK_D)
	for s in [-0.17, 0.17]:
		b(x + s - 0.02, x + s + 0.02, 0.46, 0.96, z + back * 0.18 - 0.02, z + back * 0.18 + 0.02, OAK_D)
	b(x - 0.19, x + 0.19, 0.66, 0.96, z + back * 0.18 - 0.015, z + back * 0.18 + 0.015, OAK)


func _window(x0: float, x1: float, y0: float, y1: float, acc: Color) -> void:
	b(x0 - 0.1, x1 + 0.1, y0 - 0.07, y0, ZB, ZB + 0.26, CREAM)
	var n := 2 if x1 - x0 < 1.6 else 3
	for i in n + 1:
		var x := lerpf(x0, x1 - 0.05, float(i) / n)
		b(x, x + 0.05, y0, y1, ZB - 0.14, ZB - 0.06, CREAM)
	for y in [y0, y1 - 0.45, y1 - 0.05]:
		b(x0, x1, y, y + 0.05, ZB - 0.14, ZB - 0.06, CREAM)
	rod([Vector3(x0 - 0.3, y1 + 0.14, ZB + 0.12), Vector3(x1 + 0.3, y1 + 0.14, ZB + 0.12)], 0.018, OAK_D, 6)
	drape(x0 - 0.26, x0 + 0.3, 0.12, y1 + 0.12, ZB + 0.12, acc, 5, 0.75, -1.0, 0.035)
	drape(x1 - 0.3, x1 + 0.26, 0.12, y1 + 0.12, ZB + 0.12, acc, 5, 0.75, 1.0, 0.035)


# ---------------------------------------------------------------- 院子

func _yard() -> void:
	bx("pavers", ROOM - 0.02, W - ROOM + 0.02, -0.06, -0.002, -2.4, ZF)
	bx("curb", ROOM + 0.3, W - ROOM - 0.3, -0.1, 0.03, -2.55, -2.4)
	bx("court", ROOM + 0.3, W - ROOM - 0.3, -0.12, -0.04, -9.0, -2.55)
	kerb_road(ROOM, W - ROOM, ZF)
	# 光荣榜：玻璃橱窗，红绸花，一排照片
	for x in [13.3, 16.3]:
		b(x - 0.06, x + 0.06, 0.0, 2.35, -2.12, -2.0, OAK_D)
	b(13.2, 16.4, 0.85, 2.2, -2.14, -2.02, Color("#a8322c"))
	f(13.3, 16.3, 0.93, 2.12, -2.02, Color("#f3e6c4"))
	b(13.1, 16.5, 2.3, 2.42, -2.25, -1.85, PINE)
	_label("光 荣 榜", Vector3(14.8, 1.98, -2.0), 0.0088, Color("#a8322c"))
	for i in 7:
		var x := 13.55 + i * 0.4
		f(x, x + 0.26, 1.3, 1.72, -2.012, Color("#d9ccaa"))
		ell(Vector3(x + 0.13, 1.56, -2.004), Vector3(0.062, 0.075, 0.003), Color("#e0b496"), 9, 4, "flat")
		ell(Vector3(x + 0.13, 1.61, -2.001), Vector3(0.07, 0.045, 0.003), Color("#2c2629"), 9, 4, "flat")
		f(x + 0.03, x + 0.23, 1.3, 1.44, -2.004, [Color("#5f7484"), Color("#efe6d2"), Color("#7d8060")][i % 3])
		f(x, x + 0.26, 1.16, 1.2, -2.012, Color("#7a6a50"))
	for x in [13.35, 16.25]:
		for i in 6:
			var a := TAU * i / 6.0
			ell(Vector3(x + cos(a) * 0.09, 2.2 + sin(a) * 0.09, -1.98), Vector3(0.07, 0.07, 0.04), Color("#d43a2e"), 8, 5)
	# 花坛：冬青围着一棵雪松
	b(17.2, 20.0, 0.0, 0.3, -3.6, -2.2, Color("#c9b79a"))
	b(17.32, 19.88, 0.3, 0.32, -3.5, -2.3, Color("#5a4636"))
	_hedge(Vector3(18.6, 0.5, -2.45), 2.4, 0.4)
	_pine(Vector3(18.6, 0.3, -3.1), 1.0)
	# 水泥乒乓球台、石凳
	b(20.7, 22.7, 0.66, 0.74, -2.05, -1.15, Color("#6f8a80"))
	b(20.95, 21.15, 0.0, 0.66, -1.95, -1.25, CEMENT_C)
	b(22.25, 22.45, 0.0, 0.66, -1.95, -1.25, CEMENT_C)
	for i in 9:
		b(21.6, 21.8, 0.74, 0.82, -2.02 + i * 0.1, -1.94 + i * 0.1, Color("#a5503e"))
	bx("flat", 20.72, 22.68, 0.74, 0.744, -1.615, -1.585, CREAM)
	r(Vector3(21.1, 0.76, -1.5), Vector3(0.16, 0.012, 0.15), 0.4, 0.0, 0.0, RED)
	# 篮球架
	pole(Vector3(24.6, 0.0, -5.2), 0.09, 3.0, PINE, 0.08, 8)
	rod([Vector3(24.6, 2.6, -5.2), Vector3(24.6, 3.1, -4.3)], 0.05, PINE, 6)
	b(23.8, 25.4, 2.65, 3.75, -4.3, -4.22, CREAM)
	for e in [[23.8, 25.4, 2.65, 2.72], [23.8, 25.4, 3.68, 3.75], [23.8, 23.87, 2.65, 3.75], [25.33, 25.4, 2.65, 3.75], [24.3, 24.9, 2.85, 2.89], [24.3, 24.9, 3.25, 3.29], [24.3, 24.34, 2.85, 3.29], [24.86, 24.9, 2.85, 3.29]]:
		f(e[0], e[1], e[2], e[3], -4.22, RED)
	var hoop: Array = []
	for i in 15:
		var a := TAU * i / 14.0
		hoop.append(Vector3(24.6 + cos(a) * 0.23, 2.85, -3.96 + sin(a) * 0.23))
	rod(hoop, 0.018, Color("#d9583e"), 5)
	for i in 8:
		var a := TAU * i / 8.0
		rod([Vector3(24.6 + cos(a) * 0.23, 2.85, -3.96 + sin(a) * 0.23), Vector3(24.6 + cos(a + 0.3) * 0.13, 2.48, -3.96 + sin(a + 0.3) * 0.13)], 0.006, CREAM, 3)
	# 大喇叭：杆子上四只，朝四面
	pole(Vector3(26.6, 0.0, -3.2), 0.06, 4.0, Color("#8f8b84"), 0.05, 7)
	for s in [-1.0, 1.0]:
		var xf := Transform3D(Basis(Vector3.BACK, -s * PI * 0.5), Vector3(26.6 + s * 0.08, 3.75, -3.15))
		_horn(xf)
	# 一排自行车、长椅
	prop("bicycle", Vector3(17.3, 0.0, -1.55), 0.1)
	for i in 4:
		b(23.4, 25.0, 0.42, 0.45, -1.95 + i * 0.09, -1.89 + i * 0.09, OAK)
		b(23.4, 25.0, 0.54 + i * 0.1, 0.61 + i * 0.1, -2.03, -2.0, OAK)
	for x in [23.5, 24.9]:
		b(x - 0.03, x + 0.03, 0.0, 0.95, -2.02, -1.98, PINE)
		b(x - 0.03, x + 0.03, 0.0, 0.42, -1.68, -1.62, PINE)


const CEMENT_C := Color("#9a968c")


func _horn(xf: Transform3D) -> void:
	var st := _tool("c")
	var prof := [[0.04, 0.0], [0.05, 0.12], [0.1, 0.26], [0.22, 0.38]]
	for k in 3:
		for i in 12:
			var a0 := TAU * i / 12.0
			var a1 := TAU * (i + 1) / 12.0
			var v: Array = []
			for q in [[k, a0], [k, a1], [k + 1, a1], [k + 1, a0]]:
				v.append(xf * Vector3(cos(q[1]) * float(prof[q[0]][0]), float(prof[q[0]][1]), sin(q[1]) * float(prof[q[0]][0])))
			var nn := ((v[1] as Vector3) - (v[0] as Vector3)).cross((v[3] as Vector3) - (v[0] as Vector3)).normalized()
			for side in [[0, 1, 2, 0, 2, 3], [0, 2, 1, 0, 3, 2]]:
				for idx in side:
					st.set_color(Color("#b9bcc0"))
					st.set_normal(nn)
					st.set_uv(Vector2.ZERO)
					st.add_vertex(v[idx])


## 雪松：一层层往上收的伞
func _pine(at: Vector3, s: float) -> void:
	cyl("trunk", at, 0.12 * s, 0.05 * s, 3.4 * s, 8)
	for k in 7:
		var y := (0.55 + k * 0.52) * s
		var rr := (1.15 - k * 0.14) * s
		lathe(at + Vector3(0, y, 0), [[rr, 0.0], [rr * 0.62, 0.22 * s], [rr * 0.16, 0.62 * s]], PINE if k % 2 else PINE.lightened(0.08), 11)


func _gate() -> void:
	# 大门：两个方门垛，横梁上一颗红星，铁门开着；门边传达室
	var z := -2.1
	for x in [28.2, 32.0]:
		b(x - 0.36, x + 0.36, 0.0, 3.0, z - 0.36, z + 0.36, Color("#c9b79a"))
		b(x - 0.42, x + 0.42, 3.0, 3.14, z - 0.42, z + 0.42, CREAM)
		b(x - 0.42, x + 0.42, 0.0, 0.35, z - 0.42, z + 0.42, Color("#a5503e"))
		ell(Vector3(x, 3.36, z), Vector3(0.2, 0.22, 0.2), Color("#fff1cf"), 12, 8, "glow")
	b(28.5, 31.7, 3.02, 3.42, z - 0.14, z + 0.14, Color("#a8322c"))
	var star: Array = []
	for i in 10:
		var a := PI * 0.5 + TAU * i / 10.0
		star.append(Vector2(30.1 + cos(a) * (0.36 if i % 2 == 0 else 0.15), 3.78 + sin(a) * (0.36 if i % 2 == 0 else 0.15)))
	prism(star, z - 0.05, z + 0.08, Color("#d43a2e"))
	_label("高高兴兴上班  平平安安回家", Vector3(30.1, 3.22, z + 0.155), 0.0054, Color("#f6dfa0"))
	b(27.86, 28.14, 0.9, 2.6, z + 0.36, z + 0.4, CREAM)
	var t := ""
	for ch in "河口机械厂宿舍":
		t += ch + "\n"
	_label(t.strip_edges(), Vector3(28.0, 1.75, z + 0.415), 0.0046, Color("#2b2a33"))
	# 开着的铁门：两扇往里折
	for p in [[28.6, 0.95], [31.6, -0.95]]:
		for i in 9:
			var q := i / 8.0
			var x: float = float(p[0]) + float(p[1]) * q * 0.35
			var zz := z - 0.1 - q * 1.35
			rod([Vector3(x, 0.1, zz), Vector3(x, 2.35, zz)], 0.02, PINE, 5)
		for y in [0.14, 1.2, 2.3]:
			rod([Vector3(p[0], y, z - 0.1), Vector3(float(p[0]) + float(p[1]) * 0.35, y, z - 1.45)], 0.026, PINE, 5)
	# 传达室：小屋、推拉窗、一排牛奶瓶、信报箱
	b(32.45, 33.65, 0.0, 2.35, -2.9, -1.55, Color("#d9cdb0"))
	b(32.35, 33.7, 2.35, 2.5, -3.0, -1.4, Color("#a5503e"))
	bx("glow", 32.62, 33.42, 1.05, 1.85, -1.55, -1.54, Color("#e9cf96"))
	b(32.98, 33.03, 1.05, 1.85, -1.54, -1.51, PINE)
	b(32.55, 33.5, 0.97, 1.05, -1.55, -1.3, OAK)
	b(32.55, 33.5, 1.85, 1.92, -1.55, -1.48, PINE)
	_label("传达室", Vector3(33.02, 2.1, -1.535), 0.0062, Color("#a8322c"))
	for i in 5:
		lathe(Vector3(32.62 + i * 0.12, 1.05, -1.4), [[0.035, 0.0], [0.038, 0.12], [0.022, 0.16], [0.026, 0.19]], Color("#f6f3ea"), 7)
	for i in 6:
		b(26.75 + (i % 3) * 0.26, 26.98 + (i % 3) * 0.26, 1.05 + (i / 3) * 0.3, 1.32 + (i / 3) * 0.3, -2.25, -2.05, PINE.lightened(0.1))
		b(26.8 + (i % 3) * 0.26, 26.93 + (i % 3) * 0.26, 1.24 + (i / 3) * 0.3, 1.255 + (i / 3) * 0.3, -2.05, -2.045, IRON)
	for x in [26.85, 27.42]:
		b(x - 0.02, x + 0.02, 0.0, 1.05, -2.2, -2.1, IRON)
	# 围墙
	for p in [[ROOM + 0.3, 27.9], [32.3, W - ROOM - 0.3]]:
		bx("redbrick", p[0], p[1], -0.1, 2.0, -9.3, -9.0)
		b(p[0], p[1], 2.0, 2.12, -9.36, -8.94, CREAM.darkened(0.1))


## 后头：三层的红砖宿舍楼，一扇扇白窗框、阳台上晾着被子；一辆绿吉普停在楼前
func _blocks() -> void:
	for p in [[12.6, 22.8, -10.5], [24.6, 33.4, -13.5]]:
		var z: float = p[2]
		bx("redbrick", p[0], p[1], 0.0, 8.6, z - 5.0, z)
		b(float(p[0]) - 0.2, float(p[1]) + 0.2, 8.6, 8.85, z - 5.0, z + 0.2, CREAM)
		for j in 3:
			b(p[0], p[1], 2.72 + j * 2.8, 2.86 + j * 2.8, z, z + 0.06, CREAM)
			var n := int((float(p[1]) - float(p[0])) / 1.7)
			for i in n:
				var x := float(p[0]) + 0.5 + i * 1.7
				b(x - 0.07, x + 1.07, 0.88 + j * 2.8, 2.38 + j * 2.8, z, z + 0.05, CREAM)
				bx("glass_far", x, x + 1.0, 0.95 + j * 2.8, 2.3 + j * 2.8, z + 0.05, z + 0.07, Color(_rng.randf(), _rng.randf(), _rng.randf()))
				b(x + 0.48, x + 0.52, 0.95 + j * 2.8, 2.3 + j * 2.8, z + 0.07, z + 0.09, CREAM)
				if (i + j) % 3 == 1 and j > 0:
					b(x - 0.25, x + 1.25, 0.6 + j * 2.8, 1.35 + j * 2.8, z + 0.1, z + 0.9, CREAM.darkened(0.08))
					b(x, x + 0.7, 0.75 + j * 2.8, 1.55 + j * 2.8, z + 0.9, z + 0.95, [Color("#d98a9a"), Color("#8fb8c4"), Color("#e6c27a")][(i + j) % 3])
	_tree(Vector3(23.6, 0.0, -8.0), 1.6, "huai")
	_tree(Vector3(13.2, 0.0, -6.2), 1.45, "huai")
	_jeep(Vector3(20.6, -0.04, -5.6))


func _jeep(at: Vector3) -> void:
	var c := Color("#5a6b4a")
	var xf := Transform3D(Basis(), at)
	prism([Vector2(-1.7, 0.5), Vector2(-1.7, 1.15), Vector2(0.6, 1.15), Vector2(1.75, 1.05), Vector2(1.8, 0.5)], -0.78, 0.78, c, xf)
	prism([Vector2(-1.66, 1.15), Vector2(-1.6, 1.85), Vector2(0.35, 1.85), Vector2(0.62, 1.15)], -0.74, 0.74, Color("#7d8660"), xf)
	prism([Vector2(-0.45, 1.2), Vector2(-0.45, 1.75), Vector2(0.27, 1.75), Vector2(0.48, 1.2)], 0.74, 0.75, Color("#9fc2cf"), xf, "flat")
	prism([Vector2(-1.45, 1.25), Vector2(-1.42, 1.72), Vector2(-0.6, 1.72), Vector2(-0.6, 1.25)], 0.74, 0.75, Color("#9fc2cf"), xf, "flat")
	for wx in [-1.05, 1.05]:
		prism(arc(wx, 0.38, 0.38, 0.38, 16, 0.0, TAU - 0.38), 0.6, 0.84, Color("#232126"), xf)
		prism(arc(wx, 0.38, 0.2, 0.2, 14, 0.0, TAU - 0.4), 0.84, 0.855, c.lightened(0.15), xf, "flat")
	prism([Vector2(1.76, 0.75), Vector2(1.76, 0.95), Vector2(1.86, 0.95), Vector2(1.86, 0.75)], 0.35, 0.62, Color("#fff0c8"), xf)


func _far() -> void:
	bx("lawn", -10.0, W + 10.0, -0.5, -0.2, -60.0, -9.0)
	for i in 9:
		var x := -4.0 + i * 6.0
		var h := 7.0 + 2.8 * ((i * 5) % 3)
		bx("plaster_far", x, x + 5.0, 0.0, h, -40.0, -34.0)
		for j in 4:
			for k in int(h / 2.6):
				bx("glass_far", x + 0.5 + j * 1.1, x + 1.1 + j * 1.1, 0.9 + k * 2.6, 2.2 + k * 2.6, -34.0, -33.95, Color(_rng.randf(), _rng.randf(), _rng.randf()))
	bx("lawn", -2.0, ROOM, -0.6, -0.3, -9.0, ZB - 0.3)
	bx("lawn", W - ROOM, W + 2.0, -0.6, -0.3, -9.0, ZB - 0.3)
	for x in [3.4, 9.0, W - 3.4, W - 9.0]:
		_hedge(Vector3(x, 0.7, -5.2), 3.0, 0.9)


func _season() -> void:
	_begin()
	for i in 8:
		prop("bloom_pink" if i % 2 else "bloom_gold", Vector3(17.45 + i * 0.33, 0.3, -2.32), 0.4 * i, 0.8)
	_season_nodes.append([part("flowers"), ["spring", "summer"]])
	# 过冬的大白菜，分到各家门口码着
	_begin()
	for i in 14:
		ell(Vector3(12.75 + (i % 5) * 0.24, 0.12 + (i / 5) * 0.2, -1.95), Vector3(0.11, 0.11, 0.17), Color("#dfe6c0") if i % 3 else Color("#b9cc8c"), 9, 6)
	_season_nodes.append([part("cabbage"), ["winter"]])


## 夜里灯亮着的样子：客厅的吊灯、书桌上的绿台灯、床头灯各一团晕，光洇在墙上、落在地上
func _night_glow() -> void:
	var amber := Color(1.0, 0.70, 0.36)
	var g := Glow.new()
	for side in [0.0, 1.0]:
		var at := func(x: float) -> float: return x if side == 0.0 else W - x
		for i in 5:
			var a := TAU * i / 5.0
			g.soft(Vector3(at.call(8.3 + cos(a) * 0.32), 2.78, -1.1 + sin(a) * 0.32), 0.2, amber, 0.55)
		g.wash(Vector3(at.call(8.2), 3.1, ZB + 0.3), 1.5, amber, 0.20)
		g.pool(Vector3(at.call(8.3), 0.022, 0.0), 1.4, -1.2, 0.2, amber, 0.18)
		g.soft(Vector3(at.call(2.86), 0.84, -2.28), 0.34, amber, 0.8)
		g.wash(Vector3(at.call(2.9), 1.1, ZB + 0.25), 1.1, amber, 0.28)
		g.soft(Vector3(at.call(5.32), 1.08, -2.2), 0.3, amber, 0.95)
		g.wash(Vector3(at.call(5.5), 1.25, ZB + 0.25), 1.2, amber, 0.26)
	add_child(g.mesh())


func _lights() -> void:
	_night_glow()
	for side in [0.0, 1.0]:
		var m := func(x: float) -> float:
			return x if side == 0.0 else W - x
		_add_lamp(Vector3(m.call(2.6), 1.6, -1.7), Color(1.0, 0.82, 0.56), 3.4, 1.2, 0.2)
		_add_lamp(Vector3(m.call(5.4), 1.4, -1.6), Color(1.0, 0.76, 0.48), 3.2, 1.5, 0.2)
		_flood(Vector3(m.call(7.9), 2.75, 0.1), Color(1.0, 0.84, 0.60), 6.4, 1.2, 0.3)
		_add_lamp(Vector3(m.call(10.9), 2.4, -1.0), Color(1.0, 0.86, 0.62), 3.4, 1.2, 0.2)
	for x in [28.2, 32.0]:
		_flood(Vector3(x, 3.2, 0.3), Color(1.0, 0.84, 0.58), 6.7, 1.4)
	_add_lamp(Vector3(14.8, 2.5, -1.3), Color(1.0, 0.84, 0.58), 3.6, 1.2)
	_flood(Vector3(21.6, 3.0, 0.2), Color(1.0, 0.82, 0.54), 7.2, 1.3)
	_flood(Vector3(17.2, 3.2, 0.3), Color(1.0, 0.84, 0.58), 6.0, 1.2)
	(_mat("glass_far") as ShaderMaterial).set_shader_parameter("lit_chance", 0.72)
