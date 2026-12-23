extends SceneTree
## 选项断在路上（不需要服务器）：点了选项，消息没到服务器，重连以后快照说我还没选。
## 该替我再送一遍；以前界面写着「你选了…… TA 还在想」，服务器却在等我，两头都不动。
const Op := preload("res://scripts/net/protocol.gd")


class FakeNet extends "res://scripts/net/lifeline_client.gd":
	var sent := []
	func _send(op: int, body: Dictionary) -> void:
		sent.append([op, body])


var fails := 0


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	_run()


func _run() -> void:
	var main: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._start_preview()
	var net := FakeNet.new()
	main.net = net
	main.life = {"phase": "life", "turn": 12, "log": [], "memories": []}
	main.my_role = "qing"
	var plain: Array = main.content.events.filter(func(e): return e.kind == "mirror" and not e.has("tandem") and e.get("options", []).size() >= 2)
	var ev: Dictionary = plain[0]
	var pe := {"eventId": ev.id, "kind": "mirror", "roles": ["qing", "mei"], "choices": {}, "shadow": []}
	main.cards.on_event_started({"event": pe})
	main._resume_event(pe)
	check(net.sent.is_empty(), "还没选，重连不该替我选")
	var pick := str(ev.options[1].id)
	main.cards.pick(pick, str(ev.options[1].text), true)
	check(net.sent == [[Op.CHOOSE, {"optionId": pick}]], "选了就发")
	main._resume_event(pe)
	check(net.sent.size() == 2 and net.sent[1] == net.sent[0], "服务器说我还没选：同一个再送一遍")
	var got := pe.duplicate(true)
	got.mine = pick
	main._resume_event(got)
	check(net.sent.size() == 2, "服务器收到了就不再送")
	# 下一回又碰上同一件事：上回选的不作数
	main._close_modal()
	main.cards.on_event_started({"event": pe})
	main._resume_event(pe)
	check(net.sent.size() == 2, "上回选的不能带到下一回")
	net.free()
	if fails == 0:
		print("✓ unit_lost_choice：选项断在路上会再送一遍")
	quit(1 if fails > 0 else 0)
