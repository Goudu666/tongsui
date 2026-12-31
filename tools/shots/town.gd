extends SceneTree
## 全 3D 那片街的截图和账（docs/TOWN3D.md）。
##   xvfb-run -a godot --path client -s ../tools/shots/town.gd --resolution 1280x720 -- --spec=某.json --out=某目录 [--phone] [--bare]
## spec 是一张单子：{"minute": 600, "season": "summer", "weather": "", "shots": [{"name": , "at": [x, y], "yaw": 往东为正的度数, "who": "mei:childhood", "pitch": 5, "high": 米, "back": 米, "minute": , "to": [x, y]}]}
## 位置都用总平面图的坐标（y 往北）。写了 to 就朝那一点看。--bare 不放人

const Town := preload("res://scripts/town3d/town3d.gd")
const Air := preload("res://scripts/town3d/town_air3d.gd")
const Figure := preload("res://scripts/world3d/figure3d.gd")

var out := "/tmp/town"
var spec := {}
var bare := false


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--spec="):
			spec = JSON.parse_string(FileAccess.get_file_as_string(a.trim_prefix("--spec=")))
		elif a == "--bare":
			bare = true
	DirAccess.make_dir_recursive_absolute(out)
	_run()


func _run() -> void:
	await process_frame
	RenderingServer.render_loop_enabled = false      # 云端没显卡：搭和摆的时候不画，拍之前才开
	var air := Air.new()
	root.add_child(air)
	air.size_to(root.size)
	var town := Town.new()
	var t0 := Time.get_ticks_msec()
	air.world.add_child(town)
	air.town = town
	town.build_town(str(spec.get("season", "summer")))
	print("BUILD %d ms, %d 面" % [Time.get_ticks_msec() - t0, town.tris])
	if OS.get_cmdline_user_args().has("--count"):
		var by := {}
		for m: MeshInstance3D in town.find_children("*", "MeshInstance3D", true, false):
			var k := str(m.name).get_slice("_", 0) + ("*" if m.cast_shadow == 0 else "")
			var n := 0
			for i in m.mesh.get_surface_count():
				n += (m.mesh as Mesh).surface_get_arrays(i)[Mesh.ARRAY_INDEX].size() / 3 if (m.mesh as Mesh).surface_get_arrays(i)[Mesh.ARRAY_INDEX] != null else 0
			by[k] = by.get(k, 0) + n
		var ks := by.keys()
		ks.sort_custom(func(a: String, c: String) -> bool: return by[a] > by[c])
		for k: String in ks.slice(0, 16):
			print("COUNT %s %d" % [k, by[k]])
	air.mood = str(spec.get("mood", "child"))
	var folks := {}
	for s: Dictionary in spec.shots:
		var me := Vector3(float(s.at[0]), 0, -float(s.at[1]))
		var who := str(s.get("who", spec.get("who", "mei:childhood")))
		var kid := who.ends_with("childhood")
		var yaw := deg_to_rad(float(s.get("yaw", 0.0)))
		if s.has("to"):
			yaw = atan2(float(s.to[0]) - float(s.at[0]), float(s.to[1]) - float(s.at[1]))
		for f: Node3D in folks.values():
			f.visible = false
		if not bare and who != "none":
			if not folks.has(who):
				var f := Figure.new()
				air.world.add_child(f)
				f.build(who.get_slice(":", 0), who.get_slice(":", 1), {"season": str(spec.get("season", "summer"))})
				f.set_process(false)
				f.scale = Vector3.ONE * 1.3
				folks[who] = f
				air.figures.append(f)
			var f: Node3D = folks[who]
			f.visible = true
			f.position = me
			f.walking = bool(s.get("walk", true))
			for i in 12:
				f.animate(0.05)
			f.rotation.y = PI - yaw + deg_to_rad(float(s.get("turn", 0.0)))
		air.clock(float(s.get("minute", spec.get("minute", 600))), str(s.get("weather", spec.get("weather", ""))), spec.get("season", "") == "winter" and bool(spec.get("snow", false)))
		town.near_lamps(me)
		var high := float(s.get("high", 1.0 if kid else 1.75))
		var back := town.room_for(me, -Vector3(sin(yaw), 0, -cos(yaw)), float(s.get("back", 3.4 if kid else 4.4)), high)
		air.follow(me, yaw, deg_to_rad(float(s.get("pitch", 0.0))), high, back)
		for f: Node3D in folks.values():      # 贴得太近就不画人，免得挡住半个画面
			f.visible = f.visible and back > 1.4
		if s.has("eye"):      # 随便放的机位：[x, y, 高]，看着 look
			air.cam.look_at_from_position(Vector3(s.eye[0], s.eye[2], -float(s.eye[1])), Vector3(s.look[0], s.look[2], -float(s.look[1])), Vector3.UP)
			air.eyes(Vector3(s.look[0], 0, -float(s.look[1])), Vector3(float(s.look[0]) - float(s.eye[0]), 0, float(s.eye[1]) - float(s.look[1])).normalized())
		RenderingServer.render_loop_enabled = true
		for i in 2:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, s.name], 0.9)
		RenderingServer.render_loop_enabled = false
		var rid := air.vp.get_viewport_rid()
		var info := func(kind: int, what: int) -> int: return RenderingServer.viewport_get_render_info(rid, kind, what)
		print("SHOT %s 面 %d+影%d 绘制 %d+影%d" % [s.name, info.call(0, 1), info.call(1, 1), info.call(0, 2), info.call(1, 2)])
	quit()
