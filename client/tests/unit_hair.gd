extends SceneTree
## 发片头发的动法（hair3d.gd）：低头顺着重力垂、转身晚半拍、停下来会静住，怎么甩都不炸。
##   godot --headless --path client -s res://tests/unit_hair.gd

const Hair := preload("res://scripts/world3d/hair3d.gd")
const Thin := preload("res://import/thin_hair.gd")
const DT := 1.0 / 30.0
var failed := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		print("✗ ", what)


## 一张发片：rows 行 3 列，bend 是中间鼓出去多少米，layer 是第几层（0.95 往上是飞丝）
func _card(rows: int, bend: float, layer := 0.5) -> Array:
	var v := PackedVector3Array()
	var c := PackedColorArray()
	var uv := PackedVector2Array()
	var idx := PackedInt32Array()
	for r in rows:
		var t := float(r) / (rows - 1)
		for k in 3:
			v.append(Vector3(k * 0.01, -0.2 * t, bend * sin(t * PI)))
			c.append(Color(0, t, layer))
			uv.append(Vector2(k * 0.5, t))
			if r > 0 and k > 0:
				var q := r * 3 + k
				idx.append_array([q - 4, q - 3, q - 1, q - 3, q, q - 1])
	var out := []
	out.resize(Mesh.ARRAY_MAX)
	out[Mesh.ARRAY_VERTEX] = v
	out[Mesh.ARRAY_COLOR] = c
	out[Mesh.ARRAY_TEX_UV] = uv
	out[Mesh.ARRAY_INDEX] = idx
	return out


func _facing(card: Array, idx: PackedInt32Array) -> float:
	var v: PackedVector3Array = card[Mesh.ARRAY_VERTEX]
	return (v[idx[1]] - v[idx[0]]).cross(v[idx[2]] - v[idx[0]]).z


## 省面的几级（import/thin_hair.gd）：直的只剩一张方片，弯的留够弯的地方，正反面不翻，飞丝整根不要
func _thin() -> void:
	var flat := _card(15, 0.0)
	var bent := _card(15, 0.03)
	var a := Thin.levels(flat)
	var b := Thin.levels(bent)
	check(a.size() == Thin.STEPS.size(), "省面该有 %d 级，只有 %d" % [Thin.STEPS.size(), a.size()])
	for d: float in a:
		check((a[d] as PackedInt32Array).size() == 6, "直直的发片该省成两个三角，还有 %d" % ((a[d] as PackedInt32Array).size() / 3))
		check(_facing(flat, a[d]) * _facing(flat, flat[Mesh.ARRAY_INDEX]) > 0.0, "省完正反面翻了")
	var last := 99999
	for d: float in b:
		var n: int = (b[d] as PackedInt32Array).size() / 3
		check(n > 2 and n <= last, "弯的发片第 %.3f 级 %d 个三角：该比直的多，越粗越少" % [d, n])
		last = n
	for d: float in Thin.levels(_card(15, 0.03, 0.97)).values().map(func(i: PackedInt32Array) -> float: return i.size()):
		check(d == 0.0, "飞丝离远了着色器不画，省面的几级里不该还在")


func _initialize() -> void:
	_thin()
	var at := Transform3D(Basis.IDENTITY, Vector3(0, 1.5, 0))
	var h := Hair.new()
	for i in 60:
		h.step(DT, at, Vector3.ZERO)
	check(h._near.distance_to(Vector3.DOWN) < 0.001 and h.far.distance_to(Vector3.DOWN) < 0.001, "头正着不动，头发就直直垂着")
	# 低头四十度（脸朝 +Z，低头是绕 x 正转）：头发在头的坐标里往前荡
	var bow := Transform3D(Basis(Vector3.RIGHT, 0.7), at.origin)
	h.step(DT, bow, Vector3.ZERO)
	h.step(DT, bow, Vector3.ZERO)
	var early: float = h.far.z
	check(h._near.z > early, "近根的一截先动，发梢晚半拍")
	for i in 150:
		h.step(DT, bow, Vector3.ZERO)
	var world: Vector3 = bow.basis * h.far
	check(h.far.z > 0.3 and world.angle_to(Vector3.DOWN) < 0.25, "低着头，头发该往下垂：差 %.2f 弧度" % world.angle_to(Vector3.DOWN))
	# 往前冲再站住：先往后甩，停下来荡过头一回，两秒内静住
	h = Hair.new()
	var x := at
	var back := 0.0
	var fore := 0.0
	for i in 20:
		x.origin.z += 0.04
		h.step(DT, x, Vector3.ZERO)
		back = minf(back, h.far.z)
	for i in 75:
		h.step(DT, x, Vector3.ZERO)
		fore = maxf(fore, h.far.z)
	check(back < -0.05, "起步头发要往后甩：%.3f" % back)
	check(fore > 0.02, "站住了发梢要往前荡一下：%.3f" % fore)
	check(absf(h.far.z) < 0.03, "站住两秒半还在荡：%.3f" % h.far.z)
	# 瞬移、卡顿、乱晃都不能炸
	seed(5)
	for i in 400:
		var wild := Transform3D(Basis.from_euler(Vector3(randf_range(-1, 1), randf_range(-3, 3), randf_range(-1, 1))), Vector3(randf_range(-2, 2), 1.5, randf_range(-2, 2)))
		h.step(randf_range(0.0, 0.4), wild, Vector3(randf(), 0, 0))
		check(h.far.is_finite() and h._near.is_finite() and absf(h.far.length() - 1.0) < 0.01, "乱晃时算飞了")
	# 离远了只画一遍、不投影，走近了再补回来
	var solid := ShaderMaterial.new()
	h.mats = [solid, ShaderMaterial.new()]
	h.mesh = MeshInstance3D.new()
	h.detail(30.0)
	check(solid.next_pass == null and h.mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "离远了还在画两遍头发")
	h.detail(70.0)
	check(solid.next_pass == h.mats[1] and h.mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF, "不远不近：边要柔，影子可以不投")
	h.detail(200.0)
	check(solid.next_pass == h.mats[1] and h.mesh.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_ON, "走近了头发没补回来")
	h.mesh.free()
	print("unit_hair ", "全过" if failed == 0 else "%d 处不对" % failed)
	quit(1 if failed > 0 else 0)
