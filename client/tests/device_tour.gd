extends Node
## 真机（现在是 CI 里的安卓模拟器）上走一圈：标题页 → 几张图各站一会儿 → 近看人脸，一路把帧时间、内存、稳帧走到哪一级打进日志。
## 不进正式安装包：.github/workflows/android_device.yml 出包时把主场景临时换成它。外面的脚本按日志里的 [tour] 拍屏、按 HOME、量内存。
## 本机先走一遍：xvfb-run -a godot --path client --rendering-driver opengl3 res://tests/device_tour.tscn -- --phone --stay=3
const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const Heat := preload("res://scripts/world3d/heat3d.gd")
const Tiles := preload("res://scripts/world3d/tiles3d.gd")
const TOUR := ["building", "street", "market", "river", "villa", "park"]
var stay := 14.0
var _dt: PackedFloat32Array = []
var _last := 0


func _say(s: String) -> void:
	print("[tour] %6.1f %s" % [Time.get_ticks_msec() / 1000.0, s])


func _notification(what: int) -> void:
	match what:
		NOTIFICATION_APPLICATION_PAUSED: _say("PAUSED")
		NOTIFICATION_APPLICATION_RESUMED: _say("RESUMED")


func _process(_delta: float) -> void:
	var now := Time.get_ticks_usec()
	if _last > 0:
		_dt.append((now - _last) / 1000.0)
	_last = now


func _ready() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--stay="):
			stay = float(a.trim_prefix("--stay="))
	_say("BOOT %s %s | %s | %s | 刷新率 %.0f | 屏 %s | 热 %s" % [OS.get_name(), OS.get_version(), OS.get_model_name(), RenderingServer.get_video_adapter_name(), DisplayServer.screen_get_refresh_rate(), DisplayServer.screen_get_size(), Heat.read()])
	Stage3D.set_mode("on", false)
	var main: Node = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	await _look("title")
	main._start_preview()
	await get_tree().process_frame
	var w: Node = main.world
	w.set_stage("young")
	for id: String in TOUR:
		var sc: Dictionary = w.scenes[id]
		var y := float((sc.floors as Array)[-1])
		for r in ["qing", "mei"]:
			var a: Node2D = w.actors[r]
			a.position = Vector2(float(sc.width) * 0.45 + (0.0 if r == "qing" else 130.0), y)
			a.walk_target = a.position
			a.net_target = a.position
			a.visible = true
		var t0 := Time.get_ticks_msec()
		w._enter_scene(sc)
		w._frame_camera(sc)
		w.camera.reset_smoothing()
		await get_tree().process_frame
		await get_tree().process_frame
		_say("%s 进图 %d ms" % [id, Time.get_ticks_msec() - t0])
		await _look(id)
	Tiles.guard(true)   # 高通显卡上那套人的画法（tiles3d.gd）：模拟器没有那种显卡，硬换上，看在安卓的 GLES 上编不编得过
	await _look("tiles")
	_say("电池 %s | 一小时掉 %.3f" % [Heat.read(), Heat.drain])
	_say("DONE")
	await get_tree().create_timer(5.0).timeout
	get_tree().quit()


func _look(what: String) -> void:
	_dt.clear()
	await get_tree().create_timer(stay * 0.6).timeout
	_say("SHOT " + what)
	await _own_shot(what)
	await get_tree().create_timer(stay * 0.4).timeout
	var q := _dt.duplicate()
	q.sort()
	var sum := 0.0
	for d in q:
		sum += d
	var info := RenderingServer.get_rendering_info
	_say("%s %d 帧，平均 %.0f ms，p95 %.0f，最慢 %.0f；锁 %d；第 %d 级；贴图 %d MB 网格 %d MB；绘制 %d" % [what, q.size(), sum / maxi(1, q.size()), q[int((q.size() - 1) * 0.95)] if q.size() > 0 else 0.0, q[-1] if q.size() > 0 else 0.0, Engine.max_fps, Stage3D.rung,
		info.call(RenderingServer.RENDERING_INFO_TEXTURE_MEM_USED) / 1048576, info.call(RenderingServer.RENDERING_INFO_BUFFER_MEM_USED) / 1048576, info.call(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME)])


## 引擎自己看到的一帧，分段打进日志（安卓一行日志最长四千字）。外面拍屏被系统的提示框盖住、或者画了没送上屏，对着这张就分得清。
func _own_shot(what: String) -> void:
	await RenderingServer.frame_post_draw
	var root := get_tree().root
	var img := root.get_texture().get_image()
	var info := RenderingServer.get_rendering_info
	_say("%s 窗口 %s 根 %s 看得见 %s 画过 %d 帧 物件 %d 面 %d 图 %s" % [what, DisplayServer.window_get_size(), root.size, root.get_visible_rect().size, Engine.get_frames_drawn(),
		info.call(RenderingServer.RENDERING_INFO_TOTAL_OBJECTS_IN_FRAME), info.call(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME), img.get_size() if img else Vector2i.ZERO])
	if img == null or img.is_empty():
		return
	img.convert(Image.FORMAT_RGB8)
	img.resize(960, 540, Image.INTERPOLATE_BILINEAR)
	var b := Marshalls.raw_to_base64(img.save_jpg_to_buffer(0.7))
	for i in range(0, b.length(), 900):
		print("[own] %s %d %s" % [what, i / 900, b.substr(i, 900)])
