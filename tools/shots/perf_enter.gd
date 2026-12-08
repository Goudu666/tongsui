extends SceneTree
## 换图那一下主线程卡多久（整个 _enter_scene）、长大换外观卡多久、贴图占多少显存。前后对比用：两棵树各跑一遍。
##   xvfb-run -a godot --path client --rendering-driver opengl3 --resolution 960x540 -s ../tools/shots/perf_enter.gd -- [--mode=on|off] [--warm[=毫秒]]
## --mode=off 全走 2D；--warm 先在后台预读（world_view._prewarm），按墙上的钟等这么多毫秒（默认 150）人再过去。
## 等的是固定毫秒不是几帧：软件渲染一帧两百多毫秒，按帧等换台机器数就变了（#114 评审）。
## 最后一段 APPR 照真的走法量：站到出口跟前 S 秒 → 按出口 → 服务器过 NET 毫秒把人挪过去，到的那一帧主线程卡多久。
## 云容器里是软件渲染：毫秒数是这台机器 CPU 上的，手机要慢几倍，看前后的倍数；显存（tex_MB）和分辨率有关，960×540 下量的。
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
var main: Node
var mode3d := "on"
var warm := false
var warm_ms := 150
func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--mode="): mode3d = a.trim_prefix("--mode=")
		elif a == "--warm": warm = true
		elif a.begins_with("--warm="):
			warm = true
			warm_ms = int(a.trim_prefix("--warm="))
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
				OS.delay_msec(warm_ms)  # 服务器把人挪过去之前的那一小会儿（后台线程照读，主线程干等）
				wait_ms = (Time.get_ticks_usec() - tw) / 1000.0
			me.position = to
			me.walk_target = me.position
			var t := Time.get_ticks_usec()
			w._enter_scene(sc)
			var ms := (Time.get_ticks_usec() - t) / 1000.0
			await _frames(4)
			print("ENTER r%d %-9s sync_ms=%.1f %s 3d=%s warm_wait=%.0f" % [round, id, ms, _mem(), w.stage3d.active(), wait_ms])
	if w.has_method("_warm_ahead") and mode3d != "off":
		await _approach(w)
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


func _put(w: Node, x: float, y: float) -> void:
	w.me().position = Vector2(x, y)
	w.me().walk_target = w.me().position


func _wait_ms(ms: float) -> float:
	var t0 := Time.get_ticks_msec()
	while Time.get_ticks_msec() - t0 < ms:
		await process_frame
	return float(Time.get_ticks_msec() - t0)


## 照真的走法：在街上走到通往 2D 图的出口跟前站 S 秒、按出口、服务器 NET 毫秒后把人挪过去
func _approach(w: Node) -> void:
	var st: Dictionary = w.scenes["street"]
	for exid in ["street.to_park", "street.to_hospital", "street.to_away"]:
		var ex: Dictionary = {}
		for e in w.map.exits:
			if str(e.id) == exid:
				ex = e
		var far := 2000.0  # 街上前后三百步都没有出口的地方
		for stand in [0.0, 0.7, 1.5]:
			for net_ms in [100, 200]:
				_put(w, far, float(ex.at[1]))  # 先在街上离出口远的地方待着
				w._enter_scene(st)
				await _frames(3)
				w._exiting = 0.0
				_put(w, float(ex.at[0]), float(ex.at[1]))
				var stood: float = await _wait_ms(stand * 1000.0)
				w.begin_exit()
				OS.delay_msec(net_ms)
				_put(w, float(ex.arrive[0]), float(ex.arrive[1]))
				var t := Time.get_ticks_usec()
				w._enter_scene(w.scene_at(float(ex.arrive[1])))
				var ms := (Time.get_ticks_usec() - t) / 1000.0
				await _frames(2)
				print("APPR %-18s stand=%4.0fms net=%3d arrive_ms=%6.1f" % [exid, stood, net_ms, ms])
	# 站到出口跟前又走开：读好的该放掉
	var park: Dictionary = {}
	for e in w.map.exits:
		if str(e.id) == "street.to_park":
			park = e
	_put(w, 2000.0, float(park.at[1]))
	w._enter_scene(st)
	await _frames(3)
	w._exiting = 0.0
	print("APPR on_street warm=%d %s" % [w._warm.size(), _mem()])
	_put(w, float(park.at[0]), float(park.at[1]))
	await _wait_ms(1500.0)
	print("APPR near_exit warm=%d %s" % [w._warm.size(), _mem()])
	_put(w, 2000.0, float(park.at[1]))
	var t0 := Time.get_ticks_msec()
	while not w._warm.is_empty() and Time.get_ticks_msec() - t0 < 20000:  # 游戏里的 3 秒（WARM_KEEP）；软件渲染一帧最多算 0.13 秒，墙上要六七秒
		await process_frame
	await _frames(2)
	print("APPR walked_away after_ms=%d warm=%d %s" % [Time.get_ticks_msec() - t0, w._warm.size(), _mem()])

