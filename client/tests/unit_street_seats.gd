extends SceneTree
## 坐着的街坊（town_folk.gd 里写了 seat 的）：屁股底下真有个坐的，胸口那儿没有墙。一块一块搭起来对。
##   godot --headless --path client -s res://tests/unit_street_seats.gd [-- --say]
const Town := preload("res://scripts/town3d/town3d.gd")
const Folk := preload("res://scripts/town3d/town_folk.gd")
const NEAR := 0.30        ## 坐的东西离人多远以内算坐上了（米）
const SLACK := 0.16       ## 坐的东西和写的高矮差多少以内

var bad := 0


func _initialize() -> void:
	await process_frame
	var say := "--say" in OS.get_cmdline_user_args()
	for area: String in Folk.BY_AREA.keys() + Folk.MORE.keys():
		var sit := []
		for w: Array in Folk.who(area):
			if (w[6] as Dictionary).has("seat"):
				var h := float(w[6].get("up", 0.0))
				sit.append({"who": w, "at": Vector3(w[3][0], h, -float(w[3][1])), "seat": h + float(w[6].seat), "off": INF, "wall": false})
		var town := Town.new()
		town.area = area
		root.add_child(town)
		town.build_town("summer")
		for m: MeshInstance3D in town.find_children("*", "MeshInstance3D", true, false):
			if m.mesh == null:
				continue
			var xf := town.global_transform.affine_inverse() * m.global_transform
			var box := (xf * m.mesh.get_aabb()).grow(0.5)
			var mine: Array = sit.filter(func(q: Dictionary) -> bool: return box.has_point(q.at + Vector3(0, 0.5, 0)))
			if not mine.is_empty():
				_look(m.mesh, xf, mine)
		for q: Dictionary in sit:
			var name := "%s 的 %s（%s）" % [area, q.who[0], q.who[3]]
			if say:
				print("%s 差 %.2f 米 %s" % [name, q.off, "在墙里" if q.wall else ""])
			if q.off > NEAR:
				bad += 1
				print("✗ %s 坐在空气上" % name)
			if q.wall:
				bad += 1
				print("✗ %s 坐进墙里了" % name)
		town.free()
	if bad == 0:
		print("✓ 坐着的街坊屁股底下都有东西")
	quit(1 if bad else 0)


func _look(mesh: Mesh, xf: Transform3D, mine: Array) -> void:
	for s in mesh.get_surface_count():
		if mesh.surface_get_primitive_type(s) != Mesh.PRIMITIVE_TRIANGLES:
			continue
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var ix: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array()
		var w := PackedVector3Array()
		w.resize(v.size())
		for i in v.size():
			w[i] = xf * v[i]
		for i in range(0, ix.size() if not ix.is_empty() else w.size(), 3):
			var p := w[ix[i]] if not ix.is_empty() else w[i]
			var q := w[ix[i + 1]] if not ix.is_empty() else w[i + 1]
			var r := w[ix[i + 2]] if not ix.is_empty() else w[i + 2]
			for one: Dictionary in mine:
				var at: Vector3 = one.at
				if minf(p.x, minf(q.x, r.x)) > at.x + NEAR or maxf(p.x, maxf(q.x, r.x)) < at.x - NEAR or minf(p.z, minf(q.z, r.z)) > at.z + NEAR or maxf(p.z, maxf(q.z, r.z)) < at.z - NEAR:
					continue
				var n := (q - p).cross(r - p).normalized()
				if absf(n.y) > 0.8 and absf((p.y + q.y + r.y) / 3.0 - float(one.seat)) < SLACK:
					var me := Vector2(at.x, at.z)
					var c2 := [Vector2(p.x, p.z), Vector2(q.x, q.z), Vector2(r.x, r.z)]
					var d := 0.0
					if not Geometry2D.point_is_inside_triangle(me, c2[0], c2[1], c2[2]):
						d = INF
						for k in 3:
							d = minf(d, Geometry2D.get_closest_point_to_segment(me, c2[k], c2[(k + 1) % 3]).distance_to(me))
					one.off = minf(one.off, d)
				elif absf(n.y) < 0.2:      # 胸口那儿从后背穿到身前，靠着墙坐不算
					var yaw := PI - deg_to_rad(float(one.who[4]))
					var c := Vector3(at.x, float(one.seat) + 0.55, at.z)
					for dir: Vector3 in [Vector3(sin(yaw), 0, cos(yaw)), Vector3(cos(yaw), 0, -sin(yaw))]:
						if Geometry3D.segment_intersects_triangle(c - dir * 0.13, c + dir * 0.22, p, q, r) != null:
							one.wall = true
