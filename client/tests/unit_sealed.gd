extends SceneTree
## 封着的一行字，界面这边（不需要服务器）：godot --headless --path client -s res://tests/unit_sealed.gd
## 查的是：纸什么时候自己递过来、封完手上不留字、封着的那张不给看、拆开以后并排、墨要抹、断线回来接着写、返回键、长卷和存图。
## 好不好看靠 tools/shots/sealed.gd。

const Sheet := preload("res://scripts/ui/sealed_paper.gd")
const LifeScroll := preload("res://scripts/ui/life_scroll.gd")
const Op := preload("res://scripts/net/protocol.gd")


class FakeNet extends "res://scripts/net/lifeline_client.gd":
	var sent: Array = []
	var up := true
	func _send(op: int, body: Dictionary) -> void:
		sent.append([op, body])
	func is_online() -> bool:
		return up


var fails := 0
var main: Node
var net: FakeNet


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	_run()


func _card(from: String, st: String, more := {}) -> Dictionary:
	var c := {"k": "box", "from": from, "n": 1, "at": 8, "st": st, "past": false}
	c.merge(more, true)
	return c


func _state(list: Array, pen := []) -> void:
	main.sealed.on_state({"list": list, "pen": pen})


func _holds() -> Array:
	return net.sent.filter(func(x): return x[1].has("hold")).map(func(x): return x[1].hold)


func _until(ok: Callable, secs := 6.0) -> bool:
	var end := Time.get_ticks_msec() + int(secs * 1000.0)
	while Time.get_ticks_msec() < end:
		if ok.call():
			return true
		await process_frame
	return ok.call()


func _run() -> void:
	Engine.time_scale = 4.0
	check(Op.SEALED == 38, "消息号和服务器一个数")
	check(Sheet.years(8) == "八" and Sheet.years(10) == "十" and Sheet.years(14) == "十四" and Sheet.years(57) == "五十七" and Sheet.years(60) == "六十" and Sheet.years(103) == "一百零三", "岁数写成汉字")
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	var rule: Dictionary = main.content.get("sealed", {})
	for k in ["box", "note"]:
		var mine: Array = rule.get("kinds", {}).get(k, {}).get("mine", [])
		check(mine.size() >= 6 and mine.all(func(s): return str(s).length() <= int(rule.max)), "%s 有现成的句子，都写得下" % k)
	main._start_preview()
	main.offline_preview = false
	net = FakeNet.new()
	main.net = net
	main.names = {"qing": "小满", "mei": "阿蘅"}
	main.my_role = "qing"
	main.life = {"turn": 8, "phase": "life", "life": 1, "persons": {"qing": {"alive": true}, "mei": {"alive": true}}}
	var ui = main.sealed

	# ---- 没有纸：什么也不出 ----
	main.sealed.on_snapshot(main.life)
	check(not ui.tag.visible and ui.mode == "", "旧服务器没有这一栏：不出签、不弹纸")

	# ---- 写 ----
	_state([_card("qing", "open", {"can": true}), _card("mei", "open", {"can": true})])
	check(ui.tag.visible, "收着一张没写的：有一枚小签")
	main.modal.visible = true
	await _until(func(): return ui.mode != "", 0.5)
	check(ui.mode == "", "还开着别的卡，不抢着递纸")
	main.modal.visible = false
	check(await _until(func(): return ui.mode == "write"), "卡都合上了，纸自己递过来")
	check(_holds() == [true], "告诉服务器：纸摊着，日子等一等")
	check(ui._go.disabled, "一个字没写，封不上")
	_state([_card("qing", "open", {"can": true}), _card("mei", "open", {"can": true})], ["mei"])
	check(ui._status.text.contains("也在写"), "TA 也在写，看得出来：" + ui._status.text)
	ui._take(ui._picks[0])
	check(ui._mine.text == ui._picks[0].text and not ui._go.disabled, "挑一句现成的就写上了")
	check(main.sealed.dismiss() and ui.mode == "" and _holds()[-1] == false, "返回键：回头再写，日子接着走")
	await _until(func(): return ui.mode != "", 0.6)
	check(ui.mode == "" and ui.tag.visible, "说了回头再写就不再自己弹，小签还在")
	ui.tag.pressed.emit()
	check(ui.mode == "write", "点小签接着写")
	net.up = false
	ui._edit.text = "长大了也要住隔壁"
	ui._on_typed(ui._edit.text)
	ui._seal()
	check(not ui._sent, "没连上就不封，字还在")
	net.up = true
	var before := _holds().size()
	main.sealed.on_snapshot({"sealed": [_card("qing", "open", {"can": true}), _card("mei", "sealed")]})
	check(ui.mode == "write" and ui._mine.text == "长大了也要住隔壁" and _holds().size() == before + 1, "断线回来：写到一半的字还在，再说一声纸摊着")
	ui._seal()
	ui._seal()
	var lines := net.sent.filter(func(x): return x[1].has("text"))
	check(lines.size() == 1 and lines[0][1] == {"k": "box", "text": "长大了也要住隔壁"}, "只发一回：" + str(lines))
	ui.unsent()
	check(not ui._sent and not ui._go.disabled and ui._mine.text == "长大了也要住隔壁", "没收下：字还在，能再封一回")
	ui._seal()
	_state([_card("qing", "sealed"), _card("mei", "sealed")])
	check(ui.mode == "sealing", "服务器收了才折")
	check(await _until(func(): return ui.mode == "sealed"), "折好了")
	ui._shut()
	check(ui._edit == null and ui._mine == null and not ui.tag.visible, "封完手上不留字，也没有签了")
	check(ui._card("box", "mei", 1).get("text") == null, "TA 那张只知道封着")
	_state([_card("qing", "sealed"), _card("mei", "open", {"can": true})], ["mei"])
	check(ui.tag.visible and ui._tag_text({}) == "阿蘅在写字，等一下", "我写完了 TA 还在写：说一声日子为什么停着")
	ui.open()
	check(ui.mode == "", "那枚签点了不出纸")
	_state([_card("qing", "read", {"wrote": 8, "opened": 65, "text": "x"})], ["mei"])
	check(ui._tag_text({}) == "阿蘅还捧着那张纸", "TA 在看信，不说成写字")
	_state([_card("qing", "sealed"), _card("mei", "sealed")])
	check(not ui.tag.visible, "TA 也封上了，签收起来")

	# ---- 拆 ----
	_state([_card("qing", "dug", {"wrote": 8}), _card("mei", "dug", {"wrote": 8})])
	check(await _until(func(): return ui.mode == "read"), "挖出来了，纸递到手上")
	check(ui._mine.fold == 1.0 and ui._mine.text == "", "先是折着的")
	ui._unfold()
	check(not ui._touched, "盒盖还没挪开，点不着")
	await _until(func(): return not ui._moving)
	ui._unfold()
	ui._unfold()
	check(net.sent.filter(func(x): return x[1].get("read") == true).size() == 1, "拆只说一回")
	check(await _until(func(): return ui._mine.has_meta("flat")), "摊平了")
	check(not ui._opened and ui.dismiss() and ui.mode == "read", "字还没到，返回键不会把它丢了")
	_state([_card("qing", "dug", {"wrote": 8}), _card("mei", "read", {"wrote": 8, "opened": 65, "text": "给你买糖葫芦"})])
	check(await _until(func(): return ui._opened), "字显完了")
	check(ui._theirs != null and ui._theirs.fold == 1.0 and ui._caps[1].text.contains("还没拆"), "我写的那张还折着：" + ui._caps[1].text)
	check(ui._head.text == "八岁写的，五十七年以后才拆", ui._head.text)
	_state([_card("qing", "read", {"wrote": 8, "opened": 65, "text": "长大了也要住隔壁"}), _card("mei", "read", {"wrote": 8, "opened": 65, "text": "给你买糖葫芦"})])
	check(await _until(func(): return ui._theirs.fold == 0.0 and ui._type2 == -2.0), "TA 拆了，我眼前这张也摊开")
	ui._shut()
	await _until(func(): return ui.mode != "", 0.5)
	check(ui.mode == "" and not ui.tag.visible, "都拆完了，不再弹")

	# ---- 纸条：墨要抹 ----
	var note := {"k": "note", "at": 14, "wrote": 14}
	_state([_card("mei", "dug", note)])
	ui.open()
	await _until(func(): return not ui._moving)
	ui._unfold()
	await _until(func(): return ui._mine.has_meta("flat"))
	var got := note.duplicate()
	got.merge({"opened": 66, "text": "我怕毕业"})
	_state([_card("mei", "read", got)])
	check(ui._mine.ink_left() == 1.0 and not ui._opened, "字到了，还盖在墨底下")
	var at: Vector2 = ui._mine.position + Vector2(0, 276)
	for i in 200:
		ui._rub(at + Vector2(60 + (i % 50) * 19, 0), at + Vector2(79 + (i % 50) * 19, 0))
	check(await _until(func(): return ui._opened and ui._save != null), "抹开了")
	check(ui._theirs == null, "那年我没写：只有这一张")
	ui._shut()

	# ---- TA 不在了 ----
	main.life.persons.mei.alive = false
	_state([_card("qing", "dug", {"wrote": 8}), _card("mei", "read", {"wrote": 8, "opened": 70, "text": "给你买糖葫芦"})])
	ui.kind = "box"
	ui.life_n = 1
	check(ui._caption("qing").contains("TA 不在了"), ui._caption("qing"))
	main.sealed.reset()
	check(ui.cards.is_empty() and not ui.tag.visible, "换了一条线，都忘掉")

	# ---- 长卷 ----
	var life := {"log": [{"kind": "sealed", "turn": 60, "age": 65, "sealed": {"k": "box", "from": "mei", "text": "给你买糖葫芦", "wrote": 8}}, {"kind": "sealed", "turn": 60, "age": 65, "sealed": {"k": "box", "from": "xx", "text": ""}}]}
	var slips: Array = LifeScroll.build(life, main.content).slips
	check(slips.size() == 1 and slips[0].opened == 65 and slips[0].text == "给你买糖葫芦", "长卷末尾有这一张")
	var paper := LifeScroll.new()
	paper.setup(life, main.content, main.names)
	check(paper._slips.size() == 1 and paper._slips[0].fold == 0.0, "看的时候是摊开的")
	paper._lay_slips(false)
	check(paper._slips[0].fold == 1.0, "存图不带字：画成折着的")
	paper.free()
	if fails == 0:
		print("✓ 封着的一行字：递纸、封上不留字、拆、抹墨、断线接着写、返回键、长卷存图不带字")
	quit(1 if fails > 0 else 0)
