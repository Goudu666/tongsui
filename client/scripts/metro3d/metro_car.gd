extends "res://scripts/metro3d/metro_kit.gd"
## 一列车：三节，里头能从头走到尾（docs/METRO3D.md）。按停在 +Z 那条道搭，门朝站台那面（-Z）开；
## 停到另一侧就整列转半圈（metro3d.gd）。车里的地和站台一样高，是 0。

const Stop := preload("res://scripts/metro3d/metro_platform.gd")
const MID := 6.52                  ## 车正中离站台中线
const HW := 1.60                   ## 半宽
const TALL := 2.92                 ## 车里净高
const DOOR_H := 2.62
const GAP := 1.50

var leaves: Array = []             ## [往左拉的半扇, 往右拉的半扇]
var boards: Array = []             ## 车里的字：[Label3D, 哪一样]
var maps: Array = []               ## 门上头的线路图，一条一个 Label3D


static func car_x(k: int) -> float:
	return Stop.door_x(k * 3 + 1)


func build_train(col: Color) -> void:
	line_col = col
	_metro_mats()
	_begin()
	for k in 3:
		at(Vector3(car_x(k), 0, MID), 0.0, func() -> void: _car(k))
	flush()
	for e: int in [-1, 1]:
		_begin()
		for i in Stop.DOORS:
			_slider(Stop.door_x(i), MID - HW + 0.03, e)
		_hull = null
		var n := Node3D.new()
		add_child(n)
		_commit(n, false)
		leaves.append(n)


func _slider(x: float, z: float, e: int) -> void:
	var x0 := x + minf(0.0, e * GAP * 0.5)
	var x1 := x0 + GAP * 0.5
	bx("c", x0, x1, 0.02, 1.0, z - 0.03, z + 0.03, MILK)
	bx("line", x0, x1, 0.62, 0.76, z - 0.034, z + 0.034)
	bx("c", x0, x1, 2.3, DOOR_H, z - 0.03, z + 0.03, MILK)
	bx("clear", x0, x1, 1.0, 2.3, z - 0.008, z + 0.008)
	for x2: float in [x0 + 0.05, x1 - 0.05]:
		bx("c", x2 - 0.05, x2 + 0.05, 1.0, 2.3, z - 0.03, z + 0.03, MILK)
	bx("c", x - 0.012 * (1 if e > 0 else 0), x + 0.012 * (1 if e < 0 else 0), 0.02, DOOR_H, z - 0.035, z + 0.035, INK_P)


func _car(k: int) -> void:
	var half := Stop.CAR * 0.5
	# 地、顶
	bx("cardeck", -half, half, -0.10, 0.0, -HW, HW)
	hit(-half, half, -0.4, 0.0, -HW, HW)
	bx("c", -half + 0.1, half - 0.1, -0.85, -0.10, -HW + 0.1, HW - 0.1, INK_P)
	bx("ceil", -half + 0.05, half - 0.05, TALL, TALL + 0.06, -HW, HW, Color("#f0e7dc"))
	hit(-half, half, TALL, TALL + 0.3, -HW, HW)
	var hood: Array = []
	for i in 9:
		var a := PI * i / 8.0
		hood.append(Vector2(cos(a) * (HW + 0.02), TALL + 0.02 + sin(a) * 0.40))
	prism(hood, -half + 0.12, half - 0.12, STEEL, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO), "c")
	# 两条灯、当中的风口
	for s: float in [-0.62, 0.62]:
		bx("lit", -half + 0.5, half - 0.5, TALL - 0.03, TALL, s - 0.13, s + 0.13, LAMPC)
	bx("c", -half + 0.5, half - 0.5, TALL - 0.02, TALL, -0.22, 0.22, Color("#c9c6bf"))
	for i in 12:
		bx("flat", -half + 1.0 + i * 1.2, -half + 1.6 + i * 1.2, TALL - 0.026, TALL - 0.02, -0.16, 0.16, Color("#8f8d8b"))
	for s: int in [-1, 1]:
		at(Vector3.ZERO, 0.0 if s < 0 else PI, func() -> void: _wall(half, s, k))
	# 两头：敞着的连接处，打褶的棚子
	for e: float in [-1.0, 1.0]:
		var end := (k == 0 and e < 0.0) or (k == 2 and e > 0.0)
		for z: float in [-1.0, 1.0]:
			bx("c", e * half - 0.10, e * half + 0.10, 0.0, TALL + 0.3, z * 0.92, z * (HW + 0.02), MILK)
			hit(e * half - 0.10, e * half + 0.10, 0.0, TALL, z * 0.92, z * HW)
		bx("c", e * half - 0.10, e * half + 0.10, 2.45, TALL + 0.3, -0.92, 0.92, MILK)
		if end:      # 车头：司机室的门
			bx("c", e * half - 0.06, e * half + 0.06, 0.0, 2.45, -0.92, 0.92, Color("#d5d2c8"))
			bx("lit", e * half - 0.07, e * half + 0.07, 1.45, 2.05, -0.30, 0.30, Color("#39404e"))
			bx("line", e * half - 0.065, e * half + 0.065, 0.62, 0.76, -0.92, 0.92)
			hit(e * half - 0.1, e * half + 0.1, 0.0, TALL, -0.95, 0.95)
			_nose(e, half)
		at(Vector3(e * (half - 0.11), 2.66, 0), -PI * 0.5 * e, func() -> void:      # 每节两头一块走字屏
			bx("c", -0.72, 0.72, -0.13, 0.13, 0.0, 0.03, INK_P)
			for s: float in [-1.0, 1.0]:      # 门两边一条竖着的小画，底下一道线路色
				var ad: Array = ADS[posmod(k * 2 + int(s) + int(e), ADS.size())]
				var bg := Color(str(ad[0]))
				bx("lit", s * 1.26 - 0.25, s * 1.26 + 0.25, -1.42, -0.52, 0.0, 0.012, bg)
				sign_text("\n".join(str(ad[1]).split("")), Vector3(s * 1.26, -0.97, 0.02), 0.0020 if str(ad[1]).length() < 5 else 0.0015, Color("#f6efe0") if bg.get_luminance() < 0.55 else INK_P, 9.0)
				bx("line", s * 0.93, s * 1.59, -2.04, -1.90, 0.0, 0.012)
			boards.append([sign_text("", Vector3(0, 0, 0.036), 0.0024, Color("#ff9a4a"), 9.0), "led"]))


## 一面：朝着 -Z 搭，x 从 -half 到 half
func _wall(half: float, s: int, k: int) -> void:
	var z := -HW
	var g := GAP * 0.5
	var from := -half
	for i in 4:
		var to := (i - 1) * Stop.DOOR - g if i < 3 else half
		var a := from
		var c := to
		from = (i - 1) * Stop.DOOR + g
		# 窗下、窗、窗上
		bx("c", a, c, -0.08, 0.95, z, z + 0.08, MILK)
		bx("shiny", a, c, -0.30, 0.62, z - 0.012, z, Color("#c4ccd0"))      # 外头：不锈钢的身子，一条线路色
		bx("line", a, c, 0.62, 0.92, z - 0.014, z)
		bx("line", a, c, 2.66, 2.92, z - 0.014, z)
		bx("c", a, c, 2.20, TALL, z, z + 0.08, MILK)
		var w0 := a + 0.28
		var w1 := c - 0.28
		bx("c", a, w0, 0.95, 2.20, z, z + 0.08, MILK)
		bx("c", w1, c, 0.95, 2.20, z, z + 0.08, MILK)
		bx("clear", w0, w1, 0.95, 2.20, z + 0.03, z + 0.04)
		if c - a > 2.0:
			bx("c", (a + c) * 0.5 - 0.03, (a + c) * 0.5 + 0.03, 0.95, 2.20, z + 0.01, z + 0.07, STEEL_D)
		hit(a, c, 0.0, TALL, z, z + 0.1)
		if c - a > 2.0:
			_seat(a + 0.12, c - 0.12, z + 0.08, i + k)
		# 车窗上头的小海报
		if c - a > 2.0:
			for j in 2:
				var x := lerpf(a, c, 0.30 + 0.40 * j)
				var ad: Array = ADS[(i * 2 + j + k * 3 + s + 7) % ADS.size()]
				bx("lit", x - 0.62, x + 0.62, 2.30, 2.64, z + 0.08, z + 0.086, Color(str(ad[0])))
				sign_text(str(ad[1]), Vector3(x, 2.47, z + 0.092), 0.0028, Color("#f6efe0") if Color(str(ad[0])).get_luminance() < 0.55 else INK_P, 7.0)
	for i in 3:
		var x := (i - 1) * Stop.DOOR
		bx("c", x - g, x + g, DOOR_H, TALL, z, z + 0.10, MILK)
		bx("lit", x - g + 0.08, x + g - 0.08, DOOR_H + 0.05, TALL - 0.05, z + 0.10, z + 0.106, Color("#f4eee1"))
		bx("line_lit", x - g + 0.08, x + g - 0.08, DOOR_H + 0.05, DOOR_H + 0.075, z + 0.106, z + 0.110)
		maps.append(sign_text("", Vector3(x, DOOR_H + 0.15, z + 0.114), 0.0013, INK_P, 5.0))
		for e: float in [-1.0, 1.0]:      # 门边的扶手、站着靠的板
			rod([Vector3(x + e * (g + 0.14), 0.0, z + 0.66), Vector3(x + e * (g + 0.14), TALL, z + 0.66)], 0.022, WARN, 8)
			bx("clear", x + e * (g + 0.14) - 0.01, x + e * (g + 0.14) + 0.01, 0.35, 1.5, z + 0.08, z + 0.64)
		if s > 0:      # 背着站台那面的门一直关着
			for e: int in [-1, 1]:
				_slider(x, z + 0.03, e)
			hit(x - g, x + g, 0.0, TALL, z, z + 0.1)


## 一排长椅，靠墙
func _seat(x0: float, x1: float, z: float, k: int) -> void:
	bx("c", x0 + 0.06, x1 - 0.06, 0.0, 0.38, z, z + 0.34, STEEL_D)
	bx("line", x0, x1, 0.42, 0.50, z, z + 0.52)
	bx("line", x0, x1, 0.50, 0.92, z, z + 0.07)
	var n := maxi(2, roundi((x1 - x0) / 0.62))
	for i in range(1, n):
		var x := lerpf(x0, x1, float(i) / n)
		bx("c", x - 0.012, x + 0.012, 0.50, 0.90, z + 0.07, z + 0.075, INK_P)
		bx("c", x - 0.012, x + 0.012, 0.50, 0.506, z + 0.07, z + 0.50, INK_P)
	hit(x0, x1, 0.0, 0.9, z - 0.05, z + 0.52, true)
	# 当中一根立杆，上头一根横杆挂着拉手
	var mx := (x0 + x1) * 0.5
	rod([Vector3(mx, 0.45, z + 0.50), Vector3(mx + 0.0, 1.5, z + 0.62), Vector3(mx, TALL, z + 0.62)], 0.022, WARN, 8)
	rod([Vector3(x0, TALL - 0.30, z + 0.62), Vector3(x1, TALL - 0.30, z + 0.62)], 0.020, STEEL, 6)
	for i in n + 1:
		var x := lerpf(x0 + 0.15, x1 - 0.15, float(i) / n)
		if absf(x - mx) < 0.16:
			continue
		bx("c", x - 0.014, x + 0.014, TALL - 0.58, TALL - 0.30, z + 0.605, z + 0.635, MILK)
		for q: Array in [[-0.075, -0.055, -0.20, 0.0], [0.055, 0.075, -0.20, 0.0], [-0.075, 0.075, -0.20, -0.18], [-0.075, 0.075, -0.02, 0.0]]:
			bx("line" if (i + k) % 3 else "c", x + float(q[0]), x + float(q[1]), TALL - 0.56 + float(q[2]), TALL - 0.56 + float(q[3]), z + 0.61, z + 0.63, Color.WHITE if (i + k) % 3 else WARN)


## 车头：斜的前脸、大玻璃、灯
func _nose(e: float, half: float) -> void:
	var x := e * half
	at(Vector3(x, 0, 0), PI * 0.5 * e, func() -> void:      # 这里 +Z 是往外
		var side_ := [Vector2(0.1, -0.80), Vector2(1.35, -0.80), Vector2(1.55, 0.25), Vector2(1.40, 1.15), Vector2(0.95, 2.75), Vector2(0.55, 3.22), Vector2(0.1, 3.30)]
		prism(side_.map(func(p: Vector2) -> Vector2: return Vector2(-p.x, p.y)), -HW, HW, MILK, Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3.ZERO), "c")
		quad("lit", Vector3(-HW + 0.18, 1.20, 1.405), Vector3(HW - 0.18, 1.20, 1.405), Vector3(HW - 0.30, 2.66, 0.995), Vector3(-HW + 0.30, 2.66, 0.995), Vector3(0, 0.27, 0.96), Color("#2c3444"))
		quad("lit", Vector3(-HW + 0.5, 1.5, 1.335), Vector3(-0.3, 1.5, 1.335), Vector3(-0.1, 2.5, 1.053), Vector3(-HW + 0.9, 2.5, 1.053), Vector3(0, 0.27, 0.96), Color("#566a80"))
		quad("line_lit", Vector3(-HW, 0.62, 1.51), Vector3(HW, 0.62, 1.51), Vector3(HW, 0.84, 1.48), Vector3(-HW, 0.84, 1.48), Vector3(0, 0.1, 1))
		for s: float in [-1.0, 1.0]:
			bx("lit", s * 1.15 - 0.22, s * 1.15 + 0.22, 0.32, 0.46, 1.54, 1.56, Color("#fff8e4"))
			bx("lit", s * 0.72 - 0.10, s * 0.72 + 0.10, 0.34, 0.44, 1.54, 1.56, Color("#e0504a"))
		boards.append([sign_text("", Vector3(0, 2.84, 1.02), 0.0034, Color("#ffcf6a"), 40.0), "dest"]))


## 整列车不投影：车里的光从顶上来，投了里头就一片黑
func _pour(key: String, mesh: Array, _shadow: int) -> void:
	super._pour(key, mesh, 0)
