extends SceneTree
## 道具样张：把 props.res 里的东西排成几排，用游戏里那套料和描边拍下来。
##   xvfb-run -a godot --path client --rendering-driver opengl3 --resolution 1920x1080 -s ../tools/shots/props3d.gd -- --out=/tmp/props [--only=sofa,cat_sit] [--cols=8] [--rows=4] [--lib=res://art3d/props/scans.res]
const Set3D := preload("res://scripts/world3d/set3d.gd")


func _initialize() -> void:
	var out := "/tmp/props"
	var only: Array = []
	var cols := 8
	var rows := 4
	var from := Set3D.PROPS_PATH
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		elif a.begins_with("--only="): only = Array(a.trim_prefix("--only=").split(","))
		elif a.begins_with("--cols="): cols = int(a.trim_prefix("--cols="))
		elif a.begins_with("--lib="): from = a.trim_prefix("--lib=")
		elif a.begins_with("--rows="): rows = int(a.trim_prefix("--rows="))
	DirAccess.make_dir_recursive_absolute(out)
	var lib: MeshLibrary = load(from)
	var names: Array = []
	for id in lib.get_item_list():
		if only.is_empty() or lib.get_item_name(id) in only:
			names.append(lib.get_item_name(id))
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color("#f6f1e6")
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.46, 0.44, 0.60)
	root.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(0.54, 0.54, 0.38)
	sun.light_energy = 1.0
	sun.shadow_enabled = true
	sun.look_at_from_position(Vector3(-3, 5, 4), Vector3.ZERO)
	root.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = rows * 2.2
	cam.position = Vector3(cols * 1.1 - 1.1, -rows * 1.1 + 2.2, 0) + Vector3(-2.4, 3.2, 12)
	root.add_child(cam)
	await process_frame
	cam.look_at(Vector3(cols * 1.1 - 1.1, -rows * 1.1 + 2.2, 0))
	var page := 0
	for p0 in range(0, names.size(), cols * rows):
		var s := Set3D.new()
		root.add_child(s)
		s._begin()
		for i in mini(cols * rows, names.size() - p0):
			var n: String = names[p0 + i]
			var ab := lib.get_item_mesh(lib.find_item_by_name(n)).get_aabb()
			var k := 1.75 / maxf(ab.size.x, maxf(ab.size.y, ab.size.z))
			var at := Vector3((i % cols) * 2.2, -(i / cols) * 2.2 + 1.1, 0)
			s.prop(n, at - ab.get_center() * k, 0.0, k)
			var l := Label3D.new()
			l.text = n
			l.pixel_size = 0.006
			l.modulate = Color("#14121a")
			l.outline_size = 0
			l.position = at + Vector3(0, -1.02, 0.9)
			s.add_child(l)
		s._commit(s)
		for i in 4:
			await process_frame
		root.get_texture().get_image().save_png("%s/props_%d.png" % [out, page])
		page += 1
		s.queue_free()
		await process_frame
	quit()
