extends Node3D
## 游泳的人身边的水：水面上一片（shaders/3d/swim_wake.gdshader：白沫、波纹、身后两道浪），加上溅起来的水珠。
## 一个人两次绘制。水珠自己算抛物线，不用 GPU 粒子：手机省，出图也每次一样。stage3d.gd 的 _swim 每帧喂。

const SHADER := preload("res://shaders/3d/swim_wake.gdshader")
const DROPS := 44
const SPOTS := 8

var _mat: ShaderMaterial
var _sheet: MeshInstance3D
var _drops: MultiMeshInstance3D
var _spots: Array = []          ## [世界里哪儿（Vector3）, 过了几秒, 多大]
var _fly: Array = []            ## 每一滴：[在哪, 多快, 多大]
var _next := 0
var _dice := RandomNumberGenerator.new()
var _along := 0.0


func _init() -> void:
	_sheet = MeshInstance3D.new()
	var pm := PlaneMesh.new()
	pm.size = Vector2(3.2, 4.4)
	_sheet.mesh = pm
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_sheet.material_override = _mat
	_sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(_sheet)
	var ball := SphereMesh.new()
	ball.radius = 0.5
	ball.height = 1.0
	ball.radial_segments = 6
	ball.rings = 3
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = ball
	mm.instance_count = DROPS
	for i in DROPS:
		_fly.append([Vector3.ZERO, Vector3.ZERO, 0.0])
		mm.set_instance_transform(i, Transform3D(Basis.IDENTITY.scaled(Vector3.ZERO), Vector3.ZERO))
	_drops = MultiMeshInstance3D.new()
	_drops.multimesh = mm
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Color(0.94, 0.98, 1.0)
	_drops.material_override = m
	_drops.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_drops.custom_aabb = AABB(Vector3(-4, -2, -4), Vector3(8, 5, 8))
	add_child(_drops)


## 溅一下：at 世界坐标，big 多大（手入水 0.3，跳下来 1.6），to 往哪边泼（没有就往四面）
func splash(at: Vector3, big: float, to := Vector3.ZERO) -> void:
	_spots.push_front([at, 0.0, minf(big, 1.4)])
	if _spots.size() > SPOTS:
		_spots.pop_back()
	for i in clampi(int(big * 22.0), 2, 30):
		var a := _dice.randf() * TAU
		var out := Vector3(cos(a), 0, sin(a)) * _dice.randf_range(0.25, 1.0) * (0.55 + 0.9 * big)
		if to != Vector3.ZERO:
			out = out * 0.35 + to * _dice.randf_range(1.2, 2.4)
		_fly[_next] = [at + out * 0.06, out + Vector3.UP * _dice.randf_range(1.3, 2.9) * (0.6 + 0.8 * minf(big, 1.4)), _dice.randf_range(0.014, 0.036) * (0.8 + 0.5 * minf(big, 1.4))]
		_next = (_next + 1) % DROPS


## at 人在水面上哪儿，yaw 朝哪，body 身子多长，going 游开了几成，pace 多快
func tick(delta: float, at: Vector3, yaw: float, body: float, going: float, pace: float, night: float) -> void:
	position = at
	_sheet.rotation.y = yaw
	_sheet.position.y = 0.012
	_along += pace * delta
	_mat.set_shader_parameter("going", going)
	_mat.set_shader_parameter("pace", pace)
	_mat.set_shader_parameter("along", fmod(_along, 400.0))
	_mat.set_shader_parameter("half_len", body * 0.5)
	(_drops.material_override as StandardMaterial3D).albedo_color = Color(0.94, 0.98, 1.0).lerp(Color(0.40, 0.46, 0.66), night)
	var back := Basis(Vector3.UP, -yaw)
	var list: Array[Vector4] = []
	for i in SPOTS:
		if i < _spots.size():
			_spots[i][1] += delta
			var p := back * ((_spots[i][0] as Vector3) - at)
			list.append(Vector4(p.x, p.z, _spots[i][1], _spots[i][2]))
		else:
			list.append(Vector4.ZERO)
	_mat.set_shader_parameter("spots", list)
	var mm := _drops.multimesh
	for i in DROPS:
		var d: Array = _fly[i]
		if d[2] <= 0.0:
			continue
		var v: Vector3 = d[1]
		v.y -= 9.0 * delta
		d[1] = v
		d[0] = (d[0] as Vector3) + v * delta
		if d[0].y < at.y - 0.03 and v.y < 0.0:
			d[2] = 0.0
		# 飞着的水珠顺着去的方向拉长
		var up := v.normalized() if v.length() > 0.2 else Vector3.UP
		var side := up.cross(Vector3.BACK).normalized() if absf(up.z) < 0.95 else Vector3.RIGHT
		var s := float(d[2])
		mm.set_instance_transform(i, Transform3D(Basis(side * s, up * s * (1.0 + 0.22 * v.length()), side.cross(up) * s), (d[0] as Vector3) - at))
