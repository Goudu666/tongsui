extends SceneTree
## 插一手（server/src/aside.ts、duet/aside_ui.gd）的截图：TA 碰上事、我指了一项、抢了话；我碰上事、TA 在看、TA 指了、TA 抢了、结果卡。
##   godot --path client --rendering-driver opengl3 --resolution 1920x1080 --script <仓库>/tools/shots/aside.gd -- --out=<目录> [--event=<事件 id>]
## 不联网：往 main.gd 里喂和服务器一样结构的 EVENT / ASIDE / LOG。

class FakeNet extends "res://scripts/net/lifeline_client.gd":
	func _send(_op: int, _body: Dictionary) -> void:
		pass


var out_dir := "user://shots_aside"
var id := ""
var main: Node


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		if a.begins_with("--event="):
			id = a.trim_prefix("--event=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()


func _snap(name: String, wait := 0.9) -> void:
	await create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("shot ", name)


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.5).timeout
	main._start_preview()
	main.net = FakeNet.new()
	main.my_role = "qing"
	main.names = {"qing": "小满", "mei": "阿蘅"}
	main.offline_preview = false
	await create_timer(1.5).timeout
	main.modal.visible = false
	for c in main.ui.get_children():
		if c.has_method("skip"):
			c.skip()
	await create_timer(4.0).timeout
	if id == "":
		id = main.events_by_id.values().filter(func(e): return e.get("kind") == "solo" and e.options.size() == 3)[4].id
	var ids: Array = main.events_by_id[id].options.map(func(o): return str(o.id))
	var pe := {"eventId": id, "kind": "solo", "roles": ["mei"], "choices": {}, "shadow": [], "aside": {"by": "qing", "grab": true}}
	main.cards.on_event_started({"event": pe})
	await _snap("aside1")
	main.aside._tap(ids[1])
	await _snap("aside2")
	main.aside._arm_grab()
	main.aside._tap(ids[1])
	await _snap("aside3")
	main.aside.reset()
	pe = {"eventId": id, "kind": "solo", "roles": ["qing"], "choices": {}, "shadow": [], "aside": {"by": "mei", "grab": true}}
	main.cards.on_event_started({"event": pe})
	main.aside.on_beat({"event": id, "by": "mei", "kind": "look", "on": true})
	await _snap("aside4")
	main.aside.on_beat({"event": id, "by": "mei", "kind": "say", "id": ids[0]})
	await _snap("aside5")
	main.aside.on_beat({"event": id, "by": "mei", "kind": "grab", "id": ids[1]})
	await _snap("aside6")
	var text: String = main.cards.option_text(id, ids[1])
	main.cards._show_after({"turn": 20, "age": 8, "label": "8 岁 · 秋", "kind": "solo", "events": {"qing": id, "mei": null}, "choices": {"qing": ids[0], "mei": null}, "shadow": [], "resonance": null,
		"text": "一直攥到化没了，手心黏了一下午。", "got": {"qing": {"mood": 4, "charm": 0.8}},
		"aside": {"by": "mei", "kind": "grab", "id": ids[1], "heed": false, "line": "阿蘅抢着说「%s」，小满没让。" % text}})
	await _snap("aside7", 0.6)
	quit()
