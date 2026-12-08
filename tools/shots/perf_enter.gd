extends SceneTree
## 换图那一下主线程卡多久（整个 _enter_scene）、长大换外观卡多久、贴图占多少显存。前后对比用：两棵树各跑一遍。
##   xvfb-run -a godot --path client --rendering-driver opengl3 --resolution 960x540 -s ../tools/shots/perf_enter.gd -- [--mode=on|off] [--warm]
## --mode=off 全走 2D；--warm 先像按了出口那样在后台预读（world_view._prewarm），等四帧人再过去。
## 云容器里是软件渲染：毫秒数是这台机器 CPU 上的，手机要慢几倍，看前后的倍数；显存（tex_MB）和分辨率有关，960×540 下量的。
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
var main: Node
var mode3d := "on"
var warm := false
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mode="): mode3d = a.trim_prefix("--mode=")
		elif a == "--warm": warm = true
	_run()
func _frames(n: int) -> void:
	for i in n:
		await process_frame
func _mem() -> String:
	return "tex_MB=%.0f" % (Performance.get_monitor(Performance.RENDER_TEXTURE_MEM_USED) / 1048576.0)
func _run() -> void:
	Stage3D.set_mode(mode3d, false)
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(5)
	main = current_scene
	var t0 := Time.get_ticks_usec()
	main._start_preview()
	print("ENTER start_preview_ms=%.0f" % ((Time.get_ticks_usec() - t0) / 1000.0))
	await _frames(6)
	var w: Node = main.world
	print("ENTER after start ", _mem())
	for round in 2:
		for id in ["street", "building", "street", "river", "seaside", "village", "street", "rental", "street"]:
			var sc: Dictionary = w.scenes.get(id, {})
			if sc.is_empty():
				continue
			var me: Node2D = w.me()
			var to := Vector2(float(sc.width) * 0.45, float(sc.floors[-1]))
			var wait_ms := 0.0
			if warm and w.has_method("_prewarm"):
				w._prewarm({"arrive": [to.x, to.y]})
				var tw := Time.get_ticks_usec()
				await _frames(4)  # 服务器把人挪过去之前的那几帧
				wait_ms = (Time.get_ticks_usec() - tw) / 1000.0
			me.position = to
			me.walk_target = me.position
			var t := Time.get_ticks_usec()
			w._enter_scene(sc)
			var ms := (Time.get_ticks_usec() - t) / 1000.0
			await _frames(4)
			print("ENTER r%d %-9s sync_ms=%.1f %s 3d=%s warm_wait=%.0f" % [round, id, ms, _mem(), w.stage3d.active(), wait_ms])
	for st in ["teen", "young"]:
		var t := Time.get_ticks_usec()
		w.set_stage(st)
		print("ENTER set_stage %s ms=%.1f (3D 的图上)" % [st, (Time.get_ticks_usec() - t) / 1000.0])
		await _frames(2)
	var sea: Dictionary = w.scenes["seaside"]
	w.me().position = Vector2(float(sea.width) * 0.45, float(sea.floors[-1]))
	w.me().walk_target = w.me().position
	w._enter_scene(sea)
	await _frames(2)
	for st in ["middle", "old"]:
		var t := Time.get_ticks_usec()
		w.set_stage(st)
		print("ENTER set_stage %s ms=%.1f (2D 的图上)" % [st, (Time.get_ticks_usec() - t) / 1000.0])
		await _frames(2)
	quit()
