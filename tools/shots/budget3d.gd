extends SceneTree
## 手机的账：每张图一屏多少面、多少次绘制、显卡每帧要算多少个蒙皮的点、网格和贴图各占多少显存、搭图要多久、
## 一帧里脚本自己花多少毫秒。帧率在软件渲染器上没有意义，这些数在哪台机器上量都一样（毫秒数除外，看相对的）。
##   xvfb-run -a godot --path client --rendering-driver opengl3 --resolution 1920x1080 \
##     -s ../tools/shots/budget3d.gd -- --phone [--quick] [--scene=street,market] [--minute=600] [--shot=/tmp/看图]
## --do=learn_swim 让两个人都做着这件事再量（游泳、打羽毛球）。
## --season=winter 换个季节量（冬天的树画的是细枝，不是树冠）。
## 不写 --scene 就把 29 张图都量一遍。--phone 是照手机的档位（docs/STAGE3D.md「手机上」）。
## --quick 只数不看：3D 缩到八分之一画（减面、头多大照原来的尺寸算，数出来一样），没有显卡的机器上快好几倍。
## 超了预算的后头标一个「!」，有一项超了退出码就是 1。
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
## 一屏的预算（手机档）：面、绘制次数、蒙皮的点、贴图 MB、网格 MB。按最挤的早市算：五个人同框，正好都在做表情
const CAP := {"tris": 420000, "draws": 700, "skin": 100000, "tex": 200, "mesh": 120}
var scenes: Array = []
var minute := 600.0
var shot := ""
var quick := false
var act := ""
var season := ""


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			scenes = Array(a.trim_prefix("--scene=").split(","))
		elif a.begins_with("--minute="):
			minute = float(a.trim_prefix("--minute="))
		elif a.begins_with("--shot="):
			shot = a.trim_prefix("--shot=")
		elif a.begins_with("--do="):
			act = a.trim_prefix("--do=")
		elif a.begins_with("--season="):
			season = a.trim_prefix("--season=")
		elif a == "--quick":
			quick = true
	_run()


func _run() -> void:
	Stage3D.Cine.steady = true
	Stage3D.set_mode("on", false)
	change_scene_to_file("res://scenes/main.tscn")
	for i in 3:
		await process_frame
	var main: Node = current_scene
	main._start_preview()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--life="):   # 并进这份人生里的东西：自己的店照 part_work 摆，空屋子量不出它的重
			main.life.merge(JSON.parse_string(a.trim_prefix("--life=")), true)
	for i in 2:
		await process_frame
	var w: Node = main.world
	main.hud.visible = false
	w.set_stage("young")
	if season != "":
		w.set_season(season, 0)
	if quick:
		w.stage3d.vp.scaling_3d_scale = 0.125
		w.stage3d.vp.msaa_3d = Viewport.MSAA_DISABLED
	if scenes.is_empty():
		scenes = Stage3D.BUILDERS.keys()
	if shot != "":
		DirAccess.make_dir_recursive_absolute(shot)
	var over := false
	print("%-10s %8s %6s %8s %5s %6s %6s %8s %8s %8s" % ["图", "面", "绘制", "蒙皮点", "人", "贴图MB", "网格MB", "搭图ms", "摆人ms", "脚本ms"])
	for id: String in scenes:
		var sc: Dictionary = w.scenes[id]
		var y := float((sc.floors as Array)[-1])
		var x := float(sc.width) * 0.45
		for r in ["qing", "mei"]:
			var a: Node2D = w.actors[r]
			a.position = Vector2(x + (0.0 if r == "qing" else 130.0), y)
			a.walk_target = a.position
			a.net_target = a.position
			a.visible = true
			if act != "":
				a.doing = act
				a.action_label = act
		main._preview_minute = minute
		var t0 := Time.get_ticks_usec()
		w._enter_scene(sc)
		var built := (Time.get_ticks_usec() - t0) / 1000.0
		w._frame_camera(sc)
		w.settle_camera()   # 走着的时候那么近
		w.camera.reset_smoothing()
		var t1 := Time.get_ticks_usec()
		await process_frame
		await process_frame
		var peopled := (Time.get_ticks_usec() - t1) / 1000.0
		for i in 40:  # 手机档的街坊是后台读好了一帧露一个：等人到齐
			main._preview_minute = minute
			await process_frame
			if i > 4 and w.stage3d.folk_figs.size() >= w.street._people.size() + w.street._walkers.size():
				break
		# 脚本这一帧花多久：从一帧开头到交给渲染之前
		var script_ms := 0.0
		var st: Node = w.stage3d
		var people := 0
		for f: Node3D in st.figures.values() + st.folk_figs.values():
			if f.visible:
				people += 1
		for i in 20:
			await process_frame
			var a := Time.get_ticks_usec()
			await RenderingServer.frame_pre_draw
			script_ms += (Time.get_ticks_usec() - a) / 1000.0
		for f: Node3D in st.folk_figs.values():
			if Stage3D.phone() and f._worn.has("cloth") and not f._packs.has("cloth"):
				print("✗ 街坊的模型是旧脚本导的，蒙皮点会多数两万：跑 tools/ci/import_cache.sh check，再重新导入")
				over = true
				break
		var info := RenderingServer.get_rendering_info
		var now := {
			"tris": info.call(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), "draws": info.call(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME),
			"skin": _skinned(st), "tex": info.call(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576, "mesh": info.call(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576}
		var mark := {}
		for k: String in now:
			mark[k] = str(now[k]) + ("!" if now[k] > CAP[k] else "")
			over = over or now[k] > CAP[k]
		print("%-10s %8s %6s %8s %5d %6s %6s %8.0f %8.0f %8.1f" % [id, mark.tris, mark.draws, mark.skin, people, mark.tex, mark.mesh, built, peopled, script_ms / 20.0])
		if shot != "":
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_jpg("%s/%s.jpg" % [shot, id], 0.92)
	quit(1 if over else 0)


## 这一帧露着面的人，显卡一共要蒙多少个点（省面的档位省不掉这一步：点是整张网格一起算的）
func _skinned(st: Node) -> int:
	var n := 0
	for f: Node3D in st.figures.values() + st.folk_figs.values():
		if not f.visible:
			continue
		for mi: MeshInstance3D in f.find_children("*", "MeshInstance3D", true, false):
			if mi.skin == null or not mi.is_visible_in_tree():
				continue
			for s in mi.mesh.get_surface_count():
				var v: int = (mi.mesh as ArrayMesh).surface_get_array_len(s)
				var keys := 0
				for b in mi.get_blend_shape_count():
					keys += 1 if absf(mi.get_blend_shape_value(b)) > 0.00001 else 0
				n += v * (1 + keys + (1 if mi.get_blend_shape_count() > 0 else 0))
	return n
