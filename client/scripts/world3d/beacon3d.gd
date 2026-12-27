extends "res://scripts/world3d/shore3d.gd"
## 灯塔岛（content/maps/beacon.yaml，宽 34 米）：坐火车再转船。一道岬角伸进海里，尖上一座白身子黑顶的灯塔，底下拍着浪。
##   0..7 小码头，靠着来时的船；8..16 看海的草坡和长椅；17..24 守塔人的院子：石头矮墙、一张石棋盘、几只猫；25..33 石头房子，门口晾着渔网。
## 夜里灯塔转：四道光一分钟扫一圈，扫到跟前亮一下。海、浪花、岬角烘在 art3d/vista/beacon*.res（build_vista.gd）。

const WATER := preload("res://shaders/3d/river_water.gdshader")
const SURF_FOAM := preload("res://shaders/3d/surf.gdshader")
const RAY := preload("res://shaders/3d/light_ray.gdshader")
const SEA := -0.9
const TOWER := Vector3(14.6, 4.5, -36.2)   ## 塔脚
const LAMP_Y := 8.35                       ## 灯心离塔脚多高
const TURN := TAU / 60.0                   ## 一分钟一圈，和真的那座一样
const WHITE := Color("#f4efe4")
const BLACK := Color("#2c3038")
const GRANITE := Color("#a39a8e")
const TILE := Color("#c8583c")
const BLUE := Color("#2f6f8f")
const DECK := Color("#a5825c")
const ROPE := Color("#cdb488")
## 一季一套：草坡三种颜色、草尖四种、花四种、海水
const SEASONS := {
	"spring": {"hill": ["#7dab4c", "#9cc45e", "#5f9448"], "lawn": "#8cb556", "stem": "#6f9c48", "tips": ["#a9cc66", "#8fbc56", "#c2d67c", "#dfe6a8"], "tall": 0.34, "bloom": ["#ffffff", "#f6d34c", "#f3a6c0", "#fff3c4"], "sea": "#12708c"},
	"summer": {"hill": ["#4f8f48", "#78b04e", "#3a7440"], "lawn": "#68a04a", "stem": "#4d8742", "tips": ["#86b850", "#6ca548", "#a2c660", "#c9d886"], "tall": 0.42, "bloom": ["#f08a34", "#f6b23c", "#ffffff", "#ef6a3c"], "sea": "#0c6a90"},
	"autumn": {"hill": ["#c2a04c", "#dcbc62", "#9c8440"], "lawn": "#b09a5e", "stem": "#a88c44", "tips": ["#e4c870", "#d2ae54", "#efdc9a", "#f6ecc8"], "tall": 0.46, "bloom": ["#d8342c", "#e8503a", "#c42a30", "#f2f0e6"], "sea": "#1a5f78"},
	"winter": {"hill": ["#a29678", "#b8aa88", "#8a8068"], "lawn": "#aca082", "stem": "#968a68", "tips": ["#c8ba92", "#b4a67e", "#d8ccaa", "#e8e0c8"], "tall": 0.30, "bloom": [], "sea": "#2b566c"},
}

var _water_mat: ShaderMaterial
var _surf_mat: ShaderMaterial
var _grass: MultiMeshInstance3D
var _bloom: MultiMeshInstance3D
var _rays: Node3D
var _ray_mat: ShaderMaterial
var _wink: MeshInstance3D       ## 光扫到跟前那一下
var _wink_mat: ShaderMaterial
var _ship: Node3D
var _boat: Node3D
var _clk := 0.0


func build(_sc: Dictionary, p_look: String, season: String) -> void:
	_rng.seed = 416
	look = p_look
	level = SEA
	_base_mats()
	extra_mats.merge({
		"lawn": [6, "#8cb556", "#000000", Vector2.ONE, 0.96, 0.9, 0.0, 0.12, 0.0],
		"granite": [2, "#b0a698", "#7f766c", Vector2(0.52, 0.28), 0.92, 1.0, 0.5, 0.20, 0.0],
		"floor_slab": [2, "#b5aa9a", "#8d8478", Vector2(3.0, 3.0), 0.9, 1.0, 0.4, 0.10, 0.0],
		"flag": [2, "#b5aa9a", "#8d8478", Vector2(0.62, 0.42), 0.9, 1.0, 0.4, 0.12, 0.0],
		"tiles": [11, "#b4563f", "#000000", Vector2(0.2, 0.26), 0.8, 1.2, 0.3, 0.12, 0.0],
		"white": [6, "#ffffff", "#000000", Vector2.ONE, 0.92, 0.35, 0.28, 0.06, 0.0],
		"paint": [0, "#ffffff", "#000000", Vector2.ONE, 0.92, 0.35, 0.10, 0.06, 0.0],
	})
	(_mat("white") as ShaderMaterial).set_shader_parameter("keep", 0.6)
	(_mat("paint") as ShaderMaterial).set_shader_parameter("keep", 0.6)     # 海上的空气亮：远处的红瓦、白墙不往灰里收
	hills("beacon")
	_land.set_shader_parameter("turf", 1.0)
	_land.set_shader_parameter("cliff", 1.0)
	_land.set_shader_parameter("rock", Color("#9a8d82"))
	_land.set_shader_parameter("mist_y", -2.5)
	_sea()
	var far := Node3D.new()
	far.name = "far"
	add_child(far)
	_begin()
	_tower()
	_keepers()
	part_in(far, "tower")
	_light(far)
	_begin()
	_ground()
	part("ground")
	_begin()
	_pier()
	_seat()
	_yard()
	_house()
	part("things")
	_boat = Node3D.new()
	_boat.name = "moored"
	_boat.position = Vector3(5.4, SEA, -9.6)
	add_child(_boat)
	_begin()
	_ferry()
	part_in(_boat, "ferry")
	_ship = Node3D.new()
	_ship.name = "drift"
	_ship.position = Vector3(-6.0, SEA, -92.0)
	add_child(_ship)
	_begin()
	_junk()
	part_in(_ship, "junk")
	_meadow()
	gulls(Vector3(8.0, 6.2, -15.0), 6, 7.0)
	gulls(Vector3(24.0, 8.5, -30.0), 6, 9.0)
	_lamps()
	_dry(Vector3(25.0, 0.0, -5.2), Vector3(31.6, 2.7, -2.75))
	set_look(look)
	set_season(season)


# ---------------------------------------------------------------- 海

func _sea() -> void:
	_water_mat = ShaderMaterial.new()
	_water_mat.shader = WATER
	_water_mat.set_shader_parameter("deep", Color("#0c6a90"))
	_water_mat.set_shader_parameter("murk", Color("#1f9aa8"))
	_water_mat.set_shader_parameter("bank_col", Color("#0e4a66"))
	_water_mat.set_shader_parameter("far_z", -900.0)
	_water_mat.set_shader_parameter("salt", 1.0)
	_water_mat.set_shader_parameter("refl", 0.70)
	var pm := PlaneMesh.new()
	pm.size = Vector2(620.0, 330.0)
	var mi := MeshInstance3D.new()
	mi.name = "ocean"
	mi.mesh = pm
	mi.material_override = _water_mat
	mi.position = Vector3(20.0, SEA, -169.8)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_surf_mat = ShaderMaterial.new()
	_surf_mat.shader = SURF_FOAM
	var s := MeshInstance3D.new()
	s.name = "drift"
	s.mesh = load("res://art3d/vista/beacon_surf.res")
	s.material_override = _surf_mat
	s.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(s)


# ---------------------------------------------------------------- 岬角尖上：塔、三间白房子、一溜栏杆

func _tower() -> void:
	var p := TOWER
	b(p.x - 3.2, p.x + 3.2, p.y - 1.6, p.y + 0.34, p.z - 3.0, p.z + 3.0, GRANITE)
	b(p.x - 3.3, p.x + 3.3, p.y + 0.34, p.y + 0.46, p.z - 3.1, p.z + 3.1, GRANITE.lightened(0.14))
	var q := p + Vector3(0, 0.46, 0)
	lathe(q, [[2.05, 0.0], [2.05, 0.34], [1.80, 0.50], [1.66, 2.6], [1.50, 5.2], [1.44, 6.1]], WHITE, 22, "white")
	lathe(q + Vector3(0, 6.0, 0), [[1.46, 0.0], [1.95, 0.42], [1.95, 0.60], [0.0, 0.60]], BLACK, 22)
	b(q.x - 0.48, q.x + 0.48, q.y + 0.1, q.y + 1.75, q.z + 1.68, q.z + 1.92, BLUE)
	lathe(Vector3(q.x, q.y + 1.75, q.z + 1.6), [[0.62, 0.0], [0.0, 0.34]], GRANITE, 10)
	for w: Array in [[2.9, 1.66], [4.6, 1.54]]:
		bx("glow", q.x - 0.22, q.x + 0.22, q.y + float(w[0]), q.y + float(w[0]) + 0.62, q.z + float(w[1]) - 0.1, q.z + float(w[1]) + 0.04, Color("#ffd490"))
		b(q.x - 0.32, q.x + 0.32, q.y + float(w[0]) - 0.10, q.y + float(w[0]), q.z + float(w[1]) - 0.1, q.z + float(w[1]) + 0.10, GRANITE)
	# 廊台上的一圈栏杆
	var y := q.y + 6.6
	for i in 16:
		var a := TAU * i / 16.0
		var c := Vector3(q.x + cos(a) * 1.86, y, q.z + sin(a) * 1.86)
		rod([c, c + Vector3(0, 0.72, 0)], 0.035, BLACK, 4)
	for h: float in [0.38, 0.72]:
		var ring: Array = []
		for i in 25:
			ring.append(Vector3(q.x + cos(TAU * i / 24.0) * 1.86, y + h, q.z + sin(TAU * i / 24.0) * 1.86))
		rod(ring, 0.035, BLACK, 4)
	# 灯室：黑框的玻璃，里头一盏灯；铜顶、风向标
	lathe(Vector3(q.x, y, q.z), [[1.12, 0.0], [1.12, 0.42]], BLACK, 16)
	lathe(Vector3(q.x, y + 0.42, q.z), [[1.02, 0.0], [1.02, 1.36]], Color("#ffe9b4"), 16, "glow")
	for i in 8:
		var a := TAU * (i + 0.5) / 8.0
		rod([Vector3(q.x + cos(a) * 1.06, y + 0.40, q.z + sin(a) * 1.06), Vector3(q.x + cos(a) * 1.06, y + 1.80, q.z + sin(a) * 1.06)], 0.055, BLACK, 4)
	lathe(Vector3(q.x, y + 1.76, q.z), [[1.34, 0.0], [1.30, 0.12], [1.05, 0.52], [0.52, 0.92], [0.16, 1.06], [0.16, 1.26], [0.0, 1.34]], Color("#4a8578"), 18, "paint")
	rod([Vector3(q.x, y + 3.0, q.z), Vector3(q.x, y + 3.9, q.z)], 0.03, BLACK, 4)
	rod([Vector3(q.x - 0.42, y + 3.6, q.z), Vector3(q.x + 0.42, y + 3.6, q.z)], 0.03, BLACK, 4)


## 一间白房子：石头脚、红瓦两面坡、一溜窗。at 地面当中，w 半宽，d 半深，h 墙高
func _cottage(at: Vector3, w: float, d: float, h: float) -> void:
	b(at.x - w - 0.1, at.x + w + 0.1, at.y - 1.8, at.y + 0.3, at.z - d - 0.1, at.z + d + 0.1, GRANITE)
	bx("white", at.x - w, at.x + w, at.y + 0.3, at.y + h, at.z - d, at.z + d, WHITE)
	var up := d * 0.85
	for s: float in [-1.0, 1.0]:
		r(Vector3(at.x, at.y + h + up * 0.5 - 0.04, at.z + s * (d * 0.5 + 0.1)), Vector3(w * 2.0 + 0.6, 0.16, sqrt(d * d + up * up) + 0.4), 0.0, s * atan2(up, d), 0.0, TILE, "paint")
	prism([Vector2(-d, h), Vector2(d, h), Vector2(0, h + up)], -w, w, WHITE, Transform3D(Basis(Vector3.UP, PI / 2.0), at), "white")
	var n := int(w * 2.0 / 1.5)
	for i in n:
		var x := at.x - w + (i + 0.5) * w * 2.0 / n
		if i == n / 2:
			b(x - 0.36, x + 0.36, at.y + 0.3, at.y + 1.9, at.z + d - 0.02, at.z + d + 0.05, BLUE)
		else:
			bx("glow", x - 0.30, x + 0.30, at.y + 1.0, at.y + 1.75, at.z + d - 0.02, at.z + d + 0.04, Color("#ffd490"))
			b(x - 0.40, x + 0.40, at.y + 0.90, at.y + 0.99, at.z + d, at.z + d + 0.12, GRANITE)
	b(at.x + w * 0.5, at.x + w * 0.5 + 0.55, at.y + h + up * 0.3, at.y + h + up + 0.7, at.z - 0.3, at.z + 0.3, WHITE.darkened(0.08))


func _keepers() -> void:
	_cottage(Vector3(21.4, 5.1, -39.4), 2.6, 1.7, 2.6)
	_cottage(Vector3(28.4, 5.7, -42.0), 3.2, 1.8, 2.7)
	# 雾号：一只朝着海的大喇叭
	b(9.7, 10.9, 3.4, 5.0, -36.4, -35.4, WHITE)
	lathe(Vector3(9.9, 5.4, -35.9), [[0.12, 0.0], [0.18, 0.4], [0.52, 0.9]], Color("#c8432f"), 12, "paint")
	# 顺着岬角的脊一溜白桩子，拉着绳，把眼睛领到塔底下去
	var line := [Vector3(18.0, 4.9, -34.4), Vector3(24.0, 5.4, -35.6), Vector3(32.0, 6.1, -37.6), Vector3(44.0, 7.3, -34.8), Vector3(57.0, 8.3, -29.8)]
	var last := Vector3.INF
	for i in line.size() - 1:
		var n := int((line[i] as Vector3).distance_to(line[i + 1]) / 1.7)
		for k in n:
			var q: Vector3 = (line[i] as Vector3).lerp(line[i + 1], float(k) / n)
			rod([q + Vector3(0, -0.6, 0), q + Vector3(0, 0.75, 0)], 0.09, WHITE, 5)
			if last.is_finite():
				rod([last + Vector3(0, 0.62, 0), q + Vector3(0, 0.62, 0)], 0.035, ROPE, 4)
			last = q


## 四道光柱绕着灯心转；一团光朝着镜头，光扫过来的时候才亮
func _light(far: Node3D) -> void:
	_ray_mat = ShaderMaterial.new()
	_ray_mat.shader = RAY
	_rays = Node3D.new()
	_rays.position = TOWER + Vector3(0, LAMP_Y - 0.1, 0)
	far.add_child(_rays)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var seg := 14
	for k in 4:
		var turn := Basis(Vector3.UP, TAU * k / 4.0)
		for i in seg:
			for c: Array in [[0, 0], [1, 0], [0, 1], [0, 1], [1, 0], [1, 1]]:
				var a := TAU * (i + int(c[0])) / seg
				var out := Vector3(0, sin(a), cos(a))
				st.set_normal(turn * out)
				st.set_uv(Vector2(float(i + int(c[0])) / seg, c[1]))
				st.add_vertex(turn * (Vector3(0.9 + 62.0 * c[1], 0, 0) + out * lerpf(0.42, 3.4, c[1])))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _ray_mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_rays.add_child(mi)
	_wink_mat = ShaderMaterial.new()
	_wink_mat.shader = BEAM
	_wink_mat.set_shader_parameter("round_glow", true)
	_wink_mat.set_shader_parameter("col", Color("#ffe6a8"))
	_wink = MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = Vector2(9.0, 9.0)
	_wink.mesh = q
	_wink.material_override = _wink_mat
	_wink.position = _rays.position + Vector3(0, 0, 1.6)
	_wink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	far.add_child(_wink)


# ---------------------------------------------------------------- 跟前

func _ground() -> void:
	bx("lawn", 6.6, 100.0, -0.5, 0.0, -5.0, 1.5)
	bx("flag", -60.0, 6.6, -1.6, 0.0, -5.0, 1.5)
	b(6.6, 48.0, -0.6, -0.01, 1.44, 1.54, Color("#8a7860"))
	bx("granite", -60.0, 6.6, -1.6, -0.06, 1.42, 1.54)
	# 草里一条石板路
	var x := 7.0
	while x < 34.6:
		bc("floor_slab", Vector3(x, 0.0, 0.05 + 0.22 * sin(x * 2.3)), Vector3(0.60 + 0.10 * sin(x * 5.1), 0.03, 0.46 + 0.10 * sin(x * 2.7)), 0.22 * sin(x * 3.1))
		x += 0.86
	# 岸边的大石头，把草坡和海隔开
	for i in 34:
		var sx := 6.8 + i * 0.98 + _rng.randf_range(-0.3, 0.3)
		var k := _rng.randf_range(0.7, 1.25)
		ell(Vector3(sx, -0.22, -5.25 - _rng.randf() * 0.5), Vector3(0.62, 0.40, 0.46) * k, GRANITE.darkened(0.05 + 0.16 * _rng.randf()), 7, 5)


func _pier() -> void:
	# 码头：木板伸到水里，桩子、缆绳、救生圈
	for i in 22:
		b(0.9, 3.1, -0.10, 0.0, -5.2 - i * 0.40, -4.84 - i * 0.40, DECK.darkened(0.05 * (i % 3)))
	for i in 6:
		for s: float in [0.95, 3.05]:
			rod([Vector3(s, -2.4, -5.4 - i * 1.6), Vector3(s, 0.62, -5.4 - i * 1.6)], 0.09, WOOD_D, 7)
			ell(Vector3(s, 0.62, -5.4 - i * 1.6), Vector3(0.11, 0.05, 0.11), WHITE, 8, 4)
			if i < 5:
				rod([Vector3(s, 0.50, -5.4 - i * 1.6), Vector3(s, 0.34, -6.2 - i * 1.6), Vector3(s, 0.50, -7.0 - i * 1.6)], 0.022, ROPE, 4)
	for c: Array in [[4.1, -3.7, "#c4503c"], [4.6, -3.9, "#e0a83c"], [4.35, -3.35, "#2f6f8f"]]:       # 浮漂堆
		ell(Vector3(c[0], 0.20, c[1]), Vector3(0.21, 0.21, 0.21), Color(str(c[2])), 12, 8)
	for i in 3:                                                                                    # 盘着的缆绳
		_coil(Vector3(5.5, 0.05 + i * 0.075, -3.6), 0.34 - i * 0.03)
	# 路牌：两块箭头
	rod([Vector3(6.35, 0, -2.4), Vector3(6.35, 2.45, -2.4)], 0.055, WOOD_D, 8)
	for a: Array in [[2.12, 1.0, "灯塔", BLUE], [1.72, -1.0, "回程船", Color("#b4563f")]]:
		var s: float = a[1]
		prism([Vector2(-0.52 * s, -0.15), Vector2(0.42 * s, -0.15), Vector2(0.62 * s, 0.0), Vector2(0.42 * s, 0.15), Vector2(-0.52 * s, 0.15)], -0.02, 0.02, a[3], Transform3D(Basis.IDENTITY, Vector3(6.35, a[0], -2.32)))
		_label(str(a[2]), Vector3(6.35, a[0], -2.295), 0.0030, WHITE)
	prop("lifebuoy", Vector3(3.62, 0.0, -4.6), 0.0)


func _coil(at: Vector3, rad: float) -> void:
	var pts: Array = []
	for i in 17:
		pts.append(at + Vector3(cos(TAU * i / 16.0) * rad, 0, sin(TAU * i / 16.0) * rad))
	rod(pts, 0.042, ROPE, 5)


func _seat() -> void:
	bench(11.4, 13.6, -2.05, 0.45, WHITE.darkened(0.06), 0.4)
	for x: float in [11.5, 13.5]:
		rod([Vector3(x, 0.45, -2.32), Vector3(x, 1.0, -2.42)], 0.03, WHITE.darkened(0.12), 5)
	for y: float in [0.70, 0.92]:
		r(Vector3(12.5, y, -2.36 - (y - 0.7) * 0.2), Vector3(2.2, 0.13, 0.03), 0.0, -0.18, 0.0, WHITE.darkened(0.06))
	# 看塔的那块木牌：每座灯塔闪得都不一样
	for x: float in [14.6, 15.7]:
		rod([Vector3(x, 0, -2.7), Vector3(x, 1.12, -2.7)], 0.04, WOOD_D, 6)
	r(Vector3(15.15, 1.10, -2.66), Vector3(1.36, 0.62, 0.05), 0.0, -0.35, 0.0, WOOD_L)
	var l := _label("这座灯的名字\n转一圈，亮四下", Vector3(15.15, 1.115, -2.625), 0.0026, INK_D)
	l.rotation.x = -0.35


const INK_D := Color("#2b2a33")


func _yard() -> void:
	# 石头矮墙，墙头趴着猫
	for w: Array in [[17.0, 19.9], [22.9, 24.9]]:
		bx("granite", w[0], w[1], 0.0, 0.62, -3.5, -3.14)
		b(float(w[0]) - 0.04, float(w[1]) + 0.04, 0.62, 0.70, -3.56, -3.08, GRANITE.lightened(0.12))
	prop("cat_sleep", Vector3(18.0, 0.70, -3.3), 0.2)
	prop("cat_sit", Vector3(19.3, 0.70, -3.3), -0.3)
	prop("cat_sit", Vector3(17.5, 0.0, -2.5), 0.7, 0.9)
	bowl(Vector3(18.1, 0.0, -2.35), 0.12, 0.05, Color("#5f8fb8"), Color("#e8c9a0"))
	# 石棋盘，两只石墩；一壶茶，一封刚拆开的信
	lathe(Vector3(21.4, 0, -1.65), [[0.30, 0.0], [0.20, 0.10], [0.18, 0.56], [0.46, 0.66], [0.46, 0.74], [0.0, 0.74]], GRANITE.lightened(0.10), 16)
	b(21.12, 21.68, 0.74, 0.752, -1.92, -1.38, Color("#d9b87c"))
	for i in 9:
		var g := 21.16 + i * 0.06
		b(g - 0.002, g + 0.002, 0.752, 0.754, -1.89, -1.41, INK_D)
		b(21.16, 21.64, 0.752, 0.754, -1.89 + i * 0.06 - 0.002, -1.89 + i * 0.06 + 0.002, INK_D)
	for i in 13:
		var c := Vector3(21.16 + ((i * 5) % 9) * 0.06, 0.756, -1.89 + ((i * 7) % 9) * 0.06)
		ell(c, Vector3(0.024, 0.012, 0.024), Color("#a63c2c") if i % 2 else INK_D, 8, 4)
	b(21.72, 21.86, 0.742, 0.748, -1.62, -1.44, CREAM)
	for s: float in [-0.92, 0.92]:
		lathe(Vector3(21.4 + s, 0, -1.65), [[0.19, 0.0], [0.23, 0.12], [0.23, 0.32], [0.19, 0.45], [0.0, 0.45]], GRANITE.lightened(0.04), 14)
	# 一棵叫海风吹歪了的松
	_pine_lean(Vector3(24.2, 0.0, -4.1))


const CREAM := Color("#f1e8d5")


func _pine_lean(at: Vector3) -> void:
	var bark := Color("#6e4f3e")
	var line := [at, at + Vector3(-0.18, 1.0, 0.0), at + Vector3(-0.75, 2.0, 0.05), at + Vector3(-1.7, 2.75, 0.05), at + Vector3(-2.7, 3.15, 0.0)]
	Kit.tube_into(_tool("c"), PackedVector3Array(line), 0.17, 9, 0.06, bark)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: Array in [[0, 2.55, 0.9], [-0.9, 3.05, 1.0], [-1.9, 3.35, 1.05], [-2.9, 3.45, 0.9], [-1.3, 3.75, 0.8]]:
		var c := at + Vector3(k[0], k[1], -0.1)
		Kit.tube_into(_tool("c"), PackedVector3Array([line[2 if float(k[0]) > -1.0 else 3], c]), 0.05, 5, 0.03, bark)
		_crown(st, c + Vector3(0, 0.1, 0), Vector3(0.95, 0.26, 0.62) * float(k[2]), 24, 0.42)
	var mat := ShaderMaterial.new()
	mat.shader = FOLIAGE
	mat.set_shader_parameter("snowy", 0.6)
	var mi := MeshInstance3D.new()
	mi.name = "pine_leaves"
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)
	_foliage.append([mi, mat, "pine"])


## 守塔人的石头房子：蓝门蓝窗，红瓦，屋檐底下晾着网
func _house() -> void:
	var x0 := 25.2
	var x1 := 31.4
	wall("granite", x0, x1, 0.0, 2.7, -3.1, 0.3, [Rect2(27.3, 0.0, 1.0, 2.05), Rect2(25.9, 0.95, 0.9, 0.95), Rect2(29.1, 0.95, 1.4, 0.95)])
	bx("granite", x0, x0 + 0.3, 0.0, 2.7, -5.2, -3.1)
	bx("granite", x1 - 0.3, x1, 0.0, 2.7, -5.2, -3.1)
	b(x0 + 0.3, x1 - 0.3, 0.0, 2.7, -5.0, -4.9, Color("#e6d6b4"))
	b(x0, x1, -0.02, 0.0, -5.0, -3.1, WOOD_L)
	bc("tiles", Vector3((x0 + x1) / 2.0, 3.12, -3.55), Vector3(x1 - x0 + 0.7, 0.12, 2.1), 0.0, 0.46)
	b(x0 - 0.35, x1 + 0.35, 2.66, 2.76, -2.68, -2.58, WOOD)
	b(30.2, 30.8, 3.0, 4.3, -4.2, -3.7, WHITE.darkened(0.08))
	b(30.12, 30.88, 4.3, 4.4, -4.28, -3.62, TILE)
	puff(Vector3(30.5, 4.5, -3.95), 4, 1.6, 0.5)
	b(27.3, 28.3, 0.0, 2.05, -3.30, -3.24, BLUE)
	for y: float in [0.25, 1.15]:
		b(27.42, 28.18, y, y + 0.72, -3.24, -3.22, BLUE.lightened(0.12))
	ell(Vector3(28.14, 1.05, -3.2), Vector3(0.035, 0.035, 0.03), BRASS, 8, 5)
	for w: Array in [[25.9, 26.8], [29.1, 30.5]]:
		var m := (float(w[0]) + float(w[1])) / 2.0
		bx("glow", w[0], w[1], 0.95, 1.90, -3.34, -3.30, Color("#ffd490"))
		for v: float in [float(w[0]), m - 0.025, float(w[1]) - 0.05]:
			b(v, v + 0.05, 0.95, 1.90, -3.28, -3.22, WHITE)
		for v: float in [0.95, 1.40, 1.85]:
			b(w[0], w[1], v, v + 0.05, -3.28, -3.22, WHITE)
		for s: Array in [[float(w[0]) - 0.36, float(w[0]) - 0.03], [float(w[1]) + 0.03, float(w[1]) + 0.36]]:
			b(s[0], s[1], 0.92, 1.93, -3.09, -3.05, BLUE)
			for k in 5:
				b(float(s[0]) + 0.04, float(s[1]) - 0.04, 1.0 + k * 0.18, 1.12 + k * 0.18, -3.05, -3.035, BLUE.lightened(0.14))
		b(float(w[0]) - 0.05, float(w[1]) + 0.05, 0.72, 0.92, -3.08, -2.86, WOOD_L)      # 窗台上的花槽
		for k in int((float(w[1]) - float(w[0])) / 0.16):
			ell(Vector3(float(w[0]) + 0.08 + k * 0.16, 0.98, -2.96), Vector3(0.09, 0.08, 0.08), Color(["#d8443c", "#f3a6c0", "#f6d34c"][k % 3]), 7, 5)
	# 晾网：两根杆子当中搭一张，挂着几个浮子
	for x: float in [31.9, 34.0]:
		rod([Vector3(x, 0, -2.6), Vector3(x, 2.1, -2.6)], 0.045, WOOD_D, 6)
	rod([Vector3(31.9, 2.05, -2.6), Vector3(32.95, 1.95, -2.6), Vector3(34.0, 2.05, -2.6)], 0.02, ROPE, 4)
	for i in 9:
		var nx := 32.0 + i * 0.24
		rod([Vector3(nx, 1.99, -2.6), Vector3(nx + 0.12 * sin(i * 1.7), 0.55 + 0.18 * sin(i * 0.9), -2.56)], 0.007, Color("#5f8f8a"), 3)
	for j in 6:
		rod([Vector3(32.0, 1.8 - j * 0.2, -2.58), Vector3(32.95, 1.72 - j * 0.2, -2.56), Vector3(33.95, 1.8 - j * 0.2, -2.58)], 0.007, Color("#5f8f8a"), 3)
	for i in 6:
		ell(Vector3(32.1 + i * 0.36, 1.98, -2.57), Vector3(0.06, 0.05, 0.05), Color("#e07a34"), 8, 5)
	prop("bucket_wood", Vector3(29.0, 0.0, -2.62), 0.4)
	prop("thermos_old", Vector3(26.95, 0.0, -2.72), 0.0)
	bench(29.35, 30.85, -2.35, 0.42, WOOD_L, 0.32)


## 船壳：两头翘的一条，rows = [x, 舷高, 半宽]
func _hull_of(rows: Array, side: Color, deck: Color, deck_y: float, foot := -0.5) -> void:
	var st := _tool("c")
	for i in rows.size() - 1:
		var p: Array = rows[i]
		var q: Array = rows[i + 1]
		for s: float in [-1.0, 1.0]:
			var a := Vector3(p[0], p[1], s * p[2])
			var c := Vector3(q[0], q[1], s * q[2])
			var d := Vector3(q[0] * 0.93, foot, s * q[2] * 0.6)
			var e := Vector3(p[0] * 0.93, foot, s * p[2] * 0.6)
			var n := Vector3(0, -0.2, s).normalized()
			for t: Array in [[a, c, d], [a, d, e]]:
				_tri(st, t[0], t[1], t[2], n, side)
				_tri(st, t[0], t[2], t[1], n, side)
			rod([a, c], 0.05, WHITE, 5)
		_tri(st, Vector3(p[0], deck_y, -p[2] * 0.95), Vector3(q[0], deck_y, -q[2] * 0.95), Vector3(q[0], deck_y, q[2] * 0.95), Vector3.UP, deck)
		_tri(st, Vector3(p[0], deck_y, -p[2] * 0.95), Vector3(q[0], deck_y, q[2] * 0.95), Vector3(p[0], deck_y, p[2] * 0.95), Vector3.UP, deck)


## 来时坐的那条渡船
func _ferry() -> void:
	_hull_of([[-3.1, 0.95, 0.75], [-2.4, 0.80, 0.98], [0.0, 0.72, 1.05], [1.8, 0.86, 0.95], [2.9, 1.12, 0.55], [3.6, 1.40, 0.06]], Color("#2f7f96"), DECK, 0.55)
	b(-1.9, 0.7, 0.55, 1.85, -0.72, 0.72, WHITE)
	for x: float in [-1.7, -0.85, 0.0]:
		bx("glow", x, x + 0.6, 1.10, 1.60, 0.71, 0.75, Color("#ffd490"))
	b(-2.1, 0.95, 1.85, 1.95, -0.9, 0.9, Color("#b4563f"))
	rod([Vector3(-0.3, 1.95, 0), Vector3(-0.3, 3.3, 0)], 0.04, WHITE, 6)
	prism([Vector2(-0.3, 3.25), Vector2(-1.0, 3.05), Vector2(-0.3, 2.85)], -0.01, 0.01, RED)
	for x: float in [-1.4, 0.6, 1.8]:
		_tyre(Vector3(x, 0.35, 1.06))


func _tyre(at: Vector3) -> void:
	var pts: Array = []
	for i in 13:
		pts.append(at + Vector3(cos(TAU * i / 12.0) * 0.2, sin(TAU * i / 12.0) * 0.2, 0))
	rod(pts, 0.07, BLACK, 5)


## 远处慢慢走的一条机帆船，帆是赭红的
func _junk() -> void:
	_hull_of([[-4.6, 2.2, 0.9], [-3.4, 1.3, 1.4], [0.0, 1.0, 1.5], [3.0, 1.4, 1.2], [4.8, 2.3, 0.2]], Color("#5a3f34"), DECK, 0.9)
	for m: Array in [[-1.6, 6.4, 2.5], [1.6, 7.6, 3.0]]:
		rod([Vector3(m[0], 0.8, 0), Vector3(m[0], m[1], 0)], 0.10, WOOD_D, 5)
		for k in 4:
			var y0 := 1.7 + k * (float(m[1]) - 2.0) / 4.0
			var y1 := 1.7 + (k + 1) * (float(m[1]) - 2.0) / 4.0
			var w: float = m[2]
			prism([Vector2(float(m[0]) - w * 0.35, y0), Vector2(float(m[0]) + w * (0.72 + 0.05 * k), y0), Vector2(float(m[0]) + w * (0.76 + 0.05 * k), y1 - 0.08), Vector2(float(m[0]) - w * 0.33, y1 - 0.08)], -0.03, 0.03, Color("#b8553a").lightened(0.05 * (k % 2)))


## 坡上的草和花：路、院子、房子那几块空着
func _meadow() -> void:
	var clear := func(x: float, z: float) -> bool:
		return x < 7.0 or (x > 16.7 and x < 25.0 and z > -3.7) or (x > 25.0 and x < 34.4) or (x > 11.2 and x < 15.9 and z > -2.75)
	var spots: Array = []
	var z := -1.35
	while z > -5.1:
		var x := 6.8
		while x < 44.0:
			var p := Vector3(x + _rng.randf_range(-0.3, 0.3), -0.02, z + _rng.randf_range(-0.12, 0.12))
			if not clear.call(p.x, p.z):
				spots.append([p, _rng.randf(), _rng.randf_range(0.75, 1.15)])
			x += 0.62
		z -= 0.42
	for i in 210:      # 跟前草坡的边上，矮矮的一溜
		var e := Vector3(7.0 + i * 0.18 + _rng.randf_range(-0.1, 0.1), -0.10, 1.16 + _rng.randf_range(-0.10, 0.16))
		spots.append([e, _rng.randf(), _rng.randf_range(0.42, 0.62)])
	_grass = spread("grass", spots, Vector2(1.25, 1.0))
	(_grass.material_override as ShaderMaterial).set_shader_parameter("kind", 3)
	var blooms: Array = []
	for i in 420:
		var c := Vector2(8.2 + (i % 7) * 1.55, -2.1 - float((i * 5) % 7) * 0.42)
		if i % 7 > 4:
			c = Vector2(36.0 + (i % 3) * 1.8, -2.4)
		var p := Vector3(c.x + _rng.randfn(0.0, 0.8), 0.0, clampf(c.y + _rng.randfn(0.0, 0.5), -5.0, -1.5))
		if i % 9 == 0:
			p = Vector3(7.2 + _rng.randf() * 38.0, -0.12, 1.2 + _rng.randf_range(-0.1, 0.1))
			blooms.append([p, _rng.randf(), _rng.randf_range(0.6, 0.8)])
		elif not clear.call(p.x, p.z):
			blooms.append([p, _rng.randf(), _rng.randf_range(0.8, 1.2)])
	_bloom = spread("blooms", blooms, Vector2.ONE)
	(_bloom.material_override as ShaderMaterial).set_shader_parameter("kind", 2)


func _lamps() -> void:
	for k: Array in [[2.8, 1.0], [9.4, 0.95], [15.4, 0.95], [21.4, 1.0]]:
		_flood(Vector3(k[0], 2.5, 0.45), Color(1.0, 0.90, 0.80), 6.4, float(k[1]) * 0.66)
	_flood(Vector3(28.0, 2.3, -0.4), Color(1.0, 0.82, 0.60), 6.2, 0.95)


# ---------------------------------------------------------------- 换季、天光、每帧

func set_season(season: String) -> void:
	super.set_season(season)
	var s: Dictionary = SEASONS[season]
	for i in 3:
		_land.set_shader_parameter(["leaf_a", "leaf_b", "leaf_c"][i], Color(str(s.hill[i])))
	_land.set_shader_parameter("bloom_k", 0.0)
	(_mat("lawn") as ShaderMaterial).set_shader_parameter("col_a", Color(str(s.lawn)))
	_water_mat.set_shader_parameter("deep", Color(str(s.sea)))
	var g: ShaderMaterial = _grass.material_override
	g.set_shader_parameter("stem", Color(str(s.stem)))
	g.set_shader_parameter("tall", float(s.tall))
	for i in 4:
		g.set_shader_parameter("c%d" % i, Color(str(s.tips[i])))
	var bl: Array = s.bloom
	_bloom.visible = not bl.is_empty()
	if not bl.is_empty():
		var m: ShaderMaterial = _bloom.material_override
		m.set_shader_parameter("stem", Color(str(s.stem)))
		m.set_shader_parameter("tall", 0.38)
		for i in 4:
			m.set_shader_parameter("c%d" % i, Color(str(bl[i])))


func air(st: Node) -> void:
	super.air(st)
	var shade: Color = st.env.ambient_light_color
	var sun: Color = st.sun.light_color
	var e: float = st.sun.light_energy
	var gray := 1.0 if st.weather in ["rain", "snow", "cloudy"] else 0.0
	_surf_mat.set_shader_parameter("key", Color(minf(shade.r + sun.r * e, 1.0), minf(shade.g + sun.g * e, 1.0), minf(shade.b + sun.b * e, 1.0)))
	_surf_mat.set_shader_parameter("shade", shade)
	_surf_mat.set_shader_parameter("rough", 1.0 + 0.7 * gray)
	_ray_mat.set_shader_parameter("k", 1.0 + 0.6 * gray)


func tick(delta: float, cam_x: float) -> void:
	super.tick(delta, cam_x)
	_clk += delta
	_rays.rotation.y = 0.45 + _clk * TURN
	# 光正对着镜头的那一下：四道里离得最近的那道偏多少
	var to := atan2(-(6.5 - _rays.position.z), cam_x - _rays.position.x)
	var off := absf(wrapf(_rays.rotation.y - to, -PI / 4.0, PI / 4.0))
	var night := stage.night as float if stage != null and "night" in stage else 0.0
	_wink_mat.set_shader_parameter("on", clampf((night - 0.3) * 1.8, 0.0, 1.0) * (0.55 + 1.6 * exp(-off * off * 60.0)))
	_boat.position.y = SEA + 0.05 * sin(_clk * 0.9)
	_boat.rotation.x = 0.03 * sin(_clk * 0.7)
	_ship.position.x = -34.0 + fposmod(28.0 + _clk * 0.35, 110.0)
	if stage != null and "sky" in stage and stage.sky != null:
		Sky3D.pour(_water_mat, stage.sky)
