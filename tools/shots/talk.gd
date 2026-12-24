extends SceneTree
## 商量着来、一人半句、猜拳定（server/src/talk.ts、duet/talk_ui.gd）的截图：每一步各一张，连同结果卡。
##   godot --path client --rendering-driver opengl3 --resolution 1920x1080 --script <仓库>/tools/shots/talk.gd -- --out=<目录> [--only=agree|half|fist]
## 不联网：往 main.gd 里喂和服务器一样结构的 EVENT / TALK / LOG。

class FakeNet extends "res://scripts/net/lifeline_client.gd":
	func _send(_op: int, _body: Dictionary) -> void:
		pass


var out_dir := "user://shots_talk"
var only := ""
var main: Node


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		if a.begins_with("--only="):
			only = a.trim_prefix("--only=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()


func _snap(name: String, wait := 0.9) -> void:
	await create_timer(wait).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("shot ", name)


func _open(id: String, view: Dictionary) -> void:
	main.modal.visible = false
	main.modal_who.hush() if main.modal_who.has_method("hush") else null
	view.merge({"event": id})
	main.talk.on_talk(view)
	main.cards.on_event_started({"event": {"eventId": id, "kind": "mirror", "roles": ["qing", "mei"], "choices": {}, "shadow": [], "talk": {"kind": view.kind}}})


func _log(id: String, more: Dictionary) -> void:
	var e := {"turn": 20, "age": 8, "label": "8 岁 · 秋", "kind": "mirror", "events": {"qing": id, "mei": id}, "choices": {}, "shadow": [], "resonance": true, "text": "", "duet": {"outcome": "res"}}
	e.merge(more, true)
	main.cards.show_result(e)


func _run() -> void:
	load("res://scripts/world3d/stage3d.gd").set_mode("on", false)  # 软件渲染慢，别让自动模式退回 2D
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await create_timer(0.5).timeout
	main._start_preview()
	main.net = FakeNet.new()
	main.my_role = "qing"
	main.names = {"qing": "阿蘅", "mei": "小满"}
	main.offline_preview = false
	await create_timer(1.5).timeout
	main.modal.visible = false
	for c in main.ui.get_children():
		if c.has_method("skip"):
			c.skip()
	await create_timer(4.0).timeout
	var talks: Array = main.events_by_id.values().filter(func(e): return e.get("talk") == "agree" and e.stage == "childhood" and e.options.size() == 3)
	var id := str(talks[0].id)
	var o: Array = talks[0].options.map(func(x): return str(x.id))
	if only in ["", "agree"]:
		_open(id, {"kind": "agree", "point": {"qing": null, "mei": null}, "no": []})
		await _snap("agree1")
		main.talk.on_talk({"event": id, "kind": "agree", "point": {"qing": null, "mei": o[1]}, "no": []})
		main.talk._point(o[0])
		await _snap("agree2")
		main.talk.on_talk({"event": id, "kind": "agree", "point": {"qing": o[1], "mei": o[1]}, "no": []})
		await _snap("agree3")
		_log(id, {"choices": {"qing": o[1], "mei": o[1]}, "text": str(talks[0].resonance[o[1]].text), "talk": {"kind": "agree", "how": "yield", "by": "mei", "line": "这回听小满的。"}})
		await _snap("agree4", 1.4)
	if only in ["", "half"]:
		var h: Dictionary = main.events_by_id["hf_errand"]
		var w: Dictionary = h.ways[0]
		var view := {"kind": "half", "mine": w.halves[0].text, "ta": null, "said": false, "pick": null, "chosen": false}
		_open("hf_errand", view)
		await _snap("half1")
		view = view.duplicate()
		view.merge({"event": "hf_errand", "ta": w.halves[1].text, "pick": w.key, "chosen": false}, true)
		main.talk.on_talk(view)
		await _snap("half2")
		_log("hf_errand", {"choices": {"qing": w.key, "mei": w.key}, "text": w.text, "talk": {"kind": "half", "how": "found"}})
		await _snap("half3", 1.4)
	if only in ["", "fist"]:
		var f := {"phase": "hold", "round": 1, "mine": null, "held": false, "ta": null, "late": null, "win": null, "tie": false, "cry": null, "soft": null, "was": null, "sly": true, "armed": false,
			"book": {"last": ["rock", "rock", "cut"], "fav": {"hand": "rock", "n": 4}, "n": 7}}
		_open("fs_ball", {"kind": "fist", "fist": f})
		await _snap("fist1")
		await _fist("fs_ball", "fist2", f, {"mine": "wrap", "held": true, "phase": "beat"}, 0.5)
		await _fist("fs_ball", "fist3", f, {"mine": "wrap", "held": true, "phase": "sly", "late": "ta"}, 0.6)
		await _fist("fs_ball", "fist4", f, {"mine": "wrap", "held": true, "phase": "show", "ta": "rock", "win": "qing"}, 0.9)
		_open(id, {"kind": "agree", "point": {"qing": o[0], "mei": o[1]}, "no": [], "fist": f.merged({"phase": "sly", "late": "me", "mine": "cut", "held": true, "ta": "rock", "armed": true}, true)})
		await _snap("fist5")
		_log("fs_ball", {"choices": {"qing": "stay", "mei": "go"}, "text": "小满趴下钻进去，出来一脑袋灰。阿蘅伸手给掸了掸，越掸越花。", "talk": {"kind": "fist", "how": "fist", "by": "qing", "hands": {"qing": "wrap", "mei": "rock"}, "rounds": 1}})
		await _snap("fist6", 1.4)
	quit()


func _fist(id: String, name: String, f: Dictionary, more: Dictionary, wait: float) -> void:
	main.talk.on_talk({"event": id, "kind": "fist", "fist": f.merged(more, true)})
	await _snap(name, wait)
