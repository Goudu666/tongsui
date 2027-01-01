extends "res://scripts/metro3d/metro_platform.gd"
## 站厅这一层：楼梯和扶梯、闸机、售票机、安检、便利店、一面大壁画、通街上的两条通道（docs/METRO3D.md）。
## 站厅不压在站台顶上，挨着站台东头：从楼梯口往下一看，整座站台一眼到底；算路、挡镜头也都只用一张平面图。

const TOP := EAST + 9.0            ## 楼梯顶上
const FAR := TOP + 23.0            ## 站厅东墙
const WIDE := 10.0                 ## 站厅半宽
const ROOF := 3.9                  ## 站厅净高
const BAR := TOP + 5.2             ## 闸机那一排
const WAY := [FAR - 4.6, FAR - 1.0]      ## 通道的两边
const OUT := 6.5                   ## 通道多长
const UP := 6.0                    ## 出去那段楼梯多长、多高
const RISE := 3.0
const STEPS := 18

var exits: Array = []              ## 出口的字：[Label3D, 哪一样, 哪个口 0 / 1]
var belts: Array = []              ## 扶梯的台阶：[节点, 往上 1 往下 -1]


func hall() -> void:
	_shaft()
	at(Vector3(0, HALL, 0), 0.0, func() -> void:
		_box_room()
		_bar()
		_machines()
		_check()
		_shop()
		_east_wall()
		_hall_bits()
		for s: int in [-1, 1]:
			at(Vector3(0, 0, 0), 0.0 if s > 0 else PI, func() -> void: _passage(s)))


# ---------------------------------------------------------------- 站台到站厅

func _shaft() -> void:
	var run := TOP - EAST
	var half := 4.0
	# 东头的墙：当中掏开，两边是红砖
	at(Vector3(EAST, 0, 0), -PI * 0.5, func() -> void:
		wall(ns("redtile"), -EDGE, EDGE, 0.0, SPRING + 1.7, 0.0, 0.2, [Rect2(-half, 0.0, half * 2.0, 4.1)])
		for s: float in [-1.0, 1.0]:
			hit(s * half, s * (EDGE + 0.2), 0.0, 5.5, -0.3, 0.0)
		bx("c", -half, half, 4.1, 4.62, 0.0, 0.12, INK_P)
		bx("line", -half, half, 4.02, 4.1, 0.0, 0.12)
		sign_text("出口", Vector3(-0.25, 4.36, 0.126), 0.0060, WARN, 40.0)
		sign_text("↑", Vector3(0.65, 4.36, 0.126), 0.0066, WARN, 40.0)
		sign_text("换乘请看地上的线", Vector3(2.7, 4.36, 0.126), 0.0028, Color("#f6f1e6"), 20.0))
	# 两边的红砖墙、斜着上去的顶
	for s: float in [-1.0, 1.0]:
		bx("redtile", EAST, TOP, 0.0, HALL + ROOF, s * half, s * (half + 0.2))
		hit(EAST, TOP, 0.0, HALL + ROOF, s * half, s * (half + 0.3))
		# 墙上一盏接一盏的灯箱画，顺着楼梯往上走
		at(Vector3(0, 0, s * half), PI if s > 0 else 0.0, func() -> void:
			for k in 3:
				var x := EAST + 1.9 + k * 2.6
				lightbox(x * (-1.0 if s > 0 else 1.0), 2.15 + (x - EAST) * 0.5, 0.0, k * 2 + (1 if s > 0 else 0), 1.9, 1.15))
	var ceil_y := func(x: float) -> float: return lerpf(4.3, HALL + ROOF, (x - EAST) / run)
	for k in 12:      # 斜顶：挨着灯的一格亮
		var x := EAST + run * k / 12.0
		var x1 := EAST + run * (k + 1) / 12.0
		quad("ceil", Vector3(x, ceil_y.call(x), -half), Vector3(x, ceil_y.call(x), half), Vector3(x1, ceil_y.call(x1), half), Vector3(x1, ceil_y.call(x1), -half), Vector3(0.45, -1, 0).normalized(), Color("#cdbfc0") if k % 2 else Color("#9c8ea0"))
	for k in 6:      # 顶上横着一道道灯，跟着坡上去
		var x := EAST + 0.9 + k * 1.5
		r(Vector3(x, (ceil_y.call(x) as float) - 0.05, 0.0), Vector3(0.16, 0.05, 6.4), 0.0, 0.0, 0.43, LAMPC, "lit")
	hits.append([Vector3((EAST + TOP) * 0.5, (4.3 + HALL + ROOF) * 0.5 + 0.35, 0), Vector3(Vector2(run, HALL + ROOF - 4.3).length() + 0.6, 0.3, 8.4), 0.0, 0.0, false, atan2(HALL + ROOF - 4.3, run)])
	# 楼梯在当中，两台扶梯在两边
	at(Vector3(EAST, 0, 0), -PI * 0.5, func() -> void:
		for i in STEPS:
			var y := HALL * (i + 1) / STEPS
			var z := -run * i / STEPS
			bx("stone", -1.6, 1.6, y - HALL / STEPS, y, z - run / STEPS, z)
			bx("flat", -1.6, 1.6, y, y + 0.004, z - 0.07, z - 0.01, WARN if i in [0, STEPS - 1] else INK_P)
		ramp(-1.6, 1.6, 0.0, 0.0, -run, HALL)
		for s: float in [-1.0, 1.0]:
			_escalator(s * 2.72, run)
			# 楼梯和扶梯当中的栏板
			var x := s * 1.72
			_rail_slope(x, run, 0.0, HALL, Color("#c8ccce"))
			hit(x - 0.08, x + 0.08, 0.0, 0.9, -0.1, 0.1, true)
			hits.append([frame * Vector3(x, HALL * 0.5 + 0.45, -run * 0.5), Vector3(0.14, 0.95, Vector2(run, HALL).length()), frame.basis.get_euler().y, atan2(HALL, run), true])
		for s: float in [-1.0, 1.0]:      # 贴墙的一条空当
			bx("c", s * 3.55, s * 4.0, 0.0, 0.01, -0.4, 0.0, STEEL_D))


## 斜着的玻璃栏板、扶手
func _rail_slope(x: float, run: float, y0: float, y1: float, col: Color) -> void:
	for k: Array in [[0.02, "c", 0.05], [0.94, "c", 0.045]]:
		rod([Vector3(x, y0 + float(k[0]), 0.1), Vector3(x, y1 + float(k[0]), -run)], float(k[2]), col, 6)
	quad("clear", Vector3(x, y0 + 0.05, 0.0), Vector3(x, y0 + 0.92, 0.0), Vector3(x, y1 + 0.92, -run), Vector3(x, y1 + 0.05, -run), Vector3.RIGHT)
	quad("clear", Vector3(x - 0.01, y0 + 0.05, 0.0), Vector3(x - 0.01, y0 + 0.92, 0.0), Vector3(x - 0.01, y1 + 0.92, -run), Vector3(x - 0.01, y1 + 0.05, -run), Vector3.LEFT)


## 一台扶梯（台阶另搭，会动）。写的时候往 -Z 上去
func _escalator(x: float, run: float) -> void:
	for s: float in [-1.0, 1.0]:
		var cx := x + s * 0.72
		# 围板、玻璃、黑扶手带，两头平一段再弯下来
		var low := Vector3(cx, 0.0, 0.75)
		var high := Vector3(cx, HALL, -run - 0.75)
		for q: Array in [[low, Vector3(cx, 0.0, 0.0)], [Vector3(cx, 0.0, 0.0), Vector3(cx, HALL, -run)], [Vector3(cx, HALL, -run), high]]:
			var a: Vector3 = q[0]
			var c: Vector3 = q[1]
			for w: float in [-0.10, 0.10]:
				quad("c", a + Vector3(w, 0.0, 0), a + Vector3(w, 0.34, 0), c + Vector3(w, 0.34, 0), c + Vector3(w, 0.0, 0), Vector3(signf(w), 0, 0), STEEL)
			quad("c", a + Vector3(-0.10, 0.34, 0), a + Vector3(0.10, 0.34, 0), c + Vector3(0.10, 0.34, 0), c + Vector3(-0.10, 0.34, 0), Vector3.UP, STEEL_D)
			quad("clear", a + Vector3(0.01, 0.34, 0), a + Vector3(0.01, 1.05, 0), c + Vector3(0.01, 1.05, 0), c + Vector3(0.01, 0.34, 0), Vector3.RIGHT)
			quad("clear", a + Vector3(-0.01, 0.34, 0), a + Vector3(-0.01, 1.05, 0), c + Vector3(-0.01, 1.05, 0), c + Vector3(-0.01, 0.34, 0), Vector3.LEFT)
			quad("line_lit", a + Vector3(-s * 0.105, 0.28, 0), a + Vector3(-s * 0.105, 0.32, 0), c + Vector3(-s * 0.105, 0.32, 0), c + Vector3(-s * 0.105, 0.28, 0), Vector3(-s, 0, 0))
		rod([low + Vector3(0, 0.35, 0.02), low + Vector3(0, 0.72, 0.14), low + Vector3(0, 1.06, 0.0), Vector3(cx, 1.08, 0.0), Vector3(cx, HALL + 1.08, -run), high + Vector3(0, 1.06, 0.0), high + Vector3(0, 0.72, -0.14), high + Vector3(0, 0.35, -0.02)], 0.055, INK_P, 7)
		hits.append([frame * Vector3(cx, HALL * 0.5 + 0.5, -run * 0.5), Vector3(0.2, 1.15, Vector2(run, HALL).length()), frame.basis.get_euler().y, atan2(HALL, run), true])
		for q: Vector3 in [low, high]:
			hit(cx - 0.1, cx + 0.1, q.y, q.y + 1.1, minf(q.z, q.z - signf(q.z) * 0.75), maxf(q.z, q.z - signf(q.z) * 0.75), true)
	# 两头的梳齿板
	bx("shiny", x - 0.62, x + 0.62, 0.0, 0.03, -0.05, 0.95, STEEL_D)
	bx("shiny", x - 0.62, x + 0.62, HALL, HALL + 0.03, -run - 0.95, -run + 0.05, STEEL_D)
	bx("c", x - 0.62, x + 0.62, 0.03, 0.04, -0.05, 0.03, WARN)
	bx("c", x - 0.62, x + 0.62, HALL + 0.03, HALL + 0.04, -run - 0.03, -run + 0.05, WARN)
	ramp(x - 0.62, x + 0.62, 0.0, 0.0, -run, HALL)
	# 底下的肚子
	quad("c", Vector3(x - 0.62, -0.2, 0.1), Vector3(x + 0.62, -0.2, 0.1), Vector3(x + 0.62, HALL - 0.35, -run), Vector3(x - 0.62, HALL - 0.35, -run), Vector3(0, 1, 0.5).normalized(), INK_P)


## 扶梯的台阶：十九级并成一件，一格一格往上挪，挪满一级就跳回来
func build_belts() -> void:
	var run := TOP - EAST
	for s: float in [-1.0, 1.0]:
		var n := Node3D.new()
		n.name = "belt_%d" % int(s)
		n.position = Vector3(EAST, 0, 0)
		n.rotation.y = -PI * 0.5
		add_child(n)
		_begin()
		for i in range(0, STEPS + 1):
			var y := HALL * i / STEPS - 0.03
			var z := -run * i / STEPS
			bx("enamel", s * 2.72 - 0.60, s * 2.72 + 0.60, y - 0.24, y, z - run / STEPS + 0.01, z, Color("#6d7074"))
			bx("flat", s * 2.72 - 0.60, s * 2.72 + 0.60, y, y + 0.006, z - 0.05, z, WARN)
			for k in 7:
				bx("flat", s * 2.72 - 0.54 + k * 0.17, s * 2.72 - 0.50 + k * 0.17, y, y + 0.006, z - run / STEPS + 0.04, z - 0.07, Color("#3c3f45"))
		_hull = null
		_commit(n, false)
		belts.append([n, 1.0 if s > 0 else -1.0])


## 扶梯走一步。pace 每秒几级
func roll(t: float, pace := 1.35) -> void:
	var run := TOP - EAST
	for q: Array in belts:
		var u := fposmod(t * pace * float(q[1]), 1.0)
		(q[0] as Node3D).position = Vector3(EAST, 0, 0) + Vector3(run / STEPS * u, HALL / STEPS * u, 0)


# ---------------------------------------------------------------- 站厅的壳

func _box_room() -> void:
	bx("floor_h", TOP, FAR, -0.06, 0.0, -WIDE, WIDE)
	hit(TOP, FAR, -0.4, 0.0, -WIDE, WIDE)
	# 地上：当中一朵大圆花，靠墙一圈石头拼的镶边
	Print.flat(self, "compass", Vector3(TOP + 15.8, 0.008, 0.4), 4.2, 4.2, PI * 0.5)
	var bw := WIDE - 0.75
	for s: float in [-1.0, 1.0]:
		Print.strip(self, "inlay", Vector3(TOP + 0.6, 0.0045, s * bw + 0.16), Vector3(FAR - 0.6, 0.0045, s * bw + 0.16), 0.32, 0.0, 0.0, Vector3.FORWARD)
	Print.strip(self, "inlay", Vector3(FAR - 0.92, 0.004, -bw), Vector3(FAR - 0.92, 0.004, bw), 0.32, 0.0, 0.0, Vector3.RIGHT)
	# 西墙：楼梯口两边
	at(Vector3(TOP, 0, 0), PI * 0.5, func() -> void:
		for s: float in [-1.0, 1.0]:
			var a := s * 4.0
			var c := s * WIDE
			bx(ns("redtile"), minf(a, c), maxf(a, c), 0.0, ROOF, -0.2, 0.0)
			hit(a, c, 0.0, ROOF, -0.4, 0.0)
			# 一边一张画：有轨电车、市区图，木头框
			bx("c", s * 6.9 - 1.86, s * 6.9 + 1.86, 0.72, 3.48, 0.0, 0.05, Color("#6b3f2c"))
			Print.card(self, "tram" if s < 0 else "area", Vector3(s * 6.9, 2.10, 0.056), 3.56, 2.60, 0.0, 0.45))
	# 楼梯口的栏板：扶梯两侧到墙
	# 南北墙：一边留便利店，两边留通道口
	for s: int in [-1, 1]:
		at(Vector3.ZERO, 0.0 if s < 0 else PI, func() -> void:
			var flip := 1.0 if s < 0 else -1.0
			var holes: Array = [Rect2(minf(WAY[0] * flip, WAY[1] * flip), 0.0, WAY[1] - WAY[0], 3.1)]
			if s > 0:
				holes.append(Rect2(-(TOP + 15.2), 0.0, 6.4, 2.9))
			wall(ns("panel"), minf(TOP * flip, FAR * flip), maxf(TOP * flip, FAR * flip), 0.0, ROOF, -WIDE, 0.2, holes)
			bx("line", minf(TOP * flip, FAR * flip), maxf(TOP * flip, FAR * flip), 3.34, 3.52, -WIDE, -WIDE + 0.03)
			Print.strip(self, "mosaic", Vector3(minf(TOP * flip, FAR * flip), 3.10, -WIDE + 0.012), Vector3(maxf(TOP * flip, FAR * flip), 3.10, -WIDE + 0.012), 0.24)
			for h: Array in _free_runs(TOP, FAR, [[WAY[0], WAY[1]]] + ([[TOP + 8.8, TOP + 15.2]] if s > 0 else [])):
				hit(float(h[0]) * flip, float(h[1]) * flip, 0.0, ROOF, -WIDE - 0.4, -WIDE)
				bx("c", minf(float(h[0]) * flip, float(h[1]) * flip), maxf(float(h[0]) * flip, float(h[1]) * flip), 0.0, 0.16, -WIDE, -WIDE + 0.04, STEEL_D))
	# 东墙在 _east_wall。顶：平的，掏四道斜着的光槽
	var xs: Array = []      # 挨着灯亮，一条一条往外暗
	for l: float in LINES:
		for d: float in [-1.6, -0.9, -0.24, 0.24, 0.9, 1.6]:
			xs.append(l + d)
	xs.append_array([TOP, FAR])
	xs.sort()
	for i in xs.size() - 1:
		var mid: float = (float(xs[i]) + float(xs[i + 1])) * 0.5
		var near := 99.0
		for l: float in LINES:
			near = minf(near, absf(mid - l))
		bx("ceil", xs[i], xs[i + 1], ROOF, ROOF + 0.2, -WIDE, WIDE, Color("#cdbfc0") if near < 0.7 else (Color("#9c8ea0") if near < 1.4 else Color("#7d7188")))
	hit(TOP, FAR, ROOF, ROOF + 0.4, -WIDE, WIDE)
	for x: float in LINES:
		bx("ceil", x - 0.24, x + 0.24, ROOF - 0.10, ROOF, -WIDE + 0.8, WIDE - 0.8, Color("#5f566a"))
		bx("lit", x - 0.15, x + 0.15, ROOF - 0.12, ROOF - 0.10, -WIDE + 0.9, WIDE - 0.9, LAMPC)
	for k in 9:      # 灯和灯当中挂的格栅片
		var x := TOP + 1.3 + k * 2.55
		if LINES.any(func(q: float) -> bool: return absf(q - x) < 0.6):
			continue
		for j in 3:
			bx("ceil", x - 0.5 + j * 0.5 - 0.03, x - 0.5 + j * 0.5 + 0.03, ROOF - 0.22, ROOF, -WIDE + 0.6, WIDE - 0.6, Color("#5f566a"))
	for x: float in PILLARS:
		for z: float in [-5.2, 5.2]:
			bx("enamel", x - 0.42, x + 0.42, 0.0, ROOF, z - 0.42, z + 0.42, MILK)
			bx("line", x - 0.435, x + 0.435, 2.72, 2.88, z - 0.435, z + 0.435)
			bx("shiny", x - 0.44, x + 0.44, 0.0, 0.18, z - 0.44, z + 0.44, STEEL)
			hit(x - 0.42, x + 0.42, 0.0, ROOF, z - 0.42, z + 0.42)
			for i in 4:
				at(Vector3(x, 0, z), PI * 0.5 * i, func() -> void:
					Print.strip(self, "mosaic", Vector3(-0.42, 2.30, 0.424), Vector3(0.42, 2.30, 0.424), 0.42, 0.0, 0.84 * 8.0)
					bx("c", -0.43, 0.43, 2.26, 2.30, 0.42, 0.432, Color("#c9a24a"))
					bx("c", -0.43, 0.43, ROOF - 0.30, ROOF - 0.25, 0.42, 0.435, Color("#c9a24a")))


const LINES := [TOP + 3.2, TOP + 9.0, TOP + 14.8, TOP + 20.4]
const PILLARS := [TOP + 9.0, TOP + 16.4]


static func _free_runs(a: float, b2: float, holes: Array) -> Array:
	var cuts := holes.duplicate()
	cuts.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
	var out: Array = []
	var at_ := a
	for h: Array in cuts:
		if float(h[0]) > at_ + 0.01:
			out.append([at_, h[0]])
		at_ = h[1]
	if b2 > at_ + 0.01:
		out.append([at_, b2])
	return out


# ---------------------------------------------------------------- 闸机

const LANE := 1.55                 ## 一条道隔多开
const GATES := 6                   ## 六个机身，当中五条道，正中是一条能走的

func _bar() -> void:
	at(Vector3(BAR, 0, 0), PI * 0.5, func() -> void:      # 脸朝东（外头），x 从南往北
		for i in GATES:
			var x := (i - (GATES - 1) * 0.5) * LANE
			bx("enamel", x - 0.17, x + 0.17, 0.0, 1.18, -0.92, 0.92, Color("#d9dcd8"))
			bx("c", x - 0.18, x + 0.18, 1.18, 1.24, -0.94, 0.94, INK_P)
			for e: float in [-1.0, 1.0]:      # 两头的屏：能走是绿箭头，不能走是红杠
				bx("lit", x - 0.11, x + 0.11, 0.82, 1.06, e * 0.92, e * 0.926, Color("#173230"))
				var go := (i + int(e)) % 3 != 0
				for k: float in [-1.0, 1.0]:
					if go:      # 箭头：一撇一捺搭成个尖
						r(Vector3(x + k * 0.032, 0.97, e * 0.93), Vector3(0.035, 0.105, 0.004), 0.0, 0.0, k * 0.72, Color("#5fe0b0"), "lit")
					else:
						r(Vector3(x, 0.94, e * 0.93), Vector3(0.04, 0.17, 0.004), 0.0, 0.0, k * 0.72, Color("#f0596a"), "lit")
				if go:
					bx("lit", x - 0.018, x + 0.018, 0.85, 1.0, e * 0.928, e * 0.932, Color("#5fe0b0"))
				bx("lit", x - 0.10, x + 0.10, 1.24, 1.246, e * 0.66 - 0.14, e * 0.66 + 0.14, Color("#8fe0cf"))
			bx("line", x - 0.175, x + 0.175, 0.30, 0.36, -0.925, 0.925)
			if i < GATES - 1:      # 两片扇门收在机身里，露一点红
				for e: float in [0.17, LANE - 0.17]:
					var d := 1.0 if e < 0.5 else -1.0
					bx("clear", x + e, x + e + d * 0.16, 0.40, 1.02, -0.02, 0.02, Color(1.0, 0.45, 0.45, 2.2))
			hit(x - 0.17, x + 0.17, 0.0, 1.22, -0.92, 0.92, true)
		# 两边的玻璃栏板，接到墙
		for s: float in [-1.0, 1.0]:
			var a := s * (2.5 * LANE + 0.17)
			var c := s * WIDE if s < 0 else 6.2
			_fence(minf(a, c), maxf(a, c))
		# 客服中心：靠南一间玻璃亭，两边都够得着
		_booth(8.1)
		# 顶上一条横牌
		bx("c", -2.5 * LANE, 2.5 * LANE, 2.86, 3.38, -0.10, 0.10, INK_P)
		bx("line", -2.5 * LANE, 2.5 * LANE, 2.80, 2.86, -0.10, 0.10)
		for x: float in [-3.6, 0.0, 3.6]:
			rod([Vector3(x, 3.38, 0), Vector3(x, ROOF, 0)], 0.02, STEEL_D, 5)
		sign_text("进站  请刷卡或扫码", Vector3(0.0, 3.12, 0.106), 0.0046, Color("#f6f1e6"), 34.0)
		at(Vector3.ZERO, PI, func() -> void:
			sign_text("出口", Vector3(0.0, 3.12, 0.106), 0.0056, WARN, 34.0)
			for s: int in [0, 1]:
				exits.append([sign_text("", Vector3(-2.5 if s == 0 else 2.5, 3.12, 0.106), 0.0036, Color("#f6f1e6"), 30.0), "gate", s])))


func _fence(x0: float, x1: float) -> void:
	bx("c", x0, x1, 0.0, 0.12, -0.05, 0.05, STEEL_D)
	bx("c", x0, x1, 1.16, 1.24, -0.05, 0.05, STEEL)
	bx("clear", x0, x1, 0.12, 1.16, -0.01, 0.01)
	var n := maxi(1, roundi((x1 - x0) / 1.3))
	for i in n + 1:
		var x := lerpf(x0, x1, float(i) / n)
		bx("c", x - 0.03, x + 0.03, 0.0, 1.20, -0.05, 0.05, STEEL)
	hit(x0, x1, 0.0, 1.25, -0.1, 0.1, true)


func _booth(x: float) -> void:
	var w := 1.9
	at(Vector3(x, 0, 0), 0.0, func() -> void:
		for i in 4:
			side(w * 2.0, 2.8, i, func(ww: float) -> void:
				bx("enamel", -ww * 0.5, ww * 0.5, 0.0, 1.10, -0.08, 0.0, MILK)
				bx("line", -ww * 0.5, ww * 0.5, 0.86, 0.94, 0.0, 0.01)
				bx("clear", -ww * 0.5, ww * 0.5, 1.10, 2.55, -0.05, -0.03)
				bx("c", -ww * 0.5, ww * 0.5, 2.55, 2.95, -0.10, 0.06, INK_P)
				if i % 2 == 0:
					bx("c", -ww * 0.5 - 0.1, ww * 0.5 + 0.1, 1.08, 1.14, -0.30, 0.22, Color("#8f6a49"))
					Print.part(self, "signs", 6, 8, 1, Vector3(-0.95, 2.75, 0.066), 0.30, 0.30, 0.0, 1.0)
					sign_text("客服中心", Vector3(0, 2.75, 0.068), 0.0046, Color("#f6f1e6"), 26.0))
		for a: float in [-w, w]:
			for c: float in [-1.4, 1.4]:
				bx("c", a - 0.06, a + 0.06, 0.0, 2.95, c - 0.06, c + 0.06, STEEL)
		bx("enamel", -w, w, 2.95, 3.02, -1.4, 1.4, MILK)
		bx("lit", -1.2, 1.2, 2.50, 2.54, -0.5, 0.5, LAMPC)
		bx("c", -0.5, 0.1, 1.14, 1.50, 0.86, 0.92, INK_P)
		bx("lit", -0.46, 0.06, 1.18, 1.46, 0.855, 0.86, Color("#9fd4de"))
		prop("thermos_old", Vector3(0.8, 1.14, 1.15), 0.4, 1.0)
		hit(-w, w, 0.0, 3.0, -1.45, 1.45))


# ---------------------------------------------------------------- 买票、安检、小店

func _machines() -> void:
	at(Vector3(TOP + 12.0, 0, -WIDE), 0.0, func() -> void:
		for i in 4:
			var x := -2.7 + i * 1.5
			bx("enamel", x - 0.62, x + 0.62, 0.0, 2.45, 0.0, 0.62, Color("#d9dcd8"))
			bx("line", x - 0.62, x + 0.62, 2.18, 2.45, 0.62, 0.63)
			sign_text("自动售票", Vector3(x, 2.31, 0.636), 0.0030, Color("#f6f1e6"), 16.0)
			bx("c", x - 0.48, x + 0.48, 1.24, 2.02, 0.62, 0.64, INK_P)
			Print.card(self, "screen", Vector3(x, 1.63, 0.645), 0.90, 0.72, 0.0, 1.0)
			bx("c", x - 0.44, x - 0.06, 0.98, 1.10, 0.62, 0.65, INK_P)
			for k in 8:
				bx("c", x - 0.42 + (k % 4) * 0.09, x - 0.35 + (k % 4) * 0.09, 1.045 - 0.045 * (k / 4), 1.08 - 0.045 * (k / 4), 0.65, 0.656, Color("#e9ebe6"))
			bx("lit", x + 0.16, x + 0.34, 1.02, 1.05, 0.68, 0.684, Color("#5fe0b0"))
			for s: float in [-1.0, 1.0]:
				bx("c", x + s * 0.60 - 0.02, x + s * 0.60 + 0.02, 0.10, 2.18, 0.62, 0.64, Color("#b9bec1"))
			Print.part(self, "signs", 6, 8, 1, Vector3(x, 0.32, 0.626), 0.20, 0.20, 0.0, 0.3)
			bx("c", x - 0.30, x + 0.30, 0.52, 0.78, 0.62, 0.64, INK_P)
			bx("c", x + 0.10, x + 0.40, 0.98, 1.10, 0.62, 0.68, STEEL_D)
		for i in 5:      # 排队的带子
			var x := -3.4 + i * 1.5
			pole(Vector3(x, 0, 2.5), 0.03, 1.0, STEEL_D, -1.0, 8)
			cyl("c", Vector3(x, 0, 2.5), 0.17, 0.17, 0.03, 12, STEEL_D)
			hit(x - 0.05, x + 0.05, 0.0, 1.0, 2.45, 2.55, true)
			if i % 2 == 0 and i < 4:
				bx("line", x, x + 1.5, 0.90, 0.96, 2.49, 2.51)
				hit(x, x + 1.5, 0.0, 1.0, 2.47, 2.53, true)
		hit(-3.4, 2.5, 0.0, 2.45, 0.0, 0.65))


## 安检：传送带、过人的门、一位坐着看屏的
func _check() -> void:
	at(Vector3(BAR + 4.6, 0, 1.4), 0.0, func() -> void:
		bx("enamel", -1.0, 1.0, 0.0, 1.75, -0.60, 0.60, Color("#dfe2de"))
		bx("line", -1.0, 1.0, 1.46, 1.56, 0.60, 0.612)
		bx("line", -1.0, 1.0, 1.46, 1.56, -0.612, -0.60)
		sign_text("请把包放上来", Vector3(0, 1.18, 0.615), 0.0030, INK_P, 14.0)
		for e: float in [-1.0, 1.0]:
			bx("c", e * 1.0, e * 1.012, 0.72, 1.36, -0.44, 0.44, INK_P)      # 帘子
			for k in 6:
				bx("c", e * 1.012, e * 1.02, 0.72, 1.34, -0.42 + k * 0.142, -0.30 + k * 0.142, Color("#3c3a44"))
			bx("c", e * 1.0, e * 2.3, 0.60, 0.70, -0.44, 0.44, STEEL_D)
			for k in 8:
							bx("shiny", e * (1.10 + k * 0.155), e * (1.18 + k * 0.155), 0.70, 0.73, -0.42, 0.42, STEEL)
			for z: float in [-0.38, 0.38]:
				bx("c", e * 2.2 - 0.04, e * 2.2 + 0.04, 0.0, 0.60, z - 0.04, z + 0.04, STEEL_D)
		prop("suitcase", Vector3(1.75, 0.73, 0.0), 1.4, 0.9)
		prop("suitcase_tan", Vector3(-1.7, 0.73, 0.05), 0.3, 0.8)
		hit(-1.0, 1.0, 0.0, 1.75, -0.6, 0.6)
		hit(-2.3, 2.3, 0.0, 0.9, -0.45, 0.45, true)
		# 过人的门
		for z: float in [-1.15, -2.55]:
			bx("enamel", -0.34, 0.34, 0.0, 2.72, z - 0.09, z + 0.09, Color("#c9cfd0"))
			bx("lit", 0.34, 0.35, 0.4, 2.3, z - 0.025, z + 0.025, Color("#5fe0b0"))
			hit(-0.34, 0.34, 0.0, 2.7, z - 0.09, z + 0.09)
		bx("enamel", -0.34, 0.34, 2.72, 3.02, -2.64, -1.06, Color("#c9cfd0"))
		at(Vector3(0.34, 2.87, -1.85), PI * 0.5, func() -> void: sign_text("安检", Vector3(0, 0, 0.008), 0.0040, INK_P, 20.0))
		# 看屏的桌子
		bx("c", -0.4, 0.9, 0.0, 1.0, 1.15, 1.75, Color("#8f6a49"))
		bx("c", 0.0, 0.62, 1.05, 1.48, 1.42, 1.47, INK_P)
		Print.card(self, "xray", Vector3(0.31, 1.27, 1.476), 0.56, 0.36, 0.0, 1.0)
		hit(-0.4, 0.9, 0.0, 1.0, 1.15, 1.75, true))


## 便利店：南墙上掏进去一间，亮堂堂的，货架、冰柜、关东煮
func _shop() -> void:
	at(Vector3(TOP + 12.0, 0, WIDE), PI, func() -> void:
		var w := 3.2
		var deep := 3.0
		bx("shop_wall", -w, w, 0.0, 2.9, -deep - 0.1, -deep)
		for s: float in [-1.0, 1.0]:
			bx("shop_wall", s * w, s * (w + 0.1), 0.0, 2.9, -deep, 0.0)
		bx("ceil", -w, w, 2.9, 3.0, -deep, 0.0, CEIL_LIT)
		bx("yard_ground", -w, w, -0.05, 0.004, -deep, 0.0)
		hit(-w, w, 0.0, 3.0, -deep - 0.3, -deep)
		for s: float in [-1.0, 1.0]:
			hit(s * w, s * (w + 0.3), 0.0, 3.0, -deep, 0.0)
		hit(-w, w, -0.4, 0.0, -deep, 0.0)
		for z: float in [-0.9, -2.1]:
			bx("lit", -w + 0.3, w - 0.3, 2.84, 2.90, z - 0.08, z + 0.08, LAMPC)
		# 门头
		bx("line", -w - 0.1, w + 0.1, 2.9, 3.34, 0.0, 0.16)
		Print.part(self, "signs", 3, 8, 1, Vector3(-2.72, 3.12, 0.166), 0.30, 0.30, 0.0, 1.0)
		sign_text("津津便利", Vector3(-1.4, 3.12, 0.168), 0.0058, Color("#f6f1e6"), 40.0)
		sign_text("早六点到末班车", Vector3(1.5, 3.12, 0.168), 0.0030, Color("#f6f1e6"), 18.0)
		for i in 9:
			bx("lit", -w + i * 0.72, -w + 0.36 + i * 0.72, 2.84, 2.90, 0.06, 0.16, Color("#D9485F") if i % 2 else Color("#f6f1e6"))
		# 里头：两面货架、一排冰柜、柜台
		_shelf_goods(-w + 0.1, w - 2.1, 0.2, 2.1, -deep + 0.02)
		bx("c", w - 1.95, w - 0.1, 0.0, 2.2, -deep, -deep + 0.62, INK_P)
		for k in 2:
			Print.card(self, "fridge", Vector3(w - 1.47 + k * 0.92, 1.2, -deep + 0.625), 0.84, 1.86, 0.0, 1.0)
			bx("c", w - 1.90 + k * 0.92, w - 1.86 + k * 0.92, 0.2, 2.15, -deep + 0.62, -deep + 0.68, STEEL)
		bx("c", -w + 0.05, -0.5, 0.0, 1.06, -1.05, -0.45, Color("#c9a06a"))
		bx("enamel", -w, -0.4, 1.06, 1.12, -1.12, -0.38, MILK)
		bx("line", -w + 0.05, -0.5, 0.72, 0.84, -0.45, -0.44)
		prop("cash_register", Vector3(-1.2, 1.12, -0.75), PI, 1.0)
		bx("shiny", -2.9, -2.0, 1.12, 1.26, -0.95, -0.55, STEEL)
		for k in 6:
			cyl("c", Vector3(-2.78 + (k % 3) * 0.3, 1.24, -0.86 + (k / 3) * 0.22), 0.06, 0.06, 0.10, 8, [Color("#d98a3c"), Color("#f0e0b8"), Color("#b5533c")][k % 3])
		vapor(Vector3(-2.45, 1.28, -0.74), 0.8, 0.8, Color(0.97, 0.95, 0.92), 0.5)
		hit(-w, -0.4, 0.0, 1.1, -1.1, -0.4, true)
		# 当中一只矮货架
		bx("c", 0.9, 2.5, 0.0, 0.16, -1.25, -0.65, STEEL_D)
		for j in 3:
			bx("enamel", 0.9, 2.5, 0.40 + j * 0.36, 0.43 + j * 0.36, -1.22 + j * 0.05, -0.68 - j * 0.05, MILK)
			for s: float in [-1.0, 1.0]:
				var zz := -0.95 + s * (0.24 - j * 0.05)
				bx("flat", 0.94, 2.46, 0.43 + j * 0.36, 0.64 + j * 0.36, minf(zz, zz - s * 0.10), maxf(zz, zz - s * 0.10), Color("#a98a6c"))
				Print.card(self, "goods", Vector3(1.7, 0.57 + j * 0.36, zz + s * 0.006), 1.56, 0.32, 0.0 if s > 0 else PI, 0.55)
		hit(0.9, 2.5, 0.0, 1.3, -1.2, -0.7, true)
		_add_lamp(Vector3(0, 2.4, 0.9), Color(1.0, 0.88, 0.68), 5.2, 0.9, 0.9))


## 靠墙的货架：一层一条画片，前头一道搁板边
func _shelf_goods(x0: float, x1: float, y0: float, y1: float, z: float) -> void:
	var y := y0
	var n := maxi(1, roundi((x1 - x0) / 1.9))
	var j := 0
	bx("c", x0, x1, y0, y1 + 0.28, z, z + 0.20, Color("#6d5646"))
	while y < y1:
		bx("enamel", x0, x1, y - 0.03, y, z, z + 0.36, MILK)
		var m := n + j % 2      # 隔一层错开，不一列一列对着
		for i in m:
			var w := (x1 - x0) / m
			Print.card(self, "goods", Vector3(x0 + (i + 0.5) * w, y + 0.215, z + 0.30), w, 0.43, 0.0, 0.75, [Color.WHITE, Color(1.0, 0.94, 0.90), Color(0.92, 0.98, 1.0)][(i + j * 2) % 3])
		y += 0.47
		j += 1


# ---------------------------------------------------------------- 东墙的壁画、零碎

var mural_at := Transform3D.IDENTITY

func _east_wall() -> void:
	at(Vector3(FAR, 0, 0), -PI * 0.5, func() -> void:
		bx(ns("panel"), -WIDE, WIDE, 0.0, ROOF, -0.2, 0.0)
		hit(-WIDE, WIDE, 0.0, ROOF, -0.4, 0.0)
		bx("c", -WIDE, WIDE, 0.0, 0.16, 0.0, 0.04, STEEL_D)
		bx("c", -6.6, 6.6, 0.52, 3.54, 0.0, 0.05, Color("#8f6a49"))      # 壁画的框，画另搭（换站就换画）
		mural_at = frame * Transform3D(Basis(), Vector3(0, 0, 0.05))
		bx("lit", -6.3, 6.3, 3.66, 3.70, 0.30, 0.36, LAMPC)
		bx("c", -6.4, 6.4, 3.70, 3.76, 0.26, 0.40, STEEL_D)
		for e: float in [-5.0, 0.0, 5.0]:
			bx("c", e - 0.02, e + 0.02, 3.70, 3.74, 0.0, 0.30, STEEL_D)
		for s: float in [-1.0, 1.0]:      # 画底下两条长凳
			bx("line", s * 3.2 - 1.3, s * 3.2 + 1.3, 0.44, 0.52, 0.30, 0.80)
			for e: float in [-1.0, 1.0]:
				bx("c", s * 3.2 + e - 0.05, s * 3.2 + e + 0.05, 0.0, 0.44, 0.36, 0.74, STEEL_D)
			hit(s * 3.2 - 1.3, s * 3.2 + 1.3, 0.0, 0.52, 0.3, 0.8, true)
		prop("monstera", Vector3(-7.6, 0, 0.7), 0.3, 1.25)
		prop("snake_plant", Vector3(7.5, 0, 0.6), 0.9, 1.25)
		hit(-8.1, -7.1, 0.0, 1.4, 0.2, 1.2, true)
		hit(7.1, 8.0, 0.0, 1.4, 0.2, 1.1, true))


func _hall_bits() -> void:
	# 出闸机正对着的指路牌，两个口各往哪边
	hanging(TOP + 13.0, 3.0, 0.0, -PI * 0.5, 5.6, [["A", -2.35, 0.0062, "warn"], ["←", -1.75, 0.0074], ["→", 1.75, 0.0074], ["B", 2.35, 0.0062, "warn"]],
		[["进站", 0.0, 0.0060, "line"], ["↑", -0.95, 0.0074]], ROOF)
	at(Vector3(TOP + 13.0, 3.0, 0.0), -PI * 0.5, func() -> void:
		for s: int in [0, 1]:
			exits.append([sign_text("", Vector3(-0.85 if s == 0 else 0.85, 0.0, 0.082), 0.0032, Color("#f6f1e6"), 26.0), "way", s]))
	# 墙上的线路图、这一带的图
	at(Vector3(TOP + 5.4, 0, -WIDE), 0.0, func() -> void:
		bx("c", -1.5, 1.5, 0.86, 2.64, 0.0, 0.06, INK_P)
		bx("lit", -1.44, 1.44, 0.92, 2.58, 0.06, 0.066, Color("#f4eee1"))
		line_map(0.0, 1.72, 0.068, 2.7))
	at(Vector3(TOP + 2.2, 0, WIDE), PI, func() -> void:
		prop("payphone", Vector3(0.9, 1.35, 0.22), 0.0, 1.25)
		prop("extinguisher", Vector3(-0.6, 0, 0.36), 0.2)
		prop("fire_alarm", Vector3(-0.6, 1.8, 0.02), 0.0, 1.3))
	prop("trash_bins", Vector3(TOP + 8.0, 0, 5.2), PI * 0.5, 1.0)
	hit(TOP + 7.75, TOP + 8.25, 0.0, 0.9, 4.7, 5.7, true)
	for q: Array in [[TOP + 9.5, -4.6, 2.2], [TOP + 16.9, 4.6, -0.8]]:
		prop("cctv", Vector3(q[0], 3.15, q[1]), q[2], 0.8)
	# 地上贴的换乘线：从楼梯口引到闸机，再分到两个口
	for s: float in [-1.0, 1.0]:
		var c := Color("#2E8B7A") if s < 0 else Color("#D9485F")
		bx("flat", BAR + 1.2, FAR - 2.8 + s * 0.1, 0.0, 0.006, s * 0.55 - 0.07 - 2.2, s * 0.55 + 0.07 - 2.2, c)
		bx("flat", FAR - 2.87 + s * 0.1, FAR - 2.73 + s * 0.1, 0.0, 0.0065, minf(s * 0.55 - 2.2, s * WIDE), maxf(s * 0.55 - 2.2, s * WIDE), c)
	# 盲道：从楼梯口直走
	for i in int((BAR - TOP - 1.6) / 0.5):
		bx("flat", TOP + 0.4 + i * 0.5, TOP + 0.86 + i * 0.5, 0.0, 0.01, -0.95, -0.5, WARN)


# ---------------------------------------------------------------- 通到街上

## 一条通道，往 +Z 走出去再上楼梯。s = 1 是南边的 B 口；-1 整个转过去，是北边的 A 口
func _passage(s: int) -> void:
	var flip := float(s)
	var x0 := minf(WAY[0] * flip, WAY[1] * flip)
	var x1 := maxf(WAY[0] * flip, WAY[1] * flip)
	var cx := (x0 + x1) * 0.5
	var z0 := WIDE
	var z1 := WIDE + OUT
	var z2 := z1 + UP
	var z3 := z2 + 2.2
	bx("floor_h", x0, x1, -0.06, 0.0, z0, z1)
	hit(x0, x1, -0.4, 0.0, z0, z1)
	bx("ceil", x0, x1, 3.1, 3.3, z0, z1, Color("#8f8296"))
	bx("ceil", cx - 0.6, cx + 0.6, 3.09, 3.1, z0 + 0.1, z1, Color("#cdbfc0"))
	hit(x0, x1, 3.1, 3.5, z0, z1)
	bx("lit", cx - 0.10, cx + 0.10, 3.06, 3.10, z0 + 0.3, z1 - 0.2, LAMPC)
	for e: float in [-1.0, 1.0]:
		var wx := x0 if e < 0 else x1
		bx("redtile", wx + (0.0 if e > 0 else -0.2), wx + (0.2 if e > 0 else 0.0), 0.0, RISE + 3.2, z0, z3)
		hit(wx + (0.0 if e > 0 else -0.4), wx + (0.4 if e > 0 else 0.0), 0.0, RISE + 3.2, z0, z3)
		at(Vector3(wx, 0, (z0 + z1) * 0.5), -PI * 0.5 * e, func() -> void:
			lightbox(-1.55, 1.65, 0.0, s + 2 + int(e), 2.5, 1.45)
			lightbox(1.55, 1.65, 0.0, s + 4 + int(e), 2.5, 1.45)
			Print.strip(self, "mosaic", Vector3(-OUT * 0.5, 2.62, 0.012), Vector3(OUT * 0.5, 2.62, 0.012), 0.30))
		rod([Vector3(wx - e * 0.10, 0.95, z1 - 0.2), Vector3(wx - e * 0.10, RISE + 0.95, z2), Vector3(wx - e * 0.10, RISE + 0.95, z2 + 0.6)], 0.035, STEEL, 6)
	var n := 12
	at(Vector3(cx, 0, z1), PI, func() -> void:
		var w := (x1 - x0) * 0.5
		for i in n:
			var y := RISE * (i + 1) / n
			var z := -UP * i / n
			bx("stone", -w, w, y - RISE / n, y, z - UP / n, z)
			bx("flat", -w, w, y, y + 0.004, z - 0.07, z - 0.01, WARN if i in [0, n - 1] else INK_P)
		ramp(-w, w, 0.0, 0.0, -UP, RISE)
		bx("walk", -w, w, RISE - 0.1, RISE, -UP - 12.0, -UP)
		hit(-w, w, RISE - 0.4, RISE, -UP - 2.6, -UP)
		# 楼梯顶上的棚：前头一截是玻璃，天光落下来
		quad("ceil", Vector3(-w, 3.1, 0), Vector3(w, 3.1, 0), Vector3(w, 3.1 + 1.5, -3.0), Vector3(-w, 3.1 + 1.5, -3.0), Vector3(0, -1, -0.5).normalized(), Color("#e9dfd8"))
		for k in 4:
			var z := -3.0 - k * 1.3
			bx("line", -w, w, RISE + 2.95, RISE + 3.10, z - 0.06, z + 0.06)
		for e: float in [-w, w]:
			bx("line", minf(e, e * 0.97), maxf(e, e * 0.97), RISE + 2.95, RISE + 3.10, -7.0, -3.0)
		hit(-w, w, RISE + 3.3, RISE + 3.6, -8.4, -2.6)
		hit(-w, w, RISE, RISE + 3.3, -UP - 2.3, -UP - 2.1)      # 到头了：过去就是街，由 metro3d.gd 的 gate_at 接走
		_outside(w, -UP - 2.2, s)
		bx("c", -w, w, 2.62, 3.02, 0.02, 0.10, INK_P)
		at(Vector3(0, 0, 0.0), 0.0, func() -> void:
			exits.append([sign_text("", Vector3(0, 2.82, 0.108), 0.0040, WARN, 24.0), "mouth", 0 if s < 0 else 1])))


## 楼梯顶上看得见的那一小片街：天是真的；房子、树只画个剪影，自己带明暗，跟着钟点变深浅（metro3d.dress）
func _outside(w: float, z: float, s: int) -> void:
	bx("out", -16.0, 16.0, RISE - 0.1, RISE - 0.01, z - 16.0, z - 0.02, Color("#b7ab9c"))
	var tones := [Color("#e0c7a4"), Color("#b8705c"), Color("#cdb9a0"), Color("#c98f6e")]
	for k in 4:
		var x := -10.5 + k * 7.0
		var h: float = RISE + [5.2, 8.4, 6.0, 9.6][(k + (1 if s > 0 else 0)) % 4]
		var c: Color = tones[(k + s + 4) % 4]
		bx("out", x - 3.3, x + 3.3, RISE, h, z - 17.0, z - 11.5, c)
		bx("out", x - 3.5, x + 3.5, h, h + 0.3, z - 17.0, z - 11.2, c.darkened(0.35))
		bx("out", x + 1.9, x + 3.3, RISE, h, z - 11.5, z - 11.48, c.darkened(0.16))
		for f_ in int((h - RISE - 1.0) / 2.4):
			for j in 3:
				bx("out_win", x - 2.5 + j * 1.9, x - 1.4 + j * 1.9, RISE + 1.1 + f_ * 2.4, RISE + 2.4 + f_ * 2.4, z - 11.47, z - 11.44, Color("#6f8a92") if (k + f_ + j) % 3 else Color("#8fa6a8"))
	var tx := -1.5 * s
	cyl("out", Vector3(tx, RISE, z - 5.5), 0.16, 0.11, 2.8, 8, Color("#5d4a44"))
	for q: Array in [[0.0, 3.5, 1.5], [-1.1, 3.0, 1.1], [1.1, 3.2, 1.2], [0.2, 4.5, 1.1]]:
		ell(Vector3(tx + float(q[0]), RISE + float(q[1]), z - 5.5), Vector3.ONE * float(q[2]), Color("#3f7a5c"), 12, 8, "out")
		ell(Vector3(tx + float(q[0]) + 0.25, RISE + float(q[1]) + 0.25, z - 5.3), Vector3.ONE * float(q[2]) * 0.86, Color("#76aa6c"), 12, 8, "out")
