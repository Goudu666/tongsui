extends SceneTree
## 「留一天」界面的单测（不需要服务器）：godot --headless --path client -s res://tests/unit_keep.gd
## 真的主场景 + 一个只记账的假联机层：收工的卡合上才摆、挑了发什么、压着的事等看完、TA 后来留了怎么说、走到最后那一墙。
## 规则在服务端（server/test/keep.test.mjs），这里只查界面发了什么、摆了什么。

const Op := preload("res://scripts/net/protocol.gd")
const Wall := preload("res://scripts/duet/keep_wall.gd")
const DAYS := [
	{"turn": 0, "age": 3, "title": "三根手指头", "text": "你敲三下，那头也敲三下。"},
	{"turn": 4, "age": 4, "title": "瓷兔子", "text": "两个圈一块儿飞出去。"},
	{"turn": 9, "age": 5, "title": "没什么事的一天", "text": "说好看完这根就走。", "plain": true},
]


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


func wait(ms: int) -> void:
	var until := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < until:
		await process_frame


func chapter(ch: int, mine: Variant = null, ta := false, same: Variant = null, theirs: Variant = null) -> Dictionary:
	return {"ch": ch, "days": DAYS, "mine": mine, "ta": ta, "same": same, "theirs": theirs}


func kept() -> Array:
	return net.sent.filter(func(x): return x[0] == Op.KEEP).map(func(x): return x[1])


func click(c: Control, at: Vector2) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = true
	e.position = at
	c._gui_input(e)


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	net = FakeNet.new()
	main.net = net
	main.add_child(net)
	main.my_role = "qing"
	main.names = {"qing": "小青", "mei": "小梅"}
	main.life = {"phase": "life", "turn": 12, "life": 1, "log": [], "persons": {"qing": {"alive": true, "flags": [], "needs": {}}, "mei": {"alive": true, "flags": [], "needs": {}}}}
	main._enter_world()
	await wait(200)
	main.screen.visible = false
	var k: Control = main.keeps

	# 没有这一栏的旧服务器、没摆出来的：什么也不发生
	k.on_life({})
	check(not k.take_turn(Callable()) and not k.busy(), "没有要留的，不拦着")

	# 收工的卡合上才摆；压着的事等看完
	k.on_life({"keep": [chapter(1)]})
	await wait(80)
	check(k.page == null, "不自己跳出来，等收工的卡合上")
	check(k.DayAlbum.held == {0: false, 4: false, 9: false}, "摆出来的那几天，相片都留着")
	main._open_modal(main.MODAL_WIDTH)
	main._close_modal()
	main._open_modal(main.MODAL_WIDTH)
	main._keep_result(true)
	main._close_modal()
	check(not k.busy(), "合上的是小页子（定心思、挑习惯）：先不问，别一张接一张")
	main._open_modal(main.MODAL_WIDTH)
	main.day_card = Control.new()
	main.modal_body.add_child(main.day_card)
	main._close_modal()
	check(k.busy(), "合上的是收工的卡：该问了")
	k.reset()
	k.on_life({"keep": [chapter(1)]})
	main._open_modal(main.MODAL_WIDTH)
	main._keep_result()
	main._close_modal()
	check(k.busy(), "合上的是一件事的结果：也问（小时候一眨眼的日子没有收工的卡）")
	k.reset()
	k.on_life({"keep": [chapter(1)]})
	var went := [0]
	check(k.take_turn(func() -> void: went[0] += 1), "收工的卡合上了：先摆相片")
	check(k.busy(), "人先别走动")
	for i in 200:
		if k.page != null:
			break
		await process_frame
	check(k.page != null and k.page.prints.size() == 3, "三张都摆开了")
	if k.page == null:
		return _end()
	check(not k.page._go.visible, "没挑之前没有「就留这一天」")
	main.cards.on_event_started({"event": {"eventId": "m_school", "kind": "milestone", "roles": ["qing", "mei"], "choices": {}}})
	check(not main._held_event.is_empty() and not main.modal.visible, "这时候来的事先压着")
	main._held_event = {}
	k.page._choose(k.page.prints[0])
	k.page._choose(k.page.prints[1])
	check(k.page.prints[0].dim > 0.0 and k.page.prints[1].dim == 0.0 and k.page._go.visible, "换一张也行，没拿的暗下去")
	k.page._keep()
	k.page._keep()
	check(kept() == [{"ch": 1, "turn": 4}], "发一回：%s" % str(kept()))
	check(k.page.words() == "", "还在往信封里装")
	k.on_keep({"list": [chapter(1, 4)]})
	await wait(1300)
	check(k.page.words().begins_with("小梅还没留"), "TA 还没留：%s" % k.page.words())
	k.on_keep({"list": [chapter(1, 4, true, false)]})
	await wait(2400)
	check(k.page != null and k.page.words() == "不是同一天。" and not k.page._note().contains("《"), "只说不是同一天，不说 TA 留的哪天")
	check(k.page.said(), "看够了，点一下就收")
	click(k.page, Vector2(10, 10))
	await process_frame
	check(not k.busy() and went[0] == 1, "收了，压着的接着来")

	# 我先留，TA 过一会儿才留
	k.on_life({"keep": [chapter(1, 4, true, false), chapter(2, 4)]})
	check(k.owed().is_empty(), "都留过了，不再问")
	check(k.late_line(chapter(2, 4, true, true, 4)).contains("同一天：《瓷兔子》"), "是同一天就说是哪天")
	check(k.late_line(chapter(2, 4, true, false)).ends_with("不是同一天。"), "不是就只说不是")
	k.on_keep({"list": [chapter(1, 4, true, false), chapter(2, 4, true, true, 4)]})
	check(k.page == null, "一句话带过，不再摆一回")

	# 先不留：这一趟不再问，下一章连它一起问
	k.reset()
	k.on_life({"keep": [chapter(3)]})
	k.take_turn(Callable())
	for i in 200:
		if k.page != null:
			break
		await process_frame
	k.page._leave()
	await process_frame
	check(not k.busy() and k.owed().is_empty(), "先不留：不追着问")

	# 走到最后：先补最后一章，再翻
	main.life["keep"] = [chapter(1, 4, true, true, 4), chapter(2, 0, true, false, 9), chapter(3, null, true)]
	main.life["phase"] = "ended"
	main.ending.show_keeps()
	await process_frame
	check(k.page != null and k.page.ch == 3 and k.page.end, "最后这一章还没留，先补上")
	k.page._choose(k.page.prints[2])
	k.page._keep()
	check(kept().back() == {"ch": 3, "turn": 9}, "补的也发")
	k.on_keep({"list": [chapter(1, 4, true, true, 4), chapter(2, 0, true, false, 9), chapter(3, 9, true, false, 0)]})
	await wait(2600)
	k.page._done()
	await process_frame
	var wall: Wall = k.wall
	check(wall.cols.size() == 3 and wall.cols[1].mine.day.turn == 0 and wall.cols[1].ta.day.turn == 9, "两排各是各留的那天")
	check(wall.cols[1].ta.turn == 0.0 and not wall.done(), "TA 那排先背面朝上")
	wall.hurry()
	await wait(1800)
	check(wall.done() and wall.cols[1].ta.turn == 1.0 and not wall.cols[0].ta.visible, "翻开了，同一天的并成一张")
	check(wall.words() == "三章里，有一天，你们留的是同一天。", wall.words())
	wall._tap(wall.cols[1].ta)
	check(wall._big != null, "点一张放大看")
	wall.shut_big()
	_end()


func _end() -> void:
	print("✓ unit_keep：留一天的挑、装、等、翻" if fails == 0 else "%d 处不对" % fails)
	main.queue_free()
	await process_frame
	quit(1 if fails > 0 else 0)
