extends SceneTree
## godot --headless --path client -s res://tests/unit_photo_call.gd
## 合影：摆姿势之前先叫一声、点头了才摆；被叫的那边有条子、站好、收到底片洗一张、洗完原样还；对门不在、旧服务器照旧各拍各的。

const Stage := preload("res://scripts/world3d/stage3d.gd")
const Lab := preload("res://scripts/world3d/photo_lab.gd")
var fails := 0


class FakeNet extends "res://scripts/net/lifeline_client.gd":
	var sent: Array = []
	func _send(op: int, body: Dictionary) -> void:
		if op == Op.PHOTO:
			sent.append(body)


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("✗ ", what)


func _frames(n: int) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	Stage.set_mode("on", false)
	var main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await _frames(2)
	main._start_preview()
	main.set_process(false)
	await _frames(3)
	var w = main.world
	var st: CanvasLayer = w.stage3d
	w.set_stage("young")
	var net := FakeNet.new()
	main.add_child(net)
	main.net = net
	var call: Control = main.photo_call
	main.sysmenu._open_studio()
	await _frames(3)
	var f: Control = main.sysmenu.studio.finder
	f.stand(900.0)
	st._sync_actors(0.0)

	# 逛逛、旧服务器：不用叫，点了就摆
	f.pick(1)
	check(f.pose == 1 and net.sent.is_empty(), "逛逛的时候不用叫")
	main.offline_preview = false
	main._partner_online = true
	call.on_world({})
	f.pick(2)
	check(f.pose == 2 and net.sent.is_empty(), "旧服务器没有这一栏：照旧各摆各的")
	f.strike(0)

	# 拿相机的那边
	call.on_world({"photo": {}})
	main._partner_online = false
	check(not call.should_ask(), "对门不在：不用等 TA")
	main._partner_online = true
	f.pick(1)
	check(f.pose == 0 and net.sent == [{"ask": 1}], "先叫一声，没点头不摆：%s" % [net.sent])
	var me := str(main.my_role)
	var ta := "mei" if me == "qing" else "qing"
	call.on_world({"photo": {"by": me, "pose": 1, "st": "ask"}})
	check(call.waiting() and not call._slip.visible, "条子在 TA 那边，不在我这边")
	check(not call.send_film(f.film()), "没点头，底片不发")
	call.on_world({"photo": {"by": me, "pose": 1, "st": "yes"}})
	check(f.pose == 1 and call.together(), "点头了就摆上")
	f.pick(3)
	check(f.pose == 3 and net.sent[-1] == {"ask": 3}, "站好了随便换，告诉 TA 一声")
	var film: Dictionary = f.film()
	check(call.send_film(film) and net.sent[-1].film == film and JSON.stringify(film).length() < 700, "底片发出去：%d 字节" % JSON.stringify(film).length())
	call.on_world({"photo": {}})
	check(f.pose == 0, "TA 走开了，姿势收起来")
	f.pick(1)
	call.on_world({"photo": {"by": me, "pose": 1, "st": "ask"}})
	call.on_world({"photo": {"by": me, "pose": 1, "st": "no"}})
	check(f.pose == 0, "TA 摇头就不摆")
	call.on_world({"photo": {"by": me, "pose": 1, "st": "yes"}})
	main.sysmenu.close_studio()
	check(net.sent[-1] == {"yes": false}, "收起相机，TA 也不用站着了")
	call.on_world({"photo": {}})
	await _frames(2)

	# 被叫的那边
	call.on_world({"photo": {"by": ta, "pose": 1, "st": "ask"}})
	check(call._slip.visible and call._yes.visible and call._text.text.contains("牵着手") and st.pose.is_empty(), "条子上写着谁、想怎么拍：%s" % call._text.text)
	check(call._slip.position.x > 0.0 and call._slip.get_rect().end.x < call.size.x, "条子在屏幕里")
	call._yes.pressed.emit()
	check(net.sent[-1] == {"yes": true}, "点头")
	call.on_world({"photo": {"by": ta, "pose": 1, "st": "yes"}})
	check(call._slip.visible and not call._yes.visible and st.pose.get("duet", "") == "hands", "站好了：台上也摆成那样")
	film.map = str(w.scene.id)
	film.m = 1130.0
	var minute: float = st.minute
	await call.on_film({"by": ta, "film": film})
	check(st.lens == null and is_equal_approx(st.minute, minute) and st.pose.get("duet", "") == "hands" and not st.vp.transparent_bg, "洗完镜头、钟点还回去，人还站着")
	film.map = "nowhere"
	await call.on_film({"by": ta, "film": film})
	check(st.lens == null, "不在一张图上：不洗")
	call.on_world({"photo": {}})
	check(st.pose.is_empty() and not call._slip.visible, "散了：姿势、条子都收")
	# 我也正拿着相机的时候 TA 叫我
	main.offline_preview = true
	for i in 600:   # 收相机那一下转场走完
		if not main.fx.is_busy():
			break
		await process_frame
	main.sysmenu._open_studio()
	main.offline_preview = false
	call.on_world({"photo": {"by": ta, "pose": 0, "st": "ask"}})
	check(call._slip.visible and call.get_index() > main.sysmenu.studio.get_index(), "条子盖在取景框上头")
	call._yes.pressed.emit()
	check(main.sysmenu.studio == null, "点头就先把自己的相机收起来")
	call.reset()
	main.net = null
	print("✓ unit_photo_call：先叫一声、点头才摆、底片各洗一张、散得干净" if fails == 0 else "%d 处不对" % fails)
	quit(1 if fails > 0 else 0)
