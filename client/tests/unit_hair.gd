extends SceneTree
## 发片头发的动法（hair3d.gd）：低头顺着重力垂、转身晚半拍、停下来会静住，怎么甩都不炸。
##   godot --headless --path client -s res://tests/unit_hair.gd

const Hair := preload("res://scripts/world3d/hair3d.gd")
const DT := 1.0 / 30.0
var failed := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		print("✗ ", what)


func _initialize() -> void:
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
