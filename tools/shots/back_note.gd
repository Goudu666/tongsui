extends SceneTree
## 背后贴条的定妆照：六个人每一身衣服，从背后拍，看纸贴没贴牢、压没压着头发、背着东西的贴没贴在外头（world3d/note3d.gd）。
##   xvfb-run -a godot --path client --rendering-driver opengl3 -s res://../tools/shots/back_note.gd -- --out=/tmp/note [--who=mei_teen] [--yaw=160] [--walk] [--inside] [--close]
## 一个人一张，一身衣服占一格。--inside：在屋里，背着的东西都搁下了。--draw=pig：换一张现成的画。
const Figure := preload("res://scripts/world3d/figure3d.gd")
const Note3D := preload("res://scripts/world3d/note3d.gd")
var opt := {"out": "/tmp/note", "who": "", "yaw": "168", "draw": "turtle"}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		var kv := a.trim_prefix("--").split("=")
		opt[kv[0]] = kv[1] if kv.size() > 1 else true
	DirAccess.make_dir_recursive_absolute(opt.out)
	_run()


static func _seasons(who: String) -> Array:
	var list := [""]
	for n in DirAccess.get_files_at("res://art3d/humans"):
		if n.begins_with(who + "_") and n.ends_with("_wear.glb.import"):
			list.append(n.trim_prefix(who + "_").trim_suffix("_wear.glb.import"))
	return list


func _run() -> void:
	var content: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	var ink: Array = []
	for d: Dictionary in content.prank.back.draws:
		if d.id == opt.draw:
			ink = d.ink.map(func(s: Variant) -> String: return "m" + str(s).substr(1))
	for who: String in ["qing_childhood", "mei_childhood", "qing_teen", "mei_teen", "qing_young", "mei_young"]:
		if opt.who != "" and who != opt.who:
			continue
		await _one(who, _seasons(who), ink)
	quit()


func _one(who: String, seasons: Array, ink: Array) -> void:
	var vp := SubViewport.new()
	vp.size = Vector2i(300 * seasons.size(), 640)
	vp.msaa_3d = Viewport.MSAA_4X
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Color("#b9ad98")
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.46, 0.43, 0.60)
	env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	var we := WorldEnvironment.new()
	we.environment = env
	vp.add_child(we)
	var sun := DirectionalLight3D.new()
	sun.rotation_degrees = Vector3(-38, -38, 0)
	sun.light_color = Color(0.54, 0.55, 0.34)
	vp.add_child(sun)
	var tall := 0.0
	var figs := []
	for i in seasons.size():
		var f := Figure.new()
		vp.add_child(f)
		f.build(who.get_slice("_", 0), who.get_slice("_", 1), {"season": seasons[i]})
		f.set_process(false)
		f.position.x = i - (seasons.size() - 1) * 0.5
		f.dir = 1
		f.walking = opt.has("walk")
		f.air = {"season": "autumn", "weather": "sun", "night": false, "inside": opt.has("inside")}
		f.phase = 0.12 + 0.1 * i
		for n in 20:
			f.animate(0.05)
		var t0 := Time.get_ticks_usec()
		Note3D.sync(f, ink)
		if i == 0:
			print(who, " 贴上去花了 %.1f 毫秒" % ((Time.get_ticks_usec() - t0) / 1000.0))
		f.rotation.y = deg_to_rad(float(opt.yaw)) - (f.j.root as Node3D).rotation.y
		tall = maxf(tall, f.height)
		figs.append(f)
	var gap := tall * 1.2 * 300.0 / 640.0
	for i in figs.size():
		figs[i].position.x = (i - (figs.size() - 1) * 0.5) * gap
	var cam := Camera3D.new()
	vp.add_child(cam)
	cam.projection = Camera3D.PROJECTION_ORTHOGONAL
	cam.size = tall * (0.62 if opt.has("close") else 1.2)
	cam.position = Vector3(0, tall * (0.72 if opt.has("close") else 0.52), 5)
	cam.current = true
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	vp.get_texture().get_image().save_png("%s/%s%s.png" % [opt.out, who, "_walk" if opt.has("walk") else ("_inside" if opt.has("inside") else "")])
	vp.queue_free()
	await process_frame
