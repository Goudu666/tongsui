extends "res://scripts/metro3d/metro_kit.gd"
## 站厅东墙那幅大壁画：十三米长、三米高，一站一幅，走过闸机就认得出到哪儿了（docs/METRO3D.md）。
## 顶上有一排洗墙灯，颜色照写的来，不吃站里的影子。都是一层压一层的色块，和孔版海报一个路子。paint(哪一幅) 画在 x -6.5..6.5、y 0.6..3.45 的一块板上，脸朝 +Z。

const W2 := 6.5
const Y0 := 0.60
const Y1 := 3.45

var _z := 0.0


func paint(what: String) -> void:
	_z = 0.0
	match what:
		"年画": _carp()
		"风筝": _kites()
		_: _river_dusk()


## 站厅顶上吊着的，和画配一套：河是一队纸船，年画是一群鲤鱼灯，风筝是沙燕。抬头就认得到哪站了。
## 原点在站厅当中的地面，吊在两米七往上，不挡路，也让开当中那块「进站」的牌子
const ALOFT := [[1.6, 3.9, 3.05], [3.3, -4.3, 2.95], [4.4, 5.3, 3.20], [6.0, 3.2, 2.85], [6.4, -2.6, 3.15], [7.4, 0.3, 3.00], [2.2, -5.9, 3.25], [5.3, -5.6, 2.90], [-4.2, 3.6, 3.05], [-5.0, -3.7, 3.10], [-2.6, 5.4, 3.20], [-3.0, -5.5, 2.95]]

func aloft(what: String) -> void:
	for i in ALOFT.size():
		var q: Array = ALOFT[i]
		var p := Vector3(q[0], q[2], q[1])
		var one := _carp_lamp if what == "年画" else _swallow if what == "风筝" else _paper_boat
		_hang(Transform3D(Basis(Vector3.UP, PI * 0.5 + 0.35 * sin(i * 2.3)), p), func() -> void:
			rod([Vector3(0, 0.05, 0), Vector3(0, 3.9 - p.y, 0)], 0.006, Color("#6d6672"), 3)
			one.call(0.95 + 0.17 * (i % 3), i))


## 在原点搭一件，搭完挪到位、并进同一批（不能用 at()：那个直接挂在站厅上，换站时拿不下来）
func _hang(xf: Transform3D, build_it: Callable) -> void:
	var keep := _st
	_st = {}
	build_it.call()
	var mine := _st
	_st = keep
	for key: String in mine:
		_tool(key).append_from((mine[key] as SurfaceTool).commit(), 0, xf)


func _paper_boat(k: float, i: int) -> void:
	var col: Color = [Color("#f6f1e4"), Color("#8fc3cf"), Color("#f6f1e4"), Color("#e79aa2"), Color("#f2cf7a")][i % 5]
	for s: float in [1.0, -1.0]:      # 两片船帮往外撇，当中一片尖帆
		var n := Vector3(0, -0.35, s).normalized()
		quad("c", Vector3(-0.50, 0.10, s * 0.10) * k, Vector3(0.50, 0.10, s * 0.10) * k, Vector3(0.27, -0.16, 0) * k, Vector3(-0.27, -0.16, 0) * k, n, col)
		tri("c", Vector3(-0.24, 0.06, s * 0.03) * k, Vector3(0.24, 0.06, s * 0.03) * k, Vector3(0, 0.44, 0) * k, Vector3(0, 0.2, s).normalized(), col.darkened(0.10))
		rod([Vector3(-0.50, 0.10, s * 0.10) * k, Vector3(0.50, 0.10, s * 0.10) * k], 0.008, col.darkened(0.35), 3)


func _carp_lamp(k: float, i: int) -> void:
	var col: Color = [Color("#e0452f"), Color("#f09a34"), Color("#d93a52")][i % 3]
	ell(Vector3.ZERO, Vector3(0.40, 0.20, 0.16) * k, col, 12, 8)
	ell(Vector3(0, -0.05, 0) * k, Vector3(0.36, 0.165, 0.15) * k, Color("#fbe3b0"), 12, 6)
	for s: float in [1.0, -1.0]:
		ell(Vector3(0.27, 0.05, s * 0.115) * k, Vector3(0.045, 0.045, 0.02) * k, Color("#fff8e6"), 8, 5)
		ell(Vector3(0.28, 0.05, s * 0.135) * k, Vector3(0.022, 0.022, 0.012) * k, Color("#2b2a33"), 6, 4)
		for c in 3:
			rod([Vector3(0.10 - c * 0.14, 0.14 - 0.02 * c, s * 0.11) * k, Vector3(0.04 - c * 0.14, 0.02, s * 0.165) * k, Vector3(0.10 - c * 0.14, -0.08, s * 0.14) * k], 0.010, Color("#f7cf6a"), 3)
		tri("c", Vector3(-0.34, 0, s * 0.01) * k, Vector3(-0.80, 0.26, s * 0.01) * k, Vector3(-0.60, 0.0, s * 0.01) * k, Vector3(0, 0, s), col)
		tri("c", Vector3(-0.34, 0, s * 0.01) * k, Vector3(-0.80, -0.26, s * 0.01) * k, Vector3(-0.60, 0.0, s * 0.01) * k, Vector3(0, 0, s), col)
		tri("c", Vector3(0.10, 0.17, s * 0.01) * k, Vector3(-0.22, 0.15, s * 0.01) * k, Vector3(-0.16, 0.34, s * 0.01) * k, Vector3(0, 0, s), Color("#f7cf6a"))
		tri("c", Vector3(0.08, -0.12, s * 0.13) * k, Vector3(-0.08, -0.13, s * 0.13) * k, Vector3(-0.12, -0.30, s * 0.24) * k, Vector3(0, 0, s), Color("#f7cf6a"))


func _swallow(k: float, i: int) -> void:
	var a: Color = [Color("#D9485F"), Color("#2E8B7A"), Color("#e9a63c"), Color("#4a76a8")][i % 4]
	var dark: Color = [Color("#4A3546"), Color("#2b2a33")][i % 2]
	var xf := Transform3D(Basis(Vector3.RIGHT, 0.95).scaled(Vector3.ONE * k), Vector3.ZERO)      # 肚皮朝下斜着，站在底下看得见整只
	var wing := [[-0.72, 0.30], [-0.16, 0.30], [0.16, 0.30], [0.72, 0.30], [0.66, 0.02], [0.14, -0.10], [-0.14, -0.10], [-0.66, 0.02]].map(func(q: Array) -> Vector2: return Vector2(q[0], q[1]))
	prism(wing, -0.008, 0.008, a, xf)
	prism([Vector2(-0.13, 0.42), Vector2(0.13, 0.42), Vector2(0.10, -0.25), Vector2(-0.10, -0.25)], -0.014, 0.014, dark, xf)
	for s: float in [-1.0, 1.0]:
		prism([Vector2(s * 0.02, -0.20), Vector2(s * 0.11, -0.20), Vector2(s * 0.30, -0.54), Vector2(s * 0.13, -0.48)], -0.010, 0.010, dark, xf)
		prism(arc(s * 0.42, 0.14, 0.10, 0.10, 12, 0.0, TAU * 11.0 / 12.0), -0.013, 0.013, Color("#f7efdc"), xf)
		prism(arc(s * 0.42, 0.14, 0.05, 0.05, 10, 0.0, TAU * 0.9), -0.017, 0.017, dark, xf)
		prism(arc(s * 0.06, 0.34, 0.032, 0.032, 8, 0.0, TAU * 7.0 / 8.0), -0.019, 0.019, Color("#f7efdc"), xf)


func _rect(x0: float, x1: float, y0: float, y1: float, col: Color) -> void:
	_z += 0.0016
	bx("ceil", x0, x1, y0, y1, _z, _z + 0.001, col)


func _poly(p: Array, col: Color) -> void:
	_z += 0.0016
	prism(p, _z, _z + 0.001, col, Transform3D.IDENTITY, "ceil")


func _paint_disc(x: float, y: float, rad: float, col: Color, n := 28) -> void:
	_poly(arc(x, y, rad, rad, n, 0.0, TAU - TAU / n), col)


## 一圈环
func _hoop(x: float, y: float, rad: float, t: float, col: Color, n := 36) -> void:
	_z += 0.0016
	for i in n:
		var a := TAU * i / n
		var c := TAU * (i + 1) / n
		prism([Vector2(x + cos(a) * rad, y + sin(a) * rad), Vector2(x + cos(c) * rad, y + sin(c) * rad), Vector2(x + cos(c) * (rad - t), y + sin(c) * (rad - t)), Vector2(x + cos(a) * (rad - t), y + sin(a) * (rad - t))], _z, _z + 0.001, col, Transform3D.IDENTITY, "ceil")


func _line(a: Vector2, c: Vector2, t: float, col: Color) -> void:
	var n := (c - a).orthogonal().normalized() * t * 0.5
	_poly([a + n, c + n, c - n, a - n], col)


## 一条起伏的色带，底下一直铺到 y0
func _hills(fn: Callable, y0: float, col: Color, x0 := -W2, x1 := W2, n := 40) -> void:
	var p: Array = [Vector2(x0, y0)]
	for i in n + 1:
		var x := lerpf(x0, x1, float(i) / n)
		p.append(Vector2(x, clampf(fn.call(x), y0 + 0.002, Y1)))
	p.append(Vector2(x1, y0))
	_poly(p, col)


## 海河傍晚：桥上的摩天轮、铁桥、楼、夜航的船
func _river_dusk() -> void:
	var sky := [Color("#3f4f78"), Color("#7a6590"), Color("#d27f78"), Color("#f0ab74"), Color("#f7cf8c")]
	for i in 5:
		_rect(-W2, W2, Y1 - 0.38 * (i + 1) if i < 4 else 1.42, Y1 - 0.38 * i, sky[i])
	_paint_disc(-2.9, 1.72, 0.42, Color("#fdeebb"))
	for q: Array in [[-5.2, 3.0, 1.1], [-0.6, 2.72, 1.5], [4.7, 2.95, 1.2]]:      # 长条的云
		for k in 3:
			_poly(arc(float(q[0]) + k * 0.4, float(q[1]) - k * 0.07, float(q[2]) * (1.0 - 0.2 * k), 0.07, 20, 0.0, TAU - 0.3), Color("#f6c9a0").lerp(Color("#b57f93"), k * 0.4))
	# 远楼、近楼
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for layer in 2:
		var x := -W2
		while x < W2 - 0.2:
			var w := rng.randf_range(0.28, 0.62)
			var h := rng.randf_range(0.25, 0.75) * (1.0 - 0.25 * layer) + (0.5 if layer == 0 and rng.randf() > 0.8 else 0.0)
			var x1 := minf(x + w, W2)
			_rect(x, x1, 1.40, 1.50 + h, Color("#8a6f95") if layer == 0 else Color("#4f4a72"))
			if layer == 1:
				for k in int(w / 0.14):
					for j in int(h / 0.16):
						if rng.randf() < 0.45:
							bx("ceil", x + 0.05 + k * 0.14, x + 0.11 + k * 0.14, 1.54 + j * 0.16, 1.61 + j * 0.16, _z + 0.001, _z + 0.0022, Color("#f6cf7a"))
			x = x1 + rng.randf_range(0.0, 0.10)
	# 水：一道一道
	for i in 7:
		_rect(-W2, W2, Y0, 1.40 - i * 0.115, [Color("#d98d78"), Color("#a8728a"), Color("#6f6690"), Color("#4f6a92"), Color("#3f6f8c"), Color("#35607c"), Color("#2c5068")][i])
	for i in 26:
		var x := rng.randf_range(-W2 + 0.3, W2 - 0.9)
		var y := rng.randf_range(Y0 + 0.05, 1.34)
		_rect(x, x + rng.randf_range(0.2, 0.7), y, y + 0.022, Color("#f6c890") if absf(x + 2.7) < 1.3 else Color("#93a9bf"))
	# 桥，桥上的摩天轮
	var deck := 1.58
	_rect(-W2, W2, deck, deck + 0.10, Color("#f4eee1"))
	_rect(-W2, W2, deck - 0.05, deck, Color("#c8473f"))
	for s: float in [-1.0, 1.0]:
		_poly([Vector2(1.9 + s * 0.22, deck), Vector2(1.9 + s * 0.62, 0.92), Vector2(1.9 + s * 0.46, 0.92), Vector2(1.9 + s * 0.06, deck + 0.9)], Color("#f4eee1"))
	for s: float in [-1.0, 1.0]:
		_line(Vector2(1.9 + s * 0.55, deck), Vector2(1.9, 2.42), 0.07, Color("#f4eee1"))
	for k in 14:
		var a := TAU * k / 14.0
		_line(Vector2(1.9, 2.42), Vector2(1.9 + cos(a) * 0.88, 2.42 + sin(a) * 0.88), 0.014, Color("#f2dcc0"))
	_hoop(1.9, 2.42, 0.94, 0.07, Color("#f4eee1"))
	_hoop(1.9, 2.42, 0.80, 0.025, Color("#d9485f"))
	for k in 14:
		var a := TAU * k / 14.0
		_paint_disc(1.9 + cos(a) * 0.94, 2.42 + sin(a) * 0.94 - 0.03, 0.07, [Color("#d9485f"), Color("#2E8B7A"), Color("#f2c84e")][k % 3], 12)
	_paint_disc(1.9, 2.42, 0.10, Color("#c8473f"))
	# 左边一座铁桥的拱
	for k in 12:
		var a := PI * k / 12.0
		var c := PI * (k + 1) / 12.0
		_line(Vector2(-4.4 + cos(a) * 1.5, deck + sin(a) * 0.72), Vector2(-4.4 + cos(c) * 1.5, deck + sin(c) * 0.72), 0.06, Color("#2f4a5c"))
		_line(Vector2(-4.4 + cos(a) * 1.5, deck + 0.05), Vector2(-4.4 + cos(a) * 1.5, deck + sin(a) * 0.72), 0.022, Color("#2f4a5c"))
	for x: float in [-5.9, -2.9]:
		_rect(x - 0.10, x + 0.10, 0.98, deck, Color("#6d5f72"))
	# 夜航船两条
	for q: Array in [[-0.9, 0.98, 1.0], [4.7, 0.82, 1.25]]:
		var x: float = q[0]
		var y: float = q[1]
		var k: float = q[2]
		_poly([Vector2(x - 0.8 * k, y + 0.08 * k), Vector2(x + 0.9 * k, y + 0.08 * k), Vector2(x + 0.66 * k, y - 0.14 * k), Vector2(x - 0.66 * k, y - 0.14 * k)], Color("#f4eee1"))
		_rect(x - 0.56 * k, x + 0.5 * k, y + 0.08 * k, y + 0.30 * k, Color("#4A3546"))
		for j in 6:
			_rect(x + (-0.50 + j * 0.165) * k, x + (-0.40 + j * 0.165) * k, y + 0.13 * k, y + 0.25 * k, Color("#ffd98a"))
		_rect(x - 0.62 * k, x + 0.56 * k, y + 0.30 * k, y + 0.34 * k, Color("#D9485F"))
		_rect(x - 0.5 * k, x + 0.4 * k, y - 0.21 * k, y - 0.18 * k, Color("#ffd98a"))
	for q: Array in [[-1.9, 2.5], [-1.5, 2.62], [-2.25, 2.66], [0.3, 2.3]]:      # 海鸥
		for s: float in [-1.0, 1.0]:
			_line(Vector2(q[0], q[1]), Vector2(float(q[0]) + s * 0.13, float(q[1]) + 0.07), 0.026, Color("#f8f2e4"))


## 连年有余那一路：两条大鲤鱼、荷花、祥云
func _carp() -> void:
	_rect(-W2, W2, Y0, Y1, Color("#f3e3c0"))
	for k in 8:
		for j in 3:
			_hoop(-5.9 + k * 1.5 + (0.75 if j % 2 else 0.0), 0.95 + j * 0.95, 0.34, 0.018, Color("#e8d09c"), 20)
	_hills(func(x: float) -> float: return 1.25 + 0.10 * sin(x * 2.1), Y0, Color("#7fb8ae"))
	_hills(func(x: float) -> float: return 1.02 + 0.09 * sin(x * 2.1 + 1.6), Y0, Color("#4f9a92"))
	_hills(func(x: float) -> float: return 0.80 + 0.07 * sin(x * 2.1 + 3.0), Y0, Color("#2f6f72"))
	for q: Array in [[-4.9, 1.10, 0.62], [-0.1, 0.98, 0.78], [5.0, 1.14, 0.58], [2.6, 0.86, 0.46], [-2.7, 0.84, 0.44]]:      # 荷叶
		_poly(arc(q[0], q[1], float(q[2]), float(q[2]) * 0.34, 24, 0.0, TAU - 0.26), Color("#2E8B7A"))
		_poly(arc(float(q[0]) - 0.05, float(q[1]) + 0.03, float(q[2]) * 0.8, float(q[2]) * 0.22, 24, 0.0, TAU - 0.26), Color("#4fae8f"))
	for q: Array in [[-5.3, 1.9, 0.9], [0.0, 2.10, 1.25], [5.4, 1.95, 0.85]]:      # 荷花
		_line(Vector2(q[0], 0.98), Vector2(q[0], q[1]), 0.05, Color("#2f7a66"))
		for i in 7:
			var a := lerpf(0.25, PI - 0.25, [0, 6, 1, 5, 2, 4, 3][i] / 6.0)
			var d := Vector2(cos(a), sin(a)) * 0.55 * float(q[2])
			var n := d.orthogonal() * 0.30
			var o := Vector2(q[0], q[1])
			_poly([o, o + d * 0.55 + n, o + d, o + d * 0.55 - n], Color("#e8738a").lerp(Color("#f8d3cf"), i / 7.0))
		_paint_disc(q[0], float(q[1]) + 0.05, 0.10 * float(q[2]), Color("#f2c84e"), 14)
	for s: float in [-1.0, 1.0]:      # 两条鲤鱼头对头
		var o := Vector2(s * 2.75, 2.05)
		var body: Array = []
		var back: Array = []
		for i in 13:
			var u := i / 12.0
			var mid := Vector2(-s * (0.95 - 1.9 * u), 0.42 * sin(u * PI * 1.1) - 0.05)
			var t := 0.44 * sin(pow(u, 0.72) * PI) * (1.0 - 0.18 * u) + 0.05
			body.append(o + mid + Vector2(0, t))
			back.push_front(o + mid - Vector2(0, t * 0.9))
		_poly(body + back, Color("#d9485f"))
		var tail := o + Vector2(s * 0.92, -0.10)
		_poly([tail, tail + Vector2(s * 0.62, 0.52), tail + Vector2(s * 0.40, 0.0), tail + Vector2(s * 0.66, -0.44)], Color("#e9a63c"))
		_poly([o + Vector2(-s * 0.35, 0.72), o + Vector2(s * 0.35, 1.02), o + Vector2(s * 0.50, 0.66)], Color("#e9a63c"))
		_poly([o + Vector2(-s * 0.25, -0.18), o + Vector2(s * 0.20, -0.62), o + Vector2(s * 0.22, -0.10)], Color("#e9a63c"))
		for i in 4:      # 鳞
			for j in 3:
				var c := o + Vector2(-s * (0.28 - i * 0.24), 0.52 - j * 0.20 - absf(i - 1.0) * 0.05)
				_poly(arc(c.x, c.y, 0.115, 0.10, 12, 0.0, PI), Color("#f2b64e") if (i + j) % 2 else Color("#f6d9a0"))
		_paint_disc(o.x - s * 0.68, o.y + 0.34, 0.12, Color("#f8f2e4"), 18)
		_paint_disc(o.x - s * 0.70, o.y + 0.34, 0.065, Color("#2b2a33"), 14)
		for k in 2:
			_line(o + Vector2(-s * 0.92, 0.10), o + Vector2(-s * (1.12 + 0.06 * k), -0.12 - 0.12 * k), 0.025, Color("#2b2a33"))
		for i in 3:      # 浪
			_hoop(s * (4.3 + i * 0.5), 1.42, 0.26, 0.05, Color("#f6efe0"), 20)
	for q: Array in [[-6.0, 3.0], [-1.0, 3.06], [1.3, 2.98], [4.2, 3.05]]:      # 祥云
		for k in 3:
			_paint_disc(float(q[0]) + k * 0.26, float(q[1]) + (0.07 if k == 1 else 0.0), 0.17, Color("#d9866a"), 18)
			_paint_disc(float(q[0]) + k * 0.26, float(q[1]) + (0.07 if k == 1 else 0.0), 0.11, Color("#f7e6c4"), 16)


## 房顶上的风筝：一片瓦顶，满天的沙燕、蜈蚣、蝴蝶
func _kites() -> void:
	for i in 5:
		_rect(-W2, W2, Y0, Y1 - 0.5 * i, [Color("#7fc0d0"), Color("#95cdd4"), Color("#b0d9d8"), Color("#cfe5da"), Color("#ece8d2")][i])
	for q: Array in [[-5.0, 2.6, 0.5], [-1.0, 3.0, 0.42], [3.6, 2.45, 0.55], [5.7, 3.05, 0.36]]:
		for k in 4:
			_paint_disc(float(q[0]) + (k - 1.5) * 0.44 * float(q[2]) * 1.6, float(q[1]) + (0.10 if k in [1, 2] else 0.0), float(q[2]) * (0.46 if k in [1, 2] else 0.32), Color("#fbf6ea"), 20)
	_hills(func(x: float) -> float: return 1.45 + 0.16 * sin(x * 0.8 + 0.4), Y0, Color("#8fbf9a"))
	for k in 7:      # 一排瓦顶
		var x := -6.2 + k * 2.05
		var h: float = 1.18 + 0.16 * ((k * 2) % 3)
		_rect(x - 0.78, x + 0.78, Y0, h, [Color("#d9a07c"), Color("#c9785e"), Color("#dcb98e")][k % 3])
		_poly([Vector2(x - 0.98, h), Vector2(x + 0.98, h), Vector2(x + 0.66, h + 0.36), Vector2(x - 0.66, h + 0.36)], Color("#5c6470") if k % 2 else Color("#6d7480"))
		_rect(x - 0.68, x + 0.68, h + 0.34, h + 0.40, Color("#3f4450"))
		for s: float in [-0.38, 0.38]:
			_rect(x + s - 0.17, x + s + 0.17, h - 0.44, h - 0.14, Color("#f6d98a") if (k + int(s * 3)) % 2 else Color("#4f6f78"))
	for q: Array in [[-4.0, 1.72], [0.15, 1.80], [4.2, 1.70]]:      # 树
		for k in 3:
			_paint_disc(float(q[0]) + (k - 1) * 0.34, float(q[1]) + (0.16 if k == 1 else 0.0), 0.32, Color("#3f8573") if k != 1 else Color("#56a082"), 20)
	for q: Array in [[-3.0, 2.75, 1.05, "#D9485F", "#2b2a33", 0.25], [1.1, 2.55, 1.2, "#2E8B7A", "#4A3546", -0.2], [4.9, 2.85, 0.8, "#e9a63c", "#a8443c", 0.15]]:      # 沙燕
		var o := Vector2(q[0], q[1])
		var k: float = q[2]
		var t: float = q[5]
		var p := func(x: float, y: float) -> Vector2: return o + Vector2(x, y).rotated(t) * k
		_line(o, Vector2(o.x - 0.9, 1.5), 0.012, Color("#4f5560"))
		_poly([p.call(-0.72, 0.30), p.call(-0.16, 0.30), p.call(0.16, 0.30), p.call(0.72, 0.30), p.call(0.60, 0.06), p.call(0.12, 0.02), p.call(-0.12, 0.02), p.call(-0.60, 0.06)], Color(str(q[3])))
		_poly([p.call(-0.13, 0.42), p.call(0.13, 0.42), p.call(0.10, -0.25), p.call(-0.10, -0.25)], Color(str(q[4])))
		for s: float in [-1.0, 1.0]:
			_poly([p.call(s * 0.02, -0.20), p.call(s * 0.11, -0.20), p.call(s * 0.34, -0.66), p.call(s * 0.16, -0.60)], Color(str(q[4])))
			var e: Vector2 = p.call(s * 0.42, 0.18)
			_paint_disc(e.x, e.y, 0.085 * k, Color("#f7efdc"), 16)
			_paint_disc(e.x, e.y, 0.045 * k, Color(str(q[4])), 12)
			var y: Vector2 = p.call(s * 0.055, 0.32)
			_paint_disc(y.x, y.y, 0.032 * k, Color("#f7efdc"), 10)
	for k in 12:      # 一条长蜈蚣
		var u := k / 11.0
		_paint_disc(-1.6 + u * 2.0, 3.16 - 0.22 * sin(u * 5.0), 0.10 - 0.03 * u, [Color("#d9485f"), Color("#f2c84e"), Color("#2E8B7A")][k % 3], 16)
