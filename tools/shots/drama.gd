extends SceneTree
## 重场戏一句一张：先演的几句、选项卡、选完的几句、结果卡。改 content/drama.yaml 或 ui/drama_ui.gd 以后看一遍。
##   node tools/shots/drama_dump.mjs <json>   先让影子过几辈子，把每件重场戏当时的局面记下来
##   xvfb-run -a -s "-screen 0 2600x1300x24" godot --path client --rendering-driver opengl3 --resolution 1920x1080 --script tools/shots/drama.gd -- --out=<目录> --frames=<json> [--only=s7_dig,ls_morning]
## 不联网：把记下来的 SNAPSHOT / WORLD / EVENT / LOG 原样喂给 main.gd。

var out_dir := "user://shots"
var frames: Dictionary = {}
var only: Array = []
var cuts := false      ## --cuts：只看重场戏的分镜（world3d/cine_plan.gd），卡片不拍，快一半
var main: Node


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		if a.begins_with("--frames="):
			frames = JSON.parse_string(FileAccess.get_file_as_string(a.trim_prefix("--frames=")))
		if a.begins_with("--only="):
			only = Array(a.trim_prefix("--only=").split(","))
		if a == "--cuts":
			cuts = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


## 软件渲染一秒画不了几张：街景画过一张就停住（最后那张留着），等的都按帧数算，人才站得稳
func _frames(n: int) -> void:
	var t := Time.get_ticks_msec()
	for i in n:
		await process_frame
	print("  %d 帧 %d 毫秒" % [n, Time.get_ticks_msec() - t])


func _freeze() -> void:
	for v in [main.world.stage3d.vp, main.world.stage3d.soft_vp]:
		v.render_target_update_mode = SubViewport.UPDATE_DISABLED


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("shot ", name, " ", Time.get_ticks_msec() / 1000, " 秒")


func _drama(tag: String) -> void:
	var i := 0
	while main.drama.on:
		main.drama._open = 9.0
		main.drama._t = 9.0
		await _frames(3 if main.cinema.rolling() else 9 if i == 0 else 2)
		await _snap("%s_%02d" % [tag, i])
		main.drama._t = 9.0
		main.drama.tap()
		i += 1


func _run() -> void:
	load("res://scripts/world3d/stage3d.gd").set_mode("on", false)  # 出图机器慢，别让它自己退回平面画
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(1.5)
	main = current_scene
	print("开机 %d 秒" % (Time.get_ticks_msec() / 1000))
	for id in frames:
		if not only.is_empty() and not only.any(func(o): return str(id).begins_with(o)):
			continue
		var f: Dictionary = frames[id]
		main.my_role = f.me
		main._on_snapshot(f.snapshot)
		main._on_world_state(f.world.duplicate(true))
		await _frames(2)
		while main.fx.is_busy():
			main.fx.dismiss()
			await _wait(0.3)
		main._close_modal()
		if not cuts:
			_freeze()
		print("%s 摆好 %d 秒" % [id, Time.get_ticks_msec() / 1000])
		if f.has("event"):
			main.cards.on_event_started(f.event)
			await _drama(str(id) + "_a")
			if not cuts:
				await _frames(4)
				await _snap(str(id) + "_b_card")
		if not cuts and f.has("event") and main.cards.vain_line(str(id)) != "":  # TA 不在了，照旧等 TA 的那一会儿
			var pick := str(f.entry.choices[f.me])
			main.modal.set_meta("chosen", pick)
			main.cards.pick_shown(pick, main.cards.option_text(id, pick), false)
			main._on_log_entries({"entries": [f.entry]})
			await _wait(1.2)
			await _snap(str(id) + "_b_wait")
			while not main.drama.on and main.modal_body.find_child("Status", true, false).text != main.cards.vain_line(str(id)):
				await process_frame
			await _wait(1.0)
			await _snap(str(id) + "_b_wait_end")
			while not main.drama.on:
				await process_frame
		else:
			main._on_log_entries({"entries": [f.entry]})
		await _drama(str(id) + "_c")
		if cuts:
			main._held_logs.clear()
			main._held_event = {}
			main._close_modal()
			continue
		await _frames(6)
		for i in 40:  # 讣告是整屏一页，等它撕开铺平
			if str(id) != "death" or main.fx.is_busy() and i > 25:
				break
			await _frames(1)
		await _snap(str(id) + "_d_result")
		while main.fx.is_busy():
			main.fx.dismiss()
			await _wait(0.3)
		main._held_logs.clear()
		main._held_event = {}
		main._close_modal()
	quit()
