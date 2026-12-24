extends SceneTree
## 性子（不需要服务器）：godot --headless --path client -s res://tests/unit_nature.gd
## 真的主场景配一个只记账的假联机层：该说的时候等手上空了才递卡、点一张发一回、等 TA、都说了翻开、翻开过的不再翻。


class FakeNet extends "res://scripts/net/lifeline_client.gd":
	var sent := []
	func _send(op: int, body: Dictionary) -> void:
		sent.append([op, body])


const OP := preload("res://scripts/net/protocol.gd")
const Page := preload("res://scripts/duet/nature_page.gd")

var fails := 0
var main: Node


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	_run()


func texts(n: Node) -> String:
	var s := str(n.get("text")) if n.get("text") is String else ""  # 大标题是自己画的字，不是 Label
	for c in n.get_children():
		s += texts(c) + "\n"
	return s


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
	main.fx._busy_card = false
	var ui: Node = main.natures
	var owed := {"at": 10, "age": 10, "mine": null, "ta": false, "open": null}
	ui.on_life({})
	ui._process(9.0)
	check(not main.modal.visible, "旧服务器不带这一栏：什么都不问")
	ui.on_nature({"list": [owed]})
	main._open_modal()
	ui._process(9.0)
	check(main.modal_body.get_node_or_null("Words") == null, "正开着别的卡：先不问")
	main._close_modal()
	main.fx._busy_card = false
	ui._process(9.0)
	var words: Node = main.modal_body.get_node_or_null("Words")
	check(main.modal.visible and words != null and words.get_child_count() == 6, "手上空了，六个词摆出来")
	if words == null:
		print("✗ unit_nature：没摆出来，后头不看了")
		quit(1)
		return
	words.get_child(1).pressed.emit()
	check(main.net.sent.filter(func(s): return s == [OP.NATURE, {"at": 10, "word": "gentle"}]).size() == 1, "说一句，发一回")
	check("你说阿蘅心软" in texts(main.modal_body) and "等阿蘅" in texts(main.modal_body), "等 TA")
	var half := {"said": "gentle", "is": "adventure", "off": 8, "got": 5, "proof": [{"age": 6, "title": "门岗", "text": "领着从后墙的洞钻"}]}
	var other := {"said": "patient", "is": "patient", "off": 9, "got": 6, "proof": []}
	var full := {"at": 10, "age": 10, "mine": "gentle", "ta": true, "open": {"you": half, "me": other}}
	ui.on_nature({"list": [full]})
	main.fx._busy_card = false
	ui._process(0.1)
	var said := texts(main.modal_body)
	check("阿蘅其实胆子大" in said and "看走眼了" in said and "能闯一闯的时候有 8 回，闯了 5 回。" in said and "领着从后墙的洞钻" in said, said)
	check("你就是沉得住气" in said and "说准了" in said, "右边说我")
	main._close_modal()
	ui._process(9.0)
	check(not main.modal.visible, "翻开过的不再翻")
	ui.reset()
	ui.on_life({"said": [full]})
	ui._process(9.0)
	check(not main.modal.visible, "重连上来，早翻开过的不再翻")
	check(ui.of_choice({"options": [{"id": "a", "tags": ["solitude"]}, {"id": "b", "tags": []}]}, "a") == "爱一个人待着" and ui.of_choice({"options": []}, null) == "", "结果卡上写一个词")
	print("✓ unit_nature" if fails == 0 else "✗ unit_nature：%d 处不对" % fails)
	quit(0 if fails == 0 else 1)
