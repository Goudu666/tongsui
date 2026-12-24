extends SceneTree
## 「一二三」界面的单测（不需要服务器）：godot --headless --path client -s res://tests/unit_tandem.gd
## 用真的主场景 + 一个只记账的假联机层，把 一人一头 / 数到三 / 差了半拍 / 结算卡 / 等的小签 各走一遍。
## 规则在服务端（server/test/tandem.test.mjs），这里只查界面发了什么、画了什么。

const Op := preload("res://scripts/net/protocol.gd")
const Resonance := preload("res://scripts/ui/resonance.gd")
const TandemUI := preload("res://scripts/duet/tandem_ui.gd")
const Stage := preload("res://scripts/duet/tandem_stage.gd")
const Things := preload("res://scripts/duet/tandem_things.gd")


class FakeNet extends "res://scripts/net/lifeline_client.gd":
	var sent := []
	func _send(op: int, body: Dictionary) -> void:
		sent.append([op, body])


var fails := 0
var main: Node
var net: FakeNet


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	_run()


func buttons() -> Array:
	return main.modal_body.find_children("*", "Button", true, false)


func texts() -> String:
	var out := []
	for l in main.modal_body.find_children("*", "Label", true, false):
		out.append(l.text)
	return "\n".join(out)


func stage() -> Stage:
	var found: Array = main.modal_body.find_children("*", "Control", true, false).filter(func(c): return c is Stage)
	return found[0] if found.size() == 1 else null


func seal() -> Variant:
	var found: Array = main.modal_body.find_children("*", "Control", true, false).filter(func(c): return c is Resonance)
	return found[0] if found.size() == 1 else null


func view(phase: String, ends := {}, taps := {}, round_no := 1, auto := {}) -> Dictionary:
	return {"phase": phase, "ends": {"qing": ends.get("qing"), "mei": ends.get("mei")}, "round": round_no, "tries": 3,
		"taps": {"qing": int(taps.get("qing", 0)), "mei": int(taps.get("mei", 0))}, "gaps": [],
		"auto": {"qing": auto.get("qing", false), "mei": auto.get("mei", false)}}


func pe(id: String, t: Dictionary) -> Dictionary:
	return {"eventId": id, "kind": "mirror", "roles": ["qing", "mei"], "choices": {}, "shadow": [], "tandem": t}


func entry(id: String, out: String, more := {}) -> Dictionary:
	var ok := out != "apart"
	var e := {"turn": 12, "age": 8, "label": "8 岁 · 秋", "kind": "mirror", "minute": 600,
		"events": {"qing": id, "mei": id}, "choices": {"qing": "on" if ok else "off", "mei": "on" if ok else "off"},
		"shadow": [], "resonance": ok, "text": "筐离了地。",
		"tandem": {"out": out, "ends": {"qing": 0, "mei": 1}, "round": 1, "gap": 40, "gaps": [40], "auto": {"qing": false, "mei": false}, "lines": []}}
	e.merge(more, true)
	return e


func click(s: Stage, at: Vector2) -> void:
	var ev := InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = at
	s._gui_input(ev)


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._start_preview()  # 进世界（离线，不连服务器）
	net = FakeNet.new()
	main.net = net
	main.life = {"phase": "life", "turn": 12, "log": [], "memories": []}
	main.my_role = "qing"
	main.names = {"qing": "小满", "mei": "阿蘅"}
	await process_frame
	var ui: TandemUI = main.tandem
	ui.haptics = false

	# ---- 内容：十八件事，每件都带东西、两头、喊的那个字；规则的数在 duet.tandem ----
	var things: Array = main.content.events.filter(func(e): return e.get("tandem") is Dictionary)
	check(things.size() >= 18, "内容里有十八件要动手的事：%d" % things.size())
	for e in things:
		check(e.kind == "mirror" and e.tandem.ends.size() == 2 and str(e.tandem.call) != "" and str(e.tandem.thing) != "", "%s 的 tandem 齐全" % e.id)
		check(Things.has(str(e.tandem.thing)) or str(e.tandem.thing) in ["basket", "sheet", "desk", "bike", "box", "pot"], "%s 的东西有人画：%s" % [e.id, e.tandem.thing])
	check(main.content.duet.tandem.tries >= 1 and main.content.duet.wait.secs.size() == 3, "规则的数在内容里")
	check(Op.VERSION >= Op.TANDEM_SINCE and Op.TANDEM == 32, "协议号")

	# ---- 不带 tandem 的服务器（旧的）：照普通默契事摆选项 ----
	var ev: Dictionary = main.events_by_id["t_cabbage"]
	check(not TandemUI.handles({"eventId": "t_cabbage"}, ev), "旧服务器的事件不带 tandem，不摆台子")
	main.cards.on_event_started({"event": {"eventId": "t_cabbage", "kind": "mirror", "roles": ["qing", "mei"], "choices": {}, "shadow": []}})
	check(stage() == null and buttons().size() == 2, "旧服务器：两个选项照常点")
	main._close_modal()

	# ---- 一人一头 ----
	main.cards.on_event_started({"event": pe("t_cabbage", view("grip"))})
	var s := stage()
	check(s != null and ui.is_open() and buttons().is_empty(), "摆的是台子，没有选项按钮")
	check(texts().contains(ev.title) and texts().contains("点一头"), "卡上有标题和怎么攥：\n" + texts())
	await process_frame
	await process_frame
	check(s.size.x > 600.0, "台子撑开了：%s" % s.size)
	# 对门先攥了后头
	ui.on_beat({"role": "mei", "grip": 1})
	check(s.ends.mei == 1 and not s.end_free(1), "对门攥了后头")
	# 我也去点后头：不发，手弹回来
	click(s, Vector2(s.size.x * 0.8, 200))
	check(net.sent.is_empty() and s.my_end() == -1, "被攥着的那头点不上：%s" % [net.sent])
	# 点前头：先画上，发 grip 0
	click(s, Vector2(s.size.x * 0.2, 200))
	check(net.sent == [[Op.TANDEM, {"grip": 0}]] and s.my_end() == 0, "攥前头：%s" % [net.sent])
	check(texts().contains("攥住了"), "攥住以后的提示")
	net.sent.clear()
	# 再点一下是松手
	click(s, Vector2(s.size.x * 0.2, 200))
	check(net.sent == [[Op.TANDEM, {"grip": null}]] and s.my_end() == -1, "再点一下松手：%s" % [net.sent])
	net.sent.clear()
	click(s, Vector2(s.size.x * 0.2, 200))
	net.sent.clear()
	# 两个人抢同一头，服务器判对门先：我的手被弹开
	ui.on_beat({"bump": "qing", "grip": 0})
	check(s.my_end() == -1, "服务器说这头被抢了，手弹回来")
	click(s, Vector2(s.size.x * 0.2, 200))
	net.sent.clear()

	# ---- 数到三 ----
	ui.on_beat({"round": 1})
	ui.on_world({"event": pe("t_cabbage", view("count", {"qing": 0, "mei": 1}))})
	check(s.phase == "count" and texts().contains("自己数"), "两头都有人：开始数\n" + texts())
	check(texts().contains("震一下"), "对门在线：说 TA 的每一下会震")
	net.clock.observe(1200)  # 收过 WORLD 了：钟对上了，点的那一下带着服务器的钟点
	click(s, Vector2(40, 40))
	check(net.sent.size() == 1 and net.sent[0][0] == Op.TANDEM and net.sent[0][1].tap == true and net.sent[0][1].has("t"), "点一下发 tap，带着时间：%s" % [net.sent])
	check(s.taps.qing == 1, "自己那一下马上画上")
	# 连点（手抖）：太近的那一下不发
	click(s, Vector2(40, 40))
	check(net.sent.size() == 1, "0.25 秒里的第二下不发")
	# 对门的拍子到了
	ui.on_beat({"role": "mei", "tap": 1})
	ui.on_beat({"role": "mei", "tap": 2})
	check(s.taps.mei == 2, "对门数到二")
	# 自己那一下的回音不重复算
	ui.on_beat({"role": "qing", "tap": 1})
	check(s.taps.qing == 1, "自己的回音不重复画")
	# 服务器的快照比我慢：不往回退
	ui.on_world({"event": pe("t_cabbage", view("count", {"qing": 0, "mei": 1}, {"qing": 0, "mei": 2}))})
	check(s.taps.qing == 1, "快照里我的下数比本地少，不往回退")
	ui._last_tap = -9.0
	click(s, Vector2(40, 40))
	ui._last_tap = -9.0
	click(s, Vector2(40, 40))
	check(net.sent.size() == 3 and s.taps.qing == 3, "数到三")
	ui._last_tap = -9.0
	click(s, Vector2(40, 40))
	check(net.sent.size() == 3, "第四下不发")
	check(texts().contains("第三下"), "我数完了，等 TA 的第三下")
	net.sent.clear()

	# ---- 差了半拍：重新数 ----
	ui.on_beat({"role": "mei", "tap": 3})
	ui.on_beat({"miss": 420, "round": 2})
	check(s.round_no == 2 and s.taps.qing == 0 and s.taps.mei == 0, "没齐：下数清零，第二回")
	ui.on_world({"event": pe("t_cabbage", view("count", {"qing": 0, "mei": 1}, {}, 2))})
	check(s.round_no == 2 and s.phase == "count", "快照也是第二回")

	# ---- 结了：先在台子上演，再翻结算卡 ----
	ui.instant = true
	main._on_log_entries({"entries": [entry("t_cabbage", "again", {"tandem": {"out": "again", "ends": {"qing": 0, "mei": 1}, "round": 2, "gap": 60, "gaps": [420, 60],
		"auto": {"qing": false, "mei": false}, "lines": ["头一回差了半拍，第二回齐了。"]}})]})
	check(stage() == null and main.modal.visible, "翻成结算卡")
	check(texts().contains("齐了") and texts().contains("筐离了地") and texts().contains("0.06 秒"), "齐了的卡：\n" + texts())
	check(texts().contains("前头") and texts().contains("后头") and texts().contains("小满") and texts().contains("阿蘅"), "谁攥的哪头")
	check(seal() != null and seal().outcome == "res", "印：叠在一起")
	main._close_modal()
	main._on_log_entries({"entries": [entry("t_cabbage", "tight", {"tandem": {"out": "tight", "ends": {"qing": 0, "mei": 1}, "round": 1, "gap": 30, "gaps": [30],
		"auto": {"qing": false, "mei": false}, "lines": ["第三下，两个人差了 0.03 秒。"]}, "waited": {"role": "mei", "sec": 74, "line": "阿蘅先到的，等了你一分多钟。"}})]})
	check(texts().contains("分毫不差") and texts().contains("0.03 秒") and texts().contains("阿蘅先到的"), "分毫不差的卡，带着谁先到的：\n" + texts())
	main._close_modal()
	main._on_log_entries({"entries": [entry("t_cabbage", "apart", {"shadow": ["mei"], "text": "筐歪在地上。", "tandem": {"out": "apart", "ends": {"qing": 0, "mei": 1}, "round": 3, "gap": 380, "gaps": [420, -1, 380],
		"auto": {"qing": false, "mei": true}, "lines": []}})]})
	check(texts().contains("没齐") and texts().contains("没数完") and texts().contains("0.42 秒") and texts().contains("（影子）"), "没齐的卡：\n" + texts())
	check(seal() != null and seal().outcome == "miss", "印：错开")
	main._close_modal()
	ui.instant = false
	check(TandemUI.gap_text(70) == "0.07 秒", "差多少写成秒")

	# ---- 对门不在：影子跟拍 ----
	main.cards.on_event_started({"event": pe("t_desk", view("count", {"qing": 0, "mei": 1}, {}, 1, {"mei": true}))})
	check(stage() != null and texts().contains("影子跟着你的拍子"), "影子跟拍的提示：\n" + texts())
	# 键盘：空格也是一下
	var key := InputEventKey.new()
	key.keycode = KEY_SPACE
	key.pressed = true
	net.sent.clear()
	ui._last_tap = -9.0
	stage()._input(key)
	check(net.sent.size() == 1 and net.sent[0][1].tap == true, "空格也能数")
	main._close_modal()

	# ---- 普通默契事的结算卡也写谁先到的 ----
	main._on_log_entries({"entries": [{"turn": 12, "age": 8, "label": "8 岁 · 春", "kind": "mirror", "minute": 600,
		"events": {"qing": "d_kite_tree", "mei": "d_kite_tree"}, "choices": {"qing": "wait", "mei": "wait"}, "shadow": [], "resonance": true, "text": "……",
		"waited": {"role": "qing", "sec": 20, "line": "你先到的，等了一会儿。"}}]})
	check(texts().contains("你先到的"), "普通默契事的卡上也有等的那一句：\n" + texts())
	main._close_modal()

	# ---- 等的小签 ----
	check(ui.early_text({"role": "mei", "sec": 74, "at": "胡同口"}) == "阿蘅在胡同口等你 · 1:14", "TA 在等我：" + ui.early_text({"role": "mei", "sec": 74, "at": "胡同口"}))
	check(ui.early_text({"role": "qing", "sec": 5, "at": "楼顶"}) == "你在楼顶等阿蘅 · 0:05", "我在等 TA")
	ui.on_world({"early": {"role": "mei", "sec": 3, "at": "胡同口"}})
	check(ui._chip != null and ui._chip.visible and ui._chip.text.contains("等你"), "顶上挂出小签")
	ui.on_world({})
	check(not ui._chip.visible, "人到齐了（或走了）小签收起来")

	if fails == 0:
		print("✓ 一二三界面：一人一头（抢头、松手、弹开）/ 数到三（先画后发、连点不发、不往回退）/ 差了半拍 / 三种结算卡 / 影子跟拍 / 等的小签 / 旧服务器")
	quit(1 if fails > 0 else 0)
