extends SceneTree
## 结果卡没看完，新来的事先压着（不需要服务器）：godot --headless --path client -s res://tests/unit_held.gd
## 实机 12-20：二十六岁过完「站住脚」，当场又来了一件自己的事，关口揭晓刚弹出来就被那张选项卡盖掉，一个字没看着。
## 用真的主场景 + 一个只记账的假联机层：揭晓 / 自己那件事的下文开着时来了事 → 压着，关了才弹；压着的时候结了就不弹；等 TA 的卡照旧让路。


class FakeNet extends "res://scripts/net/lifeline_client.gd":
	var sent := []
	func _send(op: int, body: Dictionary) -> void:
		sent.append([op, body])


const Money := preload("res://scripts/ui/money.gd")
const Paper := preload("res://scripts/ui/paper.gd")

var fails := 0
var main: Node


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	_run()


func buttons() -> Array:
	return main.modal_card.find_children("*", "Button", true, false)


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
	for c in main.modal_body.find_children("*", "Control", true, false):
		if c is Paper.Headline:  # 大标题一个字一张纸片，不是 Label
			out.append(c.text)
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

	# ---- 正挑着习惯（不是结果卡）：来了一件事、一条结果、一天的小结，都排在后头 ----
	main.habits._offer = {"stat": "mind", "tier": 0, "ids": []}
	main._open_modal()
	main._label(main.modal_body, "养成一个习惯", 40)
	main._primary(main.modal_body, "先不挑", main._close_modal)
	main.cards.on_event_started(started(solo))
	check(texts().contains("养成一个习惯") and not main._held_event.is_empty(), "挑着习惯来了一件事：压着，别顶掉\n" + texts())
	main._on_log_entries({"entries": [after, {"turn": 56, "age": 26, "label": "26 岁", "kind": "day", "text": "这一天过去了。"}]})
	check(texts().contains("养成一个习惯") and main._held_logs.size() == 2, "结果和收工页也排着")
	press("先不挑")
	check(texts().contains("拆到两点"), "合上先看结果：\n" + texts())
	press("嗯")
	check(main.day_card != null, "再是收工页")
	press("下一个被记住的日子")
	check(texts().contains(str(solo.title)), "最后才是那件事：\n" + texts())
	main._on_world_state({"event": null, "actors": {}})
	main._close_modal()

	# ---- 选了一项，服务器没认：选项摆回来，不留在「你选了……」等一辈子 ----
	main.cards.on_event_started(started(mirror, ["qing", "mei"]))
	press(str(mirror.options[0].text))
	check(texts().contains("你选了"), "选了：\n" + texts())
	main._on_world_state({"event": {"eventId": mirror.id, "kind": "mirror", "roles": ["qing", "mei"], "chosen": {"qing": false, "mei": true}}, "actors": {}})
	main._on_net_failed("这条路现在走不了")
	await create_timer(1.3).timeout
	check(not texts().contains("你选了") and texts().contains(str(mirror.title)), "没认：选项摆回来了\n" + texts())
	# 认了的（那句「不行」说的是别的事）不动
	press(str(mirror.options[0].text))
	main._on_world_state({"event": {"eventId": mirror.id, "kind": "mirror", "roles": ["qing", "mei"], "chosen": {"qing": true, "mei": false}}, "actors": {}})
	main._on_net_failed("走近一点")
	await create_timer(1.3).timeout
	check(texts().contains("你选了"), "认了的不重摆")
	main._on_world_state({"event": null, "actors": {}})
	main._close_modal()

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

	# ---- 关口上要花的钱（服务器 costs / results.paid）：走得了的路票上写「要花」，锁着的照旧只写锁上那句；揭晓卡上自己那条路底下写花了多少 ----
	Money.set_age(30)
	var settle: Dictionary = main.events_by_id["m_settle"]
	var at_settle := started(settle, ["qing", "mei"])
	at_settle["locks"] = {"qing": {"buy": "积蓄 4.35 万，要 6.15 万"}, "mei": {}}
	at_settle["costs"] = {"qing": {"buy": 205, "rent": 88}, "mei": {"buy": 205, "rent": 88}}
	main.cards.on_event_started(at_settle)
	var tickets := {}
	for b in buttons():
		tickets[str(b.text).split("\n")[0]] = str(b.text)
	check(str(tickets.get("在附近租一间", "")).contains("要花 2.64 万"), "走得了、要花钱的路票上写着要花多少：%s" % tickets.get("在附近租一间", "（没有这张票）"))
	check(not str(tickets.get("买下一套自己的房", "")).contains("要花") and str(tickets.get("买下一套自己的房", "")).contains("积蓄 4.35 万"), "锁着的路照旧只写锁上那句：%s" % tickets.get("买下一套自己的房", ""))
	check(not str(tickets.get("还住老屋", "")).contains("要花"), "不花钱的路不写")
	main.cards.on_event_started(started(settle, ["qing", "mei"]))
	check(not texts().contains("要花"), "旧服务器不带 costs：路票照旧")
	var settled := {
		"turn": 60, "age": 30, "label": "30 岁那几年", "kind": "milestone", "minute": 390, "shadow": [], "resonance": true,
		"events": {"qing": "m_settle", "mei": "m_settle"}, "choices": {"qing": "rent", "mei": "rent"}, "text": "搬家那天互相搭了把手。",
		"results": {
			"qing": {"score": 145, "scored": true, "unit": "块", "option": "rent", "track": "job_desk", "was": "job_desk", "line": 88, "paid": 88, "left": 57},
			"mei": {"score": 161, "scored": true, "unit": "块", "option": "rent", "track": "job_own", "was": "job_own", "line": 88, "paid": 88, "left": 73},
		},
	}
	main._on_log_entries({"entries": [settled]})
	check(texts().contains("花了 2.64 万，存折上还剩 1.71 万。"), "揭晓卡上写着花了多少、还剩多少：\n" + texts())
	check(not texts().contains("2.19 万"), "对门还剩多少不写")
	press("往下过")

	# ---- 只剩一条路的关口：服务器替他定了，卡照样整张摆出来，自己按下去；没按之前揭晓压着 ----
	var open_path := ""
	var all_locks := {}
	for o in gate.options:
		if open_path == "" and not o.has("min"):
			open_path = str(o.id)
		else:
			all_locks[o.id] = "差 9 分"
	var at_only := started(gate, ["qing", "mei"])
	at_only["locks"] = {"qing": all_locks, "mei": {}}
	at_only.event["choices"] = {"qing": open_path, "mei": null}
	main.cards.on_event_started(at_only)
	check(main.modal.has_meta("gate_only") and texts().contains(str(gate.title)) and buttons().size() == gate.options.size(), "一条路也把整张选路卡摆出来：%d 张票" % buttons().size())
	main._on_log_entries({"entries": [reveal]})
	check(main.modal.has_meta("gate_only") and main._held_logs.size() == 1, "没按之前揭晓压着")
	main.cards.on_event_started(started(solo))
	check(main.modal.has_meta("gate_only") and texts().contains(str(gate.title)) and not main._held_event.is_empty(), "TA 选完就来了下一件：我这张没按，揭晓没看，先排着\n" + texts())
	for b in buttons():
		if not b.disabled and str(b.text).split("\n")[0] == str(main.cards.option_text(gate.id, open_path)):
			b.pressed.emit()
			break
	check(main.modal.visible and texts().contains("两个人各走各的那一步"), "按了才揭晓：\n" + texts())
	press("往下过")
	check(texts().contains(str(solo.title)), "揭晓看完才是下一件：\n" + texts())
	main._on_world_state({"event": null, "actors": {}})
	main._close_modal()

	if fails == 0:
		print("✓ 结果卡没看完，新来的事先压着：关口揭晓、自己那件事的下文 / 关了才弹 / 压着的时候结了就不弹 / 选项卡照旧让路 / 头一道关的那句在卡里 / 关口上要花的钱写在路票和揭晓卡上")
	main.queue_free()
	await process_frame
	quit(1 if fails > 0 else 0)
