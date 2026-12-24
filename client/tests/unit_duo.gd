extends SceneTree
## 双人戏界面的单测（不需要服务器）：godot --headless --path client -s res://tests/unit_duo.gd
## 用真的主场景 + 一个只记账的假联机层：传纸条从开场的字走到结算卡，两个座位各走一遍。

const Op := preload("res://scripts/net/protocol.gd")
const DuoUI := preload("res://scripts/duet/duo_ui.gd")
const Note := preload("res://scripts/duet/duo_note.gd")
const Sheet := preload("res://scripts/duet/note_sheet.gd")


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


func last() -> Dictionary:
	return net.sent[-1][1] if not net.sent.is_empty() else {}


func press(at: Vector2, down := true) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = at
	main.duo.stage._gui_input(e)


func drag(at: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	e.position = at
	main.duo.stage._gui_input(e)


func full(role_draws: String, phase: String, more := {}) -> Dictionary:
	var f := {"scene": "note", "lead": "qing", "ready": {"qing": true, "mei": true}, "auto": {"qing": false, "mei": false},
		"turn": 0, "phase": phase, "by": role_draws, "picks": [], "word": "", "tiles": [], "wrong": [], "ink": [], "look": 0, "caught": 0, "how": ""}
	f.merge(more, true)
	return {"full": f}


func texts() -> String:
	var out := []
	for l in main.modal_body.find_children("*", "Label", true, false):
		out.append(l.text)
	return "\n".join(out)


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._start_preview()
	net = FakeNet.new()
	main.net = net
	main.names = {"qing": "小满", "mei": "阿宁"}
	main.life = {"phase": "life", "turn": 20, "log": [], "memories": []}
	main.my_role = "qing"
	main.duo.haptics = false
	await process_frame

	# ---- 点的存法和服务器一样：一个点四个字，两位三十六进制 ----
	check(Sheet.encode(Vector2(1000, 640)) == "rshs", "编码：1000,640 → rshs，实际 %s" % Sheet.encode(Vector2(1000, 640)))
	check(Array(Sheet.decode("rshs0005")) == [Vector2(1000, 640), Vector2(0, 5)], "解码")

	var ev: Dictionary = main.events_by_id.get("u_note", {})
	check(ev.get("duo") is Dictionary and main.content.duo.note.outs.has("caught"), "内容里带着传纸条")
	var pe := {"eventId": "u_note", "kind": "mirror", "roles": ["qing", "mei"], "choices": {}, "shadow": [], "duo": {"scene": "note", "alone": true, "lead": "qing", "over": null}}
	check(DuoUI.handles(pe), "认得这一场")
	check(not DuoUI.handles({"duo": {"scene": "没见过的", "over": null}}), "不认识的一场不接：照旧摆选项")

	# ---- 开场：看完点一下才说「我看着呢」 ----
	main.cards.on_event_started({"event": pe})
	await process_frame
	var st: Note = main.duo.stage
	check(st != null and main.modal.visible and not main.modal_card.visible, "台子摆上了，卡片收着")
	check(net.sent.is_empty(), "开场的字还没看完，不发")
	press(Vector2(900, 500))
	press(Vector2(900, 500), false)
	check(net.sent == [[Op.DUO, {"hi": true}]], "看完了：hi，实际 %s" % str(net.sent))
	net.sent.clear()

	# ---- 我画：挑词 → 落笔 → 分批发 → 抬笔 ----
	main.duo.on_msg(full("qing", "pick", {"picks": ["冰棍", "阿宁", "大树"]}))
	await process_frame
	press(st._pick_rect(1).get_center())
	press(st._pick_rect(1).get_center(), false)
	check(last() == {"pick": 1}, "挑第二个，实际 %s" % str(last()))
	var tiles := ["冰棍", "阿宁", "大树", "小满", "鱼", "太阳", "西瓜", "火车"]
	main.duo.on_msg(full("qing", "draw", {"word": "阿宁", "tiles": tiles}))
	st._in = 1.0
	net.sent.clear()
	var page: Rect2 = st._page()
	press(page.position + Vector2(100, 100))
	for i in 20:
		drag(page.position + Vector2(100 + i * 20, 100 + i * 5))
	press(page.position + Vector2(500, 200), false)
	check(st._ink.size() == 1 and st._ink[0].pts.size() >= 20, "自己的笔当场就画上")
	var inks := net.sent.filter(func(x): return x[1].has("ink"))
	check(not inks.is_empty() and inks[0][1].n == 1, "头一批带着新起一笔")
	check(inks.all(func(x): return x[1].ink.length() % 4 == 0 and x[1].ink.length() <= 240), "一批不超过 60 个点")
	check(last() == {"up": 1}, "抬笔说一声")
	net.sent.clear()
	press(st._tile_rect(0).get_center())
	press(st._tile_rect(0).get_center(), false)
	check(net.sent.is_empty(), "画的人点纸片不算猜")
	# 对方往上添了两笔、猜错一张
	main.duo.on_msg({"ink": Sheet.encode(Vector2(900, 100)) + Sheet.encode(Vector2(920, 120)), "r": "mei", "n": 1})
	for i in 8:
		st._scene_tick(0.05)
	check(st._ink.size() == 2 and st._ink[1].r == "mei" and st._ink[1].pts.size() == 2, "对方的笔画上来了")
	main.duo.on_msg({"wrong": 2})
	check(st.wrong == [2], "猜错的划掉")
	# 老师看见了：手里那一笔断掉
	press(page.position + Vector2(100, 300))
	main.duo.on_msg({"caught": "qing", "look": 0})
	net.sent.clear()
	drag(page.position + Vector2(300, 300))
	check(net.sent.is_empty() and st._ink.size() == 3, "叫老师看见了，手里那一笔断掉")
	press(page.position + Vector2(300, 300), false)

	# ---- 换手：TA 画，我猜 ----
	main.duo.on_msg(full("mei", "pick", {"turn": 1}))
	main.duo.on_msg(full("mei", "draw", {"turn": 1, "tiles": tiles, "wrong": [3]}))
	net.sent.clear()
	press(st._tile_rect(3).get_center())
	press(st._tile_rect(3).get_center(), false)
	check(net.sent.is_empty(), "划掉的不能再点")
	press(st._tile_rect(5).get_center())
	press(st._tile_rect(5).get_center(), false)
	check(last() == {"guess": 5}, "猜第六张，实际 %s" % str(last()))
	# 重连：台子还在，要一整份回来
	net.sent.clear()
	main._resume_event(pe)
	check(last() == {"hi": true} and main.duo.stage == st, "重连回来台子还在，问一整份")

	# ---- 演完：结算卡上两张纸条 ----
	main.duo.instant = true
	main.duo.on_msg({"over": "wrong"})
	var e := {"turn": 20, "age": 8, "label": "8 岁 · 秋", "kind": "mirror", "minute": 600, "events": {"qing": "u_note", "mei": "u_note"},
		"choices": {"qing": "on", "mei": "on"}, "shadow": ["mei"], "resonance": true, "text": "明明画的是阿宁，先猜成了大树。",
		"duo": {"scene": "note", "out": "wrong", "lead": "qing", "auto": [], "keep": {"caught": 0, "who": null, "sheets": [
			{"by": "qing", "word": "阿宁", "ink": ["q" + Sheet.encode(Vector2(10, 10)) + Sheet.encode(Vector2(90, 90))], "wrong": ["大树"], "how": "got"},
			{"by": "mei", "word": "鱼", "ink": [], "wrong": [], "how": "told"}]}}}
	main._on_log_entries({"entries": [e]})
	await process_frame
	await process_frame
	check(not main.duo.is_open() and main.modal_card.visible, "台子收了，卡片回来了")
	check(texts().contains("先猜成了大树"), "卡上有怎么成的那句")
	var sheets: Array = main.modal_body.find_children("*", "Control", true, false).filter(func(c): return c is Sheet)
	check(sheets.size() == 2 and sheets[0].said == "小满画的阿宁" and sheets[1].said.contains("影子"), "两张纸条都在，影子画的写明白")
	main._close_modal()

	# ---- 事情半道没了（影子替我演完、别人的事顶上来）：台子不留着 ----
	main.cards.on_event_started({"event": pe})
	await process_frame
	check(main.duo.is_open(), "再摆一回")
	main.duo.on_world({"event": null})
	await process_frame
	check(not main.duo.is_open() and not main.modal.visible, "事情没了，台子和弹窗都收")

	print("unit_duo ", "ok" if fails == 0 else "%d 处不对" % fails)
	quit(1 if fails else 0)
