extends SceneTree
## 零散小件自动焊成一件（world3d/weld3d.gd）：没人惦记的焊到一起，颜色、位置照旧；脚本拿着的、起了名字的一件不动。
##   godot --headless --path client -s res://tests/unit_weld.gd
const Weld := preload("res://scripts/world3d/weld3d.gd")
var failed := 0


class Yard extends Node3D:
	var swing: Node3D
	var kept: Array = []


func check(ok: bool, what: String) -> void:
	if not ok:
		failed += 1
		print("✗ ", what)


func _mat(c: Color) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/3d/surface.gdshader")
	m.set_shader_parameter("col_a", c)
	return m


func _bit(at: Vector3, m: Material, dad: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = BoxMesh.new()
	mi.material_override = m
	mi.position = at
	dad.add_child(mi)
	return mi


func _initialize() -> void:
	var red := _mat(Color(0.8, 0.1, 0.1))
	var green := _mat(Color(0.1, 0.6, 0.2))
	var hard := {"r": red, "g": green}
	var yard := Yard.new()
	root.add_child(yard)
	_bit(Vector3(1, 0, 0), red, yard)
	_bit(Vector3(2, 0, 0), green, yard)
	var loose := Node3D.new()      # 没人拿着的空节点：里头的往上并
	loose.position = Vector3(3, 1, 0)
	yard.add_child(loose)
	_bit(Vector3.ZERO, red, loose)
	yard.swing = Node3D.new()      # 场景拿着要晃的：里头的焊成一件，跟着它晃
	yard.add_child(yard.swing)
	_bit(Vector3(0, 0, 0), red, yard.swing)
	_bit(Vector3(0, 1, 0), green, yard.swing)
	var mine := _bit(Vector3(4, 0, 0), red, yard)      # 数组里拿着的，不许动
	yard.kept.append([mine, 0.5])
	var named := _bit(Vector3(5, 0, 0), red, yard)
	named.name = "bell"
	var other := _bit(Vector3(6, 0, 0), _mat(Color.BLUE), yard)      # 不是那套料
	var far := [_bit(Vector3(40, 0, 0), red, yard), _bit(Vector3(41, 0, 0), red, yard)]
	var saved := Weld.weld(yard, hard)
	check(is_instance_valid(mine) and is_instance_valid(named) and is_instance_valid(other), "有人惦记的也焊掉了")
	check(not is_instance_valid(far[0]), "远处那两件没焊")
	check(yard.swing.get_child_count() == 1, "晃的那件里该剩一件，有 %d" % yard.swing.get_child_count())
	check(saved == 4, "该省四件，省了 %d" % saved)
	var welded: Array = yard.get_children().filter(func(n: Node) -> bool: return n is MeshInstance3D and (n as MeshInstance3D).mesh is ArrayMesh)
	check(welded.size() == 2, "离得远的该分成两段，有 %d" % welded.size())
	var one: MeshInstance3D = welded[0] if welded[0].mesh.get_aabb().position.x < 10.0 else welded[1]
	var box := one.mesh.get_aabb()
	check(box.position.is_equal_approx(Vector3(0.5, -0.5, -0.5)) and box.end.is_equal_approx(Vector3(3.5, 1.5, 0.5)), "焊完挪了地方：%s" % box)
	var cols := {}
	for c in one.mesh.surface_get_arrays(0)[Mesh.ARRAY_COLOR]:
		cols[c.to_html(false)] = true
	check(cols.size() == 2, "两样颜色该都在，有 %s" % [cols.keys()])
	print("✓ 零散小件焊得对" if failed == 0 else "✗ %d 处不对" % failed)
	quit(1 if failed else 0)
