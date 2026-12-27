extends "res://scripts/world3d/place3d.gd"
## 电影院和旱冰场（content/maps/cinema.yaml，宽 33 米）。
##   0..16.5 电影院门口（台阶、售票口、手画的大海报、一圈跑马灯）、16.5..33 旱冰场（租鞋柜台、栏杆、转圈的人、镜面球）。

const W := 33.0
const ZF := 1.0
const CREAM := Color("#eadfc6")
const TEAL := Color("#2f7f78")
const WINE := Color("#8c2f3a")
const GOLD := Color("#d8a548")
const FACE := -3.0      ## 影院门脸
const Glow := preload("res://scripts/world3d/glow3d.gd")
const DIM_LAYER := 4    ## 门脸的墙单放一层：雨篷底下的灯不照它，夜里墙沉下去，招牌才跳得出来
const RINK_L := 17.0
const RINK_R := 32.6
const RINK_B := -7.2

var _skaters: Array = []   ## [Node3D, 圈心, 横半径, 纵半径, 快慢, 起手]
var _bulbs: Array = []     ## 跑马灯：两组轮着亮
var _run_t := 0.0
var _spots: Array = []     ## 镜面球打出来的光点：[Node3D, 一圈多宽]，慢慢往一边走


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 624
	look = p_look
	_base_mats()
	extra_mats.merge({
		"facade": [6, "#e6d8ba", "#000000", Vector2.ONE, 0.9, 0.35, 0.35, 0.06, 0.0],
		"terrazzo": [6, "#c6bda9", "#000000", Vector2.ONE, 0.5, 0.2, 0.1, 0.12, 0.0],
		"rinkwall": [6, "#6aa3bd", "#000000", Vector2.ONE, 0.9, 0.4, 0.5, 0.06, 0.0],
	})
	open_dry.append(_dry_lo.size())
	_dry(Vector3(RINK_L, -0.05, RINK_B - 0.4), Vector3(RINK_R, 4.6, -0.7))
	_dry(Vector3(4.6, -0.05, FACE - 3.0), Vector3(11.0, 2.7, FACE + 0.1))
	eye = {"lift": -0.7, "dist": 1.2}   # 镜头放低，从下往上看：招牌大，人在底下
	_begin()
	_ground()
	_front()
	for c in part("cinema").get_children():
		if str(c.name) == "facade":
			(c as VisualInstance3D).layers = DIM_LAYER
	_begin()
	_posters()
	_street_bits()
	part("bits")
	_begin()
	_rink()
	part("rink")
	_marquee()
	_people()
	_begin()
	_far()
	part("far", false)
	_season()
	_night()
	_lights()
	set_look(look)
	set_season(season)


func _ground() -> void:
	bx("pavers", -6.0, W + 6.0, -0.06, 0.0, -3.4, ZF)
	kerb_road(-6.0, W + 6.0, ZF)
	bx("asphalt", -6.0, W + 6.0, -0.2, -0.08, -30.0, -3.4)
	bx("brick", -6.0, 1.0, 0.0, 2.3, -4.6, -4.2)
	b(-6.0, 1.06, 2.3, 2.42, -4.66, -4.14, CREAM)
	bx("brick", W - 0.1, W + 6.0, 0.0, 2.3, -4.6, -4.2)
	b(W - 0.1, W + 6.0, 2.3, 2.42, -4.66, -4.14, CREAM)
	# 门口散着的票根、瓜子皮
	for i in 34:
		bc("flat", Vector3(_rng.randf_range(1.0, 15.5), 0.004, _rng.randf_range(-1.0, 0.8)), Vector3(0.1, 0.004, 0.05) if i % 3 == 0 else Vector3(0.03, 0.004, 0.02), _rng.randf() * TAU, 0.0,
			[Color("#e8a7a0"), Color("#efe6d2"), Color("#4a4038"), Color("#a9c9bd")][i % 4])


# ---------------------------------------------------------------- 影院

func _front() -> void:
	var z := FACE
	# 门脸：米黄的墙，一道道竖棱往上收，中间高两边低
	wall("facade", 1.2, 14.6, 0.0, 6.4, z, 0.4, [Rect2(4.9, 0.0, 5.8, 2.72), Rect2(11.75, 1.0, 1.2, 1.05)])
	b(1.1, 14.7, 0.0, 0.5, z, z + 0.08, Color("#7d5a4a"))
	b(1.1, 14.7, 6.4, 6.6, z - 0.4, z + 0.12, CREAM)
	b(4.2, 11.4, 6.6, 7.6, z - 0.4, z + 0.05, CREAM)
	for i in 9:
		var x := 4.7 + i * 0.78
		b(x - 0.09, x + 0.09, 3.5, 7.4 + 0.5 * (1.0 - absf(i - 4) / 4.0), z, z + 0.16, TEAL if i % 2 == 0 else CREAM)
	for p in [[1.5, 4.0], [11.9, 14.3]]:
		for k in 3:
			b(p[0], p[1], 3.7 + k * 0.3, 3.8 + k * 0.3, z, z + 0.06, TEAL)
	# 大门：五扇玻璃弹簧门，门里整个大厅亮着：红地毯顺着大楼梯上去，两边两根柱子，挂着剧照
	b(4.9, 10.7, -0.02, 0.3, -7.4, z + 0.02, Color("#c6bda9"))
	b(4.9, 10.7, 0.3, 2.74, -7.45, -7.4, Color("#c9793f"))
	b(4.85, 4.9, 0.0, 2.74, -7.4, z, CREAM)
	b(10.7, 10.75, 0.0, 2.74, -7.4, z, CREAM)
	b(4.9, 10.7, 2.7, 2.76, -7.4, z, Color("#e6c894"))
	bx("flat", 6.9, 8.7, 0.3, 0.312, -5.2, z, WINE)
	for i in 8:
		var zf := -5.2 - i * 0.22
		b(6.3, 9.3, 0.3 + i * 0.17, 0.47 + i * 0.17, -7.4, zf, Color("#e7d8b8"))
		b(6.95, 8.65, 0.3 + i * 0.17, 0.476 + i * 0.17, zf - 0.22, zf + 0.012, WINE.lightened(0.05 + 0.05 * (i % 2)))
	for x in [6.3, 9.3]:
		rod([Vector3(x, 1.0, -5.1), Vector3(x, 2.3, -6.8)], 0.035, GOLD, 6)
		for i in 5:
			rod([Vector3(x, 0.35 + i * 0.3, -5.15 - i * 0.4), Vector3(x, 1.03 + i * 0.3, -5.15 - i * 0.4)], 0.018, GOLD, 5)
	for x in [5.75, 9.85]:
		cyl("c", Vector3(x, 0.3, -5.0), 0.17, 0.15, 2.42, 14, Color("#f0e0bd"))
		cyl("c", Vector3(x, 0.3, -5.0), 0.22, 0.22, 0.12, 14, GOLD)
	for x in [5.2, 10.4]:
		_poster(x, 1.55, 0.5, 0.8, -7.38, 0 if x < 8.0 else 2)
	for i in 6:
		var x := 4.95 + i * 1.14
		b(x - 0.045, x + 0.045, 0.3, 2.74, z - 0.14, z - 0.06, Color("#7a4530"))
		if i < 5:
			for y in [0.32, 2.62]:
				b(x, x + 1.14, y, y + 0.08, z - 0.13, z - 0.07, Color("#7a4530"))
			b(x + 0.5, x + 0.58, 0.95, 1.5, z - 0.06, z - 0.02, GOLD)
	# 台阶：三级，两头矮墙，坐得下人
	for i in 3:
		bx("terrazzo", 4.4 - i * 0.0, 11.2, 0.0, 0.3 - i * 0.1, z, z + 0.35 + i * 0.32)
	for x in [4.15, 11.2]:
		b(x, x + 0.26, 0.0, 0.52, z, z + 1.02, CREAM)
		b(x - 0.03, x + 0.29, 0.52, 0.58, z, z + 1.06, Color("#c6bda9"))
	# 售票口：拱窗、铜栏杆、里头坐着人
	b(11.62, 13.08, 0.88, 1.0, z, z + 0.24, WOOD)
	b(11.75, 12.95, 1.0, 2.05, z - 0.8, z - 0.78, Color("#e9cf9a"))
	bystander(Vector3(12.35, 0.12, z - 0.55), 1.7, Color("#4f8f80"), Color("#3a3f4c"))
	for i in 7:
		rod([Vector3(11.82 + i * 0.18, 1.18, z + 0.02), Vector3(11.82 + i * 0.18, 2.05, z + 0.02)], 0.011, GOLD, 5)
	b(11.7, 13.0, 2.05, 2.12, z, z + 0.08, WOOD)
	b(11.8, 12.9, 2.2, 2.56, z, z + 0.06, TEAL)
	_label("售票处", Vector3(12.35, 2.38, z + 0.075), 0.0062, Color("#fff3d6"))
	b(13.3, 14.35, 1.05, 2.4, z, z + 0.05, Color("#2b3a3c"))
	f(13.34, 14.31, 1.09, 2.36, z + 0.05, Color("#32484a"))
	_labels.price = _label("今日放映", Vector3(13.825, 2.2, z + 0.07), 0.0043, Color("#fff3d6"))
	for i in 5:
		f(13.44, 13.9, 1.2 + i * 0.17, 1.26 + i * 0.17, z + 0.06, Color("#d8d2c2"))
		f(14.02, 14.22, 1.2 + i * 0.17, 1.26 + i * 0.17, z + 0.06, Color("#e6b84a"))
	# 竖招牌：从墙上挑出来
	b(2.0, 2.9, 2.95, 6.1, z + 0.02, z + 0.4, WINE)
	for e in [[2.0, 2.05], [2.85, 2.9]]:
		f(e[0], e[1], 2.95, 6.1, z + 0.4, GOLD)
	_label("电\n影\n院", Vector3(2.45, 4.3, z + 0.43), 0.0145, Color("#fff3d6"))
	neon([Vector3(2.08, 3.0, z + 0.43), Vector3(2.08, 6.05, z + 0.43)], "neon_a", Color("#7fe0cc"))
	neon([Vector3(2.82, 3.0, z + 0.43), Vector3(2.82, 6.05, z + 0.43)], "neon_a", Color("#7fe0cc"))
	# 雨篷：一大块往外挑，正面是字，底下一格格灯
	b(4.3, 11.3, 2.8, 3.46, z, z + 1.35, CREAM)
	b(4.22, 11.38, 2.74, 2.82, z, z + 1.42, WINE)
	b(4.22, 11.38, 3.44, 3.52, z, z + 1.42, WINE)
	b(4.42, 11.18, 2.88, 3.38, z + 1.35, z + 1.358, Color("#f6ecd0"))
	_labels.marquee = _label("河 口 电 影 院", Vector3(7.8, 3.13, z + 1.37), 0.0118, WINE)
	for i in 6:
		bx("glow", 4.8 + i * 1.12, 5.3 + i * 1.12, 2.725, 2.742, z + 0.5, z + 1.0, Color("#ffe6ad"))


## 跑马灯：雨篷边上一圈小灯泡，分两组轮着亮
func _marquee() -> void:
	var z := FACE + 1.44
	for g in 2:
		_begin()
		for i in 48:
			if i % 2 != g:
				continue
			var x := 4.3 + i * 0.1482
			for y in [2.78, 3.48]:
				ell(Vector3(x, y, z), Vector3.ONE * 0.034, Color("#ffe9b0"), 6, 4, "glow")
		_bulbs.append(part("bulbs", false))


## 手画的大海报：0 一对男女和落日，1 骑马的侠客和红月亮，2 火车和一封信，3 小孩和一条龙
func _poster(x: float, y: float, w: float, h: float, z: float, kind: int) -> void:
	b(x - w * 0.5 - 0.06, x + w * 0.5 + 0.06, y - h * 0.5 - 0.06, y + h * 0.5 + 0.06, z, z + 0.05, WOOD_D)
	var zz := z + 0.05
	var u := func(a: float, c: float) -> Vector2:
		return Vector2(x + a * w, y + c * h)
	var fl := func(poly: Array, k: int, col: Color) -> void:
		prism(poly, zz + k * 0.004, zz + k * 0.004 + 0.003, col, Transform3D.IDENTITY, "flat")
	var bg: Color = [Color("#e9a35e"), Color("#2f3f63"), Color("#c9cfb8"), Color("#e6c25a")][kind]
	f(x - w * 0.5, x + w * 0.5, y - h * 0.5, y + h * 0.5, zz - 0.004, bg)
	match kind:
		0:
			ell(Vector3(x, y + 0.12 * h, zz), Vector3(0.34 * w, 0.34 * w, 0.004), Color("#f6d27a"), 20, 4, "flat")
			# 两张侧脸对着
			fl.call([u.call(-0.5, -0.5), u.call(-0.06, -0.5), u.call(-0.1, -0.2), u.call(-0.02, -0.12), u.call(-0.05, -0.02), u.call(0.01, 0.04), u.call(-0.05, 0.12), u.call(-0.06, 0.22), u.call(-0.2, 0.32), u.call(-0.42, 0.3), u.call(-0.5, 0.1)], 1, Color("#8c3f3a"))
			fl.call([u.call(0.5, -0.5), u.call(0.1, -0.5), u.call(0.12, -0.24), u.call(0.05, -0.17), u.call(0.08, -0.08), u.call(0.03, -0.03), u.call(0.08, 0.05), u.call(0.1, 0.16), u.call(0.24, 0.24), u.call(0.42, 0.2), u.call(0.5, 0.0)], 2, Color("#c4685a"))
			fl.call([u.call(-0.5, 0.12), u.call(-0.36, 0.1), u.call(-0.22, 0.2), u.call(-0.06, 0.2), u.call(-0.16, 0.36), u.call(-0.4, 0.36), u.call(-0.5, 0.26)], 3, Color("#2b2028"))
			fl.call([u.call(0.5, -0.4), u.call(0.34, -0.3), u.call(0.28, 0.0), u.call(0.12, 0.15), u.call(0.24, 0.3), u.call(0.44, 0.28), u.call(0.5, 0.1)], 4, Color("#3a2028"))
		1:
			ell(Vector3(x + 0.12 * w, y + 0.2 * h, zz), Vector3(0.24 * w, 0.24 * w, 0.004), Color("#d9583e"), 20, 4, "flat")
			fl.call([u.call(-0.5, -0.5), u.call(0.5, -0.5), u.call(0.5, -0.2), u.call(0.3, -0.05), u.call(0.12, -0.22), u.call(-0.12, -0.02), u.call(-0.3, -0.2), u.call(-0.5, -0.08)], 1, Color("#1d2438"))
			# 马和人
			fl.call([u.call(-0.28, -0.3), u.call(-0.24, -0.1), u.call(-0.05, -0.08), u.call(0.12, -0.08), u.call(0.24, 0.05), u.call(0.34, 0.02), u.call(0.3, -0.04), u.call(0.2, -0.12), u.call(0.2, -0.32), u.call(0.15, -0.32), u.call(0.12, -0.18), u.call(-0.16, -0.18), u.call(-0.22, -0.34)], 2, Color("#efe6d2"))
			fl.call([u.call(-0.1, -0.12), u.call(0.08, -0.12), u.call(0.05, 0.1), u.call(0.1, 0.14), u.call(-0.04, 0.24), u.call(-0.12, 0.12), u.call(-0.34, 0.04), u.call(-0.12, 0.04)], 3, Color("#c8382e"))
			fl.call([u.call(0.02, 0.1), u.call(0.36, 0.38), u.call(0.38, 0.36), u.call(0.05, 0.08)], 4, Color("#f6e7b8"))
		2:
			fl.call([u.call(-0.5, -0.5), u.call(0.5, -0.5), u.call(0.5, -0.32), u.call(-0.5, -0.24)], 1, Color("#5d7a5e"))
			fl.call([u.call(-0.5, -0.24), u.call(0.12, -0.3), u.call(0.24, -0.2), u.call(0.24, 0.0), u.call(0.12, 0.06), u.call(-0.5, 0.16)], 2, Color("#2f6b56"))
			fl.call([u.call(-0.5, 0.0), u.call(0.14, -0.08), u.call(0.14, -0.02), u.call(-0.5, 0.08)], 3, Color("#f3cf7a"))
			for k in 3:
				ell(Vector3(x + (0.1 - k * 0.18) * w, y + (0.2 + k * 0.08) * h, zz + 0.008), Vector3(0.12 + k * 0.03, 0.09 + k * 0.03, 0.003) * w, Color("#f3ecd9"), 12, 4, "flat")
			fl.call([u.call(0.02, -0.46), u.call(0.42, -0.4), u.call(0.38, -0.2), u.call(-0.02, -0.26)], 5, Color("#fbf3dc"))
			fl.call([u.call(0.02, -0.25), u.call(0.2, -0.36), u.call(0.36, -0.2)], 6, Color("#d9485f"))
		_:
			fl.call([u.call(-0.5, 0.0), u.call(-0.3, 0.24), u.call(-0.05, 0.08), u.call(0.15, 0.26), u.call(0.42, 0.18), u.call(0.46, 0.34), u.call(0.2, 0.42), u.call(-0.05, 0.24), u.call(-0.3, 0.42), u.call(-0.5, 0.2)], 1, Color("#2e8b7a"))
			fl.call([u.call(-0.5, -0.5), u.call(0.5, -0.5), u.call(0.5, -0.36), u.call(-0.5, -0.3)], 2, Color("#c8382e"))
			ell(Vector3(x, y - 0.1 * h, zz + 0.01), Vector3(0.17 * w, 0.17 * w, 0.004), Color("#f3cfae"), 14, 4, "flat")
			fl.call([u.call(-0.18, -0.08), u.call(0.18, -0.08), u.call(0.12, 0.05), u.call(-0.12, 0.05)], 4, Color("#2b2028"))
			fl.call([u.call(-0.2, -0.5), u.call(0.2, -0.5), u.call(0.12, -0.24), u.call(-0.12, -0.24)], 5, Color("#d9583e"))
	# 片名：三块字色条，远看是美术字
	for k in 3:
		r(Vector3(x + (k - 1) * 0.2 * w, y - 0.41 * h, zz + 0.034), Vector3(0.15 * w, 0.09 * h, 0.004), 0.0, 0.0, 0.08 * (k - 1), Color("#fff3d6"), "flat")


func _posters() -> void:
	_poster(3.55, 1.9, 1.15, 1.75, FACE + 0.02, 0)
	b(2.86, 4.2, 2.86, 2.94, FACE, FACE + 0.3, WINE)
	# 路边一溜玻璃橱窗，三张
	b(0.35, 0.45, 0.0, 2.5, -1.75, -1.65, IRON)
	for i in 1:
		_poster(1.55, 1.65, 1.1, 1.55, -2.4, 1)
	for x in [1.0, 2.1]:
		pole(Vector3(x, 0.0, -2.42), 0.03, 0.9, IRON, 0.03, 6)
	b(0.92, 2.18, 2.5, 2.58, -2.5, -2.2, TEAL)
	_poster(14.05, 1.72, 1.05, 1.5, -2.35, 2)
	_poster(15.35, 1.72, 1.05, 1.5, -2.35, 3)
	for x in [13.5, 14.7, 15.9]:
		pole(Vector3(x, 0.0, -2.36), 0.035, 2.55, IRON, 0.035, 6)
	b(13.42, 15.98, 2.55, 2.63, -2.5, -2.1, TEAL)
	_label("下 期 预 告", Vector3(14.7, 0.72, -2.28), 0.0045, WINE)
	b(13.55, 15.85, 0.6, 0.84, -2.36, -2.3, CREAM)


func _street_bits() -> void:
	# 卖瓜子汽水的推车
	b(12.35, 13.35, 0.42, 0.95, -1.75, -1.1, Color("#5d8f7e"))
	b(12.3, 13.4, 0.95, 1.0, -1.8, -1.05, WOOD_L)
	for x in [12.55, 13.15]:
		prism(arc(x, 0.2, 0.2, 0.2, 14, 0.0, TAU - 0.4), -1.12, -1.06, IRON)
	for i in 6:
		lathe(Vector3(12.42 + i * 0.09, 1.0, -1.6), [[0.03, 0.0], [0.034, 0.13], [0.014, 0.2], [0.016, 0.24]], [Color("#e98a3c"), Color("#7fb06a"), Color("#c9d6d2")][i % 3], 7)
	for i in 8:
		lathe(Vector3(13.0 + (i % 4) * 0.09, 1.0 + (i / 4) * 0.0, -1.3 - (i / 4) * 0.14), [[0.012, 0.0], [0.045, 0.12]], Color("#efe6d2"), 7)
	awning(12.15, 13.55, 1.95, -1.9, -0.95, 0.2, [Color("#d9485f"), PAPER_C], 0.2)
	for x in [12.32, 13.38]:
		rod([Vector3(x, 1.0, -1.75), Vector3(x, 2.1, -1.78)], 0.016, IRON, 5)
	# 自行车一排，锁在栏杆上
	for i in 2:
		prop("bicycle", Vector3(3.1 + i * 0.62, 0.0, -1.65 - 0.15 * i), 0.18)
	prop("trash_bins", Vector3(16.35, 0.0, -2.2), 0.0)
	globe_lamp(Vector3(16.75, 0.0, -1.5), 3.2)
	_tree(Vector3(-0.6, 0.0, -3.2), 1.4, "huai")


# ---------------------------------------------------------------- 旱冰场

func _rink() -> void:
	# 水磨石地面，青梅两色大方格；三面矮墙，后墙画着浪和星星
	bx("terrazzo", RINK_L, RINK_R, -0.02, 0.02, RINK_B, -0.95)
	for i in 13:
		for j in 5:
			if (i + j) % 2 == 0:
				f3(RINK_L + 0.05 + i * 1.19, -6.95 + j * 1.19, 1.19, Color("#d98a8f") if (i + j) % 4 == 0 else Color("#8fbdb0"))
	bx("rinkwall", RINK_L - 0.2, RINK_R + 0.2, 0.0, 4.3, RINK_B - 0.3, RINK_B)
	var z := RINK_B
	for i in 9:
		for k in 3:
			prism(arc(18.0 + i * 1.75, 0.02, 1.0 - k * 0.3, 1.15 - k * 0.32, 10), z + 0.01 + k * 0.006 + 0.003 * (i % 2), z + 0.014 + k * 0.006 + 0.003 * (i % 2), [Color("#efe6d2"), Color("#d9485f"), Color("#f0b85a")][k], Transform3D.IDENTITY, "flat")
	for i in 12:
		_star(Vector2(18.2 + i * 1.28, 2.1 + 0.5 * sin(i * 2.2)), 0.16 + 0.07 * (i % 3), z + 0.02, Color("#f6d98a") if i % 2 else Color("#efe6d2"))
	# 旱 冰 场：霓虹招牌挂在后墙上头
	b(21.6, 28.2, 2.95, 3.9, z + 0.02, z + 0.12, Color("#1f2a3a"))
	_labels.rink = _label("旱 冰 场", Vector3(24.9, 3.42, z + 0.16), 0.0165, Color("#ffd3de"))
	neon([Vector3(21.7, 3.05, z + 0.16), Vector3(28.1, 3.05, z + 0.16), Vector3(28.1, 3.8, z + 0.16), Vector3(21.7, 3.8, z + 0.16), Vector3(21.7, 3.05, z + 0.16)], "neon_b", Color("#ff9ab8"), 0.028)
	# 棚顶：几道桁架，铁皮瓦，敞着前头
	for x in [RINK_L + 0.1, 21.15, 28.65, RINK_R - 0.1]:   # 让开招牌（21.6..28.2）
		pole(Vector3(x, 0.0, -1.15), 0.075, 4.3, TEAL, 0.075, 8)
		b(x - 0.05, x + 0.05, 4.3, 4.42, RINK_B, -0.9, TEAL)
		b(x - 0.05, x + 0.05, 3.86, 3.94, RINK_B, -0.9, TEAL)
		for k in 6:
			rod([Vector3(x, 3.9, -1.1 - k * 1.0), Vector3(x, 4.36, -1.6 - k * 1.0), Vector3(x, 3.9, -2.1 - k * 1.0)], 0.022, TEAL, 5)
	bx(ns("iron"), RINK_L - 0.4, RINK_R + 0.4, 4.42, 4.5, RINK_B - 0.4, -0.6)
	b(RINK_L - 0.4, RINK_R + 0.4, 4.3, 4.6, -0.66, -0.58, WINE)
	light_string(Vector3(RINK_L + 0.1, 4.2, -1.1), Vector3(21.15, 4.2, -1.1), 0.3, 12, ["#ffd98a", "#ff9a9a", "#a8e0cc"])
	light_string(Vector3(21.15, 4.2, -1.1), Vector3(28.65, 4.2, -1.1), 0.3, 12, ["#ffd98a", "#ff9a9a", "#a8e0cc"])
	light_string(Vector3(28.65, 4.2, -1.1), Vector3(RINK_R - 0.1, 4.2, -1.1), 0.3, 12, ["#ffd98a", "#ff9a9a", "#a8e0cc"])
	# 栏杆：场子前沿一道，漆成梅色，扶手磨掉了漆；中间留一个口子
	for p in [[20.5, 25.4], [26.6, RINK_R - 0.1]]:
		b(p[0], p[1], 0.98, 1.06, -0.98, -0.88, Color("#d9d2c2"))
		b(p[0], p[1], 0.5, 0.55, -0.95, -0.91, WINE)
		var n := int((float(p[1]) - float(p[0])) / 0.6)
		for i in n + 1:
			var x := lerpf(p[0], p[1], float(i) / n)
			b(x - 0.025, x + 0.025, 0.0, 0.98, -0.955, -0.905, WINE)
	# 租鞋柜台：后头架子上一格一双
	b(17.35, 20.1, 0.0, 0.92, -1.75, -1.2, Color("#c98f3e"))
	b(17.3, 20.15, 0.92, 0.99, -1.8, -1.12, WOOD_L)
	prop("cash_register", Vector3(19.7, 0.99, -1.48), -0.12, 0.85)
	for i in 5:
		f(17.45 + i * 0.53, 17.9 + i * 0.53, 0.12, 0.8, -1.2, Color("#b5792e"))
	b(17.35, 20.1, 0.0, 2.55, -2.95, -2.85, WOOD)
	for j in 4:
		b(17.35, 20.1, 0.98 + j * 0.5, 1.02 + j * 0.5, -2.85, -2.45, WOOD_L)
		for i in 6:
			if (i * 3 + j) % 7 == 0:
				continue
			_skate(Vector3(17.6 + i * 0.44, 1.02 + j * 0.5, -2.62), [Color("#efe6d2"), Color("#d9485f"), Color("#3f8a78"), Color("#3a3f4c")][(i + j) % 4])
	for x in [17.35, 20.1]:
		b(x - 0.03, x + 0.03, 0.0, 2.6, -2.95, -2.4, WOOD)
	b(17.9, 19.6, 2.68, 3.08, -2.6, -2.54, WINE)
	_label("租 鞋", Vector3(18.75, 2.88, -2.52), 0.0072, Color("#fff3d6"))
	_skate(Vector3(18.2, 0.99, -1.4), Color("#efe6d2"))
	_skate(Vector3(18.38, 0.99, -1.4), Color("#efe6d2"))
	bystander(Vector3(19.2, 0.0, -2.1), 1.85, Color("#c9a25a"), Color("#3a3f4c"))
	# 换鞋的长凳、底下扔着的鞋
	bench(27.8, 29.6, -0.55, 0.38, WOOD_L, 0.12)
	for x in [28.0, 28.16, 29.0, 29.2]:
		b(x, x + 0.1, 0.0, 0.08, -0.5, -0.26, Color("#4a4d5e") if x < 28.5 else Color("#8c5a52"))
	# 两只大音箱
	for x in [21.0, 29.0]:
		b(x - 0.4, x + 0.4, 0.0, 1.5, z + 0.1, z + 0.75, Color("#26242a"))
		for p in [[0.45, 0.28], [1.1, 0.2]]:
			prism(arc(x, p[0], p[1], p[1], 16, 0.0, TAU - 0.38), z + 0.75, z + 0.77, Color("#4a474f"), Transform3D.IDENTITY, "flat")
			prism(arc(x, p[0], float(p[1]) * 0.45, float(p[1]) * 0.45, 12, 0.0, TAU - 0.5), z + 0.77, z + 0.78, Color("#8a8690"), Transform3D.IDENTITY, "flat")
	# 镜面球：转着
	rod([Vector3(30.2, 4.4, -3.6), Vector3(30.2, 3.75, -3.6)], 0.012, IRON, 4)
	nested(func() -> void:
		ell(Vector3.ZERO, Vector3.ONE * 0.34, Color("#8fa6b8"), 16, 10)
		for j in 7:
			for i in 14:
				var t := PI * (j + 1) / 8.0
				var a := TAU * i / 14.0 + 0.2 * j
				if (i * 3 + j * 5) % 4 < 2:
					var d := Vector3(sin(t) * cos(a), cos(t), sin(t) * sin(a))
					ell(d * 0.335, Vector3.ONE * 0.034, [Color("#ffffff"), Color("#ffd3de"), Color("#c4f0e4")][(i + j) % 3], 5, 3, "flat")
		_spins.append([part("ball", false, Vector3(30.2, 3.42, -3.6)), Vector3.UP, 0.9]))


## 地上一块方格
func f3(x: float, z: float, w: float, col: Color) -> void:
	bx("flat", x, x + w, 0.02, 0.024, z, z + w, col)


func _star(c: Vector2, rad: float, z: float, col: Color) -> void:
	var p: Array = []
	for i in 10:
		var a := PI * 0.5 + TAU * i / 10.0
		p.append(c + Vector2(cos(a), sin(a)) * (rad if i % 2 == 0 else rad * 0.42))
	prism(p, z, z + 0.006, col, Transform3D.IDENTITY, "flat")


## 四个轮子的旱冰鞋，脚尖朝镜头
func _skate(at: Vector3, col: Color) -> void:
	b(at.x - 0.05, at.x + 0.05, at.y + 0.08, at.y + 0.17, at.z - 0.1, at.z + 0.12, col)
	b(at.x - 0.045, at.x + 0.045, at.y + 0.17, at.y + 0.3, at.z - 0.1, at.z + 0.0, col)
	b(at.x - 0.055, at.x + 0.055, at.y + 0.06, at.y + 0.08, at.z - 0.11, at.z + 0.13, IRON)
	for sx in [-0.045, 0.045]:
		for sz in [-0.06, 0.08]:
			ell(at + Vector3(sx, 0.032, sz), Vector3(0.022, 0.032, 0.032), Color("#d9583e"), 7, 5)


## 场子里转圈的人
func _people() -> void:
	var cols := [["#d9485f", "#2f3a4c"], ["#efe6d2", "#4a5a78"], ["#e6b84a", "#3a3f4c"], ["#4f8f80", "#4d443c"], ["#8a6a9a", "#2f3a4c"], ["#5a86b8", "#efe6d2"]]
	for i in 6:
		_begin()
		bystander(Vector3(0, 0.09, 0), 1.2 if i == 3 else 1.8, Color(str(cols[i][0])), Color(str(cols[i][1])), Color("#2c2629"), i % 3 == 0)
		for s in [-0.08, 0.08]:
			b(s - 0.05, s + 0.05, 0.05, 0.16, -0.12, 0.12, PAPER_C)
			for q in [-0.07, 0.07]:
				ell(Vector3(s, 0.03, q), Vector3(0.05, 0.03, 0.03), Color("#d9583e"), 6, 4)
		var n := Node3D.new()
		add_child(n)
		_commit(n, true)
		_skaters.append([n, Vector3(24.8, 0.02, -4.1), 5.6 - 0.45 * (i % 3), 1.9 - 0.3 * (i % 2), 0.42 + 0.05 * (i % 3), TAU * i / 6.0])
	_begin()
	bystander(Vector3(9.6, 0.1, -2.05), 1.9, Color("#8c5f4c"), Color("#3a3f4c"))
	bystander(Vector3(6.05, 0.1, -2.15), 1.78, Color("#b5566a"), Color("#4d443c"), Color("#2c2629"), true)
	bystander(Vector3(5.5, 0.1, -2.1), 1.9, Color("#54705f"), Color("#45536a"))
	bystander(Vector3(31.2, 0.0, -1.35), 1.85, Color("#b59d78"), Color("#3a3f4c"))
	part("crowd")


func tick(delta: float, cam_x: float) -> void:
	super.tick(delta, cam_x)
	_run_t += delta
	for s in _skaters:
		var a := _run_t * float(s[4]) + float(s[5])
		var n: Node3D = s[0]
		n.position = (s[1] as Vector3) + Vector3(cos(a) * float(s[2]), 0, sin(a) * float(s[3]))
		# 脸朝着往前滑的方向，身子往圈里歪一点
		n.rotation.y = atan2(-sin(a) * float(s[2]), cos(a) * float(s[3]))
		n.rotation.z = 0.1
	for e: Array in _spots:   # 一圈走完正好接上，两份挨着摆
		var span: float = e[1]
		(e[0] as Node3D).position.x = fposmod(_run_t * 0.5 * signf(span), absf(span))
	var k := int(_run_t * 2.5) % 2
	for i in _bulbs.size():
		(_bulbs[i] as Node3D).visible = i == k


func set_look(p_look: String) -> void:
	super.set_look(p_look)
	if _labels.has("marquee"):
		(_labels.marquee as Label3D).text = {"childhood": "河 口 电 影 院", "teen": "河 口 电 影 院", "young": "通 宵 三 部 连 放", "middle": "河 口 影 城", "old": "河 口 老 电 影 院"}.get(p_look, "河 口 电 影 院")


func _far() -> void:
	for i in 9:
		var x := -6.0 + i * 5.4
		var h := 6.0 + 2.4 * ((i * 5) % 3)
		bx("plaster_far", x, x + 4.6, 0.0, h, -26.0, -20.0)
		for j in 4:
			for k in int(h / 2.4):
				bx("glass_far", x + 0.4 + j * 1.05, x + 1.0 + j * 1.05, 0.9 + k * 2.4, 2.1 + k * 2.4, -20.0, -19.95, Color(_rng.randf(), _rng.randf(), _rng.randf()))


func _season() -> void:
	_begin()
	for i in 6:
		prop("bloom_gold" if i % 2 else "bloom_violet", Vector3(11.75 + (i % 3) * 0.24 - 0.6, 0.0, -1.75 - 0.2 * (i / 3)), 0.4 * i, 0.9)
	_season_nodes.append([part("flowers"), ["spring", "summer"]])


## 夜里自己亮的东西：招牌、大厅、窗口、一圈跑马灯，还有它们拖在湿地上的倒影；旱冰场里镜面球打出来的光点
func _night() -> void:
	var z := FACE
	var g := Glow.new()
	var warm := Color(1.0, 0.72, 0.38)
	g.panel(4.42, 11.18, 2.88, 3.38, z + 1.362, Color(1.0, 0.84, 0.56), 0.78)
	g.soft(Vector3(7.8, 3.13, z + 1.3), 5.2, warm, 0.34)
	for i in 6:
		g.panel(4.8 + i * 1.12, 5.3 + i * 1.12, 2.2, 2.72, z + 0.6, warm, 0.10)
	g.panel(4.9, 10.7, 0.3, 2.72, -7.36, Color(1.0, 0.64, 0.30), 0.62)
	g.panel(4.95, 10.65, 0.34, 2.68, z - 0.16, Color(1.0, 0.66, 0.36), 0.20)
	g.soft(Vector3(7.8, 2.0, -6.0), 3.0, Color(1.0, 0.76, 0.44), 0.5)
	for i in 24:   # 跑马灯一圈的光晕，灯自己还是轮着亮
		for y in [2.78, 3.48]:
			g.soft(Vector3(4.45 + i * 0.2965, y, z + 1.47), 0.13, Color(1.0, 0.78, 0.40), 0.8)
	g.panel(2.06, 2.84, 3.0, 6.05, z + 0.405, Color(0.92, 0.16, 0.20), 0.62)
	g.soft(Vector3(2.45, 4.5, z + 0.36), 2.6, Color(0.95, 0.20, 0.24), 0.30)
	g.panel(11.75, 12.95, 1.0, 2.05, z - 0.76, Color(1.0, 0.70, 0.36), 0.62)
	g.panel(11.8, 12.9, 2.2, 2.56, z + 0.062, Color(0.16, 0.62, 0.56), 0.6)
	# 倒影：便道上一块，马路上几道长的
	g.pool(Vector3(7.8, 0.012, 0), 3.6, -1.7, 1.45, warm, 0.34)
	for e: Array in [[7.8, 3.2, warm, 0.50], [5.0, 0.7, Color(1.0, 0.80, 0.5), 0.5], [10.6, 0.7, Color(1.0, 0.80, 0.5), 0.5], [2.45, 0.55, Color(1.0, 0.16, 0.22), 0.8], [12.4, 0.5, Color(1.0, 0.70, 0.38), 0.55], [16.75, 0.5, Color(1.0, 0.80, 0.55), 0.6], [21.6, 1.8, Color(1.0, 0.25, 0.60), 0.5], [28.8, 1.8, Color(0.16, 0.72, 0.80), 0.5]]:
		g.pool(Vector3(e[0], -0.055, 0), e[1], 1.95, 6.4, e[2], e[3])
	# 旱冰场的地：两种颜色各占一头
	g.pool(Vector3(20.8, 0.03, 0), 2.6, RINK_B + 0.1, -1.0, Color(1.0, 0.20, 0.56), 0.5)
	g.pool(Vector3(29.4, 0.03, 0), 2.6, RINK_B + 0.1, -1.0, Color(0.10, 0.70, 0.80), 0.5)
	g.panel(21.7, 28.1, 3.05, 3.8, RINK_B + 0.13, Color(0.62, 0.10, 0.34), 0.5)
	g.soft(Vector3(24.9, 3.42, RINK_B + 0.3), 4.2, Color(1.0, 0.24, 0.54), 0.30)
	g.soft(Vector3(30.2, 3.42, -3.2), 1.5, Color(0.80, 0.90, 1.0), 0.4)
	add_child(g.mesh())
	# 镜面球的光点：墙上一层、地上一层，各往一边走
	for layer in 2:
		var n := Node3D.new()
		n.name = "spots_%d" % layer
		add_child(n)
		var span := RINK_R - RINK_L
		var s := Glow.new()
		for i in 34:
			var x := RINK_L + span * fposmod(i * 0.6180, 1.0)
			var col: Color = [Color(0.80, 0.86, 1.0), Color(1.0, 0.62, 0.80), Color(0.60, 1.0, 0.94)][i % 3]
			for k in 2:
				if layer == 0:
					s.disc(Vector3(x - k * span, 0.7 + 3.3 * fposmod(i * 0.377, 1.0), RINK_B + 0.16), 0.07 + 0.03 * (i % 3), col, 0.5)
				else:
					s.pool(Vector3(x - k * span, 0.035, 0), 0.10, -6.8 + 5.6 * fposmod(i * 0.377, 1.0), -6.5 + 5.6 * fposmod(i * 0.377, 1.0), col, 0.9)
		var mi := s.mesh()
		(mi.material_override as ShaderMaterial).set_shader_parameter("keep_x", Vector2(RINK_L, RINK_R))
		n.add_child(mi)
		_spots.append([n, span * (1.0 if layer == 0 else -1.0)])


## 夜里天上的月光收掉大半：招牌底下才亮
func air(st: Node) -> void:
	st.sun.light_energy *= 1.0 - 0.75 * st.night
	st.env.ambient_light_color = (st.env.ambient_light_color as Color).lerp(Color("#1c1a3e"), 0.35 * st.night)


func _lights() -> void:
	# 影院：主灯只有雨篷底下这一盏，人站在光里；海报、窗口、推车各有一小团，别的都黑着
	_flood(Vector3(7.8, 2.95, 1.1), Color(1.0, 0.80, 0.50), 5.4, 1.6)
	_add_lamp(Vector3(3.5, 3.0, -2.2), Color(1.0, 0.72, 0.42), 2.7, 1.3)
	_add_lamp(Vector3(12.6, 2.0, -1.6), Color(1.0, 0.74, 0.42), 2.5, 1.3)
	_add_lamp(Vector3(14.7, 2.5, -1.9), Color(0.62, 0.52, 0.42), 2.6, 1.1)
	_add_lamp(Vector3(18.7, 2.6, -1.4), Color(1.0, 0.78, 0.48), 3.0, 1.4, 0.4)
	# 旱冰场：品红、青两盏对着打，当中留一块黑，栏杆边上一盏照脸
	_add_lamp(Vector3(21.2, 2.7, -4.4), Color(1.0, 0.31, 0.63), 5.6, 1.7, 0.3)
	_add_lamp(Vector3(29.6, 2.7, -4.4), Color(0.18, 0.80, 0.86), 5.6, 1.7, 0.3)
	_flood(Vector3(24.4, 2.9, 1.0), Color(1.0, 0.70, 0.58), 4.6, 1.3)
	_flood(Vector3(29.8, 2.9, 1.0), Color(0.72, 0.80, 0.86), 3.8, 1.1)
	for l in lamps:
		(l[0] as OmniLight3D).light_cull_mask = ~DIM_LAYER
	(_mat("glass_far") as ShaderMaterial).set_shader_parameter("lit_chance", 0.65)
