extends "res://scripts/world3d/vista3d.gd"
## 临水的看风景的图共用的底子（放灯的河湾 lantern3d、花堤……）：照得出倒影的静水、漂着的河灯、垂柳。
## 倒影是真的：岸上的东西在水面底下翻过来再摆一份（reflect），水面（mirror_water.gdshader）把屏幕上那份揉皱。

const MIRROR := preload("res://shaders/3d/mirror_water.gdshader")
const LAMP := preload("res://shaders/3d/float_lamp.gdshader")
const LAMP_GLOW := preload("res://shaders/3d/float_glow.gdshader")

var level := -0.62             ## 水面多高（米）
var _pond: ShaderMaterial
var _lamp_mats: Array = []


func still_water(x0: float, x1: float, z0: float, z1: float) -> void:
	_pond = ShaderMaterial.new()
	_pond.shader = MIRROR
	_pond.render_priority = -10
	var q := PlaneMesh.new()
	q.size = Vector2(x1 - x0, absf(z1 - z0))
	var mi := MeshInstance3D.new()
	mi.name = "pond"
	mi.mesh = q
	mi.material_override = _pond
	mi.position = Vector3((x0 + x1) * 0.5, level, (z0 + z1) * 0.5)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)


## 这一堆东西在水里也有一份
func reflect(n: Node3D) -> void:
	var m := n.duplicate() as Node3D
	m.name = str(n.name) + "_in_water"
	m.transform = Transform3D(Basis.from_scale(Vector3(1, -1, 1)), Vector3(0, level * 2.0, 0)) * n.transform
	for c in m.find_children("*", "GeometryInstance3D", true, false):
		(c as GeometryInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	for c in m.find_children("*", "Label3D", true, false):
		c.queue_free()
	add_child(m)


## 一水面的河灯。near、far：最近最远的 z；近处密
func float_lamps(n: int, x0: float, x1: float, near: float, far: float, s := 0.26) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 808
	var xf: Array = []
	var data: Array = []
	for i in n:
		var u := pow(rng.randf(), 1.5)
		var k := s * rng.randf_range(0.8, 1.2)
		xf.append(Transform3D(Basis.from_scale(Vector3.ONE * k), Vector3(rng.randf_range(x0, x1), 0, lerpf(near, far, u))))
		data.append(Color(rng.randf(), rng.randf(), rng.randf(), rng.randf()))
	for kind in [0, 1, 2]:   # 灯、水里的灯、水面上那圈光
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.use_custom_data = true
		mm.mesh = _lotus() if kind < 2 else _halo()
		mm.instance_count = n
		for i in n:
			mm.set_instance_transform(i, xf[i])
			mm.set_instance_custom_data(i, data[i])
		var m := ShaderMaterial.new()
		m.shader = LAMP if kind < 2 else LAMP_GLOW
		m.set_shader_parameter("x0", x0)
		m.set_shader_parameter("wide", x1 - x0)
		m.set_shader_parameter("level", level + (0.012 if kind == 2 else 0.0))
		m.set_shader_parameter("mirror", 1.0 if kind == 1 else 0.0)
		_lamp_mats.append(m)
		var mi := MultiMeshInstance3D.new()
		mi.name = ["lamps", "lamps_in_water", "lamps_glow"][kind]
		mi.multimesh = mm
		mi.material_override = m
		mi.custom_aabb = AABB(Vector3(x0, level - 1.0, far - 1.0), Vector3(x1 - x0, 2.0, near - far + 2.0))
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		add_child(mi)


## 一盏纸莲花：两圈花瓣，当中一截蜡。顶点色 r：离火多近
static func _lotus() -> Mesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for ring in 2:
		var n := 8 - ring * 2
		for i in n:
			var a := TAU * (i + ring * 0.5) / n
			var d := Vector3(cos(a), 0, sin(a))
			var s := Vector3(-d.z, 0, d.x)
			var k := 1.0 - ring * 0.32
			var foot := d * 0.22
			var belly := d * 0.74 * k + Vector3(0, 0.18 + ring * 0.12, 0)
			var tip := d * 1.0 * k + Vector3(0, 0.62 + ring * 0.34, 0)
			for v: Array in [[foot - s * 0.10, 0.9], [belly - s * 0.32 * k, 0.55], [belly + s * 0.32 * k, 0.55], [foot - s * 0.10, 0.9], [belly + s * 0.32 * k, 0.55], [foot + s * 0.10, 0.9], [belly - s * 0.32 * k, 0.55], [tip, 0.12], [belly + s * 0.32 * k, 0.55]]:
				st.set_color(Color(v[1], 0, 0))
				st.add_vertex(v[0])
	for i in 6:      # 蜡和火苗
		var a := TAU * i / 6.0
		var b2 := TAU * (i + 1) / 6.0
		for v: Vector3 in [Vector3(cos(a) * 0.13, 0.1, sin(a) * 0.13), Vector3(cos(b2) * 0.13, 0.1, sin(b2) * 0.13), Vector3(0, 0.92, 0)]:
			st.set_color(Color(1, 0, 0))
			st.add_vertex(v)
	return st.commit()


static func _halo() -> Mesh:
	var q := PlaneMesh.new()
	q.size = Vector2(9.0, 9.0)
	return q


## 垂柳：树干探着身，一头长发垂到水面。to：往哪边探（米）
func willow(at: Vector3, s := 1.0, to := Vector3(0.6, 0, -0.9)) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var top := at + Vector3(to.x, 3.7 * s, to.z)
	tube("trunk", PackedVector3Array([at, at + Vector3(to.x * 0.05, 1.3 * s, to.z * 0.1), at + Vector3(to.x * 0.5, 2.7 * s, to.z * 0.5), top]), 0.21 * s, 9, 0.11 * s)
	for k in 8:
		var a := TAU * k / 8.0 + _rng.randf() * 0.4
		var tip := top + Vector3(cos(a) * 2.0, _rng.randf_range(0.5, 1.1), sin(a) * 1.4) * s
		var mid := top.lerp(tip, 0.5) + Vector3(0, 0.45 * s, 0)
		tube("trunk", PackedVector3Array([top, mid, tip]), 0.07 * s, 5, 0.02)
		for j in 6:
			var t := 0.25 + 0.75 * j / 5.0
			var q: Vector3 = top.lerp(mid, t * 2.0) if t < 0.5 else mid.lerp(tip, (t - 0.5) * 2.0)
			q += Vector3(_rng.randf_range(-0.2, 0.2), 0.1, _rng.randf_range(-0.2, 0.2))
			var ln := minf(_rng.randf_range(1.6, 3.2) * s, q.y - (2.5 if q.z > -1.9 else level + 0.25))   # 走道上头不扫脸
			_core(st, Vector3(0.42, 0.34, 0.40) * s, Transform3D(Basis(Vector3.UP, a), q), 6, 4)
			for side in [-1, 0, 1]:
				_strand(st, q + Vector3(side * 0.2, 0, sin(q.x * 6.0 + side) * 0.24), ln * (0.8 + 0.2 * sin(q.z * 7.0 + side * 3.6)), cos(a) * 0.3)
	for k in 9:
		var a2 := TAU * k / 9.0
		_crown(st, top + Vector3(cos(a2) * 0.9, 0.65 + _rng.randf() * 0.5, sin(a2) * 0.7) * Vector3(1, s, 1), Vector3(0.55, 0.38, 0.5) * s, 12, 0.5)
	var mat := ShaderMaterial.new()
	mat.shader = FOLIAGE
	var mi := MeshInstance3D.new()
	mi.name = "willow"
	mi.mesh = st.commit()
	mi.material_override = mat
	add_child(mi)
	_foliage.append([mi, mat, "willow"])


## 一条柳丝：一小片片窄叶顺着往下挂
func _strand(st: SurfaceTool, q: Vector3, ln: float, bend: float) -> void:
	if ln < 0.3:
		return
	var count := maxi(5, int(ln * 8.0))
	var phase := q.x * 13.8 + q.y * 48.2
	var a := q
	for i in count:
		var t := float(i + 1) / count
		var b2 := q + Vector3(bend * sin(t * 2.0) + 0.042 * sin(t * 6.0 + phase), -ln * t, sin(t * 3.0 + phase) * 0.08)
		var k := (1.0 - t * 0.6) * (1.0 + 0.25 * sin(phase + i * 2.1))
		var side := 1.0 if i % 2 == 0 else -1.0
		var l := Vector3(0.045 * k, 0, 0)
		st.set_color(Color(0.5 + 0.5 * sin(phase + i), 0, 0))
		st.set_uv(Vector2.ZERO)
		st.set_normal(Vector3(side * 0.5, 0.5 + sin(phase + i) * 0.4, 0.85).normalized())
		for v: Vector3 in [a - l, a + l, b2 - l, b2 - l, a + l, b2 + l, a - l * 1.5, a + l * 1.5, b2 + Vector3(side * 0.18 * k, -0.27 * k, sin(phase + i) * 0.06)]:
			st.add_vertex(v)
		a = b2


func air(st: Node) -> void:
	super.air(st)
	var sky: ShaderMaterial = st.sky
	var night: float = st.night
	if _pond != null:
		var top: Color = sky.get_shader_parameter("mid")
		_pond.set_shader_parameter("sky_hor", sky.get_shader_parameter("horizon"))
		_pond.set_shader_parameter("sky_top", top.lerp(sky.get_shader_parameter("zenith"), 0.5))
		_pond.set_shader_parameter("glint", sky.get_shader_parameter("disc_col"))
		_pond.set_shader_parameter("sun_dir", sky.get_shader_parameter("sun_dir") if not st.weather in ["rain", "snow", "cloudy"] else Vector3(0, -1, 0))
	# 天没黑没人放灯；头天的灯一早就叫看船的捞走了
	for n in ["lamps", "lamps_in_water", "lamps_glow"]:
		var mi := get_node_or_null(n)
		if mi != null:
			(mi as Node3D).visible = night > 0.04 and not parked
	for m: ShaderMaterial in _lamp_mats:
		m.set_shader_parameter("lit", clampf(night * 2.4, 0.0, 0.92))
