extends SceneTree
## 双人戏的截图和录像：照着 duo_dump.mjs 存下来的那一场一条一条放（真规则走出来的消息），到点存图。
##   node tools/shots/duo_dump.mjs note /tmp/note.json
##   godot --path client --rendering-driver opengl3 --resolution 1920x1080 --script <仓库>/tools/shots/duo.gd -- --log=/tmp/note.json --out=<目录> --at=0,2,8.5
## 自己先看一眼加 --fast。录像：前面加 --write-movie <目录>/note.avi --fixed-fps 30，后面加 --demo。

class FakeNet extends "res://scripts/net/lifeline_client.gd":
	func _send(_op: int, _body: Dictionary) -> void:
		pass

var out_dir := "user://shots_duo"
var log_path := ""
var ats: Array = []
var demo := false
var fast := false  ## 只是自己看一眼：背后的实景画小一半，快四五倍
var tag := ""
var main: Node


func _initialize() -> void:
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--out="):
			out_dir = a.trim_prefix("--out=")
		elif a.begins_with("--log="):
			log_path = a.trim_prefix("--log=")
		elif a.begins_with("--at="):
			ats = Array(a.trim_prefix("--at=").split(",")).map(func(x): return float(x))
		elif a.begins_with("--tag="):
			tag = a.trim_prefix("--tag=")
		elif a == "--fast":
			fast = true
		elif a == "--demo":
			demo = true
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run()


func _wait(sec: float) -> void:
	await create_timer(sec).timeout


func _snap(name: String) -> void:
	if demo:
		return
	await RenderingServer.frame_post_draw
	root.get_texture().get_image().save_png("%s/%s%s.png" % [out_dir, tag, name])
	print("shot ", name)


## 离下一张图还远：背后的实景先别画（软件渲染一帧要一两秒）
func _render(on: bool) -> void:
	var back = main.duo.stage.back if main.duo.is_open() else null
	if back != null:
		back.vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if on else SubViewport.UPDATE_DISABLED


## 台子、背后的实景、里头的人：都跟着消息的钟走，不跟着这台机器一帧要画多久走
func _step(stage, dt: float) -> void:
	var all := [stage]
	if stage.back != null:
		all.append(stage.back)
		all.append_array(stage.back.figs)
	for n in all:
		n.set_process(false)
		n._process(dt)


## 这一场自己正要拍照（「头一回牵手」结算卡上那张）
func _posing() -> bool:
	var st = main.duo.stage
	return "_hold_t" in st and st.phase == "hold" and absf(st._t - st._hold_t - 6.8) < 0.6


func _run() -> void:
	load("res://scripts/world3d/stage3d.gd").mode = "on"  # 别因为软件渲染慢就换成平面的
	change_scene_to_file("res://scenes/main.tscn")
	await _wait(0.6)
	main = current_scene
	await _wait(0.6)
	main._start_preview()
	main.duo._nap(true)  # 街上那份反正盖着：不画，快得多
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(log_path))
	main.names = {"qing": "小满", "mei": "阿蘅"}
	await _wait(1.2)
	main.offline_preview = false
	main.guide.process_mode = Node.PROCESS_MODE_DISABLED
	main.life = {"phase": "life", "turn": 20}
	main.my_role = "qing"
	main.net = FakeNet.new()
	main.duo.haptics = false
	while main.fx.is_busy():
		await _wait(0.2)
	main.cards.on_event_started({"event": {"eventId": data.event, "kind": "mirror", "roles": ["qing", "mei"], "choices": {}, "shadow": [], "duo": data.duo}})
	var stage = main.duo.stage
	main.duo._nap(true)
	while stage.back == null and stage.DuoSet.ok():
		await process_frame
	if fast and stage.back != null:
		stage.back._render_scale = 0.5
		stage.back.vp.msaa_3d = Viewport.MSAA_DISABLED
		stage.back._resize()
	await _wait(1.0)
	await _snap("intro")
	await _wait(2.0 if demo else 0.1)
	main.duo.stage.skip_intro()
	# 一条一条放。画面的钟和消息的钟对着走；不录像的时候两张图中间快进
	var t := 0.0
	var i := 0
	var shots := ats.duplicate()
	var log: Array = data.log
	while i < log.size() and main.duo.is_open():
		var before := Time.get_ticks_usec()
		await process_frame
		var dt := 1.0 / 30.0
		if not demo:
			dt = 0.05
			_step(main.duo.stage, dt)
			_render(shots.is_empty() or float(shots[0]) - t < 0.5 or _posing())
		t += dt
		while i < log.size() and float(log[i].t) <= t:
			var e: Dictionary = log[i]
			i += 1
			if e.has("me"):
				if e.me.has("ink"):  # 自己那几笔：台子上本来是手指头先画上的
					main.duo.stage._msg({"ink": e.me.ink, "n": e.me.n, "r": "qing"})
				elif e.me.has("up"):
					main.duo.stage._msg({"up": 1, "r": "qing"})
				elif e.me.has("beam"):  # 「认座位」：光照到哪儿
					main.duo.stage._set_beam(e.me.beam, true)
				elif e.me.has("tilt"):  # 「共一把伞」：伞往谁那边偏；看路的几下（躲、推、跑）等服务器回
					main.duo.stage.tilt = float(e.me.tilt) / 100.0
				elif e.me.has("on"):  # 「后半夜」：手指头按着没有
					if "_on" in main.duo.stage:
						main.duo.stage._on = e.me.on
					else:   # 「下楼」：胳膊伸着、搭着
						main.duo.stage.on.qing = e.me.on
				elif e.me.has("foot"):  # 「骑车过桥」：踩一脚、身子往哪边歪、喊、捏闸
					main.duo.stage._stepped(int(e.me.foot))
				elif e.me.has("lean"):
					main.duo.stage._mine_lean = float(e.me.lean) / 100.0
				elif e.me.has("yell"):
					main.duo.stage.yell.qing = e.me.yell
				elif e.me.has("brake"):
					main.duo.stage.brake = e.me.brake
				elif e.me.has("p") or e.me.has("down"):  # 「头一回牵手」：手指头按着、伸到哪儿、松开
					var on: bool = e.me.get("down", true)
					main.duo.stage._down = on
					main.duo.stage._grip = on and e.me.has("p")
					main.duo.stage.down.qing = on
					if e.me.has("p"):
						main.duo.stage.at.qing = float(e.me.p) / 100.0
			elif main.duo.is_open():
				main.duo.on_msg(e.d)
		if not shots.is_empty() and t >= float(shots[0]):
			await _snap("%05.1f" % float(shots.pop_front()))
	_render(true)
	if data.entry is Dictionary:
		main._on_log_entries({"entries": [data.entry]})
	await _wait(2.6)
	await _snap("result")
	await _wait(2.5 if demo else 0.0)
	quit(0)
