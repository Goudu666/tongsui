extends "res://scripts/world3d/shore3d.gd"
## 漓江（content/maps/lijiang.yaml，宽 34 米）：坐一天一夜火车往南。山一座一座从平地上拔起来，江照着它们，拐到山后头去。
##   0..8 凤尾竹底下一条石凳；11..16 竹码头，泊着两条竹筏，鱼鹰站在竿子上；
##   20..28 棚子底下卖米粉的，一张矮桌；29..34 滩上一头水牛，一丛竹子。
## 白天江上漂着几条打鱼的筏子；天黑了筏头点一盏灯，就是渔火。
## 山和竹林烘在 art3d/vista/lijiang.res（build_vista.gd 的 towers）；山和筏子在水里各有一份倒影。

const EDGE := -3.2                     ## 草地到这儿，再往外是卵石滩
const BAMBOO := Color("#8ea04e")
const CANE := Color("#c2a862")         ## 晒干了的竹子
const CANE_D := Color("#8f7842")
const THATCH := Color("#a98d55")
const HILL := {
	"spring": ["#4f8f5c", "#86b45e", "#34705a", "#f2c3d0", 0.14],
	"summer": ["#2d7852", "#58994e", "#1d5848", "#84bb58", 0.20],
	"autumn": ["#5a8a4c", "#9aa24a", "#376a4e", "#dd9a3a", 0.26],
	"winter": ["#4a7565", "#6f9070", "#355c56", "#93a283", 0.16],
}
const LAWN := {"spring": "#86aa58", "summer": "#5f9a48", "autumn": "#a29a4e", "winter": "#8a9468"}


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 2049
	look = p_look
	_base_mats()
	extra_mats.merge({
		"lawn": [6, "#5f9a48", "#000000", Vector2.ONE, 0.98, 1.0, 0.0, 0.18, 0.0],
		"track": [6, "#bfa57e", "#000000", Vector2.ONE, 0.98, 1.0, 0.0, 0.16, 0.0],
		"fire": [0, "#ffb45a", "#000000", Vector2.ONE, 0.9, 0.0, 0.0, 0.0, 0.0],
		"shingle": [6, "#b3ab9c", "#000000", Vector2.ONE, 0.98, 1.0, 0.0, 0.22, 0.0],
	})
	extra_glow["fire"] = [1.0, "#ff9a3e"]      # 渔火：橙的，隔着江也认得出来
	hills("lijiang")
	_land.set_shader_parameter("rock", Color("#a7a298"))
	_land.set_shader_parameter("mist_y", 1.2)
	hills_in_water(level)
	_begin()
	_ground()
	part("ground")
	var far := Node3D.new()
	far.name = "far"
	add_child(far)
	_begin()
	for r_at: Array in [[21.0, -13.5, 0.25, 1], [3.5, -19.0, -0.3, 1], [31.0, -25.0, 0.1, 0], [14.5, -33.0, 0.2, 1], [-9.0, -29.0, -0.1, 0], [44.0, -20.0, 0.3, 1]]:
		_raft(Vector3(r_at[0], level, r_at[1]), r_at[2], false)
		_fisher(Vector3(r_at[0], level + 0.1, r_at[1]), r_at[2], r_at[3] == 1)
	part_in(far, "rafts")
	reflect(far)
	var boat := Node3D.new()
	boat.name = "boat"
	add_child(boat)
	_begin()
	_raft(Vector3(16.0, level, -7.2), 0.06, true)
	_raft(Vector3(9.4, level, -8.0), -0.05, true)
	_pier()
	part_in(boat, "raft")
	reflect(boat)
	still_water(-110.0, 150.0, EDGE - 1.4, -200.0)
	_begin()
	_bench(6.3)
	_stall()
	_table()
	_signboard()
	part("things")
	_begin()
	_buffalo(Vector3(31.0, -0.06, -3.15), PI - 0.18)
	part("buffalo")
	for c: Array in [[Vector3(3.6, 0, -2.9), 1.0], [Vector3(19.0, 0, -3.1), 0.86], [Vector3(34.4, 0, -2.5), 1.1], [Vector3(-3.0, 0, -2.6), 1.1]]:
		_bamboo(c[0], c[1])
	butterflies(Vector3(19.6, 0.6, -2.4), 3, 1.4)
	fireflies(Vector3(4.6, 0.6, -2.6), 12, 2.4)
	fireflies(Vector3(29.0, 0.6, -2.8), 10, 2.4)
	_lights()
	_dry(Vector3(20.9, 0.0, -3.1), Vector3(25.1, 2.5, -1.0))
	set_look(look)
	set_season(season)


# ---------------------------------------------------------------- 这一岸

func _ground() -> void:
	bx("lawn", -60.0, 100.0, -0.5, -0.02, EDGE, 1.5)
	bx("track", -14.0, 48.0, -0.10, 0.0, -1.55, 0.95)
	b(-14.0, 48.0, -0.6, -0.03, 1.44, 1.54, Color("#7a6248"))
	for k: Array in [[-1.0, 35.0, -1.74, -1.48, 90, 0.13], [-1.0, 35.0, 0.88, 1.10, 70, 0.10], [-1.0, 35.0, 1.2, 1.5, 70, 0.15], [-1.0, 35.0, EDGE - 0.05, EDGE + 0.4, 120, 0.20]]:
		_tufts(k[0], k[1], k[2], k[3], k[4], k[5])
	# 卵石滩斜着下水
	var st := _tool("shingle")
	for i in 18:
		var x0 := -60.0 + i * 9.0
		var v := [Vector3(x0, -0.02, EDGE), Vector3(x0 + 9.0, -0.02, EDGE), Vector3(x0 + 9.0, -1.0, EDGE - 3.4), Vector3(x0, -1.0, EDGE - 3.4)]
		for t: Array in [[0, 1, 2], [0, 2, 3]]:
			_tri(st, v[t[0]], v[t[1]], v[t[2]], Vector3(0, 0.96, -0.28), Color.WHITE)
	for i in 170:
		var u := _rng.randf()
		var z := EDGE - 0.15 - u * 2.3
		var s := _rng.randf_range(0.05, 0.16) * (1.25 if i % 9 == 0 else 1.0)
		ell(Vector3(_rng.randf_range(-3.0, 37.0), -0.02 - (EDGE - z) * 0.29, z), Vector3(s * 1.3, s * 0.55, s), [Color("#9a958a"), Color("#b9b1a0"), Color("#7f8283"), Color("#c9bea6")][i % 4], 6, 4)


func _bench(x: float) -> void:
	for s: float in [-0.62, 0.62]:
		b(x + s - 0.13, x + s + 0.13, 0.0, 0.38, -1.96, -1.56, Color("#8f897c"))
	b(x - 0.95, x + 0.95, 0.38, 0.47, -2.02, -1.50, Color("#b0a998"))


## 路口一块木牌
func _signboard() -> void:
	pole(Vector3(1.5, 0, -2.0), 0.05, 1.75, CANE_D, 0.05, 7)
	pole(Vector3(2.7, 0, -2.0), 0.05, 1.75, CANE_D, 0.05, 7)
	bx("c", 1.38, 2.82, 1.12, 1.66, -2.03, -1.97, Color("#e7dabb"))
	_label("漓江\n竹筏往前走", Vector3(2.1, 1.39, -1.955), 0.0030, Color("#3e5a4c"))


# ---------------------------------------------------------------- 码头、竹筏、鱼鹰

## 竹子搭的码头：从草地上平着伸到水上，人站得住
func _pier() -> void:
	for i in 25:
		var z := EDGE + 0.5 - i * 0.16
		rod([Vector3(11.55, -0.03, z), Vector3(13.25, -0.03, z)], 0.055, CANE.darkened(0.10 * (i % 3)), 6)
	for x: float in [11.75, 13.05]:
		rod([Vector3(x, -0.12, EDGE + 0.4), Vector3(x, -0.12, EDGE - 3.5)], 0.06, CANE_D, 6)
		for z: float in [EDGE - 1.0, EDGE - 2.3, EDGE - 3.4]:
			rod([Vector3(x, -1.5, z), Vector3(x, 0.55 if z < EDGE - 3.0 else 0.02, z)], 0.065, CANE_D, 7)
	# 桩头上搭一根竿，两只鱼鹰站着；一盏马灯
	rod([Vector3(11.55, 0.52, EDGE - 3.4), Vector3(13.75, 0.56, EDGE - 3.4)], 0.035, CANE, 6)
	_cormorant(Vector3(12.15, 0.55, EDGE - 3.4), 0.5, true)
	_cormorant(Vector3(13.55, 0.58, EDGE - 3.4), PI - 0.4, false)
	prop("lantern_wood", Vector3(11.45, 0.0, EDGE + 0.35), 0.3)
	prop("basket_flat", Vector3(10.95, 0.0, EDGE + 0.55), 0.4, 1.3)


## 一条竹筏：八根大毛竹并排，筏头往上翘。near：近处的多摆两把竹椅、一只篓子
func _raft(at: Vector3, yaw: float, near: bool) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), at)
	for i in 8:
		var z := (i - 3.5) * 0.17
		var lead := 0.12 * sin(i * 2.1)
		var line: Array = []
		for g: Array in [[-2.9, 0.10], [-1.2, 0.07], [1.0, 0.07], [2.0, 0.16], [2.6, 0.38], [3.0, 0.68]]:
			line.append(xf * Vector3(g[0] + lead * (1.0 if g[0] > 0.0 else 0.0), g[1], z))
		rod(line, 0.082, CANE.darkened(0.07 * ((i * 5) % 4)), 7 if near else 5)
	for x: float in [-2.2, -0.9, 0.5, 1.7]:
		rod([xf * Vector3(x, 0.17, -0.70), xf * Vector3(x, 0.17, 0.70)], 0.030, CANE_D, 5)
	if not near:
		return
	for x: float in [-0.9, 0.35]:         # 竹椅：两条腿一样的扶手、靠背
		for s: float in [-0.24, 0.24]:
			rod([xf * Vector3(x + 0.26, 0.16, s), xf * Vector3(x + 0.26, 0.52, s), xf * Vector3(x - 0.24, 0.52, s)], 0.022, CANE_D, 5)
			rod([xf * Vector3(x - 0.20, 0.16, s), xf * Vector3(x - 0.32, 1.02, s)], 0.022, CANE_D, 5)
		for k in 5:
			rod([xf * Vector3(x - 0.18 + k * 0.10, 0.46, -0.25), xf * Vector3(x - 0.18 + k * 0.10, 0.46, 0.25)], 0.030, CANE, 5)
			rod([xf * Vector3(x - 0.245 - k * 0.016, 0.58 + k * 0.10, -0.25), xf * Vector3(x - 0.245 - k * 0.016, 0.58 + k * 0.10, 0.25)], 0.026, CANE, 5)
	rod([xf * Vector3(-2.7, 0.22, 0.45), xf * Vector3(2.4, 0.42, 0.60)], 0.026, CANE.lightened(0.1), 5)   # 撑筏的竿子横着放
	lathe(xf * Vector3(1.55, 0.18, -0.25), [[0.13, 0.0], [0.19, 0.12], [0.17, 0.22], [0.10, 0.30], [0.12, 0.34]], CANE_D, 10)
	_cormorant(xf * Vector3(2.35, 0.34, 0.1), yaw + 0.3, false)


## 撑筏打鱼的：斗笠、短褂，手里一根竿；筏头一盏灯，灯底下蹲一只鱼鹰
func _fisher(at: Vector3, yaw: float, stand: bool) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), at)
	var cloth := Color("#3f5360")
	var hip := 0.78 if stand else 0.26
	if stand:
		for s: float in [-0.09, 0.09]:
			rod([xf * Vector3(-1.0, 0.04, s), xf * Vector3(-0.98, hip, s * 0.8)], 0.075, Color("#57503f"), 6)
	else:
		rod([xf * Vector3(-1.0, 0.16, 0.0), xf * Vector3(-0.62, 0.24, 0.0)], 0.12, Color("#57503f"), 6)
	loft([[xf * Vector3(-0.98, hip - 0.06, 0), Vector3(0.15, 0, 0), Vector3(0, 0, 0.19)], [xf * Vector3(-0.96, hip + 0.26, 0), Vector3(0.14, 0, 0), Vector3(0, 0, 0.20)], [xf * Vector3(-0.92, hip + 0.52, 0), Vector3(0.09, 0, 0), Vector3(0, 0, 0.17)]], cloth, Transform3D.IDENTITY, 8)
	ell(xf * Vector3(-0.90, hip + 0.68, 0), Vector3(0.10, 0.12, 0.10), Color("#c08d68"), 8, 6)
	lathe(xf * Vector3(-0.90, hip + 0.72, 0), [[0.33, 0.0], [0.30, 0.02], [0.0, 0.21]], CANE, 12)
	lathe(xf * Vector3(-0.90, hip + 0.72, 0), [[0.0, 0.015], [0.33, 0.0]], CANE_D, 12)
	rod([xf * Vector3(-0.92, hip + 0.44, 0.17), xf * Vector3(-0.66, hip + 0.30, 0.20)], 0.045, cloth, 5)
	rod([xf * Vector3(-0.30, -0.5, 0.34), xf * Vector3(-0.98, hip + 1.25, 0.10)], 0.020, CANE.lightened(0.1), 4)
	rod([xf * Vector3(1.9, 0.1, 0.0), xf * Vector3(2.0, 0.95, 0.0), xf * Vector3(2.3, 0.98, 0.0)], 0.018, IRON, 4)
	ell(xf * Vector3(2.3, 0.80, 0.0), Vector3(0.17, 0.21, 0.17), Color("#ffb45a"), 8, 6, "fire")
	_cormorant(xf * Vector3(1.35, 0.06, 0.1), yaw + PI * (0.0 if stand else 1.0), false)


## 鱼鹰：黑身子、白喉、钩嘴。wide：张着翅膀晾
func _cormorant(at: Vector3, yaw: float, wide: bool) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), at)
	var ink := Color("#262b36")
	var up := Vector3(0, 0, 1)
	loft([[Vector3(-0.17, 0.05, 0), Vector3(0.03, 0.02, 0), up * 0.03], [Vector3(-0.07, 0.15, 0), Vector3(0.07, 0.05, 0), up * 0.075], [Vector3(0.02, 0.28, 0), Vector3(0.085, 0.03, 0), up * 0.080], [Vector3(0.05, 0.40, 0), Vector3(0.045, 0.01, 0), up * 0.045], [Vector3(0.03, 0.50, 0), Vector3(0.030, 0, 0), up * 0.030], [Vector3(0.07, 0.58, 0), Vector3(0.036, 0.02, 0), up * 0.032], [Vector3(0.12, 0.60, 0), Vector3(0.01, 0.02, 0), up * 0.016]], ink, xf, 8)
	loft([[Vector3(0.095, 0.575, 0), Vector3(0.004, 0.022, 0), up * 0.024], [Vector3(0.13, 0.585, 0), Vector3(0.004, 0.014, 0), up * 0.014], [Vector3(0.225, 0.575, 0), Vector3(0.002, 0.006, 0), up * 0.006]], Color("#e0a63a"), xf, 6)
	ell(xf * Vector3(0.082, 0.548, 0), Vector3(0.026, 0.018, 0.034), Color("#f2ede0"), 6, 4, "flat")
	for s: float in [-1.0, 1.0]:
		rod([xf * Vector3(0.0, 0.14, s * 0.035), xf * Vector3(0.01, 0.0, s * 0.04)], 0.012, Color("#3a3a36"), 4)
		if wide:
			var tip := [Vector3(-0.02, 0.36, s * 0.07), Vector3(-0.05, 0.42, s * 0.30), Vector3(-0.09, 0.30, s * 0.50), Vector3(-0.10, 0.14, s * 0.34), Vector3(-0.07, 0.14, s * 0.10)]
			for t: Array in [[0, 1, 4], [1, 3, 4], [1, 2, 3]]:
				_tri(_tool("c"), xf * tip[t[0]], xf * tip[t[1]], xf * tip[t[2]], xf.basis * Vector3(0.9, 0.3, 0), ink.lightened(0.08))
				_tri(_tool("c"), xf * tip[t[0]], xf * tip[t[2]], xf * tip[t[1]], xf.basis * Vector3(-0.9, 0.3, 0), ink)
		else:
			loft([[Vector3(0.03, 0.34, s * 0.07), Vector3(0.05, 0, 0), up * 0.02], [Vector3(-0.06, 0.20, s * 0.085), Vector3(0.06, 0.03, 0), up * 0.022], [Vector3(-0.17, 0.06, s * 0.04), Vector3(0.015, 0.01, 0), up * 0.012]], ink.lightened(0.10), xf, 6)


# ---------------------------------------------------------------- 米粉摊

func _stall() -> void:
	for x: float in [21.0, 25.0]:
		pole(Vector3(x, 0, -2.95), 0.055, 2.55, CANE, 0.05, 7)
		pole(Vector3(x, 0, -1.35), 0.055, 2.25, CANE, 0.05, 7)
	# 茅草顶：一层压一层，檐口参差
	for k in 5:
		var u := k / 5.0
		var z0 := lerpf(-3.35, -0.95, u)
		var z1 := z0 + 0.62
		var y0 := lerpf(2.92, 2.28, u)
		var v := [Vector3(20.6, y0 + 0.10, z0), Vector3(25.4, y0 + 0.10, z0), Vector3(25.4, y0 - 0.06, z1), Vector3(20.6, y0 - 0.06, z1)]
		var col := THATCH.darkened(0.05 * (k % 2))
		for t: Array in [[0, 1, 2], [0, 2, 3]]:
			_tri(_tool("c"), v[t[0]], v[t[1]], v[t[2]], Vector3(0, 0.95, 0.3), col)
			_tri(_tool("c"), v[t[0]], v[t[2]], v[t[1]], Vector3(0, -0.95, -0.3), col.darkened(0.3))
		for i in 32:
			var x := 20.6 + i * 0.15
			var ln := 0.12 + 0.06 * sin(i * 2.7 + k)
			_tri(_tool("c"), Vector3(x, y0 - 0.05, z1), Vector3(x + 0.16, y0 - 0.05, z1), Vector3(x + 0.08, y0 - 0.06 - ln, z1 + 0.05), Vector3(0, 0.6, 0.8), col.darkened(0.08 * (i % 2)))
	# 灶台、一口大锅、案板上码着的碗
	b(21.4, 24.6, 0.0, 0.80, -2.35, -1.75, Color("#c9b99a"))
	b(21.3, 24.7, 0.80, 0.86, -2.40, -1.68, CANE_D)
	for i in 14:
		rod([Vector3(21.5 + i * 0.23, 0.06, -1.735), Vector3(21.5 + i * 0.23, 0.78, -1.735)], 0.05, CANE.darkened(0.06 * (i % 3)), 5)
	lathe(Vector3(22.05, 0.86, -2.08), [[0.24, 0.0], [0.32, 0.10], [0.33, 0.24], [0.35, 0.25], [0.30, 0.22], [0.0, 0.20]], TIN, 16)
	steam(Vector3(22.05, 1.15, -2.08), 1.5, 4)
	for i in 3:
		for k in 4 - i:
			bowl(Vector3(23.0 + i * 0.26, 0.86 + k * 0.045, -2.15), 0.10, 0.07, Color("#e9e4d8"), Color("#dfe6e6"))
	for i in 4:
		bowl(Vector3(23.85 + (i % 2) * 0.24, 0.86, -2.2 + (i / 2) * 0.24), 0.085, 0.05, Color("#d9d3c4"), [Color("#c23a2c"), Color("#6f9a48"), Color("#e4c98a"), Color("#a8703c")][i])
	bx("c", 22.35, 23.65, 1.72, 2.06, -1.30, -1.25, Color("#b23a34"))
	_label("桂林米粉", Vector3(23.0, 1.89, -1.24), 0.0040, Color("#f7ecd2"))
	for s: float in [22.45, 23.55]:
		rod([Vector3(s, 2.06, -1.28), Vector3(s, 2.26, -1.32)], 0.010, CANE_D, 4)
	ell(Vector3(21.55, 1.95, -1.45), Vector3(0.12, 0.15, 0.12), Color("#ffb45a"), 10, 7, "fire")
	prop("basket_flat", Vector3(24.95, 0, -2.4), 0.2, 1.3)
	prop("bucket_wood", Vector3(20.85, 0, -2.1), 0.4, 1.0)


func _table() -> void:
	var c := Vector3(26.9, 0, -2.0)
	b(c.x - 0.55, c.x + 0.55, 0.54, 0.60, c.z - 0.36, c.z + 0.36, CANE)
	for sx: float in [-0.45, 0.45]:
		for sz: float in [-0.27, 0.27]:
			rod([c + Vector3(sx, 0.0, sz), c + Vector3(sx, 0.54, sz)], 0.035, CANE_D, 6)
	for s: float in [-1.0, 1.0]:
		bowl(c + Vector3(s * 0.30, 0.60, 0.05), 0.10, 0.07, Color("#e9e4d8"), Color("#e8d9b4"))
		stool(c + Vector3(s * 0.84, 0, 0.0), 0.40, 0.17, CANE_D)
	lathe(c + Vector3(0.0, 0.60, -0.2), [[0.05, 0.0], [0.05, 0.15]], CANE_D, 10)
	for i in 6:
		rod([c + Vector3(0.02 * (i % 3) - 0.02, 0.62, -0.2), c + Vector3(0.05 * (i % 3) - 0.05, 0.84, -0.2 + 0.03 * (i / 3))], 0.006, CANE.lightened(0.2), 3)


# ---------------------------------------------------------------- 水牛

## 一头水牛：身子像只桶，头低着，两只弯角往后撇
func _buffalo(at: Vector3, yaw: float) -> void:
	var xf := Transform3D(Basis(Vector3.UP, yaw), at)
	var hide := Color("#5a5560")
	var side := Vector3(0, 0, 1)
	var rings: Array = []
	for g: Array in [[-0.92, 1.02, 0.10, 0.09], [-0.84, 1.00, 0.27, 0.22], [-0.55, 0.98, 0.36, 0.30], [-0.10, 0.93, 0.38, 0.36], [0.35, 0.96, 0.36, 0.31], [0.62, 1.02, 0.30, 0.23], [0.80, 1.04, 0.22, 0.16], [1.02, 0.98, 0.17, 0.13]]:
		rings.append([Vector3(g[0], g[1], 0), Vector3(0, g[2], 0), side * float(g[3])])
	loft(rings, hide, xf, 14)
	loft([[Vector3(0.98, 1.10, 0), Vector3(0.05, 0.05, 0), side * 0.08], [Vector3(1.08, 1.02, 0), Vector3(0.10, 0.10, 0), side * 0.125], [Vector3(1.22, 0.86, 0), Vector3(0.075, 0.075, 0), side * 0.095], [Vector3(1.36, 0.70, 0), Vector3(0.062, 0.058, 0), side * 0.082], [Vector3(1.42, 0.64, 0), Vector3(0.03, 0.03, 0), side * 0.05]], hide, xf, 10)
	ell(xf * Vector3(1.40, 0.665, 0), Vector3(0.045, 0.045, 0.072), Color("#2e2a30"), 8, 5)
	for s: float in [-1.0, 1.0]:
		loft([[Vector3(1.03, 1.10, s * 0.10), Vector3(0.05, 0, 0), Vector3(0, 0.045, 0)], [Vector3(1.00, 1.19, s * 0.27), Vector3(0.042, 0, 0), Vector3(0, 0.038, 0)], [Vector3(0.86, 1.27, s * 0.40), Vector3(0.030, 0, 0), Vector3(0, 0.028, 0)], [Vector3(0.68, 1.29, s * 0.38), Vector3(0.006, 0, 0), Vector3(0, 0.006, 0)]], Color("#b3a78e"), xf, 7)
		loft([[Vector3(1.00, 1.04, s * 0.12), Vector3(0.045, 0, 0), Vector3(0, 0.03, 0)], [Vector3(0.96, 1.00, s * 0.25), Vector3(0.06, 0, 0), Vector3(0, 0.035, 0)], [Vector3(0.94, 0.94, s * 0.35), Vector3(0.012, 0, 0), Vector3(0, 0.012, 0)]], hide.darkened(0.08), xf, 6)
		ell(xf * Vector3(1.15, 0.99, s * 0.112), Vector3(0.022, 0.022, 0.012), Color("#17141a"), 6, 4)
		for leg: Array in [[0.52 + 0.06 * s, 0.86, 0.13], [-0.66 - 0.06 * s, 0.86, 0.16]]:
			var x: float = leg[0]
			loft([[Vector3(x, leg[1], s * 0.17), Vector3(leg[2], 0, 0), side * 0.10], [Vector3(x - 0.02, 0.48, s * 0.17), Vector3(0.075, 0, 0), side * 0.065], [Vector3(x, 0.40, s * 0.17), Vector3(0.068, 0, 0), side * 0.060], [Vector3(x, 0.10, s * 0.17), Vector3(0.058, 0, 0), side * 0.055], [Vector3(x + 0.015, 0.0, s * 0.17), Vector3(0.085, 0, 0), side * 0.075]], hide.darkened(0.10), xf, 8)
	rod([xf * Vector3(-0.92, 1.12, 0), xf * Vector3(-1.02, 0.78, 0.04), xf * Vector3(-1.00, 0.42, 0.02)], 0.024, hide.darkened(0.15), 5)
	ell(xf * Vector3(-1.0, 0.36, 0.02), Vector3(0.04, 0.09, 0.04), Color("#2e2a30"), 6, 5)


# ---------------------------------------------------------------- 凤尾竹

## 一丛凤尾竹：十来根从一处冒出来，梢头弯着往下垂，叶子一绺一绺挂在梢上
func _bamboo(at: Vector3, s: float) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_begin()
	for k in 12:
		var a := TAU * k / 12.0 + _rng.randf() * 0.4
		var out := Vector3(cos(a), 0, sin(a) * 0.62)
		if out.z > 0.0:
			out.z *= 0.4               # 朝走道那面少探：不扫人脸
		var tall := _rng.randf_range(4.2, 5.9) * s
		var reach := _rng.randf_range(1.0, 2.3) * s
		var root := at + out * 0.22
		var line := [root, root + out * reach * 0.12 + Vector3(0, tall * 0.42, 0), root + out * reach * 0.38 + Vector3(0, tall * 0.80, 0), root + out * reach * 0.78 + Vector3(0, tall * 0.98, 0), root + out * reach * 1.22 + Vector3(0, tall * 0.90, 0)]
		rod(line.slice(0, 4), 0.042 * s, BAMBOO.darkened(0.08 * (k % 3)), 6)
		for j in 15:
			var t := 0.36 + 0.64 * j / 14.0
			var u := t * (line.size() - 1)
			var i0 := mini(int(u), line.size() - 2)
			var q: Vector3 = (line[i0] as Vector3).lerp(line[i0 + 1], u - i0)
			var ln := minf(_rng.randf_range(0.5, 1.0) * s, q.y - 2.35)
			for e in 4:
				_sprig(st, q + Vector3(_rng.randf_range(-0.34, 0.34), 0.10 - ln * 0.30 * e, _rng.randf_range(-0.26, 0.26)), s)
	part("culms")
	var mat := ShaderMaterial.new()
	mat.shader = FOLIAGE
	mat.set_shader_parameter("snowy", 0.62)
	var mi := MeshInstance3D.new()
	mi.name = "bamboo"
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)
	_foliage.append([mi, mat, "bamboo"])


## 一小枝竹叶：七片细长的叶子从一点散开，尖朝下
func _sprig(st: SurfaceTool, q: Vector3, s: float) -> void:
	var tone := _rng.randf()
	var turn := _rng.randf_range(-0.5, 0.5)
	for i in 7:
		var a := turn + (i - 3.0) * 0.42
		var ln := _rng.randf_range(0.26, 0.42) * s
		var dir := Vector3(sin(a), -0.35 - 0.55 * cos(a), _rng.randf_range(-0.25, 0.45)).normalized()
		var side := Vector3(-dir.y, dir.x, 0).normalized() * 0.030 * s
		var mid := q + dir * ln * 0.42
		st.set_color(Color(clampf(tone + _rng.randf_range(-0.2, 0.2), 0.0, 1.0), 0, 0))
		st.set_uv(Vector2.ZERO)
		st.set_normal(Vector3(sin(a) * 0.35, 0.72, 0.60).normalized())
		for v: Vector3 in [q, mid + side, mid - side, mid - side, mid + side, q + dir * ln]:
			st.add_vertex(v)


# ---------------------------------------------------------------- 灯、季节

func _lights() -> void:
	for k: Array in [[6.2, 2.5, 1.05], [13.6, 2.5, 1.0], [30.6, 2.5, 1.0]]:
		_flood(Vector3(k[0], k[1], 0.45), Color(1.0, 0.74, 0.48), 6.6, k[2])
	_add_lamp(Vector3(22.4, 1.95, -1.2), Color(1.0, 0.72, 0.42), 6.4, 1.6)
	_add_lamp(Vector3(26.4, 2.1, -1.0), Color(1.0, 0.74, 0.46), 4.6, 1.1)
	_add_lamp(Vector3(11.6, 0.9, -3.2), Color(1.0, 0.66, 0.34), 4.4, 1.2)


func set_season(season: String) -> void:
	super.set_season(season)
	var h: Array = HILL[season]
	for i in 3:
		_land.set_shader_parameter(["leaf_a", "leaf_b", "leaf_c"][i], Color(str(h[i])))
	_land.set_shader_parameter("bloom", Color(str(h[3])))
	_land.set_shader_parameter("bloom_k", float(h[4]))
	(_mat("lawn") as ShaderMaterial).set_shader_parameter("col_a", Color(str(LAWN[season])))
	_copy_to_wet()
