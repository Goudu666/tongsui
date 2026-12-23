extends SceneTree
## 把一张实时 3D 的图烘成 2D 底图（3D 跑不动的手机退回 2D 时看的就是它），出一整条透明底的 PNG；
## 切片、减色、写天空遮罩由 tools/art/bake2d.py 接着做（那里有整套命令）。
##   xvfb-run -a godot --path client --rendering-driver opengl3 --resolution 1280x720 -s ../tools/shots/bake2d.gd -- --scenes=yard,villa --out=/tmp/bake
## 镜头和旧底图同一个规矩（tools/art/diorama/README.md）：斜着往下看的正交，屏幕 x = x，越往后越往上挪一点（K = 0.28）。
## 人走的那条线（z = 0）落在地面 y = 760 上，出口、点位、灯的坐标都不用改。
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const K := 0.28
const TOP := -200.0
const BOTTOM := 1000.0
const GROUND := 760.0
const SLICE := 1024.0
const DEEP := 15.0  ## 再往后的不画：远处的城有 2D 自己的两层

var scenes: Array = []
var out := "/tmp/bake"


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		elif a.begins_with("--scenes="): scenes = Array(a.trim_prefix("--scenes=").split(","))
	DirAccess.make_dir_recursive_absolute(out)
	_run()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	Stage3D.Cine.steady = true
	Stage3D.set_mode("on", false)
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(3)
	var main: Node = current_scene
	main._start_preview()
	var w: Node = main.world
	await _frames(2)
	var tilt := atan(K)
	for id in scenes:
		var sc: Dictionary = w.scenes[id]
		for r in ["qing", "mei"]:
			w.actors[r].position = Vector2(float(sc.width) * 0.5, float(sc.floors[-1]))
			w.actors[r].visible = false
		w._enter_scene(sc)
		w.set_stage("teen")
		w.set_season("spring", 0)
		main._preview_minute = 640.0
		w._frame_camera(sc)
		await _frames(8)
		# 街坊、路人不进底图：他们在 2D 里有自己的一层
		w.street._spawn_wait = 1.0e9
		for f in w.street._people + w.street._walkers:
			f.queue_free()
		w.street._people = []
		w.street._walkers = []
		await _frames(2)
		var st: Node = w.stage3d
		if "parked" in st.set3d:
			st.set3d.parked = true
		# 夜里的光斑是加在画面上的板（glow3d.gd）：透明底上什么颜色也没加，却写进一块不透明的黑
		for mi: MeshInstance3D in st.set3d.find_children("*", "MeshInstance3D", true, false):
			var m := mi.material_override as ShaderMaterial
			if m != null and m.shader != null and m.shader.resource_path.ends_with("glow_card.gdshader"):
				mi.visible = false
		var vp := SubViewport.new()
		vp.world_3d = st.vp.world_3d if st.vp.world_3d != null else st.vp.find_world_3d()
		vp.transparent_bg = true
		vp.msaa_3d = Viewport.MSAA_4X
		# 斜着看，竖的会短一点（cos）：竖里少画几行，减色时拉回 1500，横竖就一样大了
		vp.size = Vector2i(1280, int(round(1500.0 * cos(tilt))))
		vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
		root.add_child(vp)
		var env: Environment = st.env.duplicate()
		env.background_mode = Environment.BG_COLOR
		env.background_color = Color(0, 0, 0, 0)
		var cam := Camera3D.new()
		cam.projection = Camera3D.PROJECTION_ORTHOGONAL
		cam.keep_aspect = Camera3D.KEEP_HEIGHT
		cam.size = (BOTTOM - TOP) / 100.0 * cos(tilt)
		cam.near = 0.1
		cam.environment = env
		vp.add_child(cam)
		cam.current = true
		var n := int(ceil(float(sc.width) / SLICE))
		for i in n:
			var cx := (i + 0.5) * SLICE / 100.0
			# 画面正中对着世界 y = (TOP+BOTTOM)/2，z = 0
			var mid := Vector3(cx, (GROUND - (TOP + BOTTOM) * 0.5) / 100.0, 0.0)
			var back := Vector3(0, sin(tilt), cos(tilt))
			cam.position = mid + back * 14.0
			cam.rotation = Vector3(-tilt, 0, 0)
			cam.far = 14.0 + DEEP
			# 灯、影子跟着镜头走：真镜头也挪过去
			w.actors.qing.position.x = clampf(cx * 100.0, 400.0, float(sc.width) - 400.0)
			w.me().position.x = w.actors.qing.position.x
			w._frame_camera(sc)
			w.camera.reset_smoothing()
			await _frames(5)
			await RenderingServer.frame_post_draw
			vp.get_texture().get_image().save_png("%s/%s_%d.png" % [out, id, i])
		# 夜里 2D 自己点灯（print_light）：灯挂在哪照 3D 的抄一份
		var lamps := []
		for l in st.set3d.lamps:
			var at: Vector3 = l[0].position
			lamps.append([roundi(at.x * 100.0), roundi(GROUND - at.y * 100.0 + at.z * 100.0 * K), float(l[0].omni_range), float(l[0].get_meta("day", 0.0))])
		var jf := FileAccess.open("%s/%s.json" % [out, id], FileAccess.WRITE)
		jf.store_string(JSON.stringify({"width": sc.width, "lamps": lamps}))
		jf.close()
		print("bake ", id, " ", n)
		vp.queue_free()
		for r in ["qing", "mei"]:
			w.actors[r].visible = true
		await _frames(1)
	quit()
