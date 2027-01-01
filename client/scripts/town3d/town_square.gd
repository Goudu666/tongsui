extends "res://scripts/town3d/town_avenue.gd"
## 第 4 块「市中心」的西半边（docs/TOWN3D.md）：电影院和影院广场、钟楼空地、图书馆。
## 影院街南边一溜大楼脸朝北、背阴，靠灯牌、橱窗、跑马灯招人；对过的楼吃太阳。抬头认路：西头钟楼，当中百货的绿铜顶。

const IVORY := Color("#f0e2c4")
const GOLD := Color("#e2b04a")


static func in_square(w: Dictionary) -> bool:
	var m := _mid(w)
	return Rect2(-31.0, -73.0, 51.0, 26.5).has_point(m)


func square() -> void:
	_cinema()
	_cinema_back()
	_cinema_square()
	_clock_green()
	_library()
	_square_walls()


# ---------------------------------------------------------------- 公用

## 大楼上的窗：洞已经留好，里头一扇。kind 0 两扇木窗、1 大玻璃、2 亮着灯
func _zx_sash(x: float, y: float, w: float, h: float, col: Color, kind := 0) -> void:
	bx("glass", x - w * 0.5, x + w * 0.5, y, y + h, -0.17, -0.16, Color(_rng.randf(), _rng.randf(), 0.95 if kind == 2 else _rng.randf()))
	frame_in("enamel", x - w * 0.5, x + w * 0.5, y, y + h, 0.045, -0.17, -0.05, col.darkened(0.10))
	frame_in("enamel", x - w * 0.5 + 0.045, x + w * 0.5 - 0.045, y + 0.045, y + h - 0.045, 0.035, -0.17, -0.09, col)
	if kind != 1:
		bit("enamel", x - 0.032, x + 0.032, y, y + h, -0.16, -0.085, FF | RR | LL, col)
		bit("enamel", x - 0.011, x + 0.011, y + 0.05, y + h - 0.05, -0.085, -0.068, FF | RR | LL, col.lightened(0.08))
	bit("enamel", x - w * 0.5 + 0.045, x + w * 0.5 - 0.045, y + h * 0.68, y + h * 0.68 + 0.055, -0.16, -0.08, FF | UU | DD, col)


## 一层楼一排窗：在 x0 到 x1 里摆 n 扇，交出洞的单子；窗自己另喊 _sash_row
static func _sash_holes(x0: float, x1: float, n: int, y: float, w: float, h: float) -> Array:
	var out: Array = []
	for k in n:
		out.append(["gap", lerpf(x0, x1, (k + 0.5) / n) - w * 0.5, y, w, h])
	return out


func _sash_row(x0: float, x1: float, n: int, y: float, w: float, h: float, col: Color, sill := true, arched := false) -> void:
	for k in n:
		var x := lerpf(x0, x1, (k + 0.5) / n)
		_zx_sash(x, y, w, h, col, 2 if (k * 7 + int(y * 3.0)) % 4 == 1 else 0)
		if sill:
			weathered("stone", x - w * 0.5 - 0.10, x + w * 0.5 + 0.10, y, -0.17, 0.13, 0.03, 0.08)
		if arched:
			prism(arc(x, y + h, w * 0.5 + 0.14, w * 0.5 + 0.10, 10), 0.0, 0.09, Color.WHITE, Transform3D.IDENTITY, "ivory")
			prism(arc(x, y + h, w * 0.5 - 0.04, w * 0.5 - 0.08, 10), 0.09, 0.11, Color("#7fa39a"), Transform3D.IDENTITY, "enamel")
			bx("lime", x - 0.08, x + 0.08, y + h + w * 0.5 - 0.06, y + h + w * 0.5 + 0.22, 0.02, 0.15)


## 一圈小灯泡，从 a 到 c 匀着摆
func _bulbs(a: Vector3, c: Vector3, step := 0.34, cols: Array = [Color("#ffe2a0")]) -> void:
	var n := maxi(1, int(a.distance_to(c) / step))
	for k in n + 1:
		ell(a.lerp(c, float(k) / n), Vector3.ONE * 0.05, cols[k % cols.size()], 6, 4, "lamp")


## 竖着伸出墙来的大灯牌：两面都看得见，越往上越招人。p 是贴墙那条边的底下
func _tall_sign(p: Vector3, text: String, h: float, w: float, body: Color, tube_: Color, ink := Color("#fff3d0")) -> void:
	at(p, 0.0, func() -> void:
		bx("c", -0.16, 0.16, 0.0, h, 0.15, 0.15 + w, body)
		for y: float in [0.3, h - 0.4]:
			rod([Vector3(0, y, 0), Vector3(0, y, 0.2)], 0.04, IRON, 5)
		for s: float in [-1.0, 1.0]:
			for e: Array in [[0.06, 0.11, 0.22, 0.10 + w - 0.02], [h - 0.11, h - 0.06, 0.22, 0.10 + w - 0.02]]:
				bx("lamp", s * 0.16, s * 0.19, e[0], e[1], e[2], e[3], tube_)
			for z: float in [0.21, 0.07 + w]:
				bx("lamp", s * 0.16, s * 0.19, 0.06, h - 0.06, z, z + 0.05, tube_)
			at(Vector3(s * 0.20, h * 0.5, 0.15 + w * 0.5), PI * 0.5 * s, func() -> void:
				var n := text.length()
				for k in n:
					words(text[k], Vector3(0, (n * 0.5 - k - 0.5) * (h - 0.5) / n, 0.01), minf((h - 0.5) / n, w) * 0.0125, ink, 110.0).shaded = false)
		halo(Vector3(0, h * 0.5, 0.2 + w), h * 0.42, tube_, 0.6))


## 手绘的大海报，z 往外一层两厘米，远看不打架
func _big_poster(x: float, y: float, w: float, h: float, z: float, which: int) -> void:
	var x0 := x - w * 0.5
	var x1 := x + w * 0.5
	var y0 := y - h * 0.5
	var y1 := y + h * 0.5
	var flat_ := func(poly: Array, lift: float, col: Color) -> void:
		prism(poly, z + lift, z + lift + 0.012, col, Transform3D.IDENTITY, "flat")
	bx("wood", x0 - 0.12, x1 + 0.12, y0 - 0.12, y1 + 0.12, z - 0.10, z - 0.01)
	match which % 4:
		0:      # 河上的灯：黄昏的河、铁桥、两个人
			bx("flat", x0, x1, y0, y1, z - 0.01, z, Color("#e8894a"))
			bx("flat", x0, x1, y0 + h * 0.62, y1, z, z + 0.008, Color("#d9485f"))
			flat_.call(arc(x + w * 0.24, y0 + h * 0.46, h * 0.20, h * 0.20, 20), 0.012, Color("#fbe3a0"))
			bx("flat", x0, x1, y0, y0 + h * 0.44, z + 0.03, z + 0.042, Color("#2f6f7a"))
			for k in 5:
				bx("flat", x + w * 0.24 - w * (0.05 + 0.02 * k), x + w * 0.24 + w * (0.05 + 0.02 * k), y0 + h * (0.40 - 0.035 * k), y0 + h * (0.412 - 0.035 * k), z + 0.045, z + 0.05, Color("#fbd58a"))
			for k in 5:
				rod([Vector3(x0 + w * 0.2 * k, y0 + h * 0.44, z + 0.05), Vector3(x0 + w * (0.2 * k + 0.1), y0 + h * 0.60, z + 0.05), Vector3(x0 + w * (0.2 * k + 0.2), y0 + h * 0.44, z + 0.05)], 0.03, Color("#3a2f46"), 4)
			bx("flat", x0, x1, y0 + h * 0.43, y0 + h * 0.455, z + 0.05, z + 0.08, Color("#3a2f46"))
			_head(x - w * 0.27, y0 + h * 0.46, z + 0.08, h * 0.145, "short", Color("#2E8B7A"), Color("#f0c09a"), 9.0)
			_head(x - w * 0.02, y0 + h * 0.38, z + 0.18, h * 0.135, "bob", Color("#D9485F"), Color("#f4cba8"), 9.0)
			words("河上的灯", Vector3(x + w * 0.24, y0 + h * 0.115, z + 0.10), h * 0.0044, Color("#fff3d0"), 90.0)
		1:      # 北站来信：一列火车冲着人开过来
			bx("flat", x0, x1, y0, y1, z - 0.01, z, Color("#f0c65a"))
			for k in 9:
				var a := 0.15 + k * 0.355
				var c := Vector2(x - w * 0.1, y0 + h * 0.38)
				var far_ := h * 0.5
				var q0 := c + Vector2(cos(a), sin(a)) * far_ * 1.05
				var q1 := c + Vector2(cos(a + 0.16), sin(a + 0.16)) * far_ * 1.05
				flat_.call([c, Vector2(clampf(q0.x, x0, x1), minf(q0.y, y1)), Vector2(clampf(q1.x, x0, x1), minf(q1.y, y1))], 0.006, Color("#e88a3c"))
			flat_.call([Vector2(x0 + w * 0.02, y0), Vector2(x0 + w * 0.66, y0), Vector2(x0 + w * 0.56, y0 + h * 0.52), Vector2(x0 + w * 0.20, y0 + h * 0.52)], 0.03, Color("#2c3442"))
			flat_.call(arc(x - w * 0.12, y0 + h * 0.34, h * 0.13, h * 0.13, 18, 0.0, TAU - 0.35), 0.05, Color("#c9352c"))
			flat_.call(arc(x - w * 0.12, y0 + h * 0.34, h * 0.07, h * 0.07, 16, 0.0, TAU - 0.35), 0.07, Color("#fff0c0"))
			flat_.call([Vector2(x0 + w * 0.02, y0), Vector2(x0 + w * 0.66, y0), Vector2(x0 + w * 0.60, y0 + h * 0.12), Vector2(x0 + w * 0.10, y0 + h * 0.12)], 0.07, Color("#c9352c"))
			_head(x + w * 0.28, y0 + h * 0.56, z + 0.08, h * 0.155, "cap", Color("#4a6248"), Color("#eebf9c"), 9.0)
			words("北站来信", Vector3(x + w * 0.18, y0 + h * 0.10, z + 0.16), h * 0.0044, Color("#fff3d0"), 90.0)
		2:      # 十八岁那年：一张大脸、一辆车、满天的风筝
			bx("flat", x0, x1, y0, y1, z - 0.01, z, Color("#3f9a9e"))
			flat_.call([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y0 + h * 0.30), Vector2(x0 + w * 0.5, y0 + h * 0.40), Vector2(x0, y0 + h * 0.26)], 0.01, Color("#8fc06a"))
			for q: Array in [[0.16, 0.80, Color("#f2b13e")], [0.34, 0.90, Color("#d9485f")], [0.88, 0.84, Color("#f4eee1")]]:
				var c := Vector2(x0 + w * float(q[0]), y0 + h * float(q[1]))
				flat_.call([c + Vector2(0, -h * 0.07), c + Vector2(h * 0.05, 0), c + Vector2(0, h * 0.05), c + Vector2(-h * 0.05, 0)], 0.02, q[2])
			_head(x + w * 0.10, y0 + h * 0.52, z + 0.05, h * 0.20, "braids", Color("#f4eee1"), Color("#f4cba8"), 9.0)
			words("十八岁\n那年", Vector3(x0 + w * 0.22, y0 + h * 0.36, z + 0.16), h * 0.0042, Color("#fff3d0"), 90.0)
		3:      # 武侠片：月亮、屋脊、一个人影
			bx("flat", x0, x1, y0, y1, z - 0.01, z, Color("#33405f"))
			flat_.call(arc(x + w * 0.14, y0 + h * 0.64, h * 0.26, h * 0.26, 24, 0.0, TAU - 0.26), 0.01, Color("#f6e6a6"))
			flat_.call([Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y0 + h * 0.22), Vector2(x0 + w * 0.72, y0 + h * 0.34), Vector2(x0 + w * 0.30, y0 + h * 0.20), Vector2(x0, y0 + h * 0.34)], 0.03, Color("#1f2433"))
			flat_.call([Vector2(x + w * 0.06, y0 + h * 0.28), Vector2(x + w * 0.20, y0 + h * 0.28), Vector2(x + w * 0.165, y0 + h * 0.62), Vector2(x + w * 0.10, y0 + h * 0.62)], 0.05, Color("#8a2f3a"))
			flat_.call(arc(x + w * 0.133, y0 + h * 0.67, h * 0.055, h * 0.06, 12, 0.0, TAU - 0.5), 0.05, Color("#1f2433"))
			rod([Vector3(x + w * 0.02, y0 + h * 0.40, z + 0.08), Vector3(x + w * 0.34, y0 + h * 0.60, z + 0.08)], 0.02, Color("#e9eef0"), 4)
			words("夜\n渡\n关", Vector3(x0 + w * 0.18, y0 + h * 0.60, z + 0.08), h * 0.0046, Color("#f4eee1"), 90.0)


# ---------------------------------------------------------------- 电影院

const CINE_F := 6.9

## 梅红的墙、奶油色的棱子，一圈跑马灯的雨搭，三张手绘海报，一块竖灯牌；门厅敞亮，台阶上坐人
func _cinema() -> void:
	var o := lot_of("电影院")
	var l: float = o.long
	at(o.at, float(o.yaw) + PI, func() -> void:
		var F := CINE_F
		for i: int in [1, 2, 3]:
			side(l, F * 2.0, i, func(w: float) -> void:
				var it: Array = [["pipe", -w * 0.5 + 0.7], ["pipe", w * 0.5 - 0.7], ["ivy", -w * 0.22, 4.4, 1.8, 3.4, 220]]
				for k in 3:
					it.append(["high", w * (0.12 + 0.14 * k), 6.9, 1.0, 0.7])
				face(w, 9.3, "redbrick", it, true, true)
				bx("stone", -w * 0.5, w * 0.5, 4.6, 4.78, 0.0, 0.07))
		bx("cellar", -l * 0.5 + 0.28, l * 0.5 - 0.28, 0.0, 9.2, -F + 0.28, F - 2.5)
		bx("felt", -l * 0.5, l * 0.5, 9.2, 9.32, -F, F - 0.3)
		bx("redbrick", -4.0, 4.6, 9.3, 11.4, -F + 0.6, -F + 5.4)      # 台口上头高出来的一截
		bx("felt", -4.1, 4.7, 11.4, 11.5, -F + 0.5, -F + 5.5)
		# 正脸：底下留门厅和售票窗，上头整面挂海报
		at(Vector3(0, 0, F), 0.0, func() -> void:
			wall("rosewall", -l * 0.5, l * 0.5, 0.0, 9.3, 0.0, 0.34, [Rect2(-4.0, -0.1, 5.8, 3.5), Rect2(2.55, 1.0, 1.3, 1.5), Rect2(5.0, 0.8, 3.4, 1.9)])
			_cinema_front(l)))


func _cinema_front(l: float) -> void:
	bx("rosewall", -l * 0.5, l * 0.5, 4.3, 9.4, 0.0, 0.10)
	for e: Array in [[-l * 0.5, -4.0, 0.34, 3.5], [1.8, 2.55, 0.34, 3.5], [3.85, 5.0, 0.34, 3.5], [8.4, l * 0.5, 0.34, 3.5], [2.55, 3.85, 0.34, 1.0], [2.55, 3.85, 2.5, 3.5], [5.0, 8.4, 0.34, 0.8], [5.0, 8.4, 2.7, 3.5]]:
		bx("rosewall", e[0], e[1], e[2], e[3], 0.0, 0.06)
	bx("stone", -l * 0.5, -4.0, 0.0, 0.5, 0.0, 0.10)
	bx("stone", 1.8, l * 0.5, 0.0, 0.5, 0.0, 0.10)
	# 一层层缩上去的女儿墙，当中最高
	for e: Array in [[l * 0.5, 10.0], [6.4, 10.5], [3.4, 11.0]]:
		bx("rosewall", -float(e[0]), float(e[0]), 9.3, e[1], -0.34, 0.06)
		bx("ivory", -float(e[0]) - 0.06, float(e[0]) + 0.06, float(e[1]), float(e[1]) + 0.14, -0.38, 0.16)
	# 竖着的奶油色棱子：从雨搭一直顶到天
	for s: float in [-1.0, 1.0]:
		for q: Array in [[2.95, 11.5, 0.42], [3.35, 11.0, 0.30], [7.55, 10.5, 0.30]]:
			bx("ivory", s * float(q[0]) - 0.13, s * float(q[0]) + 0.13, 4.3, q[1], 0.06, 0.06 + float(q[2]))
		bx("lamp", s * 2.95 - 0.035, s * 2.95 + 0.035, 4.5, 11.3, 0.48, 0.51, Color("#ffcf7a"))
	# 三张海报
	_big_poster(0.0, 6.85, 5.0, 3.5, 0.26, 0)
	_big_poster(5.45, 6.75, 3.5, 3.1, 0.22, 1)
	_big_poster(-5.45, 6.75, 3.5, 3.1, 0.22, 3)
	for x: float in [-5.45, 0.0, 5.45]:      # 照海报的灯
		for s: float in [-0.9, 0.9]:
			rod([Vector3(x + s, 9.0, 0.10), Vector3(x + s, 9.25, 0.75), Vector3(x + s, 9.05, 0.95)], 0.022, IRON, 5)
			cyl("enamel", Vector3(x + s, 8.90, 0.95), 0.17, 0.05, 0.18, 8, Color("#3a2f46"))
	_add_lamp(Vector3(0.0, 6.9, 2.3), Color(1.0, 0.82, 0.56), 9.0, 1.3, 0.35, HIGH_LAMP)
	# 店名立在最高处
	for k in 4:
		var x := -1.95 + k * 1.3
		bx("c", x - 0.05, x + 0.05, 10.9, 11.3, -0.02, 0.04, IRON)
		words("河畔影院"[k], Vector3(x, 11.95, 0.1), 0.0150, Color("#ffe9a8"), 130.0).shaded = false
		at(Vector3(x, 11.95, 0.04), PI, func() -> void: words("河畔影院"[k], Vector3(0, 0, 0.04), 0.0150, Color("#7a4a3a"), 90.0))
	halo(Vector3(0, 11.9, 0.5), 2.6, Color(1.0, 0.72, 0.42), 0.55)
	# 雨搭：两头圆，底下一排排灯泡，边上一圈跑马灯和片名灯箱
	var plan: Array = [Vector2(-6.6, 0.0), Vector2(6.6, 0.0)]
	for k in 7:
		var a := PI * 0.5 * k / 6.0
		plan.append(Vector2(5.2 + cos(a) * 1.4, 0.9 + sin(a) * 1.4))
	for k in 7:
		var a := PI * 0.5 + PI * 0.5 * k / 6.0
		plan.append(Vector2(-5.2 + cos(a) * 1.4, 0.9 + sin(a) * 1.4))
	var lie := Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 4.28, 0))
	prism(plan, 0.0, 0.66, IVORY, lie, "enamel")
	prism(plan, 0.66, 0.70, Color("#4a2f3c"), lie, "enamel")
	bx("lamp", -5.1, 5.1, 3.68, 4.16, 2.30, 2.34, Color("#fff3d8"))
	words("今日放映  《河上的灯》  13:30  15:20  19:00  20:50", Vector3(0, 3.92, 2.36), 0.0078, Color("#33292c"), 60.0).shaded = false
	var edge: Array = plan.slice(2)
	for y: float in [3.63, 4.22]:
		for k in edge.size() - 1:
			var u := edge[k] as Vector2
			var v := edge[k + 1] as Vector2
			_bulbs(Vector3(u.x, y, u.y + 0.04), Vector3(v.x, y, v.y + 0.04), 0.30, [Color("#ffe2a0"), Color("#ff9f7a")])
	for z: float in [0.6, 1.2, 1.8]:
		_bulbs(Vector3(-5.4, 3.55, z), Vector3(5.4, 3.55, z), 0.9)
	for x: float in [-3.6, 1.6]:
		_add_lamp(Vector3(x, 3.1, 1.5), Color(1.0, 0.80, 0.52), 8.5, 1.9, 0.75)
	halo(Vector3(0, 3.9, 2.8), 3.2, Color(1.0, 0.76, 0.46), 0.5)
	# 门厅：四扇玻璃门缩在里头，地上红毯，两边剧照
	var dim := Color("#7a3a44")
	bx("hall_up", -4.0, 1.8, 0.0, 3.5, -2.30, -2.22)
	for x: float in [-4.0, 1.74]:
		bx("hall_up", x, x + 0.06, 0.0, 3.5, -2.3, 0.0)
	bx("lime", -4.0, 1.8, 3.4, 3.5, -2.3, 0.0)
	bx("walk", -4.0, 1.8, 0.30, 0.34, -2.3, 0.10)
	bx("flat", -2.6, 0.4, 0.34, 0.35, -2.2, 0.05, Color("#b8323c"))
	for k in 4:
		var x := -3.25 + k * 1.42
		bx("hall_up", x - 0.60, x + 0.60, 0.36, 2.7, -2.20, -2.18)
		bx("flat", x - 0.60, x + 0.60, 0.36, 1.1, -2.18, -2.175, Color("#a8565a"))
		quad("flat", Vector3(x - 0.5, 1.5, -2.17), Vector3(x - 0.2, 1.5, -2.17), Vector3(x + 0.3, 2.6, -2.17), Vector3(x, 2.6, -2.17), Vector3.BACK, Color("#fbeccb"))
		for e: Array in [[-0.66, -0.58], [0.58, 0.66]]:
			bx("enamel", x + e[0], x + e[1], 0.34, 2.8, -2.2, -2.1, dim)
		bx("enamel", x - 0.66, x + 0.66, 2.7, 2.82, -2.2, -2.1, dim)
		bx("shiny", x - 0.5, x + 0.5, 1.28, 1.34, -2.14, -2.06, Color("#e8c77a"))
		bx("lamp", x - 0.5, x + 0.5, 2.95, 3.2, -2.18, -2.14, Color("#ffdf9a"))
	words("入 口          出 口", Vector3(-1.1, 3.07, -2.12), 0.0052, Color("#8a2f3a"), 30.0)
	_bulbs(Vector3(-3.6, 3.36, -1.1), Vector3(1.4, 3.36, -1.1), 0.8)
	_add_lamp(Vector3(-1.1, 2.9, -1.0), Color(1.0, 0.76, 0.46), 6.0, 1.6, 0.9)
	small(func() -> void:
		for s: float in [-1.0, 1.0]:
			at(Vector3(-1.1 + s * 2.84, 0, -1.1), -PI * 0.5 * s, func() -> void:
				for k in 2:
					_portrait(-0.48 + k * 0.96, 1.85, 0.78, 1.05, 0.02, ["pair", "couple", "bob", "cap"][k + (2 if s > 0 else 0)], [Color("#e8a85a"), Color("#6fae9c"), Color("#d98a8a"), Color("#8fa9c8")][k + (2 if s > 0 else 0)]))
	)
	# 台阶：两级，当中坐着人
	for k in 2:
		bx("stone", -4.9 + k * 0.35, 2.7 - k * 0.35, 0.0, 0.15 * (k + 1), 0.0, 1.55 - k * 0.5)
	solid(-4.9, 2.7, 0.0, 1.55, 0.5)
	# 售票窗口：小拱窗，铁栏杆，一块价目
	bx("hall_up", 2.55, 3.85, 1.0, 2.5, -0.9, -0.86)
	_head(3.2, 1.75, -0.6, 0.20, "bob", Color("#4c7391"), Color("#eebf9c"), 2.0)
	for k in 6:
		rod([Vector3(2.66 + k * 0.215, 1.35, -0.1), Vector3(2.66 + k * 0.215, 2.5, -0.1)], 0.014, Color("#d9b25a"), 4)
	bx("stone", 2.45, 3.95, 0.90, 1.02, -0.2, 0.34)
	bx(panel(), 2.45, 3.95, 2.52, 2.92, 0.06, 0.14, Color("#2f5f5a"))
	words("售 票 处", Vector3(3.2, 2.72, 0.15), 0.0058, Color("#fff3d0"), 40.0)
	bx("lamp", 2.7, 3.7, 2.40, 2.45, -0.5, -0.4, Color("#ffe9b8"))
	_add_lamp(Vector3(3.2, 2.1, 0.5), Color(1.0, 0.80, 0.50), 4.0, 1.2, 0.5)
	small(func() -> void:
		bx("flat", 4.05, 4.78, 1.15, 2.25, 0.06, 0.075, Color("#f4eee1"))
		words("学生 半价\n甲座 两元\n乙座 一元五", Vector3(4.41, 1.72, 0.085), 0.0026, Color("#8a2f3a"), 18.0)
		for s: float in [-1.0, 1.0]:      # 排队的铁栏杆
			rod([Vector3(3.2 + s * 0.75, 0, 0.5), Vector3(3.2 + s * 0.75, 0.95, 0.5), Vector3(3.2 + s * 0.75, 0.95, 1.5), Vector3(3.2 + s * 0.75, 0, 1.5)], 0.024, Color("#c9ced0"), 5))
	solid(2.38, 2.52, 0.45, 1.55, 1.0)
	solid(3.88, 4.02, 0.45, 1.55, 1.0)
	# 右手一排下期预告的玻璃橱
	bx("hall_up", 5.0, 8.4, 0.8, 2.7, -0.30, -0.26)
	for k in 3:
		var x := 5.62 + k * 1.08
		bx("flat", x - 0.44, x + 0.44, 1.05, 2.4, -0.25, -0.24, [Color("#d98a3a"), Color("#3f7a8a"), Color("#a83f5a")][k])
		_head(x, 1.85, -0.235, 0.20, ["bob", "short", "braids"][k], [Color("#f4e9cc"), Color("#e8b23a"), Color("#8fc0b0")][k], Color("#eebf9c"), 2.0)
		bx("flat", x - 0.36, x + 0.36, 1.10, 1.26, -0.22, -0.215, Color("#fff3d8"))
	for e: Array in [[4.94, 8.46, 0.74, 0.82], [4.94, 8.46, 2.68, 2.76], [4.94, 5.02, 0.74, 2.76], [8.38, 8.46, 0.74, 2.76]]:
		bx("shiny", e[0], e[1], e[2], e[3], -0.1, 0.12, Color("#d9b25a"))
	bx("lamp", 5.1, 8.3, 2.58, 2.63, -0.22, -0.16, Color("#fff0cc"))
	words("下 期 预 告", Vector3(6.7, 3.02, 0.08), 0.0062, Color("#fff3d0"), 40.0)
	# 左手还没画完的那张大海报，架子搭着，颜料桶摆了一地
	_big_poster(-6.35, 2.05, 3.5, 2.3, 0.24, 2)
	at(Vector3(-6.35, 0, 1.0), 0.0, func() -> void:
		for s: float in [-1.0, 1.0]:
			for z: float in [-0.35, 0.35]:
				rod([Vector3(s * 1.5, 0, z), Vector3(s * 1.5, 2.3, z)], 0.030, Color("#8a8f92"), 5)
			for y: float in [0.5, 1.1, 1.7]:
				rod([Vector3(s * 1.5, y, -0.35), Vector3(s * 1.5, y, 0.35)], 0.022, Color("#8a8f92"), 4)
		b(-1.7, 1.7, 1.10, 1.15, -0.30, 0.30, WOOD_L)
		rod([Vector3(-1.5, 0.1, 0.35), Vector3(1.5, 1.1, 0.35)], 0.020, Color("#8a8f92"), 4)
		for k in 4:
			bucket(Vector3(-1.2 + k * 0.5, 1.15 if k < 2 else 0.0, 0.05 if k < 2 else 0.5), [Color("#c9352c"), Color("#f0b93a"), Color("#2E8B7A"), Color("#f4eee1")][k])
		solid(-1.75, 1.75, -0.5, 0.5, 2.0))
	# 竖灯牌，伸到街上，街两头都看得见
	_tall_sign(Vector3(-8.72, 3.6, 0.06), "电影", 6.6, 1.35, Color("#3a2436"), Color("#ff5f7a"))
	at(Vector3(-8.72, 10.2, 0.9), 0.0, func() -> void:      # 顶上一个转盘子
		for s: float in [-1.0, 1.0]:
			at(Vector3(s * 0.10, 0.62, 0), PI * 0.5 * s, func() -> void:
				prism(arc(0, 0, 0.62, 0.62, 20, 0.0, TAU - 0.32), 0.0, 0.05, GOLD, Transform3D.IDENTITY, "shiny")
				for k in 5:
					var a := TAU * k / 5.0
					prism(arc(cos(a) * 0.36, sin(a) * 0.36, 0.14, 0.14, 10, 0.0, TAU - 0.6), 0.05, 0.07, Color("#3a2436"))))


## 影院靠冰场巷那面：旱冰场的侧门。靠后街那面：铁梯子上头一扇小门
func _cinema_back() -> void:
	at(pt([18.4, -55.0]), PI * 0.5, func() -> void:
		bx("c", -1.5, 1.5, 0.0, 3.1, 0.0, 0.08, Color("#2f3a5a"))
		for s: float in [-1.0, 1.0]:
			bx("enamel", s * 0.56 - 0.52, s * 0.56 + 0.52, 0.06, 2.35, 0.08, 0.14, Color("#3f9a9e"))
			bx("glass", s * 0.56 - 0.36, s * 0.56 + 0.36, 1.2, 2.1, 0.14, 0.15, Color(0.6, 0.3, 0.95))
			bx("shiny", s * 0.15 - 0.03, s * 0.15 + 0.03, 1.0, 1.4, 0.14, 0.20, GOLD)
		_neon("旱 冰 场", 0.0, 3.55, 3.4, 0.86, 0.10, Color("#bff4ff"), Color("#5fd0ff"), 0.0125)
		# 一只带翅膀的冰鞋
		at(Vector3(2.5, 3.0, 0.08), 0.0, func() -> void:
			bx("lamp", -0.35, 0.45, 0.0, 0.10, 0.0, 0.04, Color("#ff7f9a"))
			bx("lamp", -0.35, -0.05, 0.10, 0.75, 0.0, 0.04, Color("#ff7f9a"))
			bx("lamp", -0.05, 0.45, 0.10, 0.28, 0.0, 0.04, Color("#ff7f9a"))
			for x: float in [-0.22, 0.30]:
				prism(arc(x, -0.14, 0.12, 0.12, 12, 0.0, TAU - 0.5), 0.0, 0.04, Color("#ffe27a"), Transform3D.IDENTITY, "lamp")
			for k in 3:
				bx("lamp", -0.85 + k * 0.10, -0.40, 0.30 + k * 0.16, 0.38 + k * 0.16, 0.0, 0.03, Color("#bff4ff")))
		_add_lamp(Vector3(0, 2.7, 1.2), Color(0.55, 0.82, 1.0), 7.5, 1.8, 0.6)
		for k in 2:
			bx("flat", -2.55 + k * 0.02, -1.75, 1.0, 2.2, 0.01, 0.03, Color("#f0b93a"))
		words("冰鞋\n出租", Vector3(-2.15, 1.65, 0.04), 0.0058, Color("#8a2f3a"), 30.0)
		small(func() -> void:
			bench_at(Vector3(2.45, 0, 0.45), 0.0, 1.5)
			for k in 3:
				at(Vector3(2.0 + k * 0.42, 0.44, 0.45), 0.2 * k, func() -> void:
					b(-0.06, 0.06, 0.05, 0.12, -0.14, 0.16, [Color("#d9485f"), Color("#4c8fc0"), Color("#f4eee1")][k])
					b(-0.05, 0.05, 0.12, 0.28, -0.14, 0.0, [Color("#d9485f"), Color("#4c8fc0"), Color("#f4eee1")][k])))
		solid(1.6, 3.3, 0.2, 0.7, 0.6))
	# 后街墙外那架铁梯子：顺着墙上去，翻到影院后门
	by([-0.75, -63.85], [18.75, -63.85], 12.2, [12, -66], func() -> void:
		at(Vector3(0, 0, 0.10), 0.0, func() -> void:
			for z: float in [0.0, 0.62]:
				rod([Vector3(-2.2, 0.0, z), Vector3(1.0, 3.0, z), Vector3(2.5, 3.0, z)], 0.035, IRON, 5)
				rod([Vector3(-2.2, 0.95, z), Vector3(1.0, 3.95, z), Vector3(2.5, 3.95, z)], 0.022, IRON, 5)
			for k in 12:
				bx("iron", -2.15 + k * 0.265, -1.90 + k * 0.265, 0.12 + k * 0.25, 0.15 + k * 0.25, 0.0, 0.62)
			bx("iron", 1.0, 2.5, 2.98, 3.02, -1.6, 0.62)
			for x: float in [1.05, 2.45]:
				rod([Vector3(x, 0, 0.58), Vector3(x, 3.95, 0.58)], 0.03, IRON, 5)
			solid(-2.3, 2.6, 0.0, 0.7, 2.0))
		bx("enamel", 1.2, 2.3, 3.0, 5.1, -1.75, -1.66, Color("#7a3a44"))
		small(func() -> void:
			for k in 3:      # 片盒
				cyl("shiny", Vector3(-0.2 + 0.05 * k, k * 0.07, 0.95), 0.24, 0.24, 0.06, 14, Color("#b9bfc2"))
			bx("flat", -3.6, -2.7, 1.1, 2.3, 0.0, 0.012, Color("#d98a3a")))
		solid(-0.5, 0.2, 0.7, 1.25, 0.3))


# ---------------------------------------------------------------- 影院广场

func _cinema_square() -> void:
	# 地：一圈一圈的红灰砖，正当中一块圆
	slab("walk", PackedVector2Array([Vector2(-7.5, -47.5), Vector2(19.0, -47.5), Vector2(19.0, -34.6), Vector2(-7.5, -34.6)]), 0.012)
	slab("yard_ground", PackedVector2Array([Vector2(-7.5, -45.4), Vector2(19.0, -45.4), Vector2(19.0, -40.4), Vector2(-7.5, -40.4)]), 0.015, Color(1.0, 0.86, 0.80))
	# 花坛：圆的，当中一棵大槐树，沿上坐人
	at(pt([11.4, -37.2]), 0.0, func() -> void:
		lathe(Vector3.ZERO, [[2.05, 0.0], [2.05, 0.42], [2.15, 0.44], [2.15, 0.52], [1.75, 0.52], [1.75, 0.40]], Color("#d8c8ae"), 20, "lime")
		cyl("earth", Vector3(0, 0.34, 0), 1.76, 1.76, 0.08, 18)
		for k in 14:
			var a := TAU * k / 14.0
			prop(["bloom_pink", "bloom_gold"][k % 2], Vector3(sin(a) * 1.35, 0.40, cos(a) * 1.35), a, 0.85)
		solid(-2.1, 2.1, -2.1, 2.1, 0.6))
	tree(pt([11.4, -37.2]), 3.4, 8.8, 3.1, "huai", 1.0)
	tree(pt([-8.3, -47.4]), 3.3, 8.0, 2.6, "huai", 0.9)
	# 两只大气球，坠着条幅，开新片的时候放上去
	for q: Array in [[[-0.2, -35.7], Color("#d9485f"), "本周新片"], [[17.6, -46.0], Color("#f0b93a"), "满座加演"]]:
		at(pt(q[0]), 0.0, func() -> void:
			cyl("concrete", Vector3.ZERO, 0.32, 0.26, 0.3, 10)
			rod([Vector3(0, 0.3, 0), Vector3(0.10, 6.4, 0), Vector3(0, 12.2, 0)], 0.012, Color("#efe6d2"), 4)
			ell(Vector3(0, 13.3, 0), Vector3(1.15, 1.2, 1.15), q[1], 16, 12, "shiny")
			for s: float in [-1.0, 1.0]:
				at(Vector3(0, 9.3, s * 0.03), 0.0 if s > 0.0 else PI, func() -> void:
					bx("flat", -0.5, 0.5, -2.6, 2.6, 0.0, 0.01, q[1])
					var t: String = q[2]
					for k in 4:
						words(t[k], Vector3(0, 1.85 - k * 1.22, 0.03), 0.0115, Color("#fff6df"), 110.0))
			solid(-0.35, 0.35, -0.35, 0.35, 0.4))
	# 报刊亭：绿的，三面挂满杂志
	at(pt([16.6, -36.6]), 0.0, func() -> void:      # 脸朝南
		bx("enamel", -1.3, 1.3, 0.0, 0.9, -0.9, 0.9, Color("#2f7a5b"))
		for s: float in [-1.0, 1.0]:
			bx("enamel", s * 1.25 - 0.06, s * 1.25 + 0.06, 0.9, 2.4, 0.78, 0.9, Color("#2f7a5b"))
			bx("enamel", s * 1.24 - 0.05, s * 1.24 + 0.05, 0.9, 2.4, -0.9, 0.0, Color("#2f7a5b"))
		bx("hall_up", -1.25, 1.25, 0.9, 2.4, -0.9, -0.84)
		for p: Array in [[1.75, 2.38, 0.34], [1.35, 2.62, 0.3]]:
			var ring: Array = arc(0, 0, float(p[0]), float(p[0]) * 0.72, 18, 0.0, TAU - 0.35)
			prism(ring, 0.0, p[2], Color("#3f9a72"), Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, float(p[1]) + float(p[2]), 0)), "enamel")
		ell(Vector3(0, 3.0, 0), Vector3(0.24, 0.3, 0.24), GOLD, 10, 8, "shiny")
		bx("enamel", -1.1, 1.1, 2.40, 2.78, 1.16, 1.24, Color("#f4eee1"))
		words("报 刊 亭", Vector3(0, 2.59, 1.26), 0.0062, Color("#2f7a5b"), 45.0)
		b(-1.35, 1.35, 0.88, 0.94, 0.3, 1.25, WOOD_L)
		for k in 9:
			_book_face(Vector3(-1.1 + (k % 9) * 0.27, 0.96 + 0.02 * (k % 2), 1.0), 0.24, 0.32, k)
		for k in 8:
			_book_face(Vector3(-1.08 + k * 0.3, 1.9, -0.80), 0.27, 0.38, k + 4)
		_tube_light(0.0, 2.3, 0.2, 5.0, 1.3, 0.7)
		solid(-1.4, 1.4, -0.95, 1.3, 2.4))
	# 卖爆米花的小车、冰糖葫芦
	at(pt([2.2, -37.6]), 0.15, func() -> void:
		for s: float in [-1.0, 1.0]:
			at(Vector3(s * 0.62, 0.30, 0.0), PI * 0.5, func() -> void:
				prism(arc(0, 0, 0.30, 0.30, 16, 0.0, TAU - 0.4), -0.03, 0.03, Color("#3a2f46"))
				prism(arc(0, 0, 0.20, 0.20, 12, 0.0, TAU - 0.5), -0.035, 0.035, Color("#e8c77a")))
		bx("enamel", -0.75, 0.75, 0.42, 1.0, -0.42, 0.42, Color("#d9485f"))
		for k in 5:
			bx("enamel", -0.66 + k * 0.30, -0.54 + k * 0.30, 0.46, 0.96, 0.42, 0.43, Color("#f4eee1"))
		for s: float in [-1.0, 1.0]:
			for z: float in [-0.36, 0.36]:
				rod([Vector3(s * 0.68, 1.0, z), Vector3(s * 0.68, 2.15, z)], 0.025, GOLD, 5)
		for k in 44:
			ell(Vector3(-0.56 + 0.1 * (k % 12), 1.04 + 0.06 * float(k / 12) + 0.03 * (k % 3), 0.28 - 0.11 * ((k * 5) % 6)), Vector3.ONE * 0.062, Color("#fff0c8"), 6, 4, "enamel")
		_awning(-0.95, 0.95, 2.28, 0.0, 0.65, Color("#d9485f"), Color("#f4eee1"))
		at(Vector3.ZERO, PI, func() -> void: _awning(-0.95, 0.95, 2.28, 0.0, 0.65, Color("#d9485f"), Color("#f4eee1")))
		words("爆米花", Vector3(0, 1.88, 0.40), 0.0064, Color("#d9485f"), 40.0)
		_add_lamp(Vector3(0, 1.7, 0.3), Color(1.0, 0.76, 0.44), 5.0, 1.5, 0.5)
		solid(-0.95, 0.95, -0.6, 0.6, 2.6))
	small(func() -> void: prop("tanghulu_pole", pt([-1.8, -37.4]), 0.0, 1.0))
	# 黄罩子的电话亭，两只背靠背
	at(pt([-5.6, -38.6]), PI * 0.5, func() -> void:
		for s: float in [-1.0, 1.0]:
			at(Vector3(s * 0.55, 0, 0), 0.0, func() -> void:
				cyl("enamel", Vector3.ZERO, 0.06, 0.06, 1.0, 8, Color("#5a6a72"))
				var hood: Array = [Vector2(-0.46, 1.0), Vector2(0.46, 1.0)] + arc(0.0, 1.75, 0.46, 0.42, 12)
				prism(hood, -0.24, -0.18, Color("#f0a93a"), Transform3D.IDENTITY, "enamel")
				for e: Array in [[-0.46, -0.41], [0.41, 0.46]]:
					bx("enamel", e[0], e[1], 1.0, 1.75, -0.20, 0.32, Color("#f0a93a"))
				var rim: Array = arc(0.0, 1.75, 0.46, 0.42, 10)
				for k in 10:
					var u := rim[k] as Vector2
					var v := rim[k + 1] as Vector2
					var n := Vector3((u.x + v.x) * 0.5, (u.y + v.y) * 0.5 - 1.75, 0).normalized()
					quad("enamel", Vector3(u.x, u.y, 0.32), Vector3(u.x, u.y, -0.2), Vector3(v.x, v.y, -0.2), Vector3(v.x, v.y, 0.32), n, Color("#f0a93a"))
					quad("enamel", Vector3(v.x, v.y, 0.32), Vector3(v.x, v.y, -0.2), Vector3(u.x, u.y, -0.2), Vector3(u.x, u.y, 0.32), -n, Color("#c98a2a"))
				b(-0.22, 0.22, 1.12, 1.72, -0.18, -0.04, Color("#4a5a66"))
				bx("lamp", -0.13, 0.13, 1.55, 1.66, -0.04, -0.035, Color("#bfe6cf"))
				for k in 9:
					b(-0.10 + (k % 3) * 0.07, -0.05 + (k % 3) * 0.07, 1.24 + (k / 3) * 0.08, 1.29 + (k / 3) * 0.08, -0.04, -0.025, Color("#e8e4d8"))
				rod([Vector3(-0.28, 1.2, -0.06), Vector3(-0.28, 1.62, -0.06)], 0.035, Color("#c9352c"), 6)
				words("IC 卡电话", Vector3(0, 1.96, -0.17), 0.0026, Color("#7a3a24"), 20.0)
				bx("lamp", -0.18, 0.18, 2.06, 2.10, 0.02, 0.10, Color("#fff0c8")))
		solid(-1.1, 1.1, -0.4, 0.5, 2.0))
	for q: Array in [[[5.4, -38.6], 0.0], [[14.3, -40.0], 0.0]]:
		at(pt(q[0]), q[1], func() -> void: _bench_long(Vector3.ZERO, 2.0))
	small(func() -> void:
		at(pt([-6.6, -42.0]), PI * 0.5, func() -> void:
			for k in 5:
				_bike_plain(Vector3(-2.0 + k * 0.9, 0, 0.3), PI * 0.5 - 0.2, [Color("#2b2f38"), Color("#c9473c"), Color("#2f6f66"), Color("#3f5f8f"), Color("#d9a23c")][k], k % 2 == 0)))
	solids.append([pt([-6.6, -42.0]), Vector2(0.8, 2.5), 0.0, 1.0])
	for q: Array in [[-3.5, -37.0], [7.4, -36.4], [19.2, -40.0]]:
		_pearl_lamp(pt(q))
	_bunting(pt([-8.0, -41.0], 6.0), pt([2.0, -48.0], 7.4), 0.5)
	_bunting(pt([-0.8, -34.0], 6.0), pt([3.2, -48.0], 7.6), 0.8)


## 老市中心的花灯：一根柱子托着五个白圆球
func _pearl_lamp(p: Vector3) -> void:
	at(p, 0.0, func() -> void:
		lathe(Vector3.ZERO, [[0.32, 0.0], [0.32, 0.12], [0.27, 0.16], [0.24, 0.40], [0.27, 0.44], [0.27, 0.50], [0.15, 0.62], [0.12, 1.05], [0.15, 1.08], [0.15, 1.14], [0.085, 1.22], [0.065, 3.62], [0.12, 3.68], [0.12, 3.78], [0.06, 3.86], [0.06, 4.15], [0.13, 4.24], [0.05, 4.30]], Color("#4f7a6c"), 10, "enamel")
		for k in 5:
			var a := TAU * k / 5.0
			var at_ := Vector3(sin(a) * 0.62, 4.28, cos(a) * 0.62) if k > 0 else Vector3(0, 4.82, 0)
			if k > 0:
				rod([Vector3(0, 3.9, 0), Vector3(sin(a) * 0.45, 3.92, cos(a) * 0.45), at_ + Vector3(0, -0.2, 0)], 0.025, Color("#4f7a6c"), 5)
			ell(at_, Vector3.ONE * 0.22, Color("#fff0cc"), 10, 8, "lamp")
		_add_lamp(Vector3(0, 4.0, 0), Color(1.0, 0.80, 0.52), 10.5, 1.8, 0.0, HIGH_LAMP)
		halo(Vector3(0, 4.45, 0), 1.5, Color(1.0, 0.78, 0.48), 0.8)
		solid(-0.28, 0.28, -0.28, 0.28, 3.0))


# ---------------------------------------------------------------- 钟楼空地

func _clock_green() -> void:
	slab("walk", PackedVector2Array([Vector2(-30.0, -70.6), Vector2(-1.0, -70.6), Vector2(-1.0, -50.5), Vector2(-30.0, -50.5)]), 0.006)
	# 地上一幅大圆：钟面的样子，十二道
	at(pt([-12.0, -60.4]), 0.0, func() -> void:
		for q: Array in [[5.6, 0.030, "#c9a58c"], [5.1, 0.034, "#e3d3b4"], [3.4, 0.038, "#9fb8a8"], [3.1, 0.042, "#e3d3b4"]]:
			_disc("chalk", Vector3.ZERO, 0.01, Color.WHITE)
			cyl("chalk", Vector3.ZERO, q[0], q[0], float(q[1]) - 0.01, 40, Color(str(q[2])))
		for k in 12:
			var a := TAU * k / 12.0
			bc("chalk", Vector3(sin(a) * 4.3, 0.036, cos(a) * 4.3), Vector3(0.22 if k % 3 else 0.42, 0.006, 1.0), a, 0.0, Color("#b5574f") if k % 3 == 0 else Color("#8a6f62")))
	# 钟楼底下：一圈石台、小门、两级台阶、铜牌
	at(pt([-25.0, -57.0]), 0.0, func() -> void:
		for i in 4:
			side(4.0, 4.0, i, func(w: float) -> void:
				bx("stone", -w * 0.5 - 0.3, w * 0.5 + 0.3, 0.0, 0.9, 0.0, 0.30)
				bx("stone", -w * 0.5 - 0.4, w * 0.5 + 0.4, 0.9, 1.05, 0.0, 0.40)))
	at(pt([-23.0, -57.0]), PI * 0.5, func() -> void:      # 东面的小门
		bx("stone", -0.9, 0.9, 0.0, 2.9, 0.28, 0.46)
		prism(arc(0, 2.9, 0.9, 0.7, 12), 0.28, 0.46, Color("#d8cbb4"))
		bx("enamel", -0.56, 0.56, 0.18, 2.6, 0.46, 0.52, Color("#3f6f62"))
		for y: float in [0.5, 1.5]:
			bx("enamel", -0.42, 0.42, y, y + 0.8, 0.52, 0.55, Color("#35594f"))
		ell(Vector3(0.40, 1.4, 0.56), Vector3.ONE * 0.05, GOLD, 8, 6, "shiny")
		bx("stone", -0.9, 0.9, 0.0, 0.16, 0.46, 1.0)
		bx("shiny", 1.12, 1.72, 1.3, 1.7, 0.30, 0.33, Color("#c9a24a"))
		words("钟楼\n一九二六", Vector3(1.42, 1.5, 0.34), 0.0026, Color("#4a3a24"), 14.0)
		_lamp_shade(Vector3(0, 3.1, 0.40), 0.0)
		solid(-0.95, 0.95, 0.0, 0.9, 1.0))
	# 四角的花坛带椅子
	for q: Array in [[[-27.0, -52.6], "huai", 7.8], [[-27.2, -66.6], "huai", 8.6], [[-2.4, -56.6], "huai", 8.2], [[-18.6, -52.4], "huai", 7.6]]:
		at(pt(q[0]), 0.0, func() -> void:
			for i in 4:
				side(2.6, 2.6, i, func(w: float) -> void: bx("redbrick", -w * 0.5, w * 0.5, 0.0, 0.42, -0.24, 0.0))
			for i in 4:
				side(2.7, 2.7, i, func(w: float) -> void: bx("stone", -w * 0.5, w * 0.5, 0.42, 0.50, -0.34, 0.04))
			bx("earth", -1.1, 1.1, 0.3, 0.40, -1.1, 1.1)
			for k in 8:
				var a := TAU * (k + 0.5) / 8.0
				prop(["bloom_gold", "bloom_pink", "bloom_pink"][k % 3], Vector3(sin(a) * 0.8, 0.40, cos(a) * 0.8), a, 0.8)
			solid(-1.35, 1.35, -1.35, 1.35, 0.6))
		tree(pt(q[0]), 3.3, q[2], 2.7, q[1], 0.9)
	# 鸽子：一群在地上啄，几只刚飞起来
	at(pt([-14.5, -54.0]), 0.0, func() -> void:
		for k in 15:
			var a := k * 2.4
			var d := 0.4 + 0.155 * k
			_pigeon(Vector3(sin(a) * d, 0, cos(a) * d * 0.7), a * 1.7, k % 4 == 0, Color("#f1ece0") if k % 3 == 0 else Color("#8f97a8"))
		for k in 5:
			_pigeon_up(Vector3(-2.0 + k * 1.1, 2.6 + 0.7 * ((k * 2) % 3), -1.2 - 0.6 * k), 0.9 + 0.2 * k, Color("#f6f1e6") if k % 2 == 0 else Color("#98a0b0")))
	# 拿大笔蘸水写的字，快干了；一只红桶
	small(func() -> void:
		at(pt([-12.0, -61.4]), 0.0, func() -> void:
			for k in 4:
				at(Vector3(-1.8 + k * 1.2, 0.055, 0.0), 0.0, func() -> void:
					var l := words("风调雨顺"[k], Vector3.ZERO, 0.0105, Color("#6a5f5c"), 30.0)
					l.rotation.x = -PI * 0.5)
			bucket(Vector3(3.0, 0.04, 0.2), Color("#c9352c"), true)
			rod([Vector3(2.75, 0.05, 0.25), Vector3(2.35, 1.15, -0.1)], 0.018, WOOD_L, 5)))
	for q: Array in [[[-19.4, -61.6], PI * 0.5], [[-16.4, -66.6], 0.0], [[-2.2, -59.4], -PI * 0.5]]:
		at(pt(q[0]), q[1], func() -> void: _bench_long(Vector3.ZERO, 2.0))
	at(pt([-21.0, -65.0]), 0.3, func() -> void:
		prop("chess_table", Vector3.ZERO, 0.0, 1.05)
		solid(-0.5, 0.5, -0.5, 0.5, 0.8))
	for q: Array in [[-19.6, -56.0], [-8.2, -53.6], [-3.4, -65.6], [-19.8, -68.2]]:
		_pearl_lamp(pt(q))
	_bunting(pt([-23.0, -55.0], 9.5), pt([-9.0, -50.6], 3.4), 1.2)
	_bunting(pt([-23.0, -59.0], 9.5), pt([-9.0, -70.4], 6.4), 1.2)


## 地上的鸽子：身子、头、尾巴、两条红腿；啄的时候头低着
func _pigeon(p: Vector3, yaw: float, peck: bool, col: Color) -> void:
	at(p, yaw, func() -> void:
		ell(Vector3(0, 0.15, 0), Vector3(0.075, 0.075, 0.13), col, 8, 6)
		ell(Vector3(0, 0.10 if peck else 0.27, 0.17 if peck else 0.10), Vector3(0.045, 0.05, 0.05), col.darkened(0.25), 7, 5)
		r(Vector3(0, 0.10 if peck else 0.265, 0.225 if peck else 0.16), Vector3(0.015, 0.015, 0.04), 0.0, 0.0, 0.0, Color("#3a2f2c"))
		r(Vector3(0, 0.17, -0.17), Vector3(0.07, 0.015, 0.14), 0.0, 0.25, 0.0, col.darkened(0.35))
		for s: float in [-1.0, 1.0]:
			rod([Vector3(s * 0.03, 0.09, 0), Vector3(s * 0.03, 0.0, 0.01)], 0.007, Color("#d9685a"), 3))


## 刚飞起来的：翅膀张着
func _pigeon_up(p: Vector3, yaw: float, col: Color) -> void:
	at(p, yaw, func() -> void:
		ell(Vector3.ZERO, Vector3(0.07, 0.07, 0.16), col, 8, 6)
		ell(Vector3(0, 0.05, 0.16), Vector3.ONE * 0.05, col.darkened(0.2), 7, 5)
		for s: float in [-1.0, 1.0]:
			for q: float in [1.0, -1.0]:
				tri("flat", Vector3(s * 0.05, 0.02, 0.08), Vector3(s * 0.05, 0.02, -0.08), Vector3(s * 0.42, 0.24, -0.10), Vector3(0, q, 0), col.lightened(0.1))
		tri("flat", Vector3(0, 0, -0.10), Vector3(-0.08, 0.0, -0.30), Vector3(0.08, 0.0, -0.30), Vector3.UP, col.darkened(0.3)))


# ---------------------------------------------------------------- 图书馆

const LIB_F := 7.25
const LIB_IN := 2.5       ## 门廊多深

## 六根大石柱、一顶三角山花，门廊里头亮着灯；高窗里看得见一架一架的书
func _library() -> void:
	var o := lot_of("图书馆")
	var l: float = o.long
	at(o.at, float(o.yaw) + PI, func() -> void:
		var F := LIB_F
		var h: float = o.h
		for i: int in [1, 2, 3]:
			side(l, F * 2.0, i, func(w: float) -> void:
				var it: Array = [["pipe", -w * 0.5 + 0.6], ["pipe", w * 0.5 - 0.6]]
				var n := int(w / 3.2)
				it += _sash_holes(-w * 0.5, w * 0.5, n, 1.5, 1.4, 2.4) + _sash_holes(-w * 0.5, w * 0.5, n, 5.4, 1.4, 1.9)
				face(w, h, "palestone", it, true, false)
				_sash_row(-w * 0.5, w * 0.5, n, 1.5, 1.4, 2.4, IVORY)
				_sash_row(-w * 0.5, w * 0.5, n, 5.4, 1.4, 1.9, IVORY)
				bx("stone", -w * 0.5, w * 0.5, 4.5, 4.75, 0.0, 0.10)
				bx("stone", -w * 0.5 - 0.2, w * 0.5 + 0.2, h - 0.4, h, 0.0, 0.3))
		bx("cellar", -l * 0.5 + 0.28, l * 0.5 - 0.28, 0.0, h, -F + 0.28, F - LIB_IN - 0.9)
		hipped(l, F * 2.0, h + 0.1, 3.2)
		# 两头实的角，当中凹进去一道门廊
		for s: float in [-1.0, 1.0]:
			at(Vector3(s * (l * 0.5 - 2.6), 0, F), 0.0, func() -> void:
				face(5.2, h, "palestone", [["gap", -0.9, 1.5, 1.8, 2.8], ["gap", -0.9, 5.4, 1.8, 1.9]], true, false)
				_lib_window(0.0, 1.5, 1.8, 2.8)
				_zx_sash(0.0, 5.4, 1.8, 1.9, IVORY, 2)
				bx("stone", -2.6, 2.6, 4.5, 4.75, 0.0, 0.10)
				for x: float in [-1.15, 1.15]:
					bx("stone", x - 0.12, x + 0.12, 1.2, 4.45, 0.0, 0.10)
				bx("stone", -1.35, 1.35, 1.2, 1.4, 0.0, 0.20))
			at(Vector3(s * (l * 0.5 - 5.2), 0, F - LIB_IN * 0.5), -PI * 0.5 * s, func() -> void:
				bx("palestone", -LIB_IN * 0.5, LIB_IN * 0.5, 0.0, h, -0.3, 0.0))
		var wide := l - 10.4
		at(Vector3(0, 0, F - LIB_IN), 0.0, func() -> void:
			face(wide, h, "palestone", [["gap", -1.3, 0.3, 2.6, 3.9]] + _sash_holes(-wide * 0.5, -1.9, 2, 1.5, 1.7, 3.0) + _sash_holes(1.9, wide * 0.5, 2, 1.5, 1.7, 3.0) + _sash_holes(-wide * 0.5, wide * 0.5, 5, 5.6, 1.5, 1.7), false, false)
			for k in 2:
				for s: float in [-1.0, 1.0]:
					_lib_window(s * lerpf(1.9, wide * 0.5, (k + 0.5) / 2.0), 1.5, 1.7, 3.0)
			_sash_row(-wide * 0.5, wide * 0.5, 5, 5.6, 1.5, 1.7, IVORY)
			# 大木门，开着一扇，里头是灯
			bx("hall_up", -1.3, 1.3, 0.3, 4.2, -1.2, -1.15)
			for row in 4:
				for k in 11:
					bx("flat", -1.2 + k * 0.22, -1.03 + k * 0.22, 0.6 + row * 0.75, 1.1 + row * 0.75, -1.14, -1.0, GOODS[(k * 3 + row * 5) % GOODS.size()].lerp(Color("#7a5a3a"), 0.45))
			bx("wood", -1.3, -0.06, 0.3, 3.2, -0.20, -0.10)
			for y: float in [0.5, 1.45, 2.4]:
				bx("enamel", -1.16, -0.20, y, y + 0.68, -0.10, -0.06, Color("#6b4f3a"))
			at(Vector3(1.28, 0, -0.15), 1.15, func() -> void:
				bx("wood", -1.22, 0.0, 0.3, 3.2, -0.05, 0.05)
				bx("shiny", -1.16, -1.10, 1.3, 1.7, 0.05, 0.10, GOLD))
			bx("enamel", -1.3, 1.3, 3.2, 3.34, -0.2, -0.05, Color("#6b4f3a"))
			bx("lamp", -1.2, 1.2, 3.40, 4.1, -0.18, -0.14, Color("#ffe6ae"))
			for k in 5:
				bx("enamel", -1.0 + k * 0.5 - 0.02, -1.0 + k * 0.5 + 0.02, 3.34, 4.2, -0.14, -0.10, Color("#6b4f3a"))
			for x: float in [-1.45, 1.45]:
				bx("stone", x - 0.16, x + 0.16, 0.3, 4.3, -0.02, 0.16)
			bx("stone", -1.75, 1.75, 4.3, 4.6, -0.02, 0.30))
		# 地坪、台阶、六根柱子
		bx("stone", -wide * 0.5, wide * 0.5, 0.0, 0.30, F - LIB_IN, F + 0.05)
		bx("stone", -wide * 0.5 + 0.4, wide * 0.5 - 0.4, 0.0, 0.15, F + 0.05, F + 0.42)
		for k in 6:
			var x := lerpf(-wide * 0.5 + 0.9, wide * 0.5 - 0.9, k / 5.0)
			bx("stone", x - 0.52, x + 0.52, 0.30, 0.52, F - 1.0, F + 0.04)
			lathe(Vector3(x, 0.52, F - 0.48), [[0.47, 0.0], [0.47, 0.14], [0.40, 0.22], [0.40, 2.0], [0.33, 7.2], [0.42, 7.32], [0.50, 7.5]], Color("#d9cfba"), 14, "stone")
			bx("stone", x - 0.52, x + 0.52, 8.02, 8.26, F - 1.0, F + 0.04)
		bx("palestone", -wide * 0.5 - 0.1, wide * 0.5 + 0.1, 8.26, h, F - LIB_IN, F)
		bx("lime", -wide * 0.5, wide * 0.5, 8.2, 8.27, F - LIB_IN, F - 0.1)
		bx("stone", -l * 0.5 - 0.3, l * 0.5 + 0.3, h - 0.3, h, F - 0.3, F + 0.35)
		for k in 30:
			bx("stone", -wide * 0.5 + k * wide / 30.0 + 0.1, -wide * 0.5 + k * wide / 30.0 + 0.38, h - 0.50, h - 0.3, F, F + 0.25)
		# 山花：当中一本摊开的书
		prism([Vector2(-wide * 0.5 - 0.4, h), Vector2(wide * 0.5 + 0.4, h), Vector2(0, h + 2.9)], F - 2.4, F + 0.05, Color.WHITE, Transform3D.IDENTITY, "palestone")
		for s: float in [-1.0, 1.0]:
			var a := Vector3(s * (wide * 0.5 + 0.6), h, 0)
			var c := Vector3(0, h + 3.06, 0)
			var n := Vector3(s * 2.9, wide * 0.5, 0).normalized()
			quad("redroof", a + Vector3(0, 0.12, F + 0.3), a + Vector3(0, 0.12, F - 2.4), c + Vector3(0, 0.12, F - 2.4), c + Vector3(0, 0.12, F + 0.3), n)
			quad("stone", a + Vector3(0, -0.12, F + 0.3), a + Vector3(0, 0.12, F + 0.3), c + Vector3(0, 0.12, F + 0.3), c + Vector3(0, -0.2, F + 0.3), Vector3.BACK)
			prism([Vector2(0, h + 0.75), Vector2(s * 1.5, h + 0.95), Vector2(s * 1.5, h + 1.65), Vector2(0, h + 1.45)], F + 0.05, F + 0.14, Color("#f0e6cc"))
			for k in 3:
				rod([Vector3(s * 0.25, h + 0.96 + k * 0.17, F + 0.15), Vector3(s * 1.25, h + 1.10 + k * 0.17, F + 0.15)], 0.016, Color("#8a7f6c"), 3)
		for k in 4:
			words("市图书馆"[k], Vector3(-2.7 + k * 1.8, 8.92, F + 0.03), 0.0110, Color("#8a2f3a"), 90.0)
		for k in 3:
			var x := -3.9 + k * 3.9
			rod([Vector3(x, 8.2, F - 1.3), Vector3(x, 6.4, F - 1.3)], 0.015, IRON, 4)
			ell(Vector3(x, 6.2, F - 1.3), Vector3.ONE * 0.28, Color("#fff0cc"), 10, 8, "lamp")
			halo(Vector3(x, 6.2, F - 1.3), 1.0, Color(1.0, 0.80, 0.50), 0.6)
		_add_lamp(Vector3(0, 5.2, F - 0.6), Color(1.0, 0.80, 0.52), 10.0, 1.8, 0.7, HIGH_LAMP)
		_add_lamp(Vector3(-5.6, 3.4, F - 0.3), Color(1.0, 0.80, 0.52), 7.5, 1.3, 0.5)
		_add_lamp(Vector3(5.6, 3.4, F - 0.3), Color(1.0, 0.80, 0.52), 7.5, 1.3, 0.5)
		for s: float in [-1.0, 1.0]:      # 两头的藤
			_climb(Vector3(s * (l * 0.5 - 0.9), 3.4, F + 0.07), 0.9, 2.6, 190)
			_climb(Vector3(s * (l * 0.5 - 1.6), 7.2, F + 0.07), 1.3, 1.2, 110))
	# 门口的还书箱：绿铁皮，斜嘴
	at(pt([-11.6, -70.25]), PI, func() -> void:
		prism([Vector2(-0.34, 0.0), Vector2(0.34, 0.0), Vector2(0.34, 1.05), Vector2(-0.34, 1.05)], -0.24, 0.24, Color("#2E8B7A"), Transform3D.IDENTITY, "enamel")
		for z: float in [0.0]:
			at(Vector3(0, 1.05, z), 0.0, func() -> void:
				prism(arc(0, 0, 0.34, 0.24, 10), -0.24, 0.24, Color("#2E8B7A"), Transform3D.IDENTITY, "enamel"))
		b(-0.26, 0.26, 0.82, 0.92, 0.24, 0.26, Color("#23202a"))
		bx("enamel", -0.28, 0.28, 0.92, 0.96, 0.24, 0.32, Color("#e8c77a"))
		bx("flat", -0.24, 0.24, 0.38, 0.66, 0.24, 0.25, Color("#f4eee1"))
		words("还 书", Vector3(0, 0.52, 0.26), 0.0038, Color("#2E8B7A"), 25.0)
		r(Vector3(0.02, 0.90, 0.30), Vector3(0.30, 0.04, 0.22), 0.1, 0.5, 0.0, Color("#d9485f"))
		solid(-0.38, 0.38, -0.28, 0.30, 1.2))
	small(func() -> void:
		at(pt([-4.2, -69.9]), PI, func() -> void:
			_bike_plain(Vector3(0, 0, 0.3), PI * 0.5 - 0.2, Color("#a8384a"))
			_bike_plain(Vector3(0.9, 0, 0.3), PI * 0.5 - 0.15, Color("#2b2f38"), false)))
	solids.append([pt([-4.6, -69.7]), Vector2(0.95, 0.8), 0.0, 1.0])


## 图书馆的高窗：里头灯亮着，一格一格的书架
func _lib_window(x: float, y: float, w: float, h: float) -> void:
	bx("hall_up", x - w * 0.5, x + w * 0.5, y, y + h, -0.75, -0.70)
	for row in 3:
		var yy := y + 0.15 + row * 0.62
		bx("wood", x - w * 0.5, x + w * 0.5, yy - 0.05, yy, -0.72, -0.40)
		for k in int(w / 0.14):
			bx("flat", x - w * 0.5 + 0.03 + k * 0.14, x - w * 0.5 + 0.14 + k * 0.14, yy, yy + 0.34 + 0.08 * ((k * 3 + row) % 3), -0.66, -0.44, GOODS[(k * 5 + row * 3) % GOODS.size()].lerp(Color("#8a6a4a"), 0.35))
	bx("lamp", x - w * 0.3, x + w * 0.3, y + h - 0.35, y + h - 0.28, -0.6, -0.3, Color("#ffe9b8"))
	for e: Array in [[-w * 0.5, w * 0.5, 0.0, 0.08], [-w * 0.5, w * 0.5, h - 0.08, h], [-w * 0.5, -w * 0.5 + 0.08, 0.0, h], [w * 0.5 - 0.08, w * 0.5, 0.0, h], [-0.03, 0.03, 0.0, h], [-w * 0.5, w * 0.5, h * 0.66, h * 0.66 + 0.06]]:
		bx("enamel", x + e[0], x + e[1], y + e[2], y + e[3], -0.18, -0.08, Color("#4f7a6c"))


# ---------------------------------------------------------------- 墙

func _square_walls() -> void:
	# 影院西边那一小段墙：贴满了旧海报
	by([-1.49, -47.94], [0.99, -47.62], 0.75, [0, -44], func() -> void:
		for k in 2:
			bx("flat", -0.62 + k * 0.66, -0.04 + k * 0.66, 1.0, 1.95, 0.02, 0.03, [Color("#d98a3a"), Color("#3f7a8a")][k])
			_head(-0.33 + k * 0.66, 1.52, 0.035, 0.15, ["cap", "bob"][k], [Color("#f4e9cc"), Color("#f2b13e")][k], Color("#eebf9c"), 1.5))
	# 空地北墙里外都有东西：里头朝南，照得着太阳
	by([-30.0, -50.5], [-7.5, -50.5], 4.0, [-20, -60], func() -> void: _kids_wall(6.0, 0))
	by([-30.0, -50.5], [-7.5, -50.5], 12.6, [-20, -60], func() -> void: _news_board())
	by([-30.0, -50.5], [-7.5, -50.5], 19.0, [-20, -60], func() -> void:
		_climb(Vector3(0.0, 1.7, 0.08), 2.0, 0.75, 150)
		_climb(Vector3(0.1, 2.45, -0.02), 2.3, 0.22, 90))
	by([-30.0, -50.5], [-30.0, -70.6], 5.0, [-20, -60], func() -> void:
		_climb(Vector3(0.0, 1.7, 0.08), 1.9, 0.75, 150)
		_climb(Vector3(0.1, 2.45, -0.02), 2.2, 0.22, 90))
	by([-30.0, -50.5], [-30.0, -70.6], 11.0, [-20, -60], func() -> void: _say(0.0, "爱惜花木", Color("#3f7463"), 3.0))
	by([-30.0, -50.5], [-30.0, -70.6], 16.4, [-20, -60], func() -> void:
		for s: float in [-1.0, 1.0]:
			at(Vector3(s * 0.9, 0, 0.5), 0.0, func() -> void: prop("planter_long", Vector3.ZERO, 0.0, 1.0))
		solid(-1.7, 1.7, 0.1, 0.9, 0.7)
		_climb(Vector3(0.3, 1.6, 0.08), 1.2, 0.7, 90))
	# 东墙背着影院：一溜戏报栏
	by([-1.0, -63.82], [-1.0, -50.5], 3.4, [-8, -58], func() -> void:
		_climb(Vector3(0.0, 1.7, 0.08), 1.5, 0.75, 120)
		_climb(Vector3(0.1, 2.45, -0.02), 1.8, 0.22, 80))
	by([-1.0, -63.82], [-1.0, -50.5], 8.4, [-8, -58], func() -> void: _film_posters())
	by([-30.0, -70.6], [-22.5, -70.6], 3.6, [-20, -60], func() -> void:
		_climb(Vector3(0.0, 1.7, 0.08), 2.4, 0.75, 170)
		_climb(Vector3(0.1, 2.45, -0.02), 2.7, 0.22, 100))
