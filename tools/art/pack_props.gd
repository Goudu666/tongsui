extends SceneTree
## 把 build_props.py 写的 out/props.json 装成 client/art3d/props/props.res（MeshLibrary）。
##   godot --headless --path client -s ../tools/art/pack_props.gd
## 每件道具一个条目：网格第 0 面是东西（顶点色是 sRGB 原值），第 1 面是描边（胀大一圈的壳，只有位置）。

const OUT := "res://art3d/props/props.res"


func _initialize() -> void:
	var here := ProjectSettings.globalize_path("res://").path_join("../tools/art/out/props.json")
	var out := OUT
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--in="): here = a.trim_prefix("--in=")
		elif a.begins_with("--out="): out = a.trim_prefix("--out=")
	var d: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(here))
	var lib := MeshLibrary.new()
	var names := d.keys()
	names.sort()
	var id := 0
	for n: String in names:
		var p: Dictionary = d[n]
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		var v: Array = p.v
		var nn: Array = p.n
		var c: Array = p.c
		for i in range(0, v.size(), 3):
			st.set_color(Color(c[i], c[i + 1], c[i + 2]))
			st.set_normal(Vector3(nn[i], nn[i + 1], nn[i + 2]))
			st.add_vertex(Vector3(v[i], v[i + 1], v[i + 2]))
		st.index()
		var m := st.commit()
		var l: Array = p.l
		if not l.is_empty():
			var ls := SurfaceTool.new()
			ls.begin(Mesh.PRIMITIVE_TRIANGLES)
			for i in range(0, l.size(), 3):
				ls.add_vertex(Vector3(l[i], l[i + 1], l[i + 2]))
			ls.index()
			m = ls.commit(m)
		lib.create_item(id)
		lib.set_item_name(id, n)
		lib.set_item_mesh(id, m)
		id += 1
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(out.get_base_dir()))
	var e := ResourceSaver.save(lib, out, ResourceSaver.FLAG_COMPRESS)
	print("装好 %d 件：%s" % [id, error_string(e)])
	quit(0 if e == OK else 1)
