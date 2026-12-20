extends SceneTree
## godot --headless --path client -s res://tests/unit_puppet_bill.gd
## 用真的行动按钮开戏单，对门补了工序以后，手里这张戏单能直接开锣。

const Stage := preload("res://scripts/world3d/stage3d.gd")
const Op := preload("res://scripts/net/protocol.gd")
var fails := 0


class FakeNet extends "res://scripts/net/lifeline_client.gd":
	var sent := []
	func _send(op: int, body: Dictionary) -> void:
		sent.append([op, body])


func _initialize() -> void:
	process_frame.connect(_run, CONNECT_ONE_SHOT)


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		printerr("✗ ", what)


func find_button(bill: Node, title: String) -> Button:
	for b in bill.find_children("*", "Button", true, false):
		if b.text.begins_with(title):
			return b
	return null


func _run() -> void:
	Stage.enabled = false
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	main._start_preview()
	main.menu_always = true
	main.offline_preview = false
	var net := FakeNet.new()
	main.add_child(net)
	main.net = net
	var w: Node = main.world
	var actor = w.me()
	var stage: Dictionary = w.map.spots.filter(func(s): return s.id == "roof_stage")[0]
	actor.position = Vector2(stage.at[0], stage.at[1])
	actor.walk_target = actor.position
	w.age = 7
	w.slot = 3
	w.unlocks = {"qing": ["puppet_cut", "puppet_voice"], "mei": ["puppet_cut", "puppet_voice"]}
	main.last_world = {"actors": {"qing": {"sp": 0}, "mei": {"sp": 0}}}
	main.dock.show_spot_action()
	main.dock.on_action_pressed()
	var bill: Node = main.modal_body.get_node_or_null("PuppetBill")
	check(bill != null and main.modal.visible and net.sent.is_empty(), "点影戏班先开戏单，没发行动")
	if bill != null:
		check(find_button(bill, "剪纸驴") != null and find_button(bill, "练唱腔") != null, "初次可选两道工序")
		w.unlocks.qing = ["puppet_show", "puppet_finish"]
		w.slot = 1
		bill.refresh(main, [])
		check(find_button(bill, "剪纸驴") == null, "做完的工序从戏单上消失")
		var early := find_button(bill, "影戏开锣")
		check(early != null and early.disabled and early.text.contains("15:30"), "上午写明几点开场")
		w.slot = 3
		main.last_world.actors.qing.sp = 140
		bill.refresh(main, [])
		var late := find_button(bill, "影戏开锣")
		check(late != null and late.disabled, "只剩四十分钟不够演一场")
		main.last_world.actors.qing.sp = 120
		bill.refresh(main, [])
		var show := find_button(bill, "影戏开锣")
		check(show != null and not show.disabled, "恰好留了一小时")
		if show != null:
			show.pressed.emit()
		check(not main.modal.visible and net.sent == [[Op.ACT, {"spot": "roof_stage", "once": true, "action": "puppet_show"}]], "准确发一回开锣")
	if fails == 0:
		print("✓ 楼顶影戏班：点开戏单、对门补位、时段和余量、开锣消息")
	quit(1 if fails else 0)
