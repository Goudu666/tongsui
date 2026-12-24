extends "res://scripts/world3d/place3d.gd"
## 「下楼」的那一跑楼梯：上头一块缓台、六级、下头一块缓台，剖开了看。三层都用这一跑，墙上的号和堆的东西换着来（floor_up）。
## 坐标：上缓台的边在 x = 0、y = 0；一级往右 RUN、往下 RISE。前沿是铁栏杆木扶手。

const RUN := 0.40
const RISE := 0.215
const N := 6
const TOP_L := -3.4            ## 上缓台左边到哪儿
const LOW_R := 3.6             ## 下缓台往右多长
const ZB := -1.05              ## 后墙
const ZF := 0.80               ## 前沿（栏杆）
const CREAM := Color("#E4D8BE")
const DADO := Color("#5F8F7C")
const EDGE := Color("#8A8378")
const RAIL := Color("#8A3029")
const FAR := 6.5              ## 墙和缓台往两头再伸多远（镜头斜着看，别看穿了）
const HIGH := 5.6

var kits: Array = []           ## 每层自己的那几样
var numbers: Array = []        ## 墙上的号：[上缓台那个, 下缓台那个]
var door: Node3D               ## 最底下那层：开着的楼门，外头的亮


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 73
	look = p_look
	_base_mats()
	_dry(Vector3(-20, -12, -6), Vector3(20, 12, 6))
	_begin()
	_steps()
	_walls()
	_rail()
	part("well")
	for k in 3:
		_begin()
		_things(k)
		kits.append(part("floor%d" % k))
	_begin()
	_door()
	door = part("door")
	for at: Vector3 in [Vector3(-1.15, 1.95, ZB + 0.03), Vector3(low_x() + 1.0, low_y() + 1.95, ZB + 0.03)]:
		numbers.append(_label("4", at, 0.018, Color("#B8463C")))
	set_look(look)
	set_season(season)
	floor_up(0)


static func low_x() -> float:
	return RUN * (N - 1)


static func low_y() -> float:
	return -RISE * N


## 站在第几级上（0 上缓台，N 下缓台），脚底下在哪儿
static func foot(n: float) -> Vector3:
	if n <= 0.0:
		return Vector3(-0.42 + n * 0.5, 0.0, 0.0)
	var k := minf(n, float(N))
	return Vector3((k - 0.5) * RUN if k < N else low_x() + 0.45, -RISE * k, 0.0)


## 换到第几跑（0 顶上，2 最底下那跑）
func floor_up(k: int) -> void:
	for i in kits.size():
		(kits[i] as Node3D).visible = i == k
	door.visible = k == 2
	(numbers[0] as Label3D).text = str(4 - k)
	(numbers[1] as Label3D).text = str(3 - k)
	(numbers[1] as Label3D).visible = k < 2


func _steps() -> void:
	bx("concrete", TOP_L - FAR, 0.0, -0.22, 0.0, ZB, ZF)
	for i in N:
		var top := -RISE * (i + 1)
		var x0 := RUN * i
		var x1 := RUN * (i + 1) if i < N - 1 else low_x() + LOW_R + FAR
		bx("concrete", x0, x1, top - 0.24, top, ZB, ZF)
		bx("stone", x0, x0 + 0.05, top - 0.004, top + 0.006, ZB, ZF + 0.012)   # 磨亮了的那一条边
	# 剖开的梯板、楼板厚度；再底下看不清了
	var x1 := low_x() + LOW_R + FAR
	prism([Vector2(0.0, -0.22), Vector2(low_x(), low_y() - 0.22), Vector2(x1, low_y() - 0.22), Vector2(x1, low_y() - 0.52), Vector2(low_x(), low_y() - 0.52), Vector2(0.0, -0.52), Vector2(TOP_L - FAR, -0.52), Vector2(TOP_L - FAR, -0.22)], ZB, ZF - 0.02, EDGE.darkened(0.25))
	prism([Vector2(0.0, -0.52), Vector2(low_x(), low_y() - 0.52), Vector2(x1, low_y() - 0.52), Vector2(x1, low_y() - 6.0), Vector2(TOP_L - FAR, low_y() - 6.0), Vector2(TOP_L - FAR, -0.52)], ZB, ZF - 0.10, Color("#3B3442"), Transform3D.IDENTITY, "flat")


func _walls() -> void:
	var x1 := low_x() + LOW_R + FAR
	var x0 := TOP_L - FAR
	b(x0, x1, low_y() - 0.3, HIGH, ZB - 0.16, ZB, CREAM)
	# 绿墙裙顺着楼梯斜下去，上头一道细线
	var up := 1.15
	var poly := [Vector2(x0, 0.0), Vector2(0.0, 0.0), Vector2(low_x(), low_y() + RISE), Vector2(low_x(), low_y()), Vector2(x1, low_y()), Vector2(x1, low_y() + up), Vector2(low_x() + 0.1, low_y() + up), Vector2(0.0, up), Vector2(x0, up)]
	prism(poly, ZB, ZB + 0.012, DADO, Transform3D.IDENTITY, "flat")
	for seg: Array in [[Vector2(x0, up), Vector2(0.0, up)], [Vector2(0.0, up), Vector2(low_x() + 0.1, low_y() + up)], [Vector2(low_x() + 0.1, low_y() + up), Vector2(x1, low_y() + up)]]:
		rod([Vector3(seg[0].x, seg[0].y, ZB + 0.02), Vector3(seg[1].x, seg[1].y, ZB + 0.02)], 0.014, Color("#B8463C"), 5)
	# 小孩画的、贴过又撕了的几张纸
	for i in 5:
		var px := 0.2 + i * 0.34
		var py := 0.95 - i * 0.18
		f(px, px + 0.13, py, py + 0.08, ZB + 0.016, [Color("#F0E9D8"), Color("#D9C46A"), Color("#C9D6D0")][i % 3])
	# 花格砖窗：外头的天光从这儿漏进来
	for wx: float in [-2.55, low_x() + 2.35]:
		var wy := (0.0 if wx < 0.0 else low_y()) + 2.05
		bx("glow", wx - 0.42, wx + 0.42, wy, wy + 0.72, ZB + 0.002, ZB + 0.008, Color("#CFE0E6"))
		for a in 4:
			b(wx - 0.44 + a * 0.293, wx - 0.40 + a * 0.293, wy - 0.02, wy + 0.74, ZB, ZB + 0.06, EDGE)
		for a in 3:
			b(wx - 0.44, wx + 0.48, wy - 0.02 + a * 0.36, wy + 0.02 + a * 0.36, ZB, ZB + 0.06, EDGE)
	# 顶上：上一跑的梯板斜着压下来，吊着一盏声控灯
		rod([lamp_at() + Vector3(0, 3.0, 0), lamp_at() + Vector3(0, 0.1, 0)], 0.012, Color("#2F3236"), 5)
	lathe(lamp_at() + Vector3(0, -0.02, 0), [[0.20, 0.0], [0.13, 0.07], [0.04, 0.12], [0.0, 0.14]], Color("#4E7466"), 14)


static func lamp_at() -> Vector3:
	return Vector3(low_x() * 0.55, 2.55, -0.35)


func _rail() -> void:
	var z := ZF - 0.06
	var h := 1.12
	var pts: Array = [Vector3(TOP_L - FAR, h, z), Vector3(-0.05, h, z), Vector3(low_x() + 0.15, low_y() + h, z), Vector3(low_x() + 0.42, low_y() + h, z)]
	rod(pts, 0.036, RAIL, 8)
	rod(pts.map(func(p: Vector3) -> Vector3: return p - Vector3(0, h - 0.13, 0)), 0.013, Color("#2F3236"), 5)
	var x := TOP_L - 3.0
	while x < low_x() + 0.42:
		var y := 0.0 if x < 0.0 else maxf(low_y(), -RISE * (x + 0.05) / RUN)
		rod([Vector3(x, y + 0.02, z), Vector3(x, y + h - 0.03, z)], 0.010, Color("#2F3236"), 5)
		x += 0.20
	for p: Vector3 in [Vector3(-0.05, 0, z), Vector3(low_x() + 0.42, low_y(), z)]:
		b(p.x - 0.045, p.x + 0.045, p.y, p.y + h + 0.06, z - 0.045, z + 0.045, RAIL.darkened(0.12))


## 缓台上那把旧椅子：谁家搬出来的，坐垫是拼的
static func chair() -> Vector3:
	return Vector3(low_x() + 1.45, low_y(), ZB + 0.42)


func _things(k: int) -> void:
	var c := chair()
	var wood := Color("#8B5E3A")
	for sx: float in [-0.24, 0.24]:
		for sz: float in [-0.2, 0.2]:
			b(c.x + sx - 0.02, c.x + sx + 0.02, c.y, c.y + 0.52, c.z + sz - 0.02, c.z + sz + 0.02, wood)
		b(c.x + sx - 0.02, c.x + sx + 0.02, c.y + 0.52, c.y + 1.12, c.z - 0.23, c.z - 0.19, wood)
	b(c.x - 0.27, c.x + 0.27, c.y + 0.50, c.y + 0.54, c.z - 0.22, c.z + 0.22, wood)
	for i in 3:
		b(c.x - 0.24, c.x + 0.24, c.y + 0.66 + i * 0.16, c.y + 0.73 + i * 0.16, c.z - 0.22, c.z - 0.20, wood.lightened(0.06))
	for i in 9:
		b(c.x - 0.24 + (i % 3) * 0.16, c.x - 0.08 + (i % 3) * 0.16, c.y + 0.54, c.y + 0.575, c.z - 0.19 + (i / 3) * 0.13, c.z - 0.06 + (i / 3) * 0.13, [Color("#C96A5A"), Color("#6A9A8A"), Color("#E0C27A")][(i + k + i / 3) % 3])
	var lx := low_x() + 2.7
	var ly := low_y()
	match k:
		0:   # 一排花盆、一摞报纸
			for i in 3:
				lathe(Vector3(-2.95 + i * 0.42, 0.0, ZB + 0.24), [[0.12, 0.0], [0.17, 0.24], [0.18, 0.27], [0.14, 0.27]], [Color("#A9583C"), Color("#7C5A48"), Color("#B9704A")][i], 12)
			prop("snake_plant", Vector3(-2.95, 0.26, ZB + 0.24), 0.2, 0.8)
			prop("snake_plant", Vector3(-2.11, 0.26, ZB + 0.24), 1.3, 0.7)
			for i in 7:
				bc("c", Vector3(lx, ly + 0.03 + i * 0.055, ZB + 0.3), Vector3(0.44, 0.05, 0.32), 0.05 * sin(i * 2.0), 0.0, Color("#D9D2C0").darkened(0.05 * (i % 3)))
		1:   # 靠墙的自行车、一溜冬储大白菜
			prop("bicycle", Vector3(-2.2, 0.0, ZB + 0.32), 0.04, 1.1)
			for i in 6:
				ell(Vector3(lx - 0.1 + (i % 3) * 0.3, ly + 0.13 + (i / 3) * 0.2, ZB + 0.28), Vector3(0.12, 0.12, 0.22), Color("#CFDDAF") if i % 2 else Color("#B4CC8E"), 10, 6)
		2:   # 一面墙的信箱
			for i in 8:
				var bx0 := low_x() + 0.30 + (i % 4) * 0.30
				var by0 := ly + 1.35 + (i / 4) * 0.30
				b(bx0, bx0 + 0.27, by0, by0 + 0.26, ZB, ZB + 0.10, Color("#4E7466") if i % 3 else Color("#5F8F7C"))
				f(bx0 + 0.05, bx0 + 0.22, by0 + 0.17, by0 + 0.19, ZB + 0.105, Color("#2B2A33"))


## 楼门开着，外头大太阳
func _door() -> void:
	var x := low_x() + LOW_R
	var y := low_y()
	b(x, x + 0.2, y, HIGH, ZB, ZB + 0.12, CREAM)
	b(x, x + 0.2, y + 2.7, HIGH, ZB, ZF, CREAM)
	bx("glow", x, x + 0.06, y, y + 2.6, ZB + 0.12, ZF - 0.1, Color("#FFF0C4"))
	b(x - 0.10, x, y, y + 2.7, ZB, ZB + 0.12, RAIL)
	b(x - 0.10, x, y + 2.55, y + 2.7, ZB, ZF, RAIL)
	bc("c", Vector3(x - 0.52, y + 1.27, ZB + 0.10), Vector3(0.95, 2.5, 0.06), 0.10, 0.0, Color("#6E8F80"))
