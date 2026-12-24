extends SceneTree
## 使坏的几张图（docs/PRANK.md）：挨着 TA 露出来的那一角纸、画条的那一页、贴上以后从我这台看、揭下来的卡、起外号的三张卡、招手喊外号。
##   xvfb-run -a -s "-screen 0 2600x1300x24" godot --path client --rendering-driver opengl3 --resolution 1920x1080 -s ../tools/shots/prank.gd -- --out=<目录> [--only=p1,p5] [--notch=96] [--flat]
## 不联网：喂和服务器一样结构的消息。--flat：平面画面（扛不住 3D 的手机）。

class FakeNet extends "res://scripts/net/lifeline_client.gd":
	func _send(_op: int, _body: Dictionary) -> void:
		pass


const Stage3D := preload("res://scripts/world3d/stage3d.gd")
const ALL := ["p1_tab", "p2_draw", "p3_stuck", "p4_card", "p5_coat", "p6_name", "p7_answer", "p8_still", "p9_shout"]
var out_dir := "/tmp/prank"
var only: Array = []
var flat := false
var main: Node


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="): out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--only="): only = a.trim_prefix("--only=").split(",")
		elif a == "--flat": flat = true
		elif a.begins_with("--notch="):
			var n := float(a.trim_prefix("--notch="))
			load("res://scripts/ui/kit.gd").safe_override = Vector2(n, n)
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _snap(name: String, secs := 0.0) -> void:
	if secs > 0.0:
		await create_timer(secs).timeout
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("shot ", name)


func _want(name: String) -> bool:
	return only.is_empty() or only.any(func(o: String) -> bool: return name.begins_with(o))


func _place(stage: String, age: int, turn: int, scene: String, x: float, gap: float, minute: float, season: String) -> void:
	var w: Node = main.world
	var sc: Dictionary = w.scenes[scene]
	var y := float((sc.floors as Array)[-1])
	main.offline_preview = true
	for q: Array in [["qing", x], ["mei", x + gap]]:
		var a: Node2D = w.actors[q[0]]
		a.position = Vector2(q[1], y)
		a.walk_target = a.position
		a.net_target = a.position
		a.visible = true
		a.display_name = main.names[q[0]]
	w.age = age
	main.cinema._been[scene] = true
	w._enter_scene(sc)
	w.set_stage(stage)
	main._stage_shown = stage
	w.set_season(season, turn)
	main._preview_minute = minute
	w._frame_camera(sc)
	main.modal.visible = false
	for c in main.ui.get_children():
		if c.has_method("skip"):
			c.skip()
	await _frames(4)
	main.offline_preview = false
	var data: Dictionary = main.last_world.duplicate(true)
	data["event"] = null
	data["minute"] = minute
	data["actors"] = {}
	for r in ["qing", "mei"]:
		data.actors[r] = {"x": w.actors[r].position.x, "y": y, "act": null, "spot": null, "sleep": false, "seq": 0}
	main.last_world = data
	var person := {"alive": true, "flags": ["p_known"], "needs": {"hunger": 80, "energy": 80, "mood": 60}}
	main.life["persons"] = {"qing": person, "mei": person.duplicate(true)}
	main.life["phase"] = "life"
	main._partner_online = true
	main.hud.time_label = "%d 岁" % age
	main.hud.stage = stage
	main.hud.visible = true
	await _frames(3)


func _view(more := {}) -> Dictionary:
	return {"view": {"ready": true, "free": false, "place": "back", "put": "背上", "reach": 300, "points": 480, "on": null, "draws": ["turtle", "pig", "face", "kick", "flower"]}.merged(more, true)}


func _ink(id: String, who: String) -> Array:
	for d: Dictionary in main.content.prank.back.draws:
		if d.id == id:
			return d.ink.map(func(s: Variant) -> String: return who + str(s).substr(1))
	return []


func _run() -> void:
	Stage3D.Cine.steady = true
	Stage3D.set_mode("off" if flat else "on", false)
	change_scene_to_file("res://scenes/main.tscn")
	await _frames(3)
	main = current_scene
	main._start_preview()
	main.guide._seen_chapter = 1
	await _frames(4)
	for i in 200:
		if not main.fx.is_busy():
			break
		main.fx.dismiss()
		await _frames(1)
	main.net = FakeNet.new()
	main.my_role = "qing"
	main.real_names = {"qing": "小满", "mei": "阿蘅"}
	main.names = main.real_names
	main.guide.process_mode = Node.PROCESS_MODE_DISABLED
	var ui: Control = main.backs
	await _place("childhood", 7, 20, "street", 1500, 170, 620, "spring")
	ui.on_beat(_view())
	if _want("p1"):
		await _frames(6)
		await _snap("p1_tab")
	if _want("p2"):
		ui.open()
		ui.page._take({"ink": _ink("turtle", "q")})
		await _snap("p2_draw", 0.6)
		ui._shut()
	if _want("p3"):
		ui.draft = _ink("turtle", "q")
		ui._wait_ok = true
		ui.on_beat(_view({"ready": false, "on": {"ink": _ink("turtle", "q"), "put": "背上"}}))
		# TA 转过身往前走：看得见背上那张
		if not flat:
			var f: Node3D = main.world.stage3d.figures.mei
			main.world.stage3d.set_process(false)
			main.world.set_process(false)
			main.world.stage3d._sync_actors(0.03)
			f.set_process(false)
			f.walking = true
			for i in 14:
				f.phase = 0.03 * i
				f.animate(0.05)
			f.rotation.y = PI * 0.86 - (f.j.root as Node3D).rotation.y
		await _snap("p3_stuck", 1.2)
		main.world.stage3d.set_process(true)
		main.world.set_process(true)
	if _want("p4"):
		ui.on_beat(_view({"free": true}))
		ui.reveal({"kind": "back", "text": "晚上脱衣服，小满才看见背上贴着一张纸。就这么走了一天。", "back": {"by": "mei", "who": "qing", "ink": _ink("pig", "m"), "place": "back", "put": "背上", "how": "day", "age": 7}})
		await _snap("p4_card", 4.5)
		main._close_modal()
	if _want("p5"):
		ui.on_beat(_view({"free": true, "put": "大衣兜里", "place": "coat"}))
		ui.reveal({"kind": "back", "text": "小满伸手掏兜，掏出来一张纸。阿蘅看着别处，肩膀直抖。", "back": {"by": "mei", "who": "qing", "ink": _ink("face", "m"), "place": "coat", "put": "大衣兜里", "how": "felt", "age": 34}})
		await _snap("p5_coat", 1.6)
		main._close_modal()
	var nk: Node = main.nicks
	var base := {"ask": null, "answer": false, "mine": null, "theirs": null, "list": main.content.prank.nick.kid, "max": 4}
	if _want("p6"):
		nk.view = base.merged({"ask": "new", "past": "慢半拍"}, true)
		nk.ask("new")
		var edit: LineEdit = main.modal_body.find_child("NickEdit", true, false)
		edit.text = "糖罐儿"
		edit.text_changed.emit(edit.text)
		await _snap("p6_name", 1.6)
		main._close_modal()
	if _want("p7"):
		nk.view = base.merged({"answer": true, "theirs": {"n": "大个儿", "st": "ask"}}, true)
		nk.answer()
		await _snap("p7_answer", 3.0)
		main._close_modal()
	if _want("p8"):
		nk.view = base.merged({"ask": "still", "mine": {"n": "糖罐儿", "st": "ok"}, "list": main.content.prank.nick.adult}, true)
		nk.ask("still")
		await _snap("p8_still", 1.6)
		main._close_modal()
	if _want("p9"):
		nk._seen = true
		nk.on_msg({"view": base.merged({"mine": {"n": "糖罐儿", "st": "ok"}, "theirs": {"n": "大个儿", "st": "ok"}}, true)})
		ui.on_beat(_view({"free": true}))
		main._refresh_partner()
		main.world.actors.mei.play_emote("wave", 3.0)
		nk.call_out("mei")
		nk._call.left = 2.0
		await _snap("p9_shout", 0.5)
	quit()
