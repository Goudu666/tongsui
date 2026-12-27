extends "res://scripts/world3d/shore3d.gd"
## 月牙泉（content/maps/dunes.yaml，宽 34 米）：坐两天火车往西。三面沙山围着一弯水，水边一圈芦苇、一座楼阁。
##   0..8 路口的木牌、一棵老胡杨；8..15 卖杏皮水的凉棚，地上铺着毡子；
##   16..20 望得见整弯水的地方；21..29 三头骆驼，两头卧着；30..34 上沙山的木梯子和滑沙的板子。
## 远处沙脊上走着一队骆驼。夜里没有灯，银河看得见。
## 沙山和泉烘在 art3d/vista/dunes.res（build_vista.gd）；泉边那条线和这里的 LAKE 是一套数。

const LAKE := [[-9, -6.6, 0.05], [-3, -8.6, 0.5], [5, -10.6, 0.9], [13, -11.4, 1.0], [21, -10.6, 0.9], [29, -8.6, 0.5], [35, -6.6, 0.05]]
const HALF := 3.4
const NEAR := -4.8                     ## 跟前的沙地铺到这儿，再往里是烘好的
const SAND := Color("#e2b878")
const TIMBER := Color("#8a6242")
const PILLAR := Color("#a63c2c")
const ROOF := Color("#4e5a5c")
const RUG := [Color("#b03a34"), Color("#2f6f86"), Color("#d9a441"), Color("#7a3d5c")]
## 一季一套：沙子三种颜色；芦苇的根、四种梢；胡杨两种
const SEASONS := {
	"spring": {"sand": ["#e3bd84", "#eccb94", "#d2a56c"], "stem": "#8c9a52", "tips": ["#b8c46a", "#a2b45c", "#c9cc7c", "#d8cfae"], "leaf": ["#5d7d3e", "#a9c05c"]},
	"summer": {"sand": ["#e6b872", "#efc985", "#d49e5a"], "stem": "#4f8248", "tips": ["#86b054", "#6fa04e", "#9fc060", "#cfc49a"], "leaf": ["#3f6f42", "#8fb052"]},
	"autumn": {"sand": ["#e0ac68", "#eabf7c", "#c98e54"], "stem": "#a8863e", "tips": ["#dcb852", "#cfa544", "#e8cc74", "#f4ead2"], "leaf": ["#c98a1c", "#ffd23c"]},
	"winter": {"sand": ["#d8bd94", "#e2cba6", "#c2a47c"], "stem": "#a4905c", "tips": ["#c9b47c", "#b8a26c", "#d8c694", "#ece4d0"], "leaf": ["#8a7a5c", "#b8a47c"]},
}

var _reeds: MultiMeshInstance3D


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 366
	look = p_look
	level = -0.42
	_base_mats()
	extra_mats.merge({
		"sand": [6, "#e6b872", "#000000", Vector2.ONE, 0.96, 0.9, 0.0, 0.10, 0.0],
		"rug": [0, "#ffffff", "#000000", Vector2.ONE, 0.98, 0.6, 0.0, 0.05, 0.0],
	})
	hills("dunes")
	_land.set_shader_parameter("turf", 1.0)
	_land.set_shader_parameter("dune", 1.0)
	hills_in_water(level)
	_begin()
	_ground()
	part("ground")
	var far := Node3D.new()
	far.name = "far"
	add_child(far)
	_begin()
	_pavilion(Vector3(11.0, 0.1, -23.5))
	part_in(far, "pavilion")
	reflect(far)
	var train := Node3D.new()
	train.name = "drift"
	add_child(train)
	_begin()
	_caravan()
	part_in(train, "caravan")
	still_water(-40.0, 70.0, -4.9, -17.5)
	_pond.set_shader_parameter("murk", 0.45)
	_pond.set_shader_parameter("deep", Color("#1c8a92"))
	_begin()
	_signpost()
	_shade()
	_ladder()
	part("things")
	_begin()
	_camel(Vector3(22.4, 0, -2.75), 0.12, Color("#b98a58"), true, true)
	_camel(Vector3(25.6, 0, -3.5), PI - 0.2, Color("#a87a4c"), true, false)
	_camel(Vector3(28.3, 0, -3.1), 0.3, Color("#c29a68"), false, true)
	part("camels")
	_poplar(Vector3(5.6, 0, -3.1), 1.15)
	_poplar(Vector3(-2.5, 0, -2.8), 1.1)
	_reed_belt()
	_lights()
	_dry(Vector3(9.3, 0.0, -3.4), Vector3(14.7, 2.3, -1.2))
	set_look(look)
	set_season(season)


# ---------------------------------------------------------------- 沙地、芦苇

func _ground() -> void:
	bx("sand", -60.0, 100.0, -0.5, 0.0, NEAR, 1.5)
	b(-14.0, 48.0, -0.6, -0.01, 1.44, 1.54, Color("#a87c4c"))


func _reed_belt() -> void:
	var spots: Array = []
	for i in LAKE.size() - 1:
		var a := Vector3(LAKE[i][0], 0, LAKE[i][1])
		var c := Vector3(LAKE[i + 1][0], 0, LAKE[i + 1][1])
		var n := int(a.distance_to(c) * 15.0)
		for k in n:
			var t := _rng.randf()
			var half := HALF * lerpf(LAKE[i][2], LAKE[i + 1][2], t)
			var back := _rng.randf() < 0.62      # 对岸密，跟前留出看水的口子
			var x := lerpf(a.x, c.x, t)
			if not back and (sin(x * 0.55 + 1.0) < 0.15 or absf(x - 17.0) < 3.0):
				continue
			var off := half + 0.45 + absf(_rng.randfn(0.0, 0.55))
			spots.append([Vector3(x + _rng.randf_range(-0.2, 0.2), -0.12, lerpf(a.z, c.z, t) + (-off if back else off)), _rng.randf(), _rng.randf_range(0.75, 1.2)])
	_reeds = spread("reeds", spots, Vector2(0.95, 1.0))
	(_reeds.material_override as ShaderMaterial).set_shader_parameter("kind", 4)
	(_reeds.material_override as ShaderMaterial).set_shader_parameter("tall", 1.55)


# ---------------------------------------------------------------- 对岸：月泉阁

## 一层四面坡的顶：檐角往上翘。c 是檐口当中，w、d 檐口半宽半深，top 收到几成，h 多高
func _eaves(c: Vector3, w: float, d: float, top: float, h: float) -> void:
	var st := _tool("c")
	var seg := 10
	var rows := 4
	for s in 4:
		var turn := Basis(Vector3.UP, PI / 2.0 * s)
		var a := w if s % 2 == 0 else d
		var o := d if s % 2 == 0 else w
		var at := func(i: int, j: int) -> Vector3:
			var u := float(i) / seg * 2.0 - 1.0
			var v := float(j) / rows
			var k := lerpf(1.0, top, pow(v, 0.8))
			return c + turn * Vector3(u * a * k * (1.0 + 0.05 * pow(absf(u), 6.0) * (1.0 - v)), h * pow(v, 1.5) + 0.42 * h * pow(absf(u), 5.0) * pow(1.0 - v, 2.0), o * k)
		for i in seg:
			for j in rows:
				var q := [at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)]
				var n: Vector3 = turn * Vector3(0, 0.80, 0.60)
				var col := ROOF.lightened(0.05 * (i % 2))
				for t: Array in [[0, 1, 2], [0, 2, 3]]:
					_tri(st, q[t[0]], q[t[1]], q[t[2]], n, col)
					_tri(st, q[t[0]], q[t[2]], q[t[1]], -n, col.darkened(0.45))
			var e0: Vector3 = at.call(i, 0)
			var e1: Vector3 = at.call(i + 1, 0)
			rod([e0, e1], 0.06, ROOF.lightened(0.16), 4)
		rod([at.call(0, 0), at.call(0, 2), at.call(0, rows)], 0.07, ROOF.lightened(0.12), 4)


func _pavilion(at: Vector3) -> void:
	b(at.x - 6.2, at.x + 6.2, at.y - 0.6, at.y + 0.9, at.z - 4.2, at.z + 4.2, Color("#b8a284"))
	b(at.x - 6.4, at.x + 6.4, at.y + 0.9, at.y + 1.02, at.z - 4.4, at.z + 4.4, Color("#cdb896"))
	for i in 6:                                   # 台阶
		b(at.x - 1.3, at.x + 1.3, at.y - 0.4, at.y + 0.9 - i * 0.18, at.z + 4.2 + i * 0.28, at.z + 4.5 + i * 0.28, Color("#cdb896"))
	var y := at.y + 1.02
	var w := 4.3
	var d := 2.9
	for f_n in 3:
		var h: float = [2.5, 2.0, 1.8][f_n]
		b(at.x - w + 0.55, at.x + w - 0.55, y, y + h, at.z - d + 0.55, at.z + d - 0.55, Color("#d8c19a"))
		var cols: int = [6, 5, 4][f_n]
		for i in cols:
			var x := lerpf(at.x - w + 0.15, at.x + w - 0.15, float(i) / (cols - 1))
			rod([Vector3(x, y, at.z + d - 0.12), Vector3(x, y + h, at.z + d - 0.12)], 0.11, PILLAR, 7)
			if i < cols - 1:
				var bay := (2.0 * w - 0.3) / (cols - 1)
				bx("glow", x + bay * 0.22, x + bay * 0.78, y + 0.55, y + h - 0.55, at.z + d - 0.56, at.z + d - 0.52, Color("#ffcf86"))
				b(x + bay * 0.49, x + bay * 0.51, y + 0.55, y + h - 0.55, at.z + d - 0.53, at.z + d - 0.49, PILLAR.darkened(0.2))
		b(at.x - w, at.x + w, y + h - 0.26, y + h, at.z - d, at.z + d, Color("#3f7a72"))      # 梁枋：青绿的
		b(at.x - w, at.x + w, y + h - 0.32, y + h - 0.26, at.z - d, at.z + d, Color("#d9a441"))
		if f_n > 0:
			b(at.x - w - 0.1, at.x + w + 0.1, y + 0.42, y + 0.50, at.z + d - 0.05, at.z + d + 0.03, PILLAR)
		y += h
		_eaves(Vector3(at.x, y, at.z), w + 1.25, d + 1.25, 0.62 if f_n < 2 else 0.05, [0.85, 0.85, 1.9][f_n])
		y += [0.62, 0.62, 1.9][f_n]
		w *= 0.80
		d *= 0.80
	lathe(Vector3(at.x, y - 0.15, at.z), [[0.20, 0.0], [0.28, 0.2], [0.10, 0.42], [0.18, 0.6], [0.02, 1.1]], BRASS, 10)
	# 两边的矮廊
	for s: float in [-1.0, 1.0]:
		var c := at.x + s * 10.0
		b(c - 3.0, c + 3.0, at.y - 0.5, at.y + 0.35, at.z - 1.8, at.z + 1.8, Color("#b8a284"))
		b(c - 2.6, c + 2.6, at.y + 0.35, at.y + 2.5, at.z - 1.2, at.z + 1.2, Color("#d8c19a"))
		for i in 5:
			var x := c - 2.6 + i * 1.3
			rod([Vector3(x, at.y + 0.35, at.z + 1.5), Vector3(x, at.y + 2.5, at.z + 1.5)], 0.08, PILLAR, 6)
			if i < 4:
				bx("glow", x + 0.35, x + 0.95, at.y + 0.9, at.y + 1.9, at.z + 1.2, at.z + 1.24, Color("#ffcf86"))
		_eaves(Vector3(c, at.y + 2.5, at.z), 3.7, 2.4, 0.12, 1.4)


# ---------------------------------------------------------------- 骆驼

## 圆环之间再补几圈（Catmull-Rom），身子才圆
func _round(rings: Array, n: int) -> Array:
	var out: Array = []
	for i in rings.size() - 1:
		var g := [rings[maxi(i - 1, 0)], rings[i], rings[i + 1], rings[mini(i + 2, rings.size() - 1)]]
		for j in n:
			var row: Array = []
			for k in 3:
				row.append((g[1][k] as Vector3).cubic_interpolate(g[2][k], g[0][k], g[3][k], float(j) / n))
			out.append(row)
	out.append(rings[-1])
	return out


## 双峰驼。头朝 +X，yaw 再转。down：卧着；tack：驮着鞍子和毯子。seg 几边（远处的少画）
func _camel(at: Vector3, yaw: float, coat: Color, down: bool, tack: bool, s := 1.0, seg := 14) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * s), at)
	var side := Vector3(0, 0, 1)
	var y := 0.52 if down else 1.32
	var wool := coat.darkened(0.22)
	var body: Array = []
	for g: Array in [[-0.88, 0.02, 0.08, 0.07], [-0.80, 0.0, 0.25, 0.20], [-0.50, -0.02, 0.34, 0.29], [0.0, -0.04, 0.36, 0.33], [0.45, -0.02, 0.35, 0.30], [0.74, 0.02, 0.27, 0.20], [0.90, 0.05, 0.12, 0.10]]:
		body.append([Vector3(g[0], y + g[1], 0), Vector3(0, g[2], 0), side * float(g[3])])
	var fine := 3 if seg > 8 else 1
	loft(_round(body, fine), coat, xf, seg)
	for h: Array in [[-0.40, 0.0], [0.36, 0.04]]:       # 两座峰，尖上一撮深毛
		loft(_round([[Vector3(h[0], y + 0.20, 0), Vector3(0.30, 0, 0), side * 0.22], [Vector3(h[0] + h[1], y + 0.45, 0), Vector3(0.19, 0, 0), side * 0.14], [Vector3(h[0] + h[1] - 0.02, y + 0.62, 0), Vector3(0.10, 0, 0), side * 0.08], [Vector3(h[0] + h[1] - 0.05, y + 0.70, 0), Vector3(0.02, 0, 0), side * 0.02]], fine), wool if h[1] > 0.0 else coat.darkened(0.10), xf, seg)
	# 脖子先往下再弯上去，头平着
	var neck: Array = [[0.74, 0.02, 0.24, 0.17], [1.02, -0.10, 0.18, 0.13], [1.26, 0.04, 0.145, 0.11], [1.38, 0.34, 0.12, 0.095], [1.43, 0.66, 0.105, 0.085], [1.46, 0.84, 0.10, 0.085]]
	for pass_n in 2:
		var rings: Array = []
		var list: Array = neck if pass_n == 0 else [[1.36, 0.86, 0.07, 0.06], [1.46, 0.88, 0.115, 0.092], [1.60, 0.86, 0.095, 0.078], [1.74, 0.80, 0.080, 0.070], [1.84, 0.76, 0.068, 0.064], [1.88, 0.745, 0.03, 0.03]]
		for i in list.size():
			var p0: Array = list[maxi(i - 1, 0)]
			var p1: Array = list[mini(i + 1, list.size() - 1)]
			var way := Vector2(float(p1[0]) - float(p0[0]), float(p1[1]) - float(p0[1])).normalized()
			rings.append([Vector3(list[i][0], y + float(list[i][1]), 0), Vector3(-way.y, way.x, 0) * float(list[i][2]), side * float(list[i][3])])
		loft(_round(rings, fine), coat, xf, seg)
	loft([[Vector3(1.02, y - 0.22, 0), Vector3(0.10, 0, 0), side * 0.09], [Vector3(1.24, y - 0.16, 0), Vector3(0.09, 0.05, 0), side * 0.08], [Vector3(1.34, y + 0.02, 0), Vector3(0.05, 0, 0), side * 0.05]], wool, xf, 7)     # 脖子底下的长毛
	ell(xf * Vector3(1.45, y + 0.99, 0), Vector3(0.08, 0.06, 0.07) * s, wool, 7, 5)
	for z: float in [-1.0, 1.0]:
		loft([[Vector3(1.39, y + 0.95, z * 0.07), Vector3(0.025, 0, 0), side * 0.02], [Vector3(1.35, y + 1.05, z * 0.10), Vector3(0.022, 0, 0), side * 0.016], [Vector3(1.34, y + 1.10, z * 0.10), Vector3(0.004, 0, 0), side * 0.004]], coat, xf, 5)
		if seg > 8:
			ell(xf * Vector3(1.56, y + 0.90, z * 0.080), Vector3(0.020, 0.012, 0.010), Color("#1c1416"), 6, 4)
			ell(xf * Vector3(1.86, y + 0.765, z * 0.03), Vector3(0.012, 0.010, 0.012), Color("#3a2620"), 5, 4)
		for fx: Array in [[0.56, 0.05], [-0.64, -0.07]]:
			var x: float = fx[0] + float(fx[1]) * z
			var zz := z * 0.19
			if down:      # 卧着：小腿折在身子底下
				loft([[Vector3(x, y - 0.10, zz), Vector3(0.15, 0, 0), side * 0.09], [Vector3(x + 0.16, 0.12, zz * 1.25), Vector3(0.09, 0.04, 0), side * 0.075], [Vector3(x + 0.26, 0.075, zz * 1.3), Vector3(0.05, 0.05, 0), side * 0.065]], coat.darkened(0.06), xf, 8)
				rod([xf * Vector3(x + 0.24, 0.07, zz * 1.3), xf * Vector3(x - 0.16, 0.07, zz * 1.25)], 0.062 * s, coat.darkened(0.12), 7)
			else:
				loft([[Vector3(x, y - 0.06, zz), Vector3(0.17, 0, 0), side * 0.10], [Vector3(x + 0.01, y - 0.40, zz), Vector3(0.105, 0, 0), side * 0.075], [Vector3(x - 0.01, 0.66, zz), Vector3(0.066, 0, 0), side * 0.056], [Vector3(x, 0.58, zz), Vector3(0.070, 0, 0), side * 0.060], [Vector3(x, 0.16, zz), Vector3(0.042, 0, 0), side * 0.040], [Vector3(x + 0.02, 0.05, zz), Vector3(0.085, 0, 0), side * 0.070], [Vector3(x + 0.02, 0.0, zz), Vector3(0.090, 0, 0), side * 0.075]], coat.darkened(0.06), xf, 8)
	rod([xf * Vector3(-0.90, y + 0.10, 0), xf * Vector3(-1.0, y - 0.18, 0.03), xf * Vector3(-0.97, y - 0.42, 0.02)], 0.026 * s, wool, 5)
	if not tack:
		return
	# 毯子从两峰当中搭下来，一道一道的花边；鞍子上一只铃
	for k in 4:
		var w := 0.27 - k * 0.055
		loft([[Vector3(-0.02 - w, y - 0.04, 0), Vector3(0, 0.375 + k * 0.004, 0), side * (0.345 + k * 0.004)], [Vector3(-0.02 + w, y - 0.04, 0), Vector3(0, 0.378 + k * 0.004, 0), side * (0.345 + k * 0.004)]], RUG[k], xf, 14, "rug")
	loft([[Vector3(-0.16, y + 0.36, 0), Vector3(0, 0.08, 0), side * 0.15], [Vector3(0.12, y + 0.36, 0), Vector3(0, 0.08, 0), side * 0.15]], TIMBER, xf, 9)
	rod([xf * Vector3(1.78, y + 0.80, 0.07), xf * Vector3(1.30, y + 0.30, 0.13), xf * Vector3(0.60, y + 0.30, 0.20)], 0.010, Color("#b03a34"), 4)
	ell(xf * Vector3(1.28, y - 0.16, 0.0), Vector3(0.05, 0.06, 0.05), BRASS, 7, 5)


## 沙脊上走着的一队：人牵着头一头，后头一头跟一头
func _caravan() -> void:
	var a := Vector3(-3.0, 16.6, -96.0)
	var c := Vector3(16.0, 20.6, -104.0)
	for i in 7:
		var t := 0.06 + i * 0.125
		var p := a.lerp(c, t) + Vector3(0, -0.3 * sin(t * PI), 0)
		if i == 6:
			rod([p + Vector3(0.6, 0, 0), p + Vector3(0.65, 2.0, 0)], 0.32, Color("#7a4a3c"), 6)
			ell(p + Vector3(0.66, 2.4, 0), Vector3(0.25, 0.27, 0.25), Color("#e9dcc0"), 7, 5)
		else:
			_camel(p, -0.30, Color("#8a5f3c"), false, i % 2 == 0, 1.8, 7)


# ---------------------------------------------------------------- 这一岸：木牌、凉棚、滑沙的梯子、胡杨

func _signpost() -> void:
	var x := 1.6
	pole(Vector3(x, 0, -2.2), 0.06, 2.3, TIMBER, 0.05, 8)
	for k: Array in [[1.98, 1.0, "月牙泉  往前"], [1.60, -1.0, "河口  2300 公里"]]:
		var y: float = k[0]
		var s: float = k[1]
		prism([Vector2(-s * 0.55, y - 0.13), Vector2(-s * 0.55, y + 0.13), Vector2(s * 0.62, y + 0.13), Vector2(s * 0.80, y), Vector2(s * 0.62, y - 0.13)], -0.02, 0.02, Color("#e9d6b0"), Transform3D(Basis.IDENTITY, Vector3(x, 0, -2.13)))
		_label(k[2], Vector3(x + s * 0.04, y, -2.10), 0.0024, Color("#5a3546"))


## 凉棚：四根木杆撑一块条纹布，底下矮桌、毡子，一溜大玻璃罐的杏皮水
func _shade() -> void:
	for x: float in [9.3, 14.7]:
		pole(Vector3(x, 0, -3.3), 0.055, 2.75, TIMBER, 0.045, 7)
		pole(Vector3(x, 0, -1.35), 0.055, 2.35, TIMBER, 0.045, 7)
	var st := _tool("rug")
	for i in 18:
		var x0 := 9.0 + i * 6.0 / 18.0
		var x1 := x0 + 6.0 / 18.0
		var col := Color("#f1e6cc") if i % 2 else Color("#c8553c")
		var z := func(k: int) -> Vector2: return [Vector2(-3.55, 2.78), Vector2(-2.45, 2.50), Vector2(-1.05, 2.34), Vector2(-1.00, 2.10)][k]
		for k in 3:
			var p: Vector2 = z.call(k)
			var q: Vector2 = z.call(k + 1)
			var v := [Vector3(x0, p.y, p.x), Vector3(x1, p.y, p.x), Vector3(x1, q.y, q.x), Vector3(x0, q.y, q.x)]
			var n := Vector3(0, 0.97, 0.24) if k < 2 else Vector3(0, 0.2, 0.98)
			for t: Array in [[0, 1, 2], [0, 2, 3]]:
				_tri(st, v[t[0]], v[t[1]], v[t[2]], n, col)
				_tri(st, v[t[0]], v[t[2]], v[t[1]], -n, col.darkened(0.25))
	# 毡子：一圈一圈的花边
	for k in 4:
		var m := k * 0.22
		bx("rug", 9.7 + m, 13.3 - m, 0.0, 0.012 + k * 0.004, -3.1 + m * 0.62, -1.55 - m * 0.62, RUG[[0, 2, 1, 0][k]])
	var c := Vector3(11.5, 0, -2.30)
	b(c.x - 0.58, c.x + 0.58, 0.54, 0.60, c.z - 0.34, c.z + 0.34, TIMBER)
	for sx: float in [-0.48, 0.48]:
		for sz: float in [-0.25, 0.25]:
			b(c.x + sx - 0.035, c.x + sx + 0.035, 0.0, 0.54, c.z + sz - 0.035, c.z + sz + 0.035, TIMBER.darkened(0.2))
	for s: float in [-1.0, 1.0]:
		lathe(c + Vector3(s * 0.30, 0.60, 0.05), [[0.035, 0.0], [0.045, 0.12], [0.040, 0.12], [0.0, 0.10]], Color("#e8963a"), 10)
		stool(c + Vector3(s * 0.84, 0, 0.0), 0.40, 0.17, TIMBER)
	bowl(c + Vector3(0.02, 0.60, -0.16), 0.13, 0.06, Color("#5f8fb8"), Color("#d98a3c"))
	# 卖水的台子
	b(13.55, 14.55, 0.0, 0.78, -2.6, -2.0, Color("#c9a878"))
	b(13.48, 14.62, 0.78, 0.84, -2.66, -1.92, TIMBER)
	for i in 3:
		lathe(Vector3(13.74 + i * 0.30, 0.84, -2.28), [[0.11, 0.0], [0.125, 0.05], [0.125, 0.24], [0.07, 0.30], [0.075, 0.34], [0.0, 0.34]], [Color("#e08a34"), Color("#d9742c"), Color("#e8a044")][i], 12)
	bx("c", 13.55, 14.55, 1.66, 1.98, -1.32, -1.27, Color("#efe2c4"))
	_label("杏皮水 冰的", Vector3(14.05, 1.82, -1.26), 0.0030, Color("#a63c2c"))
	for s: float in [13.62, 14.48]:
		rod([Vector3(s, 1.98, -1.30), Vector3(s, 2.32, -1.34)], 0.010, TIMBER, 4)
	prop("lantern_wood", Vector3(9.5, 0.0, -1.62), 0.3)
	prop("basket_flat", Vector3(14.95, 0, -2.4), 0.2, 1.3)


## 上沙山的木梯子：一格一格铺在坡上；坡脚插着几块滑沙的板子
func _ladder() -> void:
	# 跟前先堆起一座小沙包，梯子搭在上头
	var prof := func(x: float, z: float) -> float:
		var u := clampf((x - 29.6) / 9.0, 0.0, 1.0)
		return 3.4 * u * u * (3.0 - 2.0 * u) * (1.0 - smoothstep(-4.4, -1.75, z))
	var st := _tool("sand")
	var nx := 26
	var nz := 9
	for i in nx:
		for j in nz:
			var p := func(a: int, k: int) -> Vector3:
				var x := 29.6 + 16.0 * a / nx
				var z := lerpf(-1.70, -9.5, float(k) / nz)
				return Vector3(x, prof.call(x, z) - 0.004, z)
			var q := [p.call(i, j), p.call(i + 1, j), p.call(i + 1, j + 1), p.call(i, j + 1)]
			var n: Vector3 = ((q[1] as Vector3) - q[0]).cross((q[3] as Vector3) - q[0]).normalized()
			if n.y < 0.0:
				n = -n
			_tri(st, q[0], q[2], q[1], n, Color.WHITE)
			_tri(st, q[0], q[3], q[2], n, Color.WHITE)
	var rail: Array = [[], []]
	for i in 26:
		var x := 30.0 + i * 0.32
		for s in 2:
			var z: float = [-3.0, -3.9][s]
			(rail[s] as Array).append(Vector3(x, float(prof.call(x, z)) + 0.05, z))
		rod([Vector3(x, float(prof.call(x, -3.0)) + 0.07, -2.92), Vector3(x, float(prof.call(x, -3.9)) + 0.07, -3.98)], 0.035, TIMBER.lightened(0.12), 5)
	for s in 2:
		rod(rail[s], 0.045, TIMBER, 5)
	for i in 4:
		var x := 30.2 + i * 0.36
		r(Vector3(x, 0.62, -2.15 - i * 0.05), Vector3(0.30, 1.25, 0.035), 0.0, -0.22, 0.05 * (i - 1.5), [Color("#d8503c"), Color("#2f7f96"), Color("#e8b23c"), Color("#5d8f5a")][i])
		r(Vector3(x, 0.95, -2.12 - i * 0.05), Vector3(0.20, 0.06, 0.05), 0.0, -0.22, 0.05 * (i - 1.5), Color("#f1e6cc"))


## 一棵老胡杨：树干拧着、裂着，冠是一团一团的，秋天金黄
func _poplar(at: Vector3, s: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_begin()
	var bark := Color("#7a6250")
	var trunk := [at, at + Vector3(0.16, 0.7, 0.02) * s, at + Vector3(-0.10, 1.5, -0.05) * s, at + Vector3(0.14, 2.3, -0.10) * s]
	Kit.tube_into(_tool("c"), PackedVector3Array(trunk), 0.30 * s, 10, 0.17 * s, bark)
	for k in 7:
		var a := TAU * k / 7.0 + 0.3
		var from: Vector3 = trunk[2 if k % 2 else 3]
		var tip := from + Vector3(cos(a) * 1.7, 0.7 + 0.5 * sin(k * 2.1), sin(a) * 1.0 - 0.3) * s
		Kit.tube_into(_tool("c"), PackedVector3Array([from, from.lerp(tip, 0.5) + Vector3(0, 0.25, 0) * s, tip]), 0.10 * s, 6, 0.03, bark)
		if tip.y < 2.7:
			tip.y = 2.7
		_crown(st, tip + Vector3(0, 0.35, 0) * s, Vector3(0.95, 0.66, 0.80) * s, 34, 0.55 * s)
	_crown(st, at + Vector3(0.1, 3.9, -0.3) * s, Vector3(1.3, 0.85, 1.0) * s, 44, 0.58 * s)
	part("poplar")
	var mat := ShaderMaterial.new()
	mat.shader = FOLIAGE
	var mi := MeshInstance3D.new()
	mi.name = "poplar_leaves"
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)
	_foliage.append([mi, mat, "poplar"])


func _lights() -> void:
	for k: Array in [[5.4, 2.5, 1.1], [18.0, 2.5, 1.05], [24.4, 2.5, 1.0], [30.6, 2.5, 1.0]]:
		_flood(Vector3(k[0], k[1], 0.45), Color(1.0, 0.82, 0.66), 6.6, k[2] * 0.9)
	_add_lamp(Vector3(12.0, 2.0, -1.7), Color(1.0, 0.72, 0.42), 6.0, 1.7)


func set_season(season: String) -> void:
	super.set_season(season)
	var s: Dictionary = SEASONS[season]
	for i in 3:
		_land.set_shader_parameter(["leaf_a", "leaf_b", "leaf_c"][i], Color(str(s.sand[i])))
	_land.set_shader_parameter("bloom_k", 0.0)
	(_mat("sand") as ShaderMaterial).set_shader_parameter("col_a", Color(str(s.sand[0])))
	_copy_to_wet()
	var g: ShaderMaterial = _reeds.material_override
	g.set_shader_parameter("stem", Color(str(s.stem)))
	for i in 4:
		g.set_shader_parameter("c%d" % i, Color(str(s.tips[i])))
