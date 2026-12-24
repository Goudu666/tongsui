extends SceneTree
## 脸有没有被前面的东西挡住：每张图从左走到右，走一步停一下，从镜头往脸上拉几条线，看线让不让柱子、树、门框截住。
##   xvfb-run -a godot --path client --rendering-driver opengl3 --resolution 1280x720 -s ../tools/shots/hidden3d.gd -- [--scene=villa,compound] [--step=20]
## 不写 --scene 就把每张图都走一遍。打出来的是一段一段的站位（像素，和 shots.json 的 x 一样），还有挡在前头的那一点离人多远、多高。
## 人自己走过柱子后头，挡一下是对的（像过廊柱）；一段宽过 40 像素，站定了脸就没了，要挪。退出码是 1。
## 只查不会动的布景。画面边上的不算：站在那儿镜头会跟过来。
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const WIDE := 40.0
var scenes: Array = []
var step := 20.0


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			scenes = Array(a.trim_prefix("--scene=").split(","))
		elif a.begins_with("--step="):
			step = float(a.trim_prefix("--step="))
	_run()


func _run() -> void:
	preload("res://scripts/world3d/director3d.gd").on = false
	Stage3D.Cine.steady = true
	Stage3D.set_mode("on", false)
	change_scene_to_file("res://scenes/main.tscn")
	for i in 3:
		await process_frame
	var main: Node = current_scene
	main._start_preview()
	for i in 2:
		await process_frame
	var w: Node = main.world
	var st: Node = w.stage3d
	main.hud.visible = false
	st.vp.scaling_3d_scale = 0.125
	st.vp.msaa_3d = Viewport.MSAA_DISABLED
	var bad := 0
	for id: String in scenes if not scenes.is_empty() else Stage3D.BUILDERS.keys():
		var sc: Dictionary = w.scenes[id]
		for fl: float in sc.floors:
			for r in ["qing", "mei"]:
				_stand(w.actors[r], Vector2(60.0, fl))
			w.set_season("summer", 0)
			w._enter_scene(sc)
			for i in 6:
				await process_frame
			var front := _front(st)
			for tall: Array in [["孩子", 1.33], ["大人", 1.98]]:
				var run := []
				var x := 60.0
				while x <= float(sc.width) - 60.0:
					_stand(w.me(), Vector2(x, fl))
					w._frame_camera(sc)
					w.settle_camera()
					w.camera.reset_smoothing()
					st._sync_camera()
					var hit := _blocked(front, st.cam.position, st.to3d(Vector2(x, fl)) + Vector3(0.0, tall[1], 0.12)) if front != null else Vector3.INF
					if hit != Vector3.INF:
						run.append([x, hit])
					if (hit == Vector3.INF or x + step > float(sc.width) - 60.0) and not run.is_empty():
						bad += _tell(id, sc.floors.find(fl), tall[0], run)
						run = []
					x += step
	print("宽过 %d 像素的：%d 处" % [int(WIDE), bad])
	quit(1 if bad > 0 else 0)


func _stand(a: Node2D, at: Vector2) -> void:
	a.position = at
	a.walk_target = at
	a.net_target = at
	a.visible = true


func _tell(id: String, floor_i: int, who: String, run: Array) -> int:
	var wide: float = run[-1][0] - run[0][0] + step
	var h: Vector3 = run[run.size() / 2][1]
	print("%s%-10s 第%d层 %s  x %d–%d  挡在 (%.2f, %.2f, %.2f)" % ["! " if wide > WIDE else "  ", id, floor_i, who, run[0][0], run[-1][0], h.x, h.y, h.z])
	return 1 if wide > WIDE else 0


## 站在人前头的三角形，收成一张网，好拉线
func _front(st: Node) -> TriangleMesh:
	var faces := PackedVector3Array()
	for mi: MeshInstance3D in st.set3d.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not mi.is_visible_in_tree() or mi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY:
			continue
		var box := mi.global_transform * mi.get_aabb()
		if box.end.z < 0.3 or box.end.y < st.set3d.global_position.y - 20.0:
			continue
		var at := mi.global_transform
		var f := mi.mesh.get_faces()
		for i in range(0, f.size(), 3):
			var a := at * f[i]
			var b := at * f[i + 1]
			var c := at * f[i + 2]
			if maxf(a.z, maxf(b.z, c.z)) > 0.3:
				faces.append_array([a, b, c])
	if faces.is_empty():
		return null
	var t := TriangleMesh.new()
	return t if t.create_from_faces(faces) else null


## 脸上五点（眉心、两颊、额头、下巴）里挡了两点以上，就算看不清脸
func _blocked(front: TriangleMesh, eye: Vector3, face: Vector3) -> Vector3:
	var n := 0
	var at := Vector3.INF
	for d: Vector2 in [Vector2.ZERO, Vector2(-0.11, 0.0), Vector2(0.11, 0.0), Vector2(0.0, 0.14), Vector2(0.0, -0.14)]:
		var hit := front.intersect_segment(eye, face + Vector3(d.x, d.y, 0.18))
		if not hit.is_empty():
			n += 1
			at = hit.position
	return at if n >= 2 else Vector3.INF
