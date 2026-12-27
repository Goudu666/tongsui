extends SceneTree
## 「好好学习」（docs/STUDY.md）的截图：毕业、考研以后、答辩三道关口的选项牌和揭晓，几件念书人才碰得上的事。
##   node tools/shots/study_dump.mjs /tmp/study.json
##   xvfb-run -a -s "-screen 0 2600x1300x24" godot --path client --rendering-driver opengl3 --resolution 1920x1080 \
##     --script res://../tools/shots/study.gd -- --data=/tmp/study.json --out=<目录> [--only=job,grad,phd,events]

const AGE := {"job": "22 岁 · 上半年", "grad": "25 岁 · 上半年", "phd": "29 岁 · 上半年"}

var out_dir := "user://shots"
var data_path := ""
var only: Array = []
var main: Node


func _initialize() -> void:
	load("res://scripts/world3d/stage3d.gd").mode = "off"
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--data="):
			data_path = a.trim_prefix("--data=")
		elif a.begins_with("--only="):
			only = Array(a.trim_prefix("--only=").split(","))
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()


func _wait(sec: float) -> void:
	await create_timer(sec).timeout
	for i in 3:
		await process_frame


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("shot ", name)


func _run() -> void:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(data_path))
	if not data is Dictionary:
		printerr("读不到 ", data_path)
		quit(1)
		return
	var cfg := ConfigFile.new()
	for k in ["walk", "story", "slot", "wait", "together", "gate", "need", "night", "day", "goal"]:
		cfg.set_value("tips", k, true)
	cfg.save("user://guide.cfg")
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(0.4)
	main = current_scene
	main.guide.process_mode = Node.PROCESS_MODE_DISABLED
	main._start_preview()
	main.names = {"qing": "小满", "mei": "阿蘅"}
	for r in ["qing", "mei"]:
		main.world.actors[r].display_name = main.names[r]
	main.toast.visible = false
	await _wait(1.0)
	main.offline_preview = false
	main._partner_online = true
	main._stage_shown = "young"
	main.world.set_stage("young")
	main.world.set_minute(1000.0)
	for g in data.gates:
		if not only.is_empty() and not only.has(g.name):
			continue
		main.life = {"turn": int(g.turn)}
		main.last_world = {"minute": 1000.0, "slot": 0, "needs": {}, "money": {"qing": 40}, "bond": {"sync": 14, "close": 62}, "goals": g.goals, "tracks": {}}
		main.hud.time_label = AGE[g.name]
		main.cards.on_event_started(g.card)
		await _wait(1.2)
		await _snap("gate_" + g.name)
		main._close_modal()
		var entry: Dictionary = g.entry
		entry["label"] = AGE[g.name]
		main._on_log_entries({"entries": [entry]})
		await _wait(4.2)
		await _snap("reveal_" + g.name)
		main._close_modal()
		await _wait(0.4)
	if only.is_empty() or only.has("events"):
		for e in data.events:
			main.life = {"turn": int(e.turn)}
			main.hud.time_label = "%d 岁" % int(e.age)
			main.cards.on_event_started({"event": {"roles": ["qing"], "eventId": e.id, "kind": "solo"}})
			await _wait(1.2)
			await _snap(e.id)
			main._close_modal()
			await _wait(0.3)
	quit()
