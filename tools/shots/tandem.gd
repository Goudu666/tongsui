extends SceneTree
## 「一二三」（server/src/tandem.ts）的截图：等的那张小签、一人一头、数到第几下、差了半拍、起、结算卡，六样东西各一张。
##   godot --path client --rendering-driver opengl3 --resolution 1920x1080 --script <仓库>/tools/shots/tandem.gd -- --out=<目录>
## 录一段演示（从等到结算卡，二十来秒）：前面加 --write-movie <目录>/demo.avi --fixed-fps 30，后面加 --demo，再用 ffmpeg 转成 mp4。
## 不联网：往 main.gd 里喂和服务器一样结构的 EVENT / WORLD / TANDEM / LOG。

class FakeNet extends "res://scripts/net/lifeline_client.gd":
	func _send(_op: int, _body: Dictionary) -> void:
		pass


var out_dir := "user://shots_tandem"
var main: Node
var _tick := 0
var only := ""  ## --things=t_rope,t_car：只拍这几件；--things 拍全部，前头的不拍
var things := false
var demo := false  ## 录演示：只走到头一张结算卡，不存图


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		if a.begins_with("--things"):
			things = true
			only = a.trim_prefix("--things").trim_prefix("=")
		if a == "--demo":
			demo = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _snap(name: String) -> void:
	if demo:
		await _wait(0.5)
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s.png" % [out_dir, name])
	print("shot ", name)


func _tandem(phase: String, ends: Dictionary, taps := {}, round_no := 1, auto := {}) -> Dictionary:
	return {"phase": phase, "ends": {"qing": ends.get("qing"), "mei": ends.get("mei")}, "round": round_no, "tries": 3,
		"taps": {"qing": int(taps.get("qing", 0)), "mei": int(taps.get("mei", 0))}, "gaps": [],
		"auto": {"qing": auto.get("qing", false), "mei": auto.get("mei", false)}}


func _pe(id: String, t: Dictionary) -> Dictionary:
	return {"eventId": id, "kind": "mirror", "roles": ["qing", "mei"], "choices": {}, "shadow": [], "tandem": t}


func _world(event: Variant = null, early: Variant = null) -> void:
	_tick += 2
	var actors := {}
	for r in ["qing", "mei"]:
		var a: Node2D = main.world.actors[r]
		actors[r] = {"x": a.position.x, "y": a.position.y, "act": null, "spot": null, "sleep": false, "seq": 0, "tg": false, "fr": 1, "rd": 0}
	main._on_world_state({"tick": _tick, "minute": 600, "slot": 1, "ready": {}, "playing": false, "wait": 0, "rest": true,
		"actors": actors, "needs": {"qing": {"hunger": 70, "energy": 64, "mood": 80, "clean": 70}, "mei": {"hunger": 60, "energy": 70, "mood": 75, "clean": 66}},
		"money": {"qing": 12, "mei": 9}, "event": event, "early": early, "bond": {"close": 46, "sync": 35}, "hints": [],
		"stats": {"qing": {"body": 4.6, "mind": 7.3, "charm": 4.1, "luck": 5.0}, "mei": {"body": 5.0, "mind": 8.2, "charm": 5.6, "luck": 4.0}},
		"eff": {"qing": 1.0, "mei": 1.0}, "goals": {}, "tracks": {}})


func _entry(id: String, out: String, more := {}) -> Dictionary:
	var ok := out != "apart"
	var e := {"turn": 40, "age": 9, "label": "9 岁 · 秋", "kind": "mirror", "minute": 600,
		"events": {"qing": id, "mei": id}, "choices": {"qing": "on" if ok else "off", "mei": "on" if ok else "off"},
		"shadow": [], "resonance": ok, "text": "",
		"tandem": {"out": out, "ends": {"qing": 0, "mei": 1}, "round": 1, "gap": 40, "gaps": [40], "auto": {"qing": false, "mei": false}, "lines": []}}
	e.merge(more, true)
	return e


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
	main.life = {"phase": "life", "turn": 40}
	main.my_role = "qing"
	while main.fx.is_busy():
		await _wait(0.2)
	await _wait(0.4)
	main.net = FakeNet.new()
	var ui = main.tandem
	ui.haptics = false
	if things:
		await _things()
		quit(0)
		return

	# 0. 等：阿蘅先到了，在等你
	_world(null, {"role": "mei", "sec": 0, "at": "胡同口"})
	await _wait(0.3)
	_world(null, {"role": "mei", "sec": 74, "at": "胡同口"})
	await _wait(0.8)
	await _snap("t00_wait_chip")
	_world()
	await _wait(0.3)

	# 1. 一人一头：还没人攥
	var id := "t_cabbage"
	main.cards.on_event_started({"event": _pe(id, _tandem("grip", {}))})
	await _wait(0.9)
	await _snap("t01_grip_empty")
	# 2. 阿蘅先攥了后头，我攥前头
	ui.on_beat({"role": "mei", "grip": 1})
	await _wait(0.5)
	await _snap("t02_grip_other")
	ui._on_grip(0)
	await _wait(0.25)
	# 3. 两头都有人了：数
	ui.on_beat({"round": 1})
	_world(_pe(id, _tandem("count", {"qing": 0, "mei": 1})))
	await _wait(0.7)
	await _snap("t03_count_one")
	ui._on_tap()
	await _wait(0.12)
	ui.on_beat({"role": "mei", "tap": 1})
	await _wait(0.16)
	await _snap("t04_count_pulse")
	await _wait(0.5)
	ui._on_tap()
	ui.on_beat({"role": "mei", "tap": 2})
	await _wait(0.6)
	await _snap("t05_count_three")
	# 4. 第三下差了半拍
	ui._on_tap()
	await _wait(0.3)
	ui.on_beat({"role": "mei", "tap": 3})
	ui.on_beat({"miss": 420, "round": 2})
	_world(_pe(id, _tandem("count", {"qing": 0, "mei": 1}, {}, 2)))
	await _wait(0.45)
	await _snap("t06_miss")
	await _wait(1.6)
	# 5. 第二回齐了：起
	for n in 3:
		ui._on_tap()
		ui.on_beat({"role": "mei", "tap": n + 1})
		await _wait(0.5)
	var e := _entry(id, "again", {"text": "第二回齐了。筐离了地，白菜在里头晃。小满走前头，阿蘅走后头，一步一步往楼里挪。",
		"tandem": {"out": "again", "ends": {"qing": 0, "mei": 1}, "round": 2, "gap": 60, "gaps": [420, 60], "auto": {"qing": false, "mei": false}, "lines": ["头一回差了半拍，第二回齐了。"]}})
	main._on_log_entries({"entries": [e]})
	await _wait(0.75)
	await _snap("t07_lift")
	await _wait(1.6)
	await _snap("t08_result_again")
	if demo:
		await _wait(2.5)
		quit(0)
		return
	main._close_modal()
	await _wait(0.4)

	# 6. 分毫不差，还带一句「谁先到的」
	ui.instant = true
	main._on_log_entries({"entries": [_entry("t_sheet", "tight", {"label": "8 岁 · 夏", "text": "被单鼓起来，像一张帆。两个人都没松手，从底下互相看了一眼。",
		"tandem": {"out": "tight", "ends": {"qing": 1, "mei": 0}, "round": 1, "gap": 30, "gaps": [30], "auto": {"qing": false, "mei": false}, "lines": ["第三下，两个人差了 0.03 秒。谁也没看谁。"]},
		"waited": {"role": "mei", "sec": 74, "line": "阿蘅先到的，在楼顶等了你一分多钟。"}})]})
	await _wait(1.6)
	await _snap("t09_result_tight")
	main._close_modal()
	await _wait(0.4)
	# 7. 三回都没齐
	main._on_log_entries({"entries": [_entry(id, "apart", {"text": "筐歪在地上，滚出来两棵。两个人蹲下去捡，谁也没说谁。",
		"tandem": {"out": "apart", "ends": {"qing": 0, "mei": 1}, "round": 3, "gap": 380, "gaps": [420, -1, 380], "auto": {"qing": false, "mei": false}, "lines": []}})]})
	await _wait(1.6)
	await _snap("t10_result_apart")
	main._close_modal()
	await _wait(0.4)
	ui.instant = false

	# 8. 对门不在：影子跟着你的拍子
	main.cards.on_event_started({"event": _pe("t_desk", _tandem("count", {"qing": 0, "mei": 1}, {"qing": 1, "mei": 1}, 1, {"mei": true}))})
	await _wait(0.9)
	await _snap("t11_shadow")
	main._close_modal()
	await _wait(0.3)

	await _things()
	quit(0)


## 每样东西两张：数到第二下、齐了那一下
func _things() -> void:
	for ev in main.content.events:
		if not ev.get("tandem") is Dictionary or (only != "" and not only.split(",").has(ev.id)):
			continue
		main.cards.on_event_started({"event": _pe(ev.id, _tandem("count", {"qing": 0, "mei": 1}, {"qing": 2, "mei": 2}))})
		await _wait(0.9)
		await _snap("t20_thing_" + ev.id.trim_prefix("t_"))
		main.tandem.stage.taps = {"qing": 3, "mei": 3}
		main.tandem.stage.finish(true)
		await _wait(0.7)
		await _snap("t21_done_" + ev.id.trim_prefix("t_"))
		main._close_modal()
		await _wait(0.3)
