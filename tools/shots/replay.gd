extends SceneTree
## 「一生回放」（client/scripts/ui/life_replay.gd）出图 / 出片。读一份结局时的 life，走真的结局流程（main.ending.show_ending）。
##
## 定格截图（看版面和动效落点，不用真等一分钟）：
##   godot --path client --rendering-driver opengl3 --resolution 1920x1080 --script ../tools/shots/replay.gd -- \
##     --out=<目录> [--life=<life.json>] [--at=2,13,30,45,52.5,55,58,61]
## 整段录下来（带结局曲，逐帧渲染，和机器快慢无关）：bash tools/shots/replay_reel.sh <输出.mp4>
##
## life.json 默认 tools/shots/ending_sample.json（tools/shots/ending_dump.mjs 出的）。没有显示器的机器套一层 xvfb-run。

var main: Node


func _initialize() -> void:
	_run()


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _run() -> void:
	var life_path := ProjectSettings.globalize_path("res://").path_join("../tools/shots/ending_sample.json")
	var out := "."
	var movie := false
	var at: Array = [2.0, 13.0, 30.0, 45.0, 52.5, 55.0, 58.0, 61.0]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--life="):
			life_path = a.trim_prefix("--life=")
		elif a.begins_with("--out="):
			out = a.trim_prefix("--out=")
		elif a == "--movie":
			movie = true
		elif a.begins_with("--at="):
			at = Array(a.trim_prefix("--at=").split(",")).map(func(v): return float(v))
	var life: Variant = JSON.parse_string(FileAccess.get_file_as_string(life_path))
	if not (life is Dictionary):
		printerr("读不到 life：", life_path)
		quit(1)
		return
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(0.6)
	main = current_scene
	await _wait(1.0)
	var names := {}
	for r in ["qing", "mei"]:
		var ps: Variant = life.get("persons")
		var person: Variant = ps.get(r) if ps is Dictionary else null
		names[r] = str(person.get("name", r)) if person is Dictionary else str(r)
	main.names = names
	main._set_role("qing")
	main.life = life.duplicate(true)
	main.ending.show_ending()
	var rp: Control = main.scroll_replay
	if rp == null:
		printerr("回放没起来（这份 life 没有关口？）")
		quit(1)
		return
	if movie:
		# 等它自己放完，片尾多停两秒
		while is_instance_valid(rp) and rp.state != rp.DONE:
			await process_frame
		await _wait(2.0)
		quit(0)
		return
	DirAccess.make_dir_recursive_absolute(out)
	await _wait(0.6)  # 进场的淡入走完
	rp.set_process(false)  # 钟由这里拨
	for sec in at:
		rp.show_at(float(sec))
		await process_frame
		await process_frame
		await RenderingServer.frame_post_draw
		var path := "%s/replay_%05.1f.png" % [out, float(sec)]
		root.get_texture().get_image().save_png(path)
		print("✓ ", path)
	quit(0)
