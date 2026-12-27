extends "res://scripts/world3d/vista3d.gd"
## 临水的看风景的图共用的底子（放灯的河湾 lantern3d、花堤……）：照得出倒影的静水、漂着的河灯、垂柳。
## 倒影是真的：岸上的东西在水面底下翻过来再摆一份（reflect），水面（mirror_water.gdshader）把屏幕上那份揉皱。

const MIRROR := preload("res://shaders/3d/mirror_water.gdshader")
const LAMP := preload("res://shaders/3d/float_lamp.gdshader")
const FIELD := preload("res://shaders/3d/flower_field.gdshader")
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
	var limbs: Array = []
	for k in 8:
		var a := TAU * k / 8.0 + _rng.randf() * 0.4
		var tip := top + Vector3(cos(a) * 2.0, _rng.randf_range(0.5, 1.1), sin(a) * 1.4) * s
		var mid := top.lerp(tip, 0.5) + Vector3(0, 0.45 * s, 0)
		tube("trunk", PackedVector3Array([top, mid, tip]), 0.07 * s, 5, 0.02)
		limbs.append([PackedVector3Array([top, mid, tip]), 0.07 * s, 0.02])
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
	Twigs.grow(self, limbs, s, "willow")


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


# ---------------------------------------------------------------- 成排的树、落下来的叶子和花（花堤、大学的银杏道）

## 叶片只插在朝镜头的半边（set3d._crown），所以一棵树最多偏三十来度：转过了头，露出来的是一个个光芯子
static func stand(t: Array) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, wrapf(float(t[2]), -PI, PI) * 0.17).scaled(Vector3.ONE * float(t[1])), t[0])


## 一样的树摆一丛，用 MultiMesh。list = [[位置, 大小, 朝向, 用哪棵], …]，kits 是两棵树各自的网格；
## pieces = [[这一件叫什么, 用 kits 里哪张网格, 料], …]，换季的时候按 meta 里的 piece 开关。网格叫 shade 的只投影子
func grove(nm: String, list: Array, kits: Array, pieces: Array, shadows: bool) -> Node3D:
	var root := Node3D.new()
	root.name = nm
	add_child(root)
	for k in kits.size():
		var mine: Array = list.filter(func(t: Array) -> bool: return int(t[3]) == k)
		if mine.is_empty():
			continue
		for piece: Array in pieces:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = kits[k][piece[1]]
			mm.instance_count = mine.size()
			for i in mine.size():
				mm.set_instance_transform(i, stand(mine[i]))
			var mi := MultiMeshInstance3D.new()
			mi.name = "%s_%d" % [piece[0], k]
			mi.set_meta("piece", piece[0])
			mi.multimesh = mm
			mi.material_override = piece[2]
			if piece[1] == "shade":
				mi.name += "_shade"
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
			elif not shadows or piece[0] != "wood":
				mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			root.add_child(mi)
	return root


## 地上落的一层：spots 落在哪儿，shape 一片的样子（三角形的点，一米大），small..big 一片多大。返回 [节点, MultiMesh]，颜色换季时再上
func litter(spots: Array, shape: Array, small: float, big: float) -> Array:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Vector3 in shape:
		st.set_normal(Vector3.UP)
		st.set_color(Color.WHITE)
		st.add_vertex(p)
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.mesh = st.commit()
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * _rng.randf_range(small, big)), spots[i]))
	var mi := MultiMeshInstance3D.new()
	mi.name = "litter"
	mi.multimesh = mm
	mi.material_override = _mat("flat")
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return [mi, mm]


## 还在往下飘的：从 at 周围 box 这么大一块里落下来，一片 size 这么大
func drift(at: Vector3, box: Vector3, n: int, size: Vector2) -> CPUParticles3D:
	var d := CPUParticles3D.new()
	d.name = "drift"
	d.position = at
	d.amount = n
	d.lifetime = 9.0
	d.preprocess = 9.0
	d.emission_shape = CPUParticles3D.EMISSION_SHAPE_BOX
	d.emission_box_extents = box
	d.direction = Vector3(-0.5, -1, 0.1)
	d.spread = 20.0
	d.gravity = Vector3.ZERO
	d.initial_velocity_min = 0.45
	d.initial_velocity_max = 0.8
	d.angular_velocity_min = -120.0
	d.angular_velocity_max = 120.0
	d.tangential_accel_min = -0.12
	d.tangential_accel_max = 0.12
	d.scale_amount_min = 0.7
	d.scale_amount_max = 1.3
	var pm := QuadMesh.new()
	pm.size = size
	var sm := StandardMaterial3D.new()
	sm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	sm.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	sm.billboard_keep_scale = true
	sm.vertex_color_use_as_albedo = true
	pm.material = sm
	d.mesh = pm
	d.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(d)
	return d


## 一片草、一片花、一片芦苇：一丛一张竖着的方片，一个 MultiMesh。spots = [[位置, 颜色 0..1, 大小], …]，size 一片多宽多高；
## 样子在 flower_field.gdshader 里挑（kind），高矮（tall）换季时改
func spread(nm: String, spots: Array, size: Vector2) -> MultiMeshInstance3D:
	var q := SurfaceTool.new()
	q.begin(Mesh.PRIMITIVE_TRIANGLES)
	for k: Array in [[-0.5, 0.0], [0.5, 1.0], [0.5, 0.0], [-0.5, 0.0], [-0.5, 1.0], [0.5, 1.0]]:
		q.set_uv(Vector2(k[0] + 0.5, 1.0 - k[1]))
		q.set_uv2(Vector2(k[1], 0))
		q.set_normal(Vector3.BACK)
		q.add_vertex(Vector3(k[0] * size.x, k[1] * size.y, 0))
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = q.commit()
	mm.instance_count = spots.size()
	for i in spots.size():
		mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, _rng.randf_range(-0.4, 0.4)).scaled(Vector3.ONE * float(spots[i][2])), spots[i][0]))
		mm.set_instance_custom_data(i, Color(spots[i][1], _rng.randf(), _rng.randf(), _rng.randf()))
	var m := ShaderMaterial.new()
	m.shader = FIELD
	var mi := MultiMeshInstance3D.new()
	mi.name = nm
	mi.multimesh = mm
	mi.material_override = m
	mi.custom_aabb = AABB(Vector3(-18.0, -0.1, -14.5), Vector3(70.0, 1.2, 13.0))
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	return mi
