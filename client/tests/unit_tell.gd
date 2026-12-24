extends SceneTree
## 亲口告诉 TA（不需要服务器）：godot --headless --path client -s res://tests/unit_tell.gd
## 真的主场景配一个只记账的假联机层：先看自己的、挑怎么说、TA 走过来挑怎么接、纸打开、都说完了放开；断线回来、服务器重开、旧服务器。


class FakeNet extends "res://scripts/net/lifeline_client.gd":
	var sent := []
	func _send(op: int, body: Dictionary) -> void:
		sent.append([op, body])


const OP := preload("res://scripts/net/protocol.gd")

var fails := 0
var main: Node
var ui: Node


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	_run()


func texts(n: Node) -> String:
	var s := str(n.get("text")) if n.get("text") is String else ""
	for c in n.get_children():
		s += texts(c) + "\n"
	return s


func sent(body: Dictionary) -> int:
	return main.net.sent.filter(func(s: Array) -> bool: return s == [OP.TELL, body]).size()


func button(from: Node, key: String, id: String) -> Button:
	for b: Button in from.find_children("*", "Button", true, false):
		if str(b.get_meta(key, "")) == id:
			return b
	return null


## 演着的那一步一直往下走，直到停在等人的地方
func run(secs: float) -> void:
	for i in int(secs * 10.0):
		var cine: Node = main.cinema.cine
		if cine != null and is_instance_valid(cine) and cine.walking_in():
			cine.stage._sync_actors(0.1)
			cine._process(0.1)
		ui._process(0.1)


func fresh() -> void:
	ui.reset()
	main._close_modal()
	main.net.sent.clear()
	main._held_logs.clear()
	main.fx._busy_card = false


const QING := {"option": "near", "score": 52, "line": null, "text": "小满的结果"}
const MEI := {"option": "far", "score": 96, "line": 87, "grade": "", "text": "阿蘅的结果"}


func entry(results: Dictionary, more := {}) -> Dictionary:
	return {"turn": 30, "age": 15, "label": "15 岁", "kind": "milestone", "events": {"qing": "m_senior", "mei": "m_senior"},
		"choices": {"qing": "near", "mei": "far" if results.has("mei") else null}, "shadow": [], "resonance": null, "text": "", "results": results}.merged(more, true)


func view(more := {}) -> Dictionary:
	return {"id": "m_senior", "turn": 30, "far": false, "owes": true, "told": {}, "ta": null,
		"mine": {"ok": false, "how": null, "see": null, "hows": [{"id": "plain", "text": "走过去，直接说"}, {"id": "straight", "text": "绷着脸，先不说"}, {"id": "guess", "text": "背着手，让 TA 猜"}]}}.merged(more, true)


const COME := {"how": "guess", "see": "阿蘅两只手背在后头，站住了：「你猜。」", "again": "上回阿蘅也让猜，其实是过了。", "takes": [{"id": "pass", "text": "「过了！」"}, {"id": "fail", "text": "「没过也没事。」"}, {"id": "food", "text": "「先吃饭。」"}, {"id": "grab", "text": "不猜，伸手抢"}]}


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
	ui = main.tells

	# 旧服务器没有这一栏：不吭声；新的说一声我懂
	fresh()
	ui.on_life({"phase": "life"})
	check(main.net.sent.is_empty(), "旧服务器：什么都不发")
	ui.on_life({"phase": "life", "tell": null})
	check(sent({"hi": true}) == 1, "认这一套的服务器：说一声我懂")

	# 先看自己的
	fresh()
	main._on_log_entries({"entries": [entry({"qing": QING}, {"hush": true})]})
	ui.on_tell({"tell": view()})
	var card := texts(main.modal_body)
	check(ui.step == "mine" and main.modal.visible and "只有你看得见" in card and "阿蘅还不知道" in card, "先看自己那张：" + card)
	check(not "往下过" in card and not "96" in card, "没有「往下过」，也没有 TA 的分")
	button(main.modal_body, "how", "plain").pressed.emit()
	check(sent({"how": "plain"}) == 1, "挑了怎么说，发一回")

	# 阿蘅先走过来：接完她的，再轮到我
	ui.on_tell({"tell": view({"ta": COME, "mine": view().mine.merged({"how": "plain", "see": "小满走过来。"}, true)})})
	check(ui.step == "come" and ui.on and not main.modal_center.visible and ui._said == COME.see and ui._more == COME.again, "她走过来了")
	check(main.reading(), "演着的时候，新来的事排在后头")
	check(ui._row.get_child_count() == 0, "人站定了才摆怎么接")
	run(4.0)
	check(ui._row.get_child_count() == 4, "四样接法")
	button(ui._row, "take", "food").pressed.emit()
	button(ui._row, "take", "grab").pressed.emit()
	check(sent({"take": "food"}) == 1, "接一回")
	var told := {"mei": {"how": "guess", "take": "food", "ok": true, "say": "吃到一半，纸垫在碗底下。", "result": MEI, "choice": "far"}}
	ui.on_tell({"tell": view({"owes": false, "told": told, "mine": view().mine.merged({"how": "plain", "see": "小满走过来。"}, true)})})
	check(ui.step == "open" and ui._paper != null and ui._said == "吃到一半，纸垫在碗底下。", "接了，纸打开")
	check("阿蘅" in texts(ui._paper) or ui._paper.find_children("*", "Control", true, false).any(func(c: Node) -> bool: return str(c.get("who")) == "阿蘅"), "纸上写着她的名字")
	run(6.0)
	ui.tap()
	check(ui.step == "tell" and ui._said == "小满走过来。" and ui._paper == null, "轮到我说：" + ui.step)
	run(6.0)
	ui.tap()
	check(ui.step == "tell", "等她开口，点不过去")
	told = told.merged({"qing": {"how": "plain", "take": "beside", "ok": false, "say": "阿蘅挨着站住。", "result": QING, "choice": "near"}})
	ui.on_tell({"tell": view({"owes": false, "told": told})})
	ui.on_tell({"tell": null, "done": entry({"qing": QING, "mei": MEI}, {"resonance": false, "text": "桥这头，桥那头。", "told": told})})
	check(ui.step == "open" and ui._paper == null and ui._said == "阿蘅挨着站住。", "我这头只看她怎么接，纸上写的我早知道")
	run(6.0)
	ui.tap()
	card = texts(main.modal_body)
	check(not ui.on and ui.step == "" and main.modal.visible and main.modal_center.visible and "桥这头，桥那头。" in card and "往下过" in card, "都说完了：两个人的一张卡 " + card)
	check(main.modal_body.find_children("*", "Control", true, false).all(func(c: Node) -> bool: return c.get("_crossed") == null), "分都看过了，不再从头数一遍")
	main._close_modal()
	check(not main.modal.visible and main.hud.modulate.a == 1.0, "合上就回到街上")

	# TA 没人接，纸自己打开；这时候我还在看自己的
	fresh()
	main._on_log_entries({"entries": [entry({"qing": QING}, {"hush": true})]})
	ui.on_tell({"tell": view()})
	ui.on_tell({"tell": view({"told": {"qing": {"how": "", "take": null, "ok": false, "say": "小满等了一会儿，把那张纸压在了窗台上。", "result": QING, "choice": "near"}}})})
	check(ui.step == "open" and "窗台" in ui._said, "一直没挑：纸自己打开")
	run(6.0)
	ui.tap()
	check(ui.step == "wait" and "阿蘅手里也攥着一张" in ui._said, "等她：" + ui.step)

	# 只有 TA 有结果：不占我的屏幕，走过来了才演
	fresh()
	main._on_log_entries({"entries": [entry({}, {"hush": true, "events": {"qing": null, "mei": "m_senior"}, "choices": {"qing": null, "mei": null}})]})
	ui.on_tell({"tell": view({"mine": null})})
	check(not main.modal.visible, "TA 还在想怎么说，我接着逛")
	ui.on_tell({"tell": view({"mine": null, "ta": COME})})
	check(ui.step == "come" and ui.on, "走过来了")

	# 断线回来：快照里还压着，照样接着
	fresh()
	ui.on_life({"phase": "life", "tell": view({"mine": view().mine.merged({"how": "plain", "see": "小满走过来。"}, true)}), "log": [entry({"qing": QING}, {"hush": true})]})
	await process_frame
	check(ui.step == "tell" and ui.on, "断线回来接着等她：" + ui.step)
	ui.on_life({"phase": "life", "tell": null, "log": [entry({"qing": QING, "mei": MEI}, {"resonance": false, "text": "桥这头，桥那头。"})]})
	await process_frame
	check(not ui.on and "桥这头，桥那头。" in texts(main.modal_body), "说到一半服务器重开了：直接揭晓")

	# 手上正看着别的卡：排在后头
	fresh()
	main._open_modal()
	main._on_log_entries({"entries": [entry({"qing": QING}, {"hush": true})]})
	ui.on_tell({"tell": view()})
	check(ui.step == "" and main._held_logs.size() == 1, "先看完手上这张")
	main._close_modal()
	check(ui.step == "mine", "合上了，轮到自己那张")

	# 选路的卡：对门够不够得着不说
	fresh()
	var ev := {"eventId": "m_senior", "kind": "milestone", "roles": ["qing", "mei"], "choices": {}, "swing": {}}
	main.cards.on_event_started({"event": ev, "locks": {"qing": {}}, "tell": true})
	card = texts(main.modal_body)
	check(not "也走得了" in card and not "够不着这条" in card and "分数只有自己看得见" in card, "选路的时候不露对门的底")
	main._close_modal()
	main.cards.on_event_started({"event": ev, "locks": {"qing": {}, "mei": {}}})
	check("也走得了" in texts(main.modal_body), "旧服务器照旧写")

	print("✓ unit_tell" if fails == 0 else "✗ unit_tell：%d 处不对" % fails)
	quit(0 if fails == 0 else 1)
