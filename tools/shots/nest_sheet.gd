extends SceneTree
## 攒家那页的小图：把 nest3d.gd 里每样东西单拍一张，拼成一张 client/art/nest/sheet.png（照 content/nest.yaml 的先后，一排八格，一格 192）。
## 添了东西、改了样子以后重跑一回：
##   xvfb-run -a -s "-screen 0 640x480x24" godot --path client --rendering-driver opengl3 -s ../tools/shots/nest_sheet.gd -- --out=client/art/nest/sheet.png
## 图要带 .import（compress/mode=1）：跑完 godot --headless --path client --import。格子数对不上 unit_nest 会报。
const Set3D := preload("res://scripts/world3d/set3d.gd")
const Nest := preload("res://scripts/world3d/nest3d.gd")
const CELL := 192
const COLS := 8


func _initialize() -> void:
	var out := "/tmp/sheet.png"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
	var items: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json")).nest.items
	var vp := SubViewport.new()
	vp.size = Vector2i(CELL, CELL) * 2
	vp.transparent_bg = true
	vp.own_world_3d = true
	vp.msaa_3d = Viewport.MSAA_4X
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var we := WorldEnvironment.new()
	we.environment = Environment.new()
	we.environment.background_mode = Environment.BG_COLOR
	we.environment.background_color = Color(0, 0, 0, 0)
	we.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	we.environment.ambient_light_color = Color(0.62, 0.60, 0.70)
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.light_color = Color(0.70, 0.66, 0.50)
	sun.look_at_from_position(Vector3(-3, 5, 5), Vector3.ZERO)
	vp.add_child(sun)
	var cam := Camera3D.new()
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	vp.add_child(cam)
	var sheet := Image.create(CELL * COLS, CELL * ceili(items.size() / float(COLS)), false, Image.FORMAT_RGBA8)
	await process_frame
	for i in items.size():
		var s := Set3D.new()
		vp.add_child(s)
		s._begin()
		var one := Nest.new()
		one.s = s
		one.root = s
		if str(items[i].id) == "lights":
			one._lights(1.6)
		else:
			one.call("_" + str(items[i].id))
		s._touch = []   # 地上那圈影子不要
		s._commit(s, false)
		var box := AABB()
		for c in s.get_children():
			if c is MeshInstance3D and c.mesh != null and c.name != "touch":
				var ab: AABB = c.transform * c.get_aabb()
				box = ab if box.size == Vector3.ZERO else box.merge(ab)
		var mid := box.get_center()
		cam.position = mid + Vector3(2.2, 2.4, 9.0)
		cam.look_at(mid)
		var w := 0.0
		var h := 0.0
		for j in 8:
			var p: Vector3 = cam.transform.affine_inverse() * box.get_endpoint(j)
			w = maxf(w, absf(p.x))
			h = maxf(h, absf(p.y))
		cam.size = maxf(w, h) * 2.0 * 1.06
		for f in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		var img := vp.get_texture().get_image()
		img.convert(Image.FORMAT_RGBA8)
		img.resize(CELL, CELL, Image.INTERPOLATE_LANCZOS)
		sheet.blit_rect(img, Rect2i(0, 0, CELL, CELL), Vector2i(i % COLS, i / COLS) * CELL)
		s.queue_free()
		await process_frame
	DirAccess.make_dir_recursive_absolute(out.get_base_dir())
	sheet.save_png(out)
	print("sheet ", items.size(), " → ", out)
	quit()
