extends SceneTree
## 地铁站的截图和账（docs/METRO3D.md）。写法跟 town.gd 一样，位置是站自己的坐标：
##   xvfb-run -a godot --path client -s ../tools/shots/metro.gd --resolution 1280x720 -- --spec=某.json --out=某目录 [--phone] [--settle] [--count]
## spec：{"minute": 720, "stop": 1, "shots": [{"name": , "at": [x, y, z], "yaw": 往东为正, 0 朝北, "who": "mei:young" / "none", "pitch": , "high": , "back": , "train": 1 / -1 / 0, "ride": 关门以后几秒}]}
## 写了 eye、look 就是随便放的机位

const Metro := preload("res://scripts/metro3d/metro3d.gd")
const Air := preload("res://scripts/town3d/town_air3d.gd")
const Figure := preload("res://scripts/world3d/figure3d.gd")

var out := "/tmp/metro"
var spec := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a.begins_with("--spec="):
			spec = JSON.parse_string(FileAccess.get_file_as_string(a.trim_prefix("--spec=")))
	DirAccess.make_dir_recursive_absolute(out)
	_run()


func _run() -> void:
	await process_frame
	RenderingServer.render_loop_enabled = false
	var air := Air.new()
	root.add_child(air)
	air.size_to(root.size)
	if spec.has("mouth"):
		await _mouth(air)
		quit()
		return
	var metro := Metro.new()
	air.world.add_child(metro)
	var t0 := Time.get_ticks_msec()
	metro.era = str(spec.get("era", "old"))
	metro.build(Metro.LINE_2 if int(spec.get("line", 1)) == 2 else Metro.LINE_1, int(spec.get("stop", 1)))
	metro.running = false
	print("BUILD %d ms, 站 %d 面, 车 %d 面" % [Time.get_ticks_msec() - t0, metro.hall.tris, metro.car.tris])
	if OS.get_cmdline_user_args().has("--count"):
		for who: Node in [metro.hall, metro.car]:
			var by := {}
			for m: MeshInstance3D in who.find_children("*", "MeshInstance3D", true, false):
				var k := str(m.name).get_slice("_", 0)
				var n := 0
				for i in m.mesh.get_surface_count():
					var ix: Variant = m.mesh.surface_get_arrays(i)[Mesh.ARRAY_INDEX]
					n += (ix as PackedInt32Array).size() / 3 if ix != null else (m.mesh.surface_get_arrays(i)[0] as PackedVector3Array).size() / 3
				by[k] = by.get(k, 0) + n
			var ks := by.keys()
			ks.sort_custom(func(a: String, c: String) -> bool: return by[a] > by[c])
			for k: String in ks.slice(0, 14):
				print("COUNT %s %s %d" % [who.name, k, by[k]])
	var folks := {}
	for s: Dictionary in [spec.shots[0]] + (spec.shots as Array):
		if s.has("stop"):
			metro.arrive_at(int(s.stop))
		var tr := int(s.get("train", spec.get("train", 0)))
		metro.car.visible = tr != 0
		if tr != 0:
			metro._park(tr, bool(s.get("open", true)))
			metro._slide_train(float(s.get("slide", 0.0)))
		var me := Vector3(s.at[0], s.at[1], s.at[2]) if s.has("at") else Vector3.ZERO
		var who := str(s.get("who", spec.get("who", "mei:young")))
		var yaw := deg_to_rad(float(s.get("yaw", 0.0)))
		for f: Node3D in folks.values():
			f.visible = false
		if who != "none":
			if not folks.has(who):
				var f := Figure.new()
				air.world.add_child(f)
				f.build(who.get_slice(":", 0), who.get_slice(":", 1), {"season": "autumn"})
				f.set_process(false)
				f.scale = Vector3.ONE * 1.3
				folks[who] = f
				air.figures.append(f)
			var f: Node3D = folks[who]
			f.visible = true
			f.position = me
			f.walking = bool(s.get("walk", true))
			f.heading = 0.0
			f.place = {"yaw": 0.0}
			f.phase = 0.12
			for i in 12:
				f.animate(0.05)
			f.rotation.y = PI - yaw + deg_to_rad(float(s.get("turn", 0.0)))
		metro.dress(air, float(s.get("minute", spec.get("minute", 720))), str(s.get("weather", "")))
		metro.hall.roll(0.3)
		var high := float(s.get("high", 1.75))
		var back := metro.room_for(me, -Vector3(sin(yaw), 0, -cos(yaw)), float(s.get("back", 4.4)), high)
		air.follow(me, yaw, deg_to_rad(float(s.get("pitch", 0.0))), high, back)
		if s.has("eye"):
			air.cam.look_at_from_position(Vector3(s.eye[0], s.eye[1], s.eye[2]), Vector3(s.look[0], s.look[1], s.look[2]), Vector3.UP)
			air.eyes(Vector3(s.look[0], 0, s.look[2]), Vector3(float(s.look[0]) - float(s.eye[0]), 0, float(s.look[2]) - float(s.eye[2])).normalized())
		if s.has("ride"):      # 开出来几秒
			metro._park(tr, false)
			metro._me = me
			metro.state = "open"
			metro.clock = metro.GO
			metro._lock(true)
			metro.running = true
			for i in int(float(s.ride) * 30.0):
				metro._train(1.0 / 30.0)
			metro.running = false
			print("RIDE %s %s %.1f 米 %.1f 米每秒 到%s" % [s.name, metro.state, metro._gone, metro._speed, metro.stop_now()["名"]])
		metro.walk_to(0.02, me, air.cam.global_position)
		RenderingServer.render_loop_enabled = true
		for i in (12 if OS.get_cmdline_user_args().has("--settle") else 2):
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, s.name], 0.9)
		RenderingServer.render_loop_enabled = false
		var rid := air.vp.get_viewport_rid()
		var info := func(kind: int, what: int) -> int: return RenderingServer.viewport_get_render_info(rid, kind, what)
		print("SHOT %s 面 %d+影%d 绘制 %d+影%d" % [s.name, info.call(0, 1), info.call(1, 1), info.call(0, 2), info.call(1, 2)])
	quit()


## 街边的地铁口：摆在门前街上看一眼。spec.mouth = [x, y（平面图）, 转几度]，deep 多深，era 哪一套，fence 围着，镜头写 eye / look（引擎坐标）
func _mouth(air: Node) -> void:
	var town := preload("res://scripts/town3d/town3d.gd").new()
	air.world.add_child(town)
	air.town = town
	town.era = str(spec.get("era", "old"))
	town.build_town("summer")
	var q: Array = spec.mouth
	var pos := Vector3(q[0], 0.0, -float(q[1]))
	var mouth := preload("res://scripts/town3d/metro_mouth.gd")
	var what := {"名": "东大街", "字": "A", "色": "#D9364F", "深": float(spec.get("deep", mouth.DEEP))}
	if spec.get("fence", false):
		mouth.fence(town, pos, deg_to_rad(float(q[2])), what)
	else:
		mouth.build(town, pos, deg_to_rad(float(q[2])), what)
	town.flush()
	for s: Dictionary in spec.shots:
		air.clock(float(s.get("minute", 720)), str(s.get("weather", "")))
		town.near_lamps(pos)
		var eye := pos + Vector3(s.eye[0], s.eye[1], s.eye[2])
		var look := pos + Vector3(s.look[0], s.look[1], s.look[2])
		air.follow(look, atan2(look.x - eye.x, -(look.z - eye.z)))
		air.cam.look_at_from_position(eye, look, Vector3.UP)
		air.eyes(look, Vector3(look.x - eye.x, 0, look.z - eye.z).normalized())
		RenderingServer.render_loop_enabled = true
		for i in 3:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_jpg("%s/%s.jpg" % [out, s.name], 0.9)
		RenderingServer.render_loop_enabled = false
