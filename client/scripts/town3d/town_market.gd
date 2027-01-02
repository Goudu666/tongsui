extends "res://scripts/town3d/town_fair.gd"
## 「早市和戏台」那一块的早市、批发棚、北河沿、后胡同（docs/TOWN3D.md）。戏台和庙会在 town_fair.gd。
## 早市是一条拐一个弯的街：西南边一溜摊子撑着大方伞，东北边四家铺子把货摆到门外，当中留着五米走人。
## 摊子站在哪按「第几段、走了几米、离街心几米」写（spot），不写平面图坐标：街往哪拐，摊子跟着拐。

const LEGS := [["早市口", "菜摊"], ["菜摊", "批发棚"]]
const WET := Color("#5f5b62")

## 一样菜：[半长 Vector3, 几种颜色]
const CROP := {
	"tomato": [Vector3(0.056, 0.052, 0.056), ["#d8432f", "#e0553a", "#cf3a2c"]],
	"cabbage": [Vector3(0.115, 0.10, 0.115), ["#cfe0a0", "#b9d184", "#e3ecc4"]],
	"potato": [Vector3(0.062, 0.048, 0.050), ["#c79f62", "#b88f56"]],
	"onion": [Vector3(0.055, 0.050, 0.055), ["#a8567a", "#b96a84"]],
	"eggplant": [Vector3(0.050, 0.050, 0.120), ["#5a3a6e", "#4c3060"]],
	"cucumber": [Vector3(0.030, 0.030, 0.150), ["#4f8f4a", "#62a052"]],
	"pepper": [Vector3(0.042, 0.042, 0.075), ["#5fa344", "#79b452"]],
	"carrot": [Vector3(0.030, 0.030, 0.130), ["#e5813a", "#dc7030"]],
	"radish": [Vector3(0.052, 0.050, 0.140), ["#7fb356", "#98c46c"]],
	"apple": [Vector3(0.058, 0.055, 0.058), ["#d9543f", "#e58a4a", "#d8432f"]],
	"orange": [Vector3(0.056, 0.053, 0.056), ["#ec9a34", "#f0a844"]],
	"pear": [Vector3(0.055, 0.066, 0.055), ["#e2cf74", "#d3c566"]],
	"greens": [Vector3(0.075, 0.060, 0.170), ["#3f8a46", "#57a04e", "#2f7440"]],
	"bean": [Vector3(0.022, 0.022, 0.190), ["#6fae52", "#86bb5c"]],
}


func market() -> void:
	_market_ground()
	_market_gate()
	_green_stall()
	_market_fruit()
	_fish_stall()
	_radish_stall()
	_cloth_stall()
	_spice_stall()
	_pickle_shop()
	_egg_shop()
	_snack_shop()
	_tofu_shop()
	_in_the_way()
	at(Vector3.ZERO, 0.0, _over_market)
	_wholesale_yard()
	_river_walk()
	_soy_stall()
	_back_lane_life()
	_scrap_stall()
	for q: Array in [[0, 7.4, 0.9, "hatch_c"], [1, 9.4, 0.7, "hatch_a"]]:
		var g := market_at(q[0], q[1], q[2])
		manhole(g.x, g.y, q[3])


## 早市上的一个点：第 leg 段走了 s 米、离街心 off 米（东北为正）。+Z 朝街心
func spot(leg: int, s: float, off: float, build_it: Callable, turn := 0.0) -> void:
	var q := market_at(leg, s, off)
	var d := _leg_dir(leg)
	var n := Vector2(-d.y, d.x) if d.orthogonal().dot(Vector2(1, 1)) < 0.0 else d.orthogonal()
	n = n if n.x > 0.0 else -n
	var face_ := -n if off >= 0.0 else n
	at(pt([q.x, q.y]), atan2(face_.x, -face_.y) + turn, build_it)


func _leg_dir(leg: int) -> Vector2:
	var a: Array = P0["点"][LEGS[leg][0]]
	var c: Array = P0["点"][LEGS[leg][1]]
	return (Vector2(c[0], c[1]) - Vector2(a[0], a[1])).normalized()


func market_at(leg: int, s: float, off: float) -> Vector2:
	var a: Array = P0["点"][LEGS[leg][0]]
	var d := _leg_dir(leg)
	var n := d.orthogonal()
	return Vector2(a[0], a[1]) + d * s + (n if n.x > 0.0 else -n) * off


func _market_ground() -> void:
	small(func() -> void:
		for i in 26:      # 菜叶子、洒的水
			var q := market_at(i % 2, _deco.randf_range(0.5, 14.0), _deco.randf_range(-2.3, 2.6))
			bc("flat", pt([q.x, q.y], 0.016), Vector3(0.13, 0.005, 0.08), _deco.randf() * TAU, 0.0, [Color("#8fb65a"), Color("#6c9a48"), Color("#d8d49a")][i % 3]))
	for q: Array in [[0, 7.9, -1.0, 1.5, 0.9], [0, 2.4, -1.4, 1.1, 0.5], [1, 7.2, 2.5, 1.2, 0.8], [1, 12.8, 2.3, 1.5, 0.8], [0, 11.6, 0.9, 0.9, 0.6]]:
		var p := market_at(q[0], q[1], q[2])
		stain(pt([p.x, p.y]), q[3], q[4], WET, 0.013)
	for r_: Dictionary in P0["路"]:      # 后胡同是砖地
		if str(r_["名"]) == "后胡同":
			var a: Array = P0["点"][r_["从"]]
			var c: Array = P0["点"][r_["到"]]
			var va := Vector2(a[0], a[1])
			var vc := Vector2(c[0], c[1])
			at(Vector3.ZERO, 0.0, func() -> void: slab("lane_ground", road_poly(va, vc + (vc - va).normalized() * 0.5, float(r_["宽"]) + 0.3), 0.0125))


# ---------------------------------------------------------------- 摊子的零件

## 小圆疙瘩：三十五个面，没有底，上头亮底下暗（颜色写在点上）。菜、果子、鸡蛋都是它
func _nub(p: Vector3, rr: Vector3, col: Color, yaw := 0.0, key := "c") -> void:
	var st := _tool(key)
	var turn := Basis(Vector3.UP, yaw)
	var tone := [col.lightened(0.20), col.lightened(0.08), col, col.darkened(0.26)]
	var ring := func(k: int, j: int) -> Array:
		var w: float = [0.0, 0.74, 1.0, 0.82][j]
		var u := Vector3(cos(TAU * k / 7.0) * w, [1.0, 0.66, 0.05, -0.52][j], sin(TAU * k / 7.0) * w)
		return [p + turn * (u * rr), turn * (Vector3(u.x / rr.x, u.y / rr.y, u.z / rr.z).normalized()), tone[j]]
	var put := func(list: Array) -> void:
		for v: Array in list:
			st.set_color(v[2])
			st.set_normal(v[1])
			st.set_uv(Vector2.ZERO)
			st.add_vertex(v[0])
	var top := [p + Vector3(0, rr.y, 0), Vector3.UP, tone[0]]
	for k in 7:
		var a: Array = ring.call(k, 1)
		var c: Array = ring.call(k + 1, 1)
		put.call([top, a, c])
		for j in [1, 2]:
			var d: Array = ring.call(k, j + 1)
			var e: Array = ring.call(k + 1, j + 1)
			put.call([a, d, e, a, e, c])
			a = d
			c = e


## 一格菜：木头框，里头堆得冒尖
func bin(x: float, y: float, z: float, w: float, d: float, kind: String) -> void:
	var spec: Array = CROP[kind]
	var rr: Vector3 = spec[0]
	var cols: Array = (spec[1] as Array).map(func(c: String) -> Color: return Color(c))
	bx("c", x - w * 0.5, x + w * 0.5, y, y + 0.05, z - d * 0.5, z + d * 0.5, (cols[0] as Color).darkened(0.25))
	for s: float in [-1.0, 1.0]:
		bx("wood_light", x - w * 0.5, x + w * 0.5, y, y + 0.10, z + s * d * 0.5 - 0.012, z + s * d * 0.5 + 0.012)
		bx("wood_light", x + s * w * 0.5 - 0.012, x + s * w * 0.5 + 0.012, y, y + 0.10, z - d * 0.5, z + d * 0.5)
	small(func() -> void:
		var nx := maxi(2, int((w - 0.04) / (rr.x * 2.0)))
		var nz := maxi(1, int((d - 0.04) / (rr.z * 2.0)))
		_crop_trim(x, y, z, w, d, kind, nx, nz)
		for lay in 3:
			if nx - lay < 1 or (nz - lay < 1 and nz > 1):
				break
			for i in nx - lay:
				for j in maxi(1, nz - lay):
					if lay < 2 and nz - lay > 2 and nx - lay > 2 and i > 0 and j > 0 and i < nx - lay - 1 and j < nz - lay - 1:      # 埋在当中的，不画
						continue
					var p := Vector3(x + (i - (nx - lay - 1) * 0.5) * rr.x * 2.0, y + 0.05 + rr.y * (0.7 + 1.45 * lay), z + (j - (maxi(1, nz - lay) - 1) * 0.5) * rr.z * 2.0)
					_nub(p + Vector3(_deco.randf_range(-0.01, 0.01), 0, 0), rr * _deco.randf_range(0.92, 1.08), cols[(i + j * 2 + lay) % cols.size()], _deco.randf_range(-0.16, 0.16)))


## 菜果上的零碎：西红柿、茄子、果子头上一颗绿把儿，青菜白菜支着叶子。一堆一堆没有这个就是一堆球
func _crop_trim(x: float, y: float, z: float, w: float, d: float, kind: String, nx: int, nz: int) -> void:
	var rr: Vector3 = CROP[kind][0]
	match kind:
		"tomato", "apple", "orange", "pear":
			for lay in 3:
				for i in nx - lay:
					for j in maxi(1, nz - lay):
						if lay < 2 and j < maxi(1, nz - lay) - 1:      # 压在底下看不见的不画
							continue
						var p := Vector3(x + (i - (nx - lay - 1) * 0.5) * rr.x * 2.0, y + 0.05 + rr.y * (1.62 + 1.45 * lay), z + (j - (maxi(1, nz - lay) - 1) * 0.5) * rr.z * 2.0)
						if kind == "tomato":
							for k in 4:
								var a := k * PI * 0.5 + i
								tri("flat", p + Vector3(cos(a + 0.5), 0, sin(a + 0.5)) * 0.008, p + Vector3(cos(a), -0.35, sin(a)) * rr.x * 0.62, p + Vector3(cos(a - 0.5), 0, sin(a - 0.5)) * 0.008, Vector3.UP, Color("#4f8a3a"))
						else:
							rod([p - Vector3(0, 0.006, 0), p + Vector3(0.008, 0.020, 0)], 0.0045, Color("#6a4a2c"), 3)
							if (i + j + lay) % 3 == 0:
								tri("flat", p, p + Vector3(0.034, 0.016, 0.012), p + Vector3(0.018, 0.010, -0.018), Vector3.UP, Color("#5f9a44"))
		"eggplant", "pepper", "carrot", "radish", "cucumber":
			for i in nx:
				var q := Vector3(x + (i - (nx - 1) * 0.5) * rr.x * 2.0, y + 0.05 + rr.y * 0.9, z + (nz - 1) * rr.z + rr.z * 0.92)
				if kind == "radish" or kind == "carrot":
					for k in 2:
						Sheet.petal(self, "sepal", q - Vector3(0, 0, 0.02), q + Vector3(0.012 * (k * 2 - 1), 0.03, 0.05), q + Vector3(0.03 * (k * 2 - 1), 0.02 + 0.02 * k, 0.11), Vector3.RIGHT, 0.035, Color(0.62, 0.92, 0.55))
				else:
					rod([q - Vector3(0, 0, 0.012), q + Vector3(0, 0.012, 0.022)], 0.008, Color("#3f6f38"), 4)
		"greens", "cabbage":
			var big := 0.15 if kind == "cabbage" else 0.19
			for i in nx:
				for j in nz:
					var p := Vector3(x + (i - (nx - 1) * 0.5) * rr.x * 2.0, y + 0.10, z + (j - (nz - 1) * 0.5) * rr.z * 2.0)
					for k in 4:
						var a := k * PI * 0.5 + i * 0.9 + j
						var o := Vector3(cos(a), 0, sin(a))
						var tint := Color(0.50, 0.80, 0.42) if kind == "greens" else Color(0.92, 1.0, 0.78)
						Sheet.petal(self, "sepal", p + o * 0.01, p + o * big * 0.42 + Vector3(0, big * 0.62, 0), p + o * big * 0.80 + Vector3(0, big * (0.98 if k % 2 else 0.80), 0), Vector3(-o.z, 0, o.x), big * 0.62, tint)


## 两层高低的货台，蒙着布；kinds 一格一样，先前排后后排
func _tiers(w: float, kinds: Array, cloth_: Color, z := 0.0) -> void:
	var n := kinds.size() / 2
	bx("c", -w * 0.5, w * 0.5, 0.0, 0.62, z - 0.52, z, cloth_)
	bx("c", -w * 0.5, w * 0.5, 0.0, 0.84, z - 1.06, z - 0.52, cloth_.darkened(0.10))
	drape(-w * 0.5 - 0.02, w * 0.5 + 0.02, 0.02, 0.60, z + 0.015, cloth_, int(w * 3.0), 0.8, 0.0, 0.03)
	for s: float in [-1.0, 1.0]:
		bx("c", s * w * 0.5 - 0.012, s * w * 0.5 + 0.012, 0.02, 0.60, z - 0.5, z, cloth_.darkened(0.06))
	bx("c", -w * 0.5 - 0.03, w * 0.5 + 0.03, 0.50, 0.62, z + 0.02, z + 0.045, cloth_.lightened(0.28))
	for i in kinds.size():
		var row := 0 if i < n else 1
		var ww := w / n
		bin(-w * 0.5 + ww * (i % n + 0.5), 0.62 + 0.22 * row, z - 0.26 - 0.53 * row, ww - 0.06, 0.46, kinds[i])
	solid(-w * 0.5 - 0.05, w * 0.5 + 0.05, z - 1.1, z + 0.05, TALL)


## 大方伞：一根粗竹竿撑着，四面布，一道深一道浅，边上垂一圈
func big_umbrella(p: Vector3, half: float, h: float, cols: Array, yaw := 0.0, drop := 0.52) -> void:
	if era == "now" and area == "zaoshi":      # 收拾过的市场：伞都是一个颜色
		cols = [Color("#2f8f8a"), Color("#f4f1e6")]
	at(p, yaw, func() -> void:
		pole(Vector3.ZERO, 0.032, h, Color("#b8924e"), 0.026, 6)
		bx("stone", -0.20, 0.20, 0.0, 0.16, -0.20, 0.20)
		var top := Vector3(0, h, 0)
		for i in 4:
			var b0 := Basis(Vector3.UP, PI * 0.5 * i)
			for k in 4:
				var u := lerpf(-half, half, k / 4.0)
				var v := lerpf(-half, half, (k + 1) / 4.0)
				var a := b0 * Vector3(u, h - drop - 0.05 * sin(PI * k / 4.0), half)
				var c := b0 * Vector3(v, h - drop - 0.05 * sin(PI * (k + 1) / 4.0), half)
				var nn := b0 * Vector3(0, half, drop).normalized()
				var col: Color = cols[(k + i) % cols.size()]
				tri("c", a, c, top, nn, col)
				tri("c", a, c, top, -nn, col.darkened(0.22))
				var dn := Vector3(0, -0.16, 0)
				quad("c", a, c, c + dn, a + dn, b0 * Vector3.BACK, col.darkened(0.05))
				quad("c", a, c, c + dn, a + dn, b0 * Vector3.FORWARD, col.darkened(0.25))
			rod([Vector3(0, h - 0.62, 0), b0 * Vector3(half * 0.62, h - drop * 0.66, half * 0.62)], 0.012, Color("#b8924e"), 3))


## 插在货上的纸牌子
func tag(p: Vector3, text: String, w := 0.56, col := Color("#f4eedd"), ink := Color("#a8342c")) -> void:
	rod([p - Vector3(0, 0.26, 0.01), p], 0.008, WOOD_L, 3)
	bx("c", p.x - w * 0.5, p.x + w * 0.5, p.y - 0.10, p.y + 0.12, p.z - 0.006, p.z + 0.006, col)
	words(text, p + Vector3(0, 0.01, 0.012), 0.0036, ink, 20.0)
	era_only(["now"], func() -> void:      # 扫码付钱的小牌子，竖在价牌边上
		var q := p + Vector3(w * 0.5 + 0.16, 0.02, 0.0)
		rod([q - Vector3(0, 0.28, 0.01), q], 0.008, Color("#b9bec1"), 3)
		bx("c", q.x - 0.13, q.x + 0.13, q.y - 0.17, q.y + 0.15, q.z - 0.008, q.z + 0.006, Color("#2f8f5b"))
		scan(q + Vector3(0, 0.0, 0.008), 0.18))


## 杆秤，横在货上
func steelyard(p: Vector3, yaw := 0.3) -> void:
	at(p, yaw, func() -> void:
		rod([Vector3(-0.34, 0.03, 0), Vector3(0.34, 0.05, 0)], 0.010, Color("#8a5a34"), 4)
		cyl("c", Vector3(-0.40, 0.0, 0), 0.12, 0.13, 0.02, 10, BRASS)
		ell(Vector3(0.20, 0.03, 0.03), Vector3(0.035, 0.05, 0.035), IRON, 6, 4))


## 筐：条编的，里头堆着什么
func hamper(p: Vector3, rad: float, h: float, kind := "", n := 11) -> void:
	lathe(p, [[rad * 0.74, 0.0], [rad * 0.96, h * 0.55], [rad, h], [rad * 1.07, h], [rad * 1.04, h * 0.93], [rad * 0.85, h * 0.86]], Color("#c29a5c"), 11)
	cyl("c", p + Vector3(0, h * 0.84, 0), rad * 0.9, rad * 0.9, 0.01, 10, Color("#6b5540") if kind == "" else Color(CROP[kind][1][0]).darkened(0.25))
	if kind == "":
		return
	small(func() -> void:
		var rr: Vector3 = CROP[kind][0]
		for i in n:
			var a := i * 2.4
			var q := rad * 0.80 * sqrt((i + 0.3) / n)
			_nub(p + Vector3(cos(a) * q, h * 0.90 + rr.y * (1.4 - 1.1 * q / rad), sin(a) * q), rr, Color(CROP[kind][1][i % (CROP[kind][1] as Array).size()]), a))


# ---------------------------------------------------------------- 早市口、天上的绳

## 横过街口的红布幅，两面都有字：进了早市抬头就看见
func _market_gate() -> void:
	spot(0, 0.7, -0.01, func() -> void: _cloth_gate())


func _cloth_gate() -> void:
	at(Vector3.ZERO, PI * 0.5, func() -> void:
		for s: float in [-1.0, 1.0]:
			var x := s * 3.72
			cyl("c", Vector3(x, 0, 0), 0.085, 0.07, 5.0, 8, PILLAR)
			bx("stone", x - 0.22, x + 0.22, 0.0, 0.34, -0.22, 0.22)
			ell(Vector3(x, 5.06, 0), Vector3(0.11, 0.13, 0.11), FAIR_GOLD, 8, 5)
			solid(x - 0.24, x + 0.24, -0.24, 0.24, 3.0)
			red_lamp(Vector3(x, 3.62, 0.30), 0.95)
			red_lamp(Vector3(x, 3.62, -0.30), 0.95)
			rod([Vector3(x, 3.60, -0.32), Vector3(x, 3.60, 0.32)], 0.016, IRON, 4)
		rod([Vector3(-3.72, 4.82, 0), Vector3(3.72, 4.82, 0)], 0.03, WOOD_L, 5)
		for s: float in [1.0, -1.0]:
			at(Vector3.ZERO, 0.0 if s > 0.0 else PI, func() -> void:
				drape(-3.3, 3.3, 3.78, 4.80, 0.02, Color("#b5332c"), 9, 1.0, 0.0, 0.03)
				bx("flat", -3.2, 3.2, 3.86, 3.90, 0.055, 0.06, FAIR_GOLD)
				bx("flat", -3.2, 3.2, 4.66, 4.70, 0.055, 0.06, FAIR_GOLD)
				for k in 2:
					at(Vector3((k - 0.5) * 2.3, 4.28, 0.058), 0.0, func() -> void:
						bc("flat", Vector3.ZERO, Vector3(0.84, 0.84, 0.006), 0.0, 0.0, Color("#f0dfae"))
						words("早市"[k], Vector3(0, 0.0, 0.012), 0.0180, Color("#a82c28"), 80.0)))
		for k in 7:
			small(func() -> void: cyl("c", Vector3(-3.0 + k, 3.62, 0), 0.02, 0.05, 0.18, 5, Color("#e2b04a"))))


func _over_market() -> void:
	var hi := func(leg: int, s: float, off: float, y: float) -> Vector3:
		var q := market_at(leg, s, off)
		return pt([q.x, q.y], y)
	for q: Array in [[0, 3.6, 4.9, 3.5], [0, 9.2, 4.9, 3.4], [1, 4.0, 4.7, 3.4], [1, 9.8, 4.7, 3.5]]:
		pennants(hi.call(q[0], q[1], -3.85, q[2]), hi.call(q[0], float(q[1]) + 0.7, 4.3, q[3]), 0.55, 16)
	for q: Array in [[0, 6.4, 4.8, 3.5], [0, 12.0, 4.8, 3.5], [1, 7.0, 4.8, 3.5], [1, 13.0, 4.7, 3.6]]:
		bulbs(hi.call(q[0], q[1], -3.85, q[2]), hi.call(q[0], float(q[1]) - 0.8, 4.3, q[3]), 0.5, 10)
	for q: Array in [[0, 3.6], [0, 6.4], [0, 9.2], [0, 12.0], [1, 4.0], [1, 7.0], [1, 9.8], [1, 13.0]]:
		pole(hi.call(q[0], q[1], -3.86, 0.0), 0.045, 4.95, OLDWOOD, 0.035, 6)
	for q: Array in [[0, 3.0, -0.4], [0, 8.8, -0.4], [1, 3.6, -0.2], [1, 10.6, -0.2]]:      # 街当中悬着的灯，天没亮就开张，夜里收摊也靠它
		var p: Vector3 = hi.call(q[0], q[1], q[2], 4.0)
		_add_lamp(p, pick({"old": Color(1.0, 0.78, 0.48), "now": Color(0.93, 0.95, 0.98)}), 8.5, 1.8, 0.0)


# ---------------------------------------------------------------- 西南边的摊子

func _green_stall() -> void:
	spot(0, 2.9, -2.35, func() -> void:
		big_umbrella(Vector3(0.1, 0, -0.95), 1.55, 3.37, [Color("#3f8a6c"), Color("#efe6d2")])
		_tiers(2.7, ["tomato", "cucumber", "pepper", "eggplant", "cabbage", "greens", "bean", "greens"], Color("#4a6f86"))
		tag(Vector3(-0.35, 1.28, -0.5), "当天摘的", 0.66)
		steelyard(Vector3(0.95, 0.96, -0.05))
		hamper(Vector3(-1.72, 0, 0.05), 0.27, 0.34, "onion")
		hamper(Vector3(1.75, 0, 0.0), 0.30, 0.30, "cabbage", 7)
		solid(-2.05, 2.05, -0.3, 0.35, 0.4))


func _market_fruit() -> void:
	spot(0, 6.15, -2.35, func() -> void:
		big_umbrella(Vector3(0, 0, -0.95), 1.50, 3.22, [Color("#c8473c"), Color("#f0e4cc")], 0.06)
		_tiers(2.4, ["apple", "orange", "pear", "orange", "apple", "pear"], Color("#8a3f3a"))
		tag(Vector3(0.0, 1.26, -0.5), "不甜不要钱", 0.78)
		season_only(["summer", "autumn"], func() -> void:      # 西瓜堆在地上
			for q: Array in [[-0.55, 0.17, 0.30], [-0.15, 0.17, 0.34], [0.25, 0.17, 0.30], [-0.36, 0.44, 0.31], [0.05, 0.44, 0.32]]:
				ell(Vector3(q[0], q[1], q[2]), Vector3(0.20, 0.165, 0.165), Color("#3f7a44"), 9, 6)
				for k in 3:
					_hoop_up(Vector3(q[0], q[1], q[2]), 0.168, (k - 1) * 0.09, Color("#28502f"))
			solid(-0.8, 0.5, 0.1, 0.55, 0.6)))


## 瓜皮上的一道深纹
func _hoop_up(c: Vector3, rad: float, x: float, col: Color) -> void:
	var w := rad * sqrt(maxf(0.0, 1.0 - pow(x / 0.20, 2.0)))
	var pts: Array = []
	for i in 7:
		var a := PI * i / 6.0
		pts.append(c + Vector3(x, sin(a) * w, cos(a) * w))
	rod(pts, 0.012, col, 3)


## 鱼摊：白铁大盆里游着活鱼，案板上一条，地上全是水
func _fish_stall() -> void:
	spot(0, 9.3, -2.35, func() -> void:
		big_umbrella(Vector3(0, 0, -1.0), 1.50, 3.32, [Color("#4c7ba0"), Color("#e9ede6")], -0.05)
		for q: Array in [[-0.85, -0.42, 0.52], [0.25, -0.50, 0.46]]:
			var rad := float(q[2])
			lathe(Vector3(q[0], 0, q[1]), [[rad * 0.86, 0.0], [rad, 0.36], [rad * 1.05, 0.36], [rad * 0.96, 0.32], [rad * 0.94, 0.28]], Color("#b9c1c4"), 16, "shiny")
			cyl("shiny", Vector3(q[0], 0.28, q[1]), rad * 0.94, rad * 0.94, 0.006, 16, Color("#6f9aa4"))
			small(func() -> void:
				for k in 5:
					var a := k * 1.3
					_nub(Vector3(float(q[0]) + cos(a) * rad * 0.5, 0.285, float(q[1]) + sin(a) * rad * 0.5), Vector3(0.17, 0.035, 0.05), [Color("#4a5a60"), Color("#c96a3c"), Color("#5c6a6c")][k % 3], a + 1.3)
				rod([Vector3(float(q[0]) + rad, 0.5, q[1]), Vector3(float(q[0]) + rad * 0.6, 0.3, q[1])], 0.012, Color("#9fb0a4"), 4))
		solid(-1.45, 0.78, -1.05, 0.15, TALL)
		at(Vector3(1.20, 0, -0.45), 0.0, func() -> void:
			bx("wood_light", -0.36, 0.36, 0.66, 0.74, -0.42, 0.42)
			legs(-0.34, 0.34, -0.40, 0.40, 0.66, 0.03, OLDWOOD)
			_nub(Vector3(-0.05, 0.78, 0.05), Vector3(0.055, 0.05, 0.24), Color("#b7c0c0"), 0.3, "shiny")
			b(0.16, 0.26, 0.74, 0.76, -0.24, 0.06, Color("#c7ccd0"))
			b(0.18, 0.24, 0.74, 0.78, 0.06, 0.22, OLDWOOD)
			solid(-0.38, 0.38, -0.44, 0.44, TALL))
		for k in 3:      # 挂着的带鱼
			rod([Vector3(-0.9 + k * 0.28, 1.92, -1.0), Vector3(-0.9 + k * 0.28, 1.90 - 0.55, -0.98), Vector3(-0.86 + k * 0.28, 1.22, -0.94)], 0.028, Color("#c9d2d4"), 4)
		rod([Vector3(-1.2, 1.94, -1.0), Vector3(0.1, 1.94, -1.0)], 0.014, WOOD_L, 4)
		tag(Vector3(0.25, 1.05, -1.0), "活 鱼", 0.5, Color("#3f6f9a"), Color("#f4f1e6")))


## 沙窝萝卜：码成一座小山，切开一个给人看
func _radish_stall() -> void:
	spot(0, 12.35, -2.4, func() -> void:
		big_umbrella(Vector3(0, 0, -0.95), 1.45, 3.17, [Color("#d9a03c"), Color("#f2e8d0")], 0.04)
		bx("c", -1.15, 1.15, 0.0, 0.60, -1.0, 0.0, Color("#6f7f5a"))
		small(func() -> void:
			for lay in 5:
				for i in 8 - lay:
					for j in (2 if lay < 3 else 1):
						_nub(Vector3((i - (7 - lay) * 0.5) * 0.25, 0.66 + lay * 0.095, -0.34 - 0.30 * j - lay * 0.05), Vector3(0.058, 0.056, 0.155), Color(CROP["radish"][1][(i + lay) % 2]), 0.0)
						bx("flat", (i - (7 - lay) * 0.5) * 0.25 - 0.02, (i - (7 - lay) * 0.5) * 0.25 + 0.02, 0.65 + lay * 0.095, 0.69 + lay * 0.095, -0.20 - lay * 0.05, -0.185 - lay * 0.05, Color("#f0efd8")))
		bx("c", -1.0, 1.0, 0.60, 0.95, -0.95, -0.36, Color("#7fa85a"))
		tag(Vector3(0.72, 1.36, -0.5), "沙窝萝卜", 0.72)
		tag(Vector3(-0.72, 1.28, -0.5), "赛过鸭梨", 0.72)
		solid(-1.2, 1.2, -1.05, 0.05, TALL))


## 布头摊：一卷一卷竖着，挑出来几块搭在杆上
func _cloth_stall() -> void:
	spot(1, 4.9, -2.55, func() -> void:
		big_umbrella(Vector3(0, 0, -0.9), 1.45, 3.32, [Color("#b5607a"), Color("#f0e4d2")], 0.05)
		bx("c", -1.2, 1.2, 0.0, 0.66, -0.85, 0.0, Color("#5a5f7a"))
		var dye := [Color("#d9485f"), Color("#4c7391"), Color("#e6b84a"), Color("#2e8b7a"), Color("#9a74a8"), Color("#e98a5c"), Color("#efe6d2"), Color("#3f4f7a")]
		for i in 9:
			cyl("c", Vector3(-1.02 + i * 0.255, 0.66, -0.62), 0.085, 0.085, 0.74 + 0.10 * (i % 3), 8, dye[i % 8])
			cyl("flat", Vector3(-1.02 + i * 0.255, 1.40 + 0.10 * (i % 3), -0.62), 0.03, 0.03, 0.004, 6, Color("#8a6a4a"))
		for i in 5:
			for k in 3:
				bx("c", -1.08 + i * 0.44, -0.72 + i * 0.44, 0.66 + k * 0.055, 0.71 + k * 0.055, -0.40, -0.06, dye[(i * 3 + k) % 8])
		rod([Vector3(-1.3, 2.02, -0.05), Vector3(1.3, 2.02, -0.05)], 0.018, WOOD_L, 5)
		for x: float in [-1.3, 1.3]:
			rod([Vector3(x, 0, -0.05), Vector3(x, 2.02, -0.05)], 0.018, WOOD_L, 5)
		for i in 4:
			cloth(Vector3(-0.95 + i * 0.63, 2.02, -0.05), 0.46, 0.62 + 0.12 * (i % 2), dye[(i * 2 + 1) % 8], [3, 1, 2, 3][i], "towel")
		solid(-1.35, 1.35, -0.9, 0.05, TALL))


## 干货、调料：一口一口卷着边的布口袋
func _spice_stall() -> void:
	spot(1, 10.0, -2.55, func() -> void:
		big_umbrella(Vector3(0, 0, -0.85), 1.5, 3.22, [Color("#3f6f9a"), Color("#efe6d2")], -0.05)
		var what := [Color("#b5432c"), Color("#d8a03a"), Color("#8a5a34"), Color("#e8dcc0"), Color("#5a4636"), Color("#c87a3a"), Color("#7a8a4a"), Color("#3f3436")]
		for i in 8:
			var p := Vector3(-1.05 + (i % 4) * 0.70, 0.0, -0.30 - 0.62 * (i / 4))
			lathe(p, [[0.25, 0.0], [0.30, 0.20], [0.27, 0.40], [0.31, 0.44], [0.29, 0.49], [0.24, 0.45]], Color("#d9cba6"), 10)
			lathe(p, [[0.25, 0.42], [0.13, 0.52], [0.0, 0.56]], what[i], 10)
		for i in 5:      # 一辫一辫的蒜、辣椒
			var x := -1.1 + i * 0.55
			rod([Vector3(x, 2.15, -0.95), Vector3(x, 1.35, -0.95)], 0.012, Color("#a8905a"), 3)
			small(func() -> void:
				for k in 7:
					_nub(Vector3(x + 0.05 * (1 if k % 2 else -1), 2.05 - k * 0.11, -0.93), Vector3(0.055, 0.05, 0.05) if i % 2 else Vector3(0.03, 0.075, 0.03), Color("#f1e8dc") if i % 2 else Color("#c8342a")))
		rod([Vector3(-1.3, 2.15, -0.95), Vector3(1.3, 2.15, -0.95)], 0.02, WOOD_L, 5)
		for x: float in [-1.3, 1.3]:
			rod([Vector3(x, 0, -0.95), Vector3(x, 2.15, -0.95)], 0.02, WOOD_L, 5)
		tag(Vector3(0.0, 0.92, -0.62), "五香大料", 0.72)
		solid(-1.4, 1.4, -1.25, 0.05, TALL))


# ---------------------------------------------------------------- 东北边的四家铺子

## 一家敞脸的平房铺子，+Z 朝街。inner 里头搭什么，拿到店面那条线 F
func _open_shop(nm: String, key: String, seed_: int, dado: Color, title: String, col: Color, ink: Color, inner: Callable) -> void:
	var o := lot_of(nm)
	at(o.at, float(o.yaw) + PI, func() -> void:
		var F: float = o.deep * 0.5
		var w: float = o.long * 0.5 - 0.42
		house(o.long, o.deep, o.h, {"seed": seed_, "key": key, "deep": 2.0, "stacks": [[o.long * 0.3, -0.7]], "faces": [
			[["gap", -w, 0.0, w * 2.0, 2.55]], [["win", 0.3, 1.1, 1.0, 1.2, GREEN], ["ivy", -1.2, 1.7, 0.7, 1.2, 50]], [["high", -1.0, 2.0, 0.9, 0.55], ["door", 1.0, 0.95, 2.1, OLDWOOD]], [["blind", -0.5, 1.1, 1.0, 1.2], ["flue", 0.9, 2.4]]]})
		_inside(-w, w, F, 2.0, 2.57, dado)
		_tube_light(0.0, 2.47, F - 0.9, 5.4, 1.2, 0.6)
		if era == "now":      # 四家一样高、一样长，从街口看过去是齐的一条
			_fascia(title, 0.0, 3.16, o.long - 0.6, 0.62, F + 0.40, col, ink, 0.0096)
		else:
			board(title, 0.0, 3.16, minf(o.long - 1.0, 0.72 * title.replace(" ", "").length() + 0.9), 0.58, F + 0.40, col, ink, 0.0096, col.darkened(0.35))
		_brackets(0.0, F, 0.9)
		if era != "now":      # 老铺面：门脸上头一道木格挂落，两根垛子贴福字
			Sheet.strip(self, "hang", Vector3(-w, 2.22, F - 0.05), Vector3(w, 2.22, F - 0.05), 0.33)
			for s: float in [-1.0, 1.0]:
				Sheet.card(self, "fu", Vector3(s * (w + 0.22), 1.78, F + 0.012), 0.34, 0.34)
		for s: float in [-1.0, 1.0]:
			Sheet.card(self, "picture", Vector3(s * (w - 0.025), 1.62, F - 0.95), 0.50, 0.75, -s * PI * 0.5)
		_bills(-o.long * 0.5 + 0.30, 1.35, F + 0.014, 1, seed_)
		inner.call(F, w))


func _pickle_shop() -> void:
	_open_shop("酱菜铺", "oldbrick", 71, Color("#8a6a44"), "酱 菜", Color("#3a4f48"), Color("#f3d58c"), func(F: float, w: float) -> void:
		_shelf(-w + 0.1, w - 0.1, 0.9, 2.45, F - 1.97, 0.5, 0.34)
		bx("wood", -w + 0.1, w - 0.1, 0.0, 0.88, F - 1.25, F - 0.85)
		for i in 8:      # 玻璃罐子一溜
			var x := -w + 0.35 + i * 0.47
			cyl("shiny", Vector3(x, 0.88, F - 1.05), 0.12, 0.12, 0.26, 9, [Color("#8a4a2c"), Color("#c87a34"), Color("#7a8a3a"), Color("#a83a30")][i % 4])
			cyl("c", Vector3(x, 1.14, F - 1.05), 0.085, 0.085, 0.05, 9, Color("#b5332c"))
			Sheet.part(self, "label", [0, 8, 11, 12][i % 4], 16, Vector3(x, 1.005, F - 0.926), 0.12, 0.15)
		for i in 6:      # 门口的大酱缸：一口口扣着斗笠盖，有两口敞着
			var x := -w + 0.34 + (i % 3) * 0.80
			var z := F + 0.34 + 0.62 * (i / 3)
			if i == 5:
				continue
			lathe(Vector3(x, 0, z), [[0.20, 0.0], [0.33, 0.30], [0.34, 0.50], [0.27, 0.62], [0.30, 0.65], [0.26, 0.62]], [Color("#5f3f34"), Color("#6f4a38")][i % 2], 13, "enamel")
			Sheet.part(self, "label", [0, 8][i % 2], 16, Vector3(x, 0.38, z + 0.352), 0.24, 0.30)
			if i % 3 == 1:
				cyl("flat", Vector3(x, 0.60, z), 0.26, 0.26, 0.005, 12, Color("#3a2420"))
				ell(Vector3(x - 0.05, 0.64, z - 0.03), Vector3(0.15, 0.09, 0.12), Color("#9a958c"), 8, 5, "stone")      # 压菜的石头
				ell(Vector3(x + 0.12, 0.64, z + 0.10), Vector3(0.09, 0.07, 0.08), Color("#8a867e"), 7, 4, "stone")
			else:
				lathe(Vector3(x, 0.64, z), [[0.37, 0.0], [0.20, 0.13], [0.05, 0.24], [0.0, 0.25]], Color("#c9a45e"), 12)
				bc("flat", Vector3(x, 0.80, z + 0.20), Vector3(0.20, 0.20, 0.005), 0.0, -0.95, Color("#b5332c"))
		solid(-w - 0.05, -w + 2.3, F, F + 1.3, 0.8)
		at(Vector3(w - 0.8, 0, F + 0.35), 0.0, func() -> void:      # 散装的酱菜，白瓷盆
			bx("wood", -0.72, 0.72, 0.0, 0.72, -0.30, 0.30)
			for i in 6:
				var q := Vector3(-0.48 + (i % 3) * 0.48, 0.72, -0.14 + 0.28 * (i / 3))
				bowl(q, 0.15, 0.09, Color("#eef1ec"), [Color("#7a8a3a"), Color("#8a4a2c"), Color("#d8a03a"), Color("#a83a30"), Color("#5f6a34"), Color("#c87a34")][i])
			solid(-0.75, 0.75, -0.32, 0.32, 0.9)))


func _egg_shop() -> void:
	_open_shop("鸡蛋铺", "lime", 72, Color("#7f9a86"), "鲜 蛋", Color("#c2473c"), Color("#f8f1e2"), func(F: float, w: float) -> void:
		_shelf(-w + 0.1, w - 0.1, 0.1, 2.3, F - 1.97, 0.55, 0.34)
		for i in 3:      # 几大筐鸡蛋，埋在麦糠里
			hamper(Vector3(-w + 0.45 + i * 0.86, 0, F + 0.40), 0.38, 0.42)
			cyl("c", Vector3(-w + 0.45 + i * 0.86, 0.36, F + 0.40), 0.34, 0.30, 0.05, 11, Color("#d9bd7c"))
			small(func() -> void:
				for k in 15:
					var a := k * 2.4
					var q := 0.28 * sqrt((k + 0.3) / 15.0)
					_nub(Vector3(-w + 0.45 + i * 0.86 + cos(a) * q, 0.44 + 0.05 * (1.0 - q / 0.28), F + 0.40 + sin(a) * q), Vector3(0.040, 0.046, 0.040), [Color("#e8b78c"), Color("#f3e6d4"), Color("#dfa878")][(k + i) % 3]))
		solid(-w, -w + 2.65, F, F + 0.85, 0.6)
		at(Vector3(-w + 0.45, 0, F + 1.06), 0.0, func() -> void:      # 照鸡蛋的灯箱：木匣子开一溜圆眼，蛋搁上去透亮
			legs(-0.34, 0.34, -0.15, 0.15, 0.62, 0.025, OLDWOOD)
			b(-0.36, 0.36, 0.62, 0.86, -0.17, 0.17, Color("#a8743f"))
			for i in 4:
				cyl("c", Vector3(-0.25 + i * 0.165, 0.86, 0.0), 0.058, 0.058, 0.008, 10, Color("#5a4030"))
				cyl("glow", Vector3(-0.25 + i * 0.165, 0.868, 0.0), 0.046, 0.046, 0.004, 10, Color("#ffcf80"))
				if i != 2:
					ell(Vector3(-0.25 + i * 0.165, 0.915, 0.0), Vector3(0.040, 0.052, 0.040), Color("#ffb878"), 7, 5, "glow")
			words("照 蛋", Vector3(0, 0.74, 0.175), 0.0052, Color("#f8f1e2"), 20.0)
			solid(-0.38, 0.38, -0.2, 0.2, 0.9))
		at(Vector3(w - 0.62, 0, F + 0.42), 0.0, func() -> void:      # 鸡笼子摞两层
			for lay in 2:
				var y := lay * 0.52
				for k in 8:
					for z: float in [-0.28, 0.28]:
						bx("c", -0.56 + k * 0.16 - 0.009, -0.56 + k * 0.16 + 0.009, y, y + 0.48, z - 0.009, z + 0.009, Color("#c79f58"))
				for z: float in [-0.28, 0.28]:
					for yy: float in [0.02, 0.25, 0.47]:
						bx("c", -0.58, 0.58, y + yy - 0.012, y + yy + 0.012, z - 0.014, z + 0.014, Color("#a8823f"))
				bx("c", -0.58, 0.58, y + 0.48, y + 0.51, -0.30, 0.30, Color("#b8924e"))
				small(func() -> void:
					hen(Vector3(-0.24, y + 0.03, 0.0), 0.4 + lay, Color("#b8653a"))
					hen(Vector3(0.26, y + 0.03, 0.02), 2.4 - lay, Color("#efe6d6")))
			solid(-0.62, 0.62, -0.34, 0.34, 1.1))
		small(func() -> void: hen(Vector3(0.9, 0, F + 1.45), 2.0, Color("#3f3a3c"))))


## 卖锅巴菜的：灶台朝着街，一口大锅冒着气
func _snack_shop() -> void:
	_open_shop("小吃铺", "lime", 73, Color("#6fa08a"), "锅 巴 菜", Color("#efe0b8"), Color("#a8342c"), func(F: float, w: float) -> void:
		awning(-w - 0.1, w + 0.1, 2.32, F + 0.02, F + 1.45, 0.42, ["#2f7f72", "#f3ead6"], 0.34)
		for x: float in [-w, w]:
			rod([Vector3(x, 1.95, F), Vector3(x, 2.34, F + 1.35)], 0.016, IRON, 5)
		bx("c", -w + 0.05, 0.2, 0.0, 0.84, F - 0.42, F + 0.30, Color("#c9c2b2"))
		bx("enamel", -w + 0.02, 0.24, 0.84, 0.88, F - 0.46, F + 0.34, Color("#e9ebe6"))
		for k in 6:
			bx("enamel", -w + 0.10 + k * 0.40, -w + 0.46 + k * 0.40, 0.14, 0.72, F + 0.30, F + 0.31, Color("#dfe6e0") if k % 2 else Color("#a9cabb"))
		for q: Array in [[-w + 0.62, 0.38, "#8a5a30"], [-w + 1.52, 0.30, "#efe0c4"]]:      # 卤子锅、浆子锅
			var rad := float(q[1])
			lathe(Vector3(q[0], 0.84, F - 0.05), [[rad * 0.7, 0.0], [rad, 0.16], [rad * 1.08, 0.18], [rad * 0.96, 0.15]], Color("#3a3a40"), 15, "shiny")
			cyl("flat", Vector3(q[0], 0.985, F - 0.05), rad * 0.95, rad * 0.95, 0.006, 15, Color(str(q[2])))
		vapor(Vector3(-w + 0.62, 1.05, F - 0.05), 1.1, 1.5, Color(0.97, 0.95, 0.92), 0.8)
		vapor(Vector3(-w + 1.52, 1.05, F - 0.05), 0.8, 1.2, Color(0.97, 0.95, 0.92), 0.6)
		small(func() -> void:
			for i in 4:      # 一摞一摞的碗、四样小料
				for j in 4:
					cyl("enamel", Vector3(-0.35 + (i % 2) * 0.24, 0.88 + j * 0.05, F - 0.28 + (i / 2) * 0.28), 0.05, 0.095, 0.07, 9, Color("#e9ebe6"))
			for i in 4:
				bowl(Vector3(-0.72, 0.88, F - 0.32 + i * 0.17), 0.065, 0.06, Color("#3f6f9a"), [Color("#a83a30"), Color("#5fa344"), Color("#d8a03a"), Color("#8a5a30")][i]))
		solid(-w, 0.28, F - 0.5, F + 0.36, 1.0)
		board("锅巴菜　烧饼\n老豆腐　面茶", 0.9, 1.75, 1.7, 0.72, F - 1.96, Color("#f0e6cc"), Color("#a8342c"), 0.0042)
		_table(Vector3(w - 0.75, 0, F + 0.75), 0.2)
		bx("c", 0.5, w - 0.1, 0.0, 0.8, F - 1.9, F - 1.3, Color("#9a7a52")))


## 豆腐坊：石磨、一板一板的豆腐盖着湿布，热气
func _tofu_shop() -> void:
	_open_shop("豆腐坊", "oldbrick", 74, Color("#9fb0a4"), "豆 腐 坊", Color("#2f6f7a"), Color("#f4f1e6"), func(F: float, w: float) -> void:
		for i in 2:      # 摞着的板子
			for j in 4:
				bx("wood_light", -w + 0.15 + i * 0.95, -w + 0.95 + i * 0.95, 0.1 + j * 0.30, 0.16 + j * 0.30, F - 1.85, F - 1.15)
				bx("c", -w + 0.20 + i * 0.95, -w + 0.90 + i * 0.95, 0.16 + j * 0.30, 0.27 + j * 0.30, F - 1.80, F - 1.20, Color("#f5efdc"))
		at(Vector3(1.42, 0, F + 0.66), 0.0, func() -> void:      # 石磨，摆在门口
			cyl("stone", Vector3.ZERO, 0.50, 0.46, 0.62, 14)
			cyl("stone", Vector3(0, 0.62, 0), 0.58, 0.58, 0.07, 16)
			cyl("stone", Vector3(0, 0.69, 0), 0.36, 0.36, 0.17, 14)
			cyl("stone", Vector3(0, 0.88, 0), 0.36, 0.36, 0.17, 14)
			rod([Vector3(0.34, 0.97, 0), Vector3(0.72, 0.97, 0.1), Vector3(0.72, 1.18, 0.1)], 0.022, OLDWOOD, 5)
			cyl("flat", Vector3(0, 0.865, 0), 0.38, 0.38, 0.012, 14, Color("#f5efdc"))
			solid(-0.6, 0.6, -0.6, 0.6, 1.1))
		bx("wood", -w + 0.05, 0.75, 0.66, 0.72, F + 0.06, F + 0.80)
		for x: float in [-w + 0.15, -0.6, 0.65]:
			for z: float in [0.14, 0.72]:
				b(x - 0.03, x + 0.03, 0.0, 0.66, F + z - 0.03, F + z + 0.03, OLDWOOD)
		for i in 3:
			var x := -w + 0.52 + i * 0.94
			bx("wood_light", x - 0.40, x + 0.40, 0.72, 0.78, F + 0.12, F + 0.74)
			bx("c", x - 0.35, x + 0.35, 0.78, 0.90, F + 0.16, F + 0.70, Color("#f8f3e2"))
			if i == 1:      # 一板搭着湿布
				bx("c", x - 0.38, x + 0.38, 0.90, 0.915, F + 0.13, F + 0.44, Color("#dfe6e4"))
			else:
				for k in 4:
					bx("flat", x - 0.35 + k * 0.175, x - 0.342 + k * 0.175, 0.9, 0.903, F + 0.16, F + 0.70, Color("#d6ccae"))
				for k in 3:
					bx("flat", x - 0.35, x + 0.35, 0.9, 0.903, F + 0.16 + k * 0.18, F + 0.168 + k * 0.18, Color("#d6ccae"))
		vapor(Vector3(-w + 0.55, 0.95, F + 0.42), 1.0, 0.9, Color(0.97, 0.95, 0.92), 0.5)
		solid(-w, 0.8, F, F + 0.85, 0.95)
		for k in 2:
			bucket(Vector3(w - 0.95 + k * 0.42, 0.03, F - 0.9), Color("#c9a860"), true)
		for k in 3:      # 晾着的豆腐包布
			cloth(Vector3(w - 1.25 + k * 0.52, 2.25, F + 0.28), 0.44, 0.60, Color("#f1ecdc"), 0, "towel")
		rod([Vector3(w - 1.6, 2.25, F + 0.28), Vector3(w + 0.1, 2.25, F + 0.28)], 0.014, WOOD_L, 4))


# ---------------------------------------------------------------- 街当中、拐角

func _in_the_way() -> void:
	spot(0, 4.6, 1.75, func() -> void:      # 挑担子的：两只筐一条扁担，歇在街当中
		hamper(Vector3(-0.62, 0, 0), 0.27, 0.34, "apple")
		hamper(Vector3(0.62, 0, 0.05), 0.27, 0.34, "pear")
		for s: float in [-1.0, 1.0]:
			for a in 3:
				rod([Vector3(s * 0.62 + cos(a * 2.1) * 0.25, 0.34, sin(a * 2.1) * 0.25), Vector3(s * 0.62, 0.80, 0)], 0.008, Color("#a8905a"), 3)
		rod([Vector3(-0.85, 0.78, 0), Vector3(0, 0.90, 0), Vector3(0.85, 0.78, 0)], 0.026, Color("#b08a4a"), 5)
		solid(-0.9, 0.9, -0.3, 0.3, 0.5), 0.5)
	spot(1, 7.8, 1.7, func() -> void:      # 卖鸡毛掸子、笤帚的，一根草把上插满
		pole(Vector3.ZERO, 0.03, 1.9, WOOD_L, 0.03, 6)
		cyl("stone", Vector3.ZERO, 0.20, 0.18, 0.12, 10)
		lathe(Vector3(0, 1.0, 0), [[0.09, 0.0], [0.15, 0.10], [0.15, 0.70], [0.07, 0.80]], Color("#d2b06a"), 9)
		for i in 14:
			var a := i * 2.4
			var d := Vector3(cos(a), 0.75, sin(a)).normalized()
			var q := Vector3(0, 1.10 + 0.62 * i / 14.0, 0)
			rod([q, q + d * 0.34], 0.010, WOOD_L, 3)
			ell(q + d * 0.56, Vector3(0.075, 0.20, 0.075), [Color("#b5404e"), Color("#a8622f"), Color("#3a3236"), Color("#d8a03a")][i % 4], 7, 5)
		solid(-0.3, 0.3, -0.3, 0.3, 1.2))
	spot(0, 13.0, 2.9, func() -> void:      # 拐角上停着一辆三轮，一车大白菜
		at(Vector3.ZERO, PI * 0.5 + 0.12, func() -> void:
			prop("trike", Vector3.ZERO, 0.0, 1.0)
			solid(-1.1, 1.1, -0.5, 0.5, 1.1)))
	spot(1, 1.3, 3.1, func() -> void:      # 地摊：一块布，几样旧家什
		bx("flat", -0.85, 0.85, 0.017, 0.026, -0.52, 0.52, Color("#5f7a8c"))
		small(func() -> void:
			for i in 4:
				_kettle(Vector3(-0.60 + i * 0.36, 0.026, -0.20), [Color("#b9bfc2"), Color("#4f8f80"), Color("#c9605c"), Color("#e0b04a")][i], 0.8)
			for i in 5:
				bowl(Vector3(-0.62 + i * 0.30, 0.026, 0.25), 0.10, 0.07, Color("#eef1ec"), [Color("#3f6f9a"), Color("#c98a6a")][i % 2])
			thermos(Vector3(0.68, 0.026, 0.2), Color("#c4574a"))))


# ---------------------------------------------------------------- 批发棚

## 大棚：十根柱子一片铁皮顶，白菜堆成山；院里停车、过磅
func _wholesale_yard() -> void:
	at(Vector3.ZERO, 0.0, func() -> void:
		_poly("earth", [[-110.4, 20.1], [-91.1, 20.1], [-91.1, 25.0], [-98.2, 31.4], [-110.4, 31.4]], 0.010)
		_poly("concrete", [[-108.9, 21.1], [-97.1, 21.1], [-97.1, 29.9], [-108.9, 29.9]], 0.03))
	var o := lot_of("批发大棚")
	at(o.at, o.yaw, func() -> void:
		var hx: float = o.long * 0.5
		var hz: float = o.deep * 0.5
		var H: float = o.h
		for i in 4:
			for z: float in [-hz + 0.2, 0.0, hz - 0.2]:
				var x := lerpf(-hx + 0.2, hx - 0.2, i / 3.0)
				cyl("c", Vector3(x, 0, z), 0.09, 0.09, H + (0.9 if z == 0.0 else 0.0), 8, GREEN)
				bx("concrete", x - 0.18, x + 0.18, 0.0, 0.30, z - 0.18, z + 0.18)
			var xx := lerpf(-hx + 0.2, hx - 0.2, i / 3.0)
			for s: float in [-1.0, 1.0]:      # 人字架
				rod([Vector3(xx, H, s * (hz - 0.2)), Vector3(xx, H + 1.0, 0)], 0.05, Color("#4f6a62"), 4)
				rod([Vector3(xx, H, s * (hz - 0.2)), Vector3(xx, H, 0)], 0.035, Color("#4f6a62"), 4)
				rod([Vector3(xx, H, s * hz * 0.5), Vector3(xx, H + 0.5, s * hz * 0.5)], 0.03, Color("#4f6a62"), 4)
		for s: float in [-1.0, 1.0]:      # 铁皮瓦，夹着几张透亮的
			var n := 8
			for k in n:
				var x0 := lerpf(-hx - 0.5, hx + 0.5, float(k) / n)
				var x1 := lerpf(-hx - 0.5, hx + 0.5, float(k + 1) / n)
				var c: Color = Color("#d9c98a") if k == 2 or k == 5 else pick({"old": Color("#8f9ea2"), "now": Color("#3f7fb5")})
				var a := Vector3(x0, H + 0.02 - 0.18, s * (hz + 0.7))
				var b2 := Vector3(x1, H + 0.02 - 0.18, s * (hz + 0.7))
				var c2 := Vector3(x1, H + 1.10, 0)
				var d := Vector3(x0, H + 1.10, 0)
				quad("iron", a, b2, c2, d, Vector3(0, 0.95, s * 0.28), c)
				quad("c", a, b2, c2, d, Vector3(0, -0.95, -s * 0.28), c.darkened(0.28))
			bx("c", -hx - 0.5, hx + 0.5, H - 0.24, H - 0.12, s * (hz + 0.68), s * (hz + 0.72), pick({"old": Color("#6f7f80"), "now": Color("#e9ebe6")}))
		board("批 发", hx - 2.4, H - 0.72, 2.4, 0.80, hz - 0.12, Color("#2f6f7a"), Color("#f4f1e6"), 0.0130, Color("#1f4f58"))
		at(Vector3(hx - 0.1, 0, 0.6), PI * 0.5, func() -> void: board("批 发", 0.0, H - 0.72, 2.4, 0.80, 0.0, Color("#2f6f7a"), Color("#f4f1e6"), 0.0130, Color("#1f4f58")))
		mound(Vector3(3.2, 0.03, 1.9), 1.9, 1.5, 1.45, "cabbage", 170, 1.45)
		mound(Vector3(-0.9, 0.03, 2.3), 1.3, 1.1, 0.95, "potato", 130, 1.9)
		mound(Vector3(3.6, 0.03, -2.0), 1.4, 1.2, 1.0, "carrot", 130, 1.9)
		for q: Array in [[-3.3, 1.9, 4, "#c9a06a"], [-4.5, 1.8, 3, "#b88f56"], [-3.4, 0.6, 3, "#c9a06a"], [-4.6, 0.5, 5, "#d2ac78"], [0.6, -2.4, 4, "#b88f56"], [-0.7, -2.5, 3, "#c9a06a"]]:
			for k in int(q[2]):
				_box_of(Vector3(q[0] + 0.03 * (k % 2), 0.03 + k * 0.38, q[1]), Color(str(q[3])), k == int(q[2]) - 1, int(absf(float(q[0]) * 3.0)))
		for i in 9:      # 麻袋垛
			_sack(Vector3(-4.4 + (i % 3) * 0.95, 0.03 + (i / 3) * 0.30, -2.3 + 0.12 * (i / 3)), 0.1 * (i % 3 - 1))
		for x: float in [-2.6, 2.6]:
			rod([Vector3(x, H + 0.5, 0.6), Vector3(x, H - 0.55, 0.6)], 0.012, IRON, 3)
			lathe(Vector3(x, H - 0.72, 0.6), [[0.26, 0.0], [0.12, 0.13], [0.04, 0.18]], Color("#3f6a62"), 10, "enamel")
			ell(Vector3(x, H - 0.72, 0.6), Vector3.ONE * 0.07, pick({"old": Color("#ffe9b8"), "now": Color("#f4f8ff")}), 7, 5, "glow")
			_add_lamp(Vector3(x, H - 0.9, 0.9), pick({"old": Color(1.0, 0.82, 0.56), "now": Color(0.93, 0.95, 0.98)}), 8.0, 1.5, 0.35)
		solid(-hx, hx, -hz, hz, 1.2))
	at(pt([-94.9, 26.7]), 0.7, func() -> void:      # 磅秤
		bx("iron", -0.42, 0.42, 0.04, 0.14, -0.30, 0.34, Color("#5f7a72"))
		bx("c", -0.07, 0.07, 0.14, 1.12, -0.38, -0.28, Color("#3f6a62"))
		bx("c", -0.40, 0.40, 1.12, 1.20, -0.37, -0.29, Color("#3f6a62"))
		bx("shiny", -0.36, 0.36, 1.21, 1.25, -0.35, -0.32, BRASS)
		cyl("c", Vector3(0.28, 0.92, -0.33), 0.06, 0.06, 0.07, 9, IRON)
		_sack(Vector3(0, 0.14, 0.05), 0.2)
		solid(-0.45, 0.45, -0.4, 0.36, 1.1))
	at(pt([-93.4, 22.0]), 0.0, func() -> void:      # 板车，卸了一半
		handcart("cabbage")
		solid(-1.2, 1.0, -0.6, 0.6, 1.0))
	for q: Array in [[-91.9, 23.6, 0.1], [-96.3, 20.8, 0.0]]:
		at(pt([q[0], q[1]]), q[2], func() -> void:
			for k in 3:
				hamper(Vector3(0, k * 0.17, 0), 0.34, 0.36)
			solid(-0.36, 0.36, -0.36, 0.36, 0.8))


## 一座山：底下一个实心的包，面上铺一层疙瘩。rx、rz 半宽，h 多高
func mound(p: Vector3, rx: float, rz: float, h: float, kind: String, n: int, k := 1.0) -> void:
	var spec: Array = CROP[kind]
	var cols: Array = (spec[1] as Array).map(func(c: String) -> Color: return Color(c))
	var hat := func(a: float, t: float) -> Vector3: return p + Vector3(cos(a) * rx * t, h * (1.0 - pow(t, 1.7)), sin(a) * rz * t)
	for j in 4:
		for i in 14:
			var a := TAU * i / 14.0
			var e := TAU * (i + 1) / 14.0
			var q := [hat.call(a, j / 4.0), hat.call(e, j / 4.0), hat.call(e, (j + 1) / 4.0), hat.call(a, (j + 1) / 4.0)]
			var nn := Vector3(cos((a + e) * 0.5), 0.9, sin((a + e) * 0.5)).normalized()
			quad("c", q[0], q[1], q[2], q[3], nn, (cols[(i + j) % cols.size()] as Color).darkened(0.20))
	small(func() -> void:
		for i in n:
			var t := sqrt((i + 0.4) / n) * 0.98
			_nub(hat.call(i * 2.39996, t) + Vector3(0, 0.02, 0), (spec[0] as Vector3) * k, cols[i % cols.size()], i * 1.7))


## 一只板条箱，最上头那只敞着看得见货
func _box_of(p: Vector3, col: Color, open_: bool, seed_: int) -> void:
	at(p, 0.04 * (seed_ % 3 - 1), func() -> void:
		b(-0.40, 0.40, 0.0, 0.33, -0.28, 0.28, col.darkened(0.35))
		for z: float in [-0.285, 0.285]:
			for y: float in [0.02, 0.135, 0.25]:
				bx("c", -0.42, 0.42, y, y + 0.085, z - 0.015, z + 0.015, col)
		for x: float in [-0.405, 0.405]:
			for y: float in [0.02, 0.135, 0.25]:
				bx("c", x - 0.015, x + 0.015, y, y + 0.085, -0.29, 0.29, col)
		Sheet.part(self, "label", 10 + seed_ % 3, 16, Vector3(-0.10, 0.17, 0.302), 0.20, 0.25)
		if open_:
			var kind: String = ["tomato", "orange", "apple", "eggplant"][seed_ % 4]
			small(func() -> void:
				for i in 15:
					_nub(Vector3(-0.30 + (i % 5) * 0.15, 0.35, -0.18 + (i / 5) * 0.18), (CROP[kind][0] as Vector3) * 1.25, Color(CROP[kind][1][i % (CROP[kind][1] as Array).size()]), i * 0.9)))


func _sack(p: Vector3, yaw: float) -> void:
	at(p, yaw, func() -> void:
		ell(Vector3(0, 0.16, 0), Vector3(0.46, 0.17, 0.29), Color("#c3a878"), 10, 6)
		ell(Vector3(0.45, 0.17, 0), Vector3(0.08, 0.06, 0.08), Color("#a88c5c"), 6, 4))


## 两个轮子的板车，车把朝 -X
func handcart(load_ := "") -> void:
	bx("wood_light", -0.80, 0.95, 0.56, 0.62, -0.48, 0.48)
	for z: float in [-0.46, 0.46]:
		rod([Vector3(-1.75, 0.70, z * 0.9), Vector3(-0.8, 0.59, z), Vector3(0.98, 0.59, z)], 0.032, OLDWOOD, 5)
		bx("c", -0.78, 0.93, 0.62, 0.80, z - 0.02, z + 0.02, Color("#9a7048"))
		for k in 14:
			var a := TAU * k / 14.0
			var e := TAU * (k + 1) / 14.0
			var c := Vector3(0.15, 0.36, z * 1.24)
			quad("c", c + Vector3(cos(a), sin(a), 0) * 0.36, c + Vector3(cos(e), sin(e), 0) * 0.36, c + Vector3(cos(e), sin(e), 0) * 0.29, c + Vector3(cos(a), sin(a), 0) * 0.29, Vector3(0, 0, signf(z)), Color("#2a282c"))
			quad("c", c + Vector3(cos(a), sin(a), 0) * 0.36, c + Vector3(cos(e), sin(e), 0) * 0.36, c + Vector3(cos(e) * 0.36, sin(e) * 0.36, -signf(z) * 0.06), c + Vector3(cos(a) * 0.36, sin(a) * 0.36, -signf(z) * 0.06), Vector3(cos(a), sin(a), 0), Color("#2a282c"))
		for k in 4:
			var d := Vector3(cos(PI * k / 4.0), sin(PI * k / 4.0), 0) * 0.30
			rod([Vector3(0.15, 0.36, z * 1.24) - d, Vector3(0.15, 0.36, z * 1.24) + d], 0.009, Color("#8f9698"), 3)
	rod([Vector3(0.15, 0.36, -0.6), Vector3(0.15, 0.36, 0.6)], 0.025, IRON, 5)
	rod([Vector3(-1.1, 0.66, 0.3), Vector3(-1.1, 0.0, 0.3)], 0.022, OLDWOOD, 4)
	if load_ != "":
		mound(Vector3(0.15, 0.62, 0), 0.72, 0.42, 0.52, load_, 46)


# ---------------------------------------------------------------- 北河沿

## 柳树一溜站在水边，树和树之间拉根绳挂鸟笼子；靠墙是剃头的、歇脚的石凳
func _river_walk() -> void:
	var edge := func(x: float) -> float: return lerpf(9.10, 9.61, clampf((-45.9 - x) / 21.4, 0.0, 1.0)) if x < -45.9 else 9.0
	for q: Array in [[-41.6, 1.10, 0.7], [-50.2, 1.18, 1.0], [-57.0, 1.10, 0.8], [-64.3, 1.16, 0.9]]:
		willow(pt([q[0], float(edge.call(q[0])) + 0.62]), q[1], Vector3(0.1, 0, q[2]), 2.5)
		at(pt([q[0], float(edge.call(q[0])) + 0.62]), 0.0, func() -> void: solid(-0.24, 0.24, -0.24, 0.24, 2.4))
	for x: float in [-46.0, -53.6, -60.6, -71.6]:
		_bank_lamp(pt([x, float(edge.call(x)) + (0.45 if x > -70.0 else 1.45)]), 0.0)
	_bird_row(-50.2, -57.0, 10.15)
	# 剃头挑子：墙上挂镜子，一头热
	at(pt([-61.6, 13.72]), 0.02, func() -> void:
		b(-0.32, 0.32, 1.35, 2.05, 0.02, 0.06, OLDWOOD)
		bx("glass", -0.27, 0.27, 1.40, 2.0, 0.06, 0.066, Color(0.8, 0.9, 0.7))
		cloth(Vector3(0.62, 1.95, 0.06), 0.34, 0.62, Color("#eef1ec"), 1, "towel")
		rod([Vector3(0.44, 1.96, 0.05), Vector3(0.80, 1.96, 0.05)], 0.010, IRON, 3)
		at(Vector3(-0.95, 0, 0.42), 0.0, func() -> void:
			cyl("c", Vector3.ZERO, 0.20, 0.20, 0.52, 10, Color("#8a3029"))
			_basin(Vector3(0, 0.52, 0), 0.24, BRASS)
			rod([Vector3(0.2, 0, -0.1), Vector3(0.2, 1.3, -0.1)], 0.018, OLDWOOD, 4))
		at(Vector3(0.05, 0, 0.95), 0.0, func() -> void:
			b(-0.22, 0.22, 0.0, 0.46, -0.22, 0.22, Color("#8a3029"))
			bx("c", -0.24, 0.24, 0.46, 0.52, -0.24, 0.24, Color("#5f2a26"))
			for y: float in [0.08, 0.26]:
				bx("c", -0.18, 0.18, y, y + 0.13, 0.22, 0.235, Color("#a04038")))
		board("剃头 刮脸", 1.55, 1.55, 1.05, 0.36, 0.03, Color("#efe0b8"), Color("#a8342c"), 0.0050)
		solid(-1.2, 0.4, 0.1, 1.25, 0.9))
	for q: Array in [[-54.6, 13.35], [-67.6, 13.42]]:      # 靠墙的石条凳
		at(pt([q[0], q[1]]), 0.0, func() -> void:
			bx("stone", -0.85, 0.85, 0.34, 0.44, -0.20, 0.20)
			for x: float in [-0.6, 0.6]:
				bx("stone", x - 0.12, x + 0.12, 0.0, 0.34, -0.16, 0.16)
			solid(-0.88, 0.88, -0.22, 0.22, 0.5))
	for q: Array in [[-48.1, -0.2], [-47.6, 0.1]]:      # 钓竿架在栏杆上
		at(pt([q[0], 9.0]), q[1], func() -> void:
			rod([Vector3(0, 0.55, -0.9), Vector3(0, 1.06, 0.0), Vector3(0, 1.75, 1.9), Vector3(0, 1.9, 2.8)], 0.012, Color("#a8803a"), 4)
			rod([Vector3(0, 1.9, 2.8), Vector3(0, -1.5, 3.0)], 0.003, Color("#dfe6e6"), 3)
			ell(Vector3(0, -1.48, 3.0), Vector3(0.03, 0.07, 0.03), Color("#d9473c"), 6, 4, "enamel"))
	at(pt([-47.0, 9.95]), 0.0, func() -> void:
		prop("stool", Vector3.ZERO, 0.1)
		bucket(Vector3(-0.5, 0, 0.3), Color("#4c7391"), true)
		solid(-0.7, 0.25, -0.2, 0.5, 0.5))
	_boat(Vector3(-52.5, -1.5, -5.4), 0.05, 4.4, Color("#7a5a3e"), false)
	_boat(Vector3(-66.0, -1.5, -5.0), -0.08, 5.6, Color("#4f6f6a"), true)


## 两棵柳树当中一根绳，挂一溜鸟笼子，有的蒙着蓝布
func _bird_row(x0: float, x1: float, y: float) -> void:
	at(Vector3.ZERO, 0.0, func() -> void:
		var a := pt([x0, y], 2.55)
		var c := pt([x1, y], 2.55)
		_wire(a, c, 0.16)
		for i in 5:
			var t := (i + 1.0) / 6.0
			var p := a.lerp(c, t) - Vector3(0, 0.16 * 4.0 * t * (1.0 - t), 0)
			cage(p, i))


func cage(top: Vector3, i: int) -> void:
	var o := top - Vector3(0, 0.56, 0)
	rod([top, top - Vector3(0, 0.14, 0)], 0.010, IRON, 3)
	cyl("c", o, 0.165, 0.165, 0.035, 11, Color("#8a5a34"))
	if i % 5 == 1 or i % 5 == 4:      # 蒙着布罩
		lathe(o, [[0.18, 0.02], [0.185, 0.26], [0.13, 0.39], [0.03, 0.45]], [Color("#3f5f86"), Color("#5f7a5a")][i % 2], 11)
		cyl("c", o + Vector3(0, 0.03, 0), 0.186, 0.186, 0.03, 11, Color("#e8e0cc"))
		return
	small(func() -> void:
		for k in 11:
			var a := TAU * k / 11.0
			var d := Vector3(cos(a), 0, sin(a))
			rod([o + d * 0.155 + Vector3(0, 0.03, 0), o + d * 0.155 + Vector3(0, 0.27, 0), o + d * 0.10 + Vector3(0, 0.38, 0), o + Vector3(0, 0.43, 0)], 0.0045, Color("#b98a4c"), 3)
		cyl("c", o + Vector3(0, 0.26, 0), 0.162, 0.162, 0.012, 11, Color("#8a5a34"))
		rod([o + Vector3(-0.12, 0.13, 0), o + Vector3(0.12, 0.13, 0)], 0.007, OLDWOOD, 3)
		var c: Color = [Color("#e0b23e"), Color.WHITE, Color("#7a5a44"), Color("#4f8a5a")][i % 4]
		ell(o + Vector3(0, 0.185, 0), Vector3(0.062, 0.042, 0.036), c, 7, 5)
		ell(o + Vector3(0.055, 0.225, 0), Vector3.ONE * 0.030, c, 6, 4))


## 早市口的豆浆摊：炸果子的锅、豆浆桶、两张矮桌
func _soy_stall() -> void:
	by([-66.97, 14.29], [-75.08, 16.92], 4.1, [-72.0, 12.0], func() -> void:
		_umbrella(Vector3(-0.6, 0, 0.75), 2.95, 1.45, [Color("#e8a23e"), Color("#f3ead6")])
		bx("wood", -1.5, 0.3, 0.68, 0.74, 0.22, 0.86)
		drape(-1.48, 0.28, 0.06, 0.70, 0.87, Color("#4a7aa6"), 7, 1.0, 0.0, 0.02)
		for x: float in [-1.42, 0.22]:
			b(x - 0.03, x + 0.03, 0.0, 0.68, 0.28, 0.34, OLDWOOD)
		cyl("c", Vector3(-1.1, 0.74, 0.52), 0.24, 0.26, 0.42, 13, Color("#c9a45e"))      # 木桶豆浆
		for y: float in [0.80, 1.06]:
			cyl("c", Vector3(-1.1, y, 0.52), 0.266, 0.266, 0.03, 13, Color("#7a5a34"))
		vapor(Vector3(-1.1, 1.2, 0.52), 0.8, 1.1, Color(0.97, 0.95, 0.92), 0.7)
		small(func() -> void:
			for i in 9:      # 炸好的果子堆在笸箩里
				r(Vector3(-0.25 + 0.03 * (i % 3), 0.80 + 0.035 * (i / 3), 0.52 + 0.06 * (i % 3) - 0.06), Vector3(0.44, 0.045, 0.06), 0.15 * (i % 3 - 1), 0.0, 0.0, [Color("#dd9a3c"), Color("#c9802e")][i % 2])
			for j in 5:
				cyl("enamel", Vector3(-0.68, 0.74 + j * 0.05, 0.40), 0.05, 0.095, 0.07, 9, Color("#e9ebe6")))
		at(Vector3(0.95, 0, 0.55), 0.0, func() -> void:
			cyl("c", Vector3.ZERO, 0.28, 0.30, 0.62, 12, Color("#6d6660"))
			bx("ember", -0.08, 0.08, 0.12, 0.20, 0.285, 0.30, Color("#e8662e"))
			lathe(Vector3(0, 0.62, 0), [[0.22, 0.0], [0.40, 0.14], [0.43, 0.15], [0.36, 0.10]], Color("#34343a"), 14)
			cyl("flat", Vector3(0, 0.73, 0), 0.35, 0.35, 0.004, 14, Color("#c98a2e"))
			solid(-0.42, 0.42, -0.4, 0.4, 0.9))
		board("豆浆　果子", 0.0, 1.9, 1.5, 0.40, 0.03, Color("#efe0b8"), Color("#b3483c"), 0.0064)
		solid(-1.55, 0.35, 0.15, 0.92, 1.0)
		_table(Vector3(2.35, 0, 0.72), 0.3))


# ---------------------------------------------------------------- 后胡同、收废品的

## 一件晾着的戏服：大襟、宽袖子，袖口接一截白水袖
func _robe(x: float, y: float, col: Color, rim: Color) -> void:
	cloth(Vector3(x, y, 0.0), 0.62, 1.28, col, 3)
	cloth(Vector3(x, y, 0.012), 0.13, 1.20, rim)
	for s: float in [-1.0, 1.0]:
		cloth(Vector3(x + s * 0.52, y - 0.02, 0.0), 0.44, 0.50, col, 3)
		cloth(Vector3(x + s * 0.80, y - 0.03, 0.0), 0.15, 0.86, Color("#f6f2e8"))
	for s: float in [1.0, -1.0]:      # 下摆一圈海水江崖、胸口一团牡丹，两面都绣
		at(Vector3(x, y, 0), 0.0 if s > 0.0 else PI, func() -> void:
			Sheet.strip(self, "cloudband", Vector3(-0.30, -1.14, 0.075), Vector3(0.30, -1.14, 0.075), 0.11)
			Sheet.card(self, "bloom_peony", Vector3(0, -0.34, 0.075), 0.30, 0.30)
			for e: float in [-1.0, 1.0]:
				Sheet.card(self, "bloom_plum", Vector3(e * 0.17, -0.74, 0.075), 0.15, 0.15))


## 戏台后身这一段是后台：戏箱、大鼓、靠旗搁在墙根，戏服横着晾过胡同，对面墙上贴着今晚的戏报
func _backstage() -> void:
	for q: Array in [[57.0, 3.52, Color("#c2303a"), Color("#f0c860"), Color("#2f7d6b"), Color("#f6ecd6")], [54.9, 3.60, Color("#e0a93a"), Color("#a8322c"), Color("#3f6f9a"), Color("#f0d690")]]:
		var a := pt([-88.1, q[0]], q[1])
		var c := pt([-84.55, float(q[0]) - 0.1], q[1])
		for p: Vector3 in [a, c]:
			rod([Vector3(p.x, 2.2, p.z), p + Vector3(0, 0.12, 0)], 0.03, Color("#b89a5c"), 6)
		_wire(a, c, 0.06)
		at(a, 0.0, func() -> void:
			_robe(1.0, -0.06, q[2], q[3])
			_robe(2.62, -0.05, q[4], q[5]))
	by([-88.15, 57.25], [-88.15, 54.5], 1.35, [-86.5, 56.0], func() -> void:
		for q: Array in [[-0.85, 0.0, 1.0, "戏"], [-0.80, 0.56, 0.86, "箱"]]:      # 摞着的两口戏箱
			var w := float(q[2]) * 0.5
			bx("enamel", q[0] - w, q[0] + w, float(q[1]) + 0.03, float(q[1]) + 0.55, 0.06, 0.62, Color("#a3282c"))
			bx("c", q[0] - w - 0.02, q[0] + w + 0.02, float(q[1]) + 0.40, float(q[1]) + 0.43, 0.05, 0.635, Color("#5f1f1e"))
			for s: float in [-1.0, 1.0]:
				for y: float in [0.03, 0.47]:
					bx("c", q[0] + s * (w - 0.05) - 0.055, q[0] + s * (w - 0.05) + 0.055, float(q[1]) + y, float(q[1]) + y + 0.08, 0.6, 0.63, BRASS)
			bx("c", q[0] - 0.06, q[0] + 0.06, float(q[1]) + 0.34, float(q[1]) + 0.48, 0.62, 0.645, BRASS)
			words(q[3], Vector3(float(q[0]) - w * 0.5, float(q[1]) + 0.24, 0.63), 0.0034, Color("#f0c860"), 30.0)
			Sheet.card(self, "rosette", Vector3(float(q[0]) + w * 0.5, float(q[1]) + 0.24, 0.626), 0.20, 0.25, 0.0, Color("#f0c860"))
		at(Vector3(0.45, 0.72, 0.34), 0.25, func() -> void:      # 立在架子上的大鼓
			prism(arc(0, 0, 0.44, 0.44, 18, 0.0, TAU * 17.0 / 18.0), -0.20, 0.20, Color("#b8302a"))
			prism(arc(0, 0, 0.40, 0.40, 18, 0.0, TAU * 17.0 / 18.0), 0.20, 0.215, Color("#f0e2c0"), Transform3D.IDENTITY, "flat")
			Sheet.card(self, "bloom_peony", Vector3(0, 0, 0.222), 0.34, 0.34)
			for k in 18:      # 鼓边一圈铜钉
				for s: float in [-1.0, 1.0]:
					ell(Vector3(cos(TAU * k / 18.0) * 0.44, sin(TAU * k / 18.0) * 0.44, s * 0.15), Vector3.ONE * 0.018, BRASS, 4, 3)
			for s: float in [-1.0, 1.0]:
				rod([Vector3(s * 0.40, -0.70, -0.22), Vector3(s * 0.28, -0.30, 0.0), Vector3(s * 0.40, -0.70, 0.22)], 0.028, OLDWOOD, 5))
		for k in 4:      # 靠旗
			var lean := (k - 1.5) * 0.16
			var col: Color = [Color("#2f7d6b"), Color("#d8a23a"), Color("#c2303a"), Color("#3f6f9a")][k]
			var foot := Vector3(1.22, 0.10, 0.20)
			var tip := foot + Vector3(lean * 2.0, 2.0, 0.0)
			rod([foot, tip], 0.014, Color("#d9c08a"), 4)
			tri("c", tip - Vector3(0, 0.05, -0.01 * k), tip.lerp(foot, 0.42) + Vector3(0, 0, 0.01 * k), tip.lerp(foot, 0.10) + Vector3(0.52, -0.42, 0.06), Vector3.BACK, col)
		cyl("c", Vector3(1.22, 0, 0.20), 0.15, 0.17, 0.42, 10, Color("#8a5f3e"))
		solid(-1.4, 1.45, 0.0, 0.66, 1.2))
	at(pt([-84.6, 57.1]), -PI * 0.5, func() -> void:      # 戏报
		bx("wood", -0.72, 0.72, 0.95, 2.45, 0.0, 0.05, OLDWOOD)
		bx("flat", -0.65, 0.65, 1.02, 2.38, 0.05, 0.055, Color("#c93a34"))
		words("今晚七点", Vector3(0, 2.18, 0.06), 0.0040, Color("#f6e2a8"), 40.0)
		words("清唱\n大家来", Vector3(0, 1.66, 0.06), 0.0076, Color("#2b2a33"), 40.0)
		words("自带板凳", Vector3(0, 1.16, 0.06), 0.0036, Color("#f6e2a8"), 40.0)
		_lamp_shade(Vector3(0, 2.72, 0.0), 0.0))
	# 斜着那一段：两堵光墙当中搭一架葡萄，墙上开两扇小院门
	stand(-83.95, 41.5, 5.1, -7.0, func() -> void: trellis(-1.12, 1.12, -1.9, 1.9, 2.85))
	by([-87.26, 43.58], [-82.99, 37.71], 1.25, [-84.0, 41.6], func() -> void:
		_yard_door("6", Color("#2f6f62")))
	by([-84.77, 45.08], [-80.05, 38.61], 6.9, [-84.0, 41.6], func() -> void:
		_yard_door("9", Color("#8f3645"))
		_pots(1.35, 0.8))


## 北河沿墙上的大墙画：萝卜、鲤鱼、白菜排着队往早市去
func _market_mural() -> void:
	by([-45.73, 13.68], [-67.14, 14.31], 12.3, [-50.0, 11.0], func() -> void:
		_ivy_wall(0.0, 2.1, 1.5, 0.75, 120)
		_bills(2.4, 1.5, 0.02, 3, 0)
		_pots(-0.6, 1.2))
	by([-45.73, 13.68], [-67.14, 14.31], 19.0, [-50.0, 11.0], func() -> void: _say(0.0, "门前三包"))
	by([-45.73, 13.68], [-67.14, 14.31], 7.2, [-50.0, 11.0], func() -> void:
		bx("lime", -2.75, 2.75, 0.50, 2.42, -0.02, 0.035, Color("#f4e6bd"))
		bx("flat", -2.75, 2.75, 0.50, 0.74, 0.035, 0.040, Color("#2E8B7A"))
		var blob := func(x: float, y: float, rx: float, ry: float, col: Color, z := 0.046) -> void:
			prism(arc(x, y, rx + 0.022, ry + 0.022, 18, 0.0, TAU * 17.0 / 18.0), 0.036, z - 0.003, Color("#4A3546"), Transform3D.IDENTITY, "flat")
			prism(arc(x, y, rx, ry, 18, 0.0, TAU * 17.0 / 18.0), 0.036, z, col, Transform3D.IDENTITY, "flat")
		prism(arc(1.95, 1.72, 0.50, 0.50, 20, 0.0, TAU * 19.0 / 20.0), 0.036, 0.040, Color("#D9485F"), Transform3D.IDENTITY, "flat")
		words("赶早市", Vector3(1.55, 1.46, 0.060), 0.0125, Color("#4A3546"), 60.0)
		# 箭头朝西
		prism([Vector2(0.35, 1.00), Vector2(0.62, 1.20), Vector2(0.62, 1.07), Vector2(2.3, 1.07), Vector2(2.3, 0.93), Vector2(0.62, 0.93), Vector2(0.62, 0.80)], 0.036, 0.042, Color("#D9485F"), Transform3D.IDENTITY, "flat")
		# 沙窝萝卜
		for k in 3:
			var a := -0.5 + 0.5 * k
			prism([Vector2(-0.22, 1.66), Vector2(-0.22 + sin(a) * 0.75 - 0.10, 1.66 + cos(a) * 0.62), Vector2(-0.22 + sin(a) * 0.75 + 0.12, 1.66 + cos(a) * 0.55)], 0.036, 0.042, Color("#2E8B7A"), Transform3D.IDENTITY, "flat")
		blob.call(-0.22, 1.28, 0.26, 0.44, Color("#8db85a"))
		blob.call(-0.22, 0.98, 0.13, 0.15, Color("#f6f2e0"), 0.048)
		# 鲤鱼
		prism([Vector2(-0.98, 1.36), Vector2(-0.62, 1.62), Vector2(-0.70, 1.36), Vector2(-0.62, 1.10)], 0.036, 0.042, Color("#c23b30"), Transform3D.IDENTITY, "flat")
		blob.call(-1.30, 1.36, 0.42, 0.24, Color("#e2603c"))
		blob.call(-1.56, 1.42, 0.045, 0.045, Color("#f6f2e0"), 0.050)
		for k in 4:
			prism(arc(-1.34 + k * 0.13, 1.34, 0.085, 0.11, 8, -1.3, 2.6), 0.046, 0.050, Color("#f2a24a"), Transform3D.IDENTITY, "flat")
		# 白菜
		blob.call(-2.22, 1.48, 0.34, 0.42, Color("#7fb05a"))
		blob.call(-2.22, 1.20, 0.22, 0.34, Color("#f6f4e4"), 0.050)
		for x: float in [-2.30, -2.14]:
			bx("flat", x - 0.012, x + 0.012, 0.95, 1.46, 0.050, 0.052, Color("#b9cf8a"))
		# 三双小脚，跑着
		for x: float in [-2.34, -2.08, -1.42, -1.14, -0.34, -0.10]:
			bx("flat", x - 0.018, x + 0.018, 0.72, 0.92, 0.040, 0.044, Color("#4A3546"))
			bx("flat", x - 0.11, x + 0.02, 0.70, 0.75, 0.040, 0.046, Color("#4A3546")))


func _back_lane_life() -> void:
	_backstage()
	_market_mural()
	by([-88.15, 54.5], [-88.15, 45.5], 2.0, [-86.5, 50.0], func() -> void:
		_coal(0.0, 5)
		_bills(2.9, 1.55, 0.02, 3, 4)
		_pots(1.4, 0.9))
	at(pt([-84.6, 53.0]), -PI * 0.5, func() -> void:      # 平房西墙，门口坐着摘菜的地方
		_lamp_shade(Vector3(1.3, 2.6, 0.0), 0.0)
		stool(Vector3(1.1, 0, 0.45), 0.30, 0.16, Color("#a07a50"))
		hamper(Vector3(0.55, 0, 0.42), 0.22, 0.24, "bean", 9)
		_basin(Vector3(1.6, 0, 0.55), 0.24, Color("#eef1ec"))
		_flower_steps(-1.5, 1.2)
		solid(0.3, 1.85, 0.1, 0.72, 0.4))
	at(Vector3.ZERO, 0.0, func() -> void:
		_wire(pt([-88.05, 52.6], 2.7), pt([-84.7, 52.2], 2.75), 0.06))
	_across([-88.1, 50.2], [-84.65, 49.9], 2.85, [[0.7, 0.62, 0.72, Color("#5a86b8"), 0, "shirt"], [1.5, 0.6, 0.85, Color("#4a5260"), 0, "pants"], [2.45, 0.95, 0.9, Color("#e6c9b0"), 3]])


## 收废品的：墙根一座小山，纸壳子、瓶子、旧铁；一杆秤
func _scrap_stall() -> void:
	by([-89.43, 57.87], [-96.72, 54.01], 5.1, [-94.0, 57.8], func() -> void:
		for i in 7:      # 捆好的纸壳子
			bx("c", -1.75 + 0.03 * (i % 2), -0.95, i * 0.13, i * 0.13 + 0.12, 0.18, 0.80, [Color("#b8935c"), Color("#a9844e"), Color("#c7a56e")][i % 3])
		rod([Vector3(-1.35, 0.0, 0.81), Vector3(-1.35, 0.93, 0.81)], 0.012, Color("#e8e0cc"), 3)
		for i in 5:
			bx("c", -0.85, -0.25, i * 0.11, i * 0.11 + 0.10, 0.20 + 0.02 * (i % 2), 0.68, [Color("#d9d2c0"), Color("#c9c2ae")][i % 2])
		bx("wood", 0.0, 0.85, 0.0, 0.42, 0.18, 0.72)
		small(func() -> void:
			for i in 10:
				cyl("shiny", Vector3(0.10 + (i % 5) * 0.16, 0.10, 0.32 + (i / 5) * 0.24), 0.036, 0.034, 0.34, 6, [Color("#4f8a5a"), Color("#7a5a34"), Color("#9fc3b8")][i % 3]))
		prop("gas_bottle", Vector3(1.25, 0, 0.45), 0.0, 0.9)
		_basin(Vector3(1.75, 0, 0.5), 0.26, Color("#a9b0b2"))
		_kettle(Vector3(1.72, 0.10, 0.5), Color("#8f8a84"), 1.1)
		steelyard(Vector3(-0.5, 0.60, 0.44), 0.2)
		_bills(2.9, 1.5, 0.02, 2, 8)
		_say(-0.2, "收旧书报 废铜烂铁", Color("#3f6f9a"), 3.4)
		solid(-1.8, 2.0, 0.1, 0.85, 1.0))
