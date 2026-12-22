extends SceneTree
## 招牌检查：每张图上每一条 3D 字，四个角和正中得落在同一块板子上。字比板子宽、比板子高（露到后头的墙上去了）、飘在空里，都报出来。
## 架在楼顶的单个大字、贴在玻璃上的字本来就没有板子，看一眼是不是就行。
##   godot --headless --path client -s res://../tools/shots/sign_check.gd [-- --only=street,market]

const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const DEEP := 0.45     ## 往后找多远（米）
const INSET := 0.06    ## 字框往里收这么多再量：框比笔画大一圈

var _tris := {}


func _initialize() -> void:
	_run()


func _run() -> void:
	await process_frame  # 根节点进了树，世界坐标才算得出来
	var only: PackedStringArray = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=").split(",")
	var bad := 0
	for id: String in Stage3D.BUILDERS:
		if not only.is_empty() and not id in only:
			continue
		var set: Node3D = load(Stage3D.BUILDERS[id]).new()
		root.add_child(set)
		set.build({"id": id, "width": 4000, "floors": [760]}, "young", "summer")
		bad += _check(id, set)
		set.free()
	print("[sign_check] %d 条字露在板子外头" % bad)
	quit()


func _check(id: String, set: Node3D) -> int:
	var solid: Array = []
	for mi: MeshInstance3D in set.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh != null and mi.is_visible_in_tree() and mi.name != "vapor":
			solid.append([mi.mesh, mi.global_transform.affine_inverse(), mi.global_transform * mi.mesh.get_aabb()])
	for mm: MultiMeshInstance3D in set.find_children("*", "MultiMeshInstance3D", true, false):
		if mm.multimesh != null and mm.multimesh.mesh != null and mm.is_visible_in_tree():
			for i in mini(mm.multimesh.instance_count, 200):
				var xf := mm.global_transform * mm.multimesh.get_instance_transform(i)
				solid.append([mm.multimesh.mesh, xf.affine_inverse(), xf * mm.multimesh.mesh.get_aabb()])
	var bad := 0
	for l: Label3D in set.find_children("*", "Label3D", true, false):
		if not l.is_visible_in_tree() or l.text.strip_edges() == "":
			continue
		# 不开窗口时 Label3D 自己的框是空的，照字体量一遍
		var px := l.font.get_multiline_string_size(l.text, l.horizontal_alignment, -1, l.font_size) * l.pixel_size
		px.y += l.line_spacing * l.pixel_size * l.text.count("\n")
		var box := AABB(Vector3(-px.x * 0.5, -px.y * 0.5, 0), Vector3(px.x, px.y, 0))
		var pad := Vector2(minf(box.size.x * INSET, 0.04), box.size.y * 0.5 - (box.size.y * 0.5 - l.font_size * l.pixel_size * 0.44))
		var miss := ""
		var xf := l.global_transform
		var mid := _depth(solid, xf, Vector3.ZERO)
		if mid > 1.0:  # 正中恰好落在两个字的缝、窗格子之间：往旁边挪一点再量
			mid = _depth(solid, xf, Vector3(box.size.x * 0.2, 0, 0))
		for c: Array in [["左上", 0, 1], ["右上", 1, 1], ["左下", 0, 0], ["右下", 1, 0]]:
			var p := Vector3(box.position.x + (pad.x if c[1] == 0 else box.size.x - pad.x), box.position.y + (pad.y if c[2] == 0 else box.size.y - pad.y), 0.0)
			var d := _depth(solid, xf, p)
			if d > 1.0:
				miss += c[0] + "空 "
			elif absf(d - mid) > 0.015:
				miss += c[0] + "出边 "
		if miss != "":
			bad += 1
			print("%s「%s」%s 宽 %.2f 高 %.2f：%s" % [id, l.text.replace("\n", "/"), l.global_position.snappedf(0.01), box.size.x, box.size.y, miss])
	return bad


## 字后头多远有东西（米）；没有是 9
func _depth(solid: Array, xf: Transform3D, p: Vector3) -> float:
	var from := xf * (p + Vector3(0, 0, 0.02))
	var to := xf * (p - Vector3(0, 0, DEEP))
	var best := 9.0
	for s: Array in solid:
		if not (s[2] as AABB).grow(0.01).intersects_segment(from, to):
			continue
		var mesh: Mesh = s[0]
		if not _tris.has(mesh):
			_tris[mesh] = mesh.generate_triangle_mesh()
		var t: TriangleMesh = _tris[mesh]
		if t == null:
			continue
		var hit := t.intersect_segment((s[1] as Transform3D) * from, (s[1] as Transform3D) * to)
		if not hit.is_empty():
			best = minf(best, from.distance_to((s[1] as Transform3D).affine_inverse() * (hit.position as Vector3)))
	return best
