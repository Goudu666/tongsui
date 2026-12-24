extends SceneTree
## 头上长东西（切线撞头）查一遍：每张图从头走到尾，隔一步站一站，数背景里有几条竖边、几件挂着的东西正好撞在头上。
## 「原来」是镜头不让，「让完」是照玩的时候站定以后横挪一步（clear3d.gd）。让完还撞的，镜头救不了，得挪那件东西。
##   godot --headless --path client -s ../tools/shots/tangents.gd -- [--scene=street,market] [--worst=12]
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const STEP := 60.0
const BAD := 1.0        ## 撞上的边够一整条，就算这一站头上长了东西
var scenes: Array = []
var worst := 12


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--scene="):
			scenes = Array(a.trim_prefix("--scene=").split(","))
		elif a.begins_with("--worst="):
			worst = int(a.trim_prefix("--worst="))
	_run()


func _run() -> void:
	Stage3D.Cine.steady = true
	Stage3D.set_mode("on", false)
	change_scene_to_file("res://scenes/main.tscn")
	for i in 3:
		await process_frame
	current_scene._start_preview()
	for i in 2:
		await process_frame
	var w: Node = current_scene.world
	w.set_stage("young")
	if scenes.is_empty():
		scenes = Stage3D.BUILDERS.keys()
	var left: Array = []
	var sum := [0, 0, 0]
	var slow := 0
	print("%-10s %5s %6s %6s %8s" % ["图", "站", "原来", "让完", "平均挪(米)"])
	for id: String in scenes:
		var sc: Dictionary = w.scenes[id]
		var me: Node2D = w.me()
		w.actors["mei" if w.my_role == "qing" else "qing"].visible = false
		me.position = Vector2(200.0, float((sc.floors as Array)[-1]))
		me.visible = true
		w._enter_scene(sc)
		w._frame_camera(sc)
		var st: Node = w.stage3d
		var n := [0, 0, 0]
		var gone := 0.0
		var x := 120.0
		while x < float(sc.width) - 120.0:
			me.position.x = w.off_seam(x)
			var t := Time.get_ticks_usec()
			w.settle_camera()
			slow = maxi(slow, Time.get_ticks_usec() - t)
			var after: float = st.head_hits(w.camera.position)
			var before: float = st.head_hits(w.camera.position - Vector2(w._clear_go, 0))
			n[0] += 1
			n[1] += int(before >= BAD)
			n[2] += int(after >= BAD)
			gone += absf(w._clear_go) / 100.0
			if after >= BAD:
				left.append([after, id, x])
			x += STEP
		for i in 3:
			sum[i] += n[i]
		print("%-10s %5d %5d%% %5d%% %8.2f" % [id, n[0], 100 * n[1] / n[0], 100 * n[2] / n[0], gone / n[0]])
	print("一共 %d 站：原来 %d%%，让完 %d%%；最慢的一回算了 %.1f 毫秒" % [sum[0], 100 * sum[1] / sum[0], 100 * sum[2] / sum[0], slow / 1000.0])
	left.sort_custom(func(a: Array, b: Array) -> bool: return a[0] > b[0])
	for q: Array in left.slice(0, worst):
		print("  还撞着：%s %d（%.1f 条边）" % [q[1], q[2], q[0]])
	quit()
