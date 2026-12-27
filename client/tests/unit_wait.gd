extends SceneTree
## 谁等谁、「你不在的时候」（不需要服务器）：godot --headless --path client -s res://tests/unit_wait.gd
## 用真的主场景 + 一个只记账的假联机层：等 TA 的卡写还有几秒 / 被等的那一边最后一分钟提一句 / 回来先说过了什么、再问欠着的 / 走了的人在看时字幕说日子停着。


class FakeNet extends "res://scripts/net/lifeline_client.gd":
	var sent := []
	func _send(op: int, body: Dictionary) -> void:
		sent.append([op, body])


const WaitUI := preload("res://scripts/duet/wait_ui.gd")

var fails := 0
var main: Node


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	_run()


func texts() -> String:
	var out := []
	for l in main.modal_body.find_children("*", "Label", true, false):
		out.append(l.text)
	return "\n".join(out)


func press(text: String) -> void:
	for b in main.modal_card.find_children("*", "Button", true, false):
		if b.text == text:
			b.pressed.emit()
			return
	check(false, "没有「%s」这个按钮" % text)


func world(hold: Variant, still := false, event: Variant = null) -> void:
	var w: Dictionary = main.last_world.duplicate(true)
	w.merge({"actors": {}, "tick": int(w.get("tick", 0)) + 2, "hold": hold, "still": still, "event": event}, true)
	main._on_world_state(w)


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._start_preview()  # 进世界（离线，不连服务器）
	main.net = FakeNet.new()
	main.my_role = "qing"
	main.names = {"qing": "小满", "mei": "阿蘅"}

	# 顺手的事：这一段做过了、还不饿的，按钮上照实写，不让人白按
	var Dock: GDScript = load("res://scripts/action_dock.gd")
	var wash := {"id": "wash", "quick": true, "needs": {"clean": 40}}
	var eat := {"id": "eat", "quick": true, "needs": {"hunger": 60}}
	var now := {"quick": ["mei:wash"], "needs": {"qing": {"hunger": 95}, "mei": {"hunger": 40}}}
	check(Dock.quick_no(now, "qing", wash) == "顺手的事" and Dock.quick_no(now, "mei", wash) == "刚做过，等下一段", "刚洗过的写明白")
	check(Dock.quick_no(now, "qing", eat) == "还不饿" and Dock.quick_no(now, "mei", eat) == "顺手的事", "吃饱了的写明白")
	check(Dock.quick_no({}, "qing", eat) == "顺手的事", "旧服务器不发，照旧")

	# 一行字怎么写
	check(WaitUI.partner_line({}, true) == "TA 已经选好了", "选好了")
	check(WaitUI.partner_line({"role": "mei", "sec": 80, "away": false, "slot": false}, false) == "TA 还在想……", "时间还多：不催")
	check(WaitUI.partner_line({"role": "mei", "sec": 45, "away": false, "slot": false}, false).contains("45 秒"), "最后一分钟写秒数")
	check(WaitUI.partner_line({"role": "mei", "sec": 170, "away": true, "slot": false}, false).contains("2 分 50 秒"), "走开了：写还等多久")

	# 等 TA 的卡
	var cat: Dictionary = main.events_by_id["c_stray_cat"]
	main.life = {"phase": "life", "turn": 6, "log": [], "logTotal": 0, "persons": {"qing": {"alive": true, "flags": []}, "mei": {"alive": true, "flags": []}}}
	main.cards.on_event_started({"event": {"eventId": cat.id, "kind": "mirror", "roles": ["qing", "mei"]}})
	main.cards.pick(str(cat.options[0].id), str(cat.options[0].text), true)
	var ev := {"eventId": cat.id, "kind": "mirror", "roles": ["qing", "mei"], "chosen": {"qing": true, "mei": false}}
	world({"role": "mei", "sec": 42, "away": true, "slot": false}, false, ev)
	check(texts().contains("再等 42 秒，影子替 TA 选"), "卡上写还等多久：%s" % texts())
	main._close_modal()

	# 被等的是我：一分钟提一句，二十秒再提一句，中间不重复
	main.toast_label.text = ""
	world({"role": "qing", "sec": 75, "away": false, "slot": false}, false, ev)
	check(main.toast_label.text == "", "还早：不催")
	world({"role": "qing", "sec": 58, "away": false, "slot": false}, false, ev)
	check(main.toast_label.text.contains("TA 在等你"), "最后一分钟提一句")
	main.toast_label.text = ""
	world({"role": "qing", "sec": 40, "away": false, "slot": false}, false, ev)
	check(main.toast_label.text == "", "提过了不重复")
	world({"role": "qing", "sec": 19, "away": false, "slot": false}, false, ev)
	check(main.toast_label.text.contains("19 秒"), "二十秒再提一句")
	# 一段日子：按钮底下写着，不再弹提示条
	main.toast_label.text = ""
	world({"role": "qing", "sec": 30, "away": false, "slot": true})
	check(main.toast_label.text == "" and main.waits.slot_mine_text() == "TA 在等你 · 30 秒", "这一段：写在按钮底下")
	world({"role": "mei", "sec": 30, "away": false, "slot": true})
	check(main.waits.slot_wait_text() == "等 TA 定这一段 · 再等 30 秒" and main.waits.slot_mine_text() == "", "等的那一边也看得见")

	# 头一世指着「爱好」的纸条也在左下角：小字站到它上头，不压在底下
	main.hobby.entry.position = Vector2(40.0, main.ui.size.y - 180.0)
	main.guide._tip_id = "hobby"
	main.guide._tip.visible = true
	main.guide._tip.modulate.a = 1.0
	main.guide._place_tip()
	main._toast("TA 在等你。再过 58 秒，影子替你定这一段。")
	main._toast_place(0.0)
	var tip: Rect2 = main.guide.tip_rect()
	var note := Rect2(main.toast.position, main.toast.size)
	check(main._toast_at == "corner" and tip.has_area() and note.end.y <= tip.position.y, "小字让开纸条：%s %s" % [note, tip])
	main.guide._hide_tip()
	check(not main.guide.tip_rect().has_area(), "纸条收了就不用让")
	world(null)
	check(main.waits.slot_tail() == "", "不等了就不写")

	# 写信：两个人今晚回的床在同一片，按钮灰着说清楚；分在两片才写得了
	for pair in [["rent_bed", true], ["door_qing", false]]:
		main.last_world["tracks"] = {"qing": {"bed": pair[0]}, "mei": {"bed": "door_mei"}}
		check(main.dock._apart() == pair[1], "床在 %s：%s写信" % [pair[0], "该" if pair[1] else "用不着"])
	main.last_world.erase("tracks")
	check(main.dock._apart(), "旧服务器不发 bed：照旧让按")

	# 你不在的时候：先说过了什么，再问欠着的
	var gate: Dictionary = {}
	for e in main.content.events:
		if e.kind == "milestone":
			gate = e
			break
	var pick: Dictionary = gate.options[0]
	var log := [
		{"turn": 6, "age": 4, "label": "4 岁 · 立春", "kind": "day", "events": {"qing": null, "mei": null}, "choices": {"qing": null, "mei": null}, "shadow": [], "text": "看过的一天"},
		{"turn": 7, "age": 4, "label": "4 岁 · 立夏", "kind": "mirror", "events": {"qing": cat.id, "mei": cat.id}, "choices": {"qing": cat.options[1].id, "mei": cat.options[0].id}, "shadow": ["qing"], "text": ""},
		{"turn": 8, "age": 4, "label": "4 岁 · 立秋", "kind": "milestone", "events": {"qing": gate.id, "mei": gate.id}, "choices": {"qing": pick.id, "mei": pick.id}, "shadow": ["qing"], "text": ""},
		{"turn": 8, "age": 4, "label": "4 岁 · 立秋", "kind": "together", "events": {"qing": null, "mei": null}, "choices": {"qing": null, "mei": null}, "shadow": [], "text": "一起下棋"},
	]
	var life := {"phase": "life", "turn": 9, "log": log, "logTotal": 104, "duet": {"owed": {"qing": [{"turn": 7, "age": 4, "label": "4 岁 · 立夏", "eventId": cat.id, "shadow": cat.options[1].id, "partner": cat.options[0].id, "outcome": "miss"}], "mei": []}, "keep": 8}}
	var rows: Dictionary = WaitUI.rows_of(life, {"turn": 7, "days": 2, "log": 101}, "qing", main.events_by_id, main.names)
	check(rows.list.size() == 1 and rows.more == 0, "只说关口那件：%s" % [rows])
	if rows.list.size() == 1:
		check(rows.list[0].title == gate.title and rows.list[0].text == pick.text and rows.list[0].by_shadow, "哪道关、影子选了什么")
	check(WaitUI.rows_of(life, {"turn": 6, "days": 3, "log": 100}, "qing", main.events_by_id, main.names).list.size() == 1, "长卷只带了尾巴也对得上")
	main.life.merge(life, true)
	main.waits.on_snapshot({"away": {"turn": 7, "days": 2, "log": 101}})
	var t := texts()
	check(main.modal.visible and t.contains("你不在的时候") and t.contains("过了 2 个日子"), "摆出来：%s" % t)
	check(t.contains(str(gate.title)) and t.contains(str(pick.text)), "关口写着")
	check(t.contains("有 1 件事，TA 想听你自己说") and not t.contains(str(cat.options[1].text)), "欠着的那件只说有，不说影子选了什么")
	main.cards.on_event_started({"event": {"eventId": cat.id, "kind": "mirror", "roles": ["qing", "mei"]}})
	check(texts().contains("你不在的时候"), "没看完，新来的事先压着")
	main._held_event = {}
	press("接着过")
	check(texts().contains("换了你") or texts().contains("你不在的那天"), "看完了接着问欠着的：%s" % texts())
	main.duet._later()
	main.waits.on_snapshot({"away": {"turn": 9, "days": 0, "log": 104}})
	check(not main.modal.visible, "什么都没错过：不弹")

	# 走了的人在看，TA 也不在：字幕挂着；TA 回来接着说
	main.life.persons.qing = {"alive": false, "diedAtAge": 70}
	main.after.begin()
	world(null, true)
	for i in 3:
		await process_frame
	check(main.waits.still() and (main.after._line.contains("日子停着") or not main.after.visible), "字幕：日子停着（%s）" % main.after._line)
	world(null, false)
	main.after._process(0.1)
	check(not main.after._line.contains("日子停着"), "TA 回来：换掉")

	if fails == 0:
		print("✓ 在等谁、还有几秒：等的那边写在卡和按钮上，被等的那边最后一分钟提两句 / 你不在的时候：先说过了什么，欠着的只说有几件 / 走了的人在看、TA 不在：日子停着")
	quit(1 if fails > 0 else 0)
