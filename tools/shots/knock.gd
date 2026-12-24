extends SceneTree
## 「敲三下」（docs/KNOCK.md）的截图：按钮、定暗号的几步、走了以后的那一颗、最后一回。
##   godot --path client --rendering-driver opengl3 --resolution 1920x1080 --script <仓库>/tools/shots/knock.gd -- --out=<目录>
## 不联网：往 main.gd 里喂和服务器一样结构的 WORLD / KNOCK。

class FakeNet extends "res://scripts/net/lifeline_client.gd":
	func _send(_op: int, _body: Dictionary) -> void:
		pass


const RHYTHM := [230, 560]
var out_dir := "user://shots_knock"
var main: Node
var _tick := 0
var _knock := {"ask": null, "lead": null, "code": null, "last": null}


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _snap(name: String) -> void:
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("shot ", name)


func _world() -> void:
	_tick += 2
	var actors := {}
	for r in ["qing", "mei"]:
		var a: Node2D = main.world.actors[r]
		actors[r] = {"x": a.position.x, "y": a.position.y, "act": null, "spot": null, "sleep": false, "seq": 0, "tg": false, "fr": 1, "rd": 0}
	main._on_world_state({"tick": _tick, "minute": 600, "slot": 1, "ready": {}, "playing": false, "wait": 0, "rest": true,
		"actors": actors, "needs": {"qing": {"hunger": 70, "energy": 64, "mood": 80, "clean": 70}, "mei": {"hunger": 60, "energy": 70, "mood": 75, "clean": 66}},
		"money": {"qing": 12, "mei": 9}, "event": null, "bond": {"close": 46, "sync": 35}, "hints": [], "knock": _knock.duplicate(true),
		"stats": {"qing": {"body": 4.6, "mind": 7.3, "charm": 4.1, "luck": 5.0}, "mei": {"body": 5.0, "mind": 8.2, "charm": 5.6, "luck": 4.0}},
		"eff": {"qing": 1.0, "mei": 1.0}, "goals": {}, "tracks": {}})


func _theirs() -> void:
	var o := 0
	for i in 3:
		if i > 0:
			o += RHYTHM[i - 1]
			await _wait(RHYTHM[i - 1] / 1000.0)
		main.knocks.on_knock({"role": "mei", "i": i, "o": o})


func _ours() -> void:
	for i in 3:
		if i > 0:
			await _wait(RHYTHM[i - 1] / 1000.0)
		main.knocks._strike()


func _run() -> void:
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(0.6)
	main = current_scene
	await _wait(0.8)
	main._start_preview()
	main.names = {"qing": "小满", "mei": "阿蘅"}
	await _wait(1.6)
	main.offline_preview = false
	main.guide.process_mode = Node.PROCESS_MODE_DISABLED
	main.life = {"phase": "life", "turn": 4, "persons": {"qing": {"alive": true, "flags": []}, "mei": {"alive": true, "flags": []}}}
	main.my_role = "qing"
	while main.fx.is_busy():
		await _wait(0.2)
	main.net = FakeNet.new()
	main.toast.visible = false
	var ui = main.knocks
	ui.haptics = false

	# 0. 产房
	main._page_id = "roll"
	main.life.merge({"life": 1, "cohort": {"id": "c86"}, "knock": {"count": {}, "both": 0, "ward": {"mei": RHYTHM}}}, true)
	ui.open_ward()
	await _wait(1.4)
	await _snap("k00a_dark")
	await _wait(1.25)
	await _snap("k00b_hear")
	await _wait(2.4)
	await _snap("k00c_answer")
	for i in 3:
		if i > 0:
			await _wait(RHYTHM[i - 1] / 1000.0)
		ui._ward_tap()
	await _wait(0.12)
	await _snap("k00d_tap")
	await _wait(2.4)
	await _snap("k00e_light")
	ui._close_ward()
	main._page_id = ""

	# 1. 头一回碰上了：台子自己摆出来
	_knock.ask = "door"
	_world()
	await _wait(2.2)
	await _snap("k01_open")
	# 2. 我起头
	_ours()
	await _wait(0.98)
	await _snap("k02_lead")
	ui.on_knock({"role": "qing", "done": true, "what": "lead", "gaps": RHYTHM})
	await _wait(1.2)
	# 3. 那边照着敲回来，两行合成一行
	await _theirs()
	await _wait(0.24)
	await _snap("k03_back")
	ui.on_knock({"role": "mei", "done": true, "what": "code", "gaps": RHYTHM, "same": true, "code": {"by": "qing", "gaps": RHYTHM}})
	await _wait(1.7)
	await _snap("k04_code")
	ui._leave_stage()
	# 4. 平时：按钮，对门敲过来
	_knock = {"ask": null, "lead": null, "code": {"by": "qing", "gaps": RHYTHM}, "last": null}
	main.life.turn = 40
	_world()
	await _wait(0.6)
	await _theirs()
	await _wait(0.3)
	await _snap("k05_button")
	ui.on_knock({"role": "mei", "done": true, "what": "hi", "gaps": RHYTHM, "same": true})
	await _wait(1.0)
	await _snap("k06_heard")
	# 5. 最后一个傍晚，关灯以后
	ui.on_drama("ls_evening", "after")
	ui.before_sleep(func(): pass)
	await _wait(3.6)
	for i in 3:
		if i > 0:
			await _wait(RHYTHM[i - 1] / 1000.0)
		ui.press()
	await _wait(0.6)
	await _theirs()
	await _wait(0.5)
	await _snap("k06b_night")
	ui._close_night()
	# 6. TA 走了以后的那三下
	ui.on_knock({"role": "mei", "done": true, "what": "last", "gaps": RHYTHM, "same": true})
	await _wait(3.5)
	await _snap("k07_last")
	await _wait(1.6)
	await _snap("k08_last_words")
	quit()
