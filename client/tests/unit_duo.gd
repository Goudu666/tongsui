extends SceneTree
## 双人戏界面的单测（不需要服务器）：godot --headless --path client -s res://tests/unit_duo.gd
## 用真的主场景 + 一个只记账的假联机层：传纸条从开场的字走到结算卡，两个座位各走一遍。

const Op := preload("res://scripts/net/protocol.gd")
const DuoUI := preload("res://scripts/duet/duo_ui.gd")
const Note := preload("res://scripts/duet/duo_note.gd")
const Hands := preload("res://scripts/duet/duo_hands.gd")
const Bike := preload("res://scripts/duet/duo_bike.gd")
const Torch := preload("res://scripts/duet/duo_torch.gd")
const Rain := preload("res://scripts/duet/duo_rain.gd")
const Ward := preload("res://scripts/duet/duo_ward.gd")
const Stairs := preload("res://scripts/duet/duo_stairs.gd")
const Alibi := preload("res://scripts/duet/duo_alibi.gd")
const AlibiRoom := preload("res://scripts/duet/alibi_room.gd")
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

	# ---- 前头几句没看完，那边已经替我演完了：不搭台子，直接摆选项 ----
	var was: Dictionary = main.last_world
	var line := {"eventId": "s3_bridge_apart", "kind": "mirror", "roles": ["qing", "mei"], "choices": {}, "shadow": [], "duo": {"scene": "bike", "alone": false, "lead": "mei", "over": null}}
	var late: Dictionary = line.duplicate(true)
	late.duo.over = "push"
	main.last_world = {"event": late}
	main.cards.on_event_started({"event": line})
	await process_frame
	check(main.duo.stage == null and main.modal.visible and main.modal_card.visible, "已经演完的一场：摆选项，不摆台子")
	main._close_modal()
	main.last_world = was
	await process_frame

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

	await _hands()
	await _bike()
	await _torch()
	await _rain()
	await _ward()
	await _stairs()
	await _alibi()

	print("unit_duo ", "ok" if fails == 0 else "%d 处不对" % fails)
	quit(1 if fails else 0)


## ---- 头一回牵手 ----
func _hands() -> void:
	var walk := func(more := {}) -> Dictionary:
		var f := {"scene": "hands", "lead": "qing", "ready": {"qing": true, "mei": true}, "auto": {"qing": false, "mei": false}, "phase": "walk",
			"at": {"qing": 0, "mei": 0}, "down": {"qing": false, "mei": false}, "lit": false, "next": 6.0, "touched": false, "held": 0, "door": false}
		f.merge(more, true)
		return {"full": f}
	var pe := {"eventId": "u_hands", "kind": "mirror", "roles": ["qing", "mei"], "choices": {}, "shadow": [], "duo": {"scene": "hands", "alone": true, "lead": "qing", "over": null}}
	main.cards.on_event_started({"event": pe})
	await process_frame
	var st = main.duo.stage
	check(st is Hands, "摆出来的是「头一回牵手」")
	st.set_process(false)
	st.skip_intro()
	main.duo.on_msg(walk.call())
	net.sent.clear()
	var mid: Vector2 = st.size / 2.0
	press(mid)
	drag(mid + Vector2(st.FULL * 0.5, 0))
	st._scene_tick(0.1)
	check(last() == {"p": 50}, "手伸到一半，实际 %s" % str(last()))
	drag(mid + Vector2(st.FULL * 9.0, 0))
	st._scene_tick(0.1)
	check(last() == {"p": 160}, "再远也只伸得到这儿")
	# 对方的手一格一格来，匀着走过去；松开以后自己收回去
	main.duo.on_msg({"r": "mei", "p": 60, "down": true})
	for i in 20:
		st._scene_tick(0.05)
	check(absf(st.at.mei - 0.6) < 0.02, "对方的手伸到了")
	main.duo.on_msg({"r": "mei", "down": false})
	for i in 40:
		st._scene_tick(0.05)
	check(st.at.mei < 0.05, "对方松开，手收回去了")
	# 灯一照：手缩回来，得重新按
	main.duo.on_msg({"lit": 1, "next": 2.6})
	main.duo.on_msg({"shy": "qing"})
	net.sent.clear()
	drag(mid + Vector2(st.FULL, 0))
	st._scene_tick(0.1)
	check(st.at.qing == 0.0 and net.sent.is_empty(), "缩回来以后手指头得重新按")
	press(mid, false)
	check(last() == {"down": false}, "松开说一声")
	# 牵上的那一下手指头没按着：说实话，再按回来
	net.sent.clear()
	main.duo.on_msg(walk.call({"phase": "hold", "at": {"qing": 100, "mei": 95}, "down": {"qing": true, "mei": true}}))
	check(last() == {"down": false}, "牵上了可是没按着，告诉服务器")
	press(mid)
	check(last() == {"down": true}, "按回来")
	st._t += 2.0
	drag(mid + Vector2(60, 0))
	check(last() == {"down": true, "squeeze": 1}, "手指头动一动是捏一下，实际 %s" % str(last()))
	net.sent.clear()
	drag(mid + Vector2(160, 0))
	check(net.sent.is_empty(), "捏不了那么快")
	main.duo.on_msg({"squeeze": "mei"})
	main.duo.on_msg({"door": 1})
	main.duo.on_msg({"over": "door"})
	var e := {"turn": 90, "age": 22, "label": "22 岁 · 秋", "kind": "mirror", "minute": 1320, "events": {"qing": "u_hands", "mei": "u_hands"},
		"choices": {"qing": "on", "mei": "on"}, "shadow": [], "resonance": true, "text": "一路牵到楼门口。",
		"duo": {"scene": "hands", "out": "door", "lead": "qing", "auto": [], "keep": {"secs": 17, "first": "qing", "squeeze": {"qing": 1, "mei": 1}, "shy": {"qing": 1, "mei": 0}, "past": false}}}
	# 台子上还停着那一下，下一件事就来了：等结算卡看完再弹。当场弹出来的话，紧跟着被结算卡盖掉，那件事没地方选，卡死
	var next: Dictionary = main.content.events.filter(func(x): return x.kind == "solo" and x.get("options", []).size() >= 2 and not x.has("tandem"))[0]
	main.duo.instant = false
	main._on_log_entries({"entries": [e]})
	main.cards.on_event_started({"event": {"eventId": next.id, "kind": "solo", "roles": ["qing"]}})
	main._on_world_state({"event": {"eventId": next.id, "kind": "solo", "roles": ["qing"], "chosen": {"qing": false, "mei": false}}, "actors": {}})
	await process_frame
	check(main.duo.is_open() and not main._held_event.is_empty(), "台子还没收，下一件事排着")
	await create_timer(1.4).timeout
	main.duo.instant = true
	check(not main.duo.is_open() and texts().contains("一路牵到楼门口"), "台子收了，结算卡在")
	main._close_modal()
	check(str(main.modal.get_meta("waiting_event", "")) == str(next.id), "看完了才是下一件：\n" + texts())
	# 兜底：不管怎么弄丢的，服务器还等着我、屏上没有卡，过五秒再摆出来
	main._close_modal()
	var live := {"event": {"eventId": next.id, "kind": "solo", "roles": ["qing"], "chosen": {"qing": false, "mei": false}}, "actors": {}}
	main._on_world_state(live)
	check(not main.modal.visible, "刚没的时候不急着摆")
	main.cards._lost_at -= main.cards.LOST_MS + 100
	main._on_world_state(live)
	check(str(main.modal.get_meta("waiting_event", "")) == str(next.id), "丢了的事又摆回来了")
	main._on_world_state({"event": null, "actors": {}})
	main._close_modal()


## ---- 骑车过桥（挂在主线上：演完接着摆原来那几个选项）----
func _bike() -> void:
	var ride := func(more := {}) -> Dictionary:
		var f := {"scene": "bike", "lead": "qing", "ready": {"qing": true, "mei": true}, "auto": {"qing": false, "mei": false}, "phase": "up", "rider": "qing",
			"s": [0, 0, 0, 0], "foot": -1, "off": false, "brake": false, "up": 20, "down": 26, "crash": false, "yell": {"qing": false, "mei": false}}
		f.merge(more, true)
		return {"full": f}
	var pe := {"eventId": "s3_bridge_villa", "kind": "mirror", "roles": ["qing", "mei"], "choices": {}, "shadow": [], "duo": {"scene": "bike", "alone": false, "lead": "qing", "over": null}}
	main.cards.on_event_started({"event": pe, "locks": {"qing": {"taxi": "这条路不是给你留的"}, "mei": {}}})
	await process_frame
	var st = main.duo.stage
	check(st is Bike and st.head == "骑车过桥", "摆出来的是「骑车过桥」，开场那张纸写自己的")
	st.set_process(false)
	st.skip_intro()
	main.duo.on_msg(ride.call())
	net.sent.clear()
	press(st._btn("left").get_center())
	press(st._btn("left").get_center(), false)
	check(net.sent.back()[1] == {"foot": 0} and st.foot == 0, "左脚踩一下")
	press(st._btn("right").get_center())
	press(st._btn("right").get_center(), false)
	check(last() == {"foot": 1}, "右脚踩一下")
	main.duo.on_msg({"s": [250, 120, 40, -30]})
	for i in 30:
		st._scene_tick(0.05)
	check(absf(st.v - 1.2) < 0.05 and absf(st.tilt - 0.4) < 0.05, "车多快、歪多少跟着服务器走")
	# 坐后座：拖着往一边歪；下来推；坐回去
	main.duo.on_msg(ride.call({"rider": "mei", "lead": "mei"}))
	net.sent.clear()
	var mid: Vector2 = st.size / 2.0
	press(mid)
	drag(mid - Vector2(st.LEAN_PX, 0))
	st._scene_tick(0.1)
	check(last() == {"lean": -100}, "往左歪到底，实际 %s" % str(last()))
	press(mid, false)
	st._scene_tick(0.1)
	check(last() == {"lean": 0}, "松手坐正")
	press(st._btn("left").get_center())
	press(st._btn("left").get_center(), false)
	check(last() == {"off": true}, "下来推")
	main.duo.on_msg({"r": "qing", "off": true})
	press(st._btn("right").get_center())
	press(st._btn("right").get_center(), false)
	check(last() == {"push": 1}, "推一把")
	# 换人、下坡：捏闸要按着，喊是一嗓子
	main.duo.on_msg(ride.call({"phase": "swap", "rider": "qing", "lead": "mei"}))
	net.sent.clear()
	press(st._btn("left").get_center())
	press(st._btn("left").get_center(), false)
	check(net.sent.is_empty(), "换人的时候没有钮")
	main.duo.on_msg(ride.call({"phase": "down", "rider": "qing", "lead": "mei"}))
	press(st._btn("left").get_center())
	check(last() == {"brake": true}, "捏闸")
	press(st._btn("left").get_center(), false)
	check(last() == {"brake": false}, "松闸")
	press(st._btn("right").get_center())
	press(st._btn("right").get_center(), false)
	check(last() == {"yell": true} and st.yell.qing, "喊")
	st._t += 2.0
	st._scene_tick(0.05)
	check(last() == {"yell": false} and not st.yell.qing, "一嗓子喊完")
	main.duo.on_msg({"crash": 1})
	net.sent.clear()
	press(st._btn("right").get_center())
	check(net.sent.is_empty(), "躺在桥上就不用按了")
	press(st._btn("right").get_center(), false)
	# 演完：翻回那几个选项
	main.duo.on_msg({"over": "crash"})
	await process_frame
	await process_frame
	check(not main.duo.is_open() and main.modal_card.visible, "台子收了，接着是原来那几个选项")
	var opts: Array = main.modal_card.find_children("*", "Button", true, false).map(func(b): return str(b.text))
	check(not opts.is_empty(), "选项摆出来了")
	check(not opts.any(func(x): return x.contains("小出租")), "不是给我家留的那条，演完戏也不许摆成能点的：%s" % [opts])
	main._close_modal()


## ---- 认座位 ----
func _torch() -> void:
	var room := func(more := {}) -> Dictionary:
		var f := {"scene": "torch", "lead": "qing", "ready": {"qing": true, "mei": true}, "auto": {"qing": false, "mei": false}, "turn": 0, "phase": "find", "holder": "qing",
			"beam": [150, -60], "on": false, "at": -1, "to": -1, "left": 0, "bump": false, "nos": {"5": "0312", "6": "0317"}, "said": [], "card": "", "cat": -1}
		f.merge(more, true)
		return {"full": f}
	var pe := {"eventId": "u_torch", "kind": "mirror", "roles": ["qing", "mei"], "choices": {}, "shadow": [], "duo": {"scene": "torch", "alone": true, "lead": "qing", "over": null}}
	main.cards.on_event_started({"event": pe})
	await process_frame
	var st = main.duo.stage
	check(st is Torch, "摆出来的是「认座位」")
	st.set_process(false)
	st.skip_intro()
	main.duo.on_msg(room.call())
	net.sent.clear()
	# 打手电：点一下是念，按着挪是照，晃脸那个钮不挪光
	press(st.desk_at(5))
	press(st.desk_at(5), false)
	check(last() == {"beam": [100, 100], "read": 5}, "点一下桌子念出来，实际 %s" % str(last()))
	check(st._lit(5) and not st._lit(7), "照着的是那一张")
	press(st.desk_at(5))
	st._t += 1.0
	drag(st.desk_at(6))
	st._scene_tick(0.1)
	check(last() == {"beam": [200, 100]}, "按着挪，光跟着走，实际 %s" % str(last()))
	press(st.desk_at(6), false)
	check(not last().has("read"), "扫过去的不算念")
	press(st._face_btn().get_center())
	press(st._face_btn().get_center(), false)
	check(last() == {"face": 1} and st.beam.distance_to(Vector2(2, 1)) < 0.05, "晃一下脸")
	main.duo.on_msg({"read": 5, "no": "0312"})
	check(st.said_nos == [5] and st.nos[5] == "0312", "念出来的记着")
	main.duo.on_msg({"cat": 3})
	main.duo.on_msg({"go": 5, "secs": 3.0, "bump": false})
	check(st.to == 5, "对方往哪儿走看得见")
	main.duo.on_msg({"at": 5, "no": "0312"})
	check(st.to == -1 and st.at == 5, "走到了")
	# 换过来：只看得见准考证和念过的号
	main.duo.on_msg(room.call({"turn": 1, "holder": "mei", "nos": {}, "card": "0317"}))
	net.sent.clear()
	main.duo.on_msg({"beam": [200, 100], "on": true})
	check(st._lit(6) and not st.nos.has(6), "照着了也只看得见有个号，看不清")
	press(st.desk_at(6))
	press(st.desk_at(6), false)
	check(net.sent.size() == 1 and last() == {"go": 6}, "点一张桌子就往那儿走")
	main.duo.on_msg({"go": 6, "secs": 3.0, "bump": false})
	press(st.desk_at(2))
	check(net.sent.size() == 1, "走着的时候不改主意")
	press(st.desk_at(2), false)
	main.duo.on_msg(room.call({"turn": 1, "holder": "mei", "phase": "sit", "at": 6, "card": "0317", "nos": {"6": "0317"}, "said": [6]}))
	main.duo.on_msg({"over": "read"})
	var e := {"turn": 60, "age": 17, "label": "17 岁 · 夏", "kind": "mirror", "minute": 1290, "events": {"qing": "u_torch", "mei": "u_torch"},
		"choices": {"qing": "on", "mei": "on"}, "shadow": [], "resonance": true, "text": "一个照着念号，一个数着往里走。",
		"duo": {"scene": "torch", "out": "read", "lead": "qing", "auto": [], "keep": {"bumps": 0, "dazzle": {"qing": 1, "mei": 0}, "cat": true, "no": {"qing": "0317", "mei": "0312"}}}}
	main._on_log_entries({"entries": [e]})
	await process_frame
	await process_frame
	check(not main.duo.is_open() and texts().contains("一个照着念号"), "台子收了，结算卡在")
	main._close_modal()


## ---- 共一把伞 ----
func _rain() -> void:
	var road := func(more := {}) -> Dictionary:
		var f := {"scene": "rain", "lead": "qing", "ready": {"qing": true, "mei": true}, "auto": {"qing": false, "mei": false}, "phase": "walk", "turn": 0, "holder": "qing", "s": [0, 0, 0],
			"lane": 1, "tilt": 0, "leg": 14, "pace": 0.82, "way": [{"x": 300, "at": [1]}, {"x": 700, "car": true}], "run": {"qing": false, "mei": false}, "ran": false, "wet": null}
		f.merge(more, true)
		return {"full": f}
	var pe := {"eventId": "u_rain", "kind": "mirror", "roles": ["qing", "mei"], "choices": {}, "shadow": [], "duo": {"scene": "rain", "alone": true, "lead": "qing", "over": null}}
	main.cards.on_event_started({"event": pe})
	await process_frame
	var st = main.duo.stage
	check(st is Rain, "摆出来的是「共一把伞」")
	st.set_process(false)
	st.skip_intro()
	main.duo.on_msg(road.call())
	net.sent.clear()
	# 举伞：往右（阿蘅、铺子那边）挪，伞就偏过去
	var mid := Vector2(st._pair_x(), st.size.y * 0.6)
	press(mid)
	drag(mid + Vector2(st.size.x * 0.11, 0))
	st._scene_tick(0.1)
	check(last() == {"tilt": 50}, "往右挪，伞偏给阿蘅，实际 %s" % str(last()))
	press(mid, false)
	net.sent.clear()
	press(st._run_btn().get_center())
	press(st._run_btn().get_center(), false)
	st._scene_tick(0.1)
	check(not str(net.sent).contains("run"), "头几步还没有「不打了」")
	main.duo.on_msg({"s": [450, 50, 12]})
	check(is_equal_approx(st.wet, 0.12) and is_equal_approx(st.pos, 4.5), "走到哪儿、自己湿了多少听服务器的")
	press(st._run_btn().get_center())
	press(st._run_btn().get_center(), false)
	check(last() == {"run": true}, "不打了")
	main.duo.on_msg({"r": "qing", "run": true})
	press(st._run_btn().get_center())
	press(st._run_btn().get_center(), false)
	check(last() == {"run": false}, "点了还能反悔")
	main.duo.on_msg({"r": "mei", "nudge": 1})
	main.duo.on_msg({"gust": -1})
	main.duo.on_msg({"puddle": 0})
	main.duo.on_msg({"car": 1, "hit": true})
	st.queue_redraw()
	await process_frame
	# 换手：看路，左右各让一步，推一把
	main.duo.on_msg(road.call({"turn": 1, "holder": "mei", "s": [1450, 0, 20]}))
	net.sent.clear()
	press(st._btn("left").get_center())
	press(st._btn("left").get_center(), false)
	check(last() == {"step": 1}, "左边是马路那边")
	press(st._btn("right").get_center())
	press(st._btn("right").get_center(), false)
	check(last() == {"step": -1}, "右边是铺子那边")
	st._t += 5.0
	press(st._btn("push").get_center())
	press(st._btn("push").get_center(), false)
	check(last() == {"nudge": 1}, "把伞推回去")
	for a: Array in [["left", "right"], ["left", "push"], ["right", "push"]]:
		check(not st._btn(a[0]).intersects(st._btn(a[1])), "三个钮不叠着")
	main.duo.on_msg(road.call({"turn": 1, "holder": "mei", "phase": "door", "wet": {"qing": 80, "mei": 10}, "s": [2800, 0, 80]}))
	check(st.both_wet.mei == 10, "到了檐下才知道对方湿成什么样")
	st._phase_t = 2.0
	st.queue_redraw()
	await process_frame
	main.duo.on_msg({"over": "tilt"})
	var e := {"turn": 90, "age": 33, "label": "33 岁 · 秋", "kind": "mirror", "minute": 1110, "events": {"qing": "u_rain", "mei": "u_rain"},
		"choices": {"qing": "on", "mei": "on"}, "shadow": [], "resonance": true, "text": "到了檐下一看，阿蘅身上是干的。",
		"duo": {"scene": "rain", "out": "tilt", "lead": "qing", "auto": [], "keep": {"wet": {"qing": 80, "mei": 10}, "splash": 1, "nudges": 1, "ran": false}}}
	main._on_log_entries({"entries": [e]})
	await process_frame
	await process_frame
	check(not main.duo.is_open() and texts().contains("身上是干的"), "台子收了，结算卡在")
	main._close_modal()


## ---- 后半夜 ----
func _ward() -> void:
	var hall := func(more := {}) -> Dictionary:
		var f := {"scene": "ward", "lead": "qing", "ready": {"qing": true, "mei": true}, "auto": {"qing": false, "mei": false}, "phase": "night", "s": [0, 30, 30], "night": 42,
			"asleep": {"qing": false, "mei": false}, "coat": {"qing": false, "mei": false}, "came": false, "heard": false, "cups": {"qing": 0, "mei": 0}, "blanket": false, "naps": null}
		f.merge(more, true)
		return {"full": f}
	var pe := {"eventId": "s6_ward", "kind": "mirror", "roles": ["qing", "mei"], "choices": {}, "shadow": [], "duo": {"scene": "ward", "alone": false, "lead": "qing", "over": null}}
	main.cards.on_event_started({"event": pe})
	await process_frame
	var st = main.duo.stage
	check(st is Ward and st.head == "后半夜", "「病房」前头先摆出来的是「后半夜」")
	st.set_process(false)
	st.skip_intro()
	main.duo.on_msg(hall.call())
	net.sent.clear()
	var mid: Vector2 = st.size / 2.0
	press(mid)
	check(last() == {"on": true} and st._on, "按着就是醒着")
	drag(mid - Vector2(300, 0))
	check(net.sent.size() == 1, "往外划不算递")
	drag(mid - Vector2(300, 0) + Vector2(st.SWIPE + 10.0, 0))
	check(last() == {"give": 1}, "往阿蘅那边划一下，递过去")
	drag(mid + Vector2(300, 0))
	check(net.sent.size() == 2, "划一下只递一回")
	main.duo.on_msg({"r": "qing", "cup": 1})
	press(mid, false)
	check(last() == {"on": false}, "松了手")
	st._t += 10.0
	main.duo.on_msg({"r": "qing", "asleep": true})
	for i in 30:
		st._scene_tick(0.1)
	check(st._lid > 0.95, "睡着了，眼前是黑的")
	main.duo.on_msg({"r": "mei", "coat": "qing"})
	main.duo.on_msg({"hush": 1})
	check(st._sense.size() == 2 and not st.heard, "睡着的只觉得有人说话，听不清")
	st.queue_redraw()
	await process_frame
	st._t += 5.0
	press(mid)
	check(last() == {"on": true}, "按住就醒")
	main.duo.on_msg({"r": "qing", "asleep": false})
	main.duo.on_msg({"r": "mei", "asleep": true})
	net.sent.clear()
	drag(mid + Vector2(st.SWIPE + 10.0, 0))
	check(last() == {"give": 1}, "TA 睡着了，划一下是盖衣服")
	main.duo.on_msg({"r": "qing", "coat": "mei"})
	check(st.coat.mei and not st._can_give(), "盖上了就不用再盖")
	main.duo.on_msg({"nurse": 1})
	st.queue_redraw()
	await process_frame
	var keep := {"night": 42, "naps": {"qing": [[60, 180]], "mei": [[200, 420]]}, "coat": {"qing": true, "mei": true}, "cups": {"qing": 1, "mei": 0}, "nurse": 250, "heard": ["qing"], "blanket": false}
	main.duo.on_msg(hall.call({"phase": "dawn", "came": true, "naps": keep.naps, "coat": keep.coat, "s": [100, 40, 0]}))
	st._phase_t = 4.0
	st.queue_redraw()
	await process_frame
	main.duo.instant = true
	main.duo.on_msg({"over": "turns", "keep": keep})
	await process_frame
	await process_frame
	check(not main.duo.is_open() and not main.modal_card.find_children("*", "Button", true, false).is_empty(), "天亮了，接着是原来那几个选项")
	var opts: Array = main.events_by_id["s6_ward"].options
	var e := {"turn": 90, "age": 51, "label": "51 岁 · 冬", "kind": "mirror", "minute": 1300, "events": {"qing": "s6_ward", "mei": "s6_ward"},
		"choices": {"qing": opts[0].id, "mei": opts[1].id}, "shadow": [], "resonance": true, "text": "天亮的时候，两个小板凳已经挨到了一处。",
		"duo": {"scene": "ward", "out": "turns", "lead": "qing", "auto": [], "line": "一个睡，一个守着，轮着来的。", "keep": keep}}
	main._on_log_entries({"entries": [e]})
	await process_frame
	await process_frame
	check(texts().contains("轮着来的"), "结算卡上多一句怎么守过来的")
	check(over_by() <= 0.0, "「嗯」一屏里看得见，不用往下划：多出 %.0f" % over_by())
	main._close_modal()


## 结算卡比能摆下的高出多少
func over_by() -> float:
	return (main.modal_scroll.get_child(0) as Control).get_combined_minimum_size().y - main.modal_scroll.size.y


## ---- 下楼 ----
func _stairs() -> void:
	var well := func(more := {}) -> Dictionary:
		var f := {"scene": "stairs", "lead": "mei", "ready": {"qing": true, "mei": true}, "auto": {"qing": false, "mei": false}, "phase": "down", "arm": "mei",
			"n": {"qing": 0, "mei": 0}, "on": {"qing": false, "mei": false}, "sit": false, "flight": 6, "all": 18, "rests": [], "s": [100, 12]}
		f.merge(more, true)
		return {"full": f}
	var pe := {"eventId": "s7_park", "kind": "mirror", "roles": ["qing", "mei"], "choices": {}, "shadow": [], "duo": {"scene": "stairs", "alone": false, "lead": "mei", "over": null}}
	main.cards.on_event_started({"event": pe})
	await process_frame
	var st = main.duo.stage
	check(st is Stairs and st.head == "下楼", "摆出来的是「下楼」")
	st.set_process(false)
	st.skip_intro()
	# 我靠着：按住搭上，往下划跟一级，一直往下拖只算一回，手指头抬一抬再划算下一回
	main.duo.on_msg(well.call({"n": {"qing": 0, "mei": 1}, "on": {"qing": false, "mei": true}}))
	net.sent.clear()
	var mid: Vector2 = st.size / 2.0
	check(not st.mine() and str(st.words()[0]).begins_with("按住，搭着"), str(st.words()[0]))
	press(mid)
	check(last() == {"on": true}, "按住就搭上")
	drag(mid + Vector2(0, st.SWIPE + 5.0))
	check(last() == {"step": 1}, "往下划，下一级")
	drag(mid + Vector2(0, st.SWIPE * 3.0))
	check(net.sent.size() == 2, "一直往下拖，只算一级")
	drag(mid + Vector2(0, st.SWIPE * 2.0))
	drag(mid + Vector2(0, st.SWIPE * 3.2))
	check(net.sent.size() == 3 and last() == {"step": 1}, "抬一抬再划，又一级")
	st._t += 1.0
	press(mid, false)
	check(last() == {"on": false}, "按久了松手，不算拍手")
	# 灯灭了，点一下
	main.duo.on_msg({"s": [0, 30]})
	check(str(st.words()[0]).contains("拍拍手"), "灯灭了，教他拍手")
	press(mid)
	press(mid, false)
	check(last() == {"tap": 1}, "点一下是拍手")
	main.duo.on_msg({"clap": 1})
	check(st.light == 1.0, "灯亮了")
	# 不在缓台上，往上划没用；到了缓台，疼了，往上划坐下
	net.sent.clear()
	press(mid)
	drag(mid - Vector2(0, st.SWIPE + 5.0))
	check(net.sent.size() == 1, "半道上坐不下")
	press(mid, false)
	main.duo.on_msg(well.call({"n": {"qing": 6, "mei": 6}, "s": [90, 70], "on": {"qing": false, "mei": true}}))
	check(str(st.words()[0]).contains("坐下歇会儿"), str(st.words()[0]))
	press(mid)
	drag(mid - Vector2(0, st.SWIPE + 5.0))
	check(last() == {"rest": 1}, "缓台上往上划，坐下")
	press(mid, false)
	main.duo.on_msg({"rest": {"at": 6, "title": "湿了的半边", "age": 42}, "by": "qing"})
	st._t += 2.0
	check(st.sit and st.rests.size() == 1 and not st._can_rest(), "坐下了，说起从前")
	st.queue_redraw()
	await process_frame
	main.duo.on_msg({"rub": 1})
	main.duo.on_msg({"up": 1})
	check(not st.sit, "起身")
	main.duo.on_msg({"r": "mei", "n": 8, "jerk": true})
	check(st._say[2] == "qing", "拽了一下，喊的是我")
	# 换过来，我扶着：点一下不算拍手，歇着的时候是捶腿；TA 疼不疼看不见准数
	main.duo.on_msg(well.call({"arm": "qing", "n": {"qing": 6, "mei": 6}, "sit": true, "rests": [{"at": 6, "title": "", "age": 0}]}))
	net.sent.clear()
	press(mid)
	press(mid, false)
	check(st.mine() and last() == {"tap": 1}, "歇着的时候，点一下是捶腿")
	main.duo.on_msg({"up": 1})
	press(mid)
	press(mid, false)
	check(last() == {"on": false}, "走着的时候，点一下什么也不是")
	st.queue_redraw()
	await process_frame
	var keep := {"arm": "mei", "all": 18, "flight": 6, "rests": [{"at": 6, "title": "湿了的半边", "age": 42}, {"at": 12, "title": "", "age": 0}], "jerks": 1, "walls": 0, "claps": 3, "rubs": 5}
	main.duo.on_msg(well.call({"phase": "out", "n": {"qing": 18, "mei": 18}, "rests": keep.rests}))
	st._phase_t = 2.0
	st.queue_redraw()
	await process_frame
	main.duo.instant = true
	main.duo.on_msg({"over": "rest", "keep": keep})
	await process_frame
	await process_frame
	check(not main.duo.is_open() and not main.modal_card.find_children("*", "Button", true, false).is_empty(), "到了公园，接着是原来那几个选项")
	var opts: Array = main.events_by_id["s7_park"].options
	var e := {"turn": 110, "age": 70, "label": "70 岁", "kind": "mirror", "minute": 700, "events": {"qing": "s7_park", "mei": "s7_park"},
		"choices": {"qing": opts[0].id, "mei": opts[1].id}, "shadow": [], "resonance": true, "text": "一圈走下来，谁也没数步数。",
		"duo": {"scene": "stairs", "out": "rest", "lead": "mei", "auto": [], "line": "歇了两回才到楼下。", "keep": keep}}
	main._on_log_entries({"entries": [e]})
	await process_frame
	await process_frame
	check(texts().contains("歇了两回"), "结算卡上多一句怎么下来的")
	check(over_by() <= 0.0, "「嗯」一屏里看得见，不用往下划：多出 %.0f" % over_by())
	main._close_modal()


func _alibi() -> void:
	var cases: Dictionary = main.content.duo.alibi.cases
	for id: String in cases:
		check(AlibiRoom.ROOMS.has(str(cases[id].room)), "%s 那间屋搭得出来" % id)
		check(main.events_by_id.has(id), "%s 的事件在" % id)
	var got := func(phase: String, more := {}) -> Dictionary:
		var f := {"scene": "alibi", "lead": "qing", "ready": {"qing": true, "mei": true}, "auto": {"qing": false, "mei": false}, "phase": phase, "event": "u_alibi_ball",
			"room": "parlor", "who": {"qing": "granny", "mei": "granny"}, "all": 3, "n": 0, "wet": false, "coughs": 0, "go": {"qing": false, "mei": false}}
		f.merge(more, true)
		return {"full": f}
	for id: String in cases:
		main.cards.on_event_started({"event": {"eventId": id, "kind": "mirror", "roles": ["qing", "mei"], "choices": {}, "shadow": [], "duo": {"scene": "alibi", "alone": true, "lead": "qing", "over": null}}})
		await process_frame
		check(main.duo.stage is Alibi and main.duo.stage.room == str(cases[id].room), "%s 摆出来的是串供" % id)
	check(main.duo.stage.stage == "old", "问记性那场是老了")
	main.my_role = "qing"
	main.cards.on_event_started({"event": {"eventId": "u_alibi_ball", "kind": "mirror", "roles": ["qing", "mei"], "choices": {}, "shadow": [], "duo": {"scene": "alibi", "alone": true, "lead": "qing", "over": null}}})
	await process_frame
	var st = main.duo.stage
	check(st.stage == "childhood" and st.head == "窗台上的花", "七岁那场")
	st.set_process(false)
	st.skip_intro()
	# 对词儿：两个真人，屏幕上只有我听见的那道，不摆说法
	main.duo.on_msg(got.call("huddle", {"hear": "趴在门缝上：", "heard": "那会儿几点？"}))
	st._t += 1.0
	st._phase_t = 1.0
	st.queue_redraw()
	await process_frame
	check(st.plan.is_empty() and st.heard == "那会儿几点？", "只看得见自己听见的")
	net.sent.clear()
	press(st._cough_rect().get_center())
	check(last() == {"cough": 1}, "门外头也咳得")
	press(st._note_rect().get_center())
	check(net.sent.size() == 1, "点纸没用")
	press(st._go_rect().get_center())
	check(last() == {"go": 1} and st.went.qing, "走吧")
	press(st._go_rect().get_center())
	check(net.sent.size() == 2, "说过走吧了")
	# 对面是电脑：说法摆出来点一样
	main.duo.on_msg(got.call("huddle", {"hear": "趴在门缝上：", "heard": "那会儿几点？", "plan": ["刚放学", "天快黑了", "没看表"], "told": -1}))
	press(st._plan_rect(1).get_center())
	check(last() == {"tell": 1} and st.told == 1, "点给电脑看")
	main.duo.on_msg({"says": {"q": "最后一脚谁踢的？", "slip": "风刮的"}})
	st.queue_redraw()
	await process_frame
	# 分开问：点一张就定了；咳几声；喝上水就咳不成了
	main.duo.on_msg(got.call("ask", {"q": "最后一脚谁踢的？", "slips": ["我踢的", "阿宁踢的", "风刮的"], "mine": -1, "done": {"qing": false, "mei": false}}))
	st._ask_t = 1.0
	net.sent.clear()
	press(st._cough_rect().get_center())
	main.duo.on_msg({"cough": 1, "r": "qing"})
	main.duo.on_msg({"cough": 2, "r": "mei"})
	check(int(st._cough.mei[0]) == 2 and last() == {"cough": 1}, "咳了几声都记着")
	main.duo.on_msg({"ans": "mei"})
	check(st.done.mei and st.mine == -1, "只知道 TA 答了")
	st.queue_redraw()
	await process_frame
	press(st._slip_rect(2).get_center())
	check(last() == {"say": 2} and st.mine == 2, "挑了第三张")
	press(st._slip_rect(0).get_center())
	check(last() == {"say": 2}, "收不回来")
	main.duo.on_msg({"sus": 2, "r": "qing", "line": "「来，喝口水。」"})
	var many: int = net.sent.size()
	press(st._cough_rect().get_center())
	check(st.wet and net.sent.size() == many, "喝着水，咳不成了")
	st.queue_redraw()
	await process_frame
	# 对口供：点哪儿都是翻自己那张；两张都翻开才盖章
	main.duo.on_msg(got.call("match", {"qs": ["最后一脚谁踢的？", "那会儿几点？", "还有谁看见了？"], "mine": ["风刮的", "天快黑了", "收衣服的"], "rows": [{"a": {}}, {"a": {}}, {"a": {}}]}))
	st._phase_t = 1.0
	press(st.size / 2.0)
	check(last() == {"flip": 1}, "翻开")
	main.duo.on_msg({"row": 0, "by": "qing", "now": {"a": {"qing": "风刮的"}}})
	many = net.sent.size()
	press(st.size / 2.0)
	check(net.sent.size() == many, "翻过了")
	main.duo.on_msg({"row": 0, "by": "mei", "now": {"a": {"qing": "风刮的", "mei": "小满踢的"}, "same": false, "line": "「风还会踢球？」", "then": {"qing": "我踢的", "mei": "我踢的"}}})
	st._t += 1.0
	st.queue_redraw()
	await process_frame
	check(str(st._line[0]).contains("踢球"), "大人念出来")
	main.duo.on_msg({"next": 1})
	check(st.n == 1 and not st._turned("qing"), "下一道")
	# 纸片、按钮不叠、不出边
	for r: Rect2 in [st._slip_rect(0), st._slip_rect(2), st._cough_rect(), st._go_rect(), st._card_rect("qing"), st._card_rect("mei"), st._note_rect()]:
		check(Rect2(Vector2.ZERO, st.size).encloses(r), "摆在屏幕里头：%s" % r)
	check(not st._slip_rect(0).intersects(st._cough_rect()) and not st._slip_rect(0).intersects(st._slip_rect(1)), "纸片和咳嗽的按钮不叠")
	check(not st._note_rect().intersects(st._go_rect()) and not st._note_rect().intersects(st._cough_rect()), "那张纸和两边的按钮不叠")
	var rows: Array = [{"id": "kick", "q": "最后一脚谁踢的？", "a": {"qing": "风刮的", "mei": "小满踢的"}, "same": false, "then": {"qing": "我踢的", "mei": "我踢的"}},
		{"id": "clock", "q": "那会儿几点？", "a": {"qing": "天快黑了", "mei": "天快黑了"}, "same": true}, {"id": "seen", "q": "还有谁看见了？", "a": {"qing": "收衣服的", "mei": "收衣服的"}, "same": true}]
	main.duo.on_msg({"how": "two"})
	check(st.phase == "end", "收场")
	st.rows = rows
	st._phase_t = 2.0
	st.queue_redraw()
	await process_frame
	main.duo.instant = true
	var e := {"turn": 9, "age": 8, "label": "8 岁", "kind": "mirror", "minute": 700, "events": {"qing": "u_alibi_ball", "mei": "u_alibi_ball"}, "choices": {}, "shadow": [], "resonance": true,
		"text": cases.u_alibi_ball.outs.two.text, "duo": {"scene": "alibi", "out": "two", "lead": "qing", "auto": [], "keep": {"event": "u_alibi_ball", "rows": rows, "coughs": {"qing": 2, "mei": 0}}}}
	main.duo.on_msg({"over": "two", "keep": e.duo.keep})
	main._on_log_entries({"entries": [e]})
	await process_frame
	await process_frame
	check(not main.duo.is_open() and texts().contains("瓜子"), "结算卡上是那句话")
	check(over_by() <= 0.0, "「嗯」一屏里看得见，不用往下划：多出 %.0f" % over_by())
	main._close_modal()
