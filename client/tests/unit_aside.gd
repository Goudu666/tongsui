extends SceneTree
## 插一手（不需要服务器）：godot --headless --path client -s res://tests/unit_aside.gd
## TA 碰上事递来一张小的、点一项发一回、抢话要按两下、开着别的卡先等着、事结了收走；我碰上事，TA 指的那一项盖上印、改主意跟着挪；听没听两边各说一句。


class FakeNet extends "res://scripts/net/lifeline_client.gd":
	var sent := []
	func _send(op: int, body: Dictionary) -> void:
		sent.append([op, body])


const OP := preload("res://scripts/net/protocol.gd")

var fails := 0
var main: Node


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	_run()


func sent(what: Dictionary) -> int:
	return main.net.sent.filter(func(s): return s == [OP.ASIDE, what]).size()


func world(event: Variant) -> void:
	var w: Dictionary = main.last_world.duplicate(true)
	w.merge({"actors": {}, "tick": int(w.get("tick", 0)) + 2, "event": event}, true)
	main._on_world_state(w)


func stamps(root: Node) -> Array:
	return root.find_children("AsideStamp", "", true, false).map(func(s): return [str(s.get_parent().get_meta("oid", "")), s.word])


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._start_preview()
	main.net = FakeNet.new()
	main.my_role = "qing"
	main.names = {"qing": "小满", "mei": "阿蘅"}
	main.offline_preview = false
	var ui: Control = main.aside
	# 挑一件三个选项、没门槛的平常事
	var ev: Dictionary = {}
	for e in main.events_by_id.values():
		if e.get("kind") == "solo" and e.options.size() == 3 and e.options.all(func(o): return not o.has("requires") or o.requires == null):
			ev = e
			break
	var ids: Array = ev.options.map(func(o): return str(o.id))
	var theirs := {"eventId": ev.id, "kind": "solo", "roles": ["mei"], "choices": {}, "shadow": [], "aside": {"by": "qing", "grab": true}}

	check(ui.retell("他拍拍你的肩：「你去？」你没说话。", "阿蘅") == "他拍拍阿蘅的肩：「你去？」TA没说话。", ui.retell("他拍拍你的肩：「你去？」你没说话。", "阿蘅"))
	check(ui.retell("你们俩都在。", "阿蘅") == "你们俩都在。", "你们不换")

	# 插不上手的：照旧只说一句
	var plain := theirs.duplicate()
	plain.erase("aside")
	main.cards.on_event_started({"event": plain})
	await process_frame
	check(not ui.showing() and main.toast_label.text.begins_with("TA 那边"), "插不上手就只说一句")

	# 我开着别的卡：等我合上再递
	main._open_modal()
	main.cards.on_event_started({"event": theirs})
	await process_frame
	check(not ui.showing(), "开着别的卡先等着")
	main._close_modal()
	main.fx._busy_card = false  # 进门那张章首卡算揭开了
	await process_frame
	check(ui.showing() and sent({"look": true}) == 1, "合上就递过来，TA 知道我在看")
	var opts: Array = ui.sheet.find_children("*", "Button", true, false).filter(func(b): return b.has_meta("oid"))
	check(opts.map(func(b): return b.get_meta("oid")) == ids, "几个选项都在")
	opts[1].pressed.emit()
	opts[1].pressed.emit()
	check(sent({"say": ids[1]}) == 1 and stamps(ui.sheet) == [[ids[1], "我指的"]], "点一项发一回：%s" % [stamps(ui.sheet)])
	opts[2].pressed.emit()
	check(sent({"say": ids[2]}) == 1 and stamps(ui.sheet) == [[ids[2], "我指的"]], "改主意，印跟着挪")
	ui.grab_btn.pressed.emit()
	opts[2].pressed.emit()
	check(sent({"grab": ids[2]}) == 1 and stamps(ui.sheet) == [[ids[2], "我抢着说"]] and not ui.grab_btn.visible, "抢话要先按那一下")
	opts[0].pressed.emit()
	check(sent({"say": ids[0]}) == 0, "话抢出去了，改不了")
	world(theirs)
	check(ui.showing(), "事还没结，留着")
	# 年代大事这会儿到了：等 TA 这件完了再弹，整屏一张盖上来就看不见 TA 在挑哪个了
	main._met = true
	main._pump_era(1.0)
	main._pump_era(1.0)
	check(not main.fx.is_busy() and main._met, "正插着手，年代卡先等着")
	main._met = false
	world(null)
	await process_frame
	check(not ui.showing(), "结了就收走")
	var e := {"turn": 20, "age": 8, "label": "8 岁 · 秋", "kind": "solo", "events": {"qing": null, "mei": ev.id}, "choices": {"qing": null, "mei": ids[0]}, "shadow": [], "resonance": null, "text": "一句",
		"aside": {"by": "qing", "kind": "grab", "id": ids[2], "heed": false, "line": "小满抢着说，阿蘅没让。"}}
	ui.on_entry(e)
	check(main.toast_label.text == "阿蘅没让你抢，自己选了「%s」。" % ev.options[0].text, main.toast_label.text)
	e.aside = {"by": "qing", "kind": "say", "id": ids[0], "heed": true, "line": ""}
	ui.on_entry(e)
	check(main.toast_label.text == "阿蘅听了你的。", main.toast_label.text)

	# 反过来：整屏的墨卡正摆着，TA 那张等它揭开了再递
	main.fx._busy_card = true
	main.cards.on_event_started({"event": theirs})
	await process_frame
	check(not ui.showing(), "墨卡底下不递")
	main.fx._busy_card = false
	await process_frame
	check(ui.showing(), "墨卡揭开就递过来")
	# 章末挑哪天留着那张开了：先收到后头，挑完了再露出来
	main.keeps._want = true
	await process_frame
	check(not ui.sheet.visible, "挑哪天留着的时候不压在上头")
	main.keeps._want = false
	await process_frame
	check(ui.sheet.visible, "挑完了又露出来")
	world(null)
	await process_frame

	# 收起来：告诉 TA 不看了，这件事不再递
	main.cards.on_event_started({"event": theirs})
	await process_frame
	ui._put_away()
	await process_frame
	check(sent({"look": false}) == 1 and not ui.showing(), "收起来就不再弹")

	# 我碰上事，TA 在看
	var mine := {"eventId": ev.id, "kind": "solo", "roles": ["qing"], "choices": {}, "shadow": [], "aside": {"by": "mei", "grab": true}}
	main.cards.on_event_started({"event": mine})
	check(main.modal.visible and not ui.showing(), "我的事还是我那张大卡")
	ui.on_beat({"event": ev.id, "by": "mei", "kind": "look", "on": true})
	check(main.modal_body.get_node("AsideNote").text == "阿蘅凑过来看着呢。", "TA 在看，说一声")
	ui.on_beat({"event": ev.id, "by": "mei", "kind": "say", "id": ids[0]})
	check(stamps(main.modal_body) == [[ids[0], "阿蘅指的"]], "TA 指的盖上印：%s" % [stamps(main.modal_body)])
	ui.on_beat({"event": "别的事", "by": "mei", "kind": "say", "id": ids[1]})
	ui.on_beat({"event": ev.id, "by": "mei", "kind": "grab", "id": ids[1]})
	check(stamps(main.modal_body) == [[ids[1], "阿蘅抢着说"]], "抢话：%s" % [stamps(main.modal_body)])
	check(main.net.sent.filter(func(s): return s[0] == OP.CHOOSE).is_empty(), "抢归抢，不替我选")
	# 断线重连：印还在
	mine.aside = {"by": "mei", "grab": false, "kind": "say", "id": ids[2]}
	main.cards.on_event_started({"event": mine})
	await process_frame
	check(stamps(main.modal_body) == [[ids[2], "阿蘅指的"]], "重连补上那枚印")
	# 结果卡上多一句
	e.events = {"qing": ev.id, "mei": null}
	e.choices = {"qing": ids[1], "mei": null}
	e.aside = {"by": "mei", "kind": "say", "id": ids[2], "heed": false, "line": "阿蘅指的是另一项，小满没听。"}
	main.cards._show_after(e)
	check(main.modal_body.find_children("*", "Label", true, false).any(func(l): return l.text == "阿蘅指的是另一项，你没听。"), "结果卡上那一句，自己是「你」")
	print("✓ unit_aside" if fails == 0 else "✗ unit_aside：%d 处" % fails)
	quit(1 if fails > 0 else 0)
