extends SceneTree
## 第二世才有的小岔在界面上（不需要服务器）：godot --headless --path client -s res://tests/unit_again.gd
## 上一世演过的双人戏：开场多一句、每场多的那一处画得出来点得着；上辈子的画和外号带得过来。规则在 server/src/again.ts。

const Op := preload("res://scripts/net/protocol.gd")
const BackPage := preload("res://scripts/duet/back_page.gd")

class FakeNet extends "res://scripts/net/lifeline_client.gd":
	var sent := []
	func _send(op: int, body: Dictionary) -> void:
		sent.append([op, body])


const EVENTS := {"note": "u_note", "hands": "u_hands", "bike": "s3_bridge", "torch": "u_torch", "rain": "u_rain", "ward": "s6_ward", "stairs": "s7_park", "alibi": "u_alibi_ball"}
const INK := ["q7s7s8t8t9u9u", "m1a2b3c4d5e6f"]

var fails := 0
var main: Node
var net: FakeNet


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	_run()


func last() -> Dictionary:
	return net.sent[-1][1] if not net.sent.is_empty() else {}


func press(at: Vector2, down := true) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	main.duo.stage._gui_input(e)


## 摆好一场，两个人都看完了开场的字
func begin(scene: String, again := true) -> Control:
	main.cards.on_event_started({"event": {"eventId": EVENTS[scene], "kind": "mirror", "roles": ["qing", "mei"], "choices": {}, "shadow": [], "duo": {"scene": scene, "alone": true, "lead": "qing", "over": null, "again": again}}})
	var st: Control = main.duo.stage
	st.set_process(false)
	st.skip_intro()
	net.sent.clear()
	return st


func feed(scene: String, more: Dictionary) -> void:
	var f := {"scene": scene, "lead": "qing", "again": true, "ready": {"qing": true, "mei": true}, "auto": {"qing": false, "mei": false}}
	f.merge(more, true)
	main.duo.on_msg({"full": f})


func paint() -> void:
	main.duo.stage.queue_redraw()
	await process_frame
	await process_frame


func _run() -> void:
	load("res://scripts/pursuit/free_first.gd").seen_all = true  # 不是来看怎么露面的：全摆着
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._start_preview()
	net = FakeNet.new()
	main.net = net
	main.names = {"qing": "小满", "mei": "阿宁"}
	main.real_names = main.names.duplicate()
	main.life = {"phase": "life", "turn": 20, "log": [], "memories": []}
	main.my_role = "qing"
	main.duo.haptics = false
	await process_frame

	# ---- 开场那张纸：上一世演过的多一句，头一世没有 ----
	for scene: String in EVENTS:
		var st := begin(scene, false)
		check(st.hint == "" and not st.again, "%s 头一世没有那一句" % scene)
		st = begin(scene)
		check(st.hint == str(main.content.duo[scene].again) and st.hint != "", "%s 第二世多一句" % scene)
		st.opened = false
		await paint()
		var seals: Variant = st.get_script().get_script_constant_map().get("SEALS")
		if seals is Dictionary and scene != "alibi":
			for how: String in main.content.duo[scene].outs:
				check(seals.has(how), "%s 收场「%s」有一枚印" % [scene, how])
	await _note()
	await _bike()
	await _hands()
	await _torch()
	await _rain()
	await _ward()
	await _stairs()
	await _alibi()
	main.duo.close()
	main._close_modal()
	_page()
	print("unit_again %s" % ("✓" if fails == 0 else "✗ %d" % fails))
	quit(1 if fails > 0 else 0)


func _note() -> void:
	var st := begin("note")
	feed("note", {"phase": "pick", "turn": 0, "by": "qing", "picks": ["冰棍", "阿宁", "大树"], "mark": 1, "old": []})
	st._in = 1.0
	check(st.mark == 1 and st._old.is_empty(), "哪一张是上辈子画的")
	await paint()
	feed("note", {"phase": "draw", "turn": 0, "by": "qing", "word": "阿宁", "tiles": [], "mark": -1, "old": INK})
	check(st.mark == -1 and st._old.size() == 2 and st._ink.is_empty(), "透出来的印子不算画上的")
	await paint()


func _bike() -> void:
	var st := begin("bike")
	feed("bike", {"phase": "down", "rider": "qing", "up": 20, "down": 26, "bump": 15, "s": [1100, 200, 0, 0]})
	check(st._bump_near() and st._bump_words().contains("喊"), "坎快到了")
	press(st._btn("right").get_center())
	press(st._btn("right").get_center(), false)
	check(last() == {"yell": true} and st._bump_words().contains("阿宁"), "我喊了，等 TA")
	main.duo.on_msg({"yell": true, "r": "mei"})
	check(st._bump_words().contains("一块儿"), "两个人都喊着")
	await paint()
	main.duo.on_msg({"bump": 1})
	check(st.bump == 0.0 and st._t - st._hop_t < 0.1 and not st._bump_near(), "离地了，坎过去了")
	await paint()
	feed("bike", {"phase": "down", "rider": "qing", "up": 20, "down": 26, "bump": 15, "s": [1100, 200, 0, 0]})
	main.duo.on_msg({"bump": 0})
	check(st._t - st._jolt_t < 0.1, "没喊齐，颠一下")
	await paint()


func _hands() -> void:
	var st := begin("hands")
	feed("hands", {"phase": "walk", "at": {"qing": 60, "mei": 60}, "down": {"qing": true, "mei": true}, "lit": true, "next": 1.5})
	await paint()
	main.duo.on_msg({"lit": 0, "blown": 1, "next": 8.0})
	check(not st.lit and st.touched and is_equal_approx(st.next_in, 8.0) and float(st.at.qing) > 0.5, "灯灭了，手都没缩回去")
	await paint()


func _torch() -> void:
	var st := begin("torch")
	feed("torch", {"phase": "find", "turn": 0, "holder": "qing", "beam": [150, -60], "on": true, "at": -1, "to": -1, "nos": {}, "said": [], "card": "", "cat": -1})
	check(st._cat_to == -1, "还没照见")
	main.duo.on_msg({"cat": 2, "to": 7})
	check(st._cat_to == 7 and str(st._say.qing[0]) == "是你呀", "认得他们，不叫唤")
	st._t += 1.5
	st._phase_t = 3.0
	await paint()
	feed("torch", {"phase": "find", "turn": 1, "holder": "mei", "beam": [150, -60], "on": false, "at": -1, "to": -1, "nos": {}, "said": [], "card": "0412", "cat": -1})
	check(st._cat_to == -1, "换过手，得再找一回")
	feed("torch", {"phase": "find", "turn": 1, "holder": "mei", "beam": [150, -60], "on": false, "at": -1, "to": -1, "nos": {}, "said": [], "card": "0412", "cat": 5})
	check(st._cat_to == 5, "断线回来，还蹲在那儿")
	press(st.desk_at(5))
	check(last() == {"go": 5}, "跟着猫走")


func _rain() -> void:
	var st := begin("rain")
	feed("rain", {"phase": "walk", "turn": 0, "holder": "qing", "leg": 14, "pace": 0.82, "lane": 1, "tilt": 0, "way": [], "run": {}, "s": [100, 0, 10], "leak": "mei"})
	st._phase_t = 2.0
	await paint()
	press(st._btn("push").get_center())
	press(st._btn("push").get_center(), false)
	check(last() == {"turn": 1}, "转一转：%s" % str(last()))
	press(st._btn("push").get_center())
	check(net.sent.size() == 1, "刚转过，歇一下")
	main.duo.on_msg({"leak": "qing", "r": "qing"})
	check(st.leak == "qing" and st._say.has("mei"), "漏到自己这边来了，TA 说一句")
	await paint()
	main.my_role = "mei"
	st = begin("rain")
	feed("rain", {"phase": "walk", "turn": 0, "holder": "qing", "leg": 14, "pace": 0.82, "lane": 1, "tilt": 0, "way": [], "run": {}, "s": [100, 0, 10], "leak": "mei"})
	press(st._btn("push").get_center())
	check(last() == {"nudge": 1}, "看路的那儿还是推伞")
	await paint()
	main.my_role = "qing"


func _ward() -> void:
	var st := begin("ward")
	feed("ward", {"phase": "night", "night": 42, "s": [2, 50, 30], "asleep": {}, "coat": {}, "cups": {}, "naps": {}, "owed": "qing"})
	check(st.owed == "qing", "上辈子是我守的")
	await paint()


func _stairs() -> void:
	var st := begin("stairs")
	var well := {"phase": "down", "arm": "mei", "n": {"qing": 12, "mei": 12}, "on": {}, "sit": false, "flight": 6, "all": 18, "rests": [], "swapped": false, "s": [80, 10]}
	feed("stairs", well)
	check(str(st.words()[0]).contains("往上划"), "第二个缓台：不疼也劝坐下，%s" % str(st.words()[0]))
	check(not st._can_swap(), "得先坐下")
	well.sit = true
	well.rests = [{"at": 12, "title": "", "age": 0}]
	feed("stairs", well)
	check(st._can_swap(), "坐下了，摆出来")
	await paint()
	press(st._swap_rect().get_center())
	check(last() == {"swap": 1}, "换我扶你")
	check(Rect2(Vector2.ZERO, st.size).encloses(st._swap_rect()), "摆在屏幕里头")
	well.merge({"arm": "qing", "sit": false, "swapped": true}, true)
	feed("stairs", well)
	check(st.mine() and str(st._say[0]) == "来，换我扶你" and str(st.words()[0]).contains("换你扶"), "这回我扶着：%s" % str(st.words()[0]))
	check(not st._can_swap(), "换过了")
	await paint()


func _alibi() -> void:
	var st := begin("alibi")
	var f := {"phase": "huddle", "event": "u_alibi_ball", "room": "parlor", "who": {"qing": "granny", "mei": "granny"}, "all": 3, "n": 0, "go": {}, "hear": "趴在门缝上：", "heard": "那会儿几点？"}
	feed("alibi", f)
	check(st.found == "", "旧纸条不在我这儿")
	f.found = "还有谁看见了？"
	feed("alibi", f)
	st._phase_t = 2.0
	check(st.found == "还有谁看见了？", "旧纸条上写着的")
	await paint()


## 上辈子的画摆头一个，一点就拿上；上辈子的外号一点就叫
func _page() -> void:
	var ui: Node = main.backs
	ui.view = {"ready": true, "free": false, "place": "back", "put": "背上", "reach": 300, "points": 480, "on": null, "draws": ["turtle", "pig", "face", "kick", "flower"], "past": {"ink": [INK[0]], "lost": true}}
	ui.open()
	check(ui.page != null and str(ui.page.draws[0].id) == BackPage.PAST and ui.page.draws.size() <= 6, "头一张是上辈子那张")
	ui.page._thumbs[0].pressed.emit()
	check(ui.page.ink == [INK[0]], "拿上的和上辈子一笔不差，服务器认得出来：%s" % str(ui.page.ink))
	ui._shut()
	ui.draft = []
	main.nicks.view = {"ask": "new", "answer": false, "mine": null, "theirs": null, "list": ["糖罐儿"], "max": 4, "past": "慢半拍"}
	main.nicks.ask("new")
	net.sent.clear()
	for b: Button in main.modal_body.find_children("*", "Button", true, false):
		if b.text.contains("慢半拍"):
			b.pressed.emit()
			break
	check(last() == {"n": "慢半拍"} and not main.modal.visible, "一点就叫：%s" % str(last()))
