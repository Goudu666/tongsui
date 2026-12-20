extends Node3D
## 大黑伞。伞柄跟着掌心，伞顶对准两人中间，抬手和走路都不用改脚下的位置。
## 一把伞只搭一回。伞面、八根伞骨和伸缩杆各一张网格，分开后整把藏起来。

const Kit := preload("res://scripts/world3d/kit3d.gd")
const CANOPY := preload("res://shaders/3d/rain_canopy.gdshader")
const PANELS := 8
const STEPS := 8
const RADIUS := 1.12
const INK := Color("#273247")
const BRASS := Color("#d6a45f")
const LACQUER := Color("#9d393f")
const FREE_HAND := ["", "talk", "wave", "sing", "gaze"]
var crown := Node3D.new()
var shaft: MeshInstance3D
var _time := 0.0


## 场景里敞着前脸的屋子，沿用挡雨的框。图里远处的店铺不算，人在门外。
static func _sheltered(p: Vector3, place: Node3D) -> bool:
	for i in place.open_dry:
		var lo: Vector3 = place._dry_lo[i]
		var hi: Vector3 = place._dry_hi[i]
		if p.x >= lo.x and p.x <= hi.x and p.y + 0.2 >= lo.y and p.y + 0.2 <= hi.y:
			return true
	return false


## 青平时举伞，青两手有活才换梅。拿着书、搬着箱子的手不抢道具。
static func holder(q: Node3D, m: Node3D, place: Node3D) -> Node3D:
	if q == null or m == null or not q.visible or not m.visible or q.asleep or m.asleep:
		return null
	var gap := m.position - q.position
	# 图和楼层都按 Y 错开。留一点浮点余量，远端的 1.30 m 也算在内。
	if absf(gap.x) > 1.30001 or absf(gap.y) > 0.35:
		return null
	if _sheltered(q.position, place) or _sheltered(m.position, place):
		return null
	if q.loop in FREE_HAND:
		return q
	return m if m.loop in FREE_HAND else null


func _init() -> void:
	name = "SharedUmbrella"
	add_child(crown)
	var metal := StandardMaterial3D.new()
	metal.vertex_color_use_as_albedo = true
	metal.vertex_color_is_srgb = true
	metal.roughness = 0.36
	metal.cull_mode = BaseMaterial3D.CULL_DISABLED
	var film := ShaderMaterial.new()
	film.shader = CANOPY
	_mesh(crown, _film(), film)
	_mesh(crown, _ribs(), metal)
	shaft = _mesh(self, _handle(), metal)


func _mesh(parent: Node3D, mesh: ArrayMesh, mat: Material) -> MeshInstance3D:
	var part := MeshInstance3D.new()
	parent.add_child(part)
	part.mesh = mesh
	part.material_override = mat
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return part


## 拱顶每片布中间略向内收，骨尖比布沿低，留下一道波浪边。
static func _point(panel: float, t: float) -> Vector3:
	var angle := TAU * (panel - 0.5) / PANELS
	var scallop := absf(sin(PI * panel)) * t * t
	var r := RADIUS * t * (1.0 - 0.05 * scallop)
	return Vector3(r * sin(angle), -0.09 * t - 0.37 * t * t + 0.048 * scallop, r * cos(angle))


func _film() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in PANELS * STEPS:
		for j in STEPS:
			for v in [Vector2.ZERO, Vector2.RIGHT, Vector2.ONE, Vector2.ZERO, Vector2.ONE, Vector2.DOWN]:
				var uv: Vector2 = (Vector2(i, j) + v) / float(STEPS)
				var p := _point(uv.x, uv.y)
				st.set_normal(Vector3(p.x * 0.68, 1.0, p.z * 0.68).normalized())
				st.set_uv(uv)
				st.add_vertex(p)
	st.index()
	return st.commit()


func _ribs() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for i in PANELS:
		var arc := PackedVector3Array()
		var hem := PackedVector3Array()
		for j in STEPS + 1:
			var t := float(j) / STEPS
			arc.append(_point(i, t))
			hem.append(_point(i + t, 1.0))
		Kit.tube_into(st, arc, 0.009, 5, 0.005, INK)
		Kit.tube_into(st, hem, 0.008, 5, -1.0, LACQUER)
		Kit.tube_into(st, PackedVector3Array([Vector3(0, -0.24, 0), arc[4]]), 0.005, 5, -1.0, INK)
		Kit.cyl_into(st, arc[-1] + Vector3.DOWN * 0.024, 0.009, 0.015, 0.038, 6, BRASS)
	Kit.cyl_into(st, Vector3.DOWN * 0.26, 0.021, 0.027, 0.04, 10, BRASS)
	Kit.cyl_into(st, Vector3.DOWN * 0.015, 0.054, 0.025, 0.034, 12, LACQUER)
	Kit.cyl_into(st, Vector3.UP * 0.019, 0.02, 0.012, 0.064, 10, BRASS)
	st.index()
	return st.commit()


func _handle() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	Kit.cyl_into(st, Vector3.ZERO, 0.012, 0.010, 1.0, 10, INK)
	Kit.cyl_into(st, Vector3.UP * 0.075, 0.021, 0.021, 0.019, 10, BRASS)
	Kit.cyl_into(st, Vector3.UP * 0.51, 0.015, 0.015, 0.015, 10, BRASS)
	var hook := PackedVector3Array([Vector3.UP * 0.08])
	for j in 13:
		var a := j * PI / 12.0
		hook.append(Vector3(0.05 - 0.05 * cos(a), -0.115 - 0.05 * sin(a), 0))
	Kit.tube_into(st, hook, 0.021, 8, 0.016, LACQUER)
	Kit.cyl_into(st, hook[-1], 0.017, 0.014, 0.019, 8, BRASS)
	st.index()
	return st.commit()


## 传给雨丝的世界像素坐标为伞顶、半径、脚下地面。只在这里换算一次。
func share(who: Node3D, other: Node3D, ground_y: float, delta: float) -> Vector4:
	if not visible:
		_time = 0.0
	visible = true
	_time += delta
	var dx := other.position.x - who.position.x
	# 擦肩时不在两只手间来回跳。
	if who.umbrella_side == 0 or absf(dx) > 0.18:
		who.umbrella_side = 1 if dx >= 0.0 else -1
	var palm: Vector3 = who.umbrella_grip()
	var top := maxf(who.position.y + who.height * who.scale.y, other.position.y + other.height * other.scale.y)
	var center := (who.position + other.position) * 0.5
	center.y = top + 0.675 + 0.012 * sin(_time * 3.0)
	center.z += 0.07
	var spread := 0.22 + 0.78 * smoothstep(0.0, 0.25, _time)
	crown.position = center
	crown.rotation = Vector3(0.035, 0.04 * sin(_time * 1.5), -dx * 0.075)
	crown.scale = Vector3(spread, 1, spread)
	var axis := center - palm
	shaft.transform = Transform3D(Basis(Quaternion(Vector3.UP, axis.normalized())).scaled_local(Vector3(1, axis.length(), 1)), palm)
	return Vector4(center.x * 100.0, ground_y - center.y * 100.0, RADIUS * 95.0 * spread, ground_y - minf(who.position.y, other.position.y) * 100.0)
