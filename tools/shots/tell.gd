extends SceneTree
## 亲口告诉 TA（docs/TELL.md）：一步一张，两边各看各的。改 duet/tell_ui.gd、tell_paper.gd 或 content/tell.yaml 以后看一遍。
##   node tools/shots/tell_dump.mjs <json>
##   xvfb-run -a -s "-screen 0 1920x1080x24" godot --path client --rendering-driver opengl3 --resolution 1280x720 --fixed-fps 4 \
##     --script <仓库>/tools/shots/tell.gd -- --out=<目录> --frames=<json> [--only=senior_mei,far_qing] [--flat] [--film]
## 不联网：把记下来的 SNAPSHOT / EVENT / LOG / TELL 原样喂给 main.gd。--flat 不开 3D；--film 走过来的那段一帧一张

var out_dir := "user://shots"
var frames: Dictionary = {}
var only: Array = []
var flat := false
var film := false
var main: Node
var _off := {}          ## 等的时候先不画 3D（省下九成工夫），拍之前再开
const OP := preload("res://scripts/net/protocol.gd")


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--frames="):
			frames = JSON.parse_string(FileAccess.get_file_as_string(a.trim_prefix("--frames=")))
		elif a.begins_with("--only="):
			only = Array(a.trim_prefix("--only=").split(","))
		elif a == "--flat":
			flat = true
		elif a == "--film":
			film = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()


## 照戏里的钟等：一帧四分之一秒（--fixed-fps 4），软件渲染一秒画不了一张
func _secs(s: float) -> void:
	for v: SubViewport in root.find_children("*", "SubViewport", true, false):
		if v.render_target_update_mode != SubViewport.UPDATE_DISABLED:
			_off[v] = v.render_target_update_mode
			v.render_target_update_mode = SubViewport.UPDATE_DISABLED
	await _frames(maxi(1, int(ceil(s * 4.0)) - 2))
	for v: Variant in _off:
		if is_instance_valid(v):
			v.render_target_update_mode = _off[v]
	_off.clear()
	await _frames(2)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("shot %s %d 秒" % [name, Time.get_ticks_msec() / 1000])


func _feed(got: Array) -> void:
	for x: Dictionary in got:
		match int(x.op):
			OP.EVENT: main._on_event_started(x.data) if main.has_method("_on_event_started") else main.cards.on_event_started(x.data)
			OP.LOG: main._on_log_entries(x.data)
			OP.TELL: main.tells.on_tell(x.data)


func _run() -> void:
	load("res://scripts/world3d/stage3d.gd").set_mode("off" if flat else "on", false)
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(12)
	main = current_scene
	main.net = load("res://../tools/shots/fake_net.gd").new()
	main.guide.process_mode = Node.PROCESS_MODE_DISABLED
	main.guide.visible = false
	for id: String in frames:
		if not only.is_empty() and not only.has(id):
			continue
		var f: Dictionary = frames[id]
		main.my_role = f.me
		main._on_snapshot(f.snapshot)
		main._on_world_state(f.world.duplicate(true))
		await _frames(3)
		while main.fx.is_busy():
			main.fx.dismiss()
			await _frames(3)
		main._close_modal()
		main.tells.reset()
		main.tells.on_life(f.snapshot.life)
		var n := 0
		for s: Dictionary in f.steps:
			var i := 0
			for x: Dictionary in s.got:
				if int(x.op) == OP.EVENT and x.data.has("event"):
					x.data.erase("drama")
					main.cards.on_event_started(x.data)
					await _frames(4)
					await _snap("%s_%02d_card" % [id, n])
					n += 1
					main._close_modal()
				else:
					_feed([x])
			var before: String = main.tells.step
			if film and before in ["come", "tell"]:
				for k in 8:
					await process_frame
					await _snap("%s_%02d_w%02d" % [id, n, k])
			await _secs(4.5)
			await _snap("%s_%02d_%s_%s" % [id, n, s.tag, before])
			n += 1
			while main.tells.step == "open":
				main.tells._t = 60.0
				main.tells.tap()
				await _secs(4.0)
				await _snap("%s_%02d_next_%s" % [id, n, main.tells.step])
				n += 1
		while main.drama.on:
			main.drama.finish()
			await _frames(2)
		await _secs(2.0)
		await _snap("%s_%02d_end" % [id, n])
		main._close_modal()
	quit()
