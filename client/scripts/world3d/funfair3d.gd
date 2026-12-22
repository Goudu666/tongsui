extends "res://scripts/world3d/place3d.gd"
## 游乐场（content/maps/funfair.yaml，宽 34 米）。
##   0..12 栏杆外头（票价牌、售票亭，隔着铁栏杆看得见里头）、12..34 摩天轮底下（转马、棉花糖、上轮的台子、慢慢转的大轮子）。

const W := 34.0
const ZF := 1.0
const CREAM := Color("#f3e7c9")
const ROSE := Color("#d9485f")
const TEAL := Color("#2e8b7a")
const GOLD := Color("#e6b84a")
const BLUE := Color("#5a86b8")
const WHEEL := Vector3(26.0, 5.5, -17.0)
const WHEEL_R := 4.5
const MERRY := Vector3(16.6, 0.0, -4.4)

var _wheel: Node3D
var _cabins: Array = []
var _horses: Array = []   ## [Node3D, 起手]
var _merry: Node3D
var _ride_t := 0.0


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 601
	look = p_look
	_base_mats()
	extra_mats.merge({
		"slab": [2, "#c9b79a", "#a08d70", Vector2(0.6, 0.6), 0.9, 0.7, 0.3, 0.12, 0.0],
		"lawn": [6, "#7d9b5c", "#000000", Vector2.ONE, 0.95, 0.8, 0.0, 0.1, 0.0],
	})
	open_dry.append(_dry_lo.size())
	_dry(Vector3(MERRY.x - 2.5, -0.05, MERRY.z - 2.5), Vector3(MERRY.x + 2.5, 3.4, MERRY.z + 2.5))
	_begin()
	_ground()
	_fence()
	part("gate")
	_begin()
	_merry_fixed()
	part("merry_base")
	_merry_round()
	_begin()
	_booths()
	_platform()
	part("booths")
	_begin()
	_wheel_frame()
	part("wheel_frame")
	_big_wheel()
	_begin()
	_far()
	part("far", false)
	_begin()
	crowd(12.8, 14.0, -2.6, 2, 0.3)
	crowd(19.8, 23.0, -4.4, 5, 0.8)
	crowd(28.6, 33.5, -4.8, 6, 0.8)
	part("crowd", false)
	_lights()
	set_look(look)
	_props_in(["winter"], [["snow_heap", Vector3(4.9, 0, -0.9), 0.0, 0.7], ["snowman", Vector3(23.6, 0, -1.7), -0.1, 1.0]], [[1.2, 9.0, 0.7], [28.0, 24.4, 0.75]])
	set_season(season)


func _ground() -> void:
	bx("slab", -6.0, W + 6.0, -0.06, 0.0, -7.5, ZF)
	bx("lawn", -8.0, W + 8.0, -0.1, -0.03, -30.0, -7.5)
	bx("brick_grey", -6.0, W + 6.0, -1.3, -0.06, -2.0, ZF - 0.02)
	for i in 40:
		bc("flat", Vector3(_rng.randf_range(0.5, W - 0.5), 0.004, _rng.randf_range(-1.2, 0.8)), Vector3(0.06, 0.004, 0.05), _rng.randf() * TAU, 0.0, [ROSE, GOLD, CREAM, TEAL][i % 4])


# ---------------------------------------------------------------- 大门、栏杆

func _fence() -> void:
	# 栏杆：一人半高，刷成青的，尖头；栏杆外头地上磨出一条道
	for p in [[-6.0, 5.2], [8.9, 12.4]]:
		var n := int((float(p[1]) - float(p[0])) / 0.17)
		for i in n + 1:
			var x := lerpf(p[0], p[1], float(i) / n)
			rod([Vector3(x, 0.1, -2.0), Vector3(x, 1.95, -2.0)], 0.016, TEAL, 5)
			prism([Vector2(x - 0.032, 1.95), Vector2(x, 2.1), Vector2(x + 0.032, 1.95)], -2.012, -1.988, CREAM, Transform3D.IDENTITY, "flat")
		for y in [0.22, 1.7]:
			b(p[0], p[1], y, y + 0.045, -2.02, -1.98, TEAL)
		b(p[0], p[1], 0.0, 0.12, -2.12, -1.88, Color("#a89c86"))
	# 大门：两座小塔楼夹着一道彩拱，拱上一圈灯泡
	for x in [5.65, 8.45]:
		b(x - 0.42, x + 0.42, 0.0, 2.6, -2.5, -1.7, CREAM)
		b(x - 0.48, x + 0.48, 0.0, 0.3, -2.56, -1.64, ROSE)
		b(x - 0.5, x + 0.5, 2.6, 2.74, -2.58, -1.62, GOLD)
		lathe(Vector3(x, 2.74, -2.1), [[0.56, 0.0], [0.5, 0.1], [0.12, 0.95], [0.05, 1.15], [0.0, 1.2]], TEAL if x < 7.0 else ROSE, 14)
		rod([Vector3(x, 3.9, -2.1), Vector3(x, 4.3, -2.1)], 0.015, IRON, 4)
		prism([Vector2(x, 4.3), Vector2(x + 0.34, 4.2), Vector2(x, 4.08)], -2.11, -2.09, GOLD)
		for k in 3:
			f(x - 0.3 + k * 0.22, x - 0.14 + k * 0.22, 0.5, 2.4, -1.7, [ROSE, GOLD, TEAL][k])
	var band: Array = arc(7.05, 1.85, 1.55, 1.75, 16)
	var inner: Array = arc(7.05, 1.85, 1.05, 1.2, 16)
	inner.reverse()
	prism(band + inner, -2.2, -2.0, ROSE)
	for i in 17:
		var a := PI * i / 16.0
		ell(Vector3(7.05 + cos(a) * 1.46, 1.85 + sin(a) * 1.65, -1.97), Vector3.ONE * 0.045, Color("#fff0c4"), 7, 5, "glow")
	b(5.95, 8.15, 2.78, 3.28, -2.02, -1.94, Color("#27424c"))
	_label("河 畔 游 乐 场", Vector3(7.05, 3.03, -1.92), 0.0068, Color("#ffe2a0"))
	for i in 14:
		for y in [2.78, 3.28]:
			ell(Vector3(6.0 + i * 0.162, y, -1.93), Vector3.ONE * 0.026, Color("#fff0c4"), 6, 4, "glow")
	# 售票亭：六角顶的小木屋；边上一块票价牌
	b(9.2, 10.4, 0.0, 2.1, -1.95, -1.1, GOLD)
	for i in 4:
		f(9.24 + i * 0.3, 9.36 + i * 0.3, 0.05, 0.92, -1.1, ROSE)
	b(9.14, 10.46, 0.95, 1.02, -1.98, -0.95, CREAM)
	b(9.38, 10.22, 1.08, 1.8, -1.1, -1.08, Color("#33454c"))
	bystander(Vector3(9.8, 0.05, -1.45), 1.72, ROSE.darkened(0.1), IRON)
	awning(9.05, 10.55, 2.12, -2.0, -0.85, 0.34, [ROSE, CREAM], 0.21)
	b(9.5, 10.1, 2.32, 2.56, -0.95, -0.9, CREAM)
	_label("售 票", Vector3(9.8, 2.44, -0.885), 0.0058, ROSE)
	b(3.05, 4.55, 0.62, 2.2, -1.86, -1.8, Color("#27424c"))
	b(2.98, 4.62, 2.2, 2.3, -1.9, -1.76, GOLD)
	for x in [3.15, 4.45]:
		pole(Vector3(x, 0.0, -1.84), 0.03, 0.62, IRON, 0.03, 6)
	_label("票  价", Vector3(3.8, 2.03, -1.785), 0.0066, Color("#ffe2a0"))
	var rows := [["门票", "五毛"], ["转马", "一块"], ["碰碰车", "两块"], ["摩天轮", "三块"]]
	for i in rows.size():
		var y := 1.72 - i * 0.28
		_label(rows[i][0], Vector3(3.5, y, -1.785), 0.0052, CREAM)
		_label(rows[i][1], Vector3(4.2, y, -1.785), 0.0052, GOLD)
	# 栏杆根下一块垫脚的砖头：谁踩过
	b(1.7, 2.1, 0.0, 0.12, -1.8, -1.55, Color("#9c5546"))
	b(1.78, 2.06, 0.12, 0.23, -1.78, -1.58, Color("#a8604e"))
	# 气球摊
	_balloons(Vector3(11.5, 0.9, -1.3))
	_tree(Vector3(-0.2, 0.0, -4.2), 1.5, "huai")
	_tree(Vector3(11.6, 0.0, -6.6), 1.35, "huai")


func _balloons(at: Vector3) -> void:
	var cols := [ROSE, TEAL, GOLD, BLUE, Color("#e98a5c"), CREAM, Color("#9a74a8")]
	rod([Vector3(at.x, 0.0, at.z), Vector3(at.x, at.y + 0.3, at.z)], 0.02, WOOD, 5)
	b(at.x - 0.16, at.x + 0.16, 0.0, 0.1, at.z - 0.16, at.z + 0.16, Color("#77726a"))
	nested(func() -> void:
		for i in 13:
			var a := i * 2.399
			var rr := 0.16 * sqrt(float(i))
			var p := Vector3(cos(a) * rr, 1.35 + sin(a) * rr * 0.8, 0.14 * sin(i * 1.7))
			rod([Vector3(0, 0.3, 0), p + Vector3(0, -0.2, 0)], 0.004, Color("#8a8070"), 3)
			ell(p, Vector3(0.16, 0.2, 0.16), cols[i % cols.size()], 12, 8)
			ell(p + Vector3(-0.05, 0.08, 0.13), Vector3(0.028, 0.045, 0.02), Color("#ffffff"), 6, 4, "flat")
		hang(at, 0.9, 0.07))


# ---------------------------------------------------------------- 转马

func _merry_fixed() -> void:
	# 台座：三圈，前沿画着菱形
	lathe(MERRY, [[2.55, 0.0], [2.55, 0.16], [2.42, 0.18], [2.42, 0.3], [0.0, 0.3]], CREAM, 28)
	for i in 28:
		var a := TAU * i / 28.0
		if sin(a) > -0.2:
			bc("flat", MERRY + Vector3(cos(a) * 2.56, 0.08, sin(a) * 2.56), Vector3(0.24, 0.1, 0.006), PI * 0.5 - a, 0.0, [ROSE, TEAL, GOLD][i % 3])


func _merry_round() -> void:
	_merry = Node3D.new()
	_merry.position = MERRY + Vector3(0, 0.3, 0)
	add_child(_merry)
	_begin()
	# 中柱：八面，嵌着镜子和画
	for i in 8:
		var a := TAU * i / 8.0
		bc("c", Vector3(cos(a) * 0.5, 1.25, sin(a) * 0.5), Vector3(0.42, 2.5, 0.06), PI * 0.5 - a, 0.0, CREAM if i % 2 else ROSE)
		bc("c", Vector3(cos(a) * 0.54, 1.35, sin(a) * 0.54), Vector3(0.27, 1.3, 0.03), PI * 0.5 - a, 0.0, Color("#a9cdd2") if i % 2 else GOLD)
	# 顶子：一瓣一瓣的伞盖，檐口挂着旗牙和灯
	var n := 20
	for i in n:
		var a0 := TAU * i / n
		var a1 := TAU * (i + 1) / n
		var col: Color = [ROSE, CREAM, TEAL, CREAM][i % 4]
		_fan(Vector3(0, 3.55, 0), Vector3(cos(a0) * 2.6, 2.6, sin(a0) * 2.6), Vector3(cos(a1) * 2.6, 2.6, sin(a1) * 2.6), col)
		var am := (a0 + a1) * 0.5
		bc("c", Vector3(cos(am) * 2.6, 2.44, sin(am) * 2.6), Vector3(0.83, 0.34, 0.04), PI * 0.5 - am, 0.0, GOLD if i % 2 else ROSE)
		bc("c", Vector3(cos(am) * 2.63, 2.44, sin(am) * 2.63), Vector3(0.3, 0.2, 0.03), PI * 0.5 - am, 0.0, CREAM)
		ell(Vector3(cos(a0) * 2.64, 2.3, sin(a0) * 2.64), Vector3.ONE * 0.05, Color("#fff0c4"), 7, 5, "glow")
		ell(Vector3(cos(a0) * 2.64, 2.62, sin(a0) * 2.64), Vector3.ONE * 0.045, Color("#fff0c4"), 7, 5, "glow")
	lathe(Vector3(0, 3.5, 0), [[0.16, 0.0], [0.2, 0.12], [0.06, 0.26], [0.0, 0.5]], GOLD, 10)
	part_in(_merry, "canopy")
	var cols := [CREAM, Color("#8c5a3c"), Color("#c9d6d8"), Color("#e8c9a4"), Color("#4a4048"), CREAM, Color("#b5806a"), Color("#d9d2c2")]
	for i in 8:
		_begin()
		_horse(cols[i], [ROSE, TEAL, GOLD, BLUE][i % 4])
		var h := Node3D.new()
		_merry.add_child(h)
		_commit(h, true)
		var a := TAU * i / 8.0
		h.position = Vector3(cos(a) * 1.85, 0.0, sin(a) * 1.85)
		h.rotation.y = -a - PI * 0.5
		_horses.append([h, i * 1.7])


func _fan(top: Vector3, p0: Vector3, p1: Vector3, col: Color) -> void:
	var st := _tool("c")
	var nn := (p1 - top).cross(p0 - top).normalized()
	if nn.y < 0.0:
		nn = -nn
	st.set_uv(Vector2.ZERO)
	for tri in [[top, p0, p1], [top, p1, p0]]:
		for v: Vector3 in tri:
			st.set_color(col)
			st.set_normal(nn)
			st.add_vertex(v)


## 一匹木马，头朝 +X；铜杆从背上穿过去
func _horse(col: Color, sad: Color) -> void:
	rod([Vector3(0, 0.0, 0), Vector3(0, 2.6, 0)], 0.022, GOLD, 6)
	ell(Vector3(0, 0.82, 0), Vector3(0.4, 0.19, 0.15), col, 12, 8)
	prism([Vector2(0.2, 0.82), Vector2(0.4, 0.78), Vector2(0.56, 1.2), Vector2(0.72, 1.2), Vector2(0.74, 1.3), Vector2(0.55, 1.42), Vector2(0.46, 1.5), Vector2(0.42, 1.38), Vector2(0.3, 1.12)], -0.075, 0.075, col)
	prism([Vector2(0.14, 0.95), Vector2(0.28, 1.14), Vector2(0.4, 1.4), Vector2(0.46, 1.42), Vector2(0.38, 1.1), Vector2(0.26, 0.94)], -0.085, 0.085, sad.darkened(0.15))
	for p in [[0.28, 0.55, 0.45, 0.34], [0.24, 0.5, 0.12, 0.3], [-0.26, 0.55, -0.42, 0.26], [-0.3, 0.5, -0.16, 0.22]]:
		rod([Vector3(p[0], 0.75, 0.07), Vector3((float(p[0]) + float(p[2])) * 0.5 + 0.06, 0.55, 0.07), Vector3(p[2], p[3], 0.07)], 0.042, col, 6)
		ell(Vector3(p[2], float(p[3]) - 0.02, 0.07), Vector3(0.055, 0.035, 0.05), IRON, 7, 5)
	rod([Vector3(-0.38, 0.88, 0), Vector3(-0.58, 0.82, 0), Vector3(-0.62, 0.52, 0)], 0.05, sad.darkened(0.15), 6)
	ell(Vector3(-0.02, 0.95, 0), Vector3(0.2, 0.09, 0.165), sad, 10, 6)
	b(0.5, 0.52, 1.18, 1.42, -0.08, 0.08, sad)
	ell(Vector3(0.6, 1.34, 0.076), Vector3(0.02, 0.022, 0.008), Color("#1f1b20"), 6, 4, "flat")


# ---------------------------------------------------------------- 摊子、上轮的台子

func _booths() -> void:
	# 棉花糖
	stall(19.9, 21.6, -1.7, [Color("#e88fa4"), CREAM], ROSE)
	lathe(Vector3(20.5, 0.8, -2.0), [[0.24, 0.0], [0.28, 0.14], [0.26, 0.14]], TIN, 14)
	for i in 5:
		var x := 20.1 + i * 0.32
		rod([Vector3(x, 0.98, -1.68), Vector3(x, 1.3, -1.68)], 0.01, WOOD_L, 4)
		for k in 3:
			ell(Vector3(x + (k - 1) * 0.07, 1.42 + (0.08 if k == 1 else 0.0), -1.68), Vector3(0.11, 0.12, 0.1), [Color("#f6b8c6"), Color("#fbf3ea"), Color("#b9dde0")][i % 3], 9, 6)
	b(20.2, 21.3, 2.56, 2.86, -1.5, -1.46, ROSE)
	_label("棉 花 糖", Vector3(20.75, 2.71, -1.445), 0.0056, Color("#fff3d6"))
	# 打气枪：一墙气球
	stall(30.2, 32.8, -1.9, [BLUE, CREAM], Color("#3c5a86"))
	b(30.3, 32.7, 0.9, 2.3, -3.12, -3.06, Color("#27424c"))
	for j in 4:
		for i in 8:
			if (i * 5 + j * 3) % 7 != 0:
				ell(Vector3(30.5 + i * 0.29, 1.08 + j * 0.33, -3.02), Vector3(0.1, 0.12, 0.06), [ROSE, GOLD, TEAL, Color("#e98a5c")][(i + j) % 4], 9, 6)
	for x in [30.9, 32.0]:
		rod([Vector3(x, 0.86, -1.95), Vector3(x + 0.5, 0.92, -2.05)], 0.02, IRON, 5)
		r(Vector3(x - 0.06, 0.85, -1.94), Vector3(0.24, 0.08, 0.04), 0.1, 0.0, 0.1, WOOD)
	for i in 3:
		_bear(Vector3(30.55 + i * 0.95, 2.62, -1.95), [Color("#a8784e"), Color("#e8c9a4"), Color("#d98a9a")][i])
	globe_lamp(Vector3(12.75, 0.0, -1.7), 3.2)
	globe_lamp(Vector3(28.6, 0.0, -1.9), 3.2)
	for p in [[22.4, 23.6], [33.0, 34.2]]:
		for i in 4:
			b(p[0], p[1], 0.42, 0.45, -1.72 + i * 0.09, -1.66 + i * 0.09, TEAL)
			b(p[0], p[1], 0.55 + i * 0.1, 0.62 + i * 0.1, -1.8, -1.77, TEAL)
		for x in [float(p[0]) + 0.08, float(p[1]) - 0.08]:
			b(x - 0.02, x + 0.02, 0.0, 0.98, -1.79, -1.75, IRON)
			b(x - 0.02, x + 0.02, 0.0, 0.42, -1.45, -1.41, IRON)


func _bear(at: Vector3, c: Color) -> void:
	ell(at + Vector3(0, 0.0, 0), Vector3(0.13, 0.15, 0.11), c, 10, 7)
	ell(at + Vector3(0, 0.23, 0.01), Vector3(0.115, 0.105, 0.1), c, 10, 7)
	for s in [-1.0, 1.0]:
		ell(at + Vector3(s * 0.085, 0.32, 0), Vector3(0.04, 0.04, 0.025), c.darkened(0.1), 7, 5)
		ell(at + Vector3(s * 0.12, 0.02, 0.05), Vector3(0.05, 0.08, 0.05), c.darkened(0.06), 7, 5)
		ell(at + Vector3(s * 0.04, 0.25, 0.1), Vector3(0.012, 0.014, 0.008), Color("#1f1b20"), 5, 4, "flat")
	ell(at + Vector3(0, 0.205, 0.1), Vector3(0.04, 0.03, 0.02), CREAM, 7, 5)


func _platform() -> void:
	# 上摩天轮的台子：三级木台阶、铁链子拦着、一块身高尺
	b(24.0, 27.8, 0.0, 0.45, -5.6, -3.2, CREAM.darkened(0.08))
	b(23.95, 27.85, 0.45, 0.5, -5.65, -3.12, WOOD_L)
	for i in 3:
		b(24.7, 27.1, 0.0, 0.36 - i * 0.12, -3.2, -2.9 + i * 0.28, WOOD_L.darkened(0.06 * i))
	for i in 9:
		f(24.05 + i * 0.42, 24.25 + i * 0.42, 0.06, 0.4, -3.2, [ROSE, TEAL, GOLD][i % 3])
	for x in [24.05, 24.62, 27.2, 27.75]:
		rod([Vector3(x, 0.5, -3.3), Vector3(x, 1.4, -3.3)], 0.024, ROSE, 6)
	for p in [[24.05, 24.62], [27.2, 27.75]]:
		rod([Vector3(p[0], 1.38, -3.3), Vector3(p[1], 1.38, -3.3)], 0.024, ROSE, 6)
	_wire(Vector3(24.62, 1.2, -3.28), Vector3(27.2, 1.2, -3.28), 0.18)
	b(24.2, 27.6, 2.7, 3.12, -3.4, -3.34, Color("#27424c"))
	for x in [24.3, 27.5]:
		pole(Vector3(x, 0.5, -3.38), 0.035, 2.3, ROSE, 0.035, 6)
	_label("摩 天 轮", Vector3(25.9, 2.91, -3.325), 0.0086, Color("#ffe2a0"))
	for i in 20:
		ell(Vector3(24.26 + i * 0.173, 3.14, -3.33), Vector3.ONE * 0.03, Color("#fff0c4"), 6, 4, "glow")
	# 身高尺：一只刷了漆的长颈鹿
	b(23.3, 23.5, 0.0, 1.75, -2.5, -2.45, GOLD)
	prism([Vector2(23.28, 1.75), Vector2(23.5, 1.75), Vector2(23.72, 1.86), Vector2(23.72, 1.95), Vector2(23.5, 2.02), Vector2(23.42, 2.16), Vector2(23.36, 2.02), Vector2(23.28, 1.98)], -2.5, -2.45, GOLD)
	for i in 8:
		f(23.33 + 0.07 * (i % 2), 23.41 + 0.07 * (i % 2), 0.15 + i * 0.2, 0.25 + i * 0.2, -2.45, Color("#a8623e"))
	f(23.2, 23.6, 1.18, 1.21, -2.444, ROSE)


# ---------------------------------------------------------------- 摩天轮

func _wheel_frame() -> void:
	for zz in [-0.75, 0.75]:
		for s in [-1.0, 1.0]:
			rod([WHEEL + Vector3(0, 0, zz), Vector3(WHEEL.x + s * 2.9, 0.0, WHEEL.z + zz * 1.6)], 0.13, CREAM, 7)
		rod([Vector3(WHEEL.x - 1.5, WHEEL.y * 0.48, WHEEL.z + zz * 1.25), Vector3(WHEEL.x + 1.5, WHEEL.y * 0.48, WHEEL.z + zz * 1.25)], 0.08, CREAM, 6)
	b(WHEEL.x - 3.6, WHEEL.x + 3.6, 0.0, 0.5, WHEEL.z - 1.6, WHEEL.z + 1.6, Color("#a89c86"))


func _big_wheel() -> void:
	_wheel = Node3D.new()
	_wheel.position = WHEEL
	add_child(_wheel)
	_begin()
	var n := 12
	for zz in [-0.5, 0.5]:
		for rr in [WHEEL_R, WHEEL_R * 0.8]:
			var ring: Array = []
			for i in 37:
				var a := TAU * i / 36.0
				ring.append(Vector3(cos(a) * rr, sin(a) * rr, zz))
			rod(ring, 0.07 if rr == WHEEL_R else 0.045, ROSE if rr == WHEEL_R else CREAM, 6)
		for i in n:
			var a := TAU * i / n
			var a2 := TAU * (i + 0.5) / n
			rod([Vector3(0, 0, zz), Vector3(cos(a) * WHEEL_R, sin(a) * WHEEL_R, zz)], 0.05, TEAL if i % 2 else CREAM, 5)
			rod([Vector3(cos(a) * WHEEL_R * 0.8, sin(a) * WHEEL_R * 0.8, zz), Vector3(cos(a2) * WHEEL_R, sin(a2) * WHEEL_R, zz)], 0.03, CREAM, 4)
			rod([Vector3(cos(a2) * WHEEL_R, sin(a2) * WHEEL_R, zz), Vector3(cos(a + TAU / n) * WHEEL_R * 0.8, sin(a + TAU / n) * WHEEL_R * 0.8, zz)], 0.03, CREAM, 4)
	for i in n:
		var a := TAU * i / n
		rod([Vector3(cos(a) * WHEEL_R, sin(a) * WHEEL_R, -0.6), Vector3(cos(a) * WHEEL_R, sin(a) * WHEEL_R, 0.6)], 0.05, IRON, 5)
		for k in 4:
			ell(Vector3(cos(a) * WHEEL_R * (0.25 + k * 0.2), sin(a) * WHEEL_R * (0.25 + k * 0.2), 0.58), Vector3.ONE * 0.075, Color("#fff0c4"), 6, 4, "glow")
	for i in 36:
		var a := TAU * i / 36.0
		ell(Vector3(cos(a) * WHEEL_R, sin(a) * WHEEL_R, 0.6), Vector3.ONE * 0.13, Color("#fff0c4") if i % 2 else Color("#ffb0a0"), 6, 4, "glow")

	ell(Vector3(0, 0, 0.6), Vector3(0.5, 0.5, 0.2), GOLD, 16, 8)
	_star5(Vector2.ZERO, 0.36, 0.8, ROSE)
	part_in(_wheel, "rim")
	var cols := [ROSE, GOLD, TEAL, BLUE, Color("#e98a5c"), Color("#9a74a8")]
	for i in n:
		_begin()
		var c: Color = cols[i % cols.size()]
		rod([Vector3(0, 0, 0), Vector3(0, -0.3, 0)], 0.04, IRON, 5)
		lathe(Vector3(0, -0.55, 0), [[0.62, 0.0], [0.5, 0.14], [0.12, 0.28]], c, 12)
		for q in 4:
			var a := TAU * q / 4.0 + PI / 4.0
			rod([Vector3(cos(a) * 0.5, -0.55, sin(a) * 0.5), Vector3(cos(a) * 0.5, -1.0, sin(a) * 0.5)], 0.03, CREAM, 4)
		lathe(Vector3(0, -1.42, 0), [[0.3, 0.0], [0.52, 0.1], [0.56, 0.44], [0.5, 0.44]], c, 12)
		lathe(Vector3(0, -1.2, 0), [[0.565, 0.0], [0.57, 0.07]], CREAM, 12)
		if i % 3 != 1:
			for s in [-0.17, 0.17]:
				ell(Vector3(s, -0.82, 0.1), Vector3(0.1, 0.12, 0.1), Color("#d9ab8c"), 8, 6)
				ell(Vector3(s, -0.77, 0.07), Vector3(0.115, 0.1, 0.11), Color("#2c2629"), 8, 6)
		var cab := Node3D.new()
		_wheel.add_child(cab)
		_commit(cab, false)
		var a := TAU * i / n
		cab.position = Vector3(cos(a) * WHEEL_R, sin(a) * WHEEL_R, 0)
		_cabins.append(cab)


func _star5(c: Vector2, rad: float, z: float, col: Color) -> void:
	var p: Array = []
	for i in 10:
		var a := PI * 0.5 + TAU * i / 10.0
		p.append(c + Vector2(cos(a), sin(a)) * (rad if i % 2 == 0 else rad * 0.42))
	prism(p, z, z + 0.02, col, Transform3D.IDENTITY, "flat")


func tick(delta: float, cam_x: float) -> void:
	super.tick(delta, cam_x)
	_ride_t += delta
	_wheel.rotation.z = _ride_t * 0.09
	for c in _cabins:
		(c as Node3D).rotation.z = -_wheel.rotation.z + 0.05 * sin(_ride_t * 1.3 + (c as Node3D).position.x)
	_merry.rotation.y = -_ride_t * 0.42
	for h in _horses:
		(h[0] as Node3D).position.y = 0.14 + 0.16 * sin(_ride_t * 1.9 + float(h[1]))


func _far() -> void:
	# 过山车的架子、别的帐篷顶、城里的楼
	var pts: Array = []
	for i in 40:
		var t := i / 39.0
		pts.append(Vector3(-6.0 + t * 24.0, 4.6 + 2.6 * sin(t * 11.0) * (1.0 - 0.4 * t), -24.0 + 1.5 * sin(t * 6.0)))
	rod(pts, 0.12, ROSE, 5)
	for i in range(0, 40, 2):
		var p: Vector3 = pts[i]
		rod([Vector3(p.x, 0.0, p.z), p], 0.06, CREAM, 4)
		if i + 2 < 40:
			var q: Vector3 = pts[i + 2]
			rod([Vector3(p.x, 0.3, p.z), Vector3(q.x, q.y * 0.6, q.z)], 0.035, CREAM, 4)
	for i in 4:
		var a: Vector3 = pts[13 + i]
		bc("c", a + Vector3(0, 0.36, 0.1), Vector3(0.6, 0.42, 0.7), 0.0, 0.0, [GOLD, TEAL, GOLD, TEAL][i])
	for p in [[14.0, -13.0, 2.6, ROSE], [33.8, -12.0, 3.0, TEAL], [38.0, -15.0, 2.6, GOLD]]:
		cyl("c", Vector3(p[0], 0.0, p[1]), p[2], p[2], 2.0, 16, CREAM)
		for i in 16:
			var a0 := TAU * i / 16.0
			var a1 := TAU * (i + 1) / 16.0
			var rr := float(p[2]) + 0.3
			_fan(Vector3(p[0], 4.4, p[1]), Vector3(float(p[0]) + cos(a0) * rr, 2.0, float(p[1]) + sin(a0) * rr), Vector3(float(p[0]) + cos(a1) * rr, 2.0, float(p[1]) + sin(a1) * rr), p[3] if i % 2 else CREAM)
	for i in 10:
		var x := -10.0 + i * 6.2
		var h := 6.0 + 2.6 * ((i * 5) % 3)
		bx("plaster_far", x, x + 5.0, 0.0, h, -52.0, -46.0)
		for j in 4:
			for k in int(h / 2.4):
				bx("glass_far", x + 0.5 + j * 1.1, x + 1.1 + j * 1.1, 0.9 + k * 2.4, 2.1 + k * 2.4, -46.0, -45.95, Color(_rng.randf(), _rng.randf(), _rng.randf()))
	for i in 20:
		_hedge(Vector3(-6.0 + i * 2.4, 0.5, -10.2), 2.2, 0.9)
	# 灯串：从大门一直拉到打枪的摊
	light_string(Vector3(12.75, 3.9, -2.4), Vector3(20.6, 4.2, -2.6), 0.4, 20, ["#ffd98a", "#ff9a9a", "#a8e0cc", "#fff0c4"])
	light_string(Vector3(20.6, 4.2, -2.6), Vector3(28.6, 3.9, -2.4), 0.35, 20, ["#ffd98a", "#ff9a9a", "#a8e0cc", "#fff0c4"])
	light_string(Vector3(28.6, 3.9, -2.4), Vector3(36.0, 4.2, -2.6), 0.35, 18, ["#ffd98a", "#ff9a9a", "#a8e0cc", "#fff0c4"])
	pole(Vector3(20.6, 0.0, -2.62), 0.04, 4.3, WOOD_D, 0.035, 6)


func _lights() -> void:
	_flood(Vector3(3.8, 2.8, 0.3), Color(1.0, 0.84, 0.58), 5.6, 1.1)
	_add_lamp(Vector3(7.05, 2.4, -1.2), Color(1.0, 0.82, 0.54), 4.4, 1.5)
	_add_lamp(Vector3(9.8, 1.9, -0.7), Color(1.0, 0.84, 0.58), 2.8, 1.1)
	_add_lamp(Vector3(MERRY.x - 0.8, 2.3, -2.4), Color(1.0, 0.8, 0.54), 4.6, 1.6, 0.7)
	_add_lamp(Vector3(MERRY.x + 1.4, 2.3, -2.6), Color(1.0, 0.7, 0.56), 4.2, 1.4, 0.7)
	_flood(Vector3(WHEEL.x, 5.0, WHEEL.z + 3.0), Color(1.0, 0.78, 0.6), 12.3, 1.5)
	_add_lamp(Vector3(20.75, 2.0, -1.4), Color(1.0, 0.82, 0.6), 3.4, 1.3)
	_flood(Vector3(25.9, 2.5, -2.6), Color(1.0, 0.82, 0.54), 6.7, 1.5)
	_add_lamp(Vector3(31.5, 2.0, -1.6), Color(1.0, 0.84, 0.6), 3.8, 1.4)
	(_mat("glass_far") as ShaderMaterial).set_shader_parameter("lit_chance", 0.65)
