extends "res://scripts/town3d/town_house.gd"
## 街上摆着的小件：花盆、花池子、长凳、路灯。哪块都用，做一遍要经得起走到跟前看，面又得省——
## 道具库里的一排花盆近五千面，连描边小一万，摆哪儿哪儿就超；这儿自己搭的一排不到一千。
## prop("pots_row") / prop("planter_long") / prop("bench_park") 照旧喊，落到这儿来。

const CLAY := Color("#b0623f")
const LEAVES: Array[Color] = [Color("#5f8f43"), Color("#4a7a46"), Color("#7fa04a"), Color("#3f6f52")]
const BLOOMS: Array[Color] = [Color("#d8455f"), Color("#f0b23e"), Color("#f4ece0"), Color("#e77fa0"), Color("#d8452f")]


func prop(n: String, where: Vector3, yaw := 0.0, s := 1.0) -> void:
	match n:
		"pots_row":
			at(where, yaw, func() -> void: _pot_row(s))
		"planter_long":
			at(where, yaw, func() -> void: _planter(s))
		"bench_park":
			at(where, yaw, func() -> void: _park_bench(s / 1.4))
		_:
			super.prop(n, where, yaw, s)


## 公园长椅：两头铸铁的腿带卷花扶手，坐面五条、靠背四条木板，朝 +Z。k 是 1 的时候坐面离地 0.60（人比真人大三成），街坊照这个高坐
func _park_bench(k: float) -> void:
	var iron := Color("#2c4a48")
	var wood := Color("#b0693c")
	for q: float in [-1.0, 1.0]:
		var x := q * 0.70 * k
		var line := func(pts: Array, w: float) -> void:
			rod(pts.map(func(v: Vector2) -> Vector3: return Vector3(x, v.y * k, v.x * k)), w * k, iron, 5)
		line.call([Vector2(0.30, 0.0), Vector2(0.25, 0.20), Vector2(0.28, 0.44), Vector2(0.25, 0.565)], 0.024)      # 前腿往外撇一点
		line.call([Vector2(-0.30, 0.0), Vector2(-0.20, 0.30), Vector2(-0.19, 0.56), Vector2(-0.33, 1.14)], 0.024)      # 后腿一路上去就是靠背的骨头
		line.call([Vector2(0.27, 0.555), Vector2(-0.20, 0.545)], 0.022)
		line.call([Vector2(0.25, 0.16), Vector2(0.0, 0.30), Vector2(-0.235, 0.17)], 0.016)      # 两条腿当中一道弯
		line.call([Vector2(0.26, 0.56), Vector2(0.32, 0.70), Vector2(0.27, 0.83), Vector2(0.10, 0.85), Vector2(-0.26, 0.86)], 0.024)      # 扶手
		line.call([Vector2(0.27, 0.83), Vector2(0.35, 0.80), Vector2(0.35, 0.74), Vector2(0.30, 0.745)], 0.016)      # 扶手头上的卷
		line.call(arc(0.03, 0.71, 0.095, 0.095, 9, 0.0, TAU), 0.012)      # 扶手底下一个圈
		for z: float in [0.30, -0.30]:
			bit("c", x - 0.045 * k, x + 0.045 * k, 0.0, 0.03 * k, (z - 0.06) * k, (z + 0.06) * k, FF | BB | RR | LL | UU, iron)
	for i in 5:      # 坐面，前头那条低一点，不硌腿
		r(Vector3(0, (0.582 - (0.012 if i == 0 else 0.0)) * k, (0.245 - i * 0.098) * k), Vector3(1.62, 0.034, 0.082) * k, 0.16 if i == 0 else -0.03, 0.0, 0.0, wood.lerp(Color("#8e5130"), 0.22 * ((i * 3) % 4)), "enamel")
	for i in 4:
		var y := 0.72 + i * 0.118
		r(Vector3(0, y * k, (-0.19 - (y - 0.56) * 0.24) * k), Vector3(1.62, 0.088 if i < 3 else 0.105, 0.032) * k, -0.236, 0.0, 0.0, wood.lerp(Color("#8e5130"), 0.22 * ((i * 3 + 1) % 4)), "enamel")
	for q: float in [-1.0, 1.0]:      # 螺丝帽
		for i in 4:
			var y := 0.72 + i * 0.118
			bit("c", q * 0.70 * k - 0.014 * k, q * 0.70 * k + 0.014 * k, (y - 0.014) * k, (y + 0.014) * k, (-0.19 - (y - 0.56) * 0.24) * k, (-0.158 - (y - 0.56) * 0.24) * k, FF, Color("#d8c48a"))


## 一片叶：两头尖、当中宽的扁条，六个面，哪边看都有。a 根、b2 尖，wide 半宽，往 sag 那边垂
func blade_leaf(a: Vector3, b2: Vector3, wide: float, col: Color, key := "c") -> void:
	var st := _tool(key)
	var d := b2 - a
	var side_ := d.cross(Vector3.UP)
	side_ = (side_ if side_.length_squared() > 0.00001 else Vector3.RIGHT).normalized()
	var up := side_.cross(d).normalized()
	var m := a + d * 0.45 + up * d.length() * 0.10
	var ring := [m + side_ * wide, m + up * wide * 0.35, m - side_ * wide]
	for k in 3:
		var p: Vector3 = ring[k]
		var q: Vector3 = ring[(k + 1) % 3]
		var n: Vector3 = [(up + side_ * 0.5).normalized(), (up - side_ * 0.5).normalized(), -up][k]
		_face3(st, a, p, q, n, col.darkened(0.12))
		_face3(st, b2, p, q, n, col.lightened(0.05))


## 一朵花：八个面的小陀螺，朝天那面浅一点
func blossom(c: Vector3, r_: float, col: Color) -> void:
	var st := _tool("c")
	for k in 5:
		var a0 := TAU * k / 5.0
		var a1 := TAU * (k + 1) / 5.0
		var p := c + Vector3(cos(a0) * r_, r_ * 0.30, sin(a0) * r_)
		var q := c + Vector3(cos(a1) * r_, r_ * 0.30, sin(a1) * r_)
		_face3(st, c - Vector3(0, r_ * 0.5, 0), p, q, Vector3(cos(a0 + 0.6), -0.3, sin(a0 + 0.6)).normalized(), col.darkened(0.18))
		_face3(st, c + Vector3(0, r_ * 0.12, 0), p, q, Vector3(cos(a0 + 0.6) * -0.3, 1.0, sin(a0 + 0.6) * -0.3).normalized(), col)


## 一只盆连着里头种的。kind：0 红陶盆君子兰 1 青釉盆月季 2 搪瓷脸盆的葱和花 3 红陶盆里的仙人球 4 木箱子里的辣椒
func potted(c: Vector3, k: float, kind: int, seed_: int) -> void:
	var top := 0.2 * k
	match kind:
		0, 3:
			lathe(c, [[0.085 * k, 0.0], [0.125 * k, 0.155 * k], [0.145 * k, 0.16 * k], [0.145 * k, 0.20 * k], [0.12 * k, 0.20 * k]], CLAY.lerp(Color("#8f4f3a"), _dice(seed_) * 0.6), 8)
		1:
			lathe(c, [[0.09 * k, 0.0], [0.15 * k, 0.09 * k], [0.14 * k, 0.17 * k], [0.155 * k, 0.21 * k], [0.13 * k, 0.21 * k]], Color("#5f8f8f"), 8, "shiny")
		2:
			lathe(c, [[0.13 * k, 0.0], [0.185 * k, 0.12 * k]], Color("#eceade"), 10, "enamel")
			lathe(c, [[0.185 * k, 0.12 * k], [0.20 * k, 0.13 * k], [0.18 * k, 0.13 * k]], Color("#3f6ea8"), 10, "enamel")
			top = 0.12 * k
		4:
			bit("wood", c.x - 0.19 * k, c.x + 0.19 * k, 0.0, 0.19 * k, c.z - 0.14 * k, c.z + 0.14 * k, FF | RR | LL, Color.WHITE, true)
			for y: float in [0.03, 0.14]:
				bit("wood", c.x - 0.20 * k, c.x + 0.20 * k, y * k, (y + 0.035) * k, c.z + 0.14 * k, c.z + 0.155 * k, SHELF)
			top = 0.18 * k
	var r_ := (0.125 if kind != 2 else 0.18) * k
	_face_up(c + Vector3(0, top - 0.015 * k, 0), r_, Color("#54433a"))
	var col := LEAVES[seed_ % 4]
	var o := c + Vector3(0, top - 0.02 * k, 0)
	match kind:
		0:      # 一片片往两边排开的宽叶，当中抽一枝花
			for i in 8:
				var s := 1.0 if i % 2 else -1.0
				var h := 0.16 + 0.045 * (i / 2)
				var far := (0.20 - 0.035 * (i / 2)) * s
				blade_leaf(o, o + Vector3(far * k * 1.15, h * k, (0.05 - 0.02 * i) * k), 0.034 * k, col)
			if _dice(seed_ + 3) < 0.6:
				blade_leaf(o, o + Vector3(0, 0.34 * k, 0.02), 0.012 * k, LEAVES[2])
				for i in 4:
					blossom(o + Vector3(cos(i * 1.7) * 0.045 * k, (0.35 + 0.02 * (i % 2)) * k, sin(i * 1.7) * 0.045 * k), 0.040 * k, Color("#e8683a"))
		1, 4:      # 一蓬枝叶，梢上开着花、挂着椒
			for i in 12:
				var a := i * 2.39996
				var e := 0.35 + 0.65 * float(i) / 11.0
				var tip := Vector3(cos(a) * 0.17 * e, 0.40 - 0.27 * e + 0.05 * (i % 2), sin(a) * 0.17 * e) * k
				blade_leaf(o + tip * 0.35, o + tip, 0.040 * k, LEAVES[(seed_ + i % 2) % 4])
			for i in 5:
				var a := i * 2.1 + seed_
				var p := o + Vector3(cos(a) * 0.11, 0.30 + 0.05 * (i % 3), sin(a) * 0.11) * k
				if kind == 1:
					blossom(p, 0.048 * k, BLOOMS[seed_ % 5])
				else:
					blade_leaf(p, p + Vector3(0.01, -0.085, 0.02) * k, 0.016 * k, Color("#d23c2c"), "shiny")
		2:      # 葱：一把直直的细条
			for i in 11:
				var a := i * 2.39996
				var p := o + Vector3(cos(a), 0, sin(a)) * 0.13 * k * sqrt((i + 0.5) / 11.0)
				blade_leaf(p, p + Vector3(cos(a) * 0.05, 0.26 + 0.07 * (i % 3), sin(a) * 0.05) * k, 0.014 * k, LEAVES[(i + 1) % 3])
		3:
			ell(o + Vector3(0, 0.085 * k, 0), Vector3(0.10, 0.11, 0.10) * k, Color("#5f8a55"), 8, 5)
			for i in 3:
				blossom(o + Vector3(cos(i * 2.1) * 0.04, 0.19, sin(i * 2.1) * 0.04) * k, 0.028 * k, BLOOMS[(seed_ + 3) % 5])


func _face_up(c: Vector3, r_: float, col: Color) -> void:
	var st := _tool("c")
	for k in 6:
		_face3(st, c, c + Vector3(cos(TAU * k / 6.0), 0, sin(TAU * k / 6.0)) * r_, c + Vector3(cos(TAU * (k + 1) / 6.0), 0, sin(TAU * (k + 1) / 6.0)) * r_, Vector3.UP, col)


## 墙根一排盆，一米二宽：高的矮的前后错着，不排成队
func _pot_row(s: float) -> void:
	var first := int(_dice(1) * 5.0)
	var x := -0.50
	for i in 4:
		var big := 1.12 + 0.45 * _dice(i + 10)
		potted(Vector3(x * s, 0.0, (0.02 if i % 2 else 0.15) * s), big * s, (first + i * 3) % 5, i + first)
		x += 0.25 * big + 0.03
	_foot("props", Vector3(-0.58 * s, 0, -0.10 * s), Vector3(0.58 * s, 0.3, 0.32 * s), true)


## 两米长的水泥花池子：口上一圈压边，正面两块起线脚的板，里头一丛花
func _planter(s: float) -> void:
	var w := 1.0 * s
	var d := 0.28 * s
	var h := 0.40 * s
	bit("concrete", -w, w, 0.0, h, -d, d, ALL & ~DD & ~UU, Color.WHITE, true)
	frame_up("concrete", w + 0.035 * s, d + 0.035 * s, h, 0.065 * s, 0.07 * s)
	for z: float in [1.0, -1.0]:
		at(Vector3(0, 0, z * d), 0.0 if z > 0.0 else PI, func() -> void:
			for e: float in [-0.5, 0.5]:
				raised("concrete", (e - 0.44) * w, (e + 0.44) * w, 0.07 * s, h - 0.09 * s, 0.002, 0.028 * s, 0.04 * s))
	quad("c", Vector3(-w, h - 0.03, d), Vector3(w, h - 0.03, d), Vector3(w, h - 0.03, -d), Vector3(-w, h - 0.03, -d), Vector3.UP, Color("#54433a"))
	var one := BLOOMS[int(_dice(2) * 5.0) % 5]
	var two := BLOOMS[int(_dice(5) * 5.0 + 1.0) % 5]
	for i in 30:
		var p := Vector3(lerpf(-0.92, 0.92, (i + 0.5) / 30.0) * w, h - 0.04, (_dice(i + 20) - 0.5) * 1.3 * d)
		var lean := Vector3(_dice(i + 60) - 0.5, 0, _dice(i + 90) - 0.5)
		blade_leaf(p, p + (lean * 0.30 + Vector3(0, 0.20 + 0.14 * _dice(i + 120), 0)) * s, 0.036 * s, LEAVES[i % 4])
	for i in 16:
		var p := Vector3(lerpf(-0.90, 0.90, (i + 0.5) / 16.0) * w, h + (0.15 + 0.11 * _dice(i + 150)) * s, (_dice(i + 180) - 0.5) * 1.5 * d)
		blossom(p, 0.050 * s, one if i % 3 else two)
	_foot("props", Vector3(-w, 0, -d), Vector3(w, 0.3, d), true)


## 池子口上的一圈压边，平放着：外沿 w × d，厚 t，宽 in_
func frame_up(key: String, w: float, d: float, y: float, t: float, in_: float) -> void:
	bit(key, -w, w, y - t * 0.5, y + t * 0.5, d - in_, d, ALL, Color.WHITE, true)
	bit(key, -w, w, y - t * 0.5, y + t * 0.5, -d, -d + in_, ALL, Color.WHITE, true)
	bit(key, -w, -w + in_, y - t * 0.5, y + t * 0.5, -d + in_, d - in_, RR | LL | UU | DD)
	bit(key, w - in_, w, y - t * 0.5, y + t * 0.5, -d + in_, d - in_, RR | LL | UU | DD)


## 长条凳：三根木条的面，四条往外撇的方腿，腿中间拉一根枨子
func bench_at(p: Vector3, yaw: float, long := 1.1, h := 0.42, col := Color("#8a5f3e")) -> void:
	at(p, yaw, func() -> void:
		var l := long * 0.5
		for k in 3:
			bit("enamel" if col.s < 0.35 or col.h > 0.2 else "c", -l, l, h - 0.035, h, -0.135 + k * 0.094, -0.053 + k * 0.094, ALL, col.lightened(0.05 * (k % 2)), k != 1)
		for s: float in [-1.0, 1.0]:
			var x := s * (l - 0.13)
			bit("c", x - 0.025, x + 0.025, h - 0.09, h - 0.035, -0.12, 0.12, ALL & ~UU, col.darkened(0.28))
			for z: float in [-1.0, 1.0]:
				bc("c", Vector3(x + s * 0.025, (h - 0.05) * 0.5, z * 0.118), Vector3(0.046, h - 0.03, 0.046), 0.0, -z * 0.11, col.darkened(0.22))
		bit("c", -l + 0.15, l - 0.15, h * 0.36, h * 0.36 + 0.035, -0.016, 0.016, ALL & ~RR & ~LL, col.darkened(0.3)))
