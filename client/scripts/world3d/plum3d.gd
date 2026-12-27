extends RefCounted
## 冬天的红梅：歪脖子老干、往上挑的细枝，一朵一片开在枝上。冬天的图除了人身上没有一处暖的，一株红梅就够了。
## 只在冬天出来（set3d._by_season），一张图里几株共用一份网格。用法：Plum.plant(self, [[位置, 大小, 朝向], …])

const BLOSSOM := preload("res://shaders/3d/blossom.gdshader")
const Kit := preload("res://scripts/world3d/kit3d.gd")
const BARK := Color("#4a3631")
const WOOD := [0, "#ffffff", "#000000", Vector2.ONE, 0.9, 0.0, 0.0, 0.10, 0.0]     # 老干的料：白底，颜色在顶点上


static func plant(s: Node3D, spots: Array) -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 612
	var root := Node3D.new()
	root.name = "red_plum"
	s.add_child(root)
	var kit := _tree(rng)
	(s.get("extra_mats") as Dictionary)["plum_wood"] = WOOD
	var red := ShaderMaterial.new()
	red.shader = BLOSSOM
	red.set_shader_parameter("twig", 1.0)
	red.set_shader_parameter("lit_col", Color("#f0485c"))
	red.set_shader_parameter("dark_col", Color("#ac2038"))
	red.set_shader_parameter("eye", Color("#ffd86a"))
	for part: Array in [[kit[0], s.call("_mat", "plum_wood"), GeometryInstance3D.SHADOW_CASTING_SETTING_ON], [kit[1], red, GeometryInstance3D.SHADOW_CASTING_SETTING_OFF]]:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = part[0]
		mm.instance_count = spots.size()
		for i in spots.size():
			mm.set_instance_transform(i, Transform3D(Basis(Vector3.UP, float(spots[i][2])).scaled(Vector3.ONE * float(spots[i][1])), spots[i][0]))
		var mi := MultiMeshInstance3D.new()
		mi.multimesh = mm
		mi.material_override = part[1]
		mi.cast_shadow = part[2]
		root.add_child(mi)
	(s.get("_by_season") as Array).append([root, ["winter"]])


## 一株：[枝干, 花]，根在原点，两米八高
static func _tree(rng: RandomNumberGenerator) -> Array:
	var wood := SurfaceTool.new()
	wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	var bloom := SurfaceTool.new()
	bloom.begin(Mesh.PRIMITIVE_TRIANGLES)
	# 老干拐两道弯
	var trunk := PackedVector3Array([Vector3.ZERO, Vector3(0.16, 0.42, 0.02), Vector3(0.02, 0.86, 0.05), Vector3(0.24, 1.28, 0.0)])
	Kit.tube_into(wood, trunk, 0.125, 8, 0.075, BARK)
	var twigs: Array = []
	for b: Array in [[2, 2.6, 1.15, 0.75], [3, 0.35, 1.25, 0.95], [3, 1.45, 0.55, 1.35], [3, 3.6, 0.9, 1.0], [2, 5.3, 0.8, 0.9]]:
		var from: Vector3 = trunk[b[0]]
		var dir := Vector3(cos(b[1]), 0, sin(b[1]) * 0.7)
		var elbow := from + dir * float(b[2]) * 0.55 + Vector3(0, float(b[3]) * 0.28, 0)
		var tip := from + dir * float(b[2]) + Vector3(0, b[3], 0)
		Kit.tube_into(wood, PackedVector3Array([from, elbow, tip]), 0.052, 6, 0.016, BARK)
		twigs.append([from.lerp(elbow, 0.5), elbow, 5])
		twigs.append([elbow, tip, 12])
		for j in 6:   # 小枝子直着往上挑，梅树认得出来就靠它
			var at := elbow.lerp(tip, -0.3 + j * 0.24)
			var up := at + Vector3(rng.randf_range(-0.28, 0.28) + dir.x * 0.12, rng.randf_range(0.42, 0.85), rng.randf_range(-0.2, 0.24))
			Kit.tube_into(wood, PackedVector3Array([at, up]), 0.014, 4, 0.005, BARK)
			twigs.append([at, up, 10])
	for tw: Array in twigs:
		for i in int(tw[2]):
			var q: Vector3 = (tw[0] as Vector3).lerp(tw[1], rng.randf_range(0.08, 1.03)) + Vector3(rng.randf_range(-0.05, 0.05), rng.randf_range(-0.03, 0.05), rng.randf_range(0.0, 0.08))
			var h := rng.randf_range(0.040, 0.078)
			var tint := Color(rng.randf(), 0, 0)
			var u := Vector3(h, 0, 0).rotated(Vector3.UP, rng.randf_range(-0.6, 0.6))
			var v := Vector3(0, h, 0).rotated(Vector3.RIGHT, rng.randf_range(-0.5, 0.5))
			var c4 := [q - u - v, q + u - v, q + u + v, q - u + v]
			var uv := [Vector2(2, 0), Vector2(3, 0), Vector2(3, 1), Vector2(2, 1)]
			for k: int in [0, 2, 1, 0, 3, 2]:
				bloom.set_color(tint)
				bloom.set_normal(Vector3(0, 0.5, 0.85))
				bloom.set_uv(uv[k])
				bloom.add_vertex(c4[k])
	return [wood.commit(), bloom.commit()]
