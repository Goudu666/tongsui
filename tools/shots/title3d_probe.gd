extends SceneTree
## 开发时看标题页 3D 的探针：拍几帧（--at=秒,秒…）、量帧时间。
##   xvfb-run -a godot --path client --rendering-driver opengl3 --resolution 1920x1080 -s ../tools/shots/title3d_probe.gd -- --out=/tmp/t3 [--hold=0.5] [--perf]
const Title3D := preload("res://scripts/world3d/title3d.gd")
const Stage3D := preload("res://scripts/world3d/stage3d.gd")

var out := "/tmp/t3"
var hold := -1.0
var perf := false
var ats: Array = [3.0]
var keyart := false
var over := {}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out = a.trim_prefix("--out=")
		elif a.begins_with("--hold="): hold = float(a.trim_prefix("--hold="))
		elif a == "--perf": perf = true
		elif a == "--keyart": keyart = true
		elif a == "--close":
			# 近景看两个人的脸和姿势
			over["cam_from"] = [Vector3(1.6, 1.25, 2.6), Vector3(2.5, 1.0, 0.0)]
			over["cam_to"] = over["cam_from"]
			over["fov"] = 30.0
		elif a.begins_with("--set="):
			# --set=fog=0.002;ambient=0.25;sky_top=#334488
			for kv in a.trim_prefix("--set=").split(";"):
				var pr := kv.split("=")
				var v: Variant = pr[1]
				if str(v).begins_with("#"):
					v = Color(str(v))
				elif str(v).is_valid_float():
					v = float(v)
				over[pr[0]] = v
		elif a.begins_with("--at="):
			ats = []
			for s in a.trim_prefix("--at=").split(","):
				ats.append(float(s))
	DirAccess.make_dir_recursive_absolute(out)
	Stage3D.set_mode("on", false)
	_run()


func _run() -> void:
	var t3 := Title3D.new()
	t3.hold = hold
	if not over.is_empty():
		var sh: Dictionary = t3.shot.duplicate(true)
		sh.merge(over, true)
		t3.shot = sh
	if keyart:
		t3.quality = "keyart"
	root.add_child(t3)
	var t0 := Time.get_ticks_msec()
	await process_frame
	print("build ms ", Time.get_ticks_msec() - t0)
	var el := 0.0
	var k := 0
	var frames := 0
	var sum := 0.0
	var dc := 0.0
	var n := 0
	var t_meas := 0
	while k < ats.size():
		await process_frame
		el = t3.t
		frames += 1
		if perf and el > 1.5:
			if n == 0:
				t_meas = Time.get_ticks_usec()
			sum += Performance.get_monitor(Performance.TIME_PROCESS)
			dc += Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)
			n += 1
		if el >= float(ats[k]):
			await RenderingServer.frame_post_draw
			root.get_texture().get_image().save_png("%s/t_%05.1f.png" % [out, float(ats[k])])
			print("shot ", ats[k])
			k += 1
	if perf:
		var ms := (Time.get_ticks_usec() - t_meas) / 1000.0 / maxf(1.0, n)
		print("PERF title frame_ms=%.1f process_ms=%.2f draw_calls=%.0f frames=%d vram_total_MB=%.1f" % [ms, sum / maxf(1.0, n) * 1000.0, dc / maxf(1.0, n), n, Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576.0])
		print("prims ", Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME))
	quit()
