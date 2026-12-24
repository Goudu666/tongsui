extends SceneTree
## 重场戏（ui/drama_ui.gd，不需要服务器）：godot --headless --path client -s res://tests/unit_drama.gd
## 用真的主场景：事情来了先演、演完摆选项卡；选完先演、演完才是结果卡；演着的时候来的（小结、下一件事）排在后头，一样不丢；
## 影子替我选了就不演了；讣告那一页多一句；我不在了，TA 独自过的那件写成字幕。老服务器不带 drama，照旧直接弹卡。

const DramaUi := preload("res://scripts/ui/drama_ui.gd")
const AfterMe := preload("res://scripts/ui/after_me.gd")

var fails := 0
var main: Node


func check(ok: bool, what: String) -> void:
	if not ok:
		fails += 1
		print("✗ ", what)


func _init() -> void:
	_run()


func snapshot() -> Dictionary:
	var person := func(who: String) -> Dictionary: return {"name": who, "alive": true, "diedAtAge": null, "needs": {"hunger": 80, "energy": 80, "mood": 60}, "flags": []}
	var actor := func(x: float) -> Dictionary: return {"x": x, "y": 520.0, "act": null, "spot": null, "sleep": false, "seq": 0}
	return {"names": {"qing": "小满", "mei": "阿蘅"}, "you": "qing", "online": {"qing": true, "mei": true}, "solo": true, "protocols": {}, "lifelineId": "t",
		"life": {"phase": "life", "turn": 5, "log": [], "bond": {"close": 40, "sync": 30}, "cohort": {"id": "c92"}, "memories": [],
			"persons": {"qing": person.call("小满"), "mei": person.call("阿蘅")},
			"world": {"minute": 390, "slot": 0, "rest": false, "event": null, "actors": {"qing": actor.call(800.0), "mei": actor.call(1500.0)}}}}


func event(before: Array) -> Dictionary:
	var out := {"event": {"eventId": "s2_capsule", "kind": "mirror", "roles": ["qing", "mei"], "choices": {}, "chosen": {"qing": false, "mei": false}, "shadow": []}, "locks": {}}
	if not before.is_empty():
		out["drama"] = {"qing": before, "mei": [{"t": "这是给阿蘅看的"}]}
	return out


func entry(kind: String, more: Dictionary) -> Dictionary:
	var e := {"turn": 5, "age": 8, "label": "8 岁那几年", "kind": kind, "text": "盒子埋下去了。", "minute": 390, "events": {}, "choices": {}, "shadow": []}
	e.merge(more, true)
	return e


func result(after: Array) -> Dictionary:
	var e := entry("mirror", {"events": {"qing": "s2_capsule", "mei": "s2_capsule"}, "choices": {"qing": "letter", "mei": "marble"}, "resonance": false})
	if not after.is_empty():
		e["drama"] = {"qing": after}
	return e


## 点到这一段演完
func through() -> int:
	var n := 0
	while main.drama.on and n < 60:
		main.drama._t = 99.0
		main.drama.tap()
		n += 1
	return n


func buttons() -> Array:
	return main.modal_card.find_children("*", "Button", true, false).filter(func(b): return not b.is_queued_for_deletion())


func _run() -> void:
	main = load("res://scenes/main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	await process_frame
	main._on_snapshot(snapshot())
	await process_frame

	# 选之前：先演，再摆卡
	main.cards.on_event_started(event([{"t": "「老了是多老？」"}, {"t": "「头发都白了的那种。」"}]))
	check(main.drama.on and main.drama.part == "before", "事情来了先演")
	check(main.modal.visible and not main.modal_center.visible, "演着的时候弹窗算开着，卡片收起来")
	check(str(main.modal.get_meta("waiting_event", "")) == "s2_capsule", "断线回来认得出这件事正摆着")
	main.drama._t = 0.2
	main.drama.tap()
	check(main.drama.on and main.drama._i == 0, "字没出完，点一下只是把字出完")
	check(through() == 2, "两句，一句一下")
	check(not main.drama.on and main.modal_center.visible and buttons().size() >= 5, "演完摆出选项卡")

	# 选完：先演，再揭晓；演着的时候小结和下一件事都来了
	main._on_log_entries({"entries": [result([{"t": "你背过身去写。"}, {"t": "信", "v": "mei"}, {"t": "你敲了三下。", "c": "knock"}])]})
	check(main.drama.on and main.drama.part == "after", "选完再演几句")
	main._on_log_entries({"entries": [entry("day", {"text": "一天过完了。", "day": {}})]})
	main.cards.on_event_started(event([]))
	check(main.drama.on and main._held_logs.size() == 1 and not main._held_event.is_empty(), "演着的时候来的排在后头")
	var shown: String = main.toast_label.text
	main._toast("小满到了公园，在等你。")
	check(main.toast_label.text == shown and main._toast_late != "", "演着的时候小纸条先不出")
	await process_frame
	await process_frame
	check(through() == 3, "三句演完")
	await process_frame
	check(main.toast_label.text == "小满到了公园，在等你。" and main._toast_late == "", "演完了再出")
	check(main.modal.visible and main.modal.has_meta("result") and main._held_logs.size() == 1, "先是结果卡，小结还排着")
	main._close_modal()
	check(main.day_card != null and main._held_logs.is_empty(), "关了结果卡是小结")
	main._close_modal()
	check(main.modal.has_meta("waiting_event") and main._held_event.is_empty(), "再往后是压着的那件事")

	# 影子替我选了：不演了，直接看结果
	main._close_modal()
	main.cards.on_event_started(event([{"t": "头一句"}]))
	main._on_log_entries({"entries": [result([])]})
	check(not main.drama.on and main.modal_center.visible and main.modal.has_meta("result"), "演到一半事情结了，直接看结果")
	main._close_modal()

	# 老服务器：没有 drama，照旧
	main.cards.on_event_started(event([]))
	check(not main.drama.on and buttons().size() >= 5, "不带话的直接弹卡")
	main._close_modal()
	check(DramaUi.lines_for({"drama": null}, "qing").is_empty() and DramaUi.lines_for({"drama": {"mei": [{"t": "x"}]}}, "qing").is_empty(), "没有给我的话就是空的")

	# 换了一页，戏跟着收
	main.cards.on_event_started(event([{"t": "头一句"}]))
	main.modal.visible = false
	await process_frame
	await process_frame
	check(not main.drama.on and main.modal_center.visible, "弹窗让别处关了，戏也收了")

	# 讣告那一页
	var words := "\n".join(AfterMe.page("mei", "qing", 80, main.life, main.names, main.content, "", [{"t": "三岁那年，从门缝底下推过去一块糖。"}]).map(func(x): return str(x[0])))
	check(words.contains("推过去一块糖"), "离世那一页带着那一句：" + words)

	# 信怎么分行
	var rows := DramaUi.letter_rows("「老了的小满：三岁给你的那块糖是最后一块。我说家里还有一罐，是骗你的。」", ThemeDB.fallback_font, 46, 700.0)
	check(str(rows[0]) == "老了的小满：" and rows.size() >= 2, "称呼单占一行：" + str(rows))
	check(rows.all(func(x): return not "，。：？！".contains(str(x).left(1))), "标点不顶在行头：" + str(rows))

	# 每一句都放得进屏幕：内容里最长的旁白也不用缩到看不清
	print("✓ unit_drama" if fails == 0 else "✗ unit_drama：%d 处" % fails)
	quit(1 if fails > 0 else 0)
