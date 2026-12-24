extends SceneTree
## 商量着来（不需要服务器）：godot --headless --path client -s res://tests/unit_talk.gd
## 进门说一声认得、断线回来再说一遍；三种牌子各摆各的；谁指了哪项盖谁的印；说不拢才有「听 TA 的」和「猜拳」；
## 猜拳：亮之前不漏、慢半拍的开关、只有看见 TA 慢了才喊得着「赖皮」；一人半句只有自己那一半，选了不能改；结果卡说的是怎么定的。


class FakeNet extends "res://scripts/net/lifeline_client.gd":
	var sent := []
	func _send(op: int, body: Dictionary) -> void:
		sent.append([op, body])


const OP := preload("res://scripts/net/protocol.gd")

var fails := 0
var main: Node


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	_run()


func sent(what: Dictionary) -> int:
	return main.net.sent.filter(func(s): return s == [OP.TALK, what]).size()


func world(more: Dictionary) -> void:
	var w: Dictionary = main.last_world.duplicate(true)
	w.merge({"actors": {}, "tick": int(w.get("tick", 0)) + 2, "event": null}, true)
	w.merge(more, true)
	main._on_world_state(w)


func texts(cls := "Label") -> String:
	return "|".join(main.modal_body.find_children("*", cls, true, false).filter(func(l): return l.is_visible_in_tree()).map(func(l): return str(l.text)))


func button(part: String) -> Button:
	for b in main.modal_body.find_children("*", "Button", true, false):
		if part in str(b.text) and b.is_visible_in_tree() and not b.disabled:
			return b
	return null


func stamps() -> Array:
	return main.modal_body.find_children("TalkStamp*", "", true, false).map(func(s): return [str(s.get_parent().get_meta("oid", "")), s.word])


func open(id: String, kind: String) -> void:
	main._close_modal()
	main._held_event = {}
	main.cards.on_event_started({"event": {"eventId": id, "kind": "mirror", "roles": ["qing", "mei"], "choices": {}, "shadow": [], "talk": {"kind": kind}}})


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._start_preview()
	main.net = FakeNet.new()
	main.my_role = "qing"
	main.names = {"qing": "阿蘅", "mei": "小满"}
	main.offline_preview = false
	var ui: RefCounted = main.talk
	# 旧服务器没有 talk：不发
	world({})
	check(sent({"ready": true}) == 0, "旧服务器不认得，别发")
	world({"talk": {}})
	world({"talk": {}})
	check(sent({"ready": true}) == 1, "进门说一声，就一声")
	ui.again()
	world({"talk": {}})
	check(sent({"ready": true}) == 2, "断线回来再说一遍")

	# ---- 商量着来
	var ev: Dictionary = {}
	for e in main.events_by_id.values():
		if e.get("talk") == "agree" and e.options.size() == 3:
			ev = e
			break
	var o: Array = ev.options.map(func(x): return str(x.id))
	open(ev.id, "agree")
	check("商量着来" in texts() and not "不要商量" in texts(), "牌子")
	ui.on_talk({"event": ev.id, "kind": "agree", "point": {"qing": null, "mei": o[1]}, "no": [o[2]]})
	check(stamps() == [[o[1], "小满"]], "TA 指了哪项，盖 TA 的印")
	ui._point(o[0])
	check(sent({"point": o[0]}) == 1 and [o[0], "我"] in stamps(), "我指的当场盖上")
	check(button("猜拳") != null and button("听小满的") != null, "说不拢才有这两个")
	button("听小满的").pressed.emit()
	button("猜拳").pressed.emit()
	check(sent({"give": true}) == 1 and sent({"fist": true}) == 1, "两个按钮各发各的")
	ui.on_talk({"event": ev.id, "kind": "agree", "point": {"qing": o[1], "mei": o[1]}, "no": []})
	check(stamps().size() == 2 and stamps().all(func(s): return s[0] == o[1]), "指到一块儿，两枚印在一项上")
	check(button("猜拳") == null, "说拢了就没这两个了")
	open(ev.id, "agree")
	ui.on_talk({"event": ev.id, "kind": "agree", "point": {"qing": null, "mei": null}, "no": [o[2]]})
	check(main.modal.get_meta("waiting_event", "") == ev.id, "还是这一件")
	var shut: Array = main.modal_body.find_children("*", "Button", true, false).filter(func(b): return b.has_meta("oid") and b.disabled).map(func(b): return str(b.get_meta("oid")))
	open("s2_road_apart", "agree")
	ui.on_talk({"event": "s2_road_apart", "kind": "agree", "point": {"qing": null, "mei": null}, "no": ["key"]})
	check(button("钥匙") == null and button("一块儿走") != null and main.modal_body.find_children("*", "Button", true, false).filter(func(b): return b.has_meta("oid") and b.visible).size() == 3, "不是给这户人家留的那项，不摆")
	check(shut == [o[2]], "走不了的那项是摆好卡以后才听服务器说的：也得灰掉，不能点了才说走不了")

	# ---- 猜拳
	var f := {"phase": "hold", "round": 1, "mine": null, "held": false, "ta": null, "late": null, "win": null, "tie": false, "cry": null, "soft": null, "was": null, "sly": true, "armed": false, "book": null}
	var fist := func(more: Dictionary) -> void: ui.on_talk({"event": "fs_ball", "kind": "fist", "fist": f.merged(more, true)})
	open("fs_ball", "fist")
	fist.call({})
	check("猜拳定" in texts() and "输了的：" in texts(), "输了的去干什么，先说清楚")
	check(ui._hands.size() == 3, "三个出手的")
	check(button("赖皮") == null, "还没亮，没什么可喊的")
	ui._hands[1].pressed.emit()
	check(sent({"hold": "wrap", "sly": false}) == 1 and ui.stage.mine == "wrap", "出了包袱")
	ui._toggle_sly()
	check(sent({"hold": "wrap", "sly": true}) == 1, "慢半拍")
	fist.call({"phase": "beat", "mine": "wrap", "held": true})
	check(ui._hands.is_empty() and button("赖皮") == null, "喊着的时候没得按")
	check(ui.stage.theirs == "", "没亮")
	fist.call({"phase": "sly", "mine": "wrap", "held": true, "late": "ta"})
	check("慢了半拍" in texts() and button("赖皮") != null, "TA 慢了，喊得着")
	button("赖皮").pressed.emit()
	check(sent({"cry": true}) == 1, "喊了")
	fist.call({"phase": "sly", "mine": "cut", "held": true, "ta": "rock", "late": "me", "armed": true})
	check(ui._hands.size() == 3 and "快换" in texts() and button("赖皮") == null, "我慢了：看见 TA 的，换一手")
	fist.call({"phase": "show", "mine": "wrap", "held": true, "ta": "rock", "win": "qing", "armed": true})
	check("你赢了" in texts() and button("赖皮") == null, "自己耍的赖，不能喊")
	fist.call({"phase": "hold", "round": 2, "book": {"last": [], "n": 7, "fav": {"hand": "rock", "n": 4}}})
	check("4 把是锤" in texts(), "TA 爱出什么：" + texts())
	# 从商量那儿过来的，摆着各自要什么
	open(ev.id, "agree")
	ui.on_talk({"event": ev.id, "kind": "agree", "point": {"qing": o[0], "mei": o[1]}, "no": [], "fist": f})
	check(str(ev.options[0].text) in texts() and ui.stage != null, "一人要一样，谁赢听谁的")

	# ---- 一人半句
	var h: Dictionary = main.events_by_id["hf_errand"]
	var way: Dictionary = h.ways[0]
	var view := {"event": h.id, "kind": "half", "mine": way.halves[0].text, "ta": null, "said": false, "pick": null, "chosen": false}
	main.talk.on_talk(view)   # 卡没摆出来，消息先到了
	open(h.id, "half")
	check(str(way.halves[0].text) in texts() and not str(way.halves[1].text) in texts(), "只有自己那一半")
	ui.on_talk(view.merged({"ta": way.halves[1].text}, true))
	check(str(way.halves[1].text) in texts(), "TA 递过来了")
	ui._point(way.key)
	ui._point(str(h.options[0].id) if str(h.options[0].id) != str(way.key) else str(h.options[1].id))
	check(main.net.sent.filter(func(s): return s[0] == OP.TALK and s[1].has("point")).size() == 2 and sent({"point": way.key}) == 1, "一人半句，点了就定了")
	check("等小满" in texts(), "等 TA")

	# ---- 结果卡
	var e := {"turn": 20, "age": 8, "label": "8 岁 · 秋", "kind": "mirror", "events": {"qing": ev.id, "mei": ev.id}, "choices": {"qing": o[1], "mei": o[1]}, "shadow": [], "resonance": true, "text": "话", "duet": {"outcome": "res"}}
	for how in [["agree", "商量好了"], ["yield", "听小满的"], ["fist", "小满赢了"], ["tie", "三把都一样"], ["found", "对上了"], ["apart", "没对上"], ["wrong", "都猜错了"], ["alone", "定了"]]:
		var it: Dictionary = e.merged({"talk": {"kind": "agree", "how": how[0], "by": "mei", "hands": {"qing": "cut", "mei": "rock"}, "line": "一句"}}, true)
		main.cards.show_result(it)
		check(how[1] in texts() and not "共鸣" in texts(), "结果卡：" + str(how[1]))
		check(main.modal.has_meta("result"), "看完才关")
	main._close_modal()
	# 旧服务器：这件事照旧各选各的
	main.cards.on_event_started({"event": {"eventId": ev.id, "kind": "mirror", "roles": ["qing", "mei"], "choices": {}, "shadow": []}})
	check("不要商量" in texts(), "没开商量的，还是老样子")
	print("✓ 商量着来" if fails == 0 else "✗ %d 处不对" % fails)
	quit(1 if fails > 0 else 0)
