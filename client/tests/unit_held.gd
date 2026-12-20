extends SceneTree
## 结果卡没看完，新来的事先压着（不需要服务器）：godot --headless --path client -s res://tests/unit_held.gd
## 实机 12-20：二十六岁过完「站住脚」，当场又来了一件自己的事，关口揭晓刚弹出来就被那张选项卡盖掉，一个字没看着。
## 用真的主场景 + 一个只记账的假联机层：揭晓 / 自己那件事的下文开着时来了事 → 压着，关了才弹；压着的时候结了就不弹；等 TA 的卡照旧让路。


class FakeNet extends "res://scripts/net/lifeline_client.gd":
	var sent := []
	func _send(op: int, body: Dictionary) -> void:
		sent.append([op, body])


var fails := 0
var main: Node


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	_run()


func buttons() -> Array:
	return main.modal_body.find_children("*", "Button", true, false)


func press(text: String) -> void:
	for b in buttons():
		if b.text == text:
			b.pressed.emit()
			return
	check(false, "没有「%s」这个按钮，只有 %s" % [text, buttons().map(func(b): return b.text)])


func texts() -> String:
	var out := []
	for l in main.modal_body.find_children("*", "Label", true, false):
		out.append(l.text)
	return "\n".join(out)


func started(ev: Dictionary, roles := ["qing"]) -> Dictionary:
	return {"event": {"eventId": ev.id, "kind": ev.kind, "roles": roles}}


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._start_preview()  # 进世界（离线，不连服务器）
	main.net = FakeNet.new()
	main.life = {"phase": "life", "turn": 56, "log": [], "memories": []}
	await process_frame
	var gate: Dictionary = main.events_by_id["m_rise"]
	var solos: Array = main.content.events.filter(func(e): return e.kind == "solo" and e.get("options", []).size() >= 2 and not e.has("tandem"))
	var solo: Dictionary = solos[0]
	var solo2: Dictionary = solos[1]
	var mirror: Dictionary = main.events_by_id["d_kite_tree"]

	# ---- 关口揭晓开着，自己的事到了：压着，揭晓还在 ----
	var reveal := {
		"turn": 56, "age": 26, "label": "26 岁", "kind": "milestone", "minute": 390, "shadow": [], "resonance": false,
		"events": {"qing": "m_rise", "mei": "m_rise"}, "choices": {"qing": "jump", "mei": "steady"}, "text": "两个人各走各的那一步。",
		"results": {
			"qing": {"score": 69, "scored": true, "unit": "分", "option": "jump", "track": "job_desk_r1", "line": 64},
			"mei": {"score": 0, "scored": false, "unit": "分", "option": "steady", "track": "job_craft"},
		},
	}
	main._on_log_entries({"entries": [reveal]})
	check(main.modal.visible and main.modal.has_meta("result") and texts().contains("两个人各走各的那一步"), "揭晓弹出来了：\n" + texts())
	main.cards.on_event_started(started(solo))
	check(main.modal.visible and texts().contains("两个人各走各的那一步") and not texts().contains(str(solo.title)), "来了一件自己的事：揭晓没被盖掉")
	check(not main._held_event.is_empty(), "那件事压着")
	press("往下过")
	check(main.modal.visible and texts().contains(str(solo.title)) and str(main.modal.get_meta("waiting_event", "")) == str(solo.id), "关了揭晓才弹那件事：\n" + texts())
	check(main._held_event.is_empty() and not main.modal.has_meta("result"), "弹出来就不压了，选项卡不算结果卡")

	# ---- 选项卡、等 TA 的卡照旧让路（没选完的那件服务器已经结了才会来下一件）----
	main.cards.on_event_started(started(solo2))
	check(texts().contains(str(solo2.title)) and main._held_event.is_empty(), "选项卡开着来了下一件：直接换上")

	# ---- 自己那件事的下文开着，来了一件默契的事：压着；压着的时候 TA 先选完、影子替我选了（WORLD 里没有它了）：关了也不弹 ----
	var after := {
		"turn": 56, "age": 26, "label": "26 岁", "kind": "solo", "minute": 400, "shadow": [], "resonance": null,
		"events": {"qing": solo2.id, "mei": null}, "choices": {"qing": solo2.options[0].id, "mei": null}, "text": "拆到两点，找着了。",
	}
	main._on_log_entries({"entries": [after]})
	check(main.modal.visible and main.modal.has_meta("result") and texts().contains("拆到两点"), "下文的卡：\n" + texts())
	main.cards.on_event_started(started(mirror, ["qing", "mei"]))
	check(texts().contains("拆到两点") and not main._held_event.is_empty(), "下文没看完：默契的事压着")
	main._on_world_state({"event": null, "actors": {}})
	check(main._held_event.is_empty(), "压着的那件结了：清掉")
	press("嗯")
	check(not main.modal.visible, "关了卡不再弹一张关不掉的")

	# ---- 压着的是关口：关了结果卡照样弹选路卡 ----
	main._on_log_entries({"entries": [after]})
	main.cards.on_event_started(started(gate, ["qing", "mei"]))
	check(texts().contains("拆到两点") and not main._held_event.is_empty(), "下文没看完：关口也压着")
	press("嗯")
	check(main.modal.visible and texts().contains(str(gate.title)), "关了才是关口：\n" + texts())
	check(not texts().contains("头一回"), "离线预览没进过河畔里：关口卡上不带头一回那句")

	# ---- 头一世的头一道关：那句怎么看这张卡写在卡里头，不再浮在卡片顶上压住页眉；第二道关不写 ----
	main.guide._live = true
	main.guide._done.erase("gate")
	main.cards.on_event_started(started(gate, ["qing", "mei"]))
	check(texts().contains("头一回") and texts().contains(main.guide.GATE_NOTE + "\n" + main.guide.GATE_NOTE_BOTH), "头一道关的卡上带那句：\n" + texts())
	main.guide._process(0.1)
	check(not main.guide._tip.visible, "不另贴纸条")
	main.cards.on_event_started(started(main.events_by_id["m_wed"], ["qing", "mei"]))
	check(texts().contains(str(main.events_by_id["m_wed"].title)) and not texts().contains("头一回"), "第二道关不带")

	if fails == 0:
		print("✓ 结果卡没看完，新来的事先压着：关口揭晓、自己那件事的下文 / 关了才弹 / 压着的时候结了就不弹 / 选项卡照旧让路")
	main.queue_free()
	await process_frame
	quit(1 if fails > 0 else 0)
