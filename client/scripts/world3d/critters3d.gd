extends Node3D
## 场景里自己会动的小东西（docs/STAGE3D.md）：麻雀、蝴蝶、萤火虫、一团团的热气。搭图的脚本用 set3d 的 sparrows / butterflies / fireflies / steam 摆。
## 麻雀在地上蹦、啄，人走近一米就一哄而飞，过一阵没人了再落回来；下雨和夜里不出来。
## 只有看得见（镜头十米以内）的才动，隔着图的、藏着的图里的都停着。

const SCARE := 1.05        ## 人离这群多近就飞（米，按 x 算）
const CLEAR := 2.4         ## 人走开多远才敢回来
const AWAY := Vector2(9.0, 16.0)  ## 飞走以后隔多少秒回来
const NEAR := 10.0

enum { GROUND, UP, GONE, DOWN }

static var _body: ArrayMesh = null
static var _wing: ArrayMesh = null

var kind := "sparrow"
var n := 4
var spread := 0.9
var stage = null                ## Stage3D；null（标题页、单测）时没有人会吓着它
var mat: Material = null        ## 认顶点色的料
var _rng := RandomNumberGenerator.new()
var _items: Array = []
var _state := GROUND
var _t := 0.0
var _swarm: MultiMeshInstance3D = null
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
	if stage != null and stage.cam != null and absf(stage.cam.global_position.x - global_position.x) > NEAR + spread:
		return
	_t += delta
	_off = _should_hide()
	match kind:
		"sparrow": _tick_sparrows(delta)
		"butterfly": _tick_butterflies()
		"steam": _tick_steam()
		"firefly": _tick_fireflies()


func _should_hide() -> bool:
	if stage == null or kind == "steam":
		return false
	if kind == "firefly":
		return stage.night < 0.5 or stage.weather == "rain" or stage.season != "summer"
	if stage.night > 0.35 or stage.weather == "rain":
		return true
	return kind == "butterfly" and not stage.season in ["spring", "summer"]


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
