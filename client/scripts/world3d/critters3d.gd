extends Node3D
## 场景里自己会动的小东西（docs/STAGE3D.md）：麻雀、蝴蝶、萤火虫、一团团的热气，天上盘着的鸽群和海鸥，水边的蜻蜓，春天的沙燕风筝，对岸路上来回的车，冬天夜里远处的烟花，灯塔转着的光。
## 搭图的脚本用 set3d 的 sparrows / butterflies / fireflies / steam / pigeons / gulls / dragonflies / sand_kite / traffic / fireworks / beacon 摆。
## 麻雀在地上蹦、啄，人走近一米就一哄而飞，过一阵没人了再落回来；下雨和夜里不出来。
## 只有看得见（镜头十米以内）的才动，隔着图的、藏着的图里的都停着。

const SCARE := 1.05        ## 人离这群多近就飞（米，按 x 算）
const CLEAR := 2.4         ## 人走开多远才敢回来
const AWAY := Vector2(9.0, 16.0)  ## 飞走以后隔多少秒回来
const NEAR := 10.0
const FAR_KINDS := {"pigeon": 26.0, "gull": 26.0, "kite": 20.0, "traffic": 60.0, "firework": 60.0, "beacon": 60.0}  ## 在远处天上的，镜头隔得远也看得见
const SPARKS := 54         ## 一朵烟花几瓣：外圈 32、里圈 22
const FIREWORK_COLS := [[Color("#ffd76a"), Color("#ff6f5e")], [Color("#ff8fa8"), Color("#fff1c9")], [Color("#8fe0c8"), Color("#ffd76a")], [Color("#fff1c9"), Color("#6fb6ff")]]
const FLOCK_COLS := {  ## 身子、翅膀、翅膀尖
	"pigeon": [Color("#e4e2de"), Color("#b9bcc6"), Color("#474453")],
	"gull": [Color("#fbf8f0"), Color("#d5dbe2"), Color("#34303c")],
}

enum { GROUND, UP, GONE, DOWN }

static var _body: ArrayMesh = null
static var _wing: ArrayMesh = null

var kind := "sparrow"
var n := 4
var spread := 0.9
var vintage := false            ## 对岸的车：八九十年代的（面包车、黄面的）还是后来的（小轿车）
var old_cars := [Color("#e8b632"), Color("#e8b632"), Color("#d9d4c6"), Color("#8e2f2a"), Color("#e8b632")]
var new_cars := [Color("#e6e6e2"), Color("#b8433a"), Color("#3a4652"), Color("#3f78a8"), Color("#c9ccd0"), Color("#5a6b52")]
var bus_cols := [Color("#b8433a"), Color("#2e8b7a"), Color("#3f78a8")]
var foot := Vector3(-2.0, -6.0, 0.0)  ## 风筝线的那一头（相对风筝）
var stage = null                ## Stage3D；null（标题页、单测）时没有人会吓着它
var mat: Material = null        ## 认顶点色的料
var _rng := RandomNumberGenerator.new()
var _items: Array = []
var _state := GROUND
var _t := 0.0
var _swarm: MultiMeshInstance3D = null
var _parts: Array[MultiMeshInstance3D] = []  ## 鸽群：身子、左翅、右翅，各画一次
var _wait := 0.0
var _seen := false
var _off := false               ## 这会儿不该出来（夜里、下雨、不是季节）


func _ready() -> void:
	_rng.seed = hash(position) + n
	match kind:
		"sparrow": _build_sparrows()
		"butterfly": _build_butterflies()
		"steam": _build_steam()
		"firefly": _build_fireflies()
		"pigeon", "gull": _build_flock()
		"dragonfly": _build_dragonflies()
		"kite": _build_kite()
		"traffic": _build_traffic()
		"firework": _build_fireworks()
		"beacon": _build_beacon()


# ---------------------------------------------------------------- 搭

static func _blob(st: SurfaceTool, c: Vector3, r: Vector3, col: Color, seg := 7, rings := 5) -> void:
	for j in rings:
		var a := PI * float(j) / float(rings)
		var b := PI * float(j + 1) / float(rings)
		for i in seg:
			var p := TAU * float(i) / float(seg)
			var q := TAU * float(i + 1) / float(seg)
			var v := [Vector3(sin(a) * cos(p), cos(a), sin(a) * sin(p)), Vector3(sin(a) * cos(q), cos(a), sin(a) * sin(q)),
				Vector3(sin(b) * cos(q), cos(b), sin(b) * sin(q)), Vector3(sin(b) * cos(p), cos(b), sin(b) * sin(p))]
			for k in [0, 2, 1, 0, 3, 2]:  # 外表面顺时针
				var u: Vector3 = v[k]
				st.set_color(col)
				st.set_normal(Vector3(u.x / r.x, u.y / r.y, u.z / r.z).normalized())
				st.set_uv(Vector2.ZERO)
				st.add_vertex(c + u * r)


## 麻雀朝 +X：棕背、浅肚皮、栗色的头顶、黑围嘴。比真的大一圈，远了也看得出是只鸟
static func _sparrow_mesh() -> ArrayMesh:
	if _body == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_blob(st, Vector3(0.0, 0.085, 0.0), Vector3(0.082, 0.056, 0.055), Color("#8a5f3c"))
		_blob(st, Vector3(0.014, 0.070, 0.0), Vector3(0.068, 0.046, 0.051), Color("#e6d8bd"))
		_blob(st, Vector3(0.072, 0.132, 0.0), Vector3(0.042, 0.040, 0.040), Color("#e6d8bd"))
		_blob(st, Vector3(0.066, 0.146, 0.0), Vector3(0.043, 0.032, 0.041), Color("#6e3b24"))
		_blob(st, Vector3(0.090, 0.112, 0.0), Vector3(0.022, 0.018, 0.022), Color("#26212b"))
		_blob(st, Vector3(0.118, 0.130, 0.0), Vector3(0.020, 0.008, 0.009), Color("#26212b"), 5, 4)
		_blob(st, Vector3(-0.108, 0.094, 0.0), Vector3(0.058, 0.009, 0.020), Color("#4d3423"), 6, 4)
		for s in [-1.0, 1.0]:
			_blob(st, Vector3(-0.018, 0.092, s * 0.047), Vector3(0.066, 0.034, 0.014), Color("#5e3f28"))
			_blob(st, Vector3(0.092, 0.140, s * 0.034), Vector3(0.008, 0.009, 0.006), Color("#14121a"), 5, 4)
			_blob(st, Vector3(0.012, 0.016, s * 0.020), Vector3(0.007, 0.022, 0.006), Color("#c98a5a"), 4, 4)
		_body = st.commit()
	return _body


static func _wing_mesh() -> ArrayMesh:
	if _wing == null:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_blob(st, Vector3(-0.012, 0.0, 0.075), Vector3(0.042, 0.006, 0.080), Color("#5e3f28"), 7, 4)
		_wing = st.commit()
	return _wing


func _mesh(m: Mesh, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi


func _build_sparrows() -> void:
	for i in n:
		var root := Node3D.new()
		add_child(root)
		_mesh(_sparrow_mesh(), root).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
		var wings: Array = []
		for s in [-1.0, 1.0]:
			var w := _mesh(_wing_mesh(), root)
			w.position = Vector3(0.0, 0.11, s * 0.03)
			w.scale = Vector3(1.0, 1.0, s)
			w.visible = false
			wings.append(w)
		var home := Vector3((float(i) + 0.5) / n * 2.0 - 1.0, 0.0, 0.0) * spread + Vector3(_rng.randf_range(-0.15, 0.15), 0.0, _rng.randf_range(-0.22, 0.22))
		root.position = home
		root.scale = Vector3.ONE * _rng.randf_range(0.95, 1.12)
		var yaw := 0.0 if _rng.randf() < 0.5 else PI
		root.rotation.y = yaw
		_items.append({"n": root, "w": wings, "home": home, "yaw": yaw, "next": _rng.randf() * 1.5, "act": "", "u": 0.0,
			"from": home, "to": home, "lag": _rng.randf() * 0.22, "sky": Vector3.ZERO})


func _build_butterflies() -> void:
	var cols := [Color("#f2c84b"), Color("#f6f1e6"), Color("#e88aa6"), Color("#8fb4e8")]
	for i in n:
		var root := Node3D.new()
		add_child(root)
		var wings: Array = []
		for s in [-1.0, 1.0]:
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			var c: Color = cols[i % cols.size()]
			# 上翅大、下翅小，边上一圈墨
			for part in [[1.0, Color("#26212b"), 0.0], [0.76, c, 0.003], [0.76, c, -0.003]]:
				var k: float = part[0]
				for fan in [[Vector3.ZERO, Vector3(0.058, 0, 0.028), Vector3(0.076, 0, 0.074), Vector3(0.048, 0, 0.102), Vector3(0.006, 0, 0.080), Vector3(-0.010, 0, 0.044)],
						[Vector3.ZERO, Vector3(-0.010, 0, 0.046), Vector3(-0.046, 0, 0.072), Vector3(-0.066, 0, 0.046), Vector3(-0.046, 0, 0.010)]]:
					for j in range(1, fan.size() - 1):
						for v in [fan[0], fan[j], fan[j + 1]]:
							st.set_color(part[1])
							st.set_normal(Vector3.UP)
							st.add_vertex(Vector3(v.x * k, part[2], v.z * k * s))
			var w := _mesh(st.commit(), root)
			w.material_override = _flat(Color.WHITE)
			wings.append(w)
		root.scale = Vector3.ONE * 1.5
		_items.append({"n": root, "w": wings, "ph": _rng.randf() * TAU, "sp": _rng.randf_range(0.7, 1.1)})


## 热气：几个纸剪的圆团往上飘，越飘越大、到头收没了。半透，边是硬的
func _build_steam() -> void:
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 12
	ball.rings = 6
	for i in n:
		var mi := _mesh(ball, self)
		mi.material_override = _flat(Color(0.93, 0.92, 0.91, 0.55))
		_items.append({"n": mi, "ph": float(i) / n, "x": _rng.randf_range(-0.5, 0.5)})


## 萤火虫：一群一次画完（MultiMesh）。芯是亮的一点，外头一圈淡的光，都是平的圆片
func _build_fireflies() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in [[0.060, Color(0.86, 0.96, 0.45, 0.28), 0.0], [0.020, Color(1.0, 0.98, 0.72, 1.0), 0.002]]:
		for i in 12:
			var a := TAU * float(i) / 12.0
			var b := TAU * float(i + 1) / 12.0
			for v in [Vector3.ZERO, Vector3(cos(b), sin(b), 0.0), Vector3(cos(a), sin(a), 0.0)]:
				st.set_color(ring[1])
				st.set_normal(Vector3.BACK)
				st.add_vertex(v * float(ring[0]) + Vector3(0.0, 0.0, ring[2]))
	var m := _flat(Color.WHITE)
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_swarm = MultiMeshInstance3D.new()
	_swarm.multimesh = MultiMesh.new()
	_swarm.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_swarm.multimesh.mesh = st.commit()
	_swarm.multimesh.instance_count = n
	_swarm.material_override = m
	_swarm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_swarm.custom_aabb = AABB(Vector3(-spread - 1.0, 0.0, -1.0), Vector3(spread * 2.0 + 2.0, 3.0, 2.0))
	_swarm.visible = false
	add_child(_swarm)
	for i in n:
		_items.append({"at": Vector3(_rng.randf_range(-spread, spread), _rng.randf_range(0.35, 1.9), _rng.randf_range(-0.6, 0.4)),
			"ph": _rng.randf() * TAU, "sp": _rng.randf_range(0.6, 1.1)})


func _multi(mesh: Mesh, box: AABB) -> MultiMeshInstance3D:
	var mi := MultiMeshInstance3D.new()
	mi.multimesh = MultiMesh.new()
	mi.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	mi.multimesh.mesh = mesh
	mi.multimesh.instance_count = n
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	mi.custom_aabb = box
	add_child(mi)
	return mi


## 平的一片，两面都看得见。pts 在 XY 或 XZ 面上，按扇形铺
static func _sheet(st: SurfaceTool, pts: Array, col: Color, up: Vector3) -> void:
	for j in range(1, pts.size() - 1):
		for v in [pts[0], pts[j], pts[j + 1], pts[0], pts[j + 1], pts[j]]:
			st.set_color(col)
			st.set_normal(up)
			st.set_uv(Vector2.ZERO)
			st.add_vertex(v)


## 天上盘着的一群：鸽子一圈一圈地绕，海鸥散一点、扇得慢。朝 +X，一群三次画完
func _build_flock() -> void:
	var cols: Array = FLOCK_COLS[kind]
	var body := SurfaceTool.new()
	body.begin(Mesh.PRIMITIVE_TRIANGLES)
	_blob(body, Vector3.ZERO, Vector3(0.17, 0.065, 0.060), cols[0], 7, 5)
	_blob(body, Vector3(0.165, 0.035, 0.0), Vector3(0.055, 0.045, 0.042), cols[0] if kind == "gull" else Color("#6d7486"), 6, 4)
	_blob(body, Vector3(0.228, 0.030, 0.0), Vector3(0.028, 0.011, 0.011), Color("#d98b3a") if kind == "gull" else cols[2], 5, 3)
	_sheet(body, [Vector3(-0.12, 0.01, 0.0), Vector3(-0.31, 0.01, 0.075), Vector3(-0.33, 0.01, 0.0), Vector3(-0.31, 0.01, -0.075)], cols[1], Vector3.UP)
	var long := 1.45 if kind == "gull" else 1.0
	var wing := SurfaceTool.new()
	wing.begin(Mesh.PRIMITIVE_TRIANGLES)
	_sheet(wing, [Vector3(0.10, 0, 0.0), Vector3(0.12, 0, 0.16 * long), Vector3(-0.04, 0, 0.20 * long), Vector3(-0.10, 0, 0.0)], cols[1], Vector3.UP)
	_sheet(wing, [Vector3(0.12, 0, 0.16 * long), Vector3(0.0, 0, 0.40 * long), Vector3(-0.06, 0, 0.37 * long), Vector3(-0.04, 0, 0.20 * long)], cols[2], Vector3.UP)
	var box := AABB(Vector3(-spread - 3.0, -2.5, -5.0), Vector3(spread * 2.0 + 6.0, 5.0, 10.0))
	var wm := wing.commit()
	_parts = [_multi(body.commit(), box), _multi(wm, box), _multi(wm, box)]
	for i in n:
		_items.append({"lag": _rng.randf_range(0.0, 0.62 if kind == "pigeon" else TAU), "off": Vector3(_rng.randf_range(-1.1, 1.1), _rng.randf_range(-0.75, 0.75), _rng.randf_range(-1.2, 1.2)),
			"ph": _rng.randf() * TAU, "size": _rng.randf_range(1.25, 1.55)})


## 蜻蜓：停一停、窜一下
func _build_dragonflies() -> void:
	var cols := [Color("#c8402e"), Color("#2f7f8f"), Color("#c98a2a")]
	for i in n:
		var root := Node3D.new()
		add_child(root)
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var c: Color = cols[i % cols.size()]
		_blob(st, Vector3(-0.075, 0.0, 0.0), Vector3(0.095, 0.007, 0.007), c, 5, 4)
		_blob(st, Vector3(0.028, 0.004, 0.0), Vector3(0.028, 0.014, 0.012), c.darkened(0.25), 6, 4)
		_blob(st, Vector3(0.062, 0.006, 0.0), Vector3(0.014, 0.014, 0.018), Color("#26212b"), 6, 4)
		_mesh(st.commit(), root)
		var wings: Array = []
		for s in [-1.0, 1.0]:
			var w := SurfaceTool.new()
			w.begin(Mesh.PRIMITIVE_TRIANGLES)
			for x in [0.036, 0.004]:
				_sheet(w, [Vector3(x, 0, 0.008 * s), Vector3(x + 0.016, 0, 0.075 * s), Vector3(x + 0.008, 0, 0.122 * s), Vector3(x - 0.012, 0, 0.110 * s), Vector3(x - 0.016, 0, 0.05 * s)], Color(0.90, 0.95, 0.97, 0.62), Vector3.UP)
			var wi := _mesh(w.commit(), root)
			var m := _flat(Color.WHITE)
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
			wi.material_override = m
			wi.position.y = 0.014
			wings.append(wi)
		root.scale = Vector3.ONE * 2.0  # 比真的大一倍，不然远了只剩一根线
		_items.append({"n": root, "w": wings, "from": Vector3.ZERO, "to": Vector3(_rng.randf_range(-spread, spread), _rng.randf_range(0.6, 1.5), _rng.randf_range(-0.3, 0.3)),
			"u": 1.0, "next": _rng.randf() * 1.6, "yaw": 0.0, "ph": _rng.randf() * TAU})


## 沙燕风筝（天津风筝魏扎的那种）：两只大膀子、剪刀尾，底下一根线牵到 foot。n 是花色
func _build_kite() -> void:
	var main: Color = [Color("#d8433a"), Color("#2f6fae"), Color("#2e8b7a")][n % 3]
	var ink := Color("#26212b")
	var paper := Color("#f7f0de")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var face := Vector3.BACK
	for s in [-1.0, 1.0]:
		# 膀子：墨边、纸底、一块颜色、膀尖一道
		_sheet(st, [Vector3(0, 0.20, 0), Vector3(s * 0.34, 0.33, 0), Vector3(s * 0.80, 0.20, 0), Vector3(s * 0.86, 0.02, 0), Vector3(s * 0.40, -0.06, 0), Vector3(0, -0.12, 0)], ink, face)
		_sheet(st, [Vector3(0, 0.17, 0.01), Vector3(s * 0.34, 0.29, 0.01), Vector3(s * 0.77, 0.17, 0.01), Vector3(s * 0.81, 0.04, 0.01), Vector3(s * 0.40, -0.03, 0.01), Vector3(0, -0.08, 0.01)], paper, face)
		_sheet(st, [Vector3(s * 0.10, 0.17, 0.02), Vector3(s * 0.35, 0.25, 0.02), Vector3(s * 0.58, 0.19, 0.02), Vector3(s * 0.60, 0.05, 0.02), Vector3(s * 0.38, 0.0, 0.02), Vector3(s * 0.12, 0.0, 0.02)], main, face)
		_sheet(st, [Vector3(s * 0.66, 0.19, 0.02), Vector3(s * 0.77, 0.16, 0.02), Vector3(s * 0.80, 0.04, 0.02), Vector3(s * 0.68, 0.02, 0.02)], ink, face)
		_sheet(st, [Vector3(s * 0.30, 0.17, 0.03), Vector3(s * 0.40, 0.17, 0.03), Vector3(s * 0.43, 0.10, 0.03), Vector3(s * 0.35, 0.05, 0.03), Vector3(s * 0.27, 0.10, 0.03)], Color("#f2c84b"), face)
		# 剪刀尾
		_sheet(st, [Vector3(0, -0.30, 0), Vector3(s * 0.10, -0.28, 0), Vector3(s * 0.40, -0.80, 0), Vector3(s * 0.20, -0.82, 0)], ink, face)
		_sheet(st, [Vector3(s * 0.03, -0.32, 0.01), Vector3(s * 0.09, -0.31, 0.01), Vector3(s * 0.345, -0.775, 0.01), Vector3(s * 0.215, -0.785, 0.01)], main, face)
	# 身子和脑袋
	_sheet(st, [Vector3(-0.13, 0.20, 0.03), Vector3(0.13, 0.20, 0.03), Vector3(0.11, -0.22, 0.03), Vector3(0.0, -0.36, 0.03), Vector3(-0.11, -0.22, 0.03)], ink, face)
	_sheet(st, [Vector3(-0.09, 0.12, 0.04), Vector3(0.09, 0.12, 0.04), Vector3(0.07, -0.20, 0.04), Vector3(0.0, -0.30, 0.04), Vector3(-0.07, -0.20, 0.04)], paper, face)
	_sheet(st, [Vector3(-0.15, 0.24, 0.05), Vector3(-0.10, 0.37, 0.05), Vector3(0.0, 0.41, 0.05), Vector3(0.10, 0.37, 0.05), Vector3(0.15, 0.24, 0.05), Vector3(0.0, 0.14, 0.05)], ink, face)
	for s in [-1.0, 1.0]:
		_sheet(st, [Vector3(s * 0.025, 0.25, 0.06), Vector3(s * 0.05, 0.32, 0.06), Vector3(s * 0.10, 0.31, 0.06), Vector3(s * 0.11, 0.25, 0.06)], paper, face)
	var root := Node3D.new()
	add_child(root)
	_mesh(st.commit(), root)
	var line := SurfaceTool.new()
	line.begin(Mesh.PRIMITIVE_TRIANGLES)
	_sheet(line, [Vector3(-0.012, 0, 0), Vector3(0.012, 0, 0), Vector3(0.012, -1, 0), Vector3(-0.012, -1, 0)], Color("#e9e0cc"), face)
	var string := _mesh(line.commit(), self)
	_items.append({"n": root, "line": string, "ph": _rng.randf() * TAU})


## 冬天夜里远处的烟花：n 个炮位轮流放，每一朵是一圈剪纸样的长瓣，散开、往下坠、收没
func _build_fireworks() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_sheet(st, [Vector3(-0.5, 0, 0), Vector3(0.18, 0.13, 0), Vector3(0.5, 0, 0), Vector3(0.18, -0.13, 0)], Color.WHITE, Vector3.BACK)
	_swarm = MultiMeshInstance3D.new()
	_swarm.multimesh = MultiMesh.new()
	_swarm.multimesh.transform_format = MultiMesh.TRANSFORM_3D
	_swarm.multimesh.use_colors = true
	_swarm.multimesh.mesh = st.commit()
	_swarm.multimesh.instance_count = n * SPARKS
	_swarm.material_override = _flat(Color.WHITE)
	_swarm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_swarm.custom_aabb = AABB(Vector3(-spread - 8.0, -14.0, -2.0), Vector3(spread * 2.0 + 16.0, 24.0, 4.0))
	add_child(_swarm)
	for i in n:
		_items.append({"ph": float(i) / n * 5.2, "gap": 5.2 + float(i) * 0.7, "round": -1, "at": Vector3.ZERO, "r": 3.0, "cols": FIREWORK_COLS[0]})


## 灯塔的光：左右各一道剪纸似的长三角，转到侧面就窄，转到正对镜头就在灯上闪一下。spread 是光有多长
func _build_beacon() -> void:
	for way in [1.0, -1.0]:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for lay in [[0.25, 1.0, 0.075, 0.24, 0.0], [0.16, 0.8, 0.034, 0.42, 0.05]]:  # 灯口半宽、多长、那头半宽、浓淡、前后
			var far: float = way * spread * float(lay[1])
			for v in [[0.0, 1.0], [far, 1.0], [far, -1.0], [0.0, 1.0], [far, -1.0], [0.0, -1.0]]:
				var tip: bool = v[0] != 0.0
				st.set_color(Color(1.0, 0.93, 0.70, 0.0 if tip else float(lay[3])))  # 越远越淡，那头收没
				st.set_normal(Vector3.BACK)
				st.add_vertex(Vector3(v[0], float(v[1]) * (spread * float(lay[2]) if tip else float(lay[0])), lay[4]))
		var m := _mesh(st.commit(), self)
		m.material_override = _flat(Color.WHITE)
		(m.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_items.append({"n": m})
	var flash := SurfaceTool.new()
	flash.begin(Mesh.PRIMITIVE_TRIANGLES)
	_sheet(flash, _disc(1.0), Color(1.0, 0.95, 0.78, 0.9), Vector3.BACK)
	var f := _mesh(flash.commit(), self)
	f.material_override = _flat(Color.WHITE)
	(f.material_override as StandardMaterial3D).transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	f.position.z = 0.8
	_items.append({"n": f})


static func _disc(r: float) -> Array:
	var out: Array = []
	for i in 14:
		out.append(Vector3(cos(TAU * i / 14.0) * r, sin(TAU * i / 14.0) * r, 0.02))
	return out


static func _box(st: SurfaceTool, a: Vector3, b: Vector3, col: Color, white := false) -> void:
	# white：这一块吃每辆车自己的颜色（实例色乘上去）
	var c := Color.WHITE if white else col
	var p := [Vector3(a.x, a.y, b.z), Vector3(b.x, a.y, b.z), Vector3(b.x, b.y, b.z), Vector3(a.x, b.y, b.z), Vector3(a.x, a.y, a.z), Vector3(b.x, a.y, a.z), Vector3(b.x, b.y, a.z), Vector3(a.x, b.y, a.z)]
	for f in [[0, 1, 2, 3, Vector3.BACK], [1, 5, 6, 2, Vector3.RIGHT], [4, 0, 3, 7, Vector3.LEFT], [3, 2, 6, 7, Vector3.UP], [5, 4, 7, 6, Vector3.FORWARD]]:
		for k in [0, 2, 1, 0, 3, 2]:
			st.set_color(c)
			st.set_normal(f[4])
			st.set_uv(Vector2.ZERO)
			st.add_vertex(p[f[k]])


## 对岸路上来回的车：远了只认个轮廓。小车一批、公交一批，车身颜色按实例给；夜里前头一团黄、后头一点红。
## n 是一共几辆（每四辆里一辆公交），spread 是路的半截长。黄面的多不多看年代，搭图的脚本自己分两批摆
func _build_traffic() -> void:
	var cols: Array = old_cars if vintage else new_cars
	var glass := Color("#2b3340")
	var dark := Color("#26212b")
	var car := SurfaceTool.new()
	car.begin(Mesh.PRIMITIVE_TRIANGLES)
	if vintage:  # 面包车
		_box(car, Vector3(-1.7, 0.35, -0.75), Vector3(1.75, 1.05, 0.75), dark, true)
		_box(car, Vector3(-1.7, 1.05, -0.70), Vector3(1.35, 1.85, 0.70), dark, true)
		_box(car, Vector3(-1.55, 1.12, -0.72), Vector3(1.15, 1.62, 0.72), glass)
	else:
		_box(car, Vector3(-2.1, 0.35, -0.85), Vector3(2.15, 0.95, 0.85), dark, true)
		_box(car, Vector3(-1.35, 0.95, -0.75), Vector3(1.0, 1.50, 0.75), glass)
		_box(car, Vector3(-1.1, 1.50, -0.72), Vector3(0.7, 1.58, 0.72), dark, true)
	var bus := SurfaceTool.new()
	bus.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(bus, Vector3(-4.6, 0.45, -1.1), Vector3(4.6, 1.35, 1.1), dark, true)
	_box(bus, Vector3(-4.6, 1.35, -1.1), Vector3(4.6, 2.90, 1.1), Color("#f4eee1"))
	for k in 6:
		_box(bus, Vector3(-4.35 + k * 1.45, 1.55, -1.13), Vector3(-3.15 + k * 1.45, 2.45, 1.13), glass)
	for w in [[car, 1.2, 0.36], [bus, 3.0, 0.48]]:
		for s in [-1.0, 1.0]:
			_blob(w[0], Vector3(s * float(w[1]), float(w[2]), 0.0), Vector3(w[2], w[2], 1.0 if w[0] == car else 1.25), dark, 8, 4)
	var lamp := SurfaceTool.new()
	lamp.begin(Mesh.PRIMITIVE_TRIANGLES)
	var pool: Array = []
	for i in 10:
		pool.append(Vector3(0.75 + 0.75 * cos(TAU * i / 10.0), 0.32 * sin(TAU * i / 10.0), 0.0))
	_sheet(lamp, pool, Color(1.0, 0.86, 0.52, 0.42), Vector3.BACK)
	_sheet(lamp, _disc(0.17), Color(1.0, 0.95, 0.76), Vector3.BACK)
	var tail := SurfaceTool.new()
	tail.begin(Mesh.PRIMITIVE_TRIANGLES)
	_sheet(tail, _disc(0.14), Color(0.92, 0.22, 0.16), Vector3.BACK)
	var lit := SurfaceTool.new()  # 夜里公交车一格一格亮着的窗
	lit.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k in 6:
		_box(lit, Vector3(-4.30 + k * 1.45, 1.60, -1.16), Vector3(-3.20 + k * 1.45, 2.40, 1.16), Color("#ffd98a"))
	var box := AABB(Vector3(-spread - 6.0, -0.5, -3.0), Vector3(spread * 2.0 + 12.0, 5.0, 6.0))
	for mesh in [car.commit(), bus.commit(), lamp.commit(), tail.commit(), lit.commit()]:
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = MultiMesh.new()
		mi.multimesh.transform_format = MultiMesh.TRANSFORM_3D
		mi.multimesh.use_colors = _parts.size() < 2
		mi.multimesh.mesh = mesh
		mi.material_override = mat
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		mi.custom_aabb = box
		add_child(mi)
		_parts.append(mi)
	var glow := _flat(Color.WHITE)
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	for k in [2, 3]:
		_parts[k].material_override = glow
		_parts[k].multimesh.instance_count = n
	_parts[4].material_override = _flat(Color.WHITE)
	var count := [0, 0]
	for i in n:
		var big := i % 4 == 0
		var way := 1.0 if i % 2 == 0 else -1.0
		_items.append({"bus": big, "slot": count[int(big)], "way": way, "at": (float(i) / n * 2.0 - 1.0) * spread + _rng.randf_range(-4.0, 4.0), "v": 4.6 if big else _rng.randf_range(5.6, 7.4)})
		count[int(big)] += 1
	_parts[0].multimesh.instance_count = count[0]
	_parts[1].multimesh.instance_count = count[1]
	_parts[4].multimesh.instance_count = count[1]
	for b in _items:
		_parts[int(b.bus)].multimesh.set_instance_color(b.slot, bus_cols[int(b.slot) % bus_cols.size()] if b.bus else cols[int(b.slot) % cols.size()])


static func _flat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = c == Color.WHITE
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.albedo_color = c
	if c.a < 1.0:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	return m


# ---------------------------------------------------------------- 动

func _process(delta: float) -> void:
	if not is_visible_in_tree():
		return
	if stage != null and stage.cam != null and absf(stage.cam.global_position.x - global_position.x) > float(FAR_KINDS.get(kind, NEAR)) + spread:
		return
	_t += delta
	_off = _should_hide()
	match kind:
		"sparrow": _tick_sparrows(delta)
		"butterfly": _tick_butterflies()
		"steam": _tick_steam()
		"firefly": _tick_fireflies()
		"pigeon", "gull": _tick_flock()
		"dragonfly": _tick_dragonflies(delta)
		"kite": _tick_kite()
		"traffic": _tick_traffic()
		"firework": _tick_fireworks()
		"beacon": _tick_beacon()


func _should_hide() -> bool:
	if stage == null or kind in ["steam", "traffic"]:
		return false
	if kind == "firefly":
		return stage.night < 0.5 or stage.weather == "rain" or stage.season != "summer"
	if kind == "beacon":
		return stage.night < 0.5
	if kind == "firework":
		return stage.night < 0.5 or stage.weather == "rain" or stage.season != "winter"
	if stage.night > 0.35 or stage.weather == "rain":
		return true
	match kind:
		"butterfly": return not stage.season in ["spring", "summer"]
		"dragonfly": return stage.season != "summer"
		"kite": return stage.season != "spring"
	return false


## 最近的人离这群多远（只按 x）
func _closest() -> float:
	var best := 99.0
	if stage == null:
		return best
	for f in stage.figures.values():
		if is_instance_valid(f) and f.visible:
			best = minf(best, absf(f.global_position.x - global_position.x) - spread)
	return best


func _tick_sparrows(delta: float) -> void:
	var gap := _closest()
	if not _seen:
		# 进图的时候已经是夜里、下着雨：压根没来过，不演一遍飞走
		_seen = true
		if _off:
			_state = GONE
			for b in _items:
				b.n.visible = false
	match _state:
		GROUND:
			if gap < SCARE or _off:
				_take_off(gap)
			else:
				for b in _items:
					_hop(b, delta)
		UP:
			_wait += delta
			if _fly(1.25, true):
				_state = GONE
				_wait = _rng.randf_range(AWAY.x, AWAY.y)
				for b in _items:
					b.n.visible = false
		GONE:
			_wait -= delta
			if _wait <= 0.0 and gap > CLEAR and not _off:
				_state = DOWN
				_wait = 0.0
				for b in _items:
					b.n.visible = true
					b.from = b.home
		DOWN:
			_wait += delta
			if gap < SCARE:
				_take_off(gap)
			elif _fly(1.6, false):
				_state = GROUND
				for b in _items:
					b.n.position = b.home
					b.n.rotation = Vector3(0.0, b.yaw, 0.0)
					b.act = ""
					b.next = _rng.randf_range(0.2, 1.4)
					for w in b.w:
						w.visible = false


func _take_off(_gap: float) -> void:
	_state = UP
	_wait = 0.0
	# 往人的反方向飞，斜着上去、越过墙头
	var away := 1.0
	if stage != null:
		for f in stage.figures.values():
			if is_instance_valid(f) and f.visible and absf(f.global_position.x - global_position.x) < spread + SCARE + 0.2:
				away = -1.0 if f.global_position.x > global_position.x else 1.0
	for b in _items:
		b.from = b.n.position
		b.sky = Vector3(away * _rng.randf_range(3.2, 5.6), _rng.randf_range(4.6, 6.2), _rng.randf_range(-1.6, 0.4))


## 飞：up 从地上往天上，否则从天上落回来。都到了回 true
func _fly(secs: float, up: bool) -> bool:
	var done := true
	for b in _items:
		var u := clampf((_wait - float(b.lag)) / secs, 0.0, 1.0)
		if u < 1.0:
			done = false
		var k := u if up else 1.0 - u
		var a: Vector3 = b.from
		var z: Vector3 = b.sky
		b.n.position = Vector3(lerpf(a.x, z.x, k), lerpf(a.y, z.y, pow(k, 0.8 if up else 1.5)), lerpf(a.z, z.z, k))
		var going: float = (z.x - a.x) * (1.0 if up else -1.0)
		b.n.rotation = Vector3(0.0, 0.0 if going > 0.0 else PI, 0.55 * (1.0 - k) if up else -0.15)
		var flap := sin((_t + float(b.lag)) * 46.0) * 0.95
		for i in 2:
			b.w[i].visible = u > 0.0
			b.w[i].rotation.x = flap * (1.0 if i == 0 else -1.0)
	return done


func _hop(b: Dictionary, delta: float) -> void:
	var node: Node3D = b.n
	if b.act == "":
		b.next -= delta
		if b.next > 0.0:
			return
		b.u = 0.0
		if _rng.randf() < 0.55:
			b.act = "peck"
		else:
			b.act = "hop"
			b.from = node.position
			var to: Vector3 = b.home + Vector3(_rng.randf_range(-0.28, 0.28), 0.0, _rng.randf_range(-0.16, 0.16))
			b.to = to
			b.yaw = 0.0 if to.x > node.position.x else PI
			node.rotation.y = b.yaw
		return
	b.u += delta * (3.4 if b.act == "peck" else 5.5)
	var u: float = minf(b.u, 1.0)
	if b.act == "peck":
		node.rotation.z = -absf(sin(u * TAU)) * 0.75
	else:
		node.position = (b.from as Vector3).lerp(b.to, u) + Vector3(0.0, sin(u * PI) * 0.07, 0.0)
	if u >= 1.0:
		b.act = ""
		node.rotation.z = 0.0
		b.next = _rng.randf_range(0.15, 1.7)


func _tick_butterflies() -> void:
	for b in _items:
		var node: Node3D = b.n
		node.visible = not _off
		if _off:
			continue
		var t: float = _t * float(b.sp) + float(b.ph)
		var p := Vector3(sin(t * 0.43) * spread + sin(t * 1.3) * 0.18, 0.72 + sin(t * 0.9) * 0.24 + sin(t * 3.1) * 0.05, sin(t * 0.61 + 1.0) * 0.3)
		var ahead := Vector3(cos(t * 0.43) * 0.43 * spread + cos(t * 1.3) * 0.23, 0.0, cos(t * 0.61 + 1.0) * 0.18)
		node.position = p
		node.rotation = Vector3(0.95, atan2(-ahead.z, ahead.x), 0.0)
		var flap := 0.95 * absf(sin(t * 8.5))
		b.w[0].rotation.x = flap
		b.w[1].rotation.x = -flap


## 一明一暗地飘：亮的时候大，暗下去就缩没了
func _tick_fireflies() -> void:
	_swarm.visible = not _off
	if _off:
		return
	for i in _items.size():
		var b: Dictionary = _items[i]
		var t: float = _t * float(b.sp) + float(b.ph)
		var glow := smoothstep(-0.35, 0.55, sin(t * 1.7))
		var p: Vector3 = b.at + Vector3(sin(t * 0.7) * 0.35, sin(t * 1.1 + 2.0) * 0.18, cos(t * 0.5) * 0.15)
		_swarm.multimesh.set_instance_transform(i, Transform3D(Basis.from_scale(Vector3.ONE * maxf(glow, 0.001)), p))


func _tick_steam() -> void:
	for b in _items:
		var u := fmod(_t * 0.28 + float(b.ph), 1.0)
		var node: Node3D = b.n
		node.position = Vector3(float(b.x) * 0.16 + sin(_t * 0.8 + float(b.ph) * 9.0) * 0.05 + u * 0.16, u * spread, 0.0)
		var r := smoothstep(0.0, 0.35, u) * (1.0 - smoothstep(0.62, 1.0, u)) * (0.17 + 0.20 * u)
		node.scale = Vector3(r * 1.25, r, r * 0.5) + Vector3.ONE * 0.0001


## 鸽群绕圈：整群跟着一个点走，拐弯时一齐侧过身子；扇一阵、滑一阵
func _tick_flock() -> void:
	for p in _parts:
		p.visible = not _off
	if _off:
		return
	var gull := kind == "gull"
	var w := 0.16 if gull else 0.42
	for i in _items.size():
		var b: Dictionary = _items[i]
		var a: float = _t * w - float(b.lag) + position.x
		var here := _orbit(a, b, gull)
		var ahead := _orbit(a + 0.05, b, gull) - here
		var yaw := atan2(-ahead.z, ahead.x)
		var bank := sin(a) * (0.35 if gull else 0.75)
		var face := Basis(Vector3.UP, yaw) * Basis(Vector3.RIGHT, bank) * Basis.from_scale(Vector3.ONE * float(b.size))
		_parts[0].multimesh.set_instance_transform(i, Transform3D(face, here))
		var glide := smoothstep(-0.2, 0.5, sin(_t * (0.5 if gull else 0.9) + float(b.ph) * (1.0 if gull else 0.15)))
		var flap := sin(_t * (6.0 if gull else 15.0) + float(b.ph)) * lerpf(0.12, 0.85, glide) + 0.18
		_parts[1].multimesh.set_instance_transform(i, Transform3D(face * Basis(Vector3.RIGHT, -flap), here + face * Vector3(0, 0.03, 0.03)))
		_parts[2].multimesh.set_instance_transform(i, Transform3D(face * Basis(Vector3.RIGHT, flap) * Basis.from_scale(Vector3(1, 1, -1)), here + face * Vector3(0, 0.03, -0.03)))


func _orbit(a: float, b: Dictionary, gull: bool) -> Vector3:
	var off: Vector3 = b.off
	if gull:
		return Vector3(cos(a) * spread * (0.7 + off.x * 0.3), sin(a * 1.7) * 0.25 + off.y * 1.2, sin(a) * 2.0 + off.z)
	return Vector3(cos(a) * spread + off.x, sin(a * 2.0) * 0.22 + off.y, sin(a) * 2.6 + off.z)


func _tick_dragonflies(delta: float) -> void:
	for b in _items:
		var node: Node3D = b.n
		node.visible = not _off
		if _off:
			continue
		if float(b.u) >= 1.0:
			b.next = float(b.next) - delta
			if float(b.next) <= 0.0:
				b.from = b.to
				b.to = Vector3(_rng.randf_range(-spread, spread), _rng.randf_range(0.6, 1.5), _rng.randf_range(-0.3, 0.3))
				b.u = 0.0
				b.next = _rng.randf_range(0.5, 2.2)
				var d: Vector3 = b.to - b.from
				b.yaw = atan2(-d.z, d.x)
		else:
			b.u = minf(float(b.u) + delta * 1.7, 1.0)
		var u := smoothstep(0.0, 1.0, float(b.u))
		node.position = (b.from as Vector3).lerp(b.to, u) + Vector3(0.0, sin(_t * 5.0 + float(b.ph)) * 0.012, 0.0)
		node.rotation = Vector3(0.45, b.yaw, 0.0)  # 朝镜头侧一点，看得见四片翅膀
		var buzz := sin(_t * 60.0 + float(b.ph)) * 0.35
		b.w[0].rotation.x = buzz
		b.w[1].rotation.x = -buzz


## 风筝在风里晃：慢慢地左右荡，偶尔一沉；线跟着斜
func _tick_kite() -> void:
	for b in _items:
		var node: Node3D = b.n
		node.visible = not _off
		b.line.visible = not _off
		if _off:
			continue
		var t: float = _t + float(b.ph)
		var at := Vector3(sin(t * 0.45) * 0.7 + sin(t * 1.7) * 0.08, sin(t * 0.8) * 0.22 + sin(t * 2.3) * 0.05, 0.0)
		node.position = at
		node.rotation = Vector3(-0.25 + sin(t * 1.9) * 0.08, sin(t * 0.7) * 0.3, -cos(t * 0.45) * 0.22 + sin(t * 2.6) * 0.04)
		var d := at - foot
		var up := d.normalized()
		var side := up.cross(Vector3.BACK).normalized()
		b.line.transform = Transform3D(Basis(side, d, side.cross(up)), at)


## 车匀速开，到头从另一头再来；近的一道往右、远的一道往左。灯只在夜里有
func _tick_traffic() -> void:
	var dark: bool = stage != null and stage.night > 0.35
	_parts[2].visible = dark
	_parts[3].visible = dark
	_parts[4].visible = dark
	for i in _items.size():
		var b: Dictionary = _items[i]
		var way: float = b.way
		var x := fposmod(float(b.at) + way * float(b.v) * _t + spread, spread * 2.0) - spread
		var z := 0.0 if way > 0.0 else -1.5
		var turn := Basis(Vector3.UP, 0.0 if way > 0.0 else PI)
		_parts[int(b.bus)].multimesh.set_instance_transform(b.slot, Transform3D(turn, Vector3(x, 0.0, z)))
		if dark:
			var half := 4.6 if b.bus else 2.1
			if b.bus:
				_parts[4].multimesh.set_instance_transform(b.slot, Transform3D(turn, Vector3(x, 0.0, z)))
			_parts[2].multimesh.set_instance_transform(i, Transform3D(turn, Vector3(x + way * half, 0.75, z + 1.3)))
			_parts[3].multimesh.set_instance_transform(i, Transform3D(turn, Vector3(x - way * half, 0.80, z + 1.3)))


func _tick_fireworks() -> void:
	_swarm.visible = not _off
	if _off:
		return
	var mm := _swarm.multimesh
	for i in _items.size():
		var b: Dictionary = _items[i]
		var clock: float = (_t + float(b.ph)) / float(b.gap)
		var u := fmod(clock, 1.0) * float(b.gap)  # 这一朵放了几秒：先升 0.8 秒，再开 1.9 秒，剩下的空着
		if int(clock) != int(b.round):
			b.round = int(clock)
			b.at = Vector3(_rng.randf_range(-spread, spread), _rng.randf_range(-0.8, 1.0), 0.0)
			b.r = _rng.randf_range(2.3, 3.6)
			b.cols = FIREWORK_COLS[_rng.randi() % FIREWORK_COLS.size()]
		var at: Vector3 = b.at
		var up := u / 0.8
		var open := (u - 0.8) / 1.9
		for k in SPARKS:
			var x := Transform3D(Basis.from_scale(Vector3.ONE * 0.0001), at)
			var outer := k < 32
			if up < 1.0:
				if k < 5:  # 升上去的一道
					var y := lerpf(-9.0, 0.0, 1.0 - pow(1.0 - up, 2.0)) - float(k) * 0.42
					x = Transform3D(Basis(Vector3.BACK, PI / 2.0) * Basis.from_scale(Vector3.ONE * (0.5 - 0.08 * k)), at + Vector3(0.0, y, 0.0))
			elif open < 1.0:
				var a := TAU * (float(k) / 32.0 if outer else (float(k) + 0.5) / 22.0)
				var far: float = float(b.r) * (1.0 if outer else 0.58) * (1.0 - exp(-4.2 * open)) * (0.93 + 0.07 * sin(float(k) * 2.4))
				var fall := open * open * 1.3
				var dir := Vector3(cos(a), sin(a), 0.0)
				var lean := atan2(dir.y * (1.0 - open) - open * 0.8, dir.x * (1.0 - open * 0.4))  # 越往后越朝下
				var len := (0.75 if outer else 0.5) * (1.0 - smoothstep(0.45, 1.0, open)) * float(b.r) / 3.0
				x = Transform3D(Basis(Vector3.BACK, lean) * Basis.from_scale(Vector3(len, len * 1.1, 1.0) + Vector3.ONE * 0.0001), at + dir * far + Vector3(0.0, -fall, 0.0))
			mm.set_instance_transform(i * SPARKS + k, x)
			mm.set_instance_color(i * SPARKS + k, b.cols[0] if outer else b.cols[1])


func _tick_beacon() -> void:
	for b in _items:
		b.n.visible = not _off
	if _off:
		return
	var a := _t * 0.55 + 0.6
	for i in 2:
		_items[i].n.scale = Vector3(maxf(absf(cos(a)), 0.001), 1.0, 1.0)
	_items[2].n.scale = Vector3.ONE * (0.45 + 0.75 * smoothstep(0.90, 1.0, absf(sin(a))))
