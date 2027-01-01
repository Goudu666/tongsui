extends SceneTree
## 心思（不需要服务器）：godot --headless --path client -s res://tests/unit_focus.gd
## 理数的函数，加真的主场景配一个只记账的假联机层：该定的时候递卡、点一张发一回、照着过时点地面算要回来、收工页自己翻、碰一下停住、岔口一点就去。


class FakeNet extends "res://scripts/net/lifeline_client.gd":
	var sent := []
	func _send(op: int, body: Dictionary) -> void:
		sent.append([op, body])


const Card := preload("res://scripts/ui/focus_card.gd")
const Sheet := preload("res://scripts/ui/focus_sheet.gd")
const OP := preload("res://scripts/net/protocol.gd")

var fails := 0
var main: Node


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	_run()


func world(mine: Dictionary, theirs := {}) -> void:
	var w: Dictionary = main.last_world.duplicate(true)
	w.merge({"actors": {}, "tick": int(w.get("tick", 0)) + 2, "event": null, "focus": {"qing": mine, "mei": theirs}}, true)
	main._on_world_state(w)


func sent(what: Dictionary) -> int:
	return main.net.sent.filter(func(s): return s == [OP.FOCUS, what]).size()


func tap(at: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = at
	main.focus._input(e)
	main.focus._unhandled_input(e)


func _run() -> void:
	var content: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/content.json"))
	_cards(content)
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._start_preview()  # 进世界（离线，不连服务器）
	main.net = FakeNet.new()
	main.my_role = "qing"
	main.names = {"qing": "小满", "mei": "阿蘅"}
	main.offline_preview = false
	var ui: Control = main.focus
	# 旧服务器不发：什么都不露面
	world({})
	check(not ui.tag.visible and not ui.auto() and not ui.lent(), "旧服务器：小签不露面")
	# 该定了：开头让人看清醒在哪儿，再递卡（头一天的牌子一样一样露，小签那时候还不摆，见 unit_unveil.gd）
	main.life["turn"] = 1
	var due := {"id": null, "due": true, "on": true, "auto": false, "x": 0, "can": ["study", "body", "people", "you", "free"], "aim": {}, "last": null, "ask": null}
	world(due, {"id": "body", "due": false})
	check(ui.tag.visible and ui._tag_text() == "定个心思", "小签提醒该定了")
	check(not main.modal.visible, "不是一醒来就糊脸")
	ui._process(2.0)
	check(main.modal.visible, "过一会儿递卡")
	var tickets: Array = main.modal_body.find_children("*", "BaseButton", true, false).filter(func(b): return b is Sheet.Ticket)
	check(tickets.size() == 5, "摆五张：%d" % tickets.size())
	check(tickets.size() == 5 and tickets[1].theirs == "阿蘅" and tickets[0].theirs == "", "TA 定了哪样看得见")
	if tickets.size() == 5:
		tickets[0].pressed.emit()
		tickets[0].pressed.emit()
	check(sent({"id": "study"}) == 1 and not main.modal.visible, "连点两下只定一回")
	world(due)
	ui._process(2.0)
	check(not main.modal.visible, "同一天不再自己弹")
	# 照着过：人归服务器走，大按钮写「我来」；点地面就是要回来
	var on := {"id": "study", "due": false, "on": true, "auto": true, "x": 12, "can": due.can, "aim": {}, "last": null, "ask": null}
	world(on)
	check(ui.auto() and main.world.led and ui._tag_text() == Card.name_of(Card.find(content, "study"), ui._stage()), "照着过：%s" % ui._tag_text())
	check(ui.sub_text().contains("+12%"), ui.sub_text())
	# 走着玩的城：日子照着过，脚还归人，点地面也不算要回来
	main.world.free_walk = true
	world(on)
	check(ui.auto() and main.world.drift and not main.world.led, "在城里：日子自己过，不领着人走")
	tap(Vector2(900, 500))
	check(sent({"mine": true}) == 0 and ui.auto(), "在城里点地面接着逛，不把这一段要回来")
	main.world.free_walk = false
	world(on)
	check(main.world.led and not main.world.drift, "横版照旧")
	tap(Vector2(900, 500))
	check(sent({"mine": true}) == 1 and not ui.auto() and not main.world.led, "点地面，这一段归我")
	world(on)
	check(not ui.auto(), "路上那份旧的不听")
	var mine := on.duplicate()
	mine.auto = false
	ui._mine_until = 0
	world(mine)
	check(ui.lent(), "要回来的那一段：能还")
	ui.give_back()
	check(sent({"mine": false}) == 1, "接着照过")
	# 岔口
	var fork := on.duplicate()
	fork.seek = {"n": 7, "by": "mei", "act": "放风筝"}
	fork.ask = {"n": 4, "act": "踢球"}
	world(fork)
	check(main.toast_label.text == "阿蘅来叫你，一块儿放风筝", main.toast_label.text)
	check(ui.ask_btn.visible and ui.ask_btn.text == "阿蘅在踢球，过去吗", ui.ask_btn.text)
	ui.ask_btn.pressed.emit()
	world(fork)
	check(sent({"join": true}) == 1 and not ui.ask_btn.visible, "点了就去，同一回不再问")
	# 我这边那位去找 TA：同一回只报一声
	fork.seek = {"n": 8, "by": "qing", "act": "放风筝"}
	world(fork)
	check(main.toast_label.text == "去叫阿蘅，一块儿放风筝", main.toast_label.text)
	main.toast_label.text = ""
	world(fork)
	check(main.toast_label.text == "", "同一回不报第二声")
	# 自己翻页：能翻的才翻，碰一下停住
	world(on)
	main._open_modal(main.MODAL_WIDE, true)
	main.modal_body.add_child(Label.new())
	ui._process(0.1)
	check(sent({"hold": true}) == 1, "开着卡：告诉那边先别走")
	ui._process(60.0)
	check(main.modal.visible, "没说能翻的卡不自己翻")
	main.modal.set_meta("turns", true)
	ui._process(0.1)
	tap(Vector2(5, 5))
	ui._process(60.0)
	check(main.modal.visible, "碰过一下，停住了")
	main._open_modal(main.MODAL_WIDE, true)
	main.modal_body.add_child(Label.new())
	main.modal.set_meta("turns", true)
	await process_frame
	ui._process(0.1)
	ui._process(60.0)
	check(not main.modal.visible, "看够了自己翻")
	main.fx._busy_card = false  # 进世界时排着的章首卡，这里不看
	ui._process(0.1)
	check(sent({"hold": false}) == 1, "翻过去了，接着走")
	_skims(on)
	print("✓ unit_focus" if fails == 0 else "✗ unit_focus：%d 处不对" % fails)
	quit(0 if fails == 0 else 1)


## 剪接的日子（ui/skim_ui.gd）：一下子挪远了才扫色版，一天过完落相片、不弹收工页
func _skims(on: Dictionary) -> void:
	var skim: Control = main.focus.skim
	check(skim.get_parent() == main.ui and skim.get_index() < main.hud.get_index(), "铺在 HUD 底下，不盖按钮")
	var stride := float(main.world.map.stride)
	var put := func(x: float, floor_i: int, slot: int, skims: bool) -> void:
		var w: Dictionary = main.last_world.duplicate(true)
		w.merge({"tick": int(w.tick) + 2, "slot": slot, "skim": skims, "focus": {"qing": on, "mei": {}}, "actors": {"qing": {"x": x, "y": stride * floor_i + 700.0}}}, true)
		main._on_world_state(w)
	put.call(600.0, 1, 0, false)
	check(not skim.on and skim._wipe < 0.0 and main.world.lag == 0.0, "不剪的日子什么都不变")
	put.call(640.0, 1, 0, true)
	check(skim.on and skim._wipe < 0.0 and main.world.lag > 0.0, "走着过去的不扫")
	put.call(900.0, 2, 1, true)
	check(skim._wipe >= 0.0 and skim._when == "上午" and skim._place == str(main.world.scene_at(stride * 2.0 + 700.0).name), "切过去：扫一下，写上哪儿")
	skim._process(1.0)
	check(skim._wipe < 0.0, "扫完就没了")
	var turn := int(main.life.get("turn", 0))
	var e := {"kind": "day", "turn": turn, "age": 7, "label": "7 岁 · 立秋", "text": "这一天过去了。", "gains": {"qing": {"body": 0.4, "mind": 0.1}}, "events": {}, "choices": {}, "shadow": []}
	main._on_log_entries({"entries": [e]})
	check(not main.modal.visible and skim._pile.size() == 1 and skim._pile[0].gain == "体魄 +4", "收工页不弹，落一张相片")
	put.call(900.0, 2, 1, false)
	skim._process(skim.PILE_KEEP + 1.0)
	check(skim._pile.is_empty(), "慢下来了，这一摞收走")
	e.turn = turn + 1
	main._on_log_entries({"entries": [e]})
	check(main.modal.visible, "慢慢过的那天照旧翻收工页")
	main._close_modal()


func _cards(content: Dictionary) -> void:
	for f in content.focus.list:
		check(Card.MARK.has(f.id), "%s 章上有字" % f.id)
		for k in f.up + f.down:
			check(Card.MARK_NAME.has(k), "%s 的箭头 %s 有叫法" % [f.id, k])
	var view := {"id": "study", "can": ["body", "study"], "aim": {"study": {"gate": "中考", "line": "重点高中", "have": 62, "to": 84, "need": 80}, "body": {"gate": "中考", "line": "体育特长", "have": 90, "to": 95, "need": 80}}}
	check(Card.choices(content, view).map(func(f): return f.id) == ["study", "body"], "按内容的先后摆")
	check(Card.aim_text(Card.aim_of(view, "study")) == "中考 62 → 84，要 80" and Card.aim_of(view, "study").hit, "够得着")
	check(Card.aim_text(Card.aim_of(view, "body")) == "中考的线已经够了", "已经够了")
	check(Card.aim_text(Card.aim_of(view, "free")) == "", "说不出来的不说")
	var past := Card.recap(content, {"id": "body", "from": 6, "to": 9, "n": 9, "d": {"mind": 0.3, "body": 2.1, "charm": 0.0}, "close": 5, "top": "踢球", "tg": 900}, "阿蘅")
	check(past.size() == 2 and past[0].begins_with("6 岁到 9 岁") and past[1] == "心智 +3　体魄 +21　亲近 +5。做得最多的是踢球，有不少工夫和阿蘅在一块儿。", str(past))
	check(Card.recap(content, {"id": "body", "n": 0}, "阿蘅").is_empty(), "一天没过，没什么好说")
	check(Card.turn_secs(true, 999) == Card.DAY_SECS and Card.turn_secs(false, 9999) == Card.RESULT_MAX and Card.turn_secs(false, 0) == Card.RESULT_SECS, "字多多等")
