extends SceneTree
## 拿拍照的镜头（photo_rig3d.gd）拍：给一份底片，洗一张照片。挑角度、定每张图能转多少、做宣传图都用它。
##   xvfb-run -a godot --path client --audio-driver Dummy --rendering-driver opengl3 --resolution 1280x720 -s ../tools/shots/photo3d.gd -- \
##     --out=/tmp/p --shots=photos.json [--only=a,b]
## photos.json：[{"name":"p1", "scene":"park", "x":900, "gap":90, "minute":1080, "stage":"young", "season":"autumn", "weather":"", "turn":0,
##   "frame":{"y":20, "p":5, "d":6, "l":35, "r":0, "b":0.4, "f":0}, "up":1.1, "turn_to":[0, 0], "pose":{"duet":"hands","t":3.2}}]
## --life=JSON：并进这份人生里的东西（自己的店照 part_work 摆）。
## --vistas[=park,river]：不给底片，把取景点（vistas.gd）一个个拍出来，文件名是 <图>_<第几个>。
##   up 镜头对着离地几米；aim [x, y, z] 直接给对准的点（米）；turn_to 两个人各转多少度（0 正对镜头，180 背对）；空镜头 gap 写 null、alone true。still true：两个人站定，每回拍出来一个样。
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const Rig := preload("res://scripts/world3d/photo_rig3d.gd")
const Vistas := preload("res://scripts/world3d/vistas.gd")
const Finder := preload("res://scripts/ui/photo_finder.gd")
const Light := preload("res://scripts/world/print_light.gd")
var out := "/tmp/p"
var path := ""
var only: Array = []
var shot_n := 0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		elif a.begins_with("--shots="): path = a.trim_prefix("--shots=")
		elif a.begins_with("--only="): only = a.trim_prefix("--only=").split(",")
	DirAccess.make_dir_recursive_absolute(out)
	_run()


func _vistas() -> Array:
	var want: Array = []
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--vistas="):
			want = Array(a.trim_prefix("--vistas=").split(","))
	var out_list: Array = []
	for id: String in Vistas.SPOTS:
		if not want.is_empty() and not id in want:
			continue
		var i := 0
		for v: Dictionary in Vistas.of(id):
			i += 1
			var side := [[0.0, 0.0], [70.0, -70.0], [180.0, 180.0]]
			var s := {"name": "%s_%d" % [id, i], "scene": id, "x": v.x, "gap": Vistas.GAP, "minute": v.m, "weather": v.w, "season": v.s if v.s != "" else "spring", "up": v.up,
				"frame": {"y": v.y, "p": v.p, "d": v.d, "l": v.l, "b": v.b, "k": v.k, "r": 0.0, "f": 0.0}, "pose": Finder.POSES[int(v.pose)],
				"turn_to": [side[int(v.turn[0])][0], side[int(v.turn[1])][1]]}
			if int(v.floor) >= 0:
				s.floor = v.floor
			out_list.append(s)
	return out_list


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	Stage3D.set_mode("on", false)
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(3)
	var main: Node = current_scene
	main._start_preview()
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--life="):   # 这份人生里记着什么：--life={"part_work":…}，自己的店照它摆
			main.life.merge(JSON.parse_string(a.trim_prefix("--life=")), true)
	var w: Node = main.world
	await _frames(2)
	var st: Node = w.stage3d
	st.layer = 100
	main.hud.visible = false
	var rig := Rig.new(st)
	st.add_child(rig)
	for s: Dictionary in (_vistas() if path == "" else JSON.parse_string(FileAccess.get_file_as_string(path))):
		if not only.is_empty() and not str(s.name) in only:
			continue
		var sc: Dictionary = w.scenes[str(s.scene)]
		var y := float(sc.floors[int(s.get("floor", sc.floors.size() - 1))])
		var me: Node2D = w.me()
		var other: Node2D = w.actors.mei
		me.position = Vector2(float(s.x), y)
		me.walk_target = me.position
		me.visible = not bool(s.get("alone", false))
		var gap: Variant = s.get("gap", 90)
		other.visible = gap != null
		other.position = Vector2(float(s.x) + (float(gap) if gap != null else 4000.0), y)
		other.net_target = other.position
		other.walk_target = other.position
		w._enter_scene(sc)
		w.set_stage(str(s.get("stage", "young")))
		w.set_season(str(s.get("season", "spring")), int(s.get("turn", 0)))
		var m := float(s.get("minute", 600))
		main._preview_minute = clampf(m, 390.0, 1320.0)
		st.lens = null
		w._frame_camera(sc)
		w.camera.reset_smoothing()
		st.borrow_air({})
		await _frames(3)
		st.borrow_air({"minute": m, "night": st.night_at(m), "weather": str(s.get("weather", ""))})
		var p: Dictionary = (s.get("pose", {}) as Dictionary).duplicate()
		var turn: Array = s.get("turn_to", [0, 0])
		p.turn = {"qing": deg_to_rad(float(turn[0])), "mei": deg_to_rad(float(turn[1]))}
		shot_n += 1
		p.n = shot_n
		st.pose = p
		st.hush = not bool(s.get("folks", false))
		var q: Node3D = st.figures.qing
		var a: Node3D = st.figures.mei
		if s.get("still", false):      # 新旧各拍一张好比：站着不做小动作，喘气、眨眼、换重心都从同一刻开始
			seed(7)
			for f: Node3D in [q, a]:
				f._seed = 1.7 if f == q else 3.1
				f._t = 0.0
				f._blink_t = 99.0
				f._actor().deck.only("")
				if f.muscles != null:
					f.muscles._t = 0.0
					f.muscles._rng.seed = 7
		for i in int((float(p.get("t", 1.0)) + 1.4) * 20.0):
			st._sync_actors(0.05)
			for f: Node3D in [q, a]:
				f.animate(0.05)
		rig.subjects = [q, a]
		var mid: Vector3 = (q.position + a.position) * 0.5 if gap != null else q.position
		rig.mark = mid + Vector3(0, float(s.get("up", 1.15)), 0)
		if s.has("aim"):
			rig.mark = Vector3(float(s.aim[0]), float(s.aim[1]), float(s.aim[2]))
		rig.load_frame(s.get("frame", {}))
		st.lens = rig
		for i in 4:
			await process_frame
		await RenderingServer.frame_post_draw
		root.get_texture().get_image().save_png("%s/%s.png" % [out, s.name])
		var info := RenderingServer.get_rendering_info
		print("%s：%d 面，%d 次绘制" % [s.name, info.call(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), info.call(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])
	quit()
