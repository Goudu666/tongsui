extends SceneTree
## 两个人一起走（不需要服务器）：godot --headless --path client -s res://tests/unit_together.gd
## 老服务器没有这一栏就当没这回事；按住 TA 才牵、点一下是走过去、人远先走过去；被牵着的由服务器领、点地面换我领；
## TA 的牌子：不在跟前写「去找」、牵着写「松手」；该去的地方点一下直接到；镜头推近又退回原样；街坊有话对两个人说。


class FakeNet extends "res://scripts/net/lifeline_client.gd":
	var sent := []
	func _send(op: int, body: Dictionary) -> void:
		sent.append([op, body.duplicate(true)])


const OP := preload("res://scripts/net/protocol.gd")

var fails := 0
var main: Node


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	_run()


## 发出去的牵手消息里有几条带着这几样
func sent(what: Dictionary) -> int:
	return main.net.sent.filter(func(s): return s[0] == OP.WALK and what.keys().all(func(k): return s[1].get(k) == what[k])).size()


func world(walk: Variant, qx: float, mx: float, my := -1.0) -> void:
	var y: float = main.world.me().position.y
	var row := func(x: float, at: float) -> Dictionary: return {"x": x, "y": at, "act": null, "spot": null, "sleep": false, "seq": 0}
	var w: Dictionary = main.last_world.duplicate(true)
	w.merge({"tick": int(w.get("tick", 0)) + 2, "event": null, "slot": 2, "playing": false, "actors": {"qing": row.call(qx, y), "mei": row.call(mx, my if my >= 0.0 else y)}}, true)
	if walk != null:
		w["walk"] = walk
	main._on_world_state(w)
	var ta: Node2D = main.world.actors.mei
	ta.position = Vector2(mx, my if my >= 0.0 else y)
	ta.net_target = ta.position
	main._refresh_partner()


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._start_preview()
	for i in 60:
		if not main.fx.is_busy():
			break
		main.fx.dismiss()
		await process_frame
	main.net = FakeNet.new()
	main.my_role = "qing"
	main.names = {"qing": "小满", "mei": "阿蘅"}
	main.offline_preview = false
	main.modal.visible = false
	main.guide._seen_chapter = 1
	main.life["phase"] = "life"
	var person := func(who: String) -> Dictionary: return {"name": who, "alive": true, "diedAtAge": null, "needs": {"hunger": 80, "energy": 80, "mood": 60}, "flags": ["p_known"]}
	main.life["persons"] = {"qing": person.call("小满"), "mei": person.call("阿蘅")}
	var ui: Control = main.walk
	var w: Node = main.world
	var street: Dictionary = w.scenes.street
	var y := float((street.floors as Array)[-1])
	w.me().position = Vector2(1500, y)
	w._enter_scene(street)
	w._frame_camera(street)

	# ---------- 老服务器 ----------
	world(null, 1500, 1620)
	check(not ui.supported and ui.word() == "" and main.net.sent.filter(func(s): return s[0] == OP.WALK).is_empty(), "老服务器没有这一栏：什么都不发")

	# ---------- 按住 ----------
	world({}, 1500, 1620)
	check(ui.supported and sent({"ready": true}) == 1, "看见这一栏，说一声我会")
	world({}, 1500, 1620)
	check(sent({"ready": true}) == 1, "只说一回")
	check(ui._clear() and ui.hits(Vector2(1620, y - 80)) and not ui.hits(Vector2(1800, y - 80)), "点得着 TA，点不着空地")
	ui._press = 0.0
	ui._process(0.1)
	check(sent({"hold": true}) == 0, "刚按上还不算")
	ui._process(ui.HOLD)
	check(sent({"hold": true}) == 1 and ui._press < 0.0, "按够了就牵")
	world({}, 1500, 2100)
	ui._press = 0.0
	ui._process(ui.HOLD + 0.1)
	check(sent({"hold": true}) == 1 and ui._chase > 0.0 and absf(w.me().walk_target.x - (2100 - ui.BESIDE)) < 2.0, "人远：先走过去")
	w.me().position.x = 1950
	ui._process(0.05)
	check(sent({"hold": true}) == 2, "走到跟前就牵上")

	# ---------- 牵着 ----------
	w.me().position.x = 1500
	for i in 80:
		w._push_in(0.1)   # 刚到一个地方，镜头正从整幅走近：等它停稳
	var zoom: float = w.camera.zoom.x
	world({"lead": "qing", "n": 1, "led": "mei"}, 1500, 1556)
	check(ui.on() and not ui.following() and not w.led and w.paired and w.actors.mei.hand and w.street.together, "我领着：人还是我自己走")
	check(ui.word() == "松手" and main.hud.partner.get("go", "") == "松手", "牌子上写松手")
	check(not (w.street.duo_lines.get("old", []) as Array).is_empty(), "街坊有话对两个人说")
	world({"lead": "mei", "n": 1, "led": "qing"}, 1500, 1556)
	check(ui.following() and w.led, "TA 领着：我由服务器领")
	ui._take_x = 1300.0
	world({"lead": "qing", "n": 1, "led": "mei"}, 1500, 1556)
	ui._process(0.05)
	check(not w.led and absf(w.me().walk_target.x - 1300.0) < 2.0, "接过来领了，往刚才点的那儿走")
	ui.let_go()
	check(sent({"off": true}) == 1, "松手")
	world({}, 1500, 1556)
	check(not ui.on() and not w.paired and not w.led and not w.street.together, "松开了")
	for i in 80:
		w._push_in(0.1)
	check(absf(w.camera.zoom.x - zoom) < 0.02, "镜头退回原样 %f %f" % [w.camera.zoom.x, zoom])

	# ---------- 去找 TA、直接到 ----------
	var river := float((w.scenes.river.floors as Array)[-1])
	world({}, 1500, 900, river)
	check(ui.word() == "去找" and main.hud.partner.get("go", "") == "去找", "TA 在别的图上：去找")
	main.net.sent.clear()
	ui.find()
	check(sent({"go": "mate"}) == 1 and main.net.sent[-1][1].has("seq"), "点牌子：直接到 TA 那儿")
	check(ui.go("scene:river") and sent({"go": "scene:river"}) == 1, "主线路标：直接到")
	world({"lead": "qing", "n": 2, "led": "mei"}, 1500, 1556)
	check(not ui.go("scene:river"), "牵着的时候不丢下 TA 自己走")
	world({}, 1500, 1620)
	check(ui.word() == "", "就在跟前：什么都不写")
	# 有事摆着的时候都让开
	main.modal.visible = true
	check(not ui._clear() and ui.word() == "", "开着卡：让开")
	main.modal.visible = false

	print("✓ unit_together" if fails == 0 else "✗ unit_together：%d 处" % fails)
	quit(1 if fails > 0 else 0)
